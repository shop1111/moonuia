///|
test "bounded snapshots are valid JSON even when traversal is disabled" {
  @uia.initialize()
  defer @uia.uninit()
  let e = @uia.root()
  for view in [@uia.Control, Raw, Content] {
    let node = e.snapshot(max_depth=0, view~, redact_names=true)
    guard node
      is {
        "children": [],
        "childrenComplete": false,
        "name": "",
        "rect": [_, _, _, _],
        ..
      } else {
      fail("bad root node")
    }
    assert_true(@json.parse(node.stringify()) == node)
    guard e.snapshot(max_nodes=1, view~)
      is { "children": [], "childrenComplete": false, .. } else {
      fail("missing budget boundary")
    }
  }
}

///|
test "snapshot validates limits before querying the provider" {
  @uia.initialize()
  defer @uia.uninit()
  let root = @uia.root()
  root.release()
  for (depth, nodes) in [(-1, 10), (65, 10), (1, 0), (1, 100001)] {
    try root.snapshot(max_depth=depth, max_nodes=nodes) catch {
      InvalidArgument(_) => ()
      err => fail("\{err}")
    } noraise {
      _ => fail("expected invalid limits")
    }
  }
}
