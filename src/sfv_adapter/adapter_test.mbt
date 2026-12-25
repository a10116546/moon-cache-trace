///|
test "adapter_quoted_comma_and_repeated_lines" {
  let res = @sfv_adapter.parse_field_values([
    "Origin; hit",
    "\"Edge, CN\"; fwd=miss",
  ])
  match res {
    Ok(members) => {
      assert_eq(members.length(), 2)
      assert_eq(members[0].index, 1)
      assert_eq(members[0].name, "Origin")
      assert_eq(members[0].name_kind, @model.CacheNameKind::Token)
      assert_eq(members[1].index, 2)
      assert_eq(members[1].name, "Edge, CN")
      assert_eq(members[1].name_kind, @model.CacheNameKind::String)
    }
    Err(_) => fail("expected Ok")
  }
}

///|
test "adapter_rejects_inner_list_and_non_string_token_members" {
  let inner = @sfv_adapter.parse_field_values(["(A B)"])
  match inner {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_MEMBER)
    Ok(_) => fail("expected E_MEMBER for InnerList")
  }
  let num = @sfv_adapter.parse_field_values(["123"])
  match num {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_MEMBER)
    Ok(_) => fail("expected E_MEMBER for integer member")
  }
  let date_member = @sfv_adapter.parse_field_values(["@1659578233"])
  match date_member {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_MEMBER)
    Ok(_) => fail("expected E_MEMBER for RFC 9651 Date member")
  }
  let bad_syntax = @sfv_adapter.parse_field_values(["Edge; detail=\"broken"])
  match bad_syntax {
    Err(e) => assert_eq(e.code, @model.ErrorCode::E_SFV)
    Ok(_) => fail("expected E_SFV for broken string")
  }
}
