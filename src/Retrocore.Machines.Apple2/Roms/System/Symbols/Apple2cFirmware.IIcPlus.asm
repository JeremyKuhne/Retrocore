; rom: $C100-$CFFF sha256=d907d32d3872d182dd96581ca20475c161c4f202bfe61586c1163bfe8e5ed50f
; data: $C106-$C106
; data: $C10B-$C110
; data: $C181-$C181
; data: $C1AE-$C1AE
; data: $C1DB-$C1FF
; data: $C206-$C206
; data: $C20B-$C210
; data: $C2EA-$C2ED
; data: $C2FC-$C2FF
; data: $C306-$C306
; data: $C30B-$C310
; data: $C3FD-$C3FF
; data: $C4EE-$C4FF
; data: $C56C-$C571
; data: $C578-$C578
; data: $C5BB-$C5C5
; data: $C5F3-$C5F7
; data: $C5FB-$C5FF
; data: $C655-$C655
; data: $C6FB-$C6FF
; data: $C706-$C706
; data: $C70B-$C719
; data: $C77F-$C77F
; data: $C7FB-$C7FF
; data: $C9A1-$C9A9
; data: $CB2C-$CB2F
; data: $CCF8-$CD53
; data: $CD57-$CD57
; data: $CDBF-$CDBF
; data: $CDD3-$CDD3
; data: $CF86-$CF99
; data: $CFF9-$CFFF
; elsewhere: SecondBank::ClearMouse
; elsewhere: SecondBank::CopyMainAux
; elsewhere: SecondBank::HandleInterrupt
; elsewhere: SecondBank::HomeMouse
; elsewhere: SecondBank::JumpMainAux
; elsewhere: SecondBank::ReadMouse
; elsewhere: SecondBank::ReadStatus
; elsewhere: SecondBank::Receive
; elsewhere: SecondBank::ResetMouse
; elsewhere: SecondBank::ReturnWithLanguageCard
; elsewhere: SecondBank::SendToChip
; elsewhere: SecondBank::ServeMouse
; elsewhere: SecondBank::SetBounds
; elsewhere: SecondBank::SetMouse
; elsewhere: SecondBank::SetTerminalMode
; elsewhere: SecondBank::StartMemoryCard
; elsewhere: SecondBank::SwitchRomIn
; elsewhere: SecondBank::TakeCommand
; elsewhere: SecondBank::TakeFromBuffer
; elsewhere: Serial::ChipIndex
;; The names of the Apple IIc's firmware, ROM version 5 (the IIc Plus), $C100-$CFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../IIeEquates.asm"

;; <Scroll>'s direction in X: down, toward the bottom of the window.
SCROLL_DOWN = 0

;; <EightyColumns::Mode>'s bit 0: no MouseText, so inverse capitals written as $40-$5F show as such.
;; Also: M_MOUSE (IICREF84)
MODE_MOUSETEXT_OFF = 1

;; <Scroll>'s direction in X: up, toward the top of the window.
SCROLL_UP = 1

;; The error a Pascal entry returns in X for a request it doesn't know.
PASCAL_BAD_REQUEST = 3

;; <EightyColumns::Mode>'s bit 2: text is inverse, for Pascal.
;; Also: M_VMODE (IICREF84)
MODE_INVERSE = 4

;; The displacement a stepped branch runs with: from the byte after it in <Stepper::RunArea> to the jump to
;; <Stepper::TakenBranch> at the end of <Stepper::Trailer>.
TAKEN_DISPLACEMENT = 4

;; How many of <EscapeKeys>, the first ones, move the cursor and keep escape mode on.
CURSOR_ESCAPES = 8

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

;; The bit of <RandomSeedHigh> at whose changes the cursor blinks: every 4,096th call of <UpdateCursor>.
BLINK_BIT = 16

;; <EightyColumns::Mode>'s bit 4: Pascal's cursor is hidden.
;; Also: M_CURSOR (IICREF84)
MODE_CURSOR_OFF = 16

;; Writes went to auxiliary memory.
STATE_AUX_WRITE = 16

;; The bits of an opcode that tell the other branches: the low five.
BRANCH_OPCODE_MASK = 31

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

;; The Monitor's disassembler.
.scope Disassembler

;; Inherit: <Monitor:Disassembler::FORMAT_POSITIONS>
FORMAT_POSITIONS = 6

;; Inherit: <Monitor:Disassembler::OPERAND_IMMEDIATE>
OPERAND_IMMEDIATE = 32

;; Inherit: <Monitor:Disassembler::OPERAND_DOLLAR>
OPERAND_DOLLAR = 128

;; Inherit: <Monitor:Disassembler::RELATIVE_FORMAT>
RELATIVE_FORMAT = 157

.endscope

;; Starting from a disk: the firmware of port 6, and in the first ROM port 7's for the external drive.
.scope DiskBoot

;; The nibbles of low bits in a data field: 256 pairs, three to a nibble.
LOW_BITS_SIZE = 86

;; The disk port's slot times 16.
DISK_SLOT = 96

;; <DiskBoot::BootDevice> for the external drive.
EXTERNAL_DRIVE = 224

.endscope

;; The mini-assembler's internals: the operand's format, the search for the opcode, the branch offsets, and storing the
;; instruction.
.scope LineAssembler

;; The format position after which the operand's number comes.
OPERAND_POSITION = 3

;; What <LineAssembler::Parse> takes from a letter shifted left: it leaves the letter's code, counted from "?" as the
;; Monitor's mnemonics count it, in bits 1-5, below bits 6 and 7 set.
LETTER_OFFSET = 190

.endscope

;; Port 4's memory expansion card as a disk, for `BASIC`, ProDOS, SmartPort and DOS 3.3: the first bank has its entries,
;; $C400-$C4FF, and the second bank does the work.
.scope MemoryCard

;; There is no such call.
BAD_CALL = 1

;; The number after ProDOS's commands, for DOS's sectors.
DOS_SECTOR = 4

;; The number after it, for the card's test.
TEST_CARD = 5

;; There is no such unit.
BAD_UNIT = 17

;; What a call of ProDOS's commands, 0 to 3, is numbered from.
FIRST_PRODOS_CALL = 20

;; The page of the port.
PORT_PAGE = 196

;; The page of the port where a power-up goes on when the card has no program: the disk drives', port 6, or in the IIc
;; Plus port 5, whose firmware runs its built-in 3.5-inch drive.
NEXT_PAGE = 197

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

;; `BASIC`'s comma columns are 16 apart.
COMMA_COLUMN = 16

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

.endscope

;; Running a program one instruction at a time, as the first Apple II's Monitor does.
.scope Stepper

;; The column that the registers show from.
REGISTERS_COLUMN = 39

.endscope

.scope MemoryCard continued

;; The pointer with which a power-up looks for a port to start from (2 bytes).
StartPointer = $00

.endscope

;; ProDOS's and SmartPort's way of a call: a program calls ProDOS's entry with the command in <SmartPort::Command> and
;; the bytes after it, and SmartPort's, 3 bytes on, with the command and the address of its parameters after the jsr.
.scope SmartPort

;; The pointer with which a power-up looks for a port to start from.
;; See: <SlotPointer>
StartPointer = $00

.endscope


;; Inherit: <Monitor:LOC1>
LOC1 = $01

.scope DiskBoot continued

;; What <DiskBoot::ReadSector> counts down from 0 (256) before it gives up: each 255 nibbles that pass, and each time it
;; starts to look for a field.
Retries = $03

.endscope


;; Inherit: <Monitor:CV>
CV = $25

.scope DiskBoot continued

;; The pointer to the page the sector goes to, low byte first (2 bytes).
BufferPointer = $26

;; The disk port's slot times 16, $60: added to the switches' addresses to reach the port's.
;; Also: SLOTZ (IICREF84)
SlotTimes16 = $2B

.endscope

.scope Stepper continued

;; The low byte of the command line's return address while the program's instruction runs, so that it sees the program's
;; stack. The same byte is <HorizontalLineEnd>.
;; Also: RTNL (A2RM78, A2RM79)
ReturnAddress = $2C

;; The high byte of the address at <Stepper::ReturnAddress>. The same byte is <VerticalLineEnd>.
;; Also: RTNH (A2RM78, A2RM79)
ReturnAddressHigh = $2D

.endscope

.scope LineAssembler continued

;; The operand's length in bytes, 0 to 2, as <LineAssembler::ParseOperand> reads it. <SavedOutputY>'s byte.
OperandBytes = $35

.endscope

.scope DiskBoot continued

;; Scratch: the nibble being tested, the odd bits of a 4-and-4 pair, or a count.
;; Also: BOOTTMP (IICREF84)
Scratch = $3C

.endscope

.scope Stepper continued

;; The nine bytes, from <Address1>, where one of the program's instructions runs: the instruction, padded with nops,
;; then <Stepper::Trailer>'s jumps to <Stepper::FellThrough> and <Stepper::TakenBranch>.
;; Also: XQT (A2RM78, A2RM79)
RunArea = $3C

.endscope

.scope DiskBoot continued

;; The sector <DiskBoot::ReadSector> looks for.
Sector = $3D

.endscope

.scope LineAssembler continued

;; The opcode being tried, and with <Address2> after it the instruction as assembled. It is <Address1High>'s byte.
Opcode = $3D

.endscope

.scope LineAssembler continued
.scope Parse

;; The mnemonic's letters left to parse.
LettersLeft = $3D

.endscope
.endscope

.scope DiskBoot continued

;; The byte of the address field just read: at its end, the track.
FoundTrack = $40

;; The track <DiskBoot::ReadSector> looks for.
Track = $41

.endscope

.scope MemoryCard continued

;; ProDOS's command, or SmartPort's.
Command = $42

.endscope

.scope SmartPort continued

;; ProDOS's command: 0 for status, 1 to read a block, 2 to write one, 3 to format.
Command = $42

.endscope

.scope MemoryCard continued

;; ProDOS's unit: bit 7 is set for the second drive.
Unit = $43

.endscope

.scope SmartPort continued

;; ProDOS's unit: the port in bits 4-6, and bit 7 set for the second drive.
Unit = $43

.endscope

.scope LineAssembler continued

;; The operand's format as it is built: <LineAssembler::ParseOperand>'s match bits, one for each format position, which
;; <LineAssembler::CheckFormat> combines with <LineAssembler::OperandBytes>. <Address5>'s byte.
Format = $44

.endscope

.scope MemoryCard continued
.scope SmartPortCall

;; The unit in the parameters.
ListUnit = $44

.endscope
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

;; The address of ProDOS's buffer.
Buffer = $44

;; ProDOS's block.
Block = $46

.endscope

.scope MemoryCard continued

;; DOS's pointer to the parameters of its sector reader and writer, RWTS.
DosParameters = $48

.endscope

.scope MemoryCard continued
.scope SmartPortCall continued

;; The pointer to the byte before the command after the jsr.
InlinePointer = $4A

.endscope
.endscope

.scope DiskBoot continued

;; X for the boot sector, which programs take as the slot times 16: <DISK_SLOT> for the built-in drive and
;; <EXTERNAL_DRIVE> for the external one. The firmware's own switches are always at <DiskBoot::SlotTimes16>.
;; Also: BOOTDEV (IICREF84)
BootDevice = $4F

.endscope


;; The 6502's stack page. While the auxiliary one is in, its first byte has main's stack pointer, by the IIe's
;; convention.
MainStackPointer = $0100

;; Where <HandleInterrupt> keeps the auxiliary stack's pointer, in that page, while it runs on main's.
AuxStackPointer = $0101

.scope DiskBoot continued

;; <DiskBoot::NibbleValues> indexed by the nibble itself.
ReadTranslate = $02D6

;; 86 values, each the low bit pairs of three bytes, $0300-$0355.
;; Also: NBUF1 (IICREF84)
LowBits = $0300

.endscope

.scope SmartPort continued

;; The code that the second bank copies here to start from a disk: reads block 0 of the drive in port X and runs it.
BootBlockCode = $0300

;; The part of <SmartPort::BootBlockCode> that reads the block.
RetryBlockCode = $0320

;; The text that there is no disk, in the second bank's code at $0300.
NoDiskText = $033F

.endscope

.scope DiskBoot continued

;; The six-bit value of each nibble from $96, stored from here and indexed by the nibble less $80.
;; Also: DNIBL (IICREF84)
NibbleValues = $0356

.endscope

.scope Serial continued

;; The port's mode: <MODE_COMMAND> and <MODE_TERMINAL>.
;; Also: SERMODE (IICREF84)
Mode = $03B8

.endscope


;; The address <JumpMainAux> jumps to.
TransferAddress = $03ED

.scope Serial continued

;; The serial chip's status when the interrupt handler last looked at the port.
;; Also: ASTAT (IICREF84)
InterruptStatus = $0438

.endscope


;; The language card's state, which <SwitchRomIn> saves for <RestoreLanguageCard>: what to add to
;; <LanguageCardRomWriteBank2>'s address for the switch that brings it back. <Mouse::SetMouse> uses it as scratch.
;; Also: ROMSTATE (IICREF84), MOUTEMP (IICREF84)
LanguageCardState = $0478

.scope Mouse continued

;; The low byte of the lower bound that <Mouse::SetBounds> is given.
;; Also: MINL (IICREF84)
NewMinimum = $0478

.endscope

.scope SmartPort continued

;; The second bank's result: the error.
ReturnedError = $0478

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

.scope Serial continued

;; The characters of a printer's line, or 0 for a port that sends no Return or blanks of its own.
;; Also: PWDTH (IICREF84)
LineWidth = $04B8

