; retrocore: style=strict
;; The 3.5-inch drives' memory, the disk's format, and what this source uses of the rest of the firmware.

; The bank, and the registers that the Monitor's equates do not have.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000

;; The bit of <SpeedRegister> that makes the machine slow while slot 6's motor is on.
SPEED_SLOT_6_MOTOR = %00000100

;; The disk port's register: <DISK_PORT_35> and <DISK_HEAD_LINE>.
;; Also: DISKREG (IIGSFR87)
DiskPort = $C031

;; The bit of <DiskPort> that gives the port to the 3.5-inch drives.
DISK_PORT_35 = %01000000

;; The bit of <DiskPort> for the drives' head line, SEL.
DISK_HEAD_LINE = %10000000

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

;; The IWM's mode for the drives: latched data, an asynchronous handshake, no delay for the motor and 2-microsecond
;; bits.
IWM_MODE_35 = $0F

; What the SmartPort code after this source has.

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSmartPort:SmartPortService>
SmartPortService = $5603
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSmartPort:SmartPortService>
SmartPortService = $5903

;; Inherit: <Apple2gsSmartPort:SetIwmMode>
SetIwmMode = $5906
.else
;; Inherit: <Apple2gsSmartPort:SmartPortService>
SmartPortService = $6543

;; Inherit: <Apple2gsSmartPort:SetIwmMode>
SetIwmMode = $6546
.endif

;; Inherit: <Apple2gsSmartPort:SmartPortValid>
SmartPortValid = $E10FB6

;; What <SmartPortValid> is while the drives are known.
SMARTPORT_VALID = $A5

; The call.

;; The buffer or the list, with its bank.
BufferPointer = $42

;; The command.
Command = $45

;; The bit of <Command> for an extended call.
COMMAND_EXTENDED = %01000000

;; The bit of <CommandCounts> for a command that takes bytes from the buffer or the list, but for ROM 03's
;; 10 and 12.
COMMAND_SENDS = %10000000

.if ROM_VERSION = 3
;; The count of commands.
COMMAND_COUNT = 13
.else
;; The count of commands.
COMMAND_COUNT = 10
.endif

;; The command `ReadBlock`.
COMMAND_READ_BLOCK = 1

;; The command `WriteBlock`.
COMMAND_WRITE_BLOCK = 2

.if ROM_VERSION = 3
;; The command `Init`.
COMMAND_INIT = 5
.endif

.if ROM_VERSION = 0
;; The command `Read`, whose blocks have tags.
COMMAND_READ = 8
.endif

.if ROM_VERSION != 1
;; The command `Write`, whose blocks have tags.
COMMAND_WRITE = 9
.endif

;; The command's count of parameters.
ParameterCount = $46

;; The command's parameters after the buffer.
Parameters = $48

;; The block's number, low byte first.
BlockNumber = Parameters

;; Status's code.
StatusCode = Parameters

;; Control's code.
ControlCode = Parameters

.if ROM_VERSION = 0
;; The count of status codes.
STATUS_CODES = 6
.else
;; The count of status codes.
STATUS_CODES = 8
.endif

;; The count of control codes.
CONTROL_CODES = 11

.if ROM_VERSION = 3
;; The unit.
Unit = $4E
.else
;; The unit.
Unit = $5A
.endif

; The errors.

;; The drive does not have the command.
;; Also: BADCMD (IIGSFR87)
ERROR_BAD_COMMAND = $01

;; The count of parameters is wrong.
;; Also: BADPCNT (IIGSFR87)
ERROR_BAD_PARAMETER_COUNT = $04

;; The drive does not have the control or status code.
;; Also: BADCTL (IIGSFR87)
ERROR_BAD_CONTROL = $21

;; The control list is wrong.
;; Also: BADCTLPARM (IIGSFR87)
ERROR_BAD_CONTROL_PARAMETER = $22

.if ROM_VERSION = 3
;; No drive has the unit.
;; Also: BADUNIT (IIGSFR87)
ERROR_BAD_UNIT = $11

