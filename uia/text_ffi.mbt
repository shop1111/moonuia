///|
#borrow(p)
extern "C" fn ffi_document_range(p : Pattern) -> TextRange = "moonuia_document_range"

///|
#borrow(p)
extern "C" fn ffi_range_point(p : Pattern, x : Int32, y : Int32) -> TextRange = "moonuia_range_point"

///|
#borrow(p, e)
extern "C" fn ffi_range_child(p : Pattern, e : Element) -> TextRange = "moonuia_range_child"

///|
#borrow(p, active)
extern "C" fn ffi_caret(p : Pattern, active : FixedArray[Int32]) -> TextRange = "moonuia_caret"

///|
#borrow(p)
extern "C" fn ffi_ranges(p : Pattern, visible : Bool) -> TextRanges = "moonuia_ranges"

///|
#borrow(a)
extern "C" fn ffi_ranges_len(a : TextRanges) -> Int32 = "moonuia_ranges_len"

///|
#borrow(a)
extern "C" fn ffi_range_at(a : TextRanges, index : Int32) -> TextRange = "moonuia_range_at"

///|
#borrow(r)
extern "C" fn ffi_range_text(r : TextRange, limit : Int32) -> String = "moonuia_range_text"

///|
#borrow(r)
extern "C" fn ffi_range_clone(r : TextRange) -> TextRange = "moonuia_range_clone"

///|
#borrow(r, needle)
extern "C" fn ffi_range_find(
  r : TextRange,
  needle : String,
  backward : Bool,
  fold : Bool,
) -> TextRange = "moonuia_range_find"

///|
#borrow(r)
extern "C" fn ffi_range_attr(r : TextRange, attr : Int32) -> Int32 = "moonuia_range_attr"

///|
#borrow(r, other)
extern "C" fn ffi_range_compare(
  r : TextRange,
  other : TextRange,
  endpoint : Int32,
  target : Int32,
) -> Int32 = "moonuia_range_compare"

///|
#borrow(r)
extern "C" fn ffi_range_move(
  r : TextRange,
  endpoint : Int32,
  unit : Int32,
  count : Int32,
) -> Int32 = "moonuia_range_move"

///|
#borrow(r, other)
extern "C" fn ffi_range_align(
  r : TextRange,
  endpoint : Int32,
  other : TextRange,
  target : Int32,
) -> Unit = "moonuia_range_align"

///|
#borrow(r)
extern "C" fn ffi_range_expand(r : TextRange, unit : Int32) -> Unit = "moonuia_range_expand"

///|
#borrow(r)
extern "C" fn ffi_range_selection(r : TextRange, mode : Int32) -> Unit = "moonuia_range_selection"

///|
#borrow(r)
extern "C" fn ffi_range_scroll(r : TextRange, top : Bool) -> Unit = "moonuia_range_scroll"

///|
#borrow(r)
extern "C" fn ffi_range_bounds(r : TextRange) -> FixedArray[Double] = "moonuia_range_bounds"

///|
#borrow(r)
extern "C" fn ffi_range_container(r : TextRange) -> Element = "moonuia_range_container"

///|
#borrow(r)
extern "C" fn ffi_range_children(r : TextRange) -> ElementArray = "moonuia_range_children"

///|
#borrow(r)
extern "C" fn ffi_range_null(r : TextRange) -> Bool = "moonuia_is_null"
