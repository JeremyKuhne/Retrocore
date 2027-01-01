; rom: $0000-$0FFF sha256=def1e136f0231c9d0a4293b49ba192b02a85ee9c6f097feda6a72c3cfc7397c9
; data: $0037-$0037
; data: $0045-$0046
; data: $0052-$0053
; data: $00EC-$00ED
; data: $0112-$0113
; data: $0115-$0116
; data: $0119-$011D
; data: $01A9-$01B6
; data: $0237-$0329
; data: $0410-$0411
; data: $041C-$041D
; data: $0424-$0425
; data: $0445-$0446
; data: $0469-$046A
; data: $046E-$046F
; data: $0561-$0562
; data: $0606-$0607
; data: $0618-$061A
; data: $0633-$0635
; data: $06A1-$06A2
; data: $06C8-$06C9
; data: $06D6-$06D7
; data: $070F-$0710
; data: $0714-$0715
; data: $0718-$071C
; data: $074B-$074C
; data: $075B-$075C
; data: $0767-$0768
; data: $0790-$0791
; data: $079B-$079C
; data: $07A1-$07A2
; data: $07AC-$07AD
; data: $07BA-$07BB
; data: $07C5-$07C6
; data: $07DF-$07E0
; data: $07E5-$07E6
; data: $082B-$082C
; data: $0832-$0833
; data: $0838-$0839
; data: $0892-$0893
; data: $089C-$089D
; data: $08A3-$08A4
; data: $0948-$0949
; data: $0BAB-$0BC5
; data: $0EB2-$0EBC
; data: $0FD3-$0FE4
; data: $0FEE-$0FFF
;; The names of the TRS-80 Model III's Level I ROM, $0000-$0FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Power-up and reset: interrupts off, then the cold start.
START = $00

;; Finds the top of RAM by stepping down a page at a time until a byte can be changed. The probe goes on at
;; COLD_START_1, in the room TSTV leaves for the NMI's entry.
COLD_START = $04

;; RST $08: compares the next nonblank character at DE with the byte after the RST. On a match it steps
;; DE past it and returns past both inline bytes; otherwise it returns to the inline offset's target.
TSTC = $08

;; Prints a carriage return, falling into OUTC.
CRLF = $0E

;; RST $10: prints the character in A on the screen, or the printer while LPRINTING is set, and to tape while
;; the cassette motor runs. It keeps every register while the motor is off.
OUTC = $10

;; RST $18: skips spaces at DE and returns the next character in A.
IGNBLK = $18

;; RST $20: compares HL with DE, setting Z and C as for CP.
COMP = $20

;; Prints a carriage return on the screen, falling into SCREEN_OUTC.
SCREEN_CRLF = $26

;; RST $28: prints the character in A on the screen, ending any LPRINT or LLIST. It keeps every register while
;; the cassette motor is off; while it runs, the character also goes to tape, which changes the flags.
SCREEN_OUTC = $28

;; RST $30: ends a statement: the line must end here, or it is a WHAT? error.
FINISH = $30

;; RST $38: tests for a variable at DE (A-Z, or A(n)), returning its address in HL; carry when there is none.
TSTV = $38

;; The cold start's probe, continued: when a byte takes its complement, HL is the top of memory, and BASIC
;; starts with an empty program, through the NMI's entry.
COLD_START_1 = $56

;; The NMI, which the reset button raises: back to READY with a clean stack, the interrupts and NMIs masked,
;; the cassette's output quiet and the screen cleared.
NMI = $66

;; Room for A(n)'s element: the free bytes, from the top of memory down to the program.
TSTV_ROOM = $7B

;; Finishes A(n): SORRY? when the element would reach the program, otherwise returns its
;; address, counted down from the top of memory.
TSTV_ARRAY_ADDR = $8A

;; Treats an A with no parenthesis as the plain variable A.
TSTV_PLAIN_A = $95

;; Returns the address of a simple variable: $4000 plus four times its letter number.
;; Out: HL = the variable's address
TSTV_SIMPLE = $96

;; Jumps to QWHAT when the closing parenthesis of A(n) is missing.
TSTV_WHAT = $9D

;; Tests the character at DE for a digit; returns its value in A, or carry when it is not one.
TSTDIG = $A0

;; Finishes TSTC: on a match steps DE past the character, otherwise adds the inline offset
;; to the return address.
TSTC_RESOLVE = $AC

TSTDIG_2 = $B6

;; Reads a numeric constant at DE, with an optional decimal point and E exponent, onto the
;; FP stack.
;; Out: zero = no digits; clear when a number was read and pushed
FP_PARSE_CONST = $BA

;; Handles characters one at a time until a handler leaves the loop.
FP_PARSE_LOOP = $C1

;; Handles one character of a number: adds a digit, or else checks for the decimal point.
FP_PARSE_CHAR = $C6

;; Adds the digit in A to the mantissa; when it no longer fits, keeps the old value and
;; marks the mantissa full.
FP_PARSE_DIGIT = $D9

;; Counts a digit that did not fit, raising the power of ten unless it follows the point.
FP_PARSE_EXTRA = $E6

;; Checks for a decimal point; a second one ends the number.
FP_PARSE_POINT = $EB

;; Ends the digits: with none returns Z, otherwise pushes the mantissa and goes on to look
;; for an E exponent.
FP_PARSE_END = $F3

