; retrocore: style=strict
;; The Integer Math Tool Set, tool set 11: its table, and the calls that multiply and divide ($C727-$CA89).

;; The functions of the Integer Math Tool Set: the count of entries with this one, and each function's address less
;; one.
MathFunctionTable:
    .dword (MathFunctionTableEnd - MathFunctionTable) / 4
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + IMVersion - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + IMStatus - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Multiply - 1
    .dword FIRMWARE_BANK + SDivide - 1
    .dword FIRMWARE_BANK + UDivide - 1
    .dword FIRMWARE_BANK + LongMul - 1
    .dword FIRMWARE_BANK + LongDivide - 1
    .dword FIRMWARE_BANK + FixRatio - 1
    .dword FIRMWARE_BANK + FixMul - 1
.if ROM_VERSION = 0
.repeat 18
    .dword FIRMWARE_BANK + IgnoreMathCall - 1
.endrepeat
.else
    .dword FIRMWARE_BANK + FracMul - 1
    .dword FIRMWARE_BANK + FixDiv - 1
    .dword FIRMWARE_BANK + FracDiv - 1
    .dword FIRMWARE_BANK + FixRound - 1
    .dword FIRMWARE_BANK + FracSqrt - 1
    .dword FIRMWARE_BANK + FracCos - 1
    .dword FIRMWARE_BANK + FracSin - 1
    .dword FIRMWARE_BANK + FixATan2 - 1
    .dword FIRMWARE_BANK + HiWord - 1
    .dword FIRMWARE_BANK + LoWord - 1
    .dword FIRMWARE_BANK + Long2Fix - 1
    .dword FIRMWARE_BANK + Fix2Long - 1
    .dword FIRMWARE_BANK + Fix2Frac - 1
    .dword FIRMWARE_BANK + Frac2Fix - 1
    .dword FIRMWARE_BANK + Fix2X - 1
    .dword FIRMWARE_BANK + Frac2X - 1
    .dword FIRMWARE_BANK + X2Fix - 1
    .dword FIRMWARE_BANK + X2Frac - 1
.endif
    .dword FIRMWARE_BANK + Int2Hex - 1
    .dword FIRMWARE_BANK + Long2Hex - 1
    .dword FIRMWARE_BANK + Hex2Int - 1
    .dword FIRMWARE_BANK + Hex2Long - 1
    .dword FIRMWARE_BANK + Int2Dec - 1
    .dword FIRMWARE_BANK + Long2Dec - 1
    .dword FIRMWARE_BANK + Dec2Int - 1
    .dword FIRMWARE_BANK + Dec2Long - 1
    .dword FIRMWARE_BANK + HexIt - 1

;; The byte after <MathFunctionTable>.
MathFunctionTableEnd:

;; Ends a function that the set does not have, with the error $FFFF, as <IgnoreCall>. Only ROM 00's table has it.
;; Out: A = $FFFF, carry = set
.proc IgnoreMathCall
    ldx #65535
    jmp Return0::WithError
.endproc

;; IMVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
.proc IMVersion
    lda #MATH_VERSION
    sta 7,s
    jmp Return0
.endproc

;; IMStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
.proc IMStatus
    lda #$FFFF
    sta 7,s
    jmp Return0
.endproc

;; Multiply: multiplies two integers without signs, and puts the 32-bit product in the caller's result.
;; Out: A = 0, carry = clear
.proc Multiply
    ;; One integer.
    Multiplier = $09

    ;; The other.
    Multiplicand = $0B

    ;; The caller's result. The multiplier goes out of it at the bottom as the product comes in.
    Product = $0D

    phd
    tsc
    tcd
.if ROM_VERSION = 0
    stz Product + 2
.endif
    lda Multiplier
    sta Product
.if ROM_VERSION != 0
    lda #0
.endif
    ldy #17
    clc

    ;; Shifts the product down, and takes the next bit of the multiplier.
    NextBit:
.if ROM_VERSION = 0
    ror Product + 2
.else
    ror a
.endif
    ror Product
    bcc CountBit
    clc
.if ROM_VERSION = 0
    lda Multiplicand
    adc Product + 2
    sta Product + 2
.else
    adc Multiplicand
.endif

    ;; Goes on with the next bit.
    CountBit:
    dey
    bne NextBit
.if ROM_VERSION != 0
    sta Product + 2
.endif
    jmp Return4::PullPage
.endproc

