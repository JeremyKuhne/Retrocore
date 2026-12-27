; retrocore: style=strict

;; The field in which the <DirectoryEntry> of a deleted file keeps the first character of its name.
ENTRY_FIRST_LETTER = DirectoryEntry::UNUSED

; Bits of the attributes, besides <ATTRIBUTE_HIDDEN> and <ATTRIBUTE_SYSTEM>.

;; The file can't be written to or deleted.
ATTRIBUTE_READ_ONLY = %00000001
;; The disk's name.
ATTRIBUTE_VOLUME = %00001000
;; A directory.
ATTRIBUTE_DIRECTORY = %00010000
;; The file was changed since it was archived.
ATTRIBUTE_ARCHIVE = %00100000

; Their numbers.

READ_ONLY_BIT = 0
VOLUME_BIT = 3
;; The bit of <ATTRIBUTE_SYSTEM>.
SYSTEM_BIT = 2
DIRECTORY_BIT = 4
ARCHIVE_BIT = 5
;; For a new file only: it must not exist yet.
CREATE_NEW_BIT = 7

;; What a program gets about a file from a search, 64 bytes. The kernel uses the bytes from 26 on itself.
.struct FileInfo
    ;; $FF, which tells it from a path.
    MARK .byte
    ;; The name as text, with its point, ending with a 0.
    NAME .res 13
    ;; The attributes.
    ATTRIBUTES .byte
    ;; The time and the date of the last change.
    TIME .word
    DATE .word
    ;; The first cluster.
    CLUSTER .word
    ;; The size.
    SIZE .res 4
    ;; The drive.
    DRIVE .byte
    ;; The disk's number, 4 bytes. For a device these are the address of its <DeviceBlock::DRIVER> and that of its
    ;; driver.
    VOLUME .res 4
    ;; The device's flags, or 0 for a file.
    DEVICE_FLAGS .byte
    ;; The attributes that the search takes.
    SEARCH .byte
    ;; The name that the search looks for, 11 characters.
    PATTERN .res 11
    ;; The <DirectoryPlace> of the entry.
    PLACE .res 12
    ;; Not used.
    UNUSED .res 9
.endstruct

;; An open file or device, which has a <FileInfo> up to its byte 31.
.struct OpenFile
    ;; Those bytes.
    INFO .res 32
    ;; The address of the <DriveUnit>.
    UNIT .word
    ;; The sector with the entry.
    SECTOR .word
    ;; The entry's number in it.
    ENTRY .byte
    ;; The directory's first cluster, or $FFFF for the root.
    DIRECTORY .word
    ;; The file's first cluster.
    FIRST .word
    ;; The cluster of the last transfer.
    CLUSTER .word
    ;; Its number in the file.
    INDEX .word
    ;; The place in the file.
    POSITION .res 4
    ;; How the file was opened, and its state: <NO_WRITING_BIT> and the ones after it.
    MODE .byte
    ;; Whether the memory of a transfer with a device is the kernel's.
    OWN_MEMORY .byte
.endstruct

;; Before an <OpenFile>: the address of the next one, 2 bytes, and the number of handles that it has.
OPEN_FILE_LINK = 3

; Bits of <OpenFile::MODE>.

;; The file can't be written to.
NO_WRITING_BIT = 0
;; The file can't be read.
NO_READING_BIT = 1
;; Child processes get the handle too.
INHERITED_BIT = 2
;; The file was deleted by its handle.
FILE_DELETED_BIT = 3
;; The file was written to, and its entry isn't up to date.
FILE_CHANGED_BIT = 7

;; A device.
.struct DeviceBlock
    ;; The address of the next one, or 0.
    NEXT .word
    ;; The address of the driver.
    DRIVER .word
    ;; Not used.
    UNUSED .res 6
    ;; DEVICE_ bits.
    FLAGS .byte
    ;; A <DirectoryEntry> for it.
    ENTRY .res .sizeof(DirectoryEntry)
.endstruct

; Bits of <DeviceBlock::FLAGS> and <FileInfo::DEVICE_FLAGS>.

;; It is a device.
IS_DEVICE = %10000000
;; Characters go as text: Ctrl+Z ends a file, and lines are read whole.
DEVICE_ASCII = %00100000
;; The device is the console, to read from it.
DEVICE_CONSOLE_IN = %00000001
;; The device is the console, to write to it.
DEVICE_CONSOLE_OUT = %00000010

; Their numbers.

DEVICE_BIT = 7
;; For a file control block: the end of a line doesn't end a read.
DEVICE_BLOCK_BIT = 2
;; The end of the file was read.
DEVICE_END_BIT = 6
DEVICE_ASCII_BIT = 5

; What `CheckDisk` finds out.