.endscope


;; The control character <PerformControl> looks up.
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

;; The second bank's result: what goes into X, with SmartPort's calls the low byte of a count.
ReturnedX = $04F8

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

.scope Serial continued

;; What the port does with characters: <FLAG_ECHO>, <FLAG_LINE_FEED> and <FLAG_COMMUNICATIONS>.
;; Also: FLAGS (IICREF84)
Flags = $06B8

.endscope


;; The bits of the serial chip's register that a command keeps.
;; Also: TEMP (IICREF84)
KeptBits = $06F8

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

.scope DiskBoot continued

;; Where the message that the disk does not start goes on the text screen: line 23, from the 12th column.
;; Also: BOOTSCRN (IICREF84)
MessageLine = $07DB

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

.scope DiskBoot continued

;; Where the boot sector goes; its first byte is the number of sectors to read.
BootSector = $0800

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

.scope MemoryCard continued

;; DOS's RWTS after its first two instructions, which <MemoryCard::DosEntry> has performed.
DosContinue = $BD04

.endscope

.scope Serial continued

;; The chip's data register.
;; Also: SDATA (IICREF84)
ChipData = $BFF8

;; The chip's status register. Reading it ends the chip's interrupt, and writing it resets the chip.
;; Also: SSTAT (IICREF84)
ChipStatus = $BFF9

;; The chip's command register: parity, echo, the transmitter, the receiver's interrupt and DTR.
;; Also: SCOMD (IICREF84)
ChipCommand = $BFFA

;; The chip's control register: stop bits, bits of a character, clock and speed.
;; Also: SCNTL (IICREF84)
ChipControl = $BFFB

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

;; Port 1's page: the entries at the addresses that programs know.
;;
;; `PR#1` and `IN#1` call the page's first byte, and the hook then goes to <Port1::InputEntry> or <Port1::OutputEntry>.
;; Their sec and clc, with the two bytes after them, tell programs of Pascal's entries.
.scope Port1

;; `PR#1`'s and `IN#1`'s entry: V, set by bit on an rts, says that it is the first call.
;;
;; At $C100.
;; In: A = the character to print, or the one under the cursor
;; Also: SERSLOT (IICREF84)
FirstEntry = $C100

.endscope

;; Where the first ROM bank's firmware goes in the second bank, by ROM_VERSION where the places differ.
;;
;; From the second ROM on the IIc has two banks of 16K, and any access to <RomBankToggle> swaps them for the whole of
;; $C100-$FFFF. The addresses here are the second bank's: only code that has just swapped the banks can jump to them.
.scope SecondBank

;; Handles an interrupt of the mouse, then of the serial ports: the first ROM's `Mouse::HandleInterrupt` and
;; `Serial::HandleInterrupt`.
HandleInterrupt = $C100

.endscope

.scope Port1 continued

;; `BASIC`'s input entry. The port has no input for `BASIC` unless its settings make it a communications port.
;;
;; At $C105.
;; In: A = the character under the cursor
InputEntry = $C105

;; `BASIC`'s output entry.
;;
;; At $C107.
;; In: A = the character to print
;; Keeps: A, X, Y
OutputEntry = $C107

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status.
;;
;; At $C10B.
PascalTable = $C10B

;; Goes on for `BASIC` with X = port 1.
;; Also: ENTR1 (IICREF84)
Enter = $C111

.endscope

.scope Serial continued

;; `BASIC`'s output, and the end of an input call for a port that has no input.
;;
;; It first moves the printer to the column where `BASIC`'s <CursorColumn> has gone by a tab: it sends blanks until it
;; is there, and a Return when the line is full. After the character it sets <CursorColumn> so that `BASIC`'s
;; commas and tabs work: near the line's end it is near the window's right edge, and otherwise 0; with the echo on it
;; leaves it alone. With <Serial::LineWidth> 0 it does none of this.
;; In: A = the port's <Serial::Flags>, X = the port, carry = set for input, and on the stack the character, Y and X
;; Out: Y = as it was pushed, and A and X too, but for the later ROMs' input, which ends in `TypeNames`
;; Also: SERPORT (IICREF84)
PrintForBasic = $C117

.endscope

.scope Serial continued
.scope PrintForBasic

;; Puts the echo flag in the carry and the character, which the first ply takes from the stack, in Y.
;; Also: SERISOUT (IICREF84)
Print = $C11C

;; A column behind the printer's: 0-16 is a comma's or a tab's from a cursor that was kept near 0, so the printer's
;; last multiple of 16 is added, with the low bits that both columns have.
;; Also: CHOK (IICREF84)
CompareColumns = $C130

;; Also: FIXCH (IICREF84)
SetColumn = $C140

;; With the echo, a column past the window goes back to its left edge.
;; Also: SERVID (IICREF84)
CheckWindow = $C144

;; Sends a blank or a Return until the printer is at <CursorColumn> or past it. The character's bit 7 goes into
;; each.
;; Also: PRNT (IICREF84)
MoveToColumn = $C14A

;; The printer's line is full.
;; Also: TOOFAR (IICREF84)
EndLine = $C15C

;; Shifts the bit 7 of the character in Y into the one in A, and sends that.
;; Also: TAB (IICREF84)
SendWithBit7 = $C15E

;; Sends the character, then sets <CursorColumn>.
;; Also: PRNOW (IICREF84)
SendCharacter = $C166

;; Also: SETCH (IICREF84)
StartOfWindow = $C182

;; Also: DONE (IICREF84)
Done = $C186

.endscope
.endscope

.scope Serial continued

;; The return of <Serial::PrintForBasic>, and of <Serial::Send> after a character that belonged to a command.
;; Also: SOCMD (IICREF84)
SendDone = $C189

;; Sends a character, unless it belongs to a command (<Serial::TakeCommand>).
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT (IICREF84)
Send = $C18A

;; Sends a character, and shows it on the screen when the port's echo is on. An XON does not show.
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT2 (IICREF84)
SendAndEcho = $C18F

;; Waits until the serial chip can take a character and the other end is ready, and sends it (`Serial::SendToChip`).
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT3 (IICREF84)
SendDirect = $C19B

.endscope

.scope Port1 continued

;; Pascal's entry that starts the port, with its settings but without its flags: no echo, no line feeds, and no
;; terminal mode.
;;
;; <Pascal10::Initialize> comes here too.
;; In: X = the port
;; Out: X = 0
;; Keeps: A, Y
;; Also: P1INIT (IICREF84), PLINIT (IICREF84)
PascalInitialize = $C19E

;; Pascal's entry that waits for a character. The IIc Plus's keeps Y, the ones before only when a character is there at
;; once.
;; In: X = the port
;; Out: A = the character, X = 0
;; Entry:
;;   NoError = pulls A and Y, and returns X = 0
;; Also: P1READ (IICREF84), PLREAD (IICREF84)
PascalRead = $C1A8

.endscope

.scope Port1 continued
.scope PascalRead

;; Pulls A and Y, and returns X = 0, for no error.
;; Keeps: carry
NoError = $C1AF

.endscope
.endscope

.scope Port1 continued

;; Pascal's entry that sends a character.
;; In: A = the character, X = the port
;; Out: X = 0
;; Keeps: A, Y
;; Also: P1WRITE (IICREF84), PLWRITE (IICREF84)
PascalWrite = $C1B4

;; Pascal's entry that says whether the port can send, or has a character, for both ports.
;;
;; It is only ready to send while the other end is ready too. A character that waits is not reported while the other end
;; is not ready either.
;; In: A = 0 to send, 1 to receive, X = the port
;; Out: carry = set for yes, X = 0, or <PASCAL_BAD_STATUS> for another A
;; Keeps: A, Y
;; Also: P1STATUS (IICREF84), PLSTATUS (IICREF84)
PascalStatus = $C1BB

;; What the memory card's page shows when the card has no program to start (<MemoryCard::Start>).
MemoryCardMessage = $C1DB

.endscope

;; Port 2's page: the entries at the addresses that programs know, as in `Port1`.
.scope Port2

;; `PR#2`'s and `IN#2`'s entry: V set says that it is the first call.
;;
;; At $C200.
;; In: A = the character to print, or the one under the cursor
;; Also: COMSLOT (IICREF84)
FirstEntry = $C200

;; `BASIC`'s input entry.
;;
;; At $C205.
;; It keeps Y, and X too, but for the later ROMs' with a port that is not set for communications.
;; In: A = the character under the cursor
;; Out: A = the character read
;; Also: SIN (IICREF84)
InputEntry = $C205

;; `BASIC`'s output entry.
;;
;; At $C207.
;; In: A = the character to print
;; Keeps: A, X, Y
;; Also: SOUT (IICREF84)
OutputEntry = $C207

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status.
;;
;; At $C20B.
PascalTable = $C20B

;; Pascal's entry that starts the port: <Port1::PascalInitialize>.
;; Also: P2INIT (IICREF84)
PascalInitialize = $C211

;; Pascal's entry that waits for a character: <Port1::PascalRead>.
;; Also: P2READ (IICREF84)
PascalRead = $C213

;; Pascal's entry that sends a character: <Port1::PascalWrite>.
;; Also: P2WRITE (IICREF84)
PascalWrite = $C215

;; Pascal's entry that says whether a port can send, or has a character: <Port1::PascalStatus>.
;; Also: P2STATUS (IICREF84)
PascalStatus = $C217

;; Goes on for `BASIC` with X = port 2.
;; Also: ENTR (IICREF84)
Enter = $C219

.endscope

.scope Serial continued

;; A call from `BASIC`: at the first one it loads the port's settings and points the hook at the input or the output
;; entry, then prints or reads.
;;
;; `IN#` after `PR#` for the same port finds both hooks in the port's page, and leaves the settings as they are.
;; In: X = the port, overflow = set for the first call, carry = set for input, and X pushed
;; Also: SETUP (IICREF84)
Call = $C21C

;; Y for each port's chip, indexed by the port: $A0 for port 1's and $B0 for port 2's.
;; Also: DEVNO (IICREF84)
ChipIndex = $C22B

.endscope

.scope Serial continued
.scope Call

;; Also: SUDODEF (IICREF84)
Load = $C22F

;; The input hook is $Cn00 when `IN#` made this call.
;; Also: SUNODEF (IICREF84)
SetHook = $C232

;; Also: SUOUT (IICREF84)
Output = $C240

;; Input is for a communications port only.
;; Also: SUDONE (IICREF84)
Choose = $C245

;; Also: COMOUT (IICREF84)
Print = $C24C

.endscope
.endscope

.scope SecondBank continued

;; Sends a character to a port's chip once it can take it, and a line feed after a Return.
SendToChip = $C24F

.endscope

.scope Serial continued
.scope Call continued

;; Also: COMMPORT (IICREF84)
Communications = $C24F

.endscope
.endscope

.scope Serial continued

;; A key that is no command: in terminal mode it goes to the port, and otherwise it is `BASIC`'s.
;; In: A = the key, X = the port
;; Also: NOESC (IICREF84)
TakeKey = $C254

;; Blinks the cursor, and looks for a key while the port has no character. A key can belong to a command
;; (<Serial::TakeCommand>).
;; In: X = the port, and on the stack the character under the cursor, Y and X
;; Entry:
;;   Return = returns A to `BASIC`, with Y and X from the stack
;; Also: TESTKBD (IICREF84)
CheckKeyboard = $C25E

.endscope

.scope Serial continued
.scope CheckKeyboard

;; A Control-X, for which `BASIC` cancels its line.
;; Also: EXITX (IICREF84)
Cancel = $C273

;; Returns A to `BASIC`, with Y and X from the stack.
;; Also: EXIT1 (IICREF84)
Return = $C275

.endscope
.endscope

.scope Serial continued

;; A Control-R from the port: ends terminal mode.
;; In: X = the port
;; Also: GOREMOTE (IICREF84)
EndTerminalMode = $C278

;; A Control-T from the port: starts terminal mode, or with the carry clear ends it.
;; In: X = the port, carry = set to start it
;; Also: GOTERM (IICREF84)
StartTerminalMode = $C279

;; Reads a character for `BASIC` from the port, or from the keyboard when a key comes first. In terminal mode it stays
;; here: what comes from the port goes to the screen, and keys go to the port, until a command ends it.
;;
;; Characters from the port get bit 7, and XONs, $FF and line feeds are left out. Control-R and Control-T from the port
;; end and start terminal mode. With no <Serial::CommandCharacter> they all come as they are, but the later ROMs' second
;; bank leaves out the line feeds first, unless a command turned that off, and with XON and XOFF turned on those too.
;; In: X = the port, and on the stack Y and X
;; Out: A = the character or key, X, Y = as they were pushed
;; Entry:
;;   CheckPort = goes on with A = the character under the cursor
;; Also: TERM1 (IICREF84)
Read = $C27C

.endscope

.scope Serial continued
.scope Read

;; Looks for a character, with the one under the cursor in A.
;; Also: SERIN (IICREF84)
CheckPort = $C27F

.endscope
.endscope

.scope SecondBank continued

;; Reads the status of a port's chip.
ReadStatus = $C2AC

.endscope

.scope Serial continued
.scope Read continued

;; Also: SINOMOD (IICREF84)
Take = $C2AC

.endscope
.endscope

.scope Serial continued

;; Loads a port's settings from auxiliary memory, where <PortDefaults> goes at power-up and a program can change them:
;; the serial chip's control and command registers, the port's flags, and its line's width.
;;
;; It first copies the interrupt vector to the language card (<CopyInterruptVector>). It sets the command character:
;; Control-I, or Control-A for a communications port, whose value is the flag's.
;; In: X = the port
;; Keeps: X
;; Also: DEFAULT (IICREF84)
LoadSettings = $C2B6

