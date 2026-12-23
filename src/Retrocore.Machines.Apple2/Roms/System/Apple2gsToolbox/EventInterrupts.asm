; retrocore: style=strict
;; The Event Manager's handlers of the interrupts ($C58D-$C726).

;; Handles the keyboard's interrupt: posts an event with the key.
;; Out: carry = clear
.proc KeyboardInterrupt
    .a8
    .i8
    lda #0
    pha
    lda l:Keyboard
    and #$7F
    pha
    lda l:KeyModifiers
    pha
    lda #0
    pha
    sta l:KeyboardStrobe
    rep #%00110000
    .a16
    .i16
    jsr MakeModifiers
    pla
    plx
    pea 0
    and #KEY_REPEATED << 8
    bne AutoKey
    pea EVENT_KEY_DOWN
    bra PostIt

    ;; The key is repeated.
    AutoKey:
    pea EVENT_AUTO_KEY

    ;; Posts the event.
    PostIt:
    ; The message has the key, and the modifiers in its high word.
    phy
    phx
.if ROM_VERSION = 3
    jsr TranslateKey
    bcs DropKey
.endif
    ldx #TOOL_POST_EVENT
    jsl ToolDispatcher
    pla
.if ROM_VERSION = 3

    ;; Ends.
    Finish:
.endif
    sep #%00110000
    .a8
    .i8
    clc
    rtl
.if ROM_VERSION = 3

    ;; A dead key gets no event yet.
    DropKey:
    .a16
    .i16
    pla
    pla
    pla
    pla
    bra Finish
.endif
.endproc
.a16
.i16

.if ROM_VERSION = 3
.include "KeyTranslationRom03.asm"
.endif

;; Handles the mouse's interrupt: moves the cursor, and posts an event for a button that has changed.
;; Out: carry = clear
;; Entry:
;;   TakeState = the stack has the mouse's state, the modifiers and <MOUSE_BUTTON_CHANGED>
;;   PostIt = the stack has only the last two
.proc MouseInterrupt
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    pea 0
    ldx #TOOL_SERVE_MOUSE
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    lda l:KeyModifiers
    pha
    lda #0
    pha
    rep #%00110000
    .a16
    .i16
    pea 0
    pea 0
    pea 0
.if ROM_VERSION = 3
    ldx #TOOL_READ_MOUSE2
.else
    ldx #TOOL_READ_MOUSE
.endif
    jsl ToolDispatcher

    ;; Keeps the state.
    TakeState:
    pla
    sta MouseState
    pla
    sta MousePlaceY
    pla
    sta MousePlaceX

    ;; Moves the cursor.
    PostIt:
    lda MousePlaceX
    pha
    lda MousePlaceY
    pha
    jsl CursorVector
    lda 3,s
    and #MOUSE_BUTTON_CHANGED
    bne CheckButton0
    pla
    pla
    bra Finish

    ;; Has button 0 changed?
    CheckButton0:
    jsr MakeModifiers
    pla
    pla
    phy

    ; The button whose event was last, and the room for the result of <PostEvent>.
    pea 0
    pea 0
    tya
    and #BUTTON_0_UP
    bne Button0Up
    lda MouseState

    ; The bit for button 0 at the read before.
    asl a
    asl a
    bcs CheckButton1
    pea EVENT_MOUSE_DOWN
    lda #0
    bra PostButton

    ;; It is up.
    Button0Up:
    lda MouseState
    asl a
    asl a
    bcc CheckButton1
    pea EVENT_MOUSE_UP
    lda #0
    bra PostButton

    ;; Has button 1 changed?
    CheckButton1:
    lda 5,s
    tay
    and #BUTTON_1_UP
    bne Button1Up
    lda MouseState

    ; The bit for button 1 at the read before.
    xba
    lsr a
    bcs Drop
    pea EVENT_MOUSE_DOWN
    lda #1
    bra PostButton

    ;; It is up.
    Button1Up:
    lda MouseState
    xba
    lsr a
    bcc Drop
    pea EVENT_MOUSE_UP
    lda #1

    ;; Posts the event, whose message is the button.
    PostButton:
    phy
    pha
    sta 9,s
    ldx #TOOL_POST_EVENT
    jsl ToolDispatcher

    ; After button 0 comes button 1.
    lda 3,s
    beq CheckButton1

    ;; Takes the variables off the stack.
    Drop:
    pla
    pla
    pla

    ;; Ends.
    Finish:
    sep #%00110000
    .a8
    .i8
    clc
    rtl
.endproc
.a16
.i16

;; Handles Control-Apple-Escape: posts an event for the desk accessories' menu.
;; Out: carry = clear
.proc DeskInterrupt
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    pea 0
    pea EVENT_DESK_ACCESSORY
    pea 0
    pea 0
    ldx #TOOL_POST_EVENT
    jsl ToolDispatcher
    pla
    sep #%00110000
    .a8
    .i8
    clc
    rtl
.endproc
.a16
.i16

;; Handles the flush of the keyboard's buffer: takes the keys' events out of the queue.
;; Out: carry = clear
.proc FlushInterrupt
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    pea 0
    pea (1 << EVENT_KEY_DOWN) | (1 << EVENT_AUTO_KEY)
    pea 0
    ldx #TOOL_FLUSH_EVENTS
    jsl ToolDispatcher
    pla
    sep #%00110000
    .a8
    .i8
    clc
    rtl
.endproc
.a16
.i16

;; The heartbeat task that reads a mouse without interrupts. It goes on as <MouseInterrupt> if the mouse has moved or
;; a button has changed.
.proc MouseTask
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda #1
    sta MouseHeartBeat + 4
    pea 0
    sep #%00110000
    .a8
    .i8
    lda l:KeyModifiers
    pha
    lda #0
    pha
    rep #%00110000
    .a16
    .i16
    pea 0
    pea 0
    pea 0
.if ROM_VERSION = 3
    ldx #TOOL_READ_MOUSE2
.else
    ldx #TOOL_READ_MOUSE
.endif
    jsl ToolDispatcher
    ldy #0
    lda 1,s
    and #MOUSE_HAS_MOVED
    beq CheckButton0
    lda 9,s
    ora #MOUSE_PLACE_CHANGED
    sta 9,s
    iny

    ;; Was button 0 down, and is it?
    CheckButton0:
    lda 1,s

    ; Bit 7 has the button's state now, and bit 6 the one before.
    asl a
    bcc IsUp0
    asl a
    bcc ButtonChanged
    bcs CheckButton1

    ;; It is up now.
    IsUp0:
    asl a
    bcs ButtonChanged

    ;; The same for button 1.
    CheckButton1:
    lda 1,s
    xba
    tax
    and #MOUSE_BUTTON_1_DOWN >> 8
    beq IsUp1
    txa
    lsr a
    bcc ButtonChanged
    bcs Finish

    ;; It is up now.
    IsUp1:
    txa
    lsr a
    bcc Finish

    ;; A button has changed.
    ButtonChanged:
    lda 9,s
    ora #MOUSE_BUTTON_CHANGED
    sta 9,s
    iny

    ;; Y counts the changes.
    Finish:
    tya
    beq Drop
    jmp MouseInterrupt::TakeState

    ;; Nothing has changed.
    Drop:
    pla
    pla
    pla
    pla
    pla
    sep #%00110000
    .a8
    .i8
    rtl
.endproc
.a16
.i16

.if ROM_VERSION = 3
.include "EventKeysRom03.asm"
.endif
