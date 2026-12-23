; retrocore: style=strict
;; SANE's additions, divisions, remainders and square roots ($DC93-$E0EE). Zeros, infinities and invalid operations
;; come first in each; NaNs do not come here.

;; Subtracts the source from the destination: changes the source's sign, and adds.
;; Out: ResultSignificand = the sum, before the rounding
.proc AddNumbers
    ;; The offset of the last word to keep of the smaller number.
    LastWord = $26

    ;; The exponent of the greater number less that of the smaller one.
    ExponentDifference = $BE

    lda #1
    eor SourceSign
    sta SourceSign
    eor DestinationSign
    sta ResultSign

    ;; Adds the numbers.
    Add:
    ldx DestinationKind
    bmi DestinationSpecial
    ldy SourceKind
    bpl BothNumbers
    iny
    beq TakeDestination
    bmi TakeSource

    ;; The destination is a zero or an infinity.
    DestinationSpecial:
    ldy SourceKind
    inx
    bmi DestinationInfinity
    iny
    beq BothZero

    ;; The source is the result.
    TakeSource:
    jmp ResultFromSource

    ;; Is the source an infinity too?
    DestinationInfinity:
    iny
    bmi BothInfinity

    ;; The destination is the result.
    TakeDestination:
    jmp ResultFromDestination

    ;; Infinities with different signs are invalid.
    BothInfinity:
    lda ResultSign
    beq TakeDestination
    lda #NAN_ADD
    jmp MakeSpecial::Nan

    ;; Zeros with different signs give the zero of the rounding direction.
    BothZero:
    lda ResultSign
    beq TakeDestination
    jmp MakeZero

    ;; The result has the greater exponent, and the smaller number as its significand so far.
    BothNumbers:
    sec
    lda DestinationExponent
    sbc SourceExponent
    sta ExponentDifference
    lda DestinationExponent + 2
    sbc SourceExponent + 2
    sta ExponentDifference + 2
    bmi SourceIsLarger
    lda SourceKind
    sta ResultKind
    lda DestinationSign
    sta ResultSign
    lda DestinationExponent
    sta ResultExponent
    lda DestinationExponent + 2
    sta ResultExponent + 2
    ldx SourceLast
    stx ResultLast

    ;; Copies the next word of the source, the smaller number.
    NextSourceWord:
    lda SourceSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextSourceWord
    jmp LineUp

    ;; The source has the greater exponent.
    SourceIsLarger:
    lda DestinationKind
    sta ResultKind
    lda SourceSign
    sta ResultSign
    lda SourceExponent
    sta ResultExponent
    lda SourceExponent + 2
    sta ResultExponent + 2
    ldx DestinationLast
    stx ResultLast

    ;; Copies the next word of the destination, the smaller number.
    NextDestinationWord:
    lda DestinationSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextDestinationWord
    lda DestinationSign
    sta SourceSign
    ldx SourceLast
    stx DestinationLast

    ;; Copies the next word of the source to the destination.
    NextSwapWord:
    lda SourceSignificand,x
    sta DestinationSignificand,x
    dex
    dex
    bpl NextSwapWord
    ldx Format
    ldy a:FormatRoom,x
    cpy DestinationLast
    bpl HaveRoom
    ldy DestinationLast

    ;; Makes the difference of the exponents positive.
    HaveRoom:
    sty LongestLast
    sec
    lda Zero
    sbc ExponentDifference
    sta ExponentDifference
    lda Zero
    sbc ExponentDifference + 2
    sta ExponentDifference + 2

    ;; Moves the smaller number down, and makes both as long.
    LineUp:
    jsr ShiftResultDown
    ldx ResultLast

    ;; Clears the next word of the smaller number.
    NextClear:
    cpx DestinationLast
    bpl HaveLength
    inx
    inx
    stx ResultLast
    stz ResultSignificand,x
    bpl NextClear

    ;; Do the signs differ?
    HaveLength:
    lda SourceSign
    eor ResultSign
    bne Subtract
    ldx DestinationLast
    clc

    ;; Adds the next word.
    NextSumWord:
    lda DestinationSignificand,x
    adc ResultSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextSumWord
    bcc Done
    ldx ResultLast
    txy
    ldx Zero

    ;; The sum has another bit: moves it down.
    NextShiftWord:
    ror ResultSignificand,x
    inx
    dey
    inx
    dey
    bpl NextShiftWord
    inc ResultExponent
    bne HaveExponent
    inc ResultExponent + 2

    ;; Has the exponent. The carry has the bit that went out.
    HaveExponent:
    bcc Done
    ldx ResultLast
    cpx LongestLast
    bcc AnotherWord
    lda ResultSignificand,x
    ora #$0001
    bne KeepLastWord

    ;; Keeps the bit in another word.
    AnotherWord:
    inx
    inx
    stx ResultLast
    inc LastWord
    lda #$8000

    ;; Keeps the last word.
    KeepLastWord:
    sta ResultSignificand,x

    ;; Returns.
    Done:
    rts

    ;; The signs differ.
    Subtract:
    ldx DestinationLast

    ;; Makes the greater number as long.
    NextClearLarger:
    cpx ResultLast
    bpl StartSubtract
    inx
    inx
    stx DestinationLast
    stz DestinationSignificand,x
    bpl NextClearLarger

    ;; Subtracts.
    StartSubtract:
    sec

    ;; Subtracts the next word.
    NextDifferenceWord:
    lda DestinationSignificand,x
    sbc ResultSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextDifferenceWord
    bcs Normalize
    ldx ResultLast
    sec

    ;; The difference is negative: changes its sign.
    NextNegateWord:
    lda Zero
    sbc ResultSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextNegateWord
    lda SourceSign
    sta ResultSign

    ;; Moves the difference up until its highest bit is set.
    Normalize:
    lda ResultSignificand
    bne CheckBit
    ldx #$FFFE
    lda ResultLast
    beq MakeZero
    lsr a

    ;; Moves the next word up by a word.
    NextWordUp:
    inx
    inx
    ldy ResultSignificand + 2,x
    sty ResultSignificand,x
    dec a
    bne NextWordUp
    stx ResultLast
    lda ResultExponent
    sbc #15
    sta ResultExponent
    bcs Normalize
    dec ResultExponent + 2
    bcc Normalize

    ;; The difference is 0. Its sign is minus only for the rounding downward.
    MakeZero:
    stz ResultSign
    lda Environment
    and #ROUNDING_DIRECTION

    ; The direction downward is $8000: only it leaves 0 and a carry.
    asl a
    bcc GoZero
    bne GoZero
    rol ResultSign

    ;; The result is a zero.
    GoZero:
    jmp MakeSpecial

    ;; Moves it up by a bit.
    ShiftUp:
    ldx ResultLast
    clc

    ;; Moves the next word.
    NextUp:
    rol ResultSignificand,x
    dex
    dex
    bpl NextUp
    lda ResultExponent
    bne CountDown
    dec ResultExponent + 2

    ;; Takes one off the exponent.
    CountDown:
    dec ResultExponent
    lda ResultSignificand

    ;; Is the highest bit set?
    CheckBit:
    bpl ShiftUp
    rts
