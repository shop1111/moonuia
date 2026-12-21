///|
/// A view determines which elements count as direct children.
#derive(Eq, Debug)
pub(all) enum View {
  Control
  Raw
  Content
}

///|
fn View::walker(self : View) -> Walker raise UiaError {
  match self {
    Raw => raw_view_walker()
    Control => control_view_walker()
    Content => content_view_walker()
  }
}

///|
priv struct Capture {
  walker : Walker
  cache : CacheRequest
  mut remaining : Int32
  redact_names : Bool
}

///|
/// Fetch one element per traversal step, with all properties cached. Budget is
/// shared by siblings. A boundary never triggers a speculative child fetch.
fn Capture::visit(
  self : Capture,
  e : Element,
  depth : Int32,
) -> Json raise UiaError {
  self.remaining -= 1
  let password = e.is_password(cached=true)
  let name = if self.redact_names || password { "" } else { e.cached_name() }
  let ct = e.cached_control_type()
  let rid = match e.property(PropRuntimeId, cached=true) {
    Ints(v) => ToJson::to_json(v)
    _ => Json::null()
  }
  let children = []
  let mut complete = false
  if depth > 0 && self.remaining > 0 {
    let mut child = self.walker.first_child_cached(e, self.cache)
    while child is Some(item) {
      children.push(self.visit(item, depth - 1))
      if self.remaining == 0 {
        break
      }
      child = self.walker.next_sibling_cached(item, self.cache)
    }
    complete = child is None
  }
  {
    "name": ToJson::to_json(name),
    "controlType": ToJson::to_json(control_type_name(ct)),
    "controlTypeId": ToJson::to_json(ct),
    "automationId": ToJson::to_json(e.cached_automation_id()),
    "className": ToJson::to_json(e.cached_class_name()),
    "frameworkId": ToJson::to_json(e.cached_framework_id()),
    "processId": ToJson::to_json(e.cached_process_id()),
    "hwnd": ToJson::to_json(e.cached_native_window_handle().to_string()),
    "runtimeId": rid,
    "rect": ToJson::to_json(e.cached_rect()),
    "enabled": ToJson::to_json(e.is_enabled(cached=true)),
    "offscreen": ToJson::to_json(e.is_offscreen(cached=true)),
    "password": ToJson::to_json(password),
    "childrenComplete": ToJson::to_json(complete),
    "children": Json::array(children),
  }
}

///|
/// Export a bounded UIA tree. The root is depth 0 and counts toward max_nodes.
/// No Value or Text pattern is read. Password names are always suppressed.
/// childrenComplete is false when traversal stopped before exhausting direct children.
pub fn Element::snapshot(
  self : Element,
  max_depth~ : Int32 = 3,
  max_nodes~ : Int32 = 500,
  view~ : View = Control,
  redact_names~ : Bool = false,
) -> Json raise UiaError {
  if max_depth < 0 || max_depth > 64 || max_nodes < 1 || max_nodes > 100000 {
    raise InvalidArgument("expected depth 0..64 and node limit 1..100000")
  }
  let cache = cache_request([
    PropControlType,
    PropName,
    PropAutomationId,
    PropClassName,
    PropProcessId,
    PropNativeWindowHandle,
    PropFrameworkId,
    PropRuntimeId,
    PropBoundingRectangle,
    PropIsEnabled,
    PropIsOffscreen,
    PropIsPassword,
  ])
  let state : Capture = {
    walker: view.walker(),
    cache,
    remaining: max_nodes,
    redact_names,
  }
  state.visit(self.updated_cache(cache), max_depth)
}
