; retrocore: style=strict
;; Names for what the Monitor's functions use outside this source: the routines above it in bank $FF, the firmware
;; lower down, the Toolbox, and the firmware's memory in bank $E1.

; The Apple IIgs's soft switches that the Monitor does not use.

;; The sound control register: the volume in bits 0-3.
SoundControl = $C03C

;; The shadow register: a bit for each part of the video memory, set to stop its copy to the slow banks.
ShadowRegister = $C035

; Bits of <StateRegister> and <SpeedRegister>.

;; The bit of <StateRegister> that shows the built-in ROM in $C100-$CFFF.
STATE_INTERNAL_ROM = %00000001

;; The bit of <StateRegister> for the language card's bank at $D000: set for bank 2.
STATE_LANGUAGE_CARD_BANK = %00000100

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

;; Inherit: <Apple2gsMonitor:PrintThreeBlanks::XBlanks>
PrintXBlanks = $F94A

;; Inherit: <Apple2gsMonitor:ToggleTextPage2Copy>
ToggleTextPage2 = $F962

;; Inherit: <Apple2gsMonitor:GetLineAfterReturn>
GetLineAfterReturn = $FD67

;; Inherit: <Apple2gsMonitor:PrintHexByte>
PrintHexByte = $FDDA

;; Inherit: <Apple2gsMonitor:CharacterOut>
CharacterOut = $FDED

;; Inherit: <Apple2gsMonitor:ResetScreenAndHooks>
ResetScreenAndHooks = $FE43

;; Inherit: <Apple2gsMonitor:Commands::ToggleText>
ToggleText = $FE4E

;; Inherit: <Apple2gsMonitor:SetPcFromA1>
SetPcFromA1 = $FE62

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

; The 80-column firmware's routines, and the byte of slot 3's ROM that starts them.

;; The entry of slot 3, for the built-in firmware or a card.
Slot3Entry = $C300

;; Inherit: <Apple2gsFirmware:CharacterIo::Output>
TextOutput = $C850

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

;; Turns 80 columns and the firmware off: part of <Apple2gsFirmware:QuitFirmware>, after its check for Pascal.
QuitWithoutCheck = $CCEB

;; Inherit: <Apple2gsFirmware:LineBase>
LineBase = $CD97

; The rest of the firmware in this bank and the Toolbox's start, by address.

;; Adds the Memory Peeker to the classic desk accessories.
InstallMemoryPeeker = $FF1800

;; Prepares memory in bank $E1 at power-up: the first entry of the code whose second is <ResetToolbox>.
PrepareToolMemory = $1C00

;; Starts the built-in disk port's firmware at power-up.
StartDiskPort = $6540

;; Saves text page one's screen holes in page zero.
SaveScreenHoles = $9C17

;; Puts back the screen holes that <SaveScreenHoles> saved.
RestoreScreenHoles = $9C1A

; The Monitor's functions from $AAD0 up.

;; Gets the length of a 6502 instruction (function $9F).
GetLength6502 = $AAD0

;; Runs the L command (function $8A).
ListInstructions = $AB28

;; Prints a carriage return and a blank.
PrintReturnBlank = $ABCC

;; Prints a blank.
PrintBlank = $AC08

;; Prints the address in PC, then decodes the instruction there (function $97).
PrintPcAndDecode = $AC0D

;; Gets the length of a 65C816 instruction (function $9A).
GetLength = $AC13

;; Disassembles the instruction at PC (function $99).
PrintInstruction = $ACA3

;; Prints a closing brace.
PrintClosingBrace = $AD7F

;; Runs the "!" command, the mini-assembler (function $84).
AssembleLine = $B002

;; Runs the quotation mark command (function $8D).
StoreText = $B036

;; Reads a number or an address, and the character after it, from the input line.
;; In: Y = the index to start at
;; Out: A = the character's code, Y = the index after it, Address2 = the number
ReadNumber = $B1A9

;; Reads the number and the character after it for the Monitor (function $94).
ReadCommandNumber = $B1CE

;; Stores the number typed after ":" in memory (function $85).
StoreNumber = $B210

;; Clears the window and homes the cursor in 40 columns (function 5).
HomeWindow = $B255

;; Clears from the cursor to the end of the window in 40 columns (function $0A).
ClearWindowRest = $B25B

;; Scrolls the window up a line in 40 columns (function 6).
ScrollWindow = $B270

;; Sets the window for 40 columns (function $0C).
SetWindow40 = $B29E

;; Clears from a column to the end of the line in 40 columns (function 8).
ClearLineFromColumn = $B2AB

;; Clears from a column to the end of the line in 80 columns (function 8).
ClearLineFromColumn80 = $B2AF

;; Clears the window and homes the cursor in 80 columns (function 5).
HomeWindow80 = $B2B4

;; Finishes a hook in 80 columns (function $0E).
FinishHook80 = $B2C2

;; Finishes a hook in 40 columns (function $0E).
FinishHook = $B2CD

;; Shows the cursor in 40 columns (function $0B).
FlashCursor = $B2E1

;; Gets the address of a line in text page one (function 2).
ScreenLineAddress = $B2EE

