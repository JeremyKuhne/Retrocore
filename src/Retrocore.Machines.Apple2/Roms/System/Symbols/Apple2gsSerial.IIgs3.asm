; rom: $0000-$C2FF sha256=631767de11e0996673e150d354c53fca5fc283782b175815c073559ab57205a1
; bank: $FF
; gap: $0F14-$C0FF
; a16: $06F6-$06F8
; a16: $083E-$0840
; a16: $0B33-$0B75
; a16: $0BBA-$0BF8
; a16: $0E33-$0E35
; a16: $C1EA-$C1EC
; a16: $C2EA-$C2EC
; i16: $06A8-$0729
; i16: $085D-$086A
; i16: $0BDB-$0BE3
; i16: $C1E4-$C1E9
; i16: $C2E4-$C2E9
; data: $0322-$0323
; data: $035A-$035A
; data: $0460-$0460
; data: $0514-$0517
; data: $0530-$0530
; data: $05D5-$05D5
; data: $0663-$06A0
; data: $07E2-$0811
; data: $0D0B-$0D1F
; data: $0DB3-$0DB4
; data: $0EB5-$0ED4
; data: $0F14-$C0FF
; data: $C106-$C106
; data: $C10B-$C113
; data: $C179-$C17B
; data: $C190-$C195
; data: $C1C5-$C1D7
; data: $C1F5-$C1FF
; data: $C206-$C206
; data: $C20B-$C213
; data: $C279-$C27B
; data: $C28C-$C295
; data: $C2C5-$C2D7
; data: $C2F5-$C2FF
;; The names of the Apple IIgs's Serial, ROM 03, $0000-$C2FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; 1 for a modem, 0 for a printer, and in ROM 03 2 for AppleTalk.
PORT_SETTING_KIND = 0

;; The command that writes the lowest byte of the clock's seconds.
CLOCK_COMMAND_SECONDS = 1

;; The result for a wrong count of parameters. IIGSFR87 has it as 2, and 1 for a bad call.
ERROR_BAD_COUNT = 1

;; The bit of <MouseStatus> for button 1 down at the read before.
MOUSE_WAS_BUTTON_1 = 1

;; Register 1, written: which interrupts the channel makes. Read: the errors of the character that came.
SCC_INTERRUPTS = 1

;; Register 0's bit, read: a character has come.
SCC_RECEIVED = 1

;; The result for a call that does not exist.
ERROR_BAD_CALL = 2

;; The output waits for a handshake input.
FLOW_OUTPUT_STOPPED = 2

;; An XOFF came, and no XON since.
LINE_STOPPED = 2

;; Inherit: <Apple2gsFirmware:MODE_PASCAL10>
MODE_PASCAL10 = 2

;; The serial chip's register 3 when read: the interrupts of both channels.
SCC_INTERRUPT_PENDING = 3

;; Register 3, written: receiving.
SCC_RECEIVE = 3

;; The tasks the queue has room for.
MAXIMUM_TASKS = 4

;; Inherit: <Apple2gsFirmware:MODE_INVERSE>
MODE_INVERSE = 4

;; Register 0's bit, read: the chip can take a character to send.
SCC_CAN_SEND = 4

;; Register 4's bits, written: one stop bit.
SCC_ONE_STOP_BIT = 4

;; The bit of <StateRegister> for the language card's bank at $D000: set for bank 2.
STATE_LANGUAGE_CARD_BANK = 4

;; The bytes of a task in the queue: its address, and one more.
TASK_SIZE = 4

;; The bit of <VgcInterrupts> that turns the clock's interrupt on.
VGC_SECOND_ENABLE = 4

;; Register 5, written: sending, and the handshake output.
SCC_TRANSMIT = 5

;; The first <MicroVersion> of the machine with 1 MB on its board.
MICRO_VERSION_1_MB = 6

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; Register 9, written: the chip's interrupts as a whole.
SCC_MASTER = 9

;; The length of a queue's record at <QueueBuffer>.
QUEUE_RECORD = 10

;; Register 9's value, written: interrupts on, without a vector.
SCC_MASTER_ON = 10

;; The serial chip's register 11 when written: where its clocks come from.
SCC_CLOCK_CONTROL = 11

;; The bits of <MouseStatus> for the interrupts: the vertical blanking's, a button's and a movement's.
MOUSE_INTERRUPTS = 14

;; The bit of <AdbData> for the flush of the keyboard's buffer.
ADB_FLUSH = 16

;; What the opcodes of bpl to beq have in <BRANCH_OPCODE_MASK>.
BRANCH_OPCODE = 16

;; <KeptCharacter> has a character that a look for one took.
FLOW_KEPT = 16

;; Inherit: <Apple2gsFirmware:MODE_CURSOR_OFF>
MODE_CURSOR_OFF = 16

;; The bit of <MouseStatus> for button 1 down.
MOUSE_BUTTON_1 = 16

;; The bit of <MegaInterruptFlags> and <MegaInterruptEnable> for the quarter-second timer.
QUARTER_SECOND_INTERRUPT = 16

;; Register 0's command that ends an interrupt of the inputs.
SCC_END_CHANGE = 16

;; `ArbitrateSlots`'s error for a slot that it cannot give.
SLOT_NOT_AVAILABLE = 16

;; The bits of an opcode that <BRANCH_OPCODE> is in.
BRANCH_OPCODE_MASK = 31

;; The bit of <KeyboardMouseStatus> for data from the ADB microcontroller.
ADB_DATA_FULL = 32

;; The bit of <ClockControl> that keeps the chip for another byte.
CLOCK_HOLD = 32

;; The bit of <MouseStatus> for a movement since the read before.
MOUSE_MOVED = 32

;; The setting for the RAM disk's smallest size, by number.
SETTING_RAM_DISK_MINIMUM = 54

;; The setting for the RAM disk's largest size, by number.
SETTING_RAM_DISK_MAXIMUM = 55

;; The first command for the clock's battery-powered memory, with the address's bits 7-5 in its low three bits.
CLOCK_COMMAND_MEMORY = 56

