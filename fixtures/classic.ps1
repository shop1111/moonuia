param([Parameter(Mandatory)][int]$RunId, [switch]$Child)
$ErrorActionPreference = 'Stop'
if (!$Child) {
    # The launcher exits. Only its child creates the top-level window.
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -STA -File ""$PSCommandPath"" -RunId $RunId -Child"
    exit
}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -Name Fixture -Namespace MoonUIA -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool ShowWindow(System.IntPtr hwnd, int cmd);
'@
$form = [Windows.Forms.Form]::new()
$form.Text = "moonuia classic $RunId"
# The console starts hidden. Explicitly show only the WinForms window.
$form.Add_Shown({ [void][MoonUIA.Fixture]::ShowWindow($form.Handle, 5) })
$editor = [Windows.Forms.TextBox]::new()
$editor.Text = 'original'
$editor.Dock = 'Top'
$button = [Windows.Forms.Button]::new()
$button.Text = 'Update'
$button.Dock = 'Bottom'
$button.Add_Click({ $editor.Text = 'updated' })
$form.Controls.AddRange(@($editor, $button))
$timer = [Windows.Forms.Timer]::new()
$timer.Interval = 30000
$timer.Add_Tick({ $form.Close() })
$timer.Start()
[void]$form.ShowDialog()
