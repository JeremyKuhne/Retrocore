;; THE KEYBOARD HANDLER ($F2F8-$F3DF)
;;
;; The keyboard handler's (K:) get, which the screen editor also reads its keys with: it waits for the keyboard
;; interrupt's key code in CH, clicks, and turns the code into ATASCII through the keyboard definition table,
;; which KEYDEF points at, applying caps lock and the Atari key's inverse video and handling the keys that change them.
;; The function keys take their characters from another table, which FKDEF points at.

; The key codes that never reach the keyboard definition table.

KEY_CONTROL_SHIFT = KEY_CONTROL | KEY_SHIFT ;; the key codes with CTRL and SHIFT both held, which type nothing

; The definitions' values that are not characters.

KEYDEF_NONE = $80                   ;; no character: the key, or its combination with SHIFT or CTRL, is ignored
KEYDEF_INVERSE = $81                ;; the Atari key, which toggles inverse video (INVFLG)
KEYDEF_LOWER = $82                  ;; CAPS, which selects lower case (SHFLOK = 0), or from lower case upper case
KEYDEF_UPPER = $83                  ;; SHIFT+CAPS, which selects upper case (SHFLOK = $40)
KEYDEF_CONTROL = $84                ;; CTRL+CAPS, which locks CTRL on (SHFLOK = $80)
KEYDEF_END_OF_FILE = $85            ;; CTRL+3, which ends the input with an end-of-file status
KEYDEF_GONZO = $88                  ;; in the 1200XL's revision 10, stops the machine; no key has it, but KEYDEF can
KEYDEF_CLICK = $89                  ;; CTRL+F3, which turns the keys' click off and on (NOCLIK)
KEYDEF_F1 = $8A                     ;; F1, whose character is in FKDEF's table, with F2-F4 after it
KEYDEF_SUPER = $8E                  ;; the cursor's move to the top left, with three more after it
KEYDEF_SUPER_END = $92              ;; the value after the cursor's moves
KEYDEF_SUPER_CHARACTER = $1C        ;; the first move's character, for the editor to obey with SUPERF set
FUNCTION_KEY_SHIFT = $04            ;; the bit of an offset in FKDEF's table that is set with SHIFT

; A key that types nothing: forget it and wait for the next.
KEYBOARD_GET_AGAIN:
    lda #KEY_NONE
    sta CH

;; The keyboard handler's (K:) get: waits for a key and returns its ATASCII character.
;;
;; The keys that type nothing (the Atari key, CAPS, CTRL+F3 and the unused codes) take effect and are discarded, and
;; the next key is waited for. With caps lock on, an unshifted letter is looked up again as SHIFT or CTRL with it.
;; Characters other than the control codes are inverted while inverse video is on. A forced read (ICAX1Z bit 0)
;; returns EOL at once, without a key, which is how the screen editor reads the screen without waiting for RETURN.
;; In: ICAX1Z = the open mode
;; Out: A = ATACHR = the character, Y = the status, DSTAT = SUCCES, SUPERF = nonzero for a function key's cursor move
;; Errors: Y = BRKABT, A = EOL for BREAK; Y = EOFERR, A = EOL for CTRL+3
;; Uses: X, CH, HOLDCH, INVFLG, SHFLOK, NOCLIK, BRKKEY
;; See: <KEYBOARD_IRQ>, <KEYBOARD_DEFINITIONS>, <FUNCTION_KEY_DEFINITIONS>
KEYBOARD_GET:
    lda #$00
    sta SUPERF
KEYBOARD_GET_WAIT:
    lda ICAX1Z
    lsr A
    bcs KEYBOARD_GET_RETURN         ; a forced read
    lda #BRKABT
    ldx BRKKEY
    beq KEYBOARD_GET_ERROR
    lda CH
    cmp #KEY_NONE
    beq KEYBOARD_GET
    sta HOLDCH
    ldx #KEY_NONE
    stx CH
KEYBOARD_GET_CLICK:
    ldx NOCLIK
    bne KEYBOARD_GET_LOOKUP
    jsr SCREEN_CLICK
KEYBOARD_GET_LOOKUP:
    tay
    cpy #KEY_CONTROL_SHIFT
    bcs KEYBOARD_GET_AGAIN          ; CTRL and SHIFT together type nothing
    lda (KEYDEF),y
KEYBOARD_GET_TRANSLATED:
    sta ATACHR
    tax
    bmi KEYBOARD_GET_SPECIAL
    jmp KEYBOARD_GET_CHARACTER
