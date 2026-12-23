///|
test "key and mouse validation runs before every OS input call" {
  @uia.initialize()
  defer @uia.uninit()
  let e = @uia.root()
  e.release()
  for
    operation in [
      () => e.hotkey([]),
      () => e.hotkey([0x41, 0x41]),
      () => e.press(256),
      () => e.press(0),
      () => e.type_text("ignored\u0000text"),
      () => e.wheel(0),
      () => e.wheel(10001),
      () => e.drag_to(e, steps=0),
      () => e.drag_to(e, steps=129),
    ] {
    try operation() catch {
      InvalidArgument(_) => ()
      err => fail("\{err}")
    } noraise {
      _ => fail("invalid input accepted")
    }
  }
  expect_com_error(() => e.press(@uia.KeyEnter))
  expect_com_error(() => e.type_text("x"))
  expect_com_error(() => e.click())
  expect_com_error(() => e.move_mouse())
  expect_com_error(() => e.activate())
  expect_com_error(() => ignore(e.screenshot()))
  expect_com_error(() => ignore(e.document_range()))
  expect_com_error(() => ignore(e.text_selection()))
}
