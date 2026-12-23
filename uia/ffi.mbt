///|
extern "C" fn ffi_init(mta : Int32, dpi : Int32) -> Int32 = "moonuia_init"

///|
extern "C" fn ffi_uninit() -> Unit = "moonuia_uninit"

///|
extern "C" fn ffi_last_hr() -> Int32 = "moonuia_last_hr"

///|
extern "C" fn ffi_stat(which : Int32, kind : Int32) -> Int64 = "moonuia_stat"

///|
extern "C" fn ffi_hr_message(hr : Int32) -> String = "moonuia_hr_message"

///|
pub extern "C" fn now_ms() -> Double = "moonuia_now_ms"

///|
pub extern "C" fn sleep_ms(ms : Int32) -> Unit = "moonuia_sleep_ms"

///|
pub extern "C" fn private_bytes() -> Int64 = "moonuia_private_bytes"

///|
#borrow(cmdline)
extern "C" fn ffi_spawn(cmdline : String) -> Int32 = "moonuia_spawn"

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
extern "C" fn ffi_refcount(e : Element) -> Int32 = "moonuia_refcount"

///|
#borrow(a, b)
extern "C" fn ffi_same(a : Element, b : Element) -> Bool = "moonuia_same"

///|
#borrow(e)
extern "C" fn ffi_elem_str(
  e : Element,
  which : Int32,
  cached : Int32,
) -> String = "moonuia_elem_str"

///|
#borrow(e)
extern "C" fn ffi_elem_int(e : Element, which : Int32, cached : Int32) -> Int64 = "moonuia_elem_int"

///|
#borrow(e)
extern "C" fn ffi_elem_rect(e : Element, cached : Int32) -> FixedArray[Double] = "moonuia_elem_rect"

///|
#borrow(e)
extern "C" fn ffi_elem_runtime_id(e : Element) -> FixedArray[Int32] = "moonuia_elem_runtime_id"

///|
#borrow(e)
extern "C" fn ffi_prop_fetch(
  e : Element,
  prop : Int32,
  cached : Int32,
) -> Int32 = "moonuia_prop_fetch"

///|
extern "C" fn ffi_prop_as_string() -> String = "moonuia_prop_as_string"

///|
extern "C" fn ffi_prop_as_int() -> Int64 = "moonuia_prop_as_int"

///|
extern "C" fn ffi_cond_true() -> Condition = "moonuia_cond_true"

///|
extern "C" fn ffi_cond_int(prop : Int32, value : Int32) -> Condition = "moonuia_cond_int"

///|
#borrow(value)
extern "C" fn ffi_cond_str(
  prop : Int32,
  value : String,
  flags : Int32,
) -> Condition = "moonuia_cond_str"

///|
#borrow(a, b)
extern "C" fn ffi_cond_and(a : Condition, b : Condition) -> Condition = "moonuia_cond_and"

///|
#borrow(e, cond)
extern "C" fn ffi_find_first(
  e : Element,
  scope : Int32,
  cond : Condition,
) -> Element = "moonuia_find_first"

///|
#borrow(e, cond, cache)
extern "C" fn ffi_find_all(
  e : Element,
  scope : Int32,
  cond : Condition,
  cache : CacheRequest,
) -> ElementArray = "moonuia_find_all"

///|
#borrow(a)
extern "C" fn ffi_array_len(a : ElementArray) -> Int32 = "moonuia_array_len"

///|
#borrow(a)
extern "C" fn ffi_array_get(a : ElementArray, i : Int32) -> Element = "moonuia_array_get"

///|
#borrow(props)
extern "C" fn ffi_cache_request(
  props : FixedArray[Int32],
  scope : Int32,
) -> CacheRequest = "moonuia_cache_request"

///|
extern "C" fn ffi_null_cache() -> CacheRequest = "moonuia_null"

///|
extern "C" fn ffi_control_walker() -> Walker = "moonuia_control_walker"

///|
#borrow(w, e)
extern "C" fn ffi_walk(w : Walker, e : Element, which : Int32) -> Element = "moonuia_walk"

///|
#borrow(e)
extern "C" fn ffi_pattern(e : Element, id : Int32) -> Pattern = "moonuia_pattern"

///|
#borrow(p)
extern "C" fn ffi_pattern_is_null(p : Pattern) -> Bool = "moonuia_is_null"

///|
#borrow(p)
extern "C" fn ffi_invoke(p : Pattern) -> Int32 = "moonuia_invoke"

