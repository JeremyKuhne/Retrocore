; retrocore: style=strict

;; The constants that the ROM's modules share.

; Ports.

;; The ULA: the keyboard's half rows, which the address's high byte chooses, and the tape's signal in <TAPE_INPUT> when
;; read; the border, the tape and the speaker when written.
UlaPort = $FE
;; The ZX Printer.
PrinterPort = $FB
;; The tape's signal in <UlaPort>.
TAPE_INPUT = $40
;; The bit of <UlaPort> for the tape: 0 is the active level.
TAPE_OUTPUT = $08
;; The bit of <UlaPort> for the speaker.
SPEAKER = $10
;; Stops the printer's motor.
PRINTER_STOP = $04
;; Slows the printer's motor, for a character's last lines.
PRINTER_SLOW = $02

; Memory.

;; The last address, from which the start looks for the end of RAM.
TOP_OF_MEMORY = $FFFF
;; The screen's dots: three parts of 8 lines, each in 8 rows of 256 bytes.
Screen = $4000
;; The bytes of the dots and the colors.
SCREEN_SIZE = $1B00
;; The bytes of a third of the screen.
PART_SIZE = $0800
;; The colors of the screen's 24 lines of 32 characters: the ink in bits 0 to 2, the paper in bits 3 to 5, <BRIGHT_BIT>
;; and <FLASH_BIT>.
Colors = $5800
;; A line for the printer, as 8 rows of 32 bytes.
PrinterBuffer = $5B00

; The screen.

;; The characters in a line.
COLUMNS = 32
;; The first column, as <PrintColumn> counts them: down to 2 for the last, and 1 when the line is full.
COLUMN_0 = 33
;; The first line, as the byte after <PrintColumn> counts them: down to 1 for the last.
LINE_0 = 24
;; The ink in a color byte.
INK_BITS = %111
;; The paper in a color byte.
PAPER_BITS = %111000
;; The border's color in <UlaPort>.
BORDER_COLORS = %111
;; The brightness in a color byte.
BRIGHT_BIT = $40
;; The flashing in a color byte.
FLASH_BIT = $80
;; The color blue.
BLUE = 1
;; The color red.
RED = 2
;; The color green.
GREEN = 4
;; The color cyan.
CYAN = 5
;; The color yellow.
YELLOW = 6
;; The color white.
WHITE = 7
;; The first of the 16 characters made of quarters.
FIRST_BLOCK = $80
;; The first of the 21 characters whose shapes are at <UserGraphics>.
FIRST_USER_GRAPHIC = $90

; The keyboard.

;; The keys in a byte from <UlaPort>, 0 for one that is down.
KEYS_IN_ROW = %11111
;; The address's high byte for the row with SPACE, SYMBOL SHIFT, M, N and B, from bit 0 on.
SPACE_ROW = $7F
;; The address's high byte for the row with CAPS SHIFT, Z, X, C and V, from bit 0 on.
CAPS_SHIFT_ROW = $FE
;; CAPS SHIFT's number.
CAPS_SHIFT_KEY = $27
;; SYMBOL SHIFT's number.
SYMBOL_SHIFT_KEY = $18
;; The interrupts until a key that is up frees its slot.
KEY_UP_TIME = 5

;; What <KeySlots> has for a key that is down.
.struct KeySlot
    KEY .byte       ;; the key's character in `KeyCharacters`, or $FF for a free slot
    UP_TIME .byte   ;; the interrupts until the slot is free, from <KEY_UP_TIME>
    REPEAT .byte    ;; the interrupts until the key repeats
    CODE .byte      ;; the character
.endstruct

; The tape.

;; The first byte of a block with a <TapeHeader>.
HEADER_BLOCK = 0
;; The first byte of a block with data.
DATA_BLOCK = $FF
;; The half waves of the tone before a header, about 5 seconds.
HEADER_TONE = $1F80
;; The half waves of the tone before data, about 2 seconds.
DATA_TONE = $0C98
;; The characters of a name on the tape.
TAPE_NAME_LENGTH = 10

