///|
extern "C" fn save_cursor() -> Unit = "save_cursor"

///|
extern "C" fn restore_cursor(pid : Int32) -> Unit = "restore_cursor"

///|
fn verify_input(
  win : @uia.Element,
  edit : @uia.Element,
  swatch : @uia.Element,
) -> Unit raise {
  let pid = win.process_id()
  save_cursor()
  defer restore_cursor(pid)
  let box = win.unique(@uia.by(automation_id="notify"))
  let pointer = win.unique(@uia.by(automation_id="pointer"))
  win.activate()
  edit.set_focus()
  @uia.wait_until(() => edit.has_keyboard_focus())
  try box.press(@uia.KeySpace) catch {
    ComError(..) => ()
    err => fail("\{err}")
  } noraise {
    _ => fail("sent input to a control without focus")
  }
  edit.type_text("MoonBit 中文 📝")
  @uia.wait_until(() => edit.value() == "MoonBit 中文 📝")
  edit.hotkey([@uia.KeyControl, 0x41])
  @uia.wait_until(() => {
    let s = edit.text_selection()
    s.length() == 1 && s[0].text() == "MoonBit 中文 📝"
  })
  edit.press(@uia.KeyBackspace)
  @uia.wait_until(() => edit.value() == "")
  println("PASS focus guard, physical Unicode input, Ctrl+A, Backspace")
  box.click()
  @uia.wait_until(() => box.toggle_state() is On) catch {
    err => fail("check failed, state=\{pointer.name()}, error=\{err}")
  }
  box.click()
  @uia.wait_until(() => box.toggle_state() is Off) catch {
    err => fail("uncheck failed, state=\{pointer.name()}, error=\{err}")
  }
  swatch.move_mouse(offset=(20, 10))
  let bounds = swatch.bounds()
  @uia.wait_until(() => @uia.cursor_position() == (bounds.x + 20, bounds.y + 10)) catch {
    err => fail("cursor failed, state=\{pointer.name()}, error=\{err}")
  }
  swatch.click(offset=(20, 10), double_click=true)
  @uia.wait_until(() => pointer.name() == "Double click") catch {
    err => fail("double click failed, state=\{pointer.name()}, error=\{err}")
  }
  swatch.wheel(-2)
  @uia.wait_until(() => pointer.name() == "Wheel -240") catch {
    err => fail("wheel failed, state=\{pointer.name()}, error=\{err}")
  }
  swatch.click(button=Right)
  @uia.wait_until(() => pointer.name() == "Right")
  swatch.click(button=Middle)
  @uia.wait_until(() => pointer.name() == "Middle")
  swatch.drag_to(swatch, from=(10, 10), to=(160, 10))
  @uia.wait_until(() => pointer.name() == "Dragged") catch {
    err => fail("drag failed, state=\{pointer.name()}, error=\{err}")
  }
  println("PASS checked mouse movement, clicks, double click, wheel and drag")
}
