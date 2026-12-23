; retrocore: style=strict
;; SANE's conversions between numbers and decimal records, the rounding to an integer, and multiplications
;; ($E0EF-$E946).

;; Converts a number of any format to a decimal record, as a decform record asks for.
;;
;; It multiplies the number by a power of ten, rounds it to an integer, and takes that apart into digits. A guess at
;; the exponent that was too small gives a digit too many, and it starts again.
.proc BinaryToDecimal
    ;; The offset after the last digit in the record; the bits of a word before that; the power of ten for
    ;; <ScaleByTen>.
    LastPlace = $24

    ;; The bits still to do.
    BitsLeft = $26

    ;; The words of the decimal number, less one.
    LastPair = $28

    ;; The offset of the next word of the integer.
    NextOffset = $C2

    ;; The bits of the last word, less one.
    LastBits = $2A

    ;; The words of the integer still to do.
    WordsLeft = $2C

    ;; The decimal number, two digits a byte, lowest first.
    DecimalPairs = $58

    pla
    sta DecimalAddress
    pla
    sta DecimalAddress + 2
    jsr UnpackNumber
    pla
    sta DestinationAddress
    pla
    sta DestinationAddress + 2
    ldy Zero
    lda [DestinationAddress],y
    sta DecformStyle
    lda SourceSign
    sta [DecimalAddress],y
    iny
    iny
    lda [DestinationAddress],y
    sta DecformDigits
    lda SourceKind
    bpl Number
    sep #%00110000
    .a8
    .i8
    eor #$FF
    tax
    lda a:KindLetters,x
    ldy #DECIMAL_LENGTH + 1
    sta [DecimalAddress],y
    cpx #2
    lda #1
    bcc PutLength
    ldx SourceLast
    inx
    inx
    stx LastPlace
    ldx #0

    ;; Puts the next word of the NaN's fraction as four hexadecimal digits.
    NextNanWord:
    lda SourceSignificand + 1,x
    lsr a
    lsr a
    lsr a
    lsr a
    jsr PutHexDigit
    lda SourceSignificand + 1,x
    and #$0F
    jsr PutHexDigit
    lda SourceSignificand,x
    lsr a
    lsr a
    lsr a
    lsr a
    jsr PutHexDigit
    lda SourceSignificand,x
    and #$0F
    jsr PutHexDigit
    inx
    inx
    cpx LastPlace
    bcc NextNanWord
    tya
    sbc #4

    ;; Puts the length.
    PutLength:
    ldy #DECIMAL_LENGTH
    sta [DecimalAddress],y
    rep #%00110000
    .a16
    .i16
    jmp FinishOperation::CheckHalts
    .a8
    .i8

    ; Nothing runs this, nor the other one after the routine.
    sep #%00110000

    ;; Puts the hexadecimal digit in A, as ASCII.
    PutHexDigit:
    cmp #10
    bcs LetterDigit
    ora #'0'
    bcc PutDigit

    ;; It is a letter.
    LetterDigit:
    adc #'a' - 10 - 1

    ;; Puts the character.
    PutDigit:
    iny
    sta [DecimalAddress],y
    rts
    rep #%00110000

    ;; The number is not a zero, an infinity or a NaN.
    Number:
    .a16
    .i16
    lda #FORMAT_LONG_WORK * 2
    sta DestinationFormat
    lda DecformStyle
    bne HaveForm
    lda DecformDigits
    bmi AtLeastOne
    bne HaveForm

    ;; The floating style has at least one digit.
    AtLeastOne:
    stz DecformDigits
    inc DecformDigits

    ;; Keeps the number, and guesses its exponent.
    HaveForm:
    jsr KeepNumber
    jsr GuessExponent

    ;; Finds the count of digits.
    Again:
    sec
    lda DecformStyle
    bne FixedStyle
    lda DecformDigits
    sta DigitCount
    bcs CheckCount

    ;; The digits before the point and after it.
    FixedStyle:
    lda DecimalExponent
    adc DecformDigits
    sta DigitCount

    ;; The count is 1 to 28.
    CheckCount:
    bmi HaveCount
    sec
    lda #DECIMAL_MOST_DIGITS
    sbc DigitCount
    bpl HaveCount
    lda #DECIMAL_MOST_DIGITS
    sta DigitCount

    ;; Finds the power of ten.
    HaveCount:
    clc
    lda DigitCount
    sbc DecimalExponent
    sta PowerOfTen
    sta LastPlace
    lda DigitCount
    bmi LeastCount
    bne ScaleIt

    ;; At least one digit.
    LeastCount:
    stz DigitCount
    inc DigitCount

    ;; Puts the exponent in the record, and makes the integer.
    ScaleIt:
    ldy #DECIMAL_EXPONENT
    sec
    lda Zero
    sbc PowerOfTen
    sta [DecimalAddress],y
    jsr ScaleByTen
    jsr RoundToInteger
    stz DecimalPairs
    stz DestinationLast
    lda ResultKind
    bmi PutDigits
    stz LastPair
    sec
    lda ResultExponent
    sbc #EXTENDED_EXPONENT_BIAS
    sta WordsLeft
    and #$000F
    sta LastBits
    lsr WordsLeft
    lsr WordsLeft
    lsr WordsLeft
    lsr WordsLeft
    stz NextOffset
    sed

    ;; Gets the next word of the integer.
    NextWord:
    ldx NextOffset
    cpx ResultLast
    beq HaveWord
    bpl CountWord

    ;; Has a word of the significand.
    HaveWord:
    lda ResultSignificand,x
    sta LastPlace

    ;; Counts its bits.
    CountWord:
    inc NextOffset
    inc NextOffset
    lda #15
    dec WordsLeft
    bpl HaveBits
    lda LastBits

    ;; Has the count of bits.
    HaveBits:
    sta BitsLeft

    ;; Doubles the decimal number, and adds the next bit.
    NextBit:
    ldx Zero
    ldy LastPair
    asl LastPlace

    ;; Doubles the next four digits.
    NextPair:
    lda DecimalPairs,x
    adc DecimalPairs,x
    sta DecimalPairs,x
    inx
    inx
    dey
    bpl NextPair
    bcc CountBit
    stz DecimalPairs,x
    rol DecimalPairs,x
    stx DestinationLast
    inc LastPair

    ;; Counts the bit.
    CountBit:
    dec BitsLeft
    bpl NextBit
    bit WordsLeft
    bpl NextWord
    cld

    ;; Puts the digits in the record.
    PutDigits:
    sep #%00110000
    .a8
    .i8
    ldy #DECIMAL_LENGTH
    sec
    tya
    adc DigitCount
    sta LastPlace
    ldx DestinationLast
    lda DecimalPairs + 1,x
    beq CheckPair
    inx

    ;; Has the place of the highest digits.
    CheckPair:
    lda #$F0
    and DecimalPairs,x
    beq LowDigit

    ;; Puts the next digit.
    NextDigits:
    lda DecimalPairs,x
    lsr a
    lsr a
    lsr a
    lsr a
    ora #'0'
    iny
    cpy LastPlace
    bcs TooManyDigits
    sta [DecimalAddress],y

    ;; Puts the digit after it.
    LowDigit:
    lda DecimalPairs,x
    and #$0F
    ora #'0'
    iny
    cpy LastPlace
    bcs TooManyDigits
    sta [DecimalAddress],y
    dex
    bpl NextDigits
    sec
    tya
    sbc #DECIMAL_LENGTH
    ldy #DECIMAL_LENGTH
    sta [DecimalAddress],y
    rep #%00110000
    .a16
    .i16
    jmp FinishOperation::CheckHalts

    ;; The guess at the exponent was too small by one.
    TooManyDigits:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    jsr SourceFromKept
    stz PendingExceptions
    inc DecimalExponent
    jmp Again
