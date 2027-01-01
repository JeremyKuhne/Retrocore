; rom: $3C00-$55FF sha256=6ed858c6cdbe3401a604dfbc4de2576ccd745c5437687e4604491d8ce7d1a121
; bank: $FF
; a16: $43F0-$43F2
; a16: $46AF-$46D8
; a16: $5223-$5225
; i16: $41EE-$41F0
; i16: $43BC-$43C6
; i16: $46AC-$46AE
; i16: $46CC-$46CE
; i16: $50F4-$5103
; i16: $5203-$5205
; data: $3C74-$3DFF
; data: $3E02-$3E03
; data: $3E44-$3E59
; data: $3EAC-$3ED3
; data: $3EEF-$3EFE
; data: $3F23-$3F37
; data: $3FC4-$3FC6
; data: $447A-$4489
; data: $4519-$452E
; data: $49FF-$4A04
; data: $4B1E-$4B69
; data: $4B8C-$4C4E
; data: $4DC1-$4E17
; data: $5376-$55FF
;; The names of the Apple IIgs's Disk35, ROM 03, $3C00-$55FF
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

;; The kind of a disk with one side: 800 blocks.
KIND_ONE_SIDE = 2

;; The place in the list of the track, times 2, and the side.
RAW_LIST_TRACK = 2

;; There is no disk.
SENSE_NO_DISK = 2

;; The bit of <DiskErrors> for a head on another track.
DISK_ERROR_WRONG_TRACK = 4

;; Steps the head by a track.
DRIVE_STEP = 4

;; The kind of a disk with two sides: 1,600 blocks.
KIND_TWO_SIDES = 4

;; The place in the list of the sector, with 1 added; 0 reads nibbles after a mark.
RAW_LIST_SECTOR = 4

;; The bit of <SpeedRegister> that makes the machine slow while slot 6's motor is on.
SPEED_SLOT_6_MOTOR = 4

;; The status byte's bit for a disk that cannot be written.
STATUS_WRITE_PROTECTED = 4

;; The command `Init`.
COMMAND_INIT = 5

;; The place in the list of the count of nibbles, 2 bytes, or of tracks' sides, 1 byte.
RAW_LIST_COUNT = 6

;; The bit of <DiskErrors> for a data field that ends another way.
DISK_ERROR_BAD_EPILOGUE = 8

;; The largest interleave that <SetInterleave> takes.
MOST_INTERLEAVE = 8

;; The place in the list of the mark's length less 1, or 0 for no mark.
RAW_LIST_MARK_LAST = 8

;; The motor is off.
SENSE_MOTOR_OFF = 8

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; The command `Write`, whose blocks have tags.
COMMAND_WRITE = 9

;; The place in the list of the mark, first byte first.
RAW_LIST_MARK = 10

;; The disk does not turn at its speed yet.
SENSE_NOT_READY = 11

;; The option for a disk with two sides and an interleave of 2.
OPTION_INTERLEAVE_2 = 12

;; The disk was switched.
SENSE_SWITCHED = 12

;; Ejects the disk.
DRIVE_EJECT = 13

;; The bits of <FormatKinds> for an option's flags.
KIND_FLAGS = 15

;; The bit of <DiskErrors> for a data field with a wrong checksum.
DISK_ERROR_BAD_CHECKSUM = 16

;; The bit of <DriveSides> for a disk whose motor was on before.
DISK_STARTED = 16

;; The status byte's bit for a disk in the drive.
STATUS_ONLINE = 16

;; No drive has the unit.
;; Also: BADUNIT (IIGSFR87)
ERROR_BAD_UNIT = 17

;; The bits of <DriveStates> for the kind of the disk: its place in <KindBlocks>, or 0 when it is not known.
STATE_KIND = 31

;; The bit of <DiskErrors> for no address field, or a bad one.
DISK_ERROR_BAD_ADDRESS = 32

;; The bit of <DriveSides> for a SuperDrive. Only <DetectDrives> uses it.
DRIVE_SUPER = 32

;; The bit of <DriveStates> for a disk that cannot be written.
STATE_WRITE_PROTECTED = 32

;; The bits of <DiskErrors> when <ReadNibbles> does not find its mark.
DISK_ERROR_NO_RAW_MARK = 33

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

;; The bit of <DriveStates> for a drive without a disk.
STATE_NO_DISK = 64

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

;; The bytes of a block with its tags.
TAGGED_BLOCK_SIZE = 524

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

;; The list of <ReadRaw>, with its bank.
RawList = $4A

;; The unit.
Unit = $4E

;; The exclusive OR of an address field's values.
HeaderChecksum = $4F

;; The place in the list where <PutOption> puts the next option, with its bank.
OptionPointer = $4F

;; The place after the mark in the list of <ReadNibbles>.
RawMarkEnd = $4F

;; The checksum that goes with a group's first byte.
Checksum0 = $50

;; Bit 7 is set when the list of <ReadNibbles> has a mark.
RawHasMark = $50

;; The checksum that goes with a group's third byte.
Checksum1 = $51

;; The count of nibbles to read, 2 bytes.
RawCount = $51

