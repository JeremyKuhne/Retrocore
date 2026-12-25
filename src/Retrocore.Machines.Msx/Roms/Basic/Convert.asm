; retrocore: style=strict

; Converting numbers from one type to another, and arithmetic on integers.

;; Converts the accumulator to an integer in HL, rounding to the nearest (the CINT function).
;;
;; One half is added, and the sum's magnitude truncated; a negative sum gives the complement of that, so halves
;; round away from zero.
;;
;; Out: HL = the integer, Accumulator = the integer, ValueType = 2
;; Errors: Type mismatch for a string, Overflow outside -32768 to 32767
;; Also: FRCINT (GWBAS, MSX2TH)
.proc CintFunction
    RST $28                             ; TestValueType
    LD HL,[Accumulator+2]               ; the integer, if it is one
    RET M                               ; an integer already
    JP Z,TypeMismatchError              ; a string
    CALL ConvertFloatToInteger          ; DE = the integer
    JP C,OverflowError
    EX DE,HL

    ;; Stores HL as an integer in the <Accumulator>.
    ;; Also: MAKINT (GWBAS)
    StoreInteger:
    LD [Accumulator+2],HL

    ;; Sets <ValueType> to integer.
    ;; Also: VALINT (GWBAS)
    SetInteger:
    LD A,2                              ; 2: integer
    SetType:
    LD [ValueType],A
    RET
.endproc

;; Makes an <Accumulator> of -32768 an integer, for <FinishNumber>, and returns to its caller's caller.
;;
;; Any other number it leaves, and returns to its caller.
;;
;; Out: Accumulator, HL = -32768, an integer, if it returns past its caller
.proc CheckLowestInteger
    LD BC,$32C5                         ; BCDE = -32768
    LD DE,$8076
    CALL CompareSingle
    RET NZ                              ; not -32768
    LD HL,$8000
.endproc

;; Drops the return address and stores HL as an integer in the <Accumulator>.
;; In: HL = the integer
.proc StoreAndDropReturn
    POP DE
    JR CintFunction::StoreInteger
.endproc

;; Converts the <Accumulator> to single precision, for the CSNG function.
;;
;; A double is rounded on its seventh and eighth digits (<RoundNumber>); its other bytes stay in the <Accumulator>.
;;
;; Out: Accumulator = the number, ValueType = 4
;; Errors: Type mismatch for a string, Overflow
;; Also: FRCSNG (MSX2TH)
.proc CsngFunction
    RST $28                             ; TestValueType
    RET PO                              ; single already
    JP M,IntegerToSingle                ; an integer
    JP Z,TypeMismatchError
    CALL SetSingle
    CALL GetMantissaLength
    INC HL                              ; the seventh and eighth digits
    LD A,B
    OR A
    RRA
    LD B,A
    JP RoundNumber::PropagateCarry      ; round on them
.endproc

;; Converts the integer <Accumulator> to single precision.
;;
;; Out: Accumulator = the number, ValueType = 4
.proc IntegerToSingle
    LD HL,[Accumulator+2]
    IntegerInHlToSingle:
    LD A,H
    WithSign:
    OR A
    PUSH AF
    CALL M,NegateIntegerInHl            ; its magnitude
    CALL SetSingle
    EX DE,HL
    LD HL,0
    LD [Accumulator],HL
    LD [Accumulator+2],HL
    LD A,D
    OR E
    JP Z,PopAfAndReturn                 ; zero
    LD BC,$0500                         ; five digits at most
    LD HL,Accumulator+1
    PUSH HL
    LD HL,NegatedPowersOfTen
    Loop:
    LD A,$FF
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL
    PUSH BC
    SubtractPower:
    LD B,H
    LD C,L
    ADD HL,DE                           ; take the power of ten off
    INC A
    JR C,SubtractPower                  ; until it goes below zero
    LD H,B
    LD L,C
    POP BC
    POP DE
    EX DE,HL
    INC C
    DEC C
    JR NZ,StoreDigit                    ; past the first digit
    OR A
    JR Z,SkipLeadingZero                ; a leading zero
    PUSH AF
    LD A,$40
    ADD A,B
    LD [Accumulator],A                  ; the exponent: the digits left
    POP AF
    StoreDigit:
    INC C
    EX [SP],HL
    PUSH AF
    LD A,C
    RRA
    JR NC,EvenDigit
    POP AF
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD [HL],A
    JR NextPower
    EvenDigit:
    POP AF
    OR [HL]
    LD [HL],A
    INC HL
    NextPower:
    EX [SP],HL
    SkipLeadingZero:
    LD A,D
    OR E
    JR Z,Finish
    DJNZ Loop
    Finish:
    POP HL
    POP AF
    RET P                               ; positive
    JP NegateFloat
