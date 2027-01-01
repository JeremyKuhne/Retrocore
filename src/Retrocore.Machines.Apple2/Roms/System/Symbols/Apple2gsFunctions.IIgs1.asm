; rom: $86BB-$C0FF sha256=edf39d5755831e043c00265219996601d05e924060d960758e67893ced12bdde
; bank: $FF
; a16: $92B5-$92F0
; a16: $9775-$9777
; a16: $9B6E-$9B70
; a16: $9DA4-$9DB1
; a16: $9E1A-$9E26
; a16: $A086-$A0CF
; a16: $A114-$A128
; a16: $A15B-$A163
; a16: $A1EC-$A22C
; a16: $A3C4-$A3C6
; a16: $A4E7-$A4E9
; a16: $A5DD-$A5E7
; a16: $A6E8-$A6EA
; a16: $A811-$A813
; a16: $A998-$A99A
; a16: $B1AC-$B1AE
; a16: $B622-$B633
; a16: $B7DF-$B7F4
; a16: $BBA4-$BF8D
; a16: $BFA2-$BFB0
; a16: $BFDA-$C000
; a16: $C082-$C084
; i16: $92CD-$9303
; i16: $9407-$94A7
; i16: $96C6-$96C8
; i16: $A0A1-$A0B7
; i16: $A208-$A242
; i16: $A32D-$A32F
; i16: $A3CB-$A3CD
; i16: $A40E-$A423
; i16: $A4F8-$A4FA
; i16: $A630-$A637
; i16: $A684-$A686
; i16: $A895-$A8B8
; i16: $A994-$A9B0
; i16: $B6E1-$B6E3
; i16: $BF08-$BF42
; i16: $C03E-$C040
; data: $86BB-$91AB
; data: $9C19-$9C19
; data: $9C55-$9C5E
; data: $9FD5-$9FF2
; data: $9FFC-$A05C
; data: $A6A0-$A6A7
; data: $A9C2-$A9DB
; data: $AA4E-$AA51
; data: $AAE8-$AB27
; data: $AD9B-$AF28
; data: $B6D4-$B6D4
; data: $BB11-$BB93
; data: $BBFA-$BF03
; data: $BF45-$BF70
; data: $BF72-$BF72
; data: $C06A-$C06D
; data: $C073-$C073
; data: $C07A-$C07A
; data: $C0EA-$C0FF
;; The names of the Apple IIgs's Functions, ROM 01, $86BB-$C0FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; The firmware function that prints the character in A in 80 columns, for <Apple2gsMonitor:ScreenOutByWidth>.
FIRMWARE_OUTPUT = 0

;; What <GetPanelKey> returns after an up or down arrow.
KEY_NONE = 0

;; The command that writes the lowest byte of the clock's seconds.
CLOCK_COMMAND_SECONDS = 1

;; The bit of <MouseStatus> for button 1 down at the read before.
MOUSE_WAS_BUTTON_1 = 1

;; Inherit: <Apple2gsFirmware:MODE_PASCAL10>
MODE_PASCAL10 = 2

;; The serial chip's register 3 when read: the interrupts of both channels.
SCC_INTERRUPT_PENDING = 3

;; The logic board's memory, 256 KB, in banks. ROM 03 has the same number, though its own machine has 1 MB on the board.
BOARD_BANKS = 4

;; The lines of the window that <ListInstructions> leaves for its heading and the next prompt.
LIST_MARGIN = 4

;; The tasks the queue has room for.
MAXIMUM_TASKS = 4

;; Inherit: <Apple2gsFirmware:MODE_INVERSE>
MODE_INVERSE = 4

;; The bit of <StateRegister> for the language card's bank at $D000: set for bank 2.
STATE_LANGUAGE_CARD_BANK = 4

;; The bytes of a task in the queue: its address, and one more.
TASK_SIZE = 4

;; The bit of <VgcInterrupts> that turns the clock's interrupt on.
VGC_SECOND_ENABLE = 4

;; The first function that has two routines, one for each of the dispatcher's text tables.
FIRST_TEXT_PAIR = 5

;; The row that says whether the three colors are the standard ones.
ROW_STANDARDS = 6

;; Where a function finds the speed that <Apple2gsMonitor:CallFirmware> pushed: under the return to
;; <ReturnFromFunction>, the ROM's state and the far return address.
STACKED_SPEED = 7

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; The line the apple slides along.
APPLE_LINE = 11

;; The serial chip's register 11 when written: where its clocks come from.
SCC_CLOCK_CONTROL = 11

;; The firmware function that sets the window's width and bottom for 40 or 80 columns and moves the cursor to the
;; bottom line, for <Apple2gsMonitor:SetWindow>.
FIRMWARE_SET_WINDOW = 12

;; The bits of <MouseStatus> for the interrupts: the vertical blanking's, a button's and a movement's.
MOUSE_INTERRUPTS = 14

;; The bits that count the screen's rows.
SCREEN_ROWS = 15

;; The bit of <AdbData> for the flush of the keyboard's buffer.
ADB_FLUSH = 16

;; Inherit: <Apple2gsFirmware:MODE_CURSOR_OFF>
MODE_CURSOR_OFF = 16

;; The bit of <MouseStatus> for button 1 down.
MOUSE_BUTTON_1 = 16

;; The bit of <MegaInterruptFlags> and <MegaInterruptEnable> for the quarter-second timer.
QUARTER_SECOND_INTERRUPT = 16

;; The bit for a screen whose settings Return saves and Escape leaves alone; the menu has it clear.
SCREEN_SAVES = 16

;; The line above the one that names the keys. The frame's sides reach the keys' line.
LAST_FRAME_LINE = 21

;; The column of the frame around the time.
TIME_COLUMN = 23

;; The character that makes the 80-column firmware print capitals without bit 7 as MouseText.
MOUSETEXT_ON = 27

;; The bit of <KeyboardMouseStatus> for data from the ADB microcontroller.
ADB_DATA_FULL = 32

;; The bit of <ClockControl> that keeps the chip for another byte.
CLOCK_HOLD = 32

;; The bit of <MouseStatus> for a movement since the read before.
MOUSE_MOVED = 32

;; How many characters of the line <AssembleLine> moves down over the "!".
MOVED_CHARACTERS = 32

;; The setting for the RAM disk's smallest size, by number.
SETTING_RAM_DISK_MINIMUM = 54

;; What <PrepareClock> sends as a command first. Apple's documents of the chip, for the Macintosh, give the
;; write-protect register the command $35.
CLOCK_COMMAND_PROTECT = 55

;; The setting for the RAM disk's largest size, by number.
SETTING_RAM_DISK_MAXIMUM = 55

;; The first command for the clock's battery-powered memory, with the address's bits 7-5 in its low three bits.
CLOCK_COMMAND_MEMORY = 56

;; The bit of <AccessoryFlags> set while they are in the Desk Manager's list.
ACCESSORIES_IN_LIST = 64

;; The bit of <AdbData> for the microcontroller's abort.
ADB_ABORT = 64

;; The bit of <ClockControl> that reads from the chip.
CLOCK_READ = 64

;; The bit for a negative low limit with a positive high one, or with <LIMITS_NEGATIVE> a positive low one with a
;; negative high one.
LIMITS_AROUND_ZERO = 64

;; The bit of <MouseStatus> for button 0 down at the read before.
MOUSE_WAS_BUTTON_0 = 64

;; The bit for a screen that has its own way to change a value.
SCREEN_OWN_KEYS = 64

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; The bit of <VgcInterrupts> for the clock's second.
VGC_SECOND = 64

;; The opcode of mvn.
MVN_OPCODE = 84

;; The opcode of a jmp to a 24-bit address, which each vector in bank $E1 is.
JML_OPCODE = 92

;; The opcode of rtl.
RTL_OPCODE = 107

;; The bit of <AccessoryFlags> set once the "#" command has asked for them.
ACCESSORIES_WANTED = 128

;; The bit of <AdbData> for the response to a command.
ADB_RESPONSE = 128

;; The bit that makes a command read.
CLOCK_COMMAND_READ = 128

;; The bit of <ClockControl> that starts a transfer, and stays set until it ends.
CLOCK_START = 128

;; The firmware function that shows memory from A1 to A2, a line at a time.
FIRMWARE_EXAMINE = 128

;; The bit for a negative high limit: with <LIMITS_AROUND_ZERO> clear, the low one is negative too.
LIMITS_NEGATIVE = 128

;; Inherit: <Apple2gsFirmware:MODE_PASCAL>
MODE_PASCAL = 128

;; The bit of <MouseStatus> for button 0 down.
MOUSE_BUTTON_0 = 128

;; What <Panel::RowNumbers> has for an empty row, a heading or a row that only shows something.
ROW_WITHOUT_SETTING = 128

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; The firmware function that runs the U command: calls a Toolbox function.
FIRMWARE_CALL_TOOL = 144

;; Inherit: <Apple2gsMonitor:SOFT_ENTRY_CHECK>
SOFT_ENTRY_CHECK = 165

;; What takes a letter shifted left to its code, counted from <Opcodes::LETTER_BASE>, in bits 1-5, below bits 6 and 7
;; set.
LETTER_OFFSET = 190

;; The bits of <EightyColumns::Mode> that must be clear for the 80-column firmware's routines: Pascal's, its hidden
;; cursor and inverse text, Pascal 1.0's, and bit 6. All are set while the firmware is off.
MODE_NOT_BASIC = 214

;; The sound chip's register for its interrupts: bit 7 is clear when an oscillator has one.
SOUND_CHIP_INTERRUPT = 224

;; The first message that <Apple2gsFunctions:ShowCopyright> prints, the machine's name.
MESSAGE_STARTUP = 255

;; Inherit: <Apple2gsFirmware:MODE_INACTIVE>
MODE_INACTIVE = 255

;; What makes the queue empty: $FF for <LastTask>, and 0 for the byte after it.
NO_TASKS = 255

;; The Scheduler's version, 2.0.
SCHEDULER_VERSION = 512

;; The high limit that the mouse starts with.
DEFAULT_MOUSE_LIMIT = 1023

;; The bytes of a text page.
TEXT_PAGE_SIZE = 1024

;; The Toolbox's `SaveScrn`, in the Desk Manager: saves the text screen.
TOOL_SAVE_SCREEN = 2309

;; The Toolbox's `ReadTimeHex`, in the Miscellaneous Tool Set: gives the date and time in eight bytes.
TOOL_READ_TIME = 3331

;; The Toolbox's `InstallCDA`, in the Desk Manager: adds a classic desk accessory.
TOOL_INSTALL_CDA = 3845

;; The unit of the RAM disk's settings, 32 KB.
RAM_DISK_UNIT = 32768

;; The signature of a heartbeat task, in its fourth word.
HEARTBEAT_SIGNATURE = 42330

;; The bits that <GetChecksum> turns over for <SettingsChecksumCheck>.
CHECKSUM_MASK = 43690

;; The ProDOS 8 call's address, whose bytes after a jsr are the call's number and its parameters' address.
PRODOS_ENTRY = 48896

;; The bank that the functions run in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; The disassembler's tables, which the mini-assembler searches too: each opcode's mode, each mode's format and length,
;; and the mnemonics.
.scope Opcodes

;; What <GetLength> adds to an odd opcode's nibble of <Opcodes::Modes>: only modes from here up have odd opcodes.
ODD_MODE = 8

;; The bit of an entry of <Opcodes::Lengths> for "[" and "]" in place of "(" and ")".
BRACKETS = 64

;; The character a packed mnemonic letter counts from: 0 is "?", 2 is "A" and 27 is "Z".
LETTER_BASE = 191

.endscope

.scope Opcodes continued
.scope Mode

IMMEDIATE_BYTE = 0

DIRECT_Y = 1

RELATIVE = 2

RELATIVE_LONG = 3

INDIRECT = 4

DIRECT_INDIRECT = 5

INDEXED_INDIRECT = 6

UNUSED = 7

IMMEDIATE = 8

ABSOLUTE = 9

LONG = 10

DIRECT = 11

IMPLIED = 12

DIRECT_X = 13

ABSOLUTE_X = 14

ABSOLUTE_Y = 15

INDIRECT_INDEXED = 16

DIRECT_INDEXED_INDIRECT = 17

LONG_X = 18

STACK = 19

STACK_INDIRECT_INDEXED = 20

LONG_INDIRECT_INDEXED = 21

LONG_INDIRECT = 22

.endscope
.endscope

.scope ClockRows

;; The month.
Month = $00

.endscope

;; The Control Panel's memory in page zero.
.scope Panel

;; The screen, of `Screens`.
Screen = $00

.endscope

.scope RamDiskRows

;; The smallest size.
Minimum = $00

.endscope

.scope Screens

;; The type of the display, its columns and its colors.
Display = $00

.endscope

.scope ClockRows continued

;; The day.
Day = $01

.endscope


;; Inherit: <Apple2gsFirmware:LOC1>
LOC1 = $01

.scope Panel continued

;; The row to work on, from 0.
Row = $01

.endscope

.scope RamDiskRows continued

;; The largest size.
Maximum = $01

.endscope

.scope Screens continued

;; The volume and the pitch.
Sound = $01

.endscope

.scope ClockRows continued

;; The year.
Year = $02

.endscope

.scope Panel continued

;; The row to print inverse.
InverseRow = $02

.endscope

.scope RamDiskRows continued

;; The largest size that can be selected.
Largest = $02

.endscope

.scope Screens continued

;; The speed.
Speed = $02

.endscope

.scope ClockRows continued

;; The date's format.
DateFormat = $03

.endscope

.scope RamDiskRows continued

;; An empty row.
Blank = $03

.endscope

.scope Screens continued

;; The date and the time.
Clock = $03

.endscope

.scope ClockRows continued

;; An empty row.
Blank = $04

.endscope

.scope Panel continued

;; How many rows the screen has.
RowCount = $04

.endscope

.scope RamDiskRows continued

;; The heading "RAM Status".
Status = $04

.endscope

.scope Screens continued

;; The languages, the keyboard and the mouse.
Options = $04

.endscope

.scope ClockRows continued

;; The hour.
Hour = $05

.endscope

.scope Panel continued

;; The first value that is too high for the row's setting.
ValueLimit = $05

.endscope

.scope RamDiskRows continued

;; The RAM disk's size.
Size = $05

.endscope

.scope Screens continued

;; What each slot has.
Slots = $05

.endscope

.scope ClockRows continued

;; The minute.
Minute = $06

.endscope


;; The address of the character that <Apple2gsFunctions:PrintMessage> prints, two bytes; the third is the bank.
MessageAddress = $06

.scope RamDiskRows continued

;; The memory in use.
Used = $06

.endscope

.scope Screens continued

;; The port in slot 1.
Printer = $06

.endscope

.scope ClockRows continued

;; The second.
Second = $07

.endscope

.scope RamDiskRows continued

;; The free memory.
Free = $07

.endscope

.scope Screens continued

;; The port in slot 2.
Modem = $07

.endscope

.scope ClockRows continued

;; The time's format.
TimeFormat = $08

.endscope

.scope Screens continued

;; The RAM disk's sizes.
RamDisk = $08

.endscope

.scope Panel continued

;; The address that <RestoreScreenHoles> goes through, a word.
HolePointer = $09

.endscope

.scope Screens continued

;; An empty row of the menu.
Blank = $09

;; The menu itself. Its last row, "Quit", has the same number.
Menu = $0A

.endscope

.scope Panel continued

;; The screen holes that <RestoreScreenHoles> puts back, 16 bytes.
SavedHoles = $0B

;; A number of bytes, a long, for <PrintRowKilobytes> and <GetRowValue>.
Bytes = $1B

;; What <ScreenFlags> has for the screen.
Flags = $1F

.endscope


;; Inherit: <Apple2gsFirmware:CV>
CV = $25

;; The format typed, in the bits of <Opcodes::Formats>.
TypedFormat = $2C

.scope Panel continued

;; Bit 7 clear when <PrintDecimalWord> prints blanks for the zeros before a number. It is over the Monitor's
;; <CommandPosition>.
KeepNoZeros = $34

.endscope


;; The opcode to try, and then the one to store; before that, the letters or the format positions left to read.
TriedOpcode = $3D

.scope Panel continued

;; The number for <PrintDecimalWord>, a word.
Number = $3E

.endscope


;; Set to <Opcodes::BRACKETS> when the operand has a bracket.
TypedBrackets = $3E

;; The packed mnemonic typed, two bytes: the bits of <Opcodes::MnemonicsHigh> and <Opcodes::MnemonicsLow>.
TypedMnemonic = $42

.scope Panel continued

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

;; The month in <Time>.
Month = $64

;; The date and the time, a byte for each row of the clock's screen but the empty one: the month and the day from 0, the
;; year from 1900 or 2000, <DateFormat>, the hour, the minute, the second and <TimeFormat>.
Time = $64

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

.endscope


