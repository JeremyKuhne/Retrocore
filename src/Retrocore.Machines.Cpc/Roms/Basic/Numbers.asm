; retrocore: style=strict

;; The operators and functions for numbers. The left side of an operator is on <Memory::Stack>, and the right side is
;; the value; the result becomes the value.

.scope Numbers

;; Makes a whole number and a power of 10 of the value, for its text.
;; Out: HL, B, C, E = as <Math::ToDecimal> gives them
.proc ToDecimal
    CALL Values::GetNumber
    JP NC,Math::ToDecimal
.if MODEL = 464
    CALL Math::SplitInteger
.else
    CALL Integers::SplitInteger
.endif
    LD [Values::Value],HL
    LD HL,Values::Value+1
    RET
.endproc

;; Does the same with an integer without a sign.
;; Keeps: D, IY
.proc UnsignedToDecimal
    CALL Values::GetAddress
    LD HL,Values::Value+1
.if MODEL = 464
    JP Math::SplitUnsigned
.else
    JP Integers::SplitUnsigned
.endif
.endproc

;; In: HL = the left side; C = its type
.proc Add
    CALL Prepare
    JR NC,Reals
.if MODEL = 464
    CALL Math::AddIntegers
.else
    CALL Integers::AddIntegers
.endif
    JP C,Values::SetInteger
    CALL Values::BothToReal             ; too large for an integer
    Reals:
    CALL Math::Add
    RET C
    ; Falls into RaiseOverflow.
.endproc

.proc RaiseOverflow
    JP Errors::Overflow
.endproc

;; In: HL = the left side; C = its type
.proc Subtract
    CALL Prepare
    JR NC,Reals
.if MODEL = 464
    CALL Math::SubtractIntegerFrom
.else
    CALL Integers::SubtractIntegerFrom
.endif
    JP C,Values::SetInteger
    CALL Values::BothToReal
    Reals:
    CALL Math::SubtractFrom
    RET C
    JR RaiseOverflow
.endproc

;; In: HL = the left side; C = its type
.proc Multiply
    CALL Prepare
    JR NC,Reals
.if MODEL = 464
    CALL Math::MultiplyIntegers
.else
    CALL Integers::MultiplyIntegers
.endif
    JP C,Values::SetInteger
    CALL Values::BothToReal
    Reals:
    CALL Math::Multiply
    RET C
    JR RaiseOverflow
.endproc

;; Compares two numbers.
;; In: HL = the left side; C = its type
;; Out: A = 1 if the left side is less, 0 if they are the same, and -1 if it is greater
;; Keeps: BC
.proc Compare
    CALL Prepare
.if MODEL = 464
    JP C,Math::CompareIntegers
.else
    JP C,Integers::CompareIntegers
.endif
    JP Math::Compare
.endproc

.if MODEL = 464

;; The operator `/`. Both sides become real numbers.
;; In: HL = the left side; C = its type
.proc Divide
    LD A,[Values::Type]
    OR C
    CP 2
    JR NZ,AreReal
    CALL Values::BothToReal
    JR IsReady
    AreReal:
    CALL Prepare
    IsReady:
    EX DE,HL
    PUSH DE
    CALL Math::Divide
    POP DE
    PUSH AF
    LD BC,Type::REAL
    CALL Helpers::CopyUp
    POP AF
    RET C
    JP Z,Errors::DivisionByZero
    JP Errors::Overflow
.endproc

.endif

.if MODEL != 464

;; In: HL = the left side; C = its type
.proc Divide
    CALL PrepareReals
    EX DE,HL
    PUSH DE
    CALL Math::Divide
    POP DE
    LD BC,Type::REAL
    LDIR
    RET C
    JP Z,Errors::DivisionByZero
    JP Errors::Overflow
.endproc

.endif

;; In: HL = the left side; C = its type
;; Keeps: C, IY
.proc DivideIntegers
    CALL Values::BothToInteger
    EX DE,HL
.if MODEL = 464
    CALL Math::DivideIntegers
