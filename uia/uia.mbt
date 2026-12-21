// Thin MoonBit binding over uia_stub.c. Each abstract type below is a MoonBit
// external object whose payload holds one COM pointer; the C finalizer releases it.

///|
type Element

///|
type Condition

///|
type Walker

///|
type CacheRequest

///|
priv type ElementArray

///|
priv type Pattern

///|
pub(all) suberror UiaError {
  ComError(op~ : String, hr~ : Int, message~ : String)
  NotFound(String)
  PatternNotSupported(String)
}

///|
pub impl Show for UiaError with output(self, logger) {
  match self {
    ComError(op~, hr~, message~) =>
      logger.write_string("ComError(\{op}: \{hr_hex(hr)} \{message})")
    NotFound(what) => logger.write_string("NotFound(\{what})")
    PatternNotSupported(what) => logger.write_string("PatternNotSupported(\{what})")
  }
}

///|
pub const TreeScopeElement : Int = 1

///|
pub const TreeScopeChildren : Int = 2

///|
pub const TreeScopeDescendants : Int = 4

///|
pub const TreeScopeSubtree : Int = 7

///|
pub const PropRuntimeId : Int = 30000

///|
pub const PropBoundingRectangle : Int = 30001

///|
pub const PropProcessId : Int = 30002

///|
pub const PropControlType : Int = 30003

///|
pub const PropName : Int = 30005

///|
pub const PropAutomationId : Int = 30011

///|
pub const PropClassName : Int = 30012

///|
pub const PropNativeWindowHandle : Int = 30020

///|
pub const PropIsValuePatternAvailable : Int = 30043

///|
pub const PatternInvoke : Int = 10000

///|
pub const PatternValue : Int = 10002

///|
pub const PatternWindow : Int = 10009

// Object kinds used by the C-side counters.

///|
pub const KindElement : Int = 0

///|
pub const KindCondition : Int = 1

///|
pub const KindArray : Int = 4

///|
pub const KindPattern : Int = 5

///|
extern "C" fn ffi_init(mta : Int) -> Int = "moonuia_init"

///|
extern "C" fn ffi_uninit() -> Unit = "moonuia_uninit"

///|
extern "C" fn ffi_last_hr() -> Int = "moonuia_last_hr"

///|
extern "C" fn ffi_stat(which : Int, kind : Int) -> Int64 = "moonuia_stat"

///|
extern "C" fn ffi_hr_message(hr : Int) -> String = "moonuia_hr_message"

///|
pub extern "C" fn now_ms() -> Double = "moonuia_now_ms"

///|
pub extern "C" fn sleep_ms(ms : Int) -> Unit = "moonuia_sleep_ms"

///|
pub extern "C" fn private_bytes() -> Int64 = "moonuia_private_bytes"

///|
#borrow(cmdline)
extern "C" fn ffi_spawn(cmdline : String) -> Int = "moonuia_spawn"

///|
extern "C" fn ffi_root() -> Element = "moonuia_root"

///|
extern "C" fn ffi_from_handle(hwnd : Int64) -> Element = "moonuia_from_handle"

///|
#borrow(e)
extern "C" fn ffi_is_null(e : Element) -> Bool = "moonuia_is_null"

///|
#borrow(e)
extern "C" fn ffi_release(e : Element) -> Unit = "moonuia_release"

///|
#borrow(e)
extern "C" fn ffi_refcount(e : Element) -> Int = "moonuia_refcount"

///|
#borrow(a, b)
extern "C" fn ffi_same(a : Element, b : Element) -> Bool = "moonuia_same"

///|
#borrow(e)
extern "C" fn ffi_elem_str(e : Element, which : Int, cached : Int) -> String = "moonuia_elem_str"

///|
#borrow(e)
extern "C" fn ffi_elem_int(e : Element, which : Int, cached : Int) -> Int64 = "moonuia_elem_int"

///|
#borrow(e)
extern "C" fn ffi_elem_rect(e : Element, cached : Int) -> FixedArray[Double] = "moonuia_elem_rect"

///|
#borrow(e)
extern "C" fn ffi_elem_runtime_id(e : Element) -> FixedArray[Int] = "moonuia_elem_runtime_id"

///|
#borrow(e)
extern "C" fn ffi_prop_fetch(e : Element, prop : Int, cached : Int) -> Int = "moonuia_prop_fetch"

///|
extern "C" fn ffi_prop_as_string() -> String = "moonuia_prop_as_string"

///|
extern "C" fn ffi_prop_as_int() -> Int64 = "moonuia_prop_as_int"

///|
extern "C" fn ffi_cond_true() -> Condition = "moonuia_cond_true"

