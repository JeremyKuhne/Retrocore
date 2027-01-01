; rom: $C400-$C7FF sha256=86649dd8e50d052ffb808d817a9bf31c4c049adec70ce6feba720c85c08b0bfd
; bank: $FF
; data: $C402-$C404
; data: $C406-$C406
; data: $C40B-$C41F
; data: $C4EF-$C4FF
; data: $C59B-$C5FF
; data: $C653-$C655
; data: $C6FE-$C795
; data: $C7C5-$C7D7
; data: $C7E0-$C7FF
;; The names of the Apple IIgs's Slots, ROM 03, $C400-$C7FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; The command that writes the lowest byte of the clock's seconds.
CLOCK_COMMAND_SECONDS = 1

;; The bit of <MouseStatus> for button 1 down at the read before.
MOUSE_WAS_BUTTON_1 = 1

;; Inherit: <Apple2gsFirmware:MODE_PASCAL10>
MODE_PASCAL10 = 2

;; Pascal's error for a call that a device does not have.
PASCAL_BAD_MODE = 3

;; The serial chip's register 3 when read: the interrupts of both channels.
SCC_INTERRUPT_PENDING = 3

;; The tasks the queue has room for.
MAXIMUM_TASKS = 4

;; Inherit: <Apple2gsFirmware:MODE_INVERSE>
MODE_INVERSE = 4

;; What <SmartPortTries> starts as.
SMARTPORT_TRIES = 4

;; The bit of <SpeedRegister> that makes the machine slow while slot 6's motor is on.
SPEED_SLOT_6_MOTOR = 4

;; The bit of <StateRegister> for the language card's bank at $D000: set for bank 2.
STATE_LANGUAGE_CARD_BANK = 4

;; The bytes of a task in the queue: its address, and one more.
TASK_SIZE = 4

;; The bit of <VgcInterrupts> that turns the clock's interrupt on.
VGC_SECOND_ENABLE = 4

;; The first <MicroVersion> of the machine with 1 MB on its board.
MICRO_VERSION_1_MB = 6

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; The serial chip's register 11 when written: where its clocks come from.
SCC_CLOCK_CONTROL = 11

;; The bits of <MouseStatus> for the interrupts: the vertical blanking's, a button's and a movement's.
MOUSE_INTERRUPTS = 14

;; The bits of the mouse's mode: on, and an interrupt for a movement, a button, and the vertical blanking.
MOUSE_MODES = 15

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

;; The bit of <SpeedRegister> that is set when the power comes on.
SPEED_POWER_ON = 64

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; The bit of <VgcInterrupts> for the clock's second.
VGC_SECOND = 64

;; The opcode of mvn.
MVN_OPCODE = 84

;; The nibbles of low bits in a data field.
LOW_BITS_SIZE = 86

;; The opcode of a jmp to a 24-bit address, which each vector in bank $E1 is.
JML_OPCODE = 92

;; The opcode of rtl.
RTL_OPCODE = 107

;; The bit of <AccessoryFlags> set once the "#" command has asked for them.
ACCESSORIES_WANTED = 128

;; The bit of <AdbData> for the response to a command.
ADB_RESPONSE = 128

;; The bit of <SmartPortCallKind> for a call in ProDOS's page zero, not after the JSR. A start makes such a call too.
CALL_PRODOS = 128

;; The bit that makes a command read.
CLOCK_COMMAND_READ = 128

;; The bit of <ClockControl> that starts a transfer, and stays set until it ends.
CLOCK_START = 128

;; The bit of <SmartPortSlot::CommandCounts> for a command that sends data to the device.
COMMAND_SENDS = 128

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

;; The third nibble of an address field's prologue.
ADDRESS_MARK = 150

;; Inherit: <Apple2gsMonitor:SOFT_ENTRY_CHECK>
SOFT_ENTRY_CHECK = 165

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

;; The Toolbox's `SaveScrn`, in the Desk Manager: saves the text screen.
TOOL_SAVE_SCREEN = 2309

;; The Toolbox's `ReadTimeHex`, in the Miscellaneous Tool Set: gives the date and time in eight bytes.
TOOL_READ_TIME = 3331

;; The Toolbox's `InstallCDA`, in the Desk Manager: adds a classic desk accessory.
TOOL_INSTALL_CDA = 3845

;; The signature of a heartbeat task, in its fourth word.
HEARTBEAT_SIGNATURE = 42330

