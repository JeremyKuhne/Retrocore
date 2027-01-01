; rom: $C100-$FFFF sha256=5de39d96e9ed0aa004251f9d622e4c5844ef39af2fbdde0f5e6c4a933a02f7d9
; data: $C227-$C227
; data: $C2F5-$C2F6
; data: $C347-$C347
; data: $C576-$C57F
; data: $C667-$C6B3
; data: $C70F-$C71B
; data: $C763-$C77F
; data: $C7FB-$C802
; data: $C82A-$C87F
; data: $C9D3-$C9D8
; data: $CA9A-$CAD9
; data: $CB4C-$CB60
; data: $CF8E-$CF97
; data: $CFFA-$CFFF
; data: $D0C6-$D0C6
; data: $D138-$D138
; data: $D14F-$D14F
; data: $D198-$D198
; data: $D1F5-$D229
; data: $D247-$D3FF
; data: $D4DA-$D5FF
; data: $D6CE-$D7FF
; data: $D823-$D823
; data: $D8A1-$D8A1
; data: $D8BC-$D8BC
; data: $D923-$D926
; data: $DAA7-$DB2F
; data: $DB59-$DBFF
; data: $DE30-$FFFF
; runs: $DC00-$DF3C at $2000
; label: $DC00 MemoryCardTest::Run
; label: $DC4A MemoryCardTest::TestRegisters
; label: $DC6F MemoryCardTest::TestCarry
; label: $DC8A MemoryCardTest::TestLines
; label: $DCEA MemoryCardTest::TestFilled
; label: $DD37 MemoryCardTest::TestSequence
; label: $DD97 MemoryCardTest::Fail
; label: $DDE4 MemoryCardTest::EndBank
; label: $DDFD MemoryCardTest::MixAddress
; label: $DE0B MemoryCardTest::StartLine
; label: $DE11 MemoryCardTest::ClearAddress
; label: $DE13 MemoryCardTest::SetAddress
; label: $DE1D MemoryCardTest::PrintMessage
; label: $DE30 MemoryCardTest::MessageOffsets
; label: $DE41 MemoryCardTest::Messages
; label: $DE41 MemoryCardTest::OneMegabyte
; label: $DE46 MemoryCardTest::Size256K
; label: $DE4A MemoryCardTest::Size512K
; label: $DE4E MemoryCardTest::Size768K
; label: $DE52 MemoryCardTest::Time180
; label: $DE55 MemoryCardTest::Time45
; label: $DE57 MemoryCardTest::Time90
; label: $DE59 MemoryCardTest::Time135
; label: $DE5C MemoryCardTest::Title
; label: $DE88 MemoryCardTest::Seconds
; label: $DE9D MemoryCardTest::Failed
; label: $DEAE MemoryCardTest::Passed
; label: $DEB8 MemoryCardTest::BadAddress
; label: $DEC5 MemoryCardTest::BadData
; label: $DED0 MemoryCardTest::Dash
; label: $DED3 MemoryCardTest::Dealer
; label: $DEEB MemoryCardTest::PassCount
; label: $DEF4 MemoryCardTest::RegisterValues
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
; equate: EndEscapes
; equate: HandleInterruptForBank
; equate: Home
; equate: IrqVector
; equate: KeyboardIn
; equate: LineFeed
; equate: MemoryCard::DosEntry
; equate: MemoryCard::TestProgram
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
;; The names of the Apple IIc's second bank, ROM version 3, $C100-$FFFF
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

;; The count of parameters is wrong.
;; Also: BADPCNT (IIGSFR87)
ERROR_BAD_PARAMETER_COUNT = 4

;; The tries to receive a packet.
RECEIVE_TRIES = 5

;; <SmartPort::ReceivePacket>'s error for a packet with a wrong checksum.
BAD_CHECKSUM = 16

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

;; The tries to send a packet.
SEND_TRIES = 3000

;; The command register of port 1's serial chip.
PORT1_CHIP_COMMAND = 49306

.endscope

.scope MemoryCardTest continued

;; The step of the test: 1 for the address registers' bits, 2 for the count past the last address, 3 for the address
;; lines, 4 for a card full of zeros, 5 for one full of $FF, and 6 for one with a sequence.
Step = $00

