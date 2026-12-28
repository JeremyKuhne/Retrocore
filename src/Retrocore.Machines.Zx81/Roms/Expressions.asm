; retrocore: style=strict

;; Expressions: reads them, checks their types, and calculates their values if the program runs.

;; Reads an expression, from <TextPointer>.
;;
;; Each operator waits on the machine's stack, with its priority, until one of the same or a lower priority follows;
;; then the calculator runs it. An operator is a <CalcOp> with <NUMERIC_OPERANDS> and <NUMERIC_RESULT>.
;; Out: Flags = <IS_NUMBER> is set for a number; CalculatorStack = the value, if the program runs; A = the character
;; after it
;; Errors: Nonsense, and those of the operators and functions
;; Also: SCANNING (ZX81ROM)
.proc Evaluate
    RST $18
    LD B,0                              ; the lowest priority ends it
    PUSH BC
    ;; Also: S_RND (ZX81ROM)
    NextOperand:
    CP Token::RND
    JR NZ,TestPi
    CALL IsRunning
    JR Z,RandomDone

    ; RND: the seed goes to (seed+1)*75 mod 65537 less 1, and the value is that over 65536.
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
    JR Z,RandomDone
    SUB 16                              ; over 65536
    LD [HL],A
    ;; Also: S_RND_END (ZX81ROM)
    RandomDone:
    JR AfterWord
    ;; Also: S_PI (ZX81ROM)
    TestPi:
    CP Token::PI
    JR NZ,TestInkey
    CALL IsRunning
    JR Z,AfterWord
    RST $28
    .byte CalcOp::HALF_PI
    .byte CalcOp::END
    INC [HL]                            ; twice pi/2
    ;; Also: S_PI_END (ZX81ROM)
    AfterWord:
    RST $20
    JP IsNumber
    ;; Also: S_INKEY_S (ZX81ROM)
    TestInkey:
    CP Token::INKEY
    JR NZ,TestName
    CALL ReadKeyboard
    LD B,H
    LD C,L
    LD D,C                              ; $FF for no key
    INC D
    CALL NZ,DecodeKey                   ; carry = set for one key
    LD A,D
    ADC A,D                             ; 1 or 0: the string's length
    LD B,D
    LD C,A
    EX DE,HL
    JR PushString
    ;; Also: S_ALPHNUM (ZX81ROM)
    TestName:
    CALL IsLetterOrDigit
    JR C,Name
    CP '.'
    JP Z,Digits
    LD BC,(NEGATE_PRIORITY<<8)|NUMERIC_BOTH|CalcOp::NEGATE
    CP '-'
    JR Z,Push
    CP '('
    JR NZ,TestQuote
    CALL AdvanceText
    CALL Evaluate
    CP ')'
    JR NZ,Error
    CALL AdvanceText
    JR ToSlice
    ;; Also: S_QUOTE (ZX81ROM)
    TestQuote:
    CP '"'
    JR NZ,Function
    CALL AdvanceText
    PUSH HL
    JR TestQuoteEnd
    ;; Also: S_Q_NEXT (ZX81ROM)
    NextQuoted:
    CALL AdvanceText
    ;; Also: S_Q_END_ (ZX81ROM)
    TestQuoteEnd:
    CP '"'
    JR NZ,TestQuotedEnd
    POP DE
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    ;; Goes on with a string: DE = its text, BC = its length.
    ;; Also: S_STRING (ZX81ROM)
    PushString:
    LD HL,Flags
    RES 6,[HL]
    BIT 7,[HL]
    CALL NZ,PushPart::PushString
    RST $20
    ;; Also: S_CONT_1 (ZX81ROM)
    ToSlice:
    JP TestSlice
    ;; Also: S_N_L_ERR (ZX81ROM)
    TestQuotedEnd:
    CP NEWLINE
    JR NZ,NextQuoted
    ;; Also: S_RPRT_C1 (ZX81ROM)
    Error:
    JP GetNumber::Nonsense
    ;; Also: S_FUNCT (ZX81ROM)
    Function:
    SUB Token::CODE
    JR C,Error
    LD BC,(NOT_PRIORITY<<8)|NUMERIC_BOTH|CalcOp::NOT
    CP Token::NOT-Token::CODE
    JR Z,Push
    JR NC,Error
    LD B,FUNCTION_PRIORITY
    ADD A,NUMERIC_BOTH|CalcOp::CODE
    LD C,A
    CP NUMERIC_BOTH|CalcOp::SIN
    JR NC,TestResult
    RES 6,C                             ; CODE, VAL and LEN take a string
    ;; Also: S_NO_TO_S (ZX81ROM)
    TestResult:
    CP NUMERIC_BOTH|CalcOp::STR
    JR C,Push
    RES 7,C                             ; STR$ and CHR$ give one
    ;; Has the operator in BC wait.
    ;; Also: S_PUSH_PO (ZX81ROM)
    Push:
    PUSH BC
    RST $20
    JP NextOperand
    ;; Also: S_LET_NUM (ZX81ROM)
    Name:
    CP 'A'
    JR C,Digits
    CALL LookUpVariable
    JP C,VariableToAssign::NotFound
    CALL Z,GetElement
    .if VERSION != VERSION_1
    LD A,[Flags]
    CP (1<<RUNNING)|(1<<IS_NUMBER)
    JR C,AfterOperand                   ; a string, or it isn't running
    .else
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR Z,AfterOperand                   ; a string
    .endif
    INC HL
    LD DE,[CalculatorTop]
    CALL CopyNumber
    EX DE,HL
    LD [CalculatorTop],HL
    JR AfterOperand
    ;; A number. When the syntax is checked, its value goes into the line after it.
    ;; Also: S_DECIMAL (ZX81ROM)
    Digits:
    CALL IsRunning
    JR NZ,FindValue
    Check:
    CALL ReadNumber
    RST $18
    LD BC,NUMBER_SIZE+1
    CALL MakeOneSpace::MakeRoom
    INC HL
    LD [HL],NUMBER_FOLLOWS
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
    CALL AdvanceText::SkipCursor
    JR IsNumber
    ;; Also: S_STK_DEC (ZX81ROM)
    FindValue:
    RST $20
    CP NUMBER_FOLLOWS
    JR NZ,FindValue
    INC HL
    LD DE,[CalculatorTop]
    CALL CopyNumber
    LD [CalculatorTop],DE
    LD [TextPointer],HL
    ;; Also: S_NUMERIC (ZX81ROM)
    IsNumber:
    SET IS_NUMBER,[IY+Flags-ErrorNumber]
    ;; Goes on after an operand: slices a string, and takes the operator that follows.
    ;; Also: S_CONT_2 (ZX81ROM)
    AfterOperand:
    RST $18
    ;; Also: S_CONT_3 (ZX81ROM)
    TestSlice:
    CP '('
    JR NZ,TakeOperator
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR NZ,Compare
    CALL SliceString
    RST $20
    JR TestSlice
    ;; Also: S_OPERTR (ZX81ROM)
    TakeOperator:
    LD BC,CalcOp::SUBTRACT|NUMERIC_BOTH ; priority 0 ends the expression
    CP '>'                              ; below are no operators
    JR C,Compare
    SUB '-'
    JR NC,TestTimes
    ADD A,CalcOp::NUMBER_GREATER-CalcOp::SUBTRACT-('>'-'-') ; `>`, `<`, `=` and `+`
    JR HaveOperator
    ;; Also: S_HIGH_OP (ZX81ROM)
    TestTimes:
    CP 3                                ; `-`, `*` and `/`
    JR C,HaveOperator
    SUB Token::POWER-'-'
    JR C,Compare
    CP Token::NOT_EQUAL-Token::POWER+1
    JR NC,Compare
    ADD A,CalcOp::POWER-CalcOp::SUBTRACT
    ;; Also: S_END_OP (ZX81ROM)
    HaveOperator:
    ADD A,C
    LD C,A
    LD HL,Priorities-(NUMERIC_BOTH|CalcOp::SUBTRACT)
    ADD HL,BC
    LD B,[HL]
    ;; Also: S_LOOP (ZX81ROM)
    Compare:
    POP DE                              ; DE = the operator that waits
    LD A,D
    CP B
    JR C,Wait                           ; it waits on: the new one goes first
    AND A
    JP Z,Restart18                      ; both are 0: the end
    PUSH BC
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
    ;; Also: S_SYNTEST (ZX81ROM)
    CheckType:
    LD A,E                              ; the last operand's type and the operator's
    XOR [IY+Flags-ErrorNumber]
    AND NUMERIC_OPERANDS
    ;; Also: S_RPRT_C2 (ZX81ROM)
    TypeError:
    JP NZ,GetNumber::Nonsense
    ;; Also: S_RUNTEST (ZX81ROM)
    SetType:
    POP DE
    LD HL,Flags
    SET 6,[HL]
    BIT 7,E                             ; NUMERIC_RESULT
    JR NZ,Next
    RES 6,[HL]
    ;; Also: S_ENDLOOP (ZX81ROM)
    Next:
    POP BC
    JR Compare
    ;; Also: S_TIGHTER (ZX81ROM)
    Wait:
    PUSH DE
    LD A,C

    ; After a string the operator is the one for strings.
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR NZ,PushNew
    AND $FF-NUMERIC_BOTH
    ADD A,CalcOp::STRING_AND-CalcOp::AND
    LD C,A
    CP CalcOp::STRING_AND
    JR NZ,TestJoin
    SET 6,C                             ; its second operand is a number
    JR PushNew
    ;; Also: S_NOT_AND (ZX81ROM)
    TestJoin:
    JR C,TypeError                      ; -, *, /, ** and OR aren't for strings
    CP CalcOp::JOIN
    JR Z,PushNew
    SET 7,C                             ; a comparison gives a number
    ;; Also: S_NEXT (ZX81ROM)
    PushNew:
    PUSH BC
    RST $20
    JP NextOperand
.endproc

;; The operators' priorities, from <CalcOp::SUBTRACT> to <CalcOp::ADD>. An operator with a higher one goes first.
Priorities:
    .byte 6                             ; -
    .byte 8                             ; *
    .byte 8                             ; /
    .byte 10                            ; **
    .byte 2                             ; OR
    .byte 3                             ; AND
    .byte 5                             ; <=
    .byte 5                             ; >=
    .byte 5                             ; <>
    .byte 5                             ; >
    .byte 5                             ; <
    .byte 5                             ; =
    .byte 6                             ; +
