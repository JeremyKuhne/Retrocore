; retrocore: style=strict

;; The constants that the disk ROM's modules share: the disk controller, the serial interface, and how disks and files
;; are laid out.

; The hardware.

;; The ports of the disk interface, and of a serial interface that Amstrad planned and the CP/M BIOS has code for.
.scope Port

;; The gate array, with the ROMs and the mode.
GATE_ARRAY = $7F00
;; The drives' motors: bit 0 turns both on.
DISK_MOTOR = $FA7E
;; The disk controller's main status register. Its data register is the next port.
DISK_CONTROLLER = $FB7E
;; The serial chip's (SIO's) control register for channel A. The data register is the port before it.
SERIAL_A = $FADD
;; The serial chip's control register for channel B. The data register is the port before it.
SERIAL_B = $FADF
;; The control register of the timers that give the serial speeds.
TIMER_CONTROL = $FBDF
;; The low byte of the first timer's port. The others follow.
TIMER_LOW = $DC

.endscope

;; The commands of the disk controller, a uPD765, with the bits for double density and, for reading, for skipping
;; deleted sectors.
.scope DiskCommand

;; Sets the times for stepping, and for loading and unloading the head.
SPECIFY = $03
;; Gets the drive's state.
SENSE_DRIVE = $04
;; Moves the head out to track 0.
RECALIBRATE = $07
;; Tells how a movement of the head ended.
SENSE_INTERRUPT = $08
;; Moves the head to a track.
SEEK = $0F
;; Writes sectors.
WRITE = $45
;; Reads the next sector's header.
READ_ID = $4A
;; Formats a track.
FORMAT = $4D
;; Reads sectors.
READ = $66

.endscope

;; The bits of the disk controller's status registers.
.scope DiskStatus

;; Main status: a command is in progress.
BUSY = $10
;; Main status: it is in the part of a command where the data goes.
EXECUTING = $20
;; Main status, from this on: a byte can be read.
CAN_READ = $C0
;; Result 0: the drive isn't ready.
NOT_READY = $08
;; Result 0: 0 if the command ended well.
FAILED = $C0
;; Result 0 of <DiskCommand::SENSE_INTERRUPT>: there was no movement to tell of.
INVALID = $80
;; Result 1: the disk is write protected.
NOT_WRITABLE = $02
;; Always set in the error that the disk routines give.
ERROR = $40

.endscope

; Disks.

;; The tracks of a disk.
TRACK_COUNT = 40
;; The bytes of a sector.
SECTOR_SIZE = 512
;; The bytes of a record, CP/M's unit.
RECORD_SIZE = 128
;; The user number of a directory entry that is free.
FREE_ENTRY = $E5
;; The extent of a pattern: any.
ANY_EXTENT = $FF
;; The drive of a file that isn't open.
CLOSED = $FF

;; What tells the formats apart: bits 6 and 7 of a sector's number.
FORMAT_MASK = $C0
;; The first sector of a system disk, whose first two tracks have CP/M.
SYSTEM_SECTOR = $41
;; The first sector of a disk that has only data.
DATA_SECTOR = $C1

;; A drive's parameters: CP/M's disk parameter block, and Amstrad's more bytes.
.struct Parameters
    RECORDS_PER_TRACK .word                 ;; The records in a track.
    BLOCK_SHIFT .byte                       ;; The power of 2 that the records of a block are.
    BLOCK_MASK .byte                        ;; The records of a block, less 1.
    EXTENT_MASK .byte                       ;; The extents of a directory entry, less 1.
    LAST_BLOCK .word                        ;; The highest block's number.
    LAST_ENTRY .word                        ;; The highest directory entry's number.
    DIRECTORY_BLOCKS .word                  ;; A bit for each of the directory's blocks, from the first byte's bit 7 on.
    CHECKED_RECORDS .word                   ;; The directory's records with a checksum.
    RESERVED_TRACKS .word                   ;; The tracks before the directory.
    FIRST_SECTOR .byte                      ;; The first sector's number.
    SECTORS_PER_TRACK .byte                 ;; The sectors in a track.
    GAP .byte                               ;; The gap between sectors, for reading and writing.
    FORMAT_GAP .byte                        ;; The gap between sectors, for formatting.
    FILLER .byte                            ;; The byte that a formatted sector is filled with.
    SECTOR_SIZE .byte                       ;; The sector's size, as the controller has it: 2 for 512 bytes.
    RECORDS_PER_SECTOR .byte                ;; The records in a sector.
    TRACK .byte                             ;; The track that the head is at.
    IS_ALIGNED .byte                        ;; 0 if the head has to go to track 0 first.
    IS_FIXED .byte                          ;; Not 0 to keep the format, whatever the disk has.
    CHECKSUMS .res 16                       ;; The checksums of the directory's records.
    ALLOCATION .res 23                      ;; A bit for each block, set if it is used.
