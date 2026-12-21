# Reference dump with .NET System.Windows.Automation (managed UIA client),
# same walk as `probe tree`: ControlViewWalker, depth <= 3, from a window handle.
param([Parameter(Mandatory = $true)][long]$Hwnd, [int]$MaxDepth = 3)
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
$walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
function Node($e, $depth) {
  $c = $e.Current
  $r = $c.BoundingRectangle
  $kids = @()
  if ($depth -lt $MaxDepth) {
    $ch = $walker.GetFirstChild($e)
    while ($ch -ne $null) { $kids += ,(Node $ch ($depth + 1)); $ch = $walker.GetNextSibling($ch) }
  }
  [ordered]@{
    name = $c.Name
    controlType = $c.ControlType.ProgrammaticName -replace '^ControlType\.', ''
    automationId = $c.AutomationId
    className = $c.ClassName
    rect = @([double]$r.X, [double]$r.Y, [double]$r.Width, [double]$r.Height)
    runtimeId = @($e.GetRuntimeId())
    children = $kids
  }
}
$sw = [Diagnostics.Stopwatch]::StartNew()
$root = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$Hwnd)
$tree = Node $root 0
$sw.Stop()
[Console]::Error.WriteLine("ps walk ms: " + $sw.ElapsedMilliseconds)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$tree | ConvertTo-Json -Depth 20