.endscope

.scope Serial continued
.scope LoadSettings

;; Pushes the port's four settings, from the last: 7 to 4, or 3 to 0.
;; Also: DEFLOOP (IICREF84)
Next = $C2BC

.endscope
.endscope

.scope SecondBank continued

;; Takes a character that came from a port.
Receive = $C2C3

.endscope

.scope Serial continued
.scope LoadSettings continued

;; Also: DEFFF (IICREF84)
Store = $C2C7

;; Also: DEFCOM (IICREF84)
SetCommandCharacter = $C2DF

.endscope
.endscope

.scope Serial continued

;; The index of each port's last setting.
;; Also: DEFIDX (IICREF84)
LastSetting = $C2EA

.endscope


;; The Monitor's <Monitor:Delay> on the IIc Plus: has the second ROM bank count, at the speed of the other models.
;;
;; At $C2EE. The Monitor's code at `$FCAC` swaps the banks, and the second bank's goes on from there and comes back.
;; In: A = the delay
;; Out: A = 0
;; Keeps: X, Y
DelayAtNormalSpeed = $C2EE

.scope SecondBank continued

;; Takes the next character out of a buffer.
TakeFromBuffer = $C2F7

.endscope

;; Port 3's page: the entries at the addresses that programs know.
.scope Port3

;; `PR#3`'s entry: turns the video firmware on in 80 columns, clears the screen and prints the character.
;;
;; At $C300.
;; In: A = the character to print
;; Also: C3ENTRY (IICREF84)
FirstEntry = $C300

;; `BASIC`'s input entry. Its sec, and <Port3::OutputEntry>'s clc, tell programs of Pascal's entries.
;;
;; At $C305.
;; In: A = the character under the cursor, Y = <CursorColumn>
;; Out: A = the key
;; Also: C3KEYIN (IICREF84)
InputEntry = $C305

;; `BASIC`'s output entry.
;;
;; At $C307.
;; In: A = the character to print
;; Also: C3COUT1 (IICREF84)
OutputEntry = $C307

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status.
;;
;; At $C30B.
PascalTable = $C30B

;; Copies memory between main and auxiliary RAM (<CopyMainAux>), as on the IIe.
;;
;; At $C311.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after the last, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
AuxMove = $C311

;; Jumps to <TransferAddress> in main or auxiliary memory (<JumpMainAux>), as on the IIe.
;;
;; At $C314.
;; In: carry = set to run in auxiliary memory, clear for main, overflow = set for the auxiliary zero page and stack,
;;     clear for main's
AuxTransfer = $C314

;; Turns the firmware on in 80 columns and clears the screen, then prints.
;;
;; The stack has Y, X and the character.
;; Also: BASICINIT (IICREF84)
Start = $C317

;; Prints or reads, by the carry: the Monitor's screen and keyboard routines do it for 40 or 80 columns.
;; In: carry = set to read a key, clear to print A
;; Also: BASICENT (IICREF84)
PrintOrRead = $C324

;; Prints A.
;; Also: BPRINT (IICREF84)
Output = $C326

;; Reads a key.
;; Also: BINPUT (IICREF84)
Input = $C329

;; Pascal's entry that starts the screen: <Pascal::Initialize>.
;; Also: JPINIT (IICREF84)
PascalInitialize = $C32C

;; Pascal's entry that reads a key: <Pascal::Read>.
;; Also: JPREAD (IICREF84)
PascalRead = $C32F

;; Pascal's entry that writes a character: <Pascal::Write>.
;; Also: JPWRITE (IICREF84)
PascalWrite = $C332

;; Pascal's entry that says whether the screen can take a character or there is a key: <Pascal::Status>.
;; Also: JPSTAT (IICREF84)
PascalStatus = $C335

.endscope


;; Copies the Monitor from ROM to the language card's RAM, when a program reads that RAM and what it has there is no
;; Monitor of the IIe or IIc, so that the hooks find the routines they need.
;; Keeps: X, Y
;; Also: COPYROM (IICREF84)
CopyMonitorToRam = $C338

.scope CopyMonitorToRam

;; Also: COPYROM2 (IICREF84)
Next = $C348

.endscope

.scope SecondBank continued

;; Copies memory between main and auxiliary RAM.
CopyMainAux = $C34E

.endscope


;; Puts the language card back as <SwitchRomIn> found it, but for writes, which are on afterwards.
;; Keeps: A, X, Y
;; Also: RESETLC (IICREF84)
RestoreLanguageCard = $C354

;; Reads ROM at $D000-$FFFF and writes the language card's RAM, bank 2, and saves the switch that brings the card back.
;; It does not see whether writes were on.
;; Out: LanguageCardState = 0 or 2 for bank 2 and 8 or 10 for bank 1, of which 2 and 10 read RAM
;; Keeps: A, X, Y
;; Entry:
;;   Done = the return, which <CopyMonitorToRam> shares
;; Also: SETROM (IICREF84)
SwitchRomIn = $C360

.scope SwitchRomIn

;; Also: NOT1 (IICREF84)
TestRam = $C36A

;; Also: NOREAD (IICREF84)
SwitchRom = $C371

;; Also: ROMOK (IICREF84)
Done = $C37B

.endscope


;; Reads a byte of the screen holes' first eight in auxiliary memory, $0478-$047F, where the ports' settings are.
;; In: Y = the byte, 0-7
;; Out: A = the byte
;; Keeps: X, Y
;; Also: GETALT (IICREF84)
ReadAuxiliaryHole = $C37C

.scope ReadAuxiliaryHole

;; Also: GETALT1 (IICREF84)
RestoreStore80 = $C393

.endscope

.scope SecondBank continued

;; Jumps to an address in main or auxiliary memory.
JumpMainAux = $C397

.endscope

.scope ReadAuxiliaryHole continued

;; Also: GETALT2 (IICREF84)
Done = $C398

.endscope


;; Makes the character in A normal and a lowercase letter a capital.
;; In: A = the character
;; Out: A = the character
;; Keeps: X, Y
;; Entry:
;;   Letter = for a character that is normal already
;; Also: UPSHIFT0 (IICREF84)
MakeUppercase = $C399

.scope MakeUppercase

;; For a character that is normal already.
;; In: A = the character
;; Also: UPSHIFT (IICREF84)
Letter = $C39B

;; Also: X_UPSHIFT (IICREF84)
Done = $C3A5

.endscope


;; Prints the character in A as one typed, then turns escapes off again (<EndEscapes>): of its control
;; characters only Return, line feed, backspace and the bell are performed (<MODE_NO_ESCAPES>).
;; In: A = the character
;; Also: GETCOUT (IICREF84)
EchoCharacter = $C3A6

;; Stores the character in A at the cursor, whatever <InverseMask> says.
;; In: A = the character
;; Out: Y = the cursor's column
;; Keeps: X
;; Also: STORY (IICREF84)
StoreAtCursorDirect = $C3B3

;; Stores the character in A at the cursor, in inverse when <InverseMask> has bit 7 clear.
;; In: A = the character
;; Out: Y = the cursor's column
;; Keeps: X
;; Also: STORCH (IICREF84)
StoreAtCursor = $C3B8

;; Stores the character in A in column Y of the cursor's line, in 40 or 80 columns.
;;
;; $40-$5F are MouseText in the alternate character set. With that set and <MODE_MOUSETEXT_OFF>, they go to the screen
;; as $00-$1F, the inverse capitals.
;; In: A = the character, Y = the column
;; Keeps: X, Y
;; Also: STORE (IICREF84)
StoreInColumn = $C3C1

.scope StoreInColumn

;; Also: STORE1 (IICREF84)
Store = $C3DB

;; Also: STORE2 (IICREF84)
HalveColumn = $C3EE

;; Also: STORE3 (IICREF84)
Store80 = $C3F2

;; Also: STORE4 (IICREF84)
Done80 = $C3F7

;; Also: STORE5 (IICREF84)
Store40 = $C3F9

.endscope

.scope MemoryCard continued

;; Port 4's entry, which `PR#4` and a power-up run.
;;
;; At $C400. Bytes $C401, $C403, $C405 and $C407 are $20, $00, $03 and $00, by which programs know a SmartPort.
FirstEntry = $C400

;; Tests the memory card: copies a test program to $2000, in the second bank, and runs it.
;;
;; At $C40A.
Test = $C40A

;; Starts the program on the card, if it has one. If not, a power-up goes on with a disk's start
;; (<MemoryCard::NEXT_PAGE>), and otherwise it shows <Port1::MemoryCardMessage> and goes to `BASIC`.
;;
;; `IN#4` while DOS 3.3 is in memory does not come back from <MemoryCard::ReadBootBlock>, which makes DOS use the card
;; (<MemoryCard::DosEntry>).
Start = $C40E

;; Goes to <Mouse::SetMouse>. Nothing in the ROM calls it.
ToSetMouse = $C44B

;; ProDOS's entry.
;;
;; At $C44E, the offset in <MemoryCard::DriverOffset>.
ProDosEntry = $C44E

;; SmartPort's entry, 3 bytes after ProDOS's: after the jsr come the command and the address of its parameters.
SmartPortEntry = $C451

;; ProDOS's call, with its command in <MemoryCard::Command> and after that the unit, the buffer and the block. The card
;; is the port's first drive, and there is no second.
;; Out: carry = set for an error, A = the error or 0
;; Entry:
;;   CheckCommand = the same with the command in Y, and A the error for a wrong one
ProDosCall = $C454

.endscope

.scope MemoryCard continued
.scope ProDosCall

;; The same with the command in Y.
;; In: A = the error when the command is over 3
CheckCommand = $C45E

.endscope
.endscope

.scope MemoryCard continued

;; Performs a call that is numbered from <MemoryCard::FIRST_PRODOS_CALL>, and leaves <MemoryCard::Command> and the 9
;; bytes after it as they were.
;; In: Y = the call: ProDOS's command, <MemoryCard::DOS_SECTOR> or <MemoryCard::TEST_CARD>
;; Out: carry = set for an error, A = the error or 0
Perform = $C462

;; Has the second bank make the call, and puts the bytes at <MemoryCard::Command> back from the stack.
;; In: A = the call
;; Out: carry = set for an error, A = the error or 0, X and Y = the results
;; Entry:
;;   Restore = only puts the bytes back, for the error in <MemoryCard::ReturnedError>
PerformCall = $C46E

.endscope

.scope MemoryCard continued
.scope PerformCall

;; Only puts the bytes back.
Restore = $C471

.endscope
.endscope

.scope MemoryCard continued

;; Sets the carry for an error, and zero for none.
;; In: A = the error or 0
Finish = $C484

;; Ends <MemoryCard::SmartPortCall> with <MemoryCard::BAD_CALL>.
BadCall = $C489

;; Ends <MemoryCard::SmartPortCall> with <MemoryCard::BAD_UNIT>.
;; Entry:
;;   Store = ends it with the error in A
BadUnit = $C48D

.endscope

.scope MemoryCard continued
.scope BadUnit

;; Ends it with the error in A, which is not 0.
Store = $C48F

.endscope
.endscope

.scope MemoryCard continued

;; SmartPort's call.
;;
;; The parameters that the call's list has go to <MemoryCard::Command> + 1 up: how many there are, the unit, and what
;; the command takes. The unit is 0, for the port itself, or 1.
;; Out: carry = set for an error, A = the error or 0, X and Y = the results
SmartPortCall = $C494

;; DOS 3.3's sector reader and writer, for a disk in port 4: the second bank makes DOS's $BD00 jump here.
;;
;; At $C4D1.
;; In: Y/A = the address of DOS's parameters
;; Out: carry = set for an error, which the parameters have too
DosEntry = $C4D1

;; What programs read of a SmartPort's page, from $C4FB: the kind, a memory card; the blocks, 0 as only a status call
;; tells them; and ProDOS's byte for the drive: one drive, and status, reading, writing and formatting.
PageData = $C4FB

;; The offset of <MemoryCard::ProDosEntry> in the page.
DriverOffset = $C4FF

.endscope

.scope SmartPort continued

;; Port 5's entry, which `PR#5` and a power-up run.
;;
;; At $C500. Bytes $C501, $C503, $C505 and $C507 are $20, $00, $03 and $00, by which programs know a SmartPort.
FirstEntry = $C500

;; ProDOS's entry, with its call in <SmartPort::Command>, <SmartPort::Unit>, <SmartPort::Buffer> and
;; <SmartPort::Block>.
;;
;; At $C50A, the offset in <SmartPort::DriverOffset>.
;; Out: carry = set for an error, A = the error or 0
ProDosEntry = $C50A

;; SmartPort's entry: after the jsr come the command and the address of its parameters.
;;
;; At $C50D.
;; Out: carry = set for an error, A = the error or 0
Call = $C50D

.endscope

.scope SmartPort continued
.scope Call

;; Calls for port 5 or, from <SmartPort::DiskCall>, for port 6, with the ROM read in place of the language card's
;; RAM, and then brings that back.
;; In: A = the port's page, carry = set for ProDOS's call
ForPage = $C510

.endscope
.endscope

.scope SmartPort continued

;; Starts from the first drive that has a disk to start from, and goes on to the 5.25-inch drive at power-up when there
;; is none.
;;
;; The second bank's code tries the drives (`SmartPort::Start`), and only returns when none starts.
;; In: carry = set
StartFromDisk = $C53F