;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; Where it keeps its code in page zero: what <MonitorStub> holds, up to <MonitorStubBank>.
MonitorStubCode = $F7

;; The address of the error's message, three bytes, in page zero.
ErrorMessage = $FB

;; The address in the code of <MonitorStub> that Control-Y goes to.
MonitorStubReturn = $FB

;; Where <ShowFatalError> keeps the length of the message, plus one.
ErrorMessageEnd = $FF

;; The bank in the code of <MonitorStub>.
MonitorStubBank = $FF

;; The number that <WriteDigits> writes, high byte first, after the line in <InputBuffer>.
LineNumberHigh = $0220

;; The low byte of the number at <LineNumberHigh>.
LineNumberLow = $0221

;; Where a disk operating system puts a jump to its warm start.
WarmStartJump = $03D0

;; AppleSoft's jump for the & statement.
AmpersandJump = $03F5

;; The low byte of the low limit that a program gives CLAMPMOUSE.
ClampLow = $0478

.scope EightyColumns

;; Inherit: <Apple2gsFirmware:EightyColumns::LastCursorColumn>
LastCursorColumn = $047B

.endscope


;; The mouse's X position, with <MouseXHigh>.
MouseX = $047C

;; The low byte of the high limit that a program gives CLAMPMOUSE.
ClampHigh = $04F8

.scope EightyColumns continued

;; Inherit: <Apple2gsFirmware:EightyColumns::Mode>
Mode = $04FB

.endscope


;; The mouse's Y position, with <MouseYHigh>.
MouseY = $04FC

;; The high byte of <ClampLow>.
ClampLowHigh = $0578

.scope EightyColumns continued

;; Inherit: <Apple2gsFirmware:EightyColumns::CursorColumn>
CursorColumn = $057B

.endscope


;; The high byte of <MouseX>.
MouseXHigh = $057C

;; Where line <APPLE_LINE> of the text screen starts.
AppleLineBase = $05A8

;; The high byte of <ClampHigh>.
ClampHighHigh = $05F8

.scope EightyColumns continued

;; Inherit: <Apple2gsFirmware:EightyColumns::CursorLine>
CursorLine = $05FB

.endscope


;; The high byte of <MouseY>.
MouseYHigh = $05FC

;; Bits 7 and 6 have the signs of the Y position's limits: <LIMITS_NEGATIVE> and <LIMITS_AROUND_ZERO>.
MouseLimitsY = $067C

;; The high byte that the position being limited had before it moved.
MouseOldHigh = $06FC

;; The mouse's status: its buttons, whether it moved, and its interrupts.
MouseStatus = $077C

;; The mouse card's mode, in the screen hole of its slot: 0 when it is off.
MouseMode = $07F8

;; Bits 7 and 6 have the signs of the X position's limits, as <MouseLimitsY> does for Y. Bits 0-3 are the mouse's mode,
;; <MouseMode> for slot 4.
MouseLimitsX = $07FC

;; Makes the AppleTalk network's memory ready at power-up: goes to <Apple2gsAppleTalk:PrepareNetwork>.
PrepareNetwork = $1C00

;; Inherit: <Apple2gsSmartPort:StartDiskPort>
StartDiskPort = $6540

;; Synchronizes with the ADB microcontroller and gives it the settings, or shows a fatal error.
ResetAdb = $84FC

;; Asks the ADB microcontroller for the character sets and keyboard layouts that it has, for the settings' lists, and
;; gives it the settings.
SendAdbSettings = $85CB

.scope ListInstructions

;; Where all but a jsl goes that is not a call to ProDOS 8.
NoCall = $ABC0

.endscope


;; The register that sets color or monochrome: bit 7 set for monochrome.
MonochromeSelect = $C021

;; The text's color in bits 7-4, and its background's in bits 3-0.
TextColors = $C022

;; The video chip's interrupts: bit 7 set for any, bit 6 for the clock's second, bit 5 for the scan line and bit 4 for
;; the external one. Bits 2-0 turn the three on, in the same order.
VgcInterrupts = $C023

;; What the ADB microcontroller sent last: the bits of <ADB_RESPONSE> and the names after it.
AdbData = $C026

;; The keyboard's interrupt and mode register (KMSTATUS): bit 4 lets the ADB microcontroller's data interrupt.
KeyboardMouseStatus = $C027

;; The video graphics controller's register: bit 7 shows Super Hi-Res, and bit 0 lets the bank address choose the
;; auxiliary memory.
VideoMode = $C029

;; The character set's language in bits 7-5, bit 4 set for 50 Hz, and bit 3 set to use the language.
LanguageSelect = $C02B

;; The slot register: a bit for each slot but 3, set when it has the card's ROM, clear for the built-in device's.
SlotRomSelect = $C02D

;; Clears the clock's interrupt when bit 6 of what is written is clear, and the scan line's by bit 5.
VgcInterruptsOff = $C032

;; The byte to or from the clock chip.
ClockData = $C033

;; The clock chip's transfers in bits 7-5, and the border's color in bits 3-0.
ClockControl = $C034

;; The shadow register: a bit for each part of the video memory, set to stop its copy to the slow banks.
ShadowRegister = $C035

;; The speed register: bit 7 is the fast speed, and bits 0-3 slow the machine down while the disk motors of slots 4-7
;; run.
SpeedRegister = $C036

;; The serial chip's commands and status for channel A: a register's number first, then the register.
SccCommandA = $C039

;; The serial chip's data for channel B.
SccDataB = $C03A

;; The serial chip's data for channel A.
SccDataA = $C03B

;; The sound control register: the volume in bits 0-3.
SoundControl = $C03C

;; The byte to or from the sound chip or its memory. A read gives what the read before it asked for.
SoundData = $C03D

;; The address in the sound chip or its memory, a word.
SoundAddress = $C03E

;; The Mega II's interrupt enables: bit 3 is the vertical blanking's.
MegaInterruptEnable = $C041

;; The Mega II's interrupt flags, whose bit 5 is annunciator 3.
MegaInterruptFlags = $C046

;; Any access clears the interrupts of vertical blanking and the quarter-second timer.
MegaInterruptsOff = $C047

;; The state register: the language card's and the auxiliary memory's switches in one byte.
StateRegister = $C068

;; Goes to the firmware's BRK handler, in native mode.
NativeBreakEntry = $C071

;; An rti in bank $00, in the interrupt vectors' code.
InterruptReturn = $C072

;; Goes to the firmware's interrupt handler, for an IRQ in either mode or a BRK in emulation mode.
InterruptEntry = $C074

;; Goes to the firmware's ABORT handler.
AbortEntry = $C079

;; Goes to the firmware's COP handler.
CoprocessorEntry = $C07B

;; The entry of slot 3, for the built-in firmware or a card.
Slot3Entry = $C300

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

;; Inherit: <Apple2gsFirmware:StartBlink>
StartBlink = $C3EA

;; Inherit: <Apple2gsSlots:MouseSlot::SetMouse>
SetMouse = $C459

;; Inherit: <Apple2gsSlots:MouseSlot::InitMouse>
InitMouse = $C491

;; Inherit: <Apple2gsSlots:MouseSlot::ReadMouseData>
ReadMouseData = $C4D2

;; Starts the machine from the AppleTalk network, in slot 7's built-in ROM.
StartFromNetwork = $C7E0

;; Inherit: <Apple2gsFirmware:SetSlot3Hooks::Input>
SetFirmwareInput = $C832

;; Inherit: <Apple2gsFirmware:CharacterIo::Output>
TextOutput = $C850

;; Inherit: <Apple2gsFirmware:CharacterIo::InputKey>
InputKey = $C854

;; Inherit: <Apple2gsFirmware:SyncCursor>
SyncCursor = $C973

;; Inherit: <Apple2gsFirmware:CursorLeft>
CursorLeft = $C99B

;; Inherit: <Apple2gsFirmware:CursorToLineEnd>
CursorToLineEnd = $C9A4

;; Inherit: <Apple2gsFirmware:RowBase>
RowBase = $CA64

;; Inherit: <Apple2gsFirmware:Control::ScrollUp>
ScrollUp80 = $CB84

;; Inherit: <Apple2gsFirmware:Control::ClearToEndOfWindow>
ClearWindowRest80 = $CC1B

;; Inherit: <Apple2gsFirmware:Control::HomeAndClear>
HomeAndClear80 = $CC37

;; Inherit: <Apple2gsFirmware:Control::ClearToEndOfLine>
ClearLineRest80 = $CC40

;; Inherit: <Apple2gsFirmware:Control::ClearLineFrom>
ClearLineFrom80 = $CC43

;; Inherit: <Apple2gsFirmware:Control::ClearLineFrom::Store40>
StoreBlanks40 = $CC4E

;; Turns 80 columns and the firmware off: part of <Apple2gsFirmware:QuitFirmware>, after its check for Pascal.
QuitWithoutCheck = $CCEB

;; Inherit: <Apple2gsFirmware:QuitFirmware>
QuitFirmware = $CD19

;; Inherit: <Apple2gsFirmware:LineBase>
LineBase = $CD97

;; Inherit: <Apple2gsFirmware:LineBase::Row>
LineBaseRow = $CD9C

;; Inherit: <Apple2gsFirmware:Upshift>
Upshift = $CDAD

;; Inherit: <Apple2gsFirmware:Screen::ReadAtCursor>
ReadAtCursor = $CDB8

;; Inherit: <Apple2gsFirmware:Screen::ShowCursor>
ShowCursor = $CEC9

;; Inherit: <Apple2gsFirmware:Screen::ShowCursor::InvertCursor>
InvertCursor = $CED2

;; Inherit: <Apple2gsFirmware:WaitWithCursor>
WaitWithCursor = $CEFC

;; Inherit: <Apple2gsFirmware:TakeKey>
TakeKey = $CF74

;; Releases the $C800 expansion ROM: reading or writing it deselects every slot's.
;; Also: CLRROM (A2RM79, IIEROM82, IIETRM85)
ExpansionRomOff = $CFFF

;; AppleSoft's CHKCOM: takes a comma from the program, or stops with a syntax error.
;; <Apple2gsMonitor:ReadHorizontalLine> calls it.
BasicTakeComma = $DEBE

;; BASIC's cold start, which clears its program.
;; Also: BASIC (A2RM78, A2RM79, IIEROM82, IIETRM85)
BasicColdStart = $E000

;; BASIC's warm start, <BasicColdStart>'s second entry: it keeps the program in memory.
;; Also: BASIC2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
BasicWarmStart = $E003

;; AppleSoft's GETBYT: evaluates an expression into X, a byte. <Apple2gsMonitor:ReadHorizontalLine> calls it.
BasicReadByte = $E6F8

;; AppleSoft's jump to its ILLEGAL QUANTITY error, near its lo-res statements.
BasicRejectLine = $F206

;; Where AppleSoft puts a lo-res line's endpoints in order and reads its row.
BasicOrderLine = $F20C

;; Gets half of a byte: part of <Apple2gsMonitor:LowRes::ReadColor>.
;; In: A = the byte, carry = set for its high nibble, clear for the low one
;; Out: A = the nibble
;; Keeps: X, Y
PickNibble = $F879

;; Moves the high four bits of A to the low four: part of <Apple2gsMonitor:LowRes::ReadColor>, after its test.
;; In: A = the byte
;; Out: A = its high nibble
HighNibble = $F87B

;; Inherit: <Apple2gsMonitor:SetFirmwareDataBank>
SetFirmwareDataBank = $F882

;; Inherit: <Apple2gsMonitor:CallFirmware::EmulationReturn>
EmulationReturn = $F8B5

;; Inherit: <Apple2gsMonitor:NativeReturn>
NativeReturn = $F8D4

;; Inherit: <Apple2gsMonitor:PrintThreeBlanks::XBlanks>
PrintXBlanks = $F94A

;; Inherit: <Apple2gsMonitor:NextInstruction>
GetNextAddress = $F953

;; Adds a signed byte to PC: part of <Apple2gsMonitor:NextInstruction>.
;; In: A = the byte, carry = set for one more
;; Out: A = the sum's low byte, Y = its high byte
AddToPc = $F956

;; Inherit: <Apple2gsMonitor:ToggleTextPage2Copy>
ToggleTextPage2 = $F962

;; Puts <SlotRomSettings> in <SlotRomSelect>, and sets the speed register: part of
;; <Apple2gsMonitor:Startup::RestoreSlotsAndSpeed>, after its cli.
RestoreSlotsAndSpeed = $F9E1

;; Inherit: <Apple2gsMonitor:Startup::CheckSlot3Rom>
CheckSlot3Rom = $FA2B

;; Jumps through <BreakVector>: the last instruction of <Apple2gsMonitor:Break>.
JumpThroughBreakVector = $FA56

;; The ROM's version, which <Apple2gsMonitor:IdentifyMachine> gives a program in Y.
VersionByte = $FB59

;; Inherit: <Apple2gsMonitor:NextInRangeAndTarget>
NextInRangeAndTarget = $FCB4

;; Inherit: <Apple2gsMonitor:NextInputCharacter>
NextInputCharacter = $FCCA

;; Inherit: <Apple2gsMonitor:CallUserIrq>
CallUserIrq = $FD3D

;; Inherit: <Apple2gsMonitor:GetLineAfterReturn>
GetLineAfterReturn = $FD67

;; Prints Y and X as an address, and a colon: part of <Apple2gsMonitor:PrintAddress>, after its carriage return.
;; In: Y = the high byte, X = the low byte
PrintAddressYX = $FD99

;; Inherit: <Apple2gsMonitor:PrintHexByte>
PrintHexByte = $FDDA

;; Inherit: <Apple2gsMonitor:CharacterOut>
CharacterOut = $FDED

;; What <UserCommandVector> starts as: goes to <UserJump> in emulation mode.
CallUserCommand = $FE19

;; Inherit: <Apple2gsMonitor:ResetScreenAndHooks>
ResetScreenAndHooks = $FE43

;; Inherit: <Apple2gsMonitor:Commands::ToggleText>
ToggleText = $FE4E

;; Inherit: <Apple2gsMonitor:SetPcFromA1>
SetPcFromA1 = $FE62

;; Inherit: <Apple2gsMonitor:Commands::GetLineMask>
GetLineMask = $FE75

;; Inherit: <Apple2gsMonitor:SetNormal>
SetNormal = $FE84

;; Inherit: <Apple2gsMonitor:EnterMonitor>
EnterMonitor = $FF65

;; Inherit: <Apple2gsMonitor:CommandLine>
CommandLine = $FF69

;; Inherit: <Apple2gsMonitor:CommandLine::KeepRegisters>
KeepRegisters = $FF6C

;; Inherit: <Apple2gsMonitor:RestoreSpeed>
RestoreSpeed = $FFD6

;; The low byte of the stack pointer for main memory's page one, which the firmware keeps in auxiliary memory's.
EmulationStack = $10100

;; Text page two in bank $E0. <PowerUp> fills it and the page's length after it.
TextPage2Slow = $E00800

;; Whether the routine of <DecrementBusyVector> is running the queue's tasks: 0 when it is not.
SchedulerRunning = $E01DDE

;; The queue: the addresses of up to <MAXIMUM_TASKS> tasks, <TASK_SIZE> bytes each, the next to run first.
SchedulerTasks = $E01DDF

;; The number of the queue's last task, from 0, or $FF when there is none.
LastTask = $E01DEF

;; The Toolbox's dispatcher: calls the function whose number is in X, in native mode with 16-bit registers.
;; Also: DISPATCH1 (IIGSFR87)
ToolDispatcher = $E10000

;; The first vector that <Apple2gsFunctions:InitVectors> copies from <VectorTable1>: the interrupt manager's.
;; Also: INTMGRV (IIGSFR87)
InterruptVectors = $E10010

;; The vector of a COP.
;; Also: COPMGRV (IIGSFR87)
CoprocessorVector = $E10014

;; The vector of an ABORT.
;; Also: ABORTMGRV (IIGSFR87)
AbortVector = $E10018

;; The vector of the machine's failure, which starts as <Apple2gsFunctions:ShowFatalError>.
;; Also: SYSDMGRV (IIGSFR87)
SystemDeathVector = $E1001C

;; The first vector that <Apple2gsFunctions:InitVectors> starts as <Apple2gsFunctions:DefaultVector>: <NetworkVector>.
DefaultVectors = $E10020

;; The vector of the AppleTalk network's interrupt. The Firmware Reference calls it IRQ.APTALK.
NetworkVector = $E10020

;; The vector of the serial ports' interrupt. The Firmware Reference calls it IRQ.SERIAL.
SerialVector = $E10024

;; The vector of the scan line interrupt. The Firmware Reference calls it IRQ.SCAN.
ScanLineVector = $E10028

;; The vector of the sound chip's interrupt. The Firmware Reference calls it IRQ.SOUND.
SoundVector = $E1002C

;; The vector of the vertical blanking interrupt. The Firmware Reference calls it IRQ.VBL.
VerticalBlankVector = $E10030

