// Field values from M. Nottingham, RFC 9211, section 3 (2022).
// https://www.rfc-editor.org/rfc/rfc9211.html#section-3
// Example 8 joins the two printed lines of a single field.
// Example 9 preserves the three distinct field lines.

///|
test "RFC 9211 section 3 example 1 - minimal hit" {
  let r = analyze_raw("Cache-Status: ExampleCache; hit").unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops.length(), 1)
  assert_eq(r.hops[0].name, "ExampleCache")
  assert_eq(r.hops[0].action, @model.HopAction::Hit)
  assert_eq(r.hops[0].ttl, None)
}

///|
test "RFC 9211 section 3 example 2 - hit with ttl" {
  let r = analyze_raw("Cache-Status: ExampleCache; hit; ttl=376").unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops[0].action, @model.HopAction::Hit)
  assert_eq(r.hops[0].ttl, Some(376L))
}

///|
test "RFC 9211 section 3 example 3 - stale hit" {
  let r = analyze_raw("Cache-Status: ExampleCache; hit; ttl=-412").unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops[0].action, @model.HopAction::Hit)
  assert_eq(r.hops[0].ttl, Some(-412L))
  assert_eq(r.hops[0].reason, None)
}

///|
test "RFC 9211 section 3 example 4 - a complete miss" {
  let r = analyze_raw("Cache-Status: ExampleCache; fwd=uri-miss").unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops[0].action, @model.HopAction::Forward)
  assert_eq(r.hops[0].reason, Some(@model.ForwardReason::UriMiss))
  assert_eq(r.hops[0].stored, None)
  assert_eq(r.hops[0].collapsed, None)
}

///|
test "RFC 9211 section 3 example 5 - validation" {
  let r = analyze_raw(
    "Cache-Status: ExampleCache; fwd=stale; fwd-status=304",
    response_status=Some(200),
  ).unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops[0].reason, Some(@model.ForwardReason::Stale))
  assert_eq(r.hops[0].next_status, Some(304))
  assert_eq(r.hops[0].status_source, @model.StatusSource::Explicit)
}

///|
test "RFC 9211 section 3 example 6 - successful collapse" {
  let r = analyze_raw("Cache-Status: ExampleCache; fwd=uri-miss; collapsed").unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops[0].reason, Some(@model.ForwardReason::UriMiss))
  assert_eq(r.hops[0].collapsed, Some(true))
  assert_eq(r.hops[0].stored, None)
}

///|
test "RFC 9211 section 3 example 7 - unsuccessful collapse" {
  let r = analyze_raw("Cache-Status: ExampleCache; fwd=uri-miss; collapsed=?0").unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops[0].reason, Some(@model.ForwardReason::UriMiss))
  assert_eq(r.hops[0].collapsed, Some(false))
  assert_eq(r.hops[0].stored, None)
}

///|
test "RFC 9211 section 3 example 8 - two hits" {
  let r = analyze_raw(
    "Cache-Status: OriginCache; hit; ttl=1100, \"CDN Company Here\"; hit; ttl=545",
  ).unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops.length(), 2)
  assert_eq(r.hops[0].name, "OriginCache")
  assert_eq(r.hops[0].action, @model.HopAction::Hit)
  assert_eq(r.hops[0].ttl, Some(1100L))
  assert_eq(r.hops[1].name, "CDN Company Here")
  assert_eq(r.hops[1].name_kind, @model.CacheNameKind::String)
  assert_eq(r.hops[1].action, @model.HopAction::Hit)
  assert_eq(r.hops[1].ttl, Some(545L))
}

///|
test "RFC 9211 section 3 example 9 - three separate fields" {
  let r = analyze_raw(
    "Cache-Status: ReverseProxyCache; hit\nCache-Status: ForwardProxyCache; fwd=uri-miss; collapsed; stored\nCache-Status: BrowserCache; fwd=uri-miss",
  ).unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops.length(), 3)
  assert_eq(r.hops[0].name, "ReverseProxyCache")
  assert_eq(r.hops[0].action, @model.HopAction::Hit)
  assert_eq(r.hops[1].name, "ForwardProxyCache")
  assert_eq(r.hops[1].reason, Some(@model.ForwardReason::UriMiss))
  assert_eq(r.hops[1].stored, Some(true))
  assert_eq(r.hops[1].collapsed, Some(true))
  assert_eq(r.hops[2].name, "BrowserCache")
  assert_eq(r.hops[2].reason, Some(@model.ForwardReason::UriMiss))
  assert_eq(r.hops[2].stored, None)
  assert_eq(r.hops[2].collapsed, None)
}
