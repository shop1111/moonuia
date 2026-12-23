///|
#derive(FromJson)
priv struct Token {
  text : String
  x : Int32
  y : Int32
  w : Int32
  h : Int32
}

///|
#derive(FromJson)
priv struct Output {
  text : String
  words : Array[Token]
}

///|
pub struct Word {
  text : String
  bounds : @uia.Region
}

///|
pub struct Recognition {
  text : String
  words : Array[Word]
}

///|
/// Local Windows OCR. Pass a BCP-47 tag or use the user's installed languages.
/// Feed pixels through a private pipe, never through a command line or temporary image.
pub async fn recognize(
  image : @uia.Screenshot,
  language~ : String = "",
) -> Recognition {
  let r = image.region
  if r.width > 10000 || r.height > 10000 || language.contains("\u0000") {
    raise @uia.InvalidArgument("invalid OCR size or language")
  }
  let system = @env.get_env_var("SystemRoot").unwrap_or("C:\\Windows")
  let command =
    #|$ErrorActionPreference = 'Stop'
    #|[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    #|Add-Type -AssemblyName System.Runtime.WindowsRuntime
    #|$ocr = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime]
    #|$bitmap = [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Foundation, ContentType=WindowsRuntime]
    #|$resultType = [Windows.Media.Ocr.OcrResult, Windows.Foundation, ContentType=WindowsRuntime]
    #|$lang = [Windows.Globalization.Language, Windows.Foundation, ContentType=WindowsRuntime]
    #|$engine = if ($env:MOONUIA_LANG) { $ocr::TryCreateFromLanguage($lang::new($env:MOONUIA_LANG)) } else { $ocr::TryCreateFromUserProfileLanguages() }
    #|if (!$engine) { throw 'No matching OCR language installed' }
    #|$bytes = [IO.MemoryStream]::new()
    #|[Console]::OpenStandardInput().CopyTo($bytes)
    #|$buffer = [System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions]::AsBuffer($bytes.ToArray())
    #|$img = $bitmap::CreateCopyFromBuffer($buffer, 87, [int]$env:MOONUIA_W, [int]$env:MOONUIA_H, 2)
    #|$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 -and $_.GetGenericArguments().Count -eq 1 } | Select-Object -First 1
    #|$task = $asTask.MakeGenericMethod($resultType).Invoke($null, @($engine.RecognizeAsync($img)))
    #|$data = $task.GetAwaiter().GetResult()
    #|$words = @(foreach ($line in $data.Lines) { foreach ($word in $line.Words) {
    #|  $b = $word.BoundingRect
    #|  @{text=$word.Text;x=[int]$b.X;y=[int]$b.Y;w=[int]$b.Width;h=[int]$b.Height}
    #|} })
    #|@{text=$data.Text;words=$words} | ConvertTo-Json -Depth 5 -Compress
  let (stdin, writer) = @process.write_to_process()
  let (code, stdout, stderr) = @async.with_task_group(group => {
    group.spawn_bg(() => {
      defer writer.close()
      writer.write(image.bgra)
    })
    @process.collect_output(
      system + "\\System32\\WindowsPowerShell\\v1.0\\powershell.exe",
      ["-NoProfile", "-NonInteractive", "-Command", command],
      stdin~,
      no_console_window=true,
      extra_env={
        "MOONUIA_W": r.width.to_string(),
        "MOONUIA_H": r.height.to_string(),
        "MOONUIA_LANG": language,
      },
    )
  })
  if code != 0 {
    fail(stderr.text())
  }
  let data : Output = @json.from_json(stdout.json())
  {
    text: data.text,
    words: data.words.map(t => {
      text: t.text,
      bounds: { x: r.x + t.x, y: r.y + t.y, width: t.w, height: t.h, },
    }),
  }
}
