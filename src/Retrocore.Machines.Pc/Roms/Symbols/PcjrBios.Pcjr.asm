; rom: $F0000-$FFFFF sha256=28ae7cb252c2df4668f22b41780eef185ee9b2eba6f18b679d080e2486e9a638
; gap: $F6000-$FDFFF
; data: $F0000-$F0042
; data: $F0369-$F036B
; data: $F0C4A-$F0D0A
; data: $F0D48-$F0DA4
; data: $F1069-$F10C5
; data: $F145C-$F1560
; data: $F16D6-$F16F9
; data: $F1983-$F1991
; data: $F1BA0-$F1BA4
; data: $F1BC9-$F1BDC
; data: $F1D85-$F1E31
; data: $F1F5C-$F1FFF
; data: $F257E-$F25BF
; data: $F2733-$F297F
; data: $F321C-$F337F
; data: $F38FE-$F38FF
; data: $F3A91-$F401F
; data: $F427A-$F427E
; data: $F43DA-$F45BC
; data: $F4FE5-$F5130
; data: $F525E-$F5293
; data: $F52AC-$F52D5
; data: $F52F3-$F5317
; data: $F5612-$F5645
; data: $F57FB-$F584C
; data: $F58C8-$F58D1
; data: $F5903-$F5922
; data: $F5A28-$F5A2B
; data: $F5E5C-$F5F5C
; data: $F5F71-$F5F74
; data: $F5FAD-$FE01A
; data: $FE056-$FE05A
; data: $FE05E-$FE45D
; data: $FE6EC-$FE6F1
; data: $FE729-$FE738
; data: $FE82B-$FE82D
; data: $FE97A-$FE986
; data: $FEBB3-$FEC58
; data: $FEF45-$FEF56
; data: $FEFB8-$FEFD1
; data: $FF05A-$FF064
; data: $FF0A4-$FF0E3
; data: $FF746-$FF750
; data: $FF83D-$FF840
; data: $FFA6E-$FFE6D
; data: $FFEA2-$FFEA4
; data: $FFEF3-$FFF22
; data: $FFFF5-$FFFFF
; port: BoardControl
; port: BoardModes
; port: BoardStatus
; port: DisketteControl
; port: DisketteState
; port: DisplayControl
; port: FactoryErrorHigh
; port: FactoryPort
; port: FactoryTickPort
; port: GamePort
; port: InterruptControl
; port: InterruptMask
; port: KeyboardData
; port: NmiMask
; port: PageRegister
; port: SoundChip
; port: Timer0
; port: Timer1
; port: Timer2
; port: TimerControl
; number: FactoryErrorLow
;; The names of the IBM PCjr's BIOS, $F0000-$FFFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8086

;; There is no such function.
;; Also: BAD_CMD (PCJR83)
ERROR_COMMAND = 1

;; In <FnFunction>: Fn and Echo, which prints each line too.
;; Also: ECHO (PCJR83)
FN_ECHO = 1

;; In <FnFunction>: Fn and Break.
;; Also: BREAK (PCJR83)
FN_BREAK_KEY = 2

;; In <FnState>: keys wait longer before they repeat.
;; Also: INIT_DELAY (PCJR83)
LONG_DELAY = 2

;; In <FnFunction>: Fn and Pause.
;; Also: PAUSE (PCJR83)
FN_PAUSE = 3

;; In <FnState>: keys repeat at half the rate.
HALF_RATE = 4

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; In <ShiftKeysDown>: Fn and Pause have stopped the machine until another key.
;; Also: HOLD_STATE (PCJR83)
PAUSED = 8

;; Goes to the next line.
LINE_FEED = 10

;; Goes to the line's start.
CARRIAGE_RETURN = 13

;; The segment of the stack that the startup uses.
;; Also: STACK (PCJR83)
STARTUP_STACK = 48

;; The segment of the BIOS's variables.
;; Also: DATA (PCJR83)
BIOS_DATA = 64

;; The segment of <PrintScreenState> and of the tests' variables.
;; Also: XXDATA (PCJR83)
TEST_DATA = 80

;; The segment of the diskette tests' variables. The names from <TestDrives> on are offsets in it.
;; Also: DKDATA (PCJR83)
DISKETTE_TEST_DATA = 96

;; The adapter or the drive didn't answer.
;; Also: TIME_OUT (PCJR83)
ERROR_TIME_OUT = 128

;; In <FnState>: Fn is on.
FN_FLAG = 128

;; In <ShiftState>: Ins has turned inserting on.
INSERT_ON = 128

;; In <MotorsOn>: the operation writes.
WRITING = 128

;; Start again without testing the memory.
WARM_START = 4660

;; Start again without testing the memory, and go to the ROM's tests.
START_TESTS = 17185

;; The segment of the display's memory.
COLOR_MEMORY = 47104

;; The segment that the ROMs are in.
;; Also: CODE (PCJR83)
BIOS_SEGMENT = 61440

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = 983040

;; The ticks until the next note.
NoteTicks = $00

;; In segment <TEST_DATA>: 1 while the screen is being printed, and $FF after an error.
;; Also: STATUS_BYTE (PCJR83)
PrintScreenState = $00

;; The first port of each serial port, a word each, or 0.
;; Also: RS232_BASE (PCJR83)
SerialPorts = $00

;; 0 when the man's next step to the right is his second, and 1 when it is his first.
StepRight = $00

;; The number of drives.
;; Also: NUM_DRIVE (PCJR83)
TestDrives = $00

;; The page that the cursor is on.
MenuPage = $01

;; 1 while a tune plays, and 2 when it is asked to stop.
MusicState = $01

;; 1 when the first side is done.
;; Also: DUAL (PCJR83)
SecondSide = $01

;; 1 when the man's next step to the left is his second.
StepLeft = $01

;; 1 when the second picture is the one that is being drawn, and the first shows.
DrawingPicture = $02

;; The cursor's column, and then its row.
MenuPlace = $02

;; Where the next note is.
NextNote = $02

;; The function of <DisketteServices>.
;; Also: OPERATION (PCJR83)
TestOperation = $02

;; $FF when Fn and Break have been pressed.
BreakHit = $03

;; The drive, from 0.
;; Also: DRIVE (PCJR83)
TestDrive = $03

;; What <TestSerialFormat> was called with: 0 for the port's own loop back.
SerialTestMode = $04

;; The track.
;; Also: TRACK (PCJR83)
TestTrack = $04

;; The tune's segment.
TuneSegment = $04

;; How many of the 64 interrupts were left when a test failed.
FailedVector = $05

;; The side.
;; Also: HEAD (PCJR83)
TestHead = $05

;; In segment <TEST_DATA>: the number of the next test, which counts down.
;; Also: MFG_TST (PCJR83)
TestNumber = $05

;; Where the man is in the second picture: his column, and then his row.
ManPlace = $06

;; Where the address of the tune's next piece is.
NextPiece = $06

;; The first sector.
;; Also: SECTOR (PCJR83)
TestSector = $06

;; The memory's size in kilobytes.
TestedMemory = $06

;; How many sectors.
;; Also: NUM_SECTOR (PCJR83)
TestSectors = $07

;; The segment of the memory that <TestMemoryCells> tests next.
CellSegment = $08

;; The next sector for <FormatTable>.
;; Also: SEC (PCJR83)
FormatSector = $08

;; 1 to have <FillAt> fill 8 dots across, and not 16.
NarrowBlock = $08

;; The vector of the interrupt that can't be masked, which the keyboard raises.
;; Also: NMI_PTR (PCJR83)
NmiVector = $08

;; <TickVector> as it was.
OldTickVector = $08

;; The first port of each printer, a word each, or 0. A serial printer has $02F8.
;; Also: PRINTER_BASE (PCJR83)
PrinterPorts = $08

;; 1 to have <FillAt> clear the block.
ClearBlock = $09

;; What <DisketteServices> formats a track with: a track, a side, a sector and a size for each of eight sectors.
;; Also: TK_HD_SC (PCJR83)
FormatTable = $09

;; Its offset.
CellOffset = $0A

;; 1 to have <FillAt> fill only the left half of each 8 dots.
HalfBlock = $0A

;; Its segment.
OldTickSegment = $0A

;; What is behind the man in the first picture: 40 by 32 dots.
Behind1 = $0B

;; What was in <BoardControl> before the tune.
OldBoardControl = $0C

;; <TickVector> as it was, and its segment.
SavedTickVector = $0C

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 2 and 3, the memory; 4 and 5, the display;
;; 6 and 7, the number of drives, less 1; 8, no DMA; 9 to 11, serial ports; 12, the joysticks; 13, a serial printer;
;; 14 and 15, printers.
;; Also: EQUIP_FLAG (PCJR83)
Equipment = $10

;; The factory's equipment gets each test's number here.
FactoryPort = $10

;; $FF while <TestMemoryCells> tests.
TestingCells = $10

;; The blocks of 128 bytes that are done of a kilobyte.
CellBlocks = $11

;; The high byte of an error goes to the factory's equipment here.
FactoryErrorHigh = $11

;; The kilobytes that are done.
CellKilobytes = $12

;; The low byte of an error goes to the factory's equipment here.
FactoryErrorLow = $12

;; Counts the errors in what the keyboard sends.
;; Also: KBD_ERR (PCJR83)
KeyboardErrors = $12

;; The factory's equipment gets a sign of life here.
FactoryTickPort = $13

;; The size of the first 64K or 128K of the memory in kilobytes, without the display's 16K. Memory above 128K is only in
;; <AllMemory>.
;; Also: MEMORY_SIZE (PCJR83)
MemorySize = $13

;; The vector of the interrupt that prints the screen.
;; Also: INT5_PTR (PCJR83)
PrintScreenVector = $14

;; The memory's size in kilobytes, with the display's.
;; Also: TRUE_MEM (PCJR83)
AllMemory = $15

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
;; Also: KB_FLAG (PCJR83)
ShiftState = $17

;; In segment <TEST_DATA>: not 0 after an error in the startup's tests.
;; Also: POST_ERR (PCJR83)
AnyErrors = $18

;; The lock keys that are down now, <PAUSED>, and how the keyboard sounds.
;; Also: KB_FLAG_1 (PCJR83)
ShiftKeysDown = $18

;; The character code typed so far with the Alt key and digits.
;; Also: ALT_INPUT (PCJR83)
KeypadCode = $19

;; What the modem has answered.
ModemReply = $19

;; Where the next key's code is taken from the buffer. The buffer is empty when this is <KeyBufferTail>.
;; Also: BUFFER_HEAD (PCJR83)
KeyBufferHead = $1A

;; Where the next key's code goes into the buffer.
;; Also: BUFFER_TAIL (PCJR83)
KeyBufferTail = $1C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code. <KeyBufferStart> can put the
;; buffer elsewhere.
;; Also: KB_BUFFER (PCJR83)
KeyBuffer = $1E

;; The controller's commands.
;; Also: INTA00 (PCJR83)
InterruptControl = $20

;; The vector of the timer's interrupt, the first of the interrupt controller's eight.
;; Also: INT_PTR (PCJR83)
TimerVector = $20

;; A 1 for each of the eight interrupts that is held off: bit 0, the timer; 1, the expansion bus; 3, the serial port;
;; 4, the modem; 5, the vertical retrace; 6, the diskette's watchdog.
;; Also: INTA01 (PCJR83)
InterruptMask = $21

;; In segment <TEST_DATA>: the address of <SendError>, for programs from a diskette.
;; Also: MFG_RTN (PCJR83)
FactoryReturn = $22

;; Where <RunTest> goes when one of all the tests fails: <FactoryReturn>, an offset and a segment. The startup puts
;; <SendError> there, and a program may put its own.
FailureExit = $22

;; The vector of the keyboard's second interrupt, which takes a PC's scan code.
KeyboardVector = $24

;; The lines that the test of the serial printer has printed.
PrintedLines = $26

;; The character that <DrawPrinterBar> writes.
PrintedCharacter = $28

;; The 512 bytes that a test has read.
;; Also: READ_BUF (PCJR83)
TestReadBuffer = $29

;; Bits 0 to 2 are 1 for a drive whose head has been to track 0 since the last reset.
;; Also: SEEK_STATUS (PCJR83)
DrivesAtHome = $3E

;; Bits 0 to 3 are 1 for a drive whose motor is on. Bit 7 is <WRITING>.
;; Also: MOTOR_STATUS (PCJR83)
MotorsOn = $3F

;; The vector of the display's services, and the first of those of the BIOS.
;; Also: VIDEO_INT (PCJR83)
DisplayVector = $40

;; The timer's ticks until the motors go off.
;; Also: MOTOR_COUNT (PCJR83)
MotorCount = $40

;; The counter whose end is the timer's interrupt.
;; Also: TIMER (PCJR83), TIMER0 (PCJR83)
Timer0 = $40

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DISKETTE_STATUS (PCJR83)
DisketteStatus = $41

;; The counter that times the keyboard's bits, and the time of a diskette's operation.
Timer1 = $41

;; Up to seven bytes of status from the diskette controller.
;; Also: NEC_STATUS (PCJR83)
ControllerStatus = $42

;; The counter for the speaker and the cassette.
Timer2 = $42

;; The counters' modes.
;; Also: TIM_CTL (PCJR83)
TimerControl = $43

;; The mode, 0 to 6 or 8 to $0A.
;; Also: CRT_MODE (PCJR83)
DisplayMode = $49

;; The characters in a line, a word.
;; Also: CRT_COLS (PCJR83)
Columns = $4A

;; The bytes of display memory that a page takes.
;; Also: CRT_LEN (PCJR83)
PageLength = $4C

;; The offset of the shown page in display memory.
;; Also: CRT_START (PCJR83)
PageStart = $4E

;; The cursor's place in each of eight pages, a word each: the column, then the row.
;; Also: CURSOR_POSN (PCJR83)
CursorPositions = $50

;; The vector of BASIC.
;; Also: BASIC_PTR (PCJR83)
BasicVector = $60

;; The cursor's last and first scan lines, in that order after function 1 of interrupt $10. <SetMode> leaves them the
;; other way around.
;; Also: CURSOR_MODE (PCJR83)
CursorShape = $60

;; The scan code that <KeyboardInterrupt> gets, where the PC has the keyboard's.
;; Also: PORT_A (PCJR83), KBPORT (PCJR83)
KeyboardData = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 2, the display's text modes; 3, the cassette's motor is off; 4,
;; the beeper and the cassette's motor are off; 5 and 6, what sounds: the beeper, the cassette, the expansion bus or
;; the sound chip.
;; Also: PORT_B (PCJR83)
BoardControl = $61

;; Bit 0, a key has come; 1, no modem; 2, no diskette adapter; 3, no memory expansion; 4, the cassette's input; 5,
;; counter 2's output; 6, the keyboard's data; 7, no keyboard cable.
;; Also: PORT_C (PCJR83)
BoardStatus = $62

;; The page that shows.
;; Also: ACTIVE_PAGE (PCJR83)
DisplayPage = $62

;; The 8255's control register.
;; Also: CMD_PORT (PCJR83)
BoardModes = $63

;; The port of the display's 6845, $3D4.
;; Also: ADDR_6845 (PCJR83)
CrtcPort = $63

