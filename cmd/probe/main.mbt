// moonuia feasibility probe. Usage:
//   moon run cmd/probe -- basic            root/children properties, refcount and error mapping
//   moon run cmd/probe -- tree             launch notepad, dump ControlView subtree (depth <= 3) as JSON
//   moon run cmd/probe -- pattern <hwnd>   ValuePattern / InvokePattern / WindowPattern on that window
//   moon run cmd/probe -- perf [hwnd]      FindAll vs FindAllBuildCache timing

///|
fn rect_json(r : FixedArray[Double]) -> Json {
  let a : Array[Json] = []
  for v in r {
    a.push(ToJson::to_json(v))
  }
  Json::array(a)
}

///|
fn ints_json(r : FixedArray[Int32]) -> Json {
  let a : Array[Json] = []
  for v in r {
    a.push(ToJson::to_json(v))
  }
  Json::array(a)
}

///|
fn describe(e : @uia.Element) -> String raise @uia.UiaError {
  let ct = e.control_type()
  let r = e.rect()
  let rid = ints_json(e.runtime_id()).stringify()
  "name=\{e.name().escape()} type=\{@uia.control_type_name(ct)}(\{ct}) aid=\{e.automation_id().escape()} class=\{e.class_name().escape()} rect=[\{r[0]},\{r[1]},\{r[2]},\{r[3]}] runtimeId=\{rid}"
}

///|
fn run_basic() -> Unit raise @uia.UiaError {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  println("[1] CoInitializeEx(MTA) + CoCreateInstance(CLSID_CUIAutomation): OK")

  // ---- [3] root + children properties
  let root = @uia.root()
  println(
    "[3] root: \{describe(root)} framework=\{root.framework_id().escape()} pid=\{root.process_id()}",
  )
  let kids = root.find_all(@uia.TreeScopeChildren, @uia.true_condition())
  println(
    "[3] root has \{kids.length()} children (FindAll TreeScope_Children); first 12:",
  )
  for i, k in kids {
    if i >= 12 {
      break
    }
    println("    #\{i} \{describe(k)} hwnd=\{k.native_window_handle()}")
  }
  println("[3] VARIANT path on root:")
  println("    Name        -> \{root.property(@uia.PropName)}")
  println("    ControlType -> \{root.property(@uia.PropControlType)}")
  println(
    "    BoundingRect-> \{root.property(@uia.PropBoundingRectangle)} (VT_ARRAY|VT_R8 = 8197, not converted)",
  )
  println(
    "    IsValuePatternAvailable -> \{root.property(@uia.PropIsValuePatternAvailable)}",
  )
  println(
    "[3] UTF-16 round trip: name length (UTF-16 code units) = \{root.name().length()}",
  )

  // ---- [2] refcount / finalizer
  println("[2] lifetime test")
  let fresh = kids[0]
  println(
    "    COM refcount of a child element held by MoonBit (AddRef/Release probe): \{fresh.com_refcount()}",
  )
  let before_e = @uia.stats(@uia.KindElement)
  let before_a = @uia.stats(@uia.KindArray)
  let before_c = @uia.stats(@uia.KindCondition)
  let mem0 = @uia.private_bytes()
  let rounds = 1000
  let mut reads = 0
  for _ in 0..<rounds {
    let r = @uia.root()
    let cs = r.find_all(@uia.TreeScopeChildren, @uia.true_condition())
    for c in cs {
      reads = reads + c.name().length()
    }
  }
  let mem1 = @uia.private_bytes()
  let after_e = @uia.stats(@uia.KindElement)
  let after_a = @uia.stats(@uia.KindArray)
  let after_c = @uia.stats(@uia.KindCondition)
  println(
    "    \{rounds} rounds of root()+FindAll(children)+name() (chars read \{reads})",
  )
  println("    element   before: \{before_e}")
  println("    element   after : \{after_e}")
  println("    array     before: \{before_a}")
  println("    array     after : \{after_a}")
  println("    condition before: \{before_c}")
  println("    condition after : \{after_c}")
  let live_e = after_e.created - after_e.released
  println(
    "    live elements now (created - released) = \{live_e}; expected = still-referenced elements (root + \{kids.length()} kids) = \{1 + kids.length()}",
  )
  println("    private bytes: \{mem0} -> \{mem1} (delta \{mem1 - mem0})")
  // more batches: private bytes should plateau, not grow with the number of rounds
  for batch in 0..<5 {
    for _ in 0..<300 {
      let r = @uia.root()
      let cs = r.find_all(@uia.TreeScopeChildren, @uia.true_condition())
      for c in cs {
        reads = reads + c.name().length()
      }
    }
    let st = @uia.stats(@uia.KindElement)
    println(
      "    batch \{batch} (+300 rounds): private bytes \{@uia.private_bytes()}, live elements \{st.created - st.released}",
    )
  }

  // explicit release then finalizer: must not double release
  let s0 = @uia.stats(@uia.KindElement)
  fn explicit() -> Unit raise @uia.UiaError {
    let e = @uia.root()
    e.release()
    println("    explicit release: is_released=\{e.is_released()}")
    // use after release -> E_POINTER, mapped to a MoonBit error instead of a crash
    let msg = try {
      ignore(e.name())
      "no error?!"
    } catch {
      err => "\{err}"
    }
    println("    name() after release -> \{msg}")
  }
  explicit()
  let s1 = @uia.stats(@uia.KindElement)
  println(
    "    explicit release + drop: created +\{s1.created - s0.created}, released +\{s1.released - s0.released}, null_finalized +\{s1.null_finalized - s0.null_finalized} (expect 1/1/1)",
  )

  // ---- [6] HRESULT mapping
  println("[6] HRESULT -> MoonBit error mapping")
  let r1 = try {
    ignore(@uia.int_condition(@uia.PropName, 5))
    "no error"
  } catch {
    err => "\{err}"
  }
  println("    CreatePropertyCondition(Name, VT_I4) -> \{r1}")
  let r2 = try {
    root.set_value("x")
    "no error"
  } catch {
    err => "\{err}"
  }
  println("    root.set_value() -> \{r2}")
  let r3 = try {
    ignore(@uia.from_handle(0x7fff0000L))
    "no error"
  } catch {
    err => "\{err}"
  }
  println("    ElementFromHandle(bogus hwnd) -> \{r3}")
  println(
    "    message for 0x80040201 -> \{@uia.hr_message(0x80040201U.reinterpret_as_int())}",
  )
  println(
    "    message for 0x80070005 -> \{@uia.hr_message(0x80070005U.reinterpret_as_int())}",
  )
}

