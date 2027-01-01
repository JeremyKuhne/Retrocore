; rom: $5600-$653F sha256=ed1f3f6ded4a1ee8b4cc8041b76de72971798bbc6874f57a1a79c07f25298680
; bank: $FF
; a16: $6503-$652C
; i16: $5AE0-$5AE2
; i16: $60AF-$60B1
; i16: $6462-$64A9
; i16: $6500-$6502
; i16: $6520-$6522
; data: $5691-$5801
; data: $5842-$5857
; data: $58A2-$58BF
; data: $58D6-$58E5
; data: $58FC-$5910
; data: $5977-$5979
; data: $5C40-$5C55
; data: $5F75-$5F77
; data: $604F-$609A
; data: $60BD-$61C3
; data: $6531-$653F
;; The names of the Apple IIgs's Disk35, ROM 01, $5600-$653F
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; The command `ReadBlock`.
COMMAND_READ_BLOCK = 1

;; The drive does not have the command.
;; Also: BADCMD (IIGSFR87)
ERROR_BAD_COMMAND = 1

;; The status byte's bit for a disk that was switched. Only extended calls have it, after ROM 00.
STATUS_DISK_SWITCHED = 1

;; The command `WriteBlock`.
COMMAND_WRITE_BLOCK = 2

;; There is no disk.
SENSE_NO_DISK = 2

;; The bit of <DiskErrors> for a head on another track.
DISK_ERROR_WRONG_TRACK = 4

;; Steps the head by a track.
DRIVE_STEP = 4

;; The bit of <SpeedRegister> that makes the machine slow while slot 6's motor is on.
SPEED_SLOT_6_MOTOR = 4

;; The status byte's bit for a disk that cannot be written.
STATUS_WRITE_PROTECTED = 4

;; The bit of <DiskErrors> for a data field that ends another way.
DISK_ERROR_BAD_EPILOGUE = 8

;; The motor is off.
SENSE_MOTOR_OFF = 8

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; The disk does not turn at its speed yet.
SENSE_NOT_READY = 11

;; The largest interleave that <SetInterleave> takes.
MOST_INTERLEAVE = 12

;; The disk was switched.
SENSE_SWITCHED = 12

;; Ejects the disk.
DRIVE_EJECT = 13

;; The bit of <DiskErrors> for a data field with a wrong checksum.
DISK_ERROR_BAD_CHECKSUM = 16

;; The status byte's bit for a disk in the drive.
STATUS_ONLINE = 16

;; The bit of <DiskErrors> for no address field, or a bad one.
DISK_ERROR_BAD_ADDRESS = 32

;; The drive does not have the control or status code.
;; Also: BADCTL (IIGSFR87)
ERROR_BAD_CONTROL = 33

;; The control list is wrong.
;; Also: BADCTLPARM (IIGSFR87)
ERROR_BAD_CONTROL_PARAMETER = 34

;; The disk could not be read, written or ejected.
;; Also: IOERROR (IIGSFR87)
ERROR_IO = 39

;; There is no drive.
;; Also: NODRIVE (IIGSFR87)
ERROR_NO_DRIVE = 40

;; The disk cannot be written.
;; Also: NOWRITE (IIGSFR87)
ERROR_WRITE_PROTECTED = 43

;; The disk has no such block.
;; Also: BADBLOCK (IIGSFR87)
ERROR_BAD_BLOCK = 45

;; The disk was switched.
;; Also: DISKSW (IIGSFR87)
ERROR_DISK_SWITCHED = 46

;; There is no disk.
;; Also: OFFLINE (IIGSFR87)
ERROR_OFFLINE = 47

;; The interleave is out of range.
ERROR_BAD_INTERLEAVE = 50

;; The bit of <Command> for an extended call.
COMMAND_EXTENDED = 64

;; The bit of <DiskPort> that gives the port to the 3.5-inch drives.
DISK_PORT_35 = 64

;; <DriveUnits> for a drive that waits for <Initialize>.
DRIVE_WITHOUT_UNIT = 64

;; The bit of an error that is not fatal: the block was read, but not at once.
ERROR_SOFT = 64

