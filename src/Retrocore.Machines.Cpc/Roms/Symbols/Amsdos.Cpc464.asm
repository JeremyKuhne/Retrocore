; rom: $C000-$FFFF sha256=ea65e0fb44ee93ede4b6c507509b7e5ddf497fb7155023bea91ef229469fa04d
; data: $C000-$C005
; data: $C072-$C0BF
; data: $C166-$C167
; data: $C2C1-$C2C2
; data: $C2E7-$C2E8
; data: $C2EC-$C2ED
; data: $C2F5-$C2F6
; data: $C2FA-$C2FB
; data: $C2FF-$C300
; data: $C47D-$C4C4
; data: $C4EF-$C4EF
; data: $C5C0-$C5DC
; data: $CA43-$CA5B
; data: $CA89-$CA8F
; data: $CB86-$CC9F
; data: $D281-$D2A7
; data: $DBB2-$DBC3
; data: $DC00-$DFFF
; data: $E4DC-$E4DD
; data: $E6E0-$E6E7
; data: $E6ED-$E6F4
; data: $E70F-$E716
; data: $E726-$E72D
; data: $EC80-$EC87
; data: $ECF0-$ECF1
; data: $ECF8-$ECF9
; data: $ED06-$ED07
; data: $ED0F-$ED10
; data: $ED42-$ED43
; data: $ED64-$ED65
; data: $ED92-$ED93
; data: $EDA5-$EDA6
; data: $EDC3-$EDC4
; data: $EDCC-$EDCD
; data: $EDEE-$EDEF
; data: $EDF6-$EDF7
; data: $EE00-$EE01
; data: $EE05-$EE06
; data: $EE31-$EE32
; data: $EE37-$EE38
; data: $EE3C-$EE3D
; data: $EE4D-$EE4E
; data: $EE5A-$EE5B
; data: $EE79-$EE7A
; data: $EE90-$EE91
; data: $EE9E-$EE9F
; data: $EEC4-$EEC5
; data: $EEC9-$EECA
; data: $EED2-$EED3
; data: $EEE5-$EEE6
; data: $EEEC-$EEED
; data: $EF2A-$EF2B
; data: $EF31-$EF32
; data: $EF41-$EF42
; data: $EF68-$EF69
; data: $EF81-$EF82
; data: $F006-$F015
; data: $F029-$F02A
; data: $F04F-$F050
; data: $F07B-$F07C
; data: $F0A4-$F0A5
; data: $F7DE-$F865
; data: $F89F-$F8A6
; data: $F8C7-$F8CE
; data: $F92D-$F934
; data: $FD6C-$FD73
; data: $FDC2-$FDC9
; data: $FDE5-$FDE6
; data: $FE01-$FE08
; data: $FE21-$FE28
; data: $FE31-$FE38
; data: $FE5D-$FE64
; data: $FE72-$FE79
; data: $FE92-$FE99
; data: $FEA7-$FEAE
; data: $FEFB-$FF02
; data: $FF09-$FF10
; data: $FF21-$FF28
; data: $FF39-$FF40
; data: $FFEE-$FFEF
;; The names of the CPC 464's, 664's and 6128's disk interface's ROM, $C000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; The bytes of a name in the catalog's table: $FF, the name with the type, and the size.
CATALOG_ENTRY_SIZE = 14

;; The error of a file that isn't open or is open already, or is used in two ways.
WRONG_STATE = 14

;; The error at the end of a file.
END_OF_FILE = 15

;; The bits of a file's type that give the kind and the protection.
TYPE_MASK = 15

;; The bit of an error's number that says that the user has seen a message.
ERROR_SHOWN = 128

;; Marks a message's number in a message.
INSERT = 128

;; The bytes of a record, CP/M's unit.
RECORD_SIZE = 128

;; In a message: DE as a decimal number of three digits.
INSERT_NUMBER = 252

;; In a message: the file name in the directory entry at DE.
INSERT_NAME = 253

;; In a message: the letter of the drive whose number is in C.
INSERT_DRIVE = 254

;; The end of a message.
END_OF_MESSAGE = 255

.scope Area

;; Its `DriveHeader`.
HEADER = 3

;; Not 0 if its bits of the blocks and `ENTRY_COUNT` are right for the disk in it.
IS_KNOWN = 5

;; The stack at the start of the command, for errors.
STACK = 6

;; A record of a file, or names from a command.
RECORD = 228

;; Drive A's parameters.
PARAMETERS_A = 400

;; A sector.
SECTOR = 688

.endscope

.scope DirectoryEntry

;; The bits from 5 on of the number.
EXTENT_HIGH = 14

.endscope

;; The commands of the disk controller, a uPD765, with the bits for double density and, for reading, for skipping
;; deleted sectors.
.scope DiskCommand

;; Tells how a movement of the head ended.
SENSE_INTERRUPT = 8

.endscope

;; The bits of the disk controller's status registers.
.scope DiskStatus

;; Always set in the error that the disk routines give.
ERROR = 64

;; Result 0: 0 if the command ended well.
FAILED = 192

.endscope

.scope FileHeader

;; The bytes in the buffer: to read, or written since it was empty.
LEFT = 19

;; Where the program starts.
ENTRY = 26

;; The sum of the bytes before it.
CHECKSUM = 67

.endscope

;; The numbers of the messages in <Messages::Texts>.
.scope Message

;; The disk was changed while a file was open.
DISK_CHANGED = 9

;; The file is read only.
READ_ONLY = 10

.endscope

.scope Parameters

;; The checksums of the directory's records.
CHECKSUMS = 25

.endscope

;; What the turtle's pen does.
.scope Pens

;; It turns the points around.
REVERSE = 2

.endscope

;; The ports of the disk interface, and of a serial interface that Amstrad planned and the CP/M BIOS has code for.
.scope Port

;; The gate array, with the ROMs and the mode.
GATE_ARRAY = 32512

.endscope


;; Where CP/M has a jump to the warm start.
WARM_START_JUMP = $00

;; Where CP/M has the devices of its four logical ones, with 2 bits for each.
IO_BYTE = $03

;; Where CP/M has the current drive in bits 0 to 3, and the user.
CURRENT_DRIVE = $04

;; The entry of CP/M for programs.
BDOS = $05

;; Where CP/M has the jump to the <BDOS>.
BDOS_JUMP = $05

;; The firmware's entry among the restarts that goes to the address in HL.
JUMP_TO_HL = $1E

;; The address in the restart for interrupts, $38, where the CPU goes at each interrupt.
INTERRUPT_JUMP = $39

;; What the routines for Dr. LOGO's screen note.
.scope LogoDevices

;; The first line of the text's window, counted from 1, or 0 if there is no text. Bit 7 is set while the screen has text
;; only, and at the start.
TextStart = $40

;; The result of <GetPalette>: red, green and blue, from 0 to 2, a word each.
InkLevels = $41

;; The last column of the text.
RightColumn = $47

;; $FF while the cursor is off, or 0.
IsCursorOff = $48

;; The screen mode when LOGO started.
ModeBefore = $49

;; The value of <Extended::SetRegisterSave> when LOGO started.
SaveBefore = $4A

;; Half of the height, less 1, of the graphics and the first line of the text.
HalfHeight = $4B

;; The lowest y of the graphics' window, counted from the screen's bottom. The text's first line is in it.
BottomY = $4D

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

.endscope

.scope LogoDevices continued

;; The screen mode for graphics: 1.
GraphicsMode = $01B7

;; The screen mode for text: 1.
TextMode = $01B8

.endscope

.scope Turtle continued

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

;; What happens at the edge: one of `Edges`.
EdgeKind = $01FF

;; How the turtle is drawn: the pen, and <Pens::REVERSE>, so that the second drawing takes it away.
TurtlePen = $0201

.endscope


;; Where Dr. LOGO has its main program.
LOGO_MAIN = $044E

.scope Turtle continued

;; LOGO's jump to its error `Turtle out of bounds`.
OutOfBounds = $0451

;; The pen that lines are drawn with: the turtle's, or the background's for erasing. With `PenState` it is one word.
PenInUse = $0454

;; What the pen does: one of `Pens`.
PenState = $0455

;; The turtle's pen.
PenColor = $0456

;; The background's pen.
Background = $0458

;; The first line of the text on a split screen, counted from 1.
SplitLine = $045A

;; What the screen shows: one of `Screens`.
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

.scope Doubles continued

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

.endscope

;; What other routines of the C library need.
.scope CLibrary

;; Bit 7 is the sign of a quotient or remainder.
ResultSign = $04FC

;; Three words for a call of CP/M.
Arguments = $04FD

.endscope

.scope Doubles continued

;; Not 0 after a minus sign.
IsNegative = $0503

;; Not 0 after a minus sign in the exponent.
IsExponentNegative = $0504

;; 1 after the decimal point.
HasPoint = $0505

;; The exponent of 10 for the digits as they were read.
TextExponent = $0506

.endscope


;; The value of IY under CP/M: its <Area::PARAMETERS_A> follows the BIOS's own variables.
CPM_AREA = $AC48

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

;; Events, timers and ROMs.
.scope Kernel

;; Gets the number of the upper ROM in use.
;; Also: KL_CURR_SELECTION (SOFT968)
GetCurrentRom = $B912

;; Copies bytes from the RAM as LDIR does, also from under the ROMs.
;; Also: KL_LDIR (SOFT968)
CopyUp = $B91B

;; Copies bytes from the RAM as LDDR does, also from under the ROMs.
;; Also: KL_LDDR (SOFT968)
CopyDown = $B91E

.endscope

;; The keyboard and the joysticks.
.scope Keyboard

;; Waits for the next character from the keyboard, or from the string of a key that was pressed.
;; Also: KM_WAIT_CHAR (SOFT968)
WaitCharacter = $BB06

;; Gets the next character from the keyboard, or from the string of a key that was pressed, if there is one.
;; Also: KM_READ_CHAR (SOFT968)
ReadCharacter = $BB09

;; Puts a character back, for <ReadCharacter> to give it again.
;; Also: KM_CHAR_RETURN (SOFT968)
ReturnCharacter = $BB0C

;; Gets the state of the joysticks.
;; Also: KM_GET_JOYSTICK (SOFT968)
GetJoysticks = $BB24

.endscope

;; The text pack: characters in windows.
.scope Text

;; Prints a character or obeys a control code, by `OutputJump`.
;; Also: TXT_OUTPUT (SOFT968)
Output = $BB5A

;; Sets if characters go to the graphics cursor.
;; Also: TXT_SET_GRAPHIC (SOFT968)
SetGraphicCharacters = $BB63

;; Sets the window, and moves the cursor to its top left corner.
;; Also: TXT_WIN_ENABLE (SOFT968)
SetWindow = $BB66

;; Gets the window.
;; Also: TXT_GET_WINDOW (SOFT968)
GetWindow = $BB69

;; Fills the window with the paper, and moves the cursor to its top left corner.
;; Also: TXT_CLEAR_WINDOW (SOFT968)
ClearWindow = $BB6C

;; Moves the cursor.
;; Also: TXT_SET_CURSOR (SOFT968)
SetCursor = $BB75

;; Gets the cursor's place.
;; Also: TXT_GET_CURSOR (SOFT968)
GetCursor = $BB78

;; Enables the cursor, for the program.
;; Also: TXT_CUR_ENABLE (SOFT968)
EnableCursor = $BB7B

;; Disables the cursor, for the program.
;; Also: TXT_CUR_DISABLE (SOFT968)
DisableCursor = $BB7E

;; Turns the cursor on, for the system.
;; Also: TXT_CUR_ON (SOFT968)
TurnCursorOn = $BB81

;; Turns the cursor off, for the system.
;; Also: TXT_CUR_OFF (SOFT968)
TurnCursorOff = $BB84

;; Tells where a character would go with the cursor at some place.
;; Also: TXT_VALIDATE (SOFT968)
ValidateCursor = $BB87

;; Draws the cursor, after moving it into the window.
;; Also: TXT_PLACE_CURSOR (SOFT968)
PlaceCursor = $BB8A

;; Draws the cursor again, which removes it.
;; Also: TXT_REMOVE_CURSOR (SOFT968)
RemoveCursor = $BB8D

;; Gets the ink that is behind the characters.
;; Also: TXT_GET_PAPER (SOFT968)
GetPaper = $BB99

.endscope

;; The graphics pack: points and lines.
.scope Graphics

;; Moves the graphics position.
;; Also: GRA_MOVE_ABSOLUTE (SOFT968)
MoveAbsolute = $BBC0

;; Sets the origin, and moves the position there.
;; Also: GRA_SET_ORIGIN (SOFT968)
SetOrigin = $BBC9

;; Sets the top and bottom of the window.
;; Also: GRA_WIN_HEIGHT (SOFT968)
SetWindowHeight = $BBD2

;; Fills the window with the paper, and moves the graphics position to the origin.
;; Also: GRA_CLEAR_WINDOW (SOFT968)
ClearWindow = $BBDB

;; Sets the ink to draw with.
;; Also: GRA_SET_PEN (SOFT968)
SetPen = $BBDE

;; Draws a point, and moves the graphics position there.
;; Also: GRA_PLOT_ABSOLUTE (SOFT968)
PlotAbsolute = $BBEA

;; Draws a line from the graphics position to a point, and moves the position there.
;; Also: GRA_LINE_ABSOLUTE (SOFT968)
LineAbsolute = $BBF6

.endscope

;; The screen pack: modes and inks.
.scope Screen

;; Sets the mode, and clears the screen.
;; Also: SCR_SET_MODE (SOFT968)
SetMode = $BC0E