;; The checksum that goes with a group's second byte.
Checksum2 = $52

;; The high bits of the three checksums.
ChecksumHighBits = $53

;; The page of the buffer for the first sector of a track that <ReadTracks> reads.
TrackPage = $54

;; A group's first byte, to write.
Nibble0 = $55

;; A group's second byte, to write.
Nibble1 = $56

;; A group's third byte, to write.
Nibble2 = $57

;; The six bits of a group's first nibble; or the checksums' high bits, with the byte after it.
GroupHighBits = $58

;; The low bits of a block's number, on their way to its count of 64s.
BlockBits = $5A

;; The turns left of a millisecond.
DelayCount = $5A

;; The side in the address field.
FoundSide = $5A

;; The count of the bytes for <Marks>.
ListCount = $5A

;; The place of the sector being written.
Place = $5A

;; The nibbles left in the search for an address field, divided by 256.
SearchPages = $5A

;; The sectors of the track being looked at.
SectorsHere = $5A

;; The milliseconds left.
Milliseconds = $5B

;; The sectors left to check.
SectorsLeft = $5B

;; The count of marks that were not the one <ReadRawSector> wants.
SectorsPassed = $5B

;; Counts the passes of 200 groups of sync bytes: there is one.
SyncPasses = $5B

;; The tries left for a track.
TriesLeft = $5C

;; The buffer's page while <ReadTracks> changes it.
SavedBufferPage = $5D

;; Bit 7 would have <StatusDevice> keep the disk port. <StatusCommand> clears it, and nothing here sets it.
PortKept = $5F

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; The sector in each place of the track, $FF for none, in bank $E1. `ReadTracks` keeps in it what sectors are to come.
InterleaveMap = $0F00

;; Inherit: <Apple2gsSmartPort:SmartPortService>
SmartPortService = $5603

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

;; The register that says which pages of the fast memory are not copied to the slow memory.
;; Also: SHADOW (IIGSFR87)
ShadowRegister = $C035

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


;; Starts the machine from the AppleTalk network, with the network on the printer port, slot 1.
StartFromNetwork1 = $C1E0

;; Starts the machine from the AppleTalk network, with the network on the modem port, slot 2.
StartFromNetwork2 = $C2E0

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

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
CursorCharacter = $E10135

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <Apple2gsMonitor:CheckCursorTaken> clears it.
OutputState = $E10137

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = $E10138

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = $E10139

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

;; Bits 7-6 of a byte of the ADB microcontroller's memory, $E8, which ROM 03 reads at power-up.
MicrocontrollerFlags = $E101A5

;; Where the AppleTalk network is: 0 for nowhere, 1 for the printer port and 2 for the modem port.
NetworkPort = $E101C1

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; The count of the first run of <SectorImage>, 2 bytes.
ImageFirstCount = $E10C00

;; The first byte of each group, exclusive-ORed with its checksum when it is to be written. Group 0 has none.
NibbleLane1 = $E10C00

;; An empty sector for a format, first byte first, in three runs: a count and as many bytes, a count and one byte that
;; stands for all of them, and a count and as many bytes.
SectorImage = $E10C00

;; The first run of <SectorImage>: the sync bytes, the address field, and the start of the data field.
ImageFirstRun = $E10C02

;; The sync bytes of <SectorImage>.
ImageSync = $E10C02

;; The bytes from <Marks> in <SectorImage>, first byte first.
ImageMarks = $E10C43

;; The track in the address field of <SectorImage>.
ImageTrack = $E10C47

;; The sector's number in the address field of <SectorImage>.
ImageSector = $E10C48

;; The side in the address field of <SectorImage>.
ImageSide = $E10C49

;; The format in the address field of <SectorImage>.
ImageFormat = $E10C4A

;; The checksum in the address field of <SectorImage>.
ImageChecksum = $E10C4B

;; The sector's number in the data field of <SectorImage>.
ImageDataSector = $E10C58

;; The count of the byte that <SectorImage> has once for many, 2 bytes. It comes right after the first run.
ImageRepeatCount = $E10C59

;; That byte: <ENCODED_ZERO>.
ImageRepeatByte = $E10C5B

;; The count of the last run of <SectorImage>, 2 bytes.
ImageLastCount = $E10C5C

;; The last run of <SectorImage>: the data field's end.
ImageLastRun = $E10C5E

;; The second byte of each group.
NibbleLane2 = $E10D00

;; The third byte of each group from 2.
NibbleLane3 = $E10E00

;; The last call's error, or 0. Nothing here reads it.
LastError = $E10F10

;; The status byte that <StatusDevice> gave last. Nothing here reads it.
LastStatus = $E10F11

;; The last call: the 12 bytes from <BufferPointer>, but with the unit in the place of the sixth. Nothing here reads it.
LastParameters = $E10F12

;; <COMMAND_EXTENDED> for an extended call, or 0.
ExtendedCall = $E10F1E

;; The count of drives that <DetectDrives> found. Nothing here reads it.
DriveCount = $E10F1F

