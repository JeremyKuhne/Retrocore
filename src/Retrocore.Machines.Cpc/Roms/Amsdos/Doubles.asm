; retrocore: style=strict

;; The C library's numbers in floating point.
;;
;; A double has 8 bytes: the sign in bit 7 of the first one, the exponent plus 64 in its other bits, and then the
;; number, the highest byte first. The number is less than 1, and the exponent is one of 256. 0 has the exponent -64.
;;
;; To calculate, a number is loaded into an accumulator: see the variables of this scope in `WorkArea.asm`. The first
;; one gets the result.

.scope Doubles continued

;; Loads a number of 4 bytes, 3 of them for the number, into the first accumulator. Nothing calls it.
;; In: HL = its address
;; Keeps: BC
.proc LoadFloat
    EX DE,HL
    LD HL,[First]
    PUSH BC
    LD A,[DE]
    LD [HL],A
    INC HL
    AND $7F
    SUB $40
    LD [HL],A
    INC HL
    LD [HL],0
    LD B,3
    Next:
    INC HL
    INC DE
    LD A,[DE]
    LD [HL],A
    DEC B
    JP NZ,Next
    LD B,5
    XOR A
    Clear:
    INC HL
    LD [HL],A
    DEC B
    JP NZ,Clear
    POP BC
    RET
.endproc

;; Loads the double after the CALL into the second accumulator.
;; In: SP = the stack, with the address of the double; the program goes on after it
;; Keeps: BC
.proc LoadSecondNext
    POP DE
    LD HL,8
    ADD HL,DE
    PUSH HL
    EX DE,HL
    ; Falls into LoadSecond.
.endproc

;; Loads a double into the second accumulator.
;; In: HL = its address
;; Keeps: BC
.proc LoadSecond
    EX DE,HL
    LD HL,[Second]
    JP Load
.endproc

;; Loads the double after the CALL into the first accumulator.
;; In: SP = the stack, with the address of the double; the program goes on after it
;; Keeps: BC
.proc LoadFirstNext
    POP DE
    LD HL,8
    ADD HL,DE
    PUSH HL
    EX DE,HL
    ; Falls into LoadFirst.
.endproc

;; Loads a double into the first accumulator.
;; In: HL = its address
;; Keeps: BC
.proc LoadFirst
    EX DE,HL
    LD HL,[First]
    ; Falls into Load.
.endproc

;; Loads a double into an accumulator.
;; In: DE = its address; HL = the accumulator
;; Keeps: BC
.proc Load
    PUSH BC
    LD A,[DE]
    LD [HL],A
    INC HL
    AND $7F
    SUB $40
    LD [HL],A
    INC HL
    LD [HL],0                           ; no carry
    LD B,7
    Next:
    INC HL
    INC DE
    LD A,[DE]
    LD [HL],A
    DEC B
    JP NZ,Next
    INC HL
    LD [HL],0                           ; nothing to round
    POP BC
    RET
.endproc

;; Rounds the first accumulator, and stores it.
;; In: HL = the address for the double
;; Keeps: BC
.proc Store
    PUSH BC
    PUSH HL
    CALL RoundFirst
    POP DE
    LD HL,[First]
    LD A,[HL]
    AND $80
    LD B,A
    INC HL
    LD A,[HL]
    ADD A,$40
    AND $7F
    OR B
    LD [DE],A
    INC HL
    LD B,7
    Next:
    INC DE
    INC HL
    LD A,[HL]
    LD [DE],A
    DEC B
    JP NZ,Next
    POP BC
    RET
.endproc

;; Rounds the first accumulator, and pushes it as a double.
;; Out: SP = the stack, with the 8 bytes
;; Keeps: BC
.proc Push
    POP HL
    LD [StackReturn],HL
    CALL RoundFirst
    LD HL,[First]
    LD DE,9
    ADD HL,DE
    LD D,[HL]
    DEC HL
    LD E,[HL]
    DEC HL
    PUSH DE
    LD D,[HL]
    DEC HL
    LD E,[HL]
    DEC HL
    PUSH DE
    LD D,[HL]
    DEC HL
    LD E,[HL]
    DEC HL
    PUSH DE
    LD D,[HL]
    DEC HL
    DEC HL
    LD A,[HL]
    ADD A,$40
    AND $7F
    LD E,A
    DEC HL
    LD A,[HL]
    AND $80
    OR E
    LD E,A
    PUSH DE
    LD HL,[StackReturn]
    JP [HL]
.endproc

;; Pops a double into the second accumulator.
;; In: SP = the stack, with the return address and the 8 bytes
;; Keeps: BC
.proc Pop
    POP HL
    LD [StackReturn],HL
    LD HL,[Second]
    POP DE
    LD [HL],E
    INC HL
    LD A,E
    AND $7F
    SUB $40
    LD [HL],A
    INC HL
    LD [HL],0
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],0
    LD HL,[StackReturn]
    JP [HL]
