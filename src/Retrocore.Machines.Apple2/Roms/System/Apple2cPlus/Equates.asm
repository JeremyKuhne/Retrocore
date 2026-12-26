; retrocore: style=strict
;; The IIc Plus's MIG chip and its RAM, and the memory and the values of the drivers for its 3.5-inch and 5.25-inch
;; drives.

; Errors and commands that the disk drivers share with SmartPort have their names in SmartPortEquates.asm.

;; The MIG, "magic interface glue": 2K of RAM for the disks' firmware, which shows in pages of 32 bytes, and the lines
;; that share the disk controller among the drive inside, the 3.5-inch drives outside and the other devices.
;;
;; Only this bank reaches it: the other's reset lines hold it.
.scope Mig

;; The page of the RAM that is in.
Ram = $CE00

;; The page again. An access here goes on to the next page after it.
NextPage = $CE20

;; An access goes back to the first page.
FirstPage = $CEA0

;; A write resets the disk controller.
ResetController = $CC40

;; A write gives the controller's second drive line to the drive inside.
SelectInside = $CC80

;; A write gives the controller's second drive line to the connector.
SelectOutside = $CCC0

;; A write gives the connector's lines to the 3.5-inch drives. A read makes the drives' head line, SEL, 0.
Select35 = $CE40

;; A write gives the connector's lines to the other devices. A read makes the drives' head line, SEL, 1.
SelectOther = $CE60

; The first page.

;; The track of each 3.5-inch drive's head, the drive inside first.
HeadTracks = Ram

;; The address field for the block: its track, of which the disk has bits 0-5.
FieldTrack = Ram + $03

;; The address field's sector.
FieldSector = Ram + $04

;; The address field's side in bit 5, with bit 6 of the track in bit 0.
FieldSide = Ram + $05

;; The address field's format: <Disk35::FIELD_TWO_SIDES> and the interleave.
FieldFormat = Ram + $06

;; The exclusive OR of the four.
FieldChecksum = Ram + $07

;; The sector's nibble.
SectorNibble = Ram + $08

;; The address field that came from the disk, in the order of <Mig::FieldTrack>. On the pages of a track to format, the
;; nibbles of each sector's address field.
FoundTrack = Ram + $09

;; The sector that came from the disk.
FoundSector = Ram + $0A

;; The side that came from the disk.
FoundSide = Ram + $0B

;; The format that came from the disk.
FoundFormat = Ram + $0C

;; The checksum's nibble of an address field that is wrong, as a number.
FoundChecksum = Ram + $0D

;; The drive: 0 to 2 for a 3.5-inch one; <Mig::DISK_525> and 1 or 2 for a 5.25-inch one; or the unit on SmartPort's
;; bus.
Drive = Ram + $0E

;; The bit of <Mig::Drive> for a 5.25-inch drive.
DISK_525 = %01000000

;; How many 3.5-inch drives there are.
DriveCount = Ram + $0F

;; The interleave for a format. The second page has it too, for <Disk35::MakeInterleave>.
Interleave = Ram + $10

;; The low byte of the switch that puts the program's language card back. On the second page, the last sector of the
;; track being formatted.
LanguageCardSwitch = Ram + $11

;; The last sector of the track, on the second page.
LastSector = Ram + $11

;; The address of the call's routine.
Routine = Ram + $12

;; What each unit is, for units 1 to 4: <Mig::KIND_35> and the unit's number, the number of a device on SmartPort's bus,
;; or 0 for none. <SmartPort::Perform> reads unit 5's too, which is the first byte of <Mig::HeadTracks525>.
UnitKinds = Ram + $14

;; The bit of a <Mig::UnitKinds> entry for a 3.5-inch drive.
KIND_35 = %10000000

;; The place after <Mig::UnitKinds> and the bytes that <Disk35::FindDrives> clears with it.
UNIT_KINDS_END = 8

;; The track of each 5.25-inch drive's head.
HeadTracks525 = Ram + $18

;; The 5.25-inch drive that was used last, as in <Mig::Drive>.
LastDrive525 = Ram + $1A

; The first page while a 5.25-inch drive works.

;; The address field that came from a 5.25-inch disk, last byte first: its checksum, sector, track and volume.
FoundField525 = Ram + $04

;; The address field to write on a 5.25-inch disk: the exclusive OR of its bytes.
FieldChecksum525 = Ram + $04

;; The sector.
FieldSector525 = Ram + $05

;; The track.
FieldTrack525 = Ram + $06

;; The volume.
FieldVolume525 = Ram + $07

;; The sector that came from the disk.
FoundSector525 = Ram + $05

;; The track that came from the disk.
FoundTrack525 = Ram + $06

;; The sector that the block has now.
Sector525 = Ram + $08

;; The track that the block is on.
Track525 = Ram + $09

;; The tries left to read the block.
ReadTries525 = Ram + $0A

;; The tries left to find the sector.
FindTries525 = Ram + $0B

