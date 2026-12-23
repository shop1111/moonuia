///|
priv struct Options {
  list : Bool
  output : String?
  title : String?
  pid : Int32?
  process : String?
  hwnd : Int64?
  view : @uia.View
  depth : Int32
  limit : Int32
  redact : Bool
}

///|
fn parse_options(args : Array[String]) -> Options raise @uia.UiaError {
  guard args.length() >= 2 &&
    (args[1] == "dump" || args[1] == "list" || args[1] == "capture") else {
    raise InvalidArgument("expected list, dump or capture. Run moonuia --help")
  }
  let list = args[1] == "list"
  let values : Map[String, String] = Map([])
  let mut i = 2
  while i < args.length() {
    let key = args[i]
    if values.contains(key) {
      raise InvalidArgument("duplicate \{key}")
    }
    i += 1
    if key == "--redact" {
      if args[1] == "capture" {
        raise InvalidArgument("cannot redact pixels")
      }
      values[key] = "true"
      continue
    }
    match key {
      "--title" | "--pid" | "--process" => ()
      "--hwnd" if !list => ()
      "--view" | "--depth" | "--limit" if args[1] == "dump" => ()
      "--out" if args[1] == "capture" => ()
      _ => raise InvalidArgument("unexpected option \{key}")
    }
    if i >= args.length() || args[i].is_empty() || args[i].has_prefix("--") {
      raise InvalidArgument("missing value for \{key}")
    }
    values[key] = args[i]
    i += 1
  }
  let title = values.get("--title")
  let process = values.get("--process")
  let pid = match values.get("--pid") {
    None => None
    Some(value) => Some(positive(value, "--pid"))
  }
  let hwnd = match values.get("--hwnd") {
    None => None
    Some(value) => {
      let h = @string.parse_int64(value) catch {
        _ => raise InvalidArgument("invalid --hwnd")
      }
      if h == 0L || title is Some(_) || pid is Some(_) || process is Some(_) {
        raise InvalidArgument("provide a nonzero --hwnd alone")
      }
      Some(h)
    }
  }
  if !list && hwnd is None && title is None && process is None && pid is None {
    raise InvalidArgument("a window selector is required")
  }
  let output = values.get("--out")
  if args[1] == "capture" && !output.unwrap_or("").to_lower().has_suffix(".png") {
    raise InvalidArgument("capture requires --out FILE.png")
  }
  let depth = @string.parse_int(values.get("--depth").unwrap_or("3")) catch {
    _ => raise InvalidArgument("invalid --depth")
  }
  let limit = positive(values.get("--limit").unwrap_or("500"), "--limit")
  if depth < 0 || depth > 64 || limit > 100000 {
    raise InvalidArgument("expected depth 0..64 and limit 1..100000")
  }
  let view : @uia.View = match values.get("--view").unwrap_or("control") {
    "control" => Control
    "raw" => Raw
    "content" => Content
    _ => raise InvalidArgument("view must be raw, control or content")
  }
  {
    list,
    output,
    title,
    pid,
    process,
    hwnd,
    view,
    depth,
    limit,
    redact: values.contains("--redact"),
  }
}

///|
fn positive(value : String, name : String) -> Int32 raise @uia.UiaError {
  let n = @string.parse_int(value) catch {
    _ => raise InvalidArgument("invalid \{name}")
  }
  if n <= 0 {
    raise InvalidArgument("expected positive \{name}")
  }
  n
}