.endstruct

;; The bytes of a <Parameters> that are set at the start.
PARAMETERS_SIZE = Parameters::CHECKSUMS

;; CP/M's disk parameter header, which <Disk::SelectDrive> gives.
.struct DriveHeader
    TRANSLATION .word                       ;; The table of sector numbers, or 0 for none.
    ENTRY_COUNT .word                       ;; AMSDOS's: the directory entries up to the last one that is used.
    SCRATCH .res 4                          ;; For CP/M's own use.
    DIRECTORY .word                         ;; The buffer for a record of the directory.
    PARAMETERS .word                        ;; The drive's <Parameters>.
    CHECKSUMS .word                         ;; The checksums of the directory's records.
    ALLOCATION .word                        ;; The bits of the blocks.
.endstruct

;; What <Disk::WriteRecord> writes.
.scope RecordKind

;; A record of the directory, which goes to the disk at once.
DIRECTORY = 1
;; The first record of a new block, whose sectors needn't be read first.
NEW_BLOCK = 2

.endscope

; Files.

;; An entry of a disk's directory.
.struct DirectoryEntry
    USER .byte                              ;; The user, or <FREE_ENTRY>.
    NAME .res 8                             ;; The name, with blanks after it.
    ;; The type, with blanks after it. Bit 7 of the first character makes a file read only, that of the second a system
    ;; file.
    TYPE .res 3
    EXTENT .byte                            ;; The number of the 16K of the file that this entry has: bits 0 to 4.
    RESERVED .byte                          ;; Not used.
    EXTENT_HIGH .byte                       ;; The bits from 5 on of the number.
    RECORDS .byte                           ;; The records in this 16K.
    BLOCKS .res 16                          ;; The blocks, with zeros after them.
.endstruct

;; The bytes of a directory entry.
ENTRY_SIZE = 32
;; The directory entries in a record.
ENTRIES_PER_RECORD = 4
;; The characters of a name with the type.
NAME_SIZE = 11
;; The bytes of a user number and a name.
USER_NAME_SIZE = 12

;; An open file, and also a name with a drive.
.struct OpenFile
    DRIVE .byte                             ;; The drive, or <CLOSED>.
    ENTRY .tag DirectoryEntry               ;; The directory entry for the place where the file is read or written.
    RECORD .res 3                           ;; The number of the record at this place.
.endstruct

;; The first record of a file that isn't text: the tape's header of 64 bytes, and more.
.struct FileHeader
    USER .byte                              ;; The user when the file was written.
    NAME .res 11                            ;; The name and type.
    ZEROS .res 4                            ;; Always 0.
    BLOCK .byte                             ;; Not used, as is the next byte: for tapes.
    LAST .byte                              ;; Not used.
    TYPE .byte                              ;; The type: bit 0 is set for a protected file, bits 1 to 3 give the kind.
    LEFT .word                              ;; The bytes in the buffer: to read, or written since it was empty.
    ADDRESS .word                           ;; Where the data was.
    FIRST .byte                             ;; Not 0 while nothing of an output file is on the disk.
    TOTAL .word                             ;; The bytes of the whole file.
    ENTRY .word                             ;; Where the program starts.
    FREE .res 36                            ;; For the program.
    LENGTH .res 3                           ;; The bytes of the whole file, in 24 bits; those left for the input.
    CHECKSUM .word                          ;; The sum of the bytes before it.
.endstruct

;; The bytes of a file's header.
FILE_HEADER_SIZE = 69
;; The bytes of a file's header that the checksum covers.
CHECKED_SIZE = FileHeader::CHECKSUM

;; The state of the input or the output.
.struct Stream
    STATE .byte                             ;; 0, <BY_CHARACTERS> or <AS_WHOLE>.
    BUFFER .word                            ;; The buffer of 2K.
    NEXT .word                              ;; The address of the next character.
    HEADER .tag FileHeader                  ;; The header.
