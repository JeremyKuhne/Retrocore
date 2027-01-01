; rom: $0000-$0FFF sha256=74040b583672571038c8239695148194b073333cc7808c952cfecf2a78a20f8c
; data: $0007-$0007
; data: $001F-$001F
; data: $0026-$0027
; data: $0037-$0037
; data: $0045-$0046
; data: $0052-$0053
; data: $00D8-$00D9
; data: $00FE-$00FF
; data: $0101-$0102
; data: $0105-$0109
; data: $01A9-$01C8
; data: $0249-$033F
; data: $0430-$0431
; data: $043C-$043D
; data: $0444-$0445
; data: $0465-$0466
; data: $0489-$048A
; data: $048E-$048F
; data: $057F-$0580
; data: $0624-$0625
; data: $0636-$0638
; data: $0651-$0653
; data: $06BF-$06C0
; data: $06E6-$06E7
; data: $06F4-$06F5
; data: $072D-$072E
; data: $0732-$0733
; data: $0736-$073A
; data: $0764-$0765
; data: $0774-$0775
; data: $0783-$0784
; data: $07AE-$07AF
; data: $07B9-$07BA
; data: $07BF-$07C0
; data: $07CA-$07CB
; data: $07D8-$07D9
; data: $07E3-$07E4
; data: $07FD-$07FE
; data: $0801-$0802
; data: $0845-$0846
; data: $084C-$084D
; data: $0852-$0853
; data: $08AC-$08AD
; data: $08B4-$08B5
; data: $08BB-$08BC
; data: $095C-$095D
; data: $0BAB-$0BC2
; data: $0EB2-$0EBC
;; The names of the TRS-80 Model I's Level I ROM, $0000-$0FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Power-up and reset: interrupts off, then the cold start.
START = $00

;; RST $08: compares the next nonblank character at DE with the byte after the RST. On a match it steps
;; DE past it and returns past both inline bytes; otherwise it returns to the inline offset's target.
TSTC = $08

;; Prints a carriage return, falling into OUTC.
CRLF = $0E

;; RST $10: prints the character in A on the screen, keeping every register.
OUTC = $10

;; RST $18: evaluates the expression at DE.
EXPR = $18

;; RST $20: compares HL with DE, setting Z and C as for CP.
COMP = $20

;; RST $28: skips spaces at DE and returns the next character in A.
IGNBLK = $28

;; RST $30: ends a statement: the line must end here, or it is a WHAT? error.
FINISH = $30

;; RST $38: tests for a variable at DE (A-Z, or A(n)), returning its address in HL; carry when there is none.
TSTV = $38

;; Finishes A(n): SORRY? when the element would reach the program, otherwise returns its
;; address, counted down from the top of memory.
TSTV_ARRAY_ADDR = $76

;; Treats an A with no parenthesis as the plain variable A.
TSTV_PLAIN_A = $81

;; Returns the address of a simple variable: $4000 plus four times its letter number.
;; Out: HL = the variable's address
TSTV_SIMPLE = $82

;; Jumps to QWHAT when the closing parenthesis of A(n) is missing.
TSTV_WHAT = $89

;; Tests the character at DE for a digit; returns its value in A, or carry when it is not one.
TSTDIG = $8C

;; Finishes TSTC: on a match steps DE past the character, otherwise adds the inline offset
;; to the return address.
TSTC_RESOLVE = $98

TSTDIG_2 = $A2

;; Reads a numeric constant at DE, with an optional decimal point and E exponent, onto the
;; FP stack.
;; Out: zero = no digits; clear when a number was read and pushed
FP_PARSE_CONST = $A6

;; Handles characters one at a time until a handler leaves the loop.
FP_PARSE_LOOP = $AD

;; Handles one character of a number: adds a digit, or else checks for the decimal point.
FP_PARSE_CHAR = $B2

;; Adds the digit in A to the mantissa; when it no longer fits, keeps the old value and
;; marks the mantissa full.
FP_PARSE_DIGIT = $C5

