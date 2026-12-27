; retrocore: style=strict

;; The constants and the tables' forms of +3DOS.

; Drives.

;; What +3DOS knows of a drive. The first part describes the disk's format; the manual calls it the extended disk
;; parameter block, XDPB, and its start is that of CP/M. IX is its address in most routines.
.struct DriveBlock
    TRACK_RECORDS .word     ;; the records of 128 bytes on a track
    BLOCK_SHIFT .byte       ;; the bits of a record's number in its block: 3 for 1K, 4 for 2K
    BLOCK_MASK .byte        ;; the records of a block, less 1
    EXTENT_MASK .byte       ;; the 16K parts that an entry of the directory has, less 1
    LAST_BLOCK .word        ;; the number of the disk's last block
    LAST_ENTRY .word        ;; the number of the directory's last entry
    DIRECTORY_BLOCKS .res 2 ;; a bit for each block of the directory, from the first byte's top one on
    CHECKSUM_SIZE .word     ;; the records of the directory with a sum; bit 15 is set for a disk that can't be changed
    RESERVED_TRACKS .word   ;; the tracks before the directory
    SECTOR_SHIFT .byte      ;; the sector's size: 2 for 512 bytes
    SECTOR_MASK .byte       ;; the records of a sector, less 1
    SIDES .byte             ;; <SIDES_MASK>'s form, and <DOUBLE_TRACK>
    TRACKS .byte            ;; the tracks on a side
    SECTORS .byte           ;; the sectors on a track
    FIRST_SECTOR .byte      ;; the number of a track's first sector
    SECTOR_SIZE .word       ;; the bytes of a sector
    GAP .byte               ;; the gap's length for reading and writing
    FORMAT_GAP .byte        ;; the gap's length for a new format
    COMMAND_BITS .byte      ;; the bits of a command: 7 for both sides at once, 6 for MFM, 5 to pass deleted data
    FIXED_FORMAT .byte      ;; $FF if the format isn't to be found out from the disk
    STATE .byte             ;; <LOGGED_IN> to <IN_MEMORY>
    LETTER .byte            ;; the drive's letter
    UNIT .byte              ;; the controller's unit
    LAST_USED .res 3        ;; <FrameCounter> when the drive was used last
    OPEN_FILES .byte        ;; how many files are open
    FREE_ENTRIES .word      ;; how many entries of the directory are free
    TOP_ENTRY .word         ;; the highest entry that isn't free, or the last one of the directory
    CHECKSUMS .word         ;; the address of the sums of the directory's sectors
    BLOCK_MAP .word         ;; the address of the map of blocks: a bit for each, 1 for one in use
    LOG_IN .word            ;; the routine that finds out the disk's format
    READ .word              ;; the routine that reads a sector
    WRITE .word             ;; the routine that writes a sector
.endstruct

;; In <DriveBlock::SIDES>, the form: 0 for one side, 1 for tracks that change sides, 2 for one side after the other.
SIDES_MASK = $03
;; Bit 7 of <DriveBlock::SIDES>. The disk has 80 tracks, not 40.
DOUBLE_TRACK = 7

;; Bit 0 of <DriveBlock::STATE>. The disk's directory has been read.
LOGGED_IN = 0
;; Bit 1 of <DriveBlock::STATE>. The directory is being read.
LOGGING_IN = 1
;; Bit 2 of <DriveBlock::STATE>. The drive has a floppy disk.
HAS_FLOPPY = 2
;; Bit 3 of <DriveBlock::STATE>. The drive is in the RAM: drive M.
IN_MEMORY = 3
;; <IN_MEMORY> as a byte.
IN_MEMORY_BIT = $08

;; How many drives there can be, from A on.
DRIVES = 16
;; Bit 7 of the high byte of <DriveBlock::CHECKSUM_SIZE>. The disk can't be changed.
FIXED_DISK = 7

; Formats.

