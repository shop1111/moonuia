///|
test "selectors can narrow a window by process and title" {
  let opts = parse_options([
    "moonuia", "dump", "--process", "app.exe", "--pid", "39", "--title", "编辑 📖",
    "--view", "content", "--depth", "0", "--redact",
  ])
  assert_true(
    opts.title == Some("编辑 📖") &&
    opts.pid == Some(39) &&
    opts.process == Some("app.exe"),
  )
  assert_true(opts.view is Content && opts.redact && opts.depth == 0)
  assert_true(
    parse_options(["m", "dump", "--hwnd", "4294967297"]).hwnd ==
    Some(4294967297L),
  )
  assert_true(parse_options(["m", "list"]).list)
}

///|
test "reject unsafe or ambiguous CLI invocations" {
  for
    args in [
      ["m"],
      ["m", "delete"],
      ["m", "dump"],
      ["m", "dump", "--pid", "0"],
      ["m", "dump", "--hwnd", "0"],
      ["m", "dump", "--hwnd", "2", "--title", "x"],
      ["m", "dump", "--title", "a", "--title", "b"],
      ["m", "list", "--hwnd", "1"],
      ["m", "dump", "--title", "--redact"],
      ["m", "dump", "--pid", "1", "--limit", "-2"],
      ["m", "dump", "--pid", "1", "--depth", "65"],
      ["m", "list", "--process"],
      ["m", "dump", "--pid", "1", "--view", "unknown"],
      ["m", "list", "--redact", "--redact"],
    ] {
    try parse_options(args) catch {
      InvalidArgument(_) => ()
      err => fail("\{err}")
    } noraise {
      _ => fail("unexpected success \{Repr(args)}")
    }
  }
}