.endproc

;; Exchanges the accumulators.
;; Keeps: A, F, BC
.proc Swap
    LD HL,[Second]
    EX DE,HL
    LD HL,[First]
    LD [Second],HL
    EX DE,HL
    LD [First],HL
    RET
.endproc

;; Changes the sign of the first accumulator.
;; Keeps: BC, DE
.proc Negate
    LD HL,[First]
    LD A,[HL]
    XOR $80
    LD [HL],A
    RET
.endproc

;; Tells if the first accumulator isn't 0.
;; Out: HL, DE = 1 if it isn't, or 0; zero = set for 0
;; Keeps: BC
.proc IsNotZero
    LD HL,[First]
    INC HL
    LD A,[HL]
    CP ZERO_EXPONENT
    JP NZ,CLibrary::GiveTrue
    JP CLibrary::GiveFalse
.endproc

;; Ends <Compare>: the first number is lower.
;; In: SP = the stack, with BC of the caller
;; Out: A = $FF; S = set; zero = clear
.proc Lower
    XOR A
    DEC A
    POP BC
    RET
.endproc

;; Ends <Compare>: the first number is higher.
;; In: SP = the stack, with BC of the caller
;; Out: A = 1; S = clear; zero = clear
.proc Higher
    XOR A
    INC A
    POP BC
    RET
.endproc

;; Compares the accumulators.
;; Out: negative = set if the first one is lower; zero = set if they are the same
;; Keeps: BC
.proc Compare
    PUSH BC
    LD HL,[First]
    EX DE,HL
    LD HL,[Second]
    LD A,[DE]
    OR A
    JP M,Negative
    XOR [HL]
    JP M,Higher                         ; only the second one is negative
    JP CompareSizes
    Negative:
    XOR [HL]
    JP M,Lower                          ; only the first one is negative
    EX DE,HL                            ; the one that is further from 0 is the lower one
    CompareSizes:
    INC HL
    INC DE
    LD A,[DE]
    CP [HL]
    JP M,Lower
    JP NZ,Higher
    LD B,9                              ; the carry, the number and the byte for rounding
    Next:
    INC HL
    INC DE
    LD A,[DE]
    CP [HL]
    JP C,Lower
    JP NZ,Higher
    DEC B
    JP NZ,Next
    XOR A
    POP BC
    RET
.endproc

;; Subtracts the second accumulator from the first one.
;; Out: First = the difference; the second accumulator is changed
;; Keeps: BC
.proc Subtract
    LD HL,[Second]
    LD A,[HL]
    XOR $80
    LD [HL],A
    ; Falls into Add.
.endproc

;; Adds the second accumulator to the first one.
;; Out: First = the sum; the second accumulator is changed
;; Keeps: BC
.proc Add
    PUSH BC
    LD HL,[First]
    LD DE,11
    ADD HL,DE
    LD B,7
    XOR A
    ClearFirst:
    LD [HL],A
    INC HL
    DEC B
    JP NZ,ClearFirst
    LD HL,[Second]
    LD DE,11
    ADD HL,DE
    LD B,7
    ClearSecond:
    LD [HL],A
    INC HL
    DEC B
    JP NZ,ClearSecond
    LD HL,[First]
    EX DE,HL
    LD HL,[Second]
    INC HL
    INC DE
    LD A,[DE]
    SUB [HL]
    JP P,Order                          ; A = the difference of the exponents
    EX DE,HL
    CPL
    INC A
    Order:
    DEC DE
    DEC HL
    LD [Second],HL                      ; the smaller number
    EX DE,HL
    LD [First],HL
    CP 9
    JP NC,Normalize                     ; the smaller one is too small to count
    LD C,A
    PUSH HL
    PUSH DE
    ADD A,9
    LD E,A
    LD D,0
    ADD HL,DE
    LD [AlignedEnd],HL
    POP DE
    LD HL,9
    ADD HL,DE
    LD [SmallerEnd],HL
    POP HL
    EX DE,HL
    LD A,[DE]
    XOR [HL]
    JP P,AddBytes                       ; the signs are the same
    LD A,[DE]
    OR A
    JP M,FromSmaller                    ; the larger one is negative

    ; The larger number less the smaller one.
    LD B,7
    LD HL,[AlignedEnd]
    EX DE,HL
    LD HL,[SmallerEnd]
    NextByte:
    LD A,[DE]
    SBC A,[HL]
    LD [DE],A
    DEC DE
    DEC HL
    DEC B
    JP NZ,NextByte
    NextHigh:
    LD A,[DE]
    SBC A,0
    LD [DE],A
    DEC DE
    DEC C                               ; C = the bytes of the larger number before the smaller one's
    JP P,NextHigh
    EX DE,HL
    JP TestSign

    ; The smaller number less the size of the larger one.
    FromSmaller:
    LD B,7
    LD HL,[SmallerEnd]
    EX DE,HL
    LD HL,[AlignedEnd]
    NextOther:
    LD A,[DE]
    SBC A,[HL]
    LD [HL],A
    DEC DE
    DEC HL
    DEC B
    JP NZ,NextOther
    NextLeft:
    LD A,0
    SBC A,[HL]
    LD [HL],A
    DEC HL
    DEC C
    JP P,NextLeft
    TestSign:
    INC HL
    LD A,[HL]
    OR A
    LD A,1                              ; positive: only bit 7 counts
    JP P,SetSign
    LD DE,15
    ADD HL,DE
    NextNegated:
    LD A,0
    SBC A,[HL]
    LD [HL],A
    DEC HL
    DEC E
    JP P,NextNegated
    LD A,$81
    SetSign:
    LD HL,[First]
    LD [HL],A
    JP Normalize
    AddBytes:
    LD B,7
    LD HL,[AlignedEnd]
    EX DE,HL
    LD HL,[SmallerEnd]
    NextSum:
    LD A,[DE]
    ADC A,[HL]
    LD [DE],A
    DEC DE
    DEC HL
    DEC B
    JP NZ,NextSum
    NextCarry:
    LD A,[DE]
    ADC A,0
    LD [DE],A
    DEC DE
    DEC C
    JP P,NextCarry
    JP Normalize
