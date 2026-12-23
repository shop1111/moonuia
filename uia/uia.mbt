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
  ComError(op~ : String, hr~ : Int32, message~ : String)
  NotFound(String)
  PatternNotSupported(String)
  Timeout(Int32)
  InvalidArgument(String)
  Ambiguous(Int32)
}

///|
pub impl Show for UiaError with fn output(self, logger) {
  match self {
    ComError(op~, hr~, message~) =>
      logger.write_string("ComError(\{op}: \{hr_hex(hr)} \{message})")
    NotFound(what) => logger.write_string("NotFound(\{what})")
    Timeout(ms) => logger.write_string("Timed out after \{ms} ms")
    InvalidArgument(msg) => logger.write_string("Invalid argument: \{msg}")
    Ambiguous(n) => logger.write_string("Expected one element, found \{n}")
    PatternNotSupported(what) =>
      logger.write_string("PatternNotSupported(\{what})")
  }
}

///|
pub const TreeScopeElement : Int32 = 1

///|
pub const TreeScopeChildren : Int32 = 2

///|
pub const TreeScopeDescendants : Int32 = 4

///|
pub const TreeScopeSubtree : Int32 = 7

///|
pub const PropRuntimeId : Int32 = 30000

///|
pub const PropBoundingRectangle : Int32 = 30001

///|
pub const PropProcessId : Int32 = 30002

///|
pub const PropControlType : Int32 = 30003

///|
pub const PropName : Int32 = 30005

///|
pub const PropAutomationId : Int32 = 30011

///|
pub const PropClassName : Int32 = 30012

///|
pub const PropNativeWindowHandle : Int32 = 30020

///|
pub const PropIsValuePatternAvailable : Int32 = 30043

///|
pub const PatternInvoke : Int32 = 10000

///|
pub const PatternValue : Int32 = 10002

///|
pub const PatternWindow : Int32 = 10009

// Object kinds used by the C-side counters.

///|
pub const KindElement : Int32 = 0

///|
pub const KindCondition : Int32 = 1

///|
pub const KindArray : Int32 = 4

///|
pub const KindPattern : Int32 = 5

// ------------------------------------------------------------------ errors