;; What the video gate array's first mode register has.
;; Also: CRT_MODE_SET (PCJR83)
ModeRegister = $65

;; The border's color that <SetMode> or function 11 of interrupt $10 set last. Function 16 changes the gate array's
;; register 2, but not this.
;; Also: CRT_PALETTE (PCJR83)
ColorRegister = $66

;; The timer's count at the tape's last edge.
;; Also: EDGE_CNT (PCJR83)
EdgeTime = $67

;; The check of the tape's block so far.
;; Also: CRC_REG (PCJR83)
TapeCrc = $69

;; The tape's level when it was last read, in bit 4.
;; Also: LAST_VAL (PCJR83)
TapeLevel = $6B

;; Where interrupt $1B goes, which the BIOS makes for Fn and Break.
BreakVector = $6C

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
;; Also: TIMER_LOW (PCJR83)
Ticks = $6C

;; The high word of <Ticks>.
;; Also: TIMER_HIGH (PCJR83)
TicksHigh = $6E

;; 1 when midnight has passed since the time was last read or set.
;; Also: TIMER_OFL (PCJR83)
MidnightPassed = $70

;; The vector of the interrupt that a program may take for each tick.
;; Also: INT1C_PTR (PCJR83)
TickVector = $70

;; Bit 7 is 1 after Fn and Break.
;; Also: BIOS_BREAK (PCJR83)
BreakPressed = $71

;; <WARM_START> when Ctrl, Alt and Del restart the machine, or <START_TESTS> for the ROM's tests.
;; Also: RESET_FLAG (PCJR83)
RestartFlag = $72

;; The track that each of three drives' heads is at, a byte each.
;; Also: TRACK0 (PCJR83)
DriveTracks = $74

;; Where <ModeTables> is.
;; Also: PARM_PTR (PCJR83)
ModeTableVector = $74

;; Where the diskette drives' table is, like <DisketteTable>.
;; Also: DISK_POINTER (PCJR83)
DisketteTableVector = $78

;; How long to wait for each of four printers, a byte each.
;; Also: PRINT_TIM_OUT (PCJR83)
PrinterTimeouts = $78

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
;; Also: EXT_PTR (PCJR83)
FontVector = $7C

;; How long to wait for each of four serial ports, a byte each.
;; Also: RS232_TIM_OUT (PCJR83)
SerialTimeouts = $7C

;; Where the keys' buffer begins.
;; Also: BUFFER_START (PCJR83)
KeyBufferStart = $80

;; Where it ends.
;; Also: BUFFER_END (PCJR83)
KeyBufferEnd = $82

;; The bit of the last interrupt that nothing expected, or $FF when no hardware made it.
;; Also: INTR_FLAG (PCJR83)
LastInterrupt = $84

;; The scan code of the key that repeats.
;; Also: CUR_CHAR (PCJR83)
RepeatingKey = $85

;; Bits 0 to 3 are the times that the held key has to come before it repeats. Bits 4 to 7 are how far Ctrl, Alt and
;; the arrow keys have moved the picture.
;; Also: VAR_DELAY (PCJR83)
RepeatDelay = $86

;; What the last key that was pressed with Fn does: <FN_ECHO> and those after it, or a key's code.
;; Also: CUR_FUNC (PCJR83)
FnFunction = $87

;; How the Fn key stands, and how the keys repeat: <FN_FLAG> and those after it.
;; Also: KB_FLAG_2 (PCJR83)
FnState = $88

;; The value of the 6845's register 2: where the picture is in the line.
;; Also: HORZ_POS (PCJR83)
PictureColumn = $89

;; What was last written to <PageRegister>.
;; Also: PAGDAT (PCJR83)
PageRegisterValue = $8A

;; Bit 7 lets the keyboard's interrupt through; 6, tests its receiver with an infrared signal; 5, counter 1 counts
;; counter 0's ends. Reading the port forgets a key that has come.
;; Also: NMI_PORT (PCJR83)
NmiMask = $A0

;; The sound chip, an SN76496N.
SoundChip = $C0

;; The adapter's register: bit 0, the drive's motor; 5, the watchdog may interrupt; 6, its strobe; 7, no reset.
;; Also: NEC_CTL (PCJR83)
DisketteControl = $F2

;; The diskette controller's status: bit 5, it moves bytes; 6, it has a byte to give; 7, it is ready for a byte.
;; Also: NEC_STAT (PCJR83)
DisketteState = $F4

;; The diskette controller's data.
;; Also: NEC_DATA (PCJR83)
DisketteData = $F5

;; Where the shapes of characters 0 to 127 are, for the graphics modes.
;; Also: CSET_PTR (PCJR83)
LowFontVector = $0110

;; In segment <TEST_DATA>: the address of a ROM's first instruction, an offset and then a segment.
;; Also: IO_ROM_INIT (PCJR83)
RomEntry = $0114

;; In segment <TEST_DATA>: the segment of <RomEntry>.
;; Also: IO_ROM_SEG (PCJR83)
RomEntrySegment = $0116

;; The vector of the interrupt with the keyboard's scan code, which makes it a PC's.
;; Also: KEY62_PTR (PCJR83)
KeyboardMapVector = $0120

;; Where <OtherDeviceKeys> is.
;; Also: EXST (PCJR83)
OtherKeysVector = $0124

;; Where <Behind1> is from: the column and the row.
Behind1Place = $015F

;; What is behind the man in the second picture.
Behind2 = $0161

;; The vectors of the interrupts of the ROM's tests.
TestVectors = $0200

;; The joysticks: the sticks in bits 0 to 3, and the buttons in 4 to 7.
GamePort = $0201

;; The 512 bytes that a test writes.
;; Also: WRITE_BUF (PCJR83)
TestWriteBuffer = $0229

;; Where <Behind2> is from.
Behind2Place = $02B5

;; A word for each of 86 scan codes: where its key is in the picture, or 0 once it is done.
KeyPlaces = $02B7

;; The line that Enter has read from the picture.
TypedLine = $0363

;; The picture of the man with a key's block in front of him.
ManWithKey = $0386

;; The display's gate array: the number of a register, and then its value. Reading it makes the next byte a number,
;; and gives the status: bit 0, the picture shows; 1, the light pen's trigger; 2, the light pen's switch; 3, the
;; vertical retrace; 4, the video data.
;; Also: VGA_CTL (PCJR83)
DisplayControl = $03DA

;; Which 16K of the memory the display shows, in bits 0 to 2, and which the processor sees at <COLOR_MEMORY>, in bits
;; 3 to 5; 6 and 7, how the display goes through it.
;; Also: PAGREG (PCJR83)
PageRegister = $03DF

;; What the test was called with.
;; Also: REQUEST_IN (PCJR83)
TestRequest = $0429

;; 1 when the machine has a diskette drive.
;; Also: DK_EXISTED (PCJR83)
DriveExists = $042A

;; Which of a test's rounds this is.
;; Also: DK_FLAG (PCJR83)
TestPass = $042B

;; The rounds that are left with tracks and sectors at random.
;; Also: RAN_NUM (PCJR83)
RandomRounds = $042C

;; The last of the numbers at random.
;; Also: SEED (PCJR83)
RandomSeed = $042E

;; The timer's count after the first read.
;; Also: TIM_1 (PCJR83)
SpeedTimer1 = $0432

;; The BIOS's ticks then.
;; Also: TIM_L_1 (PCJR83)
SpeedTicks1 = $0434

;; The timer's count after the second read, the other way around.
;; Also: TIM_2 (PCJR83)
SpeedTimer2 = $0436

;; The BIOS's ticks then.
;; Also: TIM_L_2 (PCJR83)
SpeedTicks2 = $0438

;; The part of a tick, times 42.
;; Also: FRACT_H (PCJR83)
SpeedFractionHigh = $043A

;; Its low word.
;; Also: FRACT_L (PCJR83)
SpeedFraction = $043C

;; The part of a tick in units of a tenth of a millisecond.
;; Also: PART_CYCLE (PCJR83)
SpeedPart = $043E

;; The whole ticks in the same units.
;; Also: WHOLE_CYCLE (PCJR83)
SpeedWhole = $0440

;; How many half ticks are to be added.
;; Also: HALF_CYCLE (PCJR83)
SpeedHalves = $0442

;; 1 after an error.
;; Also: DK_ER_OCCURED (PCJR83)
DisketteTestFailed = $0444

;; The error's letter.
;; Also: DK_ER_L1 (PCJR83)
DisketteTestLetter = $0445

;; The error's code.
;; Also: DK_ER_L2 (PCJR83)
DisketteTestCode = $0446

;; What <DisketteServices> answered.
;; Also: ER_STATUS_BYTE (PCJR83)
DisketteTestStatus = $0447

;; 1 while the man is at the top, between two keys.
ManAway = $04C6

;; 1 when all of the keys have been done.
AllDone = $04C7

;; 1 in the second picture.
OnKeyboard = $04C8

;; 1 when the arrow keys move the man, and not the cursor.
ManWalks = $04C9

;; The color of the typed line.
TextColor = $04CA

;; The other shift keys' bytes are 1 when they have been down. This is Fn's.
FnSeen = $04CB

;; 1 to start again, and 2 to end.
Ending = $04CC

;; The I.
Letter1 = $04CD

;; The B.
Letter2 = $04CE

;; The M.
Letter3 = $04CF

;; The blank after the M.
Letter4 = $04D0

;; The P.
Letter5 = $04D1

;; The C.
Letter6 = $04D2

;; Caps Lock has been down.
CapsLockSeen = $04D3

;; Alt has been down.
AltSeen = $04D4

;; Ctrl has been down.
CtrlSeen = $04D5

;; The left Shift has been down.
LeftShiftSeen = $04D6

;; The right Shift has been down.
RightShiftSeen = $04D7

;; 1 when the man has taken the piece that opens the first picture's box.
BoxOpen = $04D8

;; Num Lock has been down.
NumLockSeen = $04D9

;; Scroll Lock has been down.
ScrollLockSeen = $04DA

;; <FontVector> as it was.
OldFontOffset = $04DB

;; Its segment.
OldFontSegment = $04DD

;; 1 for a keyboard with the PC's 83 keys.
PcKeyboard = $04DF

;; $FF when the Adventure is a test.
TestMode = $04E0

;; $B3 when the man has been at the first picture's hidden place.
SecretBegun = $04E1

;; <BreakVector> as it was.
OldBreakVector = $04E2

;; Its segment.
OldBreakSegment = $04E4

;; The man from the front, 40 by 32 dots with 2 bits for a dot. The rest are as large.
Man = $04E6

;; His first step to the right.
ManRight1 = $0626

;; His second step to the right.
ManRight2 = $0766

;; His first step to the left.
ManLeft1 = $08A6

;; His second step to the left.
ManLeft2 = $09E6

;; Where a diskette's first sector goes, in segment 0.
;; Also: BOOT_LOCN (PCJR83)
BootSector = $7C00

;; IBM's part number and copyright.
Copyright = $F0000

;; Where the first tests go when their subroutines return. There is no stack in RAM yet, so SP points here, and each
;; `RET` takes the next word.
;; Also: Z1 (PCJR83)
TestReturns = $F001B

;; What follows the memory's size on the screen.
;; Also: F3B (PCJR83)
KilobytesText = $F0025

;; Where <Beep> returns to in <ShowError>, a word for each beep: two that go on there, and a third, for errors $05xx in
;; the service's modes, that stops, as there may be no memory for a stack.
;; Also: EX_0 (PCJR83)
PowerOnErrorExits = $F0028

;; Where <SetUpFactoryPort> returns to in <SendError>, as there may be no memory for a stack.
;; Also: EX1 (PCJR83)
FactoryErrorExit = $F002E

;; What the screen shows before an error's letter.
;; Also: ERROR_ERR (PCJR83)
ErrorText = $F0030

;; What the screen shows after <ErrorText> for the memory. The letters of the other parts follow.
;; Also: MEM_ERR (PCJR83)
MemoryErrorLetter = $F0035

;; The keyboard's letter.
;; Also: KEY_ERR (PCJR83)
KeyboardErrorLetter = $F0036

;; The cassette's letter.
;; Also: CASS_ERR (PCJR83)
CassetteErrorLetter = $F0037

;; The serial port's letter.
;; Also: COM1_ERR (PCJR83)
SerialPortErrorLetter = $F0038

;; The modem's letter.
;; Also: COM2_ERR (PCJR83)
ModemErrorLetter = $F0039

;; The ROM's letter.
;; Also: ROM_ERR (PCJR83)
RomErrorLetter = $F003A

;; A cartridge's letter.
;; Also: CART_ERR (PCJR83)
CartridgeErrorLetter = $F003B

;; The diskette's letter.
;; Also: DISK_ERR (PCJR83)
DisketteErrorLetter = $F003C

;; The ports that a printer may be at.
;; Also: F4 (PCJR83)
PrinterPortTable = $F003D

;; What the interrupt controller's mask is ANDed with to let the interrupt of a serial port through: 4 for the modem's,
;; then 3 for the other's. It is also the end of <PrinterPortTable>.
;; Also: F4E (PCJR83), IMASKS (PCJR83)
PrinterPortTableEnd = $F0041

;; Starts the machine: the interrupts, the sound and the video off, and then the tests. A test writes its number to
;; <FactoryPort> before it begins, for the factory's equipment.
;; Also: RESET (PCJR83), START (PCJR83)
Reset = $F0043

;; Test 1: the 8088's flags, conditional jumps and registers. After an error, $0001 goes to the factory's ports and the
;; machine stops.
TestProcessor = $F006D

;; Test 2: the 8255's ports A and B hold any byte. The error is $0002.
TestBoardPorts = $F00CA

;; Tests 4 and 5: the sums of the ROM's two halves, of 32K, and the memory. <RomSum> and <TestMemory> return here
;; through <TestReturns>, as there is no memory to trust yet. The errors are $0003 and $0004 for the ROM's halves.
TestRoms = $F0134

;; Sets up the stack, the interrupts' vectors and the first of the BIOS's variables. A vector without a service goes to
;; <UnexpectedInterrupt>.
SetUpVectors = $F01C2

;; Tests the interrupt controller: its mask holds 0 and $FF, and no interrupt comes while all are masked. The error is
;; $07xx, where xx tells the interrupts that came.
TestInterruptController = $F0260

.scope TestInterruptController

;; Also: HOT1 (PCJR83)
WaitForInterrupt = $F0289

;; Also: GERROR (PCJR83)
ControllerError = $F0293

.endscope


;; Tests the timer's three counters: that each bit goes on and off, that counter 0's output can clock counter 1, that
;; counter 0 interrupts, and that counter 2's output changes. The errors are $0800 to $0806.
;; Also: END_TESTG (PCJR83)
TestTimers = $F0298

.scope TestTimers

;; Also: TIMER1_NZ (PCJR83)
CheckTimer1 = $F02C2

;; Also: TIMER0_INTR (PCJR83)
WaitForTick = $F02D2

;; Also: WAIT_INTR_LOOP (PCJR83)
NextLook = $F02E0

;; Also: RESET_INTRS (PCJR83)
HaveTick = $F02ED

;; Also: TIME_1 (PCJR83)
CheckTimer1Bits = $F030D

