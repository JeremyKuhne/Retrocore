; retrocore: style=strict
;; Macintosh SCSI disk driver: its own variables and numbers
;;
;; <MakeGlobals> gets the memory for the variables, which are below A5. Each drive that the driver has given the system
;; has a <DriveRecord> among them.

.cpu M68000

; What the driver goes by.

;; A long after the driver's name that is the same in Apple's drivers of this kind.
DRIVER_MARK = $41BD30B0

;; In the long with the disk, for <StartDriver>: which bit says that it is a <DeviceIdentity>, and which one that the
;; system isn't to hear of the volumes yet.
IDENTITY_BIT = 29
MOUNTS_LATER_BIT = 30

;; The units in the driver table that go with the SCSI IDs 0 to 6 start here, and the ones for the SCSI Manager 4.3's
;; disks.
FIRST_SCSI_UNIT = 32
FIRST_FREE_UNIT = 48

;; How much larger the driver makes the system's heap when the computer starts.
MORE_HEAP = $3000

;; The bytes of <OpenDisk>'s parameters.
OPEN_PARAMETERS = 12

;; Of <DeviceEntry::SLOT_DEVICE>, the bits of the logical unit.
LOW_BITS = 7

;; The bits that a capital letter keeps of a small one.
CAPITAL_BITS = $DF

;; Of an address in low memory, the bits that are the address: the top byte may have flags.
ADDRESS_BITS = $00FFFFFF

;; What <PartitionEntry::FILE_SYSTEM> or <Drive::FILE_SYSTEM> can be: ProDOS's number, the highest one that the driver
;; doesn't pass on, and what it gives in its place and for a number with the top bit.
PRODOS_FILE_SYSTEM = $0100
LAST_KNOWN_FILE_SYSTEM = $0100
UNKNOWN_FILE_SYSTEM = $FFFF

;; What <GetPartitionKind> gives.
.enum PartitionKind
    ;; The driver's own partition, whose entry has <DriverSettings>.
    SETTINGS = 1
    ;; A volume of the system's own file system.
    HFS = 2
    ;; Another driver, the map itself, or room that isn't used.
    NOT_OURS = 3
    ;; A volume of another file system.
    OTHER = 4
.endenum

;; The last of the types in <Global::TYPE_NAMES>, from 0.
LAST_TYPE = 5

;; How many drives the driver has room for, and the lowest number that it gives one.
DRIVES = 20
FIRST_DRIVE_NUMBER = 8

;; What <DriveRecord::NUMBER> has when the record isn't used.
NO_DRIVE = $FFFF

;; What <DriveRecord::LOCKED> and <DriveRecord::KIND> can have: the disk can't be written, and it stays in the drive.
DRIVE_LOCKED = $80
STAYS_IN = 8

;; The bytes of an icon with its mask, and of the room for the text after it.
ICON_BYTES = 256
ICON_TEXT_BYTES = 64

; What the routines give.

;; A transfer goes on, and a routine is called when it is done.
GOES_ON = 1

;; What <RunCommand> gives when no device answers, when it doesn't take the command, or when the command has no end.
SELECTION_FAILED = -2
COMMAND_FAILED = -3
END_FAILED = -4

;; The disk doesn't tell what went wrong.
REPORT_FAILED = -7

;; The disk has told what went wrong: <Global::REPORT>.
DISK_REPORTED = -8

;; What <ReadSeveralTimes> finds out about a block.
.enum BlockState
    ;; The disk read it every time.
    GOOD = 0
    ;; The disk read it, but not every time without an error.
    POOR = 1
    ;; The disk couldn't read it, or failed in another way.
    BAD = 2
.endenum

; How the driver transfers.

;; What <Global::TRANSFER_MODE> can be. Without a mode, the original SCSI
;; Manager gets a command for each block, and the SCSI Manager 4.3 waits as for <TransferMode::WHOLE_BLOCKS>.
.enum TransferMode
    ;; Waits before each block.
    WHOLE_BLOCKS = 1
    ;; Waits before each of the two parts of a block, the first of which has <Global::FIRST_BYTES>.
    SPLIT_BLOCKS = 2
.endenum

;; How many blocks one command can ask for: of the SCSI Manager 4.3, and of the original one.
MOST_BLOCKS = $FFFF
MOST_OLD_BLOCKS = $7FFF

