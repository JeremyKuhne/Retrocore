; retrocore: style=strict
;; Names for what the Monitor's functions use outside this source: the routines above it in bank $FF, the firmware
;; lower down, the Toolbox, and the firmware's memory in bank $E1.

; The Apple IIgs's soft switches that the Monitor does not use.

;; The register that sets color or monochrome: bit 7 set for monochrome.
MonochromeSelect = $C021

;; The text's color in bits 7-4, and its background's in bits 3-0.
TextColors = $C022

;; The video chip's interrupts: bit 7 set for any, bit 6 for the clock's second, bit 5 for the scan line and bit 4 for
;; the external one. Bits 2-0 turn the three on, in the same order.
VgcInterrupts = $C023

;; What the ADB microcontroller sent last: the bits of <ADB_RESPONSE> and the names after it.
AdbData = $C026

;; The character set's language in bits 7-5, bit 4 set for 50 Hz, and bit 3 set to use the language.
LanguageSelect = $C02B

;; Clears the clock's interrupt when bit 6 of what is written is clear, and the scan line's by bit 5.
VgcInterruptsOff = $C032

;; The byte to or from the clock chip.
ClockData = $C033

;; The clock chip's transfers in bits 7-5, and the border's color in bits 3-0.
ClockControl = $C034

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

;; Any access clears the interrupts of vertical blanking and the quarter-second timer.
MegaInterruptsOff = $C047

; Bits of these registers.

;; The bit of <VgcInterrupts> that turns the scan line interrupt on.
VGC_SCAN_LINE_ENABLE = %00000010

;; The bit of <VgcInterrupts> for a scan line interrupt.
VGC_SCAN_LINE = %00100000

;; The bit of <VgcInterrupts> that turns the clock's interrupt on.
VGC_SECOND_ENABLE = %00000100

;; The bit of <VgcInterrupts> for the clock's second.
VGC_SECOND = %01000000

;; The bit of <VgcInterrupts> that turns the external interrupt on.
VGC_EXTERNAL_ENABLE = %00000001

;; The bit of <VgcInterrupts> for an external interrupt.
VGC_EXTERNAL = %00010000

;; The bit of <AdbData> for the response to a command.
ADB_RESPONSE = %10000000

;; The bit of <AdbData> for the microcontroller's abort.
ADB_ABORT = %01000000

;; The bit of <AdbData> for Control-Apple-Escape.
ADB_DESK_MANAGER = %00100000

;; The bit of <AdbData> for the flush of the keyboard's buffer.
ADB_FLUSH = %00010000

;; The bit of <AdbData> for a device that asks for service.
ADB_SERVICE_REQUEST = %00001000

;; The bit of <KeyboardMouseStatus> for data from the ADB microcontroller.
ADB_DATA_FULL = %00100000

;; The bit of <KeyboardMouseStatus> for a key.
KEYBOARD_FULL = %00001000

;; The bit of <KeyboardMouseStatus> that turns the keyboard's interrupt on.
KEYBOARD_INTERRUPT = %00000100

;; The bit of <MegaInterruptFlags> and <MegaInterruptEnable> for the quarter-second timer.
QUARTER_SECOND_INTERRUPT = %00010000

;; The bit of <VideoMode> that shows double hi-res in black and white.
VIDEO_DOUBLE_HI_RES_MONO = %00100000

;; The bit of <ClockControl> that starts a transfer, and stays set until it ends.
CLOCK_START = %10000000

;; The bit of <ClockControl> that reads from the chip.
CLOCK_READ = %01000000

;; The bit of <ClockControl> that keeps the chip for another byte.
CLOCK_HOLD = %00100000

;; The first command for the clock's battery-powered memory, with the address's bits 7-5 in its low three bits.
CLOCK_COMMAND_MEMORY = %00111000

;; The command that writes the lowest byte of the clock's seconds.
CLOCK_COMMAND_SECONDS = $01

;; What <CLOCK_COMMAND_SECONDS> goes up by for each byte after the first.
CLOCK_NEXT_SECONDS = 4

;; The bit that makes a command read.
CLOCK_COMMAND_READ = %10000000

;; The bytes of the clock's seconds.
CLOCK_TIME_SIZE = 4

;; The serial chip's register 11 when written: where its clocks come from.
SCC_CLOCK_CONTROL = 11

;; What <ResetDevices> puts in <SCC_CLOCK_CONTROL>: a crystal as the clock, and the chip's baud rate generator for
;; sending and receiving.
SCC_CLOCK_BY_CRYSTAL = %11010010

;; The serial chip's register 3 when read: the interrupts of both channels.
SCC_INTERRUPT_PENDING = 3

;; The bits of <SCC_INTERRUPT_PENDING> for channel B.
SCC_CHANNEL_B_PENDING = %00000111

;; The sound chip's register for its interrupts: bit 7 is clear when an oscillator has one.
SOUND_CHIP_INTERRUPT = $E0

;; The shadow register: a bit for each part of the video memory, set to stop its copy to the slow banks.
ShadowRegister = $C035
.if ROM_VERSION = 3

;; The keys held with the last key that the ADB microcontroller sent.
KeyModifiers = $C025

;; The bit of <KeyModifiers> for the Shift key.
KEY_MODIFIER_SHIFT = %00000001
.endif

; Bits of <StateRegister> and <SpeedRegister>.

;; The bit of <StateRegister> that shows the built-in ROM in $C100-$CFFF.
STATE_INTERNAL_ROM = %00000001

