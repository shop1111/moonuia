# 验证与架构

## 如何复测

从仓库根目录运行以下 PowerShell 命令。

```powershell
moon version --all
moon update
moon fmt --check
moon check --target native --deny-warn
moon build --release
moon test
moon run examples/inspect
./scripts/integration.ps1 -Release
moon info
moon package --list
```

最后核对 `git diff -- '*.mbti'`，确认公共接口的变更符合预期。发布者还可以运行 `moon publish --dry-run` 检查压缩包和命名空间权限。[CI 记录](https://github.com/shop1111/moonuia/actions) 可按提交查看当时的工具链版本和执行日志。

| 验证层次 | 输入与断言 | 范围 |
| --- | --- | --- |
| MoonBit 测试 | HRESULT、控件类型、等待预算、启动参数、CLI 参数、文档代码块 | 纯逻辑及调用契约 |
| Windows COM 测试 | 桌面根对象、条件、三种视图、缓存、向量、释放后调用、重新初始化 | 不修改桌面内容，仍需要 Windows UIA |
| WPF 真实窗口 | 重名按钮、密码框、文本框、列表、组合框、滑块、延迟状态变化 | 检查实际属性值、控件状态、焦点、缓存刷新和窗口退出 |
| CLI 端到端 | 以 PID、标题、进程名和 HWND 解析同一窗口，PowerShell 解析 JSON | 三种视图、节点预算、名称隐藏、密码内容未输出 |
| WinForms 真实窗口 | 启动器退出，子进程显示传统 Edit 和 Button 控件 | 按新句柄定位，读写中文和表情，等待按钮改变文本 |
| 事件 | 连续属性变化、动态添加子项、切换焦点、点击按钮 | 验证四类回调、缓存元数据、容量为 1 时丢弃旧事件、重复关闭和注销后的行为 |
| 文本范围 | 正反向搜索、中英文混排、字体与只读属性、坐标与范围互转 | 比较范围端点、独立移动副本、读取真实选区 |
| 键鼠 | 前台测试窗口中的编辑框、复选框和色块 | 无焦点拒绝、Unicode 和快捷键、左右中键、双击、滚轮、鼠标移动和拖动 |
| PNG | 固定颜色的 WPF 色块 | 独立使用 System.Drawing 解码，核对尺寸与 RGB、既有文件保护、内存像素及编码结果 |
| 数据控件 | 14 项列表、两行两列数据表 | 获取真实多选项、验证滚动百分比、表头、坐标和单元格数据 |

集成测试会切换焦点、发送真实输入并截取测试窗口所在的屏幕区域。在未锁屏的独立交互会话运行，期间避免操作测试窗口。WPF 进程由脚本创建，键鼠操作前检查 PID、HWND 和标题。传统控件测试通过独立启动器创建带本次标识的窗口。两者均有自动关闭计时器。CI 不需要安装记事本，也不会扫描用户文档。

Windows CI 依次运行 Release 和 MSVC AddressSanitizer 构建，检查验证程序依赖的 ASan 运行库。Windows 上关闭泄漏检测，不能据此推断没有泄漏。验证程序有 90 秒看门狗，避免 COM 提供程序卡住后无限等待。库的等待超时只约束轮询周期。

### 在自己的应用上交叉核对

选择一个内容固定、可公开的测试窗口。把下面的句柄换成从 `list` 得到的值。建议在 PowerShell 7 中运行，确保重定向输出采用 UTF-8。

```powershell
$handle = 123456
$cli = '.\_build\native\release\build\cmd\moonuia\moonuia.exe'
& $cli dump --hwnd $handle --depth 3 > _build/client.json
powershell.exe -NoProfile -File scripts/ps_tree.ps1 -Hwnd $handle > _build/managed.json
python scripts/compare_trees.py _build/client.json _build/managed.json
```

该脚本把路径、控件类型、名称、标识、类、矩形和运行时 ID 逐行比较。托管 UIA 与 COM 的提供程序、标题栏代理、缩放坐标和抓取时刻可能不同。插入一个节点也会改变后续路径。对照结果用于排查差异，不作为自动判分依据。文件可能含窗口内容，请保留在本地。

## 0.3.0 新增验证

[Studio 验证说明](studio.md)列出本地 OCR、应用兼容性、布局缩放、异步订阅、脚本录制与回放的复测命令。事件消费、OCR 和录制工作进程依赖 [moonbitlang/async](https://github.com/moonbitlang/async)（Apache-2.0）。

## 调用路径

1. 在 MoonBit 中构造 `Condition`，让 UIA 按指定范围查询。高层 `windows` 仅检查桌面直接子元素，`unique` 在给定窗口内检查匹配数量。
2. [C 适配层](../uia/uia_stub.c) 使用 Windows SDK 的 C 接口和外部对象。对象链表只追踪存活的 COM 引用，主动释放和终结器走同一条释放路径。最外层退出先释放全部引用，再卸载 COM。包装对象仅能留在创建它的线程上。
3. [属性读取](../uia/properties.mbt) 和 [模式调用](../uia/patterns.mbt) 检查 HRESULT。BSTR 按 UTF-16 长度复制。SAFEARRAY 校验维度和元素宽度后复制。临时 VARIANT 在读取结束时清理。
4. [快照](../uia/snapshot.mbt) 按选定视图深度优先遍历。根节点执行 BuildUpdatedCache，子节点和兄弟节点用 TreeWalker 的 BuildCache 变体。到达预算后停止请求后续节点。各节点分别取样，动态界面可能在两步之间发生变化。

[微软 UIA 线程说明](https://learn.microsoft.com/en-us/windows/win32/winauto/uiauto-threading)和[缓存说明](https://learn.microsoft.com/en-us/windows/win32/winauto/uiauto-cachingforclients)介绍了这些接口的使用条件。原始探针保留在 `cmd/probe`，便于研究和对照。其 `pattern` 模式会覆盖并清空输入内容，`invoke` 和 `close` 会改变目标窗口，仅可用于可丢弃的测试环境。日常检查使用 `cmd/moonuia` 的 list 和 dump 子命令。

## 分发命令行工具

[GitHub Releases](https://github.com/shop1111/moonuia/releases) 提供 Windows x64 命令行压缩包和 SHA-256 校验文件。在 PowerShell 7 中运行 `./scripts/package-cli.ps1` 可从源码重新构建。脚本收集命令行程序、Studio 界面与工作进程、README、许可证和工具链声明。另见 [Studio 录制回放与兼容性验证](studio.md)。压缩包在 `_build` 下生成。构建时间和工具链变化可能影响文件哈希。

## References

项目沿用本仓库原始 MoonBit Native 探针的实现。以下项目只用于参考公开 API 的设计。没有复制或移植其源码、示例或测试数据。

| 项目 | 许可证 |
| --- | --- |
| [Python UIAutomation](https://github.com/yinkaisheng/Python-UIAutomation-for-Windows) | [Apache-2.0](https://github.com/yinkaisheng/Python-UIAutomation-for-Windows/blob/master/LICENSE) |
| [pywinauto](https://github.com/pywinauto/pywinauto) | [BSD-3-Clause](https://github.com/pywinauto/pywinauto/blob/master/LICENSE) |
| [FlaUI](https://github.com/FlaUI/FlaUI) | [MIT](https://github.com/FlaUI/FlaUI/blob/main/LICENSE.txt) |
| [uiautomation-rs](https://github.com/leexgone/uiautomation-rs) | [Apache-2.0](https://github.com/leexgone/uiautomation-rs/blob/main/LICENSE) |

控件 ID 和 COM 接口对应 Windows SDK 的 UIAutomationClient.h。编译时从本机 SDK 引用。公开接口文件由 `moon info` 生成。集成测试数据和示例窗口均由本项目构造。