;; A byte came too late as a track was written. Only <ErrorInformation> has it.
ERROR_WRITE_UNDERRUN = $34
.endif

;; The disk could not be read, written or ejected.
;; Also: IOERROR (IIGSFR87)
ERROR_IO = $27

;; There is no drive.
;; Also: NODRIVE (IIGSFR87)
ERROR_NO_DRIVE = $28

;; The disk cannot be written.
;; Also: NOWRITE (IIGSFR87)
ERROR_WRITE_PROTECTED = $2B

;; The disk has no such block.
;; Also: BADBLOCK (IIGSFR87)
ERROR_BAD_BLOCK = $2D

;; The disk was switched.
;; Also: DISKSW (IIGSFR87)
ERROR_DISK_SWITCHED = $2E

;; There is no disk.
;; Also: OFFLINE (IIGSFR87)
ERROR_OFFLINE = $2F

;; The drive has no such hook. SmartPort leaves $30 to $3F to the devices.
ERROR_BAD_HOOK = $30

;; The interleave is out of range.
ERROR_BAD_INTERLEAVE = $32

;; The bit of an error that is not fatal: the block was read, but not at once.
ERROR_SOFT = $40

;; What Init gives when no drive takes the unit.
INIT_LAST = $40

; The status byte and the device information block.

.if ROM_VERSION != 1
;; The status byte before the bits for the disk: a block device that can be written, read and formatted.
STATUS_ALWAYS = %11101000
.else
;; The status byte before <StatusBits>: a block device that can be written, read and formatted, with a disk that cannot
;; be written.
STATUS_ALWAYS = %11111100
.endif

;; The status byte's bit for a disk in the drive.
STATUS_ONLINE = %00010000

;; The status byte's bit for a disk that cannot be written.
STATUS_WRITE_PROTECTED = %00000100

;; The status byte's bit for a disk that was switched. Only extended calls have it, after ROM 00.
STATUS_DISK_SWITCHED = %00000001

;; The blocks of a disk with one side.
BLOCKS_ONE_SIDE = 800

;; The blocks of a disk with two sides.
BLOCKS_TWO_SIDES = 1600

;; The type of a 3.5-inch drive.
DEVICE_TYPE_35 = $01

;; The subtype: it takes extended calls, and says when a disk is switched.
DEVICE_SUBTYPE_35 = $C0

;; The bytes of <DeviceDescription>.
DEVICE_DESCRIPTION_SIZE = 21

; A drive's commands, for <SendCommand>.

;; Makes steps go in, to the higher tracks.
DRIVE_STEP_INWARD = $00

;; Makes steps go out, to track 0.
DRIVE_STEP_OUTWARD = $01

;; Clears the line that says the disk was switched.
DRIVE_CLEAR_SWITCHED = $03

;; Steps the head by a track.
DRIVE_STEP = $04

;; Turns the motor off. <StartMotor> turns it on with the number of <SENSE_MOTOR_OFF>.
DRIVE_MOTOR_OFF = $09

;; Ejects the disk.
DRIVE_EJECT = $0D

; A drive's lines, for <SenseLine>, and what a 1 means.

;; The first head's data. Selecting the line selects the head.
SENSE_FIRST_HEAD = $01

;; There is no disk.
SENSE_NO_DISK = $02

;; The second head's data.
SENSE_SECOND_HEAD = $03

;; The disk can be written.
SENSE_WRITE_ENABLED = $06

;; The motor is off.
SENSE_MOTOR_OFF = $08

;; The head is not on track 0.
SENSE_NOT_AT_TRACK_0 = $0A

.if ROM_VERSION = 3
;; The drive is a SuperDrive.
SENSE_SUPER_DRIVE = $05
.endif

;; The disk does not turn at its speed yet.
SENSE_NOT_READY = $0B

;; The disk was switched.
SENSE_SWITCHED = $0C

