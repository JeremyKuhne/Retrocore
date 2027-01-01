; rom: $C100-$FFFF sha256=28264bb99df6da25daaf0c495ebea04a6b1aef7b54c0c0d8e3c53316f9e2ee6d
; data: $C227-$C227
; data: $C2F5-$C2F6
; data: $C347-$C347
; data: $C572-$C579
; data: $C675-$C6C1
; data: $C7FB-$C802
; data: $C82A-$C87F
; data: $C88F-$C895
; data: $C997-$C999
; data: $CBE3-$CBE4
; data: $CC7F-$CD1B
; data: $CD26-$CFFF
; data: $D0C6-$D0C6
; data: $D138-$D138
; data: $D14F-$D14F
; data: $D198-$D198
; data: $D1F5-$D229
; data: $D247-$D248
; data: $D2F4-$D315
; data: $D3B4-$D3FF
; data: $D4E0-$D5FF
; data: $D6CE-$D7FF
; data: $D823-$D823
; data: $D8AB-$D8AB
; data: $D8C6-$D8C6
; data: $D92D-$D930
; data: $DAB1-$DB39
; data: $DB63-$DBFF
; data: $DCEE-$DCFD
; data: $DD56-$DFFF
; data: $E1CB-$E1E0
; data: $E937-$E973
; data: $E9C2-$E9C4
; data: $EB4D-$EB6A
; data: $EF9E-$EFC5
; data: $F082-$F093
; data: $F375-$F37E
; data: $F515-$F526
; data: $F711-$F7FF
; data: $FA30-$FBFF
; data: $FC36-$FCAE
; data: $FCC9-$FCFF
; data: $FE7C-$FFFF
; runs: $D260-$D312 at $0008
; runs: $EF5F-$EFC5 at $0300
; runs: $F800-$FB3C at $2000
; label: $D260 SelfTest::CompareRomSum
; label: $D29D SelfTest::SumRom
; label: $D2F4 SelfTest::RomParts
; label: $EF5F SmartPort::RunBootBlock
; label: $EF9E SmartPort::NoDiskText
; label: $F800 MemoryCardTest::Run
; label: $F84A MemoryCardTest::TestRegisters
; label: $F86F MemoryCardTest::TestCarry
; label: $F88A MemoryCardTest::TestLines
; label: $F8EA MemoryCardTest::TestFilled
; label: $F937 MemoryCardTest::TestSequence
; label: $F997 MemoryCardTest::Fail
; label: $F9E4 MemoryCardTest::EndBank
; label: $F9FD MemoryCardTest::MixAddress
; label: $FA0B MemoryCardTest::StartLine
; label: $FA11 MemoryCardTest::ClearAddress
; label: $FA13 MemoryCardTest::SetAddress
; label: $FA1D MemoryCardTest::PrintMessage
; label: $FA30 MemoryCardTest::MessageOffsets
; label: $FA41 MemoryCardTest::Messages
; label: $FA41 MemoryCardTest::OneMegabyte
; label: $FA46 MemoryCardTest::Size256K
; label: $FA4A MemoryCardTest::Size512K
; label: $FA4E MemoryCardTest::Size768K
; label: $FA52 MemoryCardTest::Time180
; label: $FA55 MemoryCardTest::Time45
; label: $FA57 MemoryCardTest::Time90
; label: $FA59 MemoryCardTest::Time135
; label: $FA5C MemoryCardTest::Title
; label: $FA88 MemoryCardTest::Seconds
; label: $FA9D MemoryCardTest::Failed
; label: $FAAE MemoryCardTest::Passed
; label: $FAB8 MemoryCardTest::BadAddress
; label: $FAC5 MemoryCardTest::BadData
; label: $FAD0 MemoryCardTest::Dash
; label: $FAD3 MemoryCardTest::Dealer
; label: $FAEB MemoryCardTest::PassCount
; label: $FAF4 MemoryCardTest::RegisterValues
; equate: AdvanceColumns
; equate: BaseAddress
; equate: BreakFromFirmware
; equate: CharacterOut
; equate: ClearLineFrom::Whole
; equate: ClearToEndOfLine
; equate: ClearToEndOfWindow
; equate: CopyInterruptVectorInFirstBank
; equate: CursorPosition::SetToA
; equate: CursorPosition::Start
; equate: CursorUp
; equate: Delay
; equate: Disk35::NibbleValuesBase
; equate: Disk525::HighBitValuesBase
; equate: EndEscapes
; equate: HandleInterruptForBank
; equate: Home
; equate: IrqVector
; equate: KeyboardIn
; equate: LineFeed
; equate: MemoryCard::DosEntry
; equate: MemoryCard::TestProgram
; equate: Mig::AcceleratorKnown
; equate: Mig::AcceleratorRegisters
; equate: Mig::AcceleratorWord
; equate: Mig::AcceleratorZeroPage
; equate: Mig::Drive
; equate: Mig::DriveCount
; equate: Mig::FieldChecksum
; equate: Mig::FieldChecksum525
; equate: Mig::FieldFormat
; equate: Mig::FieldSector
; equate: Mig::FieldSector525
; equate: Mig::FieldSide
; equate: Mig::FieldTrack
; equate: Mig::FieldTrack525
; equate: Mig::FieldVolume525
; equate: Mig::FindTries525
; equate: Mig::FirstPage
; equate: Mig::FoundChecksum
; equate: Mig::FoundField525
; equate: Mig::FoundFormat
; equate: Mig::FoundSector
; equate: Mig::FoundSector525
; equate: Mig::FoundSide
; equate: Mig::FoundTrack
; equate: Mig::FoundTrack525
; equate: Mig::HeadTracks
; equate: Mig::HeadTracks525
; equate: Mig::Interleave
; equate: Mig::InterleaveMap
; equate: Mig::LanguageCardSwitch
; equate: Mig::LastDrive525
; equate: Mig::LastSector
; equate: Mig::LowBits525
; equate: Mig::NextPage
; equate: Mig::Ram
; equate: Mig::ReadTries525
; equate: Mig::ResetController
; equate: Mig::ResetKey
; equate: Mig::Routine
; equate: Mig::Sector525
; equate: Mig::SectorNibble
; equate: Mig::SeeksLeft525
; equate: Mig::Select35
; equate: Mig::SelectInside
; equate: Mig::SelectOther
; equate: Mig::SelectOutside
; equate: Mig::Tags
; equate: Mig::Track525
; equate: Mig::UnitKinds
; equate: ModelId
; equate: Mouse::InputEntry
; equate: PrintHexByte
; equate: PrintReturn
; equate: ReadKey
; equate: ReadPaddle::Timed
; equate: ResetEntry
; equate: RunControl
; equate: SaveRegisters::Return
; equate: ScreenOut
; equate: ScreenOutDirect::Control
; equate: ScreenOutNoInverse
; equate: Serial::ChipIndex
; equate: Serial::HoldIndex
; equate: Serial::WidthSetting
; equate: SetCursorLine::ToA
; equate: SetInverse
; equate: SetKeyboard
; equate: SetLineBase
; equate: SetNormal
; equate: SetScreen
; equate: VerticalTab
;; The names of the Apple IIc's second bank, ROM version 5 (the IIc Plus), $C100-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../IIeEquates.asm"

;; <EightyColumns::Mode>'s bit 0: no MouseText, so inverse capitals written as $40-$5F show as such.
;; Also: M_MOUSE (IICREF84)
MODE_MOUSETEXT_OFF = 1

;; The error a Pascal entry returns in X for a request it doesn't know.
PASCAL_BAD_REQUEST = 3

;; <EightyColumns::Mode>'s bit 2: text is inverse, for Pascal.
;; Also: M_VMODE (IICREF84)
MODE_INVERSE = 4

;; Where the numbers of the line "+xxxxx,+yyyyy,+bb" have their signs: at 0, 7 and 14.
SECOND_SIGN = 7

;; <EightyColumns::Mode>'s bit 3 in Pascal: a GOTOXY has started, and its column and line come next.
;; Also: M_GOXY (IICREF84)
MODE_GOTOXY = 8

;; <EightyColumns::Mode>'s bit 3: the character being read or printed is a program's, so an escape is read as any other
;; key, and the firmware performs its control characters when they are printed.
;;
;; It is clear while the Monitor reads or echoes a line: an escape sequence is then taken, and a control character typed
;; into the line only echoes. Those of the oldest Apple IIs (Return, line feed, backspace and the bell) are performed
;; either way.
;; Also: M_CTL (IICREF84)
MODE_NO_ESCAPES = 8

;; The third number's sign, as <SECOND_SIGN> is the second's.
THIRD_SIGN = 14

;; <EightyColumns::Mode>'s bit 4: Pascal's cursor is hidden.
;; Also: M_CURSOR (IICREF84)
MODE_CURSOR_OFF = 16

;; Writes went to auxiliary memory.
STATE_AUX_WRITE = 16

;; <EightyColumns::Mode>'s bit 5: an escape sequence turned the control characters off.
;; Also: M_CTL2 (IICREF84)
MODE_CONTROLS_OFF = 32

;; Reads came from auxiliary memory.
STATE_AUX_READ = 32

;; The serial ports' error for a status request other than 0 and 1.
PASCAL_BAD_STATUS = 64

;; 80STORE and PAGE2 were both on, so auxiliary memory's text page was in.
STATE_PAGE2 = 64

;; The auxiliary zero page and stack were in.
STATE_AUX_ZERO_PAGE = 128

;; The accelerator's registers, which share the addresses of the annunciators' switches, and its calls.
.scope Accelerator

;; The first byte that says that <Mig::AcceleratorWord> is known.
KNOWN_1 = 51

;; The second byte that says that <Mig::AcceleratorWord> is known.
KNOWN_2 = 85

;; What unlocks the registers.
UNLOCK_VALUE = 90

;; What locks the registers.
LOCK_VALUE = 165

.endscope

;; The driver of the 3.5-inch drives: the one inside, and up to two Apple 3.5 Drives outside.
.scope Disk35

;; The bit of the address field's format for a disk with two sides.
FIELD_TWO_SIDES = 32

;; The bytes of a block with its tags.
TAGGED_BLOCK_SIZE = 524

.endscope

;; Port 4's memory expansion card as a disk, for `BASIC`, ProDOS, SmartPort and DOS 3.3: the first bank has its entries,
;; $C400-$C4FF, and the second bank does the work.
.scope MemoryCard

;; There is no such call.
BAD_CALL = 1

;; The code for the device's information block. Code 0 is for its first bytes, the status.
CODE_INFORMATION = 3

;; The number after ProDOS's commands, for DOS's sectors.
DOS_SECTOR = 4

;; The number after it, for the card's test.
TEST_CARD = 5

;; What a call of ProDOS's commands, 0 to 3, is numbered from.
FIRST_PRODOS_CALL = 20

;; There is no such control or status code.
BAD_CODE = 33

;; There is no such block or address.
BAD_BLOCK = 45

;; The bit of <MemoryCard::CardOffset>'s third byte for a buffer in auxiliary memory.
AUX_BUFFER = 128

;; <MemoryCard::CardState> for a card that is prepared.
PREPARED = 165

;; The code for the port's number as a character, without bit 7.
PORT_CODE = 170

;; The page of the port.
PORT_PAGE = 196

;; X for the card's registers, which are indexed from page $BF: an access may first read the address without the carry,
;; and that must not be a register, as each access of <MemoryCard::CardData> counts.
CARD_SWITCHES = 200

;; The page of the calls' routines, which <MemoryCard::Routines> leaves out.
ROUTINE_PAGE = 216

;; The code for the high byte of the card's size in blocks.
SIZE_CODE = 252

;; The code for as many zeros as the byte after it says. If that is 0, there are zeros up to the end of the page, and
;; the next two bytes are the page to go on at, low byte first, or a single 0 at the list's end.
ZEROS_CODE = 253

;; The code for this many zeros.
MANY_ZEROS = 254

;; Bit 7 is set for a call without a list.
ANY_COUNT = 255

.endscope

;; The memory expansion card's test. It shows the card's size and how long a pass takes, and tests the card until it
;; fails or ESC is pressed. The card's contents are lost.
.scope MemoryCardTest

;; The first step whose failure is an error of the data, and not of the address.
FIRST_DATA_STEP = 3

;; What the test is, and the start of how long a pass takes.
MESSAGE_TITLE = 8

;; The end of that, and the start of the card's size.
MESSAGE_SECONDS = 9

;; The card failed.
MESSAGE_FAILED = 10

;; The card passed.
MESSAGE_OK = 11

;; It was the address.
MESSAGE_ADDRESS = 12

;; It was the data.
MESSAGE_DATA = 13

;; Between the address and the bits.
MESSAGE_DASH = 14

;; What to do about it.
MESSAGE_DEALER = 15

;; The start of the count of passes.
MESSAGE_PASSES = 16

;; Where the test runs.
PROGRAM = 8192

.endscope

;; The MIG, "magic interface glue": 2K of RAM for the disks' firmware, which shows in pages of 32 bytes, and the lines
;; that share the disk controller among the drive inside, the 3.5-inch drives outside and the other devices.
;;
;; Only this bank reaches it: the other's reset lines hold it.
.scope Mig

;; The bytes of page zero that a call saves.
SAVED_SIZE = 38

;; The bit of <Mig::Drive> for a 5.25-inch drive.
DISK_525 = 64

;; The bit of a <Mig::UnitKinds> entry for a 3.5-inch drive.
KIND_35 = 128

.endscope

;; The mouse's firmware and its bytes in the screen holes of its port, 4 or 7, and of port 5.
;;
;; The mouse has no microcontroller: each step it moves interrupts, and `Mouse::HandleInterrupt` counts it. Its bytes
;; for Y are $80 above those for X, so X = $00 or <Mouse::Y_AXIS> picks the axis.
.scope Mouse

;; The mouse is on.
MODE_ON = 1

;; The program gets an interrupt at the vertical blanking after the mouse has moved.
;; Also: MOVMODE (IICREF84)
MODE_MOVE_INTERRUPT = 2

;; The modes that need an interrupt at every vertical blanking.
;; Also: VBLMODE (IICREF84)
MODE_EVERY_BLANK = 12

;; The bits of <Mouse::Mode> and <Mouse::MouseStatus> for what interrupts the program.
MODE_INTERRUPTS = 14

;; The mouse has moved since the program last read it.
;; Also: MOVARM (IICREF84)
MOVED = 32

;; <Mouse::Mode>'s bit 7, which only a program sets, in the byte itself: the program keeps the position, and the button
;; in <Mouse::MouseStatus>, so the firmware does not count the mouse's movement or read its button for them.
;; The second ROM's ($00) mouse for `BASIC` reads the button all the same.
MODE_PROGRAM_HANDLES = 128

;; X for the mouse's vertical position and bounds.
Y_AXIS = 128

.endscope

;; The self-test, which never returns: <SelfTest::Run> starts it.
.scope SelfTest

;; Zero in <SelfTest::RomParts> for a part in the first bank.
IN_FIRST_BANK = 0

;; <SelfTest::SendResult>'s number for the ROM.
RESULT_ROM = 12

;; What <SelfTest::RomParts> has for a part in this bank.
IN_SECOND_BANK = 127

;; What a pattern is exclusive-ored with between passes when vertical blanking has interrupted, to vary the next pass.
PATTERN_MIX = 165

;; The <SelfTest::SwitchStates> entry for the IOUDIS switch in the first group, where it is always on and isn't checked:
;; the speaker clicks instead.
STATE_CLICK = 255

.endscope

;; The serial ports' bytes in the screen holes, their buffers and the serial chips.
;;
;; The firmware keeps the high byte of the port's ROM page in X, $C1 for port 1 and $C2 for port 2, so the addresses
;; indexed by it are $C0 below the ports' screen holes.
.scope Serial

;; Y for the serial port's part of the buffer.
SERIAL_BUFFER = 0

;; The port is for communications: it can be read, and has terminal mode.
FLAG_COMMUNICATIONS = 1

;; The other end has sent XOFF, and not yet XON.
FLAG_STOPPED = 2

;; A character came while the port looked for XON, and is held at <HeldCharacter>.
FLAG_CHARACTER_HELD = 4

;; Line feeds that come go to the program: the M command turns them off and on.
FLAG_KEEP_LINE_FEEDS = 8

;; XON and XOFF from the other end say when to send: the X command turns it on and off.
FLAG_XON_XOFF = 32

;; The interrupt goes on to the program's handler.
EXTERNAL_TO_USER = 64

;; A line feed follows each Return.
FLAG_LINE_FEED = 64

;; Terminal mode: the keyboard goes to the port and the port to the screen.
MODE_TERMINAL = 64

;; The firmware buffers what interrupts: keys only, as port 1's interrupt has nothing to buffer.
EXTERNAL_BUFFERED = 128

;; What is sent shows on the screen too.
FLAG_ECHO = 128

;; Y for the keyboard's part of the buffer.
KEY_BUFFER = 128

;; A command has started, and the next characters belong to it.
MODE_COMMAND = 128

;; The cursor while a command is typed.
;; Also: CMDCUR (IICREF84)
COMMAND_CURSOR = 191

.endscope

.scope SmartPort

;; There is no such command.
;; Also: BADCMD (IIGSFR87)
ERROR_BAD_COMMAND = 1

;; The code of `Status` for what a device is.
STATUS_DEVICE = 3

;; The count of parameters is wrong.
;; Also: BADPCNT (IIGSFR87)
ERROR_BAD_PARAMETER_COUNT = 4

;; The tries to receive a packet.
RECEIVE_TRIES = 5

;; <SmartPort::ReceivePacket>'s error for a packet with a wrong checksum.
BAD_CHECKSUM = 16

;; The bit of a drive's status byte for a disk.
STATUS_DISK_IN = 16

;; <SmartPort::ReceivePacket>'s error for a packet that does not end where it should.
NO_PACKET_END = 32

;; The unit does not have the control or status code.
;; Also: BADCTL (IIGSFR87)
ERROR_BAD_CONTROL = 33

;; The device failed: ProDOS's error for every one that it does not have.
;; Also: IOERROR (IIGSFR87)
ERROR_IO = 39

;; There is no such unit.
;; Also: NODRIVE (IIGSFR87)
ERROR_NO_DRIVE = 40

;; The disk cannot be written.
;; Also: NOWRITE (IIGSFR87)
ERROR_WRITE_PROTECTED = 43

;; The disk doesn't have the block.
;; Also: BADBLOCK (IIGSFR87)
ERROR_BAD_BLOCK = 45

;; There is no disk.
;; Also: OFFLINE (IIGSFR87)
ERROR_OFFLINE = 47

;; Errors from here on count as not fatal: ProDOS gets none.
ERROR_SOFT = 64

;; X for the disk port's switches: slot 6 times 16.
DISK_SWITCHES = 96

;; The bit of <SmartPort::CommandCounts> for a command that sends data to the device.
COMMAND_SENDS = 128

;; The byte that starts a packet, after the sync bytes.
PACKET_BEGIN = 195

;; The command, which only this firmware has, that reads a 5.25-inch disk's block to start from it.
COMMAND_START = 255

;; Where <SmartPort::BootCode> runs, and has its text.
BOOT_AREA = 768

;; The tries to send a packet.
SEND_TRIES = 3000

.endscope

.scope Accelerator continued

;; The bytes of the stack still to move.
CallCount = $00

.endscope

.scope MemoryCardTest continued