;; Has the second bank show that there is no disk to start from: "returns" to its $FC00 (`ShowNoDisk`), which puts
;; the text at <SmartPort::NoDiskText> and the cursor on the last line, resets the hooks and returns to
;; <SmartPort::ShowText>.
GiveUp = $C54D

;; Shows the text that the second bank has put in memory, and starts `BASIC`.
;;
;; The second bank returns here, with an X of 0 pushed.
ShowText = $C556

;; Calls the second bank for the 5.25-inch drive, as <SmartPort::Call::ForPage> with port 6.
;; In: carry = set for ProDOS's call
DiskCall = $C567

;; What <DiskBoot::StartDrive> copies to <SmartPort::Command> to find out if there is a 5.25-inch drive: command $FF,
;; which only this firmware has, unit $60, the buffer at <DiskBoot::BootSector> and block 0.
FindDriveCommand = $C56C

;; Clears the screen, and spoils the memory as at power-up: nothing in this bank calls it.
ClearScreenAndMemory = $C572

;; Resets the drives: <SmartPort::CallOtherBank> with the carry clear.
ResetDrives = $C579

;; Calls from one ROM bank a routine of the other. The code is at the same address in both, but for the jsr: the bank
;; that runs after the first switch is the other one, and its jsr is the one that counts.
;;
;; Called here, it runs the second bank's `SmartPort::StartOrReset`: carry set to start from a drive, clear to reset
;; them. The jsr here is what the second bank calls: the start of its code at $0300, which reads a disk's first block.
;; Entry:
;;   Second = the same, for the calls to the drives: the jsr here is the second bank's into its code at $0320
CallOtherBank = $C57A

.endscope

.scope SmartPort continued
.scope CallOtherBank

;; Called here, it runs the second bank's `SmartPort::Perform`, with A = $80 for ProDOS's call and 0 for
;; SmartPort's.
;;
;; The jsr here is what the second bank calls: its code at $0320, to read the block from the port's
;; other drive, whose unit it has set.
Second = $C584

.endscope
.endscope

.scope DiskBoot continued

;; Builds <DiskBoot::NibbleValues>, the table that turns a nibble back into its six bits, and sets the buffer's page.
;;
;; It tries each byte from $83 to $FF and gives the next number, from 0, to each that is a valid nibble: one with two
;; adjacent 1 bits and at most one pair of adjacent 0 bits, below bit 7.
;; Out: Y = $7F, one more than the nibbles that the first <DiskBoot::ReadSector> reads before <DiskBoot::Retries> counts
;; down
;; Also: MAKTBL (IICREF84)
MakeReadTranslate = $C58E

.endscope

.scope DiskBoot continued
.scope MakeReadTranslate

;; Also: TBLLOOP (IICREF84)
NextNibble = $C592

;; Shifts out the marks of adjacent 0 bits, and rejects the nibble at a second one.
;; Also: TBLLOOP2 (IICREF84)
CountPairs = $C5A0

;; Also: NOPATRN (IICREF84)
NotValid = $C5AA

.endscope
.endscope


;; Takes the next character of the input line, made uppercase.
;;
;; At $C5B4.
;; In: Y = its position in <InputBuffer>
;; Out: A = the character, Y = the next position
;; Keeps: X
NextInputCharacter = $C5B4

;; The computer's name, which the Monitor shows at power-up.
;;
;; At $C5BB.
TitleText = $C5BB

;; Disassembles the instruction at <ProgramCounter>/<ProgramCounterHigh> and moves them past it.
;; Keeps: nothing
ListInstruction = $C5C6

;; The mouse for `BASIC`: `PR#` and printing a character with the code 0 or 1 turns it off or on, and `IN#` gives
;; INPUT its position and button.
;;
;; The first read after `IN#` comes as a character to print. The routine knows it by the hook, whose low byte, 0, it
;; then passes to <ReadMouseLine> as the column.
;; In: carry = set to read, clear to print, A = the character to print or the one under the cursor, Y = <CursorColumn>
;;   to read
;; Out: A = a Return, X = its place in <InputBuffer>, when it reads
;; Keeps: Y
;; Also: XMBASIC (IICREF84)
MouseBasic = $C5D1

.scope MouseBasic

;; Prints: Control-@ turns the mouse off and Control-A on, and other characters do nothing.
;; Also: XMBOUT (IICREF84)
Print = $C5DE

;; Also: MBBAD (IICREF84)
Done = $C5EC

.endscope


;; Puts the mouse's position into <InputBuffer>, in the second ROM bank, and returns it as a line `BASIC` has read.
;; In: A = the character under the cursor, Y = <CursorColumn>, and Y pushed
;; Out: A = a Return, X = its place in <InputBuffer>, Y = as it was pushed
;; Also: BASICIN (IICREF84)
ReadMouseLine = $C5F0

;; Resets the drives on the disk port, for a reset: <SmartPort::ResetDrives>.
;;
;; At $C5F8.
ResetSmartPort = $C5F8

.scope SmartPort continued

;; What programs read of a SmartPort's page, from $C5FB: the kind, 0; the blocks, 0 as only a status call tells them;
;; and ProDOS's byte for the drives: removable disks, four drives, and status, reading, writing and formatting.
PageData = $C5FB

;; The offset of <SmartPort::ProDosEntry> in the page; SmartPort's is 3 bytes on.
DriverOffset = $C5FF

.endscope

.scope DiskBoot continued

;; Port 6's entry, which `PR#6` and a power-up run: starts from the built-in drive.
;;
;; At $C600. Bytes $C601, $C603 and $C605 are those by which programs know a disk controller; the instructions are
;; chosen to have them.
;; Entry:
;;   Start = starts from the drive in Y, 0 or 1, with A = the boot sector's X and X = <DISK_SLOT>
Boot = $C600

.endscope

.scope DiskBoot continued
.scope Boot

;; Starts from the drive in Y.
;; In: A = the boot sector's X, X = <DISK_SLOT>, Y = 0 for the built-in drive, 1 for the external one
;; Also: DRV2ENT (IICREF84)
Start = $C60B

;; Takes one step out: the last phase off, the next one down on.
;; Also: SEEKZERO (IICREF84)
Seek = $C61F

.endscope
.endscope

.scope DiskBoot continued

;; Reads sector <DiskBoot::Sector> of track <DiskBoot::Track> into the page at <DiskBoot::BufferPointer>, and the
;; sectors after it while the count in <DiskBoot::BootSector>'s first byte is not reached; then it goes to the boot
;; sector's second byte.
;;
;; The carry, on the stack, is clear while it looks for the sector's address field and set when the data field is next.
;; It gives up when <DiskBoot::Retries> comes to 0 (<DiskBoot::ReadSector::GiveUp>): after about 65,000
;; nibbles without a field, or sooner with fields that it passes over.
;; In: Y = nibbles to go before <DiskBoot::Retries> counts down
;; Also: EXTENT1 (IICREF84)
ReadSector = $C63D

.endscope

.scope DiskBoot continued
.scope ReadSector

;; Looks for the address field.
;; Also: RDADR (IICREF84)
FindAddress = $C63F

;; Another 255 nibbles have passed.
;; Also: RETRY1 (IICREF84)
CountRetry = $C641

;; Looks for the field that the carry says.
;; Also: RDDHDR (IICREF84)
FindField = $C642

;; Gives up: stops the motor, and shows that there is no disk to read, for good on the first ROM. The IIc Plus goes
;; on in `BASIC`, and the ROMs between try port 5 at power-up.
;; Also: FUGIT (IICREF84)
GiveUp = $C648

;; Saves the carry.
;; Also: RDHD0 (IICREF84)
NextField = $C656

;; Waits for a D5, a nibble at a time.
;; Also: RETRY (IICREF84)
NextNibble = $C657

.endscope
.endscope

.scope DiskBoot continued

;; The sector reader's address in the Disk II's ROM, which DOS and ProDOS call: <DiskBoot::ReadSector>.
;;
;; At $C65C.
;; Also: EXTENT (IICREF84)
ReadSectorAgain = $C65C

;; Finds a field's prologue, D5 AA and its mark, and reads the field: <DiskBoot::ReadSector>'s work.
;;
;; The loops on the data latch wait for a nibble, which is complete once its top bit is 1.
;; In: X = <DISK_SLOT>, Y = nibbles to go, and P pushed with the carry for the field
;; Also: RDHD1 (IICREF84)
WaitD5 = $C65E

.endscope

.scope DiskBoot continued
.scope WaitD5

;; Checks for the D5 that starts a prologue.
;; Also: ISMRK1 (IICREF84)
CheckD5 = $C663

;; Waits for the AA after it.
;; Also: RDHD2 (IICREF84)
WaitAA = $C667

;; Waits for the mark that says which field this is.
;; Also: RDHD3 (IICREF84)
WaitMark = $C671

.endscope
.endscope

.scope DiskBoot continued

;; Reads an address field's volume, track and sector, each a byte in two 4-and-4 nibbles, odd bits first, and checks the
;; sector and the track.
;; In: X = <DISK_SLOT>
;; Also: RDSECT (IICREF84)
ReadAddress = $C683

.endscope

.scope DiskBoot continued
.scope ReadAddress

;; Keeps the byte just read, so that the track is left in <DiskBoot::FoundTrack>.
;; Also: RDSEC1 (IICREF84)
NextByte = $C685

;; Also: RDSEC2 (IICREF84)
WaitOdd = $C687

;; Also: RDSEC3 (IICREF84)
WaitEven = $C68F

;; Looks for the address field again unless the result is 0, for which the compare set the carry: the data field is
;; next.
;; Also: BADRD1 (IICREF84)
Check = $C6A2

.endscope
.endscope

.scope DiskBoot continued

;; Reads the data field: <DiskBoot::LOW_BITS_SIZE> nibbles of low bits into <DiskBoot::LowBits>, backwards, then 256 of
;; the bytes' top six bits into the buffer, then a checksum.
;;
;; Each nibble is its value exclusive-ored with the value before, so A runs as the values themselves.
;; In: A = 0, X = <DISK_SLOT>
;; Also: RDATA (IICREF84)
ReadData = $C6A6

.endscope

.scope DiskBoot continued
.scope ReadData

;; Also: RDAT0 (IICREF84)
NextLowBits = $C6A8

;; Also: RDAT1 (IICREF84)
WaitLow = $C6AA

;; Also: RDAT2 (IICREF84)
NextHighBits = $C6BA

;; Also: RDAT3 (IICREF84)
WaitHigh = $C6BC

.endscope
.endscope

.scope SecondBank continued

;; Starts the program on the memory card.
StartMemoryCard = $C6C2

.endscope

.scope DiskBoot continued
.scope ReadData continued

;; The checksum brings the value to 0.
;; Also: RDAT4 (IICREF84)
WaitChecksum = $C6CB

.endscope
.endscope

.scope SecondBank continued

;; The mouse's SETMOUSE.
SetMouse = $C6CF

.endscope

.scope DiskBoot continued
.scope ReadData continued

;; Reads the sector again after a bad checksum, or the next one.
;; Also: BADREAD (IICREF84)
ReadNext = $C6D3

;; Puts each byte's two low bits back: byte n takes them from the values backwards, over and over.
;; Also: DENIBL (IICREF84)
RestartLowBits = $C6D7

;; Also: DENIB1 (IICREF84)
NextByte = $C6D9

.endscope
.endscope

.scope SecondBank continued

;; The mouse's SERVEMOUSE.
ServeMouse = $C6DA

;; The mouse's READMOUSE.
ReadMouse = $C6E5

;; The mouse's CLEARMOUSE.
ClearMouse = $C6F0

;; The mouse's CLAMPMOUSE.
SetBounds = $C6FB

.endscope

.scope Mouse continued

;; The entry of `PR#` and `IN#`.
;;
;; At $Cn00, in its port n's page.
;; In: A = the character to print, or the one under the cursor
;; Also: MBASIC (IICREF84)
FirstEntry = $C700

;; Pascal's four entries, which only answer that there is no such request, as the mouse is no device of Pascal's.
;; Out: X = <PASCAL_BAD_REQUEST>
;; Keeps: A, Y
;; Also: PNULL (IICREF84)
PascalNone = $C702

;; `BASIC`'s input entry. Its sec, and <Mouse::OutputEntry>'s clc, tell programs of Pascal's protocol.
;;
;; At $Cn05, in its port n's page.
;; In: A = the character under the cursor, Y = <CursorColumn>
;; Also: INENT (IICREF84)
InputEntry = $C705

.endscope

.scope SecondBank continued

;; The mouse's HOMEMOUSE.
HomeMouse = $C706

.endscope

.scope Mouse continued

;; `BASIC`'s output entry.
;;
;; At $Cn07, in its port n's page.
;; In: A = the character to print
;; Also: OUTENT (IICREF84)
OutputEntry = $C707

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status; then 0, as
;; there are no optional ones.
;;
;; At $Cn0B, in its port n's page.
PascalTable = $C70B

.endscope

.scope SecondBank continued

;; The mouse's INITMOUSE.
ResetMouse = $C711

.endscope

.scope Mouse continued

;; The offsets in the page of the calls that programs make: SETMOUSE, SERVEMOUSE, READMOUSE, CLEARMOUSE, POSMOUSE,
;; CLAMPMOUSE, HOMEMOUSE and INITMOUSE. The first ROM has two more: one without use and the interrupt handler for a
;; program's own.
;;
;; At $Cn12, in its port n's page. POSMOUSE does nothing here: a program can store the position itself.
Calls = $C712

;; POSMOUSE, which has nothing to do.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Also: NOERROR (IICREF84)
NoError = $C71A