;; The header of what is on a tape.
.struct TapeHeader
    TYPE .byte              ;; what it is, a <TapeType>
    NAME .res 10            ;; the name, with spaces after it
    LENGTH .word            ;; the bytes of the data
    START .word             ;; the address, a program's line, or an array's name in the high byte
    PROGRAM_LENGTH .word    ;; the bytes of a program without its variables
.endstruct

;; What a tape's block has.
.enum TapeType
    PROGRAM = 0 ;; a program and its variables
    NUMBERS     ;; an array of numbers
    STRINGS     ;; an array of characters
    BYTES       ;; a part of memory
.endenum

;; SAVE, as the tape's routines number the statements.
SAVE_STATEMENT = 0
;; LOAD.
LOAD_STATEMENT = 1
;; VERIFY.
VERIFY_STATEMENT = 2
;; MERGE.
MERGE_STATEMENT = 3
;; The high byte of a line's number for a program that doesn't start by itself.
NO_LINE = $80

; Channels and streams.

;; The streams for programs, from 0 on.
STREAMS = 16
;; The stream, -3, of the lower screen and the keyboard.
LOWER_STREAM = $FD
;; The stream, -2, of the upper screen.
UPPER_STREAM = $FE
;; The stream, -1, that puts characters into the workspace.
WORKSPACE_STREAM = $FF
;; The stream of the keyboard and the lower screen.
KEYBOARD_STREAM = 0
;; The stream that INPUT uses, of the keyboard and the lower screen too.
LOWER_CHANNEL_STREAM = 1
;; The stream of PRINT.
SCREEN_STREAM = 2
;; The stream of LPRINT.
PRINTER_STREAM = 3
;; The byte after the channels.
CHANNELS_END = $80

; BASIC.

;; The pitch of the sound for an error in the editor.
RASP_PITCH = $1A90
;; Marks the last character of a word or a message.
LAST_CHARACTER = $80
;; The number that the edited line has while it runs.
EDITED_LINE_NUMBER = $FFFE
;; GO TO and GO SUB take only line numbers below this.
LINE_LIMIT = $F000
;; The addresses from <VariablesStart> to <CalculatorTop> that change when memory moves.
POINTER_COUNT = 14
;; The byte below the returns of GO SUB on the stack.
GOSUB_END = $3E
;; The byte after the variables.
VARIABLES_END = $80
;; A variable's kind in its first byte: 011 for a number whose name has one letter, 101 for one with more, 111 for the
;; variable of a FOR, 010 for a string, 100 for an array of numbers and 110 for one of characters. The other bits are
;; the first letter's.
VARIABLE_KIND = %11100000
;; The kind of a number whose name has more than one letter.
LONG_NAME = %10100000
;; The bytes of a number.
NUMBER_SIZE = 5
;; The bytes of a FOR's variable after its name: the value, the limit and the step, the line, and the statement.
LOOP_SIZE = 18
;; The first byte of the number 1, when it isn't in the form of a whole number.
EXPONENT_OF_1 = $81
;; An operator's operands are numbers. It has the place of <IS_NUMBER>.
NUMERIC_OPERANDS = $40
;; An operator's result is a number.
NUMERIC_RESULT = $80
;; Both.
NUMERIC_BOTH = NUMERIC_OPERANDS | NUMERIC_RESULT
;; The priority of the functions.
FUNCTION_PRIORITY = 16
;; The priority of `-` before an operand.
NEGATE_PRIORITY = 9
;; The priority of NOT.
NOT_PRIORITY = 4

;; The control characters. The colors, AT and TAB have operands after them.
.enum Control
    COMMA = 6    ;; goes to the next half of the screen
    LEFT = 8     ;; goes back
    RIGHT = 9    ;; goes on
    ENTER = $0D  ;; ends the line
    NUMBER = $0E ;; five bytes of a number follow, which don't show
    INK = $10    ;; a color
    PAPER        ;; a color
    FLASH        ;; 0, 1 or 8
    BRIGHT       ;; 0, 1 or 8
    INVERSE      ;; 0 or 1
    OVER         ;; 0 or 1
    AT           ;; a line and a column
    TAB          ;; a column, as a word