///|
extern "C" fn ffi_cond_int(prop : Int, value : Int) -> Condition = "moonuia_cond_int"

///|
#borrow(value)
extern "C" fn ffi_cond_str(prop : Int, value : String) -> Condition = "moonuia_cond_str"

///|
#borrow(a, b)
extern "C" fn ffi_cond_and(a : Condition, b : Condition) -> Condition = "moonuia_cond_and"

///|
#borrow(e, cond)
extern "C" fn ffi_find_first(e : Element, scope : Int, cond : Condition) -> Element = "moonuia_find_first"

///|
#borrow(e, cond, cache)
extern "C" fn ffi_find_all(
  e : Element,
  scope : Int,
  cond : Condition,
  cache : CacheRequest,
) -> ElementArray = "moonuia_find_all"

///|
#borrow(a)
extern "C" fn ffi_array_len(a : ElementArray) -> Int = "moonuia_array_len"

///|
#borrow(a)
extern "C" fn ffi_array_get(a : ElementArray, i : Int) -> Element = "moonuia_array_get"

///|
#borrow(props)
extern "C" fn ffi_cache_request(props : FixedArray[Int], scope : Int) -> CacheRequest = "moonuia_cache_request"

///|
extern "C" fn ffi_null_cache(kind : Int) -> CacheRequest = "moonuia_null"

///|
extern "C" fn ffi_control_walker() -> Walker = "moonuia_control_walker"

///|
#borrow(w, e)
extern "C" fn ffi_walk(w : Walker, e : Element, which : Int) -> Element = "moonuia_walk"

///|
#borrow(e)
extern "C" fn ffi_pattern(e : Element, id : Int) -> Pattern = "moonuia_pattern"

///|
#borrow(p)
extern "C" fn ffi_pattern_is_null(p : Pattern) -> Bool = "moonuia_is_null"

///|
#borrow(p)
extern "C" fn ffi_invoke(p : Pattern) -> Int = "moonuia_invoke"

///|
#borrow(p, s)
extern "C" fn ffi_value_set(p : Pattern, s : String) -> Int = "moonuia_value_set"

///|
#borrow(p)
extern "C" fn ffi_value_get(p : Pattern) -> String = "moonuia_value_get"

///|
#borrow(p)
extern "C" fn ffi_window_close(p : Pattern) -> Int = "moonuia_window_close"

// ------------------------------------------------------------------ errors

///|
pub fn hr_hex(hr : Int) -> String {
  let u = hr.reinterpret_as_uint()
  let digits = "0123456789ABCDEF"
  let buf = StringBuilder()
  buf.write_string("0x")
  for i = 7; i >= 0; i = i - 1 {
    let d = ((u >> (i * 4)) & 0xF).reinterpret_as_int()
    buf.write_char(digits.get_char(d).unwrap())
  }
  buf.to_string()
}

///|
/// Name for HRESULTs that FormatMessage does not know (UIA facility codes).
fn uia_hr_name(hr : Int) -> String? {
  match hr.reinterpret_as_uint() {
    0x80040200U => Some("UIA_E_ELEMENTNOTENABLED")
    0x80040201U => Some("UIA_E_ELEMENTNOTAVAILABLE")
    0x80040202U => Some("UIA_E_NOCLICKABLEPOINT")
    0x80040203U => Some("UIA_E_PROXYASSEMBLYNOTLOADED")
    0x80040204U => Some("UIA_E_NOTSUPPORTED")
    0x80131509U => Some("UIA_E_INVALIDOPERATION")
    0x80131505U => Some("UIA_E_TIMEOUT")
    _ => None
  }
}

///|
pub fn hr_message(hr : Int) -> String {
  match uia_hr_name(hr) {
    Some(name) => name
    None => ffi_hr_message(hr)
  }
}

///|
fn check(op : String) -> Unit raise UiaError {
  let hr = ffi_last_hr()
  if hr < 0 {
    raise ComError(op~, hr~, message=hr_message(hr))
  }
}

// ------------------------------------------------------------------ lifecycle

///|
pub fn initialize(mta? : Bool = true) -> Unit raise UiaError {
  let hr = ffi_init(if mta { 1 } else { 0 })
  if hr < 0 {
    raise ComError(op="CoInitializeEx/CoCreateInstance", hr~, message=hr_message(hr))
  }
}

///|
pub fn uninit() -> Unit {
  ffi_uninit()
}

///|
pub struct Stats {
  created : Int64
  released : Int64
  released_to_zero : Int64
  null_finalized : Int64
  after_uninit : Int64
}