;; Counts a digit that did not fit, raising the power of ten unless it follows the point.
FP_PARSE_EXTRA = $D2

;; Checks for a decimal point; a second one ends the number.
FP_PARSE_POINT = $D7

;; Ends the digits: with none returns Z, otherwise pushes the mantissa and goes on to look
;; for an E exponent.
FP_PARSE_END = $DF

;; Goes on to the exponent, if any, after FP_STORE_RESULT stores the mantissa.
FP_PARSE_EXPONENT = $FB

;; Checks for a minus sign after the E, marking the exponent negative.
FP_EXP_SIGN = $0105

;; Clears the accumulator to read the exponent's digits.
FP_EXP_START = $010A

;; Adds each exponent digit to the accumulator, HOW? on overflow.
FP_EXP_DIGIT = $010D

;; Moves DE back to where the E was looked for and uses an exponent of zero.
FP_NO_EXP = $011C

;; Ends the exponent: HOW? if it does not fit in seven bits, then applies its sign.
FP_EXP_END = $0120

;; Adds the digit count adjustment in C to the power of ten in A.
FP_SCALE = $0137

;; Multiplies or divides the number by ten until the power of ten in A is used up.
FP_SCALE_LOOP = $0138

;; Multiplies the number by ten for a positive power.
FP_SCALE_UP = $0146

;; Recovers the remaining power and repeats.
FP_SCALE_NEXT = $014B

;; Returns NZ when digits were read.
FP_PARSE_DONE = $014E

;; Reports HOW? for an exponent that is too large.
FP_EXP_HOW = $0151

;; Clears the digit-seen flag (bit 6 of B) and the accumulator in C', H' and L'.
FP_PARSE_RESET = $0155

;; Clears the 24-bit accumulator in C', H' and L'.
FP_ACCUM_CLEAR = $0157

;; Multiplies HL by ten and adds the digit in A.
MUL10 = $015E

;; Finds the top of RAM by stepping down a page at a time until a byte can be changed, then
;; starts BASIC with an empty program.
COLD_START = $018E

;; HOW? error: a number or line outside its range.
AHOW = $01A2

AHOW_1 = $01A3

;; Holds the HOW? message, ending in a carriage return.
HOW_MSG = $01A9

READY_MSG = $01AE

WHAT_MSG = $01B4

SORRY_MSG = $01BA

BREAK_MSG = $01C0

;; Warm start: prints READY, then reads lines, storing numbered ones and running others.
RSTART = $01C9

;; Resets the stack and the run state, then reads the next line.
RSTART_RESET = $01D8

RSTART_2 = $01DE

RSTART_3 = $0213

;; Clears the ten bytes of run state at $409D-$40A6 and points DE at the program start.
;; Out: DE = $4200
CLEAR_RUN_STATE = $0239

;; Clears one byte per pass.
CLEAR_RUN_LOOP = $023F

;; Lists the statement keywords and their handlers; a statement with no keyword is a LET.
TABLE1 = $0249

;; The statements a program can run; those before are direct only.
TABLE1_PROGRAM = $026D

TABLE2 = $02E0

TABLE3 = $02EF

TABLE4 = $030C

TABLE5 = $0312

TABLE6 = $031A

TABLE7 = $032D

TABLE8 = $0338

;; Runs a line typed without a line number, looking its keyword up in TABLE1.
DIRECT = $0340

;; Looks the word at DE up in the keyword table at HL, allowing abbreviations that end in a period, and
;; jumps to its handler, or to the table's default when nothing matches.
EXEC = $0343

;; Keeps comparing while the word matches the entry.
EXEC_MATCH = $0351

EXEC_2 = $035B

;; Accepts a period as an abbreviation of the rest of the entry's word.
EXEC_ABBREV = $035E

EXEC_4 = $0362

;; Skips the rest of an abbreviated word to reach the handler's address.
EXEC_FIND_ADDR = $036B

EXEC_6 = $0370

