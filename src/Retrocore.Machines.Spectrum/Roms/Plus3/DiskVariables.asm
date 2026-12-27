; retrocore: style=strict

;; The variables and buffers of the disk commands of the +2A's and +3's ROM 1, in page 7. The editor has its own there
;; too.

;; The first name that a command gives to +3DOS, with <DOS_NAME_END> after it. The second one follows.
NameBuffer = $ED01
;; The entries of the directory for CAT, the sectors' identifiers for FORMAT, and the printer's bytes for COPY EXP. COPY
;; has its data at this address in page 0.
DiskBuffer = $ED11
;; What the bytes for the printer are inverted with, in COPY EXP.
CopyInverse = $ED16

; COPY's variables are on the second screen, which only the user can show.

;; Where the name of the file that is copied is in <NameBuffer>.
CopySourceName = $C000
;; Where the name of the copy is there.
CopyTargetName = $C002
;; The drive that the copy comes from.
CopySourceDrive = $C004
;; The drive that it goes to.
CopyTargetDrive = $C005
;; 1 when all of the file has been read.
CopyAtEnd = $C006
;; How many bytes drive M has free, up to 63K.
CopyRoom = $C007
;; 1 if drive M has less than 2K free, so that the copy doesn't go through it.
CopyDirectly = $C009
;; 1 when the new file is there. It goes if there is an error.
CopyTargetMade = $C00A
;; 1 if a name has a `?` or a `*`.
NameIsWild = $C00B
;; Where COPY sends the file: <Token::SCREEN_STRING>, <Token::LPRINT>, or 0 for a file. Then 1 when the directory has
;; been read once.
CopyDevice = $C00C
;; How many bytes are in the temporary file, or in the new file for COPY TO SPECTRUM FORMAT.
CopyLength = $C00D
;; How many files have been copied.
CopyCount = $C00F
;; The name of the new file, as it is given to +3DOS.
CopyTarget = $C010
;; The name of the file that is copied.
CopySource = $C022
;; The entry of the directory that <LastCatalogEntry> had before, where +3DOS goes on from.
CatalogStart = $C034
;; The entry that +3DOS found.
LastCatalogEntry = $C041
;; The name of the temporary file.
TemporaryName = $C04E

; What <UseDosStack> keeps, beside +3DOS's own variables.

;; The stack pointer before.
DosCallerStack = $E602
;; The return address of <LeaveDosStack>.
DosReturn = $E604
;; AF.
DosAF = $E606
;; HL.
DosHL = $E608
;; DE.
DosDE = $E60A
;; BC.
DosBC = $E60C
;; The end of the bytes that were on the stack.
DosStackCopy = $E7FF

; Constants.

;; The end of a name for +3DOS.
DOS_NAME_END = $FF
;; The most bytes of a name with its drive and user area: 16 characters, and the <DOS_NAME_END> after them.
MAX_NAME = 17
;; How long an entry of +3DOS's catalog is: the name in eight and three characters, whose attributes are in the last
;; three's top bits, and the size in K.
CATALOG_ENTRY_SIZE = 13
;; How many entries CAT reads at a time, with the last one before them.
CATALOG_ENTRIES = 64
;; +3DOS's error for a name that isn't right.
DOS_BAD_NAME = 20
;; +3DOS's error for a file that isn't there.
DOS_NO_FILE = 23
;; +3DOS's error at the end of a file.
DOS_END_OF_FILE = 25
;; +3DOS's error for a disk that it can't start from.
DOS_NOT_BOOTABLE = 35
;; +3DOS's error for a disk of an unknown format.
DOS_UNKNOWN_FORMAT = 6
;; +3DOS's error for a track that has no format yet.
DOS_NO_ADDRESS_MARK = 5
;; +3DOS's error for a format that the drive can't have.
DOS_UNSUITABLE = 9
;; How many bytes COPY reads and writes at a time.
COPY_PART = $0800
;; How much of the stack <UseDosStack> keeps.
DOS_STACK_SIZE = $84

;; The bit of <Dos::SetAttributes> for the attribute `P`: the file can't be changed.
ATTRIBUTE_PROTECTED = 2
;; That for `S`: the file is for the system, so that CAT doesn't show it.
ATTRIBUTE_SYSTEM = 1
;; That for `A`: the file has been put in an archive.
ATTRIBUTE_ARCHIVE = 0

;; BASIC's seven bytes in the header of a file of +3DOS, as <Dos::GetHeader> gives them.
.struct DosHeader
    TYPE .byte              ;; what it is, a <TapeType>
    LENGTH .word            ;; the bytes of the data
    START .word             ;; the address, a program's line, or an array's name in the high byte
    PROGRAM_LENGTH .word    ;; the bytes of a program without its variables
.endstruct
