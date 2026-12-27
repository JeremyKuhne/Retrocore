; retrocore: style=strict

;; The functions of real numbers, which the firmware works out.

.scope MathFunctions

;; PI.
;; Keeps: B, HL, IX, IY
.proc Pi
    PUSH HL
    CALL Values::SetRealType
    CALL Values::GetTypeAndPlace
    CALL Math::SetPi
    POP HL
    RET
.endproc

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; DEG: makes angles degrees.
;; Keeps: BC, DE, HL, IX, IY
.proc Deg
    LD A,$FF
    JR Rad::Set
.endproc

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; RAD: makes angles radians.
;; Keeps: BC, DE, HL, IX, IY
.proc Rad
    XOR A
    Set:
    JP Math::SetAngleUnit
.endproc

;; SQR.
.proc Sqr
    LD BC,Math::SquareRoot
    JR CallFirmware
.endproc

;; The operator `^`.
;; In: HL = the left side; C = its type; the right side is in <Values::Value>
.proc Power
    PUSH HL
    PUSH BC
    CALL Values::ToReal
    EX DE,HL
    LD HL,Functions::Exponent
    CALL Math::Copy
    POP BC
    EX [SP],HL
    LD A,C
    CALL Values::Load                   ; the left side is the value now
    POP DE                              ; DE = the right one
    LD BC,Math::Power
    ; Falls into CallFirmware.
.endproc

;; Works out a function with a routine of the firmware, and shows its errors.
;; In: BC = the firmware's routine; the argument is in <Values::Value>; DE = a second one
.proc CallFirmware
    CALL CallWithReal
    RET C                               ; zero, sign and carry clear tell the kinds of errors apart
    JP Z,Errors::DivisionByZero
    JP M,Errors::Overflow
.if MODEL = 464
    LD E,Error::IMPROPER_ARGUMENT
    JP Errors::Raise
.else
    JP Errors::RaiseImproperArgument
.endif
.endproc

.proc CallWithReal
    PUSH BC
    PUSH DE
    CALL Values::ToReal
    POP DE
    RET
.endproc

;; EXP.
.proc Exp
    LD BC,Math::Exp
    JR CallFirmware
.endproc

;; LOG10.
.proc Log10
    LD BC,Math::Log10
    JR CallFirmware
.endproc

;; LOG.
.proc Log
    LD BC,Math::Log
    JR CallFirmware
.endproc

;; SIN.
.proc Sin
    LD BC,Math::Sine
    JR CallFirmware
.endproc

;; COS.
.proc Cos
    LD BC,Math::Cosine
    JR CallFirmware
.endproc

;; TAN.
.proc Tan
    LD BC,Math::Tangent
    JR CallFirmware
.endproc

;; ATN.
.proc Atn
    LD BC,Math::Arctangent
    JR CallFirmware
.endproc

SeedPrompt:
    .byte "Random number seed ? ", 0

;; RANDOMIZE: starts another series of random numbers.
.proc Randomize
    JR Z,AskForSeed
    CALL Expressions::Evaluate
    PUSH HL
    JR SetSeed
    AskForSeed:
    PUSH HL
    Again:
    LD HL,SeedPrompt
    CALL Streams::ShowText
.if MODEL = 464
    CALL Console::ReadLine
    JP NC,Errors::BreakIn
.else
    CALL Console::ReadLineForStatement
.endif
    CALL Streams::NewLine
    CALL Reading::ReadNumber
    JR NC,Again
    CALL Statements::SkipBlanks
    OR A
    JR NZ,Again
    SetSeed:
    CALL Values::ToReal
    CALL Math::SeedRandom
    POP HL
    RET
.endproc

;; RND: gives a random number; RND(0) gives the last one again, and with a negative number a new series starts.
.proc Rnd
    LD A,[HL]
    CP '('
    JR NZ,MakeNext
    CALL Statements::GetNext
    CALL Expressions::Evaluate
.if MODEL = 464
    CALL Statements::Expect
    .byte ')'
.else
    CALL Statements::ExpectClose
.endif
    PUSH HL
    CALL Values::ToReal
    CALL Math::GetSign
    JR NZ,Seed
    CALL Math::LastRandom
    POP HL
    RET
    Seed:
    CALL M,Math::SeedRandom
    POP HL
    MakeNext:
    PUSH HL
    CALL Values::MakeReal
    CALL Math::Random
    POP HL
    RET
.endproc

.endscope