.endproc

;; Divides the first accumulator by the second one.
;; Out: First = the quotient, or the largest number if the divisor is 0
;; Keeps: BC
.proc Divide
    PUSH BC
    LD HL,[First]
    EX DE,HL
    LD HL,[Second]
    LD A,[DE]
    XOR [HL]                            ; the sign
    LD [DE],A
    INC HL
    INC DE
    LD A,[DE]
    SUB [HL]
    LD C,A                              ; C = the exponent
    PUSH DE
    PUSH HL
    LD A,[HL]
    CP ZERO_EXPONENT
    JP NZ,CompareNumbers
    POP HL
    POP HL
    JP SetLargest
    CompareNumbers:
    INC DE
    INC HL
    LD B,8
    NextByte:
    INC DE
    INC HL
    LD A,[DE]
    CP [HL]
    JP NZ,Different
    DEC B
    JP NZ,NextByte

    ; The numbers are the same but for the exponent: the result is a power of 256.
    POP HL
    POP HL
    INC C
    LD [HL],C
    INC HL
    LD [HL],0
    INC HL
    LD [HL],1
    LD B,8
    XOR A
    JP ClearRest
    Different:
    POP DE
    POP HL
    LD [HL],C
    JP C,CopyRest                       ; the dividend's number is lower, so that the quotient is less than 1
    INC C
    LD [HL],C
    DEC HL
    CopyRest:
    PUSH DE
    LD DE,9
    ADD HL,DE
    LD B,8
    LD DE,Rest
    NextOfRest:
    LD A,[HL]
    LD [DE],A
    DEC HL
    INC DE
    DEC B
    JP NZ,NextOfRest
    POP HL
    LD DE,9
    ADD HL,DE
    LD B,8
    LD DE,Factor
    NextOfDivisor:
    LD A,[HL]
    LD [DE],A
    DEC HL
    INC DE
    DEC B
    JP NZ,NextOfDivisor
    LD B,8
    LD HL,Product
    XOR A
    NextOfQuotient:
    LD [HL],A
    INC HL
    DEC B
    JP NZ,NextOfQuotient
    LD A,64
    LD [BitCount],A

    ; Each step gives a bit. After a subtraction that went below 0 the next step adds instead.
    NextBit:
    LD HL,Product
    LD B,16
    OR A
    Shift:
    LD A,[HL]
    ADC A,A
    LD [HL],A
    INC HL
    DEC B
    JP NZ,Shift
    SBC A,A
    AND 1                               ; the bit that leaves the remainder
    LD C,A
    LD B,8
    LD DE,Rest
    LD HL,Factor
    OR A
    NextDifference:
    LD A,[DE]
    SBC A,[HL]
    LD [DE],A
    INC DE
    INC HL
    DEC B
    JP NZ,NextDifference
    LD A,C
    SBC A,0
    JP NZ,GotZero                       ; below 0
    GotOne:
    LD HL,Product
    INC [HL]
    LD HL,BitCount
    DEC [HL]
    JP NZ,NextBit                       ; the quotient has another bit
    JP Finish
    GotZero:
    LD HL,BitCount
    DEC [HL]
    JP Z,Finish
    LD HL,Product
    LD B,16
    OR A
    ShiftToo:
    LD A,[HL]
    ADC A,A
    LD [HL],A
    INC HL
    DEC B
    JP NZ,ShiftToo
    SBC A,A
    LD C,A
    LD B,8
    LD DE,Rest
    LD HL,Factor
    OR A
    NextSum:
    LD A,[DE]
    ADC A,[HL]
    LD [DE],A
    INC DE
    INC HL
    DEC B
    JP NZ,NextSum
    LD A,C
    ADC A,0
    JP NZ,GotZero
    JP GotOne
    Finish:
    LD HL,[First]
    LD DE,12
    ADD HL,DE
    LD [HL],0
    DEC HL
    LD [HL],0
    LD DE,Product
    LD B,8
    NextResult:
    DEC HL
    LD A,[DE]
    LD [HL],A
    INC DE
    DEC B
    JP NZ,NextResult
    JP Normalize
