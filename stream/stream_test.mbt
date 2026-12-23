///|
async test "deadline, cancellation and deterministic removal" {
  @uia.initialize()
  defer @uia.uninit()
  let sub = @uia.root().on_event(@uia.EventInvoked, scope=@uia.TreeScopeElement)
  assert_true(@stream.next(sub, timeout_ms=1) is None)
  let result = @async.with_timeout_opt(30, () => @stream.consume(sub, _ => true))
  assert_true(result is None)
  assert_true(
    try {
      ignore(sub.next())
      false
    } catch {
      _ => true
    },
  )
}