///|
pub fn hr_hex(hr : Int32) -> String {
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
fn uia_hr_name(hr : Int32) -> String? {
  match hr.reinterpret_as_uint() {
    0x80040200U => Some("UIA_E_ELEMENTNOTENABLED")
    0x80040201U => Some("UIA_E_ELEMENTNOTAVAILABLE")
    0x80040202U => Some("UIA_E_NOCLICKABLEPOINT")
    0x80040203U => Some("UIA_E_PROXYASSEMBLYNOTLOADED")
    0x80040204U => Some("UIA_E_NOTSUPPORTED")
    0x80131509U => Some("UIA_E_INVALIDOPERATION")
    0x80131505U => Some("UIA_E_TIMEOUT")
    0x80131515U => Some("COR_E_NOTSUPPORTED")
    _ => None
  }
}

///|
/// Providers can advertise a pattern but omit an individual operation.
pub fn UiaError::is_unsupported(self : UiaError) -> Bool {
  match self {
    PatternNotSupported(_) => true
    ComError(hr~, ..) =>
      match hr.reinterpret_as_uint() {
        0x80040204U | 0x80131515U | 0x80004001U => true
        _ => false
      }
    _ => false
  }
}

///|
pub fn hr_message(hr : Int32) -> String {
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
/// Call once per client scope, with a matching defer uninit() on the same thread.
/// DPI awareness is process-wide and only requested on the outermost call.
pub fn initialize(
  mta~ : Bool = true,
  dpi_aware~ : Bool = false,
) -> Unit raise UiaError {
  let hr = ffi_init(if mta { 1 } else { 0 }, if dpi_aware { 1 } else { 0 })
  if hr < 0 {
    raise ComError(
      op="CoInitializeEx/CoCreateInstance",
      hr~,
      message=hr_message(hr),
    )
  }
}

///|
/// The last matching call releases all live wrappers, including escaped handles.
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
pub impl Show for Stats with fn output(self, logger) {
  logger.write_string(
    "created=\{self.created} released=\{self.released} released_to_zero=\{self.released_to_zero} null_finalized=\{self.null_finalized} after_uninit=\{self.after_uninit}",
  )
}

///|
pub fn stats(kind : Int32) -> Stats {
  {
    created: ffi_stat(0, kind),
    released: ffi_stat(1, kind),
    released_to_zero: ffi_stat(2, kind),
    null_finalized: ffi_stat(3, kind),
    after_uninit: ffi_stat(4, kind),
  }
}

///|
/// Pass a trusted Windows command line to CreateProcessW. Quote executable
/// paths with spaces. The launcher PID may differ from the window owner.
pub fn spawn(cmdline : String) -> Int32 raise UiaError {
  if cmdline.contains("\u0000") {
    raise InvalidArgument("NUL in command")
  }
  let pid = ffi_spawn(cmdline)
  if pid < 0 {
    let hr = (0x80070000U | ((-pid).reinterpret_as_uint() & 0xFFFFU)).reinterpret_as_int()
    raise ComError(op="CreateProcessW", hr~, message=hr_message(hr))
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
  require_element(e, "GetRootElement")
}

///|
pub fn from_handle(hwnd : Int64) -> Element raise UiaError {
  let e = ffi_from_handle(hwnd)
  check("ElementFromHandle")
  require_element(e, "ElementFromHandle")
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
pub fn Element::com_refcount(self : Element) -> Int32 {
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
pub fn Element::control_type(self : Element) -> Int32 raise UiaError {
  let v = ffi_elem_int(self, 0, 0)
  check("get_CurrentControlType")
  v.to_int()
}

///|
pub fn Element::process_id(self : Element) -> Int32 raise UiaError {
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
pub fn Element::runtime_id(self : Element) -> FixedArray[Int32] raise UiaError {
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
pub fn Element::cached_control_type(self : Element) -> Int32 raise UiaError {
  let v = ffi_elem_int(self, 0, 1)
  check("get_CachedControlType")
  v.to_int()
}

///|
/// A property read through the VARIANT path.
pub(all) enum PropValue {
  Empty
  Str(String)
  Int(Int64)
  Float(Double)
  Ints(FixedArray[Int32])
  Doubles(FixedArray[Double])
  Other(Int32) // VARTYPE we do not convert yet
}

///|
pub impl Show for PropValue with fn output(self, logger) {
  match self {
    Empty => logger.write_string("VT_EMPTY")
    Str(s) => logger.write_string("VT_BSTR \{s.escape()}")
    Int(v) => logger.write_string("int \{v}")
    Ints(items) => logger.write_string("ints \{Repr(items)}")
    Doubles(items) => logger.write_string("doubles \{Repr(items)}")
    Float(v) => logger.write_string("double \{v}")
    Other(vt) => logger.write_string("VARTYPE \{vt}")
  }
}

///|
pub fn Element::property(
  self : Element,
  prop : Int32,
  cached~ : Bool = false,
) -> PropValue raise UiaError {
  let vt = ffi_prop_fetch(self, prop, if cached { 1 } else { 0 })
  take_variant(vt, "GetPropertyValue(\{prop})")
}

///|
fn take_variant(vt : Int32, op : String) -> PropValue raise UiaError {
  defer ffi_prop_clear()
  check(op)
  match vt {
    0 => Empty // VT_EMPTY
    8 => Str(ffi_prop_as_string()) // VT_BSTR
    3 | 11 | 20 => Int(ffi_prop_as_int()) // VT_I4, VT_BOOL, VT_I8
    5 => Float(ffi_prop_double())
    0x2003 => {
      let items = ffi_prop_ints()
      check("SafeArray(I4)")
      Ints(items)
    }
    0x2005 => {
      let items = ffi_prop_doubles()
      check("SafeArray(R8)")
      Doubles(items)
    }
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
pub fn int_condition(prop : Int32, value : Int32) -> Condition raise UiaError {
  let c = ffi_cond_int(prop, value)
  check("CreatePropertyCondition(\{prop})")
  c
}

///|
/// Use UIA string comparison flags. Exact case-sensitive matches are the default.
pub fn str_condition(
  prop : Int32,
  value : String,
  ignore_case~ : Bool = false,
  substring~ : Bool = false,
) -> Condition raise UiaError {
  let flags = (if ignore_case { 1 } else { 0 }) +
    (if substring { 2 } else { 0 })
  let c = ffi_cond_str(prop, value, flags)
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
  scope : Int32,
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
  scope : Int32,
  cond : Condition,
) -> Array[Element] raise UiaError {
  let arr = ffi_find_all(self, scope, cond, ffi_null_cache())
  check("FindAll")
  collect(arr)
}

///|
pub fn cache_request(props : Array[Int32]) -> CacheRequest raise UiaError {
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
  scope : Int32,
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
pub fn Walker::first_child(
  self : Walker,
  e : Element,
) -> Element? raise UiaError {
  let r = ffi_walk(self, e, 1)
  check("GetFirstChildElement")
  opt(r)
}

///|
pub fn Walker::next_sibling(
  self : Walker,
  e : Element,
) -> Element? raise UiaError {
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