///|
fn node_json(
  w : @uia.Walker,
  e : @uia.Element,
  depth : Int32,
  max_depth : Int32,
  count : Ref[Int32],
) -> Json raise @uia.UiaError {
  count.val = count.val + 1
  let ct = e.control_type()
  let children : Array[Json] = []
  if depth < max_depth {
    let mut child = w.first_child(e)
    while child is Some(c) {
      children.push(node_json(w, c, depth + 1, max_depth, count))
      child = w.next_sibling(c)
    }
  }
  {
    "name": ToJson::to_json(e.name()),
    "controlType": ToJson::to_json(@uia.control_type_name(ct)),
    "automationId": ToJson::to_json(e.automation_id()),
    "className": ToJson::to_json(e.class_name()),
    "rect": rect_json(e.rect()),
    "runtimeId": ints_json(e.runtime_id()),
    "children": Json::array(children),
  }
}

///|
fn notepad_windows() -> Array[Int64] raise @uia.UiaError {
  let root = @uia.root()
  let cond = @uia.str_condition(@uia.PropClassName, "Notepad")
  let out = []
  for e in root.find_all(@uia.TreeScopeChildren, cond) {
    out.push(e.native_window_handle())
  }
  out
}

///|
fn run_tree(dump_hwnd : Int64) -> Unit raise @uia.UiaError {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  if dump_hwnd != 0L {
    dump(@uia.from_handle(dump_hwnd))
    return
  }
  let existing = notepad_windows()
  println("[4] existing Notepad top-level windows: \{Repr(existing)}")
  let pid = @uia.spawn("notepad.exe")
  println("[4] CreateProcessW(notepad.exe) -> launcher pid \{pid}")
  let root = @uia.root()
  // FindFirst with ProcessId == launcher pid AND ClassName == Notepad
  let t0 = @uia.now_ms()
  let mut win : @uia.Element? = None
  let mut by_pid = false
  for i in 0..<100 {
    let cond = @uia.and_condition(
      @uia.int_condition(@uia.PropProcessId, pid),
      @uia.str_condition(@uia.PropClassName, "Notepad"),
    )
    if root.find_first(@uia.TreeScopeChildren, cond) is Some(w) {
      win = Some(w)
      by_pid = true
      break
    }
    // fall back to: a Notepad-class top-level window that did not exist before
    let cls = @uia.str_condition(@uia.PropClassName, "Notepad")
    for w in root.find_all(@uia.TreeScopeChildren, cls) {
      if !existing.contains(w.native_window_handle()) {
        win = Some(w)
      }
    }
    if win is Some(_) {
      println(
        "[4] after \{i} polls: no window matched ProcessId=\{pid}; found a new Notepad-class window instead",
      )
      break
    }
    @uia.sleep_ms(100)
  }
  let w = match win {
    Some(w) => w
    None => raise @uia.NotFound("new Notepad window")
  }
  println(
    "[4] found window in \{@uia.now_ms() - t0} ms, matched by pid: \{by_pid}",
  )
  dump(w)
}