;; The vector of the mouse's interrupt. The Firmware Reference calls it IRQ.MOUSE.
MouseVector = $E10034

;; The vector of the quarter-second timer's interrupt. The Firmware Reference calls it IRQ.QTR.
QuarterSecondVector = $E10038

;; The vector of the keyboard's interrupt. The Firmware Reference calls it IRQ.KBD.
KeyboardVector = $E1003C

;; The vector of the response to an ADB command. The Firmware Reference calls it IRQ.RESPONSE.
ResponseVector = $E10040

;; The vector of an ADB device that asks for service. The Firmware Reference calls it IRQ.SRQ.
ServiceRequestVector = $E10044

;; The vector of Control-Apple-Escape. The Firmware Reference calls it IRQ.DSKACC.
DeskManagerVector = $E10048

;; The vector of the flush of the keyboard's buffer. The Firmware Reference calls it IRQ.FLUSH.
FlushVector = $E1004C

;; The vector of the ADB microcontroller's abort interrupt, which starts as <MicroInterrupt>. The Firmware Reference
;; calls it IRQ.MICRO.
MicroVector = $E10050

;; The vector of the clock's second. The Firmware Reference calls it IRQ.1SEC.
SecondVector = $E10054

;; The vector of the video chip's external interrupt. The Firmware Reference calls it IRQ.EXT.
ExternalVector = $E10058

;; The vector of any other interrupt. The Firmware Reference calls it IRQ.OTHER.
OtherVector = $E1005C

;; The vector that adds 1 to the busy word, for code that cannot be called again while it runs.
;; Also: INCBUSYFLG (IIGSFR87)
IncrementBusyVector = $E10064

;; The vector that subtracts 1 from the busy word.
;; Also: DECBUSYFLG (IIGSFR87)
DecrementBusyVector = $E10068

;; The vector of the bell: a routine that returns with the carry clear has rung it, and set, wants the firmware's.
;; Also: BELLVECTOR (IIGSFR87)
BellVector = $E1006C

;; The vector of a BRK, COP or ABORT, for a debugger: a routine that returns with the carry clear has dealt with it, and
;; set, wants the user's BRK handler.
;; Also: BREAKVECTOR (IIGSFR87)
DebuggerVector = $E10070

;; The vector of the T command: a routine that returns with the carry set wants "Trace" printed.
;; Also: TRACEVECTOR (IIGSFR87)
TraceVector = $E10074

;; The vector of the S command: a routine that returns with the carry set wants "Step" printed.
;; Also: STEPVECTOR (IIGSFR87)
StepVector = $E10078

;; The vector to `FindRomTools`, for a ROM card with tools. ROM 00 does not look for one.
RomToolsVector = $E1007C

;; The first vector that <Apple2gsFunctions:InitVectors> copies from <VectorTable2>: the write to the battery-powered
;; memory.
;; Also: TOWRITEBR (IIGSFR87)
FirmwareVectors = $E10080

;; Inherit: <FirmwareVectors>
WriteSettingsVector = $E10080

;; The vector to <ApplySettings>.
ApplySettingsVector = $E10094

;; The vector to <Apple2gsFunctions:PrintMessage>, called far.
;; Also: TOPRINTMSG8 (IIGSFR87)
PrintMessageVector = $E10098

;; The vector of the Monitor's Control-Y command, a JML that a program may change; at first it goes back to
;; <Apple2gsMonitor:Commands::UserFromVector>.
;; Also: CTRLYVECTOR (IIGSFR87)
UserCommandVector = $E100A0

;; The first byte after the vectors, which <Apple2gsFunctions:InitVectors> clears up to <MessagePointer>.
FreeVectors = $E100A8

;; The address of the table of messages, three bytes.
;; Also: MSGPOINTER (IIGSFR87)
MessagePointer = $E100C0

;; The Mega II's interrupts that were on when the interrupt handler looked: bits of <MegaInterruptFlags>.
MegaInterruptsSeen = $E100C3

;; What the interrupt handler read from <AdbData>.
AdbDataSeen = $E100C4

;; What the interrupt handler read from <KeyboardMouseStatus>.
AdbStatusSeen = $E100C5

;; The interrupts to call the user's handler for: a bit goes out at the top after each call.
UserInterrupts = $E100C6

;; The volume that the firmware puts in <SoundControl>.
SoundVolume = $E100CA

;; How many interrupts the firmware is handling. <RestoreProgram> counts it down, so <Go> counts it up first.
InterruptDepth = $E100CB

;; What the interrupt handler read from the sound chip's <SOUND_CHIP_INTERRUPT>.
SoundInterruptSeen = $E100CC

;; A byte that <Apple2gsFunctions:InitVectors> clears. In ROM 00 it is not 0 without a sound chip, and the interrupt
;; handler looks at it.
FirmwareFlagD6 = $E100D6

;; Not 0 when the user's handler gets every vertical blanking interrupt: the mouse firmware sets it, with the mode bit
;; that asks for one.
VerticalBlankForUser = $E100D7

;; The busy word: how many times code that cannot be called again while it runs has said that it runs.
BusyWord = $E100FF

;; Not 0 when the serial chip interrupted and the network's or the ports' vector left it for the user's handler.
SerialForUser = $E10101

;; The bits of <SCC_INTERRUPT_PENDING> for the port that has the network, 0 for none.
NetworkInterrupts = $E10103

;; The bits of <SCC_INTERRUPT_PENDING> for the ports that the firmware serves.
SerialInterrupts = $E10104

;; The first two bytes that the interrupt handler read from the network's port.
NetworkData = $E10105

;; A, a word, the first of the registers that a BRK saved and <RestoreProgram> takes.
BreakAccumulator = $E10108

;; The Toolbox's text of the time, for <PrintTime>: over the registers above, so that ROM 00's and ROM 01's <Resume> no
;; longer has the program's stack pointer.
TimeText = $E10108

;; X, a word.
BreakX = $E1010A

;; Y, a word.
BreakY = $E1010C

;; The stack pointer, a word, with the address and flags for an rti still on the stack.
BreakStack = $E1010E

;; D, a word.
BreakDirect = $E10110

;; P.
BreakProcessor = $E10112

;; The data bank.
BreakDataBank = $E10113

;; The mode in bit 0: 1 when emulation mode was on.
BreakEmulation = $E10114

;; The program bank.
BreakProgramBank = $E10115

;; The address after the BRK and the byte that follows it.
BreakProgramCounter = $E10116

;; The state register.
BreakState = $E10118

;; The shadow register.
BreakShadow = $E10119

;; The speed register.
BreakSpeed = $E1011A

;; The slot whose $C800 ROM was selected, from <ExpansionRomSlot>.
BreakSlot = $E1011B

;; A, a word, and after it X and Y.
SavedAccumulator = $E10120

;; S.
SavedStack = $E10126

;; D.
SavedDirect = $E10128

;; P.
SavedProcessor = $E1012A

;; B, the data bank.
SavedDataBank = $E1012B

;; K, the program bank.
SavedProgramBank = $E1012C

;; M: the state register. ROM 00's and ROM 01's <Go> and <Resume> take the language card's bank from L instead.
SavedMachine = $E1012D

;; Q: the shadow register, with the speed's fast bit in bit 7.
SavedQuagmire = $E1012E

;; L: the language card's bank, 0 for bank 1 and 1 for bank 2.
SavedLanguageBank = $E1012F

;; m: 1 for an 8-bit A.
SavedAccumulatorWidth = $E10130

;; x: 1 for 8-bit X and Y.
SavedIndexWidth = $E10131

;; e: 1 for emulation mode.
SavedEmulation = $E10132

;; F: the mask for the characters that commands store as text.
TextFilter = $E10133

;; The character that Control-^ gave the cursor, or the firmware's own: $FF in 40 columns and 0 in 80.
CursorCharacter = $E10134

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <Apple2gsMonitor:CheckCursorTaken> clears it.
OutputState = $E10136

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = $E10137

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = $E10138

;; Not 0 while <Apple2gsFunctions:ShowBreak> prints the instruction, for <ReadMemory> to take the program's memory as it
;; was.
ShowingBreak = $E10139

;; The address that a program starts at, a word.
SavedProgramCounter = $E1013A

;; The firmware's stack pointer while a program that <Go> or <Execute> called runs, a word.
FirmwareStack = $E1013C

;; How many bytes <CallTool> pushes for the function. It is at the address of <FirmwareStack>.
ToolParameterBytes = $E1013C

;; How many bytes the function leaves for <CallTool> to print.
ToolResultBytes = $E1013D

;; The bank of the address before a command's "<", or of the number just typed.
TypedBank = $E1013E

;; The bank of a command's destination, which "<" sets: the bank of <Address4>.
DestinationBank = $E1013F

;; The high word of a command's number; <Address2> has the low one.
NumberHigh = $E10140

;; Bit 7: whether the Option key was down when the firmware reset the keyboard.
;;
;; The Monitor's commands use the byte for a number's fourth byte later.
OptionKeyAtPowerUp = $E10141

;; How many digits the last number had.
NumberDigits = $E10142

;; The operand's length, with <Opcodes::BRACKETS>: what an entry of <Opcodes::Lengths> must be.
TypedLength = $E10142

;; Whether the next `PR#` or `IN#` starts the printer port with the Control Panel's settings: 0 for yes. The serial
;; firmware sets it at `PR#` and `IN#` and clears it with a character. The port's screen clears it, in ROM 00 and ROM 01
;; when Return keeps its settings and in ROM 03 with each change, and <Apple2gsFunctions:ResetMemory> clears it and the
;; next.
PrinterPortFlag = $E10143

;; The modem port's, as <PrinterPortFlag>.
ModemPortFlag = $E10144

;; Inherit: <Apple2gsFirmware:BlinkCount>
BlinkCount = $E10145

;; The high word of the number before a command's character.
FirstNumberHigh = $E10146

;; The bell's bits, which <BellTone> turns through, a word.
BellBits = $E10169

;; How many times <BellTone> still goes around, a word.
BellCount = $E1016B

;; The bell's pitch, a word.
BellPitch = $E1016D

;; The bell's volume, which goes down to 0.
BellVolume = $E1016F

;; The heartbeat task that copies text page two, for <Apple2gsMonitor:ToggleTextPage2Copy>. The firmware builds it in
;; memory at reset.
TextPage2Task = $E10170

;; Whether <AlternateDisplayMode> turned the copying of text page two on: $FF for on. It is after <TextPage2Task>, and
;; <Apple2gsFunctions:ResetMemory> clears it.
TextPage2TaskFlag = $E1017C

;; Whether the Monitor and the Memory Peeker are desk accessories: <ACCESSORIES_WANTED> and <ACCESSORIES_IN_LIST>.
AccessoryFlags = $E1017D

;; The low limits: X's, then Y's, 16 bits each.
MouseLowLimits = $E102B8

;; The high limits: X's, then Y's, 16 bits each.
MouseHighLimits = $E102BC

;; The Control Panel's setting for the printer port's device in ROM 03: 0 is a printer, 1 a modem and 2 AppleTalk.
SettingPrinterDevice = $E102C0

;; The first setting.
Settings = $E102C0

;; The modem port's, as <SettingPrinterDevice>.
SettingModemDevice = $E102CC

;; The Control Panel's setting for a monochrome screen: 1 for monochrome.
SettingMonochrome = $E102D8

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's color for text.
SettingTextColor = $E102DA

;; The Control Panel's color for the background.
SettingBackground = $E102DB

;; The Control Panel's color for the border.
SettingBorder = $E102DC

;; The Control Panel's setting for 50 or 60 Hz: 1 for 50.
SettingFrequency = $E102DD

;; The Control Panel's sound volume.
SettingVolume = $E102DE

;; The Control Panel's pitch for the bell.
SettingPitch = $E102DF

;; The Control Panel's slots, one byte each from slot 1's at 1: 0 for the built-in firmware, and 1 for a card. In ROM 03
;; slots 1 and 2 also have 2 for AppleTalk and 3 for the other port, but slot 1's own value is at `SettingSlot1`.
SettingSlots = $E102E0

;; The Control Panel's system speed: 1 for fast.
SettingSpeed = $E102E0

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; The Control Panel's display language.
SettingLanguage = $E102E9

;; The Control Panel's format for the date.
SettingDateFormat = $E102F4

;; The Control Panel's format for the time: 1 for 24 hours.
SettingTimeFormat = $E102F5

;; The RAM disk's smallest size, in units of 32 KB, and after it the largest.
SettingRamDiskMinimum = $E102F6

;; How many display languages the machine has.
SettingLanguageCount = $E102F8

;; The numbers of the display languages that the machine has.
SettingLanguages = $E102F9

;; How many keyboard layouts the machine has.
SettingLayoutCount = $E10301

;; The numbers of the keyboard layouts that the machine has.
SettingLayouts = $E10302

;; The checksum of the memory before it, a word.
SettingsChecksum = $E103BC

;; The checksum with the bits of <CHECKSUM_MASK> turned over, a word.
SettingsChecksumCheck = $E103BE

;; How many readings <ReadTime> has started.
ClockReadings = $E103E0

;; The clock's time, the seconds since the start of 1904 in four bytes, lowest first.
ClockTime = $E103E1

;; The time for <WriteTime> to set, as <ClockTime> has it.
ClockNewTime = $E103E5

;; A byte for each serial port, not 0 while the firmware has buffers for it. <PowerUp> clears both once the Toolbox has
;; started.
PortBuffersMade = $E10FFE

;; A byte that <PowerUp> clears when the Toolbox fails to start.
ToolsLoadedFlag = $E115FF

;; The sound volume for the Toolbox, in bits 7-4.
ToolVolume = $E11DB0

;; The Super Hi-Res screen's first byte.
SuperHiResScreen = $E12000

;; The ROM's signature, in a card at $F80000: `RomToolsName`.
RomToolsSignature = $F80000

;; Where the version word of a ROM's tools is.
RomToolsVersion = $F80008

;; The routine that starts a ROM's tools.
RomToolsStart = $F80020

;; Starts the Toolbox: it returns with the carry set for an error.
StartTools = $FE0000

;; Adds the Memory Peeker to the classic desk accessories.
InstallMemoryPeeker = $FF1800

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FF1C03

;; The address of each message, by number, for <PrintMessage>: <MessagePointer> starts as this table's address.
;;
;; Most messages are in `PanelMessages`. The credits, and what the screen shows as the machine starts, are in
;; Startup.asm.
MessageTable = $FF86BB

;; The low byte of where `SettingMessages` has the screen's settings. The RAM disk's screen, whose values are numbers,
;; has the next table's first byte in ROM 00 and ROM 01, and 0 in ROM 03.
ScreenMessages = $FF88C5

;; The low byte of where <SettingLimits>, or <ClockLimits>, has the screen's settings.
ScreenLimits = $FF88CD

;; The low byte of where <SettingDefaults> has the screen's settings.
ScreenDefaults = $FF88D6

;; The low byte of where <Settings> has the screen's settings.
ScreenSettings = $FF88DF

;; The rows without a setting to change, a bit each from row 0 in bit 0.
RowsWithoutSettings = $FF88E8

;; The bits from <SCREEN_ROWS> on for each screen.
ScreenFlags = $FF88FE

;; The message with the name of the first row, for each screen from <Screens::Display> to <Screens::RamDisk>, and the
;; mouse's in ROM 03.
FirstRowMessages = $FF8909

;; The message with the name of each setting's first value. The other values' follow it.
.scope SettingMessages

;; The ports' twelve settings: the device, the line length, four that are off or on, the baud rate, the data and stop
;; bits, the parity, and three handshakes that are off or on.
Port = $FF8912

;; The display's: the type, the columns, the three colors, a "No" for the standards, and the frequency.
Display = $FF891E

;; The options': the display language, the keyboard layout, the buffering, the repeat speed and delay, the double click,
;; the cursor's flash, the capitals, the fast keys, the dual speed keys, and the mouse's speed. ROM 03 has the double
;; click with the mouse, and no speed for that.
Options = $FF8925

;; The volume and the pitch.
Sound = $FF8930

;; The slots from slot 1 on, and the startup slot. ROM 03 has these in its messages $100 and up.
Slots = $FF8932

;; The formats of the date and of the time.
Formats = $FF893A

;; The system speed.
Speed = $FF893C

.endscope


;; The first value that is too high for each setting. <ReadSettings> has limits of its own for a few of them.
SettingLimits = $FF893D

;; The first value that is too high for each row of the clock's screen but the empty one: the month, the day in a month
;; of 31, the year, the date's format, the hour, the minute, the second, and the time's format.
ClockLimits = $FF8975

;; The days of each month.
MonthLengths = $FF897D

;; The days of February in a leap year, right after the others: month 12.
LeapFebruary = $FF8989

;; Each setting's standard value.
SettingDefaults = $FF898A

