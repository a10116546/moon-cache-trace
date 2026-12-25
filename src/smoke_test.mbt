///|
test "c0_sfv_smoke" {
  let ok = @sfv.parse_list("Origin; hit, \"Edge, CN\"; fwd=miss")
  match ok {
    Ok(members) => {
      assert_eq(members.length(), 2)
      match members[0] {
        Item(item) => assert_eq(item.value, @sfv.BareItem::SfToken("Origin"))
        _ => fail("expected Item for first member")
      }
      match members[1] {
        Item(item) => assert_eq(item.value, @sfv.BareItem::SfString("Edge, CN"))
        _ => fail("expected Item for second member")
      }
    }
    Err(_) => fail("expected Ok")
  }
  let bad = @sfv.parse_list("Edge; detail=\"broken")
  assert_true(bad is Err(_))
}
