# 在 Windows 上使用 moonuia 0.2

## 从一次操作开始

先用 `moonuia list` 选取窗口，再用 `moonuia dump --hwnd 123456` 找到 AutomationId。下面的函数假定客户端已在当前线程执行 `@uia.initialize(dpi_aware=true)`，并在退出时 `defer @uia.uninit()`。示例中的 `window` 应是你准备操作的测试窗口。

### 先听事件，再操作

```moonbit
fn apply(window : @uia.Element) -> Unit raise @uia.UiaError {
  let button = window.unique(@uia.by(
    name="Apply", control_type=@uia.ControlButton, enabled=true,
  ))
  let events = button.on_event(@uia.EventInvoked, scope=@uia.TreeScopeElement)
  defer (events.close() catch { _ => () })
  button.invoke()
  if events.next(timeout_ms=2000) is Some(event) {
    println("Invoked by process \{event.process_id}")
  }
  ignore(window.wait_for(@uia.by(name="Applied"), timeout_ms=5000))
}
```

按钮事件只能说明按钮被调用。业务完成条件由最后一行的状态变化确认。对于不会发出预期事件的应用，保留状态检查很重要。

| 需要观察的变化 | 注册方式 | 收到的内容 |
| --- | --- | --- |
| 调用、文本更新、打开窗口等 | `window.on_event(@uia.EventInvoked)` | `Automation(event_id)` |
| 属性改变 | `editor.on_properties([@uia.PropValueValue])` | `PropertyChanged(property_id, new_value)` |
| 添加或删除节点 | `window.on_structure()` | `StructureChanged(change_type)` |
| 键盘焦点 | `@uia.on_focus(process_id=window.process_id())` | `FocusChanged` |

前三项默认包含根元素和后代。焦点事件由 UIA 全局注册，指定进程后仅将匹配的记录放入队列。事件携带缓存的标识、类型、进程和运行时 ID。删除事件中的 ID 可能属于被移除的子项。属性事件复制标量值，其他类型返回 `Empty`。输入框内容可能属于敏感数据，避免记录原始事件。