.endstruct

;; The bytes of the buffer for a file's data.
BUFFER_SIZE = 2048
;; The state of a file that is read or written by characters.
BY_CHARACTERS = 1
;; The state of a file that is read or written as a whole.
AS_WHOLE = 2

;; A file's type: a text.
TEXT_FILE = $16
;; The kind of a text, in the bits of <TYPE_MASK>.
TEXT_KIND = $06
;; The bits of a file's type that give the kind.
KIND_MASK = $0E
;; The bits of a file's type that give the kind and the protection.
TYPE_MASK = $0F
;; The kind of a BASIC program.
BASIC_KIND = 0
;; The kind of a program or data in bytes.
BINARY_KIND = 2

;; The bytes of a name in the catalog's table: $FF, the name with the type, and the size.
CATALOG_ENTRY_SIZE = 14
;; The names that the catalog has space for.
CATALOG_ENTRIES = 146

; Memory.

;; AMSDOS's variables, from the address on that IY has whenever the firmware calls the ROM. Under CP/M they are at
;; <CPM_AREA>, but only what comes from `PARAMETERS_A` on is there: it is for both.
.struct Area
    DRIVE .byte                             ;; The drive for names without one.
    USER .byte                              ;; The user for names without one.
    SELECTED .byte                          ;; The drive in use.
    HEADER .word                            ;; Its <DriveHeader>.
    ;; Not 0 if its bits of the blocks and `ENTRY_COUNT` are right for the disk in it.
    IS_KNOWN .byte
    STACK .word                             ;; The stack at the start of the command, for errors.
    INPUT_FILE .tag OpenFile                ;; The input file.
    OUTPUT_FILE .tag OpenFile               ;; The output file.
    INPUT .tag Stream                       ;; The state of the input.
    OUTPUT .tag Stream                      ;; The state of the output.
    RECORD .res 128                         ;; A record of a file, or names from a command.
    CASSETTE_ENTRIES .res 39                ;; The firmware's 13 entries for tapes, as they were.
    FAR_ENTRY .res 3                        ;; <Tapes::HandleCall>'s address and ROM, for the jump block's `RST $18`.
    UNUSED .word                            ;; Not used.
    PARAMETERS_A .tag Parameters            ;; Drive A's parameters.
    PARAMETERS_B .tag Parameters            ;; Drive B's parameters.
    HEADER_A .tag DriveHeader               ;; Drive A's header.
    HEADER_B .tag DriveHeader               ;; Drive B's header.
    DIRECTORY .res 128                      ;; A record of the directory.
    SECTOR .res 512                         ;; A sector.
.endstruct

;; The bytes that AMSDOS takes from the memory's top at the start.
AREA_SIZE = $500
;; The place of the second name of a command in <Area::RECORD>.
SECOND_NAME = 16
;; The entries of the jump block for files: 13 of 3 bytes.
CASSETTE_ENTRIES_SIZE = 39

;; The bytes of the BIOS's own variables, from <Bios::FirmwareJump> on.
CPM_WORK_SIZE = $A5
;; The value of IY under CP/M: its <Area::PARAMETERS_A> follows the BIOS's own variables.
CPM_AREA = $AC48
;; The top of the BIOS's stack, just under the ROM.
BIOS_STACK = $C000
;; Where CP/M has a jump to the warm start.
WARM_START_JUMP = $0000
;; Where CP/M has the devices of its four logical ones, with 2 bits for each.
IO_BYTE = $0003
;; Where CP/M has the current drive in bits 0 to 3, and the user.
CURRENT_DRIVE = $0004
;; Where CP/M has the jump to the <BDOS>.
BDOS_JUMP = $0005
;; Where programs start.
PROGRAMS = $0100
;; The address in the restart for interrupts, $38, where the CPU goes at each interrupt.
INTERRUPT_JUMP = $0039
;; The restart for interrupts.
INTERRUPT = $0038
;; The firmware's entry among the restarts that goes to the address in HL.
JUMP_TO_HL = $001E

;; The bytes of CP/M's command processor and <BDOS>, 11 sectors.
CPM_SIZE = $1600
;; The distance of the <BDOS>'s entry from the command processor's start.
BDOS_ENTRY = $0806
;; The distance of the command processor's entry, which its first jump goes to, from its start.
CCP_ENTRY = $035C