.else
    CALL Integers::DivideIntegers
.endif
    JP C,Values::SetInteger
    JR Z,Modulo::RaiseDivisionByZero
    LD HL,$8000                         ; only -32768 divided by -1 is too large
    JP Values::SetUnsigned
.endproc

;; In: HL = the left side; C = its type
;; Keeps: IY
.proc Modulo
    CALL Values::BothToInteger
    EX DE,HL
.if MODEL = 464
    CALL Math::Modulo
    JP C,Values::SetInteger
    RaiseDivisionByZero:
    LD E,Error::DIVISION_BY_ZERO
    JP Errors::Raise
.else
    CALL Integers::Modulo
    JP C,Values::SetInteger
    RaiseDivisionByZero:
    CALL Errors::RaiseInline
    .byte Error::DIVISION_BY_ZERO
.endif
.endproc

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
.proc And
    CALL Values::BothToInteger
    LD A,E
    AND L
    LD L,A
    LD A,H
    AND D
    Set:
    JP Values::SetHighByte
.endproc

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
.proc Or
    CALL Values::BothToInteger
    LD A,E
    OR L
    LD L,A
    LD A,D
    OR H
    JR And::Set
.endproc

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
.proc Xor
    CALL Values::BothToInteger
    LD A,E
    XOR L
    LD L,A
    LD A,H
    XOR D
    JR And::Set
.endproc

.proc Not
.if MODEL = 464
    PUSH HL
.endif
    CALL Values::GetInteger
    LD A,L
    CPL
    LD L,A
    LD A,H
    CPL
.if MODEL = 464
    CALL Values::SetHighByte
    POP HL
    RET
.else
    JR And::Set
.endif
.endproc

.if MODEL != 464

;; ABS: gives a number without its sign.
;; Keeps: BC, IY
.proc Abs
    CALL GetSign
    RET P
    ; Falls into Negate.
.endproc

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; Changes the sign of the value.
;; Keeps: BC, IY
.proc Negate
    CALL Values::GetNumber
    JP NC,Math::Negate
    CALL Integers::NegateInteger
    LD [Values::Value],HL
    CALL NC,Values::SetUnsigned         ; 32768 is a real number
    RET
.endproc

;; Out: A = -1, 0 or 1 for the value's sign, with zero set for 0, and minus set for a number below 0
;; Keeps: BC, DE, HL, IY
.proc GetSign
    PUSH BC
    PUSH HL
    CALL TestSign
    POP HL
    POP BC
    RET
.endproc

.endif

.if MODEL = 464

;; ABS: gives a number without its sign.
.proc Abs
    CALL GetSign
    RET P
    ; Falls into Negate.
.endproc

.else

.proc TestSign
    CALL Values::GetNumber
    JP C,Integers::SignOfInteger
    JP Math::GetSign
.endproc

.endif

.if MODEL = 464

;; Changes the sign of the value.
;; Keeps: BC, DE, HL, IY
.proc Negate
    PUSH HL
    PUSH BC
    CALL Values::GetNumber
    JR NC,Real
    CALL Math::NegateInteger
    LD [Values::Value],HL
    PUSH DE
    CALL NC,Values::SetUnsigned
    POP DE
    JR Return
    Real:
    CALL Math::Negate
    Return:
    POP BC
    POP HL
    RET
.endproc

;; Out: A = -1, 0 or 1 for the value's sign, with zero set for 0, and minus set for a number below 0; the 464 gives 0
;;   also for a positive integer whose low byte is 0
;; Keeps: BC, DE, IY
.proc GetSign
    CALL Values::GetNumber
    JP C,Math::SignOfInteger
    PUSH BC
    CALL Math::GetSign
    POP BC
    RET
.endproc

.endif

