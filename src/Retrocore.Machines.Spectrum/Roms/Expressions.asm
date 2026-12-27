; retrocore: style=strict

;; Expressions: reads them, checks their types, and calculates their values if the program runs.

;; Reads an expression, from <TextPointer>.
;;
;; Each operator waits on the machine's stack, with its priority, until one of the same or a lower priority follows;
;; then the calculator runs it. An operator is a <CalcOp> with <NUMERIC_OPERANDS> and <NUMERIC_RESULT>.
;; Out: Flags = <IS_NUMBER> is set for a number; CalculatorStack = the value, if the program runs; A = the character
;; after it
;; Errors: Nonsense in BASIC, and those of the operators and functions
;; Also: SCANNING (SPECROM)
.proc Evaluate
    RST $18
    LD B,0                              ; the lowest priority ends it
    PUSH BC
    ;; Also: S_LOOP_1 (SPECROM)
    NextOperand:
    LD C,A
    LD HL,OperandCharacters
    CALL FindInTable::Start
    LD A,C
    JP NC,LetterOrDigit                 ; it isn't in the table
    LD B,0
    LD C,[HL]
    ADD HL,BC
    JP [HL]
    ;; Goes to the end of a quoted string, and counts it.
    ;; Out: BC = more than before by its characters and the quote; zero = set if another quote follows
    ;; Also: S_QUOTE_S (SPECROM)
    CountQuoted:
    CALL AdvanceText
    INC BC
    CP Control::ENTER
    JP Z,GetNumber::Nonsense
    CP '"'
    JR NZ,CountQuoted
    CALL AdvanceText
    CP '"'
    RET
    ;; Takes two numbers in brackets, for SCREEN$, ATTR and POINT.
    ;; Out: zero = clear if the program runs
    ;; Errors: Nonsense in BASIC
    ;; Also: S_2_COORD (SPECROM)
    TakePlace:
    RST $20
    CP '('
    JR NZ,Error
    CALL NextTwoNumbers
    RST $18
    CP ')'
    ;; Also: S_RPORT_C (SPECROM)
    Error:
    JP NZ,GetNumber::Nonsense
.endproc

;; Tests whether the program runs, or its syntax is being checked.
;; Out: zero = clear if it runs
;; Keeps: A, BC, DE, HL
;; Also: SYNTAX_Z (SPECROM)
.proc IsRunning
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET
.endproc

;; Finds what character is at a place on the screen, for SCREEN$. Graphic characters aren't found.
;; Out: CalculatorStack = the character, or an empty string
;; Errors: Integer out of range
;; Also: SSCRN_S_S (SPECROM)
.proc GetScreenCharacter
    CALL GetCoordinates
    LD HL,[FontBase]
    LD DE,$0100                         ; HL = the space's shape
    ADD HL,DE
    LD A,C
    RRCA
    RRCA
    RRCA
    AND %11100000
    XOR B
    LD E,A
    LD A,C
    AND %00011000
    XOR >Screen                         ; DE = the place's top row
    LD D,A
    LD B,96                             ; characters
    ;; Also: S_SCRN_LP (SPECROM)
    NextCharacter:
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,[DE]
    XOR [HL]
    JR Z,SameRow
    INC A                               ; a first row that is the inverse
    JR NZ,Different
    DEC A                               ; C = $FF then
    ;; Also: S_SC_MTCH (SPECROM)
    SameRow:
    LD C,A
    LD B,7
    ;; Also: SSC_ROWS (SPECROM)
    NextRow:
    INC D
    INC HL
    LD A,[DE]
    XOR [HL]
    XOR C
    JR NZ,Different
    DJNZ NextRow
    POP BC
    POP BC
    POP BC
    LD A,$80                            ; the code after the last
    SUB B
    LD BC,1
    RST $30
    LD [DE],A
    JR Push
    ;; Also: S_SC_NTMT (SPECROM)
    Different:
    POP HL
    LD DE,8
    ADD HL,DE
    POP DE
    POP BC
    DJNZ NextCharacter
    LD C,B                              ; an empty string
    ;; Also: S_SCR_STO (SPECROM)
    Push:
    JP PushPart::PushString