.endproc

;; Copies the source to the kept number.
.proc KeepNumber
    lda SourceKind
    sta KeptKind
    lda SourceSign
    sta KeptSign
    lda SourceExponent
    sta KeptExponent
    lda SourceExponent + 2
    sta KeptExponent + 2
    ldx SourceLast
    stx KeptLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda SourceSignificand,x
    sta KeptSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Copies the source to the power of ten.
.proc PowerFromSource
    lda SourceKind
    sta PowerKind
    lda SourceSign
    sta PowerSign
    lda SourceExponent
    sta PowerExponent
    lda SourceExponent + 2
    sta PowerExponent + 2
    ldx SourceLast
    stx PowerLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda SourceSignificand,x
    sta PowerSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Copies the result to the source.
.proc SourceFromResult
    lda ResultKind
    sta SourceKind
    lda ResultSign
    sta SourceSign
    lda ResultExponent
    sta SourceExponent
    lda ResultExponent + 2
    sta SourceExponent + 2
    ldx ResultLast
    stx SourceLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda ResultSignificand,x
    sta SourceSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Copies the result to the power of ten.
.proc PowerFromResult
    lda ResultKind
    sta PowerKind
    lda ResultSign
    sta PowerSign
    lda ResultExponent
    sta PowerExponent
    lda ResultExponent + 2
    sta PowerExponent + 2
    ldx ResultLast
    stx PowerLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda ResultSignificand,x
    sta PowerSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Copies the kept number to the destination.
