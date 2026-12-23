; retrocore: style=strict
;; 8K BASIC's functions of numbers, for Basic8K.asm.

;; The functions. Each has its argument in <Accumulator>, and leaves its value there. They change <Term>, <Factor> and
;; <SeriesVariable>.
.scope Functions

;; SIN: the sine of an angle in radians, by a series after the angle is brought to between 0 and half of
;; <Constants::Pi>.
;; Also: SIN (IMSB8K)
.proc Sine
    call TestSign
    rz
    push psw
    call Absolute

    ;; Takes <Constants::Pi> off until the angle is negative, which turns the sine's sign each time. This takes long for
    ;; big angles. The sign is kept on the stack.
    ;; Also: SIN1 (IMSB8K)
    SubtractPi:
    pop psw
    cma
    push psw
    lxi h,Constants::Pi
    call Arithmetic::Subtract
    jp SubtractPi

    ; Between minus Pi and 0: the sine is the same as far on the other side of minus half of Pi. The angle is made
    ; positive, and its sine has the other sign.
    lxi h,Constants::HalfPi
    push h
    call Arithmetic::Add
    cp Negate
    pop h
    call Arithmetic::Add
    pop psw
    ora a
    cp Negate
    lxi h,Term
    rst STORE
    lda Accumulator
    call ExpandExponent
    jp AddSineSeries
    cpi $FD
    rc

    ;; Divides by half of <Constants::Pi>, and adds the series. An angle below 1/16 is its own sine.
    ;; Also: SIN3A (IMSB8K)
    AddSineSeries:
    lxi h,Constants::HalfPi
    call Arithmetic::Divide
    lxi h,Factor
    rst STORE
    lxi h,Factor
    call Arithmetic::Multiply
    lxi h,Constants::LastSine
    ; Falls into AddSeries.
.endproc

;; Adds a series: ((Cn * x + Cn-1) * x + ... + C1) * x * <Factor> + <Term>.
;; In: Accumulator = x, HL = the last coefficient, after the others and a number whose first byte is 1
;; Also: EVPS (IMSB8K)
.proc AddSeries
    push h
    lxi h,SeriesVariable
    rst STORE
    pop h
    push h
    jmp Multiply

    ;; Adds the coefficient at HL.
    ;; Also: EVPS1 (IMSB8K)
    NextCoefficient:
    push h
    call Arithmetic::Add
    lxi h,SeriesVariable

    ;; Multiplies by x, and goes back to the coefficient before.
    ;; Also: EVPS2 (IMSB8K)
    Multiply:
    call Arithmetic::Multiply
    pop h
    rst ADD_NEXT
    .byte <-NUMBER_SIZE
    mov a,m
    dcr a
    jnz NextCoefficient
    lxi h,Factor
    call Arithmetic::Multiply
    lxi h,Term
    jmp Arithmetic::Add
.endproc

;; COS: the sine of the angle and half of <Constants::Pi> more.
;; Also: COS (IMSB8K)
.proc Cosine
    lxi h,Constants::HalfPi
    call Arithmetic::Add
    jmp Sine
.endproc

;; TAN: the sine divided by the cosine.
;; Also: TAN (IMSB8K)
.proc Tangent
    lxi h,KeptNumber
    rst STORE
    call Cosine
    lxi h,LastNumber
    rst STORE
    lxi h,KeptNumber
    rst LOAD
    call Sine
    lxi h,LastNumber
    jmp Arithmetic::Divide
.endproc

;; ATN: the angle in radians with this tangent.
;; Also: ATN (IMSB8K)
.proc Arctangent
    call TestSign
    jp Positive
    call Negate
    call Positive
    jmp Negate

    ;; Adds the series of (x - 1) / (x + 1) to a quarter of <Constants::Pi>, for x from 0.
    ;; Also: ATN1 (IMSB8K)
    Positive:
    lxi h,Constants::One
    call Arithmetic::Add
    lxi h,Term
    rst STORE
    lxi h,Constants::Two
    call Arithmetic::Subtract
    lxi h,Term
    call Arithmetic::Divide
    lxi h,Factor
    rst STORE
    lxi h,Constants::QuarterPi
    call Arithmetic::Add
    lxi h,Term
    rst STORE
    push h
    rst LOAD
    pop h
    call Arithmetic::Multiply
    lxi h,Constants::LastArctangent
    jmp AddSeries
.endproc

;; LN: the natural logarithm. The number's exponent times the logarithm of 2 is added to a series for a number from 1 up
;; to 2.
;; Also: LN (IMSB8K)
.proc NaturalLogarithm
    call TestSign
    jm OutOfRange
    jz OutOfRange

    ; The exponent, less 1, as a number.
    lxi h,Factor
    rst STORE
    lda Accumulator
    call ExpandExponent
    jz SmallExponent
    jp LargeExponent

    ;; Turns an exponent that isn't positive into a number.
    ;; Also: LN0 (IMSB8K)
    SmallExponent:
    cma
    adi 2
    call FromByte
    call Negate
    jmp AddLogarithmSeries

    ;; Turns a positive exponent into one.
    ;; Also: LN1 (IMSB8K)
    LargeExponent:
    sbi 1
    call FromByte

    ;; Multiplies by the logarithm of 2, and adds the series of the number less 1.
    ;; Also: LN2 (IMSB8K)
    AddLogarithmSeries:
    lxi h,Constants::LogarithmOfTwo
    call Arithmetic::Multiply
    lxi h,Term
    rst STORE
    rst LOAD
    mvi a,1
    sta Accumulator
    lxi h,Constants::One
    push h
    call Arithmetic::Subtract
    pop d
    lxi h,Factor
    call CopyNumber
    lxi h,Constants::LastLogarithm
    jmp AddSeries