;; The bit of <StateRegister> for the language card's bank at $D000: set for bank 2.
STATE_LANGUAGE_CARD_BANK = %00000100

;; The bit of <StateRegister> for PAGE2.
STATE_PAGE_2 = %01000000

.if ROM_VERSION = 3
;; The bits of the shadow register that an interrupt keeps: hi-res, Super Hi-Res and text page two. Text page one and
;; the I/O space are always shadowed then.
INTERRUPT_SHADOW = %00111110
.else
;; The bits of the shadow register that an interrupt keeps: hi-res and Super Hi-Res. Text page one and the I/O space are
;; always shadowed then.
INTERRUPT_SHADOW = %00011110
.endif

;; The bits of the speed register that an interrupt keeps.
INTERRUPT_SPEED = %10011111

;; The processor's B flag, in the P that an interrupt pushes in emulation mode.
PROCESSOR_BREAK = %00010000

;; The processor's flag that keeps interrupts off.
PROCESSOR_NO_INTERRUPTS = %00000100
.if ROM_VERSION = 3

;; The processor status's x: index registers of 8 bits.
PROCESSOR_SHORT_INDEX = %00010000

;; The bit of <SpeedRegister> that is set when the power comes on.
SPEED_POWER_ON = %01000000

;; The bits of the Q register that <ShadowRegister> takes.
SHADOW_FROM_QUAGMIRE = %01011111

;; The volume in <SoundControl>.
SOUND_VOLUME_BITS = %00001111

;; The border's color in <ClockControl>.
BORDER_COLOR_BITS = %00001111
.endif

; The bank.

;; The bank that the functions run in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000

; Opcodes that the firmware stores.

;; The opcode of a jmp to a 16-bit address.
JMP_OPCODE = $4C

;; The opcode of a jmp to a 24-bit address, which each vector in bank $E1 is.
JML_OPCODE = $5C

;; The opcode of clc.
CLC_OPCODE = $18

;; The opcode of xce.
XCE_OPCODE = $FB

;; The opcode of jsr to a 16-bit address.
JSR_OPCODE = $20

;; The opcode of jsl.
JSL_OPCODE = $22

;; The opcode of bcc.
BCC_OPCODE = $90

;; The opcode of bvc.
BVC_OPCODE = $50

;; The opcode of rtl.
RTL_OPCODE = $6B

;; The opcode of brl.
BRL_OPCODE = $82

;; The opcode of per.
PER_OPCODE = $62

;; The opcode of mvn.
MVN_OPCODE = $54
.if ROM_VERSION = 3

;; The opcode of mvp.
MVP_OPCODE = $44

;; The opcode of rep.
REP_OPCODE = $C2

;; The opcode of sep.
SEP_OPCODE = $E2

;; The bits of an opcode that <BRANCH_OPCODE> is in.
BRANCH_OPCODE_MASK = %00011111

;; What the opcodes of bpl to beq have in <BRANCH_OPCODE_MASK>.
BRANCH_OPCODE = %00010000
.endif

;; The opcode of lda with an immediate operand.
LDA_IMMEDIATE_OPCODE = $A9

;; The opcode of ldx with an immediate operand.
LDX_IMMEDIATE_OPCODE = $A2

;; The opcode of ldy with an immediate operand.
LDY_IMMEDIATE_OPCODE = $A0

; Page three and four of bank $00.

;; Where a disk operating system puts a jump to its warm start.
WarmStartJump = $0003D0

;; AppleSoft's jump for the & statement.
AmpersandJump = $0003F5

;; The mouse card's mode, in the screen hole of its slot: 0 when it is off.
MouseMode = $07F8

;; The first byte of text page two.
TEXT_PAGE_2 = $0800

;; The bytes of a text page.
TEXT_PAGE_SIZE = $0400

; The Monitor's routines, in bank $FF and, for code in emulation mode, bank $00.

;; Inherit: <Apple2gsMonitor:SetFirmwareDataBank>
SetFirmwareDataBank = $F882

;; Inherit: <Apple2gsMonitor:CallFirmware::EmulationReturn>
EmulationReturn = $F8B5

;; Inherit: <Apple2gsMonitor:NativeReturn>
NativeReturn = $F8D4

;; Gets half of a byte: part of <Apple2gsMonitor:LowRes::ReadColor>.
;; In: A = the byte, carry = set for its high nibble, clear for the low one
;; Out: A = the nibble
;; Keeps: X, Y
PickNibble = $F879

;; Inherit: <Apple2gsMonitor:PrintThreeBlanks::XBlanks>
PrintXBlanks = $F94A

;; Jumps through <BreakVector>: the last instruction of <Apple2gsMonitor:Break>.
JumpThroughBreakVector = $00FA56

;; Inherit: <Apple2gsMonitor:CallUserIrq>
CallUserIrq = $00FD3D

;; An rti in bank $00, in the interrupt vectors' code.
InterruptReturn = $00C072

.if ROM_VERSION = 3
;; Puts <SlotRomSettings> in <SlotRomSelect>, and sets the speed register: part of
;; <Apple2gsMonitor:Startup::RestoreSlotsAndSpeed>, after its cli.
RestoreSlotsAndSpeed = $F9E2
.else
;; Puts <SlotRomSettings> in <SlotRomSelect>, and sets the speed register: part of
;; <Apple2gsMonitor:Startup::RestoreSlotsAndSpeed>, after its cli.
RestoreSlotsAndSpeed = $F9E1
.endif

;; The ROM's version, which <Apple2gsMonitor:IdentifyMachine> gives a program in Y.
VersionByte = $FB59