;; The number of the first sector of a CPC's system disk.
CPC_SYSTEM_SECTOR = $41
;; The number of the first sector of a CPC's data disk.
CPC_DATA_SECTOR = $C1
;; The bits of a sector's number that tell those two from the others.
SECTOR_KIND_MASK = $C0
;; How many formats <DiskFormats> has.
DISK_FORMATS = 4
;; The length of each.
DISK_FORMAT_SIZE = 10
;; The length of the specification of drive M's format.
DRIVE_M_FORMAT_SIZE = 8
;; The most bytes that a drive's map of blocks can have.
BLOCK_MAP_SIZE = 45
;; The most records of the directory that can have sums.
CHECKSUM_RECORDS = 64
;; The fewest buffers for drive M.
DRIVE_M_LEAST = 4
;; The bytes of a <DriveBlock> that <InitializeDrives> sets.
DRIVE_STATE_SIZE = 21
;; How long a disk is taken to be the same after its last use, in the 50ths of a second of <FrameCounter>.
SAME_DISK_FRAMES = 100

; The start of a disk's program.

;; Where the disk's first sector goes.
BootAddress = $FE00
;; Where it starts, from there on: after the specification of the disk's format.
BOOT_START = $10
;; The page for it.
BOOT_PAGE = 3
;; What the sector's bytes add up to.
BOOT_SUM = 3
;; The length of <BootSwitch>.
BOOT_SWITCH_SIZE = 5

; Files.

;; What +3DOS knows of an open file. The first 32 bytes are an entry of the directory, as in CP/M. BC is its address in
;; most routines.
.struct FileBlock
    USER .byte              ;; the user area, 0 to 15; <NO_ENTRY_USER> in a free entry; <WHOLE_DRIVE> for a drive
    NAME .res 8             ;; the name, with spaces after it; the top bits are attributes
    TYPE .res 3             ;; the type, the same; the top bits are the attributes `P`, `S` and `A`
    EXTENT .byte            ;; which 16K the entry has, in five bits
    BYTES .byte             ;; not used
    MODULE .byte            ;; the higher bits of that number
    RECORDS .byte           ;; the records in the entry's last 16K, up to 128
    BLOCKS .res 16          ;; the blocks' numbers, in bytes, or in words on a disk with more than 256
    ACCESS .byte            ;; how it is open: <READS>, <WRITES>, what others may do in the next two bits, and <IS_OPEN>
    DRIVE .byte             ;; the drive's letter
    FLAGS .byte             ;; <ENTRY_CHANGED> to <HAS_HEADER>
    END .res 3              ;; the bytes of the file, from the low byte on
    POSITION .res 3         ;; the place in the file
    RECORD .word            ;; the record at <FileBlock::ADDRESS>
    SECTOR .word            ;; the disk's sector that it is in
    ADDRESS .word           ;; the record's address in the cache
    PAGE .byte              ;; the page of that address
    HEADER .res 8           ;; what BASIC keeps in the file's header
.endstruct

;; Bit 0 of <FileBlock::ACCESS>. The file is read.
READS = 0
;; Bit 1 of <FileBlock::ACCESS>. The file is written.
WRITES = 1
;; Bit 7 of <FileBlock::ACCESS>. The file is open.
IS_OPEN = 7
;; The bits of <READS> and <WRITES>.
ACCESS_MASK = $03

;; Bit 0 of <FileBlock::FLAGS>. The entry isn't in the directory yet as it is here.
ENTRY_CHANGED = 0
;; Bit 1 of <FileBlock::FLAGS>. The entry is a new one: an entry of the directory is kept for it.
ENTRY_IS_NEW = 1
;; Bit 2 of <FileBlock::FLAGS>. There is no entry for this part of the file.
NO_ENTRY = 2
;; Bit 3 of <FileBlock::FLAGS>. <FileBlock::ADDRESS> has a record.
HAS_RECORD = 3
;; Bit 4 of <FileBlock::FLAGS>. The file has changed the record's sector.
SECTOR_CHANGED = 4
;; Bit 5 of <FileBlock::FLAGS>. The record is the one at <FileBlock::POSITION>.
RECORD_IS_THERE = 5
;; Bit 6 of <FileBlock::FLAGS>. The file has a header.
HAS_HEADER = 6

