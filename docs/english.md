# moonuia for Windows

Use MoonBit Native to inspect and drive Windows applications through the UI Automation COM client. You can locate controls by accessible properties, wait for an outcome and export bounded JSON trees. The only native dependencies are Windows system libraries.

## Install

Use Windows x64, MoonBit with moonc 1.0.0-rc1 or later, MSVC x64 and the Windows SDK. In your MoonBit module run `moon add shop1111/moonuia`. Set your preferred target to native or pass `--target native`.

In `cmd/main/moon.pkg` add the package import and mark the executable.

```moonbit
import {
  "shop1111/moonuia/uia" @uia,
}

pkgtype(kind: "executable")
```

In `cmd/main/main.mbt` add a read-only query.

```moonbit
fn main raise {
  @uia.initialize()
  defer @uia.uninit()
  let desktop = @uia.root()
  let windows = desktop.find_all(@uia.TreeScopeChildren, @uia.by())
  println("Top-level elements: \{windows.length()}")
}
```

Run `moon run cmd/main --target native`. The count depends on your desktop.

## Inspect and automate

From a checkout, run `moon run cmd/moonuia -- list --redact`. Pick the decimal HWND of a test window you own. Run `moon run cmd/moonuia -- dump --hwnd 123456 --depth 3 --limit 150` with that handle. The output includes AutomationId, control type, name, rectangle, enabled state and children. Names can contain private data. Use `--redact` to suppress them and review other fields before sharing. A false `childrenComplete` means traversal stopped before proving the direct child list was complete.

Use `@uia.wait_window(title="My Editor")` to wait for a top-level window. With multiple windows, use `@uia.from_handle(hwnd)` or narrow by PID. Within the window, prefer `unique` before a write or button invocation. Choose the control type as well as the name, since labels inside buttons can share the button name. [The integration executable](../cmd/verify/main.mbt) demonstrates this with two identically named buttons and a delayed status change.

Use one client thread. Balance successful initializations with one shutdown each. The outermost shutdown invalidates all remaining handles on that thread. MTA is the default. DPI awareness is opt-in for the library and requested by the CLI. Caches are snapshots. Use `updated_cache` after a change. The polling timeout cannot interrupt a single slow COM call. Reacquire elements after the UI has been rebuilt.

The available patterns depend on the target application. The library supports common operations on Invoke, Value, Text, Toggle, SelectionItem, ExpandCollapse, Window, RangeValue and ScrollItem. It does not simulate keystrokes or take screenshots. See the [API index](../uia/pkg.generated.mbti).

## Verify

Run `moon check`, `moon build --release`, `moon test` and `./scripts/integration.ps1 -Release` from a checkout. The last command needs an unlocked Windows desktop. It displays temporary test windows and changes keyboard focus. These fixtures use Windows PowerShell, WPF and Windows Forms. They do not require third-party applications. See [verification and source notes](verification.md).
