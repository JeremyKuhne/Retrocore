; retrocore: style=strict
;; SANE's logarithms, exponentials, powers and financial functions ($F3A9-$F941).

;; Finds a logarithm: to the base e or 2, of x or of 1 + x. A negative number gives a NaN, and 0 gives minus infinity
;; and a division by zero.
.proc Logarithm
    .a8
    .i8
    lda ClassOfX
    cmp #CLASS_INFINITY
    beq PlusInfinity
    lda #FUNCTION_PLUS_1
    bit FunctionIndex
    bne OfOnePlusX
    lda ClassOfX
    bmi IsZero
    lda SignOfX
    bmi Invalid
    jmp AnyX

    ;; Infinity stays as it is.
    PlusInfinity:
    lda SignOfX
    bne Invalid
    jmp FinishWithConstant::WithInfinity

    ;; The argument is negative.
    Invalid:
    lda SignOfX
    sta NanSign
    lda #NAN_CODE_LOGARITHM
    sta NanCode
    jmp FinishWithConstant::WithNan

    ;; The function takes 1 + x.
    OfOnePlusX:
    lda ClassOfX
    bpl CheckMinusOne
    jmp FinishFunction

    ;; Is x less than -1?
    CheckMinusOne:
    ldx #OPERAND_MINUS_ONE
    ldy #OPERAND_X
    jsr CompareWithGreatest::Compare
    bvs Invalid
    bmi LessOne
    bne Invalid

    ;; The flags still say so.
    LessOne:
    bmi SmallX

    ;; The number is 0.
    IsZero:
    jmp FinishWithConstant::WithDividedMinusInfinity

    ;; Keeps x itself if 1 + x is between the square roots of 1/2 and 2.
    SmallX:
    jsr KeepX
    jsr ElementaryCalls::AddOne
    ldx #OPERAND_X
    ldy #OPERAND_ROOT_HALF
    jsr CompareWithGreatest::Compare
    bmi AnyX
    beq AnyX
    bvc AnyX
    ldx #OPERAND_ROOT_2
    ldy #OPERAND_X
    jsr CompareWithGreatest::Compare
    bmi AnyX
    beq AnyX
    jsr CopyTerm1ToX
    jsr Log2OfOnePlusX
    jmp HaveLog2

    ;; Copies <Term1> to the result.
    CopyTerm1ToX:
    ldx #OPERAND_TERM_1
    jmp CopyToX

    ;; Copies the result to <Term1>.
    KeepX:
    ldx #OPERAND_X

    ;; Copies the operand in X to <Term1>.
    CopyToTerm1:
    ldy #OPERAND_TERM_1
    jmp CopyToX::Copy

    ;; Copies the result to <Term2>.
    KeepXInTerm2:
    ldx #OPERAND_X

    ;; Copies the operand in X to <Term2>.
    CopyToTerm2:
    ldy #OPERAND_TERM_2
    jmp CopyToX::Copy

    ;; Copies the result to <Term3>.
    KeepXInTerm3:
    ldx #OPERAND_X

    ;; Copies the operand in X to <Term3>.
    CopyToTerm3:
    ldy #OPERAND_TERM_3
    jmp CopyToX::Copy

    ;; Splits the number into its exponent, in <Term1>, and a number between the square roots of 1/2 and 2.
    AnyX:
    jsr KeepX
    ldx #OPERAND_TERM_1
    ldy #OPERATION_LOGB
    jsr ElementaryCalls::OneOperand
    ldx #OPERAND_TERM_1
    jsr ClassifyX::Negate
    jsr ExponentialLess1::ScaleX
    ldx #OPERAND_TERM_1
    jsr ClassifyX::Negate
    ldx #OPERAND_X
    ldy #OPERAND_ROOT_2
    jsr CompareWithGreatest::Compare
    bmi HaveFraction
    beq HaveFraction
    bvc HaveFraction
    ldx #OPERAND_ONE
    ldy #OPERAND_TERM_1
    jsr ElementaryCalls::Add
    jsr HalveX

    ;; The logarithm is the sum of the exponent and the logarithm of the fraction.
    HaveFraction:
    ldx #OPERAND_ONE
    jsr Exponential::SubtractFromX
    jsr Log2OfOnePlusX
    ldx #OPERAND_TERM_1
    jsr ElementaryCalls::AddToX

    ;; Has the logarithm to the base 2. That to the base e takes a multiplication.
    HaveLog2:
    lda #FUNCTION_BASE_2
    bit FunctionIndex
    bne GoFinish
    ldx #OPERAND_LN_2
    jsr ElementaryCalls::MultiplyX

    ;; Ends.
    GoFinish:
    jmp FinishFunction

    ;; Divides the result by 2.
    HalveX:
    rep #%00110000
    .a16
    .i16
    phd
    phb
    lda #$FFFF
    pha
    pea 0
    clc
    tdc
    adc #ArgumentX
    pha
    lda #OPERATION_SCALE
    jmp ElementaryCalls::CallArithmetic

    ;; Replaces the result by the logarithm to the base 2 of 1 + x, for an x between -0.293 and 0.414.
    Log2OfOnePlusX:
    .a8
    .i8
    jsr ClassifyX
    cpx #CLASS_ZERO
    bne CheckSmall
    rts

    ;; A denormalized number needs no more than a division.
    CheckSmall:
    cpx #CLASS_NORMAL
    beq UsePolynomials
    ldx #OPERAND_LN_2
    jmp Divide

    ;; With s = x / (x + 2), the result is the quotient of two polynomials in the square of s, times s.
    UsePolynomials:
    jsr KeepXInTerm2
    ldx #OPERAND_TWO
    jsr ElementaryCalls::AddToX
    ldx #OPERAND_X
    ldy #OPERAND_TERM_2
    jsr PowerByMultiplying::Divide
    ldx #OPERAND_TERM_2
    ldy #OPERAND_TERM_3
    jsr CopyToX::Copy
    ldx #OPERAND_TERM_2
    jsr ElementaryCalls::MultiplyTerm2
    ldx #OPERAND_X
    ldy #OPERAND_LOG_NUMERATOR
    jsr EvaluatePolynomial
    ldx #OPERAND_TERM_3
    jsr ElementaryCalls::MultiplyX
    ldx #OPERAND_TERM_3
    ldy #OPERAND_LOG_DENOMINATOR
    jsr EvaluatePolynomial
    jsr ExceptionCalls
    ldx #OPERAND_TERM_3

    ;; Divides by the operand in X. The result is rounded.
    Divide:
    jsr PowerByMultiplying::DivideX
    jmp ExceptionCalls::SetInexact
