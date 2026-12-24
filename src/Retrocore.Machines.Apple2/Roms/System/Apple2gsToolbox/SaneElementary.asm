; retrocore: style=strict
;; The start and the end of SANE's elementary functions, and the calls of the arithmetic that they share
;; ($EF15-$F3A8).

;; SANEElems816: replaces a number by one of the elementary functions of it. The parameters are on the stack: the
;; addresses, or an integer, and the opword last.
;;
;; It keeps the return addresses, and reads the arguments. A NaN among them is the result. The functions use the
;; arithmetic with the default environment, and all end in <FinishFunction>.
;; In: A = the direct page's address
;; Out: A = the word at <Zero> in the caller's direct page, or in ROM 00 its address, carry = clear
.proc SANEElems816
    ;; The highest word of the return addresses.
    ReturnHigh = $EF

    ;; The word below.
    ReturnMiddleWord = $F1

    ;; The lowest word.
    ReturnLow = $F3

    jsl IncrementBusyVector
    phd
    tcd
    pla
    sta CallerDirectPage
    phb
    phb
    pla
    sta CallerDataBank
    phk
    plb
    bra TakeParameters

    ;; An elementary function comes here for another one, with the direct page set.
    AnotherFunction:
    jsl IncrementBusyVector

    ;; Takes the return addresses, the opword and the first argument.
    TakeParameters:
    pla
    sta ReturnLow
    pla
    sta ReturnMiddleWord
    pla
    sta ReturnHigh
    sep #%00110000
    .a8
    .i8
    pla
    sta FunctionIndex
    pla
    clc
    ror FunctionIndex
    ldx FunctionIndex
    lda a:FunctionArguments,x
    sta ArgumentFlags
    pla
    sta ArgumentAddress
    pla
    sta ArgumentAddress + 1
    pla
    sta ArgumentAddress + 2
    pla
    phx
    ldy #10 - 1
    tyx

    ;; Copies the next byte.
    NextByteOfX:
    lda [ArgumentAddress],y
    sta ArgumentX,x
    dey
    dex
    bpl NextByteOfX
    plx
    lda ClassOfY
    sta KeptClasses
    lda SignOfY
    sta KeptClasses + 1
    lda ClassOfX
    sta KeptClasses + 2
    lda SignOfX
    sta KeptClasses + 3
    lda ArgumentFlags
    bmi SecondArgument
    jmp StartFunction

    ;; Has the second argument an address?
    SecondArgument:
    lda FunctionIndex
    cmp #FUNCTION_INTEGER_POWER
    beq IntegerArgument
    pla
    sta OtherAddress
    pla
    sta OtherAddress + 1
    pla
    sta OtherAddress + 2
    pla
    phx
    ldy #10 - 1
    tyx

    ;; Copies the next byte.
    NextByteOfY:
    lda [OtherAddress],y
    sta ArgumentY,x
    dey
    dex
    bpl NextByteOfY
    plx
    lda OtherAddress
    sta ValuePlace
    lda OtherAddress + 1
    sta ValuePlace + 1
    lda OtherAddress + 2
    sta ValuePlace + 2
    jsr ClassifyPlace
    stx ClassOfY
    and #$80
    sta SignOfY
    bra ThirdArgument

    ;; The second argument is an integer.
    IntegerArgument:
    pla
    sta IntegerPower
    pla
    sta IntegerPower + 1

    ;; Is there a third argument?
    ThirdArgument:
    lda #THREE_ARGUMENTS
    and ArgumentFlags
    eor #THREE_ARGUMENTS
    bne StartFunction::CopyX
    pla
    sta OtherAddress
    pla
    sta OtherAddress + 1
    pla
    sta OtherAddress + 2
    pla
    phx
    ldy #10 - 1
    tyx

    ;; Copies the next byte.
    NextByteOfRate:
    lda [OtherAddress],y
    sta ArgumentRate,x
    dey
    dex
    bpl NextByteOfRate
    plx
    jmp StartFunction::CheckNans