;; Goes on to the exponent, if any, after FP_STORE_RESULT stores the mantissa.
FP_PARSE_EXPONENT = $010F

;; Checks for a minus sign after the E, marking the exponent negative.
FP_EXP_SIGN = $0119

;; Clears the accumulator to read the exponent's digits.
FP_EXP_START = $011E

;; Adds each exponent digit to the accumulator, HOW? on overflow.
FP_EXP_DIGIT = $0121

;; Moves DE back to where the E was looked for and uses an exponent of zero.
FP_NO_EXP = $0130

;; Ends the exponent: HOW? if it does not fit in seven bits, then applies its sign.
FP_EXP_END = $0134

;; Adds the digit count adjustment in C to the power of ten in A.
FP_SCALE = $014B

;; Multiplies or divides the number by ten until the power of ten in A is used up.
FP_SCALE_LOOP = $014C

;; Multiplies the number by ten for a positive power.
FP_SCALE_UP = $015A

;; Recovers the remaining power and repeats.
FP_SCALE_NEXT = $015F

;; Returns NZ when digits were read.
FP_PARSE_DONE = $0162

;; Reports HOW? for an exponent that is too large.
FP_EXP_HOW = $0165

;; Clears the digit-seen flag (bit 6 of B) and the accumulator in C', H' and L'.
FP_PARSE_RESET = $0169

;; Clears the 24-bit accumulator in C', H' and L'.
FP_ACCUM_CLEAR = $016B

;; Multiplies HL by ten and adds the digit in A.
MUL10 = $0172

;; HOW? error: a number or line outside its range.
AHOW = $01A2

AHOW_1 = $01A3

;; Holds the HOW? message, ending in a carriage return.
HOW_MSG = $01A9

BREAK_MSG = $01AE

;; Warm start: prints READY, then reads lines, storing numbered ones and running others.
RSTART = $01B7

;; Resets the stack and the run state, then reads the next line.
RSTART_RESET = $01C6

RSTART_2 = $01CC

RSTART_3 = $0201

;; Clears the ten bytes of run state at $409D-$40A6 and points DE at the program start.
;; Out: DE = $4200
CLEAR_RUN_STATE = $0227

;; Clears one byte per pass.
CLEAR_RUN_LOOP = $022D

;; Lists the statement keywords and their handlers; a statement with no keyword is a LET.
TABLE1 = $0237

;; The statements a program can run; those before are direct only.
TABLE1_PROGRAM = $0262

TABLE2 = $02DD

TABLE3 = $02EC

TABLE4 = $0309

TABLE5 = $030F

TABLE7 = $0317

TABLE8 = $0322

;; Runs a line typed without a line number, looking its keyword up in TABLE1.
DIRECT = $032A

;; Looks the word at DE up in the keyword table at HL, allowing abbreviations that end in a period, and
;; jumps to its handler, or to the table's default when nothing matches.
EXEC = $032D

;; Keeps comparing while the word matches the entry.
EXEC_MATCH = $033B

EXEC_2 = $0345

;; Accepts a period as an abbreviation of the rest of the entry's word.
EXEC_ABBREV = $0348

EXEC_4 = $034C

;; Skips the rest of an abbreviated word to reach the handler's address.
EXEC_FIND_ADDR = $0355

EXEC_6 = $035A

;; Handles NEW: restarts, as at power-up, which clears the program and the screen.
ST_NEW = $0362

;; Handles END: returns to READY.
ST_END = $0366

ST_NEW_2 = $0369

;; Handles RUN: clears the run state and runs from the given line, or from the first.
ST_RUN = $036C

;; Runs the line after the one at DE, or returns to READY at the end of the program.
RUNNXL = $0374

ST_RUN_2 = $0377

ST_RUN_3 = $037C

ST_RUN_4 = $0382

;; Handles GOTO: runs from the given line, HOW? if there is no such line.
ST_GOTO = $0395

ST_GOTO_1 = $0399

;; Handles STOP and BREAK: prints BREAK AT and the line number on the screen, keeping the place for CONT.
ST_STOP = $03A2

ST_STOP_1 = $03C5

;; Handles CONT: resumes after the last STOP or BREAK, or returns to READY if there is none.
ST_CONT = $03C8

ST_CONT_1 = $03DC

;; Handles LLIST: lists on the printer.
ST_LLIST = $03DE

;; Handles LIST: lists from the given line, pausing while a key is held, until BREAK or the end.
ST_LIST = $03E3

ST_LIST_1 = $03EB

ST_LIST_2 = $03F7

ST_LIST_3 = $0400

ST_LIST_4 = $0405

;; Handles LPRINT: prints on the printer.
ST_LPRINT = $0407

;; Handles PRINT; after PRINT # the output goes to tape.
ST_PRINT = $040B

ST_PRINT_1 = $040C

;; Checks for a colon: prints a new line and runs the next statement.
PRINT_COLON = $041B

;; Checks for the end of the line: prints a new line and runs the next line.
PRINT_ENTER = $0423

;; Looks the next item up in TABLE6: TAB, AT, A$, B$, or else a string or expression.
PRINT_NEXT_ITEM = $042C

;; Prints a quoted string, or else evaluates and prints an expression.
PRINT_ITEM = $0432

;; Prints the string A$.
PRINT_ASTRING = $0439

