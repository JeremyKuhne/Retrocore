; retrocore: style=strict
;; MBASIC 5.21: MATH PACKAGE, PART 2: INT, INTEGER AND DOUBLE-PRECISION ARITHMETIC, NUMBER INPUT
;;
;; The middle of Microsoft's math package: the truncating functions, the integer and double-precision
;; arithmetic that the operator dispatch tables (Tables.asm) call, the soft overflow handler, and <ParseNumber>,
;; which turns the text of a number into the floating accumulator. GW-BASIC has it, rewritten for the
;; 8086, in MATH1.ASM and MATH2.ASM; here it is nearly instruction for instruction the same as the TRS-80's Level II
;; BASIC (Level2.asm), from which most of the names come. In order:
;;
;; - <FixFunction>, <IntFunction>, <TruncateSingle> and <TruncateDouble> truncate the FAC; <DropDoubleFraction> also
;;   serves <FormatNumber> (Math3.asm).
;; - <MultiplyUnsigned> multiplies array subscripts. <AddIntegers>, <SubtractIntegers>, <MultiplyIntegers>,
;;   <DivideToInteger> (the \ operator) and <ModuloIntegers> work on 16-bit integers, redoing the operation in single
;;   precision when an integer result overflows; <NegateInteger> negates.
;; - <AddDouble>, <SubtractDouble>, <MultiplyDouble> and <DivideDouble> are the double-precision operators, on the FAC
;;   and <Argument>, with <NormalizeDouble> and <RoundDouble> to normalize and round, the 7-byte mantissa helpers
;;   <AddOrSubtractMantissa::ToNumberAtDe>, <NegateDoubleMantissa>, <ShiftDoubleRight> and
;;   <ShiftDoubleLeft::NextByte>, and <MultiplyDoubleByTen> and <DivideDoubleByTen> for <ParseNumber> and
;;   <FormatNumber>. The mantissa add is self-modifying: <AddOrSubtractMantissa::Operation> is an ADC or an SBC.
;; - <ParseNumber> and <ParseDouble> parse a number: digits, a decimal point, an E or D exponent and a %, ! or #
;;   suffix, with & constants passed to the octal and hex scanner. The value starts as an integer and moves up to
;;   single and double precision as the digits need.
;; - <HandleOverflow> is MBASIC's overflow and division-by-zero handler. Unlike Level II, an overflow is not an error
;;   unless error trapping is on: it prints "Overflow" or "Division by zero" (only once within <ParseNumber> or a
;;   function), puts the largest number of the right sign in the FAC, and carries on.
;;
;; The FAC is the 8 bytes from <AccumulatorDoubleLow> to its exponent (FAC); a single-precision value is its top four,
;; from <AccumulatorLow>. The byte below <AccumulatorDoubleLow> (<AccumulatorRound>) holds the bits rounded off; the
;; byte above the exponent (<ResultSign>) holds the sign, complemented, while the FAC is unpacked. <Argument>, the
;; second operand, is laid out the same from <ArgumentLow> to its exponent (<Argument>), and <NumberBuffer> holds the
;; multiplier or dividend of <MultiplyDouble> and <DivideDouble>.
;;
;; Runs at $2A6D-$3111.

;; Truncates the FAC toward zero (the FIX function).
;;
;; In:    FAC = the number, ValueType = its type
;; Out:   FAC = the number with its fraction dropped, an integer if a single fits one
;; Also: FN_FIX (L2BAS)
.proc FixFunction
    CALL TestValueType              ; what type is the argument?
    RET M                           ; an integer has no fraction to remove
    CALL GetSingleSign              ; the sign
    JP P,IntFunction                ; positive values truncate the same as INT
    CALL NegateFloat                ; negative: FIX(x) = -INT(-x)
    CALL IntFunction
    JP NegateNumber
.endproc

;; Replaces the FAC with the largest whole number not above it (the INT function), for any numeric type.
;;
;; A single-precision value that fits an integer becomes one: the conversion routine returns straight to the
;; caller then. A double-precision value stays double.
;;
;; In:    FAC = the number, ValueType = its type
;; Out:   FAC = INT of the number
;; Errors: TM error for a string
;; Also: FN_INT (L2BAS)
.proc IntFunction
    CALL TestValueType              ; what type is the FAC?
    RET M                           ; integers are already whole
    JP NC,TruncateDouble            ; double precision has its own path
    JP Z,TypeMismatchError
    CALL SingleToInteger            ; if it fits an integer, this returns straight to our caller
.endproc

;; Takes the integer part of the single-precision accumulator, rounding toward minus infinity.
;;
;; In:    FAC = a single-precision number
;; Out:   FAC = its integer part, still single precision, A = the integer's low byte
;; Uses:  BC, DE, HL
;; Also: INT (GWBAS)
.proc TruncateSingle
    LD HL,Fac
    LD A,[HL]
    CP $98                          ; exponent $98 or more leaves no fraction bits
    LD A,[AccumulatorLow]           ; A = low byte, which ^ wants
    RET NC
    LD A,[HL]
    CALL TruncateToInteger          ; truncate to a signed integer in CDE
    LD [HL],$98                     ; exponent for a 24-bit integer before renormalizing
    LD A,E                          ; keep the low byte for the caller
    PUSH AF
    LD A,C                          ; sign of the integer into carry
    RLA
    CALL NegateAndNormalize         ; float it back into the FAC
    POP AF
    RET
.endproc

;; Applies INT to the double-precision FAC, leaving it double precision.
;;
;; -32768 exactly is made an integer and converted back to double; otherwise the fraction bits are shifted
;; out by <DropDoubleFraction>.
;;
;; In:    FAC = a double-precision number
;; Out:   FAC = its integer part, double precision
;; Uses:  A, BC, DE, HL
;; Also: DINT (L2BAS)
.proc TruncateDouble
    LD HL,Fac
    LD A,[HL]
    CP $90                          ; exponent $90 could be -32768
    JP NZ,CheckExponent
    LD C,A
    DEC HL
    LD A,[HL]
    XOR $80                         ; a high byte of $80 means -.5 times 2^16
    LD B,$06                        ; the six lower mantissa bytes must all be zero
    ;; Also: DINT1 (L2BAS)
    CheckLowByte:
    DEC HL
    OR [HL]
    DEC B
    JP NZ,CheckLowByte
    OR A
    LD HL,$8000                     ; HL = -32768
    JP NZ,NotLowest                 ; not -32768
    CALL SingleToInteger::StoreInteger ; -32768 as an integer
    JP CdblFunction                 ; and back to double precision
    NotLowest:
    LD A,C                          ; A = the exponent again
    ;; Also: DINT2 (L2BAS)
    CheckExponent:
    OR A                            ; zero is already whole
    RET Z
    CP $B8                          ; $B8 or more leaves no fraction bits in 56
    RET NC
.endproc

;; Truncates the double-precision accumulator to its integer part, normalizing it if carry is set.
;;
;; <FormatNumber> calls it with carry clear, to get the integer unnormalized at exponent $B8 for its digits.
;;
;; In:    FAC = a double-precision number below 2^56, carry = set to normalize the result
;; Out:   FAC = its integer part
;; Uses:  A, BC, DE, HL
;; Also: DINTFO (L2BAS)
.proc DropDoubleFraction
    PUSH AF                         ; keep the carry, whether to normalize
    CALL CopySingleToBcde           ; high bytes into BCDE
    CALL UnpackSigns                ; unpack: hidden bit set, C = the high byte, A = the sign
    XOR [HL]                        ; A's top bit = the number's sign
    DEC HL                          ; exponent that normalizes to the integer value
    LD [HL],$B8
    PUSH AF                         ; keep the sign
    DEC HL
    LD [HL],C                       ; the unpacked high byte back in the FAC
    CALL M,DecrementDoubleMantissa  ; negative: less 1, so the result rounds down
    LD A,[AccumulatorHigh]
    LD C,A                          ; C = the high byte, for ShiftDoubleRight to store
    LD HL,AccumulatorHigh
    LD A,$B8                        ; A = bits to shift out to drop the fraction
    SUB B
    CALL ShiftDoubleRight
    POP AF
    CALL M,IncrementDoubleMantissa  ; negative: add the 1 back
    XOR A                           ; clear the round byte so zeros shift in
    LD [AccumulatorRound],A
    POP AF                          ; recover the normalize flag
    RET NC                          ; FormatNumber wants the unnormalized integer
    JP NormalizeDouble
.endproc

