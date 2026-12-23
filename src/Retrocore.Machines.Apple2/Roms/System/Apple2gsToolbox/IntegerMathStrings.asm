; retrocore: style=strict
;; The Integer Math Tool Set's calls that make text of a number, and a number of text ($CF1B-$D2BA).

;; Int2Hex: writes an integer in hexadecimal, with zeros in front up to the text's length. The function takes the low
;; byte of the length.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
.proc Int2Hex
    ;; What is left of the number.
    Rest = $01

    ;; The text's length.
    Length = $0D

    ;; The text's address.
    TextAddress = $0F

    ;; The number.
    Number = $13

    phd
    pea 0
    pea 0
    tsc
    tcd
    lda Number
    sta Rest
    jsr WriteHex
    pla
    pla
    cpx #0
    bne Fail
    jmp Return8::PullPage

    ;; Ends with the error in X.
    Fail:
    jmp Return8::PullPageWithError
.endproc

;; Long2Hex: writes a 32-bit integer in hexadecimal, with zeros in front up to the text's length. The function takes
;; the low byte of the length.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
.proc Long2Hex
    ;; What is left of the number.
    Rest = $01

    ;; The text's length.
    Length = $0D

    ;; The text's address.
    TextAddress = $0F

    ;; The number.
    Number = $13

    phd
    pea 0
    pea 0
    tsc
    tcd
    lda Number
    sta Rest
    lda Number + 2
    sta Rest + 2
    jsr WriteHex
    pla
    pla
    cpx #0
    bne Fail
    jmp Return10::PullPage

    ;; Ends with the error in X.
    Fail:
    jmp Return10::PullPageWithError
.endproc

;; Writes the number in the frame of <Int2Hex> or <Long2Hex>, from the last digit on.
;; Out: X = 0 or <ERROR_TEXT_TOO_SHORT>
.proc WriteHex
    ldy Int2Hex::Length

    ;; Writes the next digit.
    NextDigit:
    dey
    bmi Written
    lda Int2Hex::Rest
    and #$000F
    jsr MakeHexDigit
    sep #%00110000
    .a8
    .i8
    sta [Int2Hex::TextAddress],y
    rep #%00110000
    .a16
    .i16
    ldx #4

    ;; Takes it off the number.
    ShiftNumber:
    lsr Int2Hex::Rest + 2
    ror Int2Hex::Rest
    dex
    bne ShiftNumber
    bra NextDigit

    ;; The text is full.
    Written:
    lda Int2Hex::Rest
    ora Int2Hex::Rest + 2
    bne TooShort
    ldx #0
    rts

    ;; There are digits left.
    TooShort:
    ldx #ERROR_TEXT_TOO_SHORT
    rts
.endproc

;; Makes the character of a digit.
;; In: A = the digit, 0 to 15
;; Out: A = the character
.proc MakeHexDigit
    cmp #10
    bcc HaveOffset
    clc
    adc #LETTER_OFFSET

    ;; Adds the code of "0".
    HaveOffset:
    adc #'0'
    rts
.endproc

;; Hex2Int: reads an integer from text in hexadecimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
.proc Hex2Int
    ;; The number.
    Value = $01

    ;; A digit, and then the error.
    Digit = $05

    ;; The text's length.
    Length = $0F

    ;; The text's address.
    TextAddress = $11

    ;; The caller's result.
    Result = $15

    phd
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    jsr ReadHex
    pla
    sta Result
    pla
    bne Overflow
    plx
    bne Fail
    jmp Return6::PullPage

    ;; The number does not fit.
    Overflow:
    ldx #ERROR_NUMBER_OVERFLOW
    pla

    ;; Ends with the error in X.
    Fail:
    jmp Return6::PullPageWithError
.endproc

;; Hex2Long: reads a 32-bit integer from text in hexadecimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
.proc Hex2Long
    ;; The number.
    Value = $01

    ;; A digit, and then the error.
    Digit = $05

    ;; The text's length.
    Length = $0F

    ;; The text's address.
    TextAddress = $11

    ;; The caller's result.
    Result = $15

    phd
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    jsr ReadHex
    pla
    sta Result
    pla
    sta Result + 2
    plx
    bne Fail
    jmp Return6::PullPage

    ;; Ends with the error in X.
    Fail:
    jmp Return6::PullPageWithError
.endproc

