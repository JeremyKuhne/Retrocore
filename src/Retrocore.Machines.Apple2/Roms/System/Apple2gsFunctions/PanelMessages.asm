; retrocore: style=strict
;; The words of the Control Panel, its accessories and the Monitor, $89DC-$91AB,
;; for <MessageTable>.

;; Plain ASCII that a message goes on from.
;; Parameters: text = the characters
.macro LowText text
    .repeat .strlen(text), index
        .byte .strat(text, index) & $7F
    .endrepeat
.endmacro

;; The places of a slider.
SLIDER_PLACES = 15

;; A slider between two bars: a star on a line.
;; Parameters: place = the star's place, from 0
.macro Slider place
    .byte 0, MOUSETEXT_RIGHT_BAR
    SliderLine place
    .byte '*'
    SliderLine SLIDER_PLACES - 1 - (place)
    .byte MOUSETEXT_LEFT_BAR
.endmacro

;; A part of a slider's line, with a count when it is longer than two characters.
;; Parameters: length = its characters
.macro SliderLine length
    .if (length) > 2
        .byte length, MOUSETEXT_MIDLINE
    .else
        .res length, MOUSETEXT_MIDLINE
    .endif
.endmacro

;; The messages, as <PrintMessage> takes them.
;;
;; Plain ASCII ends with the character that has bit 7 set. The others start with a count or a 0, have bit 7 set but for
;; MouseText, and end with a 0. Most of those end with the 0 that the next one starts with.
.scope PanelMessages

; The Monitor's and the Control Panel's first ones.

;; What the Monitor prints before the time.
MonitorTime:
    PlainText "Time= "

;; For the S command, which ROM 00 and ROM 01 do not have themselves.
MonitorStep:
    PlainText "Step"

;; For the T command, which ROM 00 and ROM 01 do not have themselves.
MonitorTrace:
    PlainText "Trace"

;; What the Monitor's registers show for the language card's bank.
MonitorBank:
    PlainText "Cbank (0/1)"

;; What comes before a number in decimal.
MonitorDecimal:
    PlainText "Decimal-> "

;; What comes before a number in hexadecimal. Its end is <MonitorArrow>.
MonitorHex:
    LowText "Hex"

;; What comes before a result in hexadecimal.
MonitorArrow:
    PlainText "-> $"

;; What comes before a Toolbox function's error.
ToolError:
    PlainText "Tool error-> "

;; The Control Panel's title.
PanelTitle:
    PlainText " Control Panel"

;; What comes before the keys at the bottom of the screen.
Select:
    PlainText "Select:"

; What the machine shows as it starts, and the frames.

;; A disk error at the start.
IoError:
    .byte 14, ' ', "I/O error!", KEY_RETURN, 0

;; The disk has no startup program.
NotStartupDisk:
    .byte 10, ' ', "Not a startup disk!", KEY_RETURN, 0

;; Nothing is connected to the disk port.
NoDevice:
    .byte 10, ' ', "No device connected!", KEY_RETURN, 0

;; No startup device was found.
CheckStartup:
    .byte 10, ' ', "Check startup device!", KEY_RETURN, 0

;; What comes before a fatal error's code.
FatalError:
    .byte 8, ' ', "Fatal system error-> "

;; The top of the frame around the time.
TimeTop:
    .byte 0
    .byte ' ', 13, '_', ' '

;; The bottom of the frame around the time.
TimeBottom:
    .byte 0
    .byte ' ', 13, MOUSETEXT_OVERLINE, ' '

;; The arrows up and down.
UpDownArrows:
    .byte 0
    .byte ' ', MOUSETEXT_DOWN_ARROW, ' ', MOUSETEXT_UP_ARROW

;; The arrows left and right.
LeftRightArrows:
    .byte 0
    .byte ' ', MOUSETEXT_LEFT_ARROW, ' ', MOUSETEXT_RIGHT_ARROW, 0

;; Return opens a screen.
Open:
    .byte 18, ' ', "Open: ", MOUSETEXT_RETURN, 0

