; rom: $7600-$C0FF sha256=9aa4bbd351766d224e70be6979dfec0b8b1726af1a65ff38f3c4c9e1b25e235f
; bank: $FF
; a16: $760A-$7621
; a16: $7809-$780B
; a16: $78D3-$78D5
; a16: $7908-$7911
; a16: $7943-$7951
; a16: $7968-$796A
; a16: $7C03-$7C05
; a16: $7FD3-$7FDE
; a16: $8FDE-$9019
; a16: $951F-$9521
; a16: $99B7-$99B9
; a16: $9A7A-$9A82
; a16: $9B05-$9B07
; a16: $9B6A-$9B96
; a16: $9BD1-$9BD9
; a16: $9C6D-$9CAD
; a16: $9D90-$9DA4
; a16: $A222-$A229
; a16: $A3CF-$A3D1
; a16: $A534-$A536
; a16: $A649-$A653
; a16: $A74A-$A74C
; a16: $A88A-$A88C
; a16: $B24E-$B250
; a16: $B308-$B30A
; a16: $B4F9-$B75F
; a16: $BA5C-$BA6D
; a16: $BC7F-$BC94
; a16: $C082-$C084
; i16: $771B-$771D
; i16: $77A8-$786C
; i16: $7964-$798B
; i16: $7F64-$819B
; i16: $8F25-$8F2C
; i16: $8FF6-$902C
; i16: $9140-$91D9
; i16: $946F-$9471
; i16: $9AD9-$9AEF
; i16: $9C89-$9CC3
; i16: $9F48-$9F4A
; i16: $A152-$A160
; i16: $A32D-$A32F
; i16: $A3D6-$A3D8
; i16: $A419-$A42E
; i16: $A549-$A54B
; i16: $A69C-$A6A3
; i16: $A6F1-$A6F3
; i16: $A90E-$A931
; i16: $B5DB-$B70D
; i16: $BB67-$BB69
; data: $7676-$7693
; data: $769D-$7707
; data: $770C-$7717
; data: $799E-$79B7
; data: $7A2A-$7A2D
; data: $7B58-$7BF2
; data: $7C8C-$7F61
; data: $81FB-$81FB
; data: $82ED-$8E9D
; data: $8F1D-$8F1D
; data: $A243-$A246
; data: $A70D-$A714
; data: $AB08-$AB47
; data: $AE24-$AFB1
; data: $B429-$B42C
; data: $B541-$B560
; data: $BB5A-$BB5A
; data: $BFF3-$C06D
; data: $C073-$C073
; data: $C07A-$C07A
; data: $C0EA-$C0FF
;; The names of the Apple IIgs's Functions, ROM 03, $7600-$C0FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; The firmware function that prints the character in A in 80 columns, for <Apple2gsMonitor:ScreenOutByWidth>.
FIRMWARE_OUTPUT = 0

;; What <GetPanelKey> returns after an up or down arrow.
KEY_NONE = 0

;; Stops what it does and clears its buffers.
ADB_COMMAND_ABORT = 1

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

;; The first <MicroVersion> of the machine with 1 MB on its board.
MICRO_VERSION_1_MB = 6

;; The row that says whether the three colors are the standard ones.
ROW_STANDARDS = 6

;; Where a function finds the speed that <Apple2gsMonitor:CallFirmware> pushed: under the return to
;; <ReturnFromFunction>, the ROM's state and the far return address.
STACKED_SPEED = 7

;; Writes a byte to its memory: the address and the byte follow.
ADB_COMMAND_WRITE_MEMORY = 8

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; Reads a byte of its memory, whose address follows, low byte first.
ADB_COMMAND_READ_MEMORY = 9

;; How many times <SendByte> starts again while the microcontroller has not taken the byte before.
SEND_TRIES = 10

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

;; What the opcodes of bpl to beq have in <BRANCH_OPCODE_MASK>.
BRANCH_OPCODE = 16

;; Inherit: <Apple2gsFirmware:MODE_CURSOR_OFF>
MODE_CURSOR_OFF = 16

;; The bit of <MouseStatus> for button 1 down.
MOUSE_BUTTON_1 = 16

;; The bit of <MegaInterruptFlags> and <MegaInterruptEnable> for the quarter-second timer.
QUARTER_SECOND_INTERRUPT = 16

;; The bit for a screen whose settings Return saves and Escape leaves alone; the menu has it clear.
SCREEN_SAVES = 16

;; `ArbitrateSlots`'s error for a slot that it cannot give.
SLOT_NOT_AVAILABLE = 16

;; Sets the keypad's mouse from two bytes, with the microcontroller of a machine with 1 MB alone.
ADB_COMMAND_MOUSE = 18

;; Sends the two bytes at <SettingMicroByte1>, with the microcontroller of a machine with 1 MB alone. Apple's documents
;; don't have it, nor what the bytes do.
ADB_COMMAND_LAST_SETTINGS = 19

;; The line above the one that names the keys. The frame's sides reach the keys' line.
LAST_FRAME_LINE = 21

;; The column of the frame around the time.
TIME_COLUMN = 23

;; The character that makes the 80-column firmware print capitals without bit 7 as MouseText.
MOUSETEXT_ON = 27

;; The bits of an opcode that <BRANCH_OPCODE> is in.
BRANCH_OPCODE_MASK = 31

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

;; The bit of <SpeedRegister> that is set when the power comes on.
SPEED_POWER_ON = 64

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

;; Writes two bytes to a device's register: the register goes in bits 5 and 4, and the address in the low ones.
ADB_COMMAND_LISTEN = 128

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

;; The byte of the microcontroller's memory that says that the machine was on before.
MICRO_MARK = 165

;; Inherit: <Apple2gsMonitor:SOFT_ENTRY_CHECK>
SOFT_ENTRY_CHECK = 165

;; What takes a letter shifted left to its code, counted from <Opcodes::LETTER_BASE>, in bits 1-5, below bits 6 and 7
;; set.
LETTER_OFFSET = 190

;; The bits of <EightyColumns::Mode> that must be clear for the 80-column firmware's routines: Pascal's, its hidden
;; cursor and inverse text, Pascal 1.0's, and bit 6. All are set while the firmware is off.
MODE_NOT_BASIC = 214

;; The bits of a letter that make it uppercase.
UPPERCASE_MASK = 223

;; The sound chip's register for its interrupts: bit 7 is clear when an oscillator has one.
SOUND_CHIP_INTERRUPT = 224

;; The first message that <Apple2gsFunctions:ShowCopyright> prints, the machine's name.
MESSAGE_STARTUP = 245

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

;; Moves up: the source and the destination both go up by 1 for each byte.
MOVE_UP = 2053

;; Moves down: both go down by 1.
MOVE_DOWN = 2058

;; The Toolbox's `SaveScrn`, in the Desk Manager: saves the text screen.
TOOL_SAVE_SCREEN = 2309

;; The error for a microcontroller that does not answer.
ADB_ERROR_NO_SYNC = 2321

;; The Toolbox's `ReadTimeHex`, in the Miscellaneous Tool Set: gives the date and time in eight bytes.
TOOL_READ_TIME = 3331

;; The Toolbox's `InstallCDA`, in the Desk Manager: adds a classic desk accessory.
TOOL_INSTALL_CDA = 3845

;; How many times <SendByte> looks for the last byte to be taken.
ADB_LOOKS = 7500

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

;; The size to select.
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

;; The largest size that can be selected.
Largest = $01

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

;; An empty row.
Blank = $02

.endscope

.scope Screens continued

;; The speed.
Speed = $02

.endscope

.scope ClockRows continued

;; The date's format.
DateFormat = $03

.endscope

;; What <MoveInfo> has on the stack, by its offset from D. Its caller pushes the command and all that is after it here,
;; and it takes them off.
.scope MoveFrame

;; An instruction and its operand's two banks, and an rtl after it: mvn, or mvp for a command down.
Instruction = $03

.endscope

.scope RamDiskRows continued

;; The heading "RAM Status".
Status = $03

.endscope

.scope Screens continued

;; The date and the time.
Clock = $03

.endscope

.scope ClockRows continued

;; An empty row.
Blank = $04

.endscope

.scope MoveFrame continued

;; The banks: the destination's, then the source's.
Banks = $04

.endscope

.scope Panel continued

;; How many rows the screen has.
RowCount = $04

.endscope

.scope RamDiskRows continued

;; The RAM disk's size.
Size = $04

.endscope

.scope Screens continued

;; The languages and the keyboard.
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

;; The memory in use.
Used = $05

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

;; The free memory.
Free = $06

.endscope

.scope Screens continued

;; The port in slot 1.
Printer = $06

.endscope

.scope ClockRows continued

;; The second.
Second = $07

.endscope

.scope MoveFrame continued

;; How many bytes less one the next mvn or mvp moves, a word. After the move it has the low word of what is left.
PartCount = $07

.endscope

.scope RamDiskRows continued

;; Another empty row.
Blank2 = $07

.endscope

.scope Screens continued

;; The port in slot 2.
Modem = $07

.endscope

.scope ClockRows continued

;; The time's format.
TimeFormat = $08

.endscope

.scope RamDiskRows continued

;; Whether the next reset makes the RAM disk again.
Resize = $08

.endscope

.scope Screens continued

;; The RAM disk's size.
RamDisk = $08

.endscope

.scope MoveFrame continued

;; The return address, three bytes.
ReturnAddress = $09

.endscope

.scope Panel continued

;; The address that <RestoreScreenHoles> goes through, a word.
HolePointer = $09

.endscope

.scope Screens continued

;; The mouse, and the keypad as a mouse.
Mouse = $09

;; An empty row of the menu.
Blank = $0A

.endscope

.scope Panel continued

;; The screen holes that <RestoreScreenHoles> puts back, 16 bytes.
SavedHoles = $0B

.endscope

.scope Screens continued

;; The menu itself. Its last row, "Quit", has the same number.
Menu = $0B

.endscope

.scope MoveFrame continued

;; The command, a word.
Command = $0C

.endscope

.scope StepTail

;; How many bytes <DoInstruction> copies.
Size = $0C

.endscope

.scope MoveFrame continued

;; How many bytes to move, a long. <MoveInfo> changes it: less one for mvn and mvp, and below 0 for the others.
Count = $0E

;; The high word of <Count>.
CountHigh = $10

;; The destination, a long.
Destination = $12

;; The destination's bank, a word.
DestinationBank = $14

;; The source, a long.
Source = $16

;; The source's bank, a word.
SourceBank = $18

.endscope

.scope Panel continued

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


;; The bank of the instruction, after its address in <ProgramCounter>.
StepBank = $3C

;; An address for <PullByte> and <PushByte>, or of the instruction after a call that runs in one go: three bytes, with
;; the bank in <StepAddressBank>.
StepAddress = $3D

;; The opcode to try, and then the one to store; before that, the letters or the format positions left to read.
TriedOpcode = $3D

.scope Panel continued

;; The number for <PrintDecimalWord>, a word.
Number = $3E

.endscope


;; Set to <Opcodes::BRACKETS> when the operand has a bracket.
TypedBrackets = $3E

;; The bank of <StepAddress>.
StepAddressBank = $3F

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

;; The bytes of the text page that belong to a slot's ROM, with those of the seven rows after: the first is for slot 0.
SlotHoles = $0478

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

;; Inherit: <Apple2gsSmartPort:StartDiskPort>
StartDiskPort = $5600

;; Inherit: <Apple2gsSelfTest:SelfTest>
SelfTest = $6400

.scope ListInstructions

;; Where all but a jsl goes that is not a call to ProDOS 8.
NoCall = $AC14

.endscope


;; The register that sets color or monochrome: bit 7 set for monochrome.
MonochromeSelect = $C021

;; The text's color in bits 7-4, and its background's in bits 3-0.
TextColors = $C022

;; The video chip's interrupts: bit 7 set for any, bit 6 for the clock's second, bit 5 for the scan line and bit 4 for
;; the external one. Bits 2-0 turn the three on, in the same order.
VgcInterrupts = $C023

;; The keys held with the last key that the ADB microcontroller sent.
KeyModifiers = $C025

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

;; Starts the machine from the AppleTalk network, with the network on the printer port, slot 1.
StartFromNetwork1 = $C1E0

;; Starts the machine from the AppleTalk network, with the network on the modem port, slot 2.
StartFromNetwork2 = $C2E0

;; The entry of slot 3, for the built-in firmware or a card.
Slot3Entry = $C300

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

;; Inherit: <Apple2gsFirmware:StartBlink>
StartBlink = $C3EA

;; Inherit: <Apple2gsSlots:MouseSlot::SetMouse>
SetMouse = $C460

;; Inherit: <Apple2gsSlots:MouseSlot::InitMouse>
InitMouse = $C476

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

;; Inherit: <Apple2gsFirmware:TakeKeyboardKey>
TakeKeyboardKey = $CF6B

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
RestoreSlotsAndSpeed = $F9E2

;; Inherit: <Apple2gsMonitor:Startup::CheckSlot3Rom>
CheckSlot3Rom = $FA2C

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

;; GS/OS's and ProDOS 16's vector: a program calls it with jsl, with the call's number and an address after that.
OperatingSystemVector = $E100A8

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

;; The high byte of <EmulationStack>, the stack pointer for the auxiliary stack, from before the interrupt.
KeptSecondStack = $E1011C

;; A, a word, and after it X and Y.
SavedAccumulator = $E10120

;; The X register.
SavedIndexX = $E10122

;; The X register's high byte.
SavedIndexXHigh = $E10123

;; The Y register.
SavedIndexY = $E10124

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

;; d: whether <Apple2gsFunctions:ListInstructions> leaves m and x as they are at a rep or a sep. With 0 it sets them
;; from the operand.
KeepListWidths = $E10133

;; F: the mask for the characters that commands store as text.
TextFilter = $E10134

;; The character that Control-^ gave the cursor, or the firmware's own: $FF in 40 columns and 0 in 80.
CursorCharacter = $E10135

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <Apple2gsMonitor:CheckCursorTaken> clears it.
OutputState = $E10137

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = $E10138

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = $E10139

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

;; Bit 7 is set when the Open Apple key was down at the reset.
OpenAppleAtReset = $E10140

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

;; The mark register that <Apple2gsFunctions:ResetAdb> read from the ADB microcontroller.
MicroMarkRead = $E10168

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

;; The stack pointer that `StepProgram` keeps, 16 bits: its high byte is <PatternBank>.
StepStack = $E1018C

;; The bank from before a pattern: `StartPattern` keeps it from the first backslash to the second. It is also the high
;; byte of <StepStack>.
PatternBank = $E1018D

;; The ADB microcontroller's version, a byte. It tells the machines apart.
MicroVersion = $E1018E

