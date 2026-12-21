; retrocore: style=strict
;; Business BASIC: `TEN`, `HEX$` and `SWAP`
;;
;; The `TEN` and `HEX$` functions, which turn hexadecimal text into a number and back, and the `SWAP` statement, which
;; exchanges two variables' values.
;;
;; Apple's listing calls this file B3DMPYT. Part of BusinessBasic.asm.

;; Hexadecimal digits, for `TEN` and `HEX$`.
.scope Hexadecimal

;; The digits `TEN` reads and `HEX$` writes: four, for 16 bits.
DIGITS = 4

;; From a letter to the same letter in upper case.
CASE_OFFSET = 'a' - 'A'

;; What a digit's value is past `9`'s when it is `A` to `F`: the characters between `9` and `A`.
LETTER_OFFSET = 'A' - '9' - 1

.endscope

; ---------------------------------------------------------------------------------------------------------------------
; `TEN` and `HEX$`
; ---------------------------------------------------------------------------------------------------------------------

; `TEN`.
.scope Functions continued

;; The `TEN` function: the value of a string of hexadecimal digits, as a 16-bit signed integer.
;;
;; Only the string's last four characters count, right-aligned over zeros, so `TEN("12345")` is $2345 and `TEN("")`
;; is 0. Letters may be either case. The value is signed: `TEN("FFFF")` is -1.
;; In: FacMantissa3 = the string's temporary descriptor
;; Out: Fac = the value, ValueType = 0
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a character in the last four that is not a hexadecimal digit
;; See: <Functions::Hex>, <Hexadecimal::DigitValue>, <ReturnSignedWord>
;; Also: DECER (BB13)
.proc Ten
    jsr FindArgument                        ; Y = the length; ValueType = 0
    lda #0
    sta FacMantissa3
    sta FacMantissa4
    ldx #Hexadecimal::DIGITS
    lda #'0'

    ;; Fills the four-character work area at <Result1> with zeros.
    ;; Also: STARTAT0 (BB13)
    FillZeros:
    sta Result1-1,X
    dex
    bne FillZeros
    ldx #Hexadecimal::DIGITS

    ;; Copies up to four characters from the string's end into <Result1>, right-aligned.
    ;; Also: PUTINUM (BB13)
    CopyCharacters:
    tya
    beq Convert
    dey
    lda (Pointer1),Y
    sta Result1-1,X
    dex
    bne CopyCharacters

    ;; Converts the four characters at <Result1> into <FacMantissa3> (the high byte) and <FacMantissa4>, two digits a
    ;; byte.
    ;; Also: GOTANUM (BB13)
    Convert:
    ldy #Hexadecimal::DIGITS
    ldx #2

    ;; Converts two characters, low digit first, into one byte of the result.
    ;; Also: GETAHEX (BB13)
    ConvertByte:
    lda Result1-1,Y
    jsr Hexadecimal::DigitValue             ; the low digit
    ora FacMantissa3-1,X
    sta FacMantissa3-1,X
    lda Result1-1,Y
    jsr Hexadecimal::DigitValue             ; the high digit
    asl
    asl
    asl
    asl
    ora FacMantissa3-1,X
    sta FacMantissa3-1,X
    dex
    bne ConvertByte
    lda FacMantissa3
    ldy FacMantissa4
    jsr ReturnSignedWord
    jmp Len::FreeArgument                   ; free the string
.endproc

.endscope

; A digit's value.
.scope Hexadecimal continued

;; Turns one hexadecimal character into its value, 0 to 15, stepping Y back first.
;; In: A = the character, Y = one past its index
;; Out: A = the value, Y = Y - 1
;; Errors: <ERROR_ILLEGAL_QUANTITY> = not a hexadecimal digit
;; Keeps: X
;; Also: DNNIB (BB13)
.proc DigitValue
    dey
    cmp #'Z'+1
    bcc *+4
    sbc #CASE_OFFSET                        ; lower case to upper
    sec
    sbc #'0'
    bcc ReportIllegalQuantity
    cmp #10
    bcc Done
    sbc #LETTER_OFFSET                      ; 'A' to 10
    cmp #$10
    bcs ReportIllegalQuantity
    cmp #10                                 ; between '9' and 'A'
    bcc ReportIllegalQuantity

    ;; Returns the digit's value.
    ;; Also: DECDN (BB13)
    Done:
    rts
.endproc

.endscope

; `HEX$`.
.scope Functions continued

;; The `HEX$` function: a 16-bit number as four hexadecimal digits.
;;
;; A negative number gives its two's complement: `HEX$(-1)` is "FFFF".
;; In: Fac = the number, which must be below 65536 in size
;; Out: Fac = a temporary string of four digits, upper case
;; Errors: <ERROR_ILLEGAL_QUANTITY> = the number is too large
;; See: <Functions::Ten>, <Hexadecimal::Digit>, <ConvertToAddress>
;; Also: HEXS (BB13)
.proc Hex
    jsr ConvertToAddress                    ; the number into FacMantissa3 and FacMantissa4
    lda #Hexadecimal::DIGITS
    jsr Strings::Allocate
    ldy #Hexadecimal::DIGITS - 1            ; the last digit first
    ldx #2                                  ; FacMantissa4 first, then FacMantissa3

    ;; Writes one byte of the number as two digits, right to left.
    ;; Also: MAKHEX (BB13)
    WriteByte:
    lda FacMantissa3-1,X
    pha
    and #$0F
    jsr Hexadecimal::Digit
    sta (NewDescriptor+1),Y
    dey
    pla
    lsr
    lsr
    lsr
    lsr
    jsr Hexadecimal::Digit
    sta (NewDescriptor+1),Y
    dey
    dex
    bne WriteByte
    jmp Strings::PushTemporary
.endproc

.endscope

; A value's digit, and the error.
.scope Hexadecimal continued

;; Turns a value from 0 to 15 into its hexadecimal digit.
;; In: A = the value
;; Out: A = the digit, `0` to `9` or `A` to `F`
;; Keeps: X, Y
;; Also: DONIB (BB13)
.proc Digit
    ora #'0'
    cmp #'9'+1
    bcc Done
    adc #LETTER_OFFSET - 1                  ; with the carry, LETTER_OFFSET: past the characters between '9' and 'A'

    ;; Returns the digit.
    ;; Also: GOTNIB (BB13)
    Done:
    rts
.endproc

;; Ends the statement with an illegal quantity error.
;; Also: QNERR (BB13)
.proc ReportIllegalQuantity
    ldx #ERROR_ILLEGAL_QUANTITY
    jmp ReportError
.endproc

.endscope