;; Handles NEW: clears the screen and the program, then returns to READY.
ST_NEW = $0378

;; Clears the screen and empties the program, then returns to READY; the cold start
;; enters here.
ST_NEW_CLEAR = $037B

ST_NEW_2 = $0384

;; Handles END: returns to READY.
ST_END = $0387

;; Handles RUN: clears the run state and runs from the given line, or from the first.
ST_RUN = $038C

;; Runs the line after the one at DE, or returns to READY at the end of the program.
RUNNXL = $0394

ST_RUN_2 = $0397

ST_RUN_3 = $039C

ST_RUN_4 = $03A2

;; Handles GOTO: runs from the given line, HOW? if there is no such line.
ST_GOTO = $03B5

ST_GOTO_1 = $03BC

;; Handles STOP and BREAK: prints BREAK AT and the line number, keeping the place for CONT.
ST_STOP = $03C5

ST_STOP_1 = $03E8

;; Handles CONT: resumes after the last STOP or BREAK, or returns to READY if there is none.
ST_CONT = $03EB

ST_CONT_1 = $03FF

;; Handles LIST: lists twelve lines from the given line, then one more for each up arrow
;; until ENTER.
ST_LIST = $0401

ST_LIST_1 = $0409

;; Lists one more line, then waits for up arrow (another line) or ENTER (stop).
LIST_MORE = $0418

ST_LIST_3 = $0420

ST_LIST_4 = $042D

;; Handles PRINT; after PRINT # the output goes to tape.
ST_PRINT = $042F

;; Checks for a colon: prints a new line and runs the next statement.
PRINT_COLON = $043B

;; Checks for the end of the line: prints a new line and runs the next line.
PRINT_ENTER = $0443

;; Looks the next item up in TABLE6: TAB, AT, A$, B$, or else a string or expression.
PRINT_NEXT_ITEM = $044C

;; Prints a quoted string, or else evaluates and prints an expression.
PRINT_ITEM = $0452

;; Prints the string A$.
PRINT_ASTRING = $0459

;; Prints the string B$.
PRINT_BSTRING = $045E

PRINT_BSTRING_1 = $0461

PRINT_BSTRING_2 = $0464

PRINT_BSTRING_3 = $0467

PRINT_AT = $0473

PRINT_AT_1 = $0488

PRINT_AT_2 = $048D

PRINT_AT_3 = $0490

PRINT_AT_4 = $0495

PRINT_AT_5 = $0499

PRINT_TAB = $049F

PRINT_TAB_1 = $04A6

ST_CLS = $04B5

;; Prints the string variable at HL, stopping at a zero byte or at the end of its 16 bytes.
;; In: HL = the string's buffer
PRINT_STRVAR = $04B9

ST_GOSUB = $04C4

ST_GOSUB_1 = $04CA

ST_RETURN = $04E6

ST_ON = $04FE

ST_ON_1 = $050B

ON_GOTO = $050F

ON_GOTO_1 = $0513

ON_GOSUB = $0517

;; Moves to the Nth line number in the list of an ON statement and evaluates it.
;; In: L = N, DE = the list
;; Out: HL = the line number
ON_SELECT = $0526

;; Skips one item of the list; at the statement's end ON goes on to the next statement.
ON_SKIP_ITEM = $0529

;; Evaluates the selected line number, then skips the rest of the statement.
ON_SELECT_LINE = $0539

;; Moves DE to the colon or carriage return that ends the statement.
;; Out: DE = the colon or carriage return, A = it
SKIP_STATEMENT = $053C

ST_FOR = $0546

ST_FOR_1 = $0552

FOR_TO = $0555

FOR_STEP = $0560

FOR_NO_STEP = $0565

FOR_NO_STEP_1 = $0568

FOR_NO_STEP_2 = $0580

FOR_NO_STEP_3 = $059E

ST_NEXT = $05A3

ST_NEXT_1 = $05AA

ST_NEXT_2 = $05C0

ST_NEXT_3 = $05E0