;; Not 0 while <Apple2gsFunctions:ShowBreak> prints the instruction, for <ReadMemory> to take the program's memory as it
;; was.
ShowingBreak = $E1018F

;; The mouse's X position.
ToolMouseX = $E10190

;; The mouse's Y position.
ToolMouseY = $E10191

;; The high byte of <ToolMouseX>.
ToolMouseXHigh = $E10192

;; The high byte of <ToolMouseY>.
ToolMouseYHigh = $E10193

;; Inherit: <MouseLimitsY>
ToolMouseLimitsY = $E10194

;; Inherit: <MouseStatus>
ToolMouseStatus = $E10196

;; Inherit: <MouseLimitsX>
ToolMouseMode = $E10197

;; A jump to <Apple2gsFunctions:DispatchFunction>, which runs the function whose number is in Y.
FunctionJump = $E10198

;; A jump to <Apple2gsFunctions:CallBank0::Call>.
Bank0Jump = $E1019C

;; Bits 7-6 of a byte of the ADB microcontroller's memory, $E8, which ROM 03 reads at power-up.
MicrocontrollerFlags = $E101A5

;; Not 0 once <SlotHoles> have been cleared.
SlotHolesCleared = $E101A6

;; The bank of the end of a range that the Monitor's commands use.
EndBank = $E101A7

;; What the screen shows while a program is stopped: bit 7 set for the program's own.
ShownScreen = $E101A8

;; What the interrupt handler calls for an interrupt that nothing else took: a jump.
OtherHook = $E101A9

;; What the interrupt handler calls after vertical blanking, the mouse, the quarter-second timer and the ADB
;; microcontroller's interrupts, and each time that a user's handler returns: a jump. After another interrupt that a
;; vector's routine served it returns without it.
InterruptEndHook = $E101AD

;; Bit 6 set when the last reset was the power coming on.
PowerOnFlag = $E101B1

;; What MIDI programs poll with while interrupts are off for long: a jump.
MidiPollVector = $E101B2

;; How <Apple2gsFunctions:Trace> and <Apple2gsFunctions:Step> go.
StepFlags = $E101BA

;; The screen that the stopped program had.
ProgramScreen = $E101BB

;; The slot with the AppleTalk network, 1 or 2, or 0 without one: three bytes with the same number.
NetworkSlots = $E101C0

;; Where the AppleTalk network is: 0 for nowhere, 1 for the printer port and 2 for the modem port.
NetworkPort = $E101C1

;; The instruction that <Apple2gsFunctions:Step> runs, with what it needs around it.
StepCode = $E101C3

;; The stopped program's emulation stack pointer.
KeptEmulationStack = $E101CF

;; The first vector of <Apple2gsFunctions:VectorTable3>, a jump: GS/OS's MOVE_INFO, `MoveInfo`.
MoveInfoVector = $E10200

;; The vector for GS/OS's SET_SYS_SPEED, `SetSystemSpeed`.
SetSystemSpeedVector = $E10204

;; The vector for GS/OS's DYN_SLOT_ARBITER, `ArbitrateSlots`.
SlotArbiterVector = $E10208

;; The interrupt handler calls it before it looks for the interrupt: a jump.
EarlyInterruptVector = $E1021C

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

;; The Control Panel's keyboard layout.
SettingLayout = $E102EA

;; The Control Panel's keyboard buffer.
SettingKeyboardBuffer = $E102EB

;; The Control Panel's speed of a repeating key.
SettingRepeatSpeed = $E102EC

;; The Control Panel's delay before a key repeats.
SettingRepeatDelay = $E102ED

;; The Control Panel's shifted letters with Caps Lock down: not 0 for lowercase.
SettingShiftLowercase = $E102EF

;; The Control Panel's fast space and delete keys.
SettingFastSpace = $E102F0

;; The Control Panel's dual speed for the arrow keys.
SettingDualSpeedKeys = $E102F1

;; A byte for the ADB microcontroller. The Control Panel does not show it.
SettingMicroByte1 = $E102F2

;; A second byte for the ADB microcontroller. The Control Panel does not show it.
SettingMicroByte2 = $E102F3

;; The Control Panel's format for the date.
SettingDateFormat = $E102F4

;; The Control Panel's format for the time: 1 for 24 hours.
SettingTimeFormat = $E102F5

;; The RAM disk's size, in units of 32 KB.
SettingRamDiskMinimum = $E102F6

;; Whether the RAM disk is resized after a reset.
SettingResizeRamDisk = $E102F8

;; The Control Panel's mouse tracking.
SettingMouseTracking = $E102F9

;; The Control Panel's delay before a keyboard mouse's key repeats.
SettingMouseDelay = $E102FB

;; The Control Panel's acceleration of the keyboard mouse.
SettingMouseAcceleration = $E102FC

;; The Control Panel's highest speed of the keyboard mouse.
SettingMouseSpeed = $E102FD

;; How many display languages the machine has.
SettingLanguageCount = $E102FE

;; The numbers of the display languages that the machine has.
SettingLanguages = $E102FF

;; How many keyboard layouts the machine has.
SettingLayoutCount = $E10307

;; The numbers of the keyboard layouts that the machine has.
SettingLayouts = $E10308

;; What slot 1 has.
SettingSlot1 = $E10318

;; Not 0 for the firmware's own desk accessories, such as the Monitor.
SettingAccessories = $E10319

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

;; The ADB Tool Set's state, a byte.
AdbState = $E10FD6

;; The ADB Tool Set's events, a byte.
AdbEvents = $E10FD7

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
InstallMemoryPeeker = $FE0004

;; What <Apple2gsFunctions:HandleInterrupt> calls for Control-Open Apple-Escape with the Shift key down.
ShiftedDeskManager = $FE0008

;; Makes the AppleTalk network's memory ready at power-up: goes to <Apple2gsAppleTalk:PrepareNetwork>.
PrepareNetwork = $FE000C

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FE0010

;; Sends the ADB microcontroller a command.
SendMicroCommand = $FE0014

;; Plays a sound for the credits.
PlayCreditsSound = $FE0018

;; Sets the stack pointers kept for the firmware at <EmulationStack>, and two jumps in bank $E1: <FunctionJump> to
;; <DispatchFunction> and <Bank0Jump> to <CallBank0>, past its own jump to there.
;; In: A = the low bytes of the stack pointers
PrepareFirmwareVectors = $FF7600

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as
;; <Apple2gsMonitor:DispatchFunction>.
SetFirmwareVectors = $FF7600

;; Runs the firmware function whose number is in Y, with the ROM at $C100-$CFFF switched in for it.
;;
;; <Apple2gsMonitor:CallFirmware> calls it far, in native mode at the fast speed, with the speed it puts back and A on
;; the stack. The function is reached by an rts, and its own rts goes to <ReturnFromFunction>. It gets the A and X the
;; caller had, and X in Y too: the function's number is lost.
;;
;; Numbers below $80 are the text screen's. Of them, <FIRST_TEXT_PAIR> and up run the 80-column firmware's routine while
;; none of <MODE_NOT_BASIC> is set, with its cursor brought up to date first; else they run the 40-column one.
;; In: Y = the function's number, the stack = the caller's A, the speed and the far return address
DispatchFunction = $FF7629

;; The text screen's functions, $00 and up, less one for the rts that goes to them; with 40 columns' routine for the
;; ones that have two.
TextFunctions = $FF7676

;; Where every function returns: keeps its A for <Apple2gsMonitor:CallFirmware> to pull, puts back whether slots or the
;; built-in ROM show at $C100-$CFFF, and returns far.
;; In: A = what the function returns
ReturnFromFunction = $FF7694

;; The routines of functions <FIRST_TEXT_PAIR> to $0E while the 80-column firmware is on for BASIC.
TextFunctions80 = $FF769E

;; The Monitor's commands and the rest, functions $80 and up.
CommandFunctions = $FF76B2

;; Runs a mouse call: what slot 4's ROM calls far, in native mode with 8-bit registers.
;; In: X = the call's offset in <MouseCall::Calls>
MouseCall = $FF7708

.scope MouseCall

;; The calls: INITMOUSE's, CLAMPMOUSE's, READMOUSE's, BASIC's and HOMEMOUSE's, and in ROM 03 `SetMouseMode`.
Calls = $FF770C

.endscope


;; Turns the mouse on or off, with the Toolbox's `SetMouse`. It leaves 16-bit registers.
;; In: A = the mode
SetMouseMode = $FF7718

;; Takes a character that BASIC prints to slot 4, or makes the line that BASIC reads from it.
;;
;; Control-A turns the mouse on, and Control-@ off. The first call for input comes to the entry for output, with
;; <InputHook> still at the slot's first byte.
;; In: Y = X as BASIC had it
;; In: A = the character: the one to print, or the one under the cursor
;; In: carry = clear for output, set for input
;; Out: X = the line's length for input
;; Out: A = <KEY_RETURN> for input, the character for output
MouseBasic = $FF7723

;; Moves the mouse to its low limits.
HomeMouse = $FF778D

;; Reads the mouse's movement into its positions and status, with the Toolbox's <ReadMouse>: gives it what slot 4's
;; screen holes have, and puts there what it returns.
;; Out: carry = clear
ReadMouse = $FF77B2

;; Starts the mouse, with the Toolbox's <InitMouse>, for slot 4.
InitializeMouse = $FF7807

;; Takes new limits for an axis from <ClampLow> and <ClampHigh>, with the Toolbox's <ClampMouse>, which gets the other
;; axis's limits as they were.
;; In: A = 0 for X, 1 for Y
ClampMouse = $FF7817

;; Writes a number with its sign, five digits or two, and a comma after it to the input line, for BASIC.
;; In: A = the number's low byte
;; In: X = the number's high byte
;; In: Y = the last digit's place in <InputBuffer>
;; Entry:
;;   Signed = the number is not negative; carry = set to write it with a minus
WriteNumber = $FF7882

.scope WriteNumber

Signed = $FF7893

.endscope


;; Writes a number's digits, the last first, down to the place of the number's sign.
;; In: LineNumberLow/LineNumberHigh = the number
;; In: Y = the last digit's place in <InputBuffer>
;; Out: Y = the sign's place
WriteDigits = $FF78AD

;; Sets the system's speed for <SetSystemSpeedVector>, GS/OS's SET_SYS_SPEED, and gives the one of before.
;; In: A = the speed, 16 bits: 0 for normal, 1 for fast, 2 for an accelerator card's and 3 for no change
;; Out: A = the speed of before, 0 or 1, 16 bits
SetSystemSpeed = $FF78D3

;; Selects a slot's built-in port or its card for <SlotArbiterVector>, GS/OS's DYN_SLOT_ARBITER (technical note IIgs
;; 69), or sets them all.
;;
;; A slot is not switched: the call only tells whether what is asked for is in use. Slot 3's comes from
;; <SlotC3RomState>, and slot 0 is never in use.
;;
;; To set them all, X has a bit for each port in its low byte, and one for each card in its high byte. This does not
;; change them, either: it gives those in use.
;; In: A = the slot in bits 0-2, bit 3 set for its card, and bits 8 and 9 set to set them all, X, 16-bit registers
;; Out: A = 0, or <SLOT_NOT_AVAILABLE>, carry = set for that one, X = a bit for each port and card in use
ArbitrateSlots = $FF790C

;; What <OtherHook> and <InterruptEndHook> start as: does nothing.
NoHook = $FF795B

;; Copies text page two from main memory to bank $E0, where the video circuits read it: the heartbeat task that
;; <Apple2gsMonitor:ToggleTextPage2Copy> adds. It runs again at the next heartbeat.
CopyTextPage2Task = $FF795C

;; Adds "Visit Monitor" and the Memory Peeker to the Control Panel's list of desk accessories (function $92), for the
;; Monitor's "#" command, unless they are there.
InstallAccessories = $FF796F

;; The handle the Desk Manager takes: the address of <Accessory>.
AccessoryHandle = $FF799E

;; The accessory's name and routines, as the Desk Manager has them.
Accessory = $FF79A2

;; Its name in the list.
AccessoryName = $FF79A3

;; Runs the Monitor as a desk accessory, until Control-Y.
;;
;; It saves the user's jump and the bytes of page zero it takes, and copies <MonitorStub> there. That enters the
;; Monitor in emulation mode, and takes the Control-Y command.
;; Entry:
;;   Return = goes back to the Desk Manager
;;   ShutDown = does nothing
VisitMonitor = $FF79B8

.scope VisitMonitor

;; Goes back to the Desk Manager, with what it changed put back. The Monitor's call of Control-Y left two bytes.
Return = $FF7A06

;; Does nothing.
ShutDown = $FF7A24

.endscope


;; The code that runs in page zero for <VisitMonitor>: enters the Monitor, and goes back to <VisitMonitor::Return>.
;; <VisitMonitor> puts this bank in its last byte.
;; Entry:
;;   Return = goes to <VisitMonitor::Return>
MonitorStub = $FF7A25

.scope MonitorStub

;; Goes to <VisitMonitor::Return>.
Return = $FF7A29

.endscope


;; Keeps the hardware from copying text page two to the screen's memory while <TextPage2TaskFlag> is 0, or lets it. A
;; machine whose ADB microcontroller is older than <MICRO_VERSION_1_MB> always has the bit clear: it does not copy.
;; Out: carry = set for a machine with 1 MB, clear for another
;; Keeps: X, Y
ShadowTextPage2 = $FF7A2E

;; Puts <SavedAccumulatorWidth> and <SavedIndexWidth> in <SavedProcessor>'s bits 5 and 4, from any widths. A loses its
;; low byte and Y is not kept. The high byte of a 16-bit X is lost too.
;; Keeps: P
KeepWidthFlags = $FF7A4C

;; Gives the machine the program's state and registers: the state and the speed registers, the shadow register, D, the
;; data bank, A, X, Y, the flags and the mode. The language card's bank comes from M here, not from L.
;;
;; Interrupts stay off whatever the program's flags say, and the return address must be on the program's stack.
LoadProgramState = $FF7A68

;; Keeps the program's registers and state, for the way back from it: A, X, Y, D, the data bank, the flags, the mode
;; and the state, shadow and speed registers.
;; Out: native mode, 8-bit registers, D = 0, DBR = 0, the fast speed
KeepProgramState = $FF7ACE

;; Keeps <EmulationStack>'s byte in <KeptEmulationStack>, and puts this routine's caller's stack pointer there, for an
;; interrupt while the program runs.
;; Keeps: X, Y
KeepEmulationStack = $FF7B48

