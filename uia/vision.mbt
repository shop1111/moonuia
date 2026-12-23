///|
/// Import top-down BGRA bytes with no row padding.
pub fn Screenshot::from_bgra(
  region : Region,
  pixels : Bytes,
) -> Screenshot raise UiaError {
  validate_region(region, region)
  if pixels.length() != region.width * region.height * 4 ||
    region.x.to_int64() + region.width.to_int64() > 2147483648L ||
    region.y.to_int64() + region.height.to_int64() > 2147483648L {
    raise InvalidArgument("invalid pixel length or screen coordinates")
  }
  { region, bgra: pixels, }
}

///|
/// Crop by absolute screen coordinates.
pub fn Screenshot::crop(
  self : Screenshot,
  box : Region,
) -> Screenshot raise UiaError {
  validate_region(box, self.region)
  let width = box.width * 4
  let data = FixedArray::make(width * box.height, b'\x00')
  for y in 0..<box.height {
    let start = (
        (box.y - self.region.y + y) * self.region.width + box.x - self.region.x
      ) *
      4
    data.blit_from_bytes(y * width, self.bgra, start, width)
  }
  { region: box, bgra: Bytes::from_array(data[:]), }
}

///|
fn close_rgb(
  a : Bytes,
  i : Int32,
  b : Bytes,
  j : Int32,
  tolerance : Int32,
) -> Bool {
  for k in 0..<3 {
    if (a[i + k].to_int() - b[j + k].to_int()).abs() > tolerance {
      return false
    }
  }
  true
}

///|
/// First row-major hit, in absolute coordinates. Every RGB channel must be within tolerance.
pub fn Screenshot::locate(
  self : Screenshot,
  template : Screenshot,
  tolerance~ : Int32 = 0,
) -> Region? raise UiaError {
  if tolerance < 0 || tolerance > 255 {
    raise InvalidArgument("expected tolerance in 0..255")
  }
  let w = template.region.width
  let h = template.region.height
  let stride = self.region.width
  let last = ((h - 1) * stride + w - 1) * 4
  let mid = (h / 2 * stride + w / 2) * 4
  for y in 0..<(self.region.height - h + 1) {
    for x in 0..<(stride - w + 1) {
      let start = (y * stride + x) * 4
      if !close_rgb(self.bgra, start, template.bgra, 0, tolerance) ||
        !close_rgb(
          self.bgra,
          start + last,
          template.bgra,
          w * h * 4 - 4,
          tolerance,
        ) ||
        !close_rgb(
          self.bgra,
          start + mid,
          template.bgra,
          (h / 2 * w + w / 2) * 4,
          tolerance,
        ) {
        continue
      }
      let mut ok = true
      for row in 0..<h {
        for col in 0..<w {
          if !close_rgb(
              self.bgra,
              start + (row * stride + col) * 4,
              template.bgra,
              (row * w + col) * 4,
              tolerance,
            ) {
            ok = false
            break
          }
        }
        if !ok {
          break
        }
      }
      if ok {
        return Some({
          x: self.region.x + x,
          y: self.region.y + y,
          width: w,
          height: h,
        })
      }
    }
  }
  None
}

///|
/// Return a copy with an opaque outline inside the absolute screen rectangle.
pub fn Screenshot::outline(
  self : Screenshot,
  box : Region,
  rgb~ : (Byte, Byte, Byte) = (255, 70, 40),
  thickness~ : Int32 = 2,
) -> Screenshot raise UiaError {
  validate_region(box, self.region)
  if thickness <= 0 {
    raise InvalidArgument("expected positive thickness")
  }
  let pixels = self.bgra.to_fixedarray()
  let (red, green, blue) = rgb
  for y in 0..<box.height {
    for x in 0..<box.width {
      if x.min(box.width - 1 - x).min(y).min(box.height - 1 - y) >= thickness {
        continue
      }
      let i = (
          (box.y - self.region.y + y) * self.region.width +
          box.x -
          self.region.x +
          x
        ) *
        4
      pixels[i] = blue
      pixels[i + 1] = green
      pixels[i + 2] = red
      pixels[i + 3] = 255
    }
  }
  { region: self.region, bgra: Bytes::from_array(pixels[:]), }
}
