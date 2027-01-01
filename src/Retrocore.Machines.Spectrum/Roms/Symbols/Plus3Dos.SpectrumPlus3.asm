; rom: $0000-$3FFF sha256=c5590212a269117657ce611acbac582e41e9db87dc78db480da2615e413b2da6
; data: $0000-$0037
; data: $0056-$0065
; data: $009E-$00FF
; data: $03AE-$04D8
; data: $04F6-$04FF
; data: $078D-$0796
; data: $0BEF-$0C1F
; data: $106A-$106F
; data: $1517-$152F
; data: $17CB-$17CF
; data: $17F6-$181F
; data: $1830-$1844
; data: $1AAE-$1AB5
; data: $1B27-$1B2F
; data: $1C58-$1C7F
; data: $1F0E-$1F26
; data: $21F9-$2326
; data: $2452-$2453
; data: $2459-$245A
; data: $2460-$2461
; data: $2465-$2466
; data: $25F8-$25F9
; data: $264C-$264D
; data: $27FA-$29D9
; data: $2A08-$2A09
; data: $2A0C-$2C54
; data: $2CBA-$3DFF
; data: $3E41-$3EFF
; data: $3F63-$3FFF
; runs: $245C-$2F00 at $6000
; label: $245C FactoryDiskTest
; label: $2494 TestDrives
; label: $24FD TestDrive
; label: $2651 TestSpeed
; label: $26BA AddOne
; label: $26C5 CheckTrack
; label: $2704 FormatTestTrack
; label: $2722 MakeIdentifiers
; label: $273A Measure
; label: $274E CountLoops
; label: $27AF SendTestByte
; label: $27C6 TestReady
; label: $27ED PrintTestText
; label: $27FA DiskTestTexts
; label: $297D SpeedNumber
; label: $29A0 PassedText
; label: $29BD FailedText
; label: $29DA GoToCornerStale
; label: $29E4 PrintDosError
; label: $29F4 PrintNumberedText
; label: $2A00 PrintTestLine
; label: $2A0C DosErrorTexts
; label: $2C55 WaitForTestKey
; label: $2C64 ResetFromTest
; label: $2C73 UseDosRom
; label: $2C96 UseSyntaxRom
; label: $2CBA MeasuredLoops
; label: $2CBC TestByte
; label: $2CBD TestSector
; label: $2EBD TestDriveBlock
; label: $2ED7 TestIdentifiers
; label: $2EFF LastTestDrive
; label: $2F00 TestedUnit
; equate: Basic48::AssignExpression
; equate: Basic48::Beep
; equate: Basic48::BeepStatement
; equate: Basic48::BorderStatement
; equate: Basic48::CircleStatementDraw
; equate: Basic48::ClearAfterProgram
; equate: Basic48::ClearAll
; equate: Basic48::ClearCalculator
; equate: Basic48::ClearInput
; equate: Basic48::ClearLowerScreen
; equate: Basic48::ClearScreen
; equate: Basic48::ClearWorkspace
; equate: Basic48::CloseStatement
; equate: Basic48::ColorsAndPoint
; equate: Basic48::ContinueProgram
; equate: Basic48::DimStatementRunning
; equate: Basic48::DrawLinesStraight
; equate: Basic48::DrawStatementDrawArc
; equate: Basic48::EndOfStatement
; equate: Basic48::Evaluate
; equate: Basic48::FindKeyword
; equate: Basic48::FindLine
; equate: Basic48::FindNext
; equate: Basic48::FindStatement
; equate: Basic48::ForStatementReorder
; equate: Basic48::GetDotAddress
; equate: Basic48::GetEditedLineNumber
; equate: Basic48::GetElement
; equate: Basic48::GetLineAddress
; equate: Basic48::GetLineColors
; equate: Basic48::GetLineNumber
; equate: Basic48::GetNumber
; equate: Basic48::GetNumberOrZero
; equate: Basic48::GetNumberOrZeroZero
; equate: Basic48::GetString
; equate: Basic48::GetTwoNumbers
; equate: Basic48::GetWord
; equate: Basic48::GoToStatement
; equate: Basic48::InputStatementFinish
; equate: Basic48::InputStatementNextItem
; equate: Basic48::InsertCharacterWithMode
; equate: Basic48::InvalidDevice
; equate: Basic48::IsLetter
; equate: Basic48::IsNotDigit
; equate: Basic48::IsRunning
; equate: Basic48::IsZero
; equate: Basic48::ListStatementFromNumber
; equate: Basic48::LoadBlock
; equate: Basic48::LookUpVariable
; equate: Basic48::LoopVariable
; equate: Basic48::MakeRoom
; equate: Basic48::MakeRoomMove
; equate: Basic48::MergeProgramMerge
; equate: Basic48::MovePointers
; equate: Basic48::MultiplyWords
; equate: Basic48::NextLoop
; equate: Basic48::OpenChannel
; equate: Basic48::OpenChannelSetChannel
; equate: Basic48::OpenStatement
; equate: Basic48::OutStatement
; equate: Basic48::PassBy
; equate: Basic48::PauseStatement
; equate: Basic48::PlotStatement
; equate: Basic48::PlotStatementPlotUnrecorded
; equate: Basic48::PokeStatement
; equate: Basic48::PopFive
; equate: Basic48::PopWord
; equate: Basic48::PrintDigit
; equate: Basic48::PrintItems
; equate: Basic48::PrintLineNumber
; equate: Basic48::PrintMessage
; equate: Basic48::PrintNumber
; equate: Basic48::PrintPlace
; equate: Basic48::PrintTokenOrUser
; equate: Basic48::PushDigitPushBc
; equate: Basic48::PushNumber
; equate: Basic48::RandomizeStatement
; equate: Basic48::ReadKeyCapsLockOrMode
; equate: Basic48::Reclaim
; equate: Basic48::ReclaimUpTo
; equate: Basic48::Restart10
; equate: Basic48::Restart18
; equate: Basic48::Restart20
; equate: Basic48::Restart30
; equate: Basic48::RestoreStatement
; equate: Basic48::RestoreStatementToLine
; equate: Basic48::SaveBlockWithReturn
; equate: Basic48::SaveFile
; equate: Basic48::SelectStream
; equate: Basic48::SetTemporaryColors
; equate: Basic48::SkipNumber
; equate: Basic48::StopStatement
; equate: Basic48::TakeTemporaryColorSend
; equate: Basic48::TapeDone
; equate: Basic48::TapeStatementFromTape
; equate: Basic48::TestPrintEndOrStatementEnd
; equate: Basic48::TestRoom
; equate: Basic48::VariableToAssign
; equate: Basic48::WaitForKey
; equate: ControllerDataPort
; equate: ControllerStatusPort
; equate: EditorRom::ClearBanner
; equate: EditorRom::ContinueEditor
; equate: EditorRom::DoKey
; equate: EditorRom::DosMessageEntry
; equate: EditorRom::GetLineBefore
; equate: EditorRom::StartAgainKeepingUserArea
; equate: OtherNextStatement
; equate: OtherReportEnd
; equate: OtherStatementEnd
; equate: PlusPort
; equate: PrinterDataPort
; equate: PrinterPort
; equate: SyntaxRomEntry
; equate: SyntaxRomInput
; equate: SyntaxRomOutput
; equate: UlaPort
;; The names of the ZX Spectrum +3's +3DOS ROM, $0000-$3FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Bit 0 of <FileBlock::FLAGS>. The entry isn't in the directory yet as it is here.
ENTRY_CHANGED = 0

;; Bit 0 of a unit's first byte at <UnitStates>. The second one is the track that it is on. The drive has one side.
HAS_ONE_SIDE = 0

;; The first byte of a block with a `TapeHeader`.
HEADER_BLOCK = 0

;; Bit 0 of <ScreenFlags>. The lower screen is in use.
LOWER_SCREEN = 0

;; Bit 0 of <Flags>. The next word is printed without a space before it.
NO_LEADING_SPACE = 0

;; Bit 0 of <PrintFlags>. OVER, now.
OVER_TEMPORARY = 0

;; Bit 0 of <FileBlock::ACCESS>. The file is read.
READS = 0

;; SAVE, as the tape's routines number the statements.
SAVE_STATEMENT = 0

;; Bit 0 of <MoreFlags>. The upper screen has something on it.
SCREEN_USED = 0

;; Bit 0 of <AssignmentFlags>. A whole string is assigned to, and not a part.
WHOLE_STRING = 0

;; A bit of `SpaceFlags`. A word was the last thing written.
AFTER_WORD = 1

;; <CacheBuffer::OWNER> for a sector of the directory.
DIRECTORY_OWNER = 1

;; Bit of `ReadAndClassify`'s answer for a character that can't be in a word: not a letter, `#`, `$`.
ENDS_WORD = 1

;; Bit 1 of <FileBlock::FLAGS>. The entry is a new one: an entry of the directory is kept for it.
ENTRY_IS_NEW = 1

;; Bit 1 of the same. The drive has two sides.
HAS_TWO_SIDES = 1

;; The port's line to the keypad.
KEYPAD_OUT = 1

;; LOAD.
LOAD_STATEMENT = 1

;; Puts four pages of RAM in the whole of the memory, in place of the ROM.
RAM_ONLY = 1

;; Bit 1 of <FileBlock::ACCESS>. The file is written.
WRITES = 1

;; Bit 2 of the same. The drive has 40 tracks.
HAS_40_TRACKS = 2

;; Its bit for a space, which may be between two words that are one token. The letters, `#` and `$` have it too, so it
;; is of use only with <ENDS_WORD>.
IS_SPACE = 2

;; Bit 2 of <FileBlock::FLAGS>. There is no entry for this part of the file.
NO_ENTRY = 2

;; Bit 2 of <Flags>. Characters are printed as in L mode, not K.
PRINT_L_MODE = 2

;; A bit of `SpaceFlags`. A space has been read, but not written.
SPACE_WAITS = 2

;; VERIFY.
VERIFY_STATEMENT = 2

;; Bit 3 of the same. The drive has 80 tracks.
HAS_80_TRACKS = 3

;; Bit 3 of <DriveBlock::STATE>. The drive is in the RAM: drive M.
IN_MEMORY = 3

;; MERGE.
MERGE_STATEMENT = 3

;; Bit 4 of <Flags>. 128 BASIC or +3 BASIC is at work, not 48 BASIC: what the other ROMs add is used.
IN_128_BASIC = 4

;; Its bit for a letter.
IS_LETTER = 4

;; The high bit of the ROM's number.
ROM_HIGH = 4

;; Bit 4 of <MoreFlags>. The keyboard's channel is in use.
USING_K_CHANNEL = 4

;; Bit 5 of <ScreenFlags>. The next key clears the lower screen.
CLEAR_LOWER = 5

;; Bit 5 of <AssignmentFlags>. The editor works for INPUT.
INPUT_MODE = 5

;; Bit 5 of <Flags>. A key has been pressed.
NEW_KEY = 5

;; Bit 6 of <Flags>. The last value is a number, not a string.
IS_NUMBER = 6

;; The number of the page at $C000.
BANK_PAGE = 7

;; Bit 7 of `ReadingFrom`. The cursor is still to come.
BEFORE_CURSOR = 7

;; Bit 7 of <AssignmentFlags>. INPUT LINE is at work.
INPUT_LINE = 7

;; Bit 7 of <PrintFlags>. PAPER 9.
PAPER9_PERMANENT = 7

;; Bit 7 of <Flags>. The program runs. While it is clear, the syntax is checked.
RUNNING = 7

;; Turns the disk drives' motors.
MOTOR_ON = 8

;; The screen is in page 7, not 5.
OTHER_SCREEN = 8

;; The bit of <UlaPort> for the tape: 0 is the active level.
TAPE_OUTPUT = 8

;; The printer's strobe: the printer takes a character when it goes back to 1.
PRINTER_STROBE = 16

;; The low bit of the ROM's number.
ROM_LOW = 16

;; The bit of <UlaPort> for the speaker.
SPEAKER = 16

;; The lowest note that the sound chip can play.
FIRST_NOTE = 21

;; The first line, as the byte after <PrintColumn> counts them: down to 1 for the last.
LINE_0 = 24

;; SYMBOL SHIFT's number.
SYMBOL_SHIFT_KEY = 24

;; The character that ends a text.
SOFT_END = 26

;; Bit 5 of <ControllerStatusPort>. A command's data goes to or from the disk.
CONTROLLER_EXECUTES = 32

;; The length of an entry of the directory.
ENTRY_SIZE = 32

;; Turns the paging off, until a reset.
PAGING_OFF = 32

;; How many bytes go through <Window> at a time.
WINDOW_SIZE = 32

;; The first column, as <PrintColumn> counts them: down to 2 for the last, and 1 when the line is full.
COLUMN_0 = 33

;; <FileBlock::USER> for a drive that is open as one file.
WHOLE_DRIVE = 34

;; CAPS SHIFT's number.
CAPS_SHIFT_KEY = 39

;; The brightness in a color byte.
BRIGHT_BIT = 64

;; An operator's operands are numbers. It has the place of <IS_NUMBER>.
NUMERIC_OPERANDS = 64

;; The tape's signal in <UlaPort>.
TAPE_INPUT = 64

;; The flashing in a color byte.
FLASH_BIT = 128

;; Marks the last character of a word or a message.
LAST_CHARACTER = 128

;; An operator's result is a number.
NUMERIC_RESULT = 128

;; A rest, in place of a note.
REST = 128

;; The bit of a text's number, for a text within another.
TEXT_NUMBER = 128

;; How a command ended, in <ResultStatus0>.
STATUS0_RESULT = 192

;; A variable's kind in its first byte: 011 for a number whose name has one letter, 101 for one with more, 111 for the
;; variable of a FOR, 010 for a string, 100 for an array of numbers and 110 for one of characters. The other bits are
;; the first letter's.
VARIABLE_KIND = 224

;; The first byte of a block with data.
DATA_BLOCK = 255

;; The end of a name.
DOS_NAME_END = 255

;; In A with carry clear: the test has failed, and the user has been told.
TEST_FAILED = 255

;; The end of a text for `PrintUntilEnd`.
TEXT_END = 255

;; Where `Start48BasicCode` runs.
BASIC_48_START = 24576

.scope CacheBuffer

OWNER = 3

.endscope

.scope CalcOp

JUMP_TRUE = 0

SUBTRACT = 3

ADD = 15

VAL_STRING = 24

JUMP = 51

LOOP = 53

END = 56

DO_B = 59

.endscope

.scope Control

COMMA = 6

ENTER = 13

NUMBER = 14

INK = 16

OVER = 21

AT = 22

TAB = 23

.endscope

.scope DiskError

BAD_NAME = 44

BAD_PARAMETERS = 45

NO_DRIVE = 46

NO_FILE = 47

FILE_EXISTS = 48

END_OF_FILE = 49

DISK_FULL = 50

DIRECTORY_FULL = 51

READ_ONLY_FILE = 52

NOT_OPEN = 53

FILE_IN_USE = 54

OTHER_DRIVE = 55

MISSING_EXTENT = 56

UNCACHED = 57

FILE_TOO_BIG = 58

NOT_BOOTABLE = 59

DRIVE_IN_USE = 60

NOT_READY = 61

WRITE_PROTECTED = 62

SEEK_FAIL = 63

CRC_ERROR = 64

NO_DATA = 65

NO_ADDRESS_MARK = 66

UNKNOWN_FORMAT = 67

UNKNOWN_ERROR = 68

DISK_CHANGED = 69

UNSUITABLE_MEDIA = 70

BAD_ATTRIBUTE = 71

TAPE_COPY = 72

WILD_DESTINATION = 73

NEEDS_DRIVE = 74

NO_DRIVE_B = 75

NO_FORMAT = 76

NEEDS_A_OR_B = 77

BAD_DRIVE = 78

CODE_LENGTH = 79

FROM_DOS = 255

.endscope

.scope DosError

NOT_READY = 0

WRITE_PROTECTED = 1

SEEK_FAIL = 2

UNKNOWN_FORMAT = 6

DISK_CHANGED = 8

UNSUITABLE_MEDIA = 9

BAD_NAME = 20

BAD_PARAMETER = 21

NO_DRIVE = 22

NO_FILE = 23

FILE_EXISTS = 24

