///|
test "reject empty, impossible and overflowing rectangles before allocating" {
  for
    r in [
      @uia.Region::{ x: 0, y: 0, width: 0, height: 4, },
      { x: 0, y: 0, width: 4, height: -1, },
      { x: 0, y: 0, width: 100000, height: 100000, },
      { x: 2147483647, y: 0, width: 12, height: 12, },
    ] {
    try @uia.capture(region=r) catch {
      InvalidArgument(_) => ()
      err => fail("\{err}")
    } noraise {
      _ => fail("invalid region accepted")
    }
  }
}
