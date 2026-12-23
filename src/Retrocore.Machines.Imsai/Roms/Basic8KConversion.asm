; retrocore: style=strict
;; 8K BASIC's conversion of numbers from text and to text, for Basic8K.asm.

;; Numbers as text.
.scope Conversion

;; Reads a number: digits with a point, and an E with an exponent if there is one, as 12, -.5 or 1.5E-3. Spaces end it,
;; and a text without digits is 0. Only the exponent's low byte is used.
;; In: HL = the text
;; Out: Accumulator = the number, HL = the character that ended it
;; Also: FIN (IMSB8K)
.proc Read
    xchg
    mvi c,0
    call ReadSigned
    mvi b,0
    cpi '.'
    jnz CheckExponent
    call ReadDigits

    ;; Puts the sign and the bits' count into the number, and looks for an E.
    ;; Also: FIN2 (IMSB8K)
    CheckExponent:
    pop psw
    ori FRACTION_BITS
    sta Accumulator
    mov a,b
    add c
    push psw
    push d
    call Arithmetic::Normalize
    ldax d
    cpi 'E'
    jnz HavePower
    lxi h,Operand
    rst STORE
    pop d
    inx d
    call ReadSigned
    lda Accumulator + NUMBER_SIZE - 1
    pop b
    inr b
    jp AddExponent
    cma
    inr a

    ;; Adds the exponent to the power of 10 that the point gives.
    ;; Also: FIN3 (IMSB8K)
    AddExponent:
    pop b
    add b
    push psw
    lxi h,Operand
    push d
    rst LOAD

    ;; Takes back the address and the power.
    ;; Also: FIN4 (IMSB8K)
    HavePower:
    pop h
    pop psw

    ;; Multiplies or divides by 10 until the power is 0.
    ;; Also: FIN5 (IMSB8K)
    Scale:
    rz
    push h
    lxi h,Constants::Ten
    jm DivideByTen
    dcr a
    push psw
    call Arithmetic::Multiply

    ;; Goes on.
    ;; Also: FIN6 (IMSB8K)
    NextPower:
    pop psw
    pop h
    jmp Scale

    ;; Divides by 10.
    ;; Also: FIN7 (IMSB8K)
    DivideByTen:
    inr a
    push psw
    call Arithmetic::Divide
    jmp NextPower
.endproc

;; Reads a whole number with a sign or without. It is negative if the word that this leaves on the stack has <NEGATIVE>
;; in its high byte.
;; In: DE = the text, C = the digits left out so far
;; Out: A = the character that ended it, DE = its address, B = how many digits were read, negative, C = the digits left
;; out
;; Also: FIN8 (IMSB8K)
.proc ReadSigned
    lxi h,Accumulator
    mvi b,NUMBER_SIZE
    call Clear
    lxi h,NEGATIVE << 8
    ldax d
    cpi '-'
    jz KeepSign
    mov h,l
    cpi '+'
    jz KeepSign
    dcx d

    ;; Leaves the sign on the stack, below the return address.
    ;; Also: FIN8A (IMSB8K)
    KeepSign:
    xthl
    push h
    ; Falls into ReadDigits.
.endproc

;; Reads digits. One that doesn't fit in 24 bits any more is left out and counted, but only the multiplication by 10 is
;; checked: from 16777216 to 16777219 the last digit's carry is lost, so 16777217 is 1. The rest is as for
;; <ReadSigned>.
;; In: DE = the character before them, B, C = the counts of <ReadSigned>
;; Also: FIN9 (IMSB8K)
.proc ReadDigits
    inx d
    ldax d
    cpi '0'
    rc
    cpi '9' + 1
    rnc
    dcr b
    push d
    push b
    call MultiplyByTen
    ora a
    jz AddDigit

    ; This digit doesn't fit.
    lxi h,Operand + 4
    rst LOAD
    pop b
    inr c
    pop d
    jmp ReadDigits

    ;; Adds the digit.
    ;; Also: FINB (IMSB8K)
    AddDigit:
    pop b
    pop d
    ldax d
    ani DIGIT_MASK
    lxi h,Accumulator + NUMBER_SIZE - 1
    add m
    mov m,a
    dcx h
    mov a,m
    aci 0
    mov m,a
    dcx h
    mov a,m
    aci 0
    mov m,a
    jmp ReadDigits
