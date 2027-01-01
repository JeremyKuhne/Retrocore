; rom: $C300-$CFFF sha256=b9f3b3bfddfc39e7e3c4e89e9f672267ebd1d3d8a88366133a5e9856ab0de15f
; bank: $FF
; gap: $C400-$C7FF
; i16: $CF9F-$CFF7
; data: $C306-$C306
; data: $C30B-$C310
; data: $C3FA-$C7FF
; data: $C847-$C84C
; data: $C853-$C853
; data: $C951-$C972
; data: $C9A8-$C9A9
; data: $CA7E-$CA7E
; data: $CB37-$CB6C
; data: $CDBC-$CDBC
; data: $CFFE-$CFFF
;; The names of the Apple IIgs's Firmware, ROM 03, $C300-$CFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; The Enhanced IIe's mode bit 0: MouseText off, so that inverse capitals written as $40-$5F show as inverse capitals
;; with the alternate character set. Control-X sets it and Control-[ clears it.
;; Also: M_MOUSE (IIETRM85)
MODE_MOUSETEXT_OFF = 1

;; The Enhanced IIe's mode bit 1: Pascal 1.0, which <Pascal::Init10> starts.
;; Also: M_PAS1_0 (IIETRM85)
MODE_PASCAL10 = 2

;; The error <Pascal::StatusEntry> returns in X for a request other than 0 and 1.
PASCAL_BAD_REQUEST = 3

;; The Enhanced IIe's mode bit 2: Pascal's text is inverse.
;; Also: M_VMODE (IIETRM85)
MODE_INVERSE = 4

;; The byte the IIe's and the Apple IIgs's Monitors have at <Monitor:ModelId>.
MODEL_ID_IIE = 6

;; The Enhanced IIe's mode bit 3 while BASIC calls the firmware: the key being read may start an escape sequence, and
;; control characters are not printed. <CharacterIo::Enter> sets it for a key read that allows them, and printing a
;; character clears it.
;; Also: M_CTL (IIETRM85)
MODE_ESCAPES = 8

;; The Enhanced IIe's mode bit 3 in Pascal: <Pascal::Write> has started a GOTOXY and waits for its column and line.
;; Also: M_GOXY (IIETRM85)
MODE_GOTOXY = 8

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; The Enhanced IIe's mode bit 4: Pascal's cursor is hidden (Control-F; Control-E shows it).
;; Also: M_CURSOR (IIETRM85)
MODE_CURSOR_OFF = 16

;; What Pascal's GOTOXY adds to its column and line: they arrive as characters from the space up.
GOTOXY_BIAS = 32

;; The Enhanced IIe's mode bit 5: the control characters are off, but for those with
;; <Control::RUNS_WHEN_DISABLED> (escape Control-D turns them off, escape Control-E on).
;; Also: M_CTL2 (IIETRM85)
MODE_CONTROLS_OFF = 32

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; The Enhanced IIe's mode bit 7: the firmware is Pascal's.
;; Also: M_PASCAL (IIETRM85)
MODE_PASCAL = 128

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; What <Pascal::Read> returns in X for Pascal 1.0, slot 3's page, where Pascal 1.1 gets 0.
PASCAL10_READ_X = 195

;; The high byte of slot 3's ROM page, which <ExpansionRomSlot> holds while the firmware's $C800 ROM is in.
SLOT3_ROM_PAGE = 195

;; The mask that turns a lowercase letter into uppercase: it clears bit 5.
UPPERCASE_MASK = 223

;; <CursorCharacter> for the 40-column firmware's own cursor, the checkerboard: Delete's place in the character sets.
CHECKERBOARD = 255

;; <EightyColumns::Mode> while the 80-column firmware is not active.
MODE_INACTIVE = 255

;; BASIC's character input and output through slot 3: the common entry of <BasicInitialize>, <BasicInput> and
;; <BasicOutput>, the firmware's initialization, printing with the control characters, and input with the cursor and
;; the escape sequences.
;;
;; Its first piece, <CharacterIo::Enter>, is in slot 3's page at $C33B, where the BASIC entries reach it; the rest is
;; in the $C800 ROM that Enter claims.
.scope CharacterIo

;; On a code in <CharacterIo::EscapeCodes>: escape mode goes on after it.
ESCAPE_STAY = 128

.endscope

;; The control characters the 80-column firmware performs, $00-$1F with bit 7 clear: <Control::Perform> runs a
;; code's handler through the tables <Control::HandlersLow> and <Control::HandlersHigh> (the handler's address minus
;; one, split into its low byte and its page), and the handlers move the cursor, ring the bell, clear, scroll, set the
;; video, the cursor and the 40 or 80 columns, and quit the firmware.
;;
;; BASIC's output, Pascal's write and escape mode perform their codes here. Other code calls many handlers directly,
;; and three are what the Monitor's calls run while this firmware is on for BASIC: <Control::ScrollUp>,
;; <Control::ClearToEndOfLine> and <Control::ClearToEndOfWindow>.
;; <Control::PerformUnlessDisabled> skips the codes without <Control::RUNS_WHEN_DISABLED> while escape mode or
;; escape Control-D turns them off, and Control-E, Control-F, Control-X and Control-[ show and hide Pascal's cursor
;; and turn MouseText off and on.
.scope Control

;; <Scroll>'s direction in Y: down, toward the bottom of the window.
SCROLL_DOWN = 0

;; <Scroll>'s direction in Y: up, toward the top of the window.
SCROLL_UP = 1

;; The first control code with a handler, Control-E: <Control::HandlersLow> starts there.
FIRST_CODE = 5

;; In <Control::HandlersHigh>: the handler runs even while <MODE_CONTROLS_OFF> or <MODE_ESCAPES> turns the control
;; characters off. It takes the place of the handler's page's bit 7.
RUNS_WHEN_DISABLED = 128

.endscope


;; Inherit: <Monitor:LOC1>
LOC1 = $01

;; The page zero byte that <CopyMonitorToRam> uses in place of <Monitor:ModelId>.
ModelIdStandIn = $06

;; Inherit: <Monitor:CV>
CV = $25

;; The 80-column firmware's 40/80-column conversion: the screen converted between 40 and 80 columns, a line at a
;; time, when Control-Q or Control-R changes the width or the firmware quits.
;;
;; In 80 columns a line's even columns are in auxiliary memory and its odd ones in main memory, each half at byte
;; column/2, so <Columns::To80> spreads each 40-column line over both halves and blanks columns 40-79 with
;; <Columns::ClearRightHalf>, and <Columns::To40> gathers columns 0-39 back into main memory. Both end in
;; <Columns::Finish>, which computes the cursor line's base.
.scope Columns

;; The column the conversions are at: <ScrollBase>, which they borrow.
Column = $2A

.endscope


;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; The address <AuxTransfer> jumps to.
;; See: <TransferAddressHigh>
TransferAddress = $03ED

;; The high byte of <TransferAddress>.
TransferAddressHigh = $03EE

;; The 80-column firmware's state, which it keeps in slot 3's screen holes: bytes of the text screen's first page that
;; the display does not show, which slot 3's card owns.
;;
;; Both models keep the same state at the same addresses. The original IIe's firmware also uses $0478 as scratch,
;; and the Enhanced IIe's borrows <EightyColumns::SavedTextBase> as scratch between Pascal calls.
.scope EightyColumns

;; The <CursorColumn at ::CursorColumn> the firmware last stored, so that it can tell when a program has changed
;; <CursorColumn at ::CursorColumn> itself.
;; See: <EightyColumns::CursorColumn>
;; Also: OLDCH (IIEROM82, IIETRM85)
LastCursorColumn = $047B

;; The 80-column firmware's mode bits; <MODE_INACTIVE> while the firmware is not active.
;;
;; The bits differ between the models: the MODE_ constants below name them. On the original IIe: bit 0 interrupts
;; allowed (or, for Pascal, transparent), 1 Pascal 1.0, 2 inverse, 3 a GOTOXY pending, 4 inside quotes, 5 Pascal, 6
;; inside BASIC's input, 7 uppercase input. On the Enhanced IIe: bit 0 MouseText off, 1 Pascal 1.0, 2 inverse, 3
;; escape mode or a GOTOXY pending, 4 the cursor hidden, 5 control characters disabled, 7 Pascal. Apple calls it MODE
;; (IIEROM82, IIETRM85); that name is left out here, since it is <CommandMode>'s.
;; Also: MODE80 (UNKN)
Mode = $04FB

;; The column of the 80-column firmware's cursor, 0-79, which it copies to <::CursorColumn> for the Monitor in 40
;; columns.
;; See: <EightyColumns::CursorLine>, <EightyColumns::LastCursorColumn>
;; Also: OURCH (IIEROM82, IIETRM85)
CursorColumn = $057B

;; The line of the 80-column firmware's cursor, 0-23: its copy of <Monitor:CV>.
;; See: <EightyColumns::CursorColumn>
;; Also: OURCV (IIEROM82, IIETRM85)
CursorLine = $05FB

;; The character the firmware is printing, or the key it has read.
;; Also: CHAR (IIEROM82, IIETRM85)
CurrentCharacter = $067B

;; The column of Pascal's GOTOXY, once its first byte has arrived; $FF while the firmware waits for it.
;; Also: XCOORD (IIEROM82, IIETRM85)
GotoXYColumn = $06FB

.endscope

.scope Control continued
.scope Perform

;; The code, then the handler's page while the mode is checked: <EightyColumns::SavedTextBase>, borrowed.
Code = $077B

.endscope
.endscope

.scope Control continued
.scope ScrollLines

;; The direction, kept in <EightyColumns::SavedTextBase>, which the scroll borrows.
ScrollDirection = $077B

.endscope
.endscope

.scope EightyColumns continued

;; <TextBase> as it was before a Pascal call, kept so that the firmware can put it back.
;; See: <EightyColumns::SavedTextBaseHigh>
;; Also: OLDBASL (IIEROM82, IIETRM85)
SavedTextBase = $077B

;; <TextBaseHigh> as it was before a Pascal call.
;; See: <EightyColumns::SavedTextBase>
;; Also: OLDBASH (IIEROM82, IIETRM85)
SavedTextBaseHigh = $07FB

.endscope


;; The keyboard's interrupt and mode register (KMSTATUS): bit 4 lets the ADB microcontroller's data interrupt.
KeyboardMouseStatus = $C027

;; The video graphics controller's register: bit 7 shows Super Hi-Res, and bit 0 lets the bank address choose the
;; auxiliary memory.
VideoMode = $C029

;; The slot register: a bit for each slot but 3, set when it has the card's ROM, clear for the built-in device's.
SlotRomSelect = $C02D

;; The speed register: bit 7 is the fast speed, and bits 0-3 slow the machine down while the disk motors of slots 4-7
;; run.
SpeedRegister = $C036

;; The Mega II's interrupt enables: bit 3 is the vertical blanking's.
MegaInterruptEnable = $C041

;; The Mega II's interrupt flags, whose bit 5 is annunciator 3.
MegaInterruptFlags = $C046

;; The state register: the language card's and the auxiliary memory's switches in one byte.
StateRegister = $C068

;; Goes to the firmware's BRK handler, in native mode.
NativeBreakEntry = $C071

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

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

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

;; Inherit: <Apple2gsMonitor:RingBell::Always>
RingBell = $FBDD

;; The Toolbox's dispatcher: calls the function whose number is in X, in native mode with 16-bit registers.
;; Also: DISPATCH1 (IIGSFR87)
ToolDispatcher = $E10000

;; The vector of the Monitor's Control-Y command, a JML that a program may change; at first it goes back to
;; <Apple2gsMonitor:Commands::UserFromVector>.
;; Also: CTRLYVECTOR (IIGSFR87)
UserCommandVector = $E100A0

;; The character that Control-^ gave the cursor, or the firmware's own: $FF in 40 columns and 0 in 80.
CursorCharacter = $E10135

;; The character at the cursor, while a cursor of the program's or the checkerboard is shown in its place; between
;; blinks, whichever of the two the screen does not show.
HiddenCharacter = $E10136

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <Apple2gsMonitor:CheckCursorTaken> clears it.
OutputState = $E10137

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = $E10138

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = $E10139

;; The bank of the address before a command's "<", or of the number just typed.
TypedBank = $E1013E

;; The bank of a command's destination, which "<" sets: the bank of <Address4>.
DestinationBank = $E1013F

;; Bit 7: whether the Option key was down when the firmware reset the keyboard.
;;
;; The Monitor's commands use the byte for a number's fourth byte later.
OptionKeyAtPowerUp = $E10141

;; Counts down to the cursor's next blink. <StartBlink> sets it.
BlinkCount = $E10145

;; The event the Event Manager gives <EventKeys::GetKeyEvent>: its kind, a word.
EventKind = $E10158

;; The event's message, which comes right after its kind and is two words: the key, for a key event.
EventMessage = $E1015A

;; The heartbeat task that copies text page two, for <Apple2gsMonitor:ToggleTextPage2Copy>. The firmware builds it in
;; memory at reset.
TextPage2Task = $E10170

;; Bits 7-6 of a byte of the ADB microcontroller's memory, $E8, which ROM 03 reads at power-up.
MicrocontrollerFlags = $E101A5

;; Where the AppleTalk network is: 0 for nowhere, 1 for the printer port and 2 for the modem port.
NetworkPort = $E101C1

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; The Control Panel's cursor flash rate, 0 (the slowest) to 4.
SettingCursorFlash = $E102EE

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FE0010

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as
;; <Apple2gsMonitor:DispatchFunction>.
SetFirmwareVectors = $FF7600

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

;; `PR#3`'s entry: sets V, which makes the common entry initialize the 80-column firmware before printing A.
;;
;; At $C300.
;; In: A = the character to print
;; Also: BASICINT (IIEROM82, IIETRM85), CN00 (IIEROM82, IIETRM85)
BasicInitialize = $FFC300

;; The input hook's entry, which the Monitor's input hook reaches after `IN#3` or `PR#3`: carry set, V clear.
;;
;; At $C305. Its sec ($38), and the clc ($18) of <BasicOutput> at $C307, are two of the bytes a Pascal 1.1 card is
;; recognized by.
;; In: A = the character under the cursor
;; Out: A = the key
;; Also: BASICIN (IIEROM82, IIETRM85)
BasicInput = $FFC305

;; The output hook's entry, which the Monitor's output hook reaches after `PR#3`: carry clear, V clear.
;;
;; At $C307.
;; In: A = the character to print
;; Also: BASICOUT (IIEROM82, IIETRM85)
BasicOutput = $FFC307

;; The Pascal 1.1 firmware protocol's signature: the generic byte, then the device's.
;;
;; At $C30B. With the $38 at $C305 and the $18 at $C307, it tells Pascal that slot 3 holds an 80-column card.
PascalSignature = $FFC30B

;; The Pascal 1.1 protocol's entries, as offsets in page $C3: init, read, write and status.
;;
;; At $C30D.
PascalOffsets = $FFC30D

;; Copies memory between main and auxiliary RAM (<CopyMainAux>).
;;
;; At $C311.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: AUXMOVE (IIETRM85, IIGSFR87)
AuxMove = $FFC311

;; Jumps to <TransferAddress> with main or auxiliary memory read and written, and the main or auxiliary zero page and
;; stack.
;;
;; At $C314. The address is pushed and stored again once the memory is switched, so that the bank the jump reads it from
;; holds it. A, X and Y reach the target as they were.
;; In: TransferAddress/TransferAddressHigh = the target, carry = set to run in auxiliary memory, clear for main,
;;     overflow = set for the auxiliary zero page and stack, clear for main's
;; Also: XFER (IIETRM85, IIGSFR87)
AuxTransfer = $FFC314

.scope AuxTransfer

;; Stores the address in this bank, then picks the zero page and stack by V.
;; Also: XFERZP (IIETRM85)
StoreAddress = $FFC327

;; Goes to the target.
;; Also: JMPDEST (IIETRM85)
Jump = $FFC338

.endscope

.scope CharacterIo continued

;; The entry <BasicInitialize>, <BasicInput> and <BasicOutput> share: saves the registers and claims the $C800 ROM,
;; then initializes the firmware (V set) or goes on to input (carry set) or output.
;;
;; It saves A in <EightyColumns::CurrentCharacter> and pushes Y and X. When <ExpansionRomSlot>'s bit 7 is clear, which
;; the Monitor's <Apple2gsMonitor:Escape::ReadKeyAllowEscape> does before it reads a key, it sets <MODE_ESCAPES>. Input
;; while <EightyColumns::Mode>'s bit 7 is set, as it is once the firmware has quit (the mode is then $FF) and while
;; Pascal uses it, goes to the Monitor's <Monitor:KeyboardIn> instead, which becomes the input hook.
;; In: A = the character, carry and overflow = as the entry set them
;; Also: BASICENT (IIEROM82, IIETRM85)
Enter = $FFC33B

.endscope

.scope CharacterIo continued
.scope Enter

;; Claims the $C800 ROM, then goes by V and the carry.
;; Also: BASICENT2 (IIEROM82), NOGETLN (IIETRM85)
ClaimRom = $FFC34B

;; Input or output, in the $C800 ROM.
;; Also: JC8 (IIETRM85)
ToInputOrOutput = $FFC363

;; Initializes the firmware, after `PR#3`.
;; Also: JBASINIT (IIEROM82, IIETRM85)
ToInitialize = $FFC366

.endscope
.endscope

;; The Pascal 1.1 firmware protocol's routines: the four entries <PascalOffsets> points to (init, read, write and
;; status), the routines they run in the $C800 ROM, and Pascal 1.0's hooks at fixed addresses there.
.scope Pascal