.endproc
.a16
.i16

;; The arguments of each function, for <ArgumentFlags>.
FunctionArguments:
    .byte 0, 0, 0, 0, 0, 0, 0, 0
    .byte TWO_ARGUMENTS, TWO_ARGUMENTS, THREE_ARGUMENTS, THREE_ARGUMENTS
    .byte 0, 0, 0, 0, 0

;; Finds the class and the sign of the number at <ValuePlace>.
;; Out: X = the class, A = the sign in bit 7
.proc ClassifyPlace
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    ldx ValuePlace
.if ROM_VERSION != 0
    phd
    phb
    lda ValuePlace + 2
    pha
    bra PushPlace
.endif

    ;; Finds those of the number in bank 0 whose address is in X. A bug of Apple's in ROM 00: it does this for the
    ;; number at <ValuePlace> too, so for one in another bank the class and the sign come from other bytes.
    ClassifyInBank0:
    phd
    phb
    pea 0

    ;; Pushes the address, and calls the arithmetic.
    PushPlace:
    phx
    lda #OPERATION_CLASSIFY
    jmp ElementaryCalls::CallArithmetic
.endproc

;; Starts a function with one or two arguments, and all of them at <StartFunction::CheckNans>.
.proc StartFunction
    .a8
    .i8
    lda #0
    sta ClassOfY

    ;; Copies the first argument to the place of the third.
    CopyX:
    ldx #10

    ;; Copies the next byte.
    NextByte:
    lda ArgumentX - 1,x
    sta ArgumentRate - 1,x
    dex
    bne NextByte
    lda ArgumentAddress
    sta OtherAddress
    lda ArgumentAddress + 1
    sta OtherAddress + 1
    lda ArgumentAddress + 2
    sta OtherAddress + 2

    ;; Finds the class of the last argument, sets the default environment, and keeps on the stack what the end needs.
    CheckNans:
    lda OtherAddress
    sta ValuePlace
    lda OtherAddress + 1
    sta ValuePlace + 1
    lda OtherAddress + 2
    sta ValuePlace + 2
    jsr ClassifyPlace
    stx ClassOfX
    and #$80
    sta SignOfX
    rep #%00110000
    .a16
    .i16
    lda SANEElems816::ReturnHigh
    pha
    lda SANEElems816::ReturnMiddleWord
    pha
    lda SANEElems816::ReturnLow
    pha
    jsr EnterProcedure
    .a8
    .i8
    lda ArgumentAddress + 2
    pha
    lda ArgumentAddress + 1
    pha
    lda ArgumentAddress
    pha
    lda KeptEnvironment + 1
    pha
    lda KeptEnvironment
    pha
    lda KeptClasses
    pha
    lda KeptClasses + 1
    pha
    lda KeptClasses + 2
    pha
    lda KeptClasses + 3
    pha
    lda ClassOfY
    cmp #CLASS_INFINITY
    bpl CheckLast
    ldx #OPERAND_RATE
    jsr CopyToX
    ldx #OPERAND_Y
    jsr ElementaryCalls::AddToX
    jmp GoFinish

    ;; Is the last argument a NaN?
    CheckLast:
    lda ClassOfX
    cmp #CLASS_INFINITY
    bpl GoToFunction
    ldx #OPERAND_RATE
    ldy #OPERAND_X
    lda #OPERATION_TO_EXTENDED
    jsr ElementaryCalls::Arithmetic

    ;; The NaN is the result.
    GoFinish:
    jmp FinishFunction
.endproc
.a16
.i16

;; Keeps the environment in <KeptEnvironment>, and sets the default one.
.proc EnterProcedure
    phd
    phb
    pea 0
    clc
    tdc
    adc #KeptEnvironment
    pha
    lda #OPERATION_PROCEDURE_ENTRY
    jmp ElementaryCalls::CallArithmetic
.endproc