;; The step of the test: 1 for the address registers' bits, 2 for the count past the last address, 3 for the address
;; lines, 4 for a card full of zeros, 5 for one full of $FF, and 6 for one with a sequence.
Step = $00

.endscope

.scope SelfTest continued

;; The address of the next byte, or a part's first, low byte first, then the size of the part.
RomPointer = $00

.endscope

.scope SmartPort continued

;; The port's page while the machine looks for a disk to start from, 0 below it.
StartPointer = $00

.endscope

.scope Accelerator continued

;; The stack pointer.
SavedStack = $01

.endscope


;; Inherit: <Monitor:LOC1>
LOC1 = $01

.scope SelfTest continued

;; The page the RAM test is filling or checking, $01-$FF.
Page = $01

.endscope

.scope Accelerator continued

;; The command.
CallCommand = $02

.endscope

.scope SelfTest continued

;; The RAM test's pointer to the page, or for the pages $C0-$CF to the one in bank 1 of the language card.
Pointer = $02

;; The bytes left of the part.
RomSize = $02

.endscope

.scope Accelerator continued

;; The address that the program gave, or the control word.
CallWord = $03

.endscope

.scope SelfTest continued

;; The high byte of <SelfTest::Pointer>.
PointerHigh = $03

;; The number of passes the RAM test has left after this one.
PassesLeft = $04

;; The sum of the ROM's bytes, and the exclusive OR of its low bytes as it grew.
RomSum = $04

.endscope

.scope Accelerator continued

;; The error or 0.
CallError = $05

.endscope

.scope SelfTest continued

;; The value that a pass starts with, to fill and to check.
PassStart = $05

;; The exclusive OR in <SelfTest::RomSum>.
RomSumMix = $06

;; Not 0 while the second bank is in.
SecondBankIn = $07

;; The test in page zero.
;; Out: carry = set when the ROM is wrong
;; Keeps: A, X, Y
CompareRomSum = $08

.endscope


;; Inherit: <Monitor:CV>
CV = $25

.scope Mig continued

;; The first byte of page zero that a call saves.
SavedPage = $39

.endscope

.scope Disk35 continued

;; The place in the buffer, while the code needs Y.
SavedIndex = $3A

.endscope

.scope SmartPort continued

;; The low byte of the first group's address.
GroupIndex = $3A

.endscope

.scope Disk35 continued

;; The rest of the block's number while <Disk35::FindPlace> works, low byte first.
BlocksLeft = $3B

;; The checksum of the groups' first bytes, which goes with the second byte of each.
Checksum0 = $3B

;; The waits left before <Disk35::FindDrives> looks for the drives.
WaitsLeft = $3B

.endscope

;; The driver of the 5.25-inch drives that gives them blocks.
.scope Disk525

;; The exclusive OR of an address field's bytes.
FieldChecksum = $3B

.endscope

.scope SmartPort continued

;; The return address, and then the call's list of parameters.
ListPointer = $3B

.endscope

.scope Disk35 continued

;; The checksum of the groups' second bytes, which goes with the third byte of each.
Checksum1 = $3C

;; The looks for a nibble that are left, divided by 256, as a negative number.
SearchPages = $3C

.endscope

.scope Disk525 continued

;; The head's place in phases, half tracks, which goes to <Disk525::WantedPlace> step by step.
HeadPlace = $3C

.endscope

.scope Disk35 continued

;; The checksum of the groups' third bytes, which goes with the next one's first byte, rotated left.
Checksum2 = $3D

;; The steps left for the head, as a negative number.
StepsLeft = $3D

.endscope

.scope Disk525 continued

;; The steps done.
StepsDone = $3D

.endscope

.scope Disk35 continued

;; The nibble of the group's high bits.
GroupHighBits = $3E

;; The place in <Mig::InterleaveMap>.
Place = $3E

;; The nibble of the sector to find in a data field.
WantedSector = $3E

.endscope

.scope Disk525 continued

;; The first byte of a pair in an address field.
FieldBits = $3E

;; The wanted track's place.
WantedPlace = $3E

.endscope

.scope Disk35 continued

;; The nibble of the group's third byte.
ThirdNibble = $3F

;; The tries left.
TriesLeft = $3F

.endscope

.scope Disk525 continued

;; The place before a step.
LastPlace = $3F

.endscope

.scope Disk35 continued

;; The sectors left before the right one while <Disk35::CheckTrack> looks for it.
SectorsLeft = $40

.endscope

.scope SmartPort continued

;; The exclusive OR of a packet's bytes.
PacketChecksum = $40

;; The bits 7 of the next group to send, the first byte's in bit 6, with bit 7 set.
GroupHighBits = $41

;; The bits 7 of the odd bytes still to come.
OddHighBitsLeft = $41

.endscope

.scope MemoryCard continued

;; ProDOS's command, or SmartPort's.
Command = $42

.endscope

.scope MemoryCardTest continued

;; The address of one of the card's three address registers (2 bytes).
Register = $42

.endscope

.scope SmartPort continued

;; The command: ProDOS's, and the first byte of a command packet.
Command = $42

.endscope

.scope MemoryCard continued

;; The list's count of parameters.
ParameterCount = $43

;; ProDOS's unit: bit 7 is set for the second drive.
Unit = $43

.endscope

.scope SmartPort continued

;; The unit, ProDOS's or the list's.
CalledUnit = $43

;; The command's count of parameters, in a command packet. It takes the unit's place.
ParameterCount = $43

.endscope

.scope MemoryCard continued

;; ProDOS's buffer (2 bytes). SmartPort's list has the unit here.
ProDosBuffer = $44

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

.scope SmartPort continued

;; The caller's buffer.
Buffer = $44

.endscope

.scope MemoryCard continued

;; The caller's buffer (2 bytes).
Buffer = $45

.endscope

.scope MemoryCardTest continued

;; The byte to write, or that has to come back.
Expected = $45

.endscope

.scope SelfTest continued

;; Adds up the parts of <SelfTest::RomParts>.
;; Out: RomSum, RomSumMix = the sums
SumRom = $45

.endscope

.scope SmartPort continued

;; Where the device's status goes for ProDOS's: the status byte, and the count of blocks, low byte first.
DeviceStatus = $45

.endscope

.scope MemoryCard continued

;; ProDOS's block (2 bytes).
ProDosBlock = $46

.endscope

.scope MemoryCardTest continued

;; The card's size in banks of 64K, or 0 for 1 megabyte.
Banks = $46

.endscope

.scope SmartPort continued

;; The parameters after the buffer: a block, a size or a code.
Parameters = $46

.endscope

.scope MemoryCard continued

;; The block (3 bytes).
Block = $47

;; How many bytes to copy (2 bytes).
ByteCount = $47

;; The code of `Status` and `Control`.
Code = $47

.endscope

.scope MemoryCardTest continued

;; The bit of an address, and then what <MemoryCardTest::MixAddress> gives.
Mixed = $47

.endscope

.scope MemoryCard continued

;; DOS's pointer to the parameters of its sector reader and writer, RWTS.
DosParameters = $48

;; The address on the card (3 bytes). Bit 7 of the third is set for a buffer in auxiliary memory.
CardOffset = $49

.endscope

.scope MemoryCardTest continued

;; The passes done, in decimal, low byte first.
Passes = $49

.endscope

.scope SmartPort continued

;; A packet's count of groups. The bytes from here to $51 get the header of a packet, last byte first.
PacketGroups = $4B

;; A packet's count of bytes before the groups.
OddBytes = $4C

;; The size of a packet to send, low byte first.
PacketSize = $4D

;; The status of the packet received.
PacketStatus = $4D

;; The contents of a packet.
PacketPointer = $52

;; The groups in the contents.
GroupPointer = $54

;; The port, 5.
Port = $56

;; The bits of the size still to divide.
BitsLeft = $57

;; The bits 7 of the group being received, and then the first byte of the checksum.
GroupBits = $57

;; The bits 7 of the odd bytes to send, the first byte's in bit 6, with bit 7 set.
OddHighBits = $57

;; The unit of the device. Until <SmartPort::DeviceCall> makes the command packet, its count of parameters.
Unit = $58

;; The type of the packet to send.
PacketType = $59

;; The next group to send.
NextGroupPointer = $5A

.endscope

.scope SelfTest continued

;; A byte of page zero that <SelfTest::Passed> shifts right, repeating <SelfTest::SwitchTest> until it is 0; it holds
;; what the zero-page test left there.
SwitchPasses = $80

;; The parts of the ROM. $CFFF is left out, as reading it means something to an expansion ROM, and so are the second
;; bank's pages of the MIG, its checksum, and its $DD00-$DFFF.
RomParts = $9C

;; A count of <SelfTest::Passed>'s key checks, which starts the patterns when both Apple keys run the test again.
RerunSeed = $FF

.endscope


;; The 6502's stack page. While the auxiliary one is in, its first byte has main's stack pointer, by the IIe's
;; convention.
MainStackPointer = $0100

;; The processor's stack.
Stack = $0100

;; Where <HandleInterrupt> keeps the auxiliary stack's pointer, in that page, while it runs on main's.
AuxStackPointer = $0101

;; The bytes of <InputBuffer> that <WriteNumber> divides in, past the line it writes.
;; Also: BINL (IICREF84)
Dividend = $0214

;; The high byte of <Dividend>.
;; Also: BINH (IICREF84)
DividendHigh = $0215

.scope SmartPort continued

RunBootBlock = $0300

;; What the first bank shows when no disk starts. It stays in memory, and <SmartPort::ShowNoDisk> copies it too.
NoDiskText = $033F

.endscope

.scope MemoryCard continued

;; The card's size in banks of 64K, 0 for no card.
CardBanks = $03B8

.endscope

.scope Serial continued

;; The port's mode: <MODE_COMMAND> and <MODE_TERMINAL>.
;; Also: SERMODE (IICREF84)
Mode = $03B8

.endscope


;; The address <JumpMainAux> jumps to.
;; See: <TransferAddressHigh>
TransferAddress = $03ED

;; The high byte of <TransferAddress>.
TransferAddressHigh = $03EE

.scope MemoryCard continued

;; A byte that the card's test clears: <SerialBufferOwner>, so no port has the serial buffer after it.
ClearedByTest = $0438

.endscope

.scope Serial continued

;; The serial chip's status when the interrupt handler last looked at the port.
;; Also: ASTAT (IICREF84)
InterruptStatus = $0438

.endscope

.scope SmartPort continued

;; The kind of call: bit 7 is set for ProDOS's, and in the second ROM ($00) bit 6 for one
;; from this bank.
CallKind = $0473

.endscope


;; The language card's state, which <SwitchRomIn> saves for `RestoreLanguageCard`: what to add to
;; <LanguageCardRomWriteBank2>'s address for the switch that brings it back. <Mouse::SetMouse> uses it as scratch.
;; Also: ROMSTATE (IICREF84), MOUTEMP (IICREF84)
LanguageCardState = $0478

.scope MemoryCard continued

;; Half of <MemoryCard::CardBanks>: the high byte of the card's size in blocks, while it is prepared.
SizeInBlocksHigh = $0478

.endscope

.scope Mouse continued

;; The low byte of the lower bound that <Mouse::SetBounds> is given.
;; Also: MINL (IICREF84)
NewMinimum = $0478

.endscope

.scope Serial continued

;; Where the settings at power-up are in auxiliary memory: four for each port.
PortSettings = $0478

.endscope

.scope SmartPort continued

;; Port 5's <SmartPort::CallKind>.
Port5CallKind = $0478

.endscope

;; The IIc video firmware's state, in port 3's screen holes: bytes of the text screen's first page that the display does
;; not show.
.scope EightyColumns

;; The <CursorColumn at ::CursorColumn> the firmware last stored, so that it can tell when a program has changed
;; <CursorColumn at ::CursorColumn> itself.
;; Also: OLDCH (IICREF84)
LastCursorColumn = $047B

.endscope

.scope Mouse continued

;; The low byte of the position's lower bound. The vertical one's is at $04FD.
;; Also: MINXL (IICREF84)
Minimum = $047D

;; The low byte of the horizontal position.
;; Also: MOUXL (IICREF84)
PositionX = $047F

.endscope

.scope MemoryCard continued

;; The other byte that the card's test clears: <Serial::WritePosition>.
AlsoClearedByTest = $04B8

.endscope

.scope Serial continued

;; The characters of a printer's line, or 0 for a port that sends no Return or blanks of its own.
;; Also: PWDTH (IICREF84)
LineWidth = $04B8

.endscope

.scope SmartPort continued

;; The tries that are left, the low byte's to send. At the end the error, before ProDOS's takes its place.
TriesLeft = $04F3

.endscope


;; The control character `PerformControl` looks up.
;; Also: TEMP1 (IICREF84)
ControlCharacter = $04F8

.scope MemoryCard continued

;; The second bank's result: the error.
ReturnedError = $04F8

.endscope

.scope Mouse continued

;; The low byte of the upper bound that <Mouse::SetBounds> is given.
;; Also: MAXL (IICREF84)
NewMaximum = $04F8

.endscope

.scope SmartPort continued

;; What the program gets in X. <SmartPort::Port5CallKind> has the error for it.
FinalX = $04F8

.endscope

.scope EightyColumns continued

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

.scope Mouse continued

;; The low byte of the vertical position.
;; Also: MOUYL (IICREF84)
PositionY = $04FF

.endscope

.scope Serial continued

;; What the port's external interrupt does: <EXTERNAL_BUFFERED> and <EXTERNAL_TO_USER>. Port 1's is a line of the
;; external drive's connector, and port 2's comes from the keyboard (<KeyInterruptMode>).
;; Also: EXTINT (IICREF84)
ExternalInterruptMode = $0538

.endscope

.scope SmartPort continued

;; The high byte of the tries that are left to send, and then the error that the caller gets.
ReturnedError = $0573

.endscope

.scope MemoryCard continued

;; The second bank's result for X.
ReturnedX = $0578

.endscope

.scope Mouse continued

;; The high byte of <Mouse::NewMinimum>.
;; Also: MINH (IICREF84)
NewMinimumHigh = $0578

.endscope


;; The line a scroll is at.
;; Also: TEMPA (IICREF84)
ScrollLine = $0578

.scope EightyColumns continued

;; The column of the cursor, 0-79, which the firmware copies to <::CursorColumn> in 40 columns.
;; Also: OURCH (IICREF84)
CursorColumn = $057B

.endscope

.scope Serial continued

;; Where the next character goes in <Buffer>. The keyboard's part of the buffer has its own, $80 bytes further
;; (<KeyWritePosition>).
;; Also: TWSER (IICREF84)
WritePosition = $057C

.endscope

.scope Mouse continued

;; The high byte of <Mouse::Minimum>. The vertical one's is at $05FD.
;; Also: MINXH (IICREF84)
MinimumHigh = $057D

;; The high byte of <Mouse::PositionX>.
;; Also: MOUXH (IICREF84)
PositionXHigh = $057F

.endscope

.scope SelfTest continued

;; The text line where the self-test shows its messages: line 11 of page one, the middle of the screen.
MessageLine = $05A8

.endscope

.scope SmartPort continued

;; What the caller gets in X. All but the IIc Plus first have the return address's low byte here.
ReturnedX = $05F3

.endscope

.scope MemoryCard continued

;; The second bank's result for Y.
ReturnedY = $05F8

.endscope

.scope Mouse continued

;; The high byte of <Mouse::NewMaximum>.
;; Also: MAXH (IICREF84)
NewMaximumHigh = $05F8

.endscope


;; The bytes a scroll copies of a line, or of half a line in 80 columns, less one or not by the window's edges.
;; Also: TEMPY (IICREF84)
ScrollWidth = $05F8

.scope Serial continued

;; <ExternalInterruptMode> of port 1.
;; Also: EXTINT2 (IICREF84)
Port1InterruptMode = $05F9

;; <ExternalInterruptMode> of port 2, for the keyboard's interrupt: with <EXTERNAL_BUFFERED> the keys typed ahead go
;; into the keyboard's buffer.
;; Also: TYPHED (IICREF84)
KeyInterruptMode = $05FA

.endscope

.scope EightyColumns continued

;; The line of the cursor, 0-23: the firmware's copy of <CV>.
;; Also: OURCV (IICREF84)
CursorLine = $05FB

.endscope

.scope Serial continued

;; Where the next key goes in <Buffer>, $80-$FF.
;; Also: TWKEY (IICREF84)
KeyWritePosition = $05FC

;; The character of port 1 that <FLAG_CHARACTER_HELD> is about. Port 2's is $80 bytes further.
HeldCharacter = $05FE

.endscope

.scope Mouse continued

;; The high byte of <Mouse::PositionY>.
;; Also: MOUYH (IICREF84)
PositionYHigh = $05FF

.endscope

.scope Serial continued

;; The character that starts a command, or 0 for none.
;; Also: ESCHAR (IICREF84)
CommandCharacter = $0638

.endscope

.scope SmartPort continued

;; What the caller gets in Y, and before it in all but the IIc Plus the return address's high byte.
ReturnedY = $0673

.endscope

.scope MemoryCard continued

;; The low byte of the switch that brings back what the language card had before the call.
LanguageCardSwitch = $0678

.endscope

.scope Serial continued

;; The cursor's character before a command started.
;; Also: OLDCUR (IICREF84)
CursorBeforeCommand = $0679

;; The cursor's character for the end of terminal mode: <Serial::CursorBeforeCommand> as the mode started.
;; Also: OLDCUR2 (IICREF84)
CursorBeforeTerminal = $067A

.endscope

.scope EightyColumns continued

;; Bit 7 is set while the video firmware is off, so that <ScreenOut> prints as the older Apple IIs do.
;; Also: VFACTV (IICREF84)
FirmwareOff = $067B

.endscope

.scope Serial continued

;; Where the next character comes from in <Buffer>; the buffer is empty when it is the same as <WritePosition>. The
;; keyboard's is $80 bytes further (<KeyReadPosition>).
;; Also: TRSER (IICREF84)
ReadPosition = $067C

.endscope

.scope Mouse continued

;; The low byte of the position's upper bound. The vertical one's is at $06FD.
;; Also: MAXXL (IICREF84)
Maximum = $067D

;; What happened since the last look: <Mouse::MOVED>, and <Mouse::MODE_MOVE_INTERRUPT> for the next vertical blanking.
;; Also: MOUARM (IICREF84)
Pending = $067F

.endscope

.scope MemoryCard continued

;; <MemoryCard::PREPARED> once the firmware has found the card's size and made its directory.
CardState = $06B8

.endscope

.scope Serial continued

;; What the port does with characters: <FLAG_ECHO>, <FLAG_LINE_FEED> and <FLAG_COMMUNICATIONS>.
;; Also: FLAGS (IICREF84)
Flags = $06B8

.endscope


;; The bits of the serial chip's register that a command keeps.
;; Also: TEMP (IICREF84)
KeptBits = $06F8

.scope SmartPort continued

;; <SmartPort::PacketSize> while a packet goes out, low byte.
SavedSize = $06F8

;; How many devices there are.
DeviceCount = $06F9

.endscope

.scope EightyColumns continued

;; The column of Pascal's GOTOXY, once it came, or $FF while the firmware waits for it.
;; Also: XCOORD (IICREF84)
GotoXYColumn = $06FB

.endscope

.scope Serial continued

;; What emptying the keyboard's buffer sets besides <KeyWritePosition>: <KeyReadPosition>, but for the third ROM ($03),
;; where it is still the first two ROMs' address of that. So <KeyReadPosition> stays as it was, and the buffer isn't
;; empty but has what lies between the two. The fourth ROM has it right.
FlushedReadPosition = $06FC