;; Y for the serial chip's channel B, the modem port.
CHIP_B = 59

;; Y for the serial chip's channel A, the printer port.
CHIP_A = 60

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

;; <PascalPort>'s result in X for a status other than 0 and 1.
PASCAL_BAD_REQUEST = 64

;; Register 0's bit, read: the end of what was sent, which is set on a port that sends one character at a time.
SCC_UNDERRUN = 64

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

;; The bit of <AdbData> for the response to a command.
ADB_RESPONSE = 128

;; The bit that makes a command read.
CLOCK_COMMAND_READ = 128

;; The bit of <ClockControl> that starts a transfer, and stays set until it ends.
CLOCK_START = 128

;; A command has started.
COMMAND_STARTED = 128

;; The bit for a negative high limit: with <LIMITS_AROUND_ZERO> clear, the low one is negative too.
LIMITS_NEGATIVE = 128

;; Inherit: <Apple2gsFirmware:MODE_PASCAL>
MODE_PASCAL = 128

;; The bit of <MouseStatus> for button 0 down.
MOUSE_BUTTON_0 = 128

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; Inherit: <Apple2gsMonitor:SOFT_ENTRY_CHECK>
SOFT_ENTRY_CHECK = 165

;; Register 11's value for channel A, written: the channel's crystal as the clock, and the chip's baud rate generator
;; for sending and receiving.
SCC_CLOCK_A = 210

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

;; The Memory Manager's NewHandle.
TOOL_NEW_HANDLE = 2306

;; The Toolbox's `SaveScrn`, in the Desk Manager: saves the text screen.
TOOL_SAVE_SCREEN = 2309

;; The Toolbox's `ReadTimeHex`, in the Miscellaneous Tool Set: gives the date and time in eight bytes.
TOOL_READ_TIME = 3331

;; The Toolbox's `InstallCDA`, in the Desk Manager: adds a classic desk accessory.
TOOL_INSTALL_CDA = 3845

;; The Memory Manager's DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The Miscellaneous Tool Set's `GetNewID`.
TOOL_GET_NEW_ID = 8195

;; The signature of a heartbeat task, in its fourth word.
HEARTBEAT_SIGNATURE = 42330

;; The bits that `GetChecksum` turns over for <SettingsChecksumCheck>.
CHECKSUM_MASK = 43690

;; The bank that the functions run in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; Inherit: <Apple2gsFirmware:LOC1>
LOC1 = $01

;; The address of the character that <Apple2gsFunctions:PrintMessage> prints, two bytes; the third is the bank.
MessageAddress = $06

;; Inherit: <Apple2gsFirmware:CV>
CV = $25

;; The routine that a page's `CallNetworkRoutine` goes to, with its bank.
NetworkRoutine = $84

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; The number that `WriteDigits` writes, high byte first, after the line in <InputBuffer>.
LineNumberHigh = $0220

;; The low byte of the number at <LineNumberHigh>.
LineNumberLow = $0221

;; Which letter a command's E or D goes with, while <ParseCharacter> looks at it.
CommandLetter = $03B8

;; Where a disk operating system puts a jump to its warm start.
WarmStartJump = $03D0

;; AppleSoft's jump for the & statement.
AmpersandJump = $03F5

;; The character that starts a command, without bit 7: Control-I for a printer, Control-A for a modem.
CommandCharacter = $0438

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

;; Mode bits 24-31, which IIGSFR87 only asks to preserve: how far a command has come, and terminal mode.
CommandState = $04B8

;; The low byte of the high limit that a program gives CLAMPMOUSE.
ClampHigh = $04F8

.scope EightyColumns continued

;; Inherit: <Apple2gsFirmware:EightyColumns::Mode>
Mode = $04FB

.endscope


;; The mouse's Y position, with <MouseYHigh>.
MouseY = $04FC

;; Mode bits 16-23: the errors that were received, and a few modes.
PortState = $0538

;; The high byte of <ClampLow>.
ClampLowHigh = $0578

.scope EightyColumns continued

;; Inherit: <Apple2gsFirmware:EightyColumns::CursorColumn>
CursorColumn = $057B

.endscope


;; The high byte of <MouseX>.
MouseXHigh = $057C

;; Mode bits 8-15: buffers, handshakes, and what has stopped.
FlowModes = $05B8

;; The high byte of <ClampHigh>.
ClampHighHigh = $05F8

.scope EightyColumns continued

;; Inherit: <Apple2gsFirmware:EightyColumns::CursorLine>
CursorLine = $05FB

.endscope


;; The high byte of <MouseY>.
MouseYHigh = $05FC

;; The characters of a line, 0 for no limit.
LineLength = $0638

;; Bits 7 and 6 have the signs of the Y position's limits: <LIMITS_NEGATIVE> and <LIMITS_AROUND_ZERO>.
MouseLimitsY = $067C

;; The characters printed on this line.
LineColumn = $06B8

;; The high byte that the position being limited had before it moved.
MouseOldHigh = $06FC

;; Mode bits 0-7: what is done with characters.
LineModes = $0738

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

;; The serial chip's control register, by Y = the port's chip: a register's number first, then the register.
SccControl = $BFFD

;; The serial chip's data, by Y = the port's chip.
SccData = $BFFF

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

;; Inherit: <Apple2gsFirmware:Screen::StoreCharacter>
StoreCharacter = $CDE7

;; Inherit: <Apple2gsFirmware:Screen::ShowCursor>
ShowCursor = $CEC9

;; Inherit: <Apple2gsFirmware:Screen::ShowCursor::InvertCursor>
InvertCursor = $CED2

;; Inherit: <Apple2gsFirmware:WaitWithCursor>
WaitWithCursor = $CEFC

;; Inherit: <Apple2gsFirmware:ResumeOutput>
ResumeOutput = $CF59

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

;; Inherit: <Apple2gsMonitor:FarCharacterOut>
FarCharacterOut = $F894

;; Inherit: <Apple2gsMonitor:FarScreenOut>
FarScreenOut = $F897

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