///|
pub impl Show for Stats with output(self, logger) {
  logger.write_string(
    "created=\{self.created} released=\{self.released} released_to_zero=\{self.released_to_zero} null_finalized=\{self.null_finalized} after_uninit=\{self.after_uninit}",
  )
}

///|
pub fn stats(kind : Int) -> Stats {
  {
    created: ffi_stat(0, kind),
    released: ffi_stat(1, kind),
    released_to_zero: ffi_stat(2, kind),
    null_finalized: ffi_stat(3, kind),
    after_uninit: ffi_stat(4, kind),
  }
}

///|
pub fn spawn(cmdline : String) -> Int raise UiaError {
  let pid = ffi_spawn(cmdline)
  if pid < 0 {
    raise ComError(op="CreateProcessW", hr=-pid, message="Win32 error \{-pid}")
  }
  pid
}

// ------------------------------------------------------------------ elements

///|
fn opt(e : Element) -> Element? {
  if ffi_is_null(e) {
    None
  } else {
    Some(e)
  }
}

///|
pub fn root() -> Element raise UiaError {
  let e = ffi_root()
  check("GetRootElement")
  e
}

///|
pub fn from_handle(hwnd : Int64) -> Element raise UiaError {
  let e = ffi_from_handle(hwnd)
  check("ElementFromHandle")
  e
}

///|
pub fn Element::release(self : Element) -> Unit {
  ffi_release(self)
}

///|
pub fn Element::is_released(self : Element) -> Bool {
  ffi_is_null(self)
}

///|
pub fn Element::com_refcount(self : Element) -> Int {
  ffi_refcount(self)
}

///|
pub fn Element::same(self : Element, other : Element) -> Bool {
  ffi_same(self, other)
}

///|
pub fn Element::name(self : Element) -> String raise UiaError {
  let s = ffi_elem_str(self, 0, 0)
  check("get_CurrentName")
  s
}

///|
pub fn Element::automation_id(self : Element) -> String raise UiaError {
  let s = ffi_elem_str(self, 1, 0)
  check("get_CurrentAutomationId")
  s
}

///|
pub fn Element::class_name(self : Element) -> String raise UiaError {
  let s = ffi_elem_str(self, 2, 0)
  check("get_CurrentClassName")
  s
}

///|
pub fn Element::framework_id(self : Element) -> String raise UiaError {
  let s = ffi_elem_str(self, 3, 0)
  check("get_CurrentFrameworkId")
  s
}

///|
pub fn Element::control_type(self : Element) -> Int raise UiaError {
  let v = ffi_elem_int(self, 0, 0)
  check("get_CurrentControlType")
  v.to_int()
}

///|
pub fn Element::process_id(self : Element) -> Int raise UiaError {
  let v = ffi_elem_int(self, 1, 0)
  check("get_CurrentProcessId")
  v.to_int()
}

///|
pub fn Element::native_window_handle(self : Element) -> Int64 raise UiaError {
  let v = ffi_elem_int(self, 2, 0)
  check("get_CurrentNativeWindowHandle")
  v
}

///|
/// [x, y, width, height]
pub fn Element::rect(self : Element) -> FixedArray[Double] raise UiaError {
  let r = ffi_elem_rect(self, 0)
  check("get_CurrentBoundingRectangle")
  r
}

///|
pub fn Element::runtime_id(self : Element) -> FixedArray[Int] raise UiaError {
  let r = ffi_elem_runtime_id(self)
  check("GetRuntimeId")
  r
}

///|
pub fn Element::cached_name(self : Element) -> String raise UiaError {
  let s = ffi_elem_str(self, 0, 1)
  check("get_CachedName")
  s
}

///|
pub fn Element::cached_class_name(self : Element) -> String raise UiaError {
  let s = ffi_elem_str(self, 2, 1)
  check("get_CachedClassName")
  s
}

///|
pub fn Element::cached_control_type(self : Element) -> Int raise UiaError {
  let v = ffi_elem_int(self, 0, 1)
  check("get_CachedControlType")
  v.to_int()
}

///|
/// A property read through the VARIANT path.
pub enum PropValue {
  Empty
  Str(String)
  Int(Int64)
  Other(Int) // VARTYPE we do not convert yet
}

///|
pub impl Show for PropValue with output(self, logger) {
  match self {
    Empty => logger.write_string("VT_EMPTY")
    Str(s) => logger.write_string("VT_BSTR \{s.escape()}")
    Int(v) => logger.write_string("int \{v}")
    Other(vt) => logger.write_string("VARTYPE \{vt}")
  }
}

