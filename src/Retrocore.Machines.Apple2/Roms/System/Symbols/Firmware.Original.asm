; rom: $C100-$CFFF sha256=16dcfb9a1f17b04cfb35ebeeef5db5b5fee078d81cb42044d211465fca90121e
; data: $C280-$C287
; data: $C2FE-$C2FF
; data: $C306-$C306
; data: $C30B-$C310
; data: $C3F3-$C400
; data: $C750-$C7AD
; data: $C7EE-$C7FF
; data: $C84B-$C84C
; data: $C972-$C993
; data: $C9A6-$C9A9
; data: $CC5F-$CC90
; data: $CFEA-$CFFF
;; The names of the original Apple IIe's internal firmware, $C100-$CFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../IIeEquates.asm"

;; The original IIe's mode bit 0 while BASIC calls the firmware: the caller had interrupts enabled, which
;; <CharacterIo::Enter> records on every call, so <LineBase> lets them in while the firmware works.
;; Also: M_IRQ (IIEROM82)
MODE_INTERRUPTS = 1

;; The original IIe's mode bit 0 in Pascal: transparent mode, which keeps the window a program set; <Pascal::Write>
;; stops at the window's right edge instead of wrapping.
;; Also: M_TRANS (IIEROM82)
MODE_TRANSPARENT = 1

;; The original IIe's mode bit 1: Pascal 1.0, which <Pascal::Init10> starts.
;; Also: M_PAS1_0 (IIEROM82)
MODE_PASCAL10 = 2

;; The error a Pascal call returns in X for a request the firmware does not handle.
PASCAL_BAD_REQUEST = 3

;; The original IIe's mode bit 2: Pascal's text is inverse.
;; Also: M_VMODE (IIEROM82)
MODE_INVERSE = 4

;; The Monitor's <Monitor:ModelId> on the IIe, which the firmware checks the Monitor in the language card by.
MODEL_ID_IIE = 6

;; How near the window's right edge the 80-column cursor must be for <SetCursorColumn> to give the Monitor a
;; column near 40 instead of 0.
EDGE_COLUMNS = 8

;; The firmware function that sets the window's width and bottom for 40 or 80 columns and moves the cursor to the
;; bottom line: 8 on the original IIe.
FIRMWARE_SET_WINDOW = 8

;; The original IIe's mode bit 3: <Pascal::Write> has started a GOTOXY and waits for its column and line.
;; Also: M_GOXY (IIEROM82)
MODE_GOTOXY = 8

;; The error <Pascal::Init> returns in X when no 80-column card answers.
PASCAL_NO_DEVICE = 9

;; The original IIe's mode bit 4: the line being typed is inside quotes, so <CharacterIo::FinishKey> leaves its case
;; alone.
;; Also: M_LIT (IIEROM82)
MODE_QUOTES = 16

;; What Pascal's GOTOXY adds to its column and line: they arrive as characters from the space up.
GOTOXY_BIAS = 32

;; The original IIe's mode bit 5: the firmware is Pascal's.
;; Also: M_PASCAL (IIEROM82)
MODE_PASCAL = 32

;; The original IIe's mode bit 6: the firmware is reading a key for BASIC's input, so a return clears the rest of its
;; line.
;; Also: M_BINPUT (IIEROM82)
MODE_INPUT = 64

;; <InverseMask> for inverse text: the 80-column firmware stores characters with bit 7 clear.
MASK_INVERSE = 127

;; The original IIe's mode bit 7: lowercase keys are typed as uppercase outside quotes; escape R sets it and escape T
;; clears it.
;; Also: M_ESCR (IIEROM82)
MODE_UPPERCASE = 128

;; The byte <TestAuxMemory> writes to auxiliary memory and reads back.
AUX_TEST_BYTE = 136

;; How many times the bell toggles the speaker.
BELL_TOGGLES = 192

;; What <Pascal::Read> returns in X for Pascal 1.0, slot 3's page, where Pascal 1.1 gets 0.
PASCAL10_READ_X = 195

;; The high byte of slot 3's ROM page, which <ExpansionRomSlot> holds while the firmware's $C800 ROM is in.
SLOT3_ROM_PAGE = 195

;; Clears a lowercase letter's bit 5, making it uppercase.
UPPERCASE_MASK = 223

;; <InverseMask> for normal text: the 80-column firmware stores characters as they are.
MASK_NORMAL = 255

;; <EightyColumns::Mode> while the 80-column firmware is not active.
MODE_INACTIVE = 255

;; BASIC's character input and output through slot 3: the common entry of <BasicInitialize>, <BasicInput> and
;; <BasicOutput>, the firmware's initialization, printing with the control characters, and input with the cursor and
;; the escape sequences.
;;
;; Its first piece, <CharacterIo::Enter>, is in slot 3's page at $C317, where the BASIC entries reach it; the rest is
;; in the $C800 ROM that Enter claims.
.scope CharacterIo

;; On a code in <CharacterIo::EscapeCodes>: escape mode goes on after it.
;; Also: ESC_STAY (UNKN)
ESCAPE_STAY = 128

.endscope

