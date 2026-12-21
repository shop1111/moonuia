///|
/// Look up an element by screen coordinates. Coordinate scaling depends on the host DPI mode.
pub fn from_point(x : Int32, y : Int32) -> Element raise UiaError {
  let e = ffi_point(x, y)
  check("ElementFromPoint")
  require_element(e, "ElementFromPoint")
}

///|
pub fn focused_element() -> Element? raise UiaError {
  let e = ffi_focused()
  check("GetFocusedElement")
  opt(e)
}

///|
pub fn Element::set_focus(self : Element) -> Unit raise UiaError {
  ffi_focus(self)
  check("SetFocus")
}

///|
/// Resolve the executable basename, including its extension. Protected processes may deny access.
pub fn Element::process_name(self : Element) -> String raise UiaError {
  let result = ffi_process_name(self.process_id())
  check("QueryFullProcessImageNameW")
  result
}

///|
fn require_element(e : Element, op : String) -> Element raise UiaError {
  if ffi_is_null(e) {
    raise NotFound(op)
  }
  e
}

///|
pub fn Element::updated_cache(
  self : Element,
  cache : CacheRequest,
) -> Element raise UiaError {
  let e = ffi_update_cache(self, cache)
  check("BuildUpdatedCache")
  require_element(e, "BuildUpdatedCache")
}

///|
pub fn Walker::first_child_cached(
  self : Walker,
  e : Element,
  cache : CacheRequest,
) -> Element? raise UiaError {
  let el = ffi_walk_cached(self, e, cache, true)
  check("GetFirstChildElementBuildCache")
  opt(el)
}

///|
pub fn Walker::next_sibling_cached(
  self : Walker,
  e : Element,
  cache : CacheRequest,
) -> Element? raise UiaError {
  let el = ffi_walk_cached(self, e, cache, false)
  check("GetNextSiblingElementBuildCache")
  opt(el)
}

///|
pub const PropLocalizedControlType : Int32 = 30004

///|
pub const PropHasKeyboardFocus : Int32 = 30008

///|
pub const PropIsKeyboardFocusable : Int32 = 30009

///|
pub const PropIsEnabled : Int32 = 30010

///|
pub const PropHelpText : Int32 = 30013

///|
pub const PropIsPassword : Int32 = 30019

///|
pub const PropIsOffscreen : Int32 = 30022

///|
pub const PropFrameworkId : Int32 = 30024

///|
pub const PropIsControlElement : Int32 = 30016

///|
pub const PropIsContentElement : Int32 = 30017

///|
pub fn Element::localized_control_type(
  self : Element,
  cached~ : Bool = false,
) -> String raise UiaError {
  match self.property(PropLocalizedControlType, cached~) {
    Str(v) => v
    _ => raise NotFound("LocalizedControlType")
  }
}

///|
pub fn Element::has_keyboard_focus(
  self : Element,
  cached~ : Bool = false,
) -> Bool raise UiaError {
  match self.property(PropHasKeyboardFocus, cached~) {
    Int(v) => v != 0L
    _ => raise NotFound("HasKeyboardFocus")
  }
}

///|
pub fn Element::is_keyboard_focusable(
  self : Element,
  cached~ : Bool = false,
) -> Bool raise UiaError {
  match self.property(PropIsKeyboardFocusable, cached~) {
    Int(v) => v != 0L
    _ => raise NotFound("IsKeyboardFocusable")
  }
}

///|
pub fn Element::is_enabled(
  self : Element,
  cached~ : Bool = false,
) -> Bool raise UiaError {
  match self.property(PropIsEnabled, cached~) {
    Int(v) => v != 0L
    _ => raise NotFound("IsEnabled")
  }
}

///|
pub fn Element::help_text(
  self : Element,
  cached~ : Bool = false,
) -> String raise UiaError {
  match self.property(PropHelpText, cached~) {
    Str(v) => v
    _ => raise NotFound("HelpText")
  }
}

///|
pub fn Element::is_password(
  self : Element,
  cached~ : Bool = false,
) -> Bool raise UiaError {
  match self.property(PropIsPassword, cached~) {
    Int(v) => v != 0L
    _ => raise NotFound("IsPassword")
  }
}

///|
pub fn Element::is_offscreen(
  self : Element,
  cached~ : Bool = false,
) -> Bool raise UiaError {
  match self.property(PropIsOffscreen, cached~) {
    Int(v) => v != 0L
    _ => raise NotFound("IsOffscreen")
  }
}

///|
pub fn Element::cached_rect(
  self : Element,
) -> FixedArray[Double] raise UiaError {
  let r = ffi_elem_rect(self, 1)
  check("get_CachedBoundingRectangle")
  r
}

///|
pub fn Element::cached_automation_id(self : Element) -> String raise UiaError {
  let v = ffi_elem_str(self, 1, 1)
  check("get_CachedAutomationId")
  v
}

///|
pub fn Element::cached_framework_id(self : Element) -> String raise UiaError {
  let v = ffi_elem_str(self, 3, 1)
  check("get_CachedFrameworkId")
  v
}

///|
pub fn Element::cached_process_id(self : Element) -> Int32 raise UiaError {
  let v = ffi_elem_int(self, 1, 1)
  check("get_CachedProcessId")
  v.to_int()
}

///|
pub fn Element::cached_native_window_handle(
  self : Element,
) -> Int64 raise UiaError {
  let v = ffi_elem_int(self, 2, 1)
  check("get_CachedNativeWindowHandle")
  v
}
