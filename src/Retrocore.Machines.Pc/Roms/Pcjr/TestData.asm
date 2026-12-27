; retrocore: style=strict

;; The variables of the tests from <TestMenu> to <TestByAdventure>. Those from <MenuPage> to
;; <PrintedCharacter> are in segment <TEST_DATA>.

;; The segment of the diskette tests' variables. The names from <TestDrives> on are offsets in it.
;; Also: DKDATA (PCJR83)
DISKETTE_TEST_DATA = $0060

; The menu's variables.

;; The page that the cursor is on.
MenuPage = $0001

;; The cursor's column, and then its row.
MenuPlace = $0002

;; How many of the 64 interrupts were left when a test failed.
FailedVector = $0005

;; The memory's size in kilobytes.
TestedMemory = $0006

;; The segment of the memory that <TestMemoryCells> tests next.
CellSegment = $0008

;; Its offset.
CellOffset = $000A

;; <TickVector> as it was, and its segment.
SavedTickVector = $000C

;; $FF while <TestMemoryCells> tests.
TestingCells = $0010

;; The blocks of 128 bytes that are done of a kilobyte.
CellBlocks = $0011

;; The kilobytes that are done.
CellKilobytes = $0012

;; Where <RunTest> goes when one of all the tests fails: <FactoryReturn>, an offset and a segment. The startup puts
;; <SendError> there, and a program may put its own.
FailureExit = $0022

; The variables of the other tests.

;; What <TestSerialFormat> was called with: 0 for the port's own loop back.
SerialTestMode = $0004

;; What the modem has answered.
ModemReply = $0019

;; The lines that the test of the serial printer has printed.
PrintedLines = $0026

;; The character that <DrawPrinterBar> writes.
PrintedCharacter = $0028

; The variables of the diskette tests. The operations are those of <DisketteServices>.

;; The number of drives.
;; Also: NUM_DRIVE (PCJR83)
TestDrives = $0000

;; 1 when the first side is done.
;; Also: DUAL (PCJR83)
SecondSide = $0001

;; The function of <DisketteServices>.
;; Also: OPERATION (PCJR83)
TestOperation = $0002

;; The drive, from 0.
;; Also: DRIVE (PCJR83)
TestDrive = $0003

;; The track.
;; Also: TRACK (PCJR83)
TestTrack = $0004

;; The side.
;; Also: HEAD (PCJR83)
TestHead = $0005

;; The first sector.
;; Also: SECTOR (PCJR83)
TestSector = $0006

;; How many sectors.
;; Also: NUM_SECTOR (PCJR83)
TestSectors = $0007

;; The next sector for <FormatTable>.
;; Also: SEC (PCJR83)
FormatSector = $0008

;; What <DisketteServices> formats a track with: a track, a side, a sector and a size for each of eight sectors.
;; Also: TK_HD_SC (PCJR83)
FormatTable = $0009

;; The 512 bytes that a test has read.
;; Also: READ_BUF (PCJR83)
TestReadBuffer = $0029

;; The 512 bytes that a test writes.
;; Also: WRITE_BUF (PCJR83)
TestWriteBuffer = $0229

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