END_OF_FILE = 25

DISK_FULL = 26

DIRECTORY_FULL = 27

READ_ONLY_FILE = 28

NOT_OPEN = 29

FILE_IN_USE = 30

OTHER_DRIVE = 31

MISSING_EXTENT = 32

UNCACHED = 33

FILE_TOO_BIG = 34

NOT_BOOTABLE = 35

DRIVE_IN_USE = 36

.endscope

.scope DriveBlock

BLOCK_SHIFT = 2

CHECKSUM_SIZE = 11

SECTOR_SHIFT = 15

SIDES = 17

COMMAND_BITS = 25

STATE = 27

LOG_IN = 42

READ = 44

WRITE = 46

.endscope

.scope EditorKey

LAST_LINE = 165

FIRST_LINE = 166

LINE_END = 167

LINE_START = 168

OTHER_SCREEN = 169

DELETE_RIGHT = 170

TEN_DOWN = 172

TEN_UP = 173

NEXT_WORD = 174

PREVIOUS_WORD = 175

DELETE_TO_END = 176

DELETE_TO_START = 177

DELETE_NEXT_WORD = 179

DELETE_WORD = 180

.endscope

.scope ErrorCode

OK = 255

.endscope

.scope FileBlock

USER = 0

EXTENT = 12

MODULE = 14

ACCESS = 32

FLAGS = 34

END = 35

POSITION = 38

RECORD = 41

ADDRESS = 45

PAGE = 47

.endscope

.scope Key

CAPS_LOCK = 6

EDIT = 7

LEFT = 8

RIGHT = 9

DOWN = 10

UP = 11

DELETE = 12

ENTER = 13

GRAPHICS = 15

.endscope

.scope PlayArea

CHANNELS = 0

SILENT = 16

LENGTHS = 17

CHANNEL_BIT = 33

BITS_LEFT = 34

SHORTEST = 37

TEMPO = 39

.endscope

.scope PlayChannel

NOTE = 0

MIDI_CHANNEL = 1

VOLUME = 4

REPEATS = 10

OPENS = 12

CLOSES = 23

LENGTHS = 34

.endscope

.scope SoundRegister

ENVELOPE = 13

PORT = 14

.endscope

.scope SyntaxClass

VARIABLE = 1

EXPRESSION = 2

LETTER = 4

NUMBER = 6

COLOR = 7

TWO_NUMBERS = 8

COLORS_AND_POINT = 9

STRING = 10

TAPE = 11

.endscope

.scope TextRow

FLAGS = 32

LINE = 33

.endscope

.scope Token

SPECTRUM = 163

PLAY = 164

RND = 165

SCREEN_STRING = 170

DEF_FN = 206

LPRINT = 224

.endscope


;; Nothing runs here. A RST in ROM 2 finds zeros and the ROM's name.
DosRomStart = $00

;; The routines of the ROM with 48 BASIC in it that the other ROMs of the 128 and the later machines call, and the macro
;; that calls them.
;;
;; The addresses are those of the names in `Spectrum.asm`, without the `::` of a label in a routine. A test checks them.
.scope Basic48

;; Prints a character: `RST $10`.
Restart10 = $10

;; Gets the character at <TextPointer>, past spaces: `RST $18`.
Restart18 = $18

;; Gets the next character: `RST $20`.
Restart20 = $20

;; Makes room in the workspace: `RST $30`.
Restart30 = $30

.endscope


;; The interrupt: counts it in <FrameCounter>, reads the keyboard, and sees to the disk drives' motor.
;; Keeps: AF, BC, DE, HL, IX, IY
Restart38Dos = $38

;; The interrupt that can't be turned off: nothing.
;; Keeps: AF, BC, DE, HL, IX, IY
NmiDos = $66

;; Counts <MotorTimer> down at every second interrupt, and stops the drives' motor when it comes to 0.
;;
;; The timer is in page 7, which comes to $C000 for this. <BankSwitch> isn't changed, as interrupts are off.
TimeMotor = $68

;; The ZX Printer.
PrinterPort = $FB

;; The ULA: the keyboard's half rows, which the address's high byte chooses, and the tape's signal in <TAPE_INPUT> when
;; read; the border, the tape and the speaker when written.
UlaPort = $FE

;; What +3DOS in ROM 2 does for the other ROMs and for programs: its jump table, with the names of the +3's manual, and
;; the macro that calls it from ROM 1.
;;
;; The addresses are those of `Plus3Dos.asm`. A test checks them.
.scope Dos

;; Sets +3DOS up.
;; Also: DOS_INITIALISE (SPECP3)
InitializeDos = $0100

.endscope


;; A jump for each routine, from <InitializeDos> on.
DosJumps = $0100

.scope Dos continued

;; Gives the version of +3DOS.
;; Also: DOS_VERSION (SPECP3)
GetVersion = $0103

;; Opens or creates a file.
;; Also: DOS_OPEN (SPECP3)
OpenFile = $0106

;; Closes a file.
;; Also: DOS_CLOSE (SPECP3)
CloseFile = $0109

;; Gives a file up, without writing what is left.
;; Also: DOS_ABANDON (SPECP3)
AbandonFile = $010C

;; Gives the address of a file's header.
;; Also: DOS_REF_HEAD (SPECP3)
GetHeader = $010F

.endscope


;; Ends a report, with the comma and the line.
OtherReportEnd = $010F

.scope Dos continued

;; Reads bytes from a file.
;; Also: DOS_READ (SPECP3)
ReadFile = $0112

.endscope


;; Ends a statement: looks for a jump, and goes on.
OtherStatementEnd = $0112

.scope Dos continued

;; Writes bytes to a file.
;; Also: DOS_WRITE (SPECP3)
WriteFile = $0115

.endscope


;; Goes on after a statement's operands.
OtherNextStatement = $0115

.scope Dos continued

;; Reads a byte from a file.
;; Also: DOS_BYTE_READ (SPECP3)
ReadByte = $0118

;; Writes a byte to a file.
;; Also: DOS_BYTE_WRITE (SPECP3)
WriteByte = $011B

;; Reads entries of the directory.
;; Also: DOS_CATALOG (SPECP3)
ReadCatalog = $011E

;; Gives how much room a disk has left.
;; Also: DOS_FREE_SPACE (SPECP3)
GetFreeSpace = $0121

;; Deletes files.
;; Also: DOS_DELETE (SPECP3)
DeleteFiles = $0124

;; Renames a file.
;; Also: DOS_RENAME (SPECP3)
RenameFile = $0127

;; Runs the program in the first sector of the disk in drive A.
;; Also: DOS_BOOT (SPECP3)
StartDisk = $012A

;; Sets the drive for names without one.
;; Also: DOS_SET_DRIVE (SPECP3)
SetDrive = $012D

;; Sets the user area for names without one.
;; Also: DOS_SET_USER (SPECP3)
SetUser = $0130

;; Gives the place in a file.
;; Also: DOS_GET_POSITION (SPECP3)
GetPosition = $0133

;; Sets the place in a file.
;; Also: DOS_SET_POSITION (SPECP3)
SetPosition = $0136

;; Gives where a file ends.
;; Also: DOS_GET_EOF (SPECP3)
GetEnd = $0139

;; Gives the buffers of the cache and drive M in pages 1, 3, 4 and 6.
;; Also: DOS_GET_1346 (SPECP3)
GetMemoryUse = $013C

;; Sets the buffers of the cache and drive M in pages 1, 3, 4 and 6.
;; Also: DOS_SET_1346 (SPECP3)
SetMemoryUse = $013F

;; Writes what the cache has for a drive.
;; Also: DOS_FLUSH (SPECP3)
FlushDrive = $0142

;; Changes how an open file can be used.
;; Also: DOS_SET_ACCESS (SPECP3)
SetAccess = $0145

;; Changes files' attributes.
;; Also: DOS_SET_ATTRIBUTES (SPECP3)
SetAttributes = $0148

;; Opens a drive as one file.
;; Also: DOS_OPEN_DRIVE (SPECP3)
OpenDrive = $014B

;; Sets the routine that asks about an error.
;; Also: DOS_SET_MESSAGE (SPECP3)
SetMessage = $014E

;; Gives the address of a drive's parameter block.
;; Also: DOS_REF_XDPB (SPECP3)
GetDriveBlock = $0151

;; Makes drive B unit 0 or 1.
;; Also: DOS_MAP_B (SPECP3)
MapDriveB = $0154

;; Tests whether there is a disk interface.
;; Also: DD_INTERFACE (SPECP3)
TestInterface = $0157

;; Sets the disk driver up.
;; Also: DD_INIT (SPECP3)
InitializeDriver = $015A

;; Sets the drives' times.
;; Also: DD_SETUP (SPECP3)
SetTimes = $015D

;; Sets how often a sector is tried.
;; Also: DD_SET_RETRY (SPECP3)
SetRetries = $0160

;; Reads a sector.
;; Also: DD_READ_SECTOR (SPECP3)
ReadSector = $0163

;; Writes a sector.
;; Also: DD_WRITE_SECTOR (SPECP3)
WriteSector = $0166

;; Compares a sector with the memory.
;; Also: DD_CHECK_SECTOR (SPECP3)
CheckSector = $0169

;; Formats a track.
;; Also: DD_FORMAT (SPECP3)
FormatTrack = $016C

;; Reads a sector's identifier.
;; Also: DD_READ_ID (SPECP3)
ReadSectorId = $016F

;; Tests whether a disk fits the drive.
;; Also: DD_TEST_UNSUITABLE (SPECP3)
TestUnsuitable = $0172

;; Finds out a disk's format.
;; Also: DD_LOGIN (SPECP3)
LogIn = $0175

;; Sets a standard format in a parameter block.
;; Also: DD_SEL_FORMAT (SPECP3)
SelectFormat = $0178

;; Tests whether there is a second drive.
;; Also: DD_ASK_1 (SPECP3)
TestDriveB = $017B

;; Gives a drive's status.
;; Also: DD_DRIVE_STATUS (SPECP3)
GetDriveStatus = $017E

;; Gives what kind a drive is.
;; Also: DD_EQUIPMENT (SPECP3)
GetEquipment = $0181

;; Sets a routine that changes sectors' identifiers.
;; Also: DD_ENCODE (SPECP3)
SetEncoder = $0184

;; Makes a parameter block from a disk specification.
;; Also: DD_L_XDPB (SPECP3)
MakeDriveBlock = $0187

;; Makes CP/M's part of a parameter block from a disk specification.
;; Also: DD_L_DPB (SPECP3)
MakeShortDriveBlock = $018A

;; Moves a drive to a track.
;; Also: DD_L_SEEK (SPECP3)
SeekTrack = $018D

;; Does a command of the controller that reads.
;; Also: DD_L_READ (SPECP3)
ReadController = $0190

;; Does a command of the controller that writes.
;; Also: DD_L_WRITE (SPECP3)
WriteController = $0193

;; Turns the motors on, and waits.
;; Also: DD_L_ON_MOTOR (SPECP3)
MotorOn = $0196

;; Has the motors turned off after a time.
;; Also: DD_L_T_OFF_MOTOR (SPECP3)
StartMotorTimer = $0199

;; Turns the motors off.
;; Also: DD_L_OFF_MOTOR (SPECP3)
MotorOff = $019C

.endscope


;; Sets +3DOS up: no files, the cache, drive M, and drives A and B if there is a disk interface.
;;
;; With an interface, the first 8 of the 128 buffers in pages 1, 3, 4 and 6 are the cache, and drive M has the others.
;; Without one, it has them all.
;; Out: carry = set
InitializeDos = $019F

;; What the +2A's and +3's ROM 1 and +3DOS call in the editor's ROM, and the macro that calls it.
;;
;; The addresses are those of the names in `Plus3Editor.asm`. A test checks them.
.scope EditorRom

;; NEW: starts BASIC again, but keeps what is above <LastRamByte>.
StartAgainKeepingUserArea = $01B0

.endscope


;; Gives the version of +3DOS.
;; Out: D = the issue, E = the version
GetVersion = $01CD

;; Gives the buffers of the cache and of drive M, of the 128 in pages 1, 3, 4 and 6.
;; Out: D = the cache's first buffer, E = how many it has, H = drive M's first buffer, L = how many it has
GetMemoryUse = $01D8

;; Sets the buffers of the cache and of drive M. If M's change, its files are gone.
;; In: D = the cache's first buffer, E = how many it has, H = drive M's first buffer, L = how many it has
;; Out: carry = set if it worked, A = the error if it didn't
;; Errors: <DosError::DRIVE_IN_USE>, or a disk's error
SetMemoryUse = $01DE

;; Copies bytes with a page at $C000.
;; In: A = the page, HL = the source, DE = the target, BC = how many, or 0 for none
;; Out: HL, DE = the places after them, BC = 0
;; Keeps: IX
CopyFromPage = $01FB

;; Puts a page of the RAM at $C000.
;; In: A = the page
;; Out: A = the page that was there
;; Keeps: BC, DE, HL, IX
SelectPage = $0207

;; Gives where one of the 128 buffers in pages 1, 3, 4 and 6 is.
;; In: A = its number
;; Out: HL = its address, A = its page
;; Keeps: BC, DE, IX
GetBufferAddress = $022B

;; Copies bytes from one page to another. What is in both pages' $C000 to $FFFF goes through <Window>, with interrupts
;; off.
;; In: C = the page for the source, HL = the source, B = the page for the target, DE = the target, IX = how many
;; Out: HL, DE = the places after them
CopyBetweenPages = $023D

;; Keeps what is in <Window>, or brings it back.
;; In: carry = set to bring it back
;; Keeps: A, BC, DE, HL, IX, carry, zero
SwapWindow = $0273

;; Copies bytes from one page to another, <WINDOW_SIZE> at a time.
;; In: C = the page for the source, HL = the source, B = the page for the target, DE = the target, IX = how many
;; Out: HL, DE = the places after them, IX = 0
CopyThroughWindow = $0288

;; Works out how many of the bytes are below $C000. A stays as it is.
;; In: DE = the first address, IX = how many
;; Out: BC = those below $C000, IX = the others
;; Keeps: DE, HL
GetLowPart = $02C4

;; Sets the routine that asks what to do about an error.
;;
;; It gets the text's address in HL and that of the keys in DE, and returns the key in A: the manual's interface of
;; version 1.0. The later one, with the error, the drive, the track and the sector, isn't there.
;; In: A = 0 for none, HL = the routine
;; Out: HL = the routine before
SetMessage = $02E8

;; Asks what to do about an error, if there is a routine that asks.
;; In: A = the error, C = the drive's letter, D = the track, E = the sector
;; Out: carry = set to go on, with zero = set to try again, or clear to ignore it; carry = clear for an error, with A =
;; it
AskAfterError = $02F7

;; Goes to <AskRoutine>.
;; In: AF, BC, DE, HL = what it takes
CallAskRoutine = $0332

;; Writes the text that asks for another disk to <AskText>.
;; In: C = the drive's letter
;; Out: HL = the text
MakeDiskText = $0338

;; Writes one of the texts of <DosTexts> to <AskText>.
;; In: A = its number, C = the drive's letter, D = the track, E = the sector
;; Out: HL = the text
MakeText = $033A

;; Writes one of the texts of <DosTexts>, with those that are in it.
;; In: A = its number, C = the drive's letter, D = the track, E = the sector, IX = the place
;; Out: IX = the place after it
AddText = $0349

;; Writes a character of a text, or what it stands for.
;; In: A = the character, C = the drive's letter, D = the track, E = the sector, IX = the place
;; Out: IX = the place after it
AddTextCode = $0365

;; Writes a digit of a number, but no zeros before it.
;; In: HL = the number, BC = the digit's weight, negative, D = 0 if there was no digit yet, or else '0'
;; Out: HL = the rest, D = the same for the next digit
AddDigit = $0392

;; Writes the drive's letter.
;; In: C = the letter, IX = the place
;; Out: IX = the place after it
AddDriveLetter = $03A7

;; Writes a character.
;; In: A = the character, IX = the place
;; Out: IX = the place after it
;; Keeps: AF, BC, DE, HL
AddCharacter = $03A8

;; The texts: one for each error up to 9, the one that asks for another disk, and then those of `DosText` that are parts
;; of others. <TEXT_NUMBER> marks the number of a text that is put in.
DosTexts = $03AE

