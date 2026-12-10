; retrocore: style=strict
;; MBASIC 5.21: the names the modules share
;;
;; CP/M's page zero, the BDOS functions BASIC calls, the file data block kept for each open file, and BASIC's
;; tokens, function numbers, error codes and the bytes that introduce a constant in a program line. None of them
;; define bytes. Mbasic.asm includes this file before the modules.
;;
;; BASIC calls the BDOS through <Bdos> with the function in C and an FCB's or a buffer's address in DE. The console
;; and the printer do not go through the BDOS: start-up patches the BIOS's own entries into the calls in Console.asm,
;; found from <BiosWarmBoot>.
;;
;; Where a constant cites GW-BASIC, that source gives the same value for the same purpose. Its token names are `$`
;; plus the keyword, which is not an identifier here, and its token values match these only through `ON`, so the
;; tokens are not cited. Its file data block is a different layout, so those offsets are not cited either.
;; The naming log, docs/conversions/Mbasic.md, records the check.

; CP/M's page zero, below the program.

;; The warm boot jump. `SYSTEM` leaves BASIC through it.
;; Also: CPMWRM (GWBAS)
WarmBoot = $0000

;; The address inside the warm boot jump: the BIOS warm boot entry, from which start-up finds the BIOS console entries.
BiosWarmBoot = $0001

;; The BDOS entry. C is the function and DE is its argument.
;; Also: CPMENT (GWBAS)
Bdos = $0005

;; The address inside the BDOS jump: the top of the transient program area. String space starts below it.
TopOfTpa = $0006

; BDOS functions, passed in C to <Bdos>.

;; Return the CP/M version in A: 0 before CP/M 2, otherwise `$2x`.
BDOS_VERSION = 12

;; Reset the disk system, logging every drive back in.
;; Also: C_REST (GWBAS)
BDOS_RESET_DISKS = 13

;; Select the drive in E, where 0 is A.
;; Also: C_SDRV (GWBAS)
BDOS_SELECT_DRIVE = 14

;; Open the file the FCB at DE names. A is `$FF` when it is not found.
;; Also: C_OPEN (GWBAS)
BDOS_OPEN = 15

;; Close the file, recording its extent in the directory.
;; Also: C_CLOS (GWBAS)
BDOS_CLOSE = 16

;; Find the first directory entry matching the FCB at DE. A is `$FF` when there is none.
;; Also: C_SEAR (GWBAS)
BDOS_SEARCH_FIRST = 17

;; Find the next matching directory entry. A is `$FF` when there are no more.
BDOS_SEARCH_NEXT = 18

;; Delete the files the FCB at DE matches.
;; Also: C_DELE (GWBAS)
BDOS_DELETE = 19

;; Read the next record sequentially into the DMA buffer.
;; Also: C_READ (GWBAS)
BDOS_READ = 20

;; Write the DMA buffer as the next record.
BDOS_WRITE = 21

;; Create the file the FCB at DE names. A is `$FF` when the directory is full.
;; Also: C_MAKE (GWBAS)
BDOS_MAKE = 22

;; Rename the file the FCB at DE names to the name 16 bytes on.
;; Also: C_RENA (GWBAS)
BDOS_RENAME = 23

;; Return the current drive in A.
;; Also: C_GDRV (GWBAS)
BDOS_CURRENT_DRIVE = 25

;; Set the DMA buffer to DE.
;; Also: C_BUFF (GWBAS)
BDOS_SET_DMA = 26

;; Read the record the FCB's random record field names. CP/M 2.
;; Also: C_RNDR (GWBAS)
BDOS_READ_RANDOM = 33

;; Write the record the FCB's random record field names. CP/M 2.
;; Also: C_RNDW (GWBAS)
BDOS_WRITE_RANDOM = 34

;; Set the FCB's random record field to the file's size in records. CP/M 2.
BDOS_FILE_SIZE = 35

;; Set the FCB's random record field from its sequential position. CP/M 2.
BDOS_SET_RANDOM_RECORD = 36

; CP/M's default DMA buffer, and the size of a record.

;; The default DMA buffer, where CP/M leaves the command line's length and text.
;; Also: TBUFF (GWBAS)
DefaultDma = $0080