;; SETMOUSE: sets the mouse's mode, and the interrupts it needs.
;; In: A = the mode, 0-15
;; Out: carry = clear, or set for another mode, which changes nothing
;; Also: XSETMOU (IICREF84)
SetMouse = $C71C

;; SERVEMOUSE: tells the program's interrupt handler whether the mouse interrupted; what did is in <Mouse::MouseStatus>.
;; Out: carry = clear for the mouse, set for another interrupt
;; Also: XMTSTINT (IICREF84)
ServeMouse = $C722

;; READMOUSE: brings <Mouse::MouseStatus> up to date with the button and the movement.
;; Out: carry = clear
;; Also: XMREAD (IICREF84)
ReadMouse = $C728

;; CLEARMOUSE: makes the position 0.
;; Out: carry = clear
;; Also: XMCLEAR (IICREF84)
ClearMouse = $C72E

;; CLAMPMOUSE: sets the bounds of one axis, from <Mouse::NewMinimum> and <Mouse::NewMaximum> and their high bytes.
;; In: A = 0 for X, 1 for Y
;; Out: carry = clear
;; Also: XMCLAMP (IICREF84)
SetBounds = $C734

;; HOMEMOUSE: puts the mouse at its lower bounds.
;; Out: carry = clear
;; Also: XMHOME (IICREF84)
HomeMouse = $C73A

.endscope


;; Clears the mouse's state and turns its interrupts off: the bounds become 0 and 1023, and the position 0.
;;
;; At $C740.
;; Out: carry = clear
;; Also: INITMOUSE (IICREF84)
ResetMouse = $C740

;; Copies the interrupt vector to the language card's RAM for a call from the second bank: its write to
;; <RomBankToggle> brings this bank's jump.
CopyInterruptVectorFromSecondBank = $C746

.scope MemoryCard continued

;; Reads the first block of the memory card's program to <MemoryCard::BootBlock>, in the second bank, or makes DOS 3.3
;; use the card.
;;
;; `IN#4` while DOS is in memory gets the second, and then does not come back. Otherwise the byte after
;; <MemoryCard::BootBlock> is 0 when there is no program.
;; In: A = <InputHookHigh>, which is <MemoryCard::PORT_PAGE> after `IN#4`
ReadBootBlock = $C74C

;; Performs a call to the memory card, in the second bank.
;;
;; After the swap the second bank's bytes at the same address go on: they save X, read the ROM in place of the language
;; card's RAM, save the switch that brings it back in <MemoryCard::LanguageCardSwitch> too, and make the call.
;; In: A = the call: twice SmartPort's command, plus the unit, or from <MemoryCard::FIRST_PRODOS_CALL> up the others
CallInSecondBank = $C752

.endscope

.scope DiskBoot continued

;; Turns the 5.25-inch drive's motor on for <DiskBoot::Boot>, if there is a drive.
;;
;; It calls the drives' firmware with <SmartPort::FindDriveCommand>. For the error that there is no device it returns
;; with the motor off, and the start then fails for want of nibbles. Otherwise it makes the table of nibbles too,
;; which the other ROMs do later.
StartDrive = $C763

.endscope


;; Ends an interrupt that came while the second bank was in.
;;
;; At $C780.
ReturnFromInterrupt = $C780

;; Returns to a caller in the other bank.
;;
;; At $C784.
;; Keeps: A, X, Y, carry
;; Entry:
;;   Return = its rts, whose bit 6 is set, for <InterruptFromSecondBank>
ReturnToOtherBank = $C784

.scope ReturnToOtherBank

;; Returns.
Return = $C787

.endscope


;; Where the second bank's reset vector points, and its vector for NMI: goes on with the Monitor's reset here.
ResetFromSecondBank = $C788

;; Where the second bank's interrupt vector points: goes to <HandleInterrupt> past its clv, with overflow set for an
;; interrupt that came in the second bank.
InterruptFromSecondBank = $C78E

.scope SmartPort continued

;; Performs a call to the drives on the disk port, in the second bank. (The IIc Plus does not use this one.)
;;
;; The jump here is for the second bank's calls: it is <SetBothHooks>.
CallInSecondBank = $C797

.endscope


;; Puts the mouse's position into <InputBuffer>, in the second bank.
;;
;; The jump here is for the second bank's calls: it is <ResetBothHooks>.
ReadMouseLineInSecondBank = $C79D

.scope Serial continued

;; Turns the port's terminal mode on or off, in the second bank.
;; In: X = the port, carry = set to start it
;; Also: SETTERM (IICREF84)
SetTerminalMode = $C7A3

;; Takes a character that may belong to a command for the port, in the second bank.
;; In: A = the character, X = the port
;; Out: carry = clear when it was a command's
;; Also: COMMAND (IICREF84)
TakeCommand = $C7A9

.endscope


;; Copies memory between main and auxiliary RAM, for <Port3::AuxMove>, in the second bank.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after the last, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: MOVEAUX (IICREF84)
CopyMainAux = $C7AF

;; Jumps to the address at $03ED in main or auxiliary memory, for <Port3::AuxTransfer>. The second bank does the work
;; and ends at <JumpToTransferAddress>.
;; In: carry = set to run in auxiliary memory, clear for main, overflow = set for the auxiliary zero page and stack,
;;     clear for main's
;; Also: XFER (IICREF84)
JumpMainAux = $C7B5

;; Handles an interrupt of the mouse, the serial ports or the keyboard, in the second bank.
;; In: X = <MouseX1>, Y = <MouseY1>, read as soon as the interrupt came
;; Out: carry = clear when it is done, set when the program has to handle it
HandleDeviceInterrupt = $C7BB

;; Starts the self-test, in the second bank.
;;
;; At $C7C1, where the Monitor's reset goes with both Apple keys down.
SelfTest = $C7C1

;; Performs a call to the accelerator, in the second bank.
;;
;; At $C7C7. The caller has pushed the call's number.
;; Also: Accelerator_Entry (IICTRM89)
CallAccelerator = $C7C7

.scope Serial continued

;; Sends a character once the port's chip can take it and the other end is ready, in the second bank.
;; In: A = the character, X = the port
SendToChip = $C7CD

;; Reads the status of a port's chip, in the second bank, which first does the work of an interrupt that waits.
;; In: X = the port
;; Out: A = the status
ReadStatus = $C7D3

;; Takes a character that came from the port, out of the buffer or from the chip, in the second bank.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Also: XRDSER (IICREF84)
Receive = $C7D9

;; Takes the next character out of a buffer, in the second bank.
;; In: Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Out: carry = set for a character, A = the character
;; Also: GETBUF (IICREF84)
TakeFromBuffer = $C7DF

.endscope


;; Types the names of the people who made the machine into <InputBuffer>, in the second bank, and gives the hooks back
;; to the keyboard and the screen: `IN#1` with no communications.
TypeNames = $C7E5

;; Jumps to the program at the address at $03ED, from the second bank's half of <JumpMainAux>.
;;
;; At $C7EB.
JumpToTransferAddress = $C7EB

.scope SecondBank continued

;; Turns a port's terminal mode on or off.
SetTerminalMode = $C7F1

.endscope


;; Points both hooks at the video firmware, for a call from the second bank.
;;
;; At $C7F1.
SetBothHooks = $C7F1

;; Points both hooks at the keyboard and the screen, for a call from the second bank.
ResetBothHooks = $C7F6

.scope Mouse continued

;; The byte at $CnFB that tells a mouse's firmware.
;;
;; At $C7FB.
Signature = $C7FB

.endscope

;; The entries that the first Pascal system, 1.0, calls in an interface card's expansion ROM. The other two are further
;; on.
.scope Pascal10

;; Pascal 1.0's init: <Port1::PascalInitialize>.
;;
;; At $C800.
;; In: X = the port
Initialize = $C800

.endscope


;; The IRQ and BRK handler: saves the registers and the memory state on the stack, switches to main memory and ROM, and
;; handles the interrupt or passes it on.
;;
;; The mouse's, the serial ports' and the keyboard's come first (<HandleDeviceInterrupt>); another goes through
;; <UserIrqVector>, whose rti comes back to <EndInterrupt>. A BRK goes to the Monitor. <IrqVector> points here, in the
;; first ROM bank and, by <CopyInterruptVector>, in the language card's RAM; the second bank's points at
;; <InterruptFromSecondBank>.
;; Entry:
;;   ForBank = enters with overflow set for an interrupt that came in the second bank
;; Also: NEWIRQ (IICREF84)
HandleInterrupt = $C803

.scope HandleInterrupt

;; Enters with overflow set for an interrupt that came in the second bank.
ForBank = $C804

.endscope

.scope SecondBank continued

;; Takes a character that may belong to a serial port's command.
TakeCommand = $C806

;; Returns to the first bank from a call that has pushed X and then the language card's switch, and brings that switch
;; back.
ReturnWithLanguageCard = $C80E

;; Reads the ROM in place of the language card's RAM, and returns in Y the switch that brings the RAM back.
SwitchRomIn = $C816

.endscope

.scope HandleInterrupt continued

;; Also: IRQ2 (IICREF84)
AuxRead = $C82A

;; Also: IRQ3 (IICREF84)
AuxWrite = $C834

;; An interrupt of the mouse, the serial ports or the keyboard needs no more of the state.
;; Also: IRQ4 (IICREF84)
CheckOurs = $C83E

;; Also: IRQ5 (IICREF84), PASSKIP1 (IICREF84)
LanguageCard = $C848

;; Also: IRQ6 (IICREF84)
SwitchRom = $C85B

;; Also: IRQ7 (IICREF84)
ZeroPage = $C85E

;; The program's handler gets a stack as an interrupt leaves it, with <EndInterrupt> as its return address and a
;; status with interrupts off.
;; Also: IRQ8 (IICREF84)
PassOn = $C870

.endscope


;; Puts the memory state and the registers back, and returns from the interrupt.
;;
;; The stack has the state, and under it, or on the auxiliary stack if that was in, Y, X, A, and what the interrupt
;; pushed.
;; Entry:
;;   RestoreState = the same with ROM in place of the language card's RAM as it is
;; Also: IRQDONE (IICREF84)
EndInterrupt = $C87F

.scope EndInterrupt

;; The same, when the program's handler has not run.
RestoreState = $C882

;; Each bit from the state's bit 6 down has its switch in <InterruptSwitchBytes>, from the last.
;; Also: IRQDNE1 (IICREF84)
RestoreSwitches = $C88C

;; Negative is set for a switch to restore; the first time it is clear.
;; Also: IRQDNE2 (IICREF84)
Next = $C88E

;; Also: IRQDNE3 (IICREF84)
Skip = $C896

.endscope


;; Passes a BRK on to the Monitor, with the memory state in A and Y, X and A on the stack.
;;
;; A BRK of the second bank at $C100 or above is run again in the first bank, at the same address: what a program meant
;; to call there is the first bank's. The language card's RAM is taken the same way, though nothing changes for it: a
;; BRK in it runs again and again.
;;
;; After a BRK with the auxiliary stack in, Y, X and A are on that one, but the Monitor takes what main's stack has.
;; In: A = the state, negative = set for the auxiliary stack
;; Also: GOBREAK (IICREF84)
GoToBreak = $C8A7

;; Reads the key from the keyboard, unless the interrupt handler has put it into the buffer since.
;; Out: negative = set for a key, A = the key
;; Keeps: X, Y
;; Entry:
;;   Done = the return, which <ReadKeyIfAny> shares
;; Also: XRKBD1 (IICREF84)
FromKeyboard = $C8CC

.scope FromKeyboard

;; Also: XNOKEY (IICREF84)
Done = $C8D4

.endscope


;; Reads a key if there is one: out of the buffer when keys are buffered, or else from the keyboard.
;; Out: negative = set for a key, A = the key
;; Keeps: X, Y
;; Also: XRDKBD (IICREF84)
ReadKeyIfAny = $C8D5

;; Tells whether there is a key, in the buffer when keys are buffered, or at the keyboard.
;;
;; The third ROM ($03) moved the buffers' positions, but here takes the one for reading from where it was, which only
;; the buffer's reset sets now: with keys buffered it tells wrongly whether there is one. The fourth corrects it.
;; Out: negative = set for a key, carry = set for one in the buffer
;; Keeps: A, X, Y
;; Also: XBITKBD (IICREF84)
TestKeyboard = $C8E6

.scope TestKeyboard

;; Also: XBKB1 (IICREF84)
Empty = $C8F9

;; Also: XBKB2 (IICREF84)
Direct = $C8FB

.endscope


;; Starts the paddles' timers for <ReadPaddle::Timed>, or with the mouse on returns its position in their place.
;;
;; The mouse stands for the paddles in the mode that is only <Mouse::MODE_ON>, without interrupts for a program.
;; In: X = the paddle, 0 or 1 for the mouse's X or Y
;; Out: Y = the position, at most 255
;; Also: MPADDLE (IICREF84)
StartPaddleOrReadMouse = $C900

.scope StartPaddleOrReadMouse

;; A is 1: the carry, set for paddle 1, goes into bit 7, and the 1 out.
;; Also: PDON (IICREF84)
ReadMouse = $C90D

;; Also: PDOK (IICREF84)
LowByte = $C918

.endscope

.scope LineAssembler continued

