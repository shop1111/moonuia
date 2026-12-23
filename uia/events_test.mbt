///|
test "event subscriptions reject invalid parameters without registration" {
  @uia.initialize()
  defer @uia.uninit()
  let e = @uia.root()
  for
    f in [
      () => e.on_event(20005),
      () => e.on_properties([]),
      () => e.on_structure(capacity=0),
      () => e.on_event(20009, scope=10),
      () => @uia.on_focus(process_id=0),
    ] {
    try f() catch {
      InvalidArgument(_) => ()
      err => fail("\{err}")
    } noraise {
      _ => fail("invalid subscription succeeded")
    }
  }
}

///|
test "subscription released by final shutdown stays invalid after reinitialization" {
  @uia.initialize()
  let root = @uia.root()
  let s = root.on_event(@uia.EventInvoked, scope=@uia.TreeScopeElement)
  root.release()
  assert_true(s.next(timeout_ms=5) is None)
  assert_eq(s.dropped(), 0L)
  @uia.uninit()
  @uia.initialize()
  defer @uia.uninit()
  expect_com_error(() => ignore(s.next()))
  expect_com_error(() => ignore(s.dropped()))
  s.close()
  s.close()
}

///|
test "independent removal and scoped teardown of repeated listeners" {
  @uia.initialize()
  defer @uia.uninit()
  let e = @uia.root()
  for _ in 0..<20 {
    let first = e.on_event(@uia.EventInvoked, scope=1)
    let other = e.on_event(@uia.EventInvoked, scope=1)
    first.close()
    assert_true(other.next() is None)
    other.close()
  }
}
