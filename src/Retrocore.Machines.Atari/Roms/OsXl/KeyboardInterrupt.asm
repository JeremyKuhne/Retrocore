;; THE KEYBOARD INTERRUPT AND THE FINE SCROLL'S ($FC19-$FCDA)
;;
;; The keyboard interrupt's handler, which puts each key in CH and runs HELP and the function keys' own functions, and
;; the display list interrupt that hides the bottom line of a finely scrolling screen.

SCREEN_CLICK_REV_B = $FCD8          ;; <SCREEN_CLICK>'s address in rev. B
.if OS_1200XL_FIRST
KEYBOARD_CHBAS_MASK = $FC           ;; CHBAS's bits that choose a character set's 1K
.endif
KEY_DEBOUNCE = 3                    ;; KEYDEL's count, in vertical blanks, while the same key again is a bounce

.if OS_1200XL_FIRST
;; The keyboard interrupt's handler: puts the new key's code in CH for <KEYBOARD_GET>, or does what the key is for.
;;
;; This is the 1200XL's revision 10. It does with each key what the later one below does, but for CTRL+F4, which chooses
;; between the ROM's two character sets: a program's own set is not kept, where revision 11 swaps CHBAS and CHSALT.
;; Uses: CH, CH1, KEYDEL, KEYDIS, HELPFG, ATRACT, SSFLAG, SRTIMR, SDMCTL, DMASAV, CHBAS, PORTB
;; Keeps: A, X, Y
;; See: <VKEYBD>, <IRQ_ENTRY>
KEYBOARD_IRQ:
    lda KBCODE
    cmp CH1
    bne KEYBOARD_IRQ_NEW
    lda KEYDEL
    bne KEYBOARD_IRQ_HELD           ; a bounce
KEYBOARD_IRQ_NEW:
    lda KBCODE
    cmp #KEY_CONTROL_F1
    bne KEYBOARD_IRQ_ENABLED
    lda KEYDIS
    eor #$FF
    sta KEYDIS
    bne KEYBOARD_IRQ_LIGHT_1_ON
    lda PORTB
    ora #PORTB_LED_1
    bne KEYBOARD_IRQ_LIGHT_1        ; always
KEYBOARD_IRQ_LIGHT_1_ON:
    lda PORTB
    and #~PORTB_LED_1 & $FF
KEYBOARD_IRQ_LIGHT_1:
    sta PORTB
    bcs KEYBOARD_IRQ_TAKEN          ; always: carry is set by the compare
KEYBOARD_IRQ_ENABLED:
    lda KEYDIS
    bne KEYBOARD_IRQ_DONE           ; the keyboard is off
    lda KBCODE
    cmp #KEY_CONTROL_1
    bne KEYBOARD_IRQ_HELP
    lda SSFLAG
    eor #$FF
    sta SSFLAG
    bcs KEYBOARD_IRQ_TAKEN          ; always: carry is set by the compare
KEYBOARD_IRQ_HELP:
    and #KEY_CODE_MASK
    cmp #KEY_HELP
    bne KEYBOARD_IRQ_FUNCTION
    lda KBCODE
    sta HELPFG                      ; with its SHIFT and CTRL bits
    bne KEYBOARD_IRQ_TAKEN          ; always
KEYBOARD_IRQ_STORE:
    sta CH
    sta CH1
KEYBOARD_IRQ_TAKEN:
    lda #KEY_DEBOUNCE
    sta KEYDEL
    lda #$00
    sta ATRACT
KEYBOARD_IRQ_HELD:
    lda KRPDEL
    sta SRTIMR
    lda SDMCTL                      ; CTRL+F2 had the screen off: put it back
    bne KEYBOARD_IRQ_DONE
    lda DMASAV
    sta SDMCTL
KEYBOARD_IRQ_DONE:
    pla
    rti
KEYBOARD_IRQ_FUNCTION:
    lda KBCODE
    cmp #KEY_CONTROL_F2
    beq KEYBOARD_IRQ_SCREEN_OFF
    cmp #KEY_CONTROL_F4
    bne KEYBOARD_IRQ_STORE
    lda CHBAS
    and #KEYBOARD_CHBAS_MASK
    cmp #DISPLAY_INTERNATIONAL
    beq KEYBOARD_IRQ_STANDARD
    lda PORTB
    and #~PORTB_LED_2 & $FF
    sta PORTB
    lda #DISPLAY_INTERNATIONAL
    bne KEYBOARD_IRQ_CHARACTERS     ; always
KEYBOARD_IRQ_STANDARD:
    lda PORTB
    ora #PORTB_LED_2
    sta PORTB
    lda #>DISPLAY_CHARACTER_SET
KEYBOARD_IRQ_CHARACTERS:
    sta CHBAS
    bne KEYBOARD_IRQ_TAKEN          ; always
KEYBOARD_IRQ_SCREEN_OFF:
    lda SDMCTL
    beq KEYBOARD_IRQ_DONE           ; off already
    sta DMASAV
    lda #$00
    sta SDMCTL
    beq KEYBOARD_IRQ_DONE           ; always