;; The disk may be any: if it was changed, its parameters are read again.
CHECK_ANY_DISK = 0
;; The disk must be the one with the file: if another is in, the program is asked for it.
CHECK_SAME_DISK = 1
;; Nothing: the disk may have no files at all.
CHECK_NOTHING = 2

; Bits of <PathFlags>. The first ones say how to read a path.

;; Devices aren't looked for: the last item is a directory.
PATH_NO_DEVICES_BIT = 0
;; An empty last item stands for any name.
PATH_ANY_NAME_BIT = 1
;; A path that is too long is no error.
PATH_TOO_LONG_BIT = 2
;; The directories are looked for on the disk.
PATH_SEARCH_BIT = 3
;; The last item was reached.
PATH_LAST_BIT = 4
;; The path starts from the root directory.
PATH_ROOT_BIT = 5
;; The disk was checked.
PATH_CHECKED_BIT = 6
;; The path can't be on another drive.
PATH_SAME_DRIVE_BIT = 7

; Bits of what was found in a path, by the function specification.

;; There are characters besides the drive's name.
PARSED_ANY_BIT = 0
;; There is a directory.
PARSED_DIRECTORY_BIT = 1
;; There is a drive's name.
PARSED_DRIVE_BIT = 2
;; The last item has a name.
PARSED_NAME_BIT = 3
;; The last item has an extension.
PARSED_EXTENSION_BIT = 4
;; The last item has wildcards.
PARSED_WILDCARD_BIT = 5
;; The last item is . or ..
PARSED_DOT_BIT = 6
;; The last item is ..
PARSED_DOTS_BIT = 7

; Bits of <CharacterFlags>, by the function specification.

;; The character isn't made a capital.
NO_CAPITAL_BIT = 0
;; It is the first byte of a Kanji.
KANJI_FIRST_BIT = 1
;; It is the second byte of a Kanji.
KANJI_SECOND_BIT = 2
;; It is part of a disk's name, which may have more characters than a file's.
VOLUME_NAME_BIT = 3
;; It can't be in a name.
NOT_IN_NAME_BIT = 4

; Bits of <SearchFlags>.

;; <FreePlace> has a free entry.
SEARCH_FREE_BIT = 0
;; The path goes through <MovedDirectory>.
SEARCH_LOOP_BIT = 1
;; Only existing files are looked for. Otherwise a new one is made.
SEARCH_ONLY_BIT = 2
;; The new file must not exist yet.
SEARCH_NEW_BIT = 3

; Bits of <SectorFlags>.

;; A FAT entry goes on in the next sector.
FAT_ENTRY_SPLIT_BIT = 0
;; The sector buffer with the directory's entry may have another sector now.
BUFFERS_MOVED_BIT = 1

;; What stands for the separator in <WholePath>.
PATH_SEPARATOR = 1
;; What follows <WholePath>.
PATH_END = 2

; Sectors. Bits of B for `GetSector`, and of <Buffer::FLAGS>.

;; For `GetSector`: the sector is read. Without it the buffer comes full of zeros.
SECTOR_READ_BIT = 0
;; The sector has a file's bytes, so that an error with it may be ignored.
BUFFER_DATA_BIT = 1
;; The buffer was chosen by `MarkBuffers`.
BUFFER_MARKED_BIT = 0
;; The sector goes to the last FAT, which isn't in <Buffer::COPIES>.
BUFFER_LAST_FAT_BIT = 6
;; The buffer isn't on the disk yet.
BUFFER_CHANGED_BIT = 7

; Bits of <TransferFlags>.

;; It is a read. Otherwise it is a write.
TRANSFER_READ_BIT = 0
;; New clusters are filled with zeros.
TRANSFER_CLEAR_BIT = 1
;; The address is in the segments of now, not in the program's.
TRANSFER_OWN_BIT = 2
;; The sector at hand was transferred to its end, and the next part starts with the next one.
TRANSFER_NEXT_BIT = 3
;; Nothing is transferred: the file's size is set to the place in it.
TRANSFER_SIZE_BIT = 4

; Bits of <DriveUnit::UNDELETE>.

;; The second FAT still has the clusters of deleted files.
UNDELETE_BIT = 0

; <DriveUnit::STATE>.

;; Nothing is known of the disk.
DISK_UNKNOWN = 0
;; The disk must be looked at again.
DISK_UNSURE = 1
;; The disk was used, but so long ago that it may have been changed.
DISK_OLD = 2
;; The disk was just used.
DISK_CHECKED = 7

; The driver's functions for <CallDriver>.

;; Reads sectors.
DRIVER_READ = 0
;; Writes sectors.
DRIVER_WRITE = 1
;; Tells whether the disk was changed.
DRIVER_CHANGED = 2
;; Fills the <DriveTable> in.
DRIVER_TABLE = 3
;; Gives the text with the choices for a new disk.
DRIVER_CHOICES = 4
;; Formats a disk.
DRIVER_FORMAT = 5

