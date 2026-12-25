; retrocore: style=strict

;; Subtracts the double-precision <Argument> from the double-precision <Accumulator>.
;;
;; <Argument>'s sign is flipped and the sum taken by <AddDouble>; <Argument> is changed.
;;
;; In: Accumulator, Argument = double-precision numbers
;; Out: Accumulator = <Accumulator> - <Argument>
;; Errors: Overflow
;; Also: DECSUB (MSX2TH)
.proc SubtractDouble
    LD HL,Argument
    LD A,[HL]
    OR A
    RET Z
    XOR $80                             ; flip Argument's sign
    LD [HL],A
    JR AddDouble::Add                   ; and add
.endproc

;; Adds the number at HL to the <Accumulator>, both double precision, for <NextLoopStatement>'s double-precision step
;; (<StepFloatLoop>).
;;
;; In: HL = the number, ValueType = 8
;; Out: Accumulator = the sum
;; Errors: Overflow
.proc AddDoubleAtHl
    CALL LoadArgumentByType
.endproc

;; Adds the double-precision <Argument> to the double-precision <Accumulator>.
;;
;; The number with the smaller exponent goes to <Argument>, swapping them if need be, and its digits are shifted right
;; to line up (<ShiftDigitsRight>), the digits shifted out going to <Argument>'s guard byte. If the signs agree the
;; digits are added (<AddMantissas>), a carry out of the top making the exponent one larger; if not, <Argument>'s are
;; subtracted (<SubtractMantissas>) and the difference normalized (<NormalizeNumber>). A number 16 or more digits
;; smaller leaves the larger as the sum. The result is rounded on its guard byte (<RoundNumber>).
;;
;; In: Accumulator, Argument = double-precision numbers
;; Out: Accumulator = <Accumulator> + <Argument>
;; Errors: Overflow
;; Also: DECADD (MSX2TH)
.proc AddDouble
    LD HL,Argument
    LD A,[HL]
    OR A
    RET Z                               ; Argument is zero: the Accumulator stands
    Add:
    AND $7F
    LD B,A
    LD DE,Accumulator
    LD A,[DE]
    OR A
    JP Z,LoadFromArgument               ; the Accumulator is zero: the sum is Argument
    AND $7F
    SUB B                               ; A = the exponents' difference
    JR NC,Align                         ; the Accumulator's is the larger
    CPL
    INC A
    PUSH AF
    PUSH HL
    LD B,8                              ; swap them, a byte at a time
    Loop:
    LD A,[DE]
    LD C,[HL]
    LD [HL],A
    LD A,C
    LD [DE],A
    INC DE
    INC HL
    DJNZ Loop
    POP HL
    POP AF
    Align:
    CP $10                              ; 16 digits or more apart
    RET NC                              ; Argument is too small to count
    PUSH AF
    XOR A
    LD [Accumulator+8],A
    LD [Argument+8],A                   ; clear the guard bytes
    LD HL,Argument+1
    POP AF
    CALL ShiftDigitsRight               ; line Argument up with the Accumulator
    LD HL,Argument
    LD A,[Accumulator]
    XOR [HL]                            ; do the signs differ?
    JP M,Subtract                       ; yes: subtract
    LD A,[Argument+8]
    LD [Accumulator+8],A                ; Argument's guard digits are the sum's
    CALL AddMantissas
    JP NC,RoundNumber                   ; no carry out of the top
    EX DE,HL
    LD A,[HL]
    INC [HL]                            ; exponent up by one
    XOR [HL]
    JP M,OverflowError                  ; into the sign bit: overflow
    CALL ShiftRightOneDigit             ; make room for the carry
    SET 4,[HL]
    JR RoundNumber
    Subtract:
    CALL SubtractMantissas
.endproc

;; Normalizes the <Accumulator>, so that its first digit is not zero, then rounds it (<RoundNumber>).
;;
;; The leading zero bytes are counted, a zero digit after them shifted out, and the rest moved up over the zero bytes,
;; the exponent going down by each digit. A mantissa of all zeros, guard byte included, makes the <Accumulator> zero.
;; An exponent that falls to exactly 0 leaves a positive number's byte 0, which is zero, and a negative one's $80,
;; which <GetFloatSign> reads as negative, not zero.
;;
;; In: Accumulator = an unnormalized number, from <Accumulator>+1 to the guard byte at <Accumulator>+8
;; Out: Accumulator = the number normalized and rounded
;; Errors: Overflow if the exponent goes below zero, or from <RoundNumber>
;; Also: DECNRM (MSX2TH)
.proc NormalizeNumber
    LD HL,Accumulator+1
    LD BC,$0800                         ; B = 8 bytes, C = the digits moved
    Loop:
    LD A,[HL]
    OR A
    JR NZ,FirstByte
    INC HL
    DEC C                               ; a zero byte: two digits
    DEC C
    DJNZ Loop
    JP SetZero                          ; all zero
    FirstByte:
    AND $F0
    JR NZ,MoveUp                        ; a first digit already
    PUSH HL
    CALL ShiftDigitsLeft                ; shift a zero digit out
    POP HL
    DEC C
    MoveUp:
    LD A,8
    SUB B                               ; A = the zero bytes skipped
    JR Z,AdjustExponent
    PUSH AF
    PUSH BC
    LD C,B
    LD DE,Accumulator+1
    LD B,0                              ; move the rest up
    LDIR                                ; move the rest up
    POP BC
    POP AF
    LD B,A
    XOR A
    NextZero:
    LD [DE],A
    INC DE
    DJNZ NextZero
    AdjustExponent:
    LD A,C
    OR A
    JR Z,RoundNumber
    LD HL,Accumulator
    LD B,[HL]
    ADD A,[HL]                          ; the exponent less the digits moved
    LD [HL],A
    XOR B
    JP M,OverflowError                  ; it passed below zero
    RET Z                               ; never taken: C is not zero here
.endproc

;; Rounds the <Accumulator> on its guard byte: 50 or more there adds one to the last digit.
;;
;; A carry out of the first digit makes the mantissa $10 and the exponent one larger. The guard byte keeps its value.
;;
;; In: Accumulator = a normalized number, Accumulator+8 = the guard digits
;; Out: Accumulator = the number rounded
;; Errors: Overflow
;; Also: DECROU (MSX2TH)
.proc RoundNumber
    LD HL,Accumulator+8
    LD B,7                              ; the 7 bytes above the guard byte
    PropagateCarry:
    LD A,[HL]
    CP $50
    RET C                               ; below 50: no rounding
    DEC HL
    XOR A
    SCF                                 ; add one
    Loop:
    ADC A,[HL]
    DAA
    LD [HL],A
    RET NC
    DEC HL
    DJNZ Loop
    LD A,[HL]
    INC [HL]                            ; a carry out of the top: exponent up
    XOR [HL]
    JP M,OverflowError                  ; overflow
    INC HL
    LD [HL],$10                         ; and the mantissa 1000...
    RET
.endproc

;; Adds <Argument>'s 7 mantissa bytes to the <Accumulator>'s, guard bytes left out.
;;
;; Out: carry = set for a carry out of the first digit, DE = Accumulator, HL = <Argument>
.proc AddMantissas
    LD HL,Argument+7
    LD DE,Accumulator+7
    LD B,7
.endproc

;; Adds the B-byte packed BCD number ending at HL into the one ending at DE, last byte first.
;;
;; In: B = the bytes, DE = the destination's last byte, HL = the source's last byte
;; Out: carry = set for a carry out of the top, DE = the byte before the destination, HL = the byte before the source,
;;   B = 0
.proc AddDigits
    XOR A
    Loop:
    LD A,[DE]
    ADC A,[HL]
    DAA
    LD [DE],A
    DEC DE
    DEC HL
    DJNZ Loop
    RET
.endproc

