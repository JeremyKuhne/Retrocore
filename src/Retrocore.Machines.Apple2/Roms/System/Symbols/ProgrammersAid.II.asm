; rom: $D000-$D7FF sha256=e35d2e96d7b395dd3c035726e76c417b05813ae9675ca7108d5988dc980110a3
; data: $D1E3-$D1FB
; data: $D403-$D407
; data: $D40B-$D433
; data: $D452-$D45A
; data: $D45E-$D45E
; data: $D462-$D4BB
; data: $D4BF-$D4C9
; data: $D4D0-$D4D3
; data: $D512-$D51C
; data: $D6D3-$D6DC
; data: $D796-$D7FF
;; The names of Programmer's Aid #1, $D000-$D7FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../IIeEquates.asm"

.scope Relocate

;; R6: the address part of the instruction being relocated, from <Instruction> + 1.
;; Also: ADR (PA1)
OPERAND = 6

.endscope

.scope Renumber

;; R1: the first new line number (`START`).
;; Also: NEWLOW (PA1)
FIRST_NUMBER = 1

;; R2: the step between new numbers (`STEP`).
;; Also: NEWINCR (PA1)
STEP = 2

;; R3: the lowest line renumbered (`FROM`).
;; Also: LNLOW (PA1)
LOWEST_LINE = 3

;; R4: the highest line renumbered (`TO`).
;; Also: LNHI (PA1)
HIGHEST_LINE = 4

;; R12: 0 after a token whose number is a line number, which the number's DCR makes -1. Apple's listing calls it MODE.
LINE_NUMBER_MODE = 12

;; THEN's token before a line number.
TOKEN_THEN = 36

;; The token that opens a string constant.
TOKEN_STRING = 40

;; REM's token, whose text runs to the end of the line.
TOKEN_REM = 93

;; LIST's token; the comma after its first number, $75, follows it.
TOKEN_LIST = 116

.endscope

.scope Music

;; The loops in the cycle's second half: SWEET16's R0, low byte, which Music borrows.
;; Also: DOWNTIME (PA1)
SecondHalfCount = $00

.endscope

.scope RamTest

;; The test data, $00 or $FF.
;; Also: DATA (PA1)
TestData = $00

.endscope

.scope Renumber continued

;; R0's bytes, which hold the old line number when pass 1 prints it.
;; Also: R0L (PA1)
OldNumber = $00

.endscope


;; SWEET16's sixteen registers, two bytes each, low byte first: R0 at $00 up to R15 at $1E.
;;
;; R0 is the accumulator, R12 the stack pointer of SWEET16's subroutine calls, R13 the result of a compare, R14 the
;; status and R15 the program counter. Programmer's Aid's 6502 routines also use these bytes for their own, and name
;; them from this.
Sweet16Registers = $00

.scope Music continued

;; The loops in the cycle's first half: R0's high byte.
;; Also: UPTIME (PA1)
FirstHalfCount = $01

.endscope

.scope RamTest continued

;; The inverse of <TestData>.
;; Also: NDATA (PA1)
InverseData = $01

.endscope

.scope Renumber continued

;; The high byte of <OldNumber>.
;; Also: R0H (PA1)
OldNumberHigh = $01

.endscope

.scope Music continued

;; The note's remaining length (2 bytes), counting up to 0: R1. Apple's listing calls it LENGTH, which here would
;; clash with the Monitor's LENGTH, <OperandLength>.
NoteLength = $02

.endscope

.scope RamTest continued

;; The gallop's data, which <TestNeighbor> writes to the neighbor.
;; Also: TESTD (PA1)
GallopData = $02

.endscope

.scope Relocate continued

;; Where <Command> copies the Monitor's A1 to A4 to define the blocks: SWEET16's R1 to R4.
;; Also: R1L (PA1)
Blocks = $02

.endscope

.scope Renumber continued

;; <FIRST_NUMBER>'s bytes: the first new number.
FirstNumber = $02

;; <STEP>'s bytes: the step.
Step = $04

.endscope

.scope RamTest continued

;; The address checked (2 bytes), in the fill's check.
;; Also: R3L (PA1)
CheckAddress = $06

.endscope

.scope Renumber continued

;; <LOWEST_LINE>'s bytes: the lowest line renumbered.
LowestLine = $06

.endscope

.scope RamTest continued

;; The high byte of <CheckAddress>.
;; Also: R3H (PA1)
CheckAddressHigh = $07

;; The address written (2 bytes): the fill's, then the gallop's neighbor.
;; Also: R4L (PA1)
WriteAddress = $08

.endscope

.scope Renumber continued

;; <HIGHEST_LINE>'s bytes: the highest line renumbered.
HighestLine = $08

.endscope

.scope RamTest continued

;; The high byte of <WriteAddress>.
;; Also: R4H (PA1)
WriteAddressHigh = $09

;; The gallop's test cell (2 bytes).
;; Also: R5L (PA1)
TestCell = $0A

;; The high byte of <TestCell>.
;; Also: R5H (PA1)
TestCellHigh = $0B

.endscope

.scope Relocate continued

;; Where the instruction being relocated is copied (3 bytes), for SWEET16 to adjust its address: R5's high byte, then
;; R6, <OPERAND>.
;; Also: INST (PA1)
Instruction = $0B

.endscope

.scope RamTest continued

;; The gallop's bit mask (2 bytes), $0001 up to 2^n: the bit that makes the neighbor's address from the test cell's.
;; Also: R6L (PA1)
GallopMask = $0C

;; The high byte of <GallopMask>.
;; Also: R6H (PA1)
GallopMaskHigh = $0D

;; The data bits that failed, which <PrintFailingChips> reports.
;; Also: BADBITS (UNKN)
BadBits = $0E

;; Where <PrintFailingChips> keeps Y.
;; Also: YSAVE (UNKN)
KeptY = $0F

.endscope

.scope Renumber continued

;; R11's bytes, the new line number pass 1 prints.
;; Also: R11L (PA1)
NewNumber = $16

;; The high byte of <NewNumber>.
;; Also: R11H (PA1)
NewNumberHigh = $17

.endscope

.scope HiResGraphics

;; The shape table address the drawing routines walk (2 bytes): the shape being drawn, or the page being filled.
;; Also: SHAPEL (PA1)
ShapePointer = $1A