; Bits of C for the disk error routine.

;; The error came with a write.
ERROR_WRITE_BIT = 0
;; It isn't good to ignore the error.
ERROR_SERIOUS_BIT = 1
;; Stopping the program is the right answer.
ERROR_STOP_BIT = 2
;; DE is the sector.
ERROR_SECTOR_BIT = 3

;; The first cluster number that stands for no further cluster, less one.
LAST_CLUSTER_NUMBER = $0FF7
;; The entry of a file's last cluster.
FAT_END = $0FFF

;; The first sector of a disk.
.struct DiskHeader
    ;; A jump over the parameters, for a machine that runs the sector from its start.
    JUMP .res 3
    ;; The name of what formatted the disk.
    MAKER .res 8
    ;; The bytes of a sector.
    SECTOR_SIZE .word
    ;; The sectors of a cluster.
    CLUSTER_SECTORS .byte
    ;; The sectors before the first FAT.
    RESERVED .word
    ;; The number of FATs.
    FAT_COUNT .byte
    ;; The entries of the root directory.
    ROOT_ENTRIES .word
    ;; All sectors of the disk.
    SECTORS .word
    ;; The media descriptor.
    MEDIA .byte
    ;; The sectors of a FAT.
    FAT_SECTORS .word
    ;; The sectors of a track.
    TRACK_SECTORS .word
    ;; The sides.
    HEADS .word
    ;; The sectors before this one.
    HIDDEN .word
    ;; Where MSX starts the sector's program: a jump over the next bytes.
    CODE .res 2
    ;; The text "VOL_ID", if the disk was formatted by MSX-DOS2.
    VOLUME_MARK .res 6
    ;; <DriveUnit::UNDELETE>.
    UNDELETE .byte
    ;; The disk's number.
    VOLUME .res 4
.endstruct

;; A file control block of a program, for the functions of MSX-DOS1 and CP/M. MSX-DOS2 keeps other things in it than
;; <ControlBlock> has.
.struct FileBlock
    ;; The drive in the low 4 bits, 0 for the current one. For a search bit 7 asks for directories too.
    DRIVE .byte
    ;; The name and the extension, filled with spaces.
    NAME .res 11
    ;; The low byte of the extent, by which CP/M counts 128 records of 128 bytes.
    EXTENT .byte
    ;; The attributes.
    ATTRIBUTES .byte
    ;; The high byte of the extent, or for the functions with blocks the bytes of a record, 2 bytes.
    EXTENT_HIGH .byte
    ;; The records in the extent.
    RECORDS .byte
    ;; The file's size.
    SIZE .res 4
    ;; <FileInfo::VOLUME>.
    VOLUME .res 4
    ;; <OpenFile::DIRECTORY> to <OpenFile::INDEX>.
    DIRECTORY .word
    FIRST .word
    ;; The high 4 bits are flags: <BLOCK_CHANGED_BIT> and the ones before it.
    CLUSTER .word
    INDEX .word
    ;; The record in the extent for reading and writing in order.
    RECORD .byte
    ;; The record for the others.
    RANDOM .res 4
.endstruct

; Bits of the high byte of <FileBlock::CLUSTER>.

;; The device has reached the end of its file.
BLOCK_END_BIT = 4
;; It is a device.
BLOCK_DEVICE_BIT = 5
;; The file can't be written to.
BLOCK_READ_ONLY_BIT = 6
;; The file was written to.
BLOCK_CHANGED_BIT = 7

;; The bytes of a record of CP/M.
RECORD_BYTES = 128

;; Invalid File Control Block: a device that a file control block has was removed. The function specification doesn't
;; have this error, and only its text is known.
DOSERR_IFCB = $B7

; The jumps of a disk interface that <CallDriver> uses, with <DriveUnit::ENTRIES> to be added.

;; Transfers sectors.
TRANSFER_ENTRY = $4000
;; Tells whether the disk was changed.
CHANGED_ENTRY = $4003
;; Fills the <DriveTable> in.
TABLE_ENTRY = $4006
;; Gives the text with the kinds of disks.
CHOICES_ENTRY = $4009
;; Formats a disk.
FORMAT_ENTRY = $400C

;; The media descriptor of the RAM disk.
MEDIA_RAM_DISK = $FF
;; The lowest media descriptor of a disk.
MEDIA_LOWEST = $F8

;; The handles that a process can have.
HANDLES = 63

; The bottom of page 0 when it has RAM, for the kernel and for programs alike.

