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
    "A; ttl=\"10\"",
    "A; hit=1",
    "A; fwd=\"miss\"",
    "A; key=token",
    "A; detail=1",
    "A; fwd=miss; stored=1",
    "A; fwd=miss; collapsed=\"no\"",
    "A; fwd=miss; fwd-status=\"304\"",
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