;; The bits that `GetChecksum` turns over for <SettingsChecksumCheck>.
CHECKSUM_MASK = 43690

;; The bank that the functions run in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; Inherit: <Apple2gsFirmware:LOC1>
LOC1 = $01

;; The searches for a field that are left: it starts at 0, and the boot gives up when the 256th makes it 0 again. Each
;; looks at up to 255 nibbles that do not start a field, and the first, from <StartDisk525>'s Y, at up to 126.
SearchesLeft = $03

;; The address of the character that <Apple2gsFunctions:PrintMessage> prints, two bytes; the third is the bank.
MessageAddress = $06

;; Inherit: <Apple2gsFirmware:CV>
CV = $25

;; The pointer to the page the sector goes to, low byte first. It goes on by a page after each sector.
BufferPointer = $26

;; The slot times 16, for the switches' addresses.
SlotTimes16 = $2B

;; The first nibble of a byte in the address field, or the count of nibbles left in the data field.
Scratch = $3C

;; The sector to read. It goes on by 1 after each.
Sector = $3D

;; The track in the address field just read.
FoundTrack = $40

;; The track the sector must be on: 0, until the boot sector changes it.
Track = $41

;; The slot times 16 again, for the boot sector.
BootSlotTimes16 = $4F

;; The routine that a page's `CallNetworkRoutine` goes to, with its bank.
NetworkRoutine = $84

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; The number that `WriteDigits` writes, high byte first, after the line in <InputBuffer>.
LineNumberHigh = $0220

;; The low byte of the number at <LineNumberHigh>.
LineNumberLow = $0221

;; The six bits of each nibble, indexed by the nibble: only from $96, at $036C.
ReadTranslate = $02D6

;; 86 values that have the two low bits of three bytes each.
LowBits = $0300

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

;; The mouse's mode, <MouseMode> for slot 4. Bits 7 and 6 are <MouseLimitsX>'s.
MouseSlotMode = $07FC

;; The processor's status at the start, in slot 6's screen hole.
StartStatus = $07FE

;; Where the boot sector goes. Its first byte is the count of sectors to read, and its code follows.
BootSector = $0800

;; Inherit: <Apple2gsSmartPort:StartDiskPort>
StartDiskPort = $5600

;; Inherit: <Apple2gsSelfTest:SelfTest>
SelfTest = $6400

;; Inherit: <Apple2gsFunctions:MouseCall>
MouseCall = $7708

;; The register that sets color or monochrome: bit 7 set for monochrome.
MonochromeSelect = $C021

;; The text's color in bits 7-4, and its background's in bits 3-0.
TextColors = $C022

;; The video chip's interrupts: bit 7 set for any, bit 6 for the clock's second, bit 5 for the scan line and bit 4 for
;; the external one. Bits 2-0 turn the three on, in the same order.
VgcInterrupts = $C023

;; The mouse's data register: X's movement and button 1, then Y's movement and button 0.
MouseData = $C024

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

;; Turns stepper phase 0 off; Phase0Off + n * 2 turns phase n off (n = 0-3).
;;
;; The head moves when the phase next to the one that holds it is turned on and the old one off, half a track at a
;; time: DOS's seek routine (<Dos33:DiskII::MoveHead>) steps it so, and the boot ROM (<Boot16:Boot>) drives it out to
;; track 0 this way.
;; See: <Phase0On>, <Dos33:DiskII::MoveHead>, <Boot16:Boot>
;; Also: PHASEOFF (DOS33, DOS31)
Phase0Off = $C080

;; Inherit: <Apple2gsFunctions:PrintMessage>
PrintMessage = $C080

;; Turns stepper phase 0 on; Phase0On + n * 2 turns phase n on (n = 0-3).
;; See: <Phase0Off>
;; Also: PHASEON (DOS33, DOS31)
Phase0On = $C081

;; Turns stepper phase 1 off.
Phase1Off = $C082

;; Turns stepper phase 1 on.
Phase1On = $C083

;; Turns stepper phase 2 off.
Phase2Off = $C084

;; Turns stepper phase 2 on.
Phase2On = $C085

;; <PrintMessage> for a number of 16 bits. The registers have 16 bits before it and 8 after it.
PrintMessage16 = $C085

;; Turns stepper phase 3 off.
Phase3Off = $C086

;; Turns stepper phase 3 on.
Phase3On = $C087