;; Subtracts <Argument>'s mantissa from the <Accumulator>'s, guard bytes included, leaving the difference's magnitude.
;;
;; An <Argument> guard byte of exactly $50 is made $51 first. The subtraction adds the nines' complement of <Argument>
;; with a carry in; if it borrows, <Argument> was the larger, and the difference is complemented and the
;; <Accumulator>'s sign flipped.
;;
;; Out: Accumulator = the difference, unnormalized: its mantissa from <Accumulator>+1 to the guard byte
.proc SubtractMantissas
    LD HL,Argument+8
    LD A,[HL]
    CP $50                              ; an exact half
    JR NZ,Subtract
    INC [HL]                            ; is made $51
    Subtract:
    LD DE,Accumulator+8
    LD B,8                              ; from the guard bytes up
    XOR A
    Loop:
    LD A,[DE]
    SBC A,[HL]                          ; added to the Accumulator's
    DAA
    LD [DE],A
    DEC DE
    DEC HL
    DJNZ Loop
    RET NC                              ; no borrow: done
    EX DE,HL
    LD A,[HL]
    XOR $80                             ; flip the sign
    LD [HL],A
    LD HL,Accumulator+8
    LD B,8
    XOR A
    NextComplement:
    LD A,0
    SBC A,[HL]                          ; complement the difference
    DAA
    LD [HL],A
    DEC HL
    DJNZ NextComplement
    RET
.endproc

;; Shifts the B bytes ending at the <Accumulator>'s guard byte left one digit, a zero coming in at the end.
;;
;; In: B = the bytes
;; Out: HL = <Accumulator>+8
;; Keeps: BC, E
.proc ShiftDigitsLeft
    LD HL,Accumulator+8

    ;; Shifts from HL in place of <Accumulator>+8.
    From:
    PUSH BC
    XOR A
    Loop:
    RLD
    DEC HL
    DJNZ Loop
    POP BC
    RET
.endproc

;; Shifts the 8 bytes from HL right by A digits, zeros coming in at the top, for <AddDouble>'s alignment.
;;
;; Whole bytes are moved first (<CopyBytesDown>), then an odd digit shifted (<ShiftDigitsRight>). The digits shifted
;; out of the eighth byte are lost.
;;
;; In: A = the digits, below 16, HL = the first byte (<Argument>+1)
.proc ShiftDigitsRight
    OR A
    RRA                                 ; A = whole bytes, carry = an odd digit
    PUSH AF
    OR A
    JP Z,ShiftRightOneDigit::OddDigit   ; no whole bytes
    PUSH AF
    CPL
    INC A
    LD C,A
    LD B,$FF
    LD DE,7
    ADD HL,DE                           ; HL = the last byte
    LD D,H
    LD E,L
    ADD HL,BC
    LD A,8
    ADD A,C
    LD C,A
    PUSH BC
    LD B,0                              ; move the bytes down by A
    LDDR                                ; move the bytes down by A
    POP BC
    POP AF
    INC HL
    INC DE
    PUSH DE
    LD B,A
    XOR A
    Loop:
    LD [HL],A                           ; zero the bytes above them
    INC HL
    DJNZ Loop
    POP HL
    POP AF
    RET NC                              ; no odd digit
    LD A,C
    ByOneDigit:
    PUSH HL
    PUSH BC
    LD B,A
    XOR A                               ; a bit at a time, four times
    NextDigit:
    RRD
    INC HL
    DJNZ NextDigit
    POP BC
    POP HL
    RET
.endproc

;; Shifts the <Accumulator>'s mantissa and guard byte, <Accumulator>+1 to <Accumulator>+8, right one digit, a zero
;; coming in at the top.
;;
;; Out: HL = <Accumulator>+1
;; Keeps: BC, DE
.proc ShiftRightOneDigit
    LD HL,Accumulator+1
    Loop:
    LD A,8
    JR ShiftDigitsRight::ByOneDigit
    OddDigit:
    POP AF
    RET NC
    JR Loop
.endproc