.if ROM_VERSION = 3
;; Inherit: <Apple2gsMonitor:Startup::CheckSlot3Rom>
CheckSlot3Rom = $FA2C
.else
;; Inherit: <Apple2gsMonitor:Startup::CheckSlot3Rom>
CheckSlot3Rom = $FA2B
.endif

;; Inherit: <Apple2gsMonitor:NextInstruction>
GetNextAddress = $F953

;; Adds a signed byte to PC: part of <Apple2gsMonitor:NextInstruction>.
;; In: A = the byte, carry = set for one more
;; Out: A = the sum's low byte, Y = its high byte
AddToPc = $F956

;; Inherit: <Apple2gsMonitor:ToggleTextPage2Copy>
ToggleTextPage2 = $F962

;; Inherit: <Apple2gsMonitor:NextInRangeAndTarget>
NextInRangeAndTarget = $FCB4

;; Inherit: <Apple2gsMonitor:NextInputCharacter>
NextInputCharacter = $FCCA

;; Inherit: <Apple2gsMonitor:GetLineAfterReturn>
GetLineAfterReturn = $FD67

;; Inherit: <Apple2gsMonitor:PrintHexByte>
PrintHexByte = $FDDA

;; Inherit: <Apple2gsMonitor:CharacterOut>
CharacterOut = $FDED

.if ROM_VERSION = 0
;; Inherit: <Apple2gsMonitor:ResetScreenAndHooks>
ResetScreenAndHooks = $FE44
.else
;; Inherit: <Apple2gsMonitor:ResetScreenAndHooks>
ResetScreenAndHooks = $FE43
.endif

.if ROM_VERSION = 0
;; Inherit: <Apple2gsMonitor:Commands::ToggleText>
ToggleText = $FE4F
.elseif ROM_VERSION = 1
;; Inherit: <Apple2gsMonitor:Commands::ToggleText>
ToggleText = $FE4E
.endif

;; Inherit: <Apple2gsMonitor:SetPcFromA1>
SetPcFromA1 = $FE62

;; Inherit: <Apple2gsMonitor:SetNormal>
SetNormal = $FE84

;; Inherit: <Apple2gsMonitor:Commands::GetLineMask>
GetLineMask = $FE75

;; Inherit: <Apple2gsMonitor:EnterMonitor>
EnterMonitor = $FF65

;; Inherit: <Apple2gsMonitor:CommandLine>
CommandLine = $FF69

;; Inherit: <Apple2gsMonitor:CommandLine::KeepRegisters>
KeepRegisters = $FF6C

;; Inherit: <Apple2gsMonitor:RestoreSpeed>
RestoreSpeed = $FFD6

;; Moves the high four bits of A to the low four: part of <Apple2gsMonitor:LowRes::ReadColor>, after its test.
;; In: A = the byte
;; Out: A = its high nibble
HighNibble = $F87B

;; Prints Y and X as an address, and a colon: part of <Apple2gsMonitor:PrintAddress>, after its carriage return.
;; In: Y = the high byte, X = the low byte
PrintAddressYX = $FD99

;; Where the bytes of <MouseSignature> are in a mouse card's ROM.
MouseSignatureOffsets = $FFFB67

;; The bytes that a mouse card's ROM has at <MouseSignatureOffsets>.
MouseSignature = $FFFB6B

;; The bytes of <MouseSignature>.
MOUSE_SIGNATURE_SIZE = 4

; The IIe firmware's page zero, which the IIe's names above leave to it.

;; Inherit: <Apple2gsFirmware:LOC1>
LOC1 = $01

;; Inherit: <Apple2gsFirmware:CV>
CV = $25

; The 80-column firmware's mode.

.scope EightyColumns

;; Inherit: <Apple2gsFirmware:EightyColumns::Mode>
Mode = $04FB

;; Inherit: <Apple2gsFirmware:EightyColumns::LastCursorColumn>
LastCursorColumn = $047B

;; Inherit: <Apple2gsFirmware:EightyColumns::CursorColumn>
CursorColumn = $057B

;; Inherit: <Apple2gsFirmware:EightyColumns::CursorLine>
CursorLine = $05FB

.endscope

;; Inherit: <Apple2gsFirmware:MODE_INACTIVE>
MODE_INACTIVE = $FF

;; Inherit: <Apple2gsFirmware:MODE_PASCAL10>
MODE_PASCAL10 = %00000010

;; Inherit: <Apple2gsFirmware:MODE_INVERSE>
MODE_INVERSE = %00000100

;; Inherit: <Apple2gsFirmware:MODE_CURSOR_OFF>
MODE_CURSOR_OFF = %00010000

;; Inherit: <Apple2gsFirmware:MODE_PASCAL>
MODE_PASCAL = %10000000

;; The character that turns 80 columns off, and leaves the 80-column firmware on.
COLUMNS_40 = $11

; The 80-column firmware's routines, and the byte of slot 3's ROM that starts them.

;; The entry of slot 3, for the built-in firmware or a card.
Slot3Entry = $C300

;; Inherit: <Apple2gsFirmware:CharacterIo::Output>
TextOutput = $C850

;; Inherit: <Apple2gsFirmware:SetSlot3Hooks::Input>
SetFirmwareInput = $C832

;; Inherit: <Apple2gsFirmware:CharacterIo::InputKey>
InputKey = $C854

;; Inherit: <Apple2gsFirmware:RowBase>
RowBase = $CA64

;; Inherit: <Apple2gsFirmware:SyncCursor>
SyncCursor = $C973