;; Each drive's unit, <DRIVE_WITHOUT_UNIT>, or 0 when there is no drive.
DriveUnits = $E10F20

;; Bit 7 is set when a drive's disk has two sides. <DISK_STARTED> and <DRIVE_SUPER> are here too.
DriveSides = $E10F24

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

;; Bit 7 is the address field's for a disk with two sides.
SidesRead = $E10F2F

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

;; The tries left for a side of a track in <ReadTracks>.
SectorTries = $E10F36

;; The tries left for a sector, or the looks left for a disk that comes out.
FieldTries = $E10F37

;; The count of drives that wait for <Initialize>.
DrivesWithoutUnit = $E10F39

;; The track of each drive's head, with bit 7 set when it is not known.
HeadTracks = $E10F3A

;; What each drive's disk is: <STATE_KIND> and three bits.
DriveStates = $E10F3E

;; Bit 7 is set when a read goes right into the buffer.
DirectRead = $E10F42

;; What a command but Status starts by clearing: 7 bytes.
ErrorInformation = $E10F43

;; What went wrong as a sector was looked for: <DISK_ERROR_WRONG_TRACK> and the others.
DiskErrors = $E10F44

;; The count of bad fields, and of those on the right track that were not the one wanted.
FieldsSkipped = $E10F45

;; The command's error, or 0.
ErrorCode = $E10F4B

;; The state before <CheckDriveState> brought it up to date.
PreviousState = $E10F4C

;; What <DetectDrives> sets to $A0. Nothing in the ROM reads it.
DetectMark = $E10F4D

;; The count of sides that <ReadTracks> has left to read.
TracksLeft = $E10F4E

;; A format's interleave.
Interleave = $E10F4F

;; <TWO_SIDES>, or 0 for a format of one side.
FormatSides = $E10F50

;; $FF for blocks with their tags, or 0.
TaggedBlocks = $E10F51

;; Each drive's option from <SetFormatOptions>, or 0.
ChosenFormats = $E10F52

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
ResetNetwork = $FE0010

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
CallDrives = $FF3C00

;; Makes <FormatDisk> write two sides with an interleave of 4 again. In ROM 03 it also takes back both drives' format
;; options.
ResetFormat = $FF3C41

;; Copies <DefaultHooks> to <HookTable>.
;; Keeps: Y
ResetHooks = $FF3C52

;; Copies <DefaultMarks> to <Marks>.
;; Keeps: Y
ResetMarks = $FF3C60

;; Ends the command with <ERROR_NO_DRIVE>. Nothing calls this. Falls into <SetError>.
;; Out: carry = set
NoDriveError = $FF3C6D

;; Ends the command with an error.
;; In: A = the error
;; Out: ErrorCode = the error, carry = set
;; Keeps: X, Y
SetError = $FF3C6F

;; Half the milliseconds that a format gives the disk to its speed when it starts a zone of 16 tracks, for <WaitTwice>.
SpeedChangeTimes = $FF3C74

;; The count of blocks of each kind of disk that <STATE_KIND> has, by its number, which is twice its place here: 0 for
;; none, <KIND_ONE_SIDE>, <KIND_TWO_SIDES>, and four that this source never finds in a drive.
KindBlocks = $FF3C79

;; The six bits of each nibble from $96 to $FF, read as `GcrDecode - FIRST_DISK_BYTE,x` with the nibble in X. A byte
;; that is not a nibble gives itself.
GcrDecode = $FF3C96

;; The nibble for each value of six bits, four times over: the two high bits of an index do not count.
GcrEncode = $FF3D00

;; Takes back a data bank from the stack, and returns to another bank. Nothing in the ROM calls this.
UnusedReturn = $FF3E00

;; What <ResetHooks> puts in <HookTable>: its count of bytes, then two jumps for each hook, to the drive's own routine.
;; <SetHook> makes a call of the first.
DefaultHooks = $FF3E02

;; What <ResetMarks> puts in <Marks>. Each part is written last byte first.
DefaultMarks = $FF3E44

;; Runs <Command> through its hook: normally <RunCommandDefault>.
RunCommand = $FF3E5A

;; Runs <Command> for the drive that has <Unit>.
;; In: Unit = the unit
;; Out: ErrorCode = the error, or 0
;; Out: carry = set for an error, but anything after <Initialize>, <StatusDevice> and <StatusDescription>
;;
;; ROM 00 and ROM 01 run a command for a unit that no drive has on the second drive, and look for the drive only when
;; every drive has its unit. ROM 03 ends it with `ERROR_BAD_UNIT`, and does not select the drive here.
RunCommandDefault = $FF3E5E

;; The commands' routines.
CommandRoutines = $FF3EAC

;; The commands' counts of parameters, with <COMMAND_SENDS> for those that take bytes from the buffer or a list.
;; ROM 03's 10 and 12 take a list too, without the bit.
CommandCounts = $FF3EC6

;; SmartPort's Status: gives what <StatusCode> asks for, through <StatusRoutines>.
;; In: BufferPointer = the list to fill
;; Out: X, Y = the count of its bytes, low byte first
;; Out: PortKept = 0 in ROM 03
StatusCommand = $FF3ED4