.endproc

;; 10,000 to 10, negated, which <IntegerToSingle> adds to take each off; then the units.
NegatedPowersOfTen:
    .word -10000 & $FFFF, -1000 & $FFFF, -100 & $FFFF, -10 & $FFFF, -1 & $FFFF

;; Converts the <Accumulator> to double precision, for the CDBL function.
;;
;; Out: Accumulator = the number, ValueType = 8
;; Errors: Type mismatch for a string
;; Also: FRCDBL (MSX2TH)
.proc CdblFunction
    RST $28                             ; TestValueType
    RET NC                              ; double precision already
    JP Z,TypeMismatchError              ; a string
    CALL M,IntegerToSingle              ; an integer: to single precision first
.endproc

;; Converts the single-precision accumulator to double precision, clearing the low bytes.
.proc SingleToDouble
    LD HL,0
    LD [Accumulator+4],HL
    LD [Accumulator+6],HL
    LD A,H
    LD [Accumulator+8],A
.endproc

;; Sets <ValueType> to double precision.
;;
;; Out: A = 8
;; Keeps: BC, DE, HL
.proc SetDouble
    LD A,8
    JR SetSingle::Store
.endproc

;; Sets <ValueType> to single precision.
;;
;; Keeps: BC, DE, HL
.proc SetSingle
    LD A,4
    Store:
    JP CintFunction::SetType
.endproc

;; Returns if the <Accumulator> holds a string.
;;
;; Errors: Type mismatch if it is a number
;; Keeps: BC, DE, HL
.proc CheckString
    RST $28                             ; TestValueType
    RET Z
    JP TypeMismatchError
.endproc

;; Takes the whole part of the single- or double-precision <Accumulator> as an integer in DE, truncating toward zero.
;;
;; The digits before the point are read into DE, a digit at a time; <DecimalWork> holds the place while they are. A
;; negative result is also stored as the integer <Accumulator>, except -32768; a positive one leaves the
;; <Accumulator> as it was.
;;
;; Out: DE = the integer, carry = set if it is outside -32768 to 32767
.proc ConvertFloatToInteger
    LD HL,ConvertFloatToInteger::Overflow
    PUSH HL                             ; where it returns if the number is too large
    LD HL,Accumulator
    LD A,[HL]
    AND $7F
    CP $46                              ; 100000 or more
    RET NC
    SUB $41
    JR NC,AtLeastOne                    ; 1 or more
    OR A
    POP DE
    LD DE,0                             ; below 1: zero
    RET
    AtLeastOne:
    INC A
    LD B,A                              ; B = the digits before the point
    LD DE,0
    LD C,D
    INC HL
    Loop:
    LD A,C
    INC C
    RRA
    LD A,[HL]
    JR C,SecondDigit                    ; the second digit of a byte
    RRA
    RRA
    RRA
    RRA
    JR AddDigit
    SecondDigit:
    INC HL
    AddDigit:
    AND $0F
    LD [DecimalWork],HL                 ; keep the place
    LD H,D
    LD L,E
    ADD HL,HL
    RET C
    ADD HL,HL
    RET C
    ADD HL,DE
    RET C
    ADD HL,HL                           ; times 10
    RET C
    LD E,A
    LD D,0
    ADD HL,DE                           ; plus the digit
    RET C
    EX DE,HL
    LD HL,[DecimalWork]
    DJNZ Loop
    LD HL,$8000
    RST $20                             ; above 32768?
    LD A,[Accumulator]
    RET C
    JR Z,LargestNegative                ; exactly 32768
    POP HL
    OR A
    RET P                               ; positive: done
    EX DE,HL
    CALL NegateIntegerInHl              ; negate it
    EX DE,HL
    OR A
    RET
    LargestNegative:
    OR A
    RET P                               ; +32768 overflows
    POP HL
    RET

    ;; Returns here when the number doesn't fit.
    Overflow:
    SCF
    RET
    ; These two instructions are never reached.
    DEC BC
    RET