;; What Init gives when no drive takes the unit.
INIT_LAST = 64

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; The bit of <CommandCounts> for a command that takes bytes from the buffer or the list, but for ROM 03's
;; 10 and 12.
COMMAND_SENDS = 128

;; The bit of <DiskPort> for the drives' head line, SEL.
DISK_HEAD_LINE = 128

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; The bit for a disk with two sides.
TWO_SIDES = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; The nibble of 0.
ENCODED_ZERO = 150

;; What <SmartPortValid> is while the drives are known.
SMARTPORT_VALID = 165

;; The first group after the tags.
LAST_DATA_GROUP = 171

;; The first of the 175 groups of three bytes in the nibble lanes: they go down to 1, which has two.
LAST_GROUP = 175

;; The bytes of a block.
BLOCK_SIZE = 512

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; The buffer or the list, with its bank.
BufferPointer = $42

;; The command.
Command = $45

;; The command's count of parameters.
ParameterCount = $46

;; The block's number, low byte first.
BlockNumber = $48

;; Control's code.
ControlCode = $48

;; The command's parameters after the buffer.
Parameters = $48

;; Status's code.
StatusCode = $48

;; The sector in each place of the track, $FF for none. It comes right after the parameters.
InterleaveMap = $4E

;; The unit.
Unit = $5A

;; The exclusive OR of an address field's values.
HeaderChecksum = $5B

;; The checksum that goes with a group's first byte.
Checksum0 = $5C

;; The checksum that goes with a group's third byte.
Checksum1 = $5D

;; The checksum that goes with a group's second byte.
Checksum2 = $5E

;; The high bits of the three checksums.
ChecksumHighBits = $5F

;; A group's first byte, to write.
Nibble0 = $63

;; A group's second byte, to write.
Nibble1 = $64

;; A group's third byte, to write.
Nibble2 = $65

;; The six bits of a group's first nibble; or the checksums' high bits, with the byte after it.
GroupHighBits = $66

;; The turns left of a millisecond.
DelayCount = $68

;; The side in the address field.
FoundSide = $68

;; The count of the bytes for <Marks>.
ListCount = $68

;; The place of the sector being written.
Place = $68

;; The nibbles left in the search for an address field, divided by 256.
SearchPages = $68

;; The sectors of the track being looked at.
SectorsHere = $68

;; The lines that <CheckDisk> read.
SenseLines = $68

;; The milliseconds left.
Milliseconds = $69

;; The sectors left to check.
SectorsLeft = $69

;; Counts the passes of 200 groups of sync bytes: there is one.
SyncPasses = $69

;; The tries left for a track.
TriesLeft = $6A

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; Inherit: <Apple2gsSmartPort:SmartPortService>
SmartPortService = $6543

;; Inherit: <Apple2gsSmartPort:SetIwmMode>
SetIwmMode = $6546

;; The keyboard's interrupt and mode register (KMSTATUS): bit 4 lets the ADB microcontroller's data interrupt.
KeyboardMouseStatus = $C027

;; The video graphics controller's register: bit 7 shows Super Hi-Res, and bit 0 lets the bank address choose the
;; auxiliary memory.
VideoMode = $C029

;; The slot register: a bit for each slot but 3, set when it has the card's ROM, clear for the built-in device's.
SlotRomSelect = $C02D

;; The disk port's register: <DISK_PORT_35> and <DISK_HEAD_LINE>.
;; Also: DISKREG (IIGSFR87)
DiskPort = $C031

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


;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

;; Starts the machine from the AppleTalk network, in slot 7's built-in ROM.
StartFromNetwork = $C7E0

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
CursorCharacter = $E10134

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <Apple2gsMonitor:CheckCursorTaken> clears it.
OutputState = $E10136

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = $E10137

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = $E10138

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

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; The first byte of each group, exclusive-ORed with its checksum when it is to be written. Group 0 has none.
NibbleLane1 = $E10C00

;; An empty sector for a format, last byte first.
SectorImage = $E10C00

;; The second byte of each group.
NibbleLane2 = $E10D00

;; The third byte of each group from 2.
NibbleLane3 = $E10E00

;; The sector's number in the data field of <SectorImage>.
ImageDataSector = $E10EC2