;; Pascal's init entry: claims the $C800 ROM, then runs <Init>.
;; Out: X = 0
;; Also: JPINIT (IIEROM82, IIETRM85)
InitEntry = $FFC369

;; Pascal's read entry: claims the $C800 ROM, then runs <Read>.
;; Out: A = the key, with bit 7 clear, X = 0, or <SLOT3_ROM_PAGE> for Pascal 1.0
;; Also: JPREAD (IIEROM82, IIETRM85)
ReadEntry = $FFC36F

;; Pascal's write entry: claims the $C800 ROM, then runs <Write>.
;; In: A = the character
;; Out: X = 0
;; Also: JPWRITE (IIEROM82, IIETRM85)
WriteEntry = $FFC375

;; Pascal's status entry: request 0 asks whether output is ready, which it always is, and request 1 whether a key is
;; waiting.
;; In: A = the request
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for another request, carry = set when ready, clear when not or for another
;;     request
;; Keeps: Y
;; Also: JPSTAT (IIEROM82, IIETRM85)
StatusEntry = $FFC37B

.endscope

.scope Pascal continued
.scope StatusEntry

;; Also: PIORDY (IIETRM85)
Ready = $FFC389

;; Also: PSTERR (IIETRM85)
BadRequest = $FFC38B

;; Also: PNOTRDY (IIETRM85)
NotReady = $FFC38D