;; The messages that <ShowCopyright> prints, as <PrintMessage> takes them, in the order of their numbers.
;;
;; A message starts with a byte below $20 and ends with a 0, or it is plain ASCII up to a last character with bit 7 set.
;; A byte from 1 to $1F is a count for the character after it.
.scope StartupMessages

;; The machine's name (message <MESSAGE_STARTUP>).
MachineName = $FF7B70

;; Apple's copyright notice.
AppleCopyright = $FF7B7D

;; A message with nothing in it.
Empty1 = $FF7BA5

;; The name of the firmware's author, which nothing prints.
Author = $FF7BA7

;; Another message with nothing in it.
Empty2 = $FF7BB7

;; AppleSoft's copyright, which nothing prints.
MicrosoftCopyright = $FF7BB9

;; The copyright notice's end.
AllRights = $FF7BC7

;; What comes before the ROM's version.
RomVersion = $FF7BDE

.endscope


;; The line of the screen for each message, from <MESSAGE_STARTUP> up.
CopyrightLines = $FF7BED

;; Shows the machine's name, the copyright notices and the ROM's version (function $A4).
ShowCopyright = $FF7BF3

;; Puts the machine's name in the middle of the screen's top line (function $A8), for the Monitor's reset.
;; Keeps: X, Y
ShowName = $FF7C24

;; The eight jumps for the vectors from <MoveInfoVector> up: those of <MoveInfo>, <SetSystemSpeed> and
;; <ArbitrateSlots>, the serial firmware's three entries, and two that do nothing.
VectorTable3 = $FF7C34

;; The four jumps for the vectors from <InterruptVectors> up: the interrupt manager's, COP's, ABORT's and the system
;; failure's.
VectorTable1 = $FF7C54

;; The ten jumps for the vectors from <FirmwareVectors> up, right after the four of <VectorTable1>.
;;
;; They write and read the battery-powered memory, set and read the time, show the Control Panel, apply the settings,
;; print a message for an 8-bit and a 16-bit A, run the user's Control-Y routine, and show the Alternate
;; Display Mode accessory.
VectorTable2 = $FF7C64

;; The names of the people who made the hardware, and of those who ran the project (message $F4): in two columns, for a
;; screen of 40.
HardwareCredits = $FF7C8C

;; The names of the people who made the firmware, the tools and the diagnostics (message $F3): in three columns.
Credits = $FF7D87

;; Synchronizes with the microcontroller and gives it the settings, or shows a fatal error. Then it looks at Open Apple
;; and Option: both start the self-test, and one makes the start a cold one. With Shift too, the RAM disk is made
;; again.
;;
;; The power that just came on makes the start a cold one too. The speed register has a bit for that on a machine with
;; 1 MB. On another it is a mark in the microcontroller's memory, which is not there then.
;;
;; Unlike ROM 01's, it does not ask for the languages and the layouts: the lists have all that there are.
;; In: DBR = $E1
;; Out: A, X, Y = 8 bits wide
;; Entry:
;;   SendAll = aborts the bus's work, then sends the settings
ResetAdb = $FF7F62

.scope ResetAdb

;; Aborts the bus's work, then sends the settings.
;; Out: A, X, Y = 8 bits wide
SendAll = $FF8083

.endscope


;; Sends the byte of the keyboard's modes, from the settings.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
SendModes = $FF80F9

;; Sends the three bytes of the configuration: the addresses of the mouse and the keyboard, the language and the layout,
;; and the repeat's delay and speed.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
SendConfiguration = $FF8110

;; Sends the two bytes for the keypad's mouse: the delay before it starts and the tracking, and the acceleration and the
;; highest speed. The acceleration's settings are in the other order than the microcontroller's.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
SendMouseSettings = $FF8144

;; Sends the two bytes of <ADB_COMMAND_LAST_SETTINGS>.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
SendLastSettings = $FF8163

;; Sends a byte that another one follows: it shows a fatal error from one call deeper than <SendByte> does. Falls into
;; it.
;; In: A = the byte, 8 bits, X, Y = 16 bits wide, DBR = $E1
SendMoreByte = $FF816F

;; Sends a byte to the microcontroller, once it has taken the last one, and waits for it to take this one. After
;; <SEND_TRIES> looks before or <ADB_LOOKS> after, it shows a fatal error.
;; In: A = the byte, 8 bits, X, Y = 16 bits wide, DBR = $E1
;; Entry:
;;   Send = goes on for <SendMoreByte>, with the carry set
SendByte = $FF8172

.scope SendByte

;; Goes on for <SendMoreByte>.
;; In: carry = set for a call one deeper
Send = $FF8173

.endscope


;; Waits for a byte from the microcontroller, or shows a fatal error.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
;; Out: A = the byte
ReadByte = $FF8196

;; Shows the fatal error <ADB_ERROR_NO_SYNC>. It takes off the stack what the routine that failed left there.
;;
;; The flags that <SendByte> pushed are on the stack, with the carry set for a call one deeper.
;; Entry:
;;   Show = shows it, with nothing to take off
AdbFailed = $FF81AB

.scope AdbFailed

;; Shows it.
Show = $FF81B1

.endscope


;; Prints the time on the screens that show it: <SecondVector> comes here for the clock's interrupt while the Control
;; Panel runs.
;; Out: carry = clear, as the interrupt is dealt with
ShowTimeEachSecond = $FF81C2

;; Saves sixteen of text page one's screen holes in page zero, slot 0's and slot 3's: $0478, $04F8 and the same in the
;; pages up to $07F8, and the four pairs that start at $047B.
;;
;; The branch before <RestoreScreenHoles> is never taken, and takes its clv as an operand.
SaveScreenHoles = $FF81F9

;; Puts back the saved screen holes: sixteen of text page one's, slot 0's and slot 3's. They are at $0478, $04F8 and the
;; same places in the pages up to $07F8, and in the four pairs that start at $047B. ROM 00 always comes in at `Copy`.
;; Entry:
;;   Copy = saves them with the overflow flag set, and puts them back with it clear
RestoreScreenHoles = $FF81FC

.scope RestoreScreenHoles

;; Saves them with the overflow flag set, and puts them back with it clear.
Copy = $FF81FD

.endscope


;; Waits for a key of the Control Panel's, and moves the inverse row for the up and down arrows, around the ends and
;; past the rows without a setting. In ROM 03 it does not stop at the row of a port's device either, and not at slots 3
;; to 6 on a machine where `CheckFixedSlots` says so.
;; Out: A = the key, or <KEY_NONE> for an arrow up or down; Panel::Row = the row
GetPanelKey = $FF8233

;; Waits for an arrow, Escape or Return, and rings the bell for the other keys.
;; Out: A = the key, carry = set for the left and right arrows, clear for the others
WaitForPanelKey = $FF82B1

;; Finds whether the slots' screen leaves out slots 3 to 6, and "Your Card" for slots 1 and 2: when the ADB
;; microcontroller of a machine with 1 MB has bit 7 of <MicrocontrollerFlags> set.
;; Out: carry = clear when it does, set when it does not, and for the other screens
CheckFixedSlots = $FF82D5

;; The low byte of where `SettingMessages` has the screen's settings. The RAM disk's screen, whose values are numbers,
;; has the next table's first byte in ROM 00 and ROM 01, and 0 in ROM 03.
ScreenMessages = $FF82ED

;; The low byte of where <SettingLimits>, or <ClockLimits>, has the screen's settings.
ScreenLimits = $FF82F7

;; The low byte of where <SettingDefaults> has the screen's settings.
ScreenDefaults = $FF8301

;; The low byte of where <Settings> has the screen's settings.
ScreenSettings = $FF830B

;; The rows without a setting to change, a bit each from row 0 in bit 0.
RowsWithoutSettings = $FF8315

;; The bits from <SCREEN_ROWS> on for each screen.
ScreenFlags = $FF832D

;; The message with the name of the first row, for each screen from <Screens::Display> to <Screens::RamDisk>, and the
;; mouse's in ROM 03.
FirstRowMessages = $FF8339

;; The message with the name of each setting's first value. The other values' follow it.
.scope SettingMessages

;; The ports' twelve settings: the device, the line length, four that are off or on, the baud rate, the data and stop
;; bits, the parity, and three handshakes that are off or on.
Port = $FF8343

;; The display's: the type, the columns, the three colors, a "No" for the standards, and the frequency.
Display = $FF834F

;; The options': the display language, the keyboard layout, the buffering, the repeat speed and delay, the double click,
;; the cursor's flash, the capitals, the fast keys, the dual speed keys, and the mouse's speed. ROM 03 has the double
;; click with the mouse, and no speed for that.
Options = $FF8356

;; The volume and the pitch.
Sound = $FF835F

;; The slots from slot 1 on, and the startup slot. ROM 03 has these in its messages $100 and up.
Slots = $FF8361

;; The formats of the date and of the time.
Formats = $FF8369

;; The system speed.
Speed = $FF836B

;; The mouse's: the tracking, the double click, and the keyboard mouse's delay, acceleration and speed.
Mouse = $FF836C

.endscope


;; The first value that is too high for each setting. <ReadSettings> has limits of its own for a few of them.
SettingLimits = $FF8371

;; The first value that is too high for each row of the clock's screen but the empty one: the month, the day in a month
;; of 31, the year, the date's format, the hour, the minute, the second, and the time's format.
ClockLimits = $FF83AF

;; The days of each month.
MonthLengths = $FF83B7

;; The days of February in a leap year, right after the others: month 12.
LeapFebruary = $FF83C3

;; Each setting's standard value.
SettingDefaults = $FF83C5

;; The address of each message, by number, for <PrintMessage>: <MessagePointer> starts as this table's address.
;;
;; Most messages are in `PanelMessages`. The credits, and what the screen shows as the machine starts, are in
;; Startup.asm.
MessageTable = $FF8430

;; The messages, as <PrintMessage> takes them.
;;
;; Plain ASCII ends with the character that has bit 7 set. The others start with a count or a 0, have bit 7 set but for
;; MouseText, and end with a 0. Most of those end with the 0 that the next one starts with.
.scope PanelMessages

;; What the Monitor prints before the time.
MonitorTime = $FF866A

;; For the S command, which ROM 00 and ROM 01 do not have themselves.
MonitorStep = $FF8670

;; For the T command, which ROM 00 and ROM 01 do not have themselves.
MonitorTrace = $FF8674

;; What the Monitor's registers show for the language card's bank.
MonitorBank = $FF8679

;; What comes before a number in decimal.
MonitorDecimal = $FF8684

;; What comes before a number in hexadecimal. Its end is <MonitorArrow>.
MonitorHex = $FF868E

;; What comes before a result in hexadecimal.
MonitorArrow = $FF8691

;; What comes before a Toolbox function's error.
ToolError = $FF8695

;; The Control Panel's title.
PanelTitle = $FF86A2

;; What comes before the keys at the bottom of the screen.
Select = $FF86B0

;; A disk error at the start.
IoError = $FF86B7

;; The disk has no startup program.
NotStartupDisk = $FF86C5

;; Nothing is connected to the disk port.
NoDevice = $FF86DC

;; No startup device was found.
CheckStartup = $FF86F4

;; What comes before a fatal error's code.
FatalError = $FF870D

;; The top of the frame around the time.
TimeTop = $FF8724

;; The bottom of the frame around the time.
TimeBottom = $FF8729

;; The arrows up and down.
UpDownArrows = $FF872E

;; The arrows left and right.
LeftRightArrows = $FF8733

;; Return opens a screen.
Open = $FF8739

;; Return saves the settings.
Save = $FF8743

;; Escape leaves the settings alone.
Cancel = $FF874D

;; The sides of the frame around the time.
TimeSides = $FF8759

;; The heading of the colors.
ScreenColors = $FF875E

;; Why the slots' screen cannot be left: the network has no port.
PortWarning1 = $FF876E

;; The rest of <PortWarning1>.
PortWarning2 = $FF8795

;; Why the slots' screen cannot be left: both ports have the network.
NetworkWarning = $FF87BC

;; The heading of the options for the ADB devices.
AdvancedFeatures = $FF87E3

;; The heading of the memory's sizes.
RamStatus = $FF87F7

;; What comes before the frequency.
Hertz = $FF8804

;; What comes before the memory that the RAM disk can have.
LargestSelectable = $FF880D

;; The menu that the machine shows when it starts with the Option key down.
StartupMenu = $FF8825

;; The slider's leftmost place.
Slider0 = $FF88D7

;; The slider's place 1, from 0 at the left.
Slider1 = $FF88DD

;; The slider's place 2, from 0 at the left.
Slider2 = $FF88E4

;; The slider's place 3, from 0 at the left.
Slider3 = $FF88EC

;; The slider's place 4, from 0 at the left.
Slider4 = $FF88F4

;; The slider's place 5, from 0 at the left.
Slider5 = $FF88FC

;; The slider's place 6, from 0 at the left.
Slider6 = $FF8904

;; The slider's place 7, from 0 at the left.
Slider7 = $FF890C

;; The slider's place 8, from 0 at the left.
Slider8 = $FF8914

;; The slider's place 9, from 0 at the left.
Slider9 = $FF891C

;; The slider's place 10, from 0 at the left.
Slider10 = $FF8924

;; The slider's place 11, from 0 at the left.
Slider11 = $FF892C

;; The slider's place 12, from 0 at the left.
Slider12 = $FF8934

;; The slider's place 13, from 0 at the left.
Slider13 = $FF893C

;; The slider's rightmost place.
Slider14 = $FF8943

;; "Display".
Display = $FF894A

;; "Sound".
Sound = $FF8951

;; "System Speed".
SystemSpeed = $FF8956

;; "Clock".
Clock = $FF8962

;; "Options", or "Keyboard" in ROM 03.
Options = $FF8967

;; "Slots".
Slots = $FF896F

;; "Printer Port".
PrinterPort = $FF8974

;; "Modem Port".
ModemPort = $FF8980

;; "RAM Disk".
RamDisk = $FF898A

;; "Quit".
Quit = $FF8992

;; "Mouse", the screen's name.
Mouse = $FF8996

;; "Device Connected", after the device.
DeviceConnected = $FF899B

;; "Line Length".
LineLength = $FF89AC

;; "Delete first LF after CR".
DeleteLineFeed = $FF89B7

;; "Add LF after CR".
AddLineFeed = $FF89CF

;; "Echo".
Echo = $FF89DE

;; "Buffering".
Buffering = $FF89E2

;; "Baud".
Baud = $FF89EB

;; "Data/Stop Bits".
DataStopBits = $FF89EF

;; "Parity".
Parity = $FF89FD

;; "DCD Handshake".
DcdHandshake = $FF8A03

;; "DSR/DTR Handshake".
DsrHandshake = $FF8A10

;; "XON/XOFF Handshake".
XonHandshake = $FF8A21