;; Inherit: <Apple2gsMonitor:FarResetScreen>
FarResetScreen = $FB2B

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

;; Text page two in bank $E0. `PowerUp` fills it and the page's length after it.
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

;; The first vector that <Apple2gsFunctions:InitVectors> copies from `VectorTable1`: the interrupt manager's.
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

;; The vector of the ADB microcontroller's abort interrupt, which starts as `MicroInterrupt`. The Firmware Reference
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

;; The first vector that <Apple2gsFunctions:InitVectors> copies from `VectorTable2`: the write to the battery-powered
;; memory.
;; Also: TOWRITEBR (IIGSFR87)
FirmwareVectors = $E10080

;; Inherit: <FirmwareVectors>
WriteSettingsVector = $E10080

;; The vector to `ApplySettings`.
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

;; How many interrupts the firmware is handling. `RestoreProgram` counts it down, so `Go` counts it up first.
InterruptDepth = $E100CB

;; What the interrupt handler read from the sound chip's <SOUND_CHIP_INTERRUPT>.
SoundInterruptSeen = $E100CC

;; A byte that <Apple2gsFunctions:InitVectors> clears. In ROM 00 it is not 0 without a sound chip, and the interrupt
;; handler looks at it.
FirmwareFlagD6 = $E100D6

;; Not 0 when the user's handler gets every vertical blanking interrupt: the mouse firmware sets it, with the mode bit
;; that asks for one.
VerticalBlankForUser = $E100D7

;; The system's count of vertical blanking interrupts, which the Toolbox's heartbeat keeps.
TickCount = $E100DC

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

;; A, a word, the first of the registers that a BRK saved and `RestoreProgram` takes.
BreakAccumulator = $E10108

;; The Toolbox's text of the time, for `PrintTime`: over the registers above, so that ROM 00's and ROM 01's `Resume` no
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

;; M: the state register. ROM 00's and ROM 01's `Go` and `Resume` take the language card's bank from L instead.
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

;; The firmware's stack pointer while a program that `Go` or `Execute` called runs, a word.
FirmwareStack = $E1013C

;; How many bytes `CallTool` pushes for the function. It is at the address of <FirmwareStack>.
ToolParameterBytes = $E1013C

;; How many bytes the function leaves for `CallTool` to print.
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

;; The bell's bits, which `BellTone` turns through, a word.
BellBits = $E10169

;; How many times `BellTone` still goes around, a word.
BellCount = $E1016B

;; The bell's pitch, a word.
BellPitch = $E1016D

;; The bell's volume, which goes down to 0.
BellVolume = $E1016F

;; The heartbeat task that copies text page two, for <Apple2gsMonitor:ToggleTextPage2Copy>. The firmware builds it in
;; memory at reset.
TextPage2Task = $E10170

;; Whether `AlternateDisplayMode` turned the copying of text page two on: $FF for on. It is after <TextPage2Task>, and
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

;; Not 0 while <Apple2gsFunctions:ShowBreak> prints the instruction, for `ReadMemory` to take the program's memory as it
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

;; ROM 03's jump to <SerialEntries::Basic>.
SerialBasicVector = $E1020C

;; ROM 03's jump to <SerialEntries::Pascal>.
SerialPascalVector = $E10210

;; ROM 03's jump to <SerialEntries::Extended>.
SerialExtendedVector = $E10214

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

;; How many readings `ReadTime` has started.
ClockReadings = $E103E0

;; The clock's time, the seconds since the start of 1904 in four bytes, lowest first.
ClockTime = $E103E1

;; The time for `WriteTime` to set, as <ClockTime> has it.
ClockNewTime = $E103E5

;; Not 0 while the firmware has buffers for a port.
BuffersMade = $E10F3D

;; The ADB Tool Set's state, a byte.
AdbState = $E10FD6

;; The ADB Tool Set's events, a byte.
AdbEvents = $E10FD7

;; A byte for each serial port, not 0 while the firmware has buffers for it. `PowerUp` clears both once the Toolbox has
;; started.
PortBuffersMade = $E10FFE

;; The jump for the page's call at $Cn14 in ROM 00 and ROM 01. Nothing in ROM 03 uses it.
NetworkControlVector = $E11000

;; The jump for BASIC's characters.
NetworkBasicVector = $E11004

;; The jump for Pascal's calls.
NetworkPascalVector = $E11008

;; The jump for a call to the network with a list of parameters, in native mode with 16-bit registers.
;; In: X = the list's address, Y = its bank
NetworkCallVector = $E11014

;; The jump that says one more routine is not to be interrupted by the network's work.
NetworkEnterVector = $E11018

;; The jump that says such a routine has ended, and does the work that waits.
NetworkLeaveVector = $E1101C

;; The address less 1 that <NetworkRunVector>'s code gives to go to.
NetworkContinuation = $E11020

;; A jump that the start of the machine does not make.
;; Out: overflow = set to go on at <NetworkContinuation>
NetworkRunVector = $E11022

;; Gives register 0's bits for the network.
NetworkStatusVector = $E11026

;; Sends the character in A.
NetworkSendVector = $E1102A

;; Receives a character into A.
NetworkReceiveVector = $E1102E

;; Starts printing in the background.
NetworkPrintVector = $E11032

;; The memory for the list of the call that starts from the network.
NetworkStartList = $E11100

;; Bit 7 set when the port's characters go through the network's vectors, not through the serial chip. The slots' own
;; entries clear it, and ROM 03 sets it again for a port that is AppleTalk's. After ROM 00, slot 7's firmware calls
;; <SerialEntries> without them.
NetworkFlag = $E114D5

;; The character that <FLOW_KEPT> says there is.
KeptCharacter = $E114D7

;; <TickCount>'s low word when the last character came, a word for each port.
LastTick = $E114D9

;; The kinds of interrupt that a program asked to hear of.
WantedInterrupts = $E114DD

;; Register 0 at the last interrupt, without the bits for a character.
LastStatus = $E114DF

;; The kinds of interrupt that came, of <WantedInterrupts>.
SeenInterrupts = $E114E1

