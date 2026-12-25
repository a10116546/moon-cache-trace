///|
fn write_json_string(buf : StringBuilder, s : String) -> Unit {
  buf.write_char('"')
  for c in s {
    match c {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      _ => {
        let code = c.to_int()
        if code < 0x20 {
          buf.write_string("\\u00")
          let hi = (code >> 4) & 0xF
          let lo = code & 0xF
          let hex = "0123456789abcdef".to_array()
          buf.write_char(hex[hi])
          buf.write_char(hex[lo])
        } else {
          buf.write_char(c)
        }
      }
    }
  }
  buf.write_char('"')
}

///|
fn write_opt_bool(buf : StringBuilder, v : Bool?) -> Unit {
  match v {
    Some(true) => buf.write_string("true")
    Some(false) => buf.write_string("false")
    None => buf.write_string("null")
  }
}

///|
fn write_opt_int(buf : StringBuilder, v : Int32?) -> Unit {
  match v {
    Some(n) => buf.write_string(n.to_string())
    None => buf.write_string("null")
  }
}

///|
fn write_opt_int64(buf : StringBuilder, v : Int64?) -> Unit {
  match v {
    Some(n) => buf.write_string(n.to_string())
    None => buf.write_string("null")
  }
}

///|
fn write_opt_string(buf : StringBuilder, v : String?) -> Unit {
  match v {
    Some(s) => write_json_string(buf, s)
    None => buf.write_string("null")
  }
}

///|
/// Render a Report as deterministic single-line JSON (schema_version = 1).
/// Never includes raw key, detail, or extension parameter values.
pub fn to_json(report : @model.Report) -> String {
  let buf = StringBuilder()
  buf.write_string("{\"schema_version\":")
  buf.write_string(report.schema_version.to_string())
  buf.write_string(",\"exit_code\":")
  buf.write_string(report.exit_code.to_string())
  buf.write_string(",\"hops\":[")
  for i = 0; i < report.hops.length(); i = i + 1 {
    if i > 0 {
      buf.write_char(',')
    }
    let h = report.hops[i]
    buf.write_string("{\"index\":")
    buf.write_string(h.index.to_string())
    buf.write_string(",\"name\":")
    write_json_string(buf, h.name)
    buf.write_string(",\"name_kind\":")
    write_json_string(buf, h.name_kind.as_str())
    buf.write_string(",\"action\":")
    write_json_string(buf, h.action.as_str())
    buf.write_string(",\"hit\":")
    write_opt_bool(buf, h.hit)
    buf.write_string(",\"reason\":")
    match h.reason {
      Some(r) => write_json_string(buf, r.as_str())
      None => buf.write_string("null")
    }
    buf.write_string(",\"next_status\":")
    write_opt_int(buf, h.next_status)
    buf.write_string(",\"status_source\":")
    write_json_string(buf, h.status_source.as_str())
    buf.write_string(",\"ttl\":")
    write_opt_int64(buf, h.ttl)
    buf.write_string(",\"stored\":")
    write_opt_bool(buf, h.stored)
    buf.write_string(",\"collapsed\":")
    write_opt_bool(buf, h.collapsed)
    buf.write_string(",\"has_key\":")
    buf.write_string(if h.has_key { "true" } else { "false" })
    buf.write_string(",\"has_detail\":")
    buf.write_string(if h.has_detail { "true" } else { "false" })
    buf.write_string(",\"extensions\":[")
    for j = 0; j < h.extensions.length(); j = j + 1 {
      if j > 0 {
        buf.write_char(',')
      }
      write_json_string(buf, h.extensions[j])
    }
    buf.write_string("]}")
  }
  buf.write_string("],\"diagnostics\":[")
  for i = 0; i < report.diagnostics.length(); i = i + 1 {
    if i > 0 {
      buf.write_char(',')
    }
    let d = report.diagnostics[i]
    buf.write_string("{\"code\":")
    write_json_string(buf, d.code.as_str())
    buf.write_string(",\"severity\":")
    write_json_string(buf, d.severity.as_str())
    buf.write_string(",\"hop_index\":")
    buf.write_string(d.hop_index.to_string())
    buf.write_string(",\"param_name\":")
    write_opt_string(buf, d.param_name)
    buf.write_string(",\"message\":")
    write_json_string(buf, d.message)
    buf.write_string(",\"suggestion\":")
    write_json_string(buf, d.suggestion)
    buf.write_char('}')
  }
  buf.write_string("]}")
  buf.to_string()
}