;; Also: TIMER2_INIT (PCJR83)
CheckTimer2 = $F031C

;; Also: REINIT_T2 (PCJR83)
CheckOutput = $F0336

;; Also: TIMER_ERROR (PCJR83)
ShowTimerError = $F0362

.endscope


;; What holds the counts of timers 0, 1 and 2, in <TimerControl>.
;; Also: LATCHES (PCJR83)
LatchCommands = $F0369

;; Reads a counter until each of its 16 bits has been 1, and then until each has been 0.
;; In: AH = the counter, 0 to 2
;; Out: carry = set if a bit stays the same
;; Also: BITS_ON_OFF (PCJR83)
CheckCounterBits = $F036C

.scope CheckCounterBits

;; Also: OUTER_LOOP (PCJR83)
NextPass = $F037E

;; Also: INNER_LOOP (PCJR83)
NextRound = $F0381

;; Also: TST_BITS (PCJR83)
NextRead = $F0385

;; Also: SECOND (PCJR83)
Zeros = $F039E

;; Also: TST_CMP (PCJR83)
Check = $F03A5

;; Also: CHK_END (PCJR83)
PassDone = $F03AE

.endscope


;; Tests the display's circuits: the vertical retrace, how many lines it shows, the time between two retraces, its
;; interrupt, and each of the four dots of a color. The error is $09xx.
;; Also: POD13_END (PCJR83)
TestDisplay = $F03B7

;; Sets up the keyboard. A key's bits come by the interrupt that
;; can't be masked. Until the tests are over, <SaveScanCode> only keeps the scan code.
SetUpKeyboard = $F04C0

;; Finds the size of the memory, up to 640K, and tests it, or after a warm start clears it. The screen counts the
;; kilobytes. The error is $0Axx to $0Cxx for the first 128K, as $04xx to $06xx before, and $1yxx for the segment $y000
;; above it, up to $7000. The comparison has a sign, so segments $8000 and $9000 give $0Axx to $0Cxx too.
TestAllMemory = $F0503

;; Shows a size on the screen's row 20, unless this is a warm start.
;; In: AX = the kilobytes
;; Also: Q35 (PCJR83)
ShowMemorySize = $F05BC

;; What <TestAllMemory> does about bad memory: it shows the error and stops.
;; In: CX = the bits that are wrong, AH = 2 for the even bytes, 1 for the odd ones and 3 for both. The segment is on the
;; stack, or for most of the first 128K the kilobytes so far.
;; Also: Q39 (PCJR83)
MemoryFailed = $F0603

;; Tests the keyboard: no key has come by itself, and what the timer sends over the keyboard's cable's input arrives.
;; The errors are $2000 for bits that weren't a key's, $22xx for a stuck key, and $2101 to $2103 for the circuits.
;; Also: Q43 (PCJR83)
TestKeyboard = $F0640

;; Tests the cassette's circuits: what counter 2 sends out has to come back with the right time between its edges. For
;; the factory and the service it also tests that the motor's relay moves. The errors are $2300, and $23FF for the
;; relay.
TestCassette = $F0703

;; Tests the serial port, and the modem if there is one. The errors are $23xx and $24xx.
;; Also: T13_END (PCJR83)
TestSerialPorts = $F0779

.scope TestSerialPorts

;; Also: TM (PCJR83)
TestModem = $F0796

.endscope


;; Looks for ROMs from $C0000 to $EFFFF, every 2K: a cartridge's or an adapter's starts with $AA55. Each is checked and
;; started by <StartRom>. The error is $25xx.
StartCartridges = $F07E0

.scope StartCartridges

;; Also: ROM_SCAN_1 (PCJR83)
NextRom = $F07EA

;; Also: NEXT_ROM (PCJR83)
Skip = $F07FC

;; Also: ARE_WE_DONE (PCJR83)
IsLast = $F0800

.endscope


;; Sets up the last of the variables, beeps once, or twice after an error, and waits for Enter then. It finds the
;; printers and the serial ports.
;; Also: F15 (PCJR83)
FinishStart = $F08A3

.scope FinishStart

;; Also: ERR_WAIT (PCJR83)
WaitForEnter = $F08D0

.endscope


;; Finds the modem and gives it and the serial port their numbers, finds a printer on the serial port, and starts from a
;; diskette, a cartridge or Cassette BASIC. With 0 in the high four bits of <GamePort>, which has the tests go round in
;; the factory, or 2, the service's mode, it starts the tests again instead, and with 1, or with <RestartFlag> $4321, it
;; goes to the tests in the ROM.
FindSerialPorts = $F0900

;; Tells about a test that failed. In the factory's modes the error goes to <SendError>. Before the display is tested it
;; is beeps, two, or three in the service's mode for $05xx. Later the screen shows ERROR and a letter, or in the
;; service's modes the error's number. It stops then, but for an error of $20xx and more outside those modes.
;; In: BX = the error, SI = the offset of its letter in <MemoryErrorLetter>
;; Also: E_MSG (PCJR83)
ShowError = $F09BC

.scope ShowError

;; Also: EM_O (PCJR83)
NextLetter = $F09E7

;; Also: EM_1 (PCJR83)
FindBlank = $F09F2

;; Also: EM_2 (PCJR83)
GoOn = $F0A1B

;; Also: SERV_OUT (PCJR83)
ShowNumber = $F0A29

;; Also: BEEPS (PCJR83)
CountBeeps = $F0A38

;; Also: EB (PCJR83)
NextBeep = $F0A42

.endscope


;; Sends an error to the factory's equipment, by ports $11 and $12, and then by the serial port, after <TestNumber>.
;; Then it stops.
;; In: BX = the error
;; Also: MFG_OUT (PCJR83)
SendError = $F0A61

;; The rest of <SendError>, which <SetUpFactoryPort> returns to.
;; In: DX = the serial port's data port
;; Also: M01 (PCJR83)
SendErrorBytes = $F0A84

;; Stops the machine: no diskette motor, no interrupts.
;; Also: TOTLTPO (PCJR83)
Stop = $F0ABB

;; Checks that the bits of an 8250's registers that are always 0 are 0, and clears its status.
;; In: DX = its first port
;; Out: carry = set if one isn't, BL = 2 for the interrupt enable register, 3 for the interrupt identification, 4 for
;; the modem control and 5 for the line status, DX = its first port when all are
;; Also: I8250 (PCJR83)
CheckSerialZeros = $F0AC4

;; Sets a bit in an 8250's status, and waits for the interrupt that it makes.
;; In: AH = the bit, BH = the interrupt's identification: 0 modem status, 2 ready to send, 4 a byte has come, 6 line
;; status, BL = 1 to read the status again, which ends the interrupt, or 0, CX = the status register's distance from the
;; interrupt identification register, DX = the port of the status register
;; Out: AL = $FF if that interrupt didn't come, else the last register read
;; Keeps: AH, BX, CX, SI, DI, DS
;; Also: ICT (PCJR83)
TestSerialInterrupt = $F0AF8

;; Interrupt $19: starts the first sector of a diskette. Without a diskette drive, or after an error, interrupt $18
;; starts a cartridge or Cassette BASIC. Another machine code program may call this too.
;; Also: BOOT_STRAP (PCJR83)
BootServices = $F0B1B

;; Tests up to 32K words of memory, and leaves it full of zeros. After a warm start it only writes the zeros. Each
;; byte's data lines are tested with all 256 values in the first byte, and then every word with $AAAA, $5555, $00FF,
;; $FF00 and 0, up and down.
;; In: CX = the words, ES = the segment
;; Out: zero = clear if a word was wrong, CX = its wrong bits, AH = 1 for its high byte, 2 for the low one and 3 for
;; both. After an error in the test of the first byte, CH is the value that was written, not wrong bits, and AH is 3, or
;; 2 for the value 0.
;; Keeps: ES
;; Also: PODSTG (PCJR83)
TestMemory = $F0B59

.scope TestMemory

;; Also: PY (PCJR83)
ValueKept = $F0B8A

;; Also: PX (PCJR83)
NextWord = $F0BB9

.endscope


;; Shows IBM's logo and a bar of the 16 colors below it.
;; Keeps: AX, BX, CX, DX, BP, DS
;; Also: PUT_LOGO (PCJR83)
ShowLogo = $F0C21

.scope ShowLogo

;; Also: AGAIN (PCJR83)
NextColor = $F0C35

.endscope


;; IBM's logo for <ShowText>: the length and one more, the blank and the block that the counts below give in turn, and
;; then a row's counts of blanks and of blocks, up to -5. -4 ends it.
;; Also: LOGO (PCJR83)
LogoText = $F0C4A

;; The colors' bar for <ShowText>, a block two columns wide and five rows high in one color.
;; Also: COLOR (PCJR83)
ColorBar = $F0CDD

;; The routines of interrupt $10's functions 0 to 16.
;; Also: M0010 (PCJR83)
DisplayFunctions = $F0CE9

;; Interrupt $10: the display's services. Another function does nothing. BX, CX and DX are kept too, except by functions
;; 3, 4, 15 and, for the page registers, 5, which give something back in them. BP is kept except by 6 and 7 in text, by
;; 8 in graphics, and by 14 when it scrolls text.
;; In: AH = the function: 0 to set a mode, 1 the cursor's shape, 2 its place, 3 to read its place, 4 to read the light
;; pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write characters, 10 to write
;; them without their colors, 11 to set a color, 12 to write a dot, 13 to read one, 14 to write to a terminal, 15 to
;; read the mode, 16 to set the palette
;; Keeps: SI, DI, DS, ES
;; Also: VIDEO_IO (PCJR83)
DisplayServices = $F0D0B

;; The bytes that a page takes, for each mode.
;; Also: M0050 (PCJR83)
PageLengths = $F0D48

;; The characters in a line, for each mode.
;; Also: M0060 (PCJR83)
ColumnCounts = $F0D5E

;; The video gate array's registers 0 to 3 for each mode: the first mode register, the mask of the colors, the border
;; and the second mode register.
;; Also: M0070 (PCJR83)
ArrayModes = $F0D69

;; The first registers of the palette for two colors: white on black, and black on white.
;; Also: M0072 (PCJR83)
TwoColorPalettes = $F0D95

;; The palette for four colors: black, green, red and brown.
;; Also: M0074 (PCJR83)
GreenPalette = $F0D9D

;; The other palette for four colors: black, cyan, magenta and white.
;; Also: M0075 (PCJR83)
CyanPalette = $F0DA1

;; Function 0: sets the display's mode, and clears its memory. Another mode, or one that needs 128K on a machine without
;; it, becomes mode 0.
;; In: AL = the mode, 0 to 6 or 8 to 10; with bit 7 set, the memory isn't cleared
;; Also: SET_MODE (PCJR83)
SetMode = $F0DA5

;; The end of interrupt $10's functions.
;; Also: VIDEO_RETURN (PCJR83)
ReturnFromDisplay = $F0F70

;; Interrupt 2, which can't be masked: the keyboard has begun to send a key. It takes the key's bits from the keyboard's
;; input by the time, and gives the scan code to interrupt $48. Each bit is a pair of halves: a 1 is high and then low.
;; There are 8 bits, the lowest first, and one that makes the number of ones odd. A key that comes wrong is dropped,
;; with a beep.
;; Out: AL = the scan code for interrupt $48
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
;; Also: KBDNMI (PCJR83)
KeyboardBits = $F0F78

;; Waits for the time of the next half of a bit, and takes 5 reads of it.
;; In: DX = the time from the last one, in the timer's counts, DI = the last one's time
;; Out: AL = $80 if it is high, else 0, BL = one more if it is, DI = this one's time
;; Keeps: BH, DX, SI
ReadHalfBit = $F1031

;; The keys that mean another with Fn: B, Q, E, P, S, N, the arrows, minus and equals.
;; Also: KB0 (PCJR83)
FnKeys = $F1069

;; What <FnKeys> mean: Break, Pause, the echo to the printer, Print Screen, Scroll Lock, Num Lock, Home, End, Page Up,
;; Page Down, and the keypad's minus and plus. The first two and the echo are <FN_BREAK_KEY>, <FN_PAUSE> and <FN_ECHO>.
;; Also: KB1 (PCJR83)
FnScanCodes = $F1075

;; The keypad's scan codes for the keys 1 to 9 and 0, with Num Lock.
;; Also: NUM_CODES (PCJR83)
NumLockScanCodes = $F1081

;; Four scan codes for each of two things that the PC does with more than one key: Ctrl and Print Screen, and Ctrl and
;; Scroll Lock, down and up.
;; Also: SCAN (PCJR83)
KeySequences = $F108B

;; The keys that mean another with Alt: slash, apostrophe, the period, and the brackets.
;; Also: ALT_TABLE (PCJR83)
AltKeys = $F1093

;; What <AltKeys> mean: backslash, the grave accent, the asterisk of Print Screen, and then backslash and the grave
;; accent with Shift.
;; Also: NEW_ALT (PCJR83)
AltScanCodes62 = $F1098

;; The keys of another device than the keyboard, which come with scan codes from 86 on: the length, and then the PC's
;; scan code for each, a word. Interrupt $49's vector tells where the table is.
;; Also: EXTAB (PCJR83)
OtherDeviceKeys = $F109D

;; Interrupt $48: makes a scan code of the 62 keys into those of the PC's 83, and gives each to interrupt 9. Fn makes
;; the digits into F1 to F10, and others into the keys that this keyboard hasn't got. <FnState> has how far a Fn key has
;; come: down, up before its other key, or locked by Fn with Shift and Esc.
;; In: AL = the scan code, with bit 7 set for a key that went up
;; Also: KEY62_INT (PCJR83)
TranslateKey = $F10C6

.scope TranslateKey

;; Also: KBX0 (PCJR83)
Wanted = $F10D3

;; Also: KBX1 (PCJR83)
NotInTable = $F1102

;; Also: KBX2 (PCJR83)
StoreCode = $F1108

;; Also: KBX3 (PCJR83)
HaveRoom = $F1135

;; Also: KBX4 (PCJR83)
HaveCode = $F113C

;; Also: KBO_1 (PCJR83)
CheckNumLock = $F1143

;; Also: KBO_2 (PCJR83)
ToInterrupt9 = $F1158

;; Also: KBO_3 (PCJR83)
CheckPrintScreen = $F115B

;; Also: CONT_INT (PCJR83)
Send = $F125C

;; Also: RET_INT (PCJR83)
ReturnNow = $F1260

;; Also: GENERATE (PCJR83)
NextInSequence = $F12E2

;; Also: HOLD (PCJR83)
WaitForKey = $F12F9

;; Also: PRTSC (PCJR83)
PrintTheScreen = $F1301

.endscope


;; Decides whether a scan code goes on, as the keyboard sends a held key over and over: the PC's waits half a second
;; first, and the program may ask for a longer wait, half the speed or no repeats.
;; In: AL = the scan code, AH = the same
;; Out: carry = set to drop it
;; Keeps: BX, CX, DX, SI, DI, DS, ES
;; Also: TPM (PCJR83)
CheckRepeat = $F131E

.scope CheckRepeat

;; Also: TP (PCJR83)
ReturnPassed = $F1338

.endscope


;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES
;; Also: DDS (PCJR83)
SetDataSegment = $F138B