;; Decrements the double-precision accumulator's 7-byte mantissa, propagating the borrow.
;;
;; In:    AccumulatorDoubleLow..AccumulatorHigh = the mantissa
;; Out:   AccumulatorDoubleLow..AccumulatorHigh = the mantissa less 1 in its lowest bit
;; Uses:  A, HL
;; Also: DINTA (GWBAS)
.proc DecrementDoubleMantissa
    LD HL,AccumulatorDoubleLow      ; FAC's low mantissa byte
    ;; Also: DINTA1 (L2BAS)
    Borrow:
    LD A,[HL]
    DEC [HL]
    OR A                            ; a byte that was zero borrows from the next
    INC HL
    JP Z,Borrow
    RET
.endproc

;; Multiplies BC by DE unsigned into DE, for an array's size or element offset.
;;
;; In:    BC = the multiplicand, DE = the multiplier
;; Out:   DE = the product
;; Errors: BS error (subscript out of range) if the product is 64K or more
;; Uses:  A
;; Keeps: BC, HL
;; Also: UMULT (GWBAS)
.proc MultiplyUnsigned
    PUSH HL
    LD HL,$0000                     ; HL = product, starting at zero
    LD A,B                          ; a zero multiplicand gives a zero product
    OR C
    JP Z,Finish
    LD A,$10                        ; 16 bits of multiplier in DE
    ;; Also: UMULT1 (L2BAS)
    NextBit:
    ADD HL,HL                       ; shift the product left
    JP C,SubscriptOutOfRangeError   ; product over 64K: the array is too big
    EX DE,HL                        ; next multiplier bit into carry
    ADD HL,HL
    EX DE,HL
    JP NC,CountBit
    ADD HL,BC                       ; bit set, add the multiplicand
    JP C,SubscriptOutOfRangeError
    ;; Also: UMULT2 (L2BAS)
    CountBit:
    DEC A
    JP NZ,NextBit
    ;; Also: MULRET (L2BAS)
    Finish:
    EX DE,HL                        ; product into DE
    POP HL
    RET
.endproc

;; Subtracts the integer HL from DE into the FAC, going to single precision on overflow.
;;
;; In:    DE = the first operand, HL = the second
;; Out:   FAC = DE - HL, an integer, or single precision if it does not fit
;; Also: ISUB (GWBAS)
.proc SubtractIntegers
    LD A,H                          ; B = sign extension of HL
    RLA
    SBC A,A
    LD B,A
    CALL NegateIntegerInHl          ; negate the subtrahend and add instead
    LD A,C                          ; A = 0, the C NegateIntegerInHl leaves
    SBC A,B                         ; sign extension of the negated value
    JP AddIntegers::WithSign
.endproc

;; Adds the integers HL and DE into the FAC, going to single precision on overflow.
;;
;; In:    DE = the first operand, HL = the second
;; Out:   FAC = DE + HL, an integer, or single precision if it does not fit
;; Entry: WithSign = A = the sign extension of HL, from <SubtractIntegers>
;; Also: IADD (GWBAS)
.proc AddIntegers
    LD A,H
    RLA
    SBC A,A
    ;; Also: IADDS (L2BAS)
    WithSign:
    LD B,A                          ; B = sign extension of the second operand
    PUSH HL                         ; kept in case the sum must be redone in floating
    LD A,D                          ; A = sign extension of DE
    RLA
    SBC A,A
    ADD HL,DE
    ADC A,B                         ; A = bit 16 and up of the true sum
    RRCA                            ; bit 16 into bit 7
    XOR H                           ; differs from bit 15 only on overflow
    JP P,SingleToInteger::Fits      ; fits, store it as an integer
    PUSH BC                         ; overflow: redo both operands in single precision
    EX DE,HL                        ; HL = the first operand, floated into the FAC
    CALL IntegerToSingle::FromHl
    POP AF                          ; A = the second operand's sign extension
    POP HL                          ; HL = the second operand
    CALL PushSingle                 ; first operand to the stack
    EX DE,HL                        ; second operand as A D E
    CALL SignedToSingle             ; float it as a 24-bit integer
    JP AddPushedSingle              ; add them in single precision
.endproc

;; Multiplies the integers DE and HL into the FAC, going to single precision on overflow.
;;
;; In:    DE = the first operand, HL = the second
;; Out:   FAC = DE * HL, an integer, or single precision if it does not fit
;; Also: IMULT (GWBAS)
.proc MultiplyIntegers
    LD A,H
    OR L
    JP Z,SingleToInteger::StoreInteger ; times zero gives zero
    PUSH HL                         ; both operands kept in case of overflow
    PUSH DE
    CALL MakeIntegersPositive       ; make both positive, B = sign of the product
    PUSH BC                         ; keep the product's sign
    LD B,H                          ; BC = multiplicand
    LD C,L
    LD HL,$0000                     ; HL = product
    LD A,$10                        ; 16 multiplier bits in DE
    ;; Also: IMULT1 (L2BAS)
    NextBit:
    ADD HL,HL
    JP C,HandleLargeInteger::MultiplySingles ; overflow, redo it in single precision
    EX DE,HL                        ; next multiplier bit into carry
    ADD HL,HL
    EX DE,HL
    JP NC,CountBit
    ADD HL,BC                       ; add the multiplicand for a 1 bit
    JP C,HandleLargeInteger::MultiplySingles
    ;; Also: IMULT2 (L2BAS)
    CountBit:
    DEC A
    JP NZ,NextBit
    POP BC                          ; B = sign of the product
    POP DE                          ; DE = the first operand
.endproc

;; Finishes an integer multiply or divide, applying the result's sign in B or handling a value of 32768 up.
;;
;; In:    HL = the unsigned result, B = its sign in bit 7, DE = the first operand, SP = at the saved second operand
;;   (both are the remainder times 2 from <DivideToInteger>)
;; Out:   FAC = the signed result
;; Also: IMLDIV (L2BAS)
.proc FinishIntegerResult
    LD A,H                          ; a result of 32768 or more?
    OR A
    JP M,HandleLargeInteger         ; may be overflow, or exactly 32768
    POP DE                          ; drop the saved second operand (or the remainder)
    LD A,B                          ; negate if the result should be negative
    JP StoreAbsoluteInteger::BySign
.endproc

;; Handles a result with bit 15 set: exactly 32768 goes to <ReturnInteger32768>, anything larger is redone in single
;; precision.
;;
;; In:    HL = the unsigned result, B = its sign in bit 7, DE = the first operand, SP = at the saved second
;;          operand (as for <FinishIntegerResult>)
;; Out:   FAC = the result
;; Entry: MultiplySingles = the multiply overflowed, with the sign, the first operand and the second saved on the stack
;; Also: IMULT3 (L2BAS)
.proc HandleLargeInteger
    XOR $80                         ; exactly $8000 means 32768
    OR L
    JP Z,ReturnInteger32768         ; from DivideToInteger it cannot be more than 32768
    EX DE,HL                        ; overflow: HL = first operand, skip two POPs
    .byte $01                       ; LD BC,nn: skips POP BC and POP HL
    ;; Also: IMULT5 (L2BAS)
    MultiplySingles:
    POP BC                          ; discard the result sign
    POP HL                          ; HL = the first operand
    CALL IntegerToSingle::FromHl    ; float it into the FAC
    POP HL                          ; HL = the second operand
    CALL PushSingle                 ; first operand, floated, onto the stack
    CALL IntegerToSingle::FromHl    ; float the second operand into the FAC
.endproc

;; Pops a single-precision number off the stack into BCDE and multiplies the FAC by it.
;;
;; In:    SP = at the number, then the return address
;; Out:   FAC = the FAC times the number
;; Also: FMULTT (L2BAS)
.proc MultiplyPushedSingle
    POP BC                          ; the number into BCDE
    POP DE
    JP MultiplySingle
.endproc

;; Returns a result of 32768 as the integer -32768 if negative, else as +32768 in single precision.
;;
;; In:    HL = $8000, B = the result's sign in bit 7, DE = the remainder times 2 (for <ModuloIntegers>),
;;          SP = at the saved second operand (as for <FinishIntegerResult>)
;; Out:   FAC = the result, DE = the remainder times 2
;; Also: IMULT4 (L2BAS)
.proc ReturnInteger32768
    LD A,B                          ; sign of the result
    OR A
    POP BC                          ; drop the saved second operand (or the remainder)
    JP M,SingleToInteger::StoreInteger ; -32768 fits an integer as it is
    PUSH DE                         ; keep DE, the remainder for MOD
    CALL IntegerToSingle::FromHl    ; float $8000, which gives -32768
    POP DE
    JP NegateFloat                  ; flip it to +32768
.endproc

