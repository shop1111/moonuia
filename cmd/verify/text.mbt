///|
fn verify_text(edit : @uia.Element) -> Unit raise {
  edit.set_value("Alpha 世界 beta Alpha")
  let doc = edit.document_range()
  guard doc.find("alpha", ignore_case=true) is Some(first) else {
    fail("case-insensitive search")
  }
  guard doc.find("Alpha", backward=true) is Some(last) else {
    fail("backwards search")
  }
  assert_true(first.compare_endpoint(End, last, Start) < 0)
  assert_true(doc.find("absent") is None)
  let span = first.clone()
  assert_true(span.same(first))
  span.align_endpoint(End, last, Start)
  assert_eq(span.text(), "Alpha 世界 beta ")
  assert_eq(span.move_endpoint(Start, Character, 6), 6)
  assert_eq(span.text(), "世界 beta ")
  assert_eq(first.text(), "Alpha")
  guard doc.find("世界") is Some(word) else { fail("Unicode range") }
  word.scroll_into_view()
  word.select()
  @uia.wait_until(() => {
    let selected = edit.text_selection()
    selected.length() == 1 && selected[0].text() == "世界"
  })
  assert_true(edit.visible_ranges().length() > 0)
  assert_true(word.enclosing_element().same(edit))
  ignore(word.children())
  let boxes = word.rectangles()
  guard boxes is [(x, y, w, h), ..] else { fail("missing text bounds") }
  assert_true(w > 0.0 && h > 0.0)
  let point = edit.range_from_point((x + 1.0).to_int(), (y + h / 2.0).to_int())
  point.expand_to(Character)
  assert_true(!point.text().is_empty())
  let next = first.clone()
  next.expand_to(Character)
  assert_eq(next.move_by(Character, 1), 1)
  assert_eq(next.text(), "l")
  next.expand_to(Word)
  assert_true(next.text().contains("Alpha"))
  guard word.attribute(@uia.AttrFontName) is Str(font) else {
    fail("missing font")
  }
  assert_true(doc.find_attribute(@uia.AttrFontName, Label(font)) is Some(_))
  assert_true(doc.find_attribute(@uia.AttrIsReadOnly, Flag(false)) is Some(_))
  if edit.supports(@uia.PatternText2) {
    let (caret, _) = edit.caret_range()
    assert_true(caret.compare_endpoint(Start, caret, End) == 0)
    println("PASS TextPattern2 caret")
  }
  println(
    "PASS TextRange selection, Unicode search, endpoints, point, geometry and attributes",
  )
}
