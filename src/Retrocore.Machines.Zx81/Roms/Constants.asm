; retrocore: style=strict

;; The constants that the ROM's modules share, and its character codes.

; Characters.

; Letters, digits and signs have the ROM's codes from here on, in strings and as characters.
.charmap ' ', 0
.charmap '"', $0B
.charmap '$', $0D
.charmap ':', $0E
.charmap '?', $0F
.charmap '(', $10
.charmap ')', $11
.charmap '>', $12
.charmap '<', $13
.charmap '=', $14
.charmap '+', $15
.charmap '-', $16
.charmap '*', $17
.charmap '/', $18
.charmap ';', $19
.charmap ',', $1A
.charmap '.', $1B
.repeat 10, index
.charmap $30 + index, $1C + index
.endrepeat
.repeat 26, index
.charmap $41 + index, $26 + index
.endrepeat

;; The pound sign.
POUND = $0C
;; Added to a character's code, shows it white on black.
INVERSE = $80
;; Ends a line of the screen's text or of the program. It is also the Z80's `HALT`, for the picture.
NEWLINE = $76
;; The five bytes of a number follow, which don't show.
NUMBER_FOLLOWS = $7E
;; The cursor in the edited line.
CURSOR_CODE = $7F
;; Marks the last character of a word, or of a program's name.
LAST_CHARACTER = $80

; Ports. The ULA looks at address bits 0 and 1 only.

;; When read, the keyboard's half rows, which the address's high byte chooses, in bits 4 to 0; bit 6 is 0 for a 60 Hz
;; television, and bit 7 is the tape's signal. That also starts the picture's vertical pulse, unless there are NMIs.
;; When written, starts the NMIs.
KeyboardPort = $FE
;; When written, stops the NMIs.
FastPort = $FD
;; Any port, when written, ends the vertical pulse, which is also what goes to the tape.
TapePort = $FF
;; The ZX Printer.
PrinterPort = $FB
;; Stops the printer's motor.
PRINTER_STOP = $04

; Memory.

;; The last address, from which the start looks for the end of RAM.
TOP_OF_MEMORY = $7FFF
;; Where a ROM can be that the Timex Sinclair 1500 starts instead of BASIC: its first byte is a 1.
ExtraRom = $2000
;; Added to an address in the screen's text, gives the copy that runs to make the picture.
SHOWN_TEXT = $8000
;; With <MemoryEnd> below this times 256, 3.25K of RAM, the screen's lines end after their last character.
FULL_SCREEN_RAM = $4D
;; The byte below the returns of GOSUB on the stack.
END_OF_STACK = $3E

; The screen.

;; The characters in a line.
SCREEN_COLUMNS = 32
;; The first column, as <PrintColumn> counts them: down to 2 for the last, and 1 when the line is full.
COLUMN_0 = 33
;; The lines, and the first one as <PrintLine> counts them, down to 1 for the last.
TEXT_LINES = 24
;; The lines that PRINT and COPY use.
SCREEN_LINES = 22

; The keyboard.

;; The keys but for SHIFT.
KEYS = 39
;; The address's high byte for the half row with SPACE, `.`, M, N and B, from bit 0 on.
SPACE_ROW = $7F

; BASIC.

;; The number that the edited line has while it runs.
EDITED_LINE_NUMBER = $FFFE
;; GOTO and GOSUB take only line numbers below this.
LINE_LIMIT = $F000
;; The addresses from <DisplayFile> to <CalculatorTop> that change when memory moves.
POINTER_COUNT = 9
;; The byte after the variables.
VARIABLES_END = $80
;; A variable's kind in its first byte: 011 for a number whose name has one letter, 101 for one with more, 111 for the
;; variable of a FOR, 010 for a string, 100 for an array of numbers and 110 for one of characters. The other bits are
;; the first letter's.
VARIABLE_KIND = %11100000
;; The bytes of a number.
NUMBER_SIZE = 5
;; The bytes of a FOR's variable after its name: the value, the limit and the step, and the line.
LOOP_SIZE = 17
;; The first byte of the number 1.
EXPONENT_OF_1 = $81
;; The digit 0 while a number is printed; bits 7 and 4 are set in each.
ZERO_DIGIT = $90
;; Below the last digit of a number that is printed.
END_OF_DIGITS = $80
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