.endscope


;; Inherit: <Monitor:LOC1>
LOC1 = $01

.scope SelfTest continued

;; The page the RAM test is filling or checking, $01-$FF.
Page = $01

;; The RAM test's pointer to the page, or for the pages $C0-$CF to the one in bank 1 of the language card.
Pointer = $02

;; The high byte of <SelfTest::Pointer>.
PointerHigh = $03

;; The number of passes the RAM test has left after this one.
PassesLeft = $04

;; The value that a pass starts with, to fill and to check.
PassStart = $05

.endscope


;; Inherit: <Monitor:CV>
CV = $25

.scope SmartPort continued

;; The exclusive OR of a packet's bytes.
PacketChecksum = $40

;; The first byte of page zero that SmartPort uses.
SavedPage = $40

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

;; The unit, ProDOS's or the list's, and then the command's count of parameters.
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

;; The next group to send.
GroupBytes = $4D

;; The size of a packet to send, low byte first.
PacketSize = $4D

;; The status of the packet received.
PacketStatus = $4D

;; The return address, and then the call's list of parameters.
ListPointer = $54

;; The contents of a packet.
PacketPointer = $54

;; The groups in the contents: those after <SmartPort::GroupBytes>, for a packet to send.
GroupPointer = $56

;; The port, 5.
Port = $58

;; The bits of the size still to divide.
BitsLeft = $59

;; The first byte of the checksum received.
ChecksumBits = $59

;; The bits 7 of the group being received.
GroupBits = $59

;; The bits 7 of the odd bytes to send, the first byte's in bit 6, with bit 7 set.
OddHighBits = $59

;; A place for Y while a byte goes out.
SavedY = $59

;; The list's count of parameters, until <SmartPort::DeviceCall> puts it in <SmartPort::ParameterCount>.
ListCount = $5A

;; The unit of the device, in place of <SmartPort::ListCount>.
Unit = $5A

;; The type of the packet to send.
PacketType = $5B

.endscope

.scope SelfTest continued

;; A byte of page zero that <SelfTest::Passed> shifts right, repeating <SelfTest::SwitchTest> until it is 0; it holds
;; what the zero-page test left there.
SwitchPasses = $80

;; A count of <SelfTest::Passed>'s key checks, which starts the patterns when both Apple keys run the test again.
RerunSeed = $FF

.endscope


;; The 6502's stack page. While the auxiliary one is in, its first byte has main's stack pointer, by the IIe's
;; convention.
MainStackPointer = $0100

;; Where <HandleInterrupt> keeps the auxiliary stack's pointer, in that page, while it runs on main's.
AuxStackPointer = $0101

;; The bytes of <InputBuffer> that <WriteNumber> divides in, past the line it writes.
;; Also: BINL (IICREF84)
Dividend = $0214

;; The high byte of <Dividend>.
;; Also: BINH (IICREF84)
DividendHigh = $0215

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

;; Where the next key comes from in <Buffer>, $80-$FF.
;; Also: TRKEY (IICREF84)
KeyReadPosition = $06FC

;; What emptying the keyboard's buffer sets besides <KeyWritePosition>: <KeyReadPosition>, but for the third ROM ($03),
;; where it is still the first two ROMs' address of that. So <KeyReadPosition> stays as it was, and the buffer isn't
;; empty but has what lies between the two. The fourth ROM has it right.
FlushedReadPosition = $06FF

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

;; Turns vertical blanking's interrupts off, among <InterruptSwitches>.
VerticalBlankOff = $C05A

;; Turns vertical blanking's interrupts on, among <InterruptSwitches>.
VerticalBlankOn = $C05B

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


;; Turns stepper phase 0 off; Phase0Off + n * 2 turns phase n off (n = 0-3).
;;
;; The head moves when the phase next to the one that holds it is turned on and the old one off, half a track at a
;; time: DOS's seek routine (<Dos33:DiskII::MoveHead>) steps it so, and the boot ROM (<Boot16:Boot>) drives it out to
;; track 0 this way.
;; See: <Phase0On>, <Dos33:DiskII::MoveHead>, <Boot16:Boot>
;; Also: PHASEOFF (DOS33, DOS31)
Phase0Off = $C080