;; Makes a key read in escape mode a command (function 1).
EscapeKey = $B2F4

;; Gets the character under the cursor (function $0D).
ReadUnderCursor = $B309

;; Clears from the cursor to the end of the line in 40 columns (function 7).
ClearLineRest = $B30F

;; Sets <TextBase>/<TextBaseHigh> for a line (function 4).
SetTextLine = $B321

;; Waits for a key (function 3).
WaitForKeyOnScreen = $B327

;; Sets the window for 80 columns (function $0C).
SetWindow80 = $B33C

;; Resets the text screen's state (function 9).
ResetTextState = $B34C

;; Shows the cursor while the 80-column firmware is on, but only in 40 columns (function $0B).
ShowCursor40 = $B371

;; Runs the Z command (function $8C).
FillMemory = $B37D

;; Runs the M command (function $82).
MoveMemory = $B39D

;; Runs the V command (function $83).
VerifyMemory = $B3F6

;; Reads the byte at <Address1>, as <ReadMemory> does.
ReadAddress1 = $B426

;; Reads the byte that the pointer in page zero at X has the address of, with the language card's bank that L gives,
;; or the memory that M gives while <ShowingBreak> is not 0.
;; In: X = the address of a pointer in page zero
;; Out: A = the byte
ReadMemory = $B428

;; Puts back the state register, with the text page the screen shows.
;; In: A = the state
RestoreState = $B472

;; Runs the "\" command (function $8B).
StartPattern = $B480

;; Runs the P command (function $81).
FindPattern = $B4AA

; The firmware above them.

;; Writes the clock chip's protection and test registers at power-up.
PrepareClock = $FFB4F2

;; What the vectors in bank $E1 that no one has taken jump to: it returns with the carry set.
DefaultVector = $FFB5DE

;; What <MicroVector> jumps to: it resets the ADB devices and the Monitor's memory, and keeps the cursor.
MicroInterrupt = $FFB686

;; Resets the serial ports, the Monitor's modes and the ADB devices (function $A3).
ResetDevices = $B695

;; Sets the slots from the Control Panel's settings.
SelectSlots = $B715

;; Goes back to an interrupted program, with the registers from <BreakAccumulator> up.
RestoreProgram = $BA3E

;; Shows the machine's name and the copyright notices (function $A4).
ShowCopyright = $BB94

;; The four jumps for the vectors from <InterruptVectors> up.
VectorTable1 = $FFBBC2

;; The ten jumps for the vectors from <FirmwareVectors> up, right after the four of <VectorTable1>.
VectorTable2 = $FFBBD2

;; Prints a message of the table at <MessagePointer>.
;; In: A = the message's number
PrintMessage = $C080

;; The names of the registers that the "=" command sets: A, X, Y, S, D, P, B, K, M, Q, L, m, x, e and F, then T and a
;; carriage return.
CommandCharacters = $FFC0EA

;; The characters of <CommandCharacters>.
COMMAND_CHARACTERS = 17

;; Starts the Toolbox: it returns with the carry set for an error.
StartTools = $FE0000

;; The table of the messages, which <MessagePointer> has the address of: an address in its bank for each.
MessageTable = $FF86BB

; The messages, by number.

;; The message "Check startup device!", after ten blanks.
MESSAGE_CHECK_STARTUP = $03

;; The message "Time= ".
MESSAGE_TIME = $04

;; The message "Step".
MESSAGE_STEP = $05

;; The message "Trace".
MESSAGE_TRACE = $06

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

;; The message "Welcome...Control-Y Return exits", for <VisitMonitor>.
MESSAGE_WELCOME = $FD

;; The message with the names of the people who made the machine.
MESSAGE_CREDITS = $FE

; The Toolbox's functions.

;; The Toolbox's WriteTimeHex, in the Miscellaneous Tool Set: sets the clock from six bytes.
TOOL_WRITE_TIME = $0E03

;; The Toolbox's ReadAsciiTime, in the Miscellaneous Tool Set: writes the date and time as 20 characters.
TOOL_READ_ASCII_TIME = $0F03

;; The Toolbox's SaveScrn, in the Desk Manager: saves the text screen.
TOOL_SAVE_SCREEN = $0905

;; The Toolbox's RestScrn, in the Desk Manager: puts back the text screen that <TOOL_SAVE_SCREEN> saved.
TOOL_RESTORE_SCREEN = $0A05

;; The Toolbox's InstallCDA, in the Desk Manager: adds a classic desk accessory.
TOOL_INSTALL_CDA = $0F05

;; The Toolbox's LongMul, in the Integer Math Tool Set: the 64-bit product of two longs.
TOOL_LONG_MULTIPLY = $0C0B

;; The Toolbox's LongDivide, in the Integer Math Tool Set: the quotient and remainder of two longs.
TOOL_LONG_DIVIDE = $0D0B

;; The Toolbox's Long2Dec, in the Integer Math Tool Set: writes a long in decimal.
TOOL_LONG_TO_DEC = $270B

;; The Toolbox's Dec2Long, in the Integer Math Tool Set: reads a long in decimal.
TOOL_DEC_TO_LONG = $290B

