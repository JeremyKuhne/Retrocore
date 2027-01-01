; rom: $F800-$FFFF sha256=7f6152e17034d6263f6423112dbc6a49192dcb31eb5e4293ec8029805cc145e6
; bank: $FF
; a16: $F8C6-$F8C8
; i16: $F8C1-$F8C3
; data: $F88F-$F88F
; data: $F8CE-$F8CF
; data: $F933-$F939
; data: $F988-$F9D1
; data: $FA60-$FA61
; data: $FAA5-$FAA5
; data: $FAFD-$FB1D
; data: $FB2E-$FB2E
; data: $FB55-$FB5A
; data: $FB67-$FB6E
; data: $FBB3-$FBB3
; data: $FBBF-$FBC0
; data: $FBEF-$FBEF
; data: $FC60-$FC61
; data: $FC9B-$FC9B
; data: $FC9D-$FC9D
; data: $FD16-$FD17
; data: $FD2D-$FD2E
; data: $FE1E-$FE1E
; data: $FE2A-$FE2B
; data: $FE58-$FE5D
; data: $FFD0-$FFD0
; data: $FFE3-$FFEF
; data: $FFF3-$FFFF
;; The names of the Apple IIgs's Monitor, ROM 03, $F800-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; The firmware function that prints the character in A in 80 columns, for <Apple2gsMonitor:ScreenOutByWidth>.
FIRMWARE_OUTPUT = 0

;; The offset in a slot's ROM of the last byte of <Startup::DiskSignature> that is compared, $Cn05.
SIGNATURE_LAST = 5

;; What a hexadecimal digit's character is moved by when the digit is 10 to 15: the letters before A, after 9.
LETTER_OFFSET = 7

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; The firmware function that sets the window's width and bottom for 40 or 80 columns and moves the cursor to the
;; bottom line, for <Apple2gsMonitor:SetWindow>.
FIRMWARE_SET_WINDOW = 12

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; What <IdentifyMachine> returns in A: bits that say what the machine has.
MACHINE_FEATURES = 127

;; The firmware function that shows memory from A1 to A2, a line at a time.
FIRMWARE_EXAMINE = 128

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; The firmware function that runs the U command: calls a Toolbox function.
FIRMWARE_CALL_TOOL = 144

;; What <SoftEntryVector>'s high byte is exclusive-ored with to give <SoftEntryCheck> when the vector is valid.
SOFT_ENTRY_CHECK = 165

;; What makes a lowercase letter a capital: its bit 5 cleared.
UPPERCASE_MASK = 223

;; The key that takes back a character on the Apple IIgs's keyboard, with its high bit set.
KEY_DELETE = 255

;; The Monitor's commands: their keys, their routines, and what those share.
;;
;; <CommandLine> reads each number and the character after it with <ReadCommandNumber>, finds the character in
;; <Commands::Keys>, and runs its routine through <Commands::RunCommand>. Each routine's address minus one must be in
;; page $FE (<Commands::Routines>). It is entered with A = <CommandMode>, the command that was waiting for this number,
;; or 0 for none, and the byte itself cleared; X = 1 when a number came before the command and 0 when none did; and
;; Y = 0.
.scope Commands

;; The page of every command routine's address minus one, which <Commands::RunCommand> pushes.
COMMAND_PAGE = 254

.endscope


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

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; Where DOS and ProDOS put a jump to their warm start.
WarmStartJump = $03D0

;; Calls <Apple2gsMonitor:CharacterOut> in bank $00 for firmware that runs in this bank.
CallCharacterOut = $A9D1

;; Calls <ScreenOut> in bank $00 for firmware that runs in this bank.
CallScreenOut = $A9D6

;; Calls <Apple2gsMonitor:ResetScreenAndHooks> in bank $00 for firmware that runs in this bank.
CallResetScreen = $A9F3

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

;; The Toolbox's dispatcher: calls the function whose number is in X, in native mode with 16-bit registers.
;; Also: DISPATCH1 (IIGSFR87)
ToolDispatcher = $E10000

;; The vector of the Monitor's Control-Y command, a JML that a program may change; at first it goes back to
;; <Apple2gsMonitor:Commands::UserFromVector>.
;; Also: CTRLYVECTOR (IIGSFR87)
UserCommandVector = $E100A0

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

;; The bank of the address before a command's "<", or of the number just typed.
TypedBank = $E1013E

;; The bank of a command's destination, which "<" sets: the bank of <Address4>.
DestinationBank = $E1013F

;; Bit 7: whether the Option key was down when the firmware reset the keyboard.
;;
;; The Monitor's commands use the byte for a number's fourth byte later.
OptionKeyAtPowerUp = $E10141

;; The heartbeat task that copies text page two, for <Apple2gsMonitor:ToggleTextPage2Copy>. The firmware builds it in
;; memory at reset.
TextPage2Task = $E10170

;; A JML in memory to the firmware's dispatcher, which runs the function whose number is in Y;
;; <SetFirmwareVectors> puts it there.
DispatchFunction = $E10198

;; Bits 7-6 of a byte of the ADB microcontroller's memory, $E8, which ROM 03 reads at power-up.
MicrocontrollerFlags = $E101A5

;; Where the AppleTalk network is: 0 for nowhere, 1 for the printer port and 2 for the modem port.
NetworkPort = $E101C1

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FE0010

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as
;; <Apple2gsMonitor:DispatchFunction>.
SetFirmwareVectors = $FF7600

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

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
Plot = $FFF800

.endscope

.scope LowRes continued
.scope Plot

