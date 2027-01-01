; rom: $F800-$FFFF sha256=882db0fbe15c7cfe395fe41451c759c4a21c09ff8fa161473c549fbce7733964
; data: $F8CD-$F8CF
; data: $F962-$FA42
; data: $FB19-$FB1D
; data: $FEAE-$FEAF
; data: $FFCC-$FFFF
;; The names of the Apple II's Monitor, $F800-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../IIeEquates.asm"

;; The MONITOR value that builds the Apple II Monitor (1978), chip 341-0004.
;; See: <MONITOR_AUTOSTART>, <MONITOR_IIE>
MONITOR_II = 0

ROM_VERSION = 0

;; The MONITOR value that builds the Autostart Monitor of the Apple II Plus (1979), chip 341-0020.
;; See: <MONITOR_II>, <MONITOR_IIE>
MONITOR_AUTOSTART = 1

;; The MONITOR value that builds the Apple IIe's Monitor, original or enhanced by ENHANCED.
;; See: <MONITOR_II>, <MONITOR_AUTOSTART>
MONITOR_IIE = 2

;; The MONITOR value that builds the Apple IIc's Monitor or the IIc Plus's, by ROM_VERSION.
;; See: <MONITOR_IIE>
MONITOR_IIC = 3

;; The displacement a stepped branch runs with: from the byte after it in <Stepper::RunArea> to the jump to
;; <Stepper::TakenBranch> at the end of <Stepper::Trailer>.
TAKEN_DISPLACEMENT = 4

;; What a hexadecimal digit's character is moved by when the digit is 10 to 15: the letters before A, after 9.
LETTER_OFFSET = 7

;; The bits of an opcode that tell a relative branch: the low five.
BRANCH_OPCODE_MASK = 31

;; The count <Cassette::WriteHalfCycle> leaves in Y for the next half cycle; callers adjust it for the time
;; their own code takes.
NEXT_HALF_CYCLE_DELAY = 44

;; The count a 1 bit's half cycle adds to a 0 bit's.
ONE_DELAY = 50

;; The count at which <Cassette::ReadHalfCycle> tells a 1 from a 0: a bit long enough to count Y down past 0
;; leaves it at this or above.
READ_ONE_THRESHOLD = 128

;; How many times the bell toggles the speaker: 192, about 0.1 seconds of tone.
BELL_TOGGLES = 192

;; The mask that turns a lowercase letter into uppercase: it clears bit 5.
UPPERCASE_MASK = 223

;; The handlers of the Monitor's commands that are not documented routines of their own, and the parts of the
;; command line that only <Commands::Routines> and <CommandLine> reach.
;;
;; <CommandLine> reads each number and the character after it with <ReadHexNumber>, finds the character in
;; <Commands::Keys>, and runs its handler through <Commands::RunCommand>. A handler is entered with:
;;
;; - A = <CommandMode>, the command that was waiting for this number (".", ":", "+" or "-"), or 0 for none, and the
;;   byte itself cleared;
;; - X = 1 when a number came before the command character, 0 when none did;
;; - Y = 0;
;; - <Address1>/<Address1High> and <Address3>/<Address3High> = the last number typed with no command waiting, the first
;;   of a range, and <Address2>/<Address2High> = the last number typed.
;;
;; The scope is in nine pieces on the Enhanced IIe and in the IIc's later ROMs, and eight in the other builds, because
;; the Monitor's documented routines sit between its parts at fixed addresses. Each handler's address minus one must be
;; in page $FE, after its first byte (<Commands::Routines>).
.scope Commands

;; The page of every command handler's address minus one, which <Commands::RunCommand> pushes.
COMMAND_PAGE = 254

.endscope

;; The disassembler, which decodes the instruction at <ProgramCounter>/<ProgramCounterHigh> and prints it as the L
;; command lists it.
;;
;; <Disassembler::Decode> hashes an opcode twice. The first hash picks its addressing mode from
;; <Disassembler::AddressingModes>, and the mode picks its operand format from <Disassembler::OperandFormats>; the
;; second picks its mnemonic from <MnemonicsLeft> and <MnemonicsRight>. <Disassembler::PrintInstruction> then
;; prints the instruction's address, bytes, mnemonic and operand. The tables hold the 6502's instructions in every
;; build, the Enhanced IIe's included, but the IIc's, which holds the 65C02's: `FindNewOpcode` has the mnemonics of
;; those that the hash does not reach.
.scope Disassembler

;; The bits of a packed mnemonic letter.
LETTER_BITS = 5

;; The positions of an operand format's character bits, from 6 for bit 7 ("$") down to 1 for bit 2 (",Y").
FORMAT_POSITIONS = 6

;; The bit the mnemonic hash sets as it shifts, once the opcode's first 1 bit has shifted out: it puts the slot at
;; 32 or above.
HASH_GROUP_BIT = 32

;; Prints "#$" before the operand.
OPERAND_IMMEDIATE = 32

;; The bit <Decode> rotates an odd opcode's bit 0 into, as it shifts the opcode right two: it marks the ORA..SBC
;; group.
ODD_MARK = 128

;; Prints "$" before the operand.
OPERAND_DOLLAR = 128

;; TXA, TXS, TAX, TSX, DEX and NOP, and $DA and $FA, invalid but on the IIc (PHX and PLX), as <GROUP_BITS> keeps them:
;; they skip the mnemonic hash's first step, which puts them in slots 40-47.
TXA_GROUP = 138

;; The bits of an opcode that tell the mnemonic hash an opcode of <TXA_GROUP>: bit 7 and bits 0-3.
GROUP_BITS = 143

;; The relative mode's format: "$", then the branch's target, which <PrintInstruction> prints instead of the
;; operand byte.
;;
;; Its ",X", ")" and ",Y" bits never print, because the target ends the line. They are set so that the format,
;; shifted left past the "$", "($" and "#$" bits, is $E8, which no other format reaches: that is how
;; <PrintInstruction::Operand> tells a branch.
RELATIVE_FORMAT = 157

;; The character a packed mnemonic letter counts from: 0 is "?", 2 is "A" and 27 is "Z".
LETTER_BASE = 191

.endscope

.scope Disassembler continued
.scope AddressMode

INVALID = 0

IMMEDIATE = 1

ZERO_PAGE = 2

ABSOLUTE = 3

IMPLIED = 4

INDEXED_INDIRECT = 6

INDIRECT_INDEXED = 7

ZERO_PAGE_X = 8

ABSOLUTE_X = 9

ABSOLUTE_Y = 10

INDIRECT = 11

ZERO_PAGE_Y = 12

RELATIVE = 13

.endscope
.endscope


;; The high byte of the pointer at <SlotPointer>.
;;
;; `Startup::PowerUp` counts it down from $C7 to $C1 as it tries each slot, but on the IIc, which
;; starts one port, `Startup::StartPort` sets it once. On the Enhanced IIe, the interrupt return
;; code in the bytes the original IIe's `RestoreAfterFirmware` uses points it briefly at a slot's $Cn00 page to select
;; that slot's $C800 ROM, then restores it.
;; See: <SlotPointer>, <ExpansionRomSlot>
LOC1 = $01

.scope Commands continued

CommandCount = $17

.endscope


;; The cursor's line on the screen, 0-23.
;;
;; It counts from the top of the screen, not of the window. <VerticalTabTo>, <CursorUp> and <LineFeed> change it, and
;; <VerticalTab> sets <TextBase>/<TextBaseHigh> for it. The 80-column firmware keeps a copy in
;; <Firmware:EightyColumns::CursorLine>.
;; See: <CursorColumn>, <TextBase>, <WindowTop>, <WindowBottom>, <VerticalTab>
CV = $25

.scope Disassembler continued

;; The high byte of the packed mnemonic while <PrintInstruction> unpacks it: the lo-res lines' <HorizontalLineEnd>.
;; Also: LMNEM (A2RM78, A2RM79, IIEROM82, IIETRM85)
MnemonicHigh = $2C

.endscope

;; The Apple II Monitor's S and T commands' engine, which runs a program one instruction at a time.
;;
;; <Stepper::RunInstruction> disassembles the instruction at <ProgramCounter>/<ProgramCounterHigh> and runs it with the
;; program's registers. Most instructions run in <Stepper::RunArea>, followed by <Stepper::Trailer>; the instructions
;; that would leave it are simulated. Every way ends in <Stepper::Finish>, which shows the registers and returns to the
;; command line. The scope is in three pieces, around <Interrupt>, <Break>, <ShowBreak> and <ShowRegisters>.
.scope Stepper

;; The low byte of the command line's return address while <RunInstruction> runs a user instruction.
;;
;; <RunInstruction> pops the address its caller left on the stack into it and <ReturnAddressHigh>, so the user's
;; instruction sees the user's stack, and <Finish> pushes it back. The same byte is <HorizontalLineEnd>.
;; Also: RTNL (A2RM78, A2RM79)
ReturnAddress = $2C

.endscope

.scope Disassembler continued

;; The low byte of the packed mnemonic while <PrintInstruction> unpacks it: the lo-res lines' <VerticalLineEnd>.
;; Also: RMNEM (A2RM78, A2RM79, IIEROM82, IIETRM85)
MnemonicLow = $2D

.endscope

.scope Stepper continued

;; The high byte of the return address at <ReturnAddress>. The same byte is <VerticalLineEnd>.
;; Also: RTNH (A2RM78, A2RM79)
ReturnAddressHigh = $2D

.endscope

.scope Disassembler continued

;; The operand format of the instruction being decoded, which <PrintInstruction> shifts left as it prints it: the
;; lo-res routines' <PlotMask>.
;; Also: FORMAT (A2RM78, A2RM79, IIEROM82, IIETRM85)
FormatBits = $2E

.endscope

.scope ReadCassette

;; The checksum of the bytes read: <PlotMask>'s byte.
;; Also: CHKSUM (A2RM78, A2RM79, IIEROM82)
Checksum = $2E

.endscope

;; The Apple II Monitor's 16-bit multiply and divide routines, on
;; <Arithmetic::Accumulator>/<Arithmetic::AccumulatorHigh>, <Arithmetic::Operand>/<Arithmetic::OperandHigh> and
;; <Arithmetic::Extension>/<Arithmetic::ExtensionHigh>.
;;
;; The signed versions make both numbers positive with <Arithmetic::MakePositive>, which counts the numbers it negates
;; in <Arithmetic::SignCount>; the caller applies the sign. The Autostart Monitor dropped them for the title, the soft
;; entry check and the escape cursor keys.
.scope Arithmetic

;; The count of operands <MakePositive> negated: bit 0 is set when the result is negative. The same byte is
;; <OperandLength>.
;; Also: SIGN (A2RM78, A2RM79)
SignCount = $2F

.endscope

;; The cassette's bit-level routines: tones and bits written as timed half cycles, bits read by timing the
;; transitions between them. <WriteCassette> and <ReadCassette> call them.
.scope Cassette

;; The tape input's last level, which <ReadHalfCycle> compares the input with: <OperandLength>'s byte.
;; Also: LASTIN (A2RM78, A2RM79, IIEROM82)
LastLevel = $2F

.endscope

.scope Stepper continued