.endproc
.a16
.i16

;; Raises e or 2 to a power.
;;
;; It splits the power into an integer, in <Term1>, and a rest of at most a half for 2 to a power less 1. The result
;; of a power out of range is an infinity or 0.
.proc Exponential
    .a8
    .i8
    lda ClassOfX
    bpl Number
    cmp #CLASS_ZERO
    beq IsZero
    lda SignOfX
    bmi MinusInfinity
    jmp FinishFunction

    ;; The power is 0.
    IsZero:
    jmp FinishWithConstant::WithOne

    ;; The power is minus infinity.
    MinusInfinity:
    jmp FinishWithConstant

    ;; The power is a number.
    Number:
    lda #FUNCTION_BASE_2
    bit FunctionIndex
    beq BaseE
    jsr SplitPower
    jmp HaveParts

    ;; The base is e.
    BaseE:
    jsr SplitPowerOfE
    jsr ExceptionCalls::TestOverflow
    beq HaveParts

    ;; The power has too large an integer.
    OutOfRange:
    jsr Overflow
    jsr ExceptionCalls::SetUnderflow
    jmp FinishWithConstant

    ;; The result is rounded, and an infinity too for a positive power: then this does not return.
    Overflow:
    jsr ExceptionCalls::SetInexact
    lda SignOfX
    bmi Negative
    pla
    pla
    jmp FinishWithConstant::WithInfinity

    ;; The power is negative.
    Negative:
    jmp ExceptionCalls::ClearOverflow

    ;; Has the integer and the rest.
    HaveParts:
    jsr Exp2Less1
    jsr ExponentialLess1::AddOneAndScale
    jmp FinishFunction

    ;; Splits a power of 2.
    SplitPower:
    jsr Logarithm::KeepX
    jsr ClassifyX::RoundTerm1
    jsr ExceptionCalls::ClearInexact

    ;; Subtracts <Term1> from the result.
    SubtractTerm1:
    ldx #OPERAND_TERM_1

    ;; Subtracts the operand in X from the result.
    SubtractFromX:
    ldy #OPERAND_X

    ;; Subtracts the operand in X from the one in Y.
    Subtract:
    lda #OPERATION_SUBTRACT
    jmp ElementaryCalls::Arithmetic

    ;; Splits a power of e into one of 2: the rest is a remainder for the natural logarithm of 2.
    SplitPowerOfE:
    jsr Logarithm::KeepX
    ldx #OPERAND_LN_2
    jsr ElementaryCalls::RemainderOfX
    ldx #OPERAND_X
    ldy #OPERAND_TERM_1
    jsr Subtract
    ldx #OPERAND_LN_2
    ldy #OPERAND_TERM_1
    jsr PowerByMultiplying::Divide
    jsr ClassifyX::RoundTerm1
    ldx #OPERAND_LN_2
    jsr PowerByMultiplying::DivideX
    jmp ExceptionCalls::ClearInexact
