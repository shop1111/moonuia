param([Parameter(Mandatory)][string]$Ready, [int]$WatchdogMinutes=2, [int]$Zoom=100, [switch]$WriteBounds)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
[xml]$markup = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="moonuia fixture $PID" Width="380" Height="530"
        WindowStartupLocation="CenterScreen" Topmost="True">
  <StackPanel Name="panel" Margin="15">
    <TextBox Name="editor" AutomationProperties.AutomationId="editor" AutomationProperties.Name="Message" Text="hello"/>
    <PasswordBox AutomationProperties.AutomationId="secret" Password="fixture-secret"/>
    <CheckBox AutomationProperties.AutomationId="notify" Content="Notify"/>
    <ListBox Name="choices" SelectionMode="Multiple" Height="66">
      <ListBoxItem AutomationProperties.AutomationId="first" Content="Alpha"/>
      <ListBoxItem AutomationProperties.AutomationId="second" Content="Beta"/>
    </ListBox>
    <ComboBox AutomationProperties.AutomationId="options"><ComboBoxItem Content="Blue"/></ComboBox>
    <Slider AutomationProperties.AutomationId="amount" Minimum="0" Maximum="100" Value="15"/>
    <Button Name="apply" Content="Apply"/>
    <Button Content="Apply" IsEnabled="False"/>
    <TextBlock Name="result" Text="Waiting"/>
    <Button Name="change" Content="Add child"/>
    <TextBlock Name="swatch" Height="32" Background="#2368AB" Text="Capture test"/>
    <TextBlock Name="pointer" Text="Ready"/>
    <DataGrid Name="orders" AutoGenerateColumns="True" IsReadOnly="True" Height="92"
              CanUserAddRows="False" HeadersVisibility="Column"/>
  </StackPanel>
</Window>
"@
$window = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($markup))
$result = $window.FindName('result')
$panel = $window.FindName('panel')
if ($Zoom -ne 100) {
    $window.FindName('editor').LayoutTransform = [Windows.Media.ScaleTransform]::new($Zoom/100.0,$Zoom/100.0)
}
$choices = $window.FindName('choices')
foreach ($n in 3..14) { [void]$choices.Items.Add("Choice $n") }
$table = [Data.DataTable]::new()
[void]$table.Columns.Add('Product')
[void]$table.Columns.Add('Count')
[void]$table.Rows.Add('Pencil','4')
[void]$table.Rows.Add('Notebook','6')
$window.FindName('orders').ItemsSource = $table.DefaultView
$swatch = $window.FindName('swatch')
$pointer = $window.FindName('pointer')
$swatch.Add_MouseDown({
    param($sender,$eventArgs)
    if ($eventArgs.ChangedButton -ne 'Left') { $pointer.Text = $eventArgs.ChangedButton.ToString() }
})
$swatch.Add_MouseWheel({ param($sender,$eventArgs) $pointer.Text = "Wheel $($eventArgs.Delta)" })
$swatch.Add_MouseLeftButtonDown({
    param($sender,$eventArgs)
    $script:mouseStart = $eventArgs.GetPosition($sender).X
    if ($eventArgs.ClickCount -eq 2) { $pointer.Text = 'Double click' }
})
$swatch.Add_MouseLeftButtonUp({
    param($sender,$eventArgs)
    if ($eventArgs.GetPosition($sender).X - $script:mouseStart -gt 50) { $pointer.Text = 'Dragged' }
})
$window.FindName('change').Add_Click({
    $child = [Windows.Controls.Button]::new()
    $child.Content = 'Dynamic child'
    [void]$panel.Children.Add($child)
})
$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(180)
$timer.Add_Tick({ $timer.Stop(); $result.Text = 'Applied' })
$window.FindName('apply').Add_Click({ $timer.Start() })
$window.Add_ContentRendered({
    [void]$window.Activate()
    $handle = [Windows.Interop.WindowInteropHelper]::new($window).Handle.ToInt64()
    if ($WriteBounds) {
        $control = $window.FindName('editor')
        $a = $control.PointToScreen([Windows.Point]::new(0,0))
        $b = $control.PointToScreen([Windows.Point]::new($control.ActualWidth,$control.ActualHeight))
        [IO.File]::WriteAllText("$Ready.bounds", (@([int]$a.X,[int]$a.Y,[int]($b.X-$a.X),[int]($b.Y-$a.Y)) -join ','))
    }
    [IO.File]::WriteAllText($Ready, "$handle")
})
$watchdog = [Windows.Threading.DispatcherTimer]::new()
$watchdog.Interval = [TimeSpan]::FromMinutes($WatchdogMinutes)
$watchdog.Add_Tick({ $window.Close() })
$watchdog.Start()
[void]$window.ShowDialog()
