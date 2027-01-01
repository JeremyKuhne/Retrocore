; rom: $C100-$CFFF sha256=463fc7ddec0b5a337d1b98873119fdf77c9ca9ecb50f74684c0668d9b9299375
; data: $C244-$C25B
; data: $C2EE-$C2F1
; data: $C2FE-$C2FF
; data: $C306-$C306
; data: $C30B-$C310
; data: $C3F2-$C3F3
; data: $C4C1-$C4C7
; data: $C7B4-$C7FF
; data: $C84A-$C84C
; data: $C873-$C873
; data: $C96B-$C98C
; data: $C9A4-$C9A9
; data: $CAD5-$CAD5
; data: $CB9E-$CBD3
; data: $CF37-$CF39
; data: $CFFF-$CFFF
;; The names of the Enhanced Apple IIe's internal firmware, $C100-$CFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../IIeEquates.asm"

;; The firmware function that prints a character in 80 columns, for <Monitor:ScreenOutByWidth>: 0 on the Enhanced IIe.
FIRMWARE_OUTPUT = 0

;; The Enhanced IIe's mode bit 0: MouseText off, so that inverse capitals written as $40-$5F show as inverse capitals
;; with the alternate character set. Control-X sets it and Control-[ clears it.
;; Also: M_MOUSE (IIETRM85)
MODE_MOUSETEXT_OFF = 1

;; The internal $C100-$CFFF ROM was in (INTCXROM on).
STATE_INTERNAL_CX_ROM = 1

;; The Enhanced IIe's mode bit 1: Pascal 1.0, which <Pascal::Init10> starts.
;; Also: M_PAS1_0 (IIETRM85)
MODE_PASCAL10 = 2

;; The format position at which <LineAssembler::ParseOperand> reads the operand's number: the characters of positions
;; 5 down to this one come before it, those of 2 down to 0 after it.
OPERAND_NUMBER_POSITION = 3

;; The error <Pascal::StatusEntry> returns in X for a request other than 0 and 1.
PASCAL_BAD_REQUEST = 3

;; The Enhanced IIe's mode bit 2: Pascal's text is inverse.
;; Also: M_VMODE (IIETRM85)
MODE_INVERSE = 4

;; The byte the IIe's Monitor has at <Monitor:ModelId>.
MODEL_ID_IIE = 6

;; The Enhanced IIe's mode bit 3 while BASIC calls the firmware: the key being read may start an escape sequence, and
;; control characters are not printed. <CharacterIo::Enter> sets it for a key read that allows them, and printing a
;; character clears it.
;; Also: M_CTL (IIETRM85)
MODE_ESCAPES = 8

;; The Enhanced IIe's mode bit 3 in Pascal: <Pascal::Write> has started a GOTOXY and waits for its column and line.
;; Also: M_GOXY (IIETRM85)
MODE_GOTOXY = 8

;; The error <Pascal::Init> returns in X when the IIe has no auxiliary memory.
PASCAL_NO_DEVICE = 9

;; Language card RAM bank 2 was read: bits 3 and 1, which touch <LanguageCardBank1ReadWrite>, then
;; <LanguageCardBank2ReadWrite>.
STATE_LANGUAGE_CARD_BANK2 = 10

;; The firmware function that sets the window's width and bottom for 40 or 80 columns and moves the cursor to the
;; bottom line: $0C on the Enhanced IIe.
FIRMWARE_SET_WINDOW = 12

;; Language card RAM bank 1 was read: bits 3 and 2, which touch <LanguageCardBank1ReadWrite> twice.
STATE_LANGUAGE_CARD_BANK1 = 12

;; The Enhanced IIe's mode bit 4: Pascal's cursor is hidden (Control-F; Control-E shows it).
;; Also: M_CURSOR (IIETRM85)
MODE_CURSOR_OFF = 16

;; Writes went to auxiliary memory (RAMWRT on).
STATE_AUX_WRITE = 16

;; What Pascal's GOTOXY adds to its column and line: they arrive as characters from the space up.
GOTOXY_BIAS = 32

;; The bit the mnemonic hash sets as it shifts, once the opcode's first 1 bit has shifted out.
HASH_GROUP_BIT = 32

;; The Enhanced IIe's mode bit 5: the control characters are off, but for those with
;; <Control::RUNS_WHEN_DISABLED> (escape Control-D turns them off, escape Control-E on).
;; Also: M_CTL2 (IIETRM85)
MODE_CONTROLS_OFF = 32

;; Reads came from auxiliary memory (RAMRD on).
STATE_AUX_READ = 32

;; The count <WriteCassetteHeader>'s half cycle leaves in Y for the next one; callers adjust it for the time their own
;; code takes.
NEXT_HALF_CYCLE_DELAY = 44

;; The count a 1 bit's half cycle adds to a 0 bit's.
ONE_DELAY = 50

;; 80STORE and PAGE2 were both on, so the auxiliary text page was mapped in.
STATE_PAGE2 = 64

;; <InverseMask> for inverse text: the 80-column firmware stores characters with bit 7 clear.
MASK_INVERSE = 127

;; The Enhanced IIe's mode bit 7: the firmware is Pascal's.
;; Also: M_PASCAL (IIETRM85)
MODE_PASCAL = 128

;; The count at which <ReadCassetteBit::Transition> tells a 1 from a 0: a bit long enough to count Y down past 0
;; leaves it at this or above.
READ_ONE_THRESHOLD = 128

;; The auxiliary zero page and stack were in (ALTZP on).
STATE_AUX_ZERO_PAGE = 128

;; The byte <TestAuxMemory> writes to auxiliary memory and reads back.
AUX_TEST_BYTE = 136

;; TXA, TXS, TAX, TSX, DEX and NOP, and the opcodes $DA and $FA, as the Monitor's group bits keep them: they skip the
;; mnemonic hash's first step.
TXA_GROUP = 138

;; Inherit: <Monitor:Disassembler::RELATIVE_FORMAT>
RELATIVE_FORMAT = 157

;; What <LineAssembler::Parse> takes from a letter shifted left: it leaves the letter's code, counted from "?" as
;; the Monitor's mnemonics count it, in bits 1-5, below bits 6 and 7 set.
LETTER_OFFSET = 190

;; How many times the bell toggles the speaker.
BELL_TOGGLES = 192

;; What <Pascal::Read> returns in X for Pascal 1.0, slot 3's page, where Pascal 1.1 gets 0.
PASCAL10_READ_X = 195

;; The high byte of slot 3's ROM page, which <ExpansionRomSlot> holds while the firmware's $C800 ROM is in.
SLOT3_ROM_PAGE = 195

;; The mask that turns a lowercase letter into uppercase: it clears bit 5.
UPPERCASE_MASK = 223

;; The byte <TestAuxRam> writes to auxiliary memory.
AUX_RAM_TEST_BYTE = 238

;; <InverseMask> for normal text: the 80-column firmware stores characters as they are.
MASK_NORMAL = 255

;; <EightyColumns::Mode> while the 80-column firmware is not active.
MODE_INACTIVE = 255

;; AppleSoft's routine that points <DestinationEnd> at an array's data, past its header: two bytes for each dimension, A
;; of them, and five more.
;; In: A = the array's dimensions, SourceStart = the array
;; See: <AppleSoft:Variables::ElementsStart::FromCount>
FMAPT1 = 57583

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
;; <Control::PerformUnlessDisabled> skips the codes without <Control::RUNS_WHEN_DISABLED> while escape mode or
;; escape Control-D turns them off, and Control-E, Control-F, Control-X and Control-[ show and hide Pascal's cursor
;; and turn MouseText off and on.
.scope Control

;; <Scroll>'s direction in Y: down, toward the bottom of the window.
SCROLL_DOWN = 0

;; <Scroll>'s direction in Y: up, toward the top of the window.
SCROLL_UP = 1

;; The first control code with a handler, Control-E: <Control::HandlersLow> starts there.
;; Also: CTRL_FIRST (UNKN)
FIRST_CODE = 5

;; In <Control::HandlersHigh>: the handler runs even while <MODE_CONTROLS_OFF> or <MODE_ESCAPES> turns the control
;; characters off. It takes the place of the handler's page's bit 7.
;; Also: CTRL_ALWAYS (UNKN)
RUNS_WHEN_DISABLED = 128

.endscope

;; The handlers of the firmware's functions, which <DispatchFunction> performs for the Monitor by the number in Y
;; (FirmwareFunctions.asm's FIRMWARE_ constants), and the exits they share.
;;
;; The dispatcher reaches most handlers by RTS through a table of their addresses minus one, so each of them starts in
;; page $C1, after its first byte. A screen function has two handlers: a 40-column one, and an 80-column one that runs
;; while the 80-column firmware is active. Every function but the reset, when it starts the self-test, leaves through
;; <Functions::Return>, which puts the ROM back as <Monitor:CallFirmware> found it.
.scope Functions

;; The bit of <RandomSeedHigh> whose every change makes <GetKey40> blink.
BLINK_BIT = 64

;; The highest page <ResetFirmware> spoils.
SPOIL_FIRST_PAGE = 191

;; The page every handler in <Handlers> is in: <Dispatch> pushes it as the high byte of the handler's address minus one.
;; Apple's BFUNCPG is the address $C100, the page's start.
;; Also: CXFUNC_PAGE (UNKN), BFUNCPG (IIEROM82, IIETRM85)
HANDLER_PAGE = 193

;; The bits of <EightyColumns::Mode> that send the functions from 5 up to the first half of <Handlers>, the 40-column
;; and shared handlers: Pascal's bits (<MODE_PASCAL>, <MODE_CURSOR_OFF>, <MODE_INVERSE>, <MODE_PASCAL10>) and bit 6,
;; which the firmware never sets, so that <MODE_INACTIVE> has it. Apple's listing writes the mask
;; M.PASCAL+M.6+M.4+M.2+M.1: "if any of these 5 bits is on, then the mode is not video firmware" (IIETRM85).
HANDLERS40_MODE_BITS = 214

;; The block <GetKey40> shows for the cursor, alternating with the character under it.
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

;; The entry that ends a group of switches.
GROUP_END = 0

;; What a page of the I/O space is moved up by, to bank 1 of the language card's $D000-$DFFF.
BANK1_OFFSET = 16

;; What a pattern is exclusive-ored with between passes while the screen is drawing, to vary the next pass.
PATTERN_MIX = 165

;; The <SwitchStates> entry for the speaker, which only clicks and has no state to check.
STATE_CLICK = 255

.endscope


;; Inherit: <Monitor:LOC1>
LOC1 = $01

.scope SelfTest continued

;; The page the RAM test is filling or checking, a scoped name for <LOC1>.
;;
;; <RamTest> counts it from $01 through $FF on each pass, filling the pages and then checking them. Pages $C0-$CF,
;; the I/O space, test bank 1 of the language card instead, through <Pointer>.
;; Also: TESTPAGE (UNKN)
Page = $01

;; The RAM test's pointer to the page it is testing, a page address with the low byte 0.
;;
;; <RamTest> sets its high byte from <Page>, adding <BANK1_OFFSET> for the pages $C0-$CF so that they reach bank 1
;; of the language card at $D000-$DFFF, and fills or checks the page through it.
;; Also: TESTPTR (UNKN)
Pointer = $02

;; The high byte of <Pointer>.
PointerHigh = $03

;; The number of passes the RAM test has left after this one.
;;
;; <RamTest> sets it to 4 and makes five passes, each going on from the pattern the last one ended with.
;; Also: TESTCOUNT (UNKN)
PassesLeft = $04

.endscope


;; Inherit: <Monitor:CV>
CV = $25

.scope Functions continued

;; The line the Monitor passes <BaseOfRow> and <BaseOfLine>.
PassedLine = $28

.endscope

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

.scope Functions continued

;; The column the Monitor's <Monitor:ClearLineFrom> passes <ClearLineFrom40> and <ClearLineFrom80>.
PassedColumn = $2A

;; The opcode the Monitor's <Decode at Monitor:Disassembler::Decode> passes <Decode>.
PassedOpcode = $2A

.endscope

.scope ReadCassetteData

;; The checksum of the bytes read: <PlotMask>'s byte.
Checksum = $2E

.endscope

.scope ReadCassetteBit

;; The tape input's last level, which <Transition> compares the input with: <OperandLength>'s byte.
LastLevel = $2F

.endscope

;; The internals of the Enhanced IIe's mini-assembler, which <AssembleLine> runs for each line the Monitor reads at its
;; "!" prompt: the line's address and mnemonic, its operand, the search for the opcode, the branch offsets, and
;; storing the instruction.
;;
;; Its first piece, <LineAssembler::ParseOperand>, is at $C4C8, among the interrupt code; the rest is at $CF3A-$CFFE.
;; Not the Monitor's <Monitor:MiniAssembler>, which holds the entries this code jumps back to.
.scope LineAssembler

;; The operand's length in bytes, 0 to 2, as <ParseOperand> reads it. <SavedOutputY>'s byte.
OperandBytes = $35

.endscope

.scope LineAssembler continued
.scope FindOpcode

;; The opcode being tried.
Opcode = $3D

.endscope
.endscope

.scope LineAssembler continued
.scope Parse

;; The mnemonic's letters left to parse.
LettersLeft = $3D

.endscope
.endscope

.scope LineAssembler continued
.scope StoreInstruction

;; The instruction as assembled: the opcode, then the operand in <Address2> and <Address2High>.
Instruction = $3D

.endscope
.endscope

.scope LineAssembler continued
.scope FindOpcode continued

;; The format the parsed operand has.
Format = $44

.endscope
.endscope

.scope LineAssembler continued

;; The operand's format as the line assembler builds it: <ParseOperand>'s match bits, one for each format position,
;; which <CheckFormat> combines with <OperandBytes>. <Address5>'s byte.
Format = $44

.endscope


;; Applesoft's line number, which the cassette helper borrows for a length: of a shape table, or of an array.
;;
;; <AppleSoftCassette> reads a shape table's two-byte length from the tape into <LineNumber>/<LineNumber>+1 for
;; `SHLOAD`, and <AppleSoftCassette::ArrayBlock> adds an array's length, which Applesoft leaves here, to its address for
;; `STORE` and `RECALL`.
;; See: <AppleSoft:LineNumber>, <AppleSoftCassette>, <AppleSoftCassette::ArrayBlock>
;; Also: LINNUM (UNKN)
LineNumber = $50

;; Applesoft's end of the variables and arrays, the lowest address strings may grow down to.
;;
;; <AppleSoftCassette> refuses a shape table that would reach below it, returning carry set so that Applesoft reports
;; that memory is full.
;; See: <AppleSoft:ArraysEnd>, <AppleSoftCassette>, <MemoryTop>
;; Also: STREND (UNKN)
ArraysEnd = $6D

;; Applesoft's bottom of string space, where the next string is stored, just below the strings in use.
;;
;; <AppleSoftCassette::ShapeTable> moves it down with HIMEM, <MemoryTop>, to make room for the shape table it loads.
;; See: <AppleSoft:StringsBottom>, <MemoryTop>, <AppleSoftCassette::ShapeTable>
;; Also: FRETOP (UNKN)
StringsBottom = $6F

;; Applesoft's HIMEM, the address just above the memory it uses.
;;
;; <AppleSoftCassette> checks that a shape table fits below it, and <AppleSoftCassette::ShapeTable> lowers it by the
;; table's length and loads the table there.
;; See: <AppleSoft:MemoryTop>, <StringsBottom>, <ShapeTable>, <AppleSoftCassette::ShapeTable>
;; Also: MEMSIZ (UNKN)
MemoryTop = $73

.scope SelfTest continued

;; A byte of page zero that <Passed> shifts right, repeating <SwitchTest> until it is 0; it holds what the zero-page
;; test left there.
SwitchPasses = $80

.endscope


;; Applesoft's block pointer, which the `STORE` and `RECALL` helper takes as the start of the array's data.
;;
;; <AppleSoftCassette::ArrayBlock> copies it, as Applesoft's routine at $E0EF leaves it, to `A1L`/`A1H`, the start of
;; the block the Monitor then writes or reads.
;; See: <AppleSoft:DestinationEnd>, <AppleSoftCassette::ArrayBlock>, <SourceStart>
;; Also: HIGHDS (UNKN)
DestinationEnd = $94

;; Applesoft's pointer to the array that `STORE` or `RECALL` names, from its search for the array.
;;
;; <AppleSoftCassette::ArrayBlock> adds the array's length in <LineNumber> to it for `A2L`/`A2H`, the end of the block
;; on tape, and reads the header's fifth byte through it.
;; See: <AppleSoft:SourceStart>, <AppleSoftCassette::ArrayBlock>, <DestinationEnd>
;; Also: LOWTR (UNKN)
SourceStart = $9B

;; Applesoft's pointer to the shape table that `DRAW` and `XDRAW` use.
;;
;; <AppleSoftCassette::ShapeTable> sets it to the address where it loads the shape table, just below the new HIMEM.
;; See: <AppleSoft:ShapeTable>, <AppleSoftCassette::ShapeTable>, <MemoryTop>
;; Also: SHPTBL (UNKN), SHAPEPTR (UNKN)
ShapeTable = $E8

.scope SelfTest continued

;; A count of <Passed>'s key checks, which starts the patterns when both Apple keys run the test again.
RerunSeed = $FF

.endscope


;; While a program runs with the auxiliary zero page and stack, the auxiliary stack page's first byte holds main's
;; stack pointer: the IIe's convention, which <HandleInterrupt> follows.
;; See: <AuxStackPointer>
MainStackPointer = $0100

;; The 6502's stack page.
Stack = $0100

;; Where <HandleInterrupt> keeps the auxiliary stack pointer, in the auxiliary stack page, while it runs on main's.
;; See: <MainStackPointer>
AuxStackPointer = $0101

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

.endscope

.scope SelfTest continued

;; The text line where the self-test shows its messages: line 11 of page one, the middle of the screen.
MessageLine = $05A8

.endscope

.scope EightyColumns continued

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
.scope Scroll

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


;; The other auxiliary byte <TestAuxRam> writes, 1K below <AuxRamTestByte>.
AuxRamTestOtherByte = $0800

.scope SelfTest continued

;; The byte of auxiliary memory that reads the same as <AuxTestByte> on a card of only 1K, which repeats it there.
AuxMirrorByte = $0800

.endscope


;; The auxiliary byte <TestAuxRam> writes and reads back.
AuxRamTestByte = $0C00

.scope SelfTest continued

;; The byte of auxiliary memory that <TestAuxRam> writes and <RamTest> doubles, to see whether auxiliary memory
;; answers.
AuxTestByte = $0C00

;; The address the switch tables count from: one below the soft switches at $C000, so that 0 can end a group.
SwitchBase = $BFFF

.endscope


;; Performs the firmware function in Y for the Monitor: goes on to the Enhanced IIe's dispatcher,
;; <Functions::Dispatch>.
;;
;; At $C100, where <Monitor:CallFirmware> jumps with the internal ROM switched in. The stack holds a status whose
;; negative flag is <InternalCxRomState> from before the call, which <Functions::Return> pulls.
;; In: Y = the function number; the other registers as the function takes them
;; Also: B_FUNC (IIEROM82, IIETRM85)
DispatchFunction = $C100

.scope Functions continued

;; Function $0A, 40 columns and while the 80-column firmware is inactive: clears from the cursor to the end of the
;; window.
;;
;; Clears from <CursorColumn> to the end of the line, then every line below it to the window's bottom, and sets the
;; cursor line's base address.
;; Out: TextBase/TextBaseHigh = the cursor line's base address
;; Entry:
;;   FromLine = clears from column Y of line A down; <Home40> branches here
;; Also: F_CLREOP (IIEROM82, IIETRM85), CLREOP40 (UNKN)
ClearToEndOfWindow40 = $C103

.endscope

.scope Functions continued
.scope ClearToEndOfWindow40

;; Clears from column Y of line A to the end of the window.
;; Also: CLEOP1 (IIEROM82, IIETRM85)
FromLine = $C107

.endscope
.endscope

.scope Functions continued

;; Function 5, 40 columns: moves the cursor to the window's top left and clears the window.
;; Out: CV = <WindowTop>, CursorColumn = 0
;; Also: F_HOME (IIEROM82, IIETRM85), HOME40 (UNKN)
Home40 = $C119

;; Function 6, 40 columns: scrolls the window up a line.
;;
;; Copies each line of the window to the line above it, from the second line down, then clears the bottom line.
;; Also: F_SCROLL (IIEROM82, IIETRM85), SCROLL40 (UNKN)
Scroll40 = $C123

.endscope

.scope Functions continued
.scope Scroll40

;; Makes the line just copied the destination, and the next line the source.
;; Also: SCRL1 (IIEROM82, IIETRM85)
NextLine = $C129

;; Copies the line, right to left.
;; Also: SCRL2 (IIEROM82, IIETRM85)
CopyByte = $C13F

;; Clears the bottom line.
;; Also: SCRL3 (IIEROM82, IIETRM85)
ClearBottom = $C148

.endscope
.endscope

.scope Functions continued

;; Sets the cursor line's base address: <ClearToEndOfWindow40> branches here and <Scroll40> falls in.
;; Also: GVTZ (IIETRM85)
CursorLineBase = $C14D

;; Sets the base address of line A, with the window's left edge, and returns: <SetWindow40> branches here.
;; Also: GVTZ2 (IIETRM85)
RowLineBase = $C14F

;; Function $0C, 40 columns: makes the window full width and 24 lines deep, and moves the cursor to the last line.
;;
;; The Monitor's <Monitor:SetWindow> has set the window's top and left. <SetWindowWidth> runs it for the 80-column
;; firmware too.
;; Out: WindowWidth, WindowBottom, CV = the last line, TextBase/TextBaseHigh = its base address
;; Also: F_SETWND (IIEROM82, IIETRM85), SETWNDREST (UNKN)
SetWindow40 = $C152

;; Function 8, 40 columns: clears from the column the Monitor left in <PassedColumn> to the end of the line.
;; Also: F_CLEOLZ (IIEROM82), CLREOLZ40 (UNKN), F_CLREOLZ (IIETRM85)
ClearLineFrom40 = $C160

;; Function 6, 80 columns: scrolls the window up a line.
;; Also: B_SCROLL (IIEROM82, IIETRM85), CXSCROLL80 (UNKN)
Scroll80 = $C165

;; Function 7, 80 columns: clears from the firmware's cursor to the end of the line.
;; Also: B_CLREOL (IIEROM82, IIETRM85), CXCLREOL80 (UNKN)
ClearToEndOfLine80 = $C168

;; Function 8, 80 columns: clears from the column the Monitor left in <PassedColumn> to the end of the line.
;; Also: B_CLEOLZ (IIEROM82), CXCLREOLZ80 (UNKN), B_CLREOLZ (IIETRM85)
ClearLineFrom80 = $C16B

;; Function $0A, 80 columns: clears from the firmware's cursor to the end of the window.
;; Also: B_CLREOP (IIEROM82, IIETRM85), CXCLREOP80 (UNKN)
ClearToEndOfWindow80 = $C170

;; Function $0C, 80 columns: goes on in <SetWindowWidth>.
;; Also: B_SETWND (IIEROM82, IIETRM85), CXSETWND80 (UNKN)
SetWindow80 = $C173

;; Function 9, which the Monitor's reset calls, in both halves of <Handlers>: goes on in <ResetFirmware>.
;; Also: B_RESET (IIEROM82, IIETRM85), CXRESET (UNKN)
Reset = $C176

;; Function $0B, 80 columns: goes on in <ShowCursorWhen40>.
;; Also: CXRDKEY80 (UNKN), B_RDKEY (IIETRM85)
ShowCursor80 = $C179

;; Function 5, 80 columns: moves the cursor to the window's top left and clears the window.
;;
;; Then gives the Monitor the firmware's cursor column, in <CursorColumn> and <EightyColumns::LastCursorColumn>, and
;; sets the cursor line's base address.
;; Also: B_HOME (IIEROM82, IIETRM85), CXHOME80 (UNKN)
Home80 = $C17C

;; Function $0E with the 80-column firmware active: finishes a hook that the Monitor's <SetHook at Monitor:SetHook>
;; stored at X.
;;
;; A slot's hook, low byte 0, is left as it is. A hook with <Monitor:KeyboardIn>'s low byte, while output goes to slot 3's
;; page, goes back to slot 3's input entry instead (<Slot3Input>). Any other hook first turns the 80-column firmware off
;; (<QuitFirmware>), then gets the Monitor's page as in <SetHook40>.
;; In: X = the hook's address in page zero
;; Also: CXPORT80 (UNKN), B_QUIT (IIETRM85)
SetHook80 = $C18A

;; Function $0E while the 80-column firmware is inactive: finishes a hook that the Monitor's
;; <SetHook at Monitor:SetHook> stored at X, giving a hook that is not a slot's the Monitor's page.
;; In: X = the hook's address in page zero
;; Out: A = the hook's high byte
;; Entry:
;;   MonitorPage = gives the hook the Monitor's page; <Slot3Input> branches here
;;   Done = loads the hook's high byte; <SetHook80> branches here
;; Also: CXPORT40 (UNKN), F_QUIT (IIETRM85)
SetHook40 = $C195

.endscope

.scope Functions continued
.scope SetHook40

;; Gives the hook the page of the Monitor's <Monitor:KeyboardIn> and <Monitor:ScreenOut>.
;; Also: F8HOOK (IIETRM85)
MonitorPage = $C199

;; Loads the hook's high byte.
;; Also: NOT0 (IIETRM85)
Done = $C19D

.endscope
.endscope

.scope Functions continued

;; Puts the input hook back on slot 3's <BasicInput> while the output hook is in slot 3's page, <BasicOutput>'s;
;; otherwise gives the hook the Monitor's page, as <SetHook40> does.
;; Also: CXPORTC3 (UNKN), IS0 (IIETRM85)
Slot3Input = $C1A0

;; Function $0B, 40 columns: shows the cursor before <Monitor:ReadKey> reads a key, by making the character under
;; it flash.
;; Out: A = the character under the cursor, as it was
;; Also: RDKEY40 (UNKN), F_RDKEY (IIETRM85)
ShowCursor40 = $C1A9

;; Function 2: sets the base address of the line the Monitor left in <PassedLine>, without the window's left edge.
;;
;; The Monitor does not call it.
;; In: A = the caller's Y
;; Out: TextBase/TextBaseHigh = the line's base address
;; Also: CXBASCALC (UNKN), F_BASCALC (IIETRM85)
BaseOfRow = $C1B6

;; Function 1, which the Monitor calls after reading a key in escape mode: makes a letter uppercase, and the arrow keys
;; I, J, K and M.
;;
;; Left, right, down and up (<ArrowKeys>) become J, K, M and I (<ArrowLetters>).
;; In: A = the key
;; Out: A = the key, translated
;; Also: B_ESCFIX (IIEROM82, IIETRM85), CXESCKEY (UNKN)
EscapeKey = $C1BE

.endscope

.scope Functions continued
.scope EscapeKey

;; Compares the key with an arrow key, and takes its letter when they match.
;; Also: B_ESCFIX2 (IIEROM82, IIETRM85)
Compare = $C1C3

;; The next arrow key, down to the first.
;; Also: B_ESCFIX3 (IIEROM82, IIETRM85)
Next = $C1CB

.endscope
.endscope

.scope Functions continued

;; Function 0, which the Monitor's <Monitor:ScreenOutByWidth> calls in 80 columns: prints a character through the
;; 80-column firmware.
;; In: A = the character
;; Also: CXCOUT80 (UNKN), F_BOUT (IIETRM85)
Output80 = $C1D0

;; Function $10, which finishes the Monitor's <Decode at Monitor:Disassembler::Decode>: the operand's length, then the
;; mnemonic's index from <MnemonicIndex>.
;; In: X = the operand format, PassedOpcode = the opcode
;; Out: A = the mnemonic's index, OperandLength = the operand's length
;; Also: CXINSDS2 (UNKN), MNNDX (IIETRM85)
Decode = $C1D6

;; Function $0D, the Monitor's "!" command: runs the mini-assembler, then gives the Monitor X as its command position.
;; Out: CommandPosition = X
;; Also: CXMINIASM (UNKN), GOMINI (IIETRM85)
RunMiniAssembler = $C1E2

;; Function $0F, for the Monitor's line input when the right arrow copies a character in 80 columns: gets the
;; character under the firmware's cursor.
;; In: TextBase/TextBaseHigh = the cursor line
;; Out: A = the character, with its high bit set
;; Also: CXSCRNCHAR (UNKN), FIXPICK (IIETRM85)
CharacterUnderCursor = $C1E9

;; Function 7, 40 columns: clears from the cursor to the end of the line.
;; Also: F_CLREOL (IIEROM82, IIETRM85), CLREOL40 (UNKN), X_CLREOL (IIETRM85)
ClearToEndOfLine40 = $C1F2

;; Clears a line of the 40-column screen from a column to the window's right edge.
;;
;; The blank is a space, or an inverse space with the alternate characters on and <InverseMask> making inverse text.
;; In: Y = the column, TextBase/TextBaseHigh = the line
;; Also: X_CLEOLZ (IIEROM82), CLRLINE40 (UNKN), X_CLREOLZ (IIETRM85)
ClearColumns40 = $C1F4

.endscope

.scope Functions continued
.scope ClearColumns40

;; Stores the blank in each column, in the 40-column clearing's loop.
;; Also: X_CLREOL2 (IIETRM85)
Store = $C201

.endscope
.endscope

.scope Functions continued

;; Function 4, which the Monitor's <Monitor:SetLineBase> calls: sets the base address of the line the Monitor left in
;; <PassedLine>, with the window's left edge.
;; In: A = the caller's Y
;; Out: TextBase/TextBaseHigh = the line's base address
;; Also: CXVTABZ (UNKN), F_VTABZ (IIETRM85)
BaseOfLine = $C204

;; The exit every function leaves through: pulls the status <Monitor:CallFirmware> pushed, and returns through
;; <Monitor:SelectSlotRom>, which switches slot ROM in, unless internal ROM was in before the call.
;; Also: F_RETURN (IIEROM82, IIETRM85), CXEXIT (UNKN)
Return = $C20A

;; The exit when internal ROM was in before the call: returns through <Monitor:SelectSlotRom>'s return,
;; <Monitor:SelectSlotRom::Done>, leaving the ROM as it is.
;; Also: F_RET1 (IIEROM82, IIETRM85), CXEXITINT (UNKN)
ReturnInternal = $C210

;; Performs the firmware function in Y: the Enhanced IIe's dispatcher, which <DispatchFunction> jumps to.
;;
;; Functions 0-4 have one handler each: <Output80>, <EscapeKey>, <BaseOfRow>, <GetKey> and <BaseOfLine>. For the
;; functions from 5 up it pushes <Return>'s address minus one, so the handler's RTS goes there, and runs the handler
;; from <Handlers>: from its first half when <EightyColumns::Mode> has any of <HANDLERS40_MODE_BITS> set, and otherwise
;; from its second, the 80-column firmware's, after <SyncCursor> and <LineBase> have taken the Monitor's cursor.
;; In: Y = the function number; the other registers as the function takes them
;; Also: CXDISPATCH (UNKN), DISPATCH (IIETRM85)
Dispatch = $C213

.endscope

.scope Functions continued
.scope Dispatch

;; Runs the handler: the table holds its address minus one, so the RTS lands on it.
;; Also: GETFUNC (IIETRM85)
ByTable = $C23C

.endscope
.endscope

.scope Functions continued

;; The handlers of the functions from 5 up, for <Dispatch>: their addresses minus one, low bytes, in page
;; <HANDLER_PAGE>.
;;
;; The first half is used with the 80-column firmware inactive, or working for Pascal: the 40-column handlers and the
;; ones both halves share. The second half is the active 80-column firmware's.
;; Also: CXFUNCTBL (UNKN), F_TABLE (IIEROM82, IIETRM85)
Handlers = $C244

;; Function 3, the Enhanced IIe's <Monitor:KeyboardIn>: waits for a key, through the 80-column firmware in 80 columns and
;; <GetKey40> otherwise.
;; In: A = the character under the cursor
;; Out: A = the key
;; Entry:
;;   ToReturn = returns; <GetKey40> branches here
;; Also: B_KEYIN (IIEROM82, IIETRM85), CXKEYIN (UNKN)
GetKey = $C25C

.endscope

.scope Functions continued
.scope GetKey

;; Returns; <GetKey40> branches here.
;; Also: GOF_RET (IIETRM85)
ToReturn = $C264

.endscope
.endscope

.scope Functions continued

;; Waits for a key in 40 columns with a blinking cursor, then clears the keyboard strobe.
;;
;; The cursor is a block, <CURSOR_BLOCK>, that alternates with the character under it each time <BLINK_BIT> of
;; <RandomSeedHigh> changes while <RandomSeed>/<RandomSeedHigh> count up; the character is put back once the key
;; comes.
;; In: A = the character under the cursor
;; Out: A = the key, with its high bit set
;; Keeps: X
;; Also: KEYIN40 (UNKN), B_KEYIN1 (IIETRM85)
GetKey40 = $C267

.endscope

.scope Functions continued
.scope GetKey40

;; Picks what to show next: the block after the character, the character after the block.
;; Also: NEW_CUR (IIETRM85)
NextBlink = $C26D

;; The character, from under the shown one on the stack.
;; Also: NEW_CUR1 (IIETRM85)
Character = $C276

;; Shows it, keeping it on the stack.
;; Also: NEW_CUR2 (IIETRM85)
Show = $C278

;; Counts the random seed, blinking each time its blink bit changes.
;; Also: WAITKEY1 (IIETRM85)
Wait = $C27D

;; Reads the keyboard; with a key, puts the character back, restores X, and reads the key and clears the strobe.
;; Also: WAITKEY4 (IIETRM85)
CheckKey = $C28B

.endscope
.endscope

.scope Functions continued

;; Makes the window full width and 24 lines deep, 80 columns when the display is, and moves the cursor to the last
;; line, for function $0C in 80 columns.
;; Out: WindowWidth, WindowBottom, CV = the last line, TextBase/TextBaseHigh = its base address,
;;      EightyColumns::CursorLine = <CV>
;; Also: B_SETWNDX (IIEROM82, IIETRM85), SETWND80 (UNKN)
SetWindowWidth = $C2A0

.endscope

.scope Functions continued
.scope SetWindowWidth

;; Gives the firmware the cursor line.
;; Also: SKPSHFT (IIETRM85)
CopyLine = $C2AA

.endscope
.endscope

.scope Functions continued

;; Function 9: resets the 80-column firmware, for the Monitor's reset.
;;
;; Marks the firmware inactive and switches annunciators 2 and 3 on. With Solid-Apple (<Button1>) held, runs the
;; self-test. With Open-Apple (<Button0>) held, it spoils memory first: two bytes of every page from $BF down to $02
;; get a space, the offset going down one a page from $B0, so that page 3's are <SoftEntryVector>'s high byte and
;; <SoftEntryCheck>, and the Monitor's reset starts afresh instead of returning to a program. Then it switches slot 3's
;; ROM in, and the internal one instead when <TestSlot3Card> says to.
;; Entry:
;;   Done = returns; <ShowCursorWhen40> branches here
;; Also: B_RESETX (IIEROM82, IIETRM85), RESETFW (UNKN)
ResetFirmware = $C2B0

.endscope

.scope Functions continued
.scope ResetFirmware

;; Solid-Apple is not held: spoils memory when Open-Apple is.
;; Also: NODIAGS (IIETRM85)
CheckOpenApple = $C2C3

;; Stores a space in two bytes of the page, the second one lower.
;; Also: BLAST (IIEROM82, IIETRM85)
SpoilPage = $C2D1

;; Switches slot 3's ROM in, then the internal one instead when <TestSlot3Card> says to.
;; Also: RESETRET (IIEROM82, IIETRM85)
ChooseSlot3Rom = $C2E2

;; Returns; <ShowCursorWhen40> branches here.
;; Also: GORETN1 (IIETRM85)
Done = $C2ED

.endscope
.endscope

.scope Functions continued

;; The arrow keys <EscapeKey> translates: left, right, down and up.
;; Also: ESCIN (IIEROM82, IIETRM85), ARROWKEYS (UNKN)
ArrowKeys = $C2EE

;; Shows the cursor for function $0B with the 80-column firmware active: in 40 columns, by inverting the character
;; under the firmware's cursor (<Screen::InvertCursor>); in 80 columns it leaves the screen as it is.
;; Out: A = the character under the cursor
;; Also: RDKEY80 (UNKN), B_RDKEYX (IIETRM85)
ShowCursorWhen40 = $C2F2

.endscope


;; `PR#3`'s entry: sets V, which makes the common entry initialize the 80-column firmware before printing A.
;;
;; At $C300. V comes from bit on an rts of the firmware's, at $CE43, whose $60 has bit 6 set.
;; In: A = the character to print
;; Also: BASICINT (IIEROM82, IIETRM85), CN00 (IIEROM82, IIETRM85)
BasicInitialize = $C300

;; The input hook's entry, which the Monitor's input hook reaches after `IN#3` or `PR#3`: carry set, V clear.
;;
;; At $C305. Its sec ($38), and the clc ($18) of <BasicOutput> at $C307, are two of the bytes a Pascal 1.1 card is
;; recognized by; the Monitor's <Monitor:CompareSlot3Rom> compares them to tell whether a card in slot 3 has its own
;; 80-column firmware.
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
;; It saves A in <EightyColumns::CurrentCharacter> and pushes Y, X and P. When <ExpansionRomSlot>'s bit 7 is clear,
;; which the Monitor's <Monitor:Escape::ReadKeyAllowEscape> does before it reads a key, it sets <MODE_ESCAPES>. Input
;; while <EightyColumns::Mode>'s bit 7 is set, as it is once the firmware has quit (the mode is then $FF) and while
;; Pascal uses it, goes to the Monitor's <Monitor:KeyboardIn> instead, which becomes the input hook.
;; In: A = the character, carry and overflow = as the entry set them
;; Also: BASICENT (IIEROM82, IIETRM85), C3ENTRY (UNKN)
Enter = $C317

.endscope

.scope CharacterIo continued
.scope Enter

;; Claims the $C800 ROM, then goes by V and the carry. A is the mode.
;; Also: BASICENT2 (IIEROM82), NOGETLN (IIETRM85)
ClaimRom = $C32C

;; Input or output, in the $C800 ROM.
;; Also: C3CHARIO (UNKN), JC8 (IIETRM85)
ToInputOrOutput = $C344

;; Initializes the firmware, after `PR#3`.
;; Also: JBASINIT (IIEROM82, IIETRM85), C3GOINIT (UNKN)
ToInitialize = $C347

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
;; At $C34A.
;; Out: X = 0, or 9 when there is no auxiliary memory for 80 columns
;; Also: JPINIT (IIEROM82, IIETRM85), PASINIT (UNKN)
InitEntry = $C34A

;; Pascal's read entry: claims the $C800 ROM, then runs <Read>.
;;
;; At $C350.
;; Out: A = the key, with bit 7 clear, X = 0, or $C3 for Pascal 1.0
;; Also: JPREAD (IIEROM82, IIETRM85), PASREAD (UNKN)
ReadEntry = $C350

;; Pascal's write entry: claims the $C800 ROM, then runs <Write>.
;;
;; At $C356.
;; In: A = the character
;; Also: JPWRITE (IIEROM82, IIETRM85), PASWRITE (UNKN)
WriteEntry = $C356

;; Pascal's status entry: request 0 asks whether output is ready, which it always is, and request 1 whether a key is
;; waiting.
;;
;; At $C35C. It needs no $C800 ROM, so it claims none.
;; In: A = the request
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for another request, carry = set when ready, clear when not or for another
;;     request
;; Keeps: A, Y
;; Also: JPSTAT (IIEROM82, IIETRM85), PASSTATUS (UNKN)
StatusEntry = $C35C

.endscope

.scope Pascal continued
.scope StatusEntry

;; Also: PIORDY (IIETRM85)
Ready = $C367

;; Also: PSTERR (IIETRM85)
BadRequest = $C369

;; Also: PNOTRDY (IIETRM85)
NotReady = $C36B

.endscope
.endscope


;; Records in <ExpansionRomSlot> that the internal $C800 ROM is in, then reads <ExpansionRomOff> to release every slot's
;; $C800 ROM, so that the next fetch from page $C3 selects the internal one.
;; Uses: X
;; Keeps: A, Y
;; Also: SETC8 (IIEROM82, IIETRM85), SETMSLOT3 (UNKN)
ClaimExpansionRom = $C36D

;; Copies the bytes from A1 to A2 to A4, from main memory to auxiliary memory or back, for <AuxMove>.
;;
;; RAMRD and RAMWRT switch $0200-$BFFF, so the ranges lie there. Both switches are put back as they were. Apple's
;; listing calls it MOVE, as the Monitor's <Monitor:MoveMemory> is called in the Monitor's own listing.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: MOVE (IIEROM82, IIETRM85), C3_MOVE (UNKN), DOAUXMOVE (UNKN)
CopyMainAux = $C376

.scope CopyMainAux

;; Carry clear: reads auxiliary, writes main.
;; Also: MOVEC2M (IIEROM82, IIETRM85)
AuxToMain = $C38B

;; Also: MOVESTRT (IIEROM82, IIETRM85)
Start = $C391

;; Copies a byte and steps A4.
;; Also: MOVELOOP (IIEROM82, IIETRM85)
Loop = $C393

;; Compares A1 with A2, then steps A1. Apple's listing calls it NXTA1, a name left out of Also: because the
;; Monitor's <Monitor:NextInRange> has it.
;; Also: C3_NXTA1 (UNKN)
NextSource = $C39D

;; Also: C01 (IIEROM82, IIETRM85)
CheckEnd = $C3AB

;; Puts RAMRD back.
;; Also: C03 (IIEROM82, IIETRM85)
RestoreRead = $C3B6

;; Also: MOVERET (IIEROM82, IIETRM85)
Done = $C3BF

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
JumpMainAux = $C3C3

.scope JumpMainAux

;; Carry clear: main memory.
;; Also: XFERC2M (IIEROM82, IIETRM85)
Main = $C3D6

;; Stores the address in this bank, then picks the zero page and stack by V.
;; Also: XFERZP (IIETRM85)
ZeroPage = $C3DC

;; Also: XFERAZP (IIEROM82, IIETRM85)
AuxZeroPage = $C3EC

;; Also: JMPDEST (IIETRM85)
Jump = $C3EF

.endscope


;; Where the user's interrupt handler returns, through the frame <HandleInterrupt> built: selects the language card's
;; ROM for reading, and goes on in the Monitor's <SelectInterruptRom>, which goes on at <RestoreInterruptedState>.
;;
;; At $C3F4. The user's handler runs with slot ROM in, so a card in slot 3 whose ROM is in must have this code here,
;; and <HandleInterrupt>'s first two instructions after it (Apple's listing says so). The store leaves the RAM's write
;; enabling as it was.
;; Also: IRQRETURN (UNKN), IRQDONE (IIETRM85)
InterruptReturn = $C3F4

;; The IRQ and BRK handler: switches to the internal ROM, main memory and the language card's ROM, keeping what it
;; changed in a state byte, then hands a BRK to the Monitor and an IRQ to the user's handler.
;;
;; At $C3FA, where the 6502's IRQ vector at $FFFE points (<Monitor:IrqVector>); the Monitor's <Monitor:Interrupt> at
;; $FA40 jumps here too, from $FA44, for code that calls it by address. A card in slot 3 whose ROM is in must have
;; the first two instructions here, as at <InterruptReturn>; the code goes on at $C400 in the internal ROM.
;;
;; It pushes A three times, so the stack keeps it in place of $45, where <RestoreInterruptedState> later puts its return
;; address in the other two, and saves X and Y. The state byte has <STATE_INTERNAL_CX_ROM>, <STATE_PAGE2> (and selects
;; page 1), <STATE_AUX_READ> and <STATE_AUX_WRITE> (and selects main memory), <STATE_LANGUAGE_CARD_BANK1> or
;; <STATE_LANGUAGE_CARD_BANK2> (and selects the ROM), and <STATE_AUX_ZERO_PAGE>: then it keeps the auxiliary stack
;; pointer in <AuxStackPointer>, takes main's from <MainStackPointer> and selects the main zero page and stack.
;;
;; A BRK leaves the state byte in <Address5>, pulls the registers back and goes on at the Monitor's
;; <BreakFromFirmware>. With the auxiliary zero page on, the registers and the BRK's frame are on the auxiliary
;; stack, but this path pulls them from main's. An IRQ pushes the state byte and <ExpansionRomSlot>, and a frame that
;; returns to <InterruptReturn>, and goes to the user's handler through the Monitor's <CallUserIrq>.
;; In: A = the interrupted program's A, the stack as the interrupt left it
;; Also: IRQ (IIETRM85), IRQHANDLER (UNKN)
HandleInterrupt = $C3FA

.scope HandleInterrupt

;; The code goes on here in the internal ROM. The carry keeps whether it was in already.
;; Also: NEWIRQ (IIETRM85)
InternalRom = $C400

;; Pushes A three times and saves X and Y, then takes the break bit from the pushed status into Y.
;; Also: IRQINTCX (IIETRM85)
SaveXY = $C405

;; Shifts in the carry, the internal ROM's bit; then RAMRD: main memory read.
;; Also: IRQ2 (IIETRM85)
AuxRead = $C426

;; RAMWRT: main memory written.
;; Also: IRQ3 (IIETRM85)
AuxWrite = $C431

;; The language card's RAM read, and which bank.
;; Also: IRQ4 (IIETRM85), IRQ5 (IIETRM85)
LanguageCard = $C43B

;; Selects the ROM for reading. A store leaves the RAM's write enabling as it was (Apple's listing).
;; Also: IRQ6 (IIETRM85)
SelectRom = $C449

;; ALTZP: the main zero page and stack, keeping the auxiliary stack pointer.
;; Also: IRQ7 (IIETRM85)
AuxZeroPage = $C44C

;; A BRK: the state in <Address5>, the registers back, and the Monitor's break handling.
;; Also: IRQ8 (IIETRM85)
BreakOrIrq = $C45E

;; An IRQ: the state and the slot whose $C800 ROM was in, then a frame for the user's rti, which returns to
;; <InterruptReturn>.
;; Also: IRQCALL (UNKN), IRQ9 (IIETRM85)
CallUser = $C46D

.endscope


;; Puts back the memory state <HandleInterrupt> saved, after the user's interrupt handler, and returns from the
;; interrupt.
;;
;; At $C47C, where the Monitor's <SelectInterruptRom> goes on once it has selected the interrupted slot's $C800 ROM
;; again. It reads <LanguageCardRomWriteBank2> to select the ROM (Apple's listing: it must be a read, so that the
;; RAM's write enabling stays as it was), then pulls the state byte. For <STATE_AUX_ZERO_PAGE> it selects the
;; auxiliary zero page and stack and takes the stack pointer from <AuxStackPointer>; for each other set bit from 6 to
;; 1 it touches the switch <InterruptSwitches> names with an inc, which reads it twice, as the language card's write
;; enabling needs, and then writes it, so that it works for the switches set by a write too. Last, it builds a sta to
;; <InternalCxRomOff> or <InternalCxRomOn>, then an rti, just below the stack, makes the reserved bytes a return
;; address into it, pulls X and A and returns there.
;; Also: IRQRESTORE (UNKN), IRQFIX (IIETRM85)
RestoreInterruptedState = $C47C

.scope RestoreInterruptedState

;; The switches, from bit 6 down.
;; Also: IRQDN1 (IIETRM85)
Switches = $C489

;; Touches the switch for a set bit, which is in the negative flag.
;; Also: IRQDN2 (IIETRM85)
NextBit = $C48B

;; The next bit, until all six are done or none is left.
;; Also: IRQDN3 (IIETRM85)
CountBit = $C493

;; Takes the internal ROM's bit into the carry, pulls Y and builds the code below the stack: sta $C006 or, with the
;; carry, $C007, then rti.
;; Also: IRQDN4 (IIETRM85)
BuildReturn = $C499

.endscope


;; The soft switches, as offsets from $C000, that <RestoreInterruptedState> touches for state bits 1 to 6, in that
;; order: bit 1 <LanguageCardBank2ReadWrite>, bits 2 and 3 <LanguageCardBank1ReadWrite>, bit 4 <AuxWriteOn>, bit 5
;; <AuxReadOn> and bit 6 <Page2On>. The last byte is not used.
;; Also: IRQSWITCHES (UNKN), IRQTBLE (IIETRM85)
InterruptSwitches = $C4C1

.scope LineAssembler continued

;; Parses an instruction's operand: for each format position from X down to 0, shifts into <Format> whether the
;; input has that position's characters, and reads the operand's number in between.
;;
;; A position matches when the input's next characters, blanks skipped, are its <Monitor:FormatCharacter1> and
;; <Monitor:FormatCharacter2>; a position whose second character is "$" or none matches the first alone. At
;; <OPERAND_NUMBER_POSITION> it reads the number with the Monitor's <ReadHexNumber> into A2 and sets <OperandBytes>: 0
;; for none, 1, or 2 when A2's high byte is not 0. <Parse> calls it with X = 5.
;; In: X = the format position to start at, Y = the index in <InputBuffer>
;; Out: Format = the match bits, OperandBytes = the operand's length, Address2/Address2High = the number, Y = the index
;;     after the operand, X = $FF
;; Uses: A, CommandPosition, Address1High
;; Also: MINIOPND (UNKN), AMOD1 (IIETRM85)
ParseOperand = $C4C8

.endscope

.scope LineAssembler continued
.scope ParseOperand

;; No match: the input from before the first character again.
;; Also: AMOD2 (IIETRM85)
NoMatch = $C4E5

;; Also: AMOD4 (IIETRM85)
Back = $C4E6

;; Shifts the match into <Format>; at <OPERAND_NUMBER_POSITION>, reads the number.
;; Also: AMOD3 (IIETRM85)
ShiftBit = $C4E7

;; Also: AMOD5 (IIETRM85)
StoreCount = $C4F5

;; Also: AMOD6 (IIETRM85)
NextMode = $C4FA

.endscope
.endscope


;; AppleSoft's cassette helper for `SHLOAD`, `STORE` and `RECALL`, which AppleSoft's $F775 (`SHLOAD`, carry set) and
;; $F777 (`STORE` and `RECALL`, carry clear) call with the internal ROM switched in.
;;
;; At $C500. For `SHLOAD` it reads the shape table's two-byte length into <LineNumber> and, when the table fits between
;; <ArraysEnd> and HIMEM (<MemoryTop>), loads it just below HIMEM (<AppleSoftCassette::ShapeTable>); otherwise it
;; returns carry set, meaning memory is full, but leaves the start's low byte on the stack, so the return goes astray: a
;; bug in the ROM. The fit is checked on the high bytes only: the table must start in a page above <ArraysEnd>'s. For
;; `STORE` and `RECALL` it sets A1 and A2 to the array's data (<AppleSoftCassette::ArrayBlock>), which AppleSoft then
;; writes or reads with the Monitor.
;; In: carry = set for `SHLOAD`, clear for `STORE` and `RECALL`, SourceStart = the array, LineNumber = its size less one
;;     (`STORE` and `RECALL`)
;; Out: carry = set when the shape table does not fit (that return goes astray, as above)
;; Also: BASTAPE (UNKN)
AppleSoftCassette = $C500

.scope AppleSoftCassette

;; Lowers HIMEM and <StringsBottom> to the table's start, points <::ShapeTable> and A1 there, and reads the table
;; from tape.
;;
;; The read's checksum is not looked at: it returns carry clear in any case.
;; In: A = the start's high byte, the stack = its low byte
;; Also: TAPESHLOAD (UNKN)
ShapeTable = $C52F

;; `STORE` and `RECALL`: A2 = <SourceStart> + <LineNumber>, the array's last byte, and A1 = the start of its data,
;; which AppleSoft's <FMAPT1> leaves in <DestinationEnd>.
;; In: carry = clear
;; Also: TAPEARRAY (UNKN)
ArrayBlock = $C54A

.endscope


;; Writes a cassette header tone, then the sync bit.
;;
;; At $C567, which the Monitor's <Monitor:Cassette::WriteHeader> calls; <ReadCassetteData> calls it to wait out the
;; header, since it toggles <CassetteOut> in timed loops. It and its entries are the same as the original IIe
;; Monitor's.
;; In: A = the tone's length in rounds of 256 half cycles: A + 1 rounds with carry set, A rounds with carry clear but
;;   one for A = 0 or 1, X = the first round's half cycles (0 for 256)
;; Entry:
;;   WriteBit = writes one bit
;; Also: XHEADER (IIETRM85), TAPEHEADR (UNKN)
WriteCassetteHeader = $C567

.scope WriteCassetteHeader

;; Writes a bit as two half cycles.
;; In: carry = the bit, Y = the first half cycle's count
;; Out: Y = <NEXT_HALF_CYCLE_DELAY>, X = two less, zero = X reached 0
;; Keeps: A, carry
WriteBit = $C574

.endscope


;; Reads a byte from the cassette, high bit first.
;; In: Y = the first bit's starting count
;; Out: A = the byte, X = 0
;; Also: RDTAPEBYTE (UNKN)
ReadCassetteByte = $C58A

;; Reads a bit by timing two transitions of the cassette input.
;;
;; <ReadCassetteBit::LastLevel> holds the input's last level.
;; In: Y = the starting count
;; Out: carry = the bit: set for a 1, whose half cycles count Y down past 0
;; Keeps: X
;; Entry:
;;   Transition = waits for one transition
;; Also: RDTAPE2BIT (UNKN)
ReadCassetteBit = $C598

.scope ReadCassetteBit continued

;; Waits for the next transition of the cassette input, counting Y down meanwhile.
;; In: Y = the count so far
;; Out: Y = the count, carry = set when it is <READ_ONE_THRESHOLD> or above
;; Keeps: X
Transition = $C59B

.endscope


;; Writes the bytes from A1 to A2 to the cassette after a header tone, then their checksum, the exclusive or of them
;; all with $FF.
;;
;; At $C5AA, which the Monitor's W command (<Monitor:WriteCassette>) calls.
;; In: A = the header's length, Address1/Address1High = the first address, Address2/Address2High = the last
;; Out: X = 0, zero = set
;; Also: WRITE2 (IIETRM85), WRITETAPE (UNKN)
WriteCassetteData = $C5AA

;; Reads the bytes from A1 to A2 from the cassette, then the checksum byte, and compares it with theirs.
;;
;; At $C5D1, which the Monitor's R command (<Monitor:ReadCassette>) calls. It waits for the tape's tone, lets the
;; header play, finds the sync bit and reads the bytes, keeping the exclusive or of them all with $FF in
;; <ReadCassetteData::Checksum>.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last
;; Out: zero = set when the checksum matches, X = 0
;; Entry:
;;   WithHeader = lets a header of A's length play, for <AppleSoftCassette::ShapeTable>
;; Also: XREAD (IIETRM85), READTAPE (UNKN)
ReadCassetteData = $C5D1

.scope ReadCassetteData continued

;; Lets the header play for A, then reads.
;; In: A = the header's length to wait out
WithHeader = $C5D6

.endscope

.scope SelfTest continued

;; Runs the Enhanced IIe's self-test, which never returns: page zero tested with five patterns, then <RamTest>,
;; which goes on to <SwitchTest> and <Passed>. It destroys memory.
;;
;; At $C600. <Functions::ResetFirmware> comes here when Solid-Apple is held at reset, and <Passed> to run the test
;; again. It turns graphics on. A starts the patterns: each fills page zero with a running sum, A plus the pattern's
;; increment from <Patterns> for each byte, and checks it; between patterns A is rotated right, and exclusive-ored with
;; <PATTERN_MIX> while the screen is drawing (<DrawingState>). A mismatch goes to <Failed::ZeroPage> with the bad bits.
;; Entry:
;;   ZeroPage = the test from page zero on, which <RamTest> runs again with the auxiliary zero page and RAM selected
;; Also: SELFTEST (UNKN), DIAGS (IIETRM85)
Run = $C600

.endscope

.scope SelfTest continued
.scope Run

;; The test from page zero on, which <RamTest> runs again with the auxiliary zero page and RAM selected.
;; Also: TSTZPG (IIETRM85)
ZeroPage = $C603

;; Fills page zero with the pattern.
;; Also: ZP1 (IIETRM85)
FillZeroPage = $C607

;; Checks page zero against the pattern.
;; Also: ZP2 (IIETRM85)
CheckZeroPage = $C610

;; Goes on to the next pattern.
;; Also: ZP3 (IIETRM85)
NextPattern = $C623

;; A byte of page zero failed.
;; Also: ZPERROR (IIETRM85)
ZeroPageFailed = $C628

.endscope
.endscope

.scope SelfTest continued

;; Tests pages $01-$FF with five passes of patterns, then goes on to the auxiliary memory or to <SwitchTest>.
;;
;; Each pass fills every page with a running sum, A plus one of <Patterns> for each byte in turn, then checks it; a
;; mismatch goes to <Failed> with the bad bits. Pages $C0-$CF, the I/O space, test bank 1 of the language card's
;; $D000-$DFFF instead, and $D000-$FFFF are tested with bank 2 selected. Between passes A changes as in <Run>.
;;
;; Then <TestAuxRam>: when auxiliary memory answers and its <AuxMirrorByte> does not change along with
;; <AuxTestByte>, so that it is more than 1K, the whole test runs again from <Run::ZeroPage> with the auxiliary zero
;; page and RAM selected; otherwise <SwitchTest> follows. On that second run <TestAuxRam> returns at once, since RAMRD
;; reads auxiliary memory already, with the flags of its `bit`, which normally go on to <SwitchTest>.
;; In: X = 0
;; Also: RAMTEST (UNKN), TSTMEM (IIETRM85)
RamTest = $C62E

.endscope

.scope SelfTest continued
.scope RamTest

;; The next pass.
;; Also: MEM1 (IIETRM85)
NextPass = $C638

;; Fills a page.
;; Also: MEM2 (IIETRM85)
FillPage = $C63A

;; A page outside the I/O space.
;; Also: MEM3 (IIETRM85)
MainFillPage = $C655

;; Points at the page.
;; Also: MEM4 (IIETRM85)
SetFillPage = $C657

;; Fills a byte.
;; Also: MEM5 (IIETRM85)
FillByte = $C65C

;; Goes on to the next byte.
;; Also: MEM6 (IIETRM85)
NextFillByte = $C667

;; Checks a page.
;; Also: MEM7 (IIETRM85)
CheckPage = $C670

;; A page outside the I/O space.
;; Also: MEM8 (IIETRM85)
MainCheckPage = $C688

;; Points at the page.
;; Also: MEM9 (IIETRM85)
SetCheckPage = $C68A

;; Checks a byte.
;; Also: MEMA (IIETRM85)
CheckByte = $C68F

;; Goes on to the next byte.
;; Also: MEMB (IIETRM85)
NextCheckByte = $C69E

;; Counts the pass.
;; Also: MEMC (IIETRM85)
CountPass = $C6AD

;; Decides between the auxiliary memory and <SwitchTest>.
;; Also: SWCHTST1 (IIETRM85)
AfterAux = $C6BE

.endscope
.endscope

.scope SelfTest continued

;; Shows a failure in the middle of the text screen and hangs: "RAM" or "RAM ZP" with the bad bits, or with no bad
;; bits "MMU" or "IOU".
;;
;; It first selects main memory and 40 columns, SLOTC3ROM off, text and page one, and clears the text page.
;; A failure of the RAM shows "RAM" (the start of <RamZeroPageText>), one of page zero "RAM ZP", after a "*" when
;; auxiliary memory was being tested, then the bits from 7 down to 0 as "0" or "1", 1 for a bad bit. A failure of a
;; switch shows "MMU" (<MmuText>) or "IOU" (<IouText>).
;; In: A = the bad bits
;; Entry:
;;   ZeroPage = a failure of page zero: A = the bad bits, carry = clear
;;   Switches = a failure of a switch: X = 0, carry = clear for an MMU switch, set for an IOU switch
;; Also: TESTFAIL (UNKN), MEMERROR (IIETRM85)
Failed = $C6CC

.endscope

.scope SelfTest continued
.scope Failed

;; A failure of page zero, with the carry clear.
;; Also: BADBITS (IIETRM85)
ZeroPage = $C6CD

;; A failure of a switch, from <SwitchTest>.
;; Also: BBITS1 (IIETRM85)
Switches = $C6D7

;; Turns a pair of switches off.
;; Also: CLRSTS (IIETRM85)
SwitchOff = $C6DB

;; Clears the text page.
;; Also: CLRS (IIETRM85)
ClearText = $C6EB

;; Marks a failure of auxiliary memory.
;; Also: BADMAIN (IIETRM85)
MarkAux = $C703

;; Shows "RAM" or "RAM ZP".
;; Also: BADPRIM (IIETRM85)
ShowRam = $C70A

;; Shows a bit.
;; Also: BBITS2 (IIETRM85)
ShowBit = $C715

;; Hangs.
;; Also: HANGX (IIETRM85)
Hang = $C722

;; Shows the chip of a failing switch.
;; Also: BADSWTCH (IIETRM85)
ShowChip = $C724

;; Shows a letter.
;; Also: BSWTCH1 (IIETRM85)
ShowLetter = $C726

;; Stores the letter.
;; Also: BSWTCH2 (IIETRM85)
StoreLetter = $C72E

;; Hangs.
;; Also: HANGY (IIETRM85)
HangChip = $C734

.endscope
.endscope

.scope SelfTest continued

;; Tests the MMU's and the IOU's soft switches, then goes on to <Passed>: for each pattern from $7F down to $00, sets
;; each switch of a group by one bit of the pattern, then checks each switch's state.
;;
;; A 0 bit sets the switch in <SwitchesOff> and a 1 the one in <SwitchesOn>; <SwitchStates> gives the status read
;; that must follow. The pattern is rotated right through the carry to set the switches, from the group's first, and
;; back left to check them, from its last. The first group is the language card's bank, the speaker (which only
;; clicks), RAMRD, RAMWRT, ALTZP, SLOTC3ROM and 80STORE; the second the language card's RAM read, `TEXT`, MIXED, PAGE2,
;; HIRES, ALTCHAR and 80COL. A mismatch goes to <Failed::Switches>, which shows "MMU" for the first group and the
;; language card's RAM read, and "IOU" for the rest.
;; Also: SWITCHTEST (UNKN), SWCHTST (IIETRM85)
SwitchTest = $C736

.endscope

.scope SelfTest continued
.scope SwitchTest

;; Starts a group.
;; Also: SWTST1 (IIETRM85)
Group = $C738

;; Sets the next switch by the next bit.
;; Also: SWTST2 (IIETRM85)
SetSwitch = $C73A

;; Sets the switch.
;; Also: SWTST3 (IIETRM85)
Hit = $C745

;; Clicks the speaker for its entry.
;; Also: CLICK (IIETRM85)
Click = $C74B

;; Checks the next switch's state.
;; Also: SWTST4 (IIETRM85)
Verify = $C74F

;; The switch must be off.
;; Also: SWTST5 (IIETRM85)
ExpectOff = $C761

;; Goes on to the next pattern.
;; Also: SWTST6 (IIETRM85)
NextPattern = $C768

;; A switch's state is wrong.
;; Also: SWERR (IIETRM85)
Mismatch = $C776

.endscope
.endscope

.scope SelfTest continued

;; Ends a self-test that passed: repeats <SwitchTest> while shifting <SwitchPasses> right leaves bits, clears the
;; text page, then waits: both Apple keys held run <Run> again, otherwise <ShowOk> shows "System OK".
;; Entry:
;;   CheckKeys = the key check, which <ShowOk> goes back to
;; Also: TESTPASS (UNKN), BIGLOOP (IIETRM85)
Passed = $C77D

.endscope

.scope SelfTest continued
.scope Passed

;; Clears the text page.
;; Also: BLP3 (IIETRM85)
ClearScreen = $C785

;; The key check, which <ShowOk> goes back to.
;; Also: BLP4 (IIETRM85)
CheckKeys = $C794

.endscope
.endscope

.scope SelfTest continued

;; Shows "System OK" (<SystemOkText>) on the text page and goes back to <Passed::CheckKeys>.
;; Also: SYSTEMOK (UNKN), DQUIT (IIETRM85)
ShowOk = $C7A4

.endscope

.scope SelfTest continued
.scope ShowOk

;; Shows a letter.
;; Also: SUC2 (IIETRM85)
NextLetter = $C7A9

.endscope
.endscope

.scope SelfTest continued

;; The memory tests' five pattern increments, used in turn byte by byte from the last.
;;
;; Its first byte, $53, has bit 6 set, so `bit Patterns` sets overflow (<Failed::ZeroPage>).
;; Also: TESTPATTERNS (UNKN), NTBL (IIETRM85), SETV (IIETRM85)
Patterns = $C7B4

;; The switch <SwitchTest> sets for a 0 bit, at each index of <SwitchStates>; <GROUP_END> ends a group.
;;
;; The second group ends at the 0 that starts <SwitchesOn>, just past this table.
;; Also: TESTSWITCH1 (UNKN), SWTBL0 (IIETRM85)
SwitchesOff = $C7B9

;; The switch <SwitchTest> sets for a 1 bit, at each index of <SwitchStates>.
;; Also: TESTSWITCH2 (UNKN), SWTBL1 (IIETRM85)
SwitchesOn = $C7C9

;; The status read whose bit 7 must follow each switch <SwitchTest> sets; <STATE_CLICK> for the speaker, which has
;; none.
;;
;; A 0 starts each group, where the checks stop. The last 0 is not read: the checks start one entry below the end.
;; Also: TESTSTATUS (UNKN), RSWTBL (IIETRM85)
SwitchStates = $C7D9

;; "RAM ZP", which <Failed> shows for page zero, and whose first four characters it shows for the rest of the RAM.
;; Also: RAMZPTEXT (UNKN), RMESS (IIETRM85)
RamZeroPageText = $C7EA

;; "MMU", which <Failed> shows for a switch of the MMU.
;; Also: MMUTEXT (UNKN), SMESS (IIETRM85)
MmuText = $C7F0

;; "IOU", which <Failed> shows for a switch of the IOU.
;; Also: IOUTEXT (UNKN)
IouText = $C7F3

;; "System OK", which <ShowOk> shows when the self-test passes.
;; Also: SYSOKTEXT (UNKN), SUCCESS (IIETRM85)
SystemOkText = $C7F6

.endscope

.scope Pascal continued

;; Pascal 1.0's init hook: goes to <Pascal::Init10>.
;;
;; At $C800. Apple's listing says the three hooks at $C800, $C84D and $C9AA are only used by Pascal 1.0.
;; Also: C8ENTRY (UNKN)
Init10Entry = $C800

.endscope

.scope CharacterIo continued

;; Starts the firmware for BASIC, for `PR#3`: the Monitor in the language card made the IIe's, the hooks, the
;; 40-column window and the mode; with auxiliary memory, 80 columns. Then the alternate characters, the window homed
;; and cleared, and the character printed.
;;
;; <CharacterIo::Enter at C3ENTRY> jumps here, with the caller's Y and X on the stack.
;; In: EightyColumns::CurrentCharacter = the character to print once started
;; Also: BASICINIT (IIEROM82, IIETRM85), C3INIT (UNKN)
Initialize = $C803

.endscope

.scope CharacterIo continued
.scope Initialize

;; Turns the alternate characters on and clears the window, then prints the character.
;; Also: CLEARIT (IIEROM82, IIETRM85)
Clear = $C81E

.endscope
.endscope


;; Points the output hook at <BasicOutput at BASICOUT> and the input hook at <BasicInput at BASICIN>.
;; Keeps: X, Y
;; Entry:
;;   Input = points only the input hook; <Functions::Slot3Input at CXPORTC3> jumps here
;; Also: SETC3HOOKS (UNKN), C3HOOKS (IIETRM85)
SetSlot3Hooks = $C82A

.scope SetSlot3Hooks

;; Points the input hook at <BasicInput at BASICIN>.
;; Also: C3IN (IIETRM85)
Input = $C832

.endscope


;; Waits for a key, counting <RandomSeed>/<RandomSeedHigh> up meanwhile, then clears the keyboard strobe.
;; Out: A = the key, with its high bit set
;; Keeps: X, Y
;; Also: GETKEY80 (UNKN), GETKEY (IIEROM82, IIETRM85), GETKEYRND (UNKN)
WaitForKey = $C83B

.scope WaitForKey

;; Reads the keyboard.
;; Also: GETK2 (IIEROM82, IIETRM85)
Poll = $C841

.endscope

.scope Pascal continued

;; Pascal 1.0's read hook: goes to <Pascal::ReadEntry at PASREAD>.
;;
;; At $C84D.
;; Also: C8PASREAD (UNKN)
Read10Entry = $C84D

.endscope


;; Brings the firmware's cursor up to date with the Monitor's: the line from <Monitor:CV>, the column from
;; <CursorColumn> unless it is the one the firmware stored last, and the column 0 when it is outside the window.
;; Out: Y = <EightyColumns::CursorColumn>
;; Keeps: X
;; Also: SYNCCH (UNKN), CSETUP (IIETRM85)
SyncCursor = $C850

.scope SyncCursor

;; The column 0 unless it is inside the window.
;; Also: CS2 (IIETRM85)
CheckColumn = $C85F

;; Also: CS3 (IIETRM85)
Done = $C86C

.endscope

.scope CharacterIo continued

;; The 80-column output, function 0 (<FIRMWARE_OUTPUT>): prints the character in A, with Y back from
;; <SavedOutputY>, then goes on as <CharacterIo::InputKey> does.
;; In: A = the character
;; Out: A = the character
;; Also: BOUT (IIEROM82, IIETRM85), CHARIO80 (UNKN)
Output = $C870

;; Reads a key for the Monitor's <Monitor:KeyboardIn> with 80VID on: saves the character, Y and X, then
;; <CharacterIo::InputOrOutput> with the carry set.
;; In: A = the character under the cursor
;; Out: A = the key
;; Also: BIN (IIETRM85)
InputKey = $C874

;; The shared path of the hooks and the functions: <CharacterIo::Input> with the carry set, else
;; <CharacterIo::Print>.
;;
;; <CharacterIo::Enter at C3ENTRY> jumps here, with the caller's Y and X on the stack.
;; Also: C8BASIC (IIEROM82, IIETRM85)
InputOrOutput = $C87C

;; Prints <EightyColumns::CurrentCharacter>: performs a control character, unless they are off, or displays any
;; other.
;;
;; A return while Control-S waits in the keyboard pauses until another key; a Control-C is left in the keyboard
;; for BASIC to find. <CharacterIo::Initialize> jumps here.
;; Also: BPRINT (IIEROM82, IIETRM85)
Print = $C87E

.endscope

.scope CharacterIo continued
.scope Print

;; Waits for the key after Control-S, and clears it unless it is Control-C.
;; Also: C8_KBDWAIT (UNKN), KBDWAIT (IIEROM82, IIETRM85)
WaitForResume = $C894

;; Performs a control character, below the space, or displays any other.
;; Also: C8_NOWAIT (UNKN), NOWAIT (IIEROM82, IIETRM85)
NoWait = $C8A0

.endscope
.endscope

.scope CharacterIo continued

;; Displays <EightyColumns::CurrentCharacter> at the cursor, in the current video, and moves the cursor right,
;; starting a new line (<Control::CarriageReturn>) at the window's right edge.
;; In: Y = <EightyColumns::CursorColumn>
;; Also: BPNCTL (IIEROM82, IIETRM85), PRINT80 (UNKN)
Display = $C8AC

;; Ends an output: clears <MODE_ESCAPES>.
;; Also: CTLON (IIETRM85)
EndOutput = $C8BD

;; The common exit of BASIC's input and output: the Monitor's <CursorColumn> and the firmware's last from the
;; firmware's column, or 0 in 80 columns; the caller's X and Y back, and A = <EightyColumns::CurrentCharacter>.
;; Out: A = the character or key, X and Y = the caller's
;; Also: BIORET (IIEROM82, IIETRM85)
Finish = $C8C5

.endscope

.scope CharacterIo continued
.scope Finish

;; Stores the column in <CursorColumn> and <EightyColumns::LastCursorColumn>, then returns.
;; Also: SETALL (IIETRM85)
StoreColumn = $C8CF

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
;; Also: BINPUT (IIEROM82, IIETRM85), INPUT80 (UNKN)
Input = $C8DC

.endscope

.scope CharacterIo continued
.scope Input

;; Reads a key, with the cursor shown while it waits.
;; Also: B_INPUT (IIEROM82, IIETRM85)
NextKey = $C8E6

;; The escape key enters escape mode; the right arrow takes the character under the cursor.
;; Also: NOTACR (IIETRM85)
NotReturn = $C906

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
EscapeMode = $C91B

.endscope

.scope CharacterIo continued
.scope EscapeMode

;; Compares the key with one entry, from the end.
;; Also: ESC2 (IIEROM82, IIETRM85)
Compare = $C92B

;; Performs the entry's code, then stays in escape mode or reads the next key.
;; Also: ESC3 (IIEROM82, IIETRM85)
Perform = $C935

;; Control-Q: quits the firmware, and returns Control-X as the key.
;; Also: ESCSPEC (IIEROM82, IIETRM85)
Special = $C944

;; Control-E: turns the control characters on.
;; Also: ESCSP1 (IIETRM85)
ControlsOn = $C957

;; Stores the mode.
;; Also: ESCSP2 (IIETRM85)
StoreMode = $C95D

;; Leaves escape mode for the next key.
;; Also: ESCNONE (IIEROM82), ESCSP3 (IIETRM85)
Done = $C960

;; Control-D: turns the control characters off; any other key just leaves escape mode.
;; Also: ESCSP4 (IIETRM85)
ControlsOff = $C963

.endscope
.endscope

.scope CharacterIo continued

;; The control code each of <CharacterIo::EscapeKeys> performs, with <CharacterIo::ESCAPE_STAY>.
;; Also: ESCCHAR (IIEROM82, IIETRM85), ESCCODES (UNKN)
EscapeCodes = $C96B

;; The escape-mode keys, with their high bits clear, which <CharacterIo::EscapeMode> looks up.
;; Also: ESCTAB (IIEROM82, IIETRM85), ESCKEYS (UNKN)
EscapeKeys = $C97C

.endscope


;; Tests auxiliary RAM, unless auxiliary memory is already read: writes <AUX_RAM_TEST_BYTE> to auxiliary
;; <AuxRamTestByte> and <AuxRamTestOtherByte>, leaving auxiliary memory read and written, and compares the first.
;;
;; <SelfTest::RamTest at RAMTEST> calls it.
;; Out: zero = set when the byte held; when auxiliary memory was already read, nothing is written and zero is what
;;   BIT left
;; Keeps: X, Y
;; Also: AUXRAMTEST (UNKN), STAUX (IIETRM85)
TestAuxRam = $C98D

.scope TestAuxRam

;; Returns.
;; Also: XSTAUX (IIETRM85)
Done = $C9A3

.endscope

.scope Functions continued

;; The letters J, K, M and I that <Functions::EscapeKey at CXESCKEY> makes of the arrow keys in
;; <Functions::ArrowKeys at ARROWKEYS>.
;; Also: ESCOUT (IIEROM82, IIETRM85), ARROWLETTERS (UNKN)
ArrowLetters = $C9A4

.endscope

.scope Pascal continued

;; Pascal 1.0's write hook: writes <EightyColumns::CurrentCharacter> through <Pascal::WriteEntry at PASWRITE>.
;;
;; At $C9AA.
;; Also: C9ENTRY (UNKN)
Write10Entry = $C9AA

;; Starts the firmware for Pascal 1.0: as <Pascal::Init>, with <MODE_PASCAL10> too.
;;
;; <Pascal::Init10Entry> jumps here.
;; Out: X = 0, or <PASCAL_NO_DEVICE> without auxiliary memory
;; Also: PINIT1_0 (IIEROM82, IIETRM85), C9PASINIT (UNKN)
Init10 = $C9B0

;; Starts the firmware for Pascal: with auxiliary memory, the mode, 80 columns, the alternate characters, Pascal's
;; video and the window cleared, then the cursor shown.
;;
;; <Pascal::InitEntry at PASINIT> jumps here.
;; Out: X = 0, or <PASCAL_NO_DEVICE> without auxiliary memory
;; Entry:
;;   SetMode = starts with the mode in A; <Pascal::Init10> branches here
;; Also: PINIT (IIEROM82, IIETRM85)
Init = $C9B4

.endscope

.scope Pascal continued
.scope Init

;; Starts with the mode in A, unless there is no auxiliary memory.
;; Also: PINIT2 (IIEROM82, IIETRM85)
SetMode = $C9B6

;; Auxiliary memory answered: the mode, 80 columns and the window cleared, then the cursor shown through
;; <Pascal::Write::SaveBase>.
;; Also: PIGOOD (IIEROM82, IIETRM85)
CardPresent = $C9C0

.endscope
.endscope

.scope Pascal continued

;; Pascal's read: waits for a key and returns it with its high bit clear.
;;
;; <Pascal::ReadEntry at PASREAD> jumps here.
;; Out: A = <EightyColumns::CurrentCharacter> = the key, with its high bit clear; X = 0, or <PASCAL10_READ_X> for
;;   Pascal 1.0
;; Also: C8_PREAD (UNKN), PREAD (IIEROM82, IIETRM85), PASGETKEY (UNKN)
Read = $C9D6

.endscope

.scope Pascal continued
.scope Read

;; Returns the key.
;; Also: PREADRET2 (IIEROM82, IIETRM85)
Done = $C9EC

.endscope
.endscope

.scope Pascal continued

;; Pascal's write: takes a GOTOXY's column or line, performs a control character, or displays any other and moves
;; the cursor right, to the next line's start at the window's right edge. Then the line's base is saved and the
;; cursor shown.
;;
;; <Pascal::WriteEntry at PASWRITE> jumps here.
;; In: A = the character
;; Out: X = 0
;; Entry:
;;   SaveBase = saves <TextBase>/<TextBaseHigh>, then shows the cursor; <Pascal::GotoXY>, <Pascal::WriteControl> and
;;     <Pascal::Init> go here
;;   ShowCursor = shows the cursor, X = 0; <Pascal::StoreGotoColumn> goes here
;; Also: PWRITE (IIEROM82, IIETRM85), PASPUTCHAR (UNKN)
Write = $C9F0

.endscope

.scope Pascal continued
.scope Write

;; Stores the character and moves the cursor right, to the next line's start at the window's right edge.
;; Also: PWRI (IIETRM85)
Store = $CA0C

;; Saves <TextBase>/<TextBaseHigh> for the next call, then shows the cursor.
;; Also: DOBASL (IIETRM85)
SaveBase = $CA1F

;; Shows the cursor and returns X = 0.
;; Also: PWRITERET (IIEROM82, IIETRM85)
ShowCursor = $CA29

;; The return, whose opcode, $60, is the mask the control character test uses.
;; Also: PRTS (IIETRM85)
RangeMask = $CA2E

.endscope
.endscope

.scope Pascal continued

;; A GOTOXY's next character, less <GOTOXY_BIAS>: its column first, then its line, which moves the cursor and ends
;; the GOTOXY.
;; In: X = the character
;; Also: PASGOTOXY (UNKN), GETX (IIETRM85)
GotoXY = $CA2F

;; Pascal's control characters: Control-^ starts a GOTOXY; any other is performed.
;; In: X = the code
;; Also: PCTL (IIETRM85)
WriteControl = $CA53

.endscope

.scope Pascal continued
.scope WriteControl

;; Control-^: sets <MODE_GOTOXY>, with the column not yet received.
;; Also: STARTXY (IIEROM82, IIETRM85)
StartGotoXY = $CA61

.endscope
.endscope

.scope Pascal continued

;; Stores A as the GOTOXY's column, then shows the cursor. <Pascal::GotoXY> branches here.
;; Also: PSETX (IIETRM85)
StoreGotoColumn = $CA6B

.endscope


;; Finishes decoding an opcode for the Monitor's disassembler: its mnemonic's index, by the mnemonic hash the other
;; Monitors compute themselves.
;;
;; <Functions::Decode at CXINSDS2> jumps here.
;; In: A = the opcode and the Monitor's group bits ($8F), ScrollBase = the opcode
;; Out: A = the mnemonic's index
;; Also: MNEMINDEX (UNKN), DOMN (IIETRM85)
MnemonicIndex = $CA71

.scope MnemonicIndex

;; One step of the mnemonic hash: shifts out the next of the opcode's bits 0-2, until one is 1.
;; Also: MNNDX1 (IIETRM85)
HashStep = $CA7A

;; Shifts A right, setting <HASH_GROUP_BIT>, once for this step and each step left, then ends the hash.
;; Also: MNNDX2 (IIETRM85)
HashShift = $CA7E

;; Counts the steps down.
;; Also: MNNDX3 (IIETRM85)
HashNext = $CA85

.endscope


;; Decides whether slot 3's own ROM is used: a card in slot 3 whose ROM has the Pascal 1.1 bytes (by
;; <CompareSlot3Rom>) keeps its ROM; otherwise the internal ROM is used when auxiliary memory answers.
;;
;; The reset function calls it.
;; Out: zero = set to use the internal slot 3 ROM
;; Also: SLOT3CHECK (UNKN), TSTROMCRD (IIETRM85)
TestSlot3Card = $CA89