;; Prints the string B$.
PRINT_BSTRING = $043E

PRINT_BSTRING_1 = $0441

PRINT_BSTRING_2 = $0444

PRINT_BSTRING_3 = $0447

PRINT_AT = $0453

PRINT_AT_1 = $0468

PRINT_AT_2 = $046D

PRINT_AT_3 = $0470

PRINT_AT_4 = $0475

PRINT_AT_5 = $0479

PRINT_TAB = $0481

PRINT_TAB_1 = $0488

ST_CLS = $0497

;; Prints the string variable at HL, stopping at a zero byte or at the end of its 16 bytes.
;; In: HL = the string's buffer
PRINT_STRVAR = $049B

ST_GOSUB = $04A6

ST_GOSUB_1 = $04AC

ST_RETURN = $04C8

ST_ON = $04E0

ST_ON_1 = $04ED

ON_GOTO = $04F1

ON_GOTO_1 = $04F5

ON_GOSUB = $04F9

;; Moves to the Nth line number in the list of an ON statement and evaluates it.
;; In: L = N, DE = the list
;; Out: HL = the line number
ON_SELECT = $0508

;; Skips one item of the list; at the statement's end ON goes on to the next statement.
ON_SKIP_ITEM = $050B

;; Evaluates the selected line number, then skips the rest of the statement.
ON_SELECT_LINE = $051B

;; Moves DE to the colon or carriage return that ends the statement.
;; Out: DE = the colon or carriage return, A = it
SKIP_STATEMENT = $051E

ST_FOR = $0528

ST_FOR_1 = $0534

FOR_TO = $0537

FOR_STEP = $0542

FOR_NO_STEP = $0547

FOR_NO_STEP_1 = $054A

FOR_NO_STEP_2 = $0562

FOR_NO_STEP_3 = $0580

ST_NEXT = $0585

ST_NEXT_1 = $058C

ST_NEXT_2 = $05A2

ST_NEXT_3 = $05C2

ST_NEXT_4 = $05C8

ST_NEXT_5 = $05D4

;; Handles REM and DATA by going on to the next line.
ST_REM = $05D8

;; Handles IF: when the condition is zero, skips to the next line.
ST_IF = $05DD

ST_IF_1 = $05E0

;; Continues a true IF by looking for THEN in TABLE8.
IF_TRUE = $05ED

;; Handles THEN: a line number after it works as GOTO, otherwise the statement after it runs.
IF_THEN = $05F3

IF_NO_THEN = $05F9

;; Recovers from bad input: restores the stack and current line saved by INPUT, then asks
;; again.
INPERR = $05FC

;; Handles INPUT; after INPUT # the values come from tape.
ST_INPUT = $0605

;; Reads INPUT from the keyboard: prints any quoted prompt, then reads a line after a
;; question mark.
INPUT_KEYBOARD = $0612

ST_INPUT_2 = $061B

ST_INPUT_3 = $0630

;; Stores the value at DE in the variable at HL: a number by evaluating it, a string by
;; copying it into the 16-byte buffer.
;; In: HL = the variable, zero = numeric, DE = the value
STORE_VALUE = $0636

;; Copies unquoted text up to a comma, quote or carriage return.
STORE_STR_COPY = $063A

;; Fills the rest of the string's 16-byte buffer with zero bytes.
STORE_STR_PAD = $0651

;; Steps past the opening quote of a quoted string.
STORE_STR_QUOTE = $065A

;; Copies quoted text up to the closing quote or a carriage return.
STORE_STR_QCOPY = $065B

;; Skips text that did not fit, up to a comma or carriage return.
STORE_STR_SKIP = $066C

;; Tests for a variable at DE, including the strings A$ and B$.
;; Out: HL = its address, zero = numeric (clear for a string), carry = no variable
TSTV_STR = $0676

;; Gives the buffer of A$ or B$, WHAT? for any other string name.
TSTV_STR_NAME = $0685

;; Handles a statement with no keyword as LET; an empty statement does nothing.
IMPLIED_LET = $0695

;; Handles LET: assigns a number, or a string to A$ or B$.
ST_LET = $069A

ST_LET_1 = $06A7

;; Restores the current line saved by INPUT, then reports WHAT?.
INPUT_BAD_VAR = $06A8

ST_LET_3 = $06AC

;; Handles RESTORE: makes the next READ start from the first DATA statement.
ST_RESTORE = $06AF

;; Assigns the values in the input buffer at $40AC to the variables listed at DE.
INPUT_VARS = $06B6

ST_RESTORE_2 = $06BF

;; Handles READ: assigns the next DATA items to the listed variables.
ST_READ = $06DB

ST_READ_1 = $06F4

;; Where STORE_VALUE returns to, with the READ line above it on the stack; the debugger finds that line by it.
READ_STORED = $0704

ST_READ_2 = $0713

ST_READ_3 = $0718

;; Ends INPUT at the last variable: restores the current line and finishes the statement.
INPUT_DONE = $071D

ST_READ_5 = $0722

;; Reports WHAT? when the input holds fewer values than INPUT has variables.
INPUT_MISSING = $0723

ST_READ_7 = $0724

;; Reports HOW? when no DATA statement is left to read.
READ_NO_DATA = $0727

;; The DATA table's match: a DATA statement found.
;; Out: carry = clear
DATA_FOUND = $072B