;; Divides the integer DE by HL into the FAC, truncating toward zero (the \ operator).
;;
;; A shift-and-subtract loop of 17 steps: HL holds the remainder and BC the divisor negated, and each step
;; shifts the next quotient bit, from carry, into DE.
;;
;; In:    DE = the dividend, HL = the divisor
;; Out:   FAC = DE \ HL, an integer, or single precision for -32768 \ -1, DE = the remainder times 2
;; Errors: /0 error (division by zero) if HL is zero
;; Also: IDIV (GWBAS)
.proc DivideToInteger
    LD A,H
    OR L
    JP Z,DivisionByZeroError
    CALL MakeIntegersPositive       ; make both positive, B = sign of the quotient
    PUSH BC
    EX DE,HL                        ; negate the divisor
    CALL NegateIntegerInHl
    LD B,H                          ; BC = -divisor
    LD C,L
    LD HL,$0000                     ; HL = remainder
    LD A,$11                        ; 16 bits, plus one step to shift the last in
    PUSH AF
    OR A                            ; the first bit shifted in is 0
    JP ShiftQuotient
    NextBit:
    PUSH AF
    PUSH HL                         ; keep the remainder, in case the divisor does not fit
    ADD HL,BC                       ; try subtracting the divisor
    JP NC,DoesNotFit                ; it did not fit
    POP AF                          ; it fitted: drop the old remainder
    SCF                             ; quotient bit 1
    .byte $3E                       ; LD A,n: skips the POP HL
    DoesNotFit:
    POP HL                          ; restore the remainder, carry clear: quotient bit 0
    ShiftQuotient:
    LD A,E                          ; shift the quotient bit into DE
    RLA
    LD E,A
    LD A,D
    RLA
    LD D,A
    LD A,L                          ; and the dividend's next bit into the remainder
    RLA
    LD L,A
    LD A,H
    RLA
    LD H,A
    POP AF
    DEC A
    JP NZ,NextBit
    EX DE,HL                        ; HL = the quotient, DE = the remainder
    POP BC                          ; B = the quotient's sign
    PUSH DE
    JP FinishIntegerResult
.endproc

;; Makes DE and HL positive for an integer multiply or divide, leaving the result's sign in B bit 7.
;;
;; In:    DE = the first operand, HL = the second
;; Out:   HL = the first operand's absolute value, DE = the second's, B = the result's sign in bit 7,
;;          FAC = the first operand's absolute value, as an integer
;; Uses:  A, C
;; Also: IMULDV (L2BAS)
.proc MakeIntegersPositive
    LD A,H                          ; result is negative if the signs differ
    XOR D
    LD B,A                          ; B bit 7 = sign of the result
    CALL StoreAbsoluteInteger       ; absolute value of the second operand
    EX DE,HL                        ; now do the first operand
.endproc

;; Stores the absolute value of the integer in HL as the integer FAC.
;;
;; In:    HL = the integer
;; Out:   HL = FAC = its absolute value
;; Entry: BySign = A = the sign in bit 7 that decides whether to negate HL
;; Uses:  A, C
;; Also: INEGH (L2BAS)
.proc StoreAbsoluteInteger
    LD A,H
    ;; Also: INEGA (L2BAS)
    BySign:
    OR A
    JP P,SingleToInteger::StoreInteger ; already positive
.endproc

;; Negates the integer in HL and stores it as the integer FAC.
;;
;; In:    HL = the integer
;; Out:   HL = FAC = its negative, C = 0, carry = set unless HL was zero
;; Also: INEGHL (L2BAS)
.proc NegateIntegerInHl
    XOR A                           ; A = 0
    LD C,A                          ; C = 0, used by SubtractIntegers
    SUB L
    LD L,A
    LD A,C
    SBC A,H
    LD H,A
    JP SingleToInteger::StoreInteger
.endproc

;; Negates the integer FAC, turning the one overflow case (-32768) into single-precision 32768.
;;
;; In:    FAC = an integer
;; Out:   FAC = its negative
;; Also: INEG (GWBAS)
.proc NegateInteger
    LD HL,[AccumulatorLow]
    CALL NegateIntegerInHl          ; -32768 negated is still $8000
    LD A,H
    XOR $80                         ; is the result $8000?
    OR L
    RET NZ                          ; no, a valid integer
.endproc

;; Converts the unsigned 16-bit value in HL to single precision in the FAC.
;;
;; In:    HL = the value
;; Out:   FAC = the value, single precision
;; Also: INEG2 (GWBAS)
.proc UnsignedToSingle
    EX DE,HL                        ; 32768 must go to single precision
    CALL SetSingle                  ; ValueType = single
    XOR A                           ; A D E = 0, H, L as an unsigned value
.endproc

;; Converts the signed 24-bit value in A:D:E to single precision in the FAC.
;;
;; In:    A = the value's high byte, DE = its low 16 bits
;; Out:   FAC = the value, single precision
;; Also: INEGAD (GWBAS)
.proc SignedToSingle
    LD B,$98                        ; exponent for a 24-bit integer
    JP ByteToSingle::FromMantissa
.endproc

;; Takes the remainder of the integer DE divided by HL into the FAC (the MOD operator).
;;
;; The remainder has the sign of the dividend.
;;
;; In:    DE = the dividend, HL = the divisor
;; Out:   FAC = DE MOD HL, an integer
;; Errors: /0 error (division by zero) if HL is zero
;; Also: IMOD (GWBAS)
.proc ModuloIntegers
    PUSH DE                         ; keep the dividend, for its sign
    CALL DivideToInteger            ; DE = the remainder times 2
    XOR A
    ADD A,D                         ; halve it into HL
    RRA
    LD H,A
    LD A,E
    RRA
    LD L,A
    CALL SingleToInteger::SetInteger ; ValueType = integer
    POP AF                          ; A = the dividend's high byte
    JP StoreAbsoluteInteger::BySign ; give the remainder the dividend's sign
.endproc

;; Subtracts the double-precision <Argument> from the double-precision FAC.
;;
;; In:    FAC, Argument = double-precision numbers
;; Out:   FAC = FAC - <Argument>
;; Also: DSUB (GWBAS)
.proc SubtractDouble
    LD HL,ArgumentHigh              ; Argument's sign byte
    LD A,[HL]
    XOR $80                         ; flip its sign, so adding it subtracts
    LD [HL],A
.endproc

;; Adds the double-precision <Argument> to the double-precision FAC.
;;
;; The number with the smaller exponent goes to <Argument>, swapping them if need be, and is shifted right to line
;; up with the FAC; the mantissas are then added or, if the signs differ, subtracted.
;;
;; In:    FAC, Argument = double-precision numbers
;; Out:   FAC = FAC + <Argument>
;; Uses:  A, BC, DE, HL, ArgumentLow..Argument
;; Also: DADD (GWBAS)
.proc AddDouble
    LD HL,Argument                  ; Argument's exponent
    LD A,[HL]
    OR A
    RET Z                           ; adding zero changes nothing
    LD B,A                          ; B = Argument exponent, C = its high byte and sign
    DEC HL
    LD C,[HL]
    LD DE,Fac                       ; FAC's exponent
    LD A,[DE]
    OR A
    JP Z,LoadFromArg                ; FAC zero: the sum is just Argument
    SUB B                           ; A = how many bits Argument must be shifted down
    JP NC,Align                     ; Argument is the smaller, as needed
    CPL                             ; FAC is smaller: make the count positive
    INC A
    PUSH AF
    LD C,$08                        ; swap FAC and Argument, 8 bytes each
    INC HL                          ; HL = Argument exponent
    PUSH HL
    ;; Also: DADD1 (L2BAS)
    SwapByte:
    LD A,[DE]
    LD B,[HL]
    LD [HL],A
    LD A,B
    LD [DE],A
    DEC DE
    DEC HL
    DEC C
    JP NZ,SwapByte
    POP HL
    LD B,[HL]                       ; B = new Argument exponent
    DEC HL
    LD C,[HL]                       ; C = new Argument high byte and sign
    POP AF
    ;; Also: DADD2 (L2BAS)
    Align:
    CP $39                          ; 57 bits or more apart: Argument is too small to matter
    RET NC
    PUSH AF
    CALL UnpackSigns                ; hidden bits back, A bit 7 set if signs agree
    LD HL,ArgumentRound             ; Argument's round byte
    LD B,A                          ; B = add or subtract flag
    LD A,$00
    LD [HL],A                       ; clear both round bytes
    LD [AccumulatorRound],A
    POP AF
    LD HL,ArgumentHigh              ; align Argument with the FAC
    CALL ShiftDoubleRight
    LD A,B                          ; signs differ?
    OR A
    JP P,SubtractDoubleMantissas    ; yes, subtract
    LD A,[ArgumentRound]            ; bits shifted out of Argument become the round byte
    LD [AccumulatorRound],A
    CALL AddArgMantissa             ; signs agree, add the mantissas
    JP NC,RoundDouble               ; no carry out, just round
    EX DE,HL                        ; HL = FAC exponent
    INC [HL]                        ; carry out: bump the exponent
    JP Z,ReportUnpackedOverflow
    CALL ShiftDoubleRightOneBit     ; shift the carry back in at the top
    JP RoundDouble