;; Tests for auxiliary memory: writes <AUX_TEST_BYTE> to <TextPage1>'s first byte in auxiliary memory, through
;; 80STORE and PAGE2, and reads it back, then restores the byte, PAGE2 and 80STORE.
;; Out: A = the byte read back; zero = set when it is <AUX_TEST_BYTE>, auxiliary memory answered
;; Keeps: X
;; Also: TESTCARD (IIEROM82, IIETRM85), AUXPRESENT (UNKN)
TestAuxMemory = $CA90

.scope TestAuxMemory

;; 80STORE off unless it was on.
;; Also: STAY2 (IIEROM82, IIETRM85)
Restore80Store = $CAB2

;; Compares the byte read back with the one written.
;; Also: STAY80 (IIETRM85)
Compare = $CAB7

.endscope


;; Sets <TextBase>/<TextBaseHigh> to a text row's address on page one, without the window.
;; In: A = the row, 0-23
;; Out: A = the address's low byte, carry = clear
;; Keeps: X, Y
;; Also: ROWBASE (UNKN), BASCALC (IIETRM85)
RowBase = $CABA

.scope RowBase

;; Stores the low byte and multiplies its third by five.
;; Also: BSCLC2 (IIEROM82, IIETRM85)
StoreLow = $CAC9