;; "Type".
Type = $FF8A33

;; "Columns".
Columns = $FF8A37

;; "Text".
TextRow = $FF8A3E

;; "Background".
Background = $FF8A42

;; "Border".
Border = $FF8A4C

;; "Standards".
Standards = $FF8A52

;; "Black".
Black = $FF8A5B

;; "Deep Red".
DeepRed = $FF8A60

;; "Dark Blue".
DarkBlue = $FF8A68

;; "Purple".
Purple = $FF8A71

;; "Dark Green".
DarkGreen = $FF8A77

;; "Dark Gray".
DarkGray = $FF8A81

;; "Medium Blue".
MediumBlue = $FF8A8A

;; "Light Blue".
LightBlue = $FF8A95

;; "Brown".
Brown = $FF8A9F

;; "Orange".
Orange = $FF8AA4

;; "Light Gray".
LightGray = $FF8AAA

;; "Pink".
Pink = $FF8AB4

;; "Light Green".
LightGreen = $FF8AB8

;; "Yellow".
Yellow = $FF8AC3

;; "Aquamarine".
Aquamarine = $FF8AC9

;; "White".
White = $FF8AD3

;; Slot 1's row.
Slot1 = $FF8AD8

;; The number alone, for the startup slot.
Digit1 = $FF8ADD

;; Slot 2's row.
Slot2 = $FF8ADF

;; The number alone, for the startup slot.
Digit2 = $FF8AE4

;; Slot 3's row.
Slot3 = $FF8AE6

;; The number alone, for the startup slot.
Digit3 = $FF8AEB

;; Slot 4's row.
Slot4 = $FF8AED

;; The number alone, for the startup slot.
Digit4 = $FF8AF2

;; Slot 5's row.
Slot5 = $FF8AF4

;; The number alone, for the startup slot.
Digit5 = $FF8AF9

;; Slot 6's row.
Slot6 = $FF8AFB

;; The number alone, for the startup slot.
Digit6 = $FF8B00

;; Slot 7's row.
Slot7 = $FF8B02

;; The number alone, for the startup slot.
Digit7 = $FF8B07

;; "Startup Slot", or "StartUp" in ROM 03.
StartupSlot = $FF8B09

;; "Display Language".
DisplayLanguage = $FF8B10

;; "Keyboard Layout".
KeyboardLayout = $FF8B20

;; "Keyboard Buffering".
KeyboardBuffering = $FF8B2F

;; "Repeat Speed".
RepeatSpeed = $FF8B41

;; "Repeat Delay".
RepeatDelay = $FF8B4D

;; "Cursor Flash".
CursorFlash = $FF8B59

;; "Shift Caps/Lowercase".
ShiftCaps = $FF8B65

;; "Fast Space/Delete Keys".
FastSpace = $FF8B79

;; "Dual Speed Keys".
DualSpeedKeys = $FF8B8F

;; "Month".
Month = $FF8B9E

;; "Day".
Day = $FF8BA3

;; "Year".
Year = $FF8BA6

;; "Format".
Format = $FF8BAA

;; "Hour".
Hour = $FF8BB0

;; "Minute".
Minute = $FF8BB4

;; "Second".
Second = $FF8BBA

;; "Select RAM  Disk  Size".
SelectRamDisk = $FF8BC0

;; The size of the RAM disk.
RamDiskSize = $FF8BD6

;; The memory in use.
RamInUse = $FF8BE7

;; The free memory. It goes on with <Blank>.
RamFree = $FF8BFB

;; Two blanks, for an empty row. They also end <RamFree>.
Blank = $FF8C0B

;; "Resize after Reset".
ResizeAfterReset = $FF8C0D

;; "Volume".
Volume = $FF8C1F

;; The sound's pitch.
Pitch = $FF8C25

;; "Mouse Tracking".
MouseTracking = $FF8C2B

;; "Double Click".
DoubleClick = $FF8C39

;; "Delay-to-Start".
DelayToStart = $FF8C47

;; "Acceleration".
Acceleration = $FF8C55

;; "Maximum Speed".
MaximumSpeed = $FF8C63

;; "-Keyboard Mouse-", the heading of the keypad's settings as a mouse.
KeyboardMouse = $FF8C71

;; "Printer-".
PrinterConnected = $FF8C81

;; "Modem-".
ModemConnected = $FF8C89

;; "AppleTalk-".
AppleTalkConnected = $FF8C8F

;; "Your Card-".
YourCardConnected = $FF8C99

;; "Unlimited".
Unlimited = $FF8CA3

;; "40".
N40 = $FF8CAC

;; "72".
N72 = $FF8CAE

;; "80".
N80 = $FF8CB0

;; "132".
N132 = $FF8CB2

;; "No".
No = $FF8CB5

;; "Yes".
Yes = $FF8CB7

;; "50".
N50 = $FF8CBA

;; "75".
N75 = $FF8CBC

;; "110".
N110 = $FF8CBE

;; "134.5".
N134 = $FF8CC1

;; "150".
N150 = $FF8CC6

;; "300".
N300 = $FF8CC9

;; "600".
N600 = $FF8CCC

;; "1200".
N1200 = $FF8CCF

;; "1800".
N1800 = $FF8CD3

;; "2400".
N2400 = $FF8CD7

;; "3600".
N3600 = $FF8CDB

;; "4800".
N4800 = $FF8CDF

;; "7200".
N7200 = $FF8CE3

;; "9600".
N9600 = $FF8CE7

;; "19200".
N19200 = $FF8CEB

;; "5/1".
Bits51 = $FF8CF0

;; "5/2".
Bits52 = $FF8CF3

;; "6/1".
Bits61 = $FF8CF6

;; "6/2".
Bits62 = $FF8CF9

;; "7/1".
Bits71 = $FF8CFC

;; "7/2".
Bits72 = $FF8CFF

;; "8/1".
Bits81 = $FF8D02

;; "8/2".
Bits82 = $FF8D05

;; "Odd".
Odd = $FF8D08

;; "Even".
Even = $FF8D0B

;; "None".
None = $FF8D0F

;; "Color".
Color = $FF8D13

;; "Monochrome".
Monochrome = $FF8D18

;; "60".
N60 = $FF8D22

;; "U.S.A.".
UnitedStates = $FF8D24

;; "U.K.".
UnitedKingdom = $FF8D2A

;; "French".
French = $FF8D2E

;; "Danish".
Danish = $FF8D34

;; "Spanish".
Spanish = $FF8D3A

;; "Italian".
Italian = $FF8D41

;; "German".
German = $FF8D48

;; "Swedish".
Swedish = $FF8D4E

;; "Dvorak".
Dvorak = $FF8D55

;; "French Canadian".
FrenchCanadian = $FF8D5B

;; "Flemish".
Flemish = $FF8D6A

;; "Hebrew".
Hebrew = $FF8D71

;; "Japanese".
Japanese = $FF8D77

;; "Arabic".
Arabic = $FF8D7F

;; "Greek".
Greek = $FF8D85

;; "Turkish".
Turkish = $FF8D8A

;; "Finnish".
Finnish = $FF8D91

;; "Portuguese".
Portuguese = $FF8D98

;; "Tamil".
Tamil = $FF8DA2

;; "Hindu".
Hindu = $FF8DA7

;; "T1".
T1 = $FF8DAC

;; "T2".
T2 = $FF8DAE

;; "T3".
T3 = $FF8DB0

;; "T4".
T4 = $FF8DB2

;; "T5".
T5 = $FF8DB4

;; "T6".
T6 = $FF8DB6

;; "L1".
L1 = $FF8DB8

;; "L2".
L2 = $FF8DBA

;; "L3".
L3 = $FF8DBC

;; "L4".
L4 = $FF8DBE

;; "L5".
L5 = $FF8DC0

;; "L6".
L6 = $FF8DC2

;; "Normal".
Normal = $FF8DC4

;; "Fast".
Fast = $FF8DCA

;; "Your Card".
YourCard = $FF8DCE

;; "Printer".
Printer = $FF8DD7

;; "Modem".
Modem = $FF8DDE

;; "Built-in Text Display".
BuiltInText = $FF8DE3

;; "Mouse Port".
MousePort = $FF8DF8

;; "Smart Port".
SmartPort = $FF8E02

;; "Disk Port".
DiskPort = $FF8E0C

;; "Built-in AppleTalk", or "AppleTalk" in ROM 03.
AppleTalk = $FF8E15

;; "Scan".
Scan = $FF8E1E

;; "ROM Disk".
RomDisk = $FF8E22

;; "MM/DD/YY".
MonthFirst = $FF8E2A

;; "DD/MM/YY".
DayFirst = $FF8E32

;; "YY/MM/DD".
YearFirst = $FF8E3A

;; "AM-PM".
AmPm = $FF8E42

;; "24 Hour".
Hours24 = $FF8E47

;; "Turn", before <AlternateMode>.
Turn = $FF8E4E

;; "Alternate Display Mode".
AlternateMode = $FF8E55

;; "On".
On = $FF8E6C

;; "Off".
Off = $FF8E6F

;; Return turns the mode on or off.
Accept = $FF8E73

;; "Welcome...Control-Y Return exits".
Welcome = $FF8E7E

.endscope


;; The Alternate Display Mode desk accessory: Return turns the copying of text page two to the slow memory on or
;; off and leaves, and Escape leaves.
AlternateDisplayMode = $FF8E9E

;; Turns the copying of text page two on or off: the shadow register's bit for it, on a machine with 1 MB, or else the
;; heartbeat task.
ToggleAlternateMode = $FF8F02

;; Adds the heartbeat task that copies text page two, or removes it when it is there, as ROM 00's and ROM 01's
;; <Apple2gsMonitor:ToggleTextPage2Copy> does. The interrupts stay on when it is removed.
;;
;; It runs in emulation mode or native mode, and leaves 8-bit registers.
ToggleTextPage2Task = $FF8F16

;; Asks how to go on when the machine starts with the Option key down: with the Control Panel, with every setting's
;; standard value at 60 or 50 Hz, or as it is. <Apple2gsMonitor:Startup::PrepareMachine>
;; calls it.
OpenStartupMenu = $FF8F3B

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

;; The Control Panel, a classic desk accessory: the vector at $E10090 comes here. The Desk Manager keeps page zero and
;; the screen for it.
;;
;; Its menu has the name of each of `Screens`. Return in a screen writes the settings to the battery-powered memory, and
;; Escape reads them back from there. Both apply the settings but the slots'.
;; Also: TOCTRLPANEL (IIGSFR87)
ControlPanel = $FF8FAC

;; Shows the menu, with the last screen's name inverse, and takes its keys.
ShowMenu = $FF9062

;; Pulls what <InternalCxRomState> was, shows the slots' ROMs again when they showed, and returns far.
;; In: S = the stack, with <InternalCxRomState> as it was on top
RestoreSlotRomsAndReturn = $FF90E5

;; Shows the screen in <Panel::Screen>, and changes its settings by the keys.
;; Entry:
;;   NextKey = prints the rows with <Panel::Row> inverse, and takes a key
ShowScreen = $FF90EC

.scope ShowScreen

;; Prints the rows with <Panel::Row> inverse, and takes a key.
NextKey = $FF9180

.endscope


;; Changes the value of a row, and prints the row and the slots' warning.
;; In: S = the stack, with the key on top
ChangePlainSetting = $FF924E

;; Stores a row's next value or the one before, around the ends, and prints the row.
;; In: X = the key, A = the value, Y = the setting's number in <Panel::RowSettings>, Panel::ValueLimit = its limit
StepValue = $FF925B

;; Changes a value on the screens that have <SCREEN_OWN_KEYS>: the display's, the sound's, the clock's and the RAM
;; disk's.
;; In: S = the stack, with the key on top
ChangeOwnSetting = $FF92A9

;; Changes a value of the display's screen: <ROW_STANDARDS> gives the three colors their standard values, and the text
;; and the background never have the same color.
;; In: S = the stack, with the key on top
ChangeDisplay = $FF92C6

;; Changes the volume or the pitch, and rings the bell.
;; In: S = the stack, with the key on top, A = the value, Y = the setting, Panel::ValueLimit = its limit
ChangeSound = $FF9312

;; Changes one of the RAM disk's two settings. In ROM 00 and ROM 01 they are its smallest and its largest size, and the
;; other one changes too when the smallest would be above the largest. In ROM 03 they are its size and whether the next
;; reset makes it again.
;; In: S = the stack, with the key on top, A = the value, Y = the setting, 0 or 1, Panel::ValueLimit = its limit, or 0
;;     for 256
ChangeRamDisk = $FF9335

;; Changes a part of the date or the time, or one of their formats. The rows' time stands still, while the framed one
;; goes on.
;; In: S = the stack, with the key on top, Y = the part, of <Panel::Time>, Panel::ValueLimit = its limit
ChangeTime = $FF9361

;; Keeps the day within the month, for a change of the month, the day or the year. For the day, the month's days are the
;; limit too.
;; In: Y = the part of <Panel::Time> that changes
;; Out: Panel::ValueLimit = the month's days, when Y is the day
;; Keeps: Y
LimitDay = $FF9397

;; Moves the cursor to the start of a line of a screen of 40 columns, or of 40 in the middle of 80. In ROM 00 it goes to
;; column X, as from `Column`.
;; In: Y = the line
;; Keeps: A
;; Entry:
;;   Column = moves it to column X of the 40
MoveToLine = $FF93BB

.scope MoveToLine

;; Moves it to column X of the 40.
Column = $FF93BD

.endscope


;; Prints the top of the frame around the time.
;; In: Y = the line
PrintTimeTop = $FF93CD

;; Prints a message at <TIME_COLUMN>.
;; In: A = the message, Y = the line
PrintInTimeFrame = $FF93CF

;; Prints a message at a column and a line.
;; In: A = the message, X = the column, Y = the line
;; Entry:
;;   AtCursor = prints it at the cursor
PrintMessageAt = $FF93D1

.scope PrintMessageAt

;; Prints it at the cursor.
AtCursor = $FF93D4

.endscope


;; Prints "Control Panel" on line 1.
PrintTitle = $FF93D7

;; Prints the name of a setting's value.
;; In: Y = the setting, of <Panel::RowSettings>
PrintValueName = $FF93DF

;; Prints the frame's sides, from line 1 to the one after <LAST_FRAME_LINE>, which names the keys.
PrintSides = $FF93E6

;; Prints the frame's sides, the keys that the screen takes and the bottom line, and the time where the screen shows it.
PrintScreenFrame = $FF9406

;; Prints the frame's bottom, a line along the top of the screen's last line.
PrintBottomLine = $FF9446