;; Turns stepper phase 0 on; Phase0On + n * 2 turns phase n on (n = 0-3).
;; See: <Phase0Off>
;; Also: PHASEON (DOS33, DOS31)
Phase0On = $C081

;; Turns stepper phase 1 off.
Phase1Off = $C082

;; Turns stepper phase 1 on.
Phase1On = $C083

;; Turns stepper phase 2 off.
Phase2Off = $C084

;; Turns stepper phase 2 on.
Phase2On = $C085

;; Turns stepper phase 3 off.
Phase3Off = $C086

;; Turns stepper phase 3 on.
Phase3On = $C087

;; Turns off the motor of the card's selected drive.
;;
;; The Disk II keeps the motor running for about a second after this, so a call that follows soon finds it still
;; turning.
;; See: <MotorOn>
;; Also: MOTOROFF (DOS33)
MotorOff = $C088

;; Turns on the motor of the card's selected drive: <SelectDrive1> and <SelectDrive2> choose which.
;;
;; A motor that was off takes a moment to come up to speed, which <Dos33:Rwts> waits for (<Dos33:MotorTime>).
;; See: <MotorOff>, <SelectDrive1>, <SelectDrive2>, <Dos33:Rwts>
;; Also: MOTORON (DOS33)
MotorOn = $C089

;; Selects drive 1 of the card; while the motor is on (<MotorOn>), the selected drive runs.
;; See: <SelectDrive2>
;; Also: DRV1EN (DOS33)
SelectDrive1 = $C08A

;; Selects drive 2 of the card.
;; See: <SelectDrive1>
;; Also: DRV2EN (DOS33)
SelectDrive2 = $C08B

;; Turns Q6 off and returns the data latch: in read mode, the nibble being read.
;;
;; With Q6 and Q7 off, the controller shifts bits from the disk into the latch, and a nibble is complete when bit 7
;; is set, so a reader reads it until bit 7 is 1. In write mode, Q6 off shifts the loaded nibble out to the disk. A
;; stopped disk leaves the latch unchanged, which RWTS reads to tell whether a drive is turning.
;; See: <LoadLatch>, <ReadMode>, <WriteMode>
;; Also: Q6L (DOS33, DOS31)
DataLatch = $C08C

;; Turns Q6 on: load mode in write mode, or sense write protect in read mode.
;;
;; In write mode, storing a nibble here loads it into the latch for the controller to write. In read mode, with Q6
;; on, reading <ReadMode> returns the write-protect switch in bit 7.
;; See: <DataLatch>, <ReadMode>, <WriteMode>
;; Also: Q6H (DOS33, DOS31)
LoadLatch = $C08D

;; Turns Q7 off: read mode.
;;
;; With Q6 off as well, the controller reads nibbles into the latch at <DataLatch>. With Q6 on, it returns the
;; write-protect switch in bit 7.
;; See: <WriteMode>, <DataLatch>, <LoadLatch>
;; Also: Q7L (DOS33, DOS31)
ReadMode = $C08E

;; Turns Q7 on: write mode.
;;
;; With Q6 on as well, the value stored is loaded into the latch; then each read of <DataLatch> shifts it out to the
;; disk, one bit every 4 cycles.
;; See: <ReadMode>, <LoadLatch>, <DataLatch>
;; Also: Q7H (DOS33, DOS31)
WriteMode = $C08F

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
SwitchTest = $C4EF

;; Ends a self-test that passed: repeats <SelfTest::SwitchTest> while shifting <SelfTest::SwitchPasses> right leaves
;; bits, clears the text page, then waits: both Apple keys held run <SelfTest::Run> again, otherwise <SelfTest::ShowOk>
;; shows "System OK".
;;
;; The IIc Plus only clears the page of the screen that has the messages, and then tests the ROM. When that is wrong it
;; shows "ROM" instead, and either way waits for both Apple keys after it.
;; Entry:
;;   CheckKeys = the key check, which <SelfTest::ShowOk> goes back to
Passed = $C53F

.endscope

.scope SelfTest continued
.scope Passed