;; The Memory Manager's number for the owner of each port's buffers, a word.
BufferOwners = $E11508

;; Register 3 of the port's channel, by Y or X = the port's chip.
ReceiveControl = $E11553

;; Register 4 of the port's channel, by the port's chip.
FormatControl = $E11555

;; Register 5 of the port's channel, by the port's chip.
TransmitControl = $E11557

;; The baud rate, 1-15, by the port's chip.
BaudRate = $E11559

;; The number that a command's digits make.
CommandNumber = $E1158A

;; The cursor to show again after a command: terminal mode's while that is on.
PreviousCursor = $E1158B

;; What <PreviousCursor> was when terminal mode started.
CursorBeforeTerminal = $E1158C

;; The printer port's recharge routine, three bytes: a background printing's address for more characters.
PrinterRecharge = $E115A4

;; The modem port's recharge routine, as <PrinterRecharge>.
ModemRecharge = $E115A7

;; A jump to the program's completion routine for each port, four bytes: a jml.
CompletionJumps = $E115C1

;; A byte that `PowerUp` clears when the Toolbox fails to start.
ToolsLoadedFlag = $E115FF

;; The sound volume for the Toolbox, in bits 7-4.
ToolVolume = $E11DB0

;; The ports' four queues, <QUEUE_RECORD> bytes each: the printer port's input and output, and the modem port's. The
;; first four bytes are the buffer's address.
QueueBuffer = $E11DD8

;; A queue's length, a word.
QueueLength = $E11DDC

;; Where a queue's next character comes out, a word.
QueueOut = $E11DDE

;; Where a queue's next character goes in, a word. The queue is empty when it is the same as <QueueOut>.
QueueIn = $E11DE0

;; The printer port's buffers, in bank $E1, when the Memory Manager has no memory for them: 128 bytes each.
PrinterSmallBuffers = $E11E00

;; The modem port's, as <PrinterSmallBuffers>.
ModemSmallBuffers = $E11F00

;; The Super Hi-Res screen's first byte.
SuperHiResScreen = $E12000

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

;; Inherit: <Apple2gsSerial:SerialEntries::Basic>
SerialBasic = $FF0000

;; The entries for the slots' ROMs, after ROM 00 slot 7's among them, and the last for the network's firmware alone, in
;; native mode with 8-bit registers.
;;
;; At $FF4800 in ROM 01, and at $FF0000 in ROM 03. They return far. Each one's routine says what it takes.
SerialEntries = $FF0000

.scope SerialEntries

;; BASIC's three entries: <BasicPort>.
Basic = $FF0000

;; Pascal's four entries: <PascalPort>.
Pascal = $FF0003

.endscope


;; Inherit: <Apple2gsSerial:SerialEntries::Pascal>
SerialPascal = $FF0003

.scope SerialEntries continued

;; The extended interface: <ExtendedCall>.
Extended = $FF0006

.endscope


;; Prints or reads a character for BASIC, which `PR#1`, `IN#1`, `PR#2` and `IN#2` connect to the port.
;;
;; The first call starts the port, unless one did since the last character, reset or change in the Control Panel, and
;; puts the port's own entries in BASIC's hooks.
;; In: A = the character to print, or the one under the cursor
;; In: X = the port's page
;; In: overflow = set at the entry that `PR#` and `IN#` leave in the hook
;; In: carry = at the other two entries, set for input and clear for output
;; Out: A = the character read, or the one printed
;; Keeps: Y
BasicPort = $FF000C

;; Reads a character for BASIC from the port or, unless it is turned off, the keyboard, or runs terminal mode until a
;; character ends it.
;; In: A, Y = on the stack, from <BasicPort>
;; Out: A = the character
SerialInput = $FF0046

;; Prints a character for BASIC: moves to BASIC's column first, ends a line that is full, and leaves BASIC's column
;; where the modes ask for it.
;; In: A, Y = on the stack, from <BasicPort>
;; Out: A = the character
SerialOutput = $FF00C2

;; Does what one of the port's Pascal entries asks for.
;; In: A = the character to write, or the status asked for: 0 to send and 1 to receive
;; In: X = the port's page
;; In: Y = the slot times 16, plus 1 for status, 2 to write, 3 to read and 4 to start the port
;; Out: A = the character read
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for another status
;; Out: Y = the slot times 16
;; Out: carry = set when a status is yes
PascalPort = $FF0165

;; Sends a character, or takes it as a part of a command.
;; In: A = the character
;; In: X = the port's page
;; Out: A = the character
;; Uses: Y
;; Entry:
;;   Echoed = sends a character that is no command's
;;   Send = sends it without showing it on the screen
SendCharacter = $FF01E6

.scope SendCharacter

;; Shows the character, when the modes ask for it. An XON is not shown.
Echoed = $FF01EB

;; Sends it: into the output queue, or to the port when nothing waits there.
Send = $FF0204

.endscope


;; Checks whether the port can send: the chip, and the inputs that the modes make it wait for. Keeps in
;; <FLOW_OUTPUT_STOPPED> whether one of those inputs stops it, but leaves that as it was when only the chip is busy.
;; In: X = the port's page
;; Out: carry = set when it can
;; Out: Y = the port's chip
;; Uses: A
CheckCanSend = $FF02B2

;; Takes a character that has come: from the input queue, the one that was kept, or the port.
;; In: X = the port's page
;; Out: carry = set when there was one, A = the character
;; Uses: Y
;; Entry:
;;   FromPort = looks at the port only
ReceiveCharacter = $FF02E6

.scope ReceiveCharacter

;; Reads one when the port has it.
FromPort = $FF0316

.endscope


;; Reads the character that the port has. A line feed is left out unless the modes keep it, and with XON and XOFF on
;; those two only change <LINE_STOPPED>.
;; In: X = the port's page
;; In: Y = the port's chip
;; Out: carry = set when there is a character for the program, A = the character
;; Uses: Y
ReadCharacter = $FF0324

;; Checks the character that the chip has for a framing or a parity error. One with an error is read and left out, and
;; the error kept in <PortState>.
;; In: X = the port's page
;; In: Y = the port's chip
;; Out: carry = set when it has no error, or when the modes keep it
;; Uses: A
CheckErrors = $FF0361