;; Prints a line along the top of a line.
;; In: Y = the line
PrintOverlines = $FF9448

;; Prints the frame around the time, with the time in it.
PrintTimeFrame = $FF9452

;; Prints the time and the date in their frame, by the settings' formats, and the frame's bottom.
PrintTimeAndFrame = $FF9465

;; Fills the line from the cursor up to the column before the frame's right side.
;; Entry:
;;   BarAndDoubleLine = prints a line down the right side of a column, then fills with lines at the top and the bottom
;;   Overline = fills with lines along the top
;;   BarAndBlanks = prints a line down the right side of a column, then fills with inverse blanks
;;   Blanks = fills with blanks
;;   First = prints the character in A, then fills with it
.scope FillLine

;; Prints a line down the right side of a column, then fills with lines at the top and the bottom.
BarAndDoubleLine = $FF94B7

;; Fills with lines along the top.
Overline = $FF94BB

;; Prints a line down the right side of a column, then fills with inverse blanks.
BarAndBlanks = $FF94BF

;; Fills with blanks.
Blanks = $FF94C3

;; Prints the character in A, then fills with it.
First = $FF94C7

;; Prints the line down the right side, then fills with A.
Bar = $FF94CA

;; Prints A, then fills with the character on the stack.
Print = $FF94CD

;; Fills with A, from the cursor's column on: the 80-column firmware's, less the columns to the left of the 40.
Fill = $FF94D1

;; Counts in X.
SetColumn = $FF94DF

;; Prints a character.
NextColumn = $FF94E1

.endscope


;; Prints the kilobytes of a row of the RAM disk's screen, unless it has none.
;; In: X = the row
;; Uses: A, X, Y
PrintRowKilobytes = $FF94EF

;; Prints a number in decimal.
;;
;; It divides the number by 10 for each of five digits, and pushes the digits.
;; In: X = the high byte, A = the low byte, carry = clear for blanks in place of the zeros before the number, set to
;;     leave them out
PrintDecimalWord = $FF954D

;; Finds whether the slots' screen may not be left, and prints a warning for that, or clears its lines. The AppleTalk
;; network, slot 7's, needs one of the ports: in ROM 00 and ROM 01 slots 1, 2 and 7 may not all have their built-in
;; firmware. In ROM 03 slot 7 or the startup slot may not have AppleTalk without slot 1 or 2, nor may both of those.
;; There this also clears the flag of a port on the port's own screen.
;; Out: carry = set when it may not be left
CheckPorts = $FF9593

;; Clears the rows below the ones that a port with AppleTalk has, and prints the frame again. It leaves a value in A
;; that is not one of `Screens`.
ClearRows = $FF9620

;; Prints MouseText's line across the middle.
PrintMidline = $FF9629

;; Prints the frame of a screen without the panel's keys: its top line, its sides and its bottom line.
PrintFrame = $FF962E

;; Finishes the title's line after the title, and prints a line under it.
PrintTitleLine = $FF9640

;; Prints the rows of a screen that has its own way to print them.
;; Entry:
;;   Display = the display's rows
;;   Clock = the clock's rows
;;   RamDisk = the RAM disk's rows
.scope PrintOwnRows

;; The display's rows.
Display = $FF964F

;; The clock's rows.
Clock = $FF9652

;; The RAM disk's rows.
RamDisk = $FF9655

.endscope


;; Prints the screen's rows, and their values.
PrintRows = $FF9658

;; Prints a row's name, inverse for <Panel::InverseRow>, and a colon and a blank when it has a setting. For such a row
;; it also makes the row <Panel::Row> and sets the pointers by <SetRowPointers>.
;; In: X = the row, A = the message
;; Keeps: A, X
PrintRow = $FF9680

;; Prints the name of a row's value, clears the rest of the line, and marks a standard value.
;;
;; The settings for the display's language and the keyboard's layout count in the lists that the ADB microcontroller
;; gave, <SettingLanguages> and <SettingLayouts>, which have the values' numbers.
;; In: Panel::Row = the row
;; Keeps: A, X
;; Entry:
;;   PrintLowMessage = prints message A, which is the row's value. X and A are on the stack
;;   Finish = clears the rest of the line, and marks a standard value. X and A are on the stack
PrintValue = $FF96B5

.scope PrintValue

;; Prints message A.
PrintLowMessage = $FF96EB

;; Clears the rest of the line, and marks a standard value.
;; In: Y = the setting, of <Panel::RowSettings>, X and A on the stack
Finish = $FF96F2

.endscope


;; Prints a check mark on the cursor's line when a setting has its standard value, or a blank.
;; In: Y = the setting, of <Panel::RowSettings>, CV = the line
;; Entry:
;;   Print = prints the check mark for the zero flag
MarkStandard = $FF96FB

.scope MarkStandard

;; Prints the check mark for the zero flag.
;; In: zero = set for the check mark, clear for a blank
Print = $FF96FF

.endscope


;; Prints the display's rows, with "Yes" in the standards' when all three colors are the standard ones, and makes the
;; display as they say.
PrintDisplayRows = $FF9718

;; Prints X + 1 of the character $41, MouseText's open apple, then goes on with <MarkStandard::Print>, or returns when
;; bit 7 of <Panel::Screen> is set, which no screen has. Nothing calls it.
PrintApples = $FF9790

;; Prints the RAM disk's rows.
PrintRamDiskRows = $FF97A3

;; Prints the clock's rows, from <Panel::Time>.
PrintClockRows = $FF97FB

;; Clears the screen from a line down.
;; In: Y = the line
ClearFromLine = $FF9895

;; Sets <Panel::Flags>, <Panel::RowCount>, <Panel::RowNumbers> and <Panel::RowSettings> for the screen.
SetScreenRows = $FF98A8

;; Sets an entry of <Panel::RowNumbers>.
;; In: X = the row, A = its bit of <RowsWithoutSettings> in bit 0
;; Out: X = the next row, A = its bit in bit 0
SetRowNumber = $FF993F

;; Sets the four pointers from <Panel::ValueMessages> on for the screen.
;; Out: X = twice the screen
SetRowPointers = $FF994B

;; Gets the message with the name of the screen's first row.
;; Out: A, Panel::FirstRowMessage = the message, X = the screen
GetFirstRowMessage = $FF9981

;; Gets the value of a row's setting, and its limit.
;; In: Panel::Row = the row
;; Out: A = the value, Y = the setting, of <Panel::RowSettings>, X = the row, Panel::ValueLimit = its limit
;; Entry:
;;   Row = makes X the row first
GetRowValue = $FF998A

.scope GetRowValue

;; Makes X the row.
Row = $FF998C

.endscope


;; Stores a color, and finds whether the text and the background have the same one now.
;; In: A = the color, Y = the setting, of <Panel::RowSettings>, Panel::Row = the row
;; Out: carry = set when they have, clear for other colors or the border's
;; Keeps: A, Y
StoreColor = $FF99F4

;; Prints normal characters from here on, and capitals without bit 7 as MouseText.
;; Keeps: A, X, Y
;; Entry:
;;   Print = prints A, and pulls Y, X and A
;;   PullRegisters = pulls Y, X and A
SetNormalText = $FF9A11

.scope SetNormalText

;; Prints A, and pulls Y, X and A.
Print = $FF9A19

;; Pulls Y, X and A.
PullRegisters = $FF9A1C

.endscope


;; Prints inverse characters from here on, without MouseText.
;; Keeps: A, X, Y
SetInverse = $FF9A20

;; Finds whether the screen is the printer port's and it has AppleTalk.
;; Out: zero = set when it does
IsPrinterNetwork = $FF9A2B

;; Finds whether the screen is the modem port's and it has AppleTalk.
;; Out: zero = set when it does
IsModemNetwork = $FF9A37

;; Finds whether the row is the first of a port's screen, which shows the port's device.
;; Out: zero = set when it is
IsDeviceRow = $FF9A44

;; Rings the bell (function $9E): the program's own through <BellVector>, or the firmware's when it sets the carry.
;; Out: Y = 0
RingBell = $FF9A51

;; Rings the firmware's own bell (function $A0): a tone at the Control Panel's pitch that fades from its volume, at the
;; slow speed.
;; Out: Y = 0
;; Keeps: X
BellTone = $FF9A58

;; Waits as long as the border has a color, for <BellTone>.
FlashDelay = $FF9B23

;; Waits for the start of a vertical blanking, for <BellTone>.
;; Out: X, Y = 8 bits wide, with their low bytes as they were
WaitFrame = $FF9B28

;; Gives the Monitor's saved registers their standard values (function $96), for the Control-R command and
;; <Apple2gsMonitor:CommandLine>.
ResetRegisters = $FF9B37

;; Resets the firmware's memory: the firmware's own cursor, its flags, and the heartbeat task that copies text page two;
;; then the Monitor's registers (<StandardRegisters>).
ResetMemory = $FF9B3B

;; Sets the Monitor's saved registers: S, D and the banks as they are, the memory the machine shows, A, X, Y and P 0,
;; emulation mode with 8-bit registers, the language card's bank 2, and no bits taken from typed text.
StandardRegisters = $FF9BA2

;; Runs the Monitor's Control-N command (function $91): the saved m, x and e 0, native mode with 16-bit registers.
SetNativeMode = $FF9BF4

;; Reads a paddle's timer (function $95), at the slow speed that its loop counts by.
;; In: X = the paddle, 0-3
;; Out: Y = the position, 0-255
;; Keeps: X
ReadPaddle = $FF9C00

;; Where a routine in bank $00 that <CallBank0> ran comes back to, by <Apple2gsMonitor:NativeReturn>: 8-bit registers,
;; the fast speed and the built-in ROM again.
;; In: A = what the routine returned
;; Keeps: A, X, Y, carry
ReturnFromBank0 = $FF9C21

;; Sets the vectors in bank $E1 and page three of bank $00, then the slots (<SelectSlots>).
;;
;; <VectorTable2> goes to $E10080, and <VectorTable1> to $E10010. The rest of the vectors from $E10020 to $E1007F begin
;; as jumps to <DefaultVector>, but for <MicroVector> and, after ROM 00, <RomToolsVector>. In page three, `&` goes to
;; BASIC's warm start, and $03D0, Control-Y and the interrupt vector to the Monitor.
InitVectors = $FF9C2E

;; Starts the hardware and the Toolbox (function $9D), for <Apple2gsMonitor:Startup::PrepareMachine>.
;;
;; It fills $0800-$0FFF of bank $E0, where text page two is, sets the mode of the mouse in each slot that has one, or in
;; ROM 00 in every slot, to 0, which is off, and starts the Toolbox: when that reports an error, it clears
;; <ToolsLoadedFlag> and starts it again.
PowerUp = $FF9CBF

.scope PowerUp

;; Looks for a mouse card in a slot.
NextSlot = $FF9CDC

.endscope


;; Installs the Monitor's desk accessories again when they were, for code that starts the Desk Manager again. ROM 03
;; also does so when `SettingAccessories` is not 0.
ReinstallAccessories = $FF9D36

;; Turns a digit into a hexadecimal character.
;; In: A = the digit in bits 0-3
;; Out: A = its character
;; Keeps: X, Y
HexDigitCharacter = $FF9D55

;; Runs the Monitor's T command (function $86): goes through <TraceVector>, and unless a routine there takes it, prints
;; "Trace" and runs the program an instruction after the other.
Trace = $FF9D60

;; Runs the Monitor's S command (function $87): goes through <StepVector>, and unless a routine there takes it, prints
;; "Step" and does one instruction for each key. Falls into <StepProgram>.
Step = $FF9D6F

;; Runs the program from the address before the command, or from PC, an instruction at a time.
;;
;; A stack pointer in the $80 bytes at the top of page one goes down to $017F, away from the firmware's own stack
;; there. One below $0110 rings the bell instead.
;; In: carry = set for <Trace>
;; Entry:
;;   NextInstruction = shows the next instruction and takes the keys
StepProgram = $FF9D7C

.scope StepProgram

;; Shows the next instruction and takes the keys. <EndInstruction> comes back here.
;; In: DBR = $00
NextInstruction = $FF9DBC

.endscope


;; Turns the registers off or on.
StepRegistersKey = $FF9E10

;; Runs the rest of the program at once.
StepRunKey = $FF9E1C

;; Goes on up to a return. <Trace> must be on for it: with <Step>, it only stays for when Return starts <Trace>.
StepReturnKey = $FF9E23

;; Has the next call done in one go.
StepWholeCallKey = $FF9E29

;; Shows the text screen.
StepTextKey = $FF9E35

;; Shows graphics at their normal width: turns the Super Hi-Res screen and the text off, and the annunciator on.
StepNormalWidthKey = $FF9E39

;; Shows graphics with four lines of text.
StepMixedKey = $FF9E46

;; Shows hi-res graphics.
StepHiResKey = $FF9E4A

;; Shows lo-res graphics.
StepLowResKey = $FF9E4E

;; Shows the Super Hi-Res screen. Falls into <StepScreenKey>.
StepSuperHiResKey = $FF9E52

;; Keeps the screen for the program and shows it.
;; In: A = the screen, as <ProgramScreen> has it
StepScreenKey = $FF9E54

;; Finds the key among the letters, or rings the bell.
;; In: A = the key, with bit 7 set
StepLetterKey = $FF9E65

;; Rings the bell for another key.
;; Entry:
;;   Next = looks at the keyboard again
StepBadKey = $FF9E8F

.scope StepBadKey

;; Looks at the keyboard again.
Next = $FF9E92

.endscope


;; Does what a key asks for.
;; In: A = the key, with bit 7 set
;; Entry:
;;   Quit = ends it, for a stack without room
TakeStepKey = $FF9E95

.scope TakeStepKey

;; Ends it.
Quit = $FF9EB4

.endscope


;; Does a call in one go: what it calls runs at full speed and comes back here.
;;
;; A jsr or a GS/OS call in RAM runs where it is, with an rtl in place of the instruction after it. Behind a ProDOS 8 or
;; GS/OS call that is after the call's inline values. Any other jsl does not run itself: what it calls gets a return
;; address of this routine. For a jsr in the ROM, an rtl that the bank already has takes the place of the
;; instruction after it; the call goes the way of any other when there is none.
;;
;; The flags of <StepProgram> are on the stack.
;; Entry:
;;   FromInstruction = goes on for <DoInstruction>: on the stack, a carry that is set to go into the call instead
RunWholeCall = $FF9EE7

.scope RunWholeCall

;; Goes on for <DoInstruction>. ProDOS 8's entry is always done in one go.
FromInstruction = $FF9F00

;; The call is back, with nothing to put back.
Returned = $FFA01D

.endscope


