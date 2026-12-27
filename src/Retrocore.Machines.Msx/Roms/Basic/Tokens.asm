; retrocore: style=strict
;; MSX BASIC's tokens, function numbers, error codes and the bytes that introduce a constant in a program line.

; Tokens. A reserved word in a program line is one byte, by its place in StatementTable and then in the order below.
; A function is TOKEN_FUNCTION and its number.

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
;; The token of `WAIT`.
TOKEN_WAIT = $96
;; The token of `DEF`.
TOKEN_DEF = $97
;; The token of `POKE`.
TOKEN_POKE = $98
;; The token of `CONT`.
TOKEN_CONT = $99
;; The token of `CSAVE`.
TOKEN_CSAVE = $9A
;; The token of `CLOAD`.
TOKEN_CLOAD = $9B
;; The token of `OUT`.
TOKEN_OUT = $9C
;; The token of `LPRINT`.
TOKEN_LPRINT = $9D
;; The token of `LLIST`.
TOKEN_LLIST = $9E
;; The token of `CLS`.
TOKEN_CLS = $9F
;; The token of `WIDTH`.
TOKEN_WIDTH = $A0
;; The token of `ELSE`.
TOKEN_ELSE = $A1
;; The token of `TRON`.
TOKEN_TRON = $A2
;; The token of `TROFF`.
TOKEN_TROFF = $A3
;; The token of `SWAP`.
TOKEN_SWAP = $A4
;; The token of `ERASE`.
TOKEN_ERASE = $A5
;; The token of `ERROR`.
TOKEN_ERROR = $A6
;; The token of `RESUME`.
TOKEN_RESUME = $A7
;; The token of `DELETE`.
TOKEN_DELETE = $A8
;; The token of `AUTO`.
TOKEN_AUTO = $A9
;; The token of `RENUM`.
TOKEN_RENUM = $AA
;; The token of `DEFSTR`.
TOKEN_DEFSTR = $AB
;; The token of `DEFINT`.
TOKEN_DEFINT = $AC
;; The token of `DEFSNG`.
TOKEN_DEFSNG = $AD
;; The token of `DEFDBL`.
TOKEN_DEFDBL = $AE
;; The token of `LINE`.
TOKEN_LINE = $AF
;; The token of `OPEN`.
TOKEN_OPEN = $B0
;; The token of `FIELD`.
TOKEN_FIELD = $B1
;; The token of `GET`.
TOKEN_GET = $B2
;; The token of `PUT`.
TOKEN_PUT = $B3
;; The token of `CLOSE`.
TOKEN_CLOSE = $B4
;; The token of `LOAD`.
TOKEN_LOAD = $B5
;; The token of `MERGE`.
TOKEN_MERGE = $B6
;; The token of `FILES`.
TOKEN_FILES = $B7
;; The token of `LSET`.
TOKEN_LSET = $B8
;; The token of `RSET`.
TOKEN_RSET = $B9
;; The token of `SAVE`.
TOKEN_SAVE = $BA
;; The token of `LFILES`.
TOKEN_LFILES = $BB
;; The token of `CIRCLE`.
TOKEN_CIRCLE = $BC
;; The token of `COLOR`.
TOKEN_COLOR = $BD
;; The token of `DRAW`.
TOKEN_DRAW = $BE
;; The token of `PAINT`.
TOKEN_PAINT = $BF
;; The token of `BEEP`.
TOKEN_BEEP = $C0
;; The token of `PLAY`.
TOKEN_PLAY = $C1
;; The token of `PSET`.
TOKEN_PSET = $C2
;; The token of `PRESET`.
TOKEN_PRESET = $C3
;; The token of `SOUND`.
TOKEN_SOUND = $C4
;; The token of `SCREEN`.
TOKEN_SCREEN = $C5
;; The token of `VPOKE`.
TOKEN_VPOKE = $C6
;; The token of `SPRITE`.
TOKEN_SPRITE = $C7
;; The token of `VDP`.
TOKEN_VDP = $C8
;; The token of `BASE`.
TOKEN_BASE = $C9
;; The token of `CALL`.
TOKEN_CALL = $CA
;; The token of `TIME`.
TOKEN_TIME = $CB
;; The token of `KEY`.
TOKEN_KEY = $CC
;; The token of `MAX`.
TOKEN_MAX = $CD
;; The token of `MOTOR`.
TOKEN_MOTOR = $CE
;; The token of `BLOAD`.
TOKEN_BLOAD = $CF
;; The token of `BSAVE`.
TOKEN_BSAVE = $D0
;; The token of `DSKO$`.
TOKEN_DSKO = $D1
;; The token of `SET`.
TOKEN_SET = $D2
;; The token of `NAME`.
TOKEN_NAME = $D3
;; The token of `KILL`.
TOKEN_KILL = $D4
;; The token of `IPL`.
TOKEN_IPL = $D5
;; The token of `COPY`.
TOKEN_COPY = $D6
;; The token of `CMD`.
TOKEN_CMD = $D7
;; The token of `LOCATE`.
TOKEN_LOCATE = $D8
;; The token of `TO`.
TOKEN_TO = $D9
;; The token of `THEN`.
TOKEN_THEN = $DA
;; The token of `TAB(`.
TOKEN_TAB = $DB
;; The token of `STEP`.
TOKEN_STEP = $DC
;; The token of `USR`.
TOKEN_USR = $DD
;; The token of `FN`.
TOKEN_FN = $DE
;; The token of `SPC(`.
TOKEN_SPC = $DF
;; The token of `NOT`.
TOKEN_NOT = $E0
;; The token of `ERL`.
TOKEN_ERL = $E1
;; The token of `ERR`.
TOKEN_ERR = $E2
;; The token of `STRING$`.
TOKEN_STRING = $E3
;; The token of `USING`.
TOKEN_USING = $E4
;; The token of `INSTR`.
TOKEN_INSTR = $E5
;; The token of the apostrophe that starts a remark.
TOKEN_APOSTROPHE = $E6
;; The token of `VARPTR`.
TOKEN_VARPTR = $E7
;; The token of `CSRLIN`.
TOKEN_CSRLIN = $E8
;; The token of `ATTR$`.
TOKEN_ATTR = $E9
;; The token of `DSKI$`.
TOKEN_DSKI = $EA
;; The token of `OFF`.
TOKEN_OFF = $EB
;; The token of `INKEY$`.
TOKEN_INKEY = $EC
;; The token of `POINT`.
TOKEN_POINT = $ED
;; The token of `>`.
TOKEN_GREATER = $EE
;; The token of `=`.
TOKEN_EQUAL = $EF
;; The token of `<`.
TOKEN_LESS = $F0
;; The token of `+`.
TOKEN_PLUS = $F1
;; The token of `-`.
TOKEN_MINUS = $F2
;; The token of `*`.
TOKEN_TIMES = $F3
;; The token of `/`.
TOKEN_DIVIDE = $F4
;; The token of `^`.
TOKEN_POWER = $F5
;; The token of `AND`.
TOKEN_AND = $F6
;; The token of `OR`.
TOKEN_OR = $F7
;; The token of `XOR`.
TOKEN_XOR = $F8
;; The token of `EQV`.
TOKEN_EQV = $F9
;; The token of `IMP`.
TOKEN_IMP = $FA
;; The token of `MOD`.
TOKEN_MOD = $FB
;; The token of `\`.
TOKEN_IDIV = $FC

;; Introduces a function: its FUNCTION_ number follows.
TOKEN_FUNCTION = $FF

; Function numbers, the byte after TOKEN_FUNCTION.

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
;; The function number of `VPEEK`.
FUNCTION_VPEEK = $98
;; The function number of `SPACE$`.
FUNCTION_SPACE = $99
;; The function number of `OCT$`.
FUNCTION_OCT = $9A
;; The function number of `HEX$`.
FUNCTION_HEX = $9B
;; The function number of `LPOS`.
FUNCTION_LPOS = $9C
;; The function number of `BIN$`.
FUNCTION_BIN = $9D
;; The function number of `CINT`.
FUNCTION_CINT = $9E
;; The function number of `CSNG`.
FUNCTION_CSNG = $9F
;; The function number of `CDBL`.
FUNCTION_CDBL = $A0
;; The function number of `FIX`.
FUNCTION_FIX = $A1
;; The function number of `STICK`.
FUNCTION_STICK = $A2
;; The function number of `STRIG`.
FUNCTION_STRIG = $A3
;; The function number of `PDL`.
FUNCTION_PDL = $A4
;; The function number of `PAD`.
FUNCTION_PAD = $A5
;; The function number of `DSKF`.
FUNCTION_DSKF = $A6
;; The function number of `FPOS`.
FUNCTION_FPOS = $A7
;; The function number of `CVI`.
FUNCTION_CVI = $A8
;; The function number of `CVS`.
FUNCTION_CVS = $A9
;; The function number of `CVD`.
FUNCTION_CVD = $AA
;; The function number of `EOF`.
FUNCTION_EOF = $AB
;; The function number of `LOC`.
FUNCTION_LOC = $AC
;; The function number of `LOF`.
FUNCTION_LOF = $AD
;; The function number of `MKI$`.
FUNCTION_MKI = $AE
;; The function number of `MKS$`.
FUNCTION_MKS = $AF
;; The function number of `MKD$`.
FUNCTION_MKD = $B0

; Error codes: the code is in E at ReportError, and `ERR` gives it.

;; NEXT without FOR.
ERROR_NEXT_WITHOUT_FOR = 1
;; Syntax error.
ERROR_SYNTAX = 2
;; RETURN without GOSUB.
ERROR_RETURN_WITHOUT_GOSUB = 3
;; Out of DATA.
ERROR_OUT_OF_DATA = 4
;; Illegal function call.
ERROR_ILLEGAL_FUNCTION_CALL = 5
;; Overflow.
ERROR_OVERFLOW = 6
;; Out of memory.
ERROR_OUT_OF_MEMORY = 7
;; Undefined line number.
ERROR_UNDEFINED_LINE = 8
;; Subscript out of range.
ERROR_SUBSCRIPT_OUT_OF_RANGE = 9
;; Redimensioned array.
ERROR_REDIMENSIONED_ARRAY = 10
;; Division by zero.
ERROR_DIVISION_BY_ZERO = 11
;; Illegal direct.
ERROR_ILLEGAL_DIRECT = 12
;; Type mismatch.
ERROR_TYPE_MISMATCH = 13
;; Out of string space.
ERROR_OUT_OF_STRING_SPACE = 14
;; String too long.
ERROR_STRING_TOO_LONG = 15
;; String formula too complex.
ERROR_STRING_FORMULA_TOO_COMPLEX = 16
;; Can't CONTINUE.
ERROR_CANT_CONTINUE = 17
;; Undefined user function.
ERROR_UNDEFINED_USER_FUNCTION = 18
;; Device I/O error.
ERROR_DEVICE_IO = 19
;; Verify error.
ERROR_VERIFY = 20
;; No RESUME.
ERROR_NO_RESUME = 21
;; RESUME without error.
ERROR_RESUME_WITHOUT_ERROR = 22
;; Unprintable error.
ERROR_UNPRINTABLE = 23
;; Missing operand.
ERROR_MISSING_OPERAND = 24
;; Line buffer overflow.
ERROR_LINE_BUFFER_OVERFLOW = 25
;; FIELD overflow.
ERROR_FIELD_OVERFLOW = 50
;; Internal error.
ERROR_INTERNAL = 51
;; Bad file number.
ERROR_BAD_FILE_NUMBER = 52
;; File not found.
ERROR_FILE_NOT_FOUND = 53
;; File already open.
ERROR_FILE_ALREADY_OPEN = 54
;; Input past end.
ERROR_INPUT_PAST_END = 55
;; Bad file name.
ERROR_BAD_FILE_NAME = 56
;; Direct statement in file.
ERROR_DIRECT_STATEMENT_IN_FILE = 57
;; Sequential I/O only.
ERROR_SEQUENTIAL_ONLY = 58
;; File not OPEN.
ERROR_FILE_NOT_OPEN = 59

; The byte that starts a constant stored in a line.

;; An octal constant, `&O`: two bytes follow.
OCTAL_CONSTANT = $0B
;; A hexadecimal constant, `&H`: two bytes follow.
HEX_CONSTANT = $0C
;; A line's address less one, which a line number becomes when the jump to it runs.
LINE_POINTER = $0D
;; A line number: two bytes follow.
LINE_NUMBER = $0E
;; An integer from 10 to 255: one byte follows.
SHORT_INTEGER = $0F
;; Not in a line: it follows <CONSTANT_REREAD>, and sends <Msx:GetNextCharacter> on to the text after the constant.
CONSTANT_SCANNED = $10
;; 0; 1 to 9 are the bytes after it.
SMALL_INTEGER = $11
;; An integer: two bytes follow.
INTEGER_CONSTANT = $1C
;; A single-precision number: four bytes follow.
SINGLE_CONSTANT = $1D
;; Not in a line: the text pointer stays at it for a constant that <Msx:GetNextCharacter> has read, to give it again.
CONSTANT_REREAD = $1E
;; A double-precision number: eight bytes follow.
DOUBLE_CONSTANT = $1F