;; Parses an instruction's operand: for each format position from X down to 0, shifts into <LineAssembler::Format>
;; whether the input has that position's characters, and reads the operand's number in between.
;;
;; A position matches when the input's next characters, blanks skipped, are its <FormatCharacter1> and
;; <FormatCharacter2>; a position whose second character is "$" or none matches the first alone. At
;; <LineAssembler::OPERAND_POSITION> it reads the number with <ReadHexNumber> into <Address2> and sets
;; <LineAssembler::OperandBytes>: 0 for none, 1, or 2 when the high byte is not 0.
;; In: X = the format position to start at, Y = the index in <InputBuffer>
;; Out: Format = the match bits, OperandBytes = the operand's length, Address2/Address2High = the number, Y = the index
;;   after the operand, X = $FF
;; Also: AMOD1 (IIETRM85)
ParseOperand = $C91D

.endscope

.scope LineAssembler continued
.scope ParseOperand

;; No match: the input from before the first character again.
;; Also: AMOD2 (IIETRM85)
NoMatch = $C93A

;; Also: AMOD4 (IIETRM85)
Back = $C93B

;; Shifts the match into <LineAssembler::Format>; at <LineAssembler::OPERAND_POSITION>, reads the number.
;; Also: AMOD3 (IIETRM85)
ShiftBit = $C93C

;; Also: AMOD5 (IIETRM85)
StoreCount = $C94A

;; Also: AMOD6 (IIETRM85)
NextMode = $C94F

.endscope
.endscope

.scope LineAssembler continued

;; Assembles a relative branch: the offset from the instruction after it to the target in <Address2>, or
;; <LineAssembler::Error> when the target is out of reach.
;; In: A = the operand's format, carry = set, Address2/Address2High = the target
;; Out: Address2 = the offset
;; Also: REL (IIETRM85)
Branch = $C955

.endscope

.scope LineAssembler continued
.scope Branch

;; Also: REL1 (IIETRM85)
Offset = $C961

;; The high byte must say the offset fits in a signed byte.
;; Also: REL2 (IIETRM85)
CheckPage = $C96B

;; Also: GOERR (IIETRM85)
ToError = $C96E

.endscope
.endscope

.scope LineAssembler continued

;; Stores the assembled instruction at <ProgramCounter>, moves up the two lines the input left, shows the instruction
;; there, and goes on with the next line.
;; In: OperandLength = the operand's bytes, Address1High = the opcode, Address2/Address2High = the operand
;; Also: MOVINST (IIETRM85)
StoreInstruction = $C970

.endscope

.scope LineAssembler continued
.scope StoreInstruction

;; Also: MOV1 (IIETRM85)
NextByte = $C972

.endscope
.endscope


;; The mini-assembler: reads lines at a "!" prompt and assembles each, until an empty one.
;;
;; At $C986, where the Monitor's "!" command goes.
MiniAssembler = $C986

.scope LineAssembler continued

;; Finds the opcode whose mnemonic and format the parsed line has, trying $00 and then $FF down to $01, and assembles
;; it.
;;
;; When no opcode matches and the operand had one byte, it tries once more with the two-byte format, so that "JMP $12"
;; assembles as an absolute jump.
;; In: Address1High = 0, as <LineAssembler::ParseOperand> leaves it, Address4/Address4High = the packed mnemonic,
;;   Address5 = the operand's format, SavedOutputY = the operand's bytes
;; Entry:
;;   CheckLeft = goes on past Pascal 1.0's entry, with the mnemonic's other half in A
;; Also: GETOP (IIETRM85)
FindOpcode = $C98F

.endscope

.scope LineAssembler continued
.scope FindOpcode

;; Goes on past Pascal 1.0's entry, with the mnemonic's other half in A.
CheckLeft = $C9AD

;; The next opcode, then the two-byte format once.
;; Also: NXTOP (IIETRM85)
NextOpcode = $C9BD

.endscope
.endscope

.scope LineAssembler continued

;; Shows a "^" where the line went wrong, at the position in <CommandPosition>, beeps, and goes on with the next line.
;; Entry:
;;   AtY = at column Y
;; Also: MINIERR (IIETRM85)
Error = $C9C7

.endscope

.scope LineAssembler continued
.scope Error

;; Shows where the line went wrong, at column Y.
;; In: Y = the column
;; Also: ERR2 (IIETRM85)
AtY = $C9C9

.endscope
.endscope


;; Assembles the line in <InputBuffer>. A blank at the start means an instruction, a Return alone returns, and anything
;; else starts with an address, then an instruction.
;; Also: DOINST (IIETRM85)
AssembleLine = $C9D8

.scope LineAssembler continued

;; Parses an address, which must end in ":" and becomes <ProgramCounter>, then the instruction: the mnemonic's letters
;; packed into <Address4>/<Address4High>, and the operand with <LineAssembler::ParseOperand>.
;; In: Y = the position in <InputBuffer>
;; Entry:
;;   ToError = <LineAssembler::Error::AtY> when the zero flag is clear
;;   Mnemonic = parses the instruction without the address
;; Also: GETI1 (IIETRM85)
Parse = $C9E7

.endscope

.scope LineAssembler continued
.scope Parse continued

;; Shows the error at column Y unless the zero flag is set.
;; Also: GOERR2 (IIETRM85)
ToError = $C9EC

;; Parses the instruction: its mnemonic's letters, then its operand.
;; Also: DOLIN (IIETRM85)
Mnemonic = $C9F4

;; Also: NXTCH (IIETRM85)
NextLetter = $C9F8

;; Shifts the letter's bits into the packed mnemonic; after the last letter, one bit more.
;; Also: NXTMN (IIETRM85)
PackBits = $CA06

.endscope
.endscope

.scope LineAssembler continued

;; Packs the operand's format: the characters <LineAssembler::ParseOperand> matched, and its bytes, with "$" taken for a
;; bare number. The line must then end, in ";" or a Return; then <LineAssembler::FindOpcode>.
;; In: Address5 = the characters matched, SavedOutputY = the operand's bytes, Y = the position in <InputBuffer>
;; Also: AMOD7 (IIETRM85)
CheckFormat = $CA19

.endscope

.scope LineAssembler continued
.scope CheckFormat

;; Also: AMOD8 (IIETRM85)
StoreFormat = $CA29

.endscope
.endscope


;; Takes the next character of the input line that is no blank, made uppercase.
;; In: Y = its position in <InputBuffer>
;; Out: A = the character, Y = the position after it
;; Keeps: X
;; Also: NNBL (IIETRM85)
SkipBlanks = $CA3B

;; Runs one instruction of the program at <ProgramCounter>/<ProgramCounterHigh> for the Monitor's S and T commands, and
;; shows it and then the registers.
;;
;; At $CA43. With Open Apple down it waits for about a second first, and with Closed Apple down it stops, and so does a
;; BRK: it shows the registers and goes to the Monitor.
;;
;; Most instructions are copied to <Stepper::RunArea> and run there with the program's registers, followed by
;; <Stepper::Trailer>: nops and a jump to <Stepper::FellThrough>, which saves the registers again and goes to the next
;; instruction. A branch is copied with a displacement of <TAKEN_DISPLACEMENT>, so that when it is taken it lands on the
;; trailer's jump to <Stepper::TakenBranch>, which applies the real one. Those that would leave the copy are simulated.
;; In: ProgramCounter/ProgramCounterHigh = the instruction, or X = 1 with it in <Address1>/<Address1High>, which
;;     Open Apple's wait forgets
;; Out: ProgramCounter/ProgramCounterHigh = the next instruction to run
;; Also: STEP (A2RM78, A2RM79)
StepInstruction = $CA43

.scope StepInstruction

;; Copies <Stepper::Trailer> to <Stepper::RunArea> + 1 through + 8; the instruction goes over the start of it.
;; Also: XQINIT (A2RM78, A2RM79)
FillTrailer = $CA64

;; Copies the instruction to <Stepper::RunArea>, from its last byte (Y = <OperandLength>) down to its opcode.
;; Also: XQ1 (A2RM78)
CopyByte = $CA98

;; Stores a byte of the instruction; a branch comes here with its displacement in A.
;; Also: XQ2 (A2RM78, A2RM79)
StoreByte = $CA9A

.endscope

.scope Stepper continued

;; Stops: shows the registers, with the Monitor's entry as the address to return to.
Stop = $CAA6

;; Simulates rti: pulls the status, then the return address (<Stepper::SimulateRts>).
;;
;; The carry is cleared so the address is used as it is, where rts adds one.
;; Out: SavedStatus = the pulled status
;; Also: XRTI (A2RM78, A2RM79)
SimulateRti = $CAAC

;; Simulates rts: pulls the return address into <ProgramCounter>/<ProgramCounterHigh> and adds one.
;; In: carry = set to add one to the pulled address, OperandLength = 0
;; Entry:
;;   SetPcHigh = sets <ProgramCounterHigh>, then moves the program counter past the instruction
;;   AddLength = adds <OperandLength> and the carry to the program counter
;; Also: XRTS (A2RM78, A2RM79)
SimulateRts = $CAB0

.endscope

.scope Stepper continued
.scope SimulateRts

;; Sets <ProgramCounterHigh>, then moves the program counter past the instruction.
;; Also: PCINC2 (A2RM78, A2RM79)
SetPcHigh = $CAB4

;; Adds <OperandLength> and the carry to the program counter.
;; Also: PCINC3 (A2RM78, A2RM79)
AddLength = $CAB6

.endscope
.endscope

.scope Stepper continued

;; Simulates jsr: pushes the address of its last byte, as jsr does, then jumps to its target
;; (<Stepper::SimulateJmp>).
;; Also: XJSR (A2RM78, A2RM79)
SimulateJsr = $CAC0

;; Simulates jmp: loads the program counter from the instruction's operand.
;;
;; jmp through an address starts at <Stepper::SimulateJmp::Indirect> with the carry set: the first pass loads that
;; address, and the second, from the start with Y = 1, the one it has.
;; In: Y = the offset of the operand's high byte
;; Entry:
;;   Indirect = loads the operand before Y into the program counter, and with the carry set loads again from there
;;   SetPcLow = sets <ProgramCounter>, then with the carry set loads again, or ends the step
;; Also: XJMP (A2RM78, A2RM79)
SimulateJmp = $CAC8

.endscope

.scope Stepper continued
.scope SimulateJmp

;; Loads the operand before Y into the program counter, and with the carry set loads again from there.
;; Also: XJMPAT (A2RM78, A2RM79)
Indirect = $CAC9

;; Sets <ProgramCounter>, then with the carry set loads again, or ends the step.
;; Also: NEWPCL (A2RM78, A2RM79)
SetPcLow = $CAD1

.endscope
.endscope

.scope Stepper continued

;; Ends the step: pushes back the command line's return address, then shows the registers at
;; <Stepper::REGISTERS_COLUMN> and returns.
;; Entry:
;;   ReturnToXA = the same with the return address, less 1, in X and A
;; Also: RTNJMP (A2RM78)
Finish = $CAD5

.endscope

.scope Stepper continued
.scope Finish

;; The same with the return address, less 1, in X and A.
ReturnToXA = $CAD9

.endscope
.endscope

.scope Stepper continued

;; Simulates jmp through an address that X is added to.
;;
;; It adds X to the program counter, not to the operand, so it takes the operand from X bytes further on: the program
;; goes on at the wrong place, unless X is 0.
;; In: Y = 2, SavedX = the program's X
SimulateIndexedJmp = $CAE3

;; The end of a branch that was taken: moves the program counter to its target.
;;
;; The copied branch lands on the trailer's jump to here when it is taken. The target is the branch's address plus the
;; real displacement plus 2, the branch's length.
;; Also: BRANCH (A2RM78, A2RM79)
TakenBranch = $CAF1

;; The end of an instruction that did not branch: saves the registers and moves the program counter past it.
;; Also: NBRNCH (A2RM78, A2RM79)
FellThrough = $CAFF

;; What <StepInstruction> puts after the instruction it copies: two nops, then a jump to <Stepper::FellThrough> and one
;; to <Stepper::TakenBranch>. The instruction goes over as many of the nops as it has operand bytes.
;; Also: INITBL (A2RM78, A2RM79)
Trailer = $CB05

;; Shows the instruction at the program counter, or the registers, on the screen, whatever the output hook is.
;; In: carry = set for the registers
Show = $CB0D

.endscope


;; Control-V: scrolls the text window down a line and clears its top line.
;; Keeps: X
;; Also: SCROLLDN (IICREF84)
ScrollWindowDown = $CB30

;; Control-W, and the Monitor's scroll: scrolls the text window up a line and clears its bottom line.
;; Keeps: X
;; Also: SCROLLUP (IICREF84)
ScrollWindowUp = $CB35

;; Scrolls the window a line, clears the line it leaves, and sets <TextBase> for the cursor's line again.
;;
;; Each line is copied from its neighbor. In 80 columns the auxiliary and the main halves are copied apart: how many
;; bytes each has depends on whether the window's left edge and its width are odd.
;; In: X = <SCROLL_UP> or <SCROLL_DOWN>, and the caller's X pushed
;; Out: X = as it was pushed
;; Entry:
;;   Overflow = an rts, whose opcode $60 makes bit set overflow
;; Also: SCROLLIT (IICREF84)
Scroll = $CB38

.scope Scroll

;; The carry is set when just one of the left edge and the width is odd. With both even, the last byte is one less.
;; Also: CHKRT (IICREF84)
CheckRightEdge = $CB4E

;; Also: GETST (IICREF84)
SaveWidth = $CB57

;; Also: SETDBAS (IICREF84)
FirstLine = $CB67

;; The line that was copied from, or the first, is copied into next.
;; Also: SCRLIN (IICREF84)
NextLine = $CB6D

;; Also: SETUP2 (IICREF84)
LineBelow = $CB83

;; Copies line A. The flags saved are negative for 80 columns, overflow for an odd left edge, and carry when the
;; left edge and the width add up to an odd number.
;; Also: SETSRC (IICREF84)
CopyLine = $CB88