.endproc

;; Truncates the <Accumulator> toward zero, for the FIX function.
;;
;; <IntFunction> for a positive number, and for a negative one <IntFunction> of its magnitude, negated
;; (<NegateNumber>).
;;
;; Errors: Type mismatch for a string
;; Also: FIXER (MSX2TH)
.proc FixFunction
    RST $28                             ; TestValueType
    RET M                               ; an integer has no fraction to remove
    CALL GetFloatSign                   ; the sign
    JP P,IntFunction                    ; positive values truncate the same as INT
    CALL NegateFloat                    ; negative: FIX(x) = -INT(-x)
    CALL IntFunction
    JP NegateNumber
.endproc

;; Takes the largest whole number not above the <Accumulator>, for the INT function.
;;
;; The digits after the point are cleared. A negative number that loses a nonzero digit has 1 taken off (<AddSingle>
;; or <AddDouble>), and one above -1 and below 0 gives the integer -1.
;;
;; Out: Accumulator = the result; an integer stays one
;; Errors: Type mismatch for a string
.proc IntFunction
    RST $28                             ; TestValueType
    RET M                               ; an integer
    LD HL,Accumulator+8
    LD C,$0E                            ; 14 digits for a double
    JR NC,HaveType
    JP Z,TypeMismatchError
    LD HL,Accumulator+4
    LD C,6                              ; 6 for a single
    HaveType:
    LD A,[Accumulator]
    OR A
    JP M,Negative                       ; negative
    AND $7F
    SUB $41
    JP C,SetZero                        ; below 1: zero
    INC A
    SUB C
    RET NC                              ; no digits after the point
    CPL
    INC A
    LD B,A                              ; B = the digits to clear
    Loop:
    DEC HL
    LD A,[HL]
    AND $F0                             ; clear a second digit
    LD [HL],A
    DEC B
    RET Z
    XOR A
    LD [HL],A                           ; then its first digit too
    DJNZ Loop
    RET
    Negative:
    AND $7F
    SUB $41
    JR NC,LargeNegative
    LD HL,$FFFF                         ; above -1: -1
    JP CintFunction::StoreInteger
    LargeNegative:
    INC A
    SUB C
    RET NC
    CPL
    INC A
    LD B,A
    LD E,0
    NextNegativeByte:
    DEC HL
    LD A,[HL]
    LD D,A
    AND $F0
    LD [HL],A
    CP D
    JR Z,KeepDigit
    INC E                               ; a nonzero digit dropped
    KeepDigit:
    DEC B
    JR Z,Finish
    XOR A
    LD [HL],A
    CP D
    JR Z,CountByte
    INC E
    CountByte:
    DJNZ NextNegativeByte
    Finish:
    INC E
    DEC E
    RET Z                               ; none dropped: done
    LD A,C
    CP 6
    LD BC,$10C1                         ; BCDE = -1
    LD DE,0
    JP Z,AddSingle                      ; a single: add -1
    EX DE,HL
    LD [Argument+6],HL
    LD [Argument+4],HL
    LD [Argument+2],HL
    LD H,B
    LD L,C
    LD [Argument],HL
    JP AddDouble                        ; a double: Argument = -1, added
