param([switch]$Release)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
$ready = Join-Path ([IO.Path]::GetTempPath()) ("moonuia-" + [guid]::NewGuid() + ".txt")
$fixture = $null
try {
    $mode = if ($Release) { 'release' } else { 'debug' }
    $flags = @()
    if ($Release) { $flags += '--release' }
    moon build @flags
    if ($LASTEXITCODE) { throw 'Build failed' }
    $script = (Resolve-Path 'fixtures/window.ps1').Path
    $fixture = Start-Process powershell.exe -ArgumentList "-NoProfile -STA -File ""$script"" -Ready ""$ready""" -WindowStyle Hidden -PassThru
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (!(Test-Path -LiteralPath $ready) -or !(Get-Item -LiteralPath $ready).Length) {
        if ($fixture.HasExited -or $timer.Elapsed.TotalSeconds -gt 25) { throw 'Fixture startup failed' }
        Start-Sleep -Milliseconds 100
    }
    $hwnd = [long][IO.File]::ReadAllText($ready)
    $bin = "_build/native/$mode/build/cmd"
    $cli = "$bin/moonuia/moonuia.exe"
    $rows = & $cli list --pid $fixture.Id | ConvertFrom-Json
    if ($LASTEXITCODE -or $rows.hwnd -ne "$hwnd") { throw 'Unexpected window list' }
    $title = "moonuia fixture $($fixture.Id)"
    $dump = & $cli dump --title $title --process powershell.exe --depth 5
    $root = $dump | ConvertFrom-Json
    if ($LASTEXITCODE -or $root.name -ne $title -or !$root.childrenComplete -or
        $dump -notmatch '"automationId":"editor"' -or $dump -match 'fixture-secret') {
        throw "Invalid snapshot: $dump"
    }
    foreach ($view in 'control','raw','content') {
        $small = & $cli dump --hwnd $hwnd --limit 2 --view $view --redact
        $node = $small | ConvertFrom-Json
        if ($LASTEXITCODE -or $node.children.Count -ne 1 -or $node.childrenComplete -or
            $node.children[0].children.Count -or $small -match '"name":"[^"]') {
            throw "Bad node limit or redaction in $view"
        }
    }
    Write-Output 'PASS CLI list, selectors, snapshot traversal, node budget and redaction'
    & "$bin/verify/verify.exe" $fixture.Id $hwnd
    if ($LASTEXITCODE) { throw 'UIA integration failed' }
    if (!$fixture.WaitForExit(8000)) { throw 'WindowPattern.Close failed' }
} finally {
    if ($fixture -and !$fixture.HasExited) { [void]$fixture.CloseMainWindow() }
    if (Test-Path -LiteralPath $ready) { Remove-Item -LiteralPath $ready }
    Pop-Location
}