.if ROM_VERSION = 0
;; The count of <DiskLines>.
DISK_LINES = 2
.else
;; The count of <DiskLines>.
DISK_LINES = 3
.endif

.if ROM_VERSION = 1
;; The bit of <SenseLines> for <SENSE_SWITCHED>.
SWITCHED_BIT = %00100000
.endif

; The disk.

;; The count of drives that the port can have.
DRIVES = 2

;; The tracks of a side.
TRACKS = 80

;; The tracks that have the same count of sectors and the same speed.
TRACKS_PER_ZONE = 16

;; The sectors of the outer tracks.
MOST_SECTORS = 12

;; The largest interleave that <SetInterleave> takes.
.if ROM_VERSION = 3
MOST_INTERLEAVE = 8
.else
MOST_INTERLEAVE = MOST_SECTORS
.endif

;; The bit for a disk with two sides.
TWO_SIDES = %10000000

;; The bytes of a block.
BLOCK_SIZE = 512

;; The tag bytes before a block.
TAG_SIZE = 12

.if ROM_VERSION = 3
;; The bytes of a block with its tags.
TAGGED_BLOCK_SIZE = TAG_SIZE + BLOCK_SIZE

; The kinds of disk, and the options for a format.

;; The count of kinds in <KindBlocks>.
DISK_KINDS = 7

;; The kind of a disk with one side: 800 blocks.
KIND_ONE_SIDE = 2

;; The kind of a disk with two sides: 1,600 blocks.
KIND_TWO_SIDES = 4

;; The option for a disk with two sides and an interleave of 2.
OPTION_INTERLEAVE_2 = 12

;; The bits of <FormatKinds> for an option's flags.
KIND_FLAGS = %00001111

;; The flag of an option for a format of Apple's own.
KIND_APPLE = %0100

;; The flag of an option whose size is in kilobytes.
KIND_KILOBYTES = %0001

;; The flag of an option whose size is in megabytes.
KIND_MEGABYTES = %0010

;; The bytes before the options in the list of <GetFormatOptions>.
OPTIONS_HEADER_SIZE = 8

;; The bytes of an option.
OPTION_SIZE = 16

;; The bytes that <GetFormatOptions> gives: three options.
OPTIONS_SIZE = OPTIONS_HEADER_SIZE + 3 * OPTION_SIZE

; The list of <ReadRaw>: its first byte is its own size.

;; The least size of the list.
RAW_LIST_LEAST = 8

;; The largest size of the list: with a mark of 8 bytes.
RAW_LIST_MOST = 18

;; The place in the list of the track, times 2, and the side.
RAW_LIST_TRACK = 2

;; The place in the list of the sector, with 1 added; 0 reads nibbles after a mark.
RAW_LIST_SECTOR = 4

;; The place in the list of the flags: bit 7 is for whole tracks.
RAW_LIST_FLAGS = 5

;; The place in the list of the count of nibbles, 2 bytes, or of tracks' sides, 1 byte.
RAW_LIST_COUNT = 6

;; The place in the list of the mark's length less 1, or 0 for no mark.
RAW_LIST_MARK_LAST = 8

;; The place in the list of the mark, first byte first.
RAW_LIST_MARK = 10

;; What <ReadRawSector> puts before the nibbles that it counts out: the mark, and two nibbles.
RAW_SECTOR_START = 5

;; The bits of <DiskErrors> when <ReadNibbles> does not find its mark.
DISK_ERROR_NO_RAW_MARK = %00100001

; The memory that a block can be read right into.

;; The register that says which pages of the fast memory are not copied to the slow memory.
;; Also: SHADOW (IIGSFR87)
ShadowRegister = $C035

;; The bit of <ShadowRegister> that stops the copies of the first Hi-Res pages.
SHADOW_NO_HI_RES_1 = %00000010

;; The bit of <ShadowRegister> that stops the copies of the second Hi-Res pages.
SHADOW_NO_HI_RES_2 = %00000100

;; The bit of <ShadowRegister> that stops the copies of the Super Hi-Res pages.
SHADOW_NO_SUPER_HI_RES = %00001000

