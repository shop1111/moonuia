///|
fn pattern(e : Element, id : Int32, label : String) -> Pattern raise UiaError {
  let p = ffi_pattern(e, id)
  check("GetCurrentPattern(\{label})")
  if ffi_pattern_is_null(p) {
    raise PatternNotSupported(label)
  }
  p
}

///|
pub fn Element::invoke(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternInvoke, "InvokePattern")
  ignore(ffi_invoke(p))
  check("InvokePattern.Invoke")
}

///|
pub fn Element::set_value(
  self : Element,
  value : String,
) -> Unit raise UiaError {
  let p = pattern(self, PatternValue, "ValuePattern")
  if value.contains("\u0000") {
    raise InvalidArgument("NUL in value")
  }
  ignore(ffi_value_set(p, value))
  check("ValuePattern.SetValue")
}

///|
pub fn Element::value(self : Element) -> String raise UiaError {
  let p = pattern(self, PatternValue, "ValuePattern")
  let s = ffi_value_get(p)
  check("ValuePattern.get_CurrentValue")
  s
}

///|
pub fn Element::close_window(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternWindow, "WindowPattern")
  ignore(ffi_window_close(p))
  check("WindowPattern.Close")
}

///|
extern "C" fn ffi_window_owned(hwnd : Int64, pid : Int32) -> Bool = "moonuia_window_owned"

///|
/// Close a native window and wait for its HWND to disappear or change owners.
/// A modal save prompt can keep the window alive until the timeout.
pub fn Element::close_and_wait(
  self : Element,
  timeout_ms~ : Int32 = 5000,
) -> Unit raise UiaError {
  if timeout_ms < 0 {
    raise InvalidArgument("negative close timeout")
  }
  let hwnd = self.native_window_handle()
  let pid = self.process_id()
  if hwnd == 0L || !ffi_window_owned(hwnd, pid) {
    raise NotFound("live native window")
  }
  self.close_window()
  wait_until(() => !ffi_window_owned(hwnd, pid), timeout_ms~)
}

///|
pub const PatternRangeValue : Int32 = 10003

///|
pub const PatternExpandCollapse : Int32 = 10005

///|
pub const PatternSelectionItem : Int32 = 10010

///|
pub const PatternText : Int32 = 10014

///|
pub const PatternToggle : Int32 = 10015

///|
pub const PatternScrollItem : Int32 = 10017

///|
/// TogglePattern.Toggle
pub fn Element::toggle(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternToggle, "TogglePattern")
  ffi_toggle(p)
  check("TogglePattern.Toggle")
}

///|
/// SelectionItemPattern.Select
pub fn Element::select(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternSelectionItem, "SelectionItemPattern")
  ffi_select(p)
  check("SelectionItemPattern.Select")
}

///|
/// SelectionItemPattern.AddToSelection
pub fn Element::add_to_selection(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternSelectionItem, "SelectionItemPattern")
  ffi_add_to_selection(p)
  check("SelectionItemPattern.AddToSelection")
}

///|
/// SelectionItemPattern.RemoveFromSelection
pub fn Element::remove_from_selection(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternSelectionItem, "SelectionItemPattern")
  ffi_remove_from_selection(p)
  check("SelectionItemPattern.RemoveFromSelection")
}

///|
/// ExpandCollapsePattern.Expand
pub fn Element::expand(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternExpandCollapse, "ExpandCollapsePattern")
  ffi_expand(p)
  check("ExpandCollapsePattern.Expand")
}

///|
/// ExpandCollapsePattern.Collapse
pub fn Element::collapse(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternExpandCollapse, "ExpandCollapsePattern")
  ffi_collapse(p)
  check("ExpandCollapsePattern.Collapse")
}

///|
/// ScrollItemPattern.ScrollIntoView
pub fn Element::scroll_into_view(self : Element) -> Unit raise UiaError {
  let p = pattern(self, PatternScrollItem, "ScrollItemPattern")
  ffi_scroll_into_view(p)
  check("ScrollItemPattern.ScrollIntoView")
}

///|
/// SelectionItemPattern.get_CurrentIsSelected
pub fn Element::is_selected(self : Element) -> Bool raise UiaError {
  let p = pattern(self, PatternSelectionItem, "SelectionItemPattern")
  let v = ffi_is_selected(p)
  check("SelectionItemPattern.get_CurrentIsSelected")
  v
}

///|
/// ValuePattern.get_CurrentIsReadOnly
pub fn Element::is_read_only(self : Element) -> Bool raise UiaError {
  let p = pattern(self, PatternValue, "ValuePattern")
  let v = ffi_is_read_only(p)
  check("ValuePattern.get_CurrentIsReadOnly")
  v
}