;; Multiplies the double-precision <Accumulator> by the double-precision <Argument>.
;;
;; The <Accumulator> is copied to <Hold>, the multiple by 1, and <Hold2>+7 below it gets the multiples by 80, 40, 20,
;; 10, 8, 4 and 2 (<MakeMultiples>'s doublings, and <AddDigits> for 10). Each byte of <Argument>, from its last back
;; and skipping the zero bytes at the end, adds the multiples its bits select into the product in the <Accumulator>,
;; which then moves down a byte (two digits); so the 28-digit product ends from <Accumulator>+1 to <Accumulator>+14,
;; and is normalized and rounded on its guard byte, the digits past it dropped. The result's sign and exponent wait at
;; <Scratch3>, below the <Accumulator>.
;;
;; In: Accumulator, Argument = double-precision numbers
;; Out: Accumulator = <Accumulator> * <Argument>; zero if either is zero or the exponent falls below the range
;; Errors: Overflow
;; Also: DECMUL (MSX2TH)
.proc MultiplyDouble
    CALL GetFloatSign                   ; GetFloatSign
    RET Z                               ; a zero Accumulator is the answer
    LD A,[Argument]
    OR A
    JP Z,SetZero                        ; zero Argument: zero
    LD B,A
    LD HL,Accumulator
    XOR [HL]
    AND $80
    LD C,A                              ; C = the result's sign
    RES 7,B
    LD A,[HL]
    AND $7F
    ADD A,B                             ; A = the exponents' sum
    LD B,A
    LD [HL],0
    AND $C0
    RET Z                               ; below $40: too small, zero
    CP $C0
    JR NZ,InRange
    JP OverflowError                    ; $C0 or more: overflow
    InRange:
    LD A,B
    ADD A,$40                           ; take off the offset
    AND $7F
    RET Z                               ; too small: zero
    OR C
    DEC HL
    LD [HL],A                           ; Scratch3 = the result's sign and exponent
    LD DE,Hold+7
    LD BC,8
    LD HL,Accumulator+7
    PUSH DE
    LDDR                                ; the Accumulator to Hold, its first byte now zero
    INC HL
    XOR A
    LD B,8
    Loop:
    LD [HL],A                           ; the product starts at zero
    INC HL
    DJNZ Loop
    POP DE
    LD BC,FinishProduct
    PUSH BC                             ; return through <FinishProduct>

    ; The multiples by 1 to 80.
    ;; Multiplies the 7 bytes of <Argument> by the number ending at DE, into the <Accumulator>, for <RndFunction> too.
    Digits:
    CALL MakeMultiples                  ; the multiples by 2, 4 and 8
    PUSH HL
    LD BC,8
    EX DE,HL
    LDDR                                ; the multiple by 8 again below them
    EX DE,HL
    LD HL,Hold2+7
    LD B,8
    CALL AddDigits                      ; plus the multiple by 2 makes 10
    POP DE
    CALL MakeMultiples                  ; the multiples by 20, 40 and 80
    LD C,7
    LD DE,Argument+7                    ; Argument's last byte
    SkipZeroByte:
    LD A,[DE]
    OR A
    JR NZ,NextByte
    DEC DE
    DEC C                               ; skip Argument's zero bytes at the end
    JR SkipZeroByte
    NextByte:
    LD A,[DE]                           ; A = the next byte of Argument
    DEC DE
    PUSH DE
    LD HL,Multiples+7                   ; the multiple by 80
    NextBit:
    ADD A,A                             ; its next bit
    JR C,AddMultiple                    ; set: add the multiple
    JR Z,ByteDone                       ; no bits left
    NextMultiple:
    LD DE,8
    ADD HL,DE                           ; the next multiple down
    JR NextBit
    AddMultiple:
    PUSH AF
    LD B,8
    LD DE,Accumulator+7
    PUSH HL
    CALL AddDigits                      ; add it into the product
    POP HL
    POP AF
    JR NextMultiple
    ByteDone:
    LD B,$0F
    LD DE,Accumulator+14
    LD HL,Accumulator+15
    CALL CopyBytesDown                  ; the product down a byte
    LD [HL],0
    POP DE
    DEC C
    JR NZ,NextByte
    RET
.endproc

;; Puts the sign and exponent kept in <Scratch3>'s last byte back in the <Accumulator>, and normalizes and rounds it.
;; In: HL = Accumulator
.proc FinishProduct
    DEC HL
    LD A,[HL]
    INC HL
    LD [HL],A                           ; the result's sign and exponent back
    JP NormalizeNumber
.endproc

;; Doubles the 8-byte number ending at DE three times into the three 8-byte places below it, for <Hold2>+7.
;;
;; In: DE = the number's last byte
;; Out: DE = the last byte of the third, the number times 8, HL = the byte before the third
.proc MakeMultiples
    LD HL,$FFF8
    ADD HL,DE
    LD C,3
    Loop:
    LD B,8
    OR A
    NextByte:
    LD A,[DE]
    ADC A,A
    DAA
    LD [HL],A
    DEC HL
    DEC DE
    DJNZ NextByte
    DEC C
    JR NZ,Loop
    RET
.endproc

;; Divides the double-precision <Accumulator> by the double-precision <Argument>.
;;
;; Long division a digit at a time: <Argument> is subtracted from the dividend in the <Accumulator> until it borrows,
;; and added back; the count is the next quotient digit, written to <Hold>, and the dividend moves left a digit. The
;; divisor's length leaves out its trailing zero bytes (<DecimalWork2>, <DecimalCount>). A first digit of zero takes
;; one from the exponent instead of a place in the quotient, and a remainder of zero ends it early. Fifteen digits are
;; made, the last one for rounding, and the quotient moves into the <Accumulator> to be normalized and rounded
;; (<MultiplyDouble>).
;;
;; In: Accumulator, Argument = double-precision numbers
;; Out: Accumulator = <Accumulator> / <Argument>; zero if <Accumulator> is zero or the exponent falls below the range
;; Errors: Division by zero for an <Argument> of zero, Overflow
;; Also: DECDIV (MSX2TH)
.proc DivideDouble
    LD A,[Argument]
    OR A
    JP Z,DivisionByZeroError            ; division by zero
    LD B,A
    LD HL,Accumulator
    LD A,[HL]
    OR A
    JP Z,SetZero                        ; zero divided is zero
    XOR B
    AND $80
    LD C,A                              ; C = the result's sign
    RES 7,B
    LD A,[HL]
    AND $7F
    SUB B                               ; the exponents' difference
    LD B,A
    RRA
    XOR B
    AND $40
    LD [HL],0
    JR Z,InRange                        ; in range
    LD A,B
    AND $80
    RET NZ                              ; too small: zero
    TooLarge:
    JP OverflowError
    InRange:
    LD A,B
    ADD A,$41                           ; the offset back, and one more
    AND $7F
    LD [HL],A
    JR Z,TooLarge
    OR C
    LD [HL],0
    DEC HL
    LD [HL],A                           ; Scratch3 = the result's sign and exponent
    LD DE,Accumulator+7
    LD HL,Argument+7
    LD B,7
    XOR A
    SkipZeroByte:
    CP [HL]
    JR NZ,HaveLength
    DEC DE
    DEC HL
    DJNZ SkipZeroByte                   ; the divisor's trailing zero bytes left out
    HaveLength:
    LD [DecimalWork2],HL                ; the divisor's last byte
    EX DE,HL
    LD [DecimalWork],HL                 ; the dividend's byte under it
    LD A,B
    LD [DecimalCount],A                 ; the divisor's length
    LD HL,Hold                          ; the quotient goes to Hold
    StartQuotient:
    LD B,$0F                            ; 15 digits
    NextDigit:
    PUSH HL
    PUSH BC
    LD HL,[DecimalWork2]
    EX DE,HL
    LD HL,[DecimalWork]
    LD A,[DecimalCount]
    LD C,$FF                            ; C counts the subtractions
    SubtractAgain:
    INC C
    LD B,A
    PUSH HL
    PUSH DE
    XOR A
    EX DE,HL
    NextByte:
    LD A,[DE]                           ; the nines' complement of the divisor
    SBC A,[HL]                          ; added to the dividend
    DAA
    LD [DE],A
    DEC HL
    DEC DE
    DJNZ NextByte
    LD A,[DE]
    SBC A,B
    LD [DE],A
    POP DE
    POP HL
    LD A,[DecimalCount]
    JR NC,SubtractAgain                 ; no borrow: once more
    LD B,A
    EX DE,HL
    CALL AddDigits                      ; add the divisor back
    JR NC,HaveDigit
    EX DE,HL
    INC [HL]
    HaveDigit:
    LD A,C                              ; A = the digit
    POP BC
    LD C,A
    PUSH BC
    SRL B
    INC B
    LD E,B
    LD D,0
    LD HL,Accumulator-1
    ADD HL,DE
    CALL ShiftDigitsLeft::From          ; the dividend left a digit
    POP BC
    POP HL
    LD A,B
    INC C
    DEC C
    JR NZ,StoreDigit                    ; a nonzero digit
    CP $0F
    JR Z,NoFirstDigit                   ; a zero first digit
    RRCA
    RLCA
    JR NC,StoreDigit                    ; B odd: is the dividend zero?
    PUSH BC
    PUSH HL
    LD HL,Accumulator
    LD B,8
    XOR A
    CheckByte:
    CP [HL]
    JR NZ,NotZero                       ; not zero
    INC HL
    DJNZ CheckByte
    POP HL
    POP BC
    SRL B
    INC B
    XOR A
    NextZero:
    LD [HL],A                           ; zeros for the rest of the quotient
    INC HL
    DJNZ NextZero
    JR Finish
    NotZero:
    POP HL
    POP BC
    LD A,B
    JR StoreDigit
    NoFirstDigit:
    LD A,[Accumulator-1]
    LD E,A
    DEC A                               ; take one off the exponent instead
    LD [Accumulator-1],A
    XOR E
    JP P,StartQuotient                  ; still in range: the digit again
    JP SetZero                          ; too small: zero
    StoreDigit:
    RRA
    LD A,C
    JR C,HighDigit
    OR [HL]                             ; the second digit of a byte
    LD [HL],A
    INC HL
    JR CountDigit
    HighDigit:
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD [HL],A                           ; the first digit of a byte
    CountDigit:
    DEC B
    JP NZ,NextDigit
    Finish:
    LD HL,Accumulator+8
    LD DE,Hold+7
    LD B,8
    CALL CopyBytesDown                  ; the quotient into the Accumulator
    JP FinishProduct
.endproc

;; Takes the cosine of the <Accumulator>, in radians, for the COS function.
;;
;; The angle is made turns (<OneOverTwoPi>), and the sine taken of a quarter turn less its magnitude (<SinFunction>).
;;
;; In: Accumulator = the angle, double precision
;; Out: Accumulator = its cosine
;; Also: COS (MSX2TH)
.proc CosFunction
    LD HL,OneOverTwoPi
    CALL MultiplyDoubleAt               ; turns
    LD A,[Accumulator]
    AND $7F
    LD [Accumulator],A                  ; their magnitude
    LD HL,OneQuarter
    CALL SubtractDoubleAt               ; less a quarter turn
    CALL NegateFloat                    ; a quarter turn less them
    JR SinFunction::OfTurns
.endproc

;; Takes the sine of the <Accumulator>, in radians, for the SIN function.
;;
;; The angle is made turns (<OneOverTwoPi>) and reduced to its fraction of a turn; a fraction from 1/4 to 3/4 is taken
;; from 1/2, and one of 3/4 or more less 1, leaving -1/4 to 1/4, whose sine <SinCoefficients>'s odd polynomial gives
;; (<EvaluateOddSeries>). A negative angle is made positive and the result negated (<NegateResult>).
;;
;; In: Accumulator = the angle, double precision
;; Out: Accumulator = its sine
;; Also: SIN (MSX2TH)
.proc SinFunction
    LD HL,OneOverTwoPi
    CALL MultiplyDoubleAt               ; turns
    OfTurns:
    LD A,[Accumulator]
    OR A
    CALL M,NegateResult                 ; negative: make it positive, negate the sine
    CALL PushAccumulator
    CALL IntFunction                    ; the whole turns
    CALL CopyToArgument
    CALL PopAccumulator
    CALL SubtractDouble                 ; the fraction of a turn
    LD A,[Accumulator]
    CP $40
    JP C,Evaluate                       ; below 0.1
    LD A,[Accumulator+1]
    CP $25
    JP C,Evaluate                       ; below 1/4
    CP $75
    JP NC,LastQuarter                   ; 3/4 or more
    CALL CopyToArgument
    LD HL,OneHalf
    CALL LoadDouble
    CALL SubtractDouble                 ; 1/2 less the fraction
    JP Evaluate
    LastQuarter:
    LD HL,DoubleOne
    CALL LoadArgument
    CALL SubtractDouble                 ; the fraction less 1
    Evaluate:
    LD HL,SinCoefficients
    JP EvaluateOddSeries
.endproc

;; Takes the tangent of the <Accumulator>, in radians, for the TAN function: its sine divided by its cosine.
;;
;; In: Accumulator = the angle, double precision
;; Out: Accumulator = its tangent
;; Errors: Overflow where the cosine is zero
;; Also: TAN (MSX2TH)
.proc TanFunction
    CALL PushAccumulator
    CALL CosFunction                    ; the cosine
    CALL SwapWithStack
    CALL SinFunction                    ; the sine
    CALL PopArgument
    LD A,[Argument]
    OR A
    JP NZ,DivideDouble                  ; the sine over the cosine
    JP OverflowError                    ; a zero cosine
.endproc

;; Takes the arctangent of the <Accumulator>, in radians, for the ATN function.
;;
;; A negative number is made positive and the result negated (<NegateResult>); one of 1 or more is turned round, as
;; pi/2 less the arctangent of its reciprocal.
;;
;; In: Accumulator = the number, double precision
;; Out: Accumulator = its arctangent
;; Also: ATN (MSX2TH)
.proc AtnFunction
    LD A,[Accumulator]
    OR A
    RET Z
    CALL M,NegateResult                 ; negative: make it positive, negate the result
    CP $41
    JP C,AtnUpToOne                     ; below 1
    CALL CopyToArgument
    LD HL,DoubleOne
    CALL LoadDouble
    CALL DivideDouble                   ; the reciprocal
    CALL AtnUpToOne
    CALL CopyToArgument
    LD HL,HalfPi
    CALL LoadDouble
    JP SubtractDouble                   ; pi/2 less its arctangent
.endproc

;; Takes the arctangent of an <Accumulator> from 0 to 1.
;;
;; A number of <TanOfPiOver12>, 2 - SQR(3), or more is reduced first, as pi/6 plus the arctangent of (x*SQR(3) - 1) /
;; (x + SQR(3)); the rest is <AtnSeries>'s.
;;
;; In: Accumulator = the number
;; Out: Accumulator = its arctangent
.proc AtnUpToOne
    LD HL,TanOfPiOver12
    CALL CompareDoubleAt
    JP M,AtnSeries                      ; small enough for the series alone
    CALL PushAccumulator
    LD HL,SqrOfThree
    CALL AddDoubleAt                    ; x + SQR(3)
    CALL SwapWithStack
    LD HL,SqrOfThree
    CALL MultiplyDoubleAt               ; x * SQR(3)
    LD HL,DoubleOne
    CALL SubtractDoubleAt               ; x * SQR(3) - 1
    CALL PopArgument
    CALL DivideDouble                   ; over x + SQR(3)
    CALL AtnSeries
    LD HL,PiOver6
    JP AddDoubleAt                      ; plus pi/6
.endproc

;; Evaluates the arctangent's odd polynomial (<AtnCoefficients>) for a small <Accumulator>.
;;
;; In: Accumulator = the number, its magnitude below <TanOfPiOver12>
;; Out: Accumulator = its arctangent
.proc AtnSeries
    LD HL,AtnCoefficients
    JP EvaluateOddSeries
.endproc

;; Takes the natural logarithm of the <Accumulator>, for the LOG function.
;;
;; The number is split into a power of ten and a mantissa from SQR(10)/10 to SQR(10). For the mantissa m, z = (m - 1)
;; / (m + 1), and log10(m) = z * (<TwiceLogOfE> + z^2 * P(z^2) / Q(z^2)), with P's coefficients at <LogNumerator> and
;; Q's at <LogDenominator>; the power of ten is added and the sum multiplied by <LnOfTen>. The exponent waits at
;; <Scratch3>.
;;
;; In: Accumulator = the number, double precision
;; Out: Accumulator = its natural logarithm
;; Errors: Illegal function call for zero or a negative number
;; Also: LOG (MSX2TH)
.proc LogFunction
    CALL GetFloatSign                   ; GetFloatSign
    JP M,IllegalFunctionCall
    JP Z,IllegalFunctionCall            ; zero or negative: an error
    LD HL,Accumulator
    LD A,[HL]
    PUSH AF
    LD [HL],$41                         ; the mantissa from 1 to 10
    LD HL,SqrOfTen
    CALL CompareDoubleAt
    JP M,HaveMantissa                   ; below SQR(10)
    POP AF
    INC A                               ; else the power one more
    PUSH AF
    LD HL,Accumulator
    DEC [HL]                            ; and the mantissa a tenth
    HaveMantissa:
    POP AF
    LD [Scratch3],A                     ; Scratch3 = the exponent
    CALL PushAccumulator
    LD HL,DoubleOne
    CALL AddDoubleAt                    ; m + 1
    CALL SwapWithStack
    LD HL,DoubleOne
    CALL SubtractDoubleAt               ; m - 1
    CALL PopArgument
    CALL DivideDouble                   ; z
    CALL PushAccumulator
    CALL SquareNumber                   ; z squared
    CALL PushAccumulator
    CALL PushAccumulator
    LD HL,LogDenominator
    CALL EvaluateSeries                 ; Q(z^2)
    CALL SwapWithStack
    LD HL,LogNumerator
    CALL EvaluateSeries                 ; P(z^2)
    CALL PopArgument
    CALL DivideDouble                   ; P/Q
    CALL PopArgument
    CALL MultiplyDouble
    LD HL,TwiceLogOfE
    CALL AddDoubleAt                    ; plus TwiceLogOfE
    CALL PopArgument
    CALL MultiplyDouble
    CALL PushAccumulator
    LD A,[Scratch3]
    SUB $41                             ; the power of ten
    LD L,A
    ADD A,A
    SBC A,A
    LD H,A
    CALL IntegerToSingle::IntegerInHlToSingle ; as a number
    CALL SingleToDouble
    CALL PopArgument
    CALL AddDouble                      ; plus the power
    LD HL,LnOfTen
    JP MultiplyDoubleAt                 ; times LN(10)
.endproc

;; Takes the square root of the <Accumulator>, for the SQR function.
;;
;; Newton's method, seven rounds of g = (x/g + g) / 2, from a first guess in <Argument> with half the exponent and a
;; first digit from the number's; <Scratch3> counts the rounds.
;;
;; In: Accumulator = the number, double precision
;; Out: Accumulator = its square root
;; Errors: Illegal function call for a negative number
;; Also: SQR (MSX2TH)
.proc SqrFunction
    CALL GetFloatSign                   ; GetFloatSign
    RET Z                               ; SQR(0) is 0
    JP M,IllegalFunctionCall
    CALL CopyToArgument                 ; the first guess in Argument
    LD A,[Accumulator]
    OR A
    RRA
    ADC A,$20
    LD [Argument],A                     ; with half the exponent
    LD A,[Accumulator+1]
    OR A
    RRCA
    OR A
    RRCA
    AND $33
    ADD A,$10
    LD [Argument+1],A                   ; and a first digit
    LD A,7                              ; seven rounds
    Loop:
    LD [Scratch3],A
    CALL PushAccumulator
    CALL PushArgument
    CALL DivideDouble                   ; x / g
    CALL PopArgument
    CALL AddDouble                      ; plus g
    LD HL,OneHalf
    CALL MultiplyDoubleAt               ; halved
    CALL CopyToArgument
    CALL PopAccumulator
    LD A,[Scratch3]
    DEC A
    JR NZ,Loop
    JP CopyFromArgument                 ; Accumulator = the last guess
.endproc

;; Raises e to the power in the <Accumulator>, for the EXP function.
;;
;; The power is made one of ten (<LogOfE>) and split into its whole part n, truncated toward zero, and the fraction f.
;; A fraction above 1/2 has 1/2 taken off and the result multiplied by <SqrOfTen> at the end. Ten to the fraction is
;; (Q(f^2) + f*P(f^2)) / (Q(f^2) - f*P(f^2)), with P's coefficients at <ExpNumerator> and Q's at <ExpDenominator>; n
;; is then added to the exponent. An n below -128 gives zero; an n of -128, or one that takes the exponent below its
;; range, overflows. <Scratch3> holds n; <Hold> holds the denominator.
;;
;; In: Accumulator = the power, double precision
;; Out: Accumulator = e to that power
;; Errors: Overflow for an n of 128 or more or of -128, or when n takes the exponent out of its range, or for a power
;;   of ten beyond -32768 to 32767 (<CintFunction>)
;; Also: EXP (MSX2TH)
.proc ExpFunction
    LD HL,LogOfE
    CALL MultiplyDoubleAt               ; the power of ten
    CALL PushAccumulator
    CALL CintFunction                   ; HL = its whole part, n
    LD A,L
    RLA
    SBC A,A
    CP H
    JR Z,SplitPower                     ; n fits a signed byte
    LD A,H
    OR A
    JP P,TooLarge                       ; too large: overflow
    CALL SetDouble
    CALL PopAccumulator
    LD HL,DoubleZero
    JP LoadDouble                       ; too small: zero
    TooLarge:
    JP OverflowError
    SplitPower:
    LD [Scratch3],HL                    ; Scratch3 = n
    CALL CdblFunction
    CALL CopyToArgument
    CALL PopAccumulator
    CALL SubtractDouble                 ; f, the fraction
    LD HL,OneHalf
    CALL CompareDoubleAt                ; is it above 1/2?
    PUSH AF
    JR Z,HaveFraction
    JR C,HaveFraction
    LD HL,OneHalf
    CALL SubtractDoubleAt               ; yes: f - 1/2
    HaveFraction:
    CALL PushAccumulator
    LD HL,ExpNumerator
    CALL EvaluateOddSeries              ; f * P(f^2)
    CALL SwapWithStack
    LD HL,ExpDenominator
    CALL EvaluateSquareSeries           ; Q(f^2)
    CALL PopArgument
    CALL PushArgument
    CALL PushAccumulator
    CALL SubtractDouble                 ; Q - f*P
    LD HL,Hold
    CALL StoreDouble                    ; kept at Hold
    CALL PopArgument
    CALL PopAccumulator
    CALL AddDouble                      ; f*P + Q
    LD HL,Hold
    CALL LoadArgument
    CALL DivideDouble                   ; over Q - f*P
    POP AF
    JR C,AddPower
    JR Z,AddPower
    LD HL,SqrOfTen
    CALL MultiplyDoubleAt               ; times SQR(10) for the half taken off
    AddPower:
    LD A,[Scratch3]
    LD HL,Accumulator
    LD C,[HL]
    ADD A,[HL]                          ; plus n
    LD [HL],A
    XOR C
    RET P                               ; the sign kept: done
    JP OverflowError
.endproc

;; Gives a random number from 0 to below 1, for the RND function.
;;
;; <RandomNumber> holds the generator's 14 digits. A new one is the last times <RandomMultiplier> plus <RandomAddend>,
;; its last 14 digits kept (<MultiplyDouble>); the result is <RandomNumber>'s digits taken as a fraction, normalized.
;; RND(0) repeats the last number, and a negative argument is stored in <RandomNumber> as the seed before the next is
;; made. <Hold> holds the last number while it is multiplied.
;;
;; In: Accumulator = the argument, double precision
;; Out: Accumulator = the number
;; Also: RND (MSX2TH)
.proc RndFunction
    CALL GetFloatSign                   ; GetFloatSign
    LD HL,RandomNumber
    JR Z,MakeFraction                   ; RND(0): the last number again
    CALL M,StoreDouble                  ; negative: the argument is the seed
    LD HL,Hold
    LD DE,RandomNumber
    CALL CopyDouble                     ; Hold = the last number
    LD HL,RandomMultiplier
    CALL LoadArgument
    LD HL,RandomAddend
    CALL LoadDouble                     ; Accumulator = RandomAddend
    LD DE,Hold+7
    CALL MultiplyDouble::Digits         ; plus the last times RandomMultiplier
    LD DE,Accumulator+8
    LD HL,RandomNumber+1
    LD B,7
    CALL CopyNumber::NextByte           ; keep its last 14 digits
    LD HL,RandomNumber
    LD [HL],0
    MakeFraction:
    CALL LoadDouble                     ; Accumulator = RandomNumber
    LD HL,Accumulator
    LD [HL],$40                         ; as a fraction
    XOR A
    LD [Accumulator+8],A
    JP NormalizeNumber
.endproc

;; Starts the random numbers again, copying <FirstRandomNumber> into <RandomNumber>, as the variables are cleared
;; (<ClearVariables>).
.proc InitializeRandom
    LD DE,FirstRandomNumber
    LD HL,RandomNumber
    JR CopyDouble
.endproc

;; Adds the double-precision number at HL to the <Accumulator>.
;;
;; In: HL = the number
;; Out: Accumulator = the sum
;; Errors: Overflow
.proc AddDoubleAt
    CALL LoadArgument
    JP AddDouble
.endproc

;; Subtracts the double-precision number at HL from the <Accumulator>.
;;
;; In: HL = the number
;; Out: Accumulator = <Accumulator> - the number
;; Errors: Overflow
.proc SubtractDoubleAt
    CALL LoadArgument
    JP SubtractDouble
.endproc

;; Squares the double-precision <Accumulator>.
;;
;; Out: Accumulator = <Accumulator> * <Accumulator>
;; Errors: Overflow
.proc SquareNumber
    LD HL,Accumulator
.endproc

;; Multiplies the <Accumulator> by the double-precision number at HL.
;;
;; In: HL = the number
;; Out: Accumulator = <Accumulator> * the number
;; Errors: Overflow
.proc MultiplyDoubleAt
    CALL LoadArgument
    JP MultiplyDouble
.endproc

;; Divides the <Accumulator> by the double-precision number at HL. Nothing in the ROM calls it.
;;
;; In: HL = the number
;; Out: Accumulator = <Accumulator> / the number
;; Errors: Division by zero, Overflow
.proc DivideDoubleAt
    CALL LoadArgument
    JP DivideDouble
.endproc

;; Compares the double-precision <Accumulator> with the double-precision number at HL (<CompareDoubleAt>).
;;
;; In: HL = the number
;; Out: A = 1, 0 or $FF (-1) as the <Accumulator> is larger, equal or smaller, with the flags to match: carry set for
;;   smaller, zero set for equal; Argument = the number
.proc CompareDoubleAt
    CALL LoadArgument
    JP CompareWithArgument::CompareArgument
.endproc

;; Copies the double-precision <Accumulator> into <Argument>.
;;
;; Out: HL = Accumulator, DE = <Argument>+8
;; Keeps: C
;; Also: MAF (MSX2TH)
.proc CopyToArgument
    LD HL,Accumulator
.endproc

;; Copies the 8 bytes at HL into <Argument>.
;;
;; In: HL = the number
;; Out: HL = the byte after it, DE = <Argument>+8
;; Keeps: C
;; Also: MAM (MSX2TH)
.proc LoadArgument
    LD DE,Argument
.endproc

;; Copies the 8 bytes at HL to DE.
;;
;; In: HL = the source, DE = the destination
;; Out: HL = the byte after the source, DE = the byte after the destination
;; Keeps: C
;; Also: MOV8DH (MSX2TH)
.proc CopyDoubleToDe
    EX DE,HL
    CALL CopyDouble
    EX DE,HL
    RET
.endproc

;; Copies <Argument> into the <Accumulator>, as a double.
;;
;; Keeps: C
;; Also: MFA (MSX2TH)
.proc CopyFromArgument
    LD HL,Argument
.endproc

;; Copies the 8 bytes at HL into the <Accumulator>.
;;
;; In: HL = the number
;; Out: HL = the byte after it, DE = <Accumulator>+8
;; Keeps: C
;; Also: MFM (MSX2TH)
.proc LoadDouble
    LD DE,Accumulator
    JR CopyDoubleToDe
    CALL IntegerToSingle::IntegerInHlToSingle
    LD HL,RandomNumber
.endproc

;; Copies the double-precision <Accumulator> to the 8 bytes at HL.
;;
;; In: HL = where to copy it
;; Out: HL = the byte after them
;; Keeps: C
;; Also: MMF (MSX2TH)
.proc StoreDouble
    LD DE,Accumulator
.endproc

;; Copies the 8 bytes at DE to HL.
;;
;; In: DE = the source, HL = the destination
;; Out: DE, HL = the bytes after them
;; Keeps: C
;; Also: MOV8HD (MSX2TH)
.proc CopyDouble
    LD B,8
    JP CopyNumber::NextByte
.endproc

;; Exchanges the double-precision <Accumulator> with the double on the stack, under the return address.
;;
;; The return address waits in <NumberBuffer>. <Argument> gets the number from the stack.
;; Also: XTF (MSX2TH)
.proc SwapWithStack
    POP HL
    LD [NumberBuffer],HL
    CALL PopArgument
    CALL PushAccumulator
    CALL CopyFromArgument
    LD HL,[NumberBuffer]
    JP [HL]
.endproc

;; Makes a negative <Accumulator> positive (<NegateFloat>), and has its caller's result negated: the caller returns
;; through <NegateFloat>.
;;
;; In: Accumulator = a negative number; <NegateFloat> flips any sign, so the callers test it first (CM <NegateResult>)
.proc NegateResult
    CALL NegateFloat
    LD HL,NegateFloat
    EX [SP],HL
    JP [HL]
.endproc

;; Evaluates the odd polynomial with the coefficient table at HL for the <Accumulator>: x*P(x^2).
;;
;; In: Accumulator = x, HL = the table, as <EvaluateSeries>'s
;; Out: Accumulator = x*P(x^2)
.proc EvaluateOddSeries
    LD [NumberBuffer],HL
    CALL PushAccumulator
    LD HL,[NumberBuffer]
    CALL EvaluateSquareSeries
    CALL PopArgument
    JP MultiplyDouble
.endproc

;; Evaluates the polynomial with the coefficient table at HL for the square of the <Accumulator>: P(x^2).
;;
;; In: Accumulator = x, HL = the table, as <EvaluateSeries>'s
;; Out: Accumulator = P(x^2)
.proc EvaluateSquareSeries
    LD [NumberBuffer],HL
    CALL SquareNumber
    LD HL,[NumberBuffer]
.endproc

;; Evaluates the polynomial with the coefficient table at HL for the <Accumulator>, by Horner's rule.
;;
;; x waits in <NumberBuffer>.
;;
;; In: Accumulator = x, HL = the table: a count, then the coefficients in double precision, the highest power's first
;;   and the constant last
;; Out: Accumulator = P(x)
.proc EvaluateSeries
    LD A,[HL]                           ; A = the count
    PUSH AF
    INC HL
    PUSH HL
    LD HL,NumberBuffer
    CALL StoreDouble                    ; NumberBuffer = x
    POP HL
    CALL LoadDouble                     ; Accumulator = the first coefficient
    Loop:
    POP AF
    DEC A
    RET Z
    PUSH AF
    PUSH HL
    LD HL,NumberBuffer
    CALL MultiplyDoubleAt               ; the sum times x
    POP HL
    CALL LoadArgument
    PUSH HL
    CALL AddDouble                      ; plus the next coefficient
    POP HL
    JR Loop
.endproc

;; Pushes the double-precision <Argument> under the return address, its first two bytes on top.
;; Also: PHA (MSX2TH)
.proc PushArgument
    LD HL,Argument+7
    JR PushDouble
.endproc

;; Pushes the double-precision <Accumulator> under the return address, its first two bytes on top.
;; Also: PHF (MSX2TH)
.proc PushAccumulator
    LD HL,Accumulator+7
.endproc

;; Pushes the 8 bytes ending at HL under the return address, the first two on top.
;;
;; In: HL = the last byte
;; Out: DE = the byte before the first
.proc PushDouble
    LD A,4
    POP DE                              ; the return address
    Loop:
    LD B,[HL]
    DEC HL
    LD C,[HL]
    DEC HL
    PUSH BC
    DEC A
    JR NZ,Loop
    EX DE,HL
    JP [HL]                             ; return
.endproc

;; Pops a double from under the return address into <Argument>.
;; Also: PPA (MSX2TH)
.proc PopArgument
    LD HL,Argument
    JR PopDouble
.endproc

;; Pops a double from under the return address into the <Accumulator>.
;; Also: PPF (MSX2TH)
.proc PopAccumulator
    LD HL,Accumulator
.endproc

;; Pops a double from under the return address into the 8 bytes at HL.
;;
;; In: HL = where it goes
;; Out: DE = the byte after them
.proc PopDouble
    LD A,4
    POP DE                              ; the return address
    Loop:
    POP BC
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    DEC A
    JR NZ,Loop
    EX DE,HL
    JP [HL]                             ; return
.endproc

;; The constants below are packed decimal, as BASIC's double precision: the sign and the exponent of ten plus $40 in the
;; first byte, and 14 digits after an implied decimal point.

;; The 14 digits .14389820420821, which RND adds to each product; the first byte, 0, is not used.
RandomAddend:
    .byte $00, $14, $38, $98, $20, $42, $08, $21

;; The 14 digits .21132486540519, by which RND multiplies the last number; the first byte, 0, is not used.
RandomMultiplier:
    .byte $00, $21, $13, $24, $86, $54, $05, $19

;; The 14 digits .40649651372358, <RandomNumber>'s first value (<InitializeRandom>); the first byte, 0, is not used.
FirstRandomNumber:
    .byte $00, $40, $64, $96, $51, $37, $23, $58

;; 0.43429448190324, the logarithm of e to the base 10, which makes EXP's power one of ten.
LogOfE:
    .byte $40, $43, $42, $94, $48, $19, $03, $24

;; 0.5: its first two bytes, the rest being <DoubleZero>'s.
OneHalf:
    .byte $40, $50

;; Zero.
DoubleZero:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 1.
DoubleOne:
    .byte $41, $10, $00, $00, $00, $00, $00, $00

;; 0.25, a quarter turn.
OneQuarter:
    .byte $40, $25, $00, $00, $00, $00, $00, $00

;; 3.1622776601684, SQR(10).
SqrOfTen:
    .byte $41, $31, $62, $27, $76, $60, $16, $84

;; 0.8685889638065, twice <LogOfE>, the constant term of LOG's series.
TwiceLogOfE:
    .byte $40, $86, $85, $88, $96, $38, $06, $50

;; 2.302585092994, LOG(10).
LnOfTen:
    .byte $41, $23, $02, $58, $50, $92, $99, $40

;; 1.5707963267949, pi/2.
HalfPi:
    .byte $41, $15, $70, $79, $63, $26, $79, $49

;; 0.26794919243112, 2 - SQR(3), the tangent of pi/12.
TanOfPiOver12:
    .byte $40, $26, $79, $49, $19, $24, $31, $12

;; 1.7320508075689, SQR(3).
SqrOfThree:
    .byte $41, $17, $32, $05, $08, $07, $56, $89

;; 0.5235987755983, pi/6.
PiOver6:
    .byte $40, $52, $35, $98, $77, $55, $98, $30

;; 0.1591549430919, 1/(2*pi), which makes radians turns.
OneOverTwoPi:
    .byte $40, $15, $91, $54, $94, $30, $91, $90

;; The even part, Q, of EXP's fraction, for <EvaluateSquareSeries>.
ExpDenominator:
    .byte 4                                                 ; the coefficients
    .byte $41, $10, $00, $00, $00, $00, $00, $00            ; 1
    .byte $43, $15, $93, $74, $15, $23, $60, $31            ; 159.37415236031
    .byte $44, $27, $09, $31, $69, $40, $85, $16            ; 2709.3169408516
    .byte $44, $44, $97, $63, $35, $57, $40, $58            ; 4497.6335574058

;; The odd part, P, of EXP's fraction, for <EvaluateOddSeries>.
ExpNumerator:
    .byte 3                                                 ; the coefficients
    .byte $42, $18, $31, $23, $60, $15, $92, $75            ; 18.312360159275
    .byte $43, $83, $14, $06, $72, $12, $93, $71            ; 831.40672129371
    .byte $44, $51, $78, $09, $19, $91, $51, $62            ; 5178.0919915162

;; LOG's numerator, P, for <EvaluateSeries>.
LogNumerator:
    .byte 4                                                 ; the coefficients
    .byte $C0, $71, $43, $33, $82, $15, $32, $26            ; -0.71433382153226
    .byte $41, $62, $50, $36, $51, $12, $79, $08            ; 6.2503651127908
    .byte $C2, $13, $68, $23, $70, $24, $15, $03            ; -13.682370241503
    .byte $41, $85, $16, $73, $19, $87, $23, $89            ; 8.5167319872389

;; LOG's denominator, Q, for <EvaluateSeries>.
LogDenominator:
    .byte 5                                                 ; the coefficients
    .byte $41, $10, $00, $00, $00, $00, $00, $00            ; 1
    .byte $C2, $13, $21, $04, $78, $35, $01, $56            ; -13.210478350156
    .byte $42, $47, $92, $52, $56, $04, $38, $73            ; 47.925256043873
    .byte $C2, $64, $90, $66, $82, $74, $09, $43            ; -64.906682740943
    .byte $42, $29, $41, $57, $50, $17, $23, $23            ; 29.415750172323

;; SIN's odd polynomial, of an angle in turns, for <EvaluateOddSeries>; the last coefficient is 2*pi.
SinCoefficients:
    .byte 8                                                 ; the coefficients
    .byte $C0, $69, $21, $56, $92, $29, $18, $09            ; -0.69215692291809
    .byte $41, $38, $17, $28, $86, $38, $57, $71            ; 3.8172886385771
    .byte $C2, $15, $09, $44, $99, $47, $48, $01            ; -15.094499474801
    .byte $42, $42, $05, $86, $89, $66, $73, $55            ; 42.058689667355
    .byte $C2, $76, $70, $58, $59, $68, $32, $91            ; -76.705859683291
    .byte $42, $81, $60, $52, $49, $27, $55, $13            ; 81.605249275513
    .byte $C2, $41, $34, $17, $02, $24, $03, $98            ; -41.341702240398
    .byte $41, $62, $83, $18, $53, $07, $17, $96            ; 6.2831853071796

;; ATN's odd polynomial, for <EvaluateOddSeries>.
AtnCoefficients:
    .byte 8                                                 ; the coefficients
    .byte $BF, $52, $08, $69, $39, $04, $00, $00            ; -0.05208693904
    .byte $3F, $75, $30, $71, $49, $13, $48, $00            ; 0.0753071491348
    .byte $BF, $90, $81, $34, $32, $24, $70, $50            ; -0.09081343224705
    .byte $40, $11, $11, $07, $94, $18, $40, $29            ; 0.11110794184029
    .byte $C0, $14, $28, $57, $08, $55, $48, $84            ; -0.14285708554884
    .byte $40, $19, $99, $99, $99, $94, $89, $67            ; 0.19999999948967
    .byte $C0, $33, $33, $33, $33, $33, $31, $60            ; -0.3333333333316
    .byte $41, $10, $00, $00, $00, $00, $00, $00            ; 1

;; Gives the sign of the single- or double-precision <Accumulator>.
;;
;; Out: A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Entry: FCOMPS = gives the sign of A's bit 7 turned round, OfByte = the sign of A's bit 7, OfCarry = 1 or $FF as
;;   carry is clear or set
;; Keeps: BC, DE, HL
;; Also: SIGN (MSX2TH)
.proc GetFloatSign
    LD A,[Accumulator]
    OR A
    RET Z                               ; an exponent of 0 is zero
    .byte $FE                              ; skips the complement
    Opposite:
    CPL

    ;; Also: ICOMPS (GWBAS)
    OfByte:
    RLA                                 ; the sign into carry

    ;; Also: SIGNS (GWBAS)
    OfCarry:
    SBC A,A                             ; $FF if negative, else 0
    RET NZ
    INC A                               ; positive: 1
    RET
.endproc

;; Makes the <Accumulator> zero, clearing its exponent.
;;
;; Out: A = 0
;; Keeps: BC, DE, HL
.proc SetZero
    XOR A
    LD [Accumulator],A
    RET
.endproc

;; Replaces the accumulator with its absolute value, for any numeric type (the ABS function).
;;
;; Errors: Type mismatch for a string
;; Also: ABSFN (GWBAS, MSX2TH)
.proc AbsFunction
    CALL GetSign
    RET P                               ; already positive
.endproc

;; Negates the accumulator, whatever its numeric type.
;;
;; Errors: Type mismatch for a string
;; Also: VNEG (GWBAS)
.proc NegateNumber
    RST $28                             ; TestValueType
    JP M,NegateInteger                  ; an integer
    JP Z,TypeMismatchError
.endproc

;; Flips the sign of the single- or double-precision accumulator.
;;
;; Keeps: BC, DE
;; Also: NEG (GWBAS, MSX2TH)
.proc NegateFloat
    LD HL,Accumulator
    LD A,[HL]
    OR A
    RET Z                               ; zero stays zero
    XOR $80                             ; the sign bit
    LD [HL],A
    RET
.endproc

;; Replaces the accumulator with the integer -1, 0 or 1 by its sign (the SGN function).
;;
;; Errors: Type mismatch for a string
;; Also: SGN (MSX2TH)
.proc SgnFunction
    CALL GetSign
.endproc

;; Stores the signed byte in A as an integer in the accumulator.
;;
;; In: A = the number
;; Out: HL = the number
;; Also: CONIA (GWBAS)
.proc ByteToInteger
    LD L,A
    RLA                                 ; the sign through all of H
    SBC A,A
    LD H,A
    JP CintFunction::StoreInteger
.endproc

;; Returns the sign of the accumulator, for any numeric type.
;;
;; Out: A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Errors: Type mismatch for a string
;; Keeps: BC, DE
;; Also: VSIGN (GWBAS)
.proc GetSign
    RST $28                             ; TestValueType
    JP Z,TypeMismatchError              ; a string has no sign
    JP P,GetFloatSign                   ; single and double precision alike
    LD HL,[Accumulator+2]
.endproc

;; Returns the sign of the integer in HL.
;;
;; In: HL = the integer
;; Out: A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Keeps: BC, DE, HL
;; Also: ISIGN (GWBAS)
.proc GetIntegerSign
    LD A,H
    OR L
    RET Z                               ; zero
    LD A,H                              ; H's top bit is the sign
    JR GetFloatSign::OfByte
.endproc

;; Pushes the single-precision accumulator under the return address.
;;
;; The exponent and high byte end on top, so POP BC and POP DE take the number back into BCDE.
;; Also: PUSHF (GWBAS, MSX2TH)
.proc PushSingle
    EX DE,HL                            ; keep HL in DE
    LD HL,[Accumulator+2]               ; the low bytes
    EX [SP],HL                          ; under the return address
    PUSH HL
    LD HL,[Accumulator]                 ; the high byte and exponent
    EX [SP],HL
    PUSH HL
    EX DE,HL
    RET
.endproc

;; Loads the single-precision accumulator from the four bytes at HL.
;;
;; In: HL = the number
;; Out: BC = the number's high byte and exponent, DE = BC, HL = the address after the number
;; Also: MOVFM (GWBAS, MSX2TH)
.proc LoadSingle
    CALL LoadBcde
.endproc

;; Copies BCDE into the single-precision accumulator.
;;
;; In: BC/DE = the number
;; Out: DE = BC
;; Keeps: A, BC, HL
;; Also: MOVFR (GWBAS, MSX2TH)
.proc LoadSingleFromBcde
    EX DE,HL
    LD [Accumulator+2],HL               ; the low bytes
    LD H,B
    LD L,C
    LD [Accumulator],HL                 ; the high byte and exponent
    EX DE,HL
    RET
.endproc

;; Loads BCDE from the single-precision <Accumulator>.
;;
;; Out: BC/DE = the number, as <LoadSingleFromBcde> takes it, HL = the <Accumulator>'s first two bytes
;; Keeps: A
;; Also: MOVRF (MSX2TH)
.proc CopySingleToBcde
    LD HL,[Accumulator+2]
    EX DE,HL
    LD HL,[Accumulator]
    LD C,L
    LD B,H
    RET
.endproc

;; Loads BCDE from the four bytes at HL, a single precision number as it is stored: C, B, E, D.
;;
;; In: HL = the number
;; Out: BC/DE = the number, as <LoadSingleFromBcde> takes it, HL = the byte after it
;; Keeps: A
;; Also: MOVRMI (MSX2TH)
.proc LoadCbed
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    RET
.endproc

;; Loads BCDE from the four bytes at HL.
;;
;; In: HL = the number
;; Out: BC/DE = the number, HL = the address after it
;; Keeps: A
;; Entry: LoadDcb = loads D, C and B from HL, IncrementHl = increments HL
;; Also: MOVRM (GWBAS, MSX2TH)
.proc LoadBcde
    LD E,[HL]
    INC HL

    ;; Also: GETBCD (GWBAS)
    LoadDcb:
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]

    ;; Also: INXHRT (GWBAS)
    IncrementHl:
    INC HL
    RET
