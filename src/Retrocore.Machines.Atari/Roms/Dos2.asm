;; ATARI DOS 2.0S ($0700-$3305)
;;
;; The disk operating system Atari shipped with its 810 drive from 1980 (this source is of the boot sectors, DOS.SYS and
;; DUP.SYS on Atari's 810 Master Diskette). The OS boots its first three sectors, and they load DOS.SYS, which stays in
;; memory; DUP.SYS, the menu, comes in from the disk only when it is asked for, or at a boot with no cartridge. The
;; source is in the order of memory:
;;
;; - The boot sectors' header and loader, and the sector I/O under everything (Dos2/Boot.asm).
;; - The file manager's commands, which CIO calls for the D: device (Dos2/FileManager.asm).
;; - What they are built from: names, the directory, the VTOC, the files' sectors, the errors (Dos2/FileSystem.asm).
;; - Its variables, the files' control blocks and the directory buffer (Dos2/Storage.asm).
;; - The resident part of DUP.SYS: the start-up with AUTORUN.SYS, the binary loader and MEM.SAV (Dos2/Resident.asm).
;; - The buffers and DUP.SYS's variables, which no file has (Dos2/DupStorage.asm).
;; - DUP.SYS: the menu (Dos2/DupMenu.asm), its options (Dos2/DupDirectory.asm, DupCopy.asm, DupCommands.asm,
;;   DupDuplicate.asm and DupSave.asm), and what they read and show text with (Dos2/DupInput.asm).
;;
;; The disk: 720 sectors of 128 bytes, of which DOS uses 1 to 719. Sectors 1 to 3 are the boot's, 360 is the VTOC, with
;; a bit for each free sector, and 361 to 368 the directory, 64 entries of 16 bytes. The other 707 are the files'. A
;; sector of a file holds up to 125 bytes and then its link: the file's number and the next sector's in 6 and 10 bits,
;; and the count of bytes. DOS 2.0S also has the code for double-density drives' 256-byte sectors, which DOS 2.0D was
;; sold for.
;;
;; The file manager was written by Paul Laughton at Shepardson Microsystems. Its labels here are the ones in its
;; listing, published in Inside Atari DOS (Bill Wilkinson, Compute! Books, 1982), which Optimized Systems Software then
;; owned, but for the OS's own locations, which have the OS's names, and the ones that clash with them: TIMOUT, here
;; SECTOR_TIMEOUT, and TEMP1 to TEMP4, here FMSTEMP1 to FMSTEMP4. The listing's DCBCWS, the command that writes a
;; sector, is 'P'; the disk's DOS has 'W', which reads each sector back (DISK_WRITE). The resident part and
;; DUP.SYS were never published, and their labels are the SDK's.
;;
;; Where DOS has storage, the disk holds what was in memory when the DOS.SYS was written: bytes marked "leftover".
;; Maintained by hand; it assembles byte-identically to the disk's boot sectors, DOS.SYS and DUP.SYS.

.cpu Mos6502

.include "OsEquates.asm"
.include "OsEntries.asm"

; Memory.

FMSORG = $0700                      ;; where the boot sectors load, and DOS starts
MEMSAV_START = $1D7C                ;; the start of the memory MEM.SAV keeps, which DUP.SYS and its buffers use
BINARY_HEADER = COPY_BUFFER         ;; the first two bytes of a file that <LOAD_FILE> loads, in DUP.SYS's copy buffer
MEMSAV_SIZE = DUP_END+1-MEMSAV_START ;; the bytes MEM.SAV keeps
ANSWER = $0100                      ;; <SAVE_ERROR>'s answer, at the bottom of the stack's page
STAK = $0102                        ;; with ENTSTK, the high byte of the address a put-byte call returns to
OSBTM = $DF                         ;; the pages from here on are the OS's, for <DFMPUT>
SKSTAT_OVERRUN = %00100000          ;; SKSTAT's bit for a serial input overrun, 0 after one
SYSTEM_TIMER_3 = 3                  ;; SETVBV's number for system timer 3, CDTMV3

; The file manager's zero page, from FMSZPG.

ZBUFP = FMSZPG                      ;; a pointer: the file name, or a buffer being set up or copied (2 bytes)
ZDRVA = FMSZPG+2                    ;; the drive's VTOC buffer (2 bytes)
ZSBA = FMSZPG+4                     ;; the file's sector buffer, or the caller's own for whole sectors (2 bytes)
ERRNO = FMSZPG+6                    ;; the error a command would end with (<ERDBAD>)

; HATABS.

HATABS_USED = 30                    ;; the bytes of HATABS that <CLRFCB> looks through, of 3 for a device

; The disk's commands, sizes and drive types.

DISK_READ = 'R'                     ;; read a sector
DISK_WRITE = 'W'                    ;; write a sector and read it back to check it; 'P' would be faster
DISK_STATUS = 'S'                   ;; read the drive's status into DVSTAT
DISK_FORMAT = '!'                   ;; format the disk, returning the bad sectors' numbers
STATUS_256 = %00100000              ;; the status's bit for a drive with 256-byte sectors
BAD_SECTORS_END = $FF               ;; both bytes of the word that ends a format's list of bad sectors
BAD_DATA = $83                      ;; the status <DSYSIO> takes for a sector that couldn't be read
SECTOR_TIMEOUT = 15                 ;; the timeout for a sector, in seconds
RETRIES = 3                         ;; how many more times a disk command is tried
DRIVE_NONE = 0                      ;; <DRVTBL>: no such drive
DRIVE_128 = 1                       ;; <DRVTBL>: a drive with 128-byte sectors, as the 810's
DRIVE_256 = 2                       ;; <DRVTBL>: a drive with 256-byte sectors
DATA_128 = 125                      ;; the data in a 128-byte sector, and so its link's offset
DATA_256 = 253                      ;; the data in a 256-byte sector
BOOT_FAILED = %11000000             ;; <XBCONT>'s failure: a shift left puts bit 7 in carry
LMASK = %00000011                   ;; a link's high bits of the next sector, in the byte with the file's number
SHORT_COUNT = %01111111             ;; the count's bits in a DOS 1 sector's last byte; bit 7 marks a short one

; The VTOC, sector 360, by offset.

DVDTCD = 0                          ;; the type, <VTOC_DOS2>
DVDMSN = 1                          ;; how many sectors the disk has for files (2 bytes)
DVDNSA = 3                          ;; how many of them are free (2 bytes)
DVDWRQ = 5                          ;; nonzero, in memory, when the buffer has yet to be written
DVDSMP = 10                         ;; the map of free sectors: a bit each, 1 for a free one, from bit 7 for sector 0

VTOC_DOS2 = 2                       ;; DVDTCD for DOS 2
VTOC_SECTOR = 360                   ;; the VTOC's sector; the directory's come after it
SECTORS_FREE = 707                  ;; the sectors for files on an empty disk: 719, less 3, 1 and 8
MAP_BYTES = 90                      ;; the bytes of the map, for sectors 0 to 719

; A directory entry, by offset from <FILDIR>.

DFDFL1 = 0                          ;; the flags (DFDEDE and those after it); 0 for an entry never used
DFDCNT = 1                          ;; the count of sectors (2 bytes)
DFDSSN = 3                          ;; the first sector (2 bytes)
DFDPFN = 5                          ;; the name, 8 characters, then the extension, 3
DFDELN = 16                         ;; an entry's size

DFDEDE = $80                        ;; the entry's file was deleted
DFDINU = $40                        ;; the entry has a file
DFDLOC = $20                        ;; the file is locked
DFDNLD = $02                        ;; the file is DOS 2's, with a count of bytes in every sector
DFDOUT = $01                        ;; the file is new and still open

DIRECTORY_SECTORS = 8               ;; the directory's sectors, 361 to 368
NAME_MAIN = 8                       ;; the characters of a name before the extension
NAME_SIZE = 11                      ;; the characters of a name with its extension
ENTRY_LINE = 17                     ;; the place of the end of line in a file's line of the directory's text

; ICAX1's modes for an open, in FCBOTC.

OPIN = OREAD                        ;; read
OPOUT = OWRIT                       ;; write
OPDIR = $02                         ;; read the directory
OPAPND = $01                        ;; with OPOUT, write at the file's end

; A file's flags, FCBFLG.

FCBFAS = $80                        ;; the file is new or being appended to: it takes sectors as it goes
FCBFSM = $40                        ;; the sector in the buffer was changed, and has yet to be written

; CIO's commands for the file manager.

RENAME_COMMAND = $20                ;; rename: <XRENAME>
DELETE_COMMAND = $21                ;; delete: <XDELETE>
LOCK_COMMAND = $23                  ;; lock: <XLOCK>
UNLOCK_COMMAND = $24                ;; unlock: <XUNLOCK>
POINT_COMMAND = $25                 ;; move to a place in a file: <XPOINT>
NOTE_COMMAND = $26                  ;; get the place in a file: <XNOTE>
MAXDDC = $27                        ;; one past the last of them
FORMAT_COMMAND = $FE                ;; format the disk: <XFORMAT>
CIO_BYTES = %00000010               ;; the command's bit that is set to get or put bytes, and clear for a record

; Statuses.

FIRST_ERROR = $9F                   ;; ERRNO's start, one less than error 160
LAST_BYTE = 3                       ;; the byte read is the file's last: not an error
LOAD_NOT_OPENED = 1                 ;; <LOAD_FILE>: the file couldn't be opened
LOAD_NOT_BINARY_FILE = 3            ;; <LOAD_FILE>: the file doesn't start with $FF, $FF
LOAD_KEEPS_DUP = $80                ;; <LOAD_FLAGS>: DUP.SYS's memory needs nothing done

SECTOR_BUFFERS = 16                 ;; the sector buffers there can be
FCB_SIZE = IOCB_SIZE                ;; a file control block's size, the same as an IOCB's, so X is the offset of both
FCB_AREA = IOCB_COUNT*FCB_SIZE      ;; the size of all the file control blocks

; DUP.SYS: the menu and its options.

OPTION_COUNT = 15                   ;; the menu's options, A to O
SHFLOK_CAPS = $40                   ;; SHFLOK for capital letters
SCREEN_COLUMNS = 40                 ;; the characters on a line of the screen
CURSOR_UP = $1C                     ;; the screen editor's character to go a line up
CURSOR_DOWN = $1D                   ;; the screen editor's character to go a line down
DELETE_SCREEN_LINE = $9C            ;; the screen editor's character to delete the cursor's line
NAMES_SIZE = 40                     ;; the size of <NAMES>
LINE_SIZE = 80                      ;; the size of <LINE>
COPY_BUFFER_SIZE = 2*DATA_128       ;; the size of <COPY_BUFFER>: two sectors' data
DIRECTORY_LINE_SIZE = 20            ;; the size of <DIRECTORY_LINE>
EXTENSION_SIZE = NAME_SIZE-NAME_MAIN ;; the characters of a name's extension
HEX_DIGITS = 4                      ;; the digits an address can have
LAST_DRIVE = 4                      ;; the last drive's number
DISK_TRIES = 3                      ;; how many times DUP.SYS tries a disk command
LAST_SECTOR = 720                   ;; a disk's last sector
PASS_SIZE = 5                       ;; the size of <OTHER_PASS>
COPY_WILD = %10000000               ;; <COPY_FLAGS>: option C copies all the files a name matches
COPY_SWAPPING = %01000000           ;; <COPY_FLAGS>: option O does, with one drive
DUP_NAME_SIZE = 11                  ;; the size of <DUP_NAME>, with its end of line
DOS_NAME_SIZE = 7                   ;; the characters of DOS.SYS's name
FILE_HEADER_SIZE = 6                ;; the size of a binary file's start: <FILE_HEADER> and a segment's addresses
SEGMENT_HEADER_SIZE = 4             ;; the size of a segment's addresses
SAVE_LOW_END = $3200                ;; <SAVE_OPTION> has the user's memory put back for a segment that starts below this
VBLANK_IMMEDIATE = 6                ;; SETVBV's number for the immediate vertical blank's routine, VVBLKI
VBLANK_DEFERRED = 7                 ;; SETVBV's number for the deferred vertical blank's routine, VVBLKD
OPTION_LETTER = LOAD_ONLY           ;; the letter after a slash in the last parameter read, 0 for none
APPENDING = LOAD_ONLY               ;; <SAVE_OPEN>: bit 7 set to add to the end of the file
WRITING = LOAD_ONLY                 ;; <DUPLICATE_DISK_OPTION>: bit 7 set in the pass that writes

.org FMSORG

.include "Dos2/Boot.asm"
.include "Dos2/FileManager.asm"
.include "Dos2/FileSystem.asm"
.include "Dos2/Storage.asm"
.include "Dos2/Resident.asm"
.include "Dos2/DupStorage.asm"
.include "Dos2/DupMenu.asm"
.include "Dos2/DupDirectory.asm"
.include "Dos2/DupCopy.asm"
.include "Dos2/DupCommands.asm"
.include "Dos2/DupDuplicate.asm"
.include "Dos2/DupSave.asm"
.include "Dos2/DupInput.asm"
