; retrocore: style=strict

;; The result of an expression, <Values::Value>, with its type, and what makes one type into another.

.scope Values continued

;; Makes both sides of an operator real numbers. The left one is an integer that was on <Memory::Stack>.
;; Out: DE = the left side; HL = <Value>, the right one
;; Keeps: BC, IX, IY
.proc BothToReal
    LD HL,[Value]
    CALL SetReal
    LD HL,[Memory::StackPointer]
    CALL ToRealInPlace
    EX DE,HL
    LD HL,Value
    RET
.endproc

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; Makes a number of 0 to 65535 the value, as a real number.
;; In: HL = the number
;; Keeps: BC, IX, IY
.proc SetUnsigned
    XOR A
    JR SetReal::HasSign
.endproc

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; Makes an integer a real number, where it is.
;; In: HL = the integer's place
;; Keeps: BC, IX, IY
.proc ToRealInPlace
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    LD A,D
    JR SetReal::Convert
.endproc

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; Makes an integer the value, as a real number.
;; In: HL = the integer
;; Keeps: BC, IX, IY
.proc SetReal
    LD A,H
    HasSign:
    EX DE,HL
    LD HL,Type
    LD [HL],Type::REAL
    INC HL
    Convert:
    EX DE,HL
    PUSH AF
    OR A
.if MODEL = 464
    CALL M,Math::NegateInteger
.else
    CALL M,Integers::NegateInteger
.endif
    POP AF
    JP Math::FromInteger
.endproc

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; Makes a number of 32 bits the value, as a real number.
;; In: DE, HL = the number, with the high half in DE
;; Keeps: BC, IY
.proc SetLong
    LD [Value],HL
    EX DE,HL
    LD [Value+2],HL
    LD HL,Type
    LD [HL],Type::REAL
    INC HL
    XOR A
    JP Math::FromLong
.endproc

;; Gives the value as an integer, rounded.
;; Out: HL = the integer
;; Keeps: BC, DE, IY
.proc GetInteger
    CALL TryInteger
    RET C
    JR RaiseOverflow
.endproc

;; Makes the value an integer, rounded, if it fits.
;; Out: carry = set and HL = the integer; carry = clear if it is too large
;; Keeps: BC, DE, IY
.proc TryInteger
    CALL TryValue
    LD [Value],HL
    RET
.endproc

;; Makes both sides of an operator integers, rounded.
;; In: HL = the left side; C = its type; the right side is in <Value>
;; Out: DE = the left side; HL = the right one
;; Keeps: BC, IY
.proc BothToInteger
    LD A,C
    CALL TryNumber
    EX DE,HL
    CALL C,TryValue
    RET C
    JR RaiseOverflow
.endproc

;; Gives the value as an integer, rounded, if it fits.
;; Out: carry = set and HL = the integer; carry = clear if it is too large
;; Keeps: BC, DE, IY
.proc TryValue
    LD HL,Type
    LD A,[HL]
    LD [HL],Type::INTEGER
    INC HL
    ; Falls into TryNumber.
.endproc

;; The same for another number.
;; In: HL = the number's place; A = its type
;; Keeps: BC, DE, IY
.proc TryNumber
    CP Type::STRING
    JR C,IsInteger
    JP Z,RaiseTypeMismatch
    PUSH BC
    CALL Math::ToInteger
    LD B,A
.if MODEL = 464
    CALL C,Math::JoinInteger
.else
    CALL C,Integers::JoinInteger
.endif
    POP BC
    RET
    IsInteger:
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    RET
.endproc

;; Gives the value as a number of -32768 to 65535.
;; Out: HL = the number
;; Keeps: C, DE, IY
.proc GetAddress
    CALL GetNumber
    RET C
    CALL Math::ToInteger
    JR NC,RaiseOverflow
    LD B,A
.if MODEL = 464
    CALL M,Math::JoinInteger
.else
    CALL M,Integers::JoinInteger
.endif
    JP C,SetInteger
    ; Falls into RaiseOverflow.
.endproc

.if MODEL = 464

.proc RaiseOverflow
    LD E,Error::OVERFLOW
    JP Errors::Raise
.endproc

.else

.proc RaiseOverflow
    CALL Errors::RaiseInline
    .byte Error::OVERFLOW
.endproc

.endif

;; Makes the value another type.
;; In: A = the type
;; Keeps: BC, DE, HL, IY
.proc ConvertTo
    PUSH HL
    PUSH DE
    PUSH BC
    LD HL,Type
    CP [HL]
    CALL NZ,Convert
    POP BC
    POP DE
    POP HL
    RET
.endproc

.proc Convert
    SUB Type::STRING
    JR C,GetInteger
    JP Z,ExpectString
    ; Falls into ToReal.
.endproc

;; Makes the value a real number.
;; Out: HL = <Value>
;; Keeps: BC, IX, IY
.proc ToReal
    CALL GetNumber
    JP C,SetReal
    RET
.endproc

