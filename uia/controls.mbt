///|
pub const ControlButton : Int32 = 50000

///|
pub const ControlCalendar : Int32 = 50001

///|
pub const ControlCheckBox : Int32 = 50002

///|
pub const ControlComboBox : Int32 = 50003

///|
pub const ControlEdit : Int32 = 50004

///|
pub const ControlHyperlink : Int32 = 50005

///|
pub const ControlImage : Int32 = 50006

///|
pub const ControlListItem : Int32 = 50007

///|
pub const ControlList : Int32 = 50008

///|
pub const ControlMenu : Int32 = 50009

///|
pub const ControlMenuBar : Int32 = 50010

///|
pub const ControlMenuItem : Int32 = 50011

///|
pub const ControlProgressBar : Int32 = 50012

///|
pub const ControlRadioButton : Int32 = 50013

///|
pub const ControlScrollBar : Int32 = 50014

///|
pub const ControlSlider : Int32 = 50015

///|
pub const ControlSpinner : Int32 = 50016

///|
pub const ControlStatusBar : Int32 = 50017

///|
pub const ControlTab : Int32 = 50018

///|
pub const ControlTabItem : Int32 = 50019

///|
pub const ControlText : Int32 = 50020

///|
pub const ControlToolBar : Int32 = 50021

///|
pub const ControlToolTip : Int32 = 50022

///|
pub const ControlTree : Int32 = 50023

///|
pub const ControlTreeItem : Int32 = 50024

///|
pub const ControlCustom : Int32 = 50025

///|
pub const ControlGroup : Int32 = 50026

///|
pub const ControlThumb : Int32 = 50027

///|
pub const ControlDataGrid : Int32 = 50028

///|
pub const ControlDataItem : Int32 = 50029

///|
pub const ControlDocument : Int32 = 50030

///|
pub const ControlSplitButton : Int32 = 50031

///|
pub const ControlWindow : Int32 = 50032

///|
pub const ControlPane : Int32 = 50033

///|
pub const ControlHeader : Int32 = 50034

///|
pub const ControlHeaderItem : Int32 = 50035

///|
pub const ControlTable : Int32 = 50036

///|
pub const ControlTitleBar : Int32 = 50037

///|
pub const ControlSeparator : Int32 = 50038

///|
pub const ControlSemanticZoom : Int32 = 50039

///|
pub const ControlAppBar : Int32 = 50040

///|
pub fn control_type_name(id : Int32) -> String {
  match id {
    ControlButton => "Button"
    ControlCalendar => "Calendar"
    ControlCheckBox => "CheckBox"
    ControlComboBox => "ComboBox"
    ControlEdit => "Edit"
    ControlHyperlink => "Hyperlink"
    ControlImage => "Image"
    ControlListItem => "ListItem"
    ControlList => "List"
    ControlMenu => "Menu"
    ControlMenuBar => "MenuBar"
    ControlMenuItem => "MenuItem"
    ControlProgressBar => "ProgressBar"
    ControlRadioButton => "RadioButton"
    ControlScrollBar => "ScrollBar"
    ControlSlider => "Slider"
    ControlSpinner => "Spinner"
    ControlStatusBar => "StatusBar"
    ControlTab => "Tab"
    ControlTabItem => "TabItem"
    ControlText => "Text"
    ControlToolBar => "ToolBar"
    ControlToolTip => "ToolTip"
    ControlTree => "Tree"
    ControlTreeItem => "TreeItem"
    ControlCustom => "Custom"
    ControlGroup => "Group"
    ControlThumb => "Thumb"
    ControlDataGrid => "DataGrid"
    ControlDataItem => "DataItem"
    ControlDocument => "Document"
    ControlSplitButton => "SplitButton"
    ControlWindow => "Window"
    ControlPane => "Pane"
    ControlHeader => "Header"
    ControlHeaderItem => "HeaderItem"
    ControlTable => "Table"
    ControlTitleBar => "TitleBar"
    ControlSeparator => "Separator"
    ControlSemanticZoom => "SemanticZoom"
    ControlAppBar => "AppBar"
    _ => "Unknown(\{id})"
  }
}