.endscope

.scope Control continued

;; Performs a control character for BASIC's output: as <Control::Perform>, but while <MODE_CONTROLS_OFF> or
;; <MODE_ESCAPES> is set only the codes with <Control::RUNS_WHEN_DISABLED>.
;; In: A = the code, $00-$1F
;; Out: carry = clear when a handler ran, set when the code has none or is off
;; Keeps: A, Y
;; Also: DOCTRL (UNKN), CTLCHAR0 (IIETRM85)
PerformUnlessDisabled = $CAD2

;; Performs a control character at the firmware's cursor, through its handler in <Control::HandlersLow> and
;; <Control::HandlersHigh>; a 0 in <Control::HandlersHigh> means no handler.
;; In: A = the code, $00-$1F
;; Out: carry = clear when a handler ran, set when the code has none
;; Keeps: A, Y
;; Also: CTLCHAR (IIEROM82, IIETRM85)
Perform = $CAD6

.endscope

.scope Control continued
.scope Perform continued

;; No handler, or the control characters are off: the carry set.
;; Also: CTLCHARX (IIEROM82, IIETRM85)
NotHandled = $CAF7

;; Also: CTLGO (IIETRM85)
Reload = $CAFA

;; Runs the handler, with its page's bit 7 back, then the carry clear.
;;
;; The original IIe's listing calls this CTLGO, which the Enhanced listing gives <Reload>, so the name is not among
;; this one's historical names.
;; Also: CTLGO0 (IIETRM85)
Handle = $CAFD