;; Inherit: <Apple2gsFirmware:CursorLeft>
CursorLeft = $C99B

;; Inherit: <Apple2gsFirmware:CursorToLineEnd>
CursorToLineEnd = $C9A4

;; Inherit: <Apple2gsFirmware:Control::ScrollUp>
ScrollUp80 = $CB84

;; Inherit: <Apple2gsFirmware:Control::ClearToEndOfWindow>
ClearWindowRest80 = $CC1B

;; Inherit: <Apple2gsFirmware:Control::ClearToEndOfLine>
ClearLineRest80 = $CC40

;; Inherit: <Apple2gsFirmware:Control::HomeAndClear>
HomeAndClear80 = $CC37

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
.if ROM_VERSION = 3

;; Inherit: <Apple2gsFirmware:TakeKeyboardKey>
TakeKeyboardKey = $CF6B
.endif

;; Inherit: <Apple2gsFirmware:ArrowKeys>
ArrowKeys = $FFC3FA

;; The keys of <ArrowKeys>.
ARROW_KEYS = 4

; The rest of the firmware in this bank and the Toolbox's start, by address.

.if ROM_VERSION = 3
;; Adds the Memory Peeker to the classic desk accessories.
InstallMemoryPeeker = $FE0004
.else
;; Adds the Memory Peeker to the classic desk accessories.
InstallMemoryPeeker = $FF1800
.endif

.if ROM_VERSION = 3
;; Makes the AppleTalk network's memory ready at power-up: goes to <Apple2gsAppleTalk:PrepareNetwork>.
PrepareNetwork = $FE000C
.else
;; Makes the AppleTalk network's memory ready at power-up: goes to <Apple2gsAppleTalk:PrepareNetwork>.
PrepareNetwork = $1C00
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSmartPort:StartDiskPort>
StartDiskPort = $5600
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSmartPort:StartDiskPort>
StartDiskPort = $5900
.else
;; Inherit: <Apple2gsSmartPort:StartDiskPort>
StartDiskPort = $6540
.endif

; The firmware right above the functions, and what they use of the rest.

;; Inherit: <Apple2gsFirmware:StartBlink>
StartBlink = $C3EA

.if ROM_VERSION = 0
;; Asks the ADB microcontroller for the character sets and keyboard layouts that it has, for the settings' lists, and
;; gives it the settings.
SendAdbSettings = $85D5
.elseif ROM_VERSION = 1
;; Asks the ADB microcontroller for the character sets and keyboard layouts that it has, for the settings' lists, and
;; gives it the settings.
SendAdbSettings = $85CB
.endif

.if ROM_VERSION = 0
;; Synchronizes with the ADB microcontroller and gives it the settings, or shows a fatal error.
ResetAdb = $850B
.elseif ROM_VERSION = 1
;; Synchronizes with the ADB microcontroller and gives it the settings, or shows a fatal error.
ResetAdb = $84FC
.endif

;; Inherit: <Apple2gsMonitor:SOFT_ENTRY_CHECK>
SOFT_ENTRY_CHECK = $A5

;; What <UserCommandVector> starts as: goes to <UserJump> in emulation mode.
CallUserCommand = $00FE19

;; Starts the Toolbox: it returns with the carry set for an error.
StartTools = $FE0000
.if ROM_VERSION = 3

;; What <Apple2gsFunctions:HandleInterrupt> calls for Control-Open Apple-Escape with the Shift key down.
ShiftedDeskManager = $FE0008

;; Sends the ADB microcontroller a command.
SendMicroCommand = $FE0014

;; Plays a sound for the credits.
PlayCreditsSound = $FE0018

;; Inherit: <Apple2gsSelfTest:SelfTest>
SelfTest = $6400
.endif

; The messages, by number.

;; The message "Check startup device!", after ten blanks.
MESSAGE_CHECK_STARTUP = $03

;; The message "Time= ".
MESSAGE_TIME = $04

;; The message "Step".
MESSAGE_STEP = $05

;; The message "Trace".
MESSAGE_TRACE = $06

;; The message "Cbank (0/1)".
MESSAGE_LANGUAGE_BANK = $07

;; The message "Decimal-> ".
MESSAGE_DECIMAL = $08

;; The message "Hex-> $".
MESSAGE_HEX = $09

;; The message "-> $".
MESSAGE_ARROW = $0A

;; The message "Tool error-> ".
MESSAGE_TOOL_ERROR = $0B

;; The message "Fatal system error-> ", after eight blanks.
MESSAGE_FATAL_ERROR = $0C

.if ROM_VERSION = 3
;; The message "Welcome...Control-Y Return exits", for <VisitMonitor>.
MESSAGE_WELCOME = $F2
.elseif ROM_VERSION = 1
;; The message "Welcome...Control-Y Return exits", for <VisitMonitor>.
MESSAGE_WELCOME = $FD
.endif

.if ROM_VERSION = 0
;; The message with the names of the people who made the firmware and the tools: <FirmwareCredits>.
MESSAGE_CREDITS = $FD

;; The message with the names of the people who made the hardware: <HardwareCredits>.
MESSAGE_HARDWARE_CREDITS = $FE
.elseif ROM_VERSION = 3
;; The message with the names of the people who made the machine: <Credits>.
MESSAGE_CREDITS = $F3

;; The message with the names of the people who made the hardware.
MESSAGE_HARDWARE_CREDITS = $F4
.else
;; The message with the names of the people who made the machine: <Credits>.
MESSAGE_CREDITS = $FE
.endif