;; The high byte of <ShapePointer>.
;; Also: SHAPEH (PA1)
ShapePointerHigh = $1B

;; The color byte being plotted: <Color>, its alternating dots flipped for odd bytes so the color's dots fall on the
;; right columns.
;; Also: HCOLOR1 (PA1)
ShiftedColor = $1C

;; The count of dots <Line> has left to draw (2 bytes, counting up to 0), with X as its low byte.
;; Also: COUNTH (PA1)
CountHigh = $1D

;; The address of the screen line being drawn on (2 bytes), which <Position> sets: <LowResBase>'s bytes.
;; Also: HBASL (PA1)
LineBase = $26

;; The high byte of <LineBase>.
;; Also: HBASH (PA1)
LineBaseHigh = $27

.endscope

.scope TapeVerify

;; The running checksum of the bytes read, as the Monitor's <ReadCassette> keeps it: <PlotMask>'s byte.
;; Also: CHKSUM (PA1)
Checksum = $2E

.endscope

.scope HiResGraphics continued

;; The bit of the screen byte the next dot is in, with bit 7 set, so that a plot keeps the color's bit 7:
;; <PlotColor>'s byte.
;; Also: HMASK (PA1)
DotMask = $30

.endscope

.scope RamTest continued

;; The first page of the block: the start the Monitor leaves in A1's high byte.
FirstPage = $3D

;; The number of pages: the count the Monitor leaves in A2's low byte.
PageCount = $3E

.endscope


;; Inherit: <IntegerBasic:LowMemory>
;; Also: LOMEM (IBSM), LOMEML (PA1)
LowMemory = $4A

;; The high byte of <LowMemory>.
;; Also: LOMEMH (PA1)
LowMemoryHigh = $4B

;; Inherit: <IntegerBasic:HighMemory>
;; Also: HIMEM (IBSM, PA1)
HighMemory = $4C

.scope HiResGraphics continued

;; The line's horizontal distance (2 bytes) for <Line>, and the step along the shape's direction for <Draw>.
;; Also: DXL (PA1)
DistanceX = $50

.endscope


;; Inherit: <IntegerBasic:NounStackLow>
;; Also: NOUNSTKL (IBSM)
NounStackLow = $50

.scope HiResGraphics continued

;; The high byte of <DistanceX>.
;; Also: DXH (PA1)
DistanceXHigh = $51

;; The bits of the shape byte <Draw> has left to draw, three at a time: the same byte as <DistanceXHigh>.
;; Also: SHAPEX (PA1)
ShapeBits = $51

;; The line's vertical distance for <Line>, and the step at right angles to the shape's direction for <Draw>.
;; Also: DY (PA1)
DistanceY = $52

;; The direction: the quadrant of a shape's rotation, or which way a line goes.
;; Also: QDRNT (PA1)
Direction = $53

;; The error term (2 bytes) <Line> and <Draw> step by.
;; Also: EL (PA1)
ErrorTerm = $54

;; The high byte of <ErrorTerm>.
;; Also: EH (PA1)
ErrorTermHigh = $55

.endscope


;; Inherit: <IntegerBasic:ProgramStart>
;; Also: PP (IBSM, PA1), PPL (PA1)
ProgramStart = $CA

;; The high byte of <ProgramStart>.
;; Also: PPH (PA1)
ProgramStartHigh = $CB

;; Inherit: <IntegerBasic:VariablesEnd>
;; Also: PV (IBSM), PVL (PA1)
VariablesEnd = $CC

;; The high byte of <VariablesEnd>.
;; Also: PVH (PA1)
VariablesEndHigh = $CD

;; Inherit: <IntegerBasic:Accumulator>
;; Integer BASIC leaves a noun's value here, and its cassette routines a program's length. Its old name ACC is given in
;; prose, as here it would clash with the Monitor's ACC, <SavedA>.
;; Also: ACL (PA1)
Accumulator = $CE

.scope TapeVerify continued

;; The program's length (2 bytes), <HighMemory> - <ProgramStart>, which the tape's header holds: <Accumulator>'s bytes,
;; where Integer BASIC's `SAVE` and `LOAD` keep it.
;; Also: PRLEN (PA1)
ProgramLength = $CE

.endscope


;; The high byte of <Accumulator>.
;; Also: ACH (PA1)
AccumulatorHigh = $CF

;; Inherit: <IntegerBasic:SavedX>
;; Integer BASIC's own name for it here is the Monitor's, <SavedX>.
;; Also: XSAVE (IBSM, PA1)
BasicSavedX = $D8

.scope Music continued

;; `TIMBRE` (POKE 765): the duty cycle, 2 to 64, which <LookUp> shifts the note's period by.
;; Also: VOICE (PA1)
Timbre = $02FD

;; `TIME` (POKE 766): the note's length, 1 to 255.
;; Also: LONG (PA1)
Duration = $02FE

;; `PITCH` (POKE 767): the note, 1 to 50, or 0 for a rest.
;; Also: NOTE (PA1)
Pitch = $02FF

.endscope

.scope HiResGraphics continued

;; The X coordinate (2 bytes) of the last point plotted or the end of the last line, where the next line starts.
;; Also: X0L (PA1)
LastX = $0320

;; The high byte of <LastX>.
;; Also: X0H (PA1)
LastXHigh = $0321

;; The Y coordinate of the last point plotted or the end of the last line.
;; Also: Y0 (PA1)
LastY = $0322

;; Where the routines BASIC calls keep X, which BASIC needs back.
;; Also: BXSAV (PA1)
KeptX = $0323

;; The color, as a byte of dots, that <Position> sets <ShiftedColor> from for <Plot>, <Line> and <Draw> to draw with.
;; Also: HCOLOR (PA1)
Color = $0324

;; The byte of the screen line the next dot is in, 0 to 39.
;; Also: HNDX (PA1)
ByteIndex = $0325

;; The page drawn on: $20 for $2000-$3FFF (the default) or $40 for $4000-$5FFF.
;; Also: HPAG (PA1)
Page = $0326

;; How many times <Draw> repeats each step of a shape: its scale.
;; Also: SCALE (PA1)
Scale = $0327

;; The shape table's address (2 bytes), which <LoadShapes> sets.
;; Also: SHAPXL (PA1)
ShapeTable = $0328