;; Where the next key comes from in <Buffer>, $80-$FF.
;; Also: TRKEY (IICREF84)
KeyReadPosition = $06FC

;; The characters printed on this line.
;; Also: COL (IICREF84)
LineColumn = $0738

.endscope

.scope MemoryCard continued

;; X for a call, <MemoryCard::CARD_SWITCHES>.
SavedSwitches = $0778

.endscope

.scope SmartPort continued

;; The high byte of <SmartPort::SavedSize>.
SavedSizeHigh = $0778

.endscope

.scope EightyColumns continued

;; What the next blink puts at the cursor: the cursor's character, or the one it covers.
;; Also: NXTCUR (IICREF84)
NextCursorCharacter = $077B

.endscope

.scope Mouse continued

;; The high byte of <Mouse::Maximum>. The vertical one's is at $07FD.
;; Also: MAXXH (IICREF84)
MaximumHigh = $077D

.endscope

.scope Serial continued

;; The number typed in a command. The later ROMs have it in port 6's screen holes, as `AppleTalk::DriverPage` and then
;; the mouse are in port 7's.
;; Also: NUMBER (IICREF84)
CommandNumber = $077E

.endscope

.scope Mouse continued

;; The mouse's status for the program: the button in bits 7 and 6, the movement in bit 5, and what interrupted in bits 3
;; to 1, which are <Mouse::Mode>'s.
;; Also: MOUSTAT (IICREF84)
MouseStatus = $077F

.endscope

.scope EightyColumns continued

;; The character that shows the cursor, or 0 for the character under it in inverse, as the firmware shows it.
;; Also: CURSOR (IICREF84)
CursorCharacter = $07FB

.endscope

.scope Mouse continued

;; The mouse's mode, 0 to $0F: <Mouse::MODE_ON> and the bits for what interrupts the program.
;; Also: MOUMODE (IICREF84)
Mode = $07FF

.endscope

.scope MemoryCard continued

;; Where a disk's boot block goes.
BootBlock = $0800

.endscope

.scope Serial continued

;; The buffers, in auxiliary memory: 128 characters from the serial port, then 128 from the keyboard.
;; Also: THBUF (IICREF84)
Buffer = $0800

.endscope

.scope MemoryCardTest continued

;; Runs the test.
;;
;; It doesn't go back to its caller. At its end it returns to <MemoryCard::CallFromFirst>, but the first bank is in, and
;; the jump there goes into the middle of that bank's `HandleInterrupt`, which ends at a BRK, in the Monitor.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Also: STATTEST (IICMEM87)
Run = $2000

;; Step 1: six values that each address register must hold, the last of them $FF.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: ADDRESSTEST (IICMEM87)
TestRegisters = $204A

;; Step 2: from the last address but one, two accesses to the data must bring the address to 0.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: ROLLOVERTEST (IICMEM87)
TestCarry = $206F

;; Step 3: a different byte at each address with a single 1 bit. All of them must come back.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: ADDBUSTEST (IICMEM87)
TestLines = $208A

;; Steps 4 and 5: the whole card filled with zeros, and then with $FF.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: CLEARTEST (IICMEM87)
TestFilled = $20EA

;; Step 6: the whole card filled with a sequence, each byte the sum of the one before, of its address's low byte and of
;; what <MemoryCardTest::MixAddress> makes of the rest of the address, and of the carry from adding these.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: FULLTEST (IICMEM87)
TestSequence = $2137

;; Reports a failure: before <MemoryCardTest::FIRST_DATA_STEP> only that the address is bad, and from there the address
;; and which bits of the byte are wrong.
;; In: A = the byte read, X = <MemoryCard::CARD_SWITCHES>
Fail = $2197

;; Prints a period at the end of each bank of 64K, and ends the test for ESC.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Out: zero = set at the card's end
EndBank = $21E4

;; Makes a number of the page of the card's address, for the sequence.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Out: A = 0, MemoryCardTest::Mixed = the number
;; Also: COMPUTED (IICMEM87)
MixAddress = $21FD

;; Starts a line, clears it, and makes the card's address 0.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Out: A = 0
StartLine = $220B

;; Makes the card's address 0.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Out: A = 0
;; Keeps: X, Y
ClearAddress = $2211

;; Writes a byte to each of the card's address registers.
;; In: A = the byte, X = <MemoryCard::CARD_SWITCHES>
;; Keeps: A, X, Y
SetAddress = $2213

;; Prints a message. Its last byte has bit 7 set.
;; In: A = its number
PrintMessage = $221D

;; Where each message starts in <MemoryCardTest::Messages>, by its number.
MessageOffsets = $2230

;; The messages.
Messages = $2241

;; The size for <MemoryCardTest::Banks> 0.
OneMegabyte = $2241

;; The size of one of the card's four rows of chips.
Size256K = $2246

;; The size of two rows.
Size512K = $224A

;; The size of three rows.
Size768K = $224E

;; The seconds of a pass for 1 megabyte.
Time180 = $2252

;; The seconds of a pass for 256K.
Time45 = $2255

;; The seconds of a pass for 512K.
Time90 = $2257

;; The seconds of a pass for 768K.
Time135 = $2259

;; <MemoryCardTest::MESSAGE_TITLE>.
Title = $225C

;; <MemoryCardTest::MESSAGE_SECONDS>.
Seconds = $2288

;; <MemoryCardTest::MESSAGE_FAILED>, with three bells.
Failed = $229D

;; <MemoryCardTest::MESSAGE_OK>.
Passed = $22AE

;; <MemoryCardTest::MESSAGE_ADDRESS>.
BadAddress = $22B8

;; <MemoryCardTest::MESSAGE_DATA>.
BadData = $22C5

;; <MemoryCardTest::MESSAGE_DASH>.
Dash = $22D0

;; <MemoryCardTest::MESSAGE_DEALER>.
Dealer = $22D3

;; <MemoryCardTest::MESSAGE_PASSES>.
PassCount = $22EB

;; What <MemoryCardTest::TestRegisters> writes, from the last to the first.
RegisterValues = $22F4

.endscope

.scope MemoryCard continued

;; DOS's address for its `INIT` command, less one.
DosInitCommand = $9D1E

;; DOS's report of a syntax error.
DosSyntaxError = $A6C4

;; DOS's sector reader and writer, RWTS.
DosSectorEntry = $BD00

;; ProDOS's entry, a jmp. Pascal has 0 at its address, and anything else is taken for DOS.
SystemEntry = $BF00

;; The low byte of the card's address, at $C0C0. Each access of <MemoryCard::CardData> adds 1 to the address.
CardAddress = $BFF8

.endscope

.scope Serial continued

;; The chip's data register.
;; Also: SDATA (IICREF84)
ChipData = $BFF8

.endscope

.scope MemoryCard continued

;; The middle byte of the card's address, at $C0C1.
CardAddressMiddle = $BFF9

.endscope

.scope Serial continued

;; The chip's status register. Reading it ends the chip's interrupt, and writing it resets the chip.
;; Also: SSTAT (IICREF84)
ChipStatus = $BFF9

.endscope

.scope MemoryCard continued

;; The high bits of the card's address, at $C0C2: bits 0 to 3. The others read as ones.
CardAddressHigh = $BFFA

.endscope

.scope Serial continued

;; The chip's command register: parity, echo, the transmitter, the receiver's interrupt and DTR.
;; Also: SCOMD (IICREF84)
ChipCommand = $BFFA

.endscope

.scope MemoryCard continued

;; The byte at the card's address, at $C0C3.
CardData = $BFFB

.endscope

.scope Serial continued

;; The chip's control register: stop bits, bits of a character, clock and speed.
;; Also: SCNTL (IICREF84)
ChipControl = $BFFB

.endscope

.scope SelfTest continued

;; The address the switch tables count from: one below the soft switches at $C000, so that 0 can end a group.
SwitchBase = $BFFF

.endscope


;; Bit 7 is set while the mouse's horizontal movement interrupts.
;; Also: MOUXINT (IICREF84)
MouseXInterrupt = $C015

;; Bit 7 is set while the mouse's vertical movement interrupts.
;; Also: MOUYINT (IICREF84)
MouseYInterrupt = $C017

;; Bit 7 is set while the start of vertical blanking interrupts.
;; Also: VBLINT (IICREF84)
VerticalBlankInterrupt = $C019

;; Swaps the two ROM banks: any access to $C028.
;; Also: ROMBANK (IICTRM89)
RomBankToggle = $C028

;; Ends the mouse's movement interrupts, on any access.
;; Also: MOUCLR (IICREF84)
ClearMouseInterrupts = $C048

;; The first of the eight interrupt switches at $C058-$C05F, which answer in place of the annunciators only between
;; <InterruptSwitchesOn> and <InterruptSwitchesOff>.
;;
;; In order they turn the mouse's interrupts off and on, turn vertical blanking's off and on, and make X0, then Y0,
;; interrupt as it rises and as it falls: the signals whose edges are the mouse's steps, where <MouseX1> and <MouseY1>
;; give the direction.
;; Also: IOU (IICREF84), MOUDSBL (IICREF84)
InterruptSwitches = $C058

.scope Accelerator continued

;; Four writes of <Accelerator::UNLOCK_VALUE> unlock the registers, one of <Accelerator::LOCK_VALUE> locks them, and
;; another value turns the accelerator off.
Lock = $C05A

.endscope


;; Turns vertical blanking's interrupts off, among <InterruptSwitches>.
VerticalBlankOff = $C05A

.scope Accelerator continued

;; A write turns the accelerator on.
Enable = $C05B

.endscope


;; Turns vertical blanking's interrupts on, among <InterruptSwitches>.
VerticalBlankOn = $C05B

.scope Accelerator continued

;; The parts that are slow: the speaker in bit 0, and the ports in bits 1 to 7.
SlowParts = $C05C

;; A register that gets 0.
Register5D = $C05D

;; A register that gets $40 and then 0, but $C0 at the start.
Register5E = $C05E

;; Bit 6 is set for slow paddles.
Register5F = $C05F

.endscope


;; The mouse's button: bit 7 is clear while it is down.
;; Also: MOUBUT (IICREF84)
MouseButton = $C063

;; The direction of the mouse's horizontal movement, in bit 7.
;; Also: MOUX1 (IICREF84)
MouseX1 = $C066

;; The direction of the mouse's vertical movement, in bit 7.
;; Also: MOUY1 (IICREF84)
MouseY1 = $C067

;; Takes <InterruptSwitches> out again, on a write.
;; Also: IOUDSBL (IICREF84)
InterruptSwitchesOff = $C078

;; Brings <InterruptSwitches> in, on a write. Like every address from $C070 to $C07F it also ends vertical blanking's
;; interrupt and starts the paddles' timers.
;; Also: IOUENBL (IICREF84)
InterruptSwitchesOn = $C079

.scope SelfTest continued

;; Turns IOUDIS on, on a write. Bit 7 of a read is its state.
IouDisable = $C07E

;; Turns IOUDIS off, on a write. Bit 7 of a read is double hi-res's state, set after <Annunciator3On>.
IouEnable = $C07F

.endscope

;; The switches of the built-in IWM, in slot 6. Reading one, or writing it, turns it.
.scope Iwm

;; Turns phase 0 off: CA0.
Phase0Off = $C0E0

;; Turns phase 0 on: CA0.
Phase0On = $C0E1

;; Turns phase 1 off: CA1.
Phase1Off = $C0E2

;; Turns phase 1 on: CA1.
Phase1On = $C0E3

;; Turns phase 2 off: CA2.
Phase2Off = $C0E4

;; Turns phase 2 on: CA2.
Phase2On = $C0E5

;; Turns phase 3 off: LSTRB.
Phase3Off = $C0E6

;; Turns phase 3 on: LSTRB, which gives the drive the command.
Phase3On = $C0E7

;; Turns the drive line off.
MotorOff = $C0E8

;; Turns the drive line on.
MotorOn = $C0E9

;; Selects drive 1.
SelectDrive1 = $C0EA

;; Selects drive 2.
SelectDrive2 = $C0EB

;; Turns Q6 off: the data register, or the handshake with Q7 on, whose bit 7 is set when the IWM can take a byte, and
;; bit 6 while it has one to write.
DataLatch = $C0EC

;; Turns Q6 on: the status register, or with Q7 on the data to write.
LoadLatch = $C0ED

;; Turns Q7 off.
ReadMode = $C0EE

;; Turns Q7 on.
WriteMode = $C0EF

.endscope


;; Handles an interrupt of the mouse, or else of the serial ports and the keyboard, for the first bank's
;; `HandleDeviceInterrupt`.
;;
;; The mouse's are vertical blanking, then a step of its movement (<Mouse::HandleMovement>). At vertical blanking the
;; interrupts stay on for <Mouse::MODE_EVERY_BLANK> only. The program gets it when the mode asks for it and there is
;; what it asks for: any blanking, the button down, or a movement since the last one. If a port has an interrupt then
;; too, the carry tells only of that one.
;; In: X = <MouseX1>, Y = <MouseY1>, read as soon as the interrupt came
;; Out: carry = clear when it is done, set when the program has to handle it
;; Also: MOUSEINT (IICREF84)
HandleInterrupt = $C100

;; Where the first ROM bank's firmware goes in the second bank, by ROM_VERSION where the places differ.
;;
;; From the second ROM on the IIc has two banks of 16K, and any access to <RomBankToggle> swaps them for the whole of
;; $C100-$FFFF. The addresses here are the second bank's: only code that has just swapped the banks can jump to them.
.scope SecondBank

;; Handles an interrupt of the mouse, then of the serial ports: the first ROM's `Mouse::HandleInterrupt` and
;; `Serial::HandleInterrupt`.
HandleInterrupt = $C100

.endscope

.scope HandleInterrupt

;; Finds which of the mode's interrupts have a reason. <Mouse::Pending> never has the bits of
;; <Mouse::MODE_EVERY_BLANK>.
;; Also: CVNOVBL (IICREF84)
KeepBlanking = $C118

;; Also: CVMOVED (IICREF84)
TestButton = $C124

;; Keeps the reasons in the status, and the carry, which is set until here, only with one.
;; Also: CVBUT (IICREF84)
Record = $C12B

.endscope

.scope Mouse continued

;; Moves the position a step each way that the mouse went. It stops at a bound; a position already past one goes on.
;; Then it goes on with the serial ports when the mouse's interrupts leave something to do.
;;
;; X1 or Y1 says which way: set is right, and for Y up. With <Mouse::MODE_MOVE_INTERRUPT> it turns on vertical
;; blanking's interrupt, at which the program gets its own. With <Mouse::MODE_PROGRAM_HANDLES> it moves nothing, and
;; leaves the interrupt on for the program.
;; In: X = <MouseX1>, Y = <MouseY1>, carry = as <HandleInterrupt> returns it when the mouse has not moved
;; Out: carry = clear when it is done, set when the program has to handle it
;; Also: CHKMOU (IICREF84)
HandleMovement = $C136

.endscope

.scope Serial continued

;; Y for each port's chip, indexed by the port: $A0 for port 1's and $B0 for port 2's.
;;
;; They are two bytes of <Serial::ServicePort>'s code.
;; Also: DEVNO (IICREF84)
ChipIndex = $C142

.endscope

.scope Mouse continued
.scope HandleMovement

;; Goes on with Y, whose direction is the other way round.
;; Also: CMLOOP (IICREF84)
NextAxis = $C14B

;; Moves along one axis: bit 7 of A set adds 1.
;; Also: CMXMOV (IICREF84)
Move = $C155

;; Also: CMLOK (IICREF84)
Decrease = $C168

;; Also: CMNTO (IICREF84)
DecreaseLow = $C170

;; At the upper bound it stays.
;; Also: CMRGHT (IICREF84)
Increase = $C175

;; Also: CMROK (IICREF84)
IncreaseLow = $C182

;; Also: CMNOINT (IICREF84)
AxisDone = $C18A

;; Ends the interrupts, and marks the movement.
;; Also: CMNOY (IICREF84)
Finish = $C18E

;; Also: CMNOVBL (IICREF84)
MarkMoved = $C1A1

;; Also: XMDONE (IICREF84)
Done = $C1AD

.endscope
.endscope

.scope Serial continued

;; Returns with the carry set: the interrupt is not the port's own, or the program has to handle it.
;; Out: carry = set
;; Keeps: A, X, Y
;; Entry:
;;   Return = only returns, with the carry as it is
;; Also: NOTACIA (IICREF84)
NotServed = $C1B2

.endscope

.scope Serial continued
.scope NotServed

;; Only returns, with the carry as it is.
Return = $C1B3

.endscope
.endscope

.scope Serial continued

;; Handles an interrupt of either serial port, and returns to the first bank.
;; Out: carry = clear when it is done, set when the program has to handle it, or it was another interrupt
HandleInterrupt = $C1B4

;; Handles an interrupt of either serial port, port 2 first. Port 2's chip also has the keyboard's.
;; Out: carry = clear when it is done, set when the program has to handle it, or it was another interrupt
;; Also: ACIAINT (IICREF84)
HandlePorts = $C1BA

;; Handles an interrupt of one port.
;;
;; A port whose transmitter interrupts is the program's, and its status is not read.
;; In: X = the port
;; Out: carry = clear when it is done, set when the program has to handle it, or the port did not interrupt
;; Keeps: X
;; Also: ACIATST (IICREF84)
HandlePort = $C1C2

;; Does what a port's status asks for: a key into its buffer, or a character into the serial buffer.
;;
;; The external interrupt, at the chip's DSR input, is a line of the external drive's connector on port 1, and the
;; keyboard's on port 2. By <Serial::ExternalInterruptMode> it goes to the program or is dropped, and a key can be
;; buffered. While keys are buffered, Control-X with Closed Apple down empties their buffer; the third ROM ($03) then
;; sets only one of its two positions, and writes the other where it used to be.
;;
;; A character that came is only taken when the chip's receiver interrupts and the port has the buffer. Without the
;; receiver's interrupt the character waits in the chip; without the buffer it is the program's.
;; In: A = the chip's status, X = the port, Y = the port's byte in <Serial::ChipIndex>
;; Out: carry = clear when it is done, set when the program has to handle it
;; Keeps: X
;; Also: AITST2 (IICREF84)
ServicePort = $C1D6

.endscope

.scope Serial continued
.scope ServicePort

;; Also: AIPORT2 (IICREF84)
CheckExternal = $C1DC

;; Also: AINOFLSH (IICREF84)
EndKey = $C200

;; Also: AIEATIT (IICREF84)
DropExternal = $C208

;; The carry takes the external interrupt that is left for the program, and bit 5 whether a character came.
;; Also: AIPASS (IICREF84)
CheckCharacter = $C20A

.endscope
.endscope

.scope Serial continued

;; Puts a character into a buffer. When the buffer is full, the character is lost.
;; In: A = the character, Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Keeps: A, X, Y, carry
;; Entry:
;;   PullCarry = pulls the carry, and returns
;;   Done = the return, which <Serial::ServicePort> shares
;; Also: PUTBUF (IICREF84)
PutInBuffer = $C228

;; <Serial::HoldIndexes>, indexed by the port.
HoldIndex = $C234

.endscope

.scope Serial continued
.scope PutInBuffer

;; Also: PBOK (IICREF84)
CheckFull = $C235

