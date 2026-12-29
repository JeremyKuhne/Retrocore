; retrocore: style=strict

;; Floating point numbers.
;;
;; A number is three bytes with six decimal digits, the lowest first, and a byte with the exponent and the sign. While
;; the ROM works on two of them, the fourth byte is one more for the digits, and the exponents and signs are at
;; <FloatWork>.

;; Takes a number off the stack, leaves the one below it, and gets the exponents and signs of both.
;; Out: HL = the first number, which is still on the stack; DE = the second; B = the first's exponent; C = the second's
.proc UnpackNumbers
    LD BC,FloatWork+$0F
    XOR A
    NextByte:
    LD [BC],A
    DEC C
    JR NZ,NextByte
    LD HL,[StackEnd]
    LD DE,$10000-4
    DEC HL
    LD C,[HL]                           ; the second number's
    LD [HL],A
    ADD HL,DE
    INC HL
    LD [StackEnd],HL
    DEC HL
    LD B,[HL]                           ; the first number's
    LD [HL],A

    ; Bit 7 is the sign of the first number, and bit 6 that of the second.
    LD A,C
    RRCA
    XOR B
    AND ~FLOAT_NEGATIVE & $FF
    XOR B
    LD [FloatWork+FloatWorkspace::SIGNS],A
    RES 7,B
    RES 7,C
    LD [FloatWork+FloatWorkspace::EXPONENT],BC
    INC HL
    EX DE,HL
    ADD HL,DE
    RET
.endproc

;; Moves the digits of a number down, and rounds.
;; In: HL = the number; B = how many places
;; Keeps: DE
.proc ShiftRight
    LD A,9                              ; there are no more digits than this
    CP B
    JR NC,NextPlace
    LD B,A
    NextPlace:
    LD C,4
    INC HL
    INC HL
    INC HL
    XOR A
    NextByte:
    RRD
    DEC HL
    DEC C
    JR NZ,NextByte
    INC HL
    DJNZ NextPlace
    ADD A,$100-5                        ; carry = set if the last digit that came out is 5 or more
    PUSH HL
    Round:
    LD A,[HL]
    ADC A,B                             ; B = 0
    DAA
    LD [HL],A
    INC HL
    JR C,Round
    POP HL
    RET
.endproc

;; Subtracts the digits of a number from 0, for a sum with a negative number.
;; In: HL = the number
;; Keeps: BC, DE, HL
.proc NegateDigits
    PUSH BC
    PUSH HL
    LD B,4
    AND A
    NextByte:
    LD A,0
    SBC A,[HL]
    DAA
    LD [HL],A
    INC HL
    DJNZ NextByte
    POP HL
    POP BC
    RET
.endproc

;; Adds the digits of a number to another's.
;; In: HL = the number; DE = the one to add
;; Out: C = 1
;; Keeps: B, DE, HL
.proc AddDigits
    LD C,1
    ;; Adds the digits of a number to another's a number of times.
    ;; In: HL = the number; DE = the one to add; C = how many times, as two decimal digits
    ;; Keeps: BC, DE, HL
    AddTimes:
    PUSH HL
    PUSH DE
    PUSH BC                             ; C becomes binary: the first digit by 10, and the second
    LD A,C
    AND $0F
    LD B,A
    XOR C
    LD C,A
    RRCA
    RRCA
    ADD A,C                             ; by 4 and by 16
    RRCA                                ; by 10
    ADD A,B
    LD C,A
    LD B,4
    XOR A                               ; no carry from a lower byte
    NextByte:
    PUSH BC
    PUSH DE
    PUSH HL
    ADD A,[HL]
    DAA
    LD L,A                              ; HL = the sum, in decimal
    LD A,[DE]                           ; DE = the byte to add, doubled for each bit of C
    LD H,0
    LD D,H
    RL H
    AND A
    JR Z,ByteDone
    LD E,A
    NextBit:
    SRL C
    JR NC,Double
    LD A,L
    ADD A,E
    DAA
    LD L,A
    LD A,H
    ADC A,D
    DAA
    LD H,A
    Double:
    INC C
    DEC C
    JR Z,ByteDone                       ; there are no more bits
    LD A,E
    ADD A,A
    DAA
    LD E,A
    LD A,D
    ADC A,A
    DAA
    LD D,A
    JR NextBit
    ByteDone:
    EX DE,HL
    POP HL
    LD [HL],E
    LD A,D                              ; what goes to the next byte
    POP DE
    POP BC
    INC DE
    INC HL
    DJNZ NextByte
    POP BC
    POP DE
    POP HL
    RET
.endproc

    Header "F-", Load

;; `F-` ( float1 float2 -- difference ). Subtracts floating point numbers.
.proc FloatSubtract
    .word ListCode
    .word FloatNegate, MachineCode
    JR FloatAdd::Add
.endproc

    Header "F+", FloatSubtract

