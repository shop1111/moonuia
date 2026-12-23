///|
/// With no arguments, recognize a small screen area. With a 640x100 BGRA file, check the OCR fixture.
async fn main {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let args = @env.args()
  let image = if args.length() == 2 {
    @uia.Screenshot::from_bgra(
      { x: -40, y: 70, width: 640, height: 100, },
      @fs.read_file(args[1]).binary(),
    )
  } else {
    @uia.capture(region={ x: 0, y: 0, width: 640, height: 100, })
  }
  let result = @engine.recognize(image, language="en-US")
  if args.length() == 2 {
    assert_true(result.text.contains("MOONBIT"))
    assert_true(
      result.words.any(w => {
        w.text == "MOONBIT" &&
        w.bounds.x < 0 &&
        w.bounds.y >= 70 &&
        w.bounds.width > 100
      }),
    )
  }
  println(result.text)
}