;; The nine bytes, from <Address1>, where <RunInstruction> runs one user instruction: the instruction, padded with NOPs,
;; then <Trailer>'s jumps to <FellThrough> and <TakenBranch>.
;; Also: XQT (A2RM78, A2RM79)
RunArea = $3C

.endscope

.scope Arithmetic continued

;; The low byte of the 16-bit accumulator: the multiplier or dividend on entry, the product's low half or the quotient
;; on return.
;; Also: ACL (A2RM78, A2RM79)
Accumulator = $50

;; The high byte of <Accumulator>.
;; Also: ACH (A2RM79)
AccumulatorHigh = $51

;; The low byte of the extension: the product's high half, or the remainder.
;; Also: XTNDL (A2RM78, A2RM79)
Extension = $52

;; The high byte of <Extension>.
;; Also: XTNDH (A2RM79)
ExtensionHigh = $53

;; The low byte of the multiplicand or divisor.
;; Also: AUXL (A2RM78, A2RM79)
Operand = $54

;; The high byte of <Operand>.
;; Also: AUXH (A2RM79)
OperandHigh = $55

.endscope


MnemonicBits = $A0C0

;; The internal firmware's dispatcher, which runs the function whose number is in Y; both IIe models'
;; `CallFirmware` jump here.
;; Also: B_FUNC (IIEROM82, IIETRM85)
DispatchFunction = $C100

;; Slot 3's input entry in the internal firmware's 80-column code; `CompareSlot3Rom` compares its bytes.
;; Also: BASICIN (IIEROM82, IIETRM85)
BasicInput = $C305

;; The Enhanced IIe firmware's interrupt handler, which the Enhanced IIe's interrupt vector points to.
;;
;; Apple's listing calls it IRQ, a name left out of Also: because <Interrupt> has it.
;; Also: IRQHANDLER (UNKN)
HandleInterrupt = $C3FA

;; Where the Enhanced IIe firmware's interrupt code goes on once the Monitor has selected the interrupted slot's
;; $C800 ROM again.
;; Also: IRQRESTORE (UNKN), IRQFIX (IIETRM85)
RestoreInterruptedState = $C47C

;; The Enhanced IIe firmware's cassette header routine, which the Monitor's <Cassette::WriteHeader> stub calls.
;; Also: TAPEHEADR (UNKN), XHEADER (IIETRM85)
WriteCassetteHeader = $C567

;; The Enhanced IIe firmware's cassette write, which the Monitor's W command (<WriteCassette>) calls.
;; Also: WRITETAPE (UNKN), WRITE2 (IIETRM85)
WriteCassetteData = $C5AA

;; The Enhanced IIe firmware's cassette read, which the Monitor's R command (<ReadCassette>) calls.
;; Also: READTAPE (UNKN), XREAD (IIETRM85)
ReadCassetteData = $C5D1

;; The Enhanced IIe firmware's mini-assembler, which assembles each line read at its "!" prompt.
;; Also: MINILINE (UNKN), DOINST (IIETRM85)
AssembleLine = $CF9C

;; Releases the $C800 expansion ROM: reading or writing it deselects every slot's.
;; Also: CLRROM (A2RM79, IIEROM82, IIETRM85, IICREF84)
ExpansionRomOff = $CFFF

;; BASIC's cold start: Integer BASIC's or AppleSoft's, whichever the ROMs hold.
;; Also: BASIC (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
BasicColdStart = $E000

;; The warm start of the language in ROM, <BasicColdStart>'s second entry: it keeps the program in memory.
;; Also: BASIC2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
BasicWarmStart = $E003

;; The lo-res graphics routines, which share a row's base address calculation and their tails.
;;
;; The lo-res screen is text page one: each text line holds two rows of blocks, the even row in the low nibble of
;; each character and the odd row in the high nibble, so a block's color is a number from 0 to 15. <PlotColor> holds the
;; current color in both nibbles, and <LowResBase>/<LowResBaseHigh> the address of the line being drawn on.
.scope LowRes

;; Plots one lo-res block in the current color.
;;
;; At $F800.
;; In: A = the row (0-47), Y = the column (0-39), PlotColor = the color in both nibbles
;; Out: carry = clear, LowResBase/LowResBaseHigh = the base address of the row's text line, PlotMask = the row's nibble
;;     of a byte
;; Keeps: X, Y
;; Entry:
;;   SameRow = plots a block in the row the last <Plot> set up, at another column
;; Also: PLOT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84), F8ORG (IICREF84)
Plot = $F800

.endscope

.scope LowRes continued
.scope Plot