;; Y and A back.
;; Also: CTLRET (IIEROM82, IIETRM85)
Done = $CB03

.endscope
.endscope

.scope Control continued

;; The return of <Control::Perform>, whose opcode, $60, has bit 6 set: BIT on it sets overflow.
;; Also: SEV1 (IIETRM85)
OverflowByte = $CB06

;; Goes to the handler of control code Y: pushes its page from A and its low byte minus one from
;; <Control::HandlersLow>, and returns into it.
;; In: A = the handler's page, Y = the code, <Control::FIRST_CODE> or above
;; Also: CTLXFER (IIEROM82, IIETRM85), CTRLJUMP (UNKN)
Jump = $CB07

;; Control-E: shows Pascal's cursor, clearing <MODE_CURSOR_OFF>; outside Pascal it does nothing.
;; Keeps: X, Y
;; Entry:
;;   StoreMode = stores A as the mode; <Control::CursorOff> branches here
;;   Done = returns; <Control::CursorOff> branches here
;; Also: CURSORON (UNKN), X_CUR_ON (IIETRM85)
CursorOn = $CB0D

.endscope

.scope Control continued
.scope CursorOn

;; Stores A as the mode.
StoreMode = $CB14

;; Returns.
;; Also: CURON_X (IIETRM85)
Done = $CB17

