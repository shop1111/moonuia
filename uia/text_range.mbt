///|
/// A mutable provider-owned span. Clone before moving endpoints independently.
type TextRange

///|
priv type TextRanges

///|
#derive(Eq, Debug)
pub(all) enum TextUnit {
  Character
  Format
  Word
  Line
  Paragraph
  Page
  Document
}

///|
fn TextUnit::id(self : TextUnit) -> Int32 {
  match self {
    Character => 0
    Format => 1
    Word => 2
    Line => 3
    Paragraph => 4
    Page => 5
    Document => 6
  }
}

///|
#derive(Eq, Debug)
pub(all) enum Endpoint {
  Start
  End
}

///|
fn Endpoint::id(self : Endpoint) -> Int32 {
  match self {
    Start => 0
    End => 1
  }
}

///|
pub const PatternText2 : Int32 = 10024

///|
pub const PropIsTextPatternAvailable : Int32 = 30040

///|
pub(all) enum AttributeValue {
  Flag(Bool)
  Number(Int32)
  Decimal(Double)
  Label(String)
}

///|
#borrow(r, text)
extern "C" fn ffi_find_attribute(
  r : TextRange,
  id : Int32,
  vt : Int32,
  n : Int32,
  real : Double,
  text : String,
  backward : Bool,
) -> TextRange = "moonuia_find_attribute"

///|
/// Find a consecutive span with a scalar UIA text attribute, such as FontName.
pub fn TextRange::find_attribute(
  self : TextRange,
  id : Int32,
  value : AttributeValue,
  backward~ : Bool = false,
) -> TextRange? raise UiaError {
  let (vt, n, real, text) = match value {
    Flag(b) => (11, if b { 1 } else { 0 }, 0.0, "")
    Number(i) => (3, i, 0.0, "")
    Decimal(v) => (5, 0, v, "")
    Label(s) => (8, 0, 0.0, s)
  }
  let result = ffi_find_attribute(self, id, vt, n, real, text, backward)
  check("TextRange.FindAttribute")
  if ffi_range_null(result) {
    None
  } else {
    Some(result)
  }
}

///|
pub const AttrBackgroundColor : Int32 = 40001

///|
pub const AttrFontName : Int32 = 40005

///|
pub const AttrFontSize : Int32 = 40006

///|
pub const AttrFontWeight : Int32 = 40007

///|
pub const AttrForegroundColor : Int32 = 40008

///|
pub const AttrIsItalic : Int32 = 40014

///|
pub const AttrIsReadOnly : Int32 = 40015

///|
fn require_range(r : TextRange, op : String) -> TextRange raise UiaError {
  check(op)
  if ffi_range_null(r) {
    raise NotFound(op)
  }
  r
}

///|
fn text_pattern(e : Element) -> Pattern raise UiaError {
  pattern(e, PatternText, "TextPattern")
}

///|
/// A live range covering the document.
pub fn Element::document_range(self : Element) -> TextRange raise UiaError {
  require_range(
    ffi_document_range(text_pattern(self)),
    "TextPattern.DocumentRange",
  )
}

///|
/// Locate the nearest text position in screen coordinates.
pub fn Element::range_from_point(
  self : Element,
  x : Int32,
  y : Int32,
) -> TextRange raise UiaError {
  require_range(
    ffi_range_point(text_pattern(self), x, y),
    "TextPattern.RangeFromPoint",
  )
}

///|
pub fn Element::range_from_child(
  self : Element,
  child : Element,
) -> TextRange raise UiaError {
  require_range(
    ffi_range_child(text_pattern(self), child),
    "TextPattern.RangeFromChild",
  )
}

///|
/// Returns the caret range and whether the caret is active. Requires TextPattern2.
pub fn Element::caret_range(self : Element) -> (TextRange, Bool) raise UiaError {
  let active = FixedArray::make(1, 0)
  let p = pattern(self, PatternText2, "TextPattern2")
  let r = require_range(ffi_caret(p, active), "TextPattern2.GetCaretRange")
  (r, active[0] != 0)
}

///|
fn ranges(e : Element, visible : Bool) -> Array[TextRange] raise UiaError {
  let a = ffi_ranges(text_pattern(e), visible)
  check(
    if visible {
      "TextPattern.GetVisibleRanges"
    } else {
      "TextPattern.GetSelection"
    },
  )
  let n = ffi_ranges_len(a)
  check("TextRangeArray.Length")
  let out = []
  for i in 0..<n {
    out.push(require_range(ffi_range_at(a, i), "TextRangeArray.GetElement"))
  }
  out
}

///|
/// Some providers return a single empty range for a caret.
pub fn Element::text_selection(
  self : Element,
) -> Array[TextRange] raise UiaError {
  ranges(self, false)
}

///|
pub fn Element::visible_ranges(
  self : Element,
) -> Array[TextRange] raise UiaError {
  ranges(self, true)
}

