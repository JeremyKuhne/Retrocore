; retrocore: style=strict
;; 4K BASIC's arithmetic, on six decimal digits, for Basic4K.asm.

;; Sums, products and quotients of <Accumulator> and the number at HL.
.scope Arithmetic

;; Adds a number to <Accumulator>. The digits that the smaller one loses are dropped.
;; In: HL = the number
;; Also: FADD (IMSB4K)
.proc Add
    inx h
    mov a,m
    ora a
    rz
    dcx h
    call Test
    jz Restarts::Load

    ; Compares the exponents.
    lxi d,Accumulator
    ldax d
    call GetExponent
    mov b,a
    mov a,m
    call GetExponent
    mov c,a
    sub b
    jz Align
    jp CheckDifference
    cma
    inr a

    ;; Takes the greater one if the other has no digit in its places.
    ;; Also: FADD3 (IMSB4K)
    CheckDifference:
    cpi DIGITS
    jc Align
    mov a,b
    sub c
    rp
    jmp Restarts::Load

    ;; Copies the number to <Operand>, and moves the digits of the smaller one to the right.
    ;; Also: FADD4 (IMSB4K)
    Align:
    push psw
    push b
    lxi d,Operand
    mvi b,NUMBER_SIZE
    call CopyFromHL
    pop b
    pop psw
    jz AddDigits
    lxi h,Operand + Number::FRACTION
    push psw
    mov a,b
    sub c
    jp ShiftSmaller

    ; <Accumulator> is the smaller, and takes the other's exponent.
    lxi h,Accumulator
    mov a,c
    ani EXPONENT_MASK
    mov c,a
    mov a,m
    ani NEGATIVE
    ora c
    mov m,a
    inx h

    ;; Moves the digits at HL.
    ;; Also: FADD6 (IMSB4K)
    ShiftSmaller:
    pop psw
    mov c,a

    ;; Moves them a place.
    ;; Also: FADD7 (IMSB4K)
    NextPlace:
    mvi b,DIGITS / 2
    mvi d,0
    push h
    call ShiftDigitsRight
    pop h
    dcr c
    jnz NextPlace

    ;; Adds the digits, or subtracts them if the signs differ.
    ;; Also: FADD9 (IMSB4K)
    AddDigits:
    lxi d,Accumulator
    lxi h,Operand
    ldax d
    xra m
    jm SignsDiffer
    lxi d,Accumulator + NUMBER_SIZE - 1
    lxi h,Operand + NUMBER_SIZE - 1
    mvi b,DIGITS / 2
    call AddPairs
    rnc
    ; Falls into Carry.
.endproc

;; Puts a carried 1 before <Accumulator>'s digits, whose last is dropped, and adds 1 to its exponent.
;; Also: FADX1 (IMSB4K)
.proc Carry
    lxi h,Accumulator
    mov a,m
    ani NEGATIVE
    mov b,a
    mov a,m
    call GetExponent
    inr a
    ani EXPONENT_MASK
    ora b
    mov m,a
    inx h
    mvi d,$10
    mvi b,DIGITS / 2
    call ShiftDigitsRight
    ret
.endproc

;; Subtracts <Operand>'s digits from <Accumulator>'s. If that borrows, it does it again the other way round, with the
;; other sign.
;; Also: FADD1 (IMSB4K)
.proc SignsDiffer
    lxi h,Operand + NUMBER_SIZE
    mvi b,NUMBER_SIZE
    call CopyToHL

    ;; Subtracts.
    ;; Also: FADX2 (IMSB4K)
    SubtractDigits:
    lxi d,Accumulator + NUMBER_SIZE - 1
    lxi h,Operand + NUMBER_SIZE - 1
    mvi b,DIGITS / 2
    call SubtractPairs
    jnc Normalize

    ; Exchanges the two, from the copy of <Accumulator> after <Operand>.
    lxi d,Accumulator
    lxi h,Operand
    mvi b,2 * NUMBER_SIZE
    call CopyFromHL
    lxi d,Accumulator
    lxi h,Operand
    mov a,m
    xri NEGATIVE
    stax d
    jmp SubtractDigits
.endproc

