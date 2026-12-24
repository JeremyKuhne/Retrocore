; retrocore: style=strict
;; Names for the Control Panel's source: its memory in page zero, its screens, and the messages it prints by number.

; MouseText's characters, besides the ones <NoStartupDevice> uses.

;; The character that makes the 80-column firmware print capitals without bit 7 as MouseText.
MOUSETEXT_ON = $1B

;; The character that ends <MOUSETEXT_ON>.
MOUSETEXT_OFF = $18

;; MouseText's check mark.
MOUSETEXT_CHECK = $44

;; MouseText's arrow to the left.
MOUSETEXT_LEFT_ARROW = $48

;; MouseText's arrow down.
MOUSETEXT_DOWN_ARROW = $4A

;; MouseText's arrow up.
MOUSETEXT_UP_ARROW = $4B

;; MouseText's picture of the Return key.
MOUSETEXT_RETURN = $4D

;; MouseText's line across the middle.
MOUSETEXT_MIDLINE = $53

;; MouseText's arrow to the right.
MOUSETEXT_RIGHT_ARROW = $55

;; MouseText's line down the right side.
MOUSETEXT_RIGHT_BAR = $5A

;; MouseText's lines along the top and the bottom.
MOUSETEXT_TOP_AND_BOTTOM = $5C

;; MouseText's line down the left side.
MOUSETEXT_LEFT_BAR = $5F

; The keys, by what they do in the Control Panel.

;; The up arrow key, which goes to the row above.
KEY_UP_ARROW = KEY_CONTROL_K

;; The down arrow key, which goes to the row below.
KEY_DOWN_ARROW = KEY_LINE_FEED

;; The left arrow key, which goes to the value before.
KEY_LEFT_ARROW = KEY_BACKSPACE

.if ROM_VERSION = 3
;; The screens, by number.
.enum Screens
    ;; The type of the display, its columns and its colors.
    Display
    ;; The volume and the pitch.
    Sound
    ;; The speed.
    Speed
    ;; The date and the time.
    Clock
    ;; The languages and the keyboard.
    Options
    ;; What each slot has.
    Slots
    ;; The port in slot 1.
    Printer
    ;; The port in slot 2.
    Modem
    ;; The RAM disk's size.
    RamDisk
    ;; The mouse, and the keypad as a mouse.
    Mouse
    ;; An empty row of the menu.
    Blank
    ;; The menu itself. Its last row, "Quit", has the same number.
    Menu
.endenum
.else
;; The screens, by number.
.enum Screens
    ;; The type of the display, its columns and its colors.
    Display
    ;; The volume and the pitch.
    Sound
    ;; The speed.
    Speed
    ;; The date and the time.
    Clock
    ;; The languages, the keyboard and the mouse.
    Options
    ;; What each slot has.
    Slots
    ;; The port in slot 1.
    Printer
    ;; The port in slot 2.
    Modem
    ;; The RAM disk's sizes.
    RamDisk
    ;; An empty row of the menu.
    Blank
    ;; The menu itself. Its last row, "Quit", has the same number.
    Menu
.endenum
.endif

;; The rows of the menu: a screen each, an empty row and "Quit".
MENU_ROWS = Screens::Menu + 1

;; The Control Panel's memory in page zero.
.scope Panel

;; The screen, of <Screens>.
Screen = $00

;; The row to work on, from 0.
Row = $01

;; The row to print inverse.
InverseRow = $02

;; How many rows the screen has.
RowCount = $04

;; The first value that is too high for the row's setting.
ValueLimit = $05

;; Bit 7 clear when <PrintDecimalWord> prints blanks for the zeros before a number. It is over the Monitor's
;; <CommandPosition>.
KeepNoZeros = $34

;; The number for <PrintDecimalWord>, a word.
Number = $3E

.if ROM_VERSION = 0
; ROM 00 has the rest in another order.

;; The message with the name of the screen's first row.
FirstRowMessage = $09

;; The address of the message of each setting's first value, three bytes.
ValueMessages = $0A

;; The address of the settings' limits in <SettingLimits>, or of <ClockLimits>, three bytes.
Limits = $0D

;; The address of the settings' standard values, three bytes.
Defaults = $10

;; The address of the settings, three bytes.
Settings = $13

;; What <KeyboardMouseStatus> had.
SavedKeyboardStatus = $16

;; What <VgcInterrupts> had.
SavedInterrupts = $17

;; The jump that <SecondVector> had, four bytes.
SavedVector = $18

;; A number of bytes, a long, for <PrintRowKilobytes> and <GetRowValue>.
Bytes = $1C

;; What <ScreenFlags> has for the screen.
Flags = $50

;; All the memory, a long.
TotalRam = $51