.endscope
.endscope


;; Records in <ExpansionRomSlot> that the built-in $C800 ROM is in, then reads <ExpansionRomOff> to release every slot's
;; $C800 ROM, so that the next fetch from page $C3 selects the built-in one.
;; Out: X = the byte read
;; Keeps: A, Y
;; Also: SETC8 (IIEROM82, IIETRM85)
ClaimExpansionRom = $FFC38F

;; Copies the bytes from A1 to A2 to A4, from main memory (bank $00) to auxiliary memory (bank $01) or back, for
;; <AuxMove>, with a block move at the fast speed.
;;
;; The state register's main memory is selected for the move, so that bank $00 is main memory, and is put back after it.
;; Apple's listing of the IIe calls it MOVE, as the Monitor's <Apple2gsMonitor:MoveMemory> is called in the Monitor's
;; own listing.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: MOVE (IIEROM82, IIETRM85)
CopyMainAux = $FFC398

.scope CopyMainAux

;; Carry clear: reads auxiliary, writes main.
;; Also: MOVEC2M (IIEROM82, IIETRM85)
AuxToMain = $FFC3CB

;; A4 moves past the copy and A1 past A2, then everything goes back.
;; Also: MOVERET (IIEROM82, IIETRM85)
Done = $FFC3CE

.endscope


;; Starts counting to the cursor's next blink, by the Control Panel's setting: 9 for the slowest rate down to 1 for the
;; fastest.
;;
;; <WaitWithCursor> counts one for each 256 times it looks for a key.
;; Out: BlinkCount = the count, A = the count
;; Keeps: X, Y
StartBlink = $FFC3EA

;; The arrow keys, left, right, down and up, which the firmware function of <Apple2gsMonitor:Escape::ReadEscapeKey>
;; turns into the escape-mode letters J, K, M and I.
;; Also: ESCIN (IIEROM82, IIETRM85)
ArrowKeys = $FFC3FA

.scope Pascal continued

;; Pascal 1.0's init hook: goes to <Pascal::Init10>.
;;
;; At $C800. Apple's listing says the three hooks at $C800, $C84D and $C9AA are only used by Pascal 1.0.
Init10Entry = $FFC800

.endscope

.scope CharacterIo continued

;; Starts the firmware for BASIC, for `PR#3`: the Monitor in the language card made the ROM's, the hooks, the
;; firmware's own cursor and mode, and 80 columns with the alternate characters. Then the window is homed and cleared,
;; and the character printed.
;;
;; <CharacterIo::Enter> jumps here, with the caller's Y and X on the stack.
;; In: EightyColumns::CurrentCharacter = the character to print once started
;; Also: BASICINIT (IIEROM82, IIETRM85)
Initialize = $FFC803

.endscope


;; Points the output hook at <BasicOutput> and the input hook at <BasicInput>.
;; Keeps: X, Y
;; Entry:
;;   Input = points only the input hook; the function behind the Monitor's <Apple2gsMonitor:SetHook> goes here
;; Also: C3HOOKS (IIETRM85)
SetSlot3Hooks = $FFC82A

.scope SetSlot3Hooks

;; Points the input hook at <BasicInput>.
;; Also: C3IN (IIETRM85)
Input = $FFC832

.endscope


;; Waits for a key, counting <RandomSeed>/<RandomSeedHigh> up meanwhile, and takes it.
;; Out: A = the key, with its high bit set
;; Keeps: X, Y
;; Also: GETKEY (IIEROM82, IIETRM85)
WaitForKey = $FFC83B

.scope WaitForKey

;; Takes a key when there is one.
;; Also: GETK2 (IIEROM82, IIETRM85)
Poll = $FFC841

.endscope


;; The initials of the firmware's author, which nothing reads.
AuthorInitials = $FFC847

.scope Pascal continued

;; Pascal 1.0's read hook: goes to <Pascal::ReadEntry>.
;;
;; At $C84D.
Read10Entry = $FFC84D

.endscope

.scope CharacterIo continued

;; The output function in 80 columns: prints the character in A, with Y back from
;; <SavedOutputY>, then goes on as <CharacterIo::InputKey> does.
;; In: A = the character
;; Out: A = the character
;; Also: BOUT (IIEROM82, IIETRM85)
Output = $FFC850

;; The function behind the Monitor's <Monitor:KeyboardIn>, in 80 columns: saves the character, Y and X, then
;; <CharacterIo::InputOrOutput> with the carry set.
;; In: A = the character under the cursor
;; Out: A = the key
;; Also: BIN (IIETRM85)
InputKey = $FFC854

;; The shared path of the hooks and the functions: <CharacterIo::Input> with the carry set, else
;; <CharacterIo::Print>.
;;
;; <CharacterIo::Enter> jumps here, with the caller's Y and X on the stack.
;; Also: C8BASIC (IIEROM82, IIETRM85)
InputOrOutput = $FFC85A

;; Prints <EightyColumns::CurrentCharacter>: makes it the cursor after Control-^, performs a control character, unless
;; they are off, or displays any other.
;;
;; A return while Control-S waits in the keyboard pauses until another key; a Control-C is left in the keyboard
;; for BASIC to find. <CharacterIo::Initialize> branches here.
;; Also: BPRINT (IIEROM82, IIETRM85)
Print = $FFC85C

.endscope

.scope CharacterIo continued
.scope Print

;; Waits for the key after Control-S, and clears it unless it is Control-C.
;; Also: KBDWAIT (IIEROM82, IIETRM85)
WaitForResume = $FFC872

;; Makes it the cursor, performs a control character, below the space, or displays any other.
;; Also: NOWAIT (IIEROM82, IIETRM85)
NoWait = $FFC87E

.endscope
.endscope

.scope CharacterIo continued

;; Displays <EightyColumns::CurrentCharacter> at the cursor, in the current video, and moves the cursor right,
;; starting a new line (<Control::CarriageReturn>) at the window's right edge.
;; Also: BPNCTL (IIEROM82, IIETRM85)
Display = $FFC89F

;; Ends an output: clears <MODE_ESCAPES>.
;; Also: CTLON (IIETRM85)
EndOutput = $FFC8B0