;; The bit of <ShadowRegister> that stops the copies of the auxiliary bank's Hi-Res pages.
SHADOW_NO_AUX_HI_RES = %00010000

;; The four bits.
SHADOW_NO_GRAPHICS = SHADOW_NO_HI_RES_1 | SHADOW_NO_HI_RES_2 | SHADOW_NO_SUPER_HI_RES | SHADOW_NO_AUX_HI_RES

; The IWM's status.

;; The bit of the IWM's status that is set while its motor line is on.
IWM_STATUS_MOTOR = %00100000

;; The bits of the IWM's status that give its mode back.
IWM_STATUS_MODE = %00011111
.endif

;; The first of the 175 groups of three bytes in the nibble lanes: they go down to 1, which has two.
LAST_GROUP = 175

;; The groups that have the tags.
TAG_GROUPS = 4

;; The first group after the tags.
LAST_DATA_GROUP = LAST_GROUP - TAG_GROUPS

;; The lowest nibble.
FIRST_DISK_BYTE = $96

;; The nibble of 0.
ENCODED_ZERO = $96

;; A byte's two high bits.
HIGH_BITS = %11000000

;; A nibble's six bits.
SIX_BITS = %00111111

;; The bytes of <AddressMark> and <DataMark>.
MARK_SIZE = 3

;; The bytes of <Epilogue>.
EPILOGUE_SIZE = 3

;; The bytes of <SyncBytes>.
SYNC_BYTES = 5

;; The bytes of <Marks> that <WriteDataDefault> writes before the sector: four of <SyncBytes>, without the first, the
;; $FF after <DataMark> in the table, and the mark.
DATA_LEAD_SIZE = MARK_SIZE + SYNC_BYTES

;; The nibbles of an address field.
ADDRESS_FIELD_SIZE = 5

;; The bits of the track in the address field's first nibble.
FIELD_TRACK_BITS = %00111111

;; The bit of the address field's side for the second side. Bit 0 is the track's bit 6.
FIELD_SECOND_SIDE = %00100000

;; The bit of the address field's format for a disk with two sides. The low bits are its interleave.
FIELD_TWO_SIDES = %00100000

; The tries.

;; The tries for a track.
SEEK_TRIES = 4

;; The tries for a sector.
FIELD_TRIES = 150

;; The nibbles that may be read for a data field's mark.
DATA_MARK_TRIES = 24

;; The tries for a track of a format.
TRACK_TRIES = 10

; Page zero while a routine runs.

.if ROM_VERSION = 3
;; The sector in each place of the track, $FF for none, in bank $E1. `ReadTracks` keeps in it what sectors are to come.
InterleaveMap = $0F00

;; The exclusive OR of an address field's values.
HeaderChecksum = $4F

;; The checksum that goes with a group's first byte.
Checksum0 = $50

;; The checksum that goes with a group's third byte.
Checksum1 = $51

;; The checksum that goes with a group's second byte.
Checksum2 = $52

;; The high bits of the three checksums.
ChecksumHighBits = $53

;; A group's first byte, to write.
Nibble0 = $55

;; A group's second byte, to write.
Nibble1 = $56

;; A group's third byte, to write.
Nibble2 = $57

;; The six bits of a group's first nibble; or the checksums' high bits, with the byte after it.
GroupHighBits = $58

;; The nibbles left in the search for an address field, divided by 256.
SearchPages = $5A

;; The side in the address field.
FoundSide = $5A

;; The place of the sector being written.
Place = $5A

;; The count of the bytes for <Marks>.
ListCount = $5A

;; The turns left of a millisecond.
DelayCount = $5A

;; The sectors of the track being looked at.
SectorsHere = $5A

;; The milliseconds left.
Milliseconds = $5B

;; Counts the passes of 200 groups of sync bytes: there is one.
SyncPasses = $5B

;; The sectors left to check.
SectorsLeft = $5B

;; The tries left for a track.
TriesLeft = $5C

