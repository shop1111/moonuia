param([int]$Cycles=10, [string]$QtExe,  [string[]]$Apps=@('chrome','edge','code','charmap','word','excel','fixture'))
$ErrorActionPreference = 'Stop'
$base = (Resolve-Path "$PSScriptRoot/..").Path
$probe = (Resolve-Path "$base/_build/native/release/build/cmd/compat/compat.exe").Path
$session = [guid]::NewGuid().ToString('N')
$work = New-Item -ItemType Directory -Path "$base/_build/compat-$session"
$html = "$work/test.html"
[IO.File]::WriteAllText($html,"<title>$session</title><button id=action onclick=""document.getElementById('result').textContent='Moonuia Done'"">Moonuia Test</button><span id=result>Ready</span>")
$url = [uri]::new([IO.Path]::GetFullPath($html)).AbsoluteUri
$failed = @()
foreach ($app in $Apps) {
    $mode = 'inspect'
    $target = $null
    $started = $null
    $office = $null
    $doc = $null
    $handle = 0
    try {
        switch ($app) {
            'chrome' { $exe = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"; $mode='web' }
            'edge' { $exe = [Environment]::GetFolderPath('ProgramFilesX86') + '\Microsoft\Edge\Application\msedge.exe'; $mode='web' }
            'code' { $exe = Join-Path (Split-Path -Parent (Split-Path -Parent (Get-Command code.cmd).Source)) 'Code.exe'; $mode='code' }
            'qt' { $exe = $QtExe; $options = @() }
            'charmap' { $exe = "$env:SystemRoot\System32\charmap.exe"; $options = @() }
            { $_ -in 'fixture','scale100','scale125','scale150','scale200' } {
                $zoom = 100
                $mode='fixture'
                if ($app.StartsWith('scale')) { $zoom = [int]$app.Substring(5); $mode='scale' }
                $signal = "$work/$app.txt"
                $exe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
                $options = @('-NoProfile','-STA','-File',"""$base/fixtures/window.ps1""",'-Ready',"""$signal""",'-WatchdogMinutes','15','-Zoom',"$zoom",'-WriteBounds')
            }
            { $_ -in 'word','excel' } {
                $name = if ($app -eq 'word') { 'WINWORD' } else { 'EXCEL' }
                $old = @(Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object Id)
                $office = New-Object -ComObject "$app.Application"
                $office.Visible = $true
                if ($app -eq 'word') {
                    $doc = $office.Documents.Add()
                    $handle = $doc.ActiveWindow.Hwnd
                } else {
                    $doc = $office.Workbooks.Add()
                    $handle = $office.Hwnd
                }
                $target = Get-Process -Name $name | Where-Object { $_.MainWindowHandle -eq $handle -and $_.Id -notin $old }
                if (!$target) { throw 'Could not isolate Office instance' }
            }
            default { throw 'Unknown test application' }
        }
        if (!$office) {
            if ($mode -in 'web','code') {
                $options = @("--user-data-dir=""$work/$app""",'--no-first-run','--no-default-browser-check','--disable-background-networking','--disable-background-mode','--disable-sync','--force-renderer-accessibility','--disable-extensions')
                if ($mode -eq 'web') { $options += "--app=$url" }
                else { $options += @('--new-window',"""$html""") }
            }
            if (!(Test-Path -LiteralPath $exe)) { throw 'Application unavailable' }
            $start = @{FilePath=$exe; WindowStyle=$(if ($mode -in 'fixture','scale') {'Hidden'} else {'Normal'}); PassThru=$true}
            if ($options.Count) { $start.ArgumentList=$options }
            $started = Start-Process @start
            $timer = [Diagnostics.Stopwatch]::StartNew()
            do {
                Start-Sleep -Milliseconds 300
                $started.Refresh()
                $target = $started
                $handle = $target.MainWindowHandle.ToInt64()
                if ($mode -in 'fixture','scale') {
                    $handle = if (Test-Path -LiteralPath $signal) { [long][IO.File]::ReadAllText($signal) } else { 0 }
                }
                if ($timer.Elapsed.TotalSeconds -gt 25) { throw 'Window not ready' }
            } until ($handle)
        }
        Start-Sleep -Milliseconds 1300
        $extra = if ($mode -eq 'scale') { [IO.File]::ReadAllText("$signal.bounds") } else { '-' }
        & $probe $handle $target.Id $Cycles $mode $extra
        if ($LASTEXITCODE) { throw "Probe exit $LASTEXITCODE" }
    } catch {
        Write-Warning "$app $($_.Exception.Message)"
        $failed += $app
    } finally {
        if ($doc) { $doc.Close($false) }
        if ($office -and $target) { $office.Quit() }
        if ($started -and !$started.HasExited) {
            [void]$started.CloseMainWindow()
            if (!$started.WaitForExit(4000) -and $mode -in 'fixture','scale') { $started.Kill() }
        }
    }
}
if ($failed.Count) { throw "Failed tests $failed" }