///|
fn dump(w : @uia.Element) -> Unit raise @uia.UiaError {
  println(
    "[4] window: \{describe(w)} hwnd=\{w.native_window_handle()} real pid=\{w.process_id()}",
  )
  let walker = @uia.control_view_walker()
  let count = Ref(0)
  let t1 = @uia.now_ms()
  let tree = node_json(walker, w, 0, 3, count)
  println(
    "[4] ControlView subtree depth<=3: \{count.val} nodes in \{@uia.now_ms() - t1} ms",
  )
  println("HWND=\{w.native_window_handle()}")
  println("JSON-BEGIN")
  println(tree.stringify(indent=2))
  println("JSON-END")
}

///|
fn find_by(
  scope_root : @uia.Element,
  control_type : Int32,
) -> Array[@uia.Element] raise @uia.UiaError {
  scope_root.find_all(
    @uia.TreeScopeDescendants,
    @uia.int_condition(@uia.PropControlType, control_type),
  )
}

///|
fn run_pattern(hwnd : Int64) -> Unit raise @uia.UiaError {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let w = @uia.from_handle(hwnd)
  println("[5] window: \{describe(w)}")
  // the editing surface: a Document (RichEditD2DPT) or Edit control supporting ValuePattern
  let mut target : @uia.Element? = None
  for ct in [50030, 50004] {
    for e in find_by(w, ct) {
      if target is None &&
        e.property(@uia.PropIsValuePatternAvailable) is Int(1) {
        target = Some(e)
      }
    }
  }
  let doc = match target {
    Some(d) => d
    None => raise @uia.NotFound("element with ValuePattern")
  }
  println("[5] ValuePattern target: \{describe(doc)}")
  println("[5] value before: \{doc.value().escape()}")
  let text = "MoonBit UIA 探针：中文、emoji 🙂、补充平面 𝄞"
  doc.set_value(text)
  let back = doc.value()
  println(
    "[5] SetValue(\{text.escape()}) then get_CurrentValue -> \{back.escape()}",
  )
  println(
    "[5] round-trip equal: \{back == text} (UTF-16 units: sent \{text.length()}, read \{back.length()})",
  )
  doc.set_value("")
  println("[5] cleared, value now: \{doc.value().escape()}")

  // InvokePattern: list buttons, invoke a harmless one if present
  let buttons = find_by(w, 50000)
  println("[5] buttons in window (\{buttons.length()}):")
  for b in buttons {
    println("    \{b.name().escape()} aid=\{b.automation_id().escape()}")
  }
  let error_demo = try {
    doc.invoke()
    "no error"
  } catch {
    err => "\{err}"
  }
  println("[5] invoke() on the document -> \{error_demo}")
  println("[5] stats element: \{@uia.stats(@uia.KindElement)}")
  println("[5] stats pattern: \{@uia.stats(@uia.KindPattern)}")
}