.endscope
.endscope

.scope Control continued

;; Control-F: hides Pascal's cursor, setting <MODE_CURSOR_OFF>; outside Pascal it does nothing.
;; Keeps: X, Y
;; Also: CURSOROFF (UNKN), X_CUR_OFF (IIETRM85)
CursorOff = $CB18

;; Control-G: rings the bell, a pause and then <BELL_TOGGLES> toggles of the speaker.
;; Keeps: X
;; Also: X_BELL (IIEROM82, IIETRM85), BELL80 (UNKN)
Bell = $CB21

.endscope

.scope Control continued
.scope Bell

;; Toggles the speaker once.
;; Also: C8_BELL2 (UNKN), BELL2 (IIEROM82, IIETRM85)
Click = $CB28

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
Pause = $CB34

.endscope

.scope Control continued
.scope Pause

;; The outer count.
;; Also: C8_WAIT2 (UNKN), WAIT2 (IIEROM82, IIETRM85)
Outer = $CB35

;; The inner count.
;; Also: C8_WAIT3 (UNKN), WAIT3 (IIEROM82, IIETRM85)
Inner = $CB36

.endscope
.endscope

.scope Control continued

;; Control-H: moves the cursor left; from the first column, to the last of the line above, or of the same line on
;; the window's top line.
;; Also: X_BS (IIEROM82, IIETRM85), BACKSPC80 (UNKN)
Left = $CB40

