///|
/// Read-only example. Do not print titles or contents from the desktop.
fn main raise {
  @uia.initialize()
  defer @uia.uninit()
  let desktop = @uia.root()
  let items = desktop.find_all_cached(
    @uia.TreeScopeChildren,
    @uia.by(),
    @uia.cache_request([@uia.PropControlType]),
  )
  let mut windows = 0
  for item in items {
    if item.cached_control_type() == @uia.ControlWindow {
      windows += 1
    }
  }
  println("Desktop children: \{items.length()}, Window controls: \{windows}")
}