.endproc

;; Multiplies the accumulators.
;; Out: First = the product
;; Keeps: BC
.proc Multiply
    PUSH BC
    LD HL,[First]
    EX DE,HL
    LD HL,[Second]
    LD A,[DE]
    XOR [HL]                            ; the sign
    LD [DE],A
    INC HL
    INC DE
    LD A,[DE]
    CP ZERO_EXPONENT
    JP Z,SetZero
    ADD A,[HL]                          ; the exponent
    LD [DE],A
    LD A,[HL]
    CP ZERO_EXPONENT
    JP Z,SetZero
    PUSH DE
    LD DE,9
    ADD HL,DE
    LD B,8
    LD DE,Factor
    NextOfFactor:
    LD A,[HL]
    LD [DE],A
    DEC HL
    INC DE
    DEC B
    JP NZ,NextOfFactor
    POP HL
    LD DE,9
    ADD HL,DE
    LD B,8
    LD DE,Rest
    NextOfRest:
    LD A,[HL]
    LD [DE],A
    DEC HL
    INC DE
    DEC B
    JP NZ,NextOfRest
    LD B,8
    LD HL,Product
    XOR A
    NextOfProduct:
    LD [HL],A
    INC HL
    DEC B
    JP NZ,NextOfProduct
    LD A,64
    LD [BitCount],A
    NextBit:
    LD HL,Product
    LD B,16
    OR A
    Shift:
    LD A,[HL]
    ADC A,A
    LD [HL],A
    INC HL
    DEC B
    JP NZ,Shift
    JP NC,Count                         ; the bit of the factor in <Rest> is 0
    LD B,8
    LD DE,Product
    LD HL,Factor
    OR A
    NextSum:
    LD A,[DE]
    ADC A,[HL]
    LD [DE],A
    INC DE
    INC HL
    DEC B
    JP NZ,NextSum
    LD B,8
    NextCarry:
    LD A,[DE]
    ADC A,0
    LD [DE],A
    JP NC,Count
    INC DE
    DEC B
    JP NZ,NextCarry
    Count:
    LD HL,BitCount
    DEC [HL]
    JP NZ,NextBit
    LD HL,[First]
    LD DE,12
    ADD HL,DE
    LD DE,Product+6                     ; the higher bytes of the product
    LD B,10
    NextResult:
    LD A,[DE]
    LD [HL],A
    INC DE
    DEC HL
    DEC B
    JP NZ,NextResult
    JP Normalize
.endproc

;; Tells if the first accumulator is equal to the second one.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
.proc IsEqual
    CALL Compare
    JP Z,CLibrary::GiveTrue
    JP CLibrary::GiveFalse
.endproc

;; Tells if the first accumulator isn't equal to the second one.
;; Out: HL, DE = 1 if it isn't, or 0; zero = set for 0
.proc IsNotEqual
    CALL Compare
    JP Z,CLibrary::GiveFalse
    JP CLibrary::GiveTrue
.endproc

;; Tells if the first accumulator is lower than the second one.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
.proc IsLower
    CALL Compare
    JP M,CLibrary::GiveTrue
    JP CLibrary::GiveFalse
.endproc

;; Tells if the first accumulator is lower than the second one, or equal to it.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
.proc IsNotHigher
    CALL Compare
    JP M,CLibrary::GiveTrue
    JP Z,CLibrary::GiveTrue
    JP CLibrary::GiveFalse
.endproc

;; Tells if the first accumulator is higher than the second one, or equal to it.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
.proc IsNotLower
    CALL Compare
    JP M,CLibrary::GiveFalse
    JP CLibrary::GiveTrue
.endproc

;; Tells if the first accumulator is higher than the second one.
;; Out: HL, DE = 1 if it is, or 0; zero = set for 0
.proc IsHigher
    CALL Compare
    JP M,CLibrary::GiveFalse
    JP Z,CLibrary::GiveFalse
    JP CLibrary::GiveTrue
.endproc

;; Makes a whole number without a sign a double.
;; In: HL = the number
;; Out: First = the number
;; Keeps: BC
.proc FromUnsigned
    PUSH BC
    LD A,H
    OR L
    JP Z,SetZero
    EX DE,HL
    LD B,0
    JP FromInteger::Set