.endproc

;; LOG: the logarithm with base 10.
;; Also: LOG (IMSB8K)
.proc Logarithm
    call NaturalLogarithm
    lxi h,Constants::LogarithmOfE
    jmp Arithmetic::Multiply
.endproc

;; EXP: a power of e. It is 2 to the power x * <Constants::BinaryLogarithmOfE>, of which the whole part gives the
;; exponent, and the rest a series.
;; Also: EXP (IMSB8K)
.proc Exponential
    call TestSign
    jp Positive
    call Negate
    call Positive
    lxi h,Term
    rst STORE
    lxi h,Constants::One
    rst LOAD
    lxi h,Term
    jmp Arithmetic::Divide

    ;; Splits the power of 2. The bits of the whole part are taken from its first byte only.
    ;; Also: EXP1 (IMSB8K)
    Positive:
    lxi h,Constants::BinaryLogarithmOfE
    call Arithmetic::Multiply
    lxi h,SeriesVariable
    rst STORE
    call Integer
    lxi h,KeptNumber
    rst STORE
    rst STORE
    lda Accumulator
    mov b,a
    lda Accumulator + Number::FRACTION

    ;; Turns the whole part, whose bits are at the byte's left, into a byte. Then the value's exponent is one more, for
    ;; a fraction of 1/2. It isn't checked: from 62 on, which is EXP(43), the value is wrong, and only some show an OV
    ;; or a UN error.
    ;; Also: ELOOP (IMSB8K)
    ShiftLeft:
    rlc
    dcr b
    jnz ShiftLeft
    inr a
    sta KeptNumber
    mvi a,$80
    sta KeptNumber + 1
    lxi h,Constants::One
    rst LOAD
    lxi h,Term
    rst STORE
    rst STORE
    rst LOAD
    lxi h,WholeNumber
    call Arithmetic::Subtract
    lxi h,Constants::LastExponential
    call AddSeries
    lxi h,KeptNumber
    jmp Arithmetic::Multiply
.endproc

;; ABS: the number without its sign.
;; Out: A = the first byte
;; Keeps: B, C, D, E, H, L
;; Also: ABS (IMSB8K)
.proc Absolute
    lda Accumulator
    ani EXPONENT_MASK
    sta Accumulator
    ret
.endproc

;; SGN: 1 for a positive number, -1 for a negative one, and 0 for 0.
;; Also: SGN (IMSB8K)
.proc Sign
    call TestSign
    rz
    ani NEGATIVE

    ;; Gives 1 with the sign in A.
    ;; Also: SGN1 (IMSB8K)
    MakeOne:
    ori 1
    push psw
    lxi h,Constants::One
    rst LOAD
    pop psw
    sta Accumulator
    ret
.endproc

;; INT: the greatest whole number that isn't above the number.
;; Also: INT (IMSB8K)
.proc Integer
    lxi h,Accumulator
    mov a,m
    ani EXPONENT_NEGATIVE
    jz CheckSign
    mvi b,NUMBER_SIZE
    jmp Clear

    ;; Takes almost 1 from a negative number first. A negative number whose exponent is below 0, such as -0.25, never
    ;; gets here and gives 0.
    ;; Also: INT2 (IMSB8K)
    CheckSign:
    mov a,m
    ora a
    jp CountBits
    lxi h,Constants::AlmostMinusOne
    call Arithmetic::Add
    lxi h,Accumulator
    mov a,m

    ;; Counts the bits after the point. A number with 24 bits before it has none.
    ;; Also: INT3 (IMSB8K)
    CountBits:
    ani EXPONENT_MASK ^ EXPONENT_NEGATIVE
    cpi FRACTION_BITS
    rp
    mov b,a
    mvi a,FRACTION_BITS
    sub b
    mov c,a

    ;; Shifts them out.
    ;; Also: INT4 (IMSB8K)
    ShiftOut:
    lxi h,Accumulator + Number::FRACTION
    xra a
    mvi b,FRACTION_SIZE

    ;; Shifts a byte.
    ;; Also: INT5 (IMSB8K)
    ShiftByte:
    mov a,m
    rar
    mov m,a
    inx h
    dcr b
    jnz ShiftByte
    dcr c
    jnz ShiftOut
    lxi h,Accumulator
    mov a,m
    ani NEGATIVE
    adi FRACTION_BITS
    mov m,a
    jmp Arithmetic::Normalize
.endproc