;; Also: PBFULL (IICREF84)
Store = $C23D

;; Pulls the carry, and returns.
PullCarry = $C24D

;; Also: ACIADONE (IICREF84)
Done = $C24E

.endscope
.endscope

.scope SecondBank continued

;; Sends a character to a port's chip once it can take it, and a line feed after a Return.
SendToChip = $C24F

.endscope

.scope Serial continued

;; Sends a character, for the first bank's call.
;; In: A = the character, X = the port
;; Keeps: A, X
SendToChip = $C24F

;; Waits until the serial chip can take a character and the other end is ready, and sends it. After a Return it sends
;; the line feed, when the port has <Serial::FLAG_LINE_FEED>, and starts the line's count again.
;;
;; With <Serial::FLAG_XON_XOFF> it also waits while the other end has sent XOFF and not yet XON. It looks for them
;; among the characters that come, and holds one that is neither for <Serial::ReceiveCharacter>; the port that has the
;; buffer leaves that to the interrupts.
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT3 (IICREF84)
SendDirect = $C255

.endscope

.scope Serial continued
.scope SendDirect

;; Also: SORDY (IICREF84)
Wait = $C25E

;; Also: CLRCOL (IICREF84)
StartLine = $C2A5

;; Also: SODONE (IICREF84)
Done = $C2AA

.endscope
.endscope

.scope SecondBank continued

;; Reads the status of a port's chip.
ReadStatus = $C2AC

.endscope

.scope Serial continued

;; Reads the status of a port's chip, for the first bank's call.
;; In: X = the port
;; Out: A = the status
;; Keeps: X
ReadStatus = $C2AC

;; Reads the status of a port's chip.
;;
;; Reading it ends the chip's interrupt, so with one waiting it does the interrupt handler's work first
;; (<Serial::ServicePort>), with interrupts off.
;; In: X = the port
;; Out: A = the status, Y = the port's byte in <Serial::ChipIndex>
;; Keeps: X, carry
CheckStatus = $C2B2

.endscope

.scope SecondBank continued

;; Takes a character that came from a port.
Receive = $C2C3

.endscope

.scope Serial continued

;; Takes a character that came from the port, for the first bank's call.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Keeps: X
Receive = $C2C3

;; Takes a character that came from the port: out of the buffer when the port has it, or the one that
;; <Serial::SendDirect> holds, or else from the chip.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Also: XRDSER (IICREF84)
ReceiveCharacter = $C2C9

;; Takes a character from the port's chip, if one came that <Serial::TakeFromChip> does not keep.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Entry:
;;   Done = the return, which <Serial::ReceiveCharacter> shares
;; Also: XNOSBUF (IICREF84)
ReceiveFromChip = $C2E9

.endscope

.scope Serial continued
.scope ReceiveFromChip

;; Also: ACDONE (IICREF84), XRDSNO (IICREF84)
Done = $C2F4

.endscope
.endscope

.scope Serial continued

;; Y for each port's byte at <Serial::HeldCharacter>.
HoldIndexes = $C2F5

.endscope

.scope SecondBank continued

;; Takes the next character out of a buffer.
TakeFromBuffer = $C2F7

.endscope

.scope Serial continued

;; Takes the next character out of a buffer, for the first bank's call.
;; In: Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Out: carry = set for a character, A = the character
;; Keeps: X
TakeFromBuffer = $C2F7

;; Takes the next character out of a buffer.
;; In: Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Also: GETBUF (IICREF84)
NextFromBuffer = $C2FD

.endscope

.scope Serial continued
.scope NextFromBuffer

;; Also: GBNOOVR (IICREF84)
StorePosition = $C30D

;; Also: GBEMPTY (IICREF84)
Done = $C321

.endscope
.endscope

.scope Serial continued

;; Takes a character from the port's chip, unless it is one the firmware keeps for itself: a line feed without
;; <Serial::FLAG_KEEP_LINE_FEEDS>, and XON and XOFF with <Serial::FLAG_XON_XOFF>, which clear and set
;; <Serial::FLAG_STOPPED>. They count with bit 7 set or clear.
;; In: X = the port, Y = the port's byte in <Serial::ChipIndex>
;; Out: carry = set for a character, clear for one that is dropped, A = the character
;; Keeps: X
TakeFromChip = $C322

.endscope


;; Copies memory between main and auxiliary RAM, for `Port3::AuxMove`, and restores the switches that pick the RAM
;; that reads and writes reach.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after the last, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: MOVEAUX (IICREF84)
CopyMainAux = $C34E

.scope SecondBank continued

;; Copies memory between main and auxiliary RAM.
CopyMainAux = $C34E

.endscope

.scope CopyMainAux

;; Also: MOVEC2M (IICREF84)
ToMain = $C361

;; Also: MOVELOOP (IICREF84), MOVESTRT (IICREF84)
Next = $C367

;; Also: NEXTA1 (IICREF84)
Compare = $C371

;; Also: CO1 (IICREF84)
CheckLast = $C37F

;; Also: C03 (IICREF84)
RestoreReads = $C38A

;; Also: MOVERET (IICREF84)
Done = $C393

.endscope


;; Jumps to <TransferAddress> in main or auxiliary memory, for `Port3::AuxTransfer`. The address is read from the
;; memory that was read before, waits on the stack, and is stored where the program that runs next sees it.
;; In: carry = set to run in auxiliary memory, clear for main, overflow = set for the auxiliary zero page and stack,
;;     clear for main's
;; Also: XFER (IICREF84)
JumpMainAux = $C397

.scope SecondBank continued

;; Jumps to an address in main or auxiliary memory.
JumpMainAux = $C397

.endscope

.scope JumpMainAux

;; Also: XFERC2M (IICREF84)
ToMain = $C3AA

;; Also: XFERZP (IICREF84)
StoreAddress = $C3B0

;; Also: XFERAZP (IICREF84)
ToAuxiliaryZeroPage = $C3C0

;; Also: JMPDEST (IICREF84)
Jump = $C3C3

.endscope

.scope SelfTest continued

;; Tests pages $01-$FF with five passes of patterns, then goes on to the auxiliary memory or to <SelfTest::SwitchTest>.
;;
;; Each pass fills every page with a running sum, A plus one of <SelfTest::Patterns> for each byte in turn, then checks
;; it from the same start; a mismatch goes to <SelfTest::Failed> with the bad bits. Pages $C0-$CF, the I/O space, test
;; bank 1 of the language card's $D000-$DFFF instead, and $D000-$FFFF are tested with bank 2 selected. This bank's code
;; is below $D000 here, as the language card's RAM hides what is above.
;;
;; With main memory tested, it selects the auxiliary RAM and page zero, and tests again from
;; <SelfTest::Run::ZeroPage>. Then <SelfTest::SwitchTest> follows, with main's page zero.
;; In: A = the start of the patterns, X = 0
RamTest = $C3C6

.endscope

.scope Mouse continued

;; The first bank's input entry of the mouse, for `BASIC`: its low byte is the same for ports 4 and 7.
InputEntry = $C405

.endscope

.scope SelfTest continued

;; Shows a failure in the middle of the text screen and hangs: "RAM" or "RAM ZP" with the bad bits, or with no bad
;; bits "MMU", "IOU" or "GLU".
;;
;; It first selects main memory and 40 columns, text and page one, and clears the text page. A failure of the RAM shows
;; "RAM" (the start of <SelfTest::RamZeroPageText>), one of page zero "RAM ZP", after a "*" when auxiliary memory was
;; being tested, then the bits from 7 down to 0 as "0" or "1", 1 for a bad bit. A failure of a switch shows its chip.
;;
;; The IIc Plus only clears the page of the screen that has the messages. It doesn't hang but sends the result to the
;; disk port, and both Apple keys run the test again.
;; In: A = the bad bits
;; Entry:
;;   ZeroPage = a failure of page zero: A = the bad bits, carry = clear
;;   Switches = a failure of a switch: X = 0, carry = clear for an MMU switch, set for an IOU switch, and the switch's
;;     index pushed
Failed = $C472

.endscope

.scope SelfTest continued
.scope Failed

;; A failure of page zero, with the carry clear. Overflow becomes set when auxiliary memory was being tested.
ZeroPage = $C473

;; A failure of a switch, from <SelfTest::SwitchTest>. A blank is in A while the switches turn off.
Switches = $C47D

;; <SelfTest::ClearFailureText> comes back here.
Cleared = $C480

.endscope
.endscope

.scope MemoryCard continued

;; The first bank's <MemoryCard::DosEntry>.
DosEntry = $C4D1

.endscope

.scope SelfTest continued

;; Tests the soft switches, then goes on to <SelfTest::Passed>: for each pattern from $7F down to $00, sets each switch
;; of a group by one bit of the pattern, then checks each switch's state.
;;
;; A 0 bit sets the switch in <SelfTest::SwitchesOff> and a 1 the one in <SelfTest::SwitchesOn>;
;; <SelfTest::SwitchStates> gives the status read that must follow. The pattern is rotated right through the carry to
;; set the switches, from the group's first, and back left to check them, from its last. A mismatch goes to
;; <SelfTest::Failed::Switches>.
SwitchTest = $C4DF

;; Ends a self-test that passed: repeats <SelfTest::SwitchTest> while shifting <SelfTest::SwitchPasses> right leaves
;; bits, clears the text page, then waits: both Apple keys held run <SelfTest::Run> again, otherwise <SelfTest::ShowOk>
;; shows "System OK".
;;
;; The IIc Plus only clears the page of the screen that has the messages, and then tests the ROM. When that is wrong it
;; shows "ROM" instead, and either way waits for both Apple keys after it.
;; Entry:
;;   CheckKeys = the key check, which <SelfTest::ShowOk> goes back to
Passed = $C52F

.endscope

.scope SelfTest continued
.scope Passed

;; The key check, which <SelfTest::ShowOk> goes back to. Both Apple keys run the test again, from the next
;; <SelfTest::RerunSeed>.
CheckKeys = $C545

.endscope
.endscope

.scope SelfTest continued

;; Shows "System OK" (<SelfTest::SystemOkText>) on the text page and goes back to <SelfTest::Passed::CheckKeys>.
ShowOk = $C555

.endscope

.scope SmartPort continued

;; Calls from one ROM bank a routine of the other. The code is at the same address in both, but for the jsr: the bank
;; that runs after the first switch is the other one, and its jsr is the one that counts.
;;
;; Called here, it runs what <SmartPort::StartOrReset> has put at $0300, to read the first block of a disk and start it.
;; The jsr here is what the first bank calls.
;; In: X = the port's page, for the code at $0300
;; Entry:
;;   Second = the same, for the port's second drive; the jsr here is the first bank's for the calls to the drives
CallFirstBank = $C57A

.endscope

.scope SmartPort continued
.scope CallFirstBank

;; Called here, it runs the code at $0320 for the unit that is set.
Second = $C584

.endscope
.endscope

.scope MemoryCard continued

;; Copies bytes from the card to memory.
;;
;; The language card's RAM is in during the copy, if the caller had it in, so a buffer there works too. Main or
;; auxiliary memory is written by bit 7 of the address on the card.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError = <MemoryCard::BAD_BLOCK> for an address past the card's end
;; Out: MemoryCard::ReturnedY = the count's high byte
;; Out: MemoryCard::ReturnedX = the count's low byte, or for a low byte of 0 what it was before
;; Keeps: X
;; Entry:
;;   BadAddress = reports <MemoryCard::BAD_BLOCK> and reads the ROM again
;; Also: PREAD (IICMEM87)
ReadBytes = $C58E

.endscope

.scope MemoryCard continued
.scope ReadBytes

;; Reports <MemoryCard::BAD_BLOCK> and reads the ROM again.
BadAddress = $C5FC

.endscope
.endscope

.scope MemoryCard continued

;; Copies bytes from memory to the card, as <MemoryCard::ReadBytes> does the other way, but gives the count's low byte
;; for a count of whole pages too.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError = <MemoryCard::BAD_BLOCK> for an address past the card's end
;; Out: MemoryCard::ReturnedX, MemoryCard::ReturnedY = the count of bytes, low byte first
;; Keeps: X
;; Also: PWRITE (IICMEM87)
WriteBytes = $C605

;; What `Status` gives for unit 1: the status, which has the size in blocks, and the rest of the device's information
;; block. <MemoryCard::UnitStatus> puts the size's middle byte in.
;; Also: STATTBL (IICMEM87)
Information = $C675

;; How many parameters the list of each call must have, by the call's number, or <MemoryCard::ANY_COUNT>.
;; Also: PARMTBL (IICMEM87)
ParameterCounts = $C68E

;; The routine of each call, by the call's number.
;; Also: UNDTBL (IICMEM87)
Routines = $C6A8

;; Starts the card's program for the first bank, or makes DOS use the card: <MemoryCard::ReadBootBlock> with the ROM
;; read in place of the language card's RAM.
;; In: A = <InputHookHigh>
Start = $C6C2

.endscope

.scope SecondBank continued

;; Starts the program on the memory card.
StartMemoryCard = $C6C2

.endscope

;; The mouse's calls for the first bank. Each keeps X, and returns with the carry as the routine does.
.scope MouseCalls

;; <Mouse::SetMouse> for the first bank.
SetMouse = $C6CF

.endscope

.scope SecondBank continued

;; The mouse's SETMOUSE.
SetMouse = $C6CF

.endscope

.scope MouseCalls continued

;; <Mouse::ServeMouse> for the first bank.
ServeMouse = $C6DA

.endscope

.scope SecondBank continued

;; The mouse's SERVEMOUSE.
ServeMouse = $C6DA

.endscope

.scope MouseCalls continued

;; <Mouse::ReadMouse> for the first bank.
ReadMouse = $C6E5

.endscope

.scope SecondBank continued

;; The mouse's READMOUSE.
ReadMouse = $C6E5

.endscope

.scope MouseCalls continued

;; <Mouse::ClearMouse> for the first bank.
ClearMouse = $C6F0

.endscope

.scope SecondBank continued

;; The mouse's CLEARMOUSE.
ClearMouse = $C6F0

.endscope

.scope MouseCalls continued

;; <Mouse::SetBounds> for the first bank.
SetBounds = $C6FB

.endscope

.scope SecondBank continued

;; The mouse's CLAMPMOUSE.
SetBounds = $C6FB

.endscope

.scope MouseCalls continued

;; <Mouse::HomeMouse> for the first bank.
HomeMouse = $C706

.endscope

.scope SecondBank continued

;; The mouse's HOMEMOUSE.
HomeMouse = $C706

.endscope

.scope MouseCalls continued

;; <ResetMouse> for the first bank.
ResetMouseCall = $C711

.endscope

.scope SecondBank continued

;; The mouse's INITMOUSE.
ResetMouse = $C711

.endscope

.scope MouseCalls continued

;; Returns to the first bank, for <MemoryCard::Start> too.
ReturnToFirst = $C719

.endscope

.scope MouseArrivals

;; For the first bank's SETMOUSE.
SetMouse = $C71C

;; For the first bank's SERVEMOUSE.
ServeMouse = $C722

;; For the first bank's READMOUSE.
ReadMouse = $C728

;; For the first bank's CLEARMOUSE.
ClearMouse = $C72E

;; For the first bank's CLAMPMOUSE.
SetBounds = $C734

;; For the first bank's HOMEMOUSE.
HomeMouse = $C73A

;; For the first bank's INITMOUSE.
ResetMouse = $C740

.endscope


;; Copies the interrupt vector to the language card's RAM, in the first bank: the write runs here, and then the first
;; bank's jump, which has the same bytes. The first bank's code keeps X.
CopyInterruptVector = $C746

.scope MemoryCard continued

;; For the first bank's `MemoryCard::ReadBootBlock`.
StartArrival = $C74C

;; Performs a call to the memory card for the first bank, which has written to <RomBankToggle> at the same address:
;; with the ROM read in place of the language card's RAM.
;;
;; It keeps the switch that puts the language card back for <MemoryCard::ReadBytes> too.
;; In: A = the call: twice SmartPort's command, plus the unit, or from <MemoryCard::FIRST_PRODOS_CALL> up the others
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Keeps: X
CallFromFirst = $C752

.endscope

.scope SelfTest continued

;; Selects main memory, 40 columns, text and page one, and clears the page of the text screen that has the messages, for
;; <SelfTest::Failed>, which goes on at <SelfTest::Failed::Cleared>.
;; Keeps: X, carry
ClearFailureText = $C763

.endscope


;; Ends an interrupt that came while this bank was in: the first bank jumps to its own copy of these bytes, whose write
;; brings this rti.
ReturnFromInterrupt = $C780

;; Returns to a caller in the first bank.
;;
;; At $C784.
;; Keeps: A, X, Y, carry
ReturnToOtherBank = $C784

.scope ReturnToOtherBank

;; Returns: bit 6 of its opcode is set, for <InterruptInFirstBank>.
Return = $C787

.endscope


;; Resets, in the first bank: this bank's vectors for reset and NMI point here.
;;
;; At $C788.
ResetInFirstBank = $C788

;; Handles an interrupt or a BRK that came in this bank, in the first one: this bank's vector for them points here.
;;
;; At $C78E.
InterruptInFirstBank = $C78E

;; Points both hooks at the video firmware, in the first bank.
;;
;; At $C797. The jump here is for the first bank's `SmartPort::CallInSecondBank`, which the IIc Plus doesn't use: there
;; it goes to <SmartPort::SendZero>, at the same address, and nothing uses it.
;; Keeps: carry
SetBothHooks = $C797

;; Points both hooks at the keyboard and the screen, in the first bank.
;;
;; At $C79D. The jump here is for the first bank's `ReadMouseLineInSecondBank`.
ResetBothHooks = $C79D

;; Where the first bank's calls arrive, each at the address of its own routine there.
.scope Arrivals

;; For the first bank's `Serial::SetTerminalMode`.
SetTerminalMode = $C7A3

;; For the first bank's `Serial::TakeCommand`.
TakeCommand = $C7A9

;; For the first bank's `CopyMainAux`.
CopyMainAuxArrival = $C7AF

;; For the first bank's `JumpMainAux`.
JumpMainAuxArrival = $C7B5

;; For the first bank's `HandleDeviceInterrupt`.
DeviceInterrupt = $C7BB

;; For the first bank's `SelfTest`.
SelfTestArrival = $C7C1

;; For the first bank's `CallAppleTalk` or `CallAccelerator`.
Call = $C7C7

;; For the first bank's `Serial::SendToChip`.
SendToChip = $C7CD

;; For the first bank's `Serial::ReadStatus`.
ReadStatus = $C7D3

;; For the first bank's `Serial::Receive`.
Receive = $C7D9

;; For the first bank's `Serial::TakeFromBuffer`.
TakeFromBuffer = $C7DF

;; For the first bank's `TypeNames`.
TypeNamesArrival = $C7E5

.endscope


;; Jumps to the program at the address at $03ED with the first bank in, for <JumpMainAux>.
;;
;; At $C7EB.
JumpToTransferAddress = $C7EB

.scope SecondBank continued

;; Turns a port's terminal mode on or off.
SetTerminalMode = $C7F1

.endscope


;; Turns a port's terminal mode on or off for the first bank, with the ROM read in place of the language card's RAM: the
;; routine is above $D000.
;; In: X = the port, carry = set to start it
;; Keeps: X
SetTerminalModeForFirst = $C7F1

;; Where the interrupt vector in the language card's RAM points, at an address both banks have: an interrupt while this
;; bank is in.
;;
;; At $C803.
InterruptFromRam = $C803