;; The low bits of a block's number, on their way to its count of 64s.
BlockBits = $5A

;; The page of the buffer for the first sector of a track that <ReadTracks> reads.
TrackPage = $54

;; The buffer's page while <ReadTracks> changes it.
SavedBufferPage = $5D

;; Bit 7 would have <StatusDevice> keep the disk port. <StatusCommand> clears it, and nothing here sets it.
PortKept = $5F

;; The place in the list where <PutOption> puts the next option, with its bank.
OptionPointer = $4F

;; The list of <ReadRaw>, with its bank.
RawList = $4A

;; The place after the mark in the list of <ReadNibbles>.
RawMarkEnd = $4F

;; Bit 7 is set when the list of <ReadNibbles> has a mark.
RawHasMark = $50

;; The count of nibbles to read, 2 bytes.
RawCount = $51

;; The count of marks that were not the one <ReadRawSector> wants.
SectorsPassed = $5B
.else
;; The sector in each place of the track, $FF for none. It comes right after the parameters.
InterleaveMap = $4E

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

;; The lines that <CheckDisk> read.
SenseLines = $68

;; The nibbles left in the search for an address field, divided by 256.
SearchPages = $68

;; The side in the address field.
FoundSide = $68

;; The place of the sector being written.
Place = $68

;; The count of the bytes for <Marks>.
ListCount = $68

;; The turns left of a millisecond.
DelayCount = $68

;; The sectors of the track being looked at.
SectorsHere = $68

;; The milliseconds left.
Milliseconds = $69

;; Counts the passes of 200 groups of sync bytes: there is one.
SyncPasses = $69

;; The sectors left to check.
SectorsLeft = $69

;; The tries left for a track.
TriesLeft = $6A
.endif

; The drives' memory in bank $E1, for two drives where it has two bytes.

;; The first byte of each group, exclusive-ORed with its checksum when it is to be written. Group 0 has none.
NibbleLane1 = $E10C00

;; The second byte of each group.
NibbleLane2 = $E10D00

;; The third byte of each group from 2.
NibbleLane3 = $E10E00

.if ROM_VERSION = 3
;; An empty sector for a format, first byte first, in three runs: a count and as many bytes, a count and one byte that
;; stands for all of them, and a count and as many bytes.
SectorImage = NibbleLane1

;; The count of the first run of <SectorImage>, 2 bytes.
ImageFirstCount = SectorImage

;; The first run of <SectorImage>: the sync bytes, the address field, and the start of the data field.
ImageFirstRun = ImageFirstCount + 2

;; The sector's number in the data field of <SectorImage>.
ImageDataSector = $E10C58

;; The checksum in the address field of <SectorImage>.
ImageChecksum = $E10C4B

;; The format in the address field of <SectorImage>.
ImageFormat = $E10C4A

;; The side in the address field of <SectorImage>.
ImageSide = $E10C49

;; The sector's number in the address field of <SectorImage>.
ImageSector = $E10C48

;; The track in the address field of <SectorImage>.
ImageTrack = $E10C47

;; The sync bytes of <SectorImage>.
ImageSync = ImageFirstRun

;; The bytes from <Marks> in <SectorImage>, first byte first.
ImageMarks = ImageSync + SECTOR_SYNC_BYTES

;; The count of the byte that <SectorImage> has once for many, 2 bytes. It comes right after the first run.
ImageRepeatCount = ImageFirstRun + IMAGE_FIRST_RUN_SIZE

;; That byte: <ENCODED_ZERO>.
ImageRepeatByte = ImageRepeatCount + 2

;; The count of the last run of <SectorImage>, 2 bytes.
ImageLastCount = ImageRepeatByte + 1

;; The last run of <SectorImage>: the data field's end.
ImageLastRun = ImageLastCount + 2
.else
;; An empty sector for a format, last byte first.
SectorImage = NibbleLane1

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
.endif

;; <COMMAND_EXTENDED> for an extended call, or 0.
ExtendedCall = $E10F1E

