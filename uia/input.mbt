///|
#borrow(e, keys)
extern "C" fn ffi_keys(e : Element, keys : FixedArray[Int32]) -> Unit = "moonuia_keys"

///|
#borrow(e, text)
extern "C" fn ffi_type_text(e : Element, text : String) -> Unit = "moonuia_type_text"

///|
#borrow(e)
extern "C" fn ffi_clickable(e : Element) -> FixedArray[Int32] = "moonuia_clickable"

///|
extern "C" fn ffi_cursor() -> FixedArray[Int32] = "moonuia_cursor"

///|
#borrow(e)
extern "C" fn ffi_mouse(
  e : Element,
  x : Int32,
  y : Int32,
  button : Int32,
  clicks : Int32,
  wheel : Int32,
  horizontal : Bool,
  end_x : Int32,
  end_y : Int32,
  steps : Int32,
) -> Unit = "moonuia_mouse"

///|
#borrow(e)
extern "C" fn ffi_activate(e : Element) -> Unit = "moonuia_activate"

///|
pub const KeyBackspace : Int32 = 8

///|
pub const KeyTab : Int32 = 9

///|
pub const KeyEnter : Int32 = 13

///|
pub const KeyShift : Int32 = 16

///|
pub const KeyControl : Int32 = 17

///|
pub const KeyAlt : Int32 = 18

///|
pub const KeyEscape : Int32 = 27

///|
pub const KeySpace : Int32 = 32

///|
pub const KeyPageUp : Int32 = 33

///|
pub const KeyPageDown : Int32 = 34

///|
pub const KeyEnd : Int32 = 35

///|
pub const KeyHome : Int32 = 36

///|
pub const KeyLeft : Int32 = 37

///|
pub const KeyUp : Int32 = 38

///|
pub const KeyRight : Int32 = 39

///|
pub const KeyDown : Int32 = 40

///|
pub const KeyInsert : Int32 = 45

///|
pub const KeyDelete : Int32 = 46

///|
pub const KeyWin : Int32 = 91

///|
pub const KeyF1 : Int32 = 112

///|
pub const KeyF12 : Int32 = 123

///|
#derive(Eq, Debug)
pub(all) enum MouseButton {
  Left
  Right
  Middle
}

///|
fn MouseButton::id(self : MouseButton) -> Int32 {
  match self {
    Left => 0
    Right => 1
    Middle => 2
  }
}

///|
/// Ask Windows to foreground the top-level HWND. Foreground restrictions still apply.
pub fn Element::activate(self : Element) -> Unit raise UiaError {
  ffi_activate(self)
  check("SetForegroundWindow")
}

///|
/// Send paired virtual-key down/up events. The element must already have keyboard focus.
/// For example, edit.hotkey([@uia.KeyControl, 0x41]) sends Control+A.
pub fn Element::hotkey(
  self : Element,
  keys : Array[Int32],
) -> Unit raise UiaError {
  if keys.is_empty() || keys.length() > 16 {
    raise InvalidArgument("expected 1..16 keys")
  }
  let seen : Map[Int32, Bool] = Map([])
  for key in keys {
    if key < 8 || key > 254 || seen.contains(key) {
      raise InvalidArgument("invalid or duplicate virtual key")
    }
    seen[key] = true
  }
  ffi_keys(self, FixedArray::makei(keys.length(), i => keys[i]))
  check("SendInput(keys)")
}

///|
pub fn Element::press(self : Element, key : Int32) -> Unit raise UiaError {
  self.hotkey([key])
}

///|
/// Unicode packet input. Requires focus, leaves the clipboard untouched.
pub fn Element::type_text(self : Element, text : String) -> Unit raise UiaError {
  if text.is_empty() {
    return
  }
  if text.length() > 16384 || text.contains("\u0000") {
    raise InvalidArgument("expected at most 16384 UTF-16 units without NUL")
  }
  ffi_type_text(self, text)
  check("SendInput(Unicode)")
}

///|
pub fn cursor_position() -> (Int32, Int32) raise UiaError {
  let out = ffi_cursor()
  check("GetCursorPos")
  (out[0], out[1])
}

///|
/// Return the provider's clickable point in screen coordinates, if any.
pub fn Element::clickable_point(
  self : Element,
) -> (Int32, Int32)? raise UiaError {
  let out = ffi_clickable(self)
  check("GetClickablePoint")
  if out.length() == 2 {
    Some((out[0], out[1]))
  } else {
    None
  }
}

///|
fn Region::at(
  self : Region,
  offset : (Int32, Int32)?,
) -> (Int32, Int32) raise UiaError {
  let (dx, dy) = offset.unwrap_or((self.width / 2, self.height / 2))
  if dx < 0 || dy < 0 || dx >= self.width || dy >= self.height {
    raise InvalidArgument("point outside element")
  }
  (self.x + dx, self.y + dy)
}

///|
fn pointer_bounds(e : Element) -> Region raise UiaError {
  if e.is_offscreen() {
    raise InvalidArgument("element is offscreen")
  }
  let r = e.bounds()
  if r.width <= 0 || r.height <= 0 {
    raise InvalidArgument("empty pointer target")
  }
  r
}

///|
/// Mouse offsets are local pixels from the element's top-left. Defaults to the center.
pub fn Element::move_mouse(
  self : Element,
  offset? : (Int32, Int32),
) -> Unit raise UiaError {
  let (x, y) = pointer_bounds(self).at(offset)
  ffi_mouse(self, x, y, 0, 0, 0, false, 0, 0, 0)
  check("SendInput(move)")
}

///|
/// Physical mouse input. The target must be visible and in the foreground window.
/// Use invoke() when an application exposes InvokePattern and no physical hit test is needed.
pub fn Element::click(
  self : Element,
  button~ : MouseButton = Left,
  double_click~ : Bool = false,
  offset? : (Int32, Int32),
) -> Unit raise UiaError {
  let rect = pointer_bounds(self)
  let (x, y) = match offset {
    Some(_) => rect.at(offset)
    None => self.clickable_point().unwrap_or(rect.at(None))
  }
  ffi_mouse(
    self,
    x,
    y,
    button.id(),
    if double_click {
      2
    } else {
      1
    },
    0,
    false,
    0,
    0,
    0,
  )
  check("SendInput(click)")
}

///|
/// Positive wheel notches scroll up, or right when horizontal is true.
pub fn Element::wheel(
  self : Element,
  notches : Int32,
  horizontal~ : Bool = false,
  offset? : (Int32, Int32),
) -> Unit raise UiaError {
  if notches < -10000 || notches > 10000 || notches == 0 {
    raise InvalidArgument("expected 1..10000 wheel steps in either direction")
  }
  let (x, y) = pointer_bounds(self).at(offset)
  ffi_mouse(self, x, y, 0, 0, notches * 120, horizontal, 0, 0, 0)
  check("SendInput(wheel)")
}

///|
/// Drag in one foreground window. Offsets are relative to their respective elements.
pub fn Element::drag_to(
  self : Element,
  target : Element,
  from? : (Int32, Int32),
  to? : (Int32, Int32),
  steps~ : Int32 = 16,
  button~ : MouseButton = Left,
) -> Unit raise UiaError {
  if steps < 1 || steps > 128 {
    raise InvalidArgument("expected 1..128 drag steps")
  }
  let (x, y) = pointer_bounds(self).at(from)
  let (tx, ty) = pointer_bounds(target).at(to)
  ffi_mouse(self, x, y, button.id(), 0, 0, false, tx, ty, steps)
  check("SendInput(drag)")
}