;; Return saves the settings.
Save:
    .byte 2, ' ', "Save: ", MOUSETEXT_RETURN, 0

;; Escape leaves the settings alone.
Cancel:
    .byte 2, ' ', "Cancel:Esc"

;; The sides of the frame around the time.
TimeSides:
    .byte 0
    .byte MOUSETEXT_RIGHT_BAR, 13, ' ', MOUSETEXT_LEFT_BAR

;; The heading of the colors.
ScreenColors:
    .byte 0
    .byte MOUSETEXT_MIDLINE, "Screen Colors", MOUSETEXT_MIDLINE

;; Why the slots' screen cannot be left: the network has no port.
PortWarning1:
    .byte 0
.if ROM_VERSION = 3
    .byte MOUSETEXT_MIDLINE, "  WARNING: Either Slot 1 or Slot 2  ", MOUSETEXT_MIDLINE

;; The rest of <PortWarning1>.
PortWarning2:
    .byte 0
    .byte MOUSETEXT_MIDLINE, "  needs to be set to AppleTalk!!!   ", MOUSETEXT_MIDLINE

;; Why the slots' screen cannot be left: both ports have the network.
NetworkWarning:
    .byte 0
    .byte MOUSETEXT_MIDLINE, "WARNING:  AppleTalk already Selected", MOUSETEXT_MIDLINE
.else
    .byte MOUSETEXT_MIDLINE, "WARNING: Printer / Modem / AppleTalk", MOUSETEXT_MIDLINE

;; The rest of <PortWarning1>.
PortWarning2:
    .byte 0
    .byte MOUSETEXT_MIDLINE, "cannot be active at the same time!!!", MOUSETEXT_MIDLINE
.endif

;; The heading of the options for the ADB devices.
AdvancedFeatures:
    .byte 0
    .byte MOUSETEXT_MIDLINE, "Advanced Features", MOUSETEXT_MIDLINE

;; The heading of the memory's sizes.
RamStatus:
    .byte 0
    .byte MOUSETEXT_MIDLINE, "RAM Status", MOUSETEXT_MIDLINE

;; What comes before the frequency.
Hertz:
    .byte 0
    .byte MOUSETEXT_MIDLINE, "Hertz: "

;; What comes before the memory that the RAM disk can have.
LargestSelectable:
    .byte 0
.if ROM_VERSION = 3
    .byte MOUSETEXT_MIDLINE, "Largest Selectable:", 4, ' ', 0
.else
    .byte MOUSETEXT_MIDLINE, "Largest Selectable:", 3, ' ', 0
.endif

;; The menu that the machine shows when it starts with the Option key down.
StartupMenu:
    .byte 2, ' ', "1=Enter the Control Panel.", KEY_RETURN, KEY_RETURN
    .byte "  2=Set system standards and 60 hertz.", KEY_RETURN, KEY_RETURN
    .byte "  3=Set system standards and 50 hertz.", KEY_RETURN, KEY_RETURN
    .byte "  4=Continue restarting the system.", 8, KEY_RETURN
    .byte 5, ' ', "Press 1,2,3 or 4 to continue."

; The sliders.

;; The slider's leftmost place.
Slider0:
    Slider 0

;; The slider's place 1, from 0 at the left.
Slider1:
    Slider 1

;; The slider's place 2, from 0 at the left.
Slider2:
    Slider 2

;; The slider's place 3, from 0 at the left.
Slider3:
    Slider 3

;; The slider's place 4, from 0 at the left.
Slider4:
    Slider 4

;; The slider's place 5, from 0 at the left.
Slider5:
    Slider 5

;; The slider's place 6, from 0 at the left.
Slider6:
    Slider 6

;; The slider's place 7, from 0 at the left.
Slider7:
    Slider 7

;; The slider's place 8, from 0 at the left.
Slider8:
    Slider 8

;; The slider's place 9, from 0 at the left.
Slider9:
    Slider 9

;; The slider's place 10, from 0 at the left.
Slider10:
    Slider 10