KEYBOARD_GET_SPECIAL:
    cmp #KEYDEF_NONE
    beq KEYBOARD_GET_AGAIN
    cmp #KEYDEF_INVERSE
    bne KEYBOARD_GET_LOWER
    lda INVFLG
    eor #DISPLAY_INVERSE
    sta INVFLG
    bcs KEYBOARD_GET_AGAIN          ; always: carry is set by the compare
KEYBOARD_GET_LOWER:
    cmp #KEYDEF_LOWER
    bne KEYBOARD_GET_UPPER
    lda SHFLOK
    beq KEYBOARD_GET_UPPER_CASE     ; lower case already: CAPS goes back to upper case
    lda #$00
    sta SHFLOK
    beq KEYBOARD_GET_AGAIN          ; always
KEYBOARD_GET_UPPER:
    cmp #KEYDEF_UPPER
    bne KEYBOARD_GET_CONTROL
KEYBOARD_GET_UPPER_CASE:
    lda #KEY_SHIFT
    sta SHFLOK
    bne KEYBOARD_GET_AGAIN          ; always
KEYBOARD_GET_CONTROL:
    cmp #KEYDEF_CONTROL
    bne KEYBOARD_GET_EOF
    lda #KEY_CONTROL
    sta SHFLOK
    jmp KEYBOARD_GET_AGAIN
KEYBOARD_GET_EOF:
    cmp #KEYDEF_END_OF_FILE
.if OS_1200XL_FIRST
    bne KEYBOARD_GET_GONZO
.else
    bne KEYBOARD_GET_CLICK_KEY
.endif
    lda #EOFERR
KEYBOARD_GET_ERROR:
    sta DSTAT
    sta BRKKEY                      ; nonzero again: BREAK is taken; for CTRL+3 just nonzero
KEYBOARD_GET_RETURN:
    lda #EOL
    jmp KEYBOARD_GET_STORE
.if OS_1200XL_FIRST
KEYBOARD_GET_GONZO:
    cmp #KEYDEF_GONZO               ; "GONZO FUNCTION", says Atari's source of April 1982
    bne KEYBOARD_GET_CLICK_KEY
KEYBOARD_GET_GONZO_LOOP:
    jmp KEYBOARD_GET_GONZO_LOOP
.endif
KEYBOARD_GET_CLICK_KEY:
    cmp #KEYDEF_CLICK
    bne KEYBOARD_GET_FUNCTION
    lda NOCLIK
    eor #$FF
    sta NOCLIK
    bne KEYBOARD_GET_DISCARD
    jsr SCREEN_CLICK
KEYBOARD_GET_DISCARD:
    jmp KEYBOARD_GET_AGAIN
KEYBOARD_GET_FUNCTION:
    cmp #KEYDEF_SUPER
    bcs KEYBOARD_GET_CURSOR
    cmp #KEYDEF_F1
    bcc KEYBOARD_GET_DISCARD
    sbc #KEYDEF_F1
    asl HOLDCH                      ; the key code's SHIFT bit
    bpl KEYBOARD_GET_FUNCTION_KEY
    ora #FUNCTION_KEY_SHIFT
KEYBOARD_GET_FUNCTION_KEY:
    tay
    lda (FKDEF),y
    jmp KEYBOARD_GET_TRANSLATED
KEYBOARD_GET_CURSOR:
    cmp #KEYDEF_SUPER_END
    bcs KEYBOARD_GET_CHARACTER
    cmp #KEYDEF_SUPER
    bcc KEYBOARD_GET_DISCARD
    sbc #KEYDEF_SUPER - KEYDEF_SUPER_CHARACTER
    inc SUPERF
    bne KEYBOARD_GET_STORE          ; always
KEYBOARD_GET_CHARACTER:
    lda HOLDCH
    cmp #KEY_SHIFT
    bcs KEYBOARD_GET_INVERSE        ; SHIFT or CTRL held
    lda ATACHR
    cmp #'a'
    bcc KEYBOARD_GET_INVERSE
    cmp #'z'+1
    bcs KEYBOARD_GET_INVERSE
    lda SHFLOK
    beq KEYBOARD_GET_INVERSE
    ora HOLDCH                      ; the key with SHIFT or CTRL
    jmp KEYBOARD_GET_LOOKUP
KEYBOARD_GET_INVERSE:
    jsr SCREEN_FIND_CONTROL_CODE
    beq KEYBOARD_GET_DONE           ; a control code
    lda ATACHR
    eor INVFLG
KEYBOARD_GET_STORE:
    sta ATACHR
KEYBOARD_GET_DONE:
    jmp DISPLAY_RETURN