;; Looks at a character that a program or the keyboard gives, and does the command that it ends.
;; In: A = the character
;; In: X = the port's page
;; Out: carry = clear when it was a command's, set when it is to be sent
;; Out: A = the character
;; Uses: Y
ParseCharacter = $FF037D

;; Ends a command, or starts another when its state says so.
;; In: X = the port's page, the character on the stack
;; Out: carry = clear
;; Entry:
;;   StartAnother = starts a command
;;   StoreNumber = goes on with the command, with A as its number
EndCommand = $FF0479

.scope EndCommand

;; Starts a command.
StartAnother = $FF04B7

;; Keeps the number.
StoreNumber = $FF04C9

.endscope


;; CE and CD: ends the lines that are full, or not.
;; In: S = the stack, with the carry's flags, the port's page and the character on it
SetLineEnds = $FF04D0

;; XE, FE, ME and EE, and XD, FD, MD and ED: a bit of <LineModes>.
;; In: X = the first letter's place in <TwoLetterCommands>
;; In: S = the stack, with the carry's flags, the port's page and the character on it
SetLineMode = $FF04E1

;; BE and BD: uses buffers, or not.
;; In: S = the stack, with the carry's flags, the port's page and the character on it
SetBuffers = $FF04EE

;; Z: sends everything from now on, without ending lines.
;; In: S = the stack, with the port's page and the character on it, as for each command below
IgnoreCommands = $FF0518

;; N and the return, which take the line's length from the number, if it is not 0; then I, K, L and N, and what
;; <SetLineMode> has: a change of <LineModes>.
;; In: X = the command's place in <OneLetterCommands>, or in <ModeMasks>
;; Entry:
;;   SetMode = changes the modes only
;;   End = ends any command, with X = the port's page
SetNumberedMode = $FF0526

.scope SetNumberedMode

;; Takes the port's page.
SetMode = $FF0531

;; Ends the command.
End = $FF0541

.endscope


;; P: the parity, 0 none, 1 odd, 2 none and 3 even.
;; In: Y = the port's chip, as for the commands below
SetParity = $FF0544

;; D: the bits of a character and the stop bits, by IIGSFR87's table 5-2.
SetDataFormat = $FF055F

;; B after a number: the baud rate, by IIGSFR87's table 5-1. 0 is the Control Panel's.
SetBaud = $FF0596

;; S: sends a break of 233 milliseconds.
SendBreak = $FF05A4

;; Q: ends terminal mode, and T starts it.
ChangeTerminalMode = $FF05D4

;; R: disconnects BASIC from the port, and gives back its buffers.
;;
;; The Control Panel's settings come back with the next start of the port, not here.
ResetCommand = $FF05DE

;; Starts terminal mode when BASIC reads from the port, or ends it.
;; In: X = the port's page
;; In: carry = set to start it, clear to end it
;; Uses: A, Y
SetTerminalMode = $FF061D

;; AE and AD: BASIC's column follows the line's, or not.
;; In: S = the stack, with the carry's flags, the port's page and the character on it
SetTabs = $FF0652

;; The routines of <OneLetterCommands>.
CommandRoutines = $FF0663

;; What stays of <LineModes>: for I, K, L, N and the return, then for X, F, M and E, each with E and with D.
ModeMasks = $FF0670

;; What is set in <LineModes>, in the order of <ModeMasks>.
ModeBits = $FF067D

;; The commands of one letter: I echoes, K sends no line feeds, L sends them, N and the return take the line's length,
;; B the baud rate, D the data's format, P the parity, Q ends terminal mode, R resets, S sends a break, T starts
;; terminal mode, and Z ends commands.
OneLetterCommands = $FF068A

;; The letters that E or D follows: L line feeds, X XON and XOFF, F the keyboard, M leaving line feeds out, E echo, B
;; buffers, C ending lines, and A tabs.
TwoLetterCommands = $FF0697

;; Y for each port: its channel of the serial chip.
PortChips = $FF069F

;; Gets 4 KB for a port's two buffers, as an owner of its own.
;; In: X = the port's page, native mode with 16-bit registers
;; Out: carry = set when there is none, A = the address's low word, X = its high word
;; Uses: Y
GetBufferMemory = $FF06A1

;; Gives a port's buffers back to the Memory Manager.
;;
;; When DisposeHandle fails, ROM 01 and 03 pull four bytes that the call has already taken off the stack.
;; In: X = the port's page, native mode with 8-bit registers
;; Uses: A, Y
FreeQueues = $FF06E9

;; Notes in <PortState> that BASIC called.
;; In: X = the port's page
;; Keeps: A, P
NoteBasicCall = $FF073C

;; Notes in <PortState> that Pascal called.
;; In: X = the port's page
;; Keeps: A, P
NotePascalCall = $FF0740

;; Does an extended call.
;; In: A, X, Y = the list's address, from its low byte to its bank
;; In: ExpansionRomSlot = the port's page
;; Out: carry = set for an error, with its number in the list's result
ExtendedCall = $FF0752

;; Each pair of calls' count of parameters, by the code over 2. The calls that do not exist have 0.
CallCounts = $FF07E2

;; The low byte of each pair's routine, less 1 for the rts that goes to it.
CallRoutinesLow = $FF07F8

;; The high byte of each pair's routine, as <CallRoutinesLow>.
CallRoutinesHigh = $FF0805

;; SetInBuffer and SetOutBuffer, an even and an odd code: a program's buffer for a queue, which starts empty. The code
;; in `CallRoutinesLow` for GetInBuffer and GetOutBuffer is <BufferCall::Get>.
;; In: carry = set for the output's
;; In: X = the port's page
;; Entry:
;;   Get = gives the buffer's address and length, and changes nothing
BufferCall = $FF0812

.scope BufferCall

;; Reads them.
Get = $FF0819

.endscope


;; Empties a queue.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: Y = the queue's place from <QueueBuffer>
;; Uses: A
EmptyQueue = $FF0837

