# Package the release executable and the notices for the native runtime.
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    moon build --release --target native cmd/moonuia cmd/bridge
    if ($LASTEXITCODE) { throw 'Release build failed' }
    $moonHome = if ($env:MOON_HOME) {
        $env:MOON_HOME
    } else {
        Split-Path -Parent (Split-Path -Parent (Get-Command moon.exe).Source)
    }
    $manifest = Get-Content -Encoding UTF8 -Raw -LiteralPath moon.mod
    if ($manifest -notmatch '(?m)^version\s*=\s*"([0-9]+\.[0-9]+\.[0-9]+)"') {
        throw 'Expected a numeric release version'
    }
    $name = "moonuia-$($Matches[1])-windows-x64"
    $stage = New-Item -Type Directory -Path "_build/$name" -Force
    $archive = "$($stage.FullName).zip"
    Copy-Item -LiteralPath '_build/native/release/build/cmd/moonuia/moonuia.exe','README.md','LICENSE' -Destination $stage.FullName
    Copy-Item -LiteralPath "$moonHome/lib/core/NOTICE" -Destination "$stage/NOTICE-MoonBit-core.txt"
    Copy-Item -LiteralPath "$moonHome/lib/core/LICENSE" -Destination "$stage/LICENSE-MoonBit-core.txt"
    Copy-Item -LiteralPath "$moonHome/CREDITS.md" -Destination "$stage/MoonBit-toolchain-credits.md"
    $runtime = Get-Content -Encoding UTF8 -Raw -LiteralPath "$moonHome/lib/runtime/runtime.c"
    if ($runtime -notmatch '(?s)^\s*(/\*.*?\*/)') { throw 'Runtime notice missing' }
    $notice = $Matches[1]
    if ($notice -notmatch 'Copyright') { throw 'Review runtime licensing' }
    Set-Content -Value $notice -Encoding UTF8 -LiteralPath "$stage/NOTICE-MoonBit-runtime.txt"
    $files = 'moonuia.exe','README.md','LICENSE','NOTICE-MoonBit-core.txt','LICENSE-MoonBit-core.txt','MoonBit-toolchain-credits.md','NOTICE-MoonBit-runtime.txt'
    Copy-Item -LiteralPath '_build/native/release/build/cmd/bridge/bridge.exe','tools/Studio.xaml','tools/Studio.ps1','tools/Studio.cmd' -Destination $stage.FullName
    Copy-Item -LiteralPath '.mooncakes/moonbitlang/async/LICENSE' -Destination "$stage/LICENSE-MoonBit-async.txt"
    $files += 'bridge.exe','Studio.xaml','Studio.ps1','Studio.cmd','LICENSE-MoonBit-async.txt'
    $paths = $files | ForEach-Object { Join-Path $stage.FullName $_ }
    Compress-Archive -LiteralPath $paths -DestinationPath $archive -Force
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash.ToLowerInvariant()
    "$hash  $name.zip" | Set-Content -Encoding ASCII -LiteralPath "$archive.sha256"
    Write-Output "$archive ($hash)"
} finally {
    Pop-Location
}
