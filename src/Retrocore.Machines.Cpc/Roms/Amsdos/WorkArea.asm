; retrocore: style=strict

;; The disk ROM's variables at fixed addresses, a scope for each part. AMSDOS's own are in an <Area> that the firmware
;; gives it at the start.

;; What the CP/M BIOS needs to go to and fro between a program and the firmware.
.scope Bios

;; A jump to <RunFirmware> or <RunFirmwareFast>.
FirmwareJump = $AD33
;; The program's stack while the firmware runs.
Stack = $AD36
;; The program's HL' while the firmware runs.
SavedHl = $AD38
;; HL for the routine that <CallFirmware> calls.
CallHl = $AD3A
;; The firmware's BC', which has the state of the ROMs and the mode.
FirmwareBc = $AD3C
;; Where the firmware's restart for interrupts goes.
FirmwareInterrupt = $AD3E
;; 0 to keep the program's second registers and IY, or $FF not to, from <SetRegisterSave>.
IsFast = $AD40

.endscope

;; The characters that CP/M reads and writes.
.scope Console

;; How often the keyboard is still asked before the cursor is switched on, or 0 if it is on.
CursorDelay = $AD41
;; The characters left of <Command>.
CommandCount = $AD42
;; Characters that are read as if they were typed, from the start on.
Command = $AD43
;; The address of the next character of <Command>.
CommandNext = $ADC3
;; 0 to forget the rest of <Command> when a key is pressed; $FF to keep it.
KeepsCommand = $ADC5
;; What is in the serial chip's register 5 for channel A.
TransmitterA = $ADC6
;; What is in the serial chip's register 5 for channel B.
TransmitterB = $ADC7

.endscope

;; The drives and the disk controller, for AMSDOS and the BIOS.
.scope Disk

;; The address of drive A's <DriveHeader>. Drive B's follows it.
Headers = $BE40
;; The address of drive A's <Parameters>. Drive B's follow them.
Parameters = $BE42
;; The time that the motor gets to come up to speed, in fiftieths of a second.
MotorOnTime = $BE44
;; The time from the last use of a drive until the motor stops, in fiftieths of a second.
MotorOffTime = $BE46
;; The time to wait after writing, in 10 microseconds.
WriteOffTime = $BE48
;; The time that the head needs to settle on a track, in milliseconds.
SettleTime = $BE49
;; The time that the head needs for a track, in milliseconds.
StepTime = $BE4A
;; The number of <Results>.
ResultCount = $BE4B
;; What the disk controller tells after a command: its status registers 0, 1 and 2, and a sector's track, side, number
;; and size.
Results = $BE4C
;; The drive to read from or write to.
Drive = $BE53
;; The track to read from or write to.
Track = $BE54
;; The record in the track to read from or write to.
Record = $BE55
;; The drive of the sector in the buffer.
BufferDrive = $BE56
;; The track of the sector in the buffer.
BufferTrack = $BE57
;; The sector in the buffer, counted from 0 in the track.
BufferSector = $BE58
;; The records left of a new block, or 0.
NewRecords = $BE59
;; The drive of the next record of the new block.
NewDrive = $BE5A
;; The track of the next record of the new block.
NewTrack = $BE5B
;; The next record of the new block, in its track.
NewRecord = $BE5C
;; Not 0 if the sector in the buffer has to be written.
IsChanged = $BE5D
;; Not 0 if there is a sector in the buffer.
IsLoaded = $BE5E
;; $FF when the motor has come up to speed, 0 when it is off or starts.
MotorOn = $BE5F
;; Where a record comes from or goes.
Address = $BE60
;; Where a sector comes from or goes.
SectorAddress = $BE62
;; The stack for the end of a disk operation.
Stack = $BE64
;; How often an operation is tried.
RetryCount = $BE66
;; The timer of the motor, a ticker block of the firmware.
MotorTicker = $BE67
;; The number of the sector to read or write.
SectorNumber = $BE74
;; The <DiskCommand> for it.
Command = $BE75
;; HL at the start of a disk operation.
CallHl = $BE76
;; 0 to show the messages of errors.
MessagesOff = $BE78

.endscope

;; What AMSDOS has at fixed addresses.
.scope Amsdos

;; The address of the <Area>.
AreaAddress = $BE7D
;; A RET. Every call of a file's routine passes here, so a program can put a jump.
Hook = $BE7F

.endscope

;; The jumps for programs under CP/M, and for the BIOS to the serial interface. <Bios::StartCpm> copies them from
;; <Header::ExtendedJumps>.
.scope Extended

