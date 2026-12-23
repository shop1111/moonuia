param([Parameter(Mandatory)][string]$Ready)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
[xml]$markup = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="moonuia fixture $PID" Width="360" Height="460"
        WindowStartupLocation="CenterScreen" Topmost="True">
  <StackPanel Name="panel" Margin="15">
    <TextBox AutomationProperties.AutomationId="editor" AutomationProperties.Name="Message" Text="hello"/>
    <PasswordBox AutomationProperties.AutomationId="secret" Password="fixture-secret"/>
    <CheckBox AutomationProperties.AutomationId="notify" Content="Notify"/>
    <ListBox SelectionMode="Multiple" Height="66">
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
  </StackPanel>
</Window>
"@
$window = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($markup))
$result = $window.FindName('result')
$panel = $window.FindName('panel')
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
    $handle = [Windows.Interop.WindowInteropHelper]::new($window).Handle.ToInt64()
    [IO.File]::WriteAllText($Ready, "$handle")
})
$watchdog = [Windows.Threading.DispatcherTimer]::new()
$watchdog.Interval = [TimeSpan]::FromMinutes(2)
$watchdog.Add_Tick({ $window.Close() })
$watchdog.Start()
[void]$window.ShowDialog()