.endproc

;; Gets the colors at a place on the screen, for ATTR.
;; Out: CalculatorStack = the byte
;; Errors: Integer out of range
;; Also: S_ATTR_S (SPECROM)
.proc GetScreenColors
    CALL GetCoordinates
    LD A,C
    RRCA
    RRCA
    RRCA
    LD C,A
    AND %11100000
    XOR B
    LD L,A
    LD A,C
    AND 3
    XOR >Colors
    LD H,A
    LD A,[HL]
    JP PushDigit::PushA
.endproc

;; What an operand can start with, besides letters, digits and most functions, and the distances to the routines.
OperandCharacters:
    .byte '"', Quoted - *
    .byte '(', Bracket - *
    .byte '.', LetterOrDigit::Digits - *
    .byte '+', Plus - *
    .byte Token::FN, Function - *
    .byte Token::RND, Random - *
    .byte Token::PI, Pi - *
    .byte Token::INKEY_STRING, Inkey - *
    .byte Token::BIN, LetterOrDigit::Digits - *
    .byte Token::SCREEN_STRING, ScreenCharacter - *
    .byte Token::ATTR, ScreenColors - *
    .byte Token::POINT, Point - *
    .byte 0

;; A `+` before an operand does nothing.
;; Also: S_U_PLUS (SPECROM)
.proc Plus
    RST $20
    JP Evaluate::NextOperand
.endproc

;; A string in quotes. Two quotes in it stand for one.
;; Also: S_QUOTE (SPECROM)
.proc Quoted
    RST $18
    INC HL
    PUSH HL
    LD BC,0
    CALL Evaluate::CountQuoted
    JR NZ,HaveString                    ; it has no quote inside
    ;; Also: S_Q_AGAIN (SPECROM)
    CountPart:
    CALL Evaluate::CountQuoted
    JR Z,CountPart
    CALL IsRunning
    JR Z,HaveString
    RST $30
    POP HL
    PUSH DE
    ;; Also: S_Q_COPY (SPECROM)
    Copy:
    LD A,[HL]
    INC HL
    LD [DE],A
    INC DE
    CP '"'
    JR NZ,Copy
    LD A,[HL]
    INC HL
    CP '"'                              ; of two, one stays
    JR Z,Copy
    ;; Also: S_Q_PRMS (SPECROM)
    HaveString:
    DEC BC                              ; without the last quote
    POP DE
    ;; Goes on with a string: DE = its text, BC = its length.
    ;; Also: S_STRING (SPECROM)
    Push:
    LD HL,Flags
    RES 6,[HL]
    BIT 7,[HL]
    CALL NZ,PushPart::PushString
    JP AfterOperand
.endproc

;; An expression in brackets.
;; Also: S_BRACKET (SPECROM)
.proc Bracket
    RST $20
    CALL Evaluate
    CP ')'
    JP NZ,GetNumber::Nonsense
    RST $20
    JP AfterOperand
.endproc

;; FN.
;; Also: S_FN (SPECROM)
.proc Function
    JP UserFunction
.endproc

;; RND: the seed goes to (seed+1)*75 mod 65537 less 1, and the value is that over 65536.
;; Also: S_RND (SPECROM)
.proc Random
    CALL IsRunning
    JR Z,Done
    LD BC,[RandomSeed]
    CALL PushDigit::PushBc
    RST $28
    .byte CalcOp::ONE
    .byte CalcOp::ADD
    .byte CalcOp::NUMBER,$37,$16        ; 75
    .byte CalcOp::MULTIPLY
    .byte CalcOp::NUMBER,$80,$41,$00,$00,$80 ; 65537
    .byte CalcOp::MODULUS
    .byte CalcOp::DELETE                ; the quotient
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT
    .byte CalcOp::DUPLICATE
    .byte CalcOp::END
    CALL PopWord
    LD [RandomSeed],BC
    LD A,[HL]
    AND A
    JR Z,Done
    SUB 16                              ; over 65536
    LD [HL],A
    ;; Also: S_RND_END (SPECROM)
    Done:
    JR Pi::Next
.endproc

