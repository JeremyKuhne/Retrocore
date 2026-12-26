; retrocore: style=strict
;; The IIc Monitor's keyboard input ($FD0C-$FD4C): reading a key through the input hook, the keyboard's own routine, and
;; the escape sequences' and Control-U's part in it, with the firmware showing the cursor for 40 or 80 columns.

;; Reads a key through the input hook, <InputHook>.
;;
;; At $FD0C. The input routine gets the character under the cursor in A and the cursor's column in Y, as the older
;; Monitors' do, but the keyboard's routine shows the cursor itself.
;; Out: A = the key, with its high bit set
;; Also: RDKEY (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc ReadKey
    .assert * = $FD0C, "ReadKey must stay at $FD0C."
    ldy CursorColumn
    lda (TextBase),y

    ; In place of the older Monitors' flashing cursor.
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop

    ;; Reads the key through the input hook.
    ;; Also: RDKEYHOOK (UNKN), KEYIN0 (IICREF84)
    Hook:
    .assert * = $FD18, "ReadKey::Hook must stay at $FD18."
    jmp (InputHook)
.endproc

;; The keyboard's input routine, the input hook's default: puts back the character the cursor covered, shows the
;; firmware's cursor and waits for a key.
;;
;; At $FD1B. When its caller takes escape sequences, the escape key starts escape mode, and with the video firmware on
;; Control-U becomes the character under the cursor.
;; In: A = the character under the cursor, Y = <CursorColumn>
;; Out: A = the key, with its high bit set
;; Also: KEYIN (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc KeyboardIn
    .assert * = $FD1B, "KeyboardIn must stay at $FD1B."
    sta (TextBase),y
    jsr ShowCursor

    ;; Waits until a key is typed, blinking the cursor.
    ;; Also: DONXTCUR (IICREF84)
    Wait:
    jsr UpdateCursor
    bpl Wait

    ;; The key: as it is, when the caller takes no escapes.
    ;; Also: GOTKEY (IICREF84)
    GotKey:
    pha
    lda #MODE_NO_ESCAPES
    bit EightyColumns::Mode
    bne EndEscapes::Pull
    pla
    cmp #KEY_ESCAPE
    bne CheckControlU
    jmp EscapeMode
.endproc

;; Reads a character, performing escape sequences (cursor moves) instead of returning them.
;;
;; At $FD35.
;; Out: A = the character
;; Also: RDCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc ReadCharacter
    .assert * = $FD35, "ReadCharacter must stay at $FD35."
    jmp ReadKeyWithEscapes
.endproc

;; Replaces Control-U, the right arrow, with the character under the cursor when the video firmware is on, then turns
;; escapes off (<EndEscapes>): the end of <KeyboardIn>.
;; In: A = the key
;; Out: A = the key, or the character
;; Also: LOOKPICK (IICREF84)
.proc CheckControlU
    bit EightyColumns::FirmwareOff
    bmi EndEscapes
    cmp #KEY_RIGHT_ARROW
    bne EndEscapes
    jsr ReadUnderCursor
    ; Falls into EndEscapes.
.endproc

;; Turns escape sequences off and the firmware's control characters on (<MODE_NO_ESCAPES>), until the Monitor's line
;; input reads or echoes the next character.
;;
;; At $FD44, where the firmware calls it.
;; Keeps: A, X, Y
;; Entry:
;;   Pull = pulls A and returns
;; Also: NOESCAPE (IICREF84)
.proc EndEscapes
    .assert * = $FD44, "EndEscapes must stay at $FD44, where the firmware calls it."
    pha

    ;; Sets the mode bit, with A pushed.
    ;; Also: NOESC1 (IICREF84)
    Set:
    lda #MODE_NO_ESCAPES
    tsb EightyColumns::Mode

    ;; Pulls A and returns.
    ;; Also: NOESC2 (IICREF84)
    Pull:
    pla
    rts

    ; Unused.
    .if ROM_VERSION = 3
    .byte $FE
    .else
    .byte $EA
    .endif
.endproc
