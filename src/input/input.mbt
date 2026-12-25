///|
pub const MAX_INPUT_BYTES : Int32 = 65536

///|
fn is_ascii_ws(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\r' || c == '\n'
}

///|
fn trim_ascii(s : String) -> String {
  let chars = s.to_array()
  let mut start = 0
  let mut end = chars.length()
  while start < end && is_ascii_ws(chars[start]) {
    start = start + 1
  }
  while end > start && is_ascii_ws(chars[end - 1]) {
    end = end - 1
  }
  let buf = StringBuilder()
  for i = start; i < end; i = i + 1 {
    buf.write_char(chars[i])
  }
  buf.to_string()
}

///|
fn to_lower_ascii(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    let code = c.to_int()
    if code >= 65 && code <= 90 {
      buf.write_char(Int32::unsafe_to_char(code + 32))
    } else {
      buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
fn utf8_byte_length(s : String) -> Int32 {
  let mut total = 0
  for c in s {
    let cp = c.to_int()
    if cp <= 0x7F {
      total = total + 1
    } else if cp <= 0x7FF {
      total = total + 2
    } else if cp <= 0xFFFF {
      total = total + 3
    } else {
      total = total + 4
    }
  }
  total
}

///|
fn split_lines_crlf(raw : String) -> Array[String] {
  let lines : Array[String] = []
  let buf = StringBuilder()
  let chars = raw.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c == '\r' {
      lines.push(buf.to_string())
      buf.reset()
      if i + 1 < n && chars[i + 1] == '\n' {
        i = i + 2
      } else {
        i = i + 1
      }
    } else if c == '\n' {
      lines.push(buf.to_string())
      buf.reset()
      i = i + 1
    } else {
      buf.write_char(c)
      i = i + 1
    }
  }
  lines.push(buf.to_string())
  lines
}

///|
fn is_header_name_char(c : Char) -> Bool {
  let code = c.to_int()
  (code >= 65 && code <= 90) ||
  (code >= 97 && code <= 122) ||
  (code >= 48 && code <= 57) ||
  c == '-' ||
  c == '_'
}

///|
priv enum LineKind {
  CacheStatusHeader(String)
  OtherHeader
  RawValue(String)
}

///|
fn classify_line(line : String) -> LineKind {
  let chars = line.to_array()
  let mut colon_idx = -1
  let mut all_name_chars = true
  for i = 0; i < chars.length(); i = i + 1 {
    let c = chars[i]
    if c == ':' {
      colon_idx = i
      break
    }
    if !is_header_name_char(c) {
      all_name_chars = false
      break
    }
  }
  if colon_idx > 0 && all_name_chars {
    let name_buf = StringBuilder()
    for i = 0; i < colon_idx; i = i + 1 {
      name_buf.write_char(chars[i])
    }
    let name = to_lower_ascii(name_buf.to_string())
    if name == "cache-status" {
      let val_buf = StringBuilder()
      for i = colon_idx + 1; i < chars.length(); i = i + 1 {
        val_buf.write_char(chars[i])
      }
      CacheStatusHeader(trim_ascii(val_buf.to_string()))
      // A line like `Foo: bar` where Foo is a header token followed by colon+space
      // Note: SFV Byte Sequences start with `:` (colon_idx == 0), so colon_idx > 0 won't misclassify `:base64:`.
    } else if colon_idx + 1 < chars.length() && chars[colon_idx + 1] == ' ' {
      OtherHeader
    } else {
      RawValue(line)
    }
  } else {
    RawValue(line)
  }
}

///|
/// Parse raw file text (bounded to 64 KiB UTF-8) into an ordered list of
/// Cache-Status field value strings.
/// Supports either:
/// - raw field value lines (one or more non-empty lines), OR
/// - repeated `Cache-Status: <value>` header lines (case-insensitive).
/// Mixing modes or including unrelated HTTP headers returns E_SFV.
pub fn extract_field_values(
  raw : String,
) -> Result[Array[String], @model.TraceError] {
  if utf8_byte_length(raw) > MAX_INPUT_BYTES {
    return Err(
      @model.TraceError::new(
        E_LIMIT,
        "Input exceeds maximum size limit of 65536 bytes",
      ),
    )
  }
  // Strip UTF-8 BOM if present
  let cleaned = if raw.length() > 0 && raw.to_array()[0] == '\u{FEFF}' {
    let chars = raw.to_array()
    let buf = StringBuilder()
    for i = 1; i < chars.length(); i = i + 1 {
      buf.write_char(chars[i])
    }
    buf.to_string()
  } else {
    raw
  }
  let lines = split_lines_crlf(cleaned)
  let non_empty : Array[String] = []
  for l in lines {
    let t = trim_ascii(l)
    if t.length() > 0 {
      non_empty.push(t)
    }
  }
  if non_empty.length() == 0 {
    return Err(
      @model.TraceError::new(
        E_NO_VALUE,
        "Input contains no Cache-Status field value",
      ),
    )
  }
  let mut header_count = 0
  let mut raw_count = 0
  let values : Array[String] = []
  for line in non_empty {
    match classify_line(line) {
      CacheStatusHeader(val) => {
        header_count = header_count + 1
        if val.length() == 0 {
          return Err(
            @model.TraceError::new(
              E_NO_VALUE,
              "Cache-Status header line has an empty value",
            ),
          )
        }
        values.push(val)
      }
      OtherHeader =>
        return Err(
          @model.TraceError::new(
            E_SFV,
            "Unrelated HTTP header line is not permitted in input",
          ),
        )
      RawValue(val) => {
        raw_count = raw_count + 1
        values.push(val)
      }
    }
  }
  if header_count > 0 && raw_count > 0 {
    return Err(
      @model.TraceError::new(
        E_SFV,
        "Cannot mix Cache-Status header lines with raw field value lines",
      ),
    )
  }
  Ok(values)
}

///|
/// Enforce the 64 KiB UTF-8 size budget across an array of field values
/// (counting UTF-8 bytes of each entry plus 1 byte per line boundary).
pub fn check_values_size_limit(
  values : Array[String],
) -> Result[Unit, @model.TraceError] {
  let mut total = 0
  for i = 0; i < values.length(); i = i + 1 {
    if i > 0 {
      total = total + 1
    }
    total = total + utf8_byte_length(values[i])
    if total > MAX_INPUT_BYTES {
      return Err(
        @model.TraceError::new(
          E_LIMIT,
          "Input exceeds maximum size limit of 65536 bytes",
        ),
      )
    }
  }
  Ok(())
}