.endproc
.a16
.i16

;; Raises e or 2 to a power, and subtracts 1. It is exact for small powers too.
.proc ExponentialLess1
    .a8
    .i8
    lda ClassOfX
    bpl Number
    cmp #CLASS_ZERO
    beq GoFinish
    lda SignOfX
    bpl GoFinish
    jmp FinishWithConstant::WithMinusOne

    ;; The result is the power itself.
    GoFinish:
    jmp FinishFunction

    ;; The power is a number.
    Number:
    lda #FUNCTION_BASE_2
    bit FunctionIndex
    beq BaseE
    lda ClassOfX
    beq Base2
    ldx #OPERAND_LN_2
    jsr ElementaryCalls::MultiplyX

    ;; The result is the operand itself, which is very small.
    SmallPower:
    jsr ExceptionCalls::SetUnderflow
    jsr ExceptionCalls::SetInexact
    jmp GoEnd

    ;; The base is 2.
    Base2:
    jsr Exponential::SplitPower
    jmp HaveParts

    ;; The base is e.
    BaseE:
    lda ClassOfX
    bne SmallPower
    jsr Exponential::SplitPowerOfE
    jsr ExceptionCalls::TestOverflow
    beq HaveParts
    jsr Exponential::Overflow
    jmp FinishWithConstant::WithMinusOne

    ;; Has the integer and the rest.
    HaveParts:
    jsr Exp2Less1
    ldx #OPERAND_TERM_1
    ldy #OPERAND_ZERO
    jsr CompareWithGreatest::Compare
    beq GoEnd
    jsr AddOneAndScale
    ldx #OPERAND_ONE
    jsr Exponential::SubtractFromX
    jsr ExceptionCalls

    ;; Ends.
    GoEnd:
    jmp FinishFunction

    ;; Adds 1 to the result.
    AddOneAndScale:
    jsr ElementaryCalls::AddOne

    ;; Multiplies the result by 2 to the power of <Term1>.
    ScaleX:
    rep #%00110000
    .a16
    .i16
    clc
    tdc
    adc #ArgumentX
    sta ChangedPlace
    sep #%00110000
    .a8
    .i8
    stz ChangedPlace + 2
    rep #%00110000
    .a16
    .i16
    clc
    tdc
    adc #Term1
    sta OtherPlace
    sep #%00110000
    .a8
    .i8
    stz OtherPlace + 2
    jmp ScaleValue