;; The same buffer, where a directory search returns its entries.
;; Also: DIRTMP (GWBAS)
DirectoryBuffer = DefaultDma

;; The bytes in a CP/M record, and in a file's sector buffer.
;; Also: DATPSC (GWBAS)
RECORD_SIZE = 128

; How a file is open, in the first byte of its <FileData>.

;; Sequential input.
;; Also: MD_SQI (GWBAS)
FILE_MODE_SEQUENTIAL_INPUT = 1

;; Sequential output.
;; Also: MD_SQO (GWBAS)
FILE_MODE_SEQUENTIAL_OUTPUT = 2

;; Random. GW-BASIC's `MD_RND` is 4, with a separate append mode, so it is not this value.
FILE_MODE_RANDOM = 3

; The file data block. One per open file. File 0, the program's file, ends at <FileData::RECORD_LENGTH>; a random
; file continues through its field buffer.

;; One open file's data block: its mode, CP/M file control block, sector buffer and, for a random file, the
;; record FIELD maps variables onto.
.struct FileData
    ;; The mode: 0 when closed, otherwise one of the file modes above.
    MODE .byte
    .union
        ;; CP/M's 36-byte file control block.
        CONTROL_BLOCK .res 36
        .struct
            ; The drive, the name and the extension.
            .res 12
            ;; The file control block's extent number, its byte 12.
            EXTENT .byte
            ; The two reserved bytes after the extent.
            .res 2
            ;; How many records the extent holds, the file control block's byte 15. `LOF` reads it.
            RECORD_COUNT .byte
            ; The allocation map, the file control block's bytes 16 to 31.
            .res 16
            ;; The current record in the extent, the file control block's byte 32.
            CURRENT_RECORD .byte
            ;; The random record number, the file control block's bytes 33 to 35.
            RANDOM_RECORD .res 3
        .endstruct
    .endunion
    ;; How many records have been read or written. `LOC` for a sequential file.
    RECORDS .word
    ;; The bytes in the sector buffer: those written, or <RECORD_SIZE> read, and 0 at the end of the file.
    BYTE_COUNT .byte
    ;; While reading, the bytes left in the sector buffer. While writing, the column printed to.
    BYTES_LEFT .byte
    ;; The <RECORD_SIZE>-byte sector buffer, CP/M's DMA buffer for the file.
    BUFFER .res 128
    ;; A random file's record length, from `OPEN`'s `LEN`, 128 when it is not given. File 0's block ends here.
    RECORD_LENGTH .word
    ;; Which 128-byte record of a random file is in the sector buffer, plus 1, or 0 when none is.
    PHYSICAL_RECORD .word
    ;; A random file's current record, from 1. `LOC` for a random file. Three bytes.
    LOGICAL_RECORD .res 3
    ;; Where `PRINT #` and `INPUT #` are in a random file's record.
    POSITION .word
    ;; The first byte of a random file's field buffer, which `FIELD` maps variables onto. The buffer runs on for
    ;; <FileData::RECORD_LENGTH> bytes; this member marks where it starts.
    FIELD .byte
.endstruct

.assert FileData::MODE = $00, "The file mode is the block's first byte."
.assert FileData::CONTROL_BLOCK = $01, "The file control block follows the mode."
.assert FileData::EXTENT = $0D, "The extent is the file control block's byte 12."
.assert FileData::RECORD_COUNT = $10, "The record count is the file control block's byte 15."
.assert FileData::CURRENT_RECORD = $21, "The current record is the file control block's byte 32."
.assert FileData::RANDOM_RECORD = $22, "The random record is the file control block's bytes 33 to 35."
.assert FileData::RECORDS = $25, "The record counter follows the file control block."
.assert FileData::BYTE_COUNT = $27, "The byte count follows the record counter."
.assert FileData::BYTES_LEFT = $28, "The bytes left follow the byte count."
.assert FileData::BUFFER = $29, "The sector buffer follows the counts."
.assert FileData::RECORD_LENGTH = $A9, "The record length follows the sector buffer."
.assert FileData::PHYSICAL_RECORD = $AB, "The physical record follows the record length."
.assert FileData::LOGICAL_RECORD = $AD, "The logical record follows the physical record."
.assert FileData::POSITION = $B0, "The field position follows the logical record."
.assert FileData::FIELD = $B2, "The field buffer follows the field position."

