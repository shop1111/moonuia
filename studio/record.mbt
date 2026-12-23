///|
/// Resolve in the selected window only. Require stable identity before emitting actions.
pub fn resolve(
  window : @uia.Element,
  event : @uia.Event,
  values~ : Bool = false,
) -> Step? raise @uia.UiaError {
  if event.process_id != window.process_id() ||
    event.runtime_id.length() == 0 ||
    event.control_type <= 0 {
    return None
  }
  let (kind, value) = match event.kind {
    Automation(@uia.EventInvoked) if event.control_type != @uia.ControlCheckBox =>
      ("invoke", "")
    Automation(@uia.EventSelected) => ("select", "")
    PropertyChanged(@uia.PropToggleState, Int(0L)) => ("off", "")
    PropertyChanged(@uia.PropToggleState, Int(1L)) => ("on", "")
    PropertyChanged(@uia.PropValueValue, Str(text)) if values &&
      event.control_type == @uia.ControlEdit &&
      text.length() <= 8192 => ("value", text)
    _ => return None
  }
  let id = event.automation_id
  let control = event.control_type
  let items = window.find_all(
    @uia.TreeScopeDescendants,
    @uia.by(
      control_type=control,
      automation_id?=if id == "" { None } else { Some(id) },
    ),
  )
  for item in items {
    if item.runtime_id() != event.runtime_id {
      continue
    }
    if item.is_password() {
      return None
    }
    let name = if id == "" || items.length() != 1 {
      if control == @uia.ControlEdit {
        return None
      }
      let name = item.name()
      if name == "" {
        return None
      }
      let unique = window.unique(
        @uia.by(
          control_type=control,
          name~,
          automation_id?=if id == "" { None } else { Some(id) },
        ),
      )
      if !item.same(unique) {
        return None
      }
      name
    } else {
      ""
    }
    return Some({ kind, control, id, name, value, })
  }
  None
}

///|
/// Coalesce adjacent edits only. Preserve repeated invokes and intervening actions.
pub fn append(steps : Array[Step], step : Step) -> Unit raise @uia.UiaError {
  let i = steps.length() - 1
  if i >= 0 && step.kind == "value" {
    let prior = steps[i]
    if prior.kind == step.kind &&
      prior.id == step.id &&
      prior.name == step.name &&
      prior.control == step.control {
      steps[i] = step
      return
    }
  }
  if steps.length() >= 500 {
    raise InvalidArgument("500 step limit")
  }
  steps.push(step)
}