;; Also: SCRLEVEN (IICREF84)
CopyAuxiliary = $CB9B

;; The first byte is outside the window when its left edge is odd.
;; Also: SCRLFT (IICREF84)
FirstAuxiliary = $CBA2

;; The main half has no last byte with the carry set.
;; Also: SKPLFT (IICREF84)
MainHalf = $CBA8

;; Also: SCRLODD (IICREF84)
CopyMain = $CBB0

;; Also: SKPRT (IICREF84)
NextMain = $CBB4

;; Also: SCRL3 (IICREF84)
Finish = $CBB9

;; Also: SEV1 (IICREF84)
Overflow = $CBC1

.endscope


;; Clears the line at <TextBase> with the character in A, from column Y to the window's right edge, in 40 or 80 columns.
;; In: A = the character, Y = the column
;; Keeps: A, X
;; Also: DOCLR (IICREF84)
ClearLineWith = $CBC2

.scope ClearLineWith

;; Also: CLR40 (IICREF84)
Fill40 = $CBC7

.endscope


;; Clears columns 40-79 of the line at <TextBase> with a blank, inverse when text is, for the change to 80 columns.
;; Keeps: X
;; Also: CLRHALF (IICREF84)
ClearRightHalf = $CBCF

;; Fills an 80-column line with the character in A, from column Y to the window's right edge, a column at a time.
;; In: A = the character, Y = the column
;; Keeps: A, X
;; Entry:
;;   Auxiliary = goes on from an even column of the screen, with X = minus the columns to fill, Y = the byte, and the
;;     caller's X pushed
;; Also: CLR80 (IICREF84)
Fill80 = $CBDA

.scope Fill80

;; Also: CLR0 (IICREF84)
Start = $CBEE

;; Goes on from an even column of the screen.
;; Also: CLR2 (IICREF84)
Auxiliary = $CBF1

;; Also: CLR1 (IICREF84)
Main = $CBFC

;; Also: CLR3 (IICREF84)
Done = $CC02

.endscope


;; Clears the flags of the keyboard and serial interrupts, for a reset: keys are no longer buffered.
;; Keeps: A, X, Y
;; Also: CLRPORT (IICREF84)
ClearPortFlags = $CC04

;; Turns Pascal's cursor on or off, unless a program has hidden it: the character under the cursor changes between
;; normal and inverse.
;; Keeps: X
;; Also: PASINVERT (IICREF84)
InvertPascalCursor = $CC0B

;; Changes the character under the cursor between normal and inverse.
;; Out: A = the character as it was
;; Keeps: X
;; Entry:
;;   Done = the return, which <InvertPascalCursor> shares
;; Also: INVERT (IICREF84)
InvertUnderCursor = $CC12

.scope InvertUnderCursor

;; Also: INVX (IICREF84)
Done = $CC1C

.endscope


;; Reads the character under the cursor, in 40 or 80 columns.
;;
;; In the alternate character set, an inverse capital at $00-$1F comes as $40-$5F, which <StoreInColumn> turns back
;; while <MODE_MOUSETEXT_OFF> is set.
;; Out: A = the character
;; Keeps: X, Y
;; Also: PICKY (IICREF84)
ReadUnderCursor = $CC1D

.scope ReadUnderCursor

;; Also: PICK2 (IICREF84)
HalveColumn = $CC33

;; Also: PICK1 (IICREF84)
Read40 = $CC3D

;; Also: PICK3 (IICREF84)
CheckCapital = $CC3F

;; Also: PICK4 (IICREF84)
Done = $CC4A

.endscope


;; Shows the cursor: <EightyColumns::CursorCharacter>, or when that is 0 the character under it in inverse.
;;
;; For a character of its own, <EightyColumns::NextCursorCharacter> gets the one that was there, for <UpdateCursor> to
;; blink with. On an inverse character the cursor is inverse, but for $FF, the older Apples' cursor.
;; Out: A = the character that was there
;; Keeps: X
;; Also: SHOWCUR (IICREF84)
ShowCursor = $CC4C

.scope ShowCursor

;; Also: NOTINV (IICREF84)
Character = $CC53

;; Also: NOTINV1 (IICREF84)
Mask = $CC68

;; Also: NOTINV2 (IICREF84)
Store = $CC6B

.endscope


;; Blinks the cursor, and looks for a key: with one it takes the cursor off the screen.
;;
;; It counts <RandomSeed> up, and changes the character at the cursor with <EightyColumns::NextCursorCharacter> each
;; time bit 4 of <RandomSeedHigh> changes. The cursor that is the character in inverse does not blink.
;;
;; From the second ROM ($00) on it keeps Y too.
;; In: A = the character under the cursor
;; Out: negative = set when there is a key, A = the key, or the character
;; Keeps: X
;; Also: UPDATE (IICREF84)
UpdateCursor = $CC70

.scope UpdateCursor

;; Also: UD2 (IICREF84)
CheckKey = $CC93

.endscope


;; Puts the character back that the cursor covered, and takes the key.
;;
;; From the second ROM ($00) on it keeps Y too, for which it had to move (`RestoreAndReadKey`).
;; In: A = the character
;; Out: negative = set, A = the key
;; Keeps: X
;; Also: CLRKBD (IICREF84)
TakeKeyAtCursor = $CC99

;; Loads the cursor's column into Y, for 40 or 80 columns, after a program may have changed it.
;;
;; A <CursorColumn> that is not the one the firmware last stored is a program's, and counts; otherwise the column is
;; <EightyColumns::CursorColumn>. One at the window's right edge or past it becomes 0.
;; Out: Y = the column
;; Keeps: A, X
;; Also: GETCUR (IICREF84)
GetCursorColumn = $CC9D

.scope GetCursorColumn

;; Also: GETCUR1 (IICREF84)
CheckWindow = $CCA7

.endscope


;; Sets the cursor's column to Y. In 80 columns <CursorColumn> becomes 0, so that a column a program stores there is
;; always seen as new, but for 0.
;; In: Y = the column
;; Out: Y = the column
;; Keeps: A, X
;; Entry:
;;   Done = the return, which <UpdateCursor> shares
;; Also: GETCUR2 (IICREF84)
SetCursorColumnToY = $CCAD

.scope SetCursorColumnToY

;; Also: GETCUR3 (IICREF84)
Store = $CCB7

;; Also: GETCURX (IICREF84)
Done = $CCBF

.endscope


;; Performs an escape sequence that <EscapeMode> found. After one of the first <CURSOR_ESCAPES>, escape mode goes on.
;; In: Y = its index in <EscapeKeys>
;; Also: ESC3 (IICREF84)
RunEscape = $CCC0

;; Escape mode: shows a "+" for the cursor and performs the escape sequences typed, then reads the next key.
;;
;; The "+" is inverse on a normal character, and normal on an inverse one.
;; Out: A = the key after the last sequence, or after a key that is none
;; Also: NEWESC (IICREF84)
EscapeMode = $CCCC

.scope EscapeMode

;; Also: ESC0 (IICREF84)
Wait = $CCD7

;; Also: ESC1 (IICREF84)
Find = $CCE3

;; Also: ESC2 (IICREF84)
Next = $CCE5

.endscope


;; Reads a key through <ReadKey>, taking escape sequences: the Monitor's RDCHAR.
;; Out: A = the key
;; Also: ESCRDKEY (IICREF84)
ReadKeyWithEscapes = $CCED

;; The keys after the escape key.
;;
;; First the ones that move the cursor and stay in escape mode: J and left arrow, M, up arrow, right arrow, down arrow,
;; I and K. Then B, C, D and A move it a column or a line and end the mode; @ clears
;; the window; E clears to the end of the line and F to the end of the window; 4 and 8 pick the columns; Control-Q turns
;; the firmware off; and Control-D and Control-E turn the control characters off and on.
;; Also: ESCTAB (IICREF84)
EscapeKeys = $CCF8

;; The control character that does what each of <EscapeKeys> says. The last eleven are also <ControlCharacters>' first,
;; so <CONTROL_D> and <CONTROL_E> are there without bit 7, by which no program can print them.
;; Also: ESCCHAR (IICREF84)
EscapeControls = $CD0C

;; The control characters that the firmware performs, each with its routine in <ControlRoutines>. The Monitor's Return,
;; line feed, backspace and bell come before these; the line feed is here for <EscapeControls>.
;; Also: CTLTAB (IICREF84)
ControlCharacters = $CD15

;; The routine of each of <ControlCharacters>, which <RunControl> jumps through.
;; Also: CTLADR (IICREF84)
ControlRoutines = $CD2A

;; Performs the control character in A if it is one the firmware knows, and the mode allows it: a program's, with
;; <MODE_NO_ESCAPES> set, while <MODE_CONTROLS_OFF> is clear.
;;
;; Return, line feed, backspace and the bell are the Monitor's, and performed always. X stays as it was.
;; In: A = the character
;; Also: CTLCHAR0 (IICREF84)
PerformControl = $CD54

;; Performs the control character in A, whatever the mode is, for an escape sequence and for Pascal.
;; In: A = the character
;; Keeps: X
;; Also: CTLCHAR (IICREF84)
PerformAnyControl = $CD58

.scope PerformAnyControl

;; Also: FNDCTL (IICREF84)
Next = $CD67

;; Also: CTLDONE (IICREF84)
Done = $CD6F

;; Also: CTLGO (IICREF84)
Found = $CD71

;; Also: CGO (IICREF84)
Skip = $CD7D

;; Also: CTLGO1 (IICREF84)
Run = $CD80

.endscope


;; Control-E: shows Pascal's cursor.
;; Also: X_CUR_ON (IICREF84)
ShowPascalCursor = $CD89

;; Control-F: hides Pascal's cursor.
;; Also: X_CUR_OFF (IICREF84)
HidePascalCursor = $CD8D

;; Escape Control-D: turns the control characters off.
;; Also: CTLOFF (IICREF84)
TurnControlsOff = $CD91

;; Escape Control-E: turns the control characters on again.
;; Also: CTLON (IICREF84)
TurnControlsOn = $CD95