;; Each drive's unit, <DRIVE_WITHOUT_UNIT>, or 0 when there is no drive.
DriveUnits = $E10F20

;; <DriveUnits> for a drive that waits for <Initialize>.
DRIVE_WITHOUT_UNIT = $40

.if ROM_VERSION = 3
;; The track of each drive's head, with bit 7 set when it is not known.
HeadTracks = $E10F3A

;; Bit 7 is set when a drive's disk has two sides. <DISK_STARTED> and <DRIVE_SUPER> are here too.
DriveSides = $E10F24

;; The bit of <DriveSides> for a disk whose motor was on before.
DISK_STARTED = %00010000

;; The bit of <DriveSides> for a SuperDrive. Only <DetectDrives> uses it.
DRIVE_SUPER = %00100000

;; Half the milliseconds that a disk's motor gets to start the first time, for <WaitTwice>.
FIRST_SPIN_UP_TIME = 250

;; The same after that.
SPIN_UP_TIME = 50

;; The last call's error, or 0. Nothing here reads it.
LastError = $E10F10

;; The status byte that <StatusDevice> gave last. Nothing here reads it.
LastStatus = $E10F11

;; The last call: the 12 bytes from <BufferPointer>, but with the unit in the place of the sixth. Nothing here reads it.
LastParameters = $E10F12

;; The bytes of <LastParameters>.
CALL_SIZE = 12

;; The count of drives that <DetectDrives> found. Nothing here reads it.
DriveCount = $E10F1F

;; What <DetectDrives> sets to $A0. Nothing in the ROM reads it.
DetectMark = $E10F4D

;; What each drive's disk is: <STATE_KIND> and three bits.
DriveStates = $E10F3E

;; The bits of <DriveStates> for the kind of the disk: its place in <KindBlocks>, or 0 when it is not known.
STATE_KIND = %00011111

;; The bit of <DriveStates> for a disk that cannot be written.
STATE_WRITE_PROTECTED = %00100000

;; The bit of <DriveStates> for a drive without a disk.
STATE_NO_DISK = %01000000

;; The bit of <DriveStates> for a disk that was switched.
STATE_SWITCHED = %10000000

;; The state before <CheckDriveState> brought it up to date.
PreviousState = $E10F4C

;; Bit 7 is the address field's for a disk with two sides.
SidesRead = $E10F2F

;; Bit 7 is set when a read goes right into the buffer.
DirectRead = $E10F42

;; Each drive's option from <SetFormatOptions>, or 0.
ChosenFormats = $E10F52

;; The tries left for a side of a track in <ReadTracks>.
SectorTries = $E10F36

;; The count of sides that <ReadTracks> has left to read.
TracksLeft = $E10F4E
.else
;; The track of each drive's head, with bit 7 set when it is not known.
HeadTracks = $E10F22

;; Bit 7 is set when a drive's disk has two sides.
DriveSides = $E10F24

;; Half the milliseconds that each drive's motor gets to start, for <WaitTwice>.
SpinUpTimes = $E10F26

;; <SpinUpTimes> for a disk that was just put in.
FIRST_SPIN_UP_TIME = 250

;; <SpinUpTimes> after that.
SPIN_UP_TIME = 25
.endif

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

;; The bytes of <ErrorInformation>.
ERROR_INFORMATION_SIZE = 7

;; What went wrong as a sector was looked for: <DISK_ERROR_WRONG_TRACK> and the others.
DiskErrors = $E10F44

;; The bit of <DiskErrors> for a head that did not get to track 0.
DISK_ERROR_NO_TRACK_0 = %00000010

;; The bit of <DiskErrors> for a head on another track.
DISK_ERROR_WRONG_TRACK = %00000100

;; The bit of <DiskErrors> for a data field that ends another way.
DISK_ERROR_BAD_EPILOGUE = %00001000

;; The bit of <DiskErrors> for a data field with a wrong checksum.
DISK_ERROR_BAD_CHECKSUM = %00010000

