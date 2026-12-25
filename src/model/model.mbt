///|
#derive(Eq, Debug)
pub(all) enum ErrorCode {
  E_IO
  E_NO_VALUE
  E_LIMIT
  E_SFV
  E_MEMBER
  E_TYPE
}

///|
pub fn ErrorCode::as_str(self : ErrorCode) -> String {
  match self {
    E_IO => "E_IO"
    E_NO_VALUE => "E_NO_VALUE"
    E_LIMIT => "E_LIMIT"
    E_SFV => "E_SFV"
    E_MEMBER => "E_MEMBER"
    E_TYPE => "E_TYPE"
  }
}

///|
#derive(Eq, Debug)
pub(all) struct TraceError {
  code : ErrorCode
  message : String
  hop_index : Int32?
  param_name : String?
}

///|
pub fn TraceError::new(
  code : ErrorCode,
  message : String,
  hop_index~ : Int32? = None,
  param_name~ : String? = None,
) -> TraceError {
  { code, message, hop_index, param_name, }
}

///|
#derive(Eq, Debug)
pub(all) enum DiagnosticSeverity {
  Warning
  Info
}

///|
pub fn DiagnosticSeverity::as_str(self : DiagnosticSeverity) -> String {
  match self {
    Warning => "warning"
    Info => "info"
  }
}

///|
#derive(Eq, Debug)
pub(all) enum DiagnosticCode {
  W_HIT_FWD
  W_NEEDS_FWD
  I_UNKNOWN_FWD
  I_HIT_FALSE_WITH_FWD
}

///|
pub fn DiagnosticCode::as_str(self : DiagnosticCode) -> String {
  match self {
    W_HIT_FWD => "W_HIT_FWD"
    W_NEEDS_FWD => "W_NEEDS_FWD"
    I_UNKNOWN_FWD => "I_UNKNOWN_FWD"
    I_HIT_FALSE_WITH_FWD => "I_HIT_FALSE_WITH_FWD"
  }
}

///|
#derive(Eq, Debug)
pub(all) struct Diagnostic {
  code : DiagnosticCode
  severity : DiagnosticSeverity
  hop_index : Int32
  param_name : String?
  message : String
  suggestion : String
}

///|
#derive(Eq, Debug)
pub(all) enum CacheNameKind {
  Token
  String
}

///|
pub fn CacheNameKind::as_str(self : CacheNameKind) -> String {
  match self {
    Token => "token"
    String => "string"
  }
}

///|
#derive(Eq, Debug)
pub(all) enum HopAction {
  Hit
  Forward
  Conflict
  Unknown
}

///|
pub fn HopAction::as_str(self : HopAction) -> String {
  match self {
    Hit => "hit"
    Forward => "forward"
    Conflict => "conflict"
    Unknown => "unknown"
  }
}

///|
#derive(Eq, Debug)
pub(all) enum StatusSource {
  Explicit
  Inherited
  Unknown
}

///|
pub fn StatusSource::as_str(self : StatusSource) -> String {
  match self {
    Explicit => "explicit"
    Inherited => "inherited"
    Unknown => "unknown"
  }
}

///|
#derive(Eq, Debug)
pub(all) enum ForwardReason {
  Bypass
  Method
  UriMiss
  VaryMiss
  Miss
  Request
  Stale
  Partial
  UnknownToken(String)
}

///|
pub fn ForwardReason::as_str(self : ForwardReason) -> String {
  match self {
    Bypass => "bypass"
    Method => "method"
    UriMiss => "uri-miss"
    VaryMiss => "vary-miss"
    Miss => "miss"
    Request => "request"
    Stale => "stale"
    Partial => "partial"
    UnknownToken(tok) => tok
  }
}

///|
pub fn ForwardReason::is_standard(self : ForwardReason) -> Bool {
  match self {
    UnknownToken(_) => false
    _ => true
  }
}

///|
#derive(Eq, Debug)
pub(all) struct Hop {
  index : Int32
  name : String
  name_kind : CacheNameKind
  action : HopAction
  hit : Bool?
  reason : ForwardReason?
  next_status : Int32?
  status_source : StatusSource
  ttl : Int64?
  stored : Bool?
  collapsed : Bool?
  has_key : Bool
  has_detail : Bool
  extensions : Array[String]
}

///|
#derive(Eq, Debug)
pub(all) struct Report {
  schema_version : Int32
  hops : Array[Hop]
  diagnostics : Array[Diagnostic]
  exit_code : Int32
}

///|
pub fn compute_exit_code(diagnostics : Array[Diagnostic]) -> Int32 {
  for d in diagnostics {
    if d.severity == Warning {
      return 1
    }
  }
  0
}