;; UDivide: divides an integer by another, without signs, and puts the quotient and the remainder in the caller's
;; results.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
.proc UDivide
    ;; The divisor.
    Divisor = $09

    ;; The dividend.
    Dividend = $0B

    ;; The caller's quotient.
    Quotient = $0D

    ;; The caller's remainder.
    Remainder = $0F

    phd
    tsc
    tcd
    jsl FIRMWARE_BANK + DivideWords
    bcs Fail
    jmp Return4::PullPage

    ;; The divisor is 0.
    Fail:
    ldx #ERROR_BAD_INPUT
    jmp Return4::PullPageWithError
.endproc

;; SDivide: divides an integer by another, with signs. The quotient goes toward 0, and the remainder has the dividend's
;; sign. A bug of Apple's in ROM 00: for a divisor of 0 the two signs stay on the stack, so the return goes wrong.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
.proc SDivide
    phd
    tsc
    tcd

    ; The signs of the remainder and the quotient, on the stack.
    lda UDivide::Dividend
    pha
    eor UDivide::Divisor
    pha
    lda UDivide::Dividend
    bpl CheckDivisor
    eor #$FFFF
    inc a
    sta UDivide::Dividend

    ;; Makes the divisor positive.
    CheckDivisor:
    lda UDivide::Divisor
    bpl DivideThem
    eor #$FFFF
    inc a
    sta UDivide::Divisor

    ;; Divides without signs.
    DivideThem:
    jsl FIRMWARE_BANK + DivideWords
    bcs Fail
    pla
    bpl CheckRemainder
    lda UDivide::Quotient
    eor #$FFFF
    inc a
    sta UDivide::Quotient

    ;; Gives the remainder its sign.
    CheckRemainder:
    pla
    bpl Good
    lda UDivide::Remainder
    eor #$FFFF
    inc a
    sta UDivide::Remainder

    ;; Ends without an error.
    Good:
    jmp Return4::PullPage

    ;; The divisor is 0.
    Fail:
.if ROM_VERSION != 0
    pla
    pla
.endif
    ldx #ERROR_BAD_INPUT
    jmp Return4::PullPageWithError
.endproc

;; Divides the integers in the frame of <UDivide> without signs. Far: a jsl calls it.
;; Out: carry = set for a divisor of 0
.proc DivideWords
    stz UDivide::Remainder
    lda UDivide::Divisor
    bne Start
    sec
    rtl

    ;; The divisor is not 0.
    Start:
    lda UDivide::Dividend
    sta UDivide::Quotient
    ldy #16
    sec

    ;; Shifts the dividend's next bit into the remainder, and the last bit of the quotient into the quotient.
    NextBit:
    rol UDivide::Quotient
    rol UDivide::Remainder
    sec
    lda UDivide::Remainder
    sbc UDivide::Divisor
    bcc CountBit
    sta UDivide::Remainder

    ;; Goes on with the next bit.
    CountBit:
    dey
    bne NextBit
    rol UDivide::Quotient
    clc
    rtl
.endproc

;; LongMul: multiplies two 32-bit integers without signs, and puts the 64-bit product in the caller's result.
;; Out: A = 0, carry = clear
.proc LongMul
    ;; One integer.
    Multiplier = $09

    ;; The other.
    Multiplicand = $0D

    ;; The caller's result. The multiplier goes out of it at the bottom as the product comes in.
    Product = $11

    phd
    tsc
    tcd
    stz Product + 4
    stz Product + 6
    lda Multiplier
    sta Product
    lda Multiplier + 2
    sta Product + 2
    ldy #33
    clc

    ;; Shifts the product down, and takes the next bit of the multiplier.
    NextBit:
    ror Product + 6
    ror Product + 4
    ror Product + 2
    ror Product
    bcc CountBit
    clc
    lda Multiplicand
    adc Product + 4
    sta Product + 4
    lda Multiplicand + 2
    adc Product + 6
    sta Product + 6

    ;; Goes on with the next bit.
    CountBit:
    dey
    bne NextBit
    jmp Return8::PullPage
.endproc

;; LongDivide: divides a 32-bit integer by another, without signs, and puts the quotient and the remainder in the
;; caller's results.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
.proc LongDivide
    ;; The divisor.
    Divisor = $09

    ;; The dividend.
    Dividend = $0D

    ;; The caller's quotient.
    Quotient = $11

    ;; The caller's remainder.
    Remainder = $15

    phd
    tsc
    tcd
    lda Dividend
    sta Quotient
    lda Dividend + 2
    sta Quotient + 2
    stz Remainder
    stz Remainder + 2
    lda Divisor
    ora Divisor + 2
    bne Start
    sec
    bra Fail

    ;; The divisor is not 0.
    Start:
    ldy #32
    sec

    ;; Shifts the dividend's next bit into the remainder, and the last bit of the quotient into the quotient.
    NextBit:
    rol Quotient
    rol Quotient + 2
    rol Remainder
    rol Remainder + 2
    sec
    lda Remainder
    sbc Divisor
    tax
    lda Remainder + 2
    sbc Divisor + 2
    bcc CountBit
    sta Remainder + 2
    stx Remainder

    ;; Goes on with the next bit.
    CountBit:
    dey
    bne NextBit
    rol Quotient
    rol Quotient + 2
    jmp Return8::PullPage

    ;; The divisor is 0.
    Fail:
    ldx #ERROR_BAD_INPUT
    jmp Return8::PullPageWithError