.endscope

.scope Control continued
.scope Left

;; Returns.
;; Also: BSDONE (IIEROM82, IIETRM85)
Done = $CB50

.endscope
.endscope

.scope Control continued

;; Control-M: a carriage return: the cursor to the first column and, outside Pascal, down a line.
;; Also: X_CR (IIEROM82, IIETRM85), CR80 (UNKN)
CarriageReturn = $CB51

.endscope

.scope Control continued
.scope CarriageReturn

;; Also: X_CRRET (IIEROM82, IIETRM85)
Done = $CB5E

.endscope
.endscope

.scope Control continued

;; Control-Y: homes the cursor, to the window's top line and the first column.
;; Also: X_EM (IIEROM82, IIETRM85), HOMECURSOR (UNKN)
Home = $CB5F

;; Control-\: moves the cursor right, to the next line's start at the window's right edge, or in Pascal to its own
;; line's start.
;; Also: X_FS (IIEROM82, IIETRM85), FWDSPACE80 (UNKN)
Right = $CB6B

.endscope

.scope Control continued
.scope Right

;; Also: X_FSRET (IIEROM82, IIETRM85)
Done = $CB78

.endscope
.endscope

.scope Control continued

;; Control-_: moves the cursor up a line, unless it is on the window's top line.
;; Also: X_US (IIEROM82, IIETRM85), UP80 (UNKN)
Up = $CB79

;; Control-N: normal text, and in Pascal <MODE_INVERSE> cleared.
;; Keeps: X
;; Also: X_SO (IIEROM82, IIETRM85), NORMAL80 (UNKN)
Normal = $CB84

.endscope

.scope Control continued
.scope Normal

;; The normal mask.
;; Also: X_SO1 (IIETRM85)
SetNormal = $CB8B

.endscope
.endscope

.scope Control continued