.scope Basic48 continued

;; Makes a tone.
Beep = $03B5

;; BEEP.
BeepStatement = $03F8

;; Writes a block to the tape, with the routine's return for its end on the stack already.
SaveBlockWithReturn = $04C6

.endscope


;; The keys for <AskKeys>.
AskKeyTable = $04CC

;; What each of them means: 1 to try again, 2 to ignore the error, 0 to stop.
AskAnswers = $04D3

;; Divides DE by a power of 2.
;; In: DE = the number, A = the power
;; Out: DE = the result, A = 0
;; Keeps: BC, HL, IX
ShiftRight = $04D9

;; Multiplies DE by a power of 2.
;; In: DE = the number, A = the power
;; Out: DE = the result, A = 0
;; Keeps: BC, HL, IX
ShiftLeft = $04E3

;; Calls the routine at HL, as a CALL of this one.
;; In: HL = the routine
CallRoutine = $04EC

;; Makes a letter a capital.
;; In: A = a character
;; Out: A = the capital, or the character
;; Keeps: BC, DE, HL, IX
MakeCapital = $04ED

;; Makes the first drive there is the one for names without one, or A if there is none.
;; Out: carry = set if there is one
FindFirstDrive = $0500

;; Finds a file that is open for reading.
;; In: B = its number
;; Out: carry = set for one, with BC = its `FileBlock`; or else A = the error
;; Errors: <DosError::NOT_OPEN>, <DosError::BAD_PARAMETER>
GetFileToRead = $0514

;; Finds a file that is open for writing.
;; In: B = its number
;; Out: carry = set for one, with BC = its `FileBlock`; or else A = the error
;; Errors: <DosError::NOT_OPEN>, <DosError::BAD_PARAMETER>
GetFileToWrite = $051C

;; Finds an open file.
;; In: B = its number
;; Out: carry = set for one, with BC = its `FileBlock` and A = its <FileBlock::ACCESS>; or else A = the error
;; Errors: <DosError::NOT_OPEN>, <DosError::BAD_PARAMETER>
GetOpenFile = $0525

;; Finds the `FileBlock` for a file that isn't open yet, and clears it. One byte more is cleared: the next one's
;; <FileBlock::USER>.
;; In: B = its number
;; Out: carry = set if it worked, with BC = the `FileBlock`; or else A = the error
;; Keeps: DE, HL, IX
;; Errors: <DosError::NOT_OPEN> if it is open, <DosError::BAD_PARAMETER>
GetNewFile = $052F

.scope Basic48 continued

;; Ends the tape's work, and stops the program if SPACE is down.
TapeDone = $053F

.endscope


;; Finds a file's `FileBlock`.
;; In: B = its number
;; Out: carry = set if there is such a number, with BC = the `FileBlock` and A = its <FileBlock::ACCESS>; or else A =
;; the error
;; Keeps: DE, HL, IX
;; Errors: <DosError::BAD_PARAMETER>
GetFileBlock = $054B

.scope Basic48 continued

;; Reads a block from the tape, or compares it.
LoadBlock = $0556

.endscope


;; Tests that no file with this name is open.
;; In: BC = the `FileBlock` with the name
;; Out: carry = set if none is; or else A = the error
;; Errors: <DosError::FILE_IN_USE>
TestNotOpen = $0569

;; Tests that the open files with the same name, or on the same drive if either is <WHOLE_DRIVE>, only do what this one
;; lets others do.
;; In: BC = the `FileBlock`
;; Out: carry = set if so; or else A = the error
;; Keeps: BC
;; Errors: <DosError::FILE_IN_USE>
TestAccess = $0579

;; Writes what isn't on a drive's disk yet.
;; In: A = the drive's letter
;; Out: carry = set if it worked; or else A = the error
FlushDrive = $05C2

;; Writes what the open files of a drive have that isn't on its disk yet.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, IX
WriteOpenFiles = $05C9

;; Takes the record in a sector back from the files that use it, before the sector's buffer gets another one.
;; In: D = the drive's letter, HL = the sector's number
;; Out: carry = set if it worked; or else A = the error
ReturnRecord = $05F0

;; Opens a file, or makes a new one.
;;
;; E says what to do with a file of that name: 0 for an error, 1 to open it and read its header, 2 to open it without, 3
;; to rename it to `.BAK` and do what D says, 4 to delete it and do that. D is for a name without a file: 0 for an
;; error, 1 for a new file with a header, 2 for one without.
;; In: B = the file's number, C = <FileBlock::ACCESS>, D and E as above, HL = the name
;; Out: carry = set if it worked, with zero = set for a new file; or else A = the error
OpenFile = $062D

.scope EditorRom continued

;; Goes back to the editor after a report.
ContinueEditor = $067B

.endscope


;; Makes the file open.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Keeps: AF, BC, DE, IX
MarkOpen = $069D

;; Makes the first entry of a new file.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::FILE_IN_USE> if it isn't open for writing, <DosError::DIRECTORY_FULL>, or a disk's error
CreateFile = $06A9

;; Reads the first entry of a file, and tests that the disk can be written if the file is open for that.
;;
;; The file's attribute `P` should count too, but <TestReadOnly> gets the address of <FileBlock::ACCESS> here, not the
;; entry's. So it looks at <FileBlock::RECORD>, which is 0, and a read-only file can be opened for writing.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::NO_FILE>, or a disk's error
FindFirstEntry = $06C4

;; Makes the name with `.BAK` in <NameBlock>, and deletes the file that has it.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC
PrepareBackup = $06E0

;; Opens a drive as one file, which has its sectors from the first one to the end of the last block.
;; In: A = the drive's letter, B = the file's number, C = <FileBlock::ACCESS>
;; Out: carry = set if it worked; or else A = the error
OpenDrive = $0706

.scope EditorRom continued

;; Does what a key says.
DoKey = $0716

.endscope


;; Closes a file.
;; In: B = the file's number
;; Out: carry = set if it worked; or else A = the error, and the file is still open
CloseFile = $0740

;; Writes what a file has that isn't on the disk yet: its header, its data and its entry in the directory.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, IX
WriteFileOut = $074C

;; Closes a file without writing what isn't on the disk yet.
;; In: B = the file's number
;; Out: carry = set if it worked; or else A = the error
AbandonFile = $0761

.scope Basic48 continued

;; LOAD, VERIFY and MERGE, with the header made.
TapeStatementFromTape = $0761

.endscope


;; How a header starts: the name, the end of a text, and the issue of +3DOS.
HeaderStart = $078D

;; Writes a file's header with its length, if it has one. The place in the file stays.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
WriteHeader = $0797

;; Writes what changes in a header: the length, BASIC's bytes, and the sum.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
WriteHeaderData = $07AF

;; Writes some bytes of page 7 to a file.
;; In: BC = the `FileBlock`, HL = the bytes, E = how many
;; Out: carry = set if it worked, with HL = the place after them; or else A = the error
;; Keeps: BC, IX
WriteBytesHere = $07D2

;; Writes a new header, with 0 for its data.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
MakeHeader = $07DC

;; Reads a file's header, if it has one. If not, the file's end comes from the directory.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
ReadHeader = $0801

;; Works out a file's end from its entries in the directory: the end of its last record.
;;
;; The low byte of <HighestRecord> isn't cleared, though, but the highest one twice. So a file of fewer than 256
;; records can get too great a length: the low byte of the number from before counts as records.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked, with <FileBlock::END> = the end; or else A = the error
;; Errors: <DosError::FILE_TOO_BIG>, or a disk's error
FindFileEnd = $0859

;; Notes the end of an entry's records if it is the highest, for <ScanDirectory>.
;; In: BC = the `FileBlock`, HL = the entry
;; Out: carry = set, zero = clear, to go on
NoteFileEnd = $088D

;; Gives where a file's header has what BASIC keeps in it.
;; In: B = the file's number
;; Out: carry = set if it worked, with IX = the 8 bytes in page 7, and zero = set if the file has no header; or else A =
;; the error
GetHeader = $08B1

;; Changes what an open file is for. If it can't be, it stays as it was.
;;
;; <TestReadOnly> gets the address of <FileBlock::ACCESS> here, not the entry's. So bit 7 of <FileBlock::RECORD> counts,
;; and not the attribute `P`.
;; In: B = the file's number, C = the new <FileBlock::ACCESS>
;; Out: carry = set if it worked; or else A = the error
SetAccess = $08C3

.scope Basic48 continued

;; Puts a program's lines and variables, which are in the workspace, among those in memory.
MergeProgramMerge = $08CE

.endscope


;; Gives how much room a disk has left.
;; In: A = the drive's letter
;; Out: carry = set if it worked, with HL = the room in K; or else A = the error
GetFreeSpace = $08F2

;; Sets the user area for names without one.
;; In: A = the area, 0 to 15, or $FF to leave it
;; Out: carry = set if it worked, with A = the area; or else A = the error
;; Errors: <DosError::BAD_PARAMETER>
SetUser = $08FC

;; Sets the drive for names without one.
;; In: A = the drive's letter, or $FF to leave it
;; Out: carry = set if it worked, with A = the letter; or else A = the error
;; Errors: <DosError::NO_DRIVE>, <DosError::BAD_PARAMETER>
SetDrive = $090F

;; Deletes files.
;; In: HL = the name, which can have `?` and `*`
;; Out: carry = set if it worked; or else A = the error
DeleteFiles = $0924

;; Deletes the files with a `FileBlock`'s name.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
DeleteNamed = $092E

;; Deletes an entry with the name, for <ScanDirectory>.
;; In: BC = the `FileBlock`, HL = the entry, DE = its number, IX = the `DriveBlock`
;; Out: carry = set and zero = clear to go on; or else carry = clear and A = the error
DeleteEntry = $093B

;; Changes files' attributes. A file with one in both sets loses it.
;;
;; Bits 6 to 3 are the first four letters of the name, and bits 2 to 0 those of the type: `P`, `S` and `A`.
;; In: D = the ones to set, E = the ones to take away, HL = the name, which can have `?` and `*`
;; Out: carry = set if it worked; or else A = the error
SetAttributes = $0959

;; Renames a file.
;; In: DE = the new name, HL = the old name
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::OTHER_DRIVE>, <DosError::FILE_EXISTS>, <DosError::NO_FILE>, <DosError::BAD_NAME>,
;; <DosError::FILE_IN_USE>, <DosError::READ_ONLY_FILE>, or a disk's error
RenameFile = $096F

.scope Basic48 continued

;; SAVE, with the header made.
SaveFile = $0970

.endscope


;; Renames the file with a `FileBlock`'s name to the name in <NameBlock>.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
RenameNamed = $0983

;; Has a routine change the entries with a name, and writes the directory.
;; In: BC = the `FileBlock` with the name, HL = the routine, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::NO_FILE> if there was none, or the routine's
ChangeNotOpen = $09AD

;; Changes the attributes of an entry with the name, for <ScanDirectory>.
;; In: BC = the `FileBlock`, HL = the entry, DE = its number, IX = the `DriveBlock`
;; Out: carry = set and zero = clear to go on; or else carry = clear and A = the error
ChangeEntryAttributes = $09BF

;; Sets or clears the top bits of an entry's name. C stays as it is.
;; In: A = the attributes, HL = the entry, C = $FF to set them, or 0 to clear them
;; Keeps: DE, IX
ChangeBits = $09D8

;; Changes the name of an entry with the old one to that in <NameBlock>, for <ScanDirectory>.
;; In: BC = the old name's `FileBlock`, HL = the entry, DE = its number, IX = the `DriveBlock`
;; Out: carry = set and zero = clear to go on; or else carry = clear and A = the error
RenameEntry = $09F4

;; Reads some of a disk's files, in the order of their names. An entry has 13 bytes: the name, the type, and the size in
;; K.
;; In: B = how many entries there is room for, with the first, C = 1 for files with the attribute `S` too, or 0, DE =
;; the place, whose first entry is the one to start after, HL = the name, which can have `?` and `*`
;; Out: carry = set if it worked, with B = the entries, with the first one; or else A = the error
ReadCatalog = $0A19

;; Adds an entry to the catalog, for <ScanDirectory>.
;; In: BC = the name's `FileBlock`, HL = the entry, IX = the `DriveBlock`
;; Out: carry = set, zero = clear, to go on
;; Keeps: BC
AddFileToCatalog = $0A3D

;; Adds an entry to the catalog if it has the name, or its size to the file's if that is there.
;; In: BC = the name's `FileBlock`, HL = the entry, IX = the `DriveBlock`
AddEntry = $0A45

;; Compares two names, without their attributes.
;; In: DE = an entry of the catalog, HL = an entry of the directory
;; Out: carry = set if the catalog's is lower, zero = set if they are the same
;; Keeps: BC, DE, HL, IX
CompareEntries = $0AC9

;; Reads the name of one file.
;; In: HL = the name, up to <DOS_NAME_END>, BC = the `FileBlock` for it
;; Out: carry = set if it is right; or else A = the error
;; Keeps: BC, IX
;; Errors: <DosError::BAD_NAME>, also for one with `?` or `*`
ReadFileName = $0ADF

;; Reads a name that can be that of several files.
;; In: HL = the name, up to <DOS_NAME_END>, BC = the `FileBlock` for it
;; Out: carry = set if it is right; or else A = the error
;; Keeps: BC, IX
;; Errors: <DosError::BAD_NAME>
ReadFileNames = $0AF5

;; Reads what is before the colon: a user area, a drive's letter, or both.
;; In: A = the first character, HL = its place, BC = the `FileBlock`
;; Out: carry = set if it is right
ReadUserAndDrive = $0AF8

;; Reads a user area.
;; In: A = the first character, HL = its place, BC = the `FileBlock`
;; Out: carry = set if there is one, below 16
ReadUser = $0B02

;; Reads a drive's letter.
;; In: HL = the place, BC = the `FileBlock`
;; Out: carry = set if there is one
ReadDrive = $0B21

;; Makes a character a number.
;; In: A = the character
;; Out: carry = set for a digit, with A = 0 to 9
;; Keeps: BC, DE, HL, IX
GetDigit = $0B38

;; Reads a name.
;; In: HL = the name, BC = the `FileBlock`
;; Out: carry = set if it is right; A = <DosError::BAD_NAME>
;; Keeps: BC, IX
ReadName = $0B3F

;; Reads a name's parts into a `FileBlock`, or the usual ones for what isn't there. No name at all is one for every
;; file.
;; In: HL = the name, BC = the `FileBlock`
;; Out: carry = set if it is right
ReadNameParts = $0B47

.scope Basic48 continued

;; Prints a word or a user-defined graphic.
PrintTokenOrUser = $0B52

.endscope


;; Reads the name or the type.
;; In: A = the first character, HL = its place, BC = the target, E = the longest length
;; Out: carry = set if the text is at its end, or clear with A = the character after it or for one that is too long; BC
;; = the place after the target
ReadPart = $0B96

;; Writes `?`.
;; In: BC = the place, E = how many
;; Out: A = '?', BC = the place after them, E = 0
FillWithAny = $0BBC

;; Gives the next character that isn't a space.
;; In: HL = the character before
;; Out: carry = set if there is one, with A = it, HL = its place; clear at the end
;; Keeps: BC, DE, IX
GetNextNonSpace = $0BC5

;; Gives this character, or the next one that isn't a space.
;; In: HL = the place
;; Out: carry = set if there is one, with A = it, HL = its place; clear at the end
;; Keeps: BC, DE, IX
GetNonSpace = $0BC9

;; Gives the next character.
;; In: HL = the character before
;; Out: carry = set if there is one, with A = it as a capital, HL = its place, zero = set for a space; carry = clear at
;; the end, with zero = set
;; Keeps: BC, DE, IX
GetNextCharacter = $0BD3

;; Gives this character.
;; In: HL = the place
;; Out: carry = set if there is one, with A = it as a capital, zero = set for a space; carry = clear at the end, with
;; zero = set
;; Keeps: BC, DE, HL, IX
GetCharacter = $0BD8

;; Tests whether a character is in a list that ends with bit 7. A stays as it is.
;; In: A = the character, HL = the list
;; Out: carry = set if it is
;; Keeps: BC, DE, IX
FindCharacter = $0BE5