.if ROM_VERSION = 3
;; The first message that <Apple2gsFunctions:ShowCopyright> prints, the machine's name.
MESSAGE_STARTUP = $F5
.elseif ROM_VERSION = 1
;; The first message that <Apple2gsFunctions:ShowCopyright> prints, the machine's name.
MESSAGE_STARTUP = $FF
.endif

.if ROM_VERSION = 3
;; The last message that <Apple2gsFunctions:ShowCopyright> prints, before the ROM's version.
MESSAGE_ROM_VERSION = $FA
.elseif ROM_VERSION = 1
;; The last message that <Apple2gsFunctions:ShowCopyright> prints, before the ROM's version.
MESSAGE_ROM_VERSION = $0104
.endif

; The Toolbox's functions.

;; The Toolbox's <TLReset>, in the Tool Locator.
TOOL_RESET_LOCATOR = $0501

;; The Toolbox's <WriteTimeHex>, in the Miscellaneous Tool Set: sets the clock from six bytes.
TOOL_WRITE_TIME = $0E03

;; The Toolbox's <ReadTimeHex>, in the Miscellaneous Tool Set: gives the date and time in eight bytes.
TOOL_READ_TIME = $0D03

;; The Toolbox's <ReadAsciiTime>, in the Miscellaneous Tool Set: writes the date and time as 20 characters.
TOOL_READ_ASCII_TIME = $0F03

;; The Toolbox's TotalMem, in the Memory Manager: the size of all the memory.
TOOL_TOTAL_MEMORY = $1D02

;; The Toolbox's FreeMem, in the Memory Manager: the size of the free memory.
TOOL_FREE_MEMORY = $1B02

;; A function of the RAM disk's tools, tool set 13, that Apple's documents don't have: gives the RAM disk's size.
TOOL_RAM_DISK_SIZE = $0C0D

;; Another function of the RAM disk's tools, which does nothing in this ROM. The Control Panel calls it when Return
;; keeps the RAM disk's settings.
TOOL_RAM_DISK_CHANGED = $0B0D

;; The Toolbox's <SaveScrn>, in the Desk Manager: saves the text screen.
TOOL_SAVE_SCREEN = $0905

;; The Toolbox's <RestScrn>, in the Desk Manager: puts back the text screen that <TOOL_SAVE_SCREEN> saved.
TOOL_RESTORE_SCREEN = $0A05

;; The Toolbox's <InstallCDA>, in the Desk Manager: adds a classic desk accessory.
TOOL_INSTALL_CDA = $0F05

;; The Toolbox's <LongMul>, in the Integer Math Tool Set: the 64-bit product of two longs.
TOOL_LONG_MULTIPLY = $0C0B

;; The Toolbox's <LongDivide>, in the Integer Math Tool Set: the quotient and remainder of two longs.
TOOL_LONG_DIVIDE = $0D0B

;; The Toolbox's <Long2Dec>, in the Integer Math Tool Set: writes a long in decimal.
TOOL_LONG_TO_DEC = $270B

;; The Toolbox's <Dec2Long>, in the Integer Math Tool Set: reads a long in decimal.
TOOL_DEC_TO_LONG = $290B
.if ROM_VERSION = 3

;; The Miscellaneous Tool Set's `ReadMouse`.
TOOL_READ_MOUSE = $1703

;; The Miscellaneous Tool Set's `InitMouse`.
TOOL_INIT_MOUSE = $1803

;; The Miscellaneous Tool Set's `SetMouse`.
TOOL_SET_MOUSE = $1903

;; The Miscellaneous Tool Set's `HomeMouse`.
TOOL_HOME_MOUSE = $1A03

;; The Miscellaneous Tool Set's `ClampMouse`.
TOOL_CLAMP_MOUSE = $1C03
.endif

;; The signature of a heartbeat task, in its fourth word.
HEARTBEAT_SIGNATURE = $A55A

; The vectors in bank $E1, a jump each.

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

;; The bytes of <FlushVector> and <MicroVector>, which <ResetDevices> keeps.
KEPT_VECTOR_BYTES = 8

;; The vector of the clock's second. The Firmware Reference calls it IRQ.1SEC.
SecondVector = $E10054

;; The vector of the video chip's external interrupt. The Firmware Reference calls it IRQ.EXT.
ExternalVector = $E10058

;; The vector of any other interrupt. The Firmware Reference calls it IRQ.OTHER.
OtherVector = $E1005C
.if ROM_VERSION = 3

;; GS/OS's and ProDOS 16's vector: a program calls it with jsl, with the call's number and an address after that.
OperatingSystemVector = $E100A8
.endif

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
WriteSettingsVector = FirmwareVectors

;; The vector to <ApplySettings>.
ApplySettingsVector = $E10094

;; The vector to <Apple2gsFunctions:PrintMessage>, called far.
;; Also: TOPRINTMSG8 (IIGSFR87)
PrintMessageVector = $E10098

;; The first byte after the vectors, which <Apple2gsFunctions:InitVectors> clears up to <MessagePointer>.
FreeVectors = $E100A8

;; The address of the table of messages, three bytes.
;; Also: MSGPOINTER (IIGSFR87)
MessagePointer = $E100C0

;; The offset of the last vector that <Apple2gsFunctions:InitVectors> starts as <Apple2gsFunctions:DefaultVector>.
LAST_DEFAULT_VECTOR = $5C

; The firmware's memory in bank $E1.

;; The Mega II's interrupts that were on when the interrupt handler looked: bits of <MegaInterruptFlags>.
MegaInterruptsSeen = $E100C3