.endproc

;; Copies the single-precision accumulator to the four bytes at HL.
;;
;; In: HL = where to copy it
;; Out: HL = the address after it
;; Also: MOVMF (GWBAS, MSX2TH)
.proc StoreSingle
    LD DE,Accumulator
.endproc

;; Copies the four bytes at DE to HL.
;;
;; In: DE = the source, HL = the destination
;; Out: DE and HL = the addresses after them, B = 0
;; Keeps: C
;; Also: MOVE (GWBAS, MSX2TH)
.proc CopyFourBytes
    LD B,4
    JR CopyNumber::NextByte
.endproc

;; Copies the number at HL into <Argument>, sized by <ValueType>.
;;
;; In: HL = the number, ValueType = the type, which is the size
;; Out: HL = the byte after the copy in Argument, DE = the byte after the number, B = 0
;; Keeps: C
;; Also: VMOVAM (MSX2TH)
.proc LoadArgumentByType
    LD DE,Argument
.endproc

;; Copies a number sized by <ValueType> from HL to DE.
;;
;; In: HL = the source, DE = the destination
;; Keeps: C
;; Also: MOVVFM (GWBAS, MSX2TH)
.proc CopyNumberToDe
    EX DE,HL
.endproc

;; Copies a number sized by <ValueType> from DE to HL.
;;
;; In: DE = the source, HL = the destination, ValueType = the type, which is the size: 2, 3, 4 or 8
;; Out: DE and HL = the addresses after them, B = 0
;; Keeps: C
;; Entry: NextByte = copies B bytes
;; Also: VMOVE (GWBAS, MSX2TH)
.proc CopyNumber
    LD A,[ValueType]                    ; ValueType is the size
    LD B,A

    ;; Also: MOVE1 (GWBAS)
    NextByte:
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DJNZ NextByte
    RET