;; The checksum in the address field of <SectorImage>.
ImageChecksum = $E10ECF

;; The format in the address field of <SectorImage>.
ImageFormat = $E10ED0

;; The side in the address field of <SectorImage>.
ImageSide = $E10ED1

;; The sector's number in the address field of <SectorImage>.
ImageSector = $E10ED2

;; The track in the address field of <SectorImage>.
ImageTrack = $E10ED3

;; The sync bytes of <SectorImage>.
ImageSync = $E10ED8

;; <COMMAND_EXTENDED> for an extended call, or 0.
ExtendedCall = $E10F1E

;; Each drive's unit, <DRIVE_WITHOUT_UNIT>, or 0 when there is no drive.
DriveUnits = $E10F20

;; The track of each drive's head, with bit 7 set when it is not known.
HeadTracks = $E10F22

;; Bit 7 is set when a drive's disk has two sides.
DriveSides = $E10F24

;; Half the milliseconds that each drive's motor gets to start, for <WaitTwice>.
SpinUpTimes = $E10F26

;; The drive, 0 or 1.
Drive = $E10F28

;; The track.
Track = $E10F29

;; The sector.
Sector = $E10F2A

;; The side, in bit 7.
Side = $E10F2B

;; The count of sectors on the track.
TrackSectors = $E10F2C

;; The track's zone.
Zone = $E10F2D

;; The checksum of the address field just read.
FieldChecksum = $E10F30

;; The format of the address field just read.
FieldFormat = $E10F31

;; The side of the address field just read.
FieldSide = $E10F32

;; The sector of the address field just read.
FieldSector = $E10F33

;; The track of the address field just read, without its bit 6.
FieldTrack = $E10F34

;; The tries left for a track, or for an eject.
SeekTries = $E10F35

;; The tries left for a sector, or the looks left for a disk that comes out.
FieldTries = $E10F37

;; The count of drives that wait for <Initialize>.
DrivesWithoutUnit = $E10F39

;; What a command but Status starts by clearing: 7 bytes.
ErrorInformation = $E10F43

;; What went wrong as a sector was looked for: <DISK_ERROR_WRONG_TRACK> and the others.
DiskErrors = $E10F44

;; The count of bad fields, and of those on the right track that were not the one wanted.
FieldsSkipped = $E10F45

;; The command's error, or 0.
ErrorCode = $E10F4B

;; A format's interleave.
Interleave = $E10F4F

;; <TWO_SIDES>, or 0 for a format of one side.
FormatSides = $E10F50

;; $FF for blocks with their tags, or 0.
TaggedBlocks = $E10F51

;; The drive whose disk would not come out, or bit 7 set for none.
EjectPending = $E10F56

;; The bytes around the fields, last first: <DefaultMarks> has what they are at the start.
Marks = $E10F57

;; The mark of a data field, last byte first.
DataMark = $E10F58

;; A group of sync bytes, last first: 40 bits that are four sync nibbles of 10.
SyncBytes = $E10F5C

;; The end of a field, after a byte that comes last.
Epilogue = $E10F61

;; The mark of an address field, last byte first.
AddressMark = $E10F69

;; The count of the hooks' bytes, then the hooks.
HookTable = $E10F6D

;; Hook 1, of <ReadAddressField>.
ReadAddressHook = $E10F6F

;; Hook 2, of <ReadDataField>.
ReadDataHook = $E10F77

;; Hook 3, of <WriteData>.
WriteDataHook = $E10F7F

;; Hook 4, of <MoveHead>.
SeekHook = $E10F87

;; Hook 5, of <FormatCommand>.
FormatHook = $E10F8F

;; Hook 6, of <WriteTrack>.
WriteTrackHook = $E10F97

;; Hook 7, of <VerifyTrack>.
VerifyTrackHook = $E10F9F

;; Hook 8, of <RunCommand>. The *Firmware Reference* does not have it.
CommandHook = $E10FA7

;; Inherit: <Apple2gsSmartPort:SmartPortValid>
SmartPortValid = $E10FB6

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FF1C03