;; The slider's place 11, from 0 at the left.
Slider11:
    Slider 11

;; The slider's place 12, from 0 at the left.
Slider12:
    Slider 12

;; The slider's place 13, from 0 at the left.
Slider13:
    Slider 13

;; The slider's rightmost place.
Slider14:
    Slider 14
    .byte 0

; The Control Panel's screens.

;; "Display".
Display:
    PlainText "Display"

;; "Sound".
Sound:
    PlainText "Sound"

;; "System Speed".
SystemSpeed:
    PlainText "System Speed"

;; "Clock".
Clock:
    PlainText "Clock"

;; "Options", or "Keyboard" in ROM 03.
Options:
.if ROM_VERSION = 3
    PlainText "Keyboard"
.else
    PlainText "Options"
.endif

;; "Slots".
Slots:
    PlainText "Slots"

;; "Printer Port".
PrinterPort:
    PlainText "Printer Port"

;; "Modem Port".
ModemPort:
    PlainText "Modem Port"

;; "RAM Disk".
RamDisk:
    PlainText "RAM Disk"

;; "Quit".
Quit:
    PlainText "Quit"

; The rows of the ports' screens.

.if ROM_VERSION = 3

;; "Mouse", the screen's name.
Mouse:
    PlainText "Mouse"

;; "Device Connected", after the device.
DeviceConnected:
    PlainText "-Device Connected"
.else

;; "Device Connected".
DeviceConnected:
    PlainText "Device Connected"
.endif

;; "Line Length".
LineLength:
    PlainText "Line Length"

;; "Delete first LF after CR".
DeleteLineFeed:
    PlainText "Delete first LF after CR"

;; "Add LF after CR".
AddLineFeed:
    PlainText "Add LF after CR"

;; "Echo".
Echo:
    PlainText "Echo"

;; "Buffering".
Buffering:
    PlainText "Buffering"

;; "Baud".
Baud:
    PlainText "Baud"

;; "Data/Stop Bits".
DataStopBits:
    PlainText "Data/Stop Bits"

;; "Parity".
Parity:
    PlainText "Parity"

;; "DCD Handshake".
DcdHandshake:
    PlainText "DCD Handshake"

;; "DSR/DTR Handshake".
DsrHandshake:
    PlainText "DSR/DTR Handshake"

;; "XON/XOFF Handshake".
XonHandshake:
    PlainText "XON/XOFF Handshake"

; The rows of the display's screen, and the colors.

;; "Type".
Type:
    PlainText "Type"

;; "Columns".
Columns:
    PlainText "Columns"

;; "Text".
TextRow:
    PlainText "Text"

;; "Background".
Background:
    PlainText "Background"

;; "Border".
Border:
    PlainText "Border"

;; "Standards".
Standards:
    PlainText "Standards"

;; "Black".
Black:
    PlainText "Black"

;; "Deep Red".
DeepRed:
    PlainText "Deep Red"

;; "Dark Blue".
DarkBlue:
    PlainText "Dark Blue"

;; "Purple".
Purple:
    PlainText "Purple"

;; "Dark Green".
DarkGreen:
    PlainText "Dark Green"

;; "Dark Gray".
DarkGray:
    PlainText "Dark Gray"

;; "Medium Blue".
MediumBlue:
    PlainText "Medium Blue"

;; "Light Blue".
LightBlue:
    PlainText "Light Blue"

;; "Brown".
Brown:
    PlainText "Brown"

;; "Orange".
Orange:
    PlainText "Orange"

;; "Light Gray".
LightGray:
    PlainText "Light Gray"

;; "Pink".
Pink:
    PlainText "Pink"

;; "Light Green".
LightGreen:
    PlainText "Light Green"

;; "Yellow".
Yellow:
    PlainText "Yellow"

;; "Aquamarine".
Aquamarine:
    PlainText "Aquamarine"

;; "White".
White:
    PlainText "White"

; The slots, whose digits are messages too.

;; Slot 1's row.
Slot1:
    LowText "Slot "

;; The number alone, for the startup slot.
Digit1:
    PlainText "1"
    ; Unused.
    .byte 0

