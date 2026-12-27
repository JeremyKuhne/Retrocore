; retrocore: style=strict

;; Makes numbers of text.

.scope Reading continued

;; Reads a number for VAL, INPUT and READ.
;; In: HL = the text
;; Out: carry = set and it is the value, 0 for a text that starts as no number; carry = clear for a sign, a point or an
;;   `&` without digits, and for a number that is too large; HL = the text after it
.proc ReadNumber
    CALL ReadSign
    JR NZ,HasNoSign
    CALL Statements::SkipBlanks
    JR Read::Decimal
    HasNoSign:
    CP '&'
    JR Z,Read::Based
    CALL Helpers::IsNumberCharacter
    JR C,Read::Decimal
    CALL Values::SetIntegerType         ; no number: the value becomes 0
    CALL Values::Clear
    SCF
    RET
.endproc

;; Reads a number of a program's line.
;; In: HL = the text
;; Out: carry set, the value and HL = the text after it; A = 2, 10 or 16 for the number's base; or clear, HL = the text
;;   and DE = where the number would end
.proc ReadConstant
    PUSH HL
    CALL Read
    POP DE
    RET C
    EX DE,HL
    RET
.endproc

;; In: HL = the text
;; Out: carry = set and it is the value; HL = the text after it; A = the number's base; carry = clear if there is no
;;   number or it is too large
.proc Read
    LD D,0                              ; no sign
    LD A,[HL]
    CP '&'
    JR NZ,Decimal
    Based:
    CALL ReadBased
    EX DE,HL
    PUSH AF
    CALL Values::SetInteger
    POP AF
    EX DE,HL
    RET C
    RET Z
    JP Errors::Overflow
    Decimal:
    PUSH HL
    LD A,[HL]
    INC HL
    CP '.'                              ; a digit has to follow the point
    CALL Z,Statements::SkipBlanks
    CALL Helpers::IsDigit
    POP HL
    JR C,HasDigit
    LD A,[HL]
    XOR '.'
    RET NZ
    INC HL
    RET
    HasDigit:
    CALL Values::SetIntegerType
    PUSH DE
    LD BC,0                             ; B = the digits, and C = 1 and those after the point
    LD DE,Digits
    CALL ReadDigits
    CP '.'
    JR NZ,IsRead
    CALL SkipCharacter
    CALL Values::SetRealType            ; a number with a point is real
    INC C
    CALL ReadDigits
    DEC C
    IsRead:
.if MODEL = 464
    PUSH AF
    LD A,$FF
    LD [DE],A
    POP AF
.else
    EX DE,HL
    LD [HL],$FF
    EX DE,HL
.endif
    CALL ReadExponent
    POP DE
    LD E,A                              ; E = the exponent, D = the sign
    PUSH HL
    PUSH DE
    LD HL,Digits
    CALL ToBinary
    POP DE
.if MODEL = 464
    CALL Values::TestString             ; a small number without a point is an integer
.else
    CALL Values::IsString               ; a small number without a point is an integer
.endif
    JR NC,IsReal
    PUSH HL
    LD B,D
    CALL Numbers::TryInteger
    POP HL
    JR C,IsDone
    IsReal:
    LD A,D                              ; the sign
    LD C,[HL]                           ; its lowest byte
    INC HL
    CALL Math::FromFiveBytes
    LD A,E
    CALL Math::MultiplyByPowerOfTen
    EX DE,HL
    CALL Values::MakeReal
    CALL C,Math::Copy                   ; to the value
    IsDone:
    LD A,10
    POP HL
    RET C
    JP Errors::Overflow
.endproc

;; Skips a sign.
;; In: HL = the text
;; Out: D = $FF for a `-` and 0 without one; zero set if there was a sign; HL = the text after it; A = the character
;;   there without one
;; Keeps: BC, E, IX, IY
.proc ReadSign
    CALL Statements::SkipBlanks
    INC HL
    LD D,$FF
    CP '-'
    RET Z
    INC D
    CP '+'
    RET Z
    DEC HL
    RET
.endproc

;; Reads digits, which can have spaces between them.
;; In: HL = the text; DE = where they go; B = how many there are; C = 0 before the point
;; Out: HL = the text after them; A = the character that isn't a digit; DE, B and C changed
;; Keeps: IX, IY
.proc ReadDigits
    PUSH HL
    CALL Statements::SkipBlanks
    INC HL
    CALL Helpers::IsDigit
    JR C,IsDigit
    POP HL
    JP Helpers::ToUpper
    IsDigit:
    EX [SP],HL
    POP HL                              ; HL = the text after the digit
    SUB '0'
    LD [DE],A
    OR B
    JR Z,Count                          ; zeros at the start don't count
    LD A,B
    INC B
    CP 12                               ; only the first ones are kept
    JR NC,Count
    INC DE
    Count:
    LD A,C
    OR A
    JR Z,ReadDigits
    INC C
    JR ReadDigits
.endproc