.proc DestinationFromKept
    lda KeptKind
    sta DestinationKind
    lda KeptSign
    sta DestinationSign
    lda KeptExponent
    sta DestinationExponent
    lda KeptExponent + 2
    sta DestinationExponent + 2
    ldx KeptLast
    stx DestinationLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda KeptSignificand,x
    sta DestinationSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Copies the kept number to the source.
.proc SourceFromKept
    lda KeptKind
    sta SourceKind
    lda KeptSign
    sta SourceSign
    lda KeptExponent
    sta SourceExponent
    lda KeptExponent + 2
    sta SourceExponent + 2
    ldx KeptLast
    stx SourceLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda KeptSignificand,x
    sta SourceSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Copies the power of ten to the destination.
.proc DestinationFromPower
    lda PowerKind
    sta DestinationKind
    lda PowerSign
    sta DestinationSign
    lda PowerExponent
    sta DestinationExponent
    lda PowerExponent + 2
    sta DestinationExponent + 2
    ldx PowerLast
    stx DestinationLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda PowerSignificand,x
    sta DestinationSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Copies the power of ten to the source.
.proc SourceFromPower
    lda PowerKind
    sta SourceKind
    lda PowerSign
    sta SourceSign
    lda PowerExponent
    sta SourceExponent
    lda PowerExponent + 2
    sta SourceExponent + 2
    ldx PowerLast
    stx SourceLast
    bmi Done

    ;; Copies the next word.
    NextWord:
    lda PowerSignificand,x
    sta SourceSignificand,x
    dex
    dex
    bpl NextWord

    ;; Returns.
    Done:
    rts
.endproc

;; Multiplies the kept number by a power of ten, in <PowerOfTen>. The source has the same number.
;;
;; In: A = the power with the other sign, Scratch0 = the power
;; Out: ResultSignificand = the product, before the rounding
.proc ScaleByTen
    ;; The power of ten, with its sign.
    Power = $24

    ;; The power with the other sign.
    OtherPower = $2C

    ;; The rounding direction and the signs of the power and of the number, times 2.
    Direction = $32

    bne Scale
    jmp ResultFromSource

    ;; The power is not 0.
    Scale:
    sta OtherPower
    bmi HavePower
    sta PowerOfTen

    ;; Finds the rounding direction for the power, so that the number itself is rounded only once.
    HavePower:
    lda Environment
    and #ROUNDING_DIRECTION
    pha
    asl a
    stz Direction
    rol Direction
    asl a
    rol Direction
    beq MakePower
    asl Power
    rol Direction
    lda SourceSign
    lsr a
    rol Direction
    rol Direction
    ldx Direction
    lda a:DirectionChanges - 8,x
    eor Environment
    sta Environment

    ;; Makes the power of ten.
    MakePower:
    jsr MakePowerOfTen
    lda KeptSign
    sta ResultSign
    jsr DestinationFromKept
    lda #~ROUNDING_DIRECTION & $FFFF
    and Environment
    sta Environment
    pla
    ora Environment
    sta Environment
    ldx DestinationFormat
    stx Format
    ldy a:FormatRoom,x
    cpy DestinationLast
    bpl HaveRoom
    ldy DestinationLast

    ;; Multiplies or divides.
    HaveRoom:
    sty LongestLast
    bit OtherPower
    bpl Divide
    jmp MultiplyNumbers

    ;; The power is negative.
    Divide:
    jmp DivideNumbers
.endproc

;; Guesses the exponent of the source for the base 10, from its exponent and the highest word of its significand. The
;; guess may be too small by one.
;; Out: DecimalExponent = the guess
.proc GuessExponent
    ;; Log10(2).
    Factor = $24

    ;; The exponent for the base 2, and a copy for its sign.
    BinaryExponent = $26

    ;; The highest word of the significand.
    Fraction = $2A

    lda #LOG_10_OF_2
    sta Factor
    sec
    lda SourceExponent
    sbc #EXTENDED_EXPONENT_BIAS
    tay
    sta BinaryExponent
    sta BinaryExponent + 2
    bpl HaveFactor
    inc Factor

    ;; Has log10(2), a bit more for a negative exponent.
    HaveFactor:
    lda SourceSignificand
    sta Fraction
    lda Zero
    ldx #15

    ;; Multiplies by the next bit of the fraction.
    NextFractionBit:
    lsr Fraction
    bcc ShiftFraction
    adc Factor

    ;; Moves the product down.
    ShiftFraction:
    ror a
    dex
    bne NextFractionBit
    ldx #17
    asl BinaryExponent + 2

    ;; Multiplies by the next bit of the exponent.
    NextExponentBit:
    ror BinaryExponent
    bcc ShiftExponent
    adc Factor

    ;; Moves the product down.
    ShiftExponent:
    ror a
    dex
    bne NextExponentBit
    tyx
    bpl HaveGuess
    clc
    sbc Factor

    ;; Keeps the guess.
    HaveGuess:
    sta DecimalExponent
    rts