;; Gets the mode.
;; Also: SCR_GET_MODE (SOFT968)
GetMode = $BC11

;; Makes a screen byte whose pixels all have an ink.
;; Also: SCR_INK_ENCODE (SOFT968)
EncodeInk = $BC2C

;; Sets an ink's colors.
;; Also: SCR_SET_INK (SOFT968)
SetInk = $BC32

;; Gets an ink's two colors.
;; Also: SCR_GET_INK (SOFT968)
GetInk = $BC35

;; Fills a box of characters with a screen byte.
;; Also: SCR_FILL_BOX (SOFT968)
FillBox = $BC44

;; Moves the whole screen by a line of characters.
;; Also: SCR_HW_ROLL (SOFT968)
HardwareRoll = $BC4D

;; Moves a part of the screen by a line of characters.
;; Also: SCR_SW_ROLL (SOFT968)
SoftwareRoll = $BC50

;; Sets how pixels are combined with the screen.
;; Also: SCR_ACCESS (SOFT968)
SetAccess = $BC59

.endscope

;; The entries for files, which AMSDOS changes.
.scope Cassette

;; Opens a file for reading, and reads its first block.
;; Also: CAS_IN_OPEN (SOFT968)
OpenInput = $BC77

;; Opens a file for writing.
;; Also: CAS_OUT_OPEN (SOFT968)
OpenOutput = $BC8C

;; Shows the names of all files on the tape, until the escape key is pressed.
;; Also: CAS_CATALOG (SOFT968)
ShowCatalog = $BC9B

.endscope

;; The sound queues.
.scope Sound

;; Puts a sound into the queues of its channels, if all of them have space, and starts it in the channels that do
;; nothing.
;; Also: SOUND_QUEUE (SOFT968)
QueueSound = $BCAA

;; Lets the sounds that wait with the hold bit go on.
;; Also: SOUND_RELEASE (SOFT968)
ReleaseChannels = $BCB3

;; Sets a volume envelope.
;; Also: SOUND_AMPL_ENVELOPE (SOFT968)
SetVolumeEnvelope = $BCBC

;; Sets a tone envelope.
;; Also: SOUND_TONE_ENVELOPE (SOFT968)
SetToneEnvelope = $BCBF

.endscope

.scope Kernel continued

;; Sets a ticker's counts and puts it in the chain, unless it is there.
;; Also: KL_ADD_TICKER (SOFT968)
AddTicker = $BCE9

;; Takes a ticker out of the chain.
;; Also: KL_DEL_TICKER (SOFT968)
DeleteTicker = $BCEC

;; Sets up an `Event` block, with a count of 0.
;; Also: KL_INIT_EVENT (SOFT968)
InitializeEvent = $BCEF

.endscope

;; Machine pack: programs and the printer.
.scope Machine

;; Starts a program, with the firmware set up afresh.
;; Also: MC_START_PROGRAM (SOFT968)
StartProgram = $BD16

;; Sends a character to the printer, unless it is busy for too long.
;; Also: MC_PRINT_CHAR (SOFT968)
PrintCharacter = $BD2B

;; Tells if the printer is busy.
;; Also: MC_BUSY_PRINTER (SOFT968)
TestPrinterBusy = $BD2E

.endscope

;; The drives and the disk controller, for AMSDOS and the BIOS.
.scope Disk

;; The address of drive A's `DriveHeader`. Drive B's follows it.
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

;; The `DiskCommand` for it.
Command = $BE75

;; HL at the start of a disk operation.
CallHl = $BE76

;; 0 to show the messages of errors.
MessagesOff = $BE78

.endscope

;; What AMSDOS has at fixed addresses.
.scope Amsdos

;; The address of the `Area`.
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

.scope Header

;; The kind of the ROM: a background ROM, which the firmware lets set itself up at the start.
Kind = $C000

;; The routines of the external commands, in the order of <CommandNames>. The first one is what the firmware calls to
;; set the ROM up.
Commands = $C006

;; The jumps that <Bios::StartCpm> copies to <Extended::SetMessages> and the addresses after it.
ExtendedJumps = $C033

;; The names of <Commands>, with bit 7 set in the last character of each. The last nine are control codes, so that only
;; programs use them: they do what the first nine of <ExtendedJumps> do.
CommandNames = $C072

.endscope

.scope Bios continued

;; Makes <FirmwareJump>, and notes the firmware's interrupt routine.
;; Changes: A, F, HL
PrepareCalls = $C0C0

;; Makes <FirmwareJump> go to <RunFirmware>, and notes the firmware's BC'.
;; Changes: HL
KeepRegisters = $C0CF

;; Sets if the second registers and IY are kept for the program when it calls the BIOS or the firmware.
;; In: A = 0 to keep them; $FF not to, which is a little faster
;; Out: A = the value before
;; Changes: F, HL
;; Keeps: BC, DE
SetRegisterSave = $C0DB

;; Sets the address of <FirmwareJump>, and lets interrupts in again.
;; In: HL = the address
;; Keeps: A, F, BC, DE, HL
SetJump = $C0F5

;; Runs a routine whose address follows the CALL of <FirmwareJump>, with the firmware's second registers, interrupts and
;; a stack of its own, and keeps the program's. It returns to the caller of the code with that CALL.
;; In: A, F, BC, DE, HL = for the routine
;; Out: A, F, BC, DE, HL = the routine's
RunFirmware = $C0FA

;; Does the same as <RunFirmware>, but for a program that leaves the second registers to the firmware.
;; In: A, F, BC, DE, HL = for the routine
;; Out: A, F, BC, DE, HL = the routine's
RunFirmwareFast = $C132

;; Goes to a routine for <RunFirmware>, with the firmware's interrupts.
;; In: HL = the address of the routine's address; interrupts off; the second registers are the ones in use
;; Out: IY = <CPM_AREA>; the first registers in use; interrupts on
GoToRoutine = $C14F

;; The interrupt routine while a program runs: runs the firmware's, which returns to the program.
HandleInterrupt = $C163

;; Calls a routine of the firmware or of this ROM, whose address follows the CALL of this routine.
;; In: A, F, BC, DE, HL = for the routine
;; Out: A, F, BC, DE, HL = the routine's
CallFirmware = $C168

;; Sets the interrupts for programs, and starts one.
;; In: DE = where to go
;; Out: HL = where it goes; DE = <HandleInterrupt>
StartProgram = $C177

;; The BIOS's jump table, which <LoadCpm> copies behind the <BDOS>. <StartCpm> gives its address here in the ROM to the
;; program in the boot sector, for the warm start. Most of the routines need <FirmwareJump>.
JumpTable = $C17F

;; |CPM: starts CP/M. The firmware is set up afresh for it.
Boot = $C1B2

;; Sets AMSDOS up, when the firmware asks this background ROM to. On a 464 it starts CP/M instead if the
;; ROM has number 0, which the computer starts with.
;; In: DE = the first byte of free memory; HL = the last byte; on the 664 and 6128: carry set
;; Out: HL = the last byte that is left; carry = set
;; Keeps: DE, IY
Initialize = $C1BC

;; Starts CP/M: sets the BIOS up, and starts the program in the boot sector of the disk in drive A.
StartCpm = $C1DC

;; Loads the command processor and the <BDOS> from the disk in drive A, and starts the command processor: the warm
;; start.
LoadCpm = $C22B

;; Reads sectors of a system disk one after the other.
;; In: HL = where they go; B = how many; C = the first one; D = its track; E = the drive
;; Out: carry = set if they were read; HL = the byte after them, if they were read
ReadSectors = $C299

;; Tests if all bytes of a sector are the same, as on a disk that was only formatted.
;; In: HL = the sector
;; Out: carry = clear if they are the same
;; Changes: A, F, BC
;; Keeps: HL
TestSector = $C2AC

.endscope

.scope Console continued

;; Starts CP/M again: loads the command processor and the <BDOS>. It doesn't return.
WarmStart = $C2BE

;; Reads a character from the console.
;; Out: A = the character
ReadConsole = $C2C3

;; Writes a character to the console.
;; In: C = the character
WriteConsole = $C2C8

;; Tells if the printer can take a character.
;; Out: A = $FF if it can, or 0
PrinterReady = $C2CD

;; Writes a character to the printer.
;; In: C = the character
WritePrinter = $C2D2

;; Writes a character to the punch.
;; In: C = the character
WritePunch = $C2D7

;; Reads a character from the reader.
;; Out: A = the character
ReadReader = $C2DC

;; Tells if the console has a character.
;; Out: A = $FF if it has, or 0
ConsoleReady = $C2E1

;; Runs a device's routine with the firmware's registers, and returns to the caller.
;; In: HL = the table for <GoToDevice>; C = the character to write
;; Out: A = what the device gives
UseDevice = $C2E4

;; Moves to track 0, and writes a changed sector.
;; Out: HL = <Extended::ReadSector>, so a program can find the extended jumps
GoHome = $C2E9

;; Selects a drive.
;; In: C = the drive, 0 or 1; E = bit 0 is set if it was selected before
;; Out: HL = its `DriveHeader`, or 0 if there is no such drive or its disk can't be read
SelectDrive = $C2F2

;; Reads the record that was chosen.
;; Out: A = 0 if it was read
ReadRecord = $C2F7

;; Writes the record that was chosen.
;; In: C = the `RecordKind`, or 0
;; Out: A = 0 if it was written
WriteRecord = $C2FC

;; Gives characters that are read as if they were typed.
;; In: HL = the address of their count, up to 128, with the characters after it; A = 0 to forget them when a key is
;;   pressed, or $FF to keep them
SetCommand = $C301

;; Tells if a key was pressed. When it has been asked often without printing anything, the cursor is switched on.
;; Out: A = $FF for a key, or 0; carry = set for a key
KeyReady = $C313

;; Reads a character from the keyboard, or from <Command>.
;; Out: A = the character
ReadKey = $C326

.endscope

.scope Console continued
.scope ReadKey

Command = $C33E

.endscope
.endscope

.scope Console continued

;; A device that has only the end of a file.
;; Out: A = CTRL-Z
ReadEndOfFile = $C355

;; Tells that a device is ready, for those that always are.
;; Out: A = $FF
;; Changes: nothing else
IsAlwaysReady = $C358

;; Writes to a device that does nothing.
Ignore = $C35A

;; Writes a character to the screen, or obeys a control code.
;; In: C = the character
WriteScreen = $C35B

;; Tells if the printer port's printer can take a character.
;; Out: A = $FF if it can, or 0
CentronicsReady = $C379

;; Sends a character to the printer at the printer port, and waits until it takes it.
;; In: C = the character
WriteCentronics = $C37F

;; Sets up the two channels of the serial interface and its timers.
;; In: HL = the bytes for the chip's registers 4, 5 and 3 of channel A, the same for channel B, and the three timers'
;;   counts, 2 bytes each: channel A's for sending and for receiving, and channel B's
SetupSerial = $C389

;; Sets a timer of the serial interface.
;; In: HL = the address of the count; A = the timer's control word; E = the low byte of its port
;; Out: HL = the byte after the count
;; Changes: A, F, BC, HL
SetTimer = $C3AE

;; Sets up a channel of the serial chip.
;; In: HL = the bytes for registers 4, 5 and 3; BC = the control register; DE = where register 5 is noted
;; Out: HL = the byte after them
;; Changes: A, F, HL
SetChannel = $C3BD

;; Tells if serial channel A has a character. If it has none, the other side may send for a moment.
;; Out: A = $FF for a character, or 0
Input0Ready = $C3DB

;; Does the same as <Input0Ready> for channel B.
;; Out: A = $FF for a character, or 0
Input1Ready = $C3E3

;; Reads a character from serial channel A. CTRL-C on the keyboard ends the wait and starts CP/M again.
;; Out: A = the character, or CTRL-Z if this was typed on the keyboard while it waited
ReadInput0 = $C3F7

;; Does the same as <ReadInput0> for channel B.
;; Out: A = the character, or CTRL-Z
ReadInput1 = $C3FF

;; Tells the other side not to send, with the line DTR.
;; In: BC = the channel's control register; HL = where its register 5 is noted
;; Changes: E
;; Keeps: A, F, HL
SetNotReady = $C420

;; Tells the other side to send, with the line DTR.
;; In: BC = the channel's control register; HL = where its register 5 is noted
;; Changes: E
;; Keeps: A, F, HL
SetReady = $C424

;; Tells if serial channel A can take a character.
;; Out: A = $FF if it can, or 0
Output0Ready = $C435

;; Tells if serial channel B can take a character.
;; Out: A = $FF if it can, or 0
Output1Ready = $C43A

;; Tells if a serial channel can take a character.
;; In: BC = its control register
;; Out: A = $FF if it can, or 0; carry = set if it can
ChannelReady = $C43D

;; Sends a character to serial channel A. CTRL-C on the keyboard ends the wait and starts CP/M again.
;; In: C = the character
WriteOutput0 = $C445

;; Does the same as <WriteOutput0> for channel B.
;; In: C = the character
WriteOutput1 = $C44B

;; Tells if the reader has a character. The console asks this for BAT:.
;; Out: A = $FF if it has, or 0
ReaderReady = $C45D

;; Reads a character from the reader, for the console BAT:.
;; Out: A = the character
ReadReaderDevice = $C462

;; Writes a character to the printer, for the console BAT:.
;; In: C = the character
WritePrinterDevice = $C467