;; The common exit of BASIC's input and output: the Monitor's <CursorColumn> and the firmware's last from the
;; firmware's column, or 0 in 80 columns; the caller's X and Y back, and A = <EightyColumns::CurrentCharacter>.
;; Out: A = the character or key, X and Y = the caller's
;; Also: BIORET (IIEROM82, IIETRM85)
Finish = $FFC8B5

.endscope

.scope CharacterIo continued
.scope Finish

;; Stores the column in <CursorColumn> and <EightyColumns::LastCursorColumn>, then returns.
;; Also: SETALL (IIETRM85)
StoreColumn = $FFC8BF

.endscope
.endscope

.scope CharacterIo continued

;; BASIC's input: puts back the character the Monitor's cursor replaced, then reads a key with the cursor shown.
;;
;; Without <MODE_ESCAPES> the key is returned as it is. With it, a return clears the bit, the right arrow
;; (Control-U) returns the character under the cursor, and the escape key enters <CharacterIo::EscapeMode>.
;; In: EightyColumns::CurrentCharacter = the character under the Monitor's cursor
;; Entry:
;;   NextKey = reads the next key; <CharacterIo::EscapeMode> returns here
;; Also: BINPUT (IIEROM82, IIETRM85)
Input = $FFC8CA

.endscope

.scope CharacterIo continued
.scope Input

;; Reads a key, with the cursor shown while it waits.
;; Also: B_INPUT (IIEROM82, IIETRM85)
NextKey = $FFC8D4

;; The escape key enters escape mode; the right arrow takes the character under the cursor.
;; Also: NOTACR (IIETRM85)
NotReturn = $FFC8F0

.endscope
.endscope

.scope CharacterIo continued

;; Escape mode: shows the escape cursor, reads a key, makes it uppercase and performs its code from
;; <CharacterIo::EscapeCodes>, staying in escape mode when the code has <CharacterIo::ESCAPE_STAY>.
;;
;; Of the keys not in <CharacterIo::EscapeKeys>, Control-Q quits the firmware and returns Control-X as the key,
;; Control-E and Control-D turn the control characters on and off (<MODE_CONTROLS_OFF>), and any other ends escape
;; mode.
;; Also: ESCAPING (IIEROM82, IIETRM85)
EscapeMode = $FFC902

.endscope

.scope CharacterIo continued
.scope EscapeMode

;; Compares the key with one entry, from the end.
;; Also: ESC2 (IIEROM82, IIETRM85)
Compare = $FFC912

;; Performs the entry's code, then stays in escape mode or reads the next key.
;; Also: ESC3 (IIEROM82, IIETRM85)
Perform = $FFC91C

;; Control-Q: quits the firmware, and returns Control-X as the key.
;; Also: ESCSPEC (IIEROM82, IIETRM85)
Special = $FFC92B

;; Control-E: turns the control characters on.
;; Also: ESCSP1 (IIETRM85)
ControlsOn = $FFC93E

;; Stores the mode.
;; Also: ESCSP2 (IIETRM85)
StoreMode = $FFC944

;; Leaves escape mode for the next key.
;; Also: ESCNONE (IIEROM82), ESCSP3 (IIETRM85)
Done = $FFC947

;; Control-D: turns the control characters off; any other key just leaves escape mode.
;; Also: ESCSP4 (IIETRM85)
ControlsOff = $FFC949

.endscope
.endscope

.scope CharacterIo continued

;; The control code each of <CharacterIo::EscapeKeys> performs, with <CharacterIo::ESCAPE_STAY>.
;; Also: ESCCHAR (IIEROM82, IIETRM85)
EscapeCodes = $FFC951

;; The escape-mode keys, with their high bits clear, which <CharacterIo::EscapeMode> looks up.
;; Also: ESCTAB (IIEROM82, IIETRM85)
EscapeKeys = $FFC962

.endscope


;; Brings the firmware's cursor up to date with the Monitor's: the line from <Apple2gsMonitor:CV>, then the column
;; (<SyncColumn>).
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
;; Also: CSETUP (IIETRM85)
SyncCursor = $FFC973

;; Brings the firmware's column up to date with the Monitor's: <CursorColumn> unless it is the one the firmware stored
;; last, and 0 when it is not inside the window.
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
SyncColumn = $FFC978

.scope SyncColumn

;; The column 0 unless it is inside the window.
;; Also: CS2 (IIETRM85)
CheckColumn = $FFC982

.endscope


;; Moves the cursor to column Y, for the firmware and the Monitor, whose <CursorColumn> is 0 in 80 columns.
;; In: Y = the column
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
StoreColumn = $FFC988

;; The function that moves the cursor left, for the Monitor's <Apple2gsMonitor:Backspace>.
;; Out: A = the column, negative when the cursor was in the first one and is now at column 255, Y = A
;; Keeps: X
;; Entry:
;;   Store = moves the cursor to column Y
CursorLeft = $FFC99B

.scope CursorLeft

;; Moves the cursor to column Y.
Store = $FFC99F

.endscope


;; The function that moves the cursor to the window's last column, for the Monitor's <Apple2gsMonitor:Backspace>.
;; In: A = the window's width
;; Out: A = the column, Y = A
;; Keeps: X
CursorToLineEnd = $FFC9A4

.scope Pascal continued

;; Pascal 1.0's write hook: writes <EightyColumns::CurrentCharacter> through <Pascal::WriteEntry>.
;;
;; At $C9AA.
Write10Entry = $FFC9AA

;; Starts the firmware for Pascal 1.0: as <Pascal::Init>, with <MODE_PASCAL10> too.
;;
;; <Pascal::Init10Entry> jumps here.
;; Out: X = 0
;; Also: PINIT1_0 (IIEROM82, IIETRM85)
Init10 = $FFC9B0

;; Starts the firmware for Pascal: the mode, 80 columns, the alternate characters, the firmware's own cursor, Pascal's
;; video and the window cleared, then the cursor shown.
;;
;; <Pascal::InitEntry> jumps here.
;; Out: X = 0
;; Entry:
;;   SetMode = starts with the mode in A; <Pascal::Init10> branches here
;; Also: PINIT (IIEROM82, IIETRM85)
Init = $FFC9B4

.endscope

.scope Pascal continued
.scope Init

;; Starts with the mode in A.
;; Also: PINIT2 (IIEROM82, IIETRM85)
SetMode = $FFC9B6

.endscope
.endscope

.scope Pascal continued

;; Pascal's read: waits for a key and returns it with its high bit clear.
;;
;; <Pascal::ReadEntry> jumps here.
;; Out: A = <EightyColumns::CurrentCharacter> = the key, with its high bit clear; X = 0, or <PASCAL10_READ_X> for
;;   Pascal 1.0
;; Also: PREAD (IIEROM82, IIETRM85)
Read = $FFC9D0

.endscope

.scope Pascal continued
.scope Read

;; Returns the key.
;; Also: PREADRET2 (IIEROM82, IIETRM85)
Done = $FFC9E6

.endscope
.endscope

.scope Pascal continued

;; Pascal's write: takes a GOTOXY's column or line, performs a control character, or displays any other and moves
;; the cursor right, to the next line's start at the window's right edge. Then the line's base is saved and the
;; cursor shown.
;;
;; <Pascal::WriteEntry> jumps here.
;; In: A = the character
;; Out: X = 0
;; Entry:
;;   SaveBase = saves <TextBase>/<TextBaseHigh>, then shows the cursor; <Pascal::GotoXY>, <Pascal::WriteControl> and
;;     <Pascal::Init> go here
;;   ShowCursor = shows the cursor, X = 0; <Pascal::StoreGotoColumn> goes here
;; Also: PWRITE (IIEROM82, IIETRM85)
Write = $FFC9EA

.endscope

.scope Pascal continued
.scope Write

;; Stores the character and moves the cursor right, to the next line's start at the window's right edge.
;; Also: PWRI (IIETRM85)
Store = $FFCA06

;; Saves <TextBase>/<TextBaseHigh> for the next call, then shows the cursor.
;; Also: DOBASL (IIETRM85)
SaveBase = $FFCA17

;; Shows the cursor and returns X = 0.
;; Also: PWRITERET (IIEROM82, IIETRM85)
ShowCursor = $FFCA21

;; The return, whose opcode, $60, is the mask the control character test uses.
;; Also: PRTS (IIETRM85)
RangeMask = $FFCA26

.endscope
.endscope

.scope Pascal continued

;; A GOTOXY's next character, less <GOTOXY_BIAS>: its column first, then its line, which moves the cursor and ends
;; the GOTOXY.
;; In: X = the character
;; Also: GETX (IIETRM85)
GotoXY = $FFCA27