;; Control-O: inverse text, and in Pascal <MODE_INVERSE> set.
;; Keeps: X
;; Also: X_SI (IIEROM82, IIETRM85), INVERSE80 (UNKN)
Inverse = $CB8F

.endscope

.scope Control continued
.scope Inverse

;; The inverse mask.
;; Also: X_SI1 (IIETRM85)
SetInverse = $CB96

.endscope
.endscope

.scope Control continued

;; Stores the mode and <InverseMask>.
;; In: A = the mode, Y = the mask
;; Keeps: X
;; Entry:
;;   Done = returns; <Control::Up> branches here
;; Also: STUFFINV (IIEROM82, IIETRM85), SETINVFLG (UNKN)
StoreVideo = $CB98

.endscope

.scope Control continued
.scope StoreVideo

;; Returns.
;; Also: X_USRET (IIETRM85)
Done = $CB9D

.endscope
.endscope

.scope Control continued

;; The handlers' low bytes, less one, from <Control::FIRST_CODE>. The last five of them, the low bytes for
;; Control-[ to Control-_, are <Control::HandlersHigh>' first bytes.
;; Also: CTLADL (IIEROM82, IIETRM85), CTRLLOW (UNKN)
HandlersLow = $CB9E

;; The handlers' pages, with <Control::RUNS_WHEN_DISABLED> for bit 7, for codes $00-$1F; 0 means no handler. The
;; first <Control::FIRST_CODE> bytes, for codes without handlers, are never read as pages: they end
;; <Control::HandlersLow>.
;; Also: CTLADH (IIEROM82, IIETRM85), CTRLPAGE (UNKN)
HandlersHigh = $CBB4

;; Control-V: scrolls the window down a line.
;; Also: SCROLLDN (IIEROM82, IIETRM85), SCROLLDN80 (UNKN)
ScrollDown = $CBD4

;; Control-J: moves the cursor down a line, scrolling the window up from its bottom line.
;; Also: X_LF (IIEROM82, IIETRM85), LF80 (UNKN)
LineFeed = $CBD8

.endscope

.scope Control continued
.scope LineFeed

;; Below the window: back to its bottom line, then the window scrolled up.
;; Also: X_LF2 (IIEROM82, IIETRM85), SCROLL80 (UNKN)
AtBottom = $CBE6

.endscope
.endscope

.scope Control continued

;; Control-W: scrolls the window up a line and clears its bottom line.
;; Keeps: X
;; Also: SCROLLUP (IIEROM82, IIETRM85), SCROLLUP80 (UNKN)
ScrollUp = $CBEB

;; Scrolls the window a line, clears the line it leaves empty, and computes the cursor line's base.
;;
;; Each line is copied from its neighbor. In 80 columns the auxiliary and main halves of each line are copied
;; apart, with <WindowWidth> set for the while to the bytes of a half, which depend on whether <WindowLeft> and the
;; width are odd.
;; In: Y = <SCROLL_UP> or <SCROLL_DOWN>
;; Keeps: X
;; Also: SCROLL1 (IIEROM82), SCROLLIT (IIETRM85)
Scroll = $CBED

.endscope

.scope Control continued
.scope Scroll continued

;; The half width is one less when the left edge and the width are both even.
;; Also: CHKRT (IIETRM85)
OddLeft = $CC08

;; Also: GETST (IIETRM85)
SetWidth = $CC11

;; Keeps the flags for each line: negative = 80 columns, and in 80 columns overflow = an odd left edge and carry =
;; an odd left edge plus width. Then the first line copied into: the window's top going up, its bottom line going
;; down.
;; Also: GETST1 (IIETRM85)
Direction = $CC16

;; Also: SETDBAS (IIETRM85)
FirstLine = $CC1F

;; The line just computed is the next one copied into.
;; Also: SCRLIN (IIETRM85)
NextLine = $CC23

;; The line copied from.
;; Also: SETSRC (IIETRM85)
SourceLine = $CC35

;; Also: SCRLEVEN (IIETRM85)
CopyAux = $CC45

;; Byte 0 of the auxiliary half, which is outside the window when its left edge is odd.
;; Also: SCRLFT (IIETRM85)
AuxColumn0 = $CC4C

;; Then the main half, one byte shorter when the left edge plus the width is odd.
;; Also: SKPLFT (IIETRM85)
MainHalf = $CC52

;; The main half's bytes.
;; Also: SCRLODD (IIETRM85)
CopyMain = $CC59

;; The next byte of the main half.
;; Also: SKPRT (IIETRM85)
NextMain = $CC5D

;; Down: the line above, until the window's top.
;; Also: SCRLDN (IIETRM85)
Down = $CC62

;; The width back, the empty line cleared, the cursor line's base, and X back.
;; Also: SCRLL3 (IIETRM85)
Finish = $CC67

.endscope
.endscope

.scope Control continued

;; Control-K: clears from the cursor to the end of its line, then each line below it in the window.
;; Keeps: X
;; Also: X_VT (IIEROM82, IIETRM85), CLREOP80 (UNKN)
ClearToEndOfWindow = $CC74

.endscope

.scope Control continued
.scope ClearToEndOfWindow

;; One line below.
;; Also: X_VTLOOP (IIEROM82, IIETRM85)
NextLine = $CC7C

;; Also: X_VTNEXT (IIEROM82, IIETRM85)
CheckLine = $CC82

.endscope
.endscope

.scope Control continued

;; Control-L: homes the cursor and clears the window.
;; Keeps: X
;; Also: X_FF (IIEROM82, IIETRM85), CLRSCRN80 (UNKN)
HomeAndClear = $CC90

;; Control-Z: clears the cursor's line across the window.
;; Out: carry = set
;; Keeps: X
;; Also: X_SUB (IIEROM82, IIETRM85), CLRLINE80 (UNKN)
ClearLine = $CC96

;; Control-]: clears from the cursor to the end of its line.
;; Out: carry = set
;; Keeps: X
;; Also: X_GS (IIEROM82, IIETRM85), CLREOL80 (UNKN)
ClearToEndOfLine = $CC9A

;; Stores blanks from column Y to the window's right edge: $A0, or $20 when <InverseMask> says inverse. In 80
;; columns <Fill80> stores them.
;;
;; In 40 columns it stores the first blank before it compares, so it stores one at Y even when Y is at the edge
;; or past it.
;; In: Y = the column
;; Out: carry = set
;; Keeps: X
;; Entry:
;;   Store40 = the 40-column loop, with A = the blank: Functions' 40-column clearing jumps here
;; Also: X_GSEOLZ (IIEROM82, IIETRM85)
ClearLineFrom = $CC9D

.endscope

.scope Control continued
.scope ClearLineFrom

;; Stores the blank in A from column Y to the window's right edge, in 40 columns.
;; In: A = the blank, Y = the column
;; Also: CLR40 (IIETRM85)
Store40 = $CCA8

.endscope
.endscope

.scope Columns continued

;; Blanks columns 40-79 of the 80-column line at <TextBase>, through <Fill80>: normal blanks, or inverse ones when
;; <InverseMask> says so.
;; Out: carry = set
;; Keeps: X
;; Also: CLRHALF (IIEROM82, IIETRM85), CLRRIGHT (UNKN)
ClearRightHalf = $CCB0

.endscope


;; Stores a character in an 80-column line's columns from Y to the window's right edge, alternating between the
;; auxiliary memory's even columns and the main memory's odd ones.
;;
;; At $CCBD. The columns are the window's, from <WindowLeft>; an odd left edge starts the line in main memory.
;; In: A = the character, Y = the column
;; Out: carry = set
;; Keeps: A, X
;; Entry:
;;   Aux = stores from an auxiliary byte: Y = the byte, X = minus the columns to store, ScrollBase = X to put back;
;;     keeps A
;; Also: FILL80 (UNKN), CLR80 (IIETRM85)
Fill80 = $CCBD

.scope Fill80

;; Also: CLR0 (IIETRM85)
Start = $CCD2

;; Stores in an auxiliary byte, then in the main byte after it.
;; In: A = the character, Y = the byte, X = minus the columns to store, ScrollBase = X to put back
;; Also: CLR2 (IIETRM85)
Aux = $CCD5

;; Also: CLR1 (IIETRM85)
Main = $CCE0

.endscope

.scope Control continued

;; Control-Q, unless the Pascal protocol is active: converts the screen to 40 columns if 80 columns are on, then
;; goes to <FinishColumns>.
;; Keeps: X
;; Entry:
;;   Convert = the same without the Pascal check: <QuitFirmware> enters here
;; Also: X_DC1 (IIEROM82, IIETRM85), SET40COL (UNKN)
Columns40 = $CCEA

.endscope

.scope Control continued
.scope Columns40

;; Converts the screen to 40 columns if 80 columns are on, whether or not the Pascal protocol is active.
;; Also: X_DC1A (IIETRM85)
Convert = $CCEF

.endscope
.endscope

.scope Control continued

;; Control-R: when auxiliary memory answers and 80 columns are off, converts the screen to 80 columns, then goes
;; to <FinishColumns>.
;;
;; This source called it SET80COL, the name Apple's listings give the 80STORE switch, <Store80On>.
;; Keeps: X
;; Also: X_DC2 (IIEROM82, IIETRM85)
Columns80 = $CCFC

;; Finishes 40 or 80 columns: the window's left edge added into the cursor's column, which 40 columns keep at 39
;; at most, the Monitor's <::CursorColumn> to match, the line's base, and the full window and its top.
;; Keeps: X
;; Also: X_DC1B (IIETRM85)
FinishColumns = $CD09

.endscope

.scope Control continued
.scope FinishColumns

;; The column, for the firmware and the Monitor.
;; Also: X_DC1C (IIETRM85)
StoreColumn = $CD1A

.endscope
.endscope

.scope Control continued

;; Sets the full 40-column window, below the graphics when graphics are shown.
;; Keeps: X, Y
;; Also: DO40 (IIETRM85)
Window40 = $CD2E

;; Sets the window's top line: line 0, or line 20 when graphics are shown.
;; Keeps: X, Y
;; Entry:
;;   Done = the return <Columns40> and <Columns80> share
;; Also: SETTOP (IIETRM85)
SetWindowTop = $CD31

.endscope

.scope Control continued
.scope SetWindowTop

;; Stores the top line.
;; Also: DO40A (IIETRM85)
StoreTop = $CD3A

;; The return <Columns40> and <Columns80> share.
;; Also: X_DC1RTS (IIEROM82, IIETRM85)
Done = $CD3C

.endscope
.endscope

.scope Control continued

;; Control-X: MouseText off, <MODE_MOUSETEXT_OFF>.
;; Keeps: X, Y
;; Also: MOUSEOFF (IIETRM85), MTEXTOFF (UNKN)
MouseTextOff = $CD3D

;; The escape key's code as a control character, Control-[: MouseText on, <MODE_MOUSETEXT_OFF> clear.
;; Keeps: X, Y
;; Entry:
;;   StoreMode = stores A as the mode: <MouseTextOff> enters here
;; Also: MTEXTON (UNKN), MOUSEON (IIETRM85)
MouseTextOn = $CD44

.endscope

.scope Control continued
.scope MouseTextOn

;; Stores A as the mode.
;; In: A = the mode
;; Also: SMOUSE (IIETRM85)
StoreMode = $CD49

.endscope
.endscope

.scope Control continued

;; Control-U, unless the Pascal protocol is active: the full 40-column window, <QuitFirmware>, and the Monitor's
;; screen and keyboard hooks.
;; Keeps: X
;; Entry:
;;   SetInputHook = sets the input hook to the Monitor's <Monitor:KeyboardIn>: CharacterIo's entry calls it
;; Also: X_NAK (IIEROM82, IIETRM85), QUIT80 (UNKN)
Quit = $CD4D

.endscope

.scope Control continued
.scope Quit

;; Sets the input hook to the Monitor's <Monitor:KeyboardIn>.
;; Keeps: X, Y
;; Also: SETKEYIN (IIETRM85)
SetInputHook = $CD5B

.endscope
.endscope

.scope Control continued

;; Sets the output hook to the Monitor's <Monitor:ScreenOut>.
;; Keeps: X, Y
;; Entry:
;;   Done = the return <Quit> branches to in the Pascal protocol
;; Also: CSWTOCOUT1 (UNKN), SETCOUT1 (IIETRM85)
SetOutputHook = $CD64

.endscope

.scope Control continued
.scope SetOutputHook

;; The return <Quit> branches to in the Pascal protocol.
;; Also: SKRTS (IIETRM85)
Done = $CD6C

.endscope
.endscope


;; Sets the window to the whole 40-column screen: 40 columns by 24 lines from the top left.
;;
;; At $CD6D.
;; Out: A = 0, zero = set
;; Keeps: X, Y
;; Also: FULLWND (UNKN), FULL40 (IIETRM85)
FullWindow40 = $CD6D

;; Sets the window to the whole 80-column screen: 80 columns by 24 lines from the top left.
;;
;; At $CD71.
;; Out: A = 0, zero = set
;; Keeps: X, Y
;; Entry:
;;   Store = sets the window A columns wide: <FullWindow40> enters here
;; Also: FULL80 (IIEROM82, IIETRM85)
FullWindow80 = $CD71

.scope FullWindow80

;; Sets the window A columns wide, 24 lines, from the top left.
;; In: A = the width
;; Also: SAVWDTH (IIETRM85)
Store = $CD73

.endscope


;; Leaves the 80-column firmware: the screen converted to 40 columns if 80 columns are on, the primary character
;; set, and <MODE_INACTIVE>.
;;
;; At $CD80.
;; Keeps: X
;; Also: QUIT (IIEROM82, IIETRM85), OFF80 (UNKN)
QuitFirmware = $CD80

.scope QuitFirmware

;; The primary character set, and the firmware off.
;; Also: QUIT2 (IIETRM85)
Off = $CD88

.endscope

.scope Columns continued

;; Converts the screen from 80 to 40 columns, keeping columns 0-39 of each line, then turns 80STORE and 80 columns
;; off.
;;
;; It converts from the last line up to the window's top line, then computes the cursor line's base.
;; Keeps: X
;; Also: SCRN84 (IIEROM82, IIETRM85), SCR80TO40 (UNKN)
To40 = $CD91

.endscope

.scope Columns continued
.scope To40

;; Also: SCR40 (IIEROM82), SCR1 (IIETRM85)
NextLine = $CD98

;; Column Y's byte is at Y/2: an even column's in auxiliary memory.
;; Also: SCR2 (IIETRM85)
NextColumn = $CD9E

;; Also: SCR3 (IIETRM85)
Main = $CDA7

;; Turns 80STORE and 80 columns off, then goes to <Finish>.
;; Also: SCR40RET (IIEROM82), SCR4 (IIETRM85)
Done = $CDBB

.endscope
.endscope

.scope Columns continued

;; Converts the screen from 40 to 80 columns, spreading columns 0-39 of each line over both halves and blanking
;; columns 40-79 with <ClearRightHalf>, then turns 80 columns on.
;;
;; It converts from the last line up to the window's top line, then computes the cursor line's base.
;; Keeps: X
;; Also: SCRN48 (IIEROM82, IIETRM85), SCR40TO80 (UNKN)
To80 = $CDC4