; Tokens. A reserved word in a program line is one byte, from $81, by its place in the statement dispatch and the
; reserved-word lists. A function is <TOKEN_FUNCTION> and then a FUNCTION_ number.

;; The token of `END`.
TOKEN_END = $81
;; The token of `FOR`.
TOKEN_FOR = $82
;; The token of `NEXT`.
TOKEN_NEXT = $83
;; The token of `DATA`.
TOKEN_DATA = $84
;; The token of `INPUT`.
TOKEN_INPUT = $85
;; The token of `DIM`.
TOKEN_DIM = $86
;; The token of `READ`.
TOKEN_READ = $87
;; The token of `LET`.
TOKEN_LET = $88
;; The token of `GOTO`.
TOKEN_GOTO = $89
;; The token of `RUN`.
TOKEN_RUN = $8A
;; The token of `IF`.
TOKEN_IF = $8B
;; The token of `RESTORE`.
TOKEN_RESTORE = $8C
;; The token of `GOSUB`.
TOKEN_GOSUB = $8D
;; The token of `RETURN`.
TOKEN_RETURN = $8E
;; The token of `REM`.
TOKEN_REM = $8F
;; The token of `STOP`.
TOKEN_STOP = $90
;; The token of `PRINT`.
TOKEN_PRINT = $91
;; The token of `CLEAR`.
TOKEN_CLEAR = $92
;; The token of `LIST`.
TOKEN_LIST = $93
;; The token of `NEW`.
TOKEN_NEW = $94
;; The token of `ON`.
TOKEN_ON = $95
;; The token of `NULL`.
TOKEN_NULL = $96
;; The token of `WAIT`.
TOKEN_WAIT = $97
;; The token of `DEF`.
TOKEN_DEF = $98
;; The token of `POKE`.
TOKEN_POKE = $99
;; The token of `CONT`.
TOKEN_CONT = $9A
;; The token of `OUT`.
TOKEN_OUT = $9D
;; The token of `LPRINT`.
TOKEN_LPRINT = $9E
;; The token of `LLIST`.
TOKEN_LLIST = $9F
;; The token of `WIDTH`.
TOKEN_WIDTH = $A1
;; The token of `ELSE`.
TOKEN_ELSE = $A2
;; The token of `TRON`.
TOKEN_TRON = $A3
;; The token of `TROFF`.
TOKEN_TROFF = $A4
;; The token of `SWAP`.
TOKEN_SWAP = $A5
;; The token of `ERASE`.
TOKEN_ERASE = $A6
;; The token of `EDIT`.
TOKEN_EDIT = $A7
;; The token of `ERROR`.
TOKEN_ERROR = $A8
;; The token of `RESUME`.
TOKEN_RESUME = $A9
;; The token of `DELETE`.
TOKEN_DELETE = $AA
;; The token of `AUTO`.
TOKEN_AUTO = $AB
;; The token of `RENUM`.
TOKEN_RENUM = $AC
;; The token of `DEFSTR`.
TOKEN_DEFSTR = $AD
;; The token of `DEFINT`.
TOKEN_DEFINT = $AE
;; The token of `DEFSNG`.
TOKEN_DEFSNG = $AF
;; The token of `DEFDBL`.
TOKEN_DEFDBL = $B0
;; The token of `LINE`.
TOKEN_LINE = $B1
;; The token of `WHILE`.
TOKEN_WHILE = $B4
;; The token of `WEND`.
TOKEN_WEND = $B5
;; The token of `CALL`.
TOKEN_CALL = $B6
;; The token of `WRITE`.
TOKEN_WRITE = $B7
;; The token of `COMMON`.
TOKEN_COMMON = $B8
;; The token of `CHAIN`.
TOKEN_CHAIN = $B9
;; The token of `OPTION`.
TOKEN_OPTION = $BA
;; The token of `RANDOMIZE`.
TOKEN_RANDOMIZE = $BB
;; The token of `SYSTEM`.
TOKEN_SYSTEM = $BD
;; The token of `OPEN`.
TOKEN_OPEN = $BF
;; The token of `FIELD`.
TOKEN_FIELD = $C0
;; The token of `GET`.
TOKEN_GET = $C1
;; The token of `PUT`.
TOKEN_PUT = $C2
;; The token of `CLOSE`.
TOKEN_CLOSE = $C3
;; The token of `LOAD`.
TOKEN_LOAD = $C4
;; The token of `MERGE`.
TOKEN_MERGE = $C5
;; The token of `FILES`.
TOKEN_FILES = $C6
;; The token of `NAME`.
TOKEN_NAME = $C7
;; The token of `KILL`.
TOKEN_KILL = $C8
;; The token of `LSET`.
TOKEN_LSET = $C9
;; The token of `RSET`.
TOKEN_RSET = $CA
;; The token of `SAVE`.
TOKEN_SAVE = $CB
;; The token of `RESET`.
TOKEN_RESET = $CC
;; The token of `TO`.
TOKEN_TO = $CE
;; The token of `THEN`.
TOKEN_THEN = $CF
;; The token of `TAB(`.
TOKEN_TAB = $D0
;; The token of `STEP`.
TOKEN_STEP = $D1
;; The token of `USR`.
TOKEN_USR = $D2
;; The token of `FN`.
TOKEN_FN = $D3
;; The token of `SPC(`.
TOKEN_SPC = $D4
;; The token of `NOT`.
TOKEN_NOT = $D5
;; The token of `ERL`.
TOKEN_ERL = $D6
;; The token of `ERR`.
TOKEN_ERR = $D7
;; The token of `STRING$`.
TOKEN_STRING = $D8
;; The token of `USING`.
TOKEN_USING = $D9
;; The token of `INSTR`.
TOKEN_INSTR = $DA
;; The token of `'`, a remark stored as `:REM'`.
TOKEN_APOSTROPHE = $DB
;; The token of `VARPTR`.
TOKEN_VARPTR = $DC
;; The token of `INKEY$`.
TOKEN_INKEY = $DD
;; The token of `>`.
TOKEN_GREATER = $EF
;; The token of `=`.
TOKEN_EQUAL = $F0
;; The token of `<`.
TOKEN_LESS = $F1
;; The token of `+`.
TOKEN_PLUS = $F2
;; The token of `-`.
TOKEN_MINUS = $F3
;; The token of `*`.
TOKEN_TIMES = $F4
;; The token of `/`.
TOKEN_DIVIDE = $F5
;; The token of `^`.
TOKEN_POWER = $F6
;; The token of `AND`.
TOKEN_AND = $F7
;; The token of `OR`.
TOKEN_OR = $F8
;; The token of `XOR`.
TOKEN_XOR = $F9
;; The token of `EQV`.
TOKEN_EQV = $FA
;; The token of `IMP`.
TOKEN_IMP = $FB
;; The token of `MOD`.
TOKEN_MOD = $FC
;; The token of `\`, integer division.
TOKEN_IDIV = $FD
;; The prefix before a function's number.
TOKEN_FUNCTION = $FF
; Function numbers, the byte after <TOKEN_FUNCTION>.

;; The function number of `LEFT$`.
FUNCTION_LEFT = $81
;; The function number of `RIGHT$`.
FUNCTION_RIGHT = $82
;; The function number of `MID$`.
FUNCTION_MID = $83
;; The function number of `SGN`.
FUNCTION_SGN = $84
;; The function number of `INT`.
FUNCTION_INT = $85
;; The function number of `ABS`.
FUNCTION_ABS = $86
;; The function number of `SQR`.
FUNCTION_SQR = $87
;; The function number of `RND`.
FUNCTION_RND = $88
;; The function number of `SIN`.
FUNCTION_SIN = $89
;; The function number of `LOG`.
FUNCTION_LOG = $8A
;; The function number of `EXP`.
FUNCTION_EXP = $8B
;; The function number of `COS`.
FUNCTION_COS = $8C
;; The function number of `TAN`.
FUNCTION_TAN = $8D
;; The function number of `ATN`.
FUNCTION_ATN = $8E
;; The function number of `FRE`.
FUNCTION_FRE = $8F
;; The function number of `INP`.
FUNCTION_INP = $90
;; The function number of `POS`.
FUNCTION_POS = $91
;; The function number of `LEN`.
FUNCTION_LEN = $92
;; The function number of `STR$`.
FUNCTION_STR = $93
;; The function number of `VAL`.
FUNCTION_VAL = $94
;; The function number of `ASC`.
FUNCTION_ASC = $95
;; The function number of `CHR$`.
FUNCTION_CHR = $96
;; The function number of `PEEK`.
FUNCTION_PEEK = $97
;; The function number of `SPACE$`.
FUNCTION_SPACE = $98
;; The function number of `OCT$`.
FUNCTION_OCT = $99
;; The function number of `HEX$`.
FUNCTION_HEX = $9A
;; The function number of `LPOS`.
FUNCTION_LPOS = $9B
;; The function number of `CINT`.
FUNCTION_CINT = $9C
;; The function number of `CSNG`.
FUNCTION_CSNG = $9D
;; The function number of `CDBL`.
FUNCTION_CDBL = $9E
;; The function number of `FIX`.
FUNCTION_FIX = $9F
;; The function number of `CVI`.
FUNCTION_CVI = $AB
;; The function number of `CVS`.
FUNCTION_CVS = $AC
;; The function number of `CVD`.
FUNCTION_CVD = $AD
;; The function number of `EOF`.
FUNCTION_EOF = $AF
;; The function number of `LOC`.
FUNCTION_LOC = $B0
;; The function number of `LOF`.
FUNCTION_LOF = $B1
;; The function number of `MKI$`.
FUNCTION_MKI = $B2
;; The function number of `MKS$`.
FUNCTION_MKS = $B3
;; The function number of `MKD$`.
FUNCTION_MKD = $B4
; Error codes. The code is in E when a routine jumps to the error entry, and `ERR` returns it. Codes from 50
; are the disk errors. GW-BASIC numbers the same messages the same way; the codes it has and MBASIC does not
; (device timeout, device fault, and the unused numbers in the gaps) are absent here.

;; `NEXT without FOR`.
;; Also: ERRNF (GWBAS)
ERROR_NEXT_WITHOUT_FOR = 1
;; `Syntax error`.
;; Also: ERRSN (GWBAS)
ERROR_SYNTAX = 2
;; `RETURN without GOSUB`.
;; Also: ERRRG (GWBAS)
ERROR_RETURN_WITHOUT_GOSUB = 3
;; `Out of DATA`.
;; Also: ERROD (GWBAS)
ERROR_OUT_OF_DATA = 4
;; `Illegal function call`.
;; Also: ERRFC (GWBAS)
ERROR_ILLEGAL_FUNCTION_CALL = 5
;; `Overflow`.
;; Also: ERROV (GWBAS)
ERROR_OVERFLOW = 6
;; `Out of memory`.
;; Also: ERROM (GWBAS)
ERROR_OUT_OF_MEMORY = 7
;; `Undefined line number`.
;; Also: ERRUS (GWBAS)
ERROR_UNDEFINED_LINE = 8
;; `Subscript out of range`.
;; Also: ERRBS (GWBAS)
ERROR_SUBSCRIPT_OUT_OF_RANGE = 9
;; `Duplicate Definition`.
;; Also: ERRDD (GWBAS)
ERROR_DUPLICATE_DEFINITION = 10
;; `Division by zero`.
;; Also: ERRDV0 (GWBAS)
ERROR_DIVISION_BY_ZERO = 11
;; `Illegal direct`.
;; Also: ERRID (GWBAS)
ERROR_ILLEGAL_DIRECT = 12
;; `Type mismatch`.
;; Also: ERRTM (GWBAS)
ERROR_TYPE_MISMATCH = 13
;; `Out of string space`.
;; Also: ERRSO (GWBAS)
ERROR_OUT_OF_STRING_SPACE = 14
;; `String too long`.
;; Also: ERRLS (GWBAS)
ERROR_STRING_TOO_LONG = 15
;; `String formula too complex`.
;; Also: ERRST (GWBAS)
ERROR_STRING_FORMULA_TOO_COMPLEX = 16
;; `Can't continue`.
;; Also: ERRCN (GWBAS)
ERROR_CANT_CONTINUE = 17
;; `Undefined user function`.
;; Also: ERRUF (GWBAS)
ERROR_UNDEFINED_USER_FUNCTION = 18
;; `No RESUME`.
;; Also: ERRNR (GWBAS)
ERROR_NO_RESUME = 19
;; `RESUME without error`.
;; Also: ERRRE (GWBAS)
ERROR_RESUME_WITHOUT_ERROR = 20
;; `Unprintable error`.
;; Also: ERRUE (GWBAS)
ERROR_UNPRINTABLE = 21
;; `Missing operand`.
;; Also: ERRMO (GWBAS)
ERROR_MISSING_OPERAND = 22
;; `Line buffer overflow`.
;; Also: ERRLBO (GWBAS)
ERROR_LINE_BUFFER_OVERFLOW = 23
;; `FOR Without NEXT`.
;; Also: ERRFN (GWBAS)
ERROR_FOR_WITHOUT_NEXT = 26
;; `WHILE without WEND`.
;; Also: ERRWH (GWBAS)
ERROR_WHILE_WITHOUT_WEND = 29
;; `WEND without WHILE`.
;; Also: ERRWE (GWBAS)
ERROR_WEND_WITHOUT_WHILE = 30
;; `FIELD overflow`.
;; Also: ERRFOV (GWBAS)
ERROR_FIELD_OVERFLOW = 50
;; `Internal error`.
;; Also: ERRIER (GWBAS)
ERROR_INTERNAL = 51
;; `Bad file number`.
;; Also: ERRBFN (GWBAS)
ERROR_BAD_FILE_NUMBER = 52
;; `File not found`.
;; Also: ERRFNF (GWBAS)
ERROR_FILE_NOT_FOUND = 53
;; `Bad file mode`.
;; Also: ERRBFM (GWBAS)
ERROR_BAD_FILE_MODE = 54
;; `File already open`.
;; Also: ERRFAO (GWBAS)
ERROR_FILE_ALREADY_OPEN = 55
;; `Disk I/O error`.
;; Also: ERRDIO (GWBAS)
ERROR_DISK_IO = 57
;; `File already exists`.
;; Also: ERRFAE (GWBAS)
ERROR_FILE_ALREADY_EXISTS = 58
;; `Disk full`.
;; Also: ERRDFL (GWBAS)
ERROR_DISK_FULL = 61
;; `Input past end`.
;; Also: ERRRPE (GWBAS)
ERROR_INPUT_PAST_END = 62
;; `Bad record number`.
;; Also: ERRBRN (GWBAS)
ERROR_BAD_RECORD_NUMBER = 63
;; `Bad file name`.
;; Also: ERRIFN (GWBAS)
ERROR_BAD_FILE_NAME = 64
;; `Direct statement in file`.
;; Also: ERRFDR (GWBAS)
ERROR_DIRECT_STATEMENT_IN_FILE = 66
;; `Too many files`.
;; Also: ERRTMF (GWBAS)
ERROR_TOO_MANY_FILES = 67
; The byte that starts a constant stored in a line. The character reader copies the constant into its
; holding bytes and returns one of these.