;; Skips the rest of a line that does not start with DATA, then searches on.
DATA_SKIP_LINE = $072D

;; Searches from the line at DE for a line starting with DATA.
;; Out: DE = past the word DATA, carry = the program ended first
FIND_DATA = $0733

;; Evaluates the expression at DE onto the FP stack, as EVALUATE calls it, then EXPR_RELOP.
EXPR = $073F

;; Finishes EXPR: applies a relational operator if one follows, pushing 1 or 0.
EXPR_RELOP = $0742

;; Handles > and >=, leaving 1 when true and 0 when false.
REL_GREATER = $074A

;; Handles > alone: true when the left value is the larger.
REL_GT = $0753

;; Handles <, <= and <>, leaving 1 when true and 0 when false.
REL_LESS = $075A

;; Handles < without =: <> is not equal, otherwise less than.
REL_LT_OR_NE = $0766

;; Handles =, leaving 1 when the values are equal and 0 otherwise.
REL_EQUAL = $076F

;; Handles < alone: true when the left value is the smaller.
REL_LT = $0775

;; Returns from EXPR when no relational operator follows, leaving the value as it is.
REL_NONE = $077B

;; Evaluates the right side and compares it with the left, popping both from the FP stack.
;; Out: HL = 0 (on the Model III, L), zero = equal, carry = the left value is less
REL_COMPARE = $077D

;; Returns 1, true: in HL, or on the Model III in L.
REL_TRUE = $0786

;; Looks for a relational operator in TABLE7.
REL_LOOKUP = $0789

;; Jumps to EXEC to look the word at DE up in the table at HL.
EXEC_JUMP = $078C

;; Evaluates a sum or difference of terms at DE, with an optional leading sign, onto the FP
;; stack.
EXPR2 = $078F

;; Steps past a leading plus sign.
XP21 = $079A

;; Evaluates the first term.
XP22 = $079D

;; Adds the next term while a plus sign follows.
XP23 = $07A0

;; Checks for a minus sign; anything else ends the sum.
XP25 = $07AB

;; Evaluates a term and subtracts it from the value so far.
XP26 = $07AE

;; Evaluates a product or quotient of factors at DE onto the FP stack.
EXPR3 = $07B6

;; Multiplies by the next factor while an asterisk follows.
XP31 = $07B9

;; Divides by the next factor after a slash; anything else ends the product.
XP34 = $07C4

;; Evaluates a factor at DE, first looking for a function name in TABLE3.
EXPR4 = $07CF

;; Evaluates a factor that is not a function: a variable, a constant, or an expression in
;; parentheses.
NOT_FUNCTION = $07D4

;; Reads a numeric constant; when there is none, falls into PARN.
XP41 = $07DA

;; Evaluates an expression in parentheses at DE, WHAT? when a parenthesis is missing.
PARN = $07DE

;; Returns to the caller.
XP42 = $07E7

;; Jumps to QWHAT.
XP43 = $07E8

;; Evaluates the expression at DE as an integer.
;; Out: HL = the integer
EXPR_INT = $07EB

;; Pops the value on the FP stack as an integer.
;; Out: HL = the integer
EXPR_INT_CONV = $07EE

;; Evaluates the expression at DE as an integer, HOW? when it is negative.
;; Out: HL = the integer
EXPR_UINT = $07F1

;; Evaluates an expression in parentheses at DE as an integer.
;; Out: HL = the integer
PARN_INT = $07FA

;; Handles ABS(): clears the sign of the value on the FP stack.
FN_ABS = $07FF

;; Handles MEM: pushes the number of bytes free between the program and the top of memory.
FN_MEM = $0807

;; Handles INT(): replaces the value with its integer part, rounded down.
FN_INT = $0815

FN_INT_1 = $081B

;; Handles RESET(x,y): turns that graphics block off.
ST_RESET = $081E

;; Handles SET(x,y): turns that graphics block on.
ST_SET = $0822

;; Handles POINT(x,y): pushes 1 when that graphics block is on, otherwise 0.
FN_POINT = $0826

;; Parses (x,y), finds that graphics block on the screen, and sets, resets or tests it.
;; In: A = 1 for SET, $80 for RESET, 0 for POINT
GRAPHICS = $0828

FN_POINT_2 = $083E

FN_POINT_3 = $0846

FN_POINT_4 = $085E

FN_POINT_5 = $0871

FN_POINT_6 = $087F

;; Pushes 1 when the block's bit is set, otherwise 0.
POINT_RESULT = $0881

FN_POINT_8 = $0888

;; Sets the block's bit on the screen and ends the statement.
SET_BLOCK = $088B

;; Parses a variable and an equals sign at DE, then evaluates and stores the expression.
;; Out: HL = the variable's address
SETVAL = $088E

;; Evaluates the expression at DE and stores it in the variable at HL.
;; In: HL = the variable
SETVAL_EXPR = $0894

;; Ends a statement at a colon or carriage return by running the next statement or line;
;; otherwise returns.
FIN = $089B

;; Checks for a carriage return, going on to the next line.
FI1 = $08A2

;; Returns when the statement does not end here.
FI2 = $08A9

;; Reads an optional line number, then requires the end of the line.
;; Out: HL = the number, or 0
LINENUM_ENDCHK = $08AA