.endproc
.a16
.i16

;; Replaces the result by 2 to its power less 1, for a power from -1/2 to 1/2.
;;
;; It is 2 x P / (Q - x P), where P and Q are polynomials in the square of x.
.proc Exp2Less1
    .a8
    .i8
    ldx #OPERAND_X
    ldy #OPERAND_ZERO
    jsr CompareWithGreatest::Compare
    bmi NotZero
    bvs NotZero
    bne NotZero
    rts

    ;; The power is not 0.
    NotZero:
    jsr Logarithm::KeepXInTerm3
    ldx #OPERAND_TERM_3
    ldy #OPERAND_TERM_3
    jsr ElementaryCalls::Multiply
    ldy #OPERAND_EXP_NUMERATOR
    jsr EvaluatePolynomial::OfTerm3
    jsr ElementaryCalls
    ldy #OPERAND_EXP_DENOMINATOR
    jsr EvaluatePolynomial::OfTerm3
    ldx #OPERAND_X
    ldy #OPERAND_TERM_2
    jsr Exponential::Subtract
    ldx #OPERAND_TWO
    jsr ElementaryCalls::MultiplyX
    ldx #OPERAND_TERM_2
    jsr PowerByMultiplying::DivideX
    jsr ExceptionCalls::SetInexact
    jmp ExceptionCalls

    ;; Copies <IntegerPower> to <ScalePower>.
    SetScaleToPower:
    lda IntegerPower
    sta ScalePower
    lda IntegerPower + 1
    sta ScalePower + 1
    rts
.endproc
.a16
.i16

;; Raises a number to an integer power. Any number to the power 0 is 1, 0 and an infinity too.
.proc PowerOfInteger
    .a8
    .i8
    lda IntegerPower
    ora IntegerPower + 1
    bne NotZero
    jmp FinishWithConstant::WithOne

    ;; The power is not 0.
    NotZero:
    lda ClassOfX
    bpl Number
    jsr Exp2Less1::SetScaleToPower
    lsr ScalePower + 1
    ror ScalePower
    bcs CheckPower
    jsr ClassifyX::AbsoluteX

    ;; The number is 0 or an infinity. A positive power leaves it so.
    CheckPower:
    lda IntegerPower + 1
    bmi NegativePower

    ;; Ends.
    GoFinish:
    jmp FinishFunction

    ;; A negative power changes a zero to an infinity, and an infinity to a zero.
    NegativePower:
    lda ClassOfX
    cmp #CLASS_ZERO
    beq OfZero
    jsr ClassifyX
    bmi MinusZero
    jmp FinishWithConstant

    ;; The result is -0.
    MinusZero:
    jmp FinishWithConstant::WithMinusZero

    ;; The number is 0.
    OfZero:
    jsr ClassifyX
    bmi OfMinusZero
    jmp FinishWithConstant::WithDividedInfinity

    ;; The number is -0.
    OfMinusZero:
    jmp FinishWithConstant::WithDividedMinusInfinity

    ;; The number is not a zero or an infinity.
    Number:
    jsr PowerOfNumber::SetPowerLeft
    lda PowerLeft + 1
    bne LargePower
    jsr PowerByMultiplying
    jmp FinishFunction

    ;; The power has more than 8 bits: uses logarithms, and an odd power of a negative number is negative.
    LargePower:
    jsr ClassifyX
    and #$80
    pha
    jsr ClassifyX::AbsoluteX
    ldx #OPERAND_INTEGER
    ldy #OPERAND_Y
    lda #OPERATION_TO_EXTENDED
    jsr ElementaryCalls::WithInteger
    jsr PowerByLogarithm
    pla
    bpl GoEnd
    lsr IntegerPower
    bcc GoEnd
    jsr ClassifyX::NegateX

    ;; Ends.
    GoEnd:
    jmp FinishFunction
.endproc
.a16
.i16