.endproc

;; Divides the destination by the source.
;; Out: ResultSignificand = the quotient, before the rounding
.proc DivideNumbers
    ;; The last 16 bits of the quotient.
    QuotientBits = $24

    ;; The whole words of the quotient still to find.
    WordsLeft = $26

    ;; The bits of the last word.
    BitsLeft = $28

    ldx DestinationKind
    bmi DestinationSpecial
    ldy SourceKind
    bpl Divide
    iny
    bmi MakeZero

    ;; The source is 0.
    ByZero:
    lda #EXCEPTION_DIVIDE_BY_ZERO
    jsr MakeSpecial::AddException

    ;; The result is an infinity.
    MakeInfinity:
    jmp MakeSpecial::Infinity

    ;; The destination is a zero or an infinity.
    DestinationSpecial:
    cpx SourceKind
    beq Invalid
    inx
    bmi MakeInfinity

    ;; The result is a zero.
    MakeZero:
    jmp MakeSpecial

    ;; Zero by zero, or infinity by infinity.
    Invalid:
    lda #NAN_DIVIDE
    jmp MakeSpecial::Nan

    ;; Finds the bits of the quotient, a word at a time.
    Divide:
    jsr MakeRoom
    ldx DestinationFormat
    lda a:FormatBits,x
    sta WordsLeft
    lsr WordsLeft
    lsr WordsLeft
    lsr WordsLeft
    lsr WordsLeft
    and #$000F
    sta BitsLeft
    stz ResultLast

    ;; Finds the next word.
    NextWord:
    jsr DivideWord
    ldx ResultLast
    lda QuotientBits
    sta ResultSignificand,x
    inc ResultLast
    inc ResultLast
    dec WordsLeft
    bne NextWord
    ldy BitsLeft
    jsr DivideBits
    lda QuotientBits
    lsr a

    ;; Moves the last bits to the top of their word.
    NextShift:
    ror a
    dec BitsLeft
    bne NextShift
    ldx ResultLast
    sta ResultSignificand,x
    ldx DestinationLast

    ;; Is there a remainder?
    FindRest:
    lda DestinationSignificand,x
    bne HaveRest
    dex
    dex
    bpl FindRest
    bmi HaveQuotient

    ;; The lowest bit stands for the remainder.
    HaveRest:
    ldx ResultLast
    lda #$0001
    ora ResultSignificand,x
    sta ResultSignificand,x

    ;; Subtracts the exponents.
    HaveQuotient:
    sec
    lda DestinationExponent
    sbc SourceExponent
    sta ResultExponent
    lda DestinationExponent + 2
    sbc SourceExponent + 2
    sta ResultExponent + 2
    lda ResultSignificand
    asl a
    bcs HaveExponent
    ldx ResultLast
    clc

    ;; The quotient is less than 1: moves it up by a bit.
    NextUp:
    rol ResultSignificand,x
    dex
    dex
    bpl NextUp

    ;; Puts the exponent of 1 back.
    HaveExponent:
    lda ResultExponent
    adc #EXTENDED_EXPONENT_BIAS - 1
    sta ResultExponent
    lda ResultExponent + 2
    adc Zero
    sta ResultExponent + 2

    ;; Finds the last word that is not 0.
    FindLast:
    ldx ResultLast
    lda ResultSignificand,x
    bne Done
    dec ResultLast
    dec ResultLast
    bpl FindLast

    ;; Returns.
    Done:
    rts

    ;; Finds 16 bits of the quotient, in <QuotientBits>.
    DivideWord:
    ldy #16

    ;; Finds the count of bits in Y.
    DivideBits:
    stz QuotientBits

    ;; Does the source go into what is left?
    NextBit:
    lda DestinationSignificand
    cmp SourceSignificand
    bcc KeepBit
    ldx SourceLast

    ;; Subtracts the source.
    NextSubtractWord:
    lda DestinationSignificand,x
    sbc SourceSignificand,x
    sta DestinationSignificand,x
    dex
    dex
    bpl NextSubtractWord
    bcs KeepBit
    ldx SourceLast

    ;; It was too much: adds the source back.
    NextAddWord:
    lda DestinationSignificand,x
    adc SourceSignificand,x
    sta DestinationSignificand,x
    dex
    dex
    bpl NextAddWord
    clc

    ;; Keeps the bit, and moves what is left up.
    KeepBit:
    rol QuotientBits
    ldx DestinationLast
    clc

    ;; Moves the next word.
    NextRestWord:
    rol DestinationSignificand,x
    dex
    dex
    bpl NextRestWord
    dey
    bne NextBit
    rts