;; A read of more than <SPLIT_BLOCKS> and fewer than <MOST_SPLIT_BLOCKS> can be done in two, the first of
;; <SPLIT_BLOCKS>.
SPLIT_BLOCKS = 9
MOST_SPLIT_BLOCKS = 16

;; How often <ReadWriteDisk> tries a request that it waits for. <ContinueTransfer> counts otherwise.
MOST_TRIES = 16

;; How often <RunCommand> tries to take the bus, before it waits for it to be free, and to send a command.
COMMAND_TRIES = 4

;; How often <RepairBlock> reads a bad block, how many other places it has the disk give it, and how often it writes it
;; to each.
BLOCK_TRIES = 5
PLACES_TRIED = 2
PLACE_WRITES = 3

;; How many ticks the end of a command may take for the original SCSI Manager: of a transfer, a report, and of giving a
;; block another place. A tick is a sixtieth of a second.
TRANSFER_TICKS = 180 * 60
REPORT_TICKS = 10 * 60
MOVE_TICKS = 60 * 60

; The text that tells where a disk is, as offsets into the pieces of it.

;; Where <LongBusText> has the bus's two digits, and <ShortBusText> its one.
.enum BusDigit
    TENS = 4
    ONES = 5
    ONLY = 4
.endenum

;; Where <NumberText> and <LongNumberText> have the SCSI ID's digits.
NUMBER_DIGITS = 8

; The variables.

;; How many bytes there are below A5, and how many <MakeGlobals> adds from A5 on, for the caller's own.
GLOBAL_BYTES = $0A26
SHARED_BYTES = 32

;; A drive that the driver has given the system, as offsets. The first <DRIVE_STATUS_BYTES> are what a status call for a
;; drive gives (INSIDEMAC2).
.enum DriveRecord
    ;; The track of a floppy disk drive: a word, always 0.
    TRACK = 0
    ;; <DRIVE_LOCKED> if the disk can't be written: a byte.
    LOCKED = 2
    ;; If there is a disk: a byte, always <STAYS_IN>.
    KIND = 3
    ;; If there is a drive: a byte, always 1.
    INSTALLED = 4
    ;; Whether the disk has two sides: a byte, always 0.
    SIDES = 5
    ;; The drive's entry in the system's queue: a <Drive>.
    QUEUE = 6
    ;; The drive's number, or <NO_DRIVE>.
    NUMBER = $16
    ;; The first block of the partition's data on the disk.
    FIRST_BLOCK = $18
    ;; What is added to a request's block: <DriveRecord::FIRST_BLOCK>, or 0 (<ControlCode::USE_WHOLE_DISK>).
    START = $1C
    ;; How many blocks the partition's data has.
    BLOCKS = $20
    ;; 1 if the system is to mount the volume: a word.
    MOUNTS = $24
    ;; How many bytes a record has.
    SIZE = $40
.endenum

;; How far to shift a drive's place, from 0, to get how far its record is from the first.
DRIVE_SHIFT = 6

;; How many bytes of a <DriveRecord> a status call gives.
DRIVE_STATUS_BYTES = 22

