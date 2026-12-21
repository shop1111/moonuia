///|
/// Start a trusted Windows command line and wait for a new matching window.
/// A launcher may delegate to a different process. Track HWNDs instead of
/// trusting its PID. If the app reuses an existing window, this times out.
/// A timeout leaves the launched process running.
pub fn launch_and_wait(
  cmdline : String,
  title? : String,
  process? : String,
  class_name? : String,
  timeout_ms~ : Int32 = 10000,
) -> Element raise UiaError {
  if timeout_ms < 0 || cmdline.trim().is_empty() {
    raise InvalidArgument("expected a command line and nonnegative timeout")
  }
  if title.unwrap_or("").is_empty() &&
    process.unwrap_or("").is_empty() &&
    class_name.unwrap_or("").is_empty() {
    raise InvalidArgument("a title, process or class_name is required")
  }
  let desktop = root()
  let existing : Map[Int64, Bool] = Map([])
  let cache = cache_request([PropNativeWindowHandle])
  for w in desktop.find_all_cached(TreeScopeChildren, true_condition(), cache) {
    existing[w.cached_native_window_handle()] = true
  }
  let filter = by(name?=title, class_name?)
  let executable = process.map(s => s.to_lower())
  ignore(spawn(cmdline))
  let mut result = None
  wait_until(
    () => {
      let candidates = []
      for w in desktop.find_all(TreeScopeChildren, filter) {
        let hwnd = w.native_window_handle() catch {
          ComError(hr~, ..) if hr.reinterpret_as_uint() == 0x80040201U =>
            continue
          err => raise err
        }
        if hwnd == 0L || existing.contains(hwnd) {
          continue
        }
        if executable is Some(target) {
          let actual = w.process_name() catch { _ => continue }
          if actual.to_lower() != target {
            continue
          }
        }
        candidates.push(w)
      }
      match candidates {
        [] => false
        [win] => {
          result = Some(win)
          true
        }
        _ => raise Ambiguous(candidates.length())
      }
    },
    timeout_ms~,
  )
  guard result is Some(win) else { raise NotFound("launch_and_wait") }
  win
}