;; Turns off the motor of the card's selected drive.
;;
;; The Disk II keeps the motor running for about a second after this, so a call that follows soon finds it still
;; turning.
;; See: <MotorOn>
;; Also: MOTOROFF (DOS33)
MotorOff = $C088

;; Turns on the motor of the card's selected drive: <SelectDrive1> and <SelectDrive2> choose which.
;;
;; A motor that was off takes a moment to come up to speed, which <Dos33:Rwts> waits for (<Dos33:MotorTime>).
;; See: <MotorOff>, <SelectDrive1>, <SelectDrive2>, <Dos33:Rwts>
;; Also: MOTORON (DOS33)
MotorOn = $C089

;; Selects drive 1 of the card; while the motor is on (<MotorOn>), the selected drive runs.
;; See: <SelectDrive2>
;; Also: DRV1EN (DOS33)
SelectDrive1 = $C08A

;; Selects drive 2 of the card.
;; See: <SelectDrive1>
;; Also: DRV2EN (DOS33)
SelectDrive2 = $C08B

;; Turns Q6 off and returns the data latch: in read mode, the nibble being read.
;;
;; With Q6 and Q7 off, the controller shifts bits from the disk into the latch, and a nibble is complete when bit 7
;; is set, so a reader reads it until bit 7 is 1. In write mode, Q6 off shifts the loaded nibble out to the disk. A
;; stopped disk leaves the latch unchanged, which RWTS reads to tell whether a drive is turning.
;; See: <LoadLatch>, <ReadMode>, <WriteMode>
;; Also: Q6L (DOS33, DOS31)
DataLatch = $C08C

;; Turns Q6 on: load mode in write mode, or sense write protect in read mode.
;;
;; In write mode, storing a nibble here loads it into the latch for the controller to write. In read mode, with Q6
;; on, reading <ReadMode> returns the write-protect switch in bit 7.
;; See: <DataLatch>, <ReadMode>, <WriteMode>
;; Also: Q6H (DOS33, DOS31)
LoadLatch = $C08D

;; Turns Q7 off: read mode.
;;
;; With Q6 off as well, the controller reads nibbles into the latch at <DataLatch>. With Q6 on, it returns the
;; write-protect switch in bit 7.
;; See: <WriteMode>, <DataLatch>, <LoadLatch>
;; Also: Q7L (DOS33, DOS31)
ReadMode = $C08E

;; Turns Q7 on: write mode.
;;
;; With Q6 on as well, the value stored is loaded into the latch; then each read of <DataLatch> shifts it out to the
;; disk, one bit every 4 cycles.
;; See: <ReadMode>, <LoadLatch>, <DataLatch>
;; Also: Q7H (DOS33, DOS31)
WriteMode = $C08F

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

;; Inherit: <Apple2gsMonitor:Startup::PowerUp::NextSlot>
StartNextSlot = $FABA

;; Inherit: <Apple2gsMonitor:SetText>
SetText = $FB39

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

;; The Miscellaneous Tools' position of the mouse, X's word and then Y's.
MouseToolX = $E10190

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

;; The Miscellaneous Tools' copy of <MouseStatus>.
MouseToolStatus = $E10196

;; Inherit: <MouseStatus>
ToolMouseStatus = $E10196

;; The Miscellaneous Tools' copy of <MouseSlotMode>.
MouseToolMode = $E10197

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

;; How many readings `ReadTime` has started.
ClockReadings = $E103E0

;; The clock's time, the seconds since the start of 1904 in four bytes, lowest first.
ClockTime = $E103E1

;; The time for `WriteTime` to set, as <ClockTime> has it.
ClockNewTime = $E103E5

;; Inherit: <Apple2gsSmartPort:SmartPortCallKind>
SmartPortCallKind = $E10FB0

;; Inherit: <Apple2gsSmartPort:DiskError>
DiskError = $E10FB1

;; Inherit: <Apple2gsSmartPort:SmartPortTries>
SmartPortTries = $E10FCB

;; Inherit: <Apple2gsSmartPort:SmartPortSpeed>
SmartPortSpeed = $E10FCC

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

;; The memory for the list of the call that starts from the network.
NetworkStartList = $E11100

;; A byte that `PowerUp` clears when the Toolbox fails to start.
ToolsLoadedFlag = $E115FF

;; The sound volume for the Toolbox, in bits 7-4.
ToolVolume = $E11DB0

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