;; Finds the class and the sign of the result.
;; Out: X = the class, Y = the sign in bit 7, negative = the sign
.proc ClassifyX
    .a8
    .i8
    ldx #OPERAND_X
    ldy #OPERATION_CLASSIFY

    ;; Does the operation in Y with the operand in X.
    GoOneOperand:
    jmp ElementaryCalls::OneOperand

    ;; Changes the sign of the result.
    NegateX:
    ldx #OPERAND_X

    ;; Changes the sign of the operand in X.
    Negate:
    ldy #OPERATION_NEGATE
    bne GoOneOperand

    ;; Makes the result positive.
    AbsoluteX:
    ldx #OPERAND_X

    ;; Makes the operand in X positive.
    Absolute:
    ldy #OPERATION_ABSOLUTE
    bne GoOneOperand

    ;; Rounds <Term1> to an integer.
    RoundTerm1:
    ldx #OPERAND_TERM_1

    ;; Rounds the operand in X to an integer.
    Round:
    ldy #OPERATION_ROUND
    bne GoOneOperand
.endproc
.a16
.i16

;; Raises the result to the power in <PowerLeft>, of 8 bits, and divides 1 by it for a negative <IntegerPower>.
;;
;; If the power itself has an underflow or an overflow, it starts again with 1 divided by the number.
.proc PowerByMultiplying
    .a8
    .i8
    jsr Logarithm::KeepXInTerm2
    jsr MultiplyUp
    lda IntegerPower + 1
    bmi DivideOne

    ;; The result is the power.
    TakePower:
    ldx #OPERAND_TERM_1
    ldy #OPERAND_X
    jmp Logarithm::CopyTerm1ToX

    ;; The power is negative: divides 1 by the result.
    DivideOne:
    ldx #OPERAND_ONE
    jsr CopyToX
    jsr ExceptionCalls::TestUnderflow
    bne StartAgain
    jsr ExceptionCalls::TestOverflow
    bne StartAgain

    ;; Divides the result by <Term1>.
    DivideXByTerm1:
    ldx #OPERAND_TERM_1

    ;; Divides the result by the operand in X.
    DivideX:
    ldy #OPERAND_X

    ;; Divides the operand in Y by the one in X.
    Divide:
    lda #OPERATION_DIVIDE
    jmp ElementaryCalls::Arithmetic

    ;; Starts again with 1 divided by the number.
    StartAgain:
    jsr ExceptionCalls::ClearOverflow
    jsr ExceptionCalls
    ldx #OPERAND_TERM_2
    jsr DivideX
    jsr PowerOfNumber::SetPowerLeft
    jsr MultiplyUp
    jmp TakePower

    ;; Multiplies the squares of the result for the bits of the power, in <Term1>.
    MultiplyUp:
    ldx #OPERAND_ONE
    jsr Logarithm::CopyToTerm1
    jmp NextBit

    ;; Squares the result.
    NextSquare:
    ldx #OPERAND_X
    jsr ElementaryCalls::MultiplyX

    ;; Is the next bit of the power set?
    NextBit:
    lsr PowerLeft
    bcc CheckLeft
    ldx #OPERAND_X
    jsr ElementaryCalls::MultiplyTerm1

    ;; Are there more bits?
    CheckLeft:
    lda PowerLeft
    bne NextSquare
    rts
.endproc
.a16
.i16

;; Raises the result to the power <ArgumentY>, by way of logarithms to the base 2.
.proc PowerByLogarithm
    .a8
    .i8
    ldx #OPERAND_X
    jsr CopyToPart
    ldy #FUNCTION_LOG_2

    ;; Finds the logarithm of <PowerPart> with the function in Y, multiplies it by <ArgumentY>, and raises 2 to that.
    FinishPart:
    jsr ElementaryCalls::FunctionOfPart
    jsr ElementaryCalls::MultiplyPartByY
    ldy #FUNCTION_EXP_2
    jsr ElementaryCalls::FunctionOfPart

    ;; Copies <PowerPart> to the result.
    TakePart:
    ldx #OPERAND_POWER_PART
    jmp CopyToX

    ;; Copies the rate to <PowerPart>.
    RateToPart:
    ldx #OPERAND_RATE

    ;; Copies the operand in X to <PowerPart>.
    CopyToPart:
    ldy #OPERAND_POWER_PART
    jmp CopyToX::Copy