;; The characters that a name can't have, up to one with bit 7.
NameSeparators = $0BEF

.scope Basic48 continued

;; Prints a message from a table.
PrintMessage = $0C0A

.endscope


;; Has the directory of a file's drive read, if it isn't yet.
;; In: BC = the `FileBlock`
;; Out: carry = set if it worked, with IX = the `DriveBlock`; or else A = the error
;; Keeps: BC, DE, HL
LogInFile = $0C20

;; Has the directory of a drive read, if it isn't yet, and works out which blocks and entries are free.
;; In: A = the drive's letter
;; Out: carry = set if it worked, with IX = the `DriveBlock`; or else A = the error
;; Keeps: BC, DE, HL
LogInDrive = $0C27

;; Counts an entry of the directory, for <ScanDirectory>.
;; In: HL = the entry, DE = its number, BC = the highest entry in use before it
;; Out: BC = the highest entry in use, carry = set and zero = clear to go on
CountEntry = $0C61

;; Counts a free entry, or marks the blocks of one that is in use.
;; In: HL = the entry, DE = its number, BC = the highest entry in use before it
;; Out: BC = the highest entry in use
CountOrMark = $0C67

;; Makes the directory's last entry the last one that is looked at.
;; In: IX = the `DriveBlock`
;; Keeps: BC, DE, HL, IX
UseWholeDirectory = $0C74

;; Gets the entry for a record that is there.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::END_OF_FILE>, <DosError::MISSING_EXTENT>, or a disk's error
SelectEntry = $0C81

;; Gets an entry from the directory.
;; In: BC = the `FileBlock`, H = <FileBlock::EXTENT>, L = <FileBlock::MODULE>, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error, with <NO_ENTRY> set
;; Errors: <DosError::END_OF_FILE> if there is none, or a disk's error
ReadEntry = $0C8B

;; Gets the entry for a record that is to be written, or a new one.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::DIRECTORY_FULL>, <DosError::MISSING_EXTENT>, or a disk's error
SelectEntryToWrite = $0CA8

;; Gets an entry from the directory, or makes a new one.
;; In: BC = the `FileBlock`, H = <FileBlock::EXTENT>, L = <FileBlock::MODULE>, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::DIRECTORY_FULL>, or a disk's error
ReadOrMakeEntry = $0CBE

;; Writes a file's entry to the directory if it has changed.
;;
;; An error of <StoreEntry> or <WriteDriveSectors> isn't passed on: carry is set all the same, and the entry counts as
;; written.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC
;; Errors: <DosError::MISSING_EXTENT>, or a disk's error in the search
WriteEntry = $0CCA

;; Works out which entry has a record, and whether it is the one that the file has now.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: H = <FileBlock::EXTENT>, L = <FileBlock::MODULE>, carry = set if it is that one
;; Keeps: BC, DE, IX
GetExtent = $0D19

;; Copies a file's entry from the directory.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC
;; Errors: <DosError::END_OF_FILE> if there is none, or a disk's error
FindEntry = $0D4A

.scope Basic48 continued

;; Sets the temporary colors.
SetTemporaryColors = $0D4D

.endscope


;; Compares an entry's user area, name, extent and module, for <ScanDirectory>. $FF for the extent or the module is any.
;; In: BC = the `FileBlock`, HL = the entry, IX = the `DriveBlock`
;; Out: carry = set, zero = set if they are the same
;; Keeps: BC, DE, HL, IX
IsSameEntry = $0D60

.scope Basic48 continued

;; Clears the screen.
ClearScreen = $0D6B

;; Clears the lower screen.
ClearLowerScreen = $0D6E

.endscope


;; Compares an entry's user area and name, for <ScanDirectory>. An entry with the file's password counts too.
;; In: BC = the `FileBlock`, HL = the entry
;; Out: carry = set, zero = set if they are the same
;; Keeps: BC, DE, HL, IX
IsSameFileOrPassword = $0D84

;; Compares an entry's user area and name, for <ScanDirectory>.
;; In: BC = the `FileBlock`, HL = the entry
;; Out: carry = set, zero = set if they are the same
;; Keeps: BC, DE, HL, IX
IsSameFile = $0D8A

;; Compares two names, without their attributes. `?` in the first one is any character.
;; In: BC = the first one's `FileBlock`, HL = the second's entry
;; Out: zero = set if they are the same, with DE and HL = their extents
;; Keeps: BC, IX
CompareNames = $0D97

;; Calls a routine for each entry of a directory, up to the last one in use.
;;
;; The routine gets the entry at HL, <EntryBuffer>, its number in DE, the `DriveBlock` in IX, and in BC what it had
;; there the time before. It returns carry = set and zero = clear to go on. What it returns otherwise ends the scan.
;; In: HL = the routine, BC = what it gets, IX = the `DriveBlock`
;; Out: carry = set and zero = clear at the directory's end, or what the routine returned, with HL = <EntryBuffer>; or
;; carry = clear and A = the error if a sector can't be read; DE = the entry's number, BC = what the routine had
ScanDirectory = $0DAE

.scope Basic48 continued

;; Clears the whole screen, and starts printing at the top.
ClearAll = $0DAF

.endscope


;; Goes to <EntryRoutine> with <EntryBuffer>.
;; Out: HL = the entry
CallEntryRoutine = $0DED

;; Goes to the next entry of the directory.
;; In: DE = the number, IX = the `DriveBlock`
;; Out: DE = the next one, carry = set, with zero = clear, if it is after the last one in use
;; Keeps: BC, HL, IX
GoToNextEntry = $0DF5

;; Reads a sector of the directory. If its sum has changed, the disk is another one.
;; In: DE = an entry's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
;; Errors: <DosError::DISK_CHANGED>, or another of the disk's
ReadDirectorySector = $0DFF

;; Writes <EntryBuffer> to the directory's sector in the cache.
;; In: DE = the entry's number, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
StoreEntry = $0E34

;; Gives an entry's address in its sector, and the buffer for it.
;; In: A = the entry's number, HL = the sector
;; Out: HL = the entry, DE = <EntryBuffer>, IX = <ENTRY_SIZE>
;; Keeps: BC
GetEntryAddress = $0E6A

;; Adds up a sector of the directory, if it is one with a sum.
;; In: DE = the sector's number, B = the page, HL = the address, IX = the `DriveBlock`
;; Out: carry = clear if it has a sum, with A = the sum, HL = the place of the one that it had; carry = set if it has
;; none
;; Keeps: BC, DE, IX
SumDirectorySector = $0E7D

.scope Basic48 continued

;; Finds where the colors of a line are.
GetLineColors = $0E88

;; Finds where a line of the screen is.
GetLineAddress = $0E9B

.endscope


;; Tests whether a file can be changed.
;; In: HL = its entry
;; Out: carry = set if it can; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::READ_ONLY_FILE>
TestReadOnly = $0EBE

;; Makes all blocks free but the directory's.
;; In: IX = the `DriveBlock`
;; Keeps: BC, IX
ClearBlockMap = $0ECC

;; Makes a block free or used.
;; In: DE = the block, C = 0 for free, $FF for used, IX = the `DriveBlock`
;; Keeps: BC, DE, HL, IX
MarkBlock = $0EE9

;; Finds a free block, and uses it.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if there is one, with DE = its number; or else A = the error
;; Keeps: BC, HL, IX
;; Errors: <DosError::DISK_FULL>
GetFreeBlock = $0F0D

;; Makes the blocks of a file's entry free.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set
;; Keeps: BC, IX
FreeFileBlocks = $0F40

;; Makes the blocks of an entry free or used. Only a file's entry has blocks.
;; In: A = 0 for free, $FF for used, HL = the entry, IX = the `DriveBlock`
;; Out: carry = set
;; Keeps: BC, IX
MarkEntryBlocks = $0F43

;; Works out the size of an entry's blocks.
;; In: HL = the entry, IX = the `DriveBlock`
;; Out: HL = the size in K, carry = set
;; Keeps: BC, DE, IX
GetEntrySize = $0F75

.scope Basic48 continued

;; Puts a character in the line at the cursor, and leaves the mode.
InsertCharacterWithMode = $0F85

.endscope


;; Works out the size of some blocks.
;; In: HL = how many, IX = the `DriveBlock`
;; Out: HL = the size in K, zero = set for 0, carry = set
;; Keeps: BC, DE, IX
GetBlocksSize = $0F9A

;; Works out how much room a disk has left.
;; In: IX = the `DriveBlock`
;; Out: HL = the room in K, carry = set
CountFreeSpace = $0FA9

;; Gives where the map of blocks is.
;; In: IX = the `DriveBlock`
;; Out: HL = the map, DE = the last block's number
;; Keeps: AF, BC, IX
GetBlockMap = $0FC9

;; Keeps a free entry of the directory for a file. Which one is worked out when it is written.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if there is one; or else A = the error
;; Keeps: BC, DE, IX
;; Errors: <DosError::DIRECTORY_FULL>
KeepEntry = $0FD6

;; Finds a free entry of the directory for one that was kept.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked, with HL = <EntryBuffer>, DE = the entry's number; or else A = the error
;; Keeps: BC, IX
;; Errors: <DosError::MISSING_EXTENT>, or a disk's error
FindFreeEntry = $0FF6

;; Reads the state of the printer, 0 in bit 0 when it can take a character. Writes a character for it.
PrinterDataPort = $0FFD

;; Tests whether an entry is free, for <ScanDirectory>.
;; In: HL = the entry
;; Out: carry = set, zero = set if it is
;; Keeps: BC, DE, HL, IX
IsFreeEntry = $1033

;; Gives back an entry that was kept for a file.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
ReleaseEntry = $1038

;; Counts one more free entry.
;; In: IX = the `DriveBlock`
;; Out: carry = set
;; Keeps: A, BC, DE, HL, IX
AddFreeEntry = $1040

;; Looks for an entry's times, which are in the last of its record's four entries on some disks of CP/M.
;;
;; It looks from the entry on, but only the entry itself is at <EntryBuffer>, not those after it. So it finds none.
;; In: DE = the entry's number, HL = <EntryBuffer>
;; Out: zero = set if there are times, with HL = their place
FindTimes = $1049

;; Gives the place in a file.
;; In: B = the file's number
;; Out: carry = set if it worked, with E and HL = the place; or else A = the error
GetPosition = $1070

;; Gives the place in a file.
;; In: BC = the `FileBlock`
;; Out: E and HL = the place, carry = set
;; Keeps: BC, IX
ReadPosition = $1074

;; Gives where a file ends.
;; In: B = the file's number
;; Out: carry = set if it worked, with E and HL = the end; or else A = the error
GetEnd = $1079

;; Sets the place in a file.
;; In: B = the file's number, E and HL = the place
;; Out: carry = set if it worked; or else A = the error
SetPosition = $108C

;; Sets the place in a file.
;; In: BC = the `FileBlock`, E and HL = the place
;; Out: carry = set
;; Keeps: BC, IX
MovePosition = $1090

.scope Basic48 continued

;; Clears the edited line and the workspace.
ClearInput = $1097

.endscope


;; Adds a record's length to the place in a file.
;; In: BC = the `FileBlock`
;; Out: carry = set
;; Keeps: BC, IX
AdvanceRecord = $1099

;; Adds 1 to the place in a file.
;; In: BC = the `FileBlock`
;; Out: carry = set
;; Keeps: BC, IX
AdvanceByte = $109D

;; Adds a number to the place in a file.
;; In: A = the number, BC = the `FileBlock`
;; Out: carry = set
;; Keeps: BC, IX
AdvancePosition = $109F

;; Makes the place in a file its end if it is after that.
;; In: BC = the `FileBlock`
;; Keeps: AF, BC, IX
ExtendEnd = $10CC

.scope Basic48 continued

;; The keys that change the mode.
ReadKeyCapsLockOrMode = $10DB

.endscope


;; Reads bytes from a file.
;; In: B = the file's number, C = the page at $C000 for the bytes, DE = how many, with 0 for 65536, HL = where they go
;; Out: carry = set if it worked; or else A = the error, DE = how many are left
;; Errors: <DosError::END_OF_FILE>, <DosError::FILE_TOO_BIG>, <DosError::MISSING_EXTENT>, <DosError::NOT_OPEN>,
;; <DosError::BAD_PARAMETER>, or a disk's error
ReadFile = $10EA

;; Reads bytes, but only up to the file's end.
;; In: BC = the `FileBlock`, DE = how many, <DataPage> and <DataAddress> = where they go
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::END_OF_FILE>, or a disk's error
ReadUpToEnd = $1107

;; Reads bytes.
;; In: BC = the `FileBlock`, DE = how many, less 1, <DataPage> and <DataAddress> = where they go
;; Out: carry = set if it worked; or else A = the error
ReadBytes = $1134

;; Reads a byte to <DataAddress>.
;; In: BC = the `FileBlock`, DE = how many are left, less 1
;; Out: carry = set if it worked, with zero = set after the last one, DE = one less; or else A = the error
;; Keeps: BC
ReadToData = $1158

;; Reads a record to <DataAddress>.
;; In: BC = the `FileBlock`, DE = how many bytes are left, less 1
;; Out: carry = set if it worked, with zero = set after the last one, DE = 128 less; or else A = the error
;; Keeps: BC
ReadRecordToData = $1175

;; Reads a byte from a file.
;; In: B = the file's number
;; Out: carry = set if it worked, with C = the byte, zero = set for <SOFT_END>; or else A = the error
;; Errors: <DosError::END_OF_FILE>, <DosError::FILE_TOO_BIG>, <DosError::MISSING_EXTENT>, <DosError::NOT_OPEN>,
;; <DosError::BAD_PARAMETER>, or a disk's error
ReadByte = $11A8

;; Reads a byte, and goes on in the file.
;; In: BC = the `FileBlock`
;; Out: carry = set if it worked, with A = the byte; or else A = the error
;; Keeps: BC, DE, HL
ReadNextByte = $11CB

;; Writes bytes to a file.
;; In: B = the file's number, C = the page at $C000 for the bytes, DE = how many, with 0 for 65536, HL = where they are
;; Out: carry = set if it worked; or else A = the error, DE = how many are left
;; Errors: <DosError::DISK_FULL>, <DosError::DIRECTORY_FULL>, <DosError::FILE_TOO_BIG>, <DosError::MISSING_EXTENT>,
;; <DosError::END_OF_FILE> after the end of a drive that is open as one file, <DosError::NOT_OPEN>,
;; <DosError::BAD_PARAMETER>, or a disk's error
WriteFile = $11FE

;; Writes bytes.
;; In: BC = the `FileBlock`, DE = how many, <DataPage> and <DataAddress> = where they are
;; Out: carry = set if it worked; or else A = the error
WriteBytes = $121E

;; Writes a byte from <DataAddress>.
;; In: BC = the `FileBlock`, DE = how many are left, less 1
;; Out: carry = set if it worked, with zero = set after the last one, DE = one less; or else A = the error
;; Keeps: BC
WriteFromData = $1243

;; Writes a record from <DataAddress>.
;; In: BC = the `FileBlock`, DE = how many bytes are left, less 1
;; Out: carry = set if it worked, with zero = set after the last one, DE = 128 less; or else A = the error
;; Keeps: BC
WriteRecordFromData = $1261

;; Writes a byte to a file.
;; In: B = the file's number, C = the byte
;; Out: carry = set if it worked; or else A = the error
WriteByte = $1298