ST_NEXT_4 = $05E6

ST_NEXT_5 = $05F2

;; Handles REM and DATA by going on to the next line.
ST_REM = $05F6

;; Handles IF: when the condition is zero, skips to the next line.
ST_IF = $05FB

ST_IF_1 = $05FE

;; Continues a true IF by looking for THEN in TABLE8.
IF_TRUE = $060B

;; Handles THEN: a line number after it works as GOTO, otherwise the statement after it runs.
IF_THEN = $0611

IF_NO_THEN = $0617

;; Recovers from bad input: restores the stack and current line saved by INPUT, then asks
;; again.
INPERR = $061A

;; Handles INPUT; after INPUT # the values come from tape.
ST_INPUT = $0623

;; Reads INPUT from the keyboard: prints any quoted prompt, then reads a line after a
;; question mark.
INPUT_KEYBOARD = $0630

ST_INPUT_2 = $0639

ST_INPUT_3 = $064E

;; Stores the value at DE in the variable at HL: a number by evaluating it, a string by
;; copying it into the 16-byte buffer.
;; In: HL = the variable, zero = numeric, DE = the value
STORE_VALUE = $0654

;; Copies unquoted text up to a comma, quote or carriage return.
STORE_STR_COPY = $0658

;; Fills the rest of the string's 16-byte buffer with zero bytes.
STORE_STR_PAD = $066F

;; Steps past the opening quote of a quoted string.
STORE_STR_QUOTE = $0678

;; Copies quoted text up to the closing quote or a carriage return.
STORE_STR_QCOPY = $0679

;; Skips text that did not fit, up to a comma or carriage return.
STORE_STR_SKIP = $068A

;; Tests for a variable at DE, including the strings A$ and B$.
;; Out: HL = its address, zero = numeric (clear for a string), carry = no variable
TSTV_STR = $0694

;; Gives the buffer of A$ or B$, WHAT? for any other string name.
TSTV_STR_NAME = $06A3

;; Handles a statement with no keyword as LET; an empty statement does nothing.
IMPLIED_LET = $06B3

;; Handles LET: assigns a number, or a string to A$ or B$.
ST_LET = $06B8

ST_LET_1 = $06C5

;; Restores the current line saved by INPUT, then reports WHAT?.
INPUT_BAD_VAR = $06C6

ST_LET_3 = $06CA

;; Handles RESTORE: makes the next READ start from the first DATA statement.
ST_RESTORE = $06CD

;; Assigns the values in the input buffer at $40AC to the variables listed at DE.
INPUT_VARS = $06D4

ST_RESTORE_2 = $06DD

;; Handles READ: assigns the next DATA items to the listed variables.
ST_READ = $06F9

ST_READ_1 = $0712

;; Where STORE_VALUE returns to, with the READ line above it on the stack; the debugger finds that line by it.
READ_STORED = $0722

ST_READ_2 = $0731

ST_READ_3 = $0736

;; Ends INPUT at the last variable: restores the current line and finishes the statement.
INPUT_DONE = $073B

ST_READ_5 = $0740

;; Reports WHAT? when the input holds fewer values than INPUT has variables.
INPUT_MISSING = $0741

ST_READ_7 = $0742

;; Reports HOW? when no DATA statement is left to read.
READ_NO_DATA = $0745

;; The DATA table's match: a DATA statement found.
;; Out: carry = clear
DATA_FOUND = $0749

;; Skips the rest of a line that does not start with DATA, then searches on.
DATA_SKIP_LINE = $074B

;; Searches from the line at DE for a line starting with DATA.
;; Out: DE = past the word DATA, carry = the program ended first
FIND_DATA = $0751

;; Finishes EXPR: applies a relational operator if one follows, pushing 1 or 0.
EXPR_RELOP = $075D

;; Handles > and >=, leaving 1 when true and 0 when false.
REL_GREATER = $0763

;; Handles > alone: true when the left value is the larger.
REL_GT = $076C