.endproc

;; Moves the destination and the source down by a bit, so that additions have room, and makes the destination as long
;; as the source.
;; Uses: A, X
.proc MakeRoom
    ldx Zero
    lda DestinationLast
    lsr a

    ;; Moves the next word of the destination.
    NextDestinationWord:
    ror DestinationSignificand,x
    inx
    inx
    dec a
    bpl NextDestinationWord
    bcc SourceOnly
    stx DestinationLast
    stz DestinationSignificand,x
    ror DestinationSignificand,x

    ;; Moves the source alone. <FindSquareRoot> comes here too.
    SourceOnly:
    ldx Zero
    lda SourceLast
    lsr a

    ;; Moves the next word of the source.
    NextSourceWord:
    ror SourceSignificand,x
    inx
    inx
    dec a
    bpl NextSourceWord
    bcc MakeAsLong
    stx SourceLast
    stz SourceSignificand,x
    ror SourceSignificand,x

    ;; Is the destination as long as the source?
    MakeAsLong:
    ldx DestinationLast

    ;; Clears its next word.
    NextClear:
    cpx SourceLast
    bcs Done
    inx
    inx
    stx DestinationLast
    stz DestinationSignificand,x
    bpl NextClear

    ;; Returns.
    Done:
    rts
.endproc

