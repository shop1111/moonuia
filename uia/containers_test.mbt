///|
test "bad container coordinates and percentages fail before COM access" {
  @uia.initialize()
  defer @uia.uninit()
  let e = @uia.root()
  e.release()
  for
    f in [
      () => ignore(e.cell(-1, 2)),
      () => ignore(e.cell(1, -1)),
      () => e.resize(1, 0),
      () => e.scroll(),
      () => e.scroll_to(),
      () => e.scroll_to(vertical=100.1),
      () => e.scroll_to(horizontal=-1.0),
      () => e.close_and_wait(timeout_ms=-1),
    ] {
    try f() catch {
      InvalidArgument(_) => ()
      err => fail("\{err}")
    } noraise {
      _ => fail("expected validation error")
    }
  }
  expect_com_error(() => ignore(e.selected_items()))
  expect_com_error(() => ignore(e.column_headers()))
  expect_com_error(() => ignore(e.grid_size()))
  expect_com_error(() => ignore(e.cell_position()))
  expect_com_error(() => ignore(e.scroll_state()))
}

///|
test "distinguish missing provider features from timeout and access errors" {
  let unsupported : @uia.UiaError = PatternNotSupported("Text")
  assert_true(unsupported.is_unsupported())
  for
    (code, expected) in [
      (0x80131515U, true),
      (0x80004001U, true),
      (0x80040204U, true),
      (0x80131505U, false),
      (0x80070005U, false),
    ] {
    let err : @uia.UiaError = ComError(
      op="provider",
      hr=code.reinterpret_as_int(),
      message="",
    )
    assert_eq(err.is_unsupported(), expected)
  }
}
