; retrocore: style=strict
;; The Apple IIgs's own soft switches, the memory in bank $E1 its Monitor keeps its state in, and the entries the
;; Monitor calls in the rest of the firmware, the Toolbox and `BASIC`.

; Page zero not in IIeEquates.asm, because DOS has names of its own spelled the same.

;; The high byte of the pointer at <SlotPointer>: <Startup::PowerUp> counts it down from the page of the first slot it
;; tries to $C1.
;; See: <SlotPointer>, <ExpansionRomSlot>
LOC1 = $01

;; The cursor's line on the screen, 0-23.
;;
;; It counts from the top of the screen, not of the window. <VerticalTabTo>, <CursorUp> and <LineFeed> change it, and
;; <VerticalTab> sets <TextBase>/<TextBaseHigh> for it.
;; See: <CursorColumn>, <TextBase>, <WindowTop>, <WindowBottom>, <VerticalTab>
CV = $25

; The Apple IIgs's soft switches.

;; The keyboard's interrupt and mode register (KMSTATUS): bit 4 lets the ADB microcontroller's data interrupt.
KeyboardMouseStatus = $C027

;; What <KeyboardMouseStatus> has set to let the ADB microcontroller's data interrupt.
ADB_DATA_INTERRUPT = %00010000

;; The video graphics controller's register: bit 7 shows Super Hi-Res, and bit 0 selects how bank $01's hi-res memory is
;; addressed.
VideoMode = $C029

;; The bit of <VideoMode> that shows Super Hi-Res.
VIDEO_SUPER_HI_RES = %10000000

;; The bit of <VideoMode> that enables the bank latch, so that bank address bit 0 selects the auxiliary memory.
VIDEO_BANK_LATCH = %00000001

;; The slot register: a bit for each slot, set when it has the card's ROM, clear for the built-in device's.
SlotRomSelect = $C02D

;; The speed register: bit 7 is the fast speed, and bits 0-3 slow the machine down while the disk motors of slots 4-7
;; run.
SpeedRegister = $C036

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = %10000000

;; The Mega II's interrupt enables: bit 3 is the vertical blanking's.
MegaInterruptEnable = $C041

;; The bit of <MegaInterruptEnable> for the vertical blanking interrupt.
VERTICAL_BLANK_INTERRUPT = %00001000

;; The Mega II's interrupt flags, whose bit 5 is annunciator 3.
MegaInterruptFlags = $C046

;; The state register: the language card's and the auxiliary memory's switches in one byte.
StateRegister = $C068

;; <StateRegister> for main memory, with the language card area showing ROM and its writes at bank 2.
STATE_ROM = %00001100

; The interrupt vectors' code, which the hardware shows at $C071-$C07F.

;; Goes to the firmware's BRK handler, in native mode.
NativeBreakEntry = $C071

;; Goes to the firmware's interrupt handler, for an IRQ in either mode or a BRK in emulation mode.
InterruptEntry = $C074

;; Goes to the firmware's ABORT handler.
AbortEntry = $C079

;; Goes to the firmware's COP handler.
CoprocessorEntry = $C07B

; Slot ROMs.

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

.if ROM_VERSION = 3

;; Starts the machine from the AppleTalk network, with the network on the printer port, slot 1.
StartFromNetwork1 = $C1E0

;; Starts the machine from the AppleTalk network, with the network on the modem port, slot 2.
StartFromNetwork2 = $C2E0
.else

;; Starts the machine from the AppleTalk network, in slot 7's built-in ROM.
StartFromNetwork = $C7E0
.endif

;; Releases the $C800 expansion ROM: reading or writing it deselects every slot's.
;; Also: CLRROM (A2RM79, IIEROM82, IIETRM85)
ExpansionRomOff = $CFFF

; AppleSoft's entries.

;; BASIC's cold start, which clears its program.
;; Also: BASIC (A2RM78, A2RM79, IIEROM82, IIETRM85)
BasicColdStart = $E000

;; BASIC's warm start, <BasicColdStart>'s second entry: it keeps the program in memory.
;; Also: BASIC2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
BasicWarmStart = $E003

;; AppleSoft's GETBYT: evaluates an expression into X, a byte. <ReadHorizontalLine> calls it.
BasicReadByte = $E6F8

;; AppleSoft's CHKCOM: takes a comma from the program, or stops with a syntax error. <ReadHorizontalLine> calls it.
BasicTakeComma = $DEBE

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; Where AppleSoft puts a lo-res line's endpoints in order and reads its row.
BasicOrderLine = $F20C

;; AppleSoft's jump to its ILLEGAL QUANTITY error, near its lo-res statements.
BasicRejectLine = $F206

; The firmware's memory in bank $E1. ROM 03 keeps one more byte before these, so all but the last few are a byte higher
; there.
.if ROM_VERSION = 3