.endproc

;; Makes a whole number a double.
;; In: HL = the number, with a sign
;; Out: First = the number
;; Keeps: BC
.proc FromInteger
    PUSH BC
    LD A,H
    OR L
    JP Z,SetZero
    EX DE,HL
    LD B,0
    LD A,D
    OR A
    JP P,Set
    CPL
    LD D,A
    LD A,E
    CPL
    LD E,A
    INC DE
    LD B,$80
    Set:
    LD HL,[First]
    LD [HL],B
    INC HL
    LD A,D
    OR A
    JP NZ,TwoBytes
    LD [HL],1                           ; one byte
    INC HL
    LD [HL],0
    INC HL
    LD [HL],E
    LD B,7
    XOR A
    JP Clear
    TwoBytes:
    LD [HL],2
    INC HL
    LD [HL],0
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    LD B,6
    XOR A
    Clear:
    INC HL
    LD [HL],A
    DEC B
    JP NZ,Clear
    JP PopBc
.endproc

;; Rounds the first accumulator to its 7 bytes. If exactly half of the last place is left, the number becomes an odd
;; one.
;; Keeps: BC
.proc RoundFirst
    LD HL,[First]
    LD DE,10
    ADD HL,DE
    LD A,[HL]
    CP $80
    RET C
    JP NZ,Up
    DEC HL
    LD A,[HL]
    OR 1
    LD [HL],A
    RET
    Up:
    PUSH BC
    LD BC,8<<8                          ; C = 0, to add only the carry
    SCF
    Next:
    DEC HL
    LD A,[HL]
    ADC A,C
    LD [HL],A
    DEC B
    JP NZ,Next
    OR A
    JP NZ,Normalize                     ; there was a carry into the byte before
    POP BC
    RET
.endproc

;; Moves the number in the first accumulator so that its first byte isn't 0, and sets the exponent.
;; In: SP = the stack, with BC of the caller
;; Out: First = the number, or what <SetZero>, <SetSmallest> or <SetLargest> give
.proc Normalize
    LD HL,[First]
    INC HL
    LD A,[HL]
    LD D,H
    LD E,L
    INC HL
    LD C,A
    XOR A
    CP [HL]
    JP NZ,MoveRight                     ; a carry
    LD B,8
    Next:
    INC HL
    CP [HL]
    JP NZ,MoveLeft
    DEC C
    DEC B
    JP NZ,Next
    ; Falls into SetZero.
.endproc

;; Makes the first accumulator 0.
;; In: SP = the stack, with BC of the caller
.proc SetZero
    XOR A
    LD HL,[First]
    LD B,10
    LD [HL],A
    INC HL
    LD [HL],ZERO_EXPONENT
    ; Falls into ClearRest.
.endproc

;; Clears the bytes that follow in an accumulator.
;; In: HL = the byte before them; B = how many; A = 0; BC of the caller on the stack
.proc ClearRest
    INC HL
    LD [HL],A
    DEC B
    JP NZ,ClearRest
    POP BC
    RET
.endproc

;; Goes on with <Normalize>: moves the number to the left, over bytes that are 0.
;; In: DE = the exponent's address; HL = the first byte that isn't 0; C = the new exponent; B = 8 less the number of
;;   bytes to move over; BC of the caller on the stack
.proc MoveLeft
    LD A,8
    SUB B
    LD B,A
    JP Z,TestExponent
    DEC HL
    LD A,C
    LD [DE],A
    PUSH DE
    INC DE
    LD A,15
    SUB B
    LD C,A
    Next:
    LD A,[HL]
    LD [DE],A
    INC DE
    INC HL
    DEC C
    JP NZ,Next
    XOR A
    Clear:
    LD [DE],A
    INC DE
    DEC B
    JP NZ,Clear
    POP DE
    ; Falls into TestExponent.
.endproc

;; Goes on with <Normalize>: tests if the exponent is one that a double can have.
;; In: DE = the exponent's address; BC of the caller on the stack
.proc TestExponent
    LD A,[DE]
    OR A
    JP M,Negative
    CP 64
    JP C,PopBc
    JP SetLargest
    Negative:
    CP ZERO_EXPONENT+1
    JP C,SetSmallest
    ; Falls into PopBc.
.endproc

;; Ends a routine that has pushed BC.
;; In: SP = the stack, with BC of the caller
.proc PopBc
    POP BC
    RET
.endproc

;; Goes on with <Normalize>: makes space for a carry.
;; In: DE = the exponent's address; C = the exponent; BC of the caller on the stack
.proc MoveRight
    INC C
    LD A,C
    LD [DE],A
    LD B,15
    PUSH DE
    LD HL,16
    ADD HL,DE
    LD D,H
    LD E,L
    Next:
    DEC DE
    LD A,[DE]
    LD [HL],A
    DEC HL
    DEC B
    JP NZ,Next
    LD [HL],0
    POP DE
    JP TestExponent