;; The key check, which <SelfTest::ShowOk> goes back to. Both Apple keys run the test again, from the next
;; <SelfTest::RerunSeed>.
CheckKeys = $C556

.endscope
.endscope

.scope SelfTest continued

;; Shows "System OK" (<SelfTest::SystemOkText>) on the text page and goes back to <SelfTest::Passed::CheckKeys>.
ShowOk = $C566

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
ReadBytes = $C580

.endscope

.scope SecondBank continued

;; The calls to the AppleTalk network, in the second ROM ($00). The third and the fourth have the memory card's code
;; there.
CallAppleTalk = $C580

.endscope

.scope MemoryCard continued
.scope ReadBytes

;; Reports <MemoryCard::BAD_BLOCK> and reads the ROM again.
BadAddress = $C5EE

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
WriteBytes = $C5F7

;; What `Status` gives for unit 1: the status, which has the size in blocks, and the rest of the device's information
;; block. <MemoryCard::UnitStatus> puts the size's middle byte in.
;; Also: STATTBL (IICMEM87)
Information = $C667

;; How many parameters the list of each call must have, by the call's number, or <MemoryCard::ANY_COUNT>.
;; Also: PARMTBL (IICMEM87)
ParameterCounts = $C680

;; The routine of each call, by the call's number.
;; Also: UNDTBL (IICMEM87)
Routines = $C69A

;; Starts the card's program for the first bank, or makes DOS use the card: <MemoryCard::ReadBootBlock> with the ROM
;; read in place of the language card's RAM.
;; In: A = <InputHookHigh>
Start = $C6B4

.endscope

.scope SecondBank continued

;; Starts the program on the memory card.
StartMemoryCard = $C6B4

.endscope

;; The mouse's calls for the first bank. Each keeps X, and returns with the carry as the routine does.
.scope MouseCalls

;; <Mouse::SetMouse> for the first bank.
SetMouse = $C6C2

.endscope

.scope SecondBank continued

;; The mouse's SETMOUSE.
SetMouse = $C6C2

.endscope

.scope MouseCalls continued

;; <Mouse::ServeMouse> for the first bank.
ServeMouse = $C6CD

.endscope

.scope SecondBank continued

;; The mouse's SERVEMOUSE.
ServeMouse = $C6CD

.endscope

.scope MouseCalls continued

;; <Mouse::ReadMouse> for the first bank.
ReadMouse = $C6D8

.endscope

.scope SecondBank continued

;; The mouse's READMOUSE.
ReadMouse = $C6D8

.endscope

.scope MouseCalls continued

;; <Mouse::ClearMouse> for the first bank.
ClearMouse = $C6E3

.endscope

.scope SecondBank continued

;; The mouse's CLEARMOUSE.
ClearMouse = $C6E3

.endscope

.scope MouseCalls continued

;; <Mouse::SetBounds> for the first bank.
SetBounds = $C6EE

.endscope

.scope SecondBank continued

;; The mouse's CLAMPMOUSE.
SetBounds = $C6EE

.endscope

.scope MouseCalls continued

;; <Mouse::HomeMouse> for the first bank.
HomeMouse = $C6F9

.endscope

.scope SecondBank continued

;; The mouse's HOMEMOUSE.
HomeMouse = $C6F9

.endscope

.scope MouseCalls continued

;; <ResetMouse> for the first bank.
ResetMouseCall = $C704

.endscope

.scope SecondBank continued

;; The mouse's INITMOUSE.
ResetMouse = $C704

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

.scope SecondBank continued

;; The calls to the disk drives on the disk port, SmartPort's and ProDOS's.
SmartPortCall = $C880

.endscope

.scope SmartPort continued

;; Performs a call to the devices on the disk port, for the first bank.
;;
;; At $C880.
;; In: carry = clear, X = the port, 5
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
Perform = $C880

;; Sends a packet to a device on the bus: waits for its ACK, raises REQ, writes the packet, and waits for ACK to fall.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: X = <SmartPort::DISK_SWITCHES>, carry = set when the device was not there, or did not take the packet
;; Entry:
;;   Fail = lowers REQ and returns with the carry set
SendPacket = $C883

.endscope

