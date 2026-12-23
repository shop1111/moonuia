# moonuia for Windows

Use MoonBit Native to inspect and drive Windows applications through the UI Automation COM client. You can locate controls by accessible properties, wait for an outcome and export bounded JSON trees. The only native dependencies are Windows system libraries.

## Studio and optional packages

Download the [Windows x64 bundle](https://github.com/shop1111/moonuia/releases/tag/v0.3.0), extract all files and open `Studio.cmd` with Windows PowerShell 5.1 and WPF. The interface is in Chinese. Select a window, click 读取控件树 to inspect it, then 开始录制 to record semantic UIA events. Text recording requires opt-in. Stop with 停止 and review the generated code. 导出 MoonBit 项目 creates a new project. Restore the test window to its initial state and run `moon run main` from the export directory. Titles, accessible names and explicit input can contain sensitive data.

See [Studio](studio.md) for limitations. Use `/stream` for cancellable event waits, `/studio` to generate scripts and `/ocr` to recognize words in a screenshot via local Windows PowerShell and Windows OCR. Screenshot methods include crop, locate and outline in absolute screen coordinates.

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

## Desktop APIs in 0.2

| Goal | Entry points |
| --- | --- |
| Observe a window | `on_event`, `on_structure`, `on_properties`, process-filtered `@uia.on_focus` |
| Inspect a document | `document_range`, `text_selection`, `visible_ranges`, `caret_range`, `range_from_point` |
| Search and manipulate spans | `find`, `find_attribute`, `clone`, `move_endpoint`, `align_endpoint`, `select`, `rectangles` |
| Send keyboard input | `activate`, `set_focus`, `press`, `hotkey`, `type_text` |
| Send mouse input | `move_mouse`, `click`, `wheel`, `drag_to` |
| Read a grid or list | `grid_size`, `cell`, `column_headers`, `selected_items`, `scroll_to` |
| Manage a native window | `move_to`, `resize`, `close_and_wait` |

Run `moon run examples/watch -- 123456` to observe one Invoke event on a test window. Replace the number with a decimal HWND. Subscribe before triggering the action. Read via `next(timeout_ms=1000)` on the same MTA thread, check `dropped()` for overflow and call `close()` when finished. The default queue holds 64 events and discards the oldest on overflow. Property values may contain private data. Confirm the resulting state independently.

Run `moon run examples/find_text -- 123456 query` to inspect text bounds without printing the document. Clone ranges before changing their endpoints. Some providers implement only part of a pattern. Use `err.is_unsupported()` to distinguish an unsupported operation from a missing match.

For input and capture, request `initialize(dpi_aware=true)` before creating windows. The target must be in the foreground for input. Keyboard input also requires focus. Pass Windows virtual keys to `hotkey`, for example `edit.hotkey([@uia.KeyControl, 0x41])` to select all. Mouse offsets are local pixels. Dragging is limited to one foreground window. Do not share the desktop while sending input. Focus can change after validation.

Run `moon run cmd/moonuia -- capture --hwnd 123456 --out window.png` to save visible pixels. The file must be new. Overlapping windows are included and images are never redacted. In code, use `element.screenshot()`, `@uia.capture(region=...)` or `@uia.capture()` for the virtual desktop. Images expose BGRA bytes, RGB samples and in-memory PNG encoding. See the [API index](../uia/pkg.generated.mbti).

## Verify

Run `moon check`, `moon build --release`, `moon test` and `./scripts/integration.ps1 -Release` from a checkout. The last command needs an unlocked Windows desktop. It displays temporary test windows and changes keyboard focus. These fixtures use Windows PowerShell, WPF and Windows Forms. They do not require third-party applications. See [verification and source notes](verification.md).
