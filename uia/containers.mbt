///|
#borrow(p)
extern "C" fn ffi_selection(p : Pattern) -> ElementArray = "moonuia_selection"

///|
#borrow(p)
extern "C" fn ffi_headers(p : Pattern, columns : Bool) -> ElementArray = "moonuia_headers"

///|
#borrow(p)
extern "C" fn ffi_cell(p : Pattern, row : Int32, column : Int32) -> Element = "moonuia_cell"

///|
#borrow(p)
extern "C" fn ffi_grid_size(p : Pattern) -> FixedArray[Int32] = "moonuia_grid_size"

///|
#borrow(p)
extern "C" fn ffi_cell_position(p : Pattern) -> FixedArray[Int32] = "moonuia_cell_position"

///|
#borrow(p)
extern "C" fn ffi_scroll(p : Pattern, x : Int32, y : Int32) -> Unit = "moonuia_scroll"

///|
#borrow(p)
extern "C" fn ffi_scroll_to(p : Pattern, x : Double, y : Double) -> Unit = "moonuia_scroll_to"

///|
#borrow(p)
extern "C" fn ffi_scroll_state(p : Pattern) -> FixedArray[Double] = "moonuia_scroll_state"

///|
#borrow(p)
extern "C" fn ffi_transform(
  p : Pattern,
  resize : Bool,
  a : Double,
  b : Double,
) -> Unit = "moonuia_transform"

///|
pub const PatternSelection : Int32 = 10001

///|
pub const PatternScroll : Int32 = 10004

///|
pub const PatternGrid : Int32 = 10006

///|
pub const PatternGridItem : Int32 = 10007

///|
pub const PatternTable : Int32 = 10012

///|
pub const PatternTransform : Int32 = 10016

///|
pub fn Element::selected_items(self : Element) -> Array[Element] raise UiaError {
  let items = ffi_selection(pattern(self, PatternSelection, "SelectionPattern"))
  check("SelectionPattern.GetCurrentSelection")
  collect(items)
}

///|
pub fn Element::column_headers(self : Element) -> Array[Element] raise UiaError {
  let items = ffi_headers(pattern(self, PatternTable, "TablePattern"), true)
  check("TablePattern.GetCurrentColumnHeaders")
  collect(items)
}

///|
pub fn Element::row_headers(self : Element) -> Array[Element] raise UiaError {
  let items = ffi_headers(pattern(self, PatternTable, "TablePattern"), false)
  check("TablePattern.GetCurrentRowHeaders")
  collect(items)
}

///|
/// Return (rows, columns).
pub fn Element::grid_size(self : Element) -> (Int32, Int32) raise UiaError {
  let size = ffi_grid_size(pattern(self, PatternGrid, "GridPattern"))
  check("GridPattern.GetSize")
  (size[0], size[1])
}

///|
/// Fetch a cell by zero-based indices. Virtualized providers may require scrolling first.
pub fn Element::cell(
  self : Element,
  row : Int32,
  column : Int32,
) -> Element raise UiaError {
  if row < 0 || column < 0 {
    raise InvalidArgument("negative cell index")
  }
  let e = ffi_cell(pattern(self, PatternGrid, "GridPattern"), row, column)
  check("GridPattern.GetItem")
  require_element(e, "grid cell")
}

///|
#derive(Eq, Debug)
pub struct CellPosition {
  row : Int32
  column : Int32
  row_span : Int32
  column_span : Int32
}

///|
pub fn Element::cell_position(self : Element) -> CellPosition raise UiaError {
  let pos = ffi_cell_position(pattern(self, PatternGridItem, "GridItemPattern"))
  check("GridItemPattern.GetPosition")
  { row: pos[0], column: pos[1], row_span: pos[2], column_span: pos[3], }
}

///|
#derive(Eq, Debug)
pub(all) enum ScrollAmount {
  PageBack
  StepBack
  NoScroll
  PageForward
  StepForward
}

///|
fn ScrollAmount::id(self : ScrollAmount) -> Int32 {
  match self {
    PageBack => 0
    StepBack => 1
    NoScroll => 2
    PageForward => 3
    StepForward => 4
  }
}

///|
#derive(Debug)
pub struct ScrollState {
  horizontal : Double?
  vertical : Double?
  view_width : Double
  view_height : Double
}

///|
/// Positions and visible fractions are percentages. None means that axis cannot scroll.
pub fn Element::scroll_state(self : Element) -> ScrollState raise UiaError {
  let a = ffi_scroll_state(pattern(self, PatternScroll, "ScrollPattern"))
  check("ScrollPattern.GetState")
  {
    horizontal: if a[0] < 0.0 {
      None
    } else {
      Some(a[0])
    },
    vertical: if a[1] < 0.0 {
      None
    } else {
      Some(a[1])
    },
    view_width: a[2],
    view_height: a[3],
  }
}

///|
pub fn Element::scroll(
  self : Element,
  horizontal~ : ScrollAmount = NoScroll,
  vertical~ : ScrollAmount = NoScroll,
) -> Unit raise UiaError {
  if horizontal == NoScroll && vertical == NoScroll {
    raise InvalidArgument("specify a scroll direction")
  }
  ffi_scroll(
    pattern(self, PatternScroll, "ScrollPattern"),
    horizontal.id(),
    vertical.id(),
  )
  check("ScrollPattern.Scroll")
}

///|
/// Set either axis to a percentage in 0..100. Omitted axes remain unchanged.
pub fn Element::scroll_to(
  self : Element,
  horizontal? : Double,
  vertical? : Double,
) -> Unit raise UiaError {
  if horizontal is None && vertical is None {
    raise InvalidArgument("specify a scroll percent")
  }
  for axis in [horizontal, vertical] {
    if axis is Some(v) && (!v.is_finite() || v < 0.0 || v > 100.0) {
      raise InvalidArgument("expected 0..100 percent")
    }
  }
  ffi_scroll_to(
    pattern(self, PatternScroll, "ScrollPattern"),
    horizontal.unwrap_or(-1.0),
    vertical.unwrap_or(-1.0),
  )
  check("ScrollPattern.SetScrollPercent")
}

///|
pub fn Element::move_to(
  self : Element,
  x : Int32,
  y : Int32,
) -> Unit raise UiaError {
  ffi_transform(
    pattern(self, PatternTransform, "TransformPattern"),
    false,
    x.to_double(),
    y.to_double(),
  )
  check("TransformPattern.Move")
}

///|
pub fn Element::resize(
  self : Element,
  width : Int32,
  height : Int32,
) -> Unit raise UiaError {
  if width <= 0 || height <= 0 {
    raise InvalidArgument("expected a positive size")
  }
  ffi_transform(
    pattern(self, PatternTransform, "TransformPattern"),
    true,
    width.to_double(),
    height.to_double(),
  )
  check("TransformPattern.Resize")
}