;; The messages, as <PrintMessage> takes them.
;;
;; Plain ASCII ends with the character that has bit 7 set. The others start with a count or a 0, have bit 7 set but for
;; MouseText, and end with a 0. Most of those end with the 0 that the next one starts with.
.scope PanelMessages

;; What the Monitor prints before the time.
MonitorTime = $FF89DC

;; For the S command, which ROM 00 and ROM 01 do not have themselves.
MonitorStep = $FF89E2

;; For the T command, which ROM 00 and ROM 01 do not have themselves.
MonitorTrace = $FF89E6

;; What the Monitor's registers show for the language card's bank.
MonitorBank = $FF89EB

;; What comes before a number in decimal.
MonitorDecimal = $FF89F6

;; What comes before a number in hexadecimal. Its end is <MonitorArrow>.
MonitorHex = $FF8A00

;; What comes before a result in hexadecimal.
MonitorArrow = $FF8A03

;; What comes before a Toolbox function's error.
ToolError = $FF8A07

;; The Control Panel's title.
PanelTitle = $FF8A14

;; What comes before the keys at the bottom of the screen.
Select = $FF8A22

;; A disk error at the start.
IoError = $FF8A29

;; The disk has no startup program.
NotStartupDisk = $FF8A37

;; Nothing is connected to the disk port.
NoDevice = $FF8A4E

;; No startup device was found.
CheckStartup = $FF8A66

;; What comes before a fatal error's code.
FatalError = $FF8A7F

;; The top of the frame around the time.
TimeTop = $FF8A96

;; The bottom of the frame around the time.
TimeBottom = $FF8A9B

;; The arrows up and down.
UpDownArrows = $FF8AA0

;; The arrows left and right.
LeftRightArrows = $FF8AA5

;; Return opens a screen.
Open = $FF8AAB

;; Return saves the settings.
Save = $FF8AB5

;; Escape leaves the settings alone.
Cancel = $FF8ABF

;; The sides of the frame around the time.
TimeSides = $FF8ACB

;; The heading of the colors.
ScreenColors = $FF8AD0

;; Why the slots' screen cannot be left: the network has no port.
PortWarning1 = $FF8AE0

;; The rest of <PortWarning1>.
PortWarning2 = $FF8B07

;; The heading of the options for the ADB devices.
AdvancedFeatures = $FF8B2E

;; The heading of the memory's sizes.
RamStatus = $FF8B42

;; What comes before the frequency.
Hertz = $FF8B4F

;; What comes before the memory that the RAM disk can have.
LargestSelectable = $FF8B58

;; The menu that the machine shows when it starts with the Option key down.
StartupMenu = $FF8B70

;; The slider's leftmost place.
Slider0 = $FF8C22

;; The slider's place 1, from 0 at the left.
Slider1 = $FF8C28

;; The slider's place 2, from 0 at the left.
Slider2 = $FF8C2F

;; The slider's place 3, from 0 at the left.
Slider3 = $FF8C37

;; The slider's place 4, from 0 at the left.
Slider4 = $FF8C3F

;; The slider's place 5, from 0 at the left.
Slider5 = $FF8C47

;; The slider's place 6, from 0 at the left.
Slider6 = $FF8C4F

;; The slider's place 7, from 0 at the left.
Slider7 = $FF8C57

;; The slider's place 8, from 0 at the left.
Slider8 = $FF8C5F

;; The slider's place 9, from 0 at the left.
Slider9 = $FF8C67

;; The slider's place 10, from 0 at the left.
Slider10 = $FF8C6F

;; The slider's place 11, from 0 at the left.
Slider11 = $FF8C77

;; The slider's place 12, from 0 at the left.
Slider12 = $FF8C7F

;; The slider's place 13, from 0 at the left.
Slider13 = $FF8C87

;; The slider's rightmost place.
Slider14 = $FF8C8E

;; "Display".
Display = $FF8C95

;; "Sound".
Sound = $FF8C9C

;; "System Speed".
SystemSpeed = $FF8CA1

;; "Clock".
Clock = $FF8CAD

;; "Options", or "Keyboard" in ROM 03.
Options = $FF8CB2

;; "Slots".
Slots = $FF8CB9

;; "Printer Port".
PrinterPort = $FF8CBE

;; "Modem Port".
ModemPort = $FF8CCA

;; "RAM Disk".
RamDisk = $FF8CD4

;; "Quit".
Quit = $FF8CDC

;; "Device Connected".
DeviceConnected = $FF8CE0

;; "Line Length".
LineLength = $FF8CF0

;; "Delete first LF after CR".
DeleteLineFeed = $FF8CFB

;; "Add LF after CR".
AddLineFeed = $FF8D13

;; "Echo".
Echo = $FF8D22

;; "Buffering".
Buffering = $FF8D26

;; "Baud".
Baud = $FF8D2F

;; "Data/Stop Bits".
DataStopBits = $FF8D33

;; "Parity".
Parity = $FF8D41

;; "DCD Handshake".
DcdHandshake = $FF8D47

;; "DSR/DTR Handshake".
DsrHandshake = $FF8D54

;; "XON/XOFF Handshake".
XonHandshake = $FF8D65

;; "Type".
Type = $FF8D77

;; "Columns".
Columns = $FF8D7B

;; "Text".
TextRow = $FF8D82

;; "Background".
Background = $FF8D86

;; "Border".
Border = $FF8D90

;; "Standards".
Standards = $FF8D96

;; "Black".
Black = $FF8D9F

;; "Deep Red".
DeepRed = $FF8DA4

;; "Dark Blue".
DarkBlue = $FF8DAC

;; "Purple".
Purple = $FF8DB5

;; "Dark Green".
DarkGreen = $FF8DBB

;; "Dark Gray".
DarkGray = $FF8DC5

;; "Medium Blue".
MediumBlue = $FF8DCE

;; "Light Blue".
LightBlue = $FF8DD9

;; "Brown".
Brown = $FF8DE3

;; "Orange".
Orange = $FF8DE8

;; "Light Gray".
LightGray = $FF8DEE

;; "Pink".
Pink = $FF8DF8

;; "Light Green".
LightGreen = $FF8DFC

;; "Yellow".
Yellow = $FF8E07

;; "Aquamarine".
Aquamarine = $FF8E0D

;; "White".
White = $FF8E17

;; Slot 1's row.
Slot1 = $FF8E1C

;; The number alone, for the startup slot.
Digit1 = $FF8E21

;; Slot 2's row.
Slot2 = $FF8E23

;; The number alone, for the startup slot.
Digit2 = $FF8E28

;; Slot 3's row.
Slot3 = $FF8E2A

;; The number alone, for the startup slot.
Digit3 = $FF8E2F

;; Slot 4's row.
Slot4 = $FF8E31

;; The number alone, for the startup slot.
Digit4 = $FF8E36

;; Slot 5's row.
Slot5 = $FF8E38

;; The number alone, for the startup slot.
Digit5 = $FF8E3D

;; Slot 6's row.
Slot6 = $FF8E3F

;; The number alone, for the startup slot.
Digit6 = $FF8E44

;; Slot 7's row.
Slot7 = $FF8E46

;; The number alone, for the startup slot.
Digit7 = $FF8E4B

;; "Startup Slot", or "StartUp" in ROM 03.
StartupSlot = $FF8E4D

;; "Display Language".
DisplayLanguage = $FF8E59

;; "Keyboard Layout".
KeyboardLayout = $FF8E69

;; "Keyboard Buffering".
KeyboardBuffering = $FF8E78

;; "Repeat Speed".
RepeatSpeed = $FF8E8A

;; "Repeat Delay".
RepeatDelay = $FF8E96

;; "Double Click".
DoubleClick = $FF8EA2

;; "Cursor Flash".
CursorFlash = $FF8EAE

;; "Shift Caps/Lowercase".
ShiftCaps = $FF8EBA

;; "Fast Space/Delete Keys".
FastSpace = $FF8ECE

;; "Dual Speed Keys".
DualSpeedKeys = $FF8EE4

;; "High Speed Mouse".
HighSpeedMouse = $FF8EF3

;; "Month".
Month = $FF8F03

;; "Day".
Day = $FF8F08

;; "Year".
Year = $FF8F0B

;; "Format".
Format = $FF8F0F

;; "Hour".
Hour = $FF8F15

;; "Minute".
Minute = $FF8F19

;; "Second".
Second = $FF8F1F

;; "Minimum RAM Disk Size".
MinimumRamDisk = $FF8F25

;; "Maximum RAM Disk Size".
MaximumRamDisk = $FF8F3A

;; The size of the RAM disk.
RamDiskSize = $FF8F4F

;; The memory in use.
RamInUse = $FF8F60

;; The free memory. It goes on with <Blank>.
RamFree = $FF8F74

;; Two blanks, for an empty row. They also end <RamFree>.
Blank = $FF8F84

;; "Volume".
Volume = $FF8F86

;; The sound's pitch.
Pitch = $FF8F8C

;; "Printer".
Printer = $FF8F92

;; "Modem".
Modem = $FF8F99

;; "Unlimited".
Unlimited = $FF8F9E

;; "40".
N40 = $FF8FA7

;; "72".
N72 = $FF8FA9

;; "80".
N80 = $FF8FAB

;; "132".
N132 = $FF8FAD

;; "No".
No = $FF8FB0

;; "Yes".
Yes = $FF8FB2

;; "50".
N50 = $FF8FB5

;; "75".
N75 = $FF8FB7

;; "110".
N110 = $FF8FB9

;; "134.5".
N134 = $FF8FBC

;; "150".
N150 = $FF8FC1

;; "300".
N300 = $FF8FC4

;; "600".
N600 = $FF8FC7

;; "1200".
N1200 = $FF8FCA

;; "1800".
N1800 = $FF8FCE

;; "2400".
N2400 = $FF8FD2

;; "3600".
N3600 = $FF8FD6

;; "4800".
N4800 = $FF8FDA

;; "7200".
N7200 = $FF8FDE

;; "9600".
N9600 = $FF8FE2

;; "19200".
N19200 = $FF8FE6

;; "5/1".
Bits51 = $FF8FEB

;; "5/2".
Bits52 = $FF8FEE

;; "6/1".
Bits61 = $FF8FF1

;; "6/2".
Bits62 = $FF8FF4

;; "7/1".
Bits71 = $FF8FF7

;; "7/2".
Bits72 = $FF8FFA

;; "8/1".
Bits81 = $FF8FFD

;; "8/2".
Bits82 = $FF9000

;; "Odd".
Odd = $FF9003

;; "Even".
Even = $FF9006

;; "None".
None = $FF900A

;; "Color".
Color = $FF900E

;; "Monochrome".
Monochrome = $FF9013

;; "60".
N60 = $FF901D

;; "U.S.A.".
UnitedStates = $FF901F

;; "U.K.".
UnitedKingdom = $FF9025

;; "French".
French = $FF9029

;; "Danish".
Danish = $FF902F

;; "Spanish".
Spanish = $FF9035

;; "Italian".
Italian = $FF903C

;; "German".
German = $FF9043

;; "Swedish".
Swedish = $FF9049

;; "Dvorak".
Dvorak = $FF9050

;; "French Canadian".
FrenchCanadian = $FF9056

;; "Flemish".
Flemish = $FF9065

;; "Hebrew".
Hebrew = $FF906C

;; "Japanese".
Japanese = $FF9072

;; "Arabic".
Arabic = $FF907A

;; "Greek".
Greek = $FF9080

;; "Turkish".
Turkish = $FF9085

;; "Finnish".
Finnish = $FF908C

;; "Portuguese".
Portuguese = $FF9093

;; "Tamil".
Tamil = $FF909D

;; "Hindu".
Hindu = $FF90A2

;; "T1".
T1 = $FF90A7

;; "T2".
T2 = $FF90A9

;; "T3".
T3 = $FF90AB

;; "T4".
T4 = $FF90AD

;; "T5".
T5 = $FF90AF

;; "T6".
T6 = $FF90B1

;; "L1".
L1 = $FF90B3

;; "L2".
L2 = $FF90B5

;; "L3".
L3 = $FF90B7

;; "L4".
L4 = $FF90B9

;; "L5".
L5 = $FF90BB

;; "L6".
L6 = $FF90BD

;; "Normal".
Normal = $FF90BF

;; "Fast".
Fast = $FF90C5

;; "Your Card".
YourCard = $FF90C9

;; "Printer Port".
PrinterPort2 = $FF90D2

;; "Modem Port".
ModemPort2 = $FF90DE

;; "Built-in Text Display".
BuiltInText = $FF90E8

;; "Mouse Port".
MousePort = $FF90FD

;; "Smart Port".
SmartPort = $FF9107

;; "Disk Port".
DiskPort = $FF9111

;; "Built-in AppleTalk", or "AppleTalk" in ROM 03.
AppleTalk = $FF911A

;; "Scan".
Scan = $FF912C

;; "ROM Disk".
RomDisk = $FF9130

;; "MM/DD/YY".
MonthFirst = $FF9138

;; "DD/MM/YY".
DayFirst = $FF9140

;; "YY/MM/DD".
YearFirst = $FF9148

;; "AM-PM".
AmPm = $FF9150

;; "24 Hour".
Hours24 = $FF9155

;; "Turn", before <AlternateMode>.
Turn = $FF915C

;; "Alternate Display Mode".
AlternateMode = $FF9163

;; "On".
On = $FF917A

;; "Off".
Off = $FF917D

;; Return turns the mode on or off.
Accept = $FF9181

;; "Welcome...Control-Y Return exits".
Welcome = $FF918C

.endscope


;; The Alternate Display Mode desk accessory: Return turns the copying of text page two to the slow memory on or
;; off and leaves, and Escape leaves.
AlternateDisplayMode = $FF91AC

;; Asks how to go on when the machine starts with the Option key down: with the Control Panel, with every setting's
;; standard value at 60 or 50 Hz, or as it is. <Apple2gsMonitor:Startup::PrepareMachine>
;; calls it.
OpenStartupMenu = $FF9212

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF9212

;; The Control Panel, a classic desk accessory: the vector at $E10090 comes here. The Desk Manager keeps page zero and
;; the screen for it.
;;
;; Its menu has the name of each of `Screens`. Return in a screen writes the settings to the battery-powered memory, and
;; Escape reads them back from there. Both apply the settings but the slots'.
;; Also: TOCTRLPANEL (IIGSFR87)
ControlPanel = $FF9283

;; Shows the menu, with the last screen's name inverse, and takes its keys.
ShowMenu = $FF9339

;; Pulls what <InternalCxRomState> was, shows the slots' ROMs again when they showed, and returns far.
;; In: S = the stack, with <InternalCxRomState> as it was on top
RestoreSlotRomsAndReturn = $FF93BC

;; Shows the screen in <Panel::Screen>, and changes its settings by the keys.
;; Entry:
;;   NextKey = prints the rows with <Panel::Row> inverse, and takes a key
ShowScreen = $FF93C3

.scope ShowScreen

;; Prints the rows with <Panel::Row> inverse, and takes a key.
NextKey = $FF943D

.endscope


;; Changes the value of a row, and prints the row and the slots' warning.
;; In: S = the stack, with the key on top
ChangePlainSetting = $FF94BE

;; Stores a row's next value or the one before, around the ends, and prints the row.
;; In: X = the key, A = the value, Y = the setting's number in <Panel::RowSettings>, Panel::ValueLimit = its limit
StepValue = $FF94CB

;; Changes a value on the screens that have <SCREEN_OWN_KEYS>: the display's, the sound's, the clock's and the RAM
;; disk's.
;; In: S = the stack, with the key on top
ChangeOwnSetting = $FF94EC

;; Changes a value of the display's screen: <ROW_STANDARDS> gives the three colors their standard values, and the text
;; and the background never have the same color.
;; In: S = the stack, with the key on top
ChangeDisplay = $FF9509

;; Changes the volume or the pitch, and rings the bell.
;; In: S = the stack, with the key on top, A = the value, Y = the setting, Panel::ValueLimit = its limit
ChangeSound = $FF9555

;; Changes one of the RAM disk's two settings. In ROM 00 and ROM 01 they are its smallest and its largest size, and the
;; other one changes too when the smallest would be above the largest. In ROM 03 they are its size and whether the next
;; reset makes it again.
;; In: S = the stack, with the key on top, A = the value, Y = the setting, 0 or 1, Panel::ValueLimit = its limit, or 0
;;     for 256
ChangeRamDisk = $FF9578

;; Changes a part of the date or the time, or one of their formats. The rows' time stands still, while the framed one
;; goes on.
;; In: S = the stack, with the key on top, Y = the part, of <Panel::Time>, Panel::ValueLimit = its limit
ChangeTime = $FF95B8

;; Keeps the day within the month, for a change of the month, the day or the year. For the day, the month's days are the
;; limit too.
;; In: Y = the part of <Panel::Time> that changes
;; Out: Panel::ValueLimit = the month's days, when Y is the day
;; Keeps: Y
LimitDay = $FF95EE