.else
;; The keyboard interrupt's handler: puts the new key's code in CH for <KEYBOARD_GET>, or does what the key is for.
;;
;; CTRL+1 toggles SSFLAG; HELP sets HELPFG; CTRL+F1 turns the keyboard off and on, and light 1 with it; CTRL+F2 turns
;; the screen off until the next key; CTRL+F4 swaps the character sets, with light 2 on for the international one. The
;; lights are the 1200XL's: their bits of PORTB drive nothing on a 600XL or an 800XL, and choose the bank on a 130XE.
;; The same key again before the vertical blank has counted KEYDEL down is a bounce, and ignored. A key other than
;; CTRL+F2, while the keyboard is on, ends attract mode and restarts the auto-repeat delay, which the vertical blank
;; counts. It ends with PLA and RTI, the IRQ handler having pushed A before jumping through VKEYBD.
;; Uses: CH, CH1, KEYDEL, KEYDIS, HELPFG, ATRACT, SSFLAG, SRTIMR, SDMCTL, DMASAV, CHBAS, CHSALT, PORTB
;; Keeps: A, X, Y
;; See: <VKEYBD>, <IRQ_ENTRY>
KEYBOARD_IRQ:
    txa
    pha
    tya
    pha
    ldy PORTB                       ; Y = PORTB, for the lights
    lda KBCODE
    cmp CH1
    bne KEYBOARD_IRQ_NEW
    ldx KEYDEL
    bne KEYBOARD_IRQ_HELD           ; a bounce
KEYBOARD_IRQ_NEW:
    ldx KEYDIS
    cmp #KEY_CONTROL_F1
    bne KEYBOARD_IRQ_ENABLED
    txa
    eor #$FF
    sta KEYDIS
    bne KEYBOARD_IRQ_LIGHT_1_ON
    tya
    ora #PORTB_LED_1
    bne KEYBOARD_IRQ_LIGHT_1        ; always
KEYBOARD_IRQ_LIGHT_1_ON:
    tya
    and #~PORTB_LED_1 & $FF
KEYBOARD_IRQ_LIGHT_1:
    tay
    bcs KEYBOARD_IRQ_TAKEN          ; always: carry is set by the compare
KEYBOARD_IRQ_ENABLED:
    txa
    bne KEYBOARD_IRQ_DONE           ; the keyboard is off
    lda KBCODE
    tax
    cmp #KEY_CONTROL_1
    bne KEYBOARD_IRQ_HELP
    lda SSFLAG
    eor #$FF
    sta SSFLAG
    bcs KEYBOARD_IRQ_TAKEN          ; always: carry is set by the compare
KEYBOARD_IRQ_HELP:
    and #KEY_CODE_MASK
    cmp #KEY_HELP
    bne KEYBOARD_IRQ_FUNCTION
    stx HELPFG                      ; with its SHIFT and CTRL bits
    beq KEYBOARD_IRQ_TAKEN          ; always
KEYBOARD_IRQ_STORE:
    stx CH
    stx CH1
KEYBOARD_IRQ_TAKEN:
    lda #KEY_DEBOUNCE
    sta KEYDEL
    lda #$00
    sta ATRACT
KEYBOARD_IRQ_HELD:
    lda KRPDEL
    sta SRTIMR
    lda SDMCTL                      ; CTRL+F2 had the screen off: put it back
    bne KEYBOARD_IRQ_DONE
    lda DMASAV
    sta SDMCTL
KEYBOARD_IRQ_DONE:
    sty PORTB
    pla
    tay
    pla
    tax
    pla
    rti
KEYBOARD_IRQ_FUNCTION:
    cpx #KEY_CONTROL_F2
    beq KEYBOARD_IRQ_SCREEN_OFF
    cpx #KEY_CONTROL_F4
    bne KEYBOARD_IRQ_STORE
    lda CHBAS
    ldx CHSALT
    sta CHSALT
    stx CHBAS
    cpx #DISPLAY_INTERNATIONAL
    beq KEYBOARD_IRQ_LIGHT_2_ON
    tya
    ora #PORTB_LED_2
    tay
    bne KEYBOARD_IRQ_TAKEN          ; always
KEYBOARD_IRQ_LIGHT_2_ON:
    tya
    and #~PORTB_LED_2 & $FF
    tay
    jmp KEYBOARD_IRQ_TAKEN
KEYBOARD_IRQ_SCREEN_OFF:
    lda SDMCTL
    beq KEYBOARD_IRQ_DONE           ; off already
    sta DMASAV
    lda #$00
    sta SDMCTL
    beq KEYBOARD_IRQ_DONE           ; always
.endif

;; The display list interrupt of a finely scrolling screen, at the last line but one: gives the text of the last line
;; the background's colour, so the row that comes up behind it stays hidden until it has moved into place.
;; Uses: COLPF1
;; See: <SCREEN_PUT_LAST_LINE>, <EDITOR_OPEN>
FINE_SCROLL_DLI:
    pha
    lda COLOR2
    eor a:COLRSH
    and a:DRKMSK
    sta WSYNC
    sta COLPF1
    pla
    rti

    .res SCREEN_CLICK_REV_B - *, $00 ; unused

; At rev. B's address of the keys' click, for programs that call it there.
    jmp SCREEN_CLICK
.if OS_1200XL_FIRST

    .res 6, $00                     ; unused
.endif