;; Goes to the function's routine.
.proc GoToFunction
    .a8
    .i8
    lda FunctionIndex
    asl a
    tay
    lda a:ElementaryFunctions + 1,y
    pha
    lda a:ElementaryFunctions,y
    pha
    rts
.endproc
.a16
.i16

;; The elementary functions by their opwords, from 0 up: each routine's address less one.
ElementaryFunctions:
    .word Logarithm - 1, Logarithm - 1, Logarithm - 1, Logarithm - 1
    .word Exponential - 1, Exponential - 1, ExponentialLess1 - 1, ExponentialLess1 - 1
    .word PowerOfInteger - 1, PowerOfNumber - 1, Compound - 1, Annuity - 1
    .word Arctangent - 1, Sine - 1, Cosine - 1, Tangent - 1, NextRandom - 1

;; The calls of the arithmetic. The operand numbers in X and Y are offsets into <OperandPlaces>: the operand in X is
;; the source, and that in Y is the destination.
;;
;; This one multiplies the result by <Term2>.
;; Out: P = the flags from the arithmetic
.proc ElementaryCalls
    .a8
    .i8
    ldx #OPERAND_TERM_2

    ;; Multiplies the result by the operand in X.
    MultiplyX:
    ldy #OPERAND_X

    ;; Multiplies the operand in Y by the one in X.
    Multiply:
    lda #OPERATION_MULTIPLY
    bne Arithmetic

    ;; Multiplies <Term2> by <Term1>.
    MultiplyTerm2ByTerm1:
    ldx #OPERAND_TERM_1

    ;; Multiplies <Term2> by the operand in X.
    MultiplyTerm2:
    ldy #OPERAND_TERM_2
    bne Multiply

    ;; Divides <Term1> by 2.
    HalveTerm1:
    ldx #OPERAND_HALF

    ;; Multiplies <Term1> by the operand in X.
    MultiplyTerm1:
    ldy #OPERAND_TERM_1
    bne Multiply

    ;; Multiplies <PowerPart> by <ArgumentY>.
    MultiplyPartByY:
    ldx #OPERAND_Y

    ;; Multiplies <PowerPart> by the operand in X.
    MultiplyPart:
    ldy #OPERAND_POWER_PART
    bne Multiply

    ;; Replaces the result by the remainder of its division by the operand in X.
    RemainderOfX:
    ldy #OPERAND_X
    lda #OPERATION_REMAINDER
    bne Arithmetic

    ;; Adds 1 to the result.
    AddOne:
    ldx #OPERAND_ONE

    ;; Adds the operand in X to the result.
    AddToX:
    ldy #OPERAND_X

    ;; Adds the operand in X to the one in Y.
    Add:
    lda #OPERATION_ADD

    ;; Does the operation in A with the operands in X and Y.
    Arithmetic:
    sta ValuePlace
    rep #%00110000
    .a16
    .i16
    phd
    phb
    jsr FindOperand
    phx
    pha
    tyx
    ldy #FORMAT_EXTENDED

    ;; Pushes the address of the operand in X, and the opword, which has the format in Y.
    PushDestination:
    jsr FindOperand
    phx
    pha
    sep #%00110000
    .a8
    .i8
    tya
    pha
    lda ValuePlace

    ;; Calls the arithmetic with the operation in A, and puts the registers back.
    CallArithmetic:
    .a16
    .i16
    pha
    rep #%00110000
    jsl FIRMWARE_BANK + CallArithmeticFar
    sep #%00110000
    .a8
    .i8
    php
    pla
    plb
    pld
    pha
    plp
    rts

    ;; Does the operation in A, which has an integer: the source is the operand in X, and the destination the one in
    ;; Y.
    WithInteger:
    sta ValuePlace
    rep #%00110000
    .a16
    .i16
    phd
    phb
    jsr FindOperand
    phx
    pha
    tyx
    ldy #FORMAT_INTEGER
    bra PushDestination

    ;; Does the operation in Y with the operand in X.
    OneOperand:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    phd
    phb
    jsr FindOperand
    phx
    pha
    sep #%00110000
    .a8
    .i8
    lda #FORMAT_EXTENDED
    pha
    tya
    bne CallArithmetic

    ;; Does the operation in X with the value of the word whose operand number is in Y.
    WithWord:
    stz ValuePlace + 2
    rep #%00110000
    .a16
    .i16
    phd
    phb
    clc
    tdc
    adc a:OperandPlaces,y
    sta ValuePlace
    lda [ValuePlace]
    pha
    sep #%00110000
    .a8
    .i8
    lda #FORMAT_INTEGER
    pha
    txa
    jmp CallArithmetic

    ;; Does the operation in Y without an operand.
    WithoutOperand:
    .a16
    .i16
    phd
    phb
    tya
    bra CallArithmetic

    ;; Replaces <PowerPart> by an elementary function of it. The opword is in Y.
    FunctionOfPart:
    .a8
    .i8
    ldx #OPERAND_POWER_PART
    rep #%00110000
    .a16
    .i16
    phd
    phb
    jsr FindOperand
    phx
    pha
    phy
    sep #%00110000
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    jsl FIRMWARE_BANK + CallFunctionFar
    plb
    pld
    sep #%00110000
    .a8
    .i8
    rts

    ;; Returns the address of the operand in X: the low word in A, and the bank in X.
    FindOperand:
    php
    sep #%00110000
    cpx #OPERAND_LOG_NUMERATOR
    bcc InDirectPage
    cpx #OPERAND_EXCEPTIONS
    bcs InDirectPage
    lda #0
    pha
    rep #%00110000
    .a16
    .i16
    lda a:OperandPlaces,x
    phb
    plx
    bra HaveAddress

    ;; It is in the direct page.
    InDirectPage:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    clc
    tdc
    adc a:OperandPlaces,x
    ldx #0

    ;; Has the address.
    HaveAddress:
    plp
    .a8
    .i8
    rts