;; FlushInQueue and FlushOutQueue.
;; In: carry = set for the output's
;; In: X = the port's page
FlushCall = $FF084D

;; InQStatus and OutQStatus: the characters in the input queue or the room in the output's, and the ticks since the
;; last character came.
;; In: carry = set for the output's
;; In: X = the port's page
QueueStatusCall = $FF0853

;; GetIntInfo and SetIntInfo: the kinds of interrupt that have come for the program's completion routine, or those that
;; it wants to hear of, and that routine's address.
;;
;; For kinds that are changes of the line's inputs, SetIntInfo means to have the chip interrupt for them. But it pulls
;; them into the data bank, so the chip's register is written in that bank, where the chip is only by chance.
;; In: carry = set for SetIntInfo
;; In: X = the port's page
;; In: Y = the port's chip
InterruptCall = $FF087A

;; The ports' interrupt handler. <EnableInterrupts> points <SerialVector> at it.
;;
;; It looks at both ports again after each thing it does, until neither has an interrupt left, and then calls the
;; completion routines for the kinds of interrupt that programs asked for.
;; In: P = native mode with 8-bit registers
;; In: DBR = $E1
;; Out: carry = clear when it dealt with the interrupt, set when the port has no buffers and the program should
;; Uses: A, X, Y
PortInterrupt = $FF08C8

;; Turns a port's interrupts on, unless the network has it.
;; In: X = the port's page
;; Uses: A, X, Y
EnableInterrupts = $FF09C6

;; Stops the other end's sending, or lets it go on, with the handshake output and with XOFF or XON, whichever the
;; modes ask for.
;; In: X = the port's page
;; In: Y = the port's chip
;; In: carry = set to stop it
;; Uses: A
ControlInput = $FF0A2C

;; Goes to a port's recharge routine, whose address it takes from the end: <SendQueueCall> says what is wrong with it.
;; In: X = the port's page
;; Out: X, Y = how many characters the routine put in the buffer, 0 for no more
CallRecharge = $FF0A77

;; Has the program put more characters in the output buffer, for printing in the background.
;; In: X = the port's page
;; Out: zero = set when there are no more, and the printing has ended
;; Keeps: X, Y
;; Uses: A
Recharge = $FF0A93

;; Takes a character from the output queue of the port that the network has, which its firmware prints.
;; Out: carry = set when there is one, A = the character
;; Uses: X
TakeQueued = $FF0ACA

;; Turns a port's interrupts off, and drops a character that is in the chip.
;; In: X = the port's page
;; Out: Y = the port's chip
;; Uses: A
StopInterrupts = $FF0AE0

;; Puts a character in a queue.
;; In: A = the character
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: carry = set when the queue was full, and does not have it
;; Out: overflow = set when a quarter of the queue or less was free
;; Out: A = the character
;; Keeps: X, Y
PutCharacter = $FF0AF8

;; Takes a character from a queue.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: carry = set when there was one, A = the character
;; Out: overflow = set when the queue was a quarter full or less
;; Keeps: X, Y
TakeCharacter = $FF0B42

;; Exchanges $00-$03 in zero page with a queue's address. A second call puts both back.
;; In: Y = the queue's place from <QueueBuffer>, 16-bit registers, data bank $E1
;; Keeps: X, Y
;; Uses: A
SwapPointer = $FF0B84

;; Counts the characters in a queue.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: A = the count, 16-bit registers, data bank $E1
;; Out: Y = the queue's place from <QueueBuffer>
;; Out: zero = set when it is empty
CountQueued = $FF0B9D

;; Counts a queue's free places, but for the one that stays free.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: A = the count, 16-bit registers, data bank $E1
;; Out: Y = the queue's place from <QueueBuffer>
;; Out: zero = set when it is full
CountFree = $FF0BB3

;; Gives a port its buffers, unless it has them, and empties both queues.
;; In: X = the port's page
;; Keeps: X
;; Uses: A, Y
PrepareQueues = $FF0BBE

;; Finds a queue's record.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: Y = the record's place from <QueueBuffer>
;; Keeps: A
FindQueue = $FF0C1A

;; Starts a port as the Control Panel sets it.
;; In: X = the port's page
;; In: ExpansionRomSlot = the same
;; Keeps: X
;; Uses: A, Y
StartPort = $FF0C2A

;; Reads one of the port's settings from the Control Panel's.
;; In: X = the setting, from the port's first
;; In: ExpansionRomSlot = the port's page
;; Out: A = its value, zero = set for 0
ReadSetting = $FF0CEF

;; Reads the Control Panel's baud rate, and keeps it for the port.
;; In: Y = the port's chip
;; Out: A = the rate, 1-15
;; Out: X = the port's chip
;; Entry:
;;   Store = keeps the rate in A
ReadBaudSetting = $FF0CFF

.scope ReadBaudSetting

;; Keeps the rate.
Store = $FF0D05

.endscope


;; Register 3 for the four sizes of a character: 5, 6, 7 and 8 bits.
ReceiveBits = $FF0D0B

;; The bits of <LineModes> for the port's settings from <PORT_SETTING_KIND> on, 0 for a setting that is not one. Line
;; feeds that are left out have the bit clear: <StartPort> turns that one over.
SettingModes = $FF0D0F

;; The line's length for its setting's values.
LineLengths = $FF0D1B

;; Sets the serial chip's register 9, unless the network has the port.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
ResetMaster = $FF0D20

;; Gives the serial chip the port's registers, unless the network has it. Its interrupts are off afterwards.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
ProgramPort = $FF0D30

;; What <ResetMaster> writes for channel B and channel A.
MasterValues = $FF0DB3

;; Turns the port's interrupts off, unless the network has it.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
DisableInterrupts = $FF0DB5

;; Writes a register of the port's channel, with interrupts off between its number and its value.
;; In: A = the value
;; In: X = the register
;; In: Y = the port's chip
;; Keeps: X, Y, P
WriteRegister = $FF0DC3