;; Runs a SmartPort command for the 3.5-inch drives. The first call since the start, or since SmartPort's Init of unit
;; 0, finds the drives, starts the motors of those with a disk, and ejects a disk that has no address field to
;; read. A disk that would not come out in an earlier call is ejected first.
;; In: X = the unit
;; In: Command = the command, with <COMMAND_EXTENDED> for an extended one
;; In: ParameterCount = its count of parameters, and the parameters from <BlockNumber>
;; In: BufferPointer = the buffer or the list
;; Out: carry = set for an error, A = the error or 0
;; Out: X, Y = the count of bytes that a status or a read gives, low byte first. ROM 03's is wrong for a read: see
;;     <ReadBlockCommand>.
;; Out: DBR = $E1
CallDrives = $FF5600

;; Makes <FormatDisk> write two sides with an interleave of 4 again. In ROM 03 it also takes back both drives' format
;; options.
ResetFormat = $FF5652

;; Copies <DefaultHooks> to <HookTable>.
;; Keeps: Y
ResetHooks = $FF565D

;; Copies <DefaultMarks> to <Marks>.
;; Keeps: Y
ResetMarks = $FF566B

;; Ends the command with <ERROR_NO_DRIVE>. Nothing calls this. Falls into <SetError>.
;; Out: carry = set
NoDriveError = $FF5678

;; Ends the command with an error.
;; In: A = the error
;; Out: ErrorCode = the error, carry = set
;; Keeps: X, Y
SetError = $FF567A

;; SmartPort's `Read`: a block with its 12 tag bytes before its 512. A bug of Apple's in ROM 00: the tags stay out, as
;; <Command> has the plain command then.
;; In: Parameters = the block's number after the count of bytes
;; Its results are <ReadBlockCommand>'s.
ReadTagged = $FF567F

;; Half the milliseconds that a format gives the disk to its speed when it starts a zone of 16 tracks, for <WaitTwice>.
SpeedChangeTimes = $FF5691

;; The six bits of each nibble from $96 to $FF, read as `GcrDecode - FIRST_DISK_BYTE,x` with the nibble in X. A byte
;; that is not a nibble gives itself.
GcrDecode = $FF5696

;; The nibble for each value of six bits, four times over: the two high bits of an index do not count.
GcrEncode = $FF5700

;; What <ResetHooks> puts in <HookTable>: its count of bytes, then two jumps for each hook, to the drive's own routine.
;; <SetHook> makes a call of the first.
DefaultHooks = $FF5800

;; What <ResetMarks> puts in <Marks>. Each part is written last byte first.
DefaultMarks = $FF5842

;; Runs <Command> through its hook: normally <RunCommandDefault>.
RunCommand = $FF5858

;; Runs <Command> for the drive that has <Unit>.
;; In: Unit = the unit
;; Out: ErrorCode = the error, or 0
;; Out: carry = set for an error, but anything after <Initialize>, <StatusDevice> and <StatusDescription>
;;
;; ROM 00 and ROM 01 run a command for a unit that no drive has on the second drive, and look for the drive only when
;; every drive has its unit. ROM 03 ends it with `ERROR_BAD_UNIT`, and does not select the drive here.
RunCommandDefault = $FF585C

;; The commands' routines.
CommandRoutines = $FF58A2

;; The commands' counts of parameters, with <COMMAND_SENDS> for those that take bytes from the buffer or a list.
;; ROM 03's 10 and 12 take a list too, without the bit.
CommandCounts = $FF58B6

;; SmartPort's Status: gives what <StatusCode> asks for, through <StatusRoutines>.
;; In: BufferPointer = the list to fill
;; Out: X, Y = the count of its bytes, low byte first
;; Out: PortKept = 0 in ROM 03
StatusCommand = $FF58C0

;; The status codes' routines, less 1.
StatusRoutines = $FF58D6

;; Status 3: the device information block, which is <StatusDevice>'s bytes and <DeviceDescription>.
;; Out: X, Y = the count of bytes
StatusDescription = $FF58E6

;; The end of the device information block: the name's length, the name in 16 letters, the type and subtype, and the
;; version, low byte first.
DeviceDescription = $FF58FC

;; Status 5: puts the 8 bytes from <DiskErrors> in the list, from its second byte, and leaves its first. <FieldsSkipped>
;; is the second of them, and <ErrorCode> the last, which the call has cleared.
;; Out: Y = 0, not the count of bytes
StatusErrors = $FF5911