.endproc

;; FixRatio: divides an integer by another, with signs, and puts the quotient as a Fixed, with 16 bits of fraction, in
;; the caller's result. It does not round. With a divisor of 0 the high word is $7FFF for either sign, and the low
;; word is not set.
;; Out: A = 0, carry = clear
.proc FixRatio
    ;; The divisor.
    Divisor = $09

    ;; The dividend.
    Dividend = $0B

    ;; The caller's result.
    Quotient = $0D

    phd
    tsc
    tcd
    lda Divisor
    bne Start
    lda #$7FFF
    sta Quotient + 2
    bra Finish

    ;; The divisor is not 0.
    Start:
    eor Dividend

    ; The quotient's sign, and the room for UDivide's results.
    pha
    pea 0
    pea 0
    lda Dividend
    bpl PushDividend
    eor #$FFFF
    inc a

    ;; The dividend is positive.
    PushDividend:
    pha
    lda Divisor
    bpl PushDivisor
    eor #$FFFF
    inc a

    ;; The divisor is positive.
    PushDivisor:
    pha
    ldx #TOOL_U_DIVIDE
    jsl ToolDispatcher

    ; The quotient is the high word. The remainder times 65,536 divided by the divisor is the low word.
    pla
    sta Quotient + 2
    plx
    pea 0
    pea 0
    pea 0
    pea 0
    phx
    pea 0
    pea 0
    lda Divisor
    bpl PushDivisorAgain
    eor #$FFFF
    inc a

    ;; The divisor is positive.
    PushDivisorAgain:
    pha
    ldx #TOOL_LONG_DIVIDE
    jsl ToolDispatcher

    ; The high word of that quotient is 0, and its remainder does not count.
    pla
    sta Quotient
    pla
    pla
    pla
    pla
    bpl Finish
.if ROM_VERSION = 0

    ; A bug of Apple's: a negative quotient becomes one too high.
    lda #1
.else
    lda #0
.endif
    sec
    sbc Quotient
    sta Quotient
    lda #0
    sbc Quotient + 2
    sta Quotient + 2

    ;; Ends without an error.
    Finish:
    jmp Return4::PullPage
.endproc

.if ROM_VERSION = 0
;; FixMul: multiplies two 32-bit numbers, and puts the product without its low and high 16 bits in the caller's result.
;; Two Fixed numbers so give a Fixed.
;;
;; A bug of Apple's: <LongMul> takes them as positive numbers, so for a negative one the result's high word is too high
;; by the other's low word, its fraction.
;; Out: A = 0, carry = clear
.proc FixMul
    ;; The first number.
    First = $09

    ;; The second number.
    Second = $0D

    ;; The caller's result.
    Result = $11

    phd
    tsc
    tcd
    pea 0
    pea 0
    pea 0
    pea 0
    pei (First + 2)
    pei (First)
    pei (Second + 2)
    pei (Second)
    ldx #TOOL_LONG_MUL
    jsl ToolDispatcher
    pla
    pla
    sta Result
    pla
    sta Result + 2
    pla
    jmp Return8::PullPage
.endproc
.else
;; FixDiv: divides a 32-bit number by another of the same kind, with signs, and puts the rounded quotient as a Fixed
;; in the caller's result. One that does not fit, and a divisor of 0, give the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
.proc FixDiv
    ldy #FIXED_FRACTION_BITS
    bra FracMul::Calculate
.endproc

;; FracDiv: divides a 32-bit number by another of the same kind, with signs, and puts the rounded quotient as a Frac,
;; with 30 bits of fraction, in the caller's result. One that does not fit, and a divisor of 0, give the highest or
;; the lowest Frac.
;; Out: A = 0, carry = clear
.proc FracDiv
    ldy #FRAC_FRACTION_BITS
    bra FracMul::Calculate
.endproc

;; FixMul: multiplies two Fixed numbers, and puts the rounded product in the caller's result. One that does not fit
;; gives the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
.proc FixMul
    ldy #0
    bra FracMul::Calculate
.endproc