.endproc
.a16
.i16

;; Finds the value of the polynomial in Y for <Term2>, and puts it in the operand in X.
;;
;; Horner's rule: multiplies by the variable and adds the next coefficient. A polynomial has the count of its terms
;; after the first one in a word, and then the coefficients, that of the highest power first.
.proc EvaluatePolynomial
    ;; The address of the variable.
    Variable = $7C

    ;; The address of the next coefficient.
    Coefficient = $7F

    ;; The address of the value.
    Value = $EF

    ;; The count of the terms still to add.
    TermsLeft = $F2

    .a8
    .i8
    lda #OPERAND_TERM_2
    bne HaveVariable

    ;; Finds the value for <Term3>, and puts it in <Term2>.
    OfTerm3:
    ldx #14
    lda #OPERAND_TERM_3
    bne HaveVariable

    ;; Finds the value for <Term1> of the polynomial in <PolynomialPlace>.
    OfTerm1:
    lda #OPERAND_TERM_1
    ldy PolynomialPlace

    ;; Has the operand number of the variable in A.
    HaveVariable:
    rep #%00110000
.if ROM_VERSION != 0
    .a16
    .i16

    ; ROM 00 leaves what the high byte had.
    and #$00FF
.endif
    sta Variable
    clc
    tdc
    adc a:OperandPlaces,x
    sta Value
    lda a:OperandPlaces,y
    sta Coefficient
    ldx Variable
    clc
    tdc
    adc a:OperandPlaces,x
    sta Variable
    sep #%00110000
    .a8
    .i8
    ldy #0
    lda (Coefficient),y
    sta TermsLeft
    ldx #2
    ldy #OPERATION_TO_EXTENDED
    jsr WithCoefficient

    ;; Multiplies by the variable, and adds the next coefficient.
    NextTerm:
    ldy #OPERATION_MULTIPLY
    jsr WithVariable
    ldx #10
    ldy #OPERATION_ADD
    jsr WithCoefficient
    dec TermsLeft
    bne NextTerm
    rts

    ;; Goes on by X bytes to the next coefficient, and does the operation in Y with it.
    WithCoefficient:
    clc
    txa
    adc Coefficient
    sta Coefficient
    lda Coefficient + 1
    adc #0
    sta Coefficient + 1
    ldx #0
    phd
    phb
    phx
    phb
    pha
    lda Coefficient

    ;; Pushes the lowest byte of the source's address, and the destination's address.
    PushRest:
    pha
    pea 0
    lda Value + 1
    pha
    lda Value
    pha
    lda #0
    pha
    tya
    jmp ElementaryCalls::CallArithmetic

    ;; Does the operation in Y with the variable.
    WithVariable:
    phd
    phb
    pea 0
    lda Variable + 1
    pha
    lda Variable
    bra PushRest
