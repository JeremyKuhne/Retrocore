; retrocore: style=strict

;; Expressions. An operator waits with its left side on <Memory::Stack>, while the right side is worked out
;; with the operators that have a higher priority.

.scope Expressions

.if MODEL = 464

;; Works out an expression.
;; In: HL = the text
;; Out: HL = the text after it; A = the next character; the result is in <Values::Value>
;; Keeps: BC
.proc Evaluate
    PUSH BC
    DEC HL
    LD B,0
    CALL HlIsBefore
    POP BC
    DEC HL
    JP Statements::GetNext
    HlIsBefore:
    PUSH BC
    CALL GetOperand
    PUSH HL
    NextOperator:
    POP HL
    POP BC
    LD A,[HL]
    CP Token::GREATER
    RET C
    CP Token::NOT
    RET NC
    CP Token::PLUS
    JR C,IsComparison
    CALL Z,Values::IsString             ; `+` joins strings
    JR NZ,IsArithmetic
    PUSH BC
    PUSH HL
    LD HL,[Values::Value]
    EX [SP],HL                          ; on the stack: the place of the left string's length
    CALL GetOperand
    CALL Values::ExpectString
    EX [SP],HL
    CALL Strings::Join
    JR NextOperator
    IsArithmetic:
    LD A,[HL]
    SUB Token::PLUS
    ADD A,A                             ; four bytes for each operator
    ADD A,A
    ADD A,<Operators
    LD E,A
    ADC A,>Operators
    SUB E
    LD D,A
    EX DE,HL
    LD A,B
    CP [HL]                             ; its priority isn't higher than the last one's
    EX DE,HL
    RET NC
    PUSH BC
    GetRight:
    CALL Values::Push
    PUSH DE
    PUSH BC
    LD A,[DE]
    LD B,A
    CALL HlIsBefore
    POP BC
    EX [SP],HL
    INC HL
    EX DE,HL
    LD A,C
    CALL Memory::Release                ; HL = the left side
    CALL Helpers::JumpToDe
    JR NextOperator
    IsComparison:
    LD A,B
    CP COMPARISON_PRIORITY
    RET NC
    PUSH BC
    LD A,[HL]
    SUB Token::GREATER-1                ; bit 0: `>`, bit 1: `=` and bit 2: `<`
    LD B,A
    CALL Values::IsString
    LD DE,ComparisonOperator
    JR NZ,GetRight
    PUSH HL
    LD HL,[Values::Value]
    EX [SP],HL
    PUSH BC
    LD B,COMPARISON_PRIORITY
    CALL HlIsBefore
    POP BC
    EX [SP],HL
    PUSH BC
    CALL Strings::Compare
    POP BC
    CALL SetTruth
    JR NextOperator
.endproc

.else

;; Works out an expression.
;; In: HL = the text
;; Out: HL = the text after it; A = the next character; the result is in <Values::Value>
;; Keeps: BC
.proc Evaluate
    PUSH BC
    LD B,0
    CALL EvaluateOperand
    POP BC
    DEC HL
    JP Statements::GetNext
.endproc

.endif

.if MODEL != 464

;; Works out an operand, up to an operator that doesn't have a higher priority.
;; In: HL = the text; B = the priority
;; Out: HL = the operator after it
;; Keeps: BC
.proc EvaluateOperand
    DEC HL
    HlIsBefore:
    PUSH BC
    CALL GetOperand
    PUSH HL
    NextOperator:
    POP HL
    POP BC
    LD A,[HL]
    CP Token::GREATER
    RET C
    CP Token::NOT
    RET NC
    CP Token::PLUS
    JR C,IsComparison
    CALL Z,Values::IsString             ; `+` joins strings
    JR NZ,IsArithmetic
    PUSH BC
    PUSH HL
    LD HL,[Values::Value]
    EX [SP],HL                          ; on the stack: the place of the left string's length
    CALL GetOperand
    CALL Values::ExpectString
    EX [SP],HL
    CALL Strings::Join
    JR NextOperator
    IsArithmetic:
    LD A,[HL]
    SUB Token::PLUS
    LD E,A
    ADD A,A                             ; three bytes for each operator
    ADD A,E
    ADD A,<Operators
    LD E,A
    ADC A,>Operators
    SUB E
    LD D,A
    EX DE,HL
    LD A,B
    CP [HL]                             ; its priority isn't higher than the last one's
    EX DE,HL
    RET NC
    PUSH BC
    GetRight:
    CALL Values::Push
    PUSH DE
    PUSH BC
    LD A,[DE]
    LD B,A
    CALL HlIsBefore
    POP BC
    EX [SP],HL
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    LD A,C
    CALL Memory::Release                ; HL = the left side
    CALL Helpers::JumpToDe
    JR NextOperator
    IsComparison:
    LD A,B
    CP COMPARISON_PRIORITY
    RET NC
    PUSH BC
    LD A,[HL]
    SUB Token::GREATER-1                ; bit 0: `>`, bit 1: `=` and bit 2: `<`
    LD B,A
    CALL Values::IsString
    LD DE,ComparisonOperator
    JR NZ,GetRight
    PUSH HL
    LD HL,[Values::Value]
    EX [SP],HL
    PUSH BC
    LD B,COMPARISON_PRIORITY
    CALL HlIsBefore
    POP BC
    EX [SP],HL
    PUSH BC
    CALL Strings::Compare
    POP BC
    CALL SetTruth
    JR NextOperator