;; The status codes' routines, less 1.
StatusRoutines = $FF3EEF

;; Status 3: the device information block, which is <StatusDevice>'s bytes and <DeviceDescription>.
;; Out: X, Y = the count of bytes
StatusDescription = $FF3EFF

;; The end of the device information block: the name's length, the name in 16 letters, the type and subtype, and the
;; version, low byte first.
DeviceDescription = $FF3F23

;; Status 5: puts the 9 bytes from <ErrorInformation> in the list. The last is <ErrorCode>, which the call has cleared.
;; Out: X, Y = 9, the count of bytes
StatusErrors = $FF3F38

;; Status 0: the device's status byte and its count of blocks, 3 bytes or an extended call's 4. The disk is looked at,
;; and read when its kind is not known. The byte has <STATUS_DISK_SWITCHED>, in an extended call, after a disk was
;; switched or put in.
;; In: X = the drive
;; Out: LastStatus = the status byte
;; Out: X, Y = the count of bytes
StatusDevice = $FF3F4A

;; Three bits of the status byte, which <StatusDevice> of ROM 01 looks up. Nothing here reads them.
UnusedStatusBits = $FF3FC4

;; SmartPort's `ReadBlock`.
;; In: BlockNumber = the block
;; In: BufferPointer = the buffer
;; In: TaggedBlocks = $FF for a block with its tags, after ROM 00, which looks at <Command> instead
;; Out: X, Y = the count of bytes in ROM 00 and ROM 01. ROM 03 gives 1 less, or 0 for a block that it read right into
;;   the buffer.
ReadBlockCommand = $FF3FC7

;; SmartPort's `WriteBlock`. It takes the bytes from the buffer before it looks at the disk. Falls into <TransferBlock>.
;; In: BlockNumber = the block
;; In: BufferPointer = the buffer
;; In: TaggedBlocks = $FF for a block with its tags, after ROM 00, which looks at <Command> instead
WriteBlockCommand = $FF3FCA

;; Finds a block's sector and reads or writes it. A disk whose kind is not known is read first.
;; In: carry = set to write
;; In: Command = <COMMAND_READ_BLOCK>, or <COMMAND_WRITE_BLOCK> with the block in the nibble lanes
TransferBlock = $FF3FE6

;; Tells if <ReadDataDirect> can put a block right in the buffer: not one with its tags, and not in memory that is slow,
;; that has switches or the text pages, or that <ShadowRegister> copies to the slow memory. It lets the switches and the
;; text pages pass when no graphics are copied.
;; In: BufferPointer = the buffer
;; Out: DirectRead = $FF for a buffer that will do, or 0
TestDirectRead = $FF40AA

;; Tells if a page of bank 0 or 1 will do for <TestDirectRead>. $D0 to $FE and $A0 to $BF do, and $0C to $1F.
;; In: A = the bits of <ShadowRegister> for the graphics, each set when its pages are not copied
;; In: X = the page
;; In: Y = the bank
;; Out: carry = set when it will not do
;; Keeps: A, X, Y
TestPage = $FF40E5

;; SmartPort's `Format`, through its hook: normally <FormatDisk>.
FormatCommand = $FF4123

;; Writes every track of the disk and checks each, in up to 10 tries, then reads the disk's kind. A disk that fails is
;; ejected.
;; In: FormatSides = $80 for two sides, 0 for one
;; In: Interleave = the places from one sector to the next
;; Out: carry = set for an error
;; Out: FormatSides, Interleave = as <ResetFormat> leaves them, when an option was chosen and the format went well
FormatDisk = $FF4127

;; Writes a track of empty sectors, through its hook: normally <WriteTrackDefault>.
WriteTrack = $FF4193

;; Writes one side of a track: 200 groups of sync bytes, then each sector whole from <SectorImage>, without a stop
;; between them.
;; In: Track, Side = the track and its side
;; Out: carry = clear, or set in ROM 03 for a disk that does not turn or a byte that came too late
;; Out: ErrorInformation = 0 or `ERROR_WRITE_UNDERRUN`, in ROM 03
WriteTrackDefault = $FF4197

;; Puts an empty sector in <SectorImage>, first byte first: 13 groups of sync bytes, the marks that <Marks> has with the
;; places of the address field, 703 nibbles of 0 as one with its count, and the data field's end.
MakeSectorImage = $FF428E

;; Makes <InterleaveMap> for the track, and puts the first sector's address field in <SectorImage>.
;; In: TrackSectors = the count of sectors
;; In: Interleave = the places from one sector to the next
;; Out: HeaderChecksum = the track, side and format, exclusive-ORed: a sector's number with it is the field's checksum
MakeInterleave = $FF42E0

;; Checks the track that was just written, through its hook: normally <VerifyTrackDefault>.
;; Out: carry = set when it is bad
VerifyTrack = $FF4362

;; Reads the track's sectors as they come. Each must be there once.
;; In: TrackSectors = the count of sectors
;; Out: carry = set when an address or data field does not read, or a sector comes again or is not one of the track's
VerifyTrackDefault = $FF4366