;; Inherit: <Apple2gsSerial:SerialEntries::Pascal>
SerialPascal = $FF0003

;; The jump to <Apple2gsSmartPort:SmartPortCall>.
;; See: <Apple2gsSmartPort:CallSmartPort>
SmartPortCall = $FF5606

;; Inherit: <Apple2gsSmartPort:StartDisk525>
StartDisk525 = $FF5609

;; Inherit: <Apple2gsSmartPort:ShowNoDisk>
ShowNoDisk = $FF5671

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as
;; <Apple2gsMonitor:DispatchFunction>.
SetFirmwareVectors = $FF7600

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

;; Inherit: <Apple2gsFirmware:ArrowKeys>
ArrowKeys = $FFC3FA

;; Slot 4's ROM page ($C400-$C4FF): the entries of the mouse firmware, whose work is in <Apple2gsFunctions:MouseCall>.
;;
;; A program finds a call's routine from the byte at $C412 to $C419, its offset in the page, and calls it in emulation
;; mode. It need not have X and Y as Apple's mouse card wants them.
.scope MouseSlot

;; `PR#4`'s and `IN#4`'s entry.
;;
;; At $C400.
;; In: A = the character to print, or the one under the cursor
;; Out: A, X = as <Apple2gsFunctions:MouseBasic> has them
;; Keeps: Y
InitializeEntry = $FFC400

;; BASIC's input entry. Its sec, and <OutputEntry>'s clc, tell programs that the page has Pascal's entries.
;;
;; At $C405.
;; In: A = the character under the cursor
;; Out: A = <KEY_RETURN>, X = the line's length
;; Keeps: Y
InputEntry = $FFC405

;; BASIC's output entry.
;;
;; At $C407.
;; In: A = the character to print
;; Keeps: A, X, Y
OutputEntry = $FFC407

;; Pascal's table: its signature, the kind of device, its entries for init, read, write and status, and 0 for the
;; optional entries.
PascalTable = $FFC40B

;; The offsets of the mouse's calls: SETMOUSE, SERVEMOUSE, READMOUSE, CLEARMOUSE, POSMOUSE, CLAMPMOUSE, HOMEMOUSE and
;; INITMOUSE; then six that Apple's mouse card has and this page does not: DIAGMOUSE, COPYRIGHT, TIMEDATA, SETVBLCNTS,
;; OPTMOUSE and STARTTIMER.
CallTable = $FFC412

;; Calls the firmware for BASIC.
;; In: A = the character
;; In: carry = clear for output, set for input
;; Keeps: Y
BasicEntry = $FFC420

;; SERVEMOUSE: says whether the mouse has interrupted, and puts its interrupts in <MouseStatus>.
;;
;; The interrupt handler has read and cleared the vertical blanking's flag, so its copy counts. For the mouse's own
;; interrupt it sets all three bits, not only the one that interrupted.
;; Out: carry = clear for the mouse, set for another interrupt
;; Out: MouseStatus = the interrupts in <MOUSE_INTERRUPTS>
ServeMouse = $FFC429

;; SETMOUSE: turns the mouse on or off, and its interrupts, through the Miscellaneous Tools.
;; In: A = the mode, <MOUSE_MODES>
;; Out: carry = set for a wrong mode, with A as it was
SetMouse = $FFC460

;; Pascal's entries, which the page does not have.
;; Out: X = <PASCAL_BAD_MODE>, carry = set
;; Entry:
;;   Fail = only sets the carry
PascalEntry = $FFC472

.endscope

.scope MouseSlot continued
.scope PascalEntry

Fail = $FFC474

.endscope
.endscope

.scope MouseSlot continued

;; INITMOUSE: makes the limits 0 to 1023, and clears the position and the status. The mode stays.
;; Out: carry = clear
InitMouse = $FFC476

;; CLEARMOUSE: makes the position 0, and clears the status. It falls into <DropMovement>.
;; Out: carry = clear
ClearMouse = $FFC47B

;; Leaves out the movement that waits. For POSMOUSE that is all: the program has stored the position itself.
;; Out: carry = clear
;; Entry:
;;   Success = only clears the carry, for the calls that do nothing
DropMovement = $FFC499

.endscope

.scope MouseSlot continued
.scope DropMovement

Success = $FFC49F

.endscope
.endscope

.scope MouseSlot continued

