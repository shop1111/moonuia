///|
/// Observe one Invoke event under a chosen window without recording labels or contents.
fn main raise {
  guard @env.args() is [_, handle] else {
    println("moon run examples/watch -- DECIMAL_HWND")
    return
  }
  @uia.initialize()
  defer @uia.uninit()
  let window = @uia.from_handle(@string.parse_int64(handle))
  let sub = window.on_event(@uia.EventInvoked, capacity=16)
  defer (sub.close() catch { _ => () })
  println("Waiting up to 15 seconds for an Invoke event in the chosen window")
  match sub.next(timeout_ms=15000) {
    Some(event) =>
      println(
        "Invoked \{@uia.control_type_name(event.control_type)} in PID \{event.process_id}",
      )
    None => println("No Invoke event was received")
  }
}