.endproc

;; Copies B bytes from DE to HL, downward, from the last byte.
;;
;; In: B = the bytes, DE = the source's last byte, HL = the destination's
;; Out: DE, HL = the bytes before them, B = 0
;; Keeps: C
.proc CopyBytesDown
    LD A,[DE]
    LD [HL],A
    DEC DE
    DEC HL
    DJNZ CopyBytesDown
    RET
.endproc

;; Copies <Argument> into the accumulator, sized by <ValueType>.
;;
;; Keeps: C
;; Also: VMOVFA (GWBAS, MSX2TH)
.proc LoadFromArgument
    LD HL,Argument
.endproc

;; Copies the number at HL into the accumulator, sized by <ValueType>.
;;
;; In: HL = the number
;; Keeps: C
;; Also: VMOVFM (GWBAS, MSX2TH)
.proc LoadNumber
    LD DE,CopyNumberToDe
    JR CopyWithAccumulator
.endproc

;; Copies the accumulator into <Argument>, sized by <ValueType>.
;;
;; Keeps: C
;; Also: VMOVAF (GWBAS, MSX2TH)
.proc StoreInArgument
    LD HL,Argument
.endproc

;; Copies the accumulator to HL, sized by <ValueType>.
;;
;; In: HL = where to copy it
;; Keeps: C
;; Also: VMOVMF (GWBAS, MSX2TH)
.proc StoreNumberAtHl
    LD DE,CopyNumber
