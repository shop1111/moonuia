param([long]$TestWindow=0, [string]$TestRoot="$PSScriptRoot/../_build")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class ScreenPoint {
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int height, uint flags);
}
'@
$utf = [Text.UTF8Encoding]::new($false)
$cli = Join-Path $PSScriptRoot 'moonuia.exe'
$bridge = Join-Path $PSScriptRoot 'bridge.exe'
if (!(Test-Path -LiteralPath $bridge)) {
    $bin = "$PSScriptRoot/../_build/native/release/build/cmd"
    $bridge = "$bin/bridge/bridge.exe"
    $cli = "$bin/moonuia/moonuia.exe"
}
[xml]$markup = [IO.File]::ReadAllText("$PSScriptRoot/Studio.xaml",$utf)
$ui = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($markup))
foreach ($element in $markup.SelectNodes('//*[@Name]')) {
    Set-Variable -Name $element.Name -Value $ui.FindName($element.Name)
}
$actions = [Collections.ArrayList]::new()
$nodes = [Collections.ArrayList]::new()
$labels = @{invoke='调用'; click='单击'; wait='等待'; value='输入'; select='选择'; on='勾选'; off='取消勾选'; focus='聚焦'; toggle='切换'}
$rec = $null
$target = $null
$ok = $false
function Show-Status([string]$message) {
    $Status.Text = $message
    $Status.ToolTip = $message
}
function New-Worker([string]$file,[string]$options) {
    $info = [Diagnostics.ProcessStartInfo]::new($file,$options)
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.StandardOutputEncoding = $utf
    [Diagnostics.Process]::Start($info)
}
function Invoke-Worker([string]$file,[string]$options,[string]$payload='') {
    $p = New-Worker $file $options
    try {
        $result = $p.StandardOutput.ReadToEndAsync()
        if ($payload) {
            $bytes = $utf.GetBytes($payload)
            $p.StandardInput.BaseStream.Write($bytes,0,$bytes.Length)
        }
        $p.StandardInput.Close()
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $ui.IsEnabled = $false
        try {
            while (!$p.WaitForExit(16)) {
                if ($clock.Elapsed.TotalSeconds -gt 15) { throw '应用响应超时，请刷新后重试。' }
                $ui.Dispatcher.Invoke([action]{},[Windows.Threading.DispatcherPriority]::Background)
            }
        } finally { $ui.IsEnabled = $true }
        $data = $result.Result | ConvertFrom-Json
        if ($data -isnot [array] -and $data.error) { throw $data.error }
        if ($p.ExitCode) { throw "工作进程异常退出 $($p.ExitCode)" }
        return $data
    } finally {
        if (!$p.HasExited) { $p.Kill() }
        $p.Dispose()
    }
}
function Update-Actions {
    $Steps.Items.Clear()
    foreach ($item in $actions) {
        $key = if ($item.id) { "#$($item.id)" } else { $item.name }
        [void]$Steps.Items.Add("$($Steps.Items.Count+1).   $($labels[$item.kind])   $key")
    }
    $Count.Text = "$($actions.Count) 个步骤"
    $Source.Clear()
    $Save.IsEnabled = $Copy.IsEnabled = $false
    if ($actions.Count -and !$rec) {
        $payload = @{title=$target.name;process=$target.process;steps=$actions.ToArray()} | ConvertTo-Json -Depth 6 -Compress
        $Source.Text = (Invoke-Worker $bridge generate $payload).source
        $Save.IsEnabled = $Copy.IsEnabled = $true
    }
}
function Reset-Inspector {
    $script:target = $null
    $Tree.Items.Clear()
    $nodes.Clear()
    $Details.Clear()
    $Value.Clear()
    $TreeTitle.Text = '控件树'
    $Record.IsEnabled = $Pick.IsEnabled = $Highlight.IsEnabled = $Append.IsEnabled = $false
}
function Update-Windows {
    $list = @(Invoke-Worker $cli list)
    $Windows.Items.Clear()
    foreach ($row in $list) {
        if (!$row.name -or !$row.process -or $row.processId -eq $PID -or $row.hwnd -eq '0') { continue }
        $row | Add-Member NoteProperty label "$($row.process)    $($row.name)"
        [void]$Windows.Items.Add($row)
        if ($row.hwnd -eq "$TestWindow") { $Windows.SelectedItem = $row }
    }
    if ($Windows.SelectedIndex -lt 0 -and $Windows.Items.Count) { $Windows.SelectedIndex=0 }
    Show-Status "找到 $($Windows.Items.Count) 个窗口。选择后点击「读取控件树」。"
}
function Add-Branch($parent,$node) {
    $entry = [Windows.Controls.TreeViewItem]::new()
    $entry.Tag = $node
    $entry.IsExpanded = $nodes.Count -lt 16
    $title = if ($node.password) { '[受保护]' } elseif ($node.name) { $node.name } else { $node.automationId }
    $entry.Header = "$($node.controlType)   $title" -replace '[\r\n]+',' '
    if (!$node.childrenComplete) { $entry.Header += '  …' }
    [void]$nodes.Add($entry)
    [void]$parent.Items.Add($entry)
    foreach ($child in $node.children) { Add-Branch $entry $child }
}
function Read-Tree {
    $selected = $Windows.SelectedItem
    if (!$selected) { throw '请先选择窗口。' }
    $data = Invoke-Worker $cli "dump --hwnd $($selected.hwnd) --depth 18 --limit 800"
    if ($data.processId -ne $selected.processId) { throw '窗口已失效，请刷新。' }
    if ($actions.Count -and ($selected.hwnd -ne $target.hwnd -or $data.name -cne $target.name)) {
        throw '目标已改变，请先导出或清空原步骤。'
    }
    Reset-Inspector
    $script:target = $selected
    $target.name = $data.name
    Add-Branch $Tree $data
    $TreeTitle.Text = "控件树   ·   $($nodes.Count)"
    $Record.IsEnabled = $Pick.IsEnabled = $true
    $nodes[0].IsSelected = $true
    Show-Status "已读取 $($target.process)  ·  PID $($target.processId)  ·  … 表示部分子项未加载。"
}
function Select-Entry($entry) {
    $p = $entry.Parent
    while ($p -is [Windows.Controls.TreeViewItem]) { $p.IsExpanded = $true; $p=$p.Parent }
    $entry.IsSelected = $true
    $entry.BringIntoView()
}
function Find-Entry {
    if (!$nodes.Count) { return }
    $index = $nodes.IndexOf($Tree.SelectedItem)
    for ($i=1;$i -le $nodes.Count;$i++) {
        $entry = $nodes[($index+$i)%$nodes.Count]
        if ("$($entry.Header) $($entry.Tag.automationId)".IndexOf($Query.Text,[StringComparison]::OrdinalIgnoreCase) -ge 0) {
            Select-Entry $entry
            return
        }
    }
    Show-Status '当前控件树中没有匹配项。'
}
function Show-Details {
    $node = $Tree.SelectedItem.Tag
    if (!$node) { return }
    $Highlight.IsEnabled = !$node.offscreen -and $node.rect[2] -gt 0 -and $node.rect[3] -gt 0
    $Append.IsEnabled = !$rec -and !$node.password -and $Tree.SelectedItem -ne $nodes[0] -and [bool]($node.name -or $node.automationId)
    $Details.Text = @(
        "类型    $($node.controlType)  /  $($node.controlTypeId)"
        "名称    $($node.name)"
        "AutomationId    $($node.automationId)"
        "类名    $($node.className)"
        "框架    $($node.frameworkId)"
        "坐标与尺寸    $($node.rect -join ', ')"
        "进程    $($node.processId)"
        "HWND    $($node.hwnd)"
        "可用    $($node.enabled)"
        "屏幕外    $($node.offscreen)"
        "密码    $($node.password)"
        "RuntimeId    $($node.runtimeId -join '.')"
    ) -join [Environment]::NewLine
}
function Show-Highlight {
    $r = $Tree.SelectedItem.Tag.rect
    if (!$Highlight.IsEnabled) { return }
    $overlay = [Windows.Window]::new()
    $overlay.WindowStyle = 'None'
    $overlay.AllowsTransparency = $true
    $overlay.Background = 'Transparent'
    $overlay.ShowActivated = $false
    $overlay.ShowInTaskbar = $false
    $overlay.Topmost = $true
    $frame = [Windows.Controls.Border]::new()
    $frame.BorderBrush = '#FF3866'
    $frame.BorderThickness = '3'
    $overlay.Content = $frame
    $overlay.Show()
    $h = [Windows.Interop.WindowInteropHelper]::new($overlay).Handle
    [void][ScreenPoint]::SetWindowPos($h,[intptr](-1),$r[0],$r[1],$r[2],$r[3],16)
    $delay = [Windows.Threading.DispatcherTimer]::new()
    $delay.Interval = [TimeSpan]::FromMilliseconds(1200)
    $delay.Add_Tick({ $delay.Stop(); $overlay.Close() }.GetNewClosure())
    $delay.Start()
}
function Add-Action {
    $node = $Tree.SelectedItem.Tag
    if (!$Append.IsEnabled -or $actions.Count -ge 500) { throw '请选中有效控件，最多 500 步。' }
    $same = @($nodes | Where-Object { $_.Tag.controlTypeId -eq $node.controlTypeId -and $_.Tag.automationId -ceq $node.automationId })
    $name = if ($node.automationId -and $same.Count -eq 1) { '' } else { $node.name }
    if (!$node.automationId -or $same.Count -gt 1) {
        if ($node.controlType -eq 'Edit') { throw '文本框需要唯一的 AutomationId，以免把输入内容写入定位条件。' }
        if (!$name -or @($same | Where-Object { $_.Tag.name -ceq $name }).Count -gt 1) { throw '控件定位不唯一，请选择其他控件。' }
    }
    $kind = $Action.SelectedItem.Tag
    $text = if ($kind -eq 'value') { $Value.Text } else { '' }
    [void]$actions.Add(@{kind=$kind;id=$node.automationId;control=$node.controlTypeId;name=$name;value=$text})
    $Value.Clear()
    Update-Actions
    Show-Status '已添加步骤。请在运行前核对代码及控件支持的操作。'
}
function Move-Action([int]$delta) {
    $i = $Steps.SelectedIndex
    if ($i -lt 0 -or ($i+$delta) -lt 0 -or ($i+$delta) -ge $actions.Count) { return }
    $item = $actions[$i]
    $actions.RemoveAt($i)
    if ($delta) { $actions.Insert(($i+$delta),$item) }
    Update-Actions
    $Steps.SelectedIndex = [Math]::Min($actions.Count-1,($i+$delta))
}
function Set-Recording([bool]$active) {
    foreach ($control in $Windows,$Inspect,$Refresh,$Clear,$Record,$Values,$Up,$Down,$Remove) {
        $control.IsEnabled = !$active
    }
    $Stop.IsEnabled = $active
    if ($active) { $Append.IsEnabled = $false } else { Show-Details }
}
function Start-Recording {
    if (!$target -or $rec) { return }
    $mode = if ($Values.IsChecked) { 'values' } else { 'private' }
    $script:before = $actions.Count
    $script:rec = New-Worker $bridge "record $($target.hwnd) $($target.processId) $mode"
    $script:line = $rec.StandardOutput.ReadLineAsync()
    $script:deadline = [datetime]::UtcNow.AddSeconds(12)
    Set-Recording $true
    Update-Actions
    $Hint.Text = '正在连接目标，请等待录制就绪。'
    $timer.Start()
}
function Stop-Recording {
    if ($rec) {
        $Stop.IsEnabled = $false
        $rec.StandardInput.Close()
        $script:deadline = [datetime]::UtcNow.AddSeconds(10)
    }
}
function Finish-Recording {
    $timer.Stop()
    if ($rec) {
        if (!$rec.HasExited -and !$rec.WaitForExit(800)) { $rec.Kill() }
        $rec.Dispose()
        $script:rec = $null
    }
    Set-Recording $false
    Update-Actions
}
function Read-Events {
    if (!$line.IsCompleted) {
        if ([datetime]::UtcNow -gt $deadline) { throw '录制连接超时。' }
        return
    }
    if (!$line.Result) { throw '录制连接断开。' }
    $row = $line.Result | ConvertFrom-Json
    if ($row.error) { throw $row.error }
    if ($row.ready) {
        if ($row.title -cne $target.name -or $row.process -ine $target.process) { throw '目标已改变，请重新读取。' }
        if ($Stop.IsEnabled) { $script:deadline = [datetime]::MaxValue }
        $Hint.Text = '●  录制中，请在目标窗口操作，完成后点停止。'
        if ($TestWindow) {
            Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
            $root = [Windows.Automation.AutomationElement]::FromHandle([intptr]$TestWindow)
            $filter = [Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::AutomationIdProperty,'apply')
            $root.FindFirst([Windows.Automation.TreeScope]::Descendants,$filter).GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
            $script:deadline = [datetime]::UtcNow.AddSeconds(10)
        }
    } else {
        if ($before + $row.steps.Count -gt 500) { throw '超过 500 步，请分段录制。' }
        while ($actions.Count -gt $before) { $actions.RemoveAt($before) }
        foreach ($step in $row.steps) { [void]$actions.Add($step) }
        Update-Actions
        Show-Status "录制 $($row.steps.Count) 步   ·   跳过 $($row.skipped) 个事件   ·   队列丢弃 $($row.dropped) 个事件。请核对后导出。"
        if ($row.done) {
            $Hint.Text = '录制已停止。请核对步骤与代码。'
            Finish-Recording
            if ($TestWindow) { Test-Export }
            return
        }
        if ($TestWindow) { Stop-Recording }
    }
    $script:line = $rec.StandardOutput.ReadLineAsync()
}
function Export-Project([string]$folder) {
    if (!$Source.Text -or $rec) { throw '请先生成代码。' }
    $out = New-Item -Path $folder -ItemType Directory
    [IO.File]::WriteAllText("$out/moon.mod",@'
name = "local/replay"
version = "0.1.0"
preferred_target = "native"
import { "shop1111/moonuia@0.3.0", }
'@,$utf)
    $main = New-Item -Path "$out/main" -ItemType Directory
    [IO.File]::WriteAllText("$main/moon.pkg",@'
import { "shop1111/moonuia/uia" @uia }
pkgtype(kind: "executable")
'@,$utf)
    [IO.File]::WriteAllText("$main/main.mbt",$Source.Text,$utf)
    Show-Status "已导出到 $folder 。检查代码后进入项目目录，运行 moon run main。"
}
function Test-Export {
    if ($actions.Count -ne 2 -or $Source.Text -notmatch 'target2.invoke' -or $Source.Text -match 'fixture-secret') { throw 'GUI recording mismatch' }
    $folder = "$TestRoot/studio-export-$TestWindow"
    Export-Project $folder
    Show-Status '已导出 MoonBit 项目。检查脚本后，在项目目录运行 moon run main。'
    $ui.UpdateLayout()
    $image = [Windows.Media.Imaging.RenderTargetBitmap]::new([int]$ui.ActualWidth,[int]$ui.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32)
    $image.Render($ui.Content)
    $enc = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($image))
    $out = [IO.File]::Create("$TestRoot/studio-test.png")
    try { $enc.Save($out) } finally { $out.Dispose() }
    $script:ok = $true
    $ui.Close()
}
function Invoke-UiAction([scriptblock]$command) {
    try { & $command } catch {
        Show-Status $_.Exception.Message
        if ($TestWindow) { [Console]::Error.WriteLine($_.ToString()+$_.ScriptStackTrace); $ui.Close() }
    }
}
$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(40)
$timer.Add_Tick({ Invoke-UiAction {
    try { Read-Events } catch {
        $Hint.Text = '录制中断，请检查步骤。'
        Finish-Recording
        throw
    }
} })
$picker = [Windows.Threading.DispatcherTimer]::new()
$picker.Interval = [TimeSpan]::FromSeconds(3)
$picker.Add_Tick({ Invoke-UiAction {
    $picker.Stop()
    try { $hit = Invoke-Worker $bridge pick } finally { $ui.WindowState = 'Normal' }
    $match = $null
    foreach ($id in $hit.ids) {
        if (!$id.Count) { continue }
        $match = $nodes | Where-Object { ($_.Tag.runtimeId -join '.') -eq ($id -join '.') } | Select-Object -First 1
        if ($match) { break }
    }
    if (!$match) { throw '鼠标不在已读取的控件区域。请刷新控件树。' }
    Select-Entry $match
    Show-Highlight
    Show-Status '已按鼠标位置选中控件或最近的可见祖先。'
} })
$Pick.Add_Click({ $ui.WindowState = 'Minimized'; $picker.Start() })
$Refresh.Add_Click({ Invoke-UiAction { Update-Windows } })
$Inspect.Add_Click({ Invoke-UiAction { Read-Tree } })
$Windows.Add_SelectionChanged({
    if (!$actions.Count) { Reset-Inspector }
    elseif ($target -and $Windows.SelectedItem.hwnd -ne $target.hwnd) {
        $Record.IsEnabled = $false
        Show-Status '步骤仍属于原窗口。请先导出或清空，再切换目标。'
    }
})
$Tree.Add_SelectedItemChanged({ Invoke-UiAction { Show-Details } })
$Action.Add_SelectionChanged({ $Value.IsEnabled = $Action.SelectedItem.Tag -eq 'value' })
$Search.Add_Click({ Invoke-UiAction { Find-Entry } })
$Query.Add_KeyDown({ if ($_.Key -eq 'Return') { Invoke-UiAction { Find-Entry } } })
$Highlight.Add_Click({ Invoke-UiAction { Show-Highlight } })
$Append.Add_Click({ Invoke-UiAction { Add-Action } })
$Up.Add_Click({ Invoke-UiAction { Move-Action -1 } })
$Down.Add_Click({ Invoke-UiAction { Move-Action 1 } })
$Remove.Add_Click({ Invoke-UiAction { Move-Action 0 } })
$Clear.Add_Click({ Invoke-UiAction {
    $actions.Clear()
    Update-Actions
    if ($Windows.SelectedItem.hwnd -ne $target.hwnd) { Reset-Inspector }
} })
$Record.Add_Click({ Invoke-UiAction { Start-Recording } })
$Stop.Add_Click({ Invoke-UiAction { Stop-Recording } })
$Copy.Add_Click({ Invoke-UiAction { [Windows.Clipboard]::SetText($Source.Text); Show-Status '已复制 MoonBit 脚本。' } })
$Save.Add_Click({ Invoke-UiAction {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = [Windows.Forms.FolderBrowserDialog]::new()
    $dialog.Description = '选择项目父目录，将创建新的 replay 子目录'
    try {
        if ($dialog.ShowDialog() -eq 'OK') {
            Export-Project (Join-Path $dialog.SelectedPath ("replay-"+(Get-Date -Format 'yyyyMMdd-HHmmss')))
        }
    } finally { $dialog.Dispose() }
} })
$ui.Add_ContentRendered({ Invoke-UiAction {
    Reset-Inspector
    Update-Actions
    Update-Windows
    if ($TestWindow) {
        Read-Tree
        $Query.Text = 'editor'
        Find-Entry
        if ($Tree.SelectedItem.Tag.automationId -ne 'editor') { throw 'GUI search failed' }
        Show-Highlight
        Add-Action
        Start-Recording
    }
} })
$ui.Add_Closed({
    $timer.Stop()
    $picker.Stop()
    if ($rec) {
        $rec.StandardInput.Close()
        if (!$rec.WaitForExit(1500)) { $rec.Kill() }
        $rec.Dispose()
    }
})
[void]$ui.ShowDialog()
if ($TestWindow) {
    if (!$ok) { exit 1 }
    Write-Output 'PASS Studio inspect, search, highlight, append, record, preview and project export'
}