;; Reads the text of <Hex2Int> or <Hex2Long>.
;; Out: X = 0 or the error, which is in the frame too
;; Entry:
;;   Finish = ends with the error in X
.proc ReadHex
    ldy #0
    ldx #0
    dey

    ;; Looks for the first digit.
    SkipSpace:
    iny
    cpy Hex2Int::Length
    bcs Finish
    lda [Hex2Int::TextAddress],y
    and #$7F
    cmp #' '
    beq SkipSpace

    ;; Adds the next digit.
    NextDigit:
    cpy Hex2Int::Length
    bcs CheckOverflow
    lda [Hex2Int::TextAddress],y
    and #$7F
    jsr TakeHexDigit
    sta Hex2Int::Digit
    lda Hex2Int::Value + 2
    cmp #$1000
    bcc AddDigit
    inx

    ;; Shifts the number up for it. X counts the times that it was too large.
    AddDigit:
    asl Hex2Int::Value
    rol Hex2Int::Value + 2
    asl Hex2Int::Value
    rol Hex2Int::Value + 2
    asl Hex2Int::Value
    rol Hex2Int::Value + 2
    asl Hex2Int::Value
    rol Hex2Int::Value + 2
    lda Hex2Int::Value
    ora Hex2Int::Digit
    sta Hex2Int::Value
    iny
    bra NextDigit

    ;; The text ends.
    CheckOverflow:
    cpx #0
    beq Finish
    ldx #ERROR_NUMBER_OVERFLOW

    ;; Sets the error.
    Finish:
    stx Hex2Int::Digit
    rts
.endproc

;; Makes the number of a digit. For another character it drops its return address, and ends <ReadHex> with
;; <ERROR_BAD_CHARACTER>.
;; In: A = the character
;; Out: A = the number
.proc TakeHexDigit
    cmp #'9' + 1
    bcc CheckDigit
    cmp #'F' + 1
    bcc CheckLetter
    cmp #'f' + 1
    bcs BadCharacter
    sec
    sbc #'a' - 'A'

    ;; It is not a small letter.
    CheckLetter:
    cmp #'A'
    bcc BadCharacter
    sbc #LETTER_OFFSET

    ;; Takes the code of "0" off.
    CheckDigit:
    sec
    sbc #'0'
    bcc BadCharacter
    rts

    ;; It is not a digit.
    BadCharacter:
    pla
    ldx #ERROR_BAD_CHARACTER
    jmp ReadHex::Finish
.endproc

;; Int2Dec: writes an integer in decimal, at the right of a text, with spaces before it.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
.proc Int2Dec
    ;; What is left of the number, and then the quotient.
    Rest = $01

    ;; The remainder.
    Digit = $05

    ;; Not 0 for a number with a sign.
    IsSigned = $0F

    ;; The text's length.
    Length = $11

    ;; The text's address.
    TextAddress = $13

    ;; The number.
    Number = $17

    phd
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    ldy Length
    lda Number
    sta Rest
    bpl NextDigit
    lda IsSigned
    beq NextDigit
    sec
    lda #0
    sbc Rest
    sta Rest

    ;; Divides by 10 for the next digit, from the last one on.
    NextDigit:
    dey
    bmi Fail
    stz Digit
    ldx #16
    clc

    ;; Takes the next bit of the quotient.
    NextBit:
    rol Rest
    rol Digit
    sec
    lda Digit
    sbc #10
    bcc CountBit
    sta Digit

    ;; Goes on with the next bit.
    CountBit:
    dex
    bne NextBit
    rol Rest
    lda Digit
    clc
    adc #'0'
    sep #%00110000
    .a8
    .i8
    sta [TextAddress],y
    rep #%00110000
    .a16
    .i16
    lda Rest
    bne NextDigit
    lda IsSigned
    beq FillUp
    lda Number
    bpl FillUp
    dey
    bmi Fail
    lda #'-'
    sep #%00110000
    .a8
    .i8
    sta [TextAddress],y
    rep #%00110000

    ;; Puts spaces before the number.
    FillUp:
    .a16
    .i16
    dey
    bmi Good
    sep #%00110000

    ;; Writes a space.
    NextSpace:
    .a8
    .i8
    lda #' '
    sta [TextAddress],y
    dey
    bpl NextSpace
    rep #%00110000

    ;; Ends without an error.
    Good:
    .a16
    .i16
    pla
    pla
    pla
    jmp Return10::PullPage

    ;; The text is too short.
    Fail:
    ldx #ERROR_TEXT_TOO_SHORT
    pla
    pla
    pla
    jmp Return10::PullPageWithError
.endproc