.endproc

;; Goes to the copy routine in DE with DE at the accumulator's first byte for its type.
;;
;; In: DE = <CopyNumberToDe> or <CopyNumber>, HL = the other address
;; Keeps: C
;; Also: VMVVFM (GWBAS)
.proc CopyWithAccumulator
    PUSH DE                             ; the copy runs when this returns
    LD DE,Accumulator
    LD A,[ValueType]
    CP 4
    RET NC
    LD DE,Accumulator+2                 ; a double precision number starts here
    RET
.endproc

;; Compares BCDE with the single-precision accumulator.
;;
;; In: BC/DE = the number
;; Out: A = 1, 0 or $FF (-1) as the accumulator is larger, equal or smaller, with the flags to match
;; Keeps: BC, DE
;; Also: FCOMP (GWBAS, MSX2TH)
.proc CompareSingle
    LD A,C
    OR A
    JP Z,GetFloatSign                   ; BCDE is zero: the accumulator's sign is the answer
    LD HL,GetFloatSign::Opposite        ; turns the answer round on return
    PUSH HL
    CALL GetFloatSign                   ; is the accumulator zero?
    LD A,C                              ; A = BCDE's sign
    RET Z                               ; yes: BCDE's sign decides
    LD HL,Accumulator
    XOR [HL]                            ; compare the signs
    LD A,C
    RET M                               ; they differ: BCDE's sign decides
    CALL CompareMagnitudes              ; compare the magnitudes; back here only if they differ
    UseSign:
    RRA                                 ; carry says which is larger
    XOR C                               ; turned round when both are negative
    RET