;; Goes to the routine of the device that the I/O byte gives a logical device.
;; In: HL = a table: how often the I/O byte is rotated to the left for the device's 2 bits, and four routines
;; Out: DE, HL = changed for the routine
GoToDevice = $C46A

;; The console's status, for <GoToDevice>: TTY:, CRT:, BAT: and UC1:.
ConsoleReadyDevices = $C47D

;; The console's input.
ConsoleInputDevices = $C486

;; The console's output.
ConsoleOutputDevices = $C48F

;; The printer's status: TTY:, CRT:, LPT: and UL1:.
PrinterReadyDevices = $C498

;; The printer's output.
PrinterDevices = $C4A1

;; The punch's output: TTY:, PTP:, UP1: and UP2:.
PunchDevices = $C4AA

;; The reader's status: TTY:, PTR:, UR1: and UR2:.
ReaderReadyDevices = $C4B3

;; The reader's input.
ReaderDevices = $C4BC

;; Looks for keys while a serial channel is waited for. CTRL-S waits for another key, and CTRL-C starts CP/M again.
;; Out: A = the character that was typed, or 0
;; Keeps: BC, HL
PollKeyboard = $C4C5

;; Reads a character if there is one. CTRL-C starts CP/M again.
;; Out: A = the character, or 0
;; Keeps: BC, DE, HL
PollBreak = $C4D3

.endscope

.scope Disk continued

;; Selects a drive. A drive that wasn't selected before gets the format of the disk in it.
;; In: C = the drive, 0 or 1; E = bit 0 is set if the drive was selected before
;; Out: HL = its `DriveHeader`, or 0 if there is no such drive or its disk can't be read
;; Keeps: B
SelectDrive = $C4F0

;; Sets where records come from or go.
;; In: BC = the address
;; Keeps: A, F, BC, DE, HL
SetAddress = $C51A

;; Moves to track 0, and writes the sector in the buffer if it was changed.
;; Out: C = 0
GoHome = $C51F

;; Sets the track.
;; In: C = the track
;; Out: A = the track
SetTrack = $C524

;; Sets the record.
;; In: C = its number in the track
;; Out: A = the number
SetRecord = $C529

;; Writes a record: puts it in the sector in the buffer, which goes to the disk later, or at once for the directory.
;; In: C = the `RecordKind`, or 0; <Drive>, <Track>, <Record> and <Address>
;; Out: A = 0 if it was written, or the error with <DiskStatus::ERROR>
WriteRecord = $C52E

;; Reads a record.
;; In: Drive, Track, Record, Address = what is read, and where it goes
;; Out: A = 0 if it was read, or the error with <DiskStatus::ERROR>
ReadRecord = $C54C

;; Gives the place of a record in its track. The places are the same as the numbers.
;; In: BC = the record
;; Out: HL = the record
TranslateRecord = $C55A

;; Reads the header of the next sector that passes the head, for <TryOften>.
;; In: E = the drive
;; Out: A, F = as <GetResults>
ReadId = $C55D

;; Gives a drive the format of the disk in it, by the number of any sector.
;; In: E = the drive
;; Out: carry = set if the disk could be read
DetectFormat = $C56C

;; Sets a drive's parameters for a format.
;; In: A = the number of a sector of the format; E = the drive
;; Out: carry = set
SelectFormat = $C581

;; What the format with sectors 1 to 8 has different from <SystemFormat>.
IbmFormat = $C5C0

;; What the format with sectors $C1 to $C9 has different from <SystemFormat>.
DataFormat = $C5CA

;; The drives' times at the start, for <SetupDisk>.
DefaultTimes = $C5D4

;; Sets up the drives' variables, the controller and the motor's timer.
;; In: IY = the `Area`, or <CPM_AREA>
Initialize = $C5DD

;; Sets how often an operation on the disk is tried before it fails.
;; In: A = the count
;; Out: A = the count before
;; Keeps: BC, DE, HL
SetRetryCount = $C603

;; Sets the drives' times, and gives the controller those that it needs.
;; In: HL = the times, as in <DefaultTimes>
;; Changes: A, F, BC, DE, HL
SetupDisk = $C60D

;; Gets a drive's state.
;; In: A = the drive
;; Out: carry = set and A = the controller's status register 3: bit 5 = ready, bit 4 = track 0. If bit 6,
;;   write protected, or bit 7, a fault, is set: carry = clear; HL = <ResultCount>; the register is in <Results>
;; Keeps: BC, DE
GetDriveState = $C630

;; Asks the controller for a drive's state, and leaves it in <Results>.
;; In: A = the drive
;; Out: A, F, HL = as <End>
SenseDrive = $C638

;; Writes a sector.
;; In: HL = the 512 bytes; C = the sector's number; D = the track; E = the drive
;; Out: A, F, HL = as <End>
WriteSector = $C64E

;; Formats a track.
;; In: HL = four bytes for each sector: its track, side, number and size; D = the track; E = the drive
;; Out: A, F, HL = as <End>
FormatTrack = $C652

;; Reads a sector.
;; In: HL = where its 512 bytes go; C = the sector's number; D = the track; E = the drive
;; Out: A, F, HL = as <End>
ReadSector = $C666

;; Reads or writes a sector, or formats a track, and tries again after errors.
;; In: A = the `DiskCommand`; HL = the data; C = the sector's number; D = the track; E = the drive; B = the `Message`
;;   for an error
;; Out: carry = set if it worked
Transfer = $C66D

;; Reads or writes a sector, or formats a track, once, for <TryOften>.
;; In: SectorNumber, Command, SectorAddress = the operation; D = the track; E = the drive
;; Out: A, F = as <GetResults>, but carry = clear and zero = set for an error that can go away
;; Changes: A, F, BC, HL
TryTransfer = $C67C

;; Gives the last byte of a command, and moves the data of a sector between the controller and memory. It
;; leaves interrupts off.
;; In: A = the byte; H = the command; SectorAddress = the data; BC = the controller's status register
;; Changes: A, F, HL
MoveData = $C6D1

;; Does an operation on a track until it works. After <RetryCount> times it asks what to do.
;; In: HL = the operation's routine, which gives carry = set if it worked, and zero = set if the try counts; D = the
;;   track;
;;   E = the drive; C = the `Message` for an error
;; Out: carry = set if it worked or the error is to be ignored
TryOften = $C6FF

;; Tries an operation up to four times, with movements of the head to the next tracks and back between them.
;; In: HL = the operation's routine; D = the track; E = the drive; B = the tries that are left
;; Out: carry = set if it worked; zero = set if no tries are left; B = the tries that are left
TryNear = $C72B

;; Moves the head to a track, and does an operation there. Errors that a message was shown for don't count.
;; In: HL = the operation's routine; D = the track; E = the drive; B = the tries that are left
;; Out: carry = set if it worked; zero = set if no tries are left; B = the tries that are left
Try = $C754

;; Moves the head to a track.
;; In: D = the track; E = the drive
;; Out: A, F, HL = as <End>
MoveTrack = $C763

;; Moves the head to a track, unless it is there.
;; In: D = the track; E = the drive
;; Out: carry = set. After too many errors it goes to <End> itself.
;; Keeps: BC, DE, HL
Seek = $C766

;; Waits until the head has moved.
;; In: A = the number of tracks; BC = the controller's status register
;; Out: A, F = as <GetResults>
;; Changes: A, F, and C after a message
WaitSeek = $C7C7

;; Waits.
;; In: A = the time in milliseconds
;; Out: A = 0
WaitMilliseconds = $C7E0

;; Notes that the records from the chosen one on are a new block, whose sectors needn't be read before a write.
;; In: Drive, Track, Record = the chosen record
;; Changes: A, F, BC, DE, HL
StartBlock = $C7EB

;; Tells if the chosen record is the next one of the new block. If it isn't, the new block has ended.
;; Out: carry = set if it is
;; Changes: A, F, B, DE, HL
IsInNewBlock = $C800

.endscope

.scope Disk continued
.scope IsInNewBlock

End = $C816

.endscope
.endscope

.scope Disk continued

;; Goes to the next record of the new block.
;; Changes: DE, HL
;; Keeps: A, F, BC
AdvanceNewBlock = $C81B

;; Gets the sector of the chosen record into the buffer.
;; In: carry = set if all of the sector will be written, so that it needn't be read
;; Out: carry = set if it is there; A = the error if it isn't
LoadSector = $C832

;; Tells if the sector of the chosen record is in the buffer.
;; Out: carry = set if it is
IsInBuffer = $C854

;; Writes the sector in the buffer if it was changed. The buffer is empty after it.
;; Out: A, F, HL = as <End>, or carry = set if there was nothing to write
WriteBuffer = $C86F

;; Notes that the buffer has the sector of the chosen record.
;; Changes: A, F, BC, DE, HL
SetBufferSector = $C880

;; Gives the sector that a record is in, counted from 0.
;; In: BC = the address before <Record>; E = the drive
;; Out: A = the sector; BC = the address of <Record>; HL = the byte after the one at the start
;; Changes: F, D
GetSector = $C892

;; Gives the place of the sector in the buffer, for <ReadSector> and <WriteSector>.
;; Out: C = the sector's number; D = the track; E = the drive; HL = the buffer
;; Changes: A, F
GetBufferSector = $C8A2

;; Gives the address of the sector's buffer.
;; Out: HL = <Area::SECTOR>
GetBuffer = $C8B0

;; Copies the chosen record from the program into the buffer.
;; Keeps: A, F, BC, DE, HL
PutRecord = $C8B6

;; Copies the chosen record from the buffer to the program.
;; Keeps: A, F, BC, DE, HL
GetRecord = $C8C7

;; Gives the places of the chosen record, for a copy.
;; Out: DE = the place in the buffer; HL = the program's; BC = <RECORD_SIZE>
GetRecordPlace = $C8D6

;; Gets the results of a command, and shows a message if the drive has no disk.
;; In: BC = the controller's status register; E = the drive
;; Out: carry = set if the command worked or the error is to be ignored; zero = clear, with no carry, if it has to be
;;   done
;;   again. If the user cancels it goes to <End>.
GetResults = $C8F9

;; Gets the results of reading or writing, and shows a message also if the disk is write protected.
;; In: BC = the controller's status register; E = the drive
;; Out: A, F = as <GetResults>, and zero = set for another error
GetTransferResults = $C907

;; Reads the results of a command.
;; In: BC = the controller's status register
;; Out: ResultCount, Results = what it gave; carry = set and zero = set if the command ended well; A = the bits of
;;   <DiskStatus::FAILED>
;; Keeps: BC, DE, HL
ReadResults = $C91C

;; Asks the controller about movements of the head until there is nothing to tell.
;; Changes: A, F
;; Keeps: BC, DE, HL
ClearInterrupts = $C947

;; Gives the controller one of a drive's parameters.
;; In: A = the place in <Parameters>; E = the drive; BC = the controller's status register
;; Out: A = the parameter
SendParameter = $C959

;; Gives the controller a byte of a command. If it wants to give results instead, nothing is written.
;; In: A = the byte; BC = its status register
;; Keeps: A, F, BC, DE, HL
SendByte = $C95C

;; Begins an operation: starts the motor and waits until it is fast enough. The rest of the caller runs after it, and
;; its RET goes to <End>.
;; In: A, F, BC, DE, HL = for the operation
;; Out: A, F, BC, DE, HL = for the operation
Start = $C976

;; Ends an operation: starts the timer that stops the motor, and gives its registers back to the caller of the
;; operation.
;; In: carry = set if it worked
;; Out: carry = set if it worked; then A = 0, and HL is as at the start. If not: carry = clear; zero = clear; A = the
;;   error: bits of
;;   the controller's status registers 0 and 1, and <DiskStatus::ERROR>; HL = <ResultCount>
;; Keeps: BC, DE
End = $C9AD

;; Starts the motor's timer.
;; In: DE = the time in fiftieths of a second
StartTimer = $C9CD

;; The routine of the motor's timer: the motor has come up to speed, or has run on long enough.
MotorEvent = $C9D6

;; Stops the motor's timer.
StopTimer = $C9DF

;; Stops the motor and its timer.
StopMotor = $C9E5

;; Turns the motor off.
;; Out: A = 0
;; Changes: BC
TurnMotorOff = $C9E8

;; Makes the headers of the two drives, and their parameters for a system disk.
MakeHeaders = $C9F4

;; Makes the header of a drive.
;; In: HL = its place in the `Area`; DE = the place of the drive's parameters
;; Out: Headers, Parameters = the addresses of both
MakeHeader = $CA03

;; The parameters of a disk with CP/M's system tracks, up to <Parameters::CHECKSUMS>.
SystemFormat = $CA43

;; Gets one of a drive's parameters.
;; In: A = its place in <Parameters>; E = the drive
;; Out: A = the byte
;; Keeps: BC, DE, HL
GetParameter = $CA5C

;; Gives the address of one of a drive's parameters.
;; In: A = its place in <Parameters>; E = the drive
;; Out: HL = the address
;; Keeps: BC, DE
GetParameterAddress = $CA63

;; Switches the messages of errors on or off. Without them no question is asked, and the error comes back to the caller.
;; In: A = 0 for on, $FF for off
;; Out: A = the value before
;; Keeps: BC, DE
SetMessages = $CA72

;; Shows a message about a drive and asks what to do, unless messages are off.
;; In: A = the `Message`; E = the drive
;; Out: zero = clear: do it again; zero and carry = set: go on; zero = set, carry = clear: give up
;; Changes: A, F, C
AskAboutError = $CA7A

.endscope

.scope Messages

;; Gives the address of a place in the `Area`.
;; In: BC = the place
;; Out: BC = the address
;; Changes: F
AddBcToArea = $CA90

