; retrocore: style=strict
;; 4K BASIC's conversion of numbers from text and to text, for Basic4K.asm.

;; Numbers as text.
.scope Conversion

;; Reads a number: digits with a point, and an E with an exponent if there is one, as 12, -.5 or 1.5E-3. It keeps six
;; digits. Spaces end it, and a text without digits is 0. An exponent of more than two digits isn't checked.
;; In: HL = the text
;; Out: Accumulator = the number, HL = the character that ended it
;; Also: FIN (IMSB4K)
.proc Read
    xchg
    lxi h,Accumulator
    mvi b,NUMBER_SIZE
    call Clear
    rst ADD_NEXT
    .byte <-NUMBER_SIZE
    mov c,b
    ldax d
    cpi '+'
    jz SkipCharacter
    cpi '-'
    jnz CheckZero
    mvi m,NEGATIVE

    ;; Goes past a sign or a leading 0.
    ;; Also: FIN2 (IMSB4K)
    SkipCharacter:
    inx d
    ldax d

    ;; Looks for a leading 0.
    ;; Also: FIN3 (IMSB4K)
    CheckZero:
    cpi '0'
    jz SkipCharacter

    ;; Takes a digit before the point. B counts them, and C those kept.
    ;; Also: FIN4 (IMSB4K)
    BeforePoint:
    cpi '9' + 1
    jnc CheckExponent
    cpi '0'
    jc CheckPoint
    inr b
    call StoreDigit
    inx d
    ldax d
    jmp BeforePoint

    ;; Looks for the point.
    ;; Also: FIN5 (IMSB4K)
    CheckPoint:
    cpi '.'
    jnz StoreExponent
    mov a,c
    ora a
    jnz AfterPoint

    ;; Counts each 0 after the point, before any other digit, in the exponent.
    ;; Also: FIN6 (IMSB4K)
    NextZero:
    inx d
    ldax d
    cpi '0'
    jnz CheckDigit
    dcr b
    jmp NextZero

    ;; Takes the next character after the point.
    ;; Also: FIN7 (IMSB4K)
    AfterPoint:
    inx d
    ldax d

    ;; Stores a digit after the point.
    ;; Also: FIN8 (IMSB4K)
    CheckDigit:
    cpi '0'
    jc StoreExponent
    cpi '9' + 1
    jnc CheckExponent
    call StoreDigit
    jmp AfterPoint

    ;; Stores a digit in <Accumulator>, unless it has all it keeps.
    ;; In: DE = the digit's address, C = the digits kept, HL = <Accumulator>
    ;; Out: C = the digits kept now, HL = <Accumulator>
    ;; Keeps: B, D, E
    ;; Also: FIN9 (IMSB4K)
    StoreDigit:
    mov a,c
    cpi DIGITS
    rz
    inr a
    mov c,a
    inr a
    rar
    ani DIGIT_MASK
    add l
    mov l,a
    mov a,c
    rar
    ldax d
    jc LeftDigit
    ani DIGIT_MASK
    ora m
    jmp StorePair

    ;; Puts the first of a pair on the left.
    ;; Also: FIN12 (IMSB4K)
    LeftDigit:
    rst SHIFT_LEFT

    ;; Stores the pair.
    ;; Also: FIN13 (IMSB4K)
    StorePair:
    mov m,a
    lxi h,Accumulator
    ret

    ;; Looks for an E.
    ;; Also: FIN14 (IMSB4K)
    CheckExponent:
    cpi 'E'
    jnz StoreExponent
    inx d
    ldax d
    mvi c,0
    cpi '+'
    jz PositiveExponent
    cpi '-'
    jnz NoSign
    call ReadExponent
    mov a,c
    cma
    inr a
    jmp AddExponent

    ;; Reads the exponent's digits after DE into C.
    ;; Also: FIN15 (IMSB4K)
    ReadExponent:
    inx d
    ldax d
    cpi '0'
    rc
    cpi '9' + 1
    rnc
    mov a,c
    add a
    mov c,a
    add a
    add a
    add c
    mov c,a
    ldax d
    ani DIGIT_MASK
    add c
    mov c,a
    jmp ReadExponent

    ;; Goes back for the digit that is where a sign would be.
    ;; Also: FIN16 (IMSB4K)
    NoSign:
    dcx d

    ;; Reads an exponent that isn't negative.
    ;; Also: FIN17 (IMSB4K)
    PositiveExponent:
    call ReadExponent
    mov a,c

    ;; Adds it to the digits before the point.
    ;; Also: FIN18 (IMSB4K)
    AddExponent:
    add b
    mov b,a
    ldax d

    ;; Stores the exponent, unless the number is 0.
    ;; Also: FIN19 (IMSB4K)
    StoreExponent:
    inx h
    mov a,m
    ora a
    jz Done
    dcx h
    dcr b
    mov a,b
    ani EXPONENT_MASK
    ora m
    mov m,a
    xra a

    ;; Returns the text's address in HL.
    ;; Also: FIN20 (IMSB4K)
    Done:
    xchg
    ret
.endproc

