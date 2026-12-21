///|
pub fn raw_view_walker() -> Walker raise UiaError {
  let w = ffi_view(true)
  check("get_RawViewWalker")
  w
}

///|
pub fn content_view_walker() -> Walker raise UiaError {
  let w = ffi_view(false)
  check("get_ContentViewWalker")
  w
}

///|
pub fn bool_condition(prop : Int32, value : Bool) -> Condition raise UiaError {
  let c = ffi_cond_bool(prop, value)
  check("CreatePropertyCondition(\{prop})")
  c
}

///|
pub fn or_condition(a : Condition, b : Condition) -> Condition raise UiaError {
  let c = ffi_cond_or(a, b)
  check("CreateOrCondition")
  c
}

///|
pub fn not_condition(a : Condition) -> Condition raise UiaError {
  let c = ffi_cond_not(a)
  check("CreateNotCondition")
  c
}

///|
/// Exact matches are combined using UIA AND conditions. Omitted fields have no constraint.
pub fn by(
  name? : String,
  automation_id? : String,
  control_type? : Int32,
  class_name? : String,
  process_id? : Int32,
  enabled? : Bool,
  offscreen? : Bool,
) -> Condition raise UiaError {
  let filters = []
  if name is Some(s) {
    filters.push(str_condition(PropName, s))
  }
  if automation_id is Some(s) {
    filters.push(str_condition(PropAutomationId, s))
  }
  if control_type is Some(t) {
    filters.push(int_condition(PropControlType, t))
  }
  if class_name is Some(s) {
    filters.push(str_condition(PropClassName, s))
  }
  if process_id is Some(pid) {
    filters.push(int_condition(PropProcessId, pid))
  }
  if enabled is Some(b) {
    filters.push(bool_condition(PropIsEnabled, b))
  }
  if offscreen is Some(b) {
    filters.push(bool_condition(PropIsOffscreen, b))
  }
  guard filters.length() > 0 else { return true_condition() }
  let mut c = filters[0]
  for i in 1..<filters.length() {
    c = and_condition(c, filters[i])
  }
  c
}

///|
/// Require exactly one match before acting. Use on a window or smaller subtree.
pub fn Element::unique(
  self : Element,
  cond : Condition,
  scope~ : Int32 = TreeScopeDescendants,
) -> Element raise UiaError {
  let all = self.find_all(scope, cond)
  match all {
    [] => raise NotFound("unique")
    [e] => e
    _ => raise Ambiguous(all.length())
  }
}

///|
/// Only search desktop children. A title is a case-sensitive UIA name.
pub fn windows(
  title? : String,
  process_id? : Int32,
  process? : String,
) -> Array[Element] raise UiaError {
  let matches = root().find_all(TreeScopeChildren, by(name?=title, process_id?))
  guard process is Some(exe) else { return matches }
  let target = exe.to_lower()
  matches.filter(e => {
    try e.process_name().to_lower() == target catch {
      _ => false
    }
  })
}

///|
/// Retry a predicate on this thread. The timeout bounds polling, not a blocking provider call.
pub fn wait_until(
  predicate : () -> Bool raise UiaError,
  timeout_ms~ : Int32 = 5000,
  interval_ms~ : Int32 = 50,
) -> Unit raise UiaError {
  if timeout_ms < 0 || interval_ms <= 0 {
    raise InvalidArgument("timeout_ms >= 0, interval_ms > 0")
  }
  let deadline = now_ms() + timeout_ms.to_double()
  for ;; {
    if predicate() {
      return
    }
    let left = deadline - now_ms()
    if left <= 0.0 {
      raise Timeout(timeout_ms)
    }
    sleep_ms(
      if left < interval_ms.to_double() {
        left.to_int() + 1
      } else {
        interval_ms
      },
    )
    if now_ms() >= deadline {
      raise Timeout(timeout_ms)
    }
  }
}

///|
/// Wait for the first match under this element. Search failures propagate immediately.
pub fn Element::wait_for(
  self : Element,
  cond : Condition,
  scope~ : Int32 = TreeScopeDescendants,
  timeout_ms~ : Int32 = 5000,
  interval_ms~ : Int32 = 50,
) -> Element raise UiaError {
  let mut result = None
  wait_until(
    () => {
      result = self.find_first(scope, cond)
      result is Some(_)
    },
    timeout_ms~,
    interval_ms~,
  )
  guard result is Some(e) else { raise NotFound("wait_for") }
  e
}

///|
/// Poll until no element matches in this scope.
pub fn Element::wait_gone(
  self : Element,
  cond : Condition,
  scope~ : Int32 = TreeScopeDescendants,
  timeout_ms~ : Int32 = 5000,
  interval_ms~ : Int32 = 50,
) -> Unit raise UiaError {
  wait_until(
    () => self.find_first(scope, cond) is None,
    timeout_ms~,
    interval_ms~,
  )
}

///|
/// Do not descend through the entire desktop when waiting for a top-level window.
pub fn wait_window(
  title? : String,
  process_id? : Int32,
  timeout_ms~ : Int32 = 5000,
) -> Element raise UiaError {
  if title is None && process_id is None {
    raise InvalidArgument("provide title or process_id")
  }
  root().wait_for(
    by(name?=title, process_id?),
    scope=TreeScopeChildren,
    timeout_ms~,
  )
}
