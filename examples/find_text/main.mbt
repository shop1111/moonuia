///|
/// Read-only text search. Report geometry without printing document contents.
fn main raise {
  guard @env.args() is [_, handle, needle] else {
    println("moon run examples/find_text -- DECIMAL_HWND QUERY")
    return
  }
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let window = @uia.from_handle(@string.parse_int64(handle))
  let condition = @uia.bool_condition(@uia.PropIsTextPatternAvailable, true)
  let mut skipped = 0
  let mut searched = 0
  for e in window.find_all(@uia.TreeScopeSubtree, condition) {
    if e.is_password() {
      continue
    }
    let found = e.document_range().find(needle, ignore_case=true) catch {
        err if err.is_unsupported() => {
          skipped += 1
          println("Skipped \{@uia.control_type_name(e.control_type())}: \{err}")
          continue
        }
        err => raise err
      }
    searched += 1
    if found is Some(hit) {
      let rects = hit.rectangles()
      println(
        "Match in \{@uia.control_type_name(e.control_type())}, rectangles \{Repr(rects)}",
      )
      if e.supports(@uia.PatternText2) {
        let (caret, active) = e.caret_range()
        let direction = caret.compare_endpoint(Start, hit, Start)
        println("Caret active \{active}, comparison \{direction}")
      }
      return
    }
  }
  println(
    "No match in \{searched} searchable controls, skipped \{skipped} unsupported controls",
  )
}