;; Reads a register of the port's channel, with interrupts off between its number and its value.
;; In: A = the register
;; In: Y = the port's chip
;; Out: A = the value, negative and zero = its flags
;; Keeps: X, Y, carry
ReadRegister = $FF0DD0

;; Reads a character that a look at the port found, and keeps it for the next one who reads, when XON and XOFF are on.
;; In: X = the port's page
;; In: Y = the port's chip
;; Out: carry = set when there is one
;; Uses: A, Y
;; Entry:
;;   Keep = keeps the character in A
LookAtReceived = $FF0DDC

.scope LookAtReceived

;; Keeps the character.
Keep = $FF0DED

.endscope


;; SendQueue: prints the characters that a program put in the output buffer, in the background. The list has their
;; count, and the address of a recharge routine for more.
;;
;; The firmware goes to the address with its first and last bytes exchanged: <CallRecharge> takes 1 from the byte at 8
;; of the list, which is the bank, and uses it as the low byte.
;; In: X = the port's page
SendQueueCall = $FF0DFA

;; GetPortStat: register 0 in the low byte of the port's status, and in the high one register 3, the chip's pending
;; interrupts, which only the printer port's channel gives.
;; In: carry = set for the odd code, which is no call
;; In: Y = the port's chip
PortStatusCall = $FF0E68

;; GetSCC and SetSCC: a register of the port's channel.
;; In: carry = set for SetSCC
;; In: Y = the port's chip
ChipRegisterCall = $FF0E78

;; GetDTR and SetDTR: the handshake output, in bit 7. GetDTR gives the rest of register 5 as well, and SetDTR adds the
;; value's other bits to it.
;; In: carry = set for SetDTR
;; In: Y = the port's chip
;; Entry:
;;   WriteChip = writes A to the register in X, and ends the call
;;   ReturnWord = ends the call with A as a word
;;   ReturnTwoBytes = ends it with A and X as a word
;;   Done = ends it
HandshakeCall = $FF0E8E

.scope HandshakeCall

;; Writes a register.
WriteChip = $FF0EA3

;; Gives a byte, with 0 above it.
ReturnWord = $FF0EA8

;; Gives two bytes.
ReturnTwoBytes = $FF0EAA

;; Ends the call without an error.
Done = $FF0EB2

.endscope


;; The low bytes of the baud rate generator's count for each <BaudRate>: 0 for none, then 50, 75, 110, 134.5, 150, 300,
;; 600, 1200, 1800, 2400, 3600, 4800, 7200, 9600 and 19,200 baud.
BaudCountsLow = $FF0EB5

;; The high bytes, as <BaudCountsLow>.
BaudCountsHigh = $FF0EC5

;; BASIC's entry: calls <SerialBasicVector>, or for AppleTalk's port <NetworkBasicVector>.
;; In: X = the port's page
;; Keeps: A, X, Y, carry, overflow
ChooseBasic = $FF0ED5

;; Pascal's entry: calls <SerialPascalVector>, or for AppleTalk's port <NetworkPascalVector>.
;; In: X = the port's page
;; Keeps: A, X, Y, carry, overflow
ChoosePascal = $FF0EE5

;; The extended interface's entry. It does not look whose the port is, so its calls go to the serial chip.
ChooseExtended = $FF0EF5

;; Finds whose a port is, from the Control Panel's setting of its connection.
;; In: X = the port's page
;; Out: carry = set when it is AppleTalk's; its <NetworkFlag> is negative then
;; Keeps: A, X, Y
ChoosePort = $FF0EF9

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as
;; <Apple2gsMonitor:DispatchFunction>.
SetFirmwareVectors = $FF7600

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

;; Slot 1's page, the printer port's.
.scope PrinterSlot

;; `PR#`'s and `IN#`'s entry: starts the port, connects BASIC to it, and prints or reads.
;;
;; At $Cn00.
;; In: A = the character to print, or the one under the cursor
;; Out: A = the character
;; Keeps: X, Y
InitializeEntry = $FFC100

;; BASIC's input entry. Its sec, and <OutputEntry>'s clc, tell programs that the card has Pascal's entries.
;;
;; At $Cn05.
;; In: A = the character under the cursor
;; Out: A = the character read
;; Keeps: X, Y
InputEntry = $FFC105

;; BASIC's output entry.
;;
;; At $Cn07.
;; In: A = the character to print
;; Keeps: A, X, Y
OutputEntry = $FFC107

;; Pascal's entry that starts the port.
;; In: X = the page
;; In: Y = the slot times 16
;; Out: X = 0
PascalInitialize = $FFC147

;; Pascal's entry that waits for a character.
;; In: X = the page
;; In: Y = the slot times 16
;; Out: A = the character, X = 0
PascalRead = $FFC148

;; Pascal's entry that sends a character.
;; In: A = the character
;; In: X = the page
;; In: Y = the slot times 16
;; Out: X = 0
PascalWrite = $FFC149

;; Pascal's entry that says whether the port can send, or has a character. <PascalPort> has the entries' work.
;; In: A = 0 to send, 1 to receive
;; In: X = the page
;; In: Y = the slot times 16
;; Out: carry = set for yes
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for another A
PascalStatus = $FFC14A

;; Goes to native mode with 8-bit registers, the fast speed and main memory, and says that the port is the chip's.
;; In: S = the stack, with two bytes under the return address for the speed and the state
;; Keeps: A, X, Y, carry, overflow
EnterFirmware = $FFC156

;; Three letters that nothing in the ROM reads.
Initials = $FFC179

.endscope


;; Reads the serial chip's register 0 for a port, or has the network give the same bits.
;; In: X = the port's page
;; Out: A = the bits
;; Out: Y = the port's chip
ReadStatus = $FFC17C

.scope PrinterNetwork

;; Says that a routine is not to be interrupted by the network's work, through <NetworkEnterVector>.
;;
;; At $Cn96.
HoldNetwork = $FFC196

;; Says that such a routine has ended, through <NetworkLeaveVector>.
;;
;; At $Cn9B.
ReleaseNetwork = $FFC19B