;; Status 0: the device's status byte and its count of blocks, 3 bytes or an extended call's 4.
;; Out: X, Y = the count of bytes
StatusDevice = $FF5920

;; The bits of the status byte that each of <DiskLines> turns over: the disk was switched, there is a disk, and the disk
;; cannot be written.
StatusBits = $FF5977

;; SmartPort's `ReadBlock`.
;; In: BlockNumber = the block
;; In: BufferPointer = the buffer
;; In: TaggedBlocks = $FF for a block with its tags, after ROM 00, which looks at <Command> instead
;; Out: X, Y = the count of bytes in ROM 00 and ROM 01. ROM 03 gives 1 less, or 0 for a block that it read right into
;;   the buffer.
ReadBlockCommand = $FF597A

;; SmartPort's `WriteBlock`. It takes the bytes from the buffer before it looks at the disk. Falls into <TransferBlock>.
;; In: BlockNumber = the block
;; In: BufferPointer = the buffer
;; In: TaggedBlocks = $FF for a block with its tags, after ROM 00, which looks at <Command> instead
WriteBlockCommand = $FF597D

;; Finds a block's sector and reads or writes it.
;; In: carry = set to write
;; In: Command = <COMMAND_READ_BLOCK>, or <COMMAND_WRITE_BLOCK> with the block in the nibble lanes
TransferBlock = $FF5999

;; SmartPort's `Format`, through its hook: normally <FormatDisk>.
FormatCommand = $FF5A33

;; Writes every track of the disk and checks each, in up to 10 tries. A disk that fails is ejected.
;; In: FormatSides = $80 for two sides, 0 for one
;; In: Interleave = the places from one sector to the next
;; Out: carry = set for an error
FormatDisk = $FF5A37

;; Writes a track of empty sectors, through its hook: normally <WriteTrackDefault>.
WriteTrack = $FF5A89

;; Writes one side of a track: 200 groups of sync bytes, then each sector whole from <SectorImage>, without a stop
;; between them.
;; In: Track, Side = the track and its side
;; Out: carry = clear, or set in ROM 03 for a disk that does not turn or a byte that came too late
;; Out: ErrorInformation = 0 or `ERROR_WRITE_UNDERRUN`, in ROM 03
WriteTrackDefault = $FF5A8D

;; Puts an empty sector in <SectorImage>, last byte first: its data field's end, 703 nibbles of 0, the marks that
;; <Marks> has, the places of the address field, and 13 groups of sync bytes. <WriteTrackDefault> leaves out the byte at
;; its start.
MakeSectorImage = $FF5B41

;; Makes <InterleaveMap> for the track, and puts the first sector's address field in <SectorImage>.
;; In: TrackSectors = the count of sectors
;; In: Interleave = the places from one sector to the next
;; Out: HeaderChecksum = the track, side and format, exclusive-ORed: a sector's number with it is the field's checksum
MakeInterleave = $FF5B7A

;; Checks the track that was just written, through its hook: normally <VerifyTrackDefault>.
;; Out: carry = set when it is bad
VerifyTrack = $FF5BF8

;; Reads the track's sectors as they come. Each must be there once.
;; In: TrackSectors = the count of sectors
;; Out: carry = set when an address or data field does not read, or a sector comes again or is not one of the track's
VerifyTrackDefault = $FF5BFC

;; SmartPort's Control: does what <ControlCode> asks for, through <ControlRoutines>.
;; In: BufferPointer = the control list
ControlCommand = $FF5C28

;; The control codes' routines, less 1.
ControlRoutines = $FF5C40

;; Control codes 1 to 3, which the drive does not have.
NoControl = $FF5C56

;; Control code 0: the format, the hooks and the marks go back to what they are at the start.
ResetDevice = $FF5C59

;; Another jump to the error, and a return. Nothing uses them.
UnusedControl = $FF5C62

;; Control code 4: ejects the disk. The control list is not read.
EjectControl = $FF5C66

;; SmartPort's Init: gives <Unit> to the next drive that has none. A second drive without a first gets none.
;; Out: ErrorCode = <INIT_LAST> when no drive took the unit, as the SmartPort bus's devices answer
Initialize = $FF5C69

