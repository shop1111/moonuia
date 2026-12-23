# moonuia

[![Windows CI](https://github.com/shop1111/moonuia/actions/workflows/ci.yml/badge.svg)](https://github.com/shop1111/moonuia/actions/workflows/ci.yml) · [Mooncakes](https://mooncakes.io/docs/shop1111/moonuia) · [API](https://github.com/shop1111/moonuia/blob/main/uia/pkg.generated.mbti) · [English guide](https://github.com/shop1111/moonuia/blob/main/docs/english.md)

**用 MoonBit 操作 Windows 桌面应用。** moonuia 通过 Windows UI Automation 访问控件树。你可以按 AutomationId 定位输入框，用控件自身的模式写入内容，调用按钮，再等待结果出现。适合桌面回归测试、无障碍检查和自动化工具开发。

库采用 MoonBit Native 和 Windows SDK 自带的 COM 接口。运行库不依赖 Python、Node、PowerShell 服务或浏览器驱动。[Windows x64 命令行工具](https://github.com/shop1111/moonuia/releases) 可直接列出窗口、导出 JSON 控件树或保存可见窗口区域的 PNG。

## 通过 Studio 检查、录制并生成 MoonBit 项目

[下载 Windows x64 工具包](https://github.com/shop1111/moonuia/releases/tag/v0.3.0)，完整解压后打开 `Studio.cmd`。选择窗口，读取控件树，搜索或拾取控件。开始录制，在目标应用执行操作，停止后核对步骤并导出项目。在新目录执行 `moon run main` 回放。无需安装 MoonBit 即可使用检查器，编译回放需要下方工具链。

Studio 使用 Windows PowerShell 5.1 和 WPF 显示界面，以 MoonBit 处理录制和生成。只录制所选窗口的 UIA 动作，默认关闭明文输入记录。标题、控件名称和手动参数可能含隐私信息。请先在测试窗口试用。参阅[Studio 图文指南、真实应用测试与已知限制](https://github.com/shop1111/moonuia/blob/main/docs/studio.md)。

**0.3.0** 还提供异步事件消费、模板查找、截图标注和本地 OCR。仅 OCR 模块需要调用 Windows PowerShell 与系统 OCR 语言包。升级已有依赖可运行 `moon add --upgrade shop1111/moonuia`。更多[桌面操作示例](https://github.com/shop1111/moonuia/blob/main/docs/desktop.md)。

## 先运行一个只读示例

在 Windows x64 上安装 [MoonBit](https://www.moonbitlang.com/download/) 和 Visual Studio 2022 或更新版本的 C++ 桌面开发工具，包含 MSVC x64 和 Windows SDK。使用 `moonc 1.0.0-rc1` 或更新版本。以下命令在 PowerShell 中运行。

```powershell
git clone https://github.com/shop1111/moonuia.git
Set-Location moonuia
moon version --all
moon update
moon run examples/inspect
```

输出形如 `Desktop children: 8, Window controls: 3`。数量随桌面变化。程序只统计顶层元素，不打印标题，不改动窗口。

想验证写入和点击，运行 `./scripts/integration.ps1 -Release`。它会显示两个独立测试窗口、切换焦点、发送真实输入并临时保存测试窗口的 PNG。请在未锁屏的独立桌面上运行，期间不要移动鼠标或切换前台应用。脚本退出时清理临时截图。

## 在现有项目里安装

在模块目录运行 `moon add shop1111/moonuia`。使用 `native` 后端。在可执行包的 `moon.pkg` 中导入 **带 /uia 的包路径**。

```moonbit
import {
  "shop1111/moonuia/uia" @uia,
}

pkgtype(kind: "executable")
```

将下面的代码存入该包的 `main.mbt`。例如包在 `cmd/main`，执行 `moon run cmd/main --target native`。

```moonbit
fn main raise {
  @uia.initialize()
  defer @uia.uninit()
  let windows = @uia.windows()
  println("Top-level elements: \{windows.length()}")
}
```

### 从查找到验证

假设被测窗口的标题为 `My Editor`，输入框的 AutomationId 为 `editor`，保存后出现 `Saved`。把标识替换成自己的应用暴露的值。此函数会修改目标窗口。

```moonbit
fn save() -> Unit raise @uia.UiaError {
  @uia.initialize()
  defer @uia.uninit()
  let window = @uia.wait_window(title="My Editor", timeout_ms=5000)
  let editor = window.unique(@uia.by(automation_id="editor", control_type=@uia.ControlEdit))
  editor.set_value("你好，MoonBit")
  let save = window.unique(@uia.by(name="Save", control_type=@uia.ControlButton, enabled=true))
  save.invoke()
  ignore(window.wait_for(@uia.by(name="Saved"), timeout_ms=3000))
}
```

`wait_window` 取首个匹配的顶层元素。遇到同名窗口，用 `process_id` 缩小范围，或者用 `from_handle` 指定窗口。控件名称有时也会出现在内部文本节点上。对写入和点击使用 `unique`，遇到多项匹配会报告 `Ambiguous(n)`。可直接运行的完整流程见 [WPF 验证程序](https://github.com/shop1111/moonuia/blob/main/cmd/verify/main.mbt)。

### 监听按钮事件

订阅先于操作建立。应用未实现对应事件时，`next` 到期返回 `None`。示例只监听用户指定的窗口，不触发点击。

```moonbit
fn watch(window : @uia.Element) -> Unit raise @uia.UiaError {
  let events = window.on_event(@uia.EventInvoked, capacity=16)
  defer (events.close() catch { _ => () })
  if events.next(timeout_ms=5000) is Some(event) {
    println("Invoked in PID \{event.process_id}")
  }
}
```

在仓库中执行 `moon run examples/watch -- 123456` 或 `moon run examples/find_text -- 123456 查询词`，将句柄替换为目标窗口的十进制 HWND。后者只输出命中的屏幕区域和可用的光标信息。

## 用命令行探索控件树

在仓库根目录执行以下命令。首条查询会显示本机顶层窗口的标题，请先确认输出适合当前环境。

```powershell
moon build --release
$cli = '.\_build\native\release\build\cmd\moonuia\moonuia.exe'
& $cli list
& $cli list --process notepad.exe --redact
```

打开一个记事本窗口后，可将以下示例中的进程名替换为自己的应用。多个匹配时请从 `list` 结果中选定一个 HWND。

```powershell
$items = @((& $cli list --process notepad.exe | ConvertFrom-Json))
if ($items.Count -eq 1) {
  & $cli dump --hwnd $items[0].hwnd --depth 4 --limit 200 --redact
}
```

| 命令或选项 | 行为 |
| --- | --- |
| `list` | 列出桌面直接子元素。支持组合 `--title`、`--pid` 和 `--process`。标题精确匹配，进程名含扩展名、忽略大小写 |
| `dump` | 接受上述筛选条件，必须唯一匹配。也可单独用十进制 `--hwnd` |
| `capture` | 同样要求唯一目标。用 `& $cli capture --hwnd 123456 --out window.png` 保存屏幕中该窗口的矩形。文件已存在时失败 |
| `--view` | `control` 默认，另有 `raw` 和 `content` |
| `--depth` / `--limit` | 根深度为 0，默认深度 3、最多 500 个节点，取值范围分别为 0–64 和 1–100000 |
| `--redact` | 清空输出中的所有 name 字段。类名、进程名、AutomationId 等仍可能携带业务信息 |

**截图包含肉眼可见的内容，也可能包含遮挡目标的其他窗口。** `--redact` 只对 list 和 dump 生效。capture 不支持像素脱敏，输出 JSON 记录路径和尺寸。

dump 输出单个 JSON 值。遍历通过 CacheRequest 批量读取每个节点的属性。节点含 `controlType`、`automationId`、`rect`（左、上、宽、高）、`runtimeId`、`enabled`、`offscreen` 和 `children` 等。HWND 用十进制字符串保存。若 `childrenComplete` 为 false，当前节点的子列表可能因上限而不完整。整棵树是逐步读取的，界面变化时可重试。快照不会调用 Value 或 Text 模式，密码控件名称始终为空。普通应用仍可能通过名称暴露内容。

失败时输出含 `error` 的 JSON 对象。退出码 1 表示系统或提供程序错误，2 表示参数无效，3 表示找不到目标，4 表示匹配不唯一。成功时返回 0。

## API 导航

| 任务 | 入口 |
| --- | --- |
| 桌面与窗口 | `root`、`windows`、`wait_window`、`launch_and_wait`、`focused_element`、`from_handle`、`from_point` |
| 定位 | `by`、`and_condition`、`or_condition`、`not_condition`、`find_first`、`find_all`、`unique` |
| 同步 | `wait_for`、`wait_gone`、`wait_until`。默认 50 ms 轮询，超时 0 表示仅检查一次 |
| 树与缓存 | 三种 TreeWalker、`cache_request`、`find_all_cached`、`updated_cache`、`snapshot` |
| 属性 | 名称、类别、框架、矩形、焦点、密码标记、帮助文本、运行时 ID。通用 `property` 支持字符串、整数、布尔值（0 或 1）、双精度数和 I4/R8 数组 |
| 操作 | `supports` 探测能力。支持 Invoke、Value、Text 文档读取、Toggle、SelectionItem、ExpandCollapse、RangeValue、ScrollItem 和 Window 的常用操作 |
| 事件 | `on_event`、`on_properties`、`on_structure`、`on_focus`，用 `next` 读取，`dropped` 检查丢弃数量，`close` 取消 |
| 键鼠 | `activate`、`set_focus`、`hotkey`、`press`、`type_text`、`move_mouse`、`click`、`wheel`、`drag_to` |
| 截图 | `capture`、`screenshot`、`pixel`、`png`、`save_png`、`crop`、`locate`、`outline` |
| 可选包 | `/stream` 异步等待和取消，`/ocr` 文字与词框，`/studio` 动作解析和脚本生成 |
| 文本 | `document_range`、`text_selection`、`visible_ranges`、`caret_range`、`range_from_point`、`find`、`find_attribute`、`move_endpoint`、`select` |
| 容器和窗口 | `selected_items`、`grid_size`、`cell`、`column_headers`、`scroll_to`、`scroll`、`move_to`、`resize`、`close_and_wait` |

## 使用边界与排障

- 使用同一线程初始化、访问对象、释放。默认使用 MTA。最外层 `uninit()` 使该线程所有旧对象失效。不要跨线程传递这些对象。进程 DPI 感知默认保持不变。需要屏幕物理坐标时，可在进程创建窗口前首次调用 `initialize(dpi_aware=true)` 请求 Per-Monitor V2。
- 从具体窗口开始搜索。桌面根节点只查直接子元素。隐藏窗口可能不在桌面列表里，已知句柄时直接使用 `from_handle`。某些受限进程无法查询可执行文件名，按进程名过滤会跳过它们。
- `launch_and_wait` 跟踪新增的 HWND，适用于启动器和窗口分属不同进程的应用。只传可信命令行，带空格的可执行路径要加引号。若应用复用旧窗口或只新建标签页，可能超时。超时不会终止应用。
- 等待时限只控制轮询，无法中断已进入的 COM 调用。出现 `UIA_E_ELEMENTNOTAVAILABLE` 时重新查找目标。控件模式由应用提供，遇到 `PatternNotSupported` 可先用 `supports` 判断。运行时 ID 只适合当前会话。
- 键鼠与截图建议在进程入口使用 `initialize(dpi_aware=true)`。真实输入要求目标处于前台，键盘还要求指定控件已获焦点。输入权限由 Windows 控制。窗口状态和焦点随时可能变化，执行后应读回结果。受保护桌面及未暴露无障碍信息的自绘内容可能无法访问。

## 开发与验证

```powershell
moon fmt --check
moon check --target native --deny-warn
moon build --release
moon test
./scripts/integration.ps1 -Release
./scripts/test-studio.ps1 -WithGui
moon info
moon package --list
```

[CI](https://github.com/shop1111/moonuia/actions/workflows/ci.yml) 在 Windows 上执行检查、构建、测试、示例、真实窗口验证和打包。单元与契约测试还覆盖 HRESULT、重复初始化、释放后访问、数组转换、缓存、超时、快照边界、命令行参数和文档示例。详见[测试和架构说明](https://github.com/shop1111/moonuia/blob/main/docs/verification.md)。

## 许可证和来源

采用 [Apache-2.0](https://github.com/shop1111/moonuia/blob/main/LICENSE)。MoonBit 接口、C 适配层和测试窗口由本项目实现。使用 Windows SDK 提供的 UI Automation 接口，未分发 SDK 文件。参照项目及许可范围见[来源说明](https://github.com/shop1111/moonuia/blob/main/docs/verification.md#references)。
