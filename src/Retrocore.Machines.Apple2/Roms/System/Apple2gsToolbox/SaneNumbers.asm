; retrocore: style=strict
;; SANE's work with one number: copies, the way from each format to an unpacked number and back, and the rounding
;; ($D84E-$DC92).

;; Makes the destination the result.
.proc ResultFromDestination
    lda DestinationKind
    sta ResultKind
    lda DestinationSign
    sta ResultSign
    lda DestinationExponent
    sta ResultExponent
    lda DestinationExponent + 2
    sta ResultExponent + 2
    ldx DestinationLast
    stx ResultLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda DestinationSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Copies the source to the destination.
.proc DestinationFromSource
    lda SourceKind
    sta DestinationKind
    lda SourceSign
    sta DestinationSign
    lda SourceExponent
    sta DestinationExponent
    lda SourceExponent + 2
    sta DestinationExponent + 2
    ldx SourceLast
    stx DestinationLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda SourceSignificand,x
    sta DestinationSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Makes the source the result.
.proc ResultFromSource
    lda SourceKind
    sta ResultKind
    lda SourceSign
    sta ResultSign
    lda SourceExponent
    sta ResultExponent
    lda SourceExponent + 2
    sta ResultExponent + 2
    ldx SourceLast
    stx ResultLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda SourceSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Unpacks the number of the format <Format> whose address is on the stack below the return address.
;; Out: SourceKind = its kind, SourceSign = its sign, SourceSignificand = its significand, with its highest bit set
;;   for a number
.proc UnpackNumber
    plx
    pla
    sta SourceAddress
    pla
    sta SourceAddress + 2
    phx
    stz SourceKind
    stz SourceSign
    stz SourceExponent + 2
    ldx Format
    ldy a:FormatTops,x
    cpx #FORMAT_LONG * 2
    bcc HasExponent
    cpx #(FORMAT_COMP + 1) * 2
    bcs HasExponent
    stz SourceSignificand + 2
    stz SourceSignificand + 4
    stz SourceSignificand + 6
.if ROM_VERSION = 3
    stz SourceSignificand + 8