///|
#derive(Eq, Debug)
pub(all) enum ToggleState {
  Off
  On
  Indeterminate
}

///|
/// TogglePattern.get_CurrentToggleState
pub fn Element::toggle_state(self : Element) -> ToggleState raise UiaError {
  let p = pattern(self, PatternToggle, "TogglePattern")
  let v = ffi_toggle_state(p)
  check("TogglePattern.get_CurrentToggleState")
  match v {
    0 => Off
    1 => On
    2 => Indeterminate
    _ => raise InvalidArgument("unknown ToggleState \{v}")
  }
}

///|
#derive(Eq, Debug)
pub(all) enum ExpandCollapseState {
  Collapsed
  Expanded
  PartiallyExpanded
  LeafNode
}

///|
/// ExpandCollapsePattern.get_CurrentExpandCollapseState
pub fn Element::expand_state(
  self : Element,
) -> ExpandCollapseState raise UiaError {
  let p = pattern(self, PatternExpandCollapse, "ExpandCollapsePattern")
  let v = ffi_expand_state(p)
  check("ExpandCollapsePattern.get_CurrentExpandCollapseState")
  match v {
    0 => Collapsed
    1 => Expanded
    2 => PartiallyExpanded
    3 => LeafNode
    _ => raise InvalidArgument("unknown ExpandCollapseState \{v}")
  }
}

///|
#derive(Eq, Debug)
pub(all) enum WindowVisualState {
  Normal
  Maximized
  Minimized
}

///|
/// WindowPattern.get_CurrentWindowVisualState
pub fn Element::window_state(
  self : Element,
) -> WindowVisualState raise UiaError {
  let p = pattern(self, PatternWindow, "WindowPattern")
  let v = ffi_window_state(p)
  check("WindowPattern.get_CurrentWindowVisualState")
  match v {
    0 => Normal
    1 => Maximized
    2 => Minimized
    _ => raise InvalidArgument("unknown WindowVisualState \{v}")
  }
}

///|
/// RangeValuePattern.get_CurrentValue
pub fn Element::range_value(self : Element) -> Double raise UiaError {
  let p = pattern(self, PatternRangeValue, "RangeValuePattern")
  let v = ffi_range_value(p)
  check("RangeValuePattern.get_CurrentValue")
  v
}

///|
/// RangeValuePattern.get_CurrentMinimum
pub fn Element::range_min(self : Element) -> Double raise UiaError {
  let p = pattern(self, PatternRangeValue, "RangeValuePattern")
  let v = ffi_range_min(p)
  check("RangeValuePattern.get_CurrentMinimum")
  v
}

///|
/// RangeValuePattern.get_CurrentMaximum
pub fn Element::range_max(self : Element) -> Double raise UiaError {
  let p = pattern(self, PatternRangeValue, "RangeValuePattern")
  let v = ffi_range_max(p)
  check("RangeValuePattern.get_CurrentMaximum")
  v
}

///|
/// Probe support without invoking the action.
pub fn Element::supports(
  self : Element,
  pattern_id : Int32,
) -> Bool raise UiaError {
  let p = ffi_pattern(self, pattern_id)
  check("GetCurrentPattern(\{pattern_id})")
  !ffi_pattern_is_null(p)
}

///|
pub fn Element::set_window_state(
  self : Element,
  state : WindowVisualState,
) -> Unit raise UiaError {
  let p = pattern(self, PatternWindow, "WindowPattern")
  ffi_set_window_state(
    p,
    match state {
      Normal => 0
      Maximized => 1
      Minimized => 2
    },
  )
  check("WindowPattern.SetWindowVisualState")
}

///|
pub fn Element::set_range_value(
  self : Element,
  value : Double,
) -> Unit raise UiaError {
  if !value.is_finite() {
    raise InvalidArgument("range value must be finite")
  }
  let p = pattern(self, PatternRangeValue, "RangeValuePattern")
  ffi_set_range(p, value)
  check("RangeValuePattern.SetValue")
}

///|
/// Read the document range through TextPattern. Pass -1 explicitly for the entire document.
pub fn Element::document_text(
  self : Element,
  max_length~ : Int32 = 4096,
) -> String raise UiaError {
  if max_length < -1 {
    raise InvalidArgument("max_length must be -1 or nonnegative")
  }
  let p = pattern(self, PatternText, "TextPattern")
  let text = ffi_document_text(p, max_length)
  check("TextPattern.DocumentRange.GetText")
  text
}