.endscope

.scope Columns continued
.scope To80

;; Also: SCR80 (IIEROM82), SCR5 (IIETRM85)
NextLine = $CDC8

;; Column Y goes to byte Y/2: an even column's in auxiliary memory.
;; Also: SCR6 (IIETRM85)
NextColumn = $CDD1

;; Also: SCR7 (IIETRM85)
Main = $CDDD

;; Turns 80 columns on.
;; Also: SCR80RET (IIEROM82), SCR9 (IIETRM85)
Done = $CDF5

.endscope
.endscope

.scope Columns continued

;; Finishes a conversion: computes the cursor line's base and takes X back from the stack, where <To40> and <To80>
;; push it.
;; Keeps: Y
;; Also: SCRNRET (IIEROM82, IIETRM85)
Finish = $CDF8

.endscope


;; Computes the base of the cursor's line, the Monitor's <CV>, which it copies to <EightyColumns::CursorLine>.
;;
;; At $CDFE. It adds the window's left edge, halved in 80 columns, where each byte of a half holds two columns.
;; Apple calls it VTAB, and the entry VTABZ: names left out of Also: because they are the Monitor's
;; <Monitor:VerticalTab> and <Monitor:SetLineBase>.
;; In: CV = the line
;; Out: TextBase/TextBaseHigh = the line's base, A = its low byte
;; Keeps: X, Y
;; Entry:
;;   Row = computes the base of line A
;; Also: C8_BASCALC (UNKN), VTAB80 (UNKN)
LineBase = $CDFE

.scope LineBase

;; Computes the base of line A, with the window's left edge.
;; In: A = the line
;; Also: BASCALC2 (IIEROM82)
Row = $CE03

;; Also: BASCLC3 (IIEROM82), VTAB40 (IIETRM85)
AddLeft = $CE0E

.endscope


;; Turns a lowercase letter into uppercase, and leaves every other character as it is.
;;
;; At $CE14.
;; In: A = the character
;; Out: A = the character, uppercase
;; Keeps: X, Y
;; Also: B_FIXCHR (IIEROM82), UPSHIFT (UNKN), UPSHFT (IIETRM85)
Upshift = $CE14

.scope Upshift

;; Also: UPSHFT2 (IIETRM85)
Done = $CE1E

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

;; Flips the character at the cursor, as <InvertCursor> does, unless <MODE_CURSOR_OFF> hides the cursor. Falls into
;; <InvertCursor>.
;; Out: A = 0 when it flips the character, <MODE_CURSOR_OFF> when it does not
;; Keeps: Y
;; Also: FLIPCURSOR (UNKN), PASINV (IIETRM85)
FlipCursor = $CE1F

;; Flips bit 7 of the character at the cursor, which shows or hides the cursor, whatever <MODE_CURSOR_OFF> says.
;; Keeps: A, Y
;; Entry:
;;   Done = the return <FlipCursor> branches to when the cursor is hidden
;; Also: INVERT (IIEROM82, IIETRM85)
InvertCursor = $CE26

.endscope

.scope Screen continued
.scope InvertCursor

;; The return <FlipCursor> branches to when the cursor is hidden.
;; Also: INVX (IIETRM85)
Done = $CE37

.endscope
.endscope

.scope Screen continued

;; Stores a character at window column Y of the cursor's line, with bit 7 cleared when <InverseMask> says inverse.
;; Falls into <OverflowByte>.
;; In: A = the character, Y = the column
;; Keeps: A, X, Y
;; Also: STORCHAR (IIEROM82, IIETRM85), PUTINV (UNKN)
StoreCharacter = $CE38

.endscope

.scope Screen continued
.scope StoreCharacter

;; Also: STOR2 (IIEROM82, IIETRM85)
Store = $CE3F

.endscope
.endscope

.scope Screen continued

;; <StoreCharacter>'s RTS, $60, which `bit OverflowByte` reads to set overflow.
;; Also: SEV (IIEROM82, IIETRM85)
OverflowByte = $CE43

;; Reads the character at window column Y of the line at <TextBase>.
;;
;; In 80 columns an even column on the screen is in auxiliary memory, which <Page2On> switches in with 80STORE on,
;; and an odd one in main memory. With the alternate character set, a code below $20, an inverse capital, comes back
;; as $40-$5F, as <WriteCharacter> was given it.
;; In: Y = the column
;; Out: A = the character
;; Keeps: X, Y
;; Also: PICK (IIEROM82, IIETRM85), GETSCRCHAR (UNKN)
ReadCharacter = $CE44

.endscope

.scope Screen continued
.scope ReadCharacter

;; Reads the byte in the half switched in, then main memory back.
;; Also: PICK2 (IIETRM85)
Read80 = $CE5A

;; With the alternate character set, an inverse capital back to $40-$5F.
;; Also: PICK3 (IIETRM85)
MouseText = $CE64

;; Also: PICK4 (IIETRM85)
Done = $CE6F

.endscope
.endscope

.scope Screen continued

;; Writes a character at window column Y of the line at <TextBase>, as <ReadCharacter> reads it.
;;
;; With <MODE_MOUSETEXT_OFF> and the alternate character set, an inverse capital given as $40-$5F is written as
;; $00-$1F, where that set shows inverse capitals instead of MouseText.
;; In: A = the character, Y = the column
;; Keeps: A, X, Y
;; Also: PUTSCRCHAR (UNKN), STORIT (IIETRM85)
WriteCharacter = $CE70

.endscope

.scope Screen continued
.scope WriteCharacter

;; Writes by the columns.
;; Also: STORE1 (IIETRM85)
Write = $CE8B

;; Writes the byte in the half switched in, then main memory back, and takes A back.
;; Also: STORE2 (IIETRM85)
Write80 = $CEA0

;; The routine's RTS, $60, which `bit RangeMask` reads to test bits 5 and 6.
;; Also: HEX60 (IIETRM85)
RangeMask = $CEAC

;; 40 columns: byte Y.
;; Also: STOR40 (IIEROM82, IIETRM85)
Write40 = $CEAD

.endscope
.endscope

.scope Screen continued

;; Saves the character at the cursor in <EightyColumns::CurrentCharacter> and shows a "+" there in the opposite
;; video: the escape mode's cursor.
;; Keeps: A, X, Y
;; Also: ESCON (IIEROM82, IIETRM85), ESCCURSOR (UNKN)
ShowEscapeCursor = $CEB1

;; Puts the character saved in <EightyColumns::CurrentCharacter> back at the cursor.
;; Keeps: A, X, Y
;; Entry:
;;   Store = writes A at column Y, with Y and A pushed: <ShowEscapeCursor> enters here
;; Also: ESCOFF (IIEROM82, IIETRM85), RESTCHAR (UNKN)
RestoreCharacter = $CEC4

.endscope

.scope Screen continued
.scope RestoreCharacter

;; Writes A at column Y, then takes Y and A back from the stack, where the caller pushed A, then Y.
;; In: A = the character, Y = the column
;; Also: ESCRET (IIEROM82, IIETRM85)
Store = $CECD

.endscope
.endscope

.scope Pascal continued

;; Sets up a Pascal call: the full 80-column window, <InverseMask> from <MODE_INVERSE>, and <TextBase> and <CV> from
;; <EightyColumns::SavedTextBase> and <EightyColumns::CursorLine>.
;; Keeps: X, Y
;; Also: PSETUP (IIEROM82, IIETRM85), PASRESTORE (UNKN)
Setup = $CED4

.endscope

.scope Pascal continued
.scope Setup

;; Also: PSETUPRET (IIEROM82, IIETRM85)
RestoreBase = $CEE4

.endscope
.endscope


;; Copies the Monitor, $F800-$FFFF, from ROM into the language card's RAM when RAM is being read and its
;; <Monitor:ModelId> is not the IIe's, then puts back the bank and whether RAM can be written.
;;
;; At $CEF4. It copies through <OutputHook>, which it leaves at $0000 for its caller to set.
;; Also: COPYROM (IIEROM82, IIETRM85), LCMONCOPY (UNKN)
CopyMonitorToRam = $CEF4

.scope CopyMonitorToRam

;; Whether RAM can be written: if the model byte does not stick, the switch one on, which reads RAM without
;; writing it.
;; Also: BANK2 (IIETRM85)
CheckWrite = $CF09

;; ROM read, RAM written (two reads), and the pointer from $F800.
;; Also: WRTENBL (IIETRM85)
Copy = $CF17

;; Also: COPYROM2 (IIEROM82, IIETRM85)
CopyByte = $CF25

;; Also: COPYRET (IIEROM82), ROMOK (IIETRM85)
Done = $CF36

.endscope

.scope LineAssembler continued

;; Assembles a relative branch: the offset from the instruction after it to the target in <Address2>, or
;; <Error> when the target is out of reach. Falls into <StoreInstruction>.
;; In: A = the operand's format, carry = set, Address2/Address2High = the target
;; Out: Address2 = the offset
;; Also: MINIREL (UNKN), REL (IIETRM85)
Branch = $CF3A

.endscope

.scope LineAssembler continued
.scope Branch

;; Also: REL1 (IIETRM85)
Offset = $CF46

;; The high byte must say the offset fits in a signed byte.
;; Also: REL2 (IIETRM85)
Page = $CF50

;; Also: GOERR (IIETRM85)
ToError = $CF53

.endscope
.endscope

.scope LineAssembler continued

;; Stores the assembled instruction at <ProgramCounter>, moves up the two lines the input left, and has the
;; Monitor's <ShowInstruction> show it and read the next line.
;; In: OperandLength = the operand's bytes, Address1High = the opcode, Address2/Address2High = the operand
;; Also: MOVINST (IIETRM85)
StoreInstruction = $CF55

.endscope

.scope LineAssembler continued
.scope StoreInstruction continued

;; Also: MOV1 (IIETRM85)
NextByte = $CF57

.endscope
.endscope

.scope LineAssembler continued

;; Finds the opcode whose mnemonic and format the parsed line has, trying $00 and then $FF down to $01, and
;; assembles it.
;;
;; When no opcode matches and the operand had one byte, it tries once more with the two-byte format, so that
;; "JMP $12" assembles as an absolute jump. Falls into <Error> when nothing matches.
;; In: Address1High = 0, as <ParseOperand> leaves it, Address4/Address4High = the packed mnemonic, Address5 = the
;;   operand's format, SavedOutputY = the operand's bytes
;; Also: MINIFIND (UNKN), GETOP (IIETRM85)
FindOpcode = $CF6B

.endscope

.scope LineAssembler continued
.scope FindOpcode continued

;; The next opcode, then the two-byte format once.
;; Also: NXTOP (IIETRM85)
NextOpcode = $CF8B

.endscope
.endscope

.scope LineAssembler continued

;; Shows where the line went wrong, at the position in <CommandPosition>, with the Monitor's <ShowError>.
;; Entry:
;;   AtY = at column Y: <Parse> and <CheckFormat> enter here
;; Also: MINIERR (IIETRM85)
Error = $CF95

.endscope

.scope LineAssembler continued
.scope Error

;; Shows where the line went wrong, at column Y.
;; In: Y = the column
;; Also: ERR2 (IIETRM85)
AtY = $CF97

.endscope
.endscope


;; Assembles a line of the mini-assembler, which <Monitor:MiniAssembler::ReadLine> has read.
;;
;; At $CF9C. A blank at the start means an instruction, a Return alone returns, and anything else
;; starts with an address, then an instruction.
;; In: InputBuffer = the line
;; Also: MINILINE (UNKN), DOINST (IIETRM85)
AssembleLine = $CF9C

.scope LineAssembler continued

;; Parses an address, which must end in ":" and becomes <ProgramCounter>, then the instruction: the mnemonic's
;; letters packed into <Address4>/<Address4High>, and the operand with <ParseOperand>. Falls into <CheckFormat>.
;; In: Y = the position in <InputBuffer>
;; Entry:
;;   ToError = <Error::AtY> when the zero flag is clear: <CheckFormat> enters here
;;   Mnemonic = parses the instruction without the address: <AssembleLine> enters here
;; Also: MINIPARSE (UNKN), GETI1 (IIETRM85)
Parse = $CFAB

.endscope

.scope LineAssembler continued
.scope Parse continued

;; Shows the error at column Y unless the zero flag is set.
;; Also: GOERR2 (IIETRM85)
ToError = $CFB0

;; Parses the instruction: its mnemonic's letters, then its operand.
;; Also: DOLIN (IIETRM85)
Mnemonic = $CFB8

;; Also: NXTCH (IIETRM85)
NextLetter = $CFBC

;; Shifts the letter's bits into the packed mnemonic; after the last letter, one bit more.
;; Also: NXTMN (IIETRM85)
PackBits = $CFCA

.endscope
.endscope

.scope LineAssembler continued

;; Packs the operand's format: the characters <ParseOperand> matched, and its bytes, with "$" taken for a bare number.
;; The line must then end, in ";" or a Return; then <FindOpcode>.
;; In: Address5 = the characters matched, SavedOutputY = the operand's bytes, Y = the position in <InputBuffer>
;; Also: MINIFMT (UNKN), AMOD7 (IIETRM85)
CheckFormat = $CFDD

.endscope

.scope LineAssembler continued
.scope CheckFormat

;; Also: AMOD8 (IIETRM85)
StoreFormat = $CFED

.endscope
.endscope


;; The internal ROM's last byte: reading $CFFF releases every slot's $C800 expansion ROM.
;;
;; At $CFFF. <ClaimExpansionRom> reads it.
;; Also: CLRROM (A2RM79, IIEROM82, IIETRM85)
ExpansionRomOff = $CFFF

.scope LineAssembler continued

;; Inherit: <Monitor:Disassembler::Decode::Opcode>
DecodeOpcode = $F88E

.endscope


;; Inherit: <Monitor:CompareSlot3Rom>
CompareSlot3Rom = $F8B7

;; Inherit: <Monitor:BreakFromFirmware>
BreakFromFirmware = $FA47

;; Inherit: <Monitor:CallUserIrq>
CallUserIrq = $FC74

;; Inherit: <Monitor:SelectInterruptRom>
SelectInterruptRom = $FC7A

.scope LineAssembler continued

;; Inherit: <Monitor:MiniAssembler::ShowError>
ShowError = $FCD2

;; Inherit: <Monitor:MiniAssembler::ShowInstruction>
;; Also: GETINST1 (IIETRM85)
ShowInstruction = $FCE3

.endscope

.scope Functions continued
.scope RunMiniAssembler

;; The Monitor's <ReadLine at Monitor:MiniAssembler::ReadLine>, which prompts with "!", reads a line and assembles
;; it; MonitorEntries.asm does not have it.
ReadLine = $FCF0

.endscope
.endscope


;; Inherit: <Monitor:ReadHexNumber>
ReadHexNumber = $FFA7