///|
fn run_invoke(hwnd : Int64, button_name : String) -> Unit raise @uia.UiaError {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let w = @uia.from_handle(hwnd)
  let cond = @uia.and_condition(
    @uia.int_condition(@uia.PropControlType, 50000),
    @uia.str_condition(@uia.PropName, button_name),
  )
  let b = match w.find_first(@uia.TreeScopeDescendants, cond) {
    Some(b) => b
    None => raise @uia.NotFound("button \{button_name}")
  }
  println("[5] invoking: \{describe(b)}")
  let tabs_before = find_by(w, 50019).length()
  let t0 = @uia.now_ms()
  b.invoke()
  println("[5] InvokePattern.Invoke OK in \{@uia.now_ms() - t0} ms")
  @uia.sleep_ms(800)
  let tabs = find_by(w, 50019)
  println("[5] TabItem count: \{tabs_before} -> \{tabs.length()}")
  for t in tabs {
    println("    tab: \{t.name().escape()}")
  }
}

///|
fn run_close(hwnd : Int64) -> Unit raise @uia.UiaError {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let w = @uia.from_handle(hwnd)
  w.close_window()
  println("[5] WindowPattern.Close OK")
  @uia.sleep_ms(1000)
  let msg = try {
    ignore(w.name())
    "still alive"
  } catch {
    err => "\{err}"
  }
  println("[6] name() on closed window -> \{msg}")
}

///|
fn run_perf(scope_hwnd : Int64) -> Unit raise @uia.UiaError {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let base = if scope_hwnd == 0L {
    @uia.root()
  } else {
    @uia.from_handle(scope_hwnd)
  }
  println(
    "[6] perf scope: \{base.name().escape()} (\{@uia.control_type_name(base.control_type())})",
  )
  let cond = @uia.true_condition()
  let req = @uia.cache_request([
    @uia.PropName,
    @uia.PropControlType,
    @uia.PropClassName,
  ])
  for round in 0..<3 {
    let t0 = @uia.now_ms()
    let all = base.find_all(@uia.TreeScopeSubtree, cond)
    let t1 = @uia.now_ms()
    let mut chars = 0
    for e in all {
      // tolerate elements that vanish mid-walk
      chars = chars +
        (try
          e.name().length() + e.class_name().length() + e.control_type() % 2
        catch {
          _ => 0
        })
    }
    let t2 = @uia.now_ms()
    let cached = base.find_all_cached(@uia.TreeScopeSubtree, cond, req)
    let t3 = @uia.now_ms()
    let mut chars2 = 0
    for e in cached {
      chars2 = chars2 +
        e.cached_name().length() +
        e.cached_class_name().length() +
        e.cached_control_type() % 2
    }
    let t4 = @uia.now_ms()
    println(
      "    round \{round}: FindAll \{all.length()} elems \{t1 - t0} ms + 3 current props each \{t2 - t1} ms = \{t2 - t0} ms | FindAllBuildCache \{cached.length()} elems \{t3 - t2} ms + 3 cached props \{t4 - t3} ms = \{t4 - t2} ms (chars \{chars}/\{chars2})",
    )
  }
}

///|
fn run_count() -> Unit raise @uia.UiaError {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let root = @uia.root()
  let cond = @uia.true_condition()
  let whole = root.find_all(@uia.TreeScopeSubtree, cond).length()
  let mut sum = 1
  for i, w in root.find_all(@uia.TreeScopeChildren, cond) {
    let n = w.find_all(@uia.TreeScopeSubtree, cond).length()
    println("    top-level #\{i}: \{n} elements")
    sum = sum + n
  }
  println(
    "[6] root FindAll(Subtree) = \{whole}; 1 + sum over top-level windows = \{sum}",
  )
}

///|
fn main {
  let args = @env.args()
  let mode = if args.length() > 1 { args[1] } else { "basic" }
  let arg2 = if args.length() > 2 { args[2] } else { "0" }
  let hwnd = @string.parse_int64(arg2) catch { _ => 0L }
  let result = try {
    match mode {
      "basic" => run_basic()
      "tree" => run_tree(hwnd)
      "pattern" => run_pattern(hwnd)
      "invoke" => run_invoke(hwnd, if args.length() > 3 { args[3] } else { "" })
      "close" => run_close(hwnd)
      "perf" => run_perf(hwnd)
      "count" => run_count()
      _ => println("unknown mode \{mode}")
    }
    "OK"
  } catch {
    err => "FAILED: \{err}"
  }
  println("probe \{mode}: \{result}")
}