;; Makes the value 0, whatever its type.
;; Keeps: A, F, BC, DE, HL, IX, IY
.proc Clear
    PUSH HL
    LD HL,0
    LD [Value],HL
    LD [Value+2],HL
    LD [Value+3],HL
    POP HL
    RET
.endproc

;; SGN: gives -1, 0 or 1 for a number's sign, but on the 464 also 0 for the integers 256, 512 and so on.
;; Keeps: BC, DE, IY
.proc Sgn
    CALL Numbers::GetSign
    ; Falls into SetSigned.
.endproc

;; Makes a byte with a sign the value.
;; In: A = the number
;; Keeps: BC, DE, IX, IY
.proc SetSigned
    LD L,A
    ADD A,A
    SBC A,A
    JR SetHighByte
.endproc

;; Makes a byte the value.
;; In: A = the number
;; Keeps: BC, DE, IX, IY
.proc SetByte
    LD L,A
    XOR A
    ; Falls into SetHighByte.
.endproc

;; Makes an integer the value.
;; In: A = its high byte; L = its low byte
;; Keeps: BC, DE, L, IX, IY
.proc SetHighByte
    LD H,A
    ; Falls into SetInteger.
.endproc

;; Makes an integer the value.
;; In: HL = the integer
;; Keeps: BC, DE, HL, IX, IY
.proc SetInteger
    LD [Value],HL
    ; Falls into SetIntegerType.
.endproc

;; Makes the value's type an integer.
;; Keeps: BC, DE, HL, IX, IY
.proc SetIntegerType
    LD A,Type::INTEGER
    SetType:
    LD [Type],A
    RET
.endproc

;; Makes the value's type a real number.
;; Out: HL = <Value>
;; Keeps: BC, DE, IX, IY
.proc MakeReal
    LD HL,Value
    ; Falls into SetRealType.
.endproc

;; Makes the value's type a real number.
;; Keeps: BC, DE, HL, IX, IY
.proc SetRealType
    LD A,Type::REAL
    JR SetIntegerType::SetType
.endproc

;; Out: C = the value's type; HL = <Value>
;; Keeps: A, F, B, DE, IX, IY
.proc GetTypeAndPlace
    LD HL,Type
    LD C,[HL]
    INC HL
    RET
.endproc

;; Out: A = the value's type
;; Keeps: BC, DE, HL, IX, IY
.proc GetType
    LD A,[Type]
    RET
.endproc

.if MODEL = 464

;; The same as <IsString>.
;; Out: zero = set for a string; A = the value's type
;; Keeps: BC, DE, HL, IX, IY
.proc TestString
    LD A,[Type]
    CP Type::STRING
    RET
.endproc

.endif

;; Gives the value if it is a number, and raises an error for a string.
;; Out: carry = set and HL = an integer; carry = clear and HL = <Value> for a real number
;; Keeps: BC, DE, IX, IY
.proc GetNumber
    LD A,[Type]
    CP Type::STRING
    JR Z,RaiseTypeMismatch
    LD HL,[Value]
    RET C
    LD HL,Value
    RET
.endproc

;; Raises an error unless the value is a string.
;; Keeps: BC, DE, HL, IX, IY
.proc ExpectString
    CALL IsString
    RET Z
    ; Falls into RaiseTypeMismatch.
.endproc

.if MODEL = 464

.proc RaiseTypeMismatch
    LD E,Error::TYPE_MISMATCH
    JP Errors::Raise
.endproc

.else

.proc RaiseTypeMismatch
    CALL Errors::RaiseInline
    .byte Error::TYPE_MISMATCH
.endproc

.endif

;; Out: zero = set for a string; A = the value's type
;; Keeps: BC, DE, HL, IX, IY
.proc IsString
    LD A,[Type]
    CP Type::STRING
    RET
.endproc

;; Copies a number or a string's length and address to the value.
;; In: HL = its place; A = its type
;; Out: HL = the byte after it
;; Keeps: BC, IX, IY
.proc Load
    LD [Type],A
    ; Falls into CopyToValue.
.endproc

;; Copies a number, or a string's length and address, of the type that is set.
;; In: HL = its place
;; Out: HL = the byte after it
;; Keeps: BC, IX, IY
.proc CopyToValue
    LD DE,Value
    JR Copy
.endproc

;; Puts the value on <Memory::Stack>.
;; Out: C = its type
;; Keeps: B, DE, HL, IX, IY
.proc Push
    PUSH DE
    PUSH HL
    LD A,[Type]
    LD C,A
    CALL Memory::Allocate
    CALL Store
    POP HL
    POP DE
    RET
.endproc

;; Copies the value to a variable.
;; In: HL = the variable's place
;; Out: DE = the byte after it
;; Keeps: BC, IX, IY
.proc Store
    EX DE,HL
    LD HL,Value
    ; Falls into Copy.
.endproc

;; Copies as many bytes as the value's type has.
;; In: HL = from where; DE = to where
;; Out: HL, DE = the bytes after them
;; Keeps: BC, IX, IY
.proc Copy
    PUSH BC
    LD A,[Type]
    LD C,A
    LD B,0
    LDIR
    POP BC
    RET
.endproc

.endscope
