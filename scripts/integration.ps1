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
    & "$bin/verify/verify.exe" $fixture.Id $hwnd
    if ($LASTEXITCODE) { throw 'UIA integration failed' }
    if (!$fixture.WaitForExit(8000)) { throw 'WindowPattern.Close failed' }
} finally {
    if ($fixture -and !$fixture.HasExited) { [void]$fixture.CloseMainWindow() }
    if (Test-Path -LiteralPath $ready) { Remove-Item -LiteralPath $ready }
    Pop-Location
}