;; Does the instruction at PC, on its copy or by hand.
;; Entry:
;;   Jump = does a jump: X = its opcode
;;   PushReturn = pushes the return address of a call, and does its jump. A jsl's bank is on the program's stack
DoInstruction = $FFA025

.scope DoInstruction

;; Does a jump. X is the opcode.
Jump = $FFA0F5

;; Pushes the address of the call's last byte, then does the jump.
PushReturn = $FFA181

.endscope


;; Ends an instruction: takes back the firmware's stack, shows the registers and goes to the next one.
;;
;; <StepStack> is the firmware's stack pointer, with <StepProgram::NextInstruction> to return to.
;; Entry:
;;   CopyDone = where a copy in <StepCode> goes at its end, with the program's registers
;;   KeepStack = keeps the program's stack pointer, for an instruction that used the program's stack
;;   AtAddress = ends one that set PC itself
;;   StackFull = rings the bell and ends the command: the program's stack pointer is too low
EndInstruction = $FFA200

.scope EndInstruction

;; The copy comes here.
CopyDone = $FFA200

;; Keeps the program's stack pointer.
KeepStack = $FFA203

;; Takes back the firmware's stack. The program's must still have room.
AtAddress = $FFA20F

;; Rings the bell and ends the command.
StackFull = $FFA22C

.endscope


;; What comes after the copy of an instruction: nops for the bytes that it does not have, then the end's jump at the
;; fifth byte.
StepTail = $FFA243

;; Goes where a branch goes: adds what is after its opcode to PC.
StepBranchTaken = $FFA253

;; Takes a byte from the program's stack.
;;
;; Its pointer goes up by 1 in its low byte alone. When that comes to 0, the high byte stays as it is in native mode,
;; and in emulation mode the low one goes up once more.
;; Out: A = the byte
;; Keeps: X, Y
PullByte = $FFA28D

;; Puts a byte on the program's stack. In emulation mode the pointer stays in page one.
;; In: A = the byte
;; Keeps: X, Y
PushByte = $FFA2AE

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
PrintDecimal = $FFA3BB

;; Shows where a BRK stopped a program and its registers (function $93), for <Apple2gsMonitor:ShowBreak>.
;;
;; It takes the screen back from Pascal, copies what the interrupt handler saved into the Monitor's registers, prints
;; the instruction, and goes on in <ShowRegisters>.
ShowBreak = $FFA409

;; Shows the saved registers (function $A5, or $92 in ROM 00), for <Apple2gsMonitor:ShowRegisters>: each one's name, "="
;; and value, on a new line.
ShowRegisters = $FFA4ED

;; Stops the machine with a message and a code, for <SystemDeathVector>: the message, then the code in hexadecimal and
;; a bell, until the machine is reset.
;;
;; Its caller pushes the code, a word, and the message's address, a long, and calls it with jsl in native mode with
;; 16-bit registers. The message starts with its length.
;; In: carry = set for the firmware's message, "Fatal system error-> ", in place of the caller's
ShowFatalError = $FFA533

;; Shows "Check startup device!" (function $98), for <Apple2gsMonitor:Startup::PowerUp>, rings the bell, and slides an
;; apple back and forth until the machine is reset.
;; Entry:
;;   WithFlags = goes on for <ShowFatalError>, with the carry set for its own message
;;   PrintCode = prints the error's code, for <ShowFatalError>
NoStartupDevice = $FFA583

.scope NoStartupDevice

;; Goes on for <ShowFatalError>, with the carry set for its own message.
;; In: carry = clear for "Check startup device!", set for the fatal error's message and code
WithFlags = $FFA584

;; Prints the error's code, for <ShowFatalError>, which pushed it.
PrintCode = $FFA5A2

.endscope


;; Waits for the end of the vertical blanking, this one or the next, and shows the credits when Control-N is down with
;; both Apple keys.
;;
;; The Apple IIgs's <DrawingState> is the other way round from the IIe's: bit 7 is set during the blanking.
;; Keeps: Y
WaitForFrame = $FFA5DA

;; Shows the names of the people who made the machine for some time, at the slow speed, then clears the window.
;; Keeps: Y
ShowCredits = $FFA5FC

;; Adds the two numbers and prints the sum, for <Calculate>.
;; Entry:
;;   Subtract = subtracts the second number from the first instead, when the carry is set
AddNumbers = $FFA640

.scope AddNumbers

;; Subtracts the second number from the first instead, when the carry is set.
;; In: carry = set to subtract
Subtract = $FFA641

.endscope


;; Prints "-> $".
PrintArrow = $FFA674

;; Runs the Monitor's arithmetic commands (function $A1): prints the sum, the difference, the product, or the quotient
;; and the remainder of the two numbers.
;; In: A = the command's character
Calculate = $FFA679

;; Pushes zeros for a Toolbox function's result, under the return address it leaves.
;; It leaves 16-bit registers.
;; Keeps: Y, carry, overflow
;; Entry:
;;   Words = pushes X words of zeros
PushZeros = $FFA6E4

.scope PushZeros

;; Pushes X words of zeros, and leaves 16-bit registers.
;; In: X = the words
;; Keeps: Y, carry, overflow
Words = $FFA6E6

.endscope


;; Starts the tools of a ROM in bank $F8 that begins with <RomToolsName>.
;; Out: A = the word at $F80008 when there is such a ROM, carry = set when there is none, else as its routine leaves it
FindRomTools = $FFA6F1

;; What a ROM with tools starts with.
RomToolsName = $FFA70D

;; Runs the Monitor's R command (function $88): goes on with the program that a BRK stopped, at the address before the
;; command or at PC, with the saved registers. In ROM 00 and ROM 01 S is not one of them: the program keeps the stack it
;; had. In ROM 03 the widths of the registers are those of P: what `m` and `x` were set to does not count.
Resume = $FFA715

;; Runs the Monitor's X command (function $8F): calls a program that returns with rtl. It rings the bell instead for a
;; program out of bank $00 when the saved mode is emulation.
Execute = $FFA71F

;; Runs the Monitor's G command (function $8E): calls a program that returns with rts, in bank $00. It rings the bell
;; instead for any other bank.
;;
;; The program starts with the saved registers and machine state. When its saved stack pointer is in page zero or one,
;; in main memory, and not below this routine's, it gets this routine's in its place.
;; Entry:
;;   SaveState = goes on for <Execute>, with the carry clear
;;   StartProgram = starts the program for <Resume>
Go = $FFA72F

.scope Go

;; Goes on for <Execute>, with the carry clear.
;; In: carry = set for a program that returns with rts, clear for rtl
SaveState = $FFA739

;; Starts the program for <Resume>.
;; In: A = the program's stack pointer, 16 bits, overflow = set for auxiliary page zero
StartProgram = $FFA781

.endscope


;; Where a program that <Go> or <Execute> called returns: native mode, page zero in main memory, and the speed, shadow
;; register, stack and state of before.
ProgramReturn = $FFA7B6

;; Gets ready to run a program: takes the address before the command as its PC, if there is one, for <Resume> and <Go>.
;; Out: A = the saved stack pointer, overflow = set when the program has page zero in auxiliary memory, 16-bit
;;   registers, the data bank $E1
;; Keeps: carry
;; Entry:
;;   Done = only returns
PrepareRun = $FFA7DA

.scope PrepareRun

;; Only returns.
Done = $FFA7F3

.endscope


;; Runs the Monitor's Control-T command (function $AA): shows the text screen, or the program's when that is not on.
ToggleScreen = $FFA7F4

;; Shows text page one, all of the screen, for the Monitor's text command (function $A9).
ShowTextScreen = $FFA800

;; Shows the screen that <ProgramScreen> has. It leaves 8-bit registers.
;; Entry:
;;   Done = only returns
ShowProgramScreen = $FFA811

.scope ShowProgramScreen

;; Only returns.
Done = $FFA851

.endscope


;; Runs the Monitor's U command (function $90): calls a Toolbox function with the bytes typed, and prints the error and
;; the bytes the function leaves.
;;
;; The Monitor's number reader has put the bytes in <InputBuffer> from its second byte on: how many bytes to push, how
;; many the function leaves, the bytes to push, and the function's and its tool set's numbers.
CallTool = $FFA852

;; Shows the time, and sets the clock when "=" and a time follow: month, day, year, hour, minute and second. A time
;; with fewer numbers rings the bell.
SetTime = $FFA8AA

;; Prints the date and time on a line of its own, as the Control Panel's settings have them.
PrintTime = $FFA91D

;; Makes the number typed, whose digits <ReadNumber> took for hexadecimal, the two-digit decimal number it is.
;; In: Address2 = the number
;; Out: A = Address2 = the number, zero = set when no digit was typed
ToDecimal = $FFA94C

;; Adds X tens to the number at <Address2>, for <ToDecimal>.
;; In: X = the tens
AddTens = $FFA964

;; Calls <Monitor:CursorUp>.
CallCursorUp = $FFA975

;; Prints the address at <Address1> on a new line, with its bank and a colon.
;; Entry:
;;   YX = prints Y and X as an address, and a colon
PrintAddress1 = $FFA97A

.scope PrintAddress1

;; Prints Y and X as an address, and a colon.
;; In: Y = the high byte, X = the low byte
YX = $FFA981

.endscope


;; Prints <TypedBank> on a new line, and a slash.
PrintBank = $FFA986

;; Calls <Apple2gsMonitor:GetLineAfterReturn>, which reads a line after a prompt.
CallGetLine = $FFA994

;; Calls <Monitor:PrintHexDigit>.
;; In: A = the digit in bits 0-3
CallHexDigit = $FFA999

;; Prints Y and X as four hexadecimal digits.
;; In: Y = the high byte, X = the low byte
;; Entry:
;;   AX = prints A and X
PrintHexYX = $FFA99E

.scope PrintHexYX

;; Prints A and X.
;; In: A = the high byte, X = the low byte
AX = $FFA99F

.endscope


;; Calls <Apple2gsMonitor:PrintHexByte>.
;; In: A = the byte
;; Keeps: X
CallHexByte = $FFA9A3

;; Calls a routine in bank $00, in emulation mode: its rts goes to <Apple2gsMonitor:NativeReturn>, and from there to
;; <ReturnFromBank0>, which returns to this one's caller.
;;
;; It runs with the slots' ROMs and the speed of the program. The address of the routine, minus 1, is on the stack. The
;; routine gets A, X and Y, and what it leaves in them and the carry comes back.
;; Entry:
;;   Pushed = calls it with nothing to return to
CallBank0 = $FFA9A6

.scope CallBank0

;; Where <Bank0Jump> goes.
Call = $FFA9AA

;; Calls it with nothing to return to.
Pushed = $FFA9BB

.endscope


;; Prints three blanks.
;; Out: X = 0
;; Entry:
;;   XBlanks = prints X blanks
PrintTabBlanks = $FFA9C8

.scope PrintTabBlanks

;; Prints X blanks.
;; In: X = the count
;; Out: X = 0
XBlanks = $FFA9CA

.endscope


;; Prints a carriage return through the output hook.
CallReturn = $FFA9CF

;; Calls <Apple2gsMonitor:CharacterOut>, which prints a character through the output hook.
;; In: A = the character
CallCharacterOut = $FFA9D1

;; Calls <Monitor:ScreenOut>, which prints a character on the screen.
;; In: A = the character
CallScreenOut = $FFA9D6

;; Goes back to the Monitor's command line, which keeps the saved registers, once the stack is as it was when it
;; called the firmware.
GoToCommandLine = $FFA9DB

;; Moves the cursor.
;; In: X = the column, Y = the line
MoveCursor = $FFA9E0

;; Calls <Monitor:VerticalTab>, which moves the cursor to its line.
CallVerticalTab = $FFA9E4

;; Calls the 80-column firmware's <Apple2gsFirmware:BasicInitialize>, or a card in slot 3 that takes its place.
;; In: A = the first character to print
CallSlot3 = $FFA9E9

;; Calls <Monitor:Home>, which clears the window.
CallHome = $FFA9EE

;; Calls <Apple2gsMonitor:ResetScreenAndHooks>.
CallResetScreen = $FFA9F3

;; Turns the 80-column firmware on (function $A2), for the character that <TURN_ON_80> waited for.
TurnOn80 = $FFA9F8

;; Starts <ExamineMemory> (function $80) for a range that may end in another bank than it starts in. One that ends in a
;; lower bank shows one byte.
StartExamine = $FFAA04

;; Shows memory from A1 to A2 (function $80), for the Monitor's commands: a line at a time, with the address, the bytes,
;; a "-" and their characters, or a period for the ones that do not print. Control-X stops it.
;;
;; A line ends where the address's bits in the mask of <Apple2gsMonitor:Commands::GetLineMask> are all 0: at 8 bytes in
;; 40 columns and 16 in 80.
ExamineMemory = $FFAA14

.scope ExamineMemory

;; Starts a range that ends in a higher bank: the first part goes to the end of the first one.
FirstBank = $FFAA36

.endscope


;; Sets <Address3> to PC and Y more.
;; In: Y = what to add
;; Out: X = <Address3>, for <ReadMemory>
;; Keeps: Y
;; Entry:
;;   Done = only returns
AddToAddress3 = $FFAAE3

.scope AddToAddress3

;; Only returns.
Done = $FFAAEF

.endscope


;; Gets the length of a 6502 instruction (function $9F).
;; In: A = the opcode
;; Out: A = the operand's bytes, 0 to 2, OperandLength = the same
GetLength6502 = $FFAAF0

;; The bytes of each 6502 instruction's operand, two bits for each opcode, with the lowest opcode of a byte in bits 0-1.
;; An opcode the 6502 does not have is 0, but for $34 and $57, which are 1, and $3C, which is 2. ROM 03 has 0
;; for those too.
OperandLengths6502 = $FFAB08

;; Waits for another key when Control-S has been pressed.
;; Keeps: A, X, Y
PauseList = $FFAB48

;; Runs the L command (function $8A): prints m, x and L, then disassembles instructions from A1, or from PC, for as many
;; lines as the window has, less <LIST_MARGIN>.
;;
;; A call to ProDOS 8 or GS/OS takes three lines: the instruction, the call's number, and its parameters' address. The
;; list ends before one when there are fewer than three lines left.
;; In: X = 1 when an address was typed, Address1 = the address
;; Out: ProgramCounter = the address after the last instruction
ListInstructions = $FFAB5B

;; Ends a line of the list: <PauseList>, then <PrintReturnBlank>.
EndListLine = $FFAC52

;; Prints a carriage return and a blank.
PrintReturnBlank = $FFAC55

;; Drops <ListInstructions>'s count, and ends the list.
Stop = $FFAC5A