;; The bit of <DiskErrors> for no address field, or a bad one.
DISK_ERROR_BAD_ADDRESS = %00100000

;; The count of bad fields, and of those on the right track that were not the one wanted.
FieldsSkipped = $E10F45

;; The command's error, or 0.
ErrorCode = $E10F4B

;; A format's interleave.
Interleave = $E10F4F

;; <Interleave> until <SetInterleave>.
DEFAULT_INTERLEAVE = 4

;; <TWO_SIDES>, or 0 for a format of one side.
FormatSides = $E10F50

.if ROM_VERSION = 0
;; Two bytes that <CallDrives> clears and <StartMotor> sets. Nothing reads them.
UnreadTimes = $E10F51

;; What <StartMotor> puts in <UnreadTimes>.
UNREAD_TIME_1 = 230

;; What <StartMotor> puts in <UnreadTimes>'s second byte.
UNREAD_TIME_2 = 120
.else
;; $FF for blocks with their tags, or 0.
TaggedBlocks = $E10F51
.endif

;; The drive whose disk would not come out, or bit 7 set for none.
EjectPending = $E10F56

; The marks, which <SetMark> changes, and the hooks, which <SetHook> does.

;; The bytes around the fields, last first: <DefaultMarks> has what they are at the start.
Marks = $E10F57

;; The bytes of <Marks>.
MARKS_SIZE = 22

;; The mark of a data field, last byte first.
DataMark = Marks + 1

;; A group of sync bytes, last first: 40 bits that are four sync nibbles of 10.
SyncBytes = Marks + 5

;; The end of a field, after a byte that comes last.
Epilogue = Marks + 10

;; The mark of an address field, last byte first.
AddressMark = Marks + 18

;; The count of the hooks' bytes, then the hooks.
HookTable = $E10F6D

;; The count of hooks.
HOOKS = 8

;; The bytes of a hook: two jumps.
HOOK_SIZE = 8

;; The bytes of <HookTable>.
HOOK_TABLE_SIZE = 2 + HOOKS * HOOK_SIZE

;; The bit of a hook's number for a routine that takes the place of the drive's own.
HOOK_ONLY = %10000000

;; The opcode that <SetHook> puts in a hook's first jump.
OPCODE_JSL = $22

;; Hook 1, of <ReadAddressField>.
ReadAddressHook = HookTable + 2

;; Hook 2, of <ReadDataField>.
ReadDataHook = ReadAddressHook + HOOK_SIZE

;; Hook 3, of <WriteData>.
WriteDataHook = ReadDataHook + HOOK_SIZE

;; Hook 4, of <MoveHead>.
SeekHook = WriteDataHook + HOOK_SIZE

;; Hook 5, of <FormatCommand>.
FormatHook = SeekHook + HOOK_SIZE

;; Hook 6, of <WriteTrack>.
WriteTrackHook = FormatHook + HOOK_SIZE

;; Hook 7, of <VerifyTrack>.
VerifyTrackHook = WriteTrackHook + HOOK_SIZE

;; Hook 8, of <RunCommand>. The *Firmware Reference* does not have it.
CommandHook = VerifyTrackHook + HOOK_SIZE

; The sizes of a track that <WriteTrackDefault> writes.

;; The groups of <SyncBytes> before the first sector.
FIRST_SYNC_GROUPS = 200

;; The sync bytes of <SectorImage>.
SECTOR_SYNC_BYTES = 13 * SYNC_BYTES

.if ROM_VERSION = 3
;; The bytes of the first run of <SectorImage>.
IMAGE_FIRST_RUN_SIZE = SECTOR_SYNC_BYTES + MARKS_SIZE

;; The nibbles of 0 in an empty sector: 524 bytes and their checksums.
EMPTY_NIBBLES = 703
.else
;; The bytes that are written of <SectorImage>: all but the one at its start.
SECTOR_IMAGE_SIZE = ImageSync + SECTOR_SYNC_BYTES - 1 - SectorImage
.endif