.endproc

;; Makes the size of the first accumulator the smallest one that isn't 0. The sign stays.
;; In: SP = the stack, with BC of the caller
.proc SetSmallest
    XOR A
    LD HL,[First]
    INC HL
    LD [HL],ZERO_EXPONENT+1
    INC HL
    LD [HL],A
    INC HL
    LD [HL],1
    LD B,8
    JP ClearRest
.endproc

;; Makes the size of the first accumulator the largest one. The sign stays.
;; In: SP = the stack, with BC of the caller
.proc SetLargest
    LD HL,[First]
    INC HL
    LD [HL],63
    INC HL
    LD [HL],0
    LD A,$FF
    LD B,7
    Next:
    INC HL
    LD [HL],A
    DEC B
    JP NZ,Next
    INC HL
    LD [HL],0
    POP BC
    RET
.endproc

;; Makes a long number a double. Nothing calls it.
;; In: LongPointer = the address of its 4 bytes
;; Out: First = the number
.proc FromLong
    PUSH BC
    LD HL,[First]
    LD [HL],0
    INC HL
    LD [HL],3                           ; the exponent for 4 bytes with the carry's
    LD DE,4
    ADD HL,DE
    LD E,L
    LD D,H
    LD B,5
    XOR A
    Next:
    INC HL
    LD [HL],A
    DEC B
    JP NZ,Next
    LD B,4
    LD HL,[LongPointer]
    INC HL
    INC HL
    INC HL
    LD A,[HL]                           ; the highest byte
    LD HL,[LongPointer]
    OR A
    JP P,NextPositive
    NextNegative:
    LD A,0
    SBC A,[HL]
    LD [DE],A
    INC HL
    DEC DE
    DEC B
    JP NZ,NextNegative
    DEC DE
    LD A,$80
    LD [DE],A
    JP Normalize
    NextPositive:
    LD A,[HL]
    LD [DE],A
    INC HL
    DEC DE
    DEC B
    JP NZ,NextPositive
    JP Normalize
.endproc

;; Makes the whole part of the first accumulator a long number. From 2^32 on the result should be the largest or the
;; lowest number, but its bytes are in the wrong order. Others that are too large give the wrong sign. Nothing calls
;; it.
;; In: LongPointer = where the 4 bytes go
.proc ToLong
    PUSH BC
    LD HL,[LongPointer]
    LD D,H
    LD E,L
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    LD HL,[First]
    LD C,[HL]
    INC HL
    LD A,[HL]
    OR A
    JP Z,PopBc                          ; less than 1
    JP M,PopBc
    CP 5
    JP NC,TooLarge
    LD B,A
    INC HL
    ADD A,L
    LD L,A
    JP NC,Next
    INC H
    Next:
    LD A,[HL]
    LD [DE],A
    INC DE
    DEC HL
    DEC B
    JP NZ,Next
    LD A,C
    OR A
    JP P,PopBc
    LD B,4
    LD HL,[LongPointer]
    NextNegated:
    LD A,0
    SBC A,[HL]
    LD [HL],A
    INC HL
    DEC B
    JP NZ,NextNegated
    JP PopBc
    TooLarge:
    EX DE,HL
    LD A,C
    OR A
    JP M,TooLow
    LD [HL],$7F                         ; 127 and three times 255, from the lowest byte on
    INC HL
    LD [HL],$FF
    INC HL
    LD [HL],$FF
    INC HL
    LD [HL],$FF
    JP ToWord::Done
    TooLow:
    LD [HL],$80
    INC HL
    LD [HL],0
    INC HL
    LD [HL],0
    INC HL
    LD [HL],0
    JP ToWord::Done
.endproc

;; Makes the whole part of the first accumulator a number without a sign.
;; Out: HL = the number, or 65535 if it is too large
;; Keeps: BC
.proc ToUnsigned
    PUSH BC
    LD C,0                              ; no sign
    JP ToWord
.endproc

;; Makes the whole part of the first accumulator a number with a sign.
;; Out: HL = the number, or 32767 or -32768 from 65536 on. Others that are too large give the wrong sign
;; Keeps: BC
.proc ToInteger
    PUSH BC
    LD C,1                              ; a sign
    ; Falls into ToWord.
.endproc

