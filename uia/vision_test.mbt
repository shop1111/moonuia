///|
test "last possible hit, negative origin, crop and immutable outline" {
  let r : @uia.Region = { x: -7, y: 2, width: 5, height: 4, }
  let blank = @uia.Screenshot::from_bgra(r, Bytes::make(80, 0))
  let box : @uia.Region = { x: -5, y: 3, width: 3, height: 3, }
  let marked = blank.outline(box, thickness=1)
  assert_eq(blank.pixel(2, 1), Some((0, 0, 0)))
  assert_eq(marked.pixel(2, 1), Some((255, 70, 40)))
  assert_eq(marked.pixel(3, 2), Some((0, 0, 0)))
  let needle = marked.crop(box)
  assert_true(marked.locate(needle) == Some(box))
  assert_true(needle.locate(marked) is None)
  assert_true(blank.locate(needle) is None)
  let variant = blank.outline(box, thickness=1, rgb=(254, 71, 39))
  assert_true(variant.locate(needle) is None)
  assert_true(variant.locate(needle, tolerance=1) == Some(box))
  assert_true(
    variant.outline({ x: -4, y: 4, width: 1, height: 1, }).locate(needle)
    is None,
  )
}

///|
test "invalid pixel buffers and bounds" {
  let r : @uia.Region = { x: 0, y: 0, width: 2, height: 2, }
  let img = @uia.Screenshot::from_bgra(r, Bytes::make(16, 0))
  try @uia.Screenshot::from_bgra(r, b"") catch {
    InvalidArgument(_) => ()
    e => raise e
  } noraise {
    _ => fail("bad length")
  }
  try img.locate(img, tolerance=256) catch {
    InvalidArgument(_) => ()
    e => raise e
  } noraise {
    _ => fail("bad tolerance")
  }
  try img.crop({ ..r, x: 1, }) catch {
    InvalidArgument(_) => ()
    e => raise e
  } noraise {
    _ => fail("bad crop")
  }
}