;; Switches the messages of disk errors on or off.
;; Also: SET_MESSAGE (SOFT158A)
SetMessages = $BE80
;; Sets the drives' times.
;; Also: SETUP_DISC (SOFT158A)
SetupDisk = $BE83
;; Sets a drive's parameters for a format.
;; Also: SELECT_FORMAT (SOFT158A)
SelectFormat = $BE86
;; Reads a sector.
;; Also: READ_SECTOR (SOFT158A)
ReadSector = $BE89
;; Writes a sector.
;; Also: WRITE_SECTOR (SOFT158A)
WriteSector = $BE8C
;; Formats a track.
;; Also: FORMAT_TRACK (SOFT158A)
FormatTrack = $BE8F
;; Moves the head to a track.
;; Also: MOVE_TRACK (SOFT158A)
MoveTrack = $BE92
;; Gets a drive's state.
;; Also: GET_DR_STATUS (SOFT158A)
GetDriveState = $BE95
;; Sets how often a disk operation is tried.
;; Also: SET_RETRY_COUNT (SOFT158A)
SetRetryCount = $BE98
;; Calls a routine of the firmware, whose address follows the CALL.
;; Also: ENTER_FIRMWARE (SOFT158A)
CallFirmware = $BE9B
;; Sets if the program's second registers are kept.
;; Also: SET_REG_SAVE (SOFT158A)
SetRegisterSave = $BE9E
;; Sets the serial interface up.
;; Also: SET_SIO (SOFT158A)
SetupSerial = $BEA1
;; Gives characters that are read as if they were typed.
;; Also: SET_CMND_BUFFER (SOFT158A)
SetCommand = $BEA4
;; Tells if serial channel A has a character.
;; Also: D0_IN_STATUS (SOFT158A)
Input0Ready = $BEA7
;; Reads a character from serial channel A.
;; Also: D0_IN (SOFT158A)
ReadInput0 = $BEAA
;; Tells if serial channel A can take a character.
;; Also: D0_OUT_STATUS (SOFT158A)
Output0Ready = $BEAD
;; Sends a character to serial channel A.
;; Also: D0_OUT (SOFT158A)
WriteOutput0 = $BEB0
;; Tells if serial channel B has a character.
;; Also: D1_IN_STATUS (SOFT158A)
Input1Ready = $BEB3
;; Reads a character from serial channel B.
;; Also: D1_IN (SOFT158A)
ReadInput1 = $BEB6
;; Tells if serial channel B can take a character.
;; Also: D1_OUT_STATUS (SOFT158A)
Output1Ready = $BEB9
;; Sends a character to serial channel B.
;; Also: D1_OUT (SOFT158A)
WriteOutput1 = $BEBC

.endscope

;; The turtle's variables. They, and those of the scopes after this from $0100 on, are in LOGO.COM, which sets those
;; with a value at the start.
.scope Turtle

;; The byte before the turtle's corners for 16 headings: three points of x and y, a signed byte each, from the
;; turtle's place.
Shapes = $0128
;; The lines of the screen for text: 25.
TextLines = $018D
;; The width of the graphics: 640.
Width = $0197
;; The height of the whole screen for graphics: 400.
Height = $0199
;; 1.0.
One = $01BF
;; 360.0.
FullCircle = $01C7
;; 0.0.
Zero = $01CF
;; 57.29578.
DegreesPerRadian = $01D7
;; The turtle's place as a double: x, from the center to the right.
PositionX = $01DF
;; The turtle's place as a double: y, from the center up.
PositionY = $01E7
;; The turtle's place in points: x from the left side.
PointX = $01EF
;; The turtle's place in points: y from the top.
PointY = $01F1
;; The turtle's heading as a double, in degrees from 0 up to 360, clockwise from the top.
Heading = $01F3
;; The heading in whole degrees.
HeadingDegrees = $01FB
;; 1 while the turtle is shown, or 0.
IsShown = $01FD
;; What happens at the edge: one of <Edges>.
EdgeKind = $01FF
;; How the turtle is drawn: the pen, and <Pens::REVERSE>, so that the second drawing takes it away.
TurtlePen = $0201
;; LOGO's jump to its error `Turtle out of bounds`.
OutOfBounds = $0451
;; The pen that lines are drawn with: the turtle's, or the background's for erasing. With `PenState` it is one word.
PenInUse = $0454
;; What the pen does: one of <Pens>.
PenState = $0455
;; The turtle's pen.
PenColor = $0456
;; The background's pen.
Background = $0458
;; The first line of the text on a split screen, counted from 1.
SplitLine = $045A
;; What the screen shows: one of <Screens>.
ScreenKind = $045C
;; What the screen showed before.
KindBefore = $045E
;; The lowest and the highest x of a point, and the lowest and the highest y.
Limits = $0460
;; What moves a point to the other side: from the left side, the right one, the top and the bottom. The edges of a line
;; have these numbers, from 0 to 3.
Wraps = $0468
;; The center's x.
CenterX = $0470
;; The center's y.
CenterY = $0472
;; Where the turtle goes, in points: x.
TargetX = $0474
;; Where the turtle goes, in points: y.
TargetY = $0476
;; The height of the graphics on the screen as it is.
GraphicsHeight = $0478
;; A line: x and y of its start, and of its end.
Line = $047A
;; 1 if no part of the line is inside.
IsLineOutside = $0482
;; The edge where the line was cut last, or -1.
LastEdge = $0484
;; The edge where it was cut before that, or -1.
EdgeBefore = $0486
;; The points of the turtle's picture: its place, and the three corners.
Corners = $0488
;; The address of the last byte that was read of the turtle's corners, or of the byte before them.
NextOffset = $0498
;; The quarter circles of the heading, rounded: from 0 to 4, where 4 is the same as 0.
Quadrant = $049A
;; The number of the turtle's corners in <Shapes>.
Shape = $049C
;; The edge where the line left the screen.
CutEdge = $049E
;; The end of the line that is looked at: 0 or 1.
LineEnd = $04A0
;; The last edge where the line was cut, or -1.
ResultEdge = $04A2
;; The coordinate that is looked at.
Coordinate = $04A4
;; The number of the edge.
Edge = $04A6
;; The end of the line that is cut.
EndToCut = $04A8
;; The difference of the line's ends in the coordinate that is cut.
Extent = $04AA
;; The coordinate of the edge.
Limit = $04AC
;; Where <DrawDot> returns to.
DotReturn = $04AE

