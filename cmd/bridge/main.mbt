///|
#derive(FromJson)
priv struct Request {
  process : String
  title : String
  steps : Array[@studio.Step]
}

///|
async fn emit(row : Json) -> Unit {
  @stdio.stdout.write(row.stringify() + "\n")
}

///|
async fn record(win : @uia.Element, values : Bool) -> Unit {
  let sources : Array[@uia.Subscription] = []
  defer (for source in sources {
    source.close() catch {
      _ => ()
    }
  })
  sources.push(win.on_event(@uia.EventInvoked, capacity=256))
  sources.push(win.on_event(@uia.EventSelected, capacity=256))
  let props = [@uia.PropToggleState]
  if values {
    props.push(@uia.PropValueValue)
  }
  sources.push(win.on_properties(props, capacity=256))
  let process = win.process_name()
  let title = win.name()
  emit({
    "ready": true,
    "process": ToJson::to_json(process),
    "title": ToJson::to_json(title),
  })
  @async.with_task_group(group => {
    let mut stopping = false
    group.spawn_bg(() => {
      ignore(@stdio.stdin.read_all())
      stopping = true
    })
    let mut last = 0L
    let mut skipped = 0
    let steps = []
    for ;; {
      @async.sleep(60)
      let final_batch = stopping
      let events = []
      for source in sources {
        for _ in 0..<256 {
          guard source.next() is Some(ev) else { break }
          events.push(ev)
        }
      }
      events.sort_by((a, b) => a.sequence.compare(b.sequence))
      for event in events {
        let step = @studio.resolve(win, event, values~) catch { _ => None }
        if step is Some(action) && event.sequence > last {
          @studio.append(steps, action)
          last = event.sequence
        } else {
          skipped += 1
        }
      }
      let dropped = sources.fold(init=0L, (total, s) => total + s.dropped())
      if !events.is_empty() || final_batch {
        emit({
          "steps": ToJson::to_json(steps),
          "skipped": ToJson::to_json(skipped),
          "dropped": ToJson::to_json(dropped),
          "done": ToJson::to_json(final_batch),
        })
      }
      if final_batch {
        break
      }
    }
  })
}

///|
async fn run() -> Unit {
  match @env.args() {
    [_, "pick"] => {
      @uia.initialize(dpi_aware=true)
      defer @uia.uninit()
      let (x, y) = @uia.cursor_position()
      let walker = @uia.control_view_walker()
      let mut item = Some(@uia.from_point(x, y))
      let ids = []
      while item is Some(e) && ids.length() < 32 {
        ids.push(e.runtime_id())
        item = walker.parent(e)
      }
      emit({ "ids": ToJson::to_json(ids) })
    }
    [_, "generate"] => {
      // Windows PowerShell may write a UTF-8 preamble on redirected stdin.
      let input = @stdio.stdin.read_all().text()
      let req : Request = @json.from_json(
        @json.parse(input.trim_start(chars="\u{feff}")),
      )
      let code = @studio.generate(req.process, req.title, req.steps)
      emit({ "source": ToJson::to_json(code) })
    }
    [_, "record", hwnd, pid, flag] => {
      @uia.initialize(dpi_aware=true)
      defer @uia.uninit()
      let win = @uia.from_handle(@string.parse_int64(hwnd))
      if win.process_id() != @string.parse_int(pid) ||
        (flag != "values" && flag != "private") {
        fail("Invalid target or mode")
      }
      record(win, flag == "values")
    }
    _ => fail("Expected pick, generate or record HWND PID private|values")
  }
}

///|
async fn main {
  run() catch {
    err => {
      emit({ "error": ToJson::to_json("\{err}") })
      @env.exit(1)
    }
  }
}
