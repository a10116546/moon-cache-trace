///|
/// Analyze one or more Cache-Status field value strings (without header names)
/// and return a structured Report or TraceError.
pub fn analyze(
  values : Array[String],
  response_status~ : Int32? = None,
) -> Result[@model.Report, @model.TraceError] {
  match @input.check_values_size_limit(values) {
    Err(e) => return Err(e)
    Ok(_) => ()
  }
  match @sfv_adapter.parse_field_values(values) {
    Err(e) => Err(e)
    Ok(members) => @rules.evaluate_members(members, response_status)
  }
}

///|
/// Parse raw text (either raw field value lines or repeated `Cache-Status:`
/// header lines, bounded to 64 KiB) and analyze the resulting cache hops.
pub fn analyze_raw(
  raw : String,
  response_status~ : Int32? = None,
) -> Result[@model.Report, @model.TraceError] {
  match @input.extract_field_values(raw) {
    Err(e) => Err(e)
    Ok(values) => analyze(values, response_status~)
  }
}

///|
pub fn render_json(report : @model.Report) -> String {
  @report.to_json(report)
}

///|
pub fn render_text(report : @model.Report) -> String {
  @report.to_text(report)
}

///|
pub fn render_error(err : @model.TraceError) -> String {
  @report.error_to_text(err)
}

///|
pub fn render_text_zh(report : @model.Report) -> String {
  @report.to_text_zh(report)
}

///|
pub fn render_html(report : @model.Report) -> String {
  @report.to_html(report)
}