;; PI: twice pi/2.
;; Also: S_PI (SPECROM)
.proc Pi
    CALL IsRunning
    JR Z,Next
    RST $28
    .byte CalcOp::HALF_PI
    .byte CalcOp::END
    INC [HL]
    ;; Also: S_PI_END (SPECROM)
    Next:
    RST $20
    JP LetterOrDigit::IsNumber
.endproc

;; INKEY$: the key that is down. `INKEY$ #` reads a character from a stream.
;; Also: S_INKEY_S (SPECROM)
.proc Inkey
    LD BC,(FUNCTION_PRIORITY<<8)|NUMERIC_OPERANDS|CalcOp::READ_CHANNEL
    RST $20
    CP '#'
    JP Z,LetterOrDigit::Push
    LD HL,Flags
    RES 6,[HL]
    BIT 7,[HL]
    JR Z,Done
    .if MODEL = MODEL_48K
    CALL ScanKeys
    .else
    JP ReadInkey                        ; it does the same, and on the 128 and +2 looks at the keypad too
    .endif
    LD C,0                              ; an empty string
    JR NZ,Push
    CALL GetKeyCharacter
    JR NC,Push
    DEC D                               ; D = $FF: as in L mode
    LD E,A
    CALL DecodeKey
    ;; Makes a string of the character in A.
    Character:
    PUSH AF
    LD BC,1
    RST $30
    POP AF
    LD [DE],A
    LD C,1
    ;; Also: S_IK_S_STK (SPECROM)
    Push:
    LD B,0
    CALL PushPart::PushString
    ;; Also: S_INK_S_EN (SPECROM)
    Done:
    JP AfterOperand
.endproc

;; SCREEN$. The string goes on the stack twice: once here, and again in <Quoted::Push>.
;; Also: S_SCREEN_S (SPECROM)
.proc ScreenCharacter
    CALL Evaluate::TakePlace
    CALL NZ,GetScreenCharacter
    RST $20
    JP Quoted::Push
.endproc

;; ATTR.
;; Also: S_ATTR (SPECROM)
.proc ScreenColors
    CALL Evaluate::TakePlace
    CALL NZ,GetScreenColors
    RST $20
    JR LetterOrDigit::IsNumber
.endproc

;; POINT.
;; Also: S_POINT (SPECROM)
.proc Point
    CALL Evaluate::TakePlace
    CALL NZ,GetPoint
    RST $20
    JR LetterOrDigit::IsNumber
.endproc

;; An operand that begins otherwise: a variable, a number, or a function's keyword, or `-` or NOT.
;; Also: S_ALPHNUM (SPECROM)
.proc LetterOrDigit
    CALL IsLetterOrDigit
    JR NC,Operator
    CP 'A'
    JR NC,Variable
    ;; A number. When the syntax is checked, its value goes into the line after it.
    ;; Also: S_DECIMAL (SPECROM)
    Digits:
    CALL IsRunning
    JR NZ,Stored
    CALL ReadNumber
    RST $18
    LD BC,NUMBER_SIZE+1
    CALL MakeRoom
    INC HL
    LD [HL],Control::NUMBER
    INC HL
    EX DE,HL
    LD HL,[CalculatorTop]
    LD C,NUMBER_SIZE
    AND A
    SBC HL,BC
    LD [CalculatorTop],HL
    LDIR
    EX DE,HL
    DEC HL
    CALL AdvanceText::FromHl
    JR IsNumber
    ;; Also: S_STK_DEC (SPECROM)
    Stored:
    RST $18
    ;; Also: S_SD_SKIP (SPECROM)
    FindValue:
    INC HL
    LD A,[HL]
    CP Control::NUMBER
    JR NZ,FindValue
    INC HL
    CALL PushNumber
    LD [TextPointer],HL
    ;; Goes on with a number, at the character after it.
    ;; Also: S_NUMERIC (SPECROM)
    IsNumber:
    SET IS_NUMBER,[IY+Flags-ErrorNumber]
    JR Done
    ;; Also: S_LETTER (SPECROM)
    Variable:
    CALL LookUpVariable
    JP C,VariableToAssign::NotFound
    CALL Z,GetElement                   ; a string or an array
    LD A,[Flags]
    CP (1<<RUNNING)|(1<<IS_NUMBER)
    JR C,Done                           ; a string, or it isn't running
    INC HL
    CALL PushNumber
    ;; Also: S_CONT_1 (SPECROM)
    Done:
    JR AfterOperand
    ;; Also: S_NEGATE (SPECROM)
    Operator:
    LD BC,(NEGATE_PRIORITY<<8)|NUMERIC_BOTH|CalcOp::NEGATE
    CP '-'
    JR Z,Push
    LD BC,(FUNCTION_PRIORITY<<8)|CalcOp::VAL_STRING
    CP Token::VAL_STRING
    JR Z,Push
    SUB Token::CODE
    JP C,GetNumber::Nonsense
    LD BC,(NOT_PRIORITY<<8)|NUMERIC_BOTH|CalcOp::NOT
    CP Token::NOT-Token::CODE
    JR Z,Push
    JP NC,GetNumber::Nonsense
    LD B,FUNCTION_PRIORITY
    ADD A,NUMERIC_BOTH|CalcOp::CODE
    LD C,A
    CP NUMERIC_BOTH|CalcOp::SIN
    JR NC,TestResult
    RES 6,C                             ; CODE, VAL and LEN take a string
    ;; Also: S_NO_TO_S (SPECROM)
    TestResult:
    CP NUMERIC_BOTH|CalcOp::STR
    JR C,Push
    RES 7,C                             ; STR$ and CHR$ give one
    ;; Has the operator in BC wait.
    ;; Also: S_PUSH_PO (SPECROM)
    Push:
    PUSH BC
    RST $20
    JP Evaluate::NextOperand
