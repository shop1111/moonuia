///|
fn cycle(win : @uia.Element) -> Unit raise {
  let nodes = win.find_all(@uia.TreeScopeChildren, @uia.true_condition())
  assert_true(!nodes.is_empty())
  ignore(win.snapshot(max_nodes=25, max_depth=4, redact_names=true))
  let sub = win.on_event(@uia.EventInvoked)
  defer (sub.close() catch { _ => () })
  assert_true(sub.dropped() == 0L)
}

///|
async fn main {
  @uia.initialize(dpi_aware=true)
  defer @uia.uninit()
  let args = @env.args()
  let win = @uia.from_handle(@string.parse_int64(args[1]))
  assert_eq(win.process_id(), @string.parse_int(args[2]))
  let count = @string.parse_int(args[3])
  let mode = args[4]
  match mode {
    "web" => {
      let button = win.wait_for(
        @uia.by(name="Moonuia Test", control_type=@uia.ControlButton),
        timeout_ms=15000,
      )
      let source = win.on_event(@uia.EventInvoked)
      defer (source.close() catch { _ => () })
      button.invoke()
      ignore(win.wait_for(@uia.by(name="Moonuia Done"), timeout_ms=5000))
      if source.next(timeout_ms=2500) is Some(ev) {
        let step = @studio.resolve(win, ev)
        assert_true(step is Some({ kind: "invoke", .. }))
        println("PASS browser button resolved to recorder step")
      } else {
        println("Provider did not emit Invoked, use manual steps")
      }
    }
    "scale" => {
      let editor = win.unique(@uia.by(automation_id="editor"))
      let b = editor.bounds()
      let expected = args[5]
        .split(",")
        .map(s => @string.parse_int(s) catch { _ => 0 })
        .to_array()
      for i, v in [b.x, b.y, b.width, b.height] {
        assert_true((v - expected[i]).abs() <= 2)
      }
      let hit = @uia.from_point(b.x + b.width / 2, b.y + b.height / 2)
      assert_true(hit.same(editor))
      println(
        "PASS scaled editor physical bounds and hit testing \{b.width}x\{b.height}",
      )
    }
    "fixture" => {
      let edit = win.unique(@uia.by(automation_id="editor"))
      let sub = edit.on_properties([@uia.PropValueValue])
      @async.with_timeout(5000, () => {
        @async.with_task_group(group => {
          group.spawn_bg(() => {
            @async.sleep(50)
            edit.set_value("async change")
          })
          @stream.consume(sub, ev => {
            assert_true(ev.kind is PropertyChanged(30045, Str("async change")))
            false
          })
        })
      })
      assert_true(@uia.stats(@uia.KindSubscription).released >= 1L)
      println("PASS async delivery alongside concurrent writer")
    }
    "code" =>
      ignore(
        win.wait_for(
          @uia.by(control_type=@uia.ControlDocument),
          timeout_ms=15000,
        ),
      )
    _ => ()
  }
  for _ in 0..<3 {
    cycle(win)
  }
  let baseline = @uia.private_bytes()
  let start = @uia.now_ms()
  let types = [
    @uia.KindElement,
    @uia.KindCondition,
    @uia.KindSubscription,
    @uia.KindArray,
  ]
  let live = types.map(k => {
    let s = @uia.stats(k)
    s.created - s.released
  })
  for i in 0..<count {
    cycle(win)
    if mode == "fixture" && i % 10 == 0 {
      let b = win.unique(@uia.by(automation_id="notify"))
      b.toggle()
    }
  }
  for i, k in types {
    let s = @uia.stats(k)
    assert_eq(s.created - s.released, live[i])
  }
  let delta = @uia.private_bytes() - baseline
  println(
    "PASS \{win.process_name()} (\{win.framework_id()}) cycles=\{count} elapsed_ms=\{@uia.now_ms()-start} private_bytes_delta=\{delta} live_delta=0",
  )
}