;; Reads the exponent, and changes it for the digits after the point and for those that weren't kept.
;; In: A = the character; HL = the text; B = the number's digits, without zeros at the start; C = the digits after the
;;   point
;; Out: A = the exponent; HL = the text after it
;; Keeps: BC, IX, IY
.proc ReadExponent
    CP 'E'
    JR NZ,HasNone
    PUSH HL
    CALL SkipCharacter
    CALL ReadSign
    CALL Z,Statements::SkipBlanks
    CALL Helpers::IsDigit
    JR C,HasDigit
    POP HL
    HasNone:
    XOR A
    JR Combine
    HasDigit:
    EX [SP],HL
    POP HL
    CALL Values::SetRealType
    PUSH DE
    PUSH BC
    CALL ReadDecimal
    JR NC,IsLarge
    LD A,E
    SUB 100
    LD A,D
    SBC A,0
    LD A,E
    JR C,HasSize
    IsLarge:
    LD A,$7F
    HasSize:
    POP BC
    POP DE
    INC D
    JR NZ,Combine
    CPL
    INC A
    Combine:
    ADD A,$80
    LD E,A
    LD A,B
    SUB 12
    JR NC,CountsPlaces
    XOR A
    CountsPlaces:
    SUB C
    JR NC,Add
    ADD A,E
    JR C,IsLow
    XOR A
    IsLow:
    CP 1                                ; at least -127
    ADC A,$80
    RET
    Add:
    ADD A,E
    JR NC,IsNotHigh
    LD A,$FF
    IsNotHigh:
    SUB $80
    RET
.endproc

;; Goes to the next character that isn't a space, and over it.
;; Keeps: BC, DE, IX, IY
.proc SkipCharacter
    CALL Statements::SkipBlanks
    INC HL
    RET
.endproc

;; Makes a number of digits.
;; In: HL = the digits, with $FF after them
;; Out: HL = <Binary>, the number, low byte first
;; Keeps: IX, IY
.proc ToBinary
    EX DE,HL
    LD HL,Binary+5
    LD BC,5<<8|1                        ; C = how many bytes the number has
    Clear:
    DEC HL
    LD [HL],0
    DJNZ Clear
    LD A,[DE]
    CP $FF
    RET Z
    LD [HL],A
    NextDigit:
    LD HL,Binary
    INC DE
    LD A,[DE]
    CP $FF
    RET Z
    PUSH DE
    LD B,C
    LD D,0
    NextByte:
    PUSH HL
    LD E,[HL]
    LD H,D
    LD L,E                              ; a byte times 10, and the carry
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    LD E,A
    ADD HL,DE
    LD E,L
    LD A,H
    POP HL
    LD [HL],E
    INC HL
    DJNZ NextByte
    POP DE
    OR A
    JR Z,NextDigit
    LD [HL],A
    INC C
    JR NextDigit
.endproc

;; Reads the number of a line.
;; In: HL = the text
;; Out: carry set, DE = the number and HL = the text after it; or clear, HL = the text and DE = where the digits end,
;;   with zero set if there are none
;; Keeps: BC, IX, IY
.proc ReadLineNumber
    PUSH BC
    PUSH HL
    CALL ReadDecimal
    EX DE,HL
    CALL Values::SetInteger             ; the value too
    EX DE,HL
    POP BC
    JR NC,IsNone
    LD A,D
    OR E
    ADD A,$FF                           ; 0 isn't one
    JR C,IsNumber
    IsNone:
    LD D,B
    LD E,C
    EX DE,HL
    IsNumber:
    POP BC
    RET
.endproc

;; Reads a number after `&`, or `&X` or `&H`.
;; In: HL = the `&`
;; Out: carry, HL, A = as for <ReadInteger>
;; Keeps: IX, IY
.proc ReadBased
    INC HL
    CALL Statements::SkipBlanks
    CALL Helpers::ToUpper
    LD B,2
    CP 'X'
    JR Z,HasLetter
    LD B,16
    CP 'H'
    JR NZ,HasBase
    HasLetter:
    INC HL
    CALL Statements::SkipBlanks
    HasBase:
    JR ReadInteger
.endproc

;; Reads a whole number.
;; Keeps: IX, IY
.proc ReadDecimal
    LD B,10
    ; Falls into ReadInteger.
.endproc

;; Reads a whole number.
;; In: HL = the text; B = the base
;; Out: DE = the number; HL = the text after it; A = the base; carry set if it has at most 16 bits; otherwise zero set
;;   if there were no digits
;; Keeps: B, IX, IY
.proc ReadInteger
    EX DE,HL
    CALL ReadDigit
    LD H,0
    LD L,A
    JR NC,Return
    LD C,0
    Next:
    CALL ReadDigit
    JR NC,IsDone
    PUSH DE
    LD D,0
    LD E,A
    PUSH DE
    LD E,B
.if MODEL = 464
    CALL Math::MultiplyUnsigned
.else
    CALL Integers::MultiplyUnsigned
.endif
    POP DE
    JR C,IsLarge
    ADD HL,DE
    JR NC,WasAdded
    IsLarge:
    LD C,$FF
    WasAdded:
    POP DE
    JR Next
    IsDone:
    LD A,C
    CP 1
    Return:
    EX DE,HL
    LD A,B
    RET
.endproc

;; Reads a digit.
;; In: DE = the text; B = the base
;; Out: carry set, A = the digit and DE = the text after it; or clear, A = 0 and zero set
;; Keeps: BC, HL, IX, IY
.proc ReadDigit
    LD A,[DE]
    INC DE
    CALL Helpers::IsDigit
    JR C,IsNumeral
    CALL Helpers::ToUpper
    CP 'A'
    CCF
    JR NC,Test
    SUB 'A'-'9'-1
    IsNumeral:
    SUB '0'
    CP B
    Test:
    RET C
    DEC DE
    XOR A
    RET
.endproc

.endscope