;; Moves <Accumulator>'s digits to the left until the first isn't 0, or makes it a plain 0.
;; Also: FNORM (IMSB4K)
.proc Normalize
    lxi h,Accumulator + Number::FRACTION
    mov a,m
    ani LEFT_DIGIT
    rnz
    mov a,m
    inx h
    ora m
    inx h
    ora m
    jnz ShiftLeft
    lxi h,Accumulator
    mvi m,0
    ret

    ;; Moves them a place.
    ;; Also: FNOR1 (IMSB4K)
    ShiftLeft:
    lxi h,Accumulator + NUMBER_SIZE - 1
    mvi b,DIGITS / 2
    mvi d,0

    ;; Moves a pair.
    ;; Also: FNOR2 (IMSB4K)
    NextPair:
    mov a,m
    mov c,a
    rst SHIFT_LEFT
    ora d
    mov m,a
    mov a,c
    call ShiftRight
    mov d,a
    dcx h
    dcr b
    jnz NextPair

    ; Takes 1 from the exponent.
    mov a,m
    ani NEGATIVE
    mov b,a
    mov a,m
    call GetExponent
    dcr a
    ani EXPONENT_MASK
    ora b
    mov m,a
    jmp Normalize
.endproc

;; Subtracts a number from <Accumulator>.
;; In: HL = the number
;; Also: FSUB (IMSB4K)
.proc Subtract
    inx h
    mov a,m
    ora a
    rz
    dcx h
    lxi d,Operand
    mvi b,NUMBER_SIZE
    call CopyFromHL
    lxi h,Operand
    mov a,m
    xri NEGATIVE
    mov m,a
    jmp Add
.endproc

;; Multiplies <Accumulator> by a number.
;; In: HL = the number
;; Also: FMUL (IMSB4K)
.proc Multiply
    call Test
    rz
    inx h
    mov a,m
    dcx h
    ora a
    jz Restarts::Load

    ; Takes the number itself if <Accumulator> is 1.
    lxi d,Accumulator
    ldax d
    ora a
    jnz NotOne
    inx d
    ldax d
    cpi $10
    jnz NotOne
    inx d
    ldax d
    ora a
    jnz NotOne
    inx d
    ldax d
    ora a
    jz Restarts::Load

    ;; Adds the exponents, and 1, and finds the sign.
    ;; Also: FMUL1 (IMSB4K)
    NotOne:
    lxi d,Accumulator
    ldax d
    call GetExponent
    mov b,a
    mov a,m
    call GetExponent
    stc
    adc b
    call CheckExponent
    ani EXPONENT_MASK
    mov b,a
    ldax d
    xra m
    ani NEGATIVE
    ora b
    stax d

    ; Moves the digits to the end of <Operand>. The six bytes before them are cleared: the first three are the product's
    ; last ones, and the others are for the digits' shifts to the left.
    push h
    lxi h,Operand
    mvi b,6
    call Clear
    lxi d,Accumulator + Number::FRACTION
    mvi b,DIGITS / 2

    ;; Moves a pair, and clears its place.
    ;; Also: FMUL5 (IMSB4K)
    NextPair:
    ldax d
    mov m,a
    xra a
    stax d
    inx d
    inx h
    dcr b
    jnz NextPair
    mvi c,DIGITS
    pop h
    rst ADD_NEXT
    .byte NUMBER_SIZE - 1

    ;; Takes the multiplier's next digit, from the last.
    ;; Also: FMUL6 (IMSB4K)
    NextDigit:
    mov a,c
    rar
    mov a,m
    jc TakeLeft
    ani DIGIT_MASK
    jmp AddTimes

    ;; Takes the left one of a pair.
    ;; Also: FMUL7 (IMSB4K)
    TakeLeft:
    call ShiftRight

    ;; Adds the number that many times.
    ;; Also: FMUL8 (IMSB4K)
    AddTimes:
    mov b,a
    push h
    push b
    mov c,b
    ora a
    jz ShiftNumber

    ;; Adds it once.
    ;; Also: FMUL9 (IMSB4K)
    AddOnce:
    lxi d,Operand + 2
    lxi h,Operand + 8
    mvi b,6
    call AddPairs
    dcr c
    jnz AddOnce

    ;; Moves the number a place to the left for the next digit.
    ;; Also: FMUX1 (IMSB4K)
    ShiftNumber:
    mvi d,0
    mvi b,6
    lxi h,Operand + 8
    call ShiftDigitsLeft
    pop b
    pop h
    dcr c
    jz NormalizeProduct
    mov a,c
    rar
    jc NextDigit
    dcx h
    jmp NextDigit

    ;; Moves the product to the left until its first digit isn't 0.
    ;; Also: FMUX2 (IMSB4K)
    NormalizeProduct:
    lxi h,Accumulator + Number::FRACTION
    mov a,m
    ani LEFT_DIGIT
    jnz RoundProduct
    mvi b,5
    mov d,h
    mov e,l

    ;; Moves a pair.
    ;; Also: FMUX4 (IMSB4K)
    MoveNextPair:
    mov a,m
    rst SHIFT_LEFT
    mov c,a
    inx h
    mov a,m
    call ShiftRight
    ora c
    stax d
    inx d
    dcr b
    jnz MoveNextPair
    mov a,m
    rst SHIFT_LEFT
    stax d
    lda Accumulator
    mov c,a
    ani NEGATIVE
    mov b,a
    mov a,c
    call GetExponent
    dcr a
    ani EXPONENT_MASK
    ora b
    sta Accumulator
    jmp NormalizeProduct

    ;; Rounds by the seventh digit.
    ;; Also: FMUX3 (IMSB4K)
    RoundProduct:
    lda Operand
    adi $50
    daa
    jnc Normalize
    ; Falls into RoundUp.