.endproc

;; Subtracts the mantissas when the double add's signs differ, negating a negative result, then normalizes.
;;
;; In:    FAC, Argument = unpacked and aligned, ResultSign = the FAC's sign, complemented
;; Out:   FAC = the difference, normalized and rounded
;; Also: DADD3 (L2BAS)
.proc SubtractDoubleMantissas
    LD A,$9E                        ; SBC A,[HL]
    CALL AddOrSubtractArg           ; FAC mantissa less Argument's
    LD HL,ResultSign                ; sign byte, for NegateDoubleMantissa
    CALL C,NegateDoubleMantissa     ; borrow means the result came out negative
.endproc

;; Normalizes the double-precision FAC, shifting out leading zero bytes and bits, then rounds it.
;;
;; In:    FAC = unpacked, its mantissa from <AccumulatorRound> (the round byte) up
;; Out:   FAC = normalized and rounded, or zero
;; Errors: overflow (<ReportUnpackedOverflow>) if rounding carries out of the exponent
;; Also: DNORML (L2BAS)
.proc NormalizeDouble
    XOR A                           ; B counts the shift, as a negative number
    ;; Also: DNORM1 (L2BAS)
    CheckTopByte:
    LD B,A
    LD A,[AccumulatorHigh]          ; high byte zero, a whole byte can be shifted
    OR A
    JP NZ,CheckTopBit               ; nonzero, shift bit by bit
    LD HL,AccumulatorRound          ; start from the round byte, the lowest
    LD C,$08                        ; 8 bytes move up one place
    ;; Also: DNORM2 (L2BAS)
    ShiftByte:
    LD D,[HL]
    LD [HL],A                       ; A holds the lower byte, zero the first time
    LD A,D
    INC HL
    DEC C
    JP NZ,ShiftByte
    LD A,B                          ; shift count less 8
    SUB $08
    CP $C0                          ; all 64 bits shifted away?
    JP NZ,CheckTopByte
    JP SetZero                      ; the value is zero
    ;; Also: DNORM3 (L2BAS)
    ShiftBit:
    DEC B                           ; one more bit of shift
    LD HL,AccumulatorRound          ; the round byte, lowest of the 8
    CALL ShiftDoubleLeft
    OR A                            ; top bit set yet?
    ;; Also: DNORM5 (L2BAS)
    CheckTopBit:
    JP P,ShiftBit                   ; not normalized, keep shifting
    LD A,B                          ; A = bits shifted, as a negative number
    OR A
    JP Z,RoundDouble                ; no shift, go round
    LD HL,Fac
    ADD A,[HL]                      ; lower the exponent by the shift
    LD [HL],A
    JP NC,SetZero                   ; exponent went below zero
    RET Z                           ; exponent exactly zero is also a zero
.endproc

;; Rounds the double-precision FAC using its round byte and puts the sign back over the hidden bit.
;;
;; In:    FAC = unpacked and normalized, AccumulatorRound = the round byte, ResultSign = the sign, complemented
;; Out:   FAC = rounded and packed
;; Entry: ByA = A = the round byte
;; Errors: overflow (<ReportUnpackedOverflow>) if rounding carries out of the exponent. It returns here, and putting
;;   the sign on then makes a positive number the largest negative one
;; Also: DROUND (L2BAS)
.proc RoundDouble
    LD A,[AccumulatorRound]
    ;; Also: DROUNB (L2BAS)
    ByA:
    OR A                            ; top bit of the round byte set: round up
    CALL M,IncrementDoubleMantissa
    LD HL,ResultSign                ; unpacked sign byte, complemented
    LD A,[HL]
    AND $80                         ; keep only its sign bit
    DEC HL
    DEC HL
    XOR [HL]                        ; put the sign over the hidden bit
    LD [HL],A
    RET
.endproc

;; Increments the double-precision mantissa, carrying into the exponent.
;;
;; In:    FAC = unpacked
;; Out:   FAC = the mantissa plus 1 in its lowest bit
;; Errors: overflow (<ReportUnpackedOverflow>) if the exponent carries out
;; Uses:  B, HL
;; Also: DROUNA (L2BAS)
.proc IncrementDoubleMantissa
    LD HL,AccumulatorDoubleLow      ; FAC's low mantissa byte
    LD B,$07                        ; 7 mantissa bytes
    ;; Also: DRONA1 (L2BAS)
    NextByte:
    INC [HL]
    RET NZ                          ; no carry, finished
    INC HL
    DEC B
    JP NZ,NextByte
    INC [HL]                        ; all bytes wrapped to zero, bump the exponent
    JP Z,ReportUnpackedOverflow     ; exponent overflowed
    DEC HL
    LD [HL],$80                     ; mantissa becomes .5 at the new exponent
    RET
.endproc

;; Adds (A = $8E) or subtracts (A = $9E) <Argument>'s mantissa to or from the one in <NumberBuffer>, for <DivideDouble>.
;;
;; In:    A = $8E (ADC A,[HL]) to add or $9E (SBC A,[HL]) to subtract
;; Out:   NumberBuffer+27..NumberBuffer+33 = the result, carry = the carry or borrow out, DE = <NumberBuffer>+34
;; Uses:  A, C, HL
.proc AddArgToWork
    LD DE,NumberBuffer+27           ; the dividend's low byte
    LD HL,ArgumentLow
    JP AddOrSubtractMantissa::ToNumberAtDe
.endproc

;; Adds <Argument>'s 7-byte mantissa to the double-precision FAC's.
;;
;; In:    FAC, Argument = unpacked
;; Out:   AccumulatorDoubleLow..AccumulatorHigh = the sum, carry = the carry out, DE = FAC's exponent
;; Uses:  A, C, HL
.proc AddArgMantissa
    LD A,$8E                        ; ADC A,[HL]
.endproc

;; Adds (A = $8E) or subtracts (A = $9E) <Argument>'s 7-byte mantissa to or from the double-precision FAC's.
;;
;; In:    A = $8E (ADC A,[HL]) to add or $9E (SBC A,[HL]) to subtract
;; Out:   AccumulatorDoubleLow..AccumulatorHigh = the result, carry = the carry or borrow out, DE = FAC's exponent
;; Uses:  A, C, HL
.proc AddOrSubtractArg
    LD HL,ArgumentLow
.endproc

;; Adds or subtracts the 7-byte mantissa at HL to or from the double-precision FAC's.
;;
;; The operation is stored into <AddOrSubtractMantissa::Operation>, so the same loop adds or subtracts.
;;
;; In:    HL = the low byte of the other mantissa, A = $8E (ADC A,[HL]) or $9E (SBC A,[HL])
;; Out:   AccumulatorDoubleLow..AccumulatorHigh = the result, carry = the carry or borrow out, DE = FAC's exponent
;; Entry: ToNumberAtDe = DE = the low byte of the 7-byte number to change
;; Uses:  A, C, HL
;; Also: DADDFO (L2BAS)
.proc AddOrSubtractMantissa
    LD DE,AccumulatorDoubleLow
    ;; Also: DADDS (L2BAS)
    ToNumberAtDe:
    LD C,$07                        ; 7 bytes
    LD [Operation],A                ; the add or subtract
    XOR A                           ; clear carry for the first byte
    ;; Also: DADDL (L2BAS)
    NextByte:
    LD A,[DE]
    ;; Also: DADDOP (L2BAS)
    Operation:
    ADC A,[HL]                      ; self-modified: ADC A,[HL] or SBC A,[HL]
    LD [DE],A
    INC DE
    INC HL
    DEC C
    JP NZ,NextByte
    RET
.endproc

;; Complements the sign byte at HL and negates the 8-byte double-precision mantissa, round byte included.
;;
;; In:    HL = the sign byte (<ResultSign>)
;; Out:   AccumulatorRound..AccumulatorHigh = negated
;; Uses:  A, BC, HL
;; Also: DNEGR (L2BAS)
.proc NegateDoubleMantissa
    LD A,[HL]                       ; unpacked sign byte
    CPL
    LD [HL],A
    LD HL,AccumulatorRound          ; start at the round byte
    LD B,$08                        ; 8 bytes, round byte included
    XOR A                           ; clear borrow, C = 0
    LD C,A
    ;; Also: DNEGR1 (L2BAS)
    NextByte:
    LD A,C
    SBC A,[HL]                      ; 0 minus the byte, with borrow
    LD [HL],A
    INC HL
    DEC B
    JP NZ,NextByte
    RET
.endproc

