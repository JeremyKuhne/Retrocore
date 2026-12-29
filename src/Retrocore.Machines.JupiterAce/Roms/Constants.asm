; retrocore: style=strict

;; The constants, the layouts and the macros that the ROM's modules share.

; Characters.

;; Starts a new line. ENTER types it.
RETURN = $0D
;; The first of the eight mosaic characters. Bits 0, 1 and 2 are the quarters at the top right, the top left and the
;; bottom right. With <INVERSE> all four quarters change, which gives those with the bottom left one.
MOSAIC = $10
;; The pound sign.
POUND = $60
;; The copyright sign, the last character.
COPYRIGHT = $7F
;; Added to a character's code, shows it black on white.
INVERSE = $80
;; Marks the last character of a name or a text.
LAST_CHARACTER = $80
;; What the cursor is put into the text as. <ShowCursor> gives it its look.
CURSOR_PLACE = ' ' | INVERSE
;; The cursor: a white square.
CURSOR_NORMAL = $17 | INVERSE
;; The cursor in a line that has to be corrected.
CURSOR_ERROR = '?' | INVERSE
;; The half of a character's row on the left.
LEFT_HALF = $F0
;; The rows of a character's shape. <Font> leaves out one or two of them for all but the copyright sign.
CHARACTER_ROWS = 8

;; The keys that do something in the line that is typed. <KeyRoutines> has their routines.
.enum Key
    LEFT = 1    ;; SHIFT 5
    CAPITALS    ;; SHIFT 2
    RIGHT       ;; SHIFT 8
    GRAPHICS    ;; SHIFT 9
    DELETE      ;; SHIFT 0
    UP = 7      ;; SHIFT 6
    INVERSE     ;; SHIFT 4
    DOWN        ;; SHIFT 7
    DELETE_LINE ;; SHIFT 1
.endenum

; Memory.

;; The screen's text, a byte for each character.
Screen = $2400
;; The characters in a row.
SCREEN_COLUMNS = 32
;; The rows that `PLOT` and `AT` have: all but the last.
SCREEN_LINES = 23
;; After the screen's last row, where the 0 is that ends the line that is typed.
INPUT_END = $2700
;; The start of the line that is typed while it has one row.
INPUT_LINE = INPUT_END - SCREEN_COLUMNS
;; The first row from which the typed line can still grow a row up: it has at most 22 rows.
INPUT_LIMIT = Screen + 3 * SCREEN_COLUMNS
;; The pad, in the screen's memory after the picture.
PadStart = $2701
;; The bytes of the pad.
PAD_SIZE = 254
;; The byte after the pad.
PadEnd = PadStart + PAD_SIZE
;; The shapes of the characters 0 to 127, eight bytes each. The Z80 can only write them.
CharacterShapes = $2C00
;; What stays of the high byte of the first address without RAM, which comes in blocks of 1 KB.
RAM_BLOCK_MASK = $FC
;; The bytes from the dictionary's end to the data stack's start.
STACK_GAP = 12

; The port. The keyboard's half row is chosen by the high byte.

;; When read, the keys of a half row in bits 0 to 4, 0 for one that is down, and the tape's signal in bit 5; that moves
;; the loudspeaker too. When written, bit 3 goes to the tape, and the loudspeaker moves back. The high byte here is the
;; half row with SHIFT, SYMBOL SHIFT, Z, X and C.
KeyboardPort = $FEFE
;; The high byte for the half row with SHIFT, in bit 0.
SHIFT_ROW = $FE
;; The high byte for the half row with SPACE, in bit 0.
SPACE_ROW = $7F
;; The bit for the tape when the port is written.
TAPE_OUT = %00001000
;; The bit that tells an edge on the tape, once the port was read and shifted to the right.
TAPE_IN = %00010000

; The keyboard and the interrupt.

;; Waits in <Interrupt> until the picture's lower border no longer asks for one.
INTERRUPT_DELAY = 62
;; The half rows.
ROWS = 8
;; The bytes of a table of keys, five bits of each half row.
KEY_TABLE_SIZE = 5 * ROWS
;; The frames before a key that stays down repeats, and two for it to be down.
KEY_DELAY = 32
;; The frames between a key's repeats.
KEY_REPEAT = 4

; The dictionary.

