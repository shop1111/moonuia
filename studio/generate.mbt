///|
/// A semantic action, not executable source. Empty id/name means no such constraint.
#derive(ToJson, FromJson, Eq)
pub(all) struct Step {
  kind : String
  control : Int32
  id : String
  name : String
  value : String
}

///|
/// Escape even MoonBit interpolation and Unicode line breaks.
fn literal(text : String) -> String {
  let out = StringBuilder()
  out.write_char('"')
  for c in text {
    if c == '"' ||
      c == '\\' ||
      c.to_int() < 32 ||
      c.to_int() == 0x2028 ||
      c.to_int() == 0x2029 {
      out.write_string("\\u{" + c.to_int().to_string(radix=16) + "}")
    } else {
      out.write_char(c)
    }
  }
  out.write_char('"')
  out.to_string()
}

///|
pub fn Step::selector(self : Step) -> String raise @uia.UiaError {
  if self.control <= 0 || (self.id == "" && self.name == "") {
    raise InvalidArgument("expected a control type and ID or name")
  }
  let args = ["control_type=\{self.control}"]
  if self.id != "" {
    args.push("automation_id=" + literal(self.id))
  }
  if self.name != "" {
    args.push("name=" + literal(self.name))
  }
  "@uia.by(" + args.join(", ") + ")"
}

///|
/// Generate an editable executable. All provider strings are data. Fail on ambiguous matches.
pub fn generate(
  process : String,
  title : String,
  steps : Array[Step],
) -> String raise @uia.UiaError {
  if process == "" || steps.is_empty() || steps.length() > 500 {
    raise InvalidArgument("expected an executable and 1..500 steps")
  }
  let lines = [
    "fn main raise {",
    "  @uia.initialize(dpi_aware=true)",
    "  defer @uia.uninit()",
    "  let windows = @uia.windows(process=" +
    literal(process) +
    ", title=" +
    literal(title) +
    ")",
    "  guard windows is [window] else { fail(\"Expected one matching window\") }",
  ]
  for i, step in steps {
    let cond = "selector\{i+1}"
    let e = "target\{i+1}"
    lines.push("  let " + cond + " = " + step.selector())
    lines.push("  ignore(window.wait_for(" + cond + ", timeout_ms=5000))")
    if step.kind == "wait" {
      lines.push("  ignore(window.unique(" + cond + "))")
      continue
    }
    lines.push("  let " + e + " = window.unique(" + cond + ")")
    lines.push("  if " + e + ".is_password() { fail(\"Protected field\") }")
    match step.kind {
      "invoke" => lines.push("  " + e + ".invoke()")
      "focus" => lines.push("  " + e + ".set_focus()")
      "select" => lines.push("  " + e + ".select()")
      "click" => {
        lines.push("  window.activate()")
        lines.push("  " + e + ".click()")
      }
      "toggle" => lines.push("  " + e + ".toggle()")
      "on" | "off" => {
        let state = if step.kind == "on" { "On" } else { "Off" }
        lines.push(
          "  if !(" +
          e +
          ".toggle_state() is " +
          state +
          ") { " +
          e +
          ".toggle() }",
        )
        lines.push(
          "  @uia.wait_until(() => " + e + ".toggle_state() is " + state + ")",
        )
      }
      "value" =>
        lines.push("  " + e + ".set_value(" + literal(step.value) + ")")
      _ => raise InvalidArgument("unknown action")
    }
  }
  lines.push("}")
  lines.join("\n") + "\n"
}