;; Stores the nibble mask for the row's half of each byte.
;; Also: RTMASK (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetMask = $F80C

;; Plots a block in the row the last <Plot> set up, at another column.
;;
;; At $F80E.
;; In: Y = the column (0-39), LowResBase/LowResBaseHigh = as <Plot> left them, PlotMask = as <Plot> left it,
;;   PlotColor = the color in both nibbles
;; Keeps: X, Y, carry
;; Also: PLOT1 (A2RM78, A2RM79, IIEROM82, IICREF84)
SameRow = $F80E

.endscope
.endscope

.scope LowRes continued

;; Draws a horizontal lo-res line in the current color.
;;
;; At $F819. A line whose right end is left of its start plots only the start.
;; In: A = the row (0-47), Y = the leftmost column, HorizontalLineEnd = the rightmost column, PlotColor = the color in
;;     both nibbles
;; Out: Y = HorizontalLineEnd (when it is right of the start), carry = set
;; Keeps: X
;; Also: HLINE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
HorizontalLine = $F819

.endscope

.scope LowRes continued
.scope HorizontalLine

;; Plots the next column, until the rightmost.
;; Also: HLINE1 (A2RM78, A2RM79, IIEROM82, IICREF84)
Loop = $F81C

.endscope
.endscope

.scope LowRes continued

;; The next row of <VerticalLine>'s line, which goes on into it; two bytes before its entry.
;;
;; In: A = the row just plotted, carry = clear
;; Also: VLINEZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextVerticalRow = $F826

;; Draws a vertical lo-res line in the current color.
;;
;; At $F828. A line whose bottom is above its top plots only the top.
;; In: A = the top row, Y = the column (0-39), VerticalLineEnd = the bottom row, PlotColor = the color in both nibbles
;; Out: A = VerticalLineEnd (when it is below the top), carry = set
;; Keeps: X, Y
;; Entry:
;;   Done = the return the lo-res lines share: <HorizontalLine> ends here too
;; Also: VLINE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
VerticalLine = $F828

.endscope

.scope LowRes continued
.scope VerticalLine

;; The return the lo-res lines share: <HorizontalLine> ends here too.
;; Also: RTS1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $F831

.endscope
.endscope

.scope LowRes continued

;; Clears the whole lo-res screen, all 48 rows, to black.
;;
;; At $F832.
;; Out: PlotColor = 0, VerticalLineEnd = 47, Y = $FF
;; Keeps: X
;; Also: CLRSCR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Clear = $F832

;; Clears the top 40 lo-res rows to black, leaving the mixed screen's four text lines.
;;
;; At $F836.
;; Out: PlotColor = 0, VerticalLineEnd = 39, Y = $FF
;; Keeps: X
;; Entry:
;;   Rows = clears rows 0 to Y to black, a column at a time; <Clear> enters here
;; Also: CLRTOP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ClearTop = $F836

.endscope

.scope LowRes continued
.scope ClearTop

;; Clears rows 0 to Y to black, a column at a time; <Clear> enters here.
;;
;; In: Y = the bottom row
;; Out: PlotColor = 0, VerticalLineEnd = the bottom row, Y = $FF
;; Keeps: X
;; Also: CLRSC2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Rows = $F838

;; Draws one column's line in black, from the right edge to the left.
;; Also: CLRSC3 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextColumn = $F83C

.endscope
.endscope

.scope LowRes continued

;; Computes the base address of a text line on page one, for the lo-res routines.
;;
;; At $F847. <Plot> and <ReadColor> pass the row's line, half the row. A line's address is $400, plus
;; $80 for an odd line, $100 for each pair of lines in a group of eight, and $28 for each group of eight.
;; In: A = the text line (0-23)
;; Out: LowResBase/LowResBaseHigh = the line's base address, A = <LowResBase>
;; Keeps: X, Y
;; Also: GBASCALC (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
RowAddress = $F847

.endscope

.scope LowRes continued
.scope RowAddress

;; Adds four times the third, which makes it times $28 with the eight already there; the odd line's $80 shifts out.
;; Also: GBCALC (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
StoreLow = $F856

.endscope
.endscope

.scope LowRes continued

;; Changes the lo-res color to the color number three higher, wrapping past 15 (so 15 becomes 2).
;;
;; At $F85F.
;; In: PlotColor = the color in both nibbles
;; Out: PlotColor = the next color in both nibbles, A = the same
;; Keeps: X, Y
;; Also: NXTCOL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextColor = $F85F

;; Sets the lo-res color.
;;
;; At $F864.
;; In: A = the color number (0-15; the high nibble is ignored)
;; Out: PlotColor = the color in both nibbles, A = the same
;; Keeps: X, Y
;; Also: SETCOL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetColor = $F864

;; Reads the color of one lo-res block.
;;
;; At $F871.
;; In: A = the row (0-47), Y = the column (0-39)
;; Out: A = the color number (0-15), LowResBase/LowResBaseHigh = the base address of the row's text line
;; Keeps: X, Y
;; Entry:
;;   Nibble = takes the high or low nibble of a byte; Monitor.asm's <Monitor:Disassembler::Decode> uses it too
;; Also: SCRN (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadColor = $F871

.endscope

.scope LowRes continued
.scope ReadColor

;; Takes the high or low nibble of a byte; Monitor.asm's <Monitor:Disassembler::Decode> uses it too.
;;
;; In: A = the byte, carry = set for the high nibble, clear for the low
;; Out: A = the nibble (0-15), zero = set when it is 0
;; Keeps: X, Y
;; Also: SCRN2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Nibble = $F879

;; Keeps the low nibble.
;; Also: RTMSKZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
LowNibble = $F87F

.endscope
.endscope

.scope Disassembler continued

;; Prints the address of the instruction at <ProgramCounter>/<ProgramCounterHigh>, then decodes its opcode.
;;
;; At $F882. It prints a Return, the address as "AAAA-" and three blanks, then falls into <Decode>.
;; In: ProgramCounter/ProgramCounterHigh = the instruction
;; Inherit: <Decode> Out
;; Also: INSDS1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintPcAndDecode = $F882

;; Decodes the opcode of the instruction at <ProgramCounter>/<ProgramCounterHigh>: its operand's length and format, and
;; its mnemonic.
;;
;; At $F88C, and $F88E with the opcode in A (<Decode::Opcode>). Every build looks up the mode and the format here.
;; The Apple II's Monitors, the original IIe's and the IIc's then compute the length and the mnemonic hash, leaving
;; X = the opcode's <GROUP_BITS>, or for an opcode in the IIc's `NewOpcodes` its index there; the Enhanced IIe hands the
;; opcode to the internal firmware, whose function $10 computes them, which frees $F8B7-$F8CF for `CompareSlot3Rom`.
;; In: X = 0, ProgramCounter/ProgramCounterHigh = the instruction
;; Out: A = the mnemonic's slot in <MnemonicsLeft> and <MnemonicsRight>, OperandLength = the operand's bytes (0-2),
;;   PlotMask = the operand format, Y = 0
;; Uses: X
;; Entry:
;;   Opcode = decodes the opcode in A; programs call it at $F88E (DOS's relocator, the Apple II's Integer BASIC
;;     mini-assembler and Programmer's Aid, and on the Enhanced IIe the firmware's mini-assembler)
Decode = $F88C

.endscope

.scope Disassembler continued
.scope Decode

;; Decodes the opcode in A. Programs call it at $F88E: DOS's relocator, the Apple II's Integer BASIC mini-assembler
;; and Programmer's Aid, and on the Enhanced IIe the firmware's mini-assembler.
;;
;; In: A = the opcode
;; Inherit: <Decode> Out
;; Also: INSDS2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Opcode = $F88E

;; Looks up the mode in <AddressingModes>, from opcode / 4 or the odd group's bits, with carry picking the nibble.
;; Also: IEVEN (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
LookUpMode = $F89B

;; An invalid opcode: the invalid mode, and the mnemonic "???".
;; Also: ERR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Invalid = $F8A5

;; Looks up the mode's operand format in <OperandFormats>, and, except on the Enhanced IIe, the operand's length
;; from it.
;; Also: GETFMT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Format = $F8A9

;; One step of the mnemonic hash: shifts out the next of the opcode's bits 0-2, until one is 1.
;; Also: MNNDX1 (A2RM78, A2RM79, IIEROM82, IICREF84)
HashStep = $F8BE

;; Shifts A right, setting <HASH_GROUP_BIT>, once for this step and each step left, then ends the hash.
;; Also: MNNDX2 (A2RM78, A2RM79, IIEROM82, IICREF84)
HashShift = $F8C2

;; Counts the steps down.
;; Also: MNNDX3 (A2RM78, A2RM79, IIEROM82, IICREF84)
HashNext = $F8C9

;; Returns.
;; Also: GOTONE (IICREF84)
Done = $F8CC

.endscope
.endscope

.scope Disassembler continued

;; Disassembles the instruction at <ProgramCounter>/<ProgramCounterHigh> and prints it.
;;
;; At $F8D0. It prints a Return, the address as "AAAA-", the instruction's bytes in hex, its mnemonic,
;; and its operand, with a branch's operand printed as the address it goes to.
;; In: ProgramCounter/ProgramCounterHigh = the instruction
;; Out: OperandLength = the operand's bytes (0-2)
;; Entry:
;;   Operand = prints the operand's bytes, the last first, or for a branch the address it goes to
;; Also: INSTDSP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintInstruction = $F8D0

.endscope

.scope Disassembler continued
.scope PrintInstruction

;; Prints one of the instruction's bytes, from Y = 0, and a blank.
;; Also: PRNTOP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextByte = $F8D4

;; Prints the blanks after a byte, or for a byte the instruction does not have, so the mnemonics line up.
;; Also: PRNTBL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PadBytes = $F8DB

;; Prints the mnemonic's next letter.
;; Also: PRMN1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextLetter = $F8F5

;; Shifts one bit of the packed mnemonic into A.
;; Also: PRMN2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ShiftLetter = $F8F9

;; Goes on to the operand's bytes at their position, or to the format's next character bit.
;; Also: PRADR1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextFormatBit = $F910

;; Prints the characters of the format's next bit, when it is set, from <FormatCharacter1> and <FormatCharacter2>.
;; Also: PRADR2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
FormatCharacter = $F914

;; Goes on to the next format position, until the last.
;; Also: PRADR3 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextCharacter = $F926

;; Steps down to the next operand byte and prints the one <PrintInstruction::Operand> loaded, or, when none is
;; left, goes on to the format's characters after the operand.
;; Also: PRADR4 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
OperandByte = $F92A

;; Prints the operand's bytes, the last first, or for a branch the address it goes to.
;;
;; The format has shifted left once for each position above the operand's by now, and only the relative mode's
;; is then as high as <RELATIVE_FORMAT> shifted as far.
;; Also: PRADR5 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Operand = $F930

;; Prints a branch's target: the address after the branch, plus the displacement in A, sign-extended.
;; Also: RELADR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
BranchTarget = $F938

.endscope
.endscope


;; Prints Y, then X, as four hex digits.
;;
;; At $F940.
;; In: Y = the high byte, X = the low byte
;; Keeps: X, Y
;; Also: PRNTYX (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintYX = $F940

;; Prints A, then X, as four hex digits.
;;
;; At $F941.
;; In: A = the high byte, X = the low byte
;; Keeps: X, Y
;; Also: PRNTAX (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintAX = $F941

;; Prints X as two hex digits.
;;
;; At $F944.
;; In: X = the byte
;; Keeps: X, Y
;; Also: PRNTX (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintX = $F944

;; Prints three blanks.
;;
;; At $F948.
;; Out: X = 0
;; Keeps: Y
;; Also: PRBLNK (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintThreeBlanks = $F948

;; Prints X blanks.
;;
;; At $F94A.
;; In: X = the count (1-255, or 0 for 256)
;; Out: X = 0, A = a blank as the output hook returns it (the screen's applies <InverseMask>, but on the IIc
;;   with its video firmware on)
;; Keeps: Y
;; Also: PRBL2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintBlanks = $F94A

.scope PrintBlanks

;; Prints a blank and counts it.
;; Also: PRBL3 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Print = $F94C

.endscope


;; Computes the address of the instruction after the one at <ProgramCounter>/<ProgramCounterHigh>.
;;
;; At $F953. <ProgramCounter>/<ProgramCounterHigh> are not changed.
;; In: OperandLength = the instruction's operand bytes, as <Disassembler::Decode> leaves it
;; Out: A = the address's low byte, Y = its high byte, X = OperandLength
;; Entry:
;;   AddLength = the same, adding the carry as given instead of one
;;   AddA = adds A, sign-extended, and the carry to <ProgramCounter>/<ProgramCounterHigh>, returning the sum without
;;     storing it
;; Also: PCADJ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextInstruction = $F953

.scope NextInstruction

;; The same, adding the carry as given instead of one.
;;
;; In: OperandLength = the instruction's operand bytes, carry = set to add one more
;; Out: A = the address's low byte, Y = its high byte, X = OperandLength
;; Also: PCADJ2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
AddLength = $F954

;; Adds A, sign-extended, and the carry to <ProgramCounter>/<ProgramCounterHigh>, returning the sum in A and Y
;; without storing it.
;;
;; In: A = the signed amount to add, carry = set to add one more
;; Out: A = the sum's low byte, Y = its high byte, X = the amount
;; Also: PCADJ3 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
AddA = $F956

;; Adds the low bytes, carrying into Y.
;; Also: PCADJ4 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
AddLow = $F95C

;; Returns.
;; Also: RTS2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $F961

.endscope

.scope Disassembler continued

;; Each opcode's addressing mode, two modes to a byte.
;;
;; <Disassembler::Decode> reads an even opcode's at opcode / 4, so each of the first 16 rows is the even columns of
;; one row of the opcode matrix. The odd opcodes, the ORA..SBC group, take their mode from bits 2-4 alone, from the
;; last row. Decode finds the opcodes ending in binary 11 invalid before it reads the table, and $89 too, but on
;; the IIc.
;; Also: FMT1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
AddressingModes = $F962

;; Each addressing mode's operand format: the characters to print around the operand, and its length.
;; Also: FMT2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
OperandFormats = $F9A6

.endscope


;; The first character of each operand format bit, in the order <Disassembler::PrintInstruction> counts the bits down.
;;
;; At $F9B4. Entry n is the character for format position n + 1: ",Y", ")", ",X", "#$", "($" and
;; "$" have these firsts; <FormatCharacter2> has the seconds.
;; Also: CHAR1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
FormatCharacter1 = $F9B4

;; The second character of each operand format bit, or 0 for none, in the order of <FormatCharacter1>.
;;
;; At $F9BA.
;; Also: CHAR2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
FormatCharacter2 = $F9BA

;; The packed mnemonics' high bytes, by slot.
;;
;; At $F9C0. Each mnemonic is three letters of five bits, counted from "?" (0) and "A" (2), in the top
;; 15 bits of its two bytes; <MnemonicsRight> holds the low bytes. <Disassembler::Decode>'s second hash gives the
;; slot:
;;
;; - slots 0-31: opcodes $x0 and $x8, at opcode / 8;
;; - slots 32-39: the other $x4 and $xC opcodes, at 32 + opcode / 32;
;; - slots 40-47: TXA, TXS, TAX, TSX, DEX, $DA, NOP and $FA, at 32 + opcode / 16;
;; - slots 48-55: the other $x2, $x6, $xA and $xE opcodes, at 48 + opcode / 32;
;; - slots 56-63: the odd opcodes, at 56 + opcode / 32.
;;
;; An invalid opcode gets slot 16, "???". On the IIc that is BRA, opcode $80, and an invalid opcode gets the slot of
;; "???" from `FindNewOpcode`, as the 65C02's instructions that the hash puts elsewhere get theirs.
;; Also: MNEML (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
MnemonicsLeft = $F9C0

;; The packed mnemonics' low bytes, by slot, as <MnemonicsLeft> describes.
;;
;; At $FA00.
;; Also: MNEMR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
MnemonicsRight = $FA00

.scope Stepper continued

;; Runs one instruction of the program at <ProgramCounter>/<ProgramCounterHigh> for the S and T commands, then shows the
;; registers.
;;
;; At $FA43. It disassembles the instruction (<Disassembler::PrintInstruction>), then runs it with the program's
;; registers from <SavedA>, <SavedX>, <SavedY> and <SavedStatus>. Most instructions are copied to
;; <Stepper::RunArea> and run there, followed by <Stepper::Trailer>: NOPs and a jump to <Stepper::FellThrough>, which
;; saves the registers again and moves <ProgramCounter>/<ProgramCounterHigh> past the instruction. A relative branch is
;; copied with a displacement of <TAKEN_DISPLACEMENT>, so that when it is taken it lands on the trailer's jump to
;; <Stepper::TakenBranch> instead, which applies the real displacement. JSR, RTS, JMP, JMP indirect and RTI would leave
;; the copy, so they are simulated (<Stepper::SimulateJsr>, <Stepper::SimulateRts>, <Stepper::SimulateJmp>,
;; <Stepper::SimulateRti>), and BRK stops in <ShowBreak>. Every other way ends at <Stepper::Finish>, which shows the
;; registers.
;;
;; The command line called it through <Commands::RunCommand>; its return address is moved to
;; <Stepper::ReturnAddress>/<Stepper::ReturnAddressHigh> while the instruction runs, so the instruction sees the
;; program's stack.
;; In: ProgramCounter/ProgramCounterHigh = the instruction to run
;; Out: ProgramCounter/ProgramCounterHigh = the next instruction to run
;; See: <Commands::Step>, <Commands::Trace>
;; Also: STEP (A2RM78, A2RM79)
RunInstruction = $FA43

.endscope

.scope Stepper continued
.scope RunInstruction

;; Copies <Stepper::Trailer> to <Stepper::RunArea> + 1 through + 8; the instruction overwrites the start of it.
;; Also: XQINIT (A2RM78, A2RM79)
FillTrailer = $FA4E

;; Copies the instruction to <Stepper::RunArea>, from its last byte (Y = <OperandLength>) down to its opcode.
;; Also: XQ1 (A2RM78)
CopyByte = $FA78

;; Stores a byte of the instruction; a branch enters with its displacement in A.
;; Also: XQ2 (A2RM78, A2RM79)
StoreByte = $FA7A

.endscope
.endscope


;; The interrupt and BRK entry: saves A in <SavedA>, then handles a BRK (<Break>) or goes to the program's
;; interrupt handler through <UserIrqVector>.
;;
;; At $FA40; in the Apple II Monitor, $FA86. The 6502's IRQ vector points here.
;; In: A = the interrupted program's A, the stack as the interrupt left it
;; Also: IRQ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Interrupt = $FA86

;; Handles BRK: saves A, X, Y, P and S (<SaveRegisters::ExceptA>), sets <ProgramCounter>/<ProgramCounterHigh> from the
;; return address on the stack, then jumps through <BreakVector>, normally to <ShowBreak>.
;;
;; At $FA4C; in the Apple II Monitor, $FA92. The return address a BRK pushes is two past the BRK, so that is
;; where they point. The Apple II Monitor has no <BreakVector>: it falls into <ShowBreak>.
;; In: SavedA = the program's A, or on the IIc A, the stack as the BRK left it
;; Out: SavedA..SavedStatus = the program's registers, SavedStackPointer = its S less 4 (its return address and the
;;   JSR's still on the stack), ProgramCounter/ProgramCounterHigh = the address after the BRK and its signature byte
;; Also: BREAK (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Break = $FA92

;; The default BRK handler: prints the address at <ProgramCounter>/<ProgramCounterHigh> (decoding its instruction
;; without printing it), shows the registers on the same line, and enters the Monitor.
;;
;; At $FA59, reached through <BreakVector>; in the Apple II Monitor, $FA9C, which <Break> falls into and
;; `Stepper::RunInstruction` jumps to when the instruction to run is a BRK.
;; In: ProgramCounter/ProgramCounterHigh = the address to show, SavedA..SavedStackPointer = the registers to show
;; Also: XBRK (A2RM78, A2RM79), OLDBRK (A2RM79, IIEROM82, IIETRM85, IICREF84)
ShowBreak = $FA9C

.scope Stepper continued

;; Simulates RTI for <Stepper::RunInstruction>: pulls the status, then the return address
;; (<Stepper::SimulateRts>).
;;
;; The carry is cleared so the address is used as it is, where RTS adds one.
;; Out: SavedStatus = the pulled status
;; Also: XRTI (A2RM78, A2RM79)
SimulateRti = $FAA5

;; Simulates RTS for <Stepper::RunInstruction>: pulls the return address into <ProgramCounter>/<ProgramCounterHigh> and
;; adds one.
;;
;; <Stepper::RunInstruction> enters with the carry set from its compare, which adds the one;
;; <Stepper::SimulateRti> enters with it clear.
;; In: carry = set to add one to the pulled address
;; Entry:
;;   SetPcHigh = sets <ProgramCounterHigh>, then moves the PC past the instruction (<Stepper::SimulateRts::AddLength>)
;;   AddLength = adds <OperandLength> and the carry to <ProgramCounter>/<ProgramCounterHigh>; <Stepper::FellThrough>
;;     enters here
;; Also: XRTS (A2RM78, A2RM79)
SimulateRts = $FAA9

.endscope

.scope Stepper continued
.scope SimulateRts

;; Sets <ProgramCounterHigh>, then moves the PC past the instruction (<Stepper::SimulateRts::AddLength>).
;; Also: PCINC2 (A2RM78, A2RM79)
SetPcHigh = $FAAD

;; Adds <OperandLength> and the carry to <ProgramCounter>/<ProgramCounterHigh>; <Stepper::FellThrough> enters here.
;; Also: PCINC3 (A2RM78, A2RM79)
AddLength = $FAAF

.endscope
.endscope

.scope Stepper continued

;; Simulates JSR for <Stepper::RunInstruction>: pushes the address of the JSR's last byte, as JSR does, then jumps
;; to its target (<Stepper::SimulateJmp>).
;; Also: XJSR (A2RM78, A2RM79)
SimulateJsr = $FAB9

;; Simulates JMP for <Stepper::RunInstruction>: loads <ProgramCounter>/<ProgramCounterHigh> from the instruction's
;; operand.
;;
;; JMP indirect enters at <Stepper::SimulateJmp::Indirect> with the carry set: the first pass loads the pointer, and the
;; second, from the start with Y = 1, loads the address it points to.
;; In: Y = the offset of the operand's high byte
;; Entry:
;;   Indirect = loads the operand at PC+Y-1 into <ProgramCounter>/<ProgramCounterHigh>, and with the carry set loads
;;     again from there
;;   SetPcLow = sets <ProgramCounter>, then loads again for JMP indirect, or ends the step
;; Also: XJMP (A2RM78, A2RM79)
SimulateJmp = $FAC4

.endscope

.scope Stepper continued
.scope SimulateJmp

;; Loads the operand at PC+Y-1 into <ProgramCounter>/<ProgramCounterHigh>, and with the carry set loads again from
;; there.
;; Also: XJMPAT (A2RM78, A2RM79)
Indirect = $FAC5

;; Sets <ProgramCounter>, then loads again for JMP indirect, or ends the step.
;; Also: NEWPCL (A2RM78, A2RM79)
SetPcLow = $FACD

.endscope
.endscope

.scope Stepper continued

;; Ends <Stepper::RunInstruction>: pushes back the command line's return address, then shows the registers
;; (<ShowRegisters>) and returns to the command line.
;; Also: RTNJMP (A2RM78)
Finish = $FAD1

.endscope


;; Prints a carriage return, then the registers saved by <SaveRegisters> as "A=xx X=xx Y=xx P=xx S=xx".
;;
;; At $FAD7. In the Apple II Monitor, `Stepper::Finish` falls into it at the end of a step.
;; In: SavedA..SavedStackPointer = the registers
;; Out: X = 0
;; Uses: A, Address3/Address3High
;; Entry:
;;   NoReturn = prints the registers without the carriage return first, at $FADA; <ShowBreak> calls it
;; Also: REGDSP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ShowRegisters = $FAD7

.scope ShowRegisters

;; Prints the registers without the carriage return first; <ShowBreak> calls it.
;; Also: RGDSP1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NoReturn = $FADA

;; Prints " r=xx" for one register; in page zero the saved byte's address wraps round to <SavedA>, <SavedX>,
;; <SavedY>, <SavedStatus> and <SavedStackPointer>.
;; Also: RDSP1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Next = $FAE4

.endscope

.scope Stepper continued

;; The end of a taken branch run by <Stepper::RunInstruction>: moves <ProgramCounter>/<ProgramCounterHigh> to the
;; branch's target.
;;
;; The copied branch lands on the trailer's jump to here in <Stepper::RunArea> when it is taken. The target is the
;; branch's address plus the real displacement plus 2, the branch's length.
;; Also: BRANCH (A2RM78, A2RM79)
TakenBranch = $FAFD

;; The end of an instruction run by <Stepper::RunInstruction> that did not branch: saves the registers and moves
;; <ProgramCounter>/<ProgramCounterHigh> past the instruction (<Stepper::SimulateRts::AddLength>).
;; Also: NBRNCH (A2RM78, A2RM79)
FellThrough = $FB0B

;; What <Stepper::RunInstruction> puts after the instruction it copies to <Stepper::RunArea>: two NOPs, then a jump to
;; <Stepper::FellThrough> for an instruction that falls through and one to <Stepper::TakenBranch> for a taken
;; branch.
;;
;; The instruction overwrites as many of the NOPs as it has operand bytes.
;; Also: INITBL (A2RM78, A2RM79)
Trailer = $FB11

.endscope


;; The register names <ShowRegisters> prints, "AXYPS", in the order it shows them.
;;
;; At $FB19. Apple's listing of the Apple II Monitor gives the table no name.
;; Also: RTBL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
RegisterNames = $FB19

;; Reads a game paddle: counts while its timer runs.
;;
;; At $FB1E. The count stops at 255.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Keeps: X, carry
;; Also: PREAD (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadPaddle = $FB1E

.scope ReadPaddle

;; Counts while the paddle's timer runs.
;; Also: PREAD2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Count = $FB25

;; Returns.
;; Also: RTS2D (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $FB2E

.endscope


;; Sets text mode with a full window, and the lo-res and page-one switches for later graphics; clears SavedStatus.
;;
;; At $FB2F.
;; Out: SavedStatus = 0
;; Also: INIT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
InitDisplay = $FB2F

;; Sets text mode with a full window.
;;
;; At $FB39.
;; Also: SETTXT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetText = $FB39

;; Sets mixed lo-res graphics with four text lines, and clears the graphics area.
;;
;; At $FB40. The text window is the four lines below the graphics.
;; Also: SETGR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetGraphics = $FB40

;; Sets the text window from line A down: WindowTop = A, WindowLeft = 0, and the width and bottom for the current
;; display, and the cursor on the bottom line.
;;
;; At $FB4B. On the IIe the internal firmware does it all. On the IIc the firmware sets the window, and the Monitor
;; moves the cursor. The Apple II's Monitors set the 40-column width here themselves, then WindowBottom = 24, and move
;; the cursor (<VerticalTabTo>).
;; In: A = the window's top line
;; Out: WindowTop = A, WindowLeft = 0, WindowWidth = the display's width, WindowBottom = 24, CV = the bottom line
;; Also: SETWND (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetWindow = $FB4B

;; Moves the cursor to a line.
;;
;; At $FB5B.
;; In: A = the line, 0-23
;; Out: CV = A, TextBase/TextBaseHigh = its base address (<VerticalTab>)
;; Also: TABV (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
VerticalTabTo = $FB5B

.scope Arithmetic continued

;; Multiplies two signed 16-bit numbers, <Arithmetic::Operand>/<Arithmetic::OperandHigh> times
;; <Arithmetic::Accumulator>/<Arithmetic::AccumulatorHigh>.
;;
;; At $FB60. It makes both numbers positive (<Arithmetic::MakePositive>), which leaves the product's sign in
;; bit 0 of <Arithmetic::SignCount> for the caller to apply, then multiplies them (<Arithmetic::Multiply>).
;; In: Accumulator/AccumulatorHigh = a number, Operand/OperandHigh = the other,
;;   Extension/ExtensionHigh = a number added to the product (usually 0)
;; Out: Accumulator/AccumulatorHigh = the product's low 16 bits, Extension/ExtensionHigh = its high 16 bits,
;;   SignCount = bit 0 set for a negative product
;; Uses: A, X, Y
;; See: <Arithmetic::SignedDivide>
;; Also: MULPM (A2RM78, A2RM79)
SignedMultiply = $FB60

;; Multiplies two unsigned 16-bit numbers, <Arithmetic::Operand>/<Arithmetic::OperandHigh> times
;; <Arithmetic::Accumulator>/<Arithmetic::AccumulatorHigh>, and adds
;; <Arithmetic::Extension>/<Arithmetic::ExtensionHigh>.
;;
;; At $FB63. Each of its 16 passes adds the multiplicand to the extension when the multiplier's low bit is set,
;; then shifts the 32 bits of extension and multiplier right one, the add's carry coming in at the top.
;; In: Accumulator/AccumulatorHigh = a number, Operand/OperandHigh = the other,
;;   Extension/ExtensionHigh = a number added to the product (usually 0)
;; Out: Accumulator/AccumulatorHigh = the product's low 16 bits, Extension/ExtensionHigh = its high 16 bits,
;;   X = $FF, Y = 0
;; Uses: A
;; Also: MUL (A2RM78, A2RM79)
Multiply = $FB63

.endscope

.scope Arithmetic continued
.scope Multiply

;; One pass: adds the multiplicand when the multiplier's low bit is set.
;; Also: MUL2 (A2RM78, A2RM79)
NextBit = $FB65

;; Adds a byte of <Operand>/<OperandHigh> to <Extension>/<ExtensionHigh>; in page zero <Extension> + 2,X wraps
;; round to <Extension>.
;; Also: MUL3 (A2RM78, A2RM79)
AddByte = $FB6D

;; Shifts the 32-bit result right, the carry coming in at the top.
;; Also: MUL4 (A2RM78, A2RM79)
Shift = $FB76

;; Shifts a byte: <ExtensionHigh>, <Extension>, <AccumulatorHigh>, then <Accumulator>.
;; Also: MUL5 (A2RM78, A2RM79)
ShiftByte = $FB78

.endscope
.endscope

.scope Arithmetic continued

;; Divides two signed 16-bit numbers, <Arithmetic::Accumulator>/<Arithmetic::AccumulatorHigh> by
;; <Arithmetic::Operand>/<Arithmetic::OperandHigh>.
;;
;; At $FB81. It makes both numbers positive (<Arithmetic::MakePositive>), which leaves the quotient's sign in
;; bit 0 of <Arithmetic::SignCount> for the caller to apply, then divides them (<Arithmetic::Divide>).
;; In: Accumulator/AccumulatorHigh = the dividend, Operand/OperandHigh = the divisor, Extension/ExtensionHigh = 0
;; Out: Accumulator/AccumulatorHigh = the quotient, Extension/ExtensionHigh = the remainder,
;;   SignCount = bit 0 set for a negative quotient
;; Uses: A, X, Y
;; See: <Arithmetic::SignedMultiply>
;; Also: DIVPM (A2RM78, A2RM79)
SignedDivide = $FB81

;; Divides the unsigned 32-bit number in <Arithmetic::Extension>/<Arithmetic::ExtensionHigh> (high) and
;; <Arithmetic::Accumulator>/<Arithmetic::AccumulatorHigh> (low) by <Arithmetic::Operand>/<Arithmetic::OperandHigh>.
;;
;; At $FB84. Each of its 16 passes shifts the 32 bits left one and, when the top half is at least the divisor,
;; subtracts it there and sets the quotient bit at the bottom. The quotient fits in 16 bits when the high half
;; starts below the divisor, as it does when it is 0.
;; In: Accumulator/AccumulatorHigh = the dividend's low half, Extension/ExtensionHigh = its high half (usually 0),
;;   Operand/OperandHigh = the divisor
;; Out: Accumulator/AccumulatorHigh = the quotient, Extension/ExtensionHigh = the remainder, Y = 0
;; Uses: A, X
;; Also: DIV (A2RM78)
Divide = $FB84

.endscope

.scope Arithmetic continued
.scope Divide

;; One pass: shifts the 32 bits left, then subtracts the divisor from the top half if it fits.
;; Also: DIV2 (A2RM78, A2RM79)
NextBit = $FB86

;; Counts the passes; when the divisor did not fit, the quotient bit stays 0.
;; Also: DIV3 (A2RM78, A2RM79)
Count = $FBA0

.endscope
.endscope

.scope Arithmetic continued

;; Makes <Arithmetic::Operand>/<Arithmetic::OperandHigh> and <Arithmetic::Accumulator>/<Arithmetic::AccumulatorHigh>
;; positive for <Arithmetic::SignedMultiply> and <Arithmetic::SignedDivide>, counting the numbers it negates in
;; <Arithmetic::SignCount>.
;;
;; <Arithmetic::MakePositive::Number> negates the 16-bit number at page zero X when it is negative, and
;; <Arithmetic::MakePositive::Negate> negates it whatever its sign; both need Y = 0. Bit 0 of the count ends set
;; when exactly one number was negative.
;; Out: SignCount = the count of negated numbers, Y = 0
;; Uses: A, X
;; Also: MD1 (A2RM78, A2RM79)
MakePositive = $FBA4

.endscope

.scope Arithmetic continued
.scope MakePositive

;; Negates the number at X, X+1 in page zero if it is negative; needs Y = 0.
;; Also: MD2 (A2RM78, A2RM79)
Number = $FBAF

;; Negates the number at X, X+1 (with Y = 0 and the carry set): 0 minus it, low byte first, and counts it in
;; <Arithmetic::SignCount>.
;; Also: MD3 (A2RM78)
Negate = $FBB4

;; Returns.
;; Also: MDRTS (A2RM78)
Done = $FBC0

.endscope
.endscope


;; Computes a text line's base address on page one.
;;
;; At $FBC1.
;; In: A = the line, 0-23
;; Out: TextBase/TextBaseHigh = the line's address, A = its low byte, carry = clear
;; Keeps: X, Y
;; Also: BASCALC (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
BaseAddress = $FBC1

.scope BaseAddress

;; Stores the low byte and multiplies its third by five.
;; Also: BASCLC2 (A2RM79, IIEROM82, IIETRM85, IICREF84)
StoreLow = $FBD0

.endscope


;; Rings the bell when A is Control-G: about 0.1 seconds at about 1 kHz.
;;
;; At $FBD9. <ScreenOutDirect> sends here every control character it does not perform itself; all but Control-G
;; are ignored.
;; In: A = the character
;; Keeps: X
;; Also: BELL1 (A2RM78, A2RM79, IIEROM82, IIETRM85), CHKBELL (IICREF84)
RingBell = $FBD9

.scope RingBell

;; Toggles the speaker once.
;; Also: BELL2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Cycle = $FBE4

;; Also: RTS2B (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $FBEF

.endscope


;; Stores a character at the cursor, then moves the cursor right.
;;
;; At $FBF0.
;; In: A = the character, as the screen shows it
;; Also: STORADV (A2RM79, IIEROM82, IIETRM85, IICREF84)
StoreAndAdvance = $FBF0

;; Moves the cursor right; at the window's right edge, starts a new line.
;;
;; At $FBF4.
;; Entry:
;;   Done = the return that <Backspace>, on the Enhanced IIe and the IIc <CursorUp>, and on the Enhanced IIe
;;     `Escape::Command` share
;; Also: ADVANCE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
AdvanceCursor = $FBF4

.scope AdvanceCursor

;; The return that <Backspace>, on the Enhanced IIe and the IIc <CursorUp>, and on the Enhanced IIe
;; `Escape::Command` share.
;; Also: RTS3 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $FBFC

.endscope


;; Prints a character at the cursor, or performs Return, line feed, backspace or the bell.
;;
;; At $FBFD. Characters below $80 are stored as they are (inverse and flashing); other control characters
;; go to <RingBell>, which ignores all but Control-G.
;; In: A = the character
;; Also: VIDOUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ScreenOutDirect = $FBFD

;; Moves the cursor left; at the window's left edge, to the end of the line above.
;;
;; At $FC10.
;; Also: BS (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Backspace = $FC10

;; Moves the cursor up a line unless it is on the window's top line.
;;
;; At $FC1A.
;; Also: UP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84), CURSUP (A2RM78)
CursorUp = $FC1A

;; Sets <TextBase>/<TextBaseHigh> for the cursor's line, <CV>.
;;
;; At $FC22.
;; Also: VTAB (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
VerticalTab = $FC22

;; Sets <TextBase>/<TextBaseHigh> for a line, offset by the window's left edge.
;;
;; At $FC24.
;; In: A = the line
;; Out: TextBase/TextBaseHigh = the line's address plus the window's left edge, A = its low byte
;; Keeps: X, Y
;; Entry:
;;   Done = the return that <CursorUp> and `Escape::Command` share
;; Also: VTABZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetLineBase = $FC24

.scope SetLineBase

;; The return that <CursorUp> and `Escape::Command` share.
;; Also: RTS4 (A2RM78, A2RM79, IIEROM82, IICREF84)
Done = $FC2B

.endscope

;; Escape mode: the keys typed after the Escape key, which move the cursor and clear the screen.
.scope Escape

;; Performs an escape command: @ clears the window (<Home>), A, B, C and D move the cursor right, left, down
;; and up, E clears to the end of the line and F to the end of the window. Other keys do nothing.
;;
;; At $FC2C.
;; In: A = the key, carry = set
;; Also: ESC1 (A2RM78, IIEROM82, IIETRM85)
Command = $FC2C

.endscope


;; Clears from the cursor to the end of the window, a line at a time, then sets <TextBase>/<TextBaseHigh> for the
;; cursor's line again.
;;
;; At $FC42.
;; Keeps: X
;; Entry:
;;   NextLine = clears line A from column Y, then the lines below it from column 0; <Home> enters here
;; Also: CLREOP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ClearToEndOfWindow = $FC42

.scope ClearToEndOfWindow

;; Clears line A from column Y, then the lines below it from column 0; <Home> enters here.
;; In: A = the line, Y = the column
;; Also: CLEOP1 (A2RM78, A2RM79, IICREF84)
NextLine = $FC46

.endscope


;; Clears the window and puts the cursor at its top left.
;;
;; At $FC58.
;; Keeps: X
;; Also: HOME (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Home = $FC58

;; Moves the cursor to the start of the next line.
;;
;; At $FC62.
;; Also: CR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
CarriageReturn = $FC62

;; Moves the cursor down a line, scrolling the window at its bottom.
;;
;; At $FC66.
;; Also: LF (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
LineFeed = $FC66

;; Scrolls the text window up one line and clears the bottom line.
;;
;; At $FC70. From the window's top line down, each line gets a copy of the one below it, from the window's right edge to
;; its left; then the bottom line is cleared and <TextBase>/<TextBaseHigh> set for the cursor's line again.
;; Keeps: X
;; Also: SCROLL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Scroll = $FC70

.scope Scroll

;; The line just read becomes the one to fill, and the next line down the one to read.
;; Also: SCRL1 (A2RM78, A2RM79)
NextLine = $FC76

;; Copies a character up a line.
;; Also: SCRL2 (A2RM78, A2RM79)
CopyCharacter = $FC8C

;; Clears the bottom line, which <TextBase>/<TextBaseHigh> still hold.
;; Also: SCRL3 (A2RM78, A2RM79)
ClearBottom = $FC95

.endscope


;; Clears from the cursor to the end of the line.
;;
;; At $FC9C.
;; Out: carry = set
;; Keeps: X
;; Also: CLREOL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ClearToEndOfLine = $FC9C

;; Clears a line from a column to the window's right edge.
;;
;; At $FC9E.
;; In: Y = the column, TextBase/TextBaseHigh = the line
;; Out: carry = set
;; Keeps: X
;; Also: CLREOLZ (IIEROM82, IIETRM85), CLEOLZ (A2RM78, A2RM79, IICREF84)
ClearLineFrom = $FC9E

.scope ClearLineFrom

;; Stores one blank.
;; Also: CLEOL2 (A2RM78, A2RM79)
Loop = $FCA0

.endscope


;; Waits about (26 + 27A + 5A^2) / 2 microseconds.
;;
;; At $FCA8.
;; In: A = the count, 1-255, or 0 for 256
;; Out: A = 0, carry = set
;; Keeps: X, Y
;; Also: WAIT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Delay = $FCA8

.scope Delay

;; Counts A down once for each time the inner loop runs.
;; Also: WAIT2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Outer = $FCA9

;; Counts down from the outer count.
;; Also: WAIT3 (A2RM78, IIEROM82, IIETRM85, IICREF84)
Inner = $FCAA

;; Also: RTS6 (IICREF84)
Done = $FCB3

.endscope


;; Steps <Address4>/<Address4High> as well as A1, for the commands that copy or compare one range with another.
;;
;; At $FCB4.
;; Out: carry = set when A1 was at or past A2, the range finished
;; Keeps: X, Y
;; Also: NXTA4 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextInRangeAndTarget = $FCB4

;; Compares <Address1>/<Address1High> with <Address2>/<Address2High>, then steps A1.
;;
;; At $FCBA.
;; Out: carry = set when A1 was at or past A2, the range finished
;; Keeps: X, Y
;; Also: NXTA1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextInRange = $FCBA

.scope NextInRange

;; Also: RTS4B (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $FCC8

.endscope

.scope Cassette continued

;; Writes a cassette header tone, then the sync bit.
;;
;; At $FCC9.
;; In: A = the tone's length in rounds of 256 half cycles: A + 1 rounds with carry set, A rounds with carry clear but
;;   one for A = 0 or 1, X = the first round's half cycles (0 for 256)
;; Also: HEADR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
WriteHeader = $FCC9

;; Writes a bit as two half cycles.
;;
;; At $FCD6.
;; In: carry = the bit, Y = the first half cycle's count
;; Out: Y = <NEXT_HALF_CYCLE_DELAY>, X = two less, zero = X reached 0
;; Keeps: A, carry
;; Also: WRBIT (A2RM78, A2RM79, IIEROM82)
WriteBit = $FCD6

;; Waits a half cycle, longer for a 1, then toggles the cassette output.
;;
;; At $FCDB.
;; In: carry = the bit, Y = the count
;; Out: Y = <NEXT_HALF_CYCLE_DELAY>, X = one less, zero = X reached 0
;; Keeps: A, carry
;; Also: ZERDLY (A2RM78, A2RM79, IIEROM82)
WriteHalfCycle = $FCDB

.endscope

.scope Cassette continued
.scope WriteHalfCycle

;; The extra wait for a 1.
;; Also: ONEDLY (A2RM78, A2RM79, IIEROM82)
OneDelay = $FCE2

;; Toggles the output by reading <CassetteOut>, and counts the half cycle in X.
;; Also: WRTAPE (A2RM78, A2RM79, IIEROM82)
Toggle = $FCE5

.endscope
.endscope

.scope Cassette continued

;; Reads a byte from the cassette, high bit first.
;;
;; At $FCEC.
;; In: Y = the first bit's starting count
;; Out: A = the byte, X = 0
;; Also: RDBYTE (A2RM78, A2RM79, IIEROM82)
ReadByte = $FCEC

.endscope

.scope Cassette continued
.scope ReadByte

;; Reads a bit and shifts it in.
;; Also: RDBYT2 (A2RM78, A2RM79, IIEROM82)
NextBit = $FCEE

.endscope
.endscope

.scope Cassette continued

;; Reads a bit by timing two transitions of the cassette input.
;;
;; At $FCFA. <LastLevel> holds the input's last level.
;; In: Y = the starting count
;; Out: carry = the bit: set for a 1, whose half cycles count Y down past 0
;; Keeps: X
;; Also: RD2BIT (A2RM78, A2RM79, IIEROM82)
ReadBit = $FCFA

;; Waits for the next transition of the cassette input, counting Y down meanwhile.
;;
;; At $FCFD.
;; In: Y = the count so far
;; Out: Y = the count, carry = set when it is <READ_ONE_THRESHOLD> or above
;; Keeps: X
;; Also: RDBIT (A2RM78, A2RM79, IIEROM82)
ReadHalfCycle = $FCFD

.endscope


;; Reads a key through the input hook, <InputHook>, with the cursor shown.
;;
;; At $FD0C. On the Apple II's Monitors and the original IIe the cursor is the character under it, flashing, and
;; the input routine puts the character back; on the Enhanced IIe the internal firmware shows the cursor, for 40 or
;; 80 columns.
;; Out: A = the key, with its high bit set
;; Also: RDKEY (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadKey = $FD0C

.scope ReadKey

;; Reads the key through the input hook.
;; Also: RDKEYHOOK (UNKN)
Hook = $FD18

.endscope


;; The keyboard's input routine, the input hook's default: waits for a key, then puts back the character the
;; cursor covered and clears the strobe.
;;
;; At $FD1B. <RandomSeed>/<RandomSeedHigh> count up while it waits, for programs to seed random numbers from.
;; In: A = the character under the cursor, Y = <CursorColumn>
;; Out: A = the key, with its high bit set
;; Keeps: X, Y
;; Also: KEYIN (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
KeyboardIn = $FD1B

.scope KeyboardIn

;; Waits until a key is typed.
;; Also: KEYIN2 (A2RM78, A2RM79)
Check = $FD21

.endscope

.scope Escape continued

;; Escape mode: reads and performs escape commands, then reads the next character.
;;
;; At $FD2F. The Apple II Monitor performs one command and leaves escape mode; the others stay in it while
;; the keys are I, J, K and M. The IIe's read the key through `Escape::ReadEscapeKey`, which takes lowercase and
;; the arrow keys.
;; Also: ESC (A2RM78, A2RM79, IIEROM82, IIETRM85)
Sequence = $FD2F

.endscope


;; Reads a character, performing escape sequences (cursor moves) instead of returning them.
;;
;; At $FD35. On the Enhanced IIe it reads with the 80-column firmware taking escape sequences
;; (`Escape::ReadKeyAllowEscape`).
;; Out: A = the character
;; Also: RDCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadCharacter = $FD35

;; The parts of <GetLine> that handle a character once it is in the buffer: echoing it, its editing keys,
;; and cancelling the line.
.scope LineInput

;; Echoes a character typed into the line, other than Return, then performs the backspace key and Control-X, and
;; rings the bell near the buffer's end.
;;
;; At $FD3D; on the Enhanced IIe, $FD47, after `PickUnderCursor`; on the IIc, $FD4D. The Apple II's Monitors echo in
;; normal video, whatever <InverseMask> holds, and restore it; the original IIe keeps the save and restore but echoes
;; with <InverseMask> as it is; the Enhanced IIe echoes the character it is given, in A, and leaves <InverseMask> alone,
;; and the IIc does so through its firmware (`EchoCharacter`). The 256th character cancels the line.
;; In: X = the character's position in <InputBuffer>, A = the character
;; Also: NOTCR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Echo = $FD3D

.endscope

.scope LineInput continued
.scope Echo

;; Goes on with the next position; past the buffer's end, falls into <Cancel>.
;; Also: NOTCR1 (A2RM79, IIETRM85, IICREF84)
Next = $FD5F

.endscope
.endscope

.scope LineInput continued

;; Cancels the input line: prints a backslash and starts again on a new line.
;;
;; At $FD62.
;; Also: CANCEL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Cancel = $FD62

.endscope


;; Prints a Return, then reads a line as <GetLine> does.
;;
;; At $FD67.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Also: GETLNZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
GetLineAfterReturn = $FD67

;; Reads a line into <InputBuffer> after printing the prompt character in <PromptCharacter>.
;;
;; At $FD6A. Backspace deletes a character, Control-X cancels the line, and the right arrow (Control-U) takes
;; the character under the cursor; on the Enhanced IIe, in 80 columns, the internal firmware gets it
;; (`LineInput::PickUnderCursor`), and on the IIc, with its video firmware on, the input hook's routine does
;; (`CheckControlU`). The Apple II's Monitors store lowercase letters as capitals; the IIe's and the IIc's keep them.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Entry:
;;   NoPrompt = reads a line without printing the prompt
;;   TakeBack = takes back a character; at the line's start, starts the line again
;;   NextCharacter = reads the next character; Control-U takes the one under the cursor
;; Also: GETLN (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
GetLine = $FD6A

.scope GetLine

;; Reads a line without printing the prompt.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Also: GETLN1 (A2RM79, IIETRM85, IICREF84)
NoPrompt = $FD6F

;; Takes back a character; at the line's start, starts the line again. <LineInput::Echo> enters here.
;; Also: BCKSPC (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
TakeBack = $FD71

;; Reads the next character; Control-U takes the one under the cursor.
;; Also: NXTCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextCharacter = $FD75

;; On the Apple II's Monitors, makes a lowercase letter a capital: everything from the character before "a" up
;; has bit 5 cleared. The original IIe's mask keeps it.
;; Also: CAPTST (A2RM78, A2RM79, IIEROM82)
Uppercase = $FD7E

;; Stores the character in the line, and echoes it unless it is a Return.
;; Also: ADDINP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Store = $FD84

.endscope


;; Clears the rest of the line, then prints a Return.
;;
;; At $FD8B.
;; Also: CROUT1 (A2RM79, IIETRM85, IICREF84)
ClearAndPrintReturn = $FD8B

;; Prints a Return.
;;
;; At $FD8E.
;; Also: CROUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintReturn = $FD8E

;; Prints a Return, then <Address1>/<Address1High> as "AAAA-".
;;
;; At $FD92.
;; Out: Y = 0, when the output hook keeps Y as the screen's does
;; Entry:
;;   YX = prints a Return, then Y and X as "YYXX-"
;; Also: PRA1 (A2RM78, A2RM79, IIEROM82, IICREF84)
PrintAddress = $FD92

.scope PrintAddress

;; Prints a Return, then Y and X as "YYXX-".
;; In: Y = the high byte, X = the low byte
;; Out: Y = 0, when the output hook keeps Y as the screen's does
;; Also: PRYX2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
YX = $FD96

.endscope

.scope Commands continued

;; Examines memory from A1 to the end of its line of 8 bytes: a carriage return alone after another command.
;; In: Address1/Address1High = the first address, Y = 0
;; Out: Address1/Address1High = the address after the last byte shown
;; Entry:
;;   Range = examines memory from A1 to A2, 8 bytes a line: a carriage return, "AAAA-" and the bytes, each after a blank
;; Also: XAM8 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ExamineLine = $FDA3

.endscope

.scope Commands continued
.scope ExamineLine

;; Starts a new line, printing its address, when A1 is at a multiple of 8.
;; Also: MOD8CHK (A2RM79, IIEROM82, IIETRM85, IICREF84)
CheckLineStart = $FDAD

;; Examines memory from A1 to A2, 8 bytes a line: a carriage return, "AAAA-" and the bytes, each after a blank.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Y = 0
;; Out: Address1/Address1High = the address after A2
;; Also: XAM (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Range = $FDB3

;; Prints the byte at A1 as " xx", then steps A1 to the next until it passes A2.
;; Also: DATAOUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintByte = $FDB6

;; The return when A1 has passed A2.
;; Also: RTS4C (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $FDC5

.endscope
.endscope

.scope Commands continued

;; The ".", "+" and "-" commands, run by the number after them: "." examines A1 to A2, and "+" and "-" print
;; <Address1> plus or minus <Address2> as "=xx".
;;
;; <Commands::Blank> comes here when a blank or carriage return ends the number, and the waiting command is not ":". A
;; number with no command waiting comes here too, and with A1 = A2 shows its one byte.
;; In: A = the waiting command, or 0 for none, Address1/Address1High = the first number, Address2/Address2High = the
;;     second, Y = 0
;; Also: XAMPM (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ExamineOrCalculate = $FDC6

.endscope

.scope Commands continued
.scope ExamineOrCalculate

;; Adds <Address1> to <Address2>, or to its complement for "-", and prints "=" and the result.
;; Also: ADD (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Add = $FDD1

.endscope
.endscope


;; Prints a byte as two hexadecimal digits.
;;
;; At $FDDA.
;; In: A = the byte
;; Also: PRBYTE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintHexByte = $FDDA

;; Prints the low nibble of A as a hexadecimal digit.
;;
;; At $FDE3.
;; In: A = the nibble, in bits 0-3
;; Entry:
;;   Unmasked = prints A, 0 to 15, as a hexadecimal digit
;; Also: PRHEX (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintHexDigit = $FDE3

.scope PrintHexDigit

;; Prints A, 0 to 15, as a hexadecimal digit.
;; In: A = the digit, 0 to 15
;; Also: PRHEXZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Unmasked = $FDE5

.endscope


;; Prints a character through the output hook, <OutputHook>/<OutputHookHigh>: on the screen through <ScreenOut>, or to
;; the routine a program or `PR#` set.
;;
;; At $FDED.
;; In: A = the character, with its high bit set
;; Also: COUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
CharacterOut = $FDED

;; The screen's output routine, the output hook's default: prints a character, applying <InverseMask> to a printable
;; one.
;;
;; At $FDF0. A character below $A0, a control character, is printed as it is.
;; In: A = the character, with its high bit set
;; Out: A = the character, with <InverseMask> applied when printable, unless the IIc's video firmware is on
;; Keeps: Y
;; Also: COUT1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ScreenOut = $FDF0

;; Prints a character on the screen as it is, without <InverseMask>.
;;
;; At $FDF6. The Apple II Monitor prints with <ScreenOutDirect at ScreenOutDirect>; the others with
;; `ScreenOutPausing`, which adds the Control-S pause. With the IIc's video firmware on, the mask still applies, as the
;; firmware stores the character.
;; In: A = the character, with its high bit set
;; Keeps: A, Y
;; Also: COUTZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ScreenOutNoInverse = $FDF6

.scope Commands continued

;; A carriage return: alone on its line, examines the next line of 8 bytes; otherwise ends a number as a blank does.
;;
;; $FE00 in every build, which Integer `BASIC` calls. <Commands::Return> calls it. A carriage return is alone when
;; it is the line's first character, so that <CommandPosition>, the index after it, counts down to 0.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: BL1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ExamineNextOrBlank = $FE00

;; A blank, or a carriage return through <Commands::ExamineNextOrBlank>: runs the waiting command with the number
;; before it.
;;
;; After ":" it stores the number's low byte at A3 and keeps ":" waiting, so each number after it is stored in
;; the next byte. Any other waiting command, or none, goes to <Commands::ExamineOrCalculate>. With no number
;; before it, the waiting command stays waiting.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: BLANK (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Blank = $FE04

.endscope

.scope Commands continued
.scope Blank

;; Stores <Address2> at <Address3> and steps <Address3> to the next byte, keeping ":" waiting.
;; In: A = ":", Address2 = the byte, Address3/Address3High = where, Y = 0
;; Also: STOR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Store = $FE0B

;; The return.
;; Also: RTS5 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $FE17

.endscope
.endscope

.scope Commands continued

;; ".", ":", "+" and "-": waits for the next number, setting <CommandMode> to the command character.
;;
;; Its rts, at $FE1F, is one the Disk 3.5 firmware calls as a routine that does nothing on the IIe.
;; Entry:
;;   FromA = sets <CommandMode> to A
;; Also: SETMODE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetMode = $FE18

.endscope

.scope Commands continued
.scope SetMode

;; Sets <CommandMode> to A.
;; In: A = the command, or 0 for none
;; Also: SETMDZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
FromA = $FE1D

.endscope
.endscope

.scope Commands continued

;; "<": sets the destination of the next command, A4 and A5, to the number before it, A2.
;;
;; M and V take their destination from A4, and the Enhanced IIe's S its value.
;; Also: LT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Destination = $FE20

.endscope

.scope Commands continued
.scope Destination

;; Copies X + 1 bytes of <Address2> to <Address4> and <Address5>.
;; In: X = the index of the last byte, 1 for both
;; Out: X = $FF
;; Also: LT2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Copy = $FE22

.endscope
.endscope


;; M: copies the bytes from A1 to A2 to A4 on.
;;
;; At $FE2C. It copies upward a byte at a time, so a destination inside the source and above its
;; start repeats the source's first bytes: 301<300.3FEM fills $301-$3FF with the byte at $300.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, Y = 0
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the last copied
;; Also: MOVE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
MoveMemory = $FE2C

;; V: compares the bytes from A1 to A2 with those from A4 on, printing each difference as "AAAA-xx (yy)".
;;
;; At $FE36. AAAA is the address in A1's range, xx its byte and yy the byte at A4.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the other
;;     range, Y = 0
;; Out: Address1/Address1High = the address after A2
;; Also: VFY (A2RM78, A2RM79, IIEROM82, IIETRM85), VERIFY (IICREF84)
VerifyMemory = $FE36

.scope VerifyMemory

;; The test for the end of the range.
;; Also: VFYOK (A2RM78, IIEROM82, IIETRM85, IICREF84)
Continue = $FE5B

.endscope


;; L: disassembles 20 instructions, from A1 when the command gave an address, or else from PC.
;;
;; At $FE5E.
;; In: X = 1 when the command gave an address, 0 when not, Address1/Address1High = the address
;; Out: ProgramCounter/ProgramCounterHigh = the address after the last instruction
;; Also: LIST (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ListInstructions = $FE5E

.scope ListInstructions

;; Disassembles the instruction at PC and moves PC past it, counting the instructions on the stack.
;; Also: LIST2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Next = $FE63

.endscope


;; Sets PC to A1 when the command gave an address: G, L and the Apple II Monitor's S.
;;
;; At $FE75.
;; In: X = 1 when the command gave an address, 0 when not, Address1/Address1High = the address
;; Out: ProgramCounter/ProgramCounterHigh = A1 when X was 1, X = $FF when it was
;; Keeps: Y
;; Entry:
;;   Loop = copies X + 1 bytes of A1 to PC: X = 1 for both
;; Also: A1PC (A2RM78, A2RM79, IIEROM82, IICREF84)
SetPcFromA1 = $FE75

.scope SetPcFromA1

;; Copies X + 1 bytes of A1 to PC: X = 1 for both.
;;
;; $FE78 in every build, which the Enhanced IIe's mini-assembler calls.
;; In: X = the index of the last byte
;; Out: X = $FF
;; Also: A1PCLP (A2RM78, IIEROM82, IICREF84)
Loop = $FE78

;; The return.
;; Also: A1PCRTS (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $FE7F

.endscope


;; I: sets inverse text.
;;
;; At $FE80.
;; Out: Y = <InverseMask>
;; Keeps: A, X
;; Also: SETINV (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetInverse = $FE80

;; N: sets normal text.
;;
;; At $FE84.
;; Out: Y = <InverseMask>
;; Keeps: A, X
;; Entry:
;;   Store = sets <InverseMask> to Y
;; Also: SETNORM (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetNormal = $FE84

.scope SetNormal

;; Sets <InverseMask> to Y.
;; In: Y = the mask
;; Also: SETIFLG (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Store = $FE86

.endscope


;; Sets the input hook to the keyboard, <KeyboardIn>.
;;
;; At $FE89.
;; Also: SETKBD (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetKeyboard = $FE89

;; Sets the input hook to a slot's ROM, $Cn00, or for slot 0 to the keyboard: `IN#`.
;;
;; At $FE8B.
;; In: A = the slot, in bits 0-3
;; Entry:
;;   FromA2 = control-K: sets the input hook to the slot in <Address2>, the number before it
;; Also: INPORT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetInput = $FE8B

.scope SetInput

;; Control-K: sets the input hook to the slot in <Address2>, the number before it.
;; In: Address2 = the slot
;; Also: INPRT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
FromA2 = $FE8D

.endscope


;; Sets the output hook to the screen, <ScreenOut>.
;;
;; At $FE93.
;; Also: SETVID (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetScreen = $FE93

;; Sets the output hook to a slot's ROM, $Cn00, or for slot 0 to the screen: `PR#`.
;;
;; At $FE95.
;; In: A = the slot, in bits 0-3
;; Entry:
;;   FromA2 = control-P: sets the output hook to the slot in <Address2>, the number before it
;; Also: OUTPORT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetOutput = $FE95

.scope SetOutput

;; Control-P: sets the output hook to the slot in <Address2>, the number before it.
;; In: Address2 = the slot
;; Also: OUTPRT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
FromA2 = $FE97

.endscope


;; Sets the hook at X to the ROM of the slot in <Address2>, $Cn00, or for slot 0 to the Monitor's routine whose low byte
;; is in Y.
;;
;; At $FE9B. For slot 0 the Apple II's Monitors and the original IIe store the page of the Monitor's keyboard and
;; screen routines. The Enhanced IIe stores a high byte of 0 instead, and the internal firmware's function $0E puts
;; in the page: it turns the 80-column firmware off first when it is on, but keeps input at slot 3 while output goes
;; there. The IIc stores the Monitor's page too, and for output turns its video firmware off (`SetScreenHook`).
;; In: X = the hook's address in page zero, <OutputHook> or <InputHook>, Y = the Monitor routine's low byte, Address2 =
;;     the slot
;; Also: IOPRT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetHook = $FE9B

.scope SetHook

;; Slot 0: the page of the Monitor's keyboard and screen routines.
;; Also: IOPRT1 (A2RM78, A2RM79, IIEROM82, IICREF84)
Default = $FEA7

;; Stores the hook, which on the Enhanced IIe the firmware then finishes.
;; Also: IOPRT2 (A2RM78, A2RM79, IIEROM82, IICREF84)
Store = $FEA9

.endscope


;; A byte no code runs: $D1 on the original IIe, $00 on the Enhanced IIe, and an unused $EA on the Apple II's.
;;
;; At $FEAF. Its IIe name says it is there to make the ROM's checksum come out right. On the original IIe, the
;; self-test's second ROM checksum (<Firmware:ROMSUM2@Original>) adds $E000-$FFFF, this byte among them, and compares
;; the sum with the byte at $F7FF.
;; Also: CKSUMFIX (IIEROM82, IIETRM85)
ChecksumFix = $FEAF

.scope Commands continued

;; Control-B: starts `BASIC` from scratch, clearing its program.
;;
;; $E000 starts whichever `BASIC` the machine's ROMs hold, Integer `BASIC` or Applesoft.
;; Also: XBASIC (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
StartBasic = $FEB0

;; Control-C: continues `BASIC`, keeping its program.
;; Also: BASCONT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ContinueBasic = $FEB3

;; G: restores the registers and runs the program at A1, or at PC when the command gave no address.
;;
;; The program returns to the command line with rts.
;; In: X = 1 when the command gave an address, 0 when not, Address1/Address1High = the address
;; Also: GO (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Go = $FEB6

;; Control-E: shows the saved registers (<ShowRegisters>), from page $FE, where every handler must be.
;; Also: REGZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Registers = $FEBF

;; T: traces the program without end, from A1 when the command gave an address, showing each instruction and
;; the registers.
;;
;; It moves <CommandPosition> back onto the T, so that after each step (<Commands::Step>, which it falls into) the
;; command line runs the T again. A BRK in the program, or reset, stops it.
;; Also: TRACE (A2RM78, A2RM79, IIEROM82, IIETRM85)
Trace = $FEC2

;; S: runs one instruction, at A1 when the command gave an address, and shows it and the registers.
;;
;; <RunInstruction at Stepper::RunInstruction> runs it.
;; In: X = 1 when the command gave an address, 0 when not, Address1/Address1High = the address
;; Also: STEPZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
Step = $FEC4

;; Control-Y: runs the user's routine, through the jump a program puts at <UserJump>.
;; Also: USR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
User = $FECA

.endscope


;; W: writes the bytes from A1 to A2 to the cassette: a header tone, the bytes, then a checksum byte, their
;; exclusive-or with $FF.
;;
;; At $FECD. Integer `BASIC` calls $FECF, after the lda, with its own header length in A.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last
;; Out: Address1/Address1High = the address after A2
;; Also: WRITE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
WriteCassette = $FECD

.scope WriteCassette

;; Writes the byte at A1, keeping the checksum on the stack, and steps A1 to the next until it passes A2.
;; Also: WR1 (A2RM78, A2RM79, IIEROM82)
NextByte = $FED4

;; Writes the 8 bits of A, high bit first.
;; In: A = the byte, Y = the count for the first bit
;; Out: X = 0, zero = set
;; Also: WRBYTE (A2RM78, A2RM79, IIEROM82)
Byte = $FEED

;; Writes one bit, from the carry.
;; Also: WRBYT2 (A2RM78, A2RM79, IIEROM82)
NextBit = $FEEF

.endscope

.scope Commands continued

;; A carriage return: ends the command line, after examining the next line when it was alone, and prompts again.
;;
;; It drops the return address of the command line's call to <Commands::RunCommand>, and its high byte, $FF,
;; makes the branch always taken.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: CRMON (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Return = $FEF6

.endscope


;; R: reads the bytes from A1 to A2 from the cassette, then beeps, or prints ERR when the checksum is wrong.
;;
;; At $FEFD.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last
;; Out: Address1/Address1High = the address after A2
;; Also: READ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadCassette = $FEFD

.scope ReadCassette continued

;; Waits out the header's half cycles for the shorter one of the sync bit.
;; Also: RD2 (A2RM78, A2RM79, IIEROM82)
FindSync = $FF0A

;; Reads a byte into A1, keeping the checksum in <Checksum>, and steps A1 to the next until it passes A2.
;; Also: RD3 (A2RM78, A2RM79, IIEROM82)
NextByte = $FF16

.endscope


;; Prints "ERR" and beeps.
;;
;; At $FF2D. The second R is whatever the output hook leaves in A. The screen's leaves an R that shows as the
;; first does, in inverse or flashing text too; another hook may leave something else.
;; Also: PRERR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
PrintError = $FF2D

;; Beeps, by printing Control-G.
;;
;; At $FF3A.
;; Also: BELL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Beep = $FF3A

;; Restores A, X, Y and P from the registers <SaveRegisters> saved.
;;
;; At $FF3F.
;; Out: A = <SavedA>, X = <SavedX>, Y = <SavedY>, P = <SavedStatus>
;; Entry:
;;   Done = the return, which the Enhanced IIe's `Commands::LetterOrQuote` returns through too
;; Also: RESTORE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
RestoreRegisters = $FF3F

.scope RestoreRegisters

;; Restores X and Y, then P from the stack.
;; In: P = on the stack
;; Also: RESTR1 (A2RM78, A2RM79, IIEROM82, IICREF84)
ExceptA = $FF44

;; The return, which the Enhanced IIe's `Commands::LetterOrQuote` returns through too.
Done = $FF49

.endscope


;; Saves A, X, Y, P and S, then clears decimal mode.
;;
;; At $FF4A. Its rts, at $FF58, is <SaveRegisters::Return>, which other sources call as a routine that does nothing.
;; Out: SavedA = A, SavedX = X, SavedY = Y, SavedStatus = P, SavedStackPointer = S less 2 (its return address still
;;   on the stack), A = P, X = SavedStackPointer
;; Keeps: Y
;; Entry:
;;   ExceptA = saves X, Y, P and S, then clears decimal mode
;;   Return = returns: a routine that does nothing
;; Also: SAVE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SaveRegisters = $FF4A

.scope SaveRegisters

;; Saves X, Y, P and S, then clears decimal mode.
;; Also: SAV1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ExceptA = $FF4C

;; Returns: a routine that does nothing.
;;
;; At $FF58. Programs and cards point a vector here, or call it, when there is nothing to do; and since the rts is
;; $60, which has bit 6 set, BIT on it sets overflow.
;; Keeps: A, X, Y
;; Also: IORTS (IIEROM82, IICREF84)
Return = $FF58

.endscope

;; Taking the machine from reset to a program. The Apple II Monitor has only <Startup::ResetToMonitor>, its reset
;; handler, which enters the Monitor; the user starts `BASIC` by hand.
.scope Startup

;; Sets normal text, text mode with a full window (<InitDisplay>), and the screen and keyboard hooks, then enters the
;; Monitor.
;;
;; At $FF59. It is the Apple II Monitor's reset handler, which <ResetVector> points at and which the 1978 listing names
;; `RESET`; that name stays in prose here, as the later Monitors' listings give it to their own reset handler,
;; `Startup::Reset`. That handler does the same set-up itself, and programs jump here to enter the Monitor.
;; Also: OLDRST (A2RM79, IIEROM82, IIETRM85, IICREF84)
ResetToMonitor = $FF59

.endscope


;; Enters the Monitor with a beep: the command line, with decimal mode cleared.
;;
;; At $FF65. A BRK comes here after showing the registers.
;; Also: MON (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
EnterMonitor = $FF65

;; The Monitor's command line: prompts with "*", reads a line, and runs its commands, then prompts again.
;;
;; $FF69 in every build, which `CALL -151` enters from `BASIC`. A key that is no command beeps and starts over.
;; Also: MONZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
CommandLine = $FF69

.scope CommandLine

;; Reads a number and the character after it, and runs that command.
;; In: Y = the index in <InputBuffer>
;; Also: NXTITM (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextItem = $FF73

;; Looks the character up in the key table, from its end.
;; Also: CHRSRCH (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Search = $FF7A

.endscope

.scope Commands continued

;; Shifts a hexadecimal digit into A2, then copies the number to A1 and A3 and reads on.
;; In: A = the digit, in bits 0-3
;; Entry:
;;   NextBit = shifts the top bit of A into A2 X + 1 times
;; Also: DIG (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ShiftDigit = $FF8A

.endscope

.scope Commands continued
.scope ShiftDigit

;; Shifts the top bit of A into A2 X + 1 times.
;; In: A = the bits, X = the count less one
;; Also: NXTBIT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextBit = $FF90

.endscope
.endscope

.scope Commands continued

;; Copies the number in A2 to A1 and A3, unless a command is waiting for it, then reads the next character.
;;
;; It starts with X = $FF, so that <Address2High>,X is <Address2> in page zero.
;; In: X = $FF
;; Out: X = 1
;; Also: NXTBAS (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
CopyNumber = $FF98

.endscope

.scope Commands continued
.scope CopyNumber

;; The next byte: the high one after the low one, then the next character.
;; Also: NXTBS2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Next = $FFA2

.endscope
.endscope


;; Reads a hexadecimal number from the input line into A2, and returns the character after it as a command code.
;;
;; At $FFA7. Each digit also copies the number to A1 and A3 unless a command is waiting (<CommandMode>). The
;; code is (character EOR "0") + $89, as <Commands::Keys> holds them. On the Enhanced IIe and the IIc it reads the
;; line in uppercase, so a to f are digits too, and on the Enhanced IIe (`Commands::LetterOrQuote`) and in the IIc's
;; later ROMs an apostrophe makes the character after it 8 bits of the number.
;; In: Y = the index in <InputBuffer>
;; Out: A = the code, Y = the index after the character, Address2/Address2High = the number, X = 1 after a digit, 0 when
;;     none
;; Entry:
;;   NextCharacter = reads the next character of the number
;; Also: GETNUM (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadHexNumber = $FFA7

.scope ReadHexNumber

;; Reads the next character of the number.
;; In: Y = the index in <InputBuffer>
;; Also: NXTCHR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextCharacter = $FFAD

.endscope

.scope Commands continued

;; Runs the command at index Y of <Commands::Keys>, by returning to its handler's address minus one.
;;
;; $FFBE in every build, which Integer `BASIC` calls. The handler is entered as `Commands` says.
;; In: Y = the command's index
;; Out: A = CommandMode, Y = 0, CommandMode = 0
;; Also: TOSUB (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
RunCommand = $FFBE

.endscope


;; Clears <CommandMode>, so that no command is waiting for a number.
;;
;; At $FFC7.
;; Out: Y = 0
;; Keeps: A, X
;; Also: ZMODE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ClearMode = $FFC7

.scope Commands continued

;; The command keys, as <ReadHexNumber> returns them.
;; Also: CHRTBL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Keys = $FFCC

;; Each command's handler: the low byte of its address minus one, in <Commands::COMMAND_PAGE>.
;; Also: SUBTBL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Routines = $FFE3

.endscope


;; The 6502's non-maskable interrupt vector: <NmiJump>, in page three, where a program puts a jump.
;;
;; At $FFFA.
;; Also: NMIVEC (UNKN)
NmiVector = $FFFA

;; The 6502's reset vector: <Startup::ResetToMonitor> on the Apple II Monitor, `Startup::Reset` on the others.
;;
;; At $FFFC.
;; Also: RESETVEC (UNKN)
ResetVector = $FFFC

;; The 6502's IRQ and BRK vector: <Interrupt>, or the firmware's handler, at $C3FA on the Enhanced IIe and $C803
;; on the IIc.
;;
;; At $FFFE.
;; Also: IRQVEC (UNKN), IRQVECT (IICREF84)
IrqVector = $FFFE