;; Moves the cursor to the start of a line of a screen of 40 columns, or of 40 in the middle of 80. In ROM 00 it goes to
;; column X, as from `Column`.
;; In: Y = the line
;; Keeps: A
;; Entry:
;;   Column = moves it to column X of the 40
MoveToLine = $FF9612

.scope MoveToLine

;; Moves it to column X of the 40.
Column = $FF9614

.endscope


;; Prints the top of the frame around the time.
;; In: Y = the line
PrintTimeTop = $FF9624

;; Prints a message at <TIME_COLUMN>.
;; In: A = the message, Y = the line
PrintInTimeFrame = $FF9626

;; Prints a message at a column and a line.
;; In: A = the message, X = the column, Y = the line
;; Entry:
;;   AtCursor = prints it at the cursor
PrintMessageAt = $FF9628

.scope PrintMessageAt

;; Prints it at the cursor.
AtCursor = $FF962B

.endscope


;; Prints "Control Panel" on line 1.
PrintTitle = $FF962E

;; Prints the name of a setting's value.
;; In: Y = the setting, of <Panel::RowSettings>
PrintValueName = $FF9636

;; Prints the frame's sides, from line 1 to the one after <LAST_FRAME_LINE>, which names the keys.
PrintSides = $FF963D

;; Prints the frame's sides, the keys that the screen takes and the bottom line, and the time where the screen shows it.
PrintScreenFrame = $FF965D

;; Prints the frame's bottom, a line along the top of the screen's last line.
PrintBottomLine = $FF969D

;; Prints a line along the top of a line.
;; In: Y = the line
PrintOverlines = $FF969F

;; Prints the frame around the time, with the time in it.
PrintTimeFrame = $FF96A9

;; Prints the time and the date in their frame, by the settings' formats, and the frame's bottom.
PrintTimeAndFrame = $FF96BC

;; Fills the line from the cursor up to the column before the frame's right side.
;; Entry:
;;   BarAndDoubleLine = prints a line down the right side of a column, then fills with lines at the top and the bottom
;;   Overline = fills with lines along the top
;;   BarAndBlanks = prints a line down the right side of a column, then fills with inverse blanks
;;   Blanks = fills with blanks
;;   First = prints the character in A, then fills with it
.scope FillLine

;; Prints a line down the right side of a column, then fills with lines at the top and the bottom.
BarAndDoubleLine = $FF970E

;; Fills with lines along the top.
Overline = $FF9712

;; Prints a line down the right side of a column, then fills with inverse blanks.
BarAndBlanks = $FF9716

;; Fills with blanks.
Blanks = $FF971A

;; Prints the character in A, then fills with it.
First = $FF971E

;; Prints the line down the right side, then fills with A.
Bar = $FF9721

;; Prints A, then fills with the character on the stack.
Print = $FF9724

;; Fills with A, from the cursor's column on: the 80-column firmware's, less the columns to the left of the 40.
Fill = $FF9728

;; Counts in X.
SetColumn = $FF9736

;; Prints a character.
NextColumn = $FF9738

.endscope


;; Prints the kilobytes of a row of the RAM disk's screen, unless it has none.
;; In: X = the row
;; Uses: A, X, Y
PrintRowKilobytes = $FF9746

;; Prints a number in decimal.
;;
;; It divides the number by 10 for each of five digits, and pushes the digits.
;; In: X = the high byte, A = the low byte, carry = clear for blanks in place of the zeros before the number, set to
;;     leave them out
PrintDecimalWord = $FF97A3

;; Finds whether the slots' screen may not be left, and prints a warning for that, or clears its lines. The AppleTalk
;; network, slot 7's, needs one of the ports: in ROM 00 and ROM 01 slots 1, 2 and 7 may not all have their built-in
;; firmware. In ROM 03 slot 7 or the startup slot may not have AppleTalk without slot 1 or 2, nor may both of those.
;; There this also clears the flag of a port on the port's own screen.
;; Out: carry = set when it may not be left
CheckPorts = $FF97E9

;; Prints MouseText's line across the middle.
PrintMidline = $FF9822

;; Prints the frame of a screen without the panel's keys: its top line, its sides and its bottom line.
PrintFrame = $FF9827

;; Finishes the title's line after the title, and prints a line under it.
PrintTitleLine = $FF9839

;; Prints the rows of a screen that has its own way to print them.
;; Entry:
;;   Display = the display's rows
;;   Clock = the clock's rows
;;   RamDisk = the RAM disk's rows
.scope PrintOwnRows

;; The display's rows.
Display = $FF9848

;; The clock's rows.
Clock = $FF984B

;; The RAM disk's rows.
RamDisk = $FF984E

.endscope


;; Prints the screen's rows, and their values.
PrintRows = $FF9851

;; Prints a row's name, inverse for <Panel::InverseRow>, and a colon and a blank when it has a setting. For such a row
;; it also makes the row <Panel::Row> and sets the pointers by <SetRowPointers>.
;; In: X = the row, A = the message
;; Keeps: A, X
PrintRow = $FF9879

;; Prints the name of a row's value, clears the rest of the line, and marks a standard value.
;;
;; The settings for the display's language and the keyboard's layout count in the lists that the ADB microcontroller
;; gave, <SettingLanguages> and <SettingLayouts>, which have the values' numbers.
;; In: Panel::Row = the row
;; Keeps: A, X
;; Entry:
;;   PrintLowMessage = prints message A, which is the row's value. X and A are on the stack
;;   Finish = clears the rest of the line, and marks a standard value. X and A are on the stack
PrintValue = $FF98AE

.scope PrintValue

;; Prints message A.
PrintLowMessage = $FF98D2

;; Clears the rest of the line, and marks a standard value.
;; In: Y = the setting, of <Panel::RowSettings>, X and A on the stack
Finish = $FF98D9

.endscope


;; Prints a check mark on the cursor's line when a setting has its standard value, or a blank.
;; In: Y = the setting, of <Panel::RowSettings>, CV = the line
;; Entry:
;;   Print = prints the check mark for the zero flag
MarkStandard = $FF98E2

.scope MarkStandard

;; Prints the check mark for the zero flag.
;; In: zero = set for the check mark, clear for a blank
Print = $FF98E6

.endscope


;; Prints the display's rows, with "Yes" in the standards' when all three colors are the standard ones, and makes the
;; display as they say.
PrintDisplayRows = $FF98F8

;; Prints the RAM disk's rows.
PrintRamDiskRows = $FF9970

;; Prints the clock's rows, from <Panel::Time>.
PrintClockRows = $FF99B5

;; Waits for a key of the Control Panel's, and moves the inverse row for the up and down arrows, around the ends and
;; past the rows without a setting. In ROM 03 it does not stop at the row of a port's device either, and not at slots 3
;; to 6 on a machine where `CheckFixedSlots` says so.
;; Out: A = the key, or <KEY_NONE> for an arrow up or down; Panel::Row = the row
GetPanelKey = $FF9A4F

;; Waits for an arrow, Escape or Return, and rings the bell for the other keys.
;; Out: A = the key, carry = set for the left and right arrows, clear for the others
WaitForPanelKey = $FF9A84

;; Clears the screen from a line down.
;; In: Y = the line
ClearFromLine = $FF9AA8

;; Sets <Panel::Flags>, <Panel::RowCount>, <Panel::RowNumbers> and <Panel::RowSettings> for the screen.
SetScreenRows = $FF9ABB

;; Sets an entry of <Panel::RowNumbers>.
;; In: X = the row, A = its bit of <RowsWithoutSettings> in bit 0
;; Out: X = the next row, A = its bit in bit 0
SetRowNumber = $FF9AF6

;; Sets the four pointers from <Panel::ValueMessages> on for the screen.
;; Out: X = twice the screen
SetRowPointers = $FF9B02

;; Gets the message with the name of the screen's first row.
;; Out: A, Panel::FirstRowMessage = the message, X = the screen
GetFirstRowMessage = $FF9B38

;; Gets the value of a row's setting, and its limit.
;; In: Panel::Row = the row
;; Out: A = the value, Y = the setting, of <Panel::RowSettings>, X = the row, Panel::ValueLimit = its limit
;; Entry:
;;   Row = makes X the row first
GetRowValue = $FF9B41

.scope GetRowValue

;; Makes X the row.
Row = $FF9B43

.endscope


;; Stores a color, and finds whether the text and the background have the same one now.
;; In: A = the color, Y = the setting, of <Panel::RowSettings>, Panel::Row = the row
;; Out: carry = set when they have, clear for other colors or the border's
;; Keeps: A, Y
StoreColor = $FF9BAB

;; Prints normal characters from here on, and capitals without bit 7 as MouseText.
;; Keeps: A, X, Y
;; Entry:
;;   Print = prints A, and pulls Y, X and A
;;   PullRegisters = pulls Y, X and A
SetNormalText = $FF9BC8

.scope SetNormalText

;; Prints A, and pulls Y, X and A.
Print = $FF9BD0

;; Pulls Y, X and A.
PullRegisters = $FF9BD3

.endscope


;; Prints inverse characters from here on, without MouseText.
;; Keeps: A, X, Y
SetInverse = $FF9BD7

;; Prints the time on the screens that show it: <SecondVector> comes here for the clock's interrupt while the Control
;; Panel runs.
;; Out: carry = clear, as the interrupt is dealt with
ShowTimeEachSecond = $FF9BE2

;; Saves sixteen of text page one's screen holes in page zero, slot 0's and slot 3's: $0478, $04F8 and the same in the
;; pages up to $07F8, and the four pairs that start at $047B.
;;
;; The branch before <RestoreScreenHoles> is never taken, and takes its clv as an operand.
SaveScreenHoles = $FF9C17

;; Puts back the saved screen holes: sixteen of text page one's, slot 0's and slot 3's. They are at $0478, $04F8 and the
;; same places in the pages up to $07F8, and in the four pairs that start at $047B. ROM 00 always comes in at `Copy`.
;; Entry:
;;   Copy = saves them with the overflow flag set, and puts them back with it clear
RestoreScreenHoles = $FF9C1A

.scope RestoreScreenHoles

;; Saves them with the overflow flag set, and puts them back with it clear.
Copy = $FF9C1B

.endscope


;; Runs a mouse call: what slot 4's ROM calls far, in native mode with 8-bit registers.
;; In: X = the call's offset in <MouseCall::Calls>
MouseCall = $FF9C51

.scope MouseCall

;; The calls: INITMOUSE's, CLAMPMOUSE's, READMOUSE's, BASIC's and HOMEMOUSE's, and in ROM 03 `SetMouseMode`.
Calls = $FF9C55

.endscope


;; Takes a character that BASIC prints to slot 4, or makes the line that BASIC reads from it.
;;
;; Control-A turns the mouse on, and Control-@ off. The first call for input comes to the entry for output, with
;; <InputHook> still at the slot's first byte.
;; In: Y = X as BASIC had it
;; In: A = the character: the one to print, or the one under the cursor
;; In: carry = clear for output, set for input
;; Out: X = the line's length for input
;; Out: A = <KEY_RETURN> for input, the character for output
MouseBasic = $FF9C5F

;; Moves the mouse to its low limits.
HomeMouse = $FF9CC9

;; Reads the mouse's movement, adds it to the position within the limits, and keeps the buttons' state.
;;
;; The mouse gives two bytes, X's movement and Y's in 7 bits with a sign. Bit 7 is clear while a button is down: button
;; 1 in the first, button 0 in the second. Without new data it uses no movement and the buttons as they were.
;; Out: carry = clear
ReadMouse = $FF9CE2

;; Makes the limits 0 to 1023 for both axes.
InitializeMouse = $FF9DA2

;; Takes new limits for an axis from <ClampLow> and <ClampHigh>. Limits of the same sign in the wrong order change
;; places, but for a positive low one from $80 to $FF: that becomes the negative number of 8 bits.
;; In: A = 0 for X, 1 for Y
;; Entry:
;;   KeepSigns = only keeps the signs of both axes' limits, and puts those in order
ClampMouse = $FF9DBE

.scope ClampMouse

KeepSigns = $FF9DE0

.endscope


;; Puts an axis's limits in order, once the low one is above the high one as numbers without a sign. It leaves limits
;; around 0 as they are.
;; In: X = 0 for X, 2 for Y
;; In: negative = bit 7 of the limits' signs, overflow = bit 6
OrderLimits = $FF9E0C

;; Gets the signs of an axis's limits.
;; In: X = 0 for X, 2 for Y
;; Out: A = the bits
;; Keeps: X, Y
LimitSigns = $FF9E4C

;; Compares an axis's limits as numbers without a sign.
;; In: X = 0 for X, 2 for Y
;; Out: carry = set when the high limit is not below the low one
;; Keeps: X, Y
CompareLimits = $FF9E69

;; Keeps the new X position within its limits.
;;
;; When X's position overflows with a positive low limit and a negative high one, it goes on with the signs of Y's
;; limits.
;; In: A = the position's high byte
;; In: overflow = set when the movement overflowed
;; In: MouseOldHigh = the high byte before the movement
;; Entry:
;;   Vertical = does so for the Y position
LimitMouse = $FF9E76

.scope LimitMouse

Vertical = $FF9E8B

.endscope


;; Writes a number with its sign, five digits or two, and a comma after it to the input line, for BASIC.
;; In: A = the number's low byte
;; In: X = the number's high byte
;; In: Y = the last digit's place in <InputBuffer>
;; Entry:
;;   Signed = the number is not negative; carry = set to write it with a minus
WriteNumber = $FF9F37

.scope WriteNumber

Signed = $FF9F48

.endscope


;; Writes a number's digits, the last first, down to the place of the number's sign.
;; In: LineNumberLow/LineNumberHigh = the number
;; In: Y = the last digit's place in <InputBuffer>
;; Out: Y = the sign's place
WriteDigits = $FF9F62

;; Runs the firmware function whose number is in Y, with the ROM at $C100-$CFFF switched in for it.
;;
;; <Apple2gsMonitor:CallFirmware> calls it far, in native mode at the fast speed, with the speed it puts back and A on
;; the stack. The function is reached by an rts, and its own rts goes to <ReturnFromFunction>. It gets the A and X the
;; caller had, and X in Y too: the function's number is lost.
;;
;; Numbers below $80 are the text screen's. Of them, <FIRST_TEXT_PAIR> and up run the 80-column firmware's routine while
;; none of <MODE_NOT_BASIC> is set, with its cursor brought up to date first; else they run the 40-column one.
;; In: Y = the function's number, the stack = the caller's A, the speed and the far return address
DispatchFunction = $FF9F88

;; The text screen's functions, $00 and up, less one for the rts that goes to them; with 40 columns' routine for the
;; ones that have two.
TextFunctions = $FF9FD5

;; Where every function returns: keeps its A for <Apple2gsMonitor:CallFirmware> to pull, puts back whether slots or the
;; built-in ROM show at $C100-$CFFF, and returns far.
;; In: A = what the function returns
ReturnFromFunction = $FF9FF3

;; The routines of functions <FIRST_TEXT_PAIR> to $0E while the 80-column firmware is on for BASIC.
TextFunctions80 = $FF9FFD

;; The Monitor's commands and the rest, functions $80 and up.
CommandFunctions = $FFA011

;; Rings the bell (function $9E): the program's own through <BellVector>, or the firmware's when it sets the carry.
;; Out: Y = 0
RingBell = $FFA05D

;; Rings the firmware's own bell (function $A0): a tone at the Control Panel's pitch that fades from its volume, at the
;; slow speed.
;; Out: Y = 0
;; Keeps: X
BellTone = $FFA064

;; Gives the Monitor's saved registers their standard values (function $96), for the Control-R command and
;; <Apple2gsMonitor:CommandLine>.
ResetRegisters = $FFA0EB

;; Resets the firmware's memory: the firmware's own cursor, its flags, and the heartbeat task that copies text page two;
;; then the Monitor's registers (<StandardRegisters>).
ResetMemory = $FFA0EF

;; Sets the Monitor's saved registers: S, D and the banks as they are, the memory the machine shows, A, X, Y and P 0,
;; emulation mode with 8-bit registers, the language card's bank 2, and no bits taken from typed text.
StandardRegisters = $FFA132

;; Runs the Monitor's Control-N command (function $91): the saved m, x and e 0, native mode with 16-bit registers.
SetNativeMode = $FFA17E

;; Reads a paddle's timer (function $95), at the slow speed that its loop counts by.
;; In: X = the paddle, 0-3
;; Out: Y = the position, 0-255
;; Keeps: X
ReadPaddle = $FFA18A

;; Where a routine in bank $00 that <CallBank0> ran comes back to, by <Apple2gsMonitor:NativeReturn>: 8-bit registers,
;; the fast speed and the built-in ROM again.
;; In: A = what the routine returned
;; Keeps: A, X, Y, carry
ReturnFromBank0 = $FFA1AB

