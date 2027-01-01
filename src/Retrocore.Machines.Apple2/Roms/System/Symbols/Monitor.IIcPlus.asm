; rom: $F800-$FFFF sha256=5ec46a7758bfd5aa49c4bfbf05637c0775fea5bb3013269a6dc466bfe37226a0
; data: $F8CD-$F8CF
; data: $F962-$FA3F
; data: $FA80-$FA80
; data: $FAB8-$FABC
; data: $FAD5-$FAD6
; data: $FAF8-$FB01
; data: $FB09-$FB11
; data: $FB1C-$FB1D
; data: $FBB2-$FBB3
; data: $FBBF-$FBC0
; data: $FC41-$FC41
; data: $FC57-$FC57
; data: $FC64-$FC65
; data: $FCA7-$FCA7
; data: $FD4C-$FD4C
; data: $FE74-$FE74
; data: $FEFE-$FF2C
; data: $FFBD-$FFBD
; data: $FFCC-$FFFF
;; The names of the Apple IIc's Monitor, ROM version 5 (the IIc Plus), $F800-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../IIeEquates.asm"

;; The MONITOR value that builds the Apple II Monitor (1978), chip 341-0004.
;; See: <MONITOR_AUTOSTART>, <MONITOR_IIE>
MONITOR_II = 0

;; The MONITOR value that builds the Autostart Monitor of the Apple II Plus (1979), chip 341-0020.
;; See: <MONITOR_II>, <MONITOR_IIE>
MONITOR_AUTOSTART = 1

;; The MONITOR value that builds the Apple IIe's Monitor, original or enhanced by ENHANCED.
;; See: <MONITOR_II>, <MONITOR_AUTOSTART>
MONITOR_IIE = 2

;; The MONITOR value that builds the Apple IIc's Monitor or the IIc Plus's, by ROM_VERSION.
;; See: <MONITOR_IIE>
MONITOR_IIC = 3

;; The port whose firmware <Startup::PowerUp> starts: 4, the memory expansion's, which goes on to the disk drives when
;; it has nothing to start.
START_PORT = 4

;; The model byte at <ModelId> on the IIe.
MODEL_ID_IIE = 6

;; What a hexadecimal digit's character is moved by when the digit is 10 to 15: the letters before A, after 9.
LETTER_OFFSET = 7

;; <EightyColumns::Mode>'s bit 3: the character being read or printed is a program's, so an escape is read as any other
;; key, and the firmware performs its control characters when they are printed.
;;
;; It is clear while the Monitor reads or echoes a line: an escape sequence is then taken, and a control character typed
;; into the line only echoes. Those of the oldest Apple IIs (Return, line feed, backspace and the bell) are performed
;; either way.
;; Also: M_CTL (IICREF84)
MODE_NO_ESCAPES = 8

;; The index of the first byte, $04F8, of the eight whose match shows that they are still set.
PORT_CHECK_INDEX = 128

;; What <SoftEntryVector>'s high byte is exclusive-ored with to give <SoftEntryCheck> when the soft entry vector is
;; valid.
SOFT_ENTRY_CHECK = 165

;; How many times the bell toggles the speaker: 192, about 0.1 seconds of tone.
BELL_TOGGLES = 192

;; The mask that turns a lowercase letter into uppercase: it clears bit 5.
UPPERCASE_MASK = 223

;; The byte at $FBC0 on the Enhanced IIe, which with <ModelId> tells it from the original IIe.
MODEL_ID_ENHANCED = 224

;; <EightyColumns::FirmwareOff> with the video firmware off: bit 7. The same bits go into <EightyColumns::Mode>, whose
;; bit 3 they leave.
VIDEO_OFF = 247

;; The slot of the first mnemonic the 6502 does not have and that the hash does not reach. It and the four after it are
;; past the 64 of <MnemonicsLeft> and <MnemonicsRight>, where the index still reaches them.
FIRST_NEW_SLOT = 248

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

INDEXED_INDIRECT = 4

INDIRECT_INDEXED = 5

ZERO_PAGE_X = 6

ABSOLUTE_X = 7

ABSOLUTE_Y = 8

INDIRECT = 9

ZERO_PAGE_Y = 10

RELATIVE = 11

ZERO_PAGE_INDIRECT = 12

INDEXED_ABSOLUTE = 13

IMPLIED = 15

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

;; The low byte of the packed mnemonic while <PrintInstruction> unpacks it: the lo-res lines' <VerticalLineEnd>.
;; Also: RMNEM (A2RM78, A2RM79, IIEROM82, IIETRM85)
MnemonicLow = $2D

;; The operand format of the instruction being decoded, which <PrintInstruction> shifts left as it prints it: the
;; lo-res routines' <PlotMask>.
;; Also: FORMAT (A2RM78, A2RM79, IIEROM82, IIETRM85)
FormatBits = $2E

.endscope


