///|
test "C01_single_hop_hit" {
  let r = analyze_raw("Edge; hit").unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops.length(), 1)
  assert_eq(r.hops[0].name, "Edge")
  assert_eq(r.hops[0].hit, Some(true))
  assert_eq(r.hops[0].ttl, None)
}

///|
test "C02_quoted_comma_in_cache_name" {
  let r = analyze_raw("Origin; hit, \"Edge, CN\"; fwd=miss").unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops.length(), 2)
  assert_eq(r.hops[0].name, "Origin")
  assert_eq(r.hops[1].name, "Edge, CN")
  assert_eq(r.hops[1].name_kind, @model.CacheNameKind::String)
}

///|
test "C03_repeated_header_lines_preserve_order_and_duplicates" {
  let raw = "Cache-Status: A; hit\nCache-Status: A; fwd=miss\n"
  let r = analyze_raw(raw).unwrap()
  assert_eq(r.exit_code, 0)
  assert_eq(r.hops.length(), 2)
  assert_eq(r.hops[0].name, "A")
  assert_eq(r.hops[0].action, @model.HopAction::Hit)
  assert_eq(r.hops[1].name, "A")
  assert_eq(r.hops[1].action, @model.HopAction::Forward)
}

///|
test "C04_C05_C06_empty_syntax_and_member_errors" {
  match analyze_raw("   \r\n  ") {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_NO_VALUE)
    Ok(_) => fail("C04 expected E_NO_VALUE")
  }
  match analyze_raw("Edge; detail=\"broken") {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_SFV)
    Ok(_) => fail("C05 expected E_SFV")
  }
  match analyze_raw("(A B)") {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_MEMBER)
    Ok(_) => fail("C06 expected E_MEMBER for InnerList")
  }
  match analyze_raw("123") {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_MEMBER)
    Ok(_) => fail("C06 expected E_MEMBER for Integer")
  }
}

///|
test "C07_C08_C09_negative_ttl_zero_ttl_and_revalidate" {
  let r7 = analyze_raw("ExampleCache; hit; ttl=-412").unwrap()
  assert_eq(r7.exit_code, 0)
  assert_eq(r7.hops[0].action, @model.HopAction::Hit)
  assert_eq(r7.hops[0].ttl, Some(-412L))
  assert_eq(r7.hops[0].reason, None)
  let r8 = analyze_raw("A; hit; ttl=0").unwrap()
  assert_eq(r8.hops[0].ttl, Some(0L))
  let r9 = analyze_raw(
    "A; fwd=stale; fwd-status=304",
    response_status=Some(200),
  ).unwrap()
  assert_eq(r9.hops[0].action, @model.HopAction::Forward)
  assert_eq(r9.hops[0].reason, Some(@model.ForwardReason::Stale))
  assert_eq(r9.hops[0].next_status, Some(304))
  assert_eq(r9.hops[0].status_source, @model.StatusSource::Explicit)
}

///|
test "C10_all_eight_standard_forward_reasons" {
  let pairs : Array[(String, @model.ForwardReason)] = [
    ("bypass", Bypass),
    ("method", Method),
    ("uri-miss", UriMiss),
    ("vary-miss", VaryMiss),
    ("miss", Miss),
    ("request", Request),
    ("stale", Stale),
    ("partial", Partial),
  ]
  for pair in pairs {
    let (tok, expected) = pair
    let r = analyze(["A; fwd=" + tok]).unwrap()
    assert_eq(r.exit_code, 0)
    assert_eq(r.hops[0].reason, Some(expected))
    assert_eq(r.diagnostics.length(), 0)
  }
}

///|
test "C11_C12_C13_C14_status_inheritance_and_collapsed_stored" {
  let r11 = analyze(["A; fwd=miss"], response_status=Some(200)).unwrap()
  assert_eq(r11.hops[0].next_status, Some(200))
  assert_eq(r11.hops[0].status_source, @model.StatusSource::Inherited)
  let r12 = analyze(["A; fwd=miss"]).unwrap()
  assert_eq(r12.hops[0].next_status, None)
  assert_eq(r12.hops[0].status_source, @model.StatusSource::Unknown)
  let r13 = analyze(["A; fwd=uri-miss; collapsed=?0"]).unwrap()
  assert_eq(r13.hops[0].collapsed, Some(false))
  let r14 = analyze(["A; fwd=miss; stored; collapsed"]).unwrap()
  assert_eq(r14.hops[0].stored, Some(true))
  assert_eq(r14.hops[0].collapsed, Some(true))
}