;; The high byte of <ShapeTable>.
;; Also: SHAPXH (PA1)
ShapeTableHigh = $0329

;; The collision count of <Draw> and <DrawInverted>: the dots <Draw> found already its color, and those
;; <DrawInverted> found dark on its steps along the direction and already the color on its steps at right angles.
;; Also: COLLSN (PA1)
Collisions = $032A

;; INIT (CALL -12288): shows hi-res graphics with four lines of text below, on whichever page the display shows (page
;; 1 unless a program has switched it), and clears page 1 to black.
;; Out: Page = page 1
;; Uses: A, Y
;; Keeps: X
;; Also: SETHRL (PA1)
ShowAndClear = $D000

;; CLEAR (CALL -12274): clears the page drawn on to black.
;; Keeps: X
;; Also: HCLR (PA1)
Clear = $D00E

;; Fills the page drawn on with the color in A, its alternating dots flipped in every other byte, as a line of the
;; color shows them.
;; In: A = the color
;; Keeps: X
;; Also: BKGND0 (PA1)
Fill = $D010

.endscope

.scope HiResGraphics continued
.scope Fill

;; Also: BKGND (PA1)
FillPage = $D012

;; Also: BKGND1 (PA1)
NextFillByte = $D01B

.endscope
.endscope

.scope HiResGraphics continued

;; Moves to a point without plotting: sets <LineBase>, <ByteIndex> and <DotMask> for it, and keeps it in <LastX> and
;; <LastY>.
;;
;; The line's address interleaves Y's bits as the screen does: Y's bits 6 and 7 pick a third of the page (40 bytes
;; apart in each $80), bits 3 to 5 the $80 block in each $400, and bits 0 to 2 the $400 block.
;; In: A = Y, X = X's low byte, Y = X's high byte
;; Out: ShiftedColor = <Color>, flipped for an odd byte, Y = the byte index
;; Entry:
;;   SetColor = sets <ShiftedColor> to A, flipped when carry is set, for an odd byte
;; Also: HPOSN (PA1)
Position = $D02E

.endscope

.scope HiResGraphics continued
.scope Position

;; Also: HPOSN1 (PA1)
NextByte = $D062

;; Also: HPOSN2 (PA1)
Divide = $D063

;; Sets <ShiftedColor> to A, flipped when carry is set.
;; Also: HPOSN3 (PA1)
SetColor = $D075

.endscope
.endscope

.scope HiResGraphics continued

;; Plots a point in <Color>.
;; In: A = Y, X = X's low byte, Y = X's high byte
;; Entry:
;;   AtPosition = plots at the point <Position> set, with Y = its byte index
;; Also: HPLOT (PA1)
Plot = $D07A

.endscope

.scope HiResGraphics continued
.scope Plot

;; Sets the dot's bit in the screen byte to <ShiftedColor>'s.
;; Also: HPLOT1 (PA1)
AtPosition = $D07D

.endscope
.endscope

.scope HiResGraphics continued

;; Moves the point one dot left or right, into the next byte at an edge of one, wrapping around the line.
;;
;; Apple's listing calls the return at <HiResGraphics::StepHorizontal::Done> RTS1.
;; In: negative = set for left, clear for right, Y = the byte index
;; Out: Y = the byte index, DotMask = the new dot's mask, ByteIndex = its byte, ShiftedColor = the color for that byte
;; Keeps: X
;; Entry:
;;   AlternateColor = flips the color in A, <ShiftedColor>, into <ShiftedColor> for the next byte when its dots
;;     alternate (green, violet, orange, blue); black and white stay
;; Also: LFTRT (PA1)
StepHorizontal = $D088

.endscope

.scope HiResGraphics continued
.scope StepHorizontal

;; Also: LEFT (PA1)
Left = $D08A

;; Also: LR1 (PA1)
StoreMask = $D091

;; Also: LEFT1 (PA1)
PreviousByte = $D094

;; The byte's last dot, bit 6, with bit 7 set.
;; Also: LEFT2 (PA1)
LastDot = $D099

;; Also: NEWNDX (PA1)
NewByte = $D09B

;; Also: CSHIFT (PA1)
ShiftColor = $D0A0

;; Flips <ShiftedColor> for the next byte when the color's dots alternate: then A shifted left is $40 to $BF.
;; Also: CSHFT2 (PA1)
AlternateColor = $D0A2

Done = $D0AD

;; Also: RIGHT (PA1)
Right = $D0AE

.endscope
.endscope

.scope HiResGraphics continued

;; Takes one step of a shape for <DrawInverted>: inverts the dot first when the vector plots, counting it in
;; <Collisions> when it was dark; then moves the point one dot in the vector's direction.
;;
;; A shape's vectors are 3 bits each: bit 2 says to plot, and bits 0 and 1 are the direction, 0 up, 1 right, 2 down
;; and 3 left, to which <Direction>'s quadrant and the carry add. The carry is clear for the step along the
;; direction, and set for the step at right angles to it. Apple's listing calls the moves `UP` and `DOWN`;
;; nothing in Programmer's Aid enters `DOWN`.
;; In: ShapeBits = the vector in bits 0 to 2, Y = the byte index
;; Out: Y = the byte index
;; Keeps: X
;; Entry:
;;   Draw = the same for <Draw>: plots the dot in <ShiftedColor> when the vector plots, counting it in <Collisions>
;;     when it was already that color, then moves along the direction
;;   DrawTurned = <Draw>'s, with the carry set, which moves at right angles; <DrawInverted> uses it too, so its
;;     turned steps plot in the color instead of inverting
;;   UpOrDown = moves one line up, or down when negative is set and the carry clear, as <Line> steps
;; Also: LRUDX1 (PA1)
Step = $D0C0

.endscope

.scope HiResGraphics continued
.scope Step

;; Also: LRUDX2 (PA1)
Invert = $D0C1

;; Clears the carry for <Draw>'s step along the direction.
;; Also: LRUD1 (PA1)
Draw = $D0D8

;; Plots the dot in <ShiftedColor> when the vector plots.
;; Also: LRUD2 (PA1)
DrawTurned = $D0D9

;; Also: LRUD3 (PA1)
StoreDot = $D0EA