.endproc

;; Multiplies the 24 bits of <Accumulator>, as a whole number, by 10.
;; Out: A = what goes over into its first byte, B = 0
;; Also: FMTEN (IMSB8K)
.proc MultiplyByTen
    lxi h,Operand + 4
    rst STORE
    call Double
    call Double
    lxi h,Operand + 7
    call AddWhole
    ; Falls into Double.
.endproc

;; Doubles the 24 bits, and the byte before them.
;; Also: FIND (IMSB8K)
.proc Double
    lxi h,Accumulator + NUMBER_SIZE - 1
    ; Falls into AddWhole.
.endproc

;; Adds a number of four bytes.
;; In: HL = its last byte
;; Also: FIND0 (IMSB8K)
.proc AddWhole
    lxi d,Accumulator + NUMBER_SIZE - 1
    mvi b,NUMBER_SIZE
    jmp AddBytes
.endproc

;; Writes a number: a space or a minus sign, six digits at most, and a space. A number from 1,000,000 up, or below 0.01,
;; gets one digit before the point, five after it, and an exponent, as 1.50000E+06.
;;
;; The number is first multiplied or divided by 10 until it is from 1 up to 10, and then its digits are taken one by
;; one. Its last three bits are set first, against digits such as .999999. They aren't rounded.
;; In: HL = where to write
;; Out: HL = the space after it
;; Also: FOUT (IMSB8K)
.proc Write
    lxi d,Accumulator + NUMBER_SIZE - 1
    ldax d
    ori 7
    stax d
    call TestSign
    mvi m,' '
    jp WriteZero
    mvi m,'-'

    ;; Writes 0.
    ;; Also: FOUT0 (IMSB8K)
    WriteZero:
    inx h
    jnz GetSign
    mvi m,'0'
    inx h
    mvi m,' '
    ret

    ;; Keeps the exponent's sign in the decimal exponent, whose other bits count the steps: a number below 1 is
    ;; multiplied.
    ;; Also: FOUT2 (IMSB8K)
    GetSign:
    lda Accumulator
    call ExpandExponent
    jnz KeepSign
    mvi a,NEGATIVE

    ;; Keeps it.
    ;; Also: FOUTV (IMSB8K)
    KeepSign:
    ani NEGATIVE
    sta KeptExponent
    push h

    ;; Checks whether the number is 1 or more.
    ;; Also: FOUT3 (IMSB8K)
    CheckRange:
    lda Accumulator
    call ExpandExponent
    cpi 1
    jp CheckHighEnd

    ;; Multiplies or divides by 10, and counts it.
    ;; Also: FOUT4 (IMSB8K)
    Step:
    lxi h,KeptExponent
    inr m
    lxi h,Constants::Ten
    jp DivideByTen
    call Arithmetic::Multiply
    jmp CheckRange

    ;; Divides.
    ;; Also: FOUT5 (IMSB8K)
    DivideByTen:
    call Arithmetic::Divide
    jmp CheckRange

    ;; Checks whether it is below 10: its exponent must be below 5, and then the whole part is shifted out of it.
    ;; Also: FOUT6 (IMSB8K)
    CheckHighEnd:
    cpi 5
    jp Step
    lxi h,Operand
    rst STORE
    lda Accumulator
    call ExpandExponent
    mvi c,6
    call ShiftWhole
    cpi 10
    jm FirstDigit
    lxi h,Operand
    rst LOAD
    jmp Step

    ;; Writes the digit before the point.
    ;; Also: FOUTU (IMSB8K)
    FirstDigit:
    call WriteDigit

    ;; Writes another.
    ;; Also: FOUT7 (IMSB8K)
    NextDigit:
    xra a
    sta Accumulator
    call MultiplyByTen
    call WriteDigit
    jnz NextDigit
    jmp WriteExponent
.endproc

;; Writes a digit, and the point after the first one.
;; In: A = the digit, C = how many are left, the stack = where to write
;; Out: C = one less, zero = set if that is 0
;; Also: FOUT9 (IMSB8K)
.proc WriteDigit
    ori $30
    pop h
    xthl
    mov m,a
    inx h
    mov a,c
    cpi 6
    jnz End
    mvi m,'.'
    inx h

    ;; Counts it.
    ;; Also: FOUTA (IMSB8K)
    End:
    xthl
    dcr c
    pchl