;; Gives the address of a place in the `Area`.
;; In: DE = the place
;; Out: DE = the address
;; Changes: F
AddDeToArea = $CA98

;; Gives the address of a place in the `Area`.
;; In: HL = the place
;; Out: HL = the address
;; Changes: F
AddHlToArea = $CA9F

;; Makes a small letter a capital one.
;; In: A = the character
;; Out: A = the capital letter, or the character
;; Changes: F
ToUpperCase = $CAA6

;; Fills memory with zeros.
;; In: DE = the address; BC = the number of bytes
;; Out: DE = the byte after them; BC = 0; A = 0
;; Keeps: HL
Clear = $CAAF

;; Shows a message, and asks if the operation is to be retried, ignored or canceled.
;; In: A = the `Message`; C = the drive
;; Out: zero = clear, carry = clear: R; zero = set, carry = set: I; zero = set, carry = clear: C; A = 0
;; Keeps: BC, DE
AskRetry = $CAB8

;; Goes to the start of the next line.
;; Keeps: F, BC, HL
ShowNewLine = $CAE9

;; Shows a message.
;; In: A = the `Message`, bit 7 is ignored; C = the drive, DE = the number or the directory entry, if the message has
;;   them
;; Keeps: A, F, BC, HL
Show = $CAEB

;; Shows a character of a message, or what a code in it stands for.
;; In: A = the character or code; C = the drive; DE = the number or directory entry
;; Changes: A, F, BC, DE, HL
ShowPart = $CB13

;; Shows characters of a name.
;; In: DE = the byte before them; B = how many
;; Out: DE = the last one
;; Changes: A, F, B
ShowCharacters = $CB2F

;; Shows a number with three places, with blanks before it.
;; In: DE = the number, up to 999
ShowNumber = $CB39

;; Shows a digit.
;; In: HL = the number; BC = the digit's place, negative; D = blank before the first digit, or `0`
;; Out: HL = the rest; D = `0` after a digit that isn't 0
ShowDigit = $CB4D

;; Shows the letter of a drive.
;; In: C = the drive
ShowDrive = $CB61

;; Shows a character. A blank at the right side of the window becomes a new line.
;; In: A = the character
;; Keeps: DE, HL
ShowCharacter = $CB66

;; Shows a character or obeys a control code.
;; In: A = the character
;; Keeps: A, F, BC, DE, HL
OutputCharacter = $CB83

;; The messages, in the order of `Message`, each with <END_OF_MESSAGE>. A byte from <INSERT> on stands for the message
;; with this number or for <INSERT_NUMBER>, <INSERT_NAME> or <INSERT_DRIVE>.
Texts = $CB86

.endscope

.scope Tapes

;; Sets up AMSDOS's variables, and takes the firmware's entries for tapes.
;; In: IY = the `Area`
;; Out: carry = set
Initialize = $CCA0

;; |DISC: files are on disks from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
SelectDisc = $CCD1

;; |DISC.IN: files are read from disks from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
SelectDiscInput = $CCD5

;; |DISC.OUT: files are written to disks from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
SelectDiscOutput = $CCE4

;; Lets entries of the firmware's jump block go to <HandleCall>.
;; In: A = the number of parameters; HL = the first entry; B = how many
;; Out: carry = set; or carry = clear after a message about parameters
TakeEntries = $CCE9

;; |TAPE: files are on tapes from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
SelectTape = $CCFD

;; |TAPE.IN: files are read from tapes from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
SelectTapeInput = $CD01

;; |TAPE.OUT: files are written to tapes from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
SelectTapeOutput = $CD18

;; Puts entries of the firmware's jump block back.
;; In: A = the number of parameters; HL = the place in the `Area` of what they were; DE = the first entry; BC = the
;;   bytes
;; Out: carry = set; or carry = clear after a message about parameters
PutEntriesBack = $CD21

;; Shows a message about a bad command.
;; Out: carry = clear, as it is before
ShowBadCommand = $CD2B

;; Does the work of the firmware's 13 entries for tapes. Each of them has the same `RST $18`, and the address that this
;; left on the stack tells which one was called.
;; In: A, F, BC, DE, HL = for the entry's routine; SP = the stack as `FarCall` in the firmware leaves it
;; Out: A, F, BC, DE, HL = the routine's
HandleCall = $CD30

;; The routines of the 13 entries, in the order and with the distances of the jump block.
Entries = $CD4C

;; Notes the stack of an external command, for errors in it.
;; Out: Area::STACK = the stack pointer
;; Keeps: A, BC, DE, HL, zero
StartCommand = $CD73

;; Notes the stack as it was when the caller of the caller began, so that an error can go back from there.
;; Keeps: A, BC, DE, HL, zero
NoteStack = $CD77

;; Begins a routine that needs an open input file: notes the stack, and selects the file's drive.
;; Keeps: A, BC, DE, HL, zero
UseInput = $CD84

;; Begins a routine that needs an open output file: notes the stack, and selects the file's drive.
;; Keeps: A, BC, DE, HL, zero
UseOutput = $CD8D

;; Begins a routine that needs the input to be closed.
;; Changes: A, F
NeedNoInput = $CD9D

;; Begins a routine that needs the output to be closed.
;; Changes: A, F
NeedNoOutput = $CDA2

;; Ends a routine: the file isn't open, or is open already, or is used in two ways.
;; Out: A = <WRONG_STATE>, for the caller of the routine; carry = clear; zero = clear
FailState = $CDAA

;; Ends a routine with a message: a bad command.
;; Out: A, F = as <Fail>
FailBadCommand = $CDAF

;; Ends a routine with a message.
;; In: A = the `Message`; DE = the directory entry, if the message has a name
;; Out: A = the error, with <ERROR_SHOWN>, for the caller of the routine; carry = clear; zero = set
Fail = $CDB1

;; Ends a routine after an error that the user has seen.
;; In: A = the error
;; Out: A, F = as <Fail>
FailShown = $CDB6

;; Ends a routine with an error.
;; In: A = the error
;; Out: carry = clear and zero = set, for the caller of the routine
FailWith = $CDB8

;; Goes back to the caller of the routine that noted the stack.
;; In: A, F = for the caller
Leave = $CDB9

;; Ends the command unless it has two parameters.
;; In: A = their number
NeedTwoParameters = $CDC1

;; Ends the command unless it has one parameter.
;; In: A = their number
NeedOneParameter = $CDC2

;; Gets a parameter that is a string.
;; In: IX = the address of the parameter
;; Out: HL = the characters; B = the length; IX = the address of the parameter before it in the command
GetString = $CDC7

;; Gets a parameter that is a number.
;; In: IX = the address of the parameter
;; Out: HL = the number; IX = the address of the parameter before it in the command
GetNumber = $CDCF

;; |A: names without a drive are on drive A from now on.
SelectDriveA = $CDDA

;; |B: names without a drive are on drive B from now on.
SelectDriveB = $CDDD

;; |DRIVE: sets the drive for names without one.
;; In: A = the number of parameters; IX = the parameter: a string with the letter
SetDrive = $CDE4

;; |USER: sets the user for names without one.
;; In: A = the number of parameters; IX = the parameter
SetUser = $CDFE

;; Selects the drive of a name.
;; In: BC = the name, an `OpenFile`
;; Out: BC = the name in it, a `DirectoryEntry`; as <UseDrive>
UseDriveOf = $CE14

;; Selects a drive for AMSDOS. If no file is open on it, its disk may be a new one: then the format is found out again,
;; and the directory will be read.
;; In: A = the drive
;; Out: Area::SELECTED, Area::HEADER = the drive and its header; Area::IS_KNOWN = 0 if no file is open on it
;; Keeps: A, F, BC, DE, HL
UseDrive = $CE16

.endscope

.scope Files

;; Sets up the state of the input. The length is 8M, the most that a file can have, for a file without a header.
;; In: DE = the buffer of 2K; BC = the file's `DirectoryEntry`
;; Out: HL = the `FileHeader`
;; Keeps: BC
StartInput = $CE48

;; Sets up the state of the output.
;; In: DE = the buffer of 2K; BC = the name, as in a `DirectoryEntry`
;; Out: HL = the `FileHeader`
;; Keeps: BC, DE
StartOutput = $CE57

;; Sets up the state of the input or the output, with a header for a text.
;; In: HL = the place of the `Stream` in the `Area`; DE = the buffer; BC = the name
;; Out: HL = the `FileHeader`
;; Keeps: BC, DE
StartStream = $CE5A

;; Adds up the bytes of a file's header.
;; In: HL = the header
;; Out: DE = the sum; HL = the address of <FileHeader::CHECKSUM>
;; Changes: A, F, B
AddHeader = $CE92

;; Writes the output file's header.
;; In: HL = the header
;; Out: carry = clear
WriteHeader = $CEA4

;; Opens a file to read it. If the name has no type, the file may have none, or the type BAS or BIN.
;; In: HL = the name; B = its length; DE = a buffer of 2K
;; Out: carry = set and zero = clear if it is open; then HL = the `FileHeader`, DE = the data's address, BC = the
;;   length in the header, or 0 for a file without one; A = the type. If not: carry = clear; A = the
;;   error; zero = set, or zero = clear if a file is open already
OpenInput = $CEAF

;; Opens a file to write it. It gets the type $$$ until it is closed.
;; In: HL = the name; B = its length; DE = a buffer of 2K
;; Out: carry = set and zero = clear if it is open; then HL = the `FileHeader`. If not: carry = clear; A = the error;
;;   zero = set, or zero = clear if a file is open already
OpenOutput = $CF37

;; Reads a character from the input file. CTRL-Z is the end of a text, but can be read over.
;; Out: carry = set and zero = clear for a character in A. If not: carry = clear; zero = clear; A = CTRL-Z,
;;   <END_OF_FILE> or
;;   <WRONG_STATE>; or zero = set for an error of the disk in A
;; Keeps: BC, DE, HL
ReadCharacter = $CF64

;; Reads a byte of the input file.
;; Out: carry = set for a character in A, also CTRL-Z; the zero flag tells nothing then. If not: A, F = as
;;   <ReadCharacter>
;; Changes: BC, DE, HL
GetByte = $CF74

;; Reads up to 2K of the input file into its buffer.
;; In: DE = the `Area`; HL = the address of the input's <FileHeader::LEFT>
;; Keeps: DE, HL
;; Changes: A, F, BC
FillBuffer = $CFCB

;; Reads the whole input file, by the low 16 bits of the length in its header: of a file without one it reads nothing.
;; In: HL = where it goes
;; Out: carry = set and zero = clear; HL = the <FileHeader::ENTRY>. If the file isn't open or was read by characters:
;;   carry = clear; zero = clear; A = <WRONG_STATE>. For an error of the disk: carry = clear; zero = set; A = the error
ReadDirect = $CFF5

;; Reads records of the input file.
;; In: HL = where they go; BC = how many
;; Out: carry = set if all were read; HL = the byte after the last one; BC = how many are missing. For more than 256
;;   records of a protected file the count is wrong, because <Cipher> loses B
ReadRecords = $D049

;; Tells if the input file has another character.
;; Out: A, F = as <ReadCharacter>
;; Keeps: BC, DE, HL
TestEnd = $D065

;; Puts the last character of the input file back.
;; Keeps: A, F, BC, DE, HL
ReturnCharacter = $D069

;; Writes a character to the output file. If that worked, BC, DE and HL are as before.
;; In: A = the character
;; Out: carry = set and zero = clear if it was written. If not: carry = clear; A = the error; zero = clear for
;;   <WRONG_STATE>, or zero = set for an error of the disk
;; Changes: BC, DE, HL
WriteCharacter = $D08F

;; Writes the whole output file.
;; In: HL = the data; DE = its length; BC = where the program starts; A = the type
;; Out: carry = set and zero = clear if it was written. If not: carry = clear; A = the error; zero = clear for
;;   <WRONG_STATE>, or zero = set for an error of the disk
WriteDirect = $D0D8

;; Writes the bytes in the output's buffer. The place for the header is left out before the first ones, unless the file
;; is a text.
;; Out: carry = set; zero = clear
;; Changes: BC, DE, HL
FlushOutput = $D118

;; Writes bytes to the output file. The rest of the last record gets CTRL-Z after them, and then what was in
;; <Area::RECORD>.
;; In: HL = the bytes; DE = their number
WriteBytes = $D164

;; Writes records to the output file. Of a protected file it writes a wrong number if there are more than 256,
;; because <Cipher> loses B.
;; In: HL = the records; BC = how many
WriteRecords = $D188

;; Closes the input file, and stops the drive's motor.
;; Out: carry = set and zero = clear if it was open; or carry = clear, zero = clear and A = <WRONG_STATE>
CloseInput = $D1B6

;; Closes the input file.
;; Out: carry = set; zero = clear
AbandonInput = $D1BC

;; Gives up the output file: the blocks of its last directory entry are free again. The entries that were written before
;; stay on the disk, with the type $$$.
;; Out: carry = set and zero = clear if it was open; or carry = clear, zero = clear and A = <WRONG_STATE>
AbandonOutput = $D1C2

;; Closes the output file: writes what is left, the header and the directory entry, and gives the file its name. A file
;; without a character is given up.
;; Out: carry = set and zero = clear if it is closed with its name, or given up without a character. If not:
;;   carry = clear; A = the error; zero = clear for <WRONG_STATE>, or set for an error of the disk or if the file before
;;   it is read only
CloseOutput = $D1D8

