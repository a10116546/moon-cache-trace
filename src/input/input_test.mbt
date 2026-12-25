///|
test "input_raw_and_header_modes" {
  let single = @input.extract_field_values("Edge; hit\r\n")
  assert_eq(single, Ok(["Edge; hit"]))
  let repeated = @input.extract_field_values(
    "Cache-Status: Origin; hit\r\ncache-status: \"Edge, CN\"; fwd=miss\n",
  )
  assert_eq(repeated, Ok(["Origin; hit", "\"Edge, CN\"; fwd=miss"]))
}

///|
test "input_empty_and_mixed_errors" {
  let empty = @input.extract_field_values("   \r\n\t  ")
  match empty {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_NO_VALUE)
    Ok(_) => fail("expected E_NO_VALUE")
  }
  let mixed = @input.extract_field_values(
    "Cache-Status: A; hit\nB; fwd=miss\n",
  )
  match mixed {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_SFV)
    Ok(_) => fail("expected E_SFV for mixed mode")
  }
  let other = @input.extract_field_values("Content-Type: text/plain\n")
  match other {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_SFV)
    Ok(_) => fail("expected E_SFV for unrelated header")
  }
}

///|
test "input_size_limit_64k" {
  let buf = StringBuilder()
  for i = 0; i < 65537; i = i + 1 {
    buf.write_char('a')
  }
  let res = @input.extract_field_values(buf.to_string())
  match res {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_LIMIT)
    Ok(_) => fail("expected E_LIMIT")
  }
}