.endif
    lda [SourceAddress],y
    bpl PositiveInteger
    tyx
    ldy SourceSign
    inc SourceSign
    sec

    ;; Subtracts the next word from 0.
    NegateWord:
    lda SourceKind
    sbc [SourceAddress],y
    sta SourceSignificand,x
    iny
    dex
    iny
    dex
    bpl NegateWord
    tax
    bpl DropZeros
    lda Format
    cmp #FORMAT_COMP * 2
    bne DropZeros

    ; The least comp is a NaN.
    stz SourceLast
    lda #NAN_COMP
    sta SourceSignificand
    lda #KIND_NAN
    sta SourceKind
    rts

    ;; Copies the integer.
    PositiveInteger:
    tyx
    ldy SourceSign

    ;; Copies the next word.
    NextIntegerWord:
    lda [SourceAddress],y
    sta SourceSignificand,x
    iny
    dex
    iny
    dex
    bpl NextIntegerWord

    ;; Moves the integer up while its highest word is 0.
    DropZeros:
    lda SourceSignificand
    bne HaveInteger
    lda SourceSignificand + 2
    sta SourceSignificand
    lda SourceSignificand + 4
    sta SourceSignificand + 2
    lda SourceSignificand + 6
    sta SourceSignificand + 4
    stz SourceSignificand + 6
    dey
    dey
    bne DropZeros
    stz SourceLast
    jmp MakeZero

    ;; The exponent comes from the count of the words.
    HaveInteger:
    tya
    sta SourceLast
    asl a
    asl a
    asl a
    adc #EXTENDED_EXPONENT_BIAS - 1
    sta SourceExponent
    jmp Normalize

    ;; An extended number, a double or a single, or one of the ROM's formats.
    HasExponent:
    lda [SourceAddress],y
    asl a
    rol SourceSign
    lsr a
    sta SourceExponent
    ldx #$FFFE
    stx SourceLast
    dey
    dey

    ;; Copies the next word of the fraction.
    NextFraction:
    inx
    inx
    lda [SourceAddress],y
    beq CopyWord
    stx SourceLast

    ;; Keeps it.
    CopyWord:
    sta SourceSignificand,x
    dey
    dey
    bpl NextFraction
    ldy Format
    beq CheckKind
    cpy #(FORMAT_SINGLE + 1) * 2 + 6
    bcs CheckKind
    ldx a:FormatTops,y
    stx SourceLast
    stz SourceSignificand,x
    ldx a:FractionShifts - 2,y

    ;; Moves the fraction down by a bit out of the word with the exponent.
    NextShift:
    lsr SourceExponent
    ror SourceSignificand
    ror SourceSignificand + 2
    ror SourceSignificand + 4
    ror SourceSignificand + 6
    dex
    bne NextShift
    lda SourceExponent
    sec
    bne PutHighBit
    inc SourceKind
    inc SourceExponent
    clc

    ;; Puts in the highest bit, which these formats leave out. A denormalized number has none.
    PutHighBit:
    ror SourceSignificand
    ror SourceSignificand + 2
    ror SourceSignificand + 4
    ror SourceSignificand + 6
    jsr FindLast
    lda SourceExponent
    cmp a:ExponentTops,y
    bcs InfinityOrNan
    adc a:ExponentChanges - 2,y
    sta SourceExponent

    ;; Finds the kind.
    CheckKind:
    lda SourceExponent
    bne CheckGreatest
    ldx SourceSignificand
    bmi CheckGreatest
    inc SourceKind

    ;; Is it an infinity or a NaN?
    CheckGreatest:
    cmp #EXTENDED_GREATEST_EXPONENT
    beq InfinityOrNan
    ldx SourceLast
    bpl Normalize

    ;; The number is 0.
    MakeZero:
    lda #KIND_ZERO
    sta SourceKind
    dec a
    sta SourceLast
    rts

    ;; An infinity has no fraction.
    InfinityOrNan:
    lda SourceSignificand
    ldx #KIND_INFINITY
    ldy SourceLast
    bmi HaveKind
    bne MakeNan
    cmp #$8000
    beq HaveKind

    ;; Makes the NaN quiet. A signaling one is invalid.
    MakeNan:
    dex
    ora #QUIET_NAN
    cmp SourceSignificand
    beq HaveKind
    dex
    sta SourceSignificand
    lda PendingExceptions
    ora #EXCEPTION_INVALID
    sta PendingExceptions

    ;; Keeps the kind.
    HaveKind:
    stx SourceKind
    jmp FindLast

    ;; Moves the significand up by a bit.
    ShiftUp:
    ldx SourceLast
    clc

    ;; Moves the next word.
    NextUp:
    rol SourceSignificand,x
    dex
    dex
    bpl NextUp
    lda SourceExponent
    bne CountDown
    dec SourceExponent + 2

    ;; Takes one off the exponent.
    CountDown:
    dec SourceExponent

    ;; Does this until the highest bit is set.
    Normalize:
    lda SourceSignificand
    bpl ShiftUp

    ;; Finds the last word that is not 0.
    FindLast:
    ldx SourceLast
    bmi Done

    ;; Is this word 0?
    NextLast:
    lda SourceSignificand,x
    bne Done
    dex
    dex
    stx SourceLast
    bpl NextLast

    ;; Returns.
    Done:
    rts
.endproc

;; Rounds the result, and puts it at <DestinationAddress> in the format <Format>.
.proc PackResult
    ldx Format
    ldy ResultKind
    bmi Special
    jsr RoundResult

    ;; Packs a number, an infinity or a NaN.
    PackNumber:
    ldx Format
    bne CheckInteger
    jmp PutExponent

    ;; Is the format an integer's?
    CheckInteger:
    cpx #FORMAT_LONG * 2
    bcc DoubleOrSingle
    cpx #(FORMAT_COMP + 1) * 2
.if ROM_VERSION = 3
    bcc IntegerFormat
    brl PutExponent

    ;; It is: negates the number when its sign is set.
    IntegerFormat:
.else
    bcs PutExponent