;; Ends a routine that worked.
;; Out: carry = set; zero = clear; A = $FF
Succeed = $D230

;; Closes the files on the selected drive, because its disk was changed.
;; Changes: A, F, DE, H
CloseChangedDisk = $D233

;; Closes a file with a message if it is on a drive.
;; In: DE = the place of the `OpenFile` in the `Area`; H = the drive
;; Keeps: BC, HL
CloseIfOn = $D243

;; Encrypts or decrypts a record of a protected file: XOR with two keys of different lengths. As the last POPs show, it
;; doesn't keep BC but copies it to DE.
;; In: HL = the record
;; Out: B = 0; DE = BC at the start
;; Changes: A, F, IX
;; Keeps: C, HL
Cipher = $D252

;; The key of 11 bytes for <Cipher>.
FirstKey = $D281

;; The key of 13 bytes for <Cipher>.
SecondKey = $D28C

;; The types that AMSDOS gives to files itself, for <SetTypeFrom>. The first one is no type.
Types = $D299

;; The type of a file that is being written.
NewType = $D29C

;; The type of an old version.
OldType = $D29F

;; The type of a program in BASIC.
BasicType = $D2A2

;; The type of a program or data in bytes.
BinaryType = $D2A5

;; Takes the type from a name.
;; In: BC = the name, as in a `DirectoryEntry`
;; Changes: A, F
;; Keeps: BC, DE, HL
ClearType = $D2A8

;; Gives a name the type $$$ of a file that is being written.
;; In: BC = the name
;; Changes: A, F
;; Keeps: BC, DE, HL
SetNewType = $D2AB

;; Gives a name the type BAK of an old version.
;; In: BC = the name
;; Changes: A, F
;; Keeps: BC, DE, HL
SetOldType = $D2AF

;; Gives a name the type BAS.
;; In: BC = the name
;; Changes: A, F
;; Keeps: BC, DE, HL
SetBasicType = $D2B3

;; Gives a name the type BIN.
;; In: BC = the name
;; Changes: A, F
;; Keeps: BC, DE, HL
SetBinaryType = $D2B7

;; Gives a name one of the types from <Types> on.
;; In: BC = the name; A = the type's distance from <Types>
;; Changes: A, F
;; Keeps: BC, DE, HL
SetTypeFrom = $D2B9

;; Gives a name the type that the output file is to have in the end.
;; In: BC = the name
;; Changes: F
;; Keeps: A, BC, DE, HL
SetFinalType = $D2C3

;; Copies a type into a name.
;; In: BC = the name; DE = the type; the caller's DE on the stack
;; Out: DE = the caller's
;; Changes: F
;; Keeps: A, BC, HL
CopyType = $D2CA

;; Gives the new file its name. A file that had it becomes the old version, with the type BAK, and the old version
;; before is deleted. A file that is read only is never renamed or deleted.
;; In: BC = the name of the output file, as in a `DirectoryEntry`
FinishOutput = $D2DA

;; Does the work for a directory entry if the file and its old version can be changed: the old version is deleted.
;; In: BC = the name; DE = the entry; HL = its number
;; Changes: A, F, DE
ReplaceEntry = $D335

;; Does the work for a directory entry: the new file gets its name, and the file before it becomes the old version.
;; In: BC = the name; DE = the entry; HL = its number
;; Changes: A, F, DE
RenameEntry = $D33E

;; Gives an entry of the new file its final type.
;; In: BC = the name; DE = the entry; HL = its number
;; Out: carry = set if the entry was one of the new file
RenameNew = $D351

;; Writes a changed entry to the disk.
;; In: DE = the entry; HL = its number; BC of the caller's caller on the stack
;; Out: carry = set
WriteBack = $D35E

;; Renames the new file, and the one before it if there is one. An old version stays as it is: there is none, or there
;; is no file to take its place.
;; In: BC = the name
RenameFiles = $D362

;; Renames the new file, and deletes the one before it, because the old version is read only.
;; In: BC = the name
KeepOldVersion = $D36E

;; Does the work for a directory entry if only the old version is read only.
;; In: BC = the name; DE = the entry; HL = its number
ReplaceFileEntry = $D37A

;; Ends with a message: the file with the output file's final name is read only.
;; In: BC = the name
;; Out: A, F = as <Tapes::Fail>, for the caller of the routine
FailFileReadOnly = $D388

;; Ends with a message: a file is read only.
;; In: DE = its `DirectoryEntry`
;; Out: A, F = as <Tapes::Fail>, for the caller of the routine
FailReadOnly = $D38D

.endscope

.scope Records

;; Reads the next record of the input file.
;; In: HL = where it goes
;; Out: carry = set if there was one
;; Keeps: BC, DE, HL
ReadRecord = $D392

;; Writes the next record of the output file.
;; In: HL = the record
;; Out: carry = set
;; Keeps: BC, DE, HL
WriteRecord = $D3AF

;; Writes the first record of the output file, which was left out.
;; In: HL = the record
;; Out: carry = clear
WriteHeaderRecord = $D3F9

;; Finds the disk's record for a file's next one, with the directory entry that it needs.
;; In: DE = the `OpenFile`
;; Out: carry = set and HL = the disk's record, counted from the first after the reserved tracks; or carry = clear if
;;   the file has no such record
;; Keeps: DE
FindRecord = $D410

;; |DIR: shows the names of the files and the free space.
;; In: A = the number of parameters, up to 1; IX = the parameter: a string with a pattern
ShowDirectory = $D42E

;; Gives the number of columns that the window has space for. It counts from the screen's left side.
;; In: A = the width of a column
;; Out: L = the number, at least 1
;; Keeps: BC, DE
GetColumns = $D472

;; |ERA: deletes files.
;; In: A = the number of parameters; IX = the parameter: a string with a pattern
Erase = $D48A

;; Deletes a directory entry. If the file is read only, the routine ends with a message.
;; In: DE = the entry; HL = its number
;; Out: carry = set
DeleteEntry = $D4AA

;; Deletes a directory entry, or shows a message if the file is read only.
;; In: DE = the entry; HL = its number
;; Out: carry = set if it was deleted; A = <Message::READ_ONLY> if not
;; Keeps: BC, HL
TryDeleteEntry = $D4B1

;; |REN: gives a file another name.
;; In: A = the number of parameters; IX = the parameters: strings with the new name and, last, the old one
Rename = $D4C4

;; Ends with a message: there is no such file.
;; In: BC = the name
;; Out: A, F = as <Tapes::Fail>, for the caller of the routine
FailNotFound = $D50C

;; Shows the names of the files in order, their sizes and the free space.
;; In: DE = a buffer of 2K
;; Out: carry = clear; zero = clear; after an error of the disk zero = set and A = the error
ShowCatalog = $D513

;; Shows the free space.
;; Out: carry = clear; zero = clear
ShowFree = $D571

;; Shows a name and its size, if there is one.
;; In: HL = the entry in the catalog's table; B = the columns that are left; D = the columns of a line
;; Keeps: BC, DE, HL
ShowEntry = $D57A

;; Puts a directory entry into the catalog's table, in the alphabet's order. For another entry of the same file it adds
;; the size.
;; In: DE = the `DirectoryEntry`; H = the number of names; IX = the table
;; Out: H = the number of names; carry = clear if there was no space for the name
;; Keeps: BC
InsertName = $D5AA

;; Compares a name in the catalog's table with a directory entry's. Bit 7 doesn't count.
;; In: HL = the table's entry; DE = the `DirectoryEntry`
;; Out: zero = set if they are the same; carry = set if the table's is before the other
;; Keeps: BC, DE, HL
CompareNames = $D623

;; Multiplies by <CATALOG_ENTRY_SIZE>.
;; In: HL = the number
;; Out: HL = 14 times the number
;; Keeps: A, BC, DE
MultiplyByEntry = $D63A

.endscope

.scope Directory

;; Ends with a message if there is a file with a name.
;; In: BC = the name
;; Out: carry = clear if there is none
NeedNoFile = $D644

;; Looks for a file, and copies its first directory entry to the input's `OpenFile`.
;; In: BC = the name
;; Out: carry = set if there is one
;; Changes: A, F, DE, HL
;; Keeps: BC
FindFile = $D651

;; Notes that the free blocks are known, at the end of a scan.
;; Keeps: A, F, BC, DE, HL
SetKnown = $D671

;; Deletes the files with a name.
;; In: BC = the name
;; Out: carry = clear
DeleteFiles = $D676

;; Begins a scan of the directory. If the disk may be a new one, all blocks are free but the directory's, and the scan
;; will find out the others.
;; Out: HL = the number before the first one
;; Keeps: BC
StartScan = $D683

;; Goes to the next directory entry with a name.
;; In: BC = the name; HL = the number of the last entry
;; Out: carry = set if there is one; HL = its number; DE = the entry
;; Keeps: BC
NextMatch = $D698

;; Goes to the next directory entry. In the first scan of a disk it notes the entry's blocks.
;; In: HL = the number of the last entry
;; Out: carry = set if there is one; HL = its number; DE = the entry, which may be a free one
;; Keeps: BC
NextEntry = $D6A2

;; Gets the number of a file's next record.
;; In: DE = the `OpenFile`
;; Out: HL = the low 16 bits of the number
GetPosition = $D6C1

;; Tells if the directory entry in an `OpenFile` is the one for the next record.
;; In: DE = the `OpenFile`
;; Out: carry = set if it is. If not: zero = set and C, B = the low and the high byte of the extent that is needed; or
;;   zero = clear if the record's number is too large
;; Keeps: DE
HasExtent = $D6C8

;; Makes the directory entry in an `OpenFile` an empty one for another extent.
;; In: DE = the `OpenFile`; C, B = the low and the high byte of the extent
;; Keeps: DE
SetExtent = $D6FA

;; Tells if the directory entry in an `OpenFile` has the next record.
;; In: DE = the `OpenFile`
;; Out: carry = set if it has
;; Keeps: DE
HasRecord = $D70C

;; Gives the disk's record for a file's next one.
;; In: DE = the `OpenFile` with the right extent
;; Out: carry = set and HL = the record, counted from the first after the reserved tracks; or carry = clear and HL = the
;;   place in the entry for the number of the block, which is missing
;; Keeps: DE
GetDiskRecord = $D72F

;; Counts another record in the directory entry of an `OpenFile`.
;; In: DE = the `OpenFile`
;; Keeps: DE
CountRecord = $D77D

;; Writes the directory entry of an `OpenFile` into a free place of the directory.
;; In: DE = the `OpenFile`
;; Keeps: DE
AddEntry = $D78C

;; Goes to the start of a file.
;; In: DE = the `OpenFile`
;; Out: A = 0
;; Keeps: BC, DE
Rewind = $D79C

;; Goes to the next record of a file.
;; In: DE = the `OpenFile`
;; Keeps: A, BC, DE
NextRecord = $D7A7

;; Adds 1 to a number of 24 bits.
;; In: HL = its address
;; Keeps: A, BC, DE
Increment = $D7AB

;; Looks for a directory entry with a name and an extent.
;; In: BC = the name, as in a `DirectoryEntry`
;; Out: carry, HL, DE = as <NextMatch>
FindEntry = $D7B3

;; Looks for a free directory entry, or ends with a message that there is none.
;; Out: HL = its number; DE = the entry
;; Keeps: BC
FindFreeEntry = $D7BB

;; Ends if the disk was found to be another one. The user has seen a message.
;; In: Area::IS_KNOWN = 0 if it is another disk
;; Out: A, F = as before if it is the same disk. If not, for the caller of the routine: A = <Message::DISK_CHANGED>, not
;;   made an error's number; carry = clear; zero = set
NeedSameDisk = $D7CC

;; Compares a directory entry with a name. In the name `?` stands for any character, and $FF for any extent. Bit 7 of
;; the characters doesn't count.
;; In: BC = the name; DE = the `DirectoryEntry`
;; Out: carry = set if they match
;; Keeps: BC, DE, HL
IsMatch = $D7D8

;; Notes that all blocks of the disk are free, but the directory's.
;; Changes: A, F, DE, HL
FreeBlocks = $D814

;; Notes that the blocks of a directory entry are used or free.
;; In: DE = the entry; A = $FF for used, 0 for free
;; Out: carry = set
;; Keeps: BC, DE, HL
MarkBlocks = $D83C

;; Notes that a block is used or free.
;; In: DE = the block; C = $FF for used, 0 for free
;; Keeps: BC, DE
;; Changes: A, F, HL
MarkBlock = $D86C

;; Finds a free block, the lowest one, and notes that it is used.
;; Out: carry = set and HL = the block; or carry = clear if there is none
;; Keeps: BC, DE
;; Changes: A, F
TakeBlock = $D893

;; Gives the free space of the disk.
;; Out: DE = the number of K
;; Keeps: BC, HL
GetFreeSpace = $D8C2

;; Gives the size of a directory entry's blocks.
;; In: DE = the entry
;; Out: HL = the number of K
;; Keeps: BC, DE
GetEntrySize = $D8F2

;; Multiplies a number of blocks by their size.
;; In: HL = the blocks
;; Out: HL = the number of K
;; Keeps: BC, DE
BlocksToK = $D910

;; Gives a directory entry, and reads its record if the entry is the first in it.
;; In: HL = the entry's number, one more than the last time or in the same record
;; Out: carry = set and DE = the entry; or carry = clear if there is none with this number
;; Keeps: BC, HL
ReadEntry = $D91C