;; <ENTRY_CHANGED> and <ENTRY_IS_NEW>.
ENTRY_STATE_MASK = $03

;; The length of a <FileBlock>.
FILE_BLOCK_SIZE = 56
;; How many files can be open.
FILES = 16
;; How many <FileBlock>s there are: also <NameBlock> and <OldNameBlock>.
FILE_BLOCKS = 18
;; <FileBlock::USER> for a drive that is open as one file.
WHOLE_DRIVE = $22
;; <FileBlock::USER> of a free entry of the directory.
NO_ENTRY_USER = $E5
;; <FileBlock::USER> of an entry with the times of three others.
TIMES_USER = $21
;; The bit in <FileBlock::USER> for a password's entry, or the difference to one.
PASSWORD_BIT = $10
;; The length of an entry of the directory.
ENTRY_SIZE = 32
;; The length of a name and its type.
NAME_SIZE = 11
;; The bits of <FileBlock::EXTENT>.
EXTENT_BITS = $1F
;; The entries of a sector of the directory, less 1.
DIRECTORY_SECTOR_MASK = $0F
;; The end of a name.
DOS_NAME_END = $FF

; Headers and texts.

;; The character that ends a text.
SOFT_END = $1A
;; The issue of +3DOS that a header needs.
DOS_ISSUE = 1
;; The version within the issue.
HEADER_VERSION = 0
;; The length of <HeaderStart>.
HEADER_START_SIZE = 10
;; Where a header has the file's length.
HEADER_LENGTH_PLACE = 11

; The catalog.

;; The length of an entry of the catalog.
CATALOG_ENTRY_SIZE = 13

; The cache.

;; What +3DOS knows of a buffer of the cache. DE is its address in most routines. The buffers of a list are in the order
;; of their use, the last one first.
.struct CacheBuffer
    NEXT .word              ;; the next one, or 0
    CHANGED .byte           ;; bit 0: the disk has something else
    OWNER .word             ;; the file that changed it, or 0, or <DIRECTORY_OWNER>
    DRIVE .byte             ;; the drive's letter
    SECTOR .word            ;; the number of the sector on the drive
    ADDRESS .word           ;; the sector's address
    PAGE .byte              ;; the page of that address
.endstruct

;; <CacheBuffer::OWNER> for a sector of the directory.
DIRECTORY_OWNER = 1
;; The length of a <CacheBuffer>.
CACHE_BUFFER_SIZE = 11
;; How many buffers there can be.
CACHE_BUFFERS = 16
;; The length of a sector.
SECTOR_SIZE = 512
;; The length of a record.
RECORD_SIZE = 128
;; How many bytes go through <Window> at a time.
WINDOW_SIZE = 32

; The disk controller, a uPD765A.

;; The controller's main status: <CONTROLLER_EXECUTES> and the other bits.
ControllerStatusPort = $2FFD
;; The controller's data, commands and results.
ControllerDataPort = $3FFD
;; Bit 5 of <ControllerStatusPort>. A command's data goes to or from the disk.
CONTROLLER_EXECUTES = $20
;; Bit 4 of the same. A command is at work.
CONTROLLER_BUSY = 4

;; The controller's commands, without the bits of <DriveBlock::COMMAND_BITS>.
.enum ControllerCommand
    SPECIFY = 3             ;; sets the times
    GET_DRIVE_STATUS        ;; gives the third status byte
    WRITE                   ;; writes sectors
    READ                    ;; reads sectors
    RECALIBRATE             ;; goes to track 0
    GET_INTERRUPT_STATUS    ;; tells how a seek ended
    READ_ID = 10            ;; reads the next sector's identifier
    FORMAT = 13             ;; formats a track
    SEEK = 15               ;; goes to a track
    COMPARE = 17            ;; compares sectors with the memory
.endenum

;; The bit of a command for MFM, in <DriveBlock::COMMAND_BITS>.
COMMAND_MFM = $40
;; The bits of a command that writes: that one, and the one for both sides at once.
COMMAND_WRITE_BITS = $C0
;; <DriveBlock::COMMAND_BITS> of the usual formats: MFM, and to pass deleted data.
COMMAND_USUAL_BITS = $60