;; The first bank's interrupt handler, past its clv: overflow set is for an interrupt that came in this bank.
HandleInterruptForBank = $C804

.scope SecondBank continued

;; Takes a character that may belong to a serial port's command.
TakeCommand = $C806

.endscope


;; Takes a character that may belong to a serial port's command, for the first bank, with the ROM read in place of the
;; language card's RAM.
;; In: A = the character, X = the port
;; Out: carry = clear when it was a command's
;; Keeps: A, X
TakeCommandForFirst = $C806

;; Returns to the first bank from a call that has pushed X and then the language card's switch, and brings that switch
;; back.
;; Out: X = as it was pushed
;; Keeps: A, Y, carry
ReturnWithLanguageCard = $C80E

.scope SecondBank continued

;; Returns to the first bank from a call that has pushed X and then the language card's switch, and brings that switch
;; back.
ReturnWithLanguageCard = $C80E

;; Reads the ROM in place of the language card's RAM, and returns in Y the switch that brings the RAM back.
SwitchRomIn = $C816

.endscope


;; Reads the ROM in place of the language card's RAM.
;; Out: Y = the low byte of the switch that puts the language card back
;; Keeps: A, X, carry
SwitchRomIn = $C816

.scope SwitchRomIn

;; Returns.
Done = $C829

.endscope

.scope SelfTest continued

;; The increments of the memory tests' patterns.
Patterns = $C82A

;; The switch that <SelfTest::SwitchTest> sets for a 0 bit, in three groups, each ended by a 0: the MMU's, then IOUDIS,
;; always on, and double hi-res, which needs it on; then the language card's ROM read and the IOU's; then IOUDIS.
SwitchesOff = $C82F

;; The switch that <SelfTest::SwitchTest> sets for a 1 bit, at each index of <SelfTest::SwitchStates>. Its first byte
;; also ends the last group of <SelfTest::SwitchesOff>.
SwitchesOn = $C841

;; The status read whose bit 7 must follow each switch <SelfTest::SwitchTest> sets, or <SelfTest::STATE_CLICK> for
;; IOUDIS where it is always on. The 0 that starts each group is where the checks stop.
SwitchStates = $C853

;; "RAM ZP", which <SelfTest::Failed> shows for page zero, and whose first four characters it shows for the rest of the
;; RAM.
RamZeroPageText = $C866

;; "MMU", which <SelfTest::Failed> shows for a switch of the MMU.
MmuText = $C86C

;; "IOU", which <SelfTest::Failed> shows for a switch of the IOU.
IouText = $C86F

;; "GLU", which <SelfTest::Failed> shows for the switches of the GLU, the chip that the IIe doesn't have.
GluText = $C872

;; "System OK", which <SelfTest::ShowOk> shows when the self-test passes.
SystemOkText = $C875

.endscope

.scope SmartPort continued

;; Writes a 0, as $80, to the bus, with the checksum. Falls into <SmartPort::SendChecked>.
;; Keeps: X, Y
SendZero = $C880

;; Writes a byte to the bus once the controller can take it, and adds it to the checksum.
;; In: A = the byte with bit 7 set
;; Keeps: X, Y
SendChecked = $C882

;; The bytes that start a packet, last first: sync bytes, and <SmartPort::PACKET_BEGIN>.
PacketStart = $C88F

;; Writes a packet to a device that has raised ACK, and waits for ACK to fall: the rest of <SmartPort::SendPacket>.
;; In: PacketPointer = the contents, Unit = the unit, PacketType = the packet's type
;; In: PacketGroups, OddBytes, PacketChecksum, OddHighBits, GroupHighBits, GroupIndex, GroupPointer = what
;;     <SmartPort::PreparePacket> gave
;; Out: carry = set when the device did not take the packet
;; Entry:
;;   Fail = lowers REQ and returns with the carry set
SendWhenReady = $C896

.endscope

.scope SmartPort continued
.scope SendWhenReady

;; The device did not take the packet, or did not send one.
Fail = $C971

.endscope
.endscope

.scope SmartPort continued

;; Adds the odd bytes of a packet that came to its checksum.
;; In: A = the checksum, X = <SmartPort::OddBytes>, PacketPointer = the contents
;; Out: A = the checksum
AddOddBytes = $C984

;; The last byte of each half of the whole pages, by the count of pages. Nothing reads the first.
PageLastBytes = $C997

;; The rest of <SmartPort::PreparePacket>: works out the checksum of the packet's contents, and the bits 7 of the odd
;; bytes and of the first group.
;; In: PacketPointer = the contents, PacketSize = their size, OddBytes = their count of odd bytes
;; In: GroupPointer = the second half of the whole pages
;; Out: PacketChecksum = the checksum
;; Out: OddHighBits, GroupHighBits = the bits 7, the first byte's in bit 6
;; Out: GroupIndex = the low byte of the first group's address, GroupPointer = the start of its page
;; Out: NextGroupPointer = seven bytes on
PrepareContents = $C99A

.endscope


;; Reads the ROM at $D000 up, and writes the language card's RAM in the bank that the program had, if it had it in.
;; In: Mig::LanguageCardSwitch = the switch that puts the program's language card back
;; Out: Y = the low byte of the switch that was read
;; Keeps: X, carry
ReadRom = $CA0A

;; Puts the program's language card back.
;; In: Mig::LanguageCardSwitch = the switch
;; Out: Y = the low byte of the switch
;; Keeps: X, carry
ReadProgramMemory = $CA12

;; Ends the tags of a block that <Disk35::DecodeBlock> reads: they have gone to the 12 bytes from $F4 on in the buffer's
;; first page, where a block's data comes later, so this saves them in <Mig::Tags>. For SmartPort's Read, which gives
;; them to the program, it goes on after them instead.
;; In: SmartPort::Buffer = the buffer
;; Out: Y = 0
;; Keeps: A, X
EndTags = $CA1F

;; Makes the nibbles of a block for <Disk35::WriteDataField>, in the MIG's RAM from the fourth page on: the 12 tag
;; bytes, from the buffer for SmartPort's Write or else those in <Mig::Tags>, and the 512 of the block. Three
;; bytes are four nibbles, the first of which has the high bits of the three.
;;
;; There are three checksums, one for the first byte of each group, one for the second and one for the third. A byte is
;; exclusive-ORed with the checksum of the byte before it, and the third byte's is rotated left before it goes with the
;; next first byte. <Disk35::EndEncoding> does the last two bytes and the checksums.
;;
;; The nibbles go to the MIG's RAM, from byte 1 of the page that is in on, and the data field's $DE after them.
;; In: SmartPort::Buffer = the buffer: for Write 244 bytes before its start
EncodeBlock = $CA4B

;; Gets the command and the parameters of SmartPort's call, which are after its jsr.
;; In: SmartPort::ListPointer = the address of the jsr's last byte
;; Out: SmartPort::Command = the command, or the count of parameters when there is no such command
;; Out: SmartPort::ParameterCount = the unit, SmartPort::Buffer = the buffer, SmartPort::Parameters = the rest
;; Out: carry = set for an error, with A = <SmartPort::ERROR_BAD_COMMAND> or <SmartPort::ERROR_BAD_PARAMETER_COUNT>
ReadParameters = $CB30

.scope Disk525 continued

;; Gets the two low bits of each byte of a sector, exchanged, as DOS and ProDOS have them: byte 0, 86 and 172 make the
;; first six bits. They go to <Mig::LowBits525>, two in each page of the MIG's RAM. The last two sixes have only
;; two bytes: the third would be in the next sector's.
;; In: SmartPort::Buffer = the sector
EncodeLowBits = $CB6A

;; Writes a sector's data field: sync bytes, D5 AA AD, 86 nibbles of low bits, 256 of the rest, the checksum, DE AA EB
;; and three bytes more.
;; In: MIG's RAM = the low bits, from <Disk525::EncodeLowBits>, SmartPort::Buffer = the sector
;; Out: carry = clear
WriteDataField = $CBE5

.endscope

.scope Mig continued

;; A write resets the disk controller.
ResetController = $CC40

.endscope

.scope Disk525 continued

;; The nibble of a byte's six high bits, or of six bits in bits 1 to 6. Bit 0 doesn't matter: each is there twice.
HighBitCodes = $CC80

.endscope

.scope Mig continued

;; A write gives the controller's second drive line to the drive inside.
SelectInside = $CC80

;; A write gives the controller's second drive line to the connector.
SelectOutside = $CCC0

.endscope

.scope Disk35 continued

;; Where the value of nibble 0 would be, for an index by the nibble.
NibbleValuesBase = $CD00

.endscope

.scope Disk525 continued

;; A byte's two low bits exchanged, for the first 86 bytes of a sector.
LowBits1 = $CD00

;; The same for the next 86 bytes, two bits up.
LowBits2 = $CD04

;; The same for the last 84 bytes, four bits up.
LowBits3 = $CD08

;; The mark of an address field.
AddressMark = $CD0C

;; The start of a data field: sync bytes and its mark.
DataStart = $CD0F

;; Sync bytes of ten bits, four in the time of five.
SyncBytes = $CD12

;; The end of a field: DE AA EB, two $FF and $3F.
DataEnd = $CD16

.endscope

.scope Mig continued

;; Resets the disk controller, which turns its motor line off, and gives its second drive line to the drive inside and
;; then to the connector.
;; Keeps: A, X, Y, carry
Reset = $CD1C

.endscope

.scope SmartPort continued

;; How many parameters the list of each command must have: `Status`, `ReadBlock`, `WriteBlock`, `Format`, `Control`,
;; `Init`, `Open`, `Close`, `Read` and `Write`.
ParameterCounts = $CD26

.endscope


;; Not used.
DisksCopyright = $CD30

.scope Disk35 continued

;; The nibble of six bits, for the 5.25-inch drives too.
NibbleCodes = $CD56

;; The six bits of a nibble, from $96 up. A byte that is no nibble gives itself.
NibbleValues = $CD96

.endscope

.scope Mig continued

;; The two bytes that say that the accelerator's registers are known: <Accelerator::KNOWN_1> and
;; <Accelerator::KNOWN_2>.
AcceleratorKnown = $CE00

;; The track of each 3.5-inch drive's head, the drive inside first.
HeadTracks = $CE00

;; The sector in each place of a 3.5-inch track, $FF for none.
InterleaveMap = $CE00

;; The page of the RAM that is in.
Ram = $CE00

;; The accelerator's control word, low byte first: <Accelerator::SlowParts> and the state.
AcceleratorWord = $CE02

;; The address field for the block: its track, of which the disk has bits 0-5.
FieldTrack = $CE03

;; The address field to write on a 5.25-inch disk: the exclusive OR of its bytes.
FieldChecksum525 = $CE04

;; The address field's sector.
FieldSector = $CE04

;; The address field that came from a 5.25-inch disk, last byte first: its checksum, sector, track and volume.
FoundField525 = $CE04

;; The key that was down at the reset.
ResetKey = $CE04

;; The bytes for the accelerator's four registers. Only the first is kept up to date after the start.
AcceleratorRegisters = $CE05

;; The sector.
FieldSector525 = $CE05

;; The address field's side in bit 5, with bit 6 of the track in bit 0.
FieldSide = $CE05

;; The sector that came from the disk.
FoundSector525 = $CE05

;; The address field's format: <Disk35::FIELD_TWO_SIDES> and the interleave.
FieldFormat = $CE06

;; The track.
FieldTrack525 = $CE06

;; The track that came from the disk.
FoundTrack525 = $CE06

;; The exclusive OR of the four.
FieldChecksum = $CE07

;; The volume.
FieldVolume525 = $CE07

;; The sector that the block has now.
Sector525 = $CE08

;; The sector's nibble.
SectorNibble = $CE08

;; The address field that came from the disk, in the order of <Mig::FieldTrack>. On the pages of a track to format, the
;; nibbles of each sector's address field.
FoundTrack = $CE09

;; The track that the block is on.
Track525 = $CE09

;; The sector that came from the disk.
FoundSector = $CE0A

;; The tries left to read the block.
ReadTries525 = $CE0A

;; The tries left to find the sector.
FindTries525 = $CE0B

;; The side that came from the disk.
FoundSide = $CE0B

;; The format that came from the disk.
FoundFormat = $CE0C

;; 1 until the head is moved, 0 after a move from another track, and $FF after one because no try found the sector,
;; after which there is no other.
SeeksLeft525 = $CE0C

;; The checksum's nibble of an address field that is wrong, as a number.
FoundChecksum = $CE0D

;; The drive: 0 to 2 for a 3.5-inch one; <Mig::DISK_525> and 1 or 2 for a 5.25-inch one; or the unit on SmartPort's
;; bus.
Drive = $CE0E

;; How many 3.5-inch drives there are.
DriveCount = $CE0F

;; The program's first 8 bytes of page zero, during a call.
AcceleratorZeroPage = $CE10

;; The interleave for a format. The second page has it too, for <Disk35::MakeInterleave>.
Interleave = $CE10

;; The low byte of the switch that puts the program's language card back. On the second page, the last sector of the
;; track being formatted.
LanguageCardSwitch = $CE11

;; The last sector of the track, on the second page.
LastSector = $CE11

;; The address of the call's routine.
Routine = $CE12

;; The tags of the last block that was read, but not by SmartPort's `Read`, which gives them to the program. They go
;; with the next one written.
Tags = $CE14

;; What each unit is, for units 1 to 4: <Mig::KIND_35> and the unit's number, the number of a device on SmartPort's bus,
;; or 0 for none. <SmartPort::Perform> reads unit 5's too, which is the first byte of <Mig::HeadTracks525>.
UnitKinds = $CE14

;; The track of each 5.25-inch drive's head.
HeadTracks525 = $CE18

;; The 5.25-inch drive that was used last, as in <Mig::Drive>.
LastDrive525 = $CE1A

;; The low bits of the sector's bytes: writing uses two bytes in each page, and reading four.
LowBits525 = $CE1C

;; The page again. An access here goes on to the next page after it.
NextPage = $CE20

;; A write gives the connector's lines to the 3.5-inch drives. A read makes the drives' head line, SEL, 0.
Select35 = $CE40

;; A write gives the connector's lines to the other devices. A read makes the drives' head line, SEL, 1.
SelectOther = $CE60

;; An access goes back to the first page.
FirstPage = $CEA0

.endscope


;; The first bank's `CopyInterruptVectorAndReturn`.
CopyInterruptVectorInFirstBank = $CF9A

.scope Serial continued

;; Takes a character that belongs to a command: the command character, or while a command runs, what follows it.
;;
;; The cursor becomes <Serial::COMMAND_CURSOR> meanwhile.
;; In: A = the character, X = the port
;; Out: carry = clear when it took the character, set when it is no command's
;; Keeps: A, X
;; Entry:
;;   NotTaken = returns with the carry set
;;   Return = pulls the character, and returns
;; Also: COMMAND (IICREF84)
TakeCommand = $D000

.endscope

.scope Serial continued
.scope TakeCommand

;; Returns with the carry set.
;; Also: NOCMD (IICREF84)
NotTaken = $D01F

;; Pulls the character, and returns.
Return = $D020

.endscope
.endscope

.scope Serial continued

;; Runs a character of a command: the first of a word or a one-letter command, or the second of a word.
;;
;; After a word's first letter, E or D ends the word. A character whose code is 0, or a blank, is passed over, and the
;; word goes on after it. A Return runs the first letter as a command by itself, and the command character does too and
;; then starts another command. After any other character there is no
;; command, and the character goes on to the port.
;; In: A = the character, X = the port, and the character pushed
;; Out: carry = clear when it took the character, set when it is no command's, A = as it was pushed
;; Keeps: X
;; Also: INCMD (IICREF84)
RunCommand = $D022

;; Looks for the first letter of a word, and otherwise goes on with the one-letter commands.
;; In: A = the character, as a capital without bit 7, X = the port, Y = the port's chip, and the character pushed
FindWord = $D084

;; Looks for a letter of <Serial::CommandLetters>, and runs its routine. Otherwise a digit goes into the number, a
;; control character becomes the new command character, and any other ends the command, but for "-", which counts as a
;; Return.
;;
;; The commands' routines get Y = the port's chip, X = the command's index in <Serial::CommandLetters>, and the port on
;; the stack, under it the character.
;; In: A = the character, as a capital without bit 7, Y = the port's chip, and the port pushed, under it the character
;; Out: carry = clear, A = as it was pushed, X = the port
;; Entry:
;;   StoreCommandCharacter = makes A the command character, and ends the command
;;   StartCommand = starts a command
;; Also: CMDLOOP (IICREF84)
FindLetter = $D08F

.endscope

.scope Serial continued
.scope FindLetter

;; Makes A the command character, and ends the command, as such a character is no digit.
;; Also: CMDZ2 (IICREF84)
StoreCommandCharacter = $D0A2

;; Adds a digit to ten times the number.
;; Also: CKDIG (IICREF84)
CheckDigit = $D0A5

;; Also: DIGLOOP (IICREF84)
AddNumber = $D0AD

;; Starts a command, with no word and the number 0.
StartCommand = $D0B5

;; Stores A as the number, and goes on with the command.
;; Also: COMINIT (IICREF84)
StoreNumber = $D0BF

.endscope
.endscope

.scope Serial continued

;; Runs a word: its first letter's index is in X, and its second letter was E.
;;
;; LE is the command L, and LD the command K. XE and XD turn XON and XOFF on and off, FE and FD the keyboard while the
;; port waits, and MD and ME whether line feeds that come go to the program: they are flags (<Serial::SetFlags>). CE
;; sets the line's width to the one at power-up, and CD to none.
;; In: X = the word's index in <Serial::WordLetters>, and the port pushed, under it the character
;; Entry:
;;   Disable = the same for D
RunWord = $D0C5

.endscope

.scope Serial continued
.scope RunWord

;; The same for D.
Disable = $D0C7

.endscope
.endscope

.scope Serial continued

;; Ends the command, or starts another when the command character came for a word's second letter.
;; In: X = the port, and the character pushed
;; Out: carry = clear, A = as it was pushed
;; Keeps: X, Y
;; Entry:
;;   SetMode = makes the carry <Serial::MODE_COMMAND>
;; Also: CDONE (IICREF84)
FinishCommand = $D0DE

.endscope

.scope Serial continued
.scope FinishCommand

;; Makes the carry <Serial::MODE_COMMAND>.
;; Also: CMSET (IICREF84)
SetMode = $D0EA

.endscope
.endscope

.scope Serial continued

;; L's words: LE is the command L, and LD the command K. The carry is on the stack, set for E.
RunLineFeed = $D0F4

;; Keeps the word's index in the mode until its second letter comes.
;; In: X = the index in <Serial::WordLetters>, and the port pushed, under it the character
StartWord = $D0FD

;; Goes to a command's routine, through an rts.
;; In: X = the command's index in <Serial::CommandLetters>
;; Also: CMFOUND (IICREF84)
GoToCommand = $D10A

;; C's words: CE sets the line's width to the one that the port has at power-up, and CD to none. On the stack are the
;; carry, set for E, and under it the port and the character.
RunColumns = $D112

;; Z: turns the commands off, and the line's width with them.
;; Also: CMDZ (IICREF84)
TurnCommandsOff = $D126

;; N and Return: set the line's width, unless the number is 0, and the flags.
;; In: X = the command's index
;; Also: CMDCR (IICREF84), CMDN (IICREF84)
SetWidth = $D12F