.endif
    ldy a:FormatTops,x
    ldx ResultSign
    beq PutInteger
    tyx
    sec

    ;; Subtracts the next word from 0.
    NegateWord:
    lda Zero
    sbc ResultSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NegateWord
    ldx Zero

    ;; Puts the integer in its place.
    PutInteger:
.if ROM_VERSION = 3
    bne Special
    brl PutWord
.else
    beq PutWord
.endif

    ;; The result is a zero, an infinity or a NaN.
    Special:
    iny
    bne InfinityOrNan
    stz ResultLast
    lda ResultLast
    dec ResultLast
    cpx #FORMAT_LONG * 2
    bcc PutSign
    cpx #(FORMAT_COMP + 1) * 2
    bcc PutTop
    bcs PutSign

    ;; Gives it the greatest exponent.
    InfinityOrNan:
    lda a:GreatestExponents,x
    sta ResultExponent
    cpx #FORMAT_LONG * 2
    bcc PackNumber
    cpx #(FORMAT_COMP + 1) * 2
    bcs PackNumber

    ; An integer format has no infinity and no NaN: it gets the least integer, which is the NaN of a comp.
.if ROM_VERSION = 3
    cpx #FORMAT_COMP * 2
    bne NoValue

    ; A comp has a NaN: this is not invalid for one.
    iny
    bmi HaveNan

    ;; The value does not fit.
    NoValue:
.endif
.if ROM_VERSION != 0

    ; ROM 00 does not signal that this is invalid.
    jsr MakeSpecial::Invalid
.endif
.if ROM_VERSION = 3

    ;; Has the NaN of a comp.
    HaveNan:
.endif
    ldy a:FormatTops,x
    stz ResultLast
    ldx ResultLast
    lda #$8000
    bne PutValue

    ;; Drops the highest bit, and puts the exponent above the fraction.
    DoubleOrSingle:
    ldy a:FractionShifts - 2,x
    ldx ResultLast
    bmi HaveFraction
    clc

    ;; Moves the next word up.
    DropHighBit:
    rol ResultSignificand,x
    dex
    dex
    bpl DropHighBit

    ;; Finds the exponent as the format has it.
    HaveFraction:
    ldx ResultKind
    inx
    bne ChangeExponent
    txa
    beq PutSign

    ;; Subtracts the difference. A denormalized number needs one less.
    ChangeExponent:
    bpl HaveBorrow
    sec

    ;; Has the borrow.
    HaveBorrow:
    ldx Format
    lda ResultExponent
    sbc a:ExponentChanges - 2,x
    sta ResultExponent

    ;; Moves the exponent and the fraction up by a bit.
    NextShift:
    clc
    ldx ResultLast
    bmi IntoExponent

    ;; Moves the next word.
    NextUp:
    rol ResultSignificand,x
    dex
    dex
    bpl NextUp

    ;; Moves the bit into the word with the exponent.
    IntoExponent:
    rol ResultExponent
    dey
    bne NextShift

    ;; Puts the sign above the exponent.
    PutExponent:
    lda ResultExponent
    asl a

    ;; Puts the sign in the highest bit.
    PutSign:
    lsr ResultSign
    ror a

    ;; Puts the highest word in its place.
    PutTop:
    ldx Format
    ldy a:FormatTops,x
    sta [DestinationAddress],y
    ldx #$FFFF
    dey
    bmi Done

    ;; Is there another word?
    NextWord:
    cpx ResultLast
    bpl PutZeros
    inx
    dey

    ;; Puts the word in its place.
    PutWord:
    lda ResultSignificand,x

    ;; Puts A in its place.
    PutValue:
    sta [DestinationAddress],y
    inx
    dey
    bpl NextWord

    ;; Returns.
    Done:
    rts

    ;; The rest is 0.
    PutZeros:
    lda #0

    ;; Puts a zero in its place.
    NextZero:
    dey
    sta [DestinationAddress],y
    dey
    bpl NextZero
    rts
.endproc