;; Prints a line with the byte at PC, for a call's number, and goes past it.
;; Entry:
;;   Bytes = prints Y + 1 bytes
PrintDataAtPc = $FFAC5D

.scope PrintDataAtPc

;; Prints a line with PC, the Y + 1 bytes there, and the number that they make, and goes past them.
;; In: Y = the count less one
Bytes = $FFAC5F

.endscope


;; Sets PC and <Address3> to the address after the instruction.
;; In: OperandLength = the operand's bytes
AdvancePc = $FFAC7B

;; Prints PC on a new line, with its bank, a colon and a blank.
;; Out: Y = 0
PrintPc = $FFAC87

;; Prints a blank.
PrintBlank = $FFAC91

;; Prints the address in PC, then decodes the instruction there (function $97).
;; Inherit: <GetLength> Out
PrintPcAndDecode = $FFAC96

;; Decodes an opcode of the 65C816 (function $9A): the operand's length and mode, and the mnemonic.
;;
;; An immediate operand that m or x sets the size of has two bytes when <SavedAccumulatorWidth> or <SavedIndexWidth> is
;; 0.
;; In: A = the opcode
;; Out: A = the index of its mnemonic in <Opcodes::MnemonicsHigh> and <Opcodes::MnemonicsLow>, X = its mode, a member of
;;     `Opcodes::Mode`, OperandLength = the operand's bytes, 0 to 3, PlotMask = the mode, Address2High = the mode's
;;     entry of <Opcodes::Lengths>, or half the opcode for an immediate operand of two bytes
GetLength = $FFAC9C

;; Prints the instruction's bytes, and blanks up to the column after four of them.
;; In: OperandLength = the operand's bytes
;; Out: X = 3
PrintBytesAtPc = $FFAD0D

;; Disassembles the instruction at PC (function $99): its address, bytes, mnemonic and operand.
;;
;; A branch's operand is the address it goes to, then its offset with a sign, in braces. The operand has no "$".
;; Out: OperandLength = the operand's bytes, 0 to 3
PrintInstruction = $FFAD2C

.scope PrintInstruction

;; Prints the characters of the format's next bit, when it is set.
FormatCharacter = $FFAD74

;; Reads the operand's byte Y, from its last.
Operand = $FFAD9B

.endscope


;; Prints a closing brace.
PrintClosingBrace = $FFAE08

;; Prints a flag for <ListInstructions>'s heading, as "1=m" and three blanks, but no blanks after L.
;; In: A = the flag, X = its name
PrintFlag = $FFAE0D

.scope Opcodes continued

;; Each opcode's mode, half a byte each: the 128 even opcodes', then the odd ones', which depend on their bits 1-4 only.
Modes = $FFAE24

;; Each mode's format.
Formats = $FFAE6C

;; Each mode's operand length, with <Opcodes::BRACKETS>.
Lengths = $FFAE83

;; The first character of each format bit, from bit 0 up.
FirstCharacters = $FFAE9A

;; The second character of each format bit, from bit 0 up, or 0 for none.
SecondCharacters = $FFAEA2

;; The first character of each format bit, from bit 0 up, for the modes with <Opcodes::BRACKETS>.
BracketCharacters = $FFAEAA

;; The packed mnemonics' high bytes, by the index that <GetLength> gives an opcode.
;;
;; The index is half the opcode, but for these:
;;
;; - $x6 and $xE have the entry of $xE in the even row of their pair of rows, but $9E has $9C's;
;; - $xB has $x6's place, which leaves that free for it;
;; - the other odd opcodes have $x2's place in the odd row of their pair, and $89 has $24's.
;;
;; The entries that no opcode has are "???".
MnemonicsHigh = $FFAEB2

;; The packed mnemonics' low bytes, as <Opcodes::MnemonicsHigh> describes.
MnemonicsLow = $FFAF32

.endscope


;; Makes a branch's operand the offset to the address typed.
;;
;; brl and per have an offset of two bytes. The other branches have one, and the address must be in its range.
;; In: Address3/Address3High = the address typed
;; Out: Address3 = the offset, Address3High = its high byte for brl and per
EncodeBranch = $FFAFB2

;; Stores the instruction at PC, shows it on the line that was typed, goes past it, and reads the next line.
StoreInstruction = $FFAFEA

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
TryOpcode = $FFAFFE

.scope TryOpcode

;; Shows an error below the character before <CommandPosition>.
;; In: CommandPosition = the index in <InputBuffer>
NotFound = $FFB055

.endscope


;; Prints a caret below the character before Y, rings the bell, and reads another line.
;;
;; The prompt takes the screen's first column, so the caret in column Y is below that character. For the line that
;; <AssembleLine> moved down, it is one more to the left.
;; In: Y = the index in <InputBuffer> after it
ShowError = $FFB057

;; Reads a line and assembles it. A carriage return alone goes back to the Monitor.
;; Entry:
;;   Parse = assembles the line in <InputBuffer>
ReadLine = $FFB064

.scope ReadLine

;; Assembles the line in <InputBuffer>.
Parse = $FFB067

.endscope


;; Runs the "!" command (function $84): assembles the rest of its line, then the lines typed at the prompt "!".
;;
;; m and x are pushed, since each operand sets them, and put back at the end. Only <MOVED_CHARACTERS> of the line move:
;; in a longer one, the last of them is read twice. It does not return: the Monitor's command line starts again.
AssembleLine = $FFB08B

;; Stores the numbers after a colon at PC, up to the end of the line.
;;
;; A blank with no number before it, as after the colon in ": 12", counts as a number of no bytes: <StoreNumber::AtPc>
;; then stores a byte 255 above PC, and PC stays.
;; In: Y = the colon's index in <InputBuffer>
StoreNumbers = $FFB0AE

;; Runs the quotation mark command (function $8D): stores the text up to the next one, from <Address3> on.
;;
;; At the end of the line it does not return: the Monitor's command line starts again.
;; In: CommandPosition = the index of the first character
;; Out: CommandPosition = the index after the second quotation mark
StoreText = $FFB0BF

;; Stores the mini-assembler's text at PC, then reads the next line.
;; In: Y = the quotation mark's index in <InputBuffer>
StoreLineText = $FFB0DC

;; Stores characters at PC, each with the bits of <TextFilter>, up to a quotation mark or the end of the line, and goes
;; past them.
;; In: Y = the index in <InputBuffer> before the first
;; Out: A = the character that ended it, Y = its index
StoreCharacters = $FFB0E1

;; Reads the address at the start of a line, which a colon must follow, into PC, then what is after the colon.
;; In: Y = 0
;; Entry:
;;   Reject = shows an error below the character before Y unless the zero flag is set
ParseAddress = $FFB11B

.scope ParseAddress

;; Shows an error below the character before Y unless the zero flag is set.
Reject = $FFB120

.endscope


;; Reads a mnemonic and an operand, and goes to <TryOpcode> for the opcode.
;;
;; The operand's characters are compared with each position of a format, as <PrintInstruction> prints them, and "$" is
;; skipped. m and x become 1 for an operand of one or three bytes, else 0, for the instruction to be shown as typed. A
;; semicolon ends the line.
;; In: Y = the index in <InputBuffer> of the first character
ParseInstruction = $FFB135

;; Goes on with <ReadNumber> after a character that is not a decimal digit: A to F are digits, and an apostrophe begins
;; characters that are the number's next bytes, up to another one. Any other character ends the number.
;; In: A = the character's code, carry = set for a digit, overflow = set between apostrophes
ReadNumberCharacter = $FFB1E9

;; Shifts a hexadecimal digit into the number, for <ReadNumber>, and goes on with the next character.
;;
;; While no command is waiting, the number is also copied to <Address1>, <Address3> and <FirstNumberHigh>.
;; In: A = the digit, in bits 0-3
;; Entry:
;;   Bits = shifts X + 1 bits in, from the top of A
ShiftNumberDigit = $FFB212

.scope ShiftNumberDigit

;; Shifts X + 1 bits in, from the top of A.
;; In: A = the bits, X = the count less one
Bits = $FFB218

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
ReadNumber = $FFB24B

.scope ReadNumber

;; Goes on with the number.
NextCharacter = $FFB25E

.endscope


;; Reads the number and the character after it for the Monitor (function $94), from <CommandPosition>. A number before a
;; slash is the bank of the one after it, but the bank of a waiting command's number is dropped. ROM 03
;; keeps it after a period or a colon, as the bank of the range's end.
;; Inherit: <ReadNumber> Out
;; Entry:
;;   At = reads from Y
ReadCommandNumber = $FFB270

.scope ReadCommandNumber

;; Reads from Y.
;; In: Y = the index in <InputBuffer>
;; Inherit: <ReadNumber> Out
At = $FFB272

.endscope


;; Stores up to four bytes at PC: the one in <Address1High>, the two in <Address3>, and the low byte of <NumberHigh>.
;; In: OperandLength = the bytes less one, Address1High = the first, Address3/Address3High = the next two, NumberHigh =
;;     the fourth
;; Out: OperandLength = $FF, Address2/Address2High = the two that were in <Address3>
StoreBytes = $FFB299

;; Counts a digit in <NumberDigits>.
;; Keeps: A, X, Y, carry, overflow
CountDigit = $FFB2BD

;; Stores the number typed after ":" in memory (function $85), its low byte first: a byte for two digits, up to four.
;; In: Address3/Address3High = the address, Address2/Address2High = the number's low word, NumberHigh = its high word,
;;     NumberDigits = its digits
;; Out: ProgramCounter/ProgramCounterHigh = the address after it, Address3/Address3High = the same
;; Entry:
;;   AtPc = stores it at PC
StoreNumber = $FFB2C6

.scope StoreNumber

;; Stores it at PC.
;; In: A = the code that <ReadNumber> ended with, ProgramCounter = the address
;; Out: zero = set when the code is a carriage return's
AtPc = $FFB2D2

.endscope


;; Adds 1 to <TypedBank>.
;; Out: A = the bank
;; Keeps: X, Y, carry, overflow
NextTypedBank = $FFB36B

;; Clears the window and homes the cursor in 40 columns (function 5).
HomeWindow = $FFB375

;; Clears from the cursor to the end of the window in 40 columns (function $0A).
;; Out: TextBase/TextBaseHigh = the cursor's line
ClearWindowRest = $FFB37B

;; Scrolls the window up a line in 40 columns, and clears its bottom line (function 6).
;; Out: TextBase/TextBaseHigh = the cursor's line
;; Entry:
;;   CursorLine = sets <TextBase>/<TextBaseHigh> for the cursor's line
;;   Row = sets them for line A
ScrollWindow = $FFB390

.scope ScrollWindow

;; Sets <TextBase>/<TextBaseHigh> for the cursor's line.
CursorLine = $FFB3B9

;; Sets <TextBase>/<TextBaseHigh> for line A.
;; In: A = the line
Row = $FFB3BB

.endscope


;; Sets the window's width for 40 columns and its bottom to the screen's, and moves the cursor to the last line
;; (function $0C).
SetWindow40 = $FFB3BE

;; Clears from a column to the end of the line in 40 columns (function 8).
;; In: ScrollBase = the column
ClearLineFromColumn = $FFB3CB

;; Clears from a column to the end of the line in 80 columns (function 8).
;; In: ScrollBase = the column
ClearLineFromColumn80 = $FFB3CF

;; Clears the window and homes the cursor in 80 columns (function 5).
HomeWindow80 = $FFB3D4

;; Finishes a hook that <Apple2gsMonitor:SetHook> stored, in 80 columns (function $0E).
;;
;; It is <FinishHook>, but the screen's hook leaves the 80-column firmware first, and the keyboard's becomes the
;; firmware's input while the output goes to slot 3.
;; In: X = the hook's address, <OutputHook> or <InputHook>
FinishHook80 = $FFB3E2

;; Finishes a hook that <Apple2gsMonitor:SetHook> stored, in 40 columns (function $0E): one with a low byte, the
;; screen's or the keyboard's, gets the Monitor's page as its high byte.
;; In: X = the hook's address, <OutputHook> or <InputHook>
;; Out: A = the hook's high byte
;; Entry:
;;   Done = only gets the high byte
FinishHook = $FFB3ED

.scope FinishHook

;; Gets the high byte.
Done = $FFB3F5

.endscope


;; The keyboard's hook, for <FinishHook80>: the 80-column firmware's input when the output goes to slot 3.
CheckOutput = $FFB3F8

;; Shows the cursor in 40 columns (function $0B): the character under it flashes.
;; Out: A = the character that was there
FlashCursor = $FFB401

;; Gets the address of a line in text page one, without the window (function 2).
;; In: TextBase = the line, A = the caller's Y
;; Out: TextBase/TextBaseHigh = the address, Y = the caller's Y
ScreenLineAddress = $FFB40E

;; Makes a key read in escape mode a command (function 1): a letter becomes a capital, and an arrow key the letter that
;; moves the same way, I, J, K or M.
;; In: A = the key
;; Out: A = the letter
;; Keeps: X
EscapeKey = $FFB414

;; The letters for the arrow keys in <ArrowKeys>, in its order: J, K, M and I.
ArrowLetters = $FFB429

;; Gets the character under the cursor, with bit 7 set (function $0D).
;; Out: A = the character
ReadUnderCursor = $FFB42D

;; Clears from the cursor to the end of the line in 40 columns (function 7).
;;
;; The blanks are inverse only when the alternate character set is on and <InverseMask> says so.
;; Entry:
;;   Column = clears from column Y
ClearLineRest = $FFB433

.scope ClearLineRest

;; Clears from column Y.
;; In: Y = the column
Column = $FFB435

.endscope


;; Sets <TextBase>/<TextBaseHigh> for a line, with the window's left edge (function 4).
;; In: TextBase = the line, A = the caller's Y
;; Out: TextBase/TextBaseHigh = the address, Y = the caller's Y
SetTextLine = $FFB445

;; Waits for a key (function 3), with the cursor on the screen.
;; In: A = the character under the cursor
;; Out: A = the key
WaitForKeyOnScreen = $FFB44B

;; Sets the window as <SetWindow40> does, while the 80-column firmware is on (function $0C): with the width doubled when
;; 80 columns are on.
SetWindow80 = $FFB460

;; Resets the text screen's state (function 9): the 80-column firmware off, annunciators 0 and 1 off and 2 and 3 on,
;; and the shadow register. ROM 00 leaves annunciators 0 and 1 and the shadow register as they are.
ResetTextState = $FFB470

;; Reads the byte after the one at PC and Y more, for the disassembler.
;; In: Y = the offset, less one
;; Out: A = the byte, Y = the offset, Address3 = its address
;; Keeps: X, carry, overflow
ReadNextAtPc = $FFB48A