;; Command 11: gives the options in a list, for GS/OS's call of that name. The list starts with 8 bytes: the count of
;; options, the count of those to show, the one to recommend and the disk's own kind. Each option then has 16 bytes: its
;; number, the option that goes with it, which stays 0, <FormatKinds>'s flags, the count of blocks in 4 bytes, the bytes
;; of a block, the interleave and the size in kilobytes. The disk is read when its kind is not known.
;; In: BufferPointer = the list
;; In: Parameters = the size of the list, from 58. All of it is cleared up to 768 bytes, and 513 bytes of a longer one
;; Out: X, Y = 56, the count of its bytes
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER> or <ERROR_OFFLINE>
GetFormatOptions = $FF4397

;; Puts an option in the list, and after it the one that <FormatKinds> links to it, which it adds to both counts.
;; In: A = the option
;; In: OptionPointer = the place, whose bytes are 0
;; Out: OptionPointer = the place after it
PutOption = $FF4411

;; What <PutOption> says of each option, by its number: the interleave times 16 with <KIND_FLAGS>, and the option that
;; it links to, or 0.
FormatKinds = $FF447A

;; Command 10: chooses one of <GetFormatOptions>'s options for the next format. The list has the option's number, or 0
;; to take the choice back, and may have an interleave, 1 to 8, for it; each has 2 bytes. An odd number, or one from 13,
;; is an error, but a kind of <KindBlocks> that is not offered is not.
;; In: BufferPointer = the list
;; In: Parameters = the count of its bytes: 0, 2 or 4; 0 takes the format back, but not the drive's choice
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER> or <ERROR_BAD_CONTROL>
SetFormatOptions = $FF448A

;; Goes back to a format of two sides with an interleave of 4, if the drive has an option from <SetFormatOptions>.
;; In: X = the drive
;; Keeps: X, Y
TakeBackFormat = $FF44EE

;; SmartPort's Control: does what <ControlCode> asks for, through <ControlRoutines>.
;; In: BufferPointer = the control list
ControlCommand = $FF4501

;; The control codes' routines, less 1.
ControlRoutines = $FF4519

;; Control codes 1 to 3, which the drive does not have.
NoControl = $FF452F

;; Control code 0: the format, the hooks and the marks go back to what they are at the start.
ResetDevice = $FF4532

;; Another jump to the error, and a return. Nothing uses them.
UnusedControl = $FF453B

;; Control code 4: ejects the disk. The control list is not read.
EjectControl = $FF453F

;; SmartPort's Init: gives <Unit> to the first drive that waits for one.
;; Out: ErrorCode = <INIT_LAST> when no drive took the unit, as the SmartPort bus's devices answer
Initialize = $FF4549

;; SmartPort's `Read`: a block with its 12 tag bytes before its 512.
;; In: Parameters = the count of bytes, <TAGGED_BLOCK_SIZE>, then the block's number
;; Its results are <ReadBlockCommand>'s, or <CheckTagged>'s error.
ReadTagged = $FF456D

;; SmartPort's `Write`: a block with its 12 tag bytes before its 512.
;; In: Parameters = the count of bytes, <TAGGED_BLOCK_SIZE>, then the block's number
;; Its results are <WriteBlockCommand>'s, or <CheckTagged>'s error.
WriteTagged = $FF457E

;; Checks the count of bytes of a `Read` or `Write`, and moves its block number down to <BlockNumber>, over the count.
;; Out: carry = set for another count than <TAGGED_BLOCK_SIZE>, with <ERROR_BAD_CONTROL_PARAMETER>
;; Keeps: Y
CheckTagged = $FF458F

;; Control code 5: the list has a hook's number, 1 to 8, and a routine's address, 3 bytes, low byte first. The hook
;; then calls the routine with JSL, and goes on to the drive's own routine; with bit 7 of the number set, it returns
;; instead, and so does a routine put in later without the bit, until <ResetHook>.
SetHook = $FF45A8

;; Checks a control list's count of bytes.
;; In: A = the count it must have
;; Out: Y = 2, the list's next byte
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER>
CheckListCount = $FF45F1

.scope CheckListCount

;; No error.
Good = $FF45FD

.endscope


;; Control code 6: the list has a hook's number, whose hook goes back to the drive's own routine, or 0 for all of them.
;; A number over 8 takes a byte that is not there from the stack, on its way to the error.
ResetHook = $FF4607

;; Control code 7: the list has the first byte's place in <Marks> and the bytes. A list with no byte after the place
;; changes 256.
SetMark = $FF4630

.scope SetMark

;; No error, even after one: <CheckListCount::Good> takes it back.
Return = $FF4644

.endscope


;; Control code 8: the list has a place in <Marks>, and its count of bytes is 1 more than those that go back to what
;; they are at the start.
ResetMark = $FF4647

;; Checks a control list for <Marks>: the bytes must fit.
;; Out: ListCount = the count of bytes after the place
;; Out: Y = 2, the place in the list
;; Out: carry = set for an error, with <ERROR_BAD_CONTROL_PARAMETER>
CheckMarks = $FF465E