;; Requires a carriage return as the next nonblank character at DE, WHAT? otherwise.
ENDCHK = $08AD

;; Reports WHAT?, saving DE for the error line display.
QWHAT = $08B1

QWHAT_1 = $08B2

;; Prints the message at DE and, while a program runs, the line it stopped at; then RSTART.
ERROR = $08B5

ERROR_1 = $08DD

;; Reports SORRY (out of memory), saving DE for the error line display.
QSORRY = $08E0

ERROR_3 = $08E1

;; Reads a line from the keyboard into the buffer at DE, with backspace, line delete and BREAK.
GETLN = $08E6

;; Prints the prompt character in A, then reads a line into the buffer at $40AC.
;; In: A = the prompt
;; Out: DE = past the carriage return
GETLN_PROMPT = $08E8

;; Waits for a key and handles ENTER, backspace and BREAK; other control keys are ignored.
GETLN_KEY = $08EC

;; Stores the character, returning at a carriage return; a full buffer drops the last one.
GETLN_STORE = $0901

;; Removes the last character, or starts over when the buffer is empty.
GETLN_BACK = $090E

;; Searches the program from its start for line HL.
;; In: HL = the line number
;; Out: DE = that line or the next higher one, zero = found, carry = past the end
FNDLN = $0916

;; Searches from the line at DE for line HL; returns to READY when DE is below the program.
;; In: HL = the line number, DE = a line
;; Out: DE = that line or the next higher one, zero = found, carry = past the end
FNDLP = $0919

;; Skips past the line at DE, then searches on for line HL.
FNDNXT = $0931

;; Steps DE, then skips to the end of the line and searches on.
FL2 = $0932

;; Skips to the end of the line at DE, then searches on from the next line.
FNDSKP = $0933

;; Prints the string at DE through its carriage return.
PRTSTG = $093B

;; Prints the string at DE up to the character in A, or through a carriage return.
;; In: A = the end character, DE = the string
;; Out: DE = past the last character read, A = it
PRTSTG_TERM = $093C

;; Prints one character per pass.
PS1 = $093D

;; Prints a quoted string at DE; returns past the two-byte jump after the call when there is
;; one, or to that jump when there is not.
QTSTG = $0947

;; Returns when no quote follows.
QTSTG_NONE = $0958

;; Prints the signed integer in HL as a decimal number.
;; In: HL = the number
PRTNUM = $0959

;; Prints and pops the number on the FP stack, in fixed or E notation, after a sign or space
;; and before a space.
FP_PRINT = $095C

;; Picks a minus sign or a space for the sign.
FP_PRINT_SIGN = $096F

;; Prints the sign character, clears the sign and starts the power of ten at -1.
FP_PRINT_SIGN_OUT = $0979

;; Multiplies by ten, lowering the power, while the value is below the constant at $0EB9.
FP_PRINT_UP = $0980

;; Divides by ten, raising the power, until the value is below the constant at $0EB5.
FP_PRINT_DOWN = $0990

;; Shifts the mantissa right by the binary exponent to make it a whole number.
FP_PRINT_ALIGN = $09A0

;; Shifts the mantissa one bit per pass.
FP_PRINT_SHIFT = $09A5

;; Converts the mantissa to seven decimal digits in the buffer at IX.
FP_PRINT_DIGITS = $09B2

;; Produces one digit per pass by multiplying by ten.
FP_PRINT_DIGIT = $09BA

;; Rounds the digits at the last one, carrying upward and noting the nonzero digits in C.
FP_PRINT_ROUND = $09CE

;; Stores the rounded digit.
FP_ROUND_STORE = $09DB

;; Moves on to the next digit up; a carry out of the top raises the power.
FP_ROUND_NEXT = $09E2

;; Prints in fixed notation when the power of ten fits in six digits, otherwise in E
;; notation.
FP_PRINT_FORMAT = $09EF

;; Prints the digits with one before the point, then E and the exponent's sign.
FP_PRINT_EXP = $09FF

;; Prints a plus sign for a positive exponent.
FP_PRINT_EXP_PLUS = $0A17

;; Splits the exponent into its tens and units.
FP_PRINT_EXP_VAL = $0A19

;; Counts the tens, one per pass.
FP_PRINT_EXP_TENS = $0A1B

;; Prints the exponent's two digits.
FP_PRINT_EXP_DIG = $0A24

;; Prints a space, pops the number and restores the registers.
FP_PRINT_DONE = $0A2D

;; Prints the digits at HL with a decimal point after B of them, up to the last nonzero one;
;; pads with zeros up to the point.
;; In: HL = the digits, B = digits before the point, C = a bit per digit left
PRINT_DIGITS = $0A39

;; Prints the decimal point when B reaches zero.
PRINT_DIGITS_LOOP = $0A3A

;; Prints one digit, continuing while digits are left in C.
PRINT_DIGIT_ONE = $0A40

;; Prints the program line at DE: its number, then its text through the carriage return.
;; In: DE = the line
;; Out: DE = past the line
PRTLN = $0A4F

;; Copies the bytes from DE up to HL to BC, ascending.
;; In: DE = the source, HL = the source's end, BC = the destination
MVUP = $0A5B

;; Copies bytes downward, decrementing DE and HL, until DE reaches BC.
;; In: DE = the source's end, HL = the destination's end, BC = the source's start
MVDOWN = $0A63