;; Pascal's control characters: Control-^ starts a GOTOXY; any other is performed.
;; In: X = the code
;; Also: PCTL (IIETRM85)
WriteControl = $FFCA4B

.endscope

.scope Pascal continued
.scope WriteControl

;; Control-^: sets <MODE_GOTOXY>, with the column not yet received.
;; Also: STARTXY (IIEROM82, IIETRM85)
StartGotoXY = $FFCA58

.endscope
.endscope

.scope Pascal continued

;; Stores A as the GOTOXY's column, then shows the cursor. <Pascal::GotoXY> branches here.
;; Also: PSETX (IIETRM85)
StoreGotoColumn = $FFCA5F

.endscope


;; Sets <TextBase>/<TextBaseHigh> to a text row's address on page one, without the window.
;; In: A = the row, 0-23
;; Out: A = the address's low byte, carry = clear
;; Keeps: X, Y
;; Also: BASCALC (IIETRM85)
RowBase = $FFCA64

.scope RowBase

;; Stores the low byte and multiplies its third by five.
;; Also: BSCLC2 (IIEROM82, IIETRM85)
StoreLow = $FFCA73

.endscope

.scope Control continued

;; Performs a control character for BASIC's output: as <Control::Perform>, but while <MODE_CONTROLS_OFF> or
;; <MODE_ESCAPES> is set only the codes with <Control::RUNS_WHEN_DISABLED>.
;; In: A = the code, $00-$1F
;; Out: carry = clear when a handler ran, set when the code has none or is off
;; Keeps: A, Y
;; Also: CTLCHAR0 (IIETRM85)
PerformUnlessDisabled = $FFCA7C

;; Performs a control character at the firmware's cursor, through its handler in <Control::HandlersLow> and
;; <Control::HandlersHigh>; a 0 in <Control::HandlersHigh> means no handler.
;; In: A = the code, $00-$1F
;; Out: carry = clear when a handler ran, set when the code has none
;; Keeps: A, Y
;; Also: CTLCHAR (IIEROM82, IIETRM85)
Perform = $FFCA7F

.endscope

.scope Control continued
.scope Perform continued

;; No handler, or the control characters are off: the carry set.
;; Also: CTLCHARX (IIEROM82, IIETRM85)
NotHandled = $FFCA9F

;; Also: CTLGO (IIETRM85)
Reload = $FFCAA2

;; Runs the handler, with its page's bit 7 back, then the carry clear.
;; Also: CTLGO0 (IIETRM85)
Handle = $FFCAA5

;; Y and A back.
;; Also: CTLRET (IIEROM82, IIETRM85)
Done = $FFCAAB

.endscope
.endscope

.scope Control continued

;; Goes to the handler of control code Y: pushes its page from A and its low byte minus one from
;; <Control::HandlersLow>, and returns into it.
;; In: A = the handler's page, Y = the code, <Control::FIRST_CODE> or above
;; Also: CTLXFER (IIEROM82, IIETRM85)
Jump = $FFCAAE

;; Control-E: shows Pascal's cursor, clearing <MODE_CURSOR_OFF>; outside Pascal it does nothing.
;; Keeps: X, Y
;; Entry:
;;   StoreMode = stores A as the mode; <Control::CursorOff> branches here
;;   Done = returns; <Control::CursorOff> branches here
;; Also: X_CUR_ON (IIETRM85)
CursorOn = $FFCAB4

.endscope

.scope Control continued
.scope CursorOn

;; Stores A as the mode.
StoreMode = $FFCABB

;; Returns.
;; Also: CURON_X (IIETRM85)
Done = $FFCABE

.endscope
.endscope

.scope Control continued

;; Control-F: hides Pascal's cursor, setting <MODE_CURSOR_OFF>; outside Pascal it does nothing.
;; Keeps: X, Y
;; Also: X_CUR_OFF (IIETRM85)
CursorOff = $FFCABF

;; Control-G: rings the bell, with ROM in the language card area for the Monitor's <Apple2gsMonitor:RingBell::Always>.
;; Keeps: X
;; Also: X_BELL (IIEROM82, IIETRM85)
Bell = $FFCAC8

;; Control-H: moves the cursor left; from the first column, to the last of the line above, or of the same line on
;; the window's top line.
;; Also: X_BS (IIEROM82, IIETRM85)
Left = $FFCAD9

.endscope

.scope Control continued
.scope Left

;; Returns.
;; Also: BSDONE (IIEROM82, IIETRM85)
Done = $FFCAE9

.endscope
.endscope

.scope Control continued

;; Control-M: a carriage return: the cursor to the first column and, outside Pascal, down a line.
;; Also: X_CR (IIEROM82, IIETRM85)
CarriageReturn = $FFCAEA

.endscope

.scope Control continued
.scope CarriageReturn

;; Also: X_CRRET (IIEROM82, IIETRM85)
Done = $FFCAF2

.endscope
.endscope

.scope Control continued

;; Control-Y: homes the cursor, to the window's top line and the first column.
;; Also: X_EM (IIEROM82, IIETRM85)
Home = $FFCAF3

;; Control-\: moves the cursor right, to the next line's start at the window's right edge, or in Pascal to its own
;; line's start.
;; Also: X_FS (IIEROM82, IIETRM85)
Right = $FFCAFD

.endscope

.scope Control continued
.scope Right

;; Also: X_FSRET (IIEROM82, IIETRM85)
Done = $FFCB0A

.endscope
.endscope

.scope Control continued

;; Control-_: moves the cursor up a line, unless it is on the window's top line.
;; Also: X_US (IIEROM82, IIETRM85)
Up = $FFCB0B

;; Control-N: normal text, and in Pascal <MODE_INVERSE> cleared.
;; Keeps: X
;; Also: X_SO (IIEROM82, IIETRM85)
Normal = $FFCB16

.endscope

.scope Control continued
.scope Normal

;; The normal mask.
;; Also: X_SO1 (IIETRM85)
SetNormal = $FFCB1D

.endscope
.endscope

.scope Control continued

;; Control-O: inverse text, and in Pascal <MODE_INVERSE> set.
;; Keeps: X
;; Also: X_SI (IIEROM82, IIETRM85)
Inverse = $FFCB21

.endscope

.scope Control continued
.scope Inverse

;; The inverse mask.
;; Also: X_SI1 (IIETRM85)
SetInverse = $FFCB28

.endscope
.endscope

.scope Control continued

;; Stores the mode and <InverseMask>.
;; In: A = the mode, Y = the mask
;; Keeps: X
;; Entry:
;;   Done = returns; <Control::Up> branches here
;; Also: STUFFINV (IIEROM82, IIETRM85)
StoreVideo = $FFCB2A

.endscope

.scope Control continued
.scope StoreVideo

;; Returns.
;; Also: X_USRET (IIETRM85)
Done = $FFCB2F

.endscope
.endscope

.scope Control continued

;; Control-^: makes the next character printed the cursor.
;; Out: OutputState = <TAKE_CURSOR>
;; Keeps: X, Y
TakeCursor = $FFCB30

