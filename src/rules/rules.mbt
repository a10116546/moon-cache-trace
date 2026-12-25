///|
fn parse_forward_reason(tok : String) -> @model.ForwardReason {
  match tok {
    "bypass" => Bypass
    "method" => Method
    "uri-miss" => UriMiss
    "vary-miss" => VaryMiss
    "miss" => Miss
    "request" => Request
    "stale" => Stale
    "partial" => Partial
    _ => UnknownToken(tok)
  }
}

///|
fn push_unique(arr : Array[String], item : String) -> Unit {
  for existing in arr {
    if existing == item {
      return
    }
  }
  arr.push(item)
}

///|
fn type_error(
  hop_index : Int32,
  param_name : String,
  expected : String,
) -> @model.TraceError {
  @model.TraceError::new(
    E_TYPE,
    "Invalid type for parameter '" +
    param_name +
    "' at hop " +
    hop_index.to_string() +
    ": expected " +
    expected,
    hop_index=Some(hop_index),
    param_name=Some(param_name),
  )
}

///|
/// Evaluate parsed SFV members against RFC 9211 Section 2 semantics and produce
/// structured hops plus diagnostics.
pub fn evaluate_members(
  members : Array[@sfv_adapter.ParsedMember],
  response_status : Int32?,
) -> Result[@model.Report, @model.TraceError] {
  match response_status {
    Some(st) =>
      if st < 100 || st > 599 {
        return Err(
          @model.TraceError::new(
            E_TYPE,
            "Invalid external response status: expected HTTP status integer in 100..599",
            param_name=Some("status"),
          ),
        )
      }
    None => ()
  }
  let hops : Array[@model.Hop] = []
  let diagnostics : Array[@model.Diagnostic] = []
  for m in members {
    let mut hit : Bool? = None
    let mut reason : @model.ForwardReason? = None
    let mut explicit_fwd_status : Int32? = None
    let mut ttl : Int64? = None
    let mut stored : Bool? = None
    let mut collapsed : Bool? = None
    let mut has_key = false
    let mut has_detail = false
    let extensions : Array[String] = []
    for p in m.params {
      match p.key {
        "hit" =>
          match p.value {
            Bool(b) => hit = Some(b)
            _ => return Err(type_error(m.index, "hit", "Boolean"))
          }
        "fwd" =>
          match p.value {
            Tok(t) => reason = Some(parse_forward_reason(t))
            _ => return Err(type_error(m.index, "fwd", "Token"))
          }
        "fwd-status" =>
          match p.value {
            Int(n) =>
              if n >= 100L && n <= 599L {
                explicit_fwd_status = Some(n.to_int())
              } else {
                return Err(
                  type_error(
                    m.index,
                    "fwd-status",
                    "HTTP status integer in 100..599",
                  ),
                )
              }
            _ => return Err(type_error(m.index, "fwd-status", "Integer"))
          }
        "ttl" =>
          match p.value {
            Int(n) => ttl = Some(n)
            _ => return Err(type_error(m.index, "ttl", "Integer"))
          }
        "stored" =>
          match p.value {
            Bool(b) => stored = Some(b)
            _ => return Err(type_error(m.index, "stored", "Boolean"))
          }
        "collapsed" =>
          match p.value {
            Bool(b) => collapsed = Some(b)
            _ => return Err(type_error(m.index, "collapsed", "Boolean"))
          }
        "key" =>
          match p.value {
            Str(_) => has_key = true
            _ => return Err(type_error(m.index, "key", "String"))
          }
        "detail" =>
          match p.value {
            Str(_) | Tok(_) => has_detail = true
            _ => return Err(type_error(m.index, "detail", "String or Token"))
          }
        other => push_unique(extensions, other)
      }
    }
    let has_fwd = reason is Some(_)
    let is_hit_true = hit == Some(true)
    if is_hit_true && has_fwd {
      diagnostics.push({
        code: W_HIT_FWD,
        severity: Warning,
        hop_index: m.index,
        param_name: Some("fwd"),
        message: "Hop " +
        m.index.to_string() +
        " specifies both hit and fwd parameters",
        suggestion: "Emit either hit or fwd on a single Cache-Status member, not both",
      })
    } else if hit == Some(false) && has_fwd {
      diagnostics.push({
        code: I_HIT_FALSE_WITH_FWD,
        severity: Info,
        hop_index: m.index,
        param_name: Some("hit"),
        message: "Hop " +
        m.index.to_string() +
        " specifies hit=?0 alongside fwd",
        suggestion: "Per RFC 9211 Section 2.1, omit hit when fwd is present",
      })
    }
    match reason {
      Some(UnknownToken(_)) =>
        diagnostics.push({
          code: I_UNKNOWN_FWD,
          severity: Info,
          hop_index: m.index,
          param_name: Some("fwd"),
          message: "Hop " +
          m.index.to_string() +
          " uses an unrecognized fwd reason token",
          suggestion: "Confirm whether this is an intentional vendor extension",
        })
      _ => ()
    }
    if !has_fwd {
      if stored is Some(_) {
        diagnostics.push({
          code: W_NEEDS_FWD,
          severity: Warning,
          hop_index: m.index,
          param_name: Some("stored"),
          message: "Hop " +
          m.index.to_string() +
          " sets stored without fwd context",
          suggestion: "Only emit stored when the request was forwarded (fwd present)",
        })
      }
      if collapsed is Some(_) {
        diagnostics.push({
          code: W_NEEDS_FWD,
          severity: Warning,
          hop_index: m.index,
          param_name: Some("collapsed"),
          message: "Hop " +
          m.index.to_string() +
          " sets collapsed without fwd context",
          suggestion: "Only emit collapsed when the request was forwarded (fwd present)",
        })
      }
      if explicit_fwd_status is Some(_) {
        diagnostics.push({
          code: W_NEEDS_FWD,
          severity: Warning,
          hop_index: m.index,
          param_name: Some("fwd-status"),
          message: "Hop " +
          m.index.to_string() +
          " sets fwd-status without fwd context",
          suggestion: "Only emit fwd-status when the request was forwarded (fwd present)",
        })
      }
    }
    let action : @model.HopAction = if is_hit_true && has_fwd {
      Conflict
    } else if is_hit_true {
      Hit
    } else if has_fwd {
      Forward
    } else {
      Unknown
    }
    let is_last_hop = m.index == members.length()
    let (next_status, status_source) : (Int32?, @model.StatusSource) = if has_fwd {
      match explicit_fwd_status {
        Some(st) => (Some(st), Explicit)
        None =>
          if is_last_hop {
            match response_status {
              Some(st) => (Some(st), Inherited)
              None => (None, Unknown)
            }
          } else {
            (None, Unknown)
          }
      }
    } else {
      (None, Unknown)
    }
    hops.push({
      index: m.index,
      name: m.name,
      name_kind: m.name_kind,
      action,
      hit,
      reason,
      next_status,
      status_source,
      ttl,
      stored,
      collapsed,
      has_key,
      has_detail,
      extensions,
    })
  }
  let exit_code = @model.compute_exit_code(diagnostics)
  Ok({ schema_version: 1, hops, diagnostics, exit_code, })
}