;; Writes <Accumulator> as text: a space or a minus sign, and then the digits with a point. A number of 1000000 or more,
;; or below .01, has one digit before the point and an exponent, as 1.50000E+06. Any other loses the zeros after its
;; last digit and after the point.
;;
;; A number of the form .01 has room for five digits only: the sixth is lost.
;; In: HL = where to write
;; Out: HL = the last character, except that zeros and the exponent's place become spaces after it
;; Also: FOUT (IMSB4K)
.proc Write
    lxi d,Accumulator
    ldax d
    mov c,a
    ral
    mvi m,' '
    jnc FirstDigit
    mvi m,'-'

    ;; Writes the first digit and the point.
    ;; Also: FOUT1 (IMSB4K)
    FirstDigit:
    inx d
    inx h
    ldax d
    call ShiftRight
    ori '0'
    mov m,a
    inx h
    mvi m,'.'
    mvi b,DIGITS / 2
    jmp RightDigit

    ;; Writes the left one of the next pair.
    ;; Also: FOUT2 (IMSB4K)
    NextPair:
    inx h
    inx d
    ldax d
    call ShiftRight
    ori '0'
    mov m,a

    ;; Writes the right one.
    ;; Also: FOUT3 (IMSB4K)
    RightDigit:
    inx h
    ldax d
    ani DIGIT_MASK
    ori '0'
    mov m,a
    dcr b
    jnz NextPair

    ; The exponent.
    inx h
    mvi m,'E'
    inx h
    mov a,c
    ani EXPONENT_MASK - EXPONENT_NEGATIVE
    mov b,a
    mov a,c
    ral
    ral
    mvi m,'+'
    jnc WriteExponent
    mvi m,'-'
    mov a,c
    ori NEGATIVE | EXPONENT_NEGATIVE
    cma
    inr a
    mov b,a

    ;; Writes its two digits.
    ;; Also: FOUT4 (IMSB4K)
    WriteExponent:
    inx h
    mov a,b
    mvi b,'0' - 1

    ;; Counts its tens.
    ;; Also: FOUT5 (IMSB4K)
    NextTen:
    sui 10
    inr b
    jnc NextTen
    mov m,b
    inx h
    adi '0' + 10
    mov m,a

    ; Leaves it unless it is from -2 to 5.
    mov a,c
    ral
    ora a
    jp PositiveExponent
    stc
    rar
    cpi <-2
    rc
    jmp ClearExponent

    ;; Tests an exponent that isn't negative.
    ;; Also: FOUT6 (IMSB4K)
    PositiveExponent:
    rar
    cpi DIGITS
    rnc

    ;; Puts spaces over the exponent.
    ;; Also: FOUT7 (IMSB4K)
    ClearExponent:
    mov c,a
    mvi b,EXPONENT_SIZE

    ;; Puts the next.
    ;; Also: FOUT8 (IMSB4K)
    NextSpace:
    mvi m,' '
    dcx h
    dcr b
    jnz NextSpace

    ; Points HL to the point, and DE to the last digit.
    xchg
    mov a,e
    sui DIGITS - 1
    mov l,a
    mov a,d
    sbi 0
    mov h,a
    mov a,c
    ora a
    jz AtEnd
    jm NegativeExponent

    ;; Moves the point a digit to the right.
    ;; Also: FOUT9 (IMSB4K)
    MovePoint:
    mov b,m
    inx h
    mov a,m
    mov m,b
    dcx h
    mov m,a
    inx h
    dcr c
    jnz MovePoint

    ;; Goes to the last digit.
    ;; Also: FOX1 (IMSB4K)
    AtEnd:
    xchg

    ;; Puts spaces over the zeros at the end.
    ;; Also: FOX3 (IMSB4K)
    ClearZeros:
    mov a,m
    cpi '0'
    jnz CheckPoint
    mvi m,' '
    dcx h
    jmp ClearZeros

    ;; Puts one over the point if nothing is after it.
    ;; Also: FOX4 (IMSB4K)
    CheckPoint:
    cpi '.'
    rnz
    mvi m,' '
    dcx h
    ret

    ;; Writes a number below 1.
    ;; Also: FOX2 (IMSB4K)
    NegativeExponent:
    cpi <-1
    jnz Hundredths
    dcx h
    mov a,m
    mvi m,'.'
    inx h
    mov m,a
    jmp AtEnd

    ;; Writes one below .1: moves the digits over the last, for a 0.
    ;; Also: FOX5 (IMSB4K)
    Hundredths:
    dcx h
    mov a,m
    mvi m,'0'
    inx h
    mov m,a
    mov h,d
    mov l,e
    mvi b,DIGITS

    ;; Moves the next.
    ;; Also: FOX6 (IMSB4K)
    MoveNextDigit:
    dcx h
    mov a,m
    inx h
    mov m,a
    dcx h
    dcr b
    jnz MoveNextDigit
    mvi m,'.'
    jmp AtEnd

    ;; The characters of an exponent, as E+06.
    EXPONENT_SIZE = 4
.endproc

.endscope