;; SmartPort's `Write`: a block with its 12 tag bytes before its 512. A bug of Apple's in ROM 00: the tags stay out, as
;; <Command> has the plain command then.
;; In: Parameters = the block's number after the count of bytes
WriteTagged = $FF5C95

;; Moves a `Read`'s or `Write`'s block number down to <BlockNumber>, over its count of bytes.
;; Keeps: Y
MoveBlockNumber = $FF5CA4

;; Control code 5: the list has a hook's number, 1 to 8, and a routine's address, 3 bytes, low byte first. The hook
;; then calls the routine with JSL, and goes on to the drive's own routine; with bit 7 of the number set, it returns
;; instead, and so does a routine put in later without the bit, until <ResetHook>.
SetHook = $FF5CB0

;; Checks a control list's count of bytes.
;; In: A = the count it must have
;; Out: Y = 2, the list's next byte
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER>
CheckListCount = $FF5CF9

.scope CheckListCount

;; No error.
Good = $FF5D05

.endscope


;; Control code 6: the list has a hook's number, whose hook goes back to the drive's own routine, or 0 for all of them.
;; A number over 8 takes a byte that is not there from the stack, on its way to the error.
ResetHook = $FF5D0F

;; Control code 7: the list has the first byte's place in <Marks> and the bytes. A list with no byte after the place
;; changes 256.
SetMark = $FF5D38

.scope SetMark

;; No error, even after one: <CheckListCount::Good> takes it back.
Return = $FF5D4C

.endscope


;; Control code 8: the list has a place in <Marks>, and its count of bytes is 1 more than those that go back to what
;; they are at the start.
ResetMark = $FF5D4F

;; Checks a control list for <Marks>: the bytes must fit.
;; Out: ListCount = the count of bytes after the place
;; Out: Y = 2, the place in the list
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER>
CheckMarks = $FF5D66

;; Control code 9: the list has one byte, whose bit 7 makes <FormatDisk> write two sides.
SetSides = $FF5D84

;; Control code 10: the list has one byte, the interleave for <FormatDisk>, 1 to <MOST_INTERLEAVE>.
SetInterleave = $FF5D95

;; Makes the machine and the IWM ready for the drives. ROM 01 turns the drive line on; ROM 03 turns it off, sets the
;; IWM's mode itself, and keeps the call.
;; In: X = the unit
;; In: Command = the command, with <COMMAND_EXTENDED>
;; Out: Unit = the unit
;; Out: ExtendedCall = <COMMAND_EXTENDED> or 0, and <Command> without it
;; Out: LastParameters = the 12 bytes from <BufferPointer>, but with the unit for the sixth, in ROM 03
;; Out: DBR = $E1
Prepare = $FF5DAF

;; Starts the motor of each drive that has a disk, and reads an address field, which says how many sides the disk has. A
;; disk without one is ejected.
StartDrives = $FF5DE0

;; As <SelectDriveInUse>, for <Drive>. Nothing calls this. Falls into it.
;; Out: X = the drive
SelectCurrentDrive = $FF5E0D

;; Selects a drive if there is one. Falls into <SelectDrive> when there is.
;; In: X = the drive
;; Out: carry = set without a drive
;; Keeps: X, Y
SelectDriveInUse = $FF5E10

;; Selects a drive, and turns the drive line on.
;; In: X = the drive
;; Out: carry = clear
;; Keeps: X, Y
SelectDrive = $FF5E16

;; Turns the drive line off. The motors keep turning. Nothing calls this in ROM 03.
;; Keeps: X, Y
DeselectDrives = $FF5E1E

;; Moves the head to a track. In ROM 00 and ROM 01 nothing calls this. Falls into <MoveHead>.
;; In: A = the track
SeekTrack = $FF5E22

;; Moves the head to <Track>, through its hook: normally <SeekDefault>.
;; Out: carry = set when it did not get to track 0 on the way
MoveHead = $FF5E25

;; Moves the head to <Track>, from track 0 when the drive's track is not known. ROM 00 and ROM 01 start the motor for
;; it.
;; Out: TrackSectors = the count of sectors on the track
;; Out: carry = set when the head did not get to track 0
SeekDefault = $FF5E29