.endenum

;; The characters below a space that the keyboard gives.
.enum Key
    TRUE_VIDEO = 4 ;; CAPS SHIFT 3
    INVERSE_VIDEO  ;; CAPS SHIFT 4
    CAPS_LOCK      ;; CAPS SHIFT 2
    EDIT           ;; CAPS SHIFT 1
    LEFT           ;; CAPS SHIFT 5
    RIGHT          ;; CAPS SHIFT 8
    DOWN           ;; CAPS SHIFT 6
    UP             ;; CAPS SHIFT 7
    DELETE         ;; CAPS SHIFT 0
    ENTER          ;; ENTER
    EXTENDED       ;; both shifts
    GRAPHICS       ;; CAPS SHIFT 9
.endenum

;; The words of BASIC, one byte each. `TokenWords` has their text.
;;
;; 128 BASIC has two more, whose codes are user graphics in 48 BASIC.
.enum Token
    SPECTRUM = $A3 ;; `SPECTRUM`, in 128 BASIC
    PLAY          ;; `PLAY`, in 128 BASIC
    RND           ;; `RND`
    INKEY_STRING  ;; `INKEY$`
    PI            ;; `PI`
    FN            ;; `FN`
    POINT         ;; `POINT`
    SCREEN_STRING ;; `SCREEN$`
    ATTR          ;; `ATTR`
    AT            ;; `AT`
    TAB           ;; `TAB`
    VAL_STRING    ;; `VAL$`
    CODE          ;; `CODE`
    VAL           ;; `VAL`
    LEN           ;; `LEN`
    SIN           ;; `SIN`
    COS           ;; `COS`
    TAN           ;; `TAN`
    ASN           ;; `ASN`
    ACS           ;; `ACS`
    ATN           ;; `ATN`
    LN            ;; `LN`
    EXP           ;; `EXP`
    INT           ;; `INT`
    SQR           ;; `SQR`
    SGN           ;; `SGN`
    ABS           ;; `ABS`
    PEEK          ;; `PEEK`
    IN            ;; `IN`
    USR           ;; `USR`
    STR_STRING    ;; `STR$`
    CHR_STRING    ;; `CHR$`
    NOT           ;; `NOT`
    BIN           ;; `BIN`
    OR            ;; `OR`
    AND           ;; `AND`
    LESS_EQUAL    ;; `<=`
    GREATER_EQUAL ;; `>=`
    NOT_EQUAL     ;; `<>`
    LINE          ;; `LINE`
    THEN          ;; `THEN`
    TO            ;; `TO`
    STEP          ;; `STEP`
    DEF_FN        ;; `DEF FN`
    CAT           ;; `CAT`
    FORMAT        ;; `FORMAT`
    MOVE          ;; `MOVE`
    ERASE         ;; `ERASE`
    OPEN          ;; `OPEN #`
    CLOSE         ;; `CLOSE #`
    MERGE         ;; `MERGE`
    VERIFY        ;; `VERIFY`
    BEEP          ;; `BEEP`
    CIRCLE        ;; `CIRCLE`
    INK           ;; `INK`
    PAPER         ;; `PAPER`
    FLASH         ;; `FLASH`
    BRIGHT        ;; `BRIGHT`
    INVERSE       ;; `INVERSE`
    OVER          ;; `OVER`
    OUT           ;; `OUT`
    LPRINT        ;; `LPRINT`
    LLIST         ;; `LLIST`
    STOP          ;; `STOP`
    READ          ;; `READ`
    DATA          ;; `DATA`
    RESTORE       ;; `RESTORE`
    NEW           ;; `NEW`
    BORDER        ;; `BORDER`
    CONTINUE      ;; `CONTINUE`
    DIM           ;; `DIM`
    REM           ;; `REM`
    FOR           ;; `FOR`
    GO_TO         ;; `GO TO`
    GO_SUB        ;; `GO SUB`
    INPUT         ;; `INPUT`
    LOAD          ;; `LOAD`
    LIST          ;; `LIST`
    LET           ;; `LET`
    PAUSE         ;; `PAUSE`
    NEXT          ;; `NEXT`
    POKE          ;; `POKE`
    PRINT         ;; `PRINT`
    PLOT          ;; `PLOT`
    RUN           ;; `RUN`
    SAVE          ;; `SAVE`
    RANDOMIZE     ;; `RANDOMIZE`
    IF            ;; `IF`
    CLS           ;; `CLS`
    DRAW          ;; `DRAW`
    CLEAR         ;; `CLEAR`
    RETURN        ;; `RETURN`
    COPY          ;; `COPY`