;; Handles <, <= and <>, leaving 1 when true and 0 when false.
REL_LESS = $0773

;; Handles < without =: <> is not equal, otherwise less than.
REL_LT_OR_NE = $0782

;; Handles =, leaving 1 when the values are equal and 0 otherwise.
REL_EQUAL = $078B

;; Handles < alone: true when the left value is the smaller.
REL_LT = $0791

;; Returns from EXPR when no relational operator follows, leaving the value as it is.
REL_NONE = $0797

;; Evaluates the right side and compares it with the left, popping both from the FP stack.
;; Out: HL = 0 (on the Model III, L), zero = equal, carry = the left value is less
REL_COMPARE = $0799

;; Returns 1, true: in HL, or on the Model III in L.
REL_TRUE = $07A3

;; Looks for a relational operator in TABLE7.
REL_LOOKUP = $07A7

;; Jumps to EXEC to look the word at DE up in the table at HL.
EXEC_JUMP = $07AA

;; Evaluates a sum or difference of terms at DE, with an optional leading sign, onto the FP
;; stack.
EXPR2 = $07AD

;; Steps past a leading plus sign.
XP21 = $07B8

;; Evaluates the first term.
XP22 = $07BB

;; Adds the next term while a plus sign follows.
XP23 = $07BE

;; Checks for a minus sign; anything else ends the sum.
XP25 = $07C9

;; Evaluates a term and subtracts it from the value so far.
XP26 = $07CC

;; Evaluates a product or quotient of factors at DE onto the FP stack.
EXPR3 = $07D4

;; Multiplies by the next factor while an asterisk follows.
XP31 = $07D7

;; Divides by the next factor after a slash; anything else ends the product.
XP34 = $07E2

;; Evaluates a factor at DE, first looking for a function name in TABLE3.
EXPR4 = $07ED

;; Evaluates a factor that is not a function: a variable, a constant, or an expression in
;; parentheses.
NOT_FUNCTION = $07F2

;; Reads a numeric constant; when there is none, falls into PARN.
XP41 = $07F8

;; Evaluates an expression in parentheses at DE, WHAT? when a parenthesis is missing.
PARN = $07FC

;; Returns to the caller.
XP42 = $0803

;; Jumps to QWHAT.
XP43 = $0804

;; Evaluates the expression at DE as an integer.
;; Out: HL = the integer
EXPR_INT = $0807

;; Pops the value on the FP stack as an integer.
;; Out: HL = the integer
EXPR_INT_CONV = $0808

;; Evaluates the expression at DE as an integer, HOW? when it is negative.
;; Out: HL = the integer
EXPR_UINT = $080B

;; Evaluates an expression in parentheses at DE as an integer.
;; Out: HL = the integer
PARN_INT = $0814

;; Handles ABS(): clears the sign of the value on the FP stack.
FN_ABS = $0819

;; Handles MEM: pushes the number of bytes free between the program and the top of memory.
FN_MEM = $0821

;; Handles INT(): replaces the value with its integer part, rounded down.
FN_INT = $082F

FN_INT_1 = $0835

;; Handles RESET(x,y): turns that graphics block off.
ST_RESET = $0838

;; Handles SET(x,y): turns that graphics block on.
ST_SET = $083C

;; Handles POINT(x,y): pushes 1 when that graphics block is on, otherwise 0.
FN_POINT = $0840

;; Parses (x,y), finds that graphics block on the screen, and sets, resets or tests it.
;; In: A = 1 for SET, $80 for RESET, 0 for POINT
GRAPHICS = $0842

FN_POINT_2 = $0858

FN_POINT_3 = $0860

FN_POINT_4 = $0878

FN_POINT_5 = $088B

FN_POINT_6 = $0899

;; Pushes 1 when the block's bit is set, otherwise 0.
POINT_RESULT = $089B

FN_POINT_8 = $08A2

;; Sets the block's bit on the screen and ends the statement.
SET_BLOCK = $08A5