;; Sets the vectors in bank $E1 and page three of bank $00, then the slots (<SelectSlots>).
;;
;; <VectorTable2> goes to $E10080, and <VectorTable1> to $E10010. The rest of the vectors from $E10020 to $E1007F begin
;; as jumps to <DefaultVector>, but for <MicroVector> and, after ROM 00, <RomToolsVector>. In page three, `&` goes to
;; BASIC's warm start, and $03D0, Control-Y and the interrupt vector to the Monitor.
InitVectors = $FFA1B8

;; Starts the hardware and the Toolbox (function $9D), for <Apple2gsMonitor:Startup::PrepareMachine>.
;;
;; It fills $0800-$0FFF of bank $E0, where text page two is, sets the mode of the mouse in each slot that has one, or in
;; ROM 00 in every slot, to 0, which is off, and starts the Toolbox: when that reports an error, it clears
;; <ToolsLoadedFlag> and starts it again.
PowerUp = $FFA23E

.scope PowerUp

;; Looks for a mouse card in a slot.
NextSlot = $FFA25B

.endscope


;; Installs the Monitor's desk accessories again when they were, for code that starts the Desk Manager again. ROM 03
;; also does so when `SettingAccessories` is not 0.
ReinstallAccessories = $FFA2A3

;; Turns a digit into a hexadecimal character.
;; In: A = the digit in bits 0-3
;; Out: A = its character
;; Keeps: X, Y
HexDigitCharacter = $FFA2B7

;; Runs the T command (function $86): a debugger's, through <TraceVector>, or else prints "Trace".
;; Entry:
;;   Message = prints message A when the carry is set
Trace = $FFA2C2

.scope Trace

;; Prints message A when the carry is set.
;; In: A = the message's number, carry = set to print it
Message = $FFA2C8

.endscope


;; Runs the S command (function $87): a debugger's, through <StepVector>, or else prints "Step".
Step = $FFA2CE

;; Runs the "=" command (function $89): sets the register the character after it names, shows or sets the time (T), or
;; converts the number before it (a return) or after it to decimal or hexadecimal.
;;
;; The number for a register is <Address2>, and its high word <NumberHigh>.
;; Entry:
;;   Leave = takes the function's and <Apple2gsMonitor:CallFirmware>'s returns off the stack, and goes back to the
;;     Monitor's command line
SetValue = $FFA2D6

.scope SetValue

;; Takes the function's and <Apple2gsMonitor:CallFirmware>'s returns off the stack, and goes back to the Monitor's
;; command line.
Leave = $FFA34D

.endscope


;; Prints the number at <Address2> and <NumberHigh> in decimal, with the Toolbox's `Long2Dec`, over the input line.
;; In: overflow = clear for an unsigned number, set for a signed one, which prints its sign
PrintDecimal = $FFA3B0

;; Shows where a BRK stopped a program and its registers (function $93), for <Apple2gsMonitor:ShowBreak>.
;;
;; It takes the screen back from Pascal, copies what the interrupt handler saved into the Monitor's registers, prints
;; the instruction, and goes on in <ShowRegisters>.
ShowBreak = $FFA3FE

;; Shows the saved registers (function $A5, or $92 in ROM 00), for <Apple2gsMonitor:ShowRegisters>: each one's name, "="
;; and value, on a new line.
ShowRegisters = $FFA4A0

;; Stops the machine with a message and a code, for <SystemDeathVector>: the message, then the code in hexadecimal and
;; a bell, until the machine is reset.
;;
;; Its caller pushes the code, a word, and the message's address, a long, and calls it with jsl in native mode with
;; 16-bit registers. The message starts with its length.
;; In: carry = set for the firmware's message, "Fatal system error-> ", in place of the caller's
ShowFatalError = $FFA4E6

;; Shows "Check startup device!" (function $98), for <Apple2gsMonitor:Startup::PowerUp>, rings the bell, and slides an
;; apple back and forth until the machine is reset.
;; Entry:
;;   WithFlags = goes on for <ShowFatalError>, with the carry set for its own message
;;   PrintCode = prints the error's code, for <ShowFatalError>
NoStartupDevice = $FFA532

.scope NoStartupDevice

;; Goes on for <ShowFatalError>, with the carry set for its own message.
;; In: carry = clear for "Check startup device!", set for the fatal error's message and code
WithFlags = $FFA533

;; Prints the error's code, for <ShowFatalError>, which pushed it.
PrintCode = $FFA551

.endscope


;; Waits for the end of the vertical blanking, this one or the next, and shows the credits when Control-N is down with
;; both Apple keys.
;;
;; The Apple IIgs's <DrawingState> is the other way round from the IIe's: bit 7 is set during the blanking.
;; Keeps: Y
WaitForFrame = $FFA589

;; Shows the names of the people who made the machine for some time, at the slow speed, then clears the window.
;; Keeps: Y
ShowCredits = $FFA5AB

;; Adds the two numbers and prints the sum, for <Calculate>.
;; Entry:
;;   Subtract = subtracts the second number from the first instead, when the carry is set
AddNumbers = $FFA5D4

.scope AddNumbers

;; Subtracts the second number from the first instead, when the carry is set.
;; In: carry = set to subtract
Subtract = $FFA5D5

.endscope


;; Prints "-> $".
PrintArrow = $FFA608

;; Runs the Monitor's arithmetic commands (function $A1): prints the sum, the difference, the product, or the quotient
;; and the remainder of the two numbers.
;; In: A = the command's character
Calculate = $FFA60D

;; Pushes zeros for a Toolbox function's result, under the return address it leaves.
;; It leaves 16-bit registers.
;; Keeps: Y, carry, overflow
;; Entry:
;;   Words = pushes X words of zeros
PushZeros = $FFA677

.scope PushZeros

;; Pushes X words of zeros, and leaves 16-bit registers.
;; In: X = the words
;; Keeps: Y, carry, overflow
Words = $FFA679

.endscope


;; Starts the tools of a ROM in bank $F8 that begins with <RomToolsName>.
;; Out: A = the word at $F80008 when there is such a ROM, carry = set when there is none, else as its routine leaves it
FindRomTools = $FFA684

;; What a ROM with tools starts with.
RomToolsName = $FFA6A0

;; Runs the Monitor's R command (function $88): goes on with the program that a BRK stopped, at the address before the
;; command or at PC, with the saved registers. In ROM 00 and ROM 01 S is not one of them: the program keeps the stack it
;; had. In ROM 03 the widths of the registers are those of P: what `m` and `x` were set to does not count.
Resume = $FFA6A8

;; Runs the Monitor's X command (function $8F): calls a program that returns with rtl. It rings the bell instead for a
;; program out of bank $00 when the saved mode is emulation.
Execute = $FFA6BD

;; Runs the Monitor's G command (function $8E): calls a program that returns with rts, in bank $00. It rings the bell
;; instead for any other bank.
;;
;; The program starts with the saved registers and machine state. When its saved stack pointer is in page zero or one,
;; in main memory, and not below this routine's, it gets this routine's in its place.
;; Entry:
;;   SaveState = goes on for <Execute>, with the carry clear
;;   StartProgram = starts the program for <Resume>
Go = $FFA6CD

.scope Go

;; Goes on for <Execute>, with the carry clear.
;; In: carry = set for a program that returns with rts, clear for rtl
SaveState = $FFA6D7

;; Starts the program for <Resume>.
;; In: A = the program's stack pointer, 16 bits, overflow = set for auxiliary page zero
StartProgram = $FFA71C

.endscope


;; Where a program that <Go> or <Execute> called returns: native mode, page zero in main memory, and the speed, shadow
;; register, stack and state of before.
ProgramReturn = $FFA79E

;; Gets ready to run a program: takes the address before the command as its PC, if there is one, for <Resume> and <Go>.
;; Out: A = the saved stack pointer, overflow = set when the program has page zero in auxiliary memory, 16-bit
;;   registers, the data bank $E1
;; Keeps: carry
;; Entry:
;;   Done = only returns
PrepareRun = $FFA7BF

.scope PrepareRun

;; Only returns.
Done = $FFA7D8

.endscope


;; Runs the Monitor's U command (function $90): calls a Toolbox function with the bytes typed, and prints the error and
;; the bytes the function leaves.
;;
;; The Monitor's number reader has put the bytes in <InputBuffer> from its second byte on: how many bytes to push, how
;; many the function leaves, the bytes to push, and the function's and its tool set's numbers.
CallTool = $FFA7D9

;; Shows the time, and sets the clock when "=" and a time follow: month, day, year, hour, minute and second. A time
;; with fewer numbers rings the bell.
SetTime = $FFA831

;; Prints the date and time on a line of its own, as the Control Panel's settings have them.
PrintTime = $FFA8A4

;; Makes the number typed, whose digits <ReadNumber> took for hexadecimal, the two-digit decimal number it is.
;; In: Address2 = the number
;; Out: A = Address2 = the number, zero = set when no digit was typed
ToDecimal = $FFA8D3

;; Adds X tens to the number at <Address2>, for <ToDecimal>.
;; In: X = the tens
AddTens = $FFA8EB

;; Calls <Apple2gsMonitor:ToggleTextPage2Copy>.
CallToggleTextPage2Copy = $FFA8FC

;; Calls <Monitor:CursorUp>.
CallCursorUp = $FFA901

;; Prints the address at <Address1> on a new line, with its bank and a colon.
;; Entry:
;;   YX = prints Y and X as an address, and a colon
PrintAddress1 = $FFA906

.scope PrintAddress1

;; Prints Y and X as an address, and a colon.
;; In: Y = the high byte, X = the low byte
YX = $FFA90D

.endscope


;; Prints <TypedBank> on a new line, and a slash.
PrintBank = $FFA912

;; Calls <Apple2gsMonitor:GetLineAfterReturn>, which reads a line after a prompt.
CallGetLine = $FFA920

;; Calls <Monitor:PrintHexDigit>.
;; In: A = the digit in bits 0-3
CallHexDigit = $FFA925

;; Prints Y and X as four hexadecimal digits.
;; In: Y = the high byte, X = the low byte
;; Entry:
;;   AX = prints A and X
PrintHexYX = $FFA92A

.scope PrintHexYX

;; Prints A and X.
;; In: A = the high byte, X = the low byte
AX = $FFA92B

.endscope


;; Calls <Apple2gsMonitor:PrintHexByte>.
;; In: A = the byte
;; Keeps: X
CallHexByte = $FFA92F

;; Calls a routine in bank $00, in emulation mode: its rts goes to <Apple2gsMonitor:NativeReturn>, and from there to
;; <ReturnFromBank0>, which returns to this one's caller.
;;
;; It runs with the slots' ROMs and the speed of the program. The address of the routine, minus 1, is on the stack. The
;; routine gets A, X and Y, and what it leaves in them and the carry comes back.
;; Entry:
;;   Pushed = calls it with nothing to return to
CallBank0 = $FFA932

.scope CallBank0

;; Calls it with nothing to return to.
Pushed = $FFA943

.endscope


;; Prints three blanks.
;; Out: X = 0
;; Entry:
;;   XBlanks = prints X blanks
PrintTabBlanks = $FFA950

.scope PrintTabBlanks

;; Prints X blanks.
;; In: X = the count
;; Out: X = 0
XBlanks = $FFA952

.endscope


;; Prints a carriage return through the output hook.
CallReturn = $FFA957

;; Calls <Apple2gsMonitor:CharacterOut>, which prints a character through the output hook.
;; In: A = the character
CallCharacterOut = $FFA959

;; Calls <Monitor:ScreenOut>, which prints a character on the screen.
;; In: A = the character
CallScreenOut = $FFA95E

;; Goes back to the Monitor's command line, which keeps the saved registers, once the stack is as it was when it
;; called the firmware.
GoToCommandLine = $FFA963

;; Moves the cursor.
;; In: X = the column, Y = the line
MoveCursor = $FFA968

;; Calls <Monitor:VerticalTab>, which moves the cursor to its line.
CallVerticalTab = $FFA96C

;; Calls the 80-column firmware's <Apple2gsFirmware:BasicInitialize>, or a card in slot 3 that takes its place.
;; In: A = the first character to print
CallSlot3 = $FFA971

;; Calls <Monitor:Home>, which clears the window.
CallHome = $FFA976

;; Calls <Apple2gsMonitor:ResetScreenAndHooks>.
CallResetScreen = $FFA97B

;; Turns the 80-column firmware on (function $A2), for the character that <TURN_ON_80> waited for.
TurnOn80 = $FFA980

;; Copies text page two from main memory to bank $E0, where the video circuits read it: the heartbeat task that
;; <Apple2gsMonitor:ToggleTextPage2Copy> adds. It runs again at the next heartbeat.
CopyTextPage2Task = $FFA98C

;; Adds "Visit Monitor" and the Memory Peeker to the Control Panel's list of desk accessories (function $92), for the
;; Monitor's "#" command, unless they are there.
InstallAccessories = $FFA99F

;; The handle the Desk Manager takes: the address of <Accessory>.
AccessoryHandle = $FFA9C2

;; The accessory's name and routines, as the Desk Manager has them.
Accessory = $FFA9C6

;; Its name in the list.
AccessoryName = $FFA9C7

;; Runs the Monitor as a desk accessory, until Control-Y.
;;
;; It saves the user's jump and the bytes of page zero it takes, and copies <MonitorStub> there. That enters the
;; Monitor in emulation mode, and takes the Control-Y command.
;; Entry:
;;   Return = goes back to the Desk Manager
;;   ShutDown = does nothing
VisitMonitor = $FFA9DC

.scope VisitMonitor

;; Goes back to the Desk Manager, with what it changed put back. The Monitor's call of Control-Y left two bytes.
Return = $FFAA2A

;; Does nothing.
ShutDown = $FFAA48

.endscope


;; The code that runs in page zero for <VisitMonitor>: enters the Monitor, and goes back to <VisitMonitor::Return>.
;; <VisitMonitor> puts this bank in its last byte.
;; Entry:
;;   Return = goes to <VisitMonitor::Return>
MonitorStub = $FFAA49

.scope MonitorStub

;; Goes to <VisitMonitor::Return>.
Return = $FFAA4D

.endscope


;; Shows memory from A1 to A2 (function $80), for the Monitor's commands: a line at a time, with the address, the bytes,
;; a "-" and their characters, or a period for the ones that do not print. Control-X stops it.
;;
;; A line ends where the address's bits in the mask of <Apple2gsMonitor:Commands::GetLineMask> are all 0: at 8 bytes in
;; 40 columns and 16 in 80.
ExamineMemory = $FFAA52

;; Sets <Address3> to PC and Y more.
;; In: Y = what to add
;; Out: X = <Address3>, for <ReadMemory>
;; Keeps: Y
;; Entry:
;;   Done = only returns
AddToAddress3 = $FFAAC3

.scope AddToAddress3

;; Only returns.
Done = $FFAACF

.endscope


;; Gets the length of a 6502 instruction (function $9F).
;; In: A = the opcode
;; Out: A = the operand's bytes, 0 to 2, OperandLength = the same
GetLength6502 = $FFAAD0

;; The bytes of each 6502 instruction's operand, two bits for each opcode, with the lowest opcode of a byte in bits 0-1.
;; An opcode the 6502 does not have is 0, but for $34 and $57, which are 1, and $3C, which is 2. ROM 03 has 0
;; for those too.
OperandLengths6502 = $FFAAE8

;; Runs the L command (function $8A): prints m, x and L, then disassembles instructions from A1, or from PC, for as many
;; lines as the window has, less <LIST_MARGIN>.
;;
;; A call to ProDOS 8 or GS/OS takes three lines: the instruction, the call's number, and its parameters' address. The
;; list ends before one when there are fewer than three lines left.
;; In: X = 1 when an address was typed, Address1 = the address
;; Out: ProgramCounter = the address after the last instruction
ListInstructions = $FFAB28

;; Prints a carriage return and a blank.
PrintReturnBlank = $FFABCC

;; Drops <ListInstructions>'s count, and ends the list.
Stop = $FFABD1

;; Prints a line with the byte at PC, for a call's number, and goes past it.
;; Entry:
;;   Bytes = prints Y + 1 bytes
PrintDataAtPc = $FFABD4

.scope PrintDataAtPc

;; Prints a line with PC, the Y + 1 bytes there, and the number that they make, and goes past them.
;; In: Y = the count less one
Bytes = $FFABD6

.endscope


;; Sets PC and <Address3> to the address after the instruction.
;; In: OperandLength = the operand's bytes
AdvancePc = $FFABF2

;; Prints PC on a new line, with its bank, a colon and a blank.
;; Out: Y = 0
PrintPc = $FFABFE

;; Prints a blank.
PrintBlank = $FFAC08

;; Prints the address in PC, then decodes the instruction there (function $97).
;; Inherit: <GetLength> Out
PrintPcAndDecode = $FFAC0D