;; Long2Dec: writes a 32-bit integer in decimal, at the right of a text, with spaces before it.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
.proc Long2Dec
    ;; What is left of the number, and then the quotient.
    Rest = $01

    ;; The remainder.
    Digit = $05

    ;; Not 0 for a number with a sign.
    IsSigned = $0F

    ;; The text's length.
    Length = $11

    ;; The text's address.
    TextAddress = $13

    ;; The number.
    Number = $17

    phd
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    ldy Length
    lda Number
    sta Rest
    lda Number + 2
    sta Rest + 2
    bpl NextDigit
    lda IsSigned
    beq NextDigit
    sec
    lda #0
    sbc Rest
    sta Rest
    lda #0
    sbc Rest + 2
    sta Rest + 2

    ;; Divides by 10 for the next digit, from the last one on.
    NextDigit:
    dey
    bmi Fail
    stz Digit
    ldx #32
    clc

    ;; Takes the next bit of the quotient.
    NextBit:
    rol Rest
    rol Rest + 2
    rol Digit
    sec
    lda Digit
    sbc #10
    bcc CountBit
    sta Digit

    ;; Goes on with the next bit.
    CountBit:
    dex
    bne NextBit
    rol Rest
    rol Rest + 2
    lda Digit
    clc
    adc #'0'
    sep #%00110000
    .a8
    .i8
    sta [TextAddress],y
    rep #%00110000
    .a16
    .i16

.if ROM_VERSION = 3
    lda Rest
    ora Rest + 2
.else
    ; A bug of Apple's: this leaves the highest byte out, so a quotient of $01000000 or another multiple of it ends
    ; the number. 167,772,160 gives "0".
    lda Rest
    ora Rest + 1
.endif
    bne NextDigit
    lda IsSigned
    beq FillUp
    lda Number + 2
    bpl FillUp
    dey
    bmi Fail
    lda #'-'
    sep #%00110000
    .a8
    .i8
    sta [TextAddress],y
    rep #%00110000

    ;; Puts spaces before the number.
    FillUp:
    .a16
    .i16
    dey
    bmi Good
    sep #%00110000

    ;; Writes a space.
    NextSpace:
    .a8
    .i8
    lda #' '
    sta [TextAddress],y
    dey
    bpl NextSpace
    rep #%00110000

    ;; Ends without an error.
    Good:
    .a16
    .i16
    pla
    pla
    pla
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + Return12::PullPage
.else
    jmp Return12::PullPage
.endif

    ;; The text is too short.
    Fail:
    ldx #ERROR_TEXT_TOO_SHORT
    pla
    pla
    pla
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + Return12::PullPageWithError
.else
    jmp Return12::PullPageWithError
.endif
.endproc

;; Dec2Int: reads an integer from text in decimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
.proc Dec2Int
    ;; The number.
    Value = $01

    ;; A digit, and then the error.
    Digit = $05

    ;; Not 0 for a number that can have a sign.
    IsSigned = $0F

    ;; The text's length.
    Length = $11

    ;; The text's address.
    TextAddress = $13

    ;; The caller's result.
    Result = $17

    phd
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    jsr ReadDecimal
    pla
    sta Result
    pla
    bne Overflow
    lda IsSigned
    beq SetSign
    lda Result

    ; The lowest number fits.
    cmp #$8000
    bne CheckTop
    cpy #0
    bne SetSign

    ;; A number with a sign has bit 15 clear.
    CheckTop:
    asl a
    bcs Overflow

    ;; Gives the number its sign.
    SetSign:
    plx
    bne Fail
    tya
    beq Good
    sec
    lda #0
    sbc Result
    sta Result

    ;; Ends without an error.
    Good:
    jmp Return8::PullPage

    ;; The number does not fit.
    Overflow:
    ldx #ERROR_NUMBER_OVERFLOW
    pla

    ;; Ends with the error in X.
    Fail:
    jmp Return8::PullPageWithError
.endproc

;; Dec2Long: reads a 32-bit integer from text in decimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
.proc Dec2Long
    ;; The number.
    Value = $01

    ;; A digit, and then the error.
    Digit = $05

    ;; Not 0 for a number that can have a sign.
    IsSigned = $0F

    ;; The text's length.
    Length = $11

    ;; The text's address.
    TextAddress = $13

    ;; The caller's result.
    Result = $17

    phd
    pea 0
    pea 0
    pea 0
    tsc
    tcd
    jsr ReadDecimal
    pla
    sta Result
    pla
    sta Result + 2
    lda IsSigned
    beq SetSign
    lda Result + 2

    ; The lowest number fits.
    cmp #$8000
    bne CheckTop
    lda Result
    bne CheckTop
    cpy #0
    bne SetSign

    ;; A number with a sign has bit 31 clear.
    CheckTop:
    lda Result + 2
    asl a
    bcs Overflow

    ;; Gives the number its sign.
    SetSign:
    plx
    bne Fail
    tya
    beq Good
    sec
    lda #0
    sbc Result
    sta Result
    lda #0
    sbc Result + 2
    sta Result + 2

    ;; Ends without an error.
    Good:
    jmp Return8::PullPage

    ;; The number does not fit.
    Overflow:
    ldx #ERROR_NUMBER_OVERFLOW
    pla

    ;; Ends with the error in X.
    Fail:
    jmp Return8::PullPageWithError