;; Control code 9: the list has one byte, whose bit 7 makes <FormatDisk> write two sides.
SetSides = $FF467C

;; Control code 10: the list has one byte, the interleave for <FormatDisk>, 1 to <MOST_INTERLEAVE>.
SetInterleave = $FF468D

;; Status 6: gives the address of the drives' variables, from <ExtendedCall>, in 4 bytes.
;; Out: X, Y = 4, the count of bytes
StatusVariables = $FF46A7

;; Status 7: gives the address of the nibble lanes in 4 bytes.
;; Out: X, Y = 4, the count of bytes
StatusBuffers = $FF46C7

;; Makes the machine and the IWM ready for the drives. ROM 01 turns the drive line on; ROM 03 turns it off, sets the
;; IWM's mode itself, and keeps the call.
;; In: X = the unit
;; In: Command = the command, with <COMMAND_EXTENDED>
;; Out: Unit = the unit
;; Out: ExtendedCall = <COMMAND_EXTENDED> or 0, and <Command> without it
;; Out: LastParameters = the 12 bytes from <BufferPointer>, but with the unit for the sixth, in ROM 03
;; Out: DBR = $E1
Prepare = $FF46DD

;; Reads an address field for the disk's sides, in up to 3 tries, and keeps the disk's kind: <KIND_ONE_SIDE> or
;; <KIND_TWO_SIDES>.
;; Out: DriveStates = the drive's kind, and <STATE_WRITE_PROTECTED> as it was
;; Out: DriveSides = bit 7 set for the drive when the disk has two sides
;; Out: carry = set when no field reads
;; Out: X = the drive, without an error
ReadDiskKind = $FF472F

;; Reads the disk for its kind, from track 0, unless there is none.
;; In: X = the drive, which is selected
;; Out: Drive = the drive
;; Out: carry = set for an error, with A = <ERROR_OFFLINE> or <ERROR_IO>; without one it and A are as they were
IdentifyDisk = $FF4768

;; Finds the drives: each has <DRIVE_WITHOUT_UNIT> in <DriveUnits> until <Initialize>, and <DRIVE_SUPER> in <DriveSides>
;; when it is a SuperDrive. A disk in a drive is read for its kind, and ejected when it does not read.
;; Out: DrivesWithoutUnit, DriveCount = the count of drives
DetectDrives = $FF4796

;; Looks for a drive on the drive line: its step direction must go where the commands say.
;; Out: carry = set without a drive
;; Keeps: X, Y
DetectDrive = $FF4802

;; Moves the head to a track. In ROM 00 and ROM 01 nothing calls this. Falls into <MoveHead>.
;; In: A = the track
SeekTrack = $FF4823

;; Moves the head to <Track>, through its hook: normally <SeekDefault>.
;; Out: carry = set when it did not get to track 0 on the way
MoveHead = $FF4826

;; Moves the head to <Track>, from track 0 when the drive's track is not known. ROM 00 and ROM 01 start the motor for
;; it.
;; Out: TrackSectors = the count of sectors on the track
;; Out: carry = set when the head did not get to track 0
SeekDefault = $FF482A

;; Moves the head by tracks, and waits about 0.14 ms after the last, at the fast speed.
;; In: X = the count of tracks
;; Keeps: Y
StepHead = $FF486F

;; Moves the head to track 0: out by 80 tracks unless it is there, then waits until the drive says so.
;; Out: carry = set when it never does
;; Out: HeadTracks = 0 for the drive
FindTrack0 = $FF4882

;; Ejects the disk, if there is one: up to 3 times, with about 2 seconds for each. While it does not come out,
;; <EjectPending> has the drive, and each call tries again. The head goes to track 79 first, and the motor gets 6 ms for
;; each track from there to where the head was, 204 ms at least, to stop.
;; Out: carry = set when it did not come out
;; Out: X = the drive, without an error
Eject = $FF48AE

;; Waits until the disk turns at its speed, for about 1.2 seconds at most.
;; Out: carry = set when it does not
WaitReady = $FF4925

;; Turns the motor on when it is off, and waits for it: 500 ms the first time for a disk, and 100 ms later.
;; In: Drive = the drive
;; Out: X = the drive, if the motor was off
StartMotor = $FF4947

;; Puts <Side> on the head line. Nothing calls this.
;; Keeps: X, Y
SelectSideLine = $FF496B

;; Reads one of the drive's sense lines.
;; In: A = the line, as `SENSE_NO_DISK`
;; Out: negative = the line
;; Keeps: X, Y
SenseLine = $FF497B

;; Gives the drive a command.
;; In: A = the command, as `DRIVE_STEP`
;; Keeps: X, Y
SendCommand = $FF4985

;; Puts the number of one of the drive's sixteen registers on its lines: bit 0 on CA2 (phase 2), bit 1 on the head line,
;; bit 2 on CA0 and bit 3 on CA1.
;; In: A = the register
;; Keeps: X, Y
SelectRegister = $FF498F