.scope SmartPort continued
.scope SendPacket

;; The device did not take the packet, or did not send one.
Fail = $C9C0

.endscope
.endscope

.scope SmartPort continued

;; The bytes that start a packet, last first: sync bytes, and <SmartPort::PACKET_BEGIN>.
PacketStart = $C9D3

;; Waits a few cycles. Nothing calls this.
UnusedDelay = $C9D9

;; No packet came: ends <SmartPort::ReceivePacket> with REQ low and the carry set.
NoPacket = $C9E0

;; Receives a packet from the bus: waits for the device's ACK, raises REQ, reads the packet, and lowers REQ once ACK has
;; fallen. After a bad packet REQ stays high.
;; In: PacketPointer = where the contents go
;; Out: carry = set for an error, with A = <SmartPort::BAD_CHECKSUM> or <SmartPort::NO_PACKET_END>, or without a packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
ReceivePacket = $C9E3

;; Writes a 0, as $80, to the bus, with the checksum. Falls into <SmartPort::SendChecked>.
;; In: X = <SmartPort::DISK_SWITCHES>
;; Keeps: X
SendZero = $CA4E

;; Writes a byte to the bus once the controller can take it, and adds it to the checksum.
;; In: A = the byte with bit 7 set, X = <SmartPort::DISK_SWITCHES>
;; Keeps: X
SendChecked = $CA50

;; Resets the devices on the bus, which lose their units: phases 0 and 2 on for 80 ms, then none for 10 ms.
;; Out: X = 0, Y = 0
ResetBus = $CA5D

;; Waits.
;; In: Y = the milliseconds
;; Out: X = 0, Y = 0
;; Keeps: A
WaitMilliseconds = $CA70

;; Waits about a millisecond.
;; Out: X = 0
;; Keeps: A, Y
WaitMillisecond = $CA77

;; Enables the bus: turns phases 1 and 3 on.
;; Out: X = <SmartPort::DISK_SWITCHES>
;; Keeps: Y
EnableBus = $CA7D

;; Turns the four phases off: the bus is not enabled, and REQ is low.
;; Out: X = <SmartPort::DISK_SWITCHES>
;; Keeps: Y
IdleBus = $CA87

;; Sets X for the disk port's switches.
;; Out: X = <SmartPort::DISK_SWITCHES>
;; Keeps: A, Y, carry
UseDiskPort = $CA97

;; What clears bit 7 of a group's first byte when it is 0: indexed by bits 3-6 of the byte with the group's bits 7.
TopBit1 = $CA9A

;; <SmartPort::TopBit1> for the second byte, and with bits 0-2 for the fifth.
TopBit2 = $CAAA

;; <SmartPort::TopBit1> for the third byte, and with bits 0-2 for the sixth.
TopBit3 = $CABA

;; <SmartPort::TopBit1> for the fourth byte, and with bits 0-2 for the seventh.
TopBit4 = $CACA

;; Sends the contents of a write or of a control list, in up to <SmartPort::SEND_TRIES> tries. When none succeeds, finds
;; the bus's devices again.
;;
;; When the last device answers well after that, the carry is clear as if the device had taken the contents.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = clear when the device took it, or when it did not but <SmartPort::FindDevices> ended without an error
;; Entry:
;;   Return = the return
SendData = $CADA

.endscope

.scope SmartPort continued
.scope SendData

;; The device took it, or its bus was reset.
Return = $CAE8

.endscope
.endscope

.scope SmartPort continued

;; Sends a command packet, in up to <SmartPort::SEND_TRIES> tries. When none succeeds, finds the bus's devices again and
;; falls into <SmartPort::SendWithTries> for as many more, which go to the unit that <SmartPort::FindDevices> left in
;; <SmartPort::Unit>: the last device's, or 0 when none answered.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
SendCommand = $CAE9

;; Sends a packet, in up to <SmartPort::SEND_TRIES> tries.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
SendWithTries = $CAFD

;; Receives a packet, in up to <SmartPort::RECEIVE_TRIES> tries.
;; In: PacketPointer = where the contents go
;; Out: carry = set without a good packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
ReceiveWithTries = $CB30