;; Reads the byte at PC and Y more, for the disassembler. The flags are the caller's, not the byte's.
;; In: Y = the offset
;; Out: A = the byte, Address3/Address3High = its address
;; Keeps: X, Y, carry, zero, negative, overflow
;; Entry:
;;   Done = only returns
ReadAtPc = $FFB48B

.scope ReadAtPc

;; Only returns.
Done = $FFB497

.endscope


;; Shows the cursor (function $0B) while the 80-column firmware is on, but only in 40 columns.
ShowCursor40 = $FFB498

;; Runs the Z command (function $8C): fills memory from A1 to A2 with a byte.
;;
;; It stores the byte at A1, and has <MoveMemory> copy each byte to the one after it. For a range of one byte the last
;; address comes out below the first: ROM 00's and ROM 01's <MoveMemory> fills the whole bank then, and ROM 03's one
;; byte more, but for the address $0000.
;; In: Address1 = the first address, Address2 = the last, TypedBank = the bank, Address4 = the byte
FillMemory = $FFB4A4

;; Runs the M command (function $82): copies the bytes from A1 to A2 to A4 on, in any banks, upward, with `MoveInfo`.
;; The range may end in a higher bank than it starts in.
;;
;; For an A2 below A1 in the same bank it copies one byte. The language card's area shows RAM meanwhile, with the bank
;; that L gives.
;; In: Address1 = the first address, TypedBank = its bank, Address2 = the last, EndBank = its bank, Address4 = the
;;     destination, DestinationBank = its bank
;; Out: Address2 = the count's low word, EndBank = TypedBank when it was below that, and one more when the count's low
;;   word is 0
MoveMemory = $FFB4C4

;; The routines for the commands, by their low four bits: the source goes up with bit 0 and down with bit 1, and the
;; destination up with bit 2 and down with bit 3. <MoveInfo> knows <MOVE_UP> and <MOVE_DOWN> before it comes here.
MoveRoutines = $FFB541

;; Moves bytes in any banks, up or down, to one address or from one: GS/OS's MOVE_INFO. A move goes on in the next bank.
;;
;; Its instruction, mvn or mvp and an rtl, is on the stack, in bank $00. A command that is not up or down on both sides
;; takes the bytes one by one.
;;
;; The caller, with 16-bit registers, pushes the source, the destination and the count, a long each, and the command, a
;; word. The call takes them off.
;; Out: A = 0, or $FFFF for a command or an address that is not good, carry = set for that
;; Entry:
;;   Done = the end of a move
;;   Bad = the end for a wrong command
MoveInfo = $FFB561

.scope MoveInfo

;; The end.
Done = $FFB5B1

;; The end, with an error.
Bad = $FFB5B4

.endscope


;; Moves up with mvn: as many bytes at a time as there are up to the end of either bank.
MoveUp = $FFB5D2

;; Moves bytes from one address to another, both the same all the time.
MoveFixed = $FFB607

;; Moves bytes from the source up to one address.
MoveSourceUp = $FFB618

;; Moves bytes from the source down to one address.
MoveSourceDown = $FFB635

;; Moves bytes from one address to the destination up: with a byte of memory, fills it.
MoveDestinationUp = $FFB656

;; Moves bytes from the source down to the destination up: in the other order.
MoveSourceDownDestinationUp = $FFB673

;; Moves bytes from one address to the destination down.
MoveDestinationDown = $FFB6A3

;; Moves bytes from the source up to the destination down: in the other order.
MoveSourceUpDestinationDown = $FFB6C4

;; Moves down with mvp: as many bytes at a time as there are down to the start of either bank.
MoveDown = $FFB6F4

;; Gets ready for <RunBlockMove>: the instruction's banks, the addresses and the count less one.
;; Out: X = the source, Y = the destination
StartBlockMove = $FFB729

;; Runs the instruction in `MoveFrame`, and takes its bytes from the count.
;; In: X = the source, Y = the destination
;; Out: X = the next source, Y = the next destination, A = the count's high word, negative = set when nothing is left
RunBlockMove = $FFB741

.scope RunBlockMove

;; The instruction is done. The part's count was one less, so it takes one more.
Moved = $FFB752

.endscope


;; Starts <VerifyMemory> (function $83) for a range that may end in a higher bank than it starts in: the first part goes
;; to the end of the first bank. It keeps the high byte of A2 twice, and A2's low byte is lost.
StartVerify = $FFB761

;; Runs the V command (function $83): compares the bytes from A1 to A2 with those from A4 on, and prints each one that
;; differs, with its address, and the other one in parentheses.
;; In: Address1 = the first address, Address2 = the last, TypedBank = their bank, Address4 = the other ones,
;;     DestinationBank = their bank
VerifyMemory = $FFB777

;; Reads the byte at <Address1>, in <TypedBank>.
;; Inherit: <ReadMemory> Out
ReadAddress1 = $FFB7E7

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
ReadMemory = $FFB7E9

.scope ReadMemory

;; Writes a byte in any bank.
;; In: A = the byte, X = the address of a pointer in page zero
;; Out: A = the byte
;; Keeps: X, Y
Write = $FFB7EC

;; Takes the data bank and the state off the stack, and returns.
;; In: A = the byte, the stack = the data bank and the state
;; Out: A = the byte
Return = $FFB830

.endscope


;; Puts back the state register, with the text page the screen shows now, and takes back the byte in the accumulator's
;; high half.
;; In: A = the state, with the byte in the high half
;; Out: A = the byte
RestoreState = $FFB833

;; Runs the "\" command (function $8B), which begins and ends the pattern for <FindPattern>.
;;
;; The first one makes the Monitor store what follows as after ":", from the second byte of <InputBuffer> on, over what
;; has been read of the line. The second one stores the last number, and then the pattern's length in the first byte.
;; The carriage return or character that the line begins with is not 0, which tells the first from the second.
StartPattern = $FFB841

;; Starts <FindPattern> (function $81) for a range that may end in a higher bank than it starts in: the first part goes
;; to the end of the first bank.
StartFind = $FFB87B

;; Runs the P command (function $81): finds the pattern that <StartPattern> stored in memory from A1 to A2, and prints
;; the address of each place that has it.
;;
;; The search goes on after a place it has found. One whose last byte is at A2 is not found: the range has ended before
;; the pattern has.
;; In: Address1 = the first address, Address2 = the last, TypedBank = their bank
FindPattern = $FFB894

;; Writes $55 with the command $37 to the clock chip, and 0 to its test register, at power-up.
PrepareClock = $FFB916

;; Gives the Control Panel's settings their standard values, from <SettingDefaults>, and the rest of the copy $FF; then
;; writes it all to the chip, with its checksum. ROM 03 leaves the bytes from `KEPT_SETTINGS` to `KEPT_SETTINGS_END` as
;; they are when bit 7 of <MegaInterruptFlags> is set.
ResetSettings = $FFB925

;; Writes the copy of the battery-powered memory to the chip, with its checksum: <FirmwareVectors> comes here.
WriteSettings = $FFB94E

;; Reads the chip's battery-powered memory into the copy, and checks it: the vector at $E10084 comes here.
;;
;; When a setting is out of its range or the checksum is wrong, it gives every setting its standard value, in the chip
;; too (<ResetSettings>). The settings that hold the RAM disk's sizes, <SETTING_RAM_DISK_MINIMUM> and
;; <SETTING_RAM_DISK_MAXIMUM>, may have any value.
;; Out: carry = clear when the memory was good, set when it had to be reset
;; Also: TOREADBR (IIGSFR87)
ReadSettings = $FFB970

;; Reads the time from the clock chip into <ClockTime>: the vector at $E1008C comes here.
;;
;; It reads the four bytes twice, and starts over while the two readings differ, 255 readings at most.
;; Out: carry = clear, or set when they still differed
;; Entry:
;;   PullStatus = pulls the flags, and returns with the carry set
;; Also: TOREADTIME (IIGSFR87)
ReadTime = $FFB9DA

.scope ReadTime

;; Pulls the flags, then returns with the carry set.
PullStatus = $FFBA17

.endscope


;; What the vectors in bank $E1 that no one has taken jump to: it returns with the carry set, which says that nothing
;; was done.
;; Out: carry = set
;; Keeps: A, X, Y
DefaultVector = $FFBA18

;; The end of <ReadTime> when it has the time: pulls the data bank and the flags, and returns with the carry clear.
;; Entry:
;;   PullStatus = pulls the flags alone
ReturnClear = $FFBA1A

.scope ReturnClear

;; Pulls the flags, and returns with the carry clear.
PullStatus = $FFBA1B

.endscope


;; Sets the clock chip's time from <ClockNewTime>: the vector at $E10088 comes here.
;;
;; It writes the four bytes and reads them back, up to 256 times, until they are the same.
;; Out: carry = clear, or set when they never were
;; Also: TOWRITETIME (IIGSFR87)
WriteTime = $FFBA1E

;; Adds up the copy of the battery-powered memory, $00-$FB: from the end down, it turns the sum left a bit and adds the
;; word at each address, so that each byte but the first and the last counts
;; in two words.
;; Out: X = the checksum, A = the checksum with every other bit turned over; both 16 bits, as the registers are then
GetChecksum = $FFBA57

;; Reads or writes a byte of the chip's battery-powered memory.
;;
;; The command is two bytes: the first is %00111 and the address's bits 7-5, with bit 7 set to read, and the second has
;; the address's bits 4-0 from bit 2 up.
;; In: Y = the address, A = the byte to write, overflow = set to read, clear to write
;; Out: A = the byte
;; Keeps: X, Y
TransferSetting = $FFBA6F

;; Writes a register of the clock chip.
;; In: A = the command, Y = the byte
;; Keeps: X, Y
WriteClock = $FFBA9E

;; Reads or writes a register of the clock chip.
;; In: A = the command, overflow = set to read, clear to write, Y = the byte to write
;; Out: A = the byte
;; Keeps: X, Y
TransferClock = $FFBA9F

;; Sends a byte to the clock chip, and keeps the chip for more.
;; In: A = the byte
;; Keeps: X, Y, B
;; Entry:
;;   Transfer = sends or takes a byte
TransferClockByte = $FFBAA3

.scope TransferClockByte

;; Sends or takes a byte.
;; In: A = the byte to send, overflow = set to take one instead
;; Out: A = the byte
;; Keeps: X, Y, B
Transfer = $FFBAA4

.endscope


;; Starts the devices again after the ADB microcontroller has reset itself: what <MicroVector> jumps to. It is
;; <ResetDevices> with the firmware's cursor kept.
;; Out: carry = clear
MicroInterrupt = $FFBAC0

;; Resets the devices (function $A3, or $91 in ROM 00): the serial ports' clock, the firmware's memory, the settings and
;; the ADB microcontroller.
;;
;; When <SoftEntryVector> is valid, the machine was running: the slots stay as they are but for slot 3, and the Tool
;; Locator is reset. Otherwise the machine is starting, and the slots follow the settings too.
ResetDevices = $FFBACF

;; Finds whether <SoftEntryVector> is valid, as the reset handler does.
;; Out: zero = set when it is
;; Keeps: X, Y
CheckSoftEntry = $FFBB71

;; Reads the settings from the chip and makes the machine as they have it: the vector at $E10094 comes here.
;; In: carry = clear to select the slots too, set to leave them
;; Out: carry = clear
;; Also: TOBRAMSETUP (IIGSFR87)
ApplySettings = $FFBB7A

;; Gives each slot its card or its built-in firmware, as the settings have it.
;; Entry:
;;   Slot3 = selects slot 3's alone
SelectSlots = $FFBB9B

.scope SelectSlots

;; Selects slot 3's alone.
Slot3 = $FFBBCA

.endscope


;; Reads the settings, and applies all of them but the slots.
ApplyMost = $FFBBD7

;; Applies the display's settings: the colors, the border, 50 or 60 Hz, the character set's language, and color or
;; monochrome. The Control Panel calls it too.
ApplyDisplay = $FFBC0E

;; Where the hardware's vectors for ABORT, with the carry set, and COP, with it clear, come from bank $00, for the jumps
;; to them in bank $E1.
AbortOrCoprocessor = $FFBC54

;; Handles COP and ABORT as a BRK: what <CoprocessorVector> and <AbortVector> jump to.
BreakLike = $FFBC5E

;; Handles an IRQ, or a BRK: what <InterruptVectors> jumps to.
;;
;; The serial chip comes first, with as little saved as it can do with. The rest of the machine's state is saved, and
;; main memory's page zero, stack and page one of text put in place, only once it is clear that the serial chip is not
;; what interrupted, or that no one has dealt with it.
;; In: overflow = set for a BRK in native mode, clear for an IRQ in either mode or a BRK in emulation mode
;; See: <RestoreProgram>, <CallUser>
HandleInterrupt = $FFBC6C

;; Goes back to an interrupted program, with the registers from <BreakAccumulator> up.
;;
;; The user's handler comes back here too, through an rtl that <CallUser> put on the stack, and is called again while
;; <UserInterrupts> has more bits.
;; Entry:
;;   State = restores all but the slot's ROM
;;   Registers = restores the registers, the shadow register and the speed register
RestoreProgram = $FFBF0C

.scope RestoreProgram

;; Restores the memory switches and the stack.
State = $FFBF38

;; Restores the registers.
Registers = $FFBF58

.endscope


;; Notes in <UserInterrupts> that a vector's routine left its interrupt.
;; In: carry = set when it did
;; Keeps: X, Y
NoteForUser = $FFBF83

;; Calls the user's handler when <UserInterrupts> has something, and goes back to the program otherwise.
CallUserIfAny = $FFBF8F

;; Calls the user's handler for an IRQ, through <Apple2gsMonitor:CallUserIrq>, or for a BRK, through
;; <Apple2gsMonitor:Break>'s jump, in emulation mode at the slow speed. An IRQ's returns with an rti.
;; Entry:
;;   KeepKind = calls it for a BRK, when the overflow is set
CallUser = $FFBF98

.scope CallUser

;; Calls it for a BRK, when the overflow is set.
KeepKind = $FFBF99

.endscope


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

CommandCharactersEnd = $FFC0FD

;; Inherit: <Apple2gsFirmware:ArrowKeys>
ArrowKeys = $FFC3FA

;; Inherit: <Apple2gsSlots:PrintMessage8Far>
PrintMessage8Far = $FFC4E7

;; Inherit: <Apple2gsSlots:PrintMessage16Far>
PrintMessage16Far = $FFC4EB

;; Where the bytes of <MouseSignature> are in a mouse card's ROM.
MouseSignatureOffsets = $FFFB67

;; The bytes that a mouse card's ROM has at <MouseSignatureOffsets>.
MouseSignature = $FFFB6B