;; Moves the head by tracks, and waits about 0.14 ms after the last, at the fast speed.
;; In: X = the count of tracks
;; Keeps: Y
StepHead = $FF5E71

;; Waits twice as long as <Wait>: calls it, and falls into it.
;; In: A = half the milliseconds
;; Keeps: X, Y
WaitTwice = $FF5E84

;; Waits, at the slow speed.
;; In: A = the milliseconds
;; Keeps: X, Y
Wait = $FF5E89

;; Moves the head out by 80 tracks, and waits until the drive says it is on track 0.
;; Out: carry = set when it never does
;; Out: HeadTracks = 0 for the drive
FindTrack0 = $FF5EA6

;; Ejects the disk, if there is one: up to 3 times, with about 2 seconds for each. While it does not come out,
;; <EjectPending> has the drive, and each call tries again.
;; Out: carry = set when it did not come out
Eject = $FF5ECC

;; Waits until the disk turns at its speed.
;; Keeps: X, Y
WaitReady = $FF5F24

;; Waits until one of the drive's lines is 1. Nothing calls this.
;; In: A = the line
;; Keeps: X, Y
WaitLineSet = $FF5F2F

;; Checks that the drive has a disk, that it is the same one, and that it can be written.
;; In: carry = set to write
;; Out: SenseLines = the lines of <DiskLines>: bit 7 set when the disk can be written, bit 6 without a disk, and after
;;   ROM 00 bit 5 when it was switched
;; Out: carry = set for an error, with <ERROR_OFFLINE>, <ERROR_DISK_SWITCHED> for an extended call but, after ROM 00,
;;   Status, or <ERROR_WRITE_PROTECTED>
CheckDisk = $FF5F38

;; The lines that <CheckDisk> reads, last first.
DiskLines = $FF5F75

;; Turns the motor on when it is off, and waits for it: 550 ms the first time after a disk went in, and 100 ms
;; later, since each wait is <WaitTwice>'s.
;; In: Drive = the drive
;; Out: X = the drive, if the motor was off
StartMotor = $FF5F78

;; Puts <Side> on the head line. Nothing calls this.
;; Keeps: X, Y
SelectSideLine = $FF5F94

;; Reads one of the drive's sense lines.
;; In: A = the line, as `SENSE_NO_DISK`
;; Out: negative = the line
;; Keeps: X, Y
SenseLine = $FF5FA4

;; Gives the drive a command.
;; In: A = the command, as `DRIVE_STEP`
;; Keeps: X, Y
SendCommand = $FF5FAE

;; Puts the number of one of the drive's sixteen registers on its lines: bit 0 on CA2 (phase 2), bit 1 on the head line,
;; bit 2 on CA0 and bit 3 on CA1.
;; In: A = the register
;; Keeps: X, Y
SelectRegister = $FF5FB8

;; Finds a block's place on the disk.
;; In: BlockNumber = the block
;; In: Drive = the drive, whose <DriveSides> says how many sides the disk has
;; Out: Track, Side, Sector = the place
LocateBlock = $FF5FE6

;; Gives the sectors on a track.
;; In: X = the drive
;; In: Y = the track, or the side of a track on a disk with two sides
;; Out: A = the count, 12 on the outer 16 tracks and 1 less for each 16 further in
;; Keeps: X, Y
CountSectors = $FF603A

;; The track where each 64 blocks start, on a disk with one side.
OneSidedTracks = $FF604F

;; The side of a track where each 64 blocks start, on a disk with two: the track times 2, and the side.
TwoSidedTracks = $FF605C

;; The sector where each 64 blocks start, on a disk with one side.
OneSidedSectors = $FF6075

;; The sector where each 64 blocks start, on a disk with two.
TwoSidedSectors = $FF6082

;; Checks a block's number, against a disk with two sides even when it has one.
;; In: BlockNumber = the block
;; Out: carry = set for an error, with <ERROR_BAD_BLOCK>
CheckBlock = $FF609B

;; The counts of blocks for one side and two, low bytes first. Nothing reads them.
UnusedBlockCounts = $FF60BD