.endproc
.a16
.i16

;; Raises a number to the power of another one. A negative number needs an integral power.
.proc PowerOfNumber
    .a8
    .i8
    lda SignOfX
    bmi NegativeNumber
    jsr OfPositive
    jmp FinishFunction

    ;; Drops a return address.
    InvalidInner:
    pla
    pla

    ;; There is no such power.
    Invalid:
    jsr ExceptionCalls::ClearInexact
    lda #NAN_CODE_POWER

    ;; The NaN has the code in A.
    SetNan:
    sta NanCode
    lda SignOfY
    sta NanSign
    jmp FinishWithConstant::WithNan

    ;; The number is negative. Is the power an integer?
    NegativeNumber:
    lda ClassOfY
    cmp #CLASS_INFINITY
    beq Invalid
    ldx #OPERAND_Y
    jsr Logarithm::CopyToTerm1
    ldx #OPERAND_Y
    jsr ClassifyX::Round

    ; This changes nothing more. The exception of the first time tells that the power is not integral.
    ldx #OPERAND_Y
    jsr ClassifyX::Round
    jsr ExceptionCalls::TestInexact
    bne Invalid
    ldx #OPERAND_TWO
    ldy #OPERAND_TERM_1
    jsr PowerByMultiplying::Divide
    jsr ClassifyX::RoundTerm1
    rep #%00110000
    .a16
    .i16
    ldy #OPERATION_GET_ENVIRONMENT
    jsr ElementaryCalls::WithoutOperand
    .a8
    .i8
    stx PolynomialPlace
    sty PolynomialPlace + 1
    jsr ExceptionCalls::ClearInexact
    jsr ClassifyX::AbsoluteX
    jsr OfPositive
    lda #EXCEPTION_INEXACT
    bit PolynomialPlace + 1
    beq GoFinish
    jsr ClassifyX::NegateX

    ;; Ends.
    GoFinish:
    jmp FinishFunction

    ;; Raises a positive number to the power.
    OfPositive:
    lda ClassOfX
    cmp #CLASS_ZERO
    bne NotZero
    lda ClassOfY
    cmp #CLASS_ZERO
    bne OfZero
    jmp InvalidInner

    ;; The number is 0.
    OfZero:
    lda SignOfY
    bpl ZeroResult
    jsr ExceptionCalls::SetDivideByZero
    ldx #OPERAND_INFINITY
    bne TakeConstant

    ;; The result is 0.
    ZeroResult:
    ldx #OPERAND_ZERO

    ;; Copies the operand in X to the result.
    TakeConstant:
    jmp CopyToX

    ;; Is the number an infinity?
    NotZero:
    bpl CheckInfinite
    lda ClassOfY
    cmp #CLASS_ZERO
    bne TryInteger
    jmp InvalidInner

    ;; An infinite power of 1 is invalid.
    CheckInfinite:
    lda ClassOfY
    cmp #CLASS_INFINITY
    bne TryInteger
    ldx #OPERAND_X
    ldy #OPERAND_ONE
    jsr CompareWithGreatest::Compare
    bmi TryInteger
    bvs TryInteger
    bne TryInteger
    jmp InvalidInner

    ;; Is the power a 16-bit integer?
    TryInteger:
    ldx #OPERAND_Y
    ldy #OPERAND_INTEGER
    lda #OPERATION_FROM_EXTENDED
    jsr ElementaryCalls::WithInteger
    lda #EXCEPTION_INVALID | EXCEPTION_INEXACT
    sta TestedExceptions
    ldx #OPERATION_TEST_EXCEPTION
    jsr ExceptionCalls::CallWithExceptions
    beq IntegralPower
    jsr ExceptionCalls::ClearInvalid
    jmp UseLogarithms

    ;; It is.
    IntegralPower:
    jsr ExceptionCalls::ClearInvalid
    jsr SetPowerLeft
    lda PowerLeft + 1
    bne UseLogarithms
    jmp PowerByMultiplying

    ;; Sets <PowerLeft> to <IntegerPower>, made positive.
    SetPowerLeft:
    lda IntegerPower
    sta PowerLeft
    lda IntegerPower + 1
    sta PowerLeft + 1
    lda IntegerPower + 1
    bpl Done
    jsr Exp2Less1::SetScaleToPower
    jsr NegateScale
    lda ScalePower
    sta PowerLeft
    lda ScalePower + 1
    sta PowerLeft + 1

    ;; Returns.
    Done:
    rts

    ;; Uses logarithms.
    UseLogarithms:
    jsr ExceptionCalls::ClearInexact
    clc
    lda ClassOfY
    jsr PowerByLogarithm
    lda ClassOfY
    clc
    lda ClassOfY
    bpl HaveResult
    jmp ExceptionCalls::ClearInexact

    ;; Returns.
    HaveResult:
    rts
