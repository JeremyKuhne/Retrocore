; retrocore: style=strict

;; The arguments of statements and functions. All of these take HL = the text, and give HL = the text after the
;; argument with the spaces skipped, and most give A = the next character.

.scope Arguments

.if MODEL = 464

;; Reads a number of 0 to 255.
;; Out: A = the number
;; Keeps: BC
.proc GetByte
    CALL GetInteger
    PUSH AF
    JR GetByteAboveZero::Test
.endproc

.else

;; Reads a number of 0 to 255.
;; Out: A = the number
;; Keeps: BC
.proc GetByte
    CALL GetInteger
    PUSH AF
    Test:
    LD A,D
    OR A
    JR NZ,GetByteAboveZero::IsWrong
    POP AF
    LD A,E
    RET
.endproc

.endif

.if MODEL = 464

;; Reads a number of 1 to 255.
;; Out: A = the number
;; Keeps: BC
.proc GetByteAboveZero
    CALL GetInteger
    PUSH AF
    LD A,D
    OR E
    JR Z,ImproperArgument
    Test:
    LD A,D
    OR A
    JR NZ,ImproperArgument
    POP AF
    LD A,E
    RET
.endproc

.else

;; Reads a number of 1 to 255.
;; Out: A = the number
;; Keeps: BC
.proc GetByteAboveZero
    CALL GetInteger
    PUSH AF
    LD A,D
    OR E
    JR NZ,GetByte::Test
    IsWrong:
    JP Errors::RaiseImproperArgument
.endproc

.endif

;; Reads a number of 0 to 32767.
;; Out: DE = the number
;; Keeps: BC
.proc GetPositive
    CALL GetInteger
    PUSH AF
    LD A,D
    RLA
.if MODEL = 464
    JR C,ImproperArgument
.else
    JR C,GetByteAboveZero::IsWrong
.endif
    POP AF
    RET
.endproc

;; Reads an integer.
;; Out: DE = the number
;; Keeps: BC
.proc GetInteger
    CALL Expressions::Evaluate
    PUSH AF
    EX DE,HL
    CALL Values::GetInteger
    EX DE,HL
    POP AF
    RET
.endproc

.if MODEL != 464

;; Reads a number of -32768 to 65535, or the string of a parameter for machine code.
;; Out: DE = the number, or the address of the string's length and address
.proc GetIntegerOrString
    CALL Expressions::Evaluate
    CALL Values::IsString
    JR NZ,GetAddress::Convert
    PUSH HL
    LD HL,[Values::Value]
    CALL Strings::GetOwn
    EX DE,HL
    POP HL
    RET
.endproc

.endif

;; Reads a number of -32768 to 65535.
;; Out: DE = the number
;; Keeps: BC
.proc GetAddress
    CALL Expressions::Evaluate
.if MODEL != 464
    Convert:
.endif
    PUSH AF
    PUSH BC
    PUSH HL
    CALL Values::GetAddress
    EX DE,HL
    POP HL
    POP BC
    POP AF
    RET
.endproc

;; Reads a string.
;; Out: B = its length; DE = its address
;; Keeps: C
.proc GetString
    CALL Expressions::Evaluate
    JP Strings::Take
.endproc

;; Reads a string into <Values::Value>.
;; Keeps: BC
.proc GetStringValue
    CALL Expressions::Evaluate
    JP Values::ExpectString
.endproc

.if MODEL = 464

.proc ImproperArgument
    LD E,Error::IMPROPER_ARGUMENT
    JP Errors::Raise
.endproc

.endif

;; Reads a range of lines, such as `100-200`. Either end can be missing.
;; Out: BC = the first line, 1 if it isn't given; DE = the last one: the first again for a line alone, and 65535 if none
;;   is after the `-`
.proc GetLineRange
    LD BC,1
    LD DE,$FFFF
    CALL Statements::SkipComma
    CALL NC,Statements::TestEnd
    RET C
    CP '#'
    RET Z
    CP Token::MINUS
    JR Z,HasFirst
    CALL GetLineNumber
    LD B,D
    LD C,E
    RET Z
    CALL Statements::SkipComma
    RET C
    HasFirst:
    CALL Statements::Expect
    .byte Token::MINUS
    LD DE,$FFFF
    RET Z
    CALL Statements::SkipComma
    RET C
    CALL GetLineNumber
    CALL NZ,Statements::SkipComma
.if MODEL != 464
    EX DE,HL
    CALL Helpers::CompareBc             ; the last is below the first
    JP C,Errors::RaiseImproperArgument
    EX DE,HL
.endif
    RET
.endproc

;; Reads a line's number, which the text may have as the address of the line.
;; Out: DE = the number
;; Keeps: BC, IX, IY
.proc GetLineNumber
    LD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    CP Code::LINE_NUMBER
    JR Z,Skip
    CP Code::LINE_ADDRESS
.if MODEL = 464
    JP NZ,Expressions::RaiseSyntaxError
.else
    JP NZ,Errors::RaiseSyntaxError
.endif
    PUSH HL
    EX DE,HL
    INC HL                              ; the line's number is after its size
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    Skip:
    JP Statements::GetNext
.endproc

.endscope