;; Goes to <NetworkRoutine>, with its bank as the data bank. AppleTalk's code calls it far for the routine that a
;; program wants to run when a call has ended.
;;
;; At $CnA0.
;; In: carry = set for emulation mode
;; In: NetworkRoutine = the routine's address and bank
;; In: D = 0
;; Entry:
;;   Native = stays in native mode
CallNetworkRoutine = $FFC1A0

.endscope

.scope PrinterNetwork continued
.scope CallNetworkRoutine

;; The processor is in the mode that the routine gets.
Native = $FFC1A1

.endscope
.endscope

.scope PrinterNetwork continued

;; A routine for the end of a call that does nothing but go back to native mode.
;;
;; At $CnA8.
EmptyNetworkRoutine = $FFC1A8

;; What <NetworkPascalVector> goes to in ROM 00 and ROM 01 without the network's code. ROM 03's start sets that too, and
;; then copies its table of jumps over it.
;;
;; At $CnAB.
;; Out: X = $FF
NoNetworkPascal = $FFC1AB

;; Calls <NetworkRunVector> from emulation mode, and goes on at <NetworkContinuation> when it returns with V set.
;;
;; At $CnAE.
RunNetwork = $FFC1AE

;; Goes to the serial firmware for BASIC. Nothing in the ROM calls it.
;;
;; At $CnD8.
ToSerialBasic = $FFC1D8

;; Goes to the serial firmware for Pascal. Nothing in the ROM calls it.
;;
;; At $CnDC.
ToSerialPascal = $FFC1DC

;; Starts the machine from the network, for the Monitor's <Apple2gsMonitor:Startup>.
;;
;; At $CnE0.
StartFromNetwork = $FFC1E0

.endscope

;; Slot 2's page, the modem port's.
.scope ModemSlot

;; `PR#`'s and `IN#`'s entry: starts the port, connects BASIC to it, and prints or reads.
;;
;; At $Cn00.
;; In: A = the character to print, or the one under the cursor
;; Out: A = the character
;; Keeps: X, Y
InitializeEntry = $FFC200

;; BASIC's input entry. Its sec, and <OutputEntry>'s clc, tell programs that the card has Pascal's entries.
;;
;; At $Cn05.
;; In: A = the character under the cursor
;; Out: A = the character read
;; Keeps: X, Y
InputEntry = $FFC205

;; BASIC's output entry.
;;
;; At $Cn07.
;; In: A = the character to print
;; Keeps: A, X, Y
OutputEntry = $FFC207

;; Pascal's entry that starts the port.
;; In: X = the page
;; In: Y = the slot times 16
;; Out: X = 0
PascalInitialize = $FFC247

;; Pascal's entry that waits for a character.
;; In: X = the page
;; In: Y = the slot times 16
;; Out: A = the character, X = 0
PascalRead = $FFC248

;; Pascal's entry that sends a character.
;; In: A = the character
;; In: X = the page
;; In: Y = the slot times 16
;; Out: X = 0
PascalWrite = $FFC249

;; Pascal's entry that says whether the port can send, or has a character. <PascalPort> has the entries' work.
;; In: A = 0 to send, 1 to receive
;; In: X = the page
;; In: Y = the slot times 16
;; Out: carry = set for yes
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for another A
PascalStatus = $FFC24A

;; Goes to native mode with 8-bit registers, the fast speed and main memory, and says that the port is the chip's.
;; In: S = the stack, with two bytes under the return address for the speed and the state
;; Keeps: A, X, Y, carry, overflow
EnterFirmware = $FFC256

;; Three letters that nothing in the ROM reads.
Initials = $FFC279

.endscope


;; Gives the serial chip the port's registers, and turns the interrupts on again when the port has buffers.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
UpdatePort = $FFC27C

.scope ModemNetwork

;; Says that a routine is not to be interrupted by the network's work, through <NetworkEnterVector>.
;;
;; At $Cn96.
HoldNetwork = $FFC296

;; Says that such a routine has ended, through <NetworkLeaveVector>.
;;
;; At $Cn9B.
ReleaseNetwork = $FFC29B

;; Goes to <NetworkRoutine>, with its bank as the data bank. AppleTalk's code calls it far for the routine that a
;; program wants to run when a call has ended.
;;
;; At $CnA0.
;; In: carry = set for emulation mode
;; In: NetworkRoutine = the routine's address and bank
;; In: D = 0
;; Entry:
;;   Native = stays in native mode
CallNetworkRoutine = $FFC2A0

.endscope

.scope ModemNetwork continued
.scope CallNetworkRoutine

;; The processor is in the mode that the routine gets.
Native = $FFC2A1

.endscope
.endscope

.scope ModemNetwork continued

;; A routine for the end of a call that does nothing but go back to native mode.
;;
;; At $CnA8.
EmptyNetworkRoutine = $FFC2A8

;; What <NetworkPascalVector> goes to in ROM 00 and ROM 01 without the network's code. ROM 03's start sets that too, and
;; then copies its table of jumps over it.
;;
;; At $CnAB.
;; Out: X = $FF
NoNetworkPascal = $FFC2AB

;; Calls <NetworkRunVector> from emulation mode, and goes on at <NetworkContinuation> when it returns with V set.
;;
;; At $CnAE.
RunNetwork = $FFC2AE

;; Goes to the serial firmware for BASIC. Nothing in the ROM calls it.
;;
;; At $CnD8.
ToSerialBasic = $FFC2D8

;; Goes to the serial firmware for Pascal. Nothing in the ROM calls it.
;;
;; At $CnDC.
ToSerialPascal = $FFC2DC

;; Starts the machine from the network, for the Monitor's <Apple2gsMonitor:Startup>.
;;
;; At $CnE0.
StartFromNetwork = $FFC2E0

.endscope


;; Inherit: <Apple2gsFirmware:ArrowKeys>
ArrowKeys = $FFC3FA

;; Where the bytes of <MouseSignature> are in a mouse card's ROM.
MouseSignatureOffsets = $FFFB67

;; The bytes that a mouse card's ROM has at <MouseSignatureOffsets>.
MouseSignature = $FFFB6B