;; Stores the nibble mask for the row's half of each byte.
;; Also: RTMASK (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetMask = $FFF80C

;; Plots a block in the row the last <Plot> set up, at another column.
;;
;; At $F80E.
;; In: Y = the column (0-39), LowResBase/LowResBaseHigh = as <Plot> left them, PlotMask = as <Plot> left it,
;;   PlotColor = the color in both nibbles
;; Keeps: X, Y, carry
;; Also: PLOT1 (A2RM78, A2RM79, IIEROM82, IICREF84)
SameRow = $FFF80E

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
HorizontalLine = $FFF819

.endscope

.scope LowRes continued
.scope HorizontalLine

;; Plots the next column, until the rightmost.
;; Also: HLINE1 (A2RM78, A2RM79, IIEROM82, IICREF84)
Loop = $FFF81C

.endscope
.endscope

.scope LowRes continued

;; The next row of <VerticalLine>'s line, which goes on into it; two bytes before its entry.
;;
;; In: A = the row just plotted, carry = clear
;; Also: VLINEZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextVerticalRow = $FFF826

;; Draws a vertical lo-res line in the current color.
;;
;; At $F828. A line whose bottom is above its top plots only the top.
;; In: A = the top row, Y = the column (0-39), VerticalLineEnd = the bottom row, PlotColor = the color in both nibbles
;; Out: A = VerticalLineEnd (when it is below the top), carry = set
;; Keeps: X, Y
;; Entry:
;;   Done = the return the lo-res lines share: <HorizontalLine> ends here too
;; Also: VLINE (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
VerticalLine = $FFF828

.endscope

.scope LowRes continued
.scope VerticalLine

;; The return the lo-res lines share: <HorizontalLine> ends here too.
;; Also: RTS1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Done = $FFF831

.endscope
.endscope

.scope LowRes continued

;; Clears the whole lo-res screen, all 48 rows, to black.
;;
;; At $F832.
;; Out: PlotColor = 0, VerticalLineEnd = 47, Y = $FF
;; Keeps: X
;; Also: CLRSCR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Clear = $FFF832

;; Clears the top 40 lo-res rows to black, leaving the mixed screen's four text lines.
;;
;; At $F836.
;; Out: PlotColor = 0, VerticalLineEnd = 39, Y = $FF
;; Keeps: X
;; Entry:
;;   Rows = clears rows 0 to Y to black, a column at a time; <Clear> enters here
;; Also: CLRTOP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ClearTop = $FFF836

.endscope

.scope LowRes continued
.scope ClearTop

;; Clears rows 0 to Y to black, a column at a time; <Clear> enters here.
;;
;; In: Y = the bottom row
;; Out: PlotColor = 0, VerticalLineEnd = the bottom row, Y = $FF
;; Keeps: X
;; Also: CLRSC2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Rows = $FFF838

;; Draws one column's line in black, from the right edge to the left.
;; Also: CLRSC3 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
NextColumn = $FFF83C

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
RowAddress = $FFF847

.endscope

.scope LowRes continued
.scope RowAddress

;; Adds four times the third, which makes it times $28 with the eight already there; the odd line's $80 shifts out.
;; Also: GBCALC (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
StoreLow = $FFF856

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
NextColor = $FFF85F

;; Sets the lo-res color.
;;
;; At $F864.
;; In: A = the color number (0-15; the high nibble is ignored)
;; Out: PlotColor = the color in both nibbles, A = the same
;; Keeps: X, Y
;; Also: SETCOL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
SetColor = $FFF864

;; Reads the color of one lo-res block.
;;
;; At $F871.
;; In: A = the row (0-47), Y = the column (0-39)
;; Out: A = the color number (0-15), LowResBase/LowResBaseHigh = the base address of the row's text line
;; Keeps: X, Y
;; Entry:
;;   Nibble = takes the high or low nibble of a byte; Monitor.asm's <Monitor:Disassembler::Decode> uses it too
;; Also: SCRN (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
ReadColor = $FFF871

.endscope

.scope LowRes continued
.scope ReadColor

;; Takes the high or low nibble of a byte; Monitor.asm's <Monitor:Disassembler::Decode> uses it too.
;;
;; In: A = the byte, carry = set for the high nibble, clear for the low
;; Out: A = the nibble (0-15), zero = set when it is 0
;; Keeps: X, Y
;; Also: SCRN2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
Nibble = $FFF879

;; Keeps the low nibble.
;; Also: RTMSKZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
LowNibble = $FFF87F

.endscope
.endscope


;; Sets the data bank for the firmware in this bank to $E1, where its memory is.
;;
;; At $F882, a near call for code in this bank. It pushes two bytes at once, and pulls both into the data bank. In ROM
;; 00 the first one pulled is 0, and the second $E1; in the others both are $E1.
;; Keeps: A, X, Y, carry
SetFirmwareDataBank = $FFF882

;; Reads a number and the character after it from the input line, through the firmware, for <CommandLine>.
;;
;; It starts at <CommandPosition> in <InputBuffer>. Numbers have up to 8 digits, a bank and a slash may come before an
;; address, and text in apostrophes is a number.
;; Out: A = the character's code, as <Commands::Keys> holds it, Y = the index after it
ReadCommandNumber = $FFF888

;; Gets the length of the instruction at <ProgramCounter>/<ProgramCounterHigh>, for a 6502.
;;
;; At $F88C. The Firmware Reference calls it INSDS1.2.
;; In: X = the index of the instruction from <ProgramCounter>, normally 0
;; Out: OperandLength = the bytes after the opcode, 0 for BRK and for an opcode the 6502 does not have, Y = 0
;; Uses: A, X
;; Entry:
;;   Opcode6502 = gets the length for the opcode in A, for a 6502
;;   Opcode65816 = gets the length for the opcode in A, for a 65C816
GetInstructionLength = $FFF88C

.scope GetInstructionLength

;; Gets the length for the opcode in A, for a 6502.
;;
;; At $F88E.
;; In: A = the opcode
;; Out: OperandLength = the bytes after it, 0 for BRK and for an opcode the 6502 does not have, Y = 0
;; Uses: A, X
;; Also: INSDS2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Opcode6502 = $FFF88E

;; Gets the length for the opcode in A, for a 65C816.
;;
;; At $F890.
;; In: A = the opcode
;; Out: OperandLength = the bytes after it, 1 for BRK, Y = 0
;; Uses: A, X
;; Also: GET816LEN (IIGSFR87)
Opcode65816 = $FFF890

.endscope


;; Prints a character through the output hook, for firmware that runs in this bank.
;;
;; At $F894.
;; In: A = the character
FarCharacterOut = $FFF894

;; Prints a character on the screen, for firmware that runs in this bank.
;;
;; At $F897.
;; In: A = the character
FarScreenOut = $FFF897

;; Rings the bell when the machine is reset, whatever the output hook holds.
;;
;; <CallFirmware> follows, with its function's number for the bell's tone, $A0.
ResetBell = $FFF89A

;; Runs a function of the firmware: goes to native mode with 8-bit registers and the fast speed, calls the firmware's
;; dispatcher in its own bank, and puts the speed and emulation mode back.
;;
;; The function gets A and X as they were, and what it returns in A, X, Y and the carry comes back to the
;; caller, with N and Z for A.
;; In: Y = the function's number
;; Entry:
;;   EmulationReturn = goes back to emulation mode, keeps the flags, and returns
;; Also: GOTOCX (IIEROM82, IIETRM85)
CallFirmware = $FFF89C

.scope CallFirmware

;; Goes back to emulation mode, keeps the flags, and returns. Firmware that calls a routine in bank $00 comes back
;; to emulation mode here.
EmulationReturn = $FFF8B5

.endscope


;; Clears main memory from $0800 to $BFFF, for <Startup::PrepareMachine>.
;;
;; The block move copies each byte to the one after it, so the 0 in the first one fills them all. The move
;; leaves the data bank 0.
ClearMemory = $FFF8BA

;; Disassembles and prints the instruction at <ProgramCounter>/<ProgramCounterHigh>, in bank $00.
;;
;; At $F8D0.
;; Uses: A, X, Y
;; Also: INSTDSP (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
PrintInstruction = $FFF8D0

;; Goes to native mode, keeps the flags, and returns with rtl: how firmware that called a routine in bank $00 gets
;; back.
;;
;; At $F8D4. The firmware pushes its own return address, then this one, so that the routine's rts comes here.
;; Keeps: A, X, Y
NativeReturn = $FFF8D4

;; Reads the line of an AppleSoft HLIN in double lo-res: two endpoints and AT with the row.
;;
;; At $F8D9, which AppleSoft calls. The first endpoint is checked here. The second is compared too, but nothing acts on
;; it: AppleSoft checks the higher endpoint later.
;; Out: BasicLineStart, HorizontalLineEnd, VerticalLineEnd = as <BasicOrderLine> leaves them
ReadHorizontalLine = $FFF8D9

;; Taking the machine from reset or power-up to a program: the reset handler, power-up and their data, and the older
;; reset sequence to the Monitor.
.scope Startup

;; Prepares the machine at power-up: clears memory, shows its name, and starts the hardware and the Toolbox. With the
;; Option key down it then shows the startup menu, and starts again when the menu is done.
;;
;; The ROM 03 machine ignores the Option key while bit 6 of `MicrocontrollerFlags` is set.
PrepareMachine = $FFF8F4

;; Starts the machine from the AppleTalk network, on the port that the Control Panel gave it, or shows that there is no
;; startup device.
StartNetwork = $FFF920

.endscope


;; Reads the state of annunciator 3, for AppleSoft, which has double lo-res only while it is off.
;;
;; At $F93A, which AppleSoft calls.
;; Out: A = bit 7 set when the annunciator is on
;; Keeps: X, Y
ReadAnnunciator3 = $FFF93A

;; Prints Y and X as four hexadecimal digits, Y first.
;;
;; At $F940.
;; In: Y = the high byte, X = the low byte
;; Keeps: X, Y
;; Entry:
;;   AX = prints A and X as four hexadecimal digits
;;   X = prints X as two hexadecimal digits
;; Also: PRNTYX (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
PrintYX = $FFF940

.scope PrintYX

;; Prints A and X as four hexadecimal digits, A first.
;;
;; At $F941.
;; In: A = the high byte, X = the low byte
;; Keeps: X, Y
;; Also: PRNTAX (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
AX = $FFF941

;; Prints X as two hexadecimal digits.
;;
;; At $F944.
;; In: X = the byte
;; Keeps: X, Y
;; Also: PRNTX (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
X = $FFF944

.endscope


;; Prints three blanks.
;;
;; At $F948.
;; Out: X = 0, A = a blank
;; Keeps: Y
;; Entry:
;;   XBlanks = prints X blanks
;; Also: PRBLNK (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
PrintThreeBlanks = $FFF948

.scope PrintThreeBlanks

;; Prints X blanks, 256 for 0.
;;
;; At $F94A.
;; In: X = the count
;; Out: X = 0, A = a blank
;; Keeps: Y
;; Also: PRBL2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
XBlanks = $FFF94A

;; Prints A, then blanks for the rest of X's count.
;; In: A = the character, with its high bit set, X = the count, 0 for 256
;; Out: X = 0
;; Also: PRBL3 (A2RM78, A2RM79, IIEROM82, IIETRM85)
Print = $FFF94C

.endscope


;; Computes the address after the instruction at <ProgramCounter>/<ProgramCounterHigh>, without changing it.
;;
;; At $F953.
;; In: OperandLength = the bytes after the opcode
;; Out: A = the address's low byte, Y = its high byte
;; Uses: X
;; Entry:
;;   AddLength = adds <OperandLength> and the carry
;;   AddA = adds A, a signed byte, and the carry
;; Also: PCADJ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
NextInstruction = $FFF953

.scope NextInstruction

;; Adds <OperandLength> and the carry to the address in PC.
;; Also: PCADJ2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
AddLength = $FFF954

;; Adds A, a signed byte, and the carry to the address in PC.
;; Also: PCADJ3 (A2RM78, A2RM79, IIEROM82, IIETRM85)
AddA = $FFF956

;; Also: PCADJ4 (A2RM78, A2RM79, IIEROM82, IIETRM85)
Add = $FFF95C

;; Also: RTS2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
Done = $FFF961

.endscope


;; Turns the copying of text page two to the screen's memory on, or off when it is on.
;;
;; At $F962. The Mega II shows text page two from bank $E0, and the hardware copies what is written to page one there,
;; but not to page two. The firmware's heartbeat task copies page two at every vertical blanking interrupt instead. The
;; interrupts stay on when the copying is turned off. In ROM 03 the firmware's function does it, and on a machine whose
;; hardware can copy page two too, it turns that on or off instead.
;; Uses: A, X, Y
;; Also: TEXT2COPY (IIGSFR87)
ToggleTextPage2Copy = $FFF962

;; Shadows text page two with the hardware, as <ToggleTextPage2Copy> left it.
;;
;; At $F967.
;; Uses: A, X, Y
UpdateTextPage2Shadow = $FFF967

;; Gets an instruction's length from its opcode, for a 65C816 with the carry clear or a 6502 with it set: the end of
;; <GetInstructionLength>.
;; In: A = the opcode, carry = the processor
;; Out: OperandLength = the bytes after the opcode, Y = as the caller had it
;; Entry:
;;   CallKeepingY = runs the firmware function in Y, then pulls the caller's Y
InstructionLength = $FFF96C

.scope InstructionLength

;; Runs the firmware function in Y, then pulls the caller's Y. <Commands::Arithmetic> comes here.
;; In: Y = the function's number, the caller's Y pushed
CallKeepingY = $FFF973

.endscope


;; Finds whether the character just printed became the cursor (Control-^), and forgets it.
;;
;; <LineInput::Echo> calls it, so that such a character stays out of the line.
;; Out: carry = set when it did, OutputState = 0 when it did
;; Keeps: A, X, Y
CheckCursorTaken = $FFF978

.scope Commands continued

;; The command keys, as <ReadCommandNumber> returns them.
;; Also: CHRTBL (A2RM78, A2RM79, IIEROM82, IIETRM85)
Keys = $FFF988

;; Each command's routine: the low byte of its address minus one, in <Commands::COMMAND_PAGE>.
;; Also: SUBTBL (A2RM78, A2RM79, IIEROM82, IIETRM85)
Routines = $FFF9AD

.endscope

.scope Startup continued

;; Tells the AppleTalk network of a reset, then restores the slots and the speed.
;;
;; <Startup::WarmStart> calls it before it goes on with a program, and <Startup::FixSoftEntry> before `BASIC`.
RestoreMachine = $FFF9D2

;; Lets the ADB microcontroller's data interrupt, puts the Control Panel's slot settings in <SlotRomSelect>, and gives
;; the speed register the program's speed and the slots whose disk motors slow the machine down: those of 4 to 7 with a
;; Disk II controller.
RestoreSlotsAndSpeed = $FFF9DB

;; Finds whether the Control Panel asks for 80 columns and slot 3 has the 80-column firmware.
;; Out: zero = set when both are so
;; Uses: A, X
CheckColumnSetting = $FFFA24

;; Finds whether slot 3 has firmware that follows the Pascal 1.1 protocol, as the 80-column firmware does.
;; Out: zero = set when it does
;; Uses: A, X
CheckSlot3Rom = $FFFA2C

.endscope


;; The Monitor's interrupt entry, from the earlier Apple IIs: goes to the firmware's interrupt handler.
;;
;; At $FA40. The interrupt vectors point at the handler, <InterruptEntry>, so only code that jumps here by address comes
;; this way, with the stack as the interrupt left it.
;; Also: IRQ (A2RM78, A2RM79, IIEROM82, IIETRM85), OLDIRQ (IIGSFR87)
Interrupt = $FFFA40

;; Enters the Monitor with a beep, after restoring the slots and the speed: the end of <EnterMonitor> and
;; <ShowBreak>.
BeepAndEnter = $FFFA43

;; Handles a BRK as the earlier Apple IIs do: saves the 6502's registers, sets <ProgramCounter>/<ProgramCounterHigh>
;; from the return address on the stack, then jumps through <BreakVector>.
;;
;; At $FA4C.
;; In: SavedA = the program's A, the stack as the BRK left it
;; Out: SavedA..SavedStatus = the program's registers, SavedStackPointer = its S less 4 (its return address and the
;;   JSR's still on the stack), ProgramCounter/ProgramCounterHigh = the address after the BRK and its signature byte
;; Also: BREAK (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Break = $FFFA4C

;; The default BRK handler: shows the instruction and the 65C816's registers, which the firmware's interrupt handler
;; saved, and enters the Monitor.
;;
;; At $FA59, reached through <BreakVector>.
;; Also: XBRK (A2RM78, A2RM79), OLDBRK (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ShowBreak = $FFFA59

.scope Startup continued

;; The reset handler: puts the machine's switches back, then goes on with the program that set the soft entry vector, or
;; powers up.
;;
;; At $FA62, where the reset vector points. When <SoftEntryCheck> shows that a program set the soft entry vector
;; (<SoftEntryVector>), it jumps through it; the first time it holds BASIC's cold start it is changed to the warm start,
;; so later resets keep the program. Otherwise this is a power-up (<Startup::PowerUp>).
;;
;; A program that jumps here must be in emulation mode with the direct page, the data bank and the program bank 0.
;; Also: RESET (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Reset = $FFFA62

.endscope

.scope Startup continued
.scope Reset

;; Rings the bell, then checks the soft entry vector.
;; Also: NEWMON (A2RM79, IIEROM82, IIETRM85)
Forty = $FFFA87

.endscope
.endscope

.scope Startup continued

;; Power-up: prepares the machine (<Startup::PrepareMachine>), sets the vectors to their defaults, then starts the
;; device the Control Panel names, or the first disk controller from slot 7 down.
;;
;; At $FAA6. With nothing to start, it shows "Check startup device!".
;; Entry:
;;   TryBelow = starts looking below the slot page in A
;;   NextSlot = tries the next slot down
;; Also: PWRUP (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
PowerUp = $FFFAA6

.endscope

.scope Startup continued
.scope PowerUp

;; Sets the vectors to their defaults.
;; Also: SETPG3 (A2RM79, IIEROM82, IIETRM85)
SetVectors = $FFFAA9

;; Copies a byte of the defaults to <BreakVector>, <SoftEntryVector> and <SoftEntryCheck>, from the last.
;; Also: SETPLP (A2RM79, IIEROM82, IIETRM85)
CopyVector = $FFFAAB

;; Starts looking below the slot page in A.
;; In: A = the page above the first slot to try
TryBelow = $FFFAB6

;; Tries the next slot down; past slot 1, there is no device.
;;
;; At $FABA.
;; In: SlotPointer = 0, LOC1 = the page of the slot above
;; Also: SLOOP (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
NextSlot = $FFFABA

;; Compares the slot's ROM with <Startup::DiskSignature>, from $Cn05 down to $Cn01.
;; Also: NXTBYT (A2RM79, IIEROM82, IIETRM85)
CompareByte = $FFFAC9

.endscope
.endscope


;; Shows the registers that a BRK or <SaveRegisters> saved, with the machine state: A, X, Y, S, D, P, the banks, the
;; modes and the switches.
;;
;; At $FAD7.
;; Uses: A, X, Y
;; Also: REGDSP (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ShowRegisters = $FFFAD7

.scope Startup continued

;; Goes on with the program that set the soft entry vector.
;; Also: NOFIX (A2RM79, IIEROM82, IIETRM85)
WarmStart = $FFFADB

;; Starts the device that the Control Panel's startup setting names, or scans the slots for 0.
;;
;; A slot is tried first, and when it has nothing to start, the slots below it. Slot 7 with its built-in ROM is the
;; AppleTalk network's in ROMs 00 and 01; ROM 03 has a setting for the network. The RAM disk and the ROM disk start
;; through slot 5's SmartPort.
;; Entry:
;;   Slot = starts the slot in A
StartSelected = $FFFAE1

.endscope

.scope Startup continued
.scope StartSelected

;; Starts the slot in A, or one below it.
;; In: A = the slot, 1 to 7
Slot = $FFFAEF

.endscope
.endscope

.scope Startup continued

;; Shows that there is no device to start, and waits for a reset.
NoDevice = $FFFAF8

;; Runs the firmware function in Y, for the routines near here.
;; In: Y = the function's number
RunFunction = $FFFAFA

;; The power-up defaults for $03F0-$03F4: <BreakVector> = <ShowBreak>, <SoftEntryVector> = BASIC's cold start
;; (<BasicColdStart>), and <SoftEntryCheck> to match.
;; Also: PWRCON (A2RM79, IIEROM82, IIETRM85)
PowerUpVectors = $FFFAFD

;; The disk controller signature, compared at $Cn01, $Cn03 and $Cn05: every other byte. The bytes after the fifth are
;; from the first Monitor with it, and are not compared.
;; Also: DISKID (A2RM79, IIEROM82, IIETRM85)
DiskSignature = $FFFB02

;; The Apple IIe's title, "Apple ][". Nothing here uses it: <Startup::ShowTitle> shows the machine's own name.
;; Also: TITLE (A2RM79, IIEROM82, IIETRM85)
OldTitle = $FFFB09

.endscope

;; Escape mode: the escape commands, the cursor keys that keep escape mode on, and the loop that reads them.
.scope Escape

;; The cursor commands of the escape-mode keys I, J, K and M, for <Escape::CursorKey>: D (up), B (left), A (right) and
;; C (down). L's byte and the three after M are not used.
;; Also: XLTBL (A2RM79, IIEROM82, IIETRM85)
CursorKeyCommands = $FFFB11

.endscope


;; The names of the 6502's registers, "AXYPS".
;;
;; At $FB19. The Monitor does not use them; other programs may.
;; Also: RTBL (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
RegisterNames = $FFFB19

;; Reads a game paddle.
;;
;; At $FB1E.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Keeps: X
;; Entry:
;;   Waiting = waits first until the paddle's timer runs
;; Also: PREAD (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ReadPaddle = $FFFB1E

.scope ReadPaddle

;; Waits until the paddle's timer runs, then reads it.
;;
;; At $FB21. The Firmware Reference says that it checks that the timer has run out, but the test is the other way
;; about (<WaitForPaddle>).
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Keeps: X
;; Also: PREAD4 (IIGSFR87)
Waiting = $FFFB21

.endscope

.scope Startup continued

;; Starts the machine from the RAM disk, the ROM disk or the network.
;; In: A = the startup setting, 8 or more
StartBuiltIn = $FFFB24

.endscope


;; Calls <ResetScreenAndHooks> in bank $00, for firmware that runs in this bank.
FarResetScreen = $FFFB2B

;; Sets text mode with a full window, and the lo-res and page-one switches for later graphics; clears <SavedStatus>.
;;
;; At $FB2F.
;; Out: SavedStatus = 0
;; Keeps: X
;; Also: INIT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
InitDisplay = $FFFB2F

;; Sets text mode with a full window.
;;
;; At $FB39.
;; Keeps: X
;; Also: SETTXT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetText = $FFFB39

;; Sets mixed lo-res graphics with four text lines, and clears the graphics area.
;;
;; At $FB40. The text window is the four lines below the graphics.
;; Keeps: X
;; Also: SETGR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetGraphics = $FFFB40

;; Sets the text window from line A down, as wide as the screen, and moves the cursor to the bottom line.
;;
;; At $FB4B.
;; In: A = the window's top line
;; Out: WindowTop = A, WindowLeft = 0, WindowWidth = 40 or 80, WindowBottom = 24, CV = the bottom line
;; Keeps: X
;; Entry:
;;   WidthAndBottom = sets the window's width and bottom only
;; Also: SETWND (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetWindow = $FFFB4B

.scope SetWindow

;; Sets the window's width and bottom, and moves the cursor to the bottom line.
;;
;; At $FB51.
;; Out: WindowWidth = 40 or 80, WindowBottom = 24, CV = the bottom line
;; Keeps: X
;; Also: SETWND2 (IIGSFR87)
WidthAndBottom = $FFFB51

.endscope


;; What <IdentifyMachine> returns: three words, whose low bytes it loads into A, X and Y. A is <MACHINE_FEATURES>, X is
;; 0, and Y is the ROM's version.
MachineIdentity = $FFFB55

;; Moves the cursor to a line.
;;
;; At $FB5B.
;; In: A = the line, 0-23
;; Out: CV = A, TextBase/TextBaseHigh = its base address (<VerticalTab>)
;; Keeps: X
;; Also: TABV (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
VerticalTabTo = $FFFB5B

.scope Startup continued

;; Clears the screen and shows "Apple IIgs" at the top center.
;;
;; At $FB60. ROM 01 shows the copyright notices and the ROM's version too.
;; Also: APPLEII (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ShowTitle = $FFFB60

;; The offsets in a slot's ROM where <Startup::MouseSignature> is compared. The firmware's power-up looks for the
;; mouse's firmware in the slots, and clears the byte at $07F8 plus its slot.
MouseSignatureOffsets = $FFFB67

;; What the mouse's firmware has at <Startup::MouseSignatureOffsets>; the last byte is the mouse's own.
MouseSignature = $FFFB6B

.endscope


;; Makes the soft entry vector valid: <SoftEntryCheck> = <SoftEntryVector>'s high byte exclusive-ored with $A5. Call it
;; after changing the vector.
;;
;; At $FB6F.
;; Out: SoftEntryCheck = the check byte for <SoftEntryVector>'s current high byte, A = the same
;; Keeps: X, Y, carry
;; Also: SETPWRC (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ValidateSoftEntry = $FFFB6F

;; Screen output with the Control-S pause: when A is a carriage return and the user has typed Control-S, waits for
;; another key before printing. Then prints A (<ScreenOutDirect>).
;;
;; At $FB78.
;; In: A = the character
;; Uses: A, Y
;; Keeps: X
;; Entry:
;;   WaitForKey = waits for a key, then prints A
;; Also: VIDWAIT (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ScreenOutPausing = $FFFB78

.scope ScreenOutPausing

;; Waits for a key and clears the strobe, except for Control-C, which stays in the keyboard latch for the program to
;; see. Then prints A.
;;
;; At $FB88.
;; Also: KBDWAIT (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
WaitForKey = $FFFB88

;; Prints the character.
;; Also: NOWAIT (A2RM79, IIEROM82, IIETRM85)
Print = $FFFB94

.endscope

.scope Escape continued

;; Performs a cursor key's command, reads the next key, and goes on in escape mode (<Escape::NextKey>).
;;
;; The keys I, J, K and M become the commands D, B, A and C (<Escape::CursorKeyCommands>).
;; In: A = I, J, K or M
;; Also: ESCNOW (A2RM79, IIETRM85)
CursorKey = $FFFB96

;; Handles a key in escape mode: I, J, K and M move the cursor and keep escape mode on; any other key is performed once
;; and ends it.
;; In: A = the key
;; Also: ESCNEW (A2RM79, IIEROM82, IIETRM85)
NextKey = $FFFBA0

;; Performs a key of escape mode: 8 turns 80 columns on (<Escape::TurnOnFirmware>), and the others are
;; <Escape::Command>'s.
;; In: A = the key
;; Also: ESCOLD (A2RM79, IIEROM82, IIETRM85)
Perform = $FFFBAC

.endscope


;; The model identification byte: $06, as on the IIe.
;;
;; At $FBB3. Programs tell the Apple IIgs from the Enhanced IIe with <IdentifyMachine>.
;; Also: VERSION (IIEROM82, IIETRM85, IIGSFR87), F8VERSION (IIEROM82, IIETRM85)
ModelId = $FFFBB3

.scope Escape continued

;; Escape 8: turns the 80-column firmware on, when slot 3 has it, by printing a character for
;; <CheckOutputState> to act on. When slot 3 does not have it, <Escape::Command> gets a byte of that slot's ROM in place
;; of the key.
TurnOnFirmware = $FFFBB4

.endscope


;; The first of the identification bytes that mark an Enhanced IIe or later: 0.
;;
;; At $FBBF.
;; Also: ZIDBYTE2 (IIGSFR87)
EnhancedId = $FFFBBF

;; The second of the identification bytes that mark an Enhanced IIe or later: $E0.
;;
;; At $FBC0.
;; Also: ZIDBYTE (IIGSFR87)
EnhancedId2 = $FFFBC0

;; Computes a text line's base address on page one, in 40 columns.
;;
;; At $FBC1.
;; In: A = the line, 0-23
;; Out: TextBase/TextBaseHigh = the line's address, A = its low byte, carry = clear
;; Keeps: X, Y
;; Also: BASCALC (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
BaseAddress = $FFFBC1

.scope BaseAddress

;; Stores the low byte and multiplies its third by five.
;; Also: BASCLC2 (A2RM79, IIEROM82, IIETRM85)
StoreLow = $FFFBD0

.endscope


;; Rings the bell when A is Control-G: the pitch and volume are the Control Panel's.
;;
;; At $FBD9, BELL1 in the earlier manuals; the Firmware Reference gives that name to <RingBell::Always>.
;; <ScreenOutDirect> sends here every control character it does not perform itself; all but Control-G are ignored.
;; In: A = the character
;; Keeps: X
;; Entry:
;;   Always = rings the bell whatever A holds
RingBell = $FFFBD9

.scope RingBell

;; Rings the bell whatever A holds.
;;
;; At $FBDD.
;; Keeps: X
;; Also: BELL1 (IIGSFR87)
Always = $FFFBDD

;; Rings the bell. The earlier Monitors started their tone here with a count in Y, which is ignored.
;;
;; At $FBE4.
;; Keeps: X
;; Also: BELL2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Tone = $FFFBE4

.endscope


;; Waits until a game paddle's timer runs, then reads it.
;;
;; A paddle's input is 1 while its timer runs, as it always does with no paddle connected, and 0 once it has run out.
;; With a paddle connected and its timer run out, this waits for ever: nothing here starts the timer.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Keeps: X
WaitForPaddle = $FFFBE6

;; Reads a game paddle at the slow speed, through the firmware.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Keeps: X
StartPaddle = $FFFBEB

;; Stores a character at the cursor, then moves the cursor right.
;;
;; At $FBF0.
;; In: A = the character, as the screen shows it
;; Keeps: X
;; Also: STORADV (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
StoreAndAdvance = $FFFBF0

;; Moves the cursor right; at the window's right edge, starts a new line.
;;
;; At $FBF4.
;; Keeps: X
;; Entry:
;;   Done = the return that <CursorUp>, <RingBell> and <Escape::Command> share
;; Also: ADVANCE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
AdvanceCursor = $FFFBF4

.scope AdvanceCursor

;; The return that <CursorUp>, <RingBell> and <Escape::Command> share.
;; Also: RTS3 (A2RM78, A2RM79, IIEROM82, IIETRM85)
Done = $FFFBFC

.endscope


;; Prints a character at the cursor, or performs Return, line feed, backspace or the bell.
;;
;; At $FBFD. Characters below $80 are stored as they are (inverse and flashing); other control characters go to
;; <RingBell>, which ignores all but Control-G, after <CheckCursorCommand> has taken Control-^. <CheckOutputState> takes
;; the character first, and may keep it.
;; In: A = the character
;; Keeps: X
;; Entry:
;;   Checked = prints a character, after <CheckOutputState>
;; Also: VIDOUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ScreenOutDirect = $FFFBFD

.scope ScreenOutDirect

;; Prints a character, after <CheckOutputState>.
;; In: A = the character, carry = set when it is $A0 or more
Checked = $FFFBFF

.endscope


;; Moves the cursor left; at the window's left edge, to the end of the line above.
;;
;; At $FC10.
;; Keeps: X, Y
;; Also: BS (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Backspace = $FFFC10

;; Moves the cursor up a line unless it is on the window's top line.
;;
;; At $FC1A.
;; Keeps: X
;; Also: UP (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87), CURSUP (A2RM78)
CursorUp = $FFFC1A

;; Sets <TextBase>/<TextBaseHigh> for the cursor's line, <CV>.
;;
;; At $FC22.
;; Keeps: X, Y
;; Also: VTAB (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
VerticalTab = $FFFC22

;; Sets <TextBase>/<TextBaseHigh> for a line, offset by the window's left edge.
;;
;; At $FC24.
;; In: A = the line
;; Out: TextBase/TextBaseHigh = the line's address, A = its low byte
;; Keeps: X, Y
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
;; Also: VTABZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetLineBase = $FFFC24

.scope SetLineBase

;; Goes to the firmware function in Y; the routines around it branch here too.
;; Also: XGOTOCX (IIEROM82)
ToFirmware = $FFFC29

.endscope

.scope Escape continued

;; Performs an escape command: @ clears the window (<Home>), A, B, C and D move the cursor right, left, down and up, E
;; clears to the end of the line and F to the end of the window. Other keys do nothing.
;;
;; At $FC2C.
;; In: A = the key, carry = set
;; Also: ESC1 (A2RM78, IIEROM82, IIETRM85)
Command = $FFFC2C

.endscope


;; Clears from the cursor to the end of the window.
;;
;; At $FC42.
;; Keeps: X
;; Also: CLREOP (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ClearToEndOfWindow = $FFFC42

;; Prints a character on the screen: in 80 columns through the firmware, otherwise with the Control-S pause
;; (<ScreenOutPausing>). The end of <ScreenOutNoInverse>.
;;
;; At $FC46.
;; In: A = the character as given, Y = the character to print, SavedOutputY = the caller's Y
;; Out: Y = SavedOutputY
;; Keeps: X
ScreenOutByWidth = $FFFC46

;; Clears the window and puts the cursor at its top left.
;;
;; At $FC58.
;; Keeps: X
;; Also: HOME (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Home = $FFFC58

;; Goes to <CheckOutputState> with the character in the accumulator's high byte.
;; In: A = the character
ToCheckOutputState = $FFFC5C

;; Moves the cursor to the start of the next line.
;;
;; At $FC62.
;; Keeps: X
;; Also: CR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
CarriageReturn = $FFFC62

;; Moves the cursor down a line, scrolling the window at its bottom.
;;
;; At $FC66.
;; Keeps: X
;; Also: LF (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
LineFeed = $FFFC66

;; Scrolls the text window up one line and clears the bottom line.
;;
;; At $FC70.
;; Keeps: X
;; Also: SCROLL (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Scroll = $FFFC70

;; The end of <ScreenOut>: applies <InverseMask> to a printable character, then prints it.
;; In: A = the character, carry = clear for a control character; the character pushed
;; Also: DOCOUT1 (IIETRM85)
ApplyInverse = $FFFC74

.scope ApplyInverse

;; Prints it, its push already done.
;; Also: DOCOUT2 (IIETRM85)
Print = $FFFC78

.endscope


;; The end of <Backspace> at the window's left edge: moves the cursor to the last column of the line above.
;;
;; The caller's Y is on the stack.
BackToLineAbove = $FFFC7B

;; Performs Control-^, which makes the next character printed the cursor; leaves other control characters to <RingBell>.
;; In: A = the character
CheckCursorCommand = $FFFC85

;; Sets <OutputState> to <TAKE_CURSOR>.
;; Keeps: X, Y
;; Entry:
;;   TurnOn80Next = sets <OutputState> to <TURN_ON_80>
;;   Store = sets <OutputState> to A
SetOutputState = $FFFC8C

.scope SetOutputState

;; Sets <OutputState> to <TURN_ON_80>.
TurnOn80Next = $FFFC90

;; Sets <OutputState> to A.
;; In: A = the state
Store = $FFFC92

.endscope


;; Prints the address in PC and decodes its instruction, through the firmware. Nothing here comes this way.
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
;; Also: INSDS1 (A2RM78, A2RM79, IIEROM82, IIETRM85)
PrintPcAndDecode = $FFFC97

.scope PrintPcAndDecode

;; Goes to the firmware function in Y; <Escape::ReadEscapeKey> and <TurnOn80> branch here.
ToFirmware = $FFFC99

.endscope


;; Clears from the cursor to the end of the line.
;;
;; At $FC9C.
;; Keeps: X
;; Also: CLREOL (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ClearToEndOfLine = $FFFC9C

;; Clears from column Y to the end of the line.
;;
;; At $FC9E.
;; In: Y = the column
;; Keeps: X
;; Also: CLREOLZ (IIEROM82, IIETRM85, IIGSFR87), CLEOLZ (A2RM78, A2RM79)
ClearLineFrom = $FFFC9E

;; Waits, for a time that A gives: 2.5 A*A + 13.5 A + 13 cycles of the slow speed, whatever the speed was.
;;
;; At $FCA8. The time is a minimum. The machine runs at the slow speed meanwhile.
;; In: A = the count, 0 for 256
;; Out: A = 0, carry = set; in ROM 00, set when the speed was fast
;; Keeps: X, Y
;; Also: WAIT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Delay = $FFFCA8

;; Steps A4 and then A1 to the next address, and compares A1 with A2 before the step.
;;
;; At $FCB4.
;; Out: carry = set when A1 was at A2 or past it
;; Keeps: X, Y
;; Also: NXTA4 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
NextInRangeAndTarget = $FFFCB4

;; Steps A1 to the next address, and compares it with A2 before the step.
;;
;; At $FCBA.
;; Out: carry = set when A1 was at A2 or past it
;; Keeps: X, Y
;; Also: NXTA1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
NextInRange = $FFFCBA

.scope NextInRange

;; Also: RTS4B (A2RM78, A2RM79, IIEROM82, IIETRM85)
Done = $FFFCC8

.endscope


;; Does nothing: the earlier Monitors' cassette header, which the Apple IIgs has no cassette for.
;;
;; At $FCC9.
;; Keeps: A, X, Y
;; Also: HEADR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
WriteCassetteHeader = $FFFCC9

;; Gets the next character of the input line, with lowercase letters made capitals.
;; In: Y = the index in <InputBuffer>
;; Out: A = the character, Y = the index after it
;; Keeps: X
;; Also: UPMON (IIETRM85)
NextInputCharacter = $FFFCCA

;; The rest of <Delay>: counts down, then puts the speed back.
;;
;; In ROM 00 the count comes in the accumulator's high byte and the fast speed's bit on the stack. In the others the
;; count comes on the stack and the speed to put back in the accumulator's high byte.
CountDown = $FFFCD9

.scope CountDown

;; Waits for the rest of A's count.
;; Also: WAIT2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
Outer = $FFFCDB

;; Counts A down.
;; Also: WAIT3 (A2RM78, IIEROM82, IIETRM85)
Inner = $FFFCDC

.endscope


;; Takes a character that <ScreenOutDirect> has, when <OutputState> asks for it: turns 80 columns on, or makes the
;; character the cursor. Otherwise it goes on in <ScreenOutDirect::Checked>.
;;
;; The character comes in the accumulator's high byte.
CheckOutputState = $FFFCEB

.scope Escape continued

;; Reads a key, then has the firmware translate it as an escape-mode key.
;;
;; At $FD02.
;; Out: A = the key
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
;; Also: RDESC (IIEROM82, IIETRM85)
ReadEscapeKey = $FFFD02

.endscope

.scope Escape continued
.scope ReadEscapeKey

;; Goes to the firmware function in Y; <KeyboardIn> branches here too.
ToFirmware = $FFFD07

.endscope
.endscope

.scope Escape continued

;; Reads a key with the 80-column firmware taking escape sequences: clearing <ExpansionRomSlot>'s bit 7 tells it to.
;; Out: A = the key
ReadKeyAllowEscape = $FFFD09

.endscope


;; Reads a key through the input hook, <InputHook>, with the cursor shown.
;;
;; At $FD0C.
;; Out: A = the key, with its high bit set
;; Keeps: X
;; Entry:
;;   NoCursor = reads the key without showing the cursor first
;; Also: RDKEY (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ReadKey = $FFFD0C

.scope ReadKey

;; Reads a key through the input hook, without showing the cursor first. The Firmware Reference calls it FD10.
;;
;; At $FD10.
;; Out: A = the key, with its high bit set
;; Keeps: X
NoCursor = $FFFD10

.endscope


;; Turns the 80-column firmware on.
;; Out: OutputState = 0
TurnOn80 = $FFFD12

;; Reads a key through the input hook, <InputHook>.
;;
;; At $FD18.
;; Out: A = the key, with its high bit set
;; Keeps: X
;; Also: RDKEY1 (IIGSFR87)
ReadKeyFromHook = $FFFD18

;; The keyboard's input routine, the input hook's default: waits for a key, from the Event Manager when it runs, then
;; clears the strobe.
;;
;; At $FD1B.
;; Out: A = the key, with its high bit set
;; Keeps: X
;; Also: KEYIN (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
KeyboardIn = $FFFD1B

;; The rest of <ReadKey>: runs the firmware function in Y, which shows the cursor in 40 columns, then reads the
;; key.
;; In: Y = the function's number
ShowCursorAndRead = $FFFD1F

;; The parts of <GetLine> that handle a character once it is in the buffer: echoing it, its editing keys, and cancelling
;; the line.
.scope LineInput

;; Looks at a character after its echo: one that became the cursor is taken out of the line again.
;; In: A = the character, X = its position in <InputBuffer>
CheckEcho = $FFFD24

.endscope

.scope Escape continued

;; Escape mode: reads and performs escape commands, then reads the next character.
;;
;; At $FD2F.
;; Also: ESC (A2RM78, A2RM79, IIEROM82, IIETRM85)
Sequence = $FFFD2F

.endscope


;; Reads a character, performing escape sequences (cursor moves) instead of returning them.
;;
;; At $FD35.
;; Out: A = the character
;; Keeps: X
;; Also: RDCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ReadCharacter = $FFFD35

;; Runs the user's interrupt handler, through <UserIrqVector>. The firmware's interrupt code jumps here.
;;
;; At $FD3D.
;; Also: IRQUSER (IIETRM85)
CallUserIrq = $FFFD3D

.scope LineInput continued

;; Control-U in 80 columns: has the firmware get the character under the cursor, stores it in the line, then echoes it.
;; In: X = the position in <InputBuffer>
;; Also: PICKFIX (IIETRM85)
PickUnderCursor = $FFFD40

;; Echoes a character typed into the line, other than Return, then performs the backspace key and Control-X, and rings
;; the bell near the buffer's end. The 256th character cancels the line.
;; In: X = the character's position in <InputBuffer>, A = the character
;; Also: NOTCR (A2RM78, A2RM79, IIEROM82, IIETRM85)
Echo = $FFFD4A

;; Performs the backspace key and Control-X; any other character stays in the line.
;; In: A = the character, X = its position in <InputBuffer>, zero = set for the backspace key
EditingKeys = $FFFD52

.endscope

.scope LineInput continued
.scope EditingKeys

;; Goes on with the next position; past the buffer's end, falls into <LineInput::Cancel>.
;; Also: NOTCR1 (A2RM79, IIETRM85)
Next = $FFFD5F

.endscope
.endscope

.scope LineInput continued

;; Cancels the input line: prints a backslash and starts again on a new line.
;; Also: CANCEL (A2RM78, A2RM79, IIEROM82, IIETRM85)
Cancel = $FFFD62

.endscope


;; Prints a Return, then reads a line as <GetLine> does.
;;
;; At $FD67.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Also: GETLNZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
GetLineAfterReturn = $FFFD67

;; Reads a line into <InputBuffer> after printing the prompt character in <PromptCharacter>.
;;
;; At $FD6A. Backspace and Delete take back a character, Control-X cancels the line, and the right arrow (Control-U)
;; takes the character under the cursor.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Entry:
;;   Prompt = reads a line after printing A
;;   NoPrompt = reads a line without printing the prompt
;;   TakeBack = takes back a character; at the line's start, starts the line again
;;   NextCharacter = reads the next character; Control-U takes the one under the cursor
;; Also: GETLN (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
GetLine = $FFFD6A

.scope GetLine

;; Reads a line after printing A as the prompt.
;;
;; At $FD6C. A cancelled line starts again with the prompt in <PromptCharacter>.
;; In: A = the prompt
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Also: GETLN0 (IIGSFR87)
Prompt = $FFFD6C

;; Reads a line without printing the prompt.
;;
;; At $FD6F.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Also: GETLN1 (A2RM79, IIETRM85, IIGSFR87)
NoPrompt = $FFFD6F

;; Takes back a character; at the line's start, starts the line again.
;; Also: BCKSPC (A2RM78, A2RM79, IIEROM82, IIETRM85)
TakeBack = $FFFD71

;; Reads the next character; Control-U takes the one under the cursor.
;; Also: NXTCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85)
NextCharacter = $FFFD75

;; Stores the character in the line, and echoes it unless it is a Return.
;; Also: ADDINP (A2RM78, A2RM79, IIEROM82, IIETRM85)
Store = $FFFD84

.endscope


;; Clears the rest of the line, then prints a Return.
;;
;; At $FD8B.
;; Out: A = a Return
;; Keeps: X
;; Also: CROUT1 (A2RM79, IIETRM85, IIGSFR87)
ClearAndPrintReturn = $FFFD8B

;; Prints a Return.
;;
;; At $FD8E.
;; Out: A = a Return
;; Keeps: X, Y
;; Also: CROUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
PrintReturn = $FFFD8E

;; Prints a Return, then <Address1>/<Address1High> as "AAAA:".
;;
;; At $FD92.
;; Out: Y = 0, A = a colon
;; Uses: X
;; Entry:
;;   YX = prints a Return, then YX
;; Also: PRA1 (A2RM78, A2RM79, IIEROM82, IIGSFR87)
PrintAddress = $FFFD92

.scope PrintAddress

;; Prints a Return, then YX as "AAAA:".
;; In: Y = the address's high byte, X = its low byte
;; Out: Y = 0, A = a colon
;; Uses: X
;; Also: PRYX2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
YX = $FFFD96

.endscope

.scope Commands continued

;; Shows memory from A1 to the end of its line: a carriage return alone after another command.
;; In: Address1/Address1High = the first address
;; Entry:
;;   Range = shows memory from A1 to A2
;; Also: XAM8 (A2RM78, A2RM79, IIEROM82, IIETRM85)
ExamineLine = $FFFDA2

.endscope

.scope Commands continued
.scope ExamineLine

;; Shows memory from A1 to A2.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Y = 0
;; Also: XAM (A2RM78, A2RM79, IIEROM82, IIETRM85)
Range = $FFFDAD

.endscope
.endscope

.scope Commands continued

;; Ends a number with a blank or a carriage return, for every waiting command but ":": shows memory, or does arithmetic.
;; In: A = the waiting command, or 0 for none, Y = 0
;; Also: XAMPM (A2RM78, A2RM79, IIEROM82, IIETRM85)
ExamineOrCalculate = $FFFDB0

;; Adds, subtracts, multiplies or divides the two numbers and shows the result.
;; In: A = the waiting command: "+", "-", "*" or "_"
Arithmetic = $FFFDB8

.endscope


;; Stores a character in the input line, with the Delete key made a backspace.
;;
;; After Control-^ the Delete key gives back the firmware's own cursor, so it stays as it is in 40 columns, and becomes
;; 0 in 80.
;; In: A = the character, X = its position in <InputBuffer>
;; Out: A = the character stored
;; Keeps: X
StoreInputCharacter = $FFFDBE

;; Goes to <ScreenOutByWidth>, for <ScreenOutNoInverse>.
ToScreenOutByWidth = $FFFDD7

;; Prints a byte as two hexadecimal digits.
;;
;; At $FDDA.
;; In: A = the byte
;; Keeps: X, Y
;; Also: PRBYTE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
PrintHexByte = $FFFDDA

;; Prints the low nibble of A as a hexadecimal digit.
;;
;; At $FDE3.
;; In: A = the nibble, in bits 0-3
;; Keeps: X, Y
;; Entry:
;;   Unmasked = prints A, 0 to 15, as a hexadecimal digit
;; Also: PRHEX (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
PrintHexDigit = $FFFDE3

.scope PrintHexDigit

;; Prints A, 0 to 15, as a hexadecimal digit.
;; In: A = the digit, 0 to 15
;; Also: PRHEXZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
Unmasked = $FFFDE5

.endscope


;; Prints a character through the output hook, <OutputHook>/<OutputHookHigh>: on the screen through <ScreenOut>, or to
;; the routine a program or `PR#` set.
;;
;; At $FDED.
;; In: A = the character, with its high bit set
;; Also: COUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
CharacterOut = $FFFDED

;; The screen's output routine, the output hook's default: prints a character, applying <InverseMask> to a printable
;; one.
;;
;; At $FDF0. A character below $A0, a control character, is printed as it is.
;; In: A = the character, with its high bit set
;; Keeps: X, Y
;; Also: COUT1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ScreenOut = $FFFDF0

;; Prints a character on the screen as it is, without <InverseMask>.
;;
;; At $FDF6.
;; In: A = the character, with its high bit set
;; Keeps: X, Y
;; Entry:
;;   Pushed = prints a character, with the one for 80 columns already pushed
;; Also: COUTZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ScreenOutNoInverse = $FFFDF6

.scope ScreenOutNoInverse

;; Prints a character, with the one for 80 columns already pushed.
;; In: A = the character for 40 columns, with the one for 80 columns on the stack
;; Keeps: X, Y
Pushed = $FFFDF7

.endscope

.scope Commands continued

;; A carriage return: alone on its line, shows the next line of memory; otherwise ends a number as a blank does.
;;
;; A carriage return is alone when it is the line's first character, so that <CommandPosition>, the index after it,
;; counts down to 0.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: BL1 (A2RM78, A2RM79, IIEROM82, IIETRM85)
ExamineNextOrBlank = $FFFDFD

;; A blank, or a carriage return through <Commands::ExamineNextOrBlank>: runs the waiting command with the number before
;; it.
;;
;; ":" stores the number. Any other waiting command, or none, goes to <Commands::ExamineOrCalculate>. With no number
;; before it, the waiting command stays waiting.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: BLANK (A2RM78, A2RM79, IIEROM82, IIETRM85)
Blank = $FFFE01

;; ".", ":", "+", "-", "*" and "_": waits for the next number, setting <CommandMode> to the command character.
;; Entry:
;;   FromA = sets <CommandMode> to A
;; Also: SETMODE (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetMode = $FFFE0B

.endscope

.scope Commands continued
.scope SetMode

;; Sets <CommandMode> to A.
;; In: A = the command, or 0 for none
;; Also: SETMDZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
FromA = $FFFE10

.endscope
.endscope

.scope Commands continued

;; Control-Y: runs the user's routine, through the vector in bank $E1 and then the jump a program puts at <UserJump>.
;; Also: USR (A2RM78, A2RM79, IIEROM82, IIETRM85)
User = $FFFE13

;; Goes from <UserCommandVector> to the user's routine at <UserJump>, in emulation mode.
UserFromVector = $FFFE19

.endscope


;; Tells a program which Apple II it runs on: call it with the carry set.
;;
;; At $FE1F. On the earlier Apple IIs this is an rts, so the carry stays set.
;; Out: carry = clear, A = <MACHINE_FEATURES>, X = 0, Y = the ROM's version
;; Also: IDROUTINE (IIGSFR87)
IdentifyMachine = $FFFE1F

;; Copies the bytes from A1 to A2 to A4 on, in bank $00. The M command does not use it (<Commands::Move>).
;;
;; At $FE2C. It copies upward a byte at a time, so a destination inside the source and above its start repeats the
;; source's first bytes.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, Y = 0
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the last copied
;; Keeps: X, Y
;; Also: MOVE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
MoveMemory = $FFFE2C

.scope Startup continued

;; Resets the serial ports, the Monitor's modes and the ADB devices, then the screen and the hooks
;; (<ResetScreenAndHooks>), for <Startup::Reset>.
;;
;; ROM 00 and 01 keep the stack pointer they start with for main and for auxiliary memory: from X in ROM 00, and from A
;; in ROM 01. In ROM 03, `SetFirmwareVectors` does it.
ResetDevices = $FFFE36

.endscope


;; Sets normal text, text mode with a full window, and the screen and keyboard hooks.
ResetScreenAndHooks = $FFFE43

.scope Commands continued

;; Shows text page one.
ShowText = $FFFE4E

;; Control-T: shows text page one, or again the screen that a program had.
ToggleText = $FFFE53

.endscope


;; The earlier Monitors' L command. Apple's reference says that the Apple IIgs does not support it; it runs the V
;; command's function.
;;
;; At $FE5E.
;; Also: LIST (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ListInstructions = $FFFE5E

;; Sets PC to A1 when the command gave an address, for <GoOldEntry>.
;; In: X = 1 when the command gave an address, 0 when not, Address1/Address1High = the address
;; Out: ProgramCounter/ProgramCounterHigh = A1 when X was 1, X = $FF when it was
;; Keeps: Y
;; Also: A1PC (A2RM78, A2RM79, IIEROM82)
SetPcFromA1 = $FFFE62

.scope SetPcFromA1

;; Copies X + 1 bytes of A1 to PC.
;; Also: A1PCLP (A2RM78, IIEROM82)
Loop = $FFFE65

;; Also: A1PCRTS (A2RM78, A2RM79, IIEROM82, IIETRM85)
Done = $FFFE6C

.endscope

.scope Commands continued

;; Runs a command's function of the firmware: Y's number plus $80.
;;
;; The commands' entries at <Commands::CallTool> come here with a count in Y, and <Commands::ExamineLine> with 0, for
;; <FIRMWARE_EXAMINE>. The function gets A and X as they were.
;; In: Y = the function's number less $80
;; Entry:
;;   Run = runs the function in Y
RunFirmwareCommand = $FFFE6D

.endscope

.scope Commands continued
.scope RunFirmwareCommand

;; Runs the function in Y.
;; In: Y = the function's number
Run = $FFFE73

.endscope
.endscope

.scope Commands continued

;; Gets the mask of an address's place in a line of memory: 16 bytes in a window of 72 columns or more, and 8 in a
;; narrower one.
;; Out: A = the bytes in a line, less one
;; Keeps: X, Y
GetLineMask = $FFFE75

.endscope


;; I: sets inverse text.
;;
;; At $FE80.
;; Out: Y = <InverseMask>
;; Keeps: A, X
;; Also: SETINV (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetInverse = $FFFE80

;; N: sets normal text.
;;
;; At $FE84.
;; Out: Y = <InverseMask>
;; Keeps: A, X
;; Entry:
;;   Store = sets <InverseMask> to Y
;; Also: SETNORM (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetNormal = $FFFE84

.scope SetNormal

;; Sets <InverseMask> to Y.
;; In: Y = the mask
;; Also: SETIFLG (A2RM78, A2RM79, IIEROM82, IIETRM85)
Store = $FFFE86

.endscope


;; Sets the input hook to the keyboard, <KeyboardIn>.
;;
;; At $FE89.
;; Uses: A, X, Y
;; Also: SETKBD (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetKeyboard = $FFFE89

;; Sets the input hook to a slot's ROM, $Cn00, or for slot 0 to the keyboard: `IN#`.
;;
;; At $FE8B.
;; In: A = the slot, in bits 0-3
;; Uses: X, Y
;; Entry:
;;   FromA2 = control-K: sets the input hook to the slot in <Address2>, the number before it
;; Also: INPORT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetInput = $FFFE8B

.scope SetInput

;; Control-K: sets the input hook to the slot in <Address2>, the number before it.
;; In: Address2 = the slot
;; Also: INPRT (A2RM78, A2RM79, IIEROM82, IIETRM85)
FromA2 = $FFFE8D

.endscope


;; Sets the output hook to the screen, <ScreenOut>.
;;
;; At $FE93.
;; Uses: A, X, Y
;; Also: SETVID (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetScreen = $FFFE93

;; Sets the output hook to a slot's ROM, $Cn00, or for slot 0 to the screen: `PR#`.
;;
;; At $FE95.
;; In: A = the slot, in bits 0-3
;; Uses: X, Y
;; Entry:
;;   FromA2 = control-P: sets the output hook to the slot in <Address2>, the number before it
;; Also: OUTPORT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SetOutput = $FFFE95

.scope SetOutput

;; Control-P: sets the output hook to the slot in <Address2>, the number before it.
;; In: Address2 = the slot
;; Also: OUTPRT (A2RM78, A2RM79, IIEROM82, IIETRM85)
FromA2 = $FFFE97

.endscope


;; Sets the hook at X to the ROM of the slot in <Address2>, $Cn00, or for slot 0 to the Monitor's routine whose low byte
;; is in Y. The firmware then puts in the Monitor's page for slot 0, or, for the
;; input hook while the output goes to slot 3, the 80-column firmware's input routine.
;; In: X = the hook's address in page zero, <OutputHook> or <InputHook>, Y = the Monitor routine's low byte, Address2 =
;;     the slot
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
;; Also: IOPRT (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetHook = $FFFE9B

.scope SetHook

;; Stores the hook, which the firmware then finishes.
;; Also: IOPRT2 (A2RM78, A2RM79, IIEROM82)
Store = $FFFEA5

;; Goes to the firmware function in Y.
ToFirmware = $FFFEAB

.endscope

.scope Commands continued

;; Control-C: continues BASIC, keeping its program.
;; Also: BASCONT (A2RM78, A2RM79, IIEROM82, IIETRM85)
ContinueBasic = $FFFEAD

.endscope


;; Shows page one.
;;
;; At $FEB0. Apple's reference gives this address to the earlier Monitors' Control-B command, which programs may jump
;; to; <Commands::StartBasic> is that command here.
;; Uses: A
ShowPage1 = $FFFEB0

.scope Commands continued

;; "#": adds the Monitor and the Memory Peeker to the classic desk accessories.
InstallAccessories = $FFFEB4

.endscope


;; Restores the 6502's registers and runs the program at A1, or at PC when X is 0. The G command does not use it
;; (<Commands::Go>).
;;
;; At $FEB6.
;; In: X = 1 to run the program at A1, 0 at PC, Address1/Address1High = the address
;; Also: GO (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
GoOldEntry = $FFFEB6

.scope Commands continued

;; Q: leaves the Monitor through DOS's or ProDOS's warm start; with neither in memory it does nothing.
Quit = $FFFEBF

;; Control-E: shows the saved registers (<ShowRegisters>).
;; Also: REGZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
Registers = $FFFECA

.endscope


;; Does nothing: the earlier Monitors' cassette write.
;;
;; At $FECD.
;; Keeps: A, X, Y
;; Also: WRITE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
WriteCassette = $FFFECD

.scope Commands continued

;; Control-N: sets the saved e, m and x flags to 0, for native mode with 16-bit registers.
NativeMode = $FFFECE

;; U: calls a Toolbox function, with the parameters before it.
CallTool = $FFFECF

;; X: runs a program in any bank, which returns with RTL.
Execute = $FFFED0

;; G: runs a program in bank $00, which returns with RTS.
Go = $FFFED1

;; The quotation mark: stores the text up to the next one in memory.
StoreText = $FFFED2

;; Z: fills memory with a byte.
Fill = $FFFED3

;; "\": begins the pattern for P, and ends it.
StartPattern = $FFFED4

;; L: disassembles instructions.
List = $FFFED5

;; "=": sets a register, shows or sets the time, or converts a number.
SetValue = $FFFED6

;; R: goes on with a program that a BRK stopped.
Resume = $FFFED7

;; S: calls the step vector in bank $E1, which a debugger may set, and prints "Step" unless that returns with the
;; carry clear. The ROM's own only sets the carry. In ROM 03 the firmware then steps the program.
;; Also: STEPZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
Step = $FFFED8

;; T: calls the trace vector in bank $E1, which a debugger may set, and prints "Trace" unless that returns with the
;; carry clear. The ROM's own only sets the carry. In ROM 03 the firmware then traces the program.
;; Also: TRACE (A2RM78, A2RM79, IIEROM82, IIETRM85)
Trace = $FFFED9

;; Stores the number typed after ":" in memory. No key runs it: <Commands::Blank> comes here.
;; Also: STOR (A2RM78, A2RM79, IIEROM82, IIETRM85)
Store = $FFFEDA

;; "!": runs the mini-assembler.
Assemble = $FFFEDB

;; V: compares two ranges of memory.
;; Also: VFY (A2RM78, A2RM79, IIEROM82, IIETRM85)
Verify = $FFFEDC

;; M: copies memory.
Move = $FFFEDD

;; P: finds a pattern in memory.
FindPattern = $FFFEDE

;; Control-R: gives the saved registers their standard values.
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
ResetRegisters = $FFFEE1

.endscope

.scope Commands continued
.scope ResetRegisters

;; Goes to the firmware function in Y; <SetHook> and the commands branch here too.
ToFirmware = $FFFEE3

.endscope
.endscope

.scope Startup continued

;; Makes <SoftEntryVector> BASIC's warm start, so the next reset keeps the program, then cold-starts BASIC.
;; In: Y = the low byte of <BasicWarmStart>
;; Also: FIXSEV (A2RM79, IIEROM82, IIETRM85)
FixSoftEntry = $FFFEE6

.endscope

.scope Commands continued

;; Control-B: starts BASIC from scratch, clearing its program.
;; Also: XBASIC (A2RM78, A2RM79, IIEROM82, IIETRM85)
StartBasic = $FFFEEC

.endscope

.scope Escape continued

;; Ends escape mode for <Escape::TurnOnFirmware>: prints Control-X, so that <CheckOutputState> turns 80 columns on, and
;; returns it to the caller of <ReadCharacter>, so that <GetLine> cancels its line.
CancelLine = $FFFEEF

.endscope

.scope Commands continued

;; A carriage return: ends the command line, after examining memory when it was alone, and prompts again.
;;
;; It drops the return address of the command line's call to <Commands::RunCommand>.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: CRMON (A2RM78, A2RM79, IIEROM82, IIETRM85)
Return = $FFFEF6

.endscope


;; Does nothing: the earlier Monitors' cassette read.
;;
;; At $FEFD.
;; Keeps: A, X, Y
;; Also: READ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ReadCassette = $FFFEFD

.scope Commands continued

;; "<": sets the destination of the next command, A4 and its bank, to the number before it.
;; Also: LT (A2RM78, A2RM79, IIEROM82, IIETRM85)
Destination = $FFFEFE

.endscope

.scope Commands continued
.scope Destination

;; Copies X + 1 bytes of <Address2> to <Address4>.
;; Also: LT2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
Copy = $FFFF08

.endscope
.endscope

.scope Commands continued

;; The start of the "#" command's count, one before <Commands::NativeMode>.
CountAccessories = $FFFF10

.endscope


;; Reads the next character of the input line that is not a blank, in uppercase.
;;
;; At $FF13, which the firmware's mini-assembler calls in its own bank.
;; In: Y = the index in <InputBuffer>
;; Out: A = the character, Y = the index after it
;; Keeps: X
;; Also: NNBL (IIETRM85)
SkipBlanks = $FFFF13

.scope Commands continued

;; Ends a number at a character that is not a decimal digit, for <ReadHexNumber>: A to F are digits, and an apostrophe
;; makes the character after it the number's next 8 bits, its code as typed.
;;
;; An apostrophe before a carriage return clears the number instead. Any other character ends the number, and
;; <ReadHexNumber> returns with it.
;; In: A = the character's code, as <ReadHexNumber> returns it, carry = set for A to F, Y = the index after it
;; Out: A = the code, when the number ends
LetterOrQuote = $FFFF1B

.endscope


;; Prints "ERR" and beeps.
;;
;; At $FF2D.
;; Out: A = a bell
;; Keeps: X, Y
;; Also: PRERR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
PrintError = $FFFF2D

;; Beeps, by printing Control-G.
;;
;; At $FF3A.
;; Out: A = a bell
;; Keeps: X, Y
;; Also: BELL (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
Beep = $FFFF3A

;; Restores A, X, Y and P from the registers <SaveRegisters> saved, as a 6502 has them.
;;
;; At $FF3F.
;; Out: A = <SavedA>, X = <SavedX>, Y = <SavedY>, P = <SavedStatus>
;; Entry:
;;   ExceptA = restores all but A, P's value already pushed
;;   Done = the return, which <Commands::LetterOrQuote> returns through too
;; Also: RESTORE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
RestoreRegisters = $FFFF3F

.scope RestoreRegisters

;; Restores all but A, P's value already pushed.
;; Out: X = <SavedX>, Y = <SavedY>, P = the value pushed
;; Keeps: A
;; Also: RESTR1 (A2RM78, A2RM79, IIEROM82)
ExceptA = $FFFF44

;; The return, which <Commands::LetterOrQuote> returns through too.
Done = $FFFF49

.endscope


;; Saves A, X, Y, P and S, as a 6502 has them, then clears decimal mode.
;;
;; At $FF4A.
;; Out: SavedA = A, SavedX = X, SavedY = Y, SavedStatus = P, SavedStackPointer = S less 2 (its return address still
;;   on the stack), A = P, X = SavedStackPointer
;; Keeps: Y
;; Entry:
;;   ExceptA = saves X, Y, P and S, then clears decimal mode
;;   Return = returns: a routine that does nothing
;; Also: SAVE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
SaveRegisters = $FFFF4A

.scope SaveRegisters

;; Saves X, Y, P and S, then clears decimal mode.
;; Also: SAV1 (A2RM78, A2RM79, IIEROM82, IIETRM85)
ExceptA = $FFFF4C

;; Returns: a routine that does nothing.
;;
;; At $FF58. Programs and cards point a vector here, or call it, when there is nothing to do; and since the rts is
;; $60, which has bit 6 set, BIT on it sets overflow. Cards also call it to find their slot, from the return address
;; it leaves on the stack.
;; Keeps: A, X, Y
;; Also: IORTS (IIEROM82, IIGSFR87)
Return = $FFFF58

.endscope

.scope Startup continued

;; Resets the screen and the hooks (<ResetScreenAndHooks>), then enters the Monitor.
;;
;; At $FF59.
;; Also: OLDRST (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ResetToMonitor = $FFFF59

.endscope


;; Prompts with "*" and reads a line.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
ReadCommandLine = $FFFF5E

;; Enters the Monitor with a beep, with decimal mode cleared.
;;
;; At $FF65. A key that is no command comes here too.
;; Also: MON (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
EnterMonitor = $FFFF65

;; The Monitor's command line: gives the saved registers their standard values, prompts with "*", reads a line, and runs
;; its commands, then prompts again.
;;
;; At $FF69, which `CALL -151` enters from BASIC.
;; Entry:
;;   KeepRegisters = prompts, and leaves the saved registers
;;   Prompt = the same, at the address that the earlier Monitors' programs use
;;   NoPrompt = runs the commands in <InputBuffer>
;; Also: MONZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
CommandLine = $FFFF69

.scope CommandLine

;; Prompts for a line, and leaves the saved registers.
KeepRegisters = $FFFF6C

;; Prompts for a line, and leaves the saved registers.
;;
;; At $FF6D.
;; Also: MONZ2 (IIGSFR87)
Prompt = $FFFF6D

;; Runs the commands in <InputBuffer>, from its start.
;;
;; At $FF70.
;; Also: MONZ4 (IIGSFR87)
NoPrompt = $FFFF70

;; Reads a number and the character after it, and runs that command.
;; In: CommandPosition = the index in <InputBuffer>
;; Also: NXTITM (A2RM78, A2RM79, IIEROM82, IIETRM85)
NextItem = $FFFF73

;; Looks the character up in the key table, from its end.
;; Also: CHRSRCH (A2RM78, A2RM79, IIEROM82, IIETRM85)
Search = $FFFF7A

.endscope

.scope Commands continued

;; Shifts a hexadecimal digit into A2, then copies the number to A1 and A3 and reads on.
;;
;; At $FF8A.
;; In: A = the digit, in bits 0-3
;; Entry:
;;   NextBit = shifts the top bit of A into A2 X + 1 times
;; Also: DIG (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ShiftDigit = $FFFF8A

.endscope

.scope Commands continued
.scope ShiftDigit

;; Shifts the top bit of A into A2 X + 1 times.
;; In: A = the bits, X = the count less one
;; Also: NXTBIT (A2RM78, A2RM79, IIEROM82, IIETRM85)
NextBit = $FFFF90

.endscope
.endscope

.scope Commands continued

;; Copies the number in A2 to A1 and A3, unless a command is waiting for it, then reads the next character.
;;
;; It starts with X = $FF, so that <Address2High>,X is <Address2> in page zero.
;; In: X = $FF
;; Out: X = 1
;; Also: NXTBAS (A2RM78, A2RM79, IIEROM82, IIETRM85)
CopyNumber = $FFFF98

.endscope

.scope Commands continued
.scope CopyNumber

;; The next byte: the high one after the low one, then the next character.
;; Also: NXTBS2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
Next = $FFFFA2

.endscope
.endscope


;; Reads a hexadecimal number of up to four digits from the input line into A2, and returns the character after it as a
;; command code. The command line does not use it (<ReadCommandNumber>).
;;
;; At $FFA7. Each digit also copies the number to A1 and A3 unless a command is waiting (<CommandMode>). The code is
;; (character EOR "0") + $89, as <Commands::Keys> holds them. An apostrophe makes the character after it 8 bits of the
;; number (<Commands::LetterOrQuote>).
;; In: Y = the index in <InputBuffer>
;; Out: A = the code, Y = the index after the character, Address2/Address2High = the number, X = 1 after a digit, 0 when
;;     none
;; Entry:
;;   NextCharacter = reads the next character of the number
;; Also: GETNUM (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ReadHexNumber = $FFFFA7

.scope ReadHexNumber

;; Reads the next character of the number.
;;
;; At $FFAD.
;; In: Y = the index in <InputBuffer>
;; Also: NXTCHR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
NextCharacter = $FFFFAD

.endscope

.scope Commands continued

;; Runs the command at index Y of <Commands::Keys>, by returning to its routine's address minus one.
;;
;; At $FFBE. The routine is entered as `Commands` says.
;; In: Y = the command's index
;; Out: A = CommandMode, Y = 0, CommandMode = 0
;; Keeps: X
;; Also: TOSUB (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
RunCommand = $FFFFBE

.endscope


;; Clears <CommandMode>, so that no command is waiting for a number.
;;
;; At $FFC7.
;; Out: Y = 0
;; Keeps: A, X
;; Also: ZMODE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
ClearMode = $FFFFC7

;; Gets an instruction's length, with Y = 0 when it is done, for <GetInstructionLength>.
;; In: A = the opcode, carry = clear for a 65C816 and set for a 6502
GetLengthByProcessor = $FFFFCC

;; Starts a line of commands: at the buffer's start, with no command waiting, and at the program's speed
;; (<RestoreSpeed>).
;; Out: Y = 0
StartLine = $FFFFD1

;; Gives the speed register the program's speed, <ProgramSpeed>.
;;
;; At $FFD6, which the firmware calls in its own bank.
;; Out: A = the register's value
;; Keeps: X, Y
;; Entry:
;;   Merge = sets the register to A with the program's speed
RestoreSpeed = $FFFFD6

.scope RestoreSpeed

;; Sets the speed register to A with the program's speed added.
;; In: A = the disk motors' bits
Merge = $FFFFDB

.endscope


;; The native mode vectors, from $FFE4: COP, BRK, ABORT and NMI, a word that the 65C816 does not use, and IRQ.
NativeVectors = $FFFFE4

;; Goes to <InstructionLength>, for <GetLengthByProcessor>.
ToInstructionLength = $FFFFF0

;; The emulation mode vectors, from $FFF4: COP, a word that differs in each ROM and that the 65C816 does not use, ABORT,
;; NMI, reset, and IRQ and BRK.
EmulationVectors = $FFFFF4

