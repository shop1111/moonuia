///|
test "coalesce adjacent edits and preserve order across invocations" {
  let steps = []
  let edit : @studio.Step = {
    kind: "value",
    control: 50004,
    id: "text",
    name: "",
    value: "a",
  }
  let button : @studio.Step = {
    kind: "invoke",
    control: 50000,
    id: "send",
    name: "",
    value: "",
  }
  for step in [edit, { ..edit, value: "ab", }, button, button, edit] {
    @studio.append(steps, step)
  }
  assert_eq(steps.length(), 4)
  assert_eq(steps[0].value, "ab")
  let source = @studio.generate("editor.exe", "Title", steps)
  assert_true(source.contains("target3.invoke()"))
  assert_true(source.contains("target4.set_value(\"a\")"))
  assert_true(source.contains("window.unique("))
}

///|
test "untrusted names and values are escaped, actions are not source code" {
  let text = "\"\n\\{some()} 中文"
  let step : @studio.Step = {
    kind: "value",
    control: 50004,
    id: text,
    name: "",
    value: text,
  }
  let source = @studio.generate("x.exe", text, [step])
  assert_false(source.contains(text))
  assert_true(source.contains("\\u{22}\\u{a}\\u{5c}{some()} 中文"))
  for
    bad in [
      { ..step, kind: "execute()", },
      { ..step, id: "", },
      { ..step, control: 0, },
    ] {
    try @studio.generate("x.exe", "title", [bad]) catch {
      InvalidArgument(_) => ()
      e => raise e
    } noraise {
      _ => fail("invalid action")
    }
  }
}

///|
test "step bound and generation of all manual actions" {
  let step : @studio.Step = {
    kind: "wait",
    control: 50000,
    id: "",
    name: "Save",
    value: "",
  }
  let steps = Array::make(500, step)
  try @studio.append(steps, step) catch {
    InvalidArgument(_) => ()
    e => raise e
  } noraise {
    _ => fail("limit")
  }
  for
    kind in [
      "wait", "focus", "toggle", "off", "on", "select", "invoke", "click", "value",
    ] {
    let code = @studio.generate("p", "t", [{ ..step, kind, }])
    assert_true(code.contains("timeout_ms=5000"))
  }
}
