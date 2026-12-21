///|
test "wait probes once even for a zero timeout and stops on success" {
  let mut n = 0
  @uia.wait_until(
    () => {
      n += 1
      true
    },
    timeout_ms=0,
  )
  assert_eq(n, 1)
  @uia.wait_until(
    () => {
      n += 1
      n == 4
    },
    interval_ms=1,
  )
  assert_eq(n, 4)
  try @uia.wait_until(() => false, timeout_ms=0) catch {
    Timeout(0) => ()
    err => fail("\{err}")
  } noraise {
    _ => fail("expected timeout")
  }
}

///|
test "wait rejects invalid budgets and propagates provider failures" {
  for (timeout, interval) in [(-1, 50), (1, 0), (1, -1)] {
    try
      @uia.wait_until(() => true, timeout_ms=timeout, interval_ms=interval)
    catch {
      InvalidArgument(_) => ()
      err => fail("\{err}")
    } noraise {
      _ => fail("expected invalid argument")
    }
  }
  try @uia.wait_until(() => raise NotFound("gone")) catch {
    NotFound("gone") => ()
    err => fail("\{err}")
  } noraise {
    _ => fail("expected not found")
  }
}

///|
test "compose conditions without traversing other applications" {
  @uia.initialize()
  defer @uia.uninit()
  let e = @uia.root()
  let yes = @uia.by(
    name=e.name(),
    control_type=e.control_type(),
    enabled=e.is_enabled(),
    offscreen=e.is_offscreen(),
  )
  let no = @uia.not_condition(yes)
  let combined = @uia.or_condition(yes, no)
  assert_true(e.unique(yes, scope=@uia.TreeScopeElement).same(e))
  assert_true(e.wait_for(combined, scope=1, timeout_ms=0).same(e))
  e.wait_gone(no, scope=1, timeout_ms=0)
  try e.unique(no, scope=1) catch {
    NotFound(_) => ()
    err => fail("\{err}")
  } noraise {
    _ => fail("unexpected match")
  }
  for
    walker in [
      @uia.control_view_walker(),
      @uia.raw_view_walker(),
      @uia.content_view_walker(),
    ] {
    assert_true(walker.parent(e) is None)
  }
}

///|
test "cached properties and an updated cache agree on the root" {
  @uia.initialize()
  defer @uia.uninit()
  let e = @uia.root()
  let cache = @uia.cache_request([
    @uia.PropName,
    @uia.PropAutomationId,
    @uia.PropFrameworkId,
    @uia.PropClassName,
    @uia.PropProcessId,
    @uia.PropControlType,
    @uia.PropNativeWindowHandle,
    @uia.PropIsEnabled,
    @uia.PropBoundingRectangle,
  ])
  let group = e.find_all_cached(1, @uia.by(), cache)
  assert_eq(group.length(), 1)
  for c in [e.updated_cache(cache), group[0]] {
    assert_eq(c.cached_name(), e.name())
    assert_eq(c.cached_automation_id(), e.automation_id())
    assert_eq(c.cached_process_id(), e.process_id())
    assert_eq(c.cached_framework_id(), e.framework_id())
    assert_eq(c.cached_class_name(), e.class_name())
    assert_eq(c.cached_control_type(), e.control_type())
    assert_eq(c.cached_native_window_handle(), e.native_window_handle())
    assert_eq(c.is_enabled(cached=true), e.is_enabled())
    assert_true(c.cached_rect() == e.rect())
  }
}

///|
test "control type names cover SDK boundaries" {
  assert_eq(@uia.control_type_name(@uia.ControlAppBar), "AppBar")
  assert_eq(@uia.control_type_name(@uia.ControlButton), "Button")
  assert_eq(@uia.control_type_name(0), "Unknown(0)")
}

///|
test "launcher validates selectors and timeouts before starting a process" {
  for timeout in [-1, 0] {
    let title = if timeout < 0 { "test" } else { "" }
    try
      @uia.launch_and_wait("not-a-program.exe", title~, timeout_ms=timeout)
    catch {
      InvalidArgument(_) => ()
      err => fail("unexpected error \{err}")
    } noraise {
      _ => fail("invalid launch succeeded")
    }
  }
  try @uia.spawn("x\u0000ignored") catch {
    InvalidArgument(_) => ()
    err => fail("\{err}")
  } noraise {
    _ => fail("NUL accepted")
  }
  try @uia.spawn("Z:\\moonuia-nonexistent-fixture\\missing.exe") catch {
    ComError(hr~, ..) => assert_true(hr < 0)
    err => fail("\{err}")
  } noraise {
    _ => fail("missing executable was found")
  }
}

///|
test "actions on released handles cannot reach a provider" {
  @uia.initialize()
  defer @uia.uninit()
  let root = @uia.root()
  root.release()
  expect_com_error(() => root.set_focus())
  expect_com_error(() => root.toggle())
  expect_com_error(() => root.select())
  expect_com_error(() => root.expand())
  expect_com_error(() => root.close_window())
  expect_com_error(() => ignore(root.document_text()))
  expect_com_error(() => root.set_range_value(1.0))
  expect_com_error(() => {
    ignore(root.updated_cache(@uia.cache_request([@uia.PropName])))
  })
}
