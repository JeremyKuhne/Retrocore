;; COLECO ADAM SMARTBASIC V1.0 ($0100-$70FF)
;;
;; The Adam's BASIC, by Lazer MicroSystems for Coleco (1983), from its Data Pack: the tape's boot block reads the file
;; BASICPGM, 28 blocks from block 2, to $0100 and jumps to START. Its statements follow Applesoft's, but it is its
;; own interpreter, not a Microsoft BASIC.
;;
;; COMMAND_LOOP reads a line into LINE_BUFFER. TOKENIZE_LINE turns it into tokens in TOKEN_BUFFER, checking each
;; statement with its steps in SYNTAX_TABLE; a line with a number is then stored in the program, which grows down
;; from HIMEM ($D180) with a line index of 4 bytes a line (LINE_INDEX), and any other runs at once.
;; EXECUTE_STATEMENT runs a statement's handler from STATEMENT_HANDLERS, and EVALUATE works out expressions into FAC,
;; in 5-byte floating point. The symbol table starts at LOMEM (PROGRAM_END), with the strings above it; the
;; variables' values and the arrays' elements grow down from just below the line index. While a statement runs, DE
;; points into its tokens, C' counts the bytes left in it, HL' is just past the line's index entry and B' holds
;; flags, among them bit 0 an ONERR handler is set, bit 4 NOBREAK, bit 6 a program is running, bit 7 TRACE.
;; Characters go out through OUTPUT_HOOK and come in through INPUT_HOOK; the screen, the keyboard, the printer and
;; the files go through EOS's jump table.
;;
;; Coleco documented none of SmartBASIC's internals, so the names are the SDK's own, after what each routine does;
;; statements, functions and DOS commands are named after their BASIC names, from SmartBASIC's own tables, and EOS's
;; entries have EOS's source's names (ADAMTRM's). SBM's memory map gives LOMEM (27407) and HIMEM (53632).
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to BASICPGM.

.cpu Z80

;; A statement's entry in STATEMENT_TABLE: its token, its syntax steps (SYNTAX_TABLE) and its name.
.macro STATEMENT token, steps, name
    .byte token
    .word steps
    .byte .strlen(name)
    .if .strlen(name) > 0
        .byte name
    .endif
.endmacro

;; An operator's or a word's entry in OPERATOR_TABLE: its token and its name.
.macro OPERATOR token, name
    .byte token, .strlen(name), name
.endmacro

;; A function's entry in FUNCTION_TABLE: its name, its kind and its handler.
.macro FUNCTION name, kind, handler
    .byte .strlen(name), name, kind
    .word handler
.endmacro

;; A function's kind in FUNCTION_TABLE: a function that returns a number.
NUMERIC_FUNCTION = $88
;; A function's kind in FUNCTION_TABLE: a function that returns a string.
STRING_FUNCTION = $A8

;; A DOS command's entry in DOS_COMMANDS: its name and its handler's offset in DOS_HANDLERS.
.macro DOS_NAME name, offset
    .byte .strlen(name), name, offset
.endmacro


; EOS's entries that SmartBASIC calls, by EOS's source's names.
SOUNDPORT = $FC2F
_END_RD_KBD = $FC4B
_PR_BUFF = $FC63
_PR_CH = $FC66
_START_RD_KBD = $FCA8
_INIT_TAPE_DIR = $FCBD
_OPEN_FILE = $FCC0
_CLOSE_FILE = $FCC3
_RESET_FILE = $FCC6
_MAKE_FILE = $FCC9
_QUERY_FILE = $FCCC
_SET_FILE = $FCCF
_READ_FILE = $FCD2
_WRITE_FILE = $FCD5
_SET_DATE = $FCD8
_RENAME_FILE = $FCDE
_DELETE_FILE = $FCE1
_TRIM_FILE = $FCED
_CHECK_FCB = $FCF0
CYA = $FD0E
PUT_ASCII = $FD17
WRITE_VRAM = $FD1A
READ_VRAM = $FD1D
WRITE_REGISTER = $FD20
READ_REGISTER = $FD23
FILL_VRAM = $FD26
INIT_TABLE = $FD29
CALC_OFFSET = $FD32
PX_TO_PTRN_POS = $FD35
LOAD_ASCII = $FD38
POLLER = $FD3E

DIRECT_DOS_HANDLERS_BASE = DIRECT_DOS_HANDLERS - 14
;; Where SmartBASIC keeps a line typed in, over FUNCTION_TABLE once INITIALIZE has read it: the room, the
;; length, then the text.
LINE_BUFFER = FUNCTION_TABLE
;; Where the tokenizer builds a line's tokens, over INITIALIZE's code once it has run.
TOKEN_BUFFER = $4077

.org $0100
;; The first byte of the program: a JP that the boot block's jump reaches, to COLD_START the first time and to
;; WARM_START once INITIALIZE has changed START_ADDRESS.
START:
    .byte $C3                       ; JP: to COLD_START, and to WARM_START once INITIALIZE has run
START_ADDRESS:
    .word COLD_START
VECTOR_0103:
    .byte $C3                       ; JP into STATEMENT_TABLE: never run
    .word STATEMENT_TABLE + $3F
POWERS_OF_TEN_WORDS:
    .word 10000, 1000, 100, 10, 1
;; Each statement's token, syntax steps and name, for the tokenizer and the lister. Token 1 is LET without the
;; word; ? is another name for PRINT, and & is token $42.
STATEMENT_TABLE:
    STATEMENT $01, STEPS_LET, ""
    STATEMENT $02, STEPS_LINE_NUMBER, "GOSUB"
    STATEMENT $03, STEPS_LINE_NUMBER, "GOTO"
    STATEMENT $04, STEPS_INPUT, "INPUT"
    STATEMENT $05, STEPS_LET, "LET"
    STATEMENT $06, STEPS_NEXT, "NEXT"
    STATEMENT $07, STEPS_PRINT, "PRINT"
    STATEMENT $08, STEPS_VARIABLES, "READ"
    STATEMENT $09, STEPS_REM, "REM"
    STATEMENT $0A, STEPS_FOR, "FOR"
    STATEMENT $0B, STEPS_IF, "IF"
    STATEMENT $0C, STEPS_DATA, "DATA"
    STATEMENT $0D, STEPS_VARIABLES, "DIM"
    STATEMENT $0E, STEPS_ON, "ON"
    STATEMENT $0F, STEPS_ONERR, "ONERR"
    STATEMENT $10, STEPS_NONE, "STOP"
    STATEMENT $11, STEPS_NONE, "RETURN"
    STATEMENT $12, STEPS_NONE, "END"
    STATEMENT $13, STEPS_DEF, "DEF"
    STATEMENT $14, STEPS_NONE, "CLEAR"
    STATEMENT $15, STEPS_NONE, "RESUME"
    STATEMENT $16, STEPS_NONE, "NEW"
    STATEMENT $17, STEPS_NONE, "POP"
    STATEMENT $18, STEPS_RUN, "RUN"
    STATEMENT $19, STEPS_LIST, "LIST"
    STATEMENT $1A, STEPS_NONE, "TRACE"
    STATEMENT $1B, STEPS_NONE, "NOTRACE"
    STATEMENT $1C, STEPS_DEL, "DEL"
    STATEMENT $1D, STEPS_NUMBER, "CALL"
    STATEMENT $1E, STEPS_NONE, "CONT"
    STATEMENT $1F, STEPS_NONE, "CLRERR"
    STATEMENT $20, STEPS_VARIABLE, "GET"
    STATEMENT $21, STEPS_PAIR, "POKE"
    STATEMENT $22, STEPS_NONE, "RESTORE"
    STATEMENT $23, STEPS_NONE, "HOME"
    STATEMENT $24, STEPS_DRAW, "DRAW"
    STATEMENT $25, STEPS_DRAW, "XDRAW"
    STATEMENT $26, STEPS_NONE, "FLASH"
    STATEMENT $27, STEPS_NONE, "INVERSE"
    STATEMENT $28, STEPS_NONE, "NORMAL"
    STATEMENT $29, STEPS_NONE, "TEXT"
    STATEMENT $2A, STEPS_NONE, "GR"
    STATEMENT $2B, STEPS_NONE, "HGR"
    STATEMENT $2C, STEPS_NONE, "HGR2"
    STATEMENT $2D, STEPS_LINE, "HLIN"
    STATEMENT $2E, STEPS_LINE, "VLIN"
    STATEMENT $2F, STEPS_HPLOT, "HPLOT"
    STATEMENT $30, STEPS_PAIR, "PLOT"
    STATEMENT $31, STEPS_NUMBER, "HTAB"
    STATEMENT $32, STEPS_NUMBER, "VTAB"
    STATEMENT $33, STEPS_NONE, "SHLOAD"
    STATEMENT $34, STEPS_VARIABLE, "RECALL"
    STATEMENT $35, STEPS_VARIABLE, "STORE"
    STATEMENT $36, STEPS_WAIT, "WAIT"
    STATEMENT $37, STEPS_ASSIGN, "SPEED"
    STATEMENT $38, STEPS_ASSIGN, "ROT"
    STATEMENT $39, STEPS_ASSIGN, "SCALE"
    STATEMENT $3A, STEPS_ASSIGN, "COLOR"
    STATEMENT $3B, STEPS_ASSIGN, "HCOLOR"
    STATEMENT $3C, STEPS_SLOT, "IN"
    STATEMENT $3D, STEPS_SLOT, "PR"
    STATEMENT $3E, STEPS_MEMORY, "HIMEM"
    STATEMENT $3F, STEPS_MEMORY, "LOMEM"
    STATEMENT $40, STEPS_NONE, "BREAK"
    STATEMENT $41, STEPS_NONE, "NOBREAK"
    STATEMENT $07, STEPS_PRINT, "?"
    STATEMENT $42, STEPS_REM, "&"
;; Each operator's and word's token and name, $A0 to $BA, after the 0 that ends STATEMENT_TABLE.
OPERATOR_TABLE:
    .byte 0                         ; the end of STATEMENT_TABLE
    OPERATOR $A0, "+"
    OPERATOR $A1, "-"
    OPERATOR $A2, "*"
    OPERATOR $A3, "/"
    OPERATOR $A4, "^"
    OPERATOR $A5, "<"
    OPERATOR $A6, ">"
    OPERATOR $A7, "<="
    OPERATOR $A8, ">="
    OPERATOR $A9, "<>"
    OPERATOR $AA, "="
    OPERATOR $AB, "AND"
    OPERATOR $AC, "OR"
    OPERATOR $AD, "NOT"
    OPERATOR $AE, "GOTO"
    OPERATOR $AF, "GOSUB"
    OPERATOR $B0, "STEP"
    OPERATOR $B1, "AT"
    OPERATOR $B2, "THEN"
    OPERATOR $B3, "THEN"
    OPERATOR $B4, "TO"
    OPERATOR $B5, ":"
    OPERATOR $B6, "#"
    OPERATOR $B7, "("
    OPERATOR $B8, ")"
    OPERATOR $B9, ","
    OPERATOR $BA, ";"
    OPERATOR $A7, "=<"
    OPERATOR $A8, "=>"
    OPERATOR $A9, "><"
    .byte 0
;; The tokenizer's steps for each kind of statement: a count, then the routines that check and tokenize each
;; part of the statement in turn.
SYNTAX_TABLE:
STEPS_LET:
    .byte 1
    .word SYNTAX_LET
STEPS_LINE_NUMBER:
    .byte 1
    .word SYNTAX_LINE_NUMBER
STEPS_RUN:
    .byte 1
    .word SYNTAX_RUN
STEPS_DEL:
    .byte 1
    .word SYNTAX_DEL
STEPS_LIST:
    .byte 1
    .word SYNTAX_LIST
STEPS_REM:
    .byte 1
    .word SYNTAX_REM
STEPS_DATA:
    .byte 1
    .word SYNTAX_DATA
STEPS_FOR:
    .byte 4
    .word SYNTAX_FOR_VARIABLE, SYNTAX_TO, SYNTAX_NUMBER, SYNTAX_STEP
STEPS_IF:
    .byte 2
    .word SYNTAX_EXPRESSION, SYNTAX_THEN
STEPS_DEF:
    .byte 1
    .word SYNTAX_DEF
STEPS_NONE:
    .byte 0
STEPS_NEXT:
    .byte 1
    .word SYNTAX_NEXT
STEPS_VARIABLES:
    .byte 1
    .word SYNTAX_VARIABLES
STEPS_INPUT:
    .byte 1
    .word SYNTAX_INPUT
STEPS_ON:
    .byte 2
    .word SYNTAX_NUMBER, SYNTAX_ON
STEPS_ONERR:
    .byte 2
    .word SYNTAX_GOTO, SYNTAX_LINE_NUMBER
STEPS_PRINT:
    .byte 1
    .word SYNTAX_PRINT
STEPS_NUMBER:
    .byte 1
    .word SYNTAX_NUMBER
STEPS_VARIABLE:
    .byte 1
    .word SYNTAX_VARIABLE
STEPS_WAIT:
    .byte 4
    .word SYNTAX_NUMBER, SYNTAX_COMMA, SYNTAX_NUMBER, SYNTAX_OPTIONAL_NUMBER
STEPS_HPLOT:
    .byte 1
    .word SYNTAX_HPLOT
STEPS_PAIR:
    .byte 3
    .word SYNTAX_NUMBER, SYNTAX_COMMA, SYNTAX_NUMBER
STEPS_DRAW:
    .byte 2
    .word SYNTAX_NUMBER, SYNTAX_AT
STEPS_LINE:
    .byte 5
    .word SYNTAX_NUMBER, SYNTAX_COMMA, SYNTAX_NUMBER, SYNTAX_AT_WORD, SYNTAX_NUMBER
STEPS_ASSIGN:
    .byte 2
    .word SYNTAX_EQUAL, SYNTAX_NUMBER
STEPS_SLOT:
    .byte 2
    .word SYNTAX_NUMBER_SIGN, SYNTAX_NUMBER
STEPS_MEMORY:
    .byte 2
    .word SYNTAX_COLON, SYNTAX_NUMBER
;; Text that nothing refers to: a count of 4, then the 8 characters "Hi Cathy".
GREETING:
    .byte $04, "Hi Cathy"
FATAL_ERROR_TEXT:
    .byte 18, "FATAL SYSTEM ERROR"
SIGN_ON_TEXT:
    .byte 28, $0C, "     Coleco SmartBASIC V1.0"
    .byte 32, "(c) 1983, Lazer MicroSystems Inc"
PROMPT_TEXT:
    .byte $01                       ; the length: one character
PROMPT_CHARACTER:
    .byte "]", $00
COLON_TEXT:
    .byte 1, ":"
RETURN_TEXT:
    .byte 1, $0D
ERROR_MESSAGES:
    .byte 16, "NEXT without FOR"
    .byte 6, "Syntax"
    .byte 20, "RETURN without GOSUB"
    .byte 11, "Out of DATA"
    .byte 16, "Illegal Quantity"
    .byte 8, "Overflow"
OUT_OF_MEMORY_TEXT:
    .byte 13, "Out of Memory"
    .byte 14, "Stack Overflow"
    .byte 19, "Undefined Statement"
    .byte 13, "Bad Subscript"
    .byte 19, "Redimensioned Array"
    .byte 14, "Divide by Zero"
TYPE_MISMATCH_TEXT:
    .byte 13, "Type Mismatch"
    .byte 15, "String Too Long"
    .byte 19, "Formula Too Complex"
    .byte 18, "Undefined Function"
    .byte 24, "Incorrect Function Usage"
    .byte 12, "Illegal Mode"
    .byte 0
    .byte 0
    .byte 5, "Break"
    .byte 14, "Can't Continue"
ERROR_CODES:
    .byte 0
    .byte $10, $16, $2A, $35, $45, $4D, $4D, $5A, $6B, $78, $85, $A3, $B0, $BF, $E0
    .byte $10, $95, $FE, $FF, $FF, $D2, $01, $02, $04, $05, $06, $07, $08, $09, $0A, $0B
    .byte $0C, $0D, $0E, $0F, $0D
;; Evaluates a number from 0 to 255 into HL; a string gets Type Mismatch and a number out of range Illegal
;; Quantity.
;; Out: HL = the number, A = 0
GET_BYTE:
    CALL EVALUATE
    OR A
    JP NZ,TYPE_MISMATCH_ERROR
    CALL FAC_TO_INTEGER
    JP C,ILLEGAL_QUANTITY_ERROR
    LD A,H
    OR H
    RET Z
    JP ILLEGAL_QUANTITY_ERROR
GET_LINE_NUMBER_TOKEN:
    CP $8A
    JP C,GET_LINE_NUMBER_SMALL
    JP Z,GET_LINE_NUMBER_BYTE
    EXX
    DEC C
    DEC C
    EXX
    INC DE
    LD A,[DE]
    LD C,A
    INC DE
    LD A,[DE]
    LD B,A
    RET
GET_LINE_NUMBER_SMALL:
    AND $0F
    LD C,A
    LD B,$00
    RET
GET_LINE_NUMBER_BYTE:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    LD C,A
    LD B,$00
    RET
PRINT_NUMBER_FAC:
    PUSH DE
    PUSH HL
    PUSH BC
    CALL FLOAT_TO_STRING
    LD HL,LINE_BUFFER + 1
    CALL PRINT_COUNTED
    POP BC
    POP HL
    POP DE
    RET
FADD_POPPED:
    CALL LOAD_ARG
    JP FADD
FSUB:
    LD A,[ARG_SIGN]
    XOR $80
    LD [ARG_SIGN],A
FADD:
    LD A,[FAC_EXPONENT]
    LD HL,[ARG_SIGN]
    SUB H
    JR C,FADD_SWAP
    LD BC,[ARG]
    LD DE,[ARG + 2]
    LD HL,[FAC_SIGN]
    JP FADD_ALIGN
FADD_SWAP:
    LD BC,[FAC]
    LD DE,[FAC + 2]
    CALL COPY_ARG_TO_FAC
    NEG
FADD_ALIGN:
    CP H
    RET Z
    EX AF,AF'
    LD A,[FAC_SIGN]
    LD [RESULT_SIGN],A
    XOR D
    EX AF,AF'
    LD HL,FAC_SIGN
    SET 7,[HL]
    SET 7,D
    LD L,$00
    LD H,A
    SRL H
    SRL H
    SRL H
    JR Z,FADD_SHIFT_BITS
FADD_SHIFT_BYTES:
    LD L,C
    LD C,B
    LD B,E
    LD E,D
    LD D,$00
    DEC H
    JR NZ,FADD_SHIFT_BYTES
FADD_SHIFT_BITS:
    AND $07
    JR Z,FADD_ALIGNED
FADD_SHIFT_BIT:
    SRL D
    RR E
    RR B
    RR C
    RR L
    DEC A
    JR NZ,FADD_SHIFT_BIT
FADD_ALIGNED:
    EX AF,AF'
    LD A,L
    JP M,FSUB_MANTISSAS
    LD HL,[FAC]
    ADD HL,BC
    LD B,H
    LD C,L
    LD HL,[FAC + 2]
    ADC HL,DE
    JR NC,FADD_ROUND
    RR H
    RR L
    RR B
    RR C
    RRA
FADD_CARRY:
    CALL INCREMENT_EXPONENT
FADD_ROUND:
    RLA
FADD_ROUND_CARRY:
    JR NC,FADD_STORE
    INC C
    JP NZ,FADD_STORE
    INC B
    JP NZ,FADD_STORE
    INC L
    JP NZ,FADD_STORE
    INC H
    CALL Z,INCREMENT_EXPONENT
FADD_STORE:
    LD A,[RESULT_SIGN]
    RL H
    RLA
    RR H
    LD [FAC + 2],HL
    LD [FAC],BC
    RET
FSUB_MANTISSAS:
    NEG
    LD HL,[FAC]
    SBC HL,BC
    LD B,H
    LD C,L
    LD HL,[FAC + 2]
    SBC HL,DE
    LD E,A
    JR NC,NORMALIZE
    LD A,[RESULT_SIGN]
    XOR $80
    LD [RESULT_SIGN],A
    XOR A
    SUB E
    EX DE,HL
    LD HL,$0000
    SBC HL,BC
    LD B,H
    LD C,L
    LD HL,$0000
    SBC HL,DE
    LD E,A
NORMALIZE:
    LD A,[FAC_EXPONENT]
    LD D,A
NORMALIZE_BYTES:
    LD A,H
    OR A
    JR NZ,NORMALIZE_BITS
    LD H,L
    LD L,B
    LD B,C
    LD C,E
    LD E,$00
    LD A,D
    SUB $08
    LD D,A
    JR Z,FAC_ZERO
    JR NC,NORMALIZE_BYTES
FAC_ZERO:
    XOR A
FAC_SET_EXPONENT:
    LD [FAC_EXPONENT],A
    RET
NORMALIZE_BIT:
    DEC D
    JR Z,FAC_ZERO
    SLA E
    RL C
    RL B
    RL L
    RL H
NORMALIZE_BITS:
    JP P,NORMALIZE_BIT
    LD A,D
    LD [FAC_EXPONENT],A
    RL E
    JP FADD_ROUND_CARRY
COPY_ARG_TO_FAC:
    LD HL,[ARG]
    LD [FAC],HL
    LD HL,[ARG + 2]
    LD [FAC + 2],HL
    LD HL,[ARG_SIGN]
    LD [FAC_SIGN],HL
    RET
UNPACK_SIGNS:
    LD DE,[FAC_SIGN]
    LD HL,[ARG_SIGN]
    LD A,L
    XOR E
    LD [RESULT_SIGN],A
    SET 7,E
    SET 7,L
    LD [ARG_SIGN],HL
    LD [FAC_SIGN],DE
    RET
INCREMENT_EXPONENT:
    EX DE,HL
    LD HL,FAC_EXPONENT
    INC [HL]
    JP Z,OVERFLOW_ERROR
    EX DE,HL
    RET
FMUL_POPPED:
    CALL LOAD_ARG
FMUL:
    CALL UNPACK_SIGNS
    LD A,D
    OR A
    RET Z
    LD A,H
    OR A
    JR Z,FAC_SET_EXPONENT
    ADD A,D
    JR NC,FMUL_SMALL
    SUB $81
    JP M,FMUL_EXPONENT
    CP $7F
    JR Z,FMUL_EXPONENT
    JP OVERFLOW_ERROR
FMUL_SMALL:
    SUB $81
    JR C,FAC_ZERO
FMUL_EXPONENT:
    LD [FAC_EXPONENT],A
    LD BC,$0000
    LD D,B
    LD E,C
    LD A,[FAC]
    CALL FMUL_BYTE
    LD A,[FAC + 1]
    CALL FMUL_BYTE
    LD A,[FAC + 2]
    CALL FMUL_BYTE
    LD A,[FAC_SIGN]
    CALL FMUL_BYTE
    EX AF,AF'
    EX DE,HL
    BIT 7,H
    JP NZ,FADD_CARRY
    RLA
    RL C
    RL B
    RL L
    RL H
    JP FADD_ROUND
FMUL_BYTE:
    OR A
    JR Z,FMUL_ZERO_BYTE
    SCF
    RRA
FMUL_BIT:
    JR NC,FMUL_SHIFT
    EX AF,AF'
    LD HL,[ARG]
    ADD HL,BC
    LD B,H
    LD C,L
    LD HL,[ARG + 2]
    ADC HL,DE
    EX DE,HL
    RR D
    JP FMUL_SHIFT_REST
FMUL_SHIFT:
    EX AF,AF'
    SRL D
FMUL_SHIFT_REST:
    RR E
    RR B
    RR C
    RRA
    EX AF,AF'
    SRL A
    JR NZ,FMUL_BIT
    RET
FMUL_ZERO_BYTE:
    EX AF,AF'
    LD A,C
    EX AF,AF'
    LD C,B
    LD B,E
    LD E,D
    LD D,$00
    RET
FDIV:
    CALL UNPACK_SIGNS
    LD A,H
    OR A
    JP Z,DIVIDE_BY_ZERO_ERROR
    LD A,D
    OR A
    JP Z,FAC_SET_EXPONENT
    SUB H
    JP NC,FDIV_LARGE
    ADD A,$80
    JP P,FDIV_EXPONENT
    CP $80
    JR Z,FDIV_EXPONENT
    JP FAC_ZERO
FDIV_LARGE:
    ADD A,$80
    JP P,OVERFLOW_ERROR
FDIV_EXPONENT:
    LD [FAC_EXPONENT],A
    LD HL,$0000
    LD [QUOTIENT],HL
    LD [DIVIDE_WORK],HL
    LD [DIVISOR],HL
    LD [ARG_GUARD],HL
    LD [DIVIDEND],HL
    LD [FAC_GUARD],HL
    LD D,$20
FDIV_SUBTRACT:
    LD HL,DIVISOR
    LD BC,DIVIDEND
    LD A,[BC]
    SUB [HL]
    LD [BC],A
    INC BC
    INC HL
    LD A,[BC]
    SBC A,[HL]
    LD [BC],A
    INC BC
    INC HL
    LD A,[BC]
    SBC A,[HL]
    LD [BC],A
    INC BC
    INC HL
    LD A,[BC]
    SBC A,[HL]
    LD [BC],A
    INC BC
    INC HL
    LD A,[BC]
    SBC A,[HL]
    LD [BC],A
    INC BC
    INC HL
    LD A,[BC]
    SBC A,[HL]
    LD [BC],A
    INC BC
    INC HL
    LD A,[BC]
    SBC A,[HL]
    LD [BC],A
    INC BC
    INC HL
    LD A,[BC]
    SBC A,[HL]
    LD [BC],A
    JP C,FDIV_RESTORE
    SCF
FDIV_SHIFT:
    LD HL,QUOTIENT
    RL [HL]
    INC HL
    RL [HL]
    INC HL
    RL [HL]
    INC HL
    RL [HL]
    LD HL,ARG_SIGN
    SRL [HL]
    DEC HL
    RR [HL]
    DEC HL
    RR [HL]
    DEC HL
    RR [HL]
    DEC HL
    RR [HL]
    DEC HL
    RR [HL]
    DEC HL
    RR [HL]
    DEC HL
    RR [HL]
    DEC D
    JP NZ,FDIV_SUBTRACT
    LD A,[DIVIDE_WORK + 1]
    OR A
    JP M,FDIV_NORMALIZED
    LD HL,[QUOTIENT]
    ADD HL,HL
    LD [FAC],HL
    LD HL,[DIVIDE_WORK]
    ADC HL,HL
    LD [FAC + 2],HL
FDIV_SIGN:
    LD A,[RESULT_SIGN]
    OR A
    RET M
    LD A,[FAC_SIGN]
    AND $7F
    LD [FAC_SIGN],A
    RET
FDIV_NORMALIZED:
    LD A,[FAC_EXPONENT]
    INC A
    LD [FAC_EXPONENT],A
    LD HL,[QUOTIENT]
    LD [FAC],HL
    LD HL,[DIVIDE_WORK]
    LD [FAC + 2],HL
    JP FDIV_SIGN
FDIV_RESTORE:
    LD HL,DIVISOR
    LD BC,DIVIDEND
    LD A,[BC]
    ADD A,[HL]
    LD [BC],A
    INC HL
    INC BC
    LD A,[BC]
    ADC A,[HL]
    LD [BC],A
    INC HL
    INC BC
    LD A,[BC]
    ADC A,[HL]
    LD [BC],A
    INC HL
    INC BC
    LD A,[BC]
    ADC A,[HL]
    LD [BC],A
    INC HL
    INC BC
    LD A,[BC]
    ADC A,[HL]
    LD [BC],A
    INC HL
    INC BC
    LD A,[BC]
    ADC A,[HL]
    LD [BC],A
    INC HL
    INC BC
    LD A,[BC]
    ADC A,[HL]
    LD [BC],A
    INC HL
    INC BC
    LD A,[BC]
    ADC A,[HL]
    LD [BC],A
    OR A
    JP FDIV_SHIFT
;; The ABS function.
FN_ABS:
    JP NZ,TYPE_MISMATCH_ERROR
    LD HL,FAC_SIGN
    RES 7,[HL]
    RET
;; The SGN function.
FN_SGN:
    JP NZ,TYPE_MISMATCH_ERROR
    LD A,[FAC_EXPONENT]
    OR A
    RET Z
    LD A,[FAC_SIGN]
    OR A
    LD HL,$0000
    LD [FAC],HL
    LD [FAC + 2],HL
    LD A,$81
    LD [FAC_EXPONENT],A
    RET P
NEGATE:
    LD HL,ARG_SIGN
    JP C,NEGATE_SIGN
NEGATE_FAC:
    LD HL,FAC_SIGN
NEGATE_SIGN:
    LD A,$80
    XOR [HL]
    LD [HL],A
    RET
LOGICAL_NOT:
    LD HL,ARG_EXPONENT
    JP C,LOGICAL_NOT_TEST
    LD HL,FAC_EXPONENT
LOGICAL_NOT_TEST:
    LD A,[HL]
    OR A
    JP NZ,LOGICAL_NOT_FALSE
    LD [HL],$81
    DEC HL
    LD [HL],A
    DEC HL
    LD [HL],A
    DEC HL
    LD [HL],A
    DEC HL
    LD [HL],A
    RET
LOGICAL_NOT_FALSE:
    XOR A
    LD [HL],A
    RET
FAC_TO_INTEGER:
    LD A,[FAC_EXPONENT]
    CP $81
    JP C,FAC_TO_INTEGER_ZERO
    SUB $90
    JP NC,FAC_TO_INTEGER_TOO_BIG
    NEG
    EX AF,AF'
    LD HL,[FAC + 2]
    BIT 7,H
    SET 7,H
    EX AF,AF'
FAC_TO_INTEGER_SHIFT:
    SRL H
    RR L
    DEC A
    JP NZ,FAC_TO_INTEGER_SHIFT
    EX AF,AF'
    JP NZ,FAC_TO_INTEGER_NEGATIVE
    OR A
    RET
FAC_TO_INTEGER_NEGATIVE:
    XOR A
    SUB L
    LD L,A
    LD A,$00
    SBC A,H
    LD H,A
    OR A
    RET
FAC_TO_INTEGER_ZERO:
    LD HL,$0000
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
FAC_TO_INTEGER_TOO_BIG:
    SCF
    RET
INTEGER_TO_FLOAT:
    PUSH DE
    EX DE,HL
    LD HL,ARG_EXPONENT
    JP C,INTEGER_TO_FLOAT_TEST
    LD HL,FAC_EXPONENT
INTEGER_TO_FLOAT_TEST:
    LD A,D
    OR E
    JP Z,INTEGER_TO_FLOAT_ZERO
    AND D
    JP Z,INTEGER_TO_FLOAT_BYTE
    JP P,INTEGER_TO_FLOAT_WORD
    EX AF,AF'
    LD A,E
    NEG
    LD E,A
    LD A,D
    CPL
    CCF
    ADC A,$00
    LD D,A
    JP Z,INTEGER_TO_FLOAT_LOW
    .byte $3E                       ; LD A,: skips the byte below
INTEGER_TO_FLOAT_WORD:
    EX AF,AF'
    LD A,$90
INTEGER_TO_FLOAT_SHIFT:
    DEC A
    SLA E
    RL D
    JP P,INTEGER_TO_FLOAT_SHIFT
INTEGER_TO_FLOAT_STORE:
    LD [HL],A
    DEC HL
    EX AF,AF'
    JP M,INTEGER_TO_FLOAT_POSITIVE
    RES 7,D
INTEGER_TO_FLOAT_POSITIVE:
    LD [HL],D
    DEC HL
    LD [HL],E
    DEC HL
    XOR A
    LD [HL],A
    DEC HL
INTEGER_TO_FLOAT_ZERO:
    LD [HL],A
    POP DE
    RET
INTEGER_TO_FLOAT_BYTE:
    EX AF,AF'
INTEGER_TO_FLOAT_LOW:
    LD D,E
    LD E,$00
    LD A,D
    OR A
    LD A,$88
    JP P,INTEGER_TO_FLOAT_SHIFT
    JP INTEGER_TO_FLOAT_STORE
FCOMP:
    PUSH DE
    PUSH HL
    LD DE,[FAC_SIGN]
    LD HL,[ARG_SIGN]
    LD A,D
    OR A
    JP Z,FCOMP_FAC_ZERO
    LD A,H
    OR A
    JP Z,FCOMP_SIGNS
    LD A,L
    XOR E
    JP M,FCOMP_SIGNS
    LD A,D
    CP H
    JP NZ,FCOMP_ORDER
    LD A,E
    CP L
    JP NZ,FCOMP_ORDER
    LD DE,FAC + 2
    LD HL,ARG + 2
    LD A,[DE]
    CP [HL]
    JP NZ,FCOMP_ORDER
    DEC DE
    DEC HL
    LD A,[DE]
    CP [HL]
    JP NZ,FCOMP_ORDER
    DEC DE
    DEC HL
    LD A,[DE]
    CP [HL]
    JP Z,FCOMP_DONE
FCOMP_ORDER:
    POP HL
    POP DE
    LD A,[FAC_SIGN]
    RLA
    ADC A,$00
    RRA
    RET NZ
    INC A
    RET
FCOMP_FAC_ZERO:
    OR H
    JP Z,FCOMP_DONE
    LD A,L
    OR A
    JP M,FCOMP_DONE
    SET 7,E
FCOMP_SIGNS:
    SCF
    RL E
FCOMP_DONE:
    POP HL
    POP DE
    RET
STRING_TO_FLOAT:
    EXX
    PUSH BC
    PUSH DE
    PUSH HL
    XOR A
    LD [RESULT_SIGN],A
    LD B,A
    LD C,A
    LD D,A
    LD E,A
    EXX
    LD L,A
    LD C,A
    LD B,$01
    EX AF,AF'
    LD A,[DE]
    CP $2B
    JR Z,STRING_TO_FLOAT_NEXT
    SUB $2D
    JR NZ,STRING_TO_FLOAT_CHARACTER
    DEC A
    LD [RESULT_SIGN],A
STRING_TO_FLOAT_NEXT:
    INC DE
STRING_TO_FLOAT_CHARACTER:
    LD A,[DE]
    CP $45
    JR Z,STRING_TO_FLOAT_EXPONENT
    CP $65
    JR Z,STRING_TO_FLOAT_EXPONENT
    CP $2E
    JR NZ,STRING_TO_FLOAT_DIGIT
    DEC C
    DEC B
    JR Z,STRING_TO_FLOAT_NEXT
    JP STRING_TO_FLOAT_DONE
STRING_TO_FLOAT_DIGIT:
    SUB $30
    CP $0A
    JP NC,STRING_TO_FLOAT_DONE
    EX AF,AF'
    ADD A,C
    EX AF,AF'
    LD H,A
    LD A,L
    AND $F0
    JR NZ,STRING_TO_FLOAT_NEXT
    EXX
    CALL DOUBLE_MANTISSA
    PUSH DE
    PUSH BC
    EXX
    LD A,L
    ADC A,A
    LD L,A
    EXX
    CALL DOUBLE_MANTISSA
    EXX
    ADC A,A
    EXX
    CALL DOUBLE_MANTISSA
    EXX
    ADC A,A
    EXX
    POP HL
    ADD HL,BC
    LD B,H
    LD C,L
    POP HL
    ADC HL,DE
    EX DE,HL
    EXX
    ADC A,L
    LD L,A
    LD A,H
    EXX
    ADD A,C
    LD C,A
    JR NC,STRING_TO_FLOAT_ADDED
    XOR A
    INC B
    JR NZ,STRING_TO_FLOAT_ADDED
    INC E
    JR NZ,STRING_TO_FLOAT_ADDED
    INC D
    JR NZ,STRING_TO_FLOAT_ADDED
    SCF
STRING_TO_FLOAT_ADDED:
    EXX
    LD A,L
    ADC A,$00
    LD L,A
    AND $F0
    JR Z,STRING_TO_FLOAT_NEXT
    INC C
    JP STRING_TO_FLOAT_NEXT
DOUBLE_MANTISSA:
    LD H,B
    LD L,C
    ADD HL,HL
    LD B,H
    LD C,L
    LD H,D
    LD L,E
    ADC HL,HL
    EX DE,HL
    RET
STRING_TO_FLOAT_EXPONENT:
    XOR A
    LD B,A
    LD C,A
    INC DE
    LD A,[DE]
    CP $2B
    JR Z,STRING_TO_FLOAT_EXPONENT_NEXT
    CP $2D
    JR NZ,STRING_TO_FLOAT_EXPONENT_DIGIT
    DEC C
STRING_TO_FLOAT_EXPONENT_NEXT:
    INC DE
    LD A,[DE]
STRING_TO_FLOAT_EXPONENT_DIGIT:
    SUB $30
    CP $0A
    JR NC,STRING_TO_FLOAT_EXPONENT_DONE
    LD H,A
    LD A,B
    CP $0C
    JR NC,STRING_TO_FLOAT_EXPONENT_BIG
    RLCA
    LD B,A
    RLCA
    RLCA
    ADD A,B
    ADD A,H
    LD B,A
    JP STRING_TO_FLOAT_EXPONENT_NEXT
STRING_TO_FLOAT_EXPONENT_DONE:
    INC C
    JR NZ,STRING_TO_FLOAT_SCALE
    LD A,B
    NEG
    LD B,A
STRING_TO_FLOAT_SCALE:
    EX AF,AF'
    ADD A,B
    JP PE,STRING_TO_FLOAT_SCALE_OVERFLOW
    EX AF,AF'
STRING_TO_FLOAT_DONE:
    LD H,L
    EXX
    PUSH BC
    PUSH DE
    EXX
    POP BC
    LD L,B
    LD B,C
    LD [FAC],DE
    POP DE
    LD C,D
    LD D,$A8
    LD [FAC + 2],HL
    CALL RESTORE_ALTERNATES
    LD HL,[FAC]
    PUSH HL
    LD HL,[FAC + 2]
    CALL NORMALIZE_BYTES
    EX AF,AF'
    ADD A,$26
    CP $4D
    JR NC,STRING_TO_FLOAT_TINY
STRING_TO_FLOAT_POWER:
    LD B,$00
    LD C,A
    LD HL,POWERS_OF_TEN
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    CALL FMUL_POPPED
    POP DE
    OR A
    RET
RESTORE_ALTERNATES:
    POP HL
    EXX
    POP HL
    POP DE
    POP BC
    EXX
    JP [HL]
STRING_TO_FLOAT_EXPONENT_BIG:
    CALL RESTORE_ALTERNATES
    INC C
    JP Z,FAC_ZERO
STRING_TO_FLOAT_OVERFLOW:
    SCF
    RET
STRING_TO_FLOAT_SCALE_OVERFLOW:
    CALL RESTORE_ALTERNATES
    JP P,FAC_ZERO
    JR STRING_TO_FLOAT_OVERFLOW
STRING_TO_FLOAT_TINY:
    CP $F5
    JR C,STRING_TO_FLOAT_RANGE
    ADD A,$0B
    PUSH AF
    LD HL,POWERS_OF_TEN + 27 * 5
    CALL FMUL_POPPED
    POP AF
    JP STRING_TO_FLOAT_POWER
STRING_TO_FLOAT_RANGE:
    POP DE
    SUB $26
    JP M,FAC_ZERO
    JR STRING_TO_FLOAT_OVERFLOW
POWERS_OF_TEN:
    .byte $ED, $DC, $C7, $59, $02, $14, $EA, $1C, $08, $06, $99, $24, $24, $2A, $09, $C0
    .byte $2D, $AD, $54, $0C, $98, $3C, $EC, $04, $10, $BE, $4B, $27, $26, $13, $AD, $1E
    .byte $B1, $4F, $16, $2C, $B3, $CE, $01, $1A, $F7, $5F, $42, $22, $1D, $F5, $F7, $D2
    .byte $4A, $20, $F3, $B5, $87, $7D, $23, $B8, $D1, $74, $1E, $27, $25, $06, $12, $46
    .byte $2A, $AF, $87, $96, $77, $2D, $CD, $14, $BE, $1A, $31, $01, $9A, $6D, $41, $34
    .byte $81, $00, $C9, $71, $37, $50, $A0, $1D, $17, $3B, $65, $08, $E5, $3C, $3E, $7E
    .byte $4A, $1E, $6C, $41, $8F, $EE, $92, $13, $45, $32, $AA, $77, $38, $48, $BF, $94
    .byte $95, $66, $4B, $F7, $7C, $1D, $10, $4F, $35, $DC, $24, $34, $52, $42, $13, $2E
    .byte $61, $55, $09, $CC, $BC, $0C, $59, $0C, $FF, $EB, $2F, $5C, $CF, $FE, $E6, $5B
    .byte $5F, $41, $5F, $70, $09, $63, $12, $77, $CC, $2B, $66, $D6, $94, $BF, $56, $69
    .byte $06, $BD, $37, $06, $6D, $47, $AC, $C5, $27, $70, $59, $17, $B7, $51, $73, $98
    .byte $6E, $12, $03, $77, $3D, $0A, $D7, $23, $7A
FLOAT_TENTH:
    .byte $CD, $CC, $CC, $4C, $7D
FLOAT_ONE:
    .byte $00, $00, $00, $00, $81
FLOAT_TEN:
    .byte $00, $00, $00, $20, $84, $00, $00, $00, $48, $87, $00, $00, $00, $7A, $8A, $00
    .byte $00, $40, $1C, $8E, $00, $00, $50, $43, $91, $00, $00, $24, $74, $94, $00, $80
    .byte $96, $18, $98, $00, $20, $BC, $3E, $9B, $00, $28, $6B, $6E, $9E, $00, $F9, $02
    .byte $15, $A2, $40, $B7, $43, $3A, $A5, $10, $A5, $D4, $68, $A8, $2A, $E7, $84, $11
    .byte $AC, $F5, $20, $E6, $35, $AF, $32, $A9, $5F, $63, $B2, $BF, $C9, $1B, $0E, $B6
    .byte $2F, $BC, $A2, $31, $B9, $3A, $6B, $0B, $5E, $BC, $05, $23, $C7, $0A, $C0, $C6
    .byte $EB, $78, $2D, $C3, $B7, $26, $D7, $58, $C6, $32, $78, $86, $07, $CA, $3F, $16
    .byte $68, $29, $CD, $CF, $1B, $C2, $53, $D0, $61, $51, $59, $04, $D4, $BA, $A5, $6F
    .byte $25, $D7, $28, $8F, $CB, $4E, $DA, $79, $39, $3F, $01, $DE, $D7, $07, $8F, $21
    .byte $E1, $CD, $C9, $F2, $49, $E4, $40, $7C, $6F, $7C, $E7, $A8, $AD, $C5, $1D, $EB
    .byte $12, $19, $37, $45, $EE, $57, $DF, $84, $76, $F1, $96, $0B, $13, $1A, $F5, $7C
    .byte $CE, $97, $40, $F8, $1B, $C2, $BD, $70, $FB, $51, $99, $76, $16, $FF
FLOAT_TO_STRING:
    LD HL,LINE_BUFFER + 2
    LD A,[FAC_EXPONENT]
    OR A
    JR NZ,FLOAT_TO_STRING_SIGN
    LD [HL],$30
    DEC HL
    LD [HL],$01
    RET
FLOAT_TO_STRING_SIGN:
    LD A,[FAC_SIGN]
    OR A
    JP P,FLOAT_TO_STRING_POSITIVE
    LD [HL],$2D
    INC HL
    AND $7F
    LD [FAC_SIGN],A
FLOAT_TO_STRING_POSITIVE:
    PUSH HL
    LD E,$26
FLOAT_TO_STRING_SCALE:
    LD A,[FAC_EXPONENT]
    SUB $03
    INC A
    JR NC,FLOAT_TO_STRING_FIND_POWER
    LD HL,FLOAT_TEN
    CALL FMUL_POPPED
    LD E,$25
    JR FLOAT_TO_STRING_SCALE
FLOAT_TO_STRING_FIND_POWER:
    LD D,A
    LD BC,$0005
    LD HL,POWERS_OF_TEN + 4
FLOAT_TO_STRING_POWER_LOOP:
    ADD HL,BC
    DEC E
    LD A,[HL]
    ADD A,D
    JR NC,FLOAT_TO_STRING_POWER_LOOP
    LD A,E
    LD [DECIMAL_EXPONENT],A
    LD DE,ARG_EXPONENT
    LDDR
    CALL FMUL
    CALL ROUND_DIGITS
    LD A,[DIGIT_COUNT]
    LD E,A
    SLA A
    SLA A
    ADD A,E
    LD E,A
    LD D,$00
    LD HL,FLOAT_TEN
    SBC HL,DE
    CALL LOAD_ARG
    DEC DE
    EX DE,HL
    DEC [HL]
    CALL FADD
    CALL ROUND_DIGITS
    LD A,[FAC_EXPONENT]
    LD BC,[FAC]
    LD DE,[FAC + 2]
    SET 7,D
    SUB $84
    JR Z,FLOAT_TO_STRING_DIGITS
FLOAT_TO_STRING_SHIFT:
    SRL D
    RR E
    RR B
    RR C
    INC A
    JR NZ,FLOAT_TO_STRING_SHIFT
FLOAT_TO_STRING_DIGITS:
    LD A,[DIGIT_COUNT]
FLOAT_TO_STRING_DIGIT:
    POP HL
    PUSH AF
    LD A,D
    RRA
    RRA
    RRA
    RRA
    AND $0F
    ADD A,$30
    LD [HL],A
    INC HL
    LD A,D
    AND $0F
    LD D,A
    POP AF
    DEC A
    JR Z,FLOAT_TO_STRING_TRIM
    PUSH HL
    LD H,B
    LD L,C
    ADD HL,HL
    LD B,H
    LD C,L
    EX DE,HL
    ADC HL,HL
    PUSH HL
    EX DE,HL
    ADD HL,HL
    EX DE,HL
    ADC HL,HL
    EX DE,HL
    ADD HL,HL
    EX DE,HL
    ADC HL,HL
    EX DE,HL
    ADD HL,BC
    LD B,H
    LD C,L
    POP HL
    ADC HL,DE
    EX DE,HL
    JP FLOAT_TO_STRING_DIGIT
FLOAT_TO_STRING_TRIM:
    PUSH AF
    LD A,[DIGIT_COUNT]
    LD B,A
FLOAT_TO_STRING_TRIM_ZERO:
    DEC HL
    LD A,[HL]
    CP $30
    JR NZ,FLOAT_TO_STRING_STACK
    DJNZ FLOAT_TO_STRING_TRIM_ZERO
FLOAT_TO_STRING_STACK_DIGIT:
    DEC HL
    LD A,[HL]
FLOAT_TO_STRING_STACK:
    PUSH AF
    DJNZ FLOAT_TO_STRING_STACK_DIGIT
    LD A,[DECIMAL_EXPONENT]
    LD C,$00
    ADD A,$02
    CP $0B
    JR C,FLOAT_TO_STRING_POINT
    INC C
    LD A,$02
FLOAT_TO_STRING_POINT:
    SUB $02
    JP P,FLOAT_TO_STRING_WHOLE
    LD [HL],$2E
    NEG
    LD B,A
    JR FLOAT_TO_STRING_LEADING_ZEROS
FLOAT_TO_STRING_LEADING_ZERO:
    INC HL
    LD [HL],$30
FLOAT_TO_STRING_LEADING_ZEROS:
    DJNZ FLOAT_TO_STRING_LEADING_ZERO
FLOAT_TO_STRING_FRACTION:
    POP AF
FLOAT_TO_STRING_PUT_DIGIT:
    INC HL
    LD [HL],A
    JR NZ,FLOAT_TO_STRING_FRACTION
    JP FLOAT_TO_STRING_EXPONENT
FLOAT_TO_STRING_WHOLE:
    LD B,A
    INC B
FLOAT_TO_STRING_WHOLE_DIGIT:
    POP AF
    JR Z,FLOAT_TO_STRING_TRAILING_ZERO
    LD [HL],A
    INC HL
    DJNZ FLOAT_TO_STRING_WHOLE_DIGIT
    LD [HL],$2E
    POP AF
    JR NZ,FLOAT_TO_STRING_PUT_DIGIT
    JP FLOAT_TO_STRING_EXPONENT
FLOAT_TO_STRING_TRAILING_ZERO:
    LD [HL],$30
    INC HL
    DJNZ FLOAT_TO_STRING_TRAILING_ZERO
FLOAT_TO_STRING_EXPONENT:
    DEC C
    JR NZ,FLOAT_TO_STRING_LENGTH
    LD [HL],$45
    INC HL
    LD A,[DECIMAL_EXPONENT]
    OR A
    LD B,$2B
    JP P,FLOAT_TO_STRING_EXPONENT_SIGN
    LD B,$2D
    NEG
FLOAT_TO_STRING_EXPONENT_SIGN:
    LD [HL],B
    INC HL
    LD B,$2F
FLOAT_TO_STRING_TENS:
    INC B
    SUB $0A
    JP P,FLOAT_TO_STRING_TENS
    LD [HL],B
    INC HL
    LD B,$3A
FLOAT_TO_STRING_UNITS:
    DEC B
    INC A
    JP M,FLOAT_TO_STRING_UNITS
    LD [HL],B
    INC HL
FLOAT_TO_STRING_LENGTH:
    DEC HL
    LD DE,LINE_BUFFER + 1
    OR A
    SBC HL,DE
    LD A,L
    LD [DE],A
    RET
ROUND_DIGITS:
    LD A,[FAC_EXPONENT]
    CP $84
    RET C
    JR NZ,ROUND_DIGITS_DIVIDE
    LD A,[FAC_SIGN]
    CP $20
    RET C
ROUND_DIGITS_DIVIDE:
    LD HL,DECIMAL_EXPONENT
    INC [HL]
    LD HL,FLOAT_TENTH
    JP FMUL_POPPED
;; The LOG function.
FN_LOG:
    JP NZ,TYPE_MISMATCH_ERROR
NATURAL_LOG:
    LD HL,[FAC_SIGN]
    LD A,H
    OR A
    JP Z,ILLEGAL_QUANTITY_ERROR
    BIT 7,L
    JP NZ,ILLEGAL_QUANTITY_ERROR
    PUSH AF
    LD A,$80
    LD [FAC_EXPONENT],A
    LD HL,SQR_HALF
    CALL FADD_POPPED
    CALL PUSH_FAC
    LD HL,MINUS_SQR_2
    CALL FADD_POPPED
    CALL POP_ARG
    CALL FDIV
    LD HL,LOG_COEFFICIENTS
    CALL ODD_POLYNOMIAL
    LD HL,MINUS_HALF
    CALL FADD_POPPED
    POP AF
    SUB $80
    LD L,A
    SBC A,A
    LD H,A
    SCF
    CALL INTEGER_TO_FLOAT
    CALL FADD
    LD HL,LN_2
    JP FMUL_POPPED
;; The SQR function.
FN_SQR:
    JP NZ,TYPE_MISMATCH_ERROR
    LD A,[FAC_EXPONENT]
    OR A
    RET Z
    CALL NATURAL_LOG
    LD HL,FAC_EXPONENT
    DEC [HL]
    JP EXPONENTIAL
POWER:
    LD A,[ARG_EXPONENT]
    OR A
    JP Z,LOAD_FAC_ONE
    LD A,[FAC_EXPONENT]
    OR A
    RET Z
    LD DE,POWER_SIGN
    CALL MAKE_POSITIVE_THEN
    LD HL,ARG_SIGN
    BIT 7,[HL]
    JR Z,POWER_BASE
    RES 7,[HL]
    LD HL,RECIPROCAL
    PUSH HL
POWER_BASE:
    CALL PUSH_FAC
    CALL COPY_ARG_TO_FAC
    CALL INTEGER_PART
    AND $01
    LD [POWER_FLAGS],A
    CALL FCOMP
    JR Z,POWER_WHOLE
    LD A,$FF
    LD [POWER_FLAGS],A
    JP POWER_BY_LOG
POWER_WHOLE:
    CALL FAC_TO_SMALL_INTEGER
    JR C,POWER_BY_LOG
    CP $1A
    JR NC,POWER_BY_LOG
    CALL POP_FAC
    CALL COPY_FAC_TO_ARG
    PUSH AF
    JP POWER_NEXT
POWER_MULTIPLY:
    PUSH BC
    LD HL,ARG_SIGN
    RES 7,[HL]
    CALL FMUL
POWER_NEXT:
    POP BC
    DJNZ POWER_MULTIPLY
    RET
POWER_BY_LOG:
    CALL POP_FAC
    CALL PUSH_ARG
    CALL NATURAL_LOG
    CALL POP_ARG
    CALL FMUL
    JP EXPONENTIAL
POWER_SIGN:
    LD A,[POWER_FLAGS]
    SRA A
    JP M,ILLEGAL_QUANTITY_ERROR
    RET NC
    JP NEGATE_FAC
;; The EXP function.
FN_EXP:
    JP NZ,TYPE_MISMATCH_ERROR
EXPONENTIAL:
    LD HL,LOG2_E
    CALL FMUL_POPPED
    CALL COPY_FAC_TO_ARG
    CALL FAC_TO_SMALL_INTEGER
    JR C,EXPONENTIAL_RANGE
    OR A
    JP P,EXPONENTIAL_FRACTION
    NEG
    LD HL,RECIPROCAL
    PUSH HL
    LD HL,ARG_SIGN
    RES 7,[HL]
EXPONENTIAL_FRACTION:
    PUSH AF
    NEG
    LD L,A
    SBC A,A
    LD H,A
    XOR A
    CALL INTEGER_TO_FLOAT
    CALL FADD
    LD HL,EXP_COEFFICIENTS
    CALL POLYNOMIAL
    LD A,[FAC_EXPONENT]
    POP BC
    ADD A,B
    JP NC,FAC_SET_EXPONENT
    POP HL
    LD DE,RECIPROCAL
    PUSH HL
    OR A
    SBC HL,DE
    POP HL
    JP NZ,OVERFLOW_ERROR
    JP FAC_ZERO
EXPONENTIAL_RANGE:
    LD A,[ARG_SIGN]
    OR A
    JP M,FAC_ZERO
    JP ILLEGAL_QUANTITY_ERROR
RECIPROCAL:
    CALL COPY_FAC_TO_ARG
    LD HL,FLOAT_ONE
    CALL LOAD_FAC
    JP FDIV
;; The TAN function.
FN_TAN:
    JP NZ,TYPE_MISMATCH_ERROR
    LD A,[FAC_SIGN]
    RLA
    LD A,$80
    RRA
    CALL SINE
    CALL PUSH_FAC
    LD BC,[ANGLE]
    LD DE,[SINE_SAVE]
    XOR A
    CALL SINE_QUADRANT
    CALL POP_ARG
    JP FDIV
;; The COS function.
FN_COS:
    JP NZ,TYPE_MISMATCH_ERROR
    LD A,$40
    JP SINE
;; The SIN function.
FN_SIN:
    JP NZ,TYPE_MISMATCH_ERROR
    LD A,[FAC_SIGN]
    RLA
    LD A,$00
    RRA
SINE:
    LD HL,FAC_SIGN
    RES 7,[HL]
    LD [POWER_FLAGS],A
    LD HL,TWO_OVER_PI
    CALL FMUL_POPPED
    LD BC,[FAC]
    LD DE,[FAC + 2]
    SET 7,D
    LD A,[FAC_EXPONENT]
    SUB $82
    JR C,SINE_SMALL
    JR Z,SINE_FRACTION
    CP $20
    JR C,SINE_SHIFT_LEFT
SINE_ZERO:
    LD BC,$0000
    LD DE,$0000
    JP SINE_FRACTION
SINE_SMALL:
    CP $E1
    JR C,SINE_ZERO
SINE_SHIFT_RIGHT:
    SRL D
    RR E
    RR B
    RR C
    INC A
    JP NZ,SINE_SHIFT_RIGHT
    JP SINE_FRACTION
SINE_SHIFT_LEFT:
    SLA C
    RL B
    RL E
    RL D
    DEC A
    JR NZ,SINE_SHIFT_LEFT
SINE_FRACTION:
    LD [ANGLE],BC
    LD [SINE_SAVE],DE
    LD A,[POWER_FLAGS]
SINE_QUADRANT:
    ADD A,D
    LD D,A
    JP P,SINE_HALF
    LD HL,NEGATE_FAC
    PUSH HL
    RES 7,D
SINE_HALF:
    BIT 6,D
    JR Z,SINE_SERIES
    LD HL,$0000
    XOR A
    SBC HL,BC
    LD B,H
    LD C,L
    LD HL,$8000
    SBC HL,DE
    EX DE,HL
SINE_SERIES:
    LD HL,[SINE_LIMIT + 2]
    OR A
    SBC HL,DE
    JR C,SINE_COMPLEMENT
    JR NZ,SINE_PICK_SERIES
    LD HL,[SINE_LIMIT]
    SBC HL,BC
SINE_PICK_SERIES:
    LD HL,SINE_COEFFICIENTS
    PUSH AF
    JR NC,SINE_NORMALIZE
    .byte $26                       ; LD H,: skips the byte below
SINE_COMPLEMENT:
    PUSH AF
    LD HL,$0000
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    LD HL,$4000
    SBC HL,DE
    EX DE,HL
    LD HL,COSINE_COEFFICIENTS
SINE_NORMALIZE:
    LD A,B
    OR C
    OR D
    OR E
    JR Z,SINE_EVALUATE
    LD A,$82
SINE_NORMALIZE_BIT:
    DEC A
    SLA C
    RL B
    RL E
    RL D
    JP P,SINE_NORMALIZE_BIT
    RES 7,D
SINE_EVALUATE:
    LD [FAC_EXPONENT],A
    LD [FAC],BC
    LD [FAC + 2],DE
    POP AF
    JR C,EVEN_POLYNOMIAL
ODD_POLYNOMIAL:
    LD [POLYNOMIAL_POINTER],HL
    CALL COPY_FAC_TO_ARG
    CALL PUSH_FAC
    CALL FMUL
    LD HL,[POLYNOMIAL_POINTER]
    CALL POLYNOMIAL
    CALL POP_ARG
    JP FMUL
;; The ATN function.
FN_ATN:
    JP NZ,TYPE_MISMATCH_ERROR
    CALL MAKE_POSITIVE
    LD HL,TAN_PI_8
    CALL LOAD_ARG
    CALL FCOMP
    JR C,ATN_SERIES
    LD HL,TAN_3PI_8
    CALL LOAD_ARG
    CALL FCOMP
    JR C,ATN_REDUCE
    CALL RECIPROCAL
    LD HL,ATN_NEGATE_ADD
    PUSH HL
    JP ATN_SERIES
ATN_REDUCE:
    LD HL,FLOAT_ONE
    CALL FADD_POPPED
    CALL RECIPROCAL
    LD HL,[FAC_SIGN]
    SET 7,L
    INC H
    LD [FAC_SIGN],HL
    LD HL,FLOAT_ONE
    CALL FADD_POPPED
    LD HL,ATN_ADD_QUARTER_PI
    PUSH HL
    CALL MAKE_POSITIVE
ATN_SERIES:
    LD HL,ATN_COEFFICIENTS
    JP ODD_POLYNOMIAL
ATN_NEGATE_ADD:
    CALL NEGATE_FAC
    LD HL,HALF_PI
    JP FADD_POPPED
ATN_ADD_QUARTER_PI:
    LD HL,QUARTER_PI
    JP FADD_POPPED
EVEN_POLYNOMIAL:
    PUSH HL
    CALL COPY_FAC_TO_ARG
    CALL FMUL
    POP HL
POLYNOMIAL:
    LD A,[HL]
    PUSH AF
    INC HL
    LD BC,$0005
    LD DE,ARG
    LDIR
    LD [POLYNOMIAL_POINTER],HL
    LD HL,[FAC]
    LD [POLYNOMIAL_X],HL
    LD HL,[FAC + 2]
    LD [POLYNOMIAL_SAVE],HL
    LD A,[FAC_EXPONENT]
    LD [POLYNOMIAL_COUNT],A
    JP POLYNOMIAL_MULTIPLY
POLYNOMIAL_TERM:
    PUSH BC
    LD HL,[POLYNOMIAL_X]
    LD [ARG],HL
    LD HL,[POLYNOMIAL_SAVE]
    LD [ARG + 2],HL
    LD A,[POLYNOMIAL_COUNT]
    LD [ARG_EXPONENT],A
POLYNOMIAL_MULTIPLY:
    CALL FMUL
    LD HL,[POLYNOMIAL_POINTER]
    LD BC,$0005
    LD DE,ARG
    LDIR
    LD [POLYNOMIAL_POINTER],HL
    CALL FADD
    POP BC
    DJNZ POLYNOMIAL_TERM
    RET
COPY_FAC_TO_ARG:
    LD HL,[FAC]
    LD [ARG],HL
    LD HL,[FAC + 2]
    LD [ARG + 2],HL
    LD HL,[FAC_SIGN]
    LD [ARG_SIGN],HL
    RET
LOAD_ARG:
    LD DE,ARG
    LD BC,$0005
    LDIR
    RET
LOAD_FAC_ONE:
    LD HL,FLOAT_ONE
LOAD_FAC:
    LD DE,FAC
    LD BC,$0005
    LDIR
    RET
PUSH_FAC:
    POP DE
    LD HL,[FAC_SIGN]
    PUSH HL
    LD HL,[FAC + 1]
    PUSH HL
    LD HL,[VALUE_TYPE]
    PUSH HL
    EX DE,HL
    JP [HL]
POP_FAC:
    POP DE
    POP HL
    LD [VALUE_TYPE],HL
    POP HL
    LD [FAC + 1],HL
    POP HL
    LD [FAC_SIGN],HL
    EX DE,HL
    JP [HL]
PUSH_ARG:
    POP DE
    LD HL,[ARG_SIGN]
    PUSH HL
    LD HL,[ARG + 1]
    PUSH HL
    LD HL,[ARG_GUARD + 1]
    PUSH HL
    EX DE,HL
    JP [HL]
POP_ARG:
    POP DE
    POP HL
    LD [ARG_GUARD + 1],HL
    POP HL
    LD [ARG + 1],HL
    POP HL
    LD [ARG_SIGN],HL
    EX DE,HL
    JP [HL]
FAC_TO_SMALL_INTEGER:
    CALL FAC_TO_INTEGER
    RET C
    LD A,H
    OR A
    JP P,FAC_TO_SMALL_INTEGER_POSITIVE
    CP $FF
    RET C
    LD A,L
    CP $81
    RET
FAC_TO_SMALL_INTEGER_POSITIVE:
    JR NZ,FAC_TO_SMALL_INTEGER_DONE
    LD A,L
    CP $80
FAC_TO_SMALL_INTEGER_DONE:
    CCF
    RET
MAKE_POSITIVE:
    LD DE,NEGATE_FAC
MAKE_POSITIVE_THEN:
    LD HL,FAC_SIGN
    BIT 7,[HL]
    RET Z
    LD A,[FAC_EXPONENT]
    OR A
    RET Z
    RES 7,[HL]
    EX DE,HL
    EX [SP],HL
    JP [HL]
LN_2:
    .byte $F8, $17, $72, $31, $80
LOG2_E:
    .byte $29, $3B, $AA, $38, $81
HALF_PI:
    .byte $A2, $DA, $0F, $49, $81
TWO_OVER_PI:
    .byte $6E, $83, $F9, $22, $80
QUARTER_PI:
    .byte $A2, $DA, $0F, $49, $80
TAN_PI_8:
    .byte $D0, $CC, $13, $54, $7F
TAN_3PI_8:
    .byte $9A, $79, $82, $1A, $82
MINUS_HALF:
    .byte $00, $00, $00, $80, $80
MINUS_SQR_2:
    .byte $34, $F3, $04, $B5, $81
SQR_HALF:
    .byte $34, $F3, $04, $35, $80
SINE_LIMIT:
    .byte $1A, $B4
    .byte $EC, $18
RND_MULTIPLIER:
    .byte $2D, $E6, $40, $BB
ATN_COEFFICIENTS:
    .byte $05, $0E, $4B, $2E, $F7, $7C, $4F, $47, $8B, $58, $7D, $66, $82, $D1, $91, $7E
    .byte $06, $20, $C8, $4C, $7E, $0A, $A2, $AA, $AA, $7F, $FD, $FF, $FF, $7F, $80
EXP_COEFFICIENTS:
    .byte $07, $0D, $6C, $5D, $2D, $71, $7C, $6F, $65, $19, $74, $F6, $F8, $76, $2F, $77
    .byte $76, $8F, $8D, $1D, $7A, $B2, $98, $58, $63, $7C, $BC, $EE, $FD, $75, $7E, $F9
    .byte $17, $72, $31, $80, $00, $00, $00, $00, $81
SINE_COEFFICIENTS:
    .byte $03, $84, $88, $D1, $97, $79, $4A, $76, $33, $23, $7D, $D2, $E4, $5D, $A5, $80
    .byte $A1, $DA, $0F, $49, $81
COSINE_COEFFICIENTS:
    .byte $04, $FF, $FB, $B9, $6A, $76, $36, $12, $D9, $AA, $7B, $4A, $DA, $E0, $01, $7F
    .byte $D7, $E5, $E9, $9D, $81, $FE, $FF, $FF, $7F, $80
LOG_COEFFICIENTS:
    .byte $03, $79, $CB, $56, $5E, $7F, $64, $0B, $9B, $13, $80, $15, $93, $38, $76, $80
    .byte $1D, $3B, $AA, $38, $82
;; The RND function.
FN_RND:
    JP NZ,TYPE_MISMATCH_ERROR
    LD DE,[FAC_SIGN]
    LD BC,[RND_SEED]
    LD HL,[RND_SEED + 2]
    LD A,D
    OR A
    JR Z,RND_FLOAT
    BIT 7,E
    JR Z,RND_NEXT
    EX DE,HL
    LD BC,[FAC + 1]
RND_NEXT:
    LD [ARG],BC
    LD [ARG + 2],HL
    LD BC,$0001
    LD DE,$0000
    LD HL,RND_MULTIPLIER
    CALL RND_MULTIPLY_BYTE
    LD [RND_SEED],A
    CALL RND_MULTIPLY_BYTE
    LD [RND_SEED + 1],A
    CALL RND_MULTIPLY_BYTE
    LD [RND_SEED + 2],A
    CALL RND_MULTIPLY_BYTE
    LD [RND_SEED + 3],A
    LD BC,[RND_SEED]
    LD HL,[RND_SEED + 2]
RND_FLOAT:
    XOR A
    LD [RESULT_SIGN],A
    LD D,$80
    LD E,A
    JP NORMALIZE_BYTES
RND_MULTIPLY_BYTE:
    LD A,[HL]
    PUSH HL
    CALL FMUL_BYTE
    POP HL
    EX AF,AF'
    INC HL
    RET
PUSH_VALUE:
    POP HL
    LD A,L
    EX AF,AF'
    LD A,H
    LD HL,[FAC_SIGN]
    PUSH HL
    LD HL,[FAC + 1]
    PUSH HL
    LD HL,[VALUE_TYPE]
    PUSH HL
    INC L
    DEC L
    JR NZ,PUSH_VALUE_STRING
    LD H,A
    EX AF,AF'
    LD L,A
    JP [HL]
PUSH_VALUE_STRING:
    PUSH AF
    LD HL,[FAC]
    PUSH HL
    LD HL,$0004
    ADD HL,SP
    LD A,L
    EX [SP],HL
    LD [HL],A
    INC HL
    EX [SP],HL
    LD A,H
    EX [SP],HL
    LD [HL],A
    POP HL
    POP HL
    EX AF,AF'
    LD L,A
    JP [HL]
POP_VALUE:
    POP HL
    LD A,L
    EX AF,AF'
    LD A,H
    POP HL
    INC L
    DEC L
    LD [VALUE_TYPE],HL
    POP HL
    LD [FAC + 1],HL
    POP HL
    LD [FAC_SIGN],HL
    JR NZ,POP_VALUE_STRING
POP_VALUE_RETURN:
    LD H,A
    EX AF,AF'
    LD L,A
    JP [HL]
POP_VALUE_STRING:
    LD HL,[FAC]
    LD [HL],$22
    INC HL
    LD [HL],$3F
    JR POP_VALUE_RETURN
COPY_VALUE_TO_ARG:
    LD HL,[FAC_SIGN]
    LD [ARG_SIGN],HL
    LD HL,[FAC + 1]
    LD [ARG + 1],HL
    LD HL,[VALUE_TYPE]
    LD [ARG_GUARD + 1],HL
    INC L
    DEC L
    RET Z
    LD HL,[ARG]
    LD [HL],$2B
    INC HL
    LD [HL],$3F
    RET
COPY_ARG_TO_VALUE:
    LD HL,[ARG_SIGN]
    LD [FAC_SIGN],HL
    LD HL,[ARG + 1]
    LD [FAC + 1],HL
    LD HL,[ARG_GUARD + 1]
    LD [VALUE_TYPE],HL
    INC L
    DEC L
    RET Z
    LD HL,[FAC]
    LD [HL],$22
    INC HL
    LD [HL],$3F
    RET
DISPATCH_OPERAND:
    CP $93
    JP NC,DISPATCH_OPERAND_OTHER
    AND $1F
    LD HL,OPERAND_OFFSETS
    ADD A,L
    LD L,A
    JP NC,DISPATCH_OPERAND_OFFSET
    INC H
DISPATCH_OPERAND_OFFSET:
    LD A,[HL]
DISPATCH_OPERAND_INDEX:
    POP HL
    ADD A,L
    LD L,A
    JP NC,DISPATCH_OPERAND_JUMP
    INC H
DISPATCH_OPERAND_JUMP:
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
DISPATCH_OPERAND_OTHER:
    LD A,$0E
    JP DISPATCH_OPERAND_INDEX
OPERAND_OFFSETS:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $02, $04, $06, $06, $06, $06
    .byte $08, $0A, $0C
OPERAND_SMALL_FAC:
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
OPERAND_SMALL_ARG:
    SCF
    LD H,$00
    LD A,[DE]
    RLA
    AND $1F
    RRA
    LD L,A
    JP INTEGER_TO_FLOAT
OPERAND_BYTE_FAC:
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
OPERAND_BYTE_ARG:
    SCF
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    LD H,$00
    LD L,A
    JP INTEGER_TO_FLOAT
OPERAND_WORD_FAC:
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
OPERAND_WORD_ARG:
    SCF
    EXX
    DEC C
    DEC C
    EXX
    INC DE
    LD A,[DE]
    LD L,A
    INC DE
    LD A,[DE]
    LD H,A
    JP INTEGER_TO_FLOAT
OPERAND_VARIABLE_FAC:
    PUSH BC
    LD HL,FAC
    PUSH HL
    CALL VARIABLE_FAC
    .word LOAD_REAL_VARIABLE
    .word LOAD_INTEGER_VARIABLE
    .word LOAD_STRING_VARIABLE
    .word OPERAND_FUNCTION_FAC
    .word OPERAND_FUNCTION_FAC
OPERAND_VARIABLE_ARG:
    PUSH BC
    LD HL,ARG
    PUSH HL
    CALL VARIABLE_ARG
    .word LOAD_REAL_VARIABLE
    .word LOAD_INTEGER_VARIABLE
    .word LOAD_STRING_VARIABLE
    .word OPERAND_FUNCTION_ARG
    .word OPERAND_FUNCTION_ARG
LOAD_REAL_VARIABLE:
    EX DE,HL
    EX [SP],HL
    LD D,B
    LD E,C
    EX DE,HL
    LDI
    LDI
    LDI
    LDI
    LDI
    POP DE
    POP BC
    XOR A
    RET
LOAD_INTEGER_VARIABLE:
    LD A,[BC]
    EX AF,AF'
    INC BC
    LD A,[BC]
    POP HL
    LD BC,$0004
    ADD HL,BC
    POP BC
    PUSH DE
    LD D,A
    EX AF,AF'
    LD E,A
    JP INTEGER_TO_FLOAT_TEST
LOAD_STRING_VARIABLE:
    LD A,[BC]
    LD L,A
    INC BC
    LD A,[BC]
    LD H,A
    INC HL
    INC HL
    LD A,[HL]
    EX DE,HL
    EX [SP],HL
    PUSH HL
    CALL ALLOCATE_STRING
    POP BC
    LD A,L
    LD [BC],A
    INC BC
    LD A,H
    LD [BC],A
    INC HL
    INC HL
    LD A,[HL]
    OR A
    LD C,A
    LD B,$00
    INC DE
    INC HL
    EX DE,HL
    JR Z,LOAD_STRING_VARIABLE_DONE
    LDIR
LOAD_STRING_VARIABLE_DONE:
    POP DE
    POP BC
    LD A,$FF
    SCF
    RET
OPERAND_FUNCTION_FAC:
    POP HL
    CALL CALL_FUNCTION
    POP BC
    RET
OPERAND_FUNCTION_ARG:
    POP HL
    LD [SAVED_RETURN],A
    CALL PUSH_VALUE
    LD A,[SAVED_RETURN]
    CALL CALL_FUNCTION
    LD [VALUE_TYPE],A
    LD B,A
    CALL COPY_VALUE_TO_ARG
    CALL POP_VALUE
    LD A,B
    POP BC
    RET
CALL_FUNCTION:
    INC B
    DEC B
    JP Z,UNDEFINED_FUNCTION_ERROR
    BIT 6,A
    JR NZ,CALL_USER_FUNCTION
    PUSH BC
    EXX
    DEC C
    EXX
    INC DE
    AND $20
    JR NZ,CALL_FUNCTION_STRING
    CALL EVALUATE
    OR A
    POP HL
    PUSH DE
    CALL JUMP_HL
    POP DE
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    JP NZ,SYNTAX_ERROR
    XOR A
    RET
CALL_FUNCTION_STRING:
    CALL EVALUATE
    OR A
    POP HL
    CALL JUMP_HL
    LD A,$FF
    RET
CALL_USER_FUNCTION:
    CP $C8
    JP NZ,SYNTAX_ERROR
    EXX
    DEC C
    EXX
    INC DE
    PUSH BC
    CALL EVALUATE
    POP HL
    OR A
    JP NZ,TYPE_MISMATCH_ERROR
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    JP NZ,SYNTAX_ERROR
    PUSH DE
    LD A,[HL]
    LD BC,$0004
    ADD HL,BC
    LD C,[HL]
    INC C
    SUB C
    SUB $06
    EXX
    PUSH BC
    LD C,A
    EXX
    INC HL
    ADD HL,BC
    EX DE,HL
    CALL VARIABLE_FAC
    .word USER_FUNCTION_ARGUMENT
USER_FUNCTION_ARGUMENT:
    INC DE
    INC DE
    LD A,E
    EX AF,AF'
    LD A,D
    LD E,C
    LD D,B
    LD HL,$FFFB
    ADD HL,SP
    LD SP,HL
    LD BC,$0005
    EX DE,HL
    LDIR
    DEC HL
    EX DE,HL
    LD HL,FAC_EXPONENT
    LD BC,$0005
    LDDR
    INC DE
    PUSH DE
    LD D,A
    EX AF,AF'
    LD E,A
    CALL EVALUATE
    POP DE
    LD BC,$0005
    LD HL,$0000
    ADD HL,SP
    LDIR
    LD SP,HL
    EXX
    POP BC
    EXX
    POP DE
    XOR A
    RET
OPERAND_STRING_FAC:
    LD HL,FAC
    JP OPERAND_STRING
OPERAND_STRING_ARG:
    LD HL,ARG
OPERAND_STRING:
    EXX
    DEC C
    LD A,C
    EXX
    EX DE,HL
    INC HL
    PUSH BC
    LD B,$00
    LD C,[HL]
    SUB C
    EXX
    LD C,A
    EXX
    LD A,C
    PUSH HL
    LD H,D
    LD L,E
    CALL ALLOCATE_STRING
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    LD A,B
    OR C
    JP Z,OPERAND_STRING_DONE
    INC HL
    INC DE
    INC DE
    INC DE
    LDIR
    DEC HL
OPERAND_STRING_DONE:
    EX DE,HL
    POP BC
    LD A,$FF
    RET
OPERAND_NUMBER_FAC:
    LD HL,FAC
    JP OPERAND_NUMBER
OPERAND_NUMBER_ARG:
    LD HL,ARG
OPERAND_NUMBER:
    EXX
    LD A,C
    SUB $05
    LD C,A
    EXX
    INC DE
    PUSH BC
    EX DE,HL
    LDI
    LDI
    LDI
    LDI
    LDI
    EX DE,HL
    DEC DE
    POP BC
    XOR A
    RET
COPY_COUNTED:
    LD B,$00
    LD C,[HL]
    INC HL
    LD A,B
    OR C
    RET Z
    LDIR
    RET
OP_ADD:
    JR NZ,OP_CONCATENATE
    CALL FADD
    POP DE
    POP BC
    XOR A
    RET
OP_CONCATENATE:
    LD HL,[ARG]
    LD DE,[FAC]
    INC HL
    INC HL
    INC DE
    INC DE
    LD A,[DE]
    ADD A,[HL]
    JP C,STRING_TOO_LONG_ERROR
    PUSH HL
    LD HL,FAC
    CALL ALLOCATE_STRING
    LD [FAC],HL
    INC HL
    INC HL
    INC HL
    EX DE,HL
    CALL COPY_COUNTED
    POP HL
    CALL COPY_COUNTED
    POP DE
    POP BC
    LD A,$FF
    RET
OP_SUBTRACT:
    CALL FSUB
    POP DE
    POP BC
    XOR A
    RET
OP_MULTIPLY:
    CALL FMUL
    POP DE
    POP BC
RETURN_NUMBER:
    XOR A
    RET
OP_DIVIDE:
    CALL FDIV
    POP DE
    POP BC
    XOR A
    RET
OP_POWER:
    CALL POWER
    POP DE
    POP BC
    XOR A
    RET
OP_AND:
    LD A,[FAC_EXPONENT]
    OR A
    JP Z,RESULT_FALSE
    LD A,[ARG_EXPONENT]
    OR A
    JP Z,RESULT_FALSE
    JP RESULT_TRUE
OP_OR:
    LD A,[FAC_EXPONENT]
    LD B,A
    LD A,[ARG_EXPONENT]
    OR B
    JP Z,RESULT_FALSE
    JP RESULT_TRUE
OP_LESS:
    JR NZ,OP_LESS_STRINGS
    CALL FCOMP
OP_LESS_TEST:
    JR C,RESULT_TRUE
    JR RESULT_FALSE
OP_LESS_STRINGS:
    CALL COMPARE_STRING_VALUES
    JR OP_LESS_TEST
OP_GREATER:
    JR NZ,OP_GREATER_STRINGS
    CALL FCOMP
OP_GREATER_TEST:
    JR C,RESULT_FALSE
    JR Z,RESULT_FALSE
    JR RESULT_TRUE
OP_GREATER_STRINGS:
    CALL COMPARE_STRING_VALUES
    JR OP_GREATER_TEST
OP_LESS_EQUAL:
    JR NZ,OP_LESS_EQUAL_STRINGS
    CALL FCOMP
OP_LESS_EQUAL_TEST:
    JR C,RESULT_TRUE
    JR Z,RESULT_TRUE
    JR RESULT_FALSE
OP_LESS_EQUAL_STRINGS:
    CALL COMPARE_STRING_VALUES
    JR OP_LESS_EQUAL_TEST
OP_GREATER_EQUAL:
    JR NZ,OP_GREATER_EQUAL_STRINGS
    CALL FCOMP
OP_GREATER_EQUAL_TEST:
    JR NC,RESULT_TRUE
    JR RESULT_FALSE
OP_GREATER_EQUAL_STRINGS:
    CALL COMPARE_STRING_VALUES
    JR OP_GREATER_EQUAL_TEST
OP_NOT_EQUAL:
    JR NZ,OP_NOT_EQUAL_STRINGS
    CALL FCOMP
OP_NOT_EQUAL_TEST:
    JR Z,RESULT_FALSE
RESULT_TRUE:
    LD A,$81
    LD [FAC_EXPONENT],A
    LD HL,$0000
    LD [FAC],HL
    LD [FAC + 2],HL
    POP DE
    POP BC
    XOR A
    RET
OP_NOT_EQUAL_STRINGS:
    CALL COMPARE_STRING_VALUES
    JR OP_NOT_EQUAL_TEST
OP_EQUAL:
    JR NZ,OP_EQUAL_STRINGS
    CALL FCOMP
OP_EQUAL_TEST:
    JR Z,RESULT_TRUE
RESULT_FALSE:
    XOR A
    LD [FAC_EXPONENT],A
    POP DE
    POP BC
    RET
OP_EQUAL_STRINGS:
    CALL COMPARE_STRING_VALUES
    JR OP_EQUAL_TEST
COMPARE_STRING_VALUES:
    LD HL,[FAC]
    EX DE,HL
    LD HL,[ARG]
    INC HL
    INC HL
    INC DE
    INC DE
    CALL COMPARE_STRINGS
    EX AF,AF'
    XOR A
    EX AF,AF'
    RET
OPERAND_UNARY_FAC:
    LD A,[DE]
    CP $B7
    JP NZ,OPERAND_UNARY_FAC_NOT_PARENTHESIS
    CALL EVALUATE
    EXX
    DEC C
    EXX
    INC DE
    RRCA
    RET
OPERAND_UNARY_FAC_NOT_PARENTHESIS:
    CP $A1
    JP NZ,OPERAND_UNARY_FAC_NOT_MINUS
    CALL CHECK_STACK
    CALL OPERAND_TO_FAC
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
NEGATE_RESULT:
    SCF
    CALL NEGATE
    XOR A
    RET
OPERAND_UNARY_FAC_NOT_MINUS:
    CP $AD
    JP NZ,OPERAND_TO_FAC
    CALL CHECK_STACK
    CALL OPERAND_TO_FAC
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
NOT_RESULT:
    SCF
    CALL LOGICAL_NOT
    XOR A
    RET
OPERAND_UNARY_ARG:
    LD A,[DE]
    CP $B7
    JP NZ,OPERAND_UNARY_ARG_NOT_PARENTHESIS
    PUSH BC
    CALL PUSH_VALUE
    CALL EVALUATE
    LD B,A
    CALL COPY_VALUE_TO_ARG
    CALL POP_VALUE
    LD A,B
    POP BC
    EXX
    DEC C
    EXX
    INC DE
    RET
OPERAND_UNARY_ARG_NOT_PARENTHESIS:
    CP $A1
    JP NZ,OPERAND_UNARY_ARG_NOT_MINUS
    CALL CHECK_STACK
    CALL OPERAND_TO_ARG
    JP NEGATE_RESULT
OPERAND_UNARY_ARG_NOT_MINUS:
    CP $AD
    JP NZ,OPERAND_TO_ARG
    CALL CHECK_STACK
    CALL OPERAND_TO_ARG
    JP NOT_RESULT
GET_OPERATOR:
    EXX
    LD A,C
    EXX
    OR A
    JR Z,GET_OPERATOR_END
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    SUB $A0
    CP $0D
    JR NC,GET_OPERATOR_NONE
    LD C,A
    ADD A,C
    ADD A,C
    LD BC,BINARY_OPERATORS
    ADD A,C
    LD C,A
    RET NC
    INC B
    RET
GET_OPERATOR_NONE:
    EXX
    INC C
    EXX
    DEC DE
GET_OPERATOR_END:
    LD BC,NO_OPERATOR
    XOR A
    RET
;; The binary operators, by token from $A0: each one's precedence and handler. $FF ends it.
BINARY_OPERATORS:
    .byte 5
    .word OP_ADD
    .byte 5
    .word OP_SUBTRACT
    .byte 4
    .word OP_MULTIPLY
    .byte 4
    .word OP_DIVIDE
    .byte 0
    .word OP_POWER
    .byte 6
    .word OP_LESS
    .byte 6
    .word OP_GREATER
    .byte 6
    .word OP_LESS_EQUAL
    .byte 6
    .word OP_GREATER_EQUAL
    .byte 6
    .word OP_NOT_EQUAL
    .byte 6
    .word OP_EQUAL
    .byte 7
    .word OP_AND
    .byte 8
    .word OP_OR
NO_OPERATOR:
    .byte $FF
OPERAND_TO_FAC:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CALL DISPATCH_OPERAND
    .word OPERAND_SMALL_FAC
    .word OPERAND_BYTE_FAC
    .word OPERAND_WORD_FAC
    .word OPERAND_VARIABLE_FAC
    .word NO_OPERATION
    .word OPERAND_STRING_FAC
    .word OPERAND_NUMBER_FAC
    .word OPERAND_UNARY_FAC
OPERAND_TO_ARG:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CALL DISPATCH_OPERAND
    .word OPERAND_SMALL_ARG
    .word OPERAND_BYTE_ARG
    .word OPERAND_WORD_ARG
    .word OPERAND_VARIABLE_ARG
    .word NO_OPERATION
    .word OPERAND_STRING_ARG
    .word OPERAND_NUMBER_ARG
    .word OPERAND_UNARY_ARG
EVALUATE_OPERATOR:
    CALL OPERAND_TO_ARG
    LD [ARG_GUARD + 1],A
    LD H,B
    LD L,C
    CALL GET_OPERATOR
    JP Z,EVALUATE_OPERATOR_APPLY
EVALUATE_OPERATOR_HIGHER:
    LD A,[BC]
    CP [HL]
    JP NC,EVALUATE_OPERATOR_APPLY
    PUSH HL
    CALL PUSH_VALUE
    CALL COPY_ARG_TO_VALUE
    CALL EVALUATE_OPERATOR
    LD [VALUE_TYPE],A
    CALL COPY_VALUE_TO_ARG
    CALL POP_VALUE
    POP HL
    JP EVALUATE_OPERATOR_HIGHER
EVALUATE_OPERATOR_APPLY:
    LD A,[VALUE_TYPE]
    OR A
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    PUSH BC
    PUSH DE
;; Jumps to HL, so that CALL JUMP_HL calls the routine HL points to.
JUMP_HL:
    JP [HL]
;; Evaluates the expression at DE into FAC (for a string, its descriptor), applying the operators of
;; BINARY_OPERATORS by precedence. Returns at once, with carry clear, when the statement has no bytes left.
;; In: DE = the byte before the expression's first token
;; Out: carry = set when there was an expression, VALUE_TYPE = its type
EVALUATE:
    EXX
    LD A,C
    EXX
    OR A
    RET Z
    CALL CHECK_STACK
    CALL OPERAND_TO_FAC
    LD [VALUE_TYPE],A
    EX AF,AF'
    CALL GET_OPERATOR
    JP Z,EVALUATE_DONE
EVALUATE_NEXT:
    CALL EVALUATE_OPERATOR
    LD [VALUE_TYPE],A
    EX AF,AF'
    LD A,[BC]
    INC A
    JP NZ,EVALUATE_NEXT
EVALUATE_DONE:
    EX AF,AF'
    SCF
    RET
;; Resets the stack to $D380 with STACK_BOTTOM's address at its bottom, points IX and IY there, and returns.
RESET_STACK:
    POP HL
    LD SP,$D380
    LD BC,STACK_BOTTOM
    PUSH BC
    LD IX,$0000
    ADD IX,SP
    PUSH IX
    POP IY
    JP [HL]
FIRST_LINE:
    CALL STMT_CLEAR
    EXX
    LD HL,[LINE_INDEX_SIZE]
    LD DE,[LINE_INDEX]
    ADD HL,DE
    LD [LINE_INDEX_END],HL
    EX DE,HL
    LD A,B
    AND $F8
    OR $40
    LD B,A
NEXT_LINE:
    BIT 6,B
    JP Z,END_OF_PROGRAM
    LD DE,[LINE_INDEX_END]
    LD A,L
    SUB E
    LD A,H
    SBC A,D
    JR NC,END_OF_PROGRAM
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[DE]
    LD C,A
    BIT 7,B
    PUSH DE
    EXX
    POP DE
    JR NZ,TRACE_LINE
    RET
;; Runs the END statement (token $12).
STMT_END:
    EXX
    INC DE
    INC DE
END_OF_PROGRAM:
    BIT 6,B
    JR Z,STOP_RUNNING
    RES 2,B
    LD [CONTINUE_POINTER],DE
    LD [CONTINUE_LINE],HL
STOP_RUNNING:
    EXX
    INC SP
    INC SP
    JP COMMAND_LOOP
;; Moves DE on to the next statement, or to the next line's at the end of one (NEXT_LINE), and with TRACE on
;; while a program runs prints #, the line's number and a space.
NEXT_STATEMENT:
    INC DE
    LD A,[DE]
    OR A
    PUSH DE
    EXX
    POP DE
    JR Z,NEXT_LINE
    LD C,A
    BIT 7,B
    EXX
    RET Z
TRACE_LINE:
    EXX
    BIT 6,B
    JR Z,TRACE_LINE_DONE
    PUSH DE
    PUSH HL
    DEC HL
    DEC HL
    DEC HL
    DEC HL
    LD A,$23
    CALL PRINT_CHARACTER
    XOR A
    CALL PRINT_WORD_AT_HL
    LD A,$20
    CALL PRINT_CHARACTER
    POP HL
    POP DE
    LD A,[DE]
TRACE_LINE_DONE:
    EXX
    RET
;; Runs a line typed without a number from TOKEN_BUFFER.
EXECUTE_DIRECT:
    PUSH DE
    EXX
    LD A,B
    AND $9C
    LD B,A
    AND $10
    JR Z,EXECUTE_DIRECT_STATEMENT
    LD HL,[LINE_INDEX]
    CALL RESTORE_TO
    LD DE,[LINE_INDEX_SIZE]
    ADD HL,DE
    LD [LINE_INDEX_END],HL
EXECUTE_DIRECT_STATEMENT:
    LD HL,$FFFF
    POP DE
    BIT 3,B
    RES 3,B
    EXX
    CALL NZ,CLEAR_VARIABLES
    EXX
    BIT 2,B
    EXX
    CALL NZ,RESET_STACK
    DEC DE
    JP EXECUTE_NEXT
;; Runs the RUN statement (token $18).
STMT_RUN:
    CALL RESET_STACK
    CALL RESET_RND
    EXX
    LD A,C
    EXX
    OR A
    PUSH DE
    PUSH AF
    CALL FIRST_LINE
    POP AF
    JP Z,RUN_FROM_START
    POP DE
    EXX
    RES 6,B
    EXX
    LD HL,EXECUTE_NEXT
    PUSH HL
    JP STMT_GOTO
RUN_FROM_START:
    POP HL
;; Runs statements: polls for the break and pause keys unless NOBREAK is on (CHECK_BREAK), runs the handler
;; that STATEMENT_HANDLERS gives for the token after DE, then moves to the next statement (EXECUTE_NEXT) and
;; runs that.
;; In: DE = the byte before the statement's token
EXECUTE_STATEMENT:
    EXX
    DEC C
    BIT 4,B
    EXX
    CALL Z,CHECK_BREAK
    INC DE
    LD A,[DE]
    ADD A,A
    LD B,$00
    LD C,A
    LD HL,STATEMENT_HANDLERS - 2
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL JUMP_HL
;; Moves to the next statement and runs it: where each statement's handler returns to.
EXECUTE_NEXT:
    CALL NEXT_STATEMENT
    JP EXECUTE_STATEMENT
;; Polls the keyboard. A key that came sets PAUSED: zero for the pause key (PAUSE_KEY), else not; the break key
;; (BREAK_KEY) reports Break.
CHECK_BREAK:
    CALL POLL_KEYBOARD
    INC A
    RET NZ
    LD HL,LAST_KEY
    LD A,[PAUSE_KEY]
    XOR [HL]
    LD [PAUSED],A
    LD A,[BREAK_KEY]
    CP [HL]
    RET NZ
;; Reports error $13, which REPORT_ERROR prints as Break (error $14's message).
BREAK_ERROR:
    LD A,$13
    JP REPORT_ERROR
;; Runs the LET statement (token $05).
STMT_LET:
    CALL NEXT_VARIABLE
    .word ASSIGN_REAL
    .word ASSIGN_INTEGER
    .word ASSIGN_STRING
    .word INCORRECT_FUNCTION_ERROR
    .word INCORRECT_FUNCTION_ERROR
ASSIGN_REAL:
    PUSH BC
    EXX
    DEC C
    EXX
    INC DE
    CALL EVALUATE
    POP HL
    LD BC,[FAC]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD BC,[FAC + 2]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD A,[FAC_EXPONENT]
    LD [HL],A
    RET
ASSIGN_INTEGER_FAC:
    PUSH BC
    JR ASSIGN_INTEGER_VALUE
ASSIGN_INTEGER:
    PUSH BC
    EXX
    DEC C
    EXX
    INC DE
    CALL EVALUATE
ASSIGN_INTEGER_VALUE:
    CALL FAC_TO_INTEGER
    LD B,H
    LD C,L
    POP HL
    JP C,ILLEGAL_QUANTITY_ERROR
    LD [HL],C
    INC HL
    LD [HL],B
    RET
ASSIGN_STRING:
    PUSH BC
    EXX
    DEC C
    EXX
    INC DE
    CALL EVALUATE
    POP BC
    LD HL,[FAC]
    LD A,L
    LD [BC],A
    INC BC
    LD A,H
    LD [BC],A
    DEC BC
    LD [HL],C
    INC HL
    LD [HL],B
    RET
;; Runs the TRACE statement (token $1A).
STMT_TRACE:
    EXX
    SET 7,B
    EXX
    RET
;; Runs the NOTRACE statement (token $1B).
STMT_NOTRACE:
    EXX
    RES 7,B
    EXX
NO_OPERATION:
    RET
;; Runs the BREAK statement (token $40).
STMT_BREAK:
    EXX
    RES 4,B
    EXX
    RET
;; Runs the NOBREAK statement (token $41).
STMT_NOBREAK:
    EXX
    SET 4,B
    EXX
    RET
;; Runs the NEW statement (token $16).
STMT_NEW:
    CALL RESET_STACK
    CALL NEW_PROGRAM
    ; Keep only the first 29 symbols: the functions, less JF and JL.
    LD HL,$001D
    LD [SYMBOL_COUNT],HL
    CALL STMT_CLEAR
    EXX
    SET 2,B
    EXX
    JP WARM_START
;; Runs the STOP statement (token $10).
STMT_STOP:
    EXX
    INC DE
    INC DE
    EXX
    LD A,$14
    JP REPORT_ERROR
;; Runs the CONT statement (token $1E).
STMT_CONT:
    EXX
    LD A,B
    AND $44
    JP NZ,CANT_CONTINUE_ALTERNATE
    SET 6,B
    LD DE,[CONTINUE_POINTER]
    PUSH DE
    LD HL,[CONTINUE_LINE]
    LD A,[DE]
    LD C,A
    EXX
    POP DE
    LD A,D
    OR E
    JP Z,CANT_CONTINUE
    DEC DE
    JP EXECUTE_NEXT
CANT_CONTINUE_ALTERNATE:
    EXX
CANT_CONTINUE:
    LD A,$15
    JP REPORT_ERROR
;; The handler of each statement, by token from 1: EXECUTE_STATEMENT indexes STATEMENT_HANDLERS - 2.
STATEMENT_HANDLERS:
    .word STMT_LET                ; $01 LET
    .word STMT_GOSUB              ; $02 GOSUB
    .word STMT_GOTO               ; $03 GOTO
    .word STMT_INPUT              ; $04 INPUT
    .word STMT_LET                ; $05 LET
    .word STMT_NEXT               ; $06 NEXT
    .word STMT_PRINT              ; $07 ?
    .word STMT_READ               ; $08 READ
    .word STMT_REM                ; $09 REM
    .word STMT_FOR                ; $0A FOR
    .word STMT_IF                 ; $0B IF
    .word STMT_REM                ; $0C DATA
    .word STMT_DIM                ; $0D DIM
    .word STMT_ON                 ; $0E ON
    .word STMT_ONERR              ; $0F ONERR
    .word STMT_STOP               ; $10 STOP
    .word STMT_RETURN             ; $11 RETURN
    .word STMT_END                ; $12 END
    .word STMT_DEF                ; $13 DEF
    .word STMT_CLEAR              ; $14 CLEAR
    .word STMT_RESUME             ; $15 RESUME
    .word STMT_NEW                ; $16 NEW
    .word STMT_POP                ; $17 POP
    .word STMT_RUN                ; $18 RUN
    .word STMT_LIST               ; $19 LIST
    .word STMT_TRACE              ; $1A TRACE
    .word STMT_NOTRACE            ; $1B NOTRACE
    .word STMT_DEL                ; $1C DEL
    .word STMT_CALL               ; $1D CALL
    .word STMT_CONT               ; $1E CONT
    .word STMT_CLRERR             ; $1F CLRERR
    .word STMT_GET                ; $20 GET
    .word STMT_POKE               ; $21 POKE
    .word STMT_RESTORE            ; $22 RESTORE
    .word STMT_HOME               ; $23 HOME
    .word STMT_DRAW               ; $24 DRAW
    .word STMT_XDRAW              ; $25 XDRAW
    .word STMT_FLASH              ; $26 FLASH
    .word STMT_INVERSE            ; $27 INVERSE
    .word STMT_NORMAL             ; $28 NORMAL
    .word STMT_TEXT               ; $29 TEXT
    .word STMT_GR                 ; $2A GR
    .word STMT_HGR                ; $2B HGR
    .word STMT_HGR2               ; $2C HGR2
    .word STMT_HLIN               ; $2D HLIN
    .word STMT_VLIN               ; $2E VLIN
    .word STMT_HPLOT              ; $2F HPLOT
    .word STMT_PLOT               ; $30 PLOT
    .word STMT_HTAB               ; $31 HTAB
    .word STMT_VTAB               ; $32 VTAB
    .word STMT_SHLOAD             ; $33 SHLOAD
    .word STMT_RECALL             ; $34 RECALL
    .word STMT_STORE              ; $35 STORE
    .word STMT_WAIT               ; $36 WAIT
    .word STMT_SPEED              ; $37 SPEED
    .word STMT_ROT                ; $38 ROT
    .word STMT_SCALE              ; $39 SCALE
    .word STMT_COLOR              ; $3A COLOR
    .word STMT_HCOLOR             ; $3B HCOLOR
    .word STMT_IN                 ; $3C IN
    .word STMT_PR                 ; $3D PR
    .word STMT_HIMEM              ; $3E HIMEM
    .word STMT_LOMEM              ; $3F LOMEM
    .word STMT_BREAK              ; $40 BREAK
    .word STMT_NOBREAK            ; $41 NOBREAK
    .word STMT_AMPERSAND          ; $42 &
NEXT_VARIABLE:
    EXX
    DEC C
    EXX
    INC DE
VARIABLE_FAC:
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
VARIABLE_ARG:
    SCF
    EX AF,AF'
    EX DE,HL
    LD A,[HL]
    AND $03
    LD B,A
    INC HL
    LD C,[HL]
    INC HL
    LD D,$00
    LD E,[HL]
    ADD HL,DE
    EX DE,HL
    LD A,L
    EXX
    INC A
    SUB C
    CPL
    LD C,A
    EXX
    LD H,B
    LD L,C
    ADD HL,BC
    ADD HL,HL
    ADD HL,BC
    LD BC,[SYMBOL_TABLE]
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC B
    DEC B
    JR Z,VARIABLE_NEW
    AND $FC
    JR NZ,VARIABLE_NOT_REAL
VARIABLE_DISPATCH_FIRST:
    POP HL
VARIABLE_DISPATCH:
    EX AF,AF'
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX AF,AF'
    JP [HL]
VARIABLE_NOT_REAL:
    JP M,VARIABLE_FUNCTION
    BIT 3,A
    JP NZ,ARRAY_ELEMENT
    BIT 5,A
VARIABLE_STRING_OR_INTEGER:
    DEC HL
VARIABLE_ADDRESS:
    LD B,H
    LD C,L
VARIABLE_SKIP_REAL:
    POP HL
    INC HL
    INC HL
VARIABLE_PICK:
    JR Z,VARIABLE_DISPATCH
    INC HL
    INC HL
    JR VARIABLE_DISPATCH
VARIABLE_FUNCTION:
    POP HL
    PUSH BC
    LD BC,$0006
    ADD HL,BC
    POP BC
    BIT 6,A
    JR VARIABLE_PICK
VARIABLE_NEW:
    AND $FC
    JR NZ,VARIABLE_NEW_NOT_REAL
    PUSH HL
    LD HL,$0005
    CALL CHECK_MEMORY
    LD HL,[VARIABLES_BOTTOM]
    LD [HL],$00
    DEC HL
    DEC HL
    DEC HL
    DEC HL
    LD B,H
    LD C,L
    DEC HL
    LD [VARIABLES_BOTTOM],HL
    POP HL
    LD [HL],B
    DEC HL
    LD [HL],C
    XOR A
    JR VARIABLE_DISPATCH_FIRST
VARIABLE_NEW_NOT_REAL:
    JP M,VARIABLE_FUNCTION
    BIT 3,A
    JR NZ,AUTOMATIC_DIM
    BIT 5,A
    JR Z,VARIABLE_STRING_OR_INTEGER
    LD BC,EMPTY_STRING
    LD [HL],B
    DEC HL
    LD [HL],C
    JR VARIABLE_ADDRESS
SYMBOL_ENTRY:
    EX DE,HL
    LD A,[HL]
    AND $03
    LD B,A
    INC HL
    LD C,[HL]
    INC HL
    LD D,$00
    LD E,[HL]
    ADD HL,DE
    EX DE,HL
    LD A,L
    EXX
    INC A
    SUB C
    CPL
    LD C,A
    EXX
    LD H,B
    LD L,C
    ADD HL,BC
    ADD HL,HL
    ADD HL,BC
    LD BC,[SYMBOL_TABLE]
    ADD HL,BC
    RET
AUTOMATIC_DIM:
    PUSH DE
    PUSH HL
    PUSH AF
    CALL COUNT_SUBSCRIPTS
    POP AF
    LD B,C
    LD HL,$0001
    LD DE,$000B
AUTOMATIC_DIM_SIZE:
    CALL MULTIPLY_WORDS
    JP C,OUT_OF_MEMORY_ERROR
    CALL CHECK_STACK
    PUSH DE
    DJNZ AUTOMATIC_DIM_SIZE
    LD E,A
    AND $30
    LD A,E
    LD DE,$0002
    JR NZ,AUTOMATIC_DIM_ALLOCATE
    LD DE,$0005
AUTOMATIC_DIM_ALLOCATE:
    CALL MULTIPLY_WORDS
    JP C,OUT_OF_MEMORY_ERROR
    CALL ALLOCATE_ARRAY
    POP HL
    LD [HL],B
    DEC HL
    LD [HL],C
    POP DE
ARRAY_ELEMENT:
    PUSH AF
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B7
    JP NZ,ARRAY_SYNTAX_ERROR
    EX AF,AF'
    JR C,ARRAY_ELEMENT_ARG
    CALL SUBSCRIPTS
ARRAY_ELEMENT_OFFSET:
    POP AF
    PUSH DE
    LD D,A
    EX AF,AF'
    LD A,D
    AND $30
    LD D,H
    LD E,L
    JP NZ,ARRAY_ELEMENT_ADDRESS
    ADD HL,DE
    ADD HL,HL
ARRAY_ELEMENT_ADDRESS:
    ADD HL,DE
    ADD HL,BC
    LD B,H
    LD C,L
    POP DE
    JR NZ,ARRAY_ELEMENT_NOT_REAL
    EX AF,AF'
    JP VARIABLE_DISPATCH_FIRST
ARRAY_ELEMENT_NOT_REAL:
    EX AF,AF'
    BIT 5,A
    JP VARIABLE_SKIP_REAL
ARRAY_ELEMENT_ARG:
    CALL PUSH_VALUE
    CALL SUBSCRIPTS
    LD [SAVED_DE],HL
    CALL POP_VALUE
    LD HL,[SAVED_DE]
    JR ARRAY_ELEMENT_OFFSET
SUBSCRIPTS:
    LD HL,$0000
    PUSH HL
    LD H,B
    LD L,C
    LD B,[HL]
    INC HL
    JP SUBSCRIPT
NEXT_SUBSCRIPT:
    EX [SP],HL
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B9
    JR NZ,ARRAY_SYNTAX_ERROR
SUBSCRIPT:
    PUSH BC
    PUSH HL
    CALL EVALUATE
    JR NC,ARRAY_SYNTAX_ERROR
    OR A
    JR NZ,ARRAY_SYNTAX_ERROR
    POP HL
    POP BC
    LD C,E
    LD A,D
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL
    CALL MULTIPLY_WORDS
    JR C,BAD_SUBSCRIPT_ERROR
    PUSH HL
    PUSH AF
    CALL FAC_TO_INTEGER
    JR C,BAD_SUBSCRIPT_ERROR
    POP AF
    INC H
    DEC H
    JP M,BAD_SUBSCRIPT_ERROR
    EX DE,HL
    DEC HL
    SBC HL,DE
    JR C,BAD_SUBSCRIPT_ERROR
    POP HL
    ADD HL,DE
    LD D,A
    LD E,C
    DJNZ NEXT_SUBSCRIPT
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    POP BC
    RET Z
ARRAY_SYNTAX_ERROR:
    LD A,$01
    .byte $21                       ; LD HL,: skips the two bytes below
BAD_SUBSCRIPT_ERROR:
    LD A,$09
    JP REPORT_ERROR
DIM_NEXT:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B9
    JR NZ,ARRAY_SYNTAX_ERROR
;; Runs the DIM statement (token $0D).
STMT_DIM:
    EXX
    DEC C
    EXX
    INC DE
    CALL SYMBOL_ENTRY
    LD B,[HL]
    INC HL
    LD A,[HL]
    INC HL
    OR [HL]
    JP NZ,REDIMENSIONED_ARRAY_ERROR
    OR B
    JP M,INCORRECT_FUNCTION_ERROR
    DEC HL
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B7
    JR NZ,ARRAY_SYNTAX_ERROR
    LD HL,$0001
    LD C,$00
DIM_SIZE:
    PUSH BC
    PUSH HL
    CALL EVALUATE
    POP HL
    POP BC
    JR NC,BAD_SUBSCRIPT_ERROR
    OR A
    JR NZ,BAD_SUBSCRIPT_ERROR
    CALL CHECK_STACK
    PUSH DE
    EX DE,HL
    CALL FAC_TO_INTEGER
    EX DE,HL
    JR C,BAD_SUBSCRIPT_ERROR
    INC D
    DEC D
    JP M,BAD_SUBSCRIPT_ERROR
    INC DE
    CALL MULTIPLY_WORDS
    JP C,OUT_OF_MEMORY_ERROR
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    INC C
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B9
    JP Z,DIM_SIZE
    CP $B8
    JR NZ,ARRAY_SYNTAX_ERROR
    LD A,B
    PUSH DE
    LD E,A
    AND $30
    LD A,E
    LD DE,$0002
    JR NZ,DIM_ALLOCATE
    LD DE,$0005
DIM_ALLOCATE:
    CALL MULTIPLY_WORDS
    JP C,OUT_OF_MEMORY_ERROR
    POP DE
    CALL ALLOCATE_ARRAY
    POP HL
    LD [HL],C
    INC HL
    LD [HL],B
    EXX
    LD A,C
    EXX
    OR A
    RET Z
    JP DIM_NEXT
MULTIPLY_WORDS:
    PUSH DE
    PUSH BC
    PUSH AF
    LD C,H
    LD A,L
    LD HL,$0000
    LD B,$10
MULTIPLY_WORDS_BIT:
    SRL C
    RRA
    JP NC,MULTIPLY_WORDS_SHIFT
    ADD HL,DE
    JR C,MULTIPLY_WORDS_DONE
MULTIPLY_WORDS_SHIFT:
    EX DE,HL
    ADD HL,HL
    EX DE,HL
    DJNZ MULTIPLY_WORDS_BIT
    LD A,H
    RLA
MULTIPLY_WORDS_DONE:
    POP BC
    LD A,B
    POP BC
    POP DE
    RET
ALLOCATE_ARRAY:
    EX [SP],HL
    LD [SAVED_RETURN],HL
    LD [SAVED_DE],DE
    POP HL
    LD B,C
    PUSH BC
    PUSH AF
    LD A,C
    SCF
    ADC A,A
    LD C,A
    LD B,$00
    ADD HL,BC
    CALL CHECK_MEMORY
    OR A
    SBC HL,BC
    POP AF
    BIT 5,A
    LD B,H
    LD C,L
    LD HL,[VARIABLES_BOTTOM]
    LD DE,$0000
    JR Z,ALLOCATE_ARRAY_CLEAR
    LD DE,EMPTY_STRING
ALLOCATE_ARRAY_CLEAR:
    LD [HL],D
    CPD
    JP PO,ALLOCATE_ARRAY_SIZES
    LD [HL],E
    CPD
    JP PE,ALLOCATE_ARRAY_CLEAR
ALLOCATE_ARRAY_SIZES:
    POP BC
ALLOCATE_ARRAY_SIZE:
    POP DE
    LD [HL],D
    DEC HL
    LD [HL],E
    DEC HL
    DJNZ ALLOCATE_ARRAY_SIZE
    LD [HL],C
    LD B,H
    LD C,L
    DEC HL
    LD [VARIABLES_BOTTOM],HL
    LD DE,[SAVED_DE]
    LD HL,[SAVED_RETURN]
    JP [HL]
COUNT_SUBSCRIPTS:
    LD BC,$0000
    JR COUNT_SUBSCRIPTS_NEXT
COUNT_SUBSCRIPTS_SKIP_NAME:
    INC DE
    LD A,[DE]
    INC DE
    ADD A,E
    LD E,A
    JR NC,COUNT_SUBSCRIPTS_NEXT
    INC D
COUNT_SUBSCRIPTS_NEXT:
    LD A,[DE]
    INC DE
    CP $B9
    JR Z,COUNT_SUBSCRIPTS_COMMA
    CP $B8
    JR Z,COUNT_SUBSCRIPTS_CLOSE
    CP $B7
    JR Z,COUNT_SUBSCRIPTS_OPEN
    CP $8A
    JP C,COUNT_SUBSCRIPTS_NEXT
    JR Z,COUNT_SUBSCRIPTS_SKIP_BYTE
    CP $8B
    JR Z,COUNT_SUBSCRIPTS_SKIP_WORD
    CP $90
    JR C,COUNT_SUBSCRIPTS_SKIP_NAME
    CP $92
    JR Z,COUNT_SUBSCRIPTS_SKIP_NUMBER
    JP NC,COUNT_SUBSCRIPTS_NEXT
    LD A,[DE]
    INC DE
    ADD A,E
    LD E,A
    JP NC,COUNT_SUBSCRIPTS_NEXT
    INC D
    JP COUNT_SUBSCRIPTS_NEXT
COUNT_SUBSCRIPTS_SKIP_NUMBER:
    INC DE
    INC DE
    INC DE
COUNT_SUBSCRIPTS_SKIP_WORD:
    INC DE
COUNT_SUBSCRIPTS_SKIP_BYTE:
    INC DE
    JP COUNT_SUBSCRIPTS_NEXT
COUNT_SUBSCRIPTS_COMMA:
    LD A,B
    DEC A
    JR NZ,COUNT_SUBSCRIPTS_NEXT
    INC C
    JR NZ,COUNT_SUBSCRIPTS_NEXT
    JP ARRAY_SYNTAX_ERROR
COUNT_SUBSCRIPTS_OPEN:
    INC B
    JR NZ,COUNT_SUBSCRIPTS_NEXT
    LD A,$0E
    JP REPORT_ERROR
COUNT_SUBSCRIPTS_CLOSE:
    DEC B
    JR NZ,COUNT_SUBSCRIPTS_NEXT
    INC C
    RET
ALLOCATE_STRING:
    PUSH BC
    PUSH HL
    LD C,A
    LD H,$00
    ADD A,$03
    LD L,A
    JR NC,ALLOCATE_STRING_ROOM
    INC H
ALLOCATE_STRING_ROOM:
    CALL CHECK_MEMORY
    LD A,C
    LD BC,[STRINGS_TOP]
    ADD HL,BC
    LD [STRINGS_TOP],HL
    LD H,B
    LD L,C
    POP BC
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD [HL],A
    DEC HL
    DEC HL
    POP BC
    RET
;; Reports Stack Overflow (error 7) when SP is below $D200.
;; Keeps: BC, DE, HL
CHECK_STACK:
    PUSH HL
    LD HL,$2E00
    ADD HL,SP
    POP HL
    RET C
    LD A,$07
    JP REPORT_ERROR
CHECK_MEMORY:
    PUSH BC
    PUSH HL
    LD BC,[STRINGS_TOP]
    ADD HL,BC
    JP C,CHECK_MEMORY_COLLECT
    LD BC,[VARIABLES_BOTTOM]
    SBC HL,BC
    POP HL
    POP BC
    RET C
    PUSH BC
    PUSH HL
CHECK_MEMORY_COLLECT:
    CALL COLLECT_GARBAGE
    POP HL
    PUSH HL
    LD BC,[STRINGS_TOP]
    ADD HL,BC
    JP C,OUT_OF_MEMORY_ERROR
    LD BC,[VARIABLES_BOTTOM]
    SBC HL,BC
    POP HL
    POP BC
    RET C
    JP OUT_OF_MEMORY_ERROR
LIST_ALL:
    PUSH DE
    CALL PRINT_RETURN
    LD HL,[LINE_INDEX]
    LD BC,[LINE_COUNT]
    JR LIST_ALL_NEXT
LIST_ALL_LINE:
    CALL LIST_LINE
    PUSH BC
    PUSH HL
    CALL CHECK_BREAK
    POP HL
    POP BC
    DEC BC
LIST_ALL_NEXT:
    LD A,B
    OR C
    JR NZ,LIST_ALL_LINE
    POP DE
    RET
LIST_TO:
    EXX
    LD A,C
    EXX
    OR A
    JR Z,LIST_ALL
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CALL GET_LINE_NUMBER_TOKEN
    LD HL,$0000
    JP LIST_RANGE
;; Runs the LIST statement (token $19).
STMT_LIST:
    EXX
    LD A,C
    EXX
    OR A
    JR Z,LIST_ALL
    LD HL,[LINE_COUNT]
    LD A,H
    OR L
    JP Z,STMT_REM
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B9
    JR Z,LIST_TO
    CP $A1
    JR Z,LIST_TO
    CALL GET_LINE_NUMBER_TOKEN
    EXX
    LD A,C
    EXX
    OR A
    JP Z,LIST_ONE
    EXX
    DEC C
    EXX
    INC DE
    LD H,B
    LD L,C
    EXX
    LD A,C
    EXX
    OR A
    JP Z,LIST_FROM
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CALL GET_LINE_NUMBER_TOKEN
LIST_RANGE:
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP Z,LIST_ONE
    RET NC
    LD [LINE_NUMBER],HL
    PUSH BC
    CALL FIND_LINE
    POP BC
    LD [LINE_NUMBER],BC
    PUSH HL
    CALL FIND_LINE
    POP BC
    LD A,L
    LD L,C
    LD C,A
    LD A,H
    LD H,B
    LD B,A
    JP C,LIST_RANGE_START
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JR Z,LIST_ONE_FIND
    DEC BC
    DEC BC
    DEC BC
    DEC BC
LIST_RANGE_START:
    PUSH DE
LIST_RANGE_LINE:
    PUSH BC
    PUSH HL
    CALL CHECK_BREAK
    POP HL
    POP BC
    CALL LIST_LINE
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP C,LIST_RANGE_LINE
    JP Z,LIST_RANGE_LINE
    POP DE
    RET
LIST_ONE:
    LD [LINE_NUMBER],BC
LIST_ONE_FIND:
    CALL FIND_LINE
    RET NC
    PUSH DE
    CALL LIST_LINE
    POP DE
    RET
LIST_FROM:
    LD BC,$FFFF
    JP LIST_RANGE
;; Runs the DEL statement (token $1C).
STMT_DEL:
    EXX
    LD A,C
    EXX
    OR A
    RET Z
    LD HL,[LINE_COUNT]
    LD A,H
    OR L
    JP Z,STMT_REM
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B9
    JP Z,SYNTAX_ERROR
    CP $A1
    JP Z,SYNTAX_ERROR
    CALL GET_LINE_NUMBER_TOKEN
    EXX
    LD A,C
    EXX
    OR A
    JP Z,DEL_ONE
    LD H,B
    LD L,C
    EXX
    DEC C
    LD A,C
    DEC C
    EXX
    OR A
    INC DE
    INC DE
    JP Z,SYNTAX_ERROR
    LD A,[DE]
    CALL GET_LINE_NUMBER_TOKEN
    LD A,B
    LD B,H
    LD H,A
    LD A,C
    LD C,L
    LD L,A
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP Z,DEL_ONE
    RET C
    PUSH DE
    PUSH HL
    PUSH BC
    LD [LINE_NUMBER],HL
    CALL FIND_LINE
    JR NC,DEL_CONTINUE
    JR DEL_LINE
DEL_NEXT:
    PUSH HL
    PUSH BC
    LD [LINE_NUMBER],HL
    CALL FIND_LINE
    LD DE,[LINE_INDEX]
    PUSH HL
    OR A
    SBC HL,DE
    POP HL
    JR Z,DEL_DONE
    DEC HL
    DEC HL
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    EX [SP],HL
    EX DE,HL
    PUSH HL
    OR A
    SBC HL,DE
    POP HL
    EX DE,HL
    EX [SP],HL
    JR C,DEL_DONE
DEL_LINE:
    CALL DELETE_LINE
    LD HL,[LINE_COUNT]
    LD A,H
    OR L
    JR Z,DEL_DONE
DEL_CONTINUE:
    POP BC
    POP HL
    JP DEL_NEXT
DEL_DONE:
    POP BC
    POP HL
    POP DE
    JP WARM_START
DEL_ONE:
    PUSH DE
    LD H,B
    LD L,C
    CALL DELETE_LINE_NUMBER
    POP DE
    JP WARM_START
;; Runs the IF statement (token $0B).
STMT_IF:
    CALL EVALUATE
    OR A
    JP NZ,IF_TRUE
    LD A,[FAC_EXPONENT]
    OR A
    JP Z,IF_FALSE
    DEC A
    JP Z,IF_FALSE
IF_TRUE:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B2
    RET Z
    JP STMT_GOTO
IF_FALSE:
    EXX
    CALL NEXT_LINE
    DEC DE
    RET
PRINT_TAB:
    EXX
    DEC C
    DEC C
    EXX
    INC DE
    INC DE
    CALL GET_BYTE
    CALL CURSOR_COLUMN
    CP L
    JP NC,PRINT_CLOSE
    NEG
    ADD A,L
    LD L,A
    DEC L
    JP NZ,PRINT_SPACES
    JP PRINT_CLOSE
PRINT_SPC:
    EXX
    DEC C
    DEC C
    EXX
    INC DE
    INC DE
    CALL GET_BYTE
    OR L
    JR Z,PRINT_CLOSE
PRINT_SPACES:
    LD A,$20
PRINT_SPACES_NEXT:
    CALL PRINT_CHARACTER
    DEC L
    JR NZ,PRINT_SPACES_NEXT
PRINT_CLOSE:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    JP Z,PRINT_SEPARATOR
    JP SYNTAX_ERROR
PRINT_ITEM:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B9
    JP Z,PRINT_COMMA
    CP $BA
    JP Z,PRINT_SEPARATOR
    CP $8C
    JP NZ,PRINT_EXPRESSION
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    OR A
    JP Z,PRINT_SPC
    DEC A
    JP Z,PRINT_TAB
    EXX
    INC C
    EXX
    DEC DE
PRINT_EXPRESSION:
    EXX
    INC C
    EXX
    DEC DE
    CALL EVALUATE
    JP NC,PRINT_ITEM
    OR A
    JP NZ,PRINT_STRING_VALUE
    CALL PRINT_NUMBER_FAC
;; Runs the PRINT statement (token $07).
STMT_PRINT:
    EXX
    LD A,C
    EXX
    OR A
    JP NZ,PRINT_ITEM
    JP PRINT_RETURN
PRINT_STRING_VALUE:
    LD HL,[FAC]
    INC HL
    INC HL
    CALL PRINT_COUNTED
    JP STMT_PRINT
PRINT_COMMA:
    CALL CURSOR_COLUMN
    AND $0F
    SUB $10
    LD C,A
    LD A,$20
PRINT_COMMA_SPACE:
    CALL PRINT_CHARACTER
    INC C
    JP NZ,PRINT_COMMA_SPACE
PRINT_SEPARATOR:
    EXX
    LD A,C
    EXX
    OR A
    JP NZ,PRINT_ITEM
    RET
STACK_BOTTOM:
    LD HL,STACK_BOTTOM
    PUSH HL
    LD IX,$0000
    ADD IX,SP
    PUSH IX
    POP IY
    .byte $01                       ; LD BC,: skips the two bytes below
ILLEGAL_MODE_ERROR:
    LD A,$11
    .byte $01                       ; LD BC,: skips the two bytes below
DIVIDE_BY_ZERO_ERROR:
    LD A,$0B
    .byte $01                       ; LD BC,: skips the two bytes below
OVERFLOW_ERROR:
    LD A,$05
    .byte $01                       ; LD BC,: skips the two bytes below
REDIMENSIONED_ARRAY_ERROR:
    LD A,$0A
    .byte $01                       ; LD BC,: skips the two bytes below
OUT_OF_MEMORY_ERROR:
    LD A,$06
    .byte $01                       ; LD BC,: skips the two bytes below
OUT_OF_DATA_ERROR:
    LD A,$03
    .byte $01                       ; LD BC,: skips the two bytes below
UNDEFINED_FUNCTION_ERROR:
    LD A,$0F
    .byte $01                       ; LD BC,: skips the two bytes below
ILLEGAL_QUANTITY_ERROR:
    LD A,$04
    .byte $01                       ; LD BC,: skips the two bytes below
TYPE_MISMATCH_ERROR:
    LD A,$0C
    .byte $01                       ; LD BC,: skips the two bytes below
INCORRECT_FUNCTION_ERROR:
    LD A,$10
    .byte $01                       ; LD BC,: skips the two bytes below
STRING_TOO_LONG_ERROR:
    LD A,$0D
    .byte $01
;; Reports error 1, Syntax.
SYNTAX_ERROR:
    LD A,$01
;; Reports error A. Keeps its number in ERROR_NUMBER and where it happened in CONTINUE_POINTER and CONTINUE_LINE,
;; then goes to the ONERR handler if one is set and the error is below $14; otherwise closes the files and
;; prints ? and the error's message from ERROR_MESSAGES.
;; In: A = the error number, an index into ERROR_MESSAGES
REPORT_ERROR:
    LD [ERROR_NUMBER],A
    EXX
    LD [CONTINUE_POINTER],DE
    LD [CONTINUE_LINE],HL
    SET 2,B
    EXX
    CP $14
    JR NC,PRINT_ERROR
;; An error ONERR can take: every error below $14, Break ($13) among them. STOP ($14) and Can't Continue ($15)
;; go straight to PRINT_ERROR.
REPORT_TRAPPABLE_ERROR:
    EXX
    BIT 0,B
    EXX
    JP NZ,GOTO_ERROR_HANDLER
PRINT_ERROR:
    CALL RESET_HOOKS_AND_FILES
    CALL PRINT_RETURN
    LD A,$3F
    CALL PRINT_CHARACTER
    LD A,[ERROR_NUMBER]
    CP $13
    JR NZ,PRINT_ERROR_MESSAGE
    LD A,$14
    LD [ERROR_NUMBER],A
PRINT_ERROR_MESSAGE:
    LD B,A
    LD HL,ERROR_MESSAGES
    OR A
    JR Z,PRINT_ERROR_TEXT
PRINT_ERROR_FIND:
    LD A,[HL]
    INC HL
    ADD A,L
    LD L,A
    JR NC,PRINT_ERROR_NEXT
    INC H
PRINT_ERROR_NEXT:
    DJNZ PRINT_ERROR_FIND
PRINT_ERROR_TEXT:
    CALL PRINT_COUNTED
    LD A,[ERROR_NUMBER]
    CP $14
    JR NC,PRINT_ERROR_LINE
    LD HL,ERROR_TEXT
    CALL PRINT_COUNTED
PRINT_ERROR_LINE:
    EXX
    BIT 6,B
    EXX
    JR Z,PRINT_ERROR_DONE
    LD HL,IN_TEXT
    CALL PRINT_COUNTED
    EXX
    PUSH HL
    EXX
    POP HL
    DEC HL
    DEC HL
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    CALL PRINT_DECIMAL
PRINT_ERROR_DONE:
    CALL PRINT_RETURN
    LD HL,$0000
    LD [FAC],HL
    LD [ARG],HL
    LD A,[ERROR_NUMBER]
    CP $14
    JP NZ,WARM_START
    EXX
    RES 2,B
    EXX
    JP COMMAND_LOOP
GOTO_ERROR_HANDLER:
    EXX
    SET 1,B
    EXX
    LD BC,EXECUTE_NEXT
    PUSH BC
    LD BC,[ONERR_LINE]
    JP GOTO_LINE
ERROR_TEXT:
    .byte 6, " Error"
IN_TEXT:
    .byte 4, " In "
;; Runs the CLRERR statement (token $1F).
STMT_CLRERR:
    EXX
    RES 0,B
    EXX
    RET
;; Runs the ONERR statement (token $0F).
STMT_ONERR:
    EXX
    BIT 6,B
    JR Z,ONERR_IMMEDIATE
    DEC C
    DEC C
    EXX
    INC DE
    INC DE
    LD A,[DE]
    CALL GET_LINE_NUMBER_TOKEN
    LD [ONERR_LINE],BC
    EXX
    SET 0,B
    EXX
    RET
ONERR_IMMEDIATE:
    EXX
    JP ILLEGAL_MODE_ERROR
;; Runs the CLEAR statement (token $14).
STMT_CLEAR:
    CALL STMT_RESTORE
CLEAR_VARIABLES:
    LD HL,[LINE_INDEX]
    DEC HL
    LD [VARIABLES_BOTTOM],HL
    LD HL,[SYMBOL_TABLE]
    INC HL
    LD BC,$0091
    ADD HL,BC
    LD BC,[SYMBOL_COUNT]
    LD A,B
    OR A
    JR NZ,CLEAR_VARIABLES_COUNT
    LD A,$1D
    CP C
    JR Z,CLEAR_VARIABLES_ARRAYS
CLEAR_VARIABLES_COUNT:
    NEG
    ADD A,C
    LD C,A
    JR C,CLEAR_VARIABLES_SYMBOLS
    DEC B
CLEAR_VARIABLES_SYMBOLS:
    XOR A
    PUSH DE
    LD D,A
    LD E,$03
CLEAR_VARIABLES_SYMBOL:
    LD [HL],A
    INC HL
    LD [HL],A
    CPI
    ADD HL,DE
    JP PE,CLEAR_VARIABLES_SYMBOL
    POP DE
CLEAR_VARIABLES_ARRAYS:
    DEC HL
    LD A,[ARRAYS_START]
    CP L
    JR NZ,CLEAR_VARIABLES_MOVE
    LD A,[ARRAYS_START + 1]
    CP H
    JR Z,CLEAR_VARIABLES_STRINGS
CLEAR_VARIABLES_MOVE:
    PUSH DE
    LD D,H
    LD E,L
    LD BC,[ARRAYS_START]
    PUSH BC
    LD [ARRAYS_START],HL
    LD HL,[ARRAYS_END]
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    POP HL
    LDIR
    LD [ARRAYS_END],DE
    POP DE
CLEAR_VARIABLES_STRINGS:
    LD HL,[ARRAYS_END]
    LD [STRINGS_START],HL
    LD [STRINGS_TOP],HL
    RET
;; Runs the DEF statement (token $13).
STMT_DEF:
    EXX
    DEC C
    BIT 6,B
    EXX
    INC DE
    JP Z,ILLEGAL_MODE_ERROR
    CALL SYMBOL_ENTRY
    LD A,[HL]
    AND $30
    JP NZ,SYNTAX_ERROR
    INC HL
    PUSH HL
    LD HL,SYNTAX_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B7
    RET NZ
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    SUB $8C
    CP $04
    RET NC
    CALL SYMBOL_ENTRY
    LD A,[HL]
    AND $FC
    RET NZ
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    RET NZ
    POP HL
    POP HL
    EXX
    PUSH DE
    EXX
    POP BC
    LD [HL],C
    INC HL
    LD [HL],B
    JP STMT_REM
;; Runs the RESUME statement (token $15).
STMT_RESUME:
    EXX
    BIT 6,B
    JR Z,RESUME_IMMEDIATE
    BIT 1,B
    JR Z,RESUME_NO_ERROR
    RES 1,B
    LD HL,[CONTINUE_LINE]
    EXX
    LD DE,[CONTINUE_POINTER]
    DEC DE
    RET
RESUME_NO_ERROR:
    EXX
    JP SYNTAX_ERROR
RESUME_IMMEDIATE:
    EXX
    JP ILLEGAL_MODE_ERROR
;; Runs the GOTO statement (token $03).
STMT_GOTO:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CALL GET_LINE_NUMBER_TOKEN
GOTO_LINE:
    LD [LINE_NUMBER],BC
    CALL FIND_LINE
    JP NC,UNDEFINED_STATEMENT_ERROR
    PUSH HL
    EXX
    POP HL
    SET 6,B
    CALL NEXT_LINE
    DEC DE
    RET
GOSUB_NO_LINE:
    POP HL
    POP HL
    POP IX
    POP IY
UNDEFINED_STATEMENT_ERROR:
    LD A,$08
    JP REPORT_ERROR
;; Runs the ON statement (token $0E).
STMT_ON:
    CALL GET_BYTE
    LD A,L
    OR A
    JP Z,STMT_REM
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $AE
    JP NZ,ON_GOSUB_NEXT
ON_GOTO_NEXT:
    LD A,L
    DEC A
    JP Z,STMT_GOTO
    DEC L
ON_GOTO_SKIP:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    RET Z
    CP $B9
    JP NZ,ON_GOTO_SKIP
    JP ON_GOTO_NEXT
;; Runs the REM statement (token $09).
STMT_REM:
    EXX
    LD A,C
    EXX
    ADD A,E
    LD E,A
    RET NC
    INC D
    RET
;; Runs the GOSUB statement (token $02).
STMT_GOSUB:
    CALL CHECK_STACK
    PUSH IY
    PUSH IX
    EXX
    PUSH HL
    EXX
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CALL GET_LINE_NUMBER_TOKEN
GOSUB_LINE:
    PUSH DE
    LD [LINE_NUMBER],BC
    CALL FIND_LINE
    JP NC,GOSUB_NO_LINE
    LD DE,GOSUB_FRAME
    PUSH DE
    LD IX,$0000
    ADD IX,SP
    PUSH HL
    EXX
    POP HL
    SET 6,B
    CALL NEXT_LINE
    JP EXECUTE_STATEMENT
;; Runs the RETURN statement (token $11).
STMT_RETURN:
    LD SP,IX
    LD A,$02
    RET
GOSUB_FRAME:
    POP DE
    EXX
    SET 6,B
    POP HL
    EXX
    POP IX
    POP IY
    RET
;; Runs the POP statement (token $17).
STMT_POP:
    LD SP,IX
    POP HL
    LD BC,GOSUB_FRAME
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JR NZ,POP_WITHOUT_GOSUB
    POP HL
    POP HL
    POP IX
    POP IY
    RET
POP_WITHOUT_GOSUB:
    LD A,$02
    JP [HL]
ON_GOSUB_NEXT:
    LD A,L
    DEC A
    JP Z,ON_GOSUB_LINE
    DEC L
ON_GOSUB_SKIP:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    RET Z
    CP $B9
    JP NZ,ON_GOSUB_SKIP
    JP ON_GOSUB_NEXT
ON_GOSUB_LINE:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CALL GET_LINE_NUMBER_TOKEN
    CALL STMT_REM
    PUSH IY
    PUSH IX
    EXX
    PUSH HL
    EXX
    JP GOSUB_LINE
;; Runs the FOR statement (token $0A).
STMT_FOR:
    CALL CHECK_STACK
    PUSH IX
    PUSH IY
    CALL NEXT_VARIABLE
    .word $2181
    .word SYNTAX_ERROR
    .word SYNTAX_ERROR
    .word SYNTAX_ERROR
    .word SYNTAX_ERROR
    OR A
    JP NZ,SYNTAX_ERROR
    PUSH BC
    PUSH BC
    PUSH IY
    POP HL
    PUSH IX
    POP BC
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP NC,FOR_NEW_FRAME
FOR_FIND_FRAME:
    LD BC,$0010
    ADD HL,BC
    POP BC
    PUSH BC
    INC HL
    LD A,B
    CP [HL]
    DEC HL
    JR NZ,FOR_NEXT_FRAME
    LD A,C
    CP [HL]
    JP NZ,FOR_NEXT_FRAME
    LD SP,HL
    POP BC
    PUSH BC
    PUSH BC
    JP FOR_NEW_FRAME
FOR_NEXT_FRAME:
    INC HL
    INC HL
    LD C,[HL]
    INC HL
    LD A,[HL]
    INC HL
    INC HL
    CP [HL]
    DEC HL
    JR NZ,FOR_FRAME_BELOW
    LD A,C
    CP [HL]
FOR_FRAME_BELOW:
    JR NC,FOR_NEW_FRAME
    DEC HL
    LD A,[HL]
    DEC HL
    LD L,[HL]
    LD H,A
    JP FOR_FIND_FRAME
FOR_NEW_FRAME:
    EXX
    DEC C
    EXX
    INC DE
    CALL EVALUATE
    POP HL
    LD BC,[FAC]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD BC,[FAC + 2]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD A,[FAC_EXPONENT]
    LD [HL],A
    EXX
    DEC C
    EXX
    INC DE
    CALL EVALUATE
    LD HL,[FAC_SIGN]
    PUSH HL
    LD HL,[FAC + 1]
    PUSH HL
    LD A,[FAC]
    PUSH AF
    INC SP
    EXX
    LD A,C
    EXX
    OR A
    JP Z,FOR_STEP_ONE
    EXX
    DEC C
    EXX
    INC DE
    CALL EVALUATE
    LD HL,[FAC_SIGN]
    PUSH HL
    LD HL,[FAC + 1]
    PUSH HL
    LD A,[FAC]
    PUSH AF
FOR_PUSH_FRAME:
    INC SP
    EXX
    PUSH HL
    SET 5,B
    EXX
    PUSH DE
    LD HL,FOR_FRAME
    PUSH HL
    LD IY,$0000
    ADD IY,SP
    JP EXECUTE_NEXT
FOR_STEP_ONE:
    LD BC,$8100
    PUSH BC
    LD B,$00
    PUSH BC
    PUSH BC
    JP FOR_PUSH_FRAME
NEXT_SYNTAX_ERROR:
    EXX
    JP SYNTAX_ERROR
FOR_FRAME:
    EXX
    LD A,B
    AND $60
    JR Z,NEXT_SYNTAX_ERROR
    LD A,C
    EXX
    OR A
    JP Z,FOR_FRAME_ANY
    PUSH DE
    EXX
    PUSH BC
    EXX
    CALL NEXT_VARIABLE
    .word $224E
    .word SYNTAX_ERROR
    .word SYNTAX_ERROR
    .word SYNTAX_ERROR
    .word SYNTAX_ERROR
    OR A
    JP NZ,SYNTAX_ERROR
    LD A,[IY+$11]
    CP B
    JR NZ,FOR_FRAME_OTHER_VARIABLE
    LD A,[IY+$10]
    CP C
    JR Z,FOR_FRAME_VARIABLE
FOR_FRAME_OTHER_VARIABLE:
    EXX
    POP BC
    EXX
    POP DE
    LD HL,$0010
    ADD HL,SP
    LD SP,HL
    POP IY
    POP IX
;; Runs the NEXT statement (token $06).
STMT_NEXT:
    LD SP,IY
    LD A,$00
    RET
FOR_FRAME_VARIABLE:
    LD H,B
    LD L,C
    POP BC
    POP BC
    JR FOR_FRAME_STEP
FOR_FRAME_ANY:
    LD HL,$000E
    ADD HL,SP
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
FOR_FRAME_STEP:
    PUSH DE
    PUSH HL
    LD DE,FAC
    LDI
    LDI
    LDI
    LDI
    LDI
    LD HL,$0008
    ADD HL,SP
    LD DE,ARG
    LDI
    LDI
    LDI
    LDI
    LDI
    EX [SP],HL
    PUSH HL
    CALL FADD
    POP DE
    LD HL,FAC
    LDI
    LDI
    LDI
    LDI
    LDI
    POP HL
    LD DE,ARG
    LDI
    LDI
    LDI
    LDI
    LDI
    CALL FCOMP
    POP DE
    PUSH AF
    BIT 7,[IY+$09]
    JR NZ,FOR_FRAME_DOWN
    POP AF
    JR Z,FOR_FRAME_LOOP
    JR NC,FOR_FRAME_DONE
FOR_FRAME_LOOP:
    POP DE
    EXX
    POP HL
    INC HL
    LD A,H
    OR L
    DEC HL
    JR Z,FOR_FRAME_CONTINUE
    SET 6,B
FOR_FRAME_CONTINUE:
    PUSH HL
    EXX
    PUSH DE
    LD HL,FOR_FRAME
    PUSH HL
    JP EXECUTE_NEXT
FOR_FRAME_DOWN:
    POP AF
    JP NC,FOR_FRAME_LOOP
FOR_FRAME_DONE:
    LD HL,$0010
    ADD HL,SP
    LD SP,HL
    POP IY
    POP IX
    EXX
    LD A,C
    EXX
    OR A
    RET Z
    EXX
    DEC C
    EXX
    INC DE
    JP STMT_NEXT
;; Runs the INPUT statement (token $04).
STMT_INPUT:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $91
    JP NZ,INPUT_NO_PROMPT
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    LD H,D
    LD L,E
    CALL PRINT_COUNTED
    LD A,[HL]
    EXX
    NEG
    ADD A,C
    LD C,A
    EXX
    LD A,[HL]
    ADD A,E
    LD E,A
    JP NC,INPUT_PROMPT_DONE
    INC D
INPUT_PROMPT_DONE:
    EXX
    DEC C
    EXX
    INC DE
    JP INPUT_STATEMENT_LINE
INPUT_NO_PROMPT:
    EXX
    INC C
    EXX
    DEC DE
INPUT_QUESTION:
    LD A,$3F
    CALL PRINT_CHARACTER
INPUT_STATEMENT_LINE:
    PUSH DE
    CALL INPUT_LINE
    LD B,D
    LD C,E
    LD A,[DE]
    OR A
    JP Z,INPUT_ITEMS
    INC DE
    LD A,[DE]
    PUSH HL
    LD HL,BREAK_KEY
    CP [HL]
    POP HL
    JP Z,BREAK_ERROR
INPUT_ITEMS:
    POP DE
    LD A,[BC]
    INC BC
    OR A
    JR Z,INPUT_ITEM
    JR INPUT_MORE
INPUT_NEXT_ITEM:
    LD A,[BC]
    OR A
    JP Z,INPUT_QUESTION
INPUT_MORE:
    SCF
INPUT_ITEM:
    PUSH BC
    PUSH AF
    LD [INPUT_STATEMENT],DE
    EXX
    LD A,C
    EXX
    LD [INPUT_STATEMENT_LEFT],A
    CALL NEXT_VARIABLE
    .word INPUT_REAL
    .word INPUT_INTEGER
    .word INPUT_STRING
    .word INCORRECT_FUNCTION_ERROR
    .word INCORRECT_FUNCTION_ERROR
INPUT_REAL:
    POP AF
    POP HL
    JP NC,INPUT_BAD
    PUSH DE
    LD D,H
    LD E,L
INPUT_REAL_SPACES:
    LD A,[DE]
    CP $20
    JP NZ,INPUT_REAL_VALUE
    INC DE
    JP INPUT_REAL_SPACES
INPUT_REAL_VALUE:
    PUSH BC
    CALL STRING_TO_FLOAT
    POP HL
    JP C,ILLEGAL_QUANTITY_ERROR
    LD B,D
    LD C,E
    LD DE,[FAC]
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD DE,[FAC + 2]
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD A,[FAC_EXPONENT]
    LD [HL],A
    POP DE
INPUT_AFTER_ITEM:
    LD A,[BC]
    CP $2C
    JR Z,INPUT_COMMA
    OR A
    JP Z,INPUT_END_OF_LINE
    CP $20
    JP NZ,INPUT_BAD
    INC BC
    JP INPUT_AFTER_ITEM
INPUT_END_OF_LINE:
    EXX
    LD A,C
    EXX
    OR A
    RET Z
    EXX
    DEC C
    EXX
    INC DE
    JP INPUT_QUESTION
INPUT_COMMA:
    INC BC
    EXX
    LD A,C
    EXX
    OR A
    JR Z,INPUT_EXTRA
    EXX
    DEC C
    EXX
    INC DE
    JP INPUT_NEXT_ITEM
INPUT_EXTRA:
    LD HL,EXTRA_IGNORED_TEXT
    CALL PRINT_COUNTED
    CALL PRINT_RETURN
    RET
INPUT_BAD_POPPED:
    POP DE
INPUT_BAD:
    EXX
    BIT 0,B
    EXX
    JR NZ,INPUT_BAD_ERROR
    LD HL,REENTER_TEXT
    CALL PRINT_COUNTED
    LD DE,[INPUT_STATEMENT]
    LD A,[INPUT_STATEMENT_LEFT]
    EXX
    LD C,A
    EXX
    CALL PRINT_RETURN
    JP INPUT_QUESTION
INPUT_BAD_ERROR:
    LD A,$12
    JP REPORT_ERROR
EXTRA_IGNORED_TEXT:
    .byte 14, "?Extra Ignored"
REENTER_TEXT:
    .byte 8, "?Reenter"
INPUT_STRING:
    POP AF
    POP HL
    PUSH BC
    JR NC,INPUT_STRING_EMPTY
INPUT_STRING_SPACES:
    LD A,[HL]
    CP $20
    JR NZ,INPUT_STRING_START
    INC HL
    JP INPUT_STRING_SPACES
INPUT_STRING_EMPTY:
    LD [INPUT_POINTER],DE
    LD D,H
    LD E,L
    JR INPUT_STRING_STORE
INPUT_STRING_START:
    OR A
    JR Z,INPUT_STRING_EMPTY
    CP $22
    JP Z,INPUT_STRING_QUOTED
    PUSH HL
    .byte $3E                       ; LD A,: skips the byte below
INPUT_STRING_UNQUOTED:
    INC HL
    LD A,[HL]
    CP $2C
    JR Z,INPUT_STRING_END
    OR A
    JP NZ,INPUT_STRING_UNQUOTED
INPUT_STRING_END:
    LD [INPUT_POINTER],DE
    POP DE
INPUT_STRING_STORE:
    OR A
    SBC HL,DE
    LD A,L
    POP BC
    LD H,B
    LD L,C
    CALL ALLOCATE_STRING
    LD A,L
    LD [BC],A
    INC BC
    LD A,H
    LD [BC],A
    INC HL
    INC HL
    LD A,[HL]
    INC HL
    OR A
    EX DE,HL
    JR Z,INPUT_STRING_STORED
    LD C,A
    LD B,$00
    LDIR
INPUT_STRING_STORED:
    LD B,H
    LD C,L
    LD DE,[INPUT_POINTER]
    LD A,[BC]
    CP $22
    JP NZ,INPUT_AFTER_ITEM
    INC BC
    JP INPUT_AFTER_ITEM
INPUT_STRING_QUOTED:
    INC HL
    PUSH HL
INPUT_STRING_QUOTED_NEXT:
    LD A,[HL]
    CP $22
    JP Z,INPUT_STRING_END
    OR A
    JP Z,INPUT_STRING_END
    INC HL
    JP INPUT_STRING_QUOTED_NEXT
INPUT_INTEGER:
    POP AF
    EX DE,HL
    EX [SP],HL
    JP NC,INPUT_BAD_POPPED
    PUSH BC
INPUT_INTEGER_SPACES:
    LD A,[HL]
    CP $20
    JR NZ,INPUT_INTEGER_VALUE
    INC HL
    JP INPUT_INTEGER_SPACES
INPUT_INTEGER_VALUE:
    LD D,H
    LD E,L
    CALL STRING_TO_FLOAT
    JP C,ILLEGAL_QUANTITY_ERROR
    CALL FAC_TO_INTEGER
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
    LD A,L
    LD [BC],A
    INC BC
    LD A,H
    LD [BC],A
    LD B,D
    LD C,E
    POP DE
    JP INPUT_AFTER_ITEM
;; Runs the GET statement (token $20).
STMT_GET:
    CALL INPUT_CHARACTER
    PUSH AF
    CALL NEXT_VARIABLE
    .word GET_NUMBER
    .word GET_NUMBER
    .word GET_STRING
    .word INCORRECT_FUNCTION_ERROR
    .word INCORRECT_FUNCTION_ERROR
GET_NUMBER:
    LD L,A
    POP AF
    CP $2E
    JR Z,GET_ZERO
    CP $45
    JR Z,GET_ZERO
    CP $65
    JR Z,GET_ZERO
    CP $2D
    JR Z,GET_ZERO
    CP $2B
    JR Z,GET_ZERO
    CP $30
    JP C,SYNTAX_ERROR
    CP $3A
    JP NC,SYNTAX_ERROR
GET_DIGIT:
    .byte $FE                       ; CP: skips the byte below
GET_ZERO:
    XOR A
    AND $0F
    BIT 4,L
    JR NZ,GET_INTEGER
    PUSH BC
    LD H,$00
    LD L,A
    OR A
    CALL INTEGER_TO_FLOAT
    POP HL
    LD BC,[FAC_SIGN]
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    RET
GET_INTEGER:
    LD [BC],A
    INC BC
    XOR A
    LD [BC],A
    RET
GET_STRING:
    LD H,B
    LD L,C
    LD A,$01
    CALL ALLOCATE_STRING
    LD A,L
    LD [BC],A
    INC BC
    LD A,H
    LD [BC],A
    INC HL
    INC HL
    INC HL
    POP AF
    LD [HL],A
    RET
;; Runs the RESTORE statement (token $22).
STMT_RESTORE:
    LD HL,[LINE_INDEX]
RESTORE_TO:
    LD [DATA_LINE],HL
    XOR A
    LD [DATA_LEFT],A
    LD [DATA_POINTER],A
    LD [DATA_POINTER + 1],A
    RET
;; Runs the READ statement (token $08).
STMT_READ:
    LD A,[DATA_LEFT]
    OR A
    JP NZ,READ_ASSIGN_ITEM
    LD HL,[DATA_LINE]
    LD BC,[DATA_POINTER]
    OR B
    OR C
    JP NZ,READ_FIND_DATA
READ_NEXT_LINE:
    LD BC,[LINE_INDEX_END]
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP NC,OUT_OF_DATA_ERROR
    INC HL
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
READ_FIND_DATA:
    LD A,[BC]
    OR A
    JP Z,READ_NEXT_LINE
    INC BC
    EX AF,AF'
    LD A,[BC]
    CP $0C
    JP Z,READ_DATA_FOUND
    EX AF,AF'
    ADD A,C
    LD C,A
    JP NC,READ_FIND_DATA
    INC B
    JP READ_FIND_DATA
READ_DATA_FOUND:
    EX AF,AF'
    INC BC
    INC BC
    LD A,[BC]
    OR A
    INC BC
    LD [DATA_POINTER],BC
    LD [DATA_LINE],HL
    JP Z,READ_FIND_DATA
    LD [DATA_LEFT],A
READ_ASSIGN_ITEM:
    CALL NEXT_VARIABLE
    .word READ_REAL
    .word READ_INTEGER
    .word READ_STRING
    .word INCORRECT_FUNCTION_ERROR
    .word INCORRECT_FUNCTION_ERROR
READ_INTEGER:
    PUSH DE
    CALL READ_NUMBER
    POP DE
    CALL ASSIGN_INTEGER_FAC
    JP READ_NEXT_ITEM
READ_STRING_EMPTY:
    LD D,H
    LD E,L
    JP READ_STRING_COMMA
READ_STRING:
    PUSH DE
    PUSH BC
    LD HL,[DATA_POINTER]
    LD A,[DATA_LEFT]
    LD C,A
READ_STRING_SPACES:
    LD A,[HL]
    CP $20
    JP NZ,READ_STRING_START
    DEC C
    JP Z,READ_STRING_NOTHING
    INC HL
    JP READ_STRING_SPACES
READ_STRING_START:
    CP $2C
    JP Z,READ_STRING_EMPTY
    CP $22
    JP Z,READ_STRING_QUOTED
    LD D,H
    LD E,L
    LD [DATA_STRING],HL
READ_STRING_UNQUOTED:
    DEC C
    JP Z,READ_STRING_LAST
    INC HL
    LD A,[HL]
    CP $2C
    JP NZ,READ_STRING_UNQUOTED
READ_STRING_COMMA:
    INC HL
    DEC C
    LD [DATA_POINTER],HL
READ_STRING_END:
    LD A,C
    LD [DATA_LEFT],A
    OR A
    SBC HL,DE
    DEC L
READ_STRING_STORE:
    LD A,L
    POP HL
    CALL ALLOCATE_STRING
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    LD A,L
    LD [DE],A
    INC DE
    LD A,H
    LD [DE],A
    INC HL
    INC HL
    LD A,[HL]
    OR A
    JP Z,READ_STRING_DONE
    INC HL
    LD DE,[DATA_STRING]
    LD C,A
    LD B,$00
    EX DE,HL
    LDIR
READ_STRING_DONE:
    POP DE
    JP READ_NEXT_ITEM
READ_STRING_LAST:
    INC HL
    LD [DATA_POINTER],HL
    INC HL
    JP READ_STRING_END
READ_STRING_QUOTED:
    DEC C
    JP Z,READ_STRING_NOTHING
    INC HL
    LD D,H
    LD E,L
    LD [DATA_STRING],HL
READ_STRING_QUOTED_NEXT:
    LD A,[HL]
    CP $22
    JP Z,READ_STRING_CLOSE_QUOTE
    DEC C
    JP Z,READ_STRING_LAST
    INC HL
    JP READ_STRING_QUOTED_NEXT
READ_STRING_CLOSE_QUOTE:
    PUSH HL
READ_STRING_AFTER_QUOTE:
    DEC C
    JP Z,READ_STRING_QUOTED_END
    INC HL
    LD A,[HL]
    CP $2C
    JP Z,READ_STRING_QUOTED_COMMA
    CP $20
    JP Z,READ_STRING_AFTER_QUOTE
    JP SYNTAX_ERROR
READ_STRING_QUOTED_COMMA:
    DEC C
READ_STRING_QUOTED_END:
    INC HL
    LD [DATA_POINTER],HL
    POP HL
    INC HL
    JP READ_STRING_END
READ_STRING_NOTHING:
    LD A,C
    LD [DATA_LEFT],A
    LD [DATA_POINTER],HL
    LD L,A
    JP READ_STRING_STORE
READ_REAL:
    PUSH DE
    CALL READ_NUMBER
    LD H,B
    LD L,C
    LD BC,[FAC]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD BC,[FAC + 2]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD A,[FAC_EXPONENT]
    LD [HL],A
    POP DE
READ_NEXT_ITEM:
    EXX
    LD A,C
    EXX
    OR A
    RET Z
    EXX
    DEC C
    EXX
    INC DE
    JP STMT_READ
READ_NUMBER:
    PUSH BC
    LD A,[DATA_LEFT]
    LD C,A
    LD DE,[DATA_POINTER]
READ_NUMBER_SPACES:
    LD A,[DE]
    CP $20
    JP NZ,READ_NUMBER_START
    DEC C
    JP Z,READ_NUMBER_NOTHING
    INC DE
    JP READ_NUMBER_SPACES
READ_NUMBER_START:
    CP $2C
    JP Z,READ_NUMBER_EMPTY
    LD A,C
    LD [DATA_LEFT],A
    LD [DATA_POINTER],DE
READ_NUMBER_FIND_END:
    LD A,[DE]
    CP $2C
    JP Z,READ_NUMBER_COMMA
    INC DE
    DEC C
    JP NZ,READ_NUMBER_FIND_END
    LD HL,[DATA_POINTER]
    LD DE,LINE_BUFFER + 2
    LD A,[DATA_LEFT]
    LD C,A
    LD B,$00
    LDIR
    LD [DATA_POINTER],HL
    LD A,B
    LD [DE],A
    LD [DATA_LEFT],A
    LD DE,LINE_BUFFER + 2
    CALL STRING_TO_FLOAT
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
READ_NUMBER_REST:
    LD A,[DE]
    OR A
    RET Z
    INC DE
    CP $20
    JP Z,READ_NUMBER_REST
    JP TYPE_MISMATCH_ERROR
READ_NUMBER_COMMA:
    LD DE,[DATA_POINTER]
    CALL STRING_TO_FLOAT
    JP C,ILLEGAL_QUANTITY_ERROR
    LD H,D
    LD L,E
    LD DE,[DATA_POINTER]
    LD [DATA_POINTER],HL
    OR A
    SBC HL,DE
    LD A,[DATA_LEFT]
    SUB L
    LD C,A
    LD HL,[DATA_POINTER]
READ_NUMBER_AFTER:
    LD A,[HL]
    CP $2C
    JP Z,READ_NUMBER_SKIP
    CP $20
    JP NZ,SYNTAX_ERROR
    DEC C
    JP Z,READ_NUMBER_DONE
    INC HL
    JP READ_NUMBER_AFTER
READ_NUMBER_NOTHING:
    LD A,C
    LD [DATA_LEFT],A
    LD [DATA_POINTER],DE
    LD [FAC_EXPONENT],A
    POP BC
    RET
READ_NUMBER_EMPTY:
    XOR A
    LD [FAC_EXPONENT],A
    LD H,D
    LD L,E
READ_NUMBER_SKIP:
    INC HL
    DEC C
READ_NUMBER_DONE:
    LD [DATA_POINTER],HL
    LD A,C
    LD [DATA_LEFT],A
    POP BC
    RET
EVALUATE_ADDRESS:
    CALL EVALUATE
FAC_TO_ADDRESS:
    LD A,[FAC_EXPONENT]
    OR A
    JR Z,FAC_TO_ADDRESS_ZERO
    CP $80
    JR C,FAC_TO_ADDRESS_ZERO
    CP $91
    JP NC,ILLEGAL_QUANTITY_ERROR
    CALL INTEGER_PART
    LD HL,[FAC + 2]
    LD A,[FAC_EXPONENT]
    BIT 7,H
    JR NZ,FAC_TO_ADDRESS_NEGATIVE
    SET 7,H
FAC_TO_ADDRESS_SHIFT:
    SUB $91
FAC_TO_ADDRESS_BIT:
    INC A
    RET Z
    SRL H
    RR L
    JP FAC_TO_ADDRESS_BIT
FAC_TO_ADDRESS_NEGATIVE:
    LD BC,FAC_TO_INTEGER_NEGATIVE
    PUSH BC
    JP FAC_TO_ADDRESS_SHIFT
FAC_TO_ADDRESS_ZERO:
    LD HL,$0000
    RET
;; Runs the CALL statement (token $1D).
STMT_CALL:
    CALL EVALUATE_ADDRESS
    CALL CHECK_STACK
    PUSH DE
    EXX
    PUSH DE
    PUSH BC
    PUSH HL
    EXX
    PUSH IY
    PUSH IX
CALL_MACHINE_CODE:
    CALL JUMP_HL
    POP IX
    POP IY
    EXX
    POP HL
    POP BC
    POP DE
    EXX
    POP DE
    XOR A
    RET
;; The USR function.
FN_USR:
    CALL CHECK_STACK
    PUSH DE
    EXX
    PUSH DE
    PUSH BC
    PUSH HL
    EXX
    PUSH IY
    PUSH IX
    LD HL,[USR_ADDRESS]
    JR CALL_MACHINE_CODE
;; The PEEK function.
FN_PEEK:
    JP NZ,TYPE_MISMATCH_ERROR
    CALL FAC_TO_ADDRESS
    LD A,[HL]
    LD L,A
    XOR A
    LD H,A
    JP INTEGER_TO_FLOAT
;; Runs the POKE statement (token $21).
STMT_POKE:
    CALL EVALUATE_ADDRESS
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,L
    POP BC
    LD HL,[POKE_LIMIT]
    OR A
    SBC HL,BC
    RET C
    LD [BC],A
    RET
;; Runs the WAIT statement (token $36).
STMT_WAIT:
    CALL GET_BYTE
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    EXX
    LD A,C
    EXX
    OR A
    JP Z,WAIT_MASK
    EXX
    DEC C
    EXX
    INC DE
    PUSH HL
    CALL GET_BYTE
    LD A,L
    POP HL
    LD H,A
WAIT_MASK:
    POP BC
WAIT_LOOP:
    IN A,[C]
    XOR L
    AND H
    JP Z,WAIT_LOOP
    RET
;; Runs the & statement (token $42).
STMT_AMPERSAND:
    CALL CHECK_STACK
    EXX
    PUSH DE
    PUSH BC
    PUSH HL
    EXX
    PUSH IY
    PUSH IX
    LD HL,[AMPERSAND_ADDRESS]
    CALL JUMP_HL
    POP IX
    POP IY
    EXX
    POP HL
    POP BC
    POP DE
    EXX
    RET
;; The FRE function.
FN_FRE:
    CALL COLLECT_GARBAGE
    LD HL,[VARIABLES_BOTTOM]
    LD BC,[STRINGS_TOP]
    OR A
    SBC HL,BC
    OR A
    JP INTEGER_TO_FLOAT
COLLECT_GARBAGE:
    PUSH DE
    LD HL,[ARRAYS_END]
    LD [COLLECT_DESTINATION],HL
    LD D,H
    LD E,L
    LD HL,[STRINGS_START]
    LD [STRINGS_START],DE
COLLECT_NEXT:
    LD BC,[STRINGS_TOP]
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP NC,COLLECT_DONE
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    LD A,[DE]
    CP L
    JP NZ,COLLECT_SKIP
    INC DE
    LD A,[DE]
    CP H
    JP NZ,COLLECT_SKIP
    LD A,[COLLECT_DESTINATION + 1]
    LD [DE],A
    DEC DE
    LD A,[COLLECT_DESTINATION]
    LD [DE],A
    LD E,L
    LD D,H
    INC HL
    INC HL
    LD B,$00
    LD A,[HL]
    ADD A,$03
    JP NC,COLLECT_MOVE
    INC B
COLLECT_MOVE:
    LD C,A
    LD HL,[COLLECT_DESTINATION]
    EX DE,HL
    LDIR
    LD [COLLECT_DESTINATION],DE
    JP COLLECT_NEXT
COLLECT_SKIP:
    INC HL
    INC HL
    LD A,[HL]
    INC HL
    ADD A,L
    LD L,A
    JP NC,COLLECT_NEXT
    INC H
    JP COLLECT_NEXT
COLLECT_DONE:
    LD HL,[COLLECT_DESTINATION]
    LD [STRINGS_TOP],HL
    POP DE
    RET
;; The VAL function.
FN_VAL:
    JP Z,TYPE_MISMATCH_ERROR
    LD HL,[FAC]
    INC HL
    INC HL
    LD A,[HL]
    OR A
    JP Z,FAC_SET_EXPONENT
    INC HL
    LD C,A
    LD B,$00
    PUSH DE
    LD DE,LINE_BUFFER + 2
    LDIR
    XOR A
    LD [DE],A
    LD DE,LINE_BUFFER + 1
VAL_SKIP_SPACES:
    INC DE
    LD A,[DE]
    CP $20
    JR Z,VAL_SKIP_SPACES
    CALL STRING_TO_FLOAT
    POP DE
    RET NC
    JP OVERFLOW_ERROR
;; The ASC function.
FN_ASC:
    JP Z,TYPE_MISMATCH_ERROR
    LD HL,[FAC]
    INC HL
    INC HL
    LD A,[HL]
    OR A
    JP Z,ILLEGAL_QUANTITY_ERROR
RETURN_BYTE:
    INC HL
    LD L,[HL]
    LD H,$00
    JP INTEGER_TO_FLOAT
;; The CHR function, which returns a string.
FN_CHR:
    JP NZ,TYPE_MISMATCH_ERROR
    CALL FAC_TO_INTEGER
    JP C,ILLEGAL_QUANTITY_ERROR
    LD A,H
    OR H
    JP NZ,ILLEGAL_QUANTITY_ERROR
    LD C,L
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    SUB $B8
    JP NZ,SYNTAX_ERROR
    INC A
    LD HL,FAC
    CALL ALLOCATE_STRING
    LD [FAC],HL
    INC HL
    INC HL
    INC HL
    LD [HL],C
    RET
;; The STR function, which returns a string.
FN_STR:
    JP NZ,TYPE_MISMATCH_ERROR
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    JP NZ,SYNTAX_ERROR
    PUSH DE
    CALL FLOAT_TO_STRING
    LD A,[LINE_BUFFER + 1]
    LD HL,FAC
    CALL ALLOCATE_STRING
    LD [FAC],HL
    INC HL
    INC HL
    LD C,[HL]
    INC HL
    LD DE,LINE_BUFFER + 2
    EX DE,HL
    LD B,$00
    LDIR
    POP DE
    RET
;; The LEN function.
FN_LEN:
    JP Z,TYPE_MISMATCH_ERROR
    LD HL,[FAC]
    INC HL
    JP RETURN_BYTE
STRING_FUNCTION_START:
    JP Z,TYPE_MISMATCH_ERROR
    LD HL,FAC
    LD C,[HL]
    INC HL
    LD B,[HL]
    POP HL
    PUSH BC
    PUSH HL
    LD HL,$0002
    ADD HL,SP
    LD A,L
    LD [BC],A
    INC BC
    LD A,H
    LD [BC],A
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD C,L
    OR C
    JP Z,ILLEGAL_QUANTITY_ERROR
    LD A,C
    POP BC
    POP HL
    PUSH HL
    PUSH BC
    LD C,A
    INC HL
    INC HL
    LD A,[HL]
    CP C
    RET
;; The LEFT function, which returns a string.
FN_LEFT:
    CALL STRING_FUNCTION_START
    JP NC,LEFT_COUNT
LEFT_ALL:
    LD C,A
LEFT_COUNT:
    DEC C
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    SUB $B8
    JP Z,SUBSTRING
    JP SYNTAX_ERROR
;; The RIGHT function, which returns a string.
FN_RIGHT:
    CALL STRING_FUNCTION_START
    JP C,LEFT_ALL
    LD H,A
    SUB C
    LD C,A
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    JP NZ,SYNTAX_ERROR
    LD A,C
    LD C,H
    JP RIGHT_COUNT
MID_REST:
    POP AF
    JP C,SUBSTRING_EMPTY
    LD B,A
    LD A,C
    LD C,B
    JP MID_LAST
;; The MID function, which returns a string.
FN_MID:
    CALL STRING_FUNCTION_START
    PUSH AF
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    JP Z,MID_REST
    PUSH BC
    CALL GET_BYTE
    POP BC
    LD B,L
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B8
    JP NZ,SYNTAX_ERROR
    POP AF
    JP C,SUBSTRING_EMPTY
    PUSH AF
    CP B
    JP C,MID_REST
    SUB B
    CP C
    JP C,MID_REST
    POP AF
    LD A,C
    ADD A,B
    LD B,C
    LD C,A
    LD A,B
    DEC C
MID_LAST:
    DEC A
RIGHT_COUNT:
    DEC C
SUBSTRING:
    LD B,A
    LD HL,FAC
    LD A,C
    SUB B
    INC A
    JR Z,SUBSTRING_ALLOCATE
    CALL ALLOCATE_STRING
    LD [FAC],HL
    INC HL
    INC HL
    LD C,[HL]
    INC HL
    EX DE,HL
    EX [SP],HL
    PUSH HL
    INC HL
    INC HL
    INC HL
    LD A,B
    LD B,$00
    ADD A,L
    LD L,A
    JR NC,SUBSTRING_COPY
    INC H
SUBSTRING_COPY:
    LDIR
    POP HL
    POP DE
CLEAR_STACKED_OWNER:
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    RET
SUBSTRING_EMPTY:
    XOR A
    LD HL,FAC
SUBSTRING_ALLOCATE:
    CALL ALLOCATE_STRING
    LD [FAC],HL
    POP HL
    JP CLEAR_STACKED_OWNER
;; The INT function.
FN_INT:
    JP NZ,TYPE_MISMATCH_ERROR
INTEGER_PART:
    LD A,[FAC_EXPONENT]
    OR A
    RET Z
    CP $A0
    RET NC
    LD BC,[FAC + 2]
    BIT 7,B
    SET 7,B
    JR Z,INTEGER_PART_POSITIVE
    LD HL,[FAC]
    PUSH HL
    LD HL,[FAC + 2]
    PUSH HL
    LD HL,[FAC_SIGN]
    PUSH HL
    LD HL,INTEGER_PART_NEGATIVE
    PUSH HL
INTEGER_PART_POSITIVE:
    CP $81
    JP C,FAC_ZERO
    CP $90
    JP C,INTEGER_PART_SMALL
    LD HL,[FAC]
INTEGER_PART_SHIFT:
    SRL B
    RR C
    RR H
    RR L
    INC A
    CP $A0
    JP NZ,INTEGER_PART_SHIFT
    PUSH HL
INTEGER_PART_NORMALIZE:
    SLA L
    RL H
    RL C
    RL B
    JP P,INTEGER_PART_NORMALIZE
    RES 7,B
    LD [FAC + 2],BC
    LD [FAC],HL
    POP HL
    LD A,L
    RET
INTEGER_PART_SMALL:
    CALL FAC_TO_INTEGER
    PUSH HL
    OR A
    CALL INTEGER_TO_FLOAT
    POP HL
    LD A,L
    RET
INTEGER_PART_NEGATIVE:
    LD HL,FAC_SIGN
    SET 7,[HL]
    POP HL
    LD [ARG_SIGN],HL
    POP HL
    LD [ARG + 2],HL
    POP HL
    LD [ARG],HL
    PUSH AF
    CALL FCOMP
    JR Z,INTEGER_PART_DONE
    LD HL,$8180
    LD [ARG_SIGN],HL
    LD HL,$0000
    LD [ARG],HL
    LD [ARG + 1],HL
    CALL FADD
INTEGER_PART_DONE:
    POP AF
    RET
;; The ERRNUM function.
FN_ERRNUM:
    LD A,[ERROR_NUMBER]
    LD HL,ERROR_CODES
    ADD A,L
    LD L,A
    JR NC,ERRNUM_VALUE
    INC H
ERRNUM_VALUE:
    LD L,[HL]
    LD H,$00
    OR A
    JP INTEGER_TO_FLOAT
;; Runs the SPEED statement (token $37).
STMT_SPEED:
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,L
    LD [SPEED],A
    RET
;; The POS function.
FN_POS:
    JP NZ,SYNTAX_ERROR
    CALL CURSOR_COLUMN
    LD L,A
    LD H,$00
    OR A
    JP INTEGER_TO_FLOAT
;; The VPOS function.
FN_VPOS:
    JP NZ,SYNTAX_ERROR
    CALL CURSOR_ROW
    LD L,A
    LD H,$00
    OR A
    JP INTEGER_TO_FLOAT
;; Runs the LOMEM statement (token $3F).
STMT_LOMEM:
    EXX
    DEC C
    EXX
    INC DE
    CALL EVALUATE_ADDRESS
    PUSH HL
    CALL CLEAR_VARIABLES
    LD HL,[SYMBOL_TABLE]
    POP BC
    OR A
    SBC HL,BC
    RET Z
    PUSH DE
    JP NC,LOMEM_DOWN
    LD HL,[ARRAYS_END]
    LD DE,[SYMBOL_TABLE]
    OR A
    SBC HL,DE
    LD D,H
    LD E,L
    ADD HL,BC
    LD B,H
    LD C,L
    LD HL,[VARIABLES_BOTTOM]
    DEC HL
    OR A
    SBC HL,BC
    JP C,OUT_OF_MEMORY_ERROR
    LD A,D
    LD D,B
    LD B,A
    LD A,E
    LD E,C
    LD C,A
    LD HL,[ARRAYS_END]
    EX DE,HL
    LD [ARRAYS_END],HL
    LD [STRINGS_START],HL
    LD [STRINGS_TOP],HL
    EX DE,HL
    INC BC
    LDDR
    INC DE
    LD [SYMBOL_TABLE],DE
    JP LOMEM_ARRAYS
LOMEM_DOWN:
    LD HL,PROGRAM_END
    DEC HL
    OR A
    SBC HL,BC
    JP NC,OUT_OF_MEMORY_ERROR
    LD D,B
    LD E,C
    LD HL,[ARRAYS_END]
    LD BC,[SYMBOL_TABLE]
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    LD HL,[SYMBOL_TABLE]
    LD [SYMBOL_TABLE],DE
    LDIR
    EX DE,HL
    LD [ARRAYS_END],HL
    LD [STRINGS_TOP],HL
    LD [STRINGS_START],HL
LOMEM_ARRAYS:
    LD HL,[SYMBOL_COUNT]
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    LD DE,[SYMBOL_TABLE]
    ADD HL,DE
    LD [ARRAYS_START],HL
    POP DE
    RET
;; Runs the HIMEM statement (token $3E).
STMT_HIMEM:
    EXX
    DEC C
    EXX
    INC DE
    CALL EVALUATE_ADDRESS
    PUSH HL
    CALL CLEAR_VARIABLES
    POP HL
    LD BC,[LINE_INDEX]
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP NC,OUT_OF_MEMORY_ERROR
    LD BC,[STRINGS_TOP]
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP C,OUT_OF_MEMORY_ERROR
    LD [VARIABLES_BOTTOM],HL
    RET
;; Runs the FLASH statement (token $26).
STMT_FLASH:
    LD HL,SET_FLASH
    JR CALL_SCREEN_ROUTINE
;; Runs the INVERSE statement (token $27).
STMT_INVERSE:
    LD HL,SET_INVERSE
    JR CALL_SCREEN_ROUTINE
;; Runs the NORMAL statement (token $28).
STMT_NORMAL:
    LD HL,SET_NORMAL
    JR CALL_SCREEN_ROUTINE
;; Runs the TEXT statement (token $29).
STMT_TEXT:
    LD HL,TEXT_MODE
    JR CALL_SCREEN_ROUTINE
;; Runs the GR statement (token $2A).
STMT_GR:
    LD HL,GR_MODE
    JR CALL_SCREEN_ROUTINE
;; Runs the HGR statement (token $2B).
STMT_HGR:
    LD HL,HGR_MODE
    JR CALL_SCREEN_ROUTINE
;; Runs the HGR2 statement (token $2C).
STMT_HGR2:
    LD HL,HGR2_MODE
    JR CALL_SCREEN_ROUTINE
;; Runs the SHLOAD statement (token $33).
STMT_SHLOAD:
    LD HL,NO_OPERATION
    JR CALL_SCREEN_ROUTINE
;; Runs the HOME statement (token $23).
STMT_HOME:
    LD HL,CLEAR_SCREEN
CALL_SCREEN_ROUTINE:
    PUSH DE
    CALL JUMP_HL
    POP DE
    RET
;; Runs the COLOR statement (token $3A).
STMT_COLOR:
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$0F
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    LD C,L
    PUSH DE
    CALL SET_COLOR
    POP DE
    RET
;; Runs the HCOLOR statement (token $3B).
STMT_HCOLOR:
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$0F
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    LD C,L
    PUSH DE
    CALL SET_HCOLOR
    POP DE
    RET
;; Runs the PLOT statement (token $30).
STMT_PLOT:
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
    LD B,L
    PUSH DE
    CALL GR_PLOT
    POP DE
    RET
;; Runs the HLIN statement (token $2D).
STMT_HLIN:
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    LD A,L
    POP HL
    LD H,A
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    LD A,L
    POP BC
    PUSH DE
    LD E,A
    CALL GR_HLIN
    POP DE
    RET
;; Runs the VLIN statement (token $2E).
STMT_VLIN:
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    LD A,L
    POP HL
    LD H,A
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    LD A,L
    POP BC
    PUSH DE
    LD E,A
    CALL GR_VLIN
    POP DE
    RET
;; The SCRN function.
FN_SCRN:
    CALL FAC_TO_INTEGER
    JP C,ILLEGAL_QUANTITY_ERROR
    LD A,H
    OR A
    JP NZ,ILLEGAL_QUANTITY_ERROR
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B9
    JP NZ,SYNTAX_ERROR
    CALL GET_BYTE
    LD A,$27
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
    LD B,L
    POP HL
    EX DE,HL
    EX [SP],HL
    PUSH DE
    CALL GR_SCRN
    LD L,A
    XOR A
    LD H,A
    JP INTEGER_TO_FLOAT
;; Runs the HTAB statement (token $31).
STMT_HTAB:
    CALL GET_BYTE
    LD C,L
    PUSH DE
    CALL HTAB_CURSOR
    POP DE
    RET
;; Runs the VTAB statement (token $32).
STMT_VTAB:
    CALL GET_BYTE
    LD A,L
    OR A
    JP Z,ILLEGAL_QUANTITY_ERROR
    LD A,$18
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    LD C,L
    PUSH DE
    CALL VTAB_CURSOR
    POP DE
    RET
DRAW_AT_CURSOR:
    POP BC
    PUSH DE
    CALL DRAW_AT_LAST
    POP DE
    RET
;; Runs the DRAW statement (token $24).
STMT_DRAW:
    CALL GET_BYTE
    PUSH HL
    EXX
    LD A,C
    EXX
    OR A
    JR Z,DRAW_AT_CURSOR
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$FF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$BF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
    LD B,L
    POP HL
    PUSH DE
    LD E,L
    CALL DRAW_SHAPE_SWAPPED
    POP DE
    RET
XDRAW_AT_CURSOR:
    POP BC
    PUSH DE
    CALL XDRAW_AT_LAST
    POP DE
    RET
;; Runs the XDRAW statement (token $25).
STMT_XDRAW:
    CALL GET_BYTE
    PUSH HL
    EXX
    LD A,C
    EXX
    OR A
    JR Z,XDRAW_AT_CURSOR
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$FF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$BF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
    LD B,L
    POP HL
    PUSH DE
    LD E,L
    CALL XDRAW_SHAPE
    POP DE
    RET
;; Runs the ROT statement (token $38).
STMT_ROT:
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD C,L
    PUSH DE
    CALL SET_ROTATION
    POP DE
    RET
;; Runs the SCALE statement (token $39).
STMT_SCALE:
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD C,L
    PUSH DE
    CALL SET_SCALE
    POP DE
    RET
;; Runs the HPLOT statement (token $2F).
STMT_HPLOT:
    EXX
    DEC C
    EXX
    INC DE
    LD A,[DE]
    CP $B4
    JP Z,HPLOT_TO
    EXX
    INC C
    EXX
    DEC DE
    CALL GET_BYTE
    LD A,$FF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$BF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
    LD B,L
    EXX
    LD A,C
    EXX
    OR A
    JP Z,HPLOT_POINT
    PUSH BC
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$FF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$BF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
    EX DE,HL
    EX [SP],HL
    LD D,E
    LD E,C
    LD B,H
    LD C,L
    CALL DRAW_LINE_SWAPPED
HPLOT_DONE:
    POP DE
    EXX
    LD A,C
    EXX
    OR A
    RET Z
    EXX
    DEC C
    EXX
    INC DE
HPLOT_TO:
    CALL GET_BYTE
    LD A,$FF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    PUSH HL
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$BF
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
    POP BC
    LD B,L
    PUSH DE
    CALL DRAW_LINE_TO
    JP HPLOT_DONE
HPLOT_POINT:
    PUSH DE
    CALL PLOT_POINT_SWAPPED
    POP DE
    RET
;; The PDL function.
FN_PDL:
    JP NZ,TYPE_MISMATCH_ERROR
    CALL FAC_TO_INTEGER
    JP C,ILLEGAL_QUANTITY_ERROR
    LD A,H
    OR A
    JP NZ,ILLEGAL_QUANTITY_ERROR
    LD A,L
    CP $10
    JP NC,ILLEGAL_QUANTITY_ERROR
    LD C,A
    PUSH DE
    CALL READ_PADDLE
    POP DE
    LD L,A
    XOR A
    LD H,A
    JP INTEGER_TO_FLOAT
FIND_ARRAY:
    EXX
    DEC C
    EXX
    INC DE
    CALL SYMBOL_ENTRY
    LD A,[HL]
    AND $28
    JP NZ,SYNTAX_ERROR
    LD A,[HL]
    PUSH DE
    INC HL
    INC HL
    INC HL
    EX DE,HL
    LD B,A
    AND $03
    LD C,A
    LD A,B
    OR $08
    CALL FIND_SYMBOL
    POP DE
    JP NC,OUT_OF_DATA_ERROR
    LD A,H
    AND $03
    LD H,A
    LD B,H
    LD C,L
    ADD HL,BC
    ADD HL,HL
    ADD HL,BC
    LD BC,[SYMBOL_TABLE]
    ADD HL,BC
    LD B,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    JP Z,OUT_OF_DATA_ERROR
    PUSH DE
    PUSH BC
    LD B,H
    LD C,L
    LD A,[HL]
    LD HL,$0001
    INC BC
FIND_ARRAY_SIZE:
    EX AF,AF'
    LD A,[BC]
    LD E,A
    INC BC
    LD A,[BC]
    LD D,A
    INC BC
    EX AF,AF'
    CALL MULTIPLY_WORDS
    DEC A
    JP NZ,FIND_ARRAY_SIZE
    POP AF
    AND $30
    LD DE,$0005
    JR Z,FIND_ARRAY_BYTES
    LD DE,$0002
FIND_ARRAY_BYTES:
    CALL MULTIPLY_WORDS
    LD A,H
    LD H,B
    LD B,A
    LD A,L
    LD L,C
    LD C,A
    POP DE
    EX DE,HL
    EX [SP],HL
    JP [HL]
;; Runs the STORE statement (token $35).
STMT_STORE:
    CALL FIND_ARRAY
    CALL NO_OPERATION
    POP DE
    RET
;; Runs the RECALL statement (token $34).
STMT_RECALL:
    CALL FIND_ARRAY
    CALL RETURN_NUMBER
    POP DE
    OR A
    RET Z
    JP OUT_OF_MEMORY_ERROR
SKIP_SPACES_NEXT:
    INC DE
;; Skips spaces and control characters in the text at DE.
;; In: DE = the text
;; Out: DE = the first other character, or the 0 at the text's end, A = that character, zero = set at the end,
;; carry = clear
SKIP_SPACES:
    LD A,[DE]
    OR A
    RET Z
    CP $21
    JR C,SKIP_SPACES_NEXT
    OR A
    RET
COMPARE_TEXT:
    LD B,[HL]
    LD A,[DE]
    LD C,A
    INC HL
    INC DE
COMPARE_TEXT_LENGTHS:
    LD A,C
    CP B
    JP C,COMPARE_TEXT_SHORTER
    LD C,B
COMPARE_TEXT_SHORTER:
    LD B,$00
    PUSH AF
    LD A,C
    OR A
    JP Z,COMPARE_TEXT_DONE
COMPARE_TEXT_NEXT:
    LD A,[DE]
    CP [HL]
    JP NZ,COMPARE_TEXT_CASE
COMPARE_TEXT_SAME:
    INC DE
    INC HL
    DEC BC
    LD A,B
    OR C
    JP NZ,COMPARE_TEXT_NEXT
COMPARE_TEXT_DONE:
    POP AF
    RET
COMPARE_TEXT_CASE:
    EX AF,AF'
    JP C,COMPARE_TEXT_DIFFERENT
    LD A,[DE]
    XOR $20
    CP [HL]
    JP NZ,COMPARE_TEXT_DIFFERENT
    EX AF,AF'
    JP COMPARE_TEXT_SAME
COMPARE_TEXT_DIFFERENT:
    EX AF,AF'
    POP BC
    RET
    .byte $E6                       ; Not reached: as AND $37 it would skip the SCF, leaving carry clear
COMPARE_STRINGS:
    SCF
    EX AF,AF'
    PUSH BC
    PUSH DE
    PUSH HL
    CALL COMPARE_TEXT
    POP HL
    POP DE
    POP BC
    RET
COMPARE_WORD:
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
COMPARE_WORD_EXACT:
    SCF
    EX AF,AF'
    PUSH BC
    PUSH DE
    PUSH HL
    CALL COMPARE_TEXT_LENGTHS
    POP HL
    POP DE
    POP BC
    RET
IS_LETTER:
    LD A,[DE]
IS_LETTER_A:
    BIT 5,A
    JP NZ,IS_LOWER_CASE
IS_UPPER_CASE:
    CP $41
    CCF
    RET NC
    CP $5B
    RET
IS_LOWER_CASE:
    CP $61
    CCF
    RET NC
    CP $7B
    RET
IS_DIGIT:
    LD A,[DE]
IS_DIGIT_A:
    CP $30
    CCF
    RET NC
    CP $3A
    RET
NEW_PROGRAM:
    LD HL,$D180
    LD [LINE_INDEX],HL
    LD HL,$0000
    LD [LINE_COUNT],HL
    LD [LINE_INDEX_SIZE],HL
RESET_RND:
    LD HL,$FB40
    LD [RND_SEED],HL
    LD HL,$D291
    LD [RND_SEED + 2],HL
    RET
SYNTAX_MESSAGE:
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
SYNTAX_EXPECTED:
    SCF
    PUSH AF
    CALL TRY_DIRECT_DOS_COMMAND
    LD HL,LINE_BUFFER + 1
    CALL PRINT_COUNTED
    EX DE,HL
    CALL PRINT_RETURN
    LD DE,LINE_BUFFER + 2
    OR A
    SBC HL,DE
    LD B,L
    INC B
    JR SYNTAX_CARET
SYNTAX_CARET_SPACE:
    LD A,$20
    CALL PRINT_CHARACTER
SYNTAX_CARET:
    DJNZ SYNTAX_CARET_SPACE
    LD A,$5E
    CALL PRINT_CHARACTER
    CALL PRINT_RETURN
    POP AF
    POP HL
SYNTAX_MESSAGE_TEXT:
    PUSH AF
    CALL PRINT_COUNTED
    LD HL,EXPECTED_TEXT
    POP AF
    CALL C,PRINT_COUNTED
    CALL PRINT_RETURN
    JP WARM_START
EXPECTED_TEXT:
    .byte $09, " Expected", $E1
SYNTAX_MESSAGE_ONLY:
    OR A
    JR SYNTAX_MESSAGE_TEXT
;; Prints A through OUTPUT_HOOK, unless it is 0.
;; In: A = the character
;; Keeps: AF, BC, DE, HL
PRINT_CHARACTER:
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,[OUTPUT_HOOK]
    OR A
    CALL NZ,JUMP_HL
    POP HL
    POP DE
    POP BC
    POP AF
    RET
PRINTER_OUTPUT:
    PUSH AF
    CALL _PR_CH
    POP AF
    PUSH AF
    CP $0D
    JR Z,PRINTER_LINE_FEED
    LD A,[PRINTER_COLUMNS_LEFT]
    DEC A
    JR NZ,PRINTER_COLUMN
    LD A,$0D
    CALL _PR_CH
PRINTER_LINE_FEED:
    LD A,$0A
    CALL _PR_CH
    LD A,[PRINTER_WIDTH]
PRINTER_COLUMN:
    LD [PRINTER_COLUMNS_LEFT],A
    POP AF
;; The usual OUTPUT_HOOK: waits as SPEED says, then puts the character on the screen (SCREEN_PUT).
SCREEN_OUTPUT:
    PUSH AF
    LD A,[SPEED]
OUTPUT_DELAY:
    LD B,A
OUTPUT_DELAY_INNER:
    INC B
    JR NZ,OUTPUT_DELAY_INNER
    INC A
    JR NZ,OUTPUT_DELAY
    POP AF
    JP SCREEN_PUT
;; Runs the PR statement (token $3D).
STMT_PR:
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$08
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
SET_OUTPUT_HOOK:
    ADD HL,HL
    LD BC,OUTPUT_HOOKS
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD [OUTPUT_HOOK],HL
    RET
;; Runs the IN statement (token $3C).
STMT_IN:
    EXX
    DEC C
    EXX
    INC DE
    CALL GET_BYTE
    LD A,$08
    CP L
    JP C,ILLEGAL_QUANTITY_ERROR
SET_INPUT_HOOK:
    ADD HL,HL
    LD BC,INPUT_HOOKS
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD [INPUT_HOOK],HL
    RET
;; Prints a counted text: a length, then that many characters. A length of 0 prints nothing.
;; In: HL = the text
PRINT_COUNTED:
    LD A,[HL]
    OR A
    RET Z
    PUSH BC
    PUSH HL
    LD C,A
PRINT_COUNTED_NEXT:
    INC HL
    LD A,[HL]
    CALL PRINT_CHARACTER
    DEC C
    JP NZ,PRINT_COUNTED_NEXT
    POP HL
    POP BC
    RET
PRINT_RETURN:
    PUSH HL
    LD HL,RETURN_TEXT
    CALL PRINT_COUNTED
    POP HL
    RET
;; Reads a character through INPUT_HOOK.
;; Keeps: BC, DE, HL
INPUT_CHARACTER:
    PUSH BC
    PUSH HL
    PUSH DE
    LD HL,[INPUT_HOOK]
    CALL JUMP_HL
    POP DE
    POP HL
    POP BC
    RET
;; Starts a new line and prints the prompt, PROMPT_TEXT.
PRINT_PROMPT:
    CALL PRINT_RETURN
    LD HL,PROMPT_TEXT
    JP PRINT_COUNTED
INPUT_LINE:
    LD A,[FLASH_MASK]
    PUSH AF
    XOR A
    LD [FLASH_MASK],A
    LD A,[GRAPHICS_MODE]
    OR A
    JR NZ,INPUT_LINE_START
    LD A,[INVERSE_MASK]
    PUSH AF
    XOR A
    LD [INVERSE_MASK],A
INPUT_LINE_START:
    LD DE,LINE_BUFFER
    LD A,$80
    LD [DE],A
    PUSH HL
    PUSH BC
    EX DE,HL
    PUSH HL
    LD C,[HL]
INPUT_LINE_RESTART:
    INC HL
    INC HL
    LD B,$00
INPUT_LINE_KEY:
    CALL INPUT_CHARACTER
    CP $20
    JR C,INPUT_LINE_CONTROL
    CP $80
    JR NC,INPUT_LINE_CONTROL
    LD [HL],A
    CALL ECHO_CHARACTER
INPUT_LINE_NEXT:
    INC B
    INC HL
    LD A,B
    CP C
    JP C,INPUT_LINE_KEY
    PUSH AF
INPUT_LINE_FULL:
    POP AF
    DEC B
INPUT_LINE_END:
    LD [HL],$00
    LD A,B
    POP DE
    INC DE
    LD [DE],A
    POP BC
    POP HL
    CALL ECHO_RETURN
    LD A,[GRAPHICS_MODE]
    OR A
    JR NZ,INPUT_LINE_DONE
    POP AF
    LD [INVERSE_MASK],A
INPUT_LINE_DONE:
    POP AF
    LD [FLASH_MASK],A
    RET
INPUT_LINE_CONTROL:
    PUSH HL
    PUSH BC
    LD HL,EDIT_KEYS
    LD BC,$0011
    CPIR
    JR NZ,INPUT_LINE_STORE_CONTROL
    LD HL,EDIT_HANDLERS
    ADD HL,BC
    ADD HL,BC
    POP BC
    EX AF,AF'
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX AF,AF'
    EX [SP],HL
    RET
EDIT_KEY_0E:
    LD A,$94
    JR EDIT_ECHO
EDIT_KEY_0F:
    LD A,$97
    JR EDIT_ECHO
EDIT_DIAGONAL:
    SUB $04
EDIT_ECHO:
    CALL ECHO_CHARACTER
    JP INPUT_LINE_KEY
INPUT_LINE_STORE_CONTROL:
    POP BC
    POP HL
    LD [HL],A
    JP INPUT_LINE_NEXT
EDIT_BACKSPACE:
    LD A,B
    OR A
    JP Z,INPUT_LINE_KEY
    DEC B
    DEC HL
    LD A,$08
    CALL ECHO_CHARACTER
    JP INPUT_LINE_KEY
EDIT_RIGHT:
    LD A,[UNDER_CURSOR]
    AND $7F
    LD [HL],A
    LD A,$A1
    CALL ECHO_CHARACTER
    JP INPUT_LINE_NEXT
EDIT_TAB:
    CALL GET_WINDOW_CURSOR
    LD A,D
    AND $03
    NEG
    ADD A,$04
EDIT_TAB_SPACE:
    PUSH AF
    LD [HL],$20
    INC B
    INC HL
    LD A,B
    CP C
    JP NC,INPUT_LINE_FULL
    LD A,$20
    CALL ECHO_CHARACTER
    POP AF
    DEC A
    JR NZ,EDIT_TAB_SPACE
    JP INPUT_LINE_KEY
EDIT_CANCEL:
    POP HL
    PUSH HL
    LD A,$5C
    CALL ECHO_CHARACTER
    CALL ECHO_RETURN
    JP INPUT_LINE_RESTART
EDIT_KEYS:
    .byte $0D, $08, $09, $A1, $A3, $0E, $0F, $18, $A0, $A2, $80, $0C, $A4, $A6, $A7, $A5
    .byte $00
EDIT_HANDLERS:
    .word INPUT_LINE_KEY
    .word EDIT_DIAGONAL
    .word EDIT_DIAGONAL
    .word EDIT_DIAGONAL
    .word EDIT_DIAGONAL
    .word EDIT_ECHO
    .word EDIT_ECHO
    .word EDIT_ECHO
    .word EDIT_ECHO
    .word EDIT_CANCEL
    .word EDIT_KEY_0F
    .word EDIT_KEY_0E
    .word EDIT_BACKSPACE
    .word EDIT_RIGHT
    .word EDIT_TAB
    .word EDIT_BACKSPACE
    .word INPUT_LINE_END
ECHO_CHARACTER:
    PUSH AF
    PUSH HL
    PUSH BC
    PUSH DE
    LD HL,[ECHO_HOOK]
    CALL JUMP_HL
    POP DE
    POP BC
    POP HL
    POP AF
    RET
ECHO_RETURN:
    PUSH HL
    PUSH BC
    LD HL,RETURN_TEXT
    LD B,[HL]
ECHO_RETURN_NEXT:
    INC HL
    LD A,[HL]
    CALL ECHO_CHARACTER
    DJNZ ECHO_RETURN_NEXT
    POP BC
    POP HL
    RET
PARSE_LINE_NUMBER:
    LD HL,$0000
PARSE_LINE_NUMBER_DIGIT:
    LD B,$00
    LD A,[DE]
    AND $0F
    LD C,A
    ADD HL,BC
    JR C,LINE_NUMBER_TOO_BIG
    INC DE
    CALL IS_DIGIT
    RET NC
    ADD HL,HL
    JR C,LINE_NUMBER_TOO_BIG
    LD B,H
    LD C,L
    ADD HL,HL
    JR C,LINE_NUMBER_TOO_BIG
    ADD HL,HL
    JR C,LINE_NUMBER_TOO_BIG
    ADD HL,BC
    JR NC,PARSE_LINE_NUMBER_DIGIT
LINE_NUMBER_TOO_BIG:
    CALL SYNTAX_MESSAGE
    .byte 14, "Number Too Big"
MEASURE_LINE:
    PUSH BC
    LD H,D
    LD L,E
    LD B,$01
    JR MEASURE_LINE_TEST
MEASURE_LINE_NEXT:
    INC A
    LD C,A
    ADD A,B
    LD B,A
    LD A,L
    ADD A,C
    LD L,A
    JR NC,MEASURE_LINE_TEST
    INC H
MEASURE_LINE_TEST:
    LD A,[HL]
    OR A
    JP NZ,MEASURE_LINE_NEXT
    LD A,B
    LD [LINE_LENGTH],A
    POP BC
    RET
FIND_LINE:
    PUSH DE
    LD BC,$0000
    LD HL,[LINE_INDEX_SIZE]
    EX DE,HL
FIND_LINE_SEARCH:
    LD H,D
    LD L,E
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP C,FIND_LINE_NOT_FOUND
    JP Z,FIND_LINE_NOT_FOUND
    ADD HL,BC
    RR H
    LD A,L
    RRA
    AND $FC
    LD L,A
    PUSH HL
    PUSH DE
    EX DE,HL
    LD HL,[LINE_INDEX]
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,[LINE_NUMBER]
    PUSH HL
    OR A
    SBC HL,DE
    POP HL
    POP DE
    JP C,FIND_LINE_LOWER
    JP Z,FIND_LINE_FOUND
    POP BC
    INC BC
    INC BC
    INC BC
    INC BC
    JP FIND_LINE_SEARCH
FIND_LINE_LOWER:
    POP DE
    JP FIND_LINE_SEARCH
FIND_LINE_NOT_FOUND:
    LD HL,[LINE_INDEX]
    ADD HL,BC
    OR A
    POP DE
    RET
FIND_LINE_FOUND:
    LD HL,[LINE_INDEX]
    POP DE
    ADD HL,DE
    SCF
    POP DE
    RET
DELETE_AND_FIND_LINE:
    PUSH DE
    CALL DELETE_LINE
    POP DE
    CALL FIND_LINE
    RET
;; Puts the tokenized line into the program as line LINE_NUMBER, replacing a line with that number.
STORE_LINE:
    EXX
    SET 2,B
    SET 3,B
    EXX
    PUSH IX
    PUSH DE
    CALL FIND_LINE
    CALL C,DELETE_AND_FIND_LINE
    LD B,H
    LD C,L
    LD DE,[LINE_INDEX_SIZE]
    LD HL,[LINE_INDEX]
    ADD HL,DE
    SBC HL,BC
    PUSH HL
    LD H,B
    LD L,C
    LD DE,[LINE_INDEX]
    SBC HL,DE
    PUSH HL
    LD BC,$0004
    LD A,[TOKENIZED_LENGTH]
    ADD A,C
    LD C,A
    RL B
    LD HL,[LINE_INDEX]
    LD D,H
    LD E,L
    SBC HL,BC
    LD BC,[ARRAYS_END]
    INC BC
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JP C,STORE_LINE_NO_ROOM
    LD [LINE_INDEX],HL
    EX DE,HL
    POP BC
    LD A,B
    OR C
    JP Z,STORE_LINE_INDEX
    LDIR
STORE_LINE_INDEX:
    PUSH DE
    POP IX
    LD A,[LINE_NUMBER]
    LD [DE],A
    INC DE
    LD A,[LINE_NUMBER_HIGH]
    LD [DE],A
    LD C,$03
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    POP BC
    LD A,B
    OR C
    JP Z,STORE_LINE_TEXT
    LDIR
STORE_LINE_TEXT:
    LD [IX+$02],E
    LD [IX+$03],D
    LD A,[TOKENIZED_LENGTH]
    LD C,A
    LD B,$00
    POP HL
    LDIR
    LD HL,[LINE_COUNT]
    INC HL
    LD [LINE_COUNT],HL
    ADD HL,HL
    ADD HL,HL
    LD [LINE_INDEX_SIZE],HL
    LD HL,[ARRAYS_END]
    LD [STRINGS_TOP],HL
    LD [STRINGS_START],HL
    LD HL,[LINE_INDEX]
    DEC HL
    LD [VARIABLES_BOTTOM],HL
    POP IX
    RET
STORE_LINE_NO_ROOM:
    POP HL
    POP HL
    POP HL
    POP IX
    LD HL,OUT_OF_MEMORY_TEXT
    JP SYNTAX_MESSAGE_ONLY
DELETE_LINE_NUMBER:
    LD [LINE_NUMBER],HL
DELETE_LINE_IF_FOUND:
    CALL FIND_LINE
    RET NC
DELETE_LINE:
    EXX
    SET 2,B
    SET 3,B
    EXX
    PUSH IX
    PUSH IY
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    CALL MEASURE_LINE
    LD BC,[LINE_INDEX]
    LD HL,[LINE_INDEX_SIZE]
    ADD HL,BC
    LD B,D
    LD C,E
    EX DE,HL
    SBC HL,DE
    PUSH HL
    LD H,B
    LD L,C
    LD D,B
    LD E,C
    DEC DE
    DEC A
    LD B,$00
    LD C,A
    ADD HL,BC
    EX DE,HL
    POP BC
    LD A,B
    OR C
    JP Z,DELETE_LINE_INDEX
    LDDR
DELETE_LINE_INDEX:
    PUSH DE
    PUSH HL
    POP IX
    POP IY
    POP HL
    LD BC,[LINE_COUNT]
    LD DE,$FFFD
    ADD IX,DE
    ADD IY,DE
DELETE_LINE_ENTRY:
    LD A,B
    OR C
    JP Z,DELETE_LINE_DONE
    LD D,[IX+$03]
    LD E,[IX+$02]
    EX DE,HL
    PUSH HL
    OR A
    SBC HL,DE
    POP HL
    EX DE,HL
    JP C,DELETE_LINE_MOVED
    JP NZ,DELETE_LINE_COPY_ENTRY
    LD DE,$FFFC
    ADD IX,DE
    DEC BC
    JP DELETE_LINE_ENTRY
DELETE_LINE_MOVED:
    LD A,[LINE_LENGTH]
    ADD A,E
    LD E,A
    JP NC,DELETE_LINE_COPY_ENTRY
    INC D
DELETE_LINE_COPY_ENTRY:
    LD [IY+$03],D
    LD [IY+$02],E
    LD A,[IX+$01]
    LD [IY+$01],A
    LD A,[IX+$00]
    LD [IY+$00],A
    LD DE,$FFFC
    ADD IX,DE
    ADD IY,DE
    DEC BC
    JP DELETE_LINE_ENTRY
DELETE_LINE_DONE:
    LD DE,$0004
    ADD IY,DE
    LD [LINE_INDEX],IY
    DEC IY
    LD [VARIABLES_BOTTOM],IY
    LD HL,[LINE_COUNT]
    DEC HL
    LD [LINE_COUNT],HL
    ADD HL,HL
    ADD HL,HL
    LD [LINE_INDEX_SIZE],HL
    POP IY
    POP IX
    RET
PRINT_LINE_NUMBER:
    .byte $3A, <LIST_SPACE           ; LD A,[LIST_SPACE], whose high byte is the CCF below
PRINT_WORD_AT_HL:
    CCF
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    .byte $FE                       ; CP: skips the byte below
PRINT_DECIMAL:
    XOR A
PRINT_DECIMAL_PADDED:
    LD [PAD_CHARACTER],A
    PUSH BC
    PUSH HL
    LD HL,POWERS_OF_TEN_WORDS
    LD A,$06
    OR A
    JR PRINT_DECIMAL_POWER
PRINT_DECIMAL_DIGIT:
    POP AF
    DEC A
    JR Z,PRINT_DECIMAL_DONE
    JR C,PRINT_DECIMAL_SIGNIFICANT
    INC E
    DEC E
    JR NZ,PRINT_DECIMAL_SIGNIFICANT
    PUSH AF
    CP $01
    JR Z,PRINT_DECIMAL_PUT
    LD A,[PAD_CHARACTER]
    JR PRINT_DECIMAL_PRINT
PRINT_DECIMAL_SIGNIFICANT:
    SCF
    PUSH AF
PRINT_DECIMAL_PUT:
    LD A,E
    OR $30
PRINT_DECIMAL_PRINT:
    CALL PRINT_CHARACTER
    POP AF
    EX DE,HL
    POP HL
PRINT_DECIMAL_POWER:
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    PUSH AF
    LD E,$00
PRINT_DECIMAL_SUBTRACT:
    LD A,H
    CP B
    JR NZ,PRINT_DECIMAL_COMPARED
    LD A,L
    CP C
PRINT_DECIMAL_COMPARED:
    JR C,PRINT_DECIMAL_DIGIT
    SBC HL,BC
    INC E
    JR PRINT_DECIMAL_SUBTRACT
PRINT_DECIMAL_DONE:
    POP HL
    POP HL
    POP BC
    RET
LIST_KEYWORD:
    LD A,[LIST_SPACE]
    OR A
    JP NZ,LIST_KEYWORD_SPACE
    LD A,[DE]
    CP $07
    JR NZ,LIST_KEYWORD_SPACE
    DEC C
    LD A,$3F
    JP PRINT_CHARACTER
LIST_KEYWORD_SPACE:
    DEC C
    LD A,[DE]
    CP $01
    JR Z,LIST_KEYWORD_TEXT
    LD A,[LIST_SPACE]
    CALL PRINT_CHARACTER
    LD A,[DE]
LIST_KEYWORD_TEXT:
    CALL FIND_STATEMENT_NAME
    JP PRINT_COUNTED
LIST_TOKEN:
    DEC C
    INC DE
    LD A,[DE]
    LD B,A
    AND $E0
    RL A
    JP C,LIST_OPERAND
    LD HL,FATAL_ERROR_TEXT
    JP SYNTAX_MESSAGE_ONLY
LIST_OPERAND:
    JP NZ,LIST_OPERATOR
    LD A,B
    CP $8A
    JP C,LIST_SMALL_NUMBER
    INC DE
    JP Z,LIST_BYTE_NUMBER
    CP $8B
    JP Z,LIST_WORD_NUMBER
    CP $90
    JP Z,LIST_TEXT
    CP $91
    JP C,LIST_VARIABLE
    JP Z,LIST_STRING
    CP $92
    JP Z,LIST_FLOAT
    LD HL,FATAL_ERROR_TEXT
    CALL SYNTAX_MESSAGE_ONLY
LIST_SMALL_NUMBER:
    AND $0F
    OR $30
    CALL PRINT_CHARACTER
    RET
LIST_BYTE_NUMBER:
    LD A,[DE]
    PUSH DE
    LD D,$00
    LD E,A
    CALL PRINT_DECIMAL
    POP DE
    DEC C
    RET
LIST_WORD_NUMBER:
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    CALL PRINT_DECIMAL
    EX DE,HL
    DEC C
    DEC C
    RET
LIST_VARIABLE:
    LD A,B
    AND $03
    LD H,A
    LD A,[DE]
    LD L,A
    PUSH DE
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    LD DE,[SYMBOL_TABLE]
    ADD HL,DE
    LD A,[HL]
    LD D,A
    LD A,D
    AND $40
    CALL NZ,LIST_FN
    LD A,D
    AND $03
    JR Z,LIST_VARIABLE_STORED_NAME
    LD B,A
    INC HL
    INC HL
LIST_SHORT_NAME:
    INC HL
    LD A,[HL]
    CALL PRINT_CHARACTER
    DJNZ LIST_SHORT_NAME
LIST_VARIABLE_NAME:
    LD B,D
    POP DE
    INC DE
    LD A,[DE]
    DEC C
    OR A
    JR Z,LIST_VARIABLE_SUFFIX
    LD H,B
    LD B,A
LIST_VARIABLE_NAME_NEXT:
    INC DE
    DEC C
    LD A,[DE]
    CALL PRINT_CHARACTER
    DJNZ LIST_VARIABLE_NAME_NEXT
    LD B,H
LIST_VARIABLE_SUFFIX:
    DEC C
    LD A,B
    AND $30
    CP $20
    JR NZ,LIST_VARIABLE_INTEGER
    LD A,$24
    JP PRINT_CHARACTER
LIST_VARIABLE_INTEGER:
    CP $10
    RET NZ
    LD A,$25
    JP PRINT_CHARACTER
LIST_VARIABLE_STORED_NAME:
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,C
    LD BC,[ARRAYS_START]
    ADD HL,BC
    LD C,A
    CALL PRINT_COUNTED
    JP LIST_VARIABLE_NAME
LIST_FN:
    PUSH HL
    LD HL,FN_TEXT
    CALL PRINT_COUNTED
    POP HL
    RET
LIST_TEXT:
    EX DE,HL
    CALL PRINT_COUNTED
    LD B,$00
    LD C,[HL]
    ADD HL,BC
    EX DE,HL
    LD C,$00
    RET
LIST_STRING:
    EX DE,HL
    LD A,$22
    CALL PRINT_CHARACTER
    LD B,[HL]
    DEC C
    LD A,C
    SUB B
    LD C,A
    CALL PRINT_COUNTED
    LD A,$22
    CALL PRINT_CHARACTER
    LD A,C
    LD C,B
    LD B,$00
    ADD HL,BC
    LD C,A
    EX DE,HL
    RET
LIST_OPERATOR:
    LD A,B
    CALL IS_SPACED_OPERATOR
    LD A,$20
    PUSH AF
    CALL C,PRINT_CHARACTER
    LD A,B
    CALL FIND_OPERATOR_NAME
    CALL PRINT_COUNTED
    POP AF
    CALL C,PRINT_CHARACTER
    LD A,B
    CP $B2
    JP NZ,LIST_OPERATOR_COMMA
    INC DE
    JP LIST_STATEMENT
LIST_OPERATOR_COMMA:
    CP $B9
    JP NZ,LIST_OPERATOR_SEMICOLON
    LD A,$20
    JP PRINT_CHARACTER
LIST_OPERATOR_SEMICOLON:
    CP $BA
    RET NZ
    LD A,$20
    JP PRINT_CHARACTER
IS_SPACED_OPERATOR:
    LD A,[LIST_SPACE]
    OR A
    LD A,B
    JR Z,IS_SPACED_WORD
    CP $A5
IS_SPACED_OPERATOR_RANGE:
    CCF
    RET NC
    CP $B5
    RET
IS_SPACED_WORD:
    CP $AB
    JR IS_SPACED_OPERATOR_RANGE
FIND_STATEMENT_NAME:
    PUSH BC
    LD HL,STATEMENT_TABLE
    LD BC,$0003
    JP FIND_NAME
FIND_OPERATOR_NAME:
    PUSH BC
    LD HL,OPERATOR_TABLE + 1
    LD BC,$0001
FIND_NAME:
    PUSH DE
    LD D,$00
FIND_NAME_NEXT:
    CP [HL]
    ADD HL,BC
    JP Z,FIND_NAME_DONE
    LD E,[HL]
    INC HL
    ADD HL,DE
    JP FIND_NAME_NEXT
FIND_NAME_DONE:
    POP DE
    POP BC
    RET
LIST_STATEMENT:
    LD A,[DE]
    LD C,A
    INC DE
    CALL LIST_KEYWORD
    INC C
    DEC C
    RET Z
    LD A,$20
    CALL PRINT_CHARACTER
LIST_STATEMENT_TOKEN:
    CALL LIST_TOKEN
    LD A,C
    OR A
    JP NZ,LIST_STATEMENT_TOKEN
    RET
LIST_STATEMENTS:
    LD A,[DE]
    LD H,$00
    LD L,A
    ADD HL,DE
    INC HL
    PUSH HL
    CALL LIST_STATEMENT
    POP DE
    LD A,[DE]
    OR A
    RET Z
    LD HL,COLON_TEXT
    CALL PRINT_COUNTED
    JP LIST_STATEMENTS
LIST_LINE:
    PUSH BC
    CALL PRINT_LINE_NUMBER
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    CALL LIST_STATEMENTS
    POP HL
    CALL PRINT_RETURN
    POP BC
    RET
LIST_FLOAT:
    LD A,[DE]
    LD [FAC],A
    INC DE
    LD A,[DE]
    LD [FAC + 1],A
    INC DE
    LD A,[DE]
    LD [FAC + 2],A
    INC DE
    LD A,[DE]
    LD [FAC_SIGN],A
    INC DE
    LD A,[DE]
    LD [FAC_EXPONENT],A
    PUSH DE
    PUSH BC
    CALL PRINT_NUMBER_FAC
    POP BC
    POP DE
    LD A,C
    SUB $05
    LD C,A
    RET
KEEP_STRING:
    LD HL,[STRINGS_START]
    LD C,[HL]
    INC HL
    LD B,[HL]
    DEC HL
    LD A,[BC]
    CP L
    JR NZ,KEEP_STRING_DROP
    INC BC
    LD A,[BC]
    CP H
    JR NZ,KEEP_STRING_DROP
    DEC BC
    INC HL
    INC HL
    LD A,[HL]
    LD H,B
    LD L,C
    CALL ALLOCATE_STRING
    LD C,[HL]
    INC HL
    LD B,[HL]
    DEC HL
    LD A,L
    LD [BC],A
    INC BC
    LD A,H
    LD [BC],A
    INC HL
    INC HL
    LD A,[HL]
    OR A
    JR Z,KEEP_STRING_EMPTY
    INC HL
    PUSH DE
    EX DE,HL
    LD HL,[STRINGS_START]
    INC HL
    INC HL
    INC HL
    LD C,A
    LD B,$00
    LDIR
    LD [STRINGS_START],HL
    POP DE
    RET
KEEP_STRING_EMPTY:
    LD HL,[STRINGS_START]
    INC HL
    INC HL
KEEP_STRING_SKIP:
    INC HL
KEEP_STRING_NEXT:
    LD [STRINGS_START],HL
    RET
KEEP_STRING_DROP:
    INC HL
    INC HL
    LD A,[HL]
    INC HL
    ADD A,L
    LD L,A
    JR NC,KEEP_STRING_NEXT
    JR KEEP_STRING_SKIP
RESERVE_STRING_SPACE:
    PUSH HL
    PUSH BC
    PUSH AF
    LD L,A
    LD H,$00
    CALL CHECK_MEMORY
    LD HL,[STRINGS_START]
    LD A,[STRINGS_TOP]
    CP L
    JR NZ,RESERVE_STRING_SPACE_RUNNING
    LD A,[STRINGS_TOP + 1]
    CP H
    JR Z,RESERVE_STRING_SPACE_TOP
RESERVE_STRING_SPACE_RUNNING:
    EXX
    BIT 2,B
    EXX
    JR NZ,RESERVE_STRING_SPACE_TOP
RESERVE_STRING_SPACE_NEXT:
    INC HL
    INC HL
    LD C,[HL]
    POP AF
    SUB $03
    JR C,RESERVE_STRING_SPACE_KEEP
    SUB C
RESERVE_STRING_SPACE_KEEP:
    PUSH AF
    CALL KEEP_STRING
    POP AF
    JR C,RESERVE_STRING_SPACE_DONE
    PUSH AF
    LD HL,[STRINGS_START]
    JP RESERVE_STRING_SPACE_NEXT
RESERVE_STRING_SPACE_TOP:
    POP AF
    LD C,A
    LD B,$00
    ADD HL,BC
    LD [STRINGS_START],HL
    LD [STRINGS_TOP],HL
RESERVE_STRING_SPACE_DONE:
    POP BC
    POP HL
    RET
CLASSIFY_CHARACTER:
    CALL SKIP_SPACES
    RET Z
    PUSH DE
    LD BC,$0001
    CALL IS_LETTER
    JP C,CLASSIFY_WORD
    INC B
    CALL IS_DIGIT
    JP C,CLASSIFY_NUMBER
    INC B
    CP $3A
    JR Z,CLASSIFY_DONE
    AND $FC
    CP $3C
    JR NZ,CLASSIFY_OTHER
    LD A,[DE]
    INC A
    AND $03
    JR Z,CLASSIFY_QUESTION_MARK
    INC DE
    BIT 0,A
    JR Z,CLASSIFY_EQUAL_PAIR
    EX DE,HL
    XOR $3F
    CP [HL]
    JP Z,CLASSIFY_TWO_CHARACTER
    LD A,$3D
    CP [HL]
    JP NZ,CLASSIFY_OTHER_RESTORE
CLASSIFY_TWO_CHARACTER:
    EX DE,HL
CLASSIFY_OPERATOR_PAIR:
    INC C
    POP DE
    SCF
    RET
CLASSIFY_EQUAL_PAIR:
    LD A,[DE]
    AND $FD
    CP $3C
    JP Z,CLASSIFY_OPERATOR_PAIR
    .byte $3E                       ; LD A,: skips the byte below
CLASSIFY_OTHER_RESTORE:
    EX DE,HL
CLASSIFY_OTHER:
    SCF
CLASSIFY_DONE:
    POP DE
    RET
CLASSIFY_NUMBER_NEXT:
    INC C
CLASSIFY_NUMBER:
    INC DE
    CALL IS_DIGIT
    JP C,CLASSIFY_NUMBER_NEXT
    POP DE
    SCF
    RET
CLASSIFY_WORD_NEXT:
    INC C
CLASSIFY_WORD:
    INC DE
    CALL IS_LETTER
    JP C,CLASSIFY_WORD_NEXT
    CALL IS_DIGIT
    JP C,CLASSIFY_WORD_NEXT
    POP DE
    SCF
    RET
CLASSIFY_QUESTION_MARK:
    LD B,$00
    POP DE
    SCF
    RET
FIND_STATEMENT_WORD:
    LD A,$03
    LD HL,STATEMENT_TABLE
    JP FIND_WORD
FIND_OPERATOR_WORD:
    LD A,$01
    LD HL,OPERATOR_TABLE + 1
FIND_WORD:
    PUSH BC
    PUSH DE
    LD D,$00
    LD E,A
    LD B,C
FIND_WORD_NEXT:
    LD A,[HL]
    OR A
    JP Z,FIND_WORD_NONE
    ADD HL,DE
    LD C,[HL]
    INC HL
    EX DE,HL
    EX [SP],HL
    CALL COMPARE_WORD
    EX [SP],HL
    EX DE,HL
    JP NZ,FIND_WORD_SKIP
    DEC HL
    OR A
    SBC HL,DE
    SCF
    LD A,[HL]
    POP DE
    POP BC
    RET
FIND_WORD_SKIP:
    LD A,C
    ADD A,L
    LD L,A
    JP NC,FIND_WORD_NEXT
    INC H
    JP FIND_WORD_NEXT
FIND_WORD_NONE:
    POP DE
    POP BC
    XOR A
    RET
FIND_KEYWORD:
    CALL FIND_STATEMENT_WORD
    RET C
    JP FIND_OPERATOR_WORD
;; Tokenizes the line at DE, statement by statement, into TOKEN_BUFFER, ending it with a 0; a line whose
;; statements aren't separated by colons gets Meaning Of Line Unclear.
TOKENIZE_LINE:
    LD HL,$0000
    LD [TOKEN_FLAGS],HL
    LD HL,TOKEN_BUFFER
    LD [TOKEN_POINTER],HL
TOKENIZE_LINE_STATEMENT:
    CALL TOKENIZE_STATEMENT
    CALL STATEMENT_SEPARATOR
    JP C,TOKENIZE_LINE_STATEMENT
    JP Z,TOKENIZE_LINE_END
    CALL SYNTAX_MESSAGE
    .byte 39, "Meaning Of Line Unclear", $0D, " ':' Expected ?"
TOKENIZE_LINE_END:
    XOR A
    CALL EMIT_TOKEN
    LD HL,[TOKEN_POINTER]
    LD BC,TOKEN_BUFFER
    OR A
    SBC HL,BC
    LD A,H
    OR A
    JP Z,TOKENIZE_LINE_DONE
LINE_TOO_LONG:
    CALL SYNTAX_MESSAGE
    .byte 13, "Line Too Long"
TOKENIZE_LINE_DONE:
    LD A,L
    LD [TOKENIZED_LENGTH],A
    CALL RESOLVE_REFERENCES
    LD DE,TOKEN_BUFFER
    RET
TOKENIZE_STATEMENT:
    PUSH BC
    LD BC,[TOKEN_POINTER]
    XOR A
    CALL EMIT_TOKEN
    CALL TOKENIZE_KEYWORD
    LD HL,[TOKEN_POINTER]
    OR A
    SBC HL,BC
    LD A,L
    DEC A
    LD [BC],A
    POP BC
    RET
STATEMENT_SEPARATOR:
    CALL SKIP_SPACES
    RET Z
    CP $3A
    JP Z,STATEMENT_SEPARATOR_NEXT
    OR A
    RET
STATEMENT_SEPARATOR_NEXT:
    INC DE
    CALL SKIP_SPACES
    RET Z
    CP $3A
    JP Z,STATEMENT_SEPARATOR_NEXT
    SCF
    RET
TOKENIZE_KEYWORD:
    PUSH BC
    CALL CLASSIFY_CHARACTER
    JP NC,TOKENIZE_KEYWORD_DONE
    LD A,B
    OR A
    JP Z,TOKENIZE_KEYWORD_FIND
    LD A,[DE]
    CP $26
    JR Z,TOKENIZE_KEYWORD_FIND
UNKNOWN_KEYWORD:
    CALL SYNTAX_MESSAGE
    .byte 15, "Illegal Command"
TOKENIZE_KEYWORD_FIND:
    CALL FIND_STATEMENT_WORD
    JP NC,TOKENIZE_IMPLIED_LET
    CALL EMIT_TOKEN
    CALL ADVANCE_TEXT
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP TOKENIZE_SYNTAX
TOKENIZE_IMPLIED_LET:
    LD A,$01
    CALL EMIT_TOKEN
    LD HL,SYNTAX_TABLE
TOKENIZE_SYNTAX:
    LD A,[HL]
    OR A
    JP Z,TOKENIZE_KEYWORD_DONE
    INC HL
TOKENIZE_SYNTAX_STEP:
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH AF
    PUSH HL
    PUSH BC
    LD HL,TOKENIZE_SYNTAX_STEP_DONE
    EX [SP],HL
    JP [HL]
TOKENIZE_SYNTAX_STEP_DONE:
    POP HL
    POP AF
    DEC A
    JP NZ,TOKENIZE_SYNTAX_STEP
TOKENIZE_KEYWORD_DONE:
    POP BC
    RET
FIND_SYMBOL:
    PUSH BC
    LD HL,[SYMBOL_COUNT]
    PUSH HL
    AND $78
    LD B,A
    LD HL,[SYMBOL_TABLE]
    JR FIND_SYMBOL_NEXT
FIND_SYMBOL_ENTRY:
    LD A,[HL]
    EX AF,AF'
    LD A,[HL]
    AND $78
    CP B
    INC HL
    INC HL
    INC HL
    JP NZ,FIND_SYMBOL_SKIP
    PUSH BC
    PUSH HL
    LD A,C
    CP $03
    JR C,FIND_SYMBOL_NAME
    LD A,$02
FIND_SYMBOL_NAME:
    EX AF,AF'
    AND $03
    JP NZ,FIND_SYMBOL_SHORT_NAME
    LD A,C
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD HL,[ARRAYS_START]
    ADD HL,BC
    LD C,A
    LD B,[HL]
    INC HL
    JR FIND_SYMBOL_COMPARE
FIND_SYMBOL_SHORT_NAME:
    LD B,A
    EX AF,AF'
    LD C,A
FIND_SYMBOL_COMPARE:
    CALL COMPARE_WORD
    POP HL
    POP BC
    JP Z,FIND_SYMBOL_FOUND
FIND_SYMBOL_SKIP:
    INC HL
    INC HL
FIND_SYMBOL_NEXT:
    EX [SP],HL
    LD A,H
    OR L
    DEC HL
    EX [SP],HL
    JP NZ,FIND_SYMBOL_ENTRY
    INC SP
    INC SP
    POP BC
    RET
FIND_SYMBOL_FOUND:
    DEC HL
    DEC HL
    DEC HL
    LD A,[HL]
    EX AF,AF'
    POP BC
    LD HL,[SYMBOL_COUNT]
    DEC HL
    OR A
    SBC HL,BC
    LD A,H
    OR $8C
    LD H,A
    POP BC
    EX AF,AF'
    SCF
    RET
TOO_MANY_SYMBOLS:
    LD HL,$0000
    LD [TOKEN_FLAGS],HL
    CALL SYNTAX_MESSAGE
    .byte 27, "Too Many Variables Declared"
ADD_SYMBOL:
    LD HL,$0000
ADD_SYMBOL_TYPED:
    PUSH HL
    PUSH AF
    CALL FIND_SYMBOL
    JP C,ADD_SYMBOL_FOUND
    LD HL,[SYMBOL_COUNT]
    INC HL
    LD A,$FC
    AND H
    JR NZ,TOO_MANY_SYMBOLS
    PUSH DE
    PUSH BC
    LD A,$05
    CALL RESERVE_STRING_SPACE
    LD HL,[ARRAYS_END]
    LD D,H
    LD E,L
    LD BC,[ARRAYS_START]
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    LD HL,$0005
    ADD HL,DE
    LD [ARRAYS_END],HL
    EX DE,HL
    JR Z,ADD_SYMBOL_ENTRY
    DEC DE
    DEC HL
    LDDR
    INC HL
    INC DE
ADD_SYMBOL_ENTRY:
    POP BC
    LD [ARRAYS_START],DE
    POP DE
    LD B,C
    LD A,C
    CP $03
    JR C,ADD_SYMBOL_FLAGS
    LD B,$02
ADD_SYMBOL_FLAGS:
    POP AF
    LD [INPUT_POINTER],A
    ADD A,$40
    LD A,[INPUT_POINTER]
    JP M,ADD_SYMBOL_STORE
    OR B
    LD C,B
ADD_SYMBOL_STORE:
    LD [HL],A
    ADD A,$40
    LD A,C
    POP BC
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD B,$00
    LD C,A
    JP P,ADD_SYMBOL_NAME
    PUSH DE
    PUSH HL
    INC A
    CALL RESERVE_STRING_SPACE
    LD HL,[ARRAYS_END]
    LD DE,[ARRAYS_START]
    OR A
    SBC HL,DE
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,[ARRAYS_END]
    POP DE
    LD [HL],C
    INC HL
    EX DE,HL
    LDIR
    LD [ARRAYS_END],DE
    JR ADD_SYMBOL_DONE
ADD_SYMBOL_NAME:
    LD A,[DE]
    CALL IS_UPPER_CASE
    JR NC,ADD_SYMBOL_NAME_STORE
    OR $20
ADD_SYMBOL_NAME_STORE:
    LD [HL],A
    INC DE
    CPI
    JP PE,ADD_SYMBOL_NAME
ADD_SYMBOL_DONE:
    LD HL,[SYMBOL_COUNT]
    INC HL
    LD [SYMBOL_COUNT],HL
    DEC HL
    LD A,$8C
    OR H
    LD H,A
    RET
ADD_SYMBOL_FOUND:
    POP AF
    POP AF
    RET
TOO_MANY_REFERENCES:
    LD HL,$0000
    LD [TOKEN_FLAGS],HL
    CALL SYNTAX_MESSAGE
    .byte 21, "Statement Too Complex"
NOTE_REFERENCE:
    PUSH BC
    PUSH DE
    LD HL,[TOKEN_FLAGS]
    LD A,H
    OR L
    JR NZ,NOTE_REFERENCE_ADD
    LD A,$FD
    LD HL,TOKEN_FLAGS
    CALL ALLOCATE_STRING
    LD [TOKEN_FLAGS],HL
    INC HL
    INC HL
    INC HL
    LD [HL],$00
NOTE_REFERENCE_ADD:
    LD HL,[TOKEN_FLAGS]
    INC HL
    INC HL
    INC HL
    LD D,$00
    LD E,[HL]
    INC [HL]
    INC HL
    LD A,$29
    CP E
    JR C,TOO_MANY_REFERENCES
    EX DE,HL
    ADD HL,HL
    LD B,H
    LD C,L
    ADD HL,HL
    ADD HL,BC
    ADD HL,DE
    POP DE
    POP BC
    LD [HL],B
    INC HL
    LD [HL],C
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    INC HL
    LD BC,[TOKEN_POINTER]
    LD [HL],B
    INC HL
    LD [HL],C
    RET
RESOLVE_REFERENCES:
    LD HL,[TOKEN_FLAGS]
    LD A,H
    OR L
    RET Z
    INC HL
    INC HL
    INC HL
    LD B,[HL]
    INC B
    DEC B
    RET Z
RESOLVE_REFERENCE:
    INC HL
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    INC HL
    PUSH BC
    PUSH HL
    CALL ADD_SYMBOL
    POP DE
    EX DE,HL
    LD B,[HL]
    INC HL
    LD C,[HL]
    LD A,D
    LD [BC],A
    INC BC
    LD A,E
    LD [BC],A
    POP BC
    DJNZ RESOLVE_REFERENCE
    LD HL,$0000
    LD [TOKEN_FLAGS],HL
    RET
;; Adds A to the tokens being built at TOKEN_POINTER, and reports Line Too Long when the pointer's low byte
;; comes round to $77, 256 bytes on from TOKEN_BUFFER.
;; In: A = the byte
;; Keeps: A, BC, DE, HL
EMIT_TOKEN:
    PUSH HL
    LD HL,[TOKEN_POINTER]
    LD [HL],A
    INC HL
    LD [TOKEN_POINTER],HL
    LD H,A
    LD A,L
    CP $77
    LD A,H
    POP HL
    RET NZ
    JP LINE_TOO_LONG
ADVANCE_TEXT:
    LD B,$00
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    RET
EXPECT_COMMA:
    LD A,$B9
    JR EXPECT_OPERATOR
EXPECT_SEMICOLON:
    LD A,$BA
    JR EXPECT_OPERATOR
EXPECT_PLUS:
    LD A,$A0
    JR EXPECT_OPERATOR
EXPECT_MINUS:
    LD A,$A1
    JR EXPECT_OPERATOR
EXPECT_NOT:
    LD A,$AD
    JR EXPECT_OPERATOR
EXPECT_OPEN:
    LD A,$B7
    JR EXPECT_OPERATOR
EXPECT_CLOSE:
    LD A,$B8
EXPECT_OPERATOR:
    PUSH HL
    LD H,A
    CALL CLASSIFY_CHARACTER
    LD B,H
    POP HL
    RET NC
    CALL FIND_OPERATOR_WORD
    RET NC
    CP B
    SCF
    CCF
    RET NZ
    CALL EMIT_TOKEN
    CALL ADVANCE_TEXT
    SCF
    RET
TOKENIZE_PREFIXES:
    CALL EXPECT_NOT
    JR NC,TOKENIZE_PREFIXES_SIGN
TOKENIZE_PREFIXES_NEXT:
    CALL EXPECT_NOT
    JR C,TOKENIZE_PREFIXES_NEXT
    CALL TOKENIZE_SIGNS
    CCF
    JR NC,TOKENIZE_PREFIXES_NEXT
    RET
TOKENIZE_PREFIXES_SIGN:
    CALL TOKENIZE_SIGNS
    RET NC
    JR TOKENIZE_PREFIXES_NEXT
TOKENIZE_SIGNS:
    CALL EXPECT_PLUS
    JR NC,TOKENIZE_SIGNS_MINUS
TOKENIZE_SIGNS_NEXT:
    CALL EXPECT_PLUS
    JR C,TOKENIZE_SIGNS_NEXT
    CALL EXPECT_MINUS
    CCF
    JR NC,TOKENIZE_SIGNS_NEXT
    RET
TOKENIZE_SIGNS_MINUS:
    CALL EXPECT_MINUS
    RET NC
    JR TOKENIZE_SIGNS_NEXT
TOKENIZE_OPERAND:
    PUSH BC
    CALL TOKENIZE_PREFIXES
    LD HL,TOKENIZE_OPERAND_DONE
    JR NC,TOKENIZE_OPERAND_KIND_CHECK
    LD HL,EXPRESSION_EXPECTED
TOKENIZE_OPERAND_KIND_CHECK:
    PUSH HL
    CALL CLASSIFY_CHARACTER
    RET NC
    POP HL
    CALL TOKENIZE_OPERAND_KIND
    SCF
TOKENIZE_OPERAND_DONE:
    POP BC
    RET
TOKENIZE_OPERAND_KIND:
    DEC B
    JP Z,TOKENIZE_NUMBER
    INC B
    JP Z,TOKENIZE_VARIABLE
    LD A,[DE]
    CP $2E
    JP Z,TOKENIZE_NUMBER
    CP $22
    JP Z,TOKENIZE_STRING
    CALL EXPECT_OPEN
    JR C,TOKENIZE_PARENTHESES
    POP BC
    POP BC
    RET
TOKENIZE_PARENTHESES:
    CALL TOKENIZE_EXPRESSION
    PUSH HL
    CALL EXPECT_CLOSE
    JP NC,CLOSE_EXPECTED
    POP AF
    AND $01
    RET
TOKENIZE_BINARY_OPERATOR:
    PUSH BC
    PUSH HL
    CALL CLASSIFY_CHARACTER
    JR NC,TOKENIZE_BINARY_OPERATOR_DONE
    CALL FIND_OPERATOR_WORD
    JR NC,TOKENIZE_BINARY_OPERATOR_DONE
    CP $AD
    JR NC,TOKENIZE_BINARY_OPERATOR_DONE
    CALL EMIT_TOKEN
    CALL ADVANCE_TEXT
    SCF
TOKENIZE_BINARY_OPERATOR_DONE:
    POP HL
    POP BC
    RET
OPERATOR_TYPES:
    .byte $42, $82, $81, $81, $80, $03, $03, $03, $03, $03, $03, $84, $85, $30, $14
OPERAND_EXPECTED:
    CALL SYNTAX_MESSAGE
    .byte 16, "Illegal Equation"
TOKENIZE_EXPRESSION:
    LD C,$0F
    CALL TOKENIZE_OPERAND
    RET NC
    LD B,A
    LD H,A
    JR TOKENIZE_EXPRESSION_OPERATOR
TOKENIZE_EXPRESSION_OPERAND:
    CALL TOKENIZE_OPERAND
    JP NC,OPERAND_EXPECTED
    LD H,A
TOKENIZE_EXPRESSION_OPERATOR:
    CALL SKIP_SPACES
    PUSH DE
    CALL TOKENIZE_BINARY_OPERATOR
    LD L,$0F
    JR NC,TOKENIZE_EXPRESSION_CHECK_TYPES
    PUSH HL
    SUB $A0
    LD HL,OPERATOR_TYPES
    ADD A,L
    LD L,A
    JR NC,TOKENIZE_EXPRESSION_TYPE
    INC H
TOKENIZE_EXPRESSION_TYPE:
    LD A,[HL]
    POP HL
    LD L,A
    AND $F0
    OR H
    LD H,A
    LD A,$0F
    AND L
    LD L,A
    JR TOKENIZE_EXPRESSION_COMPARE
TOKENIZE_EXPRESSION_HIGHER:
    PUSH BC
    LD B,H
    LD C,L
    CALL TOKENIZE_EXPRESSION_OPERAND
    POP BC
    LD A,L
TOKENIZE_EXPRESSION_COMPARE:
    CP C
    JR C,TOKENIZE_EXPRESSION_HIGHER
TOKENIZE_EXPRESSION_CHECK_TYPES:
    BIT 3,C
    JR NZ,TOKENIZE_EXPRESSION_DONE
    LD A,B
    RLCA
    AND H
    RRA
    JR C,TYPE_MISMATCH_MESSAGE
    LD A,B
    XOR H
    RRA
    JR C,TYPE_MISMATCH_MESSAGE
    BIT 6,B
TOKENIZE_EXPRESSION_DONE:
    POP BC
    SCF
    RET NZ
    RES 0,H
    RET
TYPE_MISMATCH_MESSAGE:
    POP DE
    LD HL,TYPE_MISMATCH_TEXT
    PUSH HL
    JP SYNTAX_MESSAGE
    ; Not reached.
    CALL SYNTAX_NUMBER_OPTIONAL
    RET
SYNTAX_NUMBER:
    CALL SYNTAX_NUMBER_OPTIONAL
    CALL SYNTAX_EXPECTED
    .byte 16, "Numeric Equation"
    .byte $CD, $4C, $3A, $C9
SYNTAX_STRING:
    CALL SYNTAX_STRING_OPTIONAL
    CALL SYNTAX_EXPECTED
    .byte 15, "String Equation"
SYNTAX_STRING_OPTIONAL:
    LD B,$01
    .byte $21                       ; LD HL,: skips the two bytes below
SYNTAX_NUMBER_OPTIONAL:
    LD B,$00
    PUSH BC
    CALL TOKENIZE_EXPRESSION
    POP BC
    RET NC
    LD A,H
    AND $01
    CP B
    RET NZ
    INC SP
    INC SP
    RET
SYNTAX_EXPRESSION_OPTIONAL:
    CALL SYNTAX_EXPRESSION_ANY
    RET
SYNTAX_EXPRESSION:
    CALL SYNTAX_EXPRESSION_ANY
EXPRESSION_EXPECTED:
    CALL SYNTAX_EXPECTED
    .byte 8, "Equation"
SYNTAX_EXPRESSION_ANY:
    CALL TOKENIZE_EXPRESSION
    RET NC
    INC SP
    INC SP
    RET
SYNTAX_OPTIONAL_NUMBER:
    CALL EXPECT_COMMA
    RET NC
    JP SYNTAX_NUMBER
SYNTAX_AT:
    LD A,$B1
    CALL EXPECT_OPERATOR
    RET NC
    CALL SYNTAX_NUMBER
    CALL SYNTAX_COMMA
    JP SYNTAX_NUMBER
SYNTAX_FOR_VARIABLE:
    CALL SYNTAX_VARIABLE
    AND $01
    PUSH AF
    CALL SYNTAX_EQUAL
    POP AF
    JR Z,SYNTAX_LET_VALUE
    CALL SYNTAX_EXPECTED
    .byte 13, "Real Variable"
SYNTAX_LET:
    CALL SYNTAX_VARIABLE
    PUSH AF
    CALL EXPECT_EQUAL
    POP AF
SYNTAX_LET_VALUE:
    RRA
    JP NC,SYNTAX_NUMBER
    JP SYNTAX_STRING
SYNTAX_THEN:
    CALL SYNTAX_THEN_OR_GOTO
    CALL SYNTAX_EXPECTED
    .byte 6, "'THEN'"
SYNTAX_THEN_OR_GOTO:
    LD A,$AE
    CALL EXPECT_OPERATOR
    JR C,SYNTAX_GOTO_LINE
    CP $B2
    RET NZ
    POP HL
    CALL ADVANCE_TEXT
    CALL CLASSIFY_CHARACTER
    JP NC,UNKNOWN_KEYWORD
    DEC B
    JR Z,SYNTAX_THEN_LINE
    INC B
    JP NZ,UNKNOWN_KEYWORD
    LD A,$B2
    CALL EMIT_TOKEN
    JP TOKENIZE_STATEMENT
SYNTAX_THEN_LINE:
    LD A,$B3
    CALL EMIT_TOKEN
    .byte $3E                       ; LD A,: skips the byte below
SYNTAX_GOTO_LINE:
    POP HL
    JP SYNTAX_LINE_NUMBER
SYNTAX_STEP:
    LD A,$B0
    CALL EXPECT_OPERATOR
    RET NC
    JP SYNTAX_NUMBER
SYNTAX_HPLOT:
    LD A,$B4
    CALL EXPECT_OPERATOR
SYNTAX_HPLOT_POINT:
    CALL SYNTAX_NUMBER
    CALL SYNTAX_COMMA
    CALL SYNTAX_NUMBER
    LD A,$B4
    CALL EXPECT_OPERATOR
    JP C,SYNTAX_HPLOT_POINT
    RET
SYNTAX_DEF:
    CALL SYNTAX_FN_NAME
    CALL SYNTAX_EXPECTED
    .byte 19, "'FN<function name>'"
FN_TEXT:
    .byte $03
FN_WORD:
    .byte $46, $4E, $20
SYNTAX_FN_NAME:
    CALL CLASSIFY_CHARACTER
    RET NC
    LD A,C
    CP $02
    RET C
    LD BC,$0202
    LD HL,FN_WORD
    CALL COMPARE_WORD
    RET NZ
    PUSH DE
    INC DE
    INC DE
    CALL CLASSIFY_CHARACTER
    POP DE
    RET NC
    INC B
    DEC B
    RET NZ
    POP HL
    JP SYNTAX_FOR_VARIABLE
GOTO_OR_GOSUB_EXPECTED:
    CALL SYNTAX_EXPECTED
    .byte 17, "'GOTO' or 'GOSUB'"
SYNTAX_ON:
    LD A,$AE
    CALL EXPECT_OPERATOR
    JR C,SYNTAX_ON_LINES
    LD A,$AF
    CALL EXPECT_OPERATOR
    JR NC,GOTO_OR_GOSUB_EXPECTED
SYNTAX_ON_LINES:
    CALL SYNTAX_LINE_NUMBER
    CALL EXPECT_COMMA
    JR C,SYNTAX_ON_LINES
    RET
SYNTAX_RUN:
    CALL CLASSIFY_CHARACTER
    RET NC
    DEC B
    JP Z,TOKENIZE_LINE_NUMBER
    JP LINE_NUMBER_EXPECTED
SYNTAX_LIST:
    CALL SYNTAX_LINE_RANGE
    RET
SYNTAX_DEL:
    CALL SYNTAX_LINE_RANGE
    CALL SYNTAX_EXPECTED
    .byte 17, "Line Number Range"
SYNTAX_LINE_RANGE:
    CALL CLASSIFY_CHARACTER
    RET NC
    DEC B
    JR Z,SYNTAX_LINE_RANGE_START
    INC B
    RET Z
SYNTAX_LINE_RANGE_SEPARATOR:
    CALL EXPECT_COMMA
    JR C,SYNTAX_LINE_RANGE_END
    CALL EXPECT_MINUS
    RET NC
SYNTAX_LINE_RANGE_END:
    CALL CLASSIFY_CHARACTER
    RET NC
    DEC B
    RET NZ
    POP HL
    JP TOKENIZE_LINE_NUMBER
SYNTAX_LINE_RANGE_START:
    POP HL
    CALL TOKENIZE_LINE_NUMBER
    CALL SYNTAX_LINE_RANGE_SEPARATOR
    RET
VARIABLE_SUFFIX:
    CALL SKIP_SPACES
    RET Z
    PUSH BC
    LD C,$20
    CP $24
    JR Z,VARIABLE_SUFFIX_ARRAY
    LD C,$10
    CP $25
    JR Z,VARIABLE_SUFFIX_ARRAY
    LD C,$00
    .byte $3E                       ; LD A,: skips the byte below
VARIABLE_SUFFIX_ARRAY:
    INC DE
    CALL SKIP_SPACES
    CP $28
    LD A,C
    POP BC
    RET NZ
    OR $08
    RET
KEYWORD_AS_VARIABLE:
    CALL SYNTAX_MESSAGE
    .byte 21, "Illegal Variable Name"
SYNTAX_VARIABLE:
    CALL SYNTAX_VARIABLE_OPTIONAL
VARIABLE_EXPECTED:
    CALL SYNTAX_EXPECTED
    .byte 8, "Variable"
SYNTAX_VARIABLE_THEN:
    CALL SYNTAX_VARIABLE_OPTIONAL
    POP HL
    JP SYNTAX_VARIABLES_DONE
SYNTAX_VARIABLE_OPTIONAL:
    CALL CLASSIFY_CHARACTER
    RET NC
    CCF
    INC B
    DEC B
    RET NZ
    POP HL
TOKENIZE_VARIABLE:
    LD B,$00
    LD A,C
    CP $02
    JR C,TOKENIZE_VARIABLE_NAME
    PUSH BC
    LD BC,$0202
    LD HL,FN_WORD
    CALL COMPARE_WORD
    POP BC
    JR NZ,TOKENIZE_VARIABLE_NAME
    LD H,$C0
    INC DE
    INC DE
    CALL CLASSIFY_CHARACTER
    JR NC,VARIABLE_EXPECTED
    INC B
    DEC B
    JR NZ,VARIABLE_EXPECTED
    LD B,H
TOKENIZE_VARIABLE_NAME:
    CALL FIND_KEYWORD
    JR C,KEYWORD_AS_VARIABLE
    PUSH DE
    LD A,B
    CALL ADVANCE_TEXT
    LD B,A
    CALL VARIABLE_SUFFIX
    OR B
    LD B,A
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    CALL FIND_SYMBOL
    JR C,TOKENIZE_VARIABLE_KNOWN
    PUSH BC
    CALL NOTE_REFERENCE
    POP BC
    LD A,B
TOKENIZE_VARIABLE_KNOWN:
    ADD A,$40
    JP P,TOKENIZE_VARIABLE_EMIT
    LD C,$01
TOKENIZE_VARIABLE_EMIT:
    LD A,H
    CALL EMIT_TOKEN
    LD A,L
    CALL EMIT_TOKEN
    DEC C
    INC DE
    JR Z,TOKENIZE_VARIABLE_LENGTH
    DEC C
    INC DE
TOKENIZE_VARIABLE_LENGTH:
    LD A,C
    CALL EMIT_TOKEN
    INC C
    DEC C
    JR Z,TOKENIZE_VARIABLE_DONE
TOKENIZE_VARIABLE_CHARACTER:
    LD A,[DE]
    CALL IS_UPPER_CASE
    JR NC,TOKENIZE_VARIABLE_CHARACTER_EMIT
    OR $20
TOKENIZE_VARIABLE_CHARACTER_EMIT:
    CALL EMIT_TOKEN
    INC DE
    DEC C
    JP NZ,TOKENIZE_VARIABLE_CHARACTER
TOKENIZE_VARIABLE_DONE:
    POP DE
    PUSH BC
    CALL TOKENIZE_SUBSCRIPTS
    POP BC
    XOR A
    BIT 5,B
    RET Z
    INC A
    RET
TOKENIZE_SUBSCRIPTS:
    CALL EXPECT_OPEN
    RET NC
TOKENIZE_SUBSCRIPT:
    CALL SYNTAX_EXPRESSION_OPTIONAL
    JP NC,EXPRESSION_EXPECTED
    CALL EXPECT_COMMA
    JP C,TOKENIZE_SUBSCRIPT
    CALL EXPECT_CLOSE
    RET C
CLOSE_EXPECTED:
    CALL SYNTAX_EXPECTED
    .byte 3, "')'"
SYNTAX_INPUT:
    CALL SKIP_SPACES
    CP $22
    JP NZ,SYNTAX_VARIABLES
    CALL TOKENIZE_STRING
    CALL EXPECT_SEMICOLON
    JP C,SYNTAX_VARIABLES
    CALL SYNTAX_EXPECTED
    .byte 3, "';'"
SYNTAX_NEXT:
    CALL SYNTAX_VARIABLE_THEN
SYNTAX_VARIABLES_NEXT:
    CALL EXPECT_COMMA
SYNTAX_VARIABLES_DONE:
    RET NC
SYNTAX_VARIABLES:
    CALL SYNTAX_VARIABLE
    JP SYNTAX_VARIABLES_NEXT
SYNTAX_PRINT:
    CALL SYNTAX_EXPRESSION_OPTIONAL
SYNTAX_PRINT_SEPARATOR:
    CALL EXPECT_SEMICOLON
    JP C,SYNTAX_PRINT
    CALL EXPECT_COMMA
    JP C,SYNTAX_PRINT
    CALL SKIP_SPACES
    RET Z
    CP $3A
    RET Z
    CP $3B
    JR Z,SYNTAX_PRINT_SEPARATOR
    CP $2C
    JR Z,SYNTAX_PRINT_SEPARATOR
    CP $22
    JR Z,SYNTAX_PRINT_IMPLIED_SEMICOLON
    CP $2E
    JR Z,SYNTAX_PRINT_IMPLIED_SEMICOLON
    CALL IS_DIGIT
    JR C,SYNTAX_PRINT_IMPLIED_SEMICOLON
    CALL IS_LETTER
    RET NC
SYNTAX_PRINT_IMPLIED_SEMICOLON:
    LD A,$BA
    CALL EMIT_TOKEN
    JP SYNTAX_PRINT
BAD_NUMBER:
    CALL SYNTAX_MESSAGE
    .byte 14, "Number Too Big"
TOKENIZE_NUMBER:
    CALL STRING_TO_FLOAT
    JR C,BAD_NUMBER
    LD A,[FAC_EXPONENT]
    OR A
    JP Z,TOKENIZE_SMALL
    CP $81
    JP C,TOKENIZE_FLOAT
    CP $90
    JP NC,TOKENIZE_FLOAT
    LD HL,[FAC]
    LD A,H
    OR L
    JP Z,TOKENIZE_WHOLE_NUMBER
TOKENIZE_FLOAT:
    LD A,$92
    CALL EMIT_TOKEN
    LD HL,[FAC]
    LD A,L
    CALL EMIT_TOKEN
    LD A,H
    CALL EMIT_TOKEN
    LD HL,[FAC + 2]
    LD A,L
    CALL EMIT_TOKEN
    LD A,H
    CALL EMIT_TOKEN
    LD A,[FAC_EXPONENT]
    CALL EMIT_TOKEN
    XOR A
    RET
TOKENIZE_WHOLE_NUMBER:
    LD A,[FAC + 2]
    RRA
    JP C,TOKENIZE_FLOAT
    CALL FAC_TO_INTEGER
    SCF
    PUSH HL
    CALL INTEGER_TO_FLOAT
    CALL FCOMP
    POP HL
    JP NZ,TOKENIZE_FLOAT
    LD A,H
    OR A
    JP P,TOKENIZE_INTEGER
    LD A,$A1
    CALL EMIT_TOKEN
    CALL FAC_TO_INTEGER_NEGATIVE
    JP TOKENIZE_INTEGER
SYNTAX_LINE_NUMBER:
    LD HL,LINE_NUMBER_EXPECTED
    PUSH HL
    CALL CLASSIFY_CHARACTER
    RET NC
    DEC B
    RET NZ
    POP HL
TOKENIZE_LINE_NUMBER:
    CALL PARSE_LINE_NUMBER
TOKENIZE_INTEGER:
    LD A,H
    OR A
    JP NZ,TOKENIZE_WORD
    LD A,L
    CP $0A
    JP NC,TOKENIZE_BYTE
TOKENIZE_SMALL:
    OR $80
    CALL EMIT_TOKEN
    XOR A
    RET
TOKENIZE_BYTE:
    LD A,$8A
    CALL EMIT_TOKEN
    LD A,L
    CALL EMIT_TOKEN
    XOR A
    RET
TOKENIZE_WORD:
    LD A,$8B
    CALL EMIT_TOKEN
    LD A,L
    CALL EMIT_TOKEN
    LD A,H
    CALL EMIT_TOKEN
    XOR A
    RET
SYNTAX_DATA:
    LD B,$3A
    .byte $21                       ; LD HL,: skips the two bytes below
SYNTAX_REM:
    LD B,$00
    LD A,$90
    EX AF,AF'
    OR A
    JP TOKENIZE_TEXT
TOKENIZE_STRING:
    LD A,$91
    LD B,$22
    INC DE
    EX AF,AF'
    SCF
TOKENIZE_TEXT:
    EX AF,AF'
    LD C,$00
    CALL EMIT_TOKEN
    LD HL,[TOKEN_POINTER]
    PUSH HL
    CALL EMIT_TOKEN
TOKENIZE_TEXT_NEXT:
    LD A,[DE]
    OR A
    JP Z,TOKENIZE_TEXT_END
    INC DE
    CP B
    JP Z,TOKENIZE_TEXT_COLON
    CP $22
    CALL Z,TOKENIZE_TEXT_QUOTE
TOKENIZE_TEXT_EMIT:
    INC C
    CALL EMIT_TOKEN
    JP TOKENIZE_TEXT_NEXT
TOKENIZE_TEXT_END:
    LD A,B
    CP $22
    JR Z,QUOTE_EXPECTED
TOKENIZE_TEXT_DONE:
    POP HL
    LD [HL],C
    LD A,$01
    RET
QUOTE_EXPECTED:
    CALL SYNTAX_EXPECTED
    .byte 3, "'", $22, "'"
TOKENIZE_TEXT_COLON:
    CP $3A
    JR NZ,TOKENIZE_TEXT_DONE
    EX AF,AF'
    JR NC,TOKENIZE_TEXT_STATEMENT_END
    EX AF,AF'
    JR TOKENIZE_TEXT_EMIT
TOKENIZE_TEXT_STATEMENT_END:
    DEC DE
    JR TOKENIZE_TEXT_DONE
TOKENIZE_TEXT_QUOTE:
    EX AF,AF'
    CCF
    EX AF,AF'
    RET
EXPECT_EQUAL:
    LD A,$AA
    CALL EXPECT_OPERATOR
    RET C
    JP UNKNOWN_KEYWORD
SYNTAX_COLON:
    LD A,$B5
    CALL EMIT_TOKEN
    CALL SKIP_SPACES
    CP $3A
    JP NZ,COLON_EXPECTED
    INC DE
    RET
SYNTAX_EQUAL:
    LD A,$AA
    CALL EXPECT_OPERATOR
    RET C
    CALL SYNTAX_EXPECTED
    .byte 3, "'='"
SYNTAX_COMMA:
    CALL EXPECT_COMMA
    RET C
    CALL SYNTAX_EXPECTED
    .byte 3, "','"
SYNTAX_NUMBER_SIGN:
    LD A,$B6
    CALL EXPECT_OPERATOR
    RET C
    CALL SYNTAX_EXPECTED
    .byte 3, "'#'"
SYNTAX_TO:
    LD A,$B4
    CALL EXPECT_OPERATOR
    RET C
    CALL SYNTAX_EXPECTED
    .byte 4, "'TO'"
SYNTAX_AT_WORD:
    LD A,$B1
    CALL EXPECT_OPERATOR
    RET C
    CALL SYNTAX_EXPECTED
    .byte 4, "'AT'"
SYNTAX_GOTO:
    LD A,$AE
    CALL EXPECT_OPERATOR
    RET C
    CALL SYNTAX_EXPECTED
    .byte 6, "'GOTO'"
LINE_NUMBER_EXPECTED:
    CALL SYNTAX_EXPECTED
    .byte 11, "Line Number"
COLON_EXPECTED:
    CALL SYNTAX_EXPECTED
    .byte 3, "':'"
;; Starts SmartBASIC: sets the stack, runs INITIALIZE once, then goes on to WARM_START.
COLD_START:
    LD SP,$D37E
    CALL INITIALIZE
;; Where START goes once SmartBASIC is set up: resets the stack and goes on to COMMAND_LOOP.
WARM_START:
    CALL RESET_STACK
;; Reads and runs what is typed. Prints the prompt and reads a line into LINE_BUFFER. A line that starts with a
;; number goes into the program (STORE_LINE), or deletes that line when nothing follows the number; any other line
;; is tokenized and run at once (EXECUTE_DIRECT). Each returns here.
COMMAND_LOOP:
    CALL PRINT_PROMPT
    LD HL,COMMAND_LOOP
    PUSH HL
    CALL INPUT_LINE
    LD DE,LINE_BUFFER + 2
    CALL SKIP_SPACES
    RET Z
    CALL IS_DIGIT
    JP C,COMMAND_NUMBERED_LINE
    CALL TOKENIZE_LINE
    POP HL
    JP EXECUTE_DIRECT
COMMAND_NUMBERED_LINE:
    CALL PARSE_LINE_NUMBER
    LD [LINE_NUMBER],HL
    CALL STATEMENT_SEPARATOR
    JP Z,COMMAND_DELETE_LINE
    CALL TOKENIZE_LINE
    JP STORE_LINE
COMMAND_DELETE_LINE:
    JP DELETE_LINE_IF_FOUND
;; Where the program's line index starts: 4 bytes a line.
LINE_INDEX:
    .word $D180
LINE_COUNT:
    .byte $00, $00
LINE_INDEX_SIZE:
    .byte $00, $00
SYMBOL_TABLE:
    .word PROGRAM_END
ARRAYS_START:
    .word PROGRAM_END
ARRAYS_END:
    .word PROGRAM_END
LINE_INDEX_END:
    .byte $00, $00
TOKEN_POINTER:
    .byte $00, $00
TOKEN_FLAGS:
    .byte $00, $00
SYMBOL_COUNT:
    .byte $00, $00
VARIABLES_BOTTOM:
    .word $D17F
STRINGS_TOP:
    .word PROGRAM_END + 1
COLLECT_DESTINATION:
    .byte $00
    .byte $00
STRINGS_START:
    .word PROGRAM_END + 1
DATA_LINE:
    .byte $00, $00
DATA_POINTER:
    .byte $00
    .byte $00
DATA_LEFT:
    .byte $00
CONTINUE_POINTER:
    .byte $00, $00
CONTINUE_LINE:
    .byte $00, $00
ONERR_LINE:
    .byte $00, $00
ERROR_NUMBER:
    .byte $00
SPEED:
    .byte $FF
USR_ADDRESS:
    .word NO_OPERATION
AMPERSAND_ADDRESS:
    .word STMT_REM
BREAK_KEY:
    .byte $03
PAUSE_KEY:
    .byte $13
PAUSED:
    .byte $FF
INPUT_POINTER:
    .byte $00, $00
SAVED_DE:
    .byte $00, $00
SAVED_RETURN:
    .byte $00, $00
DATA_STRING:
    .byte $00, $00
INPUT_STATEMENT:
    .byte $00, $00
INPUT_STATEMENT_LEFT:
    .byte $00
LIST_SPACE:
    .byte $20
POKE_LIMIT:
    .word $D390
RESULT_SIGN:
    .byte $00
QUOTIENT:
    .byte $00, $00
DIVIDE_WORK:
    .byte $00
    .byte $00
DECIMAL_EXPONENT:
    .byte $00, $00
DIVIDEND:
    .byte $00, $00
FAC_GUARD:
    .byte $00
VALUE_TYPE:
    .byte $00
;; The floating-point accumulator: 4 bytes of mantissa, the sign in the last one's bit 7, then the exponent
;; (FAC_EXPONENT), biased by $80; 0 for zero.
FAC:
    .byte $00
    .byte $00
    .byte $00
FAC_SIGN:
    .byte $00
FAC_EXPONENT:
    .byte $00
DIVISOR:
    .byte $00, $00
ARG_GUARD:
    .byte $00
    .byte $00
;; The second floating-point operand, laid out as FAC.
ARG:
    .byte $00
    .byte $00
    .byte $00
ARG_SIGN:
    .byte $00
ARG_EXPONENT:
    .byte $00
PRINTER_WIDTH:
    .byte $50
PRINTER_COLUMNS_LEFT:
    .byte $50
DIGIT_COUNT:
    .byte $09
ANGLE:
    .byte $00, $00
SINE_SAVE:
    .byte $00, $00
POLYNOMIAL_POINTER:
    .byte $00, $00
POLYNOMIAL_X:
    .byte $00, $00
POLYNOMIAL_SAVE:
    .byte $00, $00
POLYNOMIAL_COUNT:
    .byte $00
RND_SEED:
    .byte $00
    .byte $00
    .byte $00
    .byte $00
POWER_FLAGS:
    .byte $00
DEFAULT_INPUT_HOOK:
    .word CONSOLE_INPUT
;; The routine that reads a character into A: CONSOLE_INPUT, one of INPUT_HOOKS after IN#, or a file's after
;; DOS READ (SET_FILE_INPUT_HOOKS).
INPUT_HOOK:
    .word CONSOLE_INPUT
DEFAULT_OUTPUT_HOOK:
    .word SCREEN_OUTPUT
;; The routine that prints a character, from A: SCREEN_OUTPUT, PRINTER_OUTPUT after PR#1 (OUTPUT_HOOKS), or a
;; file's after DOS WRITE or APPEND (SET_FILE_OUTPUT_HOOK).
OUTPUT_HOOK:
    .word SCREEN_OUTPUT
ECHO_HOOK:
    .word CONSOLE_OUTPUT
TOKENIZED_LENGTH:
    .byte $00
LINE_LENGTH:
    .byte $00
LINE_NUMBER:
    .byte $00
LINE_NUMBER_HIGH:
    .byte $00
PAD_CHARACTER:
    .byte $00
EMPTY_STRING:
    .byte $FF, $00, $00
OUTPUT_HOOKS:
    .word SCREEN_OUTPUT, PRINTER_OUTPUT, SCREEN_OUTPUT, SCREEN_OUTPUT, SCREEN_OUTPUT, SCREEN_OUTPUT, SCREEN_OUTPUT, SCREEN_OUTPUT
INPUT_HOOKS:
    .word CONSOLE_INPUT, CONSOLE_INPUT, CONSOLE_INPUT, CONSOLE_INPUT, CONSOLE_INPUT, CONSOLE_INPUT, CONSOLE_INPUT, CONSOLE_INPUT
;; The functions, which INITIALIZE adds to the symbol table: each one's name, kind and handler. NEW keeps only
;; the first 29 (STMT_NEW), so JF and JL are gone after it.
FUNCTION_TABLE:
    FUNCTION "SPC", NUMERIC_FUNCTION, SYNTAX_ERROR
    FUNCTION "TAB", NUMERIC_FUNCTION, SYNTAX_ERROR
    FUNCTION "ERRNUM", NUMERIC_FUNCTION, FN_ERRNUM
    FUNCTION "ABS", NUMERIC_FUNCTION, FN_ABS
    FUNCTION "ASC", NUMERIC_FUNCTION, FN_ASC
    FUNCTION "ATN", NUMERIC_FUNCTION, FN_ATN
    FUNCTION "CHR", STRING_FUNCTION, FN_CHR
    FUNCTION "COS", NUMERIC_FUNCTION, FN_COS
    FUNCTION "EXP", NUMERIC_FUNCTION, FN_EXP
    FUNCTION "FRE", NUMERIC_FUNCTION, FN_FRE
    FUNCTION "INT", NUMERIC_FUNCTION, FN_INT
    FUNCTION "LEFT", STRING_FUNCTION, FN_LEFT
    FUNCTION "LEN", NUMERIC_FUNCTION, FN_LEN
    FUNCTION "LOG", NUMERIC_FUNCTION, FN_LOG
    FUNCTION "MID", STRING_FUNCTION, FN_MID
    FUNCTION "PDL", NUMERIC_FUNCTION, FN_PDL
    FUNCTION "PEEK", NUMERIC_FUNCTION, FN_PEEK
    FUNCTION "POS", NUMERIC_FUNCTION, FN_POS
    FUNCTION "RIGHT", STRING_FUNCTION, FN_RIGHT
    FUNCTION "RND", NUMERIC_FUNCTION, FN_RND
    FUNCTION "SCRN", NUMERIC_FUNCTION, FN_SCRN
    FUNCTION "SGN", NUMERIC_FUNCTION, FN_SGN
    FUNCTION "SIN", NUMERIC_FUNCTION, FN_SIN
    FUNCTION "SQR", NUMERIC_FUNCTION, FN_SQR
    FUNCTION "STR", STRING_FUNCTION, FN_STR
    FUNCTION "TAN", NUMERIC_FUNCTION, FN_TAN
    FUNCTION "USR", NUMERIC_FUNCTION, FN_USR
    FUNCTION "VAL", NUMERIC_FUNCTION, FN_VAL
    FUNCTION "VPOS", NUMERIC_FUNCTION, FN_VPOS
    FUNCTION "JF", $00, $4055
    FUNCTION "JL", $00, $405B
    ; JF's and JL's handler words point into these 12 bytes, which are not code.
    .byte $47, $59, $BF, $59, $7C, $00, $70, $7F, $2E, $7A, $7D, $00
;; Sets SmartBASIC up, once: points START at WARM_START, adds the 31 entries of FUNCTION_TABLE to the
;; symbol table, and copies the NMI handler (NMI_CODE) to $0066, among other things. FUNCTION_TABLE and this
;; code are then reused as LINE_BUFFER and TOKEN_BUFFER.
INITIALIZE:
    EXX
    LD B,$00
    EXX
    LD HL,WARM_START
    LD [START_ADDRESS],HL
    LD B,$1F
    LD DE,FUNCTION_TABLE
INITIALIZE_FUNCTION:
    LD H,D
    LD L,E
    INC DE
    LD C,[HL]
    INC HL
    LD A,C
    ADD A,L
    LD L,A
    JR NC,INITIALIZE_FUNCTION_ADD
    INC H
INITIALIZE_FUNCTION_ADD:
    LD A,[HL]
    INC HL
    PUSH HL
    EX AF,AF'
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX AF,AF'
    PUSH BC
    CALL ADD_SYMBOL_TYPED
    POP BC
    POP DE
    INC DE
    INC DE
    DJNZ INITIALIZE_FUNCTION
    LD HL,$0000
    LD DE,$0008
    LD B,$08
    LD A,$C9
INITIALIZE_RESTART:
    LD [HL],A
    ADD HL,DE
    DJNZ INITIALIZE_RESTART
    LD HL,NMI_CODE
    LD DE,NMI_HANDLER
    LD C,NMI_CODE_END - NMI_CODE
    LDIR
    LD A,$FF
    LD [VRAM_MASK],A
    CALL STMT_TEXT
    CALL NEW_PROGRAM
    XOR A
    LD [INVERSE_MASK],A
    LD [DOS_COMMAND_STATE],A
    LD B,A
    CALL SET_ROTATION
    LD A,$20
    LD [BLANK_CHARACTER],A
    LD A,$5F
    LD [CURSOR_CHARACTER],A
    LD [CURSOR_ON],A
    CALL _START_RD_KBD
    CALL NOMON_INPUT
    CALL NOMON_OUTPUT
    CALL NOMON_COMMANDS
    CALL NOMON_INPUT_ECHO
    LD HL,DOS_COMMAND_BUFFER
    LD [DOS_COMMAND_POINTER],HL
    LD B,$02
    XOR A
    LD HL,OPEN_FILES
    LD DE,$000A
INITIALIZE_FILES:
    LD [HL],A
    ADD HL,DE
    DJNZ INITIALIZE_FILES
    LD B,$02
    LD HL,DECLARED_FILES
    LD DE,$000E
INITIALIZE_FILE_BUFFERS:
    LD [HL],A
    ADD HL,DE
    DJNZ INITIALIZE_FILE_BUFFERS
    CALL SET_DATE_DEFAULT
    LD HL,FILE_ENTRY
    LD DE,HELLO_NAME
    LD A,$08
    LD [DRIVE],A
    CALL _QUERY_FILE
    JR Z,RUN_HELLO
    LD HL,SIGN_ON_TEXT
    CALL PRINT_COUNTED
    CALL PRINT_RETURN
    LD A,$1C
    LD DE,$0116
    JP PRINT_CHARACTER
RUN_HELLO:
    LD HL,HELLO_NAME
    LD DE,FILE_NAME
    LD BC,$000C
    LDIR
    JP RUN_HELLO_FILE
HELLO_NAME:
    .byte "HELLOA", $03
NMI_CODE:
    ; Copied to $0066 by INITIALIZE, and run there as the VDP's NMI handler.
    .logicalorg $0066
;; The VDP's NMI handler, at $0066: while the text screen shows, sets CURSOR_SHOWN to $FF and, with the cursor on
;; (CURSOR_ON), blinks it (NMI_BLINK_CURSOR).
NMI_HANDLER:
    PUSH AF
    LD A,[GRAPHICS_MODE]
    OR A
    JR NZ,NMI_RETURN
    DEC A
    LD [CURSOR_SHOWN],A
    LD A,[CURSOR_ON]
    OR A
    CALL NZ,NMI_BLINK_CURSOR
NMI_RETURN:
    POP AF
    RETN
;; Counts down BLINK_COUNT, and when it runs out switches the name table between $1800 and $0800 (BLINK_TABLE)
;; and starts the count again at 12. Then reads the VDP's status, which ends the interrupt.
NMI_BLINK_CURSOR:
    PUSH BC
    LD A,[BLINK_COUNT]
    DEC A
    JP NZ,NMI_CODE + (BLINK_STORE_COUNT - NMI_HANDLER) ; SmartBASIC's own copy, not the one at $0066
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    LD HL,[BLINK_TABLE]
    LD A,$10
    XOR H
    LD H,A
    LD [BLINK_TABLE],HL
    LD A,$02
    CALL INIT_TABLE
    POP IY
    POP IX
    POP HL
    POP DE
    LD A,$0C
BLINK_STORE_COUNT:
    LD [BLINK_COUNT],A
    XOR A
    LD [CURSOR_SHOWN],A
    CALL READ_REGISTER
    POP BC
    RET
    .logicalorg
NMI_CODE_END:
    .byte $FF
BLOCK_COLORS:
    .byte $FF, $FF, $FF, $FF
LAST_POINT:
    .byte $FF, $FF
SHAPE_SCALE:
    .byte $FF
SHAPE_TABLE:
    .word DEFAULT_SHAPE_TABLE
SHAPE_STEPS:
    .res 8,$FF
GR_COLOR:
    .byte $FF
HGR_COLOR:
    .byte $FF
CONTROLLER_DATA:
    .res 10,$FF
BINARY_HEADER:
    .byte $01, $00
BINARY_TYPE:
    .byte $02
ADDRESS_OPTION:
    .byte $FF, $FF
LENGTH_OPTION:
    .byte $FF, $FF
SAVED_ECHO_HOOK:
    .byte $FF, $FF
FILE_NAME:
    .res 12,$FF
NEW_FILE_NAME:
    .res 12,$FF
DRIVE:
    .byte $FF
READ_FILE_NUMBER:
    .byte $FF
WRITE_FILE_NUMBER:
    .byte $FF
BYTE_BUFFER:
    .byte $FF, $FF
PROGRAM_FILE_TYPE:
    .byte $FF
INPUT_FILE_NUMBER:
    .byte $FF
OUTPUT_FILE_NUMBER:
    .byte $FF
COMMAND_ECHO_VECTOR:
    .byte $FF, $FF
FILE_INPUT_VECTOR:
    .byte $FF, $FF
FILE_OUTPUT_VECTOR:
    .byte $FF, $FF
INPUT_ECHO_VECTOR:
    .byte $FF, $FF
OPEN_FILES:
    .res 20,$FF
DECLARED_FILES:
    .res 28,$FF
FILE_ENTRY:
    .res 12,$FF
FILE_ATTRIBUTES:
    .byte $FF, $FF, $FF, $FF, $FF
FILE_BLOCKS:
    .res 10,$FF
NAME_FIELD:
    .res 27,$FF
APPEND_NAME:
    .res 12,$FF
APPEND_RECORD_LENGTH:
    .byte $FF, $FF
CURSOR_CHARACTER:
    .byte $5F
BLANK_CHARACTER:
    .byte $20
UNDER_CURSOR:
    .byte $00
WINDOW_LEFT:
    .byte $00
WINDOW_RIGHT:
    .byte $00
WINDOW_TOP:
    .byte $00
WINDOW_BOTTOM:
    .byte $00
ROW_BUFFER:
    .res 8,$FF
CURSOR_PATTERN:
    .res 25,$FF
WINDOW_SIZE:
    .byte $FF
    .byte $FF
WINDOW_ORIGIN:
    .byte $FF, $FF
NAME_TABLE:
    .byte $FF, $FF
PATTERN_TABLE:
    .byte $FF
WINDOW_COLOR:
    .byte $FF
CURSOR_POSITION:
    .byte $FF
    .byte $FF
LAST_KEY:
    .byte $FF
INVERSE_MASK:
    .byte $FF
OUTPUT_OFF:
    .byte $FF
FLASH_MASK:
    .byte $FF
VRAM_MASK:
    .byte $FF
GRAPHICS_MODE:
    .byte $FF
CURSOR_ON:
    .byte $FF
CURSOR_SHOWN:
    .byte $FF
BLINK_COUNT:
    .byte $FF
BLINK_TABLE:
    .byte $FF, $FF
DOS_COMMAND_STATE:
    .byte $00
LAST_OUTPUT:
    .byte $00, $00
DOS_COMMAND_BUFFER:
    .res 23,$FF
DOS_COMMAND_POINTER:
    .word DOS_COMMAND_BUFFER
APPEND_NAME_POINTER:
    .byte $FF, $FF
FILE_NAME_POINTER:
    .byte $FF, $FF
INIT_SCREEN:
    LD BC,$0000
    CALL WRITE_REGISTER
    LD BC,$0180
    CALL WRITE_REGISTER
    LD BC,$0700
    CALL WRITE_REGISTER
    LD HL,$0000
    LD A,$03
    CALL INIT_TABLE
    LD HL,$1800
    LD A,$02
    CALL INIT_TABLE
    LD HL,$2000
    LD A,$04
    CALL INIT_TABLE
    LD HL,$1F00
    XOR A
    CALL INIT_TABLE
    LD HL,$3800
    LD A,$01
    CALL INIT_TABLE
    LD A,$D0
    LD DE,$0001
    LD HL,$1F00
    CALL FILL_VRAM
    LD A,$F0
    LD DE,$0010
    LD HL,$2000
    CALL FILL_VRAM
    LD A,$0F
    LD DE,$0010
    LD HL,$2010
    CALL FILL_VRAM
    CALL LOAD_ASCII
    LD HL,CURSOR_GLYPH
    LD DE,$00F8
    LD BC,$0008
    CALL WRITE_VRAM
    LD HL,$0000
    LD BC,$0080
    LD DE,$0400
    CALL PUT_ASCII
    LD A,$20
    LD DE,$0300
    LD HL,$1800
    CALL FILL_VRAM
    LD A,$20
    LD DE,$0300
    LD HL,$0800
    CALL FILL_VRAM
    LD HL,$1800
    LD [BLINK_TABLE],HL
    LD HL,$000C
    LD [BLINK_COUNT],HL
    LD BC,$1E17
    LD DE,$0100
    LD HL,$1800
    LD A,$00
    EX AF,AF'
    LD A,$00
    CALL SET_WINDOW
    LD BC,$01E0
    CALL WRITE_REGISTER
    LD A,$FF
    LD [CURSOR_ON],A
    RET
CURSOR_GLYPH:
    .byte $08, $18, $38, $78, $F8, $08, $FE, $00
CONSOLE_OUTPUT:
    LD B,A
    LD A,[GRAPHICS_MODE]
    CP $03
    RET Z
    LD A,B
CONSOLE_CHARACTER:
    PUSH AF
    EX AF,AF'
    LD A,[OUTPUT_OFF]
    OR A
    JR NZ,CONSOLE_CHARACTER_DONE
    EX AF,AF'
    CP $20
    JR C,CONSOLE_CONTROL_CHARACTER
    CP $80
    JR NC,CONSOLE_CONTROL_CHARACTER
    PUSH HL
    LD HL,INVERSE_MASK
    OR [HL]
    POP HL
    CALL CONSOLE_PRINTABLE
CONSOLE_CHARACTER_DONE:
    POP AF
    RET
CONSOLE_CONTROL_CHARACTER:
    CALL CONSOLE_CONTROL
    POP AF
    RET
CONSOLE_INPUT_WAIT:
    DEC DE
    LD A,D
    OR E
    JR NZ,CONSOLE_INPUT_POLL
    LD A,[OUTPUT_OFF]
    OR A
    JR NZ,CONSOLE_INPUT
    CALL BLINK_CURSOR
;; The usual INPUT_HOOK: waits for a key and returns it in A; CONTROL-P ($10) goes to CONSOLE_CONTROL
;; instead.
CONSOLE_INPUT:
    LD DE,$0400
CONSOLE_INPUT_POLL:
    CALL POLL_KEYBOARD
    INC A
    JR NZ,CONSOLE_INPUT_WAIT
    LD A,[LAST_KEY]
    CP $10
    RET NZ
    CALL CONSOLE_CONTROL
    JP CONSOLE_INPUT
;; Reads the keyboard through EOS (_END_RD_KBD) and, when that returns carry, starts the next read.
;; Out: LAST_KEY = what EOS returned, A = $FF when a key came (in LAST_KEY), else 0
POLL_KEYBOARD:
    CALL _END_RD_KBD
    LD [LAST_KEY],A
    LD A,$00
    JR NC,POLL_KEYBOARD_DONE
    JR Z,POLL_KEYBOARD_KEY
    CALL _START_RD_KBD
    XOR A
    JR POLL_KEYBOARD_DONE
POLL_KEYBOARD_KEY:
    CALL _START_RD_KBD
    LD A,$FF
POLL_KEYBOARD_DONE:
    RET
SET_WINDOW:
    INC B
    INC C
    LD [WINDOW_SIZE],BC
    LD [WINDOW_ORIGIN],DE
    LD [CURSOR_POSITION],DE
    LD [NAME_TABLE],HL
    LD [PATTERN_TABLE],A
    EX AF,AF'
    LD [WINDOW_COLOR],A
    LD A,D
    LD [WINDOW_LEFT],A
    ADD A,B
    DEC A
    LD [WINDOW_RIGHT],A
    LD A,E
    LD [WINDOW_TOP],A
    ADD A,C
    DEC A
    LD [WINDOW_BOTTOM],A
    LD A,[BLANK_CHARACTER]
    LD [UNDER_CURSOR],A
    LD A,[CURSOR_CHARACTER]
    CALL PUT_CHARACTER
    RET
HIDE_CURSOR_FLAG:
    LD C,A
    XOR A
    LD [CURSOR_ON],A
    LD A,C
    RET
BLINK_CURSOR:
    PUSH AF
    PUSH BC
    PUSH HL
    PUSH IX
    PUSH IY
    PUSH DE
    CALL HIDE_CURSOR_FLAG
    LD A,[CURSOR_CHARACTER]
    RLA
    LD A,$FE
    RRA
    JR CONSOLE_CURSOR_PATTERN
CONSOLE_CONTROL:
    PUSH AF
    PUSH BC
    PUSH HL
    PUSH IX
    PUSH IY
    PUSH DE
    CALL HIDE_CURSOR_FLAG
    LD HL,CONSOLE_CONTROLS
    LD BC,$0011
    CPIR
    JR NZ,CONSOLE_PUT
    LD HL,CONSOLE_HANDLERS
    ADD HL,BC
    ADD HL,BC
    LD B,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
CONSOLE_PRINTABLE:
    PUSH AF
    PUSH BC
    PUSH HL
    PUSH IX
    PUSH IY
    PUSH DE
    CALL HIDE_CURSOR_FLAG
CONSOLE_PUT:
    CALL PUT_CHARACTER
    LD HL,[CURSOR_POSITION]
    INC H
    LD A,[WINDOW_RIGHT]
    CP H
    JR NC,CONSOLE_MOVE
    LD A,[WINDOW_LEFT]
    LD H,A
    INC L
    LD A,[WINDOW_BOTTOM]
    CP L
    JR NC,CONSOLE_MOVE
    DEC L
    PUSH HL
    CALL READ_CHARACTER_AT_CURSOR
    CALL SCROLL_WINDOW_CURSOR
    POP HL
CONSOLE_MOVE:
    LD [CURSOR_POSITION],HL
CONSOLE_SHOW_CURSOR:
    CALL READ_CHARACTER_AT
CONSOLE_REDRAW_CURSOR:
    LD A,[UNDER_CURSOR]
CONSOLE_CURSOR_PATTERN:
    CALL PATTERN_ADDRESS
    LD HL,CURSOR_PATTERN
    CALL READ_VRAM
    LD A,[CURSOR_CHARACTER]
    CALL PATTERN_ADDRESS
    LD HL,ROW_BUFFER
    CALL READ_VRAM
    LD B,$08
    LD HL,ROW_BUFFER
    LD DE,CURSOR_PATTERN
CONSOLE_CURSOR_COMBINE:
    LD A,[DE]
    XOR [HL]
    LD [DE],A
    INC HL
    INC DE
    DJNZ CONSOLE_CURSOR_COMBINE
    EX DE,HL
    LD A,[CURSOR_CHARACTER]
    RLA
    LD A,$FE
    RRA
    PUSH AF
    LD L,A
    LD H,$00
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD BC,[PATTERN_TABLE]
    ADD HL,BC
    EX DE,HL
    LD BC,$0008
    CALL WRITE_VRAM
    POP BC
    LD A,[FLASH_MASK]
    PUSH AF
    XOR A
    LD [FLASH_MASK],A
    LD A,B
    CALL PUT_CHARACTER
    POP AF
    LD [FLASH_MASK],A
CONSOLE_DONE:
    LD A,[GRAPHICS_MODE]
    OR A
    JR NZ,CONSOLE_RETURN
    LD A,[CURSOR_SHOWN]
    OR A
    CALL NZ,NMI_BLINK_CURSOR
CONSOLE_RETURN:
    LD A,$FF
    LD [CURSOR_ON],A
    LD [VRAM_MASK],A
    POP DE
    POP IY
    POP IX
    POP HL
    POP BC
    POP AF
    RET
CONSOLE_RETURN_KEY:
    CALL CLEAR_TO_END_OF_ROW
    LD A,[WINDOW_LEFT]
    LD [CURSOR_POSITION + 1],A
    CALL READ_CHARACTER_AT_CURSOR
    LD B,$0A
CONSOLE_LINE_FEED:
    LD HL,[CURSOR_POSITION]
    LD A,[WINDOW_BOTTOM]
    CP L
    JR Z,CONSOLE_SCROLL
    INC L
    LD A,$0A
    CP B
    CALL NZ,PUT_CHARACTER_UNDER_CURSOR
    JP CONSOLE_MOVE
CONSOLE_SCROLL:
    LD A,$0A
    CP B
    JR NZ,CONSOLE_DONE
    CALL SCROLL_WINDOW
    LD HL,[CURSOR_POSITION]
    JP CONSOLE_SHOW_CURSOR
CONSOLE_UP:
    LD HL,[CURSOR_POSITION]
    LD A,[WINDOW_TOP]
    CP L
    JR Z,CONSOLE_DONE
    DEC L
CONSOLE_MOVE_TO:
    CALL PUT_CHARACTER_UNDER_CURSOR
    JP CONSOLE_MOVE
CONSOLE_RIGHT:
    LD HL,[CURSOR_POSITION]
    LD A,[WINDOW_RIGHT]
    CP H
    JR Z,CONSOLE_RIGHT_WRAP
    INC H
    JP CONSOLE_MOVE_TO
CONSOLE_RIGHT_WRAP:
    LD A,[WINDOW_BOTTOM]
    CP L
    JP Z,CONSOLE_DONE
    INC L
    LD A,[WINDOW_LEFT]
    LD H,A
    JP CONSOLE_MOVE_TO
CONSOLE_LEFT:
    LD HL,[CURSOR_POSITION]
    LD A,[WINDOW_LEFT]
    CP H
    JR Z,CONSOLE_LEFT_WRAP
    DEC H
    JP CONSOLE_MOVE_TO
CONSOLE_LEFT_WRAP:
    LD A,[WINDOW_TOP]
    CP L
    JP Z,CONSOLE_DONE
    DEC L
    LD A,[WINDOW_RIGHT]
    LD H,A
    JP CONSOLE_MOVE_TO
CONSOLE_INSERT:
    LD A,$FF
    LD [VRAM_MASK],A
    CALL INSERT_CHARACTER
    LD A,[GRAPHICS_MODE]
    OR A
    JR NZ,CONSOLE_INSERT_DONE
    LD A,$0F
    LD [VRAM_MASK],A
    CALL INSERT_CHARACTER
CONSOLE_INSERT_DONE:
    LD A,[BLANK_CHARACTER]
    LD [UNDER_CURSOR],A
    JP CONSOLE_REDRAW_CURSOR
INSERT_CHARACTER:
    CALL READ_REST_OF_ROW
    PUSH DE
    PUSH BC
    LD A,[UNDER_CURSOR]
    LD [HL],A
    ADD HL,BC
    LD D,H
    LD E,L
    DEC HL
    LDDR
    LD A,[CURSOR_CHARACTER]
    LD [DE],A
    EX DE,HL
    POP BC
    POP DE
    JP WRITE_VRAM
CONSOLE_DELETE:
    LD A,$FF
    LD [VRAM_MASK],A
    CALL DELETE_CHARACTER
    LD A,[GRAPHICS_MODE]
    OR A
    JP NZ,CONSOLE_REDRAW_CURSOR
    LD A,$0F
    LD [VRAM_MASK],A
    CALL DELETE_CHARACTER
    JP CONSOLE_REDRAW_CURSOR
DELETE_CHARACTER:
    CALL READ_REST_OF_ROW
    PUSH DE
    PUSH BC
    PUSH HL
    LD D,H
    LD E,L
    INC HL
    LDIR
    POP HL
    LD A,[BLANK_CHARACTER]
    DEC DE
    LD [DE],A
    LD A,[HL]
    LD [UNDER_CURSOR],A
    LD A,[CURSOR_CHARACTER]
    LD [HL],A
    POP BC
    POP DE
    JP WRITE_VRAM
CONSOLE_CLEAR:
    LD A,[WINDOW_SIZE]
    LD B,A
    LD HL,[WINDOW_ORIGIN]
    CALL CLEAR_ROWS
    LD A,[BLANK_CHARACTER]
    LD [UNDER_CURSOR],A
    JR CONSOLE_HOME_CURSOR
CONSOLE_HOME:
    CALL PUT_CHARACTER_UNDER_CURSOR
CONSOLE_HOME_CURSOR:
    LD HL,[WINDOW_ORIGIN]
    JP CONSOLE_MOVE
CONSOLE_CLEAR_TO_END:
    CALL CLEAR_TO_END_OF_ROW
    JP CONSOLE_REDRAW_CURSOR
CONSOLE_CLEAR_REST:
    CALL CLEAR_TO_END_OF_ROW
    LD HL,[CURSOR_POSITION]
    INC L
    LD A,[WINDOW_TOP]
    LD C,A
    LD A,[WINDOW_SIZE]
    ADD A,C
    SUB L
    JP Z,CONSOLE_REDRAW_CURSOR
    LD B,A
    LD A,[WINDOW_LEFT]
    LD H,A
    CALL CLEAR_ROWS
    JP CONSOLE_REDRAW_CURSOR
CONSOLE_GOTO:
    LD A,[WINDOW_LEFT]
    CP D
    JR Z,CONSOLE_GOTO_RIGHT
    JP NC,CONSOLE_DONE
CONSOLE_GOTO_RIGHT:
    LD A,[WINDOW_RIGHT]
    CP D
    JR Z,CONSOLE_GOTO_TOP
    JP C,CONSOLE_DONE
CONSOLE_GOTO_TOP:
    LD A,[WINDOW_TOP]
    CP E
    JR Z,CONSOLE_GOTO_BOTTOM
    JP NC,CONSOLE_DONE
CONSOLE_GOTO_BOTTOM:
    LD A,[WINDOW_BOTTOM]
    CP E
    JR Z,CONSOLE_GOTO_MOVE
    JP C,CONSOLE_DONE
CONSOLE_GOTO_MOVE:
    EX DE,HL
    JP CONSOLE_MOVE_TO
CONSOLE_BELL:
    LD A,[SOUNDPORT]
    LD C,A
    LD A,$8F
    OUT [C],A
    LD A,$11
    OUT [C],A
    LD A,$90
    OUT [C],A
    LD HL,$0780
CONSOLE_BELL_WAIT:
    EX [SP],HL
    EX [SP],HL
    DEC HL
    LD A,H
    OR L
    JR NZ,CONSOLE_BELL_WAIT
    LD A,$9F
    OUT [C],A
    JP CONSOLE_DONE
FILL_ROW_BUFFER_COUNT:
    PUSH HL
    PUSH BC
    JR FILL_ROW_BUFFER_CHARACTER
FILL_ROW_BUFFER:
    PUSH HL
    PUSH BC
    LD HL,ROW_BUFFER
    LD B,$20
FILL_ROW_BUFFER_CHARACTER:
    LD A,[BLANK_CHARACTER]
FILL_ROW_BUFFER_NEXT:
    LD [HL],A
    INC HL
    DJNZ FILL_ROW_BUFFER_NEXT
    POP BC
    POP HL
    RET
CLEAR_ROWS:
    CALL FILL_ROW_BUFFER
    LD A,[WINDOW_SIZE + 1]
    LD C,A
    PUSH BC
    PUSH HL
    LD A,$FF
    LD [VRAM_MASK],A
    CALL CLEAR_ROW
    POP HL
    POP BC
    LD A,[GRAPHICS_MODE]
    OR A
    RET NZ
    LD A,$0F
    LD [VRAM_MASK],A
CLEAR_ROW:
    PUSH BC
    PUSH HL
    CALL SCREEN_ADDRESS
    LD B,$00
    LD HL,ROW_BUFFER
    CALL WRITE_VRAM
    POP HL
    INC L
    POP BC
    DJNZ CLEAR_ROW
    RET
CLEAR_TO_END_OF_ROW:
    LD A,$FF
    LD [VRAM_MASK],A
    CALL CLEAR_TO_END_OF_ROW_TABLE
    LD A,[GRAPHICS_MODE]
    OR A
    RET NZ
    LD A,$0F
    LD [VRAM_MASK],A
CLEAR_TO_END_OF_ROW_TABLE:
    CALL READ_REST_OF_ROW
    PUSH HL
    PUSH BC
    LD B,C
    CALL FILL_ROW_BUFFER_COUNT
    POP BC
    POP HL
    LD A,[BLANK_CHARACTER]
    LD [UNDER_CURSOR],A
    JP WRITE_VRAM
READ_REST_OF_ROW:
    LD HL,[CURSOR_POSITION]
    LD A,[WINDOW_RIGHT]
    INC A
    SUB H
    LD C,A
    CALL SCREEN_ADDRESS
    LD HL,ROW_BUFFER
    LD B,$00
    PUSH BC
    PUSH HL
    PUSH DE
    CALL READ_VRAM
    POP DE
    POP HL
    POP BC
    RET
SCROLL_WINDOW_CURSOR:
    CALL PUT_CHARACTER_UNDER_CURSOR
SCROLL_WINDOW:
    LD A,$FF
    LD [VRAM_MASK],A
    CALL SCROLL_WINDOW_TABLE
    LD A,[GRAPHICS_MODE]
    OR A
    RET NZ
    LD A,$0F
    LD [VRAM_MASK],A
SCROLL_WINDOW_TABLE:
    LD HL,[WINDOW_ORIGIN]
    PUSH HL
    CALL SCREEN_ADDRESS
    POP HL
    LD A,[WINDOW_SIZE]
    LD B,A
    DEC B
SCROLL_WINDOW_ROW:
    PUSH BC
    PUSH DE
    INC L
    PUSH HL
    CALL SCREEN_ADDRESS
    PUSH DE
    LD A,[WINDOW_SIZE + 1]
    LD C,A
    LD B,$00
    PUSH BC
    LD HL,ROW_BUFFER
    CALL READ_VRAM
    POP BC
    POP DE
    POP HL
    EX [SP],HL
    EX DE,HL
    PUSH HL
    LD HL,ROW_BUFFER
    CALL WRITE_VRAM
    POP DE
    POP HL
    POP BC
    DJNZ SCROLL_WINDOW_ROW
    CALL FILL_ROW_BUFFER
    LD HL,ROW_BUFFER
    LD A,[WINDOW_SIZE + 1]
    LD C,A
    JP WRITE_VRAM
PUT_CHARACTER_UNDER_CURSOR:
    LD A,[UNDER_CURSOR]
PUT_CHARACTER:
    PUSH HL
    LD HL,[CURSOR_POSITION]
    LD B,A
    CALL SCREEN_ADDRESS
    PUSH DE
    LD HL,ROW_BUFFER
    LD [HL],B
    LD BC,$0001
    CALL WRITE_VRAM
    POP DE
    LD A,[GRAPHICS_MODE]
    OR A
    JR NZ,PUT_CHARACTER_DONE
    LD A,D
    AND $0F
    LD D,A
    LD A,[FLASH_MASK]
    LD HL,ROW_BUFFER
    XOR [HL]
    LD [HL],A
    LD BC,$0001
    CALL WRITE_VRAM
PUT_CHARACTER_DONE:
    POP HL
    RET
READ_CHARACTER_AT_CURSOR:
    LD HL,[CURSOR_POSITION]
READ_CHARACTER_AT:
    LD A,$FF
    LD [VRAM_MASK],A
    CALL SCREEN_ADDRESS
    LD BC,$0001
    LD HL,UNDER_CURSOR
    JP READ_VRAM
SCREEN_ADDRESS:
    LD E,H
    LD D,$00
    LD H,D
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    LD DE,[NAME_TABLE]
    ADD HL,DE
    EX DE,HL
    LD A,[VRAM_MASK]
    AND D
    LD D,A
    RET
PATTERN_ADDRESS:
    LD L,A
    LD H,$00
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD BC,[PATTERN_TABLE]
    ADD HL,BC
    EX DE,HL
    LD BC,$0008
    RET
CONSOLE_CONTROLS:
    .byte $08, $0D, $0A, $0C, $80, $07, $16, $18, $1C, $A0, $A2, $A3, $A1, $09, $94, $97
    .byte $10
CONSOLE_HANDLERS:
    .word CONSOLE_PRINT_WINDOW
    .word CONSOLE_DELETE
    .word CONSOLE_INSERT
    .word CONSOLE_DONE
    .word CONSOLE_RIGHT
    .word CONSOLE_LEFT
    .word CONSOLE_LINE_FEED
    .word CONSOLE_UP
    .word CONSOLE_GOTO
    .word CONSOLE_CLEAR_REST
    .word CONSOLE_CLEAR_TO_END
    .word CONSOLE_BELL
    .word CONSOLE_HOME
    .word CONSOLE_CLEAR
    .word CONSOLE_LINE_FEED
    .word CONSOLE_RETURN_KEY
    .word CONSOLE_LEFT
GET_CURSOR_POSITION:
    LD DE,[CURSOR_POSITION]
    RET
GET_WINDOW_CURSOR:
    LD DE,[CURSOR_POSITION]
    LD A,[WINDOW_LEFT]
    NEG
    ADD A,D
    LD D,A
    LD A,[WINDOW_TOP]
    NEG
    ADD A,E
    LD E,A
    RET
CONSOLE_PRINT_WINDOW:
    CALL PUT_CHARACTER_UNDER_CURSOR
    LD HL,[WINDOW_ORIGIN]
    LD BC,[WINDOW_SIZE]
    LD A,B
    LD B,C
    LD C,A
PRINT_WINDOW_ROW:
    PUSH HL
    PUSH BC
    CALL SCREEN_ADDRESS
    LD B,$00
    PUSH BC
    LD HL,ROW_BUFFER
    CALL READ_VRAM
    LD A,[BLANK_CHARACTER]
    LD HL,ROW_BUFFER
    POP BC
    ADD HL,BC
    DEC HL
PRINT_WINDOW_TRIM:
    CPD
    JP PO,PRINT_WINDOW_SEND
    JR Z,PRINT_WINDOW_TRIM
PRINT_WINDOW_SEND:
    INC HL
    INC HL
    LD [HL],$03
    LD HL,ROW_BUFFER
    CALL _PR_BUFF
    LD A,$0D
    CALL _PR_CH
    LD A,$0A
    CALL _PR_CH
    POP BC
    POP HL
    INC L
    DJNZ PRINT_WINDOW_ROW
    CALL PUT_CHARACTER_UNDER_CURSOR
    JP CONSOLE_REDRAW_CURSOR
TEXT_MODE:
    PUSH IY
    PUSH IX
    LD HL,CURSOR_CHARACTER
    LD A,$7F
    AND [HL]
    LD [HL],A
    LD HL,BLANK_CHARACTER
    LD A,$7F
    AND [HL]
    LD [HL],A
    XOR A
    LD [GRAPHICS_MODE],A
    LD [INVERSE_MASK],A
    LD [OUTPUT_OFF],A
    LD [FLASH_MASK],A
    CALL INIT_SCREEN
    POP IX
    POP IY
    RET
GR_MODE:
    LD A,$01
    LD [GRAPHICS_MODE],A
    XOR A
    LD [OUTPUT_OFF],A
    LD A,$80
    LD [INVERSE_MASK],A
    LD HL,CURSOR_CHARACTER
    OR [HL]
    LD [HL],A
    LD A,$80
    LD HL,BLANK_CHARACTER
    OR [HL]
    LD [HL],A
    PUSH IY
    PUSH IX
    LD B,$01
    LD C,$80
    CALL WRITE_REGISTER
    CALL INIT_GR_SCREEN
    CALL INIT_GR_SCREEN
    LD BC,$1E03
    LD DE,$0114
    LD HL,$1800
    LD A,$30
    EX AF,AF'
    LD A,$00
    CALL SET_WINDOW
    LD B,$01
    LD C,$C0
    CALL WRITE_REGISTER
    POP IX
    POP IY
    RET
GR_PATTERNS:
    .byte $FC, $FC, $FC, $FC, $FC, $FC, $FC, $FC, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0
    .byte $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0
GR_TABLES:
    .byte $00, $80, $1F, $01, $00, $38, $02, $00, $18, $03, $00, $20, $04, $00, $00, $FF
GR_REGISTERS:
    .byte $00, $02, $07, $01, $FF
INIT_GR_SCREEN:
    LD HL,GR_TABLES
    CALL INIT_TABLES
    LD HL,GR_REGISTERS
    CALL WRITE_REGISTERS
    LD A,$01
    LD [GRAPHICS_MODE],A
    LD HL,$0000
    LD DE,$1800
    LD A,$11
    CALL FILL_VRAM
    LD HL,GR_COLOR
    LD [HL],$01
    LD HL,$2008
    LD B,$14
    LD C,$0A
INIT_GR_PATTERNS:
    PUSH BC
    PUSH HL
    EX DE,HL
    LD HL,GR_PATTERNS
    LD BC,$0018
    CALL WRITE_VRAM
    POP HL
    LD DE,$0018
    ADD HL,DE
    POP BC
    DEC C
    JP NZ,INIT_GR_PATTERNS
    LD DE,$0010
    ADD HL,DE
    LD C,$0A
    DJNZ INIT_GR_PATTERNS
    CALL FILL_NAME_TABLE
    LD HL,$1A80
    LD DE,$0080
    LD A,$A0
    CALL FILL_VRAM
    LD HL,$3500
    LD DE,$0300
    LD A,$FF
    CALL FILL_VRAM
    LD HL,$1500
    LD DE,$0300
    LD A,$F0
    CALL FILL_VRAM
    LD HL,$0020
    LD BC,$0060
    LD DE,$3500
    CALL PUT_ASCII
    RET
SET_HCOLOR:
    CALL HGR_COLOR_VALUE
    LD [HGR_COLOR],A
    RET
SET_COLOR:
    CALL GR_COLOR_VALUE
    LD [GR_COLOR],A
    RET
GR_COLOR_VALUE:
    LD HL,GR_COLORS
    JR COLOR_VALUE
HGR_COLOR_VALUE:
    LD HL,HGR_COLORS
COLOR_VALUE:
    LD B,$00
    ADD HL,BC
    LD A,[HL]
    RET
COLOR_NUMBER:
    LD HL,GR_COLORS + 15
    LD BC,$0010
    CPDR
    LD A,C
    RET
HGR_COLORS:
    .byte $01, $03, $06, $0F, $01, $08, $05, $0F, $0A, $04, $0E, $09, $0C, $0B, $07, $0D
GR_COLORS:
    .byte $01, $0D, $04, $06, $0C, $0E, $02, $05, $0A, $08, $0E, $09, $03, $0B, $07, $0F
HLIN_CASES:
    .word HLIN_CASE_0
    .word HLIN_CASE_1
    .word HLIN_CASE_2
    .word HLIN_CASE_3
GR_HLIN:
    LD A,[GRAPHICS_MODE]
    DEC A
    RET NZ
    PUSH IX
    PUSH IY
    LD A,C
    LD C,B
    LD B,A
    LD D,E
    LD A,C
    SUB B
    JP P,GR_HLIN_ORDERED
    LD E,C
    LD C,B
    LD B,E
    NEG
GR_HLIN_ORDERED:
    LD E,B
    LD B,A
    INC B
    PUSH BC
    LD B,E
    LD C,D
    CALL BLOCK_ADDRESS
    POP BC
    LD C,A
    PUSH BC
GR_HLIN_BLOCK:
    LD HL,HLIN_CASES
    RLCA
    LD C,A
    LD B,$00
    ADD HL,BC
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
    PUSH DE
    JP [HL]
GR_HLIN_NEXT:
    POP DE
    POP BC
    DEC B
    JR Z,GR_HLIN_DONE
    INC C
    PUSH BC
    LD A,C
    CP $04
    JR NZ,GR_HLIN_BLOCK
    POP BC
    LD C,$00
    PUSH BC
    LD A,C
    LD HL,$0018
    ADD HL,DE
    EX DE,HL
    JR GR_HLIN_BLOCK
GR_HLIN_DONE:
    POP IY
    POP IX
    RET
HLIN_CASE_0:
    CALL SET_BLOCK_HIGH
    JP GR_HLIN_NEXT
HLIN_CASE_1:
    CALL SET_BLOCK_LOW
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_HIGH
    JR GR_HLIN_NEXT
HLIN_CASE_2:
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_LOW
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_HIGH
    JR GR_HLIN_NEXT
HLIN_CASE_3:
    LD HL,$0010
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_LOW
    JR GR_HLIN_NEXT
VLIN_CASES:
    .word VLIN_CASE_0
    .word VLIN_CASE_1
    .word VLIN_CASE_2
    .word VLIN_CASE_3
GR_VLIN:
    LD A,[GRAPHICS_MODE]
    DEC A
    RET NZ
    PUSH IX
    PUSH IY
    LD A,C
    LD C,B
    LD B,A
    LD D,E
    LD A,C
    SUB B
    JP P,GR_VLIN_ORDERED
    LD E,C
    LD C,B
    LD B,E
    NEG
GR_VLIN_ORDERED:
    LD E,B
    LD C,B
    LD B,A
    INC B
    PUSH BC
    LD B,D
    LD C,E
    CALL BLOCK_ADDRESS
    LD HL,VLIN_CASES
    RLCA
    LD C,A
    LD B,$00
    ADD HL,BC
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
    JP [HL]
GR_VLIN_DONE:
    POP IY
    POP IX
    RET
VLIN_CASE_0:
    CALL SET_BLOCK_HIGH
    POP BC
    DEC B
    JR Z,GR_VLIN_DONE
    CALL VLIN_NEXT_HALF
    PUSH BC
    JR VLIN_CASE_0
VLIN_CASE_1:
    CALL SET_BLOCK_LOW
    PUSH DE
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_HIGH
    POP DE
    POP BC
    DEC B
    JR Z,GR_VLIN_DONE
    CALL VLIN_NEXT_HALF
    PUSH BC
    JR VLIN_CASE_1
VLIN_CASE_2:
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
VLIN_CASE_2_NEXT:
    CALL SET_BLOCK_LOW
    PUSH DE
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_HIGH
    POP DE
    POP BC
    DEC B
    JR Z,GR_VLIN_DONE
    CALL VLIN_NEXT_HALF
    PUSH BC
    JR VLIN_CASE_2_NEXT
VLIN_CASE_3:
    LD HL,$0010
    ADD HL,DE
    EX DE,HL
VLIN_CASE_3_NEXT:
    CALL SET_BLOCK_LOW
    POP BC
    DEC B
    JR Z,GR_VLIN_DONE
    CALL VLIN_NEXT_HALF
    PUSH BC
    JR VLIN_CASE_3_NEXT
VLIN_NEXT_HALF:
    BIT 0,C
    JR NZ,VLIN_NEXT_CELL
    SET 0,C
    LD HL,$0004
    JR VLIN_NEXT_ADDRESS
VLIN_NEXT_CELL:
    LD HL,$00FC
    RES 0,C
VLIN_NEXT_ADDRESS:
    ADD HL,DE
    EX DE,HL
    RET
PLOT_CASES:
    .word PLOT_CASE_0
    .word PLOT_CASE_1
    .word PLOT_CASE_2
    .word PLOT_CASE_3
GR_PLOT:
    LD A,[GRAPHICS_MODE]
    DEC A
    RET NZ
    PUSH IX
    PUSH IY
    LD A,B
    LD B,C
    LD C,A
    CALL BLOCK_ADDRESS
    LD HL,PLOT_CASES
    RLCA
    LD C,A
    LD B,$00
    ADD HL,BC
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
    JP [HL]
GR_PLOT_DONE:
    POP IY
    POP IX
    RET
PLOT_CASE_0:
    CALL SET_BLOCK_HIGH
    JP GR_PLOT_DONE
PLOT_CASE_1:
    CALL SET_BLOCK_LOW
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_HIGH
    JP GR_PLOT_DONE
PLOT_CASE_2:
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_LOW
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_HIGH
    JP GR_PLOT_DONE
PLOT_CASE_3:
    LD HL,$0010
    ADD HL,DE
    EX DE,HL
    CALL SET_BLOCK_LOW
    JP GR_PLOT_DONE
SCRN_CASES:
    .word SCRN_CASE_0
    .word SCRN_CASE_1
    .word SCRN_CASE_2
    .word SCRN_CASE_3
GR_SCRN:
    LD A,[GRAPHICS_MODE]
    DEC A
    RET NZ
    PUSH IX
    PUSH IY
    LD A,B
    LD B,C
    LD C,A
    CALL BLOCK_ADDRESS
    LD HL,SCRN_CASES
    RLCA
    LD C,A
    LD B,$00
    ADD HL,BC
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
    JP [HL]
SCRN_CASE_0:
    CALL READ_BLOCK_HIGH
    JP GR_SCRN_DONE
SCRN_CASE_1:
    CALL READ_BLOCK_LOW
    JP GR_SCRN_DONE
SCRN_CASE_2:
    LD HL,$0010
    ADD HL,DE
    EX DE,HL
    CALL READ_BLOCK_HIGH
    JP GR_SCRN_DONE
SCRN_CASE_3:
    LD HL,$0010
    ADD HL,DE
    EX DE,HL
    CALL READ_BLOCK_LOW
GR_SCRN_DONE:
    CALL COLOR_NUMBER
    POP IY
    POP IX
    RET
READ_BLOCK_HIGH:
    PUSH DE
    LD HL,BLOCK_COLORS
    LD BC,$0001
    CALL READ_VRAM
    LD A,[BLOCK_COLORS]
    SRL A
    SRL A
    SRL A
    SRL A
    POP DE
    RET
READ_BLOCK_LOW:
    PUSH DE
    LD HL,BLOCK_COLORS
    LD BC,$0001
    CALL READ_VRAM
    LD A,[BLOCK_COLORS]
    AND $0F
    POP DE
    RET
CLEAR_SCREEN:
    LD A,[GRAPHICS_MODE]
    CP $03
    RET Z
    LD A,$0C
    JP CONSOLE_CHARACTER
INIT_TABLES:
    LD A,[HL]
    CP $FF
    RET Z
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    PUSH DE
    CALL INIT_TABLE
    POP DE
    EX DE,HL
    JP INIT_TABLES
WRITE_REGISTERS:
    LD A,[HL]
    CP $FF
    RET Z
    LD B,A
    INC HL
    LD C,[HL]
    INC HL
    CALL WRITE_REGISTER
    JP WRITE_REGISTERS
BLOCK_ADDRESS:
    LD D,B
    SRA B
    SRA B
    LD A,B
    ADD A,A
    ADD A,A
    ADD A,A
    LD B,A
    ADD A,A
    ADD A,B
    ADD A,$08
    LD B,C
    SRA C
    LD H,C
    JR NC,BLOCK_ADDRESS_DONE
    ADD A,$04
BLOCK_ADDRESS_DONE:
    LD L,A
    LD A,D
    AND $03
    EX DE,HL
    RET
SET_BLOCK_HIGH:
    PUSH DE
    LD HL,BLOCK_COLORS
    LD BC,$0001
    CALL READ_VRAM
    LD A,[GR_COLOR]
    RLCA
    RLCA
    RLCA
    RLCA
    LD C,A
    LD A,$0F
    LD HL,BLOCK_COLORS
    AND [HL]
    OR C
    LD [HL],A
WRITE_BLOCK_COLORS:
    LD DE,BLOCK_COLORS + 1
    LD BC,$0003
    LDIR
    POP DE
    PUSH DE
    LD HL,BLOCK_COLORS
    LD BC,$0004
    CALL WRITE_VRAM
    POP DE
    RET
SET_BLOCK_LOW:
    PUSH DE
    LD HL,BLOCK_COLORS
    LD BC,$0001
    CALL READ_VRAM
    LD A,[GR_COLOR]
    LD C,A
    LD A,$F0
    LD HL,BLOCK_COLORS
    AND [HL]
    OR C
    LD [HL],A
    JP WRITE_BLOCK_COLORS
ECHO_DOS_COMMAND:
    LD HL,[OUTPUT_HOOK]
    PUSH HL
    LD HL,CONSOLE_OUTPUT
    LD [OUTPUT_HOOK],HL
    LD HL,LAST_OUTPUT + 1
    CALL PRINT_COUNTED
    POP HL
    LD [OUTPUT_HOOK],HL
    JP PRINT_RETURN
SCREEN_PUT:
    LD HL,DOS_COMMAND_STATE
    BIT 2,[HL]
    JR NZ,COLLECT_DOS_COMMAND
    CP $04
    JR Z,SCREEN_PUT_CONTROL_D
SCREEN_PUT_CHARACTER:
    LD C,A
    LD A,[GRAPHICS_MODE]
    CP $03
    RET Z
    LD A,[PAUSED]
    OR A
    JR Z,SCREEN_PUT_PAUSE
    CALL POLL_KEYBOARD
    INC A
    JR NZ,SCREEN_PUT_SHOW
    LD A,[LAST_KEY]
    LD HL,PAUSE_KEY
    XOR [HL]
    JR NZ,SCREEN_PUT_CHECK_BREAK
SCREEN_PUT_PAUSE:
    DEC A
    LD [PAUSED],A
SCREEN_PUT_PAUSE_WAIT:
    CALL POLL_KEYBOARD
    INC A
    JR NZ,SCREEN_PUT_PAUSE_WAIT
SCREEN_PUT_CHECK_BREAK:
    LD A,[LAST_KEY]
    LD HL,BREAK_KEY
    XOR [HL]
    JR NZ,SCREEN_PUT_SHOW
    LD A,$13
    JP REPORT_ERROR
SCREEN_PUT_SHOW:
    LD A,C
    JP CONSOLE_CHARACTER
SCREEN_PUT_CONTROL_D:
    PUSH DE
    CALL GET_WINDOW_CURSOR
    LD A,D
    POP DE
    OR A
    LD A,$04
    JR NZ,SCREEN_PUT_CHARACTER
    LD [DOS_COMMAND_STATE],A
    RET
COLLECT_DOS_COMMAND:
    CP $0D
    JR Z,DOS_COMMAND
    LD HL,[DOS_COMMAND_POINTER]
    LD [HL],A
    INC HL
    LD [DOS_COMMAND_POINTER],HL
    LD BC,DOS_COMMAND_BUFFER + 22
    OR A
    SBC HL,BC
    RET NZ
    JP CONTROL_BUFFER_OVERFLOW_ERROR
DOS_COMMAND:
    LD HL,[DOS_COMMAND_POINTER]
    XOR A
    LD [DOS_COMMAND_STATE],A
    LD [HL],A
    PUSH DE
    LD DE,DOS_COMMAND_BUFFER
    SBC HL,DE
    LD A,L
    DEC DE
    LD [DE],A
    INC DE
    LD [DOS_COMMAND_POINTER],DE
    LD HL,[COMMAND_ECHO_VECTOR]
    CALL JUMP_HL_DOS
    CALL SKIP_SPACES
    JP Z,DOS_COMMAND_EMPTY
    LD A,[DE]
    AND $DF
    LD HL,DOS_COMMAND_LETTERS
    LD BC,$000F
    CPIR
    JP NZ,DOS_SYNTAX_ERROR
    CALL CLASSIFY_CHARACTER
    JP NC,DOS_SYNTAX_ERROR
    LD HL,DOS_COMMANDS
DOS_COMMAND_FIND:
    LD B,[HL]
    LD A,B
    OR A
    JR Z,DOS_SYNTAX_ERROR
    INC HL
    CALL COMPARE_WORD
    JR Z,DOS_COMMAND_FOUND
    INC HL
    LD A,B
    ADD A,L
    LD L,A
    JR NC,DOS_COMMAND_FIND
    INC H
    JP DOS_COMMAND_FIND
DOS_COMMAND_EMPTY:
    POP DE
    LD HL,[DEFAULT_INPUT_HOOK]
    LD [INPUT_HOOK],HL
    LD HL,[DEFAULT_OUTPUT_HOOK]
    LD [OUTPUT_HOOK],HL
    RET
DOS_COMMAND_FOUND:
    LD A,B
    ADD A,L
    LD L,A
    JR NC,DOS_COMMAND_RUN
    INC H
DOS_COMMAND_RUN:
    CALL ADVANCE_TEXT
    CALL SKIP_SPACES
    PUSH AF
    LD C,[HL]
    LD B,$00
    LD HL,DOS_HANDLERS
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    POP AF
JUMP_HL_DOS:
    JP [HL]
;; Runs the DOS command CATALOG.
DOS_CATALOG:
    CALL DO_CATALOG
    JP NC,DOS_SYNTAX_ERROR
DOS_COMMAND_DONE:
    POP DE
    RET
;; Runs the DOS command DELETE.
DOS_DELETE:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_DELETE
DOS_COMMAND_RESULT:
    JR C,DOS_COMMAND_DONE
DOS_SYNTAX_ERROR:
    POP DE
    JP DOS_SYNTAX_ERROR_REPORT
;; Runs the DOS command RENAME.
DOS_RENAME:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_RENAME
    JR DOS_COMMAND_RESULT
;; Runs the DOS command LOCK.
DOS_LOCK:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_LOCK
    JR DOS_COMMAND_RESULT
;; Runs the DOS command UNLOCK.
DOS_UNLOCK:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_UNLOCK
    JR DOS_COMMAND_RESULT
;; Runs the DOS command BSAVE.
DOS_BSAVE:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_BSAVE
    JR DOS_COMMAND_RESULT
;; Runs the DOS command BLOAD.
DOS_BLOAD:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_BLOAD
    JR DOS_COMMAND_RESULT
;; Runs the DOS command BRUN.
DOS_BRUN:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_BRUN
    JR DOS_COMMAND_RESULT
;; Runs the DOS command CLOSE.
DOS_CLOSE:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_CLOSE
    JR DOS_COMMAND_RESULT
;; Runs the DOS command MON.
DOS_MON:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_MON
    JR DOS_COMMAND_RESULT
;; Runs the DOS command NOMON.
DOS_NOMON:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_NOMON
    JR DOS_COMMAND_RESULT
;; Runs the DOS command LOAD.
DOS_LOAD:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_LOAD
    JR DOS_COMMAND_RESULT
;; Runs the DOS command SAVE.
DOS_SAVE:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_SAVE
    JR DOS_COMMAND_RESULT
;; Runs the DOS command OPEN.
DOS_OPEN:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_OPEN
    JR DOS_COMMAND_RESULT
;; Runs the DOS command APPEND.
DOS_APPEND:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_APPEND
    JR DOS_COMMAND_RESULT
;; Runs the DOS command WRITE.
DOS_WRITE:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_WRITE
    JR DOS_COMMAND_RESULT
;; Runs the DOS command READ.
DOS_READ:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_READ
    JR DOS_COMMAND_RESULT
;; Runs the DOS command POSITION.
DOS_POSITION:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_POSITION
    JR DOS_COMMAND_RESULT
;; Runs the DOS command PR.
DOS_PR:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_PR
    JR DOS_COMMAND_RESULT
;; Runs the DOS command IN.
DOS_IN:
    JR Z,DOS_SYNTAX_ERROR
    CALL DO_IN
    JP DOS_COMMAND_RESULT
;; Runs the DOS command FP.
DOS_FP:
    JP NZ,DOS_SYNTAX_ERROR
    CALL SET_PROMPT
    JP DOS_COMMAND_RESULT
;; Runs the DOS command INT.
DOS_INT:
    JP NZ,DOS_SYNTAX_ERROR
    CALL SET_INT_PROMPT
    JP DOS_COMMAND_RESULT
;; Runs the DOS command INIT.
DOS_INIT:
    JP Z,DOS_SYNTAX_ERROR
    CALL DO_INIT
    JP DOS_COMMAND_RESULT
;; Runs the DOS command RUN.
DOS_RUN:
    JP Z,DOS_SYNTAX_ERROR
    CALL DO_RUN
    JP DOS_COMMAND_RESULT
;; Runs the DOS command RECOVER.
DOS_RECOVER:
    JP Z,DOS_SYNTAX_ERROR
    CALL DO_RECOVER
    JP DOS_COMMAND_RESULT
TRY_DIRECT_DOS_COMMAND:
    PUSH DE
    LD DE,LINE_BUFFER + 2
    CALL SKIP_SPACES
    JP Z,DIRECT_DOS_NONE
    LD A,[DE]
    AND $5F
    LD HL,DIRECT_DOS_LETTERS
    LD BC,$000B
    CPIR
    JP NZ,DIRECT_DOS_NONE
    CALL CLASSIFY_CHARACTER
    JP NC,DIRECT_DOS_NONE
    LD HL,DIRECT_DOS_COMMANDS
DIRECT_DOS_FIND:
    LD B,[HL]
    LD A,B
    OR A
    JR Z,DIRECT_DOS_NONE
    INC HL
    CALL COMPARE_WORD
    JR Z,DIRECT_DOS_FOUND
    INC HL
    LD A,B
    ADD A,L
    LD L,A
    JP NC,DIRECT_DOS_FIND
    INC H
    JP DIRECT_DOS_FIND
DIRECT_DOS_FOUND:
    LD A,B
    ADD A,L
    LD L,A
    JR NC,DIRECT_DOS_RUN
    INC H
DIRECT_DOS_RUN:
    CALL ADVANCE_TEXT
    CALL SKIP_SPACES
    PUSH AF
    LD C,[HL]
    LD B,$00
    LD HL,DIRECT_DOS_HANDLERS_BASE
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    POP AF
    EXX
    RES 0,B
    EXX
    JP [HL]
DIRECT_DOS_NONE:
    POP DE
    RET
;; Runs CATALOG typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_CATALOG:
    CALL DO_CATALOG
    JR NC,DIRECT_DOS_ILLEGAL
DIRECT_DOS_DONE:
    POP DE
    POP HL
    POP AF
    POP HL
    JP WARM_START
;; Runs DELETE typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_DELETE:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_DELETE
DIRECT_DOS_RESULT:
    JR C,DIRECT_DOS_DONE
DIRECT_DOS_ILLEGAL:
    POP HL
    POP HL
    POP AF
    EX [SP],HL
    LD HL,ILLEGAL_OS_COMMAND_TEXT
    EX [SP],HL
    OR A
    PUSH AF
    JP [HL]
;; Runs RENAME typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_RENAME:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_RENAME
    JR DIRECT_DOS_RESULT
;; Runs LOCK typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_LOCK:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_LOCK
    JR DIRECT_DOS_RESULT
;; Runs UNLOCK typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_UNLOCK:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_UNLOCK
    JR DIRECT_DOS_RESULT
;; Runs BSAVE typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_BSAVE:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_BSAVE
    JR DIRECT_DOS_RESULT
;; Runs BLOAD typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_BLOAD:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_BLOAD
    JR DIRECT_DOS_RESULT
;; Runs BRUN typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_BRUN:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_BRUN
    JR DIRECT_DOS_RESULT
;; Runs CLOSE typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_CLOSE:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_CLOSE
    JR DIRECT_DOS_RESULT
;; Runs MON typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_MON:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_MON
    JR DIRECT_DOS_RESULT
;; Runs NOMON typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_NOMON:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_NOMON
    JR DIRECT_DOS_RESULT
;; Runs LOAD typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_LOAD:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_LOAD
    JR DIRECT_DOS_RESULT
;; Runs SAVE typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_SAVE:
    JR Z,DIRECT_DOS_ILLEGAL
    CALL DO_SAVE
    JR DIRECT_DOS_RESULT
;; Runs FP typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_FP:
    JP NZ,DIRECT_DOS_ILLEGAL
    CALL SET_PROMPT
    JP DIRECT_DOS_RESULT
;; Runs INT typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_INT:
    JP NZ,DIRECT_DOS_ILLEGAL
    CALL SET_INT_PROMPT
    JP DIRECT_DOS_RESULT
;; Runs INIT typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_INIT:
    JP Z,DIRECT_DOS_ILLEGAL
    CALL DO_INIT
    JP DIRECT_DOS_RESULT
;; Runs RUN typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_RUN:
    JP Z,DIRECT_DOS_ILLEGAL
    CALL DO_RUN
    JP DIRECT_DOS_RESULT
;; Runs RECOVER typed as a command: TRY_DIRECT_DOS_COMMAND tries a line that isn't BASIC as one.
DIRECT_RECOVER:
    JP Z,DIRECT_DOS_ILLEGAL
    CALL DO_RECOVER
    JP DIRECT_DOS_RESULT
DOS_COMMAND_LETTERS:
    .byte "OAWP"
DIRECT_DOS_LETTERS:
    .byte "CDRLUBNMSIF"
;; The DOS commands: each one's name, and its handler's offset in DOS_HANDLERS.
DOS_COMMANDS:
    DOS_NAME "OPEN", 0
    DOS_NAME "APPEND", 2
    DOS_NAME "READ", 4
    DOS_NAME "WRITE", 6
    DOS_NAME "POSITION", 8
    DOS_NAME "PR", 10
    DOS_NAME "IN", 12
DIRECT_DOS_COMMANDS:
    DOS_NAME "CATALOG", 14
    DOS_NAME "DELETE", 16
    DOS_NAME "RENAME", 18
    DOS_NAME "LOCK", 20
    DOS_NAME "UNLOCK", 22
    DOS_NAME "BSAVE", 24
    DOS_NAME "BLOAD", 26
    DOS_NAME "BRUN", 28
    DOS_NAME "CLOSE", 30
    DOS_NAME "MON", 32
    DOS_NAME "NOMON", 34
    DOS_NAME "LOAD", 36
    DOS_NAME "SAVE", 38
    DOS_NAME "FP", 40
    DOS_NAME "INT", 42
    DOS_NAME "INIT", 44
    DOS_NAME "RUN", 46
    DOS_NAME "RECOVER", 48
    .byte 0
;; The handlers of DIRECT_DOS_COMMANDS's commands, by their offsets from CATALOG's (14): DIRECT_DOS_HANDLERS_BASE
;; indexes them.
DIRECT_DOS_HANDLERS:
    .word DIRECT_CATALOG
    .word DIRECT_DELETE
    .word DIRECT_RENAME
    .word DIRECT_LOCK
    .word DIRECT_UNLOCK
    .word DIRECT_BSAVE
    .word DIRECT_BLOAD
    .word DIRECT_BRUN
    .word DIRECT_CLOSE
    .word DIRECT_MON
    .word DIRECT_NOMON
    .word DIRECT_LOAD
    .word DIRECT_SAVE
    .word DIRECT_FP
    .word DIRECT_INT
    .word DIRECT_INIT
    .word DIRECT_RUN
    .word DIRECT_RECOVER
;; The handlers of the DOS commands, by their offsets in DOS_COMMANDS.
DOS_HANDLERS:
    .word DOS_OPEN
    .word DOS_APPEND
    .word DOS_READ
    .word DOS_WRITE
    .word DOS_POSITION
    .word DOS_PR
    .word DOS_IN
    .word DOS_CATALOG
    .word DOS_DELETE
    .word DOS_RENAME
    .word DOS_LOCK
    .word DOS_UNLOCK
    .word DOS_BSAVE
    .word DOS_BLOAD
    .word DOS_BRUN
    .word DOS_CLOSE
    .word DOS_MON
    .word DOS_NOMON
    .word DOS_LOAD
    .word DOS_SAVE
    .word DOS_FP
    .word DOS_INT
    .word DOS_INIT
    .word DOS_RUN
    .word DOS_RECOVER
ILLEGAL_OS_COMMAND_TEXT:
    .byte 26, "Illegal Form Of OS Command"
SET_INT_PROMPT:
    LD A,$3E
    .byte $21                       ; LD HL,: skips the two bytes below
SET_PROMPT:
    LD A,']'
    LD [PROMPT_CHARACTER],A
    SCF
    RET
DO_DELETE:
    CALL PARSE_FILE_NAME
    RET NC
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD HL,FILE_NAME
    CALL _DELETE_FILE
    SCF
    RET Z
    LD A,$48
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD HL,FILE_NAME
    CALL _DELETE_FILE
    SCF
    RET Z
    JP DOS_ERROR
DO_RENAME:
    CALL PARSE_FILE_NAME
    RET NC
    CALL PARSE_NEW_FILE_NAME
    RET NC
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    LD A,$41
    CALL SET_NEW_FILE_TYPE
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,NEW_FILE_NAME
    CALL _RENAME_FILE
    SCF
    RET Z
    LD A,$48
    CALL SET_FILE_TYPE
    LD A,$48
    CALL SET_NEW_FILE_TYPE
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,NEW_FILE_NAME
    CALL _RENAME_FILE
    SCF
    RET Z
    JP DOS_ERROR
DO_RECOVER:
    CALL PARSE_FILE_NAME
    RET NC
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,FILE_ENTRY
    CALL _QUERY_FILE
    SCF
    RET Z
    LD A,$48
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,FILE_ENTRY
    CALL _QUERY_FILE
    SCF
    RET Z
    LD BC,$000C
    LD DE,NEW_FILE_NAME
    LD HL,FILE_NAME
    LDIR
    LD A,$61
    CALL SET_FILE_TYPE
    LD A,$41
    CALL SET_NEW_FILE_TYPE
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,NEW_FILE_NAME
    CALL _RENAME_FILE
    SCF
    RET Z
    LD A,$68
    CALL SET_FILE_TYPE
    LD A,$68
    CALL SET_NEW_FILE_TYPE
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,NEW_FILE_NAME
    CALL _RENAME_FILE
    SCF
    RET Z
    JP DOS_ERROR
DO_UNLOCK:
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
DO_LOCK:
    SCF
    PUSH AF
    CALL PARSE_FILE_NAME
    POP BC
    RET NC
    PUSH BC
    CALL PARSE_DEVICE_OPTIONS
    POP BC
    RET NC
    PUSH BC
    LD A,$41
    CALL SET_FILE_TYPE
    LD HL,FILE_ENTRY
    LD DE,FILE_NAME
    LD A,[DRIVE]
    CALL _QUERY_FILE
    JP Z,LOCK_FOUND
    LD A,$48
    CALL SET_FILE_TYPE
    LD HL,FILE_ENTRY
    LD DE,FILE_NAME
    LD A,[DRIVE]
    CALL _QUERY_FILE
    JP NZ,DOS_ERROR
LOCK_FOUND:
    LD A,[FILE_ATTRIBUTES]
    RLCA
    RLCA
    LD B,A
    POP AF
    BIT 3,B
    JR NZ,LOCK_DONE
    LD A,B
    RRA
    SRA A
    LD [FILE_ATTRIBUTES],A
    LD HL,FILE_ENTRY
    LD DE,FILE_NAME
    LD A,[DRIVE]
    CALL _SET_FILE
LOCK_DONE:
    SCF
    RET Z
    JP DOS_ERROR
PARSE_LENGTH_OPTION:
    LD B,$4C
    .byte $21                       ; LD HL,: skips the two bytes below
PARSE_ADDRESS_OPTION:
    LD B,$41
PARSE_OPTION:
    CALL SKIP_SPACES
    RET Z
    CP $2C
    JP NZ,OPTION_FAILED
    INC DE
    CALL SKIP_SPACES
    RET Z
    AND $DF
    XOR B
    RET NZ
    INC DE
PARSE_OPTION_VALUE:
    CALL SKIP_SPACES
    RET Z
    CP $24
    JR NZ,PARSE_DECIMAL_OPTION
    INC DE
    CALL SKIP_SPACES
    RET Z
    CALL HEX_DIGIT_VALUE
    RET NC
    LD HL,$0000
PARSE_HEX_DIGIT:
    ADD A,L
    LD L,A
    INC DE
    CALL HEX_DIGIT_VALUE
    JR NC,STORE_OPTION
    ADD HL,HL
    JR C,PARSE_HEX_OVERFLOW
    ADD HL,HL
    JR C,PARSE_HEX_OVERFLOW
    ADD HL,HL
    JR C,PARSE_HEX_OVERFLOW
    ADD HL,HL
    JP NC,PARSE_HEX_DIGIT
PARSE_HEX_OVERFLOW:
    CCF
    RET
PARSE_DECIMAL_OPTION:
    CALL IS_DIGIT_A
    RET NC
    PUSH BC
    CALL PARSE_LINE_NUMBER
    POP BC
STORE_OPTION:
    LD A,B
    CP $41
    PUSH DE
    LD DE,ADDRESS_OPTION
    JR Z,STORE_OPTION_VALUE
    LD DE,LENGTH_OPTION
STORE_OPTION_VALUE:
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP DE
    SCF
    RET
HEX_DIGIT_VALUE:
    LD A,[DE]
    OR A
    RET Z
    CALL IS_DIGIT_A
    RLA
    AND $BF
    SUB $20
    RRA
    RET C
    SUB $27
    CCF
    RET NC
    CP $0A
    CCF
    RET NC
    CP $10
    RET
DO_BSAVE:
    CALL PARSE_FILE_NAME
    RET NC
    CALL PARSE_ADDRESS_OPTION
    RET NC
    CALL PARSE_LENGTH_OPTION
    RET NC
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    CALL FREE_TEMPORARY_NAME
    LD [FILE_NAME_POINTER],HL
    LD A,[DRIVE]
    CALL _DELETE_FILE
    LD HL,[LENGTH_OPTION]
    LD BC,$0005
    ADD HL,BC
    EX DE,HL
    LD BC,$0000
    LD A,[DRIVE]
    LD HL,[FILE_NAME_POINTER]
    CALL _MAKE_FILE
    JP NZ,DOS_ERROR
    LD A,[DRIVE]
    LD B,$02
    LD HL,[FILE_NAME_POINTER]
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [WRITE_FILE_NUMBER],A
    LD B,$FF
    LD HL,[FILE_NAME_POINTER]
    CALL OPEN_SLOT
    LD HL,$0001
    LD [BINARY_HEADER],HL
    LD A,$02
    LD [BINARY_TYPE],A
    LD A,[WRITE_FILE_NUMBER]
    LD BC,$0005
    LD HL,BINARY_HEADER
    CALL _WRITE_FILE
    JP NZ,DOS_ERROR
    LD A,[WRITE_FILE_NUMBER]
    LD BC,[LENGTH_OPTION]
    LD HL,[ADDRESS_OPTION]
    CALL _WRITE_FILE
    JP NZ,DOS_ERROR
    LD A,[WRITE_FILE_NUMBER]
    CALL _CLOSE_FILE
    JP NZ,DOS_ERROR
    LD A,[WRITE_FILE_NUMBER]
    LD B,A
    CALL FREE_SLOT
    LD A,$48
    CALL REPLACE_FILE
    SCF
    RET
OPTION_FAILED_POPPED:
    POP AF
OPTION_FAILED:
    OR A
    RET
DO_BLOAD:
    CALL PARSE_FILE_NAME
    RET NC
    CALL SKIP_SPACES
    JR Z,BLOAD_OPEN
    CP $2C
    JP NZ,OPTION_FAILED
    PUSH DE
    INC DE
    CALL SKIP_SPACES
    POP DE
    RET Z
    AND $DF
    CP $41
    JR NZ,OPTION_FAILED
    CALL PARSE_ADDRESS_OPTION
    RET NC
    LD HL,[ADDRESS_OPTION]
    LD [LENGTH_OPTION],HL
    .byte $E6                       ; AND $37: skips the SCF, leaving carry clear
BLOAD_OPEN:
    SCF
    PUSH AF
    CALL PARSE_DEVICE_OPTIONS
    JR NC,OPTION_FAILED_POPPED
    LD A,$48
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD B,$01
    LD HL,FILE_NAME
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [READ_FILE_NUMBER],A
    LD B,$FF
    LD HL,FILE_NAME
    CALL OPEN_SLOT
    LD A,[READ_FILE_NUMBER]
    LD BC,$0005
    LD HL,BINARY_HEADER
    CALL _READ_FILE
    JP NZ,DOS_ERROR
    LD A,[BINARY_TYPE]
    CP $02
    JP NZ,FILE_TYPE_MISMATCH_ERROR
    POP AF
    JR C,BLOAD_READ
    LD HL,[LENGTH_OPTION]
    LD [ADDRESS_OPTION],HL
BLOAD_READ:
    LD A,[READ_FILE_NUMBER]
    LD BC,$FFFF
    LD HL,[ADDRESS_OPTION]
    CALL _READ_FILE
    JR Z,BLOAD_CLOSE
    CP $0A
    JP NZ,DOS_ERROR
BLOAD_CLOSE:
    LD A,[READ_FILE_NUMBER]
    CALL _CLOSE_FILE
    LD A,[READ_FILE_NUMBER]
    LD B,A
    CALL FREE_SLOT
    LD HL,[ADDRESS_OPTION]
    SCF
    RET Z
    JP DOS_ERROR
DO_BRUN:
    CALL DO_BLOAD
    JP [HL]
DO_CATALOG:
    LD HL,$0000
    LD [LENGTH_OPTION],HL
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    LD A,[DRIVE]
    LD HL,DIRECTORY_NAME
    LD B,$01
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD B,$FF
    LD HL,DIRECTORY_NAME
    CALL OPEN_SLOT
    LD [READ_FILE_NUMBER],A
    LD HL,FILE_ENTRY
    LD BC,$001A
    CALL _READ_FILE
    JP NZ,DOS_ERROR
    CALL CATALOG_HEADING
    LD A,[READ_FILE_NUMBER]
    LD HL,FILE_ENTRY
    LD BC,$001A
    CALL _READ_FILE
    JP NZ,DOS_ERROR
    LD B,$25
CATALOG_ENTRY:
    PUSH BC
    LD A,[READ_FILE_NUMBER]
    LD HL,FILE_ENTRY
    LD BC,$001A
    CALL _READ_FILE
    JR NZ,CATALOG_ERROR
    LD HL,FILE_ATTRIBUTES
    BIT 0,[HL]
    JR NZ,CATALOG_END
    CP $10
    JR Z,CATALOG_BAD_DIRECTORY
    BIT 3,[HL]
    JR NZ,CATALOG_NEXT
    BIT 2,[HL]
    JR Z,CATALOG_SHOW
    LD DE,[FILE_BLOCKS]
    LD HL,[LENGTH_OPTION]
    ADD HL,DE
    LD [LENGTH_OPTION],HL
    JR CATALOG_NEXT
CATALOG_SHOW:
    CALL CATALOG_FILE
CATALOG_NEXT:
    POP BC
    DJNZ CATALOG_ENTRY
    LD A,[READ_FILE_NUMBER]
    LD HL,FILE_ENTRY
    LD BC,$000A
    CALL _READ_FILE
    LD B,$27
    JR CATALOG_ENTRY
CATALOG_ERROR:
    POP BC
    CALL CATALOG_CLOSE
    JP DOS_ERROR
CATALOG_END:
    CALL PRINT_RETURN
    LD DE,[FILE_BLOCKS]
    LD HL,[LENGTH_OPTION]
    ADD HL,DE
    EX DE,HL
    CALL PRINT_DECIMAL
    LD HL,BLOCKS_FREE_TEXT
    CALL PRINT_COUNTED
    CALL PRINT_RETURN
CATALOG_CLOSE_POPPED:
    POP BC
CATALOG_CLOSE:
    LD A,[READ_FILE_NUMBER]
    PUSH AF
    CALL _CLOSE_FILE
    POP BC
    CALL FREE_SLOT
    SCF
    RET
CATALOG_BAD_DIRECTORY:
    CALL CATALOG_CLOSE_POPPED
    JP END_OF_DATA_ERROR
CATALOG_HEADING:
    LD HL,FILE_ENTRY
    CALL COPY_FILE_NAME
    LD HL,VOLUME_TEXT
    CALL PRINT_COUNTED
    LD HL,NAME_FIELD
    CALL PRINT_NAME_FIELD
    JP PRINT_RETURN
CATALOG_FILE:
    CALL PRINT_SPACE
    CALL PRINT_LOCKED_MARK
    LD HL,FILE_ENTRY
    CALL COPY_FILE_NAME
    PUSH DE
    CALL PRINT_CHARACTER
    LD DE,[FILE_BLOCKS]
    LD A,$20
    CALL PRINT_DECIMAL_PADDED
    CALL PRINT_SPACE
    POP DE
    EX DE,HL
    DEC HL
    LD [HL],$20
    LD HL,NAME_FIELD
PRINT_NAME_FIELD:
    LD B,$0C
PRINT_NAME_FIELD_NEXT:
    LD A,[HL]
    INC HL
    CALL PRINT_CHARACTER
    DJNZ PRINT_NAME_FIELD_NEXT
    JP PRINT_RETURN
PRINT_LOCKED_MARK:
    LD A,[FILE_ATTRIBUTES]
    RLCA
    LD A,$2A
    JR C,PRINT_MARK
PRINT_SPACE:
    LD A,$20
PRINT_MARK:
    JP PRINT_CHARACTER
COPY_FILE_NAME:
    PUSH HL
    LD DE,NAME_FIELD
    LD B,$0C
COPY_FILE_NAME_CLEAR:
    LD A,$20
    LD [DE],A
    INC DE
    DJNZ COPY_FILE_NAME_CLEAR
    LD DE,NAME_FIELD
    LD B,$0C
COPY_FILE_NAME_NEXT:
    LD A,[HL]
    CP $03
    JR Z,COPY_FILE_NAME_DONE
    LD [DE],A
    INC DE
    INC HL
    DJNZ COPY_FILE_NAME_NEXT
COPY_FILE_NAME_DONE:
    DEC HL
    LD A,[HL]
    POP HL
    RET
DIRECTORY_NAME:
    .byte "DIRECTORY", $03
VOLUME_TEXT:
    .byte 8, "Volume: "
BLOCKS_FREE_TEXT:
    .byte 13, " Blocks Free", $0D
DO_APPEND:
    CALL PARSE_FILE_NAME
    RET NC
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    LD DE,APPEND_NAME
    LD HL,FILE_NAME
    LD BC,$000C
    LDIR
    EX DE,HL
    LD [HL],C
    INC HL
    LD [HL],C
    LD HL,FILE_NAME
    CALL FIND_DECLARED_FILE
    JR NC,APPEND_NEW_FILE
    PUSH HL
    PUSH DE
    LD A,[DE]
    PUSH AF
    LD HL,FILE_NAME
    LD A,[DRIVE]
    CALL _CHECK_FCB
    POP BC
    POP DE
    POP HL
    JR NZ,APPEND_OPEN_RANDOM
    PUSH DE
    PUSH BC
    LD DE,APPEND_RECORD_LENGTH
    LDI
    LDI
    CALL CLOSE_OPEN_FILE
    POP AF
    POP DE
    LD [DE],A
    LD HL,APPEND_RECORD_LENGTH
    LD A,[HL]
    INC HL
    OR [HL]
    LD B,$07
    JR NZ,APPEND_OPEN
APPEND_OPEN_RANDOM:
    LD B,$05
    JR APPEND_OPEN
APPEND_NEW_FILE:
    LD HL,$0000
    LD [LENGTH_OPTION],HL
    CALL DECLARE_FILE
    LD B,$05
APPEND_OPEN:
    PUSH BC
    LD A,[DRIVE]
    LD B,$01
    LD HL,FILE_NAME
    CALL _OPEN_FILE
    POP BC
    JP NZ,DOS_ERROR
    LD [READ_FILE_NUMBER],A
    LD HL,FILE_NAME
    CALL OPEN_SLOT
    LD A,B
    LD B,$50
    AND $02
    JR Z,APPEND_COPY_START
    LD B,$70
APPEND_COPY_START:
    PUSH BC
    LD HL,FILE_NAME
    CALL FIND_DECLARED_FILE
    LD D,[HL]
    INC HL
    LD E,[HL]
    LD [LENGTH_OPTION],DE
    CALL FREE_TEMPORARY_NAME
    LD [APPEND_NAME_POINTER],HL
    LD A,[DRIVE]
    CALL _DELETE_FILE
    LD HL,[APPEND_NAME_POINTER]
    LD A,[DRIVE]
    LD BC,$0000
    LD D,B
    LD E,C
    CALL _MAKE_FILE
    JP NZ,DOS_ERROR
    LD HL,[APPEND_NAME_POINTER]
    LD A,[DRIVE]
    LD B,$02
    CALL _OPEN_FILE
    POP BC
    JP NZ,DOS_ERROR
    LD [WRITE_FILE_NUMBER],A
    LD [OUTPUT_FILE_NUMBER],A
    LD HL,[APPEND_NAME_POINTER]
    SET 3,B
    CALL OPEN_SLOT
    LD BC,APPEND_NAME
    CALL SET_REPLACED_NAME
    JR APPEND_COPY_NEXT
APPEND_COPY_BYTE:
    CALL WRITE_BYTE
APPEND_COPY_NEXT:
    CALL READ_BYTE
    JR NZ,APPEND_COPY_BYTE
    LD A,[READ_FILE_NUMBER]
    CALL _CLOSE_FILE
    JP NZ,DOS_ERROR
    LD A,[READ_FILE_NUMBER]
    LD B,A
    CALL FREE_SLOT
    CALL FORGET_DECLARATION
    JP SET_FILE_OUTPUT
DO_POSITION:
    CALL PARSE_FILE_NAME
    RET NC
    LD HL,$0000
    LD [LENGTH_OPTION],HL
    CALL SKIP_SPACES
    JR NZ,POSITION_RECORDS
    SCF
    RET
POSITION_RECORDS:
    LD B,$52
    CALL PARSE_OPTION
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    LD HL,FILE_NAME
    CALL FIND_DECLARED_FILE
    JP NC,NO_BUFFERS_ERROR
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    JR Z,POSITION_SKIP
    LD A,[DRIVE]
    LD B,$01
    LD HL,FILE_NAME
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [READ_FILE_NUMBER],A
    LD HL,FILE_NAME
    LD A,[READ_FILE_NUMBER]
    LD B,$01
    CALL OPEN_SLOT
POSITION_SKIP:
    LD HL,[LENGTH_OPTION]
    LD A,H
    OR L
    SCF
    RET Z
    LD C,L
    LD B,H
    PUSH BC
    LD A,[READ_FILE_NUMBER]
    CALL FIND_OPEN_FILE_ENTRY
    LD L,A
    PUSH HL
    JR POSITION_READ
POSITION_SKIP_BYTE:
    PUSH BC
    LD H,A
    LD A,L
    CP $10
    PUSH HL
    LD A,H
    JR NZ,POSITION_READ
    CALL WRITE_BYTE
POSITION_READ:
    CALL READ_BYTE
    POP HL
    JP Z,END_OF_DATA_ERROR
    CP $0D
    POP BC
    JR NZ,POSITION_SKIP_BYTE
    DEC BC
    LD A,B
    OR C
    JR NZ,POSITION_SKIP_BYTE
    SCF
    RET
JUMP_FILE_OUTPUT:
    LD HL,[FILE_OUTPUT_VECTOR]
    JP [HL]
JUMP_FILE_INPUT:
    LD HL,[FILE_INPUT_VECTOR]
    JP [HL]
FILE_INPUT_MON:
    CALL FILE_INPUT
    PUSH AF
    CALL CONSOLE_OUTPUT
    POP AF
    RET
FILE_OUTPUT_COMMAND:
    LD HL,SCREEN_OUTPUT
    LD [OUTPUT_HOOK],HL
    LD A,$04
    LD [DOS_COMMAND_STATE],A
    POP AF
    RET
FILE_OUTPUT_ECHO:
    PUSH AF
    CALL CONSOLE_OUTPUT
    POP AF
FILE_OUTPUT:
    PUSH AF
    CP $04
    JR NZ,FILE_OUTPUT_CHARACTER
    LD A,[LAST_OUTPUT]
    CP $0D
    JR Z,FILE_OUTPUT_COMMAND
    LD A,$04
FILE_OUTPUT_CHARACTER:
    LD [LAST_OUTPUT],A
    LD A,[OUTPUT_FILE_NUMBER]
    LD [WRITE_FILE_NUMBER],A
    CALL FIND_OPEN_FILE_ENTRY
    OR A
    PUSH AF
    PUSH HL
    CALL M,READ_BYTE
    POP HL
    POP AF
    LD B,A
    AND $22
    JR Z,FILE_OUTPUT_WRITE
    INC HL
    INC HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC DE
    LD [HL],D
    DEC HL
    LD [HL],E
    LD A,D
    OR E
    JR Z,FILE_OUTPUT_RECORD_END
    POP AF
    PUSH AF
    CP $0D
    JR NZ,FILE_OUTPUT_WRITE
    POP AF
    PUSH HL
    PUSH DE
    PUSH BC
    CALL WRITE_BYTE
    POP BC
    POP DE
FILE_OUTPUT_PAD:
    PUSH DE
    PUSH BC
    BIT 7,B
    CALL NZ,READ_BYTE
    XOR A
    CALL WRITE_BYTE
    POP BC
    POP DE
    DEC DE
    LD A,D
    OR E
    JR NZ,FILE_OUTPUT_PAD
    POP HL
RESET_RECORD_COUNT:
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
    RET
FILE_OUTPUT_RECORD_END:
    CALL RESET_RECORD_COUNT
FILE_OUTPUT_WRITE:
    POP AF
    CALL WRITE_BYTE
    RET
FILE_INPUT:
    LD A,[INPUT_FILE_NUMBER]
    LD [READ_FILE_NUMBER],A
    CALL READ_BYTE
    JP Z,END_OF_DATA_ERROR
    PUSH AF
    LD A,[INPUT_FILE_NUMBER]
    CALL FIND_OPEN_FILE_ENTRY
    AND $22
    JR Z,FILE_INPUT_DONE
    INC HL
    INC HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC DE
    LD [HL],D
    DEC HL
    LD [HL],E
    LD A,D
    OR E
    JR Z,FILE_INPUT_RECORD_END
    POP AF
    PUSH AF
    CP $0D
    JR NZ,FILE_INPUT_DONE
    PUSH HL
FILE_INPUT_SKIP:
    PUSH DE
    CALL READ_BYTE
    POP DE
    DEC DE
    LD A,D
    OR E
    JR NZ,FILE_INPUT_SKIP
    POP HL
FILE_INPUT_RECORD_END:
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
FILE_INPUT_DONE:
    POP AF
    RET
DO_READ:
    CALL PARSE_FILE_NAME
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    CALL SKIP_SPACES
    JR Z,READ_SEQUENTIAL
    CALL PARSE_RECORD_OPTIONS
    JR C,READ_RANDOM
    RET
READ_SEQUENTIAL:
    LD HL,FILE_NAME
    CALL FIND_DECLARED_FILE
    JP NC,NO_BUFFERS_ERROR
    PUSH HL
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    JR Z,READ_SEQUENTIAL_OPEN
    LD A,[DRIVE]
    LD B,$01
    LD HL,FILE_NAME
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
READ_SEQUENTIAL_OPEN:
    POP HL
    PUSH AF
    LD A,[HL]
    INC HL
    OR [HL]
    LD B,$01
    JR Z,READ_SEQUENTIAL_MODE
    LD B,$03
READ_SEQUENTIAL_MODE:
    POP AF
    LD [INPUT_FILE_NUMBER],A
    LD HL,FILE_NAME
    CALL OPEN_SLOT
SET_FILE_INPUT:
    LD HL,[INPUT_HOOK]
    LD A,<JUMP_FILE_INPUT
    CP L
    JR NZ,SET_FILE_INPUT_HOOKS
    LD A,>JUMP_FILE_INPUT
    CP H
    SCF
    RET Z
SET_FILE_INPUT_HOOKS:
    LD [DEFAULT_INPUT_HOOK],HL
    LD HL,JUMP_FILE_INPUT
    LD [INPUT_HOOK],HL
    LD HL,[ECHO_HOOK]
    LD [SAVED_ECHO_HOOK],HL
    LD HL,NO_ECHO
    LD [ECHO_HOOK],HL
    SCF
NO_ECHO:
    RET
READ_RANDOM_OPEN:
    LD C,A
    LD A,$01
    CP B
    LD A,C
    JR Z,READ_RANDOM_RESET
    CALL SWITCH_FILE_DIRECTION
    JR READ_RANDOM_REOPEN
READ_RANDOM_RESET:
    LD [READ_FILE_NUMBER],A
    LD [INPUT_FILE_NUMBER],A
    CALL _RESET_FILE
    JR READ_RANDOM_SEEK
READ_RANDOM:
    PUSH HL
    PUSH DE
    OR A
    PUSH AF
    CALL REQUIRE_DECLARED_FILE
    LD A,[HL]
    INC HL
    OR [HL]
    JR Z,READ_TEXT_POSITION
    POP AF
    PUSH HL
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    JR Z,READ_RANDOM_OPEN
READ_RANDOM_REOPEN:
    LD A,[DRIVE]
    LD HL,FILE_NAME
    LD B,$01
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [INPUT_FILE_NUMBER],A
    LD HL,FILE_NAME
    LD B,$03
    CALL OPEN_SLOT
READ_RANDOM_SEEK:
    POP HL
    LD B,[HL]
    DEC HL
    LD C,[HL]
    PUSH BC
    JR READ_RANDOM_RECORDS
READ_RANDOM_SKIP_RECORD:
    PUSH DE
    PUSH BC
    JR READ_RANDOM_SKIP_COUNT
READ_RANDOM_SKIP_BYTE:
    PUSH BC
    CALL READ_BYTE
    POP BC
READ_RANDOM_SKIP_COUNT:
    LD A,B
    OR C
    DEC BC
    JR NZ,READ_RANDOM_SKIP_BYTE
READ_RANDOM_RECORDS:
    POP BC
    POP DE
    LD A,D
    OR E
    DEC DE
    JR NZ,READ_RANDOM_SKIP_RECORD
    POP DE
    PUSH BC
    JR READ_RANDOM_BYTES
READ_RANDOM_BYTE:
    DEC BC
    LD A,B
    OR C
    JR NZ,READ_RANDOM_SKIP
    POP BC
    PUSH BC
READ_RANDOM_SKIP:
    PUSH BC
    PUSH DE
    CALL READ_BYTE
    POP DE
    POP BC
READ_RANDOM_BYTES:
    LD A,D
    OR E
    DEC DE
    JR NZ,READ_RANDOM_BYTE
    POP DE
    LD A,[INPUT_FILE_NUMBER]
    CALL FIND_OPEN_FILE_ENTRY
    LD DE,$0004
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B
    JP SET_FILE_INPUT
READ_TEXT_POSITION:
    POP AF
    JP NZ,FILE_TYPE_MISMATCH_ERROR
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    JR Z,READ_TEXT_OPEN_ALREADY
READ_TEXT_OPEN:
    LD HL,FILE_NAME
    LD A,[DRIVE]
    LD B,$01
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [INPUT_FILE_NUMBER],A
    LD B,$01
    LD HL,FILE_NAME
    CALL OPEN_SLOT
    POP HL
    JR READ_TEXT_SKIP_COUNT
READ_TEXT_OPEN_ALREADY:
    LD C,A
    LD A,$01
    CP B
    JR NZ,READ_TEXT_REOPEN
    LD A,C
    LD [INPUT_FILE_NUMBER],A
    CALL FIND_OPEN_FILE_ENTRY
    INC HL
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD DE,$000D
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD DE,$000B
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH BC
    LD BC,$0007
    ADD HL,BC
    POP BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,H
    AND $03
    LD H,A
    EX DE,HL
    SBC HL,BC
    JR Z,READ_TEXT_SEEK
    LD A,H
    OR A
    JP NZ,RANGE_ERROR
    LD A,L
    LD L,H
    RLA
    JP C,RANGE_ERROR
    RLA
    JP C,RANGE_ERROR
    LD H,A
READ_TEXT_SEEK:
    ADD HL,DE
    JP C,RANGE_ERROR
    POP BC
    POP BC
    EX DE,HL
    LD H,B
    LD L,C
    SBC HL,DE
    JP Z,SET_FILE_INPUT
    JR NC,READ_TEXT_FORWARD
    PUSH BC
    LD A,[INPUT_FILE_NUMBER]
    LD [READ_FILE_NUMBER],A
    CALL _RESET_FILE
    JR READ_TEXT_SKIP_COUNT
READ_TEXT_SKIP:
    PUSH BC
    CALL READ_BYTE
READ_TEXT_SKIP_COUNT:
    POP BC
    LD A,B
    OR C
    DEC BC
    JR NZ,READ_TEXT_SKIP
    JP SET_FILE_INPUT
READ_TEXT_FORWARD:
    PUSH HL
    JR READ_TEXT_SKIP_COUNT
READ_TEXT_REOPEN:
    LD A,C
    CALL SWITCH_FILE_DIRECTION
    JP READ_TEXT_OPEN
DO_WRITE:
    CALL PARSE_FILE_NAME
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    CALL SKIP_SPACES
    JR Z,WRITE_SEQUENTIAL
    CALL PARSE_RECORD_OPTIONS
    JR C,WRITE_RANDOM
    RET
WRITE_SEQUENTIAL:
    LD HL,FILE_NAME
    CALL FIND_DECLARED_FILE
    JP NC,NO_BUFFERS_ERROR
    PUSH HL
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    CALL Z,SWITCH_FILE_DIRECTION
    LD A,[DRIVE]
    LD B,$02
    LD HL,FILE_NAME
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    PUSH AF
    CALL _RESET_FILE
    JP NZ,DOS_ERROR
    POP AF
    POP HL
    PUSH AF
    LD A,[HL]
    INC HL
    OR [HL]
    POP BC
    LD A,B
    LD B,$30
    JR NZ,WRITE_SEQUENTIAL_MODE
    LD B,$10
WRITE_SEQUENTIAL_MODE:
    LD [OUTPUT_FILE_NUMBER],A
    LD HL,FILE_NAME
    CALL OPEN_SLOT
SET_FILE_OUTPUT:
    LD HL,[OUTPUT_HOOK]
    LD A,<JUMP_FILE_OUTPUT
    CP L
    JR NZ,SET_FILE_OUTPUT_HOOK

    ; The original compares the high byte with L, not H, so this never finds the hook already set.
    LD A,>JUMP_FILE_OUTPUT
    CP L
    SCF
    RET Z
SET_FILE_OUTPUT_HOOK:
    LD [DEFAULT_OUTPUT_HOOK],HL
    LD HL,JUMP_FILE_OUTPUT
    LD [OUTPUT_HOOK],HL
    SCF
    RET
WRITE_RANDOM:
    PUSH HL
    PUSH DE
    OR A
    PUSH AF
    CALL REQUIRE_DECLARED_FILE
    LD A,[HL]
    INC HL
    OR [HL]
    JP Z,WRITE_TEXT_POSITION
    POP AF
    PUSH HL
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    CALL Z,SWITCH_FILE_DIRECTION
    LD DE,FILE_NAME
    LD A,[DRIVE]
    CALL _TRIM_FILE
    JP NZ,DOS_ERROR
    LD HL,FILE_NAME
    LD B,$01
    LD A,[DRIVE]
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [INPUT_FILE_NUMBER],A
    LD HL,FILE_NAME
    LD B,$03
    CALL OPEN_SLOT
    CALL FREE_TEMPORARY_NAME
    LD [APPEND_NAME_POINTER],HL
    LD A,[DRIVE]
    CALL _DELETE_FILE
    LD HL,[APPEND_NAME_POINTER]
    LD A,[DRIVE]
    LD BC,$0000
    LD D,B
    LD E,C
    CALL _MAKE_FILE
    JP NZ,DOS_ERROR
    LD HL,[APPEND_NAME_POINTER]
    LD A,[DRIVE]
    LD B,$02
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    POP HL
    LD B,[HL]
    DEC HL
    LD C,[HL]
    PUSH BC
    LD [LENGTH_OPTION],BC
    LD HL,[APPEND_NAME_POINTER]
    LD [OUTPUT_FILE_NUMBER],A
    LD [WRITE_FILE_NUMBER],A
    LD B,$B8
    CALL OPEN_SLOT
    LD A,[INPUT_FILE_NUMBER]
    LD [READ_FILE_NUMBER],A
    JR WRITE_RANDOM_RECORDS
WRITE_RANDOM_SKIP_RECORD:
    PUSH DE
    PUSH BC
    JR COPY_RECORD_COUNT
COPY_RECORD_BYTE:
    PUSH BC
    CALL READ_BYTE
    CALL WRITE_BYTE
    POP BC
COPY_RECORD_COUNT:
    LD A,B
    OR C
    DEC BC
    JR NZ,COPY_RECORD_BYTE
WRITE_RANDOM_RECORDS:
    POP BC
    POP DE
    LD A,D
    OR E
    DEC DE
    JR NZ,WRITE_RANDOM_SKIP_RECORD
    POP DE
    PUSH BC
    JR WRITE_RANDOM_BYTES
WRITE_RANDOM_BYTE:
    DEC BC
    LD A,B
    OR C
    JR NZ,WRITE_RANDOM_COPY
    POP BC
    PUSH BC
WRITE_RANDOM_COPY:
    PUSH BC
    PUSH DE
    CALL READ_BYTE
    CALL WRITE_BYTE
    POP DE
    POP BC
WRITE_RANDOM_BYTES:
    LD A,D
    OR E
    DEC DE
    JR NZ,WRITE_RANDOM_BYTE
    POP DE
    LD A,[OUTPUT_FILE_NUMBER]
    CALL FIND_OPEN_FILE_ENTRY
    LD DE,$0004
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B
    JP SET_FILE_OUTPUT
WRITE_TEXT_POSITION:
    POP AF
    JP NZ,FILE_TYPE_MISMATCH_ERROR
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    CALL Z,SWITCH_FILE_DIRECTION
    LD HL,FILE_NAME
    LD A,[DRIVE]
    LD B,$01
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [INPUT_FILE_NUMBER],A
    LD B,$01
    LD HL,FILE_NAME
    CALL OPEN_SLOT
    CALL FREE_TEMPORARY_NAME
    LD [APPEND_NAME_POINTER],HL
    LD A,[DRIVE]
    CALL _DELETE_FILE
    LD HL,[APPEND_NAME_POINTER]
    LD BC,$0000
    LD D,B
    LD E,C
    LD A,[DRIVE]
    CALL _MAKE_FILE
    JP NZ,DOS_ERROR
    LD A,[DRIVE]
    LD B,$02
    LD HL,[APPEND_NAME_POINTER]
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [OUTPUT_FILE_NUMBER],A
    LD B,$98
    LD HL,$0000
    LD [LENGTH_OPTION],HL
    LD HL,[APPEND_NAME_POINTER]
    CALL OPEN_SLOT
    LD A,[INPUT_FILE_NUMBER]
    CALL FIND_OPEN_FILE_ENTRY
    INC HL
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,[OUTPUT_FILE_NUMBER]
    CALL SET_REPLACED_NAME
    POP BC
    POP BC
    LD A,[INPUT_FILE_NUMBER]
    LD [READ_FILE_NUMBER],A
    LD A,[OUTPUT_FILE_NUMBER]
    LD [WRITE_FILE_NUMBER],A
    JR WRITE_TEXT_COPY_COUNT
WRITE_TEXT_COPY:
    PUSH BC
    CALL READ_BYTE
    CALL WRITE_BYTE
    POP BC
WRITE_TEXT_COPY_COUNT:
    LD A,B
    OR C
    DEC BC
    JR NZ,WRITE_TEXT_COPY
    JP SET_FILE_OUTPUT
REQUIRE_DECLARED_FILE:
    LD HL,FILE_NAME
    CALL FIND_DECLARED_FILE
    RET C
    JP NO_BUFFERS_ERROR
RECORD_OPTIONS_NONE:
    OR A
    RET
PARSE_RECORD_OPTIONS:
    LD A,[DE]
    CP $2C
    JP NZ,RECORD_OPTIONS_NONE
    INC DE
    CALL SKIP_SPACES
    RET Z
    LD B,$42
    AND $5F
    CP B
    JR Z,PARSE_RECORD_FIRST
    LD B,$52
    CP B
    JP NZ,RECORD_OPTIONS_NONE
PARSE_RECORD_FIRST:
    LD C,$01
    PUSH BC
    CALL PARSE_RECORD_VALUE
    POP HL
    RET NC
    LD C,L
    LD HL,[LENGTH_OPTION]
    LD [ADDRESS_OPTION],HL
    CALL SKIP_SPACES
    JR Z,PARSE_RECORD_RESULT
    PUSH BC
    CALL PARSE_RECORD_SECOND
    POP BC
    RET NC
    CALL SKIP_SPACES
    RET NZ
    INC C
PARSE_RECORD_RESULT:
    DEC C
    LD A,$42
    JR Z,PARSE_RECORD_ONE
    CP B
    LD DE,[ADDRESS_OPTION]
    LD HL,[LENGTH_OPTION]
    JR Z,PARSE_RECORD_BOTH
    EX DE,HL
PARSE_RECORD_BOTH:
    LD A,$01
    SCF
    RET
PARSE_RECORD_ONE:
    CP B
    JR Z,PARSE_RECORD_BYTE
    LD HL,[ADDRESS_OPTION]
    LD DE,$0000
    XOR A
    SCF
    RET
PARSE_RECORD_BYTE:
    LD DE,[ADDRESS_OPTION]
    LD HL,$0000
    LD A,$01
    SCF
    RET
PARSE_RECORD_SECOND:
    CALL SKIP_COMMA
    RET NC
    CALL SKIP_SPACES
    RET Z
    AND $5F
    CP B
    JR NZ,RECORD_OPTIONS_NONE
PARSE_RECORD_VALUE:
    XOR $10
    LD B,A
    INC DE
    CALL PARSE_OPTION_VALUE
    RET
DO_NOMON:
    LD HL,NOMON_HANDLERS
    JR MON_OPTIONS
DO_MON:
    LD HL,MON_HANDLERS
MON_OPTIONS:
    PUSH HL
    LD BC,$0005
MON_OPTION:
    LD A,[DE]
    AND $5F
    LD HL,MON_LETTERS
    PUSH BC
    LD BC,$0004
    CPIR
    JR NZ,MON_OPTIONS_BAD_POPPED
    LD H,B
    LD L,C
    ADD HL,BC
    POP BC
    DEC C
    JP Z,MON_OPTIONS_BAD
    RRA
    AND $03
    CP $03
    JR NZ,MON_OPTION_INDEX
    INC A
MON_OPTION_INDEX:
    ADD A,A
    INC A
    INC A
    INC A
    ADD A,B
    LD B,A
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    ADD HL,DE
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL JUMP_HL
    INC DE
    CALL SKIP_SPACES
    JR Z,MON_OPTIONS_CHECK
    CP $2C
    JP NZ,MON_OPTIONS_BAD
    INC DE
    CALL SKIP_SPACES
    JP MON_OPTION
MON_OPTIONS_CHECK:
    LD A,B
    LD HL,MON_COMBINATIONS
    LD BC,$000F
    CPIR
    POP HL
    SCF
    RET Z
    OR A
    RET
MON_OPTIONS_BAD_POPPED:
    POP BC
MON_OPTIONS_BAD:
    POP HL
    OR A
    RET
NOMON_HANDLERS:
    .word NOMON_INPUT_ECHO
    .word NOMON_COMMANDS
    .word NOMON_INPUT
    .word NOMON_OUTPUT
MON_HANDLERS:
    .word MON_INPUT_ECHO
    .word MON_COMMANDS
    .word MON_INPUT
    .word MON_OUTPUT
MON_LETTERS:
    .byte "OICL"
MON_COMBINATIONS:
    .byte $13, $1A, $0F, $08, $03, $0A, $07, $0B, $10, $05, $0E, $0C, $17, $12, $15
MON_COMMANDS:
    LD HL,ECHO_DOS_COMMAND
    LD [COMMAND_ECHO_VECTOR],HL
    RET
MON_OUTPUT:
    LD HL,FILE_OUTPUT_ECHO
    LD [FILE_OUTPUT_VECTOR],HL
    RET
MON_INPUT:
    LD HL,FILE_INPUT_MON
    LD [FILE_INPUT_VECTOR],HL
    RET
MON_INPUT_ECHO:
    LD HL,CONSOLE_OUTPUT
    LD [INPUT_ECHO_VECTOR],HL
    RET
NOMON_COMMANDS:
    LD HL,NO_MONITOR
    LD [COMMAND_ECHO_VECTOR],HL
NO_MONITOR:
    RET
NOMON_OUTPUT:
    LD HL,FILE_OUTPUT
    LD [FILE_OUTPUT_VECTOR],HL
    RET
NOMON_INPUT:
    LD HL,FILE_INPUT
    LD [FILE_INPUT_VECTOR],HL
    RET
NOMON_INPUT_ECHO:
    LD HL,NO_MONITOR
    LD [INPUT_ECHO_VECTOR],HL
    RET
FILE_NAME_CHARACTERS:
    .byte $21, $23, $24, $25, $26, $27, $2B, $2D, $2E, $40, $5C, $5E, $60, $7B, $7D, $7E
    .byte $7C, $5F
TEMPORARY_NAME_1:
    .byte "$$$$1A", $03
TEMPORARY_NAME_2:
    .byte "$$$$2A", $03
DEVICE_LETTERS:
    .byte "SVD"
VALID_DEVICES:
    .byte $01, $10, $13, $11, $23, $14, $24
DRIVE_DEVICES:
    .byte $08, $18, $09, $19, $04, $05
IS_FILE_NAME_CHARACTER:
    LD A,[DE]
    CALL IS_LETTER_A
    RET C
    CALL IS_DIGIT_A
    RET C
    PUSH BC
    PUSH HL
    LD BC,$0012
    LD HL,FILE_NAME_CHARACTERS
    CPIR
    POP HL
    POP BC
    SCF
    RET Z
    CCF
    RET
SKIP_COMMA:
    CALL SKIP_SPACES
    RET Z
    SUB $2C
    INC DE
    SCF
    RET Z
NO_COMMA:
    CCF
    RET
PARSE_NEW_FILE_NAME:
    CALL SKIP_COMMA
    RET NC
    LD HL,NEW_FILE_NAME
    JR PARSE_FILE_NAME_INTO
PARSE_FILE_NAME:
    LD HL,FILE_NAME
PARSE_FILE_NAME_INTO:
    LD BC,$000A
    CALL SKIP_SPACES
    RET Z
    CALL IS_FILE_NAME_CHARACTER
    RET NC
PARSE_FILE_NAME_COPY:
    EX DE,HL
    LDI
    EX DE,HL
    JP PO,PARSE_FILE_NAME_END
    CALL IS_FILE_NAME_CHARACTER
    JR C,PARSE_FILE_NAME_COPY
    .byte $FE                       ; CP: skips the byte below
PARSE_FILE_NAME_SKIP:
    INC DE
PARSE_FILE_NAME_END:
    CALL IS_FILE_NAME_CHARACTER
    JR C,PARSE_FILE_NAME_SKIP
    LD [HL],$41
    INC HL
    LD [HL],$03
    SCF
    RET
PARSE_DEVICE_OPTIONS:
    LD BC,$0000
    CALL SKIP_SPACES
    JR Z,NO_COMMA
    CP $2C
    JR NZ,PARSE_DEVICE_OPTION_FIRST
    INC DE
    CALL SKIP_SPACES
    RET Z
PARSE_DEVICE_OPTION_FIRST:
    CALL PARSE_DEVICE_OPTION
    RET NC
    LD A,C
    OR C
    RET Z
    CP $04
    RET NC
    LD A,B
    LD BC,$0007
    LD HL,VALID_DEVICES
    CPIR
    RET Z
DEVICE_OPTIONS_BAD:
    OR A
    RET
PARSE_SLOT_OR_VOLUME:
    INC C
    SUB $43
    ADD A,B
    LD B,A
    JR C,NO_COMMA
    CALL SKIP_SPACES
    RET Z
    CALL IS_DIGIT_A
    RET NC
    INC DE
PARSE_DEVICE_OPTION_NEXT:
    CALL SKIP_SPACES
    JR Z,NO_COMMA
    CP $2C
    JR NZ,DEVICE_OPTIONS_BAD
    INC DE
    CALL SKIP_SPACES
    RET Z
PARSE_DEVICE_OPTION:
    AND $DF
    PUSH BC
    LD BC,$0003
    LD HL,DEVICE_LETTERS
    CPIR
    POP BC
    RET NZ
    INC DE
    JP PE,PARSE_SLOT_OR_VOLUME
    INC C
    INC B
    RET Z
    CALL SKIP_SPACES
    RET Z
    SUB $31
    CP $07
    RET NC
    LD HL,DRIVE_DEVICES
    ADD A,L
    LD L,A
    JR NC,SET_DRIVE
    INC H
SET_DRIVE:
    LD A,[HL]
    LD [DRIVE],A
    INC DE
    JR PARSE_DEVICE_OPTION_NEXT
FIND_FILE_TYPE:
    PUSH BC
    LD A,$03
    LD BC,$000C
    CPIR
    POP BC
    DEC HL
    DEC HL
    RET
SET_NEW_FILE_TYPE:
    LD HL,NEW_FILE_NAME
    JR SET_FILE_TYPE_AT
SET_FILE_TYPE:
    LD HL,FILE_NAME
SET_FILE_TYPE_AT:
    PUSH AF
    CALL FIND_FILE_TYPE
    POP AF
    LD [HL],A
    RET
FREE_TEMPORARY_NAME:
    LD HL,TEMPORARY_NAME_1
    CALL _CHECK_FCB
    RET NZ
    LD HL,TEMPORARY_NAME_2
    CALL _CHECK_FCB
    RET NZ
    JP NO_BUFFERS_ERROR
OPEN_PROGRAM_FILE:
    LD A,$41
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD B,$01
    LD HL,FILE_NAME
    CALL _OPEN_FILE
    LD [READ_FILE_NUMBER],A
    RET Z
    LD A,$48
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD B,$01
    LD HL,FILE_NAME
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [READ_FILE_NUMBER],A
    LD BC,$0003
    LD HL,BYTE_BUFFER
    CALL _READ_FILE
    JR NZ,OPEN_PROGRAM_FILE_ERROR
    LD A,[PROGRAM_FILE_TYPE]
    DEC A
    JR NZ,CHECK_PROGRAM_FILE
    LD BC,[BYTE_BUFFER]
    JR SKIP_PROGRAM_HEADER
SKIP_PROGRAM_HEADER_BYTE:
    PUSH BC
    LD A,[READ_FILE_NUMBER]
    LD BC,$0001
    LD HL,BYTE_BUFFER
    CALL _READ_FILE
    JR NZ,OPEN_PROGRAM_FILE_ERROR
    POP BC
    DEC BC
SKIP_PROGRAM_HEADER:
    LD A,B
    OR C
    JR NZ,SKIP_PROGRAM_HEADER_BYTE
    RET
CHECK_PROGRAM_FILE:
    LD A,[READ_FILE_NUMBER]
    CALL CYA
    RET Z
    LD A,[READ_FILE_NUMBER]
    CALL _CLOSE_FILE
    JP FILE_TYPE_MISMATCH_ERROR
OPEN_PROGRAM_FILE_ERROR:
    PUSH AF
    LD A,[READ_FILE_NUMBER]
    CALL _CLOSE_FILE
    POP AF
    JP DOS_ERROR
REPLACE_FILE:
    PUSH AF
    LD BC,$000C
    LD DE,NEW_FILE_NAME
    LD HL,FILE_NAME
    LDIR
    LD A,$41
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,FILE_ENTRY
    CALL _QUERY_FILE
    JR Z,REPLACE_FILE_BACKUP
    LD A,$48
    CALL SET_FILE_TYPE
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,FILE_ENTRY
    CALL _QUERY_FILE
    JR NZ,REPLACE_FILE_RENAME_NEW
REPLACE_FILE_BACKUP:
    LD A,$61
    CALL SET_NEW_FILE_TYPE
    LD A,[DRIVE]
    LD HL,NEW_FILE_NAME
    CALL _DELETE_FILE
    JR Z,REPLACE_FILE_RENAME_OLD
    LD A,$68
    CALL SET_NEW_FILE_TYPE
    LD A,[DRIVE]
    LD HL,NEW_FILE_NAME
    CALL _DELETE_FILE
REPLACE_FILE_RENAME_OLD:
    LD HL,FILE_NAME
    CALL FIND_FILE_TYPE
    LD A,[HL]
    PUSH AF
    LD HL,NEW_FILE_NAME
    CALL FIND_FILE_TYPE
    POP AF
    OR $20
    LD [HL],A
    LD A,[DRIVE]
    LD DE,FILE_NAME
    LD HL,NEW_FILE_NAME
    CALL _RENAME_FILE
    JP NZ,DOS_ERROR
REPLACE_FILE_RENAME_NEW:
    POP AF
    CALL SET_NEW_FILE_TYPE
    LD A,[DRIVE]
    LD DE,[FILE_NAME_POINTER]
    LD HL,NEW_FILE_NAME
    CALL _RENAME_FILE
    RET Z
    JP DOS_ERROR
;; Reads a byte from the file READ_FILE_NUMBER into BYTE_BUFFER; a DOS error other than the file's end goes to
;; DOS_ERROR.
;; Out: A = the byte, zero = set at the end of the file
READ_BYTE:
    LD A,[READ_FILE_NUMBER]
    LD BC,$0001
    LD HL,BYTE_BUFFER
    CALL _READ_FILE
    JR NZ,READ_BYTE_ERROR
    LD A,B
    OR C
    LD HL,BYTE_BUFFER
    LD A,[HL]
    RET
READ_BYTE_ERROR:
    CP $0A
    RET Z
    JP DOS_ERROR
;; Writes A to the file WRITE_FILE_NUMBER; a DOS error goes to DOS_ERROR.
;; In: A = the byte
WRITE_BYTE:
    LD HL,BYTE_BUFFER
    LD [HL],A
    LD BC,$0001
    LD A,[WRITE_FILE_NUMBER]
    CALL _WRITE_FILE
    RET Z
    JP DOS_ERROR
DO_SAVE:
    LD HL,[OUTPUT_HOOK]
    PUSH HL
    LD HL,WRITE_BYTE
    LD [OUTPUT_HOOK],HL
    CALL PARSE_FILE_NAME
    JP NC,SAVE_DONE
    CALL PARSE_DEVICE_OPTIONS
    JP NC,SAVE_DONE
    CALL FREE_TEMPORARY_NAME
    LD [FILE_NAME_POINTER],HL
    LD A,[DRIVE]
    CALL _DELETE_FILE
    CALL MEASURE_PROGRAM
    LD A,[DRIVE]
    LD HL,[FILE_NAME_POINTER]
    LD BC,[LENGTH_OPTION]
    LD DE,[ADDRESS_OPTION]
    CALL _MAKE_FILE
    JP NZ,DOS_ERROR
    LD A,[DRIVE]
    LD B,$02
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD [WRITE_FILE_NUMBER],A
    LD B,$FF
    LD HL,[FILE_NAME_POINTER]
    CALL OPEN_SLOT
    CALL LIST_PROGRAM
    LD A,[WRITE_FILE_NUMBER]
    CALL _CLOSE_FILE
    JP NZ,DOS_ERROR
    LD A,[WRITE_FILE_NUMBER]
    LD B,A
    CALL FREE_SLOT
    LD A,[DRIVE]
    LD DE,[FILE_NAME_POINTER]
    CALL _TRIM_FILE
    JP NZ,DOS_ERROR
    LD A,$41
    CALL REPLACE_FILE
    SCF
SAVE_DONE:
    POP HL
    LD [OUTPUT_HOOK],HL
    RET
LOAD_INPUT:
    CALL READ_BYTE
    RET NZ
    LD HL,[ADDRESS_OPTION]
    LD [INPUT_HOOK],HL
    LD HL,[LENGTH_OPTION]
    LD [OUTPUT_HOOK],HL
    LD HL,[SAVED_ECHO_HOOK]
    LD [ECHO_HOOK],HL
    LD A,[READ_FILE_NUMBER]
    CALL _CLOSE_FILE
    JP NZ,DOS_ERROR
    LD A,[READ_FILE_NUMBER]
    LD B,A
    CALL FREE_SLOT
    LD A,$0D
NO_OUTPUT:
    RET
DO_LOAD:
    CALL OPEN_PROGRAM
    LD HL,LOAD_INPUT
LOAD_FROM_FILE:
    LD [INPUT_HOOK],HL
    LD HL,[ECHO_HOOK]
    LD [SAVED_ECHO_HOOK],HL
    LD HL,[INPUT_ECHO_VECTOR]
    LD [ECHO_HOOK],HL
    LD HL,[OUTPUT_HOOK]
    LD [LENGTH_OPTION],HL
    LD HL,NO_OUTPUT
    LD [OUTPUT_HOOK],HL
    JP STMT_NEW
DO_RUN:
    CALL OPEN_PROGRAM
RUN_FROM_FILE:
    LD HL,RUN_INPUT
    JR LOAD_FROM_FILE
RUN_HELLO_FILE:
    CALL OPEN_PROGRAM_NAMED
    JR RUN_FROM_FILE
OPEN_PROGRAM:
    CALL PARSE_FILE_NAME
    RET NC
    CALL PARSE_DEVICE_OPTIONS
    RET NC
OPEN_PROGRAM_NAMED:
    CALL OPEN_PROGRAM_FILE
    LD A,[READ_FILE_NUMBER]
    LD B,$FF
    LD HL,FILE_NAME
    CALL OPEN_SLOT
    LD HL,[INPUT_HOOK]
    LD [ADDRESS_OPTION],HL
    RET
RUN_INPUT:
    CALL READ_BYTE
    RET NZ
    LD HL,[ADDRESS_OPTION]
    LD [INPUT_HOOK],HL
    LD HL,[LENGTH_OPTION]
    LD [OUTPUT_HOOK],HL
    LD HL,[SAVED_ECHO_HOOK]
    LD [ECHO_HOOK],HL
    LD A,[READ_FILE_NUMBER]
    CALL _CLOSE_FILE
    JP NZ,DOS_ERROR
    LD A,[READ_FILE_NUMBER]
    LD B,A
    CALL FREE_SLOT
    EXX
    LD C,$00
    EXX
    JP STMT_RUN
LIST_PROGRAM:
    XOR A
    LD [LIST_SPACE],A
    LD HL,[LINE_INDEX]
    LD BC,[LINE_COUNT]
    JR LIST_PROGRAM_NEXT
LIST_PROGRAM_LINE:
    CALL LIST_LINE
    DEC BC
LIST_PROGRAM_NEXT:
    LD A,B
    OR C
    JR NZ,LIST_PROGRAM_LINE
    LD A,$20
    LD [LIST_SPACE],A
    RET
;; The DOS errors' messages, by their numbers from $16.
DOS_ERROR_MESSAGES:
    .byte 0
    .byte 11, "Range Error"
    .byte 15, "Write Protected"
    .byte 11, "End of Data"
    .byte 0
    .byte 14, "File Not Found"
    .byte 9, "I/O Error"
    .byte 12, "No More Room"
    .byte 11, "File Locked"
    .byte 12, "Syntax Error"
    .byte 20, "No Buffers Available"
    .byte 18, "File Type Mismatch"
    .byte 0
    .byte 0
    .byte 23, "Control Buffer Overflow"
;; Reports an error from EOS's file routines as SmartBASIC's own: No More Room, File Not Found, Range Error,
;; No Buffers Available, File Locked, or else I/O Error.
;; In: A = EOS's error code
DOS_ERROR:
    CP $0C
    JR Z,NO_MORE_ROOM_ERROR
    CP $0D
    JR Z,NO_MORE_ROOM_ERROR
    CP $05
    JR Z,FILE_NOT_FOUND_ERROR
    CP $11
    JR Z,RANGE_ERROR
    CP $07
    JR Z,NO_BUFFERS_ERROR
    CP $10
    JR Z,FILE_LOCKED_ERROR
DOS_IO_ERROR:
    LD A,$1C
    .byte $01                       ; LD BC,: skips the two bytes below
DOS_ERROR_16H:
    LD A,$16
    .byte $01                       ; LD BC,: skips the two bytes below
CONTROL_BUFFER_OVERFLOW_ERROR:
    LD A,$24
    .byte $01                       ; LD BC,: skips the two bytes below
RANGE_ERROR:
    LD A,$17
    .byte $01                       ; LD BC,: skips the two bytes below
WRITE_PROTECTED_ERROR:
    LD A,$18
    .byte $01                       ; LD BC,: skips the two bytes below
END_OF_DATA_ERROR:
    LD A,$19
    .byte $01                       ; LD BC,: skips the two bytes below
FILE_NOT_FOUND_ERROR:
    LD A,$1B
    .byte $01                       ; LD BC,: skips the two bytes below
DOS_ERROR_1AH:
    LD A,$1A
    .byte $01                       ; LD BC,: skips the two bytes below
NO_MORE_ROOM_ERROR:
    LD A,$1D
    .byte $01                       ; LD BC,: skips the two bytes below
FILE_LOCKED_ERROR:
    LD A,$1E
    .byte $01                       ; LD BC,: skips the two bytes below
DOS_SYNTAX_ERROR_REPORT:
    LD A,$1F
    .byte $01                       ; LD BC,: skips the two bytes below
NO_BUFFERS_ERROR:
    LD A,$20
    .byte $01                       ; LD BC,: skips the two bytes below
FILE_TYPE_MISMATCH_ERROR:
    LD A,$21
REPORT_DOS_ERROR:
    LD [ERROR_NUMBER],A
    EXX
    SET 2,B
    BIT 6,B
    EXX
    JR Z,PRINT_DOS_ERROR
    EXX
    LD [CONTINUE_POINTER],DE
    LD [CONTINUE_LINE],HL
    BIT 0,B
    EXX
    JP NZ,GOTO_ERROR_HANDLER
PRINT_DOS_ERROR:
    CALL RESET_HOOKS_AND_FILES
    CALL PRINT_RETURN
    LD A,[ERROR_NUMBER]
    SUB $16
    LD B,A
    LD HL,DOS_ERROR_MESSAGES
    JR Z,PRINT_DOS_ERROR_TEXT
PRINT_DOS_ERROR_FIND:
    LD A,[HL]
    INC HL
    ADD A,L
    LD L,A
    JR NC,PRINT_DOS_ERROR_NEXT
    INC H
PRINT_DOS_ERROR_NEXT:
    DJNZ PRINT_DOS_ERROR_FIND
PRINT_DOS_ERROR_TEXT:
    CALL PRINT_COUNTED
    CALL PRINT_RETURN
    JP WARM_START
RESET_HOOKS_AND_FILES:
    LD HL,SCREEN_OUTPUT
    LD [OUTPUT_HOOK],HL
    LD HL,CONSOLE_INPUT
    LD [INPUT_HOOK],HL
    LD HL,CONSOLE_OUTPUT
    LD [ECHO_HOOK],HL
    LD B,$02
    LD HL,OPEN_FILES - 1
RESET_FILES_NEXT:
    PUSH BC
    INC HL
    LD A,[HL]
    INC HL
    OR A
    JR Z,RESET_FILES_SKIP
    XOR A
    DEC HL
    LD [HL],A
    INC HL
    LD A,[HL]
    PUSH HL
    CALL _CLOSE_FILE
    POP HL
    PUSH HL
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD E,L
    LD D,H
    LD BC,$0017
    ADD HL,BC
    LD A,[HL]
    CALL _TRIM_FILE
    POP HL
RESET_FILES_SKIP:
    LD DE,$0008
    ADD HL,DE
    POP BC
    DJNZ RESET_FILES_NEXT
    LD HL,DECLARED_FILES
    LD B,$02
    LD DE,$000E
    XOR A
CLEAR_DECLARATIONS:
    LD [HL],A
    ADD HL,DE
    DJNZ CLEAR_DECLARATIONS
    RET
DO_OPEN:
    CALL PARSE_FILE_NAME
    RET NC
    PUSH DE
    CALL PARSE_LENGTH_OPTION
    POP HL
    JR C,OPEN_OPTIONS
    EX DE,HL
    LD HL,$0000
    LD [LENGTH_OPTION],HL
OPEN_OPTIONS:
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    LD DE,FILE_NAME
    LD HL,FILE_ENTRY
    LD A,[DRIVE]
    CALL _QUERY_FILE
    JR Z,OPEN_EXISTING
    CP $05
    JP NZ,DOS_ERROR
    LD HL,FILE_NAME
    LD BC,$0000
    LD D,B
    LD E,C
    LD A,[DRIVE]
    CALL _MAKE_FILE
    JR Z,DECLARE_FILE
    JP DOS_ERROR
OPEN_EXISTING:
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    JR NZ,DECLARE_FILE
    CALL _RESET_FILE
    JP NZ,DOS_ERROR
DECLARE_FILE:
    LD HL,DECLARED_FILES
    LD DE,$000E
    LD B,$02
DECLARE_FILE_FIND:
    LD A,[HL]
    OR A
    JR Z,DECLARE_FILE_STORE
    ADD HL,DE
    DJNZ DECLARE_FILE_FIND
    JP NO_BUFFERS_ERROR
DECLARE_FILE_STORE:
    EX DE,HL
    LD HL,FILE_NAME
    LD BC,$000C
    LDIR
    LD HL,[LENGTH_OPTION]
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    SCF
    RET
DO_CLOSE:
    CALL PARSE_FILE_NAME
    RET NC
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    LD A,$41
    CALL SET_FILE_TYPE
    LD HL,FILE_NAME
    CALL _CHECK_FCB
    JR Z,CLOSE_OPEN_FILE
    LD HL,FILE_NAME
    CALL NAME_LENGTH
    DEC C
    DEC C
    PUSH BC
    LD HL,OPEN_FILES
    LD B,$02
CLOSE_FIND_APPEND:
    LD DE,$0007
    LD A,[HL]
    INC HL
    LD C,[HL]
    ADD HL,DE
    OR A
    JR Z,CLOSE_FIND_APPEND_NEXT
    RRCA
    JR C,CLOSE_FIND_APPEND_NEXT
    AND $60
    JR Z,CLOSE_FIND_APPEND_NEXT
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    EX [SP],HL
    PUSH BC
    LD B,L
    LD C,L
    LD HL,FILE_NAME
    CALL COMPARE_WORD_EXACT
    LD L,C
    POP BC
    EX [SP],HL
    JR Z,CLOSE_APPEND_FOUND
CLOSE_FIND_APPEND_NEXT:
    INC HL
    INC HL
    DJNZ CLOSE_FIND_APPEND
    POP HL
    LD A,[DRIVE]
    LD DE,FILE_NAME
    CALL _TRIM_FILE
    JP FORGET_DECLARATION
CLOSE_APPEND_FOUND:
    POP HL
    LD A,C
CLOSE_OPEN_FILE:
    PUSH AF
    CALL FIND_OPEN_FILE_ENTRY
    RRCA
    RLA
    JR NC,CLOSE_BY_DIRECTION
    POP AF
    PUSH AF
    CALL FIND_OTHER_FILE
    JP Z,CLOSE_INPUT_FILE
    JP P,CLOSE_INPUT_FILE
    POP AF
    XOR $03
    JR CLOSE_OPEN_FILE
CLOSE_BY_DIRECTION:
    AND $C0
    JP Z,CLOSE_OUTPUT_FILE
    RLCA
    JR NC,CLOSE_APPENDED
    JR COPY_APPEND_REST
COPY_APPEND_BYTE:
    CALL WRITE_BYTE
COPY_APPEND_REST:
    CALL READ_BYTE
    JR NZ,COPY_APPEND_BYTE
    LD A,[READ_FILE_NUMBER]
    CALL _CLOSE_FILE
    LD A,[READ_FILE_NUMBER]
    LD B,A
    CALL FREE_SLOT
    LD HL,CONSOLE_INPUT
    LD [INPUT_HOOK],HL
CLOSE_APPENDED:
    POP AF
    PUSH AF
    CALL _CLOSE_FILE
    JP NZ,DOS_ERROR
    LD A,[DRIVE]
    LD DE,[APPEND_NAME_POINTER]
    CALL _TRIM_FILE
    LD HL,[APPEND_NAME_POINTER]
    LD [FILE_NAME_POINTER],HL
    LD A,$41
    CALL SET_FILE_TYPE
    LD A,$41
    CALL REPLACE_FILE
    POP BC
    CALL FREE_SLOT
    LD HL,SCREEN_OUTPUT
    LD [OUTPUT_HOOK],HL
    JR FORGET_DECLARATION
CLOSE_INPUT_FILE:
    LD HL,CONSOLE_INPUT
    LD [INPUT_HOOK],HL
    LD HL,CONSOLE_OUTPUT
    LD [ECHO_HOOK],HL
    JR CLOSE_AND_TRIM
CLOSE_OUTPUT_FILE:
    LD HL,SCREEN_OUTPUT
    LD [OUTPUT_HOOK],HL
CLOSE_AND_TRIM:
    POP AF
    PUSH AF
    CALL _CLOSE_FILE
    JP NZ,DOS_ERROR
    LD A,[DRIVE]
    LD DE,FILE_NAME
    CALL _TRIM_FILE
    POP BC
    JP NZ,DOS_ERROR
    CALL FREE_SLOT
FORGET_DECLARATION:
    LD HL,FILE_NAME
    CALL FIND_DECLARED_FILE
    CCF
    RET C
    LD BC,$FFF4
    ADD HL,BC
    LD [HL],$00
    SCF
    RET
SWITCH_FILE_DIRECTION:
    PUSH AF
    CALL FIND_DECLARED_FILE
    POP AF
    EX DE,HL
    LD B,[HL]
    PUSH BC
    PUSH HL
    PUSH AF
    CALL FIND_OTHER_FILE
    JR Z,SWITCH_CLOSE_INPUT
    JP P,SWITCH_CLOSE_INPUT
    POP AF
    XOR $03
    CALL CLOSE_APPEND_ENTRY
SWITCH_FILE_DONE:
    POP HL
    POP AF
    LD [HL],A
    RET
SWITCH_CLOSE_INPUT:
    POP AF
    CALL CLOSE_INPUT_ENTRY
    JR SWITCH_FILE_DONE
CLOSE_INPUT_ENTRY:
    PUSH AF
    JP CLOSE_INPUT_FILE
CLOSE_APPEND_ENTRY:
    PUSH AF
    JP COPY_APPEND_REST
FIND_OTHER_FILE:
    XOR $03
    LD HL,OPEN_FILES + 1
    LD B,$02
    LD DE,$000A
FIND_OTHER_FILE_NEXT:
    CP [HL]
    JR Z,FIND_OTHER_FILE_FOUND
    ADD HL,DE
    DJNZ FIND_OTHER_FILE_NEXT
    XOR A
    JR FIND_OTHER_FILE_DONE
FIND_OTHER_FILE_FOUND:
    DEC HL
    LD A,[HL]
FIND_OTHER_FILE_DONE:
    OR A
    RET
DO_PR:
    CALL PARSE_SLOT_NUMBER
    RET NC
    CALL SET_OUTPUT_HOOK
    SCF
    RET
DO_IN:
    CALL PARSE_SLOT_NUMBER
    RET NC
    CALL SET_INPUT_HOOK
    SCF
    RET
NOT_SLOT_NUMBER:
    OR A
    RET
PARSE_SLOT_NUMBER:
    CALL SKIP_SPACES
    RET Z
    CP $23
    JR NZ,NOT_SLOT_NUMBER
    INC DE
    CALL SKIP_SPACES
    RET Z
    CALL IS_DIGIT_A
    RET NC
    SUB $30
    CP $08
    RET NC
    LD L,A
    LD H,$00
    RET
OPEN_SLOT:
    PUSH DE
    PUSH HL
    PUSH BC
    PUSH AF
    LD B,$02
    LD HL,OPEN_FILES
    LD DE,$000A
OPEN_SLOT_FIND:
    LD A,[HL]
    OR A
    JR Z,OPEN_SLOT_FOUND
    ADD HL,DE
    DJNZ OPEN_SLOT_FIND
    JP NO_BUFFERS_ERROR
OPEN_SLOT_FOUND:
    POP AF
    POP BC
    LD [HL],B
    INC HL
    LD [HL],A
    EX [SP],HL
    PUSH HL
    PUSH BC
    PUSH AF
    CALL _CHECK_FCB
    JR NZ,OPEN_SLOT_NO_FCB
    POP AF
    POP BC
    EX DE,HL
    POP HL
    EX [SP],HL
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    PUSH BC
    INC B
    JR Z,OPEN_SLOT_DONE
    POP BC
    POP DE
    PUSH DE
    PUSH BC
    PUSH AF
    PUSH HL
    EX DE,HL
    BIT 3,B
    JR NZ,OPEN_SLOT_BUFFER
    CALL FIND_DECLARED_FILE
    JP NC,NO_BUFFERS_ERROR
    EX DE,HL
    POP HL
OPEN_SLOT_COPY:
    INC HL
    EX DE,HL
    LDI
    LDI
    DEC HL
    DEC HL
    LDI
    LDI
    POP AF
OPEN_SLOT_DONE:
    POP BC
    POP HL
    POP DE
    RET
OPEN_SLOT_NO_FCB:
    POP AF
    POP BC
    POP HL
    POP HL
    POP DE
    RET
OPEN_SLOT_BUFFER:
    POP HL
    LD DE,$0003
    LD A,B
    XOR $08
    SBC HL,DE
    LD [HL],A
    ADD HL,DE
    LD DE,LENGTH_OPTION
    JR OPEN_SLOT_COPY
FREE_SLOT:
    PUSH DE
    PUSH AF
    PUSH HL
    PUSH BC
    LD A,B
    LD B,$02
    LD HL,OPEN_FILES
    LD DE,$0009
FREE_SLOT_NEXT:
    INC HL
    CP [HL]
    JR NZ,FREE_SLOT_SKIP
    DEC HL
    LD [HL],$00
    INC HL
FREE_SLOT_SKIP:
    ADD HL,DE
    DJNZ FREE_SLOT_NEXT
    POP BC
    POP HL
    POP AF
    POP DE
    RET
FIND_DECLARED_FILE:
    CALL NAME_LENGTH
    LD B,C
    LD A,$02
    LD DE,DECLARED_FILES
FIND_DECLARED_NEXT:
    PUSH AF
    CALL COMPARE_WORD_EXACT
    JR Z,FIND_DECLARED_FOUND
    PUSH HL
    LD HL,$000E
    ADD HL,DE
    EX DE,HL
    POP HL
    POP AF
    DEC A
    JR NZ,FIND_DECLARED_NEXT
    OR A
    RET
FIND_DECLARED_FOUND:
    POP AF
    LD HL,$000C
    ADD HL,DE
    SCF
    RET
FIND_OPEN_FILE_ENTRY:
    PUSH DE
    PUSH BC
    LD C,A
    LD B,$02
    LD HL,OPEN_FILES
    LD DE,$000A
FIND_OPEN_FILE_NEXT:
    LD A,[HL]
    OR A
    JR Z,FIND_OPEN_FILE_SKIP
    INC HL
    LD A,[HL]
    DEC HL
    CP C
    JR Z,FIND_OPEN_FILE_FOUND
FIND_OPEN_FILE_SKIP:
    ADD HL,DE
    DJNZ FIND_OPEN_FILE_NEXT
    JP RANGE_ERROR
FIND_OPEN_FILE_FOUND:
    POP BC
    POP DE
    LD A,[HL]
    RET
SET_REPLACED_NAME:
    PUSH BC
    CALL FIND_OPEN_FILE_ENTRY
    LD BC,$0008
    ADD HL,BC
    POP BC
    LD [HL],C
    INC HL
    LD [HL],B
    RET
NAME_LENGTH:
    PUSH HL
    LD C,$00
    LD A,$03
NAME_LENGTH_NEXT:
    INC C
    CP [HL]
    INC HL
    JR NZ,NAME_LENGTH_NEXT
    POP HL
    RET
MEASURE_PROGRAM:
    PUSH DE
    LD HL,[OUTPUT_HOOK]
    PUSH HL
    LD HL,COUNT_LISTED_BYTE
    LD [OUTPUT_HOOK],HL
    LD HL,$0000
    LD [ADDRESS_OPTION],HL
    LD [LENGTH_OPTION],HL
    CALL LIST_PROGRAM
    POP HL
    LD [OUTPUT_HOOK],HL
    POP DE
    RET
COUNT_LISTED_BYTE:
    LD HL,[ADDRESS_OPTION]
    LD BC,$0001
    OR A
    ADC HL,BC
    LD [ADDRESS_OPTION],HL
    RET NC
    LD HL,[LENGTH_OPTION]
    INC HL
    LD [LENGTH_OPTION],HL
    RET
BASICPGM_NAME:
    .byte "BASICPGM", $02, $03
DO_INIT:
    CALL PARSE_FILE_NAME
    RET NC
    CALL PARSE_DEVICE_OPTIONS
    RET NC
    LD HL,FILE_ENTRY
    LD DE,BASICPGM_NAME
    LD A,[DRIVE]
    CALL _QUERY_FILE
    SCF
    RET Z
    LD HL,FILE_NAME
    CALL NAME_LENGTH
    LD B,$00
    DEC BC
    DEC BC
    ADD HL,BC
    LD [HL],A
    LD HL,FILE_NAME
    LD DE,$00FF
    LD C,$01
    LD A,[DRIVE]
    CALL _INIT_TAPE_DIR
    LD A,[DRIVE]
    LD HL,BOOT_FILE_NAME
    LD B,$02
    CALL _OPEN_FILE
    JP NZ,DOS_ERROR
    LD HL,BOOT_FILE_CODE
    LD BC,$0003
    PUSH AF
    CALL _WRITE_FILE
    JP NZ,DOS_ERROR
    POP AF
    CALL _CLOSE_FILE
    JP NZ,DOS_ERROR
    SCF
    RET Z
    JP DOS_ERROR
SET_DATE_DEFAULT:
    LD BC,$1310
    LD D,$57
    JP _SET_DATE
BOOT_FILE_CODE:
    .byte $C3, $E7, $FC
BOOT_FILE_NAME:
    .byte "BOOT", $03
HGR2_MODE:
    LD A,$03
    LD [GRAPHICS_MODE],A
    LD [OUTPUT_OFF],A
    LD A,$80
    LD [INVERSE_MASK],A
    PUSH IY
    PUSH IX
    LD B,$01
    LD C,$80
    CALL WRITE_REGISTER
    CALL INIT_HGR_SCREEN
    CALL INIT_HGR_SCREEN
    LD B,$01
    LD C,$C0
    CALL WRITE_REGISTER
    POP IX
    POP IY
    RET
HGR_TABLES:
    .byte $00, $80, $1F, $01, $00, $38, $02, $00, $18, $03, $00, $20, $04, $00, $00, $FF
HGR_REGISTERS:
    .byte $00, $02, $07, $01, $FF
INIT_HGR_SCREEN:
    LD HL,LAST_POINT
    LD [HL],$00
    INC HL
    LD [HL],$00
    LD HL,HGR_TABLES
    CALL INIT_TABLES
    LD HL,HGR_REGISTERS
    CALL WRITE_REGISTERS
    LD HL,$2000
    LD DE,$1800
    LD A,$00
    CALL FILL_VRAM
    LD HL,$0000
    LD DE,$1800
    LD A,$11
    CALL FILL_VRAM
    LD HL,HGR_COLOR
    LD [HL],$01
    CALL FILL_NAME_TABLE
    RET
HGR_MODE:
    LD A,$02
    LD [GRAPHICS_MODE],A
    XOR A
    LD [OUTPUT_OFF],A
    LD A,$80
    LD [INVERSE_MASK],A
    LD HL,CURSOR_CHARACTER
    OR [HL]
    LD [HL],A
    LD A,$80
    LD HL,BLANK_CHARACTER
    OR [HL]
    LD [HL],A
    PUSH IX
    PUSH IY
    LD B,$01
    LD C,$80
    CALL WRITE_REGISTER
    CALL INIT_HGR_SCREEN
    CALL INIT_HGR_SCREEN
    LD HL,$1A80
    LD DE,$0080
    LD A,$A0
    CALL FILL_VRAM
    LD HL,$3500
    LD DE,$0300
    LD A,$FF
    CALL FILL_VRAM
    LD HL,$0020
    LD BC,$0060
    LD DE,$3500
    CALL PUT_ASCII
    LD HL,$1500
    LD DE,$0300
    LD A,$F0
    CALL FILL_VRAM
    LD BC,$1E03
    LD DE,$0114
    LD HL,$1800
    LD A,$30
    EX AF,AF'
    LD A,$00
    CALL SET_WINDOW
    LD B,$01
    LD C,$C0
    CALL WRITE_REGISTER
    POP IY
    POP IX
    RET
PLOT_POINT_SWAPPED:
    LD A,[GRAPHICS_MODE]
    AND $02
    RET Z
    LD A,C
    LD C,B
    LD B,A
PLOT_POINT:
    PUSH IY
    PUSH IX
    PUSH BC
    PUSH DE
    CALL PIXEL_CELL_ADDRESS
    PUSH DE
    LD HL,$2000
    ADD HL,DE
    EX DE,HL
    LD [CELL_ADDRESS],DE
    LD HL,CELL_PATTERN
    LD BC,$0008
    CALL READ_VRAM
    POP DE
    LD HL,$0000
    ADD HL,DE
    EX DE,HL
    LD HL,CELL_COLORS
    LD BC,$0008
    CALL READ_VRAM
    POP DE
    POP BC
    LD D,B
    LD E,C
    EXX
    PUSH BC
    PUSH DE
    PUSH HL
    EXX
    PUSH DE
    EXX
    POP DE
    EXX
    CALL SET_PIXEL
    LD BC,[CELL_ADDRESS]
    CALL WRITE_PIXEL_CELL
    EXX
    POP HL
    POP DE
    POP BC
    EXX
    POP IX
    POP IY
    RET
DRAW_LINE_SWAPPED:
    LD A,C
    LD C,B
    LD B,A
    LD A,E
    LD E,D
    LD D,A
DRAW_LINE:
    XOR A
    LD A,B
    CP D
    JR NZ,DRAW_LINE_SLOPED
    XOR A
    LD A,C
    CP E
    JR NZ,DRAW_LINE_SLOPED
    CALL PLOT_POINT
    RET
DRAW_LINE_SLOPED:
    LD A,[GRAPHICS_MODE]
    AND $02
    RET Z
    PUSH IX
    PUSH IY
    PUSH BC
    PUSH DE
    CALL PIXEL_CELL_ADDRESS
    PUSH DE
    LD HL,$2000
    ADD HL,DE
    EX DE,HL
    LD [CELL_ADDRESS],DE
    LD HL,CELL_PATTERN
    LD BC,$0008
    CALL READ_VRAM
    POP DE
    LD HL,$0000
    ADD HL,DE
    EX DE,HL
    LD HL,CELL_COLORS
    LD BC,$0008
    CALL READ_VRAM
    POP DE
    POP BC
    RES 0,L
    RES 1,L
    RES 2,L
    LD A,D
    SUB B
    JR NC,DRAW_LINE_DX
    NEG
    SET 0,L
DRAW_LINE_DX:
    LD D,A
    LD A,E
    SUB C
    JR NC,DRAW_LINE_DY
    NEG
    SET 1,L
DRAW_LINE_DY:
    LD E,A
    SUB D
    JR C,DRAW_LINE_GO
    LD A,D
    LD D,E
    LD E,A
    SET 2,L
DRAW_LINE_GO:
    CALL DRAW_LINE_STEPS
    POP IY
    POP IX
    RET
DRAW_LINE_TO:
    LD D,C
    LD E,B
    LD HL,LAST_POINT
    LD B,[HL]
    INC HL
    LD C,[HL]
    LD [HL],E
    DEC HL
    LD [HL],D
    CALL DRAW_LINE
    RET
DRAW_LINE_STEPS:
    EXX
    PUSH BC
    PUSH DE
    PUSH HL
    EXX
    PUSH HL
    PUSH BC
    EXX
    POP BC
    POP HL
    EXX
    LD HL,$0000
    LD A,D
    SRA A
    NEG
    LD C,A
    LD B,$FF
DRAW_LINE_STEP:
    CALL PLOT_OCTANT_POINT
    INC H
    PUSH HL
    LD L,E
    LD H,$00
    OR A
    ADC HL,BC
    JP M,DRAW_LINE_SAME_ROW
    LD C,D
    LD B,$00
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    POP HL
    INC L
    JP DRAW_LINE_NEXT
DRAW_LINE_SAME_ROW:
    LD B,H
    LD C,L
    POP HL
DRAW_LINE_NEXT:
    LD A,D
    DEC A
    CP H
    JP NC,DRAW_LINE_STEP
    LD BC,[CELL_ADDRESS]
    CALL WRITE_PIXEL_CELL
    EXX
    POP HL
    POP DE
    POP BC
    EXX
    RET
PLOT_OCTANT_POINT:
    PUSH HL
    EXX
    POP DE
    BIT 2,L
    JP Z,PLOT_OCTANT_Y
    LD A,D
    LD D,E
    LD E,A
PLOT_OCTANT_Y:
    BIT 1,L
    JP Z,PLOT_OCTANT_X
    LD A,E
    NEG
    LD E,A
PLOT_OCTANT_X:
    BIT 0,L
    JP Z,PLOT_OCTANT_ADD
    LD A,D
    NEG
    LD D,A
PLOT_OCTANT_ADD:
    LD A,E
    ADD A,C
    LD E,A
    LD A,D
    ADD A,B
    LD D,A
    EXX
    CALL SET_PIXEL
    RET
SET_PIXEL:
    PUSH BC
    PUSH DE
    PUSH HL
    EXX
    PUSH DE
    EXX
    POP BC
    PUSH BC
    LD A,[GRAPHICS_MODE]
    CP $03
    JR Z,SET_PIXEL_VISIBLE
    LD A,C
    CP $9F
    JR C,SET_PIXEL_VISIBLE
    POP BC
    JP SET_PIXEL_DONE
SET_PIXEL_VISIBLE:
    LD HL,LAST_POINT
    LD [HL],B
    INC HL
    LD [HL],C
    CALL PIXEL_CELL_ADDRESS
    LD HL,$2000
    ADD HL,DE
    LD BC,[CELL_ADDRESS]
    LD A,C
    CP L
    JP NZ,SET_PIXEL_NEW_CELL
    LD A,B
    CP H
    JP NZ,SET_PIXEL_NEW_CELL
SET_PIXEL_CELL:
    POP BC
    LD A,C
    AND $07
    LD E,A
    LD D,$00
    LD HL,CELL_PATTERN
    ADD HL,DE
    LD C,[HL]
    LD A,B
    AND $07
    LD B,A
    INC B
    XOR A
    SCF
SET_PIXEL_MASK:
    RRA
    DJNZ SET_PIXEL_MASK
    LD B,A
    LD A,[HGR_COLOR]
    BIT 7,A
    LD A,B
    JP Z,SET_PIXEL_COLOR
    CPL
    AND C
    LD [HL],A
    JP SET_PIXEL_DONE
SET_PIXEL_COLOR:
    OR C
    LD [HL],A
    LD HL,CELL_COLORS
    ADD HL,DE
    LD A,$0F
    AND [HL]
    LD B,A
    LD A,[HGR_COLOR]
    RLCA
    RLCA
    RLCA
    RLCA
    OR B
    LD [HL],A
SET_PIXEL_DONE:
    POP HL
    POP DE
    POP BC
    RET
SET_PIXEL_NEW_CELL:
    PUSH DE
    PUSH HL
    LD [CELL_ADDRESS],HL
    CALL WRITE_PIXEL_CELL
    POP HL
    EX DE,HL
    LD HL,CELL_PATTERN
    LD BC,$0008
    CALL READ_VRAM
    POP DE
    LD HL,$0000
    ADD HL,DE
    EX DE,HL
    LD HL,CELL_COLORS
    LD BC,$0008
    CALL READ_VRAM
    JP SET_PIXEL_CELL
PIXEL_CELL_ADDRESS:
    LD E,C
    LD D,$00
    CALL PX_TO_PTRN_POS
    LD C,E
    LD E,B
    LD D,$00
    CALL PX_TO_PTRN_POS
    LD D,C
    CALL CALC_OFFSET
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    RET
WRITE_PIXEL_CELL:
    LD HL,CELL_PATTERN
    LD D,B
    LD E,C
    PUSH DE
    LD BC,$0008
    CALL WRITE_VRAM
    POP DE
    LD HL,$E000
    ADD HL,DE
    EX DE,HL
    LD HL,CELL_COLORS
    LD BC,$0008
    CALL WRITE_VRAM
    RET
CELL_PATTERN:
    .res 8,$FF
CELL_COLORS:
    .res 8,$FF
CELL_ADDRESS:
    .byte $FF, $FF
SET_INVERSE:
    LD A,$80
    LD [INVERSE_MASK],A
    XOR A
    LD [FLASH_MASK],A
    RET
SET_NORMAL:
    LD A,[GRAPHICS_MODE]
    OR A
    RET NZ
    LD [INVERSE_MASK],A
    LD [FLASH_MASK],A
    RET
SET_FLASH:
    LD A,$80
    LD [FLASH_MASK],A
    LD A,[GRAPHICS_MODE]
    OR A
    RET NZ
    LD [INVERSE_MASK],A
    RET
CURSOR_COLUMN:
    PUSH DE
    CALL GET_WINDOW_CURSOR
    LD A,D
    POP DE
    RET
CURSOR_ROW:
    PUSH DE
    CALL GET_WINDOW_CURSOR
    LD A,E
    POP DE
    RET
HTAB_CURSOR:
    PUSH HL
    PUSH DE
    CALL GET_CURSOR_POSITION
    LD A,C
    AND $1F
    LD D,A
    LD A,C
    RLCA
    RLCA
    RLCA
    AND $07
    ADD A,E
    LD E,A
    CALL CLAMP_TO_WINDOW
    LD A,$1C
    CALL CONSOLE_CHARACTER
    POP DE
    POP HL
    RET
VTAB_CURSOR:
    PUSH HL
    PUSH DE
    CALL GET_CURSOR_POSITION
    DEC C
    LD E,C
    CALL CLAMP_TO_WINDOW
    LD A,$1C
    CALL CONSOLE_CHARACTER
    POP DE
    POP HL
    RET
CLAMP_TO_WINDOW:
    LD A,[WINDOW_LEFT]
    CP D
    JR Z,CLAMP_ROW
    JR C,CLAMP_RIGHT
    LD D,A
    JP CLAMP_ROW
CLAMP_RIGHT:
    LD A,[WINDOW_RIGHT]
    CP D
    JR NC,CLAMP_ROW
    LD D,A
CLAMP_ROW:
    LD A,[WINDOW_TOP]
    CP E
    RET Z
    JR C,CLAMP_BOTTOM
    LD E,A
    RET
CLAMP_BOTTOM:
    LD A,[WINDOW_BOTTOM]
    CP E
    RET NC
    LD E,A
    RET
FILL_NAME_TABLE:
    LD B,$03
    LD HL,$1800
    XOR A
FILL_NAME_THIRD:
    PUSH BC
FILL_NAME_NEXT:
    PUSH AF
    PUSH HL
    LD DE,$0001
    CALL FILL_VRAM
    POP HL
    POP AF
    INC HL
    INC A
    JR NZ,FILL_NAME_NEXT
    POP BC
    DJNZ FILL_NAME_THIRD
    RET
XDRAW_AT_LAST:
    LD A,[GRAPHICS_MODE]
    AND $02
    RET Z
    LD HL,HGR_COLOR
    SET 7,[HL]
    CALL DRAW_AT_LAST
    LD HL,HGR_COLOR
    RES 7,[HL]
    RET
DRAW_AT_LAST:
    LD A,[GRAPHICS_MODE]
    AND $02
    RET Z
    LD HL,LAST_POINT
    LD D,[HL]
    INC HL
    LD E,[HL]
    CALL DRAW_SHAPE
    RET
SET_SCALE:
    LD A,C
    OR A
    JP NZ,SET_SCALE_STORE
    LD A,$FF
SET_SCALE_STORE:
    LD [SHAPE_SCALE],A
    RET
SET_ROTATION:
    LD B,C
    PUSH IX
    PUSH IY
    LD A,$3F
    AND B
    LD B,A
    SRA A
    SRA A
    SRA A
    LD C,A

    ; The original reads SET_SCALE's first code byte ($79), not SHAPE_SCALE, so this is never the scale.
    LD A,[SET_SCALE]
    DEC A
    JP NZ,ROTATION_2
    LD A,$F0
    JP ROTATION_MASKED
ROTATION_2:
    DEC A
    JP NZ,ROTATION_3
    LD A,$F8
    JP ROTATION_MASKED
ROTATION_3:
    DEC A
    JP NZ,ROTATION_4
    LD A,$FC
    JP ROTATION_MASKED
ROTATION_4:
    DEC A
    JP NZ,ROTATION_FULL
    LD A,$FE
    JP ROTATION_MASKED
ROTATION_FULL:
    LD A,$FF
ROTATION_MASKED:
    AND B
    AND $07
    BIT 0,C
    JP Z,ROTATION_STEPS
    LD B,A
    LD A,$08
    SUB B
ROTATION_STEPS:
    LD B,A
    LD IX,SHAPE_STEPS
    LD A,C
    CALL SET_SHAPE_STEP
    LD A,$02
    ADD A,C
    AND $07
    CALL SET_SHAPE_STEP
    LD A,$04
    ADD A,C
    AND $07
    CALL SET_SHAPE_STEP
    LD A,$06
    ADD A,C
    AND $07
    CALL SET_SHAPE_STEP
    POP IY
    POP IX
    RET
SET_SHAPE_STEP:
    LD HL,SHAPE_STEP_HANDLERS
    ADD A,A
    LD E,A
    LD D,$00
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    JP [HL]
SHAPE_STEP_HANDLERS:
    .word SHAPE_STEP_0
    .word SHAPE_STEP_1
    .word SHAPE_STEP_2
    .word SHAPE_STEP_3
    .word SHAPE_STEP_4
    .word SHAPE_STEP_5
    .word SHAPE_STEP_6
    .word SHAPE_STEP_7
SHAPE_STEP_0:
    LD [IX+$00],B
    LD [IX+$01],$F8
    JP NEXT_SHAPE_STEP
SHAPE_STEP_1:
    LD [IX+$00],$08
    LD A,B
    NEG
    LD [IX+$01],A
    JP NEXT_SHAPE_STEP
SHAPE_STEP_2:
    LD [IX+$00],$08
    LD [IX+$01],B
    JP NEXT_SHAPE_STEP
SHAPE_STEP_3:
    LD [IX+$00],B
    LD [IX+$01],$08
    JP NEXT_SHAPE_STEP
SHAPE_STEP_4:
    LD A,B
    NEG
    LD [IX+$00],A
    LD [IX+$01],$08
    JP NEXT_SHAPE_STEP
SHAPE_STEP_5:
    LD [IX+$00],$F8
    LD [IX+$01],B
    JP NEXT_SHAPE_STEP
SHAPE_STEP_6:
    LD [IX+$00],$F8
    LD A,B
    NEG
    LD [IX+$01],A
    JP NEXT_SHAPE_STEP
SHAPE_STEP_7:
    LD A,B
    NEG
    LD [IX+$00],A
    LD [IX+$01],$F8
NEXT_SHAPE_STEP:
    INC IX
    INC IX
    RET
DEFAULT_SHAPE_TABLE:
    .byte $01, $00, $04, $00, $36, $3F, $24, $24, $2D, $2D, $36, $36, $3F, $00
DRAW_SHAPE_SWAPPED:
    LD A,[GRAPHICS_MODE]
    AND $02
    RET Z
    LD A,C
    LD C,E
    LD E,B
    LD D,A
DRAW_SHAPE:
    PUSH IX
    PUSH IY
    PUSH BC
    PUSH DE
    CALL PIXEL_CELL_ADDRESS
    PUSH DE
    LD HL,$2000
    ADD HL,DE
    EX DE,HL
    LD [CELL_ADDRESS],DE
    LD HL,CELL_PATTERN
    LD BC,$0008
    CALL READ_VRAM
    POP DE
    LD HL,$0000
    ADD HL,DE
    EX DE,HL
    LD HL,CELL_COLORS
    LD BC,$0008
    CALL READ_VRAM
    POP DE
    POP BC
    PUSH DE
    LD HL,[SHAPE_TABLE]
    LD A,C
    ADD A,A
    LD C,A
    LD B,$00
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,[SHAPE_TABLE]
    ADD HL,DE
    POP DE
    EXX
    PUSH BC
    PUSH DE
    PUSH HL
    EXX
    PUSH DE
    EXX
    POP DE
    EXX
    LD A,[HL]
DRAW_SHAPE_BYTE:
    CP $00
    JP Z,DRAW_SHAPE_DONE
    LD B,A
    CALL SPLIT_VECTOR
    PUSH DE
    EXX
    POP BC
    EXX
    CALL DRAW_VECTOR
    LD A,B
    CP $00
    JP Z,DRAW_SHAPE_NEXT
    CALL SPLIT_VECTOR
    PUSH DE
    EXX
    POP BC
    EXX
    CALL DRAW_VECTOR
    LD A,B
    CP $00
    JP Z,DRAW_SHAPE_NEXT
    CALL SPLIT_VECTOR
    PUSH DE
    EXX
    POP BC
    EXX
    CALL DRAW_VECTOR
DRAW_SHAPE_NEXT:
    INC HL
    LD A,[HL]
    JP DRAW_SHAPE_BYTE
DRAW_SHAPE_DONE:
    LD BC,[CELL_ADDRESS]
    CALL WRITE_PIXEL_CELL
    EXX
    POP HL
    POP DE
    POP BC
    EXX
    POP IY
    POP IX
    RET
SPLIT_VECTOR:
    AND $03
    LD D,A
    SRL B
    SRL B
    LD A,B
    AND $01
    LD E,A
    SRL B
    RET
DRAW_VECTOR:
    PUSH BC
    EXX
    LD HL,SHAPE_STEPS
    LD A,B
    SLA A
    ADD A,L
    LD L,A
    JP NC,DRAW_VECTOR_STEP
    INC H
DRAW_VECTOR_STEP:
    LD A,[HL]
    INC HL
    LD L,[HL]
    LD H,A
    LD A,C
    SET 1,A
    LD BC,$0000
    EXX
    PUSH AF
    LD A,[SHAPE_SCALE]
    LD B,A
    POP AF
DRAW_VECTOR_LOOP:
    CP $03
    JP NZ,DRAW_VECTOR_MOVE
    PUSH AF
    CALL SET_PIXEL
    POP AF
    RES 1,A
DRAW_VECTOR_MOVE:
    EX AF,AF'
    EXX
    LD A,B
    ADD A,H
    LD B,A
    BIT 7,B
    JP Z,DRAW_VECTOR_X
    NEG
DRAW_VECTOR_X:
    CP $08
    JP C,DRAW_VECTOR_X_DONE
    AND $07
    BIT 7,B
    JP NZ,DRAW_VECTOR_LEFT
    INC D
    JP DRAW_VECTOR_X_CELL
DRAW_VECTOR_LEFT:
    DEC D
DRAW_VECTOR_X_CELL:
    EX AF,AF'
    SET 1,A
    EX AF,AF'
DRAW_VECTOR_X_DONE:
    BIT 7,B
    JP Z,DRAW_VECTOR_Y
    NEG
DRAW_VECTOR_Y:
    LD B,A
    LD A,C
    ADD A,L
    LD C,A
    BIT 7,C
    JP Z,DRAW_VECTOR_Y_ABS
    NEG
DRAW_VECTOR_Y_ABS:
    CP $08
    JP C,DRAW_VECTOR_Y_DONE
    AND $07
    BIT 7,C
    JP NZ,DRAW_VECTOR_UP
    INC E
    JP DRAW_VECTOR_Y_CELL
DRAW_VECTOR_UP:
    DEC E
DRAW_VECTOR_Y_CELL:
    EX AF,AF'
    SET 1,A
    EX AF,AF'
DRAW_VECTOR_Y_DONE:
    BIT 7,C
    JP Z,DRAW_VECTOR_STORE
    NEG
DRAW_VECTOR_STORE:
    LD C,A
    EXX
    EX AF,AF'
    DJNZ DRAW_VECTOR_LOOP
    POP BC
    RET
XDRAW_SHAPE:
    LD A,[GRAPHICS_MODE]
    AND $02
    RET Z
    LD HL,HGR_COLOR
    SET 7,[HL]
    CALL DRAW_SHAPE_SWAPPED
    LD HL,HGR_COLOR
    RES 7,[HL]
    RET
READ_PADDLE:
    PUSH IX
    PUSH IY
    PUSH DE
    PUSH BC
    CALL UPDATE_PADDLES
    LD A,$83
    LD IX,CONTROLLER_DATA
    PUSH IX
    CALL POLLER
    LD IX,CONTROLLER_DATA
    LD A,$83
    CALL POLLER
    POP IX
    POP BC
    LD B,$00
    LD HL,PADDLE_HANDLERS
    ADD HL,BC
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
PDL_6:
    LD A,[IX+$01]
PDL_BUTTON:
    OR A
    JR Z,READ_PADDLE_DONE
    LD A,$01
    JP READ_PADDLE_DONE
PDL_7:
    LD A,[IX+$06]
    JP PDL_BUTTON
PDL_8:
    LD A,[IX+$02]
    JP PDL_BUTTON
PDL_9:
    LD A,[IX+$07]
    JP PDL_BUTTON
PDL_10:
    LD A,[IX+$03]
PDL_KEYPAD:
    ADD A,$30
    CP $3A
    JR C,READ_PADDLE_DONE
    JR Z,PDL_KEYPAD_STAR
    CP $3B
    JR NZ,PDL_KEYPAD_NONE
    LD A,$23
    JP READ_PADDLE_DONE
PDL_KEYPAD_STAR:
    LD A,$2A
    JP READ_PADDLE_DONE
PDL_KEYPAD_NONE:
    XOR A
    JP READ_PADDLE_DONE
PDL_11:
    LD A,[IX+$08]
    JP PDL_KEYPAD
PDL_12:
    LD A,[IX+$03]
    JP READ_PADDLE_DONE
PDL_13:
    LD A,[IX+$08]
    JP READ_PADDLE_DONE
PDL_4:
    LD A,[IX+$00]
    JR READ_PADDLE_DONE
PDL_5:
    LD A,[IX+$05]
    JR READ_PADDLE_DONE
PDL_14:
    LD A,[IX+$04]
    JR READ_PADDLE_DONE
PDL_15:
    LD A,[IX+$09]
    JR READ_PADDLE_DONE
PDL_0:
    LD A,[PADDLE_VALUES]
READ_PADDLE_DONE:
    POP DE
    POP IY
    POP IX
    RET
PDL_2:
    LD A,[PADDLE_VALUES + 1]
    JR READ_PADDLE_DONE
PDL_1:
    LD A,[PADDLE_VALUES + 2]
    JR READ_PADDLE_DONE
PDL_3:
    LD A,[PADDLE_VALUES + 3]
    JR READ_PADDLE_DONE
PADDLE_HANDLERS:
    .word PDL_0
    .word PDL_1
    .word PDL_2
    .word PDL_3
    .word PDL_4
    .word PDL_5
    .word PDL_6
    .word PDL_7
    .word PDL_8
    .word PDL_9
    .word PDL_10
    .word PDL_11
    .word PDL_12
    .word PDL_13
    .word PDL_14
    .word PDL_15
PADDLE_VALUES:
    .byte $80
    .byte $80
    .byte $80
    .byte $80
UPDATE_PADDLES:
    PUSH IX
    PUSH IY
    LD IX,CONTROLLER_DATA
    PUSH IX
    LD A,$03
    CALL POLLER
    LD IX,CONTROLLER_DATA
    LD A,$03
    CALL POLLER
    POP IX
    LD A,[IX+$00]
    LD HL,FIRST_STICK_HANDLERS
DISPATCH_DIRECTION:
    PUSH BC
    LD B,$00
    LD C,A
    ADD HL,BC
    ADD HL,BC
    POP BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
UPDATE_SECOND_STICK:
    LD A,[IX+$05]
    LD HL,SECOND_STICK_HANDLERS
    JP DISPATCH_DIRECTION
UPDATE_PADDLES_DONE:
    POP IY
    POP IX
    RET
STICK1_1:
    LD HL,PADDLE_VALUES
    CALL PADDLE_DOWN
    JP UPDATE_SECOND_STICK
STICK1_4:
    LD HL,PADDLE_VALUES
    CALL PADDLE_UP
    JP UPDATE_SECOND_STICK
STICK1_2:
    LD HL,PADDLE_VALUES + 1
    CALL PADDLE_UP
    JP UPDATE_SECOND_STICK
STICK1_8:
    LD HL,PADDLE_VALUES + 1
    CALL PADDLE_DOWN
    JP UPDATE_SECOND_STICK
STICK1_3:
    LD HL,PADDLE_VALUES
    CALL PADDLE_DOWN
    INC HL
    CALL PADDLE_UP
    JP UPDATE_SECOND_STICK
STICK1_9:
    LD HL,PADDLE_VALUES
    CALL PADDLE_DOWN
    INC HL
    CALL PADDLE_DOWN
    JP UPDATE_SECOND_STICK
STICK1_6:
    LD HL,PADDLE_VALUES
    CALL PADDLE_UP
    INC HL
    CALL PADDLE_UP
    JP UPDATE_SECOND_STICK
STICK1_12:
    LD HL,PADDLE_VALUES
    CALL PADDLE_UP
    INC HL
    CALL PADDLE_DOWN
    JP UPDATE_SECOND_STICK
STICK2_1:
    LD HL,PADDLE_VALUES + 2
    CALL PADDLE_DOWN
    JP UPDATE_PADDLES_DONE
STICK2_4:
    LD HL,PADDLE_VALUES + 2
    CALL PADDLE_UP
    JP UPDATE_PADDLES_DONE
STICK2_2:
    LD HL,PADDLE_VALUES + 3
    CALL PADDLE_UP
    JP UPDATE_PADDLES_DONE
STICK2_8:
    LD HL,PADDLE_VALUES + 3
    CALL PADDLE_DOWN
    JP UPDATE_PADDLES_DONE
STICK2_3:
    LD HL,PADDLE_VALUES + 2
    CALL PADDLE_DOWN
    INC HL
    CALL PADDLE_UP
    JP UPDATE_PADDLES_DONE
STICK2_9:
    LD HL,PADDLE_VALUES + 2
    CALL PADDLE_DOWN
    INC HL
    CALL PADDLE_DOWN
    JP UPDATE_PADDLES_DONE
STICK2_6:
    LD HL,PADDLE_VALUES + 2
    CALL PADDLE_UP
    INC HL
    CALL PADDLE_UP
    JP UPDATE_PADDLES_DONE
STICK2_12:
    LD HL,PADDLE_VALUES + 2
    CALL PADDLE_UP
    INC HL
    CALL PADDLE_DOWN
    JP UPDATE_PADDLES_DONE
PADDLE_UP:
    LD A,$01
    ADD A,[HL]
    JR NC,PADDLE_UP_STORE
    LD A,$FF
PADDLE_UP_STORE:
    LD [HL],A
    RET
PADDLE_DOWN:
    LD A,[HL]
    SUB $01
    JR NC,PADDLE_DOWN_STORE
    XOR A
PADDLE_DOWN_STORE:
    LD [HL],A
    RET
FIRST_STICK_HANDLERS:
    .word UPDATE_SECOND_STICK
    .word STICK1_1
    .word STICK1_2
    .word STICK1_3
    .word STICK1_4
    .word UPDATE_SECOND_STICK
    .word STICK1_6
    .word UPDATE_SECOND_STICK
    .word STICK1_8
    .word STICK1_9
    .word UPDATE_SECOND_STICK
    .word UPDATE_SECOND_STICK
    .word STICK1_12
SECOND_STICK_HANDLERS:
    .word UPDATE_PADDLES_DONE
    .word STICK2_1
    .word STICK2_2
    .word STICK2_3
    .word STICK2_4
    .word UPDATE_PADDLES_DONE
    .word STICK2_6
    .word UPDATE_PADDLES_DONE
    .word STICK2_8
    .word STICK2_9
    .word UPDATE_PADDLES_DONE
    .word UPDATE_PADDLES_DONE
    .word STICK2_12
;; The end of the program, where LOMEM starts. The rest of the 28 blocks read from tape is $FF.
PROGRAM_END:
    .res 1521,$FF                    ; the rest of the 28 blocks