;; Makes the whole part of the first accumulator a number.
;; In: C = 0 for a number without a sign; BC of the caller on the stack
;; Out: HL = the number
.proc ToWord
    LD HL,[First]
    LD B,[HL]                           ; B = the sign
    INC HL
    LD A,[HL]
    OR A
    JP Z,Small
    JP P,TestSize
    Small:
    LD HL,0
    JP PopBc
    TestSize:
    CP 3
    JP NC,TooLarge
    INC HL
    ADD A,L
    LD L,A
    JP NC,Get
    INC H
    Get:
    LD E,[HL]
    DEC HL                              ; the byte before it: 0 or the high byte
    LD D,[HL]
    EX DE,HL
    LD A,C
    OR A
    JP Z,PopBc
    LD A,B
    OR A
    JP P,PopBc
    LD A,H
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    INC HL
    JP PopBc
    TooLarge:
    LD A,C
    OR A
    JP NZ,WithSign
    LD HL,$FFFF
    JP Done
    WithSign:
    LD A,B
    OR A
    JP M,TooLow
    LD HL,$7FFF
    JP Done
    TooLow:
    LD HL,$8000
    Done:
    POP BC
    RET
.endproc

;; Half of the last place for 1 to 17 digits of a number from 1 up to 10: 0.5, 0.05 and so on.
Halves:
    .byte $40, $80, $00, $00, $00, $00, $00, $00 ; 0.5
    .byte $40, $0C, $CC, $CC, $CC, $CC, $CC, $CD ; 0.05
    .byte $40, $01, $47, $AE, $14, $7A, $E1, $48 ; 0.005
    .byte $3F, $20, $C4, $9B, $A5, $E3, $54, $00 ; 0.0005
    .byte $3F, $03, $46, $DC, $5D, $63, $88, $66 ; 5e-05
    .byte $3E, $53, $E2, $D6, $23, $8D, $A3, $CD ; 5e-06
    .byte $3E, $08, $63, $7B, $D0, $5A, $F6, $C8 ; 5e-07
    .byte $3D, $D6, $BF, $94, $D5, $E5, $7A, $66 ; 5e-08
    .byte $3D, $15, $79, $8E, $E2, $30, $8C, $3D ; 5e-09
    .byte $3D, $02, $25, $C1, $7D, $04, $DA, $D3 ; 5e-10
    .byte $3C, $36, $F9, $BF, $B3, $AF, $7B, $80 ; 5e-11
    .byte $3C, $05, $7F, $5F, $F8, $5E, $59, $26 ; 5e-12
    .byte $3B, $8C, $BC, $CC, $09, $6F, $50, $9A ; 5e-13
    .byte $3B, $0E, $12, $E1, $34, $24, $BB, $43 ; 5e-14
    .byte $3B, $01, $68, $49, $B8, $6A, $12, $BA ; 5e-15
    .byte $3A, $24, $07, $5F, $3D, $CE, $AC, $33 ; 5e-16
    .byte $3A, $03, $9A, $56, $52, $FB, $11, $38 ; 5e-17

