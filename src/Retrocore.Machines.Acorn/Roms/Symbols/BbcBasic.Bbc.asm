; rom: $8000-$BFFF sha256=45bd55dc0f6f0f8f1fe9e2481de7def206565eec8f600ba3068b849ca4132079
; data: $8005-$8022
; data: $8071-$84FC
; data: $8697-$86A4
; data: $86CD-$86D2
; data: $870E-$8714
; data: $8AA3-$8AAD
; data: $8AD4-$8AD9
; data: $8B5A-$8B5F
; data: $8C0F-$8C1D
; data: $8CB8-$8CC0
; data: $8E99-$8EA3
; data: $8FD7-$8FDE
; data: $8FE0-$8FE6
; data: $9083-$908C
; data: $9128-$912E
; data: $9219-$9221
; data: $9366-$936A
; data: $936C-$9371
; data: $9373-$9379
; data: $95C0-$95C8
; data: $96D8-$96DE
; data: $97D2-$97DC
; data: $9822-$9829
; data: $982B-$9837
; data: $9839-$9840
; data: $996B-$996F
; data: $99A8-$99BD
; data: $9C04-$9C14
; data: $A66D-$A675
; data: $A7AA-$A7B3
; data: $A809-$A813
; data: $A869-$A896
; data: $A95A-$A98C
; data: $AA39-$AA47
; data: $AA59-$AA90
; data: $AAAD-$AAB7
; data: $AAE4-$AB11
; data: $AE44-$AE55
; data: $AE62-$AE6C
; data: $AEAB-$AEB3
; data: $B105-$B111
; data: $B18B-$B194
; data: $B2BF-$B2C9
; data: $B433-$B44B
; data: $B68F-$B694
; data: $B6C8-$B6D6
; data: $B7A5-$B7AF
; data: $B7B1-$B7BC
; data: $B7BE-$B7C3
; data: $B8A3-$B8AE
; data: $B8B0-$B8B5
; data: $B90B-$B914
; data: $B98C-$B994
; data: $B9B6-$B9C3
; data: $BB9D-$BBA5
; data: $BBA7-$BBAC
; data: $BBD7-$BBE3
; data: $BCCD-$BCD5
; data: $BEA1-$BEAD
; data: $BFC4-$BFCE
; data: $BFF9-$BFFF
; location: BRKV, ERROR_POINTER, ESCAPE_FLAG, STACK
; location: WRCHV
;; The names of the BBC Micro's BASIC II, $8000-$BFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../MosEquates.asm"

;; the low bytes of the packed mnemonics
MNEMONIC_PART_LOW = 0

;; general format: only the digits needed, E notation if very large or small
NUMBER_FORMAT_GENERAL = 0

;; <EXPRESSION_TYPE> for a string, in StrA
TYPE_STRING = 0

;; a byte, from the ? indirection
VARIABLE_BYTE = 0

;; not a keyword when a letter, digit, _ or £ follows it, as in COUNTER or ENDING
KEYWORD_CONDITIONAL = 1

;; the code in A when the MOS enters a language to start it up
LANGUAGE_START_UP = 1

;; the high bytes of the packed mnemonics
MNEMONIC_PART_HIGH = 1

;; exponent format: always E notation, with a set number of digits
NUMBER_FORMAT_EXPONENT = 1

;; the tokeniser is in the middle of a statement after it; numbers are not lines
KEYWORD_MID_STATEMENT = 2

;; the base opcodes
MNEMONIC_PART_OPCODE = 2

;; fixed format: a set number of decimal places
NUMBER_FORMAT_FIXED = 2

;; a new statement starts after it; numbers are not lines (unless bit 4 is set)
KEYWORD_START_STATEMENT = 4

;; a four-byte integer: an integer variable, or the ! indirection
VARIABLE_INTEGER = 4

;; a five-byte packed real
VARIABLE_REAL = 5

;; the name after it (of a PROC or FN) is copied without looking for keywords
KEYWORD_SKIP_NAME = 8

;; numbers after it are line numbers, as after GOTO, THEN and LIST
KEYWORD_LINE_NUMBERS = 16

;; the rest of the line after it is text, not tokenised, as after REM and DATA
KEYWORD_REST_OF_LINE = 32

;; the header gives the address the language runs at across the Tube
ROM_TYPE_RELOCATION = 32

MNEMONIC_AND = 34

MNEMONIC_ASL = 41

MNEMONIC_CPX = 47

MNEMONIC_JMP = 50

MNEMONIC_LDX = 52

MNEMONIC_OPT = 57

;; at the start of a statement its token is &40 higher, the statement's token
KEYWORD_PSEUDO_VARIABLE = 64

;; <EXPRESSION_TYPE> for an integer, in IntA
TYPE_INTEGER = 64

;; a string at an address, ending with a carriage return, from the $ indirection
VARIABLE_STRING_AT = 128

;; a string variable: its value is the string's information block
VARIABLE_STRING = 129

;; the line number that follows, packed in three bytes
TOKEN_LINE_NUMBER = 141

;; The lowest 6502 stack pointer that leaves a FN or PROC's frame in place.
;;
;; A FN or PROC call moves the 6502 stack's contents to BASIC's stack and starts the 6502 stack again at &01FF with
;; its own frame: the call's token at &01FF, then PTRA, the count of LOCAL variables, PTRB and a return address. A
;; stack pointer of &FC or more means there is no such frame.
FN_PROC_STACK_LIMIT = 252

;; <EXPRESSION_TYPE> for a real number, in FPA
TYPE_REAL = 255

;; the start of the variables' heap, normally <TOP>
LOMEM = $00

;; the top of the heap: the first free byte above the variables
HEAP = $02

;; BASIC's stack pointer: the last byte pushed, growing down from <HIMEM>
BASIC_STACK = $04

;; the top of the memory BASIC uses; its stack starts here
HIMEM = $06

;; the number of the line the last error happened in
ERL = $08

;; PTRA's offset: the position in the text at <PTR_A> that statements are read from.
;;
;; The interpreter reads a statement's keyword, and most statements their arguments, at PTR_A + PTR_A_OFFSET.
;; See: <PTR_A>, <PTR_B_OFFSET>
PTR_A_OFFSET = $0A

;; PTRA: the base of the text being run, a line of the program or the input line
PTR_A = $0B

;; RND's 33-bit random number, low byte first; bit 0 of &11 is its top bit
RANDOM = $0D

;; the end of the program: the byte after its end marker
TOP = $12

;; the width PRINT pads numbers to, from @%; printing a line number sets it to 5
PRINT_FIELD_WIDTH = $14

;; DIM's offset of the first cell in the array's value: twice the dimensions, plus 1
DIM_CELLS_OFFSET = $15

;; bit 7 set while PRINT prints numbers in hexadecimal (~)
PRINT_HEX = $15

;; the text ON ERROR runs: the default handler in the ROM, or a program's
ON_ERROR = $16

;; the high byte of PAGE, where the program starts; its low byte is always zero
PAGE_HIGH = $18

;; PTRB: the base of the text expressions are read from
PTR_B = $19

;; PTRB's offset: the position in the text at <PTR_B> expressions are read from
PTR_B_OFFSET = $1B

;; READ's pointer into the program: where it looks for the next DATA item.
;;
;; After a READ it points at the comma or carriage return that ended the item read; after RESTORE, at PAGE or at
;; the start of the line RESTORE named.
DATA_POINTER = $1C

;; COUNT: the characters printed since the last new line
COUNT = $1E

;; LISTO's option: which spaces LIST adds.
;;
;; Bit 0 adds a space after each line number, bit 1 indents the lines inside FOR loops, and bit 2 the lines inside
;; REPEAT loops.
LISTO = $1F

;; &FF while TRACE is on, &00 while it is off
TRACE_FLAG = $20

;; TRACE's limit: line numbers from it up are not printed
TRACE_LIMIT = $21

;; WIDTH's line length less one (WIDTH 80 stores 79), or &FF for none
WIDTH = $23

;; the number of REPEAT loops open, the index into the REPEAT stack
REPEAT_LEVEL = $24

;; the number of GOSUBs not yet returned from, the index into the GOSUB stack
GOSUB_LEVEL = $25

;; the size of the FOR stack in bytes: 15 for each FOR loop open
FOR_LEVEL = $26

;; The type of the value in the accumulators: &00 for a string, &40 for an integer, &FF for a real.
;;
;; A real is any type with bit 7 set: ASN and ATN return &80 for a negative angle, and every test of the type is a
;; branch on the negative flag, so &80 is taken as a real as &FF is.
;;
;; The expression evaluator returns the type in A as well, and sets this byte so that a routine called later knows
;; which accumulator holds the value. Routines also keep other things here for a while: the evaluator the next
;; operator across a call, a FN or PROC call its token, and NUMBER_TO_STRING the rounding byte of FPA.
EXPRESSION_TYPE = $27

;; OPT: the assembler's options.
;;
;; Bit 0 lists the code as it is assembled, bit 1 reports errors, and bit 2 (BASIC II) puts the code at O% instead
;; of P%, so that it can be assembled in one place to run in another. While bit 1 is clear, an unknown variable reads
;; as the value of P%, so a first pass can run before the labels it uses are set.
OPT = $28

;; the opcode the assembler is building
OPCODE = $29

;; IntA: the integer accumulator, four bytes, low byte first.
;;
;; Integer results and arguments pass through it. When BASIC handles a variable, its low three bytes are the
;; variable's descriptor instead: the address of its value (&2A-&2B) and its type (&2C).
INT_A = $2A

;; the assembler's operand, low byte first, shared with <INT_A>
OPERAND = $2A

;; FPA: the floating point accumulator, eight bytes.
;;
;; A real number loaded from memory is unpacked into it: the sign in its own byte, a two-byte exponent offset by &80
;; (the high byte, &2F, holds overflow during a calculation), and a mantissa of five bytes, the top bit of its first
;; byte set and its last byte kept for rounding. Packed in memory, a real number takes five bytes: the exponent, then
;; four bytes of mantissa, most significant first, whose top bit is the sign.
;; See: <FP_B>, <INT_A>
FP_A = $2E

;; FPA's sign: bit 7 set when negative
FP_A_SIGN = $2E

;; FPA's exponent overflow: the high byte of its exponent during a calculation
FP_A_OVERFLOW = $2F

;; FPA's exponent, offset by &80; zero when FPA is zero
FP_A_EXPONENT = $30

;; FPA's mantissa, four bytes, most significant first
FP_A_MANTISSA = $31

;; the last line number to list, low byte first
LIST_END = $31

;; FPA's fifth mantissa byte, kept for rounding
FP_A_ROUNDING = $35

;; StrA's length: the number of characters at <STRING_BUFFER>
STRING_LENGTH = $36

;; the address of the array's value, while an element is found
ARRAY_ADDRESS = $37

;; P% before the statement, the address it is assembled for, which the listing shows
ASSEMBLER_ADDRESS = $37

;; the control block: first, the address of the file name, ending with a return
FILE_BLOCK = $37

;; points one byte before the token of the FN or PROC being called; its name follows
FN_PROC_NAME = $37

;; the format being used, one of the NUMBER_FORMAT_ values
FORMAT_TYPE = $37

;; the control block: first, the address to put the line at
LINE_INPUT_BLOCK = $37

;; RENUMBER's pointer to the line number at the start of a line of the program
RENUMBER_LINE = $37

;; bit 7 set when a product or quotient is negative
RESULT_SIGN = $37

;; the token <PRINT_CHARACTER_OR_TOKEN> is looking for
SEARCH_TOKEN = $37

;; the control block SOUND and ENVELOPE build for OSWORD, &37-&44
SOUND_BLOCK = $37

;; the tokeniser's pointer to the character it is looking at; Y stays zero
TOKENISE_TEXT = $37

;; the name being looked up, less one: its first character is at VARIABLE_NAME+1
VARIABLE_NAME = $37

;; a pointer and work bytes the routines share, &37-&3A
WORK = $37

;; bit 7 set when a dividend is negative, and so its remainder
DIVIDEND_SIGN = $38

;; the number of significant digits still to put in the string
FORMAT_DIGITS = $38

;; a pointer to the keyword table entry being compared
SEARCH_ENTRY = $38

;; the element's index so far, popped from BASIC's stack: four bytes
ARRAY_INDEX = $39

;; the number of bytes the statement assembles, or &FF for EQUS's string
ASSEMBLER_COUNT = $39

;; DELETE's last line number, two bytes
DELETE_LAST = $39

;; the dividend, four bytes, shifted out as the quotient is shifted in
DIVIDE_QUOTIENT = $39

;; the load address, four bytes, low byte first
FILE_BLOCK_LOAD = $39

;; the offset from FN_PROC_NAME of the name's last character
FN_PROC_NAME_END = $39

;; the tokeniser's pointer into the keyword table, or into the line it moves
KEYWORD_POINTER = $39

;; the most characters the line may have
LINE_INPUT_MAX_LENGTH = $39

;; the multiplier, two bytes, shifted out a bit at a time
MULTIPLY_FACTOR = $39

;; RENUMBER's next new line number, two bytes, low byte first
RENUMBER_NUMBER = $39

;; the offset from <VARIABLE_NAME> of the name's last character
VARIABLE_NAME_END = $39

;; where the bytes go, two bytes: P%, or O% with OPT bit 2
ASSEMBLER_DESTINATION = $3A

;; the lowest character code put in the line; lower ones are ignored
LINE_INPUT_LOWEST = $3A

;; &3A-&3B: a block in a variable list, or the link that points to it
LIST_POINTER = $3A

;; the caller's Y, kept while searching
SEARCH_SAVED_Y = $3A

;; FPB: the second floating point accumulator, eight bytes laid out as <FP_A>.
;;
;; Outside the floating point routines its bytes are more work bytes, and the parts name what they keep there: the
;; tokeniser's two flags in &3B and &3C, a pointer in &3A-&3B for walking the variable lists, and <FIND_LINE>'s
;; result, the address of the line it found, in &3D-&3E.
FP_B = $3B

;; FPB's sign: bit 7 set when negative
FP_B_SIGN = $3B

;; the highest character code put in the line
LINE_INPUT_HIGHEST = $3B

;; the FOR loops LIST has seen open, for LISTO's indent
LIST_FOR_DEPTH = $3B

;; a pointer to the text of the line being inserted, in <LINE_BUFFER>
NEW_LINE_TEXT = $3B

;; RENUMBER's pointer into its table of the old line numbers, above <TOP>
RENUMBER_TABLE = $3B

;; The tokeniser's "middle of statement" flag: zero at the start of a statement, &FF in the middle of one.
;;
;; At the start of a statement a `*` ends tokenising, leaving the rest of the line for OSCLI, and a pseudo-variable
;; such as PTR or TIME is given its statement token.
TOKENISE_MIDDLE = $3B

;; while searching the program, points one byte before a DEF's FN or PROC token
DEF_POINTER = $3C

;; FPB's exponent overflow
FP_B_OVERFLOW = $3C

;; &3C-&3D: the next block, which the search alternates with <LIST_POINTER>
LIST_NEXT = $3C

;; the REPEAT loops LIST has seen open, for LISTO's indent
LIST_REPEAT_DEPTH = $3C

;; the tokeniser's line number flag: non-zero while numbers are line numbers
TOKENISE_LINE_NUMBERS = $3C

;; the remainder of a division, four bytes, low byte first
DIVIDE_REMAINDER = $3D

;; the execution address; for a load, its low byte is 0 to load at FILE_BLOCK_LOAD
FILE_BLOCK_EXEC = $3D

;; <FIND_LINE>'s pointer into the program, two bytes
FIND_LINE_POINTER = $3D

;; FPB's exponent, offset by &80
FP_B_EXPONENT = $3D

;; the flag byte of the keyword the tokeniser has just found
KEYWORD_FLAGS = $3D

;; the line number being tokenised, two bytes, low byte first
LINE_NUMBER_VALUE = $3D

;; the product, four bytes, low byte first; <DIVIDE_REMAINDER> is the same bytes
MULTIPLY_PRODUCT = $3D

;; the mnemonic read, packed as `MNEMONIC` packs it, two bytes, low first
PACKED_MNEMONIC = $3D

;; the line <FIND_LINE> found: the address of its length byte, low byte first
TARGET_LINE = $3D

;; FPB's mantissa, four bytes, most significant first
FP_B_MANTISSA = $3E

;; the digits of a number being printed, least significant first, up to eight
DIGIT_BUFFER = $3F

;; DIM's size of one cell of the array it is making
DIM_CELL_SIZE = $3F

;; the parameters and LOCAL variables left to restore after a call
FN_PROC_RESTORE_COUNT = $3F

;; the column the listing's continuation lines of bytes start at
LISTING_INDENT = $3F

;; the length of the line being inserted, as the program stores it
NEW_LINE_LENGTH = $3F

;; <MULTIPLY_SIZE>'s multiplier, two bytes, low byte first
SIZE_MULTIPLIER = $3F

;; for a save, the address of the first byte saved, four bytes
FILE_BLOCK_START = $41

;; FPB's fifth mantissa byte
FP_B_ROUNDING = $42

;; the floating point routines' work bytes, &43-&4A
FP_WORK = $43

;; MULTIPLY_FP_A_UNNORMALISED: FPA's mantissa while it is multiplied, four bytes
MULTIPLIER = $43

;; DIVIDE_FP_A_BY_FP_B: the quotient's four bytes as they are made
QUOTIENT = $43

;; for a save, the address after the last byte saved, four bytes
FILE_BLOCK_END = $45

;; READ_NUMBER: nonzero once the number's decimal point has been read
NUMBER_POINT_SEEN = $48

;; EVALUATE_CONTINUED_FRACTION: the coefficients still to add
SERIES_COUNT = $48

;; the power of ten the number is scaled by: its exponent in E notation
FORMAT_EXPONENT = $49

;; READ_NUMBER: the power of ten the digits read must be multiplied by
NUMBER_SCALE = $49

;; FRACTIONAL_PART: the low byte of the integer nearest FPA, signed
NEAREST_INTEGER = $4A

;; SIN, COS and TAN: the quarter turns taken off the angle; bits 0 and 1 count
QUADRANT = $4A

;; a pointer to a packed real number the floating point routines load or store
FP_POINTER = $4B

;; the arguments still to be given to parameters
FN_PROC_ARGUMENTS_LEFT = $4D

;; the file handle INPUT# reads from
INPUT_FILE_HANDLE = $4D

;; bit 7: print a ? before reading; bit 6: INPUT LINE
INPUT_FLAGS = $4D

;; &FF outside quotes, where tokens are expanded; &00 inside a string
LIST_QUOTE_FLAG = $4D

;; <EVALUATE_CONTINUED_FRACTION>'s pointer to its table of coefficients
SERIES_POINTER = $4D

;; the number of parameters, the variables to restore after the call
FN_PROC_PARAMETER_COUNT = $4E

;; The number of digits @% asked for, kept while <FORMAT_DIGITS> is worked out; later, the number of digits still to
;; come before the decimal point.
FORMAT_POINT = $4E

;; the offset in the typed line of the next field, &FF to read a new line
INPUT_FIELD = $4E

;; @%: PRINT's number format and field width
AT_PERCENT = $0400

;; The base the heads of the variable lists are indexed from: the list of the names starting with the character C
;; has its head at LIST_HEAD_BASE + 2 * C.
;;
;; The PROC and FN lists' heads are in the same page, so the search and link routines take a head as its low byte.
;; See: <VARIABLE_LISTS>, <PROC_LIST>, <FN_LIST>
LIST_HEAD_BASE = $0400

;; The resident integer variables, four bytes each: @% at &0400, then A% to Z%.
;;
;; A% to Z% survive NEW, RUN and BREAK, since BASIC clears only the heap. @%, PRINT's number format, survives NEW
;; and RUN, but BASIC sets it back to &0000090A when it starts again after BREAK.
RESIDENT_INTEGERS = $0400

;; @%'s second byte: the number of digits, or of decimal places in fixed format
AT_PERCENT_DIGITS = $0401

;; @%'s third byte: the format, one of the NUMBER_FORMAT_ values
AT_PERCENT_FORMAT = $0402

;; @%'s top byte: STR$ formats numbers with @% when it is not zero
STR_USES_AT_PERCENT = $0403

;; A%: CALL and USR load A from its low byte
A_PERCENT = $0404

;; C%: CALL and USR load the carry from its bit 0
C_PERCENT = $040C

;; O%: where the assembler puts the code when OPT bit 2 is set
O_PERCENT = $043C

;; P%: the address the assembler is assembling for
P_PERCENT = $0440

;; X%: CALL and USR load X from its low byte
X_PERCENT = $0460

;; Y%: CALL and USR load Y from its low byte
Y_PERCENT = $0464

;; a packed real number the floating point routines keep
FP_TEMP_1 = $046C

;; a second packed real number the floating point routines keep
FP_TEMP_2 = $0471

;; a third packed real number the floating point routines keep
FP_TEMP_3 = $0476

;; a fourth packed real number the floating point routines keep
FP_TEMP_4 = $047B

;; The heads of the variable lists, a word for each character a name can start with, from &40 (@) to &7A (z).
;;
;; Each list links the variables whose names start with that character, in the order they were made. The words
;; for the characters a name cannot start with are not used, and two of them hold the PROC and FN lists.
;; See: <PROC_LIST>, <FN_LIST>
VARIABLE_LISTS = $0480

;; the top entry, indexed by <FOR_LEVEL>, which points past it
TOP_FOR_ENTRY = $04F1

;; the head of the list of PROCs found so far
PROC_LIST = $04F6

;; the head of the list of FNs found so far
FN_LIST = $04F8

;; The FOR stack: 15 bytes for each open FOR loop, ten at most.
;;
;; Each entry holds the control variable's address and type (3 bytes), the STEP (5), the limit (5) and the address
;; in the program to loop back to (2). <FOR_LEVEL> is the offset of the next free entry.
FOR_STACK = $0500

;; the low bytes of the addresses UNTIL loops back to, 20 at most
REPEAT_STACK_LOW = $05A4

;; the high bytes of the addresses UNTIL loops back to
REPEAT_STACK_HIGH = $05B8

;; the low bytes of the addresses RETURN returns to, 26 at most
GOSUB_STACK_LOW = $05CC

;; the high bytes of the addresses RETURN returns to
GOSUB_STACK_HIGH = $05E6

;; the number of parameters, followed by three bytes for each
CALL_PARAMETER_COUNT = $0600

;; StrA: the string accumulator's characters, <STRING_LENGTH> of them
STRING_BUFFER = $0600

;; the offset of the last byte CALL has written in the block
CALL_BLOCK_OFFSET = $06FF

;; the line being typed or read, ending with a carriage return
LINE_BUFFER = $0700

;; The language entry: starts BASIC when the MOS selects it as the current language.
;;
;; The MOS enters a language here with a JMP and a code in A; <LANGUAGE_START_UP>, the only code a BBC Micro sends,
;; starts BASIC at <BASIC_START>, and any other code returns. The paged ROM header gives a service entry at &8003,
;; but BASIC has none: its type byte's bit 7 is clear, so the MOS never calls it, and &8003 is the middle of the BEQ.
;; In: A = the reason for the call
;; See: <BASIC_START>, <LANGUAGE_ENTRY>
BASIC_ENTRY = $8000

;; The ROM type, &60: a language with a Tube relocation address, and no service entry.
;;
;; Bit 7 is clear because BASIC has no service entry; the MOS takes a ROM without one to be BASIC.
;; See: <ROM_TYPE>
BASIC_ROM_TYPE = $8006

;; The offset from &8000 of <BASIC_COPYRIGHT>, the zero before "(C)" that the MOS checks to recognise a paged ROM.
;; See: <COPYRIGHT_OFFSET>
BASIC_COPYRIGHT_OFFSET = $8007

;; The binary version number: 1 for BASIC II (BASIC I has 0). The MOS ignores it.
BASIC_VERSION = $8008

;; The ROM's title, "BASIC", which the MOS prints when it selects the language; the zero at the start of
;; <BASIC_COPYRIGHT> ends it.
;; See: <ROM_TITLE>
BASIC_TITLE = $8009

;; The copyright string: a zero, "(C)1982 Acorn", a line feed and a carriage return, and a zero to end it.
;;
;; The MOS finds it from <BASIC_COPYRIGHT_OFFSET> and checks its zero and "(C)" to recognise the ROM.
BASIC_COPYRIGHT = $800E

;; The second processor relocation address, four bytes after the copyright string's zero: &00008000.
;;
;; <ROM_TYPE_RELOCATION> says it is there. When a second processor is fitted, the MOS copies the language across the
;; Tube to this address; BASIC runs at &8000 there too, so it needs no relocating.
BASIC_RELOCATION_ADDRESS = $801F

;; Sets BASIC up when the MOS starts it as the language, then starts it with no program, as NEW.
;;
;; It runs once each time BASIC is entered, after any BREAK as well as at power on: HIMEM is set to the bottom of
;; screen memory and PAGE to OSHWM, LISTO to 0, WIDTH to &FF (no wrapping) and @% to &0000090A, PRINT's general
;; format with nine digits in a field of ten. RND's seed survives a BREAK; only if it is all zero, which would never
;; change, is it seeded with the letters "ARW". BRKV is pointed at <BRK_HANDLER>, so that errors come to BASIC.
;; Out: HIMEM, PAGE_HIGH, LISTO, WIDTH, AT_PERCENT..AT_PERCENT+3, RANDOM, BRKV
;; See: <COLD_START>
BASIC_START = $8023

BASIC_START_SEEDED = $8063

;; The keyword table: each keyword's text, its token and the flags that tell the tokeniser how to treat what follows.
;;
;; Each entry is a `KEYWORD`. The text ends at the token, which has bit 7 set, and the flags follow it.
;;
;; <TOKENISE_LINE> compares the text with each entry in turn, giving up when the entries' first letter passes the
;; text's or after WIDTH's entry, so the order matters:
;; - A keyword matches when its whole text does, so a longer keyword comes before one it starts with: ENDPROC before
;;   END, GET$ before GET, INKEY$ before INKEY.
;; - An abbreviation, some letters and a full stop, matches the first keyword in the table that starts with them, so
;;   the most used comes first: P. is PRINT, not PAGE.
;; - The five entries after WIDTH, the tokens PTR, PAGE, TIME, LOMEM and HIMEM have at the start of a statement, are
;;   never searched: the tokeniser makes those tokens from the functions' with <KEYWORD_PSEUDO_VARIABLE>. They are
;;   there for <PRINT_CHARACTER_OR_TOKEN>, which lists a token by searching the whole table for it.
;;
;; The tokens &8D (a line number) and &CE (unused) have no entry.
;; See: <TOKENISE_LINE>, <PRINT_CHARACTER_OR_TOKEN>
KEYWORD_TABLE = $8071

;; <TOKEN_ROUTINES_LOW>, indexed by the token itself
ROUTINE_LOW_BY_TOKEN = $82DF

;; <TOKEN_ROUTINES_HIGH>, indexed by the token itself
ROUTINE_HIGH_BY_TOKEN = $8351

;; The low bytes of the routines the tokens &8E-&FF run, one for each token, from OPENIN's.
;;
;; The functions, &8E-&C5, run from <EVALUATE_FACTOR>, the statements, &CF-&FF, from the statement loop at
;; <EXECUTE_STATEMENT>, and the commands, &C6-&CD, only at the start of a line typed in immediate mode, from
;; <EXECUTE_LINE_RUN>. All three jump through <DISPATCH_TOKEN>, which indexes the tables with the token itself, through
;; <ROUTINE_LOW_BY_TOKEN> and <ROUTINE_HIGH_BY_TOKEN>, the tables' addresses less &8E. A function returns its value in
;; the accumulators, with its type in A; a statement goes back to the loop through <CONTINUE_EXECUTION>.
;;
;; Some tokens share a routine: DATA, DEF and REM run <SKIP_LINE>, since none does anything when it is reached, and
;; &CE, which no keyword has, runs <SYNTAX_ERROR>. TO, which is not a function, runs <TOP_FUNCTION>, which reads TO
;; followed by P as TOP.
;; See: <TOKEN_ROUTINES_HIGH>
TOKEN_ROUTINES_LOW = $836D

;; The high bytes of the routines the tokens &8E-&FF run, laid out as <TOKEN_ROUTINES_LOW>.
;; See: <TOKEN_ROUTINES_LOW>
TOKEN_ROUTINES_HIGH = $83DF

;; The low bytes of the packed mnemonics, from BRK's, numbered from 1.
;;
;; <ASSEMBLE_INSTRUCTION> searches it backwards, from EQU's entry at X = &3A down to BRK's at X = 1, reading
;; MNEMONIC_LOW-1,x, so that the byte before the table, the last of <TOKEN_ROUTINES_HIGH>, is never read. When the low
;; byte matches, it compares the high byte in <MNEMONIC_HIGH>.
;; See: `MNEMONIC`, `ASSEMBLER_MNEMONICS`
MNEMONIC_LOW = $8451

;; The high bytes of the packed mnemonics, laid out as <MNEMONIC_LOW>.
;; See: <MNEMONIC_LOW>
MNEMONIC_HIGH = $848B

;; The base opcodes of the mnemonics, laid out as <MNEMONIC_LOW>, which the assembler adds an addressing mode's
;; offset to.
;;
;; OPT and EQU have no entry: their numbers would read the first two bytes of <ASSEMBLER_EXIT>, which follows, and
;; <ASSEMBLE_INSTRUCTION> does put one of those in <OPCODE>, but OPT stores nothing and EQU overwrites it.
;; See: `ASSEMBLER_MNEMONICS`
MNEMONIC_OPCODES = $84C5

;; ]: leaves the assembler and goes on running the statements after it.
;;
;; OPT is set back to &FF, its value outside the assembler. Its bit 1 is set, so an unknown variable is an error;
;; inside the assembler, with bit 1 clear, an unknown variable reads as P% instead (see <EVALUATE_FACTOR_UNKNOWN>).
;; See: <ASSEMBLER_START>
ASSEMBLER_EXIT = $84FD

