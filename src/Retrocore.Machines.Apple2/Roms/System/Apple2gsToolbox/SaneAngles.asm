; retrocore: style=strict
;; SANE's trigonometric functions and its random numbers ($FCA8-$FF1E).

;; Finds the sine of an angle in radians. An infinity gives a NaN.
.proc Sine
    .a8
    .i8
    jsr Tangent::StartAngle
    bne CheckInvalid

    ;; The sine of 0 is 0.
    GoFinish:
    jmp FinishFunction

    ;; Is the angle an infinity?
    CheckInvalid:
    bpl Number
    jmp FinishWithConstant::WithNan

    ;; Takes the quarter turns off the angle, and finds the sine or the cosine of the rest.
    Number:
    jsr TakeQuarters
    lda #1
    bit TurnQuarter
    bne UseCosine
    jsr SineOfX
    jmp GiveSign

    ;; An odd quarter has the cosine.
    UseCosine:
    jsr CosineOfX

    ;; The quarters 2 and 3 have the other sign.
    GiveSign:
    lda #0
    sta TurnQuarter + 1
    lda TurnQuarter
    and #3
    sec
    sbc #2
    sta TurnQuarter
    lda TurnQuarter + 1
    sbc #0
    sta TurnQuarter + 1
    bmi Rounded
    jsr ClassifyX::NegateX

    ;; The result is rounded. There is no underflow but for a denormalized result.
    Rounded:
    jsr ExceptionCalls
    jsr ExceptionCalls::SetInexact
    jsr ClassifyX
    cpx #CLASS_DENORMALIZED
    bne GoEnd
    jsr ExceptionCalls::SetUnderflow

    ;; Ends.
    GoEnd:
    jmp FinishFunction
.endproc
.a16
.i16

;; Prepares a NaN with the sign of the angle.
.proc SetNanSign
    .a8
    .i8
    lda SignOfX
    sta NanSign
    lda #NAN_CODE_TRIGONOMETRIC
    sta NanCode
    rts
.endproc
.a16
.i16

;; Finds the cosine of an angle in radians, as the sine of a quarter turn more.
.proc Cosine
    .a8
    .i8
    jsr SetNanSign
    ldy #0
    sty TurnQuarter + 1
    iny
    sty TurnQuarter
    lda ClassOfX
    cmp #CLASS_ZERO
    bne Sine::CheckInvalid
    jmp FinishWithConstant::WithOne
.endproc
.a16
.i16

;; Replaces the angle by its remainder for a quarter turn, and adds the count of the quarters to <TurnQuarter>.
.proc TakeQuarters
    .a8
    .i8
    ldx #OPERAND_HALF_PI
    jsr ElementaryCalls::RemainderOfX
    stz ScalePower + 1
    txa
    and #%01111111
    sta ScalePower
    cpy #0
    beq AddQuarters
    jsr NegateScale

    ;; Adds them.
    AddQuarters:
    clc
    lda TurnQuarter
    adc ScalePower
    sta TurnQuarter
    lda TurnQuarter + 1
    adc ScalePower + 1
    sta TurnQuarter + 1
    rts
.endproc
.a16
.i16

;; Replaces the result by its sine, for an angle up to an eighth of a turn.
;;
;; It is x - x^3 P / Q, where P and Q are polynomials in the square of x.
.proc SineOfX
    .a8
    .i8
    lda #OPERAND_SINE_DENOMINATOR
    jsr FindQuotient
    ldx #OPERAND_POWER_PART
    jsr ElementaryCalls::MultiplyTerm2
    ldx #OPERAND_TERM_2
    jmp Exponential::SubtractFromX

    ;; Finds the quotient of two polynomials, as <FindQuotient>, and multiplies it by the square. The third power goes
    ;; to <Term4>.
    TimesSquare:
    jsr FindQuotient
    jsr ElementaryCalls::MultiplyTerm2ByTerm1
    ldx #OPERAND_POWER_PART

    ;; Copies the operand in X to <Term4>.
    CopyToTerm4:
    ldy #OPERAND_TERM_4
    jmp CopyToX::Copy

    ;; Puts the square of the result in <Term1>, its third power in <PowerPart>, and in <Term2> the quotient of two
    ;; polynomials for the square: the one after the operand in A by the operand in A.
    FindQuotient:
    sta PolynomialPlace
    jsr Logarithm::KeepX
    ldx #OPERAND_TERM_1
    jsr ElementaryCalls::MultiplyTerm1
    ldx #OPERAND_TERM_1
    jsr PowerByLogarithm::CopyToPart
    ldx #OPERAND_X
    jsr ElementaryCalls::MultiplyPart
    ldx #OPERAND_TERM_3
    jsr EvaluatePolynomial::OfTerm1
    inc PolynomialPlace
    inc PolynomialPlace
    ldx #OPERAND_TERM_2
    jsr EvaluatePolynomial::OfTerm1
    ldx #OPERAND_TERM_3
    ldy #OPERAND_TERM_2
    jmp PowerByMultiplying::Divide
