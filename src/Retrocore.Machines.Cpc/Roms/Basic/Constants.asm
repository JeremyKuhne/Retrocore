; retrocore: style=strict

;; The constants that BASIC's modules share.

; Sizes and limits.

;; The machine stack is below here, the end of the RAM that a program can have.
STACK_TOP = $C000
;; The bytes of <Memory::Stack>, for expressions, loops and subroutines.
STACK_SIZE = 512
;; The bytes for the tokens of a line that was typed, below the program.
TOKENS_SIZE = $12F
;; The bytes of the buffer of each file.
BUFFER_SIZE = 2048
;; The streams.
STREAMS = 10
;; The streams that are windows on the screen.
WINDOWS = 8
;; The stream for the printer.
PRINTER = 8
;; The stream for the file.
FILE = 9
;; The timers of AFTER and EVERY.
TIMERS = 4
;; The bytes of the firmware's event block.
EVENT_BLOCK_SIZE = 7
;; The bytes of a timer's part before its event block.
TICKER_BLOCK_SIZE = 6
;; The bytes of the block of a sound queue: an event block and an <EventReturn>.
SOUND_BLOCK_SIZE = EVENT_BLOCK_SIZE+EventReturn::SIZE
;; The bytes of the block of a timer.
TIMER_BLOCK_SIZE = TICKER_BLOCK_SIZE+SOUND_BLOCK_SIZE
;; The most parameters of CALL and of a command after `|`.
MOST_PARAMETERS = 32
;; The most characters of a variable's name. A longer one is a syntax error.
MOST_IN_NAME = 40
;; The letters of the alphabet.
LETTERS = 26
;; The rows of a character's matrix.
ROWS = 8
;; The keys, with those of the joysticks.
KEYS = 80
;; One more than the highest number of an envelope.
ENVELOPES = 16
;; The most sections of an envelope.
SECTIONS = 5
;; One more than the highest volume of a sound.
VOLUMES = 16
;; The functions in <Functions::Table>.
FUNCTIONS = 45
;; The place in <Functions::Table> of the first function that has one argument.
FIRST_OF_ONE = 15

;; The hooks of <Hooks> in BASIC 1.0.
HOOKS = 9

; Variables and expressions.

;; The bit in the type's byte of a DEF FN, which a variable's doesn't have. BASIC never tests it.
FUNCTION_BIT = $40

;; The priority of the comparisons. The other operators have theirs in <Expressions::Operators>.
COMPARISON_PRIORITY = 10

; What the settings are at the start, and values with a meaning.

;; WIDTH's number for the printer at the start.
DEFAULT_WIDTH = 132
;; The width that is no limit.
NO_LIMIT = 255
;; ZONE's number at the start.
DEFAULT_ZONE = 13
;; The volume of a SOUND without one.
DEFAULT_VOLUME = 12
;; SPEED WRITE 1: 2000 bits in a second, by the microseconds for half a zero bit.
TAPE_FAST = 167
;; The lowest place for the matrices of a program's characters: the firmware reads them while the lower ROM is on.
LEAST_FOR_CHARACTERS = $4000

; Characters and keys.

;; The pound sign.
POUND = $A3
;; The escape key.
KEY_ESCAPE = $FC
;; What the firmware puts between the keys when ESC is pressed.
BREAK_MARK = $EF

; What the firmware knows by numbers.

;; An upper ROM that a program can start in.
ROM_FOREGROUND = 0
;; An upper ROM on the computer's own board.
ROM_ON_BOARD = $80
;; No ROM: a routine in the RAM, with both ROMs off.
ROM_NONE = $FF
;; The ROMs for the event routines: the upper one, with the lower one off.
EVENT_ROM = $FD
;; The bit in `Text::GetFlags`'s result that is set while the cursor is off for the system.
CURSOR_OFF_BIT = 1
;; The number of the error of a file that isn't open.
NOT_OPEN = $0E
;; The type of a file of text.
TEXT_FILE = $16
;; The type of a file with a program's tokens.
FILE_TOKENS = 0
;; The bit in a file's type for a protected program.
FILE_PROTECTED = 1
;; The type of a file with a part of the memory.
FILE_BINARY = 2

; The bits of <Events::Flags>.

.scope EventFlag