;; Selects a drive if there is one. Falls into <SelectDrive> when there is.
;; In: X = the drive
;; Out: carry = set without a drive
;; Keeps: X, Y
SelectDriveInUse = $FF49BD

;; Selects a drive, and turns the drive line on.
;; In: X = the drive
;; Out: carry = clear
;; Keeps: X, Y
SelectDrive = $FF49C3

;; Turns the drive line off. The motors keep turning. Nothing calls this in ROM 03.
;; Keeps: X, Y
DeselectDrives = $FF49CB

;; Selects a drive, and brings its state up to date.
;; In: X = the drive
;; Out: overflow = set without a disk
;; Out: negative = set when the disk was switched
;; Out: zero = clear for a disk that cannot be written
;; Out: PreviousState = the state before
;; Keeps: X
CheckDriveState = $FF49CF

;; The lines that <CheckDriveState> reads, last first.
DiskLines = $FF49FF

;; The bit of the state for each line.
StateBits = $FF4A02

;; Checks that the drive has a disk, that it is the same one, and that it can be written. A disk that was switched is
;; another one, whose kind is not known.
;; In: carry = set to write
;; Out: X = the drive
;; Out: carry = set for an error, with A = <ERROR_OFFLINE>, <ERROR_DISK_SWITCHED> for an extended call, or
;;   <ERROR_WRITE_PROTECTED>
;; Out: negative = set, without an error, when the disk's kind is not known
;; Out: overflow = set without a disk
CheckDisk = $FF4A05

;; Clears the line that says the disk was switched.
;; Out: carry = set in an extended call, with A = <ERROR_DISK_SWITCHED>; or clear, with A = 0
;; Keeps: X, Y
ClearSwitched = $FF4A4C

;; Waits twice as long as <Wait>: calls it, and falls into it.
;; In: A = half the milliseconds
;; Keeps: X, Y
WaitTwice = $FF4A5D

;; Waits, at the slow speed.
;; In: A = the milliseconds
;; Keeps: X, Y
Wait = $FF4A62

;; Forgets a drive's disk: there is none. Falls into <ForgetKind>.
;; In: X = the drive
;; Out: DriveStates = <STATE_NO_DISK>, with the bits for protection and a switch as they were, and no kind
;; Keeps: X, Y
ForgetDisk = $FF4A7F

;; Forgets what a drive's disk is, since it may be another one: its sides, its kind, and that its motor was on. The
;; track of the head is not known either.
;; In: X = the drive
;; Out: HeadTracks = $FF for the drive
;; Keeps: X, Y
ForgetKind = $FF4A87

;; Makes <DriveSides> say what the disk's kind does: one side for <KIND_ONE_SIDE>, and two for any other. Falls into
;; <LocateBlock>.
;; In: Drive = the drive
;; Out: X = the drive
SetDiskSides = $FF4A9D

;; Finds a block's place on the disk.
;; In: BlockNumber = the block
;; In: X = the drive, whose <DriveSides> says how many sides the disk has
;; Out: Track, Side, Sector = the place
LocateBlock = $FF4AB6

;; Gives the sectors on a track.
;; In: X = the drive
;; In: Y = the track, or the side of a track on a disk with two sides
;; Out: A = the count, 12 on the outer 16 tracks and 1 less for each 16 further in
;; Keeps: X, Y
CountSectors = $FF4B09

;; The track where each 64 blocks start, on a disk with one side.
OneSidedTracks = $FF4B1E

;; The side of a track where each 64 blocks start, on a disk with two: the track times 2, and the side.
TwoSidedTracks = $FF4B2B

;; The sector where each 64 blocks start, on a disk with one side.
OneSidedSectors = $FF4B44

;; The sector where each 64 blocks start, on a disk with two.
TwoSidedSectors = $FF4B51

;; Checks a block's number against <KindBlocks> for the disk's kind.
;; In: BlockNumber = the block
;; Out: carry = set for an error, with <ERROR_BAD_BLOCK>
CheckBlock = $FF4B6A

;; The first byte's two high bits, from the six bits of a group's first nibble.
GcrHighBits1 = $FF4B8C

;; The second byte's.
GcrHighBits2 = $FF4BCC

;; The third byte's.
GcrHighBits3 = $FF4C0C

;; Reads the next address field, through its hook: normally <ReadAddressDefault>.
ReadAddressField = $FF4C4F

;; Reads the next address field on <Side>. It looks at about 1,950 nibbles for its mark.
;; Out: FieldTrack, FieldSector, FieldSide, FieldFormat, FieldChecksum = the field
;; Out: DriveSides = bit 7 set for the drive when the field says that the disk has two sides, in ROM 00 and ROM 01
;; Out: SidesRead = the same bit, in ROM 03
;; Out: SearchPages = negative when there was no mark: $FF, or $80 in ROM 03 when the disk does not turn
;; Out: ErrorCode = <ERROR_OFFLINE> for a disk that does not turn, in ROM 03
;; Out: carry = set for an error, with <DISK_ERROR_BAD_ADDRESS> in <DiskErrors>
ReadAddressDefault = $FF4C53

