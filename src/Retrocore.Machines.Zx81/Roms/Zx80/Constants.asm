; retrocore: style=strict

;; The constants that the ROM's modules share, and its character codes.

; Characters.

; Letters, digits and signs have the ROM's codes from here on, in strings and as characters. Some signs
; have others in the ZX81.
.charmap ' ', 0
.charmap '"', $01
.charmap '$', $0D
.charmap ':', $0E
.charmap '?', $0F
.charmap '(', $10
.charmap ')', $11
.charmap '-', $12
.charmap '+', $13
.charmap '*', $14
.charmap '/', $15
.charmap '=', $16
.charmap '>', $17
.charmap '<', $18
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
;; The cursor in the edited line. The screen shows it, or an L for it.
CURSOR_CODE = 'K'|INVERSE
;; Marks the last character of a word, of a function's name, or of a variable's name of more than one letter.
LAST_CHARACTER = $80
;; The byte after a string: the quote.
END_OF_STRING = '"'

; Ports. The hardware looks at address bit 0 only.

;; When read, the keyboard's half rows, which the address's high byte chooses, in bits 4 to 0; bit 6 is 0 for a 60 Hz
;; television, and bit 7 is the tape's signal. That also starts the picture's vertical pulse.
KeyboardPort = $FE
;; Any port, when written, ends the vertical pulse, which is also what goes to the tape.
TapePort = $FF

; Memory.

;; The last address, from which the start looks for the end of RAM.
TOP_OF_MEMORY = $7FFF
;; The high byte of the last address before RAM. It is also the high byte of the word at the end of the stack, which no
;; return of GO SUB has.
ROM_END = $3F
;; The addresses from <VariablesStart> to <DisplayEnd> that change when memory moves.
POINTER_COUNT = 5

; The screen.

;; The characters in a line.
SCREEN_COLUMNS = 32
;; The first column, as <PrintColumn> counts them: down to 2 for the last, 1 when the line is full, and 0 when it has
;; ended.
COLUMN_0 = 33
;; The lines.
TEXT_LINES = 24
;; The lines of dots in the upper border with 50 pictures a second.
MARGIN_50 = 56
;; The lines of dots in the upper border with 60 pictures a second.
MARGIN_60 = 32

; The keyboard.

;; The keys but for SHIFT.
KEYS = 39
;; The address's high byte for the half row with SPACE, `.`, M, N and B, from bit 0 on.
SPACE_ROW = $7F
;; A bit for each picture that has to come after a key is up, before another one counts. The first shift takes one.
DEBOUNCE = $1F

; BASIC.

;; The byte after the variables.
VARIABLES_END = $80
;; A variable's kind in its first byte. The other bits are the first letter's.
;; A string's text and its <END_OF_STRING> follow; for an array the highest subscript, and a word for each element from
;; 0 on; for a number the word, for a loop's variable the limit and the line of the loop as well.
VARIABLE_KIND = %11100000
;; The kind of a number whose name has one letter.
VARIABLE_NUMBER = %01100000
;; The kind of a number with a longer name, whose other characters follow, the last with <LAST_CHARACTER>.
VARIABLE_LONG = %01000000
;; The kind of a string.
VARIABLE_STRING = %10000000
;; The kind of an array.
VARIABLE_ARRAY = %10100000
;; What a letter's own code has in the bits of <VARIABLE_KIND>.
LETTER_BITS = %00100000
;; The bytes of a FOR's variable after its name: the value, the limit and the line. Its kind is 111.
LOOP_SIZE = 6
;; The priority of `-` before an operand.
NEGATE_PRIORITY = 9
;; The priority of NOT.
NOT_PRIORITY = 4
;; The operators, from <Token::MINUS> on.
OPERATORS = 10
;; The first operator for strings, as <OperatorRoutines> has them.
FIRST_STRING_OPERATOR = 10
;; In the last character of a function's name: its argument is a number. It has the place of <IS_NUMBER>.
NUMBER_ARGUMENT = $40

;; The codes of the keys that give no character. <EditKeyRoutines> has their routines.
.enum Key
    UP = $70 ;; SHIFT 7
    DOWN     ;; SHIFT 6
    LEFT     ;; SHIFT 5
    RIGHT    ;; SHIFT 8
    HOME     ;; SHIFT 9
    EDIT     ;; SHIFT NEWLINE
    NEWLINE  ;; NEWLINE
    RUBOUT   ;; SHIFT 0
.endenum

;; The words and operators of BASIC, one byte each. <Words> has their text.
.enum Token
    QUOTE = $D4   ;; `"`, which no key gives
    THEN          ;; `THEN`
    TO            ;; `TO`
    SEMICOLON     ;; `;`
    COMMA         ;; `,`
    CLOSE_BRACKET ;; `)`
    OPEN_BRACKET  ;; `(`
    NOT           ;; `NOT`
    MINUS         ;; `-`
    PLUS          ;; `+`
    TIMES         ;; `*`
    DIVIDE        ;; `/`
    AND           ;; `AND`
    OR            ;; `OR`
    POWER         ;; `**`
    EQUAL         ;; `=`
    GREATER       ;; `>`
    LESS          ;; `<`
    LIST          ;; `LIST`
    RETURN        ;; `RETURN`
    CLS           ;; `CLS`
    DIM           ;; `DIM`
    SAVE          ;; `SAVE`
    FOR           ;; `FOR`
    GO_TO         ;; `GO TO`
    POKE          ;; `POKE`
    INPUT         ;; `INPUT`
    RANDOMISE     ;; `RANDOMISE`
    LET           ;; `LET`
    UNUSED_1      ;; not used: `?`
    UNUSED_2      ;; not used: `?`
    NEXT          ;; `NEXT`
    PRINT         ;; `PRINT`
    UNUSED_3      ;; not used: `?`
    NEW           ;; `NEW`
    RUN           ;; `RUN`
    STOP          ;; `STOP`
    CONTINUE      ;; `CONTINUE`
    IF            ;; `IF`
    GO_SUB        ;; `GO SUB`
    LOAD          ;; `LOAD`
    CLEAR         ;; `CLEAR`
    REM           ;; `REM`
    UNUSED_4      ;; not used: `?`
.endenum

;; The errors' numbers, one less than the digit that the report shows. The ROM has no text for them.
.enum ErrorCode
    OK = $FF             ;; 0: OK
    NEXT_WITHOUT_FOR = 0 ;; 1: NEXT without FOR
    NO_VARIABLE          ;; 2: Variable not found
    BAD_SUBSCRIPT        ;; 3: Subscript wrong
    OUT_OF_MEMORY        ;; 4: Out of memory
    OUT_OF_SCREEN        ;; 5: Out of screen
    NUMBER_TOO_BIG       ;; 6: Number too big
    RETURN_WITHOUT_GOSUB ;; 7: RETURN without GO SUB
    INPUT_AS_COMMAND     ;; 8: INPUT as a command
    STOP_STATEMENT       ;; 9: STOP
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

;; A function's name, whose last character has bit 7 set, and its argument's type.
;; Parameters: text = the name; type = <NUMBER_ARGUMENT>, or 0 for a string
.macro FunctionName text, type
    .repeat .strlen(text) - 1, index
        .byte .strat(text, index)
    .endrepeat
    .byte .strat(text, .strlen(text) - 1) | LAST_CHARACTER | type
.endmacro

;; A word whose last character has bit 7 set.
;; Parameters: text = the word
.macro Word text
    .repeat .strlen(text) - 1, index
        .byte .strat(text, index)
    .endrepeat
    .byte .strat(text, .strlen(text) - 1) | LAST_CHARACTER
.endmacro