///|
test "C15_C16_conflicts_and_needs_fwd" {
  let r15 = analyze(["Edge; hit; fwd=miss"]).unwrap()
  assert_eq(r15.exit_code, 1)
  assert_eq(r15.hops[0].action, @model.HopAction::Conflict)
  assert_eq(r15.diagnostics[0].code, @model.DiagnosticCode::W_HIT_FWD)
  let r16 = analyze(["A; hit; stored; collapsed; fwd-status=200"]).unwrap()
  assert_eq(r16.exit_code, 1)
  assert_eq(r16.hops[0].action, @model.HopAction::Hit)
  assert_eq(r16.diagnostics.length(), 3)
  assert_eq(r16.diagnostics[0].code, @model.DiagnosticCode::W_NEEDS_FWD)
  assert_eq(r16.diagnostics[1].code, @model.DiagnosticCode::W_NEEDS_FWD)
  assert_eq(r16.diagnostics[2].code, @model.DiagnosticCode::W_NEEDS_FWD)
}

///|
test "C17_C18_C23_parameter_type_checks_no_raw_echo" {
  let cases = [
    ("A; ttl=\"SECRET_TTL\"", "SECRET_TTL"),
    ("A; hit=1", "1"),
    ("A; fwd=\"SECRET_FWD\"", "SECRET_FWD"),
    ("A; key=SECRET_TOK", "SECRET_TOK"),
    ("A; detail=1", "1"),
    ("A; fwd=miss; stored=1", "1"),
    ("A; fwd=miss; collapsed=\"SECRET_NO\"", "SECRET_NO"),
    ("A; fwd=miss; fwd-status=\"SECRET_304\"", "SECRET_304"),
  ]
  for pair in cases {
    let (hdr, secret) = pair
    match analyze([hdr]) {
      Err(e) => {
        assert_eq(e.code, @model.ErrorCode::E_TYPE)
        if secret.length() > 2 {
          assert_false(render_error(e).contains(secret))
        }
      }
      Ok(_) => fail("expected E_TYPE for " + hdr)
    }
  }
}

///|
test "C19_C20_C21_C22_minimal_explicit_false_and_extensions" {
  let r19 = analyze(["A"]).unwrap()
  assert_eq(r19.exit_code, 0)
  assert_eq(r19.hops[0].action, @model.HopAction::Unknown)
  let r20 = analyze(["A; hit=?0"]).unwrap()
  assert_eq(r20.exit_code, 0)
  assert_eq(r20.hops[0].hit, Some(false))
  assert_eq(r20.hops[0].action, @model.HopAction::Unknown)
  let r21 = analyze(["A; hit; x-vendor=fast"]).unwrap()
  assert_eq(r21.exit_code, 0)
  assert_eq(r21.hops[0].extensions, ["x-vendor"])
  assert_false(render_json(r21).contains("fast"))
  let r22 = analyze(["A; fwd=vendor-new"]).unwrap()
  assert_eq(r22.exit_code, 0)
  assert_eq(
    r22.hops[0].reason,
    Some(@model.ForwardReason::UnknownToken("vendor-new")),
  )
  assert_eq(r22.diagnostics.length(), 1)
  assert_eq(r22.diagnostics[0].code, @model.DiagnosticCode::I_UNKNOWN_FWD)
}

///|
test "C24_secret_redaction_across_all_renderers" {
  let r = analyze_raw(
    "A; hit; key=\"SECRET_001\"; detail=\"SECRET_002\"; x-v=\"SECRET_003\"",
  ).unwrap()
  assert_eq(r.exit_code, 0)
  let js = render_json(r)
  let txt = render_text(r)
  for secret in ["SECRET_001", "SECRET_002", "SECRET_003"] {
    assert_false(js.contains(secret))
    assert_false(txt.contains(secret))
  }
  assert_true(r.hops[0].has_key)
  assert_true(r.hops[0].has_detail)
  assert_eq(r.hops[0].extensions, ["x-v"])
}

///|
test "C29_C30_size_and_128_hop_limits" {
  let hops_128 : Array[String] = []
  for i = 0; i < 128; i = i + 1 {
    hops_128.push("A; hit")
  }
  let ok128 = analyze(hops_128).unwrap()
  assert_eq(ok128.exit_code, 0)
  assert_eq(ok128.hops.length(), 128)
  hops_128.push("A; hit")
  match analyze(hops_128) {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_LIMIT)
    Ok(_) => fail("expected E_LIMIT on 129th hop")
  }
}

///|
test "C31_determinism_50x_and_truncation_safety" {
  let sample = "OriginCache; hit; ttl=120, CDN; fwd=uri-miss; stored"
  let baseline = render_json(analyze_raw(sample).unwrap())
  for i = 0; i < 50; i = i + 1 {
    let cur = render_json(analyze_raw(sample).unwrap())
    assert_eq(cur, baseline)
  }
  // Truncated quoted string must deterministically return E_SFV
  match analyze_raw("Edge; detail=\"unterminated") {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_SFV)
    Ok(_) => fail("expected E_SFV on truncated quote")
  }
}