;; Reads a record of the directory, and compares its checksum. If it is wrong the disk was changed, and the files on it
;; are closed. But for a record after the last entry that is known to be used, the checksum is only noted.
;; In: HL = the number of the first entry in it
;; Changes: A, F, DE, HL
ReadDirectoryRecord = $D948

;; Writes the directory's record with an entry to the disk, with its new checksum.
;; In: HL = the entry's number
;; Out: carry = set
;; Keeps: BC, HL
WriteEntry = $D97A

;; Notes that an entry is the last one that is used.
;; In: HL = its number
;; Out: carry = set
;; Keeps: BC, DE, HL
SetEntryCount = $D9A8

;; Tells if an entry isn't after the last one that is used.
;; In: HL = its number
;; Out: carry = set if it isn't
;; Keeps: BC, DE, HL
IsBelowCount = $D9B8

;; Adds up the bytes of the directory's record.
;; Out: A = the low byte of the sum
;; Keeps: BC, DE, HL
AddDirectoryRecord = $D9C8

;; Tells if a file is read only.
;; In: DE = its `DirectoryEntry`
;; Out: carry = set if it is
;; Keeps: BC, DE, HL
IsReadOnly = $D9D9

;; Tells if a file is a system file, whose name isn't shown.
;; In: DE = its `DirectoryEntry`
;; Out: carry = set if it is
;; Keeps: BC, DE, HL
IsSystemFile = $D9DF

;; Reads a record of the disk, or ends the routine after an error.
;; In: DE = its number, counted from the first after the reserved tracks; HL = where it goes
;; Keeps: BC, DE, HL
ReadDiskRecord = $D9E8

;; Writes a record of the disk, or ends the routine after an error.
;; In: DE = its number, counted from the first after the reserved tracks; HL = the record; C = the `RecordKind`, or 0
;; Out: carry = clear
;; Keeps: BC, DE, HL
WriteDiskRecord = $D9F3

;; Chooses the track and the record for <Disk::ReadRecord> and <Disk::WriteRecord>.
;; In: DE = the record, counted from the first after the reserved tracks; HL = its address in memory
;; Changes: A, F, BC, DE, HL
ChooseRecord = $DA06

;; Gives an address in the selected drive's `DriveHeader`.
;; In: A = the place in it
;; Out: HL = the address
;; Keeps: BC, DE
GetHeaderAddress = $DA35

;; Gets a word of the selected drive's `DriveHeader`.
;; In: A = the place in it
;; Out: HL = the word
;; Keeps: BC, DE
GetHeaderWord = $DA3F

;; Gets a word of the selected drive's `Parameters`.
;; In: A = the place in them
;; Out: HL = the word
;; Keeps: BC, DE
GetParameterWord = $DA45

;; Gets a byte of the selected drive's `Parameters`.
;; In: A = the place in them
;; Out: A = the byte
;; Keeps: BC, DE, HL
GetParameterByte = $DA54

.endscope

.scope Names

;; Gets the old name of |REN.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for all extents
ParseOldName = $DA5B

;; Gets the new name of |REN.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for all extents
ParseNewName = $DA60

.endscope

.scope Names continued
.scope ParseNewName

Parse = $DA63

.endscope
.endscope

.scope Names continued

;; Gets the name of a file to write.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for all extents; the type begins with $FF if there is none
ParseOutputName = $DA6A

;; Gets the name of a file to read.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for the first extent; the type begins with $FF if there is none
ParseInputName = $DA6F

;; Gets a name that can't have `?` or `*`.
;; In: HL = the characters; B = their number; DE = the name's place in the `Area`; C = what the type is filled with if
;;   there is none
;; Out: BC = the name, for the first extent
ParseName = $DA74

;; Makes the pattern for all files, for the catalog.
;; Out: BC = the name, for all extents
ParseAll = $DA86

;; Gets a pattern for |ERA, which can't be empty.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for all extents
ParseNeededPattern = $DA8D

;; Makes a name one for all extents.
;; In: BC = the name
;; Keeps: A, BC, DE, zero
SetAnyExtent = $DA95

;; Gets a name or pattern that can't be empty.
;; In: HL, B, DE, C = as for <Parse>
;; Out: BC = the name, for the first extent; DE = the third byte of it
ParseNeeded = $DAA0

;; Gets a pattern. If there is no name it is for all files.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for the first extent
ParsePattern = $DAA6

;; Gets a name or pattern, or ends the command if it is a bad one.
;; In: HL = the characters; B = their number; DE = the name's place in the `Area`; C = what the type is filled with if
;;   there is none
;; Out: BC = the name, for the first extent; DE = its first character; zero = set if there is no name
;; Changes: A, F, HL
Parse = $DAB6

;; Gets the parts of a name, over the defaults.
;; In: HL = the characters; B = their number; DE = the name
;; Out: carry = set if the name is a good one
;; Changes: A, F, BC, DE, HL
ParseParts = $DAED

;; Gets a name or a type up to a character that isn't allowed in it or the end, and fills it with blanks. `*` becomes
;; `?` for the rest.
;; In: A = the first character; HL and B as <NextCharacter> has them; DE = where the part goes; C = its size
;; Out: carry = set at the end of the characters. If not: A = the character after the part, or one too many; DE = the
;;   byte after the part, or the one after the size
ParsePart = $DB58

;; Fills the rest of a part with blanks.
;; In: DE = where; C = how many; A, F = as <NextCharacter> has given them
;; Out: DE = the byte after them; carry = the opposite of what it was
;; Keeps: A, B, HL
PadWithBlanks = $DB85

;; Fills a part of a pattern with `?`.
;; In: DE = where; C = how many
;; Out: DE = the byte after them; C = 0; A = `?`; zero = set
FillWithAny = $DB8E

;; Fills bytes.
;; In: A = the byte; DE = where; C = how many
;; Out: DE = the byte after them; C = 0; zero = set
Fill = $DB90

;; Gets the next character that isn't a blank.
;; In: HL = the last character; B = how many there are after it
;; Out: carry, A = as <NextCharacter>
NextNonBlank = $DB97

;; Skips blanks.
;; In: A = the character at HL; B = how many there are after it
;; Out: carry = set and A = the character at HL if it isn't a blank; or carry = clear and A = 0 at the end
SkipBlanks = $DB9B

;; Gets the next character, a letter as a capital one.
;; In: HL = the last character; B = how many there are after it
;; Out: carry = set and A = the character at HL; or carry = clear and A = 0 at the end
;; Keeps: C, DE
NextCharacter = $DBA5

;; The characters that can't be in a name or type, with 0 at the end.
Forbidden = $DBB2

;; Shows the gap between names.
;; Keeps: F, BC, HL
ShowGap = $DBC4

;; Shows a file's name.
;; In: DE = its `DirectoryEntry`
;; Keeps: F, BC, HL
ShowName = $DBC8

;; Shows a message, with the drive in use if it has one.
;; In: A = the `Message`; DE = the `DirectoryEntry`, if the message has a name
;; Keeps: A, F, BC, HL
ShowWithDrive = $DBCA

;; Shows the drive and the user of a name.
;; In: BC = the name in an `OpenFile`, as a `DirectoryEntry`
;; Out: DE = the user
;; Keeps: F, BC, HL
ShowDriveAndUser = $DBD0

;; Copies a directory entry.
;; In: HL = the entry; DE = where it goes
;; Keeps: A, BC, DE, HL
CopyEntry = $DBDF

;; Divides a number by a power of 2.
;; In: HL = the number; A = the power, not 0
;; Out: HL = the number, shifted; A = 0
;; Keeps: BC, DE
ShiftRight = $DBEB

;; Compares two numbers.
;; In: HL, DE = the numbers
;; Out: carry = set if HL is lower; zero = set if they are the same
;; Keeps: A, BC, DE, HL
Compare = $DBF3

;; Gets a word.
;; In: HL = its address
;; Out: HL = the word
;; Keeps: A, F, BC, DE
GetWord = $DBF9

.endscope

.scope LogoJumps

;; The jumps for LOGO.COM.
Table = $E000

.endscope

.scope Turtle continued

;; Sets up what depends on the size of the graphics.
Initialize = $E1B6

;; Sets the split and the sizes after a change of <ScreenKind>. A text screen before it becomes a clean one with
;; graphics.
UpdateScreen = $E1F1

;; Notes what the screen shows, before a change.
NoteScreenKind = $E270

;; FULLSCREEN: shows graphics only.
ShowGraphics = $E277

;; SPLITSCREEN: shows graphics and text.
ShowSplit = $E283

;; TEXTSCREEN: shows text only.
ShowText = $E28F

;; Gives what the screen shows.
;; Out: HL = one of `Screens`
GetScreenKind = $E298

;; SETSPLIT: sets the first line of the text on a split screen, for the next change of the screen.
;; In: SP = the stack, which after the return address has the line, counted from 1
SetSplitLine = $E29F

;; Gives the first line of the text on a split screen.
;; Out: HL = the line, counted from 1
GetSplitLine = $E2AE

;; Gives the background's pen.
;; Out: HL = the pen
GetBackground = $E2B5

;; SETBG: sets the background's pen.
;; In: SP = the stack, which after the return address has the pen
SetBackground = $E2BC

;; PD: the turtle draws with its pen.
LowerPen = $E2D5

;; PU: the turtle doesn't draw.
LiftPen = $E2E4

;; PE: the turtle erases what it goes over.
ErasePen = $E2EC

;; PX: the turtle turns the points that it goes over around.
ReversePen = $E2FB

;; Gives what the pen does.
;; Out: HL = one of `Pens`
GetPenState = $E30A

;; SETPC: sets the turtle's pen.
;; In: SP = the stack, which after the return address has the pen
SetPenColor = $E313

;; Gives the turtle's pen.
;; Out: HL = the pen
GetPenColor = $E339

;; FD: moves the turtle in the direction of its heading, and draws if the pen is down.
;; In: SP = the stack, which after the return address has the distance, a double
MoveForward = $E340

;; SETPOS: moves the turtle to a place, and draws if the pen is down.
;; In: SP = the stack, which after the return address has x and y, doubles
SetPosition = $E397

;; RT: turns the turtle.
;; In: SP = the stack, which after the return address has the angle in degrees, a double, a negative one turns it to the
;;   left
TurnRight = $E3B8

;; SETH: sets the turtle's heading.
;; In: SP = the stack, which after the return address has the heading in degrees, a double
SetHeading = $E3D6

;; Gives the turtle's heading.
;; Out: Doubles::First = the degrees
GetHeading = $E3FD

;; CLEAN: clears the graphics, but leaves the turtle where it is.
Clean = $E403

;; Gives the point for DOT. If the edges are connected, a place outside gets the point on the other side.
;; In: SP = the stack, which after the return address has x and y, doubles
;; Out: TargetX, TargetY = the point
GetDotPoint = $E413

;; DOT: draws a point.
;; In: SP = the stack, which after the return address has x and y, doubles
DrawDotAt = $E49A

;; Gives the turtle's x.
;; Out: Doubles::First = x
GetX = $E4CD

;; Gives the turtle's y.
;; Out: Doubles::First = y
GetY = $E4D3

;; Gives the point on the screen for a place.
;; In: SP = the stack, which after the return address has x and y, doubles
;; Out: TargetX, TargetY = the point
ToPoint = $E4D9

;; Sets the turtle's point from its place.
;; Out: PointX, PointY, TargetX, TargetY = the point
UpdatePoint = $E53C

;; HT: takes the turtle away.
HideTurtle = $E564

;; ST: shows the turtle.
ShowTurtle = $E572

;; Tells if the turtle is shown.
;; Out: HL = 1 if it is, or 0; zero = set for 0
GetIsShown = $E580

;; WINDOW: the turtle can leave the screen.
SetWindow = $E587

;; WRAP: the turtle comes back on the other side.
SetWrap = $E58E

;; FENCE: the turtle can't leave the screen. It is an error if it is outside now.
SetFence = $E5A4

;; Gives what happens at the edge.
;; Out: HL = one of `Edges`
GetEdgeKind = $E5BD

;; Moves the turtle's place by whole screens until it is on the screen.
WrapTurtle = $E5C4

;; Does nothing, and nothing calls it.
Nothing = $E6C7

;; Rounds a number to a whole one.
;; In: SP = the stack, which after the return address has the number, a double
;; Out: HL = the whole number
Round = $E6C8

;; Goes to LOGO's error if a coordinate is too large, more than 16000 to either side.
;; In: SP = the stack, which after the return address has the coordinate, a double
;; Out: Doubles::First = the coordinate
CheckRange = $E702

;; Turns one coordinate of the turtle's corners by half circles.
;; In: SP = the stack, which after the return address has the coordinate, a signed byte in a word, the quarter circles
;; Out: HL = the coordinate
TurnCorner = $E73D

;; Draws the turtle if it is to be shown, or takes it away: its points are turned around.
ToggleTurtle = $E773

;; Moves the turtle to a place, and draws if the pen is down.
;; In: SP = the stack, which after the return address has x and y, doubles
MoveTo = $E88D

;; Draws the part of a line that is on the screen.
;; In: Line = the line; SP = the stack, which after the return address has the pen in the low byte, and one of `Pens` in
;;   the high one
;; Out: HL = the last edge where the line was cut, or -1; <Line> = the part of it
DrawLine = $E9B0

;; Cuts a line at an edge: moves one end of it there. If the line is parallel to the edge, the end gets the coordinate
;; in <Limit>, which is still that of an earlier cut, if there was one.
;; In: SP = the stack, which after the return address has the end, 0 or 1, 0 for x or 1 for y, 0 for the lower edge or 1
;;   for the higher one
;; Out: HL = the edge's number; <IsLineOutside> = 1 if the line was cut at this edge before
CutLine = $EAA1