;; The handlers' low bytes, less one, from <Control::FIRST_CODE>. The last five of them, the low bytes for
;; Control-[ to Control-_, are <Control::HandlersHigh>' first bytes.
;; Also: CTLADL (IIEROM82, IIETRM85)
HandlersLow = $FFCB37

;; The handlers' pages, with <Control::RUNS_WHEN_DISABLED> for bit 7, for codes $00-$1F; 0 means no handler. The
;; first <Control::FIRST_CODE> bytes, for codes without handlers, are never read as pages: they end
;; <Control::HandlersLow>.
;; Also: CTLADH (IIEROM82, IIETRM85)
HandlersHigh = $FFCB4D

;; Control-V: scrolls the window down a line.
;; Also: SCROLLDN (IIEROM82, IIETRM85)
ScrollDown = $FFCB6D

;; Control-J: moves the cursor down a line, scrolling the window up from its bottom line.
;; Also: X_LF (IIEROM82, IIETRM85)
LineFeed = $FFCB71

.endscope

.scope Control continued
.scope LineFeed

;; Below the window: back to its bottom line, then the window scrolled up.
;; Also: X_LF2 (IIEROM82, IIETRM85)
AtBottom = $FFCB7F

.endscope
.endscope

.scope Control continued

;; Control-W: scrolls the window up a line and clears its bottom line.
;; Keeps: X
;; Also: SCROLLUP (IIEROM82, IIETRM85)
ScrollUp = $FFCB84

;; Scrolls the window a line at the fast speed (<ScrollLines>).
;; In: Y = <SCROLL_UP> or <SCROLL_DOWN>
;; Keeps: X
Scroll = $FFCB86

;; Scrolls the window a line, clears the line it leaves empty, and computes the cursor line's base.
;;
;; Each line is copied from its neighbor. In 80 columns the auxiliary and main halves of each line are copied
;; apart, with <WindowWidth> set for the while to the bytes of a half, which depend on whether <WindowLeft> and the
;; width are odd.
;; In: Y = <SCROLL_UP> or <SCROLL_DOWN>
;; Keeps: X
;; Also: SCROLL1 (IIEROM82), SCROLLIT (IIETRM85)
ScrollLines = $FFCB97

.endscope

.scope Control continued
.scope ScrollLines continued

;; The half width is one less when the left edge and the width are both even.
;; Also: CHKRT (IIETRM85)
OddLeft = $FFCBB0

;; Also: GETST (IIETRM85)
SetWidth = $FFCBB9

;; Keeps the flags for each line: negative = 80 columns, and in 80 columns overflow = an odd left edge and carry =
;; an odd left edge plus width. Then the first line copied into: the window's top going up, its bottom line going
;; down.
;; Also: GETST1 (IIETRM85)
Direction = $FFCBBE

;; Also: SETDBAS (IIETRM85)
FirstLine = $FFCBC7

;; The line just computed is the next one copied into.
;; Also: SCRLIN (IIETRM85)
NextLine = $FFCBCB

;; The line copied from.
;; Also: SETSRC (IIETRM85)
SourceLine = $FFCBDD

;; Also: SCRLEVEN (IIETRM85)
CopyAux = $FFCBED

;; Byte 0 of the auxiliary half, which is outside the window when its left edge is odd.
;; Also: SCRLFT (IIETRM85)
AuxColumn0 = $FFCBF4

;; Then the main half, one byte shorter when the left edge plus the width is odd.
;; Also: SKPLFT (IIETRM85)
MainHalf = $FFCBFA

;; The main half's bytes.
;; Also: SCRLODD (IIETRM85)
CopyMain = $FFCC01

;; The next byte of the main half.
;; Also: SKPRT (IIETRM85)
NextMain = $FFCC05

;; Down: the line above, until the window's top.
;; Also: SCRLDN (IIETRM85)
Down = $FFCC0A

;; The width back, the empty line cleared, the cursor line's base, and X back.
;; Also: SCRLL3 (IIETRM85)
Finish = $FFCC0F

.endscope
.endscope

.scope Control continued

;; Control-K: clears from the cursor to the end of its line, then each line below it in the window.
;; Keeps: X
;; Also: X_VT (IIEROM82, IIETRM85)
ClearToEndOfWindow = $FFCC1B

.endscope

.scope Control continued
.scope ClearToEndOfWindow

;; One line below.
;; Also: X_VTLOOP (IIEROM82, IIETRM85)
NextLine = $FFCC23

;; Also: X_VTNEXT (IIEROM82, IIETRM85)
CheckLine = $FFCC29

.endscope
.endscope

.scope Control continued

;; Control-L: homes the cursor and clears the window.
;; Keeps: X
;; Also: X_FF (IIEROM82, IIETRM85)
HomeAndClear = $FFCC37

;; Control-Z: clears the cursor's line across the window.
;; Out: carry = set
;; Keeps: X
;; Also: X_SUB (IIEROM82, IIETRM85)
ClearLine = $FFCC3C

;; Control-]: clears from the cursor to the end of its line.
;; Out: carry = set
;; Keeps: X
;; Also: X_GS (IIEROM82, IIETRM85)
ClearToEndOfLine = $FFCC40

;; Stores blanks from column Y to the window's right edge: $A0, or $20 when <InverseMask> says inverse. In 80
;; columns <Fill80> stores them.
;;
;; In 40 columns it stores the first blank before it compares, so it stores one at Y even when Y is at the edge
;; or past it.
;; In: Y = the column
;; Out: carry = set
;; Keeps: X
;; Entry:
;;   Store40 = the 40-column loop, with A = the blank: the firmware's 40-column clearing jumps here
;; Also: X_GSEOLZ (IIEROM82, IIETRM85)
ClearLineFrom = $FFCC43

.endscope

.scope Control continued
.scope ClearLineFrom

;; Stores the blank in A from column Y to the window's right edge, in 40 columns.
;; In: A = the blank, Y = the column
;; Also: CLR40 (IIETRM85)
Store40 = $FFCC4E

.endscope
.endscope

.scope Columns continued

;; Blanks columns 40-79 of the 80-column line at <TextBase>, through <Fill80>: normal blanks, or inverse ones when
;; <InverseMask> says so.
;; Out: carry = set
;; Keeps: X
;; Also: CLRHALF (IIEROM82, IIETRM85)
ClearRightHalf = $FFCC56

.endscope


;; Stores a character in an 80-column line's columns from Y to the window's right edge, alternating between the
;; auxiliary memory's even columns and the main memory's odd ones.
;;
;; The columns are the window's, from <WindowLeft>; an odd left edge starts the line in main memory.
;; In: A = the character, Y = the column
;; Out: carry = set
;; Keeps: A, X
;; Entry:
;;   Aux = stores from an auxiliary byte: Y = the byte, X = minus the columns to store, and the caller's X
;;     on the stack; keeps A
;; Also: CLR80 (IIETRM85)
Fill80 = $FFCC61

.scope Fill80

;; Also: CLR0 (IIETRM85)
Start = $FFCC75

;; Stores in an auxiliary byte, then in the main byte after it.
;; In: A = the character, Y = the byte, X = minus the columns to store, and the caller's X on
;;     the stack
;; Also: CLR2 (IIETRM85)
Aux = $FFCC78

;; Also: CLR1 (IIETRM85)
Main = $FFCC83

.endscope

.scope Control continued

;; Control-Q, unless the Pascal protocol is active: converts the screen to 40 columns if 80 columns are on, then
;; goes to <FinishColumns>.
;; Keeps: X
;; Entry:
;;   Convert = the same without the Pascal check: <QuitFirmware> enters here
;; Also: X_DC1 (IIEROM82, IIETRM85)
Columns40 = $FFCC8C

.endscope

.scope Control continued
.scope Columns40

;; Converts the screen to 40 columns if 80 columns are on, whether or not the Pascal protocol is active.
;; Also: X_DC1A (IIETRM85)
Convert = $FFCC91

.endscope
.endscope

.scope Control continued

;; Control-R: when 80 columns are off, converts the screen to 80 columns, then goes to <FinishColumns>.
;; Keeps: X
;; Also: X_DC2 (IIEROM82, IIETRM85)
Columns80 = $FFCC9E

;; Finishes 40 or 80 columns: the window's left edge added into the cursor's column, which 40 columns keep at 39
;; at most, the Monitor's <::CursorColumn> to match, the line's base, and the full window and its top.
;; Keeps: X
;; Also: X_DC1B (IIETRM85)
FinishColumns = $FFCCA6

.endscope

.scope Control continued
.scope FinishColumns

;; The column, for the firmware and the Monitor.
;; Also: X_DC1C (IIETRM85)
StoreColumn = $FFCCB7

.endscope
.endscope

.scope Control continued

;; Sets the full 40-column window, below the graphics when graphics are shown.
;; Keeps: X, Y
;; Also: DO40 (IIETRM85)
Window40 = $FFCCCB

;; Sets the window's top line: line 0, or line 20 when graphics are shown.
;; Keeps: X, Y
;; Entry:
;;   Done = the return <Columns40> and <Columns80> share
;; Also: SETTOP (IIETRM85)
SetWindowTop = $FFCCCE

.endscope

.scope Control continued
.scope SetWindowTop

;; Stores the top line.
;; Also: DO40A (IIETRM85)
StoreTop = $FFCCD7

;; The return <Columns40> and <Columns80> share.
;; Also: X_DC1RTS (IIEROM82, IIETRM85)
Done = $FFCCD9

.endscope
.endscope

.scope Control continued

;; Control-X: MouseText off, <MODE_MOUSETEXT_OFF>.
;; Keeps: X, Y
;; Also: MOUSEOFF (IIETRM85)
MouseTextOff = $FFCCDA

;; The escape key's code as a control character, Control-[: MouseText on, <MODE_MOUSETEXT_OFF> clear.
;; Keeps: X, Y
;; Also: MOUSEON (IIETRM85)
MouseTextOn = $FFCCE0