.endproc
.a16
.i16

;; The calls for the exceptions. This one clears an underflow.
.proc ExceptionCalls
    .a8
    .i8
    lda #EXCEPTION_UNDERFLOW
    bne Clear

    ;; Clears an overflow.
    ClearOverflow:
    lda #EXCEPTION_OVERFLOW
    bne Clear

    ;; Clears an invalid operation.
    ClearInvalid:
    lda #EXCEPTION_INVALID
    bne Clear

    ;; Clears a rounded result.
    ClearInexact:
    lda #EXCEPTION_INEXACT

    ;; Clears the exceptions in A.
    Clear:
    sta TestedExceptions
    rep #%00110000
    .a16
    .i16
    ldy #OPERATION_GET_ENVIRONMENT
    jsr ElementaryCalls::WithoutOperand
    .a8
    .i8
    stx ScalePower
    sty ScalePower + 1
    lda TestedExceptions
    eor #$FF
    and ScalePower + 1
    sta ScalePower + 1
    phd
    phb
    lda ScalePower + 1
    pha
    lda ScalePower
    pha
    pha
    lda #OPERATION_SET_ENVIRONMENT
    jmp ElementaryCalls::CallArithmetic

    ;; Makes an overflow happen.
    SetOverflow:
    lda #EXCEPTION_OVERFLOW
    bne Set

    ;; Makes an underflow happen.
    SetUnderflow:
    lda #EXCEPTION_UNDERFLOW
    bne Set

    ;; Makes a division by zero happen.
    SetDivideByZero:
    lda #EXCEPTION_DIVIDE_BY_ZERO
    bne Set

    ;; Makes an invalid operation happen.
    SetInvalid:
    lda #EXCEPTION_INVALID
    bne Set

    ;; Makes a rounded result happen.
    SetInexact:
    lda #EXCEPTION_INEXACT

    ;; Makes the exceptions in A happen.
    Set:
    sta TestedExceptions
    ldx #OPERATION_SET_EXCEPTION
    bne HaveOperation

    ;; Tests for an underflow.
    TestUnderflow:
    lda #EXCEPTION_UNDERFLOW
    bne Test

    ;; Tests for an overflow.
    TestOverflow:
    lda #EXCEPTION_OVERFLOW
    bne Test

    ;; Tests for a division by zero.
    TestDivideByZero:
    lda #EXCEPTION_DIVIDE_BY_ZERO
    bne Test

    ; Nothing runs this: tests for an invalid operation.
    lda #EXCEPTION_INVALID
    bne Test

    ;; Tests for a rounded result.
    TestInexact:
    lda #EXCEPTION_INEXACT

    ;; Tests the exceptions in A.
    Test:
    sta TestedExceptions
    ldx #OPERATION_TEST_EXCEPTION

    ;; Has the operation in X.
    HaveOperation:
    lda #0
    sta TestedExceptions + 1

    ;; Calls the arithmetic with the word in <TestedExceptions>.
    CallWithExceptions:
    ldy #OPERAND_EXCEPTIONS
    jmp ElementaryCalls::WithWord
