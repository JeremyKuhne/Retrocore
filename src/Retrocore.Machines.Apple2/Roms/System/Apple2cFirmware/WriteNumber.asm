; retrocore: style=strict
;; Writing the numbers of the line in which `BASIC`'s INPUT reads the mouse's position (<ReadMouseLine>).

;; The bytes of <InputBuffer> that <WriteNumber> divides in, past the line it writes.
;; Also: BINL (IICREF84)
Dividend = InputBuffer + 20

;; The high byte of <Dividend>.
;; Also: BINH (IICREF84)
DividendHigh = InputBuffer + 21

;; How many bits <WriteNumber>'s division shifts: 16, and one before the first remainder.
DIVISION_STEPS = 17

;; The base of the digits.
DECIMAL = 10

;; Where the numbers of the line "+xxxxx,+yyyyy,+bb" have their signs: at 0, 7 and 14.
SECOND_SIGN = 7

;; The third number's sign, as <SECOND_SIGN> is the second's.
THIRD_SIGN = 14

;; Bit 7 of the characters that <WriteNumber> writes: the first ROM's are Apple II text, and the later ones' ASCII.
.if ROM_VERSION = $FF
NUMBER_CHARACTER_BIT = $80
.else
NUMBER_CHARACTER_BIT = 0
.endif

;; Writes a signed 16-bit number into <InputBuffer> in decimal, with its sign and a comma after it.
;; In: A = the number's low byte, X = its high byte, Y = the last digit's place
;; Out: A = the sign, X = 0, Y = the sign's place
;; Also: HEXTODEC (IICREF84)
.proc WriteSignedNumber
    cpx #$80
    bcc WriteNumber

    ; Its positive: the complement, plus 1 from the carry.
    eor #$FF
    adc #0
    pha
    txa
    eor #$FF
    adc #0
    tax
    pla
    sec
    ; Falls into WriteNumber.
.endproc

;; Writes a 16-bit number into <InputBuffer> in decimal, with the sign the carry gives and a comma after it.
;;
;; The digits fill the places down to the next sign's: at 0, <SECOND_SIGN> or <THIRD_SIGN>.
;; In: A = the number's low byte, X = its high byte, Y = the last digit's place, carry = set for "-"
;; Out: A = the sign, X = 0, Y = the sign's place
;; Also: HEXDEC2 (IICREF84)
.proc WriteNumber
    sta Dividend
    stx DividendHigh
    lda #('+' & $7F) | NUMBER_CHARACTER_BIT
    bcc PushSign
    lda #('-' & $7F) | NUMBER_CHARACTER_BIT

    ;; Also: HDPOS2 (IICREF84)
    PushSign:
    pha
    lda #(',' & $7F) | NUMBER_CHARACTER_BIT
    sta InputBuffer + 1,y

    ;; Divides by 10: the remainder is the next digit, from the last.
    ;; Also: HDLOOP (IICREF84)
    NextDigit:
    ldx #DIVISION_STEPS
    lda #0
    clc

    ;; Also: DV10LOOP (IICREF84)
    Divide:
    rol a
    cmp #DECIMAL
    bcc ShiftQuotient
    sbc #DECIMAL

    ;; Also: DV10LT (IICREF84)
    ShiftQuotient:
    rol Dividend
    rol DividendHigh
    dex
    bne Divide
    ora #('0' & $7F) | NUMBER_CHARACTER_BIT
    sta InputBuffer,y
    dey
    beq StoreSign
    cpy #SECOND_SIGN
    beq StoreSign
    cpy #THIRD_SIGN
    bne NextDigit

    ;; Also: HDDONE (IICREF84)
    StoreSign:
    pla
    sta InputBuffer,y
    rts
.endproc