.endproc

;; Multiplies BC by DE unsigned into DE, for an array's size or element offset.
;;
;; In: BC = the multiplicand, DE = the multiplier
;; Out: DE = the product
;; Errors: Subscript out of range if the product is 64K or more
;; Keeps: BC, HL
;; Also: UMULT (GWBAS, MSX2TH)
.proc MultiplyUnsigned
    PUSH HL
    LD HL,0                             ; HL = product, starting at zero
    LD A,B                              ; a zero multiplicand gives a zero product
    OR C
    JR Z,Finish
    LD A,$10                            ; 16 bits of multiplier in DE
    NextBit:
    ADD HL,HL                           ; shift the product left
    JP C,SubscriptOutOfRangeError       ; product over 64K: the array is too big
    EX DE,HL                            ; next multiplier bit into carry
    ADD HL,HL
    EX DE,HL
    JR NC,CountBit
    ADD HL,BC                           ; bit set, add the multiplicand
    JP C,SubscriptOutOfRangeError
    CountBit:
    DEC A
    JR NZ,NextBit
    Finish:
    EX DE,HL                            ; product into DE
    POP HL
    RET
.endproc

;; Subtracts the integer HL from DE into the <Accumulator>, going to single precision on overflow.
;;
;; In: DE = the first operand, HL = the second
;; Out: Accumulator = DE - HL, an integer, or single precision if it does not fit
;; Also: ISUB (GWBAS, MSX2TH)
.proc SubtractIntegers
    LD A,H                              ; B = sign extension of HL
    RLA
    SBC A,A
    LD B,A
    CALL NegateIntegerInHl              ; negate the subtrahend and add instead
    LD A,C                              ; A = 0, the C NegateIntegerInHl leaves
    SBC A,B                             ; sign extension of the negated value
    JR AddIntegers::WithSign
.endproc

;; Adds the integers HL and DE into the <Accumulator>, going to single precision on overflow.
;;
;; In: DE = the first operand, HL = the second
;; Out: Accumulator = DE + HL, an integer, or single precision if it does not fit
;; Entry: WithSign = A = the sign extension of HL, from <SubtractIntegers>
;; Also: IADD (GWBAS, MSX2TH)
.proc AddIntegers
    LD A,H
    RLA
    SBC A,A
    WithSign:
    LD B,A                              ; B = sign extension of the second operand
    PUSH HL                             ; kept in case the sum must be redone in floating
    LD A,D                              ; A = sign extension of DE
    RLA
    SBC A,A
    ADD HL,DE
    ADC A,B                             ; A = bit 16 and up of the true sum
    RRCA                                ; bit 16 into bit 7
    XOR H                               ; differs from bit 15 only on overflow
    JP P,StoreAndDropReturn             ; fits, store it as an integer
    PUSH BC                             ; overflow: redo both operands in single precision
    EX DE,HL                            ; HL = the first operand, floated into the Accumulator
    CALL IntegerToSingle::IntegerInHlToSingle
    POP AF                              ; A = the second operand's sign extension
    POP HL                              ; HL = the second operand
    CALL PushSingle                     ; first operand to the stack
    CALL IntegerToSingle::IntegerInHlToSingle
    POP BC
    POP DE
    JP AddSingle                        ; add them in single precision
.endproc