每个订阅有独立队列，默认 64 条，允许 1 到 4096 条。满时丢弃最旧记录，调用 `dropped()` 检查累计数量。发现溢出后重新读取当前状态。无参数的 `next()` 立即返回，正超时等待队列信号。使用同一 MTA 线程注册、读取和取消。Windows 回调线程不执行 MoonBit 代码。只有注册线程将队列内容转换为 MoonBit 对象。取消操作幂等，最后一次 `uninit()` 也会清理未关闭的订阅。[Microsoft 的线程说明](https://learn.microsoft.com/en-us/windows/win32/winauto/uiauto-threading)解释了这样处理的原因。

### 操作文本范围

```moonbit
fn locate(editor : @uia.Element) -> Unit raise @uia.UiaError {
  let document = editor.document_range()
  if document.find("MoonBit", ignore_case=true, backward=true) is Some(hit) {
    let line = hit.clone()
    line.expand_to(Line)
    println("Visible rectangles: \{line.rectangles().length()}")
    hit.scroll_into_view()
    hit.select()
  }
}
```

范围是活动对象，移动一个范围会改变该范围的边界。复制后可以独立地按字符、格式、单词、行、段、页或文档扩展和移动。不同提供程序对单词和换行的定义可能不同，处理边界时使用 `move_by` 或 `move_endpoint` 返回的实际移动量。不要把 `compare_endpoint` 的非零结果当作字符距离。

- `text_selection()` 返回现有选区，只有光标时可能返回一个空范围。多范围选择要求提供程序支持。TextPattern2 的 `caret_range()` 返回范围和光标激活状态。
- `find_attribute(@uia.AttrFontName, Label("Consolas"))` 可以按字体搜索。其他参数包括 `Flag`、`Decimal` 和 `Number`。同一范围包含多种值时，提供程序可能返回特殊对象。
- TextRange 负责定位、滚动及选区。修改整个输入框可以用 `set_value`。若要替换选区，先确认焦点和选区，再对编辑控件调用 `type_text`，最后读回内容。
- `supports` 只判断整个模式。个别方法仍可能缺失。`err.is_unsupported()` 可识别此情况，避免把缺少能力误报成没有匹配项。例见 [find_text](../examples/find_text/main.mbt)。

### 发送输入

```moonbit
fn replace_text(window : @uia.Element, editor : @uia.Element) -> Unit raise @uia.UiaError {
  window.activate()
  editor.set_focus()
  @uia.wait_until(() => editor.has_keyboard_focus())
  editor.hotkey([@uia.KeyControl, 0x41])
  editor.type_text("MoonBit 中文 📝")
  @uia.wait_until(() => editor.value() == "MoonBit 中文 📝")
}
```

- `press` 和 `hotkey` 接收 Windows 虚拟键码，每批最多 16 键，按相反顺序松开。Unicode 输入不修改剪贴板，单次最多 16384 个 UTF-16 单元。部分应用忽略 Unicode 数据包。
- `click` 优先使用提供程序的可点击点。`click(button=Right, offset=(10, 8))` 使用控件左上角起算的像素偏移。`wheel(-2)` 向下滚动两格。`source.drag_to(target)` 在同一前台窗口中以直线移动，支持独立起止偏移和 1–128 个步进点。
- 键鼠输入进入系统输入流。库检查焦点、前台进程、常用修饰键和鼠标按钮，鼠标还检查采样点所在的顶层窗口。窗口可能在检查后变化，同一窗口里的浮层也可能截获输入。需要确定性时优先使用控件模式，输入后检查业务状态。避免在有人同时操作的桌面上跑测试。[SendInput 文档](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput)说明了完整性级别和已有按键状态的限制。

### 获取图片

```moonbit
fn evidence(button : @uia.Element, path : String) -> Unit raise @uia.UiaError {
  let image = button.screenshot()
  let center = image.pixel(image.region.width / 2, image.region.height / 2)
  println("RGB: \{Repr(center)}")
  image.save_png(path)
}
```

`capture()` 获取虚拟桌面，`capture(region={x: 20, y: 30, width: 320, height: 180})` 截取指定区域。多显示器左上角坐标可以为负。区域必须完整落在虚拟桌面矩形内，面积最多 67,108,864 像素。内存数据是从上到下的 BGRA，每像素 4 字节，Alpha 为 255。`pixel` 返回 RGB，越界返回 None。`png()` 用 Windows WIC 编码为 Bytes，`save_png` 只新建文件。

像素来自当前显示画面。遮挡、锁屏、保护内容、远程桌面断开和缩放方式都会影响结果。文件没有自动脱敏功能，保存前检查截图区域。

### 操作数据控件

读取 `grid.grid_size()` 后用从零开始的行列索引调用 `grid.cell(1, 0)`。用 `cell_position()` 检查位置和跨行跨列信息，用 `column_headers()` 或 `row_headers()` 取表头。虚拟化控件可能只为可见单元格创建节点，先滚动，再重新查找。列表通过 `selected_items()` 获取选中项。

`scroll_state()` 的位置和可视区域按百分比表示，None 代表该方向不能滚动。`scroll_to(vertical=100.0)` 到达底部，`scroll(vertical=PageBack)` 向前翻一页。窗口支持 `move_to`、`resize` 和 `close_and_wait`，最后一项跟踪 HWND 与 PID，保存确认框可能导致超时。

## 对照范围和剩余差距

以下依据公开接口对照功能，不代表在同一机器上比较过这些项目的速度或成功率。代码直接使用 Windows SDK。许可与来源见[验证说明](verification.md#references)。

| 参考接口 | 本版补齐 | 仍需注意 |
| --- | --- | --- |
| [uiautomation-rs events](https://docs.rs/uiautomation/latest/uiautomation/events/index.html) | 四类订阅、独立有界队列、溢出计数、注销 | 支持同步 next 与 [异步消费](studio.md)，仍需同一线程访问 UIA |
| [uiautomation-rs patterns](https://docs.rs/uiautomation/latest/uiautomation/patterns/index.html) | 活动文本范围、光标、Grid、GridItem、Selection、Table、Scroll、Transform | 未覆盖所有 TextRange2/3、虚拟化和自定义模式 |
| [pywinauto BaseWrapper](https://pywinauto.readthedocs.io/en/latest/code/pywinauto.base_wrapper.html) | 点击、拖动、组合键、可见区域截图 | 不提供任意后台输入、跨窗口拖放、按键脚本解析 |
| [FlaUI Capture](https://github.com/FlaUI/FlaUI/blob/main/src/FlaUI.Core/Capturing/Capture.cs) | 屏幕、区域和控件截图，RGB 采样和 PNG 编码 | 另支持[标注、同尺寸模板匹配与本机 OCR](studio.md)，未提供视频录制 |

建议先执行 `./scripts/integration.ps1 -Release`。真实验证程序包含[输入](../cmd/verify/input.mbt)、[事件](../cmd/verify/events.mbt)、[范围](../cmd/verify/text.mbt)和[数据容器](../cmd/verify/containers.mbt)四组可复用的操作与断言。
