# shop1111/moonuia/uia

Use this package from a Windows native executable on a single client thread.
The scope that initializes COM also owns all the elements and conditions it creates.

```mbt check
///|
test "use cached properties without traversing the entire desktop" {
  @uia.initialize()
  defer @uia.uninit()
  let desktop = @uia.root()
  let cache = @uia.cache_request([@uia.PropControlType, @uia.PropName])
  let snapshot = desktop.updated_cache(cache)
  assert_eq(snapshot.cached_control_type(), desktop.control_type())
  assert_true(desktop.same(snapshot))
}
```

Start with `windows`, `wait_window` or `from_handle`. Use `by` to build a condition.
Use `unique` for an action that must not accidentally target the first of several matches.
For a guided tour and runnable desktop tests see the [repository](https://github.com/shop1111/moonuia).