;; Multiplies the integers DE and HL into the <Accumulator>, going to single precision on overflow.
;;
;; In: DE = the first operand, HL = the second
;; Out: Accumulator = DE * HL, an integer, or single precision if it does not fit
;; Also: IMULT (GWBAS, MSX2TH)
.proc MultiplyIntegers
    LD A,H
    OR L
    JP Z,CintFunction::StoreInteger     ; times zero gives zero
    PUSH HL                             ; both operands kept in case of overflow
    PUSH DE
    CALL MakeIntegersPositive           ; make both positive, B = sign of the product
    PUSH BC                             ; keep the product's sign
    LD B,H                              ; BC = multiplicand
    LD C,L
    LD HL,0                             ; HL = product
    LD A,$10                            ; 16 multiplier bits in DE
    NextBit:
    ADD HL,HL
    JR C,HandleLargeInteger::MultiplySingles
    EX DE,HL                            ; next multiplier bit into carry
    ADD HL,HL
    EX DE,HL
    JR NC,CountBit
    ADD HL,BC                           ; add the multiplicand for a 1 bit
    JR C,HandleLargeInteger::MultiplySingles
    CountBit:
    DEC A
    JR NZ,NextBit
    POP BC                              ; B = sign of the product
    POP DE                              ; DE = the first operand
.endproc

;; Finishes an integer multiply or divide, applying the result's sign in B or handling a value of 32768 up.
;;
;; In: HL = the unsigned result, B = its sign in bit 7, DE = the first operand, SP = at the saved second operand
;;   (both are the remainder times 2 from <DivideToInteger>)
;; Out: Accumulator = the signed result
.proc FinishIntegerResult
    LD A,H                              ; a result of 32768 or more?
    OR A
    JP M,HandleLargeInteger             ; may be overflow, or exactly 32768
    POP DE                              ; drop the saved second operand (or the remainder)
    LD A,B                              ; negate if the result should be negative
    JP StoreAbsoluteInteger::BySign
.endproc

;; Handles a result with bit 15 set: exactly 32768 goes to <ReturnInteger32768>, anything larger is redone in single
;; precision.
;;
;; In: HL = the unsigned result, B = its sign in bit 7, DE = the first operand, SP = at the saved second
;;   operand (as for <FinishIntegerResult>)
;; Out: Accumulator = the result
;; Entry: MultiplySingles = the multiply overflowed, with the sign, the first operand and the second saved on the stack
.proc HandleLargeInteger
    XOR $80                             ; exactly $8000 means 32768
    OR L
    JR Z,ReturnInteger32768
    EX DE,HL                            ; overflow: HL = first operand, skip two POPs
    JR Multiply
    MultiplySingles:
    POP BC                              ; discard the result sign
    POP HL                              ; HL = the first operand
    Multiply:
    CALL IntegerToSingle::IntegerInHlToSingle ; float it into the Accumulator
    POP HL                              ; HL = the second operand
    CALL PushSingle                     ; first operand, floated, onto the stack
    CALL IntegerToSingle::IntegerInHlToSingle ; float the second operand into the Accumulator
.endproc

;; Pops a single-precision number off the stack into BCDE and multiplies the <Accumulator> by it.
;;
;; In: SP = at the number, then the return address
;; Out: Accumulator = the <Accumulator> times the number
.proc MultiplyPushedSingle
    POP BC                              ; the number into BCDE
    POP DE
    JP MultiplySingle
.endproc

;; Returns a result of 32768 as the integer -32768 if negative, else as +32768 in single precision.
;;
;; In: HL = $8000, B = the result's sign in bit 7, DE = the remainder times 2 (for <ModuloIntegers>),
;;   SP = at the saved second operand (as for <FinishIntegerResult>)
;; Out: Accumulator = the result, DE = the remainder times 2
.proc ReturnInteger32768
    LD A,B                              ; sign of the result
    OR A
    POP BC                              ; drop the saved second operand (or the remainder)
    JP M,CintFunction::StoreInteger     ; -32768 fits an integer as it is
    PUSH DE                             ; keep DE, the remainder for MOD
    CALL IntegerToSingle::IntegerInHlToSingle ; float $8000, which gives -32768
    POP DE
    JP NegateFloat                      ; flip it to +32768
.endproc