;; The signature of a heartbeat task, in its fourth word.
HEARTBEAT_SIGNATURE = $A55A

; The vectors in bank $E1, a jump each.

;; The first vector that <InitVectors> copies from <VectorTable1>: the interrupt manager's.
;; Also: INTMGRV (IIGSFR87)
InterruptVectors = $E10010

;; The vector of the machine's failure, which starts as <ShowFatalError>.
;; Also: SYSDMGRV (IIGSFR87)
SystemDeathVector = $E1001C

;; The first vector that <InitVectors> starts as <DefaultVector>: AppleTalk's interrupt.
DefaultVectors = $E10020

;; The vector of the ADB microcontroller's abort interrupt, which starts as <MicroInterrupt>. The Firmware Reference
;; calls it IRQ.MICRO.
MicroVector = $E10050

;; The vector of the bell: a routine that returns with the carry clear has rung it, and set, wants the firmware's.
;; Also: BELLVECTOR (IIGSFR87)
BellVector = $E1006C

;; The vector of the T command: a routine that returns with the carry set wants "Trace" printed.
;; Also: TRACEVECTOR (IIGSFR87)
TraceVector = $E10074

;; The vector of the S command: a routine that returns with the carry set wants "Step" printed.
;; Also: STEPVECTOR (IIGSFR87)
StepVector = $E10078

;; The vector to <FindRomTools>.
RomToolsVector = $E1007C

;; The first vector that <InitVectors> copies from <VectorTable2>: the write to the battery-powered
;; memory.
;; Also: TOWRITEBR (IIGSFR87)
FirmwareVectors = $E10080

;; The vector to <PrintMessage>, called far.
;; Also: TOPRINTMSG8 (IIGSFR87)
PrintMessageVector = $E10098

;; The first byte after the vectors, which <InitVectors> clears up to <MessagePointer>.
FreeVectors = $E100A8

;; The address of the table of messages, three bytes.
;; Also: MSGPOINTER (IIGSFR87)
MessagePointer = $E100C0

;; The offset of the last vector that <InitVectors> starts as <DefaultVector>.
LAST_DEFAULT_VECTOR = $5C

; The firmware's memory in bank $E1.

;; A word that <ResetMemory> clears.
FirmwareWordC3 = $E100C3

;; A word that <ResetMemory> clears.
FirmwareWordC5 = $E100C5

;; How many interrupts the firmware is handling. <RestoreProgram> counts it down, so <Go> counts it up first.
InterruptDepth = $E100CB

;; A byte that <InitVectors> clears.
FirmwareFlagD6 = $E100D6

;; A byte that <ResetMemory> clears.
FirmwareFlagD7 = $E100D7

;; A byte that <ResetMemory> clears.
FirmwareFlag101 = $E10101

;; A word that <ResetMemory> clears.
FirmwareWord103 = $E10103

; The registers that the interrupt handler saves and restores, in the order of the Monitor's.

;; A, a word, the first of the registers that a BRK saved and <RestoreProgram> takes.
BreakAccumulator = $E10108

;; The stack pointer, a word, with the address and flags for an rti still on the stack.
BreakStack = $E1010E

;; P.
BreakProcessor = $E10112

;; Emulation mode: 1 when it was on.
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

;; The Toolbox's text of the time, for <PrintTime>: over the registers above, so that <Resume> no longer has the
;; program's stack pointer.
TimeText = BreakAccumulator

; The Monitor's registers, which its commands show and set.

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

;; M: the state register. <Go> and <Resume> take the language card's bank from L instead.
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

;; Not 0 while <ShowBreak> prints the instruction, for <ReadMemory> to take the program's memory as it was.
ShowingBreak = $E10139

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

;; A word that <ResetMemory> clears.
FirmwareWord143 = $E10143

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

;; A byte after <TextPage2Task> that <ResetMemory> clears.
TextPage2TaskFlag = $E1017C

;; Whether the Monitor and the Memory Peeker are desk accessories: <ACCESSORIES_WANTED> and <ACCESSORIES_IN_LIST>.
AccessoryFlags = $E1017D

;; The bit of <AccessoryFlags> set once the "#" command has asked for them.
ACCESSORIES_WANTED = %10000000

;; The bit of <AccessoryFlags> set while they are in the Desk Manager's list.
ACCESSORIES_IN_LIST = %01000000

;; The volume that the firmware puts in <SoundControl>.
SoundVolume = $E100CA

;; The Control Panel's pitch for the bell.
SettingPitch = $E102DF

;; The low byte of the stack pointer for main memory's page one, which the firmware keeps in auxiliary memory's.
EmulationStack = $010100

;; Text page two in bank $E0. <PowerUp> fills it and the page's length after it.
TextPage2Slow = $E00800

;; Two bytes that <PowerUp> clears once the Toolbox has started.
BootFlags = $E10FFE

;; A byte that <PowerUp> clears when the Toolbox fails to start.
ToolsLoadedFlag = $E115FF

;; The bytes that <PowerUp> fills at <TextPage2Slow>.
POWER_UP_FILL_SIZE = $0800

;; What <PowerUp> fills them with.
POWER_UP_FILL = $B2