;; Parses a variable and an equals sign at DE, then evaluates and stores the expression.
;; Out: HL = the variable's address
SETVAL = $08A8

;; Evaluates the expression at DE and stores it in the variable at HL.
;; In: HL = the variable
SETVAL_EXPR = $08AE

;; Ends a statement at a colon or carriage return by running the next statement or line;
;; otherwise returns.
FIN = $08B3

;; Checks for a carriage return, going on to the next line.
FI1 = $08BA

;; Returns when the statement does not end here.
FI2 = $08C1

;; Reads an optional line number, then requires the end of the line.
;; Out: HL = the number, or 0
LINENUM_ENDCHK = $08C2

;; Requires a carriage return as the next nonblank character at DE, WHAT? otherwise.
ENDCHK = $08C5

;; Reports WHAT?, saving DE for the error line display.
QWHAT = $08C9

QWHAT_1 = $08CA

;; Prints the message at DE and, while a program runs, the line it stopped at; then RSTART.
ERROR = $08CD

ERROR_1 = $08F1

;; Reports SORRY (out of memory), saving DE for the error line display.
QSORRY = $08F4

ERROR_3 = $08F5

;; Reads a line from the keyboard into the buffer at DE, with backspace, line delete and BREAK.
GETLN = $08FA

;; Prints the prompt character in A, then reads a line into the buffer at $40AC.
;; In: A = the prompt
;; Out: DE = past the carriage return
GETLN_PROMPT = $08FC

;; Waits for a key and handles ENTER, backspace and BREAK; other control keys are ignored.
GETLN_KEY = $0900

;; Stores the character, returning at a carriage return; a full buffer drops the last one.
GETLN_STORE = $0915

;; Removes the last character, or starts over when the buffer is empty.
GETLN_BACK = $0922

;; Searches the program from its start for line HL.
;; In: HL = the line number
;; Out: DE = that line or the next higher one, zero = found, carry = past the end
FNDLN = $092A

;; Searches from the line at DE for line HL; returns to READY when DE is below the program.
;; In: HL = the line number, DE = a line
;; Out: DE = that line or the next higher one, zero = found, carry = past the end
FNDLP = $092D

;; Skips past the line at DE, then searches on for line HL.
FNDNXT = $0945

;; Steps DE, then skips to the end of the line and searches on.
FL2 = $0946

;; Skips to the end of the line at DE, then searches on from the next line.
FNDSKP = $0947

;; Prints the string at DE through its carriage return.
PRTSTG = $094F

;; Prints the string at DE up to the character in A, or through a carriage return.
;; In: A = the end character, DE = the string
;; Out: DE = past the last character read, A = it
PRTSTG_TERM = $0950

;; Prints one character per pass.
PS1 = $0951

;; Prints a quoted string at DE; returns past the two-byte jump after the call when there is
;; one, or to that jump when there is not.
QTSTG = $095B

;; Returns when no quote follows.
QTSTG_NONE = $096C

;; Prints the signed integer in HL as a decimal number.
;; In: HL = the number
PRTNUM = $096D

;; Prints and pops the number on the FP stack, in fixed or E notation, after a sign or space
;; and before a space.
FP_PRINT = $0970

;; Picks a minus sign or a space for the sign.
FP_PRINT_SIGN = $0983

;; Prints the sign character, clears the sign and starts the power of ten at -1.
FP_PRINT_SIGN_OUT = $098D

;; Multiplies by ten, lowering the power, while the value is below the constant at $0EB9.
FP_PRINT_UP = $0994

;; Divides by ten, raising the power, until the value is below the constant at $0EB5.
FP_PRINT_DOWN = $09A4

;; Shifts the mantissa right by the binary exponent to make it a whole number.
FP_PRINT_ALIGN = $09B4

;; Shifts the mantissa one bit per pass.
FP_PRINT_SHIFT = $09B9

;; Converts the mantissa to seven decimal digits in the buffer at IX.
FP_PRINT_DIGITS = $09C6

