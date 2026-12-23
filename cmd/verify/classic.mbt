///|
/// Use a second process and standard Win32 controls via Windows Forms.
fn verify_classic(run_id : Int32) -> Unit raise {
  println("Starting classic fixture")
  let title = "moonuia classic \{run_id}"
  let system = @env.get_env_var("SystemRoot").unwrap_or("C:\\Windows")
  let exe = "\{system}\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"
  let command = "\"\{exe}\" -NoProfile -WindowStyle Hidden -File fixtures\\classic.ps1 -RunId \{run_id}"
  let win = @uia.launch_and_wait(
    command,
    title~,
    process="powershell.exe",
    timeout_ms=20000,
  )
  assert_eq(win.name(), title)
  let edit = win.wait_for(@uia.by(control_type=@uia.ControlEdit))
  assert_eq(edit.value(), "original")
  edit.set_value("中文 📝")
  assert_eq(edit.value(), "中文 📝")
  if edit.supports(@uia.PatternText) {
    let range = edit.document_range()
    assert_true(range.find("中文") is Some(_))
    println("PASS Win32 TextPattern")
  }
  win.unique(@uia.by(control_type=@uia.ControlButton, name="Update")).invoke()
  @uia.wait_until(() => edit.value() == "updated")
  win.close_and_wait()
  println("PASS delegated launch, Win32 Edit, Button and window cleanup")
}
