param([switch]$WithGui, [switch]$Registry, [string]$Bundle)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$token = "replay" + [guid]::NewGuid().ToString('N')
$ready = Join-Path ([IO.Path]::GetTempPath()) "$token.txt"
$utf = [Text.UTF8Encoding]::new($false)
function Read-Record($reader) {
    $task = $reader.ReadLineAsync()
    if (!$task.Wait(15000) -or !$task.Result) { throw 'Recorder timed out or disconnected' }
    $message = $task.Result | ConvertFrom-Json
    if ($message.error) { throw $message.error }
    return $message
}
function Get-TargetControl([string]$id) {
    $filter = [Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::AutomationIdProperty,$id)
    $root.FindFirst([Windows.Automation.TreeScope]::Descendants,$filter)
}
function Start-Bridge([string]$options) {
    $si = [Diagnostics.ProcessStartInfo]::new($bridge,$options)
    $si.UseShellExecute = $false
    $si.CreateNoWindow = $true
    $si.RedirectStandardInput = $true
    $si.RedirectStandardOutput = $true
    $si.StandardOutputEncoding = $utf
    return [Diagnostics.Process]::Start($si)
}
try {
    $bridge = if ($Bundle) { (Resolve-Path "$Bundle/bridge.exe").Path } else { (Resolve-Path '_build/native/release/build/cmd/bridge/bridge.exe').Path }
    $script = (Resolve-Path 'fixtures/window.ps1').Path
    $fixture = Start-Process powershell.exe -ArgumentList "-NoProfile -STA -File ""$script"" -Ready ""$ready""" -WindowStyle Hidden -PassThru
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (!(Test-Path -LiteralPath $ready) -or !(Get-Item -LiteralPath $ready).Length) {
        if ($fixture.HasExited -or $timer.Elapsed.TotalSeconds -gt 25) { throw 'Fixture startup failed' }
        Start-Sleep -Milliseconds 100
    }
    $hwnd = [long][IO.File]::ReadAllText($ready)
    $root = [Windows.Automation.AutomationElement]::FromHandle([intptr]$hwnd)
    $edit = (Get-TargetControl editor).GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern)
    $box = (Get-TargetControl notify).GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern)
    $apply = (Get-TargetControl apply).GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern)
    $text = '中文 " \{literal} 🎯'
    foreach ($mode in 'private','values') {
        $rec = Start-Bridge "record $hwnd $($fixture.Id) $mode"
        $header = Read-Record $rec.StandardOutput
        if (!$header.ready) { throw 'Not armed' }
        $edit.SetValue('draft')
        $edit.SetValue($text)
        Start-Sleep -Milliseconds 180
        $box.Toggle()
        Start-Sleep -Milliseconds 180
        $apply.Invoke()
        Start-Sleep -Milliseconds 400
        $rec.StandardInput.Close()
        do { $end = Read-Record $rec.StandardOutput } until ($end.done)
        if (!$rec.WaitForExit(5000) -or $rec.ExitCode) { throw 'Recorder did not exit' }
        $expected = if ($mode -eq 'private') { 'on,invoke' } else { 'value,on,invoke' }
        if (($end.steps.kind -join ',') -ne $expected -or [long]$end.dropped -or ($end | ConvertTo-Json -Depth 5) -match 'fixture-secret') {
            throw "Unexpected recording $($end | ConvertTo-Json -Depth 5)"
        }
        $box.Toggle()
        $edit.SetValue('reset')
        Write-Output "PASS $mode recording, ordered $expected"
    }
    $gen = Start-Bridge 'generate'
    $payload = @{title=$header.title;process=$header.process;steps=@($end.steps)} | ConvertTo-Json -Depth 6 -Compress
    $raw = $utf.GetBytes(([string][char]0xFEFF) + $payload)
    $gen.StandardInput.BaseStream.Write($raw,0,$raw.Length)
    $gen.StandardInput.Close()
    $code = (Read-Record $gen.StandardOutput).source
    if (!$gen.WaitForExit(3000) -or $gen.ExitCode) { throw 'Generation failed' }
    $dir = New-Item -ItemType Directory -Path "cmd/$token"
    [IO.File]::WriteAllText("$dir/main.mbt",$code,$utf)
    [IO.File]::WriteAllText("$dir/moon.pkg","import { ""shop1111/moonuia/uia"" }" + [Environment]::NewLine + 'pkgtype(kind: "executable")',$utf)
    moon run "cmd/$token"
    if ($LASTEXITCODE -or $edit.Current.Value -cne $text -or $box.Current.ToggleState -ne 'On') { throw 'Replay failed' }
    Write-Output 'PASS compiled and replayed generated MoonBit, escaped Unicode and interpolation'
    if ($WithGui -or $Registry) {
        $studio = if ($Bundle) { "$Bundle/Studio.ps1" } else { './tools/Studio.ps1' }
        $output = (Resolve-Path _build).Path
        powershell.exe -NoProfile -STA -File $studio -TestWindow $hwnd -TestRoot $output
        if ($LASTEXITCODE) { throw 'GUI failed' }
        if ($Registry) {
            $project = "$output/studio-export-$hwnd"
            moon -C $project check --deny-warn
            if ($LASTEXITCODE) { throw 'Registry check failed' }
            moon -C $project run main
            if ($LASTEXITCODE) { throw 'Registry replay failed' }
            Write-Output "PASS Registry replay $project"
        }
    }
} finally {
    foreach ($p in $rec,$gen) { if ($p -and !$p.HasExited) { $p.Kill() } }
    if ($fixture -and !$fixture.HasExited) { [void]$fixture.CloseMainWindow() }
    if ($dir) {
        foreach ($file in 'main.mbt','moon.pkg') { if (Test-Path -LiteralPath "$dir/$file") { Remove-Item -LiteralPath "$dir/$file" } }
        [IO.Directory]::Delete($dir.FullName)
    }
    if (Test-Path -LiteralPath $ready) { Remove-Item -LiteralPath $ready }
    Pop-Location
}
