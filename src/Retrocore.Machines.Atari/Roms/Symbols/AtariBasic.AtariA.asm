; rom: $A000-$BFFF sha256=0ace07d4ed099d700d63b3220a7f6bcfc5e2627975b2b0bb3157796bb12852da
; data: $A4AF-$A87E
; data: $AA00-$AADF
; data: $AC3F-$AC83
; data: $B0A8-$B0AD
; data: $B480-$B482
; data: $B7B6-$B7BD
; data: $B9AE-$B9B6
; data: $BA73-$BA75
; data: $BA80-$BA88
; data: $BBCE-$BBD0
; data: $BD0E-$BD0F
; data: $BD67-$BD6D
; data: $BDA4-$BDA4
; data: $BE41-$BE76
; data: $BF93-$BFF8
; data: $BFFA-$BFFF
; equate: PRECEDENCE_BASE
; location: APPMHI, ATACHR, AUDC1, AUDCTL
; location: AUDF1, BRKKEY, CIX, COLCRS
; location: COLOR0, DEGFLG, DIGRT, DOSVEC
; location: DSPFLG, ESIGN, FCHRFLG, FR0
; location: FR1, ICAX1, ICAX1Z, ICAX2
; location: ICAX2Z, ICAX3, ICAX4, ICAX5
; location: ICBAH, ICBAL, ICBLH, ICBLL
; location: ICCOM, ICPTH, ICPTL, ICSTA
; location: INBUFF, LBUFF, MEMLO, MEMTOP
; location: PADDL0, RANDOM, ROWCRS, SKCTL
; location: WARMST, ZTEMP1, ZTEMP3, ZTEMP4
;; The names of the Atari BASIC, $A000-$BFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../OsEquates.asm"

;; DEGFLG for radians, as RAD and the cold start set it
DEGFLG_RADIANS = 0

;; DEGFLG for degrees: the offset of the degree constants after the radian ones
DEGFLG_DEGREES = 6