.endproc

.endif

.if MODEL = 464

;; The operators from <Token::PLUS> on: the priority, and a jump to the routine that gets HL = the left side, C = its
;; type, and the right side in <Values::Value>.
Operators:
    .byte $0C
    JP Numbers::Add
    .byte $0C
    JP Numbers::Subtract
    .byte $12
    JP Numbers::Multiply
    .byte $12
    JP Numbers::Divide
    .byte $16
    JP MathFunctions::Power
    .byte $10
    JP Numbers::DivideIntegers
    .byte 6
    JP Numbers::And
    .byte $0E
    JP Numbers::Modulo
    .byte 4
    JP Numbers::Or
    .byte 2
    JP Numbers::Xor

.else

;; The operators from <Token::PLUS> on: the priority, and the address of the routine that gets HL = the left side,
;; C = its type, and the right side in <Values::Value>.
Operators:
    .byte 12
    .word Numbers::Add
    .byte 12
    .word Numbers::Subtract
    .byte 18
    .word Numbers::Multiply
    .byte 18
    .word Numbers::Divide
    .byte 22
    .word MathFunctions::Power
    .byte 16
    .word Numbers::DivideIntegers
    .byte 6
    .word Numbers::And
    .byte 14
    .word Numbers::Modulo
    .byte 4
    .word Numbers::Or
    .byte 2
    .word Numbers::Xor

.endif

;; The comparisons, like <Operators>.
ComparisonOperator:
    .byte $0A
.if MODEL != 464
    .word Compare
.endif

;; Compares two numbers.
;; In: HL = the left side; C = its type; B = the comparison's bits
;; Keeps: BC
.proc Compare
    PUSH BC
    CALL Numbers::Compare
    POP BC
    ; Falls into SetTruth.
.endproc

;; Gives -1 if a comparison is true, and 0 if it isn't.
;; In: A = 1 for less, 0 for equal and -1 for greater; B = the comparison's bits
;; Keeps: BC, DE, IX, IY
.proc SetTruth
    ADD A,1
    ADC A,A                             ; 4 for less, 2 for equal and 1 for greater
    AND B
    ADD A,$FF
    SBC A,A
    JP Values::SetSigned
.endproc

.if MODEL = 464

;; The `-` before an operand.
;; Keeps: C
.proc NegateOperand
    DEC HL
    LD B,20
    CALL Evaluate::HlIsBefore
    JP Numbers::Negate
.endproc

.else

;; The `-` before an operand.
;; Keeps: C
.proc NegateOperand
    LD B,20
    CALL EvaluateOperand
    PUSH HL
    CALL Numbers::Negate
    POP HL
    RET
.endproc

.endif

.if MODEL = 464

;; NOT.
;; Keeps: C
.proc NotOperand
    DEC HL
    LD B,8
    CALL Evaluate::HlIsBefore
    JP Numbers::Not
.endproc

.else

;; NOT.
;; Keeps: C
.proc NotOperand
    LD B,8
    CALL EvaluateOperand
    PUSH HL
    CALL Numbers::Not
    POP HL
    RET
.endproc

.endif

;; Gets a number, a string, a variable or a function's value.
;; In: HL = the text before it
;; Out: HL = the text after it
.proc GetOperand
    CALL Statements::GetNext
    HasCharacter:
    JR Z,OperandMissing
    CP Code::ZERO
    JR C,GetVariable
    CP $20
    JR C,GetConstant
    CP '"'
    JP Z,Strings::GetLiteral
    CP Token::FUNCTION
    JP Z,GetFunction
    PUSH HL
    LD HL,OperandTable
    CALL Helpers::Find
    EX [SP],HL
    JP Statements::GetNext
.endproc

.if MODEL = 464

.proc OperandMissing
    LD E,Error::OPERAND_MISSING
    JP Errors::Raise
.endproc

.else

.proc OperandMissing
    CALL Errors::RaiseInline
    .byte Error::OPERAND_MISSING
.endproc

.endif

;; What else an operand can start with, for <Helpers::Find>.
OperandTable:
    .byte 8
.if MODEL = 464
    .word RaiseUnknown
.else
    .word RaiseSyntaxError
.endif
    .byte Token::MINUS
    .word NegateOperand
    .byte Token::PLUS
    .word GetOperand::HasCharacter
    .byte '('
    .word GetInParentheses
    .byte Token::NOT
    .word NotOperand
    .byte Token::ERL
    .word Functions::Erl
    .byte Token::FN
    .word Functions::CallFn
    .byte Token::MID
    .word Strings::Mid
    .byte '@'
    .word Functions::AddressOf