;; The driver's variables, from A5. What is a number or an address is a long, and what is a setting or tells yes or no
;; is a byte, unless something else is said.
.enum Global
    ;; The partitions' types, in capital letters, each with a 0 at its end.
    PRODOS_TYPE = -$A26
    SCRATCH_TYPE = -$A18
    FREE_TYPE = -$A0A
    MAP_TYPE = -$9FE
    HFS_TYPE = -$9EA
    DRIVER_TYPE = -$9E0
    ;; The addresses of the types' names, in the order in which <GetPartitionKind> looks at them.
    TYPE_NAMES = -$9D0
    ;; The name that the driver's own partition has, in capital letters.
    DRIVER_NAME = -$9B8
    ;; The drives: <DRIVES> records, each a <DriveRecord>.
    DRIVES = -$9AE
    ;; What the request is about that is being done: if it writes, a long, its first block on the disk, how many
    ;; blocks, and where their bytes are or go.
    REQUEST_WRITES = -$4AE
    REQUEST_BLOCK = -$4AA
    REQUEST_BLOCKS = -$4A6
    REQUEST_BUFFER = -$4A2
    ;; The bytes of a bad block, once they could be read, and what the last try gave.
    GOOD_BLOCK = -$49E
    TRIED_BLOCK = -$29E
    ;; For <ContinueTransfer>, what is left of a request: where its bytes go, its first block, and how many.
    NEXT_BUFFER = -$9E
    NEXT_BLOCK = -$9A
    BLOCKS_LEFT = -$96
    ;; <DriverSettings::SPLIT_READS>: a long.
    SPLIT_READS = -$92
    ;; Other than 0 to agree on SCSI's synchronous transfer with the next request.
    ASKS_SYNCHRONOUS = -$8E
    ;; What <TransferBlock::MORE_FLAGS> gets: a word.
    MORE_FLAGS = -$8C
    ;; What <ActionBlock::FLAGS> gets, a long, to which each request adds its direction.
    FLAGS = -$8A
    ;; Four of the <DriverSettings>.
    EXTRA_FLAG = -$86
    FAST_SYNCHRONOUS = -$84
    SYNCHRONOUS = -$82
    NO_PARITY = -$80
    ;; How often the SCSI Manager 4.3's request has failed: a long.
    TRIES = -$7E
    ;; The address of the <TransferBlock>, or 0.
    BLOCK = -$7A
    ;; What the disk reported last: a <Report>.
    REPORT = -$76
    ;; The address of the driver's <DeviceEntry>.
    DEVICE_ENTRY = -$66
    ;; The address of the <IoParam> that is being done.
    REQUEST = -$62
    ;; The disk's <DeviceIdentity>, or -1 with the original SCSI Manager.
    DEVICE = -$5E
    ;; The disk's SCSI ID: a long.
    NUMBER = -$5A
    ;; The instructions for the original SCSI Manager: up to six <ScsiInstruction>s.
    INSTRUCTIONS = -$56
    ;; Which of them loops, and so has a count for <TransferOldWay> to set, from 0, or 0 for none: a word.
    LOOP_INSTRUCTION = -$1A
    ;; <DriverSettings::FIRST_BYTES>: a word.
    FIRST_BYTES = -$18
    ;; <DriverSettings::BLIND_COMPUTERS>.
    BLIND_COMPUTERS = -$16
    ;; Other than 0 to transfer blindly.
    BLIND = -$14
    ;; <DriverSettings::TRANSFER_MODE>, and the one that <Global::INSTRUCTIONS> are for, or 0.
    TRANSFER_MODE = -$12
    MODE_IN_USE = -$10
    ;; How many volumes the driver has had the system mount: a byte.
    MOUNTED = -$0E
    ;; <DriverSettings::UNUSED>. Nothing reads it.
    UNUSED_SETTING = -$0C
    ;; <DriverSettings::WAITS>.
    WAITS = -$0A
    ;; Other than 0 when the SCSI Manager 4.3 has the disk.
    USES_NEW_MANAGER = -$08
    ;; Other than 0 to make <Global::INSTRUCTIONS> again before the next transfer.
    REMAKES_INSTRUCTIONS = -$06
    ;; Other than 0 if the driver lets the original SCSI Manager transfer blindly on this computer.
    MAY_BE_BLIND = -$04
    ;; The computer, by its ROM's version, a byte: 0 for the Macintosh Plus, 1 for the Macintosh II and those like it,
    ;; and 2 for the others.
    COMPUTER = -$02
.endenum

;; What <FillGlobals> goes by, as offsets.
.enum PackedGlobals
    ;; How many bytes the globals have.
    BYTES = 0
    ;; What kind of data this is: a word, 1.
    KIND = 4
    ;; Where the bytes for <Unpack> are, from here.
    PACKED = 8
    ;; Where the list for <AddBase> is, from here.
    ADDRESSES = 12
.endenum

; For the correction of the ROM's File Manager.

;; What the instructions of <CatalogFix> and <ExtentsFix> have for an address until <InstallFix> has put it there.
PLACEHOLDER = $12345678

;; Writes the places of something in five ROMs, as <InstallFix> looks for them.
;; Parameters:
;;   plus = the place in the Macintosh Plus's ROM
;;   se = in the Macintosh SE's
;;   ii = in the Macintosh II's
;;   iici = in the Macintosh IIci's
;;   portable = in the Macintosh Portable's
.macro RomPlaces plus, se, ii, iici, portable
    Long plus
    Long se
    Long ii
    Long iici
    Long portable
.endmacro