.endproc

;; Makes a power of ten with 96 bits of significand.
;;
;; In: PowerOfTen = the power, positive
;; Out: SourceSignificand = 10 to the power
.proc MakePowerOfTen
    lda PowerOfTen
    jsr GetPowerOfTen
    lsr PowerOfTen
    lsr PowerOfTen
    lsr PowerOfTen
    lsr PowerOfTen
    bne LargePower
    rts

    ;; Multiplies by powers of 10^16.
    LargePower:
    ldx #FORMAT_LONG_WORK * 2
    stx Format
    lda a:FormatRoom,x
    sta LongestLast
    jsr PowerFromSource
    stz ResultSign
    lda #16
    jsr GetPowerOfTen::HavePower
    jmp NextBit

    ;; Keeps the result so far, and squares the power again.
    SquareIt:
    jsr SourceFromPower
    jsr PowerFromResult

    ;; Squares the power of 10^16.
    SquareSource:
    jsr DestinationFromSource
    jsr MultiplyNumbers
    jsr RoundResult
    jsr SourceFromResult

    ;; Is the next bit of the power set?
    NextBit:
    lsr PowerOfTen
    bcc SquareSource
    jsr DestinationFromPower
    jsr PowerFromSource
    jsr MultiplyNumbers
    jsr RoundResult
    lda PowerOfTen
    bne SquareIt
    jmp SourceFromResult
.endproc

;; Gets 10 to the power in the low 4 bits of A from the table, as an unpacked number.
;;
;; In: A = the power
;; Out: SourceSignificand = the number
.proc GetPowerOfTen
    ;; The power, times 2.
    TwicePower = $24

    and #$000F

    ;; Gets the power in A, at most 16.
    HavePower:
    asl a
    sta TwicePower
    asl a
    asl a
    adc TwicePower
    tay
    stz SourceKind
    stz SourceSign
    stz SourceExponent + 2
    lda a:PowersOfTen + 8,y
    asl a
    rol SourceSign
    lsr a
    sta SourceExponent
    ldx #6
    lda a:PowersOfTen + 6,y
    sta SourceSignificand
    lda a:PowersOfTen + 4,y
    sta SourceSignificand + 2
    lda a:PowersOfTen + 2,y
    sta SourceSignificand + 4
    lda a:PowersOfTen,y
    sta SourceSignificand + 6
    bne HaveLast

    ;; Finds the last word that is not 0.
    FindLast:
    dex
    dex
    lda SourceSignificand,x
    beq FindLast

    ;; Keeps its offset.
    HaveLast:
    stx SourceLast
    rts
.endproc

;; 10^0 to 10^16, as extended numbers.
PowersOfTen:
    .word $0000, $0000, $0000, $8000, $3FFF
    .word $0000, $0000, $0000, $A000, $4002
    .word $0000, $0000, $0000, $C800, $4005
    .word $0000, $0000, $0000, $FA00, $4008
    .word $0000, $0000, $0000, $9C40, $400C
    .word $0000, $0000, $0000, $C350, $400F
    .word $0000, $0000, $0000, $F424, $4012
    .word $0000, $0000, $8000, $9896, $4016
    .word $0000, $0000, $2000, $BEBC, $4019
    .word $0000, $0000, $2800, $EE6B, $401C
    .word $0000, $0000, $F900, $9502, $4020
    .word $0000, $0000, $B740, $BA43, $4023
    .word $0000, $0000, $A510, $E8D4, $4026
    .word $0000, $0000, $E72A, $9184, $402A
    .word $0000, $8000, $20F4, $B5E6, $402D
    .word $0000, $A000, $A931, $E35F, $4030
    .word $0000, $0400, $C9BF, $8E1B, $4034