;; Makes a double text, with up to 15 digits. Below 0.1, but for 0, and from 1E15 on it gets an exponent.
;; In: SP = the stack, which after the return address has the double, where the text goes
;; Out: HL = the last byte of the text, 0
.proc ToText
    PUSH BC
    LD HL,12                            ; the second argument
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [TextNext],HL
    LD HL,4                             ; the first one
    ADD HL,SP
    CALL LoadFirst
    LD HL,15
    LD [DigitCount],HL
    LD HL,[First]
    LD A,[HL]
    OR A
    JP P,TestZero
    CALL Negate
    LD HL,[TextNext]
    LD [HL],'-'
    INC HL
    LD [TextNext],HL
    TestZero:
    LD BC,0                             ; BC = the exponent of 10
    CALL IsNotZero
    JP Z,RoundDigits
    CALL LoadSecondNext
    .byte $41, $0A, $00, $00, $00, $00, $00, $00 ; 10
    LD HL,[First]
    INC HL
    LD A,[HL]
    CP 1
    JP M,MultiplyByTen                  ; less than 1
    JP Z,TestTen                        ; less than 256
    CP 2
    JP NZ,Large
    INC HL
    INC HL
    LD A,[HL]
    CP $27
    JP C,DivideByTen                    ; less than 9984

    ; A large number: multiplies 1 divided by it, because that is faster and more exact than to divide often.
    Large:
    CALL Invert
    CALL LoadSecondNext
    .byte $40, $19, $99, $99, $99, $99, $99, $9A ; 0.1
    NextLarge:
    CALL TimesTen
    INC BC
    CALL IsLower
    JP NZ,NextLarge
    CALL Invert                         ; the number again, now from 1 to 10 or a bit more
    LD HL,[First]
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    CP 10
    JP C,RoundDigits
    DEC BC                              ; 10 or more should be divided instead, but no number seems to come here
    CALL TimesTen
    JP RoundDigits
    DivideMore:
    LD HL,[First]
    INC HL
    LD A,[HL]
    CP 1
    JP NZ,DivideByTen
    TestTen:
    INC HL
    INC HL
    LD A,[HL]
    CP 10
    JP C,RoundDigits
    DivideByTen:
    CALL Divide
    INC BC
    JP DivideMore
    TestOne:
    LD HL,[First]
    INC HL
    LD A,[HL]
    CP 1
    JP P,RoundDigits
    MultiplyByTen:
    CALL TimesTen
    DEC BC
    JP TestOne

    ; The number is 0, or from 1 up to 10. Adds half of the last digit.
    RoundDigits:
    LD HL,[DigitCount]
    DEC HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD DE,Halves
    ADD HL,DE
    CALL LoadSecond
    CALL Add
    CALL LoadSecondNext
    .byte $41, $0A, $00, $00, $00, $00, $00, $00 ; 10
    CALL IsNotLower
    JP Z,ChooseForm                     ; less than 10
    LD HL,1
    CALL FromUnsigned
    INC BC                              ; it is 1, and the exponent one more
    LD HL,[DigitCount]
    INC HL
    LD [DigitCount],HL
    ChooseForm:
    LD H,B
    LD L,C
    LD [TenExponent],HL
    LD A,$FF
    LD [IsPlain],A
    LD A,B
    OR A
    JP M,TestSmall                      ; less than 1
    LD A,C
    CP 15
    JP NC,WithExponent
    JP Digits
    TestSmall:
    LD A,C
    CPL
    CP 1
    JP C,LeadingZeros                   ; A = 0: the first digit comes right after the point
    WithExponent:
    XOR A
    LD [IsPlain],A
    JP Digits
    LeadingZeros:
    LD HL,[TextNext]
    LD [HL],'0'
    INC HL
    LD [HL],'.'
    INC HL
    OR A
    JP Z,Begin
    NextZero:
    LD [HL],'0'
    INC HL
    DEC A
    JP NZ,NextZero
    Begin:
    LD [TextNext],HL
    LD A,$FF                            ; no point after a digit

    ; C = the digit that the point comes after.
    Digits:
    LD C,A
    LD B,$FF
    NextDigit:
    INC B
    LD A,[DigitCount]
    CP B
    JP C,EndDigits
    JP Z,EndDigits
    LD HL,[First]
    INC HL
    LD A,[HL]
    CP 1
    LD A,'0'
    JP NZ,PutDigit                      ; the next digit is 0
    INC HL
    INC HL
    ADD A,[HL]                          ; the byte before the point is the digit
    LD [HL],0
    PutDigit:
    LD HL,[TextNext]
    LD [HL],A
    INC HL
    LD A,B
    CP C
    JP NZ,GoOn
    LD [HL],'.'
    INC HL
    GoOn:
    LD [TextNext],HL
    CALL TimesTen
    JP NextDigit
    EndDigits:
    LD HL,[TextNext]

    ; Takes the zeros at the end away.
    NextLast:
    DEC HL
    LD A,[HL]
    CP '0'
    JP Z,NextLast
    LD A,[IsPlain]
    OR A
    JP Z,PutExponent
    LD A,[HL]
    CP '.'
    JP Z,PutEnd
    INC HL
    JP PutEnd
    PutExponent:
    INC HL
    LD [HL],'e'
    INC HL
    LD [HL],'+'
    LD A,[TenExponent+1]
    OR A
    LD A,[TenExponent]
    JP P,Size
    LD [HL],'-'
    CPL
    INC A
    Size:
    INC HL
    CP 100
    JP C,TwoDigits
    LD [HL],'1'
    INC HL
    SUB 100
    TwoDigits:
    LD B,0
    NextTen:
    CP 10
    JP C,PutBoth
    INC B
    SUB 10
    JP NextTen
    PutBoth:
    ADD A,'0'
    LD E,A
    LD A,'0'
    ADD A,B
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    PutEnd:
    LD [HL],0
    POP BC
    RET
.endproc

;; Divides 1 by the first accumulator.
;; Out: First = the result; the second accumulator has the number
;; Keeps: BC
.proc Invert
    CALL Swap
    LD HL,1
    CALL FromUnsigned
    JP Divide
.endproc

;; Multiplies the first accumulator by 10.
;; Out: First = the product
;; Keeps: BC
.proc TimesTen
    PUSH BC
    LD HL,[First]
    INC HL
    INC [HL]                            ; the result is moved to the right by a byte: the carry's
    LD DE,9
    ADD HL,DE
    XOR A
    LD B,8
    Next:
    PUSH BC
    LD E,[HL]
    EX DE,HL                            ; HL = the byte
    LD H,0
    ADD HL,HL
    LD B,H
    LD C,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,BC
    EX DE,HL                            ; DE = the byte times 10
    ADD A,E
    INC HL
    LD [HL],A
    LD A,D
    ADC A,0
    DEC HL
    DEC HL
    POP BC
    DEC B
    JP NZ,Next
    INC HL
    LD [HL],A
    OR A
    JP Z,Normalize                      ; the highest byte is 0
    DEC HL
    DEC HL
    LD A,[HL]
    OR A
    JP M,Done
    CP 64
    JP NC,SetLargest
    Done:
    POP BC
    RET
.endproc

.endscope