.endscope

;; What the routines for Dr. LOGO's screen note.
.scope LogoDevices

;; The first line of the text's window, counted from 1, or 0 if there is no text. Bit 7 is set while the screen has text
;; only, and at the start.
TextStart = $0040
;; The result of <GetPalette>: red, green and blue, from 0 to 2, a word each.
InkLevels = $0041
;; The last column of the text.
RightColumn = $0047
;; $FF while the cursor is off, or 0.
IsCursorOff = $0048
;; The screen mode when LOGO started.
ModeBefore = $0049
;; The value of <Extended::SetRegisterSave> when LOGO started.
SaveBefore = $004A
;; Half of the height, less 1, of the graphics and the first line of the text.
HalfHeight = $004B
;; The lowest y of the graphics' window, counted from the screen's bottom. The text's first line is in it.
BottomY = $004D
;; The screen mode for graphics: 1.
GraphicsMode = $01B7
;; The screen mode for text: 1.
TextMode = $01B8

.endscope

;; The numbers of the C library. An accumulator has 18 bytes: the sign in bit 7; the exponent, a signed byte, of 256; a
;; byte for a carry; 7 bytes of the number from the highest on; a byte for rounding; and space for more.
.scope Doubles

;; The address of a long number of 4 bytes, the lowest first.
LongPointer = $0103
;; The address of the first accumulator, with the first operand and the result.
First = $0107
;; The address of the second accumulator.
Second = $0109
;; Where <Push> and <Pop> return to.
StackReturn = $04B0
;; The address in the larger number's accumulator where the smaller one's last byte belongs in an addition.
AlignedEnd = $04B2
;; The address of the last byte of the smaller number in an addition.
SmallerEnd = $04B4
;; The bits that are left in a multiplication or division.
BitCount = $04DB
;; The product or the quotient, the lowest byte first. The bits that leave it go into `Rest`.
Product = $04DC
;; The first accumulator's factor and then the product's high half, or the dividend and then the remainder.
Rest = $04E4
;; The second accumulator's factor or divisor, the lowest byte first.
Factor = $04EC
;; Where the next character goes.
TextNext = $04F4
;; The digits that are wanted.
DigitCount = $04F6
;; The exponent of 10.
TenExponent = $04F8
;; $FF for a number without an exponent, or 0.
IsPlain = $04FA
;; Not 0 after a minus sign.
IsNegative = $0503
;; Not 0 after a minus sign in the exponent.
IsExponentNegative = $0504
;; 1 after the decimal point.
HasPoint = $0505
;; The exponent of 10 for the digits as they were read.
TextExponent = $0506

.endscope

;; What other routines of the C library need.
.scope CLibrary

;; Bit 7 is the sign of a quotient or remainder.
ResultSign = $04FC
;; Three words for a call of CP/M.
Arguments = $04FD

.endscope
