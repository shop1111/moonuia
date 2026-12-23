///|
extern "C" fn verify_start() -> Bool = "verify_start"

///|
/// Exercise only the dedicated fixture. Check both identifiers before acting.
fn main raise {
  assert_true(verify_start())
  let args = @env.args()
  guard args.length() == 3 else { fail("Run scripts/integration.ps1") }
  let pid = @string.parse_int(args[1])
  let hwnd = @string.parse_int64(args[2])
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let title = "moonuia fixture \{pid}"
  let win = @uia.from_handle(hwnd)
  assert_eq(win.process_id(), pid)
  assert_eq(win.name(), title)
  assert_true(@uia.wait_window(title~, process_id=pid).same(win))
  assert_eq(@uia.windows(process="powershell.exe", title~).length(), 1)
  assert_true(win.window_state() is Normal)
  win.set_window_state(Normal)
  println("PASS window identity and state")
  let swatch = win.unique(@uia.by(automation_id="swatch"))
  let image = swatch.screenshot()
  assert_true(
    image.pixel(image.region.width / 2, image.region.height / 2) ==
    Some((35, 104, 171)),
  )
  assert_true(
    image.pixel(-1, 0) is None && image.pixel(image.region.width, 0) is None,
  )
  let patch = image.crop({ ..image.region, width: 100, })
  assert_true(image.locate(patch) == Some(patch.region))
  let marked = image.outline(patch.region)
  assert_true(marked.pixel(0, 0) == Some((255, 70, 40)))
  assert_true(image.locate(marked) is None)
  let png = marked.png()
  assert_true(
    png.length() > 32 &&
    png[0] == 137 &&
    png[1] == 80 &&
    png[2] == 78 &&
    png[3] == 71,
  )
  println("PASS live template match, outline, screen pixels and in-memory PNG")
  let edit = win.unique(
    @uia.by(automation_id="editor", control_type=@uia.ControlEdit),
  )
  let r = edit.rect()
  assert_true(r[2] > 0.0 && r[3] > 0.0)
  let hit = @uia.from_point(
    (r[0] + r[2] / 2.0).to_int(),
    (r[1] + r[3] / 2.0).to_int(),
  )
  assert_eq(hit.process_id(), pid)
  edit.set_focus()
  @uia.wait_until(() => edit.has_keyboard_focus())
  guard @uia.focused_element() is Some(focus) else { fail("missing focus") }
  assert_true(focus.same(edit))
  assert_true(edit.is_keyboard_focusable())
  assert_false(edit.is_offscreen())
  assert_false(edit.is_read_only())
  assert_true(!edit.localized_control_type().is_empty())
  ignore(edit.help_text())
  assert_true(win.unique(@uia.by(automation_id="secret")).is_password())
  println("PASS screen point, focus and accessibility properties")
  let message = "MoonBit 你好 🌓"
  edit.set_value(message)
  assert_eq(edit.value(), message)
  assert_eq(edit.document_text(max_length=4), "Moon")
  assert_true(edit.document_text().contains(message))
  verify_text(edit)
  edit.set_value("")
  assert_eq(edit.value(), "")
  println("PASS Unicode Value and Text")
  verify_events(win, edit)
  verify_input(win, edit, swatch)
  let box = win.unique(@uia.by(automation_id="notify"))
  assert_true(box.supports(@uia.PatternToggle))
  assert_true(box.toggle_state() is Off)
  box.toggle()
  assert_true(box.toggle_state() is On)
  assert_false(box.supports(@uia.PatternValue))
  try box.value() catch {
    PatternNotSupported(_) => ()
    err => fail("unexpected error \{err}")
  } noraise {
    _ => fail("unsupported pattern returned a value")
  }
  let first = win.unique(@uia.by(automation_id="first"))
  let second = win.unique(@uia.by(automation_id="second"))
  first.select()
  second.scroll_into_view()
  second.add_to_selection()
  let choices = win.unique(@uia.by(automation_id="choices"))
  assert_eq(choices.selected_items().length(), 2)
  assert_true(first.is_selected() && second.is_selected())
  first.remove_from_selection()
  assert_false(first.is_selected())
  assert_true(second.is_selected())
  verify_containers(win, choices, second)
  println("PASS Toggle, unsupported pattern, SelectionItem and ScrollItem")
  let combo = win.unique(@uia.by(automation_id="options"))
  combo.expand()
  @uia.wait_until(() => combo.expand_state() is Expanded)
  combo.collapse()
  @uia.wait_until(() => combo.expand_state() is Collapsed)
  let slider = win.unique(@uia.by(automation_id="amount"))
  assert_eq(slider.range_min(), 0.0)
  assert_eq(slider.range_max(), 100.0)
  slider.set_range_value(42.0)
  assert_eq(slider.range_value(), 42.0)
  println("PASS ExpandCollapse and RangeValue")
  try win.unique(@uia.by(name="Apply", control_type=@uia.ControlButton)) catch {
    Ambiguous(2) => ()
    err => fail("\{err}")
  } noraise {
    _ => fail("duplicate labels must be ambiguous")
  }
  let result = win.unique(@uia.by(name="Waiting"))
  let cache = @uia.cache_request([@uia.PropName])
  let before = result.updated_cache(cache)
  win
  .unique(@uia.by(name="Apply", control_type=@uia.ControlButton, enabled=true))
  .invoke()
  let after = win.wait_for(@uia.by(name="Applied"))
  assert_true(after.same(result))
  assert_eq(before.cached_name(), "Waiting")
  assert_eq(before.updated_cache(cache).cached_name(), "Applied")
  win.wait_gone(@uia.by(name="Waiting"), timeout_ms=0)
  println("PASS Invoke, delayed wait, disambiguation and cache refresh")
  let partial = @uia.str_condition(
    @uia.PropName,
    "pPlIe",
    ignore_case=true,
    substring=true,
  )
  assert_true(win.unique(partial).same(result))
  let original = win.bounds()
  win.move_to(original.x + 12, original.y + 12)
  @uia.wait_until(() => win.bounds().x != original.x)
  win.resize(original.width + 20, original.height + 10)
  @uia.wait_until(() => win.bounds().width != original.width)
  println("PASS partial name matching and window move/resize")
  win.close_and_wait()
  println("PASS Window.Close")
  verify_classic(pid)
}