///|
test "C32_rfc9211_section3_all_nine_examples" {
  // All 9 RFC 9211 Section 3 examples verified individually:
  // 1. Minimal hit
  let ex1 = analyze(["ExampleCache; hit"]).unwrap()
  assert_eq(ex1.hops.length(), 1)
  assert_eq(ex1.hops[0].action, @model.HopAction::Hit)
  assert_eq(ex1.hops[0].ttl, None)
  // 2. Hit with positive TTL
  let ex2 = analyze(["ExampleCache; hit; ttl=376"]).unwrap()
  assert_eq(ex2.hops.length(), 1)
  assert_eq(ex2.hops[0].action, @model.HopAction::Hit)
  assert_eq(ex2.hops[0].ttl, Some(376L))
  // 3. Stale hit with negative TTL
  let ex3 = analyze(["ExampleCache; hit; ttl=-412"]).unwrap()
  assert_eq(ex3.hops.length(), 1)
  assert_eq(ex3.hops[0].action, @model.HopAction::Hit)
  assert_eq(ex3.hops[0].ttl, Some(-412L))
  // 4. Forwarded on uri-miss and stored
  let ex4 = analyze(["ExampleCache; fwd=uri-miss; stored"]).unwrap()
  assert_eq(ex4.hops.length(), 1)
  assert_eq(ex4.hops[0].action, @model.HopAction::Forward)
  assert_eq(ex4.hops[0].reason, Some(@model.ForwardReason::UriMiss))
  assert_eq(ex4.hops[0].stored, Some(true))
  assert_eq(ex4.hops[0].collapsed, None)
  // 5. Forwarded with collapsed=?1 and stored
  let ex5 = analyze(["ExampleCache; fwd=uri-miss; collapsed; stored"]).unwrap()
  assert_eq(ex5.hops.length(), 1)
  assert_eq(ex5.hops[0].collapsed, Some(true))
  assert_eq(ex5.hops[0].stored, Some(true))
  // 6. Forwarded with collapsed=?0 (collapse attempted/failed) and stored
  let ex6 = analyze(["ExampleCache; fwd=uri-miss; collapsed=?0; stored"]).unwrap()
  assert_eq(ex6.hops.length(), 1)
  assert_eq(ex6.hops[0].collapsed, Some(false))
  assert_eq(ex6.hops[0].stored, Some(true))
  // 7. Revalidation of stale response with 304
  let ex7 = analyze(["ExampleCache; fwd=stale; fwd-status=304"]).unwrap()
  assert_eq(ex7.hops.length(), 1)
  assert_eq(ex7.hops[0].reason, Some(@model.ForwardReason::Stale))
  assert_eq(ex7.hops[0].next_status, Some(304))
  assert_eq(ex7.hops[0].status_source, @model.StatusSource::Explicit)
  // 8. Multi-hop single header (OriginCache hit + CDN forward)
  let ex8 = analyze([
    "OriginCache; hit, \"CDN Company Here\"; fwd=uri-miss; collapsed; stored",
  ]).unwrap()
  assert_eq(ex8.hops.length(), 2)
  assert_eq(ex8.hops[0].name, "OriginCache")
  assert_eq(ex8.hops[0].action, @model.HopAction::Hit)
  assert_eq(ex8.hops[1].name, "CDN Company Here")
  assert_eq(ex8.hops[1].name_kind, @model.CacheNameKind::String)
  assert_eq(ex8.hops[1].action, @model.HopAction::Forward)
  // 9. Three-hop repeated Cache-Status header lines
  let ex9 = analyze_raw(
    "Cache-Status: OriginCache; hit\nCache-Status: \"CDN Company Here\"; fwd=uri-miss; collapsed; stored\nCache-Status: \"ReverseProxyCache\"; fwd=uri-miss; collapsed; stored\n",
  ).unwrap()
  assert_eq(ex9.hops.length(), 3)
  assert_eq(ex9.hops[0].name, "OriginCache")
  assert_eq(ex9.hops[1].name, "CDN Company Here")
  assert_eq(ex9.hops[2].name, "ReverseProxyCache")
  assert_eq(ex9.hops[2].name_kind, @model.CacheNameKind::String)
  assert_eq(ex9.hops[2].reason, Some(@model.ForwardReason::UriMiss))
  assert_eq(ex9.hops[2].collapsed, Some(true))
  assert_eq(ex9.hops[2].stored, Some(true))
}