;; Interrupt $1A: the time, and the sound's source.
;; In: AH = 0 to read the time, 1 to set it, $80 to choose what the speaker sounds, CX = the ticks' high word, DX =
;; their low one, AL = the source: 0, counter 2; 1, the cassette; 2, the cartridges' own; 3, the sound chip
;; Out: AL = 1 if 24 hours have gone by since the time was last read, else 0, CX = the high word, DX = the low one, by
;; function 0
;; Also: TIME_OF_DAY (PCJR83)
TimeServices = $F1393

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>, 3 to set the repeats, 4
;; to set the clicks, AL = for function 3, 0 for normal repeats, 1 for a longer wait, 2 for half the speed, 3 for both,
;; 4 for none, and for function 4, 1 for clicks and 0 for none
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key, AL =
;; <ShiftState> for function 2
;; Keeps: BX, DS
;; Also: KEYBOARD_IO (PCJR83)
KeyboardServices = $F13DD

.scope KeyboardServices

;; Also: RET_INT16 (PCJR83)
Return = $F144C

.endscope


;; Moves a pointer into the keyboard's buffer on by a key.
;; In: BX = the pointer
;; Out: BX = the next one
;; Also: K4 (PCJR83)
AdvanceKeyPointer = $F144F

;; The scan codes of the shift and lock keys: Ins, Caps Lock, Num Lock, Scroll Lock, Alt, Ctrl, left Shift and right
;; Shift.
;; Also: K6 (PCJR83)
ShiftKeys = $F145C

;; The bits of <ShiftKeys> in <ShiftState> and <ShiftKeysDown>.
;; Also: K7 (PCJR83)
ShiftBits = $F1464

;; What the keys with scan codes 1 to 58 are with Ctrl, or $FF for nothing.
;; Also: K8 (PCJR83)
CtrlCharacters = $F146C

;; What the keys from scan code 59 on give with Ctrl in place of a character: F1 to F10, Num Lock, Scroll Lock, and then
;; the keypad.
;; Also: K9 (PCJR83)
CtrlScanCodes = $F14A6

;; What the keys with scan codes 1 to 58 are without Shift.
;; Also: K10 (PCJR83)
LowerCharacters = $F14BF

;; What the keys with scan codes 1 to 58 are with Shift.
;; Also: K11 (PCJR83)
UpperCharacters = $F14F9

;; What F1 to F10 give with Shift.
;; Also: K12 (PCJR83)
ShiftScanCodes = $F1533

;; What F1 to F10 give with Alt.
;; Also: K13 (PCJR83)
AltScanCodes = $F153D

;; What the keypad's keys are with Num Lock, from scan code 71 on.
;; Also: K14 (PCJR83)
KeypadCharacters = $F1547

;; What the keypad's keys give without Num Lock.
;; Also: K15 (PCJR83)
KeypadScanCodes = $F1554

;; Interrupt 9: takes a scan code of the PC's 83 keys, with bit 7 set for a key that went up, and puts what it means
;; into the keyboard's buffer, or changes the shift state. <TranslateKey> calls it, and so may another device's program.
;; Ctrl, Alt and Del start the machine again, and with Ins they start the tests. Ctrl, Alt and the left or the right
;; arrow move the picture, and with Caps Lock they turn the clicks on or off.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
;; Also: KB_INT (PCJR83)
KeyboardInterrupt = $F1561

;; The keypad's scan codes for the digits 0 to 9, for a character's code with Alt. The letters follow.
;; Also: K30 (PCJR83)
KeypadDigits = $F16D6

;; The scan codes of the letters, in the keyboard's order.
LetterKeys = $F16E0

;; The rest of <KeyboardInterrupt> for a key other than the space bar while Alt is down.
;; In: AL = the scan code, AH = the same, ES = the ROM's segment
AltCharacter = $F16FA

;; The part of <KeyboardInterrupt> for a key without Alt.
;; Also: K38 (PCJR83)
OtherKeys = $F1749

;; Reads how far the picture was moved: the upper half of <RepeatDelay>.
;; Out: AL = the places to the left, or less than 0 to the right
;; Also: GET_POS (PCJR83)
ReadPicturePlace = $F186E

;; Keeps how far the picture was moved.
;; In: AL = the places
;; Also: PUT_POS (PCJR83)
WritePicturePlace = $F187A

;; The timer's interrupt in the factory's tests: a sign of life. It writes 0 to <FactoryTickPort>, and moves the sound's
;; output.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MFG_TICK (PCJR83)
FactoryTick = $F188D

;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Also: XPC_BYTE (PCJR83)
PrintByte = $F18A9

;; Shows a hexadecimal digit.
;; In: AL = 0 to 15
;; Also: XLAT_PR (PCJR83)
PrintDigit = $F18B4

;; Shows a character on the page that shows.
;; In: AL = the character
;; Keeps: BX, CX, DX, SI, DI, DS, ES
;; Also: PRT_HEX (PCJR83)
PrintCharacter = $F18BA

;; The part of <PrinterServices> for a machine without a parallel printer: the last serial port is the printer. It
;; answers as a parallel printer would.
;; In: AH = 0 to print a character, 1 to set the printer up, 2 to read its status, AL = the character, CH = the high
;; byte of <Equipment>
;; Out: AH = the printer's status
;; Also: REPRINT (PCJR83), B1_A (PCJR83)
PrintToSerial = $F18C3

;; Makes a serial port's status into a printer's error.
;; In: AH = the line's status
;; Out: DH = 8 for an error of the line, 9 after a time out, else 0
;; Keeps: AX, BX, CX, DL
;; Also: FAKE (PCJR83)
TranslateError = $F1925

;; Interrupt 9 when Cassette BASIC starts, until its first key. Esc starts the Keyboard Adventure in the ROM. Ctrl and
;; Esc type what loads a program from the cassette. Any other scan code, also Ctrl's when it goes up, puts the usual
;; interrupt back.
;; In: AL = the key's scan code
;; Also: NEW_INT_9 (PCJR83)
FirstKey = $F1937

.scope FirstKey

;; Also: CTRL_KEY (PCJR83)
CtrlDown = $F1945

;; Also: ESC_KEY (PCJR83)
EscDown = $F194B

;; Also: T_LOOP (PCJR83)
NextCharacter = $F1966

;; Also: ESC_ONLY (PCJR83)
Adventure = $F197B

.endscope


;; What Ctrl and Esc type.
;; Also: CAS_LOAD (PCJR83)
LoadCommand = $F1983

;; Function 14: writes a character on the page that shows, as a terminal does, and moves on. Backspace, line feed,
;; carriage return and bell do what they say. It scrolls at the end of the screen.
;; In: AL = the character, BL = its color, in the graphics modes
;; Also: WRITE_TTY (PCJR83)
WriteTerminal = $F1992

;; Sounds short beeps, with a rest after each and a longer one after the last.
;; In: DL = how many
;; Keeps: BX, DH, SI, DI, BP, DS, ES
;; Also: ERR_BEEP (PCJR83)
ErrorBeeps = $F1A0C

;; Moves the cursor.
;; In: BH = the page, DH = the row, DL = the column
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: SET_CURSOR (PCJR83)
SetCursorPlace = $F1A21

;; Interrupt $82: shows a text with instructions about its place and its colors. The text's first byte is its length and
;; one more. Then come its characters, and then the instructions, a byte each:
;;
;; - 0: goes past a character. 1 to 80: writes the next character that many times.
;; - 81 to 160, and 209 to 249: goes to the next row, and as many columns to the right as the number less 121.
;; - 161 to 208: takes a color from the characters, and writes the one after it as many times as the number less 161.
;; - -1: writes all of the characters once. -2: begins with the first character again.
;; - -3: goes down as many rows as the next byte less 40. -5: goes to the next row's start, and begins with the first
;;   character again.
;; - -4: ends the text. -6: another text follows.
;;
;; Between characters that are written once, 13 goes to the next row's start, 10 goes down a row, 11 does too and goes
;; right by the next byte, and 12 begins another text a byte later. The characters are taken from the start when they
;; run out.
;; In: BP = the text, in the caller's code segment, DH = the row, with bit 5 for a beep at the end, which bit 7 makes a
;; long one, bit 6 for characters without instructions, and bit 7 to begin with the color BL, DL = the column, with bit
;; 7 to wait for a key at the end, BL = the color
;; Out: DH = the row, DL = the column
;; Also: PRNT3 (PCJR83)
ShowText = $F1A2A

;; Interrupt $81: finds a place for a text after what is on the pages, from the last page down. When a page has no more
;; room for it, that page shows a star, and the page before it shows.
;; In: AL = the text's columns
;; Out: DH = the row, DL = the column
;; Also: LOCATEI (PCJR83)
FindPlace = $F1B63

;; The star of <FindPlace>, for <ShowText>.
StarText = $F1BA0

;; Interrupt $89: tests the joysticks.
;; In: AH = 0 to show their picture, 1 to show it with the letter that starts function $45, $45 or $FF to read them
;; once, $36 to show how they move and which buttons are down, or $37 to show it as <TestStickKeys> does
;; Out: DX = the error, two characters, when AH isn't 0, 1 or another number
;; Also: JOYSTICK (PCJR83)
TestJoysticks = $F1BA5

;; The longest and the shortest time that is no error in <TestJoysticks>, function $36.
AnyLimits = $F1BC9

;; The same for functions $45 and $FF, a pair for each of the four axes. The limits rise from axis to axis, as for
;; a plug that has another resistance for each.
CenterLimits = $F1BCD

;; What <TestJoysticks> does for each function.
;; In: AH = the function, BX = 0, or $5A for function $37
RunJoystickTest = $F1BDD

;; Shows the picture of a joystick where there is room.
ShowJoystick = $F1CE6

;; Has Ctrl and Break been pressed?
;; Out: zero = clear if so
LookForBreak = $F1CF0

;; Measures how long one of a joystick's axes takes.
;; In: AH = the axis's bit in <GamePort>
;; Out: CX = the time, 0 to $36B, AL = $FF if it never ends
ReadAxis = $F1CFD

;; Makes an axis's time into one of 13 places.
;; In: CX = the time
;; Out: AL = the place, 0 to 12
;; Keeps: BX, CX, DX, SI, DI, BP
FindThirteenth = $F1D22

;; Clears the window of a joystick's place.
;; In: DL = 20 or more for the right window
;; Keeps: AX, BX, CX, DX, BP
ClearStickWindow = $F1D38

;; Notes whether an axis's time is right, in four bits that go into BX from the top: 1 for no end, 4 for too long, 2 for
;; more than the limit and 8 for less than the lower one.
;; In: AL = $FF for no end, CX = the time, SI = the limits, BX = the bits of the axes before it
;; Out: BX = the bits
AddAxisError = $F1D59

;; A row of blocks for the four buttons, and the top and the bottom of the two windows, for <ShowText>.
StickScreenText = $F1D85

;; A row of the two windows.
StickRowText = $F1DBD

;; The mark of a joystick's place.
StickPlaceText = $F1DCA

;; A button.
ButtonText = $F1DCD

;; The picture of a joystick.
JoystickText = $F1DD6

;; The end of <JoystickText>, after its 12.
JoystickTail = $F1DEC

;; The E that comes with the picture for function 1: the letter that starts function $45.
JoystickLetter = $F1DFA

;; The scan codes that stand for a joystick and its buttons in <TestStickKeys>. $01 is Esc, the last but one; any other
;; key is taken as the byte after the last.
StickKeys = $F1E09

;; What each of <StickKeys> does: 1 is up, 2 left, 4 right, 8 down, $10 and $20 the two buttons, and $40 the left
;; joystick.
StickKeyBits = $F1E1D

;; The part of <TestJoysticks> for function $37. The keys move the marks: a device in a joystick's place may send scan
;; codes instead. A mark goes back to the middle when its key hasn't come again for a while. Break ends it.
TestStickKeys = $F1E32

;; The mark of a joystick's place: five rows of five blocks.
StickMoveText = $F1F5C

;; Fills the first 8K, and its last byte makes the sum of the ROM's first half right.
StartupFill = $F1F68

;; Starts the Keyboard Adventure. Nothing comes back from here, but a restart of the machine.
StartAdventure = $F2000

;; The test of the PCjr's own keyboard. It ends when Fn and Break have been pressed.
TestKeyboard62 = $F2003

;; The test of a keyboard with the PC's 83 keys. It ends as <TestKeyboard62> does.
TestKeyboard83 = $F2006

;; <PlayTune> for programs in other segments.
PlayTuneFar = $F2009

;; What some interrupts do while the Adventure runs.
IgnoreInterrupt = $F200D

;; The part of <TestKeyboard62> that sets it up.
ShowKeyboard62 = $F200E

;; The part of <TestKeyboard83> that sets it up.
ShowKeyboard83 = $F2022

;; The first picture: a box, a man, and a small piece at the left edge, which opens the box from above and below. The
;; arrow keys move the man. In the box he falls to the second picture, <ShowKeyboard>. The display's 32K hold two
;; pictures of 16K: the one that shows and the one that is being drawn.
FirstPicture = $F2036

;; Moves the man by an arrow key, if there is room. In the first picture the box is in his way, and in both the
;; picture's edges.
;; In: AH = the key's scan code, DX = his row and column
;; Out: DX = his new row and column, for an arrow key
MoveMan = $F2274

;; Moves the man down.
;; In: CX = the rows, DX = his row and column, less a row
;; Out: DX = his row and column, CX = 0
WalkDown = $F2485

;; Sounds the speaker.
;; In: BX = the length, in waves, CX = the length of half a wave
MakeSound = $F24A1

;; Writes a character at the cursor on both pictures, as <WriteTerminal> does, which leaves the cursor after it.
;; In: AL = the character, DX = the cursor's place
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
PrintOnBoth = $F24BB

;; Clears both pictures, and starts with the man at the upper left.
;; Out: DX = $0101
ClearPictures = $F24EE

;; Clears the 16K that the CPU sees.
;; Keeps: BX, SI, BP, ES
ClearPicture = $F2518

;; Makes the five pictures of the man from the ROM's three: each row gets 16 dots more, and the ones to the left are
;; mirrored.
BuildMen = $F2529

;; Characters 128 to 132 while the first picture shows: a line above, a line at the left, both, their corner, and the
;; piece.
AdventureFont = $F257E

;; Where the box's lines above and below are, and how long: the column and the row, and then the length.
BoxLines = $F25A6

;; The same for the box's sides.
BoxSides = $F25AE

;; Keeps what is at a place of the picture that is being drawn, 40 by 32 dots.
;; In: DX = the row and the column
;; Keeps: DX, DS, ES
SaveBackground = $F25C0

;; Puts back what was where the man is in the picture that is being drawn.
;; Keeps: DX, DS, ES
RestoreBackground = $F2603

;; Draws the man in the picture that is being drawn, and shows it.
;; In: DX = the row and the column, ES:BP = the man, which is <ManWithKey>, <Man> or one of those after it
;; Keeps: DX, DS, ES
DrawMan = $F2648

;; Shows the picture that was being drawn, and lets the CPU draw in the other.
;; Keeps: CX, DX, SI, DI, BP, DS, ES
SwapPictures = $F267F