;; 1 until the head is moved, 0 after a move from another track, and $FF after one because no try found the sector,
;; after which there is no other.
SeeksLeft525 = Ram + $0C

;; The low bits of the sector's bytes: writing uses two bytes in each page, and reading four.
LowBits525 = Ram + $1C

; The second page.

;; The sector in each place of a 3.5-inch track, $FF for none.
InterleaveMap = Ram

;; The tags of the last block that was read, but not by SmartPort's `Read`, which gives them to the program. They go
;; with the next one written.
Tags = Ram + $14

; The third page, for the accelerator.

;; The two bytes that say that the accelerator's registers are known: <Accelerator::KNOWN_1> and
;; <Accelerator::KNOWN_2>.
AcceleratorKnown = Ram

;; The accelerator's control word, low byte first: <Accelerator::SlowParts> and the state.
AcceleratorWord = Ram + $02

;; The key that was down at the reset.
ResetKey = Ram + $04

;; The bytes for the accelerator's four registers. Only the first is kept up to date after the start.
AcceleratorRegisters = Ram + $05

;; The program's first 8 bytes of page zero, during a call.
AcceleratorZeroPage = Ram + $10

; The last two pages have the program's page zero during a call, from <SavedPage> on.

;; The first byte of page zero that a call saves.
SavedPage = $39

;; The bytes of page zero that a call saves.
SAVED_SIZE = 38

;; The page where they are.
SAVED_RAM_PAGE = 62

.endscope

;; The processor's stack.
Stack = $0100

; SmartPort's own values in the IIc Plus.
.scope SmartPort continued

;; What the program gets in X. <SmartPort::Port5CallKind> has the error for it.
FinalX = $04F8

;; The page of the port with the 3.5-inch drives and the bus.
PORT_PAGE = $C5

;; The page of the port with the 5.25-inch drives.
DISK_525_PAGE = $C600

;; The port's page while the machine looks for a disk to start from, 0 below it.
StartPointer = SlotPointer

;; Where a disk's first block goes, to run at its second byte.
BOOT_BLOCK = $0800

;; The low byte of a port's ProDOS entry.
PRODOS_ENTRY = $0A

;; The units that <SmartPort::Perform> looks up in <Mig::UnitKinds>. A higher one goes to the bus with a number one too
;; low.
KNOWN_UNITS = 5

;; The command, which only this firmware has, that reads a 5.25-inch disk's block to start from it.
COMMAND_START = $FF

;; The code of `Status` for what a device is.
STATUS_DEVICE = 3

;; The code of `Control` to eject a disk.
CONTROL_EJECT = 4

;; The bytes that `Status` gives for <SmartPort::STATUS_DEVICE>.
DEVICE_SIZE = 25

;; The bits of a drive's status byte that are always set: a block device that can read, write and be formatted. Bit 4,
;; <SmartPort::STATUS_DISK_IN>, is among them until there is no disk.
STATUS_DRIVE = %11111000

;; The bit of a drive's status byte for a disk.
STATUS_DISK_IN = %00010000

;; The bit of a drive's status byte for a protected disk.
STATUS_PROTECTED = %00000100

;; Where <SmartPort::StartOrReset> writes to three addresses that have no switches.
MIG_LINES_MISTAKEN = $C840

.endscope

;; The accelerator's registers, which share the addresses of the annunciators' switches, and its calls.
.scope Accelerator

;; Four writes of <Accelerator::UNLOCK_VALUE> unlock the registers, one of <Accelerator::LOCK_VALUE> locks them, and
;; another value turns the accelerator off.
Lock = $C05A

;; A write turns the accelerator on.
Enable = $C05B

;; The parts that are slow: the speaker in bit 0, and the ports in bits 1 to 7.
SlowParts = $C05C

;; A register that gets 0.
Register5D = $C05D

;; A register that gets $40 and then 0, but $C0 at the start.
Register5E = $C05E

;; Bit 6 is set for slow paddles.
Register5F = $C05F

;; What unlocks the registers.
UNLOCK_VALUE = $5A

;; What locks the registers.
LOCK_VALUE = $A5

;; The first byte that says that <Mig::AcceleratorWord> is known.
KNOWN_1 = $33

;; The second byte that says that <Mig::AcceleratorWord> is known.
KNOWN_2 = $55

;; The bit of the control word's high byte for an accelerator that is off.
WORD_IS_OFF = %00001000

;; The bit of the control word's high byte for locked registers.
WORD_IS_LOCKED = %00010000

;; Command 5, the first with an address.
COMMAND_READ = 5

;; There is no such command.
ERROR_BAD_COMMAND = 1

;; A switch of port 1, which is slow.
PORT1_SWITCH = $C09A

;; The bytes of page zero that a call uses and saves.
ZERO_PAGE_SIZE = 8

; Page zero in a call.

;; The bytes of the stack still to move.
CallCount = $00

;; The stack pointer.
SavedStack = $01

;; The command.
CallCommand = $02