;; CLAMPMOUSE: takes an axis's new limits, and then reads the mouse.
;; In: A = 0 for X, 1 for Y
;; In: ClampLow/ClampLowHigh = the low limit, ClampHigh/ClampHighHigh = the high one
;; Out: carry = clear
ClampMouse = $FFC4A1

;; READMOUSE: adds the mouse's movement to the position, and keeps the buttons' state.
;; Out: carry = clear
ReadMouse = $FFC4A6

;; Calls <Apple2gsFunctions:MouseCall> in native mode at the fast speed.
;; In: X = the call
;; In: A, Y, carry = what the call takes
;; Out: A, X, Y, carry = what it returns
CallFirmware = $FFC4A8

;; Reads the mouse's two bytes. When Y's byte is next, or X's is alone, it reads one and gives up, so that the next read
;; starts with X's.
;; Out: X = the first byte, X's movement and button 1; Y = the second, Y's movement and button 0
;; Out: carry = set when there is no new data
ReadMouseData = $FFC4C6

;; HOMEMOUSE: moves the mouse to its low limits.
;; Out: carry = clear
HomeMouse = $FFC4E0

.endscope


;; What the vector at $E10098 jumps to in bank $FF: <PrintMessage>.
PrintMessage8Far = $FFC4E7

;; What the vector at $E1009C jumps to in bank $FF: <PrintMessage16>.
PrintMessage16Far = $FFC4EB

;; The mouse's signature, which programs look for, and four bytes that nothing in the ROM reads.
MouseCardSignature = $FFC4FB

;; Slot 5's ROM page ($C500-$C5FF): the entries of SmartPort, the start from its first disk, and some of its tables.
.scope SmartPortSlot

;; Starts from the first disk, for `PR#5` and the start of the machine. Its operands are the signature of a disk and of
;; SmartPort: $20, $00, $03 and $00 at $C501, $C503, $C505 and $C507.
;;
;; At $C500.
Start = $FFC500

;; ProDOS's entry: a call with its parameters in page zero.
;;
;; At $C50A.
;; In: $42-$47 = the command, the unit, the buffer's address and the block
;; Out: A = the error, carry = set for one
ProDosEntry = $FFC50A

;; SmartPort's entry: a call whose command and list follow the jsr.
;;
;; At $C50D, 3 bytes after ProDOS's.
;; Out: A = the error, carry = set for one
;; Entry:
;;   SetCaller = with the carry set for ProDOS
SmartPortEntry = $FFC50D

.endscope

.scope SmartPortSlot continued
.scope SmartPortEntry

SetCaller = $FFC50E

.endscope
.endscope

.scope SmartPortSlot continued

;; Runs a call in native mode at the fast speed, and returns to the caller, or starts what was read.
;;
;; The speed register's copy in <SmartPortSpeed> is what it puts back, so the SmartPort code can change it.
;; In: carry = clear for a call, set to start from the disk
CallSmartPort = $FFC516

;; Clears the text screen and moves the cursor to its row 10, for the message that no disk starts. The SmartPort code
;; calls it far, in emulation mode in bank $00.
ClearForMessage = $FFC585

;; The count of parameters of each command, from 0 (status) to 12. The last three have no names in Apple's documents.
;; <COMMAND_SENDS> is set for a command that sends data. SmartPort checks the counts for calls to unit 0, itself.
CommandCounts = $FFC59B

;; What clears bit 7 of a group's first byte, by the group's bits.
;; See: <TopBit2>
TopBit1 = $FFC5A8

;; What clears bit 7 of a group's second byte, and of the fifth, for which only three bits are left.
TopBit2 = $FFC5B8

;; What clears bit 7 of a group's third byte and the sixth.
;; See: <TopBit2>
TopBit3 = $FFC5C8

;; What clears bit 7 of a group's fourth byte and the seventh.
;; See: <TopBit2>
TopBit4 = $FFC5D8

;; What starts a packet to a device, last byte first: five bytes that let it find where bytes begin, and $C3.
PacketStart = $FFC5E8

;; What programs and ProDOS look at: that SmartPort takes extended calls (ROM 03 also sets bit 6, which has no meaning
;; in the *Apple IIgs Firmware Reference*), 0 for the size, which a status call gives, ProDOS's status byte, and the
;; entry's offset.
Identification = $FFC5FB

.endscope

;; Slot 6's ROM page ($C600-$C6FF): the start from a 5.25-inch disk.
;;
;; It is the 16-sector Disk II's ROM, Boot16.asm, with its first part in bank $FF, to make place for a limit on its
;; searches: when it finds no sector, it gives up. DOS 3.3 and ProDOS call its <DiskSlot::ReadField::ReadSector> at
;; $C65C.
.scope DiskSlot

