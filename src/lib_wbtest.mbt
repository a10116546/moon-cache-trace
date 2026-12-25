///|
test "api_analyze_multi_and_revalidate" {
  let multi = analyze(["OriginCache; hit; ttl=120, CDN; fwd=uri-miss; stored"])
  match multi {
    Ok(r) => {
      assert_eq(r.exit_code, 0)
      assert_eq(r.hops.length(), 2)
      assert_eq(r.hops[0].name, "OriginCache")
      assert_eq(r.hops[0].ttl, Some(120L))
      assert_eq(r.hops[1].name, "CDN")
      assert_eq(r.hops[1].reason, Some(@model.ForwardReason::UriMiss))
      assert_eq(r.hops[1].stored, Some(true))
    }
    Err(_) => fail("expected Ok for multi")
  }
  let reval = analyze_raw(
    "Cache-Status: Edge; fwd=stale; fwd-status=304\n",
    response_status=Some(200),
  )
  match reval {
    Ok(r) => {
      assert_eq(r.exit_code, 0)
      assert_eq(r.hops[0].next_status, Some(304))
      assert_eq(r.hops[0].status_source, @model.StatusSource::Explicit)
    }
    Err(_) => fail("expected Ok for revalidate")
  }
}

///|
test "api_analyze_enforces_64k_limit" {
  // Single entry: 65536 bytes passes, 65537 bytes fails with E_LIMIT
  let prefix = "A; hit"
  let pad_ok = StringBuilder()
  pad_ok.write_string(prefix)
  for i = 0; i < 65536 - prefix.length(); i = i + 1 {
    pad_ok.write_char(' ')
  }
  assert_true(analyze([pad_ok.to_string()]) is Ok(_))
  pad_ok.write_char(' ')
  match analyze([pad_ok.to_string()]) {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_LIMIT)
    Ok(_) => fail("expected E_LIMIT for 65537-byte single entry in analyze()")
  }
  // Multi-entry boundary: 32768 + 1 (separator) + 32767 = 65536 passes; +1 fails
  let half1 = StringBuilder()
  half1.write_string(prefix)
  for i = 0; i < 32768 - prefix.length(); i = i + 1 {
    half1.write_char(' ')
  }
  let half2 = StringBuilder()
  half2.write_string(prefix)
  for i = 0; i < 32767 - prefix.length(); i = i + 1 {
    half2.write_char(' ')
  }
  assert_true(analyze([half1.to_string(), half2.to_string()]) is Ok(_))
  half2.write_char(' ')
  match analyze([half1.to_string(), half2.to_string()]) {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_LIMIT)
    Ok(_) => fail("expected E_LIMIT for 65537-byte multi entry in analyze()")
  }
}