;; Produces one digit per pass by multiplying by ten.
FP_PRINT_DIGIT = $09CE

;; Rounds the digits at the last one, carrying upward and noting the nonzero digits in C.
FP_PRINT_ROUND = $09E2

;; Stores the rounded digit.
FP_ROUND_STORE = $09EF

;; Moves on to the next digit up; a carry out of the top raises the power.
FP_ROUND_NEXT = $09F6

;; Prints in fixed notation when the power of ten fits in six digits, otherwise in E
;; notation.
FP_PRINT_FORMAT = $0A03

;; Prints the digits with one before the point, then E and the exponent's sign.
FP_PRINT_EXP = $0A13

;; Prints a plus sign for a positive exponent.
FP_PRINT_EXP_PLUS = $0A2B

;; Splits the exponent into its tens and units.
FP_PRINT_EXP_VAL = $0A2D

;; Counts the tens, one per pass.
FP_PRINT_EXP_TENS = $0A2F

;; Prints the exponent's two digits.
FP_PRINT_EXP_DIG = $0A38

;; Prints a space, pops the number and restores the registers.
FP_PRINT_DONE = $0A41

;; Prints the digits at HL with a decimal point after B of them, up to the last nonzero one;
;; pads with zeros up to the point.
;; In: HL = the digits, B = digits before the point, C = a bit per digit left
PRINT_DIGITS = $0A4D

;; Prints the decimal point when B reaches zero.
PRINT_DIGITS_LOOP = $0A4E

;; Prints one digit, continuing while digits are left in C.
PRINT_DIGIT_ONE = $0A54

;; Prints the program line at DE: its number, then its text through the carriage return.
;; In: DE = the line
;; Out: DE = past the line
PRTLN = $0A63

;; Copies the bytes from DE up to HL to BC, ascending.
;; In: DE = the source, HL = the source's end, BC = the destination
MVUP = $0A6F

;; Copies bytes downward, decrementing DE and HL, until DE reaches BC.
;; In: DE = the source's end, HL = the destination's end, BC = the source's start
MVDOWN = $0A77

;; Copies one byte downward.
MD1 = $0A7E

;; Restores the FOR loop state saved by PUSHA from the stack.
POPA = $0A84

;; Returns to the caller with its return address back on the stack.
PP1 = $0A9D

;; Saves the FOR loop state on the stack, SORRY if the stack would drop below $4180.
PUSHA = $0A9F

;; Pushes the loop variable's address, then returns.
PU1 = $0AC8

;; Continues OUTC: while the motor runs, adds the character to the tape line buffer and
;; writes the line at a carriage return; otherwise shows it.
OUTC_TAPE = $0ACB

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

;; Each keyboard row's first code less one, for rows 0-6.
KEY_ROW_CODES = $0BAC

;; Row 6's codes: ENTER, CLEAR, BREAK, the up, down, left and right arrows, and SPACE.
KEY_SPECIAL_CODES = $0BB3

;; Tells a line that starts with DATA from one that does not.
DATA_TABLE = $0BBB

;; Pushes the 4-byte variable at HL onto the FP stack, unpacking its sign into a fifth byte.
;; In: HL = the variable
FP_PUSH_VAR = $0BC3

;; Pops the variable's address from the stack and stores the FP value there.
FP_STORE_PUSHED = $0BE8

;; Pops the top of the FP stack into the 4-byte variable at HL, packing the sign.
;; In: HL = the variable
FP_POP_VAR = $0BE9

;; Pops the top of the FP stack as an integer rounded down, HOW? when it needs over 15 bits.
;; Out: HL = the integer
FP_TO_INT = $0C0B

;; Handles a value below one: integer part zero, with a fraction.
FP_TO_INT_FRAC = $0C2C

;; Loads the mantissa to shift its integer part into DE.
FP_TO_INT_SHIFT = $0C30

;; Shifts one bit into DE per pass.
FP_TO_INT_LOOP = $0C3A

;; Applies the sign; a negative value with a fraction is rounded down.
FP_TO_INT_SIGN = $0C46