;; The address of the first byte of the text firmware's state, <CursorCharacter>.
FIRMWARE_STATE = $E10135
.else

;; The address of the first byte of the text firmware's state, <CursorCharacter>.
FIRMWARE_STATE = $E10134
.endif

;; The character that Control-^ gave the cursor, or 0 for the firmware's own.
CursorCharacter = FIRMWARE_STATE

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <CheckCursorTaken> clears it.
OutputState = FIRMWARE_STATE + 2

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = FIRMWARE_STATE + 3

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = FIRMWARE_STATE + 4

;; The bank of the address before a command's "<", or of the number just typed.
TypedBank = $E1013E

;; The bank of a command's destination, which "<" sets: the bank of <Address4>.
DestinationBank = $E1013F

;; Bit 7: whether the Option key was down when the firmware looked at the keyboard at power-up.
;;
;; The Monitor's commands use the byte for a number's third and fourth bytes later.
OptionKeyAtPowerUp = $E10141
.if ROM_VERSION = 3

;; Bits 7-6 of a byte of the ADB microcontroller's memory, $E8, which ROM 03 reads at power-up.
MicrocontrollerFlags = $E101A5

;; Where the AppleTalk network is: 0 for nowhere, 1 for the printer port and 2 for the modem port.
NetworkPort = $E101C1
.endif

; The Control Panel's settings, a copy of the battery-powered memory from $E102C0 on.

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

; The Toolbox and the firmware in other banks and lower in this one. They are called with JSL.

;; The Toolbox's dispatcher: calls the function whose number is in X, in native mode with 16-bit registers.
;; Also: DISPATCH1 (IIGSFR87)
ToolDispatcher = $E10000

;; The Toolbox's SetHeartBeat, in the Miscellaneous Tool Set: adds a task that runs at vertical blanking.
TOOL_SET_HEARTBEAT = $1203

;; The Toolbox's DelHeartBeat, in the Miscellaneous Tool Set: removes a heartbeat task.
TOOL_DELETE_HEARTBEAT = $1303

;; The heartbeat task that copies text page two, for <ToggleTextPage2Copy>. The firmware builds it in memory at reset.
TextPage2Task = $E10170

;; <TextPage2Task>'s bank, the high word of the address the Toolbox takes.
TEXT_PAGE_2_TASK_BANK = .bankbyte(TextPage2Task)

;; <TextPage2Task>'s address in its bank, the low word of the address the Toolbox takes.
TEXT_PAGE_2_TASK_OFFSET = .loword(TextPage2Task)

;; The vector of the Monitor's Control-Y command, a JML that a program may change; at first it goes back to
;; <Commands::UserFromVector>.
;; Also: CTRLYVECTOR (IIGSFR87)
UserCommandVector = $E100A0
.if ROM_VERSION = 0

;; The firmware's dispatcher: runs the function whose number is in Y.
DispatchFunction = $FF9F62

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF91F7
.elseif ROM_VERSION = 1

;; The firmware's dispatcher: runs the function whose number is in Y.
DispatchFunction = $FF9F88

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF9212
.else

;; A JML in memory to the firmware's dispatcher, which runs the function whose number is in Y;
;; <SetFirmwareVectors> puts it there.
DispatchFunction = $E10198

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as <DispatchFunction>.
SetFirmwareVectors = $FF7600
.endif
.if ROM_VERSION = 3

;; Tells the Toolbox that the machine was reset.
ResetToolbox = $FE0010
.else

;; Tells the Toolbox that the machine was reset.
ResetToolbox = $FF1C03
.endif

; Entries lower in this bank, called near by code that runs in it.
.if ROM_VERSION = 0

;; Calls <CharacterOut> in bank $00 for firmware that runs in this bank.
CallCharacterOut = $A8D1

;; Calls <ScreenOut> in bank $00 for firmware that runs in this bank.
CallScreenOut = $A8D6

;; Calls <ResetScreenAndHooks> in bank $00 for firmware that runs in this bank.
CallResetScreen = $A8F3
.elseif ROM_VERSION = 1

;; Calls <CharacterOut> in bank $00 for firmware that runs in this bank.
CallCharacterOut = $A959

;; Calls <ScreenOut> in bank $00 for firmware that runs in this bank.
CallScreenOut = $A95E

;; Calls <ResetScreenAndHooks> in bank $00 for firmware that runs in this bank.
CallResetScreen = $A97B
.else

;; Calls <CharacterOut> in bank $00 for firmware that runs in this bank.
CallCharacterOut = $A9D1

;; Calls <ScreenOut> in bank $00 for firmware that runs in this bank.
CallScreenOut = $A9D6

;; Calls <ResetScreenAndHooks> in bank $00 for firmware that runs in this bank.
CallResetScreen = $A9F3
.endif