;; Control-U, unless the Pascal protocol is active: the full 40-column window, <QuitFirmware>, and the Monitor's
;; screen and keyboard hooks.
;; Keeps: X
;; Entry:
;;   SetInputHook = sets the input hook to the Monitor's <Monitor:KeyboardIn>: <CharacterIo::Enter> calls it
;; Also: X_NAK (IIEROM82, IIETRM85)
Quit = $FFCCE6

.endscope

.scope Control continued
.scope Quit

;; Sets the input hook to the Monitor's <Monitor:KeyboardIn>.
;; Keeps: X, Y
;; Also: SETKEYIN (IIETRM85)
SetInputHook = $FFCCF4

.endscope
.endscope

.scope Control continued

;; Sets the output hook to the Monitor's <Monitor:ScreenOut>.
;; Keeps: X, Y
;; Entry:
;;   Done = the return <Quit> branches to in the Pascal protocol
;; Also: SETCOUT1 (IIETRM85)
SetOutputHook = $FFCCFD

.endscope

.scope Control continued
.scope SetOutputHook

;; The return <Quit> branches to in the Pascal protocol.
;; Also: SKRTS (IIETRM85)
Done = $FFCD05

.endscope
.endscope


;; Sets the window to the whole 40-column screen: 40 columns by 24 lines from the top left.
;;
;; Out: A = 0, zero = set
;; Keeps: X, Y
;; Also: FULL40 (IIETRM85)
FullWindow40 = $FFCD06

;; Sets the window to the whole 80-column screen: 80 columns by 24 lines from the top left.
;;
;; Out: A = 0, zero = set
;; Keeps: X, Y
;; Entry:
;;   Store = sets the window A columns wide: <FullWindow40> enters here
;; Also: FULL80 (IIEROM82, IIETRM85)
FullWindow80 = $FFCD0A

.scope FullWindow80

;; Sets the window A columns wide, 24 lines, from the top left.
;; In: A = the width
;; Also: SAVWDTH (IIETRM85)
Store = $FFCD0C

.endscope


;; Leaves the 80-column firmware: the screen converted to 40 columns if 80 columns are on, the primary character set,
;; <MODE_INACTIVE> and the 40-column firmware's checkerboard cursor.
;;
;; Keeps: X
;; Also: QUIT (IIEROM82, IIETRM85)
QuitFirmware = $FFCD19

.scope QuitFirmware

;; The primary character set, and the firmware off.
;; Also: QUIT2 (IIETRM85)
Off = $FFCD21

.endscope

.scope Columns continued

;; Converts the screen from 80 to 40 columns, keeping columns 0-39 of each line, then turns 80STORE and 80 columns
;; off.
;;
;; It converts from the last line up to the window's top line, then computes the cursor line's base.
;; Keeps: X
;; Also: SCRN84 (IIEROM82, IIETRM85)
To40 = $FFCD2E

.endscope

.scope Columns continued
.scope To40

;; Also: SCR40 (IIEROM82), SCR1 (IIETRM85)
NextLine = $FFCD34

;; Column Y's byte is at Y/2: an even column's in auxiliary memory.
;; Also: SCR2 (IIETRM85)
NextColumn = $FFCD3A

;; Also: SCR3 (IIETRM85)
Main = $FFCD43

;; Turns 80STORE and 80 columns off, then goes to <Finish>.
;; Also: SCR40RET (IIEROM82), SCR4 (IIETRM85)
Done = $FFCD57

.endscope
.endscope

.scope Columns continued

;; Converts the screen from 40 to 80 columns, spreading columns 0-39 of each line over both halves and blanking
;; columns 40-79 with <ClearRightHalf>, then turns 80 columns on.
;;
;; It converts from the last line up to the window's top line, then computes the cursor line's base.
;; Keeps: X
;; Also: SCRN48 (IIEROM82, IIETRM85)
To80 = $FFCD5F

.endscope

.scope Columns continued
.scope To80

;; Also: SCR80 (IIEROM82), SCR5 (IIETRM85)
NextLine = $FFCD62

;; Column Y goes to byte Y/2: an even column's in auxiliary memory.
;; Also: SCR6 (IIETRM85)
NextColumn = $FFCD6B

;; Also: SCR7 (IIETRM85)
Main = $FFCD77

;; Turns 80 columns on.
;; Also: SCR80RET (IIEROM82), SCR9 (IIETRM85)
Done = $FFCD8F

.endscope
.endscope

.scope Columns continued

;; Finishes a conversion: computes the cursor line's base and takes X back from the stack, where <To40> and <To80>
;; push it.
;; Keeps: Y
;; Also: SCRNRET (IIEROM82, IIETRM85)
Finish = $FFCD92

.endscope


;; Computes the base of the cursor's line, the Monitor's <CV>, which it copies to <EightyColumns::CursorLine>.
;;
;; It adds the window's left edge, halved in 80 columns, where each byte of a half holds two columns.
;; Apple calls it VTAB, and the entry VTABZ: names left out of Also: because they are the Monitor's
;; <Monitor:VerticalTab> and <Monitor:SetLineBase>.
;; In: CV = the line
;; Out: TextBase/TextBaseHigh = the line's base, A = its low byte
;; Keeps: X, Y
;; Entry:
;;   Row = computes the base of line A
LineBase = $FFCD97

.scope LineBase

;; Computes the base of line A, with the window's left edge.
;; In: A = the line
;; Also: BASCALC2 (IIEROM82)
Row = $FFCD9C

;; Also: BASCLC3 (IIEROM82), VTAB40 (IIETRM85)
AddLeft = $FFCDA7

.endscope


;; Turns a lowercase letter into uppercase, and leaves every other character as it is.
;; In: A = the character
;; Out: A = the character, uppercase
;; Keeps: X, Y
;; Also: B_FIXCHR (IIEROM82), UPSHFT (IIETRM85)
Upshift = $FFCDAD

.scope Upshift

;; Also: UPSHFT2 (IIETRM85)
Done = $FFCDB7

.endscope

;; The firmware's access to the text screen: reading and writing the character at a column of the line at <TextBase>,
;; and the cursor drawn over the character under it.
;;
;; In 80 columns an even column is in auxiliary memory, which <Page2On> switches in while 80STORE is on, and an odd
;; one in main memory. The routines work in 40 columns too. With MouseText off, the writes put inverse capitals where
;; the alternate character set shows them, and the reads undo it.
.scope Screen

;; Reads the character at the cursor, after <SyncColumn>.
;; Out: A = the character
;; Keeps: X, Y
ReadAtCursor = $FFCDB8

;; Reads the character at window column Y of the line at <TextBase>.
;;
;; In 80 columns an even column on the screen is in auxiliary memory, which <Page2On> switches in with 80STORE on,
;; and an odd one in main memory. With the alternate character set, a code below $20, an inverse capital, comes back
;; as $40-$5F, as <WriteCharacter> was given it.
;; In: Y = the column
;; Out: A = the character
;; Keeps: X, Y
;; Also: PICK (IIEROM82, IIETRM85)
ReadCharacter = $FFCDBD

.endscope

.scope Screen continued
.scope ReadCharacter

;; Reads the byte in the half switched in, then main memory back.
;; Also: PICK2 (IIETRM85)
Read80 = $FFCDD2

;; With the alternate character set, an inverse capital back to $40-$5F.
;; Also: PICK3 (IIETRM85)
MouseText = $FFCDDA

;; Also: PICK4 (IIETRM85)
Done = $FFCDE5

.endscope
.endscope

.scope Screen continued

;; Stores a character at the cursor (<WriteAtCursor>), with bit 7 cleared when <InverseMask> says inverse.
;; In: A = the character
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
;; Also: STORCHAR (IIEROM82, IIETRM85)
StoreCharacter = $FFCDE7

;; Writes a character at the cursor, after <SyncColumn>.
;; In: A = the character
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: A, X
WriteAtCursor = $FFCDF3

;; Writes a character at window column Y of the line at <TextBase>, as <ReadCharacter> reads it.
;;
;; With <MODE_MOUSETEXT_OFF> and the alternate character set, an inverse capital given as $40-$5F is written as
;; $00-$1F, where that set shows inverse capitals instead of MouseText.
;; In: A = the character, Y = the column
;; Keeps: A, X, Y
;; Entry:
;;   Pushed = writes A, which the caller has pushed too
;; Also: STORIT (IIETRM85)
WriteCharacter = $FFCDF9

.endscope

.scope Screen continued
.scope WriteCharacter