; Messages.

;; The numbers of the messages in <Messages::Texts>.
.scope Message

;; To the start of the next line.
NEW_LINE = 0
;; The space between names.
COLUMN_GAP = 1
;; A file's size.
SIZE = 2
;; The free space.
FREE = 3
;; A bad command.
BAD_COMMAND = 4
;; There is a file with the new name.
EXISTS = 5
;; There is no such file.
NOT_FOUND = 6
;; The directory is full.
DIRECTORY_FULL = 7
;; The disk is full.
DISK_FULL = 8
;; The disk was changed while a file was open.
DISK_CHANGED = 9
;; The file is read only.
READ_ONLY = 10
;; A file's name.
NAME = 11
;; The drive and the user.
DRIVE_AND_USER = 12
;; ^C.
BREAK = 13
;; CP/M can't be loaded.
CPM_FAILED = 14
;; The boot sector can't be loaded.
BOOT_FAILED = 15
;; A sector can't be read.
READ_FAILED = 16
;; A sector can't be written.
WRITE_FAILED = 17
;; The disk is write protected.
WRITE_PROTECTED = 18
;; There is no disk in the drive.
DISK_MISSING = 19
;; Asks what to do about an error.
RETRY = 20
;; Part of others: a new line and the drive.
DRIVE = 21
;; Part of others: `Failed to load`.
FAILED_TO_LOAD = 22
;; Part of others: a blank line.
BLANK_LINE = 23
;; Part of others: the drive and `disc`.
DISC = 24
;; Part of others: `fail`.
FAIL = 25
;; Part of others: `full`.
FULL = 26
;; Part of others: a new line and a file's name.
NEW_LINE_AND_NAME = 27
;; Part of others: `write`.
WRITE = 28
;; Part of others: `read`.
READ = 29

.endscope

;; Marks a message's number in a message.
INSERT = $80
;; In a message: DE as a decimal number of three digits.
INSERT_NUMBER = $FC
;; In a message: the file name in the directory entry at DE.
INSERT_NAME = $FD
;; In a message: the letter of the drive whose number is in C.
INSERT_DRIVE = $FE
;; The end of a message.
END_OF_MESSAGE = $FF

;; What is added to a message's number to make the error that BASIC gets, with <ERROR_SHOWN>.
FIRST_ERROR = 12
;; The bit of an error's number that says that the user has seen a message.
ERROR_SHOWN = $80
;; The error of a file that isn't open or is open already, or is used in two ways.
WRONG_STATE = 14
;; The error at the end of a file.
END_OF_FILE = 15

; Dr. LOGO.

;; What the screen shows.
.scope Screens

;; Graphics only.
FULL = 0
;; Graphics, and text below them.
SPLIT = 1
;; Text only.
TEXT = 2

.endscope

;; What happens when the turtle comes to the edge.
.scope Edges

;; It leaves the screen, which is a window of its plane.
WINDOW = 0
;; It comes back on the other side.
WRAP = 1
;; It is an error.
FENCE = 2

.endscope

;; What the turtle's pen does.
.scope Pens

;; It is up.
UP = 0
;; It is down.
DOWN = 1
;; It turns the points around.
REVERSE = 2
;; It draws in the background's color.
ERASE = 3

.endscope

;; The exponent's byte in an accumulator for the number 0: -64.
ZERO_EXPONENT = $C0
;; The entry of CP/M for programs.
BDOS = $0005
;; Where Dr. LOGO has its main program.
LOGO_MAIN = $044E
;; The text lines on the screen.
TEXT_LINES = 25
;; The points of graphics from left to right, as the firmware counts them.
SCREEN_WIDTH = 640
;; The points of graphics from top to bottom.
SCREEN_HEIGHT = 400

;; The distances of the addresses in the BIOS's jumps from the second one, the warm start.
.scope BiosEntry

;; Is there a character from the console?
CONSOLE_STATUS = 4
;; Reads from the console.
CONSOLE_INPUT = 7
;; Writes to the console.
CONSOLE_OUTPUT = 10
;; Writes to the printer.
LIST_OUTPUT = 13
;; Can the printer take a character?
LIST_STATUS = 43

.endscope
