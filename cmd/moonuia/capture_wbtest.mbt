///|
test "capture requires an explicit selector and PNG file and rejects false redaction" {
  for
    args in [
      ["m", "capture", "--hwnd", "1"],
      ["m", "capture", "--out", "test.png"],
      ["m", "capture", "--pid", "2", "--out", "x.jpg"],
      ["m", "capture", "--title", "Editor", "--out", "test.png", "--redact"],
      ["m", "capture", "--pid", "2", "--depth", "3", "--out", "test.png"],
    ] {
    try parse_options(args) catch {
      InvalidArgument(_) => ()
      err => fail("\{err}")
    } noraise {
      _ => fail("expected usage error")
    }
  }
  let opts = parse_options([
    "m", "capture", "--hwnd", "1", "--out", "测试.PNG",
  ])
  assert_true(opts.output == Some("测试.PNG"))
}