;; The first byte's two high bits, from the six bits of a group's first nibble.
GcrHighBits1 = $FF60C1

;; The second byte's.
GcrHighBits2 = $FF6101

;; The third byte's.
GcrHighBits3 = $FF6141

;; Reads the next address field, through its hook: normally <ReadAddressDefault>.
ReadAddressField = $FF61C4

;; Reads the next address field on <Side>. It looks at about 1,950 nibbles for its mark.
;; Out: FieldTrack, FieldSector, FieldSide, FieldFormat, FieldChecksum = the field
;; Out: DriveSides = bit 7 set for the drive when the field says that the disk has two sides, in ROM 00 and ROM 01
;; Out: SidesRead = the same bit, in ROM 03
;; Out: SearchPages = negative when there was no mark: $FF, or $80 in ROM 03 when the disk does not turn
;; Out: ErrorCode = <ERROR_OFFLINE> for a disk that does not turn, in ROM 03
;; Out: carry = set for an error, with <DISK_ERROR_BAD_ADDRESS> in <DiskErrors>
ReadAddressDefault = $FF61C8

;; Selects <Side>'s head, and has the IWM read.
;; Keeps: X, Y
SelectHead = $FF622D

;; Reads the data field after an address field, through its hook: normally <ReadDataDefault>.
ReadDataField = $FF6240

;; Reads a data field into the nibble lanes, whose bytes are not yet in the order of the block: each group of four
;; nibbles is three bytes' high bits and the low six of each. In ROM 03, `DirectRead` sends this to `ReadDataDirect`.
;; In: FieldSector = the sector of the address field
;; Out: carry = set for an error: no mark or another sector, without a bit in <DiskErrors>; or <DISK_ERROR_BAD_CHECKSUM>
;;   or <DISK_ERROR_BAD_EPILOGUE>
ReadDataDefault = $FF6244

;; Takes a block from the buffer into the nibble lanes, each byte exclusive-ORed with a checksum that the bytes before
;; it make. It also works out the first group's high bits.
;; In: X = the first group: <LAST_GROUP> for a block with its tags, <LAST_DATA_GROUP> for one without
;; In: Y = 0
;; In: BufferPointer = the block
;; Out: Checksum0, Checksum1, Checksum2 = the checksums, and ChecksumHighBits = the high bits of the three
;; Out: Nibble0, Nibble1, Nibble2 = the first group's bytes, and B = their high bits
Nibblize = $FF6320

;; Writes the data field after an address field, through its hook: normally <WriteDataDefault>.
WriteData = $FF639A

;; Writes a data field from the nibble lanes: sync bytes, the mark, the sector, 175 groups of four nibbles but for the
;; last one's fourth, the checksums and the end.
;; In: FieldSector = the sector of the address field
;; In: B = as <Nibblize> left it, with <Nibble0> to <Nibble2> and <Checksum0> to <ChecksumHighBits>
WriteDataDefault = $FF639E

;; Puts the block in the nibble lanes into the buffer, without its tags when `TaggedBlocks` is 0, or in ROM 00 when
;; <Command> is below 8.
;; Out: X, Y = the count of its bytes, low byte first
StoreBlock = $FF6459

;; Compares the count of bytes stored with the block's. X and Y have 16 bits.
;; In: Y = the count
;; Out: carry = set at the block's end
IsBlockDone = $FF649D

;; Finds the drives: each has <DRIVE_WITHOUT_UNIT> in <DriveUnits> until <Initialize>. <DriveSides> says two sides for
;; both, whatever <StartDrives> found.
;; Out: DrivesWithoutUnit = the count of drives
DetectDrives = $FF64AB

;; Looks for a drive on the drive line: its step direction must go where the commands say.
;; Out: carry = set without a drive
;; Keeps: X, Y
DetectDrive = $FF64DA

;; Status 6: gives the address of the drives' variables, from <ExtendedCall>, in 4 bytes.
;; Out: X, Y = 4, the count of bytes
StatusVariables = $FF64FB

;; Status 7: gives the address of the nibble lanes in 4 bytes.
;; Out: X, Y = 4, the count of bytes
StatusBuffers = $FF651B

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF9212