.endproc
.a16
.i16

;; Replaces the result by its cosine, for an angle up to an eighth of a turn. Large angles take another order of the
;; same sums, to keep their bits.
.proc CosineOfX
    .a8
    .i8
    lda #OPERAND_COSINE_DENOMINATOR
    jsr SineOfX::TimesSquare
    jsr ElementaryCalls::MultiplyTerm2ByTerm1
    ldx #OPERAND_TERM_1
    ldy #OPERAND_QUARTER
    jsr CompareWithGreatest::Compare
    bvs LargeAngle
    jsr ElementaryCalls::HalveTerm1
    ldx #OPERAND_TERM_1
    ldy #OPERAND_TERM_2
    jsr Exponential::Subtract
    ldx #OPERAND_TERM_2
    jsr CopyToX
    ldx #OPERAND_ONE
    jmp ElementaryCalls::AddToX

    ;; The square is more than 1/4.
    LargeAngle:
    jsr ClassifyX::AbsoluteX
    ldx #OPERAND_HALF
    jsr Exponential::SubtractFromX
    jsr Logarithm::KeepX
    jsr ElementaryCalls::HalveTerm1
    ldx #OPERAND_TERM_1
    jsr ElementaryCalls::MultiplyX
    ldx #OPERAND_TERM_2
    jsr Exponential::SubtractFromX
    ldx #OPERAND_TERM_1
    jsr ElementaryCalls::AddToX
    jsr ClassifyX::NegateX
    ldx #OPERAND_SEVEN_EIGHTHS
    jmp ElementaryCalls::AddToX
.endproc
.a16
.i16

;; Finds the tangent of an angle in radians. An infinity gives a NaN.
.proc Tangent
    .a8
    .i8
    jsr StartAngle
    bpl CheckZero
    jmp FinishWithConstant::WithNan

    ;; Is the angle 0?
    CheckZero:
    bne Number
    jmp FinishFunction

    ;; Takes the quarter turns off. An odd quarter has 1 divided by the tangent, with the other sign.
    Number:
    jsr TakeQuarters
    jsr TangentOfX
    ror TurnQuarter
    bcc GoFinish
    jsr ClassifyX::NegateX
    jsr ArctangentOfX::DivideOneByX
    jsr ExceptionCalls::TestDivideByZero
    beq GoFinish
    jsr ClassifyX::NegateX

    ;; Ends.
    GoFinish:
    jmp Sine::Rounded

    ;; Prepares for an angle: N = it is an infinity, Z = it is 0.
    StartAngle:
    jsr SetNanSign
    stz TurnQuarter + 1
    stz TurnQuarter
    lda ClassOfX
    cmp #CLASS_ZERO
    rts
.endproc
.a16
.i16

;; Replaces the result by its tangent, for an angle up to an eighth of a turn.
.proc TangentOfX
    .a8
    .i8
    lda #OPERAND_TANGENT_DENOMINATOR
    jsr SineOfX::TimesSquare
    ldx #OPERAND_TERM_4
    jsr ElementaryCalls::MultiplyTerm2
    ldx #OPERAND_TERM_1
    ldy #OPERAND_QUARTER
    jsr CompareWithGreatest::Compare
    bvs LargeAngle
    ldx #OPERAND_THREE
    ldy #OPERAND_TERM_4
    jsr PowerByMultiplying::Divide
    ldx #OPERAND_TERM_4
    ldy #OPERAND_TERM_2
    jsr ElementaryCalls::Add
    ldx #OPERAND_TERM_2
    jmp ElementaryCalls::AddToX

    ;; The square is more than 1/4.
    LargeAngle:
    jsr Logarithm::KeepXInTerm3
    ldx #OPERAND_THREE_QUARTERS
    ldy #OPERAND_TERM_3
    jsr Exponential::Subtract
    ldx #OPERAND_THREE
    ldy #OPERAND_TERM_3
    jsr PowerByMultiplying::Divide
    ldx #OPERAND_TERM_1
    ldy #OPERAND_TERM_3
    jsr ElementaryCalls::Multiply
    ldx #OPERAND_TERM_2
    ldy #OPERAND_TERM_3
    jsr ElementaryCalls::Add
    ldx #OPERAND_QUARTER
    jsr ElementaryCalls::MultiplyTerm1
    ldx #OPERAND_TERM_1
    ldy #OPERAND_TERM_3
    jsr ElementaryCalls::Add
    ldx #OPERAND_TERM_3
    jmp ElementaryCalls::AddToX