;; Negates the integer.
FP_TO_INT_NEG = $0C4F

;; Returns the integer in HL.
FP_TO_INT_DONE = $0C52

;; Pushes 10 onto the FP stack.
FP_PUSH_TEN = $0C56

;; Pushes the signed integer in HL onto the FP stack.
;; In: HL = the integer
FP_PUSH_INT = $0C59

;; Makes DE positive.
;; Out: DE = its magnitude, carry = it was negative
ABS_DE = $0C75

;; Negates DE and sets carry.
NEG_DE = $0C78

;; Multiplies the top of the FP stack by ten.
FP_MUL10 = $0C84

;; Replaces the top two FP stack entries with their product.
FP_MUL = $0C87

;; Divides the top of the FP stack by ten.
FP_DIV10 = $0C95

;; Replaces the top two FP stack entries with the second divided by the top, HOW? when the
;; top is zero.
FP_DIV = $0C98

;; Goes on to store the result.
FP_STORE_JR = $0CA4

;; Compares the top of the FP stack with the 4-byte constant at HL, leaving the stack as
;; it was.
;; Out: zero = equal, carry = the value is less
FP_CMP_CONST = $0CA6

;; Compares the second FP stack entry with the top and pops both.
;; Out: zero = equal, carry = the second is less
FP_COMPARE = $0CB1

;; Drops entries from the FP stack, then sets the flags from the comparison.
FP_CMP_DROP = $0CB7

;; Replaces the top two FP stack entries with the second minus the top.
FP_SUB = $0CBF

;; Checks the top for zero before subtracting.
FP_SUB_CHECK = $0CC9

;; Drops the top, leaving the second, when Z; otherwise flips the top's sign and adds.
FP_SUB_NEGATE = $0CCA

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
TAPE_LEADER = $0F4E

;; Writes one data byte per pass.
TAPE_WRITE_LOOP = $0F6F

;; Waits for a clock pulse on the tape, then samples the data bit and shifts it into A.
;; In: A = the bits so far
;; Out: A = shifted left, with the new bit in bit 0
CASSETTE_READ_BIT = $0F81

CASSETTE_READ_BIT_1 = $0F83

CASSETTE_READ_BIT_2 = $0F8A

CASSETTE_READ_BIT_3 = $0F91

;; Reads a byte from the tape into A.
CASSETTE_READ = $0FA1

CASSETTE_READ_1 = $0FA3

;; Writes the byte in A to the tape, adding it to the checksum in C.
CASSETTE_WRITE = $0FA9

CASSETTE_WRITE_1 = $0FAD

CASSETTE_WRITE_2 = $0FB7

;; Waits out the data pulse's time for a 0 bit.
CASSETTE_WRITE_GAP = $0FBF

CASSETTE_WRITE_4 = $0FC1

;; Writes one pulse to the tape: a short swing up, then down, then a pause.
CASSETTE_WRITE_BIT = $0FC5

CASSETTE_WRITE_BIT_1 = $0FCD

CASSETTE_WRITE_BIT_2 = $0FD7

CASSETTE_WRITE_BIT_3 = $0FE1

;; Turns the cassette motor off.
CASSETTE_OFF = $0FE4

;; Turns the cassette motor on.
CASSETTE_ON = $0FE9

;; Rewrites port $FF unchanged, which clears the cassette input latch.
;; Out: zero = the motor is off
PORT_FF_REFRESH = $0FF0

;; Clears port $FF's bits not in H and sets those in L, keeping a copy at PORT_FF_IMAGE.
SET_PORT_FF = $0FF3

KEYBOARD_ROW0 = $3801

KEYBOARD_ALL = $387F

KEYBOARD_ROW7 = $3880

VIDEO = $3C00

BLINKSTAR = $3C01

CURSOR = $4068

MEMTOP = $406A

TXTUNF = $406C

LOPLMT = $406E

PORT_FF_IMAGE = $4090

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