.endproc

;; Goes on after an operand: slices a string, and takes the operator that follows.
;; Also: S_CONT_2 (SPECROM)
.proc AfterOperand
    RST $18
    ;; Also: S_CONT_3 (SPECROM)
    TestSlice:
    CP '('
    JR NZ,TakeOperator
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR NZ,Compare
    CALL SliceString
    RST $20
    JR TestSlice
    ;; Also: S_OPERTR (SPECROM)
    TakeOperator:
    LD B,0
    LD C,A
    LD HL,Operators
    CALL FindInTable::Start
    JR NC,Compare                       ; there is none: priority 0
    LD C,[HL]
    LD HL,Priorities-(NUMERIC_BOTH|CalcOp::SUBTRACT)
    ADD HL,BC
    LD B,[HL]
    ;; Also: S_LOOP (SPECROM)
    Compare:
    POP DE                              ; DE = the operator that waits
    LD A,D
    CP B
    JR C,Wait                           ; it waits on: the new one goes first
    AND A
    JP Z,Restart18                      ; both are 0: the end
    PUSH BC
    LD HL,Flags
    LD A,E
    CP NUMERIC_BOTH|CalcOp::USR
    JR NZ,Run
    BIT 6,[HL]
    JR NZ,Run
    LD E,NUMERIC_RESULT|CalcOp::USR_STRING
    ;; Also: S_STK_LST (SPECROM)
    Run:
    PUSH DE
    CALL IsRunning
    JR Z,CheckType
    LD A,E
    AND $FF-NUMERIC_BOTH
    LD B,A
    RST $28
    .byte CalcOp::DO_B
    .byte CalcOp::END
    JR SetType
    ;; Also: S_SYNTEST (SPECROM)
    CheckType:
    LD A,E                              ; the last operand's type and the operator's
    XOR [IY+Flags-ErrorNumber]
    AND NUMERIC_OPERANDS
    Error:
    JP NZ,GetNumber::Nonsense
    ;; Also: S_RUNTEST (SPECROM)
    SetType:
    POP DE
    LD HL,Flags
    SET 6,[HL]
    BIT 7,E
    JR NZ,Next
    RES 6,[HL]
    ;; Also: S_LOOPEND (SPECROM)
    Next:
    POP BC
    JR Compare
    ;; Also: S_TIGHTER (SPECROM)
    Wait:
    PUSH DE

    ; After a string the operator is the one for strings.
    LD A,C
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR NZ,Push
    AND $FF-NUMERIC_BOTH
    ADD A,CalcOp::STRING_AND-CalcOp::AND
    LD C,A
    CP CalcOp::STRING_AND
    JR NZ,TestJoin
    SET 6,C                             ; its second operand is a number
    JR Push
    ;; Also: S_NOT_AND (SPECROM)
    TestJoin:
    JR C,Error                          ; -, *, /, ^ and OR aren't for strings
    CP CalcOp::JOIN
    JR Z,Push
    SET 7,C                             ; a comparison gives a number
    ;; Also: S_NEXT (SPECROM)
    Push:
    PUSH BC
    RST $20
    JP Evaluate::NextOperand