;; Slot 2's row.
Slot2:
    LowText "Slot "

;; The number alone, for the startup slot.
Digit2:
    PlainText "2"
    ; Unused.
    .byte 0

;; Slot 3's row.
Slot3:
    LowText "Slot "

;; The number alone, for the startup slot.
Digit3:
    PlainText "3"
    ; Unused.
    .byte 0

;; Slot 4's row.
Slot4:
    LowText "Slot "

;; The number alone, for the startup slot.
Digit4:
    PlainText "4"
    ; Unused.
    .byte 0

;; Slot 5's row.
Slot5:
    LowText "Slot "

;; The number alone, for the startup slot.
Digit5:
    PlainText "5"
    ; Unused.
    .byte 0

;; Slot 6's row.
Slot6:
    LowText "Slot "

;; The number alone, for the startup slot.
Digit6:
    PlainText "6"
    ; Unused.
    .byte 0

;; Slot 7's row.
Slot7:
    LowText "Slot "

;; The number alone, for the startup slot.
Digit7:
    PlainText "7"
    ; Unused.
    .byte 0

;; "Startup Slot", or "StartUp" in ROM 03.
StartupSlot:
.if ROM_VERSION = 3
    PlainText "StartUp"
.else
    PlainText "Startup Slot"
.endif

; The rows of the options.

;; "Display Language".
DisplayLanguage:
    PlainText "Display Language"

;; "Keyboard Layout".
KeyboardLayout:
    PlainText "Keyboard Layout"

;; "Keyboard Buffering".
KeyboardBuffering:
    PlainText "Keyboard Buffering"

;; "Repeat Speed".
RepeatSpeed:
    PlainText "Repeat Speed"

;; "Repeat Delay".
RepeatDelay:
    PlainText "Repeat Delay"

.if ROM_VERSION != 3
;; "Double Click".
DoubleClick:
    PlainText "Double Click"
.endif

;; "Cursor Flash".
CursorFlash:
    PlainText "Cursor Flash"

;; "Shift Caps/Lowercase".
ShiftCaps:
    PlainText "Shift Caps/Lowercase"

;; "Fast Space/Delete Keys".
FastSpace:
    PlainText "Fast Space/Delete Keys"

;; "Dual Speed Keys".
DualSpeedKeys:
    PlainText "Dual Speed Keys"

.if ROM_VERSION != 3
;; "High Speed Mouse".
HighSpeedMouse:
    PlainText "High Speed Mouse"
.endif

; The rows of the clock's screen.

;; "Month".
Month:
    PlainText "Month"

;; "Day".
Day:
    PlainText "Day"

;; "Year".
Year:
    PlainText "Year"

;; "Format".
Format:
    PlainText "Format"

;; "Hour".
Hour:
    PlainText "Hour"

;; "Minute".
Minute:
    PlainText "Minute"

;; "Second".
Second:
    PlainText "Second"

; The rows of the RAM disk's and the sound's screens.

.if ROM_VERSION = 3

;; "Select RAM  Disk  Size".
SelectRamDisk:
    PlainText "Select RAM  Disk  Size"
.else

;; "Minimum RAM Disk Size".
MinimumRamDisk:
    PlainText "Minimum RAM Disk Size"

;; "Maximum RAM Disk Size".
MaximumRamDisk:
    PlainText "Maximum RAM Disk Size"
.endif

;; The size of the RAM disk.
RamDiskSize:
    LowText "RAM Disk Size:"
.if ROM_VERSION = 3
    .byte 9, ' ' & $7F, ' '
.else
    .byte 8, ' ' & $7F, ' '
.endif

;; The memory in use.
RamInUse:
    LowText "Total RAM in Use:"
.if ROM_VERSION = 3
    .byte 6, ' ' & $7F, ' '
.else
    .byte 5, ' ' & $7F, ' '
.endif

;; The free memory. It goes on with <Blank>.
RamFree:
    LowText "Total Free RAM:"
.if ROM_VERSION = 3
    .byte 8