;; Writes a byte, and goes on in the file.
;; In: A = the byte, BC = the `FileBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL
WriteNextByte = $12A5

;; Tests a header's sum.
;; In: BC = the `FileBlock`
;; Out: carry = set if the header could be read, with zero = set if the sum is right; or else A = the error
TestHeaderSum = $12DE

;; Writes a header's sum, and goes to the byte after the header.
;; In: BC = the `FileBlock`
;; Out: carry = set if it worked; or else A = the error
WriteHeaderSum = $12E6

;; Adds up a header.
;; In: BC = the `FileBlock`
;; Out: carry = set if it could be read, with E = the sum of its first 127 bytes, D = its last one, A = the page, HL =
;; that one's address; or else A = the error
;; Keeps: BC
SumHeader = $12F7

;; Has a file use no record any more. If it has changed the sector, the cache notes that.
;; In: BC = the `FileBlock`, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
ReturnFileRecord = $132A

;; Gets the record at the place in a file, which can be a new one.
;; In: BC = the `FileBlock`
;; Out: carry = set if it worked, with <FileBlock::ADDRESS> and <FileBlock::PAGE> = where it is; or else A = the error
;; Keeps: BC
GetRecordToWrite = $134E

;; Finds a record of a file to be written, for <GetRecordToRead>.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the address; or else A = the error
SelectRecordToWrite = $135B

;; Finds a record of a file to be read, for <GetRecordToRead>.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the address; or else A = the error
SelectRecordToRead = $1374

;; Gets the record at the place in a file.
;; In: BC = the `FileBlock`
;; Out: carry = set if it worked, with <FileBlock::ADDRESS> and <FileBlock::PAGE> = where it is; or else A = the error
;; Keeps: BC
;; Errors: <DosError::END_OF_FILE>, <DosError::FILE_TOO_BIG>, <DosError::MISSING_EXTENT>, or a disk's error
GetRecordToRead = $137D

;; Gives the number of the record that a file has in the cache.
;; In: BC = the `FileBlock`
;; Out: DE = the number
;; Keeps: A, BC, HL, IX
GetFileRecord = $13D2

;; Gives the number of the record at the place in a file.
;; In: BC = the `FileBlock`
;; Out: carry = set if there can be one, with DE = the number; or else A = the error
;; Keeps: BC, HL, IX
;; Errors: <DosError::FILE_TOO_BIG>
GetPositionRecord = $13DC

;; Gets a record's sector for writing, with a new block if the entry has none there.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the record's address; or else A = the error
GetSectorToWrite = $13F0

.scope EditorRom continued

;; Finds the line of the program before a number.
GetLineBefore = $1418

.endscope


;; Reads a sector, or makes a new one in the cache.
;; In: zero = set for a new one, DE = the sector's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
ReadOrMakeSector = $141D

;; Gets a record's sector for reading.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the record's address; or else A = the error
GetSectorToRead = $1423

;; Works out which sector has a place in a block.
;; In: HL = the block, DE = the place in it, IX = the `DriveBlock`
;; Out: DE = the sector's number, HL = the place in the sector
;; Keeps: AF, BC, IX
GetBlockSector = $143C

;; Finds the block of a record in a file's entry.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: carry = set if there is one, with HL = its number; or else A = <DosError::END_OF_FILE>, HL = the place for the
;; number; DE = the record's place in the block
;; Keeps: BC, IX
GetBlock = $1459

;; Makes a record the last one of a file's entry.
;; In: BC = the `FileBlock`, DE = the record's number
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
SetLastRecord = $1493

;; Tests whether a record is before the end of a file's entry.
;; In: BC = the `FileBlock`, DE = the record's number
;; Out: carry = set if it is; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::END_OF_FILE>, or <DosError::FILE_TOO_BIG> if the entry ends after 65536 records
TestRecord = $14B0

;; Works out the number of the record after an entry's last one.
;; In: BC = the entry
;; Out: A, HL = the number
;; Keeps: BC, DE, IX
GetEntryEnd = $14C2

;; Finds a record of a drive that is open as one file, for <GetRecordToRead>.
;; In: BC = the `FileBlock`, DE = the record's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the address; or else A = the error
GetDriveSector = $14EB

;; Gives the cache's buffers in the pages.
;; Out: D = the first one's number, E = how many
GetCacheSize = $1530

;; Writes what is in the cache, and makes it anew.
;; In: D = the first buffer's number, E = how many
;; Out: carry = set if it worked; or else A = the error
ChangeCache = $1535

;; Makes the cache: the buffer in page 7, and up to 15 others.
;; In: D = the first other buffer's number, E = how many
;; Out: carry = set
InitializeCache = $1539

;; Looks for a sector in the cache.
;; In: BC = the sector's number, IX = the `DriveBlock`
;; Out: carry = set if it is there, with DE = the buffer, HL = the place with its address; or else A =
;; <DosError::UNCACHED>
;; Keeps: BC, IX
FindSector = $1582

;; Gives a buffer for a sector: a free one, or the one that wasn't used for the longest time.
;; In: BC = the sector's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with DE = the buffer, HL = the place with its address; or else A = the error
;; Keeps: BC, IX
;; Errors: <DosError::UNCACHED>, or a disk's error
GetBuffer = $15A5

.scope Basic48 continued

;; Makes the error `Invalid I/O device`.
InvalidDevice = $15C4

;; Waits for a key.
WaitForKey = $15D4

.endscope


;; Takes the records in a buffer back from the files, with <ReturnRecord>.
;; In: DE = the buffer
;; Keeps: BC, DE, HL, IX
ReturnBufferRecords = $15DB

.scope Basic48 continued

;; Prints a digit or a letter for a number.
PrintDigit = $15EF

.endscope


;; Gives a sector, and reads it if it isn't in the cache.
;; In: DE = the sector's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
ReadCachedSector = $15F4

.scope Basic48 continued

;; Makes a stream's channel the current one.
OpenChannel = $1601

.endscope


;; Gives a buffer for a sector that is to be written, without reading it.
;; In: DE = the sector's number, IX = the `DriveBlock`
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
MakeCachedSector = $160C

.scope Basic48 continued

;; Makes the channel at HL the current one.
OpenChannelSetChannel = $1615

.endscope


;; Notes that a sector in the cache isn't on the disk as it is there.
;; In: DE = the sector's number, BC = the `FileBlock` that changed it, or <DIRECTORY_OWNER>, IX = the `DriveBlock`
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
NoteSectorChanged = $1624

;; Takes the directory's sectors out of the cache if the disk wasn't used for two seconds, as it can be another one
;; then.
;; In: IX = the `DriveBlock`
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
DropOldDirectory = $1653

.scope Basic48 continued

;; Makes room in one of the areas.
MakeRoom = $1655

;; The end of <MakeRoom>: moves the bytes.
MakeRoomMove = $1661

;; Changes the pointers to the areas after a place.
MovePointers = $1664

.endscope


;; Takes a drive's sectors out of the cache, but not those that aren't on the disk yet.
;; In: IX = the `DriveBlock`
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
DropUnchanged = $166C

.scope Basic48 continued

;; Gets the number of a line, or of the one before it.
GetLineNumber = $1695

.endscope


;; Takes all of a drive's sectors out of the cache.
;; In: IX = the `DriveBlock`
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
DropDrive = $16A7

.scope Basic48 continued

;; Clears the workspace, with a new edited line.
ClearAfterProgram = $16B0

;; Clears the workspace.
ClearWorkspace = $16BF

;; Clears the calculator's stack.
ClearCalculator = $16C5

.endscope


;; Takes the sectors that a file has changed out of the cache.
;; In: BC = the `FileBlock`
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
DropFile = $16C6

.scope Basic48 continued

;; CLOSE #.
CloseStatement = $16E5

.endscope


;; Writes a buffer's sector if it has changed, and all others of its drive that have.
;; In: DE = the buffer
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
WriteBuffer = $16EC

;; Writes all sectors that have changed.
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
WriteCache = $1706

;; Writes a drive's sectors that have changed, in the order of their numbers.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
WriteDriveSectors = $1719

.scope Basic48 continued

;; OPEN #.
OpenStatement = $1736

.endscope


;; Looks for a sector of a drive that has changed, and whose number isn't higher than BC.
;; In: DE = the buffer before, or <UsedBuffers>, BC = the number, IX = the `DriveBlock`
;; Out: zero = clear if there is one, with DE = the buffer, BC = the sector's number; carry = set
FindChanged = $173A

;; Writes a buffer's sector.
;; In: DE = the buffer, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: DE
WriteBufferSector = $1762

;; Reads a buffer's sector.
;; In: DE = the buffer, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
ReadBufferSector = $1778

;; Gives what the disk's routines take for a buffer.
;; In: DE = the buffer, IX = the `DriveBlock`
;; Out: B = the page, HL = the address, D = the track, E = the sector
GetBufferSector = $1785

;; Gives the first free buffer.
;; Out: DE = the buffer, zero = set if there is none, HL = <FreeBuffers>, carry = set
GetFirstFree = $1798

;; Gives the buffer whose address is in a place. HL stays as it is.
;; In: HL = the place
;; Out: DE = the buffer, zero = set if there is none, carry = set
;; Keeps: BC, IX
GetNextBuffer = $179B

;; Tests whether a buffer is its list's last one. DE stays as it is.
;; In: DE = the buffer
;; Out: zero = set if it is
;; Keeps: BC, HL, IX
IsLastBuffer = $17A3

;; Moves a buffer to the start of the free list. DE stays as it is.
;; In: DE = the buffer, HL = the place with its address
;; Out: HL = <FreeBuffers>
;; Keeps: BC, IX
MakeFree = $17AA

;; Moves a buffer to the start of the used list. DE stays as it is.
;; In: DE = the buffer, HL = the place with its address
;; Out: HL = <UsedBuffers>
;; Keeps: BC, IX
MakeUsed = $17B2

;; Takes a buffer out of its list. DE stays as it is.
;; In: DE = the buffer, HL = the place with its address
;; Keeps: BC, IX
TakeOut = $17C3

;; Sets the drives A and B up. B is unit 1, if there is one.
;; Out: carry = set
InitializeDrives = $17D0

;; The end of A's `DriveBlock`, from <DriveBlock::STATE> on.
DriveAState = $17F6

;; The end of B's `DriveBlock`, from <DriveBlock::STATE> on.
DriveBState = $180B

;; Sets drive M up, empty. With fewer than four buffers there is none.
;; In: H = its first buffer, L = how many it has
;; Out: carry = set
InitializeDriveM = $1820

.scope Basic48 continued

;; LIST, with the line's number on the calculator's stack.
ListStatementFromNumber = $1825

.endscope


;; The end of M's `DriveBlock`, from <DriveBlock::STATE> on.
DriveMState = $1830

;; The routines of drive M, which needs none.
;; Out: carry = set
DoNothing = $1845

;; Gives a drive's `DriveBlock`.
;; In: A = the drive's letter
;; Out: carry = set if there is one, with IX = its address; or else A = the error
;; Keeps: BC, DE
;; Errors: <DosError::BAD_PARAMETER>, <DosError::NO_DRIVE>
GetDriveBlock = $1847

;; Gives a drive's `DriveBlock`.
;; In: A = the drive's letter, as a capital
;; Out: carry = set if there is one, with IX = its address; or else A = the error
;; Keeps: BC, DE, HL
;; Errors: <DosError::BAD_PARAMETER>, <DosError::NO_DRIVE>
FindDriveBlock = $184D

;; Gives a drive's `DriveBlock`, and finds out the disk's format if the drive isn't logged in.
;; In: A = the drive's letter
;; Out: carry = set if it worked, with IX = the `DriveBlock`; or else A = the error
;; Keeps: BC, DE, HL
CheckDrive = $1871

;; Finds out a disk's format, if it isn't fixed.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
LogInFormat = $1887

;; Logs a drive out if its disk can be another one: when no file is open, and it wasn't used for two seconds.
;; In: IX = the `DriveBlock`
LogOutOld = $188F

;; Logs a drive out, and takes its sectors out of the cache.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::DRIVE_IN_USE> if a file is open
LogOut = $189D

;; Tests whether a drive was used in the last two seconds, and notes the time. A disk can't be changed that fast.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it was, or if the disk can't be changed
;; Keeps: BC, DE, HL, IX
IsSameDisk = $18AB

.scope Basic48 continued

;; Skips a number's five bytes.
SkipNumber = $18B6

.endscope


;; Tests whether a disk can be written.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it can; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::WRITE_PROTECTED>, <DosError::NOT_READY>, <DosError::UNSUITABLE_MEDIA>
TestWritable = $18F3

;; Tests whether a disk can be written.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it can; or else A = the error
TestFloppyWritable = $18FD

;; Has the user change the disk if unit 0 is the drives A and B, and has the other one's.
;; In: IX = the `DriveBlock`
;; Out: C = the unit
;; Keeps: B, DE, HL, IX
SelectDisk = $1918

.scope Basic48 continued

;; Prints a digit of a number, by subtracting the digit's place.
PrintPlace = $192A

.endscope


;; Calls <ChangeDiskRoutine>.
;; In: A = the drive's letter
;; Out: HL = the text, for the routine; C = the letter
AskForOtherDisk = $1937

;; Makes drive B unit 0 or 1.
;; In: C = the unit, HL = the routine that asks for a disk to be changed, for unit 0
;; Out: carry = set if it worked, with HL = the routine before, or 0; or else A = the error
;; Errors: <DosError::DRIVE_IN_USE>
MapDriveB = $1943

.scope Basic48 continued

;; Finds a program line.
FindLine = $196E

.endscope


;; Reads a sector of drive A or B.
;; In: B = the page, HL = the address, D = the track, E = the sector, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
ReadFloppySector = $197C

;; Writes a sector of drive A or B.
;; In: B = the page, HL = the address, D = the track, E = the sector, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
WriteFloppySector = $1982

;; Finds out the format of the disk in drive A or B, and tests that +3DOS can use it.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::UNKNOWN_FORMAT>, or a disk's error
LogInFloppy = $1988

.scope Basic48 continued

;; Finds a statement in a line.
FindStatement = $198B

;; Finds the next line or variable.
FindNext = $19B8

.endscope


;; Works out which sector of a disk has a record. Records are counted from the directory's start.
;; In: DE = the record's number, IX = the `DriveBlock`
;; Out: DE = the sector's number, from the disk's start
;; Keeps: BC, HL, IX
GetRecordSector = $19C0

;; Works out the track of a sector.
;; In: DE = the sector's number, IX = the `DriveBlock`
;; Out: D = the track, E = the sector on it
;; Keeps: BC, HL, IX
GetTrackSector = $19DF

.scope Basic48 continued

;; Takes out what is from DE to HL.
ReclaimUpTo = $19E5

;; Takes bytes out of an area.
Reclaim = $19E8

;; Gets the number of the edited line.
GetEditedLineNumber = $19FB

.endscope


;; Calls <DriveBlock::LOG_IN>, and asks what to do about an error.
;; In: IX = the `DriveBlock`
;; Out: carry = set if it worked, or if the user ignores the error; or else A = the error
LogInWithRetry = $19FE

;; Calls <DriveBlock::READ>, and asks what to do about an error.
;; In: B = the page, HL = the address, D = the track, E = the sector, IX = the `DriveBlock`
;; Out: carry = set if it worked, or if the user ignores the error; or else A = the error
ReadWithRetry = $1A0A

;; Calls <DriveBlock::WRITE>, and asks what to do about an error.
;; In: B = the page, HL = the address, D = the track, E = the sector, IX = the `DriveBlock`
;; Out: carry = set if it worked, or if the user ignores the error; or else A = the error
WriteWithRetry = $1A13

.scope Basic48 continued

;; Prints a line's number.
PrintLineNumber = $1A1B

.endscope


;; Goes to <SectorRoutine>.
CallSectorRoutine = $1A2E

;; Turns the motor off, and asks what to do about an error.
;; In: A = the error, D = the track, E = the sector, IX = the `DriveBlock`
;; Out: AF = what <AskAfterError> gives
;; Keeps: BC, DE, HL, IX
AskToRetry = $1A34

;; Gives drive M's buffers.
;; Out: H = the first one, L = how many
;; Keeps: BC, DE, IX
GetDriveMSize = $1A48

;; Changes drive M's buffers. Its files are gone.
;; In: H = the first one, L = how many
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::DRIVE_IN_USE>
SetDriveMSize = $1A52

;; Makes drive M anew. With fewer than four buffers there is none.
;; In: H = the first one, L = how many
;; Out: carry = set
MakeDriveM = $1A5D

.scope EditorRom continued

;; Takes the line with the machine's name from the screen.
ClearBanner = $1A8E

.endscope


;; The specification of drive M's format, as in <DiskFormats>: tracks of one sector, and blocks of 1K. <MakeDriveM> puts
;; the tracks in.
DriveMFormatStart = $1AAE

;; Gives where a sector of drive M is.
;; In: DE = the sector's number, IX = the `DriveBlock`
;; Out: carry = set if there is one, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
;; Errors: <DosError::SEEK_FAIL>
GetDriveMSector = $1AB6

;; Loads the first sector of the disk in drive A to $FE00, and starts it at $FE10, if the sum of its bytes is 3.
;;
;; It has RAM everywhere: the pages 4, 7, 6 and 3. Interrupts are off, and the stack is below $FE00.
;; Out: only if it didn't work: carry = clear, A = the error
;; Errors: <DosError::NOT_BOOTABLE>, <DosError::DRIVE_IN_USE> if a file on it is open, <DosError::NO_DRIVE>, or a
;; disk's error
StartDisk = $1ACE

;; What runs below the sector, in page 3: takes the ROMs away, and starts the program.
;; In: BC = <PlusPort>, A = the bits for it
BootSwitch = $1B22

;; Makes the command that formats a track.
;; In: B = the page, HL = the sectors' identifiers, D = the track, E = the byte for the sectors, C = the unit, IX = the
;; `DriveBlock`
MakeFormatCommand = $1B30

;; Makes the command that compares a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the `DriveBlock`
MakeCompareCommand = $1B50

;; Makes the command that reads a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the `DriveBlock`
MakeReadCommand = $1B5B

;; Makes the command that writes a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the `DriveBlock`
MakeWriteCommand = $1B62

;; Makes the part that all commands have.
;; In: A = the command, B = the page, HL = the address, C = the unit, D = the track, IX = the `DriveBlock`
;; Out: B = the head, C = the unit and the head in bit 2, D = the drive's track
;; Keeps: E, IX
StartCommand = $1B9C

;; Works out which track and head of the drive a track is.
;; In: C = the unit, D = the track, IX = the `DriveBlock`
;; Out: B = the head, C = the unit and the head in bit 2, D = the drive's track
;; Keeps: E, HL, IX
GetDriveTrack = $1BB5

;; Sets a routine that changes the sectors' identifiers, for a disk that has others.
;;
;; It gets the track in D, the head in B and the sector's number in E, and returns them.
;; In: A = 0 for none, HL = the routine
;; Out: HL = the routine before, or 0
SetEncoder = $1BDA

;; Reads the first bytes of a sector.
;; In: A = how many, B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
ReadSectorStart = $1BE9

.scope Basic48 continued

;; Ends a statement while the syntax is checked.
EndOfStatement = $1BEE

.endscope


;; Has the controller read the first bytes of a sector.
;; Out: HL = <ResultCount>, A = the first result
ReadStartOnce = $1BF9

;; Reads a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
ReadSector = $1BFF

;; Has the controller read.
;; Out: HL = <ResultCount>, A = the first result
ReadOnce = $1C07

;; Writes a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
WriteSector = $1C0D

;; Compares a sector with the memory.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked, with zero = set if they are the same; or else A = the error
CheckSector = $1C16

.scope Basic48 continued

;; Reads a variable to assign to.
VariableToAssign = $1C1F

.endscope


;; Formats a track.
;; In: B = the page, HL = four bytes for each sector: its track, head, number and size, D = the track, E = the byte for
;; the sectors, C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
FormatTrack = $1C24

;; Has the controller write.
;; Out: HL = <ResultCount>, A = the first result
WriteOnce = $1C30

;; Reads the identifier of the next sector on a track.
;; In: D = the track, C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked, with A = the sector's number; or else A = the error; HL = <ResultCount>
ReadSectorId = $1C36

;; Has the controller read an identifier.
;; In: D = the track, C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
ReadAnyId = $1C41

;; Has the controller read an identifier, once.
;; Out: HL = <ResultCount>, A = the first result
ReadIdOnce = $1C49

;; Has the controller do something, with the motor on.
;; In: HL = the routine, C = the unit and the head in bit 2, D = the drive's track, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
DoCommand = $1C4F

.scope Basic48 continued

;; Reads an expression, and assigns it.
AssignExpression = $1C56

.endscope


;; The specifications of the formats that +3DOS knows: that of the +3 and the PCW, the CPC's system and data disks, and
;; the PCW's with two sides of 80 tracks.
;;
;; The bytes are the number of the format, the sides as in <DriveBlock::SIDES>, the tracks of a side, the sectors of a
;; track, the sectors' size as in <DriveBlock::SECTOR_SHIFT>, the tracks before the directory,
;; <DriveBlock::BLOCK_SHIFT>, the blocks of the directory, and the two gaps' lengths. A disk of the +3 has them at the
;; start of its first sector.
DiskFormats = $1C58

.scope Basic48 continued

;; Reads a loop's variable.
LoopVariable = $1C6C

;; Reads two numbers.
GetTwoNumbers = $1C7A

.endscope


;; Finds out the format of a disk.
;;
;; The number of a sector tells a CPC's disks. The others have the specification in the first sector, or its first bytes
;; are all the same for the +3's own.
;; In: C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked, with A = the format's number, DE = 1 more than a map with two bits for a block takes,
;; HL = 4 bytes for each entry of the directory; or else A = the error
;; Errors: <DosError::UNKNOWN_FORMAT>, <DosError::UNSUITABLE_MEDIA>, or a disk's error
LogIn = $1C80

.scope Basic48 continued

;; Reads a number.
GetNumber = $1C82

;; Reads a string.
GetString = $1C8C

;; Reads colors and a point.
ColorsAndPoint = $1CBE

.endscope


;; Sets one of the formats that +3DOS knows.
;; In: A = its number, IX = the `DriveBlock`
;; Out: carry = set if it worked, as <MakeDriveBlock>; or else A = the error
;; Errors: <DosError::UNKNOWN_FORMAT>
SelectFormat = $1CDB

.scope Basic48 continued

;; Reads a number, or 0 where a statement ends.
GetNumberOrZero = $1CDE

;; Makes the number 0.
GetNumberOrZeroZero = $1CE6

;; STOP.
StopStatement = $1CEE

.endscope


;; Fills a `DriveBlock` from the specification of a format, but not what +3DOS adds to it.
;; In: HL = the specification, IX = the `DriveBlock`
;; Out: carry = set, A = the format's number, DE = 1 more than a map with two bits for a block takes, HL = 4 bytes for
;; each entry of the directory
;; Keeps: BC, IX
MakeDriveBlock = $1CEE

.scope Basic48 continued

;; FOR, with the variable, the limit and the step read.
ForStatementReorder = $1D16

.endscope


;; Fills the part of a `DriveBlock` that CP/M has too, from the specification of a format.
;; In: HL = the specification, IX = the `DriveBlock`
;; Out: carry = set, A = the format's number, DE = 1 more than a map with two bits for a block takes, HL = 4 bytes for
;; each entry of the directory
;; Keeps: BC, IX
MakeShortDriveBlock = $1D30

.scope Basic48 continued

;; Finds a word in the program.
FindKeyword = $1D86

;; NEXT.
NextLoop = $1DAB

.endscope


;; Tests whether a drive can have the disk's format.
;; In: A = the format's number, C = the unit, IX = the `DriveBlock`
;; Out: carry = set if so, with A as it was; or else A = the error
;; Errors: <DosError::UNSUITABLE_MEDIA>, or a disk's error
TestDriveFits = $1DEE

;; Finds out from a disk what a drive is, if that isn't known yet: how many tracks it has, and how many sides.
;; In: C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it worked, with HL = the unit's bytes at <UnitStates>; or else A = the error
FindOutDrive = $1E10

.scope Basic48 continued

;; Passes by what DATA or DEF FN has.
PassBy = $1E39

;; RESTORE.
RestoreStatement = $1E42

;; RESTORE, for the line in BC.
RestoreStatementToLine = $1E45

;; RANDOMIZE.
RandomizeStatement = $1E4F

;; CONTINUE.
ContinueProgram = $1E5F

.endscope


;; Tests that a disk can be written in a drive: not one of 40 tracks in a drive of 80.
;; In: C = the unit, IX = the `DriveBlock`
;; Out: carry = set if it can; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::UNSUITABLE_MEDIA>
TestUnsuitable = $1E65

.scope Basic48 continued

;; GO TO.
GoToStatement = $1E67

.endscope


;; Gives what is known of a unit.
;; In: C = the unit
;; Out: A = the bits <HAS_ONE_SIDE> to <HAS_80_TRACKS>
;; Keeps: BC, DE, IX
GetEquipment = $1E75

.scope Basic48 continued

;; OUT.
OutStatement = $1E7A

.endscope


;; Sets how often a sector is tried.
;; In: A = the number, from 1 on
;; Keeps: AF, BC, DE, HL, IX
SetRetries = $1E7C

.scope Basic48 continued

;; POKE.
PokeStatement = $1E80

.endscope


;; Tries a command until it works, or for <RetryCount> times.
;; In: HL = the routine, C = the unit and the head, D = the drive's track, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error
TryCommand = $1E80

.scope Basic48 continued

;; Gets a number from the calculator's stack, as a word.
GetWord = $1E99

.endscope


;; Goes to the track, and does a command once. Before every fourth try the head goes to track 0 and back, but before
;; every eighth to the last track and back.
;; In: B = how many tries are left, HL = the routine, C = the unit and the head, D = the drive's track, IX = the
;; `DriveBlock`
;; Out: zero = set to stop, with carry = set if it worked, or A = the error; zero = clear to try again, with A = the
;; error
;; Keeps: DE, HL, IX
TryOnce = $1EB0

;; Tests whether there is a unit 1. A drive that isn't there is neither ready nor write protected.
;; Out: carry = set if there is one
;; Keeps: BC, DE, IX
TestDriveB = $1EDD

;; Gives a drive's status: the controller's third status byte.
;; In: C = the unit, and the head in bit 2
;; Out: A = the status
;; Keeps: BC, DE, IX
GetDriveStatus = $1EE9

;; Calls the routine at HL, as a CALL of this one.
;; In: HL = the routine
CallDriverRoutine = $1EF2

;; Works out a power of 2, less 1.
;; In: A = the power
;; Out: A = the result
;; Keeps: C, DE, HL, IX
GetMask = $1EF3

;; Multiplies HL by a power of 2.
;; In: HL = the number, B = the power
;; Out: HL = the result
;; Keeps: C, DE, IX
ShiftHlLeft = $1EFD

;; Divides HL by a power of 2.
;; In: HL = the number, B = the power
;; Out: HL = the result
;; Keeps: C, DE, IX
ShiftHlRight = $1F04

.scope Basic48 continued

;; Tests whether there is room.
TestRoom = $1F05

.endscope


;; The times of the +3's drive: those from <MotorOnTime> to <StepTime>, and two bytes for the controller: how long the
;; head stays loaded after a command, in units of 32 milliseconds, and how long it takes to load.
DriveTimes = $1F20

;; Tests whether there is a disk controller, as the +2A has none.
;; Out: carry = set if there is one
;; Keeps: BC, DE, HL, IX
TestInterface = $1F27

;; Sets the disk driver up.
InitializeDriver = $1F32

.scope Basic48 continued

;; PAUSE.
PauseStatement = $1F3A

.endscope


;; Sets the drives' times.
;; In: HL = seven bytes, as <DriveTimes>
SetTimes = $1F47

;; Gives what is known of a unit.
;; In: C = the unit
;; Out: HL = its bytes at <UnitStates>
;; Keeps: BC, DE, IX
GetUnitState = $1F6A

;; Moves a drive's head to a track, if it isn't there.
;;
;; If the head doesn't get to track 0, but does get to the last track, carry is set too, though the head isn't on the
;; track that was asked for.
;; In: C = the unit, D = the drive's track, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error, zero = set
;; Keeps: C, DE, HL, IX
;; Errors: <DosError::SEEK_FAIL>, <DosError::NOT_READY>
SeekTrack = $1F76

;; Moves a drive's head to a track, with up to <RetryCount> tries.
;;
;; If the head doesn't get to track 0, but does get to the last track, carry is set too, though the head isn't on the
;; track that was asked for.
;; In: C = the unit, D = the drive's track, HL = the unit's bytes at <UnitStates>, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error, zero = set
TrySeek = $1F7F

;; Moves a drive's head to track 0, with a second try, as the controller gives up after 77 steps.
;; In: C = the unit, HL = the unit's bytes at <UnitStates>, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error, zero = set if the drive isn't ready
;; Keeps: BC, DE, HL, IX
GoToTrackZero = $1FB7

;; Has the controller move a drive's head to track 0.
;; In: C = the unit, HL = the unit's bytes at <UnitStates>, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error, zero = set if the drive isn't ready
;; Keeps: BC, DE, HL, IX
Recalibrate = $1FBB

;; Moves a drive's head to the disk's last track.
;; In: C = the unit, HL = the unit's bytes at <UnitStates>, IX = the `DriveBlock`
;; Out: D = the track, and as <StepToTrack>
GoToLastTrack = $1FD7

;; Has the controller move a drive's head to a track.
;; In: C = the unit, D = the drive's track, HL = the unit's bytes at <UnitStates>, IX = the `DriveBlock`
;; Out: carry = set if it worked; or else A = the error, zero = set if the drive isn't ready
;; Keeps: BC, DE, HL, IX
StepToTrack = $1FDB

.scope Basic48 continued

;; Prints the items of PRINT.
PrintItems = $1FDF

.endscope


;; The +2A's and +3's other register: <RAM_ONLY>, <ROM_HIGH>, <MOTOR_ON> and <PRINTER_STROBE>. <PlusSwitch> has what was
;; written.
;; Also: BANK2 (SPECP3)
PlusPort = $1FFD

;; Waits.
;; In: A = how many milliseconds
;; Out: A = 0, L = 0
;; Keeps: BC, DE, H, IX
WaitMilliseconds = $201C

;; Tests how a seek ended.
;; In: C = the unit, HL = <ResultCount>, with the results of <GetInterruptStatus> after it
;; Out: carry = set if it worked; or else A = the error, zero = set if the drive isn't ready
;; Errors: <DosError::SEEK_FAIL>, <DosError::NOT_READY>
TestSeek = $2025

.scope Basic48 continued

;; Tests whether the PRINT items or the statement are at an end.
TestPrintEndOrStatementEnd = $2048

.endscope


;; Makes an error of a command's results.
;; In: C = the unit and the head, HL = <ResultCount>, with the results after it
;; Out: zero = set to stop, with carry = set if it worked, or A = the error; zero = clear to try again, with A = the
;; error
;; Keeps: BC, DE, IX
TestResults = $204A

;; Asks the controller for ended seeks until there are no more.
;; Keeps: AF, BC, DE, HL, IX
ClearInterrupts = $206F

.scope Basic48 continued

;; Reads a `#` and a stream, and makes it the current one.
SelectStream = $2070