;; Rounds the result, a number, to an integer in the rounding direction.
;; Out: ResultSignificand = the integer
.proc RoundToInteger
    ;; Not 0 for a fraction of a half or more.
    HalfBit = $24

    ;; Not 0 for an odd integer.
    OddBit = $26

    ;; The bit of the units in its word.
    UnitBit = $2A

    ;; The offset of the word with the units; before that the exponent.
    UnitWord = $BE

    ;; The high word of the exponent: negative for a number less than 1.
    LargeExponent = $C0

    stz OddBit
    stz HalfBit
    sec
    lda ResultExponent
    sbc #EXTENDED_EXPONENT_BIAS
    sta UnitWord
    lda ResultExponent + 2
    sbc Zero
    sta LargeExponent
    bpl FindPoint
    ldx Zero
    lda #$FFFF
    cmp UnitWord
    bne CheckWord
    cmp LargeExponent
    bne CheckWord
    lda #$8000
    bne CutFraction

    ;; The number has no bits below the point.
    WholeNumber:
    rts

    ;; Finds the word and the bit of the units.
    FindPoint:
    lda UnitWord
    and #$000F
    tax
    sec
    lda Zero

    ;; Makes the bit of the units.
    NextUnit:
    ror a
    dex
    bpl NextUnit
    sta UnitBit
    tay
    lsr LargeExponent
    ror UnitWord
    lsr LargeExponent
    ror UnitWord
    lsr LargeExponent
    ror UnitWord
    ror UnitWord
    asl UnitWord
    ldx LargeExponent
    bne WholeNumber
    ldx UnitWord
    cpx ResultLast
    beq HaveUnitBit
    bcs WholeNumber

    ;; Is the integer odd?
    HaveUnitBit:
    and ResultSignificand,x
    sta OddBit
    tya
    lsr a
    bne CutFraction
    ror a
    cpx ResultLast
    bpl WholeNumber
    inx
    inx

    ;; Takes the half bit off, and the rest.
    CutFraction:
    tay
    and ResultSignificand,x
    sta HalfBit
    eor ResultSignificand,x
    sta ResultSignificand,x
    tya
    ldy Zero
    dec a
    beq NextRestWord
    and ResultSignificand,x
    bne HaveRest

    ;; Goes on with the next word.
    NextRestWord:
    cpx ResultLast
    bpl HaveFraction
    inx
    inx

    ;; Is there a rest in this word?
    CheckWord:
    lda ResultSignificand,x
    beq NextRestWord

    ;; Has a rest.
    HaveRest:
    tay
    eor ResultSignificand,x
    sta ResultSignificand,x
    tya

    ;; Is there a fraction at all?
    HaveFraction:
    ora HalfBit
    beq Done
    lda PendingExceptions
    ora #EXCEPTION_INEXACT
    sta PendingExceptions
    stx ResultLast
    lda #ROUNDING_DIRECTION
    bit Environment
    beq Nearest
    bmi CheckDownward
    lda ResultSign
    beq RoundUp
    bne Cut

    ;; The rounding is downward or toward 0.
    CheckDownward:
    bvs Cut
    lda ResultSign
    bne RoundUp
    beq Cut

    ;; Rounds to the nearest integer, and to the even one from the middle.
    Nearest:
    lda HalfBit
    beq Cut
    tya
    ora OddBit
    beq Cut

    ;; Adds one.
    RoundUp:
    ldx LargeExponent
    bmi MakeOne
    ldx UnitWord
    clc
    lda UnitBit
    adc ResultSignificand,x
    sta ResultSignificand,x
    bcc Done
    bcs CarryUp

    ;; Adds the carry to the next word.
    NextCarryWord:
    inc ResultSignificand,x
    bne Done

    ;; Goes to the word above.
    CarryUp:
    dex
    dex
    bpl NextCarryWord
    sec
    ror ResultSignificand
    inc ResultExponent
    bne Done
    inc ResultExponent + 2

    ;; Returns.
    Done:
    rts

    ;; The number was less than 1: the result is 1.
    MakeOne:
    stz ResultExponent + 2
    lda #EXTENDED_EXPONENT_BIAS
    sta ResultExponent
    stz ResultLast
    lda #$8000
    sta ResultSignificand
    rts

    ;; Leaves the integer as it is. A number less than 1 gives 0.
    Cut:
    ldx LargeExponent
    bpl Done
    jmp MakeSpecial
.endproc