;; Divides the integer DE by HL into the <Accumulator>, truncating toward zero (the \ operator).
;;
;; A shift-and-subtract loop of 17 steps: HL holds the remainder and BC the divisor negated, and each step
;; shifts the next quotient bit, from carry, into DE.
;;
;; In: DE = the dividend, HL = the divisor
;; Out: Accumulator = DE \ HL, an integer, or single precision for -32768 \ -1, DE = the remainder times 2
;; Errors: Division by zero if HL is zero
;; Also: IDIV (GWBAS, MSX2TH)
.proc DivideToInteger
    LD A,H
    OR L
    JP Z,DivisionByZeroError
    CALL MakeIntegersPositive           ; make both positive, B = sign of the quotient
    PUSH BC
    EX DE,HL                            ; negate the divisor
    CALL NegateIntegerInHl
    LD B,H                              ; BC = -divisor
    LD C,L
    LD HL,0                             ; HL = remainder
    LD A,$11                            ; 16 bits, plus one step to shift the last in
    OR A                                ; the first bit shifted in is 0
    JR ShiftIn
    Loop:
    PUSH HL                             ; keep the remainder, in case the divisor does not fit
    ADD HL,BC                           ; try subtracting the divisor
    JR NC,DropRemainder
    INC SP
    INC SP
    SCF                                 ; quotient bit 1
    .byte $30                           ; JR NC,n: skips the next byte
    DropRemainder:
    POP HL
    ShiftIn:
    RL E
    RL D
    ADC HL,HL
    DEC A
    JR NZ,Loop
    EX DE,HL                            ; HL = the quotient, DE = the remainder
    POP BC                              ; B = the quotient's sign
    PUSH DE
    JP FinishIntegerResult
.endproc

;; Makes DE and HL positive for an integer multiply or divide, leaving the result's sign in B bit 7.
;;
;; In: DE = the first operand, HL = the second
;; Out: HL = the first operand's absolute value, DE = the second's, B = the result's sign in bit 7,
;;   Accumulator = the first operand's absolute value, as an integer
.proc MakeIntegersPositive
    LD A,H                              ; result is negative if the signs differ
    XOR D
    LD B,A                              ; B bit 7 = sign of the result
    CALL StoreAbsoluteInteger           ; absolute value of the second operand
    EX DE,HL                            ; now do the first operand
.endproc

;; Stores the absolute value of the integer in HL as the integer <Accumulator>.
;;
;; In: HL = the integer
;; Out: HL = Accumulator = its absolute value
;; Entry: BySign = A = the sign in bit 7 that decides whether to negate HL
.proc StoreAbsoluteInteger
    LD A,H
    BySign:
    OR A
    JP P,CintFunction::StoreInteger     ; already positive
.endproc

;; Negates the integer in HL and stores it as the integer <Accumulator>.
;;
;; In: HL = the integer
;; Out: HL = Accumulator = its negative, C = 0, carry = set unless HL was zero
.proc NegateIntegerInHl
    XOR A                               ; A = 0
    LD C,A                              ; C = 0, used by SubtractIntegers
    SUB L
    LD L,A
    LD A,C
    SBC A,H
    LD H,A
    JP CintFunction::StoreInteger
.endproc

;; Negates the integer <Accumulator>, turning the one overflow case (-32768) into single-precision 32768.
;;
;; In: Accumulator = an integer
;; Out: Accumulator = its negative
;; Also: INEG (GWBAS)
.proc NegateInteger
    LD HL,[Accumulator+2]
    CALL NegateIntegerInHl              ; -32768 negated is still $8000
    LD A,H
    XOR $80                             ; is the result $8000?
    OR L
    RET NZ                              ; no, a valid integer
.endproc

;; Converts HL, from 0 to 65535, to single precision in the <Accumulator>.
;;
;; In: HL = the number
;; Out: Accumulator = the number, ValueType = 4
.proc UnsignedToSingle
    XOR A                               ; not negative, whatever H is
    JP IntegerToSingle::WithSign
.endproc