.endscope


;; Asks the controller how a seek ended.
;; In: HL = <ResultCount>
;; Out: HL = <ResultCount>, A = the first result
;; Keeps: BC, DE, HL, IX
GetInterruptStatus = $2080

;; Asks the controller for a drive's status.
;; In: C = the unit, and the head in bit 2
;; Out: HL = <ResultCount>, A = the first result
;; Keeps: BC, DE, IX
ReadDriveStatus = $2087

;; Reads the results of a command.
;; Out: HL = <ResultCount>, A = the first result
;; Keeps: BC, DE, IX
ReadResults = $2090

.scope Basic48 continued

;; INPUT, after its items.
InputStatementFinish = $20A0

.endscope


;; Does a command that reads, but keeps only the first bytes.
;; In: HL = the command, a `ControllerBlock`
;; Out: HL = <ResultCount>, A = the first result
ReadStartController = $20BA

.scope Basic48 continued

;; INPUT, without its start.
InputStatementNextItem = $20C1

.endscope


;; Does a command that reads.
;; In: HL = the command, a `ControllerBlock`
;; Out: HL = <ResultCount>, A = the first result
ReadController = $20C3

;; Does a command that writes, and waits until the head is off.
;; In: HL = the command, a `ControllerBlock`
;; Out: HL = <ResultCount>, A = the first result
WriteController = $20CC

;; Sends a command to the controller, but not its last byte, as the data has to follow that fast. Interrupts are off
;; after it.
;; In: HL = the command, a `ControllerBlock`
;; Out: A = the last byte, HL = the data's address, D = what <BankPort> gets for the page, E = the low byte of the
;; data's length, BC = <BankPort>
SendCommand = $20DE