;; Two blanks, for an empty row. They also end <RamFree>.
Blank:
    PlainText "  "

;; "Resize after Reset".
ResizeAfterReset:
    PlainText "Resize after Reset"
.else
    .byte 7

;; Two blanks, for an empty row. They also end <RamFree>.
Blank:
    PlainText "  "
.endif

;; "Volume".
Volume:
    PlainText "Volume"

;; The sound's pitch.
Pitch:
    PlainText " Pitch"

; The values of the ports' settings.

.if ROM_VERSION = 3
; The rows of the mouse's screen.

;; "Mouse Tracking".
MouseTracking:
    PlainText "Mouse Tracking"

;; "Double Click".
DoubleClick:
    PlainText "Double Click  "

;; "Delay-to-Start".
DelayToStart:
    PlainText "Delay-to-Start"

;; "Acceleration".
Acceleration:
    PlainText "Acceleration  "

;; "Maximum Speed".
MaximumSpeed:
    PlainText "Maximum Speed "

;; "-Keyboard Mouse-", the heading of the keypad's settings as a mouse.
KeyboardMouse:
    PlainText "-Keyboard Mouse-"

; What a port's slot has, before <DeviceConnected>.

;; "Printer-".
PrinterConnected:
    PlainText "Printer-"

;; "Modem-".
ModemConnected:
    PlainText "Modem-"

;; "AppleTalk-".
AppleTalkConnected:
    PlainText "AppleTalk-"

;; "Your Card-".
YourCardConnected:
    PlainText "Your Card-"
.else
;; "Printer".
Printer:
    PlainText "Printer"

;; "Modem".
Modem:
    PlainText "Modem"
.endif
;; "Unlimited".
Unlimited:
    PlainText "Unlimited"

;; "40".
N40:
    PlainText "40"

;; "72".
N72:
    PlainText "72"

;; "80".
N80:
    PlainText "80"

;; "132".
N132:
    PlainText "132"

;; "No".
No:
    PlainText "No"

;; "Yes".
Yes:
    PlainText "Yes"

;; "50".
N50:
    PlainText "50"

;; "75".
N75:
    PlainText "75"

;; "110".
N110:
    PlainText "110"

;; "134.5".
N134:
    PlainText "134.5"

;; "150".
N150:
    PlainText "150"

;; "300".
N300:
    PlainText "300"

;; "600".
N600:
    PlainText "600"

;; "1200".
N1200:
    PlainText "1200"

;; "1800".
N1800:
    PlainText "1800"

;; "2400".
N2400:
    PlainText "2400"

;; "3600".
N3600:
    PlainText "3600"

;; "4800".
N4800:
    PlainText "4800"

;; "7200".
N7200:
    PlainText "7200"

;; "9600".
N9600:
    PlainText "9600"

;; "19200".
N19200:
    PlainText "19200"

;; "5/1".
Bits51:
    PlainText "5/1"

;; "5/2".
Bits52:
    PlainText "5/2"

;; "6/1".
Bits61:
    PlainText "6/1"

;; "6/2".
Bits62:
    PlainText "6/2"

;; "7/1".
Bits71:
    PlainText "7/1"

;; "7/2".
Bits72:
    PlainText "7/2"

;; "8/1".
Bits81:
    PlainText "8/1"

;; "8/2".
Bits82:
    PlainText "8/2"

;; "Odd".
Odd:
    PlainText "Odd"

;; "Even".
Even:
    PlainText "Even"

;; "None".
None:
    PlainText "None"

; The values of the display's settings.

;; "Color".
Color:
    PlainText "Color"

;; "Monochrome".
Monochrome:
    PlainText "Monochrome"

;; "60".
N60:
    PlainText "60"

; The languages.

;; "U.S.A.".
UnitedStates:
    PlainText "U.S.A."

;; "U.K.".
UnitedKingdom:
    PlainText "U.K."

;; "French".
French:
    PlainText "French"

;; "Danish".
Danish:
    PlainText "Danish"

;; "Spanish".
Spanish:
    PlainText "Spanish"