;; What the interrupt handler read from <AdbData>.
AdbDataSeen = $E100C4

;; What the interrupt handler read from <KeyboardMouseStatus>.
AdbStatusSeen = $E100C5

;; The interrupts to call the user's handler for: a bit goes out at the top after each call.
UserInterrupts = $E100C6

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

;; Not 0 when the serial chip interrupted and the network's or the ports' vector left it for the user's handler.
SerialForUser = $E10101

;; The bits of <SCC_INTERRUPT_PENDING> for the port that has the network, 0 for none.
NetworkInterrupts = $E10103

;; The bits of <SCC_INTERRUPT_PENDING> for the ports that the firmware serves.
SerialInterrupts = $E10104

;; The first two bytes that the interrupt handler read from the network's port.
NetworkData = $E10105

; The registers that the interrupt handler saves and restores, in the order of the Monitor's.

;; A, a word, the first of the registers that a BRK saved and <RestoreProgram> takes.
BreakAccumulator = $E10108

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
.if ROM_VERSION = 3

;; The high byte of <EmulationStack>, the stack pointer for the auxiliary stack, from before the interrupt.
KeptSecondStack = $E1011C
.endif

;; The Toolbox's text of the time, for <PrintTime>: over the registers above, so that ROM 00's and ROM 01's <Resume> no
;; longer has the program's stack pointer.
TimeText = BreakAccumulator

; The Monitor's registers, which its commands show and set.

;; A, a word, and after it X and Y.
SavedAccumulator = $E10120
.if ROM_VERSION = 3

;; The X register.
SavedIndexX = $E10122

;; The X register's high byte.
SavedIndexXHigh = $E10123

;; The Y register.
SavedIndexY = $E10124
.endif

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

.if ROM_VERSION = 3
;; d: whether <Apple2gsFunctions:ListInstructions> leaves m and x as they are at a rep or a sep. With 0 it sets them
;; from the operand.
KeepListWidths = $E10133

;; F: the mask for the characters that commands store as text.
TextFilter = $E10134
.else
;; F: the mask for the characters that commands store as text.
TextFilter = $E10133
.endif

.if ROM_VERSION = 3
;; Not 0 while <Apple2gsFunctions:ShowBreak> prints the instruction, for <ReadMemory> to take the program's memory as it
;; was.
ShowingBreak = $E1018F
.else
;; Not 0 while <Apple2gsFunctions:ShowBreak> prints the instruction, for <ReadMemory> to take the program's memory as it
;; was.
ShowingBreak = $E10139
.endif

;; The address that a program starts at, a word.
SavedProgramCounter = $E1013A

;; The firmware's stack pointer while a program that <Go> or <Execute> called runs, a word.
FirmwareStack = $E1013C

;; How many bytes <CallTool> pushes for the function. It is at the address of <FirmwareStack>.
ToolParameterBytes = $E1013C

;; How many bytes the function leaves for <CallTool> to print.
ToolResultBytes = $E1013D

;; The high word of a command's number; <Address2> has the low one.
NumberHigh = $E10140

;; How many digits the last number had.
NumberDigits = $E10142

;; Whether the next `PR#` or `IN#` starts the printer port with the Control Panel's settings: 0 for yes. The serial
;; firmware sets it at `PR#` and `IN#` and clears it with a character. The port's screen clears it, in ROM 00 and ROM 01
;; when Return keeps its settings and in ROM 03 with each change, and <Apple2gsFunctions:ResetMemory> clears it and the
;; next.
PrinterPortFlag = $E10143

;; The modem port's, as <PrinterPortFlag>.
ModemPortFlag = $E10144

;; The high word of the number before a command's character.
FirstNumberHigh = $E10146

;; The bytes from <SavedAccumulator> that <BreakAccumulator> has in the same order: A, X, Y, S, D, P and B.
SAVED_COPIED = SavedProgramBank - SavedAccumulator

; Other memory.

;; The bell's bits, which <BellTone> turns through, a word.
BellBits = $E10169

;; How many times <BellTone> still goes around, a word.
BellCount = $E1016B

;; The bell's pitch, a word.
BellPitch = $E1016D

;; The bell's volume, which goes down to 0.
BellVolume = $E1016F

;; Whether <AlternateDisplayMode> turned the copying of text page two on: $FF for on. It is after <TextPage2Task>, and
;; <Apple2gsFunctions:ResetMemory> clears it.
TextPage2TaskFlag = $E1017C

;; Whether the Monitor and the Memory Peeker are desk accessories: <ACCESSORIES_WANTED> and <ACCESSORIES_IN_LIST>.
AccessoryFlags = $E1017D
.if ROM_VERSION = 3

;; The stack pointer that `StepProgram` keeps, 16 bits: its high byte is <PatternBank>.
StepStack = $E1018C

;; The bank from before a pattern: `StartPattern` keeps it from the first backslash to the second. It is also the high
;; byte of <StepStack>.
PatternBank = $E1018D

;; The ADB microcontroller's version, a byte. It tells the machines apart.
MicroVersion = $E1018E

;; The first <MicroVersion> of the machine with 1 MB on its board.
MICRO_VERSION_1_MB = 6

; The mouse, as the Miscellaneous Tool Set keeps it.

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

;; Of <ProgramScreen>: Super Hi-Res.
SCREEN_STATE_SUPER_HI_RES = %10000000

;; Of <ProgramScreen>: text.
SCREEN_STATE_TEXT = %01000000

;; Of <ProgramScreen>: mixed.
SCREEN_STATE_MIXED = %00100000