;; The subroutine's RETURN will tell the firmware that the event is done.
NOT_DONE = $80
;; No other event is looked for now.
STOP = $40
;; ESC has stopped the program.
BREAK = 1
;; The program goes on in a subroutine for the event.
GO_TO_ROUTINE = 2
;; ESC gets its event back, as another key ended the pause.
ESCAPE_AGAIN = 4

.endscope

; The bits of <Buffers::Flags>.

;; The input file uses its buffer.
USES_INPUT = 1
;; The output file uses its buffer.
USES_OUTPUT = 2
;; The buffers are there.
IS_ALLOCATED = 4

; The states of <Tokenizer::State>.

;; Digits are the number of a line.
LINE_NUMBERS = 1
;; Digits belong to a name.
NOT_NUMBERS = $FF

;; The types of values, which are the bytes that a value takes in a variable too.
.scope Type

;; A number from -32768 to 32767, with the low byte first.
INTEGER = 2
;; A string: its length, and its address.
STRING = 3
;; A real number: four bytes from the lowest, and the exponent.
REAL = 5

.endscope

; The frames of <Memory::Stack>. The last byte of each is its size.

;; The frame of a FOR with an integer variable.
.scope ForInteger

;; The address of the variable's value.
VARIABLE = 0
;; The end value.
LAST = 2
;; The step.
STEP = 4
;; The step's sign: 1, 0 or -1.
STEP_SIGN = 6
;; The text after the FOR.
BODY = 7
;; Its line.
BODY_LINE = 9
;; What follows the variable of the NEXT.
AFTER_NEXT = 11
;; <Loops::NextText>, by which the loop is found.
NEXT_TEXT = 13
;; The bytes of the frame.
SIZE = 16

.endscope

;; The frame of a FOR with a real variable. It is a <ForInteger> with longer numbers.
.scope ForReal

;; The address of the variable's value.
VARIABLE = 0
;; The end value.
LAST = 2
;; The step.
STEP = 7
;; The step's sign: 1, 0 or -1.
STEP_SIGN = 12
;; The text after the FOR.
BODY = 13
;; Its line.
BODY_LINE = 15
;; What follows the variable of the NEXT.
AFTER_NEXT = 17
;; <Loops::NextText>, by which the loop is found.
NEXT_TEXT = 19
;; The bytes of the frame.
SIZE = 22

.endscope

;; The frame of a WHILE.
.scope While

;; WHILE's line.
LINE = 0
;; What follows WEND, by which the loop is found.
AFTER_WEND = 2
;; The text of the condition.
CONDITION = 4
;; The bytes of the frame.
SIZE = 7

.endscope

;; The frame of a GOSUB, or of an event's subroutine.
.scope Return

;; The <ReturnKind>.
KIND = 0
;; Where RETURN goes on, or the <EventReturn>.
PLACE = 1
;; Its line.
LINE = 3
;; The bytes of the frame.
SIZE = 6

.endscope

;; What RETURN comes back from.
.scope ReturnKind

;; A GOSUB.
GOSUB = 0
;; The subroutine of a sound queue or a timer.
EVENT = 1
;; The subroutine of ON BREAK.
BREAK = 2

.endscope

;; What follows the event block of a sound queue or a timer.
.scope EventReturn

;; The priority of the event that ran before.
PRIORITY = 0
;; Where the program was.
STATEMENT = 1
;; The line of the subroutine.
ROUTINE = 3
;; The bytes.
SIZE = 5

.endscope

;; The call of an FN, while its parameters are in use.
.scope FunctionCall

;; The bytes.
SIZE = 6

.endscope

;; The codes in a program that aren't characters. A name's code and the codes of numbers but the digits have something
;; after them.
.scope Code

;; A name with `%`: the place of its value and the name follow.
INTEGER_NAME = $02
;; A name with `$`.
STRING_NAME = $03
;; A name with `!`.
REAL_NAME = $04
;; A name without a suffix of an integer, by DEFINT.
INTEGER_NAME_WITHOUT_SUFFIX = $0B
;; A name without a suffix of a string, by DEFSTR.
STRING_NAME_WITHOUT_SUFFIX = $0C
;; A name without a suffix that is new, or of a real number.
NAME = $0D
;; The number 0. The codes after it are the numbers to 9.
ZERO = $0E
;; A code that BASIC never makes. LIST shows it as 10, but an expression takes the two bytes after it as a number.
TEN = $18
;; A decimal number in a byte.
BYTE = $19
;; A decimal number in two bytes.
WORD = $1A
;; A number after `&X` in two bytes.
BINARY = $1B
;; A number after `&` in two bytes.
HEXADECIMAL = $1C
;; The address of the byte before a line, in place of its number.
LINE_ADDRESS = $1D
;; The number of a line.
LINE_NUMBER = $1E
;; A real number in five bytes.
REAL = $1F