;; An octal constant (`&O`), stored with two bytes.
;; Also: OCTCON (GWBAS)
OCTAL_CONSTANT = $0B
;; A hexadecimal constant (`&H`), stored with two bytes.
;; Also: HEXCON (GWBAS)
HEX_CONSTANT = $0C
;; A line number `RUN` has turned into its line's address, less one, with two bytes.
;; Also: PTRCON (GWBAS)
LINE_POINTER = $0D
;; A line number, stored with two bytes.
;; Also: LINCON (GWBAS)
LINE_NUMBER = $0E
;; An integer from 10 to 255, stored with one byte.
;; Also: IN2CON (GWBAS)
SHORT_INTEGER = $0F
;; What the character reader returns at a constant's end, to step past it.
;; Also: CONCN2 (GWBAS)
CONSTANT_SCANNED = $10
;; The integers 0 to 9 are this value through this value plus 9, with no extra bytes.
;; Also: ONECON (GWBAS)
SMALL_INTEGER = $11
;; An integer, stored with two bytes.
;; Also: INTCON (GWBAS)
INTEGER_CONSTANT = $1C
;; A single-precision constant, stored with four bytes.
;; Also: SNGCON (GWBAS)
SINGLE_CONSTANT = $1D
;; What the character reader returns for a constant it has already read.
;; Also: CONCON (GWBAS)
CONSTANT_REREAD = $1E
;; A double-precision constant, stored with eight bytes.
;; Also: DBLCON (GWBAS)
DOUBLE_CONSTANT = $1F
