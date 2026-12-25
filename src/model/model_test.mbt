///|
test "model_exit_code_priority" {
  let empty : Array[@model.Diagnostic] = []
  assert_eq(@model.compute_exit_code(empty), 0)
  let info_only : Array[@model.Diagnostic] = [
    {
      code: I_UNKNOWN_FWD,
      severity: Info,
      hop_index: 1,
      param_name: Some("fwd"),
      message: "Unrecognized fwd reason",
      suggestion: "Verify vendor extension token",
    },
  ]
  assert_eq(@model.compute_exit_code(info_only), 0)
  let with_warn : Array[@model.Diagnostic] = [
    info_only[0],
    {
      code: W_HIT_FWD,
      severity: Warning,
      hop_index: 1,
      param_name: Some("fwd"),
      message: "Both hit and fwd are set on the same hop",
      suggestion: "Remove conflicting hit or fwd parameter",
    },
  ]
  assert_eq(@model.compute_exit_code(with_warn), 1)
}

///|
test "model_enum_strings" {
  assert_eq(@model.ErrorCode::E_SFV.as_str(), "E_SFV")
  assert_eq(@model.DiagnosticCode::W_HIT_FWD.as_str(), "W_HIT_FWD")
  assert_eq(@model.HopAction::Conflict.as_str(), "conflict")
  assert_eq(@model.StatusSource::Inherited.as_str(), "inherited")
  assert_eq(@model.ForwardReason::UriMiss.as_str(), "uri-miss")
  assert_true(@model.ForwardReason::Stale.is_standard())
  assert_false(@model.ForwardReason::UnknownToken("vendor-new").is_standard())
}