;; The machine's memory state when a program stopped at a BRK, as the firmware's interrupt handler saves it:
;; <Address5>'s byte.
;;
;; Bit 7 is set for auxiliary page zero, 6 for page two under 80STORE, 5 for reading auxiliary memory, 4 for writing it,
;; and 3 for reading language card RAM, when bit 2 is set for its bank 1 or bit 1 for its bank 2. From the second ROM
;; on, bit 0 is set for the second ROM bank, but only with bit 7: a BRK there with the main stack in runs again in the
;; first bank, without it.
;; See: <Address5>
SavedMachineState = $44

;; The first of the bytes <ShowRegisters> shows: the machine's state, before A.
SavedRegisters = $44

;; The IIc video firmware's state, in port 3's screen holes: bytes of the text screen's first page that the display does
;; not show.
.scope EightyColumns

;; The <CursorColumn at ::CursorColumn> the firmware last stored, so that it can tell when a program has changed
;; <CursorColumn at ::CursorColumn> itself.
;; Also: OLDCH (IICREF84)
LastCursorColumn = $047B

;; The video firmware's mode: bit 7 set for `BASIC` and clear for Pascal, 5 set when an escape sequence turned the
;; control characters off, 3 set (<MODE_NO_ESCAPES>) while escapes are not taken and control characters are, and 0 set
;; for no MouseText.
;; Also: VMODE (IICREF84)
Mode = $04FB

.endscope


;; Which serial port owns the serial buffer in auxiliary memory. The IIc has it in port 7's screen holes until its
;; third ROM ($03), where it is in port 4's.
;; Also: ACIABUF (IICREF84)
SerialBufferOwner = $04FC

.scope EightyColumns continued

;; The column of the cursor, 0-79, which the firmware copies to <::CursorColumn> in 40 columns.
;; Also: OURCH (IICREF84)
CursorColumn = $057B

;; The line of the cursor, 0-23: the firmware's copy of <CV>.
;; Also: OURCV (IICREF84)
CursorLine = $05FB

;; Bit 7 is set while the video firmware is off, so that <ScreenOut> prints as the older Apple IIs do.
;; Also: VFACTV (IICREF84)
FirmwareOff = $067B

;; The character that shows the cursor, or 0 for the character under it in inverse, as the firmware shows it.
;; Also: CURSOR (IICREF84)
CursorCharacter = $07FB

.endscope


MnemonicBits = $A0C0

;; Swaps the two ROM banks: any access to $C028.
;; Also: ROMBANK (IICTRM89)
RomBankToggle = $C028

;; <Delay>'s work on the IIc Plus: switches the language card's RAM out and has the second ROM bank count, through
;; <Delay::RomBank>, reading $C09A as it does to keep the accelerator at 1 MHz.
;; Keeps: X, Y
DelayAtNormalSpeed = $C2EE

;; Inherit: <Apple2cFirmware:MakeUppercase>
MakeUppercase = $C399

;; Inherit: <Apple2cFirmware:EchoCharacter>
EchoCharacter = $C3A6

;; Inherit: <Apple2cFirmware:StoreAtCursor>
StoreAtCursor = $C3B8

;; Takes the next character of the input line, made uppercase.
;; In: Y = its position in <InputBuffer>
;; Out: A = the character, Y = the next position
NextInputCharacter = $C5B4

;; The computer's name, which <Startup::ShowTitle> shows.
TitleText = $C5BB

;; Disassembles the instruction at <ProgramCounter>/<ProgramCounterHigh> and moves them past it.
ListInstruction = $C5C6

;; Resets the built-in SmartPort, for the disk drives on the disk port.
ResetSmartPort = $C5F8

;; Clears the mouse's state and turns its interrupts off, in the second ROM bank.
ResetMouse = $C740

;; The built-in self-test in the second ROM bank, which a reset with both Apple keys held starts.
SelfTest = $C7C1

;; The accelerator's firmware, in the second ROM bank. The caller pushes the number of the call.
CallAccelerator = $C7C7

;; Inherit: <Apple2cFirmware:HandleInterrupt>
HandleInterrupt = $C803

;; Inherit: <Apple2cFirmware:StartPaddleOrReadMouse>
StartPaddleOrReadMouse = $C900

;; The mini-assembler, which the "!" command starts.
MiniAssembler = $C986

;; Runs one instruction of the program at <ProgramCounter>/<ProgramCounterHigh> for the S and T commands.
StepInstruction = $CA43

;; Inherit: <Apple2cFirmware:ScrollWindowUp>
ScrollWindowUp = $CB35

;; Inherit: <Apple2cFirmware:ClearLineWith>
ClearLineWith = $CBC2

;; Inherit: <Apple2cFirmware:ClearPortFlags>
ClearPortFlags = $CC04

;; Inherit: <Apple2cFirmware:ReadUnderCursor>
ReadUnderCursor = $CC1D

;; Inherit: <Apple2cFirmware:ShowCursor>
ShowCursor = $CC4C

;; Inherit: <Apple2cFirmware:UpdateCursor>
UpdateCursor = $CC70

;; Inherit: <Apple2cFirmware:GetCursorColumn>
GetCursorColumn = $CC9D