;; FracMul: multiplies two Frac numbers, and puts the rounded product in the caller's result. One that does not fit
;; gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   Calculate = does the call that Y stands for: 0 for <FixMul>, a negative number for <FracMul>, and for a division
;;     the quotient's bits of fraction
.proc FracMul
    ;; The second number: the divisor of a division.
    Second = $09

    ;; The first number: the dividend of a division, and then its remainder.
    First = $0D

    ;; The caller's result.
    Result = $11

    ldy #$10000 - 31

    ;; Takes the signs off the numbers.
    Calculate:
    phd
    tsc
    tcd
    stz Result
    stz Result + 2
    lda First + 2
    eor Second + 2
    pha
    lda First + 2
    bpl CheckSecond
    lda #0
    sec
    sbc First
    sta First
    lda #0
    sbc First + 2
    sta First + 2

    ;; The first is positive.
    CheckSecond:
    lda Second + 2
    bpl ChooseCall
    lda #0
    sec
    sbc Second
    sta Second
    lda #0
    sbc Second + 2
    sta Second + 2

    ;; Both are positive. The result's sign is on the stack.
    ChooseCall:
    tya
    bne NotFixMul
    ldy #32

    ;; For <FixMul>: shifts the product up, whose top word is in A, and takes the next bit of the second number.
    NextFixBit:
    asl Result
    rol Result + 2
    rol a
    bmi Overflow
    rol Second
    rol Second + 2
    bcc CountFixBit
    tax
    clc
    lda First
    adc Result
    sta Result
    lda First + 2
    adc Result + 2
    sta Result + 2
    txa
    bcc CountFixBit
    inc a
    bmi Overflow

    ;; Goes on with the next bit.
    CountFixBit:
    dey
    bne NextFixBit

    ; The result is the middle 32 bits, and the bit under them rounds.
    asl Result
    ldx Result + 2
    stx Result
    sta Result + 2
    bcs RoundUp
    bcc SetSign

    ;; A division has a positive Y.
    NotFixMul:
    bpl Divide

    ;; For <FracMul>: shifts the product down, and takes the next bit of the second number.
    NextFracBit:
    lsr Result + 2
    ror Result
    ror Second + 2
    ror Second
    bcc CountFracBit
    clc

    ;; Adds the first number.
    AddFirst:
    lda First
    adc Result
    sta Result
    lda First + 2
    adc Result + 2
    sta Result + 2

    ;; Goes on with the next bit.
    CountFracBit:
    iny
    bmi NextFracBit
    bne RoundProduct

    ; Bit 31 is left, which only the lowest number has without its sign: adds the first number times 2.
    lsr Second
    bcc RoundProduct
    asl First
    rol First + 2
    bcc AddFirst

    ;; The result does not fit.
    Overflow:
    stz Result
    lda #$8000
    sta Result + 2
    pla
    bmi Finish
    dec Result
    dec Result + 2
    bra Finish

    ;; Rounds by the first bit that is not in the result.
    RoundProduct:
    bit Second + 2
    bpl CheckResult

    ;; Adds one.
    RoundUp:
    inc Result
    bne CheckResult
    inc Result + 2

    ;; A result with bit 31 set does not fit.
    CheckResult:
    bit Result + 2
    bmi Overflow

    ;; Gives the result its sign.
    SetSign:
    pla
    bpl Finish
    lda #0
    sec
    sbc Result
    sta Result
    lda #0
    sbc Result + 2
    sta Result + 2

    ;; Ends without an error.
    Finish:
    jmp Return8::PullPage

    ;; A division: the bits of the dividend first, and then those of the quotient's fraction.
    Divide:
    lda First
    sta Result
    stz First
    lda First + 2
    sta Result + 2
    stz First + 2
    phy
    ldy #32
    clc

    ;; Shifts the dividend's next bit into the remainder.
    NextWholeBit:
    rol Result
    rol Result + 2
    rol First
    rol First + 2
    sec
    lda First
    sbc Second
    tax
    lda First + 2
    sbc Second + 2
    bcc CountWholeBit
    sta First + 2
    stx First

    ;; Goes on with the next bit.
    CountWholeBit:
    dey
    bne NextWholeBit
    ply

    ;; Goes on with zeros for the dividend's bits.
    NextFractionBit:
    rol Result
    rol Result + 2
    bmi Overflow
    rol First
    rol First + 2
    sec
    lda First
    sbc Second
    tax
    lda First + 2
    sbc Second + 2
    bcc CountFractionBit
    sta First + 2
    stx First

    ;; Goes on with the next bit. The last quotient bit stays in carry, for the rounding.
    CountFractionBit:
    dey
    bpl NextFractionBit
    bcs RoundUp
    bcc SetSign
.endproc
.endif