;; The free memory, a long.
FreeRam = $55

;; The memory that the RAM disk can have, a long: all but the 256 KB of <BOARD_BANKS>.
ExpansionRam = $59

;; The RAM disk's size, a long.
RamDiskSize = $5D

;; The memory in use, a long.
UsedRam = $61

;; The date and the time, a byte for each row of the clock's screen but the empty one: the month and the day from 0, the
;; year from 1900 or 2000, <DateFormat>, the hour, the minute, the second and <TimeFormat>.
Time = $65

;; The month in <Time>.
Month = $65

;; The day in <Time>.
Day = $66

;; The year in <Time>.
Year = $67

;; The date's format in <Time>.
DateFormat = $68

;; The hour in <Time>.
Hour = $69

;; The minute in <Time>.
Minute = $6A

;; The second in <Time>.
Second = $6B

;; The time's format in <Time>.
TimeFormat = $6C

;; The hour to show, by the time's format. It is the byte of <Time> that a row after the last one would have.
ShownHour = $6D

;; "AM" or "PM", or two blanks for 24 hours.
HalfDay = $6E

;; The Toolbox's text of the date and the time, 20 characters.
ClockText = $70

;; For each of 16 rows, its number, or <ROW_WITHOUT_SETTING>.
RowNumbers = $84

;; For each of 16 rows, the number of its setting among the screen's.
RowSettings = $94

;; The address that <RestoreScreenHoles> goes through, a word.
HolePointer = $A4

;; The screen holes that <RestoreScreenHoles> puts back, 16 bytes.
SavedHoles = $A6
.else
;; The address that <RestoreScreenHoles> goes through, a word.
HolePointer = $09

;; The screen holes that <RestoreScreenHoles> puts back, 16 bytes.
SavedHoles = $0B

;; A number of bytes, a long, for <PrintRowKilobytes> and <GetRowValue>.
Bytes = $1B

;; What <ScreenFlags> has for the screen.
Flags = $1F

;; All the memory, a long.
TotalRam = $50

;; The free memory, a long.
FreeRam = $54

;; The memory that the RAM disk can have, a long: all but the 256 KB of <BOARD_BANKS>.
ExpansionRam = $58

;; The RAM disk's size, a long.
RamDiskSize = $5C

;; The memory in use, a long.
UsedRam = $60

;; The date and the time, a byte for each row of the clock's screen but the empty one: the month and the day from 0, the
;; year from 1900 or 2000, <DateFormat>, the hour, the minute, the second and <TimeFormat>.
Time = $64

;; The month in <Time>.
Month = $64

;; The day in <Time>.
Day = $65

;; The year in <Time>.
Year = $66

;; The date's format in <Time>.
DateFormat = $67

;; The hour in <Time>.
Hour = $68

;; The minute in <Time>.
Minute = $69

;; The second in <Time>.
Second = $6A

;; The time's format in <Time>.
TimeFormat = $6B

;; The hour to show, by the time's format. It is the byte of <Time> that a row after the last one would have.
ShownHour = $6C

;; "AM" or "PM", or two blanks for 24 hours.
HalfDay = $6D

;; The Toolbox's text of the date and the time, 20 characters.
ClockText = $6F

;; For each of 16 rows, its number, or <ROW_WITHOUT_SETTING>.
RowNumbers = $83

;; For each of 16 rows, the number of its setting among the screen's.
RowSettings = $93

;; The message with the name of the screen's first row.
FirstRowMessage = $A3

;; The address of the message of each setting's first value, three bytes.
ValueMessages = $A4

;; The address of the settings' limits in <SettingLimits>, or of <ClockLimits>, three bytes.
Limits = $A7

;; The address of the settings' standard values, three bytes.
Defaults = $AA

;; The address of the settings, three bytes.
Settings = $AD

;; What <KeyboardMouseStatus> had.
SavedKeyboardStatus = $B0

;; What <VgcInterrupts> had.
SavedInterrupts = $B1

;; The jump that <SecondVector> had, four bytes.
SavedVector = $B2
.endif

.endscope

;; What <Panel::RowNumbers> has for an empty row, a heading or a row that only shows something.
ROW_WITHOUT_SETTING = $80

; The bits of <ScreenFlags>.

;; The bits that count the screen's rows.
SCREEN_ROWS = %00001111

;; The bit for a screen whose settings Return saves and Escape leaves alone; the menu has it clear.
SCREEN_SAVES = %00010000

;; The bit for a screen that shows the time.
SCREEN_SHOWS_TIME = %00100000

;; The bit for a screen that has its own way to change a value.
SCREEN_OWN_KEYS = %01000000

;; A bit that nothing looks at. It is set for the screens with their own way to print their rows.
SCREEN_OWN_ROWS = %10000000