;; Calls a function of the kernel.
FunctionEntryInPage0 = $0005
;; Writes a primary slot, and its secondary slots: `KernelBase::WritePrimary`.
WritePrimaryInPage0 = $0046
;; Writes back the secondary slots: `KernelBase::RestoreSecondary`.
RestoreSecondaryInPage0 = $004B
;; Takes a segment, only in the kernel.
TakeSegmentInPage0 = $005C
;; Gives a segment back, only in the kernel.
GiveSegmentInPage0 = $005F

;; The bytes of the stack for interrupts.
INTERRUPT_STACK = 200

; The registers that say which segment of the memory mapper each page has.

;; The segment of page 0, $0000-$3FFF.
MapperPage0 = $FC
;; The segment of page 1, $4000-$7FFF.
MapperPage1 = $FD
;; The segment of page 2, $8000-$BFFF.
MapperPage2 = $FE
;; The segment of page 3, $C000-$FFFF.
MapperPage3 = $FF

; Entries of the BIOS that only an MSX turbo R has.

;; Changes the processor.
;; In: A = 0 for the Z80, 1 for the R800 with the ROMs, or 2 for the R800 with the ROMs' copy in RAM, and bit 7 set to
;;   change the light on the computer too
ChangeCpu = $0180
;; Tells which processor runs.
;; Out: A = the processor, as for <ChangeCpu>
GetCpu = $0183

;; The kernel's first byte, `KernelBase`, where it runs. It starts the kernel.
KernelStart = $0000
;; Where the kernel is in the third bank.
KERNEL_IMAGE = $4100
;; The bytes that are copied from there, a little more than the kernel has.
KERNEL_BYTES = $3EF0

;; The bytes of the stack for the functions of MSX-DOS.
FUNCTION_STACK = 300

;; The least segments that the first memory mapper must have.
SEGMENTS_NEEDED = 6

;; A memory mapper, in the table that a program gets from the extended BIOS.
.struct Mapper
    ;; Its slot.
    SLOT .byte
    ;; The number of its segments.
    SEGMENTS .byte
    ;; The number of free ones.
    FREE .byte
    ;; The number of the system's.
    SYSTEM .byte
    ;; The number of the programs'.
    USER .byte
    UNUSED .res 3
.endstruct

; The texts of <Messages>, by number.

;; There is too little memory.
MESSAGE_NO_MEMORY = 1
;; Asks for a drive's letter. The letters follow, and then <MESSAGE_DRIVES_END>.
MESSAGE_DRIVE = 2
;; Comes after the letters.
MESSAGE_DRIVES_END = 3
;; Asks for a key before a disk is formatted.
MESSAGE_FORMAT_READY = 4
;; A format was stopped.
MESSAGE_ABORTED = 5
;; A format is finished.
MESSAGE_FORMATTED = 6
;; Asks for a disk. The drive's letter follows, and then <MESSAGE_DISK_END>.
MESSAGE_INSERT_DISK = 7
;; Comes after the letter.
MESSAGE_DISK_END = 8
;; Asks for a key when the disk is in the drive.
MESSAGE_DISK_READY = 9
;; Comes before an error's text.
MESSAGE_ERROR = 10
;; Comes before the number of a system's error that has no text.
MESSAGE_SYSTEM_ERROR = 11
;; Comes before the number of a program's error that has no text.
MESSAGE_USER_ERROR = 12

;; The version of MSX-DOS in this ROM, as <DosVersion> has it.
DOS_VERSION = $23
;; Where MSX-DOS1 starts, in the ROM's fourth bank, once it has the work area and the hooks.
OLD_START = $58A8
;; Which bank page 1 has, when written.
BankRegister = $7FF0
;; Where the kernel's segment and its data segment are in page 2, for code that isn't the kernel's.
KERNEL_WINDOW = $8000
;; The bytes of the code that changes secondary slots, in the kernel from its `ReadPrimary` on.
SECONDARY_SLOT_CODE_BYTES = 26
;; For <ChangeCpu>: the turbo light shows the processor.
CPU_LIGHT = %10000000
;; For <ChangeCpu>: the R800, with the BIOS and BASIC in RAM. 0 is the Z80.
CPU_R800_RAM = 2
;; The most characters of a path or a name for a function, with the 0.
TEXT_BYTES = 100
;; What `COPY` has for the handle of a file that isn't open.
NO_HANDLE = $FF

; More errors of Disk BASIC, which MSX-DOS1 doesn't have.

;; A file that can only be read.
ERROR_FILE_WRITE_PROTECTED = $48
;; A directory has the name.
ERROR_DIRECTORY_EXISTS = $49
;; No directory has the name.
ERROR_DIRECTORY_NOT_FOUND = $4A
;; There is a RAM disk with files.
ERROR_RAM_DISK_EXISTS = $4B
;; The bytes that <ShowErrorHook> copies for a text, more than any has.
ERROR_TEXT_BYTES = 26
