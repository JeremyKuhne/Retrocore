; retrocore: style=strict

;; The tables of the functions, and the ones that need little work. A function with one argument finds it in
;; <Values::Value>, but POS, VPOS and COPYCHR$ read their stream themselves. These and the others get HL = the text,
;; after the `(` if there is one, but RND at it, and give HL = the text after the function. All leave their value in
;; <Values::Value>.

.scope Functions continued

;; The functions that have no arguments, or an optional one, RND.
TableWithoutArguments:
    .word Streams::Eof
    .word Err
    .word Himem
    .word Strings::Inkey
    .word MathFunctions::Pi
    .word MathFunctions::Rnd
    .word Time
    .word Xpos
    .word Ypos
.if MODEL != 464
    .word Derr

;; DERR: gives the disk ROM's number for the last error.
;; Keeps: BC, DE, HL, IX, IY
.proc Derr
    LD A,[Errors::FileError]
    JR Err::Return
.endproc

.endif

;; ERR: gives the last error.
;; Keeps: BC, DE, HL, IX, IY
.proc Err
.if MODEL = 464
    PUSH HL
    LD A,[Errors::Number]
.else
    LD A,[Errors::Number]
    Return:
    PUSH HL
.endif
    CALL Values::SetByte
    POP HL
    RET
.endproc

;; TIME: gives the time since the start, in 300ths of a second.
;; Keeps: BC, HL, IY
.proc Time
    PUSH HL
    CALL Kernel::GetTime
    CALL Values::SetLong
    POP HL
    RET
.endproc

;; ERL: gives the line of the last error.
;; Keeps: BC, HL, IX, IY
.proc Erl
    PUSH HL
    CALL Errors::GetLine
    JR AddressOf::Return
.endproc

;; HIMEM: gives the last byte that BASIC uses.
;; Keeps: BC, HL, IX, IY
.proc Himem
    PUSH HL
    LD HL,[Memory::Top]
    JR AddressOf::Return
.endproc

;; `@`: gives the address of a variable's value.
.proc AddressOf
    CALL Variables::GetOrFind
.if MODEL = 464
    JP NC,Arguments::ImproperArgument
    PUSH HL
    EX DE,HL
.else
    JP NC,Errors::RaiseImproperArgument
    PUSH HL
    EX DE,HL
    LD A,B
    CP Type::STRING
    CALL Z,Strings::GetOwn
.endif
    Return:
    CALL Values::SetUnsigned
    POP HL
    RET
.endproc

;; XPOS: gives the x coordinate of the graphics cursor.
;; Keeps: BC, HL, IX, IY
.proc Xpos
    PUSH HL
    CALL Graphics::GetPosition
    EX DE,HL
    JR Ypos::Return
.endproc

;; YPOS: gives the y coordinate of the graphics cursor.
;; Keeps: BC, HL, IX, IY
.proc Ypos
    PUSH HL
    CALL Graphics::GetPosition
    Return:
    CALL Values::SetInteger
    POP HL
    RET
.endproc

;; DEF FN: defines a function. Its variable gets the address of the text after its name.
.proc DefFn
    CALL Statements::Expect
    .byte Token::FN
    EX DE,HL
    CALL Statements::GetLineNumber
    EX DE,HL
.if MODEL = 464
    LD E,Error::INVALID_DIRECT_COMMAND
.else
    LD A,Error::INVALID_DIRECT_COMMAND
.endif
    JP NC,Errors::Raise
    CALL Variables::GetFunction
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL
    JP Program::SkipStatement           ; the function's parameters and expression
.endproc

;; FN: works out a function of the program's own.
.proc CallFn
    CALL Variables::GetFunction
    PUSH BC
    PUSH HL
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD A,H
    OR L
.if MODEL = 464
    LD E,Error::UNKNOWN_USER_FUNCTION
.else
    LD A,Error::UNKNOWN_USER_FUNCTION
.endif
    JP Z,Errors::Raise
    CALL Variables::BeginCall
    LD A,[HL]
    CP '('
    JR NZ,HasParameters
    CALL Statements::GetNext
    EX [SP],HL                          ; HL = the text after FN's name, and the definition's goes on the stack
.if MODEL = 464
    CALL Statements::Expect
    .byte '('
.else
    CALL Statements::ExpectOpen
