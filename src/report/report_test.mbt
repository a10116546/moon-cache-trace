///|
test "report_json_and_secret_redaction" {
  let hop : @model.Hop = {
    index: 1,
    name: "A",
    name_kind: Token,
    action: Hit,
    hit: Some(true),
    reason: None,
    next_status: None,
    status_source: Unknown,
    ttl: None,
    stored: None,
    collapsed: None,
    has_key: true,
    has_detail: true,
    extensions: ["x-v"],
  }
  let r : @model.Report = {
    schema_version: 1,
    hops: [hop],
    diagnostics: [],
    exit_code: 0,
  }
  let js = @report.to_json(r)
  assert_true(js.contains("\"schema_version\":1"))
  assert_true(js.contains("\"has_key\":true"))
  assert_true(js.contains("\"has_detail\":true"))
  assert_true(js.contains("\"extensions\":[\"x-v\"]"))
  let txt = @report.to_text(r)
  assert_true(txt.contains("key=<redacted>"))
  assert_true(txt.contains("detail=<redacted>"))
  assert_true(txt.contains("ext=[x-v]"))
}