;; Copies 40 by 32 dots. In the display's memory the odd lines are 8K after the even ones.
;; In: DS:BP = the source, ES:BX = the destination, SI = $0200 when the destination is the display, else 0, DI = $0200
;; when the source is, else 0, AX = 1 to combine them by an or, else 0
CopyBlock = $F26A4

;; The bytes in a row of the picture, which is four lines, in each half of the display memory: the even lines and the
;; odd ones. The word here is right too, as the byte after it is 0.
BytesInRow = $F2733

;; The man from the front, and two steps to the right: 24 by 32 dots each, with 2 bits for a dot.
ManPictures = $F2734

;; Shows the keyboard, and does what the keys say until <Ending> is 2.
ShowKeyboard = $F2980

;; Does what a key says, and moves the man to it if it is the first time. The function keys play tunes and change the
;; colors. F7 does all of the keys at once. When all are done, F8 lets the arrow keys move the man.
;; In: AX = the key as <KeyboardServices> gives it
HandleKey = $F2BEC

;; Finds whether all of the keys have been pressed.
;; Out: AllDone = 1 if they have, CX = the first scan code that hasn't, or 84
;; Keeps: DX
CheckAllDone = $F319D

;; Moves the mark below the typed line to the cursor, and to the line's start after its end.
;; Keeps: SI, DI, BP, DS, ES
MoveMark = $F31C6

;; The interrupt of Fn and Break in the Adventure.
;; Out: BreakHit = $FF
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
BreakHandler = $F31F8

;; Has the tune stop at the next tick.
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
StopTune = $F3206

;; Where each of the PCjr's keys is in the picture, by the PC's scan code: the row in the high byte, and the column. It
;; is 0 for a scan code that no key has.
KeyPlaces62 = $F321C

;; The same for the PC's keyboard.
KeyPlaces83 = $F32C8

;; Takes the man from the top down to a key, with the falling tune, and back up with the rising one. The key's block is
;; filled then.
;; In: AX = the key's place
JumpToKey = $F3380

;; Has the man walk along the space bar, which fills behind him.
RollSpaceBar = $F3411

;; Makes the picture of the man with a key's block in front of him.
BuildManWithKey = $F346D

;; Takes the man up to the top.
;; In: DX = his place
;; Out: DX = his place
ClimbUp = $F3483

;; Fills a key's block in what is kept from behind the man, or in the man's picture.
;; In: ES:BX = the picture, of 40 by 32 dots, AX = the key's place, for the widths of the PC's keys
;; Keeps: AX, DX, SI, DI, BP, DS, ES
FillBlock = $F3498

;; Fills the space bar where the man has just been, and once that has its length clears its other end, so that it comes
;; along behind him.
;; In: DL = his column, DH = his row
FillBehind = $F3526

;; Fills or clears a key's block in one of the pictures.
;; In: BX = the picture's segment, DH = the row, DL = the column
;; Keeps: DX, SI, DI, BP, DS, ES
FillAt = $F3635

;; Draws the frame around the keyboard in both pictures.
DrawFrame = $F36C3

;; Draws one of the frame's lines across.
;; In: DS:BX = where it starts
DrawAcross = $F3772

;; Draws one of the frame's lines down.
;; In: DS:BX = where it starts, on an even line
DrawDownwards = $F378B

;; Fills all of the keys that haven't been pressed, for F7.
;; Keeps: DX
DoAllKeys = $F37C1

;; Fills the rest of Enter in what is behind the man, and in the picture.
;; In: AX = its place
;; Keeps: DX
FillEnter = $F38AE

;; Fills the second half of a wide key in what is behind the man.
;; In: AX = its place
FillWide = $F38ED

;; Starts a tune, which goes on by the timer's ticks. If one is playing, it does nothing.
;; In: BX = the tune, in the caller's data segment
;; Out: DS = CS, if it starts the tune
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES
PlayTune = $F3900

;; Interrupt $1C while a tune plays: counts the note's ticks, and plays the next. The interrupt that was there comes
;; after it. A tune is made of these bytes:
;;
;; - A note: bits 6 and 7 are the voice, and 0 to 5 the pitch, in half tones from 1, the A of 110 Hz, or 0 for silence.
;;   A byte after it with all of bits 2 to 5 set and the same voice is its loudness in bits 0 and 1: 0 is the loudest,
;;   and without one it is between 1 and 2.
;; - 1 to 56: how many ticks the notes before it last.
;; - 58, and the ticks: the next piece begins then. The words before the tune are the addresses of its pieces, the last
;;   one first.
;; - 57 or 59: the end.
;;
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
MusicTick = $F3971

;; The low four bits of each pitch's divisor, two to a byte, the first in bits 4 to 7.
PitchLows = $F3A91

;; The high six bits of each pitch's divisor.
PitchHighs = $F3AB1

;; The rest of <FirstTune>: three times the same again, and then the end.
FirstTunePieces = $F3AF0

;; The tune of F1, and of the falls.
FirstTune = $F3AF8

;; Silence, and the end.
RestAndEnd = $F3BA5

;; What follows <RiseTune>.
RisePiece = $F3BA7

;; A scale up, for the man's way back to the top.
RiseTune = $F3BA9

;; Silence, and the end.
EndOfRise = $F3BEF

;; What follows <DropTune>.
DropPiece = $F3BF1

;; A scale down, for the man's way to a key.
DropTune = $F3BF3

;; Silence, and the end.
EndOfDrop = $F3C39

;; The rest of <SecondTune>: the same once more, and then the end.
SecondTunePieces = $F3C3B

;; The tune of F2.
SecondTune = $F3C3F

;; Silence, and the end.
EndOfSecondTune = $F3D16

;; Makes the sum of these 8K 0.
AdventureChecksum = $F3FFF

;; Where interrupts $80 to $8F go. The startup puts its own <FindPlace>, <ShowText> and <TestJoysticks> in for $81, $82
;; and $89.
TestVectorTable = $F4000

;; What the interrupts do that have no test here.
IgnoreTestInterrupt = $F4020

;; Interrupt $80: shows the pictures of the tests, with the letters and digits that start them. The space bar and other
;; keys go from one to the next, and Enter runs a test. An asterisk goes on to the page before, and the omega at the end
;; to the first again. The memory's test runs while the menu waits.
TestMenu = $F4021

;; Interrupt $83: moves the menu's cursor to the next letter or digit. Blanks and commas are none.
;; Out: AL = the letter
MoveMenuCursor = $F40AB

;; Runs a test, or all of them. It calls each of the 64 interrupts from $85 on with the letter, until one knows it.
;; In: AH = the test's letter or digit, or $FF for all
;; Out: AL = the letter
RunTest = $F40FF

;; Points DS at the tests' variables.
;; Out: DS = <TEST_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES, SS, SP, flags
SetTestData = $F41C4

;; Clears the pages, and has each test show its picture. With the factory's plug in the joysticks' port it runs them all
;; instead.
;; The tests get 0 in AH, or 1 when the service's plug is there.
;; Out: DS = <BIOS_DATA>
ShowTests = $F41CC

;; Writes a byte as two digits.
;; In: AL = the byte, BL = the color, in the graphics modes
;; Keeps: BX, DX
WriteHex = $F423F

;; Writes a digit.
;; In: AL = the digit, 0 to 15
;; Keeps: BX, CX, DX
WriteDigit = $F424A

;; Writes a character on the page that shows, as a terminal does.
;; In: AL = the character
;; Keeps: BX, CX, DX
WriteInMenu = $F4250

;; Clears the first page.
;; Keeps: AX, BX, CX, DX, SI, BP, DS, ES
ClearFirstPage = $F4259

;; Points DS at the diskette tests' variables.
;; Out: DS = <DISKETTE_TEST_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES, SS, SP, flags
SetDisketteData = $F4272

;; What <ShowKilobytes> shows after the number.
KilobytesDone = $F427A

;; Interrupt $1C while the menu waits: tests 128 bytes of the memory and leaves in them what was there. The number of
;; kilobytes that are done is on the menu's first page.
TestMemoryCells = $F427F

;; Shows how much memory <TestMemoryCells> has tested.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
ShowKilobytes = $F433E

;; Puts a character into display memory.
;; In: AL = the character, ES:DI = its place
;; Out: DI = the next place
;; Keeps: AX, BX, CX, DX, SI, BP, DS, ES
PutCharacter = $F4380

;; Shows that a byte of the memory has failed, and stops the machine: an X, or for the service half of ES, 0 or 1 for an
;; even or an odd address, and 01. That was to be the bits that differ, in DL, but DX has the joysticks' port by then.
;; ES isn't the byte's segment, which was in DS.
;; In: BX = the byte's offset
ShowCellError = $F4386

;; Puts a byte into display memory as two digits.
;; In: AL = the byte, ES:DI = the place
;; Out: DI = the next place
PutHex = $F43C5

;; Puts a digit into display memory.
;; In: AL = the digit, 0 to 15, ES:DI = the place
;; Out: DI = the next place
PutDigit = $F43D0

;; What <MeasureSpeed> multiplies a part of a tick by.
SpeedFactor = $F43DA

;; A tick of the BIOS, in units of a tenth of a millisecond.
TickLength = $F43DC

;; Half of a tick.
HalfTickLength = $F43DE

;; What the product with <SpeedFactor> is divided by. A count of the timer is 0.42 microseconds, so this gives tenths of
;; a millisecond.
SpeedDivisor = $F43E0

;; The turns of the diskette that <MeasureSpeed> measures, about.
TwoTurns = $F43E2

;; The letters of the errors, by the bit of <DisketteTestStatus> from bit 7 down, and then those for $60, $03 and $09.
DisketteErrorLetters = $F43E4

;; A diskette drive in the menu, for <ShowText>.
DrivePicture = $F43EF

;; What follows it when there is no drive.
NoDriveText = $F441A

;; What follows it when there is one drive.
OneDriveText = $F4423

;; What follows it when there are two.
TwoDrivesText = $F442C

;; What follows it when there are three.
ThreeDrivesText = $F443B

;; A drive with a diskette before it.
OpenDrivePicture = $F4450

;; The drive's light, which blinks while the test runs.
DriveLight = $F449F

;; A diskette.
DiskettePicture = $F44A2

;; A diskette with a crack across its corner, as the test destroys what is on it.
BrokenPicture1 = $F44D5

;; The same, with the corner broken off.
BrokenPicture2 = $F450B

;; Three arrows up.
ArrowPicture = $F454B

;; One arrow up.
ArrowText = $F4559

;; Clears <DiskettePicture>.
ClearDiskette = $F455C

;; Clears what is left of it.
ClearRest = $F4592

;; Clears the question mark of <AskForLetters>.
ClearQuestion = $F45A6

;; What <AskForLetters> asks.
LettersQuestion = $F45A9

;; What the answer must be: a diskette that <TestDiskettes> writes on loses what it has.
WantedLetters = $F45B8

;; Interrupt $87: tests the diskette drives with a diskette that it formats.
;; In: AH = 0 or 1 to show the picture, '1' to '3' for a drive, with instructions, or $FF for all of the drives
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
TestDiskettes = $F45BD

;; Clears the page, and shows the drive.
ClearForInstructions = $F475B

;; Has the cursor show.
;; Keeps: BX, DX, SI, DI, BP, DS, ES
ShowTestCursor = $F476C

;; Has the cursor not show.
;; Keeps: BX, DX, SI, DI, BP, DS, ES
HideTestCursor = $F4774

;; Shows the drive with a diskette before it.
ShowOpenDrive = $F477C

;; Has the four letters of <WantedLetters> and Enter typed, so that a diskette isn't lost by mistake. It asks until they
;; are right, or until Fn and Break.
AskForLetters = $F4785

;; Shows how the diskette goes into the drive, and waits until <WantedLetters> have been typed.
ShowInstructions = $F47BD

;; Sets the variables of the tests as they are at the start of a drive.
ResetDisketteTest = $F4893

;; Sets the drive that the test's digit names, or the first for all.
ChooseDrive = $F48E1

;; Does <TestOperation> on a drive.
;; In: BX = the buffer
;; Out: carry = set after an error, with its letter and its code
CallDiskette = $F491A

;; Fills in <FormatTable> for a track.
;; Keeps: AH, BX, DX, SI, BP, DS, ES
MakeFormatTable = $F493F

;; Formats both sides of a diskette with 40 tracks.
;; Out: carry = set after an error, or after Fn and Break
FormatDiskette = $F4960

;; Reads a sector.
;; Out: carry = set after an error
ReadTestSector = $F49A0

;; Writes a sector, with each word 1 more than the last time.
;; Out: carry = set after an error
WriteTestSector = $F49AC

;; Verifies a sector.
;; Out: carry = set after an error
VerifyTestSector = $F49C7

;; Resets the diskette controller.
;; Out: carry = set after an error
ResetDrives = $F49D3

;; Writes seven sectors at random, reads them and compares.
;; Out: carry = set after an error
TestAtRandom = $F49DC

;; Takes a track and a sector at random.
ChooseSector = $F4A18

;; Makes the next number at random.
;; In: BX = the limit
;; Out: DX = a number from 0 to less than the limit
NextRandom = $F4A31

;; Measures how fast the diskette turns. Reading sector 9, which no track of this diskette has, takes until the index
;; hole has come by twice. The time between the ends of two such reads is two turns, and a bit.
;; Out: carry = set for a drive that is too fast or too slow three times, or when a read ends in another way
MeasureSpeed = $F4A44

;; Reads the timer, and the ticks.
;; Out: AX = the timer's count, CX = the low word of <Ticks>
;; Keeps: BX, DX, SI, DI, BP, DS, ES
ReadTimer = $F4AEB

;; Waits until the timer has counted as far as it still had to go.
;; In: AX = the count
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
WaitForZero = $F4B09

;; Computes how long a turn has taken.
;; Out: AX = the time in tenths of a millisecond
ComputeSpeed = $F4B22

;; Finds the letter for <DisketteTestStatus>, and keeps the error.
;; Out: carry = set
SaveDisketteError = $F4B78

;; Interrupt $88: tests the display. '4' shows the modes, one after the other, '8' does it with those that need 128K,
;; and '5' tests the light pen.
;; In: AH = 0 or 1 to show the picture, '4', '5' or '8' for a test, or $FF for the characters and the memory's pages
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
TestDisplayModes = $F4BC4

;; Finds the color that the display shows.
;; Out: AH = the color, in bits 0 to 2: blue, green and red
;; Keeps: BX, DX, SI, DI, BP, DS, ES
ReadShownColor = $F4EC9

;; The end of <TestDisplayModes> without an error.
DisplayTestPassed = $F4EF5

;; The end of <TestDisplayModes> after Fn and Break.
DisplayTestStopped = $F4EFC

;; Shows all of the characters, in text of 40 columns.
ShowCharacters = $F4F07

;; Shows a text 25 times.
;; In: BP = the text
;; Out: DH = the row, DL = the column
ShowRows = $F4F42

;; Waits for a key.
;; Out: carry = set after Fn and Break
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
WaitForTester = $F4F4C

;; Writes a character at the cursor, and moves on.
;; In: AL = the character, BL = its color, BH = the page
;; Out: DH = the row, DL = the column
;; Keeps: AX, BX, CX, SI, DI, BP, DS, ES
WriteAndMove = $F4F6B