;; Converts a decimal record to a number of any format.
.proc DecimalToBinary
    ;; The offset of a digit in the record; the power of ten for <ScaleByTen>.
    DigitPlace = $24

    ;; The offset of the last digit.
    LastDigit = $26

    ;; Bit 15 is 1 when a word has its four digits.
    NanBits = $28

    stx DestinationFormat
    pla
    sta DestinationAddress
    pla
    sta DestinationAddress + 2
    pla
    sta DecimalAddress
    pla
    sta DecimalAddress + 2
    lda a:FinishReturns
    pha
    stz SourceSign
    stz ResultSign
    ldy Zero
    lda [DecimalAddress],y
    beq HaveSign
    inc SourceSign
    inc ResultSign

    ;; Gets the length.
    HaveSign:
    ldy #DECIMAL_LENGTH
    lda [DecimalAddress],y
    and #$00FF
    beq MakeZero
    sta DigitCount
    iny
    sty DigitPlace
    cmp #DECIMAL_MOST_DIGITS + 1
    bcc HaveLength
    lda #DECIMAL_MOST_DIGITS
    clc

    ;; Finds the last digit, and looks at the first.
    HaveLength:
    adc #DECIMAL_LENGTH
    sta LastDigit
    lda [DecimalAddress],y
    and #$00FF
    cmp #'0'
    bne CheckLetter

    ;; The number is 0.
    MakeZero:
    jmp MakeSpecial

    ;; Is it an infinity?
    CheckLetter:
    and #~LOWER_CASE_BIT & $FF
    cmp #'I'
    bne CheckNan
    jmp MakeSpecial::Infinity

    ;; Is it a NaN?
    CheckNan:
    cmp #'N'
    bne Digits
    lda #KIND_NAN
    sta ResultKind
    stz ResultLast
    stz ResultSignificand
    ldx ResultLast
    inc LastDigit
    stz NanBits

    ;; Gets the next hexadecimal digit of the NaN's fraction.
    NextHexDigit:
    iny
    cpy LastDigit
    bcs LastNanWord
    sep #%00110000
    .a8
    .i8
    lda [DecimalAddress],y
    rep #%00110000
    .a16
    .i16
    and #$00FF
    cmp #'A'
    bcc HaveHexDigit
    adc #$0008

    ;; Has the digit's value.
    HaveHexDigit:
    and #$000F
    cpy #10
    beq NextNanWord
    asl NanBits
    bcs NextNanWord

    ;; Moves the word up, and puts the digit in it.
    PutHexDigit:
    asl ResultSignificand,x
    asl ResultSignificand,x
    asl ResultSignificand,x
    asl ResultSignificand,x
    ror NanBits
    ora ResultSignificand,x
    sta ResultSignificand,x
    bra NextHexDigit

    ;; Starts the next word.
    NextNanWord:
    inx
    inx
    stx ResultLast
    stz ResultSignificand,x
    inc ResultSignificand,x
    bra PutHexDigit

    ;; The digits have ended.
    LastNanWord:
    txa
    beq HaveNan
    bit NanBits
    bmi HaveNan

    ;; Moves the last word up to its top.
    FillWord:
    asl ResultSignificand,x
    bcc FillWord

    ;; The NaN is quiet, and has a code.
    HaveNan:
    lda #QUIET_NAN
    bit ResultSignificand
    bne QuietNan
    lda ResultSignificand
    jmp MakeSpecial::NanWithDigits

    ;; Is the code 0?
    QuietNan:
    lda ResultSignificand
    and #$00FF
    bne Done
    lda #NAN_ZERO_CODE
    ora ResultSignificand
    sta ResultSignificand

    ;; Returns to <FinishOperation>.
    Done:
    rts

    ;; The record has digits.
    Digits:
    stz SourceLast
    stz SourceSignificand
    stz SourceKind
    ldy #DECIMAL_EXPONENT
    lda [DecimalAddress],y
    sta PowerOfTen
    bpl AddDigit

    ;; Drops zeros at the end for a negative exponent.
    DropZeros:
    ldy LastDigit
    sep #%00110000
    .a8
    .i8
    lda [DecimalAddress],y
    rep #%00110000
    .a16
    .i16
    and #$000F
    bne AddDigit
    dec LastDigit
    inc PowerOfTen
    bmi DropZeros
    bpl AddDigit

    ;; Uses up a positive exponent with zeros while there is room.
    AnotherZero:
    dec PowerOfTen

    ;; Multiplies the integer by 10.
    TimesTen:
    lda SourceSignificand
    and #$E000
    beq Double
    jsr AddWord
    stz SourceSignificand

    ;; Doubles it.
    Double:
    ldx SourceLast
    clc

    ;; Doubles the next word, and keeps it.
    NextDoubleWord:
    lda SourceSignificand,x
    rol a
    sta DestinationSignificand,x
    sta SourceSignificand,x
    dex
    dex
    bpl NextDoubleWord
    ldy #2

    ;; Doubles it twice more.
    DoubleAgain:
    ldx SourceLast

    ;; Doubles the next word.
    NextShiftWord:
    rol SourceSignificand,x
    dex
    dex
    bpl NextShiftWord
    dey
    bne DoubleAgain
    ldx SourceLast

    ;; Adds the double.
    NextSumWord:
    lda DestinationSignificand,x
    adc SourceSignificand,x
    sta SourceSignificand,x
    dex
    dex
    bpl NextSumWord
    bcc NextDigit
    jsr AddWord

    ;; Goes on with the next digit.
    NextDigit:
    ldy DigitPlace
    cpy LastDigit
    inc DigitPlace
    bcc AddDigit
    ldy DigitPlace
    bcs CheckDigits

    ;; Adds the digit.
    AddDigit:
    ldy DigitPlace
    sep #%00110000
    .a8
    .i8
    lda [DecimalAddress],y
    rep #%00110000
    .a16
    .i16
    and #$000F
    ldx SourceLast
    clc

    ;; Adds the carry.
    NextCarryWord:
    adc SourceSignificand,x
    sta SourceSignificand,x
    bcc CheckDigits
    lda Zero
    dex
    dex
    bpl NextCarryWord
    jsr AddWord

    ;; Are there more digits?
    CheckDigits:
    cpy LastDigit
    bcc TimesTen
    lda PowerOfTen
    beq HaveInteger
    bmi HaveInteger
    cpy #32
    bcc AnotherZero

    ;; Has the integer. Makes an unpacked number of it.
    HaveInteger:
    lda SourceSignificand
    bne FindExponent
    jmp MakeSpecial

    ;; Finds its exponent.
    FindExponent:
    lda SourceLast
    asl a
    asl a
    asl a
    adc #EXTENDED_EXPONENT_BIAS + 15
    sta SourceExponent
    stz SourceExponent + 2
    bit SourceSignificand
    bmi ScaleIt
    jsr UnpackNumber::ShiftUp

    ;; Multiplies it by the power of ten.
    ScaleIt:
    jsr KeepNumber
    lda PowerOfTen
    sta DigitPlace
    eor #$FFFF
    inc a
    jmp ScaleByTen
