param([switch]$Release, [string]$TargetDir = '_build')
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
$ready = Join-Path ([IO.Path]::GetTempPath()) ("moonuia-" + [guid]::NewGuid() + ".txt")
$fixture = $null
$png = "$ready.png"
try {
    $mode = if ($Release) { 'release' } else { 'debug' }
    $flags = @('--target-dir', $TargetDir)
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
    $bin = "$TargetDir/native/$mode/build/cmd"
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
    $capture = & $cli capture --hwnd $hwnd --out $png | ConvertFrom-Json
    if ($LASTEXITCODE) { throw "Capture failed $capture" }
    Add-Type -AssemblyName System.Drawing
    $bitmap = [Drawing.Bitmap]::new($png)
    try {
        if ($bitmap.Width -ne $root.rect[2] -or $bitmap.Height -ne $root.rect[3] -or
            $capture.width -ne $bitmap.Width -or $capture.height -ne $bitmap.Height) { throw 'PNG size mismatch' }
        $swatch = $root.children | Where-Object automationId -eq 'swatch'
        if (!$swatch) { throw 'Missing swatch in tree' }
        $x = $swatch.rect[0] - $root.rect[0] + [int]($swatch.rect[2]/2)
        $y = $swatch.rect[1] - $root.rect[1] + [int]($swatch.rect[3]/2)
        $color = $bitmap.GetPixel($x,$y)
        if ($color.R -ne 35 -or $color.G -ne 104 -or $color.B -ne 171) { throw "PNG pixel mismatch $color" }
    } finally { $bitmap.Dispose() }
    $digest = (Get-FileHash -LiteralPath $png).Hash
    $duplicate = & $cli capture --hwnd $hwnd --out $png | ConvertFrom-Json
    if ($LASTEXITCODE -ne 1 -or !$duplicate.error -or (Get-FileHash -LiteralPath $png).Hash -ne $digest) {
        throw 'Existing PNG was not preserved'
    }
    Write-Output 'PASS decoded PNG dimensions, RGB sample and no overwrite'
    & "$bin/verify/verify.exe" $fixture.Id $hwnd
    if ($LASTEXITCODE) { throw 'UIA integration failed' }
    if (!$fixture.WaitForExit(8000)) { throw 'WindowPattern.Close failed' }
} finally {
    if (Test-Path -LiteralPath $png) { Remove-Item -LiteralPath $png }
    if ($fixture -and !$fixture.HasExited) { [void]$fixture.CloseMainWindow() }
    if (Test-Path -LiteralPath $ready) { Remove-Item -LiteralPath $ready }
    Pop-Location
}