;; I, K and L: change the flags.
;; In: X = the command's index
;; Entry:
;;   ForPort = does it for the port in Y
;;   EndCommand = ends the command, for the port in X
;; Also: CMDI (IICREF84), CMDK (IICREF84), CMDL (IICREF84)
SetFlags = $D139

.endscope

.scope Serial continued
.scope SetFlags

;; Does it for the port in Y.
;; In: X = the command's index, Y = the port
;; Also: CMDI2 (IICREF84)
ForPort = $D13A

;; Ends the command, for the port in X.
;; Also: CDONE2 (IICREF84)
EndCommand = $D148

.endscope
.endscope

.scope Serial continued

;; P: puts the number's last three bits in the command register's upper three, for the parity.
;; In: Y = the port's chip
;; Also: CMDP (IICREF84)
SetParity = $D14B

;; D: puts the number's last three bits in the control register's upper three, for the stop bits and the character's.
;; In: Y = the port's chip
;; Also: CMDD (IICREF84)
SetFormat = $D14C

;; B: puts the number's last four bits in the control register's lower four, for the speed.
;; In: Y = the port's chip
;; Also: CMDB (IICREF84)
SetSpeed = $D150

.endscope

.scope Serial continued
.scope SetSpeed

;; Also: NOSHIFT (IICREF84)
Combine = $D166

.endscope
.endscope

.scope Serial continued

;; S: sends a break for about 233 milliseconds.
;; In: Y = the port's chip
;; Entry:
;;   Store = stores A in the command register, or with Y one further the control register, and ends the command
;; Also: CMDS (IICREF84)
SendBreak = $D16C

.endscope

.scope Serial continued
.scope SendBreak

;; Waits about a millisecond.
;; Also: MSWAIT (IICREF84)
Wait = $D177

;; Also: MSLOOP (IICREF84)
WaitLoop = $D179

;; Stores A in the command register, or with Y one further in the control register, and ends the command.
;; In: A = the value, X = the port, Y = the port's chip
;; Also: CMDP2 (IICREF84)
Store = $D183

.endscope
.endscope

.scope Serial continued

;; <Serial::WidthSettings>, indexed by the port.
WidthSetting = $D186

;; R: resets the port's chip and the hooks, and ends terminal mode.
;; In: Y = the port's chip
;; Also: CMDR (IICREF84)
ResetPort = $D188

;; Q: ends terminal mode.
;; Also: CMDQ (IICREF84)
EndTerminal = $D197

;; T: starts terminal mode.
;; Also: CMDT (IICREF84)
StartTerminal = $D199

;; Starts or ends terminal mode, with its cursor and the receiver's interrupt, which fills the serial buffer, and with
;; the keyboard's buffer.
;;
;; It starts it only while the input hook is the port's, and otherwise does nothing. When it is on already, it leaves
;; the mode and the cursor, and does the rest: the interrupts, and both buffers emptied. It leaves interrupts on.
;; In: X = the port, carry = set to start it, clear to end it
;; Keeps: X
;; Also: SETTERM (IICREF84)
SetTerminalMode = $D1A0

.endscope

.scope Serial continued
.scope SetTerminalMode

;; Also: STCLR (IICREF84)
End = $D1B9

;; The cursor of the mode is the one that comes back after a command.
;; Also: STSET (IICREF84)
Store = $D1C0

;; Also: STWASOK (IICREF84)
SetInterrupts = $D1C9

;; Also: CMDT2 (IICREF84)
StoreCommand = $D1D8

;; Also: CMDT3 (IICREF84)
SetOwner = $D1EA

.endscope
.endscope

.scope Serial continued

;; Empties the keyboard's buffer: both positions become the same, the port's number, which is as good as any. The third
;; ROM ($03) fails to set the second (<FlushedReadPosition>).
;; In: X = $C1 or $C2
;; Keeps: A, X, Y
;; Entry:
;;   Return = the return, which <Serial::SetTerminalMode> shares
;; Also: FLUSH (IICREF84)
FlushKeys = $D1EE

.endscope

.scope Serial continued
.scope FlushKeys

;; Also: STRTS (IICREF84)
Return = $D1F4

.endscope
.endscope

.scope Serial continued

;; Each command's routine, for <Serial::CommandLetters>, as the low byte of its address less 1: they are all in page
;; $D1.
;; Also: CMDTABLE (IICREF84)
CommandRoutines = $D1F5

;; The bits of <Serial::Flags> that each of the first five commands keeps: I the echo's others, K and L those but the
;; line feed's, N as I, and a Return all. Then two bytes, for E and for D, for each of the words that X, F and M start.
;; Also: MASK1 (IICREF84)
FlagsKept = $D202

;; The bits of <Serial::Flags> that each of the first five commands sets, and then those words, as in
;; <Serial::FlagsKept>.
;; Also: MASK2 (IICREF84)
FlagsSet = $D20D

;; The commands: I turns the echo on; K turns the line feed after a Return off, and L on; a number and N turn the echo
;; off and set the line's width, and a number and Return only set the width; a number and B set the speed, and D the
;; bits of a character, and P the parity; Q ends terminal mode, and T starts it; R resets the port; S sends a break; and
;; Z turns the commands off.
;; Also: CMDLIST (IICREF84)
CommandLetters = $D218

;; The first letters of the words, as <Serial::RunWord> tells them.
WordLetters = $D225

;; Reads a byte of the settings at power-up, which the Monitor copies to auxiliary memory's screen holes.
;; In: Y = its index
;; Out: A = the setting
;; Keeps: X, Y
ReadSetting = $D22A

;; The index of each port's width in <Serial::PortSettings>.
WidthSettings = $D247

.endscope

.scope SelfTest continued

;; Tests the ROM: adds up the bytes of both banks and compares with <RomChecksum>. The code runs in page zero, where a
;; swap of the banks doesn't take it away.
;;
;; The sum has 16 bits. A carry out of its low byte counts for the next byte too, and the low byte is exclusive-ORed
;; into a third byte each time.
;; Out: carry = set when the ROM is wrong
;; Keeps: A, X, Y
TestRom = $D249

;; Where <SelfTest::RomTestCode> is.
RomTestCode = $D260

;; "ROM", which <SelfTest::ShowRomFailed> shows.
RomText = $D313

;; Ends the self-test when the ROM is wrong: shows "ROM", and gives the result on the disk port. The Apple keys can
;; still start the self-test again.
ShowRomFailed = $D316

;; Gives a result of the self-test on two lines of the disk port, for a machine that watches it: phase 0 high for a
;; failure or low for none, then both low, and the result as a byte, bit 7 first.
;; In: A = the result: 0 for a pass, 10 for the main RAM, 11 for the auxiliary RAM, or <SelfTest::RESULT_ROM>. A bad
;;     switch gives 0 too: <SelfTest::Failed> means to count, but its count ends there.
;; Keeps: A, X, Y, carry
SendResult = $D32C

;; Sends a byte, bit 7 first.
;; In: A = the byte
;; Out: A = 0
;; Keeps: X, Y
SendResultByte = $D357

;; Gives a bit's clock on phase 1: low, high and low, for about 10 ms each.
;; Keeps: A, X, Y, carry
ClockResultBit = $D370

;; Waits 100 times <SelfTest::WaitResultClock>.
;; Keeps: A, X, Y, carry
WaitShort = $D383

;; Waits 1,000 times <SelfTest::WaitResultClock>.
;; Keeps: A, X, Y, carry
;; Entry:
;;   Wait = waits for the count in X and Y, and pulls Y, X and the flags
WaitLong = $D38D

.endscope

.scope SelfTest continued
.scope WaitLong

;; The next one.
Wait = $D395

.endscope
.endscope

.scope SelfTest continued

;; Waits for about 10,000 cycles.
;; Keeps: A, X, Y, carry
WaitResultClock = $D3A2

.endscope


;; Puts the line "+xxxxx,+yyyyy,+bb" and a Return into <InputBuffer>: the position, and the button as 1 when it is down
;; as before, 2 newly down, 3 newly up and 4 up as before, which is negative when a key is waiting.
;;
;; It puts the character back that the cursor covered, and points the input hook at <Mouse::InputEntry>.
;; In: A = the character under the cursor, Y = <CursorColumn>, and Y pushed
;; Out: A = a Return, X = its place in <InputBuffer>, Y = as it was pushed
;; Also: BASICIN (IICREF84)
ReadMouseLine = $D400

.scope SecondBank continued

;; Puts the mouse's position into <InputBuffer> for `BASIC`.
ReadMouseLine = $D400

.endscope


;; Writes a signed 16-bit number into <InputBuffer> in decimal, with its sign and a comma after it.
;; In: A = the number's low byte, X = its high byte, Y = the last digit's place
;; Out: A = the sign, X = 0, Y = the sign's place
;; Also: HEXTODEC (IICREF84)
WriteSignedNumber = $D441

;; Writes a 16-bit number into <InputBuffer> in decimal, with the sign the carry gives and a comma after it.
;;
;; The digits fill the places down to the next sign's: at 0, <SECOND_SIGN> or <THIRD_SIGN>.
;; In: A = the number's low byte, X = its high byte, Y = the last digit's place, carry = set for "-"
;; Out: A = the sign, X = 0, Y = the sign's place
;; Also: HEXDEC2 (IICREF84)
WriteNumber = $D452

.scope WriteNumber

;; Also: HDPOS2 (IICREF84)
PushSign = $D45E

;; Divides by 10: the remainder is the next digit, from the last.
;; Also: HDLOOP (IICREF84)
NextDigit = $D464

;; Also: DV10LOOP (IICREF84)
Divide = $D469

;; Also: DV10LT (IICREF84)
ShiftQuotient = $D470

;; Also: HDDONE (IICREF84)
StoreSign = $D489

.endscope

.scope SecondBank continued

;; The self-test.
SelfTest = $D48E

.endscope

.scope SelfTest continued

;; Runs the self-test, which never returns: page zero tested with five patterns, then <SelfTest::RamTest>, which goes
;; on to <SelfTest::SwitchTest> and <SelfTest::Passed>. It destroys memory.
;;
;; A starts the patterns: each fills page zero with a running sum, A plus the pattern's increment from
;; <SelfTest::Patterns> for each byte, and checks it; between patterns A is rotated right, and exclusive-ored with
;; <SelfTest::PATTERN_MIX> when vertical blanking has interrupted. A mismatch goes to <SelfTest::Failed::ZeroPage> with
;; the bad bits.
;; Entry:
;;   ZeroPage = the test from page zero on, which <SelfTest::RamTest> runs again with the auxiliary zero page and RAM
;;     selected
Run = $D48E

.endscope

.scope SelfTest continued
.scope Run

;; The test from page zero on. Five patterns, from the last increment.
ZeroPage = $D49D

.endscope
.endscope

.scope Names

;; Types the names of four people, followed by a Return, into <InputBuffer>, and gives the hooks back to the keyboard
;; and the screen.
;;
;; The Return has bit 7 set and ends the loop. The first bank has pushed the character under the cursor, Y and X.
;; Out: A = a Return, X = its place in <InputBuffer>, Y = as it was pushed
TypeNames = $D4CB

.endscope

.scope SecondBank continued

;; Types the names of the people who made the machine into <InputBuffer>.
TypeNames = $D4CB

.endscope

.scope Names continued
.scope TypeNames

;; The next character.
;; Also: ZZNM2 (IICREF84)
Next = $D4D4

.endscope
.endscope

.scope Names continued

;; The text of <Names::TypeNames>, each byte exclusive-ored with the one before it: Rich Williams, Ernie Beernink, Mike
;; Askins, James Huston and Return.
;; Also: QTBL (IICREF84)
NameCodes = $D4E0

.endscope


;; Clears the mouse's state and turns its interrupts off: the bounds become 0 and 1023, and the position 0.
;; Out: carry = clear
;; Also: INITMOUSE (IICREF84)
ResetMouse = $D600

.scope ResetMouse

;; The bounds of Y, then of X.
;; Also: XRLOOP (IICREF84)
Next = $D607

.endscope

.scope Mouse continued

;; SETMOUSE: sets the mouse's mode, and the interrupts it needs.
;;
;; With the mouse on or <Mouse::MODE_MOVE_INTERRUPT>, its movement interrupts; the firmware takes these interrupts for
;; itself. Vertical blanking interrupts for <Mouse::MODE_EVERY_BLANK>; for <Mouse::MODE_MOVE_INTERRUPT> it does so only
;; once the mouse has moved. It first copies the interrupt vector to the language card (<CopyInterruptVector>).
;; In: A = the mode, 0-15
;; Out: carry = clear, or set for another mode, which changes nothing
;; Also: XSETMOU (IICREF84)
SetMouse = $D621

.endscope

.scope Mouse continued
.scope SetMouse

;; Each bit added to the lower one of its pair moves it to the upper: off becomes on.
;; Also: XSOFF (IICREF84)
MakeSwitches = $D636

.endscope
.endscope

.scope Mouse continued

;; Sets the mode, and those of <InterruptSwitches> whose bits are 1, bit 7 for the last.
;; In: A = the switches, X = the mode
;; Out: carry = clear
;; Keeps: Y
;; Also: SETIOU (IICREF84)
SetInterruptSwitches = $D638

.endscope

.scope Mouse continued
.scope SetInterruptSwitches

;; Also: SILOOP (IICREF84)
Next = $D642

;; Also: SINOCH (IICREF84)
Skip = $D649

.endscope
.endscope

.scope Mouse continued

;; POSMOUSE, which has nothing to do, and the end of <Mouse::SetInterruptSwitches>.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Entry:
;;   Return = only returns, with the carry as it is
;; Also: NOERROR (IICREF84)
NoError = $D64F

.endscope

.scope Mouse continued
.scope NoError

;; Only returns, with the carry as it is.
;; Also: SMINVALID (IICREF84)
Return = $D650

.endscope
.endscope

.scope Mouse continued

;; HOMEMOUSE: puts the mouse at its lower bounds.
;; Out: carry = clear
;; Keeps: Y
;; Also: XMHOME (IICREF84)
HomeMouse = $D651

.endscope

.scope Mouse continued
.scope HomeMouse

;; Also: XMHLOOP (IICREF84)
NextAxis = $D655

;; Copies an axis's lower bound to its position.
;; Also: XMH2 (IICREF84)
Copy = $D657

.endscope
.endscope

.scope Mouse continued

;; CLEARMOUSE: makes the position 0.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Entry:
;;   ClearPending = forgets that the mouse moved
;; Also: XMCLEAR (IICREF84)
ClearMouse = $D668

.endscope

.scope Mouse continued
.scope ClearMouse

;; Forgets that the mouse moved.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Also: XMCDONE (IICREF84)
ClearPending = $D674

.endscope
.endscope

.scope Mouse continued

;; READMOUSE: brings <Mouse::MouseStatus> up to date with the button and the movement. The position is there at all
;; times.
;; Out: carry = clear
;; Keeps: X, Y
;; Also: XMREAD (IICREF84)
ReadMouse = $D679

.endscope

.scope Mouse continued
.scope ReadMouse

;; Also: XRBUT (IICREF84)
ButtonBefore = $D690

;; Also: XRBUT2 (IICREF84)
Store = $D697

.endscope
.endscope

.scope Mouse continued

;; CLAMPMOUSE: sets the bounds of one axis, from <Mouse::NewMinimum> and <Mouse::NewMaximum> and their high bytes. The
;; position stays, even outside them.
;; In: A = 0 for X, 1 for Y
;; Out: carry = clear, X = 0 or <Mouse::Y_AXIS>
;; Keeps: Y
;; Also: XMCLAMP (IICREF84)
SetBounds = $D6A3

;; SERVEMOUSE: tells the program's interrupt handler whether the mouse interrupted; what did is in <Mouse::MouseStatus>.
;; Out: carry = clear for the mouse, set for another interrupt
;; Keeps: A, X, Y
;; Also: XMTSTINT (IICREF84)
ServeMouse = $D6C2

.endscope

.scope Mouse continued
.scope ServeMouse

;; Also: NOSTAT2 (IICREF84)
Ours = $D6CC

.endscope
.endscope

.scope MemoryCard continued

;; Performs a call to the card, preparing the card first if it is new. The parameters are in page zero from
;; <MemoryCard::ParameterCount> on.
;;
;; At $D800.
;; In: A = the call's number
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Entry:
;;   Go = goes to the routine of call Y, without a look at the count of parameters
;;   BadCall = reports <MemoryCard::BAD_CALL>
;;   Report = reports the error in A
;;   Return = only returns. Bit 6 of its opcode is set, for <MemoryCard::ReadBlock> and <MemoryCard::ProDosRead>
;; Also: EXECUTE (IICMEM87)
Perform = $D800

.endscope

.scope SecondBank continued

;; Performs a call to the memory card.
CallMemoryCard = $D800

.endscope

.scope MemoryCard continued
.scope Perform

;; Goes to the routine of call Y through rts: its address, less one, is pushed.
Go = $D81F

;; There is no such call.
BadCall = $D830

;; Reports the error.
Report = $D836

;; Only returns.
Return = $D839

.endscope
.endscope

.scope MemoryCard continued

;; Goes to <MemoryCard::ReadBytes>, for SmartPort's `Read`.
ToReadBytes = $D83A

;; Goes to <MemoryCard::WriteBytes>, for SmartPort's `Write`.
ToWriteBytes = $D83D

;; Goes to <MemoryCard::PerformDosSector>.
ToDosSector = $D840

;; Goes to <MemoryCard::StartTest>.
;; Also: XDIAG (IICMEM87)
ToTest = $D843

;; ProDOS's status: the size in blocks.
;; In: Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedX, MemoryCard::ReturnedY = the count of blocks, low byte first
;; Also: XSTATUS (IICMEM87)
ProDosStatus = $D846

;; SmartPort's `Status` for unit 0: how many devices there are, and seven zeros.
;;
;; ROM 4 counts 0 without a card, and ROM 3 always 1. Only code 0 exists.
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Also: PSTAT0 (IICMEM87)
PortStatus = $D853

;; SmartPort's `Control`: code 0, which resets a device, has nothing to do here, and there is no other.
;; Out: MemoryCard::ReturnedError = <MemoryCard::BAD_CODE> for another code
;; Entry:
;;   BadCode = reports <MemoryCard::BAD_CODE>
;; Also: PCN41 (IICMEM87)
ControlUnit = $D874

.endscope

.scope MemoryCard continued
.scope ControlUnit

;; There is no such code.
BadCode = $D878

.endscope
.endscope

.scope MemoryCard continued

;; SmartPort's `Status` for unit 1: with code 0 the status, and with <MemoryCard::CODE_INFORMATION> all of
;; <MemoryCard::Information>.
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Also: PSTATUS (IICMEM87)
UnitStatus = $D87E

;; ProDOS's read and write: makes the parameters SmartPort's.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Entry:
;;   Write = writes the block. Overflow is clear for it, and set to read
;; Also: XREAD (IICMEM87)
ProDosRead = $D8A8

.endscope

.scope MemoryCard continued
.scope ProDosRead

;; Writes the block.
;; Also: XWRITE (IICMEM87)
Write = $D8AC

.endscope
.endscope

.scope MemoryCard continued