.endproc
.a16
.i16

;; Copies the operand in X to the result.
;; Uses: A, X, Y
.proc CopyToX
    .a8
    .i8
    ldy #OPERAND_X

    ;; Copies the operand in X to the one in Y.
    Copy:
    jsr ElementaryCalls::FindOperand
    sta ValuePlace
    xba
    sta ValuePlace + 1
    stx ValuePlace + 2
    stz OtherPlace + 2
    rep #%00110000
    .a16
    .i16
    clc
    tdc
    adc a:OperandPlaces,y
    sta OtherPlace
    ldy #8

    ;; Copies the next word.
    NextWord:
    lda [ValuePlace],y
    sta [OtherPlace],y
    dey
    dey
    bpl NextWord
    sep #%00110000
    .a8
    .i8
    rts
.endproc
.a16
.i16

;; Changes the sign of <ScalePower>.
.proc NegateScale
    .a8
    .i8
    sec
    lda #0
    sbc ScalePower
    sta ScalePower
    lda #0
    sbc ScalePower + 1
    sta ScalePower + 1
    rts
.endproc
.a16
.i16

;; Multiplies the number at <ChangedPlace> by 2 to the power of the integral number at <OtherPlace>.
;;
;; A scale takes an integer. A power above 32,767 takes a scale by 32,767 and one by the rest. One above 65,534 takes
;; two by 32,767, and what is left cannot matter.
.proc ScaleValue
    .a8
    .i8
    lda a:GreatestPower
    sta ScalePower
    lda a:GreatestPower + 1
    sta ScalePower + 1
    phx
    ldy #10 - 1
    tyx

    ;; Copies the next byte of the power.
    NextByte:
    lda [OtherPlace],y
    sta Term3,x
    dey
    dex
    bpl NextByte
    plx
    ldx #OPERAND_TERM_3
    jsr ClassifyX::Absolute
    jsr CompareWithGreatest
    bvs CheckAgain
    beq CheckAgain
    ldx #OPERAND_GREATEST_SCALE
    ldy #OPERAND_TERM_3
    jsr Exponential::Subtract
    jsr GiveSign

    ;; Is it still larger?
    CheckAgain:
    jsr CompareWithGreatest
    bvs HavePower
    beq HavePower
    ldx #OPERAND_GREATEST_SCALE
    jmp ScaleLast

    ;; Has the power.
    HavePower:
    ldx #OPERAND_TERM_3

    ;; Makes an integer of it.
    ScaleLast:
    ldy #OPERAND_SCALE
    lda #OPERATION_FROM_EXTENDED
    jsr ElementaryCalls::WithInteger
    jmp GiveSign

    ;; Scales by the integer.
    ScaleByInteger:
    phd
    phb
    lda ScalePower + 1
    pha
    lda ScalePower
    pha
    lda #0
    pha
    lda ChangedPlace + 2
    pha
    lda ChangedPlace + 1
    pha
    lda ChangedPlace
    pha
    lda #0
    pha
    lda #OPERATION_SCALE
    jmp ElementaryCalls::CallArithmetic

    ;; Gives the integer the power's sign, and scales.
    GiveSign:
    rep #%00110000
    .a16
    .i16
    ldx OtherPlace
    jsr ClassifyPlace::ClassifyInBank0
    .a8
    .i8
    bpl HaveSign
    jsr NegateScale

    ;; Has the sign.
    HaveSign:
    jmp ScaleByInteger
.endproc
.a16
.i16

;; Compares <Term3> with 32,767.
;; Out: negative = 32,767 is less, overflow = it is greater, zero = the two are equal
.proc CompareWithGreatest
    .a8
    .i8
    ldx #OPERAND_GREATEST_SCALE
    ldy #OPERAND_TERM_3

    ;; Compares the operand in X with the one in Y: N = it is less, V = it is greater, Z = the two are equal.
    Compare:
    lda #OPERATION_COMPARE
    jmp ElementaryCalls::Arithmetic