;; ROUND: rounds a number.
;; In: HL = the number's place; C = its type; B = the places after the point
.proc Round
    PUSH HL
    LD A,C
    CALL Values::Load
    POP DE
    CALL Values::GetNumber
    LD A,B
    JR NC,IsReal
    OR A
    RET P                               ; an integer without places before the point stays
    CALL Values::SetReal
    CALL RoundReal
    JP Values::GetInteger
    IsReal:
    OR A
    JR NZ,RoundReal                     ; to places
    LD DE,Math::Round
    JR ToWhole::Real
.endproc

;; Rounds a real number to places after the point.
;; In: B = the places; HL = <Values::Value>
.proc RoundReal
    PUSH DE
    PUSH BC
    LD A,B
    CALL Math::MultiplyByPowerOfTen     ; the places come before the point
    CALL C,Math::Round
    LD A,B
    POP BC
    POP DE
    JR NC,IsLarge                       ; it has no more places than that
    CALL Math::FromLong
    XOR A                               ; and back
    SUB B
    JP Math::MultiplyByPowerOfTen
    IsLarge:
    EX DE,HL
    JP Values::CopyToValue
.endproc

;; FIX: takes the fraction off a number.
;; Keeps: IY
.proc Fix
    LD DE,Math::Truncate
    JR ToWhole
.endproc

;; INT: rounds a number down.
;; Keeps: IY
.proc Int
    LD DE,Math::Floor
    ; Falls into ToWhole.
.endproc

;; Makes a whole number of a real one.
;; In: DE = the routine of the arithmetic for it
;; Keeps: IY
.proc ToWhole
    CALL Values::GetNumber
    RET C
    Real:
    CALL Helpers::JumpToDe
    RET NC
    LD A,[Values::Type]
    CALL TryInteger
    RET C                               ; it is an integer now
    CALL Values::GetTypeAndPlace
    LD A,B
    JP Math::FromLong
.endproc

;; Makes the value an integer, if a whole number is small enough.
;; In: HL = the number without a sign, low byte first; C = the bytes that it needs; B = the sign in bit 7
;; Out: carry = set if it is one now
;; Keeps: BC, DE, IX, IY
.proc TryInteger
    LD A,C
    CP 3
    RET NC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
.if MODEL = 464
    CALL Math::JoinInteger
.else
    CALL Integers::JoinInteger
.endif
    RET NC
    JP Values::SetInteger
.endproc

;; Makes the two sides of an operator the same type.
;; In: HL = the left side's place; C = its type
;; Out: carry set, DE = the left side and HL = the right one for integers; or clear and DE and HL = their places for
;;   real numbers
;; Keeps: BC, IX, IY
.proc Prepare
    LD A,C
    CP Type::STRING
    JR Z,RaiseTypeMismatch
    LD A,[Values::Type]
    CP Type::STRING
    JR Z,RaiseTypeMismatch
    CP C
    JR Z,AreSame
    JR NC,LeftIsInteger                 ; the left side is an integer
    PUSH HL
    LD HL,Values::Type
    LD [HL],C
    INC HL                              ; the right side is an integer
    CALL Values::ToRealInPlace
    POP DE
    OR A
    RET
    LeftIsInteger:
    CALL Values::ToRealInPlace
.if MODEL = 464
    EX DE,HL
    LD HL,Values::Value
    OR A
    RET
    AreSame:
    XOR 2
    JR Z,AreIntegers
.else
    OR A
    AreReal:
.endif
    EX DE,HL
    LD HL,Values::Value
    RET
.if MODEL = 464
    AreIntegers:
.else
    AreSame:
    XOR Type::INTEGER
    JR NZ,AreReal
.endif
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,[Values::Value]
    SCF
    RET
    RaiseTypeMismatch:
    JP Values::RaiseTypeMismatch
.endproc

.if MODEL != 464

;; Makes two real numbers of the two sides of `/`.
;; In: HL = the left side's place; C = its type
;; Out: DE = the left side's place; HL = <Values::Value>
;; Keeps: BC, IX, IY
.proc PrepareReals
    LD A,[Values::Type]
    OR C
    CP Type::INTEGER
    JR NZ,Prepare
    ; Falls into BothToReal.
.endproc

.endif

.endscope