;; Of <ProgramScreen>: Hi-Res.
SCREEN_STATE_HI_RES = %00010000

;; Of <ProgramScreen>: page 2.
SCREEN_STATE_PAGE_2 = %00001000

;; The slot with the AppleTalk network, 1 or 2, or 0 without one: three bytes with the same number.
NetworkSlots = $E101C0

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

;; The ADB Tool Set's state, a byte.
AdbState = $E10FD6

;; The ADB Tool Set's events, a byte.
AdbEvents = $E10FD7

;; The mark register that <Apple2gsFunctions:ResetAdb> read from the ADB microcontroller.
MicroMarkRead = $E10168

;; Bit 7 is set when the Open Apple key was down at the reset.
OpenAppleAtReset = $E10140
.endif

;; The bit of <AccessoryFlags> set once the "#" command has asked for them.
ACCESSORIES_WANTED = %10000000

;; The bit of <AccessoryFlags> set while they are in the Desk Manager's list.
ACCESSORIES_IN_LIST = %01000000

;; The volume that the firmware puts in <SoundControl>.
SoundVolume = $E100CA

;; Inherit: <Apple2gsFirmware:BlinkCount>
BlinkCount = $E10145

;; The sound volume for the Toolbox, in bits 7-4.
ToolVolume = $E11DB0

; The copy of the battery-powered memory: the Control Panel's settings, then what other programs keep.

;; The first setting.
Settings = $E102C0

.if ROM_VERSION = 3
;; How many settings have standard values.
SETTING_COUNT = $5A
.else
;; How many settings have standard values.
SETTING_COUNT = $52
.endif

;; The Control Panel's setting for a monochrome screen: 1 for monochrome.
SettingMonochrome = $E102D8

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

;; The Control Panel's system speed: 1 for fast.
SettingSpeed = $E102E0

;; The Control Panel's slots, one byte each from slot 1's at 1: 0 for the built-in firmware, and 1 for a card. In ROM 03
;; slots 1 and 2 also have 2 for AppleTalk and 3 for the other port, but slot 1's own value is at `SettingSlot1`.
SettingSlots = $E102E0

;; The Control Panel's setting for the printer port's device in ROM 03: 0 is a printer, 1 a modem and 2 AppleTalk.
SettingPrinterDevice = $E102C0

;; The modem port's, as <SettingPrinterDevice>.
SettingModemDevice = $E102CC

.if ROM_VERSION = 3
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
.else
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
.endif

;; The setting for the display language, by number.
SETTING_LANGUAGE = SettingLanguage - Settings

;; The setting for the text's color, by number.
SETTING_TEXT_COLOR = SettingTextColor - Settings

;; The setting for the time's format, by number.
SETTING_TIME_FORMAT = $35

;; The setting for the keyboard's layout, by number.
SETTING_KEYBOARD_LAYOUT = $2A

;; The setting for the RAM disk's smallest size, by number.
SETTING_RAM_DISK_MINIMUM = $36

;; The setting for the RAM disk's largest size, by number.
SETTING_RAM_DISK_MAXIMUM = $37

.if ROM_VERSION = 3
;; The setting with the count of the display languages, by number. Their numbers follow, then the count of the keyboard
;; layouts and their numbers.
SETTING_LANGUAGE_COUNT = $3E
.else
;; The setting with the count of the display languages, by number. Their numbers follow, then the count of the keyboard
;; layouts and their numbers.
SETTING_LANGUAGE_COUNT = $38
.endif

;; How many display languages there can be.
MAXIMUM_LANGUAGES = 8

;; How many keyboard layouts there can be.
MAXIMUM_LAYOUTS = 16

;; What the lists' numbers and the count of the layouts are below.
LIST_ENTRY_LIMIT = $20
.if ROM_VERSION = 3

;; The setting for slot 1, by number: the last one that <Apple2gsFunctions:ReadSettings> checks.
SETTING_SLOT_1 = SettingSlot1 - Settings

;; What a slot's setting is below.
SLOT_VALUES = 4

;; Of a slot's setting: the card in the slot.
SLOT_CARD = 1

;; `ArbitrateSlots`'s error for a slot that it cannot give.
SLOT_NOT_AVAILABLE = $0010

;; The first byte of the memory that <Apple2gsFunctions:ResetSettings> leaves as it is for the factory's burn-in test,
;; by number.
KEPT_SETTINGS = $A1

;; The first byte after that memory, by number.
KEPT_SETTINGS_END = $C1
.endif

;; The checksum of the memory before it, a word.
SettingsChecksum = $E103BC

;; The checksum with the bits of <CHECKSUM_MASK> turned over, a word.
SettingsChecksumCheck = $E103BE

;; The bits that <GetChecksum> turns over for <SettingsChecksumCheck>.
CHECKSUM_MASK = $AAAA

;; How many readings <ReadTime> has started.
ClockReadings = $E103E0

;; The clock's time, the seconds since the start of 1904 in four bytes, lowest first.
ClockTime = $E103E1

;; The time for <WriteTime> to set, as <ClockTime> has it.
ClockNewTime = $E103E5

;; The Control Panel's pitch for the bell.
SettingPitch = $E102DF

;; The low byte of the stack pointer for main memory's page one, which the firmware keeps in auxiliary memory's.
EmulationStack = $010100

;; Text page two in bank $E0. <PowerUp> fills it and the page's length after it.
TextPage2Slow = $E00800

;; A byte for each serial port, not 0 while the firmware has buffers for it. <PowerUp> clears both once the Toolbox has
;; started.
PortBuffersMade = $E10FFE