.endproc

;; Shifts the bits before the point into <Accumulator>'s first byte.
;; In: A = how many
;; Out: A = what they are
;; Also: FOUTB (IMSB8K)
.proc ShiftWhole
    mov e,a
    xra a
    sta Accumulator

    ;; Shifts by a bit.
    ;; Also: FOUTC (IMSB8K)
    NextBit:
    lxi h,Accumulator + NUMBER_SIZE - 1
    mvi b,NUMBER_SIZE

    ;; Shifts a byte.
    ;; Also: FOUTD (IMSB8K)
    ShiftByte:
    mov a,m
    ral
    mov m,a
    dcx h
    dcr b
    jnz ShiftByte
    dcr e
    jnz NextBit
    ret
.endproc

;; Writes the exponent, and takes it out again if the number can do without. Where to write is on the stack.
;; Also: FOUTH (IMSB8K)
.proc WriteExponent
    pop h
    mvi m,'E'
    inx h
    lda KeptExponent
    mvi m,'+'
    mov d,a
    ora a
    jp WriteTens
    mvi m,'-'
    ani $7F
    cma
    inr a
    mov d,a
    cma
    inr a

    ;; Writes its two digits.
    ;; Also: FOUTI (IMSB8K)
    WriteTens:
    inx h
    push h
    mvi e,$FF

    ;; Counts the tens.
    ;; Also: FOUTJ (IMSB8K)
    CountTens:
    inr e
    sui 10
    jp CountTens
    adi 10
    mov b,a
    mov a,e
    call WriteDigit
    mov a,b
    call WriteDigit
    pop h
    mvi m,' '
    mov a,d
    ora a
    jp CheckLarge
    cpi <-2
    rc
    jmp MovePoint

    ;; Leaves the exponent there from 6 up.
    ;; Also: FOUTK (IMSB8K)
    CheckLarge:
    cpi 6
    rnc

    ;; Writes spaces over it, and finds the point.
    ;; Also: FOUTL (IMSB8K)
    MovePoint:
    mov c,a
    mvi b,5

    ;; Writes one.
    ;; Also: FOUTM (IMSB8K)
    ClearCharacter:
    mvi m,' '
    dcx h
    dcr b
    jnz ClearCharacter
    xchg
    mov a,e
    sui 5
    mov l,a
    mov a,d
    sbi 0
    mov h,a
    mov a,c
    ora a
    jz DropZeros
    jm OnePlace

    ;; Moves the point a digit to the right.
    ;; Also: FOUTN (IMSB8K)
    MoveRight:
    mov b,m
    inx h
    mov a,m
    mov m,b
    dcx h
    mov m,a
    inx h
    dcr c
    jnz MoveRight

    ;; Goes back to the last digit.
    ;; Also: FOUTO (IMSB8K)
    DropZeros:
    xchg

    ;; Writes a space over a 0 at the end.
    ;; Also: FOUTP (IMSB8K)
    DropZero:
    mov a,m
    cpi '0'
    jnz DropPoint
    mvi m,' '
    dcx h
    jmp DropZero

    ;; Writes one over a point at the end.
    ;; Also: FOUTQ (IMSB8K)
    DropPoint:
    cpi '.'
    inx h
    rnz
    dcx h
    mvi m,' '
    ret

    ;; Moves the point before the digit.
    ;; Also: FOUTR (IMSB8K)
    OnePlace:
    cpi $FF
    jnz TwoPlaces
    dcx h
    mov a,m
    mvi m,'.'
    inx h
    mov m,a
    jmp DropZeros

    ;; Moves the digits a place to the right, for a point and a 0 before them.
    ;; Also: FOUTS (IMSB8K)
    TwoPlaces:
    dcx h
    mov a,m
    mvi m,'0'
    inx h
    mov m,a
    mov h,d
    mov l,e
    mvi b,6

    ;; Moves one.
    ;; Also: FOUTT (IMSB8K)
    MoveDigit:
    dcx h
    mov a,m
    inx h
    mov m,a
    dcx h
    dcr b
    jnz MoveDigit
    mvi m,'.'
    jmp DropZeros
.endproc

.endscope