;; The bits of a name's length.
NAME_LENGTH = %00111111
;; The bit of <RUNS_AT_ONCE>.
RUNS_AT_ONCE_BIT = 6
;; Added to a name's length: the word runs while others are compiled, too.
RUNS_AT_ONCE = 1 << RUNS_AT_ONCE_BIT
;; From a word's length field to its code field.
LENGTH_TO_CODE = 5
;; For the bytes of a word's operands in a list: the first two of them have the number of the others.
LENGTH_FOLLOWS = $FF
;; In the place of the way to a compiling word's name: `LIST` and `EDIT` print the operands of these themselves.
NO_WORD = $FFFF
;; The Z80's `CALL`.
CALL_CODE = $CD

;; What a compiling or defining word leaves on the stack for the one that has to come after it.
.enum Structure
    BEGIN = 1       ;; `BEGIN`, for `WHILE` and `UNTIL`
    IF              ;; `IF` or `ELSE`, for `ELSE` and `THEN`
    DO              ;; `DO`, for `LOOP` and `+LOOP`
    WHILE           ;; `WHILE`, for `REPEAT`
    DEFINITION = 10 ;; `:`, `DOES>` or `RUNS>`, for `;`
    COMPILER        ;; `COMPILER`, for `RUNS>`
    DEFINER         ;; `DEFINER`, for `DOES>`
.endenum

;; The errors, which are printed after ERROR.
.enum ErrorCode
    OUT_OF_MEMORY = 1 ;; the dictionary or a stack is too large
    STACK_UNDERFLOW   ;; more was taken off the data stack than was there
    BREAK             ;; BREAK, SHIFT with SPACE; for the tape and `BEEP` SPACE is enough
    NOT_COMPILING     ;; a compiling word outside a word
    BAD_STRUCTURE     ;; words that belong together don't match
    BAD_NAME          ;; a new word has no name, or one that is too long
    BAD_OPERAND       ;; `PICK` or `ROLL` with 0 or a negative number
    OVERFLOW          ;; a floating point number is too large
    BAD_POSITION      ;; `AT` or `PLOT` in the line that is typed
    TAPE              ;; the tape can't be read, or the file is another or too long
    CANNOT_REDEFINE   ;; `REDEFINE` or `FORGET` can't be done
    INCOMPLETE        ;; the newest word isn't finished
    NOT_FOUND         ;; the word isn't there, or is in the ROM
    NOT_LISTABLE      ;; `LIST` or `EDIT` of a word that isn't a list
    NONE = $FF        ;; no error
.endenum

; Lists.

;; The words in a line of `LIST`.
WORDS_IN_LINE = 5
;; The lines after which `LIST` waits, less 1.
LINES_BEFORE_KEY = 16
;; In <Layout::INDENT>: the line was started.
LINE_STARTED = $FF

;; What <ListLine> needs, at <ListLayout>.
.struct Layout
    WORDS_LEFT .byte  ;; the words that still go in the line
    NEXT_INDENT .byte ;; how far the next line is indented
    INDENT .byte      ;; how far this line is, until it is started
    LINES_LEFT .byte  ;; the lines before `LIST` waits, less 1
    SPARE .byte       ;; not used
.endstruct

;; What moved in the dictionary, for <TranslateAddress>.
.struct Movement
    OLD_START .word   ;; the old word
    OLD_CODE .word    ;; its code field
    CODE_CHANGE .word ;; how far the new word's code field is from it
    NEW_ACTION .word  ;; the new word's action, if it is a compiling or defining one
    OLD_END .word     ;; the byte after the old word
    GROWTH .word      ;; how much longer the new word is
    NEW_START .word   ;; where the new word was
.endstruct
;; The <Movement> of the words, in the pad.
Moved = PadStart

; The tape. A pulse's length is counted in turns of <WaitForPair::WaitForEdge>, up from the numbers here.

;; The kind of a header's block.
HEADER_BLOCK = 0
;; The kind of a data block.
DATA_BLOCK = $FF
;; The pulses of a header's pilot.
HEADER_PILOT = 8192
;; The pulses of the data's pilot.
DATA_PILOT = 1024
;; Where the count starts for two pulses of the pilot.
PILOT_START = 184
;; Where it is for the longest that are too short.
PILOT_TOO_SHORT = 223
;; Where the count starts for the first pulse after the pilot.
SYNC_START = 207
;; Where it is for the shortest pulse that is too long.
SYNC_TOO_LONG = 216
;; Where the count starts for a bit.
BIT_START = 199
;; Where it is for the longest 0.
BIT_LONGEST_0 = 226

