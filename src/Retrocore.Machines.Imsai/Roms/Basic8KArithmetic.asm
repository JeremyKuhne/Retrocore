; retrocore: style=strict
;; 8K BASIC's arithmetic, for Basic8K.asm.

;; The four operations. Each has one number in <Accumulator> and the other one's address in HL, and leaves the result in
;; <Accumulator>. The negative flag is then its sign, but not where <Add> gives the other number.
.scope Arithmetic

;; Adds a number.
;; Also: FADD (IMSB8K)
.proc Add
    inx h
    mov a,m
    ora a
    jz TestSign
    dcx h
    call TestSign
    jz Restarts::Load
    call ExpandExponent
    mov b,a

    ; The fraction of the number with the lower exponent is shifted right by the difference.
    mov a,m
    call ExpandExponent
    mov c,a
    sub b
    jz Align
    jp CheckDifference
    cma
    inr a

    ;; If they differ by 24 bits or more, the result is the larger one.
    ;; Also: FADD3 (IMSB8K)
    CheckDifference:
    cpi FRACTION_BITS
    jc Align
    mov a,b
    sub c
    jp TestSign
    jmp Restarts::Load

    ;; Copies the other number to <Operand>, and finds which one to shift.
    ;; Also: FADD4 (IMSB8K)
    Align:
    push psw
    push b
    lxi d,Operand
    call CopyNumberFromHL
    pop b
    pop psw
    jz CompareSigns
    lxi h,Operand + 1
    push psw
    mov a,b
    sub c
    jp Shift
    lxi h,Accumulator
    mov a,c
    ani $7F
    mov c,a
    mov a,m
    ani $80
    ora c
    mov m,a
    inx h

    ;; Shifts it.
    ;; Also: FADD6 (IMSB8K)
    Shift:
    pop psw
    mov c,a

    ;; Shifts it a bit.
    ;; Also: FADD7 (IMSB8K)
    ShiftBit:
    mvi b,FRACTION_SIZE
    xra a
    push h
    call ShiftRight
    pop h
    dcr c
    jnz ShiftBit

    ;; Adds the fractions if the signs are the same. If that carries, the result is shifted back.
    ;; Also: FADD9 (IMSB8K)
    CompareSigns:
    lxi h,Operand
    lda Accumulator
    xra m
    lxi d,Accumulator + NUMBER_SIZE - 1
    lxi h,Operand + 3
    jm SubtractFractions
    call AddThreeBytes
    jnc TestSign
    xchg
    call SplitExponent
    inr a
    call JoinExponent
    inx h
    stc
    mvi b,FRACTION_SIZE
    call ShiftRight
    jmp TestSign

    ;; Subtracts them if they are not. If that borrows, the result is negated, and has the other sign.
    ;; Also: FADDA (IMSB8K)
    SubtractFractions:
    mvi b,FRACTION_SIZE
    call SubtractBytes
    jnc Normalize
    lxi h,Accumulator + NUMBER_SIZE - 1
    mvi b,FRACTION_SIZE
    stc

    ;; Negates a byte.
    ;; Also: FNEG1 (IMSB8K)
    NegateByte:
    mov a,m
    cma
    jnc StoreByte
    adi 1

    ;; Stores it.
    ;; Also: FNEG2 (IMSB8K)
    StoreByte:
    mov m,a
    dcx h
    dcr b
    jnz NegateByte
    call Normalize
    jmp Functions::Negate
.endproc

;; Shifts <Accumulator>'s fraction left until its first bit is set, and takes the exponent down for each. A fraction of
;; 0 gives 0.
;; Keeps: C
;; Also: FNORM (IMSB8K)
.proc Normalize
    lxi h,Accumulator + NUMBER_SIZE - 1
    mov a,m
    dcx h
    ora m
    dcx h
    ora m
    dcx h
    mov b,m
    mov m,a
    rz
    mov m,b
    push b
    call SplitExponent
    mov m,a

    ;; Looks for the bit.
    ;; Also: FNRM1 (IMSB8K)
    CheckBit:
    inx h
    mov a,m
    ora a
    jm End
    inx h
    inx h
    mvi b,FRACTION_SIZE

    ;; Shifts a byte.
    ;; Also: FNRM2 (IMSB8K)
    ShiftByte:
    mov a,m
    ral
    mov m,a
    dcx h
    dcr b
    jnz ShiftByte
    dcr m
    jmp CheckBit

    ;; Puts the sign back.
    ;; Also: FNRM3 (IMSB8K)
    End:
    dcx h
    mov a,m
    call JoinExponent
    pop b
    ret
.endproc

;; Subtracts a number.
;; Also: FSUB (IMSB8K)
.proc Subtract
    call Functions::Negate
    call Add
    call Functions::Negate
    jmp TestSign
.endproc