;; `F+` ( float1 float2 -- sum ). Adds floating point numbers.
.proc FloatAdd
    .word Add
    Add:
    CALL UnpackNumbers

    ; Move the number with the lower exponent down.
    LD A,C
    SUB B
    PUSH AF
    JR NC,HavePlaces
    EX DE,HL
    NEG
    LD [IX+FloatWorkspace::EXPONENT],B  ; the higher exponent is the result's
    HavePlaces:
    LD B,A
    CALL NZ,ShiftRight
    POP AF
    JR NC,Aligned
    EX DE,HL

    ; Negate the numbers with a sign.
    Aligned:
    LD B,2
    LD C,[IX+FloatWorkspace::SIGNS]
    NextNumber:
    RL C
    CALL C,NegateDigits
    EX DE,HL                            ; the other number
    DJNZ NextNumber
    CALL AddDigits

    ; A sum with $98 or more in its highest byte is negative.
    DEC DE                              ; the byte before the second number is the sum's highest
    LD A,[DE]
    ADD A,$100-$98
    RR B
    LD [IX+FloatWorkspace::SIGNS],B
    CALL NZ,NegateDigits

    ; Move the digits up by bytes, while the highest byte is 0.
    CheckHigh:
    LD A,[DE]
    AND A
    JR NZ,InPlace
    DEC [IX+FloatWorkspace::EXPONENT]
    DEC [IX+FloatWorkspace::EXPONENT]
    PUSH DE
    LD H,D
    LD L,E
    DEC HL
    LD BC,(3<<8)|$FF                    ; C is $FF so that `LDD` leaves B alone
    NextByte:
    OR [HL]
    LDD
    DJNZ NextByte
    EX DE,HL
    LD [HL],B                           ; the lowest byte
    POP DE
    JR NZ,CheckHigh
    JP [IY]                             ; the sum is 0
    InPlace:
    LD D,H
    LD E,L
    ;; Ends an operation: moves the digits down until six are left, and puts the exponent and the sign in place.
    ;; In: HL = the result's four bytes; DE = the number on the stack, where it goes
    Finish:
    PUSH DE
    LD BC,4
    LDIR
    POP HL
    DEC DE
    CheckOverflow:
    LD A,[DE]
    AND A
    JR Z,SetExponent
    CP $10                              ; two digits, or one
    SBC A,A
    INC A
    INC A
    LD B,A
    ADD A,[IX+FloatWorkspace::EXPONENT]
    LD [FloatWork+FloatWorkspace::EXPONENT],A
    CALL ShiftRight
    JR CheckOverflow
    SetExponent:
    LD A,[FloatWork+FloatWorkspace::EXPONENT]
    DEC A
    CP $BF                              ; 0, or below it
    INC A
    JR NC,Zero
    CP FLOAT_NEGATIVE                   ; larger than there is room for
    JR NC,Overflow
    LD B,A
    LD A,[FloatWork+FloatWorkspace::SIGNS]
    LD C,A
    RLA                                 ; bit 6 to bit 7, for the exclusive OR of the signs
    XOR C
    AND FLOAT_NEGATIVE
    XOR B
    LD [DE],A
    JP [IY]
    Overflow:
    RST $20
    .byte ErrorCode::OVERFLOW
    ;; Makes the result 0.
    ;; In: HL = the number
    Zero:
    LD BC,4<<8
    NextZero:
    LD [HL],C
    INC HL
    DJNZ NextZero
    JP [IY]
.endproc

    Header "F*", FloatAdd

;; `F*` ( float1 float2 -- product ). Multiplies floating point numbers.
.proc FloatMultiply
    .word Code
    Code:
    CALL UnpackNumbers
    XOR A                               ; is one of them 0?
    CP B
    SBC A,A
    AND C
    JR Z,FloatAdd::Zero
    PUSH HL
    LD BC,FloatWork+FloatWorkspace::SIGNS ; the byte before the product
    PUSH BC
    LD B,3
    NextPair:
    LD C,[HL]                           ; two digits of the first number
    INC HL
    EX [SP],HL                          ; HL = the product, a byte higher each time
    INC HL
    CALL AddDigits::AddTimes
    EX [SP],HL
    DJNZ NextPair
    LD BC,[FloatWork+FloatWorkspace::EXPONENT]
    LD A,B
    ADD A,C
    SUB FLOAT_BIAS+2
    LD [FloatWork+FloatWorkspace::EXPONENT],A
    POP HL                              ; the product's four highest bytes
    POP DE                              ; the first number, for the result
    JR FloatAdd::Finish
.endproc

    Header "F/", FloatMultiply