.endproc

;; Compares the magnitudes of BCDE and the accumulator for <CompareSingle>, returning from <CompareSingle> when they
;; are equal.
;;
;; In: BC/DE = the number, HL = <Accumulator>
;; Also: FCOMP2 (GWBAS)
.proc CompareMagnitudes
    LD A,C
    CP [HL]
    RET NZ
    INC HL                              ; the exponents first
    LD A,B
    CP [HL]
    RET NZ
    INC HL
    LD A,E
    CP [HL]
    RET NZ
    INC HL
    LD A,D
    SUB [HL]                            ; A = 0 if they are equal
    RET NZ
    POP HL                              ; equal: drop the returns to UseSign and Opposite
    POP HL
    RET
.endproc

;; Compares the integers HL and DE.
;;
;; In: HL = the first integer, DE = the second
;; Out: A = 1, 0 or $FF (-1) as HL is larger, equal or smaller, with the flags to match
;; Keeps: BC, DE, HL
;; Also: ICOMP (GWBAS, MSX2TH)
.proc CompareIntegers
    LD A,D                              ; do the signs differ?
    XOR H
    LD A,H                              ; yes: HL's sign decides
    JP M,GetFloatSign::OfByte
    CP D                                ; the high bytes
    JR NZ,ByCarry
    LD A,L                              ; then the low bytes
    SUB E
    RET Z                               ; equal
    ByCarry:
    JP GetFloatSign::OfCarry