;; Rounds the result to its format, or to the rounding precision if that is less, and finds an underflow, an overflow
;; and a rounded result.
.proc RoundResult
    ;; Not 0 for a rest of a half or more.
    HalfBit = $24

    ;; Not 0 for an odd last bit.
    OddBit = $26

    ;; Not 0 for bits below the half.
    LowRest = $28

    ;; The offset of the format's last word.
    NewLast = $2A

    ;; The format that sets the precision, times 2.
    PrecisionFormat = $32

    ldx Format
    lda #ROUNDING_PRECISION
    and Environment
    beq HavePrecision
    lsr a
    lsr a
    lsr a
    lsr a
    lsr a
    cmp Format
    bcc HavePrecision
    tax

    ;; Has the format that sets the precision.
    HavePrecision:
    stx PrecisionFormat
    cpx #FORMAT_LONG_WORK * 2
    beq FindRest
    clc
    lda a:LeastExponents,x
    sbc ResultExponent
    sta PowerExponent
    lda Zero
    sbc ResultExponent + 2
    bmi FindRest
    sta PowerExponent + 2
    inc PowerExponent
    bne MakeDenormalized
    inc PowerExponent + 2

    ;; The exponent is too small: moves the significand down.
    MakeDenormalized:
    lda a:LeastExponents,x
    sta ResultExponent
    stz ResultExponent + 2
    jsr ShiftResultDown

    ;; Splits the significand after the format's last bit.
    FindRest:
    ldy PrecisionFormat
    ldx a:FormatLasts,y
    stx NewLast
    dey
    bmi WholeWords
    dey
    bne CheckSingle
    lda #4
    cmp ResultLast
    bpl NoRest
    lda ResultSignificand + 6
    and #$0800
    sta OddBit
    lda ResultSignificand + 6
    and #$0400
    sta HalfBit
    lda ResultSignificand + 6
    sta LowRest
    and #$F800
    sta ResultSignificand + 6
    lda #$03FF
    bne HaveLowBits

    ;; Is it a single?
    CheckSingle:
    dey
    dey
    bne WholeWords
    lda ResultLast
    beq NoRest
    lda ResultSignificand + 2
    and #$0100
    sta OddBit
    lda ResultSignificand + 2
    and #$0080
    sta HalfBit
    lda ResultSignificand + 2
    sta LowRest
    and #$FF00
    sta ResultSignificand + 2
    lda #$007F

    ;; Keeps the bits below the half.
    HaveLowBits:
    and LowRest
    clc
    bcc CollectRest

    ;; The format ends with a word.
    WholeWords:
    cpx ResultLast
    bmi SplitWord

    ;; There is no rest.
    NoRest:
    jmp CheckOverflow

    ;; The word below has the rest.
    SplitWord:
    lda ResultSignificand,x
    and #$0001
    sta OddBit
    stz HalfBit
    inx
    inx
    lda ResultSignificand,x
    asl a
    ror HalfBit

    ;; Joins the bits below the half.
    CollectRest:
    tay
    bne HaveRest

    ;; Joins the next word.
    NextWord:
    cpx ResultLast
    bpl HaveRest
    inx
    inx
    ora ResultSignificand,x
    beq NextWord

    ;; Cuts the significand, and looks at the rest.
    HaveRest:
    sta LowRest
    ldx NewLast
    stx ResultLast
    ora HalfBit
    beq FindLast
    lda PendingExceptions
    ora #EXCEPTION_INEXACT
    ldx ResultSignificand
    bmi RoundedNumber
    ldy PrecisionFormat
    cpy #FORMAT_LONG * 2
    bcc Underflow
    cpy #(FORMAT_COMP + 1) * 2
    bcc RoundedNumber

    ;; The number is too small for a full significand.
    Underflow:
    ora #EXCEPTION_UNDERFLOW

    ;; The result is rounded.
    RoundedNumber:
    sta PendingExceptions
    lda #ROUNDING_DIRECTION
    bit Environment
    beq Nearest
    bmi CheckDownward
    lda ResultSign
    beq RoundUp
    bne FindLast

    ;; The rounding is downward or toward 0.
    CheckDownward:
    bvs FindLast
    lda ResultSign
    bne RoundUp
    beq FindLast

    ;; Rounds to the nearest number, and to the even one from the middle.
    Nearest:
    lda HalfBit
    beq FindLast
    lda LowRest
    ora OddBit
    beq FindLast

    ;; Adds one at the last bit.
    RoundUp:
    ldy PrecisionFormat
    ldx a:FormatLasts,y
    dey
    bmi NextCarry
    dey
    bne UpSingle
    lda #$0800
    bne AddHere

    ;; Is it a single?
    UpSingle:
    dey
    dey
    bne NextCarry
    lda #$0100

    ;; Adds it inside a word.
    AddHere:
    clc
    adc ResultSignificand,x
    sta ResultSignificand,x
    bcc FindLast
    bcs CarryUp

    ;; Adds it at the end of a word.
    NextCarry:
    inc ResultSignificand,x
    bne FindLast

    ;; Carries it to the word above.
    CarryUp:
    dex
    dex
    bpl NextCarry
    sec
    ror ResultSignificand
    inc ResultExponent
    bne FindLast
    inc ResultExponent + 2

    ;; Finds the last word that is not 0.
    FindLast:
    ldx ResultLast
    lda ResultSignificand,x
    bne CheckOverflow
    dec ResultLast
    dec ResultLast
    bpl FindLast
    ldy Format
    lda a:LeastExponents,y
    sta ResultExponent
    jmp MakeSpecial

    ;; Is the result too large for the format?
    CheckOverflow:
    ldy PrecisionFormat
    cpy #FORMAT_LONG * 2
    bcc CompareExponent
    cpy #(FORMAT_COMP + 1) * 2
    bcs CheckWork
    ldx ResultSignificand
    bpl Done

    ; A negative integer may be the least one.
    lda ResultSign
    beq BadInteger
    lda ResultExponent + 2
    bne BadInteger
    lda ResultExponent
    cmp a:GreatestExponents,y
    bne CompareLeast
    lda ResultLast
    bne BadInteger
    cpx #$8000
    beq Done
    bne BadInteger

    ;; Is the integer's exponent too large?
    CompareLeast:
    bcs BadInteger

    ;; Returns.
    Done:
    rts

    ;; The integer does not fit.
    BadInteger:
    lda #$8000
    sta ResultSignificand
    stz ResultLast