.endscope

;; The bits of a number's format, from USING.
.scope Format

;; The number doesn't fit.
TOO_LONG = $01
;; The number of <TOO_LONG>'s bit.
TOO_LONG_BIT = 0
;; Commas between the thousands.
COMMAS = $02
;; The number of <COMMAS>'s bit.
COMMAS_BIT = 1
;; The currency's sign before the number.
CURRENCY = $04
;; The number of <CURRENCY>'s bit.
CURRENCY_BIT = 2
;; A sign for a positive number too.
SIGN = $08
;; The number of <SIGN>'s bit.
SIGN_BIT = 3
;; The sign after the number.
SIGN_AFTER = $10
;; The number of <SIGN_AFTER>'s bit.
SIGN_AFTER_BIT = 4
;; Asterisks in place of the spaces before the number.
ASTERISKS = $20
;; The number of <ASTERISKS>'s bit.
ASTERISKS_BIT = 5
;; An exponent.
EXPONENT = $40
;; The number of <EXPONENT>'s bit.
EXPONENT_BIT = 6
;; The format comes from USING, DEC$ or ROUND's places.
FIXED = $80

.endscope

;; The tokens of statements, operators and the words that belong to statements. In a program each has one byte.
.scope Token

;; The colon between statements.
END_OF_STATEMENT = $01
;; `AFTER`.
AFTER = $80
;; `AUTO`.
AUTO = $81
;; `BORDER`.
BORDER = $82
;; `CALL`.
CALL = $83
;; `CAT`.
CAT = $84
;; `CHAIN`.
CHAIN = $85
;; `CLEAR`.
CLEAR = $86
;; `CLG`.
CLG = $87
;; `CLOSEIN`.
CLOSEIN = $88
;; `CLOSEOUT`.
CLOSEOUT = $89
;; `CLS`.
CLS = $8A
;; `CONT`.
CONT = $8B
;; `DATA`.
DATA = $8C
;; `DEF`.
DEF = $8D
;; `DEFINT`.
DEFINT = $8E
;; `DEFREAL`.
DEFREAL = $8F
;; `DEFSTR`.
DEFSTR = $90
;; `DEG`.
DEG = $91
;; `DELETE`.
DELETE = $92
;; `DIM`.
DIM = $93
;; `DRAW`.
DRAW = $94
;; `DRAWR`.
DRAWR = $95
;; `EDIT`.
EDIT = $96
;; `ELSE`.
ELSE = $97
;; `END`.
END = $98
;; `ENT`.
ENT = $99
;; `ENV`.
ENV = $9A
;; `ERASE`.
ERASE = $9B
;; `ERROR`.
ERROR = $9C
;; `EVERY`.
EVERY = $9D
;; `FOR`.
FOR = $9E
;; `GO SUB`.
GO_SUB = $9F
;; `GO TO`.
GO_TO = $A0
;; `IF`.
IF = $A1
;; `INK`.
INK = $A2
;; `INPUT`.
INPUT = $A3
;; `KEY`.
KEY = $A4
;; `LET`.
LET = $A5
;; `LINE`.
LINE = $A6
;; `LIST`.
LIST = $A7
;; `LOAD`.
LOAD = $A8
;; `LOCATE`.
LOCATE = $A9
;; `MEMORY`.
MEMORY = $AA
;; `MERGE`.
MERGE = $AB
;; `MID$`.
MID = $AC
;; `MODE`.
MODE = $AD
;; `MOVE`.
MOVE = $AE
;; `MOVER`.
MOVER = $AF
;; `NEXT`.
NEXT = $B0
;; `NEW`.
NEW = $B1
;; `ON`.
ON = $B2
;; `ON BREAK`.
ON_BREAK = $B3
;; `ON ERROR GO TO 0`.
ON_ERROR_GO_TO_0 = $B4
;; `ON SQ`.
ON_SQ = $B5
;; `OPENIN`.
OPENIN = $B6
;; `OPENOUT`.
OPENOUT = $B7
;; `ORIGIN`.
ORIGIN = $B8
;; `OUT`.
OUT = $B9
;; `PAPER`.
PAPER = $BA
;; `PEN`.
PEN = $BB
;; `PLOT`.
PLOT = $BC
;; `PLOTR`.
PLOTR = $BD
;; `POKE`.
POKE = $BE
;; `PRINT`.
PRINT = $BF
;; `'`, a `REM` without a colon before it.
APOSTROPHE = $C0
;; `RAD`.
RAD = $C1
;; `RANDOMIZE`.
RANDOMIZE = $C2
;; `READ`.
READ = $C3
;; `RELEASE`.
RELEASE = $C4
;; `REM`.
REM = $C5
;; `RENUM`.
RENUM = $C6
;; `RESTORE`.
RESTORE = $C7
;; `RESUME`.
RESUME = $C8
;; `RETURN`.
RETURN = $C9
;; `RUN`.
RUN = $CA
;; `SAVE`.
SAVE = $CB
;; `SOUND`.
SOUND = $CC
;; `SPEED`.
SPEED = $CD
;; `STOP`.
STOP = $CE
;; `SYMBOL`.
SYMBOL = $CF
;; `TAG`.
TAG = $D0
;; `TAGOFF`.
TAGOFF = $D1
;; `TROFF`.
TROFF = $D2
;; `TRON`.
TRON = $D3
;; `WAIT`.
WAIT = $D4
;; `WEND`.
WEND = $D5
;; `WHILE`.
WHILE = $D6
;; `WIDTH`.
WIDTH = $D7
;; `WINDOW`.
WINDOW = $D8
;; `WRITE`.
WRITE = $D9
;; `ZONE`.
ZONE = $DA
;; `DI`.
DI = $DB
;; `EI`.
EI = $DC
;; `FILL`, from BASIC 1.1 on.
FILL = $DD
;; `GRAPHICS`, from BASIC 1.1 on.
GRAPHICS = $DE
;; `MASK`, from BASIC 1.1 on.
MASK = $DF
;; `FRAME`, from BASIC 1.1 on.
FRAME = $E0
;; `CURSOR`, from BASIC 1.1 on.
CURSOR = $E1
;; `ERL`.
ERL = $E3
;; `FN`.
FN = $E4
;; `SPC`.
SPC = $E5
;; `STEP`.
STEP = $E6
;; `SWAP`.
SWAP = $E7
;; `TAB`.
TAB = $EA
;; `THEN`.
THEN = $EB
;; `TO`.
TO = $EC
;; `USING`.
USING = $ED
;; `>`.
GREATER = $EE
;; `=`.
EQUAL = $EF
;; `>=`.
GREATER_OR_EQUAL = $F0
;; `<`.
LESS = $F1
;; `<>`.
NOT_EQUAL = $F2
;; `<=`.
LESS_OR_EQUAL = $F3
;; `+`.
PLUS = $F4
;; `-`.
MINUS = $F5
;; `*`.
TIMES = $F6
;; `/`.
DIVIDE = $F7
;; `^`.
POWER = $F8
;; `\`.
INTEGER_DIVIDE = $F9
;; `AND`.
AND = $FA
;; `MOD`.
MOD = $FB
;; `OR`.
OR = $FC
;; `XOR`.
XOR = $FD
;; `NOT`.
NOT = $FE
;; A function: its <Function> code follows.
FUNCTION = $FF

.endscope

;; The codes of the functions, after <Token::FUNCTION>. The ones up to <Function::VAL> have one argument, the ones from
;; <Function::EOF> to <Function::DERR> have none, but RND an optional one, and the ones from <Function::BIN> on read
;; their arguments themselves.
.scope Function

;; `ABS`.
ABS = $00
;; `ASC`.
ASC = $01
;; `ATN`.
ATN = $02
;; `CHR$`.
CHR = $03
;; `CINT`.
CINT = $04
;; `COS`.
COS = $05
;; `CREAL`.
CREAL = $06
;; `EXP`.
EXP = $07
;; `FIX`.
FIX = $08
;; `FRE`.
FRE = $09
;; `INKEY`.
INKEY = $0A
;; `INP`.
INP = $0B
;; `INT`.
INT = $0C
;; `JOY`.
JOY = $0D
;; `LEN`.
LEN = $0E
;; `LOG`.
LOG = $0F
;; `LOG10`.
LOG10 = $10
;; `LOWER$`.
LOWER = $11
;; `PEEK`.
PEEK = $12
;; `REMAIN`.
REMAIN = $13
;; `SGN`.
SGN = $14
;; `SIN`.
SIN = $15
;; `SPACE$`.
SPACE = $16
;; `SQ`.
SQ = $17
;; `SQR`.
SQR = $18
;; `STR$`.
STR = $19
;; `TAN`.
TAN = $1A
;; `UNT`.
UNT = $1B
;; `UPPER$`.
UPPER = $1C
;; `VAL`.
VAL = $1D
;; `EOF`.
EOF = $40
;; `ERR`.
ERR = $41
;; `HIMEM`.
HIMEM = $42
;; `INKEY$`.
INKEY_CHARACTER = $43
;; `PI`.
PI = $44
;; `RND`.
RND = $45
;; `TIME`.
TIME = $46
;; `XPOS`.
XPOS = $47
;; `YPOS`.
YPOS = $48
;; `DERR`, from BASIC 1.1 on.
DERR = $49
;; `BIN$`.
BIN = $71
;; `DEC$`.
DEC = $72
;; `HEX$`.
HEX = $73
;; `INSTR`.
INSTR = $74
;; `LEFT$`.
LEFT = $75
;; `MAX`.
MAX = $76
;; `MIN`.
MIN = $77
;; `POS`.
POS = $78
;; `RIGHT$`.
RIGHT = $79
;; `ROUND`.
ROUND = $7A
;; `STRING$`.
STRING = $7B
;; `TEST`.
TEST = $7C
;; `TESTR`.
TESTR = $7D
;; `COPYCHR$`, from BASIC 1.1 on.
COPYCHR = $7E
;; `VPOS`.
VPOS = $7F

.endscope

;; The numbers of the errors, which ERR gives, with their messages.
.scope Error

;; `Unexpected NEXT`.
UNEXPECTED_NEXT = 1
;; `Syntax error`.
SYNTAX = 2
;; `Unexpected RETURN`.
UNEXPECTED_RETURN = 3
;; `DATA exhausted`.
DATA_EXHAUSTED = 4
;; `Improper argument`.
IMPROPER_ARGUMENT = 5
;; `Overflow`.
OVERFLOW = 6
;; `Memory full`.
MEMORY_FULL = 7
;; `Line does not exist`.
NO_SUCH_LINE = 8
;; `Subscript out of range`.
SUBSCRIPT_OUT_OF_RANGE = 9
;; `Array already dimensioned`.
ARRAY_ALREADY_DIMENSIONED = 10
;; `Division by zero`.
DIVISION_BY_ZERO = 11
;; `Invalid direct command`.
INVALID_DIRECT_COMMAND = 12
;; `Type mismatch`.
TYPE_MISMATCH = 13
;; `String space full`.
STRING_SPACE_FULL = 14
;; `String too long`.
STRING_TOO_LONG = 15
;; `String expression too complex`.
STRING_TOO_COMPLEX = 16
;; `Cannot CONTinue`.
CANNOT_CONTINUE = 17
;; `Unknown user function`.
UNKNOWN_USER_FUNCTION = 18
;; `RESUME missing`.
RESUME_MISSING = 19
;; `Unexpected RESUME`.
UNEXPECTED_RESUME = 20
;; `Direct command found`.
DIRECT_COMMAND_FOUND = 21
;; `Operand missing`.
OPERAND_MISSING = 22
;; `Line too long`.
LINE_TOO_LONG = 23
;; `EOF met`.
END_OF_FILE_MET = 24
;; `File type error`.
WRONG_FILE_TYPE = 25
;; `NEXT missing`.
NEXT_MISSING = 26
;; `File already open`.
FILE_ALREADY_OPEN = 27
;; `Unknown command`.
UNKNOWN_COMMAND = 28
;; `WEND missing`.
WEND_MISSING = 29
;; `Unexpected WEND`.
UNEXPECTED_WEND = 30
;; `File not open`.
FILE_NOT_OPEN = 31
;; `Broken in`.
BROKEN_IN = 32

.endscope
