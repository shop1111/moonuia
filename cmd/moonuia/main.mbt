///|
fn run(options : Options) -> Json raise @uia.UiaError {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let target = match options.hwnd {
    Some(hwnd) => @uia.from_handle(hwnd)
    None => {
      let matches = @uia.windows(
        title?=options.title,
        process_id?=options.pid,
        process?=options.process,
      )
      if options.list {
        let out : Array[Json] = []
        for e in matches {
          let row = try {
            let name = if options.redact || e.is_password() {
              ""
            } else {
              e.name()
            }
            let process = e.process_name() catch { _ => "" }
            let row : Json = {
              "name": ToJson::to_json(name),
              "hwnd": ToJson::to_json(e.native_window_handle().to_string()),
              "processId": ToJson::to_json(e.process_id()),
              "process": ToJson::to_json(process),
              "className": ToJson::to_json(e.class_name()),
            }
            row
          } catch {
            ComError(hr~, ..) if hr.reinterpret_as_uint() == 0x80040201U =>
              continue
            err => raise err
          }
          out.push(row)
        }
        return Json::array(out)
      }
      match matches {
        [] => raise NotFound("window")
        [e] => e
        _ => raise Ambiguous(matches.length())
      }
    }
  }
  if options.output is Some(path) {
    let image = target.screenshot()
    image.save_png(path)
    return {
      "path": ToJson::to_json(path),
      "width": ToJson::to_json(image.region.width),
      "height": ToJson::to_json(image.region.height),
    }
  }
  target.snapshot(
    max_depth=options.depth,
    max_nodes=options.limit,
    view=options.view,
    redact_names=options.redact,
  )
}

///|
fn main {
  let args = @env.args()
  if args.length() == 1 || args[1] == "--help" {
    println(
      (
        #|moonuia list [--title NAME] [--process NAME.exe] [--pid PID] [--redact]
        #|moonuia dump (--hwnd DECIMAL | --title NAME | --process NAME.exe | --pid PID)
        #|             [--depth 3] [--limit 500] [--view control|raw|content] [--redact]
        #|moonuia capture (--hwnd DECIMAL | --title NAME | --process NAME.exe | --pid PID) --out NEW.png
        #|Title, process and PID filters can be combined. Dump and capture require one result.
      ),
    )
    return
  }
  let output = run(parse_options(args)) catch {
    err => {
      let reason : Json = { "error": ToJson::to_json("\{err}") }
      println(reason.stringify())
      @env.exit(
        match err {
          InvalidArgument(_) => 2
          NotFound(_) => 3
          Ambiguous(_) => 4
          _ => 1
        },
      )
    }
  }
  println(output.stringify())
}