;; The codes of the keys that give no character. <EditKeyRoutines> has their routines.
.enum Key
    UP = $70 ;; SHIFT 7
    DOWN     ;; SHIFT 6
    LEFT     ;; SHIFT 5
    RIGHT    ;; SHIFT 8
    GRAPHICS ;; SHIFT 9
    EDIT     ;; SHIFT 1
    NEWLINE  ;; NEWLINE
    RUBOUT   ;; SHIFT 0
    KL_MODE  ;; no key: ends the graphics, and stands for an empty place in <FunctionKeys>
    FUNCTION ;; SHIFT NEWLINE
.endenum

;; The words of BASIC, one byte each. <Words> has their text.
.enum Token
    RND = $40     ;; `RND`
    INKEY         ;; `INKEY$`
    PI            ;; `PI`
    QUOTES = $C0  ;; `""`, the picture of a quote in a string
    AT            ;; `AT`
    TAB           ;; `TAB`
    QUESTION      ;; not used: `?`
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
    USR           ;; `USR`
    STR           ;; `STR$`
    CHR           ;; `CHR$`
    NOT           ;; `NOT`
    POWER         ;; `**`
    OR            ;; `OR`
    AND           ;; `AND`
    LESS_EQUAL    ;; `<=`
    GREATER_EQUAL ;; `>=`
    NOT_EQUAL     ;; `<>`
    THEN          ;; `THEN`
    TO            ;; `TO`
    STEP          ;; `STEP`
    LPRINT        ;; `LPRINT`
    LLIST         ;; `LLIST`
    STOP          ;; `STOP`
    SLOW          ;; `SLOW`
    FAST          ;; `FAST`
    NEW           ;; `NEW`
    SCROLL        ;; `SCROLL`
    CONT          ;; `CONT`
    DIM           ;; `DIM`
    REM           ;; `REM`
    FOR           ;; `FOR`
    GOTO          ;; `GOTO`
    GOSUB         ;; `GOSUB`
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
    RAND          ;; `RAND`
    IF            ;; `IF`
    CLS           ;; `CLS`
    UNPLOT        ;; `UNPLOT`
    CLEAR         ;; `CLEAR`
    RETURN        ;; `RETURN`
    COPY          ;; `COPY`
.endenum

;; The errors' numbers, one less than the digit or letter that the report shows. The ROM has no text for them.
.enum ErrorCode
    OK = $FF             ;; 0: OK
    NEXT_WITHOUT_FOR = 0 ;; 1: NEXT without FOR
    NO_VARIABLE          ;; 2: Variable not found
    BAD_SUBSCRIPT        ;; 3: Subscript wrong
    OUT_OF_MEMORY        ;; 4: Out of memory
    OUT_OF_SCREEN        ;; 5: Out of screen
    NUMBER_TOO_BIG       ;; 6: Number too big
    RETURN_WITHOUT_GOSUB ;; 7: RETURN without GOSUB
    INPUT_AS_COMMAND     ;; 8: INPUT as a command
    STOP_STATEMENT       ;; 9: STOP
    INVALID_ARGUMENT     ;; A: Invalid argument
    INTEGER_OUT_OF_RANGE ;; B: Integer out of range
    NONSENSE             ;; C: Nonsense: what is no BASIC
    BREAK                ;; D: BREAK
    NOT_USED             ;; E: not used
    NO_NAME              ;; F: No name
.endenum

;; What a statement's syntax has in an operand's place. <OperandOffsets> has their routines.
.enum SyntaxClass
    NONE = 0       ;; the end, and the routine's address follows
    VARIABLE       ;; a variable to assign to
    EXPRESSION     ;; an expression for it, at the end
    NUMBER_OR_ZERO ;; a number or nothing at the end; the routine's address follows
    LETTER         ;; a variable of one letter
    SPECIAL        ;; the routine reads its operands itself; its address follows
    NUMBER         ;; a number
.endenum

;; The calculator's operations. They take x, or x and y, off its stack, and put the result there.
.enum CalcOp
    JUMP_TRUE = 0        ;; jumps, if a number isn't 0; the distance follows
    EXCHANGE             ;; exchanges two
    DELETE               ;; takes one off
    SUBTRACT             ;; x-y
    MULTIPLY             ;; x*y
    DIVIDE               ;; x/y
    POWER                ;; x**y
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
    SCALE                ;; x times 10 to the power of y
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

;; A word whose last character has bit 7 set.
;; Parameters: text = the word
.macro Word text
    .repeat .strlen(text) - 1, index
        .byte .strat(text, index)
    .endrepeat
    .byte .strat(text, .strlen(text) - 1) | LAST_CHARACTER
.endmacro