;; Inherit: <Apple2cFirmware:SetCursorColumnToY>
SetCursorColumnToY = $CCAD

;; Inherit: <Apple2cFirmware:EscapeMode>
EscapeMode = $CCCC

;; Inherit: <Apple2cFirmware:ReadKeyWithEscapes>
ReadKeyWithEscapes = $CCED

;; Inherit: <Apple2cFirmware:ControlRoutines>
ControlRoutines = $CD2A

;; Inherit: <Apple2cFirmware:PerformControl>
PerformControl = $CD54

;; Inherit: <Apple2cFirmware:HomeCursor>
HomeCursor = $CDA5

;; Inherit: <Apple2cFirmware:LeaveEightyColumns>
LeaveEightyColumns = $CDCD

;; Inherit: <Apple2cFirmware:ResetWindow>
ResetWindow = $CE0A

;; Sets the input hook to the keyboard and the output hook to the screen.
;; Also: ZZQUIT (IICREF84)
ResetHooks = $CE4D

;; Inherit: <Apple2cFirmware:PortDefaults>
PortDefaults = $CF8C

;; The names of the registers <ShowRegisters> shows, "MAXYPS": M is <SavedMachineState>.
RegisterNames = $CF94

;; Ends a hexadecimal number at a character that is not a decimal digit: A to F are digits, and an apostrophe makes the
;; character after it the number's next 8 bits.
LetterOrQuote = $CFCB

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
LookUpMode = $F897

;; An invalid opcode: the invalid mode, and the mnemonic "???".
;; Also: ERR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Invalid = $F8A1

;; Looks up the mode's operand format in <OperandFormats>, and, except on the Enhanced IIe, the operand's length
;; from it.
;; Also: GETFMT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Format = $F8A5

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


;; The second character of each operand format bit, or 0 for none, in the order of <FormatCharacter1>.
;;
;; At $F9B4, where the other Monitors have <FormatCharacter1>. Its second byte is also the format of
;; <Disassembler::AddressMode::IMPLIED>.
;; Also: CHAR2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
FormatCharacter2 = $F9B4

;; The first character of each operand format bit, in the order <Disassembler::PrintInstruction> counts the bits down.
;;
;; At $F9BA. Entry n is the character for format position n + 1: ",Y", ")", ",X", "#$", "($" and
;; "$" have these firsts; <FormatCharacter2> has the seconds.
;; Also: CHAR1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
FormatCharacter1 = $F9BA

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

;; The Monitor's interrupt entry, which goes to the firmware's interrupt handler (<HandleInterrupt>).
;;
;; At $FA40. The processor's IRQ vector points at the firmware's handler, so only code that jumps here by address comes
;; this way. The firmware handles BRK and hands it back at <BreakFromFirmware>. The first ROM does the handler's first
;; steps here: it leaves the interrupted program's A below the stack pointer and pulls the status. The later ones save A
;; in <SavedA>, as the Enhanced IIe does.
;; In: A = the interrupted program's A
;; Also: IRQ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Interrupt = $FA40

;; The firmware's way back to the Monitor for a BRK: saves the machine's state, takes the program's Y, X and A off the
;; stack and handles the BRK (<Break>).
;;
;; At $FA47, which the firmware jumps to.
;; In: A = the machine's state, for `SavedMachineState`, the program's Y, X and A pushed on the stack the BRK left
;; Also: NEWBRK (IICREF84)
BreakFromFirmware = $FA47

