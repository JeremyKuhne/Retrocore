; rom: $E000-$F7FF sha256=189c95ff289a186108580d3e416f3ec3d8c636246a9aeed9814e769257eb8a19
; data: $E00B-$E00B
; data: $E16C-$E16C
; data: $E27F-$E27F
; data: $E2AC-$E2AF
; data: $E367-$E36A
; data: $E3DD-$E3DD
; data: $E563-$E56C
; data: $E678-$E678
; data: $E7BF-$E7C0
; data: $E94F-$E94F
; data: $E97E-$EB99
; data: $EBFD-$EDFF
; data: $EE33-$EE33
; data: $EE9A-$EE9F
; data: $EFAE-$EFB5
; data: $F04B-$F04C
; data: $F197-$F1B6
; data: $F1C1-$F1C8
; data: $F211-$F211
; data: $F23D-$F23D
; data: $F309-$F309
; data: $F3D4-$F3D4
; data: $F3FD-$F403
; data: $F4FC-$F4FF
; data: $F65E-$F665
; data: $F6E3-$F702
; data: $F705-$F705
; data: $F7FD-$F7FF
;; The names of the Apple II's Integer BASIC, $E000-$F7FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; The token that ends every line, stored or typed, and runs every token still waiting.
TOKEN_END_OF_LINE = 1

;; Control-C, which stops a running program or input.
;; Also: ETX (IBSM)
CONTROL_C = 3

;; The number of `FOR` loops that can be active, the entries of the `FOR` stack (<ForVariableLow>).
FOR_STACK_DEPTH = 16

;; X when the tokenizer's syntax stack is empty, where it starts a line: the frames are pushed from here down. It is
;; the noun stack's start too, as the two stacks share their bytes.
SYNTAX_STACK_EMPTY = 32

;; `THEN` before a statement, which does nothing: <Statements::If> makes the arriving `THEN` this one when the
;; condition is false, so that `THEN` followed by a line number does not jump.
TOKEN_THEN_STATEMENT = 37

;; The lo-res screen's columns: `PLOT` and `VLIN` take a column from 0 to 39.
LOW_RES_COLUMNS = 40

;; The quote that opens a string constant; the string's characters follow, with bit 7 set, then the closing quote's
;; token, $29.
TOKEN_OPEN_QUOTE = 40

;; The $ that ends a string variable's name: the name's characters have bit 7 set, and this byte does not.
TOKEN_DOLLAR = 64

;; `REM`; the remark's characters follow it to the end of the line.
TOKEN_REM = 93

;; The token the `INPUT` rule (<Syntax::InputLineStart>) writes at the end of a line of numbers, and which `INPUT`
;; puts at the start of <InputBuffer> (<MarkInputLineUsed>) to mark the line used up, so the next variable asks for
;; a new one.
TOKEN_INPUT_END = 128

;; A comma between `INPUT`'s numbers.
TOKEN_INPUT_COMMA = 129

;; A plus sign before one of `INPUT`'s numbers.
TOKEN_INPUT_PLUS = 130

;; A minus sign before one of `INPUT`'s numbers, which <Statements::InputNumberComma> negates.
TOKEN_INPUT_MINUS = 131

;; What a syntax table character's low 6 bits are added to: the blank, with bit 7 set, so the table can hold $A0
;; to $DF.
SYNTAX_CHARACTER_BASE = 160

;; Wozniak and Rankin's floating-point package: two accumulators in page zero and the routines that work on them.
;;
;; A number is 4 bytes: an exponent, biased by <Float::EXPONENT_BIAS> (so $80 means 2^0), then a 24-bit two's
;; complement mantissa, high byte first, with the binary point after its top two bits. A normalized mantissa has its
;; top two bits different, so its size is from 1 up to 2. FP1 (<Float::Exponent1> and <Float::Mantissa1>) holds the
;; first operand and the result, and FP2 (<Float::Exponent2> and <Float::Mantissa2>) the second. <Float::Extension>
;; extends <Float::Mantissa1> while multiplying and dividing.
;;
;; The page-zero bytes are $F3-$FF, which Integer BASIC uses too (for <AutoIncrement>, <AutoNumbering>, <GoSubIndex>
;; and others), so a program can use the package only while BASIC is not running. On overflow the routines jump to
;; <Float::OverflowJump>, in page 3, where the program puts a JMP to its handler.
.scope Float

;; What the exponent byte adds to the power of 2, so that $80 is 2^0 and a byte below $80 a negative power.
EXPONENT_BIAS = 128

;; The exponent of a 16-bit integer in the mantissa's top two bytes: 2^14, as the binary point is after the
;; mantissa's top two bits. <Float::FromInteger> starts from it, and <Float::ToInteger> shifts down to it.
INTEGER_EXPONENT = 142

.endscope

;; Running a line's tokens: the interpreter's loop and the routines that step through a line.
.scope Interpreter

;; The bits of a <Verbs::Priorities> byte that hold a token's priority when it arrives.
ARRIVING_PRIORITY = 85

;; The bits of a <Verbs::Priorities> byte that hold a token's priority while it waits.
WAITING_PRIORITY = 170

;; An arriving priority above every waiting one's, which a left parenthesis sets so nothing waiting before it runs.
HOLD_PRIORITY = 255

.endscope

;; The Mini-Assembler: assembles one instruction a line, at the address the line gives or after the last one.
;;
;; From the Monitor, F666G starts it (<MiniAssembler::Run>), and it prompts with "!". A line is:
;;
;; - an address and a colon, then an instruction, as in "300: LDA #$01", which sets the address;
;; - a blank, then an instruction, which assembles after the last instruction;
;; - "$" and a Monitor command, such as "$300L" to list or "$FF69G" to go back to the Monitor.
;;
;; An instruction is a mnemonic and its operand written as the Monitor's disassembler writes it; "$" may be left out
;; of a number, and a ";" starts a comment. The Mini-Assembler packs the mnemonic's three letters as the
;; disassembler's tables do (<Monitor:MnemonicsLeft>, <Monitor:MnemonicsRight>), reads the operand into a format of the address mode
;; characters the disassembler prints (<Monitor:FormatCharacter1>, <Monitor:FormatCharacter2>), and then tries every opcode:
;; <Disassembler::Decode::Opcode> gives each one's mnemonic and format, and the first that matches both is the one.
;; The instruction is stored, the line is shown again as the disassembler lists it, and the address moves on. An
;; error prints a caret under the place where reading stopped and sounds the bell.
.scope MiniAssembler

;; The format position at which the operand's number is read: after "#$" and before ",X".
NUMBER_POSITION = 3

;; What <MiniAssembler::ParseMnemonic> takes from a letter shifted left: it leaves the letter's code, counted from "?"
;; as the Monitor's mnemonics count it, in bits 1-5, below bits 6 and 7 set.
LETTER_OFFSET = 190

.endscope

;; Steve Wozniak's SWEET16: an interpreter for a 16-bit machine of his own design, which 6502 programs call to run
;; compact 16-bit code in place.
;;
;; A program does JSR <Sweet16::Run>; the bytes after the JSR are SWEET16 instructions, up to an RTN, after which the
;; 6502 carries on with its registers as they were.
;;
;; Registers. SWEET16 has 16 registers of 16 bits, R0 to R15, in page zero: Rn is at 2n (low byte) and 2n+1. R0 is
;; the accumulator. R12 is the stack pointer for subroutine calls (BS and RS), R13 receives the result of a compare
;; (CPR), R14's high byte (<Sweet16::Register14High>) remembers which register got the last result, which the
;; conditional branches test, and R15 (<Sweet16::Register15>) is the program counter.
;;
;; Instructions. An opcode's high nibble is the operation and its low nibble the register n:
;;
;; - 1n SET Rn,constant (2 more bytes); 2n LD Rn (R0 = Rn); 3n ST Rn (Rn = R0);
;; - 4n LD @Rn and 5n ST @Rn: a byte, through Rn, which then steps up; 6n LDD @Rn and 7n STD @Rn: two bytes;
;; - 8n POP @Rn: Rn steps down, then a byte through it; 9n STP @Rn: the same, storing; Cn POPD @Rn: two bytes;
;; - An ADD Rn (R0 = R0 + Rn), Bn SUB Rn (R0 = R0 - Rn), Dn CPR Rn (R13 = R0 - Rn), En INR Rn, Fn DCR Rn.
;;
;; An opcode with a high nibble of 0 has no register; the branches take a signed offset byte after the opcode,
;; counted from the instruction after it: 00 RTN, 01 BR, 02 BNC, 03 BC, 04 BP, 05 BM, 06 BZ, 07 BNZ, 08 BM1, 09 BNM1
;; (branch if the last result is, or is not, -1), 0A BK (a 6502 BRK), 0B RS (return from a subroutine), 0C BS (call
;; a subroutine) and 0D to 0F, which do nothing.
;;
;; Each instruction is run by pushing a routine's address and returning to it: every routine is in page
;; <Sweet16::ROUTINE_PAGE>, and two tables of low bytes, <Sweet16::RegisterRoutines> and
;; <Sweet16::NonRegisterRoutines>, interleaved, hold their addresses less 1.
;;
;; The Programmer's Aid ROM's Sweet16.mac assembles these instructions with Apple's mnemonics as macros (SET, LD, ST,
;; LDD, STD, POP, STP, POPD, ADD, SUB, CPR, INR, DCR, RTN, and the branches BR to BNM1 and BS); it has none for RS and
;; BK.
.scope Sweet16

;; The page all of SWEET16's instruction routines are in: the high byte <Sweet16::Step> pushes before each.
;; Also: SW16PAG (A2RM78)
ROUTINE_PAGE = 247

.endscope

;; Integer BASIC's grammar: the syntax table, its items and its rules.
.scope Syntax

;; A call of a rule, an item that the next item follows.
;; Also: USE (UNKN)
ITEM_CALL = 0

;; Rule 0: a numeric constant, one or more digits.
;;
;; When it returns, the tokenizer turns the digits it copied into the constant's form: the first digit, then the
;; value (<Tokenizer::RuleMatched>).
;; > digit { digit }
;; Also: SNUMBER (UNKN)
RULE_NUMBER = 0

;; The first byte of the second page: its keywords have the tokens $01 to $50.
SECOND_PAGE_TOKEN_BASE = 0

;; Rule 1: no rule or routine calls it.
;; > number [dim_array]
;; Also: SUNUSED1 (UNKN)
RULE_NUMBER_THEN_ARRAY = 1

;; Rule 2: a statement in a numbered line: the statements only a program can use, then those of
;; <RULE_IMMEDIATE_STATEMENT>, whose bytes it shares.
;; > END ($51)
;; > INPUT ($52) string_destination { input_next }
;; > INPUT ($53) string { input_next }
;; > INPUT ($54) number_variable { input_next }
;; > FOR ($55) name = ($56) expression TO ($57) expression [STEP ($58) expression]
;; > NEXT ($59) name { , ($5A) name }
;; > RETURN ($5B)
;; > GOSUB ($5C) expression
;; > and the alternatives of immediate_statement
;; Also: SSTMT (UNKN)
RULE_STATEMENT = 2

;; The end of the match: the tokenizer returns.
;; Also: ENDLINE (UNKN)
ITEM_LINE_MATCHED = 3