.endif
    EX [SP],HL
    NextParameter:
    CALL Variables::AddParameter
    EX [SP],HL
    PUSH DE
    CALL Expressions::Evaluate          ; its value
    EX [SP],HL
    LD A,B
    CALL Variables::AssignConverted
    POP HL
    CALL Statements::SkipComma
    JR NC,IsLastParameter
    EX [SP],HL
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
    JR NextParameter
    IsLastParameter:
    CALL Statements::Expect
    .byte ')'
    EX [SP],HL
    CALL Statements::Expect
    .byte ')'
    HasParameters:
    CALL Variables::UseParameters
    CALL Statements::Expect
    .byte Token::EQUAL
    CALL Expressions::Evaluate
    JP NZ,Expressions::RaiseSyntaxError
    CALL Variables::EndCall
    CALL Values::IsString
    CALL Z,Strings::CopyUnlessTemporary
.else
    CALL Statements::ExpectComma
    JR NextParameter
    IsLastParameter:
    CALL Statements::ExpectClose
    EX [SP],HL
    CALL Statements::ExpectClose
    HasParameters:
    CALL Variables::UseParameters
    CALL Statements::ExpectEqual
    CALL Expressions::Evaluate
    JP NZ,Errors::RaiseSyntaxError
    CALL Values::IsString
    CALL Z,Strings::CopyUnlessTemporary ; copies the string unless it is a temporary one
    CALL Variables::EndCall
.endif
    POP HL
    POP AF                              ; the type
    JP Values::ConvertTo
.endproc

;; The functions with arguments, from <Function::BIN> on, and then from <Function::ABS> on.
Table:
    .word Strings::Bin
    .word Strings::Dec
    .word Strings::Hex
    .word Strings::Instr
    .word Strings::Left
    .word Max
    .word Min
    .word Streams::Pos
    .word Strings::Right
    .word Round
    .word Strings::StringFunction
    .word Drawing::Test
    .word Drawing::TestR
.if MODEL = 464
    .word Arguments::ImproperArgument
    .word Streams::Vpos
    .word Numbers::Abs
.else
    .word Streams::CopyChar
    .word Streams::Vpos
    .word Numbers::Abs
.endif
    .word Strings::Asc
    .word MathFunctions::Atn
    .word Strings::Chr
    .word Values::GetInteger
    .word MathFunctions::Cos
    .word Values::ToReal
    .word MathFunctions::Exp
    .word Numbers::Fix
    .word Strings::Fre
    .word Keys::Inkey
    .word Access::Inp
    .word Numbers::Int
    .word Keys::Joy
    .word Strings::Len
    .word MathFunctions::Log
    .word MathFunctions::Log10
    .word Strings::Lower
    .word Access::Peek
    .word Events::Remain
    .word Values::Sgn
    .word MathFunctions::Sin
    .word Strings::Space
    .word Sounds::Sq
    .word MathFunctions::Sqr
    .word Strings::Str
    .word MathFunctions::Tan
    .word Values::GetAddress
    .word Strings::Upper
    .word Strings::Val

;; MIN: gives the smallest of some numbers.
.proc Min
    LD B,$FF
    JR Max::Start
.endproc

;; MAX: gives the greatest of some numbers.
.proc Max
    LD B,1
    Start:
    CALL Expressions::Evaluate
    Next:
    CALL Statements::SkipComma
.if MODEL = 464
    JR NC,Close
.else
    JP NC,Statements::ExpectClose
.endif
    CALL Values::Push
    CALL Expressions::Evaluate
    PUSH HL
    LD A,C
    CALL Memory::Release
    PUSH BC
    PUSH HL
    CALL Numbers::Compare               ; compares the greatest so far, or the smallest, with the new number
    POP HL
    POP BC
    OR A
    JR Z,IsDone
    CP B
    CALL NZ,Values::CopyToValue         ; takes it from the stack again
    IsDone:
    POP HL
    JR Next
.if MODEL = 464
    Close:
    CALL Statements::Expect
    .byte ')'
    RET
.endif
.endproc

;; ROUND: rounds a number to some decimals.
.proc Round
    CALL Expressions::Evaluate
    CALL Values::Push
    CALL Statements::SkipComma
    LD DE,0
    CALL C,Arguments::GetInteger
.if MODEL = 464
    CALL Statements::Expect
    .byte ')'
.else
    CALL Statements::ExpectClose
.endif
    PUSH HL
    PUSH DE
    LD HL,39
    ADD HL,DE
    LD DE,39*2+1
    CALL Helpers::CompareDe
.if MODEL = 464
    JP NC,Arguments::ImproperArgument
.else
    JP NC,Errors::RaiseImproperArgument
.endif
    POP DE
    LD A,C
    CALL Memory::Release
    LD B,E
    CALL Numbers::Round
    POP HL
    RET
.endproc

.endscope
