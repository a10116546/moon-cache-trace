///|
fn opt_status(status : Int32) -> Int32? {
  if status == 0 {
    None
  } else {
    Some(status)
  }
}

///|
fn json_escape_simple(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    match c {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      _ => buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
/// Browser JS export: returns JSON object `{ok: true, report: ...}` or `{ok: false, code, message}`.
pub fn analyze_json(raw : String, status : Int32) -> String {
  match @mct.analyze_raw(raw, response_status=opt_status(status)) {
    Ok(r) => "{\"ok\":true,\"report\":" + @mct.render_json(r) + "}"
    Err(e) =>
      "{\"ok\":false,\"code\":\"" +
      e.code.as_str() +
      "\",\"message\":\"" +
      json_escape_simple(e.message) +
      "\"}"
  }
}

///|
/// Browser JS export: returns Chinese terminal trace or formatted error.
pub fn analyze_zh(raw : String, status : Int32) -> String {
  match @mct.analyze_raw(raw, response_status=opt_status(status)) {
    Ok(r) => @mct.render_text_zh(r)
    Err(e) => @mct.render_error(e)
  }
}

///|
/// Browser JS export: returns standalone HTML report or empty string on error.
pub fn analyze_html(raw : String, status : Int32) -> String {
  match @mct.analyze_raw(raw, response_status=opt_status(status)) {
    Ok(r) => @mct.render_html(r)
    Err(_) => ""
  }
}