;; Copies one byte downward.
MD1 = $0A6A

;; Restores the FOR loop state saved by PUSHA from the stack.
POPA = $0A70

;; Returns to the caller with its return address back on the stack.
PP1 = $0A89

;; Saves the FOR loop state on the stack, SORRY if the stack would drop below $4180.
PUSHA = $0A8B

;; Pushes the loop variable's address, then returns.
PU1 = $0AB4

;; Continues OUTC: while the motor runs, adds the character to the tape line buffer and
;; writes the line at a carriage return; otherwise shows it.
OUTC_TAPE = $0AB7

;; Sends the character to the printer while LPRINTING is set, once it is ready; otherwise to the screen.
OUTC_PRINTER = $0AD3

OUTC_PRINTER_1 = $0AD9

;; Puts a printable character at the cursor, or handles a control character.
OUTC_SCREEN = $0AE6

;; Scrolls the screen up a line when the cursor has passed its end.
OUTC_SCROLL = $0AF2

;; Draws the cursor at HL, saves its place and restores the registers.
OUTC_CURSOR = $0B09

;; Handles a carriage return by blanking the rest of the line.
OUTC_CONTROL = $0B11

;; Handles $0C by clearing the screen and homing the cursor.
OUTC_CLEAR = $0B1A

;; Blanks one screen line per pass.
OUTC_CLEAR_LOOP = $0B21

;; Handles $1D by erasing the cursor and moving back one place; ignores other codes.
OUTC_BACKSPACE = $0B2E

;; Fills the screen with spaces from HL to the end of its 64-column line.
;; Out: HL = the start of the next line
CLEAR_TO_EOL = $0B37

;; Returns the key pressed, if any, after echoing it and waiting for its release.
;; Out: A = the key, zero = no key
KBD_SCAN = $0B40

KBD_SCAN_1 = $0B4D

;; Debounces, then turns the key down into its character, applying SHIFT; rescans if the
;; key is gone.
;; Out: A = the character
KEY_DECODE = $0B55

;; Waits a moment for the key to settle.
KEY_DEBOUNCE = $0B57

;; Reads the keyboard rows in turn until one has a key down.
KEY_FIND_ROW = $0B61

;; Starts from the row's first code in KEY_ROW_CODES.
KEY_FOUND = $0B6E

;; Adds the key's column to the code, then sorts it by range.
KEY_FIND_BIT = $0B70

;; Looks an ENTER, CLEAR, BREAK, arrow or space key up in KEY_SPECIAL_CODES.
KEY_SPECIAL = $0B85

;; Returns a letter, or its control code with SHIFT.
KEY_LETTER = $0B91

;; Returns a digit, colon or semicolon, or its shifted symbol.
KEY_DIGIT = $0B98

;; Masks the code with $2F to give the other symbol on the key.
KEY_MASK_2F = $0B9C

;; Returns a comma, minus, period or slash, or its shifted symbol.
KEY_PUNCT = $0B9F

;; Reads the SHIFT key and returns the code from B.
;; Out: A = B, zero = SHIFT is up
KEY_SHIFT = $0BA5

TABLE6 = $0BAB

;; Tells a line that starts with DATA from one that does not.
DATA_TABLE = $0BBE

;; Pushes the 4-byte variable at HL onto the FP stack, unpacking its sign into a fifth byte.
;; In: HL = the variable
FP_PUSH_VAR = $0BC6

;; Pops the variable's address from the stack and stores the FP value there.
FP_STORE_PUSHED = $0BEB

;; Pops the top of the FP stack into the 4-byte variable at HL, packing the sign.
;; In: HL = the variable
FP_POP_VAR = $0BEC

;; Pops the top of the FP stack as an integer rounded down, HOW? when it needs over 15 bits.
;; Out: HL = the integer
FP_TO_INT = $0C0E

;; Handles a value below one: integer part zero, with a fraction.
FP_TO_INT_FRAC = $0C2F

;; Loads the mantissa to shift its integer part into DE.
FP_TO_INT_SHIFT = $0C33

;; Shifts one bit into DE per pass.
FP_TO_INT_LOOP = $0C3D

;; Applies the sign; a negative value with a fraction is rounded down.
FP_TO_INT_SIGN = $0C49

;; Negates the integer.
FP_TO_INT_NEG = $0C52

;; Returns the integer in HL.
FP_TO_INT_DONE = $0C55

;; Pushes 10 onto the FP stack.
FP_PUSH_TEN = $0C59

;; Pushes the signed integer in HL onto the FP stack.
;; In: HL = the integer
FP_PUSH_INT = $0C5C

;; Makes DE positive.
;; Out: DE = its magnitude, carry = it was negative
ABS_DE = $0C78

;; Negates DE and sets carry.
NEG_DE = $0C7B

;; Multiplies the top of the FP stack by ten.
FP_MUL10 = $0C87

;; Replaces the top two FP stack entries with their product.
FP_MUL = $0C8A

;; Divides the top of the FP stack by ten.
FP_DIV10 = $0C98

;; Replaces the top two FP stack entries with the second divided by the top, HOW? when the
;; top is zero.
FP_DIV = $0C9B

;; Goes on to store the result.
FP_STORE_JR = $0CA7

;; Compares the top of the FP stack with the 4-byte constant at HL, leaving the stack as
;; it was.
;; Out: zero = equal, carry = the value is less
FP_CMP_CONST = $0CA9

