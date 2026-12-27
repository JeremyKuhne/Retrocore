; retrocore: style=strict

;; The arithmetic of integers, which the 464 has in its firmware.

.scope Integers

.if MODEL != 464

;; Splits an integer for printing it, as <Math::ToDecimal> does it for a real number.
;; In: HL = the integer
;; Out: HL = the integer without its sign; B = the sign in bit 7; C = 2, the number of bytes; E = 0, the exponent of 10
;; Keeps: D, IX, IY
.proc SplitInteger
    LD B,H
    CALL DropSign
    JR SetTwoBytes
.endproc

;; The same for an integer without a sign.
;; In: HL = the integer
;; Out: B = 0, the sign; C = 2, the number of bytes; E = 0, the exponent of 10
;; Keeps: A, F, D, HL, IX, IY
.proc SplitUnsigned
    LD B,0
    ; Falls into SetTwoBytes.
.endproc

;; Sets the number of bytes and the exponent for <SplitInteger>.
;; Out: C = 2; E = 0
;; Keeps: A, F, B, D, HL, IX, IY
.proc SetTwoBytes
    LD E,0
    LD C,2
    RET
.endproc

;; Gives an integer its sign.
;; In: HL = the integer without a sign; B = the sign in bit 7
;; Out: carry = set if it is from -32768 to 32767; HL = the integer
;; Keeps: BC, DE, IX, IY
.proc JoinInteger
    LD A,H
    OR A
    JP M,IsLarge
    OR B
    JP M,NegateInteger
    SCF
    RET
    IsLarge:
    XOR $80                             ; only -32768 is possible
    OR L
    RET NZ
    LD A,B
    SCF
    ADC A,A                             ; carry = set for a negative sign
    RET
.endproc

;; Adds two integers.
;; In: HL = one; DE = the other
;; Out: carry = set if the sum fits; HL = the sum
;; Keeps: BC, DE, IX, IY
.proc AddIntegers
    OR A
    ADC HL,DE
    SCF
    RET PO
    OR $FF
    RET
.endproc

;; Subtracts an integer the other way round.
;; In: HL = what is subtracted; DE = the integer to subtract from
;; Out: carry = set if the result fits; HL = the result; DE = what is subtracted
;; Keeps: BC, IX, IY
.proc SubtractIntegerFrom
    EX DE,HL
    ; Falls into SubtractIntegers.
.endproc

;; Subtracts an integer from another.
;; In: HL = the integer; DE = what is subtracted
;; Out: carry = set if the result fits; HL = the result
;; Keeps: BC, DE, IX, IY
.proc SubtractIntegers
    OR A
    SBC HL,DE
    SCF
    RET PO
    OR $FF
    RET
.endproc

;; Multiplies two integers.
;; In: HL = one; DE = the other
;; Out: carry = set if the product fits; HL = the product
;; Keeps: C, IX, IY
.proc MultiplyIntegers
    CALL DropSigns
    CALL MultiplyUnsigned
    JP NC,JoinInteger
    OR $FF
    RET
.endproc

;; Drops the signs of two integers.
;; In: HL = one; DE = the other
;; Out: HL, DE = the integers without signs; B = the sign of their product in bit 7
;; Keeps: C, IX, IY
.proc DropSigns
    LD A,H
    XOR D
    LD B,A
    EX DE,HL
    CALL DropSign
    EX DE,HL
    JP DropSign
.endproc

;; Multiplies two integers without signs.
;; In: HL = one; DE = the other
;; Out: carry = clear if the product is less than 65536; HL = the product
;; Keeps: BC, IX, IY
.proc MultiplyUnsigned
    LD A,H
    OR A
    JR Z,HasByte
    LD A,D
    OR A
    SCF
    RET NZ                              ; both are 256 or more
    EX DE,HL
    HasByte:
    OR L
    RET Z
    LD A,D
    OR E
    LD A,L
    LD L,E
    LD H,D                              ; A = the one below 256; DE and HL = the other
    RET Z                               ; the other one is 0
    CP 3
    JR C,ByOneOrTwo

    ; The bits come out of A from the highest one on, with a 1 after the last.
    SCF
    FindFirstBit:
    ADC A,A
    JR NC,FindFirstBit
    NextBit:
    ADD HL,HL
    RET C
    ADD A,A
    JR NC,TestLast
    ADD HL,DE
    RET C
    TestLast:
    CP $80                              ; only the 1 after the last bit is left
    JR NZ,NextBit
    RET
    ByOneOrTwo:
    CP 1
    RET Z
    ADD HL,HL
    RET
