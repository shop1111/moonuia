///|
fn verify_containers(
  win : @uia.Element,
  choices : @uia.Element,
  selected : @uia.Element,
) -> Unit raise {
  let items = choices.selected_items()
  assert_eq(items.length(), 1)
  assert_true(items[0].same(selected))
  assert_true(choices.scroll_state().view_height < 100.0)
  choices.scroll_to(vertical=100.0)
  @uia.wait_until(() => choices.scroll_state().vertical.unwrap_or(0.0) > 50.0)
  choices.scroll(vertical=PageBack)
  @uia.wait_until(() => choices.scroll_state().vertical.unwrap_or(100.0) < 100.0)
  choices.scroll_to(vertical=0.0)
  @uia.wait_until(() => choices.scroll_state().vertical == Some(0.0))
  println("PASS multi-selection, scroll percent and relative scrolling")
  let grid = win.unique(@uia.by(automation_id="orders"))
  let (rows, columns) = grid.grid_size()
  assert_eq(rows, 2)
  assert_eq(columns, 2)
  let headers = grid.column_headers()
  assert_eq(headers.length(), 2)
  assert_eq(headers[0].name(), "Product")
  let cell = grid.cell(1, 0)
  let pos = cell.cell_position()
  assert_true(
    pos.row == 1 && pos.column == 0 && pos.column_span == 1 && pos.row_span == 1,
  )
  assert_eq(cell.value(), "Notebook")
  println("PASS DataGrid dimensions, headers, coordinates and cell value")
}