.if ROM_VERSION != 0

    ; ROM 00 does not signal that this is invalid.
    jsr MakeSpecial::Invalid
.endif
    jmp MakeSpecial::Infinity

    ;; The ROM's own format has every exponent.
    CheckWork:
    cpy #FORMAT_LONG_WORK * 2
    beq Done

    ;; Compares the exponent with the greatest one.
    CompareExponent:
    lda ResultExponent + 2
    bmi Done
    bne Overflow
    lda ResultExponent
    cmp a:GreatestExponents,y
    bcc Done

    ;; The result is an infinity or the greatest number, by the rounding direction.
    Overflow:
    lda PendingExceptions
    ora #EXCEPTION_INEXACT | EXCEPTION_OVERFLOW
    sta PendingExceptions
    stz ResultExponent + 2
    lda a:GreatestExponents,y
    sta ResultExponent
    lda #ROUNDING_DIRECTION
    bit Environment
    beq MakeInfinity
    bvc CheckNegative
    bmi MakeGreatest
    lda ResultSign
    bne MakeGreatest

    ;; It is an infinity.
    MakeInfinity:
    ldy Format
    lda a:GreatestExponents,y
    sta ResultExponent
    jmp MakeSpecial::Infinity

    ;; Rounds a negative number downward to infinity.
    CheckNegative:
    lda ResultSign
    bne MakeInfinity

    ;; It is the greatest number of the format.
    MakeGreatest:
    dec ResultExponent
    ldx a:FormatLasts,y
    stx ResultLast
    lda #$FFFF

    ;; Fills the next word.
    NextOnes:
    sta ResultSignificand,x
    dex
    dex
    bpl NextOnes
    dey
    dey
    bne GreatestSingle
    lda #$F800
    sta ResultSignificand + 6

    ;; Is it a single?
    GreatestSingle:
    dey
    dey
    bne Done
    lda #$FF00
    sta ResultSignificand + 2
    rts
.endproc
