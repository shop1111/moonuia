///|
fn verify_events(win : @uia.Element, edit : @uia.Element) -> Unit raise {
  let box = win.unique(@uia.by(automation_id="notify"))
  let button = win.unique(@uia.by(automation_id="change"))
  let props = edit.on_properties(
    [@uia.PropValueValue],
    scope=@uia.TreeScopeElement,
  )
  defer (props.close() catch { _ => () })
  let tiny = edit.on_properties([@uia.PropValueValue], capacity=1)
  defer (tiny.close() catch { _ => () })
  assert_true(props.next(timeout_ms=10) is None)
  for i in 0..<5 {
    let value = "事件 \{i}"
    edit.set_value(value)
    guard props.next(timeout_ms=3000) is Some(record) else {
      fail("value event timeout")
    }
    guard record.kind is PropertyChanged(30045, Str(text)) else {
      fail("wrong property")
    }
    assert_eq(record.process_id, win.process_id())
    assert_eq(record.automation_id, "editor")
    assert_true(record.runtime_id == edit.runtime_id())
    assert_eq(text, value)
    assert_true(record.callback_thread != 0)
  }
  @uia.wait_until(() => tiny.dropped() >= 4L)
  guard tiny.next() is Some(latest) else { fail("missing buffered value") }
  assert_true(latest.kind is PropertyChanged(30045, Str("事件 4")))
  props.close()
  props.close()
  try props.next() catch {
    ComError(..) => ()
    err => fail("\{err}")
  } noraise {
    _ => fail("closed queue accepted read")
  }
  edit.set_value("")
  println(
    "PASS property callbacks, latest value, overflow accounting and unsubscribe",
  )
  let focus = @uia.on_focus(process_id=win.process_id())
  defer (focus.close() catch { _ => () })
  box.set_focus()
  @uia.wait_until(() => {
    guard focus.next(timeout_ms=100) is Some(rec) else { return false }
    rec.kind is FocusChanged && rec.automation_id == "notify"
  })
  edit.set_focus()
  println("PASS process-scoped focus event")
  let invoked = win.on_event(@uia.EventInvoked)
  defer (invoked.close() catch { _ => () })
  let structure = win.on_structure()
  defer (structure.close() catch { _ => () })
  button.invoke()
  guard invoked.next(timeout_ms=3000) is Some(event) else {
    fail("invoke event timeout")
  }
  assert_true(
    event.kind is Automation(20009) && event.automation_id == "change",
  )
  guard structure.next(timeout_ms=4000) is Some(change) else {
    fail("structure event timeout")
  }
  assert_true(change.kind is StructureChanged(_))
  println("PASS automation and structure events")
}
