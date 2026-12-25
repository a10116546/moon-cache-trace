///|
test "api_analyze_multi_and_revalidate" {
  let multi = analyze([
    "OriginCache; hit; ttl=120, CDN; fwd=uri-miss; stored",
  ])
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