;; SmartPort's `ReadBlock` and `WriteBlock`. For a block below $4000, the block times 512 is the address on the card,
;; and the buffer is in the memory that the program has switched in, to write for a read and to read for a write.
;;
;; A block from $4000 to $7FFF is taken for the one $4000 lower with a buffer in auxiliary memory, whatever is switched
;; in, as the address's bit 23 is <MemoryCard::AUX_BUFFER>.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Entry:
;;   Write = writes the block
;;   Perform = reads it, or writes it with overflow clear
;; Also: PRDBLK (IICMEM87)
ReadBlock = $D8C3

.endscope

.scope MemoryCard continued
.scope ReadBlock

;; Writes the block.
;; Also: PWRBLK (IICMEM87)
Write = $D8C7

;; Reads the block, or writes it with overflow clear.
Perform = $D8C8

.endscope
.endscope

.scope MemoryCard continued

;; Reads the card's first block, for a start from it, or makes DOS 3.3 use the card.
;;
;; The byte after <MemoryCard::BootBlock> is 0 when the card isn't <MemoryCard::PREPARED>. `IN#4` with DOS in memory
;; goes to <MemoryCard::PatchDos>.
;; In: A = <InputHookHigh>
ReadBootBlock = $D8F9

.endscope

.scope MemoryCard continued
.scope ReadBootBlock

;; The buffer and the block.
Parameters = $D92D

.endscope
.endscope

.scope MemoryCard continued

;; Makes DOS 3.3 use the card, for `IN#4`: DOS's reader and writer of sectors starts with a jump to
;; <MemoryCard::DosEntry>, and its `INIT` command gives a syntax error.
;;
;; It goes back to what called the input hook, past the first bank's `MemoryCard::Start`, with a Control-X for the key,
;; so the line is dropped. On the stack are the return address, the language card's switch, X, and the return address in
;; `MemoryCard::Start`.
;; In: Y = <MemoryCard::PORT_PAGE>
;; Out: A = <KEY_CONTROL_X>, X = 0
;; Also: DOSPATCH (IICMEM87)
PatchDos = $D931

;; Reads or writes a sector for DOS 3.3: makes DOS's parameters a call of SmartPort's `Read` or `Write` for 256 bytes.
;;
;; The disk is of 32 sectors a track, 8K, and only drive 1 exists. DOS's command 0, to move the arm, does nothing.
;; In: MemoryCard::DosParameters = the address of DOS's parameters
;; Out: MemoryCard::ReturnedError = the error or 0
;; Also: DOSCONV (IICMEM87)
PerformDosSector = $D959

;; Finds the card's size: from the top bank of 64K down, whether a byte can be written.
;;
;; A card of 64K counts as none, but Apple's have 256K at least. The byte written is put back.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::CardBanks, MemoryCard::SizeInBlocksHigh = the size
;; Keeps: X, Y
;; Also: TESTSIZE (IICMEM87)
FindSize = $D99F

;; Prepares a card that isn't <MemoryCard::PREPARED>, as after the power came on: finds its size, and makes it an empty
;; disk of the operating system in memory, by the byte at <MemoryCard::SystemEntry>.
;; In: X = <MemoryCard::CARD_SWITCHES>
PrepareCard = $D9DD

;; Makes the card an empty Pascal volume.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: FMPAS (IICMEM87)
PreparePascal = $DA13

;; Makes the card an empty DOS 3.3 disk. Sector 0 of its track 17 tells of 50 tracks on every card, but on one of 256K
;; the map has only the 32 that there are.
;;
;; The map of the sectors has 4 bytes for each track, and those of track 3 on become free. It leaves out the first two
;; of track 17's, for its sectors 16 to 31, though the directory is in sectors 0 to 15.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: FMDOS (IICMEM87)
PrepareDos = $DA19

;; Clears the card's first 4K, and writes the directory that a list in <MemoryCard::Directories> gives.
;;
;; The list's bytes go to the card from $0400 on, but for its codes: <MemoryCard::SIZE_CODE>, <MemoryCard::ZEROS_CODE>,
;; <MemoryCard::MANY_ZEROS> and <MemoryCard::PORT_CODE>.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = the list's place in <MemoryCard::Directories>, less one
;; Out: MemoryCard::CardAddress = the address after the last byte, or the last that the list goes on at
;; Keeps: X
;; Also: MAKECAT (IICMEM87)
MakeDirectory = $DA43

;; What <MemoryCard::MakeDirectory> writes for each operating system.
;; Also: CATTBL (IICMEM87)
Directories = $DAB1

;; ProDOS's: the directory's four blocks, 2 to 5, each with the numbers of the one before and the one after. The first
;; has the volume's header.
;; Also: PROCUT (IICMEM87)
ProDosDirectory = $DAB1

;; DOS 3.3's, in track 17: sector 0, which tells the disk's shape, and the catalog from sector 15 down to 1.
;; Also: DOSCUT (IICMEM87)
DosDirectory = $DADE

;; Pascal's: the volume's entry in block 2, which has the block after the directory, 6, and the name RAM4.
;; Also: PASCUT (IICMEM87)
PascalDirectory = $DB2A

;; Copies the card's test to <MemoryCardTest::PROGRAM> and runs it, in the first bank.
StartTest = $DB3A

.endscope

.scope Disk525 continued

;; Reads the data field that comes next, right into the buffer: 86 nibbles of low bits go to <Mig::LowBits525>, and each
;; of the 256 after them is put together with its low bits before the next one comes.
;;
;; An error is <SmartPort::ERROR_IO> in A, but not when no mark comes.
;; In: SmartPort::Buffer = the buffer
;; Out: carry = set for an error
;; Out: Y = 0, without an error
ReadDataField = $DC00

;; What <Disk525::LowBitValues> has, for low bits that are two bits further up.
LastLowBitValues = $DCEE

;; Reads the next address field: D5 AA 96, the volume, the track, the sector and the checksum in two bytes each, and
;; DE AA. It looks at up to about 1,000 nibbles for the mark. Interrupts are off once the mark is there.
;; Out: carry = set for an error, with A = <SmartPort::ERROR_IO>
;; Out: Mig::FoundField525 = the field, last byte first
;; Out: Y = 0, without an error
ReadAddressField = $DCFE

;; Where the value of nibble 0 would be, for an index by the nibble.
HighBitValuesBase = $DD00

;; Checks that a field ends with DE AA.
;; Out: carry = set when it doesn't, with A = <SmartPort::ERROR_IO>
;; Keeps: X, Y
CheckFieldEnd = $DD42

;; The two low bits of a byte, exchanged, for six bits of which only the lowest two matter.
LowBitValues = $DD56

;; The six bits of a nibble, from $96 up, in bits 2 to 7: $FF for a byte that is no nibble.
HighBitValues = $DD96

.endscope

.scope Disk35 continued

;; Writes a data field, from the MIG's RAM, where <EncodeBlock> has put its nibbles from the fourth page on. The page
;; that is in has to be the first.
;; In: Mig::SectorNibble = the sector's nibble
;; Out: carry = clear
WriteDataField = $E000

;; Finds the next address field on the side of <Mig::FieldSide>. Once its mark is there, interrupts are off.
;; Out: carry = clear when the field is on the track <Mig::FieldTrack>; its side isn't compared
;; Out: carry = set for an error, with A = <SmartPort::ERROR_IO> when there is no field, 0 when it is on another track,
;;     or $FF when it is wrong
;; Out: Mig::FoundTrack, Mig::FoundSector, Mig::FoundSide, Mig::FoundFormat = the field
FindAddressField = $E0C1

;; Reads the data field that comes next into the MIG's RAM, from the fourth page on.
;; In: WantedSector = the nibble of the sector; the MIG's first page is in
;; Out: carry = set for an error, with A = <SmartPort::ERROR_IO>
ReadDataField = $E159

;; Not used: the letters of "aple computer.", out of order, and seven digits.
ScrambledText = $E1CB

;; Formats a track of one side: sync bytes, and all its sectors with 0 in every byte. The address fields are in the
;; MIG's RAM, from the fourth page on, one page each.
;; Out: carry = clear, X = 12
WriteTrack = $E1E1

.endscope

.scope SmartPort continued

;; Performs a call to a unit of the disk port, for the first bank's `SmartPort::Call`.
;;
;; The parameters go to page zero, whose bytes from <Mig::SavedPage> on come back at the end. A 3.5-inch drive's unit
;; goes to its driver, and others to SmartPort's bus. Port 6 only has the 5.25-inch drives.
;; In: A = $80 for ProDOS's call or 0 for SmartPort's, X = the switch that puts the program's language card back
;; In: ExpansionRomSlot = $C5 or $C6
;; Out: Port5CallKind = the error or 0, FinalX = what the program gets in X, Y = what it gets in Y
Perform = $E364

;; Performs a call to a 3.5-inch drive.
;; In: A = the unit's <Mig::UnitKinds>, or 0 for unit 0; Port5CallKind = bit 7 set for ProDOS's call; the
;;     processor's status with carry the same is on the stack, and under it the caller's
Perform35 = $E40D

;; Performs a call to a 5.25-inch drive.
;;
;; <SmartPort::Port5CallKind> and the stack are as for <SmartPort::Perform35>.
;; In: Mig::Drive = the drive
Perform525 = $E446

;; Goes to the call's routine.
;; In: Mig::Routine = its address
CallRoutine = $E489

;; Ends a call that never got to a driver.
;; In: A = the error, carry = set
EndBadCall = $E48C

;; Ends a call: page zero and the disk port go back to what they were, the drives' motor goes off and the MIG's first
;; page comes in.
;; In: A = the error or 0, X, Y = what the program gets in them; the caller's processor status is on the stack
;; Out: Port5CallKind = the error or 0, FinalX = X
;; Out: X = the switch that puts the program's language card back
;; Keeps: Y
Finish = $E48D

.endscope

.scope Disk35 continued

;; Waits until the drive is ready, and has the head read of the block's side.
;; In: Mig::FieldSide = the side
;; Keeps: X, Y
SelectHead = $E4C7

;; Gives the controller to the 3.5-inch drives, in their mode.
;; In: SmartPort::CalledUnit = the unit: 1 is the drive inside
UseController = $E4F2

;; Sets the disk controller's mode. A motor that is still on is stopped by resetting the controller. The MIG's first
;; page is in afterwards, and the second page has its <Mig::Interleave> too.
;; In: A = the mode
;; In: carry = clear to give the second drive line to the drive inside after a reset, set to leave it with the connector
;; Out: Mig::FieldFormat = the format of a disk with two sides and that interleave
SetIwmMode = $E509

;; Makes the order of a track's sectors for a format.
;; In: Mig::FieldTrack = the track, Mig::Interleave = the interleave on the second page
;; Out: Mig::InterleaveMap = the sectors, on the second page, which is in
;; Out: Mig::LastSector = the track's last sector, 11 to 7
;; Out: carry = clear
MakeInterleave = $E54F

;; Makes the nibbles of a track's address fields for a format, from <Mig::InterleaveMap>.
;;
;; They go to <Mig::FoundTrack> and the four bytes after it, for the first place on the MIG's fourth page, and for each
;; other on the next. The page after the last place's has 0 there. The MIG's first page is in at the end.
;; In: Mig::FieldTrack, Mig::FieldSide, Mig::FieldFormat = the track, its side and the format
MakeAddressFields = $E59A

;; Finds the units: the drive inside, which is always unit 1, then up to two 3.5-inch drives outside, and then the
;; devices on SmartPort's bus. A disk in a 3.5-inch drive that has no address field to read is ejected, unless
;; <Disk35::CheckDisk> finds that it is protected.
;; Out: carry = clear, Mig::UnitKinds = the units
;; Out: Mig::DriveCount = the number of 3.5-inch drives
FindDrives = $E603

;; Finds out if a drive has a disk, for a 5.25-inch drive too.
;; In: Mig::Drive = the drive, for a 5.25-inch one; SmartPort::CalledUnit = the unit, for a 3.5-inch one
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the disk's number of blocks, low byte first
Status = $E6D0

;; Reads a block. Its tags go to the MIG's RAM, or with `Read` to the buffer.
;; In: SmartPort::Parameters = the block, SmartPort::Buffer = the buffer
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes, low byte first, without an error
ReadBlock = $E6E4

;; Writes a block, with the tags in the MIG's RAM or, for `Write`, those from the buffer.
;; In: SmartPort::Parameters = the block, SmartPort::Buffer = the buffer
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes, low byte first, without an error
WriteBlock = $E739

;; Gets ready to read or write a block: starts the drive, looks at its disk, and moves the head.
;; In: SmartPort::Parameters = the block
;; Out: Mig::FieldTrack, Mig::FieldSector, Mig::FieldSide = its place, Mig::SectorNibble = its sector's nibble
;; Out: A = the error, carry = set for an error
PrepareBlock = $E789

;; Formats a disk, with the interleave that `Init` has set, 4.
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the number of blocks, low byte first, without an error
Format = $E7B6

.endscope

.scope SmartPort continued

;; `Status`, for unit 0 and both kinds of drives. Code 0 is the status, and a drive has code 3 too: what it is.
;; In: CalledUnit = the unit, Parameters = the code
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, low byte first, without an error
GiveStatus = $E806

;; `Open` and `Close`, which are for devices with characters.
;; Out: A = <SmartPort::ERROR_BAD_COMMAND>, carry = set
NoCommand = $E836

;; Gives a drive's status: its byte and the number of blocks.
;; In: CalledUnit = the unit
;; Out: A = 0, carry = clear, X, Y = the count of bytes, low byte first
GiveDriveStatus = $E83A

;; Gives what a drive is: its status and number of blocks, its name, its type and its version.
;; In: CalledUnit = the unit
;; Out: A = 0, carry = clear, X, Y = the count of bytes, low byte first
GiveDevice = $E845

;; Gives a drive's status byte and number of blocks.
;; In: A = the error or 0 from <Disk35::Status>, carry = set for an error, X = the number of blocks, low byte
;; Out: A = 0, Y = 3, carry = set for a 3.5-inch drive
;; Keeps: X
GiveDriveBytes = $E862

;; `Control`. Code 0, the reset, does nothing, and code 4 ejects a 3.5-inch disk.
;; In: CalledUnit = the unit, Parameters = the code
;; Out: A = the error or 0, carry = set for an error
Control = $E881

.endscope

.scope Disk35 continued

;; Ejects a disk, and waits up to 2 seconds until it is out.
;; Out: carry = clear
;; Keeps: Y
Eject = $E89C

.endscope

.scope SmartPort continued

;; `Init`, for unit 0 alone.
;; In: CalledUnit = the unit
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = 0, without an error
Init = $E8E7

.endscope

.scope Disk35 continued

;; `Read`: a block with its tags, which come before it.
;; In: SmartPort::Parameters = the count of bytes, <Disk35::TAGGED_BLOCK_SIZE>, and then the block
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes, low byte first, without an error
ReadTagged = $E8F9

;; `Write`: a block with its tags, which come before it.
;; In: SmartPort::Parameters = the count of bytes, <Disk35::TAGGED_BLOCK_SIZE>, and then the block
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes, low byte first, without an error
WriteTagged = $E904

;; Checks the count of `Read` or `Write`, and changes the parameters to those of a block.
;; In: SmartPort::Parameters = the count of bytes, and then the block
;; Out: carry = set for another count than <Disk35::TAGGED_BLOCK_SIZE>
;; Out: SmartPort::Buffer = 244 less, SmartPort::Parameters = the block
PrepareTagged = $E90F

.endscope

.scope SmartPort continued

;; The routines for ProDOS's commands with a 3.5-inch drive, low bytes: Status, ReadBlock, WriteBlock and Format.
ProDosRoutines35 = $E937

;; The high bytes of <SmartPort::ProDosRoutines35>.
ProDosRoutines35High = $E93B

;; The routines for SmartPort's commands with a 3.5-inch drive, low bytes, in the commands' order.
Routines35 = $E93F

;; The high bytes of <SmartPort::Routines35>.
Routines35High = $E949

;; What a 3.5-inch drive is: the length of its name, the name in 16 characters, its type, its subtype and its version.
Device35 = $E953

;; The same for a 5.25-inch drive, but without the name's spaces.
Device525 = $E968

.endscope

.scope Disk35 continued

;; Finds out if the drive is there, has a disk, and can write it. Then it has the head read of the block's side.
;; In: SmartPort::Command = the command: for `ReadBlock` alone a protected disk is right
;; Out: X = $80 when there is no drive, or the bits of 0 to $7F
;; Out: A = the error or 0, carry = set for an error
CheckDisk = $E974

;; The disk controller's drive line for each 3.5-inch drive: 1 for the second. That one goes to the drive inside or to
;; the connector.
DriveLines = $E9C2

;; Turns on a drive's motor. It waits 80 ms if the motor was off, and until the drive says that it has two sides.
;; In: SmartPort::CalledUnit = its unit
;; Out: Mig::Drive = the drive, from 0; the MIG's first page is in, for the drive inside
;; Keeps: Y
StartDrive = $E9C5

;; Finds out if the motor is on.
;; Out: negative = clear when it is
;; Keeps: A, X, Y
TestMotor = $EA2D

;; Moves the head to the block's track, and selects its side.
;; In: Mig::Drive = the drive, Mig::FieldTrack = the track, Mig::FieldSide = the side
;; Out: Mig::HeadTracks = the track, for the drive
MoveHead = $EA40

;; Not used: waits for about 4,600 cycles.
;; Out: Y = 0
UnusedWait = $EA9D

;; Clears all four phase lines.
;; Keeps: A, X, Y, carry
ClearPhases = $EAAA

;; Finds the place of a block.
;;
;; A side has 16 tracks with 12 sectors, then 16 with 11, down to 8. A track's two sides follow each other. The tables
;; take the block's number to pieces: the zone of 16 tracks, the tracks of the zone's first 256 blocks, the track and
;; side, and the sector.
;;
;; The MIG's first page is in at the end.
;; In: SmartPort::Parameters = the block
;; Out: Mig::FieldTrack, Mig::FieldSector, Mig::FieldSide, Mig::FieldFormat = its address field
;; Out: Mig::FieldChecksum = the exclusive OR of the four
FindPlace = $EAB7

;; The blocks of each zone of 16 tracks, low bytes. The high byte of each is 1.
ZoneBlocks = $EB4D

;; The first track of each zone.
ZoneTracks = $EB52

;; The whole tracks in the first 256 blocks of each zone.
SecondTracks = $EB57

;; The blocks of the tracks in <Disk35::SecondTracks>, low bytes.
SecondBlocks = $EB5C

;; The blocks of a track of each zone.
TrackBlocks = $EB61

;; The blocks of a side of each zone.
SideBlocks = $EB66

;; Goes on to the first block of the next side, after a side has been formatted.
;; In: SmartPort::Parameters = the first block of the side, Mig::LastSector = its last sector, on the second page
;; Out: SmartPort::Parameters = the next side's
;; Out: zero = set after the disk's last side; the MIG's first page is in
NextSide = $EB6B

;; Decodes a data field from the MIG's RAM into the buffer: the tags, and then the block. What is written to $D000 and
;; above goes to the language card's RAM, in the program's bank. <EndTags> changes the buffer after the tags.
;; In: SmartPort::Buffer = the buffer
;; Out: carry = set when a checksum or the end is wrong
DecodeBlock = $EB8B

;; Ends the nibbles that <EncodeBlock> makes: the last group, of two bytes, and the checksums.
;;
;; The stack has the group's second byte, then its first byte, and the return address of <EncodeBlock>.
;; In: SmartPort::Buffer = the buffer, a page up
;; Out: SmartPort::Buffer = the buffer
EndEncoding = $EC5B

