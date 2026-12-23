///|
extern "C" fn ffi_desktop_bounds() -> FixedArray[Int32] = "moonuia_desktop_bounds"

///|
extern "C" fn ffi_capture(
  x : Int32,
  y : Int32,
  width : Int32,
  height : Int32,
) -> Bytes = "moonuia_capture"

///|
#borrow(pixels)
extern "C" fn ffi_encode_png(pixels : Bytes, w : Int32, h : Int32) -> Bytes = "moonuia_encode_png"

///|
#borrow(path, bytes)
extern "C" fn ffi_write_png(path : String, bytes : Bytes) -> Unit = "moonuia_write_png"

///|
/// Screen coordinates relative to the virtual desktop. Left and top can be negative.
#derive(Eq, Debug)
pub(all) struct Region {
  x : Int32
  y : Int32
  width : Int32
  height : Int32
}

///|
/// Opaque, top-down BGRA pixels, four bytes per pixel, without row padding.
pub struct Screenshot {
  region : Region
  bgra : Bytes
}

///|
pub fn desktop_bounds() -> Region {
  let bounds = ffi_desktop_bounds()
  { x: bounds[0], y: bounds[1], width: bounds[2], height: bounds[3], }
}

///|
fn validate_region(r : Region, screen : Region) -> Unit raise UiaError {
  if r.width <= 0 ||
    r.height <= 0 ||
    r.width.to_int64() * r.height.to_int64() > 67108864L {
    raise InvalidArgument("expected a positive capture of at most 64 Mi pixels")
  }
  if r.x < screen.x ||
    r.y < screen.y ||
    r.x.to_int64() + r.width.to_int64() >
    screen.x.to_int64() + screen.width.to_int64() ||
    r.y.to_int64() + r.height.to_int64() >
    screen.y.to_int64() + screen.height.to_int64() {
    raise InvalidArgument("capture extends outside the virtual desktop")
  }
}

///|
/// Read visible pixels, including overlapping windows. Capture the virtual desktop if omitted.
pub fn capture(region? : Region) -> Screenshot raise UiaError {
  let screen = desktop_bounds()
  let r = region.unwrap_or(screen)
  validate_region(r, screen)
  let bgra = ffi_capture(r.x, r.y, r.width, r.height)
  check("BitBlt")
  { region: r, bgra, }
}

///|
pub fn Element::bounds(self : Element) -> Region raise UiaError {
  let r = self.rect()
  {
    x: r[0].to_int(),
    y: r[1].to_int(),
    width: r[2].to_int(),
    height: r[3].to_int(),
  }
}

///|
/// Capture the screen rectangle currently occupied by the element. No implicit scrolling.
pub fn Element::screenshot(self : Element) -> Screenshot raise UiaError {
  if self.is_offscreen() {
    raise InvalidArgument("element is offscreen")
  }
  capture(region=self.bounds())
}

///|
/// RGB in local image coordinates, or None outside the image.
pub fn Screenshot::pixel(
  self : Screenshot,
  x : Int32,
  y : Int32,
) -> (Int32, Int32, Int32)? {
  if x < 0 || y < 0 || x >= self.region.width || y >= self.region.height {
    return None
  }
  let i = (y * self.region.width + x) * 4
  Some(
    (
      self.bgra[i + 2].to_int(),
      self.bgra[i + 1].to_int(),
      self.bgra[i].to_int(),
    ),
  )
}

///|
/// Encode a PNG in memory with the system WIC codec. Requires COM initialization.
pub fn Screenshot::png(self : Screenshot) -> Bytes raise UiaError {
  let bytes = ffi_encode_png(self.bgra, self.region.width, self.region.height)
  check("WIC PNG encoder")
  bytes
}

///|
/// Write a new PNG, failing if the path exists.
pub fn Screenshot::save_png(
  self : Screenshot,
  path : String,
) -> Unit raise UiaError {
  if path.is_empty() || path.contains("\u0000") {
    raise InvalidArgument("invalid PNG path")
  }
  ffi_write_png(path, self.png())
  check("Write PNG")
}
