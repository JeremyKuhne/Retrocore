; retrocore: style=strict

;; The constants of the disk interfaces' ROMs, and the forms of what MSX-DOS keeps on disks and in memory.

; The disk interfaces: the values of `DRIVER`.

;; National's FS-CF351, a cartridge with a 3.5-inch drive.
DRIVER_FSCF351 = 0

;; The Philips NMS 8250.
DRIVER_NMS8250 = 1

;; The Panasonic FS-A1WX.
DRIVER_FSA1WX = 2

;; The bank with MSX-DOS1 of the Panasonic FS-A1ST.
DRIVER_FSA1ST = 3

; The clock chip of the MSX2, which has 16 registers of 4 bits.

;; The number of the clock's register, when written.
ClockSelect = $B4

;; The clock's register: its low 4 bits.
ClockData = $B5

;; The register that chooses which 13 registers show, in bits 0 and 1, and lets the clock run.
CLOCK_MODE = 13

;; In <CLOCK_MODE>, the clock runs.
CLOCK_RUNS = 8

;; The register in the second group that is 1 for hours from 0 to 23.
CLOCK_24_HOURS = 10

;; The register for the chip's test.
CLOCK_TEST = 14

;; The register that resets parts of the clock.
CLOCK_RESET = 15

;; In <CLOCK_RESET>, starts the second anew.
CLOCK_RESET_FRACTION = 2

;; The register with the tens of the year.
CLOCK_YEAR_TENS = 12

; Characters.

;; Control P, which sends the console's text to the printer too, or no longer.
CHAR_CTRL_P = $10

;; Control S, which holds the console's text until the next key.
CHAR_CTRL_S = $13

; The disk.

;; The bytes of a sector.
SECTOR_SIZE = 512

;; The most drives that all interfaces together can have.
MAXIMUM_DRIVES = 8

;; The first number that isn't a drive's, with 0 for the current drive.
DRIVE_LIMIT = MAXIMUM_DRIVES + 1

;; What <DirectoryDrive> has when the buffer has no sector of a directory.
NO_DRIVE = $FF

;; The characters of a file's name with its extension.
NAME_LENGTH = 11

;; The characters of the extension.
EXTENSION_LENGTH = 3

; The values of the byte before a drive's FAT in memory.

;; The FAT must be read before it is used.
FAT_UNKNOWN = $FF

;; The FAT is as on the disk.
FAT_CLEAN = 0

;; The FAT has changes that the disk lacks.
FAT_CHANGED = 1

; The values of the entries in a FAT.

;; A cluster that can't be used. All from here up aren't the number of a next cluster.
CLUSTER_BAD = $FF7

;; The first value for the last cluster of a file.
CLUSTER_END = $FF8

;; What MSX-DOS writes for the last cluster of a file.
CLUSTER_LAST = $FFF

; A directory's entry.

;; The first character of the name in an entry whose file was deleted.
ENTRY_DELETED = $E5

;; The first character for a name that does start with <ENTRY_DELETED>.
ENTRY_STARTS_E5 = $05

;; In <DirectoryEntry::ATTRIBUTES>, a hidden file.
ATTRIBUTE_HIDDEN = $02

;; In <DirectoryEntry::ATTRIBUTES>, a file of the system.
ATTRIBUTE_SYSTEM = $04

;; The attributes that a search only finds when it asks for them: hidden, system, volume label and directory.
ATTRIBUTES_SPECIAL = $1E

;; An entry of the directory.
.struct DirectoryEntry
    ;; The name and the extension, filled with spaces.
    NAME .res 11
    ;; What kind of file it is.
    ATTRIBUTES .byte
    ;; Not used.
    UNUSED .res 10
    ;; The time of the last change, as `PackDate` makes it: hours, minutes and seconds by 2 in 5, 6 and 5 bits.
    TIME .word
    ;; The date of the last change: years since 1980, month and day in 7, 4 and 5 bits.
    DATE .word
    ;; The first cluster, or 0 for an empty file.
    FIRST_CLUSTER .word
    ;; The length in bytes.
    SIZE .dword
.endstruct