.endenum

;; The errors' numbers, one less than those that the reports show.
.enum ErrorCode
    OK = $FF             ;; 0 `OK`
    NEXT_WITHOUT_FOR = 0 ;; 1 `NEXT without FOR`
    NO_VARIABLE          ;; 2 `Variable not found`
    BAD_SUBSCRIPT        ;; 3 `Subscript wrong`
    OUT_OF_MEMORY        ;; 4 `Out of memory`
    OUT_OF_SCREEN        ;; 5 `Out of screen`
    NUMBER_TOO_BIG       ;; 6 `Number too big`
    RETURN_WITHOUT_GOSUB ;; 7 `RETURN without GOSUB`
    END_OF_FILE          ;; 8 `End of file`
    STOP_STATEMENT       ;; 9 `STOP statement`
    INVALID_ARGUMENT     ;; A `Invalid argument`
    INTEGER_OUT_OF_RANGE ;; B `Integer out of range`
    NONSENSE             ;; C `Nonsense in BASIC`
    BREAK_CONT_REPEATS   ;; D `BREAK - CONT repeats`
    OUT_OF_DATA          ;; E `Out of DATA`
    INVALID_FILE_NAME    ;; F `Invalid file name`
    NO_ROOM_FOR_LINE     ;; G `No room for line`
    STOP_IN_INPUT        ;; H `STOP in INPUT`
    FOR_WITHOUT_NEXT     ;; I `FOR without NEXT`
    INVALID_DEVICE       ;; J `Invalid I/O device`
    INVALID_COLOR        ;; K `Invalid colour`
    BREAK_INTO_PROGRAM   ;; L `BREAK into program`
    RAMTOP_NO_GOOD       ;; M `RAMTOP no good`
    STATEMENT_LOST       ;; N `Statement lost`
    INVALID_STREAM       ;; O `Invalid stream`
    FN_WITHOUT_DEF       ;; P `FN without DEF`
    PARAMETER_ERROR      ;; Q `Parameter error`
    TAPE_LOADING_ERROR   ;; R `Tape loading error`
.endenum

;; What a statement's syntax has in an operand's place. `OperandOffsets` has their routines.
.enum SyntaxClass
    NONE = 0         ;; the end, and the routine's address follows
    VARIABLE         ;; a variable to assign to
    EXPRESSION       ;; an expression for it, at the end
    NUMBER_OR_ZERO   ;; a number or nothing at the end; the routine's address follows
    LETTER           ;; a variable of one letter
    SPECIAL          ;; the routine reads its operands itself; its address follows
    NUMBER           ;; a number
    COLOR            ;; a number for a color, at the end
    TWO_NUMBERS      ;; two numbers with a comma between
    COLORS_AND_POINT ;; the same, after colors
    STRING           ;; a string
    TAPE             ;; what SAVE, LOAD, VERIFY and MERGE take, at the end
    NONE_HERE            ;; as <SyntaxClass::NONE>, but the routine is in 128 BASIC's ROM
    NUMBER_OR_ZERO_HERE  ;; as <SyntaxClass::NUMBER_OR_ZERO>, the same
    SPECIAL_HERE         ;; as <SyntaxClass::SPECIAL>, the same
.endenum

