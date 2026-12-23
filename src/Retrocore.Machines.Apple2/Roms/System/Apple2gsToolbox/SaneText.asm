; retrocore: style=strict
;; SANE's conversions between decimal records and text ($E947-$EF14).

;; SANEDecStr816: converts a decimal record to a string, or a string to a decimal record. The parameters are on the
;; stack: the addresses, and the opword last. It has no exceptions.
;;
;; The opword is 0 for a Pascal string, 1 for the way to a string, and 2 or more for a C string. The Apple Numerics
;; Manual has 2, 3 and 4 for these, and with those numbers every call reads a C string.
;; In: A = the direct page's address
;; Out: carry = clear
.proc SANEDecStr816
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
    pla
    sta SaneReturns
    pla
    sta SaneReturns + 2
    pla
    sta SaneReturns + 4
    plx
    lda a:FinishReturns + 2
    pha
    cpx #1
    bpl NotPascal
    jmp ScanDecimal::PascalString

    ;; Is it the way to a string?
    NotPascal:
    bne CString
    jmp FormatDecimal

    ;; Reads a C string.
    CString:
    jmp ScanDecimal
.endproc

;; Makes a Pascal string of a decimal record, in the style of a decform record. A number that does not fit in
;; <MOST_CHARACTERS> characters gives "?", and so does a record with bad digits.
.proc FormatDecimal
    ;; The decform record's style, in its low byte: 0 is the floating one. The return address passes through here
    ;; first.
    Style = $80

    ;; The digits that the decform record asks for.
    Digits = $81

    ;; The address of the string.
    StringAddress = $82

    ;; The address of the decimal record; later that of the digits, less one. The exponent as a decimal number uses it
    ;; last.
    RecordAddress = $86

    ;; The address of the decform record, before the record's copy.
    DecformAddress = $8A

    ;; The record's sign.
    RecordSign = $8A

    ;; Negative while zeros at the front of an exponent are left out.
    ZerosSkipped = $8B

    ;; The record's exponent.
    RecordExponent = $8C

    ;; The count of the record's digits still to do.
    RecordLength = $8E

    ;; The record's first digit.
    FirstDigit = $8F

    ldx #0

    ;; Takes the next word.
    NextParameter:
    pla
    sta Style,x
    inx
    inx
    cpx #14
    bne NextParameter
    lda Style
    pha
    sep #%00110000
    .a8
    .i8
    ldy #0
    lda [DecformAddress],y
    sta Style
    ldy #2
    lda [DecformAddress],y
    sta Digits
    iny
    lda [DecformAddress],y
    bmi NegativeDigits
    bne PutQuestion
    lda Digits
    bpl ReadRecord
    bmi PutQuestion

    ;; The digits asked for are 0 to 127, or -1 to -128.
    NegativeDigits:
    eor #$FF
    bne PutQuestion
    lda Digits
    bpl PutQuestion

    ;; Copies the start of the record.
    ReadRecord:
    ldy #DECIMAL_LENGTH + 1

    ;; Copies the next byte.
    NextByte:
    lda [RecordAddress],y
    tyx
    sta RecordSign,x
    dey
    bpl NextByte
    lda RecordLength
    beq PutQuestion
    cmp #DECIMAL_MOST_DIGITS + 1
    bcs PutQuestion
    ldy #0
    sec
    lda #'-'
    bit RecordSign
    bne PutSign
    lda Style
    bne FindDigits
    lda #' '

    ;; A negative number has "-". The floating style has a space for a positive one.
    PutSign:
    clc
    iny
    sta [StringAddress],y

    ;; Finds the address of the digits, so that the same index is right for both.
    FindDigits:
    lda #3
    adc RecordAddress
    sta RecordAddress
    bcc CheckFirst
    inc RecordAddress + 1
    bne CheckFirst
    inc RecordAddress + 2
    bne CheckFirst
    inc RecordAddress + 3

    ;; Looks at the first digit.
    CheckFirst:
    lda FirstDigit
    cmp #'?'
    beq PutQuestion
    cmp #'0'
    bne CheckLetter
    ldx #0
    stx RecordExponent
    stx RecordExponent + 1
    inx
    stx RecordLength
    bne Number

    ;; Is it an infinity or a NaN?
    CheckLetter:
    and #~LOWER_CASE_BIT & $FF
    cmp #'N'
    beq GoNan
    cmp #'I'
    bne Number
    lda #'I'
    iny
    sta [StringAddress],y
    lda #'N'
    iny
    sta [StringAddress],y
    lda #'F'
    iny
    sta [StringAddress],y
    bne EndInfinity

    ;; The string is "?".
    PutQuestion:
    lda #'?'
    ldy #1
    sta [StringAddress],y
    tya
    dey

    ;; Puts the length, and returns.
    PutLength:
    sta [StringAddress],y
    rep #%00110000
    .a16
    .i16
    rts

    ;; Has the length.
    EndInfinity:
    .a8
    .i8
    tya
    ldy #0
    beq PutLength

    ;; Is the style floating?
    Number:
    ldx Style
    bne FixedNumber
    iny
    lda [RecordAddress],y
    sta [StringAddress],y
    dec RecordLength
    lda Digits
    cmp #2
    bpl PutPoint
    lda #1
    sta Digits
    ldx RecordLength
    beq CheckZeros

    ;; Puts the point.
    PutPoint:
    lda #'.'
    iny
    sta [StringAddress],y
    ldx RecordLength
    beq CheckZeros

    ;; Puts the next digit.
    NextDigit:
    lda [RecordAddress],y
    iny
    sta [StringAddress],y
    dex
    bne NextDigit

    ;; Are there digits to add?
    CheckZeros:
    lda #$FF
    eor RecordLength
    bmi GoZeros

    ;; The string is too long.
    TooLong:
    clc
    bcc PutQuestion

    ;; It is a NaN.
    GoNan:
    beq GoToNan

    ;; The exponent has to fit in a byte.
    FixedNumber:
    lda RecordExponent + 1
    bmi NegativeExponent
    bne PutQuestion
    lda RecordExponent
    bpl HaveExponent
    bmi PutQuestion

    ;; It is negative.
    NegativeExponent:
    eor #$FF
    bne PutQuestion
    lda RecordExponent
    bpl PutQuestion

    ;; Finds the count of digits before the point.
    HaveExponent:
    lda RecordExponent
    clc
    adc RecordLength
    bvs PutQuestion
    tax
    bmi SmallNumber
    beq SmallNumber
    lda RecordExponent
    clc
    bpl LargeNumber
    adc RecordLength

    ;; Puts the next digit before the point.
    NextWholeDigit:
    iny
    lda [RecordAddress],y
    sta [StringAddress],y
    dex
    bne NextWholeDigit
    lda #'.'
    iny
    sta [StringAddress],y
    ldx RecordExponent

    ;; Puts the next digit after the point.
    NextFractionDigit:
    lda [RecordAddress],y
    iny
    sta [StringAddress],y
    inx
    bmi NextFractionDigit
    bpl AddZeros

    ;; All digits are before the point.
    LargeNumber:
    ldx RecordLength

    ;; Puts the next digit.
    NextLargeDigit:
    iny
    lda [RecordAddress],y
    sta [StringAddress],y
    dex
    bne NextLargeDigit
    tya
    adc RecordExponent
    bvs TooLong
    cmp #MOST_CHARACTERS + 1
    bpl TooLong
    ldx RecordExponent
    beq CheckPoint
    lda #'0'

    ;; Puts a zero for the exponent.
    NextZero:
    iny
    sta [StringAddress],y
    dex
    bne NextZero
    stx RecordExponent

    ;; Are there digits after the point?
    CheckPoint:
    cpx Digits
    bpl AddZeros
    cpy #MOST_CHARACTERS
    bcs Question
    lda #'.'
    iny
    sta [StringAddress],y
    bne AddZeros

    ;; Adds zeros.
    GoZeros:
    bmi FindZeros

    ;; It is a NaN.
    GoToNan:
    beq Nan

    ;; All digits are after the point: starts with "0.".
    SmallNumber:
    dex
    txa
    inx
    clc
    adc RecordAddress
    sta RecordAddress
    lda #$FF
    adc RecordAddress + 1
    sta RecordAddress + 1
    lda #'0'
    iny
    sta [StringAddress],y
    lda #'.'
    iny
    sta [StringAddress],y
    txa
    beq PutSmallDigits
    lda #'0'

    ;; Puts a zero before the digits.
    NextFrontZero:
    iny
    cpy #MOST_CHARACTERS + 1
    bcs Question
    sta [StringAddress],y
    inx
    bne NextFrontZero

    ;; Puts the digits.
    PutSmallDigits:
    tya
    clc
    adc RecordLength
    cmp #MOST_CHARACTERS + 1
    bpl Question
    ldx RecordLength

    ;; Puts the next digit.
    NextSmallDigit:
    lda [RecordAddress],y
    iny
    sta [StringAddress],y
    dex
    bne NextSmallDigit

    ;; The digits after the point that the record does not have.
    AddZeros:
    lda RecordExponent

    ;; Finds their count.
    FindZeros:
    clc
    adc Digits
    bvs Question
    bmi CheckStyle
    beq CheckStyle
    tax
    sty Digits
    clc
    adc Digits
    cmp #MOST_CHARACTERS + 1
    bpl Question
    lda #'0'

    ;; Puts another zero.
    NextEndZero:
    iny
    sta [StringAddress],y
    dex
    bne NextEndZero

    ;; The floating style has an exponent too.
    CheckStyle:
    ldx Style
    beq PutExponent

    ;; Puts the length, and returns.
    EndString:
    tya
    ldy #0
    sta [StringAddress],y
    rep #%00110000
    .a16
    .i16
    rts

    ;; The string is "?".
    Question:
    .a8
    .i8
    lda #'?'
    ldy #1
    sta [StringAddress],y

    ; Never 0.
    bne EndString

    ;; Puts "NAN(", and the code from the digits after it.
    Nan:
    sta FirstDigit
    iny
    sta [StringAddress],y
    lda #'A'
    iny
    sta [StringAddress],y
    sty ZerosSkipped
    lda #'N'
    iny
    sta [StringAddress],y
    lda #'('
    iny
    sta [StringAddress],y
    sty Digits
    iny
    iny
    iny
    lda #')'
    iny
    sta [StringAddress],y
    tya
    ldy #0
    sta [StringAddress],y
    tya
    ldy ZerosSkipped
    ldx RecordLength
    cpx #6
    bcc NextCodeDigit
    ldx #5

    ;; Gets the next hexadecimal digit of the code.
    NextCodeDigit:
    dex
    beq HaveCode
    asl a
    asl a
    asl a
    asl a
    sta RecordExponent
    lda [RecordAddress],y
    cmp #'@'
    bcc HaveCodeDigit
    adc #'A' - '0' - 9

    ;; Has the digit.
    HaveCodeDigit:
    and #$0F
    ora RecordExponent
    iny
    bne NextCodeDigit

    ;; The code has three digits at least.
    HaveCode:
    sta RecordExponent
    lda #$FC
    bne MakeDecimal

    ;; Puts "e", the sign and the exponent.
    PutExponent:
    cpy #MOST_CHARACTERS + 4

    ;; Is there room?
    CheckPlace:
    bcs Question
    lda #'e'
    iny
    sta [StringAddress],y
    lda RecordLength
    adc RecordExponent
    sta RecordExponent
    txa
    adc RecordExponent + 1
    sta RecordExponent + 1
    bvs Question
    bmi NegativePower
    lda #'+'
    bne PutPowerSign

    ;; Makes the exponent positive.
    NegativePower:
    sec
    txa
    sbc RecordExponent
    sta RecordExponent
    txa
    sbc RecordExponent + 1
    sta RecordExponent + 1
    lda #'-'

    ;; Puts its sign.
    PutPowerSign:
    iny
    sta [StringAddress],y
    lda #$FA
    inx
    sty Digits

    ;; Makes a decimal number of it.
    MakeDecimal:
    sta ZerosSkipped
    lda #0
    sta RecordAddress
    sta RecordAddress + 1
    sta RecordAddress + 2
    sed

    ;; Takes the next byte.
    NextPowerByte:
    ldy #8

    ;; Doubles the decimal number, and adds the next bit.
    NextPowerBit:
    asl RecordExponent,x
    lda RecordAddress
    adc RecordAddress
    sta RecordAddress
    lda RecordAddress + 1
    adc RecordAddress + 1
    sta RecordAddress + 1
    lda RecordAddress + 2
    adc RecordAddress + 2
    sta RecordAddress + 2
    dey
    bne NextPowerBit
    dex
    bpl NextPowerByte
    cld
    ldy Digits
    ldx #2

    ;; Puts the next two digits.
    NextPair:
    lda RecordAddress,x
    lsr a
    lsr a
    lsr a
    lsr a
    beq HighDigit
    sta ZerosSkipped

    ;; Is it a zero at the front?
    HighDigit:
    inc ZerosSkipped
    bmi LowDigit
    ora #'0'
    iny
    cpy #MOST_CHARACTERS + 1

    ;; Is there room?
    CheckRoom:
    bcs CheckPlace
    sta [StringAddress],y

    ;; Takes the lower digit.
    LowDigit:
    lda RecordAddress,x
    and #$0F
    beq CheckLowDigit
    sta ZerosSkipped

    ;; Is it a zero at the front?
    CheckLowDigit:
    inc ZerosSkipped
    bmi CountPair
    ora #'0'
    iny
    cpy #MOST_CHARACTERS + 1
    bcs CheckRoom
    sta [StringAddress],y

    ;; Counts the pair.
    CountPair:
    dex
    bpl NextPair
    lda FirstDigit
    cmp #'N'
    beq Done
    tya
    ldy #0
    sta [StringAddress],y

    ;; Returns.
    Done:
    rep #%00110000
    .a16
    .i16
    rts