;; A file's header.
.struct Header
    KIND .byte           ;; 0 for a dictionary; any other is for bytes, and `BSAVE` writes a space
    NAME .res 10         ;; the name, with spaces after it
    LENGTH .word         ;; the bytes of the data
    START .word          ;; where they were
    NEWEST .word         ;; for a dictionary, the address of the length of its newest word's name
    VOCABULARIES .res 8  ;; for a dictionary, the variables from <CurrentVocabulary> to <DictionaryEnd>
.endstruct
;; The <Header> of the file that is written or looked for. This is the pad, at the addresses without a wait.
TapeHeader = PadStart - $400
;; The <Header> that was read.
LoadedHeader = TapeHeader + .sizeof(Header)

; Floating point numbers.

;; An exponent of 0: the number is below 1, and the first digit after the point isn't 0.
FLOAT_BIAS = $40
;; The digits of a number.
FLOAT_DIGITS = 6
;; Bit 7 of the byte with the exponent: the number is negative.
FLOAT_NEGATIVE = $80

;; What the calculations need, at <FloatWork>.
.struct FloatWorkspace
    EXPONENT .byte       ;; the second number's exponent, and then the result's
    FIRST_EXPONENT .byte ;; the first number's
    SIGNS .byte          ;; bit 7 is the first number's sign, and bit 6 the second's
    ADDEND .res 5        ;; the product, and two digits of a quotient on their way
    QUOTIENT .res 8      ;; the quotient, from its last bytes on
    REMAINDER .res 3     ;; what is left of the first number; its fourth byte is after this, at <ListLayout>
.endstruct

; Macros.

;; A text whose last character has bit 7 set.
;; Parameters: text = the text
.macro Text text
    .repeat .strlen(text) - 1, index
        .byte .strat(text, index)
    .endrepeat
    .byte .strat(text, .strlen(text) - 1) | LAST_CHARACTER
.endmacro

;; The end of a word's header, before its code field.
;; Parameters: previous = the word before it in the vocabulary; length = its name's length, with <RUNS_AT_ONCE> or not
.macro Link previous, length
    .word previous - 1
    .byte length
.endmacro

;; A word's header, before its code field.
;; Parameters: name = the word's name; previous = the word before it in the vocabulary, or nothing for the first;
;; flags = <RUNS_AT_ONCE> or nothing
.macro Header name, previous, flags
    Text name
    .ifblank previous
        .word 0
        .byte .strlen(name)
    .else
        .ifblank flags
            Link previous, .strlen(name)
        .else
            Link previous, .strlen(name) | flags
        .endif
    .endif
.endmacro

;; The bytes before the machine code for the words that a defining word makes.
;; Parameters: name = the defining word's name; word = that word
.macro MadeBy name, word
    .word (word - 3 - .strlen(name) - * - 1) & $FFFF
.endmacro

;; The bytes before a word that a compiling word puts in a list.
;; Parameters: name = the compiling word's name; word = that word; operands = how many bytes follow in the list, or
;; <LENGTH_FOLLOWS>
.macro CompiledBy name, word, operands
    .byte operands
    MadeBy name, word
.endmacro

;; In a list: puts a number on the stack.
;; Parameters: value = the number
.macro Number value
    .word PushNumber, value
.endmacro

;; In a list: puts a number from 0 to 255 on the stack.
;; Parameters: value = the number
.macro Byte value
    .word PushByte
    .byte value
.endmacro

;; In a list: checks that a compiling word belongs where it is.
;; Parameters: structure = the <Structure> that has to be on the stack
.macro Expect structure
    .word CheckStructure
    .byte structure
.endmacro

;; In a list: a jump.
;; Parameters: word = the word that jumps, such as <RepeatJump>, always, or <IfJump>, if the number on the stack is 0;
;; target = where to
.macro Jump word, target
    .word word
    .word (target - * - 1) & $FFFF
.endmacro

;; An entry of a table for <Dispatch::ByCode>.
;; Parameters: word = the word or code; routine = where to go for it
.macro Case word, routine
    .word word
    .byte routine - *
.endmacro

;; An entry of <KeyRoutines>.
;; Parameters: routine = what the key does
.macro KeyRoutine routine
    .byte routine - *
.endmacro