.assert .sizeof(DirectoryEntry) = 32, "A directory entry has 32 bytes."

;; What a disk's sizes are, for each drive: the drive parameter block. <DriverMakeTable> gives all but the first and
;; last fields.
.struct DriveTable
    ;; The drive, from 0.
    DRIVE .byte
    ;; The media byte, the first of the disk's <FAT>.
    ;; Also: MEDIA (MSXTDB)
    MEDIA .byte
    ;; The bytes of a sector.
    ;; Also: SECSIZ (MSXTDB)
    SECTOR_SIZE .word
    ;; The directory entries in a sector, less 1.
    ;; Also: DIRMSK (MSXTDB)
    ENTRY_MASK .byte
    ;; How many bits <ENTRY_MASK> has.
    ;; Also: DIRSHFT (MSXTDB)
    ENTRY_SHIFT .byte
    ;; The sectors of a cluster, less 1.
    ;; Also: CLUSMSK (MSXTDB)
    CLUSTER_MASK .byte
    ;; How many bits <CLUSTER_MASK> has, and 1 more.
    ;; Also: CLUSSHFT (MSXTDB)
    CLUSTER_SHIFT .byte
    ;; The first sector of the first <FAT>.
    ;; Also: FIRFAT (MSXTDB)
    FIRST_FAT .word
    ;; The number of FATs.
    ;; Also: FATCNT (MSXTDB)
    FAT_COUNT .byte
    ;; The number of entries in the directory.
    ;; Also: MAXENT (MSXTDB)
    ENTRY_COUNT .byte
    ;; The first sector of the files' data.
    ;; Also: FIRREC (MSXTDB)
    FIRST_DATA .word
    ;; The highest number of a cluster. The first is number 2.
    ;; Also: MAXCLUS (MSXTDB)
    CLUSTER_LIMIT .word
    ;; The sectors of a <FAT>.
    ;; Also: FATSIZ (MSXTDB)
    FAT_SECTORS .byte
    ;; The first sector of the directory.
    ;; Also: FIRDIR (MSXTDB)
    FIRST_DIRECTORY .word
    ;; The address of the FAT in memory. The byte before it is <FAT_UNKNOWN>, <FAT_CLEAN> or <FAT_CHANGED>.
    FAT .word
.endstruct

.assert .sizeof(DriveTable) = 21, "A DriveTable has 21 bytes."

; Files.

;; In <ControlBlock::DEVICE>, the file has no changes since it was opened.
CONTROL_CLEAN = 1 << CONTROL_CLEAN_BIT

;; The bit of <CONTROL_CLEAN>.
CONTROL_CLEAN_BIT = 6

;; In <ControlBlock::DEVICE>, the file is a device, <DEVICE_PRN> to <DEVICE_CON>.
CONTROL_DEVICE = $80

;; The printer. The other name `LST` is $FC, the device without data `NUL` $FD, and the auxiliary device `AUX` $FE.
DEVICE_PRN = $FB

;; The keyboard and the screen.
DEVICE_CON = $FF

;; The records in an extent, by which CP/M counts a file's length: 128 of 128 bytes.
RECORDS_PER_EXTENT = 128

;; From this size of a record on, a random record's number has only 3 bytes.
RECORD_SIZE_LONG_NUMBER = 64

;; In the drive's place of a control block, $FF is for an extended one, and in the extent, a search with this bit takes
;; all files.
SEARCH_ALL = $80

;; A program's file control block, for one file. The program sets the first two fields.
.struct ControlBlock
    ;; The drive from 1, or 0 for the current one.
    DRIVE .byte
    ;; The name and the extension, filled with spaces.
    NAME .res 11
    ;; The extent, for the functions that work as CP/M's.
    EXTENT .word
    ;; The bytes of a record for the functions for blocks. CP/M's use 128.
    RECORD_SIZE .word
    ;; The file's length in bytes.
    SIZE .dword
    ;; The date of the last change, as in <DirectoryEntry::DATE>.
    DATE .word
    ;; The time of the last change.
    TIME .word
    ;; The drive with <CONTROL_CLEAN>, or a device.
    DEVICE .byte
    ;; The number of the file's entry in the directory.
    ENTRY .byte
    ;; The file's first cluster.
    FIRST_CLUSTER .word
    ;; The cluster that was used last.
    LAST_CLUSTER .word
    ;; Which cluster of the file that was, from 0.
    LAST_POSITION .word
    ;; The record in the extent, for reading and writing in order.
    RECORD .byte
    ;; The number of the random record.
    RANDOM .dword