;; Replaces the destination by the remainder of its division by the source, for the quotient rounded to the nearest
;; integer, and to the even one from the middle.
;; Out: PendingX = the quotient's sign and its low 7 bits
.proc FindRemainder
    ;; The last bits of the quotient, with one for the rounding.
    QuotientBits = $24

    ;; The last bits of the rounded quotient.
    Quotient = $2A

    lda ResultSign
    lsr a
    stz PendingX
    ror PendingX
    xba
    ora PendingX
    sta PendingX
    lda DestinationSign
    sta ResultSign
    lda DestinationKind
    ldx SourceKind
    bmi CheckInvalid
    tay
    bpl Divide

    ;; The destination is a zero or an infinity, or the source is one.
    CheckInvalid:
    cmp #KIND_INFINITY
    beq Invalid
    cpx #KIND_ZERO
    beq Invalid
    jmp ResultFromDestination

    ;; An infinity, or a division by zero.
    Invalid:
    lda #NAN_REMAINDER
    jmp MakeSpecial::Nan

    ;; Finds the quotient's bits, and keeps the last ones.
    Divide:
    jsr MakeRoom
    stz QuotientBits
    sec
    lda DestinationExponent
    sbc SourceExponent
    sta ResultExponent
    lda DestinationExponent + 2
    sbc SourceExponent + 2
    sta ResultExponent + 2
    inc ResultExponent
    bne CheckSmaller
    inc ResultExponent + 2

    ;; Is the destination much smaller than the source?
    CheckSmaller:
    bit ResultExponent + 2
    bmi Smaller
    ldy #1
    jsr DivideNumbers::DivideBits
    ldy ResultExponent
    beq NextBits
    jsr DivideNumbers::NextBit

    ;; Finds the next $10000 bits.
    NextBits:
    dec ResultExponent + 2
    bmi HaveQuotient
    ldy Zero
    jsr DivideNumbers::NextBit
    bra NextBits

    ;; What is left is a remainder. Its exponent is the source's less one.
    HaveQuotient:
    clc
    lda SourceExponent
    sbc Zero
    sta ResultExponent
    lda SourceExponent + 2
    sbc Zero
    sta ResultExponent + 2
    lsr QuotientBits
    lda QuotientBits
    sta Quotient
    bcc HaveRemainder
    ldx DestinationLast

    ;; Is there a remainder?
    FindRest:
    lda DestinationSignificand,x
    bne RoundUp
    dex
    dex
    bpl FindRest
    lsr QuotientBits
    bcc SubtractFromSource

    ;; The quotient rounds up: the remainder changes its sign.
    RoundUp:
    lda Quotient
    adc Zero
    sta Quotient
    lda ResultSign
    eor #$0001
    sta ResultSign

    ;; Subtracts the remainder from the source.
    SubtractFromSource:
    ldx SourceLast

    ;; Moves the next word of the source up.
    NextUp:
    rol SourceSignificand,x
    dex
    dex
    bpl NextUp
    ldx SourceLast

    ;; Makes the source as long as the remainder.
    NextClear:
    cpx DestinationLast
    bcs NextWord
    inx
    inx
    stz SourceSignificand,x
    bpl NextClear

    ;; Subtracts the next word.
    NextWord:
    lda SourceSignificand,x
    sbc DestinationSignificand,x
    sta DestinationSignificand,x
    dex
    dex
    bpl NextWord

    ;; Puts the quotient's bits beside its sign.
    HaveRemainder:
    lda Quotient
    and #$007F
    ora PendingX
    sta PendingX
    ldx DestinationLast

    ;; Finds the last word that is not 0.
    FindLast:
    lda DestinationSignificand,x
    bne CopyRemainder
    dex
    dex
    bpl FindLast
    jmp MakeSpecial

    ;; The destination is less than half the source, and is the remainder.
    Smaller:
    sec
    lda DestinationExponent
    adc Zero
    sta ResultExponent
    lda DestinationExponent + 2
    adc Zero
    sta ResultExponent + 2

    ;; Makes the remainder the result.
    CopyRemainder:
    ldx DestinationLast
    stx ResultLast

    ;; Copies the next word.
    NextCopyWord:
    lda DestinationSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextCopyWord
    tax
    bmi Done

    ;; Moves it up until its highest bit is set.
    Normalize:
    ldx ResultLast
    clc

    ;; Moves the next word.
    NextNormalWord:
    rol ResultSignificand,x
    dex
    dex
    bpl NextNormalWord
    lda ResultExponent
    bne CountDown
    dec ResultExponent + 2

    ;; Takes one off the exponent.
    CountDown:
    dec ResultExponent
    lda ResultSignificand
    bpl Normalize
    ldx ResultLast
    bmi Done

    ;; Finds the last word that is not 0.
    CheckLast:
    lda ResultSignificand,x
    bne Done
    dex
    dex
    stx ResultLast
    bpl CheckLast

    ;; Returns.
    Done:
    rts