;; The calculator's operations. They take x, or x and y, off its stack, and put the result there.
.enum CalcOp
    JUMP_TRUE = 0        ;; jumps, if a number isn't 0; the distance follows
    EXCHANGE             ;; exchanges two
    DELETE               ;; takes one off
    SUBTRACT             ;; x-y
    MULTIPLY             ;; x*y
    DIVIDE               ;; x/y
    POWER                ;; x^y
    OR                   ;; x OR y
    AND                  ;; x AND y
    NUMBER_LESS_EQUAL    ;; x<=y
    NUMBER_GREATER_EQUAL ;; x>=y
    NUMBER_NOT_EQUAL     ;; x<>y
    NUMBER_GREATER       ;; x>y
    NUMBER_LESS          ;; x<y
    NUMBER_EQUAL         ;; x=y
    ADD                  ;; x+y
    STRING_AND           ;; x$ AND y
    STRING_LESS_EQUAL    ;; x$<=y$
    STRING_GREATER_EQUAL ;; x$>=y$
    STRING_NOT_EQUAL     ;; x$<>y$
    STRING_GREATER       ;; x$>y$
    STRING_LESS          ;; x$<y$
    STRING_EQUAL         ;; x$=y$
    JOIN                 ;; x$+y$
    VAL_STRING           ;; `VAL$`
    USR_STRING           ;; `USR` of a string
    READ_CHANNEL         ;; INKEY$ #
    NEGATE               ;; -x
    CODE                 ;; CODE
    VAL                  ;; VAL
    LEN                  ;; LEN
    SIN                  ;; SIN
    COS                  ;; COS
    TAN                  ;; TAN
    ASN                  ;; ASN
    ACS                  ;; ACS
    ATN                  ;; ATN
    LN                   ;; LN
    EXP                  ;; EXP
    INT                  ;; INT
    SQR                  ;; SQR
    SGN                  ;; SGN
    ABS                  ;; ABS
    PEEK                 ;; PEEK
    IN                   ;; IN
    USR                  ;; USR
    STR                  ;; STR$
    CHR                  ;; CHR$
    NOT                  ;; NOT
    DUPLICATE            ;; makes another one
    MODULUS              ;; the remainder and the quotient of x/y
    JUMP                 ;; jumps; the distance follows
    NUMBER               ;; the number that follows, in short form
    LOOP                 ;; jumps, unless the count comes to 0; the distance follows
    LESS_ZERO            ;; x<0
    GREATER_ZERO         ;; x>0
    END                  ;; the end of the operations
    GET_ARGUMENT         ;; an angle for `SIN` and `COS`, as right angles from -1 to 1
    TRUNCATE             ;; x without its fraction
    DO_B                 ;; does the operation in B
    SCALE                ;; x times 10 to the power of A
    FULL_FORM            ;; x with an exponent, if it is a whole number
    LAST                 ;; the count of those above
    SERIES = $80         ;; a sum of polynomials; the coefficients' count is added, and they follow
    ZERO = $A0           ;; the number 0
    ONE                  ;; the number 1
    HALF                 ;; the number 1/2
    HALF_PI              ;; the number pi/2
    TEN                  ;; the number 10
    STORE = $C0          ;; copies a number to the memory; its place, 0 to 5, is added
    RECALL = $E0         ;; copies one from the memory; its place is added
.endenum

;; A <CalcOp::JUMP> of the calculator.
;; Parameters: target = where to
.macro CalcJump target
    .byte CalcOp::JUMP
    .byte <(target - *)
.endmacro

;; A <CalcOp::JUMP_TRUE> of the calculator.
;; Parameters: target = where to
.macro CalcJumpTrue target
    .byte CalcOp::JUMP_TRUE
    .byte <(target - *)
.endmacro

;; A <CalcOp::LOOP> of the calculator.
;; Parameters: target = where to
.macro CalcLoop target
    .byte CalcOp::LOOP
    .byte <(target - *)
.endmacro

; Text.

;; A word or a message whose last character has bit 7 set.
;; Parameters: text = the word
.macro Word text
    .repeat .strlen(text) - 1, index
        .byte .strat(text, index)
    .endrepeat
    .byte .strat(text, .strlen(text) - 1) | LAST_CHARACTER
.endmacro