///|
pub fn Element::property(
  self : Element,
  prop : Int,
  cached? : Bool = false,
) -> PropValue raise UiaError {
  let vt = ffi_prop_fetch(self, prop, if cached { 1 } else { 0 })
  check("GetPropertyValue(\{prop})")
  match vt {
    0 => Empty // VT_EMPTY
    8 => Str(ffi_prop_as_string()) // VT_BSTR
    3 | 11 | 20 => Int(ffi_prop_as_int()) // VT_I4, VT_BOOL, VT_I8
    other => Other(other)
  }
}

// ------------------------------------------------------------------ conditions

///|
pub fn true_condition() -> Condition raise UiaError {
  let c = ffi_cond_true()
  check("CreateTrueCondition")
  c
}

///|
pub fn int_condition(prop : Int, value : Int) -> Condition raise UiaError {
  let c = ffi_cond_int(prop, value)
  check("CreatePropertyCondition(\{prop})")
  c
}

///|
pub fn str_condition(prop : Int, value : String) -> Condition raise UiaError {
  let c = ffi_cond_str(prop, value)
  check("CreatePropertyCondition(\{prop})")
  c
}

///|
pub fn and_condition(a : Condition, b : Condition) -> Condition raise UiaError {
  let c = ffi_cond_and(a, b)
  check("CreateAndCondition")
  c
}

// ------------------------------------------------------------------ search

///|
pub fn Element::find_first(
  self : Element,
  scope : Int,
  cond : Condition,
) -> Element? raise UiaError {
  let e = ffi_find_first(self, scope, cond)
  check("FindFirst")
  opt(e)
}

///|
fn collect(arr : ElementArray) -> Array[Element] raise UiaError {
  let n = ffi_array_len(arr)
  check("ElementArray.get_Length")
  let out = []
  for i in 0..<n {
    let e = ffi_array_get(arr, i)
    check("ElementArray.GetElement")
    out.push(e)
  }
  out
}

///|
pub fn Element::find_all(
  self : Element,
  scope : Int,
  cond : Condition,
) -> Array[Element] raise UiaError {
  let arr = ffi_find_all(self, scope, cond, ffi_null_cache(3))
  check("FindAll")
  collect(arr)
}

///|
pub fn cache_request(props : Array[Int]) -> CacheRequest raise UiaError {
  let fa = FixedArray::make(props.length(), 0)
  for i, p in props {
    fa[i] = p
  }
  let req = ffi_cache_request(fa, TreeScopeElement)
  check("CreateCacheRequest")
  req
}

///|
pub fn Element::find_all_cached(
  self : Element,
  scope : Int,
  cond : Condition,
  cache : CacheRequest,
) -> Array[Element] raise UiaError {
  let arr = ffi_find_all(self, scope, cond, cache)
  check("FindAllBuildCache")
  collect(arr)
}

// ------------------------------------------------------------------ walker

///|
pub fn control_view_walker() -> Walker raise UiaError {
  let w = ffi_control_walker()
  check("get_ControlViewWalker")
  w
}

///|
pub fn Walker::first_child(self : Walker, e : Element) -> Element? raise UiaError {
  let r = ffi_walk(self, e, 1)
  check("GetFirstChildElement")
  opt(r)
}

///|
pub fn Walker::next_sibling(self : Walker, e : Element) -> Element? raise UiaError {
  let r = ffi_walk(self, e, 2)
  check("GetNextSiblingElement")
  opt(r)
}

///|
pub fn Walker::parent(self : Walker, e : Element) -> Element? raise UiaError {
  let r = ffi_walk(self, e, 0)
  check("GetParentElement")
  opt(r)
}

// ------------------------------------------------------------------ patterns

///|
fn pattern(e : Element, id : Int, label : String) -> Pattern raise UiaError {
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
pub fn Element::set_value(self : Element, value : String) -> Unit raise UiaError {
  let p = pattern(self, PatternValue, "ValuePattern")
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
pub fn control_type_name(id : Int) -> String {
  let names = [
    "Button", "Calendar", "CheckBox", "ComboBox", "Edit", "Hyperlink", "Image", "ListItem",
    "List", "Menu", "MenuBar", "MenuItem", "ProgressBar", "RadioButton", "ScrollBar",
    "Slider", "Spinner", "StatusBar", "Tab", "TabItem", "Text", "ToolBar", "ToolTip",
    "Tree", "TreeItem", "Custom", "Group", "Thumb", "DataGrid", "DataItem", "Document",
    "SplitButton", "Window", "Pane", "Header", "HeaderItem", "Table", "TitleBar",
    "Separator", "SemanticZoom", "AppBar",
  ]
  let i = id - 50000
  if i >= 0 && i < names.length() {
    names[i]
  } else {
    "Unknown(\{id})"
  }
}