;; Fills rows of the screen with characters.
;; In: AL = the last character of the first row, less 1, BP = the heading, CL = the last column, CH = 0 for one color,
;; else 1, DH = the heading's row, DL = its column
ShowColumns = $F4F80

;; Shows blocks of a graphics mode's colors.
;; In: BP = the heading, AX = the text of a block, BL = the first color, BH = the times that a block is written, CX =
;; the pairs of blocks, DX = the first place, DI = what to add to get to the next block of a pair, SI = what to add to
;; get to the next pair
ShowGraphicsColors = $F4FB0

;; Makes the border light gray.
ColorBorderGray = $F4FD0

;; Sets the border's color.
;; In: BH = the color
ColorBorder = $F4FD2

;; Sets a display mode, without a cursor.
;; In: AL = the mode
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
SetTestMode = $F4FD8

;; A television in the menu, for <ShowText>, with the digits of its tests.
DisplayPicture = $F4FE5

;; What follows it without the memory expansion: a plain 8 over the blinking one.
NoExpansionText = $F5027

;; The colors of the first screen's second to fifth televisions: bright, blinking, black and reversed.
TelevisionColors = $F5031

;; The numbers below the five televisions.
TelevisionNumbersText = $F5035

;; A bar of a color, two columns by five rows, around its letter in the middle row.
ColorRowText = $F5050

;; The heading of the characters.
AsciiText = $F505F

;; Nothing to show, but a wait for a key.
WaitText = $F506A

;; The heading of the text with 80 columns.
Text80Heading = $F506C

;; The heading of the text with 40 columns.
Text40Heading = $F5077

;; A row of a block, in the modes with 320 by 200 dots and 4 colors.
WideBlock = $F5082

;; The headings of the graphics modes, with the rows to go down below them.
Mode4Heading = $F5087

;; The one for mode 5.
Mode5Heading = $F509D

;; A block of mode 9.
Block9 = $F50B3

;; The one for mode 9.
Mode9Heading = $F50B8

;; The one for mode 6.
Mode6Heading = $F50CF

;; A row of dots for mode 6.
GrayRow = $F50E0

;; A row of white for mode 6.
WhiteRow = $F50E5

;; A block of mode $0A.
BlockA = $F50EA

;; The one for mode $0A.
ModeAHeading = $F50EF

;; A block of mode 8.
Block8 = $F5103

;; The one for mode 8.
Mode8Heading = $F5108

;; A row of the light pen's screen.
PenBackground = $F5121

;; The corner where the light pen begins again.
PenCorner = $F5126

;; A row of lines for the text's first screen.
TextBackground = $F512C

;; Interrupt $8A: tests the sound chip and the speaker.
;; In: AH = 0 or 1 to show the picture, or '9' for the test
;; Out: carry = set for a test, with DH = 0, or DX = $3F20 and BX = $FFFF after Fn and Break
TestSound = $F5131

;; Raises a tone from the lowest pitch, or lets a voice fade from its loudest.
;; In: BX = the last value: bits 12 to 15 are the register, 8, $0A or $0C for a tone, or an attenuator's less 8. Bits 0
;; to 3 are the value's low bits, bits 4 to 9 a tone's other six, and bit 10 is 1 to turn the voice to its loudest
;; first. CX = how long a step lasts
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
PlaySweep = $F51F2

;; A speaker in the menu, for <ShowText>, with the test's digit.
SoundPicture = $F525E

;; What shows while the modem's test runs.
TestingModemText = $F5285

;; Interrupt $8C: tests the internal modem. Its commands are in the technical reference.
;; In: AH = 0 or 1 to show the picture, 'G' or $FF for the test
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
TestInternalModem = $F5294

;; Sends a command to the modem, up to its carriage return.
;; In: SI = the command, DX = the port
;; Out: SI = the next command, carry = set after an error, with its number in BL
;; Keeps: DX, DI, BP, DS, ES
SendModemCommand = $F5552

;; Sends a character to a serial port.
;; In: AH = the character, DX = the port
;; Out: carry = set after an error, with its number in BL
SendCharacter = $F5567

;; Reads what the modem answers, into <ModemReply>.
;; In: CX = the characters to keep, DX = the port
;; Out: DI = <ModemReply>, carry = set after an error, with its number in BL: 1 for no answer
ReadReply = $F5592

;; Waits for six or seven seconds.
WaitForModem = $F5605

;; A printer in the menu, for <ShowText>.
SerialPrinterPicture = $F5612

;; Its test's letter.
SerialPrinterLetter = $F563B

;; Interrupt $8E: tests a printer at the serial port by rows of characters, each of which begins with another one.
;; In: AH = 0 or 1 to show the picture, or 'H' for the test
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
TestSerialPrinter = $F5646

;; Sends a character to the printer.
;; In: AL = the character, DX = the number of the serial port
;; Out: carry = set after an error
SendToPrinter = $F5775

;; Shows how many lines are printed.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
ShowLineNumber = $F577C

;; Ends a line on the printer.
;; In: DX = the number of the serial port
;; Out: carry = set after an error
PrintLineEnd = $F57B9

;; Points ES at the tests' variables.
;; Out: ES = <TEST_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, SS, SP, flags
SetTestSegment = $F57C6

;; Moves the cursor on page 0.
;; In: DH = the row, DL = the column
PutCursor = $F57CE

;; Writes 13 of <PrintedCharacter> in the middle of the screen, where <ShowLineNumber> then puts its digits.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
DrawPrinterBar = $F57D5

;; A serial port in the menu, for <ShowText>.
SerialPortPicture = $F57FB

;; Its test's letter.
SerialPortLetter = $F580C

;; The heading of the serial port's test, with the speeds.
SerialSpeedsText = $F5814

;; The mark at the speed that is being tested.
SerialMarkText = $F583A

;; Where that is for each speed: the column, and the row with the bit that lets <ShowText> take its color from BL.
SerialMarkPlaces = $F5841

;; The 8250's divisors for 300, 2400 and 4800 bits a second.
SerialSpeeds = $F5847

;; Interrupt $8F: tests the serial port, with a plug that leads its lines back into it.
;; In: AH = 1 to show the picture, 'I' or $FF for the test
;; Out: DX = the error in the high byte, and 0 for none, BX = its code, carry = set, for a test
TestSerialWithPlug = $F584D

;; The 8250's formats that <TestSerialFormats> goes through, without the length: the stop bits, the parity, and a parity
;; that doesn't change.
SerialFormats = $F58C8

;; Tests a serial port with all of the formats, for each of the four lengths of a character.
;; In: DX = the port's format register
;; Out: carry = set after an error, with its number in BL
TestSerialFormats = $F58D2

;; The 8250's divisors for 600, 1200, 2400 and 4800 bits a second, about, from its clock of 1.7897725 MHz.
SpeedDivisors = $F5903

;; The formats for <TestSerialSpeeds>, in every second byte from the second on.
SpeedFormats = $F590B

;; The longest time that a character may take at each speed, by the timer's count.
SlowestTimes = $F5913

;; The shortest.
FastestTimes = $F591B

;; Measures how long a character takes at four speeds.
;; In: DX = the port's format register
;; Out: carry = set after an error
TestSerialSpeeds = $F5923

;; Sends a character, and measures how long it takes.
;; In: AX = the longest time, BX = the shortest, DX = the port's format register
;; Out: carry = set when it takes longer or shorter, or never ends
;; Keeps: CX, DX, SI, DI, BP, DS, ES
MeasureCharacter = $F5951

;; Reads the timer's count.
;; Out: AX = the count
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
ReadTimerNow = $F59A1

;; Waits until a serial port has something to tell in its interrupt register, or gives up.
;; In: DX = the interrupt register's port
;; Out: AL = what the register has
;; Keeps: AH, BX, DX, SI, DI, BP, DS, ES
WaitForSerial = $F59B3

;; Sets a serial port's speed.
;; In: CX = the 8250's divisor, DX = the port's format register
;; Keeps: AH, BX, CX, DX, SI, DI, BP, DS, ES
SetDivisor = $F59BD

;; Has a serial port make all of its interrupts, and reads what is in its registers, so that none is left from before.
;; In: DX = the port's interrupt mask
;; Out: DX = the port
EnableSerial = $F59E4

;; Reads what is in a serial port's registers.
;; In: DX = the port's line status
;; Out: DX = the port, CX = 0
EmptySerial = $F59EC

;; Finds whether Fn and Break have been pressed.
;; Out: carry = set if they have, with the error for it: DX = $3F20, a question mark, and BX = $FFFF
;; Keeps: AX, CX, SI, DI, BP, DS, ES
StopAsked = $F5A09

;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES, SS, SP, flags
SetBiosData = $F5A20

;; The largest characters of 5, 6, 7 and 8 bits.
LengthMasks = $F5A28

;; Interrupt $84: tests a serial port with the format that it has. All of the characters go through its loop back, or
;; through a plug.
;; In: DX = the port's interrupt mask, AL = 0 when the program has turned the port's own loop back on, else another
;; value for a plug
;; Out: carry = set after an error, with how far it came in BL
TestSerialFormat = $F5A2C

;; Tests the lines of a serial port: each that it sets must come back in another, and the change must show for once.
;; In: BH = 0 for the plug, or $10 for the port's loop back, DX = the port's lines out
;; Out: DX = the port's lines in, 2 more, carry = set after an error
TestModemLines = $F5AD9

;; Sets a port's lines.
;; In: AL = the lines, BH = the bit for the loop back, DX = the port's lines in
;; Out: AL = the lines in
SetLines = $F5B74

;; The part of <SetLines> without the loop back's bit.
SetLinesAsIs = $F5B78

;; Reads a port's lines.
;; In: BH = 0 for the plug, DX = the port's lines in
;; Out: AL = the lines, without the ring line for the plug
ReadLines = $F5B7D

;; Waits.
;; In: CX = the time, in units of about 47 milliseconds
;; Out: CX = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
Delay = $F5B85

;; Beeps.
;; In: AH = 0 for a short beep, 1 for a long one, and others for none
;; Keeps: BX, DX, SI, DI, BP, DS, ES
TestBeep = $F5B8F

;; Interrupt $8D: tests a printer, or the adapter with a plug that leads its lines back into it.
;; In: AH = 0 or 1 to show the picture, 'A' or 'B' for the first and the second printer, 'C' or 'D' for their adapters,
;; or $FF as 'C'
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
TestPrinter = $F5BC7

;; Reads a printer's status lines.
;; In: DX = the printer's port
;; Out: AL = the status, without the bits that aren't lines
;; Keeps: AH, BX, CX, DX, SI, DI, BP, DS, ES
ReadPrinterStatus = $F5DA3

;; Reads a printer's control register.
;; In: DX = the printer's port
;; Out: AL = the register
;; Keeps: AH, BX, CX, DX, SI, DI, BP, DS, ES
ReadPrinterControl = $F5DA9

;; Sets a printer's control register.
;; In: AL = the value, DX = the printer's port
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
SetPrinterControl = $F5DAF

;; Finds whether the printer's interrupt comes.
;; In: DX = the printer's port
;; Out: AL = 1 if it does, or 0
;; Keeps: BX, DX, SI, DI, BP, DS, ES
TryPrinterInterrupt = $F5DB5

;; Prints the 16 characters from one on, and ends the line.
;; In: AL = the first, DI = the printer's number
;; Keeps: CX, DX, SI, DI, BP, DS, ES
PrintRow = $F5DE4

;; Prints a character.
;; In: AL = the character, DI = the printer's number
;; Keeps: CX, DX, SI, DI, BP, DS, ES
PrintOne = $F5DF8

;; Prints characters, each of which has the code after the last one's. An error ends the test.
;; In: AL = the first, CL = how many, DI = the printer's number
;; Out: CX = 0, AL = the code after the last one's
PrintSome = $F5E00

;; Finds whether the machine has a printer adapter. Without it the test ends with an error.
;; In: CH = 1 for the first, 2 for the second, DX = its port
CheckPrinter = $F5E19

;; Prints a box for a printer's graphics, 20 columns wide and 8 dots high, and 9 blank columns. Its last 0 is past the
;; 29 columns that the commands ask for.
;; In: AL = $FF, DI = the printer's number
PrintGraphicsRow = $F5E36

;; Prints a byte some times.
;; In: AL = the byte, CX = the times, DI = the printer's number
PrintSame = $F5E51

;; A printer in the menu, for <ShowText>.
PrinterPicture = $F5E5C

;; What follows it without a printer.
NoPrinterText = $F5E8D

;; What follows it with one printer.
OnePrinterText = $F5E95

;; What follows it with two.
TwoPrintersText = $F5E9E

;; What follows it without a printer, for the service.
NoPrinterServiceText = $F5EAD

;; What follows it with one printer, for the service.
OnePrinterServiceText = $F5EBA

;; What follows it with two, for the service.
TwoPrintersServiceText = $F5EC9

;; What <TestPrinter> prints. The codes are those of IBM's graphics printer.
PrinterTestCodes = $F5EE4

;; Interrupt $8B: tests a keyboard by the Keyboard Adventure.
;; In: AH = 0 or 1 to show the picture, 'J' for the PCjr's keyboard, or 'K' for one with 83 keys
;; Out: DX = the error, two characters, and BX = its code, or DH = 0, carry = set, for a test
TestByAdventure = $F5F5D

;; A keyboard in the menu, for <ShowText>, with the tests' letters.
KeyboardPicture = $F5FAD

;; Makes the sum of these 8K 0.
TestsChecksum = $F5FFF

;; IBM's part number and copyright, for the ROM's second half.
Copyright2 = $FE000

;; Sets interrupt 9 to <KeyboardInterrupt>.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: REAL_VECTOR_SETUP (PCJR83)
SetKeyboardVector = $FE01B

;; Sounds the speaker.
;; In: BX = the length, in waves, CX = the length of half a wave
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: KB_NOISE (PCJR83)
MakeNoise = $FE035

.scope MakeNoise

;; Also: LOOP01 (PCJR83)
NextWave = $FE03C

;; Also: LOOP02 (PCJR83)
FirstHalf = $FE041

;; Also: LOOP03 (PCJR83)
SecondHalf = $FE049

.endscope


;; Where the PC's BIOS starts, for programs that jump there.
ResetEntry = $FE05B

;; Characters 128 to 255, with 8 bytes each, a row each from the top. The PC has them on no ROM of its own.
;; Also: CRT_CHARH (PCJR83)
HighFont = $FE05E

;; Function 1: sets the cursor's first and last scan line. In the graphics modes the cursor stays off.
;; In: CH = the first line, in bits 0 to 4, CL = the last one
;; Also: SET_CTYPE (PCJR83)
SetCursorShape = $FE45E

;; Writes a word to two of the 6845's registers.
;; In: AH = the first register's number, CX = the word, with the high byte for the first
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
;; Also: C23 (PCJR83)
WriteCrtc = $FE472

;; Function 2: moves the cursor of a page.
;; In: BH = the page, DH = the row, DL = the column
;; Also: SET_CPOS (PCJR83)
MoveCursor = $FE488

;; Puts the cursor that shows at a place on the shown page.
;; In: AH = the row, AL = the column
;; Also: C25 (PCJR83)
PlaceCursor = $FE4A2

