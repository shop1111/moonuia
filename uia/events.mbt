///|
#borrow(e, props, cache)
extern "C" fn ffi_subscribe(
  e : Element,
  kind : Int32,
  id : Int32,
  scope : Int32,
  props : FixedArray[Int32],
  capacity : Int32,
  filter_pid : Int32,
  cache : CacheRequest,
) -> Subscription = "moonuia_subscribe"

///|
#borrow(s)
extern "C" fn ffi_unsubscribe(s : Subscription) -> Unit = "moonuia_unsubscribe"

///|
#borrow(s)
extern "C" fn ffi_dropped(s : Subscription) -> Int64 = "moonuia_dropped"

///|
#borrow(s, fields, order)
extern "C" fn ffi_next_event(
  s : Subscription,
  timeout : Int32,
  fields : FixedArray[Int32],
  order : FixedArray[Int64],
) -> String = "moonuia_next_event"

///|
#borrow(s)
extern "C" fn ffi_event_id(s : Subscription) -> FixedArray[Int32] = "moonuia_event_id"

///|
/// An MTA subscription with one consumer on its creating thread.
/// Keep the handle alive and call close() on its creating thread for deterministic removal.
type Subscription

///|
pub const KindSubscription : Int32 = 9

///|
pub const EventInvoked : Int32 = 20009

///|
pub const EventSelected : Int32 = 20012

///|
pub const EventTextSelectionChanged : Int32 = 20014

///|
pub const EventTextChanged : Int32 = 20015

///|
pub const EventWindowOpened : Int32 = 20016

///|
pub const EventWindowClosed : Int32 = 20017

///|
pub const PropValueValue : Int32 = 30045

///|
pub const PropToggleState : Int32 = 30086

///|
pub(all) enum EventKind {
  Automation(Int32)
  PropertyChanged(Int32, PropValue)
  StructureChanged(Int32)
  FocusChanged
}

///|
/// Cached metadata survives provider teardown. Missing provider data is empty or zero.
/// For a structure removal runtime_id can refer to the removed child.
pub struct Event {
  kind : EventKind
  process_id : Int32
  automation_id : String
  control_type : Int32
  runtime_id : FixedArray[Int32]
  callback_thread : Int32
  sequence : Int64
}

///|
fn subscribe(
  e : Element,
  kind : Int32,
  id : Int32,
  scope : Int32,
  props : Array[Int32],
  capacity : Int32,
  pid : Int32,
) -> Subscription raise UiaError {
  if capacity < 1 || capacity > 4096 || scope < 1 || scope > 7 || pid < 0 {
    raise InvalidArgument("invalid event scope, PID or capacity (1..4096)")
  }
  let cache = cache_request([
    PropProcessId,
    PropControlType,
    PropAutomationId,
    PropRuntimeId,
  ])
  let s = ffi_subscribe(
    e,
    kind,
    id,
    scope,
    FixedArray::makei(props.length(), i => props[i]),
    capacity,
    pid,
    cache,
  )
  check("AddEventHandler")
  s
}

///|
/// Listen for an automation event under this root, including the root itself by default.
pub fn Element::on_event(
  self : Element,
  id : Int32,
  scope~ : Int32 = TreeScopeSubtree,
  capacity~ : Int32 = 64,
) -> Subscription raise UiaError {
  if id <= 0 || id == 20002 || id == 20004 || id == 20005 {
    raise InvalidArgument(
      "use a dedicated listener for property, structure or focus changes",
    )
  }
  subscribe(self, 0, id, scope, [], capacity, 0)
}

///|
/// Scalar new values are copied on the callback thread. Unsupported VARIANTs yield Empty.
pub fn Element::on_properties(
  self : Element,
  properties : Array[Int32],
  scope~ : Int32 = TreeScopeSubtree,
  capacity~ : Int32 = 64,
) -> Subscription raise UiaError {
  if properties.is_empty() ||
    properties.length() > 256 ||
    properties.any(id => id <= 0) {
    raise InvalidArgument("expected 1..256 property IDs")
  }
  subscribe(self, 1, 0, scope, properties, capacity, 0)
}

///|
pub fn Element::on_structure(
  self : Element,
  scope~ : Int32 = TreeScopeSubtree,
  capacity~ : Int32 = 64,
) -> Subscription raise UiaError {
  subscribe(self, 2, 0, scope, [], capacity, 0)
}

///|
/// UIA registers focus handlers globally. Supply process_id to discard other applications.
pub fn on_focus(
  process_id? : Int32,
  capacity~ : Int32 = 64,
) -> Subscription raise UiaError {
  if process_id is Some(pid) && pid <= 0 {
    raise InvalidArgument("expected positive PID")
  }
  subscribe(
    root(),
    3,
    0,
    TreeScopeElement,
    [],
    capacity,
    process_id.unwrap_or(0),
  )
}

///|
/// Poll by default. Wait up to timeout_ms when positive. None denotes timeout.
pub fn Subscription::next(
  self : Subscription,
  timeout_ms~ : Int32 = 0,
) -> Event? raise UiaError {
  if timeout_ms < 0 {
    raise InvalidArgument("negative event timeout")
  }
  let fields = FixedArray::make(6, 0)
  let order = FixedArray::make(1, 0L)
  let automation_id = ffi_next_event(self, timeout_ms, fields, order)
  check("WaitForSingleObject")
  if fields[0] == 0 {
    return None
  }
  let value = take_variant(fields[4], "event value")
  let kind : EventKind = match fields[0] {
    20002 => StructureChanged(fields[1])
    20004 => PropertyChanged(fields[1], value)
    20005 => FocusChanged
    id => Automation(id)
  }
  let runtime_id = ffi_event_id(self)
  check("event runtime id")
  Some({
    kind,
    automation_id,
    runtime_id,
    process_id: fields[2],
    control_type: fields[3],
    callback_thread: fields[5],
    sequence: order[0],
  })
}

///|
/// Number of oldest records evicted to make room for newer events.
pub fn Subscription::dropped(self : Subscription) -> Int64 raise UiaError {
  let count = ffi_dropped(self)
  check("Subscription.dropped")
  count
}

///|
/// Idempotent. A closed handle cannot deliver further events.
pub fn Subscription::close(self : Subscription) -> Unit raise UiaError {
  ffi_unsubscribe(self)
  check("RemoveEventHandler")
}