;; Compares the second FP stack entry with the top and pops both.
;; Out: zero = equal, carry = the second is less
FP_COMPARE = $0CB4

;; Drops entries from the FP stack, then sets the flags from the comparison.
FP_CMP_DROP = $0CBA

;; Replaces the top two FP stack entries with the second minus the top.
FP_SUB = $0CC2

;; Checks the top for zero before subtracting.
FP_SUB_CHECK = $0CCC

;; Drops the top, leaving the second, when Z; otherwise flips the top's sign and adds.
FP_SUB_NEGATE = $0CCD

;; Replaces the top two FP stack entries with their sum.
FP_ADD = $0CD3

;; Compares the magnitudes, swapping the operands so the larger is in H, L and C'H'L'.
FP_ADD_ALIGN = $0CDB

;; Adds the mantissas and stores the result.
FP_ADD_LARGER = $0CE9

;; Handles equal magnitudes: zero for opposite signs, else doubles by raising the exponent.
FP_ADD_EQUAL = $0CEE

;; Flips the sign of the top FP stack entry and restores DE.
FP_NEG_RESULT = $0CF9

;; Makes the top entry the result in place of the second, then pops.
FP_SET_TO_TOP = $0D03

;; Copies the top operand into the result registers and stores it.
FP_RESULT_TOP = $0D04

;; Sets the result to zero and stores it.
FP_RESULT_ZERO = $0D0D

;; Stores H, L and C'H'L' over the second entry, pops the top and restores DE.
FP_STORE_RESULT = $0D0F

;; Pops the top entry, restores DE and returns.
FP_DROP_TOP = $0D20

;; Multiplies the second value by the top with 24 shift-and-add steps, leaving the result
;; in H, L and C'H'L'.
FP_MULTIPLY = $0D27

;; Shifts the next multiplier bit out, adding the multiplicand when it is set.
FP_MUL_LOOP = $0D3D

;; Counts the step; after the last, goes on to the exponent.
FP_MUL_NEXT = $0D4B

;; Shifts the product right one bit.
FP_MUL_SHIFT = $0D53

;; Divides the second value by the top with restoring division, leaving the result in H, L
;; and C'H'L'.
FP_DIVIDE = $0D5C

;; Subtracts the divisor, adding it back when the remainder goes negative.
FP_DIV_LOOP = $0D68

;; Shifts the quotient bit in and counts the step.
FP_DIV_BIT = $0D72

;; Goes on to handle the carry and add the exponents.
FP_MULDIV_END = $0D83

;; Shifts the remainder left; a bit carried out forces a subtraction.
FP_DIV_SHIFT = $0D85

;; Sets the flags from comparing the second value (H, L) with the top (D, E).
;; Out: zero = equal, carry = the second is less
FP_CMP_FLAGS = $0D94

;; Handles a zero second value: equal when the top is zero, else the top's sign decides.
FP_CMP_ZERO = $0DA0

;; Returns when the values are equal.
FP_CMP_MAG_DONE = $0DA7

;; Tests the sign in H, which decides the order for values of opposite sign.
FP_CMP_SIGN = $0DA8

;; Keeps the carry and clears Z when the tested sign is positive.
FP_CMP_TO_CARRY = $0DAA

;; Inverts the carry and returns.
FP_CMP_INVERT = $0DB1

;; Compares the magnitudes: the exponents L and E, then the mantissas C'H'L' and B'D'E'.
;; Out: zero = equal, carry = the second is smaller
FP_CMP_MAG = $0DB3

;; Moves the sign of the exponent difference into carry.
FP_CMP_EXP_SIGN = $0DBC

;; Compares the mantissas when the exponents match.
FP_CMP_MANT = $0DBE

;; Switches back to the main registers and returns.
FP_CMP_MANT_END = $0DC9

;; Shifts the smaller mantissa right to align it, then adds or subtracts the mantissas.
;; Out: H = the result's sign, L = its exponent, C'H'L' = its mantissa
FP_ADD_MANT = $0DCB

;; Shifts the smaller mantissa right one bit per pass.
FP_ALIGN_LOOP = $0DD3

;; Adds the mantissas when the signs agree, or subtracts them when they differ.
FP_ADD_SIGNS = $0DDD

;; On a carry out, shifts the mantissa right and adds one to the exponent.
FP_ADD_CARRY = $0DE9

;; Switches to the main registers to adjust the exponent.
FP_ADD_EXP_SW = $0DF2

;; Adds E and the carry to the exponent in L, checking for overflow.
FP_ADD_EXP = $0DF3

;; Stores A as the exponent unless it went out of range.
FP_SET_EXP = $0DF5

;; Subtracts the mantissas, then normalizes the result.
FP_SUB_MANT = $0DFA

;; Shifts the mantissa left until its top bit is set, lowering the exponent to match; a
;; zero mantissa gives exponent $80, zero.
FP_NORMALIZE = $0E00

;; Shifts one bit per pass until the top bit is set.
FP_NORM_LOOP = $0E05

;; Sets the exponent byte to $80, meaning zero, and returns.
FP_ZERO_EXP = $0E0E

;; Adds the shift count to the exponent.
FP_NORM_DONE = $0E11

