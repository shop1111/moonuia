///|
/// Wait cooperatively on the subscribing thread. Cancellation leaves ownership with the caller.
pub async fn next(
  source : @uia.Subscription,
  timeout_ms? : Int32,
  interval_ms~ : Int32 = 10,
) -> @uia.Event? {
  if interval_ms < 1 || timeout_ms.unwrap_or(0) < 0 {
    raise @uia.InvalidArgument("invalid polling interval or timeout")
  }
  let start = @uia.now_ms()
  for ;; {
    let event = source.next()
    if event is Some(_) {
      return event
    }
    if timeout_ms is Some(limit) {
      let remaining = limit - (@uia.now_ms() - start).to_int()
      if remaining <= 0 {
        return None
      }
      @async.sleep(interval_ms.min(remaining))
    } else {
      @async.sleep(interval_ms)
    }
  }
}

///|
/// Own and close the source on return, error or cancellation. Return false to stop.
pub async fn consume(
  source : @uia.Subscription,
  visit : async (@uia.Event) -> Bool,
  interval_ms~ : Int32 = 10,
) -> Unit {
  defer (source.close() catch { _ => () })
  while next(source, interval_ms~) is Some(event) {
    if !visit(event) {
      break
    }
    @async.pause()
  }
}