;; SQR: the square root, by a first guess and two steps of Newton's method. The root of the fraction is taken, and then
;; half of the exponent added, with the root of 2 if it is odd.
;; Also: SQR (IMSB8K)
.proc SquareRoot
    call TestSign
    rz
    jm OutOfRange
    sta KeptExponent
    xra a
    sta Accumulator
    lxi h,Factor
    rst STORE
    lxi h,Constants::RootFactor
    call Arithmetic::Multiply
    lxi h,Constants::RootTerm
    call Arithmetic::Add
    lxi h,Term
    rst STORE
    call ImproveRoot
    lxi h,Term
    rst STORE
    call ImproveRoot
    lda KeptExponent
    call ExpandExponent
    rar
    sta Accumulator
    rnc
    lxi h,Constants::RootOfTwo
    jmp Arithmetic::Multiply
.endproc

;; Takes the mean of the guess, <Term>, and what <Factor> gives divided by it.
;; Also: SQR1 (IMSB8K)
.proc ImproveRoot
    lxi h,Factor
    rst LOAD
    lxi h,Term
    call Arithmetic::Divide
    lxi h,Term
    call Arithmetic::Add
    sui 1
    sta Accumulator
    ret
.endproc

;; Changes the sign of <Accumulator>.
;; Out: A = the first byte
;; Keeps: B, C, D, E, H, L
;; Also: NEG (IMSB8K)
.proc Negate
    call TestSign
    rz
    xri NEGATIVE
    sta Accumulator
    ret
.endproc

;; RND: a number from 0 up to the argument, but not the argument itself.
;;
;; For each of the number's three bytes, the three words of <RandomNumbers> are doubled, with what is above their
;; <RandomModuli> taken off. Then their bytes are added to <RandomSum>, whose low byte this is.
;; Also: RND (IMSB8K)
.proc Random
    lxi h,LastNumber
    rst STORE
    mvi b,NUMBER_SIZE
    lxi h,Accumulator
    call Clear
    mvi c,FRACTION_SIZE
    lxi h,Accumulator + Number::FRACTION
    push h

    ;; Goes on with the next byte.
    ;; Also: RND1 (IMSB8K)
    NextByte:
    lxi h,RandomThird + 1
    mvi b,6
    ora a

    ;; Doubles the three words, from the last to the first.
    ;; Also: RND2 (IMSB8K)
    Double:
    mov a,m
    ral
    mov m,a
    dcx h
    dcr b
    jnz Double
    inx h
    lxi d,RandomModuli
    mvi b,3

    ;; Compares a word with its modulus.
    ;; Also: FND3 (IMSB8K)
    CheckModulus:
    ldax d
    cmp m
    inx d
    inx h
    jc SubtractModulus
    jnz NextModulus
    ldax d
    cmp m
    jnc NextModulus

    ;; Takes the modulus off.
    ;; Also: RND4 (IMSB8K)
    SubtractModulus:
    xchg
    ldax d
    sub m
    stax d
    dcx d
    dcx h
    ldax d
    sbb m
    stax d
    inx d
    inx h
    xchg

    ;; Goes to the next word.
    ;; Also: RND5 (IMSB8K)
    NextModulus:
    inx d
    inx h
    dcr b
    jnz CheckModulus
    mvi b,3

    ;; Adds to the sum, which has 14 bits. It is meant to add the three words, but HL is a byte too far. So the low byte
    ;; gets the sum's own high byte, and then the third word's and the second's, and the high byte gets the low bytes of
    ;; the three. What is worked out after that from C isn't used.
    ;; Also: RND6 (IMSB8K)
    AddWord:
    lxi d,RandomSum + 1
    ldax d
    add m
    stax d
    dcx d
    dcx h
    ldax d
    adc m
    ani $3F
    stax d
    dcx h
    dcr b
    jnz AddWord
    mvi a,8
    sub c
    rar
    pop h
    lda RandomSum + 1
    mov m,a
    inx h
    push h
    dcr c
    jnz NextByte
    pop h
    lda KeepsRandom
    ora a
    jz MultiplyRange
    lxi d,TrueRandomNumbers
    lxi h,RandomNumbers
    mvi b,RANDOM_SIZE
    call CopyFromHL

    ;; Multiplies by the argument.
    ;; Also: RND7 (IMSB8K)
    MultiplyRange:
    call Arithmetic::Normalize
    lxi h,LastNumber
    jmp Arithmetic::Multiply
.endproc

;; INP: a byte from a port. An IN for it is put together in <PortRoutine>.
;; Also: INP (IMSB8K)
.proc Input
    call GetByte
    lxi h,PortRoutine
    mvi m,IN_INSTRUCTION
    inx h
    mov m,a
    inx h
    mvi m,Statements::RETURN_INSTRUCTION
    call PortRoutine
    ; Falls into FromByte.
.endproc

;; Turns a byte into a number.
;; In: A = the byte
;; Out: Accumulator = the number
;; Also: FDEC (IMSB8K)
.proc FromByte
    mov e,a
    mvi d,0
    jmp FromWord
.endproc

;; POS: the column that the output is in.
;; Also: POS (IMSB8K)
.proc Position
    lda Column
    jmp FromByte
.endproc

;; The 8080's IN.
IN_INSTRUCTION = $DB

.endscope