;; Handles an exponent out of range: zero when bit 7 of H is set, otherwise HOW?.
FP_EXP_RANGE = $0E15

;; Loads the top two FP stack entries: the second into H, L and C'H'L', the top into D, E
;; and B'D'E', saving DE for the caller.
;; Out: A = $80, zero = the second is zero
FP_FETCH2 = $0E1E

;; Handles RND(n): a random whole number from 1 to n, or a fraction below 1 for RND(0).
FN_RND = $0E47

;; Steps the 24-bit seed at $40A7 and pushes it onto the FP stack as a fraction below 1.
FP_RANDOM = $0E64

;; Multiplies by one byte of the constant at $0EB2 per pass.
RANDOM_BYTE = $0E77

;; Shifts the product and adds the seed for each set bit.
RANDOM_BIT = $0E7A

;; Counts the bits, then moves on to the next byte.
RANDOM_NEXT = $0E89

;; Reads a line number at DE, WHAT? when there are no digits.
;; Out: HL = the number
READ_LINENUM = $0EBD

;; Jumps to QWHAT.
LINENUM_WHAT = $0EC1

;; Reads a decimal number at DE into HL, with B the count of digits; HOW? past 32767.
TSTNUM = $0EC4

TSTNUM_1 = $0ECC

TSTNUM_2 = $0ED7

;; Ends the digits: HOW? when the number needs more than 15 bits, else returns it.
;; Out: HL = the number, A = B = the digit count, zero = no digits
TSTNUM_DONE = $0EDA

;; Handles CLOAD: reads a program from tape, WHAT? on a checksum error.
ST_CLOAD = $0EE9

ST_CLOAD_1 = $0EF1

;; Starts the motor, waits for the $A5 sync byte, then reads the start and end addresses
;; and the bytes between into memory.
;; Out: HL = the end address, zero = the checksum is good
TAPE_READ_BLOCK = $0EF4

;; Reads bits until the last eight form $A5.
TAPE_SYNC = $0EF9

;; Reads and stores a byte, flipping the screen's asterisk at each carriage return.
TAPE_READ_LOOP = $0F1A

;; Adds the byte to the checksum and repeats through the end address.
TAPE_READ_SUM = $0F2D

;; Handles CSAVE: writes the program to tape.
ST_CSAVE = $0F3B

;; Writes 128 zero bytes, $A5, the addresses in HL and DE, the bytes from HL up to DE
;; and a checksum, then stops the motor.
;; In: HL = the start, DE = the end
TAPE_WRITE_BLOCK = $0F4B

;; Writes one zero byte of the leader per pass.
TAPE_LEADER = $0F4D

;; Writes one data byte per pass.
TAPE_WRITE_LOOP = $0F6A

;; Waits for a clock pulse on the tape, then samples the data bit and shifts it into A.
;; In: A = the bits so far
;; Out: A = shifted left, with the new bit in bit 0
CASSETTE_READ_BIT = $0F7A

CASSETTE_READ_BIT_1 = $0F7C

CASSETTE_READ_BIT_2 = $0F83

CASSETTE_READ_BIT_3 = $0F89

;; Reads a byte from the tape into A.
CASSETTE_READ = $0F94

CASSETTE_READ_1 = $0F96

;; Writes the byte in A to the tape, adding it to the checksum in C.
CASSETTE_WRITE = $0F9C

CASSETTE_WRITE_1 = $0FA0

CASSETTE_WRITE_2 = $0FAA

;; Waits out the data pulse's time for a 0 bit.
CASSETTE_WRITE_GAP = $0FB2

CASSETTE_WRITE_3 = $0FB4

CASSETTE_WRITE_4 = $0FB6

;; Writes one pulse to the tape: a short swing up, then down, then a pause.
CASSETTE_WRITE_BIT = $0FBA

CASSETTE_WRITE_BIT_1 = $0FC0

CASSETTE_WRITE_BIT_2 = $0FC7

CASSETTE_WRITE_BIT_3 = $0FCE

CASSETTE_WRITE_BIT_4 = $0FD0

;; Each keyboard row's first code less one, for rows 0-6.
KEY_ROW_CODES = $0FD6

;; Row 6's codes: ENTER, CLEAR, BREAK, the up, down, left and right arrows, and SPACE.
KEY_SPECIAL_CODES = $0FDD

;; Turns the cassette motor off, with the video wait back on.
CASSETTE_OFF = $0FE5

;; Turns the cassette motor on, with no video wait to upset the tape's timing.
CASSETTE_ON = $0FE9

;; Writes the options port: bit 1 the cassette motor, bit 5 the video wait.
CASSETTE_OPTIONS = $0FEB

READY_MSG = $0FEE

WHAT_MSG = $0FF4

SORRY_MSG = $0FFA

KEYBOARD_ROW0 = $3801

KEYBOARD_ALL = $387F

KEYBOARD_ROW7 = $3880

VIDEO = $3C00

BLINKSTAR = $3C01

CURSOR = $4068

MEMTOP = $406A

TXTUNF = $406C

LOPLMT = $406E

LPRINTING = $4090

LOPINC = $4091

LOPLN = $4093

LOPPT = $4095

STOPLN = $4097

INPPTR = $4099

SCRATCH = $409B

STOPPT = $409D

CURRNT = $409F

DATAPTR = $40A1

STKGOS = $40A3

LOPVAR = $40A5