;; Stores C at HL, then shifts the 8-byte number ending at HL right by A bits.
;;
;; In:    HL = the number's top byte, C = the value for it, A = the bit count
;; Out:   A = 0, with the number shifted
;; Entry: ByByte = shifts one byte, then A more bits, WithCarry = shifts D bits, carry entering the first, the
;;   top at HL
;; Uses:  C, DE
;; Keeps: B, HL
;; Also: DSHFTR (L2BAS)
.proc ShiftDoubleRight
    LD [HL],C                       ; put the unpacked high byte back first
    PUSH HL
    ;; Also: DSHFR1 (L2BAS)
    CheckCount:
    SUB $08                         ; at least 8 bits still to shift?
    JP C,ShiftBits                  ; no, finish bit by bit
    POP HL
    ;; Also: DSHFRM (L2BAS)
    ByByte:
    PUSH HL
    LD DE,$0800                     ; E = 0 enters the top, D counts 8 bytes
    ;; Also: DSHFR2 (L2BAS)
    MoveByte:
    LD C,[HL]                       ; move each byte down one place
    LD [HL],E
    LD E,C
    DEC HL
    DEC D
    JP NZ,MoveByte
    JP CheckCount
    ;; Also: DSHFR3 (L2BAS)
    ShiftBits:
    ADD A,$09                       ; A = bits left to shift plus one
    LD D,A
    ;; Also: DSHFR4 (L2BAS)
    NextBit:
    XOR A                           ; zero carry enters the top bit
    POP HL                          ; HL = top byte of the number
    DEC D
    RET Z
    ;; Also: DSHFRA (L2BAS)
    WithCarry:
    PUSH HL
    LD E,$08                        ; 8 bytes per bit shift
    ;; Also: DSHFR5 (L2BAS)
    RotateByte:
    LD A,[HL]
    RRA                             ; shift right through carry
    LD [HL],A
    DEC HL
    DEC E
    JP NZ,RotateByte
    JP NextBit
.endproc

;; Shifts the double-precision FAC's mantissa right one bit, carry entering the top.
;;
;; In:    carry = the bit for the top
;; Out:   AccumulatorRound..AccumulatorHigh = shifted, A = 0
;; Uses:  DE, HL
;; Also: DSHFRB (L2BAS)
.proc ShiftDoubleRightOneBit
    LD HL,AccumulatorHigh           ; the FAC's high byte
    LD D,$01                        ; one bit
    JP ShiftDoubleRight::WithCarry
.endproc

;; Rotates the 8-byte number at HL left one bit through carry, low byte first.
;;
;; In:    HL = the low byte, carry = the bit for the bottom
;; Out:   carry = the bit out of the top, HL = past the top byte
;; Entry: NextByte = C = the byte count
;; Uses:  A, C
;; Also: DSHFLC (L2BAS)
.proc ShiftDoubleLeft
    LD C,$08                        ; 8 bytes
    ;; Also: DSHFTL (L2BAS)
    NextByte:
    LD A,[HL]
    RLA                             ; shift left through carry
    LD [HL],A
    INC HL
    DEC C
    JP NZ,NextByte
    RET
.endproc

;; Multiplies the double-precision FAC by the double-precision <Argument>.
;;
;; The multiplier, copied to <NumberBuffer>, is taken a bit at a time from the bottom: <Argument> is added for each 1,
;; and the product shifted right each time.
;;
;; In:    FAC, Argument = double-precision numbers
;; Out:   FAC = FAC * <Argument>
;; Errors: overflow (<ReportProductOverflow>) if the product is too big
;; Also: DMULT (GWBAS)
.proc MultiplyDouble
    CALL GetSingleSign              ; is the FAC zero?
    RET Z                           ; zero times anything is zero
    LD A,[Argument]                 ; is Argument zero?
    OR A
    JP Z,SetZero                    ; then so is the product
    CALL CombineArgExponents::ForMultiply ; add exponents and work out the result sign
    CALL MoveMantissaToWork         ; multiplier to NumberBuffer, FAC zeroed for the product
    LD [HL],C                       ; clear the FAC's round byte
    INC DE                          ; DE = low byte of the multiplier copy
    LD B,$07                        ; 7 multiplier bytes
    ;; Also: DMULT2 (L2BAS)
    NextByte:
    LD A,[DE]                       ; next multiplier byte
    INC DE
    OR A                            ; a zero byte only shifts the product
    PUSH DE                         ; keep the multiplier pointer
    JP Z,ShiftByte
    LD C,$08                        ; 8 bits in this byte
    ;; Also: DMULT3 (L2BAS)
    NextBit:
    PUSH BC                         ; keep the byte and bit counters
    RRA                             ; next multiplier bit into carry
    LD B,A                          ; B keeps the bits still to test
    CALL C,AddArgMantissa           ; bit set, add the multiplicand Argument
    CALL ShiftDoubleRightOneBit     ; shift the product right a bit
    LD A,B
    POP BC
    DEC C
    JP NZ,NextBit
    ;; Also: DMULT4 (L2BAS)
    CountByte:
    POP DE                          ; multiplier pointer back
    DEC B                           ; another multiplier byte?
    JP NZ,NextByte
    JP NormalizeDouble              ; normalize and round the product
    ;; Also: DMULT5 (L2BAS)
    ShiftByte:
    LD HL,AccumulatorHigh
    CALL ShiftDoubleRight::ByByte   ; shift the product down a byte
    JP CountByte
.endproc

;; Holds the double-precision constant 0.1, which <DivideDoubleByTen> multiplies a small number by.
DoubleOneTenth:
    .byte $CD, $CC, $CC, $CC, $CC, $CC, $4C, $7D ; 0.1
    ; The double-precision 10.0: its low four bytes, then SingleTen, its high half.
    .byte $00, $00, $00, $00

;; Holds the single-precision constant 10.0, which is also the high half of the double-precision 10.0.
;; Also: FTEN (L2BAS)
SingleTen:
    .byte $00, $00, $20, $84        ; 10.0

;; Divides the double-precision FAC by 10.
;;
;; A number with an exponent below $41 is multiplied by <DoubleOneTenth>. Any other is divided by a series:
;; x/10 = (x/2 + x/4) * (1 + 1/16 + 1/256 + ...) / 8, adding 15 terms with <Argument> shifted 4 bits further
;; each time, which only needs <AddDouble> and the exponent.
;;
;; In:    FAC = a double-precision number
;; Out:   FAC = the number / 10
;; Uses:  A, BC, DE, HL, ArgumentLow..Argument
;; Also: DDIV10 (L2BAS)
.proc DivideDoubleByTen
    LD A,[Fac]
    CP $41                          ; too small for the series?
    JP NC,BySeries
    LD DE,DoubleOneTenth            ; then multiply by 0.1
    LD HL,ArgumentLow
    CALL CopyNumber
    JP MultiplyDouble
    BySeries:
    LD A,[AccumulatorHigh]
    OR A
    JP P,Halve                      ; positive
    AND $7F                         ; negative: work on its absolute value
    LD [AccumulatorHigh],A
    LD HL,NegateFloat               ; and negate it on the way out
    PUSH HL
    Halve:
    CALL HalveNumber                ; FAC = x/2
    LD DE,AccumulatorDoubleLow
    LD HL,ArgumentLow
    CALL CopyNumber                 ; Argument = x/2
    CALL HalveNumber                ; FAC = x/4
    CALL AddDouble                  ; FAC = 3x/4
    LD DE,AccumulatorDoubleLow
    LD HL,ArgumentLow
    CALL CopyNumber                 ; Argument = 3x/4
    LD A,$0F                        ; 15 more terms
    NextTerm:
    PUSH AF
    CALL DivideArgBy16              ; Argument / 16
    CALL PushArg                    ; AddDouble changes Argument, so keep it
    CALL AddDouble
    LD HL,ArgumentHigh
    CALL PopArg
    POP AF
    DEC A
    JP NZ,NextTerm
    CALL HalveNumber                ; 4x/5 divided by 8
    CALL HalveNumber
.endproc

;; Halves the FAC by decrementing its exponent, making it zero on underflow.
;;
;; In:    FAC = a nonzero number
;; Out:   FAC = the number / 2, or 0 on underflow
;; Uses:  A, HL
.proc HalveNumber
    LD HL,Fac
    DEC [HL]
    RET NZ
    JP SetZero
.endproc

;; Divides <Argument> by 16 by lowering its exponent by 4, stopping if it reaches zero.
;;
;; In:    Argument = a double-precision number
;; Out:   Argument = the number / 16, or a zero exponent
;; Uses:  A, HL
.proc DivideArgBy16
    LD HL,Argument
    LD A,$04
    NextBit:
    DEC [HL]
    RET Z
    DEC A
    JP NZ,NextBit
    RET
.endproc