;; Rule 3: a string variable with its size, in DIM.
;; > string_variable ( ($22) expression right_parenthesis
;; Also: SDIMSTR (UNKN)
RULE_DIM_STRING = 3

;; Rule 4: what follows IF's condition: THEN and a line number, or THEN and a statement.
;; > THEN ($24) number
;; > THEN ($25) statement
;; Also: STHEN (UNKN)
RULE_THEN = 4

;; Rule 5: a further variable of INPUT.
;; > , ($26) string_destination
;; > , ($27) number_variable
;; Also: SINVARS (UNKN)
RULE_INPUT_NEXT = 5

;; Rule 6: a substring's positions.
;; > expression [, ($23) expression]
;; Also: SSUBSTR (UNKN)
RULE_SUBSTRING = 6

;; Rule 7: a numeric expression: operands with operators between them.
;; > operand { operator operand }
;; Also: SEXPR (UNKN)
RULE_EXPRESSION = 7

;; Rule 8: a string: a constant, or a variable with an optional substring.
;; > " ($28) string_characters " ($29)
;; > string_variable [( ($2A) substring right_parenthesis]
;; Also: SSTRING (UNKN)
RULE_STRING = 8

;; Rule 9: a string variable's name, which ends in $ (token $40).
;; > name $ ($40)
;; Also: SSTRVAR (UNKN)
RULE_STRING_VARIABLE = 9

;; Rule 10: a string variable to store into, with an optional position.
;; > string_variable [( ($42) expression right_parenthesis]
;; Also: SSTRDEST (UNKN)
RULE_STRING_DESTINATION = 10

;; Rule 11: TEXT, GR, CALL, DIM and TAB.
;; > TEXT ($4B)
;; > GR ($4C)
;; > CALL ($4D) expression
;; > DIM ($4E) dim_string { dim_next }
;; > DIM ($4F) dim_array { dim_next }
;; > TAB ($50) expression
;; Also: SSTMT2 (UNKN)
RULE_STATEMENTS_TEXT_TO_TAB = 11

;; Rule 12: the characters of a string constant, up to the closing quote.
;; > { STRING_CHARACTER }
;; Also: SSTRCHR (UNKN)
RULE_STRING_CHARACTERS = 12

;; Rule 13: a further variable of DIM.
;; > , ($43) dim_string
;; > , ($44) dim_array
;; Also: SDIMLIST (UNKN)
RULE_DIM_NEXT = 13

;; Rule 14: what follows the first value of PRINT: a semicolon or a comma, then a string, a number or nothing.
;; > ; ($45) string
;; > ; ($46) expression
;; > ; ($47)
;; > , ($48) string
;; > , ($49) expression
;; > , ($4A)
;; Also: SPRLIST (UNKN)
RULE_PRINT_NEXT = 14

;; Rule 15: one digit.
;; > DIGIT
;; Also: SDIGIT (UNKN)
RULE_DIGIT = 15

;; Rule 16: a numeric array with its size, in DIM.
;; > name ( ($34) expression right_parenthesis
;; Also: SDIMNUM (UNKN)
RULE_DIM_ARRAY = 16

;; Rule 17: a right parenthesis.
;; > ) ($72)
;; Also: SRPAREN (UNKN)
RULE_RIGHT_PARENTHESIS = 17

;; Rule 18: the numbers of a line typed for INPUT, separated by commas; <InputLineStart> calls it.
;; > signed_number { , ($81) signed_number }
;; Also: SINNUMS (UNKN)
RULE_INPUT_NUMBERS = 18

;; Rule 19: a number with an optional sign.
;; > + ($82) number
;; > - ($83) number
;; > number
;; Also: SSIGNED (UNKN)
RULE_SIGNED_NUMBER = 19

;; Rule 20: the names of the functions that take a number in parentheses.
;;
;; RNDX has a token, $33, but no routine; RND, before it, matches its first three letters first.
;; > PEEK ($2E)
;; > RND ($2F)
;; > SGN ($30)
;; > ABS ($31)
;; > PDL ($32)
;; Also: SFUNC (UNKN)
RULE_FUNCTION_NAME = 20

;; Rule 21: an operand of a numeric expression.
;; > + ($35) operand
;; > - ($36) operand
;; > NOT ($37) operand
;; > number
;; > ( ($38) expression right_parenthesis
;; > string = ($39) string
;; > string # ($3A) string
;; > LEN( ($3B) string right_parenthesis
;; > ASC( ($3C) string right_parenthesis
;; > SCRN( ($3D) expression , ($3E) expression right_parenthesis
;; > function_name ( ($3F) expression right_parenthesis
;; > number_variable
;; Also: SOPERAND (UNKN)
RULE_OPERAND = 21

;; Rule 22: <RULE_OPERAND> without the signs and NOT; no rule or routine calls it.
;; Also: SUNUSED2 (UNKN)
RULE_UNSIGNED_OPERAND = 22

;; Rule 23: a numeric variable, or an element of an array.
;; > name [( ($2D) expression right_parenthesis]
;; Also: SNUMVAR (UNKN)
RULE_NUMBER_VARIABLE = 23

;; Rule 24: an assignment, with or without LET.
;; > string_destination = ($70) string
;; > number_variable = ($71) expression
;; Also: SASSIGN (UNKN)
RULE_ASSIGNMENT = 24

;; Rule 25: a variable's name: a letter, then the rest of the name (<RULE_NAME_REST>).
;; > LETTER name_rest
;; Also: SNAME (UNKN)
RULE_NAME = 25

;; Rule 26: a statement allowed in a line without a number, and the rest of the statements of <RULE_STATEMENT>.
;; > REM ($5D) { REMARK_CHARACTER }
;; > statements_text_to_tab
;; > LET ($5E) assignment
;; > GOTO ($5F) expression
;; > IF ($60) expression then
;; > PRINT ($61) string { print_next }
;; > PRINT ($62) expression { print_next }
;; > PRINT ($63)
;; > POKE ($64) expression , ($65) expression
;; > COLOR= ($66) expression
;; > PLOT ($67) expression , ($68) expression
;; > HLIN ($69) expression , ($6A) expression AT ($6B) expression
;; > VLIN ($6C) expression , ($6D) expression AT ($6E) expression
;; > VTAB ($6F) expression
;; > statements_list_to_in
;; > assignment
;; Also: SIMMED (UNKN)
RULE_IMMEDIATE_STATEMENT = 26

;; Rule 27: LIST, POP, NODSP, NOTRACE, DSP, TRACE, PR# and IN#.
;; > LIST ($74) number [, ($75) number]
;; > LIST ($76)
;; > POP ($77)
;; > NODSP ($78) string_variable
;; > NODSP ($79) name
;; > NOTRACE ($7A)
;; > DSP ($7B) string_variable
;; > DSP ($7C) name
;; > TRACE ($7D)
;; > PR# ($7E) expression
;; > IN# ($7F) expression
;; Also: SSTMT3 (UNKN)
RULE_STATEMENTS_LIST_TO_IN = 27

;; Rule 28: the rest of a variable's name: letters and digits, up to a reserved word.
;;
;; The byte above where it starts is an <ITEM_CALL_THEN_OPTIONAL> call, so when its first item fails it matches
;; nothing: a name can be one letter.
;; > { name_character }
;; Also: SNAMEEND (UNKN)
RULE_NAME_REST = 28

;; Rule 29: a character of a name after the first: a letter or a digit, unless a reserved word starts there.
;;
;; A reserved word matches with a token of $85 or above, which the tokenizer treats as a failure
;; (<Tokenizer::WriteKeywordToken>).
;; > THEN ($85) | TO ($86) | STEP ($87) | AND ($88) | OR ($89) | MOD ($8A) | AT ($8B), which fail
;; > LETTER
;; > digit
;; Also: SNAMECH (UNKN)
RULE_NAME_CHARACTER = 29

;; Rule 30: an operator between two operands.
;; > + ($12) | - ($13) | * ($14) | / ($15)
;; > = ($16) | # ($17) | >= ($18) | > ($19) | <= ($1A) | <> ($1B) | < ($1C)
;; > AND ($1D) | OR ($1E) | MOD ($1F) | ^ ($20)
;; Also: SOPER (UNKN)
RULE_OPERATOR = 30

;; Rule 31: a whole line: a numbered line of statements, a statement of <RULE_IMMEDIATE_STATEMENT>, or a command.
;; > number [statement { : ($03) statement }]
;; > immediate_statement
;; > LOAD ($04) | SAVE ($05) | CON ($06)
;; > RUN ($07) number
;; > RUN ($08)
;; > DEL ($09) number [, ($0A) number]
;; > NEW ($0B) | CLR ($0C)
;; > AUTO ($0D) number [, ($0E) number]
;; > MAN ($0F)
;; > HIMEM: ($10) expression
;; > LOMEM: ($11) expression
;; Also: SLINE (UNKN)
RULE_LINE = 31

;; A call of a rule after which the rest of the alternative is optional: if the item after it fails, the rule has
;; matched without the rest.
;; Also: USEOPT (UNKN)
ITEM_CALL_THEN_OPTIONAL = 32

;; A call of a rule as the last item of the rule's last alternative: if it fails, the rule fails.
;; Also: USEEND (UNKN)
ITEM_CALL_ENDING_RULE = 64

;; Bit 6 of an item: the last item of its alternative.
;;
;; On a character, it also ends the keyword, and another alternative always follows.
;; Also: LAST (UNKN)
ITEM_LAST = 64

;; The first byte of the first page: its keywords have the tokens $51 (END, at the top) to $8B.
;;
;; Rule 1, which starts at the next byte, reads it as its second item: a call of <RULE_DIM_ARRAY> ending the rule.
FIRST_PAGE_TOKEN_BASE = 80

;; A call of a rule as the last item of an alternative that has another after it: bit 5, which before the last
;; item makes the rest optional, here says another alternative follows.
;; Also: USEALT (UNKN)
ITEM_CALL_ENDING_ALTERNATIVE = 96

;; Repeats the two items before it (at the two higher addresses) while they match.
;;
;; When a repeated item fails, the item before it decides, as for any failure: a call with
;; <ITEM_CALL_THEN_OPTIONAL> there lets the rule match.
;; Also: AGAIN2 (UNKN)
ITEM_REPEAT_TWO = 126

;; Bit 7 of an item: a character, which the line's next character must be, after blanks.
ITEM_CHARACTER = 128

;; An item matching any letter, which is copied into the tokens: the character item of a blank.
;; Also: LETTER (UNKN)
ITEM_LETTER = 128

;; An item matching any digit, which is copied into the tokens: the character item of !.
;; Also: DIGIT (UNKN)
ITEM_DIGIT = 129

;; What a character item's low 6 bits hold its character less: they hold $A0 to $DF.
CHARACTER_OFFSET = 160

.endscope

;; The token priorities and the verb tables, which the interpreter (<Interpreter::RunLine::Arrive>) reads by token.
.scope Verbs

;; The value of a token's entry in both <RoutinesLow> and <RoutinesHigh> when it has no routine: each holds $FF.
NO_ROUTINE = 65535

.endscope

.scope Sweet16 continued

;; R0, the accumulator (2 bytes), and the base of the registers, which X indexes as twice their number.
;; Also: R0L (A2RM78)
Register0 = $00

;; R0's high byte.
;; Also: R0H (A2RM78)
Register0High = $01

.endscope

.scope Verbs continued

ArrivingBits = $01

WaitingBits = $01

.endscope

;; The routines of the statement tokens: each token the verb tables (<Verbs::RoutinesLow>) give a routine runs it
;; when the interpreter (<Interpreter::RunLine>) reaches it, taking its operands off the noun stack.
;;
;; Integer BASIC gives each use of a keyword its own token, so a statement has a routine for each of its parts: its
;; keyword, its commas and `AT`s, and its string and number forms, named for the keyword and the part
;; (<Statements::HLinComma>, <Statements::PrintString>). The scope is in pieces through the ROM, in address order;
;; this first piece is `LIST`'s comma.
.scope Statements
.scope Clr

;; A page-zero byte that `CLR` clears and no other code in Integer BASIC reads.
Cleared = $1D

.endscope
.endscope

.scope Sweet16 continued

;; R14's high byte: twice the number of the register that got the last result, plus the carry in bit 0.
;;
;; <Sweet16::Step> sets it to the register of each register instruction, SET, LD, ST, INR and DCR keeping that one.
;; The instructions through a register (LD @ to POPD @) set it to R0, as do ADD and SUB; CPR sets it to R13; and ADD,
;; SUB and CPR add the carry. BS sets it to R0 too, as it stores through <Sweet16::StoreIndirect::FromA>. The
;; branches test the register it names, and BC and BNC its carry.
;; Also: R14H (A2RM78)
Register14High = $1D

;; R15, SWEET16's program counter (2 bytes): the address of the instruction being run, or of a branch's offset byte.
;; Also: R15L (A2RM78)
Register15 = $1E

;; R15's high byte.
;; Also: R15H (A2RM78)
Register15High = $1F

.endscope


;; Inherit: <Monitor:WindowWidth>
;; Integer BASIC's `TAB` wraps a column past the window's width onto the next line by subtracting this.
;; Also: WNDWDTH (A2RM78, A2RM79, IIEROM82, IIETRM85)
WindowWidth = $21

;; Inherit: <Monitor:CursorColumn>
;; Integer BASIC reads it to tab `PRINT`'s commas to the next multiple of 8 and to break long lines when it lists a
;; program, and `TAB` sets it.
;; Also: CH (A2RM78, A2RM79, IIEROM82, IIETRM85)
CursorColumn = $24

;; Inherit: <Monitor:CV>
;; `VTAB` stores the line here and calls <Monitor:VerticalTab> to move the cursor there.
CV = $25

;; Inherit: <Monitor:LowResBase>
;; SCRN( reads a block's color through it.
;; Also: GBASL (A2RM78, A2RM79, IIEROM82, IIETRM85)
LowResBase = $26

;; Inherit: <Monitor:HorizontalLineEnd>
;; `HLIN`'s second column goes here.
;; Also: H2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
HorizontalLineEnd = $2C

;; Inherit: <Monitor:VerticalLineEnd>
;; `VLIN`'s second row goes here.
;; Also: V2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
VerticalLineEnd = $2D

;; Inherit: <Monitor:Disassembler>
.scope Disassembler

;; Inherit: <Monitor:Disassembler::FormatBits>
;; The Mini-Assembler compares each opcode's format with the operand it read.
;; Also: FORMAT (A2RM78, A2RM79, IIEROM82, IIETRM85)
FormatBits = $2E

.endscope


;; Inherit: <Monitor:OperandLength>
;; The Mini-Assembler reads it to copy an instruction's bytes into memory.
;; Also: LENGTH (A2RM78, A2RM79, IIEROM82, IIETRM85)
OperandLength = $2F

;; Inherit: <Monitor:CommandMode>
;; The Mini-Assembler passes it to the Monitor when a line starting with $ runs a Monitor command.
;; Also: MODE (A2RM78, A2RM79, IIEROM82, IIETRM85)
CommandMode = $31

;; Inherit: <Monitor:PromptCharacter>
;; Integer BASIC prompts with > (<SetPrompt>), and adds 1 to make it ? while `INPUT` reads a line, then takes 1 away
;; again. The Mini-Assembler prompts with !.
;; Also: PROMPT (A2RM78, A2RM79, IIEROM82, IIETRM85)
PromptCharacter = $33

;; Inherit: <Monitor:CommandPosition>
;; The Mini-Assembler keeps its own place in the line here too, and the Monitor's <ReadHexNumber> starts from it.
;; Also: YSAV (A2RM78, A2RM79, IIEROM82, IIETRM85)
CommandPosition = $34

.scope MiniAssembler continued

;; The length of the operand typed: 1 or 2 bytes, or 0 for none.
;;
;; <MiniAssembler::FindOpcode> counts it down to try a one-byte operand as two bytes. The location is the one the
;; Monitor's listing calls YSAV1, at $35.
;; Also: L (A2RM78)
TypedLength = $35

.endscope


;; Inherit: <Monitor:ProgramCounter>
;; Where the Mini-Assembler puts the next instruction.
;; Also: PCL (A2RM78, A2RM79, IIEROM82, IIETRM85)
ProgramCounter = $3A

;; Inherit: <Monitor:ProgramCounterHigh>
;; Also: PCH (A2RM78, A2RM79, IIEROM82, IIETRM85)
ProgramCounterHigh = $3B

;; Inherit: <Monitor:Address1>
;; Integer BASIC points it at the start of what the cassette routines read or write. The Mini-Assembler uses
;; <Address1High> to count opcodes and characters.
;; Also: A1L (A2RM78, A2RM79, IIEROM82, IIETRM85)
Address1 = $3C

;; Inherit: <Monitor:Address1High>
;; Also: A1H (A2RM78, A2RM79, IIEROM82, IIETRM85)
Address1High = $3D

.scope MiniAssembler continued
.scope FindOpcode

;; The opcode being tried.
Opcode = $3D

.endscope
.endscope

.scope MiniAssembler continued
.scope ParseMnemonic

;; The mnemonic's letters left to read.
LettersLeft = $3D

.endscope
.endscope

.scope MiniAssembler continued
.scope StoreInstruction

;; The instruction as assembled: the opcode, then the operand.
Instruction = $3D

.endscope
.endscope


;; Inherit: <Monitor:Address2>
;; The last address the cassette routines read or write; the Mini-Assembler reads the number <ReadHexNumber> leaves here
;; as an instruction's operand.
;; Also: A2L (A2RM78, A2RM79, IIEROM82, IIETRM85)
Address2 = $3E

;; Inherit: <Monitor:Address2High>
;; Also: A2H (A2RM78, A2RM79, IIEROM82, IIETRM85)
Address2High = $3F

;; Inherit: <Monitor:Address4>
;; The Mini-Assembler packs the three letters of a mnemonic into it, five bits each, in the form of the Monitor's
;; <Monitor:MnemonicsLeft> and <Monitor:MnemonicsRight> tables.
;; Also: A4L (A2RM78, A2RM79, IIEROM82, IIETRM85)
Address4 = $42

;; Inherit: <Monitor:Address4High>
;; Also: A4H (A2RM78, A2RM79, IIEROM82, IIETRM85)
Address4High = $43

.scope MiniAssembler continued

;; The format of the operand typed: a bit for each address mode character matched, from "$" in bit 7 to ",Y" in bit
;; 2, then the operand's length in the low two bits, as <Disassembler::FormatBits> has an opcode's.
;;
;; The location is the Monitor's A5L, at $44.
;; Also: FMT (A2RM78)
TypedFormat = $44

.endscope


;; The lowest address of the variables, `LOMEM` (2 bytes): they grow upward from here to <VariablesEnd>.
;;
;; The cold start (<ColdStart>) sets it to $0800, the first page above the text screen, and LOMEM: (<Statements::LoMem>)
;; changes it. <Statements::Clr> discards the variables by setting <VariablesEnd> back to it.
;; See: <HighMemory>, <VariablesEnd>, <Statements::Clr>, <Statements::LoMem>
;; Also: LOMEM (IBSM)
LowMemory = $4A

;; The address just above the program, `HIMEM` (2 bytes): the program grows downward from here to <ProgramStart>.
;;
;; The cold start (<ColdStart>) sets it to the top of RAM, and HIMEM: (<Statements::HiMem>) moves it, taking the program
;; with it. <Statements::New> discards the program by setting <ProgramStart> to it.
;; See: <LowMemory>, <ProgramStart>, <Statements::New>, <Statements::HiMem>
;; Also: HIMEM (IBSM)
HighMemory = $4C

;; Inherit: <Monitor:RandomSeed>
;; Since it depends on how long the user takes to type, `RND` uses it as its seed and keeps its random state here.
;; Also: RNDL (A2RM78, A2RM79, IIEROM82, IIETRM85)
RandomSeed = $4E

;; Inherit: <Monitor:RandomSeedHigh>
;; Also: RNDH (A2RM78, A2RM79, IIEROM82, IIETRM85)
RandomSeedHigh = $4F

;; Control-C, which stops a running program before its next line, and the place CON continues from.
.scope Break

;; Where Control-C stopped the program, for CON: the address of the token to run next, low byte.
;;
;; This and the three bytes below are the noun stack's entries 0 and 1, which only a statement that nearly fills the
;; noun stack reaches.
StoppedToken = $50

.endscope


;; The noun stack's low bytes: one per entry, indexed by X, which starts at $20 and counts down as entries are
;; pushed.
;;
;; While a statement runs, each operand (a "noun") takes one entry in three arrays: <NounStackLow>, <NounStackHigh> and
;; <NounStackNumberHigh>. A number is its low byte here and its high byte in <NounStackNumberHigh>, with 0 in
;; <NounStackHigh>. A variable is its address, low byte here and high byte in <NounStackHigh>, which is never 0, so
;; <GetNumber> can tell the two apart. A string takes two entries: its address, and above it the range of characters,
;; the first index here and the end index in <NounStackHigh>. A push below X = 0 (<PushNoun::LowOnly>) is an error,
;; whose message is PPED `AT` (<PushNoun::Full>).
;;
;; These bytes overlap the tokenizer's <SyntaxStackHigh>, and <Break::Check> saves the place to continue here when
;; Control-C stops a program, for `CON`.
;; See: <NounStackHigh>, <NounStackNumberHigh>, <GetNumber>, <PushNoun>, <SyntaxStackHigh>
;; Also: NOUNSTKL (IBSM)
NounStackLow = $50

.scope Break continued

;; The address of the token to run next, high byte.
StoppedTokenHigh = $51

.endscope

;; Two routines that save and restore the 6502's registers in page zero, which nothing in the ROM calls.
;;
;; <Registers::Stash> also returns the low nibble of its caller's page, times 16: for a call from a card's ROM at
;; $Cn00, its slot times 16, the way such a ROM finds which slot it is in.
.scope Registers

;; Where <Registers::Stash> keeps A.
;;
;; The four bytes, $56 to $59, are in Integer BASIC's noun and syntax stacks (<NounStackLow>, <SyntaxStackHigh>).
;; Also: SAV_A (UNKN)
StashedA = $56

;; Where <Registers::Stash> keeps X.
;; Also: SAV_X (UNKN)
StashedX = $57

;; Where <Registers::Stash> keeps Y.
;; Also: SAV_Y (UNKN)
StashedY = $58

.endscope


;; The tokenizer's syntax stack: the high byte of the syntax table address to return to, one per rule being
;; matched.
;;
;; The tokenizer pushes a frame when one syntax rule calls another (<Tokenizer::CallRule>): the place in the caller here
;; and in <SyntaxStackLow>, and where the input and output stood in <TextIndexStack> and <TokenIndexStack>, so a rule
;; that fails can restore them and let the caller try its next alternative. X indexes the frames, from $20 down. These
;; bytes are the noun stack's (<NounStackLow>) while a statement runs.
;; See: <SyntaxStackLow>, <TextIndexStack>, <TokenIndexStack>, <SyntaxStackIndex>, <Syntax::Table>
;; Also: SYNSTKH (IBSM)
SyntaxStackHigh = $58

.scope Registers continued

;; Where <Registers::Stash> keeps the status.
;; Also: SAV_P (UNKN)
StashedStatus = $59

.endscope

.scope Break continued

;; The address of the line Control-C stopped, low byte: the noun stack's first high byte.
StoppedLine = $78

.endscope


;; The noun stack's high bytes of addresses: the high byte of a variable's address, or 0 for a number.
;;
;; For a string's second entry it is the index just past the string's last character. <Break::Check> saves the current
;; line's address in its first two bytes when Control-C stops a program.
;; See: <NounStackLow>, <NounStackNumberHigh>
;; Also: NOUNSTKH (IBSM)
NounStackHigh = $78

.scope Break continued

;; The address of the line Control-C stopped, high byte.
StoppedLineHigh = $79

.endscope


;; The tokenizer's syntax stack: the low byte of the syntax table address to return to.
;; See: <SyntaxStackHigh>
;; Also: SYNSTKL (IBSM)
SyntaxStackLow = $80

;; What a running program shows as it runs: each line's number in TRACE mode, and each assignment to a variable marked
;; with DSP.
.scope Display

;; The TRACE flag: bit 7 is set in TRACE mode, when each line's number is printed as it runs.
;;
;; It is the first byte of the noun stack's high bytes of numbers (<NounStackNumberHigh>), the noun stack's entry 0,
;; which only an expression that fills the noun stack reaches. <Statements::Trace> sets it, and <Statements::NoTrace>
;; and the cold start clear it.
Tracing = $A0

.endscope


;; The noun stack's high bytes of numbers.
;;
;; Its first byte, $A0, is also the `TRACE` flag: <Statements::Trace> sets bit 7, <Statements::NoTrace> clears it, and
;; the run loop prints each line's number while it is set (<Display::TraceLine>).
;; See: <NounStackLow>, <NounStackHigh>, <Statements::Trace>
;; Also: NOUNSTKC (IBSM)
NounStackNumberHigh = $A0

;; The tokenizer's syntax stack: <TextIndex> as it was when each rule began, to back up to if the rule fails.
;; See: <SyntaxStackHigh>, <TextIndex>
;; Also: TXTNDXSTK (IBSM)
TextIndexStack = $A8

.scope Statements continued

;; The first of a statement's two values, which <FirstValue> keeps in <TextIndex> for the routine that runs next: the
;; value POKE stores, PLOT's column, HLIN's left end or VLIN's top row.
FirstValueByte = $C8

.endscope


;; The tokenizer's index of the last character it has matched in <InputBuffer>.
;;
;; It starts at $FF, before the line. When a rule fails, the tokenizer sets it back from <TextIndexStack>. Statements
;; reuse it as a scratch byte once the line is tokenized: `POKE`, `PLOT`, `HLIN` and `VLIN` keep their first value here
;; (<Statements::FirstValue>), and `INPUT` keeps its place in the typed line.
;; See: <TokenIndex>, <TextIndexStack>, <Statements::FirstValue>, <Statements::InputNumberComma>
;; Also: TXTNDX (IBSM)
TextIndex = $C8

;; A byte two routines use for digits: <PrintDecimal> sets its bit 7 once it has printed a digit that is not 0, so the
;; zeros after it print; the tokenizer keeps the place in <InputBuffer> just before a constant's first digit
;; (<Tokenizer::RuleMatched>).
;; See: <PrintDecimal>, <LeadingZero>
;; Also: LEADBL (IBSM)
DigitPlace = $C9

;; The start of the program, PP (2 bytes): its lowest address. The program's lines lie from here up to <HighMemory>.
;;
;; Each line is a length byte (counting itself), the line number (low byte first), the line's tokens and $01, the
;; end-of-line token. Lines are kept in increasing order of their numbers. Entering a line moves the lines below it
;; down to make room, so <ProgramStart> moves down; <Statements::New> sets it to <HighMemory>.
;; See: <HighMemory>, <VariablesEnd>, <FindLine>, <WarmStart>
;; Also: PP (IBSM)
ProgramStart = $CA

;; The end of the variables, PV (2 bytes): the address just past the last one. They lie from <LowMemory> up to here.
;;
;; Each variable is its name (characters with bit 7 set; a string variable's name ends in $40, the $ token), a
;; display flag (1 after `DSP`, otherwise 0), the address of the next variable (2 bytes, the next one's name, which
;; is <VariablesEnd> for the last), and its value: 2 bytes for a number, 2 for each element of an array, and its
;; dimension plus 1 for a string, whose characters end in a byte with bit 7 clear. A memory full error comes when
;; <VariablesEnd> would pass <ProgramStart>.
;; See: <LowMemory>, <ProgramStart>, <Statements::Clr>, <Variables::CompareName>
;; Also: PV (IBSM)
VariablesEnd = $CC

;; The main 16-bit accumulator (2 bytes, low byte first).
;;
;; <GetNumber> leaves a noun's value here, and the arithmetic, the statements and the cassette routines work on it.
;; <Interpreter::RunLine::RunWaiting> also jumps through it to run each token's routine.
;; See: <GetNumber>, <Auxiliary>
;; Also: ACC (IBSM)
Accumulator = $CE

;; A pointer that walks the variables (2 bytes) when <Variables::CompareName> looks a name up.
;;
;; <Operators::Power> counts its multiplications in it instead.
;; See: <Variables::CompareName>, <Display::PrintVariableName>, <Operators::Power>
;; Also: SRCH (IBSM)
SearchPointer = $D0

;; The tokenizer's syntax stack: <TokenIndex> as it was when each rule began, to back up to if the rule fails.
;;
;; Its first byte is also the high byte of <SearchPointer>.
;; See: <SyntaxStackHigh>, <TokenIndex>
;; Also: TOKNDXSTK (IBSM)
TokenIndexStack = $D1

;; A second 16-bit work location (2 bytes): <Operators::Power> keeps the number it multiplies by here.
;; See: <Operators::Power>
;; Also: SRCH2 (IBSM)
SearchPointer2 = $D2

;; The `IF` flag: bit 7 is set while the statement after a false `IF`'s `THEN` is being skipped.
;;
;; <Statements::If> sets it when the condition is 0. The interpreter (<Interpreter::RunLine::CheckSkipping>) then passes
;; over tokens until the next colon or the end of the line, and clears it there, so the statements after a colon run
;; whatever the condition was.
;; See: <Statements::If>, <Interpreter::RunLine>, <Interpreter::RunLine::CheckSkipping>
;; Also: IFFLAG (IBSM)
SkippingStatement = $D4

;; The carriage return flag: bit 7 is set when `PRINT` has printed something and still owes the line a return.
;;
;; Printing a number or a string sets it (<Statements::PrintNumber::NotNegative>,
;; <Statements::PrintString::SetReturnPending>); a semicolon or comma at the end of `PRINT` clears it
;; (<Statements::PrintSemicolonEnd>, <Statements::PrintCommaEnd>), and <Statements::Colon> prints the return at the end
;; of the statement while it is set.
;; See: <Statements::Colon>, <Statements::PrintNumber>, <Statements::PrintString>
;; Also: CRFLAG (IBSM)
ReturnPending = $D5

;; The token the interpreter is about to run (<Interpreter::RunLine::Arrive>), the operator whose priority decides what
;; runs first.
;;
;; `IF` stores the `THEN` token in it so a false condition skips the rest of the statement.
;; See: <Interpreter::RunLine::Arrive>, <Statements::If>
;; Also: VERBNOW (IBSM)
CurrentVerb = $D6

;; The priority of the token waiting to run, which <Interpreter::RunLine::Arrive> compares with the operators on the
;; stack.
;;
;; A left parenthesis and SCRN( set it to $FF (<Operators::LeftParenthesis>), above any operator's, so nothing waiting
;; before the parenthesis runs until the right parenthesis comes.
;; See: <Interpreter::RunLine::Arrive>, <Operators::LeftParenthesis>, <Verbs::Priorities>
;; Also: PRFLAG (IBSM)
VerbPriority = $D7

;; A place to keep X while a routine uses it: the noun stack index, around calls to the Monitor and while a routine
;; walks memory.
;;
;; <Variables::CompareName> also keeps whether a variable name ends in $ in bit 6 here.
;; Also: XSAVE (IBSM)
SavedX = $D8

;; The run flag: bit 7 is set while a program runs, clear for an immediate statement (but for a bug: `INPUT` of a
;; number leaves it set, <Statements::InputNumber>).
;;
;; <Lines::RunFromToken> sets it for each line of a running program; the run loop (<Lines::RunLoop>), errors
;; (<ReportError>) and the display of `DSP` variables check it.
;; See: <Lines::RunFromToken>, <Lines::RunLoop>, <ReportError>
;; Also: RUNFLAG (IBSM)
Running = $D9

;; A second 16-bit accumulator (2 bytes), the other operand of the arithmetic and a pointer for string work.
;; See: <Accumulator>, <Operators::Multiply>, <DivideWithRemainder>
;; Also: AUX (IBSM)
Auxiliary = $DA

;; The address of the line running (2 bytes): its length byte, from which the run loop steps to the next line.
;;
;; `GOSUB` and `FOR` save it, and errors and `TRACE` read the line number through it.
;; See: <Lines::RunFrom>, <TokenPointer>, <Statements::GoSub>, <Statements::For>
;; Also: PR (IBSM)
CurrentLine = $DC

;; The address of the token being run (2 bytes).
;;
;; <Interpreter::ReadNextByte> steps it through the line. `GOSUB` and `FOR` save it to come back to.
;; See: <Interpreter::ReadNextByte>, <CurrentLine>, <Lines::RunFromToken>
;; Also: PX (IBSM)
TokenPointer = $E0

;; A work pointer (2 bytes): the next byte to list (<Lister::FetchByte>), and the place to delete from when a line is
;; replaced.
;; See: <Lister::FetchByte>, <Editor::DeleteLine>
;; Also: P1 (IBSM)
Pointer1 = $E2

;; A work pointer (2 bytes): the line found by <FindLine>, the new start of the program while lines move, and the
;; listed token's flags.
;; See: <FindLine>, <Editor::CloseGap>
;; Also: P2 (IBSM)
Pointer2 = $E4

;; A work pointer (2 bytes): where <FindLine> searches from, the end of a range to list or delete, and a remainder in
;; division.
;; See: <FindLine>, <Statements::ListComma>, <DivideWithRemainder>
;; Also: P3 (IBSM)
Pointer3 = $E6

;; The tokenizer's index of the last token it has written in <InputBuffer>.
;;
;; The tokens go into <InputBuffer> after the line's text: the callers of <Editor::ReadLine> that tokenize the line set
;; it to the line's length, and <Tokenizer::PutToken> adds each token after it. A line that fills the buffer is
;; TOO LONG.
;; See: <TextIndex>, <Tokenizer::PutToken>, <TokenIndexStack>
;; Also: TOKNDX (IBSM)
TokenIndex = $F1

;; A 16-bit number (2 bytes) being built from a constant's digits by the tokenizer (<Tokenizer::RuleMatched>), or
;; printed in decimal by <PrintDecimal>.
;; See: <PrintDecimal>, <Tokenizer::RuleMatched>
;; Also: PCON (IBSM)
DecimalNumber = $F2

.scope Float continued

;; How many operands <Float::MakeOperandsPositive> made positive: its low bit is set when one of the two was
;; negative, so that the product or quotient must be negated.
;;
;; <Float::MakeOperandsPositive> shifts it left and <Float::PositiveAndSwap> adds 1 for each negative operand it makes
;; positive; <Float::FinishMultiplyDivide> shifts the bit out to decide.
;; Also: SIGN (A2RM78)
SignCount = $F3

.endscope


;; The step between line numbers in `AUTO` mode (2 bytes), 10 unless `AUTO` gives one.
;; See: <Statements::Auto>, <Statements::AutoComma>, <AutoLine>
;; Also: AUTOINC (IBSM)
AutoIncrement = $F4

.scope Float continued

;; FP2's exponent, biased by <Float::EXPONENT_BIAS>.
;; Also: X2 (A2RM78)
Exponent2 = $F4

;; FP2's mantissa (3 bytes, high byte first): the second operand.
;; Also: M2 (A2RM78)
Mantissa2 = $F5

.endscope


;; The next line number `AUTO` offers (2 bytes).
;; See: <Statements::Auto>, <AutoIncrement>, <WarmStart>
;; Also: AUTOLN (IBSM)
AutoLine = $F6

;; The `AUTO` flag: bit 7 is set in `AUTO` mode, when the prompt offers the next line number.
;;
;; <Statements::Auto> sets it; `MAN` (<Statements::Man>) and <Statements::New> clear it.
;; See: <Statements::Auto>, <Statements::Man>
;; Also: AUTOFLAG (IBSM)
AutoNumbering = $F8

.scope Float continued

;; FP1's exponent, biased by <Float::EXPONENT_BIAS>.
;; Also: X1 (A2RM78)
Exponent1 = $F8

.endscope


;; A character, or a count: the digit <PrintDecimal> is about to print, or the loop count of the tokenizer's multiply by
;; 10.
;; See: <PrintDecimal>, <Tokenizer::RuleMatched>
;; Also: CHAR (IBSM)
DigitCharacter = $F9

.scope Float continued

;; FP1's mantissa (3 bytes, high byte first): the first operand and the result.
;;
;; <Float::FromInteger> takes a 16-bit integer in its first two bytes, high byte first, and <Float::ToInteger> leaves
;; one there.
;; Also: M1 (A2RM78)
Mantissa1 = $F9

.endscope


;; What <PrintDecimal> prints for a leading zero: 0 prints nothing, $A0 a blank.
;;
;; The lister sets it to a blank so that line numbers line up; the prompt sets it to 0.
;; See: <PrintDecimal>, <Lister::PrintLine>
;; Also: LEADZR (IBSM)
LeadingZero = $FA

;; The number of `FOR` loops active, 0 to 16: an index into the `FOR` stack in page 1.
;; See: <Statements::For>, <Statements::Next>, <ForVariableLow>
;; Also: FORNDX (IBSM)
ForIndex = $FB

.scope Float continued

;; The extension of <Float::Mantissa1> (4 bytes): <Float::Swap> leaves a copy of a mantissa here, and
;; <Float::Multiply> shifts the multiplier through it while <Float::Divide> holds the divisor in it.
;; Also: E (A2RM78)
Extension = $FC

.endscope


;; The number of GOSUBs active, 0 to 16: an index into the `GOSUB` stack in page 1.
;; See: <Statements::GoSub>, <Statements::Return>, <GoSubTokenLow>
;; Also: GOSUBNDX (IBSM)
GoSubIndex = $FC

;; The tokenizer's syntax stack index: the frame of the rule being matched, from $20 down.
;; See: <SyntaxStackHigh>, <Tokenizer::MatchItem>
;; Also: SYNSTKDX (IBSM)
SyntaxStackIndex = $FD

;; A pointer into the syntax table (2 bytes): its low byte is always 0 (<Statements::Clr> clears it), and its high byte
;; selects the page, $EC or $ED. Y is the place in that page.
;; See: <Syntax::Table>, <Tokenizer::StartRule>
;; Also: SYNPAG (IBSM)
SyntaxPage = $FE

;; The `GOSUB` stack's return token addresses, low bytes: <TokenPointer> at each `GOSUB`.
;;
;; <GoSubTokenHigh> holds the high bytes, and <GoSubLineLow> and <GoSubLineHigh> the line (<CurrentLine>) to return to.
;; See: <Statements::GoSub>, <Statements::Return>, <GoSubIndex>
;; Also: STK_00 (IBSM)
GoSubTokenLow = $0100

.scope Registers continued
.scope Stash

;; The 6502's stack page.
Stack = $0100

.endscope
.endscope


;; The `GOSUB` stack: return token addresses, high bytes.
;; Also: STK_10 (IBSM)
GoSubTokenHigh = $0110

;; The `GOSUB` stack: return line addresses, low bytes.
;; Also: STK_20 (IBSM)
GoSubLineLow = $0120

;; The `GOSUB` stack: return line addresses, high bytes.
;; Also: STK_30 (IBSM)
GoSubLineHigh = $0130

;; The `FOR` stack's loop variable addresses, low bytes.
;;
;; Each `FOR` keeps one entry across the columns from here: its variable's address (<ForVariableLow>,
;; <ForVariableHigh>), its step (<ForStepLow>, <ForStepHigh>), the line and token after the `FOR` to loop back to
;; (<ForLineLow> to <ForTokenHigh>) and its limit (<ForLimitLow>, <ForLimitHigh>).
;; See: <Statements::For>, <Statements::To>, <Statements::Step>, <Statements::Next>, <ForIndex>
;; Also: STK_40 (IBSM)
ForVariableLow = $0140

;; The `FOR` stack: loop variable addresses, high bytes.
;; Also: STK_50 (IBSM)
ForVariableHigh = $0150

;; The `FOR` stack: steps, low bytes.
;; Also: STK_60 (IBSM)
ForStepLow = $0160

;; The `FOR` stack: steps, high bytes.
;; Also: STK_70 (IBSM)
ForStepHigh = $0170

;; The `FOR` stack: the `FOR`'s line addresses, low bytes.
;; Also: STK_80 (IBSM)
ForLineLow = $0180

;; The `FOR` stack: the `FOR`'s line addresses, high bytes.
;; Also: STK_90 (IBSM)
ForLineHigh = $0190

;; The `FOR` stack: the token addresses after the `FOR`, low bytes.
;; Also: STK_A0 (IBSM)
ForTokenLow = $01A0

;; The `FOR` stack: the token addresses after the `FOR`, high bytes.
;; Also: STK_B0 (IBSM)
ForTokenHigh = $01B0

;; The `FOR` stack: limits, low bytes.
;; Also: STK_C0 (IBSM)
ForLimitLow = $01C0

;; The `FOR` stack: limits, high bytes.
;; Also: STK_D0 (IBSM)
ForLimitHigh = $01D0

;; Inherit: <Monitor:InputBuffer>
;; Integer BASIC also writes a line's tokens here, after the line's text, and runs an immediate statement from here.
;; Also: IN (A2RM78, A2RM79, IIEROM82, IIETRM85), LBUFF (DOS33, DOS31)
InputBuffer = $0200

.scope Float continued

;; Where the floating-point routines jump on overflow: a JMP the program using them stores in page 3.
;;
;; It is the same location as AppleSoft's ampersand jump.
;; See: <Float::Overflow>
;; Also: OVLOC (A2RM78)
OverflowJump = $03F5

.endscope


;; Inherit: <Monitor:Keyboard>
;; Also: IOADR (A2RM78, A2RM79, IIEROM82, IIETRM85), KBD (A2RM78, A2RM79, IIEROM82, IIETRM85)
Keyboard = $C000

;; Inherit: <Monitor:KeyboardStrobe>
;; Also: KBDSTRB (A2RM78, A2RM79, IIEROM82, IIETRM85)
KeyboardStrobe = $C010

;; Starts Integer BASIC from scratch, the cold start, which the Monitor's Control-B command runs.
;;
;; At $E000. <ColdStart> sets <LowMemory> and <HighMemory> and erases any program, then returns here to fall into the
;; warm start.
;; Also: BASIC (IBSM)
ColdEntry = $E000

;; Enters Integer BASIC keeping its program and variables, the warm start, which the Monitor's Control-C command
;; runs.
;;
;; At $E003. Typing Control-C in a line that INPUT reads also comes here (<Break::CheckLine>).
;; Also: BASIC2 (IBSM)
WarmEntry = $E003

;; Sets the prompt character and prints it.
;; In: A = the prompt character, with its high bit set
;; Keeps: X, Y
SetPrompt = $E006

;; The lister: the routines that print a stored line as text, and that walk its bytes.
.scope Lister

;; Prints a blank if a keyword's character is a letter, to separate the keyword from what follows.
;;
;; The syntax table stores a character as its code less $A0, so bit 5 of the byte is set for the letters and clear for
;; punctuation and digits.
;; In: X = the syntax table byte of the character
;; Out: Pointer2 = $A0 if a blank was printed
;; Keeps: X, Y
;; Entry:
;;   Blank = prints the blank whatever X holds
;; Also: BLANKIFLET (UNKN)
BlankAfterLetter = $E00C

.endscope

.scope Lister continued
.scope BlankAfterLetter

;; Prints a blank whatever X holds, and remembers it in <Pointer2>, so a keyword that follows gets no other.
;; Also: LISTBLANK (UNKN)
Blank = $E011

.endscope
.endscope

.scope Lister continued

;; Fetches the next byte to list, first starting a new, indented line if the cursor is past column 32.
;;
;; The new line is a Return and six blanks.
;; In: Pointer1 = the byte
;; Out: A = the byte, Y = 0, Pointer1 = the byte after it
;; Entry:
;;   PastColumn = takes the column past which to start a new line in A, instead of 32
;; Also: LISTBYTE (UNKN)
NextByteWrapping = $E018

.endscope

.scope Lister continued
.scope NextByteWrapping

;; Fetches the next byte to list, first starting a new line if the cursor is past the column in A.
;; In: A = the column, Pointer1 = the byte
;; Out: A = the byte, Y = 0, Pointer1 = the byte after it
;; Also: LISTBYTECOL (UNKN)
PastColumn = $E01A

.endscope
.endscope

.scope Lister continued

;; Fetches the next byte to list from <Pointer1> and steps <Pointer1> past it.
;; In: Pointer1 = the byte
;; Out: A = the byte, Y = 0, Pointer1 = the byte after it
;; Keeps: X
;; Entry:
;;   Done = returns; the routines around it branch here to return
;; Also: NextByte (IBSM)
FetchByte = $E02A

.endscope

.scope Lister continued
.scope FetchByte

Done = $E034

.endscope
.endscope

.scope Statements continued

;; The comma of LIST with two numbers (token $75): lists from where <Statements::ListLine> stopped up to the second
;; line number.
;;
;; <FindLine::FromPointer3> searches on from <Pointer3>, where the search of <Statements::ListLine> stopped, for the
;; first line numbered at or above the number, and leaves <Pointer3> after that line when the number exists, so that
;; line is listed too.
;; In: X = the noun stack, its top entry the last line number to list, Pointer1 = the next line to list
;; Out: X = the noun stack, one entry higher
;; Also: COMMA_LIST (IBSM)
ListComma = $E035

.endscope

.scope Lister continued

;; Lists the lines from <Pointer1> up to, but not including, <Pointer3>.
;; In: Pointer1 = the first line, Pointer3 = the line to stop at
;; Out: Pointer1 = Pointer3 or past it
;; Also: LISTRANGE (UNKN)
ListLines = $E03B

.endscope

.scope Statements continued

;; LIST alone (token $76): lists the whole program, from <ProgramStart> up to <HighMemory>.
;; Also: LIST (IBSM)
List = $E04B

;; LIST with a number (token $74): lists that line, if it exists, and leaves <Pointer1> ready for
;; <Statements::ListComma>.
;;
;; When the line is missing, <Pointer1> is left at the next line above the number, so LIST 5,30 lists from there.
;; In: X = the noun stack, its top entry the line number
;; Out: X = the noun stack, two entries higher: <FindLine> takes one more, Pointer1 = the line after the one listed,
;;   or the line above the number
;; Also: LISTNUM (IBSM)
ListLine = $E05D

.endscope

.scope Lister continued

;; Lists one line: prints its number, then its tokens as text, and a Return.
;;
;; <Pointer2> remembers what was printed last: 0 after the line number, a constant's marker shifted left, the token
;; that ended a name or text, a keyword's last character less $A0, or $A0 after a blank. Only a name right after the
;; line number, where <Pointer2> is 0, gets a blank before it; a keyword that starts with a letter gets one unless a
;; blank came last, the only value with bit 7 set (<Lister::BlankBeforeKeyword>). X is saved in <SavedX> and restored
;; before the Return.
;; In: Pointer1 = the line's length byte
;; Out: Pointer1 = the next line
;; Uses: A, Y, Pointer2, LeadingZero, Accumulator, DecimalNumber, DigitPlace, DigitCharacter
;; Also: UNPACK (IBSM)
PrintLine = $E06D

.endscope

.scope Lister continued
.scope PrintLine

;; Prints a name or text: the character in A, then every following byte with bit 7 set.
;;
;; Text breaks onto a new line past column 37, later than tokens do.
;; Also: LISTTEXT (UNKN)
PrintText = $E096

;; Prints the text after REM or an opening quote: every byte with bit 7 set, up to the token that ends it.
;; Also: LISTTEXTNXT (UNKN)
CopyText = $E099

;; Lists a token: ends the line at the end-of-line token; otherwise finds the token's text in the syntax table and
;; prints it.
;;
;; Tokens below $51 are counted in the page at <Syntax::SecondPage> ($ED00), the rest in the page at <Syntax::Table>
;; ($EC00), whose count starts at $50. Each keyword is stored with its last character lowest, and the count goes
;; down from the top of the page: a keyword's first character is a character byte whose neighbor above is either not
;; a character or the last character of another keyword (bit 6 set). The X-th such character from the top starts
;; token X's text.
;; Also: LISTTOKEN (UNKN)
PrintToken = $E0A3

.endscope
.endscope

;; The routines of the operator tokens: arithmetic, comparisons and `AND`, `OR` and `NOT`, for numbers and strings,
;; and the parentheses, which mark where a substring, an array element or a string being stored to starts.
;;
;; Each takes its operands off the noun stack and pushes its result. The scope is in pieces through the ROM, in
;; address order; this first piece is a substring's parenthesis and comma.
.scope Operators

;; The opening parenthesis of a substring in an expression (token $2A): A$(n) starts the string at character n.
;;
;; The range's end stays where it was, and the start must stay before it: A$(0), or a start past the end, is a STRING
;; error.
;; In: X = the noun stack: the position, above the string's range and address
;; Out: X = the noun stack, its top entry the string's range, VerbPriority = $FF
;; Errors: STRING, >255 for a position above 255
;; Entry:
;;   CheckRange = checks a range
;;   StringError = the STRING error
;;   ToReportError = reports the error whose message's offset is in Y
;; Also: PAREN_SUBSTR (IBSM)
Substring = $E0FB

.endscope

.scope Operators continued
.scope Substring

;; Checks a substring's range: carry clear passes, and ends the token as <Operators::SubstringComma> does; carry set
;; is the STRING error.
;; In: carry = clear if the range is good
;; Also: CHKSTRRNG (UNKN)
CheckRange = $E102

;; The STRING error.
;; Also: PrintErr05 (IBSM)
StringError = $E104

;; Reports the error whose message's offset is in Y, for the branches nearby.
;; In: Y = the message's offset from <Messages::GreaterThan32767>
;; Also: STRERRMESS (UNKN)
ToReportError = $E106

.endscope
.endscope

.scope Operators continued

;; The comma of a substring (token $23): A$(m,n) ends the string after character n.
;;
;; n may not be less than m - 1, which leaves the string empty, nor past the string's present end.
;; In: X = the noun stack: the second position, above the string's range
;; Out: X = the noun stack, its top entry the string's range, VerbPriority = $FF
;; Errors: STRING, >255 for a position above 255
;; Entry:
;;   Finish = ends the token as a left parenthesis does
;; Also: COMMA_SUBSTR (IBSM)
SubstringComma = $E109

.endscope

.scope Operators continued
.scope SubstringComma

;; Ends a substring token the way a left parenthesis ends, so the operators before it wait
;; (<Operators::LeftParenthesis>).
;; Also: SUBSTRDONE (UNKN)
Finish = $E115

.endscope
.endscope

;; The helpers of the string tokens.
.scope Strings

;; Takes a character position, counted from 1, off the noun stack and returns it counted from 0.
;; In: X = the noun stack, its top entry the position
;; Out: A = the position less 1, X = the noun stack, one entry higher, Accumulator = the position, Y = 0, carry = set
;; Errors: STRING for 0, >255 for a position above 255
;; Also: GETSTRNDX (UNKN)
GetPosition = $E118

.endscope

.scope Operators continued

;; The opening parenthesis of a string being assigned to (token $42): A$(n)="..." stores from character n on.
;;
;; The position can be anywhere in the string or just after its end, so the string cannot get a gap.
;; In: X = the noun stack: the position, above the variable's range and address
;; Out: X = the noun stack, its top entry the variable's range, VerbPriority = $FF
;; Errors: STRING, >255 for a position above 255
;; See: <Statements::LetString>
;; Also: PAREN_STRDEST (UNKN)
StringDestination = $E121

.endscope

.scope Strings continued

;; Reports the MEM FULL error, for <SetVariableSize>.
;; Also: PrintErr03 (IBSM)
MemoryFull = $E12C

.endscope

.scope Statements continued

;; DIM of a string (token $4E, and $43 after a comma): reserves room for a string of n characters.
;;
;; A new variable gets 2 bytes for its value (<Variables::CompareName>), so DIM can only size the variable created last,
;; the one whose next-variable address is still <VariablesEnd>; DIM of any other is a DIM error. It moves
;; <VariablesEnd>, and that address, past n + 1 bytes: the characters and the byte that ends them.
;; In: X = the noun stack: the length, above the variable's range and address
;; Out: X = the noun stack, all three entries taken off
;; Errors: STRING for a length of 0, >255 for one above 255, MEM FULL, DIM
;; Also: DIMSTR (IBSM)
DimString = $E130

.endscope


;; Makes the newest variable's value Accumulator bytes long, plus 1 with carry set.
;;
;; The address after the value goes in both the variable's next-variable field, the two bytes before its value, and
;; <VariablesEnd>, if it stays below <ProgramStart>.
;; In: X = the noun stack, its top entry the variable's value's address, Accumulator = the size, carry = set to add a
;;   byte
;; Out: X = the noun stack, one entry higher, VariablesEnd = the end of the value, Auxiliary = the variable's
;;   next-variable field, Y = $FF
;; Errors: MEM FULL, DIM for a variable that is not the newest
;; Entry:
;;   DimError = the DIM error
;;   ToReportError = reports the error whose message's offset is in Y
;; Also: SETVARSIZE (UNKN)
SetVariableSize = $E134

.scope SetVariableSize

;; The DIM error.
;; Also: DimErr (IBSM)
DimError = $E16D

;; Reports the error whose message's offset is in Y, for the branches nearby.
ToReportError = $E16F

.endscope

.scope Strings continued

;; Reads a line with the ? prompt, then assigns it to the string variable as <Statements::LetString> does.
;;
;; It pushes the typed line as a string: address $0200 (<InputBuffer>) and the range 0 to the line's length. A
;; Control-C in the line goes to the warm start (<ReadInputLine>).
;; In: X = the noun stack: the variable's range and address
;; Out: X = the noun stack, the variable's two entries taken off
;; Errors: `STR OVFL`
;; Also: INPUTSTR (IBSM)
ReadLineInto = $E171

.endscope

.scope Statements continued

;; String assignment (token $70): copies the source string's range into the variable, from the variable's start
;; position, and ends it there.
;;
;; A character past the room DIM gave is a `STR OVFL` error.
;; In: X = the noun stack: the source's range and address above the variable's range and address
;; Out: X = the noun stack, all four entries taken off
;; Errors: `STR OVFL`
;; See: <Strings::FindRoom>, <Operators::StringDestination>
;; Also: LET_STR (UNKN)
LetString = $E18C

.endscope

.scope Strings continued

;; Points <Auxiliary> at the destination string and works out how many characters it can hold.
;;
;; The two bytes before a value are the next variable's address, so the low byte of that address, less the value's
;; address, less 1 for the ending byte, is the room DIM gave.
;; In: X = the noun stack, with the variable's address at X+1
;; Out: Auxiliary = the variable's address, Pointer2 = the number of characters it can hold, Y = 0
;; Keeps: X
;; Also: GETSTRROOM (UNKN)
FindRoom = $E1BC

.endscope

.scope Operators continued

;; String comparison with = (token $39): replaces two strings with 1 if they are the same, 0 if not.
;;
;; The strings are compared a character at a time over their ranges; they are equal only if both ranges run out
;; together.
;; In: X = the noun stack: two strings, each a range above an address
;; Out: X = the noun stack, three entries higher, its top entry the result
;; Uses: A, Y, Accumulator, Auxiliary, Pointer2
;; See: <Operators::StringNotEqual>
;; Also: EQ_STR (UNKN)
StringEqual = $E1D7

;; String comparison with # (token $3A, not equal): the opposite of <Operators::StringEqual>.
;; In: X = the noun stack: two strings, each a range above an address
;; Out: X = the noun stack, three entries higher, its top entry the result
;; Also: NE_STR (UNKN)
StringNotEqual = $E21C

;; Multiplication (token $14): replaces the top two numbers with their product.
;;
;; <Operators::TakeMagnitudes> makes both numbers positive and keeps the product's sign. The product is built a bit of
;; the multiplier at a time, from the top: the partial product doubles each step and gains the multiplicand when the
;; bit is 1. A bug: only the doublings are checked, each for a partial product whose bit 14 is set, so an addition
;; that carries into bit 15 goes through unless the doubling after it finds bit 14 set, and an addition for the
;; multiplier's last bit has no doubling after it: 3 * 16000 gives -17536 and 6 * 12288 gives 8192 instead of the
;; >32767 error.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, one entry higher, its top entry the product
;; Errors: >32767 when a doubling finds bit 14 of the partial product set, or for an operand of -32768
;; Uses: A, Y, Accumulator, Auxiliary, Pointer2, Pointer3
;; Entry:
;;   PushResult = pushes the result in <Pointer3>
;; Also: MULT (IBSM)
Multiply = $E222

.endscope

.scope Operators continued
.scope Multiply

;; Pushes <Pointer3> as the result, negated when the sign kept in the high byte of <Pointer2> says so.
;;
;; MOD and division end here too.
;; In: Pointer3 = the magnitude, Pointer2+1 = bit 7 set for a negative result, Y = 0, X = the noun stack
;; Out: X = the noun stack, its top entry the result
;; Errors: >32767 for a negative result whose magnitude is $8000
;; Also: MultEnd (IBSM)
PushResult = $E244

.endscope
.endscope

.scope Operators continued

;; Takes two numbers off the noun stack as positive values for multiplication or division.
;;
;; The high byte of <Pointer2> starts as $55 (%01010101) and is shifted left for each negative operand, so its top
;; bit, set after one shift and clear after none or two, ends up as the sign of the result.
;; In: X = the noun stack: two numbers
;; Out: Auxiliary = the top number's magnitude, Accumulator = the one below's magnitude, Pointer3 = 0, Y = 16 (the bits
;;   to work), Pointer2+1 = bit 7 set for a negative result, X = the noun stack, two entries higher
;; Errors: >32767 for an operand of -32768
;; Entry:
;;   Done = returns; <Operators::Multiply::PushResult> branches here
;; Also: MDARGS (UNKN)
TakeMagnitudes = $E254

.endscope

.scope Operators continued
.scope TakeMagnitudes

;; Moves <Accumulator> to <Auxiliary> and takes the next number off the noun stack into <Accumulator>, made
;; positive.
;; Also: POPABS (UNKN)
TakeOne = $E25B

Done = $E279

.endscope
.endscope

.scope Operators continued

;; MOD (token $1F): replaces two numbers with the remainder of dividing the lower by the top.
;;
;; <DivideWithRemainder> divides, leaving the remainder in <Pointer3> and Y = 0, so the branch always goes to
;; <Operators::Multiply::PushResult>. The remainder takes the sign a quotient would have: 7 MOD -2 is -1.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, one entry higher, its top entry the remainder
;; Errors: >32767 for a division by 0, or for an operand of -32768
;; See: <DivideWithRemainder>, <Operators::Divide>
;; Also: MOD (IBSM)
Mod = $E27A

.endscope

;; The line input of the command loop and of INPUT, and the routines that store and delete program lines.
.scope Editor

;; Reads a line for INPUT of numbers into <InputBuffer>, with the ? prompt.
;;
;; INPUT has printed the ? already; the prompt character becomes ? so a line cancelled with Control-X is prompted
;; again with it.
;; Out: Y = the index of the underline that ends the line, X = $FF
;; See: <ReadNumberLine>
;; Also: GETQLINE (UNKN)
ReadInputLine = $E280

.endscope

;; The routines of the function tokens: `ABS`, `SGN`, `PEEK`, `RND`, `PDL`, `LEN(`, `ASC(` and `SCRN(`.
;;
;; Each takes its argument off the noun stack and pushes its value. The scope is in pieces through the ROM, in
;; address order.
.scope Functions

;; SCRN( (token $3D): replaces a column and a row with the color of that lo-res block, 0 to 15.
;;
;; A text byte holds two lo-res blocks: the even row in the low nibble, the odd row in the high nibble. The row is not
;; checked against the screen.
;; In: X = the noun stack: the column, then the row on top
;; Out: X = the noun stack, one entry higher, its top entry the color, VerbPriority = $FF
;; Errors: >255 for a column or row above 255
;; Also: SCRN (IBSM)
Scrn = $E28A

;; The comma of SCRN( (token $3E): nothing to do, as <Functions::Scrn> takes both numbers.
;; Also: COMMA_SCRN (IBSM)
ScrnComma = $E2AB

.endscope


;; Sets up memory for a 4K machine, then falls into the warm start; nothing in the ROM calls it.
;; See: <Memory::SetFor4K>
;; Also: COLD4K (UNKN)
ColdStart4K = $E2B0

;; The warm start: prints a Return, then reads and handles lines typed at the > prompt, forever.
;;
;; In `AUTO` mode the prompt is followed by the next line number, which the line typed starts with as if it had been
;; typed: <PrintDecimal> also puts the digits in <InputBuffer>.
;; Entry:
;;   Prompt = without the Return; the end of each line, and errors, come back here
;; Also: WARM (IBSM)
WarmStart = $E2B3

.scope WarmStart

;; Prompts for the next line: >, and the next line number in `AUTO` mode.
;; Also: CMDPROMPT (UNKN)
Prompt = $E2B6

;; Reads a line and tokenizes it, then runs it or stores it.
;;
;; The tokenizer starts at the top of the syntax table, $EDFF, with <TextIndex> before the line's first character
;; and <TokenIndex> at the end of its text, where the tokens will go. When it returns, the code after the call
;; points <TokenPointer> at the first token.
;; Also: CMDLINE (UNKN)
ReadCommand = $E2D1

.endscope

.scope Editor continued

;; Stores a numbered line in the program, replacing any line with the same number, or deletes the line if nothing
;; follows its number.
;;
;; It returns to the prompt. In `AUTO` mode it adds the step to the next line number first.
;; In: TokenPointer = the line's first token, the constant marker of its number, TextIndex = the index in
;;   <InputBuffer> before it, TokenIndex = the index of its last token, X = 0
;; Errors: MEM FULL if the line would reach the variables
;; Also: STORELINE (UNKN)
StoreLine = $E2F9

.endscope


;; Reports the MEM FULL error.
;;
;; At $E36B, which Programmer's Aid jumps to.
;; Also: MEMFULL (IBSM)
MemoryFullError = $E36B

.scope Statements continued

;; The comma of DEL (token $0A): DEL m,n deletes the lines from where <Statements::Del> left off through line n.
;;
;; <Statements::Del> has removed line m, if it existed, and left the address of the line after it in <Pointer1>.
;; In: X = the noun stack, its top entry the last line number, Pointer1 = the first line to delete
;; Out: X = the noun stack, two entries higher: <FindLine::PopFromPointer3> takes one more
;; See: <FindLine::PopFromPointer3>
;; Also: COMMA_DEL (IBSM)
DelComma = $E36F

;; DEL (token $09): deletes the line with the number on the noun stack, if there is one.
;; In: X = the noun stack, its top entry the line number
;; Out: X = the noun stack, two entries higher: <FindLine> takes one more, Pointer1 = the line after it
;; See: <Statements::DelComma>
;; Also: DEL (IBSM)
Del = $E387

.endscope

.scope Editor continued

;; Deletes the line numbered <Accumulator> if it exists, leaving <Pointer1> at the line after it: where a line
;; numbered <Accumulator> goes.
;;
;; <FindLine> leaves <Pointer3> after the line when it exists, and equal to <Pointer2> when it does not; then
;; <Editor::CloseGap> only copies each byte onto itself.
;; In: Accumulator = the line number, X = the noun stack
;; Out: Pointer1 = the line after it, ProgramStart = the new start of the program, X = one higher (<FindLine> takes
;;   an entry off the noun stack), Y = 0, carry = set
;; Also: DELLINE (UNKN)
DeleteLine = $E38A

;; Moves the bytes from <ProgramStart> up to <Pointer2> to end at <Pointer3>, from the top down, removing what lay
;; between <Pointer2> and <Pointer3>.
;; In: Pointer2 = the end of what is kept, Pointer3 = where it ends up
;; Out: ProgramStart = Pointer3 = the new start of the program, Y = 0, carry = set
;; Keeps: X
;; Also: CLOSEGAP (UNKN)
CloseGap = $E395

.endscope


;; The loop of <PrintMessage>, four bytes before its entry: prints a character of a message, then goes on with the
;; next.
;; In: A = the character, Y = its offset from <Messages::GreaterThan32767>
PrintMessageCharacter = $E3C0

;; Prints the message at offset Y in the message table.
;;
;; The messages (<Messages::GreaterThan32767>) have bit 7 set on every character but the last.
;; In: Y = the message's offset from <Messages::GreaterThan32767>
;; Out: Y = the offset of its last character
;; Keeps: X
;; See: <Messages::PrintError>
;; Also: ERRORMESS (IBSM)
PrintMessage = $E3C4

.scope Editor continued

;; Reads a line into <InputBuffer> from index Y, after the prompt has been printed, and marks its end with an
;; underline.
;;
;; The underline replaces the Return; the syntax table's last rule matches it as the end of the line.
;; In: Y = where in <InputBuffer> the line starts
;; Out: Y = the index of the underline, X = $FF, A = the underline
;; See: <GetLine::NextCharacter>, <WarmStart>, <Editor::ReadInputLine>
;; Also: GETCMD (IBSM)
ReadLine = $E3CE

.endscope


;; Reports the TOO LONG error.
;; Also: ErrTooLong (IBSM)
TooLongError = $E3DE

;; Reports an error: prints *** and the message at offset Y, then `ERR` and a bell, and leaves the statement.
;;
;; Typed lines go back to the prompt. In a running program <Messages::StopOrRetype> decides: the error stops the program
;; with the line's number, unless INPUT is reading numbers, which asks for the line again.
;; In: Y = the message's offset from <Messages::GreaterThan32767>
;; Entry:
;;   LeaveLine = leaves for the prompt, or for <Messages::StopOrRetype> while a program runs
;; See: <Messages::PrintError>
;; Also: ERRMESS (IBSM)
ReportError = $E3E0

.scope ReportError

;; Leaves for the prompt, or for <Messages::StopOrRetype> while a program runs.
;; In: negative = set while a program runs
;; Also: LEAVELINE (UNKN)
LeaveLine = $E3E5

.endscope

;; The tokenizer: a backtracking pattern matcher over the syntax table, whose pieces jump to each other as it goes.
;;
;; A rule is a list of alternatives, each a list of items, read downward through the table. Y holds the place in the
;; page that <SyntaxPage> points to, <TextIndex> the last character of the line matched, <TokenIndex> the last token
;; written. When an item calls another rule, the tokenizer pushes a frame on the syntax stack (<SyntaxStackLow>,
;; <SyntaxStackHigh>) with the place to return to, and <TextIndex> and <TokenIndex> as they were (<TextIndexStack>,
;; <TokenIndexStack>), so a rule that fails can put them back and let the caller try another alternative. The items
;; are:
;;
;; - $80-$FF, a character: the line's next character, after skipping blanks, must be this one. The low 6 bits are the
;;   character less $A0 ($A0-$DF can be matched). Two values are classes instead: $80 or $C0 (<Syntax::ITEM_LETTER>)
;;   matches any letter and $81 or $C1 (<Syntax::ITEM_DIGIT>) any digit, and copy the character into the tokens.
;;   Consecutive characters form a keyword; when a keyword is matched, its token is written (<Tokenizer::GotKeyword>).
;; - $00: a SYNTAX error. It ends the lists where nothing else could be right.
;; - $01: copies one character of a string, unless it is a double quote or the end of the line; the item after it
;;   repeats it. $02 does the same up to the end of the line, for REM.
;; - $03: the line is matched: the tokenizer returns.
;; - $04-$7D: calls rule n, the low 5 bits, through <RuleStarts>. Rule 0 is a numeric constant, whose digits are turned
;;   into a 16-bit value when it returns (<Tokenizer::RuleMatched>).
;; - $7F repeats the item before it, and $7E the two items before it, as long as they match: lists such as PRINT's.
;;
;; Bit 6 marks an alternative's last item: once it matches, the rule has matched. When an item fails, the tokenizer
;; looks at the item before it: a call with bits 7-5 = 001 ($20-$3F) means the rest is optional, and the rule has
;; matched without it. Otherwise it restores <TextIndex> and <TokenIndex> and skips down past the alternative's last
;; item to try the next alternative. A character or a call with bit 5 set says another alternative follows; after a
;; call without it ($40-$5F) none does, and the rule fails, which fails the item in the rule that called it.
.scope Tokenizer

;; Matches a character item: compares the table's character with the line's next one.
;;
;; A holds the item's low 6 bits shifted right, and the carry their lowest bit; ROL puts them back together.
;; In: A = the item's low 6 bits shifted right, carry = their lowest bit, X = the index in <InputBuffer> of the line's
;;   next character, after blanks, Y = the item
;; Also: MATCHCHAR (UNKN)
MatchCharacter = $E3ED

;; A keyword matched: works out its token and hands it to <Tokenizer::WriteKeywordToken>.
;;
;; The token is the number of keywords from this one to the top of the page, plus the page's first byte: $50 for the
;; page at $EC00, 0 for the page at $ED00. A walks up the page with the next byte's bits: after LSR and EOR, bit 6 is
;; set when the byte below has bit 7 clear, so ORA gives $C0 or more for a keyword's last character: one with bit 6
;; set, or with a byte below it that is not a character. The lister (<Lister::PrintLine>) counts first characters,
;; down from the top.
;; In: X = the index of the keyword's last character in <InputBuffer>, Y = the item, its last character
;; Also: GOTKEYWORD (UNKN)
GotKeyword = $E400

;; Writes A as the next token in <InputBuffer>, after the line's text.
;; In: A = the token
;; Out: X = TokenIndex = the token's index in <InputBuffer>
;; Errors: TOO LONG if the tokens would run past the end of the buffer
;; Keeps: A, Y
;; Entry:
;;   Done = returns; <Tokenizer::RuleItem> returns from the tokenizer here
;; Also: PUTTOKEN (UNKN)
PutToken = $E41C

.endscope

.scope Tokenizer continued
.scope PutToken

Done = $E425

.endscope
.endscope

.scope Tokenizer continued

;; Matches a character item ($80-$FF) against the next character in the line, skipping blanks.
;;
;; Every character at or below $A0 (a blank or a control character) is skipped.
;; In: Y = the item
;; Entry:
;;   NextKeyCharacter = continues a keyword, with X already at the last character matched
;; Also: CHARITEM (UNKN)
CharacterItem = $E426

.endscope

.scope Tokenizer continued
.scope CharacterItem

;; Continues a keyword, with X already at the last character matched.
;; In: X = the index of the last character matched, Y = the item
;; Also: NEXTKEYCHAR (UNKN)
NextKeyCharacter = $E428

.endscope
.endscope

.scope Tokenizer continued

;; The item at Y failed: lets the rule match without the rest if the item before it was optional, or tries the rule's
;; next alternative, or fails the rule and passes the failure to its caller.
;; In: Y = the item that failed
;; Also: ITEMFAILED (UNKN)
ItemFailed = $E448

;; An item $03-$7F: $03 ends the line, $7E and $7F repeat an item, and the rest call a rule.
;;
;; The flags are those of comparing the item with 3.
;; In: A = the item, Y = its place, X = the frame of the rule being matched
;; Errors: TOO LONG when the syntax stack is full
;; Also: RULEITEM (UNKN)
RuleItem = $E470

;; Calls rule n: pushes a frame with the place to come back to and where the line and the tokens stand, then starts the
;; rule.
;; In: A = the item, X = the new frame, Y = the item's place
;; Also: CALLRULE (UNKN)
CallRule = $E47D

;; Tokenizes from a rule of the syntax table: A, doubled, is its place, and its top bit the page.
;;
;; The page's high byte is $EC or $ED: half of $EC, shifted back left with the bit from A, so a rule can start at an odd
;; address only, the one after 2 x A. The command loop starts with A = $FF (the line's top rule, at $EDFF) and INPUT of
;; numbers with A = $15 (at $EC2B); <Tokenizer::CallRule> comes here for each rule a rule calls. Called from outside,
;; it returns when the line is matched, and reports any error itself.
;; In: A = the rule's place halved, with the page in bit 7, X = <SYNTAX_STACK_EMPTY> or the new frame,
;;   TextIndex = the index in <InputBuffer> before the text, TokenIndex = the index before the first token
;; Out: TextIndex = the last character matched, TokenIndex = the last token written, carry = set
;; Errors: SYNTAX, TOO LONG, >32767 for a constant above 32767
;; See: <RuleStarts>, <WarmStart>, <Statements::InputNumber>
;; Also: STARTRULE (UNKN)
StartRule = $E491

;; Moves Y up to repeat an item: $7F goes up one, to the item before, $7E up two.
;;
;; The flags are those of comparing the item with $7E.
;; In: Y = the item's place
;; Also: REPEATITEM (UNKN)
RepeatItem = $E498

;; Matches the item at Y.
;; In: X = the frame of the rule being matched, Y = the item
;; Entry:
;;   ToReportError = reports the error whose message's offset is in Y
;; Also: MATCHITEM (UNKN)
MatchItem = $E49C

.endscope

.scope Tokenizer continued
.scope MatchItem

;; Reports the error whose message's offset is in Y, for the branches nearby.
;; In: Y = the message's offset from <Messages::GreaterThan32767>
;; Also: TOKERROR (UNKN)
ToReportError = $E4A6

.endscope
.endscope

.scope Tokenizer continued

;; Copies the character at X into the tokens, unless it ends the text: a quote ends a string, the underline ends the
;; line.
;;
;; Letters and digits matched by a class item come here too, with the carry clear. A character that ends the text
;; goes on to <Tokenizer::NextItem> with Y at the copying item, so the repeat after it counts as matched.
;; In: X = the character's index in <InputBuffer>, Y = the item, carry = set to stop at a quote
;; Also: COPYCHAR (UNKN)
CopyCharacter = $E4B1

;; Writes A as a token, then goes on after the item at Y.
;; In: A = the token, Y = the item just matched
;; Also: PUTTOKNEXT (UNKN)
PutTokenAndNext = $E4C0

;; Goes on after the item below Y without writing anything: to the next item, or back to the caller if that one was
;; the alternative's last item (bit 6 set).
;; In: Y = one above the item just matched
;; Entry:
;;   WithFrame = with X already the frame and Y the item just matched
;; Also: NEXTITEM (UNKN)
NextItem = $E4C4

.endscope

.scope Tokenizer continued
.scope NextItem

;; Goes on after the item at Y, with X already the frame.
;; In: X = the frame, Y = the item just matched
;; Also: NEXTITEMX (UNKN)
WithFrame = $E4C7

.endscope
.endscope

.scope Tokenizer continued

;; The rule has matched: returns to the item that called it, then goes on after that item.
;;
;; When the item called rule 0, a numeric constant, the digits it copied into the tokens are turned into a value: the
;; first digit stays, as the constant's marker, and the value's low and high bytes replace the rest.
;; In: X = the frame of the rule that matched
;; Errors: >32767 if the value does not fit in 15 bits
;; Also: RULEMATCHED (UNKN)
RuleMatched = $E4CD

.endscope


;; Prints a 16-bit number in decimal, as five places with the leading zeros printed as <LeadingZero> says.
;;
;; At $E51B, where Programmer's Aid calls it. The number is unsigned (0 to 65535). Each place is found by subtracting
;; its power of ten as many times as it goes. While `AUTO` mode is on, each character printed is also stored in
;; <InputBuffer> at Y, so the line number the `AUTO` prompt shows becomes the start of the line typed.
;; In: A = the high byte, X = the low byte, LeadingZero = 0 to drop leading zeros, or the character to print for each
;;   ($A0, a blank), Y = where in <InputBuffer> the characters go, in `AUTO` mode
;; Out: X = $FF, Y = past the characters stored, in `AUTO` mode
;; Uses: A, DecimalNumber, DigitCharacter, DigitPlace
;; See: <LeadingZero>, <WarmStart>
;; Also: PRDEC (IBSM)
PrintDecimal = $E51B

.scope PrintDecimal

;; Prints the character in A, and copies it into <InputBuffer> at Y in `AUTO` mode.
;; Also: PRDEC5 (IBSM)
PrintCharacter = $E554

;; Goes on to the next place, or returns after the units.
;; Also: PRDEC6 (IBSM)
NextPlace = $E55F

;; The low bytes of the powers of ten it subtracts, by place: 1, 10, 100, 1000 and 10000.
;; Also: NUMLOW (IBSM)
PowersOfTenLow = $E563

;; The high bytes of the powers of ten, as <PowersOfTenLow>.
;; Also: NUMHI (IBSM)
PowersOfTenHigh = $E568

.endscope


;; Finds the first line whose number is at least <Accumulator>, searching from the start of the program.
;;
;; The two comparisons of a line's number use the carry from the one before, so each is off by one in the way that
;; matters: the first returns with carry set for a number above Accumulator, the second with carry clear for
;; Accumulator itself.
;; It falls through <FindLine::PopFromPointer3>'s INX, so it takes an entry off the noun stack too: `LIST` with a
;; number, `DEL` and storing a line rely on that.
;; In: Accumulator = the line number
;; Out: X = one entry higher, Pointer2 = the line found, or <HighMemory> if there is none, carry = clear if its
;;   number is Accumulator, set if not, Pointer3 = the line after Pointer2 when the number is Accumulator, otherwise
;;   Pointer2
;; Uses: A, Y
;; Keeps: Accumulator
;; Entry:
;;   PopFromPointer3 = takes an entry off the noun stack (INX), then searches from Pointer3
;;   FromPointer3 = searches from Pointer3, keeping X
;; Also: FINDLINE (UNKN)
FindLine = $E56D

.scope FindLine

;; Takes an entry off the noun stack, then searches from the line at <Pointer3>.
;; In: Accumulator = the line number, Pointer3 = the line to start at
;; Out: X = one entry higher, the rest as <FindLine>'s
;; Also: FINDP3POP (UNKN)
PopFromPointer3 = $E575

;; Searches from the line at <Pointer3>: the next line to look at.
;; In: Accumulator = the line number, Pointer3 = the line to start at
;; Also: FINDFROMP3 (UNKN)
FromPointer3 = $E576

.endscope

.scope Statements continued

;; `NEW` (token $0B): leaves `AUTO` mode and discards the program, then the variables (falls into <Statements::Clr>).
;; Uses: A
;; Keeps: X, Y
;; Also: NEW (IBSM)
New = $E5AD

;; `CLR` (token $0C): discards the variables, and the `FOR` and `GOSUB` stacks.
;;
;; It also clears <SyntaxPage>, whose low byte must be 0, and $1D (<Clr::Cleared>).
;; Uses: A
;; Keeps: X, Y
;; See: <Statements::New>, <Statements::Run>
;; Also: CLR (IBSM)
Clr = $E5B7

.endscope

;; Finding a variable by its name, and creating it when it is new.
;;
;; The variables lie from <LowMemory> to <VariablesEnd>, each its name, then its `VariableFields`: a display flag,
;; the address of the next variable and the value. The lookup walks them through <SearchPointer>, comparing each
;; name with the one at <TokenPointer>. It is part of the interpreter's loop: <Interpreter::RunLine> branches to
;; <Variables::Find> for a name, and the lookup branches back.
.scope Variables

;; An unused instruction that falls into <Variables::ToMemoryFull>; nothing in the ROM reaches it.
;; Also: UNUSED_MEMFULL (UNKN)
UnusedLoad = $E5CC

;; The MEM FULL error, for a new variable that would reach the program.
;; Also: ErrMemFull (IBSM)
ToMemoryFull = $E5CE

;; Compares the name at <TokenPointer> with the variable at <SearchPointer>, and goes on to the next variable if it
;; differs (falls into <Variables::Next>).
;;
;; A name in the program is its characters, then <TOKEN_DOLLAR> for a string, then a token. Bit 7 of <SavedX> stays
;; set for a numeric name; <TOKEN_DOLLAR> clears it, for <Variables::Find>.
;; In: SearchPointer = the variable to compare, TokenPointer = the name
;; Entry:
;;   Begin = with Y already $FF
;;   SkipNameByte = skips the variable's name from the byte in A, at Y
;; Also: CMPVARNAME (UNKN)
CompareName = $E5D1

.endscope

.scope Variables continued
.scope CompareName

;; Compares, with Y already $FF.
;; Also: CMPVARNAMEY (UNKN)
Begin = $E5D3

;; Skips the variable's name from the byte in A, which is at Y - 1 once Y is stepped.
SkipNameByte = $E5E6

.endscope
.endscope

.scope Variables continued

;; Goes on with the variable at A (low) and Y (high), unless that is the end of the variables, <VariablesEnd>.
;;
;; At the end the name is new: it is added at <VariablesEnd>, with a display flag of 0 and a value of 0, and the
;; search goes on from it, which finds it.
;; In: A/Y = the variable, TokenPointer = the name
;; Errors: MEM FULL if the new variable would reach <ProgramStart>
;; Also: TRYVAR (UNKN)
Next = $E5F2

;; Looks up the variable whose name starts at <TokenPointer>, from <LowMemory>, pushes its address and goes on with
;; the line.
;;
;; A numeric variable pushes the address of its 2-byte value. A string pushes its address and above it a range from
;; 0 to its length, found by counting the characters before the byte that ends it. The display flag goes in the
;; <NounStackNumberHigh> byte of the address entry, where the assignment routines look for it. TokenPointer ends on
;; the token after the name. The interpreter branches here, and this branches back into <Interpreter::RunLine>.
;; In: TokenPointer = the name's first character, X = the noun stack
;; Out: X = the noun stack with the variable pushed, Y = 0 for a number, then the interpreter goes on at the token
;;   after the name
;; Errors: MEM FULL if a new variable would reach the program
;; Entry:
;;   NameEnded = the name at <TokenPointer> has ended at Y: the variable at <SearchPointer> matches if its name
;;     ends too
;; Also: LOOKUPVAR (UNKN)
Find = $E640

.endscope

.scope Variables continued
.scope Find

;; The name at <TokenPointer> has ended at Y: the variable at <SearchPointer> matches if its name ends here too.
NameEnded = $E646

.endscope
.endscope

.scope Interpreter continued

;; Runs the tokens of a line, starting at <TokenPointer>, by operator priority, until the end-of-line token finishes
;; it.
;;
;; The 6502's stack holds the tokens waiting to run, starting with token 0, and X the noun stack. When the line's
;; end arrives, every waiting token runs, and token 0's routine, <Statements::BeginLine>, returns from here.
;;
;; While a false `IF`'s statement is skipped (<SkippingStatement>), its operands are pushed but nothing takes them
;; off, and each constant or string steps X down a second time, so it takes two entries. They stay for the rest of
;; the line; the next line starts with an empty stack. By the code, skipped operands that fill the stack's 32 entries
;; are the noun stack's error (<PushNoun>).
;; In: TokenPointer = the first token
;; Uses: all
;; See: <Verbs::Priorities>, <Verbs::RoutinesLow>
;; Entry:
;;   NextItem = after an operand, with Y not 0
;;   ReadItem = after an operand, with Y = 0
;;   Arrive = runs the token in A, as it arrives
;;   Wait = steps past the arriving token and makes it wait
;; Also: EXECLINE (UNKN)
RunLine = $E679

.endscope

.scope Interpreter continued
.scope RunLine

;; Takes the next item at <TokenPointer>: a constant, a name or a token.
NextItem = $E682

;; Takes the next item, with Y already 0.
ReadItem = $E684

CheckSkipping = $E6C3

;; A token arrives: lets the waiting tokens that come first run, then makes it wait.
;;
;; Each <Verbs::Priorities> byte holds two priorities with their bits interleaved: the even bits
;; (<ARRIVING_PRIORITY>) are the priority on arrival, the odd bits (<WAITING_PRIORITY>) the priority while waiting.
;; Shifting the arriving priority left puts it in the odd bits, so the two compare as plain bytes.
;; In: A = the token
;; Also: DOTOKEN (UNKN)
Arrive = $E6CD

;; The arriving token is to wait: steps <TokenPointer> past it to the next item, then makes it wait.
;;
;; When the token is a colon, every token of the statement before it has run, so the next statement starts at the
;; item after it; the debugger's BASIC thread takes each statement after the first in a line from here.
;; See: <Lines::RunLoop>, <Statements::Colon>
;; Also: WAITTOKEN (UNKN)
Wait = $E6E5

RunWaiting = $E6EC

.endscope
.endscope

.scope Interpreter continued

;; Jumps to the address in <Accumulator>: a JSR here calls the token's routine.
;; Also: JMPVERB (UNKN)
CallVerb = $E6FC

;; Steps <TokenPointer> to the next byte of the line and reads it.
;; In: Y = the index to read at, normally 0
;; Out: A = the byte at <TokenPointer> + Y, negative and zero = set by it
;; Keeps: X, Y, carry, overflow
;; Also: GETVERB (IBSM)
ReadNextByte = $E6FF

.endscope


;; Pushes a noun: A as its low byte and Y as its address high byte (0 for a number).
;;
;; The caller stores the high byte of a number in <NounStackNumberHigh>,X afterwards.
;; In: A = the low byte, Y = the high byte of an address, or 0, X = the noun stack
;; Out: X = the noun stack, one entry lower
;; Errors: PPED AT (the STOPPED AT message from its fourth character) when the stack is full
;; Keeps: A, Y, carry, overflow
;; Entry:
;;   LowOnly = pushes A, leaving the entry's address high byte as it was
;;   ToReportError = reports the error whose message is at offset Y
;; Also: PUSHNOUN (UNKN)
PushNoun = $E708

.scope PushNoun

;; Pushes A as an entry's low byte, leaving its address high byte as it was.
;; Also: PUSHNOUNLO (UNKN)
LowOnly = $E70A

Full = $E710

;; Reports the error whose message is at offset Y (<ReportError>).
;; Also: GOERRMESS (UNKN)
ToReportError = $E712

.endscope


;; Pops a noun and returns its 16-bit value in <Accumulator>.
;;
;; An entry whose address high byte is not 0 is a variable, and the value is read from its address; otherwise the
;; entry holds the value.
;; In: X = the noun stack
;; Out: Accumulator = the value, X = the noun stack, one entry higher, Y = 0
;; Uses: A
;; Keeps: carry, overflow
;; See: <PushNoun>, <GetByte>
;; Also: GET16BIT (IBSM)
GetNumber = $E715

.scope Operators continued

;; Numeric `=` (token $16): replaces two numbers with 1 if they are equal, 0 if not.
;;
;; <Operators::NotEqual> gives 1 if they differ, and `NOT` (<Operators::Not>, into which this falls) turns that
;; around.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, one entry higher, its top entry the result
;; Errors: >32767 for numbers too far apart, as <Operators::NotEqual>
;; Uses: A, Y, Accumulator, Auxiliary
;; Also: EQUAL_NUM (UNKN)
Equal = $E733

;; `NOT` (token $37): replaces a number with 1 if it is 0, 0 otherwise.
;; In: X = the noun stack
;; Out: X = the noun stack, its top entry the result, A = 0, Y = 0, zero = clear
;; Uses: Accumulator
;; Keeps: X
;; Also: NOT (IBSM)
Not = $E736

;; Numeric `#` and `<>` (tokens $17 and $1B): replaces two numbers with 1 if they differ, 0 if they are equal.
;;
;; The difference's sign (<Functions::Sgn>) is -1, 0 or 1, and its absolute value (<Functions::Abs>, into which this
;; falls) is the answer. The difference is taken as <Operators::Subtract> takes it, so two numbers whose difference
;; does not fit in 16 bits, such as 20000 and -20000, are the >32767 error instead of a comparison.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, one entry higher, its top entry the result, Y = 0
;; Errors: >32767 if the difference does not fit, or the top number is -32768
;; Uses: A, Accumulator, Auxiliary
;; Also: NOTEQUAL_NUM (UNKN)
NotEqual = $E74A

.endscope

.scope Functions continued

;; `ABS` (token $31): replaces a number with its absolute value.
;;
;; A number that is not negative stays as it is: the entry is pushed back (<Functions::Abs::Repush>) unchanged.
;; In: X = the noun stack
;; Out: X = the noun stack, its top entry the result, Y = 0
;; Errors: >32767 for -32768
;; Uses: A, Accumulator
;; Keeps: X
;; Entry:
;;   Repush = pushes back the entry <GetNumber> has just popped
;;   Done = returns
;; Also: ABS (IBSM)
Abs = $E750

.endscope

.scope Functions continued
.scope Abs

;; Pushes back the entry <GetNumber> has just popped, as it was.
;; Also: REPUSHNOUN (UNKN)
Repush = $E757

Done = $E758

.endscope
.endscope

.scope Functions continued

;; `SGN` (token $30): replaces a number with its sign: -1, 0 or 1.
;;
;; 0 stays as it is. Otherwise it pushes -1, and returns for a negative number; for a positive one it falls into
;; <Operators::Negate>, which turns the -1 into 1.
;; In: X = the noun stack
;; Out: X = the noun stack, its top entry the result, Y = 0
;; Uses: A, Accumulator
;; Keeps: X
;; Also: SGN (IBSM)
Sgn = $E759

.endscope

.scope Operators continued

;; Unary `-` (token $36): replaces a number with its negative.
;; In: X = the noun stack
;; Out: X = the noun stack, its top entry the result, Y = 0
;; Errors: >32767 for -32768, which has no positive counterpart
;; Uses: A, Accumulator
;; Keeps: X
;; Entry:
;;   FromAccumulator = negates the value in <Accumulator> and pushes the result
;;   OverflowError = the >32767 error
;; Also: NEGATE (IBSM)
Negate = $E76F

.endscope

.scope Operators continued
.scope Negate

;; Negates the value in <Accumulator> and pushes the result.
;; In: Accumulator = the value, Y = 0, X = the noun stack
;; Out: X = the noun stack, one entry lower, its top entry the result
;; Errors: >32767 for -32768
;; Also: NEGATEACC (UNKN)
FromAccumulator = $E772

;; The >32767 error: a result that does not fit in 16 bits, or the negative of -32768.
;; Also: Err32767 (IBSM)
OverflowError = $E77E

.endscope
.endscope

.scope Operators continued

;; Subtraction (token $13): negates the top number, then adds (falls into <Operators::Add>).
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, one entry higher, its top entry the difference, Y = 0
;; Errors: >32767 if the difference does not fit, or the top number is -32768
;; Uses: A, Accumulator, Auxiliary
;; Also: SUBTRACT (IBSM)
Subtract = $E782

;; Addition (token $12): replaces two numbers with their sum.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, one entry higher, its top entry the sum, Y = 0
;; Errors: >32767 if the sum overflows
;; Uses: A, Accumulator, Auxiliary
;; Entry:
;;   AddAuxiliary = adds <Auxiliary> to <Accumulator> and pushes the sum
;;   StoreHigh = stores A as the high byte of the number just pushed
;; Also: PLUS (UNKN)
Add = $E785

.endscope

.scope Operators continued
.scope Add

;; Adds <Auxiliary> to <Accumulator> and pushes the sum.
;; In: Accumulator, Auxiliary = the numbers, Y = 0, X = the noun stack
;; Out: X = the noun stack, one entry lower, its top entry the sum
;; Errors: >32767 if the sum overflows
;; Also: ADDAUX (UNKN)
AddAuxiliary = $E793

;; Stores A as the high byte of the number just pushed: the end of addition and negation.
;; Also: SETNOUNHI (UNKN)
StoreHigh = $E7A1

.endscope
.endscope

.scope Operators continued

;; Unary `+` (token $35): nothing to do.
;; Keeps: A, X, Y
;; Also: POSITIVE (IBSM)
Plus = $E7A3

.endscope

.scope Statements continued

;; `TAB` (token $50): moves the cursor to column n (1 is the first) of the window, wrapping past its width onto the
;; lines below.
;;
;; `TAB 0` is the RANGE error. It goes through <Statements::VLinAt::RangeErrorIfCarry>, whose branch is always taken
;; here: carry is still set from the interpreter's priority comparison, and <GetByte> keeps it.
;; In: X = the noun stack, its top entry the column
;; Out: X = the noun stack, one entry higher
;; Errors: >255 for a column above 255, RANGE for 0
;; Uses: A, Y, Accumulator
;; See: <TabToColumn>
;; Entry:
;;   ToSetColumn = sets the cursor's column to Y
;; Also: TAB (IBSM)
Tab = $E7A4

.endscope

.scope Statements continued
.scope Tab

;; Sets the cursor's column to Y, from 0 (<TabToColumn>).
;; Also: TOCOLUMN (UNKN)
ToSetColumn = $E7AE

.endscope
.endscope


;; Moves the cursor to the next tab stop, a multiple of 8 columns, for `PRINT`'s comma.
;;
;; <TabToColumn> wraps the column onto the next line when it is past the window's width. A cursor column of $F8 or
;; more, which a window of 40 columns never gives, would loop here forever: the next stop wraps to 0, and the second
;; try reads the same column again.
;; Uses: A, Y
;; Keeps: X
;; Also: NEXTTAB (UNKN)
NextTabStop = $E7B1

.scope NextTabStop

;; Unused code, a branch back and a return; nothing in the ROM reaches it.
;; Also: UNUSED_BCSTAB (UNKN)
Unused = $E7BC

.endscope

.scope Statements continued

;; `PRINT`'s comma before a number (token $49): moves to the next tab stop, then prints the number (falls into
;; <Statements::PrintNumber>).
;; In: X = the noun stack, its top entry the number
;; Also: COMMA_PRNUM (UNKN)
PrintNumberComma = $E7C1

;; `PRINT` of a number (token $62), and the semicolon before one (token $46): prints the number in decimal.
;;
;; A negative number gets a minus sign and is printed as its negative. The line now owes a return
;; (<ReturnPending>). Leading zeros print as <LeadingZero> says, which the prompt sets to 0.
;; In: X = the noun stack, its top entry the number
;; Out: X = the noun stack, one entry higher
;; Errors: >32767 for -32768, after the minus sign
;; Uses: A, Y, Accumulator
;; Entry:
;;   FromAccumulator = prints the number in <Accumulator>, with Y = 0, keeping X
;; Also: PRINTNUM (IBSM)
PrintNumber = $E7C4

.endscope

.scope Statements continued
.scope PrintNumber

;; Prints the number in <Accumulator>.
;; In: Accumulator = the number, Y = 0
;; Errors: >32767 for -32768, after the minus sign
;; Keeps: X
;; Also: PRINTACC (UNKN)
FromAccumulator = $E7C7

NotNegative = $E7D5

.endscope
.endscope

.scope Statements continued

;; `AUTO` (token $0D): starts `AUTO` mode at the line number given, counting by 10.
;; In: X = the noun stack, its top entry the first line number
;; Out: X = the noun stack, one entry higher
;; Uses: A, Y, Accumulator
;; See: <Statements::AutoComma>, <WarmStart>, <AutoNumbering>
;; Entry:
;;   SetStep = sets the step between line numbers to A (low) and Y (high)
;; Also: AUTO (IBSM)
Auto = $E7E2

.endscope

.scope Statements continued
.scope Auto

;; Sets the step between line numbers to A (low) and Y (high).
;; Keeps: X
;; Also: SETAUTOINC (UNKN)
SetStep = $E7F3

.endscope
.endscope

.scope Statements continued

;; The comma of `AUTO` (token $0E): `AUTO n,m` counts by m.
;; In: X = the noun stack, its top entry the step
;; Out: X = the noun stack, one entry higher
;; Uses: A, Y, Accumulator
;; Also: COMMA_AUTO (IBSM)
AutoComma = $E7F8

;; Numeric assignment (token $71, and $56, the = of `FOR`): stores the number on top in the variable below it.
;;
;; If the variable was marked with `DSP`, a running program then shows its name and new value
;; (<Display::FinishNumberAssignment>).
;; In: X = the noun stack: the value above the variable's address
;; Out: X = the noun stack, both popped
;; See: <Statements::DspNumber>
;; Also: ASSIGN_NUM (UNKN)
AssignNumber = $E801

;; `LET` (token $5E), and `THEN` before a statement (token $25): nothing to do.
;; Keeps: A, X, Y
;; Also: LET (IBSM)
Let = $E816

;; Token 0, at the bottom of the waiting tokens: ends the line.
;;
;; It runs when the end-of-line token arrives, after all the others. Dropping the return to the interpreter's loop
;; makes the RTS return from <Interpreter::RunLine>; first it falls into <Statements::Colon>, to print a return that
;; `PRINT` owes.
;; Also: BEGIN_LINE (IBSM)
BeginLine = $E817

;; The colon between statements (token $03): prints the return that a `PRINT` without a final `;` or `,` owes.
;; Keeps: X, Y
;; See: <ReturnPending>
;; Also: COLON (IBSM)
Colon = $E819

;; `PRINT` alone (token $63): prints a return.
;; Keeps: X, Y
;; Also: PRINT_CR (IBSM)
Print = $E81D

;; `PRINT`'s semicolon at the end of the statement (token $47): the line owes no return.
;; Keeps: A, X, Y
;; Entry:
;;   Done = returns
;; Also: SEMI_END (UNKN)
PrintSemicolonEnd = $E820

.endscope

.scope Statements continued
.scope PrintSemicolonEnd

Done = $E822

.endscope
.endscope

.scope Operators continued

;; The left parenthesis tokens ($22, $34, $38 and $3F): set <VerbPriority> to <Interpreter::HOLD_PRIORITY>, so nothing
;; waiting before the parenthesis runs.
;;
;; A left parenthesis runs when the right parenthesis arrives, after the operators inside it. Raising the arriving
;; priority then stops the waiting tokens outside the parentheses from running yet. The routines of other tokens that
;; open a parenthesis end here too: `ASC(`'s through <StoreHighByteAndClose>, and `SCRN(`'s raises the priority itself.
;; Uses: Y
;; Keeps: A, X
;; See: <Operators::RightParenthesis>, <Interpreter::RunLine>
;; Also: LEFT_PAREN (UNKN)
LeftParenthesis = $E823

;; The right parenthesis (token $72): nothing to do; its arrival made the parentheses' contents run.
;; Keeps: A, X, Y
;; Also: RIGHT_PAREN (IBSM)
RightParenthesis = $E827

.endscope

.scope Statements continued

;; `IF` (token $60): when the condition is 0, sets <SkippingStatement> so the rest of the statement is skipped.
;;
;; `IF` runs when `THEN` arrives. A false condition also changes the arriving token to <TOKEN_THEN_STATEMENT>, the
;; `THEN` that comes before a statement, so that `IF X THEN 100` does not jump; the skipping then passes over the
;; line number.
;; In: X = the noun stack, its top entry the condition
;; Out: X = the noun stack, one entry higher
;; Uses: A, Y, Accumulator
;; See: <Interpreter::RunLine>, <Statements::GoTo>
;; Also: IF (IBSM)
If = $E828

.endscope

;; Running the program line by line: the run loop, and the places the statements that change its course send it.
;;
;; <CurrentLine> holds the line running and <TokenPointer> its tokens. Every line, and every jump, starts again at
;; <Lines::RunFromToken>, which resets the 6502's stack, so a statement can leave by jumping here whatever it has
;; pushed.
.scope Lines

;; Runs the program from its first line, keeping the variables.
;;
;; At $E836, where DOS's `CHAIN` jumps (DOS's equates call it `IBCHN`). `RUN` comes here after `CLR`.
;; See: <Statements::Run>
;; Also: RUNWARM (IBSM)
RunFromStart = $E836

.endscope

.scope Statements continued

;; `GOSUB` (token $5C): saves where the program is on the GOSUB stack, then goes to the line (falls into
;; <Statements::GoTo>).
;;
;; The saved <TokenPointer> is at the token after the line number, where <Statements::Return> picks up.
;; In: X = the noun stack, its top entry the line number
;; Errors: 16 GOSUBS if 16 are already active, BAD BRANCH if there is no such line
;; See: <Statements::Pop>
;; Also: GOSUB (IBSM)
GoSub = $E83C

;; `GOTO` (token $5F), and `THEN` before a line number (token $24): goes to the line (falls into
;; <Lines::RunFrom>).
;; In: X = the noun stack, its top entry the line number
;; Errors: BAD BRANCH if there is no such line
;; See: <FindLine>
;; Also: GOTO (IBSM)
GoTo = $E85B

.endscope

.scope Lines continued

;; Runs the program from the line at A (low) and Y (high), from its first token (falls into
;; <Lines::RunFromToken>).
;; In: A/Y = the line
;; Also: GOLINE (UNKN)
RunFrom = $E86B

;; Runs from the token at A (low) and Y (high) in the line at <CurrentLine>, with a fresh 6502 stack (falls into
;; <Lines::RunLoop>).
;;
;; It marks the program as running (<Running>), and checks for Control-C and prints the line number in `TRACE` mode
;; (<Break::Check>). Each line of a running program starts here.
;; In: A/Y = the token, CurrentLine = its line
;; See: <Statements::Return>, <Statements::Next>, <Statements::Con>
;; Also: GETNEXT (IBSM)
RunFromToken = $E875

;; Runs the line from the token at <TokenPointer>, then the lines after it, until a statement stops the program.
;;
;; A typed line without a number runs from here too, with <Running> clear, so it ends after that line, unless `INPUT`
;; of a number in it has set <Running> (a bug: <Statements::InputNumber>). When
;; TokenPointer is at a statement's first token, that statement starts here; after `RETURN` or `NEXT` it is at the
;; colon or the end of the line instead, and the statement after it starts at <Interpreter::RunLine::Wait>. The
;; debugger's BASIC thread takes a line's first statement from here.
;; In: TokenPointer = the token, CurrentLine = its line
;; Errors: NO END if the program runs past its last line
;; Entry:
;;   TryLine = runs the line at A (low) and Y (high), unless it is the end of the program
;;   RanOff = the program has run past its last line
;;   ToReportError = reports the error whose message is at offset Y
;; Also: RUNLOOP (UNKN)
RunLoop = $E883

.endscope

.scope Lines continued
.scope RunLoop

;; Runs the line at A (low) and Y (high), unless it is <HighMemory>, the end of the program.
;; Also: TRYLINE (UNKN)
TryLine = $E896

;; The program has run past its last line: no longer running, it reports NO END.
;; Also: TRYLINE_END (UNKN)
RanOff = $E8A0

;; Reports the error whose message is at offset Y (<ReportError>).
;; Also: JmpERRMESS1 (IBSM)
ToReportError = $E8A2

.endscope
.endscope

.scope Statements continued

;; `RETURN` (token $5B): goes back to the token after the last `GOSUB`.
;; Errors: BAD RETURN if no GOSUB is active
;; See: <Statements::GoSub>, <Statements::Pop>
;; Entry:
;;   ContinueAt = runs from the token at X (low) and A (high), in the line at <CurrentLine>
;; Also: RETURN (IBSM)
Return = $E8A5

.endscope

.scope Statements continued
.scope Return

;; Runs from the token at X (low) and A (high), in the line at <CurrentLine>.
;; Also: GETNEXTXA (UNKN)
ContinueAt = $E8BE

.endscope
.endscope

.scope Lines continued

;; Stops the program: prints STOPPED AT and the number of the line at <CurrentLine>, then ends (falls into
;; <Statements::End>).
;;
;; Control-C and errors in a running program come here.
;; See: <Break::Check>, <Messages::StopOrRetype>
;; Also: STOPPED_AT (IBSM)
Stop = $E8C3

.endscope

.scope Statements continued

;; `END` (token $51): stops the program and returns to the prompt.
;; Also: END (IBSM)
End = $E8D3

;; Drops the innermost `FOR` loop, whose variable is not `NEXT`'s, then looks again (falls into
;; <Statements::Next>).
DropInnerLoop = $E8D6

;; `NEXT` (token $59, and $5A after a comma): adds the step to the loop's variable and loops back, unless it has passed
;; the limit.
;;
;; The FOR stack is searched from the innermost loop for the variable; the loops inside it are dropped
;; (<Statements::DropInnerLoop>). The loop goes on while the variable equals the limit or the sign of variable -
;; limit is not the step's sign. That difference is a subtraction (<Operators::Subtract>), so by the code a variable
;; and limit more than 32767 apart (`FOR I = -20000 TO 20000`) stop the loop with the >32767 error, and so does a
;; limit of -32768, which the subtraction negates.
;; In: X = the noun stack, its top entry the variable
;; Out: X = the noun stack, one entry higher, when the loop is done
;; Errors: BAD NEXT if no FOR loop has the variable, >32767 if the variable passes 32767 or -32768,
;;   the variable less the limit is outside -32768 to 32767, or the limit is -32768
;; See: <Statements::For>, <ForVariableLow>
;; Entry:
;;   ErrorIfZero = reports the error whose message is at offset Y when zero is set
;; Also: NEXT (IBSM)
Next = $E8D8

.endscope

.scope Statements continued
.scope Next

;; Reports the error whose message is at offset Y when zero is set: no loops left (BAD NEXT), or
;; <FOR_STACK_DEPTH> loops already (16 FORS).
;; Also: JmpERRMESS2 (IBSM)
ErrorIfZero = $E8DC

.endscope
.endscope

.scope Statements continued

;; `FOR` (token $55): starts a FOR loop for the variable, which `=` then assigns.
;;
;; The variable stays on the noun stack for the `=` (<Statements::AssignNumber>). `TO` and `STEP` fill in the rest of
;; the entry. A FOR loop already active for the same variable is removed (<DropOlderForLoop>); the ROMs' removal moves
;; the loops above it down with one column wrong, which the FORFIX build corrects.
;; In: X = the noun stack, its top entry the variable
;; Errors: 16 FORS if 16 loops are active
;; See: <Statements::To>, <Statements::Step>, <Statements::Next>
;; Also: FOR (IBSM)
For = $E93A

;; `TO` (token $57): sets the loop's limit and a step of 1, and the place to loop back to.
;;
;; The place is the line at <CurrentLine> and the token at <TokenPointer>, which is the token after the statement,
;; or `STEP`: `STEP` runs later, and sets it again.
;; In: X = the noun stack, its top entry the limit
;; Out: X = the noun stack, one entry higher
;; Uses: A, Y, Accumulator
;; See: <Statements::For>, <Statements::Step>
;; Entry:
;;   SetPlace = stores A as the step's high byte, then the place to loop back to
;; Also: TO (IBSM)
To = $E950

.endscope

.scope Statements continued
.scope To

;; Stores A as the step's high byte, then the place to loop back to.
;; In: A = the step's high byte, Y = <ForIndex>
;; Keeps: X, Y
;; Also: SETFORPLACE (UNKN)
SetPlace = $E966

.endscope
.endscope

.scope Verbs continued

;; The priorities of each token: the first number after the token is its priority on arrival, the second its
;; priority while it waits.
;;
;; A waiting token runs when a token arrives whose arriving priority is no higher than its own waiting priority
;; (<Interpreter::RunLine::Arrive>). So * (8) runs before a + (7) that comes after it, operators run left to right among
;; equals, a left parenthesis (15 arriving, 0 waiting) holds everything until the right parenthesis comes, and a
;; statement's keyword (1 and 1) runs at the end of its statement. The end of the line and REM, at 0, make everything
;; run.
;;
;; Most second parts of a statement arrive at 1 and so make the keyword before them run first: PLOT's keyword
;; takes the column (<Statements::FirstValue>) before PLOT's comma runs. `POKE`'s comma arrives at 3 and waits above
;; `POKE` instead, so the comma takes the second value, the byte, and `POKE` runs last with the address. A unary sign or
;; `NOT` (10 arriving, 9 waiting) runs before a ^ that follows it, so -2^2 is 4.
;; See: <Interpreter::RunLine::Arrive>, <RoutinesLow>
;; Also: TABLE1 (IBSM)
Priorities = $E980

;; The low bytes of each token's routine, which the interpreter puts in <Accumulator> and calls through it
;; (<Interpreter::RunLine::RunWaiting>).
;;
;; TEXT and GR are the Monitor's own routines, <SetText> and <SetGraphics>. Several tokens share a routine: every
;; left parenthesis but a substring's, an array's and a string store's is <Operators::LeftParenthesis>, and # and <> are
;; both <Operators::NotEqual>.
;; See: <RoutinesHigh>, <Priorities>
;; Also: VERBADRL (IBSM)
RoutinesLow = $EA00

;; The high bytes of each token's routine, as <RoutinesLow>.
;; Also: VERBADRH (IBSM)
RoutinesHigh = $EA80

.endscope

;; The error messages, and what a running program does on an error.
;;
;; Each message is its characters with bit 7 set on all but the last. The routines that report an error load Y with
;; the low byte of a message's address, its offset in this page (`ldy #<Messages::TooLong`). An error prints
;; <Messages::ErrorStart>, the message and <Messages::ErrorEnd> (<Messages::PrintError>): `*** >32767 ERR` for the
;; first.
.scope Messages

;; `>32767`: a number that does not fit in 15 bits, or a result past 32767.
;; See: <ReportError>, <PrintMessage>, <Messages::PrintError>
;; Also: ErrMsg00 (IBSM)
GreaterThan32767 = $EB00

;; `TOO LONG`: a line with too many tokens, or a syntax nested too deeply.
;; Also: ErrMsg01 (IBSM)
TooLong = $EB06

;; `SYNTAX`: a line that matches no rule of the syntax table (<Syntax::Table>).
;;
;; Named SyntaxError rather than Syntax, which is the syntax table's scope.
;; Also: ErrMsg02 (IBSM)
SyntaxError = $EB0E

;; `MEM FULL`: the program and the variables would overlap.
;; Also: ErrMsg03 (IBSM)
MemoryFull = $EB14

;; `TOO MANY PARENS`, which no routine reports.
;; Also: ErrMsg04 (IBSM)
TooManyParentheses = $EB1C

;; `STRING`: a substring position out of range.
;; Also: ErrMsg05 (IBSM)
String = $EB2B

;; `NO END`: the program ran past its last line.
;; Also: ErrMsg06 (IBSM)
NoEnd = $EB31

;; `BAD BRANCH`: `GOTO` or `GOSUB` to a line that does not exist.
;; Also: ErrMsg07 (IBSM)
BadBranch = $EB37

;; `16 GOSUBS`: a `GOSUB` with the `GOSUB` stack full.
;; Also: ErrMsg08 (IBSM)
SixteenGoSubs = $EB41

;; `BAD RETURN`: `RETURN` with no `GOSUB` active.
;; Also: ErrMsg09 (IBSM)
BadReturn = $EB4A

;; `16 FORS`: a `FOR` with the `FOR` stack full.
;; Also: ErrMsg10 (IBSM)
SixteenFors = $EB54

;; `BAD NEXT`: `NEXT` for a variable no `FOR` loop has.
;; Also: ErrMsg11 (IBSM)
BadNext = $EB5B

;; `STOPPED AT`, which <Lines::Stop> prints before the line number.
;;
;; A full noun stack's error (<PushNoun>) prints it from its fourth character: `PPED AT`.
;; Also: ErrMsg12 (IBSM)
StoppedAt = $EB63

;; The `***` that starts every error.
;; Also: ErrMsg13 (IBSM)
ErrorStart = $EB6E

;; `ERR` and a return, which end every error; the return, bit 7 clear, ends the message.
;; Also: ErrMsg14 (IBSM)
ErrorEnd = $EB72

;; `>255`: a value that must fit in a byte.
;; Also: ErrMsg15 (IBSM)
GreaterThan255 = $EB77

;; `RANGE`: a value outside what a statement allows, such as a screen position.
;; Also: ErrMsg16 (IBSM)
Range = $EB7B

;; `DIM`: `DIM` of a variable that is not the newest.
;; Also: ErrMsg17 (IBSM)
Dim = $EB80

;; `STR OVFL`: a string longer than its `DIM`.
;; Also: ErrMsg18 (IBSM)
StringOverflow = $EB83

;; `RETYPE LINE` and a return, then `?`, for a line INPUT could not read.
;;
;; The return has bit 7 set, so the message runs on into <QuestionMark>.
;; Also: ErrMsg20 (IBSM)
RetypeLine = $EB8D

;; `?`: INPUT's prompt for numbers.
;; Also: ErrMsg21 (IBSM)
QuestionMark = $EB99

;; An error in a running program: stops it at the line, or, while INPUT tokenizes a typed line, asks for the line
;; again.
;;
;; <ReportError> comes here once it has printed the error, when bit 7 of <Running> is set. <Running> is $FF while a
;; program runs and $FE while INPUT tokenizes (<Statements::InputNumber>), so bit 0 tells the two apart. Either way it
;; leaves <Running> with bit 7 clear, and <Statements::InputNumber::ReadLine> sets it again.
;; In: Running = $FF or $FE, Accumulator = INPUT's noun stack index, then its 6502 stack pointer, while it tokenizes
;; See: <ReportError>, <Statements::InputNumber>
;; Also: RUNERROR (UNKN)
StopOrRetype = $EB9A

.endscope

.scope Statements continued

;; INPUT of numbers without a prompt (token $54): prints ? and reads a line, then tokenizes it as a list of numbers
;; and assigns the first one.
;;
;; <InputNumberComma> comes back here, for a new line, when the variables outnumber the numbers typed. A line that
;; is not a list of numbers prints its error and `RETYPE LINE` (<Messages::StopOrRetype>), and is read again from
;; <InputNumber::ReadLine>; Control-C in the line goes back to BASIC's prompt (<ReadNumberLine>).
;;
;; The tokenizing leaves <Running> at $FF, as a running program has it, whatever it was before. A bug: in a line typed
;; without a line number, which reaches `INPUT` through `IF ... THEN`, the run loop (<Lines::RunLoop>) then goes on as
;; if a program were running, from the line after <CurrentLine>, the last line a program ran: the typed line never
;; becomes <CurrentLine>. After a program that stopped at line 10, line 20 runs; where nothing has run since power-on
;; and it is still 0, as in the emulator's cleared RAM, it runs page zero as a line (IntegerBasicQuirkTests pins the
;; first).
;; In: X = the noun stack, its top entry the first variable's address
;; Out: X = the noun stack, the variable popped
;; Uses: A, Y, Accumulator, Auxiliary, TextIndex, TokenIndex
;; See: <InputNumberComma>, <ReadNumberLine>
;; Entry:
;;   ReadLine = prints the message at offset Y in `Messages` instead of ?
;; Also: INPUTNUM (UNKN)
InputNumber = $EBAA

.endscope

.scope Statements continued
.scope InputNumber

;; Also: READNUMLINE (UNKN)
ReadLine = $EBAC

.endscope
.endscope

.scope Statements continued

;; Assigns the next number of the typed line to the variable (token $27, the comma between INPUT's variables, and
;; after <InputNumber>).
;;
;; <TextIndex> keeps the place in the line's tokens. The INPUT rule writes <TOKEN_INPUT_END> at the end of the line,
;; <TOKEN_INPUT_COMMA> for a comma, <TOKEN_INPUT_PLUS> and <TOKEN_INPUT_MINUS> for the signs, and each number as its
;; marker digit and value; a minus sign just before the number negates it. When the line has no numbers left, it
;; reads another (<InputNumber>).
;;
;; The token before the number is kept exclusive-ORed with the marker of 0. The value A comes in with is doubled
;; first, so it is even and never matches the minus sign's odd value when the number is the line's first token.
;; In: X = the noun stack, its top entry the variable's address, TextIndex = the last token used
;; Out: X = the noun stack, the variable popped
;; Uses: A, Y, Accumulator, Auxiliary, TextIndex
;; See: <Statements::AssignNumber>
;; Also: COMMA_INPUT (UNKN)
InputNumberComma = $EBCB

.endscope

.scope Syntax continued

;; The syntax table's first page: rules for statements, names and INPUT's numbers, and the reserved words.
;;
;; Its first byte is <FIRST_PAGE_TOKEN_BASE>. <LineStart> and <InputLineStart> are where the tokenizer starts, and
;; the labels ending in Rule where each rule starts. The tokenizer finds the page as <Table>'s high byte halved
;; (<Tokenizer::StartRule>), so the table starts an even page.
;; See: <SecondPage>, <RuleStarts>, <Tokenizer::StartRule>
;; Also: SYNTABL (IBSM)
Table = $EC00

;; Where <RULE_NUMBER_THEN_ARRAY> starts.
;; Also: RULE01 (UNKN)
NumberThenArrayRule = $EC01

;; Where <RULE_NAME_CHARACTER> starts: the first character of the keyword below, its highest byte.
;; Also: RULE1D (UNKN)
NameCharacterRule = $EC17

;; Where <RULE_NAME> starts.
;; Also: RULE19 (UNKN)
NameRule = $EC19

;; Where <RULE_SIGNED_NUMBER> starts.
;; Also: RULE13 (UNKN)
SignedNumberRule = $EC1F

;; Where <RULE_NAME_REST> starts.
;; Also: RULE1C (UNKN)
NameRestRule = $EC21

;; Where <RULE_INPUT_NUMBERS> starts.
;; Also: RULE12 (UNKN)
InputNumbersRule = $EC25

;; Where the tokenizer starts on a line INPUT reads (<Statements::InputNumber>): the numbers, then
;; the underline that ends the line (token $80) and <ITEM_LINE_MATCHED>.
;; Also: SYNINPUT (UNKN)
InputLineStart = $EC2B

;; Where <RULE_STATEMENTS_LIST_TO_IN> starts: the first character of the keyword below, its highest byte.
;; Also: RULE1B (UNKN)
StatementsListToInRule = $EC61

;; Where <RULE_RIGHT_PARENTHESIS> starts.
;; Also: RULE11 (UNKN)
RightParenthesisRule = $EC65

;; Where <RULE_ASSIGNMENT> starts.
;; Also: RULE18 (UNKN)
AssignmentRule = $EC6B

;; Where <RULE_IMMEDIATE_STATEMENT> starts: the first character of the keyword below, its highest byte.
;; Also: RULE1A (UNKN)
ImmediateStatementRule = $ECC3

;; Where <RULE_STATEMENT> starts: the first character of the keyword below, its highest byte.
;; Also: RULE02 (UNKN)
StatementRule = $ECFF

;; The syntax table's second page: rules for expressions, strings, PRINT, DIM and the commands, and the operators.
;;
;; Its first byte is <SECOND_PAGE_TOKEN_BASE>. The top of the page is where the tokenizer starts on a typed line
;; (<LineStart>): the rule for a line, then the underline that ends it (token $01), then <ITEM_LINE_MATCHED>; a line
;; with nothing on it matches the underline below them instead (token $02).
;; See: <Table>, <LineStart>
;; Also: SYNTABL2 (IBSM)
SecondPage = $ED00

;; Where <RULE_STATEMENTS_TEXT_TO_TAB> starts: the first character of the keyword below, its highest byte.
;; Also: RULE0B (UNKN)
StatementsTextToTabRule = $ED1B

;; Where <RULE_PRINT_NEXT> starts.
;; Also: RULE0E (UNKN)
PrintNextRule = $ED27

;; Where <RULE_DIM_NEXT> starts.
;; Also: RULE0D (UNKN)
DimNextRule = $ED2B

;; Where <RULE_STRING_CHARACTERS> starts.
;; Also: RULE0C (UNKN)
StringCharactersRule = $ED2D

;; Where <RULE_STRING_DESTINATION> starts.
;; Also: RULE0A (UNKN)
StringDestinationRule = $ED31

;; Where <RULE_STRING_VARIABLE> starts.
;; Also: RULE09 (UNKN)
StringVariableRule = $ED35

;; Where <RULE_UNSIGNED_OPERAND> starts.
;; Also: RULE16 (UNKN)
UnsignedOperandRule = $ED59

;; Where <RULE_OPERAND> starts.
;; Also: RULE15 (UNKN)
OperandRule = $ED61

;; Where <RULE_DIM_ARRAY> starts.
;; Also: RULE10 (UNKN)
DimArrayRule = $ED65

;; Where <RULE_FUNCTION_NAME> starts: the first character of the keyword below, its highest byte.
;; Also: RULE14 (UNKN)
FunctionNameRule = $ED79

;; Where <RULE_NUMBER_VARIABLE> starts.
;; Also: RULE17 (UNKN)
NumberVariableRule = $ED7D

;; Where <RULE_DIGIT> starts.
;; Also: RULE0F (UNKN)
DigitRule = $ED7F

;; Where <RULE_NUMBER> starts.
;; Also: RULE00 (UNKN)
NumberRule = $ED83

;; Where <RULE_STRING> starts.
;; Also: RULE08 (UNKN)
StringRule = $ED8B

;; Where <RULE_INPUT_NEXT> starts.
;; Also: RULE05 (UNKN)
InputNextRule = $ED8F

;; Where <RULE_THEN> starts: the first character of the keyword below, its highest byte.
;; Also: RULE04 (UNKN)
ThenRule = $ED99

;; Where <RULE_EXPRESSION> starts.
;; Also: RULE07 (UNKN)
ExpressionRule = $ED9D

;; Where <RULE_SUBSTRING> starts.
;; Also: RULE06 (UNKN)
SubstringRule = $ED9F

;; Where <RULE_DIM_STRING> starts.
;; Also: RULE03 (UNKN)
DimStringRule = $EDA3

;; Where <RULE_OPERATOR> starts.
;; Also: RULE1E (UNKN)
OperatorRule = $EDBB

;; Where <RULE_LINE> starts.
;; Also: RULE1F (UNKN)
LineRule = $EDF7

;; Where the tokenizer starts on a typed line (<WarmStart::ReadCommand>): a call of <RULE_LINE>, the top of the table.
;; Also: SYNLINE (UNKN)
LineStart = $EDFF

.endscope

.scope Statements continued

;; PRINT's comma before a string (token $48): moves to the next tab stop, then prints the string.
;; In: X = the noun stack, its top entries the string's range and address
;; Out: X = the noun stack, both popped, ReturnPending = $FF
;; See: <NextTabStop>
;; Also: COMMA_PRSTR (UNKN)
PrintStringComma = $EE00

;; PRINT of a string (token $61), and the semicolon before one (token $45): prints the characters of the string's
;; range.
;;
;; The line then owes a return (<ReturnPending>), which the end of the statement prints unless a semicolon or comma
;; ends it.
;; In: X = the noun stack, its top entries the string's range and address
;; Out: X = the noun stack, both popped, ReturnPending = $FF
;; Uses: A, Y, Auxiliary
;; Also: PRINTSTR (IBSM)
PrintString = $EE03

.endscope

.scope Statements continued
.scope PrintString

;; Sets <ReturnPending>: the line owes a return.
;; Also: SETCRFLAG (UNKN)
SetReturnPending = $EE1D

.endscope
.endscope

.scope Functions continued

;; LEN( (token $3B): replaces a string with its length, the size of its range.
;;
;; The length replaces the address entry, and the routine then ends as a left parenthesis does
;; (<Operators::LeftParenthesis>), as the token opens LEN's parenthesis.
;; In: X = the noun stack, its top entries the string's range and address
;; Out: X = the noun stack, its top entry the length
;; Also: LEN (IBSM)
Len = $EE22

.endscope


;; Takes a number from the noun stack that must fit in a byte.
;; In: X = the noun stack
;; Out: A = the number, Accumulator = the number, X = the noun stack, one entry higher, Y = 0, zero = set for 0
;; Errors: >255 if the number is above 255 or negative
;; Keeps: carry
;; See: <GetNumber>
;; Also: GETBYTE (IBSM)
GetByte = $EE34

.scope Statements continued

;; PLOT's comma (token $68): plots the lo-res block at the column <FirstValue> kept and the row on the noun stack.
;; In: X = the noun stack, its top entry the row, FirstValueByte = the column
;; Errors: RANGE if the row is 48 or more, or the column 40 or more
;; See: <LowRes::Plot>
;; Also: COMMA_PLOT (IBSM)
PlotComma = $EE3E

;; COLOR= (token $66): sets the lo-res color, 0 to 15 (<LowRes::SetColor> uses the low four bits).
;; In: X = the noun stack, its top entry the color
;; Errors: >255
;; Also: COLOR_EQ (UNKN)
Color = $EE4E

;; MAN (token $0F): leaves AUTO mode.
;; Out: AutoNumbering = bit 7 clear
;; See: <Statements::Auto>
;; Also: MAN (UNKN)
Man = $EE54

;; VTAB (token $6F): moves the cursor to line n of the screen, 1 to 24.
;; In: X = the noun stack, its top entry the line
;; Errors: RANGE outside 1 to 24, >255
;; See: <Monitor:VerticalTab>, <CV>
;; Also: IVTAB (IBSM)
VTab = $EE57

.endscope


;; Reports the >255 error: a value that must fit in a byte does not.
;; Entry:
;;   ToReportError = reports the error whose message offset is in Y (<ReportError>); <RangeError> branches here
;; Also: HI255ERR (IBSM)
ValueOver255Error = $EE63

.scope ValueOver255Error

;; Reports the error whose message offset is in Y (<ReportError>); <RangeError> branches here.
;; Also: JmpERRMESS3 (IBSM)
ToReportError = $EE65

.endscope


;; Reports the RANGE error: a value outside what a statement allows, such as a screen position.
;; Also: RANGERR (IBSM)
RangeError = $EE68

;; Divides two numbers from the noun stack, the lower by the top one, as magnitudes, keeping the quotient's sign.
;;
;; <Operators::TakeMagnitudes> takes both as positive values and keeps the sign. Each of the 16 steps shifts the next
;; bit of the dividend into the remainder and subtracts the divisor where it fits, setting the quotient's bit.
;; <Operators::Divide> and MOD (<Operators::Mod>) end with <Operators::Multiply::PushResult>, which applies the sign.
;; In: X = the noun stack: the dividend, then the divisor on top
;; Out: Accumulator = the quotient's magnitude, Pointer3 = the remainder's magnitude, Pointer2+1 = bit 7 set for a
;;   negative result, Auxiliary = the divisor's magnitude, X = both popped, Y = 0, zero = set
;; Errors: >32767 for a division by 0
;; Also: DIVMOD (UNKN)
DivideWithRemainder = $EE6C

.scope Statements continued

;; CALL (token $4D): calls the machine-language routine at the address.
;;
;; The routine starts with X = the noun stack and Y = 0, and returns to the interpreter with RTS. Negative numbers
;; reach the top half of memory: CALL -151 enters the Monitor at $FF69.
;; In: X = the noun stack, its top entry the address
;; Also: CALL (IBSM)
Call = $EEA0

;; HLIN's comma (token $6A): keeps the line's right end in <HorizontalLineEnd>; it must not be left of the left end.
;;
;; Neither end is checked against the screen's width, so a column of 40 or more draws past the end of the row.
;; In: X = the noun stack, its top entry the right end, FirstValueByte = the left end
;; Errors: RANGE if the right end is left of the left end, >255
;; Also: COMMA_HLIN (IBSM)
HLinComma = $EEA6

;; HLIN's AT (token $6B): draws the line across at the row given.
;; In: X = the noun stack, its top entry the row, FirstValueByte = the left end, HorizontalLineEnd = the right end
;; Errors: RANGE if the row is 48 or more, >255
;; See: <LowRes::HorizontalLine>
;; Also: AT_HLIN (IBSM)
HLinAt = $EEB0

;; VLIN's comma (token $6D): keeps the line's bottom row in <VerticalLineEnd>; it must not be above the top.
;;
;; Neither row is checked against the screen's height, so a row of 48 or more draws past the bottom of the screen.
;; In: X = the noun stack, its top entry the bottom row, FirstValueByte = the top row
;; Errors: RANGE if the bottom is above the top, >255
;; Also: COMMA_VLIN (IBSM)
VLinComma = $EEBC

;; VLIN's AT (token $6E): draws the line down in the column given.
;;
;; TAB, the array routines and <Memory::SetLowMemory> enter at RangeErrorIfCarry with the carry set, for a RANGE error.
;; With the carry clear it goes on to draw a line, as the unused <Memory::SetHighMemory> would.
;; In: X = the noun stack, its top entry the column, FirstValueByte = the top row, VerticalLineEnd = the bottom row
;; Errors: RANGE if the column is 40 or more, >255
;; See: <LowRes::VerticalLine>
;; Entry:
;;   RangeErrorIfCarry = a RANGE error if the carry is set
;; Also: AT_VLIN (IBSM)
VLinAt = $EEC6

.endscope

.scope Statements continued
.scope VLinAt

;; A RANGE error if the carry is set.
;; Also: BcsRANGERR (IBSM)
RangeErrorIfCarry = $EECB

.endscope
.endscope

.scope Messages continued

;; Prints an error: ***, the message at offset Y and ERR, then sounds the bell.
;; In: Y = the message's offset from <Messages::GreaterThan32767>
;; Uses: A, X, Y
;; See: <ReportError>
;; Also: PRINTERR (IBSM)
PrintError = $EED3

.endscope


;; Takes an array index from the noun stack and turns it into a size in bytes: (index + 1) x 2.
;;
;; The doubling runs again while bit 15 is set, so the carry catches a size of $8000 or more. A size of 0, from an
;; index of -1, is caught by comparing it with the A that <GetNumberPlusOne> leaves: 0 for a constant, or the index's
;; low byte for a variable, which is below the size's low byte whenever the size fits in a byte.
;; In: X = the noun stack, its top entry the index
;; Out: Accumulator = the size, X = the noun stack, one entry higher, Y = 0, carry = clear
;; Errors: RANGE for a size of $8000 or more, or of 0
;; Also: NDXSIZE (UNKN)
ArraySize = $EEE4

.scope ArraySize

;; Doubles <Accumulator>, and again while bit 15 is set.
;; Also: DBLACC (UNKN)
Double = $EEE7

.endscope

.scope Functions continued

;; PEEK (token $2E): replaces an address with the byte there.
;; In: X = the noun stack, its top entry the address
;; Out: X = the noun stack, its top entry the byte
;; Also: PEEK (IBSM)
Peek = $EEF6

.endscope

.scope Statements continued

;; The first of a statement's two values: POKE's comma (token $65), PLOT, HLIN and VLIN (tokens $67, $69 and $6C).
;;
;; It keeps the byte in <FirstValueByte>, for the routine that runs next: the value POKE stores, PLOT's column, HLIN's
;; left end or VLIN's top row.
;; In: X = the noun stack, its top entry the value
;; Out: FirstValueByte = the value, A = the value, X = the noun stack, one entry higher, Y = 0
;; Errors: >255
;; See: <Poke>, <PlotComma>, <HLinComma>, <VLinComma>
;; Also: GETVAL255 (IBSM)
FirstValue = $EF00

;; POKE (token $64): stores the value its comma kept at the address.
;; In: X = the noun stack, its top entry the address, FirstValueByte = the value
;; See: <FirstValue>
;; Also: POKE (IBSM)
Poke = $EF08

.endscope

.scope Operators continued

;; Division (token $15): replaces two numbers with the quotient, rounded toward 0.
;; In: X = the noun stack: the dividend, then the divisor on top
;; Out: X = the noun stack, its top entry the quotient
;; Errors: >32767 for a division by 0
;; See: <DivideWithRemainder>, <Operators::Mod>
;; Also: DIVIDE (IBSM)
Divide = $EF10

.endscope

.scope Statements continued

;; DIM of a numeric array (token $4F, and $44 after a comma): makes the newest variable's value 2 x (n + 1) bytes,
;; elements 0 to n.
;; In: X = the noun stack: the size n above the variable's address
;; Errors: RANGE for a size of $8000 bytes or more, or an n of -1, MEM FULL, DIM for a variable that is not the newest
;; See: <SetVariableSize>, <Statements::DimString>
;; Also: DIMNUM (IBSM)
DimNumber = $EF1E

.endscope

.scope Operators continued

;; An array element (token $2D): replaces an array's address and an index with the element's address.
;;
;; The element must lie below the address of the next variable, the end of the array: indexes run from 0 to the
;; size DIM gave. An array that was never DIMed has room for element 0 only. The routine then ends as a left
;; parenthesis does (<Operators::LeftParenthesis>), as the token opens the index's parenthesis.
;; In: X = the noun stack: the index above the array's address
;; Out: X = the noun stack, its top entry the element's address
;; Errors: RANGE for an index past the end, or below 0
;; See: <ArraySize>
;; Also: PAREN_ARRAY (UNKN)
ArrayElement = $EF24

.endscope

.scope Functions continued

;; RND (token $2F): replaces n with a random number from 0 to n - 1 (from 0 down to n + 1 for a negative n).
;;
;; The random state is <RandomSeed>/<RandomSeedHigh>, which the Monitor's keyboard routine counts up while it waits
;; for a key. RND takes the state, cleared of bit 15, modulo n (<Operators::Mod>), and advances it 17 times as a shift
;; register whose new low bit is bits 14 and 13 exclusive-ORed. A state of 0 becomes $0100 first, but a state of
;; $8000 is cleared to 0 after that check, so that call gives 0 and leaves the state 0, which the next call makes $0100
;; unless a wait for a key has counted it on.
;; In: X = the noun stack, its top entry n
;; Out: X = the noun stack, its top entry the random number
;; Errors: >32767 for an n of 0
;; Also: RND (IBSM)
Rnd = $EF4E

.endscope

;; Two routines that move the ends of BASIC's memory and erase the program, which nothing in the ROM reaches, and
;; the setup for a 4K machine.
;;
;; The statements HIMEM: and LOMEM: (<Statements::HiMem>, <Statements::LoMem>) are the routines BASIC uses.
.scope Memory

;; Sets HIMEM to the number on the noun stack, if it is not below LOMEM, and erases the program; nothing in the ROM
;; reaches it.
;;
;; A new HIMEM below LOMEM was meant to be a RANGE error, but the branch reaches
;; <Statements::VLinAt::RangeErrorIfCarry> with the carry clear, which goes on to draw a vertical line instead.
;; In: X = the noun stack, its top entry the new HIMEM
;; Entry:
;;   ToNew = erases the program (<Statements::New>)
;; Also: SETHIMEM (UNKN)
SetHighMemory = $EF80

.endscope

.scope Memory continued
.scope SetHighMemory

;; Erases the program (<Statements::New>).
;; Also: JMPNEW (UNKN)
ToNew = $EF93

.endscope
.endscope

.scope Memory continued

;; Sets LOMEM to the number on the noun stack, if it is below HIMEM, and erases the program; nothing in the ROM
;; reaches it.
;; In: X = the noun stack, its top entry the new LOMEM
;; Errors: RANGE if it is not below HIMEM
;; Entry:
;;   ToRangeErrorIfCarry = a RANGE error if the carry is set
;; Also: SETLOMEM (UNKN)
SetLowMemory = $EF96

.endscope

.scope Memory continued
.scope SetLowMemory

;; A RANGE error if the carry is set.
;; Also: JmpBcsRANGEERR (IBSM)
ToRangeErrorIfCarry = $EFAB

.endscope
.endscope

.scope Statements continued

;; INPUT of a string (token $52, and $26 after a comma): reads a line into the string variable.
;; In: X = the noun stack, its top entries the variable's range and address
;; See: <Strings::ReadLineInto>
;; Also: INPUT_STRVAR (UNKN)
InputString = $EFB6

;; INPUT with a prompt (token $53): prints the prompt string; the variables follow.
;;
;; It marks the input line as used up, so the first numeric variable asks for a line (<Statements::InputNumberComma>).
;; In: X = the noun stack, its top entries the prompt's range and address
;; Out: X = the noun stack, both popped
;; Also: INPUT_PROMPT (IBSM)
InputPrompt = $EFBC

.endscope


;; Marks the input line as used up: <TextIndex> before the buffer, and <TOKEN_INPUT_END> at its start.
;; Out: TextIndex = $FF, A = <TOKEN_INPUT_END>
;; Keeps: X, Y
;; Also: INLINEDONE (UNKN)
MarkInputLineUsed = $EFBF

;; Replaces the top two numbers with NOT of each, for AND and OR, leaving the lower one's in A.
;;
;; By De Morgan's laws, AND is NOT of (NOT a OR NOT b), and OR is NOT of (NOT a AND NOT b) (<Operators::And>,
;; <Operators::Or>).
;; In: X = the noun stack: two numbers
;; Out: A = NOT of the lower number, 0 or 1, X = the noun stack at the lower one, with NOT of the top one below it,
;;   Y = 0
;; Uses: Accumulator
;; Entry:
;;   TopOnly = NOT of the top number only, with A = the result and zero = set for 0, without moving X; IF uses it
;; Also: NOTBOTH (UNKN)
InvertBoth = $EFC9

.scope InvertBoth

;; NOT of the top number only, with A = the result and zero = set for 0, without moving X; IF uses it.
;; Also: NOTTOP (UNKN)
TopOnly = $EFCD

.endscope

.scope Memory continued

;; Sets up memory for a 4K machine: LOMEM at $0800 and HIMEM at $1000, then erases the program (<Statements::New>).
;; See: <ColdStart4K>, <ColdStart>
;; Also: SETMEM4K (UNKN)
SetFor4K = $EFD3

.endscope

.scope Strings continued

;; The end of a substring's checks: carry clear if A is at most the string's end, for
;; <Operators::Substring::CheckRange>.
;; In: A = the substring's end, X = the noun stack, NounStackHigh,X = the string's end
;; Out: Y = $FF, VerbPriority = $FF (<Operators::Substring::CheckRange> returns through <Operators::LeftParenthesis>)
;; Errors: STRING if A is past the string's end
;; See: <Operators::SubstringComma>
;; Also: CHKSTREND (UNKN)
CheckSubstringEnd = $EFE4

.endscope

.scope Statements continued

;; RUN alone (token $08): clears the variables and runs the program from its first line.
;; See: <Statements::Clr>, <Lines::RunFromStart>
;; Also: RUN (IBSM)
Run = $EFEC

;; RUN with a line number (token $07): clears the variables and runs the program from that line.
;; In: X = the noun stack, its top entry the line number
;; Errors: BAD BRANCH if there is no such line
;; See: <Statements::Clr>, <Statements::GoTo>
;; Also: RUNNUM (IBSM)
RunLine = $EFF2

.endscope

.scope Lister continued

;; For the lister: before a keyword, skips the blank its text starts with, if any, then prints a blank if the keyword
;; starts with a letter (<Lister::BlankAfterLetter>).
;; In: X = the keyword's first table byte, Y = its index in the syntax table's page
;; Out: Y = the index of the first character to print
;; Uses: A, Pointer2
;; Keeps: X
;; See: <Lister::PrintLine::PrintToken>
;; Also: KEYBLANK (UNKN)
BlankBeforeKeyword = $EFF8

.endscope


;; The cold start: turns TRACE off, sets LOMEM to $0800, finds the top of RAM for HIMEM, and erases the program
;; (<Statements::New>).
;;
;; It tests each page from $0900 up by inverting its first byte and inverting it back; the first page where a byte
;; does not read back as written is past the end of RAM.
;; See: <ColdEntry>
;; Also: COLD (IBSM)
ColdStart = $F000

.scope Break continued

;; Not Control-C: goes on to print the line number in TRACE mode (<Display::TraceLine>).
ToTraceLine = $F025

;; Checks for Control-C with the place to stop in X (low) and A (high), then, with `TRACE` off, runs from
;; that token (<Statements::Return::ContinueAt>); with `TRACE` on, printing the line number changes A and X first, so
;; it would run from the wrong place. Nothing in the ROM reaches it.
;; In: X = the token address, low byte, A = its high byte
;; Also: CHKBRKRUN (UNKN)
CheckThenRun = $F028

;; Before each line: stops the program if Control-C was typed, otherwise prints the line number in TRACE mode
;; (<Display::TraceLine>).
;;
;; Stopping takes the key, saves the token address in <StoppedToken> and the line's (<CurrentLine>) in
;; <StoppedLine>, for CON (<Statements::Con>), and prints STOPPED AT and the line's number (<Lines::Stop>).
;; Entry:
;;   FromToken = with the token address in X (low) and A (high) instead of <TokenPointer>
;; Also: CHKBREAK (UNKN)
Check = $F02E

.endscope

.scope Break continued
.scope Check

;; With the token address in X (low) and A (high) instead of <TokenPointer>.
;; Also: CHKBREAKAT (UNKN)
FromToken = $F032

.endscope
.endscope

.scope Statements continued

;; HIMEM: (token $10): moves the top of BASIC's memory, and the program with it.
;;
;; <Auxiliary> is the distance from the old HIMEM down to the new one. When the new HIMEM is lower, the program moves
;; down, from its first byte up, and must stay above the variables. Whether the new HIMEM is RAM is not checked.
;;
;; When the new HIMEM is higher, the program is to move up, from its last byte down (CopyUp), but the test after each
;; step is the wrong way round: it copies only while the source is below <ProgramStart>. With a program in memory it
;; stops after at most one byte, and the program is lost: <ProgramStart> moves up by the distance, over bytes that
;; were never moved. With no program (<ProgramStart> = HIMEM) it copies everything from $0000 to the old HIMEM up by
;; the distance, over the screen and the variables.
;; In: X = the noun stack, its top entry the new HIMEM
;; Out: X = the noun stack, popped
;; Errors: MEM FULL if the program would reach the variables
;; Entry:
;;   ToMemoryFullError = the MEM FULL error; <LoMem> and <Load> branch here
;; Also: VHIMEM (IBSM)
HiMem = $F04D

.endscope

.scope Statements continued
.scope HiMem

;; The MEM FULL error.
;; Also: JmpMEMFULL (IBSM)
ToMemoryFullError = $F07C

;; Sets <HighMemory> to <Pointer2>, the new HIMEM, and <ProgramStart> to its old value less <Auxiliary>, the
;; distance moved.
;; Also: SETNEWHIMEM (UNKN)
SetEnds = $F099

;; Moves the program up, a byte at a time from <HighMemory> to <Accumulator>, both stepping down from the old and
;; the new HIMEM (<Step> steps first), while HIMEM is below <ProgramStart>: the test that should end the copy.
;;
;; The test's low byte is <HighMemory>'s before the step, its high byte the one after.
;; Also: SHIFTPROGUP (UNKN)
CopyUp = $F0AB

;; Steps both pointers down, then tests.
;; Also: SHIFTUPSTEP (UNKN)
Step = $F0AF

.endscope
.endscope

.scope Statements continued

;; LOMEM: (token $11): moves the bottom of the variables, and discards them (<Statements::Clr>).
;;
;; The new LOMEM must be below the program. The low byte is compared with $CA, the address of <ProgramStart>, rather
;; than with its low byte, so only the high bytes count reliably. Nothing keeps the new LOMEM out of page zero or
;; the screen.
;; In: X = the noun stack, its top entry the new LOMEM
;; Errors: MEM FULL if it is not below the program
;; Entry:
;;   MemoryFullIfCarry = the MEM FULL error if the carry is set; <Load> branches here
;; Also: VLOMEM (IBSM)
LoMem = $F0C9

.endscope

.scope Statements continued
.scope LoMem

;; The MEM FULL error if the carry is set.
;; Also: BcsJmpMEMFULL (IBSM)
MemoryFullIfCarry = $F0D4

.endscope
.endscope

.scope Statements continued

;; LOAD (token $04): reads a program from the cassette into the top of memory, below HIMEM.
;;
;; At $F0DF, which Programmer's Aid calls.
;;
;; The first record is the program's length. If it would not fit above the variables it is a MEM FULL error; if it
;; is 0 LOAD only beeps. Otherwise <ProgramStart> moves down to make room and the second record is read into the
;; program's place. The variables are kept.
;; Keeps: X
;; Errors: MEM FULL
;; See: <Save>, <ReadCassette>
;; Also: LOAD (IBSM)
Load = $F0DF

.endscope

;; The routines that point the Monitor's cassette routines at what LOAD and SAVE read and write.
.scope Cassette

;; Points the cassette routines at <Accumulator>: <Address1> = $00CE and <Address2> = $00CF, the program's length.
;; Out: Y = 0
;; Keeps: A, X
;; Also: SETHDR (IBSM)
PointAtLength = $F11E

;; Points the cassette routines at the program: <Address1> = <ProgramStart> and <Address2> = <HighMemory> - 1.
;; In: X = 1
;; Out: X = $FF
;; Uses: A, Y
;; Also: SETPRG (IBSM)
PointAtProgram = $F12C

;; Saves X in <SavedX>, then falls into SAVE (<Statements::Save>); nothing in the ROM reaches it.
;; Also: SAVEKEEPX (UNKN)
SaveKeepingX = $F140

.endscope

.scope Statements continued

;; SAVE (token $05): writes the program to the cassette: its length, then its bytes.
;;
;; Santa-Maria's listing calls it SAVE. The program's record gets a shorter header tone than the length's: $1A
;; against the Monitor's usual $40. SAVE ends by loading X from <SavedX>, which nothing on SAVE's own path
;; sets, so it returns with whatever X a routine before it saved there.
;; See: <Load>, <WriteCassette>, <WriteCassetteWithHeader>
;; Also: VSAVE (UNKN)
Save = $F142

.endscope

.scope Messages continued

;; Prints the message at offset Y, then sounds the bell.
;; In: Y = the message's offset from <Messages::GreaterThan32767>
;; Also: PRTERR (IBSM)
PrintThenBeep = $F161

.endscope

.scope Statements continued

;; POP (token $77): forgets the last GOSUB, so its RETURN will not come back to it.
;;
;; With no GOSUB active it goes to RETURN, for the BAD RETURN error.
;; Errors: BAD RETURN
;; See: <Statements::GoSub>, <Statements::Return>
;; Also: POP (IBSM)
Pop = $F167

;; TRACE (token $7D): turns TRACE mode on: the run loop prints each line's number as it runs it.
;; Out: Display::Tracing = $FF
;; See: <Display::TraceLine>
;; Also: TRACE (IBSM)
Trace = $F171

;; NOTRACE (token $7A): turns TRACE mode off.
;; Out: Display::Tracing = bit 7 clear
;; Also: NOTRACE (IBSM)
NoTrace = $F176

.endscope

.scope Display continued

;; In TRACE mode, prints # and the number of the line at <CurrentLine>, then a blank.
;; Uses: A, X, Y
;; Entry:
;;   PrintLineNumber = prints them whatever the mode
;; Also: TRACELINE (UNKN)
TraceLine = $F179

.endscope

.scope Display continued
.scope TraceLine

;; Prints # and the line's number, then a blank, whatever the mode.
;; Also: PRLINENUM (UNKN)
PrintLineNumber = $F17D

.endscope
.endscope

.scope Display continued

;; Loads the address of the line running, <CurrentLine>, into A (low) and Y (high); nothing in the ROM reaches it.
;; Out: A = the line's address, low byte, Y = its high byte
;; Keeps: X
;; Entry:
;;   Return = returns; <TraceLine> branches here when TRACE is off
;; Also: GETLINEADR (UNKN)
GetLineAddress = $F192

.endscope

.scope Display continued
.scope GetLineAddress

Return = $F196

.endscope
.endscope


;; Where each of the 32 syntax rules starts, as the tokenizer's <Tokenizer::StartRule> takes it: the address less $EC01,
;; halved.
;;
;; A rule therefore starts at an odd offset in its page; bit 7 selects the page at $ED00.
;; See: <Syntax::Table>, <Tokenizer::CallRule>
;; Also: SYNTABLNDX (IBSM)
RuleStarts = $F197

.scope Display continued

;; Prints the number in <Accumulator> and a blank: the value of a variable DSP shows.
;; In: Accumulator = the number
;; See: <Statements::PrintNumber::FromAccumulator>
;; Also: PRNUMBLANK (UNKN)
PrintNumberAndBlank = $F1B7

;; Prints the name of the variable whose value is at <Auxiliary>, then =.
;;
;; It walks the variables from LOMEM to the last one that starts below Auxiliary. A string's $ token prints as $.
;; In: Auxiliary = the address of the variable's value
;; Out: SearchPointer = the variable's address
;; Uses: A, Y
;; Also: PRVARNAME (UNKN)
PrintVariableName = $F1C9

.endscope

.scope Display continued
.scope PrintVariableName

;; Prints the name of the variable at <SearchPointer>, up to its display flag.
;; Also: PRSRCHNAME (UNKN)
PrintName = $F1F0

.endscope
.endscope

.scope Display continued

;; Stores the high byte of a numeric assignment and pops the variable; shows it if it is marked with DSP.
;; In: A = the value's high byte, Auxiliary = the variable's value, Y = 1, X = the noun stack, its top entry the
;;   variable, whose display flag the lookup left in its high byte of numbers
;; Out: X = the noun stack, one entry higher
;; See: <Statements::AssignNumber>, <TryShowNumber>
;; Also: LETNUMEND (UNKN)
FinishNumberAssignment = $F207

;; Shows a numeric variable after an assignment: # and the line number unless TRACE has printed it, then the name,
;; = and the value.
;;
;; It loads <CurrentLine> into A and Y before printing the line number, though
;; <Display::TraceLine::PrintLineNumber> reads the line itself.
;; In: negative = set in TRACE mode, Accumulator = the value, Auxiliary = the variable's value
;; Out: X = the noun stack index kept in <SavedX>
;; See: <TryShowNumber>
;; Also: SHOWNUM (UNKN)
ShowNumber = $F212

;; Pops a string assignment's variable, and shows it if it is marked with DSP.
;; In: X = the noun stack, its top entries the variable's range and address
;; Out: X = the noun stack, both popped
;; See: <Statements::LetString>, <TryShowString>
;; Also: LETSTREND (UNKN)
FinishStringAssignment = $F223

;; Shows a string variable after an assignment, as <ShowNumber> shows a number.
;; In: negative = set in TRACE mode, Auxiliary = the variable's value
;; Out: X = the noun stack index kept in <SavedX>
;; See: <TryShowString>
;; Entry:
;;   Return = returns; <FinishNumberAssignment> branches here for a variable DSP does not mark
;; Also: SHOWSTR (UNKN)
ShowString = $F22C

.endscope

.scope Display continued
.scope ShowString

Return = $F23E

.endscope
.endscope


;; Takes a number off the noun stack and adds 1.
;; In: X = the noun stack
;; Out: Accumulator = the number + 1, A = 0 for a number entry or the value's low byte for a variable's, X = the noun
;;   stack, one entry higher, Y = 0
;; Keeps: carry
;; See: <GetNumber>
;; Entry:
;;   Done = returns; <Display::FinishStringAssignment> branches here for a variable DSP does not mark
;; Also: GET16INC (UNKN)
GetNumberPlusOne = $F23F

.scope GetNumberPlusOne

Done = $F248

.endscope

.scope Operators continued

;; < (token $1C): replaces two numbers with 1 if the lower is less than the top one, 0 if not: NOT >=.
;;
;; <Operators::Not> always ends with zero clear, so the branch is always taken.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the result
;; Errors: >32767 if the difference overflows
;; See: <GreaterOrEqual>
;; Also: LESS (UNKN)
Less = $F249

;; > (token $19): 1 if the lower number is greater than the top one: NOT <=.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the result
;; Errors: >32767 if the difference overflows
;; See: <LessOrEqual>
;; Also: GREATER (UNKN)
Greater = $F24E

;; <= (token $1A): 1 if the lower number is at most the top one: the difference, negated, is not negative.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the result
;; Errors: >32767 if the difference overflows
;; Also: LESSEQ (UNKN)
LessOrEqual = $F253

;; >= (token $18): 1 if the lower number is at least the top one: the difference is not negative.
;;
;; The difference's sign (<Functions::Sgn>) halved is 0 for 0 and 1, and $FF7F for -1; <Operators::Not> turns that into
;; 1, 1 and 0. As the difference must fit in 16 bits, comparing numbers more than 32767 apart is the >32767 error.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the result
;; Errors: >32767 if the difference overflows
;; Entry:
;;   Sign = turns the difference on the noun stack into the result; <LessOrEqual> branches here
;;   ToNot = replaces the top number with NOT of it (<Operators::Not>); <Operators::Less> and <Operators::Greater>
;;   branch here, and AND and OR reach it through <Operators::Or::Store>
;; Also: GREATEQ (UNKN)
GreaterOrEqual = $F25B

.endscope

.scope Operators continued
.scope GreaterOrEqual

;; Turns the difference on the noun stack into the result; <LessOrEqual> branches here.
Sign = $F25E

;; Replaces the top number with NOT of it (<Operators::Not>); <Operators::Less> and <Operators::Greater> branch
;; here, and AND and OR reach it through <Operators::Or::Store>.
;; Also: JmpNOT (IBSM)
ToNot = $F263

.endscope
.endscope

.scope Operators continued

;; AND (token $1D): 1 if both numbers are not 0, else 0.
;;
;; It works as NOT (NOT a OR NOT b) on the 0 and 1 that <InvertBoth> leaves.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the result
;; See: <Or>
;; Also: VAND (IBSM)
And = $F266

;; OR (token $1E): 1 if either number is not 0, else 0: NOT (NOT a AND NOT b).
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the result
;; See: <InvertBoth>, <And>
;; Entry:
;;   Store = stores A as the number, then replaces it with NOT of it; <And> branches here
;; Also: VOR (IBSM)
Or = $F26D

.endscope

.scope Operators continued
.scope Or

;; Stores A as the number, then replaces it with NOT of it; <And> branches here.
Store = $F272

.endscope
.endscope

.scope Statements continued

;; STEP (token $58): sets the step of the FOR loop being set up, and the place to loop back to again, after STEP.
;; In: X = the noun stack, its top entry the step
;; See: <Statements::To>, <Statements::For>, <Statements::To::SetPlace>
;; Also: STEP (IBSM)
Step = $F279

.endscope


;; The rest of FOR: stores the new loop's variable address high byte, then removes any older FOR loop for the same
;; variable, moving the loops above it down.
;;
;; In the ROMs the move copies the <ForTokenLow> column twice and never <ForTokenHigh>, so each loop that moves down
;; keeps the token address high byte of the loop that was in its new place; NEXT then goes back to the wrong token
;; when the two addresses are in different pages. The 1983 System Master's INTBASIC copies <ForTokenHigh> instead,
;; which FORFIX builds.
;; In: A = the variable's address, high byte, Y = the new loop's index, X = the noun stack, its top entry the variable
;; Keeps: X
;; See: <Statements::For>
;; Also: FORDROPOLD (UNKN)
DropOlderForLoop = $F288

.scope Statements continued

;; NODSP of a string (token $78): stops showing the variable when it is assigned.
;; In: X = the noun stack, its top entries the variable's range and address
;; Out: X = the noun stack, both popped
;; See: <DspString>
;; Also: NODSP_STR (IBSM)
NoDspString = $F2E0

;; NODSP of a number (token $79): clears the variable's display flag.
;; In: X = the noun stack, its top entry the variable's address
;; Out: X = the noun stack, popped
;; Also: NODSP_NUM (IBSM)
NoDspNumber = $F2E1

.endscope

.scope Display continued

;; Sets the display flag of the variable on the noun stack to A, and pops it.
;;
;; The flag is the byte 3 before the value, after the name and before the next variable's address.
;; In: A = 0 or 1, X = the noun stack, its top entry the variable's address
;; Out: X = the noun stack, popped, Accumulator = the flag's address, Y = 0
;; Also: SETDSPFLAG (UNKN)
SetFlag = $F2E3

.endscope

.scope Tokenizer continued

;; A keyword matched (<Tokenizer::GotKeyword>): writes its token and goes on (<Tokenizer::PutTokenAndNext>), or fails if
;; it is a reserved word, a token of $85 and up.
;;
;; Failing with Y = 2, at the bottom of the first page, makes the name rule (<Syntax::RULE_NAME_CHARACTER>) try a digit
;; and end the name.
;; In: A = the token, Y = the item
;; Also: KEYMATCHED (UNKN)
WriteKeywordToken = $F2F8

.endscope

.scope Statements continued

;; DSP of a string (token $7B): shows the variable each time it is assigned.
;; In: X = the noun stack, its top entries the variable's range and address
;; Out: X = the noun stack, both popped
;; See: <NoDspString>
;; Also: DSP_STR (IBSM)
DspString = $F304

;; DSP of a number (token $7C): sets the variable's display flag.
;; In: X = the noun stack, its top entry the variable's address
;; Out: X = the noun stack, popped
;; Also: DSP_NUM (IBSM)
DspNumber = $F305

;; CON (token $06): continues a program stopped by Control-C, from the token where it stopped.
;;
;; <Break::Check> saved the place in the noun stack's first entries.
;; See: <Lines::RunFromToken>
;; Also: CON (IBSM)
Con = $F30A

.endscope

.scope Display continued

;; Sets a variable's display flag to 1, as DSP does; nothing in the ROM reaches it.
;; In: X = the noun stack, its top entry the variable's address
;; Out: X = the noun stack, popped
;; Also: DSPFLAGON (UNKN)
SetFlagOn = $F319

.endscope

.scope Functions continued

;; ASC( (token $3C): replaces a string with its first character's code, bit 7 set as the Apple II keeps text: 193
;; for A.
;;
;; The routine then ends as a left parenthesis does (<Operators::LeftParenthesis>), as the token opens ASC's
;; parenthesis.
;; In: X = the noun stack, its top entries the string's range and address
;; Out: X = the noun stack, its top entry the code
;; Errors: RANGE for an empty string
;; Also: ASC (IBSM)
Asc = $F31D

;; PDL (token $32): replaces a paddle's number, 0 to 3, with its position, 0 to 255.
;;
;; Only the number's low two bits count.
;; In: X = the noun stack, its top entry the paddle
;; Out: X = the noun stack, its top entry the position
;; Errors: >255
;; See: <ReadPaddle>
;; Also: PDL (IBSM)
Pdl = $F33B

.endscope


;; Reads a line into <InputBuffer> from index X, after the prompt, and goes to the warm start if it holds a
;; Control-C (<Break::CheckLine>).
;;
;; INPUT of a string reads with it.
;; In: X = where the line starts in <InputBuffer>
;; Out: X = the index of the return that ends it
;; See: <GetLine::NextCharacter>, <Strings::ReadLineInto>
;; Also: RDKEY (IBSM)
ReadInputLine = $F351

.scope Break continued

;; Goes to the warm start (<WarmEntry>) if the line in <InputBuffer> holds a Control-C, from index X down to 0.
;;
;; The index counts down only while it is below $80, so when X is $81 or more only the character at X is checked.
;; In: X = the last index to check
;; Out: A = X
;; Keeps: X, Y
;; Also: CHKCTRLC (UNKN)
CheckLine = $F354

.endscope


;; Reads a line for INPUT of numbers, with the ? prompt, and checks it for Control-C (<Break::CheckLine>).
;; Out: Y = the index of the underline that ends it, X = the same
;; See: <Editor::ReadInputLine>, <Statements::InputNumber>
;; Also: INPUTNUMLN (UNKN)
ReadNumberLine = $F366

.scope Operators continued

;; ^ (token $20): replaces two numbers with the lower one raised to the power of the top one.
;;
;; The power is repeated multiplication (<Operators::Multiply>), starting from 1: <SearchPointer> counts,
;; <SearchPointer2> holds the base. A negative exponent gives 0, but pushes it above the exponent instead of replacing
;; both operands, so they stay on the noun stack below it.
;; In: X = the noun stack: the base, then the exponent on top
;; Out: X = the noun stack, its top entry the power
;; Errors: >32767
;; Also: EXP (IBSM)
Power = $F371

.endscope


;; Takes a byte from the noun stack, less 1: VTAB's line counted from 0.
;; In: X = the noun stack
;; Out: A = the byte - 1, carry = clear for a byte of 0, X = the noun stack, one entry higher, Y = 0
;; Errors: >255
;; Entry:
;;   Return = returns; <Display::TryShowNumber> and <Display::TryShowString> branch here when no program runs
;; Also: GETBYTEDEC (UNKN)
GetByteMinusOne = $F3B3

.scope GetByteMinusOne

Return = $F3B9

.endscope

.scope Statements continued

;; PRINT's comma at the end of the statement (token $4A): moves to the next tab stop, and the line owes no return.
;; Out: ReturnPending = bit 7 clear
;; See: <NextTabStop>
;; Also: COMMA_PREND (UNKN)
PrintCommaEnd = $F3BA

.endscope


;; Runs a line's tokens with the run flag and the stack pointer set from X, checking for Control-C first; nothing in
;; the ROM reaches it.
;; In: X = the run flag and the stack pointer
;; See: <Break::Check>, <Lines::RunLoop>
;; Also: RUNTOKENS (UNKN)
RunWithStack = $F3C0

.scope Statements continued

;; PR# (token $7E): sends output to slot n's ROM, or to the screen for 0.
;; In: X = the noun stack, its top entry the slot
;; Out: X = the noun stack, popped
;; Errors: >255
;; See: <SetOutput>, <InNumber>
;; Also: PRSLOT (IBSM)
PrNumber = $F3C9

.endscope

.scope Display continued

;; After a numeric assignment to a variable DSP marks: shows it, if a program is running.
;; In: X = the noun stack
;; Out: X = the noun stack, as it was
;; See: <ShowNumber>
;; Also: TRYSHOWNUM (UNKN)
TryShowNumber = $F3D5

;; After a string assignment to a variable DSP marks: shows it, if a program is running.
;; In: X = the noun stack
;; Out: X = the noun stack, as it was
;; See: <ShowString>
;; Also: TRYSHOWSTR (UNKN)
TryShowString = $F3E0

.endscope

.scope Interpreter continued

;; Reads the next byte of the line (<Interpreter::ReadNextByte>), with Y = 0.
;; Out: A = the byte, Y = 0
;; Keeps: X, carry
;; Also: GETVERB0 (UNKN)
ReadNextLineByte = $F3EB

.endscope


;; Moves down a line for <TabToColumn>, and takes the column less the window's width as the column on that line.
;; In: A = the column less the window's width
TabNextLine = $F3F0

;; Sets the cursor's column to Y, moving down a line for each window's width it passes.
;; In: Y = the column, from 0
;; Out: CursorColumn = the column on its line
;; See: <Statements::Tab>, <NextTabStop>
;; Also: SETCURCOL (UNKN)
TabToColumn = $F3F4

;; Stores Y as the high byte of the number just pushed, then ends as a left parenthesis does
;; (<Operators::LeftParenthesis>).
;; In: Y = the high byte, X = the noun stack
;; Also: HIBYTEPAREN (UNKN)
StoreHighByteAndClose = $F404

.scope Display continued

;; Prints the string at <Auxiliary>, up to the byte with bit 7 clear that ends it, and sets <ReturnPending>.
;; In: Auxiliary = the string
;; Out: ReturnPending = $FF
;; Also: PRSTRAUX (UNKN)
PrintStringAt = $F409

.endscope

.scope Statements continued

;; IN# (token $7F): takes input from slot n's ROM, or from the keyboard for 0.
;; In: X = the noun stack, its top entry the slot
;; Out: X = the noun stack, popped
;; Errors: >255
;; See: <SetInput>, <PrNumber>
;; Also: INSLOT (IBSM)
InNumber = $F41A

.endscope

.scope Float continued

;; Adds the mantissas: <Mantissa1> = <Mantissa1> + <Mantissa2>.
;; Out: carry = the carry out of the high bytes, overflow = set when the signed sum overflowed, X = $FF
;; Uses: A
;; Keeps: Y
;; Also: ADD (A2RM78)
AddMantissas = $F425

.endscope

.scope Float continued
.scope AddMantissas

;; Also: ADD1 (A2RM78)
NextByte = $F428

.endscope
.endscope

.scope Float continued

;; Prepares for multiplying or dividing: makes both mantissas positive and counts the negative ones in
;; <Float::SignCount>.
;;
;; It calls <Float::PositiveAndSwap> for FP1, which swaps the accumulators, then falls into it for the other, which
;; swaps them back. A negative operand is negated and normalized, so its exponent may change.
;; Out: A = <Exponent2>, Y = <Exponent1>, X = 0, carry = set, Extension..Extension+2 = <Mantissa1>
;; Errors: jumps to <Float::OverflowJump> when an operand of -2 with the largest exponent is made positive
;; Also: MD1 (A2RM78)
MakeOperandsPositive = $F432

;; Makes <Float::Mantissa1> positive, adding 1 to <Float::SignCount> if it was negative, then swaps FP1 and FP2 with
;; the carry set.
;; Out: A = the new <Exponent2>, Y = the new <Exponent1>, X = 0, carry = set,
;;   Extension..Extension+2 = the new <Mantissa1>
;; Errors: jumps to <Float::OverflowJump> as <Float::Negate> does
;; Also: ABSWAP (A2RM78)
PositiveAndSwap = $F437

.endscope

.scope Float continued
.scope PositiveAndSwap

;; Sets the carry for the multiply or divide that follows.
;; Also: ABSWAP1 (A2RM78)
Positive = $F440

.endscope
.endscope

.scope Float continued

;; Exchanges FP1 and FP2, leaving in <Float::Extension> a copy of the mantissa that moves to FP1.
;;
;; X counts 4 to 1, from the mantissas' low bytes to the exponents. Each byte that moves to FP1 is stored again on the
;; next pass at <Extension>-1,X: <Extension>+2 down to <Extension>. <Extension>+3 gets Y.
;; In: Y = what to store at <Extension>+3
;; Out: A = the new <Exponent2>, Y = the new <Exponent1>, X = 0, Extension..Extension+2 = the new <Mantissa1>
;; Keeps: carry
;; Also: SWAP (A2RM78)
Swap = $F441

.endscope

.scope Float continued
.scope Swap

;; Also: SWAP1 (A2RM78)
NextByte = $F443

.endscope
.endscope

.scope Float continued

;; Converts the 16-bit integer in <Mantissa1> (high byte) and <Mantissa1>+1 to floating point in FP1.
;;
;; At $F451. The exponent starts at <Float::INTEGER_EXPONENT>, the scale of an integer in the mantissa's top 16 bits,
;; and normalizing adjusts it. <Mantissa1>+2 is taken as the fraction: 0 for a whole number.
;; In: Mantissa1, Mantissa1+1 = the integer, Mantissa1+2 = its fraction
;; Out: Exponent1/Mantissa1 = the number
;; Keeps: X, Y
;; Also: FLOAT (A2RM78)
FromInteger = $F451

;; Normalizes FP1: shifts the mantissa left, one less in the exponent each time, until its top two bits differ or the
;; exponent reaches 0.
;;
;; A mantissa of 0 is shifted until the exponent is 0, which is how the package's 0 ends up with an exponent of 0.
;; Out: Exponent1/Mantissa1 = the number, normalized
;; Keeps: X, Y
;; Entry:
;;   CheckExponent = returns at once when the exponent is already 0
;; Also: NORM1 (A2RM78)
Normalize = $F455

.endscope

.scope Float continued
.scope Normalize

;; Normalizes unless the exponent is 0.
;; Also: NORM (A2RM78)
CheckExponent = $F463

;; Also: RTS1 (A2RM78)
Done = $F467

.endscope
.endscope

.scope Float continued

;; Subtracts: FP1 = FP2 - FP1.
;;
;; At $F468. It negates FP1 and adds.
;; Out: Exponent1/Mantissa1 = the difference
;; Errors: jumps to <Float::OverflowJump> on overflow
;; Entry:
;;   Align = aligns the operands, then adds: <Float::Add> enters here while the exponents differ
;; See: <Float::Add>, <Float::Negate>
;; Also: FSUB (A2RM78)
Subtract = $F468

.endscope

.scope Float continued
.scope Subtract

;; Swaps the operands or shifts FP1 right, as <Float::Align> does, then adds.
;; Also: SWPALGN (A2RM78)
Align = $F46B

.endscope
.endscope

.scope Float continued

;; Adds: FP1 = FP1 + FP2.
;;
;; At $F46E. While the exponents differ, the operand with the smaller one goes to FP1 and is shifted right
;; (<Float::Align>); then the mantissas are added and the sum normalized. A sum that overflows is shifted back right,
;; with the carry as its sign.
;; Out: Exponent1/Mantissa1 = the sum
;; Errors: jumps to <Float::OverflowJump> on overflow
;; Entry:
;;   Finish = normalizes the mantissa, or after a signed overflow shifts it right with the carry as its sign:
;;     <Float::Negate> ends here
;; See: <Float::Subtract>, <Float::AddMantissas>, <Float::Normalize>
;; Also: FADD (A2RM78)
Add = $F46E

.endscope

.scope Float continued
.scope Add

;; Normalizes, or after a signed overflow shifts the mantissa right with the carry as its sign.
;; Also: ADDEND (A2RM78)
Finish = $F477

.endscope
.endscope

.scope Float continued

;; Aligns the operands for adding: swaps them if FP2's exponent is the smaller, otherwise shifts FP1 right one place.
;; In: carry = set when <Exponent2> is not below <Exponent1>, as a compare of the two leaves it
;; Also: ALGNSWP (A2RM78)
Align = $F47B

;; Shifts FP1 right one place, arithmetically (the sign stays), adding 1 to the exponent.
;;
;; The six bytes shifted are <Mantissa1> and the first three of <Extension>, so the bit shifted out of the mantissa
;; goes into the extension, and the carry is the bit shifted out of <Extension>+2.
;; Out: X = 0, carry = the bit shifted out
;; Keeps: Y
;; Errors: jumps to <Float::OverflowJump> when the exponent passes $FF
;; Entry:
;;   ShiftInCarry = shifts in the carry as the top bit instead of the sign
;;   KeepExponent = shifts in the carry, without changing the exponent: <Float::Multiply> enters here
;; Also: RTAR (A2RM78)
ShiftRight = $F47D

.endscope

.scope Float continued
.scope ShiftRight

;; Shifts in the carry as the top bit, adding 1 to the exponent.
;; Also: RTLOG (A2RM78)
ShiftInCarry = $F480

;; Shifts in the carry as the top bit, without changing the exponent.
;; Also: RTLOG1 (A2RM78)
KeepExponent = $F484

;; Also: ROR1 (A2RM78)
NextByte = $F486

.endscope
.endscope

.scope Float continued

;; Multiplies: FP1 = FP1 x FP2.
;;
;; At $F48C. The exponents are added (<Float::SetResultExponent>). The multiplier, a copy of FP1's mantissa in
;; <Float::Extension>, is shifted right a bit at a time, together with the product in <Float::Mantissa1>, and the
;; multiplicand, FP2's mantissa, is added into the product when the bit shifted out is 1. 24 steps give the top 24
;; bits of the product, which is negated if one operand was negative.
;; Out: Exponent1/Mantissa1 = the product
;; Errors: jumps to <Float::OverflowJump> on overflow; an underflow gives 0
;; See: <Float::MakeOperandsPositive>, <Float::SetResultExponent>, <Float::FinishMultiplyDivide>
;; Also: FMUL (A2RM78)
Multiply = $F48C

.endscope

.scope Float continued
.scope Multiply

;; One step: shifts the product and the multiplier right, and adds the multiplicand when the bit was 1.
;; Also: MUL1 (A2RM78)
Step = $F495

;; Also: MUL2 (A2RM78)
NextStep = $F49D

.endscope
.endscope

.scope Float continued

;; Ends multiplying or dividing: normalizes the result, after negating it if the low bit of <Float::SignCount> is set.
;; Errors: jumps to <Float::OverflowJump> as <Float::Negate> does
;; Entry:
;;   NormalizeOrNegate = normalizes, or with the carry set negates first: <Float::SetResultExponent> enters here with
;;     the carry clear
;; Also: MDEND (A2RM78)
FinishMultiplyDivide = $F4A0

.endscope

.scope Float continued
.scope FinishMultiplyDivide

;; Normalizes, or negates first when the carry is set.
;; Also: NORMX (A2RM78)
NormalizeOrNegate = $F4A2

.endscope
.endscope

.scope Float continued

;; Negates FP1's mantissa (two's complement), then normalizes it.
;;
;; The branch at the end is always taken (X is 0), into <Float::Add::Finish>, which also handles negating -2 ($800000),
;; whose negation overflows: it is shifted right with the exponent one more.
;; Out: Exponent1/Mantissa1 = the number negated
;; Keeps: Y
;; Errors: jumps to <Float::OverflowJump> when -2 with the largest exponent is negated
;; Also: FCOMPL (A2RM78)
Negate = $F4A4

.endscope

.scope Float continued
.scope Negate

;; Subtracts one byte of the mantissa from 0, from the low byte up: X runs from 3 to 1.
;; Also: COMPL1 (A2RM78)
NextByte = $F4A7

.endscope
.endscope

.scope Float continued

;; Divides: FP1 = FP2 / FP1.
;;
;; At $F4B2. The exponents are subtracted (<Float::SetResultExponent>). Each of the 23 steps subtracts the divisor,
;; FP1's mantissa copied into <Float::Extension>, from the dividend, FP2's mantissa, keeping the difference if it
;; is not negative, shifts the result bit into the quotient in <Float::Mantissa1>, and shifts the dividend left.
;; Out: Exponent1/Mantissa1 = the quotient
;; Errors: jumps to <Float::OverflowJump> on overflow, which a divisor that is not normalized (0 among them) also
;;   causes; an underflow gives 0
;; See: <Float::MakeOperandsPositive>, <Float::SetResultExponent>, <Float::FinishMultiplyDivide>
;; Also: FDIV (A2RM78)
Divide = $F4B2

.endscope

.scope Float continued
.scope Divide

;; One step: the dividend less the divisor, pushed a byte at a time from the low byte.
;; Also: DIV1 (A2RM78)
Step = $F4BA

;; Also: DIV2 (A2RM78)
SubtractByte = $F4BD

;; Takes a byte of the difference back, and keeps it as the dividend's when the divisor fitted.
;; Also: DIV3 (A2RM78)
NextByte = $F4C7

;; Also: DIV4 (A2RM78)
SkipByte = $F4CC

.endscope
.endscope

.scope Float continued

;; Sets the result's exponent for multiplying or dividing, and clears <Float::Mantissa1> for the result.
;;
;; The biased exponents' sum or difference carries the bias once too many or too few: with the carry set, a
;; positive A is the exponent less the bias and a negative one an overflow; with the carry clear, a negative A is the
;; exponent plus the bias and a positive one an underflow. On an underflow it drops its caller's return address and
;; returns 0 from <Float::Multiply> or <Float::Divide> instead: the mantissa of 0 is normalized until the exponent is 0.
;; In: A = the exponents' sum or difference, carry and negative = as the add or subtract left them, X = 0
;; Out: Exponent1 = the exponent, Mantissa1 = 0, Y = 23, the steps of a division
;; Errors: jumps to <Float::OverflowJump> on overflow
;; Also: MD2 (A2RM78)
SetResultExponent = $F4E2

.endscope

.scope Float continued
.scope SetResultExponent

;; Stores the exponent, with the bias exclusive-ORed back.
;; Also: MD3 (A2RM78)
Store = $F4F0

;; After a carry: an overflow unless the exponent is positive.
;; Also: OVCHK (A2RM78)
CheckOverflow = $F4F7

.endscope
.endscope

.scope Float continued

;; An overflow: jumps to the program's handler at <Float::OverflowJump>.
;; Also: OVFL (A2RM78)
Overflow = $F4F9

.endscope

.scope MiniAssembler continued

;; Assembles a relative branch: the offset from the instruction after it to the target in <Address2>, or <Error> when
;; the target is out of reach. Falls into <StoreInstruction>.
;; In: A = the operand's format, carry = set, Address2/Address2High = the target
;; Out: Address2 = the offset
;; Also: REL (A2RM78)
Branch = $F500

.endscope

.scope MiniAssembler continued
.scope Branch

;; Also: REL2 (A2RM78)
Offset = $F50C

;; The high byte must say the offset fits in a signed byte: 0, or $FF for a branch backward.
;; Also: REL3 (A2RM78)
Page = $F516

;; Also: ERR3 (A2RM78)
ToError = $F519

.endscope
.endscope

.scope MiniAssembler continued

;; Stores the assembled instruction at <ProgramCounter>, shows it over the line typed, moves the address past it and
;; reads the next line.
;;
;; The instruction is the opcode in <Address1High> and the operand in <Address2> and <Address2High>, which follow it
;; in page zero. <Disassembler::PrintInstruction> lists the instruction over the line typed.
;; In: OperandLength = the operand's bytes, as <Disassembler::Decode::Opcode> left it
;; Also: FINDOP (A2RM78)
StoreInstruction = $F51B

.endscope

.scope MiniAssembler continued
.scope StoreInstruction continued

;; Also: FNDOP2 (A2RM78)
NextByte = $F51D

.endscope
.endscope

.scope MiniAssembler continued

;; A "$" line: runs the Monitor command for the key found, then reads the next number and finds its key.
;;
;; It reads the line as the Monitor's command line does: a number, then a key it looks up in <Commands::Keys> and runs
;; through <Commands::RunCommand>. A Return ends the line as the Monitor's <Commands::ExamineNextOrBlank> handles it:
;; alone, it examines the bytes after the last ones shown. A key that is not a command sounds the bell.
;; In: Y = the key's place in <Commands::Keys>
;; Entry:
;;   ReadNumber = reads the first number, with Y at the place in <InputBuffer> after the "$": <ReadLine> enters here
;; Also: FAKEMON3 (A2RM78)
RunMonitorCommand = $F538

.endscope

.scope MiniAssembler continued
.scope RunMonitorCommand

;; Reads a number and the key after it.
;; In: Y = the place in <InputBuffer>
;; Also: FAKEMON (A2RM78)
ReadNumber = $F53D

;; Looks the key up in <Commands::Keys>, from the end.
;; Also: FAKEMON2 (A2RM78)
FindKey = $F544

.endscope
.endscope

.scope MiniAssembler continued

;; Finds the opcode whose mnemonic and format the line has, and assembles it.
;;
;; It tries the opcode in <Address1High>, then counts it down: <ParseOperand> leaves it 0, so the opcodes are tried
;; from $00, then $FF down to $01. When none matches, a one-byte operand is tried again as two bytes, as a number
;; below $100 can be either: "JMP 12" assembles as an absolute jump. Falls into <Error> when nothing matches.
;; In: Address4/Address4High = the packed mnemonic, TypedFormat = the operand's format, TypedLength = its length
;; Also: TRYNEXT (A2RM78)
FindOpcode = $F55C

.endscope

.scope MiniAssembler continued
.scope FindOpcode continued

;; Also: NREL (A2RM78)
CompareFormat = $F578

;; The next opcode, then the two-byte format once.
;; Also: NEXTOP (A2RM78)
NextOpcode = $F57C

.endscope
.endscope

.scope MiniAssembler continued

;; Shows where the line went wrong: a caret under the character before the place in <CommandPosition>, then the bell,
;; and reads a new line.
;;
;; The line typed starts in the column after the "!", so the caret, after as many blanks as the place, falls under the
;; character before it.
;; Entry:
;;   AtY = at the place in Y: <ReadLine> and <ParseMnemonic> enter here
;; Also: ERR (A2RM78)
Error = $F586

.endscope

.scope MiniAssembler continued
.scope Error

;; Shows where the line went wrong, under the character before the place in Y.
;; In: Y = the place in <InputBuffer>
;; Also: ERR2 (A2RM78)
AtY = $F588

.endscope
.endscope

.scope MiniAssembler continued

;; Sounds the bell, then reads a new line.
;; Also: RESETZ (A2RM78)
Restart = $F592

;; Reads a line after the "!" prompt and assembles it: an address and a colon, a blank, or a "$" line.
;;
;; An address becomes <ProgramCounter>, through the Monitor's <Monitor:SetPcFromA1::Loop>. A line that is none of the three,
;; a Return alone among them, is an error.
;; Entry:
;;   ToError = <Error::AtY> unless the zero flag is set: <ParseOperand> enters here
;; Also: NXTLINE (A2RM78)
ReadLine = $F595

.endscope

.scope MiniAssembler continued
.scope ReadLine

;; An error unless the character after the address is the colon, and an address came before it.
;; Also: ERR4 (A2RM78)
ToError = $F5B1

.endscope
.endscope

.scope MiniAssembler continued

;; Reads the mnemonic: its three letters, five bits each, packed into <Address4> and <Address4High> as the Monitor's
;; mnemonic tables hold them. Falls into <ParseOperand>.
;; In: Y = the place in <InputBuffer>
;; Also: SPACE (A2RM78)
ParseMnemonic = $F5B9

.endscope

.scope MiniAssembler continued
.scope ParseMnemonic continued

;; Also: NXTMN (A2RM78)
NextLetter = $F5BD

;; Turns the letter into its 5-bit code, in A's top bits.
;; Also: NXTM (A2RM78)
LetterCode = $F5C0

;; Shifts the letter's bits into the packed mnemonic; after the last letter, one bit more.
;; Also: NXTM2 (A2RM78)
PackBits = $F5CB

.endscope
.endscope

.scope MiniAssembler continued

;; Reads the operand into <TypedFormat>, then checks that the line ends, and finds the opcode (<FindOpcode>).
;;
;; For each of the six format positions, from "$" to ",Y", it looks for the position's characters
;; (<Monitor:FormatCharacter1> and <Monitor:FormatCharacter2>) and shifts a bit into the format: 1 when they are there. The number
;; comes at <NUMBER_POSITION>, read by <ReadHexNumber>; its length goes in <TypedLength>, and the format takes it in
;; its low two bits, with the "$" bit for a number that has no "$", "($" or "#$" before it. After the operand comes a
;; comment (";") or the end of the line.
;;
;; The "$" of "($" and "#$" may be left out: a position whose first character matches gives a 1 when its second is
;; "$" or it has none, whatever follows.
;; In: Y = the place in <InputBuffer>
;; Out: Address1High = 0, the first opcode <FindOpcode> tries, Address2/Address2High = the number,
;;   CommandPosition = the place of the end of the line
;; Also: FORM1 (A2RM78)
ParseOperand = $F5D9

.endscope

.scope MiniAssembler continued
.scope ParseOperand

;; Looks for the position's first character.
;; Also: FORM2 (A2RM78)
NextPosition = $F5DB

;; No match: a 0 bit, and the character read again.
;; Also: FORM3 (A2RM78)
NoMatch = $F5F8

;; Backs up a character, so that the next position reads it.
;; Also: FORM4 (A2RM78)
BackUp = $F5F9

;; Shifts the bit into the format; at the number's position, reads the number.
;; Also: FORM5 (A2RM78)
ShiftBit = $F5FA

;; Stores the length: <ReadHexNumber> leaves X 1 after a digit and 0 for none, and a high byte makes it 2.
;; Also: FORM6 (A2RM78)
StoreLength = $F608

;; The next position. Storing X each time leaves <Address1High> 0 after the last.
;; Also: FORM7 (A2RM78)
NextFormatPosition = $F60D

;; Stores the format; a comment or the end of the line must follow.
;; Also: FORM8 (A2RM78)
StoreFormat = $F622

;; Goes to <FindOpcode>.
;; Also: FORM9 (A2RM78)
ToFind = $F631

.endscope
.endscope

.scope MiniAssembler continued

;; Returns the next character of the line that is not a blank.
;; In: Y = the place in <InputBuffer>
;; Out: A = the character, Y = the place after it, zero = clear
;; Keeps: X
;; Also: GETNSP (A2RM78)
NextNonBlank = $F634

.endscope

.scope Float continued

;; Shifts FP1 right one place, then converts it to an integer as <Float::ToInteger> does.
;;
;; At $F63D. <Float::ToInteger> comes back here for each place the number must move.
;; Errors: jumps to <Float::OverflowJump> as <Float::ToInteger> does
;; Also: FIX1 (A2RM78)
ShiftTowardInteger = $F63D

;; Converts FP1 to a 16-bit integer in <Float::Mantissa1> (high byte) and <Float::Mantissa1>+1.
;;
;; At $F640. It shifts the mantissa right (<Float::ShiftTowardInteger>) until the exponent is
;; <Float::INTEGER_EXPONENT>, $8E (2^14). A negative number with a fraction left over is moved one toward 0, but only
;; the fraction's top 8 bits, in <Float::Mantissa1>+2, are looked at: the shifting moves the rest into
;; <Float::Extension>, so a negative number whose fraction is below 1/256 is rounded down instead. A number below 1 in
;; size gives 0 (<Float::ToInteger::Zero>).
;; In: Exponent1/Mantissa1 = the number
;; Out: Mantissa1, Mantissa1+1 = the integer
;; Keeps: Y
;; Errors: jumps to <Float::OverflowJump> when the number is 32768 or more in size, but for -32768
;; Entry:
;;   Zero = returns 0
;; See: <Float::FromInteger>
;; Also: FIX (A2RM78)
ToInteger = $F640

.endscope

.scope Float continued
.scope ToInteger

;; Also: FIXRTS (A2RM78)
Done = $F656

;; Returns 0: clears <Float::Mantissa1> and <Float::Mantissa1>+1.
;; Out: A = 0
;; Also: UNDFL (A2RM78)
Zero = $F657

.endscope
.endscope

.scope MiniAssembler continued

;; The Mini-Assembler's entry point, F666G from the Monitor: sounds the bell and reads the first line.
;;
;; At $F666.
;; Also: MINIASM (UNKN)
Run = $F666

.endscope

.scope Registers continued

;; Saves A, X, Y and the status in <Registers::StashedA> to <Registers::StashedStatus>, and returns a nibble from the
;; stack.
;;
;; The nibble is the low nibble of the stack byte two above the stack pointer, which is the high byte of the return
;; address when this is called with JSR, shifted into A's high nibble.
;; Out: A = the nibble, in bits 4-7
;; Uses: X
;; Keeps: Y
;; See: <Registers::Recover>
;; Also: Save_Registers (UNKN)
Stash = $F669

;; Restores A, X, Y and the status from <Registers::StashedA> to <Registers::StashedStatus>.
;; Out: A = <Registers::StashedA>, X = <Registers::StashedX>, Y = <Registers::StashedY>, P = <Registers::StashedStatus>
;; See: <Registers::Stash>
;; Also: Restore_Registers (UNKN)
Recover = $F67E

.endscope

.scope Sweet16 continued

;; Runs the SWEET16 code that follows the JSR to here, until its RTN.
;;
;; At $F689. The 6502's registers are saved with the Monitor's <SaveRegisters> and put back at RTN
;; (<Sweet16::Exit>), which goes on after the RTN. The return address the JSR pushed, the last byte of the JSR,
;; becomes R15; each instruction steps it first.
;; Keeps: A, X, Y
;; Entry:
;;   WithoutSaving = runs without saving the 6502's registers, so RTN puts back those saved last: the Programmer's
;;     Aid ROM's Renumber calls it as SW16+3, to go back to SWEET16 after some 6502 code
;; See: <Sweet16::Step>, <Sweet16::Exit>
;; Also: SW16 (A2RM78)
Run = $F689

.endscope

.scope Sweet16 continued
.scope Run

;; Runs without saving the 6502's registers.
WithoutSaving = $F68C

;; The interpreter's loop: one instruction at a time.
;; Also: SW16B (A2RM78)
Loop = $F692

.endscope
.endscope

.scope Sweet16 continued

;; Runs one SWEET16 instruction: steps R15 to it, and returns into its routine.
;;
;; The page of the routine, <Sweet16::ROUTINE_PAGE>, is pushed first. The opcode's low nibble, doubled, goes in X, the
;; register's offset; exclusive-ORing the low nibble out again leaves the high nibble. A register instruction records
;; its register in <Sweet16::Register14High> and finds its routine in <Sweet16::RegisterRoutines> at the high nibble
;; doubled.
;;
;; A register instruction's routine starts with X = the register's offset, Y = the high nibble doubled (which
;; <Sweet16::Compare> uses), A = the low byte of its own address less 1, and the carry clear.
;; Entry:
;;   Fetch = without stepping R15
;;   NonRegister = runs the instruction without a register at R15, with X = its opcode doubled
;; Also: SW16C (A2RM78)
Step = $F698

.endscope

.scope Sweet16 continued
.scope Step

;; Pushes the routine's page and reads the opcode.
;; Also: SW16D (A2RM78)
Fetch = $F69E

;; An instruction without a register: steps R15 to the byte after the opcode, its offset, and returns into the
;; routine from <Sweet16::NonRegisterRoutines>.
;;
;; The routine starts with A = the number of the register that got the last result, the carry as that instruction
;; left it, and Y = 0.
;; Also: TOBR (A2RM78)
NonRegister = $F6B9

;; Also: TOBR2 (A2RM78)
PushRoutine = $F6BF

.endscope
.endscope

.scope Sweet16 continued

;; Leaves SWEET16: puts back the 6502's registers and continues the 6502 program after the RTN.
;;
;; R15 points past the RTN, as <Sweet16::Step::NonRegister> stepped it. Dropping the return to
;; <Sweet16::Run::Loop> leaves the interpreter.
;; Also: RTNZ (A2RM78)
Exit = $F6C7

;; SET's work: loads the two bytes after the opcode into the register, then steps R15 past them.
;; In: X = the register's offset, Y = 2
;; Also: SETZ (A2RM78)
SetConstant = $F6CF

.endscope

.scope Sweet16 continued
.scope SetConstant

;; Also: SET2 (A2RM78)
Done = $F6E2

.endscope
.endscope

.scope Sweet16 continued

;; The routines of the register instructions, interleaved with <Sweet16::NonRegisterRoutines>: for the high nibbles 1
;; to F, at every other byte from here.
;; Also: OPTBL (A2RM78)
RegisterRoutines = $F6E3

;; The routines of the instructions without a register, opcodes 00 to 0F, at every other byte from here.
;; Also: BRTBL (A2RM78)
NonRegisterRoutines = $F6E4

;; SET Rn (1n): loads a constant into Rn. The branch is always taken, as A, the low byte of Set's address less 1,
;; is positive.
;; Also: SET (A2RM78)
Set = $F703

;; LD Rn (2n): R0 = Rn.
;;
;; Its first byte is LDA zero page,X; the operand, 0, is the BRK of <Sweet16::Break>, which BK's table entry points
;; at.
;; In: X = the register's offset
;; Also: LD (A2RM78)
Load = $F705

;; BK (0A): runs a 6502 BRK, which stops in the Monitor. Its BRK is also the operand of <Sweet16::Load>'s first
;; instruction, after which <Sweet16::Load> goes on here.
;; Also: BK (A2RM78)
Break = $F706

;; ST Rn (3n): Rn = R0.
;; In: X = the register's offset
;; Also: ST (A2RM78)
Store = $F70E

;; ST @Rn (5n): stores R0's low byte at the address in Rn, then steps Rn up; R0 is the last result.
;; In: X = the register's offset
;; Out: Y = 0
;; Entry:
;;   FromA = stores A instead: <Sweet16::BranchToSubroutine> enters here
;;   SetResult = records the register Y as the last result, then steps Rn up
;; Also: STAT (A2RM78)
StoreIndirect = $F717

.endscope

.scope Sweet16 continued
.scope StoreIndirect

;; Stores A at the address in Rn, then steps Rn up.
;; Also: STAT2 (A2RM78)
FromA = $F719

;; Records Y's register as the last result, then steps Rn up.
;; Also: STAT3 (A2RM78)
SetResult = $F71D

.endscope
.endscope

.scope Sweet16 continued

;; INR Rn (En): Rn = Rn + 1.
;; In: X = the register's offset
;; Keeps: A, Y
;; Also: INR (A2RM78)
Increment = $F71F

.endscope

.scope Sweet16 continued
.scope Increment

;; Also: INR2 (A2RM78)
Done = $F725

.endscope
.endscope

.scope Sweet16 continued

;; LD @Rn (4n): loads the byte at the address in Rn into R0, with a high byte of 0, then steps Rn up.
;; In: X = the register's offset
;; Out: Y = 0
;; Also: LDAT (A2RM78)
LoadIndirect = $F726

;; POP @Rn (8n): steps Rn down, then loads the byte at its address into R0, with a high byte of 0.
;;
;; Apple's listing calls it POP, which Integer BASIC's POP statement uses in this assembly.
;; In: X = the register's offset
;; Also: POP16 (UNKN)
Pop = $F730

;; POPD @Rn (Cn): steps Rn down twice, loading the two bytes there into R0, the high byte first.
;; In: X = the register's offset
;; Out: Y = 0
;; Entry:
;;   PopByte = steps Rn down and loads the low byte, with the high byte in Y
;;   ResultInR0 = records R0 as the last result: <Sweet16::StorePop> ends here
;; Also: POPD (A2RM78)
PopDouble = $F734

.endscope

.scope Sweet16 continued
.scope PopDouble

;; Steps Rn down and loads R0's low byte from there, and its high byte from Y.
;; Also: POP2 (A2RM78)
PopByte = $F73A

;; Records R0 as the last result.
;; Also: POP3 (A2RM78)
ResultInR0 = $F743

.endscope
.endscope

.scope Sweet16 continued

;; LDD @Rn (6n): loads the two bytes at the address in Rn into R0, stepping Rn up past them.
;; In: X = the register's offset
;; Out: Y = 0
;; Also: LDDAT (A2RM78)
LoadDoubleIndirect = $F748

;; STD @Rn (7n): stores R0's two bytes at the address in Rn, stepping Rn up past them.
;; In: X = the register's offset
;; Out: Y = 0
;; Also: STDAT (A2RM78)
StoreDoubleIndirect = $F752

;; STP @Rn (9n): steps Rn down, then stores R0's low byte at its address.
;; In: X = the register's offset
;; Out: Y = 0
;; Also: STPAT (A2RM78)
StorePop = $F75C

;; DCR Rn (Fn): Rn = Rn - 1.
;; In: X = the register's offset
;; Keeps: Y
;; Also: DCR (A2RM78)
Decrement = $F766

.endscope

.scope Sweet16 continued
.scope Decrement

;; Also: DCR2 (A2RM78)
LowByte = $F76C

.endscope
.endscope

.scope Sweet16 continued

;; SUB Rn (Bn): R0 = R0 - Rn, recording R0 and the carry in <Sweet16::Register14High>.
;; In: X = the register's offset
;; Also: SUB (A2RM78)
Subtract = $F76F

;; CPR Rn (Dn): R13 = R0 - Rn, recording R13 and the carry in <Sweet16::Register14High>.
;;
;; Y is $1A, R13's offset, because <Sweet16::Step> left the high nibble, D, doubled in it.
;; In: X = the register's offset, Y = the result's register offset
;; Entry:
;;   StoreHigh = stores A as the result's high byte, then records the result's register and the carry:
;;     <Sweet16::Add> enters here
;; Also: CPR (A2RM78)
Compare = $F771

.endscope

.scope Sweet16 continued
.scope Compare

;; Stores the high byte of the result, then records its register, Y, and the carry in <Sweet16::Register14High>.
;; Also: SUB2 (A2RM78)
StoreHigh = $F77D

.endscope
.endscope

.scope Sweet16 continued

;; ADD Rn (An): R0 = R0 + Rn, recording R0 and the carry in <Sweet16::Register14High>.
;;
;; Apple's listing calls it ADD, which the floating point's <Float::AddMantissas> has in this assembly. The carry is
;; clear: <Sweet16::Step> shifted zeros out of the high nibble.
;; In: X = the register's offset
;; Also: ADD16 (UNKN)
Add = $F786

;; BS (0C): calls a SWEET16 subroutine: pushes R15 through R12, then branches.
;;
;; X is $18, R12's offset, because <Sweet16::Step> doubled the opcode, $0C. The push records R0 as the last result.
;; Also: BS (A2RM78)
BranchToSubroutine = $F794

;; BR (01): branches always: adds the signed offset byte at R15 to R15.
;; In: Y = 0
;; Also: BR (A2RM78)
Branch = $F79E

;; BNC (02): branches if the last result's carry is clear.
;; In: Y = 0, carry = the last result's carry
;; Entry:
;;   Take = branches whatever the carry, which must be clear: the other branches enter here
;;   Done = returns without branching
;; Also: BNC (A2RM78)
BranchIfNoCarry = $F79F

.endscope

.scope Sweet16 continued
.scope BranchIfNoCarry

;; Adds the offset to R15.
;; Also: BR1 (A2RM78)
Take = $F7A1

;; Also: BR2 (A2RM78)
AddOffset = $F7A6

;; No branch.
;; Also: BNC2 (A2RM78)
Done = $F7AF

.endscope
.endscope

.scope Sweet16 continued

;; BC (03): branches if the last result's carry is set.
;; In: carry = the last result's carry
;; Also: BC (A2RM78)
BranchIfCarry = $F7B0

;; BP (04): branches if the last result is positive (its high byte's bit 7 clear).
;; In: A = the last result's register
;; Also: BP (A2RM78)
BranchIfPlus = $F7B3

;; BM (05): branches if the last result is negative.
;; In: A = the last result's register
;; Also: BM (A2RM78)
BranchIfMinus = $F7BA

;; BZ (06): branches if the last result is 0.
;; In: A = the last result's register
;; Also: BZ (A2RM78)
BranchIfZero = $F7C1

;; BNZ (07): branches if the last result is not 0.
;; In: A = the last result's register
;; Also: BNZ (A2RM78)
BranchIfNotZero = $F7CA

;; BM1 (08): branches if the last result is -1 ($FFFF).
;; In: A = the last result's register
;; Also: BM1 (A2RM78)
BranchIfMinusOne = $F7D3

;; BNM1 (09): branches if the last result is not -1.
;; In: A = the last result's register
;; Also: BNM1 (A2RM78)
BranchIfNotMinusOne = $F7DE

;; Opcodes 0D to 0F: nothing. They pass over the byte after them, as an untaken branch does.
;; Also: NUL (A2RM78)
Nothing = $F7E8

;; RS (0B): returns from a SWEET16 subroutine: pops R15 through R12.
;; Also: RS (A2RM78)
ReturnFromSubroutine = $F7E9

;; RTN (00): leaves SWEET16 (<Sweet16::Exit>).
;; Also: RTN (A2RM78)
Return = $F7FA

.endscope

;; Inherit: <Monitor:LowRes>
.scope LowRes

;; Inherit: <Monitor:LowRes::Plot>
;; `PLOT` jumps here.
;; Also: PLOT (A2RM78, A2RM79, IIEROM82, IIETRM85)
Plot = $F800

;; Inherit: <Monitor:LowRes::HorizontalLine>
;; `HLIN` jumps here.
;; Also: HLINE (A2RM78, A2RM79, IIEROM82, IIETRM85)
HorizontalLine = $F819

;; Inherit: <Monitor:LowRes::VerticalLine>
;; `VLIN` jumps here.
;; Also: VLINE (A2RM78, A2RM79, IIEROM82, IIETRM85)
VerticalLine = $F828

;; Inherit: <Monitor:LowRes::RowAddress>
;; SCRN( calls it to find a block's row.
;; Also: GBASCALC (A2RM78, A2RM79, IIEROM82, IIETRM85)
RowAddress = $F847

;; Inherit: <Monitor:LowRes::SetColor>
;; COLOR= jumps here.
;; Also: SETCOL (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetColor = $F864

.endscope

.scope Disassembler continued
;; Inherit: <Monitor:Disassembler::Decode>
.scope Decode

;; Inherit: <Monitor:Disassembler::Decode::Opcode>
;; The Mini-Assembler calls it on each opcode it tries.
;; Also: INSDS2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
Opcode = $F88E

.endscope
.endscope

.scope Disassembler continued

;; Inherit: <Monitor:Disassembler::PrintInstruction>
;; The Mini-Assembler shows each line it assembles with it.
;; Also: INSTDSP (A2RM78, A2RM79, IIEROM82, IIETRM85)
PrintInstruction = $F8D0

.endscope


;; Inherit: <Monitor:PrintBlanks>
;; Also: PRBL2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
PrintBlanks = $F94A

;; Inherit: <Monitor:NextInstruction>
;; Also: PCADJ (A2RM78, A2RM79, IIEROM82, IIETRM85)
NextInstruction = $F953

;; Inherit: <Monitor:ReadPaddle>
;; `PDL` calls it.
;; Also: PREAD (A2RM78, A2RM79, IIEROM82, IIETRM85)
ReadPaddle = $FB1E

;; Inherit: <Monitor:SetText>
;; `TEXT` runs it directly from the verb table.
;; Also: SETTXT (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetText = $FB39

;; Inherit: <Monitor:SetGraphics>
;; `GR` runs it directly from the verb table.
;; Also: SETGR (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetGraphics = $FB40

;; Inherit: <Monitor:GetLineAfterReturn>
;; The Mini-Assembler reads its lines with it.
;; Also: GETLNZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
GetLineAfterReturn = $FD67

;; Inherit: <Monitor:GetLine>
.scope GetLine

;; Inherit: <Monitor:GetLine::NextCharacter>
;; Integer BASIC enters the Monitor's line input here, after the prompt, so it can print its own prompt first.
;; Also: NXTCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85)
NextCharacter = $FD75

.endscope


;; Inherit: <Monitor:CharacterOut>
;; Also: COUT (A2RM78, A2RM79, IIEROM82, IIETRM85)
CharacterOut = $FDED

;; Inherit: <Monitor:Commands>
.scope Commands

;; Inherit: <Monitor:Commands::ExamineNextOrBlank>
;; The Mini-Assembler passes a $ line's Return here.
;; Also: BL1 (A2RM78, A2RM79, IIEROM82, IIETRM85)
ExamineNextOrBlank = $FE00

.endscope


;; Inherit: <Monitor:SetInput>
;; IN# calls it.
;; Also: INPORT (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetInput = $FE8B

;; Inherit: <Monitor:SetOutput>
;; PR# calls it.
;; Also: OUTPORT (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetOutput = $FE95

;; Inherit: <Monitor:WriteCassette>
;; Also: WRITE (A2RM78, A2RM79, IIEROM82, IIETRM85)
WriteCassette = $FECD

;; <WriteCassette> entered after its first instruction, which loads the length of the header tone, so the caller's A
;; sets the length instead.
;;
;; `SAVE` writes the program with a shorter tone ($1A) than its first record, the program's length.
;; Also: WRITE0 (UNKN)
WriteCassetteWithHeader = $FECF

;; Inherit: <Monitor:ReadCassette>
;; Also: READ (A2RM78, A2RM79, IIEROM82, IIETRM85)
ReadCassette = $FEFD

;; Inherit: <Monitor:Beep>
;; Also: BELL (A2RM78, A2RM79, IIEROM82, IIETRM85)
Beep = $FF3A

;; Inherit: <Monitor:RestoreRegisters>
;; Also: RESTORE (A2RM78, A2RM79, IIEROM82, IIETRM85)
RestoreRegisters = $FF3F

;; Inherit: <Monitor:SaveRegisters>
;; Also: SAVE (A2RM78, A2RM79, IIEROM82, IIETRM85)
SaveRegisters = $FF4A

;; Inherit: <Monitor:ReadHexNumber>
;; Also: GETNUM (A2RM78, A2RM79, IIEROM82, IIETRM85)
ReadHexNumber = $FFA7

.scope Commands continued

;; Inherit: <Monitor:Commands::RunCommand>
;; Also: TOSUB (A2RM78, A2RM79, IIEROM82, IIETRM85)
RunCommand = $FFBE

;; Inherit: <Monitor:Commands::Keys>
;; Also: CHRTBL (A2RM78, A2RM79, IIEROM82, IIETRM85)
Keys = $FFCC

.endscope