;; Handles BRK: saves A, X, Y, P and S (<SaveRegisters::ExceptA>), sets <ProgramCounter>/<ProgramCounterHigh> from the
;; return address on the stack, then jumps through <BreakVector>, normally to <ShowBreak>.
;;
;; At $FA4C; in the Apple II Monitor, $FA92. The return address a BRK pushes is two past the BRK, so that is
;; where they point. The Apple II Monitor has no <BreakVector>: it falls into <ShowBreak>.
;; In: SavedA = the program's A, or on the IIc A, the stack as the BRK left it
;; Out: SavedA..SavedStatus = the program's registers, SavedStackPointer = its S less 4 (its return address and the
;;   JSR's still on the stack), ProgramCounter/ProgramCounterHigh = the address after the BRK and its signature byte
;; Also: BREAK (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Break = $FA4C

;; The default BRK handler: prints the address at <ProgramCounter>/<ProgramCounterHigh> (decoding its instruction
;; without printing it), shows the registers on the same line, and enters the Monitor.
;;
;; At $FA59, reached through <BreakVector>; in the Apple II Monitor, $FA9C, which <Break> falls into and
;; `Stepper::RunInstruction` jumps to when the instruction to run is a BRK.
;; In: ProgramCounter/ProgramCounterHigh = the address to show, SavedA..SavedStackPointer = the registers to show
;; Also: XBRK (A2RM78, A2RM79), OLDBRK (A2RM79, IIEROM82, IIETRM85, IICREF84)
ShowBreak = $FA59

;; Taking the machine from reset or power-up to a program: the reset handler, power-up and their data, and the older
;; reset sequence to the Monitor.
;;
;; The IIc has it in seven pieces: <Startup::Reset> and <Startup::PowerUp>, <Startup::CheckAppleKeys>,
;; <Startup::PowerUpVectors>, <Startup::Title> and <Startup::StartPort>, <Startup::ShowTitle>,
;; <Startup::ClearMemory>, and the older reset (<Startup::ResetToMonitor>).
.scope Startup

;; The reset handler: restores the screen and keyboard, then continues the program that set the soft entry vector, or
;; powers up.
;;
;; At $FA62, where the processor's reset vector points. It restores normal video, text mode, a full window and the
;; screen and keyboard hooks, resets the mouse and the serial ports' flags, and turns double hi-res off
;; (<Annunciator3On>). Open Apple held makes it a power-up, and both Apple keys start the self-test
;; (<Startup::CheckAppleKeys>). When <SoftEntryCheck> shows the soft entry vector (<SoftEntryVector>) was set by a
;; program, it jumps through it; the first time it holds `BASIC`'s cold start (<BasicColdStart>, $E000) it is changed to
;; $E003 so later resets warm-start `BASIC`. Otherwise this is a power-up (<Startup::PowerUp>).
;;
;; The first ROM beeps here; the later ones do in <Startup::CheckAppleKeys>, and jump over the beep, which only a
;; program that enters at `Startup::Reset::BeepAndCheck` reaches.
;; Entry:
;;   BeepAndCheck = beeps, then warm-starts through <SoftEntryVector> when <SoftEntryCheck> matches it, or powers up
;; Also: RESET (A2RM79, IIEROM82, IIETRM85, IICREF84)
Reset = $FA62

.endscope

.scope Startup continued
.scope Reset

;; Beeps, then warm-starts through <SoftEntryVector> when <SoftEntryCheck> matches it, or powers up.
;; Also: NEWMON (A2RM79, IIEROM82, IIETRM85, IICREF84)
BeepAndCheck = $FA81

;; Makes <SoftEntryVector> `BASIC`'s warm start, so the next reset keeps the program, then cold-starts `BASIC`.
;; Also: FIXSEV (A2RM79, IIEROM82, IIETRM85, IICREF84)
FixSoftEntry = $FA9B

.endscope
.endscope

.scope Startup continued

;; Power-up: clears memory, sets the vectors to their defaults, then shows the title and starts port
;; <START_PORT>.
;;
;; At $FAA6. It sets <BreakVector>, <SoftEntryVector> and <SoftEntryCheck> from <Startup::PowerUpVectors>, and goes to
;; the firmware of port <START_PORT> (<Startup::StartPort>). There is no search for a disk controller, as the IIc's is
;; built in.
;; Also: PWRUP (A2RM79, IIEROM82, IIETRM85, IICREF84)
PowerUp = $FAA6

.endscope

.scope Startup continued
.scope PowerUp

;; Sets <BreakVector>, <SoftEntryVector> and <SoftEntryCheck> from <Startup::PowerUpVectors>.
;; Also: SETPG3 (A2RM79, IIEROM82, IIETRM85, IICREF84)
SetVectors = $FAA9

;; Copies a byte of the defaults, from the last.
;; Also: SETPLP (A2RM79, IIEROM82, IIETRM85, IICREF84)
CopyVector = $FAAB

.endscope
.endscope

.scope Startup continued

;; Looks at the Apple keys during a reset: returns with Open Apple up, powers up with only Open Apple down, and starts
;; the self-test with both down.
;;
;; It first sets <EightyColumns::Mode> to $FF, for a video firmware that is off. The later ROMs then beep and reset the
;; SmartPort. Apple's listing calls it `RESET.X`.
CheckAppleKeys = $FABD

.endscope


;; Prints a carriage return, then the registers saved by <SaveRegisters> as "A=xx X=xx Y=xx P=xx S=xx".
;;
;; At $FAD7. The later ROMs show the machine's state first, as "M=xx" (<SavedMachineState>).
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

;; Prints " r=xx" for one register; in page zero the saved byte's address wraps round to the first of them.
;; Also: RDSP1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Next = $FAE4

.endscope

.scope Startup continued

;; The power-up defaults for $03F0-$03F4: <BreakVector> = <ShowBreak>, <SoftEntryVector> = `BASIC`'s cold start
;; (<BasicColdStart>), and <SoftEntryCheck> to match.
;; Also: PWRCON (A2RM79, IIEROM82, IIETRM85, IICREF84)
PowerUpVectors = $FAFD

.endscope


;; Prints a register's value, then goes on with the next: the rest of <ShowRegisters>, after the new mnemonics and the
;; power-up defaults.
;; In: A = the value, X = the register
;; Also: RGDSP2 (IICREF84)
ShowRegisterValue = $FB02

.scope Startup continued

;; The Apple IIe's title, "Apple ][", which nothing shows on the IIc, and one more character.
;; Also: TITLE (A2RM79, IIEROM82, IIETRM85, IICREF84)
Title = $FB09

;; Shows the title and starts the firmware of a port.
;; In: X = 0, A = the high byte of the firmware's address, $C1-$C7
;; Out: SlotPointer/LOC1 = the firmware's address
;; Also: PWRUP2 (IICREF84)
StartPort = $FB12

.endscope


;; Reads a game paddle, or the mouse in its place: counts while the paddle's timer runs.
;;
;; At $FB1E. The firmware starts the timers and comes back at <ReadPaddle::Timed>, but when a program has turned the
;; mouse on it returns the mouse's position to the caller, 0 to 255, X for paddle 0 and Y for paddle 1. The count stops
;; at 255.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Entry:
;;   Timed = counts, with the timers started; the firmware jumps here
;; Also: PREAD (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadPaddle = $FB1E

.scope ReadPaddle

;; Counts, with the timers started; the firmware jumps here.
Timed = $FB21

;; Counts while the paddle's timer runs.
;; Also: PREAD2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Count = $FB25

;; Returns. <Startup::CheckAppleKeys> comes here with Open Apple up.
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

;; Performs the control character in A, with or without its high bit: <ScreenOutPausing> branches here with the
;; video firmware on.
;; In: A = the character
;; Also: DOCTL (IICREF84)
PrintControl = $FB54

;; Moves the cursor to the screen's last line: the end of <SetWindow>.
;; Also: VTAB23 (IICREF84)
BottomLine = $FB59

;; Moves the cursor to a line.
;;
;; At $FB5B.
;; In: A = the line, 0-23
;; Out: CV = A, TextBase/TextBaseHigh = its base address (<VerticalTab>)
;; Also: TABV (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
VerticalTabTo = $FB5B

.scope Startup continued

;; Clears the screen and shows the model's title at the top center: "Apple ][" on the original IIe, "Apple //e" on
;; the Enhanced IIe, "Apple //c" on the IIc and "Apple IIc +" on the IIc Plus.
;;
;; At $FB60. The Autostart Monitor's <Startup::PowerUp> shows "APPLE ][" this way. The Apple II Monitor has no
;; title.
;; Out: Y = 0
;; Also: APPLEII (A2RM79, IIEROM82, IIETRM85, IICREF84)
ShowTitle = $FB60

.endscope

.scope Startup continued
.scope ShowTitle

;; Copies a character of the title to the top line, from the last.
;; Also: STITLE (A2RM79, IIEROM82, IIETRM85, IICREF84)
Loop = $FB65

.endscope
.endscope


;; Makes the soft entry vector valid: <SoftEntryCheck> = <SoftEntryVector>'s high byte exclusive-ored with $A5. Call it
;; after changing it.
;;
;; At $FB6F.
;; Out: SoftEntryCheck = the check byte for <SoftEntryVector>'s current high byte
;; Uses: A
;; Keeps: X, Y, carry
;; Also: SETPWRC (A2RM79, IIEROM82, IIETRM85, IICREF84)
ValidateSoftEntry = $FB6F

;; Screen output with the Control-S pause: when A is a carriage return and the user has typed Control-S, waits
;; for another key before printing. Then prints A (<ScreenOutDirect>), on the IIc with its video firmware on through the
;; firmware.
;;
;; At $FB78.
;; In: A = the character
;; Uses: A, Y
;; Also: VIDWAIT (A2RM79, IIEROM82, IIETRM85, IICREF84)
ScreenOutPausing = $FB78

.scope ScreenOutPausing

;; Waits for a key and clears the strobe, except for Control-C, which stays in the keyboard latch for the program
;; to see. Then prints A. At $FB88.
;; Also: KBDWAIT (A2RM79, IIEROM82, IIETRM85, IICREF84)
WaitForKey = $FB88

;; Prints the character.
;; Also: NOWAIT (A2RM79, IIEROM82, IIETRM85, IICREF84)
Print = $FB94

.endscope


;; Moves the cursor right with the video firmware on; at the window's right edge, starts a new line.
;;
;; At $FBA0, where the firmware calls it for a control character.
;; Also: NEWADV (IICREF84)
AdvanceColumns = $FBA0

.scope AdvanceColumns

;; Compares the column with the window's width.
;; Also: NEWADV1 (IICREF84)
Compare = $FBB0

.endscope


;; The model identification byte: $06 means an Apple IIe or IIc, and the byte at $FBC0 tells which: 0 on the IIc.
;;
;; At $FBB3. Programs read the same address on the Apple II: the Autostart Monitor has $EA here, followed by
;; unused $EA bytes up to $FBC0, and the Apple II Monitor $38, a SEC in `Arithmetic::MakePositive`.
;; Also: VERSION (IIEROM82, IIETRM85), F8VERSION (IIEROM82, IIETRM85, IICREF84)
ModelId = $FBB3

;; Applies <InverseMask> to a printable character and prints it: the rest of <ScreenOut>, for which it has no room.
;;
;; With the video firmware on, the character goes as it is, and `StoreAtCursor` makes it inverse.
;; In: A = the character, negative = set when the video firmware is off
;; Also: DOCOUT1 (IICREF84)
ApplyInverse = $FBB4

.scope ApplyInverse

;; Prints it.
;; Also: DCX (IICREF84)
Print = $FBBC

.endscope


;; The byte that tells the IIc's ROMs apart: $FF the first, $00 the second, with the UniDisk 3.5's firmware, $03 the
;; third, for the memory expansion card, $04 its revision, and $05 the IIc Plus's.
;;
;; At $FBBF.
RomVersionByte = $FBBF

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

;; Starts a new line when column A is at the window's right edge.
;; Also: ADV2 (IICREF84)
Compare = $FBF8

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

.scope ScreenOutDirect

;; Performs a control character the firmware leaves to the Monitor.
;; In: A = the character
;; Also: VIDOUT1 (IICREF84)
Control = $FC04

.endscope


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
;; At $FC24. In 80 columns each byte of the address is two columns, so half the left edge is added.
;; In: A = the line
;; Out: TextBase/TextBaseHigh = the line's address plus the window's left edge, A = its low byte
;; Keeps: X, Y
;; Also: VTABZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetLineBase = $FC24

.scope SetLineBase

;; Adds the left edge.
;; Also: VTAB40 (IICREF84)
Add = $FC30

.endscope


;; Finds an opcode among the 65C02's own (<NewOpcodes>), most of which the disassembler's hash would give a wrong
;; mnemonic: <Disassembler::Decode> calls it before the hash.
;; In: Y = the opcode
;; Out: zero = set when found, A = the slot of its mnemonic when found, otherwise the opcode, Y = 0 when found,
;;   otherwise the opcode
;; Uses: X
;; Also: NEWOPS (IICREF84)
FindNewOpcode = $FC35

.scope FindNewOpcode

;; Compares the opcode with one of <NewOpcodes>, from the last.
;; Also: NEWOP1 (IICREF84)
Next = $FC38

.endscope


;; Clears from the cursor to the end of the window, a line at a time, then sets <TextBase>/<TextBaseHigh> for the
;; cursor's line again.
;;
;; At $FC42.
;; Keeps: X
;; Entry:
;;   FromColumn = clears the cursor's line from column Y, then the lines below it
;; Also: CLREOP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ClearToEndOfWindow = $FC42

.scope ClearToEndOfWindow

;; Clears the cursor's line from column Y, then the lines below it.
;; In: Y = the column
;; Also: CLREOP2 (IICREF84)
FromColumn = $FC44

;; Clears line A from column Y, then the lines below it from column 0.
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

;; Loads the cursor's column, then clears from it: the start of <ClearToEndOfWindow>.
;; Also: CLREOP1 (IICREF84)
ClearFromCursor = $FC5D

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

;; Scrolls the text window up one line and clears the bottom line, through the firmware.
;;
;; At $FC70.
;; Also: SCROLL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Scroll = $FC70

;; Moves the cursor to the start of the line, and with the firmware in `BASIC`'s mode down to the next.
;;
;; In Pascal's mode a carriage return does not feed a line.
;; Also: NEWCR (IICREF84)
StartNewLine = $FC73

;; Loads the mnemonic's slot of an opcode <FindNewOpcode> found.
;; In: X = its index in <NewOpcodes>
;; Out: A = its slot, Y = 0, zero = set
;; Entry:
;;   Done = the return, which <StartNewLine> shares
;; Also: GETINDX (IICREF84)
LoadNewOpcodeSlot = $FC80

.scope LoadNewOpcodeSlot

;; The return, which <StartNewLine> shares.
;; Also: CRRTS (IICREF84)
Done = $FC85

.endscope


;; Sets <TextBase>/<TextBaseHigh> for the cursor's line, and the firmware's copy of the line: <VerticalTab>'s work.
;; Entry:
;;   ToA = does it for line A
;; Also: NEWVTAB (IICREF84)
SetCursorLine = $FC86

.scope SetCursorLine

;; Does it for line A.
;; In: A = the line
;; Also: NEWVTABZ (IICREF84)
ToA = $FC88

.endscope


;; Clears the cursor's line from the cursor to the window's right edge: <ClearToEndOfLine>'s work.
;; Entry:
;;   FromColumn = clears it from column Y
;; Also: NEWCLREOL (IICREF84)
ClearLine = $FC8D

.scope ClearLine

;; Clears it from column Y. With the video firmware on the blanks are inverse in inverse text; off, they are normal.
;; In: Y = the column
;; Also: NEWCLEOLZ (IICREF84)
FromColumn = $FC90

;; Clears with the blank in A.
;; Also: NEWC1 (IICREF84)
Clear = $FC99

.endscope


;; Clears from the cursor to the end of the line.
;;
;; At $FC9C.
;; Also: CLREOL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ClearToEndOfLine = $FC9C

;; Clears a line from a column to the window's right edge.
;;
;; At $FC9E.
;; In: Y = the column, TextBase/TextBaseHigh = the line
;; Entry:
;;   Whole = clears the whole line; the firmware calls it
;; Also: CLREOLZ (IIEROM82, IIETRM85), CLEOLZ (A2RM78, A2RM79, IICREF84)
ClearLineFrom = $FC9E

.scope ClearLineFrom

;; Clears the whole line; the firmware calls it.
;; Also: CLRLIN (IICREF84)
Whole = $FCA0

.endscope


;; Runs the firmware's routine for a control character or escape sequence, for the firmware, which calls it here.
;;
;; It is in the Monitor because the firmware's page has no room for it.
;; In: X = twice the routine's index in <ControlRoutines>
;; Also: CTLDO (IICREF84)
RunControl = $FCA4

;; Waits about (26 + 27A + 5A^2) / 2 microseconds.
;;
;; At $FCA8.
;; In: A = the count, 1-255, or 0 for 256
;; Out: A = 0, carry = set
;; Keeps: X, Y
;; Also: WAIT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Delay = $FCA8

.scope Delay

;; Swaps the ROM banks: the second one goes on at $FCAF, and comes back through the firmware.
RomBank = $FCAC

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

;; What is left of the cassette's header routine: the IIc has no cassette port.
.scope Cassette

;; Does nothing: the IIc has no cassette port.
;;
;; At $FCC9.
;; Also: HEADR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
WriteHeader = $FCC9

.endscope

.scope Startup continued

;; Spoils any program in memory for a power-up, and sets the ports' settings in auxiliary memory if they are not set
;; yet.
;;
;; At $FCCA. It writes two blanks in each page from $BF down to 2, moving down one byte a page. The serial ports'
;; settings are in the screen holes of auxiliary memory at $0478-$047F, which a power-up by the Apple keys keeps: the
;; bytes at $04F8-$04FF, which are then what the bytes <PORT_CHECK_INDEX> after the settings in ROM happen to be, show
;; that they were set. When one differs, all from $04FF down to $0478 are copied, and with them the three lines of text
;; that share the memory between.
;; Out: X = 0, or <PORT_CHECK_INDEX> + 1 when they were set
;; Uses: A, Y, Address1/Address1High
;; Also: COLDSTART (IICREF84)
ClearMemory = $FCCA

.endscope

.scope Startup continued
.scope ClearMemory

;; Writes two blanks in page X.
;; Also: BLAST (IICREF84)
NextPage = $FCD0

;; Compares or copies byte X, from the last down.
;; Also: COM1 (IICREF84)
NextByte = $FCE6

;; Stores it, whether or not it matched.
;; Also: COM2 (IICREF84)
Store = $FCF5

;; Main memory's screen again.
;; Also: COM3 (IICREF84)
Done = $FCFB

.endscope
.endscope

.scope Startup continued

;; Sets normal text, then resets the accelerator: the IIc Plus's <Startup::Reset> begins with it.
ResetAccelerator = $FD02

.endscope


;; Reads a key through the input hook, <InputHook>.
;;
;; At $FD0C. The input routine gets the character under the cursor in A and the cursor's column in Y, as the older
;; Monitors' do, but the keyboard's routine shows the cursor itself.
;; Out: A = the key, with its high bit set
;; Also: RDKEY (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadKey = $FD0C

.scope ReadKey

;; Reads the key through the input hook.
;; Also: RDKEYHOOK (UNKN), KEYIN0 (IICREF84)
Hook = $FD18

.endscope


;; The keyboard's input routine, the input hook's default: puts back the character the cursor covered, shows the
;; firmware's cursor and waits for a key.
;;
;; At $FD1B. When its caller takes escape sequences, the escape key starts escape mode, and with the video firmware on
;; Control-U becomes the character under the cursor.
;; In: A = the character under the cursor, Y = <CursorColumn>
;; Out: A = the key, with its high bit set
;; Also: KEYIN (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
KeyboardIn = $FD1B

.scope KeyboardIn

;; Waits until a key is typed, blinking the cursor.
;; Also: DONXTCUR (IICREF84)
Wait = $FD20

;; The key: as it is, when the caller takes no escapes.
;; Also: GOTKEY (IICREF84)
GotKey = $FD25

.endscope


;; Reads a character, performing escape sequences (cursor moves) instead of returning them.
;;
;; At $FD35.
;; Out: A = the character
;; Also: RDCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadCharacter = $FD35

;; Replaces Control-U, the right arrow, with the character under the cursor when the video firmware is on, then turns
;; escapes off (<EndEscapes>): the end of <KeyboardIn>.
;; In: A = the key
;; Out: A = the key, or the character
;; Also: LOOKPICK (IICREF84)
CheckControlU = $FD38

;; Turns escape sequences off and the firmware's control characters on (<MODE_NO_ESCAPES>), until the Monitor's line
;; input reads or echoes the next character.
;;
;; At $FD44, where the firmware calls it.
;; Keeps: A, X, Y
;; Entry:
;;   Pull = pulls A and returns
;; Also: NOESCAPE (IICREF84)
EndEscapes = $FD44

.scope EndEscapes

;; Sets the mode bit, with A pushed.
;; Also: NOESC1 (IICREF84)
Set = $FD45

;; Pulls A and returns.
;; Also: NOESC2 (IICREF84)
Pull = $FD4A

.endscope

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
Echo = $FD4D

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

.scope Commands continued

;; "!": starts the mini-assembler.
Assemble = $FE6C

;; T: traces the program, from A1 when the command gave an address, showing each instruction and the registers.
;;
;; It moves <CommandPosition> back onto the T, so that after each step (<Commands::Step>, which it falls into) the
;; command line runs the T again. The Apple keys slow it down or stop it.
;; Also: TRACE (A2RM78, A2RM79, IIEROM82, IIETRM85)
Trace = $FE6F

;; S: runs one instruction, at A1 when the command gave an address, and shows it and the registers.
;; In: X = 1 when the command gave an address, 0 when not, Address1/Address1High = the address
;; Also: STEPZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
Step = $FE71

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

;; A port, by its slot number.
;; Also: NOTPRT0 (IICREF84)
Port = $FEA7

;; Stores the hook, which on the Enhanced IIe the firmware then finishes.
;; Also: IOPRT2 (A2RM78, A2RM79, IIEROM82, IICREF84)
Store = $FEAB

.endscope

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

.endscope


;; Slot 0's output: turns the video firmware off, goes back to 40 columns, and sets the hook to <ScreenOut>.
;; In: A = 0, X = <OutputHook>, Y = the low byte of <ScreenOut>
;; Also: OPRT0 (IICREF84)
SetScreenHook = $FEC2

.scope Commands continued

;; Control-Y: runs the user's routine, through the jump a program puts at <UserJump>.
;; Also: USR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
User = $FECA

.endscope


;; Does nothing: what is left of the W command, as the IIc has no cassette port.
;;
;; At $FECD.
;; Also: WRITE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
WriteCassette = $FECD

;; Turns the video firmware off: the flags, the older character set, and 40 columns.
;; In: A = <VIDEO_OFF>
;; Keeps: X, Y
;; Entry:
;;   Default = ends with the page of the Monitor's keyboard and screen routines
;; Also: DOPR0 (IICREF84)
TurnVideoFirmwareOff = $FECE

.scope TurnVideoFirmwareOff

;; Slot 0: the page of the Monitor's keyboard and screen routines.
;; Also: IOPRT1 (A2RM78, A2RM79, IIEROM82, IICREF84)
Default = $FEDE

.endscope

;; Moving the cursor along its line, in 40 or 80 columns.
;;
;; Every way returns with A and the flags of the new column.
.scope CursorPosition

;; Moves the cursor a column left.
;; Out: A = the new column, negative = set when it was at column 0
;; Keeps: X, Y
;; Also: DECCH (IICREF84)
Left = $FEE2

;; Moves the cursor to column 0.
;; Out: A = 0
;; Keeps: X, Y
;; Also: CLRCH (IICREF84)
Start = $FEE9

;; Moves the cursor to the column before A: with A = the window's width, to its last column.
;; In: A = the column after it
;; Out: A = the new column
;; Keeps: X, Y
;; Also: WDTHCH (IICREF84)
LeftOfA = $FEEB

;; Moves the cursor to column A.
;; In: A = the column
;; Out: A = the column again, as the firmware keeps it
;; Keeps: X, Y
;; Entry:
;;   SetToPushedY = moves it to column Y, with the caller's Y pushed
;; Also: SETCUR (IICREF84)
SetToA = $FEEC

.endscope

.scope CursorPosition continued
.scope SetToA

;; Moves it to column Y, with the caller's Y pushed.
;; Also: SETCUR1 (IICREF84)
SetToPushedY = $FEEE

.endscope
.endscope

.scope Commands continued

;; A carriage return: ends the command line, after examining the next line when it was alone, and prompts again.
;;
;; It drops the return address of the command line's call to <Commands::RunCommand>, and its high byte, $FF, makes the
;; branch always taken.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: CRMON (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Return = $FEF6

.endscope


;; Does nothing: what is left of the R command, as the IIc has no cassette port.
;;
;; At $FEFD.
;; Also: READ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadCassette = $FEFD

;; The 65C02's opcodes that <FindNewOpcode> looks for, each with its mnemonic's slot in <NewOpcodeSlots>:
;; <Disassembler::Decode>'s hash would give all but $34, $3C and $7C the mnemonic of another instruction.
;;
;; The new opcodes that are not here have a slot of their own in the hash's table, which the 6502's do not use.
;; Also: OPTBL (IICREF84)
NewOpcodes = $FEFE

;; The slot of each of <NewOpcodes> in <MnemonicsLeft> and <MnemonicsRight>, those from <FIRST_NEW_SLOT> on for the
;; mnemonics the 6502 does not have.
;; Also: INDX (IICREF84)
NewOpcodeSlots = $FF15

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

.scope Startup continued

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