;; A byte that <PowerUp> clears when the Toolbox fails to start.
ToolsLoadedFlag = $E115FF

;; The bytes that <PowerUp> fills at <TextPage2Slow>.
POWER_UP_FILL_SIZE = $0800

;; What <PowerUp> fills them with.
POWER_UP_FILL = $B2

; The Super Hi-Res screen.

;; The Super Hi-Res screen's first byte.
SuperHiResScreen = $E12000

;; The lines of the Super Hi-Res screen.
SUPER_HI_RES_LINES = 200

;; The bytes of a line of the Super Hi-Res screen.
SUPER_HI_RES_LINE_SIZE = 160

; The Scheduler.

;; The busy word: how many times code that cannot be called again while it runs has said that it runs.
BusyWord = $E100FF

;; Whether the routine of <DecrementBusyVector> is running the queue's tasks: 0 when it is not.
SchedulerRunning = $E01DDE

;; The queue: the addresses of up to <MAXIMUM_TASKS> tasks, <TASK_SIZE> bytes each, the next to run first.
SchedulerTasks = $E01DDF

;; The number of the queue's last task, from 0, or $FF when there is none.
LastTask = $E01DEF

;; The tasks the queue has room for.
MAXIMUM_TASKS = 4

;; The bytes of a task in the queue: its address, and one more.
TASK_SIZE = 4

;; What makes the queue empty: $FF for <LastTask>, and 0 for the byte after it.
NO_TASKS = $00FF

;; The Scheduler's version, 2.0.
SCHEDULER_VERSION = $0200

; Messages.

;; The address of the character that <Apple2gsFunctions:PrintMessage> prints, two bytes; the third is the bank.
MessageAddress = $06

;; The first byte that is a character in a message. A lower one is a count, or 0.
FIRST_TEXT = $20
.if ROM_VERSION = 3

;; The bits of a letter that make it uppercase.
UPPERCASE_MASK = %11011111
.endif

; The mouse, in slot 4.

;; The high byte of the addresses in slot 4's ROM.
MOUSE_SLOT_PAGE = $C4

;; The low byte of the address in slot 4's ROM that BASIC's input comes to.
MOUSE_INPUT_ENTRY = $05

;; The mouse's X position, with <MouseXHigh>.
MouseX = $047C

;; The mouse's Y position, with <MouseYHigh>.
MouseY = $04FC

;; The high byte of <MouseX>.
MouseXHigh = $057C

;; The high byte of <MouseY>.
MouseYHigh = $05FC

;; Bits 7 and 6 have the signs of the Y position's limits: <LIMITS_NEGATIVE> and <LIMITS_AROUND_ZERO>.
MouseLimitsY = $067C

;; The high byte that the position being limited had before it moved.
MouseOldHigh = $06FC

;; The mouse's status: its buttons, whether it moved, and its interrupts.
MouseStatus = $077C

;; Bits 7 and 6 have the signs of the X position's limits, as <MouseLimitsY> does for Y. Bits 0-3 are the mouse's mode,
;; <MouseMode> for slot 4.
MouseLimitsX = $07FC
.if ROM_VERSION = 3

;; The bytes of the text page that belong to a slot's ROM, with those of the seven rows after: the first is for slot 0.
SlotHoles = $0478
.endif

;; The bit of <MouseStatus> for button 0 down.
MOUSE_BUTTON_0 = %10000000

;; The bit of <MouseStatus> for button 0 down at the read before.
MOUSE_WAS_BUTTON_0 = %01000000

;; The bit of <MouseStatus> for a movement since the read before.
MOUSE_MOVED = %00100000

;; The bit of <MouseStatus> for button 1 down.
MOUSE_BUTTON_1 = %00010000

;; The bits of <MouseStatus> for the interrupts: the vertical blanking's, a button's and a movement's.
MOUSE_INTERRUPTS = %00001110

;; The bit of <MouseStatus> for button 1 down at the read before.
MOUSE_WAS_BUTTON_1 = %00000001

;; The bit for a negative high limit: with <LIMITS_AROUND_ZERO> clear, the low one is negative too.
LIMITS_NEGATIVE = %10000000

;; The bit for a negative low limit with a positive high one, or with <LIMITS_NEGATIVE> a positive low one with a
;; negative high one.
LIMITS_AROUND_ZERO = %01000000

;; The low byte of the low limit that a program gives CLAMPMOUSE.
ClampLow = $0478

;; The high byte of <ClampLow>.
ClampLowHigh = $0578

;; The low byte of the high limit that a program gives CLAMPMOUSE.
ClampHigh = $04F8

;; The high byte of <ClampHigh>.
ClampHighHigh = $05F8

;; The low limits: X's, then Y's, 16 bits each.
MouseLowLimits = $E102B8

;; The high limits: X's, then Y's, 16 bits each.
MouseHighLimits = $E102BC

;; The high limit that the mouse starts with.
DEFAULT_MOUSE_LIMIT = 1023

;; The number that <WriteDigits> writes, high byte first, after the line in <InputBuffer>.
LineNumberHigh = InputBuffer + $20

;; The low byte of the number at <LineNumberHigh>.
LineNumberLow = InputBuffer + $21

;; The place in BASIC's line from the mouse of the X position's last digit.
LINE_X_END = 5

;; The place in BASIC's line from the mouse of the Y position's last digit.
LINE_Y_END = 12

;; The place in BASIC's line from the mouse of the button's last digit.
LINE_BUTTON_END = 16