.endproc

;; The operators as characters, and as <CalcOp> has them.
Operators:
    .byte '+', NUMERIC_BOTH | CalcOp::ADD
    .byte '-', NUMERIC_BOTH | CalcOp::SUBTRACT
    .byte '*', NUMERIC_BOTH | CalcOp::MULTIPLY
    .byte '/', NUMERIC_BOTH | CalcOp::DIVIDE
    .byte '^', NUMERIC_BOTH | CalcOp::POWER
    .byte '=', NUMERIC_BOTH | CalcOp::NUMBER_EQUAL
    .byte '>', NUMERIC_BOTH | CalcOp::NUMBER_GREATER
    .byte '<', NUMERIC_BOTH | CalcOp::NUMBER_LESS
    .byte Token::LESS_EQUAL, NUMERIC_BOTH | CalcOp::NUMBER_LESS_EQUAL
    .byte Token::GREATER_EQUAL, NUMERIC_BOTH | CalcOp::NUMBER_GREATER_EQUAL
    .byte Token::NOT_EQUAL, NUMERIC_BOTH | CalcOp::NUMBER_NOT_EQUAL
    .byte Token::OR, NUMERIC_BOTH | CalcOp::OR
    .byte Token::AND, NUMERIC_BOTH | CalcOp::AND
    .byte 0

;; The operators' priorities, from <CalcOp::SUBTRACT> to <CalcOp::ADD>. An operator with a higher one goes first.
Priorities:
    .byte 6                             ; -
    .byte 8                             ; *
    .byte 8                             ; /
    .byte 10                            ; ^
    .byte 2                             ; OR
    .byte 3                             ; AND
    .byte 5                             ; <=
    .byte 5                             ; >=
    .byte 5                             ; <>
    .byte 5                             ; >
    .byte 5                             ; <
    .byte 5                             ; =
    .byte 6                             ; +