;; "Italian".
Italian:
    PlainText "Italian"

;; "German".
German:
    PlainText "German"

;; "Swedish".
Swedish:
    PlainText "Swedish"

;; "Dvorak".
Dvorak:
    PlainText "Dvorak"

;; "French Canadian".
FrenchCanadian:
    PlainText "French Canadian"

;; "Flemish".
Flemish:
    PlainText "Flemish"

;; "Hebrew".
Hebrew:
    PlainText "Hebrew"

;; "Japanese".
Japanese:
    PlainText "Japanese"

;; "Arabic".
Arabic:
    PlainText "Arabic"

;; "Greek".
Greek:
    PlainText "Greek"

;; "Turkish".
Turkish:
    PlainText "Turkish"

;; "Finnish".
Finnish:
    PlainText "Finnish"

;; "Portuguese".
Portuguese:
    PlainText "Portuguese"

;; "Tamil".
Tamil:
    PlainText "Tamil"

;; "Hindu".
Hindu:
    PlainText "Hindu"

;; "T1".
T1:
    PlainText "T1"

;; "T2".
T2:
    PlainText "T2"

;; "T3".
T3:
    PlainText "T3"

;; "T4".
T4:
    PlainText "T4"

;; "T5".
T5:
    PlainText "T5"

;; "T6".
T6:
    PlainText "T6"

;; "L1".
L1:
    PlainText "L1"

;; "L2".
L2:
    PlainText "L2"

;; "L3".
L3:
    PlainText "L3"

;; "L4".
L4:
    PlainText "L4"

;; "L5".
L5:
    PlainText "L5"

;; "L6".
L6:
    PlainText "L6"

; The system's speeds.

;; "Normal".
Normal:
    PlainText "Normal"

;; "Fast".
Fast:
    PlainText "Fast"

; The slots' devices.

;; "Your Card".
YourCard:
    PlainText "Your Card"

.if ROM_VERSION = 3
;; "Printer".
Printer:
    PlainText "Printer"

;; "Modem".
Modem:
    PlainText "Modem"
.else
;; "Printer Port".
PrinterPort2:
    PlainText "Printer Port"

;; "Modem Port".
ModemPort2:
    PlainText "Modem Port"
.endif

;; "Built-in Text Display".
BuiltInText:
    PlainText "Built-in Text Display"

;; "Mouse Port".
MousePort:
    PlainText "Mouse Port"

;; "Smart Port".
SmartPort:
    PlainText "Smart Port"

;; "Disk Port".
DiskPort:
    PlainText "Disk Port"

;; "Built-in AppleTalk", or "AppleTalk" in ROM 03.
AppleTalk:
.if ROM_VERSION = 3
    PlainText "AppleTalk"
.else
    PlainText "Built-in AppleTalk"
.endif

;; "Scan".
Scan:
    PlainText "Scan"

; What starts, and the formats.

;; "ROM Disk".
RomDisk:
    PlainText "ROM Disk"

;; "MM/DD/YY".
MonthFirst:
    PlainText "MM/DD/YY"

;; "DD/MM/YY".
DayFirst:
    PlainText "DD/MM/YY"

;; "YY/MM/DD".
YearFirst:
    PlainText "YY/MM/DD"

;; "AM-PM".
AmPm:
    PlainText "AM-PM"

;; "24 Hour".
Hours24:
    PlainText "24 Hour"

; The accessories.

;; "Turn", before <AlternateMode>.
Turn:
    .byte 3, ' ', "Turn", 0

;; "Alternate Display Mode".
AlternateMode:
    PlainText " Alternate Display Mode"

;; "On".
On:
    PlainText " On"

;; "Off".
Off:
    PlainText " Off"

;; Return turns the mode on or off.
Accept:
    .byte 16, ' ', "Accept ", MOUSETEXT_RETURN, 0

.if ROM_VERSION != 0
;; "Welcome...Control-Y Return exits".
Welcome:
    PlainText "Welcome...Control-Y Return exits"
.endif

.endscope