.endproc

;; Makes the source longer by a word at the top with 1 in it, for a carry.
;;
;; A number that does not fit gives a NaN, but that is not possible with 28 digits.
;; Uses: A, X
.proc AddWord
    ldx SourceLast
    cpx #26
    bcs TooLong
    inc SourceLast
    inc SourceLast

    ;; Moves the next word down.
    NextWord:
    lda SourceSignificand,x
    sta SourceSignificand + 2,x
    dex
    dex
    bpl NextWord
    lda #1
    sta SourceSignificand
    rts

    ;; The number does not fit. Drops the return address.
    TooLong:
    lda #NAN_DECIMAL
    pla
    jmp MakeSpecial::Nan
.endproc

;; Multiplies the destination by the source.
;; Out: ResultSignificand = the product, before the rounding
.proc MultiplyNumbers
    ;; A word of the source.
    SourceWord = $24

    ;; Half the offset of the product's last word.
    LongestShift = $26

    ldx DestinationKind
    bmi DestinationSpecial
    ldy SourceKind
    bpl Multiply
    iny
    beq MakeZero
    bmi MakeInfinity

    ;; The destination is a zero or an infinity.
    DestinationSpecial:
    ldy SourceKind
    inx
    bmi DestinationInfinity
    iny
    bmi Invalid

    ;; The result is a zero.
    MakeZero:
    jmp MakeSpecial

    ;; Is the source 0?
    DestinationInfinity:
    iny
    beq Invalid

    ;; The result is an infinity.
    MakeInfinity:
    jmp MakeSpecial::Infinity

    ;; Infinity by zero.
    Invalid:
    lda #NAN_MULTIPLY
    jmp MakeSpecial::Nan

    ;; Clears the product.
    Multiply:
.if ROM_VERSION = 3
    ldx Format
    ldy a:FormatRoom,x
    sty LongestLast