;; Tells if the turtle comes back on the other side at the edges.
;; Out: HL = 1 if it does, or 0; zero = set for 0
IsWrapping = $EBFF

;; Goes to LOGO's error if a point is outside and there is a fence.
;; In: SP = the stack, which after the return address has x and y of the point
CheckFence = $EC1C

;; Makes an angle one from 0 up to 360 degrees.
;; In: SP = the stack, which after the return address has the angle, a double
;; Out: Doubles::First = the angle
NormalizeAngle = $EC45

;; Tells if a point is outside of the graphics.
;; In: SP = the stack, which after the return address has x and y of the point
;; Out: HL = 0 and zero = set if it is inside, or L = 1 and zero = clear if not
IsOutside = $ECB0

;; Draws a point if it is on the screen. The arguments stay where they are for the routines that it calls.
;; In: SP = the stack, which after the return address has x and y of the point, the pen in the low byte, and one of
;;   `Pens` in the high one
DrawDot = $ECDA

.endscope

.scope LogoDevices continued

;; Ends LOGO: restores what <Start> has changed, and starts CP/M again.
End = $ECEA

;; Prepares the screen for LOGO.
Start = $ECFB

;; Shows a screen of text only.
ShowText = $ED15

;; Sets the first line of the text on a screen with graphics, and the parts of the screen for both.
;; In: SP = the stack, which after the return address has the line, counted from 1, or 0 for no text
SetTextStart = $ED26

;; Clears lines of the screen, over its whole width. For all 25 lines it clears only the text's window.
;; In: SP = the stack, which after the return address has the first and the last line on the screen, counted from 1
ClearLines = $EDB0

;; Moves lines of the text up by one.
;; In: SP = the stack, which after the return address has the first and the last line, counted from 1
ScrollLines = $EDD3

;; Gives the place of text lines for the firmware.
;; In: L, E = the first and the last line, counted from 1
;; Out: H, D, L, E = the columns and rows of the box, from 0; B = the byte for the paper; carry = set if a line is too
;;   large; zero = set if it is the whole screen
GetBox = $EDFD

;; Moves the text cursor.
;; In: SP = the stack, which after the return address has the column and the line on the screen, counted from 1
SetCursor = $EE1D

;; Moves the text cursor.
;; In: H, L = the column and the line on the screen, counted from 1
PutCursor = $EE24

;; Sets the screen mode, and notes the last column.
;; In: A = the mode
SetMode = $EE34

;; Turns the text cursor off, if it is on.
HideCursor = $EE43

;; Turns the text cursor on, if it is off.
ShowCursor = $EE50

;; Gets the low bytes of two arguments for a routine that has pushed BC.
;; In: SP = the stack, with the return address, BC, the caller's return address and the two arguments
;; Out: L, E = the arguments
GetTwoArguments = $EE5D

;; Draws a point.
;; In: SP = the stack, which after the return address has x and y of the point, the pen in the low byte, and one of
;;   `Pens` in the high one
PlotDot = $EE66

;; Draws a line.
;; In: SP = the stack, which after the return address has x and y of the start, and of the end, the pen in the low byte,
;;   and one of `Pens` in the high one
PlotLine = $EE7D

;; Clears the graphics.
;; In: SP = the stack, which after the return address has the background's pen, which isn't used, the highest y of a
;;   point, counted from the top
ClearGraphics = $EEA2

;; Sets the pen for graphics, and how it changes the points.
;; In: HL = the high byte of an argument with the pen and one of `Pens`
;; Out: HL = the high byte of the argument before it
;; Keeps: BC
UsePen = $EED6

;; Gives 0. Nothing calls it.
;; Out: HL = 0
GetZero = $EEEF

;; Gets an argument that is y of a point, for the firmware.
;; In: HL = its high byte
;; Out: DE = y from the center up; HL = the high byte of the argument before it
;; Keeps: BC
GetY = $EEF3

;; Gets an argument that is x of a point, for the firmware.
;; In: HL = its high byte
;; Out: DE = x from the center; HL = the high byte of the argument before it
;; Keeps: BC
GetX = $EF02

;; Gets an argument.
;; In: HL = its high byte
;; Out: DE = the argument; A = its low byte; HL = the high byte of the argument before it
;; Keeps: BC
GetArgument = $EF0D

;; TT: shows text at the turtle's place in the graphics.
;; In: SP = the stack, which after the return address has x and y of the point, the text, with 0 at its end, the pen in
;;   the low byte, and one of `Pens` in
;;   the high one
ShowTurtleText = $EF13

;; Does nothing. <Turtle::SetBackground> calls it.
BackgroundChanged = $EF45

;; SETPAL: sets the color of a pen.
;; In: SP = the stack, which after the return address has the pen, the levels of red, green and blue, from 0 to 2
SetPalette = $EF46

;; Gets an argument that is the level of a color.
;; In: HL = its high byte
;; Out: A = the level, with 0 for 3; HL = the high byte of the argument before it
;; Keeps: BC
GetLevel = $EF6C

;; PAL: gives the color of a pen.
;; In: SP = the stack, which after the return address has the pen
;; Out: HL = <InkLevels>
GetPalette = $EF76

;; Reads a character from the console.
;; Out: HL = the character
ReadKey = $EFA9

;; Tells if the console has a character.
;; Out: L = $FF if it has, or 0
KeyReady = $EFB5

;; Writes a character to the console, unless there is no text on the screen.
;; In: SP = the stack, which after the return address has the character
WriteCharacter = $EFBB

;; Sounds the bell, unless there is no text on the screen.
Beep = $EFC6

;; Gives the address of the <BDOS>'s entry, which LOGO takes as the end of its memory.
;; Out: HL = the address
GetMemoryEnd = $EFCE

;; Tells if the printer can take a character.
;; Out: L = $FF if it can, or 0
PrinterReady = $EFD2

;; Writes a character to the printer.
;; In: SP = the stack, which after the return address has the character
WritePrinter = $EFD8

;; Calls a routine of the BIOS.
;; In: DE = the address in the BIOS's jump table, less that of the warm start; on the stack: the argument
;; Out: L, H = A of the routine; zero = set for 0
CallBios = $EFDB

;; Calls a routine of the BIOS.
;; In: DE = as for <CallBios>; HL = the distance of the argument on the stack
;; Out: L, H = A of the routine; zero = set for 0
CallBiosWith = $EFDE

;; Goes to the address in HL.
;; In: HL = the address
GoToHl = $EFF1

;; PADDLE: gives the direction of a joystick.
;; In: SP = the stack, which after the return address has 0 for the first joystick
;; Out: HL = 0 for up, and so on clockwise to 7; or 255 if it isn't moved
GetPaddle = $EFF2

;; The directions for the joystick's four contacts, in bits 0 to 3: up, down, left and right.
Directions = $F006

;; BUTTONP: tells if a button of a joystick is pressed.
;; In: SP = the stack, which after the return address has 0 for the first joystick
;; Out: HL = 1 if one is, or 0
IsButtonPressed = $F016

;; Gets the state of a joystick.
;; In: HL = the address of the number, 0 for the first one
;; Out: A = the contacts, as the firmware gives them
;; Keeps: BC, HL
GetJoystick = $F025

;; SOUND: puts a sound into the queues, and waits while they are full.
;; In: SP = the stack, which after the return address has the address of the sound's 9 bytes
QueueSound = $F032

;; ENT: sets a tone envelope.
;; In: SP = the stack, which after the return address has the address of its number, and then its bytes
SetToneEnvelope = $F05C

;; ENV: sets a volume envelope.
;; In: SP = the stack, which after the return address has the address of its number, and then its bytes
SetVolumeEnvelope = $F085

;; RELEASE: lets sounds go on that wait with the hold bit.
;; In: SP = the stack, which after the return address has a bit for each channel
ReleaseSound = $F0AE

;; Compares two numbers without a sign.
;; In: HL, DE = the numbers
;; Out: carry = set if HL is lower; zero = set if they are the same
;; Keeps: A, BC, DE, HL
Compare = $F0B9

;; Changes the sign of a number.
;; In: HL = the number
;; Out: HL = the opposite number
;; Keeps: A, F, BC, DE
Negate = $F0C5

;; Divides a byte.
;; In: L = the dividend; H = the divisor
;; Out: carry = set; A = the quotient; L = the remainder; or carry = clear if the divisor is 0
;; Changes: F, H
;; Keeps: BC, DE
Divide = $F0CF

.endscope

.scope CLibrary continued

;; Compares two strings with 0 at their ends.
;; In: SP = the stack, which after the return address has the addresses of the strings
;; Out: HL = 0 if they are the same, 1 if the first one is higher, or -1; zero = set for 0
CompareStrings = $F0F2

;; Compares two strings up to a number of characters.
;; In: DE, HL = the first and the second string; BC = the most characters; BC of the caller on the stack
;; Out: HL, F = as <CompareStrings>
CompareUpTo = $F102

;; Copies a string with 0 at its end.
;; In: SP = the stack, which after the return address has where it goes, the string
;; Out: HL = where it went
CopyString = $F12B

;; Copies a string up to a number of characters.
;; In: DE = where it goes; HL = the string; BC = the most characters; the result and BC of the caller on the stack
;; Out: HL = the result
CopyUpTo = $F13C

;; Ends <CopyUpTo>.
;; In: SP = the stack, with the result and BC of the caller
;; Out: HL = the result
EndCopy = $F14D

;; Counts the characters of a string.
;; In: SP = the stack, which after the return address has the address of the string, with 0 at its end
;; Out: HL = the number; zero = set for 0
GetLength = $F150

;; Compares two strings, but not more than a number of characters. Nothing calls it.
;; In: SP = the stack, which after the return address has the addresses of the strings, the number
;; Out: HL, F = as <CompareStrings>
ComparePart = $F169

;; Copies a string to the end of another one.
;; In: SP = the stack, which after the return address has the string to go on with, the string to copy
;; Out: HL = the first string
AppendString = $F17F

;; Notes the place in the program and on the stack, for <JumpToPlace>: C's `setjmp`.
;; In: SP = the stack, which after the return address has the address of 4 bytes for it
;; Out: HL = 0; zero = set. After <JumpToPlace> it returns again, with another number.
NotePlace = $F1A4

;; Goes back to where <NotePlace> was called: C's `longjmp`.
;; In: SP = the stack, which after the return address has the address of the 4 bytes, the number to give
;; Out: HL = the number; zero = set for 0
JumpToPlace = $F1B9

.endscope

.scope Doubles continued

;; Loads a number of 4 bytes, 3 of them for the number, into the first accumulator. Nothing calls it.
;; In: HL = its address
;; Keeps: BC
LoadFloat = $F1CF

;; Loads the double after the CALL into the second accumulator.
;; In: SP = the stack, with the address of the double; the program goes on after it
;; Keeps: BC
LoadSecondNext = $F1F4

;; Loads a double into the second accumulator.
;; In: HL = its address
;; Keeps: BC
LoadSecond = $F1FB

;; Loads the double after the CALL into the first accumulator.
;; In: SP = the stack, with the address of the double; the program goes on after it
;; Keeps: BC
LoadFirstNext = $F202

;; Loads a double into the first accumulator.
;; In: HL = its address
;; Keeps: BC
LoadFirst = $F209

;; Loads a double into an accumulator.
;; In: DE = its address; HL = the accumulator
;; Keeps: BC
Load = $F20D

;; Rounds the first accumulator, and stores it.
;; In: HL = the address for the double
;; Keeps: BC
Store = $F228

;; Rounds the first accumulator, and pushes it as a double.
;; Out: SP = the stack, with the 8 bytes
;; Keeps: BC
Push = $F24A

;; Pops a double into the second accumulator.
;; In: SP = the stack, with the return address and the 8 bytes
;; Keeps: BC
Pop = $F27B

;; Exchanges the accumulators.
;; Keeps: A, F, BC
Swap = $F2A6

;; Changes the sign of the first accumulator.
;; Keeps: BC, DE
Negate = $F2B5

;; Tells if the first accumulator isn't 0.
;; Out: HL, DE = 1 if it isn't, or 0; zero = set for 0
;; Keeps: BC
IsNotZero = $F2BD

;; Ends <Compare>: the first number is lower.
;; In: SP = the stack, with BC of the caller
;; Out: A = $FF; S = set; zero = clear
Lower = $F2CA

;; Ends <Compare>: the first number is higher.
;; In: SP = the stack, with BC of the caller
;; Out: A = 1; S = clear; zero = clear
Higher = $F2CE

;; Compares the accumulators.
;; Out: negative = set if the first one is lower; zero = set if they are the same
;; Keeps: BC
Compare = $F2D2

;; Subtracts the second accumulator from the first one.
;; Out: First = the difference; the second accumulator is changed
;; Keeps: BC
Subtract = $F308

;; Adds the second accumulator to the first one.
;; Out: First = the sum; the second accumulator is changed
;; Keeps: BC
Add = $F30F

;; Divides the first accumulator by the second one.
;; Out: First = the quotient, or the largest number if the divisor is 0
;; Keeps: BC
Divide = $F3E4

;; Multiplies the accumulators.
;; Out: First = the product
;; Keeps: BC
Multiply = $F4E4

;; Tells if the first accumulator is equal to the second one.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
IsEqual = $F583

;; Tells if the first accumulator isn't equal to the second one.
;; Out: HL, DE = 1 if it isn't, or 0; zero = set for 0
IsNotEqual = $F58C