;; FN: a function that DEF FN defines.
;;
;; The arguments' values go into the DEF FN statement, and its expression is read with <FunctionArguments> set, so that
;; <LookUpVariable> finds them there.
;; Errors: FN without DEF, Parameter error, Nonsense in BASIC
;; Also: S_FN_SBRN (SPECROM)
.proc UserFunction
    CALL IsRunning
    JR NZ,Run
    RST $20
    CALL IsLetter
    JP NC,GetNumber::Nonsense
    RST $20
    CP '$'
    PUSH AF                             ; zero = set for a string
    JR NZ,CheckBracket
    RST $20
    ;; Also: SF_BRKT_1 (SPECROM)
    CheckBracket:
    CP '('
    JR NZ,Error
    RST $20
    CP ')'
    JR Z,CheckDone
    ;; Also: SF_ARGMTS (SPECROM)
    CheckArgument:
    CALL Evaluate
    RST $18
    CP ','
    JR NZ,CheckEnd
    RST $20
    JR CheckArgument
    ;; Also: SF_BRKT_2 (SPECROM)
    CheckEnd:
    CP ')'
    ;; Also: SF_RPRT_C (SPECROM)
    Error:
    JP NZ,GetNumber::Nonsense
    ;; Also: SF_FLAG_6 (SPECROM)
    CheckDone:
    RST $20
    LD HL,Flags
    RES 6,[HL]
    POP AF
    JR Z,Next
    SET 6,[HL]
    ;; Also: SF_SYN_EN (SPECROM)
    Next:
    JP AfterOperand
    ;; Also: SF_RUN (SPECROM)
    Run:
    RST $20
    AND $DF                             ; upper case
    LD B,A
    RST $20
    SUB '$'                             ; C = 0 for a string's
    LD C,A
    JR NZ,AtArguments
    RST $20
    ;; Also: SF_ARGMT1 (SPECROM)
    AtArguments:
    RST $20
    PUSH HL                             ; HL = the first argument, or the `)`
    LD HL,[ProgramStart]
    DEC HL
    ;; Also: SF_FND_DF (SPECROM)
    FindDefinition:
    LD DE,Token::DEF_FN                 ; D = 0: any statement
    PUSH BC
    CALL FindKeyword
    POP BC
    JR NC,CompareName
    ;; Also: REPORT_P (SPECROM)
    NoDefinition:
    RST $08
    .byte ErrorCode::FN_WITHOUT_DEF
    ;; Also: SF_CP_DEF (SPECROM)
    CompareName:
    PUSH HL
    CALL NextNonSpace
    AND $DF
    CP B
    JR NZ,NotThisOne
    CALL NextNonSpace
    SUB '$'
    CP C
    JR Z,Found
    ;; Also: SF_NOT_FD (SPECROM)
    NotThisOne:
    POP HL
    DEC HL
    LD DE,2<<8                          ; D = 2, E = 0: to the next statement
    PUSH BC
    CALL FindStatement
    POP BC
    JR FindDefinition
    ;; Also: SF_VALUES (SPECROM)
    Found:
    AND A                               ; zero = set for a string: goes past the `$`
    CALL Z,NextNonSpace
    POP DE                              ; the statement
    POP DE                              ; the arguments
    LD [TextPointer],DE
    CALL NextNonSpace
    PUSH HL
    CP ')'
    JR Z,LastArgument
    ;; Also: SF_ARG_LP (SPECROM)
    NextArgument:
    INC HL
    LD A,[HL]
    CP Control::NUMBER
    LD D,1<<IS_NUMBER
    JR Z,GetArgument
    DEC HL
    CALL NextNonSpace                   ; to the `$`
    INC HL
    LD D,0
    ;; Also: SF_ARG_VL (SPECROM)
    GetArgument:
    INC HL                              ; HL = the value's place
    PUSH HL
    PUSH DE
    CALL Evaluate
    POP AF
    XOR [IY+Flags-ErrorNumber]
    AND 1<<IS_NUMBER
    JR NZ,ParameterError
    POP HL
    EX DE,HL
    LD HL,[CalculatorTop]
    LD BC,NUMBER_SIZE
    SBC HL,BC
    LD [CalculatorTop],HL
    LDIR
    EX DE,HL
    DEC HL
    CALL NextNonSpace
    CP ')'
    JR Z,LastArgument
    PUSH HL
    RST $18
    CP ','
    JR NZ,ParameterError
    RST $20
    POP HL
    CALL NextNonSpace
    JR NextArgument
    ;; Also: SF_R_BR_2 (SPECROM)
    LastArgument:
    PUSH HL
    RST $18
    CP ')'
    JR Z,GetValue
    ;; Also: REPORT_Q (SPECROM)
    ParameterError:
    RST $08
    .byte ErrorCode::PARAMETER_ERROR
    ;; Also: SF_VALUE (SPECROM)
    GetValue:
    POP DE                              ; the DEF FN's `)`
    EX DE,HL
    LD [TextPointer],HL                 ; the DEF FN's `)`
    LD HL,[FunctionArguments]
    EX [SP],HL                          ; the arguments' start, for the old one
    LD [FunctionArguments],HL
    PUSH DE
    RST $20                             ; past the `)` and the `=`
    RST $20
    CALL Evaluate
    POP HL
    LD [TextPointer],HL
    POP HL
    LD [FunctionArguments],HL
    RST $20
    JP AfterOperand
.endproc

;; Goes to the next character that isn't a space or a control character.
;; In: HL = the character before
;; Out: HL = the character's address; A = the character
;; Also: FN_SKPOVR (SPECROM)
.proc NextNonSpace
    INC HL
    LD A,[HL]
    CP '!'
    JR C,NextNonSpace
    RET
.endproc