.endproc
.a16
.i16

;; Finds the arctangent of a number, in radians.
.proc Arctangent
    .a8
    .i8
    lda ClassOfX
    cmp #CLASS_ZERO
    bpl CheckZero
    ldx #OPERAND_HALF_PI
    jsr CopyToX
    lda SignOfX
    bpl GoEnd
    jsr ClassifyX::NegateX

    ;; Ends.
    GoEnd:
    jmp GoFinish

    ;; Is the number 0?
    CheckZero:
    bne Number

    ;; Ends.
    GoFinish:
    jmp FinishFunction

    ;; Works with a positive number, and gives the result the sign.
    Number:
    jsr ClassifyX::AbsoluteX
    jsr ArctangentOfX
    lda SignOfX
    bpl Rounded
    jsr ClassifyX::NegateX

    ;; The result is rounded.
    Rounded:
    jmp Sine::Rounded
.endproc
.a16
.i16

;; Replaces the result, a positive number, by its arctangent.
;;
;; A number above 1 takes that of 1 divided by it, and one above the tangent of 15 degrees takes 30 degrees off.
.proc ArctangentOfX
    .a8
    .i8
    lda #0
    sta TurnQuarter
    ldx #OPERAND_X
    ldy #OPERAND_ONE
    jsr CompareWithGreatest::Compare
    bmi CheckLarge
    beq CheckLarge
    lda #1
    sta TurnQuarter
    jsr DivideOneByX

    ;; Copies the number, and compares it with the tangent of 15 degrees.
    CheckLarge:
    ldx #OPERAND_X
    ldy #OPERAND_Y
    jsr CopyToX::Copy
    ldx #OPERAND_X
    ldy #OPERAND_TANGENT_15
    jsr CompareWithGreatest::Compare
    bvs TakeThirty
    lda #OPERAND_ARC_DENOMINATOR
    jsr SineOfX::FindQuotient
    jsr ElementaryCalls
    jmp HaveQuotient

    ;; Replaces the result by 1 divided by it.
    DivideOneByX:
    jsr Logarithm::KeepX
    ldx #OPERAND_ONE
    jsr CopyToX
    jsr PowerByMultiplying::DivideXByTerm1
    rts

    ;; Takes the angle of 30 degrees off.
    TakeThirty:
    jsr Logarithm::KeepX
    ldx #OPERAND_TANGENT_30
    jsr ElementaryCalls::MultiplyTerm1
    ldx #OPERAND_ONE
    jsr Logarithm::CopyToTerm3
    ldx #OPERAND_TERM_1
    ldy #OPERAND_TERM_3
    jsr PowerByMultiplying::Divide
    ldx #OPERAND_ONE
    ldy #OPERAND_TERM_3
    jsr ElementaryCalls::Add
    ldx #OPERAND_ONE
    ldy #OPERAND_TERM_1
    jsr ElementaryCalls::Add
    ldx #OPERAND_TANGENT_30
    jsr Exponential::SubtractFromX
    ldx #OPERAND_X
    jsr SineOfX::CopyToTerm4
    jsr PowerByMultiplying::DivideXByTerm1
    ldx #OPERAND_TERM_3
    ldy #OPERAND_TERM_4
    jsr PowerByMultiplying::Divide
    lda #OPERAND_ARC_DENOMINATOR
    jsr SineOfX::FindQuotient
    jsr ElementaryCalls
    ldx #OPERAND_ARC_CORRECTION
    jsr ElementaryCalls::AddToX
    ldx #OPERAND_TERM_4
    jsr ElementaryCalls::AddToX

    ;; Has the number less its angle. Without the number that is the angle, negated.
    HaveQuotient:
    ldx #OPERAND_Y
    jsr Exponential::SubtractFromX
    lda TurnQuarter
    bne FromQuarterTurn
    jmp ClassifyX::NegateX

    ;; The number was above 1: subtracts from a quarter turn.
    FromQuarterTurn:
    ldx #OPERAND_HALF_PI
    jmp ElementaryCalls::AddToX
.endproc
.a16
.i16

;; Replaces a number from 1 to 2^31 - 2 by the next one of a sequence: 16,807 times it, modulo 2^31 - 1.
.proc NextRandom
    .a8
    .i8
    ldx #OPERAND_RANDOM_MULTIPLIER
    jsr ElementaryCalls::MultiplyX
    ldx #OPERAND_RANDOM_MODULUS
    jsr ElementaryCalls::RemainderOfX
    jsr ClassifyX
    bpl GoFinish
    ldx #OPERAND_RANDOM_MODULUS
    jsr ElementaryCalls::AddToX

    ;; Ends.
    GoFinish:
    jmp FinishFunction
.endproc
.a16
.i16