.endproc

;; Compares the double-precision <Accumulator> with <Argument>.
;;
;; Out: A = 1, 0 or $FF (-1) as the <Accumulator> is larger, equal or smaller, with the flags to match
;; Also: XDCOMP (MSX2TH)
.proc CompareWithArgument

    ;; Also: XDCOMP (MSX2TH)
    CompareArgument:
    LD DE,Argument                      ; Argument's exponent
    LD A,[DE]
    OR A
    JP Z,GetFloatSign                   ; Argument is zero: the accumulator's sign is the answer
    LD HL,GetFloatSign::Opposite        ; turns the answer round on return
    PUSH HL
    CALL GetFloatSign                   ; is the accumulator zero?
    LD A,[DE]                           ; C = Argument's sign
    LD C,A
    RET Z                               ; yes: Argument's sign decides
    LD HL,Accumulator
    XOR [HL]                            ; compare the signs
    LD A,C
    RET M                               ; they differ: Argument's sign decides
    LD B,8
    NextByte:
    LD A,[DE]
    SUB [HL]
    JR NZ,Differ
    INC DE
    INC HL
    DJNZ NextByte
    POP BC                              ; equal: drop the return to GetFloatSign::Opposite, A = 0
    RET
    Differ:
    RRA
    XOR C
    RET
.endproc

;; Compares the double-precision accumulator with <Argument>, for the relational operators (<DoubleOperators>).
;;
;; <CompareWithArgument> with the answer turned round.
;;
;; Out: A = 1, 0 or $FF (-1) as the accumulator is smaller, equal or larger, with the flags to match
;; Also: DCOMP (GWBAS)
.proc CompareDouble
    CALL CompareWithArgument::CompareArgument
    JP NZ,GetFloatSign::Opposite
    RET
.endproc