;; Has the controller read a sector's identifier.
;; In: A = <DriveBlock::COMMAND_BITS>, C = the unit and the head
;; Out: HL = <ResultCount>, A = the first result
ReadId = $2103

;; Sends a byte to the controller, if it takes one.
;; In: A = the byte
;; Keeps: BC, DE, HL, IX
SendByte = $2114

;; Turns the drives' motors on, and waits until they run, if they were off.
;; Keeps: AF, BC, DE, HL, IX
MotorOn = $212B

;; Has the interrupt turn the motors off after <MotorOffTime>.
;; Keeps: AF, BC, DE, HL, IX
StartMotorTimer = $2150

;; Turns the motors off.
;; Keeps: AF, BC, DE, HL, IX
MotorOff = $2164

;; Sets <PlusPort>, and notes it in <PlusSwitch>.
;; In: A = the value
;; Keeps: A, BC, DE, HL, IX
SetPlusPort = $2173

;; Sends a command's last byte, and reads the first bytes of its data. The others are read and lost.
;; In: A, BC, DE, HL = what <SendCommand> gives
ReadStartData = $2185

;; Sends a command's last byte, and reads its data.
;; In: A, BC, DE, HL = what <SendCommand> gives
ReadData = $21B7

;; Sends a command's last byte, and writes its data.
;; In: A, BC, DE, HL = what <SendCommand> gives
WriteData = $21D4

.scope Basic48 continued

;; Sends a color's control character and its operand.
TakeTemporaryColorSend = $21FC

;; BORDER.
BorderStatement = $2294

.endscope


;; The character of each key, by its number from <ScanKeys>: a letter as a capital.
KeyCharacters = $229E

.scope Basic48 continued

;; Finds the byte of a dot on the screen.
GetDotAddress = $22AA

.endscope


;; The letters' characters after the extended mode's key.
ExtendedLetters = $22C5

.scope Basic48 continued

;; PLOT.
PlotStatement = $22DC

.endscope


;; The letters' characters in the extended mode, with a shift key.
ExtendedShiftLetters = $22DF

.scope Basic48 continued

;; Plots a dot, without a note of where.
PlotStatementPlotUnrecorded = $22E9

.endscope


;; The digits' keys' codes with CAPS SHIFT.
ShiftDigits = $22F9

;; The letters' characters with SYMBOL SHIFT.
SymbolLetters = $2303

;; The digits' characters in the extended mode, with SYMBOL SHIFT.
ExtendedSymbolDigits = $231D

;; Finds the keys that are down.
;;
;; A key's number is from 0 to $27, its place in <KeyCharacters>. CAPS SHIFT is <CAPS_SHIFT_KEY> and SYMBOL SHIFT is
;; <SYMBOL_SHIFT_KEY>.
;;
;; Out: E = the key's number, or $FF for none; D = the shift key's with it, or $FF for none; zero = clear if there
;; are more than two keys, or two and neither of them a shift key
;; Keeps: IX
;; Also: KEY_SCAN (SPECROM)
ScanKeys = $2327

.scope Basic48 continued

;; CIRCLE, with the numbers read.
CircleStatementDraw = $232D

.endscope

.scope ScanKeys

;; Also: KEY_LINE (SPECROM)
NextRow = $232F

;; Also: KEY_3KEYS (SPECROM)
NextKey = $2338

;; Also: KEY_BITS (SPECROM)
FindKey = $233A

;; Also: KEY_DONE (SPECROM)
RowDone = $2344

.endscope


;; Reads the keyboard, for the interrupt: a new key's character, or one that repeats, goes to <LastKey>, and
;; <NEW_KEY> of <Flags> says so.
;;
;; There are two <KeySlots>, so that a key can go down before the last one is up. A slot is free with $FF in it, and
;; becomes so when its key has been up for five interrupts.
;; Also: KEYBOARD (SPECROM)
ReadKeyboard = $2358

.scope ReadKeyboard

;; Also: K_ST_LOOP (SPECROM)
NextSlot = $235F

;; Also: K_CH_SET (SPECROM)
SlotDone = $236A

;; Also: K_NEW (SPECROM)
NewKey = $238A

.endscope

.scope Basic48 continued

;; DRAW with an angle, with the numbers read.
DrawStatementDrawArc = $2394

.endscope

.scope ReadKeyboard continued

;; Also: K_END (SPECROM)
Store = $23A1

;; Also: K_REPEAT (SPECROM)
Repeat = $23A9

.endscope


;; Gets the main character of the keys that <ScanKeys> found.
;; In: DE = what it gives
;; Out: A = the character; B = the shift key, or $FF; carry = set if there is a character
;; Also: K_TEST (SPECROM)
GetKeyCharacter = $23B7

.scope GetKeyCharacter

;; Also: K_MAIN (SPECROM)
Look = $23C5

.endscope


;; Gets the character that a key gives in the keyboard's mode, with a shift key or without.
;; In: E = the key's main character; B = the shift key, or $FF; C = <KeyboardMode>; D = <Flags>
;; Out: A = the character
;; Also: K_DECODE (SPECROM)
DecodeKey = $23CC

.scope DecodeKey

;; Also: K_E_LET (SPECROM)
ExtendedLetter = $23DA

;; Also: K_LOOK_UP (SPECROM)
LookUp = $23E3

;; Also: K_KLC_LET (SPECROM)
Letter = $23E8

;; Also: K_TOKENS (SPECROM)
Command = $23FD

;; Also: K_DIGIT (SPECROM)
Digit = $2400

;; Also: K_8___9 (SPECROM)
BrightOrFlash = $241B

;; Also: K_GRA_DGT (SPECROM)
GraphicDigit = $2422

;; Also: K_KLC_DGT (SPECROM)
PlainDigit = $2436

;; Also: K_AT_CHAR (SPECROM)
AtSign = $244B

.endscope


;; Asks what to do about an error, for <SetMessage>.
;; In: HL = the text, DE = the keys
;; Out: A = the key
AskAboutError = $244E

.scope Dos continued

;; Asks what to do about an error, for <SetMessage>. It isn't in the jump table.
AskAboutError = $244E

.endscope


;; Asks for a disk to be put in drive A for the other drive, for <MapDriveB>.
;; In: HL = the text, A = the drive's letter
AskForDisk = $2455

.scope Dos continued

;; Asks for a disk to be put in drive A for the other drive, for <MapDriveB>. It isn't in the jump table.
AskForDisk = $2455

.endscope

.scope Basic48 continued

;; DRAW, with the numbers read.
DrawLinesStraight = $2477

;; Reads an expression, and calculates it.
Evaluate = $24FB

;; Tests whether the program runs.
IsRunning = $2530

;; Looks a variable up.
LookUpVariable = $28B2

;; Finds an element of an array.
GetElement = $2996

;; Takes a string's or a number's five bytes off the calculator's stack.
PopFive = $2BF1

;; DIM, with the variable looked up.
DimStatementRunning = $2C15

;; Tests for a letter.
IsLetter = $2C8D

;; Tests for a digit.
IsNotDigit = $2D1B

;; Puts BC on the calculator's stack.
PushDigitPushBc = $2D2B

;; Takes a number off the calculator's stack, as a word.
PopWord = $2DA2

;; Prints the number on the calculator's stack.
PrintNumber = $2DE3

.endscope


;; The controller's main status: <CONTROLLER_EXECUTES> and the other bits.
ControllerStatusPort = $2FFD

.scope Basic48 continued

;; Multiplies two words.
MultiplyWords = $30A9

;; Puts five bytes on the calculator's stack.
PushNumber = $33B4

;; Tests whether a number is 0.
IsZero = $34E9

.endscope


;; Calls HL in ROM 1, which this ROM has put in place, and comes back to `CallSyntaxRom::Back`.
SyntaxRomEntry = $3D00

;; ROM 1's routine for `PrinterChannelInput`.
SyntaxRomInput = $3D03

;; ROM 1's routine for `PrinterChannelOutput`.
SyntaxRomOutput = $3D06

;; Calls a routine of ROM 0 from ROM 2. The routine's address follows the call, as `CallEditor` writes it.
;; In: AF, DE, HL = what the routine takes
;; Out: AF, BC, DE, HL = what it gives
CallEditorRom = $3E00

;; Where the routine comes back to: puts ROM 2 in place again.
;; Keeps: AF, BC, DE, HL
ReturnToDos = $3E2D

;; Calls a routine of +3DOS from ROM 1. The routine's address follows the call, as `CallDos` writes it.
;; In: AF, BC, DE, HL = what the routine takes
;; Out: AF, BC, DE, HL = what it gives
CallDosRom = $3F00

;; Where the routine comes back to: puts ROM 0 in place, and then ROM 1.
;; Keeps: AF, BC, DE, HL
ReturnToSyntax = $3F42

.scope EditorRom continued

;; Shows a question of +3DOS on the lower screen, and waits for a key.
DosMessageEntry = $3FF0

.endscope


;; The controller's data, commands and results.
ControllerDataPort = $3FFD

;; The screen's dots: three parts of 8 lines, each in 8 rows of 256 bytes.
Screen = $4000

;; The colors of the screen's 24 lines of 32 characters: the ink in bits 0 to 2, the paper in bits 3 to 5, <BRIGHT_BIT>
;; and <FLASH_BIT>.
Colors = $5800

;; A line for the printer, as 8 rows of 32 bytes.
PrinterBuffer = $5B00

;; Exchanges the ROM with 48 BASIC in it and the editor's: ROM 1 and ROM 0 of the 128 and +2, and ROM 3 and ROM 0 of the
;; +2A and +3. It returns in the new one.
;; Keeps: AF, BC, DE, HL
;; Also: SWAP (SPECP2, SPECP3)
SwapRom = $5B00

;; Exchanges ROM 3 and ROM 1, as the second half of <SwapRom>, with interrupts off, and AF and BC on the stack. It
;; returns in the new one, with interrupts on.
;; Keeps: DE, HL
;; Also: STOO (SPECP3)
SwapSyntaxRom = $5B10

;; Comes back to ROM 0 from a routine of ROM 3, to <ReturnAddress>.
;; Keeps: AF, BC, DE, HL
;; Also: YOUNGER (SPECP3)
ReturnFromBasicRom = $5B21

;; Comes back to ROM 1 from a routine of ROM 3, to <ReturnAddress>.
;; Keeps: AF, BC, DE, HL
;; Also: REGNUOY (SPECP3)
ReturnToSyntaxRom = $5B2A

;; Puts ROM 1 in place after an error, and goes to its error routine.
;; Also: ONERR (SPECP3)
HandleError = $5B3A

;; HL while the ROMs are exchanged.
;; Also: OLDHL (SPECP3)
SavedHL = $5B52

;; BC while the ROMs are exchanged.
;; Also: OLDBC (SPECP3)
SavedBC = $5B54

;; AF while the ROMs are exchanged.
;; Also: OLDAF (SPECP3)
SavedAF = $5B56

;; The address of the routine in the ROM with 48 BASIC that another ROM calls.
;; Also: TARGET (SPECP2, SPECP3)
CallTarget = $5B58

;; Where the call goes back to.
;; Also: RETADDR (SPECP2, SPECP3)
ReturnAddress = $5B5A

;; What was last written to <BankPort>.
;; Also: BANKM (SPECP2, SPECP3)
BankSwitch = $5B5C

.scope Basic48 continued

;; The error in <PassedError>.
ErrorRestart = $5B5D

.endscope


;; An `RST $08`, with <PassedError> after it. The other ROMs make an error of 48 BASIC's by
;; calling it.
;; Also: RAMRST (SPECP2, SPECP3)
ErrorRestart = $5B5D

;; The error's code.
;; Also: RAMERR (SPECP2, SPECP3)
PassedError = $5B5E

;; How long a bit takes on the RS232 port, in 26 T-states.
;; Also: BAUD (SPECP2, SPECP3)
BitTime = $5B5F

;; The rate that FORMAT gives, until <BitTime> gets its real value.
FormatRate = $5B5F

;; Whether a second byte came through the RS232 port while the first one was read, and then the byte.
;; Also: SERFL (SPECP2, SPECP3)
SecondByte = $5B61

;; The column that the printer is in.
;; Also: COL (SPECP2, SPECP3)
PrintPosition = $5B63

;; The printer's columns, 80 to start with.
;; Also: WIDTH (SPECP2, SPECP3)
PrintWidth = $5B64

;; How many operands of a control character the printer's channel still waits for.
;; Also: TVPARS (SPECP2, SPECP3)
OperandsLeft = $5B65

;; More flags of 128 BASIC.
;; Also: FLAGS3 (SPECP2, SPECP3)
MachineFlags = $5B66

;; What was last written to <PlusPort>.
;; Also: BANK678 (SPECP3)
PlusSwitch = $5B67

;; While COPY prints the screen: the column.
;; Also: XLOC (SPECP3)
PrintedColumn = $5B68

;; While COPY prints the screen: the line.
;; Also: YLOC (SPECP3)
PrintedLine = $5B69

;; BASIC's stack pointer while <EditorStack> is in use, or the editor's while it isn't.
;; Also: OLDSP (SPECP3)
OtherStack = $5B6A

;; The address in ROM 1 that an error goes to, or a routine's return.
;; Also: SYNRET (SPECP3)
ErrorRoutine = $5B6C

;; The value that an expression typed without a statement gave last, in five bytes.
;; Also: LASTV (SPECP3)
LastValue = $5B6E

;; Where the length of the line that is being renumbered is.
;; Also: RCLINE (SPECP3)
RenumberedLine = $5B73

;; The first of the new numbers.
;; Also: RCSTART (SPECP3)
FirstNewNumber = $5B75

;; The distance between the new numbers.
;; Also: RCSTEP (SPECP3)
NewNumberStep = $5B77

;; The drive for LOAD, VERIFY and MERGE without one: `A`, `B`, `M`, or `T` for the tape.
;; Also: LODDRV (SPECP3)
LoadDrive = $5B79

;; The drive for SAVE without one.
;; Also: SAVDRV (SPECP3)
SaveDrive = $5B7A

;; How far the printer's paper goes for each line that COPY EXP prints, which is two columns of the screen's dots, in
;; 216ths of an inch.
;; Also: DUMPLF (SPECP3)
CopyLineFeed = $5B7B

;; The two characters for the colored stripes. The stack below <EditorStack> can grow over them.
;; Also: STRIP1 (SPECP3), STRIP2 (SPECP3)
PartBuffer = $5B7C

;; The characters of a line's number before, and then what the line grows by.
RenumberGrowth = $5B8B

;; The digits of the line's new number.
RenumberDigits = $5B8D

;; The line that `CountLines` counts to.
RenumberTarget = $5B91

;; Where the line's number is in the statement.
RenumberPlace = $5B93

;; Where the line after the one that is being renumbered is.
RenumberNext = $5B95

;; The stack of the editor and the disk routines, which grows down from here.
;; Also: TSTACK (SPECP3)
EditorStack = $5BFF

;; Two `KeySlot`s, for the keys that are down.
;; Also: KSTATE (SPECROM)
KeySlots = $5C00

;; The last key's character.
;; Also: LAST_K (SPECROM)
LastKey = $5C08

;; The interrupts until a key repeats, 35 to start with.
;; Also: REPDEL (SPECROM)
RepeatDelay = $5C09

;; The interrupts between repeats, 5 to start with.
;; Also: REPPER (SPECROM)
RepeatInterval = $5C0A

;; The arguments in the DEF FN of the function that is being calculated, or 0.
;; Also: DEFADD (SPECROM)
FunctionArguments = $5C0B

;; The second byte of a color typed into a line.
;; Also: K_DATA (SPECROM)
ColorItem = $5C0D

;; A control character while its operands are printed, and the first operand.
;; Also: TVDATA (SPECROM)
ControlCode = $5C0E

;; The channels of the 19 streams from -3 on, as the distance from <ChannelsStart> and 1, or 0 for a closed one.
;; Also: STRMS (SPECROM)
Streams = $5C10

;; The font's address, less the 256 bytes for the characters below a space.
;; Also: CHARS (SPECROM)
FontBase = $5C36

;; How long an error in the editor sounds.
;; Also: RASP (SPECROM)
RaspLength = $5C38

;; How long a key's click is.
;; Also: PIP (SPECROM)
KeyClickLength = $5C39