;; The whole sevens in the first 0, 256 or 512 bytes of a size, by its high byte.
PageQuotients = $CB4C

;; What is left of them.
PageRemainders = $CB4F

;; The whole sevens in each bit of a size's low byte, from bit 3 at 1 to bit 7 at 5. The first is for the low bits.
BitQuotients = $CB52

;; What is left of them.
BitRemainders = $CB58

;; The last byte of each half of the whole pages, by the count of pages. Nothing reads the first.
PageLastBytes = $CB5E

;; Works out what <SmartPort::SendPacket> needs of a packet before the first byte goes out: its groups and odd bytes,
;; its checksum, and the bits 7 of the odd bytes and of the first group.
;;
;; The size is divided by seven with tables: the high byte gives the first quotient and remainder, and each bit of the
;; low byte from bit 7 to bit 3 adds its own. Its three low bits are a remainder already.
;;
;; The second ROM ($00) leaves a carry out of the address of the whole pages' second half. For 256 to 511
;; bytes, when that half is in the next page, the checksum is of other bytes, and the device refuses the packet.
;; In: PacketPointer = the contents, PacketSize = their size, up to 767
;; Out: PacketGroups, OddBytes = the size divided by seven, PacketChecksum = the checksum of the contents
;; Out: OddHighBits, GroupHighBits, GroupBytes = the first bytes to go out, GroupPointer = the second group
PreparePacket = $CB61

;; Turns the drive's motor line off, and writes the controller's mode until it has it.
;; In: X = <SmartPort::DISK_SWITCHES>, Y = the mode
;; Keeps: X, Y
WriteIwmMode = $CC20

;; Waits until the drive's motor line is off, and then about 700 microseconds more, for a program that used a drive just
;; before.
;; Out: X = <SmartPort::DISK_SWITCHES>
;; Keeps: Y
WaitMotorOff = $CC36

;; Gives the size of the packet that came, 7 * <SmartPort::PacketGroups> + <SmartPort::OddBytes>.
;; Out: A = the low byte, Y = the high byte
GetPacketSize = $CC51

;; Receives a packet's groups and its end, for <SmartPort::ReceivePacket>, in the time that the bytes come in.
;; In: PacketGroups = the count of groups, GroupPointer = where they go
;; Out: carry = set for an error, with A = <SmartPort::BAD_CHECKSUM> or <SmartPort::NO_PACKET_END>
;; Out: PacketGroups = as it was
ReceiveGroups = $CC73

;; Performs a call for the first bank's `SmartPort::CallInSecondBank`.
;;
;; The caller always clears the carry. With it set this would go to where the start from a disk is in the first bank of
;; the second ROM; at that address here is a part of the self-test.
;; In: carry = clear, X = the port, 5
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
PerformCall = $CD4C

;; Runs a call: reads its parameters into page zero, in the order that a device gets them in a command packet, and goes
;; on to <SmartPort::ControllerCall> for unit 0 and to <SmartPort::DeviceCall> for a device.
;;
;; A SmartPort call has its command after the jsr, then the address of its list. ProDOS has its parameters in page zero.
;; The caller's page zero from <SmartPort::SavedPage> on is put back at the end.
;; In: X = the port, 5, CallKind = the kind of call
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
;; Entry:
;;   Error = ends with the error in A
RunCall = $CD56

.endscope

.scope SmartPort continued
.scope RunCall

;; Ends with the error in A.
Error = $CDBF

.endscope
.endscope

.scope SmartPort continued

;; A call to unit 0, SmartPort itself: Status with code 0, Init, and Control with codes 0 and 1.
ControllerCall = $CDD6

;; A call to a device on the bus: sends the command and the contents that go with it, and receives the answer.
;; In: ParameterCount = the caller's unit, ListCount = the list's count of parameters
DeviceCall = $CE40

;; Ends a call: gives ProDOS a status in its own terms, and one of its own errors for every other, or none for those
;; from <SmartPort::ERROR_SOFT> on; gives the disk port, page zero and the interrupts back to the caller.
;; In: PacketStatus = the error or 0
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
;; Entry:
;;   SetError = with the error in A
;;   Finish = with the error in A that the caller gets
EndCall = $CEEF