;; The address that the program gave, or the control word.
CallWord = $03

;; The error or 0.
CallError = $05

.endscope

;; The driver of the 3.5-inch drives: the one inside, and up to two Apple 3.5 Drives outside.
.scope Disk35

;; The controller's mode: latched data, an asynchronous handshake, no delay for the motor and 2-microsecond bits.
IWM_MODE_35 = $0F

; Page zero in a call. The program's comes back at its end.

;; The waits left before <Disk35::FindDrives> looks for the drives.
WaitsLeft = $3B

;; The place in the buffer, while the code needs Y.
SavedIndex = $3A

;; The checksum of the groups' first bytes, which goes with the second byte of each.
Checksum0 = $3B

;; The checksum of the groups' second bytes, which goes with the third byte of each.
Checksum1 = $3C

;; The checksum of the groups' third bytes, which goes with the next one's first byte, rotated left.
Checksum2 = $3D

;; The looks for a nibble that are left, divided by 256, as a negative number.
SearchPages = $3C

;; The rest of the block's number while <Disk35::FindPlace> works, low byte first.
BlocksLeft = $3B

;; The steps left for the head, as a negative number.
StepsLeft = $3D

;; The nibble of the group's high bits.
GroupHighBits = $3E

;; The nibble of the sector to find in a data field.
WantedSector = $3E

;; The place in <Mig::InterleaveMap>.
Place = $3E

;; The nibble of the group's third byte.
ThirdNibble = $3F

;; The tries left.
TriesLeft = $3F

;; The sectors left before the right one while <Disk35::CheckTrack> looks for it.
SectorsLeft = $40

; The disk.

;; The tracks of a side.
TRACKS = 80

;; The zones of 16 tracks, each with a sector less than the one before it.
ZONES = 5

;; The blocks of a disk.
BLOCKS = 1600

;; The bytes of a block with its tags.
TAGGED_BLOCK_SIZE = 524

;; The tag bytes before a block.
TAG_SIZE = 12

;; The interleave of a disk that is formatted here.
INTERLEAVE = 4

;; The bit of the address field's side for the second side.
FIELD_SECOND_SIDE = %00100000

;; The bit of the address field's format for a disk with two sides.
FIELD_TWO_SIDES = %00100000

;; A nibble's six bits.
SIX_BITS = %00111111

;; A byte's two high bits.
HIGH_BITS = %11000000

;; The nibble of 0.
ENCODED_ZERO = $96

;; The pages of the MIG's RAM that a data field's nibbles take.
DATA_PAGES = 22

;; The nibbles for each group of three bytes.
GROUP_NIBBLES = 4

;; The bytes of a page of the MIG's RAM.
PAGE_SIZE = 32

;; The most sectors that a track has here, plus some: the size of <Mig::InterleaveMap>.
INTERLEAVE_PLACES = 16

;; The tries for a sector.
SECTOR_TRIES = 150

;; The looks for a nibble that <Disk35::FindAddressField> gives a disk, divided by 256.
SEARCH_PAGES = 6

;; The nibbles that <Disk35::ReadDataField> looks at for the mark.
DATA_MARK_TRIES = 32

.endscope

;; The driver of the 5.25-inch drives that gives them blocks.
.scope Disk525

;; The controller's mode for these drives: an asynchronous handshake, a delay for the motor and 4-microsecond bits.
IWM_MODE_525 = $02

;; The same without the delay for the motor, for <SmartPort::COMMAND_START>.
IWM_MODE_FIND = $06

; Page zero in a call. The program's comes back at its end.

;; The exclusive OR of an address field's bytes.
FieldChecksum = $3B

;; The first byte of a pair in an address field.
FieldBits = $3E

;; The head's place in phases, half tracks, which goes to <Disk525::WantedPlace> step by step.
HeadPlace = $3C

;; The steps done.
StepsDone = $3D

;; The wanted track's place.
WantedPlace = $3E

;; The place before a step.
LastPlace = $3F

; The disk.

;; The tracks of a disk.
TRACKS = 35

;; The most tracks that a head can be from track 0: a drive's 40.
MOST_TRACKS = 39

;; The blocks of a disk.
BLOCKS = 280

;; The sectors of a track.
SECTORS = 16

;; The volume number of a disk that is formatted here.
VOLUME = 254

;; The value of <Mig::Drive> for the first drive.
FIRST_DRIVE = Mig::DISK_525 | 1

;; The bytes for the low bits of a sector's 256.
LOW_BITS = 86

;; The tries to find a sector.
FIND_TRIES = 32

;; One more than the nibbles that <Disk525::ReadDataField> looks at for the mark.
DATA_MARK_TRIES = 32

;; The numbers of an address field.
ADDRESS_FIELD_SIZE = 4

;; The tries to read a block, less one.
READ_TRIES = 4

;; The bits that are set in the two bytes of a number in an address field, which have four of its bits each.
PAIR_FILL = %10101010

.endscope