.endproc
.a16
.i16

;; Finds what a sum of 1 grows to: 1 and the rate, to the power of the number of periods. A rate less than -1 is
;; invalid.
.proc Compound
    .a8
    .i8
    ldx #OPERAND_RATE
    ldy #OPERAND_MINUS_ONE
    jsr CompareWithGreatest::Compare
    beq MinusOne
    bvs AboveMinusOne
    jmp Invalid

    ;; The rate is -1: the result is 0 to the power.
    MinusOne:
    lda ClassOfY
    cmp #CLASS_ZERO
    bne CheckSign

    ;; The result is 1.
    GoOne:
    jmp FinishWithConstant::WithOne

    ;; Is the number of periods negative?
    CheckSign:
    lda SignOfY
    bpl GoZero
    jmp FinishWithConstant::WithDividedInfinity

    ;; The result is 0.
    GoZero:
    jmp FinishWithConstant

    ;; Is the number of periods a number?
    AboveMinusOne:
    lda ClassOfY
    cmp #CLASS_ZERO
    beq GoOne
    bpl Number
    lda ClassOfX
    cmp #CLASS_ZERO
    bne InfinitePeriods
    jmp Invalid

    ;; The signs of the periods and the rate decide.
    InfinitePeriods:
    lda SignOfY
    eor SignOfX
    bne GoZero
    jmp FinishWithConstant::WithInfinity

    ;; Uses the logarithm of 1 + x, which is exact for a small rate.
    Number:
    jsr PowerByLogarithm::RateToPart
    ldy #FUNCTION_LOG_2_PLUS_1
    jsr PowerByLogarithm::FinishPart
    jsr ExceptionCalls::ClearOverflow
    jsr ExceptionCalls
    jsr ExceptionCalls::TestInexact
    beq GoFinish
    jsr ClassifyX
    cpx #CLASS_NORMAL
    beq GoFinish
    cpx #CLASS_INFINITY
    bne IsRounded
    jsr ExceptionCalls::SetOverflow
    jmp FinishFunction

    ;; The result is denormalized or 0.
    IsRounded:
    jsr ExceptionCalls::SetUnderflow

    ;; Ends.
    GoFinish:
    jmp FinishFunction

    ;; There is no such result.
    Invalid:
    lda #NAN_CODE_FINANCIAL
    jmp PowerOfNumber::SetNan
.endproc
.a16
.i16