;; Function 5: shows a page, or with bit 7 of AL reads and sets which 16K the 6845 shows and the CPU sees at $B8000.
;; In: AL = the page; $80 to read the 16K parts, $81 to set the CPU's, $82 to set the 6845's, $83 to set both; BL = the
;; CPU's part, BH = the 6845's
;; Out: BL = the CPU's part, BH = the 6845's, when bit 7 of AL is set
;; Also: ACT_DISP_PAGE (PCJR83)
ShowPage = $FE4B3

;; The part of <ShowPage> for the 16K parts.
;; Also: SET_CRTCPU (PCJR83)
SetScreenParts = $FE4DB

;; Function 3: reads the cursor of a page. After <SetMode> its scan lines come the other way around, until function 1
;; sets them.
;; In: BH = the page
;; Out: DH = the row, DL = the column, CH = its first scan line, CL = its last one
;; Also: READ_CURSOR (PCJR83)
ReadCursor = $FE52D

;; Function 11: sets the border and the background, or the palette of a mode with fewer colors.
;; In: BH = 0 for the background, or only the border in the text modes, else for the palette, BL = the color, or bit 0 =
;; the palette
;; Also: SET_COLOR (PCJR83)
SetColors = $FE543

;; Function 15: reads the display's mode.
;; Out: AL = the mode, AH = the characters in a line, BH = the page that shows
;; Also: VIDEO_STATE (PCJR83)
ReadMode = $FE5B1

;; In: AH = the row, AL = the column
;; Out: AX = its offset in a page of text
;; Keeps: BX, CX, DX
;; Also: POSITION (PCJR83)
FindCharacter = $FE5C2

;; Function 6: scrolls a window up.
;; In: AL = the rows, or 0 to clear it, CH = the top row, CL = the left column, DH = the bottom row, DL = the right
;; column, BH = the new rows' attribute
;; Also: SCROLL_UP (PCJR83)
ScrollUp = $FE5D3

;; Finds what a scroll moves.
;; In: AX = the window's corner that the scroll begins at, BL = the rows to scroll, CX = the upper left corner, DX = the
;; lower right one
;; Out: zero = set to clear all of the window, SI = where it moves from, DI = where to, DH = the rows, DL = the columns,
;; BP = the bytes in a whole row, AX = the bytes that it moves by
;; Also: SCROLL_POSITION (PCJR83)
SetUpScroll = $FE609

;; In: DS:SI = a row, ES:DI = where it goes, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: C45 (PCJR83)
MoveRow = $FE62F

;; In: ES:DI = the row, AX = the blank and its attribute, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: C46 (PCJR83)
ClearRow = $FE638

;; Function 7: scrolls a window down.
;; In: AL = the rows, or 0 to clear it, CH = the top row, CL = the left column, DH = the bottom row, DL = the right
;; column, BH = the new rows' attribute
;; Also: SCROLL_DOWN (PCJR83)
ScrollDown = $FE63F

;; Reads 256 addresses, two apart, which refreshes all of the memory.
;; In: DS = the segment
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MODE_ALIVE (PCJR83)
ReadAllMemory = $FE675

;; Function 16: sets the colors that the 16 colors show, and the border.
;; In: AL = 0 to set one color, 1 to set the border, 2 to set all, BL = the color, 0 to 15, BH = what it shows, DS:DX =
;; 17 bytes for function 2: the 16 colors and the border. IBM's manual says ES:DX.
;; Also: SET_PALLETTE (PCJR83)
SetPaletteRegisters = $FE685

;; Tells the factory's equipment that the next test begins: its number, which counts down.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MFG_UP (PCJR83)
NextTest = $FE6D8

;; The address of <BootServices> in the PC's BIOS.
BootEntry = $FE6F2

;; Lets a serial port's interrupt through, and forgets one that has come.
;; In: DI = the offset of the interrupt's mask, in the ROM
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: SUI (PCJR83)
AllowSerialInterrupt = $FE6F5

;; Waits for the interrupt controller to have passed on a serial port's interrupt.
;; In: DI = the offset of the interrupt's mask, in the ROM
;; Out: carry = set if it hasn't come
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: C5059 (PCJR83)
WaitForController = $FE706

;; Waits until an 8250 has no interrupt for the processor.
;; In: DX = the port of its interrupt identification
;; Out: carry = set if it still has one, AL = the last identification
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: W8250C (PCJR83)
WaitForNoInterrupt = $FE719

;; What the 8250 divides its clock of 1.7898 MHz by, for 110, 150, 300, 600, 1,200, 2,400 and 4,800 bits a second. The
;; last is 4,800 again, as the PCjr can't keep up with 9,600.
;; Also: A1 (PCJR83)
BaudDivisors = $FE729

;; Interrupt $14: a serial port's services. A port that isn't there, or another function, gets no answer.
;; In: AH = 0 to set the port up, 1 to send, 2 to receive, 3 to read the status, AL = how to set it up, or the character
;; to send: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX = the port, 0 or 1
;; Out: AH = the line's status, or after a time out bit 7 and what the port that it waited for gave last, which is often
;; the modem's status, AL = the modem's status, or the character sent or received
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO (PCJR83)
SerialServices = $FE739

;; Waits until bits of a port are all 1.
;; In: BH = the bits, DX = the port, DI = the serial port's number
;; Out: zero = set when they are, AH = what the port gave last
;; Also: WAIT_FOR_STATUS (PCJR83)
WaitForStatus = $FE802

.scope WaitForStatus

;; Also: WFS0 (PCJR83)
NextRound = $FE806

;; Also: WFS1 (PCJR83)
NextRead = $FE808

;; Also: WFS_END (PCJR83)
Done = $FE819

.endscope


;; Reads counter 1 of the timer.
;; Out: AX = its count
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: READ_TIME (PCJR83)
ReadTimer1 = $FE81A

;; The address of <KeyboardServices> in the PC's BIOS.
KeyboardServicesEntry = $FE82E

;; Tests an 8250: its registers' zeros, each interrupt that it can make, and characters that it sends to itself.
;; In: DX = its first port
;; Out: carry = set after an error, BH = $23 for the serial port and $24 for the modem, BL = the error: 2 to 5, a
;; register's zeros, 6 on, the interrupts in turn, $10 for the interrupt controller, and $10 more when an interrupt
;; doesn't end
;; Also: UART (PCJR83)
TestSerialPort = $FE831

;; The address of <KeyboardInterrupt> in the PC's BIOS.
KeyboardInterruptEntry = $FE987

;; Gives the diskette controller a byte. After a time out it returns to its caller's caller.
;; In: AH = the byte
;; Out: carry = clear when the controller took it, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
;; Also: NEC_OUTPUT (PCJR83)
SendByte = $FE98A

;; Reads a byte of the diskette table that <DisketteTableVector> has. The byte with the head's time gets its bit for no
;; DMA, and the motor's time is half a second or more, whatever the table has.
;; In: BL = twice the byte's place in the table, and 1 more to give the byte to the controller as well
;; Out: AH = the byte
;; Keeps: CX, DX, DS, SI
;; Also: GET_PARM (PCJR83)
ReadTable = $FE9B4

;; Makes a caller's memory address one whose offset is less than 16, so that a move doesn't run out of the segment.
;; In: ES = the segment, BP = the registers that <DisketteServices> saved, with the offset
;; Out: ES = the segment, BX = the offset, SI = the same, DI = the same
;; Keeps: AX, CX, DX, DS
;; Also: BOUND_SETUP (PCJR83)
SetUpBuffer = $FE9E1

;; Moves a drive's head to a track. The first time since a reset it moves to track 0 before, unless <DriveTracks> says
;; that the head is there.
;; In: DL = the drive, CH = the track
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX, SI
;; Also: SEEK (PCJR83)
MoveToTrack = $FE9FB

;; Asks the controller, until it has an answer, how a move of the head went. A time out of <SendByte> takes the
;; address that is pushed for it here from the stack. If no other follows, a later end returns to the end of
;; <MoveToTrack> instead, with BX and SI changed. A second one returns to the SI that was saved, which is no code's
;; address.
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: BX, SI
;; Also: CHK_STAT_2 (PCJR83)
CheckMove = $FEA6F

;; Reads what the diskette controller has to say into <ControllerStatus>.
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
;; Also: RESULTS (PCJR83)
ReadResults = $FEAA0

;; Works out how many sectors were moved, from where the controller stopped.
;; In: BP = the registers that <DisketteServices> saved
;; Out: AL = how many, which its caller gets too
;; Keeps: CX, DX
;; Also: NUM_TRANS (PCJR83)
CountSectors = $FEAE1

;; Saves the interrupt controller's mask, lets the diskette's interrupt through alone, and gets the memory's address.
;; In: ES = the segment, BP = the registers that <DisketteServices> saved
;; Out: ES = the segment, SI = the offset, DI = the same, BX = the same
;; Keeps: AX, CX, DX, DS
;; Also: DISABLE (PCJR83)
StartTransfer = $FEAFC

;; Puts timer 1 back to the keyboard's work, and lets the interrupts through again.
;; In: BP = the registers that <DisketteServices> saved
;; Out: AL = 1 when a key was pressed meanwhile, which is lost, else 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS
;; Also: ENABLE (PCJR83)
EndTransfer = $FEB0B

;; Waits while timer 0 is about to end its count, as its tick may come between the reading of timer 1 and the masking of
;; interrupts.
;; Out: AX = its count
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: CLOCK_WAIT (PCJR83)
WaitForSafeTime = $FEB31

;; In: BP = the registers that <DisketteServices> saved, with the drive first
;; Out: AL = the drive's bit, for drives 0 to 2
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: GET_DRIVE (PCJR83)
FindDriveBit = $FEB45

;; Checks a ROM, by its sum below $D0000 and by its cyclic check in a cartridge, and calls its first instruction, which
;; is after its two marks and its length. The errors are $25xx, where xx is the high byte of its segment.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM
;; Also: ROM_CHECK (PCJR83)
StartRom = $FEB51

.scope StartRom

;; Also: ROM_1 (PCJR83)
CheckSum = $FEB72

;; Also: ROM_2 (PCJR83)
Bad = $FEB77

;; Also: ROM_CHECK_0 (PCJR83)
ShowBad = $FEB96

;; Also: ROM_CHECK_1 (PCJR83)
Good = $FEB9B

;; Also: ROM_CHECK_END (PCJR83)
Done = $FEBB1

.endscope


;; Interrupt $13: the diskette drives' services. A drive's motor may still be starting when a read fails, so a caller
;; should reset and try again, up to three times.
;; In: AH = 0 to reset the controller, 1 to read the status, 2 to read sectors, 3 to write them, 4 to verify them, 5 to
;; format a track; for functions 2 to 5: DL = the drive, 0 to 2, DH = the head, CH = the track, CL = the first sector,
;; AL = the number of sectors, ES:BX = the memory, and for function 5 the track, the head, the sector and its size for
;; each sector on the track, a byte each
;; Out: AH = <DisketteStatus>, carry = set when that is not 0, AL = the number of sectors that were moved, or as it was
;; when the drive didn't get to them, or the status for function 1
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: DISKETTE_IO (PCJR83)
DisketteServices = $FEC59

;; Does a function of <DisketteServices>.
;; In: AH = the function, AL = the number of sectors, CX = the track and the sector, DL = the drive, ES:BX = the memory,
;; BP = the registers that <DisketteServices> saved
;; Out: DisketteStatus = how it went
;; Also: J1 (PCJR83)
DoFunction = $FEC90

;; Resets the diskette controller, and gives it the step rate and the head's times of <DisketteTable>.
;; Also: DISK_RESET (PCJR83)
ResetController = $FECC2

;; Out: AL = <DisketteStatus>, in the caller's register
;; Also: DISK_STATUS (PCJR83)
ReadDisketteStatus = $FED13

;; In: ES:BX = where the sectors go
;; Also: DISK_READ (PCJR83)
ReadSectors = $FED1A

;; Reads sectors, and leaves the bytes out. The command is the same as for <ReadSectors>: <StartOperation> looks at the
;; function again.
;; Also: DISK_VERF (PCJR83)
VerifySectors = $FED1A

;; In: ES:BX = four bytes for each sector on the track
;; Also: DISK_FORMAT (PCJR83)
FormatTrack = $FED1E

;; In: ES:BX = the sectors
;; Also: DISK_WRITE (PCJR83)
WriteSectors = $FED3D

;; Starts the motor, moves the head, gives the controller its command, and moves the bytes. The diskette adapter has a
;; watchdog, which interrupts when a transfer hangs: <DisketteInterrupt> then ends it.
;; In: AH = the command, CX = the track and the sector, DL = the drive, ES:BX = the memory, BP = the registers that
;; <DisketteServices> saved
;; Out: DisketteStatus = how it went
;; Also: RW_OPN (PCJR83)
StartOperation = $FED44

;; Reads the bytes of sectors, and drops them.
VerifyBytes = $FEE20

;; Reads the bytes of sectors into memory.
ReadBytes = $FEE3A

;; Writes sectors from memory.
WriteBytes = $FEE4E

;; Ends an operation: catches up with the time, and finds how it went.
EndOperation = $FEE65

;; Interrupt $0E: the diskette adapter's watchdog. When it comes in the middle of a transfer, it ends that, by changing
;; the address that it returns to.
;; Keeps: AX, DX, DS, BP
;; Also: DISK_INT (PCJR83)
DisketteInterrupt = $FEF57

;; The table for the diskette drives, which <DisketteTableVector> has unless a program changes it.
;; Also: DISK_BASE (PCJR83)
DisketteTable = $FEFC7

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer. A serial
;; printer on the serial port, when there is no other, has its own service.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;; 0 to 2
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;; is not busy
;; Keeps: BX, CX, DX, SI, DS
;; Also: PRINTER_IO (PCJR83)
PrinterServices = $FEFD2

;; The address of <DisplayServices> in the PC's BIOS.
DisplayEntry = $FF065

;; Interrupt $48 during the tests: keeps a key's scan code at the start of <KeyBuffer>. The stack may have run into the
;; memory below it: that is error $2000.
;; In: AL = the scan code
;; Also: KEY_SCAN_SAVE (PCJR83)
SaveScanCode = $FF068

.scope SaveScanCode

;; Also: KS_1 (PCJR83)
Done = $FF084

.endscope


;; Sets an 8250 to 9,600 bits a second, with 8 bits, odd parity and two stop bits.
;; In: DX = its line control register's port
;; Out: DX = its first port
;; Also: S8250 (PCJR83)
SetUpFactoryPort = $FF085

;; The values of the 6845's 16 registers: for the modes with 40 columns, for those with 80, for the graphics modes with
;; 16K, and for the ones with 32K. <ModeTableVector> has this table unless a program changes it.
;; Also: VIDEO_PARMS (PCJR83)
ModeTables = $FF0A4

;; Function 8: reads the character at a page's cursor.
;; In: AH = the mode, BH = the page
;; Out: AL = the character at the cursor, AH = its attribute, in text
;; Also: READ_AC_CURRENT (PCJR83)
ReadCharacter = $FF0E4