;; Moves the point in the vector's direction plus the quadrant and the carry: bit 0 picks left and right or up and
;; down, bit 1 which way.
;; Also: LRUD4 (PA1)
Move = $D0EE

;; The byte 3, the operand above, which BIT tests for bits 0 and 1 of a line's high byte, its $100 block.
;; Also: EQ3 (PA1)
MaskBits0And1 = $D0F3

;; Also: LRUD (PA1)
MoveLeftOrRight = $D0F7

;; Moves up, or down when negative is set.
;; Also: UPDWN (PA1)
UpOrDown = $D0F9

;; Also: UP1 (PA1)
UpInGroup = $D111

;; Also: UP5 (PA1)
StoreUpLow = $D11C

;; Also: UP2 (PA1)
UpWrap = $D121

;; Also: UP3 (PA1)
UpRotate = $D123

;; Also: UP4 (PA1)
UpPlain = $D125

;; Also: UPDWN1 (PA1)
StoreHigh = $D127

;; Moves down a line. Apple's listing calls it `DOWN`.
Down = $D12A

;; Moves down a line, with the carry clear.
;; Also: DOWN4 (PA1)
DownFromA = $D12B

;; The byte 4, the operand above, which BIT tests for bit 2.
;; Also: EQ4 (PA1)
MaskBit2 = $D12E

;; Also: DOWN3 (PA1)
StoreDownLow = $D14A

;; Also: DOWN1 (PA1)
DownWrap = $D151

;; Also: DOWN2 (PA1)
DownRotate = $D153

.endscope
.endscope

.scope HiResGraphics continued

;; Draws a line from the point <Position> or the last line left, as if it were (0,0), to the point that many dots from
;; it: <Line> with <LastX> and <LastY> cleared, which then hold the offset, not where the line ends.
;; In: A = the X offset's low byte, X = its high byte, Y = the Y offset
;; Also: HLINRL (PA1)
LineFromOrigin = $D157

;; Draws a line in <ShiftedColor> from the last point plotted (<LastX>, <LastY>) to a point, which becomes the last.
;;
;; It plots the dot it is at, then moves one dot, along X or up or down as the error term says, until it has plotted
;; |dx| + |dy| + 1 dots, both ends included; it ends through <FindCoordinates::Return>.
;; In: A = the X's low byte, X = its high byte, Y = the Y, ByteIndex = the last point's byte, LineBase = its line,
;;   DotMask = its mask, ShiftedColor = the color for its byte, as <Position> or the last line left them
;; Also: HLIN (PA1)
Line = $D164

.endscope

.scope HiResGraphics continued
.scope Line

;; Also: HLIN2 (PA1)
StoreDistanceX = $D17C

;; DistanceY = -|the change in Y| - 1.
;; Also: HLIN3 (PA1)
StoreDistanceY = $D197

;; Also: MOVEX (PA1)
MoveX = $D1AD

;; Also: MOVEX2 (PA1)
StepY = $D1B2

;; Also: HCOUNT (PA1)
PlotDot = $D1BC

;; Also: HLIN4 (PA1)
NextDot = $D1CF

.endscope
.endscope

.scope HiResGraphics continued

;; Each dot's bit in a screen byte, from bit 0, the leftmost, to bit 6, with bit 7 set.
;; Also: MSKTBL (PA1)
PixelMasks = $D1E3

;; The byte $1C, which BIT tests for bits 2 to 4 of a line's high byte, its $400 block.
;; Also: EQ1C (PA1)
MaskBits2To4 = $D1EA

;; The cosines of each 16th of a quarter turn, times 256: $FF for 0 down to $18, then $FF again. For a rotation n
;; 16ths into its quadrant, <Draw> takes the step along the direction from entry n, and the step at right angles from
;; entry 16 - n, plus 1, which makes it 0 for n = 0.
;; Also: COS (PA1)
Cosines = $D1EB

;; FIND (CALL -11780): works out the last point drawn from the screen position, and puts it in <LastX> and <LastY>,
;; where BASIC can read it.
;; Out: LastX/LastXHigh = X, LastY = Y
;; Keeps: Y
;; Also: HFIND (PA1)
FindCoordinates = $D1FC

.endscope

.scope HiResGraphics continued
.scope FindCoordinates

;; Also: HFIND1 (PA1)
CountBit = $D226

;; Also: HFIND2 (PA1)
StoreX = $D237

;; Also: RTS2 (PA1)
Return = $D23A

.endscope
.endscope

.scope HiResGraphics continued

;; Draws a shape in <ShiftedColor>, rotated and scaled by <Scale>, at the point <Position> set, counting in
;; <Collisions> the dots already that color.
;;
;; Each byte of the shape holds up to three vectors, from bits 0 to 2 up; a byte of 0 ends it.
;; In: X = the shape's address, low byte, Y = its high byte, A = the rotation, 0 to 63 (16 is a quarter turn)
;; Also: DRAW (PA1)
Draw = $D23B

.endscope

.scope HiResGraphics continued
.scope Draw

;; Splits the rotation into its quadrant and the steps for its 16th of a quarter turn.
;; Also: DRAW1 (PA1)
Rotate = $D23F

;; Also: DRAW2 (PA1)
Start = $D258

;; Also: DRAW3 (PA1)
NextVector = $D262

;; Takes the vector's steps, <Scale> times: along the direction when <ErrorTerm> carries, and at right angles when
;; its high byte does.
;; Also: DRAW4 (PA1)
Repeat = $D26D

;; Also: DRAW5 (PA1)
TurnedStep = $D27A

;; Also: DRAW6 (PA1)
NextRepeat = $D285

;; Also: DRAW7 (PA1)
NextShapeByte = $D295

.endscope
.endscope

.scope HiResGraphics continued

;; Draws a shape as <Draw> does, but inverts the dots of its steps along the direction instead of setting them, so
;; drawing it again erases those; its steps at right angles go through <Step::DrawTurned>, which sets them.
;; In: X = the shape's address, low byte, Y = its high byte, A = the rotation, 0 to 63 (16 is a quarter turn)
;; Also: XDRAW (PA1)
DrawInverted = $D29A

.endscope

.scope HiResGraphics continued
.scope DrawInverted

;; Also: XDRAW1 (PA1)
Rotate = $D29E

;; Also: XDRAW2 (PA1)
Start = $D2B7