;; Control-[: lets $40-$5F show as MouseText.
;; Also: MOUSON (IICREF84)
TurnMouseTextOn = $CD99

;; Clears bits of <EightyColumns::Mode>.
;; In: A = the bits
;; Keeps: A, X, Y
;; Also: CLRIT (IICREF84)
ClearVideoModeBits = $CD9B

;; Control-X: shows $40-$5F as inverse capitals.
;; Also: MOUSOFF (IICREF84)
TurnMouseTextOff = $CD9F

;; Sets bits of <EightyColumns::Mode>.
;; In: A = the bits
;; Keeps: A, X, Y
;; Also: SETIT (IICREF84)
SetVideoModeBits = $CDA1

;; Control-Y: puts the cursor at the window's top left. The Monitor's <Home> does it too, and then clears the window.
;; Out: Y = 0
;; Also: HOMECUR (IICREF84)
HomeCursor = $CDA5

;; Control-N: normal text.
;; Also: X_SO (IICREF84)
SetNormalText = $CDB0

;; Control-O: inverse text.
;; Also: X_SI (IICREF84)
SetInverseText = $CDB7

;; Control-R, and escape 8: 80 columns. `PR#3` starts the firmware with it.
;; Also: SET80 (IICREF84)
SetEightyColumns = $CDBE

;; Control-Q, and escape 4: 40 columns, with the firmware still on. Pascal keeps its 80 columns.
;; Also: SET40 (IICREF84)
SetFortyColumns = $CDC0

;; Goes from 80 columns to 40, for a reset and for the Monitor. In 40 columns it does nothing.
;; Also: CHK80 (IICREF84)
LeaveEightyColumns = $CDCD

;; Shows 40 columns, with the left 40 of an 80-column screen.
;; Also: WIN40 (IICREF84)
UseFortyColumns = $CDD2

;; Shows 80 columns, with a 40-column screen in the left half.
;; Also: WIN80 (IICREF84)
UseEightyColumns = $CDD4

;; Changes the screen to 40 or 80 columns and converts what the window shows, then sets the text window to the whole
;; screen, or while it shows graphics to its last four lines.
;;
;; The cursor stays where it is on the screen, but in 40 columns no further than the last one.
;; In: carry = set for 80 columns, clear for 40
;; Also: WIN0 (IICREF84)
ChangeColumns = $CDD5

.scope ChangeColumns

;; Also: WIN1 (IICREF84)
Convert = $CDE0

;; Also: WIN2 (IICREF84)
ToEighty = $CDED

;; Also: WIN3 (IICREF84)
SetCursor = $CDF2

;; Also: WIN4 (IICREF84)
StoreColumn = $CE02

.endscope


;; Sets the text window to the screen's whole width, 40 or 80 columns, and to its bottom; the top stays.
;; Keeps: X, Y
;; Entry:
;;   Done = the return, which <SetFortyColumns> and <LeaveEightyColumns> share
;; Also: WNDREST (IICREF84)
ResetWindow = $CE0A

.scope ResetWindow

;; Also: WIN5 (IICREF84)
StoreWidth = $CE18

;; Also: SETX (IICREF84)
Done = $CE1A

.endscope


;; Connects the video firmware (<ConnectVideo>) if it is off, and otherwise only sets its mode (<StartBasicMode>).
;; Also: HOOKITUP (IICREF84)
ConnectVideoIfOff = $CE1B

;; Turns the video firmware on: the Monitor in the language card's RAM too (<CopyMonitorToRam>), the hooks, and the
;; mode.
;; Also: HOOKUP (IICREF84)
ConnectVideo = $CE20

;; Sets the input and output hooks to port 3's entries, <Port3::InputEntry> and <Port3::OutputEntry>, then the mode.
;; Also: SETHOOKS (IICREF84)
SetVideoHooks = $CE23

;; Sets the mode for `BASIC`: normal control characters, no MouseText, and the cursor that is the character in inverse.
;; <MODE_NO_ESCAPES> stays as it is.
;; Also: VIDMODE (IICREF84)
StartBasicMode = $CE31

;; Sets the video firmware's mode, turns it on, and turns the alternate character set on.
;; In: A = the mode, for <EightyColumns::Mode>
;; Keeps: A, X, Y
;; Entry:
;;   Done = the return, which <QuitVideo> shares
;; Also: PVMODE (IICREF84)
StartMode = $CE3B

.scope StartMode

;; Also: QX (IICREF84)
Done = $CE44

.endscope


;; Control-U, and escape Control-Q: goes to 40 columns and turns the video firmware off. Pascal's stays on.
;; Also: QUIT (IICREF84)
QuitVideo = $CE45

;; Sets the hooks to the Monitor's own keyboard and screen.
;; Also: ZZQUIT (IICREF84)
ResetHooks = $CE4D

;; Converts the window's lines from 80 columns to 40, from the bottom line up, and shows 40 columns. The right half of
;; each line is lost.
;;
;; Column by column from the right, the character that an 80-column line has in auxiliary or main memory moves to the
;; same column of main memory.
;; Also: SCRN84 (IICREF84)
ConvertToForty = $CE53

.scope ConvertToForty

;; Also: SCR1 (IICREF84)
NextLine = $CE58

;; Also: SCR2 (IICREF84)
NextColumn = $CE5E

;; Also: SCR3 (IICREF84)
Move = $CE66

;; Also: SCR4 (IICREF84)
Show = $CE79

.endscope


;; Converts the window's lines from 40 columns to 80, from the bottom line up, clears their right halves and shows 80
;; columns. 80STORE stays on.
;; Also: SCRN48 (IICREF84)
ConvertToEighty = $CE80

.scope ConvertToEighty

;; Also: SCR5 (IICREF84)
NextLine = $CE82

;; Also: SCR6 (IICREF84)
NextColumn = $CE8B

;; Also: SCR8 (IICREF84)
MoveColumn = $CE8D

;; Also: SCR7 (IICREF84)
Move = $CE96

;; Also: SCR9 (IICREF84)
Show = $CEAD

.endscope

;; The IIc video firmware's routines for Pascal, $CEB1-$CF85, which port 3's Pascal entries go to: the screen in 80
;; columns with GOTOXY, the keyboard, and the status.
;;
;; Pascal has RAM at $D000-$FFFF, so the Monitor's ROM is switched in only around the calls to it (<SwitchRomIn>).
.scope Pascal

;; Tells whether the screen can take a character, which it always can, or whether there is a key.
;; In: A = 0 to ask about writing, 1 about reading
;; Out: carry = set when ready, X = 0, or <PASCAL_BAD_REQUEST> for any other request
;; Also: PSTATUS (IICREF84)
Status = $CEB1

.endscope

.scope Pascal continued
.scope Status

;; Also: PIORDY (IICREF84)
Ready = $CEBC

;; Also: PSTERR (IICREF84)
BadRequest = $CEBE

;; Also: PNOTRDY (IICREF84)
NotReady = $CEC0

.endscope
.endscope

.scope Pascal continued

;; Writes the character in A: prints it, performs a control character, or takes it as a GOTOXY's column or line.
;;
;; In a GOTOXY, <CONTROL_CARET>, the column and the line each come as a character, 32 more than the number.
;; In: A = the character
;; Out: X = 0, for no error
;; Entry:
;;   RestoreMemory = brings the language card's RAM back, then shows the cursor
;;   ShowCursor = shows the cursor and returns
;;   NoError = sets X and returns
;; Also: PWRITE (IICREF84)
Write = $CEC2

.endscope

.scope Pascal continued
.scope Write

;; Also: PWR1 (IICREF84)
Store = $CEDD

;; Also: PWRITERET (IICREF84)
RestoreMemory = $CEF1

;; Also: PWRET (IICREF84)
ShowCursor = $CEF4

;; Also: PRET (IICREF84)
NoError = $CEF7

;; A GOTOXY's character, in X: the column first, while <EightyColumns::GotoXYColumn> is still $FF.
;; Also: GETX (IICREF84)
GotoXY = $CEFA

;; Also: GETY (IICREF84)
Line = $CF06

;; Also: PCTL (IICREF84)
Control = $CF19

;; Also: STARTXY (IICREF84)
StartGotoXY = $CF29

;; Also: PSETX (IICREF84)
StoreGotoXYColumn = $CF30

.endscope
.endscope

.scope Pascal continued

;; Waits for a key.
;; Out: A = the key without bit 7, X = 0, for no error
;; Also: PASREAD (IICREF84)
Read = $CF35

.endscope

.scope Pascal continued
.scope Read

;; Also: GKEY (IICREF84)
Wait = $CF38

.endscope
.endscope

.scope Pascal continued

;; Starts the screen for Pascal: the mode, 80 columns, and a clear screen.
;; Out: X = 0, for no error
;; Also: PINIT (IICREF84)
Initialize = $CF41

;; Switches the ROM in, and sets the page-zero bytes that Pascal may have used: the whole screen as the window, normal
;; or inverse text by <MODE_INVERSE>, and the cursor's place.
;; Keeps: X
;; Entry:
;;   RomIn = the same without the ROM, for calls that may not need it
;; Also: PSETUP (IICREF84)
SetWindow = $CF51

.endscope

.scope Pascal continued
.scope SetWindow

;; The same without the ROM, for calls that may not need it.
;; Keeps: X
;; Also: PSETUP2 (IICREF84)
RomIn = $CF54

;; Also: PS1 (IICREF84)
SetPlace = $CF66

.endscope
.endscope

.scope Pascal continued

;; Sets <TextBase>/<TextBaseHigh> to line A's address, as the Monitor's <BaseAddress> does: the line's bits 000abcde
;; become the address 0000 01cd e000 0000 plus 40 times ab.
;; In: A = the line, 0-23
;; Keeps: X
;; Also: PASCALC (IICREF84)
SetLineAddress = $CF71

.endscope

.scope Pascal continued
.scope SetLineAddress

;; Also: PASCLC2 (IICREF84)
AddLines = $CF7F

.endscope
.endscope


;; The switch for each bit of the memory state from bit 1 up, as its address's low byte in page $C0.
;; Also: IRQTBLE (IICREF84)
InterruptSwitchBytes = $CF86

;; The ports' settings at power-up, which the Monitor copies to $0478 up in auxiliary memory: for each port the serial
;; chip's control and command registers, <Serial::Flags> and <Serial::LineWidth>.
;;
;; Port 1, for a printer: 9600 baud, 8 bits and 2 stop bits, no parity, a line feed after each Return, 80 columns. Port
;; 2, for a modem: 300 baud, 8 bits and 1 stop bit, no parity, communications.
;; Also: COMTBL (IICREF84)
PortDefaults = $CF8C

;; The names of the registers that the Monitor shows: M is the memory state (<SavedMachineState>).
;;
;; At $CF94.
RegisterNames = $CF94

;; Copies the interrupt vector for a call from the second bank, and returns there.
;;
;; At $CF9A.
CopyInterruptVectorAndReturn = $CF9A

;; Copies the interrupt vector from ROM to the language card's RAM, of main and of auxiliary memory, so that an
;; interrupt reaches the firmware while a program reads that RAM.
;; Keeps: X
;; Also: MOVEIRQ (IICREF84)
CopyInterruptVector = $CFA0

.scope CopyInterruptVector

;; Also: MIRQLP (IICREF84)
Next = $CFA9

;; Also: MIRQSTD (IICREF84)
Done = $CFC0

.endscope


;; Puts the character back that the cursor covered, and takes the key: <TakeKeyAtCursor>'s work.
;; In: A = the character
;; Out: negative = set, A = the key
;; Keeps: X, Y
RestoreAndReadKey = $CFC3

;; Ends a hexadecimal number at a character that is not a decimal digit: A to F are digits, and an apostrophe makes the
;; character after it the number's next 8 bits, as it is typed. The Monitor's <ReadHexNumber> jumps here.
;;
;; An apostrophe before a Return starts the number again. Any other character ends the number.
;; In: A = the character's code, as <ReadHexNumber> returns it, carry = set for A to F, Y = the index after it
;; Out: A = the code, when the number ends
LetterOrQuote = $CFCB

;; Reads the ROM in place of the language card's RAM.
;; Out: X = the low byte of the switch that puts the language card back
;; Keeps: A, Y
SwitchRomInOnly = $CFE5

.scope SecondBank continued

;; Puts the mouse's position into <InputBuffer> for `BASIC`.
ReadMouseLine = $D400

;; The self-test.
SelfTest = $D48E

;; Types the names of the people who made the machine into <InputBuffer>.
TypeNames = $D4CB

;; Performs a call to the memory card.
CallMemoryCard = $D800

.endscope


;; `BASIC`'s cold start.
BasicColdStart = $E000

.scope Disassembler continued
;; Decoding an opcode.
.scope Decode

;; Inherit: <Monitor:Disassembler::Decode::Opcode>
Opcode = $F88E

.endscope
.endscope

.scope Disassembler continued

;; Inherit: <Monitor:Disassembler::PrintInstruction>
PrintInstruction = $F8D0

.endscope


;; Inherit: <Monitor:PrintThreeBlanks>
PrintThreeBlanks = $F948

;; Inherit: <Monitor:PrintBlanks>
PrintBlanks = $F94A

;; The address of the instruction after the one at <ProgramCounter>/<ProgramCounterHigh>.
.scope NextInstruction

;; Inherit: <Monitor:NextInstruction>
Next = $F953

;; Inherit: <Monitor:NextInstruction::AddLength>
AddLength = $F954

;; Inherit: <Monitor:NextInstruction::AddA>
AddA = $F956

.endscope


;; Inherit: <Monitor:FormatCharacter2>
FormatCharacter2 = $F9B4

;; Inherit: <Monitor:FormatCharacter1>
FormatCharacter1 = $F9BA

;; Inherit: <Monitor:MnemonicsLeft>
MnemonicsLeft = $F9C0

;; Inherit: <Monitor:MnemonicsRight>
MnemonicsRight = $FA00

;; Inherit: <Monitor:BreakFromFirmware>
BreakFromFirmware = $FA47

;; The Monitor's reset, at the processor's reset vector.
ResetEntry = $FA62

;; Showing the program's registers.
.scope ShowRegisters

;; Prints the registers saved by `SaveRegisters` on the same line, without a Return first.
NoReturn = $FADA

.endscope

;; The Monitor's paddle routine, after the timers have started.
.scope ReadPaddle

;; Measures the paddle's time, once its timers run.
;; In: X = the paddle
;; Out: Y = the position
Timed = $FB21

.endscope


;; Inherit: <Monitor:InitDisplay>
InitDisplay = $FB2F

;; Moves the cursor right, to the next line's start at the window's right edge.
AdvanceColumns = $FBA0

;; Inherit: <Monitor:ModelId>
ModelId = $FBB3

;; Inherit: <Monitor:BaseAddress>
BaseAddress = $FBC1

.scope SmartPort continued

;; Where the second bank's code starts that <SmartPort::GiveUp> goes to.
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

;; Has the second ROM bank count A down as <Monitor:Delay> does on the other models: the Monitor's `Delay::RomBank`.
DelayInSecondBank = $FCAC

;; The start at power-up.
.scope Startup

;; Spoils any program in memory for a power-up: the Monitor's `Startup::ClearMemory`.
ClearMemory = $FCCA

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

;; Inherit: <Monitor:GetLineAfterReturn>
GetLineAfterReturn = $FD67

;; Inherit: <Monitor:CharacterOut>
CharacterOut = $FDED

;; Inherit: <Monitor:ScreenOut>
ScreenOut = $FDF0

;; Inherit: <Monitor:ScreenOutNoInverse>
ScreenOutNoInverse = $FDF6

;; Setting <ProgramCounter>/<ProgramCounterHigh> from <Address1>.
.scope SetPcFromA1

;; Sets it when X is 1.
;; In: X = 1 when the command gave an address, 0 when not
IfGiven = $FE75

;; Inherit: <Monitor:SetPcFromA1::Loop>
Loop = $FE78

.endscope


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


;; Inherit: <Monitor:Beep>
Beep = $FF3A

;; Inherit: <Monitor:RestoreRegisters>
RestoreRegisters = $FF3F

;; Inherit: <Monitor:SaveRegisters>
SaveAllRegisters = $FF4A

;; Saving the registers.
.scope SaveRegisters

;; Inherit: <Monitor:SaveRegisters::Return>
Return = $FF58

.endscope

.scope Stepper continued

;; The Monitor's entry, at which a stopped trace goes on.
MonitorEntry = $FF65

.endscope

;; The digits of a hexadecimal number.
.scope Commands
;; Shifting a digit into the number.
.scope ShiftDigit

;; Inherit: <Monitor:Commands::ShiftDigit>
Digit = $FF8A

;; Inherit: <Monitor:Commands::ShiftDigit::NextBit>
NextBit = $FF90

.endscope
.endscope


;; Inherit: <Monitor:ReadHexNumber>
ReadHexNumber = $FFA7

;; Inherit: <Monitor:ClearMode>
ClearMode = $FFC7

;; Inherit: <Monitor:IrqVector>
IrqVector = $FFFE