.endstruct

.assert .sizeof(ControlBlock) = 37, "A ControlBlock has 37 bytes."

;; In the control block for the function that renames files, the place of the new name's drive.
RENAME_DRIVE = 16

;; There, the place of the new name.
RENAME_NAME = 17

; Functions.

;; What function 12 answers: CP/M 2.2.
CPM_VERSION = $22

;; In E, function 6 reads a key instead of writing a character.
DIRECT_READ = $FF

;; What <DiskErrorEntry>'s routine answers to end the program. 0 is to go on without the sector, and 1 to try again.
DISK_ERROR_STOP = 2

; Dates.

;; The first year that MSX-DOS knows. Dates are kept as the days since its January 1.
FIRST_YEAR = 1980

;; The years that a date can have, from <FIRST_YEAR> on.
YEARS = 120

;; The days of four years.
DAYS_IN_FOUR_YEARS = 4 * 365 + 1

;; What is taken off the days of four years at a time to find the year: 200, two of which are more than 365.
YEAR_PART_DAYS = 200

;; The date at the start without a clock: January 1, 1984.
FIRST_STORED_DATE = DAYS_IN_FOUR_YEARS

; The start.

;; The bytes of memory that the driver has, whose address <GetDriverWork> gives.
.if DRIVER = DRIVER_FSCF351
DRIVER_WORK_BYTES = $0A
.elseif DRIVER = DRIVER_NMS8250
DRIVER_WORK_BYTES = $08
.else
DRIVER_WORK_BYTES = $1A
.endif

;; The files that BASIC can have open when Disk BASIC starts, with file 0.
DEFAULT_FILES = 7

;; The bytes of the stack for MSX-DOS's interrupts.
INTERRUPT_STACK_BYTES = $A0

;; The keyboard's row with Shift, Ctrl, Graph, Caps, Code and F1 to F3.
MODIFIER_ROW = 6

;; Four bytes in the main ROM that say which characters start one of two bytes, as those of Japanese do: two ranges,
;; each its first and the one after its last. They are 0 in an MSX without such characters.
MainRomWideCharacters = $0034

; Disk BASIC.

;; The mode with which BASIC opens a file to load or save a program in tokens.
TOKENS_MODE = $80

;; The first byte of a program saved in tokens.
PROGRAM_BYTE = $FF

;; The first byte of a file from `BSAVE`.
PROGRAM_BINARY = $FE

; The types of BASIC's values: the number of their bytes.

;; An integer.
TYPE_INTEGER = 2

;; A string's descriptor.
TYPE_STRING = 3

;; A number of 6 digits.
TYPE_SINGLE = 4

;; A number of 14 digits.
TYPE_DOUBLE = 8

; The errors of Disk BASIC. <ErrorTexts> has their texts.

;; The file allocation table is wrong.
ERROR_BAD_FAT = $3C

;; The file's mode doesn't allow the statement.
ERROR_BAD_FILE_MODE = $3D

;; There is no such drive.
ERROR_BAD_DRIVE_NAME = $3E

;; There is no such sector.
ERROR_BAD_SECTOR_NUMBER = $3F

;; The file must be closed first.
ERROR_FILE_STILL_OPEN = $40

;; A file has the new name.
ERROR_FILE_ALREADY_EXISTS = $41

;; The disk has no room.
ERROR_DISK_FULL = $42

;; The directory has no room.
ERROR_TOO_MANY_FILES = $43

;; The disk is protected from writing.
ERROR_WRITE_PROTECTED = $44

;; The disk or the drive failed.
ERROR_DISK_IO = $45

;; No disk is in the drive.
ERROR_DISK_OFFLINE = $46

;; The new name is for another drive.
ERROR_RENAME_ACROSS_DISK = $47