;; Also: XDRAW3 (PA1)
NextVector = $D2C1

;; Also: XDRAW4 (PA1)
Repeat = $D2CC

;; Also: XDRAW5 (PA1)
TurnedStep = $D2D9

;; Also: XDRAW6 (PA1)
NextRepeat = $D2E4

;; Also: XDRAW7 (PA1)
NextShapeByte = $D2F4

.endscope
.endscope

.scope HiResGraphics continued

;; POSN (CALL -11527): moves to (`X0`, `Y0`) in the color `COLR` without plotting.
;; Out: Y = the byte index
;; Keeps: X
;; Also: BPOSN (PA1)
BasicPosition = $D2F9

;; PLOT (CALL -11506): plots (`X0`, `Y0`) in the color `COLR`.
;; Keeps: X
;; Also: BPLOT (PA1)
BasicPlot = $D30E

;; `LINE` (CALL -11500): draws a line in the color `COLR` from the last point to (`X0`, `Y0`).
;; Keeps: X
;; Also: BLIN1 (PA1)
BasicLine = $D314

.endscope

.scope HiResGraphics continued
.scope BasicLine

;; Also: BLINE (PA1)
ToPoint = $D31E

.endscope
.endscope

.scope HiResGraphics continued

;; BKGND (CALL -11471): fills the page drawn on with the color `COLR`.
;; Keeps: X
;; Also: BGND (PA1)
BasicFill = $D331

;; DRAW (CALL -11465): moves to (`X0`, `Y0`), then draws shape number `SHAPE` as <BasicDraw> does.
;; Keeps: X
;; Also: BDRAW1 (PA1)
BasicMoveAndDraw = $D337

;; DRAW1 (CALL -11462): draws shape number `SHAPE` at the last point, rotated by `ROT` and scaled by `SCALE`.
;; Keeps: X
;; Also: BDRAW (PA1)
BasicDraw = $D33A

;; Moves to (`X0`, `Y0`), then draws shape number `SHAPE` as <BasicDrawInverted> does.
;; Keeps: X
;; Also: BXDRW1 (PA1)
BasicMoveAndDrawInverted = $D344

;; Draws shape number `SHAPE` at the last point as <DrawInverted> does.
;; Keeps: X
;; Also: BXDRAW (PA1)
BasicDrawInverted = $D347

;; Reads the shape's parameters from BASIC's variables: sets <Scale> from `SCALE`, and finds shape number `SHAPE` in the
;; table at <ShapeTable>; RANGE ERR if a value is over 255, or the shape is 0 or past the table's count.
;; In: X = BASIC's X, which it keeps in <KeptX>
;; Out: A = the rotation, `ROT`, X = the shape's address, low byte, Y = its high byte
;; Also: BDRAWX (PA1)
ShapeParameters = $D351

.endscope

.scope HiResGraphics continued
.scope ShapeParameters

;; The shape's offset is the table's word at 2 x its number.
;; Also: BDRWX1 (PA1)
FindShape = $D37B

;; Also: BDRWX2 (PA1)
ShapeAddress = $D381

.endscope
.endscope

.scope HiResGraphics continued

;; Reads `COLR`, BASIC's third variable, as a byte; RANGE ERR if it is over 255.
;; Out: A = the color
;; Keeps: X
;; Also: PCOLR (PA1)
ReadColor = $D390

;; Reads a BASIC variable as a byte; RANGE ERR if it is over 255.
;; In: Y = the offset of its value's high byte from <LowMemory>
;; Out: A = the value, zero = set when it is 0
;; Keeps: X
;; Also: PBYTE (PA1)
ReadByteVariable = $D392

.endscope

.scope HiResGraphics continued
.scope ReadByteVariable

;; Also: RTSB (PA1)
Return = $D399

.endscope
.endscope

.scope HiResGraphics continued

;; Reads `X0`, BASIC's first variable; RANGE ERR if it is over 279.
;; In: X = BASIC's X, which it keeps in <KeptX>
;; Out: X = its low byte, Y = its high byte
;; Entry:
;;   OutOfRange = Integer BASIC's RANGE ERR, for a BASIC variable out of range
;; Also: GETX0 (PA1)
ReadX = $D39A

.endscope

.scope HiResGraphics continued
.scope ReadX

;; Also: RERR1 (PA1)
OutOfRange = $D3AC

.endscope
.endscope

.scope HiResGraphics continued

;; Reads `Y0`, BASIC's second variable; RANGE ERR if it is over 191.
;; Out: A = `Y0`
;; Keeps: X
;; Also: GETY0 (PA1)
ReadY = $D3AF

;; SHLOAD (CALL -11335): loads a shape table from tape to $0800, after a 2-byte length, and moves <LowMemory> above it;
;; MEM FULL if it would reach the program.
;; Out: ShapeTable/ShapeTableHigh = $0800
;; Keeps: X
;; Also: SHLOAD (PA1)
LoadShapes = $D3B9

.endscope

.scope HiResGraphics continued
.scope LoadShapes

;; Also: SHLOD1 (PA1)
SetLomem = $D3E9

;; Also: MFULL1 (PA1)
MemoryFull = $D3FD

.endscope
.endscope

.scope Renumber continued

;; Renumbers every line: sets the range to lines 0 to 65535, then falls into <RenumberRange>.
;; In: FIRST_NUMBER = the first new number, STEP = the step, in SWEET16's registers
;; Also: RENX (PA1)
RenumberAll = $D400

;; Renumbers the program's lines from <LOWEST_LINE> to <HIGHEST_LINE>, starting at <FIRST_NUMBER> and stepping by
;; <STEP>, printing each change; RANGE ERR if the new numbers would put the lines out of order, MEM FULL if the table
;; does not fit.
;;
;; The table of old numbers, a word per line renumbered, grows up from <VariablesEnd>, the end of the variables, toward
;; <ProgramStart>.
;; In: FIRST_NUMBER = the first new number, STEP = the step, LOWEST_LINE = the lowest line renumbered,
;;   HIGHEST_LINE = the highest, all in SWEET16's registers
;; Also: RENUM (PA1)
RenumberRange = $D408

.endscope

.scope Renumber continued
.scope RenumberRange

;; Finds the room for the table: from <VariablesEnd> up to <ProgramStart>.
;; Also: RNUM3 (PA1)
FindTable = $D410