;; In: BH = the page
;; Out: BX = the offset of its cursor in the display's memory, CX = 0
;; Also: FIND_POSITION (PCJR83)
FindCursor = $FF0F7

;; Function 9: writes characters with their attribute.
;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;; write, from the cursor on
;; Also: WRITE_AC_CURRENT (PCJR83)
WriteWithAttribute = $FF113

;; Function 10: writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;; cursor on
;; Also: WRITE_C_CURRENT (PCJR83)
WriteCharacter = $FF12C

;; Function 13: reads a dot.
;; In: DX = the row, CX = the column
;; Out: AL = the dot's color
;; Also: READ_DOT (PCJR83)
ReadDot = $FF146

.scope ReadDot

;; Also: READ_ODD (PCJR83)
FourColors = $FF15E

.endscope


;; Function 12: writes a dot.
;; In: DX = the row, CX = the column, AL = the color, and bit 7 to combine it with what is there by an exclusive or
;; Also: WRITE_DOT (PCJR83)
WriteDot = $FF187

;; In: DX = the row, CX = the column, AL = a color
;; Out: SI = the dot's offset, AH = the mask of its bits, CL = how far they are from the top, DH = how many there are,
;; AL = the color at the top
;; Keeps: BX
;; Also: C72 (PCJR83)
FindDot = $FF1D9

;; <ScrollUp> in the graphics modes.
;; In: AL = the number of lines, or 0 to clear the window, CX = its top left corner, DX = its bottom right one, BH = the
;; byte to clear with
;; Also: GRAPHICS_UP (PCJR83)
ScrollGraphicsUp = $FF259

;; <ScrollDown> in the graphics modes.
;; Inherit: <ScrollGraphicsUp> In
;; Also: GRAPHICS_DOWN (PCJR83)
ScrollGraphicsDown = $FF305

;; Moves a pair of dot rows, an even and an odd one.
;; In: DS:SI = the even one, ES:DI = where it goes, DL = the bytes in a row, CH = 0
;; Out: SI = where the odd one is, DI = where it went
;; Keeps: AX, BX, DX
;; Also: C95 (PCJR83)
MoveRows = $FF3C7

;; Fills a pair of dot rows, an even and an odd one.
;; In: ES:DI = the even one, AL = the byte, DL = the bytes in a row, CH = 0
;; Out: DI = the odd one
;; Keeps: AX, BX, DX, SI
;; Also: C96 (PCJR83)
ClearRows = $FF3E0

;; Draws a character at page 0's cursor in the graphics modes, once or more in a row.
;; In: AL = the character, BL = its color, and bit 7 to combine it with what is there by an exclusive or, CX = how many
;; Also: GRAPHICS_WRITE (PCJR83)
WriteGraphicsCharacter = $FF3F1

;; Draws a row of a character in mode $0A.
;; In: DS:SI = the row in the font, ES:DI = where it goes, BH = the color's low bit in all bits, BL = its high one, DL =
;; bit 7 to combine it with what is there by an exclusive or
;; Out: SI = the next row
;; Also: R21 (PCJR83)
WriteFourColorRow = $FF518

;; Function 8 in the graphics modes: finds the character that is drawn at page 0's cursor.
;; Out: AL = the character, or 0 when none looks like that
;; Also: GRAPHICS_READ (PCJR83)
ReadGraphicsCharacter = $FF531

;; Draws a row of a character with 2 bits for a dot.
;; In: DS:SI = the row in the font, ES:DI = where it goes, BX = the color in all dots, DL = bit 7 to combine it with
;; what is there by an exclusive or
;; Out: SI = the next row
;; Also: R35 (PCJR83)
WriteMediumRow = $FF626

;; Writes two bytes of dots in a color.
;; In: AX = a 1 in each bit of a dot that is set, ES:DI = where they go, BX = the color in all dots, DL = bit 7 to
;; combine them with what is there by an exclusive or
;; Also: R36 (PCJR83)
WriteDots = $FF62A

;; Writes four dots of 4 bits.
;; In: AL = the dots, in bits 0 to 3, ES:DI = where they go, BX = the color in all dots, DL = bit 7 to combine them with
;; what is there by an exclusive or
;; Also: R38 (PCJR83)
WriteLowDots = $FF640

;; Draws a row of a character with 4 bits for a dot.
;; In: DS:SI = the row in the font, ES:DI = where it goes, BX = the color in all dots, DL = bit 7 to combine it with
;; what is there by an exclusive or
;; Out: SI = the next row
;; Keeps: BX, CX, DX, DI
;; Also: R39 (PCJR83)
WriteLowRow = $FF645

;; Fills BX with eight copies of a color of 2 bits.
;; In: BL = the color
;; Out: BX = the copies
;; Keeps: CX, DX
;; Also: R40 (PCJR83)
ExpandColor = $FF659

;; Fills BX with four copies of a color of 4 bits.
;; In: BL = the color
;; Out: BX = the copies
;; Keeps: AX, CX, DX
;; Also: R42 (PCJR83)
ExpandLowColor = $FF66E

;; Makes two bits of each bit.
;; In: AL = the bits
;; Out: AX = each of them twice
;; Keeps: BX, CX, DX
;; Also: R43 (PCJR83)
DoubleBits = $FF67E

;; Makes four bits of each bit.
;; In: AL = the bits, in bits 0 to 3
;; Out: AX = each of them four times
;; Keeps: BX, CX, DX
;; Also: R45 (PCJR83)
QuadrupleBits = $FF6A0

;; Reads 8 dots of 2 bits: each that isn't the background is a 1.
;; In: DS:SI = the two bytes, SS:BP = where the byte with the dots goes
;; Out: BP = the place after it
;; Keeps: BX, SI, DI
;; Also: R50 (PCJR83)
ReadMediumRow = $FF6C3

;; Reads 8 dots of 4 bits: each that isn't the background is a 1.
;; In: DS:SI = the four bytes, SS:BP = where the byte with the dots goes
;; Out: BP = the place after it
;; Keeps: BX, SI, DI
;; Also: R55 (PCJR83)
ReadLowRow = $FF6FC

;; Reads four dots of 4 bits.
;; In: AX = the dots, DL = the dots before
;; Out: DL = the same, with four more
;; Keeps: AX, BX, SI, DI, BP
;; Also: R56 (PCJR83)
ReadLowDots = $FF714

;; Out: AX = the offset of page 0's cursor in the graphics memory, half of it with two bytes for a character and a
;; quarter with four
;; Keeps: BX, CX, DX
;; Also: R59 (PCJR83)
FindGraphicsCursor = $FF729

;; In: AH = a row, AL = a column
;; Out: AX = its offset in the graphics memory, half of it with two bytes for a character and a quarter with four
;; Keeps: BX, CX, DX
;; Also: GRAPH_POSN (PCJR83)
FindGraphicsCharacter = $FF72C

;; How many characters the light pen's address is too high, for each mode.
;; Also: V1 (PCJR83)
PenCorrections = $FF746

;; Function 4: reads where the light pen is, and readies it for the next time.
;; Out: AH = 1 when it saw the display with its switch on, else 0; and then DH = the row, DL = the column, CH = the row
;; of dots, BX = the column of dots
;; Also: READ_LPEN (PCJR83)
ReadPen = $FF751

;; An interrupt that nothing expects: turns the hardware's off for good, and leaves its bit in <LastInterrupt>, or $FF
;; when no hardware did it.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: D11 (PCJR83)
UnexpectedInterrupt = $FF815

.scope UnexpectedInterrupt

;; Also: HW_INT (PCJR83)
Hardware = $FF82B

;; Also: SET_INTR_FLAG (PCJR83)
HaveBit = $FF835

.endscope


;; The interrupts that a program may take, until it does.
;; Also: DUMMY_RETURN (PCJR83)
DoNothing = $FF83C

;; Interrupt $12.
;; Out: AX = <MemorySize>
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MEMORY_SIZE_DETERMINE (PCJR83)
ReadMemorySize = $FF841

;; Interrupt $11.
;; Out: AX = <Equipment>
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: EQUIPMENT (PCJR83)
ReadEquipment = $FF84D

;; Interrupt $15: the cassette's services.
;; In: AH = 0 to start the motor, 1 to stop it, 2 to read CX bytes to ES:BX, 3 to write CX bytes from ES:BX
;; Out: carry = set after an error, AH = 0, or 1 when the data doesn't match its check, 2 when it breaks off, 4 when
;; none was found, $80 when there is no such function, BX = after the last byte, DX = the number of bytes read, CX = 0
;; after writing
;; Keeps: DS
;; Also: CASSETTE_IO (PCJR83)
CassetteServices = $FF859

;; Does a function of <CassetteServices>.
;; Also: W1 (PCJR83)
DoCassette = $FF86A

;; Out: AH = 0, carry = clear
;; Also: MOTOR_ON (PCJR83)
StartMotor = $FF881

;; Out: AH = 0, carry = clear
;; Also: MOTOR_OFF (PCJR83)
StopMotor = $FF88A

;; Reads blocks of 256 bytes, each with a check of 16 bits after it. Before the first there is a leader of 1s, a 0, and
;; a byte of $16.
;; In: ES:BX = where the bytes go, CX = how many
;; Out: carry = set after an error, AH = 0, or the error as <CassetteServices> gives it, BX = after the last byte, DX =
;; the number of bytes read
;; Also: READ_BLOCK (PCJR83)
ReadTape = $FF890

;; Out: AL = the byte, carry = set when the data breaks off, TapeCrc = the check with the byte in it
;; Keeps: BX, CX
;; Also: READ_BYTE (PCJR83)
ReadTapeByte = $FF941

;; Waits for the tape's level to change, and measures how long that took.
;; Out: BX = the timer's counts since the last change, CX = 0 when there was none
;; Keeps: DX
;; Also: READ_HALF_BIT (PCJR83)
ReadHalfPeriod = $FF96F

;; Writes blocks of 256 bytes, as <ReadTape> reads them. The byte after the last one fills the last block.
;; In: ES:BX = the bytes, CX = how many
;; Out: AX = 0, BX = after the last byte, CX = 0
;; Also: WRITE_BLOCK (PCJR83)
WriteTape = $FF997

;; Writes the next 256 bytes and their check, and goes on until all are written, for <WriteTape>.
;; Also: WR_BLOCK (PCJR83)
WriteTapeBlock = $FF9C3

;; In: AL = the byte
;; Out: TapeCrc = the check with the byte in it
;; Keeps: AX, CX
;; Also: WRITE_BYTE (PCJR83)
WriteTapeByte = $FFA08

;; Writes a bit: a period of about a millisecond for a 1, and half of that for a 0.
;; In: carry = the bit
;; Also: WRITE_BIT (PCJR83)
WriteTapeBit = $FFA1F

;; In: AX = the count
;; Also: W31 (PCJR83)
SetTimer2 = $FFA35

;; Adds a bit to <TapeCrc>, whose polynomial is $1021.
;; In: carry = the bit
;; Out: AX = <TapeCrc>
;; Also: CRC_GEN (PCJR83)
AddToCrc = $FFA3C

;; Starts the motor, and gives it 0.4 seconds to get up to speed.
;; Out: AH = 0, BL = 0, CX = 0
;; Also: BEGIN_OP (PCJR83)
StartTape = $FFA50

;; Starts a new line on the first printer.
;; Out: AH = the printer's status, DX = 0
;; Also: CRLF (PCJR83)
PrintNewLine = $FFA5F

;; Characters 0 to 127, with 8 bytes each, a row each from the top. The diamond of April 1981, for which
;; `FIRST_FONT` is defined, has a stray dot below it.
;; Also: CRT_CHAR_GEN (PCTR83)
Font = $FFA6E

;; The address of <TimeServices> in the PC's BIOS.
TimeEntry = $FFE6E

;; Checks a cartridge's cyclic check, whose polynomial is $1021.
;; In: DS = its segment, SI = its offset, CX = its length
;; Out: zero = set when it is right, DX = the check
;; Also: CRC_CHECK (PCJR83)
CheckCartridge = $FFE71

.scope CheckCartridge

;; Also: CRC_1 (PCJR83)
NextByte = $FFE7B

.endscope


;; For <CheckSerialZeros>: writes 0 to a register of an 8250, and reads the one after it.
;; In: DX = a port of an 8250, BL = the error's number
;; Out: AL = what the next port has, BL = the error's number and 1, DX = the next port
;; Also: RR1 (PCJR83)
ReadNextRegister = $FFE9A

;; In: DX = a port of an 8250
;; Out: AL = what the next port has, DX = the next port
;; Also: RR2 (PCJR83)
ReadRegisterAfter = $FFE9F

;; In: DX = a port
;; Out: AL = what it has
;; Also: RR3 (PCJR83)
ReadRegister = $FFEA0

;; Interrupt 8: a tick of the timer. Counts the time, turns the diskette drives' motors off when their time is up, and
;; calls interrupt $1C, which a program may take.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT (PCJR83)
TimerInterrupt = $FFEA5

;; Adds the bytes of a ROM.
;; In: DS = its segment, SI = its offset, CX = its length, AL = 0
;; Out: zero = set when the sum is 0, AL = the sum, SI = the byte after it, CX = 0
;; Also: ROS_CHECKSUM (PCJR83)
RomSum = $FFEEB

.scope RomSum

;; Also: RC_0 (PCJR83)
NextByte = $FFEEB

.endscope


;; The services for interrupts 8 to $1F, their offsets alone. The startup puts them into the vectors.
;; Also: VECTOR_TABLE (PCJR83)
VectorTable = $FFEF3

;; Shows a message, up to its <CARRIAGE_RETURN>.
;; In: SI = the message, in the BIOS's segment
;; Also: P_MSG (PCJR83)
PrintMessage = $FFF23

;; Sounds the speaker at 896 Hz for some quarter seconds at a time.
;; In: BL = how many quarter seconds
;; Out: AL = <BoardControl> as it was, AH = the same, BL = 0, CX = 0
;; Also: BEEP (PCJR83)
Beep = $FFF31

;; Interrupt 5: prints the page that shows, unless that is going on already. <PrintScreenState> tells how it went.
;; Keeps: AX, BX, CX, DX, DS
;; Also: PRINT_SCREEN (PCJR83)
PrintScreen = $FFF54

.scope PrintScreen

;; Also: PRI10 (PCJR83)
NextCharacter = $FFF7F

;; Also: PRI15 (PCJR83)
HaveCharacter = $FFF8D

;; Also: ERR10 (PCJR83)
Failed = $FFFBB

;; Also: EXIT (PCJR83)
Done = $FFFC5

.endscope


;; Starts Cassette BASIC, with the interrupt of the first Esc for the Keyboard Adventure.
;; Also: BAS_ENT (PCJR83)
StartBasic = $FFFCB

;; Starts a counter of the timer.
;; In: AL = the timer's command, AH = the counter, BX = its count
;; Out: DX = the counter's port
;; Also: INIT_TIMER (PCJR83)
SetTimer = $FFFE0

;; The first instruction, at the address where the 8088 starts.
PowerOn = $FFFF0

;; The BIOS's date, which programs may read.
ReleaseDate = $FFFF5

;; A byte of $FF, what tells a program that this is a PCjr, and the byte that makes the sum of the ROM's second half 0.
MachineType = $FFFFD