;; Writes A, which the caller has pushed too.
;; In: A = the character, Y = the column, with the character on the stack
;; Keeps: X, Y
Pushed = $FFCDFA

;; Writes by the columns.
;; Also: STORE1 (IIETRM85)
Write = $FFCE13

;; Writes the byte in the half switched in, then main memory back.
;; Also: STORE2 (IIETRM85)
Write80 = $FFCE27

;; 40 columns: byte Y.
;; Also: STOR40 (IIEROM82, IIETRM85)
Write40 = $FFCE33

.endscope
.endscope

.scope Screen continued

;; Saves the character at the cursor in <EightyColumns::CurrentCharacter> and shows a "+" there in the opposite
;; video: the escape mode's cursor.
;; Keeps: A, X, Y
;; Entry:
;;   Store = writes A at the cursor, then takes A and Y back from the stack
;;   Done = takes A and Y back from the stack
;;   Return = returns
;; Also: ESCON (IIEROM82, IIETRM85)
ShowEscapeCursor = $FFCE37

.endscope

.scope Screen continued
.scope ShowEscapeCursor

;; Writes A at the cursor, then takes A and Y back from the stack, where the caller pushed Y, then A.
;; In: A = the character
;; Also: ESCRET (IIEROM82, IIETRM85)
Store = $FFCE43

;; Takes A and Y back from the stack, where the caller pushed Y, then A.
Done = $FFCE46

;; Returns: <FlipCursor> branches here when the cursor is hidden.
;; Also: INVX (IIETRM85)
Return = $FFCE48

.endscope
.endscope

.scope Screen continued

;; Puts the character saved in <EightyColumns::CurrentCharacter> back at the cursor.
;; Keeps: A, X, Y
;; Also: ESCOFF (IIEROM82, IIETRM85)
RestoreCharacter = $FFCE49

;; Pascal's cursor: flips bit 7 of the character at the cursor, which shows or hides it, unless <MODE_CURSOR_OFF> hides
;; the cursor.
;; Keeps: X, Y
;; Also: PASINV (IIETRM85)
FlipCursor = $FFCE53

.endscope

.scope Pascal continued

;; Sets up a Pascal call: the full 80-column window, <InverseMask> from <MODE_INVERSE>, and <TextBase> and <CV> from
;; <EightyColumns::SavedTextBase> and <EightyColumns::CursorLine>.
;; Keeps: X, Y
;; Also: PSETUP (IIEROM82, IIETRM85)
Setup = $FFCE69

.endscope

.scope Pascal continued
.scope Setup

;; Also: PSETUPRET (IIEROM82, IIETRM85)
RestoreBase = $FFCE79

.endscope
.endscope


;; Copies the Monitor, $F800-$FFFF, from ROM into the language card's RAM when RAM is being read, then puts back the
;; bank.
;;
;; The IIe's firmware tests and writes <Monitor:ModelId>, which tells whether the RAM has a Monitor already and whether it can
;; be written. Here the instructions address <ModelIdStandIn> in page zero instead, so they test and change that byte:
;; the copy is left out only when it holds <MODEL_ID_IIE>, it holds that afterward, and the RAM is always left enabled
;; for writing. The copy goes through <OutputHook>, which it leaves at $0000 for its caller to set.
;; Out: ModelIdStandIn = <MODEL_ID_IIE>, when RAM is being read
;; Also: COPYROM (IIEROM82, IIETRM85)
CopyMonitorToRam = $FFCE89

.scope CopyMonitorToRam

;; Whether RAM can be written: if the byte does not stick, the switch one on, which reads RAM without writing it. In
;; page zero it always does.
;; Also: BANK2 (IIETRM85)
CheckWrite = $FFCE9D

;; ROM read, RAM written (two reads), and the pointer from $F800.
;; Also: WRTENBL (IIETRM85)
Copy = $FFCEA9

;; Also: COPYROM2 (IIEROM82, IIETRM85)
CopyByte = $FFCEB7

;; Also: COPYRET (IIEROM82), ROMOK (IIETRM85)
Done = $FFCEC8

.endscope

.scope Screen continued

;; Shows the cursor and gives the character under it.
;;
;; The firmware's own cursor in 80 columns (<CursorCharacter> 0) is the character in the opposite video
;; (<ShowCursor::InvertCursor>). Any other is <CursorCharacter>: as it is over a normal character, and in inverse over
;; an inverse or flashing one, but for the <CHECKERBOARD>, which is always the same.
;; Out: A = the character under the cursor, HiddenCharacter = the same, unless <CursorCharacter> is 0
;; Keeps: X
;; Entry:
;;   InvertCursor = shows the character in the opposite video, whatever the cursor is
ShowCursor = $FFCEC9

.endscope

.scope Screen continued
.scope ShowCursor

;; Shows the character at the cursor in the opposite video. The function that shows the cursor before the Monitor
;; reads a key jumps here in 40 columns while this firmware is on.
;; Out: A = the character
;; Keeps: X, Y
;; Also: INVERT (IIEROM82, IIETRM85)
InvertCursor = $FFCED2

.endscope
.endscope


;; Looks for a key once, at the fast speed, with the cursor on the screen, which it blinks when it is time: it writes
;; <HiddenCharacter> and saves what was there. The firmware's own cursor in 80 columns does not blink.
;;
;; When there is a key, it puts back the character under the cursor and takes the key. It counts
;; the word at <RandomSeed> up at every call, and <BlinkCount> down at every 256th. It ends at the program's speed.
;; In: A = the character under the cursor
;; Out: negative = set when there was a key, A = the key, with its high bit set, or the character when there was none
;; Keeps: X
WaitWithCursor = $FFCEFC

;; Starts output through the 80-column firmware again, as it was: the hooks (<SetSlot3Hooks>), the firmware's own
;; cursor, the alternate characters, and the mode with everything but <MODE_ESCAPES> clear. Firmware lower in this bank
;; calls it.
;; Keeps: X, Y
ResumeOutput = $FFCF59

;; Takes a key from the keyboard itself, for <TakeKey>.
;; Out: A = the key, with its high bit set, negative = set
;; Keeps: X, Y
;; Entry:
;;   Done = returns, with the flags as they are
TakeKeyboardKey = $FFCF6B

.scope TakeKeyboardKey

;; The return, with the flags as they are.
Done = $FFCF73

.endscope


;; Takes the key that is waiting, if there is one, from the keyboard or, when it runs, the Event Manager.
;; Out: negative = set when there was a key, A = the key, with its high bit set, or A as it was when there was none
;; Keeps: X, Y
TakeKey = $FFCF74

;; The keyboard through the Toolbox's Event Manager, which takes the keyboard's interrupts while it runs.
;;
;; The Toolbox is called in native mode with 16-bit registers. The entries return in the caller's mode, with
;; every register but the one with the result as it was.
.scope EventKeys

;; Takes the next key event.
;; Out: negative = set when there was a key, A = the key, with its high bit set, or A as it was when there was none,
;;     carry = set
;; Keeps: X, Y
TakeEvent = $FFCF7B

.endscope


;; Looks for a key, without taking it, on the keyboard or, when it runs, in the Event Manager's queue.
;;
;; A desk accessory event is taken and gives no key: the Event Manager has done what it asked for. While the Event
;; Manager runs, <BlinkCount> stays 0, so that the cursor blinks at every 256th look.
;; Out: negative = set when there is a key, carry = set when the Event Manager runs
;; Keeps: A, X, Y
CheckKey = $FFCF94

.scope EventKeys continued

;; No event: back to the caller's mode, then as <NoKey::ClearNegative>, with the carry set.
;; Entry:
;;   ClearNegative = takes Y, X and A back, and returns with negative clear and the carry set
NoKey = $FFCFCF

.endscope

.scope EventKeys continued
.scope NoKey

;; Takes Y, X and A back, and returns with negative clear and the carry set.
ClearNegative = $FFCFD1

.endscope
.endscope


;; The end of <CheckKey> when the Event Manager does not run: the keyboard's own flag.
;; Out: negative = set when there is a key, carry = clear
;; Keeps: A, X, Y
UseKeyboard = $FFCFD8

.scope EventKeys continued

;; Takes the desk accessory event that <CheckKey> found, and returns from it with no key.
DropEvent = $FFCFDD

;; Gets the next key or desk accessory event into <EventKind>.
;;
;; It returns with 16-bit registers, in native mode, where its callers' plp ends them.
;; In: carry = set to take the event, clear to look at it
;; Out: zero = set when there is none
GetKeyEvent = $FFCFE2

.endscope