;; Pass 1: each line in the range gets the next new number, and its old number goes in the table.
;; Also: PASS1 (PA1)
Pass1 = $D41C

;; Puts the old number in the table, and prints `old->new`.
;; Also: P1A (PA1)
InRange = $D432

;; A line below the range: its number must be below the first new number, which the lines in the range start at.
;; Also: P1B (PA1)
BelowRange = $D457

;; Also: RERR (PA1)
OutOfOrder = $D45A

;; Also: MERR (PA1)
MemoryFull = $D45E

;; A line above the range: its number must be above the last new number given, or the first new number when no
;; line was in the range. Pass 1 ends here, as the lines after it are above the range too.
;; Also: P1C (PA1)
AboveRange = $D462

;; Pass 2: every line number in the program, and every number after a token that takes one, that is in the table
;; becomes its new number.
;; Also: PASS2 (PA1)
Pass2 = $D466

;; Takes the next line: updates its number, then its tokens.
;; Also: P2A (PA1)
NextLine = $D46C

;; Looks the number in R0 up in the table, and writes its new number over it when it is there.
;; Also: UPDATE (PA1)
Update = $D472

;; Also: UD2 (PA1)
NextTableEntry = $D477

;; Also: UD3 (PA1)
AfterNumber = $D485

;; A number constant: its value, a line number to update when the token before it takes one.
;; Also: GOTCON (PA1)
GotNumber = $D489

;; Takes the next token.
;; Also: ITEM (PA1)
NextToken = $D48D

;; Skips a name, a string or a remark: the bytes with bit 7 set.
;; Also: SKPASC (PA1)
SkipText = $D494

;; Checks a token: a string or a remark is skipped, and GOSUB, GOTO, THEN and LIST make the number after them a line
;; number.
;; Also: CHKTOK (PA1)
CheckToken = $D49A

;; The number after this token is a line number: <LINE_NUMBER_MODE> becomes 0, which the number's DCR makes -1.
;; Also: CONTST (PA1)
LineNumberNext = $D4B8

;; Also: CONTS2 (PA1)
SetMode = $D4B9

.endscope
.endscope

.scope Renumber continued

;; APPEND (CALL -11076): loads a program from tape in front of the one in memory, whose lines must all be numbered
;; higher.
;;
;; It sets <HighMemory> to <ProgramStart>, so Integer BASIC's <Statements::Load> puts the program from tape below the
;; one in memory, then puts <HighMemory> back, so both show. After MEM FULL, CALL -11059 (<Renumber::Append::Restore>)
;; brings the program in memory back.
;; Entry:
;;   Restore = puts back the <HighMemory> Append kept, after a tape load or after MEM FULL
;;   Done = returns from SWEET16 and to the caller; <RenumberRange> ends here too
;; Also: APPEND (PA1)
Append = $D4BC

.endscope

.scope Renumber continued
.scope Append

;; After a tape load, or CALL -11059 after MEM FULL: puts back the <HighMemory> <Append> kept, so both programs
;; show.
Restore = $D4CD

;; Apple's listing calls it DONE.
Done = $D4D3

.endscope
.endscope

.scope Relocate continued

;; D4D5G: points the Monitor's Control-Y command at <Command>.
;; Keeps: X
;; Also: RELSETUP (UNKN)
SetUp = $D4D5

;; The Control-Y command: defines the blocks when the command line goes on with `*`, else relocates the segment from
;; A1 to A2 to the one at A4.
;;
;; Each instruction is copied to <Instruction> and its length found with the Monitor's <DecodeOpcode>; a 3-byte
;; instruction's address, or a zero-page one's, read as $00xx, is moved with the block when it lies in the source block.
;; An immediate operand and a branch's offset are copied unchanged.
;; In: CommandPosition = the index after Control-Y in <InputBuffer>, Address1 = the segment's start, Address2 = its
;;   end, Address4 = where it goes
;; Out: CommandPosition = after the `*`, when it defines the blocks; otherwise <Address1> and <Address4> are past the
;;   segment and its copy
;; Also: RELOC (PA1)
Command = $D4DC

.endscope

.scope Relocate continued
.scope Command

;; Also: RELOC2 (PA1)
NextInstruction = $D4F1

;; Copies the instruction at A1 to <Instruction>, all 3 bytes whatever its length.
;; Also: GETINS (PA1)
CopyInstruction = $D4F3

;; Moves the operand with the block when it lies in the source block.
;; Also: XLATE (PA1)
Translate = $D50F

;; Also: SW16RT (PA1)
Translated = $D51C

;; Also: STINST (PA1)
StoreInstruction = $D51D

;; Copies the instruction to A4, stepping A1 and A4, until past A2.
;; Also: STINS2 (PA1)
StoreByte = $D51F

.endscope
.endscope

.scope TapeVerify continued

;; D52EG: points the Monitor's Control-Y command at <VerifyBlock>.
;; Keeps: X
;; Also: TVSETUP (UNKN)
SetUp = $D52E

;; CALL -10955: checks the Integer BASIC program in memory against the one on tape, header first, as Integer BASIC's
;; `LOAD` reads them.
;; Keeps: X
;; Also: VFYBSC (PA1)
VerifyProgram = $D535

.endscope

.scope TapeVerify continued
.scope VerifyProgram

;; ProgramLength = <HighMemory> - <ProgramStart>, low byte with X = $FF, then high byte with X = 0.
;; Also: GETLEN (PA1)
GetLength = $D53A

.endscope
.endscope

.scope TapeVerify continued

;; Checks memory from A1 to A2 against the tape: the Monitor's <ReadCassette>, comparing instead of storing, with the
;; same timing.
;;
;; A difference prints ERR, then `address-memory (tape)` on the line after, and ends the check. Otherwise, at the end,
;; <ReadCassetteChecksum> checks the checksum, beeping, with ERR when it is wrong.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last
;; Also: TAPEVFY (PA1)
VerifyBlock = $D554

.endscope

.scope TapeVerify continued
.scope VerifyBlock

;; Waits out the header's half cycles for the shorter one of the sync bit.
;; Also: VRFY2 (PA1)
FindSync = $D561

;; Reads a byte and compares it with the next in memory.
;; Also: VRFY3 (PA1)
NextByte = $D56D