; The settings' numbers, where each screen's start.

;; The printer port's twelve settings.
SETTING_PRINTER = $00

;; The modem port's twelve settings.
SETTING_MODEM = $0C

;; The display's six settings: the type, the columns, the colors of the text, the background and the border, and the
;; frequency.
SETTING_DISPLAY = $18

;; The volume and the pitch.
SETTING_SOUND = $1E

;; The system speed.
SETTING_SPEED = $20

;; The seven slots' settings and the startup slot's.
SETTING_SLOTS = $21

;; The date's and the time's formats.
SETTING_FORMATS = $34

.if ROM_VERSION = 3
;; The mouse's tracking and double click, and the keypad mouse's three settings.
SETTING_MOUSE = $39

; The rows of a serial port's screen.

;; Its rows.
PORT_ROWS = 12

;; The rows that it has when the port has AppleTalk.
NETWORK_PORT_ROWS = 5

;; The rows of the mouse's screen for the keypad's mouse, with the empty one and the heading.
KEYBOARD_MOUSE_ROWS = 5

; What a port has, in its first setting.

;; AppleTalk.
DEVICE_APPLETALK = 2

;; The startup setting for AppleTalk.
STARTUP_APPLETALK = $0A

; What slots 1 and 2 have, in their settings. 0 is their own port and 3 the other's.

;; AppleTalk.
SLOT_APPLETALK = 2
.endif

; Messages, by number.

;; The startup menu.
MESSAGE_STARTUP_MENU = $0D

;; "Control Panel".
MESSAGE_PANEL_TITLE = $0E

;; "Select:".
MESSAGE_SELECT = $0F

;; The arrows up and down.
MESSAGE_UP_DOWN = $10

;; The arrows left and right.
MESSAGE_LEFT_RIGHT = $11

;; "Open: " and the Return key.
MESSAGE_OPEN = $12

;; "Save: " and the Return key.
MESSAGE_SAVE = $13

;; "Cancel:Esc".
MESSAGE_CANCEL = $14

;; The sides of the frame around the time.
MESSAGE_TIME_SIDES = $15

;; The top of the frame around the time.
MESSAGE_TIME_TOP = $16

;; The bottom of the frame around the time.
MESSAGE_TIME_BOTTOM = $17

;; The first half of the warning for slots 1, 2 and 7.
MESSAGE_PORT_WARNING_1 = $18

;; The second half of the warning for slots 1, 2 and 7.
MESSAGE_PORT_WARNING_2 = $19

.if ROM_VERSION = 3
;; The warning for AppleTalk in both slots 1 and 2.
MESSAGE_NETWORK_WARNING = $1A

;; The first screen's name, before the others' in the order of <Screens>.
MESSAGE_SCREENS = $1B
.else
;; The first screen's name, before the others' in the order of <Screens>.
MESSAGE_SCREENS = $1A
.endif

.if ROM_VERSION = 3
;; "No".
MESSAGE_NO = $76
.else
;; "No".
MESSAGE_NO = $6B
.endif

.if ROM_VERSION = 3
;; "Yes".
MESSAGE_YES = $77
.else
;; "Yes".
MESSAGE_YES = $6C
.endif

.if ROM_VERSION = 3
;; "50", of the baud rates.
MESSAGE_50 = $78
.else
;; "50", of the baud rates.
MESSAGE_50 = $6D
.endif

.if ROM_VERSION = 3
;; "60".
MESSAGE_60 = $A6
.else
;; "60".
MESSAGE_60 = $9B
.endif

.if ROM_VERSION = 3
;; "Turn".
MESSAGE_TURN = $ED
.else
;; "Turn".
MESSAGE_TURN = $F8
.endif

.if ROM_VERSION = 3
;; "Alternate Display Mode".
MESSAGE_ALTERNATE_MODE = $EE
.else
;; "Alternate Display Mode".
MESSAGE_ALTERNATE_MODE = $F9
.endif

.if ROM_VERSION = 3
;; "On".
MESSAGE_ON = $EF
.else
;; "On".
MESSAGE_ON = $FA
.endif

.if ROM_VERSION = 3
;; "Off".
MESSAGE_OFF = $F0
.else
;; "Off".
MESSAGE_OFF = $FB
.endif

.if ROM_VERSION = 3
;; "Accept" and the Return key.
MESSAGE_ACCEPT = $F1
.else
;; "Accept" and the Return key.
MESSAGE_ACCEPT = $FC
.endif

;; A message in plain ASCII, with bit 7 set in its last character.
;; Parameters: text = the message
.macro PlainText text
    .repeat .strlen(text), index
        .byte .strat(text, index) & $7F | (index = .strlen(text) - 1) << 7
    .endrepeat
.endmacro