;; How a command ended, in <ResultStatus0>.
STATUS0_RESULT = $C0
;; <STATUS0_RESULT> for an unknown command, or when there is no interrupt to tell of.
STATUS0_INVALID = $80
;; In <ResultStatus0>: a seek has ended.
STATUS0_SEEK_END = $20
;; In <ResultStatus0>: the drive isn't ready.
STATUS0_NOT_READY = $08
;; In <ResultStatus0>: the head.
STATUS0_HEAD = $04
;; In <ResultStatus0>, and in a command's second byte: the unit.
UNIT_MASK = $03
;; In <ResultStatus1>: the track's last sector is done.
STATUS1_END = $80
;; Bit 5 of <ResultStatus1>. A sum is wrong.
STATUS1_CRC_ERROR = 5
;; Bit 2 of <ResultStatus1>. There is no such sector.
STATUS1_NO_DATA = 2
;; In <ResultStatus1>: the disk is write protected.
STATUS1_WRITE_PROTECTED = $02
;; Bit 0 of <ResultStatus1>. There is no address mark.
STATUS1_NO_MARK = 0
;; In <ResultStatus2>: the sector is the same as the memory.
STATUS2_SAME = $08
;; Bit 6 of a drive's status. The disk is write protected.
STATUS3_WRITE_PROTECTED = 6
;; In a drive's status: it is ready.
STATUS3_READY = $20
;; In a drive's status: it is ready, or the disk is write protected.
STATUS3_THERE = $60

;; What the controller is to do, as the driver keeps it at <CommandBlock>.
.struct ControllerBlock
    PAGE .byte              ;; the page at $C000 for the data
    ADDRESS .word           ;; the data's address
    LENGTH .word            ;; the data's length; only the low byte counts, and 0 is for 256
    COUNT .byte             ;; how many bytes the command has
    COMMAND .byte           ;; the command
    UNIT .byte              ;; the unit, and the head in bit 2
    TRACK .byte             ;; the track in the sector's identifier
    HEAD .byte              ;; the head in it
    SECTOR .byte            ;; the sector's number
    SIZE .byte              ;; the sector's size
    LAST_SECTOR .byte       ;; the last sector's number
    GAP .byte               ;; the gap's length
    DATA_SIZE .byte         ;; $FF, as the size isn't 0
.endstruct

;; The bits of <HAS_ONE_SIDE> and <HAS_TWO_SIDES>.
UNIT_SIDES = $03
;; The bits of <HAS_40_TRACKS> and <HAS_80_TRACKS>.
UNIT_TRACKS = $0C
;; Bit 0 of a unit's first byte at <UnitStates>. The second one is the track that it is on. The drive has one side.
HAS_ONE_SIDE = 0
;; Bit 1 of the same. The drive has two sides.
HAS_TWO_SIDES = 1
;; Bit 2 of the same. The drive has 40 tracks.
HAS_40_TRACKS = 2
;; Bit 3 of the same. The drive has 80 tracks.
HAS_80_TRACKS = 3
;; Bit 6 of the same. The track is known.
POSITION_KNOWN = 6

; Messages.

;; The texts of <DosTexts> after those for the errors 0 to 9.
.enum DosText
    PUT_DISK = 10           ;; asks for another disk
    DRIVE                   ;; the drive
    DISK                    ;; the drive, and "disk"
    TRACK                   ;; the drive and the track
    SECTOR                  ;; the drive, the track and the sector
    QUESTION                ;; what the user can do
.endenum

;; The bit of a text's number, for a text within another.
TEXT_NUMBER = $80
;; In a text: the drive's letter.
TEXT_DRIVE = $FE
;; In a text: the track's number.
TEXT_TRACK = $FD
;; In a text: the sector's number.
TEXT_SECTOR = $FC
;; The end of <AskKeys>.
ASK_KEYS_END = $FF
;; The bytes from <WindowCopy> on that <InitializeDos> clears.
DOS_VARIABLES_SIZE = $0A00

;; The count for <MotorOn>'s loop that takes a tenth of a second.
MOTOR_TENTH = 13640