;; Adds the byte to the checksum and steps A1, until past A2; then checks the checksum.
;; Also: VFYLOOP (PA1)
Matched = $D572

;; Compares the byte read with memory, after a delay that keeps the timing of the Monitor's read, which stores the
;; byte here.
;; Also: EXTDEL (PA1)
Compare = $D580

.endscope
.endscope


;; Points the Monitor's Control-Y command at a routine: writes JMP and the routine's address to <UserJump>, where the
;; Monitor jumps for Control-Y.
;; In: A = the routine's address, low byte, Y = its high byte
;; Uses: A
;; Keeps: X, Y
;; Also: SETCTLY (PA1)
SetControlY = $D5B0

.scope RamTest continued

;; D5BCG: points the Monitor's Control-Y command at <Command>.
;; Keeps: X
;; Also: SETUP (PA1)
SetUp = $D5BC

;; The Control-Y command: tests <PageCount> pages from page <FirstPage> with $00, then $FF, and beeps.
;; In: FirstPage = the first page, PageCount = the number of pages
;; Also: RAMTST (PA1)
Command = $D5C3

;; Tests the block with the data in A: fills it and checks it, then gallops.
;; In: A = the data, FirstPage = the first page, PageCount = the number of pages
;; Out: X = 0, Y = 0
;; Also: TEST (PA1)
TestBlock = $D5D0

.endscope

.scope RamTest continued
.scope TestBlock

;; Fills the block.
;; Also: TEST01 (PA1)
Fill = $D5EA

;; Checks the fill; a byte that differs prints `address expected bad ERR` and the failing chips.
;; Also: TEST02 (PA1)
Check = $D5F6

;; Also: TEST03 (PA1)
NextCheck = $D60F

;; Gallops on the next test cell: it gets the inverse while each neighbor is written.
;; Also: TEST04 (PA1)
NextTestCell = $D619

;; Writes the next neighbor with the inverse, then the data, checking the test cell each time.
;; Also: TEST05 (PA1)
NextNeighbor = $D623

.endscope
.endscope

.scope RamTest continued

;; Writes the gallop data to the test cell's neighbor, and checks that the test cell kept its data, the inverse.
;;
;; A test cell that changed gets the inverse back and prints the cell and the expected data; then, where RAMTESTFIX is
;; 1, the bad data, the neighbor's address and the gallop data, then ERR. The chip jumps to $02CB instead.
;; In: A = the gallop data, TestCell = the test cell, GallopMask = the bit that makes the neighbor, Y = 0
;; Also: TEST6 (PA1)
TestNeighbor = $D645

;; Prints a byte and a space, then ERR, beeping, and a return.
;; In: A = the byte
;; Entry:
;;   EndLine = prints a return
;; Also: PRBYCR (PA1)
PrintByteAndError = $D67F

.endscope

.scope RamTest continued
.scope PrintByteAndError

;; Prints a return.
EndLine = $D685

.endscope
.endscope

.scope RamTest continued

;; Prints a byte in hexadecimal and a space.
;; In: A = the byte
;; Uses: A
;; Also: PRBYSP (PA1)
PrintByteSpace = $D68A

;; Prints the bad data, ERR, and then each failing chip as ` r-c`: its row, D if the block starts below $5000 and E
;; otherwise, and the socket of the data bit that differs; then a return.
;; In: A = the bad data, TestData = the data expected, FirstPage = the block's first page
;; Keeps: Y
;; Also: ERRBITS (UNKN)
PrintFailingChips = $D692

;; The last digit of each data bit's socket, from bit 7 (10, printed with its 1) to bit 0 (3); the last two are never
;; read.
;; Also: SOCKETS (UNKN)
SocketDigits = $D6D3

.endscope

.scope Renumber continued

;; CALL -10531: renumbers every line, from `START` by `STEP`.
BasicRenumberAll = $D6DD

;; CALL -10521: renumbers the lines from `FROM` to `TO`, from `START` by `STEP`.
;; Entry:
;;   SetNumbering = takes the highest line from A (low) and Y (high), then `START` and `STEP`, and renumbers
BasicRenumberRange = $D6E7

.endscope

.scope Renumber continued
.scope BasicRenumberRange

;; Takes the highest line from A and Y, then `START` and `STEP`, and renumbers.
SetNumbering = $D6F5

.endscope
.endscope

.scope Renumber continued

;; Reads the value of the variable at an offset from <LowMemory>.
;; In: Y = the offset of its value
;; Out: A = the value's low byte, Y = its high byte
;; Keeps: X
ReadVariable = $D70E

.endscope

.scope Music continued

;; CALL -10473: plays the note <Pitch> for the time <Duration>, in the timbre <Timbre>.
;; In: Pitch = the note, 0 to 50, Duration = its length, Timbre = its duty cycle
;; Keeps: X
;; Also: ENTRY (PA1)
PlayNote = $D717

;; Plays the note <LookUp> set up: toggles the speaker after <FirstHalfCount> loops and again after <SecondHalfCount>,
;; counting <NoteLength> up once a loop, and returns when it reaches 0.
;;
;; The paths through a loop take nearly the same time: where <NoteLength>'s low byte does not carry, a NOP and a JMP
;; stand for the INC of its high byte, and the JMPs to the next line stand for a taken branch; the carry, once in 256
;; loops, takes 2 cycles more. Apple's listing calls the second half `DOWN`, which here would clash with
;; <HiResGraphics::Step::Down>'s.
;; In: FirstHalfCount = the loops of the first half, SecondHalfCount = of the second, NoteLength = the length, as a
;;   negative count
;; Keeps: X
;; Also: PLAY (PA1)
Play = $D71A

.endscope

.scope Music continued
.scope Play

;; Also: PLAY2 (PA1)
FirstHalfLoop = $D71F

;; Also: PATH1 (PA1)
FirstNotCarried = $D728

;; Also: PATH2 (PA1)
CountFirstHalf = $D72C

;; Also: PATH3 (PA1)
NextFirstHalf = $D732

;; Also: PLAY3 (PA1)
SecondHalfLoop = $D739

;; Also: PATH4 (PA1)
SecondNotCarried = $D742

;; Also: PATH5 (PA1)
CountSecondHalf = $D746