.endscope

.scope SmartPort continued
.scope EndCall

;; Keeps the error in A, and makes it ProDOS's for its calls.
SetError = $CF17

;; Gives the error in A to the caller. The controller first goes back to what the 5.25-inch drives need: the motor
;; line off, the mode 0, and the bus not enabled.
Finish = $CF39

.endscope
.endscope

.scope SmartPort continued

;; Each command's count of parameters, from `Status`, with <SmartPort::COMMAND_SENDS> when it sends data.
CommandCounts = $CF8E

;; Resets the bus, and gives the devices on it their units.
;; In: A = Init's parameter: 0, or $80 after a failure of the bus
;; Out: DeviceCount = the count of devices, Unit = the last one's
FindDevices = $CF98

.endscope


;; The first bank's `CopyInterruptVectorAndReturn`.
CopyInterruptVectorInFirstBank = $CF9A

.scope SmartPort continued

;; Stores a count for <SmartPort::EndCall> to give the caller in X and Y.
;; In: A = X's, Y = Y's
;; Out: X = the port
SetCounts = $CFF0

.endscope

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
ZeroPage = $D497

.endscope
.endscope

.scope Names

;; Types the names of four people, followed by a Return, into <InputBuffer>, and gives the hooks back to the keyboard
;; and the screen.
;;
;; The Return has bit 7 set and ends the loop. The first bank has pushed the character under the cursor, Y and X.
;; Out: A = a Return, X = its place in <InputBuffer>, Y = as it was pushed
TypeNames = $D4C5

.endscope

.scope SecondBank continued

;; Types the names of the people who made the machine into <InputBuffer>.
TypeNames = $D4C5

.endscope

.scope Names continued
.scope TypeNames

;; The next character.
;; Also: ZZNM2 (IICREF84)
Next = $D4CE

.endscope
.endscope

.scope Names continued

;; The text of <Names::TypeNames>, each byte exclusive-ored with the one before it: Rich Williams, Ernie Beernink, Mike
;; Askins, James Huston and Return.
;; Also: QTBL (IICREF84)
NameCodes = $D4DA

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
ControlUnit = $D86A

.endscope

.scope MemoryCard continued
.scope ControlUnit

;; There is no such code.
BadCode = $D86E

.endscope
.endscope

.scope MemoryCard continued

;; SmartPort's `Status` for unit 1: with code 0 the status, and with <MemoryCard::CODE_INFORMATION> all of
;; <MemoryCard::Information>.
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Also: PSTATUS (IICMEM87)
UnitStatus = $D874

;; ProDOS's read and write: makes the parameters SmartPort's.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Entry:
;;   Write = writes the block. Overflow is clear for it, and set to read
;; Also: XREAD (IICMEM87)
ProDosRead = $D89E

.endscope

.scope MemoryCard continued
.scope ProDosRead

;; Writes the block.
;; Also: XWRITE (IICMEM87)
Write = $D8A2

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
ReadBlock = $D8B9

.endscope

.scope MemoryCard continued
.scope ReadBlock

;; Writes the block.
;; Also: PWRBLK (IICMEM87)
Write = $D8BD

;; Reads the block, or writes it with overflow clear.
Perform = $D8BE

.endscope
.endscope

.scope MemoryCard continued

;; Reads the card's first block, for a start from it, or makes DOS 3.3 use the card.
;;
;; The byte after <MemoryCard::BootBlock> is 0 when the card isn't <MemoryCard::PREPARED>. `IN#4` with DOS in memory
;; goes to <MemoryCard::PatchDos>.
;; In: A = <InputHookHigh>
ReadBootBlock = $D8EF

.endscope

.scope MemoryCard continued
.scope ReadBootBlock

;; The buffer and the block.
Parameters = $D923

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
PatchDos = $D927

;; Reads or writes a sector for DOS 3.3: makes DOS's parameters a call of SmartPort's `Read` or `Write` for 256 bytes.
;;
;; The disk is of 32 sectors a track, 8K, and only drive 1 exists. DOS's command 0, to move the arm, does nothing.
;; In: MemoryCard::DosParameters = the address of DOS's parameters
;; Out: MemoryCard::ReturnedError = the error or 0
;; Also: DOSCONV (IICMEM87)
PerformDosSector = $D94F