;; Takes the remainder of the integer DE divided by HL into the <Accumulator> (the MOD operator).
;;
;; The remainder has the sign of the dividend.
;;
;; In: DE = the dividend, HL = the divisor
;; Out: Accumulator = DE MOD HL, an integer
;; Errors: Division by zero if HL is zero
;; Also: IMOD (GWBAS, MSX2TH)
.proc ModuloIntegers
    PUSH DE                             ; keep the dividend, for its sign
    CALL DivideToInteger                ; DE = the remainder times 2
    XOR A
    ADD A,D                             ; halve it into HL
    RRA
    LD H,A
    LD A,E
    RRA
    LD L,A
    CALL CintFunction::SetInteger       ; ValueType = integer
    POP AF                              ; A = the dividend's high byte
    JR StoreAbsoluteInteger::BySign
.endproc

;; Adds the single-precision number at HL to the <Accumulator>.
;; In: HL = the number
;; Out: Accumulator = the sum
.proc AddSingleAtHl
    CALL LoadBcde
.endproc

;; Adds BCDE to the single-precision <Accumulator>.
;;
;; Both are widened to double precision (<CopySingleToArgument>, <SingleToDouble>) and added by <AddDouble>, so the
;; sum is a double.
;;
;; In: BC/DE = the number, as <LoadSingleFromBcde> takes it, Accumulator = a single
;; Out: Accumulator = BCDE + <Accumulator>, double precision
;; Errors: Overflow
.proc AddSingle
    CALL CopySingleToArgument
    CALL SingleToDouble
    JP AddDouble
.endproc

;; Subtracts the single-precision <Accumulator> from BCDE, as <AddSingle> of its negative.
;;
;; In: BC/DE = the number, Accumulator = a single
;; Out: Accumulator = BCDE - <Accumulator>, double precision
;; Errors: Overflow
.proc SubtractSingle
    CALL NegateFloat                    ; BCDE plus minus the Accumulator
    JR AddSingle
.endproc

;; Multiplies the single-precision <Accumulator> by BCDE, in double precision (<MultiplyDouble>).
;;
;; In: BC/DE = the number, Accumulator = a single
;; Out: Accumulator = BCDE * <Accumulator>, double precision
;; Errors: Overflow
.proc MultiplySingle
    CALL CopySingleToArgument
    CALL SingleToDouble
    JP MultiplyDouble
.endproc

;; Divides a single-precision number on the stack by the <Accumulator>, for <DivideIntegers>, which jumps here.
;;
;; The number is on top, and the return address is under it.
;;
;; Out: Accumulator = the quotient, double precision
;; Errors: Division by zero, Overflow
.proc DividePushedSingle
    POP BC
    POP DE
.endproc

;; Divides BCDE by the single-precision <Accumulator>, in double precision (<DivideDouble>).
;;
;; In: BC/DE = the dividend, Accumulator = the divisor, a single
;; Out: Accumulator = BCDE / <Accumulator>, double precision
;; Errors: Division by zero, Overflow
.proc DivideSingle
    LD HL,[Accumulator+2]
    EX DE,HL
    LD [Accumulator+2],HL               ; swap the Accumulator and BCDE
    PUSH BC
    LD HL,[Accumulator]
    EX [SP],HL
    LD [Accumulator],HL
    POP BC
    CALL CopySingleToArgument           ; Argument = the divisor
    CALL SingleToDouble
    JP DivideDouble
.endproc

;; Copies BCDE into <Argument> as a double.
;;
;; In: BC/DE = the number, as <LoadSingleFromBcde> takes it
.proc CopySingleToArgument
    EX DE,HL
    LD [Argument+2],HL
    LD H,B
    LD L,C
    LD [Argument],HL
    LD HL,0
    LD [Argument+4],HL
    LD [Argument+6],HL
    RET
.endproc

;; Decrements A, for the CALL cc instructions.
;; In: A = the count
;; Entry: DecrementHl = decrements HL
.proc DecrementA
    DEC A
    RET
    DecrementHl:
    DEC HL
    RET
.endproc

;; Pops HL and returns.
.proc PopHlAndReturn
    POP HL
    RET
.endproc