;; ( after an array variable in DIM or COM, which lists as nothing
OP_DIM_ARRAY_PAREN = 57

;; ( after a string variable in DIM or COM
OP_DIM_STRING_PAREN = 59

;; READ_FLAG: READ is reading DATA
READ_FROM_DATA = 64

;; the token output buffer, 256 bytes at MEMLO; the expression stacks while running
LOMEM = $80

;; the variable name table (2 bytes)
VNTP = $82

;; the end of the variable name table, its dummy zero byte (2 bytes)
VNTD = $84

;; the variable value table, eight bytes for each variable (2 bytes)
VVTP = $86

;; the statement table: the program's lines, then the immediate line (2 bytes)
STMTAB = $88

;; the line being entered or run, within the statement table (2 bytes)
STMCUR = $8A

;; the string and array area (2 bytes)
STARP = $8C

;; the run-time stack of GOSUB and FOR entries (2 bytes)
RUNSTK = $8E

;; the end of the run-time stack and of BASIC's memory; Atari's MEMTOP (2 bytes)
BASIC_MEMTOP = $90

;; nonzero while a string's following byte is replaced by an EOL, to restore it
EOL_PATCHED = $92

;; the characters this PRINT has written, for its commas' tab stops
PRINT_COLUMN = $94

;; the index in the token output buffer of the next token to write
TOKEN_INDEX = $94

;; the name table entry being searched or printed (2 bytes)
NAME_POINTER = $95

;; POKE's address (2 bytes)
POKE_ADDRESS = $95

;; The space the memory mover has just opened, which was where the table it grew began (2 bytes).
NEW_SPACE = $97

;; the byte that EOL_PATCHED's EOL replaced
PATCHED_CHARACTER = $97

;; an array's 2nd subscript, a substring's last index or DIM's 2nd size (2 bytes)
SECOND_INDEX = $97

;; where that byte is, from the string's start
PATCHED_INDEX = $98

;; the memory mover's source (2 bytes)
MOVE_FROM = $99

;; the memory mover's destination (2 bytes)
MOVE_TO = $9B

;; the syntax checker's place in the syntax tables (2 bytes)
SYNTAX_POINTER = $9D

;; the variable value table's entry of the variable being read or written (2 bytes)
VARIABLE_ENTRY = $9D

;; the furthest index in the input line that the syntax checker reached
ERROR_INDEX = $9F

;; while running: the length of the line at STMCUR, the offset of the next line
LINE_LENGTH = $9F

;; the line number being entered, or searched for (2 bytes)
LINE_NUMBER = $A0

;; the length of the memory the mover moves, or of a string being assigned (2 bytes)
MOVE_LENGTH = $A2

;; how many bytes the memory mover opens or closes (2 bytes)
SPACE_SIZE = $A4

;; The line editor's flags for the line: bit 7 set for an immediate line, without a line number, and bit 6 set
;; when the syntax checker found an error, so that the line is stored with the error token.
EDIT_FLAGS = $A6

;; READ_FROM_DATA set while READ takes its values from DATA, clear while INPUT does
READ_FLAG = $A6

;; The offset in the line of the next statement: while running, of the statement after the one being run; while
;; tokenizing, of the byte that will hold that offset.
NEXT_STATEMENT = $A7

;; the index in the input line of the line's first statement, after its number
STATEMENT_START = $A8

;; while running: the offset in the line at STMCUR of the next token to read
TOKEN_OFFSET = $A8

;; the operator stack's top, from LOMEM+$FF down
OPERATOR_INDEX = $A9

;; the syntax checker's stack's top entry, from SYNTAX_STACK, four bytes each
SYNTAX_STACK_INDEX = $A9

;; the argument stack's top entry, from LOMEM up, eight bytes each
ARGUMENT_INDEX = $AA

;; the offset of a name in each entry of the name table being searched or listed
NAME_OFFSET = $AA

;; the operator just read from the expression, before it goes on the stack
OPERATOR_TOKEN = $AB

;; the index in the token output buffer of a string constant's length byte
STRING_LENGTH_INDEX = $AB

;; that operator's precedence when it comes to the stack, from the high nibble
INCOMING_PRECEDENCE = $AC

;; the index in the input line of the name or number being tokenized
NAME_START = $AC

;; the last line LIST lists (2 bytes)
LIST_LAST_LINE = $AD

;; VNTD at the start of the line, to take its new variables out again (2 bytes)
SAVED_VNTD = $AD

;; The entry number of the name that a name table search matched (the statement's token, an operator's less $10 or
;; a variable's number), or the entry the lister looks for.
ENTRY_NUMBER = $AF

;; the lister's index into a name, or the characters of a string constant left
LIST_COUNT = $AF

;; the argument stack's index before an assignment's target array element
SAVED_ARGUMENT = $AF

;; PRINT's next tab stop, a multiple of PTABW
TAB_STOP = $AF

;; the commas counted in an array's subscripts or a function's arguments
COMMA_COUNT = $B0

;; the operator token that matched the input, compared with what the syntax wants
OPERATOR_FOUND = $B0

;; The assignment's flags: bit 7 set when the expression's last array element or substring is the target of an
;; assignment, and bit 6 set for DIM. The substring routine sets bit 0 when a substring has its last index, which
;; string assignment shifts to bit 1.
ASSIGN_FLAGS = $B1

;; how many variables the line being tokenized added to the tables
NEW_VARIABLES = $B1

;; the index in the input line after the operator that matched
OPERATOR_END = $B2

;; the offset in its line of the statement a popped run-time stack entry came from
RETURN_OFFSET = $B2

;; ON's count of line numbers left to skip
ON_COUNT = $B3

;; the input line's index where the operator table was last searched
OPERATOR_SEARCHED = $B3

;; the offset just after the current statement's token, for a run-time stack entry
STATEMENT_OFFSET = $B3

;; the IOCB INPUT and the line editor read: 0, INPUT's #, or 7 for ENTER
INPUT_IOCB = $B4

;; the IOCB PRINT and LIST write: 0, PRINT's #, or 7 for LPRINT and LIST to a file
OUTPUT_IOCB = $B5

;; the next DATA element READ reads, counted in its line
DATA_ELEMENT = $B6

;; the line READ reads DATA from, 0 for the program's first (2 bytes)
DATA_LINE = $B7

;; the error being reported, or 0
ERROR_NUMBER = $B9

;; the line where the program stopped, by STOP, END, BREAK or an error (2 bytes)
STOPLN = $BA

;; TRAP's line, where an error goes; the high byte has bit 7 set when no TRAP is set, which BASIC makes $80 once
;; the trap is taken (2 bytes).
TRAP_LINE = $BC

;; STMCUR before a line search, to go back to after it fails (2 bytes)
STMCUR_SAVE = $BE

;; the CIO command for the next call
IO_COMMAND = $C0

;; the IOCB being used, 0-7
IOCB_NUMBER = $C1

;; the prompt INPUT prints, "?"; $5D while the line editor reads a line
PROMPT = $C2

;; the number of the error that TRAP caught, for PEEK(195)
ERRSAV = $C3

;; the run-time stack's entry being pushed or popped (2 bytes)
RUNSTACK_ENTRY = $C4

;; a count: USR's arguments left to push, or a value's bytes left to copy
LOOP_COUNT = $C6

;; the variable token whose FOR entry NEXT and FOR look for on the run-time stack
FOR_VARIABLE = $C7

;; the colour COLOR set, which PLOT and DRAWTO draw with
PLOT_COLOR = $C8

;; the width of PRINT's tab stops for commas, 10 from the cold start
PTABW = $C9

;; nonzero while LOAD reads a program, so that SYSTEM RESET or BREAK starts cold
LOAD_FLAG = $CA

;; the value's type and state, the VALUE_ bits
VALUE_TYPE = $D2

;; the variable number the value came from
VALUE_NUMBER = $D3

;; the reference manual's name for DEGFLG, which DEG and RAD set
RADFLG = $FB

;; The syntax checker's stack, 64 entries of four bytes, $0480-$057F: each holds the input line's index, the token
;; output buffer's index, which an alternative starts again from, and the caller's place in the syntax tables (2 bytes),
;; to go back to when the rule ends, whether it matched or not. The index wraps to 0
;; when it overflows, and the line is too long.
SYNTAX_STACK = $0480

;; an entry's index in the input line
SYNTAX_STACK_INPUT = $0480

;; an entry's index in the token output buffer
SYNTAX_STACK_OUTPUT = $0481

;; an entry's caller's place in the syntax tables, less 1 (2 bytes)
SYNTAX_STACK_RULE = $0482

;; Where SAVE writes and LOAD reads the program's header in LBUFF: LOMEM to STARP less LOMEM, 14 bytes. The code
;; reaches it indexed by the pointer's own address, as SAVE_HEADER-LOMEM,X.
SAVE_HEADER = $0580

;; the one character CHR$ returns, two thirds of the way into LBUFF
CHR_BUFFER = $05C0

;; Starts BASIC, the cartridge's start address, where the OS comes after power-up and after SYSTEM RESET.
;;
;; SYSTEM RESET keeps the program and comes to the warm start. Power-up, or a SYSTEM RESET while LOAD was reading a
;; program (which leaves the tables half loaded), starts cold, as NEW.
;; In: LOAD_FLAG = nonzero while a LOAD was reading, WARMST = 0 on power-up
;; See: <COLD_START>, <WARM_START>
CARTRIDGE_START = $A000

;; Starts BASIC cold: resets the 6502 stack, then empties the program as <STATEMENT_NEW> does.
COLD_START = $A008

;; NEW: erases the program in memory, and its variables, and gives READY.
;;
;; LOMEM is set from the OS's MEMLO again, then every table is emptied 256 bytes above it, past the token output
;; buffer: the variable name table holds only its dummy zero byte, and the statement table only the empty immediate
;; line, line IMMEDIATE_LINE with no statements. PRINT's tab width goes back to 10. The warm start follows, which
;; clears the run state and closes every file.
;; Errors: 2 (memory insufficient), if MEMLO leaves no room for the tables
;; See: <WARM_START>
STATEMENT_NEW = $A00C

STATEMENT_NEW_LOOP = $A020

;; Starts BASIC warm, keeping the program: clears the run state, closes every file and gives READY.
;;
;; The run state is READ's place, the error, STOPLN, DEG, TRAP and BREAK (<RESET_RUN_STATE>, which closes the files
;; itself too, so they are closed twice).
;; Entry:
;;   WARM_START_CLOSE = silences the sound and closes IOCBs 1-7, then READY: the end of a program
;;   WARM_START_SCREEN = INPUT and PRINT go back to IOCB 0, a string's EOL is restored, then READY
;;   WARM_START_READY = prints READY, then edits: the end of an immediate line
;; See: <EDIT_LINE>
WARM_START = $A04D

WARM_START_CLOSE = $A050

WARM_START_SCREEN = $A053

WARM_START_READY = $A05D

;; The line editor: reads a line from the editor or ENTER's file, tokenizes it, and stores, deletes or runs it.
;;
;; A line with a number goes into the statement table in number order, replacing the line with that number; a number
;; alone deletes it. A line without one is the immediate line, which replaces the last one, after the program's lines,
;; and runs at once. A blank line, or one read after BREAK was pressed, is ignored. A line number of 32768 or more
;; makes the line immediate, read again from its start.
;;
;; Each statement is tokenized into the token output buffer at LOMEM: the offset of the next statement, the token
;; its name matched in the statement name table, then the tokens its rule writes, checked by <CHECK_SYNTAX>. When a
;; statement fails, the character where the checker got furthest is shown in inverse video (an inverse space when it
;; was the end of the line), and the line is stored as one TOKEN_ERROR statement holding the text as typed, listed
;; at once, so that it can be edited; the variables that the line added are taken out of the tables again.
;;
;; The line is stored by opening or closing space at the place of the old line, through the memory mover, and copying
;; the tokens there. The editor never returns; it comes back here for each line, with a fresh 6502 stack, and starts
;; cold if a LOAD was cut short by an error.
;; In: INPUT_IOCB = the IOCB to read, LOAD_FLAG = nonzero after a LOAD was cut short
;; Errors: 2 (memory insufficient), 3 (value error) for a negative line number, 4 (too many variables), 14 (line
;;   too long)
;; Entry:
;;   EDIT_LINE_STATEMENT = the next statement, with CIX at its first character
;;   EDIT_LINE_COPY_NEXT = copies the line from CIX as typed to its end, ending the line
;; See: <READ_LINE_NUMBER>, <CHECK_SYNTAX>, <WRITE_TOKEN>, <SYNTAX_END_STATEMENT>, <SYNTAX_REST_OF_LINE>
EDIT_LINE = $A060

EDIT_LINE_TEXT = $A09D

EDIT_LINE_STATEMENT = $A0B1

EDIT_LINE_MARK_ERROR = $A0E1

EDIT_LINE_COPY = $A0F8

EDIT_LINE_COPY_NEXT = $A0FB

EDIT_LINE_STATEMENT_END = $A108

EDIT_LINE_RESIZE = $A127

EDIT_LINE_SHRINK = $A141

EDIT_LINE_STORE = $A14C

EDIT_LINE_STORE_LOOP = $A14E

EDIT_LINE_LIST_NUMBERED = $A17E

EDIT_LINE_NEXT = $A181

EDIT_LINE_STORED = $A184

EDIT_LINE_DELETE = $A189

;; Reads the line number at the start of the line and writes it as the line's first two tokens.
;;
;; A line without a number is the immediate line, numbered IMMEDIATE_LINE; so is one whose number is 32768 or more,
;; which is then read again from its start.
;; In: INBUFF = the line, CIX = its first character after any spaces
;; Out: LINE_NUMBER = the line number, FR0+1 = A = its high byte, CIX = after the number, or 0 for the immediate line
;; Errors: 3 (value error), for a negative number or one of 65536 or more
;; Uses: A, X, Y, FR0, TOKEN_INDEX
READ_LINE_NUMBER = $A19F

READ_LINE_NUMBER_IMMEDIATE = $A1A4

READ_LINE_NUMBER_INTEGER = $A1AC

READ_LINE_NUMBER_STORE = $A1B5

;; Checks a statement against its rule in the syntax tables, writing its tokens.
;;
;; The checker walks the rule's codes (see the SYNTAX_ codes): it matches tokens in the input, calls other rules and
;; syntax routines, and writes tokens to the token output buffer as it goes. Each rule it calls, by SYNTAX_CALL, a
;; relative code or an expression code, gets an entry on the syntax stack holding the input's and output's indexes
;; at the rule's start and the place in the caller to come back to. A rule ends, matched, at the first SYNTAX_OR or
;; SYNTAX_RETURN it reaches. A code that fails skips the rule's codes to the next SYNTAX_OR, which starts the next
;; alternative from the rule's start again (ERROR_INDEX keeping the furthest place the input reached), or to its
;; SYNTAX_RETURN, which fails the rule and so the code that called it, in the caller.
;;
;; A relative code from $80 calls the rule at its own address plus the code less SYNTAX_BIAS. Codes $05-$0C ($05-$0D
;; in rev. A) and SYNTAX_EXPRESSION call the expression's rule, <RULE_EXPRESSION>. A syntax routine returns carry
;; clear when it matched; <SYNTAX_END_STATEMENT> and <SYNTAX_REST_OF_LINE> end the statement themselves, leaving the
;; checker by resetting the 6502 stack.
;; In: NAME_POINTER = the statement's entry in the statement name table, whose first word is its rule's address less
;;   1, CIX = the statement's first character after its name, TOKEN_INDEX = the place for its next token
;; Out: carry = clear when the statement matched, CIX = after it, TOKEN_INDEX = after its tokens
;; Errors: carry = set for a syntax error, ERROR_INDEX = the furthest index in the line reached; 14 (line too long),
;;   when the syntax stack overflows or the tokens pass 256 bytes
;; Uses: A, X, Y, SYNTAX_POINTER, SYNTAX_STACK_INDEX, SYNTAX_STACK
;; See: <READ_SYNTAX_CODE>, <WRITE_TOKEN>
CHECK_SYNTAX = $A1C3

CHECK_SYNTAX_NEXT = $A1E2

CHECK_SYNTAX_OTHER = $A1F5

CHECK_SYNTAX_RELATIVE = $A201

CHECK_SYNTAX_RELATIVE_ADD = $A20A

;; Reads the word after a SYNTAX_CALL or SYNTAX_ROUTINE code, an address less 1, and calls the rule or the routine.
;;
;; A rule's address goes on the 6502 stack for <CHECK_SYNTAX_PUSH>; a routine's address is pushed high byte first,
;; so that the RTS here enters it, and it returns to the caller of this.
;; In: carry = clear for a rule, set for a routine, SYNTAX_POINTER = the code
;; Out: SYNTAX_POINTER = the word's last byte
CHECK_SYNTAX_CALL = $A215

CHECK_SYNTAX_DONE = $A227

CHECK_SYNTAX_PUSH = $A228

CHECK_SYNTAX_TOO_LONG = $A24F

CHECK_SYNTAX_RETURN = $A252

CHECK_SYNTAX_RETURN_CALLER = $A257

CHECK_SYNTAX_RESULT = $A267

CHECK_SYNTAX_FAIL = $A26C

CHECK_SYNTAX_FAIL_CONTROL = $A27D

CHECK_SYNTAX_ALTERNATIVE = $A28B

;; Steps the syntax checker's place to the next byte of the syntax tables.
;; Out: SYNTAX_POINTER = the next byte, zero = clear
;; Keeps: A, X, Y, carry
STEP_SYNTAX_POINTER = $A29A

STEP_SYNTAX_POINTER_DONE = $A2A0

;; Steps to the syntax tables' next byte and reads it.
;; Out: A = the code, SYNTAX_POINTER = its address, X = 0, negative = set for a relative code
;; Keeps: Y, carry
;; See: <STEP_SYNTAX_POINTER>
READ_SYNTAX_CODE = $A2A1

;; Matches a syntax code from EDITOR_EXPRESSION_CODE up: a token, SYNTAX_TOKEN, SYNTAX_REPLACE or an expression.
;;
;; A token from SYNTAX_FIRST_TOKEN up is matched against the input after its spaces, and SYNTAX_TOKEN's following token
;; without skipping them, both by <MATCH_OPERATOR>; SYNTAX_REPLACE replaces the token just written with its following
;; byte. The expression codes call the expression's rule instead, dropping this routine's return.
;; In: A = the code, SYNTAX_POINTER = its address
;; Out: carry = clear when it matched, SYNTAX_POINTER = the code's last byte
CHECK_SYNTAX_CODE = $A2A9

CHECK_SYNTAX_EXPRESSION = $A2AF

CHECK_SYNTAX_REPLACE = $A2BA

CHECK_SYNTAX_REPLACE_DONE = $A2C7

;; Writes a token to the token output buffer at LOMEM.
;; In: A = the token, TOKEN_INDEX = its place
;; Out: TOKEN_INDEX = the next place, Y = the token's place
;; Errors: 14 (line too long), when the line's tokens pass 256 bytes
;; Keeps: A, X
WRITE_TOKEN = $A2C8

WRITE_TOKEN_TOO_LONG = $A2D1

;; A syntax routine that ends the statement where the input is, so that a new statement starts there: after IF's
;; THEN, when a statement follows it.
;;
;; The checker is left behind by resetting the 6502 stack; the statement's tokens are kept as written, and the next
;; statement is tokenized from CIX.
;; In: CIX = the next statement's first character, TOKEN_INDEX = the place for its first token
;; See: <EDIT_LINE>
SYNTAX_END_STATEMENT = $A2D4

;; A syntax routine that copies the rest of the line as typed, with its EOL, ending the line: REM's and DATA's text.
;;
;; The checker is left behind by resetting the 6502 stack.
;; In: CIX = the text's first character
;; See: <EDIT_LINE>
SYNTAX_REST_OF_LINE = $A2E0

;; Matches the operator, function or keyword a syntax rule wants against the line, and writes its token.
;;
;; The syntax checker comes here for a code from SYNTAX_FIRST_TOKEN up, which is the token to match, and at
;; MATCH_OPERATOR_HERE for SYNTAX_TOKEN's, whose token is in the next byte. The operator name table is searched for
;; the first name that the line starts with at CIX, so "<=" is found before "<". The search's result is kept for
;; that place in the line (OPERATOR_SEARCHED), as a rule's alternatives often try several tokens in the same place.
;; FN_ATN matches any function from FN_ATN on: those that take one number.
;; In: SYNTAX_POINTER = the code, the token wanted, INBUFF/CIX = the line
;; Out: carry = clear when it matched, CIX = past the name
;; Errors: carry = set when it doesn't match, 14 (ERR_LINE_TOO_LONG) when the token output buffer is full
;; Uses: A, X, Y, OPERATOR_SEARCHED, OPERATOR_FOUND, OPERATOR_END, NAME_POINTER, NAME_OFFSET, ENTRY_NUMBER,
;;   TOKEN_INDEX
;; Entry: MATCH_OPERATOR_HERE = without skipping spaces
;; See: <OPERATOR_NAMES>, <SEARCH_NAMES>
MATCH_OPERATOR = $A2E6

MATCH_OPERATOR_HERE = $A2E9

MATCH_OPERATOR_COMPARE = $A305

MATCH_OPERATOR_FAIL = $A317

MATCH_OPERATOR_FUNCTION = $A319

MATCH_OPERATOR_WRITE = $A31B

MATCH_OPERATOR_NONE = $A324

;; Syntax routine: reads a numeric variable or array's name, adding the variable when it is new, and writes its token.
;;
;; A name is a letter, then letters and digits; a string variable's ends with $, and an array's is followed by "(".
;; The variable name table keeps the $ or the ( as the name's last character, so A, A$ and A( are three variables.
;; For an array, CIX is left on the (, for the rule to match it. A name that starts with an operator's or a
;; function's name (NOT, AND, TO, SIN...) is not a variable when the character after that name is below "0": NOTE1
;; is a variable, and so, by that test, is TO in TO=1, but not NOT in NOT A.
;;
;; A new variable's name goes at the end of the variable name table, and its eight bytes, its type and number and
;; zeros, at the end of the variable value table; NEW_VARIABLES counts it, so that the line editor can take it out
;; again when the line has a syntax error. Its token is TOKEN_VARIABLE with its number.
;; In: INBUFF/CIX = the line
;; Out: carry = clear when a numeric variable or array is here, CIX = past its name, VALUE_TYPE = 0 or VALUE_ARRAY
;; Errors: carry = set when there isn't one, 4 (ERR_TOO_MANY_VARIABLES) for a 129th variable, 2 (ERR_MEMORY) when
;;   the tables can't grow, 14 (ERR_LINE_TOO_LONG) when the token output buffer is full
;; Uses: A, X, Y, VALUE_NUMBER, FR0, NAME_START, NAME_POINTER, NAME_OFFSET, ENTRY_NUMBER, OPERATOR_SEARCHED,
;;   OPERATOR_FOUND, OPERATOR_END, NEW_SPACE, NEW_VARIABLES, TOKEN_INDEX, SPACE_SIZE, MOVE_LENGTH, MOVE_FROM, MOVE_TO,
;;   APPMHI, VNTD..BASIC_MEMTOP+1
;; See: <SYNTAX_STRING_VARIABLE>, <SEARCH_NAMES>, <OPEN_SPACE>
SYNTAX_NUMERIC_VARIABLE = $A32A

;; Syntax routine: reads a string variable's name, adding the variable when it is new, and writes its token.
;; Inherit: <SYNTAX_NUMERIC_VARIABLE>
;; Out: carry = clear when a string variable is here, CIX = past its name and its $, VALUE_TYPE = VALUE_STRING
;; Errors: carry = set when there isn't one, 4 (ERR_TOO_MANY_VARIABLES) for a 129th variable, 2 (ERR_MEMORY) when
;;   the tables can't grow, 14 (ERR_LINE_TOO_LONG) when the token output buffer is full
SYNTAX_STRING_VARIABLE = $A32E

SYNTAX_VARIABLE = $A330

SYNTAX_VARIABLE_NAME = $A34D

SYNTAX_VARIABLE_FAIL = $A363

SYNTAX_VARIABLE_DOLLAR = $A365

SYNTAX_VARIABLE_ARRAY = $A36C

SYNTAX_VARIABLE_SEARCH = $A379

SYNTAX_VARIABLE_CHECK = $A388

SYNTAX_VARIABLE_ADD = $A394

SYNTAX_VARIABLE_COPY_NAME = $A3AB

SYNTAX_VARIABLE_CLEAR = $A3CA

SYNTAX_VARIABLE_COPY_VALUE = $A3D3

SYNTAX_VARIABLE_FOUND = $A3DB

SYNTAX_VARIABLE_TOKEN = $A3E1

SYNTAX_VARIABLE_TOO_MANY = $A3F0

;; Tells whether the line's character at CIX is a letter.
;; In: INBUFF/CIX = the line
;; Out: carry = clear for a letter, A = the character, Y = CIX
;; Keeps: X
;; Entry: TEST_LETTER_IN_A = tests the character in A
TEST_LETTER = $A3F3

TEST_LETTER_IN_A = $A3F7

TEST_LETTER_NO = $A3FE

;; Syntax routine: reads a numeric constant from the line and writes it as TOKEN_NUMBER and its six bytes.
;;
;; The number is read by AFP, so it may have a sign and an exponent; a line number after THEN or in a statement is
;; read the same way. The six bytes are written without the token output buffer's check for its end.
;; In: INBUFF/CIX = the line
;; Out: carry = clear when a number is here, CIX = past it, FR0 = it
;; Errors: carry = set when there isn't one, CIX unchanged; 14 (ERR_LINE_TOO_LONG) when the token output buffer is
;;   full
;; Uses: A, X, Y, NAME_START, TOKEN_INDEX, FRE, FRX, EEXP, NSIGN, ESIGN, FCHRFLG, DIGRT
;; See: <FloatingPoint:AFP>
SYNTAX_NUMERIC_CONSTANT = $A400

SYNTAX_NUMERIC_CONSTANT_FOUND = $A411

SYNTAX_NUMERIC_CONSTANT_COPY = $A41A

;; Syntax routine: reads a string constant from the line and writes it as TOKEN_STRING, its length and its characters.
;;
;; The string starts with a quote and ends with the next, which is left out, or at the end of the line: the closing
;; quote may be missing. A string can't hold a quote.
;; In: INBUFF/CIX = the line
;; Out: carry = clear when a string is here, CIX = past it
;; Errors: carry = set when there isn't one, 14 (ERR_LINE_TOO_LONG) when the token output buffer is full
;; Uses: A, Y, STRING_LENGTH_INDEX, TOKEN_INDEX
SYNTAX_STRING_CONSTANT = $A428

SYNTAX_STRING_CONSTANT_FOUND = $A435

SYNTAX_STRING_CONSTANT_LOOP = $A441

SYNTAX_STRING_CONSTANT_QUOTE = $A455

SYNTAX_STRING_CONSTANT_LENGTH = $A457

;; Searches a name table for a name in LBUFF at CIX.
;;
;; Each entry is NAME_OFFSET bytes (the statement name table's rule address, or none) and a name, its last character
;; with bit 7 set; the table ends where an entry's name starts with a zero byte. An entry matches when the line, from
;; CIX, starts with its whole name, with the line's bit 7 ignored: the first entry that matches is found.
;;
;; In the statement name table, a "." matches the rest of the name, so that the first statement whose name starts
;; with the letters before it is found: L. is LIST, and a "." alone is REM. In the other tables, the "." is compared
;; as $02, which only the operator name table's unused first name is.
;; In: A = the table's address, high byte, Y = its low byte, X = NAME_OFFSET, LBUFF/CIX = the name
;; Out:
;;   carry = clear when found, set when not
;;   ENTRY_NUMBER = the entry's number, from 0, or the number of entries when not found
;;   NAME_POINTER = the entry, or the end of the table
;;   X = the index in LBUFF past the name, or CIX when not found
;;   Y = the offset in the entry past its name, when found
;; Uses: A, NAME_OFFSET
;; Entry: SEARCH_NAMES_NEXT = goes on from the entry after the one found, with NAME_POINTER and Y as returned
SEARCH_NAMES = $A462

SEARCH_NAMES_ENTRY = $A468

SEARCH_NAMES_CHARACTER = $A479

SEARCH_NAMES_COMPARE = $A482

SEARCH_NAMES_STEP = $A489

SEARCH_NAMES_NEXT = $A490

SEARCH_NAMES_FOUND = $A49B

SEARCH_NAMES_END = $A49D

SEARCH_NAMES_PERIOD = $A49F

SEARCH_NAMES_SKIP = $A4A5

SEARCH_NAMES_ABBREVIATED = $A4AC

;; The statements' names and syntax rules, in the order of their tokens.
;;
;; Each entry is the address less 1 of the statement's rule in the syntax tables, then its name, the last character
;; with bit 7 set. The line editor finds a statement's name here with <SEARCH_NAMES>, where a "." abbreviates a name,
;; so the order chooses the abbreviations: L. is LIST, not LET. The lister and the error report print names from it.
;;
;; The implied LET's name is a zero byte, which ends the search: a statement without a name is the implied LET, by
;; the entry the search ends on. TOKEN_ERROR's name, "ERROR-  ", is what a line with a syntax error lists as and what
;; the error report prints; its rule address is never used.
;; See: <STATEMENT_ROUTINES>, <LIST_FIND_NAME>
STATEMENT_NAMES = $A4AF

;; The syntax tables' first rule, an expression's, which the other rules call by the code SYNTAX_EXPRESSION, as rev.
;; A has it.
;;
;; A unary operator may come before any expression, so NOT NOT A is an expression.
;; > expression = "(" expression ")" expression-rest | unary-operator expression | operand expression-rest
;; See: <CHECK_SYNTAX_CODE>
RULE_EXPRESSION = $A60D

RULE_UNARY_OPERATOR = $A618

RULE_OPERAND = $A622

RULE_EXPRESSION_REST = $A62E

RULE_BINARY_OPERATOR = $A632

RULE_NUMERIC_VARIABLE = $A64C

RULE_SUBSCRIPTS = $A651

RULE_SECOND_SUBSCRIPT = $A659

RULE_FUNCTION = $A65F

RULE_USR = $A669

RULE_NUMERIC_ARGUMENT = $A672

RULE_STRING_ARGUMENT = $A678

RULE_STRING_COMPARISON = $A67E

RULE_STRING = $A682

RULE_STRING_FUNCTION = $A68A

RULE_STRING_VARIABLE = $A68F

RULE_SUBSTRING = $A694

RULE_SUBSTRING_END = $A69C

RULE_STRING_OPERATOR = $A6A2

RULE_PUT = $A6BA

RULE_ONE_EXPRESSION = $A6BD

RULE_NO_ARGUMENTS = $A6BE

RULE_LET = $A6C0

RULE_FOR = $A6D2

RULE_STEP = $A6DE

RULE_LOCATE = $A6E2

RULE_GET = $A6E8

RULE_NEXT = $A6EA

RULE_RESTORE = $A6EF

RULE_INPUT = $A6F4

RULE_READ = $A6F5

RULE_STATEMENT_END = $A6F8

RULE_PRINT = $A6FC

RULE_LPRINT = $A700

RULE_IOCB = $A705

RULE_INPUT_VARIABLE = $A708

RULE_VARIABLE_LIST = $A710

RULE_MORE_VARIABLES = $A714

RULE_XIO = $A718

RULE_OPEN = $A71A

RULE_CLOSE = $A721

RULE_FILE = $A724

RULE_RUN = $A727

RULE_IOCB_PREFIX = $A72C

RULE_LIST = $A733

RULE_LINE_RANGE = $A73C

RULE_STATUS = $A741

RULE_IOCB_VARIABLE = $A744

RULE_NOTE = $A74A

RULE_FILESPEC = $A751

RULE_EXPRESSION_PAIR = $A755

RULE_SOUND = $A759

RULE_SETCOLOR = $A75B

RULE_TWO_EXPRESSIONS = $A75D

RULE_DIM = $A760

RULE_ON = $A763

RULE_GOTO_OR_GOSUB = $A768

RULE_EXPRESSION_LIST = $A76C

RULE_MORE_EXPRESSIONS = $A76F

RULE_STATEMENT_END_2 = $A773

RULE_DIM_ITEM = $A777

RULE_DIM_LIST = $A78C

RULE_MORE_DIM_ITEMS = $A790

RULE_IF = $A794

RULE_THEN = $A799

RULE_PRINT_LIST = $A7A0

RULE_OPTIONAL_PRINT_ITEMS = $A7A6

RULE_PRINT_ITEMS = $A7A9

RULE_PRINT_ITEM = $A7AC

RULE_MORE_PRINT_ITEMS = $A7B2

RULE_PRINT_SEPARATORS = $A7B6

RULE_MORE_PRINT_SEPARATORS = $A7B9

RULE_PRINT_SEPARATOR = $A7BC

RULE_LINE_NUMBERS = $A7C0

RULE_SECOND_LINE_NUMBER = $A7C4

RULE_REM = $A7C8

RULE_DATA = $A7CB

RULE_STRING_NUMBER_FUNCTION = $A7CE

RULE_STRING_FUNCTION_NAME = $A7D6

RULE_USR_ARGUMENTS = $A7DA

RULE_MORE_USR_ARGUMENTS = $A7DD

;; The names of the operators, from OPERATOR_NAMES_FIRST, then of the functions, in the order of their tokens.
;;
;; Each name's last character has bit 7 set, and a zero byte ends the table. <MATCH_OPERATOR> searches it for the
;; token a rule wants, and the lister prints a token's name from it. The search finds the first of two equal names,
;; so the tokens from OP_ASSIGN_NUMBER on, which `REPLACE` writes, are found only by their tokens, for the lister.
;; No rule wants the tokens $10, OP_SENTINEL, OP_ARRAY_PAREN or OP_DIM_ARRAY_PAREN. No line holds $10; the others
;; have empty names and list as nothing.
;; See: <OPERATOR_ROUTINES>, <SEARCH_NAMES>
OPERATOR_NAMES = $A7E3

;; Opens space at the start of one of the program's tables, moving it and every table above it up.
;;
;; The tables from the one whose pointer is at X up to the run-time stack move up by the space's size, and each of
;; their pointers, X's to BASIC_MEMTOP, with them; the space is left where the table began, its bytes unchanged.
;; APPMHI follows BASIC_MEMTOP, so that the OS keeps a new screen above BASIC's memory. The bytes move from the top
;; down, a page at a time, as they move up over themselves.
;; In: Y = the space's size (OPEN_SPACE), X = the address of the table's pointer, from VNTP to BASIC_MEMTOP
;; Out: NEW_SPACE = the space, the table's old start, X = 0, Y = 0
;; Uses: A, SPACE_SIZE, MOVE_LENGTH, MOVE_FROM, MOVE_TO, APPMHI, VNTP..BASIC_MEMTOP+1 (the pointers from X's)
;; Errors: ERR_MEMORY = error 2, memory insufficient, when BASIC_MEMTOP would reach MEMTOP
;; Entry: OPEN_SPACE_LONG = a size of 256 bytes or more, its high byte in A and its low byte in Y
;; See: <CLOSE_SPACE>
OPEN_SPACE = $A87F

OPEN_SPACE_LONG = $A881

OPEN_SPACE_NO_MEMORY = $A89D

OPEN_SPACE_FITS = $A8A0

OPEN_SPACE_POINTERS = $A8C6

OPEN_SPACE_PAGE = $A8E7

OPEN_SPACE_COPY = $A8EC

OPEN_SPACE_NEXT = $A8F0

OPEN_SPACE_PAGE_DONE = $A8F7

CLOSE_SPACE = $A8FB

CLOSE_SPACE_LONG = $A8FD

CLOSE_SPACE_POINTERS = $A920

;; Copies memory from the bottom up, which moves it down safely over itself.
;;
;; The length's low byte is given negated, and both addresses lowered by that negated byte (when it isn't 0), so that
;; the first part page is copied with Y counting up to 0 and each whole page after it with Y from 0.
;; In:
;;   MOVE_FROM = the source less the negated low byte
;;   MOVE_TO = the destination less the negated low byte
;;   MOVE_LENGTH = the length's low byte negated, MOVE_LENGTH+1 = its high byte
;; Out: X = 0, Y = 0
;; Uses: A, MOVE_FROM+1, MOVE_TO+1
MOVE_MEMORY_DOWN = $A947

MOVE_MEMORY_DOWN_PAGE = $A950

MOVE_MEMORY_DOWN_LOOP = $A954

MOVE_MEMORY_DOWN_NEXT = $A95B

;; Runs the program from the line at STMCUR, statement after statement and line after line.
;;
;; Before each statement BREAK is tested, and stops the program as STOP does. Each statement's routine is reached
;; through <STATEMENT_ROUTINES> by its token, with TOKEN_OFFSET at the token after it and NEXT_STATEMENT at the
;; statement after it, and returns here; a statement that goes elsewhere (GOTO, RUN, an error) changes STMCUR and
;; comes back through EXECUTE_LINE or leaves the loop. At the end of a line the next line runs, unless the next is
;; the immediate line, which ends the program as END does; at the end of the immediate line BASIC prints READY and
;; reads the next line.
;; In: STMCUR = the line
;; Entry: EXECUTE_NEXT_STATEMENT = from the statement at NEXT_STATEMENT, in the line at STMCUR, LINE_LENGTH set
;; See: <STATEMENT_ROUTINES>, <STATEMENT_STOP>, <STATEMENT_END>
EXECUTE_LINE = $A95F

EXECUTE_NEXT_STATEMENT = $A962

;; Runs a statement's routine by its token, pushing its address less 1 from <STATEMENT_ROUTINES> for an RTS.
;; In: A = the statement's token
;; Uses: A, X
EXECUTE_STATEMENT = $A97E

EXECUTE_END_OF_LINE = $A989

EXECUTE_BREAK = $A99C

EXECUTE_IMMEDIATE_DONE = $A99F

;; Finds the line with the number LINE_NUMBER in the statement table, or the line after where it would be.
;;
;; The search starts at the program's first line; the immediate line, numbered $8000, ends it. STMCUR is kept in
;; STMCUR_SAVE first, so that a statement can go back to its own line when the search fails.
;; In: LINE_NUMBER = the line's number
;; Out: STMCUR = the line, or the first line with a greater number, carry = clear when found, STMCUR_SAVE = STMCUR
;;   before the search
;; Uses: A, Y
;; Keeps: X
FIND_LINE = $A9A2

FIND_LINE_LOOP = $A9B2

FIND_LINE_DONE = $A9C6

FIND_LINE_NEXT = $A9C7

;; Adds A to STMCUR, as to step to the next line by the line's length.
;;
;; Rev. A's leaves STMCUR's new low byte in Y too, where the later revisions keep Y.
;; In: A = the bytes to step
;; Out: STMCUR = STMCUR + A, Y = STMCUR's new low byte
;; Uses: A, Y
;; Keeps: X
ADVANCE_STMCUR = $A9D0

;; Reads the length of the line at STMCUR.
;; Out: A = the line's length, Y = LINE_LENGTH_OFFSET
;; Keeps: X
GET_LINE_LENGTH = $A9DD

;; Reads the high byte of the number of the line at STMCUR, negative for the immediate line.
;; Out: A = the line number's high byte, negative = set for the immediate line, Y = 1
;; Keeps: X
GET_LINE_NUMBER_HIGH = $A9E2

;; REM and DATA: do nothing.
;;
;; REM's remark and DATA's values are kept as typed to the end of the line, and the statement's offset of the next
;; statement steps over them; READ finds DATA's values for itself.
;; Keeps: A, X, Y
STATEMENT_REM = $A9E7

;; BYE: leaves BASIC for the OS's blackboard, the 400 and 800's Memo Pad (or the XL's self test).
;;
;; The sound is silenced and the IOCBs closed first.
;; See: <STATEMENT_DOS>
STATEMENT_BYE = $A9E8

;; DOS: goes to the Disk Operating System through DOSVEC, after silencing the sound and closing every IOCB.
;;
;; Without DOS booted, DOSVEC holds the OS's default, and the computer goes to Memo Pad as for BYE.
;; See: <STATEMENT_BYE>
STATEMENT_DOS = $A9EE

;; Tests whether BREAK has been pressed, and if so clears it.
;;
;; Rev. A's gives the other way round from the later revisions': A = $FF, not zero, for BREAK.
;; Out: zero = clear when BREAK was pressed, then A = $FF and BRKKEY = $FF; otherwise A = 0
;; Uses: A, Y
;; Keeps: X
CHECK_BREAK = $A9F4

CHECK_BREAK_DONE = $A9FE

;; The statements' routines by token, from TOKEN_REM to TOKEN_ERROR: each the routine's address less 1, high byte
;; first, for <EXECUTE_STATEMENT> to push for an RTS.
;;
;; Several tokens share a routine: DATA REM's, GO TO GOTO's, ? PRINT's, the implied LET LET's and DIM COM's.
STATEMENT_ROUTINES = $AA00

;; The operators' and functions' routines by token, from FIRST_EXECUTED (OP_LE) to FN_STRIG: each the routine's
;; address less 1, high byte first, for <EXECUTE_OPERATOR> to push for an RTS.
;;
;; The string comparisons share the number comparisons' routines, which compare either kind; the function's ( shares
;; ), DIM's string ( shares its array (, and from rev. B unary + shares (, which does nothing.
OPERATOR_ROUTINES = $AA70

;; Evaluates the expression at TOKEN_OFFSET in the line at STMCUR, leaving its value on the argument stack.
;;
;; Operands go onto the argument stack as they are read, eight bytes each, from LOMEM up. Each operator waits on the
;; operator stack, from LOMEM+$FF down, until the next operator comes: then each waiting operator whose precedence on
;; the stack (the low nibble of its entry in the precedence table) is at least the coming one's (the high nibble) is
;; run, from the top, and the coming one is pushed. A token that can't continue an expression (a comma, :, the end
;; of the line, THEN...) has precedence 0, and ends the expression once the stack is down to OP_SENTINEL.
;; Parentheses work by precedence too: ( comes onto the stack over anything and lets everything wait over it; ) runs
;; everything down to the (, waits itself, and when it runs, it runs the ( (or the function's or array's) under it.
;; In: TOKEN_OFFSET = the expression's first token
;; Out: OPERATOR_TOKEN = the token that ended the expression, TOKEN_OFFSET = just past it, ARGUMENT_INDEX = the
;;   value's entry on the argument stack
;; Errors: ERR_STACK_OVERFLOW = error 10, argument stack overflow, and the errors of the operators and functions
;; See: <OPERATOR_ROUTINES>, <READ_OPERAND>, <STATEMENT_LET>
EVALUATE_EXPRESSION = $AAE0

;; LET (and an assignment without it): sets a variable to a value: LET X = 2, A$ = "TEXT", or X(I) = 1.
;;
;; The statement is an expression whose last operator is the assignment's =, OP_ASSIGN_NUMBER or OP_ASSIGN_STRING:
;; the variable is its first operand and the = runs last, storing the value.
;; Errors: ERR_STACK_OVERFLOW = error 10, argument stack overflow, and the errors of the operators and functions
;; See: <EVALUATE_EXPRESSION>
STATEMENT_LET = $AAE0

EVALUATE_OPERAND = $AAE3

EVALUATE_OPERATOR = $AAEE

EVALUATE_REDUCE = $AAFA

;; Pops the operator on top of the operator stack and runs it, then goes on with the expression's operators.
;;
;; ) comes here to run the parenthesis under it, dropping its own return to the expression evaluator.
;; In: Y = OPERATOR_INDEX
EXECUTE_STACKED_OPERATOR = $AB0B

EVALUATE_PUSH_OPERATOR = $AB15

EVALUATE_DONE = $AB1F

;; ( in an expression: does nothing.
;;
;; A parenthesis has done its work by its precedence by the time it runs. Rev. A keeps it here, apart from unary +.
;; Keeps: A, X, Y
OPERATOR_OPEN_PAREN = $AB1F

;; Runs an operator's or a function's routine by its token, pushing its address less 1 from <OPERATOR_ROUTINES> for
;; an RTS.
;; In: A = the token, from FIRST_EXECUTED to FN_STRIG
;; Uses: A, X
EXECUTE_OPERATOR = $AB20

;; Empties the expression's stacks, for a new expression: OP_SENTINEL alone on the operator stack and nothing on the
;; argument stack, with COMMA_COUNT and ASSIGN_FLAGS clear.
;; Out: Y = 0, A = OP_SENTINEL
;; Keeps: X
INIT_EXPRESSION = $AB2E

;; Reads the expression's next token: an operand, as a value in VALUE_TYPE..FR0+5, or an operator.
;;
;; A numeric constant is a number; a string constant becomes a DIMensioned string at its absolute address in the
;; line, its length and size the same; a variable's value is copied from its entry in the variable value table.
;; In: TOKEN_OFFSET = the token
;; Out:
;;   carry = clear for an operand, set for an operator
;;   VALUE_TYPE..FR0+5 = the operand's value, TOKEN_OFFSET = past the operand
;;   A = the operator's token, TOKEN_OFFSET = past the operator
;; Uses: X, Y, VARIABLE_ENTRY
;; See: <READ_NUMBER_CONSTANT>, <MAKE_STRING_VALUE>, <READ_VARIABLE>
READ_OPERAND = $AB3E

;; Reads the numeric constant whose token is at Y in the line at STMCUR into FR0, as a number value.
;; In: Y = the TOKEN_NUMBER token's offset
;; Out: Y, TOKEN_OFFSET = past it, VALUE_TYPE = 0, VALUE_NUMBER = 0, FR0 = the number, carry = clear
;; Uses: A, X
READ_NUMBER_CONSTANT = $AB4D

READ_NUMBER_CONSTANT_LOOP = $AB4F

READ_OPERAND_STRING = $AB5F

;; Makes a string value of the characters after Y at the pointer at X: a DIMensioned string at its absolute address,
;; its length and its size both A.
;; In: A = the string's length, X = the address of a zero page pointer, Y = the string's offset from it, less 1
;; Out: Y, TOKEN_OFFSET = past the string, VALUE_TYPE..FR0+5 = the string's value, VALUE_NUMBER = 0,
;;   carry = clear
;; Uses: A, X
MAKE_STRING_VALUE = $AB64

READ_OPERAND_DONE = $AB81

;; Reads a variable's value from the variable value table into VALUE_TYPE..FR0+5.
;; In: A = the variable's token or number (bit 7 is ignored)
;; Out: VALUE_TYPE..FR0+5 = its entry, VARIABLE_ENTRY = the entry's address, Y = VALUE_SIZE, carry = clear
;; Uses: A
;; Keeps: X
READ_VARIABLE = $AB89

READ_VARIABLE_LOOP = $AB8C

;; Pops a value and makes its address absolute, for a string or an array.
;;
;; It falls into <MAKE_VALUE_ABSOLUTE>.
;; Out: VALUE_TYPE..FR0+5 = the value, its address absolute
;; Uses: A, X, Y
;; Errors: 9 = array or string DIM error, when the string or array was never DIMensioned
POP_ABSOLUTE_VALUE = $AB98

;; Makes the address of the string or array in VALUE_TYPE..FR0+5 absolute, adding STARP, unless it already is.
;;
;; A variable's value entry holds its data's offset from STARP; the value marked VALUE_ABSOLUTE holds its address.
;; In: VALUE_TYPE, FR0 = the string or array and its data's offset or address
;; Out: VALUE_TYPE = with VALUE_ABSOLUTE set, FR0 = the data's address
;; Uses: A, Y
;; Keeps: X
;; Errors: 9 = array or string DIM error, when the string or array was never DIMensioned
MAKE_VALUE_ABSOLUTE = $AB9B

MAKE_VALUE_ABSOLUTE_DONE = $ABB6

MAKE_VALUE_ABSOLUTE_ERROR = $ABB7

;; Pushes the value in VALUE_TYPE..FR0+5 on the argument stack.
;;
;; Every operator ends here with its result, and its RTS returns to the evaluator.
;; In: VALUE_TYPE..FR0+5 = the value
;; Out: ARGUMENT_INDEX = one more, negative = set
;; Uses: A, X, Y
;; Errors: 10 = argument stack overflow, when the value would reach the operator stack
PUSH_VALUE = $ABBA

PUSH_VALUE_LOOP = $ABC9

PUSH_VALUE_DONE = $ABD1

PUSH_VALUE_OVERFLOW = $ABD2

;; Evaluates the expression at TOKEN_OFFSET to an integer from 0 to 32767.
;; In: STMCUR, TOKEN_OFFSET = the expression
;; Out: FR0 = the integer (2 bytes), A = its high byte, zero = set when it is below 256
;; Uses: all
;; Errors: 3 = value error, when it is negative or beyond 65535; 7 = number greater than 32767; and the expression's
;;   errors
EVALUATE_INTEGER = $ABD5

EVALUATE_INTEGER_ERROR = $ABDD

;; Evaluates the expression at TOKEN_OFFSET to an integer from 0 to 65535, rounding it.
;; In: STMCUR, TOKEN_OFFSET = the expression
;; Out: FR0 = the integer (2 bytes), carry = clear
;; Uses: all
;; Errors: 3 = value error, when it is negative or beyond 65535; and the expression's errors
EVALUATE_UNSIGNED = $ABE0

;; Pops a number and makes it an integer from 0 to 65535, rounding it.
;; Out: FR0 = the integer (2 bytes), carry = clear
;; Uses: A, X, Y
;; Errors: 3 = value error, when it is negative or beyond 65535
POP_UNSIGNED = $ABE3

;; Evaluates the expression at TOKEN_OFFSET to an integer from 0 to 255.
;; In: STMCUR, TOKEN_OFFSET = the expression
;; Out: FR0 = the integer, A = 0
;; Uses: all
;; Errors: 3 = value error, when it is negative or beyond 255, except 7 = number greater than 32767 for 32768-65535;
;;   and the expression's errors
EVALUATE_BYTE = $ABE9

EVALUATE_BYTE_ERROR = $ABEF

;; Pops the argument stack's top value into VALUE_TYPE..FR0+5.
;; Out: VALUE_TYPE..FR0+5 = the value, ARGUMENT_INDEX = one less
;; Uses: A, X, Y
POP_VALUE = $ABF2

POP_VALUE_LOOP = $ABFD

;; Pops a binary operator's two operands: the right one into FR1, then the left one into FR0.
;; Out: VALUE_TYPE..FR0+5 = the left operand, FR1 = the right operand's number
;; Uses: A, X, Y
POP_TWO_VALUES = $AC06

;; Evaluates the expression at TOKEN_OFFSET and pops its value.
;; In: STMCUR, TOKEN_OFFSET = the expression
;; Out: VALUE_TYPE..FR0+5 = the value
;; Uses: all
;; Errors: the expression's errors
EVALUATE_VALUE = $AC0F

;; Stores the value in VALUE_TYPE..FR0+5 in its variable's value entry, the variable VALUE_NUMBER names.
;; In: VALUE_TYPE..FR0+5 = the value, VALUE_NUMBER = the variable
;; Out: VARIABLE_ENTRY = the variable's value entry
;; Uses: A, X, Y
STORE_VARIABLE = $AC16

STORE_VARIABLE_LOOP = $AC1D

;; Finds a variable's entry in the variable value table, at VVTP plus eight times its number.
;; In: A = the variable's number, 0-127
;; Out: VARIABLE_ENTRY = the entry, Y = 0
;; Uses: A
;; Keeps: X
FIND_VARIABLE_ENTRY = $AC28

;; the precedence table, indexed by any operator's token
PRECEDENCE_BASE = $AC2F

;; The precedence table: each operator's and function's precedences, from token OPERATOR_NAMES_FIRST to FN_STRIG.
;;
;; When the evaluator reads an operator, it compares its incoming precedence with the stacked precedence of the
;; operator at the top of the operator stack. While the stacked one is at least as high, it pops that operator and
;; runs it; then it pushes the incoming operator. A stacked precedence of 0, which only the sentinel at the stack's
;; bottom has, ends the expression instead, when the incoming operator's is 0 too: every token that can't continue an
;; expression has 0. Equal precedences make an operator work from left to right, as the arithmetic, comparison and
;; logical operators' are; a stacked precedence lower than the incoming one lets what follows go over it, as the (
;; forms, the functions, the assignments and the array comma do. So a second unary operator runs the first before
;; its operand: rev. A's grammar accepts NOT NOT A and runs it so, and from rev. B the grammar allows only one.
;;
;; From the highest, the levels are: the string comparisons; NOT and unary + and -; ^; * and /; + and -; the
;; numeric comparisons; AND; OR; then the assignment and the brackets, which every other operator goes over. NOT
;; binds more tightly than the comparisons, though the BASIC Reference Manual lists it below them, so NOT A=B is
;; (NOT A)=B. Rev. A ranks NOT as the manual does, below the comparisons and above AND.
;;
;; Every ( goes on the stack and lets anything go over it. ) comes to the stack with 4, popping everything above the
;; (, and stays there with 14 until the next operator runs it; its routine then runs the operators below it, the
;; array commas and the (, whose routine does the subscripts, the substring or the function. A function's name is
;; on the stack under its ( and is run the same way.
;; See: <EVALUATE_EXPRESSION>, `PRECEDENCE`
PRECEDENCES = $AC3F

;; The + operator: the sum of the two operands. Rev. A keeps it here, with the other arithmetic operators.
;; In: ARGUMENT_INDEX = the top value or values, the two operands
;; Out: ARGUMENT_INDEX = the top value, now the sum
;; Uses: A, X, Y
;; Errors: 10 = argument stack overflow; 11 = floating point overflow/underflow
OPERATOR_ADD = $AC84

;; The - operator: the left operand less the right.
;; In: ARGUMENT_INDEX = the top value or values, the two operands
;; Out: ARGUMENT_INDEX = the top value, now the difference
;; Uses: A, X, Y
;; Errors: 10 = argument stack overflow; 11 = floating point overflow/underflow
OPERATOR_SUBTRACT = $AC8D

;; The * operator: the product of the two operands.
;; In: ARGUMENT_INDEX = the top value or values, the two operands
;; Out: ARGUMENT_INDEX = the top value, now the product
;; Uses: A, X, Y
;; Errors: 10 = argument stack overflow; 11 = floating point overflow/underflow
OPERATOR_MULTIPLY = $AC96

;; The / operator: the left operand divided by the right.
;; In: ARGUMENT_INDEX = the top value or values, the two operands
;; Out: ARGUMENT_INDEX = the top value, now the quotient
;; Uses: A, X, Y
;; Errors: 10 = argument stack overflow; 11 = floating point overflow/underflow, dividing by zero among them
OPERATOR_DIVIDE = $AC9F

;; The unary - operator: the operand with its sign turned over, by its exponent byte's top bit; zero stays zero.
;;
;; Rev. A turns 0 over too, into a negative zero, an exponent byte of $80, which the tests of the exponent byte take
;; for a negative number: SGN(-0) is -1, and NOT -0 is 0.
;; In: ARGUMENT_INDEX = the top value or values, the operand
;; Out: ARGUMENT_INDEX = the top value, now its negative
;; Uses: A, X, Y
OPERATOR_MINUS = $ACA8

OPERATOR_MINUS_DONE = $ACB1

;; Unary +: does nothing, leaving its operand as it is. Rev. A gives it an RTS of its own.
;; Keeps: A, X, Y
OPERATOR_PLUS = $ACB4

;; The <= operator, for numbers and strings: 1 when the left operand is at most the right, else 0.
;; In: ARGUMENT_INDEX = the top value or values, the two operands
;; Out: ARGUMENT_INDEX = the top value, now 1 or 0
;; Uses: A, X, Y
;; Errors: 11 = floating point overflow/underflow, when the numbers' difference is out of range
;; See: <COMPARE_VALUES>
OPERATOR_LE = $ACB5

;; The <> operator, for numbers and strings: 1 when the operands differ, else 0.
;; Inherit: <OPERATOR_LE> In, Out, Uses, Errors
OPERATOR_NE = $ACBE

;; The < operator, for numbers and strings: 1 when the left operand is less than the right, else 0.
;; Inherit: <OPERATOR_LE> In, Out, Uses, Errors
OPERATOR_LT = $ACC5

;; The > operator, for numbers and strings: 1 when the left operand is greater than the right, else 0.
;; Inherit: <OPERATOR_LE> In, Out, Uses, Errors
OPERATOR_GT = $ACCC

;; The >= operator, for numbers and strings: 1 when the left operand is at least the right, else 0.
;; Inherit: <OPERATOR_LE> In, Out, Uses, Errors
OPERATOR_GE = $ACD5

;; The = operator comparing, for numbers and strings: 1 when the operands are equal, else 0.
;; Inherit: <OPERATOR_LE> In, Out, Uses, Errors
OPERATOR_EQ = $ACDC

;; The AND operator: 1 when both operands are nonzero, else 0.
;;
;; It ANDs the operands' exponent bytes, which are nonzero for any number but zero, so two numbers whose exponents
;; share no bit count as false: 1 AND 0.01 is 0, the exponents being $40 and $3F.
;; In: ARGUMENT_INDEX = the top value or values, the two operands
;; Out: ARGUMENT_INDEX = the top value, now 1 or 0
;; Uses: A, X, Y
OPERATOR_AND = $ACE3

;; The OR operator: 1 when either operand is nonzero, else 0.
;; In: ARGUMENT_INDEX = the top value or values, the two operands
;; Out: ARGUMENT_INDEX = the top value, now 1 or 0
;; Uses: A, X, Y
;; Entry: OPERATOR_OR_RESULT = pushes 1 when A is nonzero, else 0
OPERATOR_OR = $ACEE

OPERATOR_OR_RESULT = $ACF5

;; The NOT operator: 1 when the operand is zero, else 0.
;; In: ARGUMENT_INDEX = the top value or values, the operand
;; Out: ARGUMENT_INDEX = the top value, now 1 or 0
;; Uses: A, X, Y
;; Entry: OPERATOR_NOT_RESULT = pushes 1 when A is zero, else 0
OPERATOR_NOT = $ACF9

OPERATOR_NOT_RESULT = $ACFE

;; Pushes the number 0, an operator's false.
;; Out: ARGUMENT_INDEX = the top value, now 0
;; Uses: A, X, Y
;; Errors: 10 = argument stack overflow
PUSH_ZERO = $AD00

;; Pushes the number 1, an operator's true.
;; Out: ARGUMENT_INDEX = the top value, now 1
;; Uses: A, X, Y
;; Errors: 10 = argument stack overflow
;; Entry:
;;   PUSH_ONE_SIGNED = pushes 1 with the exponent byte in A, $C0 making it -1
;;   PUSH_ONE_STORE = pushes the number whose first two bytes are A and Y, the rest zero
;;   PUSH_ONE_DONE = pushes VALUE_TYPE..FR0+5
PUSH_ONE = $AD05

PUSH_ONE_SIGNED = $AD07

PUSH_ONE_STORE = $AD09

PUSH_ONE_DONE = $AD16

;; SGN(aexp): 1 when the number is positive, -1 when it is negative, and 0 when it is 0.
;; In: ARGUMENT_INDEX = the top value or values, the number
;; Out: ARGUMENT_INDEX = the top value, now its sign
;; Uses: A, X, Y
FUNCTION_SGN = $AD19

;; Pops a comparison's two operands and compares them, numbers by subtracting, strings by <COMPARE_STRINGS>.
;;
;; The comparison operators serve numbers and strings both: the token just popped from the operator stack says
;; which.
;; In: ARGUMENT_INDEX = the two operands at the top, OPERATOR_INDEX = just past the comparison's token
;; Out: negative = set when the left operand is less, zero = set when they are equal
;; Uses: A, X, Y
;; Errors: 11 = floating point overflow/underflow, when the numbers' difference is out of range
COMPARE_VALUES = $AD26

COMPARE_VALUES_NUMBERS = $AD32

;; Subtracts FR1 from FR0 and returns the difference's exponent byte, to compare two numbers.
;; In: FR0, FR1 = the numbers
;; Out: FR0 = the difference, A = its exponent byte, negative = set when FR0 was less, zero = set when equal
;; Uses: X, Y
;; Errors: 11 = floating point overflow/underflow
SUBTRACT_TO_COMPARE = $AD35

;; Adds FR1 to FR0 with the floating point package's FADD, raising error 11 when the sum is out of range.
;; In: FR0, FR1 = the numbers
;; Out: FR0 = the sum
;; Uses: A, X, Y
;; Errors: 11 = floating point overflow/underflow
CHECKED_FADD = $AD3B

;; Subtracts FR1 from FR0 with FSUB, raising error 11 when the difference is out of range.
;; In: FR0, FR1 = the numbers
;; Out: FR0 = the difference
;; Uses: A, X, Y
;; Errors: 11 = floating point overflow/underflow
CHECKED_FSUB = $AD41

;; Multiplies FR0 by FR1 with FMUL, raising error 11 when the product is out of range.
;; In: FR0, FR1 = the numbers
;; Out: FR0 = the product
;; Uses: A, X, Y
;; Errors: 11 = floating point overflow/underflow
CHECKED_FMUL = $AD47

;; Divides FR0 by FR1 with FDIV, raising error 11 when the quotient is out of range or FR1 is zero.
;; In: FR0, FR1 = the numbers
;; Out: FR0 = the quotient
;; Uses: A, X, Y
;; Errors: 11 = floating point overflow/underflow
CHECKED_FDIV = $AD4D

CHECKED_FP_OVERFLOW = $AD53

;; Rounds FR0 to an integer from 0 to 65535 with FPI, raising error 3 when it is out of range.
;; In: FR0 = the number
;; Out: FR0 = the integer (2 bytes), carry = clear
;; Uses: A, X, Y
;; Errors: 3 = value error, when the number is negative or beyond 65535
CHECKED_FPI = $AD56

CHECKED_FPI_ERROR = $AD5C

;; The = operator assigning a number, as in LET: stores the value in the variable, or lets an array element do it.
;;
;; When the target is a variable, the operator stack holds only its sentinel, and the routine pops the value and the
;; target and stores the value in the target's variable. When it is an array element, the element's ) and ( are
;; still on the operator stack: the routine sets ASSIGN_FLAGS bit 7 and returns, and the evaluator goes on to run them,
;; <OPERATOR_ARRAY_PAREN> storing the value in the element.
;; In: ARGUMENT_INDEX = the target, then the value, at the top
;; Out: VARIABLE_ENTRY = the variable's entry, holding the value, or ASSIGN_FLAGS = $80 for an element
;; Uses: A, X, Y
OPERATOR_ASSIGN_NUMBER = $AD5F

OPERATOR_ASSIGN_NUMBER_LOOP = $AD6A

OPERATOR_ASSIGN_NUMBER_ELEMENT = $AD74

;; The , between an array's subscripts or a function's arguments: counts itself and runs the operator below it.
;;
;; It falls into <OPERATOR_CLOSE_PAREN>.
;; Out: COMMA_COUNT = one more
;; Uses: A, X, Y
OPERATOR_ARRAY_COMMA = $AD79

;; The ) operator, and a function's (: runs the operator below it on the operator stack in its place.
;;
;; It drops its own return to the evaluator and pops the next operator, so that ) runs the commas below it and their
;; (, and a function's ( runs the function. That operator's routine returns to the evaluator.
;; In: OPERATOR_INDEX = the operator below
;; Uses: A, X, Y
OPERATOR_CLOSE_PAREN = $AD7B

;; The ( after an array's or a string's name in DIM or COM: reads the sizes for DIM, as <OPERATOR_ARRAY_PAREN> does.
;;
;; It falls into <OPERATOR_ARRAY_PAREN>, with ASSIGN_FLAGS bit 6 set.
;; Inherit: <OPERATOR_ARRAY_PAREN> In, Out, Uses, Errors
OPERATOR_DIM_ARRAY_PAREN = $AD82

;; The ( after an array's name: the array element its subscripts name, or the element an assignment stores in.
;;
;; The subscripts count from 0 to the sizes DIM gave. The element's address is STARP, plus the array's offset, plus
;; six times the sum of the first subscript times the second size and the second subscript (the sizes are kept one
;; more than DIM's). When ASSIGN_FLAGS bit 7 says the element is an assignment's target, the value to assign is above
;; the subscripts on the argument stack: the routine stores it there and pushes nothing. For DIM, it stops with the
;; sizes read.
;; In:
;;   ARGUMENT_INDEX = at the top, the array, its first subscript, its second when COMMA_COUNT is 1, then the value
;;     when ASSIGN_FLAGS bit 7 is set
;;   COMMA_COUNT = 1 for two subscripts, ASSIGN_FLAGS = bit 7 for an assignment, bit 6 for DIM
;; Out:
;;   ARGUMENT_INDEX = the top value, now the element's value, unless assigning or for DIM
;;   (ZTEMP1) = the value, when assigning
;;   VALUE_TYPE..FR0+5 = for DIM, the variable's value entry
;;   ZTEMP1 = for DIM, the first size; the element's address otherwise
;;   SECOND_INDEX = for DIM, the second size or 0
;;   ASSIGN_FLAGS = 0 for DIM or an assignment
;;   COMMA_COUNT = 0
;; Uses: A, X, Y, ZTEMP3, ZTEMP4
;; Errors: 3 = value error, for a subscript beyond 65535; 9 = array or string DIM error, for a subscript of 32768 up,
;;   one beyond the array's size, or an array never DIMensioned; 10 = argument stack overflow
OPERATOR_ARRAY_PAREN = $AD86

OPERATOR_ARRAY_PAREN_SUBSCRIPTS = $AD90

OPERATOR_ARRAY_PAREN_FIRST = $ADA2

OPERATOR_ARRAY_PAREN_ELEMENT = $ADBF

OPERATOR_ARRAY_PAREN_ERROR = $ADC3

OPERATOR_ARRAY_PAREN_BOUNDS = $ADC6

OPERATOR_ARRAY_PAREN_SECOND = $ADD4

OPERATOR_ARRAY_PAREN_ADDRESS = $ADE2

OPERATOR_ARRAY_PAREN_STORE = $AE0A

OPERATOR_ARRAY_PAREN_FETCH = $AE16

OPERATOR_ARRAY_PAREN_FETCH_LOOP = $AE18

;; The ( after a string's name: the substring from the first index to the last, or to the string's end.
;;
;; The indexes count from 1. Without a last index, the substring ends at the string's length; the last index may be
;; no more than the length. When ASSIGN_FLAGS bit 7 says the substring is an assignment's target, the DIMensioned
;; size takes the length's place, nothing is pushed, and the routine returns the substring's address and room for
;; <ASSIGN_STRING>, with ASSIGN_FLAGS bit 0 set when the last index was given.
;; In:
;;   ARGUMENT_INDEX = at the top, the string, its first index, its last index when COMMA_COUNT is 1
;;   COMMA_COUNT = 1 for two indexes, ASSIGN_FLAGS = bit 7 for an assignment
;; Out:
;;   ARGUMENT_INDEX = the top value, now the substring, unless assigning
;;   VALUE_TYPE..FR0+5 = the substring when assigning: FR0 its address, FR0+2 its room
;;   COMMA_COUNT = 0
;; Uses: A, X, Y, ZTEMP1
;; Errors: 3 = value error, for an index beyond 65535; 5 = string length error, for an index of 0, a last index
;;   beyond the length or the first beyond it, and so for a string never DIMensioned, whose length and size are 0;
;;   10 = argument stack overflow
OPERATOR_STRING_PAREN = $AE26

OPERATOR_STRING_PAREN_FIRST = $AE31

OPERATOR_STRING_PAREN_LENGTH = $AE50

OPERATOR_STRING_PAREN_LIMIT = $AE54

OPERATOR_STRING_PAREN_LAST = $AE64

OPERATOR_STRING_PAREN_END = $AE68

OPERATOR_STRING_PAREN_ADDRESS = $AE7B

OPERATOR_STRING_PAREN_PUSH = $AE90

OPERATOR_STRING_PAREN_ERROR = $AE93

;; Pops a substring's index: an integer from 1 to 65535.
;; Out: A = its low byte, Y = its high byte, FR0 = the index
;; Uses: X
;; Errors: 3 = value error, when it is negative or beyond 65535; 5 = string length error, when it is 0
POP_STRING_INDEX = $AE96

POP_STRING_INDEX_DONE = $AEA2

;; The = operator assigning a string, as in LET: copies the string into the target string or substring.
;;
;; It falls into <ASSIGN_STRING>.
;; In: ARGUMENT_INDEX = the target, then the string, at the top
;; Inherit: <ASSIGN_STRING> Out, Uses, Errors
OPERATOR_ASSIGN_STRING = $AEA3

;; Copies a string into the assignment's target, a string variable or a substring, and sets the variable's length.
;;
;; The copy is cut to the target's room: a variable's DIMensioned size, or the room from a substring's first index.
;; Assigning to a whole variable or to a substring without a last index makes the variable's length end where the copy
;; does; with a last index, the length only grows, when the copy ends beyond it. READ and INPUT enter here too.
;; In:
;;   FR0, FR0+2 = the string to copy, its address absolute, and its length
;;   ARGUMENT_INDEX = the target variable at the top, when the operator stack holds only its sentinel
;;   OPERATOR_INDEX = the target substring's ) and (, otherwise, on the target variable and its indexes
;; Out: VARIABLE_ENTRY = the target variable's entry, with its new length
;; Uses: A, X, Y, MOVE_FROM, MOVE_TO, MOVE_LENGTH, ZTEMP3
;; Errors: 5 = string length error and 9 = array or string DIM error, for the target's indexes or a string never
;;   DIMensioned
ASSIGN_STRING = $AEA6

ASSIGN_STRING_VARIABLE = $AECB

ASSIGN_STRING_LIMIT = $AED2

ASSIGN_STRING_CUT = $AEDC

ASSIGN_STRING_MOVE = $AEE0

ASSIGN_STRING_DONE = $AF3E

ASSIGN_STRING_LENGTH = $AF3F

;; Multiplies ZTEMP1 by 6, the bytes of an array element.
;;
;; The product's 16 bits are kept; a carry out of them is lost.
;; In: ZTEMP1 = the number
;; Out: ZTEMP1 = the number times 6
;; Uses: A, Y
;; Keeps: X
;; See: <ARRAY_MULTIPLY>
ARRAY_TIMES_SIX = $AF46

;; Adds Y:A to ZTEMP1, as an array element's address is built up.
;; In: A = the low byte, Y = the high byte, ZTEMP1 = the sum so far
;; Out: ZTEMP1 = the sum, carry = the carry out of it
;; Uses: A
;; Keeps: X, Y
ARRAY_ADD = $AF52

;; Multiplies two 16-bit numbers: an array's first subscript by its second size, or DIM's two sizes.
;;
;; A shift and add multiply of 16 rounds: each round adds the multiplicand to the product's high half when the
;; multiplier's low bit is set, then shifts the product and the multiplier, which share ZTEMP4:ZTEMP1, right a bit.
;; In: ZTEMP1 = the multiplier, FR0+4 = the multiplicand (an array value's second size)
;; Out: ZTEMP1 = the product's low 16 bits, ZTEMP4 = its high 16 bits
;; Uses: A, X, Y
;; See: <ARRAY_TIMES_SIX>, <ARRAY_ADD>
ARRAY_MULTIPLY = $AF5D

ARRAY_MULTIPLY_LOOP = $AF65

ARRAY_MULTIPLY_ADD = $AF6D

ARRAY_MULTIPLY_SHIFT = $AF76

ARRAY_MULTIPLY_ROTATE = $AF78

;; Compares the two strings on the top of the argument stack, for the string comparison operators.
;;
;; The strings compare character by character, by their codes; where one is the start of the other, the shorter sorts
;; first. Both are popped; the operator that called it pushes its result.
;; In: ARGUMENT_INDEX = the top entry: the second string, the first below it
;; Out: A = FUNCTIONS_STRING_LESS, FUNCTIONS_STRING_GREATER, or 0 when they are equal, negative = set when the first
;;   is less, zero = set when they are equal
;; Uses: X, Y, FR0, FR1, VALUE_TYPE, VALUE_NUMBER, ARGUMENT_INDEX
;; Errors: 9 (DIM error) when a string has not been DIMensioned
;; See: <COMPARE_VALUES>
COMPARE_STRINGS = $AF81

COMPARE_STRINGS_LOOP = $AF8A

COMPARE_STRINGS_GREATER = $AFA4

COMPARE_STRINGS_LESS = $AFA7

COMPARE_STRINGS_SECOND_ENDED = $AFAA

COMPARE_STRINGS_NEXT = $AFAE

COMPARE_STRINGS_NEXT_SECOND = $AFB4

;; Counts one character off a string's length, unless it is 0.
;; In: X = the length's address in zero page (2 bytes)
;; Out: zero = set when the length was 0 and is left so, clear when it was counted down
;; Uses: A, Y
;; Keeps: X
DECREMENT_LENGTH = $AFBC

DECREMENT_LENGTH_LOW = $AFC6

DECREMENT_LENGTH_DONE = $AFC9

;; LEN(sexp): the length of a string.
;;
;; It pops the string, which must have been DIMensioned, and returns its length, from the value's third and fourth
;; bytes, as a number.
;; In: ARGUMENT_INDEX = the top entry: the string
;; Out: ARGUMENT_INDEX = the top entry: the length
;; Uses: all
;; Errors: 9 (DIM error)
FUNCTION_LEN = $AFCA

;; Pushes the 16-bit integer in Y:A as a function's numeric result.
;; In: A = the low byte, Y = the high byte
;; Out: ARGUMENT_INDEX = the top entry: the number
;; Uses: all
;; Errors: 10 (argument stack overflow)
;; Entry: RESULT_INTEGER_FR0 = takes the integer from FR0 (2 bytes), RESULT_NUMBER = pushes the number in FR0 as it is
RESULT_INTEGER = $AFD1

RESULT_INTEGER_FR0 = $AFD5

RESULT_NUMBER = $AFD8

;; PEEK(aexp): the byte at an address.
;;
;; It pops the address as an integer (0-65535) and returns the byte there.
;; In: ARGUMENT_INDEX = the top entry: the address
;; Out: ARGUMENT_INDEX = the top entry: the byte
;; Uses: all
;; Errors: 3 (value error) when the address is negative or above 65535
FUNCTION_PEEK = $AFE1

;; FRE(aexp): the free memory, in bytes.
;;
;; Its argument is a dummy, popped and ignored. The free memory is what lies between the top of BASIC's tables,
;; BASIC_MEMTOP, and the OS's MEMTOP below the screen.
;; In: ARGUMENT_INDEX = the top entry: the dummy
;; Out: ARGUMENT_INDEX = the top entry: the free bytes
;; Uses: all
FUNCTION_FRE = $AFEB

;; VAL(sexp): the number a string starts with.
;;
;; It ends the string with an EOL for the moment, reads a number from its start with the FP package's AFP, and puts
;; the string's following byte back. Anything after the number is ignored; a string that doesn't start with a number
;; is an error.
;; In: ARGUMENT_INDEX = the top entry: the string
;; Out: ARGUMENT_INDEX = the top entry: the number
;; Uses: all
;; Errors: 18 (invalid string character) when the string doesn't start with a number, 9 (DIM error)
FUNCTION_VAL = $B000

;; ASC(sexp): the code of a string's first character.
;;
;; It doesn't check the length: for an empty string it returns the byte where the string's first character would be.
;; In: ARGUMENT_INDEX = the top entry: the string
;; Out: ARGUMENT_INDEX = the top entry: the character's code
;; Uses: all
;; Errors: 9 (DIM error)
FUNCTION_ASC = $B012

;; ADR(sexp): the address of a string's first character.
;; In: ARGUMENT_INDEX = the top entry: the string
;; Out: ARGUMENT_INDEX = the top entry: its address
;; Uses: all
;; Errors: 9 (DIM error)
FUNCTION_ADR = $B01C

;; PADDLE(aexp): a paddle controller's position, 0-228, from its shadow PADDL0-PADDL7.
;;
;; It and STICK, PTRIG and STRIG read a byte from the OS's shadows of the controllers, at the argument's offset from
;; the first: each loads that first shadow's offset from PADDL0 and goes to <READ_CONTROLLER>.
;; In: ARGUMENT_INDEX = the top entry: the paddle (0-7)
;; Out: ARGUMENT_INDEX = the top entry: the position
;; Uses: all
;; Errors: 3 (value error) when the argument is not 0-255
FUNCTION_PADDLE = $B022

;; STICK(aexp): a joystick's position, from its shadow STICK0-STICK3: 15 when centred, a bit clear for each
;; direction pushed.
;; In: ARGUMENT_INDEX = the top entry: the joystick (0-3)
;; Out: ARGUMENT_INDEX = the top entry: the position
;; Uses: all
;; Errors: 3 (value error) when the argument is not 0-255
FUNCTION_STICK = $B026

;; PTRIG(aexp): a paddle's trigger, from its shadow PTRIG0-PTRIG7: 0 when pressed, 1 when not.
;; In: ARGUMENT_INDEX = the top entry: the paddle (0-7)
;; Out: ARGUMENT_INDEX = the top entry: the trigger
;; Uses: all
;; Errors: 3 (value error) when the argument is not 0-255
FUNCTION_PTRIG = $B02A

;; STRIG(aexp): a joystick's trigger, from its shadow STRIG0-STRIG3: 0 when pressed, 1 when not.
;; In: ARGUMENT_INDEX = the top entry: the joystick (0-3)
;; Out: ARGUMENT_INDEX = the top entry: the trigger
;; Uses: all
;; Errors: 3 (value error) when the argument is not 0-255
FUNCTION_STRIG = $B02E

;; Returns the controller shadow at the function's offset from PADDL0 plus its argument.
;;
;; Only an argument above 255 is refused: a larger number than the controllers have reads the shadows after them.
;; In: A = the first shadow's offset from PADDL0, ARGUMENT_INDEX = the top entry: the controller's number
;; Out: ARGUMENT_INDEX = the top entry: the shadow's byte
;; Uses: all
;; Errors: 3 (value error) when the argument is not 0-255
READ_CONTROLLER = $B030

READ_CONTROLLER_ERROR = $B046

;; STR$(aexp): a number as the string PRINT would show.
;;
;; The FP package's FASC writes the number into LBUFF (or from LBPR2 or LBPR1, just before it), its last
;; character with bit 7 set; the function clears that bit, counts the length and returns the string where it is. It
;; isn't copied, so the next conversion that uses LBUFF overwrites it: of two STR$ in one expression, both have the
;; second's text.
;; In: ARGUMENT_INDEX = the top entry: the number
;; Out: ARGUMENT_INDEX = the top entry: the string, in LBUFF or from just before it
;; Uses: all
FUNCTION_STR = $B049

FUNCTION_STR_FIND_END = $B059

;; CHR$(aexp): the one-character string of a character code.
;;
;; The character is kept in CHR_BUFFER, in LBUFF, so the next CHR$ overwrites it: two CHR$ in one
;; comparison compare the second with itself. Only the code's low byte is used, so CHR$(321) is "A".
;; In: ARGUMENT_INDEX = the top entry: the code
;; Out: ARGUMENT_INDEX = the top entry: the string
;; Uses: all
;; Errors: 3 (value error) when the code is negative or above 65535
FUNCTION_CHR = $B067

;; Pushes the string at FR0, its length's low byte in FR0+2, as a function's result.
;;
;; The string is marked DIMensioned and its address absolute, from no variable.
;; In: FR0 = the string's address, FR0+2 = its length (0-255)
;; Out: ARGUMENT_INDEX = the top entry: the string
;; Uses: all
;; Errors: 10 (argument stack overflow)
RESULT_STRING = $B07E

;; RND(aexp): a random number from 0 up to 1.
;;
;; Its argument is a dummy, popped and ignored. It reads POKEY's RANDOM twice, for 16 random bits, and divides them
;; by 65536.
;; In: ARGUMENT_INDEX = the top entry: the dummy
;; Out: ARGUMENT_INDEX = the top entry: the random number
;; Uses: all
FUNCTION_RND = $B08B

;; 65536, which <FUNCTION_RND> divides its 16 bits by.
RND_DIVISOR = $B0A8

;; ABS(aexp): a number's absolute value, by clearing its sign bit.
;; In: ARGUMENT_INDEX = the top entry: the number
;; Out: ARGUMENT_INDEX = the top entry: the absolute value
;; Uses: all
FUNCTION_ABS = $B0AE

;; USR(aexp1[,aexp2...]): calls a machine language routine and returns the integer it leaves in FR0.
;;
;; The first argument is the routine's address; the rest are each made an integer (0-65535) and pushed on the 6502's
;; stack, the first argument on top, each high byte above its low byte, with their count above them all. The routine
;; must pull the count and the arguments, put its result's low byte in FR0 (212) and its high byte in FR0+1, and
;; return with RTS.
;; In: ARGUMENT_INDEX = the top entry: the last argument, the others and the address below it, COMMA_COUNT = the
;;   number of arguments after the address
;; Out: ARGUMENT_INDEX = the top entry: the routine's result
;; Uses: all
;; Errors: 3 (value error) when an argument is negative or above 65535
FUNCTION_USR = $B0BA

;; Pushes USR's arguments on the 6502's stack, their count above them, and jumps to the routine, which returns to the
;; caller of this.
;; In: ARGUMENT_INDEX = the top entry: the last argument, the others and the address below it, COMMA_COUNT = the
;;   number of arguments after the address
;; Out: FR0 = the routine's result
;; Uses: all
;; Errors: 3 (value error) when an argument is negative or above 65535
USR_CALL = $B0C3

USR_CALL_LOOP = $B0C7

USR_CALL_JUMP = $B0D7

;; INT(aexp): the greatest integer not above a number, so INT(-3.5) is -4.
;; In: ARGUMENT_INDEX = the top entry: the number
;; Out: ARGUMENT_INDEX = the top entry: the integer
;; Uses: all
;; Errors: 11 (floating point overflow)
FUNCTION_INT = $B0DD

;; Makes FR0 the greatest integer not above it.
;;
;; It clears the mantissa's bytes below the units; when the number is negative and a cleared byte was not zero, it
;; adds -1, with <FloatingPoint:FADD>, or else normalizes it with <FloatingPoint:FP_NORMALIZE>; it also uses what they use.
;; In: FR0 = the number
;; Out: FR0 = the integer
;; Uses: A, X, Y, FR1
;; Errors: 11 (floating point overflow)
FLOOR_FR0 = $B0E6

FLOOR_FR0_INTEGER_BYTES = $B0F1

FLOOR_FR0_LOOP = $B0F5

FLOOR_FR0_NEGATIVE = $B100

FLOOR_FR0_NORMALIZE = $B118

;; SIN(aexp): the sine of an angle, in radians or, after DEG, degrees.
;; In: ARGUMENT_INDEX = the top entry: the angle
;; Out: ARGUMENT_INDEX = the top entry: the sine
;; Uses: all
;; Errors: 3 (value error) when the FP package fails
FUNCTION_SIN = $B11B

;; COS(aexp): the cosine of an angle, in radians or, after DEG, degrees.
;; In: ARGUMENT_INDEX = the top entry: the angle
;; Out: ARGUMENT_INDEX = the top entry: the cosine
;; Uses: all
;; Errors: 3 (value error) when the FP package fails
FUNCTION_COS = $B125

;; ATN(aexp): the arctangent of a number, in radians or, after DEG, degrees.
;; In: ARGUMENT_INDEX = the top entry: the number
;; Out: ARGUMENT_INDEX = the top entry: the angle
;; Uses: all
;; Errors: 3 (value error)
FUNCTION_ATN = $B12F

;; LOG(aexp): a number's natural logarithm.
;; In: ARGUMENT_INDEX = the top entry: the number
;; Out: ARGUMENT_INDEX = the top entry: the logarithm
;; Uses: all
;; Errors: 3 (value error) when the FP package fails
FUNCTION_LOG = $B139

;; CLOG(aexp): a number's common logarithm, to base 10.
;; In: ARGUMENT_INDEX = the top entry: the number
;; Out: ARGUMENT_INDEX = the top entry: the logarithm
;; Uses: all
;; Errors: 3 (value error) when the FP package fails
FUNCTION_CLOG = $B143

;; EXP(aexp): e to the power of a number.
;; In: ARGUMENT_INDEX = the top entry: the number
;; Out: ARGUMENT_INDEX = the top entry: the power
;; Uses: all
;; Errors: 3 (value error) when the result is too large
FUNCTION_EXP = $B14D

;; SQR(aexp): a number's square root.
;; In: ARGUMENT_INDEX = the top entry: the number
;; Out: ARGUMENT_INDEX = the top entry: the root
;; Uses: all
;; Errors: 3 (value error) when the number is negative
FUNCTION_SQR = $B157

;; Pushes FR0 as a function's result.
;; Out: ARGUMENT_INDEX = the top entry: the result
;; Uses: all
MATH_PUSH_RESULT = $B15F

;; Raises error 3 for a function or ^ that failed.
;; Errors: 3 (value error)
MATH_VALUE_ERROR = $B162

;; ^: raises a number to a power, as rev. A does.
;;
;; A positive power of 0 is 0, 0^0 is 1, and a negative power of 0 an error. Otherwise the result is
;; 10^(power * CLOG(ABS(number))), made negative when the number is negative and the power an odd integer. A negative
;; number to a power that isn't an integer is an error, and so is one to a power below 1 in size, 0 among them, so
;; (-2)^0 is an error. The result is not rounded, so an integer to an integer power may come out a little short:
;; rev. B makes such a result an integer. A power of 10^10 or more is odd or even by its mantissa's last digit.
;; In: ARGUMENT_INDEX = the top entry: the power, the number below it
;; Out: ARGUMENT_INDEX = the top entry: the result
;; Uses: all
;; Errors: 3 (value error) for a negative power of 0, a negative number to a power that isn't an integer at least 1
;;   in size, or when LOG10 fails; 11 (floating point overflow) when the result is too large
OPERATOR_POWER = $B165

POWER_ONE = $B174

POWER_NONZERO = $B177

POWER_FRACTION_BYTES = $B190

POWER_TEST_FRACTION = $B198

POWER_ODD_OR_EVEN = $B1A2

POWER_POSITIVE_RESULT = $B1A9

POWER_SAVE_SIGN = $B1AB

POWER_PUSH_POWER = $B1AF

POWER_PULL_POWER = $B1BE

POWER_OVERFLOW = $B1D6

STATEMENT_COM = $B1D9

;; DIM and COM: give arrays and strings their sizes: DIM A(n), B(n,m), C$(n), ... COM is the same statement.
;;
;; Each item is an expression whose "(" is the syntax checker's DIM form (<OP_DIM_ARRAY_PAREN>,
;; <OP_DIM_STRING_PAREN>), which leaves the variable's value entry in VALUE_TYPE and FR0 and the sizes in ZTEMP1 and
;; SECOND_INDEX instead of finding an element. An array of n by m gets (n+1)*(m+1) numbers of six bytes, its entry
;; holding n+1 and m+1; a string of n characters gets n bytes, its entry holding a length of 0 and a size of n. The
;; space is opened at the end of the string and array area, below the run-time stack, and the entry gets its offset
;; from STARP and the dimensioned bit.
;;
;; Only the result's bit 15 is checked: an array of 65536 bytes or more wraps to its size's low 16 bits.
;; Errors: 9 (ERR_DIM) for a variable already dimensioned, a size from 32768, an array size of 32767, an array whose
;;   bytes have bit 15 set, or a string of 0 characters; 3 (ERR_VALUE) for a negative size or one beyond 65535;
;;   2 (ERR_MEMORY) when the space does not fit below MEMTOP
;; Entry: STATEMENT_COM = COM
;; Uses: A, X, Y, FR0, ZTEMP1, ZTEMP4, SECOND_INDEX, VARIABLE_ENTRY, MOVE_FROM, MOVE_TO, MOVE_LENGTH,
;;   SPACE_SIZE, NEW_SPACE, VALUE_TYPE, ARGUMENT_INDEX, OPERATOR_INDEX
;; See: <OPEN_SPACE_LONG>, <STORE_VARIABLE>
STATEMENT_DIM = $B1D9

DIM_VARIABLE = $B1E0

DIM_REFUSE = $B1E8

DIM_MARK = $B1EB

DIM_FIRST_SIZE = $B1FB

DIM_SECOND_SIZE = $B20D

DIM_STRING = $B220

DIM_OPEN = $B234

;; POKE: stores a byte in memory: POKE address, value.
;;
;; Both are rounded to integers; the value's low byte is stored.
;; Errors: 3 (ERR_VALUE) for an address out of 0-65535 or a value out of 0-255, except 7 (ERR_NUMBER_TOO_BIG) for
;;   a value of 32768-65535
;; Uses: A, X, Y, FR0, POKE_ADDRESS
STATEMENT_POKE = $B24C

;; DEG: makes SIN, COS and ATN work in degrees.
;; Out: DEGFLG = <DEGFLG_DEGREES>
;; Uses: A
;; See: <STATEMENT_RAD>
STATEMENT_DEG = $B261

;; RAD: makes SIN, COS and ATN work in radians, as they do after RUN, NEW or the cold start.
;; Out: DEGFLG = <DEGFLG_RADIANS>
;; Uses: A
;; See: <STATEMENT_DEG>
STATEMENT_RAD = $B266

RAD_SET_DEGFLG = $B268

;; RESTORE: makes the next READ start at a line's first DATA element: RESTORE [line].
;;
;; Without a line, READ starts again at the program's first line. The line need not exist: READ looks for DATA from
;; the first line at or after it.
;; Out: DATA_LINE = the line, DATA_ELEMENT = 0
;; Errors: 3 (ERR_VALUE) or 7 (ERR_NUMBER_TOO_BIG) for a line number out of 0-32767
;; Uses: A, X, Y, FR0
STATEMENT_RESTORE = $B26B

RESTORE_LINE = $B277

RESTORE_SET = $B27E

;; READ: assigns the next DATA elements to variables: READ var, var, ...
;;
;; READ keeps its place as a line number, DATA_LINE, and an element in that line, DATA_ELEMENT. It saves where it is
;; as a GOSUB entry on the run-time stack, finds the first line at or after DATA_LINE, points INBUFF at that line,
;; then pops the entry again by RETURN (which accepts an entry made from READ), so that STMCUR is back at READ's own
;; line while INBUFF stays on the data. It then scans the lines from there, statement by statement, for a DATA
;; statement with an element it has not read, skipping the elements before DATA_ELEMENT, and reads from there with
;; <INPUT_ITEM>.
;;
;; A DATA element is text up to a comma or the end of the line: a number for a numeric variable, any characters for
;; a string. The immediate line is scanned too, as the last, so a DATA statement typed with a READ in the same
;; immediate line is read.
;; Errors: 6 (ERR_OUT_OF_DATA) when no DATA is left, 8 (ERR_INPUT) for an element that is not a number read into a
;;   numeric variable, and the string assignment's errors
;; Uses: A, X, Y, INBUFF, CIX, ZTEMP1, DATA_LINE, DATA_ELEMENT, READ_FLAG, LINE_NUMBER, RUNSTACK_ENTRY, STMCUR_SAVE,
;;   VALUE_TYPE, ARGUMENT_INDEX, OPERATOR_INDEX
;; See: <STATEMENT_RESTORE>, <PUSH_GOSUB>, <STATEMENT_RETURN>
STATEMENT_READ = $B283

READ_SCAN_LINE = $B2A2

READ_SCAN_STATEMENT = $B2B5

READ_LINE_SCANNED = $B2CC

READ_NEXT_LINE = $B2D0

READ_DATA_FOUND = $B2E7

READ_FIND_ELEMENT = $B2EB

READ_SKIP_ELEMENT = $B2F1

READ_ELEMENT = $B2FC

;; Steps CIX on to the next character of READ's DATA or INPUT's line, and tells whether it ends an item.
;; In: INBUFF = the text, CIX = the index of the character before
;; Out: CIX = the character's index, Y = CIX, A = the character, zero = set for a comma or EOL, carry = set for EOL
;;   and clear for a comma (meaningless when zero is clear)
;; Keeps: X
;; See: <READ_TEXT_CHARACTER>
READ_TEXT_NEXT = $B305

;; Reads the character at CIX of READ's DATA or INPUT's line, and tells whether it ends an item.
;; In: INBUFF = the text, CIX = the index of the character
;; Out: Y = CIX, A = the character, zero = set for a comma or EOL, carry = set for EOL and clear for a comma
;;   (meaningless when zero is clear)
;; Keeps: X
;; See: <READ_TEXT_NEXT>
READ_TEXT_CHARACTER = $B307

READ_TEXT_DONE = $B312

;; Raises error 6, out of data, for READ.
READ_OUT_OF_DATA = $B313

;; INPUT: reads values typed at the keyboard, or from a file, into variables: INPUT [#iocb{,|;}] var, var, ...
;;
;; Without #, INPUT prints "?" and reads a line from the screen editor; with #, it reads a record from that IOCB
;; without a prompt. The line's values are separated by commas and go to the variables in turn; a string takes the
;; rest of the line, commas and all. When the line runs out before the variables do, INPUT reads another line; values
;; left over when the variables run out are ignored. BREAK while INPUT waits stops the program, as STOP does.
;; Errors: 8 (ERR_INPUT) for a value that is not a number read into a numeric variable; CIO's errors
;; Uses: A, X, Y, INBUFF, CIX, ZTEMP1, PROMPT, READ_FLAG, INPUT_IOCB, VALUE_TYPE, ARGUMENT_INDEX, OPERATOR_INDEX
;; See: <STATEMENT_READ>, <PROMPT_INPUT_LINE>
STATEMENT_INPUT = $B316

INPUT_LINE = $B326

;; Reads a value from the text at INBUFF, CIX into each of the statement's variables, for READ and INPUT.
;;
;; A number is read by AFP and must end at a comma or the end of the line. A string is the text up to the end of the
;; line, or for READ to a comma, assigned as a string constant would be. After each, READ counts the DATA element
;; and goes on to the next line's DATA at the end of a line; INPUT reads another line.
;; In: INBUFF = the text, CIX = the index of the value, TOKEN_OFFSET = the offset of the variable's token, READ_FLAG
;;   = <READ_FROM_DATA> for READ, 0 for INPUT
;; Out: INBUFF = LBUFF, INPUT_IOCB = 0
;; Errors: 8 (ERR_INPUT) for a value that is not a number read into a numeric variable
;; Uses: A, X, Y, CIX, ZTEMP1, DATA_ELEMENT, VALUE_TYPE, ARGUMENT_INDEX, OPERATOR_INDEX
INPUT_ITEM = $B335

;; Stops the program, as STOP does, when BREAK was pressed while INPUT waited: rev. A's own routine for INPUT.
;; Uses: A, Y
INPUT_CHECK_BREAK = $B34E

INPUT_BREAK = $B354

INPUT_NOT_NUMBER = $B357

INPUT_STRING = $B35E

INPUT_STRING_LENGTH = $B36C

INPUT_STRING_ASSIGN = $B378

INPUT_NEXT_ITEM = $B389

INPUT_NEXT_VARIABLE = $B39C

INPUT_DONE = $B3A1

INPUT_MORE = $B3A9

INPUT_AFTER_COMMA = $B3B1

;; PRINT (or ?): writes numbers and strings to the screen, or to a file: PRINT [#iocb{,|;}] [item {,|;} ...].
;;
;; A number is written as FASC writes it, with at most nine significant digits: a tenth is dropped, not rounded. A
;; string is written as it is. A ";" writes nothing; a "," moves on to the next tab stop, a multiple of PTABW at
;; least two columns on, writing spaces. Unless the statement ends with a "," or ";", an EOL follows. With #, the
;; output goes to that IOCB, and the separator after the number is an item like any other: "," writes spaces
;; there too.
;;
;; Rev. A writes all ten digits FASC gives. It decides on the EOL by the byte before the statement's end, which is
;; the last byte of a constant when the statement ends with one, so that a number whose last byte is $12 or $15
;; (PRINT 1.00000015) ends the line without an EOL; rev. B looks at the token after each separator instead.
;;
;; The column counts from the statement's start, not the screen's, and LPRINT comes here with IOCB 7.
;; Out: OUTPUT_IOCB = 0
;; Errors: CIO's, from the output
;; Uses: A, X, Y, FR0, CIX, INBUFF, PRINT_COLUMN, TAB_STOP, VALUE_TYPE, ARGUMENT_INDEX, OPERATOR_INDEX
;; See: <PRINT_CHARACTER>, <STATEMENT_LPRINT>
STATEMENT_PRINT = $B3B6

PRINT_ITEM = $B3BE

PRINT_NUMBER = $B3E2

PRINT_NUMBER_LOOP = $B3E9

PRINT_STRING = $B3F8

PRINT_STRING_LOOP = $B3FF

PRINT_STRING_CHARACTER = $B407

PRINT_STRING_OUTPUT = $B413

PRINT_COMMA = $B419

PRINT_PAD = $B429

PRINT_IOCB = $B437

PRINT_SEPARATOR = $B441

PRINT_END_LINE = $B446

PRINT_DONE = $B458

;; Prints a character for PRINT, with bit 7 cleared, counting it in PRINT_COLUMN for the commas' tab stops.
;;
;; Bit 7 is cleared because FASC marks the last character of a number's text with it.
;; In: A = the character, OUTPUT_IOCB = the IOCB to write
;; Uses: A, X, Y, PRINT_COLUMN, IOCB_NUMBER
;; Entry: PRINT_CHARACTER_UNMASKED = prints A as it is, for a string's characters, which may be inverse
;; See: <PUT_CHARACTER>
PRINT_CHARACTER = $B45D

PRINT_CHARACTER_UNMASKED = $B45F

;; LPRINT: prints its items on the printer: LPRINT items, as PRINT does.
;;
;; Opens IOCB 7 on "P:" for writing, makes it the output IOCB, runs PRINT on the rest of the statement and closes the
;; IOCB again. PRINT puts the output back on the screen as it ends.
;; Errors: those of opening P: and of PRINT's items
;; See: <STATEMENT_PRINT>, <LPRINT_DEVICE>
STATEMENT_LPRINT = $B464

;; The printer's device name, which LPRINT opens.
LPRINT_DEVICE = $B480

;; LIST: lists the program, or part of it: LIST [file,] [first [, last]].
;;
;; With no line numbers, every line is listed; with one, that line; with two, the lines from the first to the last.
;; A string first argument names a file or device ("P:" for the printer, "C:" for the cassette), which is opened on
;; IOCB 7 for writing and gets the listing instead of the screen; a listing to a file can be read back by ENTER.
;; BREAK stops the listing. While listing, DSPFLG is set, so that the control characters in strings and REMs show as
;; characters instead of moving the cursor.
;;
;; Listing moves STMCUR through the program, so LIST first pushes a GOSUB entry for itself (<PUSH_GOSUB>), and ends by
;; going to RETURN (<STATEMENT_RETURN>), which finds LIST's line again and goes on after the statement.
;; Errors: 3 (ERR_VALUE) or 7 (ERR_NUMBER_TOO_BIG) for a line number that is out of range, 2 (ERR_MEMORY) when the
;;   run-time stack can't grow, and those of opening the file
;; See: <LIST_LINE>
STATEMENT_LIST = $B483

LIST_ARGUMENTS = $B49B

LIST_LINE_NUMBERS = $B4B5

LIST_SET_LAST = $B4C7

LIST_FIND_FIRST = $B4CF

LIST_LOOP = $B4D2

LIST_THIS_LINE = $B4EA

LIST_DONE = $B4FB

LIST_RETURN = $B506

;; Finds an entry in a name table, by its number.
;;
;; Each entry of the table is NAME_OFFSET bytes of something else (the statement name table's syntax rule address),
;; then a name whose last character has bit 7 set. Entries are counted from 0.
;; In: A/Y = the table's address, high and low, X = the bytes before each entry's name, ENTRY_NUMBER = the entry
;; Out: NAME_POINTER = the entry's name
;; Uses: A, Y, NAME_OFFSET, ENTRY_NUMBER
;; Keeps: X
;; See: <LIST_PRINT_NAME>
LIST_FIND_NAME = $B50C

LIST_FIND_NAME_LOOP = $B511

LIST_FIND_NAME_SKIP = $B517

LIST_FIND_NAME_NEXT = $B51E

;; Moves NAME_POINTER on by Y bytes.
;; In: Y = the bytes
;; Out: NAME_POINTER = moved on
;; Uses: A, Y
;; Entry: LIST_SET_NAME_POINTER = sets NAME_POINTER to A/Y, high and low
LIST_ADVANCE_NAME = $B525

LIST_SET_NAME_POINTER = $B530

;; Prints the name or message at NAME_POINTER, which ends with a character that has bit 7 set.
;;
;; Each character is printed with bit 7 cleared, except EOL, which is printed as it is and ends the name (the end of
;; a line's name in the operator name table). A character of $00 or $80 is not printed, so an empty name prints
;; nothing.
;; In: NAME_POINTER = the name, OUTPUT_IOCB = the IOCB to write
;; Out: A = the name's last character, bit 7 set
;; Uses: X, Y, LIST_COUNT, IOCB_NUMBER
;; See: <PUT_CHARACTER>
LIST_PRINT_NAME = $B535

LIST_PRINT_NAME_LOOP = $B539

LIST_PRINT_NAME_PUT = $B548

LIST_PRINT_NAME_NEXT = $B54B

;; Prints the name at NAME_POINTER with a space before and after it, as an operator that is a word lists.
;; In: NAME_POINTER = the name, OUTPUT_IOCB = the IOCB to write
;; Uses: A, X, Y, LIST_COUNT, IOCB_NUMBER
;; Entry: LIST_NAME_SPACE = prints only the space after it, as a line number or a statement's name lists
;; See: <LIST_PRINT_NAME>
LIST_SPACED_NAME = $B54F

LIST_NAME_SPACE = $B554

;; Lists the line at STMCUR: its number, a space, and its statements.
;;
;; The listing ends with an EOL, which is the name of the line's last token, TOKEN_LINE_END.
;; In: STMCUR = the line, OUTPUT_IOCB = the IOCB to write
;; Uses: A, X, Y, FR0, INBUFF, NAME_POINTER, NAME_OFFSET, ENTRY_NUMBER, LIST_COUNT, LINE_LENGTH, NEXT_STATEMENT,
;;   TOKEN_OFFSET, VALUE_TYPE, VALUE_NUMBER, IOCB_NUMBER
;; Entry: LIST_STATEMENTS = lists only the statements, for the immediate line
;; See: <LIST_STATEMENT>
LIST_LINE = $B55C

LIST_STATEMENTS = $B578

LIST_STATEMENTS_LOOP = $B57F

;; Lists the statement at TOKEN_OFFSET in the line at STMCUR: its name, a space, and its tokens as text.
;;
;; An implied LET lists without a name. REM, DATA and a line with a syntax error (TOKEN_ERROR) keep their text as it
;; was typed, which is printed as it is; every other statement's tokens are turned back into text: a variable's name,
;; from the variable name table; a numeric constant, as FASC writes it; a string constant, in quotes; an operator's or
;; a function's name, from the operator name table. An operator that is a word (NOT, AND, TO, THEN...) has a space
;; on each side. The ( that follows an array variable is not printed, as the array's name ends with its own (.
;;
;; The statement ends where the next begins (NEXT_STATEMENT): <LIST_TOKEN> returns from this routine there.
;; In: STMCUR = the line, TOKEN_OFFSET = the statement's token, NEXT_STATEMENT = the next statement's offset,
;;   OUTPUT_IOCB = the IOCB to write
;; Uses: A, X, Y, FR0, INBUFF, NAME_POINTER, NAME_OFFSET, ENTRY_NUMBER, LIST_COUNT, TOKEN_OFFSET, VALUE_TYPE,
;;   VALUE_NUMBER, IOCB_NUMBER
;; See: <LIST_STATEMENT_NAME>, <LIST_FIND_NAME>
LIST_STATEMENT = $B590

LIST_STATEMENT_TEXT = $B5A5

LIST_TOKENS = $B5AE

LIST_NOT_VARIABLE = $B5CD

LIST_TOKEN_NAME = $B5E3

LIST_STRING = $B5E9

LIST_STRING_LOOP = $B5F7

LIST_STRING_END = $B601

LIST_OPERATOR = $B609

;; Reads the statement's next token, for the lister, or ends the statement's listing.
;;
;; When the statement has no more tokens, this returns from the routine that called the routine that called it: from
;; <LIST_STATEMENT>.
;; In: STMCUR = the line, TOKEN_OFFSET = the last token read, NEXT_STATEMENT = the end of the statement
;; Out: A = the token, Y = TOKEN_OFFSET, the token's offset, negative = the token's bit 7
;; Entry: LIST_TOKEN = reads the token at TOKEN_OFFSET again
LIST_NEXT_TOKEN = $B62F

LIST_TOKEN = $B631

LIST_TOKEN_END = $B63A

;; Prints a statement's name, from the statement name table, and a space.
;;
;; The error report prints "ERROR-" and its spaces this way, as TOKEN_ERROR's name.
;; In: A = the statement's token, OUTPUT_IOCB = the IOCB to write
;; Uses: A, X, Y, NAME_POINTER, NAME_OFFSET, ENTRY_NUMBER, LIST_COUNT, IOCB_NUMBER
;; See: <STATEMENT_NAMES>
LIST_STATEMENT_NAME = $B63D

;; FOR: starts a loop: FOR var = start TO limit [STEP step], which NEXT closes.
;;
;; The variable is assigned the start, then the limit and the step (1 when there is no STEP) are pushed on the
;; run-time stack with a header: the variable's token, the line's number and the offset of the FOR statement's
;; token, so that NEXT can come back after it. The limit is at offset 0 of the 12 bytes, the step at offset 6.
;;
;; A loop already on the stack for the same variable is taken off first, with every entry above it, so that leaving a
;; loop by GOTO and starting it again does not fill the stack. The search stops at the first GOSUB entry: a loop
;; outside the subroutine stays.
;; Errors: 2 (ERR_MEMORY) when the run-time stack can't grow, and those of the expressions
;; See: <FIND_FOR_ENTRY>, <PUSH_RUNSTACK_HEADER>
STATEMENT_FOR = $B64B

FOR_PUSH_STEP = $B67B

;; Pushes a run-time stack entry's header: a token, the current line's number, and the offset of the statement's
;; token.
;;
;; GOSUB and the other statements that RETURN goes back to (ON ... GOSUB, LIST and READ) push 0; RETURN tells them
;; apart by the statement's own token. FOR pushes its variable's token.
;; In: A = the token, STMCUR = the line, STATEMENT_OFFSET = the offset just after the statement's token
;; Out: RUNSTACK_ENTRY = the header
;; Uses: A, X, Y
;; Errors: 2 (ERR_MEMORY) when the run-time stack can't grow
;; See: <PUSH_RUNSTACK>, <STATEMENT_POP>
PUSH_RUNSTACK_HEADER = $B683

;; GOSUB: calls a subroutine: GOSUB line, which RETURN ends.
;;
;; Pushes a GOSUB entry on the run-time stack, then goes to the line as GOTO does. When the line is not found, the
;; entry stays on the stack.
;; Errors: 12 (ERR_LINE_NOT_FOUND), 2 (ERR_MEMORY) when the run-time stack can't grow, and those of the expression
;; See: <PUSH_GOSUB>, <STATEMENT_RETURN>
STATEMENT_GOSUB = $B6A0

;; GOTO and GO TO: goes to a line: GOTO line, where the line may be any expression.
;; Errors: 12 (ERR_LINE_NOT_FOUND), 3 (ERR_VALUE) or 7 (ERR_NUMBER_TOO_BIG) for a line number out of range
;; Entry: GO_TO_FR0_LINE = goes to the line in FR0, for ON
STATEMENT_GOTO = $B6A3

GO_TO_FR0_LINE = $B6A6

;; Goes to a line: runs the program from its first statement.
;;
;; Called by a statement, which jumps here: the return address into the execution loop is dropped, and the loop starts
;; again at the line (<EXECUTE_LINE>). When the line is not found, STMCUR goes back to the line being run, so that the
;; error report names it.
;; In: LINE_NUMBER = the line
;; Errors: 12 (ERR_LINE_NOT_FOUND)
;; See: <FIND_LINE>
GO_TO_LINE = $B6AE

GO_TO_LINE_NOT_FOUND = $B6B8

;; Puts STMCUR back where it was before the last line search.
;; In: STMCUR_SAVE = STMCUR before the search
;; Out: STMCUR = it
;; Uses: A
;; Keeps: X, Y
;; See: <FIND_LINE>
RESTORE_STMCUR = $B6BE

;; Pushes a GOSUB entry for the statement being run, so that RETURN can come back to it.
;;
;; GOSUB, LIST and READ push one; RETURN pops it and goes back to the statement whose token the entry holds.
;; In: TOKEN_OFFSET = just past the statement's token
;; Out: RUNSTACK_ENTRY = the new entry
;; Uses: A, X, Y, STATEMENT_OFFSET
;; Errors: 2 (ERR_MEMORY) when the run-time stack meets MEMTOP
;; Entry: PUSH_GOSUB_SAVED = with STATEMENT_OFFSET already set
;; See: <STATEMENT_POP>, <STATEMENT_RETURN>
PUSH_GOSUB = $B6C7

PUSH_GOSUB_SAVED = $B6CA

;; NEXT: adds a FOR loop's step to its variable, and goes back to just after the FOR while the limit isn't passed.
;;
;; NEXT var pops the run-time stack until it finds var's FOR entry, dropping the entries of inner loops above it.
;; The step is added to the variable; with a positive step (or 0) the loop goes on while the variable is at most
;; the limit, with a negative step while it is at least the limit. To go on, the entry is pushed back (its bytes are
;; still there) and the program goes on from the statement after the FOR, which must still be a FOR there. When the
;; loop ends, the entry stays popped and the program goes on after NEXT.
;; In: TOKEN_OFFSET = NEXT's variable's token
;; Errors: 11 (ERR_FP_OVERFLOW), 13 (ERR_NO_FOR) when the stack runs out or a GOSUB entry comes first,
;;   15 (ERR_LINE_DELETED) when the FOR's line is gone or no longer holds the FOR
;; See: <STATEMENT_FOR>, <FIND_FOR_ENTRY>
STATEMENT_NEXT = $B6CF

NEXT_FIND = $B6D5

NEXT_UP = $B701

NEXT_DONE = $B708

NEXT_LOOP = $B709

NEXT_NO_FOR = $B716

;; RETURN: goes back to the statement after the GOSUB that called the subroutine.
;;
;; RETURN pops the run-time stack down to the first GOSUB entry, dropping the FOR entries of loops left inside the
;; subroutine, and goes on from the statement after the one that pushed it: a GOSUB or ON ... GOSUB, or LIST or READ,
;; which push a GOSUB entry while they search the program and come back through RETURN when done.
;; Errors: 16 (ERR_RETURN) when the stack has no GOSUB entry, 15 (ERR_LINE_DELETED) when the GOSUB's line is gone or
;;   no longer holds a GOSUB, ON, LIST or READ at the entry's place
;; See: <STATEMENT_POP>, <RETURN_TO_ENTRY>
STATEMENT_RETURN = $B719

RETURN_DONE = $B733

RETURN_NO_GOSUB = $B734

;; Finds the statement that pushed the run-time stack entry just popped, to go on from the one after it.
;;
;; The next statement's offset comes from the byte before the statement's token. The caller checks the token.
;; In: LINE_NUMBER = the entry's line, RETURN_OFFSET = the offset of the statement's token in it
;; Out: STMCUR = the line, LINE_LENGTH = its length, NEXT_STATEMENT = the offset of the statement after,
;;   A = the statement's token, Y = RETURN_OFFSET
;; Uses: X, STMCUR_SAVE
;; Errors: 15 (ERR_LINE_DELETED) when the line is gone
RETURN_TO_ENTRY = $B737

;; Raises error 15 (ERR_LINE_DELETED), with STMCUR back on the line being run, for RETURN and NEXT.
;; Errors: 15 (ERR_LINE_DELETED)
RETURN_LINE_DELETED = $B747

;; RUN: runs the program from its first line, after loading it when a file is named.
;;
;; RUN "D:NAME" loads the program as LOAD does and then runs it. The run state is reset first (DATA, TRAP, the
;; trigonometry in radians, the sound off, IOCBs 1-7 closed), and the variables are cleared as CLR clears them. With
;; no program, it goes back to READY.
;; In: TOKEN_OFFSET = just past RUN's token
;; Errors: those of LOAD (<LOAD_AND_RUN>)
;; See: <STATEMENT_CLR>, <RESET_RUN_STATE>
STATEMENT_RUN = $B74D

RUN_PROGRAM = $B755

;; CLR: clears every variable, frees the strings and arrays, and empties the run-time stack.
;;
;; Numbers become 0, and strings and arrays lose their DIMensions, so they must be DIMensioned again. READ starts
;; again from the program's first DATA.
;; Uses: A, X, Y, ZTEMP1
;; See: <CLEAR_VARIABLES>, <EMPTY_RUNSTACK>
STATEMENT_CLR = $B766

;; Goes back to READY, closing the IOCBs, for RUN with no program and CONT with nothing to continue.
RUN_READY = $B775

;; IF: runs the rest of the line, or goes to a line, when an expression isn't 0.
;;
;; IF aexp THEN statements runs the statements after THEN when aexp isn't 0; IF aexp THEN lineno goes to the line.
;; When aexp is 0, the rest of the line is skipped, whatever follows THEN.
;; In: TOKEN_OFFSET = the expression's first token
;; Errors: those of the expression, and of GOTO (<STATEMENT_GOTO>) for a line number
STATEMENT_IF = $B778

IF_DONE = $B787

IF_FALSE = $B788

;; END: stops the program, closing its files and turning off its sound, and goes back to READY.
;;
;; The line is kept in STOPLN, so CONT goes on from the next line.
;; See: <KEEP_STOP_LINE>
STATEMENT_END = $B78D

;; STOP: stops the program with STOPPED AT LINE n, leaving its files open and its sound on, so CONT can go on.
;;
;; BREAK stops the program here too. In the immediate line, only STOPPED is printed.
;; See: <KEEP_STOP_LINE>, <STATEMENT_CONT>
STATEMENT_STOP = $B793

;; Keeps the line being run in STOPLN, for CONT, and sends input and output back to the editor's IOCB 0.
;;
;; The immediate line isn't kept.
;; Out: STOPLN = the line number, unless STMCUR is the immediate line
;; Uses: A, Y, INPUT_IOCB, OUTPUT_IOCB
;; Entry: KEEP_STOP_LINE_IO = only sends input and output back to IOCB 0
KEEP_STOP_LINE = $B7A7

KEEP_STOP_LINE_IO = $B7B3

;; "STOPPED ", which BASIC prints when STOP or BREAK stops the program, its last character with bit 7 set.
;;
;; Rev. A keeps it here, beside STOP; the later revisions keep it after the statement name table.
STOPPED_MESSAGE = $B7B6

;; CONT: goes on with the program from the line after the one where it stopped.
;;
;; The rest of the stopped line isn't run. When that line has been deleted, the line after it is taken as the
;; stopped line, and CONT goes on from the one after that. With no line after it, CONT goes back to READY. In a
;; program, CONT does nothing but send input and output back to IOCB 0.
;; In: STOPLN = the line where the program stopped
;; See: <STATEMENT_STOP>, <STATEMENT_END>
STATEMENT_CONT = $B7BE

;; TRAP: sets the line that an error goes to.
;;
;; TRAP lineno sends the next error to that line, where PEEK(195) is its number; the trap is then cleared, so it is
;; set again with another TRAP. A line from 32768 up (TRAP 40000) turns the trap off.
;; In: TOKEN_OFFSET = the line number's expression
;; Out: TRAP_LINE = the line
;; Errors: 3 (ERR_VALUE) when it isn't from 0 to 65535
;; See: <HANDLE_ERROR>
STATEMENT_TRAP = $B7E1

;; ON: goes to, or calls, the line that a number picks from a list.
;;
;; ON aexp GOTO lineno,lineno... goes to the aexp'th line of the list, and ON aexp GOSUB... calls it as GOSUB does.
;; An aexp of 0, or more than the list holds, goes on with the next statement. Only the line numbers up to the one
;; picked are evaluated.
;; In: TOKEN_OFFSET = aexp's first token
;; Errors: 7 (ERR_NUMBER_TOO_BIG) when aexp or a line number is from 32768 to 65535; otherwise 3 (ERR_VALUE) when
;;   aexp isn't from 0 to 255 or a line number is negative or beyond 65535; 12 (ERR_LINE_NOT_FOUND); 2 (ERR_MEMORY)
;;   for the GOSUB entry
;; See: <STATEMENT_GOTO>, <STATEMENT_GOSUB>
STATEMENT_ON = $B7ED

ON_SET_COUNT = $B803

ON_SKIP = $B807

ON_GO = $B814

ON_DONE = $B817

;; Finds a line by its number and sets it up to run from its first statement.
;; In: LINE_NUMBER = the line
;; Out: STMCUR = the line, or the first after it, LINE_LENGTH = its length, NEXT_STATEMENT = its first statement,
;;   carry = set when the line isn't there, STMCUR_SAVE = STMCUR before
;; Uses: A, Y
;; Entry: START_LINE = sets up the line already at STMCUR
;; See: <FIND_LINE>
START_LINE_NUMBER = $B818

START_LINE = $B81B

;; Pops the run-time stack down to a variable's FOR entry, for FOR, which replaces it.
;;
;; The entry found is popped with every entry above it, BASIC_MEMTOP left at its start. When a GOSUB entry or the
;; stack's bottom comes first, the stack is left as it was.
;; In: A = the variable's token
;; Out: BASIC_MEMTOP = where the FOR entry was, or as it was, RUNSTACK_ENTRY = BASIC_MEMTOP as it was
;; Uses: A, X, Y, FOR_VARIABLE, LINE_NUMBER, RETURN_OFFSET
FIND_FOR_ENTRY = $B825

FIND_FOR_ENTRY_LOOP = $B82A

FIND_FOR_ENTRY_NONE = $B837

FIND_FOR_ENTRY_DONE = $B840

;; POP: pops the run-time stack's top entry, forgetting the last GOSUB or FOR.
;;
;; As POP, it lets a program leave a subroutine or loop without RETURN or NEXT. NEXT and RETURN pop entries with it.
;; The entry's bytes stay above BASIC_MEMTOP, so a FOR entry's limit and step can still be read.
;; Out: carry = set when the stack is empty, A = the entry's token, zero = set for a GOSUB entry,
;;   LINE_NUMBER = the line that pushed it, RETURN_OFFSET = the offset of the statement's token there,
;;   BASIC_MEMTOP = the entry's start (a FOR entry's limit)
;; Uses: X, Y
STATEMENT_POP = $B841

STATEMENT_POP_ENTRY = $B84F

STATEMENT_POP_DONE = $B870

;; Pops bytes off the run-time stack, for POP: rev. A's own routine, where the later revisions call CLOSE_SPACE_A.
;; In: A = the bytes
;; Out: BASIC_MEMTOP = A bytes lower, X = 0, Y = 0
;; Uses: A, SPACE_SIZE, MOVE_LENGTH, MOVE_FROM, MOVE_TO, APPMHI
POP_RUNSTACK = $B872

;; Pushes space for an entry on the run-time stack.
;; In: A = the entry's size
;; Out: RUNSTACK_ENTRY = the entry, BASIC_MEMTOP = above it
;; Uses: A, X, Y
;; Errors: 2 (ERR_MEMORY) when it would reach MEMTOP
PUSH_RUNSTACK = $B878

;; Sets RUNSTACK_ENTRY to the run-time stack's top.
;; Out: RUNSTACK_ENTRY = BASIC_MEMTOP
;; Uses: X
;; Keeps: A, Y
MARK_RUNSTACK_ENTRY = $B881

;; Keeps the offset of the statement being run, for the run-time stack entry it will push.
;; Out: STATEMENT_OFFSET = TOKEN_OFFSET, just past the statement's token
;; Uses: Y
;; Keeps: A, X
SAVE_STATEMENT_OFFSET = $B88A

;; Copies a number from the zero page into the run-time stack's new entry, for FOR's limit and step.
;; In: X = the number's address, Y = its offset in the entry, RUNSTACK_ENTRY = the entry
;; Out: X, Y = past it
;; Uses: A, LOOP_COUNT
COPY_TO_RUNSTACK = $B88F

COPY_TO_RUNSTACK_LOOP = $B893

;; Copies a number from a popped FOR entry into FR1, for NEXT.
;; In: Y = its offset: FOR_LIMIT or FOR_STEP, BASIC_MEMTOP = the entry's values
;; Out: FR1 = the number
;; Uses: A, X, Y, LOOP_COUNT
COPY_FROM_RUNSTACK = $B89E

COPY_FROM_RUNSTACK_LOOP = $B8A4

;; Empties the run-time stack and frees the string and array area, both of which start at STARP.
;; Out: RUNSTK, BASIC_MEMTOP, APPMHI = STARP
;; Uses: A
EMPTY_RUNSTACK = $B8AF

;; Clears every entry in the variable value table: a number to 0, and a string or an array to undimensioned.
;;
;; Each entry keeps its type and number; its six bytes of value are zeroed, and its VALUE_DIMENSIONED bit cleared.
;; Uses: A, X, Y, ZTEMP1
CLEAR_VARIABLES = $B8C0

CLEAR_VARIABLES_LOOP = $B8C8

CLEAR_VARIABLES_ENTRY = $B8D5

CLEAR_VARIABLES_VALUE = $B8E3

;; Resets what a program leaves behind, for RUN, NEW and the warm start: DATA, the error, STOPLN, TRAP, DEG,
;; BREAK, the sound and the IOCBs.
;; Out: DATA_ELEMENT, DATA_LINE, ERROR_NUMBER, STOPLN, DEGFLG = 0, TRAP_LINE+1 = $FF (no TRAP),
;;   BRKKEY = $FF (no BREAK)
;; Uses: A, X, Y, IOCB_NUMBER
;; See: <SILENCE_CLOSE_ALL>
RESET_RUN_STATE = $B8F8

;; Asks whether the statement being run has nothing left but its end.
;; In: TOKEN_OFFSET = the next token
;; Out: carry = set when TOKEN_OFFSET is at the statement's end token, or past it
;; Uses: X
;; Keeps: A, Y
AT_STATEMENT_END = $B910

;; Raises error 21, LOAD file error: the file LOAD read is not a saved program.
;; Errors: 21 (ERR_LOAD_FILE)
LOAD_FILE_ERROR = $B916

;; Raises error 20, device number larger than 7 or equal to 0, for an IOCB after #.
;; Errors: 20 (ERR_DEVICE_NUMBER)
DEVICE_NUMBER_ERROR = $B918

;; Raises error 19, LOAD program too long: the program would reach MEMTOP.
;; Errors: 19 (ERR_LOAD_TOO_LONG)
LOAD_TOO_LONG_ERROR = $B91A

;; Raises error 18, invalid string character: VAL's string doesn't start with a number.
;; Errors: 18 (ERR_INVALID_STRING)
INVALID_STRING_CHARACTER_ERROR = $B91C

;; ERROR: raises error 17, garbage error, for a line stored with a syntax error.
;;
;; The line editor keeps a line it can't tokenize, after the TOKEN_ERROR token, so that it can be listed and fixed;
;; running it is the error.
;; Errors: 17 (ERR_GARBAGE)
STATEMENT_ERROR = $B91E

;; Raises error 16, RETURN error: a RETURN without a matching GOSUB.
;; Errors: 16 (ERR_RETURN)
RETURN_ERROR = $B920

;; Raises error 15, GOSUB or FOR line deleted: RETURN or NEXT can't find the line their entry came from.
;; Errors: 15 (ERR_LINE_DELETED)
LINE_DELETED_ERROR = $B922

;; Raises error 14, line too long: the line's tokens, or the syntax checker's stack, overflow.
;; Errors: 14 (ERR_LINE_TOO_LONG)
LINE_TOO_LONG_ERROR = $B924

;; Raises error 13, no matching FOR statement: a NEXT without its FOR.
;; Errors: 13 (ERR_NO_FOR)
NO_MATCHING_FOR_ERROR = $B926

;; Raises error 12, line not found: GOTO, GOSUB, THEN or TRAP's line doesn't exist.
;; Errors: 12 (ERR_LINE_NOT_FOUND)
LINE_NOT_FOUND_ERROR = $B928

;; Raises error 11, floating point overflow/underflow: a result out of range, or a divide by zero.
;; Errors: 11 (ERR_FP_OVERFLOW)
FLOATING_POINT_OVERFLOW_ERROR = $B92A

;; Raises error 10, argument stack overflow: an expression too complex.
;; Errors: 10 (ERR_STACK_OVERFLOW)
ARGUMENT_STACK_OVERFLOW_ERROR = $B92C

;; Raises error 9, array or string DIM error: a size or subscript out of range, or a DIM missing or repeated.
;; Errors: 9 (ERR_DIM)
DIM_ERROR = $B92E

;; Raises error 8, input statement error: INPUT or READ found no number for a numeric variable.
;; Errors: 8 (ERR_INPUT)
INPUT_STATEMENT_ERROR = $B930

;; Raises error 7, number greater than 32767: a value from 32768 to 65535 where one up to 32767 is needed.
;; Errors: 7 (ERR_NUMBER_TOO_BIG)
NUMBER_TOO_BIG_ERROR = $B932

;; Raises error 6, out of data: READ ran past the last DATA.
;; Errors: 6 (ERR_OUT_OF_DATA)
OUT_OF_DATA_ERROR = $B934

;; Raises error 5, string length error: beyond the string's DIMensioned length.
;; Errors: 5 (ERR_STRING_LENGTH)
STRING_LENGTH_ERROR = $B936

;; Raises error 4, too many variables: a 129th variable name.
;; Errors: 4 (ERR_TOO_MANY_VARIABLES)
TOO_MANY_VARIABLES_ERROR = $B938

;; Raises error 3, value error: a value out of the range it must be in.
;; Errors: 3 (ERR_VALUE)
VALUE_ERROR = $B93A

;; Raises error 2, memory insufficient: no room for a line, a variable, an array or a stack entry.
;; Errors: 2 (ERR_MEMORY)
MEMORY_INSUFFICIENT_ERROR = $B93C

;; Handles the error in ERROR_NUMBER: goes to TRAP's line, or reports it and goes back to the line editor.
;;
;; STOPLN is set to the line being run, for CONT. With a TRAP set, the trap is taken once: TRAP is cleared, the
;; error's number is kept in ERRSAV (for PEEK(195)), and the program goes on at TRAP's line, as GOTO would. Without
;; one, BASIC prints "ERROR-" and the number, and for a program line "AT LINE" and its number, then reads the next
;; line without printing READY. CIO's errors come here with its status, 128 up, as the number.
;; In: ERROR_NUMBER = the error
;; Errors: 12 (ERR_LINE_NOT_FOUND) when TRAP's line doesn't exist, which is then reported, as TRAP is cleared
;; See: <STATEMENT_TRAP>, <CHECK_IO_STATUS>
HANDLE_ERROR = $B940

HANDLE_ERROR_REPORT = $B961

;; Ends an error's or STOP's message: prints " AT LINE" and the line's number for a program line, then goes back to
;; the line editor.
;;
;; Clears ERROR_NUMBER for the next error, and from rev. B takes INPUT and PRINT back to the screen and keyboard
;; again, as <KEEP_STOP_LINE> has already done in every revision.
;; In: STMCUR = the line that was being run
;; See: <HANDLE_ERROR>, <STATEMENT_STOP>
REPORT_AT_LINE = $B974

REPORT_AT_LINE_DONE = $B992

;; Prints a 16-bit integer, through the output IOCB.
;;
;; It also uses what <FloatingPoint:FASC> uses.
;; In: FR0 = the integer, low byte first
;; Out: INBUFF = the text's first character, LBUFF or the byte after it
;; Uses: A, X, Y, FR0, LBUFF, NAME_POINTER, LIST_COUNT
PRINT_INTEGER = $B99C

;; " AT LINE ", ending with bit 7 set as a name does.
AT_LINE_MESSAGE = $B9AE

;; SETCOLOR: sets a colour register: SETCOLOR aexp1, aexp2, aexp3.
;;
;; aexp1 is the register, 0-4, for COLOR0 to COLOR4, the OS's shadows of the playfield and background colours;
;; aexp2 is the hue and aexp3 the luminance, stored as hue * 16 + luminance. Only the register is checked: the hue
;; and luminance are taken modulo 256 and may run into each other.
;; In: TOKEN_OFFSET = the first expression's token
;; Errors: 3 (ERR_VALUE) when the register is above 4, 7 (ERR_NUMBER_TOO_BIG) when it is from 32768
;; See: <STATEMENT_COLOR>
STATEMENT_SETCOLOR = $B9B7

SETCOLOR_VALUE_ERROR = $B9DA

;; SOUND: plays a note on one of POKEY's channels: SOUND aexp1, aexp2, aexp3, aexp4.
;;
;; aexp1 is the voice, 0-3; aexp2 the pitch, the channel's frequency divider (0-255, higher is lower); aexp3 the
;; distortion, 0-14 in even numbers, 10 for a pure tone; aexp4 the volume, 0-15, 0 for silence. The note plays until
;; another SOUND to the voice, or END, which silences them all. Every SOUND sets AUDCTL to 0 (the 64 kHz clock, the
;; channels apart) and takes SKCTL out of the cassette's two-tone mode, without updating its shadow SSKCTL.
;; In: TOKEN_OFFSET = the first expression's token
;; Errors: 3 (ERR_VALUE) when the voice is above 3, 7 (ERR_NUMBER_TOO_BIG) when it is from 32768
STATEMENT_SOUND = $B9DD

;; POSITION: moves the screen's cursor: POSITION aexp1, aexp2.
;;
;; aexp1 is the column, kept as 16 bits for the 320-dot graphics mode, aexp2 the row, 0-255. Nothing moves on the
;; screen until the next PRINT, PUT or GET. DRAWTO, PLOT and LOCATE read their coordinates through it.
;; In: TOKEN_OFFSET = the first expression's token
;; Out: COLCRS = the column, ROWCRS = the row
;; Errors: 3 (ERR_VALUE) when the row is above 255, 7 (ERR_NUMBER_TOO_BIG) when it is from 32768
STATEMENT_POSITION = $BA16

;; COLOR: chooses the colour PLOT and DRAWTO draw with: COLOR aexp.
;;
;; In a graphics mode it is the colour register's number; in a text mode, the character drawn. It is taken modulo
;; 256.
;; In: TOKEN_OFFSET = the expression's token
;; Out: PLOT_COLOR = the colour
STATEMENT_COLOR = $BA29

;; DRAWTO: draws a line from the last point drawn to a point: DRAWTO aexp1, aexp2.
;;
;; The point is the column and row, as for POSITION. The line is drawn in COLOR's colour by the screen's DRAWTO
;; command, through IOCB 6, which GRAPHICS opened; ICAX1 is set to $0C and ICAX2 to 0 for it, as the OS asks.
;; In: TOKEN_OFFSET = the first expression's token
;; Errors: those of <STATEMENT_POSITION>, and CIO's status when the screen reports one
STATEMENT_DRAWTO = $BA31

;; GRAPHICS: chooses a graphics mode: GRAPHICS aexp.
;;
;; Closes IOCB 6 and opens it again on "S:" in the mode, so that the screen handler clears the screen and sets it
;; up. aexp's low four bits are the mode; adding 16 leaves out the text window at the bottom, and adding 32 keeps the
;; screen's memory uncleared. They become ICAX2 = the number and ICAX1 = reading and writing, with the text window
;; unless 16 is set, and 32 as it is.
;; In: TOKEN_OFFSET = the expression's token
;; Errors: 3 (ERR_VALUE) when aexp is negative or beyond 65535, and CIO's status when the screen reports one (such as
;;   147, not enough memory for the mode)
;; See: <OPEN_DEVICE>
STATEMENT_GRAPHICS = $BA50

;; "S:", the screen's device name, ending with an EOL.
SCREEN_DEVICE_NAME = $BA73

;; PLOT: plots a point in COLOR's colour: PLOT aexp1, aexp2.
;;
;; The point is the column and row, as for POSITION; the colour is put through IOCB 6 there, which moves the cursor.
;; In: TOKEN_OFFSET = the first expression's token
;; Errors: those of <STATEMENT_POSITION>, and CIO's status when the screen reports one
STATEMENT_PLOT = $BA76

;; Reads a line for INPUT, showing the prompt first when it reads from the screen editor.
;;
;; Rev. A keeps it here; the later revisions keep it among the I/O routines.
;; In: INPUT_IOCB = the IOCB, PROMPT = the prompt, INBUFF = the buffer
;; Out: INBUFF = the line, ending with an EOL
;; Uses: A, X, Y, CIX, IOCB_NUMBER, IO_COMMAND
;; Errors: those of <CHECK_IO_STATUS>
;; Entry: READ_INPUT_LINE = without the prompt, for the line editor
PROMPT_INPUT_LINE = $BA89

READ_INPUT_LINE = $BA92

;; Puts a character to the output IOCB, for PRINT and LIST, calling its handler's put-byte routine directly.
;;
;; Faster than CIO: the routine is the one in the IOCB's ICPTL/ICPTH, less 1, which the OS keeps for BASIC; only the
;; auxiliary bytes are copied to the zero-page IOCB for it. A closed IOCB's routine returns CIO's status for it.
;; In: A = the character, OUTPUT_IOCB = the IOCB
;; Out: Y = the handler's status
;; Uses: A, X, IOCB_NUMBER, ICAX1Z, ICAX2Z
;; Errors: the handler's status, from 128
;; Entry: PUT_CHARACTER_IOCB = to the IOCB in X instead, for PUT and PLOT
PUT_CHARACTER = $BA9F

PUT_CHARACTER_IOCB = $BAA1

;; Calls the IOCB's handler's put-byte routine, by pushing its address less 1 and returning to it.
;; In: X = the IOCB's offset from IOCB 0, Y = the character
;; Out: Y = the handler's status
;; See: <PUT_CHARACTER>
CALL_PUT_HANDLER = $BAB8

;; Sets the CIO command and the IOCB for the next call.
;; In: A = the command, X = the IOCB, 0-7
;; Out: X = the IOCB's offset from IOCB 0, negative = clear
;; See: <SET_IOCB_NUMBER>
SET_IOCB_COMMAND = $BAC4

;; Sets the IOCB for the next CIO call.
;; In: X = the IOCB, 0-7
;; Out: X = the IOCB's offset from IOCB 0, zero = set for IOCB 0, negative = clear
;; Uses: A
SET_IOCB_NUMBER = $BAC6

;; ENTER: reads a listed program from a file, as if it were typed: ENTER filespec.
;;
;; Opens IOCB 7 on the file and makes it the line editor's input, which goes on reading lines from it until the end
;; of the file, then closes it and prints READY. The lines are added to the program in memory, replacing lines with
;; the same numbers; nothing is cleared first.
;; In: TOKEN_OFFSET = the file name's token
;; Errors: those of <OPEN_FILE_IOCB>
;; See: <CHECK_IO_STATUS_EOF>
STATEMENT_ENTER = $BACB

;; Opens IOCB 7 on a file for writing and makes it PRINT's and LIST's output, for LIST with a file name.
;; In: TOKEN_OFFSET = the file name's token
;; Out: OUTPUT_IOCB = FILE_IOCB
;; Errors: those of <OPEN_FILE_IOCB>
;; See: <STATEMENT_LIST>
OPEN_LIST_FILE = $BAD5

;; Opens IOCB 7 on the file the next expression names, closing it first, for ENTER, LOAD, SAVE and LIST.
;; In: A = the open mode (ICAX1), TOKEN_OFFSET = the file name's token
;; Out: A = FILE_IOCB, X = its offset from IOCB 0, IOCB_NUMBER = FILE_IOCB, INBUFF = LBUFF
;; Errors: those of the expression, and CIO's status when the open fails
;; See: <CIO_WITH_FILE_NAME>
OPEN_FILE_IOCB = $BADD

;; Loads a program from a file and returns, for RUN with a file name, which then runs it.
;; Inherit: <STATEMENT_LOAD>
;; See: <STATEMENT_RUN>
LOAD_AND_RUN = $BAF7

;; LOAD: replaces the program in memory with one SAVE wrote: LOAD filespec.
;;
;; Opens IOCB 7 on the file and reads the program with <LOAD_PROGRAM>, then closes the file, clears the variables
;; and prints READY.
;; In: TOKEN_OFFSET = the file name's token
;; Errors: those of <OPEN_FILE_IOCB> and <LOAD_PROGRAM>
;; See: <STATEMENT_SAVE>, <STATEMENT_CLOAD>
STATEMENT_LOAD = $BAFB

STATEMENT_LOAD_OPEN = $BAFD

;; Reads a saved program from IOCB 7, which is open: the header, then the tables.
;;
;; Each pointer from VNTP to STARP is LOMEM plus its offset in the header. LOAD_FLAG is set while the program is
;; read, so that BREAK or SYSTEM RESET starts BASIC cold rather than leave half a program. Then the variables are
;; cleared and IOCB 7 closed; to run the program, LOAD_PROGRAM returns, otherwise BASIC prints READY.
;; In: A = 0 to print READY, DEVICES_RUN to return
;; Errors: 19 (ERR_LOAD_TOO_LONG) when STARP would reach MEMTOP, 21 (ERR_LOAD_FILE) when the header's first offset
;;   isn't 0, and CIO's status when a read fails
;; See: <SAVE_PROGRAM>, <TRANSFER_TABLES>
LOAD_PROGRAM = $BB04

LOAD_PROGRAM_POINTER = $BB20

LOAD_PROGRAM_TOO_LONG = $BB38

LOAD_PROGRAM_STORE = $BB3B

LOAD_PROGRAM_READY = $BB53

LOAD_PROGRAM_NOT_SAVED = $BB56

;; SAVE: writes the program in memory to a file, tokenized, for LOAD: SAVE filespec.
;;
;; Opens IOCB 7 on the file and writes the program with <SAVE_PROGRAM>, which closes it.
;; In: TOKEN_OFFSET = the file name's token
;; Errors: those of <OPEN_FILE_IOCB>, and CIO's status when a write fails
;; See: <STATEMENT_LOAD>, <STATEMENT_CSAVE>
STATEMENT_SAVE = $BB5D

;; Writes the program to IOCB 7, which is open: the header of LOMEM to STARP less LOMEM, then the tables.
;; Out: INBUFF = VNTP, where <TRANSFER_TABLES> leaves it
;; Errors: CIO's status when a write fails
;; See: <LOAD_PROGRAM>, <TRANSFER_TABLES>
SAVE_PROGRAM = $BB62

SAVE_PROGRAM_HEADER = $BB68

;; Reads or writes the tables from VNTP to STARP through IOCB 7, then closes it.
;;
;; The length is STARP's offset in the header less 256, as the tables start after LOMEM's 256-byte token buffer.
;; In: IO_COMMAND = CGBINR or CPBINR, SAVE_HEADER = the header
;; Errors: CIO's status when the transfer fails
TRANSFER_TABLES = $BB88

;; CSAVE: writes the program to the cassette, as SAVE "C:" does but with short gaps between records: CSAVE.
;; Errors: those of <OPEN_CASSETTE> and <SAVE_PROGRAM>
;; See: <STATEMENT_CLOAD>
STATEMENT_CSAVE = $BBA4

;; CLOAD: loads a program from the cassette, as LOAD "C:" does but with short gaps between records: CLOAD.
;; Errors: those of <OPEN_CASSETTE> and <LOAD_PROGRAM>
;; See: <STATEMENT_CSAVE>
STATEMENT_CLOAD = $BBAC

;; Opens IOCB 7 on the cassette, with short gaps between records, for CLOAD and CSAVE.
;; In: A = the open mode (ICAX1)
;; Out: A = FILE_IOCB, X = its offset from IOCB 0, INBUFF = LBUFF
;; Errors: CIO's status when the open fails
OPEN_CASSETTE = $BBB6

;; "C:", the cassette's device name, ending with an EOL.
CASSETTE_DEVICE_NAME = $BBCE

;; Opens an IOCB on the device name at INBUFF, then points INBUFF back at LBUFF.
;;
;; Doesn't check the result: the caller does, with <CHECK_IO_STATUS>.
;; In: A = ICAX2, X = the IOCB, 0-7, Y = the open mode (ICAX1), INBUFF = the name, ending with an EOL
;; Out: X = the IOCB's offset from IOCB 0, INBUFF = LBUFF
;; Uses: A, Y, IO_COMMAND, IOCB_NUMBER
OPEN_DEVICE = $BBD1

;; XIO: sends any CIO command: XIO aexp1, #aexp2, aexp3, aexp4, filespec.
;;
;; aexp1 is the command, aexp2 the IOCB, aexp3 and aexp4 its two auxiliary bytes; the file name is given to the
;; handler, which may use it or not, as for the screen's FILL (XIO 18) and DOS's RENAME and DELETE.
;; In: TOKEN_OFFSET = the command's token
;; Errors: those of <STATEMENT_OPEN>
STATEMENT_XIO = $BBE5

;; OPEN: opens an IOCB on a device or file: OPEN #aexp1, aexp2, aexp3, filespec.
;;
;; aexp1 is the IOCB, 1-7; aexp2 the mode, ICAX1 (4 to read, 8 to write, 12 for both, 6 for a disk's directory, 9 to
;; append); aexp3 ICAX2, which the device may use.
;; In: TOKEN_OFFSET = the # token
;; Errors: those of <IOCB_FROM_HASH>, and CIO's status when the
;;   open fails
;; See: <STATEMENT_CLOSE>
STATEMENT_OPEN = $BBEB

STATEMENT_OPEN_COMMAND = $BBED

;; Sends the CIO command in IO_COMMAND to the IOCB with the file name the next expression gives, and checks it.
;;
;; The name's string is ended with an EOL for CIO while the command runs, and the byte after it restored.
;; In: A = ICAX1, Y = ICAX2, IO_COMMAND = the command, IOCB_NUMBER = the IOCB, TOKEN_OFFSET = the name's token
;; Out: X = the IOCB's offset from IOCB 0, INBUFF = LBUFF
;; Errors: those of the expression, and CIO's status when the command fails
CIO_WITH_FILE_NAME = $BBFB

;; CLOSE: closes an IOCB: CLOSE #aexp.
;; In: TOKEN_OFFSET = the # token
;; Errors: those of <COMMAND_HASH_IOCB>
;; See: <STATEMENT_OPEN>
STATEMENT_CLOSE = $BC1B

;; Sends a CIO command to the IOCB after # in the statement, and checks it.
;; In: A = the command, TOKEN_OFFSET = the # token
;; Out: X = the IOCB's offset from IOCB 0
;; Errors: those of <IOCB_FROM_HASH>, and CIO's status when the
;;   command fails
;; Entry: COMMAND_HASH_IOCB_CALL = with IO_COMMAND and the IOCB set, and the IOCB's offset in X
COMMAND_HASH_IOCB = $BC1D

COMMAND_HASH_IOCB_CALL = $BC22

;; STATUS: reads a device's status into a variable: STATUS #aexp, avar.
;;
;; The status is CIO's, 1 for success or an error number from 128, and is not an error itself.
;; In: TOKEN_OFFSET = the # token
;; Errors: those of <IOCB_FROM_HASH>
STATEMENT_STATUS = $BC28

;; NOTE: reads where a disk file is: NOTE #aexp, avar1, avar2.
;;
;; avar1 gets the sector, from ICAX3 and ICAX4, avar2 the byte in it, from ICAX5, for POINT to come back to.
;; In: TOKEN_OFFSET = the # token
;; Errors: those of <COMMAND_HASH_IOCB>
;; See: <STATEMENT_POINT>
STATEMENT_NOTE = $BC36

;; POINT: moves a disk file to a place NOTE gave: POINT #aexp1, aexp2, aexp3.
;;
;; aexp2 is the sector, to ICAX3 and ICAX4, aexp3 the byte in it, to ICAX5.
;; In: TOKEN_OFFSET = the # token
;; Errors: those of <COMMAND_HASH_IOCB>
;; See: <STATEMENT_NOTE>
STATEMENT_POINT = $BC4D

;; PUT: writes one byte to an IOCB: PUT #aexp1, aexp2.
;;
;; The byte is aexp2 modulo 256, put straight through the handler as PRINT's characters are.
;; In: TOKEN_OFFSET = the # token
;; Errors: those of <IOCB_FROM_HASH> and <PUT_CHARACTER>
STATEMENT_PUT = $BC72

;; GET: reads one byte from an IOCB into a variable: GET #aexp, avar.
;; In: TOKEN_OFFSET = the # token
;; Errors: those of <IOCB_FROM_HASH>, and CIO's status when
;;   the read fails
;; Entry: STATEMENT_GET_BYTE = with the IOCB set and its offset in X, for LOCATE
STATEMENT_GET = $BC7F

STATEMENT_GET_BYTE = $BC82

;; LOCATE: reads the colour or character at a point of the screen into a variable: LOCATE aexp1, aexp2, avar.
;;
;; Moves the cursor there, as POSITION does, and reads a byte from IOCB 6 as GET would, which moves it on. Unlike
;; rev. B's and C's GET, it doesn't point INBUFF at LBUFF first.
;; In: TOKEN_OFFSET = the first expression's token
;; Errors: those of <STATEMENT_POSITION>, and CIO's status when the read fails
STATEMENT_LOCATE = $BC95

;; Reads a statement's "#n": skips the # token, evaluates the IOCB's number, and finds its IOCB.
;;
;; Only the number's low byte counts, and only its low nibble picks the IOCB: #16 reaches IOCB 0 and #257 IOCB 1,
;; though IOCB_NUMBER keeps the number's low byte.
;; In: TOKEN_OFFSET = the # token
;; Out: IOCB_NUMBER = the number, X = the IOCB's offset from IOCB 0 (the number times 16), zero = IOCB 0
;; Uses: A, Y, FR0, TOKEN_OFFSET
;; Errors: 20 (ERR_DEVICE_NUMBER) for a low byte of 0, or one with bit 3 set (8 to 15, 24 to 31, ...); 3 (ERR_VALUE)
;;   or 7 (ERR_NUMBER_TOO_BIG) for a number not from 0 to 32767
;; See: <IOCB_OFFSET>
IOCB_FROM_HASH = $BC9F

;; Finds the IOCB of the number in IOCB_NUMBER.
;; In: IOCB_NUMBER = the IOCB's number
;; Out: X = the IOCB's offset from IOCB 0, the number times 16, A = X, zero = IOCB 0
;; Keeps: Y
;; Errors: 20 (ERR_DEVICE_NUMBER) for a number from 8 to 15
IOCB_OFFSET = $BCA6

IOCB_DEVICE_NUMBER_ERROR = $BCB0

;; Checks the status of the last CIO call on the IOCB in IOCB_NUMBER, and raises a CIO error as BASIC's.
;;
;; A status below 128 returns. Any error first turns DSPFLG off. BREAK (BRKABT) clears BRKKEY, leaving the break for
;; the execution loop to stop the program, and returns; but during LOAD (LOAD_FLAG set) the program is half read, and
;; BASIC starts cold. The end of the file (EOFERR) on IOCB 7 while the line editor reads (PROMPT = PROMPT_EDITOR) is
;; the end of ENTER's file: IOCB 7 is closed and BASIC says READY. Any other error closes IOCB 7 if it was the IOCB,
;; puts input and output back on the screen editor, and goes to the error handler with the status as the error's
;; number.
;; In: IOCB_NUMBER = the IOCB
;; Out: X = the IOCB's offset from IOCB 0, A = its status, or A = 0 and Y = 0 after a BREAK
;; Uses: Y
;; Errors: the status, 128 or more, as the error number; 20 (ERR_DEVICE_NUMBER) for IOCB 8 to 15
;; Entry: CHECK_STATUS = with the status in A and its negative flag
;; See: <HANDLE_ERROR>
CHECK_IO_STATUS = $BCB3

CHECK_STATUS = $BCB6

CHECK_STATUS_ERROR = $BCB9

CHECK_IO_STATUS_BREAK = $BCCB

CHECK_IO_STATUS_ERROR = $BCCC

CHECK_IO_STATUS_RAISE = $BCD2

CHECK_IO_STATUS_REPORT = $BCDB

CHECK_IO_STATUS_EOF = $BCE1

;; Closes the IOCB in IOCB_NUMBER, unless it is IOCB 0.
;; In: IOCB_NUMBER = the IOCB
;; Out: X = the IOCB's offset from IOCB 0, Y = CIO's status
;; Uses: A
;; Errors: 20 (ERR_DEVICE_NUMBER) for IOCB 8 to 15
CLOSE_IOCB = $BCF1

;; Finds the IOCB in IOCB_NUMBER and reads its status.
;; In: IOCB_NUMBER = the IOCB
;; Out: X = the IOCB's offset from IOCB 0, A = its status (ICSTA), negative = an error
;; Keeps: Y
;; Errors: 20 (ERR_DEVICE_NUMBER) for IOCB 8 to 15
IOCB_STATUS = $BCFB

IO_DONE = $BD01

;; Skips a token, then evaluates the expression after it as an integer and gives its low byte.
;;
;; For a "#n" or a statement's argument that must be from 0 to 255; numbers past 255 are not refused.
;; In: TOKEN_OFFSET = the token before the expression
;; Out: A = the integer's low byte, FR0 = the integer (2 bytes)
;; Uses: X, Y, TOKEN_OFFSET
;; Errors: 3 (ERR_VALUE) or 7 (ERR_NUMBER_TOO_BIG) for a number not from 0 to 32767
;; Entry: INTEGER_BYTE = with TOKEN_OFFSET at the expression
NEXT_INTEGER_BYTE = $BD02

INTEGER_BYTE = $BD04

;; Calls CIO with the command in IO_COMMAND, the buffer at INBUFF and a length of 255 bytes, for a line.
;;
;; INBUFF is normally LBUFF, which holds 96 bytes; a longer line runs on over the floating point package's
;; scratch registers and into page 6.
;; In: X = the IOCB's offset from IOCB 0, IO_COMMAND = the command, INBUFF = the buffer
;; Out: Y = CIO's status, negative = an error
;; Uses: A
;; Entry:
;;   CALL_CIO_LENGTH = with Y = the length, below 256
;;   CALL_CIO_LENGTH_AY = with A = the length's high byte and Y its low byte
;;   CALL_CIO_BUFFER = with the length already in the IOCB
;;   CALL_CIO = with the buffer and its length already in the IOCB
;;   CALL_CIO_A = with A = the command, which IO_COMMAND does not keep
;; See: <CHECK_IO_STATUS>
CALL_CIO_LINE = $BD0A

CALL_CIO_LENGTH = $BD10

CALL_CIO_LENGTH_AY = $BD12

CALL_CIO_BUFFER = $BD19

CALL_CIO = $BD24

CALL_CIO_A = $BD26

;; Stores a byte as a number in the variable that the statement names next, as STATUS, NOTE and GET do.
;; In: A = the byte, TOKEN_OFFSET = the variable's token
;; Uses: A, X, Y, FR0, VALUE_TYPE, VALUE_NUMBER, VARIABLE_ENTRY, TOKEN_OFFSET
;; Entry: SET_VARIABLE_INTEGER = with A = an integer's low byte and Y = its high byte
SET_VARIABLE_BYTE = $BD2D

SET_VARIABLE_INTEGER = $BD2F

;; Silences the sound and closes IOCBs 1 to 7, for the warm start and when a program ends.
;;
;; The loop clears POKEY's audio registers from AUDC1 to AUDC4, AUDF2 to AUDF4 among them, but stops short of AUDF1,
;; which AUDC1's volume of 0 leaves silent anyway.
;; Out: IOCB_NUMBER = 0
;; Uses: A, X, Y
SILENCE_CLOSE_ALL = $BD41

SILENCE_CLOSE_ALL_SOUND = $BD45

SILENCE_CLOSE_ALL_CLOSE = $BD4F

;; Prints READY on a line of its own, through the output IOCB.
;; In: OUTPUT_IOCB = the IOCB
;; Uses: A, X, Y, CIX
;; See: <READY_TEXT>
PRINT_READY = $BD57

PRINT_READY_LOOP = $BD59

;; The text <PRINT_READY> prints, last character first: an EOL, READY and an EOL. <PRINT_EOL> prints its first.
READY_TEXT = $BD67

;; Prints an EOL through the output IOCB, ending the line.
;; In: OUTPUT_IOCB = the IOCB
;; Uses: A, X, Y, CIX
PRINT_EOL = $BD6E

;; Puts INPUT, PRINT and LIST back on the screen editor, IOCB 0. Rev. A keeps it here, after PRINT_EOL.
;; Out: INPUT_IOCB = 0, OUTPUT_IOCB = 0, A = 0
;; Keeps: X, Y
DEFAULT_IOCBS = $BD72

;; Pops a string and puts an EOL after it, so that the OS or the floating point package can read it as a line.
;;
;; For a device's file name, XIO's and VAL's strings. The byte the EOL replaces is kept, for <RESTORE_STRING_EOL>; a
;; string of 256 characters or more is cut to 255.
;; In: ARGUMENT_INDEX = the string's entry, the argument stack's top
;; Out: INBUFF = the string's address, PATCHED_CHARACTER = the byte after it, PATCHED_INDEX = its index from INBUFF,
;;   EOL_PATCHED = nonzero
;; Uses: A, X, Y, VALUE_TYPE, VALUE_NUMBER, FR0, ARGUMENT_INDEX
;; Errors: 9 (ERR_DIM) when the string has not been DIMensioned
PATCH_STRING_EOL = $BD79

PATCH_STRING_EOL_AT = $BD8C

;; Puts back the byte that <PATCH_STRING_EOL> replaced with an EOL.
;; In: INBUFF = the string, PATCHED_CHARACTER = the byte, PATCHED_INDEX = its index
;; Out: EOL_PATCHED = 0
;; Uses: A, Y
;; Keeps: X
RESTORE_STRING_EOL = $BD99

SINE_FAIL = $BDA5

;; Gives the sine of FR0, in radians, or in degrees when DEGFLG says so, for SIN.
;;
;; The angle is divided by a quarter turn (<QUADRANT_RADIANS> or <QUADRANT_DEGREES>), and the whole quarter turns
;; are counted modulo 4 in FCHRFLG, with the angle's sign: from 4 (counting as 0) for a positive angle, 2 for a
;; negative one, as sin(-x) is -sin(x), and 1 for COS, as cos(x) is sin(x + pi/2). What is left is z, from 0 to 1;
;; in an odd quarter turn (FCHRFLG's bit 0) it becomes 1 - z, and the sine is z times <SIN_COEFFICIENTS>' polynomial
;; in z squared, negated in the third and fourth quarter turns (bit 1).
;;
;; Taking the whole quarter turns off leaves the mantissa's last byte in them, except for an angle of a million
;; quarter turns or more, so that the remainder loses its last two digits.
;; In: FR0 = the angle, DEGFLG = 0 for radians, 6 for degrees
;; Out: FR0 = its sine, carry = clear
;; Uses: A, X, Y, FR1, FCHRFLG, DIGRT, FPSCR (PLYEVL's too)
;; Errors: carry = set for an angle of 100,000,000 quarter turns or more, or when a step is out of range
;; See: <COSINE>, <FUNCTION_SIN>
SINE = $BDA7

;; Gives the cosine of FR0, in radians, or in degrees when DEGFLG says so, for COS: the sine a quarter turn on.
;; Inherit: <SINE>
;; Out: FR0 = its cosine, carry = clear
;; See: <SINE>, <FUNCTION_COS>
COSINE = $BDB1

SINE_REDUCE_ANGLE = $BDB3

SINE_WHOLE_TURNS = $BDCC

SINE_ADD_QUADRANTS = $BDE4

SINE_CLEAR_FRACTION = $BDF6

SINE_REFLECT = $BE00

SINE_POLYNOMIAL = $BE11

SINE_DONE = $BE40

;; The sine's polynomial, highest power first: sin(z * pi/2) is z times these in z squared, for z from 0 to 1.
;;
;; Its last coefficient, pi/2, is <QUADRANT_RADIANS>.
;; See: <SINE>
SIN_COEFFICIENTS = $BE41

;; pi/2, 1.57079632, a quarter turn in radians: <SINE>'s divisor, and <SIN_COEFFICIENTS>' last coefficient.
QUADRANT_RADIANS = $BE5F

;; 90, a quarter turn in degrees, which <SINE> reaches as QUADRANT_RADIANS plus DEGFLG.
QUADRANT_DEGREES = $BE65

;; pi/180, 0.0174532925, the radians in a degree, which <ARCTANGENT> divides by for DEG.
RADIANS_PER_DEGREE = $BE6B

;; 1.0, for <SINE>'s 1 - z.
TRIG_ONE = $BE71

;; Gives the arctangent of FR0, in radians, or in degrees when DEGFLG says so, for ATN.
;;
;; Below 1 in size, the arctangent is x times the floating point package's polynomial (ATN_COEFFICIENTS) in x
;; squared. From 1, it is pi/4 plus the arctangent of (|x| - c) / (|x| + c), with x's sign, where c is the
;; polynomial's last coefficient, 0.9999999999, standing in for 1. The add's carry is not checked.
;; In: FR0 = x, DEGFLG = 0 for radians, 6 for degrees
;; Out: FR0 = its arctangent
;; Uses: A, X, Y, FR1, FCHRFLG, DIGRT, FPSCR (PLYEVL's and FP_DIFFERENCE_OVER_SUM's too)
;; Errors: carry = set when a step is out of range
;; See: <FUNCTION_ATN>
ARCTANGENT = $BE77

ARCTANGENT_POLYNOMIAL = $BE9A

ARCTANGENT_DEGREES = $BED4

ARCTANGENT_DONE = $BEE2

SQUARE_ROOT_FAIL = $BEE3

;; Gives the square root of FR0, for SQR.
;;
;; The number is scaled by an even power of 10 to y, from 0.01 to 1, and the root of y found by Newton's method:
;; from a first guess of y(2 - y), each step adds (y/g - g) / 2 to the guess g, stopping when that is 0 or after
;; seven steps. The root of the scale, a power of 10, multiplies the result back.
;;
;; When the seven steps run out, the result is the guess before the last step, which is lost. The divides in the
;; steps are not checked, and the clearing of FR1's mantissa runs on into FR2's first byte.
;; In: FR0 = the number
;; Out: FR0 = its square root
;; Uses: A, X, Y, FR1, FR2, DIGRT, ESIGN, FPSCR, FPSCR1
;; Errors: carry = set for a negative number, or when the last multiply is out of range
;; See: <FUNCTION_SQR>
SQUARE_ROOT = $BEE5

SQUARE_ROOT_CLEAR_SCALE = $BF00

SQUARE_ROOT_GUESS = $BF08

SQUARE_ROOT_STEP = $BF2A

SQUARE_ROOT_SCALE = $BF64

SQUARE_ROOT_MANTISSA = $BF84

SQUARE_ROOT_CLEAR_ROOT = $BF8A

SQUARE_ROOT_DONE = $BF92

;; 2.0, for <SQUARE_ROOT>'s first guess. Rev. A keeps it here; the later revisions keep it among the devices'
;; routines.
FP_TWO = $BF93

;; The cartridge's initialization routine, which the OS calls at start-up through CARTAD: an RTS of its own in rev.
;; A, doing nothing.
CARTRIDGE_INIT = $BFF9

;; The left cartridge's header, which the OS reads at start-up: BASIC starts at <CARTRIDGE_START>, which chooses the
;; cold or warm start, after booting the disk.
CARTRIDGE_HEADER = $BFFA