;; [: assembles the statements that follow, up to ], listing each as OPT asks.
;;
;; The statement loop comes here from <STATEMENT_NOT_VARIABLE> when a statement starts with [. OPT starts at 3, which
;; lists the code and reports errors, until an OPT statement changes it. An assembler statement runs to a colon or the
;; end of the line, and is empty, a comment after \, a label (. and a variable name, set to P%), an instruction, or OPT
;; or EQU; a label may be followed by any of the others. Anything after an instruction's operand is skipped, so a
;; comment can follow it without a \. At the end of a program line the assembler goes on to the next line; at the end of
;; a line typed in immediate mode it goes back to <IMMEDIATE_MODE>.
;;
;; With OPT bit 0 set, each statement is listed: P% before it in hexadecimal, the bytes it assembled, three to a line,
;; padded so that the text starts in the same column, then the statement's text, with its tokens printed as keywords.
;; The bytes listed are read back from where they were put, at P% or at O%.
;;
;; Errors: those of <ASSEMBLE_INSTRUCTION>
;; Entry: ASSEMBLER_NEXT_STATEMENT = assembles the next statement, at PTR_A_OFFSET in the text at PTR_A
ASSEMBLER_START = $8504

ASSEMBLER_NEXT_STATEMENT = $8508

ASSEMBLER_LIST_COUNT = $8536

ASSEMBLER_LIST_BYTE_LOOP = $853C

ASSEMBLER_LIST_INDENT = $8544

ASSEMBLER_LIST_BYTE = $854C

ASSEMBLER_LIST_PAD = $8556

ASSEMBLER_LIST_TEXT = $8565

ASSEMBLER_LIST_TEXT_LOOP = $8567

ASSEMBLER_LIST_CHARACTER = $8571

ASSEMBLER_LIST_COLON = $8577

ASSEMBLER_LIST_END = $857B

ASSEMBLER_SKIP_STATEMENT = $857E

ASSEMBLER_SKIP_LOOP = $8581

ASSEMBLER_STATEMENT_END = $858C

ASSEMBLER_NEXT_LINE = $859F

ASSEMBLER_CONTINUE = $85A2

;; Assembles a statement that starts with a label: sets the variable named after the . to P%, then assembles the
;; rest of the statement.
;;
;; The variable is made if it does not exist yet. Falls into <ASSEMBLE_INSTRUCTION>.
;; In: PTR_A = the text, PTR_A_OFFSET = the offset of the label's name, after the .
;; Errors: "Syntax error", when the label is not a variable, or is a string variable
ASSEMBLE_LABEL = $85A5

;; Assembles one assembler statement: reads its mnemonic and operand and stores the bytes they make.
;;
;; A colon, carriage return or \ (a comment) assembles nothing; a . is a label, for <ASSEMBLE_LABEL>. Otherwise up to
;; three letters are read and packed as `MNEMONIC` packs them, and the packed value is looked for in
;; <MNEMONIC_LOW> and <MNEMONIC_HIGH>. AND, EOR and OR are tokens in the text, so a token is taken as the mnemonic
;; with the same letters, OR only when A follows it. The mnemonic's number in X picks the routine that reads the
;; operand, each of which adds an addressing mode's offset to the base opcode in <OPCODE> and stores the
;; instruction. The implied instructions, numbers below MNEMONIC_BCC, fall into <ASSEMBLER_STORE> as they are.
;; In: PTR_A = the text, PTR_A_OFFSET = the offset of the statement
;; Out: P_PERCENT = moved past the bytes, O_PERCENT = moved past them too with OPT bit 2, PTR_A_OFFSET = past the
;;   operand, ASSEMBLER_ADDRESS = P% before the bytes, ASSEMBLER_COUNT = their number,
;;   ASSEMBLER_DESTINATION = where they were put
;; Errors: "Syntax error", for an unknown mnemonic, and those of the operand routines after it
;; Entry: ASSEMBLE_INSTRUCTION_SYNTAX_ERROR = raises Syntax error
ASSEMBLE_INSTRUCTION = $85BA

ASSEMBLE_INSTRUCTION_LETTER = $85D5

ASSEMBLE_INSTRUCTION_PACK = $85E6

ASSEMBLE_INSTRUCTION_SEARCH = $85F1

ASSEMBLE_INSTRUCTION_SEARCH_LOOP = $85F5

ASSEMBLE_INSTRUCTION_NEXT = $8601

ASSEMBLE_INSTRUCTION_SYNTAX_ERROR = $8604

ASSEMBLE_INSTRUCTION_TOKEN = $8607

ASSEMBLE_INSTRUCTION_FOUND = $8620

;; Stores the instruction or data the statement assembled at P%, or at O% with OPT bit 2, and moves P% (and O%) on.
;;
;; The bytes come from <OPCODE> and up to three bytes after it, IntA's low bytes (all four for EQUD), or for EQUS
;; from <STRING_BUFFER>.
;; Before storing them it sets <ASSEMBLER_ADDRESS>, <ASSEMBLER_COUNT> and <ASSEMBLER_DESTINATION> for the listing,
;; even when there are none. EQU (at <ASSEMBLE_EQU_STORE>) comes here too.
;; In: Y = the number of bytes, 0-4, or &FF for StrA's string, OPCODE..OPCODE+3 = the bytes, OPCODE first
;; Out: P_PERCENT, O_PERCENT, ASSEMBLER_ADDRESS, ASSEMBLER_COUNT, ASSEMBLER_DESTINATION
;; Uses: A, X, Y
ASSEMBLER_STORE = $862B

ASSEMBLER_STORE_DESTINATION = $8643

ASSEMBLER_STORE_LOOP = $8650

ASSEMBLER_STORE_BYTE = $865B

ASSEMBLER_STORE_OFFSET = $8665

ASSEMBLER_STORE_NEXT = $866F

ASSEMBLER_STORE_DONE = $8672

;; Assembles a branch, BCC to BVS, with its operand: the destination's address, as a byte relative to the next
;; instruction.
;;
;; A destination more than 128 bytes back or 127 forward is error 1, "Out of range", unless OPT is 0 or 1; then the
;; offset is assembled as 0, so that a first pass can run before every label is known. OPT 4 and 5 still report
;; it, since the test is on OPT's bits 1 and 2 together. Numbers from <MNEMONIC_AND> go on to <ASSEMBLE_GROUP_ONE>.
;; In: X = the mnemonic's number, OPCODE = the branch
;; Errors: "Out of range"
ASSEMBLE_BRANCH = $8673

ASSEMBLE_BRANCH_OUT_OF_RANGE = $8691

ASSEMBLE_BRANCH_IGNORE = $86A5

ASSEMBLE_BRANCH_OFFSET = $86A6

;; Stores the opcode and the low byte of IntA, an instruction with a one-byte operand.
;;
;; The branch's range checks, for <ASSEMBLE_BRANCH>, follow it.
;; In: OPCODE = the opcode, INT_A = the operand
;; See: <ASSEMBLER_STORE>
STORE_TWO_BYTES = $86A8

ASSEMBLE_BRANCH_BACKWARD = $86AD

ASSEMBLE_BRANCH_FORWARD = $86B2

;; Assembles AND, EOR, ORA, ADC, CMP, LDA or SBC with its operand, any addressing mode but implied.
;;
;; # is the immediate form; any other operand goes to <ASSEMBLE_GROUP_ONE_MEMORY>, as STA's does. Numbers from
;; <MNEMONIC_ASL> go on to <ASSEMBLE_STA>.
;; In: X = the mnemonic's number, OPCODE = its (zp,X) form
ASSEMBLE_GROUP_ONE = $86B7

;; Assembles an immediate operand: the expression after the #, which should be a byte.
;;
;; Only IntA's second byte is checked; its top two are ignored, so #&10000 assembles as #0 rather than raising "Byte".
;; In: OPCODE = the immediate form
;; Errors: "Byte", when IntA's second byte is not zero
;; Entry: ASSEMBLE_BYTE_OPERAND = stores OPCODE and IntA's low byte, checking only its second byte;
;;   ASSEMBLE_BYTE_ERROR = raises "Byte"
ASSEMBLE_IMMEDIATE = $86C5

ASSEMBLE_BYTE_OPERAND = $86C8

ASSEMBLE_BYTE_ERROR = $86CC

;; Assembles STA with its operand: any of ORA's addressing modes but immediate.
;;
;; Numbers above STA's go on to <ASSEMBLE_SHIFT>.
;;
;; From ASSEMBLE_GROUP_ONE_MEMORY it reads the operand of any of these instructions: ( starts (zp,X) or (zp),Y, and
;; anything else is an address, for <ASSEMBLE_GROUP_ONE_ADDRESS>.
;; In: X = the mnemonic's number, OPCODE = the (zp,X) form
;; Errors: "Index", for an indirect operand of another form, and "Byte", for an indirect address above 255
;; Entry: ASSEMBLE_GROUP_ONE_MEMORY = reads the operand of any of them, with its first character in A
ASSEMBLE_STA = $86D3

ASSEMBLE_GROUP_ONE_MEMORY = $86DA

ASSEMBLE_INDEXED_INDIRECT = $86FB

;; Raises error 3, "Index": an indexed or indirect operand the instruction cannot have.
ASSEMBLE_INDEX_ERROR = $870D

;; Assembles the address operand of ORA to SBC or STA: zero page or absolute, and indexed by X or Y.
;;
;; A zero page address indexed by Y is assembled as absolute, since these instructions have no zp,Y form.
;; In: OPCODE = the (zp,X) form
;; Errors: "Index", after a comma with neither X nor Y
ASSEMBLE_GROUP_ONE_ADDRESS = $8715

;; Adds 8 to the opcode and stores it with the two-byte address in IntA.
;;
;; Adding 8 makes a zero page form absolute, and makes the (zp),Y form of ORA to SBC and STA their abs,Y form.
;; In: OPCODE = the opcode less 8, INT_A = the address
ASSEMBLE_ABSOLUTE = $872F

;; Adds 4 to the opcode, then stores it with the address in IntA, as zero page when the address is below 256 and as
;; absolute, 8 higher, when it is not.
;; In: OPCODE = the zero page form less 4, INT_A = the address
;; Entry: ASSEMBLE_ADDRESS_SIZE = does not add the 4
ASSEMBLE_ADDRESS = $8735

ASSEMBLE_ADDRESS_SIZE = $8738

;; Assembles ASL, LSR, ROL, ROR, DEC or INC with its operand: A for the shifts, or zero page or absolute, indexed by
;; X or not.
;;
;; An operand that starts with A is the accumulator, whatever follows. Numbers from <MNEMONIC_CPX> go on to
;; <ASSEMBLE_COMPARE_INDEX>.
;; In: X = the mnemonic's number, OPCODE = the zero page form
;; Errors: "Index", after a comma with no X
ASSEMBLE_SHIFT = $873F

ASSEMBLE_SHIFT_ADDRESS = $8750

ASSEMBLE_SHIFT_ACCUMULATOR = $8767

;; Assembles CPX or CPY with an immediate, zero page or absolute operand, or BIT with a zero page or absolute one.
;;
;; Numbers from <MNEMONIC_JMP> go on to <ASSEMBLE_JUMP>.
;; In: X = the mnemonic's number, OPCODE = the immediate form, or &20 for BIT
ASSEMBLE_COMPARE_INDEX = $876E

ASSEMBLE_COMPARE_INDEX_UNREAD = $8780

ASSEMBLE_COMPARE_INDEX_ADDRESS = $8782

;; Assembles JMP or JSR with an absolute address, or JMP with an indirect one in brackets.
;;
;; Numbers from <MNEMONIC_LDX> go on to <ASSEMBLE_LOAD_STORE_INDEX>.
;; In: X = the mnemonic's number, OPCODE = the absolute form
;; Errors: "Index", when the indirect address's ) is missing
;; Entry: ASSEMBLE_THREE_BYTES = stores OPCODE and the two bytes of IntA; ASSEMBLE_JUMP_STORE = stores Y bytes
ASSEMBLE_JUMP = $8788

ASSEMBLE_JUMP_ADDRESS = $8797

ASSEMBLE_THREE_BYTES = $879A

ASSEMBLE_JUMP_STORE = $879C

ASSEMBLE_JUMP_INDIRECT = $879F

;; Assembles LDX, LDY, STX or STY with its operand, which may be indexed by the other index register.
;;
;; The index register is the mnemonic's last letter with its bit 0 changed, Y for LDX and STX, X for LDY and STY,
;; and is compared by its low five bits, so either case will do. LDX and LDY take immediate, zero page and absolute
;; operands, indexed or not; STX and STY take zero page and absolute ones, indexed only on zero page. Numbers from
;; <MNEMONIC_OPT> go on to <ASSEMBLE_DIRECTIVE>.
;; In: X = the mnemonic's number, OPCODE = the immediate form for LDX and LDY, the zero page form for STX and STY
;; Errors: "Index", when the index is the wrong register, and "Byte", for STX or STY indexed above 255
ASSEMBLE_LOAD_STORE_INDEX = $87B2

ASSEMBLE_LOAD_INDEX_ADDRESS = $87CC

ASSEMBLE_LOAD_INDEX_INDEXED = $87DE

ASSEMBLE_LOAD_INDEX_ERROR = $87ED

ASSEMBLE_STORE_INDEX = $87F0

ASSEMBLE_STORE_INDEX_SIZE = $8810

;; Assembles OPT, which sets the assembler's options from its operand, or EQU, at <ASSEMBLE_EQU>.
;;
;; OPT assembles no bytes, but goes through <ASSEMBLER_STORE> so that the statement is listed with P%.
;; In: X = the mnemonic's number, zero = set for OPT
ASSEMBLE_DIRECTIVE = $8813

;; Evaluates an expression at PTRA as an integer, and moves PTRA past it.
;;
;; A real result is converted to an integer; a string is a "Type mismatch".
;; Out: INT_A = the integer, PTR_A_OFFSET = just past the expression
;; Uses: A, X, Y, PTR_B, PTR_B_OFFSET
;; Entry: SET_PTR_A_OFFSET_FROM_B = only moves PTRA's offset to PTRB's
EVALUATE_INTEGER_A = $8821

SET_PTR_A_OFFSET_FROM_B = $8827

;; Adds 16 to <OPCODE>, moving it four columns along the 6502's opcode table to another addressing mode.
;;
;; It calls <ADD_8_TO_OPCODE> and then falls into it, as that does with <ADD_4_TO_OPCODE>, so 4 is added four times.
;; Uses: A
;; Entry:
;;   ADD_8_TO_OPCODE = adds 8
;;   ADD_4_TO_OPCODE = adds 4
ADD_16_TO_OPCODE = $882C

ADD_8_TO_OPCODE = $882F

ADD_4_TO_OPCODE = $8832

;; Assembles EQUB, EQUW, EQUD or EQUS: puts a byte, a word, a double word or a string into the code.
;;
;; The assembler has read "EQU"; this reads the letter after it. A number is evaluated as an integer, moved down a byte
;; so that its bytes start at <OPCODE>, and stored low byte first as an instruction's bytes are. A string is stored
;; from <STRING_BUFFER>. It raises "Syntax error" for any other letter, and "Type mismatch" when EQUS's expression is
;; not a string.
;; In: PTR_A, PTR_A_OFFSET = the letter after EQU
;; See: <ASSEMBLER_STORE>
ASSEMBLE_EQU = $883A

ASSEMBLE_EQU_NUMBER = $8858

ASSEMBLE_EQU_STORE = $8864

ASSEMBLE_EQU_MISMATCH = $8867

ASSEMBLE_EQUS = $886A

;; Replaces the start of the text at <TOKENISE_TEXT> with a token, moving the rest of the line down to close the gap.
;;
;; The text being replaced, a keyword or a line number, is Y+1 characters long; the token takes its first byte.
;; In: A = the token, Y = the length of the text it replaces, less one, TOKENISE_TEXT = the text
;; Out: Y = the offset of the carriage return that now ends the line, carry = set
;; Uses: A, KEYWORD_POINTER
REPLACE_WITH_TOKEN = $887C

REPLACE_WITH_TOKEN_LOOP = $888D

;; Tokenises a line number: reads its decimal digits and replaces them with <TOKEN_LINE_NUMBER> and three bytes.
;;
;; The digits are read up to the first character that is not one. A number of 32768 or more is not a line number, and
;; is left as it is. Otherwise the digits are replaced with the token, the rest of the line is moved up three bytes to
;; make room, and the routine falls into <ENCODE_LINE_NUMBER> to write the number after the token.
;; In: A = the first digit, Y = 0, TOKENISE_TEXT = the first digit's address
;; Out:
;;   carry = set when the number was too big and has been left as digits, clear when it was tokenised
;;   TOKENISE_TEXT = the last of the three bytes, when tokenised
;;   Y = 0
;; Uses: A, X, KEYWORD_POINTER, LINE_NUMBER_VALUE
TOKENISE_LINE_NUMBER = $8897

TOKENISE_LINE_NUMBER_DIGIT = $889D

TOKENISE_LINE_NUMBER_TOO_BIG = $88D5

TOKENISE_LINE_NUMBER_INSERT = $88DA

TOKENISE_LINE_NUMBER_OPEN_GAP = $88EC

;; Writes a line number as the three bytes that follow <TOKEN_LINE_NUMBER>, and moves the text pointer to the last.
;;
;; Each byte keeps six bits of the number, with bits 7 and 6 set to %01 so that it lies in &40-&7F, where it can be
;; neither a token nor a control character such as the carriage return that ends a line:
;;
;; - the first byte holds the top two bits of each byte of the number: bit 5 is bit 7 of the low byte, bit 4 bit 6
;;   inverted, bit 3 bit 7 of the high byte and bit 2 bit 6 inverted;
;; - the second byte holds the low six bits of the low byte;
;; - the third byte holds the low six bits of the high byte.
;;
;; The two inverted bits are those that the decoder, <GET_LINE_NUMBER>, shifts into bit 6 before it exclusive-ORs them
;; with the second and third bytes, whose bit 6 is always set. Line 10 becomes &8D &54 &4A &40. Bit 7 of the number
;; must be clear: line numbers are less than 32768. RENUMBER uses this to rewrite the numbers in place.
;; In: LINE_NUMBER_VALUE = the line number, TOKENISE_TEXT,Y = the third byte (the token is at Y-3)
;; Out: TOKENISE_TEXT = advanced by three, Y = 0, carry = clear
;; Uses: A
ENCODE_LINE_NUMBER = $88F5

;; Returns with carry clear: shared by the character tests below.
;; Out: carry = clear
RETURN_CARRY_CLEAR = $8924

;; Tests whether a character can be part of a variable's name: a letter, a digit, `_` or the pound sign.
;;
;; The characters &5F-&7A count, so lower case letters, `_` and the pound sign (&60) do.
;; In: A = the character
;; Out: carry = set when it can be part of a name
;; Keeps: A, X, Y
;; Entry: IS_DIGIT = tests for a digit only
IS_NAME_CHARACTER = $8926

IS_DIGIT = $8936

IS_NAME_CHARACTER_YES = $893C

;; Tests whether a character can be part of a number: a digit or a decimal point.
;; In: A = the character
;; Out: carry = set for a digit or a point
;; Keeps: A, X, Y
IS_DIGIT_OR_POINT = $893D

;; Reads the byte at <WORK> and moves WORK on by one.
;;
;; The tokeniser steps through a line by moving WORK, with Y kept at zero; SET_ERL and PRINT_INLINE step through text
;; the same way.
;; In: WORK = the byte, Y = 0
;; Out: A = the byte
;; Keeps: X, Y
;; Entry: ADVANCE_WORK = only moves WORK on
READ_AND_ADVANCE_WORK = $8942

ADVANCE_WORK = $8944

ADVANCE_WORK_DONE = $894A

;; Moves <WORK> on by one and reads the byte it then points to.
;; In: Y = 0
;; Out: A = the byte, negative = its bit 7, zero = set for a zero byte
;; Keeps: X, Y
ADVANCE_WORK_AND_READ = $894B

;; Tokenises a line from the start of a statement, with line numbers left as they are.
;; Inherit: <TOKENISE_LINE>
;; Entry: TOKENISE_WITHOUT_LINE_NUMBERS = keeps TOKENISE_MIDDLE as it is; Y must be zero
TOKENISE_STATEMENT = $8951

TOKENISE_WITHOUT_LINE_NUMBERS = $8955

;; Tokenises a line in place: replaces each keyword with its token, and each line number after a keyword that takes
;; one with <TOKEN_LINE_NUMBER> and three bytes.
;;
;; The line is read with <TOKENISE_TEXT> moving along it and Y kept at zero, up to its carriage return. Two flags
;; carry the state: <TOKENISE_MIDDLE>, clear at the start of a statement, and <TOKENISE_LINE_NUMBERS>, set while a
;; number is a line number.
;;
;; - Spaces and commas are passed over, leaving the state as it is, so "GOTO 10, 20" (ON ... GOTO) tokenises both.
;; - A hexadecimal number after `&` and a string in quotes are passed over whole.
;; - A colon starts a new statement and clears both flags.
;; - At the start of a statement, a `*` ends tokenising, leaving the command for OSCLI.
;; - A number is tokenised by <TOKENISE_LINE_NUMBER> while TOKENISE_LINE_NUMBERS is set, leaving the state as it is.
;;   Any other number, or one too big to be a line number, is passed over, and puts the tokeniser in the middle of a
;;   statement with line numbers off.
;; - A word starting with a capital from A to W is looked up in the keyword table, which is in alphabetical order of
;;   first letters, with each keyword followed by its token and a flag byte. An abbreviation, a keyword's first letters
;;   and a full stop, matches the first entry in the table it fits. A word that is not a keyword, or that starts with
;;   X, Y, Z or a small letter, is a name, and is passed over whole so that no keyword is found inside it.
;; - Any other character puts the tokeniser in the middle of a statement, with line numbers off.
;;
;; When a keyword is found its flag byte steers what happens, the bits taken in this order:
;;
;; - <KEYWORD_CONDITIONAL>, bit 0: if a letter, digit, `_` or £ follows, the word is a name, not this keyword, and
;;   is passed over whole (so TIMER is a variable);
;; - <KEYWORD_PSEUDO_VARIABLE>, bit 6: at the start of a statement, the token is &40 higher, giving PTR, PAGE, TIME,
;;   LOMEM and HIMEM their statement tokens;
;; - <KEYWORD_MID_STATEMENT>, bit 1: the middle of a statement follows, with line numbers off;
;; - <KEYWORD_START_STATEMENT>, bit 2: the start of a statement follows (after THEN and ELSE, say), with line numbers
;;   off;
;; - <KEYWORD_SKIP_NAME>, bit 3: a name follows, which is passed over (FN and PROC);
;; - <KEYWORD_LINE_NUMBERS>, bit 4: line numbers follow (GOTO, GOSUB, RESTORE, THEN, AUTO, LIST and others); this
;;   comes after bits 1 and 2, so THEN can set both bits 2 and 4;
;; - <KEYWORD_REST_OF_LINE>, bit 5: tokenising stops, leaving the rest of the line as it is (REM and DATA).
;; In: TOKENISE_TEXT = the line, Y = 0, TOKENISE_MIDDLE = the state to start in, TOKENISE_LINE_NUMBERS = likewise
;; Out: TOKENISE_TEXT = where tokenising stopped, Y = 0
;; Uses: A, X, KEYWORD_POINTER, KEYWORD_FLAGS, LINE_NUMBER_VALUE
;; See: <KEYWORD_TABLE>, <IMMEDIATE_MODE>
TOKENISE_LINE = $8957

TOKENISE_NEXT = $8961

TOKENISE_NOT_SPACE = $8966

TOKENISE_HEX_LOOP = $896A

TOKENISE_NOT_HEX = $897C

TOKENISE_STRING_LOOP = $8980

TOKENISE_NOT_STRING = $898C

TOKENISE_NOT_COLON = $8996

TOKENISE_NOT_STAR = $89A3

TOKENISE_SKIP_NUMBER = $89B5

TOKENISE_OPERAND_DONE = $89C2

TOKENISE_LATE_LETTER = $89CB

TOKENISE_SKIP_NAME = $89D0

TOKENISE_SKIP_NAME_LOOP = $89D2

TOKENISE_NOT_NUMBER = $89DF

TOKENISE_SYMBOL = $89E3

TOKENISE_NEXT_FAR = $89E9

TOKENISE_WORD = $89EC

TOKENISE_KEYWORD_ENTRY = $89F8

TOKENISE_KEYWORD_MATCH = $89FE

TOKENISE_KEYWORD_SKIP = $8A0D

TOKENISE_KEYWORD_ABBREVIATED = $8A18

TOKENISE_KEYWORD_FIND_TOKEN = $8A19

TOKENISE_KEYWORD_NEXT = $8A25

TOKENISE_KEYWORD_RETRY = $8A30

TOKENISE_KEYWORD_FOUND = $8A37

TOKENISE_KEYWORD_ACCEPT = $8A48

TOKENISE_KEYWORD_INSERT = $8A54

TOKENISE_FLAG_START = $8A66

TOKENISE_FLAG_FN_PROC = $8A6D

TOKENISE_FN_PROC_NAME = $8A72

TOKENISE_FN_PROC_NAME_END = $8A7F

TOKENISE_FLAG_LINE_NUMBERS = $8A81

TOKENISE_FLAG_REM = $8A86

;; Reads the next character that is not a space from the text at PTRB, moving PTRB's offset past it.
;; In: PTR_B, PTR_B_OFFSET = the text
;; Out: A = the character, Y = its offset, PTR_B_OFFSET = just past it
;; Keeps: X
;; See: <GET_CHARACTER_A>
GET_CHARACTER_B = $8A8C

GET_CHARACTER_B_DONE = $8A96

;; Reads the next character that is not a space from the text at PTRA, moving PTRA's offset past it.
;; In: PTR_A, PTR_A_OFFSET = the text
;; Out: A = the character, Y = its offset, PTR_A_OFFSET = just past it
;; Keeps: X
;; See: <GET_CHARACTER_B>
GET_CHARACTER_A = $8A97

;; Raises error 5, "Missing ,".
MISSING_COMMA_ERROR = $8AA2

;; Reads a comma at PTRB, raising "Missing ," if the next character that is not a space is anything else.
;; In: PTR_B, PTR_B_OFFSET = the text
;; Out: A = the comma, PTR_B_OFFSET = just past it
;; Keeps: X
CHECK_COMMA_B = $8AAE

;; OLD: brings back the program NEW removed, if nothing has overwritten it since.
;;
;; NEW leaves the program in place, but marks it empty with &FF in the high byte of the first line's number. OLD puts
;; back a zero there, which suits any first line numbered below 256, then finds the end of the program again, which
;; reports "Bad program" if it is not a program, and clears the variables.
;; See: <NEW_COMMAND>
OLD_COMMAND = $8AB6

;; END: ends the program and returns to immediate mode.
;;
;; It first finds the end of the program again, setting TOP, which also checks the program and reports "Bad program"
;; if it is damaged.
END_STATEMENT = $8AC8

;; STOP: stops the program with error 0, "STOP", which reports the line it stopped in.
STOP_STATEMENT = $8AD0

;; NEW: removes the program and clears the variables.
;;
;; The program is not wiped: only its first line is marked as the end, which OLD can undo.
;; See: <COLD_START>, <OLD_COMMAND>
NEW_COMMAND = $8ADA

;; Starts BASIC with no program: puts an empty program at PAGE, turns TRACE off, clears the variables and enters
;; immediate mode.
;;
;; An empty program is a carriage return and the end marker, &FF, where a line's number would start; TOP is the byte
;; after them.
;;
;; Immediate mode resets ON ERROR, reads a line into <LINE_BUFFER> after the `>` prompt, and falls into
;; <EXECUTE_LINE> to put it in the program or run it.
;; Entry:
;;   WARM_START = clears the variables and enters immediate mode, keeping the program
;;   IMMEDIATE_MODE = enters immediate mode, keeping the program and the variables
COLD_START = $8ADD

WARM_START = $8AF3

IMMEDIATE_MODE = $8AF6

;; Runs the text at PTRA as immediate mode does: tokenises it, and either puts it into the program, when it starts with
;; a line number, or runs it.
;;
;; It first resets what a new run needs: ON ERROR's default, the assembler's options, the 6502 stack and BASIC's
;; stacks. Putting a numbered line into the program clears the variables. RUN enters here with PTRA at PAGE, whose
;; carriage return starts the program: the statement loop then finds the end of a line and moves on into the first
;; line.
;; In: PTR_A = the text, ending with a carriage return
EXECUTE_LINE = $8B0B

EXECUTE_LINE_RUN = $8B38

;; Returns to immediate mode at the end of a line typed in it.
IMMEDIATE_MODE_RELAY = $8B41

;; `[`: starts the assembler.
ENTER_ASSEMBLER = $8B44

;; `=`: returns from an FN with the value of the expression that follows.
;;
;; FN_FUNCTION moves the 6502 stack onto BASIC's stack and pushes the FN token first, so &01FF holds it while an FN
;; runs. Without it there is no FN to return from: error 7, "No FN". The result goes back with the end of the
;; statement checked, by returning from the statement loop the FN started.
RETURN_FROM_FN = $8B47

;; Raises error 7, "No FN".
NO_FN_ERROR = $8B59

;; Runs a statement that does not start with a keyword or a variable's name: `=`, `*`, `[`, or an empty statement.
;;
;; Anything else raises "Syntax error" from <CHECK_END_OF_STATEMENT>.
;; In: PTR_A_OFFSET = just past the statement's first character
STATEMENT_NOT_VARIABLE = $8B60

;; `*`: passes the rest of the line to OSCLI, then goes on with the next line.
;; In: Y = the offset of the `*`
STAR_COMMAND = $8B73

;; Skips the rest of the line, then goes on with the next line: for REM, DATA and DEF, and for ELSE reached while
;; running a line.
;;
;; At the end of a line typed in immediate mode it returns to immediate mode; at the end of the program it ends.
;; Entry:
;;   END_OF_STATEMENT_LINE = goes on from the end of a statement, A = the carriage return or ELSE that ended it
SKIP_LINE = $8B7D

SKIP_LINE_LOOP = $8B82

END_OF_STATEMENT_LINE = $8B87

;; Checks for the end of a statement, after stepping back over the character just read, then goes on with the next
;; statement.
;;
;; A statement that has read one character past its end comes here; one that has not comes to FINISH_STATEMENT.
;; Anything but a colon, a carriage return or ELSE at the end of the statement raises "Syntax error".
;; Entry: FINISH_STATEMENT = checks for the end of a statement at PTR_A_OFFSET
FINISH_STATEMENT_BACK_ONE = $8B96

FINISH_STATEMENT = $8B98

;; Goes on with the next statement: the statement loop.
;;
;; After CHECK_END_OF_STATEMENT, PTRA points to what ended the statement. A colon starts the next statement on the same
;; line; ELSE skips the rest of the line; a carriage return moves on to the next line, or back to immediate mode.
;; Statements usually end by jumping here. Escape is checked by CHECK_END_OF_STATEMENT, once a statement.
;; In: PTR_A = the colon, carriage return or ELSE that ended the statement
;; Entry:
;;   EXECUTE_STATEMENT = runs the statement at PTR_A, PTR_A_OFFSET
;;   DISPATCH_TOKEN = runs the routine for the token in A, for a statement or a function
CONTINUE_EXECUTION = $8B9B

EXECUTE_STATEMENT = $8BA3

DISPATCH_TOKEN = $8BB1

;; Runs a statement that does not start with a statement's token: an assignment without LET, or another statement
;; <STATEMENT_NOT_VARIABLE> handles.
;;
;; A variable that does not exist yet is made, with its value zero, and the statement is read again as a LET, which
;; then finds it. LET_STATEMENT follows: this falls into it.
;; In: Y = the offset of the statement's first character, PTR_A_OFFSET = just past it
IMPLIED_LET = $8BBF

IMPLIED_LET_CLEAR = $8BDF

;; LET: assigns a value to a variable: LET var = expression.
;;
;; An assignment without LET comes here from <IMPLIED_LET>. A variable that does not exist is made. The value must be
;; of the variable's kind: a string for a string, a number for a number, which is converted between integer and real
;; as needed; otherwise "Type mismatch". "Syntax error" when no variable follows LET, and "Mistake" when no = follows
;; the variable.
;; Entry: LET_ASSIGN = with the variable found: its descriptor in INT_A, zero clear, carry set for a string
LET_STATEMENT = $8BE4

LET_ASSIGN = $8BE9

LET_NUMBER = $8BFB

LET_SYNTAX_ERROR = $8C0B

;; Raises error 6, "Type mismatch": a string where a number is needed, or a number where a string is.
TYPE_MISMATCH_ERROR = $8C0E

;; Pops a string variable's descriptor from BASIC's stack and assigns StrA to it.
;; Inherit: <ASSIGN_STRING>
;; In: BASIC_STACK = the descriptor, as PUSH_INTEGER left it, STRING_BUFFER/STRING_LENGTH = the string
POP_ASSIGN_STRING = $8C1E

;; Assigns StrA, the string at <STRING_BUFFER>, to the string variable or the address INT_A describes.
;;
;; A string variable's value is its string information block: the string's address (two bytes), the bytes allocated
;; to it and its current length. When the new string does not fit in the space allocated, new space is claimed at the
;; top of the heap: the string's length, or for a string of eight characters or more its length plus eight (at most
;; 255), so that it can grow a little without moving. If the old space is itself at the top of the heap, it is
;; extended there instead of being left behind. "No room" when the heap would reach BASIC's stack.
;;
;; For $X, the string is stored at the address with a carriage return after it.
;; In:
;;   INT_A = the address of the variable's string information block, or the address for $X
;;   INT_A+2 = <VARIABLE_STRING> for a variable, <VARIABLE_STRING_AT> for $X
;;   STRING_BUFFER/STRING_LENGTH = the string
;; Uses: A, X, Y, INT_A+2, INT_A+3, HEAP
ASSIGN_STRING = $8C21

ASSIGN_STRING_SIZE = $8C43

ASSIGN_STRING_CLAIM = $8C5F

ASSIGN_STRING_COPY = $8C84

ASSIGN_STRING_LOOP = $8C97

ASSIGN_STRING_DONE = $8CA1

ASSIGN_STRING_AT_ADDRESS = $8CA2

ASSIGN_STRING_AT_LOOP = $8CA9

ASSIGN_STRING_AT_LAST = $8CB4

;; Raises error 0, "No room": the heap has run into BASIC's stack.
NO_ROOM_ERROR = $8CB7

;; Pops a value from BASIC's stack into the variable at <WORK>, putting back a value LOCAL or a parameter saved.
;;
;; The value is of the variable's own type: a byte, an integer or a real is copied as it is; a string is copied into the
;; variable's present space, which is assumed to be big enough, and its length set; a string at an address ($X) is
;; copied there with a carriage return after it.
;; In:
;;   WORK = the variable's value, or the address for $X
;;   WORK+2 = the type: <VARIABLE_BYTE>, <VARIABLE_INTEGER>, <VARIABLE_REAL>, <VARIABLE_STRING> or
;;     <VARIABLE_STRING_AT>
;;   BASIC_STACK = the value, a string as its length and then its characters
;; Out: BASIC_STACK = above the value
;; Uses: A, X, Y, WORK+2, WORK+3
ASSIGN_FROM_STACK = $8CC1

ASSIGN_FROM_STACK_STRING_LOOP = $8CDD

ASSIGN_FROM_STACK_LENGTH = $8CE5

ASSIGN_FROM_STACK_STORE_LAST = $8CE9

ASSIGN_FROM_STACK_AT_ADDRESS = $8CEE

ASSIGN_FROM_STACK_AT_LOOP = $8CF5

ASSIGN_FROM_STACK_AT_END = $8CFF

ASSIGN_FROM_STACK_NUMBER = $8D03

ASSIGN_FROM_STACK_DROP = $8D26

;; PRINT#: writes values to a file: PRINT# channel, expression, ...
;;
;; Each value is written as its type byte (&00 string, &40 integer, &FF real, or &80 for ASN's or ATN's negative
;; result, as <EXPRESSION_TYPE> holds it) and then its bytes in reverse order: an integer's four bytes, most
;; significant first; a real's five bytes, packed, from the last; a string's length and then its characters, from the
;; last. INPUT# reads them back.
;; In: PTR_A_OFFSET = just past the #
PRINT_TO_FILE = $8D2B

PRINT_TO_FILE_LOOP = $8D30

PRINT_TO_FILE_INTEGER = $8D4D

PRINT_TO_FILE_REAL = $8D57

PRINT_TO_FILE_REAL_LOOP = $8D59

PRINT_TO_FILE_STRING = $8D64

PRINT_TO_FILE_STRING_LOOP = $8D6C

PRINT_TO_FILE_END = $8D77

;; Ends PRINT with a new line, the items not having ended with `;`.
PRINT_END_NEWLINE = $8D7D

PRINT_END = $8D80

;; `;`: prints the next item with no padding, or ends PRINT without a new line.
PRINT_SEMICOLON = $8D83

;; PRINT: prints its items: PRINT [#channel,] [items], the items strings, numbers and the separators.
;;
;; - A number is printed in decimal by the format in @%, padded on the left to @%'s field width (its low byte); after
;;   `~`, in hexadecimal.
;; - `,` moves on to the next field: to the next multiple of the field width, unless the cursor is at one already
;;   (COUNT 0, 10 or 20 with a width of 10), where it prints no spaces and stays.
;; - `;` prints the next item with no padding, and at the end stops the new line PRINT ends with.
;; - `'` starts a new line; TAB(x) moves to column x, starting a new line first if the cursor is past it; TAB(x,y)
;;   moves the cursor to x,y; SPC n prints n spaces.
;; - A string in quotes, or any string expression, is printed as it is.
;;
;; `,` puts @%'s field width and decimal back, `;` sets the field width to 0 and decimal, and `'`, TAB and SPC leave
;; both as they were, so PRINT ~15'15 prints both numbers in hexadecimal. The items end at a colon, a carriage return
;; or ELSE, with a new line unless the last was `;`.
;; See: <PRINT_TO_FILE>, <NUMBER_TO_STRING>
PRINT_STATEMENT = $8D9A

PRINT_COMMA = $8DA6

PRINT_COMMA_MODULO = $8DAD

PRINT_COMMA_PAD = $8DB5

PRINT_RESET_FORMAT = $8DBB

PRINT_SET_HEX = $8DC1

PRINT_NEXT_ITEM = $8DC3

PRINT_ITEM = $8DD2

PRINT_PAD_NUMBER = $8E08

PRINT_STRA = $8E0E

PRINT_STRA_LOOP = $8E14

;; Raises "Missing ,": TAB( with a second argument not after a comma.
TAB_MISSING_COMMA = $8E21

;; TAB(x,y): moves the text cursor to column x, row y, with VDU 31.
;;
;; It does not change COUNT.
;; In: INT_A = x, A = the character after it, PTR_B_OFFSET = just past it
PRINT_TAB_XY = $8E24

;; TAB(: moves to a column by printing spaces, or with TAB(x,y), to a position on the screen.
;;
;; Only x's low byte is used, so TAB(256) is TAB(0). TAB(x) prints spaces up to column x, counting by COUNT; when the
;; cursor is already past x, it starts a new line and prints x spaces.
;; In: PTR_B, PTR_B_OFFSET = just past TAB(
PRINT_TAB = $8E40

;; SPC: prints the number of spaces that follows, a factor, taking only its low byte: SPC 256 prints none and SPC 257
;; one.
;; In: PTR_B, PTR_B_OFFSET = just past SPC
;; Entry:
;;   PRINT_SPACES = prints as many spaces as INT_A's low byte, none for zero
;;   PRINT_SPACES_LOOP = prints Y spaces, Y not zero
PRINT_SPC = $8E58

PRINT_SPACES = $8E5B

PRINT_SPACES_LOOP = $8E5F

;; `'`: starts a new line.
PRINT_APOSTROPHE = $8E67

PRINT_SPACING_DONE = $8E6A

;; Prints a spacing item of PRINT or INPUT: `'`, TAB or SPC.
;;
;; PTRB is set to PTRA, so that the item's argument is read through PTRB; PTRA is moved past the item.
;; In: A = the item's first character, PTR_A_OFFSET = just past it
;; Out: carry = clear when it was a spacing item and has been printed, set when it is something else
;; Uses: A (when the item is printed), X, Y
PRINT_SPACING_ITEM = $8E70

PRINT_SPACING_ITEM_DONE = $8E89

;; Prints an item of INPUT's prompt: `'`, TAB, SPC or a string in quotes.
;;
;; In the string, two quotes print one.
;; In: PTR_A, PTR_A_OFFSET = the item
;; Out: carry = clear when it was printed, set when it is something else, A = its first character when carry is set
;; Uses: X, Y
PRINT_PROMPT_ITEM = $8E8A

;; Raises error 9, 'Missing "': a string with no closing quote.
MISSING_QUOTE_ERROR = $8E98

;; Prints a string in quotes, a doubled quote as one, from a character of it.
;; In: A = the character to print first, PTR_B,Y = it
;; Entry: PRINT_QUOTED_NEXT = starts at the opening quote, PTR_B,Y, without printing it
;; Out: PTR_B_OFFSET = just past the closing quote, PTR_A_OFFSET = the same, carry = clear
PRINT_QUOTED_CHARACTER = $8EA4

PRINT_QUOTED_NEXT = $8EA7

;; CLG: clears the graphics window to the graphics background colour, with VDU 16.
CLG_STATEMENT = $8EBD

;; CLS: clears the text window to the text background colour, with VDU 12, and sets COUNT to zero.
;; Entry: CLEAR_SCREEN = sends the VDU code in A, and goes on with the next statement
CLS_STATEMENT = $8EC4

CLEAR_SCREEN = $8ECC

;; CALL: calls machine code: CALL address [, variable, ...].
;;
;; The variables' descriptors are passed in a parameter block at &0600, <CALL_PARAMETER_COUNT>: the number of
;; parameters, then for each its address (two bytes, low first) and its type (one byte): 0 for a byte (?X), 4 for an
;; integer (!X or X%), 5 for a real, &80 for a string at an address ($X) and &81 for a string variable, whose address
;; is that of its string information block (the string's address, the bytes allocated and its length). A, X and Y are
;; loaded from A%, X% and Y%, and the carry from bit 0 of C%. The code returns with RTS; decimal mode is cleared after
;; it. A name that is not a variable raises "No such variable".
;; See: <CALL_MACHINE_CODE>
CALL_STATEMENT = $8ED2

CALL_PARAMETER = $8EE0

CALL_GO = $8F0C

CALL_NO_SUCH_VARIABLE = $8F1B

;; Calls the machine code at INT_A, with A, X and Y loaded from A%, X% and Y%, and the carry from bit 0 of C%.
;;
;; The code returns to this routine's caller with its RTS. CALL and USR use it.
;; In: INT_A = the address
;; Out: A = as the code leaves it, X = likewise, Y = likewise, the flags likewise
CALL_MACHINE_CODE = $8F1E

;; Raises "Syntax error": a jump within branch range of the statements that follow.
SYNTAX_ERROR_RELAY = $8F2E

;; DELETE: deletes a range of lines from the program, DELETE first,last.
;;
;; Both line numbers are needed. It deletes each line number from the first to the last in turn, one at a time,
;; whether the line exists or not, checking for ESCAPE after each, then goes back to immediate mode.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; See: <READ_START_AND_STEP>
DELETE_COMMAND = $8F31

DELETE_COMMAND_LOOP = $8F53

;; Reads the start and step of RENUMBER or AUTO: [start][,step].
;;
;; Each defaults to 10. The step must be 1-255, or it gives the "Silly" error.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; Out: INT_A = the step, BASIC_STACK = the start, pushed on BASIC's stack as an integer, PTR_A_OFFSET = after the step
;; Entry: READ_START_AND_STEP_END = steps back over the character just read and checks the statement ends
READ_START_AND_STEP = $8F69

READ_START_AND_STEP_END = $8F8D

;; Starts a pass of RENUMBER: points <RENUMBER_TABLE> at the start of its table at <TOP> and falls into
;; <RENUMBER_FIRST_LINE>.
;; Out: RENUMBER_TABLE = TOP, RENUMBER_LINE = PAGE + 1, A = 1
RENUMBER_RESTART = $8F92

;; Points <RENUMBER_LINE> at the first line of the program: at PAGE + 1, its line number, after the carriage return
;; that a program starts with.
;; Out: RENUMBER_LINE = PAGE + 1, A = 1
RENUMBER_FIRST_LINE = $8F9A

;; RENUMBER: renumbers the program, RENUMBER [start][,step], and the line numbers GOTO, GOSUB and the rest refer to.
;;
;; It works in three passes over the program:
;;
;; - The first copies each line's old number into a table above the program, at <TOP>, two bytes a line, high byte
;;   first. If the table would reach HIMEM, it gives the "RENUMBER space" error.
;; - The second gives each line its new number, from the start, adding the step each time.
;; - The third looks for each line number token in the program and finds its old number in the table. The table's
;;   entries are in the same order as the lines, so the line at the same position has the new number, which replaces
;;   the old. A reference to a line that does not exist is left alone, and "Failed at" and the number of the line
;;   that holds it is printed.
;;
;; It ends by going back to immediate mode.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; See: <READ_START_AND_STEP>, <NEXT_PROGRAM_LINE>
RENUMBER_COMMAND = $8FA3

RENUMBER_SAVE_LOOP = $8FB1

;; Gives the "RENUMBER space" error: RENUMBER's table of old line numbers would reach HIMEM.
;;
;; The message has no zero of its own: the BRK of <SILLY_ERROR> that follows ends it.
RENUMBER_SPACE_ERROR = $8FD6

;; Gives the "Silly" error: a RENUMBER or AUTO step of 0 or more than 255.
SILLY_ERROR = $8FDF

;; RENUMBER's second and third passes, part of <RENUMBER_COMMAND>.
;;
;; The second pass gives each line its new number, the third replaces the line numbers the program refers to.
;; Entry:
;;   RENUMBER_NUMBER_LOOP = numbers the line at RENUMBER_LINE and the lines after it
;;   RENUMBER_FIX_REFERENCES = the third pass
RENUMBER_NUMBER_LINES = $8FE7

RENUMBER_NUMBER_LOOP = $8FEA

RENUMBER_FIX_REFERENCES = $900D

RENUMBER_SCAN_LINE = $901A

RENUMBER_SCAN_LOOP = $901C

RENUMBER_DONE = $903A

RENUMBER_FOUND_REFERENCE = $903D

RENUMBER_LOOKUP_LOOP = $9043

RENUMBER_SCAN_ON = $906D

RENUMBER_LOOKUP_NEXT = $9071

RENUMBER_FAILED = $9080

;; Moves <RENUMBER_LINE> from one line of the program to the next, by the length in the line.
;; In: RENUMBER_LINE = the line's number, Y = 1, carry = clear, since the length is added with it
;; Out: RENUMBER_LINE = the next line's number, carry = clear
;; Uses: A, Y
NEXT_PROGRAM_LINE = $909F

NEXT_PROGRAM_LINE_DONE = $90AB

;; AUTO: numbers the lines typed, AUTO [start][,step].
;;
;; It prints each line number and reads a line after it, then puts the line in the program, clears the variables as
;; editing the program does, and goes on to the next number. It runs until ESCAPE is pressed, which gives the
;; "Escape" error, or the line number passes 32767.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; See: <READ_START_AND_STEP>
AUTO_COMMAND = $90AC

AUTO_COMMAND_LOOP = $90B5

;; Gives the "DIM space" error, from a branch that cannot reach <DIM_SPACE_ERROR>.
DIM_BYTES_NO_SPACE = $90DC

;; Reserves bytes on the heap for DIM name size: sets the numeric variable to the address of size + 1 bytes.
;;
;; The bytes are not cleared. A size of -1 reserves nothing, which leaves the variable holding the top of the heap.
;; The name may be a resident integer or indirection; a string gives the "Bad DIM" error. It goes on to the next item
;; of the DIM statement, if there is one.
;; In: PTR_A_OFFSET = just after the name's first character
;; See: <DIM_STATEMENT>
DIM_BYTES = $90DF

;; Gives the "Bad DIM" error: a bad name or size, or an array that already exists.
BAD_DIM_ERROR = $9127

;; DIM: makes arrays and reserves memory, DIM name(size[,size...]) or DIM name size, with items separated by commas.
;;
;; An array's information block holds its name and then its value: a byte giving the offset of the first cell, which
;; is twice the number of dimensions plus 1; the number of elements in each dimension, two bytes each, one more than
;; the size given; then the cells, five bytes each for a real array and four for an integer or string array, all
;; cleared to zero. Each size must be 0-16383, or it gives the "Bad DIM" error, as does an array made twice; no room
;; on the heap gives the "DIM space" error.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword, or after the comma before the next item
;; See: <DIM_BYTES>, <MULTIPLY_SIZE>, <FIND_ARRAY_ELEMENT>
DIM_STATEMENT = $912F

DIM_STATEMENT_1 = $913C

DIM_STATEMENT_SUFFIX = $915E

DIM_STATEMENT_BYTES = $9168

DIM_ARRAY = $916B

DIM_ARRAY_SUBSCRIPT_LOOP = $9185

DIM_ARRAY_SIZE = $91B7

DIM_ARRAY_CLAIM = $91D2

DIM_ARRAY_ZERO_LOOP = $91FC

DIM_ARRAY_ZERO_NEXT = $9203

;; Goes on to DIM's next item after a comma, or ends the statement.
;; Entry: DIM_ANOTHER = starts the next item
DIM_NEXT_ITEM = $920B

DIM_ANOTHER = $9215

;; Gives the "DIM space" error: no room on the heap below BASIC's stack.
DIM_SPACE_ERROR = $9218

;; Adds 1 to IntA, all four bytes.
;; In: INT_A = the number
;; Out: INT_A = the number + 1
;; Keeps: A, X, Y
INCREMENT_INT_A = $9222

INCREMENT_INT_A_DONE = $9230

;; Pops an integer from BASIC's stack into <SIZE_MULTIPLIER> and falls into <MULTIPLY_SIZE>.
;; In: INT_A = the multiplicand, BASIC_STACK = the multiplier, pushed as an integer
;; Out: INT_A = the product
;; Uses: A, X, Y, FP_B..FP_B_MANTISSA+2
POP_AND_MULTIPLY_SIZE = $9231

;; Multiplies the low 16 bits of IntA by <SIZE_MULTIPLIER>, for the size of an array or the position of an element in
;; one.
;;
;; It adds the doubled multiplicand for each bit of the multiplier, from the lowest. A carry out of the sum gives the
;; "Bad DIM" error, but the bits shifted out of the top of the doubled multiplicand are lost, so a few large products
;; wrap round instead. IntA's top two bytes are left as they were.
;; In: INT_A = the multiplicand, SIZE_MULTIPLIER = the multiplier
;; Out: INT_A = the product, low 16 bits
;; Uses: A, X, Y, SIZE_MULTIPLIER
MULTIPLY_SIZE = $9236

MULTIPLY_SIZE_LOOP = $923A

MULTIPLY_SIZE_SHIFT = $924B

MULTIPLY_SIZE_OVERFLOW = $925A

;; HIMEM=: sets the top of the memory BASIC uses, HIMEM=address.
;;
;; BASIC's stack starts again at the new HIMEM, so anything on it is lost.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
HIMEM_STATEMENT = $925D

;; LOMEM=: sets where the variables start, LOMEM=address.
;;
;; The heap starts again there, and the variable lists are cleared, since the old variables are lost.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
LOMEM_STATEMENT = $926F

;; PAGE=: sets where the program starts, PAGE=address.
;;
;; Only the high byte is used: the program starts on a page boundary.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; Entry: PAGE_STATEMENT_DONE = goes on to the next statement, for LOMEM and CLEAR
PAGE_STATEMENT = $9283

PAGE_STATEMENT_DONE = $928A

;; CLEAR: forgets all the variables, except the resident integers, and empties BASIC's stacks.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
CLEAR_STATEMENT = $928D

;; TRACE: turns line number tracing on or off, TRACE ON, TRACE OFF or TRACE limit.
;;
;; While it is on, BASIC prints the number of each line it runs that is below the limit, in square
;; brackets. TRACE ON sets a limit of at least &FF00, above every line number.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; Out: TRACE_FLAG = &FF for on or &00 for off, TRACE_LIMIT = the limit
TRACE_STATEMENT = $9295

TRACE_LINE = $92A5

TRACE_SET_LIMIT_HIGH = $92AE

TRACE_SET_FLAG = $92B2

TRACE_ON = $92B7

TRACE_OFF = $92C0

;; TIME=: sets the system clock, TIME=centiseconds.
;;
;; It writes IntA as the clock's low four bytes with OSWORD 2, its fifth byte, at &2E, cleared.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
TIME_STATEMENT = $92C9

;; Reads a comma at PTRB, then falls into <EVALUATE_INTEGER> for the expression after it.
;;
;; A missing comma gives the "Missing ," error.
;; In: PTR_B, PTR_B_OFFSET = the text
;; Out: INT_A = the value, X = the character that ended the expression, PTR_B_OFFSET = its offset
EVALUATE_COMMA_INTEGER = $92DA

;; Evaluates the expression at PTRB as an integer.
;;
;; A real is truncated; a string gives the "Type mismatch" error.
;; In: PTR_B, PTR_B_OFFSET = the text
;; Out: INT_A = the value, X = the character that ended the expression, PTR_B_OFFSET = its offset
;; See: <CONVERT_A_TO_INTEGER>
EVALUATE_INTEGER = $92DD

;; Evaluates the factor at PTRB, such as a number, variable or bracketed expression, as an integer.
;;
;; A real is truncated; a string gives the "Type mismatch" error.
;; In: PTR_B, PTR_B_OFFSET = the text
;; Out: INT_A = the value, PTR_B_OFFSET = after the factor
;; Entry: CONVERT_TO_INTEGER_DONE = returns, for <CONVERT_A_TO_INTEGER> and <CONVERT_A_TO_REAL>
EVALUATE_INTEGER_FACTOR = $92E3

CONVERT_TO_INTEGER_DONE = $92EA

;; Evaluates "= expression" at PTRA, for an assignment to a pseudo-variable, as an integer.
;; In: PTR_A, PTR_A_OFFSET = before the "="
;; Out: INT_A = the value
EVALUATE_ASSIGNED_INTEGER = $92EB

;; Makes the last expression's value an integer, by the type in <EXPRESSION_TYPE>.
;; Inherit: <CONVERT_A_TO_INTEGER> Out
CONVERT_TO_INTEGER = $92EE

;; Makes a value an integer, by its type: truncates a real in FPA into IntA, and gives the "Type mismatch" error for a
;; string.
;;
;; The flags must match A, as they do after the evaluator returns or after loading A.
;; In: A = the type: &00 for a string, &40 for an integer, &FF for a real, zero = set for a string,
;;   negative = set for a real
;; Out: INT_A = the value
;; Entry:
;;   CONVERT_TO_INTEGER_REAL = truncates FPA into IntA
;;   CONVERT_TO_INTEGER_MISMATCH = gives the "Type mismatch" error
CONVERT_A_TO_INTEGER = $92F0

CONVERT_TO_INTEGER_REAL = $92F4

CONVERT_TO_INTEGER_MISMATCH = $92F7

;; Evaluates the factor at PTRB as a real, converting an integer.
;; In: PTR_B, PTR_B_OFFSET = the text
;; Out: FP_A = the value, PTR_B_OFFSET = after the factor
EVALUATE_REAL_FACTOR = $92FA

;; Makes a value a real, by its type: converts an integer in IntA into FPA, and gives the "Type mismatch" error for a
;; string.
;; In: A = the type: &00 for a string, &40 for an integer, &FF for a real, zero = set for a string,
;;   negative = set for a real
;; Out: FP_A = the value
CONVERT_A_TO_REAL = $92FD

;; PROC: calls a procedure, PROCname[(parameters)].
;;
;; The call runs the procedure's statements and returns here when its ENDPROC is reached.
;; In: PTR_A, PTR_A_OFFSET = just after the PROC token
;; See: <CALL_FN_PROC>, <ENDPROC_STATEMENT>
PROC_STATEMENT = $9304

;; Makes a LOCAL string empty, by setting its length to zero, part of <LOCAL_STATEMENT>.
LOCAL_STRING = $931B

;; LOCAL: makes variables local to the PROC or FN running, LOCAL name[,name...].
;;
;; Each variable's value is saved on BASIC's stack, to be put back when the PROC or FN returns, and the variable set
;; to zero or an empty string. The count of LOCAL variables in the call's frame on the 6502 stack goes up by one for
;; each. Outside a PROC or FN it gives the "Not LOCAL" error.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; See: <FN_PROC_STACK_LIMIT>, <PUSH_VARIABLE>
LOCAL_STATEMENT = $9323

LOCAL_COUNT = $9341

LOCAL_END = $9353

;; ENDPROC: returns from a procedure.
;;
;; It checks that a PROC's frame is on the 6502 stack, with the PROC token at its bottom, then jumps to
;; CHECK_END_OF_STATEMENT, whose RTS returns from the statement loop the PROC call ran the procedure with. Otherwise
;; it gives the "No PROC" error.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; See: <PROC_STATEMENT>, <FN_PROC_STACK_LIMIT>
ENDPROC_STATEMENT = $9356

;; Gives the "No PROC" error: ENDPROC outside a PROC.
;;
;; The message has no zero of its own: the BRK of <NOT_LOCAL_ERROR> that follows ends it.
NO_PROC_ERROR = $9365

;; Gives the "Not LOCAL" error: LOCAL outside a PROC or FN.
;;
;; The message has no zero of its own: the BRK of <BAD_MODE_ERROR> that follows ends it.
NOT_LOCAL_ERROR = $936B

;; Gives the "Bad MODE" error: a MODE change with something on BASIC's stack, or whose screen would overlap the
;; program or the variables.
BAD_MODE_ERROR = $9372

;; GCOL: sets a graphics colour and how it is plotted, GCOL action,colour, with VDU 18.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
GCOL_STATEMENT = $937A

;; COLOUR: sets a text colour, COLOUR colour, with VDU 17.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
COLOUR_STATEMENT = $938E

;; MODE: changes the screen mode, MODE mode, with VDU 22.
;;
;; When BASIC runs in the I/O processor, the new mode's screen memory moves HIMEM, so it first checks that BASIC's
;; stack is empty, as it is not inside a PROC or FN, and that the screen would start above the program and the
;; variables, or gives the "Bad MODE" error. It then sets HIMEM to the screen's start. Across the Tube, HIMEM is not
;; affected. It also resets COUNT, since the screen is cleared.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
MODE_STATEMENT = $939A

MODE_STATEMENT_SEND = $93D7

;; Sends the VDU code on the 6502 stack, then the low byte of IntA, and goes on to the next statement.
;;
;; GCOL, COLOUR and MODE jump here, GCOL having sent its code already and left its first parameter on the stack.
;; In: INT_A = the last parameter
SEND_PARAMETERS = $93DA

;; MOVE: moves the graphics cursor, MOVE x,y, as PLOT 4.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
MOVE_STATEMENT = $93E4

;; DRAW: draws a line to a point, DRAW x,y, as PLOT 5.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; Entry: MOVE_DRAW = PLOTs with the PLOT number in A
DRAW_STATEMENT = $93E8

MOVE_DRAW = $93EA

;; PLOT: plots a point, line or triangle, PLOT k,x,y, with VDU 25,k,x;y;.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
;; Entry: PLOT_COORDINATES = takes x from the evaluator, reads ",y" and sends the VDU 25, with k on the 6502 stack
PLOT_STATEMENT = $93F1

PLOT_COORDINATES = $93FD

;; Sends the high byte of a VDU item that ended with a semicolon, part of <VDU_STATEMENT>.
VDU_STATEMENT_HIGH_BYTE = $942A

;; VDU: sends bytes to the VDU drivers, VDU item[,item...].
;;
;; Each item sends the low byte of its value; one followed by a semicolon sends the high byte after it, as a 16-bit
;; number. An item followed by anything else but the end of the statement starts the next item.
;; In: PTR_A, PTR_A_OFFSET = just after the keyword
VDU_STATEMENT = $942F

VDU_STATEMENT_ITEM = $9432

VDU_STATEMENT_END = $9453

;; Sends the low byte of IntA to OSWRCH, through WRCHV.
;; In: INT_A = the byte, in its low byte
;; Uses: A
WRITE_INT_A = $9456

;; Looks for a PROC or FN in its list of those already found.
;;
;; The name's first character is in the name compared, since one list holds every PROC and another every FN.
;; In:
;;   VARIABLE_NAME = the address before the token: the PROC or FN token at VARIABLE_NAME+1, then the name
;;   VARIABLE_NAME_END = the offset of the name's last character
;; Out: zero = clear when found, INT_A = the address of the block's value
;; Uses: A, Y, LIST_POINTER, LIST_NEXT
;; See: <SEARCH_VARIABLE_LIST>
SEARCH_FN_PROC_LIST = $945B

;; Looks for a variable in the list of the names that start with its first character.
;;
;; The search follows the list with two pointers in turn, <LIST_POINTER> and <LIST_NEXT>: the code for each is the
;; same, written out twice so that neither has to be copied to the other. A block's name matches when each character
;; after the first matches and the block's name ends at the same place.
;; In:
;;   VARIABLE_NAME = the address before the name, whose first character is at VARIABLE_NAME+1
;;   VARIABLE_NAME_END = the offset of the name's last character, its "%", "$" or "(" included
;; Out: zero = clear when found, INT_A = the address of the variable's value, A = 0 when not found
;; Uses: A, Y, LIST_POINTER, LIST_NEXT
;; Entry: SEARCH_LIST = searches the list whose head is at LIST_HEAD_BASE + Y
SEARCH_VARIABLE_LIST = $9469

SEARCH_LIST = $946F

SEARCH_LIST_EVEN = $9479

SEARCH_LIST_EVEN_NAME = $9495

SEARCH_LIST_EVEN_COMPARE = $949A

SEARCH_LIST_EVEN_FOUND = $94A7

SEARCH_LIST_DONE = $94B2

SEARCH_LIST_ODD = $94B3

SEARCH_LIST_ODD_NAME = $94CF

SEARCH_LIST_ODD_COMPARE = $94D4

SEARCH_LIST_ODD_FOUND = $94E1

;; Adds a block for a PROC or FN at the top of the heap to the end of its list.
;; Inherit: <LINK_VARIABLE> Out, Uses
;; In:
;;   VARIABLE_NAME = the address before the token: the PROC or FN token at VARIABLE_NAME+1, then the name
;;   VARIABLE_NAME_END = the offset of the name's last character
LINK_FN_PROC = $94ED

;; Adds a block for a new variable at the top of the heap to the end of its list, and copies its name into it.
;;
;; It walks the list to the last link, the head's if the list is empty, and points it at <HEAP>. The new block's link
;; gets a high byte of zero, ending the list, and the name after its first character is copied in. The name's zero,
;; the value, and moving HEAP past them are left to the caller, with <ALLOCATE_VARIABLE> or <CLAIM_HEAP>; LIST_POINTER
;; is left at the link to the new block, so that <CLAIM_HEAP> can take it off the list again.
;; In:
;;   VARIABLE_NAME = the address before the name, whose first character is at VARIABLE_NAME+1
;;   VARIABLE_NAME_END = the offset of the name's last character
;; Out: Y = the offset in the block of the last byte written: VARIABLE_NAME_END, LIST_POINTER = the link to the block
;; Uses: A, X
;; Entry: LINK_TO_LIST = links to the list whose head's low byte is in A, with Y = 1
LINK_VARIABLE = $94FC

LINK_TO_LIST = $9501

LINK_TO_LIST_LOOP = $9507

LINK_TO_LIST_END = $9516

LINK_TO_LIST_NAME_LOOP = $9527

;; Zeroes bytes after a new block's name, its zero and value, then falls into <CLAIM_HEAP> to claim the block.
;; In: X = the number of zeros, Y = the offset in the block of its last byte so far
;; Out: HEAP = the address after the block
;; Uses: A, X, Y
ALLOCATE_VARIABLE = $9531

ALLOCATE_VARIABLE_LOOP = $9533

;; Claims a new block at the top of the heap, moving HEAP past it.
;;
;; If the heap would reach BASIC's stack, it takes the block off its list again, by clearing the high byte of the link
;; at <LIST_POINTER>, and gives the "No room" error.
;; In: Y = the offset in the block of its last byte, LIST_POINTER = the link to the block
;; Out: HEAP = the address after the block
;; Uses: A, Y
CLAIM_HEAP = $9539

CLAIM_HEAP_CHECK = $9541

CLAIM_HEAP_NO_ROOM = $954D

CLAIM_HEAP_OK = $9556

CLAIM_HEAP_DONE = $9558

;; Finds the end of a name: the first character that is not a letter, a digit, "@", "_" or "`".
;;
;; A digit cannot start the name at offset 1, though it can one starting further in, as a PROC or FN name does.
;; In: VARIABLE_NAME = the address before the name, X = a count to advance with the name
;; Out: Y = the offset of the character after the name, A = that character, X = X + the name's length
;; Entry: SCAN_VARIABLE_NAME_AT_Y = scans from offset Y instead of 1
SCAN_VARIABLE_NAME = $9559

SCAN_VARIABLE_NAME_AT_Y = $955B

SCAN_VARIABLE_NAME_NEXT = $956D

SCAN_VARIABLE_NAME_LETTER = $9571

SCAN_VARIABLE_NAME_END = $9579

SCAN_VARIABLE_NAME_LOWER = $957A

;; Allocates the value of a variable <FIND_OR_CREATE_VARIABLE> has just linked, then finds it again.
CREATE_VARIABLE_VALUE = $957F

;; Finds the variable at PTRA, making it, with a value of zero or an empty string, if it is a name not seen before.
;;
;; A new variable's block is linked and given its value, then the name is looked up again from the start. A new
;; variable is returned as found, so only text that is not a variable leaves zero set.
;; In: PTR_A, PTR_A_OFFSET = the text
;; Inherit: <FIND_VARIABLE> Out
;; See: <FIND_VARIABLE>
FIND_OR_CREATE_VARIABLE = $9582

;; Finds the address a unary indirection operator gives, ?address, !address or $address, part of <FIND_VARIABLE>.
;;
;; A string indirection into zero page gives the "$ range" error.
;; In: A = the character, Y = its offset at PTRB
;; Inherit: <FIND_VARIABLE> Out
;; Entry: FIND_INDIRECTION_RETURN = returns, for <FIND_OR_CREATE_VARIABLE>
FIND_INDIRECTION = $9595

FIND_INDIRECTION_RETURN = $95A4

FIND_INDIRECTION_WORD = $95A5

FIND_INDIRECTION_ADDRESS = $95A7

FIND_INDIRECTION_STRING = $95B0

;; Gives the "$ range" error: a string indirection into zero page.
STRING_RANGE_ERROR = $95BF

;; Finds the variable at PTRA, skipping spaces before it.
;;
;; It points PTRB at PTRA and falls into <FIND_VARIABLE>.
;; In: PTR_A, PTR_A_OFFSET = the text
;; Inherit: <FIND_VARIABLE> Out
;; Entry: FIND_VARIABLE_B = finds the variable at PTRB offset Y, skipping spaces
FIND_VARIABLE_A = $95C9

FIND_VARIABLE_A_SPACE = $95D4

FIND_VARIABLE_B = $95D5

;; Finds the variable, array element or indirection at PTRB, and returns its descriptor.
;;
;; It handles:
;;
;; - the resident integers @% and A% to Z%, at <RESIDENT_INTEGERS>, without a search;
;; - a name, looked up with <SEARCH_VARIABLE_LIST>: a real, or an integer with "%", or a string with "$";
;; - an array element, name(subscripts), found with <FIND_ARRAY_ELEMENT>;
;; - the unary indirections ?address, !address and $address;
;; - after a numeric variable or element, the binary indirections variable?offset and variable!offset, whose offset
;;   is a factor.
;;
;; A name that is not found leaves its description in <VARIABLE_NAME> and <VARIABLE_NAME_END> and its type at
;; INT_A+2, as <LINK_VARIABLE> and <FIND_OR_CREATE_VARIABLE> need to make it. An array that does not exist gives the
;; "Array" error.
;; In: A = the character at PTRB, Y = its offset, PTR_B_OFFSET = the same
;; Out:
;;   zero = clear when found
;;   carry = when found, set for a string; when not, set when the text is not a variable and clear for a new name
;;   INT_A = the address of the value, when found
;;   INT_A+2 = the type, when found
;;   PTR_B_OFFSET = after the variable, when found
;;   A = &00 when not found
;; See: <FIND_VARIABLE_A>, <FIND_OR_CREATE_VARIABLE>
FIND_VARIABLE = $95DD

FIND_VARIABLE_NAME = $95FF

FIND_VARIABLE_1 = $960E

FIND_VARIABLE_2 = $9615

FIND_VARIABLE_SCAN = $961B

FIND_VARIABLE_UPPER = $962D

FIND_VARIABLE_LOWER = $9635

FIND_VARIABLE_SUFFIX = $9641

FIND_VARIABLE_SEARCH = $9654

FIND_VARIABLE_FOUND = $9661

FIND_VARIABLE_OPERATOR = $9665

FIND_VARIABLE_BAD_NAME = $9673

FIND_VARIABLE_NOT_FOUND = $9677

FIND_VARIABLE_BYTE_OFFSET = $967B

FIND_VARIABLE_WORD_OFFSET = $967F

FIND_VARIABLE_OFFSET = $9681

FIND_VARIABLE_TYPE = $969F

FIND_VARIABLE_ARRAY = $96A6

FIND_VARIABLE_STRING = $96AF

FIND_VARIABLE_STRING_ARRAY = $96C9

;; Gives the "Array" error: an array that DIM has not made, or subscripts not separated by commas.
ARRAY_ERROR = $96D7

;; Finds an array element: looks the array up, reads its subscripts and returns the element's address.
;;
;; With D dimensions of N1..ND elements and subscripts S1..SD, the element's index is (..(S1 * N2 + S2) * N3 ..) + SD,
;; and its address is the array's value + the offset of its cells + the index times the cell size, 5 for a real and 4
;; for the others. Each subscript is checked by <CHECK_SUBSCRIPT>. While the subscripts before the last are read, the
;; index so far is kept on BASIC's stack, with the offset of the next dimension's size in its top byte, and the
;; array's address, type and the descriptor's on the 6502 stack.
;; In:
;;   VARIABLE_NAME, VARIABLE_NAME_END = the array's name, its "(" included
;;   INT_A+2 = the cells' type: VARIABLE_REAL for five-byte cells, anything else for four
;;   X = the offset at PTRB after the "("
;; Out: INT_A = the element's address, INT_A+2 = the type, PTR_B_OFFSET = after the ")"
;; Uses: A, X, Y, ARRAY_ADDRESS, ARRAY_INDEX, SIZE_MULTIPLIER
FIND_ARRAY_ELEMENT = $96DF

FIND_ARRAY_ELEMENT_LOOP = $96FF

FIND_ARRAY_ELEMENT_SINGLE = $976C

FIND_ARRAY_ELEMENT_SCALE = $977D

FIND_ARRAY_ELEMENT_TIMES_4 = $979B

FIND_ARRAY_ELEMENT_ADD = $97A3

FIND_ARRAY_ELEMENT_BASE = $97AD

;; Checks a subscript against the number of elements in its dimension.
;;
;; A subscript that is negative, 16384 or more, or not less than the number of elements gives the "Subscript" error.
;; In: INT_A = the subscript, ARRAY_ADDRESS = the array's value, Y = the offset in it of the dimension's size
;; Out: Y = the offset after the size, carry = clear
;; Uses: A
CHECK_SUBSCRIPT = $97BA

;; Gives the "Subscript" error: a subscript outside its dimension.
SUBSCRIPT_ERROR = $97D1

;; Skips a space, then joins <GET_LINE_NUMBER> to look again.
GET_LINE_NUMBER_SPACE = $97DD

;; Reads a line number packed after <TOKEN_LINE_NUMBER>, at PTRA, as GOTO, GOSUB, RESTORE and THEN have them.
;;
;; The tokeniser packs a line number into three bytes after the token, each in the range &40-&7F so that none of them
;; can be read as a token, a space or the end of a line. The first byte holds the top two bits of both bytes of the
;; number (the low byte's at bits 4-5, the high byte's at bits 2-3), and the second and third the low six bits of the
;; low and high bytes. Each byte has its bit 6 inverted against the others, which the exclusive ORs here undo.
;; In: PTR_A, PTR_A_OFFSET = the text, which may start with spaces
;; Out:
;;   carry = set when a line number was found, clear when the text does not start with one
;;   INT_A, INT_A+1 = the line number, when found; the top two bytes of IntA are not changed
;;   PTR_A_OFFSET = just past the line number, or at the first character after the spaces when there is none
;; Uses: A, X, Y
;; Entry: UNPACK_LINE_NUMBER = unpacks the line number whose token is at offset Y from PTRA
GET_LINE_NUMBER = $97DF

UNPACK_LINE_NUMBER = $97EB

GET_LINE_NUMBER_NONE = $9805

;; Copies PTRA to PTRB, then evaluates an "= expression" that must end the statement, as in PAGE=, TIME= and the
;; other pseudo-variables.
;;
;; It falls into <EVALUATE_EQUALS>.
;; In: PTR_A, PTR_A_OFFSET = the text just after the name assigned to
;; Out:
;;   EXPRESSION_TYPE = the value's type, with the value in the accumulators, as <EVALUATE_EXPRESSION> leaves them
;;   PTR_A = the end of the statement, with PTR_A_OFFSET = 1, just past it
;; Uses: all
EVALUATE_EQUALS_A = $9807

;; Evaluates an "= expression" at PTRB that must end the statement, then moves PTRA to the next statement.
;;
;; Spaces may come before the "=". PTRB must have the same base as PTRA, as it does after <EVALUATE_EQUALS_A>, since
;; the end of the statement is found from PTRB's offset but read and stepped over at PTRA.
;; In: PTR_B, PTR_B_OFFSET = the text before the "="
;; Out:
;;   EXPRESSION_TYPE = the value's type, with the value in the accumulators, as <EVALUATE_EXPRESSION> leaves them
;;   PTR_A = the end of the statement, with PTR_A_OFFSET = 1, just past it
;; Uses: all
;; Errors: Mistake when there is no "=", Syntax error when the statement goes on after the expression, Escape
EVALUATE_EQUALS = $9813

;; Raises error 4, "Mistake": an assignment's "=" is missing.
;;
;; Its message has no zero of its own: the BRK of <SYNTAX_ERROR>, which follows it, ends it.
MISTAKE_ERROR = $9821

;; Raises error 16, "Syntax error".
;;
;; Its message has no zero of its own: the BRK of <ESCAPE_ERROR>, which follows it, ends it. Its own BRK ends the
;; message of <MISTAKE_ERROR> before it.
SYNTAX_ERROR = $982A

;; Raises error 17, "Escape": ESCAPE was pressed.
;;
;; Its BRK is also the zero that ends the message of <SYNTAX_ERROR> before it.
;; See: <CHECK_ESCAPE>
ESCAPE_ERROR = $9838

;; Reads the next character after spaces at PTRB, which must be "=".
;; In: PTR_B, PTR_B_OFFSET = the text
;; Out: A = the "=", PTR_B_OFFSET = just past it
;; Uses: Y
;; Errors: Mistake when the character is not "="
EXPECT_EQUALS = $9841

;; Evaluates an expression at PTRB that must end the statement, then moves PTRA to the next statement.
;;
;; It falls into <CHECK_END_OF_EXPRESSION>. As there, PTRB must have the same base as PTRA.
;; In: PTR_B, PTR_B_OFFSET = the expression
;; Out:
;;   EXPRESSION_TYPE = the value's type, with the value in the accumulators, as <EVALUATE_EXPRESSION> leaves them
;;   PTR_A = the end of the statement, with PTR_A_OFFSET = 1, just past it
;; Uses: all
;; Errors: Syntax error when the statement goes on after the expression, Escape
EVALUATE_EXPRESSION_AND_END = $9849

;; Checks that the character <EVALUATE_EXPRESSION> stopped at ends the statement, and moves PTRA on to the next.
;;
;; PTRB must have the same base as PTRA, since the character's offset at PTRB is added to PTRA. It joins
;; <CHECK_END_OF_STATEMENT> at its check of the character.
;; In: X = the character after the expression, PTR_B_OFFSET = its offset
;; Out: PTR_A = the character that ends the statement, PTR_A_OFFSET = 1, Y = 1
;; Uses: A
;; Errors: Syntax error when the character does not end a statement, Escape
CHECK_END_OF_EXPRESSION = $984C

;; Checks that the statement ends at PTRB's offset, read from PTRA, and moves PTRA on to the next statement.
;;
;; PTRB must have the same base as PTRA.
;; In: PTR_B_OFFSET = the offset in the text at PTR_A to check, which may start with spaces
;; Out: PTR_A = the character that ends the statement, PTR_A_OFFSET = 1, Y = 1
;; Uses: A
;; Errors: Syntax error, Escape
CHECK_END_OF_STATEMENT_B = $9852

;; Checks that the statement ends at PTRA, after any spaces, and moves PTRA on to the next statement.
;;
;; A statement ends at a colon, at the carriage return that ends the line, or at ELSE. PTRA's base is moved to the
;; character that ends the statement, and its offset set to 1, just past it. Every statement passes through here, so
;; it is also where a running program notices ESCAPE.
;; In: PTR_A, PTR_A_OFFSET = the text
;; Out:
;;   PTR_A = the character that ends the statement
;;   PTR_A_OFFSET = 1
;;   Y = 1
;; Uses: A
;; Errors: Syntax error when anything else comes first, Escape when ESCAPE has been pressed
;; Entry:
;;   CHECK_END_OF_STATEMENT_Y = checks from offset Y instead
;;   CHECK_END_OF_STATEMENT_DELIMITER = checks the character in A, at offset Y, without skipping spaces
;;   ADVANCE_PTR_A = moves PTRA's base on by Y, then sets the offset to 1 and checks for ESCAPE
;;   RESET_PTR_A_OFFSET = sets PTRA's offset to 1 and checks for ESCAPE
;;   CHECK_ESCAPE = raises the Escape error when ESCAPE has been pressed
CHECK_END_OF_STATEMENT = $9857

CHECK_END_OF_STATEMENT_Y = $9859

CHECK_END_OF_STATEMENT_SPACE = $985A

CHECK_END_OF_STATEMENT_DELIMITER = $9861

ADVANCE_PTR_A = $986D

RESET_PTR_A_OFFSET = $9877

CHECK_ESCAPE = $987B

MOVE_TO_NEXT_STATEMENT_DONE = $987F

;; Moves PTRA to the next statement to run: the one after a colon, or the first of the next line.
;;
;; It checks the end of the current statement with <CHECK_END_OF_STATEMENT>. After a colon there is nothing more to
;; do. Otherwise the statement ended the line: in the input line, an immediate statement, that is the end of the
;; work and BASIC goes back to <IMMEDIATE_MODE>; in a program it falls into <MOVE_TO_NEXT_LINE>. ELSE is not skipped
;; here: in a program, a statement ended by ELSE falls into <MOVE_TO_NEXT_LINE> with Y = 0, which reads the text after
;; ELSE as the next line's header, leaving PTRA inside that text.
;; In: PTR_A, PTR_A_OFFSET = the end of a statement, which may start with spaces
;; Out: PTR_A = the next statement's base, PTR_A_OFFSET = 1
;; Uses: A, X, Y
;; Errors: Syntax error, Escape
MOVE_TO_NEXT_STATEMENT = $9880

;; Moves PTRA to the start of the next line of the program, printing its number first when TRACE is on.
;;
;; In a program each line is held as a carriage return, the line number high byte first, a length and the text; the
;; program ends with a line number whose high byte has bit 7 set. At the end of the program BASIC goes back to
;; <IMMEDIATE_MODE>.
;; In: PTR_A, Y = the carriage return that ends the current line
;; Out: PTR_A = the next line's length byte, PTR_A_OFFSET = 1, the first character of its text
;; Uses: A, X, Y
;; Entry: MOVE_TO_NEXT_LINE_RETURN = an RTS that <TRACE_LINE_NUMBER> shares
MOVE_TO_NEXT_LINE = $9890

MOVE_TO_NEXT_LINE_ENTER = $98AC

MOVE_TO_NEXT_LINE_1 = $98B7

MOVE_TO_NEXT_LINE_RETURN = $98BB

MOVE_TO_NEXT_LINE_END_OF_PROGRAM = $98BC

;; Raises Type mismatch for <IF_STATEMENT>, from within reach of its branch.
IF_TYPE_MISMATCH = $98BF

;; IF: runs the rest of the line when a condition is true, or the part after ELSE when it is false.
;;
;; The syntax is IF condition [THEN] statements [ELSE statements], where a line number may stand for the statements
;; after THEN or ELSE, as a GOTO. The condition is a number: zero is false and anything else is true; a real number
;; is made an integer first. When it is false the line is searched for an ELSE token, and when there is none the
;; program goes on at the next line.
;; In: PTR_A, PTR_A_OFFSET = the condition
;; Uses: all
;; Errors: Type mismatch when the condition is a string, No such line
;; Entry: GOTO_LINE_OR_STATEMENT = goes to the line whose number is at PTRA, as GOTO does, or runs the statement there
;;   when there is no line number
IF_STATEMENT = $98C2

IF_INTEGER = $98CC

IF_RUN_STATEMENT = $98DE

IF_THEN = $98E1

GOTO_LINE_OR_STATEMENT = $98E3

IF_FALSE = $98F1

IF_FIND_ELSE = $98F3

IF_NO_ELSE = $9902

;; Prints a line number for TRACE, as "[number] ", when it is below the limit TRACE set.
;; In: INT_A, INT_A+1 = the line number
;; Uses: A, X, Y, INT_A, INT_A+1, PRINT_FIELD_WIDTH, WORK, DIGIT_BUFFER..DIGIT_BUFFER+4
;; See: <TRACE_LIMIT>
TRACE_LINE_NUMBER = $9905

;; Prints the 16-bit number in IntA in decimal, with no spaces before it.
;;
;; It finds each digit by subtracting the power of ten for it as many times as it goes, using
;; <POWERS_OF_TEN_LOW> and <POWERS_OF_TEN_HIGH>, then prints them without leading zeros, after spaces that make the
;; number up to the field width. The width is kept in <PRINT_FIELD_WIDTH>, which is changed.
;; In: INT_A, INT_A+1 = the number
;; Uses: A, X, Y, INT_A, INT_A+1, PRINT_FIELD_WIDTH, WORK, DIGIT_BUFFER..DIGIT_BUFFER+4
;; Entry: PRINT_LINE_NUMBER_PADDED = prints the number right-justified in five characters, as LIST does
PRINT_LINE_NUMBER = $991F

PRINT_LINE_NUMBER_PADDED = $9923

PRINT_LINE_NUMBER_WIDTH = $9925

PRINT_LINE_NUMBER_DIGIT = $9929

PRINT_LINE_NUMBER_SUBTRACT = $992E

PRINT_LINE_NUMBER_NEXT = $9943

PRINT_LINE_NUMBER_FIRST = $9948

PRINT_LINE_NUMBER_PAD = $994F

PRINT_LINE_NUMBER_SPACE = $995A

PRINT_LINE_NUMBER_PRINT = $9960

;; The low bytes of 1, 10, 100, 1000 and 10000, the powers of ten <PRINT_LINE_NUMBER> divides by.
;;
;; Indexed by the digit's place, 0 for the units; <POWERS_OF_TEN_HIGH> holds the high bytes.
POWERS_OF_TEN_LOW = $996B

;; Looks for a line in the program by its number.
;;
;; The search starts at PAGE and steps from line to line by their length bytes until it reaches a line whose number
;; is the one wanted or higher. The end of the program's marker, whose high byte is &FF, stops it.
;; In: INT_A, INT_A+1 = the line number
;; Out:
;;   carry = clear when the line was found, set when it was not
;;   FIND_LINE_POINTER = when found, the line's length byte, which PTRA can take with an offset of 1 to run the line;
;;     when not, the carriage return before the first line with a higher number, where the line would go
;;   Y = 2
;; Uses: A
FIND_LINE = $9970

FIND_LINE_LOOP = $9978

FIND_LINE_NEXT = $9980

FIND_LINE_HIGH = $998E

FIND_LINE_DONE = $99A4

;; Raises error 18, "Division by zero".
;;
;; The zero that ends its message is the first byte of <POWERS_OF_TEN_HIGH>, which follows it.
DIVISION_BY_ZERO_ERROR = $99A7

;; The high bytes of 1, 10, 100, 1000 and 10000, the powers of ten <PRINT_LINE_NUMBER> divides by.
;;
;; Indexed by the digit's place, as <POWERS_OF_TEN_LOW> is. Its first byte, the high byte of 1, is also the zero that
;; ends the message of <DIVISION_BY_ZERO_ERROR>.
POWERS_OF_TEN_HIGH = $99B9

;; Divides two integers, for DIV and MOD: the left operand by the next factor at PTRB.
;;
;; Both operands are made integers and their magnitudes divided, 32 bits by 32, by shifting the dividend out into the
;; remainder a bit at a time and subtracting the divisor wherever it goes; each bit of the quotient is shifted into the
;; dividend's place as it moves out. Leading zero bits of the dividend are skipped first. The signs are kept for the
;; caller to apply: DIV's quotient is negative when the signs differ, and MOD's remainder takes the dividend's sign.
;; One dividend is wrong: &80000000 (-2147483648) keeps its magnitude's one set bit in bit 31, which the skip of
;; leading zeros shifts out unseen, so with any divisor both the quotient and the remainder are 0 (&80000000 MOD 3
;; is 0, not -2).
;; In:
;;   A = the type of the left operand, the dividend, in the accumulators, with the flags set from it
;;   PTR_B, PTR_B_OFFSET = the divisor's factor
;; Out:
;;   DIVIDE_QUOTIENT = the quotient of the magnitudes, without its last bit, which is in carry for the caller to
;;     shift in
;;   DIVIDE_REMAINDER = the remainder of the magnitudes
;;   RESULT_SIGN = bit 7 set when the quotient is negative
;;   DIVIDEND_SIGN = bit 7 set when the remainder is negative
;;   EXPRESSION_TYPE = the character after the divisor, which <EVALUATE_POWER> returned in X
;;   Y = 0
;; Uses: A, X, INT_A, BASIC_STACK (used and restored)
;; Errors: Type mismatch when either operand is a string, Division by zero
DIVIDE_INTEGERS = $99BE

DIVIDE_INTEGERS_SKIP_ZEROS = $99F4

DIVIDE_INTEGERS_LOOP = $9A01

DIVIDE_INTEGERS_NO_SUBTRACT = $9A33

DIVIDE_INTEGERS_NEXT = $9A35

DIVIDE_INTEGERS_DONE = $9A38

;; Compares an integer on BASIC's stack with a real number in FPA, as reals; part of <COMPARE_VALUES>.
;; In: X = the character after the right operand
COMPARE_INTEGER_WITH_REAL = $9A39

;; Compares two real numbers, the left in FPA and the right the next sum at PTRB; part of <COMPARE_VALUES>.
COMPARE_REALS = $9A50

;; Compares the real number at <FP_POINTER> with FPA, as FOR's NEXT does with its limit.
;;
;; The number at FP_POINTER is the left operand and FPA the right. It compares the signs, then the exponents and the
;; mantissas byte by byte, turning the answer round when both are negative.
;; In: FP_POINTER = the left operand, FP_A = the right operand, EXPRESSION_TYPE = the value to return in X
;; Out:
;;   zero = set when the two are equal
;;   carry = set when the left operand is the greater or they are equal, clear when it is the smaller
;;   X = EXPRESSION_TYPE
;;   Y = 0
;; Uses: A, FP_B
;; Entry: COMPARE_FP_B_WITH_FP_A = compares FPB, as the left operand, with FPA
COMPARE_REAL_AT_POINTER = $9A5F

COMPARE_FP_B_WITH_FP_A = $9A62

COMPARE_REALS_DONE = $9A92

COMPARE_REALS_DIFFERENT = $9A93

;; Raises Type mismatch for <COMPARE_VALUES>, from within reach of its branches.
COMPARE_TYPE_MISMATCH = $9A9A

;; Compares the value in the accumulators with the next sum at PTRB, for the relational operators.
;;
;; Numbers are compared as integers when both are integers, otherwise as reals; strings are compared character by
;; character by their codes, and when one is the start of the other the shorter is the smaller. The left operand is
;; pushed on BASIC's stack while the right is evaluated, and dropped afterwards.
;; In:
;;   A = the type of the left operand, in the accumulators, with zero and negative set to match it, as
;;     COMPARE_VALUES_X's TXA sets them: the type is branched on by those flags, not tested
;;   PTR_B, PTR_B_OFFSET = the right operand
;; Out:
;;   zero = set when the two are equal
;;   carry = set when the left operand is the greater or they are equal, clear when it is the smaller
;;   X = the character after the right operand
;;   Y = 0
;; Uses: all
;; Errors: Type mismatch when a string is compared with a number
;; Entry: COMPARE_VALUES_X = takes the left operand's type from X
COMPARE_VALUES_X = $9A9D

COMPARE_VALUES = $9A9E

COMPARE_INTEGERS_DONE = $9AE5

;; Compares a string on BASIC's stack with the next sum at PTRB; part of <COMPARE_VALUES>.
;;
;; The string on the stack is its length byte, then its characters; the right operand is in StrA.
COMPARE_STRINGS = $9AE7

COMPARE_STRINGS_SHORTER = $9AFF

COMPARE_STRINGS_LOOP = $9B03

COMPARE_STRINGS_LENGTHS = $9B11

COMPARE_STRINGS_DONE = $9B15

;; Copies PTRA to PTRB, then evaluates the expression there.
;;
;; It falls into <EVALUATE_EXPRESSION>.
;; In: PTR_A, PTR_A_OFFSET = the expression
;; Inherit: <EVALUATE_EXPRESSION> Out
;; Uses: all
EVALUATE_EXPRESSION_A = $9B1D

;; Evaluates the expression at PTRB, of any type: the expression evaluator's top level, for OR and EOR.
;;
;; OR and EOR take integers, real operands being made integers, and work on all 32 bits. Every expression, of any
;; type, passes through this level.
;; In: PTR_B, PTR_B_OFFSET = the expression
;; Out:
;;   A = the value's type, <TYPE_STRING>, <TYPE_INTEGER> or <TYPE_REAL>, with the value in StrA, IntA or FPA
;;   zero = set for a string
;;   negative = set for a real
;;   EXPRESSION_TYPE = the type
;;   X = the first character after the expression, spaces skipped
;;   PTR_B_OFFSET = that character
;; Uses: all
;; Errors: Type mismatch, and the errors of the operators and functions in the expression
EVALUATE_EXPRESSION = $9B29

EVALUATE_EXPRESSION_LOOP = $9B2C

;; OR: the bitwise OR of two integers; part of <EVALUATE_EXPRESSION>.
;;
;; It evaluates the right operand at PTRB, combines it with the left, in the accumulators, and goes back to the loop.
;; Entry: EVALUATE_EXPRESSION_NEXT = drops the left operand from BASIC's stack and goes back to the loop with an
;;   integer
OR_OPERATOR = $9B3A

OR_OPERATOR_LOOP = $9B43

EVALUATE_EXPRESSION_NEXT = $9B4E

;; EOR: the bitwise exclusive OR of two integers; part of <EVALUATE_EXPRESSION>.
EOR_OPERATOR = $9B55

EOR_OPERATOR_LOOP = $9B5E

;; Makes the value in the accumulators an integer and pushes it on BASIC's stack, then evaluates the AND level at
;; PTRB, for the right operand of OR or EOR.
;;
;; It falls into <EVALUATE_AND>.
;; In: A = the value's type, in the accumulators
;; Inherit: <EVALUATE_AND> Out
;; Uses: all
;; Errors: Type mismatch when the value is a string
PUSH_THEN_EVALUATE_AND = $9B6B

;; Evaluates the AND level at PTRB: relations joined by AND, the bitwise AND of two integers.
;; In: PTR_B, PTR_B_OFFSET = the expression
;; Out:
;;   A = the value's type, with the value in the accumulators
;;   X = the first character after it, spaces skipped
;;   PTR_B_OFFSET = just past that character
;; Uses: all
EVALUATE_AND = $9B72

EVALUATE_AND_LOOP = $9B75

AND_OPERATOR = $9B7A

AND_OPERATOR_LOOP = $9B8A

;; Evaluates the relation level at PTRB: a sum, or two sums compared by =, <>, <, <=, > or >=.
;;
;; A comparison gives the integer TRUE (-1) or FALSE (0). <COMPARE_VALUES> compares the two, and each operator turns
;; its flags into the answer. A relation is not followed by another: the next operator is returned in X.
;; In: PTR_B, PTR_B_OFFSET = the expression
;; Out:
;;   A = the value's type, with the value in the accumulators
;;   X = the first character after it, spaces skipped
;;   PTR_B_OFFSET = just past that character
;; Uses: all
;; Errors: Type mismatch when a string is compared with a number
EVALUATE_RELATION = $9B9C

EVALUATE_RELATION_DONE = $9BA7

RELATION_OPERATOR = $9BA8

RELATION_TRUE = $9BB4

RELATION_FALSE = $9BB5

LESS_THAN_OPERATOR = $9BC0

LESS_OR_EQUAL_OPERATOR = $9BD4

NOT_EQUAL_OPERATOR = $9BDF

GREATER_THAN_OPERATOR = $9BE8

GREATER_OR_EQUAL_OPERATOR = $9BFA

;; Raises error 19, "String too long": a string would have more than 255 characters.
STRING_TOO_LONG_ERROR = $9C03

;; +, with strings: joins the left string, in StrA, to the next power at PTRB; part of <EVALUATE_SUM>.
;;
;; The left string is pushed on BASIC's stack while the right is evaluated into StrA. The right string is then moved
;; up in StrA to make room, and the left one copied back from the stack in front of it. An empty right string is
;; the exception: the move takes its length of 0 as 256 and writes as far as &05FF, past StrA, which is
;; GOSUB_STACK_HIGH+25, so joining "" on can change the 26th GOSUB's return address.
;; Errors: Type mismatch when the right operand is a number, String too long
CONCATENATE = $9C15

CONCATENATE_MOVE = $9C2D

;; Evaluates the sum level at PTRB: terms joined by + and -, or strings joined by +.
;;
;; Integers are added and subtracted in 32 bits, with no check for overflow. When either operand is real both are
;; made real.
;; In: PTR_B, PTR_B_OFFSET = the expression
;; Out:
;;   A = the value's type, with the value in the accumulators
;;   X = the first character after it, spaces skipped
;;   PTR_B_OFFSET = just past that character
;; Uses: all
;; Errors: Type mismatch when a string is added to a number or subtracted, String too long
EVALUATE_SUM = $9C42

EVALUATE_SUM_LOOP = $9C45

PLUS_OPERATOR = $9C4E

EVALUATE_SUM_INTEGER = $9C77

;; Raises Type mismatch for <EVALUATE_SUM>, from within reach of its branches.
SUM_TYPE_MISMATCH = $9C88

;; +, with a real left operand: adds the next term at PTRB to it; part of <EVALUATE_SUM>.
;; Entry:
;;   ADD_REALS_POP = adds the real on BASIC's stack to FPA
;;   EVALUATE_SUM_REAL = goes back to the sum's loop with a real, the next operator in EXPRESSION_TYPE
ADD_REALS = $9C8B

ADD_REALS_POP = $9C9B

EVALUATE_SUM_REAL = $9CA1

;; +, with an integer left operand on BASIC's stack and a real right one in FPA; part of <EVALUATE_SUM>.
ADD_INTEGER_AND_REAL = $9CA7

;; -: subtracts the next term at PTRB from the left operand; part of <EVALUATE_SUM>.
MINUS_OPERATOR = $9CB5

;; -, with a real left operand: subtracts the next term at PTRB from it; part of <EVALUATE_SUM>.
SUBTRACT_REALS = $9CE1

SUBTRACT_REALS_POP = $9CF1

;; -, with an integer left operand on BASIC's stack and a real right one in FPA; part of <EVALUATE_SUM>.
SUBTRACT_REAL_FROM_INTEGER = $9CFA

;; *, as real numbers: the parts of <MULTIPLY_OPERATOR> for an operand that is real or too large to multiply as an
;; integer.
;;
;; This entry has an integer left operand on BASIC's stack and an integer right one in IntA. The others:
;; Entry:
;;   MULTIPLY_INTEGER_BY_REAL = an integer left operand on BASIC's stack, a real right one in FPA
;;   MULTIPLY_LEFT_TO_REAL = an integer left operand in IntA, not yet made real; evaluates the right
;;   MULTIPLY_REALS = a real left operand in FPA; evaluates the right
;;   MULTIPLY_REALS_POP = multiplies FPA by the real on BASIC's stack, the next operator in EXPRESSION_TYPE
MULTIPLY_RIGHT_TO_REAL = $9D0E

MULTIPLY_INTEGER_BY_REAL = $9D11

MULTIPLY_LEFT_TO_REAL = $9D1D

MULTIPLY_REALS = $9D20

MULTIPLY_REALS_POP = $9D2C

;; Raises Type mismatch for <MULTIPLY_OPERATOR>, from within reach of its branches.
MULTIPLY_TYPE_MISMATCH = $9D39

;; *: multiplies the left operand by the next power at PTRB; part of <EVALUATE_TERM>.
;;
;; Two integers that both fit in 16 bits, signed, are multiplied as integers: their magnitudes by shifting and adding,
;; to a 32-bit product, then the sign is applied. Anything else is multiplied as real numbers, so a product of larger
;; integers is real.
MULTIPLY_OPERATOR = $9D3C

MULTIPLY_LEFT_SIGN = $9D4E

MULTIPLY_RIGHT_SIGN = $9D69

MULTIPLY_LOOP = $9D8B

MULTIPLY_SHIFT = $9DA6

;; Loads a 32-bit integer result from zero page into IntA, makes it negative when the flags on the stack say so,
;; and goes back to <EVALUATE_TERM>'s loop; the end of *, MOD and DIV.
;; In: the flags pushed with negative set for a negative result, EXPRESSION_TYPE = the next operator
;; Entry: LOAD_SIGNED_RESULT_X = loads the result at X instead of <MULTIPLY_PRODUCT>
LOAD_SIGNED_RESULT = $9DBB

LOAD_SIGNED_RESULT_X = $9DBD

LOAD_SIGNED_RESULT_DONE = $9DC6

;; Joins <MULTIPLY_OPERATOR>, from within reach of <EVALUATE_TERM>'s branch.
EVALUATE_TERM_MULTIPLY = $9DCB

;; Pushes the integer in IntA on BASIC's stack, then evaluates the term level at PTRB, for the right operand of + or
;; -.
;;
;; It falls into <EVALUATE_TERM>.
;; In: INT_A = the left operand
;; Inherit: <EVALUATE_TERM> Out
;; Uses: all
PUSH_THEN_EVALUATE_TERM = $9DCE

;; Evaluates the term level at PTRB: powers joined by *, /, MOD and DIV.
;;
;; / always gives a real. MOD and DIV make both operands integers and divide them with <DIVIDE_INTEGERS>: DIV gives
;; the quotient, rounded towards zero, and MOD the remainder, which has the sign of the left operand.
;; In: PTR_B, PTR_B_OFFSET = the expression
;; Out:
;;   A = the value's type, with the value in the accumulators
;;   X = the first character after it, spaces skipped
;;   PTR_B_OFFSET = just past that character
;; Uses: all
;; Errors: Type mismatch when an operand is a string, Division by zero, and the floating point errors
;; Entry: EVALUATE_TERM_LOOP = looks at the operator in X, with the value so far in the accumulators and its type in A
EVALUATE_TERM = $9DD1

EVALUATE_TERM_LOOP = $9DD4

;; /: divides the left operand by the next power at PTRB, as real numbers; part of <EVALUATE_TERM>.
DIVIDE_OPERATOR = $9DE5

;; MOD: the remainder of dividing the left operand by the next power at PTRB; part of <EVALUATE_TERM>.
MOD_OPERATOR = $9E01

;; DIV: the quotient of dividing the left operand by the next power at PTRB; part of <EVALUATE_TERM>.
DIV_OPERATOR = $9E0A

;; Pushes the integer in IntA on BASIC's stack, then evaluates the power level at PTRB, for the right operand of
;; *, MOD or DIV.
;;
;; It falls into <EVALUATE_POWER>.
;; In: INT_A = the left operand
;; Inherit: <EVALUATE_POWER> Out
;; Uses: all
PUSH_THEN_EVALUATE_POWER = $9E1D

;; Evaluates the power level at PTRB: factors joined by ^, which raises a number to a power.
;;
;; ^ always gives a real. For x^y it splits y into an integer part n and a fraction f, and works out x^n by repeated
;; multiplication and x^f as EXP(f * LN x), multiplying the two. When y is 64 or more in size, n is taken as 0 and
;; the whole of y as the fraction.
;; In: PTR_B, PTR_B_OFFSET = the expression
;; Out:
;;   A = the value's type, with the value in the accumulators
;;   X = the first character after it, spaces skipped
;;   PTR_B_OFFSET = just past that character
;; Uses: all
;; Errors: Type mismatch when an operand is a string, and the floating point errors
EVALUATE_POWER = $9E20

EVALUATE_POWER_LOOP = $9E23

EVALUATE_POWER_SPACE = $9E24

POWER_OPERATOR = $9E35

POWER_FRACTION = $9E59

POWER_FRACTION_PART = $9E6C

POWER_LARGE = $9E88

;; Puts a number in StrA in hexadecimal, as PRINT ~ and STR$~ show it, for <NUMBER_TO_STRING>.
;;
;; A real number is made an integer first. The 32 bits are written as up to eight hexadecimal digits with no leading
;; zeros, at the end of StrA.
;; In: Y = the number's type, with the number in IntA or FPA, STRING_LENGTH = the characters already in StrA
;; Out: STRING_BUFFER, STRING_LENGTH = the string
;; Uses: A, X, Y, DIGIT_BUFFER..DIGIT_BUFFER+7, FP_B_SIGN
HEX_TO_STRING = $9E90

HEX_TO_STRING_INTEGER = $9E96

HEX_TO_STRING_SPLIT = $9E9A

HEX_TO_STRING_FIRST = $9EB0

HEX_TO_STRING_DIGIT = $9EB7

HEX_TO_STRING_ASCII = $9EBF

;; Part of <NUMBER_TO_STRING>: a real number that is not zero, whose sign is put in the string first.
;;
;; A minus sign is put in StrA for a negative number, and FPA's sign byte is set to the "-" too, whose bit 7 is
;; clear, so that FPA is positive from here on. It then makes the number 1 or more, multiplying it by ten as many
;; times as it needs.
;; Entry: NUMBER_TO_STRING_SCALE_UP = scales the number in FPA so that it is 1 or more
NUMBER_TO_STRING_NONZERO = $9EC8

NUMBER_TO_STRING_SCALE_UP = $9ED1

;; Converts a number to the characters PRINT and STR$ show for it, in StrA, in the format @% selects.
;;
;; The third byte of @% chooses the format: <NUMBER_FORMAT_GENERAL> (or any value above 2), <NUMBER_FORMAT_EXPONENT>
;; or <NUMBER_FORMAT_FIXED>. Its second byte is the number of significant digits, from 1 to 10, or in fixed format the
;; number of decimal places; 0 means 10, or no decimal places in fixed format. When PRINT_HEX is set the number goes
;; to <HEX_TO_STRING> instead.
;;
;; The number is made real, and its sign put in the string. It is scaled to be from 1 up to 10, by multiplying or
;; dividing by ten and counting the power of ten in <FORMAT_EXPONENT>. It is rounded by adding half a unit of the last
;; digit to be shown, and rescaled if that makes it 10. Its mantissa is then shifted so that its top four bits are
;; the digit before the point, and each digit is taken from there in turn, the rest being multiplied by ten for the
;; next. Then:
;;
;; - In general format, the trailing zeros and a trailing point are removed. The number is shown with E notation when
;;   its power of ten is as many as the digits or more, or below -1; numbers from 0.1 up to 1, whose power is -1,
;;   are shown with a leading zero instead.
;; - In exponent format there is always one digit before the point, and the E part is padded with spaces to four
;;   characters, so that numbers line up.
;; - In fixed format, a number that would need more than ten significant digits is shown in general format instead.
;; In:
;;   Y = the number's type, <TYPE_INTEGER> or <TYPE_REAL>, with the number in IntA or FPA
;;   AT_PERCENT_DIGITS, AT_PERCENT_FORMAT = the format
;;   PRINT_HEX = bit 7 set for hexadecimal
;; Out: STRING_BUFFER, STRING_LENGTH = the string
;; Uses: A, X, Y, FP_A..FP_A_ROUNDING, FP_B..FP_B_ROUNDING, WORK..WORK+3, FORMAT_EXPONENT, FORMAT_POINT,
;;   EXPRESSION_TYPE, FP_TEMP_1, DIGIT_BUFFER..DIGIT_BUFFER+7
;; Entry: NUMBER_TO_STRING_TEN_DIGITS = converts with ten digits, in the format the caller has put in FORMAT_TYPE,
;;   as STR$ does in general format
NUMBER_TO_STRING = $9EDF

NUMBER_TO_STRING_FORMAT = $9EE8

NUMBER_TO_STRING_NO_DIGITS = $9EF5

NUMBER_TO_STRING_TEN_DIGITS = $9EF9

NUMBER_TO_STRING_DIGITS = $9EFB

NUMBER_TO_STRING_REAL = $9F0F

NUMBER_TO_STRING_ZERO = $9F1D

;; Part of <NUMBER_TO_STRING>: rounding made the number 10, so it starts again as 1 with the power of ten one more.
;; Entry:
;;   NUMBER_TO_STRING_SCALE_DOWN = scales the number in FPA, 1 or more, so that it is below 10; A = its exponent
;;   NUMBER_TO_STRING_ROUND = rounds the number, from 1 up to 10, to the digits to be shown
NUMBER_TO_STRING_CARRY = $9F20

NUMBER_TO_STRING_SCALE_DOWN = $9F25

NUMBER_TO_STRING_DIVIDE = $9F31

NUMBER_TO_STRING_RESCALE = $9F34

NUMBER_TO_STRING_ROUND = $9F39

NUMBER_TO_STRING_HALF = $9F5C

NUMBER_TO_STRING_HALF_LOOP = $9F6B

NUMBER_TO_STRING_ADD_HALF = $9F71

NUMBER_TO_STRING_ALIGN = $9F7E

NUMBER_TO_STRING_ALIGNED = $9F92

;; Part of <NUMBER_TO_STRING>: where the decimal point goes, then the digits and the E part.
;;
;; This entry is for zero, in exponent or fixed format, or a fixed-format number that rounds to no digits.
;; Entry:
;;   NUMBER_TO_STRING_AS_ZERO = shows zero, in fixed format, with its decimal places
;;   NUMBER_TO_STRING_POINT = places the point for the rounded number in FPA
;; In: A = the format for zero, or 0 for a fixed-format number with no digits
NUMBER_TO_STRING_LAYOUT = $9F9C

NUMBER_TO_STRING_AS_ZERO = $9FA0

NUMBER_TO_STRING_POINT = $9FAD

NUMBER_TO_STRING_SMALL = $9FC3

NUMBER_TO_STRING_LEADING_ZEROS = $9FCF

NUMBER_TO_STRING_ZERO_LOOP = $9FDB

NUMBER_TO_STRING_NO_POINT = $9FE4

NUMBER_TO_STRING_SET_POINT = $9FE6

NUMBER_TO_STRING_DIGIT_LOOP = $9FE8

NUMBER_TO_STRING_NEXT_DIGIT = $9FF4

NUMBER_TO_STRING_TRIM = $A002

NUMBER_TO_STRING_TRIMMED = $A00F

NUMBER_TO_STRING_CHECK_EXPONENT = $A011

NUMBER_TO_STRING_EXPONENT = $A015

NUMBER_TO_STRING_EXPONENT_DIGITS = $A028

NUMBER_TO_STRING_PAD = $A038

NUMBER_TO_STRING_DONE = $A03F

;; Puts the digit in the top four bits of FPA's mantissa at the end of StrA, then multiplies the rest of the mantissa
;; by ten, bringing the next digit to the top.
;; In: FP_A_MANTISSA = the digit in its top four bits
;; Uses: A, X, FP_A_MANTISSA..FP_A_ROUNDING
APPEND_MANTISSA_DIGIT = $A040

;; Puts a number from 0 to 99 at the end of StrA in decimal, with no leading zero.
;; In: A = the number
;; Out: X = its tens digit
;; Uses: A
APPEND_DECIMAL_BYTE = $A052

APPEND_DECIMAL_BYTE_TENS = $A055

APPEND_DECIMAL_BYTE_UNITS = $A063

;; Puts a decimal digit at the end of StrA.
;;
;; It falls into <APPEND_CHARACTER>.
;; In: A = the digit, 0-9
;; Out: A = the digit's character
;; Keeps: X, Y
APPEND_DIGIT = $A064

;; Puts a character at the end of StrA.
;; In: A = the character, STRING_LENGTH = the characters already in StrA
;; Out: STRING_LENGTH = one more
;; Uses: FP_B_SIGN
;; Keeps: A, X, Y
APPEND_CHARACTER = $A066

;; Returns from <READ_NUMBER>, which reads a number at PTRB, when the text there does not start a number.
;; In: X = 0
;; Out: carry = clear: no number, A = &FF
;; Uses: FP_A_ROUNDING
NOT_A_NUMBER = $A072

;; Reads a number in decimal at PTRB: digits with an optional decimal point, then an optional exponent, E and a
;; signed number.
;;
;; The digits are gathered as a 40-bit integer in FPA's five mantissa bytes, the rounding byte the lowest, multiplying
;; by ten for each one; <NUMBER_SCALE> counts the power of ten to apply. Once the integer reaches &18 in its top byte,
;; a ten times larger one might not fit, so further digits are dropped: one before the point adds one to the scale,
;; one after it is ignored. A number with no decimal point, a net scale of zero (an exponent may cancel out, as in
;; 1E0) and a value that fits in 31 bits is returned as an integer in IntA. Any other is normalised into FPA and
;; multiplied or divided by ten once for each power of the scale, then rounded.
;; In: A = the first character, a digit or a point, Y = its offset from PTR_B
;; Out: carry = set when a number was read, A = &40 with the number in IntA or &FF with it in FP_A,
;;   PTR_B_OFFSET = just past the number
;; Uses: X, Y, FP_WORK, FP_WORK+5..FP_WORK+7, FP_B
;; See: <NOT_A_NUMBER>
READ_NUMBER = $A07B

READ_NUMBER_NEXT = $A099

READ_NUMBER_POINT = $A0A0

READ_NUMBER_CHARACTER = $A0A8

READ_NUMBER_DIGIT = $A0C2

READ_NUMBER_ADD_DIGIT = $A0C8

READ_NUMBER_EXPONENT = $A0E1

READ_NUMBER_END = $A0E8

READ_NUMBER_REAL = $A0F5

READ_NUMBER_MULTIPLY = $A108

READ_NUMBER_DIVIDE = $A111

READ_NUMBER_ROUND = $A118

READ_NUMBER_DONE = $A11B

READ_NUMBER_INTEGER = $A11F

;; The part of <READ_EXPONENT> for a minus sign: reads the digits and returns their negative.
;; In: Y = the offset from PTR_B of the minus sign
;; Out: A = the exponent's one's complement, carry = set, so that adding A with carry adds the negative exponent,
;;   Y = just past the digits
;; Uses: FP_WORK, FP_WORK+7
READ_NEGATIVE_EXPONENT = $A139

;; Reads a number's exponent, the signed number after its E: an optional sign and up to two digits.
;;
;; No digits give an exponent of zero, and a third digit is left unread.
;; In: Y = the offset from PTR_B of the E
;; Out: A = the exponent, or its one's complement when negative, carry = set when negative, so that adding A with carry
;;   adds the exponent, Y = just past the digits
;; Uses: FP_WORK, FP_WORK+7
;; Entry: READ_EXPONENT_SIGNED = reads the character after the one at Y as the first digit
READ_EXPONENT = $A140

READ_EXPONENT_SIGNED = $A14B

READ_EXPONENT_FIRST = $A14E

READ_EXPONENT_ONE_DIGIT = $A170

READ_EXPONENT_NONE = $A174

;; Adds FPB's mantissa to FPA's, all five bytes, rounding byte included.
;; In: carry = added in
;; Out: carry = the carry out of the top
;; Keeps: X, Y
;; See: <ADD_FP_B_MANTISSA_CARRY>
ADD_FP_B_MANTISSA = $A178

;; Multiplies FPA's five mantissa bytes by ten, as one 40-bit number: four times it plus it, doubled.
;;
;; <READ_NUMBER> gathers its digits with it, and the conversion of numbers to strings takes their digits from the top
;; byte with it.
;; In: carry = clear
;; Out: carry = the bit carried out of the top
;; Uses: X
;; Keeps: A, Y
MULTIPLY_MANTISSA_BY_TEN = $A197

;; Tests FPA for zero and its sign, and makes a zero mantissa a true zero.
;;
;; A zero mantissa also clears the sign, the exponent and its overflow byte.
;; Out: A = 0 for zero, nonzero with bit 7 clear for a positive number (1, or the byte left in FP_A_SIGN by a load,
;;   such as &40 for 1.5), the sign byte for a negative one, zero = FP_A is zero, negative = FP_A is negative
;; Keeps: X, Y
TEST_FP_A = $A1DA

TEST_FP_A_ZERO = $A1ED

TEST_FP_A_DONE = $A1F3

;; Multiplies FPA by ten, as eight times it plus a quarter of that.
;;
;; It adds three to the exponent, then adds a quarter of the mantissa to itself, falling into
;; <ADD_FP_B_MANTISSA_CARRY>. The result is not rounded.
;; Uses: A, FP_B
;; Keeps: X, Y
MULTIPLY_FP_A_BY_TEN = $A1F4

MULTIPLY_FP_A_BY_TEN_1 = $A1FF

;; Adds FPB's mantissa to FPA's, and on a carry out of the top shifts it back in, adding one to the exponent.
;; In: carry = added in
;; Uses: A
;; Keeps: X, Y
;; Entry: SHIFT_IN_MANTISSA_CARRY = only shifts in the carry, when it is set
ADD_FP_B_MANTISSA_CARRY = $A208

SHIFT_IN_MANTISSA_CARRY = $A20B

SHIFT_IN_MANTISSA_CARRY_DONE = $A21D

;; Copies FPA into FPB, all eight bytes.
;; Uses: A
;; Keeps: X, Y
COPY_FP_A_TO_FP_B = $A21E

;; Copies FPA into FPB and halves FPB's mantissa, falling into <HALVE_FP_B_MANTISSA>.
;; Uses: A
;; Keeps: X, Y
COPY_HALF_FP_A_TO_FP_B = $A23F

;; Shifts FPB's five mantissa bytes right one bit, halving the mantissa without changing the exponent.
;; Keeps: A, X, Y
HALVE_FP_B_MANTISSA = $A242

;; Divides FPA by ten, as a sixteenth of it times 1.6.
;;
;; It takes four from the exponent, then multiplies the mantissa by 1.5 and by 1.0625, which make 1.59375, and by
;; 1 + 2^-8, 1 + 2^-16 and 1 + 2^-32, which together make 256/255 to the precision kept, giving 1.6. Each step adds a
;; shifted copy of the mantissa: the first two through FPB shifted by bits, the last three by whole bytes, the last
;; only into the rounding byte, each with the bit below the copy as the carry in. The result is not rounded.
;; Uses: A, FP_B
;; Keeps: X, Y
DIVIDE_FP_A_BY_TEN = $A24D

DIVIDE_FP_A_BY_TEN_1 = $A258

;; Adds A to FPA's rounding byte and carries up through the mantissa, shifting a carry out of the top back in.
;;
;; <ROUND_FP_A> rounds up with it by adding &FF with carry set, which leaves the rounding byte as it was and adds one
;; to the mantissa's lowest byte.
;; In: A = the byte to add, carry = added in
;; Uses: A
;; Keeps: X, Y
ADD_A_TO_MANTISSA = $A2A4

ADD_A_TO_MANTISSA_DONE = $A2BD

;; Converts IntA to a real in FPA.
;;
;; A negative integer is negated in IntA itself, and FPA's sign set. The four bytes become the mantissa, with the
;; exponent of a 32-bit integer, then FPA is normalised.
;; In: INT_A = the integer
;; Out: FP_A = the integer as a real, zero = it is zero
;; Uses: A, X, Y, INT_A
INTEGER_TO_REAL = $A2BE

INTEGER_TO_REAL_SIGN = $A2CD

;; The end of <NORMALISE_FP_A> for a zero mantissa: clears the sign, the exponent and its overflow byte.
;; In: A = 0
;; Out: zero = set
;; Entry: NORMALISE_FP_A_DONE = only returns
NORMALISE_FP_A_ZERO = $A2E6

NORMALISE_FP_A_DONE = $A2EC

;; Converts A, a signed byte, to a real in FPA, falling into <NORMALISE_FP_A>.
;; In: A = the number, -128 to 127
;; Out: FP_A = the number as a real
;; Uses: A, X, Y
BYTE_TO_REAL = $A2ED

BYTE_TO_REAL_MAGNITUDE = $A2FD

;; Normalises FPA: shifts the mantissa left until its top bit is set, taking one from the exponent for each bit.
;;
;; It shifts by whole bytes while the top byte is zero, then by bits. A borrow from the exponent decrements the
;; overflow byte, which <ROUND_FP_A> then reads as an underflow. A zero mantissa makes FPA a true zero.
;; Out: zero = FP_A is zero
;; Uses: A, X, Y
NORMALISE_FP_A = $A303

NORMALISE_FP_A_BYTES = $A313

NORMALISE_FP_A_BITS = $A336

NORMALISE_FP_A_SHIFT = $A33A

;; Loads the packed real at FP_POINTER into FPB, unpacking its sign.
;; In: FP_POINTER = the packed real
;; Out: FP_B = the number, zero = it is zero, Y = 0
;; Uses: A
;; Keeps: X
LOAD_FP_B = $A34E

LOAD_FP_B_MANTISSA = $A37A

;; Stores FPA in <FP_TEMP_2> and points FP_POINTER at it.
;; Out: FP_POINTER = FP_TEMP_2, Y = 4
;; Uses: A
;; Keeps: X
STORE_FP_A_TEMP_2 = $A37D

;; Stores FPA in <FP_TEMP_3> and points FP_POINTER at it.
;; Out: FP_POINTER = FP_TEMP_3, Y = 4
;; Uses: A
;; Keeps: X
STORE_FP_A_TEMP_3 = $A381

;; Stores FPA in <FP_TEMP_1> and points FP_POINTER at it, falling into <STORE_FP_A_PAGE_FOUR>.
;; Out: FP_POINTER = FP_TEMP_1, Y = 4
;; Uses: A
;; Keeps: X
STORE_FP_A_TEMP_1 = $A385

;; Points FP_POINTER at a packed real in page four and stores FPA there, falling into <STORE_FP_A>.
;; In: A = the low byte of its address
;; Out: FP_POINTER = the address, Y = 4
;; Uses: A
;; Keeps: X
STORE_FP_A_PAGE_FOUR = $A387

;; Stores FPA as a packed real at FP_POINTER, its rounding byte dropped.
;;
;; The sign takes the place of the mantissa's top bit. It also clears all but bit 7 of FPA's sign byte.
;; In: FP_POINTER = where to store it
;; Out: Y = 4
;; Uses: A
;; Keeps: X
STORE_FP_A = $A38D

;; Loads <FP_TEMP_1> into FPA, falling into <LOAD_FP_A>.
;; Out: FP_A = the number, zero = it is zero, FP_POINTER = FP_TEMP_1, Y = 0
;; Uses: A
;; Keeps: X
LOAD_FP_A_TEMP_1 = $A3B2

;; Loads the packed real at FP_POINTER into FPA, unpacking its sign.
;; In: FP_POINTER = the packed real
;; Out: FP_A = the number, zero = it is zero, Y = 0
;; Uses: A
;; Keeps: X
LOAD_FP_A = $A3B5

LOAD_FP_A_MANTISSA = $A3E1

;; Converts FPA to an integer in IntA, truncating towards zero.
;;
;; It converts FPA to the fixed format with <REAL_TO_FIXED>, then copies the integer part to IntA.
;; Out: INT_A = the integer, FP_A_MANTISSA = the same integer, FP_B_MANTISSA = the fraction dropped
;; Uses: A
;; Entry: FIXED_TO_INT_A = only copies FPA's mantissa, already in the fixed format, to IntA
;; Errors: 20 (Too big) = the number is 2^31 or more in size
REAL_TO_INTEGER = $A3E4

FIXED_TO_INT_A = $A3E7

;; The part of <REAL_TO_FIXED> for a number below 0.5 in size: the integer part is zero and FPB the whole number.
;; Out: FP_A = zero, FP_B = the number, unchanged
;; Uses: A
REAL_TO_FIXED_SMALL = $A3F8

;; Converts FPA to the fixed format: its integer part in FPA's mantissa and its fraction in FPB's.
;;
;; The mantissa is shifted right into FPB's mantissa, by bytes and then by bits, until the exponent is that of a
;; 32-bit integer. Its four bytes are then the integer part, truncated towards zero, which is negated for a negative
;; number, and FPB's four mantissa bytes the fraction's size, as a binary fraction. A number below 0.5 in size gives an
;; integer part of zero, with FPB a copy of the number instead.
;; Out: FP_A_MANTISSA = the integer part, two's complement, most significant byte first, FP_B_MANTISSA = the fraction
;; Uses: A
;; Keeps: X, Y
;; Errors: 20 (Too big) = the number is 2^31 or more in size
REAL_TO_FIXED = $A3FE

REAL_TO_FIXED_LOOP = $A40C

REAL_TO_FIXED_BITS = $A43C

;; A jump to <TOO_BIG_ERROR> that branches can reach.
JUMP_TOO_BIG = $A450

;; Sets FPB to zero, all eight bytes.
;; Out: A = 0, zero = set
;; Keeps: X, Y
ZERO_FP_B = $A453

;; The end of <REAL_TO_FIXED>, once the exponent has reached that of a 32-bit integer or passed it.
;;
;; Past it, the number was too big. At it, a negative number's integer part is negated, falling into
;; <NEGATE_MANTISSA>.
;; In: zero = the exponent is exactly that of a 32-bit integer
;; Entry: REAL_TO_FIXED_SIGN = only negates the integer part of a negative number
;; Errors: 20 (Too big) = the exponent passed it
REAL_TO_FIXED_LAST = $A466

REAL_TO_FIXED_SIGN = $A468

;; Negates FPA's four mantissa bytes as a two's complement integer.
;; Out: carry = set when the mantissa was zero
;; Uses: A
;; Keeps: X, Y
;; Entry: NEGATE_MANTISSA_DONE = only returns
NEGATE_MANTISSA = $A46C

NEGATE_MANTISSA_DONE = $A485

;; Splits FPA into the integer nearest it and what is left, a fraction of at most a half in size.
;;
;; The integer comes from <REAL_TO_FIXED>. When the fraction is a half or more, the integer is moved one further from
;; zero and the fraction becomes its complement, of the other sign. A number below 0.5 in size is its own fraction.
;; EXP and the ^ operator use it to split off a whole power.
;; Out: FP_A = the fraction, normalised, zero = it is zero, NEAREST_INTEGER = the integer's low byte, signed
;; Uses: A, X, Y, FP_B
;; Errors: 20 (Too big) = the number is 2^31 or more in size
FRACTIONAL_PART = $A486

FRACTIONAL_PART_SPLIT = $A491

FRACTIONAL_PART_DOWN = $A4AE

FRACTIONAL_PART_COMPLEMENT = $A4B0

FRACTIONAL_PART_DONE = $A4B3

;; Adds one to FPA's four mantissa bytes as an integer.
;; Keeps: A, X, Y
;; Errors: 20 (Too big) = the mantissa wraps to zero
INCREMENT_MANTISSA = $A4B6

INCREMENT_MANTISSA_DONE = $A4C6

;; Takes one from FPA's four mantissa bytes as a two's complement integer, by negating, adding one and negating.
;;
;; INT uses it to round a negative number with a fraction down.
;; Uses: A
;; Keeps: X, Y
;; Errors: 20 (Too big) = the mantissa was 1
DECREMENT_MANTISSA = $A4C7

;; Subtracts the packed real at FP_POINTER from FPA, as the negative of it less FPA, rounded.
;; In: FP_POINTER = the packed real
;; Out: FP_A = FP_A less the number, A = &FF
;; Uses: X, Y, FP_B
SUBTRACT_FROM_FP_A = $A4D0

;; Exchanges FPA with the packed real at FP_POINTER, falling into <COPY_FP_B_TO_FP_A>.
;;
;; FPA's rounding byte is lost.
;; In: FP_POINTER = the packed real
;; Out: FP_A = the number, FP_B = the number too, Y = 4
;; Uses: A
;; Keeps: X
EXCHANGE_FP_A = $A4D6

;; Copies FPB into FPA, all eight bytes.
;; Uses: A
;; Keeps: X, Y
;; Entry: COPY_FP_B_MANTISSA_TO_FP_A = copies only the five mantissa bytes, COPY_FP_B_TO_FP_A_DONE = only returns
COPY_FP_B_TO_FP_A = $A4DC

COPY_FP_B_MANTISSA_TO_FP_A = $A4E8

COPY_FP_B_TO_FP_A_DONE = $A4FC

;; Subtracts FPA from the packed real at FP_POINTER, by negating FPA and falling into <ADD_TO_FP_A>.
;; In: FP_POINTER = the packed real
;; Out: FP_A = the number less FP_A
;; Uses: A, X, Y, FP_B
SUBTRACT_FP_A_FROM = $A4FD

;; Adds the packed real at FP_POINTER to FPA, rounded.
;; In: FP_POINTER = the packed real
;; Out: FP_A = the sum
;; Uses: A, X, Y, FP_B
;; Errors: 20 (Too big) = the sum is too large
ADD_TO_FP_A = $A500

;; Adds FPB to FPA, rounded.
;; Out: FP_A = the sum
;; Uses: A, X, Y
;; Errors: 20 (Too big) = the sum is too large
ADD_FP_B_TO_FP_A = $A505

;; Adds FPB to FPA without rounding.
;;
;; The number with the smaller exponent is shifted right to line up with the other, by bytes and then by bits; if it
;; would be shifted 37 bits or more it is too small to count, and the other is the sum. Mantissas of the same sign are
;; added; of opposite signs, the smaller is taken from the larger, which gives the sign, and the result normalised.
;; Out: FP_A = the sum
;; Uses: A, X, Y, FP_B
ADD_FP_B_UNROUNDED = $A50B

ADD_FP_B_UNROUNDED_B_BYTES = $A528

ADD_FP_B_UNROUNDED_B_BITS = $A53D

ADD_FP_B_UNROUNDED_B_BIT = $A543

ADD_FP_B_UNROUNDED_SHIFT_A = $A552

ADD_FP_B_UNROUNDED_A_BYTES = $A564

ADD_FP_B_UNROUNDED_A_BITS = $A579

ADD_FP_B_UNROUNDED_A_BIT = $A57F

ADD_FP_B_UNROUNDED_EXPONENT = $A58C

ADD_FP_B_UNROUNDED_ALIGNED = $A590

ADD_FP_B_UNROUNDED_COMPARED = $A5B7

ADD_FP_B_UNROUNDED_SAME_SIGN = $A5DF

ADD_FP_B_UNROUNDED_A_LARGER = $A5E3

MULTIPLY_ZERO = $A605

;; Multiplies FPA by the packed real at FP_POINTER, without normalising or rounding.
;;
;; The exponents are added. FPA's mantissa moves to <MULTIPLIER>, and for each of its 32 bits, from the top, FPB's
;; mantissa is halved and, when the bit is set, added to FPA's, so the product is at least a quarter.
;; In: FP_POINTER = the packed real
;; Out: FP_A = the product, not normalised
;; Uses: A, X, Y, FP_B, FP_WORK..FP_WORK+4
;; Entry: MULTIPLY_FP_A_BY_FP_B = multiplies FPA by FPB, both not zero
MULTIPLY_FP_A_UNNORMALISED = $A606

MULTIPLY_FP_A_BY_FP_B = $A613

MULTIPLY_FP_A_BY_FP_B_1 = $A61D

MULTIPLY_FP_A_BY_FP_B_2 = $A625

MULTIPLY_FP_A_BY_FP_B_MOVE = $A629

MULTIPLY_FP_A_BY_FP_B_LOOP = $A63A

MULTIPLY_FP_A_BY_FP_B_NEXT = $A652

;; Multiplies FPA by the packed real at FP_POINTER, normalised and rounded.
;; In: FP_POINTER = the packed real
;; Out: FP_A = the product
;; Uses: A, X, Y, FP_B, FP_WORK..FP_WORK+4
;; Errors: 20 (Too big) = the product is too large
MULTIPLY_FP_A = $A656

;; Normalises FPA and rounds it, falling into <ROUND_FP_A>.
;; Uses: A, X, Y
;; Errors: 20 (Too big) = the exponent overflowed
NORMALISE_AND_ROUND_FP_A = $A659

;; Rounds FPA's mantissa to its four significant bytes, and checks the exponent.
;;
;; A rounding byte above &80 rounds up, one below rounds down, and exactly &80 sets the mantissa's lowest bit. A carry
;; out of the top is shifted back in. Then the rounding byte is cleared, and the exponent's overflow byte checked: an
;; overflow is an error, and an underflow makes FPA zero.
;; Uses: A
;; Keeps: X, Y
;; Errors: 20 (Too big) = the exponent overflowed
ROUND_FP_A = $A65C

;; Raises error 20, "Too big": a real too large for its result.
;;
;; It sits in the middle of <ROUND_FP_A>, which jumps over it; the code after it is ROUND_FP_A's.
TOO_BIG_ERROR = $A66C

ROUND_FP_A_HALF = $A676

ROUND_FP_A_CHECK = $A67C

;; Sets FPA to zero, all eight bytes.
;; Out: A = 0, zero = set
;; Keeps: X, Y
;; Entry: ZERO_FP_A_DONE = only returns
ZERO_FP_A = $A686

ZERO_FP_A_DONE = $A698

;; Sets FPA to one.
;; Out: A = &81, FP_A's exponent, zero = clear, negative = set
;; Uses: Y
;; Keeps: X
ONE_FP_A = $A699

;; Sets FPA to its reciprocal, 1 divided by it.
;; Out: FP_A = 1 / FP_A, FP_TEMP_1 = FP_A as it was
;; Uses: A, X, Y, FP_B, FP_POINTER, FP_WORK..FP_WORK+3
;; Errors: 18 (Division by zero) = FP_A is zero
RECIPROCAL_FP_A = $A6A5

;; Divides the packed real at FP_POINTER by FPA.
;; In: FP_POINTER = the packed real
;; Out: FP_A = the number divided by FP_A
;; Uses: A, X, Y, FP_B, FP_WORK..FP_WORK+3
;; Errors: 18 (Division by zero) = FP_A is zero, 20 (Too big) = the quotient is too large
DIVIDE_BY_FP_A = $A6AD

;; A jump to the "Division by zero" error that branches can reach.
JUMP_DIVISION_BY_ZERO = $A6BB

;; TAN: the tangent of an angle in radians, as in TAN(X).
;;
;; It reduces the angle to within a quarter turn of zero with <REDUCE_ANGLE>, then divides the sine by the cosine, both
;; found from the reduced angle by <SIN_QUADRANT>, the cosine with the quadrant one more.
;; Out: FP_A = the tangent, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1..FP_TEMP_4, FP_WORK..FP_WORK+7, SERIES_POINTER
;; Errors: 23 (Accuracy lost) = the angle is 2^23 or more in size
TAN_FUNCTION = $A6BE

;; Divides FPA by the packed real at FP_POINTER, normalised and rounded.
;;
;; A zero FPA is returned at once, before the divisor is loaded, so 0 divided by 0 is 0 here, not an error.
;; In: FP_POINTER = the packed real
;; Out: FP_A = FP_A divided by the number
;; Uses: A, X, Y, FP_B, FP_WORK..FP_WORK+3
;; Errors: 18 (Division by zero) = the number is zero and FPA is not, 20 (Too big) = the quotient is too large
DIVIDE_FP_A = $A6E7

;; Divides FPA by FPB, normalised and rounded.
;;
;; The exponents are subtracted. The quotient is made a bit at a time by long division of the mantissas: 32 bits into
;; <QUOTIENT>, then seven more into the rounding byte, and the result normalised and rounded.
;; Out: FP_A = FP_A divided by FP_B
;; Uses: A, X, Y, FP_WORK..FP_WORK+3
;; Errors: 20 (Too big) = the quotient is too large
DIVIDE_FP_A_BY_FP_B = $A6F1

DIVIDE_FP_A_BY_FP_B_1 = $A701

DIVIDE_FP_A_BY_FP_B_2 = $A70A

DIVIDE_FP_A_BY_FP_B_LOOP = $A70C

DIVIDE_FP_A_BY_FP_B_COMPARED = $A724

DIVIDE_FP_A_BY_FP_B_SUBTRACT = $A726

DIVIDE_FP_A_BY_FP_B_NEXT = $A73F

DIVIDE_FP_A_BY_FP_B_ROUNDING_LOOP = $A754

DIVIDE_FP_A_BY_FP_B_ROUNDING_COMPARED = $A76C

DIVIDE_FP_A_BY_FP_B_ROUNDING_SUBTRACT = $A76E

DIVIDE_FP_A_BY_FP_B_ROUNDING_NEXT = $A787

;; Raises error 21, "-ve root": SQR of a negative number.
NEGATIVE_ROOT_ERROR = $A7A9

;; SQR: the square root of a number, as in SQR(2).
;;
;; It starts from a guess with half the exponent and the same mantissa, then improves it five times by Newton's
;; method, taking the mean of the guess and the number divided by it.
;; Out: FP_A = the square root, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_2, FP_WORK..FP_WORK+3, FP_WORK+7
;; Entry: SQR_FP_A = takes the number in FPA
;; Errors: 21 (-ve root) = the number is negative
SQR_FUNCTION = $A7B4

SQR_FP_A = $A7B7

SQR_FP_A_LOOP = $A7CF

SQR_FP_A_DONE = $A7E6

;; Points FP_POINTER at <FP_TEMP_4>.
;; Out: FP_POINTER = FP_TEMP_4
;; Uses: A
;; Keeps: X, Y
POINT_AT_FP_TEMP_4 = $A7E9

;; Points FP_POINTER at <FP_TEMP_2>.
;; Out: FP_POINTER = FP_TEMP_2
;; Uses: A
;; Keeps: X, Y
POINT_AT_FP_TEMP_2 = $A7ED

;; Points FP_POINTER at <FP_TEMP_3>.
;; Out: FP_POINTER = FP_TEMP_3
;; Uses: A
;; Keeps: X, Y
POINT_AT_FP_TEMP_3 = $A7F1

;; Points FP_POINTER at <FP_TEMP_1>, falling into <POINT_AT_PAGE_FOUR>.
;; Out: FP_POINTER = FP_TEMP_1
;; Uses: A
;; Keeps: X, Y
POINT_AT_FP_TEMP_1 = $A7F5

;; Points FP_POINTER at a packed real in page four.
;; In: A = the low byte of its address
;; Out: FP_POINTER = the address
;; Uses: A
;; Keeps: X, Y
POINT_AT_PAGE_FOUR = $A7F7

;; LN: the natural logarithm of a number, as in LN(10).
;;
;; The number is split into a power of two, n, and a mantissa y from about 0.707 to 1.414, so that t = y - 1 is small.
;; Then ln(y) = t + t^2 times <LN_SERIES> evaluated at t, and the logarithm is that plus n times ln 2.
;; Out: FP_A = the logarithm, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_4, FP_WORK..FP_WORK+5, SERIES_POINTER
;; Entry: LN_FP_A = takes the number in FPA
;; Errors: 22 (Log range) = the number is zero or negative
LN_FUNCTION = $A7FE

LN_FP_A = $A801

LOG_RANGE_ERROR = $A808

LN_FP_A_POSITIVE = $A814

LN_FP_A_HIGH = $A82A

LN_FP_A_SCALE = $A82C

;; log e, the base ten logarithm of e: 0.4342944819. LOG multiplies the natural logarithm by it.
LOG10_E = $A869

;; ln 2, the natural logarithm of two: 0.6931471806.
LN_2 = $A86E

;; The coefficients of the continued fraction for LN (<EVALUATE_CONTINUED_FRACTION>): the count less one, then the
;; coefficients, innermost first.
;;
;; At t, it gives (ln(1 + t) - t) / t^2, which starts -1/2 + t/3.
LN_SERIES = $A873

;; Evaluates a series of coefficients at FPA, as a continued fraction.
;;
;; The table's first byte is the number of coefficients less one, and five-byte packed reals follow. The value starts
;; as the first coefficient, then for each of the others it becomes that coefficient plus x divided by the value, so a
;; table c0, c1, ... cn gives cn + x / (... + x / (c1 + x / c0)). The table needs at least two coefficients: a count
;; byte of 0 is decremented to &FF before it is tested, and the loop runs on past the table.
;; In: A = the table's address, low byte, Y = its high byte, FP_A = x
;; Out: FP_A = the value, FP_TEMP_1 = x
;; Uses: A, X, Y, FP_B, FP_POINTER, SERIES_POINTER, FP_WORK..FP_WORK+5
;; Errors: 18 (Division by zero) = a value on the way is zero
EVALUATE_CONTINUED_FRACTION = $A897

EVALUATE_SERIES_FIRST = $A8AA

EVALUATE_SERIES_LOOP = $A8B5

;; ACS: the arc-cosine of a number, in radians, as in ACS(0.5): pi/2 less its arc-sine.
;; Out: FP_A = the angle, 0 to pi, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1..FP_TEMP_3, FP_WORK..FP_WORK+7, SERIES_POINTER
;; Errors: 21 (-ve root) = the number is more than 1 in size
ACS_FUNCTION = $A8D4

;; ASN: the arc-sine of a number, in radians, as in ASN(0.5).
;;
;; It is ATN of x / SQR(1 - x^2), or pi/2 when that is infinite. A negative number is made positive and its result
;; negated.
;; Out: FP_A = the angle, -pi/2 to pi/2, A = &FF, or &80 for a negative angle
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1..FP_TEMP_3, FP_WORK..FP_WORK+7, SERIES_POINTER
;; Errors: 21 (-ve root) = the number is more than 1 in size
ASN_FUNCTION = $A8DA

ASN_POSITIVE = $A8EA

;; Loads pi/2 into FPA. PI uses it, and doubles it.
;; Out: FP_A = pi/2, A = &FF, FP_POINTER = HALF_PI
;; Uses: Y
;; Keeps: X
;; Entry: TRIG_RETURN_REAL = only returns A = &FF
LOAD_HALF_PI = $A8FE

TRIG_RETURN_REAL = $A904

;; ATN: the arc-tangent of a number, in radians, as in ATN(1).
;;
;; A negative number is made positive and its result negated.
;; Out: FP_A = the angle, -pi/2 to pi/2, A = &FF, or &80 for a negative angle
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_3, FP_WORK..FP_WORK+5, SERIES_POINTER
;; Entry: ATN_FP_A = takes the number in FPA, MAKE_FP_A_NEGATIVE = makes FPA negative, returning A = &80
ATN_FUNCTION = $A907

ATN_FP_A = $A90A

MAKE_FP_A_NEGATIVE = $A916

;; The arc-tangent of a positive FPA. Below 1 it is <ATN_BELOW_ONE>; from 1 up, pi/2 less the arc-tangent of 1/x,
;; falling into <HALF_PI_LESS_FP_A>.
;; Out: FP_A = the angle, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_3, FP_WORK..FP_WORK+5, SERIES_POINTER
ATN_POSITIVE = $A91B

;; Sets FPA to pi/2 less FPA, taking off pi/2 in two parts for accuracy.
;; Out: FP_A = pi/2 - FP_A, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER
HALF_PI_LESS_FP_A = $A927

;; The arc-tangent of FPA from 0 up to 1: x times <ATN_SERIES> evaluated at x - 1/2.
;;
;; Below 2^-14 the arc-tangent is the number itself.
;; Out: FP_A = the angle, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_3, FP_WORK..FP_WORK+5, SERIES_POINTER
ATN_BELOW_ONE = $A936

;; The coefficients of the continued fraction for ATN (<EVALUATE_CONTINUED_FRACTION>): the count less one, then the
;; coefficients, innermost first.
;;
;; At u = x - 1/2, it gives ATN(x) / x, for x from 0 up to 1. Its last coefficient is 2 ATN(1/2).
ATN_SERIES = $A95A

;; COS: the cosine of an angle in radians, as in COS(PI): the sine of the angle a quarter turn on.
;; Out: FP_A = the cosine, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1..FP_TEMP_3, FP_WORK..FP_WORK+7, SERIES_POINTER
;; Errors: 23 (Accuracy lost) = the angle is 2^23 or more in size
COS_FUNCTION = $A98D

;; SIN: the sine of an angle in radians, as in SIN(PI/2), falling into <SIN_QUADRANT>.
;; Out: FP_A = the sine, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1..FP_TEMP_3, FP_WORK..FP_WORK+7, SERIES_POINTER
;; Errors: 23 (Accuracy lost) = the angle is 2^23 or more in size
SIN_FUNCTION = $A998

;; The sine of an angle given as a reduced angle and a number of quarter turns.
;;
;; In the third and fourth quarters, the sine is the negative of that in the first and second.
;; In: FP_A = the reduced angle, -pi/4 to pi/4, QUADRANT = the quarter turns to add
;; Out: FP_A = the sine, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1..FP_TEMP_3, FP_WORK..FP_WORK+5, SERIES_POINTER, QUADRANT
SIN_QUADRANT = $A99E

;; The sine of a reduced angle, or its cosine when bit 0 of QUADRANT is set, falling into <ROOT_ONE_LESS_SQUARE>
;; for the cosine.
;; In: FP_A = the reduced angle, -pi/4 to pi/4, QUADRANT = bit 0 set for the cosine
;; Out: FP_A = the sine or cosine, A = &FF, QUADRANT = shifted right one bit for the sine; for the cosine 0, as
;;   <SQR_FP_A> counts it down
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1..FP_TEMP_3, FP_WORK..FP_WORK+5, SERIES_POINTER
SIN_OR_COS_REDUCED = $A9AA

;; Sets FPA to the square root of 1 - FPA^2: the cosine of an angle from its sine, or the reverse.
;; Out: FP_A = the root, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_2, FP_WORK..FP_WORK+3, FP_WORK+7
;; Errors: 21 (-ve root) = FP_A is more than 1 in size
ROOT_ONE_LESS_SQUARE = $A9B1

;; The sine of a reduced angle r: r times <SIN_SERIES> evaluated at r^2.
;; In: FP_A = the angle, -pi/4 to pi/4
;; Out: FP_A = the sine, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_3, FP_WORK..FP_WORK+5, SERIES_POINTER
SIN_REDUCED = $A9C3

;; Reduces an angle to within an eighth of a turn of zero by taking off a whole number of quarter turns.
;;
;; The quarter turns are the angle divided by pi/2, rounded to the nearest whole number, n. The angle less n times
;; pi/2 is found in two steps, with pi/2 as a coarse part and a small adjustment, so that few bits of the angle are
;; lost.
;; In: FP_A = the angle, in radians
;; Out: FP_A = the angle less n times pi/2, QUADRANT = n's low byte
;; Uses: A, X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_2
;; Errors: 23 (Accuracy lost) = the angle is 2^23 or more in size
REDUCE_ANGLE = $A9D3

REDUCE_ANGLE_NORMALISE = $AA0E

REDUCE_ANGLE_NONE = $AA35

;; Raises error 23, "Accuracy lost": SIN, COS or TAN of an angle too large to reduce.
ACCURACY_LOST_ERROR = $AA38

;; Points FP_POINTER at <MINUS_HALF_PI_COARSE>.
;; Out: FP_POINTER = MINUS_HALF_PI_COARSE
;; Uses: A
;; Keeps: X, Y
POINT_AT_MINUS_HALF_PI_COARSE = $AA48

;; Points FP_POINTER at <HALF_PI_ADJUSTMENT>, falling into <POINT_AT_MATHS_CONSTANT>.
;; Out: FP_POINTER = HALF_PI_ADJUSTMENT
;; Uses: A
;; Keeps: X, Y
POINT_AT_HALF_PI_ADJUSTMENT = $AA4C

;; Points FP_POINTER at one of the constants in the page with pi/2.
;; In: A = the low byte of its address
;; Out: FP_POINTER = the address
;; Uses: A
;; Keeps: X, Y
POINT_AT_MATHS_CONSTANT = $AA4E

;; Points FP_POINTER at <HALF_PI>.
;; Out: FP_POINTER = HALF_PI
;; Uses: A
;; Keeps: X, Y
POINT_AT_HALF_PI = $AA55

;; -pi/2 to only 12 significant bits, -1.57080078125, so that small multiples of it are exact. REDUCE_ANGLE and
;; HALF_PI_LESS_FP_A add it, then <HALF_PI_ADJUSTMENT>.
MINUS_HALF_PI_COARSE = $AA59

;; What <MINUS_HALF_PI_COARSE> lacks of -pi/2: 4.454455111E-6.
HALF_PI_ADJUSTMENT = $AA5E

;; pi/2: 1.570796327.
HALF_PI = $AA63

;; pi/180, the radians in a degree: 0.01745329252. RAD multiplies by it.
RADIANS_PER_DEGREE = $AA68

;; 180/pi, the degrees in a radian: 57.29577951. DEG multiplies by it.
DEGREES_PER_RADIAN = $AA6D

;; The coefficients of the continued fraction for SIN (<EVALUATE_CONTINUED_FRACTION>): the count less one, then the
;; coefficients, innermost first.
;;
;; At r^2, it gives SIN(r) / r, which starts 1 - r^2/6, for r from -pi/4 to pi/4.
SIN_SERIES = $AA72

;; EXP: e raised to the power of a number, as in EXP(1).
;;
;; The number is split into the nearest whole number n and a fraction f of at most a half in size. The result is e^n,
;; by repeated multiplication, times e^f from <EXP_SERIES>, falling into <MULTIPLY_BY_FP_TEMP_3> for the product. From
;; -89.5 down the result is zero.
;; Out: FP_A = the power, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_TEMP_3, FP_WORK..FP_WORK+7, SERIES_POINTER
;; Entry: EXP_FP_A = takes the number in FPA
;; Errors: 24 (Exp range) = the number is 89.5 or more
EXP_FUNCTION = $AA91

EXP_FP_A = $AA94

EXP_FP_A_OUT_OF_RANGE = $AAA2

EXP_RANGE_ERROR = $AAAC

EXP_FP_A_IN_RANGE = $AAB8

;; Multiplies FPA by <FP_TEMP_3>, normalised and rounded.
;; Out: FP_A = the product, A = &FF, FP_POINTER = FP_TEMP_3
;; Uses: X, Y, FP_B, FP_WORK..FP_WORK+4
;; Errors: 20 (Too big) = the product is too large
MULTIPLY_BY_FP_TEMP_3 = $AAD1

;; Sets FPA to e^FPA with <EXP_SERIES>, for FPA at most a half in size.
;; Out: FP_A = the power, A = &FF
;; Uses: X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_WORK..FP_WORK+5, SERIES_POINTER
EXP_FRACTION = $AADA

;; e, the base of natural logarithms: 2.718281828.
EULER_E = $AAE4

;; The coefficients of the continued fraction for EXP (<EVALUATE_CONTINUED_FRACTION>): the count less one, then the
;; coefficients, innermost first.
;;
;; At f, it gives e^f, which starts 1 + f/(1 - f/2), for f from -0.5 to 0.5.
EXP_SERIES = $AAE9

;; Raises FPA to a whole power, -128 to 127, by repeated multiplication.
;;
;; A negative power raises the reciprocal to the positive one. EXP and the ^ operator use it.
;; In: A = the power, signed
;; Out: FP_A = the result
;; Uses: A, X, Y, FP_B, FP_POINTER, FP_TEMP_1, FP_WORK..FP_WORK+4
;; Errors: 18 (Division by zero) = FP_A is zero and the power negative, 20 (Too big) = the result is too large
RAISE_TO_POWER = $AB12

RAISE_TO_POWER_POSITIVE = $AB1E

RAISE_TO_POWER_LOOP = $AB25

RAISE_TO_POWER_DONE = $AB32

;; ADVAL: reads an analogue channel or a buffer's status: ADVAL(n).
;;
;; The number is passed to OSBYTE &80 in X: 1-4 read the analogue to digital converter's channels, 0 the fire buttons
;; and the last channel converted, and a negative number a buffer's free space or contents. The result is the 16-bit
;; value OSBYTE returns in X and Y.
;; Out: INT_A = the value, A = &40 (an integer)
ADVAL_FUNCTION = $AB33

;; POINT(: reads the logical colour of a graphics point: POINT(X,Y).
;;
;; The coordinates go to OSWORD 9 in IntA's four bytes, X then Y, and the colour comes back in the fifth byte, &2E,
;; which is &FF when the point is off the screen.
;; Out: INT_A = the colour, or -1 off the screen, A = &40 (an integer)
POINT_FUNCTION = $AB41

;; POS: gives the column of the text cursor.
;; Out: INT_A = the column, A = &40 (an integer)
POS_FUNCTION = $AB6D

;; VPOS: gives the row of the text cursor.
;; Out: INT_A = the row, A = &40 (an integer)
VPOS_FUNCTION = $AB76

;; SGN of a real number in FPA: gives -1, 0 or 1 as an integer.
;; In: FP_A = the number
;; Out: INT_A = the sign, A = &40 (an integer)
SGN_REAL = $AB7F

;; SGN: gives the sign of a number: SGN(n) is -1 when n is negative, 0 when it is zero and 1 when it is positive.
;; Out: INT_A = the sign, A = &40 (an integer)
;; Errors: "Type mismatch" for a string
;; Entry: SGN_MINUS_ONE = gives -1 (TRUE), SGN_PLUS_ONE = gives 1, SGN_RETURN = gives the integer in A
SGN_FUNCTION = $AB88

SGN_MINUS_ONE = $AB9D

SGN_PLUS_ONE = $ABA0

SGN_RETURN = $ABA2

SGN_ZERO = $ABA5

;; LOG: gives the common logarithm, to base 10: LOG(n).
;;
;; It takes the natural logarithm and multiplies it by 1/LN 10.
;; Out: FP_A = the logarithm, A = &FF (a real)
;; See: <LN_FUNCTION>
LOG_FUNCTION = $ABA8

;; RAD: converts an angle in degrees to radians: RAD(n).
;; Out: FP_A = the angle in radians, A = &FF (a real)
RAD_FUNCTION = $ABB1

;; Multiplies FPA by a packed real constant, for LOG, RAD and DEG.
;; In: Y = the constant's address low, A = its high byte, FP_A = the number
;; Out: FP_A = the product, A = &FF (a real)
;; Uses: X, Y, FP_POINTER
MULTIPLY_BY_CONSTANT = $ABB8

;; DEG: converts an angle in radians to degrees: DEG(n).
;; Out: FP_A = the angle in degrees, A = &FF (a real)
DEG_FUNCTION = $ABC2

;; PI: gives pi, 3.14159265.
;;
;; It loads pi/2 and doubles it by adding one to the exponent; TAY then sets the flags from A again, negative for a
;; real result, after INC has changed them.
;; Out: FP_A = pi, A/Y = &FF (a real)
PI_FUNCTION = $ABCB

;; USR: calls machine code and returns its registers: USR(address).
;;
;; As for CALL, the routine is entered with A, X and Y from the low bytes of A%, X% and Y%, and the carry from bit 0
;; of C%. When it returns, the result holds its registers: A in the low byte, then X, Y and the status register in the
;; high byte.
;; Out: INT_A = P, Y, X, A from high byte to low, A = &40 (an integer)
;; See: <CALL_STATEMENT>
USR_FUNCTION = $ABD2

;; Raises "Type mismatch", for SGN and EVAL; a jump within branch reach.
EVAL_TYPE_MISMATCH = $ABE6

;; EVAL: evaluates a string as an expression: EVAL(string).
;;
;; The string, with a carriage return added, is pushed on BASIC's stack and tokenised there, as if it were the middle
;; of a statement, so that PAGE and the other pseudo-variables become their function tokens, and numbers are not line
;; numbers. Then PTRB is pointed at it and the expression is evaluated. PTRB is kept on the 6502 stack meanwhile.
;;
;; The string can be at most 254 characters. At 255 the length wraps to 0 when the carriage return is counted: the
;; carriage return goes to &05FF, GOSUB_STACK_HIGH+25, changing a 26th GOSUB's return address, and an empty string is
;; pushed, so EVAL reads whatever is on BASIC's stack instead.
;; Out: A = EXPRESSION_TYPE = the type of the result, with the result in its accumulator
;; Errors: "Type mismatch" when the argument is not a string, and any error in the expression
;; Entry: EVAL_RESTORE_PTR_B = pulls PTRB's offset and address from the 6502 stack and returns the type in
;;   EXPRESSION_TYPE (VAL ends here too)
EVAL_FUNCTION = $ABE9

EVAL_POINTED = $AC0F

EVAL_RESTORE_PTR_B = $AC23

;; VAL: gives the number at the start of a string: VAL(string).
;;
;; Spaces and a sign may come before the number, and anything after it is ignored. A string with no number gives 0.
;; Out: A = EXPRESSION_TYPE = &40 or &FF, with the number in IntA or FPA
;; Errors: "Type mismatch" when the argument is not a string
VAL_FUNCTION = $AC2F

;; Reads the number at the start of StrA, for VAL and INPUT.
;;
;; The string is ended with a zero, so that the number reader stops there, and PTRB is pointed at it while it is read.
;; Leading spaces and a + or - sign are allowed; a minus negates the number read.
;; In: STRING_BUFFER, STRING_LENGTH = the string
;; Out: A = EXPRESSION_TYPE = &40 for an integer in INT_A, or &FF for a real in FP_A
;; Keeps: PTR_B, PTR_B_OFFSET
STRING_TO_NUMBER = $AC34

STRING_TO_NUMBER_READ = $AC5E

STRING_TO_NUMBER_MINUS = $AC66

STRING_TO_NUMBER_DONE = $AC73

;; INT: gives the largest integer not greater than a number: INT(n), so INT(-1.5) is -2.
;;
;; A real number is split into its integer part and its fraction; a negative number with a fraction is then one less.
;; Out: INT_A = the integer, A = &40 (an integer)
;; Errors: "Type mismatch" for a string
INT_FUNCTION = $AC78

INT_TO_INT_A = $AC95

INT_RETURN = $AC9A

;; Raises "Type mismatch", for VAL, INT, ASC and INSTR(; a jump within branch reach.
INT_TYPE_MISMATCH = $AC9B

;; ASC: gives the ASCII code of the first character of a string: ASC(string), or -1 for an empty string.
;; Out: INT_A = the code, A = &40 (an integer)
;; Errors: "Type mismatch" when the argument is not a string
;; Entry: ASC_RETURN = gives the integer in A
ASC_FUNCTION = $AC9E

ASC_RETURN = $ACAA

;; INKEY: waits a time for a key, or tests a key: INKEY(n).
;;
;; With n from 0 to 32767, it waits up to n hundredths of a second and gives the key's ASCII code, or -1 when no key
;; was pressed. With n from -1 to -128, it tests the key whose internal number is -n-1 (INKEY(-1) is SHIFT, internal
;; key 0), giving -1 (TRUE) when it is pressed and 0 when it is not.
;; Out: INT_A = the key or the result, A = &40 (an integer)
;; See: <READ_INKEY>
INKEY_FUNCTION = $ACAD

;; EOF: tells whether the end of an open file has been reached: EOF#channel.
;; Out: INT_A = -1 (TRUE) at the end, 0 (FALSE) otherwise, A = &40 (an integer)
EOF_FUNCTION = $ACB8

;; TRUE: gives -1, the value of a true condition.
;;
;; The other functions jump here for -1.
;; Out: INT_A = -1, A = &40 (an integer)
TRUE_FUNCTION = $ACC4

;; NOT: gives the bitwise inverse of an integer: NOT n, so NOT TRUE is FALSE.
;; Out: INT_A = the inverse, A = &40 (an integer)
NOT_FUNCTION = $ACD1

NOT_FUNCTION_LOOP = $ACD6

;; INSTR(: finds one string in another: INSTR(string, search [, start]).
;;
;; It gives the position, counting from 1, of the first copy of the search string at or after the start position
;; (1 if left out; only its low byte is used, and 0 is taken as 1, so 256 starts at 1), or 0 if there is none. An
;; empty search string is found at the start position up to LEN(string)+1, and beyond that gives 0, as the length is
;; checked first: INSTR("ABC","",4) is 4 and INSTR("ABC","",5) is 0. The string searched is kept on BASIC's stack, the search
;; string in StrA, and IntA holds the position being tried (INT_A), the number of positions left to try (INT_A+1)
;; and the start less one (INT_A+3); WORK points to the characters being compared.
;; Out: INT_A = the position, or 0, A = &40 (an integer)
;; Uses: X, Y, WORK
;; Errors: "Type mismatch" when either string is not a string, "Missing ," and "Missing )"
INSTR_FUNCTION = $ACE2

INSTR_MISSING_COMMA = $AD03

INSTR_START = $AD06

INSTR_SEARCH = $AD12

INSTR_SET_START = $AD1A

INSTR_TRY_POSITION = $AD3C

INSTR_COMPARE = $AD42

INSTR_FOUND = $AD4D

INSTR_RETURN = $AD4F

INSTR_TOO_SHORT = $AD52

INSTR_NOT_FOUND = $AD55

INSTR_NEXT_POSITION = $AD59

;; Raises "Type mismatch", for ABS and unary minus; a jump within branch reach.
ABS_TYPE_MISMATCH = $AD67

;; ABS: gives the absolute value of a number: ABS(n). ABS(-2147483648) is still -2147483648, as <ABS_INT_A> has it.
;; Out: A = &40 with INT_A = the value, or A = &FF with FP_A = the value
;; Errors: "Type mismatch" for a string
ABS_FUNCTION = $AD6A

;; Makes the integer in IntA positive, all but one: &80000000 negates to itself, so it stays -2147483648.
;; In: INT_A = the integer
;; Out: INT_A = its absolute value, or &80000000 for &80000000, A = &40 (an integer)
;; Uses: Y
ABS_INT_A = $AD71

;; ABS of a real number: clears FPA's sign.
ABS_REAL = $AD77

;; Negates the real number in FPA, leaving zero alone.
;; In: FP_A = the number
;; Out: FP_A = its negative, A = &FF (a real)
;; Entry: NEGATE_FP_A_FLIP = changes the sign without testing for zero, NEGATE_FP_A_DONE = only returns &FF
NEGATE_FP_A = $AD7E

NEGATE_FP_A_FLIP = $AD83

NEGATE_FP_A_DONE = $AD89

;; Unary minus: evaluates the factor after a minus sign and negates it.
;; Out: A = &40 with INT_A = the value, or A = &FF with FP_A = the value
;; Errors: "Type mismatch" for a string
;; Entry: UNARY_MINUS_NEGATE = negates the number whose type is in A (STRING_TO_NUMBER uses it)
UNARY_MINUS = $AD8C

UNARY_MINUS_NEGATE = $AD8F

;; Negates the integer in IntA.
;; In: INT_A = the integer
;; Out: INT_A = its negative, A = &40 (an integer)
;; Uses: Y
;; Entry: NEGATE_INT_A_DONE = only returns &40
NEGATE_INT_A = $AD93

NEGATE_INT_A_DONE = $ADAA

;; Reads a string item for READ and INPUT into StrA: a quoted string, or the characters up to a comma or the end of
;; the line.
;;
;; Spaces before the item are skipped. An item without quotes keeps everything else, spaces after it included, and
;; leaves PTRB's offset at the comma or carriage return that ends it.
;; In: PTR_B, PTR_B_OFFSET = the item
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string), PTR_B_OFFSET = after the item
;; Uses: X, Y
;; Errors: "Missing "" for a quoted string with no closing quote
;; See: <READ_QUOTED_STRING>
READ_STRING_ITEM = $ADAD

READ_STRING_ITEM_LOOP = $ADB6

READ_STRING_ITEM_END = $ADC5

;; Reads a quoted string into StrA, where two quotes in a row stand for one.
;; In: PTR_B = the text, Y = the offset of the opening quote
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string), PTR_B_OFFSET = after the closing quote
;; Uses: X, Y
;; Errors: "Missing "" when the line ends before the closing quote
;; Entry: READ_QUOTED_STRING_DONE = sets the length to X - 1 and PTRB's offset to Y
READ_QUOTED_STRING = $ADC9

READ_QUOTED_STRING_SKIP = $ADCB

READ_QUOTED_STRING_LOOP = $ADCC

READ_QUOTED_STRING_DONE = $ADE1

READ_QUOTED_STRING_MISSING = $ADE9

;; Evaluates one factor of an expression at PTRB: a number, a variable, a bracketed expression, a hexadecimal number
;; after &, a quoted string, a minus or plus sign and the factor after it, or a function.
;;
;; Spaces before the factor are skipped. The tokens from OPENIN to EOF (&8E-&C5) are functions, run through the table
;; of the routines each token runs; any other token is "No such variable". A character from . to > starts a number,
;; and anything else not handled is taken as a variable, the indirection operators ?, ! and $ included.
;;
;; A variable that does not exist is an error, unless bit 1 of OPT is clear and the name is a valid one: that is the
;; assembler's first pass, with errors off, where a label not yet defined is given the value of P%.
;; In: PTR_B, PTR_B_OFFSET = the factor
;; Out: A = the type: &00 (zero set) for a string in StrA, &40 for an integer in IntA, &FF or &80 (negative set) for
;;   a real in FPA, &80 from ASN and ATN for a negative angle; PTR_B_OFFSET = after the factor
;; Errors: "No such variable", "Missing )", "Bad HEX", "Missing "" and the functions' own errors
;; Entry: EVALUATE_FACTOR_NEXT = reads the next character with GET_CHARACTER_B first, EVALUATE_FACTOR_DISPATCH =
;;   evaluates the factor starting with the character in A
EVALUATE_FACTOR = $ADEC

EVALUATE_FACTOR_NEXT = $AE02

EVALUATE_FACTOR_DISPATCH = $AE05

EVALUATE_FACTOR_NOT_FUNCTION = $AE10

EVALUATE_FACTOR_VARIABLE = $AE20

EVALUATE_FACTOR_NUMBER = $AE2A

EVALUATE_FACTOR_UNKNOWN = $AE30

;; Loads IntA with P%, the assembler's program counter.
;;
;; The assembler uses it to give a label its value; <EVALUATE_FACTOR> falls into it for an unknown variable in the
;; assembler's first pass.
;; Out: INT_A = P%, A = &40 (an integer)
LOAD_P_PERCENT = $AE3A

;; Raises error 26, "No such variable".
NO_SUCH_VARIABLE = $AE43

;; Evaluates an expression that must be followed by a closing bracket, and steps past the bracket.
;;
;; <EVALUATE_FACTOR> uses it for a bracketed expression, and the functions for their last argument. TAY sets the
;; flags from the type again after INC and CPX have changed them.
;; In: PTR_B, PTR_B_OFFSET = the expression
;; Out: A/Y = the type, zero = a string, negative = a real; PTR_B_OFFSET = after the bracket
;; Errors: error 27, "Missing )", and any error in the expression
EVALUATE_TO_CLOSE_BRACKET = $AE56

EVALUATE_TO_CLOSE_BRACKET_MISSING = $AE61

;; Reads a hexadecimal number after &, of digits 0-9 and A-F, into IntA, modulo 2^32: digits past the eighth push
;; the top ones out, so &100000000 is 0.
;;
;; Each digit is shifted into IntA from the bottom; X becomes negative once a digit has been read, so an & with no
;; digits after it is an error.
;; In: PTR_B, PTR_B_OFFSET = the first digit
;; Out: INT_A = the number, A = &40 (an integer), PTR_B_OFFSET = after the digits
;; Uses: X, Y
;; Errors: error 28, "Bad HEX", when there is no digit
READ_HEX_NUMBER = $AE6D

READ_HEX_NUMBER_LOOP = $AE79

READ_HEX_NUMBER_DIGIT = $AE8D

READ_HEX_NUMBER_SHIFT = $AE93

READ_HEX_NUMBER_END = $AEA2

READ_HEX_NUMBER_BAD = $AEAA

;; TIME: gives the system clock, in hundredths of a second.
;;
;; OSWORD 1 reads the clock's five bytes into IntA and the byte after it; the low four are the result.
;; Out: INT_A = the time, A = &40 (an integer)
;; Uses: X, Y, FP_A_SIGN (the clock's fifth byte)
TIME_FUNCTION = $AEB4

;; PAGE: gives the address where the program starts.
;; Out: INT_A = PAGE, A = &40 (an integer)
PAGE_FUNCTION = $AEC0

;; Raises "No such variable", for TOP when TO is not followed by P; a jump within branch reach.
TOP_NO_SUCH_VARIABLE = $AEC7

;; FALSE: gives 0, the value of a false condition.
;; Out: INT_A = 0, A = &40 (an integer)
FALSE_FUNCTION = $AECA

;; Raises "Type mismatch", for LEN; a jump within branch reach.
LEN_TYPE_MISMATCH = $AECE

;; LEN: gives the length of a string: LEN(string).
;; Out: INT_A = the length, A = &40 (an integer)
;; Errors: "Type mismatch" when the argument is not a string
LEN_FUNCTION = $AED1

;; Loads IntA with the byte in A, from 0 to 255.
;; In: A = the number
;; Out: INT_A = the number, A = &40 (an integer)
;; Uses: Y
LOAD_INT_A_BYTE = $AED8

;; TOP: gives the address of the end of the program.
;;
;; TOP has no token of its own: it is tokenised as TO (&B8) followed by P, so the routine for TO in an expression
;; checks that a P follows and steps past it.
;; Out: INT_A = TOP, A = &40 (an integer)
;; Errors: "No such variable" when TO is not followed by P
TOP_FUNCTION = $AEDC

;; Loads IntA with a 16-bit number from A and Y.
;; In: A = the low byte, Y = the high byte
;; Out: INT_A = the number, A = &40 (an integer)
LOAD_INT_A_WORD = $AEEA

;; COUNT: gives the number of characters printed since the last new line.
;; Out: INT_A = COUNT, A = &40 (an integer)
COUNT_FUNCTION = $AEF7

;; LOMEM: gives the address where the variables start.
;; Out: INT_A = LOMEM, A = &40 (an integer)
LOMEM_FUNCTION = $AEFC

;; HIMEM: gives the address of the top of the memory BASIC uses.
;; Out: INT_A = HIMEM, A = &40 (an integer)
HIMEM_FUNCTION = $AF03

;; RND(n): a random number with an argument.
;;
;; - n negative seeds the generator with n and gives n.
;; - n = 0 gives the last random number again, as a real between 0 and 1.
;; - n = 1 gives a new random real between 0 and 1.
;; - n > 1 gives a random integer from 1 to n: a new random real times n, plus one.
;; Out: A = &40 with INT_A = the number, or A = &FF with FP_A = the number
;; Errors: "Missing )"
RND_BRACKET = $AF0A

RND_RANGE = $AF24

RND_SEED = $AF3F

;; RND: gives a random number: a random integer for RND alone, or what RND(n) gives.
;;
;; Without an argument, it steps the generator and returns its low 32 bits.
;; Out: A = &40 with INT_A = the number, or A = &FF with FP_A = the number
;; See: <RND_BRACKET>, <NEXT_RANDOM>
RND_FUNCTION = $AF49

;; Loads IntA from four bytes of zero page.
;; In: X = the address of the low byte
;; Out: INT_A = the number, A = &40 (an integer)
LOAD_INT_A = $AF56

;; Steps the random number generator and gives its value as a real number from 0 to 1.
;;
;; FPA's mantissa is the generator's low four bytes, the lowest first as the most significant, with an exponent of
;; &80; normalising and rounding then make it a proper number below 1.
;; Out: FP_A = the number, A = &FF (a real)
;; Uses: X, Y
;; Entry: RANDOM_REAL_CURRENT = gives the current value without stepping the generator, for RND(0)
RANDOM_REAL = $AF69

RANDOM_REAL_CURRENT = $AF6C

RANDOM_REAL_COPY = $AF78

;; Steps the random number generator 32 times.
;;
;; The generator is a 33-bit shift register at RANDOM, low byte first, its 33rd bit in bit 0 of RANDOM+4. Each step
;; shifts it left by one, feeding in bit 19 exclusive-ORed with bit 32.
;; Uses: A, Y, RANDOM..RANDOM+4
;; Keeps: X
NEXT_RANDOM = $AF87

NEXT_RANDOM_LOOP = $AF89

;; ERL: gives the number of the line where the last error happened.
;; Out: INT_A = ERL, A = &40 (an integer)
ERL_FUNCTION = $AF9F

;; ERR: gives the number of the last error.
;;
;; The number is the byte after the BRK, which the MOS's error pointer at &FD points to.
;; Out: INT_A = the error number, A = &40 (an integer)
ERR_FUNCTION = $AFA6

;; Evaluates INKEY's argument and calls OSBYTE &81 with it, for INKEY and INKEY$.
;; Out: Y = 0 with X = the key; Y = &FF when no key came in time; Y = &1B on ESCAPE; for a negative argument
;;   X/Y = &FF when the key is pressed and 0 when it is not
READ_INKEY = $AFAD

;; GET: waits for a key and gives its ASCII code.
;; Out: INT_A = the code, A = &40 (an integer)
GET_FUNCTION = $AFB9

;; GET$: waits for a key and gives it as a string of one character.
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
GET_STR_FUNCTION = $AFBF

;; Makes StrA a string of one character.
;; In: A = the character
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
MAKE_CHARACTER_STRING = $AFC2

;; LEFT$(: gives the first characters of a string: LEFT$(string, n), or the whole string when n is its length or
;; more. Only n's low byte is used, so LEFT$("ABC",256) is empty.
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
;; Errors: "Type mismatch", "Missing ," and "Missing )"
LEFT_STR_FUNCTION = $AFCC

LEFT_STR_RETURN = $AFEB

;; RIGHT$(: gives the last characters of a string: RIGHT$(string, n), or the whole string when n is its length or
;; more. Only n's low byte is used, so RIGHT$("ABC",256) is empty.
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
;; Errors: "Type mismatch", "Missing ," and "Missing )"
RIGHT_STR_FUNCTION = $AFEE

RIGHT_STR_LOOP = $B017

RIGHT_STR_WHOLE = $B023

RIGHT_STR_RETURN = $B025

;; INKEY$: waits a time for a key: INKEY$(n), giving the key as a string of one character, or an empty string when
;; none was pressed in n hundredths of a second.
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
;; See: <READ_INKEY>
INKEY_STR_FUNCTION = $B026

;; Makes StrA empty.
;; Out: STRING_LENGTH = 0, A = 0 (a string)
MAKE_EMPTY_STRING = $B02E

;; Raises "Type mismatch", for LEFT$(, RIGHT$( and MID$(; a jump within branch reach.
LEFT_STR_TYPE_MISMATCH = $B033

;; Raises "Missing ,", for LEFT$(, RIGHT$( and MID$(; a jump within branch reach.
LEFT_STR_MISSING_COMMA = $B036

;; MID$(: gives part of a string: MID$(string, start [, n]).
;;
;; Only the low bytes of start and n are used. It gives n characters from the start position, counting from 1 (0 is
;; taken as 1), or all of them to the end when n is left out or more than there are. A start past the end gives an
;; empty string. So MID$("ABC",256) is "ABC", and MID$("ABC",1,256) is empty.
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
;; Uses: X, Y, INT_A+2 (the offset of the start)
;; Errors: "Type mismatch", "Missing ," and "Missing )"
MID_STR_FUNCTION = $B039

MID_STR_SLICE = $B061

MID_STR_OFFSET = $B06F

MID_STR_COPY = $B07F

MID_STR_LOOP = $B083

;; STR$: converts a number to a string: STR$ n, or STR$~ n for hexadecimal.
;;
;; The string is the number as PRINT would show it, without the field width: in @%'s format when @%'s top byte is
;; not zero, otherwise in the general format with up to ten digits.
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
;; Uses: X, Y, PRINT_HEX, WORK, WORK+1
;; Errors: "Type mismatch" for a string
;; See: <NUMBER_TO_STRING>
STR_STR_FUNCTION = $B094

STR_STR_EVALUATE = $B0A1

STR_STR_AT_PERCENT = $B0B9

;; Raises "Type mismatch", for STR$ and STRING$(; a jump within branch reach.
STR_STR_TYPE_MISMATCH = $B0BF

;; STRING$(: gives copies of a string joined together: STRING$(n, string).
;;
;; The string is copied after itself in StrA n - 1 times, n being the count's low byte; 0 gives an empty string, so
;; STRING$(256,"A") is empty and STRING$(257,"A") is one copy.
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
;; Errors: "Type mismatch", "Missing ,", "Missing )" and "String too long" when the result is over 255 characters
STRING_STR_FUNCTION = $B0C2

STRING_STR_COPY = $B0DF

STRING_STR_LOOP = $B0E1

STRING_STR_DONE = $B0F5

STRING_STR_EMPTY = $B0F8

STRING_STR_TOO_LONG = $B0FB

;; Raises error 29, "No such FN/PROC", when the search for a DEF reaches the end of the program.
;;
;; PTRA is pulled back from the 6502 stack first, where <CALL_FN_PROC> left the caller's, so that the error is
;; reported at the line that made the call.
;; See: <FIND_FN_PROC_DEFINITION>
NO_SUCH_FN_PROC = $B0FE

;; Searches the program for the DEF of an FN or PROC that is not yet in its list, and adds it to the list.
;;
;; Each line whose first word, after spaces, is DEF is checked: the FN or PROC token and the name after it must match
;; the name being called, and the name must end there, not go on with another letter or digit. The new list entry
;; holds the name and the address of the text after it in the DEF line, which is where PTRA is left before the call
;; carries on at <CALL_FN_PROC_ENTER>.
;;
;; A line in the program is a carriage return (where PTRA points), the line number high byte first, the line's length
;; and its text.
;; In: FN_PROC_NAME, FN_PROC_NAME_END = the name, X = PTRB's offset after it
;; Out: PTR_A = the text after the name in the DEF line, PTR_A_OFFSET = 1
;; Uses: A, X, Y, DEF_POINTER, HEAP
;; Errors: "No such FN/PROC" at the end of the program, "No room" when the list entry does not fit
FIND_FN_PROC_DEFINITION = $B112

FIND_FN_PROC_DEFINITION_LINE = $B11A

FIND_FN_PROC_DEFINITION_SPACES = $B122

FIND_FN_PROC_DEFINITION_NEXT = $B12D

FIND_FN_PROC_DEFINITION_DEF = $B13C

FIND_FN_PROC_DEFINITION_POINT = $B14D

FIND_FN_PROC_DEFINITION_COMPARE = $B158

;; Raises error 30, "Bad call", for FN or PROC without a name.
BAD_CALL = $B18A

;; FN: calls a user-defined function: FNname or FNname(arguments).
;; Out: A = EXPRESSION_TYPE = the type of the value the function's = gave, with the value in its accumulator
;; See: <CALL_FN_PROC>
FN_FUNCTION = $B195

;; Calls an FN or PROC, for FN and PROC_STATEMENT.
;;
;; - The 6502 stack is moved onto BASIC's stack, a byte holding the stack pointer first, so that each call starts
;;   with the 6502 stack empty and calls can nest as deep as memory allows.
;; - The token, PTRA's offset and PTRA are pushed on the 6502 stack, to return to.
;; - The name after the token is looked up in the FN or PROC list; if it is not there, <FIND_FN_PROC_DEFINITION>
;;   searches the program for its DEF. PTRA is pointed at the text after the name in the DEF.
;; - <FN_PROC_PARAMETERS> handles a bracket of parameters there. The number of variables to restore is pushed, and
;;   PTRB, and the body is run from PTRA until ENDPROC or = returns from the statement loop. LOCAL adds one to the
;;   number for each variable it makes local.
;; - The parameters and LOCAL variables get their old values back from BASIC's stack, then PTRB, PTRA and the 6502
;;   stack are restored.
;; In: A = TOKEN_FN or TOKEN_PROC, PTR_B and PTR_B_OFFSET = just past the token
;; Out: A = EXPRESSION_TYPE, for an FN the type of its result; PTR_B_OFFSET = after the call
;; Uses: X, Y, WORK..WORK+3, FN_PROC_RESTORE_COUNT
;; Errors: "Bad call", "No such FN/PROC", "Arguments", "No room", and any error in the body
;; Entry: CALL_FN_PROC_ENTER = runs the FN or PROC at PTRA with the 6502 stack already set up
;; See: <SEARCH_FN_PROC_LIST>
CALL_FN_PROC = $B197

CALL_FN_PROC_SAVE_STACK = $B1A6

CALL_FN_PROC_NAME = $B1CA

CALL_FN_PROC_KNOWN = $B1E9

CALL_FN_PROC_ENTER = $B1F4

CALL_FN_PROC_RUN = $B202

CALL_FN_PROC_RESTORE_VARIABLES = $B21C

CALL_FN_PROC_RETURN = $B226

CALL_FN_PROC_RESTORE_STACK = $B236

CALL_FN_PROC_TYPE = $B24A

;; Gives an FN's or PROC's parameters the values of the call's arguments, for <CALL_FN_PROC>.
;;
;; First each parameter in the DEF's bracket is found or made, and <PUSH_VARIABLE> keeps its value on BASIC's stack
;; to restore after the call. Its descriptor goes on the 6502 stack, three bytes, under the number of parameters so
;; far. Then each argument in the call's bracket is evaluated and pushed on BASIC's stack, followed by its type in the
;; top byte of an integer. When there are as many arguments as parameters, they are taken off the two stacks
;; together, last first, and assigned; a string argument must go to a string parameter and a number to a numeric
;; one. Then the body is run, at <CALL_FN_PROC_RUN>, with the number of parameters as the number of variables to
;; restore.
;; In: PTR_A, PTR_A_OFFSET = after the DEF's opening bracket, PTR_B and PTR_B_OFFSET = after the call's name, the
;;   6502 stack = 0 (the number of variables to restore) above the return information
;; Uses: A, X, Y, INT_A, WORK, FN_PROC_ARGUMENTS_LEFT, FN_PROC_PARAMETER_COUNT
;; Errors: "Arguments" when the parameters or arguments are not well formed, their numbers differ or a type does
;;   not match
FN_PROC_PARAMETERS = $B24D

FN_PROC_PARAMETERS_ARGUMENT = $B28E

;; Raises error 31, "Arguments".
;;
;; The 6502 stack is reset to hold only what <CALL_FN_PROC> pushed, and PTRA is pulled back from it so that the error
;; is reported at the line that made the call.
FN_PROC_PARAMETERS_BAD = $B2B5

;; Assigns the arguments to the parameters, for <FN_PROC_PARAMETERS>, then runs the body.
FN_PROC_PARAMETERS_ASSIGN = $B2CA

FN_PROC_PARAMETERS_INTEGER = $B2F0

FN_PROC_PARAMETERS_NUMBER = $B2F3

FN_PROC_PARAMETERS_STRING = $B2F9

FN_PROC_PARAMETERS_NEXT = $B303

;; Pushes a variable's value, then its descriptor, on BASIC's stack, so that it can be restored later; for LOCAL and
;; the parameters of FN and PROC.
;;
;; Reading an integer variable's value overwrites IntA, so its descriptor is kept in WORK meanwhile. A byte variable's
;; (type 0) is not kept, so the descriptor pushed for one is whatever WORK held.
;; In: INT_A..INT_A+2 = the variable's descriptor: the address of its value and its type
;; Out: INT_A = the descriptor
;; Uses: A, X, Y, WORK..WORK+3, FP_A..FP_A+7, STRING_BUFFER, STRING_LENGTH (the value read)
;; See: <READ_VARIABLE>, <PUSH_VALUE>
PUSH_VARIABLE = $B30D

PUSH_VARIABLE_READ = $B318

PUSH_VARIABLE_DESCRIPTOR = $B329

;; Reads a variable's value into the accumulator for its type.
;;
;; The types are 0 for a byte (?), 4 for an integer (% or !), 5 for a real, &80 for a string at an address ($) and &81
;; for a string variable, whose value is a string information block: the string's address, the room allocated and its
;; length. A string at an address ends with a carriage return, and is at most 255 characters; an address in page zero
;; gives a string of one character instead, the address's low byte (the $ operator itself refuses such addresses with
;; "$ range").
;; In: INT_A, INT_A+1 = the address of the value, INT_A+2 = the type
;; Out: A = the type: &40 with INT_A = an integer, &FF (negative set) with FP_A = a real, or 0 (zero set) with
;;   STRING_BUFFER and STRING_LENGTH = a string
;; Uses: X, Y, WORK, WORK+1
;; Entry: READ_VARIABLE_REAL = reads a real with Y = 5, for NEXT
READ_VARIABLE = $B32C

READ_VARIABLE_BYTE = $B34F

READ_VARIABLE_REAL = $B354

READ_VARIABLE_REAL_TOP = $B37F

READ_VARIABLE_STRING = $B384

READ_VARIABLE_STRING_LOOP = $B39D

READ_VARIABLE_STRING_DONE = $B3A6

READ_VARIABLE_ADDRESS = $B3A7

READ_VARIABLE_ADDRESS_LOOP = $B3AD

READ_VARIABLE_ADDRESS_END = $B3BA

;; CHR$: gives the character with an ASCII code, as a string of one character: CHR$ n.
;; Out: STRING_BUFFER, STRING_LENGTH = the string, A = 0 (a string)
;; Entry: CHR_STR_CHARACTER = makes the string from INT_A's low byte
CHR_STR_FUNCTION = $B3BD

CHR_STR_CHARACTER = $B3C0

;; Sets ERL to the number of the line PTRA is in, for the error handler.
;;
;; It reads the program from PAGE a byte at a time, and at each carriage return that ends a line, while the next line
;; starts at or before PTRA, takes that line's number. ERL is 0 when PTRA is in the input line (page seven), for a
;; command typed without a line number.
;; Out: ERL = the line number, Y = 0
;; Uses: A, X, WORK, WORK+1
SET_ERL = $B3C5

SET_ERL_LOOP = $B3D9

SET_ERL_CHECK = $B3F9

SET_ERL_DONE = $B401

;; BASIC's error handler: BRKV points here, and the MOS calls it after a BRK with the error at (&FD).
;;
;; It sets ERL, turns TRACE off, and runs the ON ERROR text, after resetting BASIC's stack, the FOR, REPEAT and GOSUB
;; stacks and the DATA pointer, emptying the VDU queue, acknowledging any ESCAPE, and setting OPT to &FF so that
;; unknown variables are errors again. Error 0, a fatal error such as "No room", cannot be trapped: it sets ON ERROR
;; back to <DEFAULT_ERROR_HANDLER> first. The 6502 stack is reset, and the handler's text is run as statements.
;; In: ERROR_POINTER = the error number, which the message follows
;; See: <SET_ERL>, <REPORT_STATEMENT>
BRK_HANDLER = $B402

BRK_HANDLER_RUN = $B413

;; The ON ERROR text BASIC runs when a program has not set its own: a tokenised statement with no line number.
;;
;; > REPORT:IF ERL PRINT" at line ";ERL:END ELSE PRINT:END
DEFAULT_ERROR_HANDLER = $B433

;; SOUND: makes a sound: SOUND channel, amplitude, pitch, duration.
;;
;; The four numbers go to OSWORD 7 as two bytes each, in a block at &37.
;; Uses: A, X, Y, SOUND_BLOCK..SOUND_BLOCK+7
;; See: <SOUND_OSWORD>
SOUND_STATEMENT = $B44C

SOUND_STATEMENT_LOOP = $B451

;; ENVELOPE: defines an envelope for SOUND: ENVELOPE with fourteen numbers, the envelope's number, the length of its
;; steps, three pitch changes and their step counts, and the amplitude's attack, decay, sustain and release rates and
;; target levels.
;;
;; The numbers go to OSWORD 8 as a byte each, in a block at &37.
;; Uses: A, X, Y, SOUND_BLOCK..SOUND_BLOCK+13
ENVELOPE_STATEMENT = $B472

ENVELOPE_STATEMENT_LOOP = $B477

;; Pulls the numbers SOUND or ENVELOPE pushed into the control block, last first, and calls OSWORD with it.
;; In: X = the bytes to pull less one, Y = the OSWORD number
SOUND_OSWORD = $B48F

;; WIDTH: sets the line length after which PRINT starts a new line: WIDTH n, where WIDTH 0 means no limit.
;;
;; BASIC keeps n - 1, so 0 becomes &FF.
WIDTH_STATEMENT = $B4A0

;; Raises "Type mismatch", for ASSIGN_NUMBER when the value is a string; a jump within branch reach.
ASSIGN_TYPE_MISMATCH = $B4AE

;; Evaluates an expression and assigns it to the numeric variable whose descriptor is on BASIC's stack, for FOR and
;; READ; falls into <ASSIGN_NUMBER>.
EVALUATE_AND_ASSIGN = $B4B1

;; Pops a variable's descriptor from BASIC's stack and assigns the number in IntA or FPA to it.
;;
;; The descriptor (pushed by the caller, typically after <FIND_OR_CREATE_VARIABLE> found the variable) is the variable's
;; address and its type: 0 for a byte (?), 4 for an integer (!, or a variable ending in %) and 5 for a real. An integer
;; value is converted to a real for a real variable, and a real truncated to an integer for an integer variable; a byte
;; variable gets the low byte of the integer. A string value raises "Type mismatch".
;; In: EXPRESSION_TYPE = the value's type, INT_A or FP_A = the value, BASIC_STACK = the descriptor on top
;; Uses: A, X, Y, WORK..WORK+3, FP_A_SIGN, INT_A (when converted), FP_A (when converted)
;; Errors: 6 = "Type mismatch", for a string
;; Entry: ASSIGN_NUMBER_TO = assigns to the variable whose descriptor is already in WORK..WORK+2, without popping
;; See: <EVALUATE_AND_ASSIGN>, <STORE_FP_A_IN_VARIABLE>
ASSIGN_NUMBER = $B4B4

ASSIGN_NUMBER_TO = $B4B7

ASSIGN_NUMBER_INTEGER = $B4C6

ASSIGN_NUMBER_DONE = $B4DF

ASSIGN_NUMBER_REAL = $B4E0

;; Packs FPA into the five bytes of a real variable: the exponent, then the mantissa most significant byte first,
;; with the sign in place of the mantissa's top bit, which is always set.
;; In: FP_A = the value, WORK/WORK+1 = the variable's address
;; Out: FP_A_SIGN = only its sign bit kept
;; Uses: A, Y
;; Keeps: X
STORE_FP_A_IN_VARIABLE = $B4E9

;; Prints a character, or a token as its keyword.
;;
;; A token (&80-&FF) is looked up in <KEYWORD_TABLE>, whose entries are each a keyword's letters, its token (the
;; first byte with bit 7 set) and a flags byte. The search compares each entry's token with A and steps
;; over the entry when it differs, so it relies on every token it is given being in the table; LIST handles the line
;; number token, &8D, itself. The keyword is then printed with <PRINT_CHARACTER>, so it counts towards <COUNT>.
;; In: A = the character or token
;; Uses: A, WORK, WORK+1..WORK+3 (for a token)
;; Keeps: X, Y
;; See: <PRINT_CHARACTER>, <LIST_COMMAND>
PRINT_CHARACTER_OR_TOKEN = $B50E

PRINT_TOKEN_ENTRY = $B51E

PRINT_TOKEN_FIND_TOKEN = $B520

PRINT_TOKEN_FOUND = $B536

PRINT_TOKEN_LETTER = $B538

PRINT_TOKEN_DONE = $B542

;; Prints a byte as two hexadecimal digits, counting them in <COUNT>.
;; In: A = the byte
;; Uses: A
;; Keeps: X, Y
;; Entry: PRINT_HEX_DIGIT = prints the low nibble of A (0-15) as one digit
PRINT_HEX_BYTE = $B545

PRINT_HEX_DIGIT = $B550

PRINT_HEX_DIGIT_DECIMAL = $B556

;; Prints a character through WRCHV, keeping <COUNT>, BASIC's count of the characters on the line.
;;
;; A carriage return goes to OSWRCH and sets COUNT to zero. Before any other character, a new line is started when
;; COUNT has passed <WIDTH> (WIDTH holds the width less one, &FF for no wrapping); the character is then counted and
;; sent through WRCHV directly.
;; In: A = the character
;; Out: A = zero after a carriage return, otherwise the character
;; Keeps: X, Y
;; See: <PRINT_CHARACTER_OR_TOKEN>, <PRINT_SPACE>, <PRINT_NEWLINE>
PRINT_CHARACTER = $B558

;; Prints a byte as two hexadecimal digits and a space.
;; In: A = the byte
;; Out: A = a space
;; Keeps: X, Y
PRINT_HEX_BYTE_SPACE = $B562

;; Prints a space, counting it and wrapping at <WIDTH> as <PRINT_CHARACTER> does.
;; Out: A = a space
;; Keeps: X, Y
;; Entry: PRINT_COUNTED = prints the character in A, which is not a carriage return
PRINT_SPACE = $B565

PRINT_COUNTED = $B567

PRINT_COUNTED_FITS = $B571

;; Prints the spaces one of LISTO's options asks for: two for each loop open, or one after a line number.
;;
;; Nothing is printed unless the option's bit is set in <LISTO>.
;; In: A = the option's bit (one of the LISTO_ constants), X = the number of loops open, or negative for one space
;; Out: X = zero when spaces were printed for loops
;; Uses: A
;; Keeps: Y
PRINT_LISTO_SPACES = $B577

PRINT_LISTO_SPACES_LOOP = $B580

PRINT_LISTO_SPACES_DONE = $B589

;; LISTO: sets the spaces LIST adds, as LISTO n.
;;
;; The value's low byte becomes <LISTO>: bit 0 adds a space after each line number, bit 1 indents the lines inside
;; FOR loops and bit 2 the lines inside REPEAT loops. The command is entered from <LIST_COMMAND>, which sees LISTO as
;; LIST followed by the letter O, and returns to immediate mode.
;; In: PTR_A_OFFSET = the offset of the O
;; Errors: 6 = "Type mismatch", 16 = "Syntax error"
LISTO_COMMAND = $B58A

;; LIST: lists the program, or part of it: LIST, LIST n, LIST n, (from n), LIST ,m (to m) or LIST n,m.
;;
;; The range is given by line numbers, stored as line number tokens. A single number lists that line; a range missing
;; its start begins at the first line, and one missing its end runs to the last. Each line is printed with its
;; number in five columns, then the spaces <LISTO> asks for, then its text with tokens printed as keywords, except
;; inside strings. To indent, LIST counts the FOR, NEXT, REPEAT and UNTIL tokens as it prints them, from zero at the
;; start of the listing, so a NEXT or UNTIL is indented as the lines inside its loop are. The program is checked
;; first (a damaged one prints "Bad program" and returns to immediate mode), and listing stops at ESCAPE. LIST
;; followed by O is <LISTO_COMMAND>. LIST is an immediate command: EXECUTE_STATEMENT dispatches only tokens from &CF,
;; and LIST's is &C9, so 10 LIST in a program is a Syntax error. It ends in immediate mode.
;; In: Y = the offset of the LIST token, PTR_A_OFFSET = the offset after it
;; Errors: 16 = "Syntax error", 17 = "Escape"
;; Uses: A, X, Y, INT_A, LIST_FOR_DEPTH, LIST_REPEAT_DEPTH, LIST_END, LIST_QUOTE_FLAG, FP_B_EXPONENT, FP_B_MANTISSA
LIST_COMMAND = $B59C

LIST_NO_START = $B5CF

LIST_READ_END = $B5D8

LIST_RANGE_READ = $B5DB

LIST_NEXT_LINE = $B5FC

LIST_READ_LINE_NUMBER = $B602

LIST_CHECK_END = $B60F

LIST_LINE = $B61D

LIST_TEXT = $B637

LIST_TEXT_LOOP = $B639

LIST_PRINT_RAW = $B64B

LIST_NOT_QUOTE = $B651

LIST_NOT_LINE_NUMBER = $B668

LIST_NOT_FOR = $B66E

LIST_NOT_NEXT = $B678

LIST_NOT_REPEAT = $B67E

LIST_PRINT_ITEM = $B688

;; Raises error 32, "No FOR": NEXT with no FOR loop open.
;; See: <NEXT_STATEMENT>
NO_FOR_ERROR = $B68E

;; NEXT: ends a FOR loop's pass, NEXT, NEXT v or NEXT v,w,...
;;
;; With a variable, entries are taken off the FOR stack until the top one is that variable's loop; without one, the
;; top entry is used. The STEP is added to the control variable, which is then compared with the limit: while it has
;; not passed the limit (is not greater for a positive STEP, not less for a negative one), the program continues at
;; the statement after the FOR. Otherwise the entry is taken off the stack, and a comma after the variable starts
;; the next NEXT. An integer loop adds and compares four bytes even for a byte variable (?).
;;
;; A name that is not an existing numeric variable is a "Syntax error".
;; Errors: 32 = "No FOR", 33 = "Can't Match FOR", 16 = "Syntax error", 17 = "Escape"
;; See: <FOR_STATEMENT>, <FOR_STACK>
NEXT_STATEMENT = $B695

NEXT_SYNTAX_ERROR = $B6A0

NEXT_NAMED = $B6A3

NEXT_MATCH_LOOP = $B6A9

NEXT_DROP_ENTRY = $B6BE

NEXT_STEP = $B6D7

NEXT_INTEGER_TEST = $B73F

NEXT_LOOP_BACK = $B741

NEXT_LOOP_DONE = $B751

NEXT_REAL = $B766

NEXT_REAL_NEGATIVE_STEP = $B79D

NEXT_END = $B7A1

;; Raises error 34, "FOR variable": FOR's control variable is missing or a string.
;;
;; The message has no zero of its own: the BRK that starts <TOO_MANY_FORS_ERROR> ends it.
FOR_VARIABLE_ERROR = $B7A4

;; Raises error 35, "Too many FORs": ten FOR loops are already open.
;;
;; Its BRK ends the message of <FOR_VARIABLE_ERROR>, and its own message has no zero: the BRK that starts
;; <NO_TO_ERROR> ends it.
TOO_MANY_FORS_ERROR = $B7B0

;; Raises error 36, "No TO": FOR without a TO. Its BRK ends the message of <TOO_MANY_FORS_ERROR>.
NO_TO_ERROR = $B7BD

;; FOR: starts a FOR loop, FOR v = start TO limit, or FOR v = start TO limit STEP step.
;;
;; The control variable is set to the start, and an entry pushed on <FOR_STACK> with the variable's descriptor, the
;; STEP (1 when none is given), the limit and the address of the statement after the FOR, where NEXT loops back to.
;; The limit and the STEP are kept as integers for an integer or byte variable and as packed reals for a real one.
;; The loop body always runs at least once.
;; Errors: 34 = "FOR variable", 4 = "Mistake" (no =), 35 = "Too many FORs", 36 = "No TO", 6 = "Type mismatch",
;;   16 = "Syntax error"
;; See: <NEXT_STATEMENT>
FOR_STATEMENT = $B7C4

FOR_SAVE_INTEGER_STEP = $B81F

FOR_SAVE_LOOP = $B837

FOR_REAL = $B84F

FOR_SAVE_REAL_STEP = $B875

;; GOSUB: calls a subroutine, GOSUB n, where n can be an expression.
;;
;; The address of the end of the GOSUB statement is pushed on the GOSUB stack, for RETURN, and the program goes on
;; at line n.
;; Errors: 41 = "No such line", 37 = "Too many GOSUBs", 16 = "Syntax error", 6 = "Type mismatch"
;; Entry: GOSUB_TO_LINE = with the line already found in <TARGET_LINE> (ON ... GOSUB)
;; See: <RETURN_STATEMENT>, <GET_TARGET_LINE>
GOSUB_STATEMENT = $B888

GOSUB_TO_LINE = $B88B

;; Raises error 37, "Too many GOSUBs": 26 GOSUBs are already open.
;;
;; The message has no zero of its own: the BRK that starts <NO_GOSUB_ERROR> ends it.
TOO_MANY_GOSUBS_ERROR = $B8A2

;; Raises error 38, "No GOSUB": RETURN with no GOSUB open. Its BRK ends the message of <TOO_MANY_GOSUBS_ERROR>.
NO_GOSUB_ERROR = $B8AF

;; RETURN: returns from a subroutine, continuing after the last GOSUB.
;; Errors: 38 = "No GOSUB", 16 = "Syntax error"
;; See: <GOSUB_STATEMENT>
RETURN_STATEMENT = $B8B6

;; GOTO: goes to a line, GOTO n, where n can be an expression.
;; Errors: 41 = "No such line", 16 = "Syntax error", 6 = "Type mismatch"
;; See: <GET_TARGET_LINE>, <JUMP_TO_LINE>
GOTO_STATEMENT = $B8CC

;; Goes on with the program at the line <FIND_LINE> found, printing its number first when TRACE is on.
;; In: TARGET_LINE = the line's length byte, INT_A = its number, PTR_A_OFFSET = 1
;; Entry: CONTINUE_AT = goes on at PTR_A_OFFSET in the text at A (high) and Y (low)
;; See: <TRACE_LINE_NUMBER>
JUMP_TO_LINE = $B8D2

JUMP_TO_LINE_UNTRACED = $B8D9

CONTINUE_AT = $B8DD

;; ON ERROR OFF: makes errors run BASIC's own handler again, <DEFAULT_ERROR_HANDLER>, which reports the error and
;; stops the program.
;; Errors: 16 = "Syntax error"
ON_ERROR_OFF_STATEMENT = $B8E4

;; ON ERROR: sets the statements an error runs, ON ERROR statements, or ON ERROR OFF.
;;
;; The rest of the line is the handler: <ON_ERROR> is pointed at it and the line is skipped, to be run when an
;; error happens.
;; In: PTR_A_OFFSET = the offset after the ERROR token
ON_ERROR_STATEMENT = $B8F2

;; Raises error 39, "ON syntax": ON's value is not followed by GOTO or GOSUB.
ON_SYNTAX_ERROR = $B90A

;; ON: chooses a line by a number, ON n GOTO a,b,... or ON n GOSUB a,b,..., either followed by ELSE statements;
;; or ON ERROR.
;;
;; For n from 1 to the number of lines in the list, the program goes to (or calls) the n'th line; each can be an
;; expression. Any other n goes to the ELSE part, which is run as IF's ELSE is: a line number goes to that line,
;; anything else runs the statements after it. Without an ELSE it is an "ON range" error. After an ON GOSUB, RETURN
;; comes back to the end of the statement.
;; Errors: 39 = "ON syntax", 40 = "ON range", 41 = "No such line", 37 = "Too many GOSUBs", 6 = "Type mismatch"
;; See: <ON_ERROR_STATEMENT>, <GET_TARGET_LINE>
ON_STATEMENT = $B915

ON_SELECT = $B931

ON_COUNT_LOOP = $B944

ON_TARGET = $B95C

ON_GOSUB = $B96A

ON_GOSUB_SKIP = $B96C

ON_GOSUB_END = $B977

ON_OUT_OF_RANGE = $B97D

ON_FIND_ELSE = $B980

ON_ELSE = $B995

;; Reads the line number after GOTO, GOSUB, ON and RESTORE, and finds the line.
;;
;; The number is a line number token or an expression, whose value is taken modulo &8000.
;; In: PTR_A_OFFSET = the number's offset
;; Out: TARGET_LINE = the line's length byte, INT_A = its number, PTR_A_OFFSET = after the number, Y = 2
;; Errors: 41 = "No such line", 6 = "Type mismatch"
;; Entry: FIND_TARGET_LINE = finds the line whose number is in INT_A
;; See: <FIND_LINE>, <GET_LINE_NUMBER>
GET_TARGET_LINE = $B99A

FIND_TARGET_LINE = $B9AF

;; Raises error 41, "No such line".
NO_SUCH_LINE_ERROR = $B9B5

;; Raises "Type mismatch" for INPUT#: the value in the file is not of the variable's kind.
INPUT_FILE_TYPE_MISMATCH = $B9C4

;; Raises "Syntax error" for INPUT#: there is no variable after a comma.
INPUT_FILE_SYNTAX_ERROR = $B9C7

;; Ends INPUT#, at the character it read last.
;; In: Y = that character's offset
INPUT_FILE_DONE = $B9CA

;; INPUT#: reads values from a file into variables, INPUT# channel, v, w, ...
;;
;; Each value in the file is a type byte followed by the value, as PRINT# writes it: &00 and a string's length, then
;; its characters last first; &40 and an integer, most significant byte first; or &FF and a packed real, its last
;; byte first, any type byte with bit 7 set, &80 included, being taken as a real. A string goes only into a string variable, and a number into a numeric one, converted as it is
;; assigned.
;; In: PTR_A_OFFSET = the offset after the # (INPUT_STATEMENT has read it)
;; Errors: 6 = "Type mismatch", 16 = "Syntax error", 45 = "Missing #", and the filing system's errors
;; See: <INPUT_STATEMENT>
INPUT_FILE_STATEMENT = $B9CF

INPUT_FILE_LOOP = $B9DA

INPUT_FILE_STRING_LOOP = $BA0A

INPUT_FILE_ASSIGN_STRING = $BA13

INPUT_FILE_NUMBER = $BA19

INPUT_FILE_INTEGER_LOOP = $BA21

INPUT_FILE_REAL = $BA2B

INPUT_FILE_REAL_LOOP = $BA2D

INPUT_FILE_ASSIGN_NUMBER = $BA39

;; Ends INPUT when no variable follows, dropping the flags it kept on the stack.
INPUT_DONE = $BA3F

;; INPUT: reads values typed at the keyboard into variables, INPUT [LINE] prompts and variables; or INPUT#.
;;
;; Between the variables, strings in quotes, TAB(, SPC and ' are printed as PRINT prints them, as a prompt, and a
;; variable after a prompt always reads a new line. Each line typed is split into fields at its commas, and each
;; variable takes the next field, reading a new line when they run out (printing ? first, unless a prompt came
;; straight before the variable); a field in quotes can hold commas. A string variable takes the field's text, and a
;; numeric one its value as VAL would read it, so text that is not a number gives zero. INPUT LINE gives each
;; variable a whole line, commas, quotes and spaces included.
;; In: PTR_A_OFFSET = the offset after the INPUT token
;; Errors: 17 = "Escape", 9 = Missing " (a prompt's string not closed), 16 = "Syntax error"
;; See: <INPUT_FILE_STATEMENT>, <READ_LINE_TO_STRING>
INPUT_STATEMENT = $BA44

INPUT_SET_LINE = $BA52

INPUT_ITEM = $BA5A

INPUT_PROMPT_LOOP = $BA5F

INPUT_SET_QUESTION = $BA69

INPUT_READ_LINE = $BA99

INPUT_GET_LINE = $BAA2

INPUT_READ_FIELD = $BAB0

INPUT_FIND_COMMA = $BABD

INPUT_NEXT_FIELD = $BACA

INPUT_ASSIGN = $BACD

INPUT_ASSIGN_STRING = $BADC

;; RESTORE: makes READ start again at the first DATA of the program, RESTORE, or at line n, RESTORE n.
;;
;; <DATA_POINTER> is set to the start of the program, or to the text of line n; READ looks for DATA from there.
;; Errors: 41 = "No such line", 16 = "Syntax error"
;; See: <READ_STATEMENT>
RESTORE_STATEMENT = $BAE6

RESTORE_SET = $BB07

;; Goes on to READ's next variable after a comma, or ends READ.
READ_NEXT_ITEM = $BB15

;; READ: reads DATA items into variables, READ v, w, ...
;;
;; Each variable takes the next DATA item, found by <FIND_DATA_ITEM>. A numeric item is evaluated as an expression;
;; a string item is its text, up to a comma or the end of the line, or its quoted text. <DATA_POINTER> is left at
;; the end of the item for the next READ.
;; Errors: 42 = "Out of DATA", 6 = "Type mismatch", 16 = "Syntax error"
;; See: <RESTORE_STATEMENT>
READ_STATEMENT = $BB1F

READ_STRING = $BB32

READ_SAVE_POINTER = $BB40

;; Finds the next DATA item from <DATA_POINTER>, pointing PTRB at it.
;;
;; At a comma, the item follows it. Otherwise the search goes on to the end of the line, then line by line for one
;; that starts with DATA; its first item follows the token. Text at the pointer that is neither a comma nor the end
;; of a line, as after RESTORE to a line that is not DATA, is skipped to the next comma or the end of the line.
;; In: PTR_B_OFFSET = READ's offset, after the variable
;; Out: PTR_B, PTR_B_OFFSET = the item, PTR_A_OFFSET = READ's offset
;; Errors: 42 = "Out of DATA", at the end of the program
;; Uses: A, X, Y
FIND_DATA_ITEM = $BB50

FIND_DATA_SKIP = $BB6F

FIND_DATA_LINE = $BB7A

FIND_DATA_SKIP_SPACES = $BB85

;; Raises error 42, "Out of DATA": READ found no more DATA items.
;;
;; The message has no zero of its own: the BRK that starts <NO_REPEAT_ERROR> ends it.
OUT_OF_DATA_ERROR = $BB9C

;; Raises error 43, "No REPEAT": UNTIL with no REPEAT open. Its BRK ends the message of <OUT_OF_DATA_ERROR>.
NO_REPEAT_ERROR = $BBA6

;; Finishes <FIND_DATA_ITEM> at the DATA token that starts a line.
;; In: Y = the token's offset
FIND_DATA_FOUND = $BBAD

FIND_DATA_DONE = $BBB0

;; UNTIL: ends a pass of a REPEAT loop, UNTIL condition.
;;
;; While the condition is FALSE (zero), the program goes back to the statement after the REPEAT, leaving the loop on
;; the REPEAT stack; when it is TRUE, the loop is taken off and the program goes on after the UNTIL.
;; Errors: 43 = "No REPEAT", 6 = "Type mismatch", 16 = "Syntax error"
;; See: <REPEAT_STATEMENT>
UNTIL_STATEMENT = $BBB1

UNTIL_LOOP_BACK = $BBCD

;; Raises error 44, "Too many REPEATs": twenty REPEAT loops are already open.
;; See: <REPEAT_STATEMENT>
TOO_MANY_REPEATS_ERROR = $BBD6

;; REPEAT: starts a loop that runs until the condition after an UNTIL is TRUE. Syntax: REPEAT.
;;
;; Moves PTRA to the REPEAT token, with the offset 1 just past it, and pushes that position on the REPEAT stack for
;; UNTIL to go back to, then carries on with the next statement. Up to 20 loops can be open; a 21st raises "Too
;; many REPEATs" (error 44) at <TOO_MANY_REPEATS_ERROR>.
;; In:    Y = the offset of the REPEAT token from <PTR_A>
;; See:   <UNTIL_STATEMENT>
REPEAT_STATEMENT = $BBE4

;; Reads a line from the keyboard into StrA, for INPUT.
;;
;; The characters go to <STRING_BUFFER>, ending with a carriage return; the caller stores the length in
;; <STRING_LENGTH>.
;; Out:   Y = the number of characters read, without the carriage return, COUNT = 0, A = 0
;; Uses:  X, WORK..WORK+4
;; See:   <READ_LINE>
READ_LINE_TO_STRING = $BBFC

;; Prints a prompt and reads a line from the keyboard into <LINE_BUFFER>, for immediate mode and AUTO.
;; In:    A = the prompt character
;; Out:   Y = the number of characters read, without the carriage return, COUNT = 0, A = 0
;; Uses:  X, WORK..WORK+4
;; See:   <READ_LINE>
READ_LINE_WITH_PROMPT = $BC02

;; Reads a line from the keyboard with OSWORD 0, then zeroes COUNT.
;;
;; Builds OSWORD 0's control block at <LINE_INPUT_BLOCK>: up to 238 characters, from space to &FF, so control
;; characters are left out of the line. The line ends with a carriage return. Escape raises "Escape" (error 17).
;; In:    Y/A = the address to read the line into, low byte in Y
;; Out:   Y = the number of characters read, without the carriage return, COUNT = 0, A = 0
;; Uses:  X, WORK..WORK+4
READ_LINE = $BC09

;; Starts a new line: prints a carriage return and line feed with OSNEWL and zeroes COUNT.
;;
;; Falls into <RESET_COUNT>.
;; Out:   A = 0, COUNT = 0
;; Keeps: X, Y
PRINT_NEWLINE = $BC25

;; Zeroes COUNT, the number of characters printed since the last new line.
;; Out:   A = 0, zero = set, COUNT = 0
;; Keeps: X, Y
RESET_COUNT = $BC28

;; Deletes a line from the program, moving the lines after it down over it.
;;
;; <FIND_LINE> finds the line. The rest of the program, from the carriage return that ends the line to the end
;; marker, is copied down to the carriage return before it, a line at a time: the copy stops at each carriage
;; return, then copies the next line's number and length with <MOVE_PROGRAM_BYTE> before going on with its text,
;; and stops at the end marker. TOP is left at the byte after the end marker.
;; In:    INT_A..INT_A+1 = the line's number
;; Out:   carry = clear when the line was deleted, set when there is no such line, TOP = the end of the program,
;;        FP_B_EXPONENT..FP_B_MANTISSA = the carriage return before the deleted line, or before the first line with a
;;        greater number when there was none
;; Uses:  A, Y, WORK..WORK+1
;; Keeps: X
DELETE_LINE = $BC2D

DELETE_LINE_MOVE = $BC53

DELETE_LINE_TEXT = $BC55

DELETE_LINE_NEXT = $BC5D

DELETE_LINE_END_OF_LINE = $BC66

DELETE_LINE_NUMBER = $BC6D

DELETE_LINE_DONE = $BC7C

DELETE_LINE_RETURN = $BC80

;; Copies the next byte of the program for <DELETE_LINE>.
;; In:    WORK = the source, TOP = the destination, Y = the offset of the byte before
;; Out:   Y = the offset of the byte copied, A = the byte, WORK+1 and TOP+1 advanced when Y wrapped
;; Keeps: X
MOVE_PROGRAM_BYTE = $BC81

MOVE_PROGRAM_BYTE_COPY = $BC88

;; Puts a typed line into the program, replacing any line with the same number; a line with no text only deletes.
;;
;; <DELETE_LINE> first takes out any line with that number, leaving FP_B_EXPONENT..FP_B_MANTISSA at the carriage
;; return the new line goes after. If the line has text, TOP is raised by the line's length and checked against
;; HIMEM; the program from that carriage return to the old TOP is then moved up, a byte at a time from the top
;; down, and the line's number, length and text, with its carriage return, are written into the gap.
;;
;; When the line does not fit, the old line with that number has already been deleted. <FIND_PROGRAM_END> puts TOP
;; back, <CLEAR_VARIABLES> clears the variables, and the error is "LINE space" (error 0).
;; In:    Y = the offset in <LINE_BUFFER> of the line's text, after its number, INT_A..INT_A+1 = the line number
;; Out:   TOP = the new end of the program
;; Uses:  A, X, Y, WORK..WORK+3, FP_B..FP_B_MANTISSA+1
;; See:   <DELETE_LINE>
INSERT_LINE = $BC8D

INSERT_LINE_MEASURE = $BC9E

INSERT_LINE_MOVE_UP = $BCD6

INSERT_LINE_NEXT = $BCE1

INSERT_LINE_COMPARE = $BCEA

INSERT_LINE_TEXT = $BD07

INSERT_LINE_DONE = $BD10

;; RUN: clears the variables and runs the program from its first line. Syntax: RUN.
;;
;; Falls into <RUN_PROGRAM>.
RUN_STATEMENT = $BD11

;; Clears the variables and the stacks and runs the program at PAGE from the start, for RUN and CHAIN.
;;
;; Sets PTRA to PAGE, the carriage return before the first line, and enters the interpreter at <EXECUTE_LINE>, which
;; resets ON ERROR and the 6502 stack and goes on from there into the program's first line.
RUN_PROGRAM = $BD14

;; Clears the variables, the FN and PROC lists and the stacks, the work CLEAR does.
;;
;; Sets LOMEM and the heap's top to TOP, so that the variables are forgotten, then resets the stacks and the DATA
;; pointer with <RESET_STACKS> and empties the variable lists with <CLEAR_VARIABLE_LISTS>, into which it falls. The
;; resident integers @% and A% to Z% are kept.
;; Out:   A = 0, X = 0, zero = set
;; Keeps: Y
CLEAR_VARIABLES = $BD20

;; Empties the variable lists and the FN and PROC lists, by zeroing their heads at <VARIABLE_LISTS>.
;; Out:   A = 0, X = 0, zero = set
;; Keeps: Y
CLEAR_VARIABLE_LISTS = $BD2F

CLEAR_VARIABLE_LISTS_LOOP = $BD33

;; Empties BASIC's stack and the REPEAT, FOR and GOSUB stacks, and sets the DATA pointer back to PAGE.
;; Out:   A = 0
;; Keeps: X, Y
RESET_STACKS = $BD3A

;; Pushes FPA on BASIC's stack as a packed real number, five bytes: the exponent, then the mantissa, most
;; significant byte first, with the sign in its top bit.
;;
;; Raises "No room" (error 0) if the stack would reach the heap.
;; In:    FP_A = the number
;; Out:   Y = 4
;; Uses:  A, FP_A_SIGN (left with only its sign bit)
;; Keeps: X
PUSH_REAL = $BD51

;; Takes the packed real number on top of BASIC's stack off it, and points FP_POINTER at it.
;;
;; The number is not loaded into FPA: its five bytes stay where they were, just below the stack, for the caller to
;; use through FP_POINTER, as an operand of the floating point routines, before anything else is pushed.
;; Out:   FP_POINTER = the number
;; Uses:  A
;; Keeps: X, Y
POP_REAL_POINTER = $BD7E

;; Pushes the value in the accumulator of the type in A on BASIC's stack: StrA, FPA or IntA.
;; In:    A = the type: zero for a string, negative for a real, otherwise an integer, with the flags set from it
;; Out:   Y = the offset of the last byte written
;; Uses:  A
;; Keeps: X
;; Entry: PUSH_INTEGER = pushes IntA, four bytes, low byte first
PUSH_VALUE = $BD90

PUSH_INTEGER = $BD94

;; Pushes StrA on BASIC's stack: its length byte, then its characters above it.
;;
;; Raises "No room" (error 0) if the stack would reach the heap.
;; In:    STRING_BUFFER = the characters, STRING_LENGTH = the length
;; Out:   Y = 0
;; Uses:  A
;; Keeps: X
PUSH_STRING = $BDB2

PUSH_STRING_LOOP = $BDBE

PUSH_STRING_LENGTH = $BDC6

;; Pops the string on top of BASIC's stack into StrA.
;;
;; Copies the characters to <STRING_BUFFER> and the length to <STRING_LENGTH>, then falls into <DROP_STRING>.
;; Out:   STRING_BUFFER, STRING_LENGTH = the string
;; Uses:  A, Y
;; Keeps: X
POP_STRING = $BDCB

POP_STRING_LOOP = $BDD4

;; Takes the string on top of BASIC's stack off it without reading it.
;; Out:   Y = 0
;; Uses:  A
;; Keeps: X
;; Entry: DROP_STACK_BYTES = raises the stack pointer by A plus the carry
DROP_STRING = $BDDC

DROP_STACK_BYTES = $BDE1

;; Pops the integer on top of BASIC's stack into IntA.
;;
;; Falls into <DROP_INTEGER>.
;; Out:   INT_A = the integer, Y = 0
;; Uses:  A
;; Keeps: X
POP_INTEGER = $BDEA

;; Takes the integer on top of BASIC's stack off it without reading it.
;; Uses:  A
;; Keeps: X, Y
DROP_INTEGER = $BDFF

DROP_INTEGER_RETURN = $BE0A

;; Pops the integer on top of BASIC's stack into WORK..WORK+3.
;;
;; Falls into <POP_INTEGER_TO>.
;; Out:   WORK..WORK+3 = the integer, low byte first, X = WORK, Y = 0
;; Uses:  A
POP_INTEGER_TO_WORK = $BE0B

;; Pops the integer on top of BASIC's stack into four bytes of zero page.
;; In:    X = the zero page address to put it at, low byte first
;; Out:   Y = 0
;; Uses:  A
;; Keeps: X
POP_INTEGER_TO = $BE0D

;; Lowers BASIC's stack pointer to make room for up to 255 bytes, and checks that it stays above the heap.
;;
;; The caller subtracts the number of bytes from the pointer's low byte and passes the result, and the borrow, here.
;; If the stack pointer would then be below the top of the heap, HEAP, the error is "No room" (error 0), at
;; <NO_ROOM_ERROR>; the pointer may come down to HEAP itself.
;; In:    A = the stack pointer's new low byte, carry = clear to take one from its high byte as well
;; Out:   BASIC_STACK = the lowered stack pointer, Y = its high byte
;; Keeps: A, X
LOWER_BASIC_STACK = $BE2E

LOWER_BASIC_STACK_CHECK = $BE34

LOWER_BASIC_STACK_DONE = $BE40

LOWER_BASIC_STACK_NO_ROOM = $BE41

;; Stores IntA in four bytes of zero page, low byte first.
;; In:    X = the zero page address, INT_A = the value
;; Uses:  A
;; Keeps: X, Y
STORE_INT_A = $BE44

;; Adds Y to the line pointer at FP_B_EXPONENT..FP_B_MANTISSA, the pointer <FIND_LINE> leaves.
;; In:    Y = the number to add
;; Out:   Y = 1
;; Uses:  A
;; Keeps: X
;; Entry: ADVANCE_LINE_POINTER_BY_Y = adds Y plus the carry
ADVANCE_LINE_POINTER = $BE55

ADVANCE_LINE_POINTER_BY_Y = $BE56

ADVANCE_LINE_POINTER_DONE = $BE5F

;; Loads a program at PAGE, for LOAD and CHAIN, then checks it and sets TOP.
;;
;; Evaluates the file name with <SET_UP_FILE_BLOCK>, which sets the load address to PAGE, sets the execution
;; address's low byte to zero so that OSFILE loads at that address, and calls OSFILE &FF. It falls into
;; <FIND_PROGRAM_END>.
;; Out:   TOP = the end of the program loaded, Y = 1, zero = clear
;; Uses:  A, X, WORK..FP_B_EXPONENT
LOAD_PROGRAM = $BE62

;; Sets TOP to the end of the program at PAGE, following the lines' lengths, and checks that the program is sound.
;;
;; Each line must follow a carriage return and have a length that is not zero. If one does not, the program is
;; reported as "Bad program", which is a message and not an error: it is printed with <PRINT_INLINE> and BASIC goes
;; back to immediate mode. When the end marker is found, TOP is set to the byte after it, through <ADVANCE_TOP>,
;; into which this falls. Callers rely on zero being clear at the end, to branch always.
;; Out:   TOP = the end of the program, Y = 1, zero = clear
;; Uses:  A
;; Keeps: X
FIND_PROGRAM_END = $BE6F

FIND_PROGRAM_END_LOOP = $BE78

FIND_PROGRAM_END_FOUND = $BE90

;; Adds Y, and the carry, to TOP.
;;
;; <FIND_PROGRAM_END>, <DELETE_LINE> and <INSERT_LINE> use it to move TOP over a line or past the end marker.
;; In:    Y = the number to add, carry = set to add one more
;; Out:   A = TOP's new low byte, Y = 1, zero = clear
;; Keeps: X
;; Entry: ADVANCE_TOP_BY_A = adds A, and the carry, instead
ADVANCE_TOP = $BE92

ADVANCE_TOP_BY_A = $BE93

ADVANCE_TOP_DONE = $BE9B

;; Prints "Bad program" and goes back to immediate mode, for <FIND_PROGRAM_END>.
;;
;; The NOP after the message ends it for <PRINT_INLINE>, since its bit 7 is set, and is the instruction that runs
;; next.
BAD_PROGRAM = $BE9E

;; Points WORK at StrA and ends the string with a carriage return, as the OS calls want a file name or command.
;;
;; Falls into <TERMINATE_STRING>.
;; Out:   WORK = STRING_BUFFER, Y = STRING_LENGTH, A = a carriage return
;; Keeps: X
POINT_AT_STRING = $BEB2

;; Puts a carriage return after the string in StrA.
;; Out:   Y = STRING_LENGTH, A = a carriage return
;; Keeps: X
TERMINATE_STRING = $BEBA

;; OSCLI: passes a string to the MOS's command line interpreter. Syntax: OSCLI string.
;;
;; Unlike a line starting with *, the command can be built by an expression, such as OSCLI "KEY0 "+A$.
OSCLI_STATEMENT = $BEC2

;; Raises "Type mismatch" (error 6) for <EVALUATE_OS_STRING>, when the expression is not a string.
EVALUATE_OS_STRING_MISMATCH = $BECF

;; Evaluates a string expression at PTRA for an OS call, and checks that the statement ends after it.
;;
;; The string is left in StrA, ending with a carriage return, with WORK pointing at it. Anything other than a string
;; raises "Type mismatch" (error 6), and anything after it but the end of the statement "Syntax error".
;; Out:   STRING_BUFFER = the string, WORK = STRING_BUFFER, PTR_A moved past the statement, Y = 1
;; Uses:  A, X, PTR_B
EVALUATE_OS_STRING = $BED2

;; Evaluates a file name and starts an OSFILE control block for it at <FILE_BLOCK>, loading at PAGE.
;;
;; Sets the block's file name address to StrA and its load address to PAGE in the I/O processor's memory, the
;; high word from <READ_HIGH_ORDER_ADDRESS>, which this falls into.
;; Out:   FILE_BLOCK..FILE_BLOCK_LOAD+3 set, A = 0, X/Y = the high word of addresses
;; See:   <EVALUATE_OS_STRING>
SET_UP_FILE_BLOCK = $BEDD

;; Reads the high word of the I/O processor's addresses with OSBYTE &82 and puts it in the load address of
;; <FILE_BLOCK>.
;;
;; The word is &FFFF in a BBC Micro without a second processor, so that addresses refer to its own memory.
;; Out:   X = the low byte of the word, Y = its high byte, FILE_BLOCK_LOAD+2..FILE_BLOCK_LOAD+3 = the word, A = 0
READ_HIGH_ORDER_ADDRESS = $BEE7

;; SAVE: saves the program as a file. Syntax: SAVE "name".
;;
;; Finds TOP with <FIND_PROGRAM_END>, then saves PAGE to TOP with OSFILE 0. The load address is PAGE and the
;; execution address &8023, BASIC's start-up code at <BASIC_START>, both in the I/O processor's memory.
SAVE_COMMAND = $BEF3

;; LOAD: loads a program, replacing the one in memory, and clears the variables. Syntax: LOAD "name".
LOAD_COMMAND = $BF24

;; CHAIN: loads a program and runs it. Syntax: CHAIN "name".
CHAIN_STATEMENT = $BF2A

;; PTR#: moves a file's sequential pointer. Syntax: PTR#handle=value.
;;
;; Sets it with OSARGS 1, from IntA. The value must be a number: a string raises "Type mismatch" (error 6).
PTR_STATEMENT = $BF30

;; EXT#: gives the length of an open file. Syntax: EXT#handle.
;;
;; Falls into <PTR_FUNCTION> with the carry set, which makes its OSARGS call 2 instead of 0.
;; Out:   INT_A = the length, A = &40, an integer
EXT_FUNCTION = $BF46

;; PTR#: gives the position of a file's sequential pointer. Syntax: PTR#handle.
;;
;; The two ROLs turn the carry into OSARGS's reason: 0 to read the pointer, 2 to read the length for EXT#. The
;; expression evaluator calls this with the carry clear, from its compare of the token.
;; In:    carry = clear for PTR#, set for EXT#
;; Out:   INT_A = the value, A = &40, an integer
PTR_FUNCTION = $BF47

;; BPUT#: writes a byte to a file. Syntax: BPUT#handle,value.
;;
;; Writes the low byte of the value with OSBPUT.
BPUT_STATEMENT = $BF58

;; BGET#: reads a byte from a file. Syntax: BGET#handle.
;; Out:   INT_A = the byte, A = &40, an integer
BGET_FUNCTION = $BF6F

;; OPENIN: opens a file for input and gives its handle, or 0 when it cannot be opened. Syntax: OPENIN "name".
;; Out:   INT_A = the handle, A = &40, an integer
OPENIN_FUNCTION = $BF78

;; OPENOUT: opens a new file for output and gives its handle. Syntax: OPENOUT "name".
;; Out:   INT_A = the handle, A = &40, an integer
OPENOUT_FUNCTION = $BF7C

;; OPENUP: opens a file for input and output and gives its handle, or 0 when it cannot be opened. Syntax:
;; OPENUP "name".
;;
;; Falls into <OPEN_FILE>.
;; Out:   INT_A = the handle, A = &40, an integer
OPENUP_FUNCTION = $BF80

;; Opens the file named by the factor at PTRB with OSFIND, for OPENIN, OPENOUT and OPENUP, and returns its handle.
;;
;; The name must be a string: anything else raises "Type mismatch" (error 6).
;; In:    A = the OSFIND reason
;; Out:   INT_A = the handle, A = &40, an integer
OPEN_FILE = $BF82

OPEN_FILE_MISMATCH = $BF96

;; CLOSE#: closes a file, or every open file when the handle is 0. Syntax: CLOSE#handle.
CLOSE_STATEMENT = $BF99

;; Reads a # and a file handle from the statement at PTRA, for the file statements.
;;
;; Copies PTRA to PTRB and falls into <READ_HANDLE_B>.
;; Out:   A/Y = the handle, the low byte of INT_A
;; Uses:  X
READ_HANDLE_A = $BFA9

;; Reads a # and a file handle at PTRB: the next character, after any spaces, must be #, and the factor after it a
;; number.
;;
;; A missing # raises "Missing #" (error 45), and a string after it "Type mismatch" (error 6).
;; Out:   A/Y = the handle, the low byte of INT_A
;; Uses:  X
READ_HANDLE_B = $BFB5

;; Raises "Missing #" (error 45), for <READ_HANDLE_B>.
MISSING_HASH = $BFC3

;; Prints the text that follows the JSR to it, and returns to the first byte after the text with bit 7 set.
;;
;; The text is in the code, after the JSR. It is printed with OSASCI, so a carriage return also moves to a new line,
;; up to the first byte with bit 7 set. That byte is not printed: it is the first instruction run after the call,
;; which carries on there with a JMP, so it must be an opcode with bit 7 set. Each caller chooses that instruction.
;; Uses:  A, Y, WORK..WORK+1
;; Keeps: X
PRINT_INLINE = $BFCF

PRINT_INLINE_LOOP = $BFD9

PRINT_INLINE_NEXT = $BFDC

;; REPORT: prints the message of the last error. Syntax: REPORT.
;;
;; Starts a new line, then prints the message after the error number of the BRK that <ERROR_POINTER> points to,
;; up to its zero, expanding any tokens in it, such as the LINE of "LINE space".
REPORT_STATEMENT = $BFE4

REPORT_STATEMENT_LOOP = $BFEC

REPORT_STATEMENT_DONE = $BFF6

;; Seven bytes at the end of the ROM, after the last routine: a zero, "Roger" and a zero.
;;
;; Nothing in the ROM refers to them.
UNREFERENCED_END_BYTES = $BFF9