;; Checks a track that has just been formatted: every sector's address field, with the nibbles that
;; <Disk35::MakeAddressFields> made, and its data field, which is all 0.
;; Out: carry = set when anything is wrong
CheckTrack = $ECCF

;; Waits 5 milliseconds.
;; Keeps: A, X, Y, carry
WaitFive = $EE2D

.endscope

.scope SmartPort continued

;; Keeps the program's page zero, from <Mig::SavedPage> on, in the last two pages of the MIG's RAM.
SavePageZero = $EE3C

;; Puts back what <SmartPort::SavePageZero> has kept.
RestorePageZero = $EE52

;; Goes to the page of the MIG's RAM that has the program's page zero.
;; Out: X = <Mig::SAVED_SIZE>
;; Keeps: A, Y
FindSavedPage = $EE68

.endscope

.scope Disk35 continued

;; Sets the lines of the 3.5-inch drives.
;; In: A = the lines: bits 0-3 for phases 0-3, bit 4 for the head line, and bit 5 for a pulse on phase 3
;; Keeps: A, X, Y
SetLines = $EE76

;; Sets the lines and reads the drive's register.
;; In: A = the lines, as for <Disk35::SetLines>; bit 5 is left out
;; Out: A = the register in bit 7, and negative the same
;; Keeps: X, Y
ReadRegister = $EEA7

;; Not used: selects a drive, as the first part of <Disk35::StartDrive> does. For a drive outside it leaves A and X on
;; the stack, and would not return.
UnusedStartDrive = $EEB3

;; Finds out if there is a drive: register 0 has the direction of the head's steps, which registers 0 and 1 set.
;; Out: A = $80 when there is none, or bits 0-6 of the controller's status
;; Keeps: X, Y
TestDrive = $EEDE

.endscope

.scope SmartPort continued

;; Starts from a drive, or resets the drives, for the first bank's `SmartPort::StartFromDisk` and
;; `SmartPort::ResetDrives`.
;; In: carry = set to start; it returns when there is no disk to start from
StartOrReset = $EF02

;; Reads block 0 of the drive in a port, and runs it at its second byte. This runs at <SmartPort::BOOT_AREA>.
;; In: X = the port's page
;; Out: A = the error or $FF, carry = set, when the block can't be read or doesn't start
BootCode = $EF5F

;; Performs a call to a device on the bus.
;; In: Mig::Drive = the unit, Port5CallKind = the kind of call
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors
BusCall = $EFC6

;; Ends <SmartPort::BusCall>, with the MIG's first page in.
;; Keeps: A, X, Y, carry
EndBusCall = $EFD8

;; Resets the devices on the bus, which lose their units: phases 0 and 2 on for 80 ms, then none for 10 ms.
;; Out: X = 0, Y = 0
ResetBus = $EFDC

;; Waits.
;; In: Y = the milliseconds
;; Out: X = 0, Y = 0
;; Keeps: A
WaitMilliseconds = $EFEF

;; Waits about a millisecond.
;; Out: X = 0
;; Keeps: A, Y
WaitMillisecond = $EFF6

;; Enables the bus: turns phases 1 and 3 on.
;; Keeps: X, Y
EnableBus = $EFFC

;; Turns the four phases off: the bus is not enabled, and REQ is low.
;; Keeps: X, Y
IdleBus = $F003

;; Sends the contents of a write or of a control list, in up to <SmartPort::SEND_TRIES> tries. When none succeeds, finds
;; the bus's devices again.
;;
;; When the last device answers well after that, the carry is clear as if the device had taken the contents.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = clear when the device took it, or when it did not but <SmartPort::FindDevices> ended without an error
SendData = $F010

.endscope

.scope SmartPort continued
.scope SendData

;; The device took it, or its bus was reset.
Return = $F01E

.endscope
.endscope

.scope SmartPort continued

;; Sends a command packet, in up to <SmartPort::SEND_TRIES> tries. When none succeeds, finds the bus's devices again and
;; falls into <SmartPort::SendWithTries> for as many more, which go to the unit that <SmartPort::FindDevices> left in
;; <SmartPort::Unit>.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
SendCommand = $F01F

;; Sends a packet, in up to <SmartPort::SEND_TRIES> tries.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
SendWithTries = $F033

;; Receives a packet, in up to <SmartPort::RECEIVE_TRIES> tries.
;; In: PacketPointer = where the contents go
;; Out: carry = set without a good packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
ReceiveWithTries = $F066

;; The whole sevens in the first 0, 256 or 512 bytes of a size, by its high byte.
PageQuotients = $F082

;; What is left of them.
PageRemainders = $F085

;; The whole sevens in each bit of a size's low byte, from bit 3 at 1 to bit 7 at 5. The first is for the low bits.
BitQuotients = $F088

;; What is left of them.
BitRemainders = $F08E

;; Works out what <SmartPort::SendPacket> needs of a packet before the first byte goes out. This divides its size by
;; seven, and <SmartPort::PrepareContents> does the rest.
;;
;; The high byte gives the first quotient and remainder, and each bit of the low byte from bit 7 to bit 3 adds its own.
;; Its three low bits are a remainder already.
;; In: PacketPointer = the contents, PacketSize = their size, up to 767
;; Out: PacketGroups, OddBytes = the size divided by seven, PacketChecksum = the checksum of the contents
;; Out: OddHighBits, GroupHighBits, GroupIndex, GroupPointer, NextGroupPointer = as from <SmartPort::PrepareContents>
PreparePacket = $F094

;; No packet came: ends <SmartPort::ReceivePacket> with REQ low and the carry set.
NoPacket = $F0E7

;; Receives a packet from the bus: waits for the device's ACK, raises REQ, reads the packet, and lowers REQ once ACK has
;; fallen. After a bad packet REQ stays high.
;;
;; The bytes get their bits 7 from a shift each, where the earlier ROMs use tables.
;; In: PacketPointer = where the contents go
;; Out: carry = set for an error, with A = <SmartPort::BAD_CHECKSUM> or <SmartPort::NO_PACKET_END>, or without a packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
ReceivePacket = $F0EA

;; Turns the drive's motor line off, and writes the controller's mode until it has it.
;; In: Y = the mode
;; Keeps: X, Y
WriteIwmMode = $F1DE

;; Gives the size of the packet that came, 7 * <SmartPort::PacketGroups> + <SmartPort::OddBytes>.
;; Out: A = the low byte, Y = the high byte
GetPacketSize = $F1F3

;; Sends a packet to a device on the bus: waits for its ACK, raises REQ, writes the packet, and waits for ACK to fall.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device was not there, or did not take the packet
SendPacket = $F215

;; A call to a device on the bus: sends the command and the contents that go with it, and receives the answer.
;; In: Y = the port, 5; Port5CallKind = the kind of call; carry = clear
;; In: Mig::Drive = the unit
;; In: Command, Buffer, Parameters = the command and its parameters
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors
DeviceCall = $F23B

;; Each command's count of parameters, from `Status`, with <SmartPort::COMMAND_SENDS> when it sends data. Only ProDOS's
;; calls take the count from here, and they have only the first four commands: the 3 of `Read` and `Write` is wrong.
CommandCounts = $F375

;; Resets the bus, and gives the devices on it their units, after those of the 3.5-inch drives.
;; In: A = Init's parameter: 0, or $80 after a failure of the bus
;; Out: DeviceCount = the last unit, Unit = the same
FindDevices = $F37F

;; Stores a count for the end of <SmartPort::DeviceCall> to give in X and Y.
;; In: A = X's, Y = Y's
;; Out: X = the port
SetCounts = $F3DB

.endscope

.scope Disk525 continued

;; Finds the block's sector: its address field, up to 32 fields long. When the head is on another track, or after 32
;; tries, the head is moved and the search goes on: once for each, at most. The caller's processor status is under the
;; return address.
;; In: Mig::Track525, Mig::Sector525 = the track and the sector; the head should be there
;; Out: carry = clear once the sector's data field comes next, with interrupts off
;; Out: carry = set, A = <SmartPort::ERROR_IO> when there is no such sector
FindSector = $F3E5

;; Finds the block's track and first sector, and moves the head there. The second sector is two further.
;; In: SmartPort::Parameters = the block
;; Out: Mig::Track525, Mig::Sector525 = the place
;; Out: carry = set for an error, with A = <SmartPort::ERROR_BAD_BLOCK>
FindPlace = $F460

;; Finds out if the disk is protected.
;; Out: carry = set and A = <SmartPort::ERROR_WRITE_PROTECTED> when it is; otherwise carry = clear and A = 0
;; Keeps: X, Y
CheckProtection = $F485

;; Moves the head to track 0, from wherever it is.
;; In: Mig::Drive = the drive
;; Out: carry = clear
FindTrack0 = $F499

;; Moves the head to a track.
;; In: A = the track, Mig::Drive = the drive
;; Out: carry = clear, Mig::HeadTracks525 = the track, for the drive
SeekTrack = $F4A3

;; Turns the phase of the head's place on or off.
;; In: HeadPlace = the place, carry = set for on
;; Out: carry = clear
;; Keeps: Y
SetPhase = $F4FE

;; Waits 0.1 milliseconds times A, or 25.6 ms for 0.
;; In: A = the time
;; Out: X = 0, A = 0, carry = set
;; Keeps: Y
WaitTenths = $F509

;; How long both phases are on in each step from a stop, in 0.1 milliseconds. The last goes for all that follow.
OnTimes = $F515

;; How long the new phase then is on alone.
OffTimes = $F51E

;; Gets a drive ready: gives it the disk controller, selects it, and looks for nibbles.
;; In: Mig::Drive = the drive
;; Out: A = the error or 0, carry = set for <SmartPort::ERROR_OFFLINE>, without nibbles, and for
;;     <SmartPort::ERROR_NO_DRIVE>, when the disk is protected too, as an absent drive's lines say; clear for
;;     <SmartPort::ERROR_WRITE_PROTECTED>
StartDrive = $F527

;; Formats a disk.
;; Out: A = the error or 0, carry = set for an error
Format = $F590

;; Formats a track: its sectors in order, with 0 in every byte.
;; In: Mig::FieldTrack525, Mig::FieldVolume525 = the track and the volume, Mig::FieldChecksum525 = 0
;; Out: carry = clear
WriteTrack = $F5D6

;; Reads a block.
;; In: SmartPort::Parameters = the block, SmartPort::Buffer = the buffer
;; Out: A = the error or 0, carry = set for an error
ReadBlock = $F683

;; Writes a block.
;; In: SmartPort::Parameters = the block, SmartPort::Buffer = the buffer
;; Out: A = the error or 0, carry = set for an error
WriteBlock = $F6CC

;; Finds out if a drive has a disk and can write it.
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the disk's number of blocks, low byte first
Status = $F704

;; The routines for ProDOS's commands with a 5.25-inch drive, low bytes: <Disk525::Status>,
;; <Disk525::ReadBlock>, <Disk525::WriteBlock> and <Disk525::Format>.
ProDosRoutines = $F711

;; The high bytes of <Disk525::ProDosRoutines>.
ProDosRoutinesHigh = $F715

;; The routines for SmartPort's commands with a 5.25-inch drive, low bytes, in the commands' order. Open and those after
;; it give <SmartPort::ERROR_BAD_CONTROL>.
Routines = $F719

;; The high bytes of <Disk525::Routines>.
RoutinesHigh = $F723

.endscope

.scope Disk35 continued

;; The two high bits of a group's first byte, by the six bits of the group's first nibble.
HighBitsOfFirst = $F72D

;; The two high bits of a group's second byte, by the six bits of the group's first nibble.
HighBitsOfSecond = $F76D

;; The two high bits of a group's third byte, by the six bits of the group's first nibble.
HighBitsOfThird = $F7AD

.endscope

.scope MemoryCard continued

;; Where the test is in the ROM.
TestProgram = $F800

.endscope


;; Inherit: <Monitor:BreakFromFirmware>
BreakFromFirmware = $FA47

;; The Monitor's reset, where the reset vector points, in the first bank.
ResetEntry = $FA62

;; The Monitor's paddle routine, after the timers have started.
.scope ReadPaddle

;; Measures the paddle's time, once its timers run.
;; In: X = the paddle
;; Out: Y = the position
Timed = $FB21

.endscope


;; Moves the cursor right, to the next line's start at the window's right edge.
AdvanceColumns = $FBA0

;; Inherit: <Monitor:ModelId>
ModelId = $FBB3

;; Inherit: <Monitor:BaseAddress>
BaseAddress = $FBC1

.scope SmartPort continued

;; Has the first bank show that there is no disk to start from: this puts the text in memory and the cursor on the last
;; line, and "returns" to the resets of the hooks and to the first bank's `SmartPort::ShowText`, with an X of 0 pushed.
ShowNoDisk = $FC00

.endscope

;; Performing one of the control characters the oldest Apple IIs have.
.scope ScreenOutDirect

;; Performs Return, line feed, backspace and the bell; any other character it returns as it is.
;; In: A = the character, with bit 7 set
;; Out: A = the character when it is none of the four
Control = $FC04

.endscope


;; Inherit: <Monitor:CursorUp>
CursorUp = $FC1A

;; Inherit: <Monitor:VerticalTab>
VerticalTab = $FC22

;; Inherit: <Monitor:SetLineBase>
SetLineBase = $FC24

.scope Accelerator continued

;; Shows on the screen's second line that the accelerator is off.
ShowNormal = $FC27

;; The text for <Accelerator::ShowNormal>.
NormalText = $FC36

.endscope


;; Inherit: <Monitor:ClearToEndOfWindow>
ClearToEndOfWindow = $FC42

;; Inherit: <Monitor:Home>
Home = $FC58

;; Inherit: <Monitor:LineFeed>
LineFeed = $FC66

;; Setting the text base address for the cursor's line.
.scope SetCursorLine

;; Sets <TextBase>/<TextBaseHigh> for line A, and <EightyColumns::CursorLine> to it.
;; In: A = the line
ToA = $FC88

.endscope


;; Inherit: <Monitor:ClearToEndOfLine>
ClearToEndOfLine = $FC9C

;; Clearing a line.
.scope ClearLineFrom

;; Clears the whole of the line at <TextBase>.
Whole = $FCA0

.endscope


;; Jumps to a routine of `ControlRoutines`. The Monitor has it for want of room here.
;; In: X = twice the routine's index
RunControl = $FCA4

;; Inherit: <Monitor:Delay>
Delay = $FCA8

.scope Accelerator continued

;; Waits for the first bank's `DelayAtNormalSpeed`: the write to <RomBankToggle> before this address runs there, in
;; `Delay::RomBank`.
;; In: A = the time
;; Out: A = 0, carry = set
;; Keeps: X, Y
WaitForFirstBank = $FCAF

;; Waits (50 + 25A + 5A^2) / 2 microseconds, near what the Monitor's `Wait` takes at 1 MHz: each turn reads a switch of
;; port 1, which keeps the accelerator slow.
;; In: A = the time, 1 to 255, or 0 for 256
;; Out: A = 0, carry = set
;; Keeps: X, Y
Wait = $FCB5

;; Performs a call to the accelerator, for the first bank's `CallAccelerator`. The program pushes the command last,
;; after the high byte and the low byte of an address for commands 5 and 6. This takes them off the stack, where they
;; are above the return address.
;;
;; The program's page zero comes back except for its first byte, which is 0 then.
;; Out: A = the error or 0, carry = set for an error
;; Keeps: X, Y
Perform = $FD00

.endscope

.scope SecondBank continued

;; The accelerator's calls.
CallAccelerator = $FD00

.endscope


;; Inherit: <Monitor:ReadKey>
ReadKey = $FD0C

;; Inherit: <Monitor:KeyboardIn>
KeyboardIn = $FD1B

;; Turns escape sequences off again (<MODE_NO_ESCAPES>), until the Monitor next reads or echoes a line.
;; Keeps: A, X, Y
EndEscapes = $FD44

.scope Accelerator continued
.scope Perform

;; The carry is set for an error.
Return = $FD72

.endscope
.endscope

.scope Accelerator continued

;; Goes to the command's routine.
;; In: X = twice the command
CallRoutine = $FD75

;; Command 0, which the first bank calls at a reset: sets the accelerator as the last call left it, or, when that is not
;; known, to its usual state. It is on afterwards, unless Escape was the last key.
Start = $FD78

.endscope


;; Inherit: <Monitor:PrintReturn>
PrintReturn = $FD8E

;; Inherit: <Monitor:PrintHexByte>
PrintHexByte = $FDDA

.scope Accelerator continued

;; Command 1: turns the accelerator on.
TurnOn = $FDEC

.endscope


;; Inherit: <Monitor:CharacterOut>
CharacterOut = $FDED

;; Inherit: <Monitor:ScreenOut>
ScreenOut = $FDF0

.scope Accelerator continued

;; Command 2: turns the accelerator off.
TurnOff = $FDF5

.endscope


;; Inherit: <Monitor:ScreenOutNoInverse>
ScreenOutNoInverse = $FDF6

.scope Accelerator continued

;; Command 3: locks the accelerator's registers.
LockRegisters = $FDFE

;; Command 4: unlocks the accelerator's registers.
UnlockRegisters = $FE09

;; Command 5: gives the control word.
;; In: CallWord = the address for it
GiveWord = $FE1D

;; Command 6: sets the parts that are slow, and turns the accelerator on.
;;
;; The manual has it take the address of the control word (IICTRM89, appendix H), but this takes the address itself for
;; the word. Its high byte does nothing.
;; In: CallWord = the word
TakeWord = $FE33

;; Sets the accelerator's four registers.
;; In: X = the parts that are slow
;; Out: Mig::AcceleratorWord = X, and 0 in its high byte
;; Keeps: A, X, Y, carry
SetRegisters = $FE54

;; The commands' routines.
Routines = $FE7C

.endscope


;; Inherit: <Monitor:SetInverse>
SetInverse = $FE80

;; Inherit: <Monitor:SetNormal>
SetNormal = $FE84

;; Inherit: <Monitor:SetKeyboard>
SetKeyboard = $FE89

.scope Accelerator continued

;; The usual control word. Only its low byte counts, the parts that are slow: the speaker, and ports 1, 2, 5 and 6.
DefaultWord = $FE8A

;; The first of the registers that <Accelerator::Start> sets before <Accelerator::SetRegisters>. Not used.
DefaultRegister0 = $FE8C

;; The usual values of the registers after <Accelerator::SlowParts>.
DefaultRegisters = $FE8D

.endscope


;; Inherit: <Monitor:SetScreen>
SetScreen = $FE93

;; The Monitor's routines that move the cursor along its line, in 40 or 80 columns.
.scope CursorPosition

;; Moves the cursor to column 0.
;; Out: A = 0
;; Keeps: X, Y
Start = $FEE9

;; Moves the cursor to column A.
;; In: A = the column
;; Out: A = the column again
;; Keeps: X, Y
SetToA = $FEEC

.endscope

;; Saving the registers.
.scope SaveRegisters

;; Inherit: <Monitor:SaveRegisters::Return>
Return = $FF58

.endscope


;; The sum of both banks for <SelfTest::TestRom>, low byte first, and the exclusive OR of the sums.
RomChecksum = $FFF7

;; The processor's vectors for NMI, reset, and IRQ and BRK, while this bank is in.
Vectors = $FFFA

;; Inherit: <Monitor:IrqVector>
IrqVector = $FFFE