;; Decodes an opcode of the 65C816 (function $9A): the operand's length and mode, and the mnemonic.
;;
;; An immediate operand that m or x sets the size of has two bytes when <SavedAccumulatorWidth> or <SavedIndexWidth> is
;; 0.
;; In: A = the opcode
;; Out: A = the index of its mnemonic in <Opcodes::MnemonicsHigh> and <Opcodes::MnemonicsLow>, X = its mode, a member of
;;     `Opcodes::Mode`, OperandLength = the operand's bytes, 0 to 3, PlotMask = the mode, Address2High = the mode's
;;     entry of <Opcodes::Lengths>, or half the opcode for an immediate operand of two bytes
GetLength = $FFAC13

;; Prints the instruction's bytes, and blanks up to the column after four of them.
;; In: OperandLength = the operand's bytes
;; Out: X = 3
PrintBytesAtPc = $FFAC84

;; Disassembles the instruction at PC (function $99): its address, bytes, mnemonic and operand.
;;
;; A branch's operand is the address it goes to, then its offset with a sign, in braces. The operand has no "$".
;; Out: OperandLength = the operand's bytes, 0 to 3
PrintInstruction = $FFACA3

.scope PrintInstruction

;; Prints the characters of the format's next bit, when it is set.
FormatCharacter = $FFACEB

;; Reads the operand's byte Y, from its last.
Operand = $FFAD12

.endscope


;; Prints a closing brace.
PrintClosingBrace = $FFAD7F

;; Prints a flag for <ListInstructions>'s heading, as "1=m" and three blanks, but no blanks after L.
;; In: A = the flag, X = its name
PrintFlag = $FFAD84

.scope Opcodes continued

;; Each opcode's mode, half a byte each: the 128 even opcodes', then the odd ones', which depend on their bits 1-4 only.
Modes = $FFAD9B

;; Each mode's format.
Formats = $FFADE3

;; Each mode's operand length, with <Opcodes::BRACKETS>.
Lengths = $FFADFA

;; The first character of each format bit, from bit 0 up.
FirstCharacters = $FFAE11

;; The second character of each format bit, from bit 0 up, or 0 for none.
SecondCharacters = $FFAE19

;; The first character of each format bit, from bit 0 up, for the modes with <Opcodes::BRACKETS>.
BracketCharacters = $FFAE21

;; The packed mnemonics' high bytes, by the index that <GetLength> gives an opcode.
;;
;; The index is half the opcode, but for these:
;;
;; - $x6 and $xE have the entry of $xE in the even row of their pair of rows, but $9E has $9C's;
;; - $xB has $x6's place, which leaves that free for it;
;; - the other odd opcodes have $x2's place in the odd row of their pair, and $89 has $24's.
;;
;; The entries that no opcode has are "???".
MnemonicsHigh = $FFAE29

;; The packed mnemonics' low bytes, as <Opcodes::MnemonicsHigh> describes.
MnemonicsLow = $FFAEA9

.endscope


;; Makes a branch's operand the offset to the address typed.
;;
;; brl and per have an offset of two bytes. The other branches have one, and the address must be in its range.
;; In: Address3/Address3High = the address typed
;; Out: Address3 = the offset, Address3High = its high byte for brl and per
EncodeBranch = $FFAF29

;; Stores the instruction at PC, shows it on the line that was typed, goes past it, and reads the next line.
StoreInstruction = $FFAF61

;; Tries the opcode in <TriedOpcode>, and then the ones below it, until one has the mnemonic, the format and the length
;; that were typed.
;;
;; <ParseInstruction> starts it at 0, which goes on with $FF. When none fits an operand whose number has 0 in
;; bits 8 to 15, it tries them all once more, in vain. An immediate operand for a register may have one byte or two,
;; whatever m and x say.
;; In: TriedOpcode = the first opcode, TypedMnemonic = the mnemonic, TypedFormat = the format, TypedLength = the length
;; Out: OperandLength = the operand's bytes, for the opcode that fits
;; Entry:
;;   NotFound = shows an error below the character before <CommandPosition>
TryOpcode = $FFAF75

.scope TryOpcode

;; Shows an error below the character before <CommandPosition>.
;; In: CommandPosition = the index in <InputBuffer>
NotFound = $FFAFCC

.endscope


;; Prints a caret below the character before Y, rings the bell, and reads another line.
;;
;; The prompt takes the screen's first column, so the caret in column Y is below that character. For the line that
;; <AssembleLine> moved down, it is one more to the left.
;; In: Y = the index in <InputBuffer> after it
ShowError = $FFAFCE

;; Reads a line and assembles it. A carriage return alone goes back to the Monitor.
;; Entry:
;;   Parse = assembles the line in <InputBuffer>
ReadLine = $FFAFDB

.scope ReadLine

;; Assembles the line in <InputBuffer>.
Parse = $FFAFDE

.endscope


;; Runs the "!" command (function $84): assembles the rest of its line, then the lines typed at the prompt "!".
;;
;; m and x are pushed, since each operand sets them, and put back at the end. Only <MOVED_CHARACTERS> of the line move:
;; in a longer one, the last of them is read twice. It does not return: the Monitor's command line starts again.
AssembleLine = $FFB002

;; Stores the numbers after a colon at PC, up to the end of the line.
;;
;; A blank with no number before it, as after the colon in ": 12", counts as a number of no bytes: <StoreNumber::AtPc>
;; then stores a byte 255 above PC, and PC stays.
;; In: Y = the colon's index in <InputBuffer>
StoreNumbers = $FFB025

;; Runs the quotation mark command (function $8D): stores the text up to the next one, from <Address3> on.
;;
;; At the end of the line it does not return: the Monitor's command line starts again.
;; In: CommandPosition = the index of the first character
;; Out: CommandPosition = the index after the second quotation mark
StoreText = $FFB036

;; Stores the mini-assembler's text at PC, then reads the next line.
;; In: Y = the quotation mark's index in <InputBuffer>
StoreLineText = $FFB053

;; Stores characters at PC, each with the bits of <TextFilter>, up to a quotation mark or the end of the line, and goes
;; past them.
;; In: Y = the index in <InputBuffer> before the first
;; Out: A = the character that ended it, Y = its index
StoreCharacters = $FFB058

;; Reads the address at the start of a line, which a colon must follow, into PC, then what is after the colon.
;; In: Y = 0
;; Entry:
;;   Reject = shows an error below the character before Y unless the zero flag is set
ParseAddress = $FFB07C

.scope ParseAddress

;; Shows an error below the character before Y unless the zero flag is set.
Reject = $FFB081

.endscope


;; Reads a mnemonic and an operand, and goes to <TryOpcode> for the opcode.
;;
;; The operand's characters are compared with each position of a format, as <PrintInstruction> prints them, and "$" is
;; skipped. m and x become 1 for an operand of one or three bytes, else 0, for the instruction to be shown as typed. A
;; semicolon ends the line.
;; In: Y = the index in <InputBuffer> of the first character
ParseInstruction = $FFB093

;; Goes on with <ReadNumber> after a character that is not a decimal digit: A to F are digits, and an apostrophe begins
;; characters that are the number's next bytes, up to another one. Any other character ends the number.
;; In: A = the character's code, carry = set for a digit, overflow = set between apostrophes
ReadNumberCharacter = $FFB147

;; Shifts a hexadecimal digit into the number, for <ReadNumber>, and goes on with the next character.
;;
;; While no command is waiting, the number is also copied to <Address1>, <Address3> and <FirstNumberHigh>.
;; In: A = the digit, in bits 0-3
;; Entry:
;;   Bits = shifts X + 1 bits in, from the top of A
ShiftNumberDigit = $FFB170

.scope ShiftNumberDigit

;; Shifts X + 1 bits in, from the top of A.
;; In: A = the bits, X = the count less one
Bits = $FFB176

.endscope


;; Reads a number of up to eight hexadecimal digits from the input line, and returns the character after it as a code.
;;
;; With more digits, the last eight count. The code is (character EOR "0") + $89, as
;; <Apple2gsMonitor:Commands::Keys> holds them. Between apostrophes, characters are the number's bytes, the first one
;; the highest.
;; In: Y = the index in <InputBuffer>
;; Out: A = the code, Y = the index after the character, Address2 = the number's low word, NumberHigh = its high word,
;;     NumberDigits = its digits, X = 1, or 0 when there were none
;; Entry:
;;   NextCharacter = goes on with the number
ReadNumber = $FFB1A9

.scope ReadNumber

;; Goes on with the number.
NextCharacter = $FFB1BC

.endscope


;; Reads the number and the character after it for the Monitor (function $94), from <CommandPosition>. A number before a
;; slash is the bank of the one after it, but the bank of a waiting command's number is dropped. ROM 03
;; keeps it after a period or a colon, as the bank of the range's end.
;; Inherit: <ReadNumber> Out
;; Entry:
;;   At = reads from Y
ReadCommandNumber = $FFB1CE

.scope ReadCommandNumber

;; Reads from Y.
;; In: Y = the index in <InputBuffer>
;; Inherit: <ReadNumber> Out
At = $FFB1D0

.endscope


;; Stores up to four bytes at PC: the one in <Address1High>, the two in <Address3>, and the low byte of <NumberHigh>.
;; In: OperandLength = the bytes less one, Address1High = the first, Address3/Address3High = the next two, NumberHigh =
;;     the fourth
;; Out: OperandLength = $FF, Address2/Address2High = the two that were in <Address3>
StoreBytes = $FFB1E3

;; Counts a digit in <NumberDigits>.
;; Keeps: A, X, Y, carry, overflow
CountDigit = $FFB207

;; Stores the number typed after ":" in memory (function $85), its low byte first: a byte for two digits, up to four.
;; In: Address3/Address3High = the address, Address2/Address2High = the number's low word, NumberHigh = its high word,
;;     NumberDigits = its digits
;; Out: ProgramCounter/ProgramCounterHigh = the address after it, Address3/Address3High = the same
;; Entry:
;;   AtPc = stores it at PC
StoreNumber = $FFB210

.scope StoreNumber

;; Stores it at PC.
;; In: A = the code that <ReadNumber> ended with, ProgramCounter = the address
;; Out: zero = set when the code is a carriage return's
AtPc = $FFB21C

.endscope


;; Clears the window and homes the cursor in 40 columns (function 5).
HomeWindow = $FFB255

;; Clears from the cursor to the end of the window in 40 columns (function $0A).
;; Out: TextBase/TextBaseHigh = the cursor's line
ClearWindowRest = $FFB25B

;; Scrolls the window up a line in 40 columns, and clears its bottom line (function 6).
;; Out: TextBase/TextBaseHigh = the cursor's line
;; Entry:
;;   CursorLine = sets <TextBase>/<TextBaseHigh> for the cursor's line
;;   Row = sets them for line A
ScrollWindow = $FFB270

.scope ScrollWindow

;; Sets <TextBase>/<TextBaseHigh> for the cursor's line.
CursorLine = $FFB299

;; Sets <TextBase>/<TextBaseHigh> for line A.
;; In: A = the line
Row = $FFB29B

.endscope


;; Sets the window's width for 40 columns and its bottom to the screen's, and moves the cursor to the last line
;; (function $0C).
SetWindow40 = $FFB29E

;; Clears from a column to the end of the line in 40 columns (function 8).
;; In: ScrollBase = the column
ClearLineFromColumn = $FFB2AB

;; Clears from a column to the end of the line in 80 columns (function 8).
;; In: ScrollBase = the column
ClearLineFromColumn80 = $FFB2AF

;; Clears the window and homes the cursor in 80 columns (function 5).
HomeWindow80 = $FFB2B4

;; Finishes a hook that <Apple2gsMonitor:SetHook> stored, in 80 columns (function $0E).
;;
;; It is <FinishHook>, but the screen's hook leaves the 80-column firmware first, and the keyboard's becomes the
;; firmware's input while the output goes to slot 3.
;; In: X = the hook's address, <OutputHook> or <InputHook>
FinishHook80 = $FFB2C2

;; Finishes a hook that <Apple2gsMonitor:SetHook> stored, in 40 columns (function $0E): one with a low byte, the
;; screen's or the keyboard's, gets the Monitor's page as its high byte.
;; In: X = the hook's address, <OutputHook> or <InputHook>
;; Out: A = the hook's high byte
;; Entry:
;;   Done = only gets the high byte
FinishHook = $FFB2CD

.scope FinishHook

;; Gets the high byte.
Done = $FFB2D5

.endscope


;; The keyboard's hook, for <FinishHook80>: the 80-column firmware's input when the output goes to slot 3.
CheckOutput = $FFB2D8

;; Shows the cursor in 40 columns (function $0B): the character under it flashes.
;; Out: A = the character that was there
FlashCursor = $FFB2E1

;; Gets the address of a line in text page one, without the window (function 2).
;; In: TextBase = the line, A = the caller's Y
;; Out: TextBase/TextBaseHigh = the address, Y = the caller's Y
ScreenLineAddress = $FFB2EE

;; Makes a key read in escape mode a command (function 1): a letter becomes a capital, and an arrow key the letter that
;; moves the same way, I, J, K or M.
;; In: A = the key
;; Out: A = the letter
;; Keeps: X
EscapeKey = $FFB2F4

;; Gets the character under the cursor, with bit 7 set (function $0D).
;; Out: A = the character
ReadUnderCursor = $FFB309

;; Clears from the cursor to the end of the line in 40 columns (function 7).
;;
;; The blanks are inverse only when the alternate character set is on and <InverseMask> says so.
;; Entry:
;;   Column = clears from column Y
ClearLineRest = $FFB30F

.scope ClearLineRest

;; Clears from column Y.
;; In: Y = the column
Column = $FFB311

.endscope


;; Sets <TextBase>/<TextBaseHigh> for a line, with the window's left edge (function 4).
;; In: TextBase = the line, A = the caller's Y
;; Out: TextBase/TextBaseHigh = the address, Y = the caller's Y
SetTextLine = $FFB321

;; Waits for a key (function 3), with the cursor on the screen.
;; In: A = the character under the cursor
;; Out: A = the key
WaitForKeyOnScreen = $FFB327

;; Sets the window as <SetWindow40> does, while the 80-column firmware is on (function $0C): with the width doubled when
;; 80 columns are on.
SetWindow80 = $FFB33C

;; Resets the text screen's state (function 9): the 80-column firmware off, annunciators 0 and 1 off and 2 and 3 on,
;; and the shadow register. ROM 00 leaves annunciators 0 and 1 and the shadow register as they are.
ResetTextState = $FFB34C

;; Reads the byte after the one at PC and Y more, for the disassembler.
;; In: Y = the offset, less one
;; Out: A = the byte, Y = the offset, Address3 = its address
;; Keeps: X, carry, overflow
ReadNextAtPc = $FFB363

;; Reads the byte at PC and Y more, for the disassembler. The flags are the caller's, not the byte's.
;; In: Y = the offset
;; Out: A = the byte, Address3/Address3High = its address
;; Keeps: X, Y, carry, zero, negative, overflow
;; Entry:
;;   Done = only returns
ReadAtPc = $FFB364

.scope ReadAtPc

;; Only returns.
Done = $FFB370

.endscope


;; Shows the cursor (function $0B) while the 80-column firmware is on, but only in 40 columns.
ShowCursor40 = $FFB371

;; Runs the Z command (function $8C): fills memory from A1 to A2 with a byte.
;;
;; It stores the byte at A1, and has <MoveMemory> copy each byte to the one after it. For a range of one byte the last
;; address comes out below the first: ROM 00's and ROM 01's <MoveMemory> fills the whole bank then, and ROM 03's one
;; byte more, but for the address $0000.
;; In: Address1 = the first address, Address2 = the last, TypedBank = the bank, Address4 = the byte
FillMemory = $FFB37D

;; Runs the M command (function $82): copies the bytes from A1 to A2 to A4 on, in any banks, upward.
;;
;; mvn has its banks in the instruction, so the code that copies is built on the stack, in bank $00, and an rtl goes to
;; it. In memory's order it is ldx, ldy, lda, mvn and a jmp back to <MoveMemory::Copied>.
;; The language card's area shows RAM meanwhile, with the bank that L gives.
;;
;; The count is A2 less A1, in 16 bits: an A2 just below A1 copies a whole bank.
;; In: Address1 = the first address, Address2 = the last, TypedBank = their bank, Address4 = the destination,
;;     DestinationBank = its bank
MoveMemory = $FFB39D

.scope MoveMemory

;; Comes back from the code: takes it off the stack.
Copied = $FFB3EF

.endscope


;; Runs the V command (function $83): compares the bytes from A1 to A2 with those from A4 on, and prints each one that
;; differs, with its address, and the other one in parentheses.
;; In: Address1 = the first address, Address2 = the last, TypedBank = their bank, Address4 = the other ones,
;;     DestinationBank = their bank
VerifyMemory = $FFB3F6

;; Reads the byte at <Address1>, in <TypedBank>.
;; Inherit: <ReadMemory> Out
ReadAddress1 = $FFB426

