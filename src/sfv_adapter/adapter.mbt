///|
pub const MAX_HOPS : Int = 128

///|
#derive(Eq, Debug)
pub(all) enum ParamValue {
  Bool(Bool)
  Int(Int64)
  Decimal(Double)
  Str(String)
  Tok(String)
  ByteSeq
  Date(Int64)
  DisplayStr(String)
}

///|
#derive(Eq, Debug)
pub(all) struct ParsedParam {
  key : String
  value : ParamValue
}

///|
#derive(Eq, Debug)
pub(all) struct ParsedMember {
  index : Int
  name : String
  name_kind : @model.CacheNameKind
  params : Array[ParsedParam]
}

///|
fn convert_bare_item(v : @sfv.BareItem) -> ParamValue {
  match v {
    SfBoolean(b) => Bool(b)
    SfInteger(n) => Int(n)
    SfDecimal(d) => Decimal(d)
    SfString(s) => Str(s)
    SfToken(t) => Tok(t)
    SfByteSequence(_) => ByteSeq
    SfDate(ts) => Date(ts)
    SfDisplayString(s) => DisplayStr(s)
  }
}

///|
fn map_parse_error(err : @sfv.ParseError) -> @model.TraceError {
  match err {
    EmptyInput =>
      @model.TraceError::new(
        E_NO_VALUE,
        "Cache-Status field value is empty",
      )
    UnterminatedString(_) =>
      @model.TraceError::new(
        E_SFV,
        "Malformed structured field: unterminated string",
      )
    InvalidStringEscape(_) | InvalidStringCharacter(_) =>
      @model.TraceError::new(
        E_SFV,
        "Malformed structured field: invalid string syntax",
      )
    InvalidBoolean(_) =>
      @model.TraceError::new(
        E_SFV,
        "Malformed structured field: invalid boolean syntax",
      )
    InvalidInteger(_) | IntegerOutOfRange(_) =>
      @model.TraceError::new(
        E_SFV,
        "Malformed structured field: invalid integer syntax",
      )
    InvalidDecimal(_) | DecimalOutOfRange(_) =>
      @model.TraceError::new(
        E_SFV,
        "Malformed structured field: invalid decimal syntax",
      )
    InvalidToken(_) =>
      @model.TraceError::new(
        E_SFV,
        "Malformed structured field: invalid token syntax",
      )
    InvalidByteSequence(_) =>
      @model.TraceError::new(
        E_SFV,
        "Malformed structured field: invalid byte sequence",
      )
    InvalidParameterKey(_) =>
      @model.TraceError::new(
        E_SFV,
        "Malformed structured field: invalid parameter key",
      )
    _ =>
      @model.TraceError::new(
        E_SFV,
        "Malformed Cache-Status structured field list",
      )
  }
}

///|
/// Parse one or more Cache-Status field value strings in order into structured
/// hop members, validating member types and enforcing the 128-hop limit.
pub fn parse_field_values(
  values : Array[String],
) -> Result[Array[ParsedMember], @model.TraceError] {
  if values.length() == 0 {
    return Err(
      @model.TraceError::new(
        E_NO_VALUE,
        "No Cache-Status field values provided",
      ),
    )
  }
  let result : Array[ParsedMember] = []
  let mut hop_index = 0
  for raw_val in values {
    let parsed = @sfv.parse_list(raw_val)
    match parsed {
      Err(e) => return Err(map_parse_error(e))
      Ok(members) => {
        if members.length() == 0 {
          return Err(
            @model.TraceError::new(
              E_NO_VALUE,
              "Cache-Status field value produced zero members",
            ),
          )
        }
        for m in members {
          hop_index = hop_index + 1
          if hop_index > MAX_HOPS {
            return Err(
              @model.TraceError::new(
                E_LIMIT,
                "Cache-Status exceeds maximum limit of 128 hops",
                hop_index=Some(hop_index),
              ),
            )
          }
          match m {
            InnerList(_) =>
              return Err(
                @model.TraceError::new(
                  E_MEMBER,
                  "Inner List is not a valid Cache-Status member; expected Token or String",
                  hop_index=Some(hop_index),
                ),
              )
            Item(item) => {
              let (name, kind) = match item.value {
                SfToken(t) => (t, @model.CacheNameKind::Token)
                SfString(s) => (s, @model.CacheNameKind::String)
                _ =>
                  return Err(
                    @model.TraceError::new(
                      E_MEMBER,
                      "Cache-Status member identifier must be a Token or String",
                      hop_index=Some(hop_index),
                    ),
                  )
              }
              let params : Array[ParsedParam] = []
              for p in item.parameters {
                params.push({
                  key: p.key,
                  value: convert_bare_item(p.value),
                })
              }
              result.push({ index: hop_index, name, name_kind: kind, params })
            }
          }
        }
      }
    }
  }
  Ok(result)
}