.endproc

;; Adds 1 to <Accumulator>'s last digit.
;; Also: FROUN (IMSB4K)
.proc RoundUp
    lxi h,Accumulator + NUMBER_SIZE - 1
    mvi b,DIGITS / 2
    stc

    ;; Adds the carry to a pair.
    ;; Also: FMUX5 (IMSB4K)
    NextPair:
    mov a,m
    aci 0
    daa
    mov m,a
    dcx h
    dcr b
    jnz NextPair
    jc Carry
    jmp Normalize
.endproc

;; Divides <Accumulator> by a number.
;; In: HL = the number
;; Also: FDIV (IMSB4K)
.proc Divide
    call Test
    rz
    inx h
    mov a,m
    dcx h
    ora a
    jz Errors::Overflow
    mov a,m
    call GetExponent
    mov b,a
    lxi d,Accumulator
    ldax d
    call GetExponent
    sub b
    call CheckExponent
    ani EXPONENT_MASK
    mov b,a
    ldax d
    xra m
    ani NEGATIVE
    ora b
    stax d

    ; Puts the dividend and the divisor in Operand, each after a 0, and clears the quotient.
    push h
    inx d
    lxi h,Operand
    mvi m,0
    inx h
    mvi b,DIGITS / 2

    ;; Moves a pair, and clears its place.
    ;; Also: FDIV3 (IMSB4K)
    NextPair:
    ldax d
    mov m,a
    xra a
    stax d
    inx h
    inx d
    dcr b
    jnz NextPair
    sta IsRounding
    mov m,a
    pop d
    mvi b,DIGITS / 2
    inx d
    inx h
    call CopyToHL
    mvi c,DIGITS

    ;; Works out the next digit, in B.
    ;; Also: FDIV5 (IMSB4K)
    NextDigit:
    mvi b,<-1

    ;; Subtracts the divisor until that borrows.
    ;; Also: FDIV7 (IMSB4K)
    SubtractOnce:
    lxi d,Operand + 3
    lxi h,Operand + 7
    push b
    mvi b,4
    call SubtractPairs
    pop b
    inr b
    jnc SubtractOnce
    lda IsRounding
    ora a
    jnz Round
    push b
    mvi c,DIGITS / 2
    lxi h,Accumulator + NUMBER_SIZE - 1

    ;; Moves the quotient a place to the left, a pair at a time, and puts the digit after it.
    ;; Also: FDIX1 (IMSB4K)
    MoveNextPair:
    mov a,m
    mov d,a
    rst SHIFT_LEFT
    ora b
    mov m,a
    mov a,d
    call ShiftRight
    mov b,a
    dcx h
    dcr c
    jnz MoveNextPair

    ; Adds the divisor back, and moves what is left of the dividend a place to the left.
    pop b
    lxi d,Operand + 3
    lxi h,Operand + 7
    mvi b,4
    call AddPairs
    mvi b,4
    lxi h,Operand + 3
    mvi d,0
    call ShiftDigitsLeft
    dcr c
    jnz NextDigit

    ; Takes another digit if the first is 0.
    lda Accumulator + Number::FRACTION
    ani LEFT_DIGIT
    jnz RoundQuotient
    lda Accumulator
    mov b,a
    ani NEGATIVE
    mov c,a
    mov a,b
    call GetExponent
    dcr a
    ani EXPONENT_MASK
    ora c
    sta Accumulator
    mvi c,1
    jmp NextDigit

    ;; Works out the seventh digit.
    ;; Also: FDIX2 (IMSB4K)
    RoundQuotient:
    mvi a,1
    sta IsRounding
    jmp NextDigit

    ;; Rounds by it.
    ;; Also: FDIV1 (IMSB4K)
    Round:
    mov a,b
    cpi 5
    jc Normalize
    jmp RoundUp