.endproc

;; Reads a number at an index into a string, and makes a decimal record of it. The index goes behind the number, or
;; stays without one, but a Pascal string's loses its high byte when it is above 255.
;;
;; The routine for the next character takes return addresses off the stack at the string's end, and ends the scan.
.proc ScanDecimal
    ;; The address of the flag for a string that is a number, or the start of one.
    ValidAddress = $80

    ;; The address of the decimal record.
    RecordAddress = $84

    ;; The address of the index.
    IndexAddress = $88

    ;; The address of the string.
    StringAddress = $8C

    ;; The address of the count of digits in the record.
    LengthAddress = $90

    ;; The index of the next character.
    ScanIndex = $A0

    ;; The index of the last place where a number ended, or $FFFF while every place is good.
    GoodIndex = $A2

    ;; The length of a Pascal string.
    StringLength = $A4

    ;; The code of a NaN.
    CodeRead = $A5

    ;; Not 0 after a digit.
    HaveDigit = $A6

    ;; 1 when the string ended before anything wrong.
    IsValid = $A7

    ;; Not 0 for a negative exponent.
    ExponentIsNegative = $A8

    ;; The bytes of return addresses to take off at the string's end.
    BytesToDrop = $A9

    ;; The count of digits in the record.
    DigitsKept = $AA

    ;; The exponent in the string.
    ExponentRead = $AB

    ;; What the place of the point and the digits left out add to the exponent.
    PointMoves = $AD

    ;; A part of a number in work.
    ReadPart = $AF

    ;; Not 0 for a Pascal string.
    IsPascalString = $B0

    ldx #0
    jmp HaveKind

    ;; The string has its length in front.
    PascalString:
    ldx #1

    ;; Takes the parameters.
    HaveKind:
    stx IsPascalString
    ply
    ldx #0

    ;; Takes the next word.
    NextParameter:
    pla
    sta ValidAddress,x
    inx
    inx
    cpx #16
    bcc NextParameter
    phy
    ldx #16

    ;; Clears the next word of the variables.
    NextClear:
    dex
    dex
    stz ScanIndex,x
    bne NextClear
    txy
    sep #%00110000
    .a8
    .i8
    lda [IndexAddress],y
    sta ScanIndex
    sta GoodIndex
    ldx IsPascalString
    beq CIndex
    lda [StringAddress],y
    sta StringLength
    iny
    lda [IndexAddress],y
    beq HaveIndex
    jmp PutIndex

    ;; A C string can be longer: adds the index's high byte to the address.
    CIndex:
    iny
    lda [IndexAddress],y
    sta ScanIndex + 1
    sta GoodIndex + 1
    clc
    adc StringAddress + 1
    sta StringAddress + 1

    ;; Finds the place for the digits, and starts with a NaN.
    HaveIndex:
    clc
    lda RecordAddress
    adc #DECIMAL_LENGTH
    sta LengthAddress
    lda RecordAddress + 1
    adc #0
    sta LengthAddress + 1
    lda RecordAddress + 2
    adc #0
    sta LengthAddress + 2
    lda RecordAddress + 3
    adc #0
    sta LengthAddress + 3
    ldy #10 - 1

    ;; Copies the next byte.
    NextRecordByte:
    lda a:NanRecord,y
    sta [RecordAddress],y
    dey
    bpl NextRecordByte

    ;; Skips spaces and tabs.
    SkipSpace:
    jsr NextCharacter
    cmp #' '
    beq SkipSpace
    cmp #9
    beq SkipSpace
    cmp #'+'
    beq AfterSign
    cmp #'-'
    bne CheckZero
    lda #1
    ldy #0
    sta [RecordAddress],y
    tya
    iny
    sta [RecordAddress],y

    ;; Gets the character after the sign.
    AfterSign:
    jsr NextCharacter

    ;; Drops zeros in front.
    CheckZero:
    cmp #'0'
    bcc CheckPoint

    ;; It is not "0", or this is one more.
    NotZero:
    bne CheckNine
    sec
    rol HaveDigit
    jsr MarkGood
    jsr NextCharacter
    bcs NotZero

    ;; Is it a point?
    CheckPoint:
    cmp #'.'
    beq AfterPoint
    lda HaveDigit
    beq NoNumber
    jmp BackUp

    ;; There is no number.
    NoNumber:
    jmp GoBack

    ;; Is it a digit?
    CheckNine:
    cmp #'9' + 1
    bcc IntegerDigits
    ldy HaveDigit
    bne GoExponent
    jmp Letters

    ;; Is it an exponent?
    GoExponent:
    jmp CheckExponent

    ;; Takes digits before the point.
    IntegerDigits:
    jsr MarkGood

    ;; Takes the next digit.
    NextInteger:
    jsr KeepDigit
    bcc AfterInteger
    cmp #'9' + 1
    bcc NextInteger

    ;; Is it a point?
    AfterInteger:
    cmp #'.'
    bne GoExponent
    jsr NextCharacter
    bcs GoFraction
    jmp BackUp

    ;; Takes the digits after the point.
    GoFraction:
    jmp CheckFraction

    ;; Puts the digit in the record. One that has no room there counts for the exponent.
    KeepDigit:
    ldy DigitsKept
    cpy #DECIMAL_MOST_DIGITS
    bcs NoRoom
    iny
    sty DigitsKept
    sta [LengthAddress],y
    bne NextCharacter

    ;; There is no room.
    NoRoom:
    inc PointMoves
    bne NextCharacter
    inc PointMoves + 1

    ;; Gets the next character, with the carry clear for one below "0".
    NextCharacter:
    lda #2

    ;; Gets it, with the bytes of return addresses in A.
    GetCharacter:
    sta BytesToDrop
    jsr CheckEnd
    bcc EndOfString
    ldy ScanIndex
    lda [StringAddress],y
    inc ScanIndex
    bne HaveCharacter
    inc ScanIndex + 1
    inc StringAddress + 1

    ;; Compares it with "0".
    HaveCharacter:
    cmp #'0'
    rts

    ;; The string has ended.
    EndOfString:
    inc IsValid
    ldy BytesToDrop

    ;; Drops a byte of a return address.
    NextDrop:
    pla
    dey
    bne NextDrop
    ldy GoodIndex + 1
    bmi GoFinish
    jmp GoBack

    ;; Ends the scan.
    GoFinish:
    jmp Finish

    ;; Counts zeros after the point.
    AfterPoint:
    jsr NextCharacter
    beq FractionZero
    bcc NoFraction
    cmp #'9' + 1
    bcc FractionDigits

    ;; There is no digit after the point.
    NoFraction:
    ldx HaveDigit
    bne CheckExponent
    jmp GoBack

    ; Nothing runs this.
    jmp BackUp

    ;; A zero after the point, with no other digit yet.
    FractionZero:
    sec
    rol HaveDigit
    jsr MarkGood
    ldx PointMoves
    bne CountZero
    dec PointMoves + 1

    ;; Counts it.
    CountZero:
    dec PointMoves

    ; Never 0 before 256 zeros.
    bne AfterPoint

    ;; Takes digits after the point.
    FractionDigits:
    jsr MarkGood
    ldx PointMoves
    bne CountDigit
    dec PointMoves + 1

    ;; Counts it.
    CountDigit:
    dec PointMoves
    jsr KeepDigit
    bcs CheckFraction
    jmp BackUp

    ;; Is it a digit?
    CheckFraction:
    cmp #'9' + 1
    bcc FractionDigits

    ;; Is it an "E"? The number is good up to here.
    CheckExponent:
    jsr KeepPlace
    ldx GoodIndex
    bne KeepIndex
    dec GoodIndex + 1

    ;; Goes back by a character.
    KeepIndex:
    dec GoodIndex
    cmp #'E'
    beq ExponentSign
    cmp #'e'
    bne EndExponent

    ;; Gets the exponent's sign.
    ExponentSign:
    jsr NextCharacter
    cmp #'+'
    beq NextExponent
    cmp #'-'
    bne CheckExponentDigit
    inc ExponentIsNegative

    ;; Gets the next digit of the exponent.
    NextExponent:
    jsr NextCharacter

    ;; Is it a digit?
    CheckExponentDigit:
    cmp #'0'
    bcc EndExponent
    cmp #'9' + 1
    bcs EndExponent
    jsr MarkGood
    and #$0F
    tax
    asl ExponentRead
    rol ExponentRead + 1
    lda ExponentRead + 1
    sta ReadPart
    lda ExponentRead
    asl a
    rol ReadPart
    asl a
    rol ReadPart
    adc ExponentRead
    sta ExponentRead
    lda ReadPart
    adc ExponentRead + 1
    sta ExponentRead + 1
    clc
    txa
    adc ExponentRead
    sta ExponentRead
    bcc LimitExponent
    inc ExponentRead + 1

    ;; Keeps the exponent small enough for a word.
    LimitExponent:
    lda #$14
    cmp ExponentRead + 1
    bcs GoNext
    sta ExponentRead + 1

    ;; Goes on with the next one.
    GoNext:
    jmp NextExponent

    ;; The exponent ends. Without a digit in it, goes back to the last good place.
    EndExponent:
    ldy GoodIndex + 1
    bmi BackUp
    jmp GoBack

    ;; Goes back by a character.
    BackUp:
    ldx ScanIndex
    bne HaveBack
    dec ScanIndex + 1

    ;; Has the index.
    HaveBack:
    dec ScanIndex

    ;; Puts the count of digits and the exponent in the record.
    Finish:
    ldy #0
    lda DigitsKept
    bne PutExponent
    lda HaveDigit
    beq PutIndex
    lda #1
    sta [LengthAddress],y
    iny
    lda #'0'
    sta [LengthAddress],y

    ; Never 0.
    bne PutIndex

    ;; Gives the exponent its sign.
    PutExponent:
    sta [LengthAddress],y
    lda ExponentIsNegative
    beq AddMoves
    sec
    lda #0
    sbc ExponentRead
    sta ExponentRead
    lda #0
    sbc ExponentRead + 1
    sta ExponentRead + 1

    ;; Adds the moves of the point.
    AddMoves:
    ldy #DECIMAL_EXPONENT
    clc
    lda ExponentRead
    adc PointMoves
    sta [RecordAddress],y
    iny
    lda ExponentRead + 1
    adc PointMoves + 1
    sta [RecordAddress],y

    ;; Puts the index and the flag in their places, and returns.
    PutIndex:
    ldy #0
    lda ScanIndex
    sta [IndexAddress],y
    lda IsValid
    sta [ValidAddress],y
    tya
    iny
    sta [ValidAddress],y
    lda ScanIndex + 1
    sta [IndexAddress],y
    rep #%00110000
    .a16
    .i16
    rts

    ;; Goes back by a character: is it "INF" or "NAN"?
    Letters:
    .a8
    .i8
    ldx ScanIndex
    bne HaveLetter
    dec ScanIndex + 1

    ;; Gets the first letter.
    HaveLetter:
    dec ScanIndex
    jsr NextLetter
    cmp #'I'
    bne CheckNan
    jmp CheckInfinity

    ;; Is it "NAN"?
    CheckNan:
    cmp #'N'
    bne GoBack
    jsr NextLetter
    cmp #'A'
    bne GoBack
    jsr NextLetter
    cmp #'N'
    bne GoBack
    ldy #2
    lda #'4'
    sta [LengthAddress],y
    lda #'0'
    iny
    iny
    sta [LengthAddress],y
    iny
    sta [LengthAddress],y
    jsr KeepPlace
    jsr NextCharacter
    cmp #'('
    bne GoBack

    ;; Gets the next digit of the code.
    NextCode:
    jsr NextCharacter
    bcc EndCode
    cmp #'9' + 1
    bcs GoBack
    and #$0F
    sta ReadPart
    asl CodeRead
    lda CodeRead
    asl a
    asl a
    clc
    adc CodeRead
    clc
    adc ReadPart
    sta CodeRead
    jmp NextCode

    ; Nothing runs this.
    jsr NextCharacter

    ;; Is it ")"?
    EndCode:
    cmp #')'
    bne GoBack
    lda CodeRead
    lsr a
    lsr a
    lsr a
    lsr a
    jsr HexDigit
    ldy #4
    sta [LengthAddress],y
    lda CodeRead
    and #$0F
    jsr HexDigit
    iny
    sta [LengthAddress],y
    bne AfterWord

    ;; Goes back to the last good place.
    GoBack:
    ldx GoodIndex
    stx ScanIndex
    ldx GoodIndex + 1
    stx ScanIndex + 1
    jmp Finish

    ;; Is it "INF"?
    CheckInfinity:
    jsr NextLetter
    cmp #'N'
    bne GoBack
    jsr NextLetter
    cmp #'F'
    bne GoBack
    ldy #0
    lda #1
    sta [LengthAddress],y
    lda #'I'
    iny
    sta [LengthAddress],y

    ;; Has the string ended?
    AfterWord:
    jsr MarkGood
    jsr CheckEnd
    bcs GoPutIndex
    inc IsValid

    ;; Ends the scan.
    GoPutIndex:
    jmp PutIndex

    ;; Gets the next letter in upper case.
    NextLetter:
    lda #4
    jsr GetCharacter
    cmp #'a'
    bcc HaveUpper
    cmp #'z' + 1
    bcs HaveUpper
    and #~LOWER_CASE_BIT & $FF

    ;; Has the letter.
    HaveUpper:
    rts

    ;; Makes a hexadecimal digit of the number in A.
    HexDigit:
    cmp #10
    bcc HaveValue
    adc #'A' - '9' - 2

    ;; Makes it ASCII.
    HaveValue:
    adc #'0'
    rts

    ;; Every place is good.
    MarkGood:
    ldx #$FF
    stx GoodIndex
    stx GoodIndex + 1
    rts

    ;; Keeps the index as the last good one.
    KeepPlace:
    ldx ScanIndex
    stx GoodIndex
    ldx ScanIndex + 1
    stx GoodIndex + 1
    rts

    ;; Clears the carry at the string's end.
    CheckEnd:
    ldx IsPascalString
    beq CheckNull
    ldx StringLength
    cpx ScanIndex
    rts

    ;; A C string ends with a zero.
    CheckNull:
    sec
    ldy ScanIndex
    lda [StringAddress],y
    bne Done
    clc

    ;; Returns.
    Done:
    rts
.endproc
.a16
.i16

;; The decimal record before a number is found: a NaN with the code of a bad text.
NanRecord:
    .word 0, 0
    .byte 5, "N0011"