;; Also: PATH6 (PA1)
NextSecondHalf = $D74C

.endscope
.endscope

.scope Music continued

;; Looks the note up: splits its period between <FirstHalfCount> and <SecondHalfCount> as <Timbre> says, and sets
;; <NoteLength> from <Duration>; then plays it, or a rest for note 0.
;;
;; The second half gets the period's first byte shifted right once for each halving that takes <Timbre> down to 1, plus
;; the period's second byte, plus 1, the carry the subtraction leaves; the first half gets the first byte less the
;; shifted part.
;; In: Pitch = the note, Duration = its length, Timbre = its duty cycle
;; Keeps: X
;; Also: LOOKUP (PA1)
LookUp = $D74E

.endscope

.scope Music continued
.scope LookUp

;; Shifts the period right once for each halving that takes the timbre down to 1.
;; Also: SHIFT (PA1)
ShiftByTimbre = $D75B

.endscope
.endscope

.scope Music continued

;; Note 0: waits as long as a note would, silently.
;; In: NoteLength = the length, as a negative count
;; Keeps: X
;; Also: REST (PA1)
Rest = $D782

.endscope

.scope Music continued
.scope Rest

;; Also: REST2 (PA1)
CountRest = $D787

;; Also: REST3 (PA1)
RestNotCarried = $D790

;; Also: REST4 (PA1)
NextRest = $D794

.endscope
.endscope

.scope Music continued

;; Each note's period, as two loop counts that <LookUp> splits into the cycle's halves: note 0's, then the scale's 50.
;; Also: NOTES (PA1)
NotePeriods = $D796

.endscope


;; Inherit: <IntegerBasic:MemoryFullError>
;; Also: MEMFULL (IBSM, PA1), MEMFUL (PA1)
MemoryFullError = $E36B

;; Inherit: <IntegerBasic:PrintDecimal>
;; Also: PRDEC (IBSM, PA1)
PrintDecimal = $E51B

;; Inherit: <IntegerBasic:RangeError>
;; Also: RANGERR (IBSM, PA1), RNGERR (PA1)
RangeError = $EE68

;; Integer BASIC's statements Programmer's Aid calls, under the scope Integer BASIC gives them.
.scope Statements

;; Inherit: <IntegerBasic:Statements::Load>
;; Also: LOAD (IBSM, PA1)
Load = $F0DF

.endscope

;; The Monitor's cassette routines Programmer's Aid calls, under the scope the Monitor gives them.
.scope Cassette

;; Inherit: <IntegerBasic:Cassette::PointAtLength>
;; Also: SETHDR (IBSM), HDRSET (PA1), ACADR (PA1)
PointAtLength = $F11E

;; Inherit: <IntegerBasic:Cassette::PointAtProgram>
;; Also: SETPRG (IBSM), PRGSET (PA1)
PointAtProgram = $F12C

.endscope

;; SWEET16, the 16-bit interpreter in Integer BASIC's ROM, under the scope Integer BASIC gives it.
.scope Sweet16

;; Inherit: <IntegerBasic:Sweet16::Run>
;; Also: SW16 (A2RM78, PA1)
Run = $F689

.endscope


;; Inherit: <Monitor:Disassembler::Decode::Opcode>
;; At $F88E. Relocate calls it to learn each instruction's length.
;; Also: INSDS2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
DecodeOpcode = $F88E

;; Inherit: <Monitor:NextInRangeAndTarget>
;; Also: NXTA4 (A2RM78, A2RM79, IIEROM82, IIETRM85)
NextInRangeAndTarget = $FCB4

.scope Cassette continued

;; Inherit: <Monitor:Cassette::WriteHeader>
;; Also: HEADR (A2RM78, A2RM79, IIEROM82, IIETRM85)
WriteHeader = $FCC9

;; Inherit: <Monitor:Cassette::ReadByte>
;; Also: RDBYTE (A2RM78, A2RM79, IIEROM82)
ReadByte = $FCEC

;; Inherit: <Monitor:Cassette::ReadBit>
;; Also: RD2BIT (A2RM78, A2RM79, IIEROM82)
ReadBit = $FCFA

;; Inherit: <Monitor:Cassette::ReadHalfCycle>
;; Also: RDBIT (A2RM78, A2RM79, IIEROM82)
ReadHalfCycle = $FCFD

.endscope


;; Inherit: <Monitor:PrintAddress>
;; Also: PRA1 (A2RM78, A2RM79, IIEROM82)
PrintAddress = $FD92

;; Inherit: <Monitor:PrintHexByte>
;; Also: PRBYTE (A2RM78, A2RM79, IIEROM82, IIETRM85)
PrintHexByte = $FDDA

;; Inherit: <Monitor:CharacterOut>
;; Also: COUT (A2RM78, A2RM79, IIEROM82, IIETRM85)
CharacterOut = $FDED

;; Inherit: <Monitor:ReadCassette>
;; Also: READ (A2RM78, A2RM79, IIEROM82, IIETRM85)
ReadCassette = $FEFD

;; The Monitor's <ReadCassette> from its wait for the header on: waits out the header tone as <Cassette::WriteHeader>
;; does for A and the carry, then reads the bytes from A1 to A2 and checks them, as <ReadCassette> does.
;;
;; At $FF02, where <ReadCassette> calls <Cassette::WriteHeader> as its delay; <ReadCassette> passes $16 there, and a
;; caller that has already waited for the tone can pass less.
;; In: A = the wait in rounds of 256 half cycles: A + 1 rounds with carry set, A rounds with carry clear but one for A =
;;   0 or 1, X = the first round's half cycles (0 for 256), Address1/Address1High = the first address,
;;   Address2/Address2High = the last
;; Also: READX1 (PA1)
ReadCassetteFromHeader = $FF02

;; The end of the Monitor's <ReadCassette>: reads the checksum byte from the tape, then beeps if it matches the checksum
;; kept in <PlotMask>'s byte, or prints ERR and beeps if it does not.
;;
;; At $FF26.
;; In: PlotMask = the checksum of the bytes read
;; Also: FINISH (PA1)
ReadCassetteChecksum = $FF26

;; Inherit: <Monitor:Beep>
;; Also: BELL (A2RM78, A2RM79, IIEROM82, IIETRM85)
Beep = $FF3A