.endproc

;; Divides an integer by another, and drops the fraction.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set if the result fits; HL = the result; for a divisor of 0, carry = clear and zero = set
;; Keeps: C, IX, IY
.proc DivideIntegers
    CALL DivideWithoutSigns
    SetSign:
    JP C,JoinInteger
    RET
.endproc

;; Gives what is left of an integer divided by another. It has the sign of the first one.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set; HL = the result; for a divisor of 0, carry = clear and zero = set
;; Keeps: IX, IY
.proc Modulo
    LD C,H
    CALL DivideWithoutSigns
    EX DE,HL
    LD B,C
    JR DivideIntegers::SetSign
.endproc

;; Divides two integers without regard to their signs.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set if the divisor isn't 0; HL = the result; DE = what is left; B = the result's sign in bit 7
;; Keeps: C, IX, IY
.proc DivideWithoutSigns
    CALL DropSigns
    ; Falls into DivideUnsigned.
.endproc

;; Divides two integers without signs.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set, HL = the result, DE = what is left; for a divisor of 0, carry = clear and zero = set
;; Keeps: BC, IX, IY
.proc DivideUnsigned
    LD A,D
    OR E
    RET Z
    PUSH BC
    EX DE,HL
    LD B,1                              ; B counts the steps
    LD A,H
    OR A
    JR NZ,ShiftDivisor
    LD A,D
    CP L
    JR C,ShiftDivisor
    LD H,L                              ; a divisor that small moves up by a byte at once
    LD L,0
    LD B,9

    ; Shift the divisor to the left until it is more than the integer.
    ShiftDivisor:
    LD A,E
    SUB L
    LD A,D
    SBC A,H
    JR C,HasDivisor
    INC B
    ADD HL,HL
    JR NC,ShiftDivisor
    CCF
    HasDivisor:
    CCF                                 ; the divisor's bit 16
    LD A,B
    LD B,H                              ; BC = the divisor
    LD C,L
    LD HL,0
    JR Divide
    NextBit:
    RR B
    RR C
    EX DE,HL
    SBC HL,BC
    JR NC,HasBit
    ADD HL,BC                           ; the divisor didn't go into it
    HasBit:
    EX DE,HL
    CCF                                 ; the result's bit
    ADC HL,HL
    Divide:
    DEC A
    JR NZ,NextBit
    SCF
    POP BC
    RET
.endproc

;; Drops the sign of an integer.
;; In: HL = the integer
;; Out: HL = the integer without its sign
;; Keeps: BC, DE, IX, IY
.proc DropSign
    LD A,H
    OR A
    RET P
    ; Falls into NegateInteger.
.endproc

;; Changes the sign of an integer.
;; In: HL = the integer
;; Out: carry = set; clear for -32768, which has no opposite; HL = the result
;; Keeps: BC, DE, IX, IY
.proc NegateInteger
    XOR A
    SUB L
    LD L,A
    SBC A,H
    SUB L
    CP H
    LD H,A
    SCF                                 ; only 0 and $8000 are the same with the other sign
    RET NZ
    CP 1
    RET
.endproc

;; Gives the sign of an integer.
;; In: HL = the integer
;; Out: A = 1, 0 or -1, with minus and carry = set for -1, and zero = set for 0
;; Keeps: BC, DE, HL, IX, IY
.proc SignOfInteger
    LD A,H
    OR L
    RET Z
    LD A,H
    ADD A,A
    SBC A,A
    RET C
    INC A
    RET
.endproc

;; Compares two integers.
;; In: HL = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL, IX, IY
.proc CompareIntegers
    LD A,H
    XOR D
    LD A,H
    JP P,SameSigns
    ADD A,A                             ; different signs: a negative first one is less
    FromCarry:
    SBC A,A
    RET C
    INC A
    RET
    SameSigns:
    CP D
    JR NZ,FromCarry
    LD A,L
    SUB E
    JR NZ,FromCarry
    RET
.endproc

.endif

.endscope