.endproc

;; Returns if an exponent is from -63 to 63, or shows the OV error.
;; In: A = the exponent, negative = its sign
;; Keeps: A, B, C, D, E, H, L
;; Also: FOVUN (IMSB4K)
.proc CheckExponent
    jp Positive
    cpi <-63
    rnc
    jmp Errors::Overflow

    ;; Checks one that isn't negative.
    ;; Also: FOVUX (IMSB4K)
    Positive:
    cpi 64
    rc
    jmp Errors::Overflow
.endproc

;; Tests <Accumulator>.
;; Out: zero = set for 0, negative = set below 0, A = the sign and the exponent unless it is 0
;; Keeps: B, C, D, E, H, L
;; Also: FTEST (IMSB4K)
.proc Test
    lda Accumulator + Number::FRACTION
    ora a
    rz
    lda Accumulator
    ori EXPONENT_MASK
    lda Accumulator
    ret
.endproc

;; Takes the exponent out of a number's first byte.
;; In: A = the byte
;; Out: A = the exponent, from -64 to 63
;; Keeps: B, C, D, E, H, L
;; Also: FEXP (IMSB4K)
.proc GetExponent
    ral
    ora a
    jp Positive
    stc

    ;; Puts the exponent's sign in bit 7.
    ;; Also: FEXP1 (IMSB4K)
    Positive:
    rar
    ret
.endproc

;; Subtracts pairs of decimal digits, from the last. It corrects each pair itself, by the 8080's half-carry flag, which
;; is set when the right digit does not borrow. DAA only corrects sums.
;; In: DE = the last pair to subtract from, HL = the last pair to subtract, B = the pairs
;; Out: carry = set for a borrow, DE = the address before the first, HL likewise, B = 0
;; Keeps: C
;; Also: FSUBT (IMSB4K)
.proc SubtractPairs
    xra a

    ;; Subtracts a pair.
    ;; Also: FSUX1 (IMSB4K)
    NextPair:
    push b
    ldax d
    sbb m
    push psw
    pop b
    mov a,c
    ani HALF_CARRY
    jnz RightIsDone
    mov a,b
    sui $06
    mov b,a

    ;; Corrects the left digit.
    ;; Also: FSUX2 (IMSB4K)
    RightIsDone:
    mov a,c
    rar
    jnc LeftIsDone
    mov a,b
    sui $60
    mov b,a

    ;; Stores the pair, with the subtraction's own carry for the next.
    ;; Also: FSUX3 (IMSB4K)
    LeftIsDone:
    push b
    pop psw
    stax d
    pop b
    dcx d
    dcx h
    dcr b
    jnz NextPair
    ret

    ;; The half-carry in the flags, as PUSH PSW stores them.
    HALF_CARRY = $10
.endproc

;; Adds pairs of decimal digits, from the last.
;; In: DE = the last pair to add to, HL = the last pair to add, B = the pairs
;; Out: carry = the carry from the first, DE = the address before the first, HL likewise, B = 0
;; Keeps: C
;; Also: FADDT (IMSB4K)
.proc AddPairs
    xra a

    ;; Adds a pair.
    ;; Also: FADXT (IMSB4K)
    NextPair:
    ldax d
    adc m
    daa
    stax d
    dcx d
    dcx h
    dcr b
    jnz NextPair
    ret
.endproc

;; Moves digits a place to the right, from the first pair.
;; In: HL = the first pair, B = the pairs, D = the digit to come in, in bits 4 to 7
;; Out: D = the digit that went out, in bits 4 to 7, HL = the address after the last pair, B = 0
;; Keeps: C
;; Also: FSHFT (IMSB4K)
.proc ShiftDigitsRight
    mov a,m
    mov e,a
    call ShiftRight
    ora d
    mov m,a
    mov a,e
    rst SHIFT_LEFT
    mov d,a
    inx h
    dcr b
    jnz ShiftDigitsRight
    ret
.endproc

;; Moves digits a place to the left, from the last pair. The source's comment says right.
;; In: HL = the last pair, B = the pairs, D = the digit to come in
;; Out: D = the digit that went out, HL = the address before the first pair, B = 0
;; Keeps: C
;; Also: FSHFX (IMSB4K)
.proc ShiftDigitsLeft
    mov a,m
    call ShiftRight
    mov e,a
    mov a,m
    rst SHIFT_LEFT
    ora d
    mov m,a
    mov d,e
    dcx h
    dcr b
    jnz ShiftDigitsLeft
    ret
.endproc

.endscope