;; Pushes <Argument>'s 8 bytes onto the stack, under the return address.
;;
;; In:    Argument = a double-precision number
;; Out:   SP = at the copy of <Argument>, four words
;; Uses:  A, BC, DE, HL
.proc PushArg
    POP DE                          ; the return address
    LD A,$04
    LD HL,ArgumentLow
    NextWord:
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH BC
    DEC A
    JP NZ,NextWord
    PUSH DE
    RET
.endproc

;; Pops the 8 bytes <PushArg> pushed back into <Argument>.
;;
;; In:    SP = at the copy of <Argument>, under the return address
;; Out:   Argument = restored
;; Uses:  A, BC, DE, HL
.proc PopArg
    POP DE                          ; the return address
    LD A,$04
    LD HL,Argument
    NextWord:
    POP BC
    LD [HL],B
    DEC HL
    LD [HL],C
    DEC HL
    DEC A
    JP NZ,NextWord
    PUSH DE
    RET
.endproc

;; Divides the double-precision FAC by the double-precision <Argument>.
;;
;; The dividend, copied to <NumberBuffer> with an extra byte on top, has <Argument> subtracted from it, and added back
;; if it did not fit; each step shifts a quotient bit into the FAC and the dividend left.
;;
;; In:    FAC, Argument = double-precision numbers
;; Out:   FAC = FAC / <Argument>
;; Errors: division by zero (<ReportDivisionByZero::OfDouble>) if <Argument> is zero, overflow
;;   (<ReportUnpackedOverflow>) if the quotient is too big, except that a combined exponent of $FF goes round past zero
;;   unnoticed: `PRINT 1D38/.25#` gives 3.454467422037778D-39
;; Also: DDIV (GWBAS)
.proc DivideDouble
    LD A,[Argument]                 ; exponent of Argument, the divisor
    OR A
    JP Z,ReportDivisionByZero::OfDouble ; dividing by zero
    LD A,[Fac]
    OR A
    JP Z,SetZero                    ; zero divided by anything is zero
    CALL CombineArgExponents        ; subtract exponents, work out the sign
    INC [HL]                        ; exponent + 2 to suit the divide loop
    INC [HL]
    JP Z,ReportUnpackedOverflow
    CALL MoveMantissaToWork         ; dividend to NumberBuffer, FAC zeroed for the quotient
    LD HL,NumberBuffer+34           ; an extra high byte above the dividend
    LD [HL],C                       ; C = 0 here
    LD B,C                          ; B = 0 until a quotient 1 bit appears
    ;; Also: DDIV1 (L2BAS)
    NextBit:
    LD A,$9E                        ; SBC A,[HL]
    CALL AddArgToWork               ; try subtracting the divisor
    LD A,[DE]                       ; borrow through the extra high byte
    SBC A,C
    CCF                             ; carry now set if the divisor fitted
    JP C,Fits                       ; fitted, quotient bit is 1
    LD A,$8E                        ; ADC A,[HL]
    CALL AddArgToWork               ; did not fit: add the divisor back
    XOR A                           ; quotient bit is 0
    .byte $DA                       ; JP C,nn, never taken: skips the next two instructions
    ;; Also: DDIV2 (L2BAS)
    Fits:
    LD [DE],A                       ; keep the new extra byte
    INC B                           ; a quotient 1 bit has been seen
    LD A,[AccumulatorHigh]          ; is the quotient's top bit set yet?
    INC A                           ; sign flag from A, carry kept
    DEC A
    RRA                             ; carry (the next bit) into bit 7 for rounding
    JP M,RoundDouble::ByA           ; quotient complete, round with it
    RLA                             ; carry back = the new quotient bit
    LD HL,AccumulatorDoubleLow      ; shift the bit into the quotient
    LD C,$07
    CALL ShiftDoubleLeft::NextByte
    LD HL,NumberBuffer+27           ; and the dividend left a bit
    CALL ShiftDoubleLeft
    LD A,B                          ; any quotient 1 bit yet?
    OR A
    JP NZ,NextBit                   ; yes, keep dividing
    LD HL,Fac                       ; leading zero: lower the exponent instead
    DEC [HL]
    JP NZ,NextBit
    JP SetZero                      ; exponent ran out: the quotient is zero
.endproc

;; Saves C as <Argument>'s high byte, moves the FAC's 7-byte mantissa below HL to <NumberBuffer> and zeroes it.
;;
;; In:    HL = the FAC's exponent, C = <Argument>'s unpacked high byte
;; Out:   NumberBuffer+27..NumberBuffer+33 = the mantissa, AccumulatorDoubleLow..AccumulatorHigh = 0, C = 0,
;;   DE = <NumberBuffer>+26, HL = <AccumulatorRound>
;; Uses:  A, B
;; Also: DMULDV (L2BAS)
.proc MoveMantissaToWork
    LD A,C                          ; unpacked high byte of Argument
    LD [ArgumentHigh],A
    DEC HL                          ; HL = FAC high mantissa byte
    LD DE,NumberBuffer+33           ; the copy's top byte
    LD BC,$0700                     ; 7 bytes, C = 0 to clear the FAC
    ;; Also: DMLDV1 (L2BAS)
    NextByte:
    LD A,[HL]
    LD [DE],A
    LD [HL],C
    DEC DE
    DEC HL
    DEC B
    JP NZ,NextByte
    RET
.endproc

;; Multiplies the double-precision FAC by 10: times 4 by the exponent, plus the original, times 2.
;;
;; In:    FAC = a double-precision number
;; Out:   FAC = the number * 10
;; Errors: overflow (<ReportUnpackedOverflow>) if it is too big
;; Uses:  A, BC, DE, HL, ArgumentLow..Argument
;; Also: DMUL10 (L2BAS)
.proc MultiplyDoubleByTen
    CALL StoreInArg                 ; copy the FAC to Argument
    EX DE,HL
    DEC HL
    LD A,[HL]                       ; FAC exponent
    OR A
    RET Z                           ; zero times 10 is zero
    ADD A,$02                       ; exponent + 2 multiplies by 4
    JP C,ReportUnpackedOverflow
    LD [HL],A
    PUSH HL
    CALL AddDouble                  ; plus the original gives 5 times
    POP HL
    INC [HL]                        ; double it, giving 10 times
    RET NZ                          ; done unless the exponent wrapped to zero
    JP ReportUnpackedOverflow
.endproc

;; Converts the number text at HL into the FAC as double precision.
;;
;; In:    HL = the text, at the number
;; Out:   HL = the text after the number, FAC = the number, double precision unless a ! or % suffix says otherwise
;; See:   <ParseNumber>
;; Also: FINDBL (GWBAS)
.proc ParseDouble
    CALL SetZero                    ; FAC = 0
    CALL SingleToDouble::SetDouble  ; ValueType = double
    .byte $F6                       ; OR n: skips the XOR A, so zero is clear and the type stays double
.endproc