;; `F/` ( float1 float2 -- quotient ). Divides floating point numbers.
.proc FloatDivide
    .word Code
    Code:
    CALL UnpackNumbers
    XOR A
    CP B
    JR Z,FloatAdd::Zero                 ; 0 divided by something
    CP C                                ; a division by 0
    JR Z,FloatAdd::Overflow
    INC DE
    INC DE
    LD A,[DE]                           ; the divisor's two highest digits
    DEC DE
    DEC DE
    ADD A,1
    DAA
    EX AF,AF'                           ; for estimates of the quotient, which are never too large that way
    EX DE,HL
    CALL NegateDigits
    EX DE,HL
    PUSH HL
    LD DE,FloatWork+FloatWorkspace::REMAINDER
    LD BC,4
    LDIR
    EX DE,HL
    DEC HL
    LD B,5
    NextPair:
    PUSH DE

    ; Estimate two digits of the quotient, until the estimate is 0. Then go on a byte lower.
    LD A,[HL]
    DEC HL
    LD E,[HL]
    EX AF,AF'                           ; the divisor's highest digits and 1
    LD C,A
    EX AF,AF'
    INC C
    DEC C
    JR NZ,NotHundred
    LD E,A                              ; it is 100, so the estimate is the highest byte
    JR HaveEstimate
    NotHundred:
    PUSH BC
    LD B,2
    NextDigit:
    LD D,%00010000                      ; the bit that comes out after four turns
    NextBit:
    SLA E
    RLA
    RL D
    JR NC,NextBit
    INC D
    Subtract:
    SUB C
    DAA
    INC E
    JR NC,Subtract
    DEC D
    JR NZ,Subtract
    ADD A,C                             ; once too often
    DAA
    DEC E
    DJNZ NextDigit
    POP BC
    HaveEstimate:
    LD C,E
    POP DE
    INC C
    DEC C
    JR Z,NextPlace
    PUSH HL
    DEC HL
    DEC HL
    CALL AddDigits::AddTimes            ; the divisor is negated, so this subtracts

    ; Add the estimate to the quotient, five bytes below.
    PUSH DE
    LD DE,$10000-5
    ADD HL,DE
    LD DE,FloatWork+FloatWorkspace::ADDEND
    LD A,C
    LD [DE],A
    CALL AddDigits
    POP DE
    POP HL
    INC HL                              ; the same place again
    INC B
    NextPlace:
    DJNZ NextPair
    LD HL,[FloatWork+FloatWorkspace::EXPONENT]
    LD A,H
    SUB L
    ADD A,FLOAT_BIAS
    LD HL,FloatWork+FloatWorkspace::QUOTIENT
    LD B,A
    LD A,[FloatWork+FloatWorkspace::QUOTIENT+3]
    AND A
    JR NZ,HaveQuotient
    DEC B
    DEC B
    DEC HL
    HaveQuotient:
    LD [IX+FloatWorkspace::EXPONENT],B
    POP DE
    JP FloatAdd::Finish
.endproc

    Header "FNEGATE", FloatDivide

;; `FNEGATE` ( float -- -float ). Changes a number's sign, unless it is 0.
.proc FloatNegate
    .word Code
    Code:
    RST $18
    LD A,D
    AND A
    JR Z,Done
    XOR FLOAT_NEGATIVE
    Done:
    LD D,A
    RST $10
    JP [IY]
.endproc

    Header "INT", FloatNegate

;; `INT` ( float -- n ). Makes a floating point number an integer, towards 0.
.proc Integer
    .word Code
    Code:
    LD HL,[StackEnd]
    DEC HL                              ; the exponent
    LD DE,0
    NextDigit:
    LD A,[HL]
    RLCA                                ; the sign goes to bit 0, where it doesn't matter
    CP (FLOAT_BIAS+1)*2
    JR C,Done                           ; no digit is left before the point
    XOR A
    DEC HL
    CALL TakeDigit::ShiftIn
    INC HL
    EX DE,HL
    LD B,H                              ; DE * 10 + the digit
    LD C,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,BC
    ADD HL,HL
    LD C,A                              ; the digit
    LD B,0
    ADD HL,BC
    EX DE,HL
    JR NextDigit
    Done:
    DEC HL
    DEC HL

    ; The integer takes the lower cell's place, and the cell with the sign tells whether to negate it.
    LD [HL],D
    DEC HL
    LD [HL],E
    LD DE,ApplySign
    JP Next::Run
.endproc

    Header "UFLOAT", Integer

;; `UFLOAT` ( n -- float ). Makes an integer without a sign a floating point number.
.proc UnsignedFloat
    .word Code
    Code:
    RST $18
    EX DE,HL
    LD BC,16<<8
    LD D,C
    LD E,C

    ; C, D and E become the number's five decimal digits.
    NextBit:
    ADD HL,HL
    LD A,E
    ADC A,A
    DAA
    LD E,A
    LD A,D
    ADC A,A
    DAA
    LD D,A
    RL C
    DJNZ NextBit
    RST $10                             ; the four lowest digits
    LD D,FLOAT_BIAS+FLOAT_DIGITS
    LD E,C                              ; the first digit
    RST $10
    DEC HL
    DEC HL
    CALL Normalize
    JP [IY]
.endproc