.endproc
.a16
.i16

;; Ends a function with 0 as the result.
.proc FinishWithConstant
    .a8
    .i8
    ldx #OPERAND_ZERO
    bne WithOperand

    ;; Ends it with -0.
    WithMinusZero:
    ldx #OPERAND_MINUS_ZERO
    bne WithOperand

    ;; Ends it with 1.
    WithOne:
    ldx #OPERAND_ONE
    bne WithOperand

    ;; Ends it with -1.
    WithMinusOne:
    ldx #OPERAND_MINUS_ONE
    bne WithOperand

    ;; Ends it with an infinity from a division by zero.
    WithDividedInfinity:
    jsr ExceptionCalls::SetDivideByZero

    ;; Ends it with an infinity.
    WithInfinity:
    ldx #OPERAND_INFINITY
    bne WithOperand

    ;; Ends it with minus infinity from a division by zero.
    WithDividedMinusInfinity:
    jsr ExceptionCalls::SetDivideByZero

    ;; Ends it with minus infinity.
    WithMinusInfinity:
    ldx #OPERAND_MINUS_INFINITY

    ;; Ends it with the operand in X.
    WithOperand:
    jsr CopyToX
    jmp FinishFunction

    ;; Ends it with the NaN of <NanCode> and <NanSign>, and the operation is invalid.
    WithNan:
    lda NanSign
    bne NegativeNan
    lda #$7F
    jmp HaveSign

    ;; The NaN has a sign.
    NegativeNan:
    lda #$FF

    ;; Has the highest byte.
    HaveSign:
    sta ArgumentX + 9
    lda #$FF
    sta ArgumentX + 8
    lda #QUIET_NAN >> 8
    sta ArgumentX + 7
    lda NanCode
    sta ArgumentX + 6
    lda #0
    ldx #5

    ;; Clears the next byte.
    NextByte:
    sta ArgumentX,x
    dex
    bpl NextByte
    jsr ExceptionCalls::SetInvalid
.endproc
.a16
.i16

;; Ends a function: puts the result in its place, and goes to the arithmetic to restore the environment, which makes
;; the exceptions happen there too. That returns to the program.
.proc FinishFunction
    ;; The lowest word of the return addresses.
    ReturnLowest = $EF

    ;; The highest word.
    ReturnHighest = $F3

    .a8
    .i8
    pla
    sta SignOfX
    pla
    sta ClassOfX
    pla
    sta SignOfY
    pla
    sta ClassOfY
    pla
    sta CallerEnvironment
    pla
    sta CallerEnvironment + 1
    pla
    sta ArgumentAddress
    pla
    sta ArgumentAddress + 1
    pla
    sta ArgumentAddress + 2
    ldy #10 - 1
    phx
    tyx

    ;; Copies the next byte.
    NextByte:
    lda ArgumentX,x
    sta [ArgumentAddress],y
    dey
    dex
    bpl NextByte
    plx
    rep #%00110000
    .a16
    .i16
    pla
    sta ReturnLowest
    pla
    sta SANEElems816::ReturnMiddleWord
    pla
    sta ReturnHighest
    lda CallerEnvironment
    pha
    pea OPERATION_PROCEDURE_EXIT
    lda ReturnHighest
    pha
    lda SANEElems816::ReturnMiddleWord
    pha
    lda ReturnLowest
    pha
    jsl DecrementBusyVector
    jmp SANEFP816::AnotherOperation
.endproc

;; Calls an elementary function. The return addresses are as many as for a call of the tool set.
.proc CallFunctionFar
    jsl FIRMWARE_BANK + SANEElems816::AnotherFunction
    rtl
.endproc

;; Calls the arithmetic in the same way.
.proc CallArithmeticFar
    jsl FIRMWARE_BANK + SANEFP816::AnotherOperation
    rtl
.endproc