;; Converts the number text at HL into the FAC, choosing the type from the number (Microsoft's `FIN`).
;;
;; The value is built as an integer while it fits, then single precision up to seven digits, then double. An E or D
;; exponent (lowercase too), a decimal point or a %, ! or # suffix forces a type. An "E" that starts ELSE or EQV ends
;; the number. Text starting with & is an octal or hex constant. While it runs, <OverflowPrint> = 1, so an overflow is
;; reported only once; <SaveOverflowState>, its return, keeps <OverflowPrint> in <OverflowSaved> for INPUT.
;;
;; In:    HL = the text, at the number
;; Out:   HL = the text after the number, FAC = the number, ValueType = its type
;; Uses:  A, BC, DE
;; Also: FIN (GWBAS)
.proc ParseNumber
    XOR A                           ; zero: the number starts as integer zero
    LD BC,SaveOverflowState         ; return through SaveOverflowState
    PUSH BC
    PUSH AF
    LD A,$01                        ; report an overflow only once
    LD [OverflowPrint],A
    POP AF
    EX DE,HL                        ; text pointer to DE meanwhile
    LD BC,$00FF                     ; B = digits after the point, C = $FF no point yet
    LD H,B
    LD L,B
    CALL Z,SingleToInteger::StoreInteger ; FAC = integer 0, unless entered from ParseDouble
    EX DE,HL
    LD A,[HL]                       ; first character of the number
    CP '&'                          ; an octal or hex constant
    JP Z,ReadRadixConstant
    CP '-'                          ; leading minus sign?
    PUSH AF                         ; zero flag kept, to negate at the end
    JP Z,NextCharacter              ; skip past the sign
    CP '+'                          ; a leading plus is skipped too
    JP Z,NextCharacter
    DEC HL                          ; no sign, so reread the first character
    NextCharacter:
    CALL GetNextCharacter           ; next character, carry set for a digit
    JP C,ParseDigit
    CP '.'                          ; decimal point
    JP Z,ParseDecimalPoint
    CP 'e'                          ; an exponent, lowercase or capital
    JP Z,CheckExponent
    CP 'E'
    CheckExponent:
    JP NZ,CheckSuffix
    PUSH HL                         ; an E: does ELSE or EQV start here?
    CALL GetNextCharacter
    CP 'l'
    JP Z,EndWordCheck
    CP 'L'
    JP Z,EndWordCheck
    CP 'q'
    JP Z,EndWordCheck
    CP 'Q'
    EndWordCheck:
    POP HL
    JP Z,KeywordFollows             ; yes: the number ends before the E
    LD A,[ValueType]                ; an exponent: a double stays double
    CP $08
    JP Z,ParseExponent
    LD A,$00                        ; anything else becomes single
    JP ParseExponent
    KeywordFollows:
    LD A,[HL]                       ; A = the E again, which ends the number
    CheckSuffix:
    CP '%'                          ; % suffix makes it an integer
    JP Z,ParseIntegerSuffix
    CP '#'                          ; # suffix makes it double
    JP Z,ParseDoubleSuffix
    CP '!'                          ; ! suffix makes it single
    JP Z,ParseDoubleSuffix::ForSingle
    CP 'd'                          ; D: exponent, double precision
    JP Z,ParseExponent
    CP 'D'
    JP NZ,FinishNumber              ; none of these ends the number
.endproc

;; Reads an exponent after its E or D, and goes on to scale the number by it.
;;
;; In:    A = nonzero for double precision, zero for single, HL = the text, at the E or D, SP = at the
;;          sign flags, over <SaveOverflowState>
;; Entry: NextDigit = reads the next exponent digit, with D $FF for a negative exponent and E the exponent so far
;; Also: FINEX (L2BAS)
.proc ParseExponent
    OR A                            ; zero flag picks single precision, nonzero double
    CALL ConvertToFloat             ; make the FAC single or double
    CALL GetNextCharacter           ; first character after the E or D
    CALL ReadExponentSign           ; a sign: D = $FF for minus, or reread a digit
    ;; Also: FINEC (L2BAS)
    NextDigit:
    CALL GetNextCharacter           ; next exponent character
    JP C,ParseExponentDigit         ; add the digit into the exponent in E
    INC D                           ; D becomes zero if the exponent is negative
    JP NZ,FinishNumber              ; positive exponent
    XOR A                           ; negate the exponent
    SUB E
    LD E,A
.endproc

;; Ends the number: scales it by its power of ten, applies its sign, and makes -32768 an integer.
;;
;; In:    E = the exponent, B = the digits after the point, HL = the text after the number, SP = at
;;          the sign flags, over <SaveOverflowState>
;; Out:   HL = the text after the number, FAC = the number
;; Also: FINE (L2BAS)
.proc FinishNumber
    PUSH HL
    LD A,E                          ; A = exponent less the digits after the point
    SUB B
    LD E,A
    ;; Also: FINE2 (L2BAS)
    Scale:
    CALL P,ScaleUp                  ; positive: multiply by 10 once
    CALL M,ScaleDown                ; negative: divide by 10 once
    JP NZ,Scale                     ; until the power of ten is used up
    POP HL
    POP AF                          ; zero flag from the leading minus test
    PUSH HL
    CALL Z,NegateNumber             ; leading minus: negate
    POP HL
    CALL TestValueType              ; 32768 parsed as a negative may need to be an int
    RET PE                          ; not single precision, so not -32768
    PUSH HL
    LD HL,PopHlAndReturn            ; restores the text pointer either way
    PUSH HL
    CALL CheckLowestInteger         ; becomes integer -32768 if that is the value
    RET
.endproc

;; Handles a decimal point while parsing a number, ending the number at a second one.
;;
;; In:    C = $FF before the first point, HL = the text, at the point
;; Also: FINDP (L2BAS)
.proc ParseDecimalPoint
    CALL TestValueType
    INC C                           ; C goes $FF to 0 on the first decimal point
    JP NZ,FinishNumber              ; a second decimal point ends the number
    CALL C,ConvertToFloat           ; an integer becomes single (carry from the type test, zero from the INC)
    JP ParseNumber::NextCharacter
.endproc

;; Ends a number with a % suffix, making it an integer.
;;
;; In:    HL = the text, at the %, SP = at the sign flags, over <SaveOverflowState>
;; Also: FININT (L2BAS)
.proc ParseIntegerSuffix
    CALL GetNextCharacter           ; skip the %
    POP AF                          ; the sign flags
    PUSH HL
    LD HL,PopHlAndReturn            ; last, restore the text pointer
    PUSH HL
    LD HL,CintFunction              ; before that, make it an integer
    PUSH HL
    PUSH AF                         ; the sign flags back for FinishNumber
    JP FinishNumber
.endproc

;; Ends a number with a # (<ParseDoubleSuffix>) or ! (<ParseDoubleSuffix::ForSingle>) suffix, making it double or
;; single precision.
;;
;; In:    HL = the text, at the suffix, A = '#'
;; Entry: ForSingle = zero = set for single precision, clear for double
;; Also: FINDBF (L2BAS)
.proc ParseDoubleSuffix
    OR A                            ; nonzero picks double precision for the # suffix
    ;; Also: FINSNF (L2BAS)
    ForSingle:
    CALL ConvertToFloat
    CALL GetNextCharacter           ; skip the suffix
    JP FinishNumber
.endproc

;; Forces the FAC to single (zero set) or double (zero clear) precision.
;;
;; In:    zero = set for single precision, clear for double
;; Keeps: BC, DE, HL
;; Also: FINFRC (L2BAS)
.proc ConvertToFloat
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL Z,CsngFunction             ; zero from the caller selects single precision
    POP AF
    CALL NZ,CdblFunction            ; nonzero selects double precision instead
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Returns if zero is set; otherwise multiplies the FAC by 10 and decrements A.
;;
;; In:    A = the power of ten still to apply, zero = set if none
;; Out:   A = one less, zero = set if it is used up
;; Entry: ByTen = multiplies without testing zero
;; Also: FINMUL (L2BAS)
.proc ScaleUp
    RET Z                           ; nothing left to scale
    ;; Also: FINMLT (L2BAS)
    ByTen:
    PUSH AF
    CALL TestValueType
    PUSH AF                         ; keep the type flags for the second test
    CALL PO,MultiplyByTen           ; single: times 10
    POP AF
    CALL PE,MultiplyDoubleByTen     ; double: times 10
    POP AF
.endproc

;; Decrements A and returns.
;;
;; In:    A = a count
;; Out:   A = the count less 1, zero = set if it is used up
;; Also: DCRART (L2BAS)
.proc DecrementAAndReturn
    DEC A
    RET
.endproc

;; Divides the FAC by 10 and increments A.
;;
;; In:    A = the negative power of ten still to apply
;; Out:   A = one more, zero = set if it is used up
;; Keeps: DE, HL
;; Also: FINDIV (L2BAS)
.proc ScaleDown
    PUSH DE
    PUSH HL
    PUSH AF
    CALL TestValueType
    PUSH AF                         ; keep the type flags for the second test
    CALL PO,DivideByTen             ; single: divided by 10
    POP AF
    CALL PE,DivideDoubleByTen       ; double: divided by 10
    POP AF
    POP HL
    POP DE
    INC A                           ; one fewer digit past the decimal point to undo
    RET
.endproc

;; Adds the digit at HL into the number being parsed, as an integer while it fits, else as a single or
;; double.
;;
;; In:    HL = the text, at the digit, carry = set, B = the digits after the point, C = $FF before the
;;          point and 0 after
;; Out:   B = the digits after the point, this one included if it follows the point (going on at
;;   <ParseNumber::NextCharacter>)
;; Also: FINDIG (L2BAS)
.proc ParseDigit
    PUSH DE
    LD A,B                          ; C is $FF before the point and 0 after, carry is set for a digit
    ADC A,C
    LD B,A                          ; B counts this digit only if it follows the decimal point
    PUSH BC
    PUSH HL
    LD A,[HL]
    SUB '0'                         ; A = the digit's value 0 to 9
    PUSH AF
    CALL TestValueType
    JP P,AddToFloat
    LD HL,[AccumulatorLow]
    LD DE,$0CCD                     ; 3277: from here, ten times the value overflows an integer
    CALL CompareHlDe
    JP NC,ToSingle                  ; too big to stay an integer, switch to single precision
    LD D,H
    LD E,L
    ADD HL,HL                       ; HL = value times 4
    ADD HL,HL
    ADD HL,DE                       ; HL = value times 5
    ADD HL,HL                       ; HL = value times 10
    POP AF
    LD C,A                          ; BC = digit, B is 0 since an integer has no decimal point
    ADD HL,BC
    LD A,H
    OR A
    JP M,PushDigit                  ; sign bit set means 32767 was exceeded
    LD [AccumulatorLow],HL
    ;; Also: FINDGE (L2BAS)
    Finish:
    POP HL
    POP BC
    POP DE
    JP ParseNumber::NextCharacter
    ;; Also: FINDG1 (L2BAS)
    PushDigit:
    LD A,C                          ; put the digit back on the stack for the single-precision path
    PUSH AF
    ;; Also: FINDG2 (L2BAS)
    ToSingle:
    CALL IntegerToSingle            ; the integer to single precision
    SCF                             ; carry tells ParseDigit::AddToFloat the value is single, not double
    ;; Also: FINDGV (L2BAS)
    AddToFloat:
    JP NC,AddToDouble               ; no carry means the value is already double precision
    LD BC,$9474                     ; BCDE = 1E6 in single precision
    LD DE,$2400
    CALL CompareSingle
    JP P,ToDouble                   ; an eighth digit would lose precision in single, go double
    CALL MultiplyByTen              ; times 10
    POP AF                          ; A = the digit value
    CALL AddByteToSingle            ; plus the digit
    JP Finish
    ;; Also: FINDG3 (L2BAS)
    ToDouble:
    CALL SingleToDouble             ; to double precision
    ;; Also: FINDGD (L2BAS)
    AddToDouble:
    CALL MultiplyDoubleByTen
    CALL StoreInArg                 ; move the scaled value to Argument for the addition
    POP AF                          ; A = the digit value
    CALL ByteToSingle               ; float it
    CALL SingleToDouble             ; as a double
    CALL AddDouble                  ; value = value * 10 + digit
    JP Finish
.endproc

;; Adds the signed byte in A to the single-precision FAC.
;;
;; In:    A = the byte, FAC = a single-precision number
;; Out:   FAC = the sum
;; Also: FINLOG (L2BAS)
.proc AddByteToSingle
    CALL PushSingle                 ; the FAC to the stack
    CALL ByteToSingle               ; FAC = A, floated
.endproc

;; Pops a single-precision number off the stack into BCDE and adds it to the FAC.
;;
;; In:    SP = at the number, then the return address
;; Out:   FAC = the FAC plus the number
;; Also: FADDT (L2BAS)
.proc AddPushedSingle
    POP BC                          ; BCDE = the saved number off the stack
    POP DE
    JP AddSingle
.endproc

;; Adds a digit into the exponent being parsed in E, capping the exponent at 127 past two digits.
;;
;; In:    E = the exponent so far, HL = the text, at the digit
;; Out:   E = the exponent with the digit added, or 127 (going on at <ParseExponent::NextDigit>)
;; Also: FINEDG (L2BAS)
.proc ParseExponentDigit
    LD A,E
    CP $0A                          ; exponent already two digits long
    JP NC,TooLarge
    RLCA                            ; A = exponent times 4
    RLCA
    ADD A,E                         ; A = exponent times 5
    RLCA                            ; A = exponent times 10
    ADD A,[HL]
    SUB '0'                         ; remove the ASCII bias from the digit just added
    LD E,A
    .byte $FA                       ; JP M,nn: skips the LD E,$7F (not taken: the exponent is under 100)
    ;; Also: FINEDO (L2BAS)
    TooLarge:
    LD E,$7F                        ; cap at 127, already far past the range of any number
    JP ParseExponent::NextDigit
.endproc

;; Reports an overflow in a multiply or divide, the result's sign being the operands' signs combined.
;;
;; A quotient whose exponent overflows only in <DivideSingle>'s two INCs comes here with the hidden bits already set
;; over the signs, so it is always positive.
;;
;; In:    FAC = the first operand, C = the second's high byte (single precision) or <Argument>'s (double)
;; Out:   FAC = the largest number of that sign
;; Errors: OV error if error trapping is on
;; See:   <HandleOverflow>
.proc ReportProductOverflow
    PUSH HL
    LD HL,AccumulatorHigh           ; the FAC's sign
    CALL TestValueType
    JP PO,Single
    LD A,[ArgumentHigh]             ; double: Argument's sign
    JP CombineSigns
    Single:
    LD A,C                          ; single: the sign in C
    CombineSigns:
    XOR [HL]                        ; the result's sign into carry
    RLA
    POP HL
    JP HandleOverflow
.endproc

;; Drops two words from the stack and reports an overflow with the FAC's sign.
;;
;; See:   <HandleOverflow>
.proc PopAndReportOverflow
    POP AF
    POP AF
.endproc

;; Reports an overflow with the FAC's sign.
;;
;; See:   <HandleOverflow>
.proc ReportOverflow
    LD A,[AccumulatorHigh]          ; the FAC's sign into carry
    RLA
    JP HandleOverflow
.endproc

;; Drops a word from the stack and reports an overflow with the sign of the unpacked FAC.
;;
;; See:   <HandleOverflow>
.proc PopAndReportUnpackedOverflow
    POP AF
.endproc

;; Reports an overflow of an add, a rounding or a multiply on the unpacked FAC, with its sign.
;;
;; See:   <HandleOverflow>
.proc ReportUnpackedOverflow
    LD A,[ResultSign]               ; the complemented sign
    CPL
    RLA                             ; the sign into carry
    JP HandleOverflow
.endproc

;; Reports a division by zero, the sign of the infinity being C's top bit (a single-precision divide).
;;
;; Entry: OfDouble = the sign is <Argument>'s (a double-precision divide), BySign = the sign is in A's top bit
;; See:   <HandleOverflow>
.proc ReportDivisionByZero
    LD A,C
    JP BySign
    OfDouble:
    LD A,[ArgumentHigh]
    ;; Also: DIV0S (GWBAS)
    BySign:
    RLA                             ; the sign into carry
    LD HL,DivisionByZeroMessage     ; "Division by zero" instead of "Overflow"
    LD [MathErrorMessage],HL
.endproc

;; Handles an overflow or a division by zero, as an error if error trapping is on, otherwise as a warning.
;;
;; Without trapping, the message (<MathErrorMessage>) is printed, unless <OverflowPrint> says one was printed already
;; during <ParseNumber> or a function; then the FAC is set to the largest number of the result's sign, and the
;; arithmetic goes on. <MathErrorMessage> is set back to "Overflow" either way.
;;
;; In:    carry = set if the result is negative, MathErrorMessage = the message
;; Out:   FAC = the largest number of that sign, for its type
;; Errors: OV or /0 error if error trapping is on (<ErrorTrap> is nonzero)
;; Keeps: AF, BC, DE, HL
;; Also: OVFLS (GWBAS)
.proc HandleOverflow
    PUSH HL
    PUSH BC
    PUSH DE
    PUSH AF
    PUSH AF                         ; the sign, for choosing the infinity
    LD HL,[ErrorTrap]               ; trapping errors?
    LD A,H
    OR L
    JP NZ,StoreLargest              ; yes: no message
    LD HL,OverflowPrint             ; 0 always prints, 1 prints once, 2 not again
    LD A,[HL]
    OR A
    JP Z,PrintMessage
    DEC A
    JP NZ,StoreLargest
    INC [HL]                        ; 1 becomes 2
    PrintMessage:
    LD HL,[MathErrorMessage]        ; print the message
    CALL PrintToConsole
    LD [CursorColumn],A
    LD A,Ascii::CR                  ; carriage return
    CALL PrintCharacterToConsole
    LD A,Ascii::LF                  ; line feed
    CALL PrintCharacterToConsole
    StoreLargest:
    POP AF                          ; carry = the sign
    LD HL,AccumulatorLow
    LD DE,LargestPositive
    JP NC,CopySingle
    LD DE,LargestNegative
    CopySingle:
    CALL CopyFourBytes              ; the largest single of that sign
    CALL TestValueType
    JP C,RestoreMessage             ; not double precision
    LD HL,AccumulatorDoubleLow      ; double: its low four bytes all ones
    LD DE,LargestNegative
    CALL CopyFourBytes
    RestoreMessage:
    LD HL,[ErrorTrap]
    LD A,H
    OR L
    LD HL,[MathErrorMessage]        ; HL = the message used
    LD DE,OverflowMessage
    EX DE,HL
    LD [MathErrorMessage],HL        ; back to "Overflow" for next time
    JP Z,GoOn                       ; not trapping: carry on
    CALL CompareHlDe                ; trapping: which error?
    JP Z,OverflowError
    JP DivisionByZeroError
    GoOn:
    POP AF
    POP DE
    POP BC
    POP HL
    RET
.endproc

;; Holds the largest positive single-precision number, which <HandleOverflow> gives for an overflow.
LargestPositive:
    .byte $FF, $FF, $7F, $FF        ; 1.70141E+38

;; Holds the largest negative single-precision number, whose bytes also fill a double's low half.
LargestNegative:
    .byte $FF, $FF, $FF, $FF        ; -1.70141E+38