///|
pub fn TextRange::clone(self : TextRange) -> TextRange raise UiaError {
  require_range(ffi_range_clone(self), "TextRange.Clone")
}

///|
/// Defaults to 4096 characters. Pass -1 for the entire span.
pub fn TextRange::text(
  self : TextRange,
  max_length~ : Int32 = 4096,
) -> String raise UiaError {
  if max_length < -1 {
    raise InvalidArgument("expected a nonnegative length or -1")
  }
  let s = ffi_range_text(self, max_length)
  check("TextRange.GetText")
  s
}

///|
/// Search within this range without changing either endpoint.
pub fn TextRange::find(
  self : TextRange,
  needle : String,
  backward~ : Bool = false,
  ignore_case~ : Bool = false,
) -> TextRange? raise UiaError {
  if needle.is_empty() || needle.contains("\u0000") {
    raise InvalidArgument("expected nonempty text without NUL")
  }
  let result = ffi_range_find(self, needle, backward, ignore_case)
  check("TextRange.FindText")
  if ffi_range_null(result) {
    None
  } else {
    Some(result)
  }
}

///|
pub fn TextRange::attribute(
  self : TextRange,
  id : Int32,
) -> PropValue raise UiaError {
  take_variant(ffi_range_attr(self, id), "TextRange.GetAttributeValue")
}

///|
pub fn TextRange::same(
  self : TextRange,
  other : TextRange,
) -> Bool raise UiaError {
  let value = ffi_range_compare(self, other, -1, 0)
  check("TextRange.Compare")
  value != 0
}

///|
/// The sign indicates whether the first endpoint is before, equal to or after the second.
pub fn TextRange::compare_endpoint(
  self : TextRange,
  endpoint : Endpoint,
  other : TextRange,
  target : Endpoint,
) -> Int32 raise UiaError {
  let value = ffi_range_compare(self, other, endpoint.id(), target.id())
  check("TextRange.CompareEndpoints")
  value
}

///|
/// Return the actual number of units moved, which may be smaller at a boundary.
pub fn TextRange::move_by(
  self : TextRange,
  unit : TextUnit,
  count : Int32,
) -> Int32 raise UiaError {
  let moved = ffi_range_move(self, -1, unit.id(), count)
  check("TextRange.Move")
  moved
}

///|
pub fn TextRange::move_endpoint(
  self : TextRange,
  endpoint : Endpoint,
  unit : TextUnit,
  count : Int32,
) -> Int32 raise UiaError {
  let moved = ffi_range_move(self, endpoint.id(), unit.id(), count)
  check("TextRange.MoveEndpointByUnit")
  moved
}

///|
pub fn TextRange::align_endpoint(
  self : TextRange,
  endpoint : Endpoint,
  other : TextRange,
  target : Endpoint,
) -> Unit raise UiaError {
  ffi_range_align(self, endpoint.id(), other, target.id())
  check("TextRange.MoveEndpointByRange")
}

///|
pub fn TextRange::expand_to(
  self : TextRange,
  unit : TextUnit,
) -> Unit raise UiaError {
  ffi_range_expand(self, unit.id())
  check("TextRange.ExpandToEnclosingUnit")
}

///|
pub fn TextRange::select(self : TextRange) -> Unit raise UiaError {
  ffi_range_selection(self, 0)
  check("TextRange.Select")
}

///|
pub fn TextRange::add_to_selection(self : TextRange) -> Unit raise UiaError {
  ffi_range_selection(self, 1)
  check("TextRange.AddToSelection")
}

///|
pub fn TextRange::remove_from_selection(
  self : TextRange,
) -> Unit raise UiaError {
  ffi_range_selection(self, 2)
  check("TextRange.RemoveFromSelection")
}

///|
pub fn TextRange::scroll_into_view(
  self : TextRange,
  align_top~ : Bool = true,
) -> Unit raise UiaError {
  ffi_range_scroll(self, align_top)
  check("TextRange.ScrollIntoView")
}

///|
/// Visible rectangles in screen coordinates, each (left, top, width, height).
pub fn TextRange::rectangles(
  self : TextRange,
) -> Array[(Double, Double, Double, Double)] raise UiaError {
  let flat = ffi_range_bounds(self)
  check("TextRange.GetBoundingRectangles")
  if flat.length() % 4 != 0 {
    raise InvalidArgument("malformed provider rectangles")
  }
  Array::makei(flat.length() / 4, i => {
    let j = i * 4
    (flat[j], flat[j + 1], flat[j + 2], flat[j + 3])
  })
}

///|
pub fn TextRange::enclosing_element(self : TextRange) -> Element raise UiaError {
  let e = ffi_range_container(self)
  check("TextRange.GetEnclosingElement")
  require_element(e, "TextRange.GetEnclosingElement")
}

///|
pub fn TextRange::children(self : TextRange) -> Array[Element] raise UiaError {
  let a = ffi_range_children(self)
  check("TextRange.GetChildren")
  collect(a)
}