;; Finds the card's size: from the top bank of 64K down, whether a byte can be written.
;;
;; A card of 64K counts as none, but Apple's have 256K at least. The byte written is put back.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::CardBanks, MemoryCard::SizeInBlocksHigh = the size
;; Keeps: X, Y
;; Also: TESTSIZE (IICMEM87)
FindSize = $D995

;; Prepares a card that isn't <MemoryCard::PREPARED>, as after the power came on: finds its size, and makes it an empty
;; disk of the operating system in memory, by the byte at <MemoryCard::SystemEntry>.
;; In: X = <MemoryCard::CARD_SWITCHES>
PrepareCard = $D9D3

;; Makes the card an empty Pascal volume.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: FMPAS (IICMEM87)
PreparePascal = $DA09

;; Makes the card an empty DOS 3.3 disk. Sector 0 of its track 17 tells of 50 tracks on every card, but on one of 256K
;; the map has only the 32 that there are.
;;
;; The map of the sectors has 4 bytes for each track, and those of track 3 on become free. It leaves out the first two
;; of track 17's, for its sectors 16 to 31, though the directory is in sectors 0 to 15.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: FMDOS (IICMEM87)
PrepareDos = $DA0F

;; Clears the card's first 4K, and writes the directory that a list in <MemoryCard::Directories> gives.
;;
;; The list's bytes go to the card from $0400 on, but for its codes: <MemoryCard::SIZE_CODE>, <MemoryCard::ZEROS_CODE>,
;; <MemoryCard::MANY_ZEROS> and <MemoryCard::PORT_CODE>.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = the list's place in <MemoryCard::Directories>, less one
;; Out: MemoryCard::CardAddress = the address after the last byte, or the last that the list goes on at
;; Keeps: X
;; Also: MAKECAT (IICMEM87)
MakeDirectory = $DA39

;; What <MemoryCard::MakeDirectory> writes for each operating system.
;; Also: CATTBL (IICMEM87)
Directories = $DAA7

;; ProDOS's: the directory's four blocks, 2 to 5, each with the numbers of the one before and the one after. The first
;; has the volume's header.
;; Also: PROCUT (IICMEM87)
ProDosDirectory = $DAA7

;; DOS 3.3's, in track 17: sector 0, which tells the disk's shape, and the catalog from sector 15 down to 1.
;; Also: DOSCUT (IICMEM87)
DosDirectory = $DAD4

;; Pascal's: the volume's entry in block 2, which has the block after the directory, 6, and the name RAM4.
;; Also: PASCUT (IICMEM87)
PascalDirectory = $DB20

;; Copies the card's test to <MemoryCardTest::PROGRAM> and runs it, in the first bank.
StartTest = $DB30

;; Where the test is in the ROM.
TestProgram = $DC00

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

;; Inherit: <Monitor:ReadKey>
ReadKey = $FD0C

;; Inherit: <Monitor:KeyboardIn>
KeyboardIn = $FD1B

;; Turns escape sequences off again (<MODE_NO_ESCAPES>), until the Monitor next reads or echoes a line.
;; Keeps: A, X, Y
EndEscapes = $FD44

;; Inherit: <Monitor:PrintReturn>
PrintReturn = $FD8E

;; Inherit: <Monitor:PrintHexByte>
PrintHexByte = $FDDA

;; Inherit: <Monitor:CharacterOut>
CharacterOut = $FDED

;; Inherit: <Monitor:ScreenOut>
ScreenOut = $FDF0

;; Inherit: <Monitor:ScreenOutNoInverse>
ScreenOutNoInverse = $FDF6

;; Inherit: <Monitor:SetInverse>
SetInverse = $FE80

;; Inherit: <Monitor:SetNormal>
SetNormal = $FE84

;; Inherit: <Monitor:SetKeyboard>
SetKeyboard = $FE89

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


;; The processor's vectors for NMI, reset, and IRQ and BRK, while this bank is in.
Vectors = $FFFA

;; Inherit: <Monitor:IrqVector>
IrqVector = $FFFE