;; The control characters the 80-column firmware performs, $00-$1F with bit 7 clear: <Control::Perform> runs a
;; code's handler through the tables <Control::HandlersLow> and <Control::HandlersHigh> (the handler's address minus
;; one, split into its low byte and its page), and the handlers move the cursor, ring the bell, clear, scroll, set the
;; video and the 40 or 80 columns, and quit the firmware.
;;
;; BASIC's output, Pascal's write and escape mode perform their codes here. Other code calls many handlers directly,
;; as the 80-column functions call <Control::ScrollUp> and <Control::ClearToEndOfLine>. On the Enhanced IIe,
;; <Firmware:Control::PerformUnlessDisabled@Enhanced> skips the codes without
;; <Firmware:Control::RUNS_WHEN_DISABLED@Enhanced> while escape mode or escape Control-D turns them off, and Control-E,
;; Control-F, Control-X and Control-[ show and hide Pascal's cursor and turn MouseText off and on.
.scope Control

;; <ScrollLines>'s direction in X, and the index of its <ScrollSteps> and <ScrollEdges> entries: down, toward
;; the bottom of the window.
SCROLL_DOWN = 0

;; <ScrollLines>'s direction in X: up, toward the top of the window.
SCROLL_UP = 1

.endscope

;; The handlers of the firmware's functions, which <DispatchFunction> performs for the Monitor by the number in Y
;; (FirmwareFunctions.asm's FIRMWARE_ constants), and the exits they share.
;;
;; The dispatcher reaches most handlers by RTS through a table of their addresses minus one, so each of them starts in
;; page $C1, after its first byte. A screen function has two handlers: a 40-column one, and an 80-column one that runs
;; while the 80-column firmware is active. Every function but the reset, when it starts the self-test, leaves through
;; <Functions::Return>, which puts the ROM back as <Monitor:CallFirmware> found it.
.scope Functions

;; How long <PollKeyboard> polls when it lets interrupts in on every poll, in 256s of polls.
POLLS_WITH_INTERRUPTS = 12

;; The bits of <EightyColumns::Mode> that send the screen functions to their 40-column versions even with an 80-column
;; card: bit 5, Pascal's, and bit 3, a GOTOXY waiting for its column and line. Both are set while the firmware is
;; inactive ($FF).
HANDLERS40_MODE_BITS = 40

;; How long <PollKeyboard> polls otherwise, in 256s of polls.
POLLS_WITHOUT_INTERRUPTS = 49

;; The highest page <ResetFirmware> spoils.
SPOIL_FIRST_PAGE = 191

;; The page every handler is in: <Dispatch40> and <Dispatch80> push it as the high byte of the handler's address minus
;; one. Apple's BFUNCPG is the address $C100, the page's start.
;; Also: CXFUNC_PAGE (UNKN), BFUNCPG (IIEROM82, IIETRM85)
HANDLER_PAGE = 193

;; The block <GetKey> shows for the cursor, alternating with the character under it.
CURSOR_BLOCK = 255

.endscope

;; The built-in self-test, which the firmware's reset function runs when Solid-Apple is held at reset; it destroys
;; memory and never returns.
;;
;; <SelfTest::Run> starts it. On the original IIe, $C401-$C7FF, it checks the MMU's and the IOU's switches, sums the two
;; ROMs, then <SelfTest::RamTest> tests the RAM, printing the location of a failing chip; with both Apple keys held,
;; <SelfTest::Passed> runs it again through the stack page. On the Enhanced IIe, $C600-$C7FF, it tests page zero, then
;; <SelfTest::RamTest> the main and auxiliary RAM and the soft switches, showing a failure or "System OK" in the middle
;; of the text screen; with both Apple keys held, <SelfTest::Passed> runs it again.
.scope SelfTest

;; The first byte the RAM test fills and checks: $0000-$0005 hold the test's own variables.
FIRST_RAM_BYTE = 6

;; <Chip>'s value while <Run> checks the IOU's flags; 0 is the MMU's.
CHIP_IOU = 255

;; <LowerLimit>'s value for checking a whole page, down to offset 0.
WHOLE_PAGE_LIMIT = 255

.endscope

.scope Control continued
.scope ScrollLines

;; Page zero, which <ScrollEdges>' entries index.
PageZero = $00

.endscope
.endscope

.scope SelfTest continued

;; The self-test's pointer into the memory it sums or tests, a scoped name for <SlotPointer>.
;; Also: TESTPTR (UNKN)
Pointer = $00

.endscope


;; Inherit: <Monitor:LOC1>
LOC1 = $01

.scope SelfTest continued

;; The pointer's high byte, the page, a scoped name for <LOC1>.
PointerHigh = $01

;; The value the RAM test expects each byte to hold on this pass; X holds its complement, which it writes.
Expected = $02

;; Where <RamTest>'s downward passes stop in a page: the offset below the last byte they check.
;;
;; It is <WHOLE_PAGE_LIMIT> for every page but page zero, where it is <FIRST_RAM_BYTE>, so the downward passes check
;; page zero only down to $0007.
LowerLimit = $03

;; <FlagError>'s copy of the flag number, while it prints.
FlagNumber = $04

;; Whether the RAM test failed on the read of a byte (0) or on the check of the complement it wrote (1).
;;
;; <RamTest> keeps it in <FlagNumber>'s byte, which <FlagError> no longer needs, and <RamFailed> reads it.
WriteCheck = $04

;; <Button0> as <Run> found it: bit 7 set, Open-Apple held, makes the RAM test click the speaker.
Clicks = $05

;; The bits that failed, set for each bad bit, which <RamFailed> prints a chip location for.
BadBits = $06

;; A, kept by <PrintMessage> while it prints.
MessageSavedA = $07

;; Which chip's flags <Run> is checking: 0 for the MMU's, <CHIP_IOU> for the IOU's.
Chip = $08

;; Not 0 once an MMU flag has failed: <FlagError> has printed the MMU's heading.
MmuFailed = $09

;; Not 0 once an IOU flag has failed: <FlagError> has printed the IOU's heading.
IouFailed = $0A

.endscope

.scope Control continued

HandlerCount = $19

.endscope

.scope Functions continued

;; The page-zero byte the Monitor's <ClearLineFrom at Monitor:ClearLineFrom> leaves the column in, on the original IIe.
PassedColumn = $1F

.endscope

;; The 80-column firmware's access to the text screen: reading and writing the character at a column of the line at
;; <TextBase>, and the cursor drawn by flipping the character under it.
;;
;; In 80 columns an even column is in auxiliary memory, which <Page2On> switches in while 80STORE is on, and an odd
;; one in main memory. <Screen::ReadCharacter> and <Screen::StoreCharacter> are the entries the rest of the firmware
;; uses, and <Screen::OverflowByte> is the $60 that `bit` reads to set overflow. On the original IIe one routine
;; reads or writes, by the overflow flag; on the Enhanced IIe, with MouseText off, the writes put inverse capitals
;; where the alternate character set shows them, and the reads undo it.
.scope Screen

;; Page zero's $1F, where <Access> keeps the column it was given. IIEROM82's 80-column listing calls it YSAV1, a
;; name left out of Also: because it is <SavedOutputY>'s.
SavedColumn = $1F

.endscope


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

;; The line <To40> and <To80> convert, from the last line up: <ScrollBase>, which they borrow.
Line = $2A

;; The 80-column column the line conversions are at: <ScrollBaseHigh>, which they borrow.
Column = $2B

.endscope

.scope SelfTest continued

;; The 6502's stack page, where <RunFromStack> copies <StackLoop> to run it.
StackPage = $0100

.endscope


;; The address <AuxTransfer> jumps to.
;; See: <TransferAddressHigh>
TransferAddress = $03ED

;; The high byte of <TransferAddress>.
TransferAddressHigh = $03EE

;; Slot 0's screen hole, which the original IIe's 80-column firmware uses as scratch: the status that says whether the
;; internal ROM was in before a function's call (<Functions::Prepare80>), the character under the cursor
;; (<Functions::GetKey>), and the code <Control::Perform> performs.
;; Also: TEMP1 (IIEROM82)
FirmwareScratch = $0478

.scope Functions continued
.scope GetKey

;; The character under the cursor.
Character = $0478

.endscope
.endscope

.scope Functions continued
.scope Prepare80

;; The status that says whether internal ROM was in before the call, set aside while the caller's status is read.
SavedStatus = $0478

.endscope
.endscope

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

;; <TextBase> as it was before a Pascal call, kept so that the firmware can put it back.
;; See: <EightyColumns::SavedTextBaseHigh>
;; Also: OLDBASL (IIEROM82, IIETRM85)
SavedTextBase = $077B

;; <TextBaseHigh> as it was before a Pascal call.
;; See: <EightyColumns::SavedTextBase>
;; Also: OLDBASH (IIEROM82, IIETRM85)
SavedTextBaseHigh = $07FB

.endscope


;; Performs the firmware function in Y for the Monitor: the original IIe's dispatcher.
;;
;; At $C100, where <Monitor:CallFirmware> jumps with the internal ROM switched in and interrupts disabled. Functions 6
;; (<Functions::GetKey>) and 7 (<Functions::EscapeKey>) have one version. The screen functions, 0-5 and 8, have a
;; 40-column version, through <Functions::Dispatch40>, and an 80-column one, through <Functions::Prepare80>: the
;; 80-column one when <TestAuxMemory> finds auxiliary memory and <EightyColumns::Mode> has none of
;; <Functions::HANDLERS40_MODE_BITS> set, which is when the 80-column firmware is active and neither working for Pascal
;; nor waiting for a GOTOXY. Every function but the reset, when it starts the self-test, leaves through
;; <Functions::Return>. The stack holds the caller's status and, above it, a status whose negative flag is
;; <InternalCxRomState> from before the call.
;; In: Y = the function number, A = the character under the cursor (function 6) or the key (function 7)
;; Also: B_FUNC (IIEROM82, IIETRM85)
DispatchFunction = $C100

.scope DispatchFunction

;; Y is not the key wait's number: tests for the escape-key function's.
;; Also: B_FUNCNK (IIEROM82)
NotGetKey = $C107

;; A screen function: the 80-column version with an 80-column card and the firmware ready for it, else the 40-column
;; one.
;; Also: B_FUNCNE (IIEROM82)
ChooseWidth = $C10E

.endscope

.scope Functions continued

;; Runs a screen function's 40-column version through <Handlers40>.
;;
;; The function number is on the stack, above the two statuses <Monitor:CallFirmware> pushed. The table holds the
;; handler's address minus one, so the RTS lands on it.
;; Also: B_OLDFUNC (IIEROM82)
Dispatch40 = $C11F

;; Function 0, 40 columns: clears from the cursor to the end of the window.
;;
;; Clears from <CursorColumn> to the end of the line, then every line below it to the window's bottom.
;; Out: TextBase/TextBaseHigh = the cursor line's base address
;; Entry:
;;   FromLine = clears from column Y of line A down; <Home40> branches here
;; Also: F_CLREOP (IIEROM82, IIETRM85), CLREOP40 (UNKN)
ClearToEndOfWindow40 = $C129

.endscope

.scope Functions continued
.scope ClearToEndOfWindow40

;; Clears from column Y of line A to the end of the window.
;; Also: CLEOP1 (IIEROM82, IIETRM85)
FromLine = $C12D

.endscope
.endscope

.scope Functions continued

;; Function 1, 40 columns: moves the cursor to the window's top left and clears the window.
;; Out: CV = <WindowTop>, CursorColumn = 0
;; Also: F_HOME (IIEROM82, IIETRM85), HOME40 (UNKN)
Home40 = $C143

;; Function 2, 40 columns: scrolls the window up a line.
;;
;; Copies each line of the window to the line above it, from the second line down, then clears the bottom line.
;; Also: F_SCROLL (IIEROM82, IIETRM85), SCROLL40 (UNKN)
Scroll40 = $C14D

.endscope

.scope Functions continued
.scope Scroll40

;; Makes the line just copied the destination, and the next line the source.
;; Also: SCRL1 (IIEROM82, IIETRM85)
NextLine = $C153

;; Copies the line, right to left.
;; Also: SCRL2 (IIEROM82, IIETRM85)
CopyByte = $C169

;; Clears the bottom line, then sets the cursor line's base again.
;; Also: SCRL3 (IIEROM82, IIETRM85)
ClearBottom = $C172

.endscope
.endscope

.scope Functions continued

;; Function 3, 40 columns: clears from the cursor to the end of the line.
;; Also: F_CLREOL (IIEROM82, IIETRM85), CLREOL40 (UNKN), X_CLREOL (IIETRM85)
ClearToEndOfLine40 = $C17D

.endscope

.scope Functions continued
.scope ClearToEndOfLine40

;; Stores a space in each column up to the window's right edge.
;; Also: CLEOL2 (IIEROM82)
NextColumn = $C181

.endscope
.endscope

.scope Functions continued

;; Function 8, 40 columns: makes the window full width and 24 lines deep, and moves the cursor to the last line.
;;
;; The Monitor's <Monitor:SetWindow> has set the window's top and left. Nothing branches here, but <Dispatch40> reaches
;; it for function 8: <Handlers40> holds functions 0-5 only, and its ninth byte is <Control::ScrollSteps>'s third, $89,
;; this routine's address minus one.
;; Out: WindowWidth, WindowBottom, CV = the last line, TextBase/TextBaseHigh = its base address
;; Also: F_SETWND (IIEROM82, IIETRM85), SETWNDREST (UNKN)
SetWindow40 = $C18A

;; Function 4, 40 columns: clears from the column the Monitor left in <PassedColumn> to the end of the line.
;; Also: F_CLEOLZ (IIEROM82), CLREOLZ40 (UNKN), F_CLREOLZ (IIETRM85)
ClearLineFrom40 = $C19C

;; The exit <ClearToEndOfLine40> branches to and <ClearLineFrom40> falls into.
;; Also: F_GORET (IIEROM82)
ClearDone = $C1A1

;; Prepares the 80-column firmware for a screen function, then runs the function's 80-column version.
;;
;; Mode bit 0, <MODE_INTERRUPTS>, gets the interrupt state of the Monitor's caller: set when its status, the lower of
;; the two <Monitor:CallFirmware> pushed, had interrupts enabled. <CV> becomes the firmware's cursor line.
;; Also: B_FUNC0 (IIEROM82)
Prepare80 = $C1A4

.endscope

.scope Functions continued
.scope Prepare80 continued

;; The cursor line, then the dispatch.
;; Also: NOI (IIEROM82)
CopyLine = $C1C5

.endscope
.endscope

.scope Functions continued

;; Function 2, 80 columns: scrolls the window up a line.
;; Also: B_SCROLL (IIEROM82, IIETRM85), CXSCROLL80 (UNKN)
Scroll80 = $C1CD

;; Function 3, 80 columns: clears from the cursor to the end of the line.
;; Also: B_CLREOL (IIEROM82, IIETRM85), CXCLREOL80 (UNKN)
ClearToEndOfLine80 = $C1D3

;; Function 4, 80 columns: clears from the column the Monitor left in <PassedColumn> to the end of the line.
;; Also: B_CLEOLZ (IIEROM82), CXCLREOLZ80 (UNKN), B_CLREOLZ (IIETRM85)
ClearLineFrom80 = $C1D9

;; Function 0, 80 columns: clears from the cursor to the end of the window.
;; Also: B_CLREOP (IIEROM82, IIETRM85), CXCLREOP80 (UNKN)
ClearToEndOfWindow80 = $C1E1

;; Function 8, 80 columns: goes on in <SetWindowWidth>.
;;
;; Nothing branches here, but <Dispatch80> reaches it for function 8: <Handlers80> holds functions 0-5 only, and its
;; ninth byte is <Control::ScrollEdges>'s third, $E6, this routine's address minus one.
;; Also: B_SETWND (IIEROM82, IIETRM85), CXSETWND80 (UNKN)
SetWindow80 = $C1E7

;; Function 5, which the Monitor's reset calls, in both tables: goes on in <ResetFirmware>.
;; Also: B_RESET (IIEROM82, IIETRM85), CXRESET (UNKN)
Reset = $C1EA

;; Function 1, 80 columns: moves the cursor to the window's top left and clears the window.
;;
;; Then gives the Monitor the firmware's cursor: its column in <CursorColumn> and
;; <EightyColumns::LastCursorColumn>, its line in <CV> and the line's base address.
;; Also: B_HOME (IIEROM82, IIETRM85), CXHOME80 (UNKN)
Home80 = $C1ED

;; Runs a screen function's 80-column version through <Handlers80>, after <Prepare80>.
;;
;; Sets the cursor line's base address. <CursorColumn> becomes the firmware's column when 80 columns are off, or when it
;; differs from the column the firmware last gave it, which means a program moved the cursor.
;; In: Y = the function number
;; Also: B_VECTOR (IIEROM82)
Dispatch80 = $C1FF

.endscope

.scope Functions continued
.scope Dispatch80

;; Takes <CursorColumn> as the firmware's column.
;; Also: B_GETCH (IIEROM82)
AdoptColumn = $C20E

;; Runs the handler: the table holds its address minus one, so the RTS lands on it.
;; Also: B_FUNC1 (IIEROM82)
ByTable = $C211

.endscope
.endscope

.scope Functions continued

;; Makes the window full width, 80 columns or 40 as the display is, and 24 lines deep, and moves the cursor to the
;; last line, for function 8 in 80 columns.
;; Out: WindowWidth, WindowBottom, CV = the last line, TextBase/TextBaseHigh = its base address
;; Also: B_SETWNDX (IIEROM82, IIETRM85), SETWND80 (UNKN)
SetWindowWidth = $C219

.endscope

.scope Functions continued
.scope SetWindowWidth

;; Stores the width, the bottom and the cursor line.
;; Also: B_SETWND2 (IIEROM82)
StoreWidth = $C221

.endscope
.endscope

.scope Functions continued

;; Sets the firmware's cursor line's base address, then returns: <Home80> branches here and <SetWindowWidth> falls in.
;; Also: GOBACK (IIEROM82)
BaseAndReturn = $C22E

;; Resets the 80-column firmware, for the Monitor's reset.
;;
;; Marks the firmware inactive and switches annunciators 2 and 3 on. With Solid-Apple (<Button1>) held, runs the
;; self-test. With Open-Apple (<Button0>) held, it spoils memory first: two bytes of every page from $BF down to $02 get
;; the page's number, the offset going down one a page from $B0, so that page 3's are <SoftEntryVector>'s high byte and
;; <SoftEntryCheck>, and the Monitor's reset starts afresh instead of returning to a program. Then, when <TestAuxMemory>
;; finds no auxiliary memory, slot 3's own ROM is switched in.
;; Also: B_RESETX (IIEROM82, IIETRM85), RESETFW (UNKN)
ResetFirmware = $C234

.endscope

.scope Functions continued
.scope ResetFirmware

;; Stores the page's number in two bytes of it, the second one lower.
;; Also: BLAST (IIEROM82, IIETRM85)
SpoilPage = $C252

;; Solid-Apple: the self-test.
;; Also: DIAGS (IIEROM82)
ToSelfTest = $C261

;; Switches slot 3's own ROM in when <TestAuxMemory> finds no auxiliary memory, then returns.
;; Also: RESETRET (IIEROM82, IIETRM85)
ChooseSlot3Rom = $C264

.endscope
.endscope

.scope Functions continued

;; Function 7, which the Monitor calls after reading a key in escape mode: makes a letter uppercase, and the arrow keys
;; the letters I, J, K and M.
;;
;; Clears bit 5 of any key, not only a letter's; then left, right, down and up (<ArrowKeys>) become J, K, M and I
;; (<ArrowLetters>).
;; In: A = the key
;; Out: A = the key, translated
;; Also: B_ESCFIX (IIEROM82, IIETRM85), CXESCKEY (UNKN)
EscapeKey = $C26E

.endscope

.scope Functions continued
.scope EscapeKey

;; Compares the key with an arrow key, and takes its letter when they match.
;; Also: B_ESCFIX2 (IIEROM82, IIETRM85)
Compare = $C272

;; The next arrow key, down to the first.
;; Also: B_ESCFIX3 (IIEROM82, IIETRM85)
Next = $C27A

.endscope
.endscope

.scope Functions continued

;; Returns: <ResetFirmware> branches here and <EscapeKey> falls in.
;; Also: GORETN (IIEROM82)
ToReturn = $C27D

;; The arrow keys <EscapeKey> translates: left, right, down and up.
;; Also: ESCIN (IIEROM82, IIETRM85), ARROWKEYS (UNKN)
ArrowKeys = $C280

;; The letters <EscapeKey> makes the arrow keys: J, K, M and I.
;; Also: ESCOUT (IIEROM82, IIETRM85), ARROWLETTERS (UNKN)
ArrowLetters = $C284

;; Function 6, the original IIe's <Monitor:KeyboardIn>: waits for a key with a blinking cursor, then clears the keyboard
;; strobe.
;;
;; The cursor is a block, <CURSOR_BLOCK>, that alternates with the character under it, which is put back once the key
;; comes. <PollKeyboard> counts <RandomSeed>/<RandomSeedHigh> while it waits. When the Monitor's caller had
;; interrupts enabled (its status is the lower of the two <Monitor:CallFirmware> pushed), <PollKeyboard> has
;; <Monitor:RestoreAfterFirmware> let them in on every poll, and polls fewer times for each half of the blink.
;; In: A = the character under the cursor
;; Out: A = the key, with its high bit set
;; Keeps: X
;; Also: B_KEYIN (IIEROM82, IIETRM85), CXKEYIN (UNKN)
GetKey = $C288

.endscope

.scope Functions continued
.scope GetKey continued

;; Shows the block and waits, then the character and waits, until a key comes.
;; Also: B_KEYIN2 (IIEROM82)
Blink = $C29C

;; Puts the character back, then reads the key and clears the strobe.
;; Also: GOTKEY (IIEROM82)
GotKey = $C2B5

.endscope
.endscope

.scope Functions continued

;; Polls the keyboard for one half of <GetKey>'s blink, counting <RandomSeed>/<RandomSeedHigh>.
;;
;; With overflow set it calls <Monitor:RestoreAfterFirmware> on every poll, to let interrupts in, and polls
;; <POLLS_WITH_INTERRUPTS> times 256; otherwise <POLLS_WITHOUT_INTERRUPTS> times 256.
;; In: overflow = set to let interrupts in
;; Out: A = the last read of <Keyboard>, the key with its high bit set when one is waiting, carry = set when a key is
;;      waiting, clear when the time ran out
;; Keeps: overflow
;; Also: KEYDLY (IIEROM82)
PollKeyboard = $C2C6

.endscope

.scope Functions continued
.scope PollKeyboard

;; 256 polls.
;; Also: IK1 (IIEROM82)
Outer = $C2CC

;; One poll, letting interrupts in first with overflow set.
;; Also: IK2 (IIEROM82)
Inner = $C2CE

;; Counts the random seed.
;; Also: IK2A (IIEROM82)
StirSeed = $C2D5

;; Reads the keyboard.
;; Also: IK3 (IIEROM82)
ReadKeyboard = $C2DB

;; No key: carry clear. Nothing branches here.
;; Also: KDRETN (IIEROM82)
NoKey = $C2E6

;; A key: carry set.
;; Also: KDRETY (IIEROM82)
KeyWaiting = $C2E9

;; Returns.
;; Also: KDRET (IIEROM82)
Done = $C2EA

.endscope
.endscope

.scope Functions continued

;; The exit every function leaves through: pulls the status <Monitor:CallFirmware> pushed last, and returns through
;; <Monitor:SlotRomReturn>, which switches slot ROM in, unless internal ROM was in before the call.
;; Also: F_RETURN (IIEROM82, IIETRM85), CXEXIT (UNKN)
Return = $C2EB

;; The exit when internal ROM was in before the call: returns through <Monitor:SlotRomReturn> past its switch, at
;; <Monitor:SlotRomReturn::PullStatus>, leaving the ROM as it is.
;; Also: F_RET1 (IIEROM82, IIETRM85), CXEXITINT (UNKN)
ReturnInternal = $C2F1

;; Clears a line of the 40-column screen from a column to the window's right edge.
;; In: Y = the column, TextBase/TextBaseHigh = the line
;; Out: A = a space, Y = <WindowWidth> when the column was inside the window, carry = set
;; Keeps: X
;; Also: X_CLEOLZ (IIEROM82), CLRLINE40 (UNKN), X_CLREOLZ (IIETRM85)
ClearColumns40 = $C2F4

.endscope

.scope Functions continued
.scope ClearColumns40

;; Stores a space in each column.
;; Also: X_CLEOL2 (IIEROM82)
NextColumn = $C2F6

.endscope
.endscope


;; `PR#3`'s entry: sets V, which makes the common entry initialize the 80-column firmware before printing A.
;;
;; At $C300. V comes from bit on the Monitor's rts at $FF58 (<Monitor:SaveRegisters::Return>), whose $60 has bit 6 set.
;; In: A = the character to print
;; Also: BASICINT (IIEROM82, IIETRM85), CN00 (IIEROM82, IIETRM85)
BasicInitialize = $C300

;; The input hook's entry, which the Monitor's input hook reaches after `IN#3` or `PR#3`: carry set, V clear.
;;
;; At $C305. Its sec ($38), and the clc ($18) of <BasicOutput> at $C307, are two of the bytes a Pascal 1.1 card is
;; recognized by.
;; In: A = the character under the cursor
;; Out: A = the key
;; Also: BASICIN (IIEROM82, IIETRM85)
BasicInput = $C305

;; The output hook's entry, which the Monitor's output hook reaches after `PR#3`: carry clear, V clear.
;;
;; At $C307.
;; In: A = the character to print
;; Also: BASICOUT (IIEROM82, IIETRM85)
BasicOutput = $C307

;; The Pascal 1.1 firmware protocol's signature: the generic byte, then the device's.
;;
;; At $C30B. With the $38 at $C305 and the $18 at $C307, it tells Pascal that slot 3 holds an 80-column card.
;; Also: PASCALID (UNKN)
PascalSignature = $C30B

;; The Pascal 1.1 protocol's entries, as offsets in page $C3: init, read, write and status.
;;
;; At $C30D.
;; Also: PASCALOFS (UNKN)
PascalOffsets = $C30D

;; Copies memory between main and auxiliary RAM (<CopyMainAux>).
;;
;; At $C311.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: AUXMOVE (IIETRM85)
AuxMove = $C311

;; Jumps to <TransferAddress> in main or auxiliary memory (<JumpMainAux>).
;;
;; At $C314.
;; In: carry = set to run in auxiliary memory, clear for main, overflow = set for the auxiliary zero page and stack,
;;     clear for main's
;; Also: XFER (IIETRM85)
AuxTransfer = $C314

.scope CharacterIo continued

;; The entry <BasicInitialize>, <BasicInput> and <BasicOutput> share: saves the registers and claims the $C800 ROM,
;; then initializes the firmware (V set) or goes on to input (carry set) or output.
;;
;; It saves A in <EightyColumns::CurrentCharacter> and pushes A, Y, X and P, sets <EightyColumns::Mode>'s
;; <MODE_INTERRUPTS> when the caller had interrupts enabled, and copies <CV> to <EightyColumns::CursorLine>. The pushed
;; P keeps the carry and V for <InputOrOutput> and <Initialize>, which run from the $C800 ROM.
;; In: A = the character, carry and overflow = as the entry set them
;; Also: BASICENT (IIEROM82, IIETRM85), C3ENTRY (UNKN)
Enter = $C317

.endscope

.scope CharacterIo continued
.scope Enter

;; Releases every slot's $C800 ROM, so that the next fetch from page $C3 selects the internal one, takes the
;; cursor's line and records the claim.
;; Also: BASICENT2 (IIEROM82), NOGETLN (IIETRM85)
ClaimRom = $C336

;; Initializes the firmware, after `PR#3`.
;; Also: JBASINIT (IIEROM82, IIETRM85), C3GOINIT (UNKN)
ToInitialize = $C348

.endscope
.endscope

;; The Pascal 1.1 firmware protocol's routines: the four entries <PascalOffsets> points to (init, read, write and
;; status), the routines they run in the $C800 ROM, and Pascal 1.0's hooks at fixed addresses there.
;;
;; The entries are in slot 3's page, from $C34B on the original IIe and $C34A on the Enhanced IIe; each but the
;; Enhanced IIe's status entry claims the $C800 ROM (<ClaimExpansionRom>) before going on there.
.scope Pascal

;; Pascal's init entry: claims the $C800 ROM, then runs <Init>.
;;
;; At $C34B.
;; Also: JPINIT (IIEROM82, IIETRM85), PASINIT (UNKN)
InitEntry = $C34B

;; Pascal's read entry: claims the $C800 ROM, then runs <Read>.
;;
;; At $C351.
;; Also: JPREAD (IIEROM82, IIETRM85), PASREAD (UNKN)
ReadEntry = $C351

;; Pascal's write entry: claims the $C800 ROM, then runs <Write>.
;;
;; At $C357.
;; Also: JPWRITE (IIEROM82, IIETRM85), PASWRITE (UNKN)
WriteEntry = $C357

;; Pascal's status entry: claims the $C800 ROM, then runs <Status>.
;;
;; At $C35D.
;; Also: JPSTAT (IIEROM82, IIETRM85), PASSTATUS (UNKN)
StatusEntry = $C35D

.endscope


;; Copies the bytes from A1 to A2 to A4, from main memory to auxiliary memory or back, for <AuxMove>.
;;
;; RAMRD and RAMWRT switch $0200-$BFFF, so the ranges lie there. Both switches are put back as they were. Apple's
;; listing calls it MOVE, as the Monitor's <Monitor:MoveMemory> is called in the Monitor's own listing.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: MOVE (IIEROM82, IIETRM85), C3_MOVE (UNKN), DOAUXMOVE (UNKN)
CopyMainAux = $C363

.scope CopyMainAux

;; Carry clear: reads auxiliary, writes main.
;; Also: MOVEC2M (IIEROM82, IIETRM85)
AuxToMain = $C378

;; Also: MOVESTRT (IIEROM82, IIETRM85)
Start = $C37E

;; Copies a byte and steps A4.
;; Also: MOVELOOP (IIEROM82, IIETRM85)
Loop = $C380

;; Compares A1 with A2, then steps A1. Apple's listing calls it NXTA1, a name left out of Also: because the
;; Monitor's <Monitor:NextInRange> has it.
;; Also: C3_NXTA1 (UNKN)
NextSource = $C38A

;; Goes on until A1 was A2, then puts RAMWRT back.
;; Also: C01 (IIEROM82, IIETRM85)
CheckEnd = $C398

;; Puts RAMRD back.
;; Also: C03 (IIEROM82, IIETRM85)
RestoreRead = $C3A3

;; Also: MOVERET (IIEROM82, IIETRM85)
Done = $C3AC

.endscope


;; Jumps to <TransferAddress> with main or auxiliary memory read and written, and the main or auxiliary zero page
;; and stack, for <AuxTransfer>.
;;
;; The address is pushed and stored again once the memory is switched, so that the bank the jump reads it from holds
;; it. A, X and Y reach the target as they were. Apple's listing calls it XFER, a name left out of Also: because
;; <AuxTransfer> has it.
;; In: TransferAddress/TransferAddressHigh = the target, carry = set to run in auxiliary memory, clear for main,
;;     overflow = set for the auxiliary zero page and stack, clear for main's
;; Also: C3_XFER (UNKN), DOXFER (UNKN)
JumpMainAux = $C3B0

.scope JumpMainAux

;; Carry clear: main memory, then the zero page by V.
;; Also: XFERC2M (IIEROM82, IIETRM85)
Main = $C3C5

;; V set: stores the address in this bank, then jumps with the auxiliary zero page and stack.
;; Also: XFERAZP (IIEROM82, IIETRM85)
AuxZeroPage = $C3CD

;; V clear: stores the address in this bank, then jumps with the main zero page and stack.
;; Also: XFERSZP (IIEROM82)
MainZeroPage = $C3DC

.endscope


;; Records in <ExpansionRomSlot> that the internal $C800 ROM is in, so that interrupt code knows whose ROM to select
;; again.
;; Keeps: A, X, Y
;; Also: SETC8 (IIEROM82, IIETRM85), SETMSLOT3 (UNKN)
ClaimExpansionRom = $C3EB

;; The byte that <SelfTest::ChecksumLow> compares the sum of $C100-$DFFF with, this byte left out.
;;
;; At $C400.
;; Also: CHECKSUM (UNKN)
RomChecksum = $C400

.scope SelfTest continued

;; Runs the original IIe's self-test, which never returns: the MMU's and the IOU's switches, then <ChecksumLow>,
;; <ChecksumHigh>, <RamTest> and <Passed>.
;;
;; At $C401. <Functions::ResetFirmware> comes here when Solid-Apple is held at reset, and <StackLoop> to run the test
;; again. It resets the stack, sends output to <Monitor:ScreenOut>, selects the language card's ROM and clears the screen. Each
;; MMU flag, $C011-$C018, is compared with <MmuStates>; then each MMU switch is changed and changed back, and its flag
;; must follow. The IOU's flags, $C01A-$C01F, and switches follow, against <IouStates>. <FlagError> prints each failure;
;; after all the checks, any failure hangs the test, and otherwise <ChecksumLow> follows.
;; Also: SELFTEST (UNKN)
Run = $C401

;; Prints a failing flag's number: first, once for each chip, "MMU FLAG E4:" (<MmuFlagText>) or "IOU FLAG E5:"
;; (<IouFlagText>), then the number as a hexadecimal digit and a space.
;; In: X = the flag's number, Chip = which chip's flags, 0 for the MMU's
;; Out: A = the flag's number, MmuFailed/IouFailed = not 0 for the chip whose flag failed
;; Keeps: X, Y
;; Also: FLAGERR (UNKN)
FlagError = $C513

;; Sums the ROM from $C100 to $DFFF, <RomChecksum> left out, and compares the sum with it; on a mismatch
;; prints "ROM:E8" (<RomLowText>) and hangs, otherwise goes on to <ChecksumHigh>.
;;
;; The bytes are added with the carry clear each time, so the sum is modulo 256. $D000-$DFFF are read from ROM,
;; which <Run> selected. It leaves <Pointer>/<PointerHigh> at $E000 for <ChecksumHigh>.
;; Also: ROMSUM1 (UNKN)
ChecksumLow = $C53F

;; Sums the ROM from $E000 to $FFFF, <HighRomChecksum> left out, and compares the sum with it; on a
;; mismatch prints "ROM:E10" (<RomHighText>) and hangs, otherwise goes on to <RamTest>.
;;
;; It goes on from where <ChecksumLow> left <Pointer>/<PointerHigh>, $E000, and adds as <ChecksumLow> does.
;; Also: ROMSUM2 (UNKN)
ChecksumHigh = $C56C

;; Tests the RAM on the hi-res screen: fills it with 0, then makes four passes that check each byte holds the
;; value expected and write its complement, two upward from $0006 and two downward from $FFFF.
;;
;; The RAM is $0006-$BFFF, the language card's $D000-$DFFF in bank 2 and then in bank 1, and $E000-$FFFF; each pass
;; tests bank 2's $D000-$DFFF before bank 1's. The hi-res screen shows $2000-$3FFF as it is tested. With
;; <Clicks> bit 7 set, the speaker clicks once a page while the RAM is filled and once a byte on the passes. A
;; byte that fails goes to <RamFailed>, with <Expected>, <WriteCheck> and <Pointer>/<PointerHigh> + Y saying which;
;; after the four passes, <Passed>. The downward passes check page zero only down to $0007, so only the upward
;; passes check $0006 (<LowerLimit>).
;; Also: RAMTEST (UNKN), TSTMEM (IIETRM85)
RamTest = $C591

.endscope

.scope SelfTest continued
.scope RamTest

;; The upward pass's write of the complement, which it then checks.
;; Also: RAMUP (UNKN)
WriteUp = $C608

;; The upward pass's next byte or page.
;; Also: RAMUPNEXT (UNKN)
NextUp = $C614

;; The end of an upward pass: the value written becomes the value expected.
;; Also: RAMDOWN (UNKN)
Down = $C645

.endscope
.endscope

.scope SelfTest continued

;; Reports a failing byte of RAM and hangs: switches the language card's ROM back in, resets the text screen,
;; prints "RAM:" (<RamText>), then the location of the chip of each bad bit, from "F13" (<ChipF13Text>) for bit 7
;; down to "F6" (<ChipF6Text>) for bit 0.
;;
;; <WriteCheck> says which value the byte failed: 0, the one read, against <Expected>; 1, the complement written
;; back. The bad bits are that value exclusive-ored with the byte at <Pointer>/<PointerHigh> + Y. But Y no longer
;; holds the failing byte's offset by then: <ResetScreen> calls <Monitor:Home>, which passes the firmware its function number
;; in Y. So the bits printed are those of another byte of the failing page, read from ROM for a page from $D000 up.
;; In: Y = the failing byte's offset, carry and the rest as <RamTest> leaves them
;; Also: RAMFAIL (UNKN)
RamFailed = $C6AF

.endscope

.scope SelfTest continued
.scope RamFailed

;; The bad bits when the byte failed as it was read.
;; Also: RAMBITS (UNKN)
BadBitsOnRead = $C6CC

.endscope
.endscope

.scope SelfTest continued

;; Ends a self-test that passed: switches the language card's ROM back in and resets the text screen; with both
;; Apple keys still held runs the test again through <RunFromStack>, otherwise prints "KERNEL OK"
;; (<KernelOkText>) and hangs.
;; Also: TESTPASS (UNKN), BIGLOOP (IIETRM85)
Passed = $C717

;; Copies <StackLoop> to the stack page, <StackPage>, and runs it there.
;; Also: TESTLOOP (UNKN)
RunFromStack = $C730

;; Prints the message at <Messages> + X, which ends with a 0, through <Monitor:ScreenOut>.
;; In: X = the message's offset from <Messages>
;; Out: X = the offset of the 0 that ends it
;; Keeps: A, Y
;; Also: TESTMSG (UNKN)
PrintMessage = $C740

;; The self-test's messages, each ended by a 0, which <PrintMessage> finds by their offsets from here.
;; Also: TESTMSGS (UNKN)
Messages = $C750

;; "ROM:E8" and a Return: the sum of $C100-$DFFF is wrong.
;; Also: MSGROM1 (UNKN)
RomLowText = $C750

;; "ROM:E10" and a Return: the sum of $E000-$FFFF is wrong.
;; Also: MSGROM2 (UNKN)
RomHighText = $C758

;; "RAM:", before the chips of a RAM failure.
;; Also: MSGRAM (UNKN)
RamText = $C761

;; "KERNEL OK", when the self-test passes.
;; Also: MSGOK (UNKN)
KernelOkText = $C766

;; "F13 ", the RAM chip of bit 7.
;; Also: MSGF13 (UNKN)
ChipF13Text = $C770

;; "F12 ", the RAM chip of bit 6.
;; Also: MSGF12 (UNKN)
ChipF12Text = $C775

;; "F11 ", the RAM chip of bit 5.
;; Also: MSGF11 (UNKN)
ChipF11Text = $C77A

;; "F10 ", the RAM chip of bit 4.
;; Also: MSGF10 (UNKN)
ChipF10Text = $C77F

;; "F9 ", the RAM chip of bit 3.
;; Also: MSGF9 (UNKN)
ChipF9Text = $C784

;; "F8 ", the RAM chip of bit 2.
;; Also: MSGF8 (UNKN)
ChipF8Text = $C788

;; "F7 ", the RAM chip of bit 1.
;; Also: MSGF7 (UNKN)
ChipF7Text = $C78C

;; "F6 ", the RAM chip of bit 0.
;; Also: MSGF6 (UNKN)
ChipF6Text = $C790

;; "MMU FLAG E4:", the heading of the MMU's failing flags.
;; Also: MSGMMU (UNKN)
MmuFlagText = $C794

;; "IOU FLAG E5:", the heading of the IOU's failing flags.
;; Also: MSGIOU (UNKN)
IouFlagText = $C7A1

;; Exercises the slot ROMs and soft switches, then runs the self-test again: code that <RunFromStack> copies to
;; <StackPage> and runs there.
;;
;; It selects the slot ROMs at $C100-$CFFF and frees the $C800 space (<ExpansionRomOff>), reads and rewrites every byte
;; from $C090 to $CFFF, reads $C079 down to $C001, then selects the internal ROM and text again and jumps to <Run>. It
;; is assembled here, but its branches are relative and its one jump goes to <Run>, so it runs the same at $0100.
;; Also: LOOPCODE (UNKN)
StackLoop = $C7AE

;; Resets the text screen for a message: <Monitor:InitDisplay>, normal video in <InverseMask>, and <Monitor:Home>.
;; Also: TESTSCRN (UNKN)
ResetScreen = $C7E3

;; The state each MMU flag, $C011-$C018, must have when <Run> starts: bank 2 and the internal $Cx ROM on, the rest
;; off.
;; Also: MMUFLAGS (UNKN)
MmuStates = $C7EE

;; The state each IOU flag, $C01A-$C01F, must have when <Run> checks them: text on, the rest off.
;; Also: IOUFLAGS (UNKN)
IouStates = $C7F6

.endscope

.scope Pascal continued

;; Pascal 1.0's init hook: goes to <Pascal::Init10>.
;;
;; At $C800. Apple's Enhanced IIe listing says the three hooks at $C800, $C84D and $C9AA are only used by Pascal
;; 1.0; the original IIe has them at the same addresses.
;; Also: C8ENTRY (UNKN)
Init10Entry = $C800

.endscope

.scope CharacterIo continued

;; Starts the firmware for BASIC, for `PR#3`: makes sure the Monitor in the language card is the IIe's, then sets the
;; hooks, the 40-column window and the mode, and goes on to <CharacterIo::FinishInitialize>.
;;
;; A Monitor whose <Monitor:ModelId> is not <MODEL_ID_IIE> is replaced by a copy of the ROM's; if it still differs, the
;; firmware hangs with interrupts off. The mode keeps only <MODE_INTERRUPTS>. The caller's A, Y, X and status are on
;; the stack.
;; In: EightyColumns::CurrentCharacter = the character to print once started
;; Entry:
;;   Hang = loops forever: with interrupts off when this routine falls in, as the caller had them when
;;     <CharacterIo::InputOrOutput> jumps here
;; Also: BASICINIT (IIEROM82, IIETRM85), C3INIT (UNKN)
Initialize = $C803

.endscope

.scope CharacterIo continued
.scope Initialize

;; Loops forever: the Monitor is not the IIe's. Interrupts are off when the code above falls in, and as the caller
;; had them when <CharacterIo::InputOrOutput> jumps here.
;; Also: HANG (IIEROM82)
Hang = $C813

;; Points the output hook at <BasicOutput at BASICOUT> and the input hook at <BasicInput at BASICIN>, and sets the
;; 40-column window.
;; Also: BINIT1 (IIEROM82)
SetHooks = $C816

;; Stores the window's top and the rest of the 40-column window.
;; Also: BINIT1A (IIEROM82)
SetTop = $C831

.endscope
.endscope

.scope Pascal continued

;; Pascal 1.0's read hook: goes to <Pascal::ReadEntry at JPREAD>.
;;
;; At $C84D, which Apple's Enhanced IIe listing labels Pascal 1.0's input hook. Nothing in this ROM jumps here.
;; Also: C8PASREAD (UNKN)
Read10Entry = $C84D

.endscope

.scope CharacterIo continued

;; Finishes starting the firmware for BASIC: 80 columns when a card answers, the alternate characters, the window
;; homed and cleared, then the character printed as output. The caller's A, Y, X and status are on the stack.
;; In: EightyColumns::CurrentCharacter = the character
;; Also: BINIT2 (IIEROM82)
FinishInitialize = $C850

.endscope

.scope CharacterIo continued
.scope FinishInitialize

;; Turns the alternate characters on and clears the window.
;; Also: CLEARIT (IIEROM82, IIETRM85)
Clear = $C85D

.endscope
.endscope

.scope CharacterIo continued

;; The shared path of BASIC's input and output: 80STORE on and the width even in 80 columns, the cursor's column
;; adopted if a program changed it, the Monitor checked again, then <CharacterIo::Input> or
;; <CharacterIo::Output> by the saved carry.
;;
;; <CharacterIo::Enter at BASICENT> jumps here for the hooks, with the caller's A, Y, X and status on the stack, the
;; status's carry set for input.
;; Also: C8BASIC (IIEROM82, IIETRM85)
InputOrOutput = $C866

.endscope

.scope CharacterIo continued
.scope InputOrOutput

;; Takes <CursorColumn> as the firmware's column unless it is the one the firmware stored last.
;; Also: C8B2 (IIEROM82)
AdoptColumn = $C874

;; Checks that the Monitor is the IIe's, with one try at copying the ROM's in, and hangs if it still is not.
;; Also: C8B3 (IIEROM82)
CheckVersion = $C87E

;; Pulls the saved status and goes to input when its carry is set, to output when it is clear.
;; Also: C8B4 (IIEROM82)
ByCarry = $C890

.endscope
.endscope

.scope CharacterIo continued

;; BASIC's output: clears <MODE_INPUT>, then prints the character.
;; Also: BOUT (IIEROM82, IIETRM85), CHARIO80 (UNKN)
Output = $C896

;; Prints <EightyColumns::CurrentCharacter>: performs a control character, displays any other.
;;
;; A return while Control-S waits in the keyboard pauses until another key; a Control-C is left in the keyboard
;; for BASIC to find.
;; Also: BPRINT (IIEROM82, IIETRM85)
Print = $C8A1

.endscope

.scope CharacterIo continued
.scope Print

;; Waits for the key after Control-S, and clears it unless it is Control-C.
;; Also: C8_KBDWAIT (UNKN), KBDWAIT (IIEROM82, IIETRM85)
WaitForResume = $C8B4

;; Performs a control character, below the space, or displays any other.
;; Also: C8_NOWAIT (UNKN), NOWAIT (IIEROM82, IIETRM85)
NoWait = $C8C0

.endscope
.endscope

.scope CharacterIo continued

;; Displays <EightyColumns::CurrentCharacter> at the cursor, in the current video, and moves the cursor right,
;; starting a new line (<Control::CarriageReturn>) at the window's right edge.
;; Also: BPNCTL (IIEROM82, IIETRM85), PRINT80 (UNKN)
Display = $C8CC

;; The common exit of BASIC's input and output: the cursor to the Monitor's <CursorColumn> and <Monitor:CV>, the
;; caller's X and Y back, and A = <EightyColumns::CurrentCharacter>. The caller's A, Y and X are on the stack.
;; Out: A = the character or key, X and Y = the caller's
;; Also: BIORET (IIEROM82, IIETRM85)
Finish = $C8E2

;; BASIC's input: sets <MODE_INPUT>, puts back the character the Monitor's cursor replaced, then reads a key with
;; the cursor shown. The escape key enters <CharacterIo::EscapeMode>; any other key goes to
;; <CharacterIo::FinishKey>.
;; In: EightyColumns::CurrentCharacter = the character under the Monitor's cursor
;; Entry:
;;   NextKey = reads the next key; <CharacterIo::EscapeMode> returns here
;; Also: BINPUT (IIEROM82, IIETRM85), INPUT80 (UNKN)
Input = $C8F6

.endscope

.scope CharacterIo continued
.scope Input

;; Reads a key, with the character at the firmware's cursor inverted while it waits.
;; Also: B_INPUT (IIEROM82, IIETRM85)
NextKey = $C905

.endscope
.endscope

.scope CharacterIo continued

;; Escape mode: shows the escape cursor, reads a key, makes a letter uppercase and performs its code from
;; <CharacterIo::EscapeCodes>, staying in escape mode when the code has <CharacterIo::ESCAPE_STAY>.
;;
;; Of the keys not in <CharacterIo::EscapeKeys>, Control-Q quits the firmware and returns Control-X as the key, R and
;; T turn <MODE_UPPERCASE> on and off, and any other ends escape mode.
;; Also: ESCAPING (IIEROM82, IIETRM85)
EscapeMode = $C918

.endscope

.scope CharacterIo continued
.scope EscapeMode

;; Looks the key up in <CharacterIo::EscapeKeys>, from the end.
;;
;; The search starts one past the last key, at <CharacterIo::EscapeCodes>' first byte, Control-L's code: so an
;; escape Control-L matches it, and performs the byte after the codes ($AA, <Pascal::Status>' first) as code $2A,
;; for which <Control::Perform> reads past its tables.
;; Also: C8_ESC1 (UNKN), ESC1 (IIEROM82)
Lookup = $C929

;; Compares the key with one entry.
;; Also: ESC2 (IIEROM82, IIETRM85)
Compare = $C92B

;; Performs the entry's code, then stays in escape mode or reads the next key.
;; Also: ESC3 (IIEROM82, IIETRM85)
Perform = $C935

;; Control-Q: quits the firmware, and returns Control-X as the key.
;; Also: ESCSPEC (IIEROM82, IIETRM85)
Special = $C945

;; R: sets <MODE_UPPERCASE>.
;; Also: ESCSPEC2 (IIEROM82)
UppercaseOn = $C954

;; Leaves escape mode for the next key.
;; Also: ESCNONE (IIEROM82), ESCSP3 (IIETRM85)
Done = $C960

;; T: clears <MODE_UPPERCASE>; any other key just leaves escape mode.
;; Also: ESCSPEC3 (IIEROM82)
UppercaseOff = $C963

.endscope
.endscope

.scope CharacterIo continued

;; The escape-mode keys, with their high bits clear, which <CharacterIo::EscapeMode> looks up.
;; Also: ESCTAB (IIEROM82, IIETRM85), ESCKEYS (UNKN)
EscapeKeys = $C972

;; The control code each of <CharacterIo::EscapeKeys> performs, with <CharacterIo::ESCAPE_STAY>.
;; Also: ESCCHAR (IIEROM82, IIETRM85), ESCCODES (UNKN)
EscapeCodes = $C983

.endscope

.scope Pascal continued

;; Pascal's status request: request 0 (ready for output) is always ready, request 1 (input) is ready when a key
;; waits, and any other is an error.
;;
;; <Pascal::StatusEntry at JPSTAT> jumps here.
;; In: A = the request
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for a request other than 0 and 1; carry = set when ready
;; Also: PSTATUS (IIEROM82)
Status = $C994

.endscope

.scope Pascal continued
.scope Status

;; Request 1 goes to <Pascal::KeyStatus>; any other is an error, with the carry clear.
;; Also: PSTATUS2 (IIEROM82)
OtherRequest = $C99E

.endscope
.endscope

.scope Pascal continued

;; Pascal 1.0's write hook: writes <EightyColumns::CurrentCharacter> through <Pascal::WriteEntry at JPWRITE>.
;;
;; At $C9AA.
;; Also: C9ENTRY (UNKN)
Write10Entry = $C9AA

;; Pascal's status request 1: ready when a key waits.
;; Out: X = 0, carry = set when a key waits
;; Entry:
;;   Ready = returns X = 0 with the carry as it is; <Pascal::Status> branches here for request 0
;; Also: PSTATUS3 (IIEROM82)
KeyStatus = $C9B0

.endscope

.scope Pascal continued
.scope KeyStatus

;; Returns X = 0.
;; Also: PSTATUS4 (IIEROM82)
Ready = $C9B4

.endscope
.endscope

.scope CharacterIo continued

;; Finishes a key BASIC's input read: the right arrow (Control-U) takes the character under the cursor; quotes are
;; tracked in <MODE_QUOTES>; outside them, lowercase becomes uppercase while <MODE_UPPERCASE> is set. Then
;; <CharacterIo::Finish> returns the key.
;;
;; Outside quotes, a quote or a backspace over one enters them; inside, a quote, Control-X, a return or a backspace
;; over a quote leaves them.
;; In: A = <EightyColumns::CurrentCharacter> = the key
;; Also: NOESC (IIEROM82)
FinishKey = $C9B7

.endscope

.scope CharacterIo continued
.scope FinishKey

;; Outside quotes: a quote, or a backspace over one, enters them.
;; Also: B_NOPICK (IIEROM82)
TrackQuotes = $C9C6

;; Inside quotes: a quote, Control-X, a return, or a backspace over a quote leaves them.
;; Also: B_CHKCAN (IIEROM82)
InQuotes = $C9DF

;; Flips <MODE_QUOTES>.
;; Also: B_FLIP (IIEROM82)
ToggleQuotes = $C9F7

;; Leaves quotes: clears <MODE_QUOTES>.
;; Also: B_CANLIT (IIEROM82)
LeaveQuotes = $CA02

;; Makes a lowercase key uppercase while <MODE_UPPERCASE> is set and the line is outside quotes.
;; Also: B_FIXCHR (IIEROM82), UPSHIFT (UNKN), UPSHFT (IIETRM85)
Upshift = $CA0A

;; Returns the key through <CharacterIo::Finish>.
;; Also: B_INRET (IIEROM82)
Done = $CA24

.endscope
.endscope

.scope CharacterIo continued

;; Reads the character left of the cursor, moving the cursor left and back.
;; Out: FirmwareScratch = the character, with its high bit set; zero = set when it is a quote, or when the
;;   cursor is at the screen's top left, where nothing is read
;; Keeps: Y
;; Also: GETPRIOR (IIEROM82)
CharacterBefore = $CA27

.endscope

.scope CharacterIo continued
.scope CharacterBefore

;; Returns.
;; Also: GPX (IIEROM82)
Done = $CA49

.endscope
.endscope

.scope Pascal continued

;; Starts the firmware for Pascal 1.0: as <Pascal::Init>, with <MODE_PASCAL10> too.
;;
;; <Pascal::Init10Entry> jumps here.
;; Also: PINIT1_0 (IIEROM82, IIETRM85), C9PASINIT (UNKN)
Init10 = $CA4A

;; Starts the firmware for Pascal: the mode, the full 80-by-24 window and Pascal's video; with an 80-column card,
;; 80 columns, the alternate characters, the window cleared and the cursor shown.
;;
;; <Pascal::InitEntry at JPINIT> jumps here.
;; Out: X = 0, or <PASCAL_NO_DEVICE> when no card answers
;; Entry:
;;   SetMode = starts with the mode in A; <Pascal::Init10> jumps here
;; Also: PINIT (IIEROM82, IIETRM85)
Init = $CA4F

.endscope

.scope Pascal continued
.scope Init

;; Stores the mode from A, then starts.
;; Also: PINIT2 (IIEROM82, IIETRM85)
SetMode = $CA51

;; A card answered: 80 columns, the window cleared and the cursor shown.
;; Also: PIGOOD (IIEROM82, IIETRM85)
CardPresent = $CA62

.endscope
.endscope

.scope Pascal continued

;; Pascal's read: waits for a key and returns it with its high bit clear.
;;
;; <Pascal::ReadEntry at JPREAD> jumps here.
;; Out: A = <EightyColumns::CurrentCharacter> = the key, with its high bit clear; X = 0, or <PASCAL10_READ_X> for
;;   Pascal 1.0
;; Also: C8_PREAD (UNKN), PREAD (IIEROM82, IIETRM85), PASGETKEY (UNKN)
Read = $CA74

.endscope

.scope Pascal continued
.scope Read

;; Returns the key.
;; Also: PREADRET2 (IIEROM82, IIETRM85)
Done = $CA8A

.endscope
.endscope

.scope Pascal continued

;; Pascal's write: with the cursor hidden meanwhile, takes a GOTOXY's column or line, performs a control character
;; or displays any other.
;;
;; Control-^ starts a GOTOXY: the next two characters, less <GOTOXY_BIAS>, are its column and line. A displayed
;; character moves the cursor right; at the window's right edge it stays on the last column while
;; <MODE_TRANSPARENT> is set, else goes to the next line. <Pascal::WriteEntry at JPWRITE> jumps here.
;; In: A = the character
;; Out: X = 0
;; Also: PWRITE (IIEROM82, IIETRM85), PASPUTCHAR (UNKN)
Write = $CA8E

.endscope

.scope Pascal continued
.scope Write

;; A GOTOXY's next character: its column first.
;; Also: PWRITE2 (IIEROM82)
GotoXY = $CA9E

;; The GOTOXY's line, then the cursor moved to it and the column, ending the GOTOXY.
;; Also: GETY (IIEROM82)
Row = $CAAF

;; Not in a GOTOXY: Control-^ starts one, another control character is performed, and any other is displayed.
;; Also: PWRITE3 (IIEROM82)
NotGotoXY = $CACB

;; Control-^: sets <MODE_GOTOXY>, with the column not yet received.
;; Also: STARTXY (IIEROM82, IIETRM85)
StartGotoXY = $CADC

;; Displays the character, in Pascal's current video, and moves the cursor right.
;; Also: PWRITE4 (IIEROM82)
Printable = $CAEB

;; At the window's right edge: a return and a line feed.
;; Also: PWWRAP (IIEROM82)
Wrap = $CB09

;; Shows the cursor again.
;; Also: PWRITERET (IIEROM82, IIETRM85)
Done = $CB0F

.endscope
.endscope


;; Waits for a key, counting <RandomSeed>/<RandomSeedHigh> up meanwhile, then clears the keyboard strobe.
;; Out: A = the key, with its high bit set
;; Keeps: X, Y
;; Also: GETKEY80 (UNKN), GETKEY (IIEROM82, IIETRM85), GETKEYRND (UNKN)
WaitForKey = $CB15

.scope WaitForKey

;; Reads the keyboard.
;; Also: GETK2 (IIEROM82, IIETRM85)
Poll = $CB1B

.endscope


;; Tests for an 80-column card: with interrupts off, writes <AUX_TEST_BYTE> to <TextPage1>'s first byte in
;; auxiliary memory, through 80STORE and PAGE2, and reads it back, then restores the byte, PAGE2, 80STORE and the
;; interrupt flag.
;; Out: A = the byte read back; zero = set when it is <AUX_TEST_BYTE>, a card answered
;; Keeps: X
;; Also: TESTCARD (IIEROM82, IIETRM85), AUXPRESENT (UNKN)
TestAuxMemory = $CB24

.scope TestAuxMemory

;; 80STORE off unless it was on.
;; Also: STAY2 (IIEROM82, IIETRM85)
Restore80Store = $CB48

;; The interrupt flag back.
;; Also: STAY80 (IIEROM82)
RestoreInterrupts = $CB4D

;; Compares the byte read back with the one written.
;; Also: TESTFAIL (IIEROM82)
Compare = $CB4E

.endscope


;; Sets <TextBase>/<TextBaseHigh>, and their copies <EightyColumns::SavedTextBase>/
;; <EightyColumns::SavedTextBaseHigh>, to the firmware's line's address plus the window's left edge, which counts
;; half in 80 columns.
;;
;; When the caller of the BASIC entries allowed interrupts (<MODE_INTERRUPTS>), outside Pascal, it then calls
;; <Monitor:RestoreAfterFirmware> to let them in.
;; In: EightyColumns::CursorLine = the line
;; Keeps: A, X, Y
;; Entry:
;;   Row = takes the line in A
;; Also: C8_BASCALC (UNKN), BASCALC (IIEROM82), VTAB80 (UNKN)
LineBase = $CB51

.scope LineBase

;; The same for the line in A.
;; Also: BASCALC2 (IIEROM82)
Row = $CB54

;; Picks the line: A with the carry set, the firmware's otherwise.
;; Also: BSCLC1 (IIEROM82)
Calculate = $CB55

;; The high byte: page one's, plus the line's page.
;; Also: BSCLC1A (IIEROM82)
FromA = $CB5B

;; Stores the low byte and multiplies its third by five.
;; Also: BSCLC2 (IIEROM82, IIETRM85)
StoreLow = $CB6D

;; Adds the left edge, then lets interrupts in when the caller allowed them, outside Pascal.
;; Also: BASCLC3 (IIEROM82), VTAB40 (IIETRM85)
AddLeft = $CB7E

;; A back.
;; Also: BASCLCX (IIEROM82)
Done = $CB97

.endscope

.scope Control continued

;; Performs a control character at the firmware's cursor, through its handler in <HandlersLow at CTLADL> and
;; <HandlersHigh at CTLADH>.
;;
;; Control-G to Control-_ have entries; a 0 in <HandlersHigh> means no handler. A code above $1F reads past the
;; tables.
;; In: A = the code, $00-$1F
;; Out: carry = clear when a handler ran, set when the code has none
;; Keeps: A, Y
;; Also: CTLCHAR (IIEROM82, IIETRM85)
Perform = $CB99

.endscope

.scope Control continued
.scope Perform

;; No handler: the carry set.
;; Also: CTLCHARX (IIEROM82, IIETRM85)
NotHandled = $CBAB

;; Runs the handler, then the carry clear.
;; Also: CTLGO (IIEROM82), CTLGO0 (IIETRM85)
Handle = $CBAE

;; Y and A back.
;; Also: CTLRET (IIEROM82, IIETRM85)
Done = $CBB2

.endscope
.endscope

.scope Control continued

;; Goes to the handler of control character Y: pushes its page from A and its low byte minus one from
;; <HandlersLow at CTLADL>, and returns into it.
;; In: A = the handler's page, Y = the code
;; Also: CTLXFER (IIEROM82, IIETRM85), CTRLJUMP (UNKN)
Jump = $CBB6

;; Control-G: rings the bell, a pause and then <BELL_TOGGLES> toggles of the speaker.
;; Keeps: X
;; Also: X_BELL (IIEROM82, IIETRM85), BELL80 (UNKN)
Bell = $CBBC

.endscope

.scope Control continued
.scope Bell

;; Toggles the speaker once.
;; Also: C8_BELL2 (UNKN), BELL2 (IIEROM82, IIETRM85)
Click = $CBC3

.endscope
.endscope

.scope Control continued

;; Waits, as long as the Monitor's <Monitor:Delay> does for the same A, of which it is a copy.
;;
;; Apple's listing calls it WAIT, the Monitor's name for <Monitor:Delay>.
;; In: A = the count
;; Out: A = 0
;; Keeps: X, Y
;; Also: C8_WAIT (UNKN), DELAYA (UNKN)
Pause = $CBCF

.endscope

.scope Control continued
.scope Pause

;; The outer count.
;; Also: C8_WAIT2 (UNKN), WAIT2 (IIEROM82, IIETRM85)
Outer = $CBD0

;; The inner count.
;; Also: C8_WAIT3 (UNKN), WAIT3 (IIEROM82, IIETRM85)
Inner = $CBD1

.endscope
.endscope

.scope Control continued

;; Control-H: moves the cursor left; from the first column, to the last of the line above.
;; Also: X_BS (IIEROM82, IIETRM85), BACKSPC80 (UNKN)
Left = $CBDB

.endscope

.scope Control continued
.scope Left

;; The last column of the line above.
;; Also: BS40 (IIEROM82)
PreviousLine = $CBE2

;; Returns.
;; Also: BSDONE (IIEROM82, IIETRM85)
Done = $CBEB

.endscope
.endscope

.scope Control continued

;; Control-M: a carriage return. While BASIC's input reads a line (<MODE_INPUT>, outside Pascal), it clears the rest
;; of the line first; then the cursor goes to the first column and, outside Pascal, down a line.
;; Also: X_CR (IIEROM82, IIETRM85), CR80 (UNKN)
CarriageReturn = $CBEC

;; Finishes a carriage return: column 0, then a line feed unless the Pascal protocol is active.
;;
;; <Control::CarriageReturn> falls into it.
;; Keeps: X
;; Also: X_CRPAS (IIEROM82)
FinishReturn = $CBFD

.endscope

.scope Control continued
.scope FinishReturn

;; Also: X_CRRET (IIEROM82, IIETRM85)
Done = $CC0C

.endscope
.endscope

.scope Control continued

;; Control-Y: moves the cursor to the window's top line, column 0, and computes the line's base.
;; Out: A = 0
;; Keeps: X, Y
;; Also: X_EM (IIEROM82, IIETRM85), HOMECURSOR (UNKN)
Home = $CC0D

;; Control-Z: clears the cursor's line across the window, in the current video.
;; Out: Y = $FF
;; Keeps: X
;; Also: X_SUB (IIEROM82, IIETRM85), CLRLINE80 (UNKN)
ClearLine = $CC1A

.endscope

.scope Control continued
.scope ClearLine

;; Stores a blank from column Y down to column 0.
;; In: Y = the column
;; Also: X_SUB80 (IIEROM82)
Blank = $CC1D

;; Also: X_SUBLP (IIEROM82)
Loop = $CC1F

.endscope
.endscope

.scope Control continued

;; Control-\: moves the cursor right; at the window's right edge, does a <CarriageReturn at X_CR> instead.
;; Keeps: X
;; Also: X_FS (IIEROM82, IIETRM85), FWDSPACE80 (UNKN)
Right = $CC26

.endscope

.scope Control continued
.scope Right

;; Also: X_FSRET (IIEROM82, IIETRM85)
Done = $CC33

.endscope
.endscope

.scope Control continued

;; Control-_: moves the cursor up a line, but not above the window's top line.
;; Keeps: X, Y
;; Also: X_US (IIEROM82, IIETRM85), UP80 (UNKN)
Up = $CC34

.endscope

.scope Control continued
.scope Up

;; Undoes the step: the cursor was on the window's top line. On line 0 the line's base is already right.
;; Also: X_US1 (IIEROM82)
AtTop = $CC40

;; Also: X_US2 (IIEROM82)
SetBase = $CC45

;; Also: X_USRET (IIEROM82)
Done = $CC48

.endscope
.endscope

.scope Control continued

;; Control-N: normal video: clears <MODE_INVERSE> and sets <InverseMask> to <MASK_NORMAL>.
;; Keeps: X
;; Also: X_SO (IIEROM82, IIETRM85), NORMAL80 (UNKN)
Normal = $CC49

;; Control-O: inverse video: sets <MODE_INVERSE> and sets <InverseMask> to <MASK_INVERSE>.
;; Keeps: X
;; Also: X_SI (IIEROM82, IIETRM85), INVERSE80 (UNKN)
Inverse = $CC52

;; Stores the mode byte and the inverse mask.
;; In: A = the mode, Y = the mask
;; Keeps: A, X, Y
;; Also: STUFFINV (IIEROM82, IIETRM85), SETINVFLG (UNKN)
StoreVideo = $CC59

;; The low bytes of each control character's handler address minus one, Control-G to Control-_: <Perform> reads
;; the entry for code Y at HandlersLow - <CONTROL_G> + Y.
;; Also: CTLADL (IIEROM82, IIETRM85), CTRLLOW (UNKN)
HandlersLow = $CC5F

;; The high bytes of each control character's handler address minus one; 0 where the character has none.
;; Also: CTLADH (IIEROM82, IIETRM85), CTRLPAGE (UNKN)
HandlersHigh = $CC78

;; Control-J, a line feed: moves the cursor down a line; on the window's bottom line, scrolls the window up instead.
;; Keeps: X
;; Also: X_LF (IIEROM82, IIETRM85), LF80 (UNKN)
LineFeed = $CC91

.endscope

.scope Control continued
.scope LineFeed

;; Puts the cursor back on the window's bottom line, then scrolls up.
;; Also: X_LF2 (IIEROM82, IIETRM85), SCROLL80 (UNKN)
AtBottom = $CC9E

.endscope
.endscope

.scope Control continued

;; Control-W: scrolls the window up a line and clears its bottom line.
;; Keeps: X
;; Also: SCROLLUP (IIEROM82, IIETRM85), SCROLLUP80 (UNKN)
ScrollUp = $CCA4

;; Control-V: scrolls the window down a line and clears its top line.
;; Keeps: X
;; Also: SCROLLDN (IIEROM82, IIETRM85), SCROLLDN80 (UNKN)
ScrollDown = $CCAA

;; Scrolls the window a line, then goes to <FinishScroll>.
;;
;; In 80 columns, it scrolls main memory's half of each line and then auxiliary memory's, with <WindowWidth>
;; halved while it does.
;; X as the caller had it is on the stack, for <FinishScroll>.
;; In: X = <SCROLL_UP> or <SCROLL_DOWN>
;; Also: SCROLL1 (IIEROM82), SCROLLIT (IIETRM85)
Scroll = $CCAE

.endscope

.scope Control continued
.scope Scroll

;; Scrolls main memory's half, the whole line in 40 columns.
;; Also: SCROLL2 (IIEROM82)
Lines = $CCB8

.endscope
.endscope

.scope Control continued

;; Moves the window's lines a line up or down in the text memory switched in, from the edge <ScrollEdges> gives
;; by the step <ScrollSteps> gives.
;;
;; Scrolling down copies one line more at the end, the window's top line into the one below it.
;; In: X = <SCROLL_UP> or <SCROLL_DOWN>
;; Keeps: X
;; Also: SCRLSUB (IIEROM82)
ScrollLines = $CCD1

.endscope

.scope Control continued
.scope ScrollLines continued

;; Also: MSCRL0 (IIEROM82)
Start = $CCDD

;; The line just computed is the next one copied into.
;; Also: MSCRL1 (IIEROM82)
NextLine = $CCE1

;; Also: MSCRL2 (IIEROM82)
CopyByte = $CCF9

;; Going down, the window's top line is the last copied.
;; Also: MSCRLRET (IIEROM82)
LastLine = $CD02

;; Also: ONEMORE (IIEROM82)
CopyLast = $CD09

;; Also: MSCRLRTS (IIEROM82)
Done = $CD10

.endscope
.endscope

.scope Control continued

;; Finishes a scroll: clears the line it left empty, the bottom line going up and the top line going down, puts X
;; back, and computes the cursor line's base. Falls into <ToLineBase>.
;; X as the caller of <ScrollUp> or <ScrollDown> had it is on the stack.
;; In: X = <SCROLL_UP> or <SCROLL_DOWN>
;; Also: X_SCRLRET (IIEROM82)
FinishScroll = $CD11

.endscope

.scope Control continued
.scope FinishScroll

;; Also: X_SCRLRET2 (IIEROM82)
ClearEmpty = $CD17

.endscope
.endscope

.scope Control continued

;; Computes the base of the cursor's line, the exit <LineFeed> and <ClearToEndOfWindow> branch to.
;; Also: X_LFRET (IIEROM82)
ToLineBase = $CD20

;; Control-K: clears from the cursor to the end of its line, then each line below it in the window.
;; Keeps: X
;; Also: X_VT (IIEROM82, IIETRM85), CLREOP80 (UNKN)
ClearToEndOfWindow = $CD23

.endscope

.scope Control continued
.scope ClearToEndOfWindow

;; Also: X_VTLOOP (IIEROM82, IIETRM85)
NextLine = $CD2C

;; Also: X_VTNEXT (IIEROM82, IIETRM85)
CheckLine = $CD32

.endscope
.endscope

.scope Control continued

;; Control-L: homes the cursor and clears the window.
;; Keeps: X
;; Also: X_FF (IIEROM82, IIETRM85), CLRSCRN80 (UNKN)
HomeAndClear = $CD42

;; Control-]: clears from the cursor to the end of its line.
;; Out: Y = <WindowWidth> when the cursor is inside the window, else as it was
;; Keeps: X
;; Also: X_GS (IIEROM82, IIETRM85), CLREOL80 (UNKN)
ClearToEndOfLine = $CD48

;; Stores blanks in the current video from column Y to the window's right edge.
;;
;; It stores the first blank before it compares, so it stores one at Y even when Y is at the edge or past it.
;; In: Y = the column
;; Out: Y = the column after the last blank, <WindowWidth> when Y was inside the window, carry = set
;; Keeps: X
;; Entry:
;;   Check = stores nothing when Y is at the edge or past it: <ClearToEndOfLine> enters here
;; Also: X_GSEOLZ (IIEROM82, IIETRM85)
ClearLineFrom = $CD4E

.endscope

.scope Control continued
.scope ClearLineFrom

;; Stores blanks from column Y to the window's right edge, but none when Y is at the edge or past it.
;; In: Y = the column
;; Also: X_GS2 (IIEROM82)
Check = $CD54

.endscope
.endscope

.scope Control continued

;; Control-Q: sets the full 40-column window, below the graphics when graphics are shown, and converts the screen
;; with <Columns::To40> if 80 columns are on.
;; Keeps: X
;; Also: X_DC1 (IIEROM82, IIETRM85), SET40COL (UNKN)
Columns40 = $CD59

.endscope

.scope Control continued
.scope Columns40

;; Also: X_DC1B (IIEROM82)
SetTop = $CD64

;; Also: X_DC1RTS (IIEROM82, IIETRM85)
Done = $CD76

.endscope
.endscope

.scope Control continued

;; Control-R: when auxiliary memory answers, sets the full 80-column window, below the graphics when graphics are
;; shown, and converts the screen with <Columns::To80> unless 80STORE is already on.
;; Keeps: X
;; Also: X_DC2 (IIEROM82, IIETRM85)
Columns80 = $CD77

.endscope

.scope Control continued
.scope Columns80

;; Converts the screen only while 80STORE is off.
;; Also: X_DC2B (IIEROM82)
CheckStore80 = $CD88

.endscope
.endscope

.scope Control continued

;; Control-U: leaves the 80-column firmware with <QuitFirmware>, unless the Pascal protocol is active.
;; Entry:
;;   Done = the return <Columns80> shares
;; Also: X_NAK (IIEROM82, IIETRM85), QUIT80 (UNKN)
Quit = $CD90

.endscope

.scope Control continued
.scope Quit

;; The return <Columns80> shares.
;; Also: X_NAKRET (IIEROM82), X_DC2RET (IIEROM82)
Done = $CD9A

.endscope
.endscope


;; Sets the window to the whole 80-column screen: 80 columns by 24 lines from the top left.
;;
;; At $CD9B.
;; Out: A = 24
;; Keeps: X, Y
;; Also: FULL80 (IIEROM82, IIETRM85)
FullWindow80 = $CD9B

;; Leaves the 80-column firmware: the full 40-column window, the screen converted to 40 columns if 80 columns are
;; on, the cursor on the last line at column 0, the primary character set, <MODE_INACTIVE>, and the Monitor's
;; screen and keyboard hooks back.
;;
;; At $CDAA.
;; Also: QUIT (IIEROM82, IIETRM85), OFF80 (UNKN)
QuitFirmware = $CDAA

.scope QuitFirmware

;; The cursor on the last line, at column 0.
;; Also: QUIT2 (IIEROM82)
HomeBottom = $CDC0

.endscope

.scope Columns continued

;; Converts the screen from 80 to 40 columns, keeping each line's left 40 columns, then turns 80STORE and 80 columns
;; off.
;;
;; It converts from the last line up to line 0, or to line 20 when graphics are shown, and puts the cursor
;; back as it was.
;; Keeps: X
;; Also: SCRN84 (IIEROM82, IIETRM85), SCR80TO40 (UNKN)
To40 = $CDDB

.endscope

.scope Columns continued
.scope To40

;; Also: SCR40 (IIEROM82), SCR1 (IIETRM85)
NextLine = $CDEA

;; Turns 80STORE and 80 columns off, then goes to <Finish>.
;; Also: SCR40RET (IIEROM82), SCR4 (IIETRM85)
Done = $CE01

.endscope
.endscope

.scope Columns continued

;; Converts the line at <TextBase> from 80 to 40 columns, from column 39 down, with interrupts off.
;; Keeps: X
;; Also: ATEFOR (IIEROM82)
LineTo40 = $CE0A

.endscope

.scope Columns continued
.scope LineTo40

;; Also: ATEFOR1 (IIEROM82)
NextColumn = $CE13

.endscope
.endscope

.scope Columns continued

;; Copies the 80-column character before <Column>, from the half of the line switched in, into main memory's
;; 40-column line at the same column, and moves <Column> back to it.
;;
;; Column c's byte is at c/2 in its half, so the copy, working down, never overwrites a byte it has still to read.
;; Out: Y = the new <Column>
;; Keeps: X
;; Also: GET84 (IIEROM82)
CopyColumnTo40 = $CE22

;; Converts the screen from 40 to 80 columns, then turns 80 columns on.
;;
;; It converts from the last line up to line 0, or to line 20 when graphics are shown, and puts the cursor
;; back as it was.
;; Keeps: X
;; Also: SCRN48 (IIEROM82, IIETRM85), SCR40TO80 (UNKN)
To80 = $CE32

.endscope

.scope Columns continued
.scope To80

;; Also: SCR80 (IIEROM82), SCR5 (IIETRM85)
NextLine = $CE3E

;; Turns 80 columns on.
;; Also: SCR80RET (IIEROM82), SCR9 (IIETRM85)
Done = $CE55

.endscope
.endscope

.scope Columns continued

;; Finishes a conversion: puts the cursor back from the stack, where <To40> and <To80> push its line, then its
;; column, and computes its line's base.
;; Keeps: X, Y
;; Also: SCRNRET (IIEROM82, IIETRM85)
Finish = $CE58

;; Converts the line at <TextBase> from 40 to 80 columns, the even columns into auxiliary memory and the odd ones
;; into main memory, then blanks the right half of the 80-column line, with interrupts off.
;;
;; Column c goes to byte c/2 of its half, so the conversion, working up, never overwrites a byte it has still to
;; read.
;; Keeps: X
;; Also: FORATE (IIEROM82)
LineTo80 = $CE63

.endscope

.scope Columns continued
.scope LineTo80

;; An even column into auxiliary memory, then the odd one after it into main memory.
;; Also: FORATE1 (IIEROM82)
NextColumn = $CE6F

.endscope
.endscope

.scope Columns continued

;; Blanks bytes 20-39 of the line at <TextBase> in the half switched in, columns 40-79 of an 80-column line: normal
;; blanks, or inverse ones when <InverseMask> says so.
;; Keeps: X
;; Also: CLRHALF (IIEROM82, IIETRM85), CLRRIGHT (UNKN)
ClearRightHalf = $CE91

.endscope

.scope Columns continued
.scope ClearRightHalf

;; Also: CLRHALF2 (IIEROM82)
Loop = $CE9B

.endscope
.endscope

.scope Columns continued

;; Stores a character at byte Y/2 of the line at <TextBase>, in the half switched in, and moves <Column> on.
;; In: A = the character, Y = the 80-column column
;; Out: Y = the new <Column>
;; Keeps: A, X
;; Also: PUTCOL80 (UNKN)
StoreColumn = $CEA3

.endscope


;; Sets the 80-column firmware's cursor column, and the Monitor's <::CursorColumn> and
;; <EightyColumns::LastCursorColumn> to go with it.
;;
;; At $CEAF. In 40 columns the Monitor's column is the same. In 80 columns it is 0, or, when fewer than
;; <EDGE_COLUMNS> columns are left to the window's right edge, 40 less the columns left.
;; In: A = the column
;; Out: A = the column
;; Keeps: X, Y
;; Also: SETCH (IIEROM82)
SetCursorColumn = $CEAF

.scope SetCursorColumn

;; Also: SETCHRTS (IIEROM82)
Done = $CED9

.endscope

.scope Screen continued

;; Flips bit 7 of the character at the cursor, which shows or hides the cursor.
;; Keeps: A, X, Y
;; Also: INVERT (IIEROM82, IIETRM85)
InvertCursor = $CEDD

;; Stores a character at column Y of the cursor's line, with bit 7 flipped when <InverseMask> says inverse. Falls
;; into <OverflowByte>.
;; In: A = the character, Y = the column
;; Out: overflow = set
;; Keeps: A, X, Y
;; Also: STORCHAR (IIEROM82, IIETRM85), PUTINV (UNKN)
StoreCharacter = $CEF2

.endscope

.scope Screen continued
.scope StoreCharacter

;; Writes the character: <OverflowByte> sets overflow for <Access>.
;; Also: STOR2 (IIEROM82, IIETRM85)
Store = $CEF9

.endscope
.endscope

.scope Screen continued

;; <StoreCharacter>'s RTS, $60, which `bit OverflowByte` reads to set overflow: <Access>'s write.
;; Also: SEV (IIEROM82, IIETRM85)
OverflowByte = $CF00

;; Reads the character at column Y of the cursor's line.
;; In: Y = the column
;; Out: A = the character, overflow = clear
;; Keeps: X, Y
;; Also: PICK (IIEROM82, IIETRM85), GETSCRCHAR (UNKN)
ReadCharacter = $CF01

;; Reads or writes the character at column Y of the line at <TextBase>.
;;
;; In 80 columns the even columns are in auxiliary memory, which <Page2On> switches in while 80STORE is on, and the
;; odd ones in main memory; interrupts are off while auxiliary memory may be in.
;; In: Y = the column, overflow = set to write A, clear to read, A = the character to write
;; Out: A = the character read; the character written when writing
;; Keeps: X, Y, overflow
;; Also: SCREENIT (IIEROM82)
Access = $CF06

.endscope

.scope Screen continued
.scope Access

;; Reads the byte, then main memory back, and leaves the character on the stack.
;; Also: C8_SCRN2 (UNKN), SCRN2 (IIEROM82)
Read80 = $CF1E

;; Writes the byte in its half, then main memory back.
;; Also: STOR80 (IIEROM82)
Write80 = $CF2A

;; Also: SCRN3 (IIEROM82)
Write80Byte = $CF37

;; 40 columns: byte Y.
;; Also: SCRN40 (IIEROM82)
Column40 = $CF40

;; Also: STOR40 (IIEROM82, IIETRM85)
Write40 = $CF4A

;; The character from the stack, and the column back.
;; Also: STPKEXIT (IIEROM82)
Done = $CF4E

.endscope
.endscope

.scope Screen continued

;; Saves the character at the cursor in <EightyColumns::CurrentCharacter> and shows a "+" there in the opposite
;; video: the escape mode's cursor.
;; Keeps: A, X, Y
;; Also: ESCON (IIEROM82, IIETRM85), ESCCURSOR (UNKN)
ShowEscapeCursor = $CF52

;; Puts the character saved in <EightyColumns::CurrentCharacter> back at the cursor.
;; Keeps: A, X, Y
;; Entry:
;;   Store = writes A at column Y, with Y and A pushed: <ShowEscapeCursor> enters here
;; Also: ESCOFF (IIEROM82, IIETRM85), RESTCHAR (UNKN)
RestoreCharacter = $CF65

.endscope

.scope Screen continued
.scope RestoreCharacter

;; Writes A at column Y, then takes Y and A back from the stack, where the caller pushed A, then Y.
;; In: A = the character, Y = the column
;; Also: ESCRET (IIEROM82, IIETRM85)
Store = $CF6E

.endscope
.endscope


;; Copies the Monitor, $F800-$FFFF, from ROM into the language card's RAM, then puts back the bank and the memory
;; it read.
;;
;; At $CF78. It reads the ROM while it writes the RAM, with interrupts off. It puts back bank 2 or bank 1, reading
;; RAM or ROM as before, but not whether RAM could be written. It copies through <OutputHook>, whose low byte it
;; puts back and whose high byte it leaves at $C3, slot 3's page.
;; Keeps: A
;; Also: COPYROM (IIEROM82, IIETRM85), LCMONCOPY (UNKN)
CopyMonitorToRam = $CF78

.scope CopyMonitorToRam

;; Also: COPYROM2 (IIEROM82, IIETRM85)
CopyByte = $CF95

;; Bank 2, ROM read.
;; Also: LCB2ROM (IIEROM82)
Bank2Rom = $CFB3

;; Bank 1, RAM read.
;; Also: LCB1 (IIEROM82)
Bank1 = $CFB9

;; Bank 1, ROM read.
;; Also: LCB1ROM (IIEROM82)
Bank1Rom = $CFC2

;; Also: COPYRET (IIEROM82), ROMOK (IIETRM85)
Done = $CFC5

.endscope

.scope Pascal continued

;; Sets up a Pascal call: the full 80-column window unless <MODE_TRANSPARENT> is set, <InverseMask> from
;; <MODE_INVERSE>, and <TextBase> from <EightyColumns::SavedTextBase>.
;; Keeps: X, Y
;; Also: PSETUP (IIEROM82, IIETRM85), PASRESTORE (UNKN)
Setup = $CFC8

.endscope

.scope Pascal continued
.scope Setup

;; Normal video, or inverse with <MODE_INVERSE>: <MASK_NORMAL> shifted right is <MASK_INVERSE>.
;; Also: PSETUP2 (IIEROM82)
SetVideo = $CFD2

;; Also: PSETUPRET (IIEROM82, IIETRM85)
RestoreBase = $CFDF

.endscope
.endscope

.scope Functions continued

;; The 40-column handlers of functions 0-5, which <Dispatch40> reads at Handlers40 + Y.
;;
;; Functions 6 and 7 never reach it, and function 8, <FIRMWARE_SET_WINDOW>, reads its entry from <Control::ScrollSteps>'
;; third byte.
;; Also: F_TABLE (IIEROM82, IIETRM85)
Handlers40 = $CFEA

.endscope

.scope Control continued

;; The line step for each direction of <ScrollLines>: -1 for <SCROLL_DOWN>, +1 for <SCROLL_UP>.
;;
;; Its third byte is <Functions::Handlers40>' entry for function 8, <FIRMWARE_SET_WINDOW>, as functions 6 and 7
;; never read theirs.
;; Also: PLUSMINUS1 (IIEROM82)
ScrollSteps = $CFF0

.endscope

.scope Functions continued

;; The 80-column handlers of functions 0-5, which <Dispatch80> reads at Handlers80 + Y.
;;
;; Functions 6 and 7 never reach it, and function 8, <FIRMWARE_SET_WINDOW>, reads its entry from <Control::ScrollEdges>'
;; third byte.
;; Also: B_TABLE (IIEROM82)
Handlers80 = $CFF3

.endscope

.scope Control continued

;; The page-zero address of the edge each direction of <ScrollLines> starts from: <WindowBottom> for
;; <SCROLL_DOWN>, <WindowTop> for <SCROLL_UP>.
;;
;; Its third byte is <Functions::Handlers80>' entry for function 8, <FIRMWARE_SET_WINDOW>, as functions 6 and 7
;; never read theirs. Nothing reads the three bytes after it.
;; Also: WNDTAB (IIEROM82)
ScrollEdges = $CFF9

.endscope


;; Inherit: <Monitor:ExpansionRomOff>
;; Also: CLRROM (A2RM79, IIEROM82, IIETRM85)
ExpansionRomOff = $CFFF

.scope SelfTest continued

;; The byte of the $E000-$FFFF ROM that <ChecksumHigh> compares that ROM's sum with, this byte left out: the last
;; byte of AppleSoft, below the Monitor.
HighRomChecksum = $F7FF

.endscope

