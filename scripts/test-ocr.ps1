$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$bmp = [Drawing.Bitmap]::new(640,100)
$g = [Drawing.Graphics]::FromImage($bmp)
$font = [Drawing.Font]::new('Arial',40,[Drawing.FontStyle]::Bold)
$file = Join-Path ([IO.Path]::GetTempPath()) ("moonuia-"+[guid]::NewGuid()+".bgra")
try {
    $g.Clear([Drawing.Color]::White)
    $g.DrawString('MOONBIT 2026',$font,[Drawing.Brushes]::Black,5,10)
    $bits = $bmp.LockBits([Drawing.Rectangle]::new(0,0,640,100),'ReadOnly','Format32bppArgb')
    $bytes = [byte[]]::new(640*100*4)
    [Runtime.InteropServices.Marshal]::Copy($bits.Scan0,$bytes,0,$bytes.Length)
    $bmp.UnlockBits($bits)
    [IO.File]::WriteAllBytes($file,$bytes)
    moon run examples/ocr -- $file
    if ($LASTEXITCODE) { throw 'OCR failed' }
} finally {
    $font.Dispose()
    $g.Dispose()
    $bmp.Dispose()
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
}
