///|
test "rules_ttl_negative_and_zero_and_revalidate" {
  let m1 = @sfv_adapter.parse_field_values(["ExampleCache; hit; ttl=-412"]).unwrap()
  let r1 = @rules.evaluate_members(m1, None).unwrap()
  assert_eq(r1.exit_code, 0)
  assert_eq(r1.hops[0].action, @model.HopAction::Hit)
  assert_eq(r1.hops[0].ttl, Some(-412L))
  let m2 = @sfv_adapter.parse_field_values(["A; hit; ttl=0"]).unwrap()
  let r2 = @rules.evaluate_members(m2, None).unwrap()
  assert_eq(r2.hops[0].ttl, Some(0L))
  let m3 = @sfv_adapter.parse_field_values(["A; fwd=stale; fwd-status=304"]).unwrap()
  let r3 = @rules.evaluate_members(m3, Some(200)).unwrap()
  assert_eq(r3.exit_code, 0)
  assert_eq(r3.hops[0].action, @model.HopAction::Forward)
  assert_eq(r3.hops[0].reason, Some(@model.ForwardReason::Stale))
  assert_eq(r3.hops[0].next_status, Some(304))
  assert_eq(r3.hops[0].status_source, @model.StatusSource::Explicit)
}

///|
test "rules_conflicts_and_needs_fwd" {
  let m_conflict = @sfv_adapter.parse_field_values(["Edge; hit; fwd=miss"]).unwrap()
  let r_conflict = @rules.evaluate_members(m_conflict, None).unwrap()
  assert_eq(r_conflict.exit_code, 1)
  assert_eq(r_conflict.hops[0].action, @model.HopAction::Conflict)
  assert_eq(r_conflict.diagnostics.length(), 1)
  assert_eq(r_conflict.diagnostics[0].code, @model.DiagnosticCode::W_HIT_FWD)
  let m_needs = @sfv_adapter.parse_field_values([
    "A; hit; stored; collapsed; fwd-status=200",
  ]).unwrap()
  let r_needs = @rules.evaluate_members(m_needs, None).unwrap()
  assert_eq(r_needs.exit_code, 1)
  assert_eq(r_needs.hops[0].action, @model.HopAction::Hit)
  assert_eq(r_needs.diagnostics.length(), 3)
  for d in r_needs.diagnostics {
    assert_eq(d.code, @model.DiagnosticCode::W_NEEDS_FWD)
  }
}

///|
test "rules_type_errors_and_redaction" {
  let cases = [
    "A; ttl=\"10\"", "A; hit=1", "A; fwd=\"miss\"", "A; key=token", "A; detail=1",
    "A; fwd=miss; stored=1", "A; fwd=miss; collapsed=\"no\"", "A; fwd=miss; fwd-status=\"304\"",
  ]
  for c in cases {
    let members = @sfv_adapter.parse_field_values([c]).unwrap()
    match @rules.evaluate_members(members, None) {
      Err(e) => {
        assert_eq(e.code, @model.ErrorCode::E_TYPE)
        assert_eq(e.hop_index, Some(1))
        assert_true(e.param_name is Some(_))
      }
      Ok(_) => fail("expected E_TYPE for: " + c)
    }
  }
}

///|
test "rules_fwd_status_range_and_overflow" {
  // Valid boundary HTTP status codes: 100 and 599
  let m100 = @sfv_adapter.parse_field_values(["A; fwd=miss; fwd-status=100"]).unwrap()
  let r100 = @rules.evaluate_members(m100, None).unwrap()
  assert_eq(r100.exit_code, 0)
  assert_eq(r100.hops[0].next_status, Some(100))
  let m599 = @sfv_adapter.parse_field_values(["A; fwd=miss; fwd-status=599"]).unwrap()
  let r599 = @rules.evaluate_members(m599, None).unwrap()
  assert_eq(r599.exit_code, 0)
  assert_eq(r599.hops[0].next_status, Some(599))
  // Invalid status codes including 32-bit overflow (4294967500 -> 204 if narrowed before check)
  let invalid_cases = [
    "A; fwd=miss; fwd-status=-1", "A; fwd=miss; fwd-status=99", "A; fwd=miss; fwd-status=600",
    "A; fwd=miss; fwd-status=4294967500",
  ]
  for c in invalid_cases {
    let members = @sfv_adapter.parse_field_values([c]).unwrap()
    match @rules.evaluate_members(members, None) {
      Err(e) => {
        assert_eq(e.code, @model.ErrorCode::E_TYPE)
        assert_eq(e.hop_index, Some(1))
        assert_eq(e.param_name, Some("fwd-status"))
      }
      Ok(_) => fail("expected E_TYPE for out-of-range fwd-status: " + c)
    }
  }
  // External response_status out of range must also return E_TYPE
  let m_ext = @sfv_adapter.parse_field_values(["A; fwd=miss"]).unwrap()
  for bad_st in [-1, 99, 600] {
    match @rules.evaluate_members(m_ext, Some(bad_st)) {
      Err(e) => assert_eq(e.code, @model.ErrorCode::E_TYPE)
      Ok(_) => fail("expected E_TYPE for out-of-range external status")
    }
  }
}

///|
test "rules_conservative_multihop_status_inheritance_and_hit_false_fwd" {
  // Upstream fwd followed by downstream hit must NOT inherit final HTTP 200
  let m1 = @sfv_adapter.parse_field_values(["A; fwd=miss, B; hit"]).unwrap()
  let r1 = @rules.evaluate_members(m1, Some(200)).unwrap()
  assert_eq(r1.exit_code, 0)
  assert_eq(r1.hops[0].next_status, None)
  assert_eq(r1.hops[0].status_source, @model.StatusSource::Unknown)
  assert_eq(r1.hops[1].action, @model.HopAction::Hit)
  // Upstream fwd followed by downstream fwd with explicit 304:
  // upstream stays unknown, downstream keeps explicit 304
  let m2 = @sfv_adapter.parse_field_values([
    "A; fwd=miss, B; fwd=stale; fwd-status=304",
  ]).unwrap()
  let r2 = @rules.evaluate_members(m2, Some(200)).unwrap()
  assert_eq(r2.hops[0].next_status, None)
  assert_eq(r2.hops[0].status_source, @model.StatusSource::Unknown)
  assert_eq(r2.hops[1].next_status, Some(304))
  assert_eq(r2.hops[1].status_source, @model.StatusSource::Explicit)
  // Outermost (last) hop with fwd and no explicit fwd-status inherits external 200
  let m3 = @sfv_adapter.parse_field_values(["A; hit, B; fwd=miss"]).unwrap()
  let r3 = @rules.evaluate_members(m3, Some(200)).unwrap()
  assert_eq(r3.hops[1].next_status, Some(200))
  assert_eq(r3.hops[1].status_source, @model.StatusSource::Inherited)
  // hit=?0 alongside fwd=miss keeps Forward action, exit 0, and emits non-blocking info
  let m4 = @sfv_adapter.parse_field_values(["A; hit=?0; fwd=miss"]).unwrap()
  let r4 = @rules.evaluate_members(m4, None).unwrap()
  assert_eq(r4.exit_code, 0)
  assert_eq(r4.hops[0].action, @model.HopAction::Forward)
  assert_eq(r4.diagnostics.length(), 1)
  assert_eq(r4.diagnostics[0].code, @model.DiagnosticCode::I_HIT_FALSE_WITH_FWD)
}