;; Finds the present value of payments of 1: (1 - (1 + rate) ^ -periods) / rate. A rate of 0 gives the number of
;; periods.
.proc Annuity
    .a8
    .i8
    ldx #OPERAND_RATE
    ldy #OPERAND_MINUS_ONE
    jsr CompareWithGreatest::Compare
    bmi Compound::Invalid
    bvs AboveMinusOne
    bne Compound::Invalid

    ;; The rate is -1 or more. Is it more?
    AboveMinusOne:
    bmi CheckPeriods
    bvs CheckPeriods
    bne CheckPeriods
    lda ClassOfY
    cmp #CLASS_ZERO
    beq GoZero
    lda SignOfY
    bmi GoMinusOne
    jmp FinishWithConstant::WithDividedInfinity

    ;; The result is -1.
    GoMinusOne:
    jmp FinishWithConstant::WithMinusOne

    ;; Is the number of periods 0?
    CheckPeriods:
    lda ClassOfY
    cmp #CLASS_ZERO
    bne CheckRate

    ;; The result is 0.
    GoZero:
    jmp FinishWithConstant

    ;; Is the rate 0 or infinite?
    CheckRate:
    lda ClassOfX
    cmp #CLASS_ZERO
    beq GoPeriods
    bpl HaveRate
    jmp InfiniteRate

    ;; The result is the number of periods.
    GoPeriods:
    ldx #OPERAND_Y
    jmp FinishWithConstant::WithOperand

    ;; The rate is infinite.
    InfiniteRate:
    lda SignOfY
    bpl GoZero
    ldx #OPERAND_Y
    ldy #OPERAND_MINUS_ONE
    jsr CompareWithGreatest::Compare
    beq GoMinusOne
    bmi GoMinusInfinity
    jmp FinishWithConstant::WithMinusZero

    ;; The result is minus infinity.
    GoMinusInfinity:
    jmp FinishWithConstant::WithMinusInfinity

    ;; The rate is a number. Is the number of periods infinite?
    HaveRate:
    lda ClassOfY
    bpl Number
    lda SignOfY
    eor SignOfX
    bne GoPeriods
    ldx #OPERAND_ONE
    jsr Logarithm::CopyToTerm2
    ldx #OPERAND_RATE
    ldy #OPERAND_TERM_2
    jsr PowerByMultiplying::Divide
    ldx #OPERAND_TERM_2
    jmp FinishWithConstant::WithOperand

    ;; Uses the logarithm and the exponential for numbers near 1.
    Number:
    jsr PowerByLogarithm::RateToPart
    ldx #OPERAND_RATE
    ldy #OPERAND_TERM_4
    jsr CopyToX::Copy
    lda ClassOfX
    bne HaveLogarithm
    ldy #FUNCTION_LOG_2_PLUS_1
    jsr ElementaryCalls::FunctionOfPart

    ;; Has the logarithm of 1 + rate, to the base 2 or e.
    HaveLogarithm:
    jsr ElementaryCalls::MultiplyPartByY
    ldx #OPERAND_POWER_PART
    jsr ClassifyX::Negate
    lda ClassOfX
    beq WithBase2
    ldy #FUNCTION_EXP_LESS_1
    jsr ElementaryCalls::FunctionOfPart
    jsr ExceptionCalls::SetInexact
    jmp DivideByRate

    ;; Subtracts 1 from the power of 2.
    WithBase2:
    ldy #FUNCTION_EXP_2_LESS_1
    jsr ElementaryCalls::FunctionOfPart

    ;; Divides by the rate.
    DivideByRate:
    ldx #OPERAND_POWER_PART
    jsr ClassifyX::Negate
    ldx #OPERAND_TERM_4
    ldy #OPERAND_POWER_PART
    jsr PowerByMultiplying::Divide
    jsr ExceptionCalls
    jsr ExceptionCalls::ClearOverflow
    jsr PowerByLogarithm::TakePart
    rep #%00110000
    .a16
    .i16
    clc
    tdc
    adc #ArgumentX
    sta ValuePlace
    sep #%00110000
    .a8
    .i8
    stz ValuePlace + 2
    jsr ClassifyPlace
    txa
    cmp #CLASS_INFINITY
    bne CheckNormal
    jsr ExceptionCalls::SetOverflow
    jmp GoFinish

    ;; Is the result denormalized?
    CheckNormal:
    cmp #CLASS_NORMAL
    beq GoFinish
    jsr ExceptionCalls::SetUnderflow

    ;; Ends.
    GoFinish:
    jmp FinishFunction
.endproc
.a16
.i16
