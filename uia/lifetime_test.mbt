///|
test "HRESULT preserves signed bits and names UIA errors" {
  inspect(@uia.hr_hex(-1), content="0xFFFFFFFF")
  inspect(@uia.hr_hex(0), content="0x00000000")
  inspect(
    @uia.hr_message(0x80040201U.reinterpret_as_int()),
    content="UIA_E_ELEMENTNOTAVAILABLE",
  )
  inspect(@uia.stats(-1).created, content="-1")
  inspect(@uia.stats(500).released, content="-1")
}

///|
fn expect_com_error(f : () -> Unit raise @uia.UiaError) -> Unit raise {
  try f() catch {
    @uia.ComError(hr~, ..) => assert_true(hr < 0)
    err => fail("unexpected error \{err}")
  } noraise {
    _ => fail("expected failure")
  }
}

///|
test "operations before initialization are recoverable" {
  @uia.uninit()
  expect_com_error(() => ignore(@uia.root()))
  expect_com_error(() => ignore(@uia.from_handle(1L)))
  expect_com_error(() => ignore(@uia.true_condition()))
  expect_com_error(() => ignore(@uia.control_view_walker()))
  expect_com_error(() => ignore(@uia.cache_request([])))
}

///|
test "nested initialization and shutdown invalidate all wrappers" {
  @uia.initialize()
  let e = @uia.root()
  let cond = @uia.true_condition()
  let walker = @uia.control_view_walker()
  let cache = @uia.cache_request([@uia.PropName])
  @uia.initialize()
  expect_com_error(() => @uia.initialize(mta=false))
  @uia.uninit()
  assert_true(e.same(@uia.root()))
  @uia.uninit()
  assert_true(e.is_released())
  @uia.initialize()
  defer @uia.uninit()
  let fresh = @uia.root()
  expect_com_error(() => ignore(fresh.find_first(1, cond)))
  expect_com_error(() => ignore(@uia.and_condition(cond, @uia.true_condition())))
  expect_com_error(() => ignore(walker.parent(fresh)))
  expect_com_error(() => {
    ignore(fresh.find_all_cached(1, @uia.true_condition(), cache))
  })
}

///|
test "release is idempotent and queries reject a disposed element" {
  @uia.initialize()
  defer @uia.uninit()
  let before = @uia.stats(@uia.KindElement)
  let e = @uia.root()
  e.release()
  e.release()
  assert_true(e.is_released())
  inspect(@uia.stats(@uia.KindElement).released - before.released, content="1")
  expect_com_error(() => ignore(e.name()))
  expect_com_error(() => ignore(e.runtime_id()))
  expect_com_error(() => ignore(e.rect()))
  expect_com_error(() => ignore(e.property(@uia.PropName)))
  expect_com_error(() => ignore(e.find_all(1, @uia.true_condition())))
  expect_com_error(() => ignore(e.find_first(1, @uia.true_condition())))
  expect_com_error(() => ignore(@uia.control_view_walker().parent(e)))
  expect_com_error(() => e.invoke())
}

///|
test "property vectors agree with typed accessors" {
  @uia.initialize()
  defer @uia.uninit()
  let e = @uia.root()
  guard e.property(@uia.PropRuntimeId) is Ints(ids) else {
    fail("missing runtime ID")
  }
  assert_true(ids == e.runtime_id())
  guard e.property(@uia.PropBoundingRectangle) is Doubles(coords) else {
    fail("missing rectangle")
  }
  assert_true(coords == e.rect())
  guard e.property(@uia.PropName) is Str(name) else { fail("missing name") }
  assert_eq(name, e.name())
}