;; The last error, an `ErrorCode`. IY always has this address, and most of the variables are reached through it.
;; Also: ERR_NR (SPECROM)
ErrorNumber = $5C3A

;; Flags of BASIC, from <NO_LEADING_SPACE> to <RUNNING>.
;; Also: FLAGS (SPECROM)
Flags = $5C3B

;; Flags of the screen, from <LOWER_SCREEN> to <CLEAR_LOWER>.
;; Also: TV_FLAG (SPECROM)
ScreenFlags = $5C3C

;; Where the stack has the address that an error returns to.
;; Also: ERR_SP (SPECROM)
ErrorStack = $5C3D

;; Where the stack has the address that an automatic list returns to.
;; Also: LIST_SP (SPECROM)
ListStack = $5C3F

;; The cursor's mode: 0 for K, L or C, 1 for E, 2 for G.
;; Also: MODE (SPECROM)
KeyboardMode = $5C41

;; The line that a jump goes to.
;; Also: NEWPPC (SPECROM)
NewLineNumber = $5C42

;; The statement that a jump goes to in it, or $FF for no jump.
;; Also: NSPPC (SPECROM)
NewStatement = $5C44

;; The line that runs.
;; Also: PPC (SPECROM)
LineNumber = $5C45

;; The statement that runs in it.
;; Also: SUBPPC (SPECROM)
StatementNumber = $5C47

;; The border's color as the paper, and with it the colors of the lower screen.
;; Also: BORDCR (SPECROM)
BorderColor = $5C48

;; The number of the line with the cursor `>`.
;; Also: E_PPC (SPECROM)
EditedLine = $5C49

;; The variables.
;; Also: VARS (SPECROM)
VariablesStart = $5C4B

;; The variable that is being assigned to.
;; Also: DEST (SPECROM)
AssignedVariable = $5C4D

;; The channels.
;; Also: CHANS (SPECROM)
ChannelsStart = $5C4F

;; The channel in use.
;; Also: CURCHL (SPECROM)
CurrentChannel = $5C51

;; The program.
;; Also: PROG (SPECROM)
ProgramStart = $5C53

;; The next line of the program.
;; Also: NXTLIN (SPECROM)
NextLine = $5C55

;; The end of the last DATA that was read.
;; Also: DATADD (SPECROM)
DataPointer = $5C57

;; The line that is being typed.
;; Also: E_LINE (SPECROM)
EditLine = $5C59

;; The cursor.
;; Also: K_CUR (SPECROM)
Cursor = $5C5B

;; The character that BASIC is at.
;; Also: CH_ADD (SPECROM)
TextPointer = $5C5D

;; The character with the error, for the `?`.
;; Also: X_PTR (SPECROM)
ErrorPosition = $5C5F

;; The workspace.
;; Also: WORKSP (SPECROM)
WorkspaceStart = $5C61

;; The calculator's stack.
;; Also: STKBOT (SPECROM)
CalculatorStack = $5C63

;; The end of the calculator's stack, and the memory that isn't used.
;; Also: STKEND (SPECROM)
CalculatorTop = $5C65

;; The calculator's count, or the operation for <CalcOp::DO_B>.
;; Also: BREG (SPECROM)
LoopCounter = $5C67

;; The calculator's memory, <CalculatorCells> but for FOR and NEXT.
;; Also: MEM (SPECROM)
CalculatorMemory = $5C68

;; More flags, from <SCREEN_USED> to <USING_K_CHANNEL>.
;; Also: FLAGS2 (SPECROM)
MoreFlags = $5C6A

;; The lines of the lower screen.
;; Also: DF_SZ (SPECROM)
LowerLines = $5C6B

;; The first line of an automatic list.
;; Also: S_TOP (SPECROM)
TopLine = $5C6C

;; The line that CONTINUE goes to.
;; Also: OLDPPC (SPECROM)
ContinueLine = $5C6E

;; The statement that it goes to.
;; Also: OSPCC (SPECROM)
ContinueStatement = $5C70

;; Flags of LET and INPUT, from <WHOLE_STRING> to <INPUT_LINE>.
;; Also: FLAGX (SPECROM)
AssignmentFlags = $5C71

;; The length of a string that is being assigned to, or the letter of a number's new variable.
;; Also: STRLEN (SPECROM)
StringLength = $5C72

;; The next byte of the statement's syntax, or the tape's statement.
;; Also: T_ADDR (SPECROM)
SyntaxPointer = $5C74

;; The seed of RND.
;; Also: SEED (SPECROM)
RandomSeed = $5C76

;; The frames since the start, in three bytes.
;; Also: FRAMES (SPECROM)
FrameCounter = $5C78

;; The first of the user's characters.
;; Also: UDG (SPECROM)
UserGraphics = $5C7B

;; The last dot plotted: its x and its y.
;; Also: COORDS (SPECROM)
PlotPosition = $5C7D

;; The printer's column, 33 for the first.
;; Also: P_POSN (SPECROM)
PrinterColumn = $5C7F

;; Where the printer's next character goes in <PrinterBuffer>.
;; Also: PR_CC (SPECROM)
PrinterAddress = $5C80

;; The column and the line where the typed line ends on the screen.
;; Also: ECHO_E (SPECROM)
EditColumn = $5C82

;; Where the upper screen's next character goes.
;; Also: DF_CC (SPECROM)
PrintAddress = $5C84

;; Where the lower screen's next character goes.
;; Also: DFCCL (SPECROM)
LowerPrintAddress = $5C86

;; The column and the line of the upper screen, <COLUMN_0> and <LINE_0> for the first.
;; Also: S_POSN (SPECROM)
PrintColumn = $5C88

;; The column and the line of the lower screen.
;; Also: SPOSNL (SPECROM)
LowerPrintColumn = $5C8A

;; The lines until the screen asks `scroll?`, and 1.
;; Also: SCR_CT (SPECROM)
ScrollCount = $5C8C

;; The colors that statements set.
;; Also: ATTR_P (SPECROM)
PermanentColors = $5C8D

;; The bits of the colors that stay as they are on the screen, for 8.
;; Also: MASK_P (SPECROM)
PermanentMask = $5C8E

;; The colors in use now.
;; Also: ATTR_T (SPECROM)
TemporaryColors = $5C8F

;; The bits that stay as they are now.
;; Also: MASK_T (SPECROM)
TemporaryMask = $5C90

;; INVERSE, OVER and the color 9, from <OVER_TEMPORARY> to <PAPER9_PERMANENT>.
;; Also: P_FLAG (SPECROM)
PrintFlags = $5C91

;; The six numbers of the calculator's memory.
;; Also: MEMBOT (SPECROM)
CalculatorCells = $5C92

;; The digits of a number that is printed, one to a byte. It is a part of <CalculatorCells>.
DigitBuffer = $5CA1

;; How many digits there are. It is a part of <CalculatorCells>.
DigitCount = $5CAB

;; How many of the digits are before the point. It is a part of <CalculatorCells>.
PointPlace = $5CAC

;; Where a non-maskable interrupt was meant to go.
;; Also: NMIADD (SPECROM)
NmiRoutine = $5CB0

;; The last byte that BASIC uses.
;; Also: RAMTOP (SPECROM)
LastRamByte = $5CB2

;; The last byte of RAM.
;; Also: P_RAMT (SPECROM)
LastPhysicalByte = $5CB4

;; The channels, at the start.
ChannelData = $5CB6

;; The test, with its questions.
;; Out: carry = set if the drive works
FactoryDiskTest = $6000

;; Tests drive A, and drive B if there is one.
;; Out: carry = set if they work; or else A = the error, or <TEST_FAILED> if it is on the screen already
TestDrives = $6038

;; Tests a drive: writes six tracks and reads them, twice, measures the speed, and reads the disk's second side.
;; In: TestedUnit = the unit
;; Out: carry = set if it works; or else A = the error, or <TEST_FAILED> if it is on the screen already
TestDrive = $60A1

;; Measures how fast the disk turns, and shows the difference from the right speed.
;; Out: carry = set if it is less than 3%; or else A = <TEST_FAILED>
TestSpeed = $61F5

;; Adds 1 to a number in a text.
;; In: HL = its last digit
;; Keeps: BC, DE
AddOne = $625E

;; Tests that a track's first sector has the byte <TestByte> everywhere.
;; In: D = the track, TestedUnit = the unit
;; Out: carry = set if so; or else A = the error, or <TEST_FAILED>
CheckTrack = $6269

;; Formats a track with the byte <TestByte>.
;; In: D = the track, TestedUnit = the unit
;; Out: carry = set if it worked; or else A = the error
FormatTestTrack = $62A8

;; Makes the identifiers of a track's nine sectors.
;; In: D = the track, HL = the place for them
;; Keeps: AF, BC, DE, HL
MakeIdentifiers = $62C6

;; Measures how long the controller looks for a sector that isn't there.
;; Out: HL, DE = the count, as <CountLoops> has it
Measure = $62DE

;; Has the controller look for sector 254 on track 0, which it does until the disk has turned twice, and counts the
;; loops.
;; Out: HL = the loops, DE = the higher part of the number
CountLoops = $62F2

;; Sends a byte to the controller.
;; In: A = the byte
;; Out: D = the byte
;; Keeps: E, HL
SendTestByte = $6353

;; Tests whether there is a disk in the drive.
;; Out: zero = clear if there is one
TestReady = $636A

;; Prints one of the test's texts.
;; In: A = its number, one of `DiskTestText`
PrintTestText = $6391

;; The texts, each up to a 0, as `DiskTestText` has them. The one with the speed gets its number there.
DiskTestTexts = $639E

;; The number in that text: a sign and two digits.
SpeedNumber = $6521

;; What the test ends with if the drive works.
PassedText = $6544

;; What it ends with if not.
FailedText = $6561

;; Goes to the screen's upper left corner. Nothing calls it.
;; Keeps: AF
GoToCornerStale = $657E

;; Prints what an error of +3DOS is.
;; In: A = the error, a `DosError`
PrintDosError = $6588

;; Prints a text of a list.
;; In: HL = the list, A = the text's number, from 0 on
PrintNumberedText = $6598

;; Prints a text up to a 0 or $FF.
;; In: HL = the text
;; Out: HL = the place after it
PrintTestLine = $65A4

;; What the errors of +3DOS are, each up to a 0: 0 to 9, and then from 20 on.
DosErrorTexts = $65B0

;; Waits for a new key.
;; Out: A = the key
WaitForTestKey = $67F9

;; Starts the machine again. Nothing calls it.
ResetFromTest = $6808

;; Puts ROM 2 and page 7 in place, for +3DOS.
;; Keeps: AF, BC, DE, HL, IX
UseDosRom = $6817

;; Puts ROM 1 and page 0 in place, for BASIC.
;; Keeps: AF, BC, DE, HL, IX
UseSyntaxRom = $683A

;; What <TestSpeed> has measured.
MeasuredLoops = $685E

;; The byte for the sectors.
TestByte = $6860

;; The sector that is read.
TestSector = $6861

;; The drive's `DriveBlock`, up to <DriveBlock::COMMAND_BITS>. The identifiers go over its last byte's place.
TestDriveBlock = $6A61

;; The identifiers for a track's sectors.
TestIdentifiers = $6A7B

;; The last drive's letter.
LastTestDrive = $6AA3

;; The unit that is tested.
TestedUnit = $6AA4

;; The bank register: the page at $C000 in <BANK_PAGE>, <OTHER_SCREEN>, <ROM_LOW> and <PAGING_OFF>. It can't be read, so
;; <BankSwitch> has what was written.
;; Also: BANK1 (SPECP3)
BankPort = $7FFD

;; The bytes just below $C000 that go to and from pages above it.
Window = $BFE0

;; Writes the register.
SoundDataPort = $BFFD

;; What was in <Window>, while bytes go through it.
WindowCopy = $DB00

;; The routine that asks what to do about an error, or 0 for none.
AskRoutine = $DB20

;; The keys that the question takes.
AskKeys = $DB22

;; The text of the question, up to <FileBlocks>.
AskText = $DB29

;; The `FileBlock`s of files 0 to 15.
FileBlocks = $DBA0

;; A `FileBlock` for a name without an open file.
NameBlock = $DF20

;; Another one, for the old name in <RenameFile>.
OldNameBlock = $DF58

;; The highest record of a file that <NoteFileEnd> has found, and one more, in three bytes.
HighestRecord = $DF90

;; The user area for names without one.
DefaultUser = $DF93

;; The drive for names without one.
DefaultDrive = $DF94

;; $FF when an entry of the directory was changed.
EntryWasChanged = $DF95

;; The attributes that are to be taken away.
ClearedAttributes = $DF96

;; The attributes that are to be set.
SetAttributeBits = $DF97

;; Where the entries go.
CatalogAddress = $DF98

;; Bit 0 is set if files with the attribute `S` count.
CatalogFilter = $DF9A

;; How many entries there is room for, with the first one.
CatalogSize = $DF9B

;; How many there are.
CatalogCount = $DF9C

;; The routine for each entry of the directory.
EntryRoutine = $DFA0

;; The entry that it gets.
EntryBuffer = $DFA2

;; The page at $C000 for the caller's data.
DataPage = $DFD0

;; The address of the data.
DataAddress = $DFD1

;; The `CacheBuffer`s.
CacheBuffers = $DFE0

;; The first sector's buffer, which is always there.
FirstCacheSector = $E090

;; How many buffers there are in the RAM's pages, and in the next byte the number of the first.
CacheSize = $E290

;; The first buffer that has a sector.
UsedBuffers = $E292

;; The first one that has none.
FreeBuffers = $E294

;; The addresses of the drives' `DriveBlock`s, or 0, from A on.
DriveTable = $E2A0

;; The `DriveBlock` of A.
DriveA = $E2C0

;; The sums of A's directory.
DriveAChecksums = $E2F0

;; The map of A's blocks.
DriveABlockMap = $E300

;; The `DriveBlock` of B.
DriveB = $E32D

;; The sums of B's directory.
DriveBChecksums = $E35D

;; The map of B's blocks.
DriveBBlockMap = $E36D

;; The `DriveBlock` of M.
DriveM = $E39A

;; The map of M's blocks.
DriveMBlockMap = $E3CA

;; The drive whose disk is in unit 0, `A` or `B`.
DiskInUnit0 = $E3EA

;; The routine that asks for the other disk.
ChangeDiskRoutine = $E3EB

;; The routine for a sector that is tried now.
SectorRoutine = $E3ED

;; The specification of drive M's format, as <MakeShortDriveBlock> takes it.
DriveMFormat = $E3EF

;; Its number of tracks: the buffers before M's first one, and M's.
DriveMEnd = $E3F1

;; Its number of reserved tracks: the buffers before M's first one.
DriveMStart = $E3F4

;; The controller's command, a `ControllerBlock`.
CommandBlock = $E400

;; The start of the first sector, for its format.
FormatBuffer = $E40F

;; The routine that changes sectors' identifiers, or 0 for none.
EncodeRoutine = $E419

;; Two bytes for each unit, from <HAS_ONE_SIDE> on.
UnitStates = $E420

;; How long the motor takes to run, in tenths of a second.
MotorOnTime = $E428

;; How long the motor goes on, in units of two interrupts, a 25th of a second. The manual says tenths of a second.
MotorOffTime = $E429

;; How long the head goes on after it has written, in hundredths of a millisecond.
WriteOffTime = $E42A

;; How long the head takes to settle, in milliseconds.
SettleTime = $E42B

;; How long a step takes, in milliseconds.
StepTime = $E42C

;; How often a sector is tried.
RetryCount = $E42D

;; The controller's results: their number, and then the bytes.
ResultCount = $E430

;; The first status byte.
ResultStatus0 = $E431

;; The second.
ResultStatus1 = $E432

;; The third.
ResultStatus2 = $E433

;; The track in the sector's identifier.
ResultTrack = $E434

;; The head in it.
ResultHead = $E435

;; The sector's number.
ResultSector = $E436

;; The time until the disk drives' motor stops, in two interrupts, or 0 while it is off or on for longer. It is in page
;; 7.
MotorTimer = $E600

;; Where the disk's first sector goes.
BootAddress = $FE00

;; Chooses a `SoundRegister`, and reads it.
SoundRegisterPort = $FFFD