.endproc

;; Reads the text of <Dec2Int> or <Dec2Long>. A text of spaces alone gives no error, and its length as the sign.
;; Out: X = 0 or the error, which is in the frame too, Y = not 0 for a negative number
.proc ReadDecimal
    ldy #0
    ldx #0
    dey

    ;; Looks for the first character.
    SkipSpace:
    iny
    cpy Dec2Int::Length
    bcc CheckSpace
    rts

    ;; Looks whether it is one.
    CheckSpace:
    lda [Dec2Int::TextAddress],y
    and #$7F
    cmp #' '
    beq SkipSpace
    cpx Dec2Int::IsSigned
    beq StartDigits
    cmp #'+'
    bne CheckMinus
    iny
    bra StartDigits

    ;; Looks for a minus.
    CheckMinus:
    cmp #'-'
    bne StartDigits
    iny
    ldx #255

    ;; The sign goes on the stack.
    StartDigits:
    phx
    ldx #0

    ;; Adds the next digit: the number times 10, and the digit. X counts the times that it was too large.
    NextDigit:
    cpy Dec2Int::Length
    bcs CheckOverflow
    lda [Dec2Int::TextAddress],y
    and #$7F
    cmp #'0'
    bcc BadCharacter
    cmp #'9' + 1
    bcs BadCharacter
    sec
    sbc #'0'
    sta Dec2Int::Digit
    asl Dec2Int::Value
    rol Dec2Int::Value + 2
    bcc KeepDouble
    inx

    ;; Keeps the number times 2.
    KeepDouble:
    lda Dec2Int::Value + 2
    sta Dec2Int::Result
    lda Dec2Int::Value
    asl Dec2Int::Value
    rol Dec2Int::Value + 2
    bcc Shift8
    inx

    ;; Makes it the number times 8.
    Shift8:
    asl Dec2Int::Value
    rol Dec2Int::Value + 2
    bcc AddDouble
    inx
    clc

    ;; Adds the number times 2.
    AddDouble:
    adc Dec2Int::Value
    sta Dec2Int::Value
    lda Dec2Int::Result
    adc Dec2Int::Value + 2
    sta Dec2Int::Value + 2
    bcc AddDigit
    inx
    clc

    ;; Adds the digit.
    AddDigit:
    lda Dec2Int::Value
    adc Dec2Int::Digit
    sta Dec2Int::Value
    bcc GoOn
    lda Dec2Int::Value + 2
    adc #0
    sta Dec2Int::Value + 2
    bcc GoOn
    inx

    ;; Goes on with the next one.
    GoOn:
    iny
    bra NextDigit

    ;; The text ends.
    CheckOverflow:
    cpx #0
    beq Finish
    ldx #ERROR_NUMBER_OVERFLOW

    ;; Sets the error.
    Finish:
    stx Dec2Int::Digit
    ply
    rts

    ;; It is not a digit.
    BadCharacter:
    ldx #ERROR_BAD_CHARACTER
    jmp Finish
.endproc

;; HexIt: puts the four hexadecimal digits of an integer in the caller's result.
;; Out: A = 0, carry = clear
.proc HexIt
    sep #%00110000
    .a8
    .i8
    lda 7,s
    and #$F0
    lsr a
    lsr a
    lsr a
    lsr a
    jsr MakeHexDigit8
    sta 11,s
    lda 7,s
    and #$0F
    jsr MakeHexDigit8
    sta 12,s
    lda 8,s
    and #$F0
    lsr a
    lsr a
    lsr a
    lsr a
    jsr MakeHexDigit8
    sta 9,s
    lda 8,s
    and #$0F
    jsr MakeHexDigit8
    sta 10,s
    rep #%00110000
    .a16
    .i16
    jmp Return2
.endproc

;; Makes the character of a digit.
;; In: A = the digit, 0 to 15, 8 bits wide
;; Out: A = the character
.proc MakeHexDigit8
    .a8
    .i8
    cmp #10
    bcc HaveOffset
    clc
    adc #LETTER_OFFSET

    ;; Adds the code of "0".
    HaveOffset:
    adc #'0'
    rts
.endproc
.a16
.i16