;; Starts from the disk, for `PR#6` and the start of the machine. Its operands are the signature of a disk: $20, $00 and
;; $03 at $C601, $C603 and $C605.
;;
;; At $C600.
Start = $FFC600

;; Looks for the sector <Sector> from the start, with all the searches left. Interrupts are off from here on.
Search = $FFC622

;; Looks for the sector's address field, and takes one search off the count: after 255 nibbles that start no field, and
;; also after a field that is another sector's or has an error.
;; Entry:
;;   CountSearch = looks for the field that the carry on the stack says: clear for the address field, set for the data
;;     field
;;   NextField = does so for the carry
SearchAgain = $FFC625

.endscope

.scope DiskSlot continued
.scope SearchAgain

CountSearch = $FFC627

NextField = $FFC628

.endscope
.endscope

.scope DiskSlot continued

;; Turns the motor off and says that no disk starts: it goes on to the next slot when the start of the machine looks at
;; one after another, and to `BASIC` otherwise.
NoDisk = $FFC62E

;; Has bank $00's screens copied to the slow memory again, and lets interrupts as they were at the start.
;; Out: A = <Sector>
RestoreMachine = $FFC645

;; Lets interrupts, if they were at the start.
;; Out: A = <Sector>
RestoreInterrupts = $FFC648

;; Looks for a field's prologue, as the Disk II's ROM does, counting the nibbles that do not start one, and reads the
;; field.
;; In: carry = clear for the address field, set for the data field
;; In: X = <SlotTimes16>
ReadField = $FFC656

.endscope

.scope DiskSlot continued
.scope ReadField

;; DOS 3.3 and ProDOS come here to read the sector <Sector> to <BufferPointer>. X comes from <SlotTimes16>.
;;
;; At $C65C.
ReadSector = $FFC65C

.endscope
.endscope

;; Slot 7's ROM page ($C700-$C7FF): the entries of AppleTalk, which go through jumps in bank $E1 to the network's code.
.scope NetworkSlot

;; Says that a routine is not to be interrupted by the network's work, through <NetworkEnterVector>.
;;
;; At $Cn96.
HoldNetwork = $FFC796

;; Says that such a routine has ended, through <NetworkLeaveVector>.
;;
;; At $Cn9B.
ReleaseNetwork = $FFC79B

;; Goes to <NetworkRoutine>, with its bank as the data bank. AppleTalk's code calls it far for the routine that a
;; program wants to run when a call has ended.
;;
;; At $CnA0.
;; In: carry = set for emulation mode
;; In: NetworkRoutine = the routine's address and bank
;; In: D = 0
;; Entry:
;;   Native = stays in native mode
CallNetworkRoutine = $FFC7A0

.endscope

.scope NetworkSlot continued
.scope CallNetworkRoutine

;; The processor is in the mode that the routine gets.
Native = $FFC7A1

.endscope
.endscope

.scope NetworkSlot continued

;; A routine for the end of a call that does nothing but go back to native mode.
;;
;; At $CnA8.
EmptyNetworkRoutine = $FFC7A8

;; What <NetworkPascalVector> goes to in ROM 00 and ROM 01 without the network's code. ROM 03's start sets that too, and
;; then copies its table of jumps over it.
;;
;; At $CnAB.
;; Out: X = $FF
NoNetworkPascal = $FFC7AB

;; Calls <NetworkRunVector> from emulation mode, and goes on at <NetworkContinuation> when it returns with V set.
;;
;; At $CnAE.
RunNetwork = $FFC7AE

;; Goes to the serial firmware for BASIC. Nothing in the ROM calls it.
;;
;; At $CnD8.
ToSerialBasic = $FFC7D8

;; Goes to the serial firmware for Pascal. Nothing in the ROM calls it.
;;
;; At $CnDC.
ToSerialPascal = $FFC7DC

;; What tells programs that the page is AppleTalk's, and three bytes that nothing in the ROM reads.
Signature = $FFC7F9

.endscope


;; Where the bytes of <MouseSignature> are in a mouse card's ROM.
MouseSignatureOffsets = $FFFB67

;; The bytes that a mouse card's ROM has at <MouseSignatureOffsets>.
MouseSignature = $FFFB6B