///|
#borrow(p, s)
extern "C" fn ffi_value_set(p : Pattern, s : String) -> Int32 = "moonuia_value_set"

///|
#borrow(p)
extern "C" fn ffi_value_get(p : Pattern) -> String = "moonuia_value_get"

///|
#borrow(p)
extern "C" fn ffi_window_close(p : Pattern) -> Int32 = "moonuia_window_close"

///|
extern "C" fn ffi_prop_clear() -> Unit = "moonuia_prop_clear"

///|
extern "C" fn ffi_prop_ints() -> FixedArray[Int32] = "moonuia_prop_ints"

///|
extern "C" fn ffi_prop_doubles() -> FixedArray[Double] = "moonuia_prop_doubles"

///|
extern "C" fn ffi_prop_double() -> Double = "moonuia_prop_double"

///|
extern "C" fn ffi_point(x : Int32, y : Int32) -> Element = "moonuia_point"

///|
extern "C" fn ffi_focused() -> Element = "moonuia_focused"

///|
#borrow(e)
extern "C" fn ffi_focus(e : Element) -> Unit = "moonuia_focus"

///|
extern "C" fn ffi_process_name(pid : Int32) -> String = "moonuia_process_name"

///|
extern "C" fn ffi_cond_bool(prop : Int32, value : Bool) -> Condition = "moonuia_cond_bool"

///|
#borrow(a, b)
extern "C" fn ffi_cond_or(a : Condition, b : Condition) -> Condition = "moonuia_cond_or"

///|
#borrow(a)
extern "C" fn ffi_cond_not(a : Condition) -> Condition = "moonuia_cond_not"

///|
extern "C" fn ffi_view(raw : Bool) -> Walker = "moonuia_view"

///|
#borrow(e, cache)
extern "C" fn ffi_update_cache(e : Element, cache : CacheRequest) -> Element = "moonuia_update_cache"

///|
#borrow(w, e, cache)
extern "C" fn ffi_walk_cached(
  w : Walker,
  e : Element,
  cache : CacheRequest,
  first : Bool,
) -> Element = "moonuia_walk_cached"

///|
#borrow(p)
extern "C" fn ffi_toggle(p : Pattern) -> Unit = "moonuia_toggle"

///|
#borrow(p)
extern "C" fn ffi_select(p : Pattern) -> Unit = "moonuia_select"

///|
#borrow(p)
extern "C" fn ffi_add_to_selection(p : Pattern) -> Unit = "moonuia_add_to_selection"

///|
#borrow(p)
extern "C" fn ffi_remove_from_selection(p : Pattern) -> Unit = "moonuia_remove_from_selection"

///|
#borrow(p)
extern "C" fn ffi_expand(p : Pattern) -> Unit = "moonuia_expand"

///|
#borrow(p)
extern "C" fn ffi_collapse(p : Pattern) -> Unit = "moonuia_collapse"

///|
#borrow(p)
extern "C" fn ffi_scroll_into_view(p : Pattern) -> Unit = "moonuia_scroll_into_view"

///|
#borrow(p)
extern "C" fn ffi_is_selected(p : Pattern) -> Bool = "moonuia_is_selected"

///|
#borrow(p)
extern "C" fn ffi_is_read_only(p : Pattern) -> Bool = "moonuia_is_read_only"

///|
#borrow(p)
extern "C" fn ffi_toggle_state(p : Pattern) -> Int32 = "moonuia_toggle_state"

///|
#borrow(p)
extern "C" fn ffi_expand_state(p : Pattern) -> Int32 = "moonuia_expand_state"

///|
#borrow(p)
extern "C" fn ffi_window_state(p : Pattern) -> Int32 = "moonuia_window_state"

///|
#borrow(p)
extern "C" fn ffi_range_value(p : Pattern) -> Double = "moonuia_range_value"

///|
#borrow(p)
extern "C" fn ffi_range_min(p : Pattern) -> Double = "moonuia_range_min"

///|
#borrow(p)
extern "C" fn ffi_range_max(p : Pattern) -> Double = "moonuia_range_max"

///|
#borrow(p)
extern "C" fn ffi_set_window_state(p : Pattern, state : Int32) -> Unit = "moonuia_set_window_state"

///|
#borrow(p)
extern "C" fn ffi_set_range(p : Pattern, value : Double) -> Unit = "moonuia_set_range"

///|
#borrow(p)
extern "C" fn ffi_document_text(p : Pattern, limit : Int32) -> String = "moonuia_document_text"