.proc GetVariable
    CALL Variables::GetOrFind
    JR NC,IsNew
    CP Type::STRING
    JR Z,SetString
    PUSH HL
    EX DE,HL
    CALL Values::Load
    POP HL
    RET
    ;; A variable that has no value yet is 0 or empty.
    IsNew:
    CP Type::STRING
    JP NZ,Values::Clear
    LD DE,EmptyString
    SetString:
.if MODEL = 464
    EX DE,HL
    LD [Values::Value],HL
    EX DE,HL
.else
    LD [Values::Value],DE
.endif
    RET
.endproc

;; The length of an empty string.
EmptyString:
    .byte 0

.proc GetConstant
    SUB Code::ZERO
.if MODEL != 464
    LD E,A
    LD D,0
.endif
    ; Falls into SetConstant.
.endproc

.proc SetConstant
    CP Code::TEN-Code::ZERO
.if MODEL = 464
    JR C,IsDigit
    INC HL
    CP Code::BYTE-Code::ZERO
    JR Z,IsByte
    CP Code::LINE_ADDRESS-Code::ZERO
    JR C,IsWord
.else
    JR C,IsInteger
    INC HL
    LD E,[HL]
    CP Code::BYTE-Code::ZERO
    JR Z,IsInteger
    INC HL
    LD D,[HL]
    CP Code::LINE_ADDRESS-Code::ZERO
    JR C,IsInteger
.endif
    CP Code::REAL-Code::ZERO
    JR C,IsLine
    JR NZ,RaiseSyntaxError
.if MODEL != 464
    DEC HL
.endif
    LD A,Type::REAL
    CALL Values::Load
    DEC HL
    JR Skip
.if MODEL = 464
    IsWord:
    LD E,[HL]
    INC HL
    LD D,[HL]
    JR IsInteger
    IsByte:
    LD A,[HL]
    IsDigit:
    LD E,A
    LD D,0
.endif
    IsInteger:
    EX DE,HL
    CALL Values::SetInteger
    EX DE,HL
    JR Skip
    IsLine:
.if MODEL = 464
    LD E,[HL]
    INC HL
    LD D,[HL]
.endif
    PUSH HL
    CP Code::LINE_ADDRESS-Code::ZERO
    JR NZ,HasLineNumber
    INC DE                              ; the line's number is after its size
    EX DE,HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    HasLineNumber:
    EX DE,HL
    CALL Values::SetUnsigned
    POP HL
    Skip:
    JP Statements::GetNext
.endproc

.proc GetInParentheses
    CALL Evaluate
.if MODEL = 464
    CALL Statements::Expect
    .byte ')'
    RET
.else
    JP Statements::ExpectClose
.endif
.endproc

.if MODEL = 464

.proc RaiseUnknown
    CALL Hooks::UnknownOperand
    ; Falls into RaiseSyntaxError.
.endproc

.endif

.proc RaiseSyntaxError
.if MODEL = 464
    LD E,Error::SYNTAX
    JP Errors::Raise
.else
    JP Errors::RaiseSyntaxError
.endif
.endproc

;; Works out a function.
.proc GetFunction
    INC HL
    LD C,[HL]
    CALL Statements::GetNext
    LD A,C
    CP Function::EOF
    JR C,HasArguments
.if MODEL = 464
    CP Function::YPOS+1
    JP C,CallWithoutArguments
    HasArguments:
    CALL Statements::Expect
    .byte '('
.else
    CP Function::DERR+1
    JP C,CallWithoutArguments
    HasArguments:
    CALL Statements::ExpectOpen
.endif
    LD A,C
    ADD A,A
    ADD A,(-Function::BIN*2) & $FF
    LD C,A
    CP FUNCTIONS*2-1
.if MODEL = 464
    JR NC,IsUnknown
.else
    JR NC,RaiseSyntaxError
.endif
    CP FIRST_OF_ONE*2-1
    JR C,Call
    CALL GetInParentheses
    PUSH HL
    CALL Call                           ; the functions of one number or string find it in <Values::Value>
    POP HL
    RET
.if MODEL = 464
    IsUnknown:
    CALL Hooks::UnknownFunction
    JR RaiseSyntaxError
.endif
.endproc

.proc Call
.if MODEL = 464
    PUSH HL
    LD B,0
    LD HL,Functions::Table
.else
    LD DE,Functions::Table
    CallFromTable:
    PUSH HL
    EX DE,HL
    LD B,0
.endif
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX [SP],HL
    RET
.endproc

.if MODEL = 464

.proc CallWithoutArguments
    PUSH HL
    LD C,A
    LD B,0
    LD HL,Functions::TableWithoutArguments-2*Function::EOF
    ADD HL,BC
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX [SP],HL
    RET
.endproc

.else

.proc CallWithoutArguments
    ADD A,A
    LD C,A
    LD DE,Functions::TableWithoutArguments-2*Function::EOF
    JR Call::CallFromTable
.endproc

.endif

.endscope