;; Selects <Side>'s head, and has the IWM read.
;; Keeps: X, Y
SelectHead = $FF4CC6

;; Reads the data field after an address field, through its hook: normally <ReadDataDefault>.
ReadDataField = $FF4CD9

;; Reads a data field into the nibble lanes, whose bytes are not yet in the order of the block: each group of four
;; nibbles is three bytes' high bits and the low six of each. In ROM 03, `DirectRead` sends this to `ReadDataDirect`.
;; In: FieldSector = the sector of the address field
;; Out: carry = set for an error: no mark or another sector, without a bit in <DiskErrors>; or <DISK_ERROR_BAD_CHECKSUM>
;;   or <DISK_ERROR_BAD_EPILOGUE>
ReadDataDefault = $FF4CDD

;; Reads a data field into the buffer, without its tags.
;; In: FieldSector = the sector of the address field
;; In: BufferPointer = the buffer
;; In: Checksum0, Checksum1, Checksum2 = 0
;; Out: carry = set for an error: no mark or another sector, without a bit in <DiskErrors>; or <DISK_ERROR_BAD_CHECKSUM>
;;   or <DISK_ERROR_BAD_EPILOGUE>, with bytes in the buffer
ReadDataDirect = $FF4E18

;; Takes a block from the buffer into the nibble lanes, each byte exclusive-ORed with a checksum that the bytes before
;; it make. It also works out the first group's high bits.
;; In: X = the first group: <LAST_GROUP> for a block with its tags, <LAST_DATA_GROUP> for one without
;; In: Y = 0
;; In: BufferPointer = the block
;; Out: Checksum0, Checksum1, Checksum2 = the checksums, and ChecksumHighBits = the high bits of the three
;; Out: Nibble0, Nibble1, Nibble2 = the first group's bytes, and B = their high bits
Nibblize = $FF4FB2

;; Writes the data field after an address field, through its hook: normally <WriteDataDefault>.
WriteData = $FF502C

;; Writes a data field from the nibble lanes: sync bytes, the mark, the sector, 175 groups of four nibbles but for the
;; last one's fourth, the checksums and the end.
;; In: FieldSector = the sector of the address field
;; In: B = as <Nibblize> left it, with <Nibble0> to <Nibble2> and <Checksum0> to <ChecksumHighBits>
WriteDataDefault = $FF5030

;; Puts the block in the nibble lanes into the buffer, last byte first, without its tags when <TaggedBlocks> is 0.
;; Out: X, Y = the count of its bytes less 1, low byte first
StoreBlock = $FF50EB

;; Command 12: reads tracks, nibbles or a sector as its list says.
;; In: BufferPointer = the buffer
;; In: RawList = the list, 3 bytes
;; Out: carry = set for an error, with <ERROR_BAD_COMMAND> for a call that is not extended,
;;   <ERROR_BAD_CONTROL_PARAMETER> for a list with another size, and <CheckDisk>'s or <ERROR_OFFLINE> or <ERROR_IO>
ReadRaw = $FF5141

;; Reads nibbles as they come, after a mark if the list has one. It looks at 2,000 nibbles for the mark.
;; In: RawList = the list, with <RAW_LIST_COUNT>, <RAW_LIST_MARK_LAST> and <RAW_LIST_MARK>
;; Out: carry = set when the mark is not there, with <DISK_ERROR_NO_RAW_MARK> in <DiskErrors>
ReadNibbles = $FF51C2

;; Reads a sector as it is on the disk: its address mark, the nibbles of the track and the sector, and those after them;
;; or it was to. Only the first byte of the mark is compared, so the nibbles after it are the mark's others. A
;; <RAW_LIST_SECTOR> of 1 thus finds an address field, and 12 a data field, and the buffer gets the address mark, last
;; byte first, the mark's second and third nibbles, and the nibbles of the field.
;;
;; It looks at about 10,000 nibbles for each mark, and at <SectorTries> other marks at most. Only <ReadTracks> sets that
;; count: this uses what its last call left.
;; In: RawList = the list, with <RAW_LIST_COUNT> and <RAW_LIST_SECTOR>
;; Out: carry = set for an error, with <DISK_ERROR_BAD_ADDRESS> in <DiskErrors>, or for a count under 5
ReadRawSector = $FF521C

;; Reads whole sides of tracks into the buffer, each sector at its place, in the order that they come by. Each side
;; gets two tries for each sector, and the head two for the track.
;; In: BufferPointer = the buffer, at the start of a page: the low byte stays as it is for every sector
;; In: Sector = the first track, times 2, and the side
;; In: TracksLeft = the count of sides to read, 0 for 256
;; Out: carry = set for an error, with <ERROR_IO>, <ERROR_BAD_CONTROL_PARAMETER> for a buffer that goes past its bank,
;;   <CheckDisk>'s or <IdentifyDisk>'s
;;
;; A disk that stops turning gives <DISK_ERROR_BAD_ADDRESS> for the error, as in <TransferBlock>.
ReadTracks = $FF5296

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as
;; <Apple2gsMonitor:DispatchFunction>.
SetFirmwareVectors = $FF7600

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

