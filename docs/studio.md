# moonuia Studio 与 0.3.0 开发指南

## 录制一个可运行的 MoonBit 项目

从 [Releases](https://github.com/shop1111/moonuia/releases) 下载 Windows x64 压缩包，核对同名 SHA-256 文件。完整解压后打开 `Studio.cmd`。桌面工具使用系统自带的 Windows PowerShell 5.1 和 WPF，运行预编译的 MoonBit Native 工作进程。需要组织策略允许执行这些本地脚本。压缩包未签名。运行导出的项目需要 MoonBit、MSVC 和 Windows SDK。

从仓库启动也可以。

```powershell
moon update
moon build --release
.\tools\Studio.cmd
```

![Studio 正在检查测试窗口的编辑框并预览两个操作](studio.png)

1. 在顶部选择目标窗口，点击「读取控件树」。左栏按名称、类型或 AutomationId 搜索，按 Enter 继续查找。省略号表示还有未加载的节点。快照使用 Control 视图，最多 18 层深、800 个节点。
2. 需要从屏幕找控件时，选择「3 秒后拾取」，在窗口最小化后把鼠标移到目标位置。Studio 通过 UIA 获取命中控件及其祖先，在树中选中最接近的节点。窗口移动或内容改变后请重新读取，属性和高亮使用最近一次快照。
3. 点击「开始录制」，等到提示录制中再操作目标。默认记录 Invoke、选择和勾选状态。勾选「记录明文输入」后还接收 Edit 的 Value 变化。同一输入框连续修改只保留最终值。每次录制会追加到已有步骤。
4. 停止后检查跳过和丢弃数。可以删除、重排、补入等待、聚焦、鼠标单击或设置文本等操作。选择控件后在中栏指定动作，点击「加入步骤」。控件必须支持对应模式。清空后可以切换目标。
5. 右栏预览源码。点击「导出 MoonBit 项目」并选取父目录。Studio 创建新目录，包含 `moon.mod`、`main/moon.pkg` 和 `main/main.mbt`。在编辑器核对代码，恢复应用初始状态，保持目标窗口打开。进入新目录执行以下命令。

```powershell
moon check --deny-warn
moon run main
```

脚本以进程名和完整窗口标题匹配，找不到或存在多个候选时停止。若标题含文件名、时间或 PID，请先修改脚本。每步最多等待 5 秒再执行唯一性检查。优先使用控件类型和 AutomationId，必要时增加名称约束。脚本不会自动启动应用。含有删除、提交等后果的动作请在隔离数据上验证。

### 录制边界

- 按 UIA 事件录制，应用自身触发的变化也会出现。没有逐键监听、原始鼠标轨迹或后台输入。网页、自绘界面和某些富文本框可能不报告动作。请手动补步并在回放后断言业务结果。
- 只从选定窗口及其进程解析控件。录制器跳过无法重新定位、标记为密码、缺失运行时标识或无法消歧的控件。文本框要求唯一 AutomationId。单个输入值最多 8192 个 UTF-16 码元。不要在含敏感数据的界面启用明文记录。窗口标题、控件名称和手工填写的参数可能包含隐私信息。
- 按回调进入各队列的序号合并。每个订阅最多缓存 256 个事件，约每 60 毫秒读取一次，整份脚本最多 500 步。队列满时丢弃最早记录，迟到、未解析事件计入跳过。提供程序未发出的事件无法计数。跨窗口、跨进程对话框请分段处理。
- 可在自己的工具中导入 [studio](../studio/pkg.generated.mbti)。用 `resolve` 将事件转换为可选的 `Step`，用 `append` 合并相邻输入，用 `generate` 生成完整入口。动作限定在 wait、invoke、focus、click、select、toggle、on、off 和 value。名称、标题和输入值按 MoonBit 字符串转义。

## 异步订阅

在 `moon.pkg` 中导入 `shop1111/moonuia/uia` 和 `shop1111/moonuia/stream`。在同一 MTA 线程初始化并用完后释放。

```moonbit
async fn wait_for_click(window : @uia.Element) -> Bool {
  let events = window.on_event(@uia.EventInvoked)
  defer (events.close() catch { _ => () })
  @stream.next(events, timeout_ms=3000) is Some(_)
}
```

`next` 默认每 10 毫秒协作式轮询，省略超时会持续等待，取消时调用者仍拥有订阅。`@stream.consume(events, callback)` 在回调返回 false、异常或任务取消时关闭订阅。避免让两个消费者读取同一队列。UIA 查询本身仍可能被提供程序阻塞。完整的并发写入和消费示例见 [compat](../cmd/compat/main.mbt)。

## 图像定位与本地 OCR

```moonbit
fn mark(window : @uia.Element, icon : @uia.Element, path : String) -> Unit raise @uia.UiaError {
  let frame = window.screenshot()
  let sample = frame.crop(icon.bounds())
  let next = window.screenshot()
  if next.locate(sample, tolerance=4) is Some(hit) {
    next.outline(hit).save_png(path)
  }
}
```

`crop`、`locate`、`outline` 和 OCR 词框均使用绝对屏幕坐标。`pixel` 使用图像内部坐标。模板必须同尺寸同缩放，每个 RGB 通道差值都不超过容差才算命中，忽略 Alpha，返回从上至下、从左至右的第一个匹配。重复图案请缩小搜索区域。可用 `Screenshot::from_bgra` 导入无行填充的 BGRA 图像。

导入 `shop1111/moonuia/ocr` 后在异步入口调用 `@ocr.recognize(image, language="zh-Hans-CN")`，得到 `text` 和带 `bounds` 的 `words`。省略语言时使用 Windows 用户语言。需要本机已安装相应的 Windows OCR 语言包。识别时通过管道把像素送给本机 Windows PowerShell 子进程，调用 Windows.Media.Ocr，不上传图像。每次调用都有启动成本，适合小区域、低频识别。检查图像尺寸限制和敏感内容。

```powershell
./scripts/test-ocr.ps1
```

此测试生成一张已知文字的 640 × 100 图像，检查 en-US 识别文本和负原点坐标换算。直接执行 `moon run examples/ocr` 会识别主屏左上角并打印文字，注意桌面隐私。

## 真实环境验证

在 Windows x64 上以 Release 构建运行。以下为本版开发期间的实测范围。

| 应用 | 实际验证 |
| --- | --- |
| Chrome、Edge | 独立配置目录、本地 HTML、调用按钮、等待页面状态改变、将事件解析为录制步骤 |
| VS Code | 独立用户目录、禁用扩展、打开测试文件、查找 Electron 文档节点 |
| Word、Excel | 新建空白文档和工作簿，检查窗口子节点、缓存快照和事件注册注销，关闭测试文档且不保存 |
| 字符映射表、Qt Linguist | 枚举子控件、读取有界快照、注册与注销 Invoke 事件 |
| WPF、WinForms | 独立测试窗口中的输入、选择、表格、截图、文本范围和关闭。WPF 另测录制、生成、编译、回放和界面导出 |

前七款应用分别完成 12 轮子节点、快照及订阅检查。WPF 压力测试预热 3 轮后执行 5000 轮，每 10 轮切换一次复选框。一次本地运行用时 336.8 秒，私有内存增加 532480 字节。前后 Element、Condition、Subscription、ElementArray 的创建数减释放数均无净增长。该计数不涵盖系统内部资源。此数据不证明长时间零泄漏。

本机单显示器 2560 × 1440，WPF 布局按 100%、125%、150%、200% 缩放，UIA 读取的编辑框高度依次为 21、27、32、43 物理像素。用 WPF 的 PointToScreen 交叉核对矩形并反查中心点控件。另用合成数据覆盖负坐标。尚未在多显示器混合系统 DPI 上实测。

```powershell
moon build --release
./scripts/test-studio.ps1 -WithGui
./scripts/compat.ps1 -Apps fixture -Cycles 5000
./scripts/compat.ps1 -Apps scale100,scale125,scale150,scale200 -Cycles 3
./scripts/compat.ps1 -Apps chrome,edge,code,charmap,word,excel -Cycles 12
./scripts/compat.ps1 -Apps qt -QtExe 'C:\Qt\bin\linguist.exe' -Cycles 12
```

先关闭正在使用的 Office 应用。外部应用需单独安装，选择机器上已有的程序，Qt 路径换成实际位置。测试创建的独立配置目录位于 `_build/compat-*`。在未锁屏的独立桌面运行，测试期间不要切换焦点。CI 覆盖自带夹具和 Studio，未预装的 Office、浏览器、Qt 和 OCR 语言包通过本地脚本验证。