;; Multiplies by a number, a bit at a time, into six bytes, of which the first three count.
;; Also: FMUL (IMSB8K)
.proc Multiply
    call TestSign
    rz
    inx h
    mov a,m
    dcx h
    ora a
    jz Restarts::Load
    push h
    call CombineSigns
    add b
    call JoinExponent
    pop h
    lxi d,Operand + 9
    mvi b,FRACTION_SIZE
    inx h
    call CopyFromHL
    lxi h,Operand
    mvi b,2 * FRACTION_SIZE
    call Clear
    lxi d,Accumulator + Number::FRACTION
    mvi b,FRACTION_SIZE

    ;; Moves <Accumulator>'s fraction to <Operand>, and clears it for the result.
    ;; Also: FMUL5 (IMSB8K)
    MoveByte:
    ldax d
    mov m,a
    xra a
    stax d
    inx d
    inx h
    dcr b
    jnz MoveByte
    mvi c,FRACTION_BITS

    ;; Takes the next bit of the other number, from the lowest up.
    ;; Also: FMUL6 (IMSB8K)
    NextBit:
    mvi b,FRACTION_SIZE
    lxi h,Operand + 9
    xra a

    ;; Shifts a byte of it.
    ;; Also: FMUL7 (IMSB8K)
    ShiftBit:
    mov a,m
    rar
    mov m,a
    inx h
    dcr b
    jnz ShiftBit
    jnc DoubleOperand
    lxi d,Operand + 2
    lxi h,Operand + 8
    mvi b,2 * FRACTION_SIZE
    call AddBytes

    ;; Shifts what is added a bit to the left.
    ;; Also: FMUL8 (IMSB8K)
    DoubleOperand:
    mvi b,2 * FRACTION_SIZE
    lxi h,Operand + 8
    xra a

    ;; Shifts a byte.
    ;; Also: FMUL9 (IMSB8K)
    ShiftByte:
    mov a,m
    ral
    mov m,a
    dcx h
    dcr b
    jnz ShiftByte
    dcr c
    jnz NextBit
    jmp Normalize
.endproc

;; Puts the sign of the result into <Accumulator>, and gets both exponents.
;; In: HL = the other number
;; Out: A = the exponent of <Accumulator>, B = the other one, C = the sign, HL = <Accumulator>
;; Also: MDSGN (IMSB8K)
.proc CombineSigns
    call SplitExponent
    mov b,a
    lxi h,Accumulator
    mov a,c
    add m
    mov m,a
    ; Falls into SplitExponent.
.endproc

;; Gets a number's sign and its exponent.
;; In: HL = the number
;; Out: A = the exponent, C = <NEGATIVE> or 0
;; Keeps: B, D, E, H, L
;; Also: SVSGN (IMSB8K)
.proc SplitExponent
    mov a,m
    ani NEGATIVE
    mov c,a
    mov a,m
    jmp ExpandExponent
.endproc

;; Stores a number's sign and its exponent, once the exponent is checked.
;; In: HL = the number, A = the exponent, C = the sign
;; Out: A = the first byte of <Accumulator>, with the flags of <TestSign>
;; Also: RSSGN (IMSB8K)
.proc JoinExponent
    call CheckExponent
    ani EXPONENT_MASK
    ora c
    mov m,a
    jmp TestSign
.endproc

;; Divides by a number, a bit at a time. By 0 it is an OF error, but 0 by 0 is 0.
;; Also: FDIV (IMSB8K)
.proc Divide
    call TestSign
    rz
    inx h
    mov a,m
    dcx h
    ora a
    jz OutOfRange
    push h
    call CombineSigns
    sub b
    inr a
    call JoinExponent
    lxi d,Accumulator + Number::FRACTION
    lxi h,Operand
    mvi m,0
    inx h
    mvi b,FRACTION_SIZE

    ;; Moves <Accumulator>'s fraction to <Operand>, clears it for the result, and puts the other one after it. Both have
    ;; a byte of 0 in front.
    ;; Also: FDIV3 (IMSB8K)
    MoveByte:
    ldax d
    mov m,a
    xra a
    stax d
    inx h
    inx d
    dcr b
    jnz MoveByte
    pop d
    mvi b,FRACTION_SIZE
    inx d
    mvi m,0
    inx h
    call CopyToHL
    mvi c,FRACTION_BITS

    ;; Subtracts, and adds again if it was too much.
    ;; Also: FDIV5 (IMSB8K)
    NextBit:
    lxi d,Operand + 3
    lxi h,Operand + 7
    mvi b,4
    call SubtractBytes
    jnc ShiftResult
    lxi d,Operand + 3
    lxi h,Operand + 7
    mvi b,4
    call AddBytes
    stc

    ;; Shifts the bit into the result: 1 if it went.
    ;; Also: FDIV6 (IMSB8K)
    ShiftResult:
    cmc
    mvi b,FRACTION_SIZE
    lxi h,Accumulator + NUMBER_SIZE - 1

    ;; Shifts a byte of it.
    ;; Also: FDIV7 (IMSB8K)
    ShiftByte:
    mov a,m
    ral
    mov m,a
    dcx h
    dcr b
    jnz ShiftByte
    xra a
    mvi b,4
    lxi h,Operand + 3

    ;; Shifts what is left.
    ;; Also: FDIV8 (IMSB8K)
    ShiftRest:
    mov a,m
    ral
    mov m,a
    dcx h
    dcr b
    jnz ShiftRest
    dcr c
    jnz NextBit
    jmp Normalize
.endproc

.endscope