.endif
    ldx DestinationLast
    stx ResultLast
    stx LongestShift
    lsr LongestShift

    ;; Clears the next word.
    NextClear:
    stz ResultSignificand,x
    dex
    dex
    bpl NextClear

    ;; Takes the next word of the source.
    NextWord:
    ldx SourceLast
    lda SourceSignificand,x
    sta SourceWord
    ldy #15

    ;; Is its next bit set?
    NextBit:
    lsr SourceWord
    bcc ShiftDown
    clc
    ldx DestinationLast

    ;; Adds the destination.
    NextSumWord:
    lda ResultSignificand,x
    adc DestinationSignificand,x
    sta ResultSignificand,x
    dex
    dex
    bpl NextSumWord

    ;; Moves the product down by a bit.
    ShiftDown:
    lda LongestShift
    ldx Zero

    ;; Moves the next word.
    NextShiftWord:
    ror ResultSignificand,x
    inx
    inx
    dec a
    bpl NextShiftWord
    bcc CountBit
    ldx ResultLast
    cpx LongestLast
    bcc AnotherWord
    lda ResultSignificand,x
    ora #$0001
    bne KeepLastWord

    ;; Keeps the bit that went out in another word.
    AnotherWord:
    inx
    inx
    stx ResultLast
    inc LongestShift
    lda #$8000

    ;; Keeps the last word.
    KeepLastWord:
    sta ResultSignificand,x

    ;; Counts the bit.
    CountBit:
    dey
    bpl NextBit
    dec SourceLast
    dec SourceLast
    bpl NextWord
    clc
    lda DestinationExponent
    adc SourceExponent
    sta ResultExponent
    lda DestinationExponent + 2
    adc SourceExponent + 2
    sta ResultExponent + 2
    lda ResultSignificand
    asl a
    bcs HaveExponent
    ldx ResultLast
    clc

    ;; The product's highest bit is clear: moves it up by a bit.
    NextUp:
    rol ResultSignificand,x
    dex
    dex
    bpl NextUp

    ;; Takes the bias off, which the sum has twice.
    HaveExponent:
    lda ResultExponent
    sbc #EXTENDED_EXPONENT_BIAS - 1
    sta ResultExponent
    lda ResultExponent + 2
    sbc Zero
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
.endproc

;; Moves the result down by the bits in <PowerExponent>. The lowest bit stands for all that goes out.
;; Uses: A, X, Y
.proc ShiftResultDown
    ;; The offset of the last word to keep.
    LastWord = $26

    ;; The bits that go into the highest word.
    HighWord = $28

    ;; Not 0 for bits that went out with a word.
    Rest = $2A

    ;; The count of bits.
    ShiftCount = $BE

    ldx Format
    lda ShiftCount + 2
    bne AllBits
    lda ShiftCount
    bne CheckCount
    rts

    ;; Is it more than the format has?
    CheckCount:
    cmp a:FormatBits,x
    bcc HaveCount

    ;; The most that counts.
    AllBits:
    lda a:FormatBits,x
    sta ShiftCount

    ;; Finds the last word to keep.
    HaveCount:
    ldy a:FormatRoom,x
    cpy ResultLast
    bpl HaveLast
    ldy ResultLast

    ;; Does the bits first. For more than 8 of them it is shorter to move up, and down by a word more.
    HaveLast:
    sty LastWord
    stz HighWord
    lda ShiftCount
    and #$000F
    beq ShiftWords
    cmp #9
    bcc ShiftDown

    ;; Moves the result up by a bit.
    ShiftUp:
    ldx ResultLast
    clc

    ;; Moves the next word.
    NextUp:
    rol ResultSignificand,x
    dex
    dex
    bpl NextUp
    rol HighWord
    inc ShiftCount
    lda ShiftCount
    and #$000F
    bne ShiftUp
    beq ShiftWords

    ;; Moves the result down by a bit.
    ShiftDown:
    ldx Zero
    clc

    ;; Moves the next word.
    NextDown:
    ror ResultSignificand,x
    txa
    eor ResultLast
    beq HaveBit
    inx
    inx
    bne NextDown

    ;; The carry has the bit that goes out.
    HaveBit:
    bcc CountBit
    cpx LastWord
    bpl KeepRest
    inx
    inx
    stx ResultLast
    lda #$8000
    bne KeepLastWord

    ;; Keeps it in the lowest bit.
    KeepRest:
    lda ResultSignificand,x
    ora #$0001

    ;; Keeps the last word.
    KeepLastWord:
    sta ResultSignificand,x

    ;; Counts the bit.
    CountBit:
    dec ShiftCount
    lda ShiftCount
    and #$000F
    bne ShiftDown

    ;; Does the words.
    ShiftWords:
    stz Rest
    lda ShiftCount
    lsr a
    lsr a
    lsr a
    lsr a
    beq HaveShift
    tay

    ;; Moves the result down by a word.
    NextWordShift:
    ldx ResultLast
    cpx LastWord
    bmi Longer
    lda ResultSignificand,x
    beq CountWord
    sta Rest
    bne CountWord

    ;; The result becomes longer.
    Longer:
    inc ResultLast
    inc ResultLast

    ;; Moves the next word.
    NextWord:
    lda ResultSignificand,x
    sta ResultSignificand + 2,x

    ;; Counts the word.
    CountWord:
    dex
    dex
    bpl NextWord
    lda HighWord
    sta ResultSignificand
    stz HighWord
    dey
    bne NextWordShift

    ;; Puts in the bit for what went out.
    HaveShift:
    lda Rest
    beq FindLast
    ldx ResultLast
    lda ResultSignificand,x
    ora #$0001
    sta ResultSignificand,x
    bne Done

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
.endproc