;; Tells if the first accumulator is lower than the second one.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
IsLower = $F595

;; Tells if the first accumulator is lower than the second one, or equal to it.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
IsNotHigher = $F59E

;; Tells if the first accumulator is higher than the second one, or equal to it.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
IsNotLower = $F5AA

;; Tells if the first accumulator is higher than the second one.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
IsHigher = $F5B3

;; Makes a whole number without a sign a double.
;; In: HL = the number
;; Out: First = the number
;; Keeps: BC
FromUnsigned = $F5BF

;; Makes a whole number a double.
;; In: HL = the number, with a sign
;; Out: First = the number
;; Keeps: BC
FromInteger = $F5CB

;; Rounds the first accumulator to its 7 bytes. If exactly half of the last place is left, the number becomes an odd
;; one.
;; Keeps: BC
RoundFirst = $F60D

;; Moves the number in the first accumulator so that its first byte isn't 0, and sets the exponent.
;; In: SP = the stack, with BC of the caller
;; Out: First = the number, or what <SetZero>, <SetSmallest> or <SetLargest> give
Normalize = $F634

;; Makes the first accumulator 0.
;; In: SP = the stack, with BC of the caller
SetZero = $F64E

;; Clears the bytes that follow in an accumulator.
;; In: HL = the byte before them; B = how many; A = 0; BC of the caller on the stack
ClearRest = $F658

;; Goes on with <Normalize>: moves the number to the left, over bytes that are 0.
;; In: DE = the exponent's address; HL = the first byte that isn't 0; C = the new exponent; B = 8 less the number of
;;   bytes to move over; BC of the caller on the stack
MoveLeft = $F660

;; Goes on with <Normalize>: tests if the exponent is one that a double can have.
;; In: DE = the exponent's address; BC of the caller on the stack
TestExponent = $F680

;; Ends a routine that has pushed BC.
;; In: SP = the stack, with BC of the caller
PopBc = $F692

;; Goes on with <Normalize>: makes space for a carry.
;; In: DE = the exponent's address; C = the exponent; BC of the caller on the stack
MoveRight = $F694

;; Makes the size of the first accumulator the smallest one that isn't 0. The sign stays.
;; In: SP = the stack, with BC of the caller
SetSmallest = $F6AE

;; Makes the size of the first accumulator the largest one. The sign stays.
;; In: SP = the stack, with BC of the caller
SetLargest = $F6BF

;; Makes a long number a double. Nothing calls it.
;; In: LongPointer = the address of its 4 bytes
;; Out: First = the number
FromLong = $F6D7

;; Makes the whole part of the first accumulator a long number. From 2^32 on the result should be the largest or the
;; lowest number, but its bytes are in the wrong order. Others that are too large give the wrong sign. Nothing calls
;; it.
;; In: LongPointer = where the 4 bytes go
ToLong = $F71B

;; Makes the whole part of the first accumulator a number without a sign.
;; Out: HL = the number, or 65535 if it is too large
;; Keeps: BC
ToUnsigned = $F783

;; Makes the whole part of the first accumulator a number with a sign.
;; Out: HL = the number, or 32767 or -32768 from 65536 on. Others that are too large give the wrong sign
;; Keeps: BC
ToInteger = $F789

;; Makes the whole part of the first accumulator a number.
;; In: C = 0 for a number without a sign; BC of the caller on the stack
;; Out: HL = the number
ToWord = $F78C

;; Half of the last place for 1 to 17 digits of a number from 1 up to 10: 0.5, 0.05 and so on.
Halves = $F7DE

;; Makes a double text, with up to 15 digits. Below 0.1, but for 0, and from 1E15 on it gets an exponent.
;; In: SP = the stack, which after the return address has the double, where the text goes
;; Out: HL = the last byte of the text, 0
ToText = $F866

;; Divides 1 by the first accumulator.
;; Out: First = the result; the second accumulator has the number
;; Keeps: BC
Invert = $FA12

;; Multiplies the first accumulator by 10.
;; Out: First = the product
;; Keeps: BC
TimesTen = $FA1E

.endscope

.scope CLibrary continued

;; Makes a small letter a capital one.
;; In: SP = the stack, which after the return address has the character
;; Out: HL = the character
ToUpperCase = $FA58

;; Makes a capital letter a small one.
;; In: SP = the stack, which after the return address has the character
;; Out: HL = the character
ToLowerCase = $FA82

;; Tells if a character is a blank, a tab or a line feed.
;; In: SP = the stack, which after the return address has the character
;; Out: HL = 1 if it is, or 0
IsBlank = $FAAC

;; Combines the bits of two numbers with AND.
;; In: HL, DE = the numbers
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, DE
And = $FADC

;; Turns the bits of a number around.
;; In: HL = the number
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, DE
Invert = $FAE4

;; Goes to the address in HL, for a CALL.
;; In: HL = the address
CallHl = $FAEC

;; Begins a C function with space for its variables: the word after the CALL is their size, negative. The rest of the
;; function runs as a routine, and what follows is its end.
;; Out: SP = the stack for the rest of the function: a return address, the old stack pointer, the variables, BC, the
;;   caller's return address and the arguments
;; Keeps: BC
EnterWithLocals = $FAED

;; Divides two numbers with signs.
;; In: DE = the dividend; HL = the divisor
;; Out: HL = the quotient; zero = set for 0
;; Keeps: BC
Divide = $FB0A

;; Divides two numbers without signs.
;; In: DE = the dividend; HL = the divisor
;; Out: HL = the quotient; zero = set for 0
;; Keeps: BC
DivideUnsigned = $FB1D

;; Tells if two numbers are equal.
;; In: HL, DE = the numbers
;; Out: HL, DE = 1 or 0; zero = set for 0
;; Keeps: BC
IsEqual = $FB24

;; Gives 0 for false.
;; Out: HL, DE = 0; zero = set
;; Keeps: BC
GiveFalse = $FB29

;; Tells if two numbers aren't equal.
;; In: HL, DE = the numbers
;; Out: HL, DE = 1 or 0; zero = set for 0
;; Keeps: BC
IsNotEqual = $FB30

;; Gives 1 for true.
;; Out: HL, DE = 1; zero = clear
;; Keeps: BC
GiveTrue = $FB35

;; Tells if DE isn't lower than HL, as numbers with signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC
IsDeNotLower = $FB3D

;; Tells if HL isn't lower than DE, as numbers with signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC, DE
IsHlNotLower = $FB3E

;; Tells if DE is lower than HL, as numbers with signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC
IsDeLower = $FB54

;; Tells if HL is lower than DE, as numbers with signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC, DE
IsHlLower = $FB55

;; Gives the rest of a division of two numbers with signs. It has the sign of the dividend.
;; In: DE = the dividend; HL = the divisor
;; Out: HL = the rest; zero = set for 0
;; Keeps: BC
Remainder = $FB6A

;; Divides the sizes of two numbers with signs.
;; In: DE = the dividend; HL = the divisor
;; Out: DE = the quotient; HL = the rest; both without a sign
;; Keeps: BC
DivideSizes = $FB7B

;; Divides two numbers without signs.
;; In: DE = the dividend; HL = the divisor
;; Out: DE = the quotient; HL = the rest; zero = set if the rest is 0
;; Keeps: BC
DivideWords = $FB94

;; Multiplies two numbers.
;; In: HL, DE = the numbers
;; Out: HL = the low 16 bits of the product; zero = set for 0
;; Keeps: BC
Multiply = $FBBC

;; Changes the sign of a number.
;; In: HL = the number
;; Out: HL = the opposite number; zero = set for 0
;; Keeps: BC, DE
Negate = $FBD4

;; Tells if a number is 0: C's `!`.
;; In: HL = the number
;; Out: HL, DE = 1 or 0; zero = set for 0
;; Keeps: BC
IsZero = $FBDE

;; Combines the bits of two numbers with OR.
;; In: HL, DE = the numbers
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, DE
Or = $FBE6

;; Shifts a number with a sign to the right.
;; In: DE = the number; HL = how far, of which 5 bits count
;; Out: HL = the result; zero = set for 0
;; Keeps: BC
ShiftRight = $FBEE

;; Shifts a number to the left.
;; In: DE = the number; HL = how far, of which 5 bits count
;; Out: HL = the result; zero = set for 0
;; Keeps: BC
ShiftLeft = $FC08

;; Subtracts a number from another one.
;; In: DE = the number; HL = what is subtracted
;; Out: HL = the difference; zero = set for 0
;; Keeps: A, BC
Subtract = $FC18

;; Goes to one of several addresses by a number: C's `switch`. The table follows the CALL: the count of numbers, each
;; number with its address, and an address for all others.
;; In: HL = the number
;; Keeps: BC
Switch = $FC1D

;; Tells if DE isn't lower than HL, as numbers without signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC
IsDeNotBelow = $FC44

;; Tells if HL isn't lower than DE, as numbers without signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC, DE
IsHlNotBelow = $FC45

;; Tells if DE is lower than HL, as numbers without signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC
IsDeBelow = $FC4E

;; Tells if HL is lower than DE, as numbers without signs.
;; In: HL, DE = the numbers
;; Out: HL = 1 or 0; zero = set for 0
;; Keeps: BC, DE
IsHlBelow = $FC4F

;; Shifts a number without a sign to the right.
;; In: DE = the number; HL = how far, of which 5 bits count
;; Out: HL = the result; zero = set for 0
;; Keeps: BC
ShiftRightUnsigned = $FC57

;; Shifts a number to the right, with zeros from the left.
;; In: HL = the number; E = how far, not 0
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, D
ShiftRightBy = $FC5F

;; Combines the bits of two numbers with exclusive-or.
;; In: HL, DE = the numbers
;; Out: HL = the result; zero = set for 0
;; Keeps: BC, DE
Xor = $FC6C

;; Begins a routine with three arguments: copies them to <Arguments>, and lets the routine return to <TestResult>.
;; In: SP = the stack, with the return addresses of this routine and of its caller, and the arguments
;; Out: SP = the stack, with the address of <TestResult> and BC of the caller
TakeArguments = $FC74

;; Ends a routine that began with <TakeArguments>.
;; In: SP = the stack, with BC of the caller
;; Out: zero = set if HL is 0
TestResult = $FC88

;; Gets the word after the first one of a structure.
;; In: HL = the structure's address
;; Out: HL = the word; zero = set for 0
;; Keeps: BC, DE
GetSecondWord = $FC8C

;; Gets a word.
;; In: HL = its address
;; Out: HL = the word; zero = set for 0
;; Keeps: BC, DE
GetWord = $FC8E

.endscope

.scope Doubles continued

;; Reads a number from text. A sign, digits with a point and an exponent with a sign are possible.
;; In: SP = the stack, which after the return address has the address of the text
;; Out: First = the number. If the exponent is too large or small, only the digits count, without the sign.
;;   For the exponent -256 the digits are divided by the largest number.
FromText = $FC94

;; Gives the cosine of an angle.
;; In: SP = the stack, which after the return address has the angle in degrees, a double
;; Out: First = the cosine
Cosine = $FDB0

;; Gives the sine of an angle.
;; In: SP = the stack, which after the return address has the angle in degrees, a double
;; Out: First = the sine
Sine = $FDE2

.endscope

.scope CLibrary continued

;; Copies a long number to the one at <Doubles::LongPointer>.
;; In: HL = its address
;; Keeps: BC
LoadLong = $FF61

;; Copies the long number at <Doubles::LongPointer>.
;; In: HL = where it goes
;; Keeps: BC
StoreLong = $FF74

;; Takes a double off the stack.
;; In: SP = the stack, with the return address and the 8 bytes
;; Out: HL = the return address
;; Keeps: A, BC, DE
DropDouble = $FF87

;; Begins a C function without variables. The rest of the function runs as a routine, and what follows is its end.
;; Out: SP = the stack for the rest of the function: a return address, BC, HL, the caller's return address and the
;;   arguments, from the 8th byte on; zero = for the caller, set if HL is 0
;; Keeps: BC
Enter = $FF90

;; Starts LOGO: sets the stack under the <BDOS>, and calls the main program.
RunProgram = $FF9A

;; Ends the program with CP/M's function 0.
EndProgram = $FFA1

;; Calls the <BDOS>, for a result of 16 bits.
;; In: SP = the stack, which after the return address has the function, DE for it
;; Out: HL = the <BDOS>'s result; zero = set for 0
CallBdosForWord = $FFAA

;; Calls the <BDOS>.
;; In: SP = the stack, which after the return address has the function, DE for it
;; Out: HL = the <BDOS>'s result in A; zero = set for 0
CallBdos = $FFB2

;; Calls the <BDOS> for <CallBdos>.
;; In: Arguments = the function and DE
;; Out: HL = A of the <BDOS>; DE = HL of the <BDOS>
DoBdos = $FFB5

;; Calls the BIOS, for a result in A.
;; In: SP = the stack, which after the return address has the jump's number, BC and DE for it
;; Out: HL = the BIOS's result in A; zero = set for 0
CallBiosForByte = $FFC6

;; Calls the BIOS, for a result in HL.
;; In: SP = the stack, which after the return address has the jump's number, BC and DE for it
;; Out: HL = the BIOS's result; zero = set for 0
CallBiosForWord = $FFD0

;; Goes to one of the BIOS's jumps.
;; In: Arguments = the jump's number, BC and DE
;; Out: A, F, BC, DE, HL = the BIOS's
DoBios = $FFD3

;; Goes to LOGO's main program.
RunMain = $FFEB

.endscope