///|
/// Render a Report as a concise human-readable terminal table.
pub fn to_text(report : @model.Report) -> String {
  let buf = StringBuilder()
  buf.write_string("Cache-Status Trace (schema v")
  buf.write_string(report.schema_version.to_string())
  buf.write_string(", hops=")
  buf.write_string(report.hops.length().to_string())
  buf.write_string(")\n")
  buf.write_string(
    "------------------------------------------------------------------------\n",
  )
  for h in report.hops {
    buf.write_string("#")
    buf.write_string(h.index.to_string())
    buf.write_string(" ")
    if h.name_kind == String {
      buf.write_char('"')
      buf.write_string(h.name)
      buf.write_char('"')
    } else {
      buf.write_string(h.name)
    }
    buf.write_string(" [")
    buf.write_string(h.action.as_str())
    buf.write_string("]")
    match h.reason {
      Some(r) => {
        buf.write_string(" fwd=")
        buf.write_string(r.as_str())
      }
      None => ()
    }
    match h.next_status {
      Some(st) => {
        buf.write_string(" next_status=")
        buf.write_string(st.to_string())
        buf.write_string("(")
        buf.write_string(h.status_source.as_str())
        buf.write_string(")")
      }
      None =>
        if h.reason is Some(_) {
          buf.write_string(" next_status=unknown")
        }
    }
    match h.ttl {
      Some(t) => {
        buf.write_string(" ttl=")
        buf.write_string(t.to_string())
        buf.write_string("s")
      }
      None => ()
    }
    match h.stored {
      Some(b) => {
        buf.write_string(" stored=")
        buf.write_string(if b { "true" } else { "false" })
      }
      None => ()
    }
    match h.collapsed {
      Some(b) => {
        buf.write_string(" collapsed=")
        buf.write_string(if b { "true" } else { "false" })
      }
      None => ()
    }
    if h.has_key {
      buf.write_string(" key=<redacted>")
    }
    if h.has_detail {
      buf.write_string(" detail=<redacted>")
    }
    if h.extensions.length() > 0 {
      buf.write_string(" ext=[")
      for j = 0; j < h.extensions.length(); j = j + 1 {
        if j > 0 {
          buf.write_string(",")
        }
        buf.write_string(h.extensions[j])
      }
      buf.write_string("]")
    }
    buf.write_char('\n')
  }
  if report.diagnostics.length() > 0 {
    buf.write_string("\nDiagnostics:\n")
    for d in report.diagnostics {
      buf.write_string("- [")
      buf.write_string(d.code.as_str())
      buf.write_string("] (")
      buf.write_string(d.severity.as_str())
      buf.write_string(", hop ")
      buf.write_string(d.hop_index.to_string())
      buf.write_string(") ")
      buf.write_string(d.message)
      buf.write_string("\n  Suggestion: ")
      buf.write_string(d.suggestion)
      buf.write_char('\n')
    }
  }
  buf.to_string()
}

///|
/// Format a TraceError safely for stderr without exposing raw input values or paths.
pub fn error_to_text(err : @model.TraceError) -> String {
  let buf = StringBuilder()
  buf.write_string("[")
  buf.write_string(err.code.as_str())
  buf.write_string("] ")
  buf.write_string(err.message)
  buf.to_string()
}