.endproc

;; Makes the source's square root the result, a bit at a time.
.proc FindSquareRoot
    ;; The bit of the root in work.
    RootBit = $24

    lda SourceSign
    sta ResultSign
    beq CheckNumber
    lda SourceKind
    bpl Invalid
    cmp #KIND_INFINITY
    bne TakeSource

    ;; The number is negative.
    Invalid:
    lda #NAN_SQUARE_ROOT
    jmp MakeSpecial::Nan

    ;; A zero, an infinity, or minus zero is its own root.
    TakeSource:
    jmp ResultFromSource

    ;; Is it a number?
    CheckNumber:
    lda SourceKind
    bmi TakeSource
    jsr MakeRoom::SourceOnly
    clc
    lda #EXTENDED_EXPONENT_BIAS + 2
    adc SourceExponent
    sta ResultExponent
    lda Zero
    adc SourceExponent + 2
    sta ResultExponent + 2
    lda ResultExponent + 2
    asl a
    ror ResultExponent + 2
    ror ResultExponent
    bcs OddExponent
    jsr MakeRoom::SourceOnly

    ;; The exponent without its bias was odd, or the source has moved down by one more bit.
    OddExponent:
    ldx Format
    ldy a:FormatBits,x
    lda #$2000
    stz ResultLast
    ldx ResultLast
    sta ResultSignificand
    sta RootBit
    beq TryBit

    ;; Goes on with the next bit of the root.
    NextBit:
    lsr RootBit
    bcc HaveWord
    lda #$8000
    sta RootBit
    inc ResultLast
    inc ResultLast
    ldx ResultLast

    ;; The root needs another word.
    ClearWord:
    stz ResultSignificand,x
    ldx SourceLast
    cpx ResultLast
    bcs ShiftUp
    inx
    inx
    stx SourceLast
    stz SourceSignificand,x

    ;; Moves what is left up by a bit.
    ShiftUp:
    clc

    ;; Has the word with the bit.
    HaveWord:
    ldx SourceLast

    ;; Moves the next word.
    NextUp:
    rol SourceSignificand,x
    dex
    dex
    bpl NextUp
    ldx ResultLast
    lda ResultSignificand,x
    ora RootBit
    sta ResultSignificand,x

    ;; Is what is left as large as the root with the bit?
    TryBit:
    lda SourceSignificand
    cmp ResultSignificand
    bcc NoBit
    ldx ResultLast

    ;; Subtracts the root.
    NextSubtractWord:
    lda SourceSignificand,x
    sbc ResultSignificand,x
    sta SourceSignificand,x
    dex
    dex
    bpl NextSubtractWord
    ldx ResultLast
    bcc NextAddWord
    clc
    lda RootBit

    ;; Adds the bit to the root.
    NextCarryWord:
    adc ResultSignificand,x
    sta ResultSignificand,x
    bcc CountBit
    lda Zero
    dex
    dex
    bpl NextCarryWord

    ;; It was too much: adds the root back.
    NextAddWord:
    lda SourceSignificand,x
    adc ResultSignificand,x
    sta SourceSignificand,x
    dex
    dex
    bpl NextAddWord

    ;; Leaves the bit clear.
    NoBit:
    ldx ResultLast
    lda RootBit
    eor ResultSignificand,x
    sta ResultSignificand,x

    ;; Counts the bit.
    CountBit:
    dey
    bpl NextBit
    ldx SourceLast

    ;; Is there something left?
    FindRest:
    lda SourceSignificand,x
    bne HaveRest
    dex
    dex
    bpl FindRest
    bmi Normalize

    ;; The lowest bit stands for it.
    HaveRest:
    ldx ResultLast
    lda RootBit
    ora ResultSignificand,x
    sta ResultSignificand,x

    ;; Moves the root up.
    Normalize:
    jmp FindRemainder::Normalize
.endproc