;; Reads a byte in any bank, through a pointer in page zero.
;;
;; The pointers from <Address4> up are to <DestinationBank>, and the others to <TypedBank>. The language card's area
;; shows RAM meanwhile, with the bank that L gives, or whatever M says while <ShowingBreak> is not 0.
;; In: X = the address of a pointer in page zero
;; Out: A = the byte
;; Keeps: X, Y
;; Entry:
;;   Write = writes A
;;   Return = takes the data bank and the state off the stack, and returns
ReadMemory = $FFB428

.scope ReadMemory

;; Writes a byte in any bank.
;; In: A = the byte, X = the address of a pointer in page zero
;; Out: A = the byte
;; Keeps: X, Y
Write = $FFB42B

;; Takes the data bank and the state off the stack, and returns.
;; In: A = the byte, the stack = the data bank and the state
;; Out: A = the byte
Return = $FFB46F

.endscope


;; Puts back the state register, with the text page the screen shows now, and takes back the byte in the accumulator's
;; high half.
;; In: A = the state, with the byte in the high half
;; Out: A = the byte
RestoreState = $FFB472

;; Runs the "\" command (function $8B), which begins and ends the pattern for <FindPattern>.
;;
;; The first one makes the Monitor store what follows as after ":", from the second byte of <InputBuffer> on, over what
;; has been read of the line. The second one stores the last number, and then the pattern's length in the first byte.
;; The carriage return or character that the line begins with is not 0, which tells the first from the second.
StartPattern = $FFB480

;; Runs the P command (function $81): finds the pattern that <StartPattern> stored in memory from A1 to A2, and prints
;; the address of each place that has it.
;;
;; The search goes on after a place it has found. One whose last byte is at A2 is not found: the range has ended before
;; the pattern has.
;; In: Address1 = the first address, Address2 = the last, TypedBank = their bank
FindPattern = $FFB4AA

;; Writes $55 with the command $37 to the clock chip, and 0 to its test register, at power-up.
PrepareClock = $FFB4F2

;; Gives the Control Panel's settings their standard values, from <SettingDefaults>, and the rest of the copy $FF; then
;; writes it all to the chip, with its checksum. ROM 03 leaves the bytes from `KEPT_SETTINGS` to `KEPT_SETTINGS_END` as
;; they are when bit 7 of <MegaInterruptFlags> is set.
ResetSettings = $FFB501

;; Writes the copy of the battery-powered memory to the chip, with its checksum: <FirmwareVectors> comes here.
WriteSettings = $FFB51C

;; Reads the chip's battery-powered memory into the copy, and checks it: the vector at $E10084 comes here.
;;
;; When a setting is out of its range or the checksum is wrong, it gives every setting its standard value, in the chip
;; too (<ResetSettings>). The settings that hold the RAM disk's sizes, <SETTING_RAM_DISK_MINIMUM> and
;; <SETTING_RAM_DISK_MAXIMUM>, may have any value.
;; Out: carry = clear when the memory was good, set when it had to be reset
;; Also: TOREADBR (IIGSFR87)
ReadSettings = $FFB53E

;; Reads the time from the clock chip into <ClockTime>: the vector at $E1008C comes here.
;;
;; It reads the four bytes twice, and starts over while the two readings differ, 255 readings at most.
;; Out: carry = clear, or set when they still differed
;; Entry:
;;   PullStatus = pulls the flags, and returns with the carry set
;; Also: TOREADTIME (IIGSFR87)
ReadTime = $FFB5A0

.scope ReadTime

;; Pulls the flags, then returns with the carry set.
PullStatus = $FFB5DD

.endscope


;; What the vectors in bank $E1 that no one has taken jump to: it returns with the carry set, which says that nothing
;; was done.
;; Out: carry = set
;; Keeps: A, X, Y
DefaultVector = $FFB5DE

;; The end of <ReadTime> when it has the time: pulls the data bank and the flags, and returns with the carry clear.
;; Entry:
;;   PullStatus = pulls the flags alone
ReturnClear = $FFB5E0

.scope ReturnClear

;; Pulls the flags, and returns with the carry clear.
PullStatus = $FFB5E1

.endscope


;; Sets the clock chip's time from <ClockNewTime>: the vector at $E10088 comes here.
;;
;; It writes the four bytes and reads them back, up to 256 times, until they are the same.
;; Out: carry = clear, or set when they never were
;; Also: TOWRITETIME (IIGSFR87)
WriteTime = $FFB5E4

;; Adds up the copy of the battery-powered memory, $00-$FB: from the end down, it turns the sum left a bit and adds the
;; word at each address, so that each byte but the first and the last counts
;; in two words.
;; Out: X = the checksum, A = the checksum with every other bit turned over; both 16 bits, as the registers are then
GetChecksum = $FFB61D

;; Reads or writes a byte of the chip's battery-powered memory.
;;
;; The command is two bytes: the first is %00111 and the address's bits 7-5, with bit 7 set to read, and the second has
;; the address's bits 4-0 from bit 2 up.
;; In: Y = the address, A = the byte to write, overflow = set to read, clear to write
;; Out: A = the byte
;; Keeps: X, Y
TransferSetting = $FFB635

;; Writes a register of the clock chip.
;; In: A = the command, Y = the byte
;; Keeps: X, Y
WriteClock = $FFB664

;; Reads or writes a register of the clock chip.
;; In: A = the command, overflow = set to read, clear to write, Y = the byte to write
;; Out: A = the byte
;; Keeps: X, Y
TransferClock = $FFB665

;; Sends a byte to the clock chip, and keeps the chip for more.
;; In: A = the byte
;; Keeps: X, Y, B
;; Entry:
;;   Transfer = sends or takes a byte
TransferClockByte = $FFB669

.scope TransferClockByte

;; Sends or takes a byte.
;; In: A = the byte to send, overflow = set to take one instead
;; Out: A = the byte
;; Keeps: X, Y, B
Transfer = $FFB66A

.endscope


;; Starts the devices again after the ADB microcontroller has reset itself: what <MicroVector> jumps to. It is
;; <ResetDevices> with the firmware's cursor kept.
;; Out: carry = clear
MicroInterrupt = $FFB686

;; Resets the devices (function $A3, or $91 in ROM 00): the serial ports' clock, the firmware's memory, the settings and
;; the ADB microcontroller.
;;
;; When <SoftEntryVector> is valid, the machine was running: the slots stay as they are but for slot 3, and the Tool
;; Locator is reset. Otherwise the machine is starting, and the slots follow the settings too.
ResetDevices = $FFB695

;; Finds whether <SoftEntryVector> is valid, as the reset handler does.
;; Out: zero = set when it is
;; Keeps: X, Y
CheckSoftEntry = $FFB6EB

;; Reads the settings from the chip and makes the machine as they have it: the vector at $E10094 comes here.
;; In: carry = clear to select the slots too, set to leave them
;; Out: carry = clear
;; Also: TOBRAMSETUP (IIGSFR87)
ApplySettings = $FFB6F4

;; Gives each slot its card or its built-in firmware, as the settings have it.
;; Entry:
;;   Slot3 = selects slot 3's alone
SelectSlots = $FFB715

.scope SelectSlots

;; Selects slot 3's alone.
Slot3 = $FFB72A

.endscope


;; Reads the settings, and applies all of them but the slots.
ApplyMost = $FFB737

;; Applies the display's settings: the colors, the border, 50 or 60 Hz, the character set's language, and color or
;; monochrome. The Control Panel calls it too.
ApplyDisplay = $FFB76E

;; Where the hardware's vectors for ABORT, with the carry set, and COP, with it clear, come from bank $00, for the jumps
;; to them in bank $E1.
AbortOrCoprocessor = $FFB7B4

;; Handles COP and ABORT as a BRK: what <CoprocessorVector> and <AbortVector> jump to.
BreakLike = $FFB7BE

;; Handles an IRQ, or a BRK: what <InterruptVectors> jumps to.
;;
;; The serial chip comes first, with as little saved as it can do with. The rest of the machine's state is saved, and
;; main memory's page zero, stack and page one of text put in place, only once it is clear that the serial chip is not
;; what interrupted, or that no one has dealt with it.
;; In: overflow = set for a BRK in native mode, clear for an IRQ in either mode or a BRK in emulation mode
;; See: <RestoreProgram>, <CallUser>
HandleInterrupt = $FFB7CC

;; Goes back to an interrupted program, with the registers from <BreakAccumulator> up.
;;
;; The user's handler comes back here too, through an rtl that <CallUser> put on the stack, and is called again while
;; <UserInterrupts> has more bits.
;; Entry:
;;   State = restores all but the slot's ROM
;;   Registers = restores the registers, the shadow register and the speed register
RestoreProgram = $FFBA3E

.scope RestoreProgram

;; Restores the memory switches and the stack.
State = $FFBA66

;; Restores the registers.
Registers = $FFBA86

.endscope


;; Notes in <UserInterrupts> that a vector's routine left its interrupt.
;; In: carry = set when it did
;; Keeps: X, Y
NoteForUser = $FFBAA3

;; Calls the user's handler when <UserInterrupts> has something, and goes back to the program otherwise.
CallUserIfAny = $FFBAAF

;; Calls the user's handler for an IRQ, through <Apple2gsMonitor:CallUserIrq>, or for a BRK, through
;; <Apple2gsMonitor:Break>'s jump, in emulation mode at the slow speed. An IRQ's returns with an rti.
;; Entry:
;;   KeepKind = calls it for a BRK, when the overflow is set
CallUser = $FFBAB5

.scope CallUser

;; Calls it for a BRK, when the overflow is set.
KeepKind = $FFBAB6

.endscope

;; The messages that <ShowCopyright> prints, as <PrintMessage> takes them, in the order of their numbers.
;;
;; A message starts with a byte below $20 and ends with a 0, or it is plain ASCII up to a last character with bit 7 set.
;; A byte from 1 to $1F is a count for the character after it.
.scope StartupMessages

;; The machine's name (message <MESSAGE_STARTUP>).
MachineName = $FFBB11

;; Apple's copyright notice.
AppleCopyright = $FFBB1E

;; A message with nothing in it.
Empty1 = $FFBB46

;; The name of the firmware's author, which nothing prints.
Author = $FFBB48

;; Another message with nothing in it.
Empty2 = $FFBB58

;; AppleSoft's copyright, which nothing prints.
MicrosoftCopyright = $FFBB5A

;; The copyright notice's end.
AllRights = $FFBB68

;; What comes before the ROM's version.
RomVersion = $FFBB7F

.endscope


;; The line of the screen for each message, from <MESSAGE_STARTUP> up.
CopyrightLines = $FFBB8E

;; Shows the machine's name, the copyright notices and the ROM's version (function $A4).
ShowCopyright = $FFBB94

;; The four jumps for the vectors from <InterruptVectors> up: the interrupt manager's, COP's, ABORT's and the system
;; failure's.
VectorTable1 = $FFBBC2

;; The ten jumps for the vectors from <FirmwareVectors> up, right after the four of <VectorTable1>.
;;
;; They write and read the battery-powered memory, set and read the time, show the Control Panel, apply the settings,
;; print a message for an 8-bit and a 16-bit A, run the user's Control-Y routine, and show the Alternate
;; Display Mode accessory.
VectorTable2 = $FFBBD2

;; The names of the people who made the machine (message $FE): in three columns, for a screen of 40.
Credits = $FFBBFA

;; The addresses in bank $E1 of the 200 lines of the Super Hi-Res screen, 160 bytes each, for QuickDraw II.
SuperHiResLines = $FFBD74

;; Returns from a tool set's function. It moves the two return addresses, the function's and its caller's, up over the
;; parameters, which removes those. No code in the ROM comes in at the first two entries.
;; In: Y = the bytes of the parameters
;; In: S = the two return addresses, three bytes each, then the parameters
;; Out: A = the error, or 0, carry = set for an error
;; Entry:
;;   WithErrorAndDirect = X has the error, and the direct page register is on the stack
;;   WithDirect = there is no error, and the direct page register is on the stack
;;   WithoutError = there is no error
;;   WithError = X has the error
ToolReturn = $FFBF04

.scope ToolReturn

WithErrorAndDirect = $FFBF04

WithDirect = $FFBF07

WithoutError = $FFBF08

WithError = $FFBF0B

.endscope


;; Returns from a function with four bytes of parameters, without an error.
ReturnParameters4 = $FFBF3B

;; Returns from a function without parameters, without an error. Functions 7 and 8 do only this.
ReturnNoParameters = $FFBF40

;; The Scheduler's function pointer table: the number of functions and one, then the functions' addresses less one.
SchedulerFunctions = $FFBF45

;; Makes the busy word 0 and the queue empty, and points the busy word's vectors at the Scheduler (function $0107).
;; It changes only the vectors' addresses: their JMLs are there already.
;; Entry:
;;   SchReset = leaves the vectors as they are (function $0507)
SchBootInit = $FFBF71

SchedulerFunctionsEnd = $FFBF71

.scope SchBootInit

SchReset = $FFBF73

.endscope


;; Does nothing (function $0207), and neither does the function that shuts the Scheduler down ($0307).
SchStartUp = $FFBFA0

;; Returns the Scheduler's version (function $0407).
;; Out: S = the version, after the return addresses
;; Entry:
;;   SchStatus = returns that the Scheduler is active, $FFFF (function $0607)
SchVersion = $FFBFA2

.scope SchVersion

SchStatus = $FFBFA7

.endscope


;; Empties the queue without running its tasks (function $0A07).
SchFlush = $FFBFAE

;; Puts a task in the queue (function $0907), which has room for four. <DecrementBusy> runs it.
;; In: S = the task's address, four bytes, after the return addresses
;; Out: S = $00FF for a task in the queue, 0 when it is full, after the task's address
SchAddTask = $FFBFB7

;; Subtracts 1 from the busy word, which does not go below 0, and at 0 runs the tasks in the queue, first in first out:
;; what <DecrementBusyVector> jumps to. A task that uses the busy word itself does not start the queue again.
;;
;; It is called far with 16-bit registers. Each task is called far with 16-bit registers, the data bank $E0 and the
;; interrupts off, and returns with an rtl, with registers of either size.
;; Keeps: A, X, Y
DecrementBusy = $FFBFEA

;; Gets the busy word. No code in the ROM calls it.
;; Out: A = the busy word
GetBusy = $FFC057

;; Adds 1 to the busy word: what <IncrementBusyVector> jumps to. It is called far with 16-bit registers.
;; Keeps: A, X, Y
IncrementBusy = $FFC05C

;; Goes to <ReinstallAccessories>, for the Desk Manager in bank $FE, which calls it far.
ReinstallAccessoriesEntry = $FFC06E

;; Goes to <InterruptVectors>, for a BRK in native mode, and sets the V flag to say so.
;; Entry:
;;   Interrupt = for an IRQ in either mode or a BRK in emulation mode; clears the V flag
NativeBreak = $FFC071

.scope NativeBreak

Interrupt = $FFC074

.endscope


;; Goes to <AbortOrCoprocessor> for an ABORT, and sets the carry to say so.
;; Entry:
;;   Coprocessor = for a COP; clears the carry
Abort = $FFC079

.scope Abort

Coprocessor = $FFC07B

.endscope


;; Prints a message of the table at <MessagePointer>.
;;
;; A message is one of three kinds, by its first byte. From $20 up, it is text without bit 7, which is printed with it
;; set, up to a last character from $A0 up, or to a 0. A first byte of 0 is skipped, and the bytes after it are printed
;; as they are, up to a 0. A first byte below $20 starts such a message too, and is a count for the byte after it. In
;; every kind, a byte from 1 to $1F is a count: it prints the character after it that many times.
;; In: A = the message's number
;; Entry:
;;   Message16 = takes a number of 16 bits. The registers have 16 bits before it and 8 after it.
PrintMessage = $FFC080

.scope PrintMessage

Message16 = $FFC085

.endscope


;; The names of the registers that the "=" command sets: A, X, Y, S, D, P, B, K, M, Q, L, m, x, e and F, then T and a
;; carriage return. ROM 03 has d before F, and V before T.
CommandCharacters = $FFC0EA

;; The letters for the arrow keys in <ArrowKeys>, in its order: J, K, M and I.
ArrowLetters = $FFC0FB

CommandCharactersEnd = $FFC0FB

;; Inherit: <Apple2gsFirmware:ArrowKeys>
ArrowKeys = $FFC3FA

;; Inherit: <Apple2gsSlots:PrintMessage8Far>
PrintMessage8Far = $FFC4F3

;; Inherit: <Apple2gsSlots:PrintMessage16Far>
PrintMessage16Far = $FFC4F7

;; Where the bytes of <MouseSignature> are in a mouse card's ROM.
MouseSignatureOffsets = $FFFB67

;; The bytes that a mouse card's ROM has at <MouseSignatureOffsets>.
MouseSignature = $FFFB6B

