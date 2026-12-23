; retrocore: style=strict
;; The calls that find where the mouse is, and follow it in a window's boxes.

;; FindWindow: finds the window and its part at a place on the screen. The caller's result is the part, as
;; <FOUND_CONTENT>, with bit 15 for a desk accessory's window.
;; Out: A = 0, carry = clear
.proc FindWindow
    ;; The place: its line.
    Line = $09

    ;; Its column.
    Column = $0B

    ;; The pointer to the room for the pointer to the window: its low word.
    PointerLow = $0D

    ;; Its high word.
    PointerHigh = $0F

    ;; The part.
    Result = $11

    jsl IncrementBusyVector
    phd
    tcd
    jsr ClipToDesktop
    pha
    pea 0
    tsc
    clc
    adc #Line + 4
    pha
    pei (DesktopRegion + 2)
    pei (DesktopRegion)
    ldx #TOOL_PT_IN_RGN
    jsl ToolDispatcher
    lda #FOUND_MENU_BAR
    plx
    beq StoreResult
    ldx FirstWindow
    lda FirstWindow + 2
    bra HasNext

    ;; Is the place in this window?
    CheckWindow:
    jsr IsWindowVisible
    beq NextWindow
    lda Column,s
    tax
    lda Line,s
    jsr HitWindow
    tax
    beq NextWindow
    sta Result,s
    ldy #WINDOW_SYSTEM_FLAG
    lda [WindowPointer],y
    and #WINDOW_SYSTEM
    ora Result,s
    bra StoreResult

    ;; It isn't: goes on with the next one.
    NextWindow:
    ldy #WINDOW_NEXT
    lda [WindowPointer],y
    tax
    iny
    iny
    lda [WindowPointer],y

    ;; Is there another?
    HasNext:
    sta WindowPointer + 2
    stx WindowPointer
    ora WindowPointer
    bne CheckWindow
    lda #FOUND_DESKTOP

    ;; Stores the part, and the pointer to the window or 0. For the menu bar, the pointer is the one that an earlier
    ;; call has left, where the *Toolbox Reference* has 0.
    StoreResult:
    sta Result,s
    lda PointerLow,s
    sta Subject
    lda PointerHigh,s
    sta Subject + 2
    jsr LoadWindowPointer
    sta [Subject]
    ldy #2
    txa
    sta [Subject],y
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; Finds the part of a window at a place.
;; In: A = the line, X = the column
;; Out: A = the part, 0 for none
.proc HitWindow
    sta MouseLine
    stx MouseColumn
    ldy #WINDOW_STRUCTURE + 2
    jsr IsInRegion
    bne IsInside
    lda #0
    rts

    ;; It is in the window. Is it in its content?
    IsInside:
    ldy #WINDOW_CONTENT + 2
    jsr IsInRegion
    beq InFrame
    lda #FOUND_CONTENT
    rts

    ;; It is in the frame: the definition procedure knows the part. The place is one in the frame's own coordinates.
    InFrame:
    jsr LoadWindowBox
    lda MouseLine
    sec
    sbc BoxTop
    sta MessageArgument
    lda MouseColumn
    sec
    sbc BoxLeft
    sta MessageArgument + 2
    jsr LoadFrame
    ldx #1
    jsr SendWindowMessage
    pha
    jsr EndFrame
    pla
    rts
.endproc

;; Is the place in <MouseLine> in a region of the window?
;; In: Y = the place of its handle's high word
;; Out: zero = clear if it is
.proc IsInRegion
    pha
    jsr PushMousePlace
    jsr PushWindowLong
    ldx #TOOL_PT_IN_RGN
    jsl ToolDispatcher
    pla
    rts
.endproc

;; Is a place in the rectangle in <OtherTop>? Nothing calls this.
;; In: A = the line, X = the column
;; Out: A = 1 if it is and 0 if it isn't
.proc IsInBox
    ldy #0
    bit OtherTop
    bmi CheckBottom
    cmp OtherTop
    bcc Exit

    ;; It isn't above the rectangle.
    CheckBottom:
    bit OtherBottom
    bmi Exit
    cmp OtherBottom
    bcs Exit
    bit OtherLeft
    bmi CheckRight
    cpx OtherLeft
    bcc Exit

    ;; It isn't left of it either.
    CheckRight:
    bit OtherRight
    bmi Exit
    cpx OtherRight
    bcs Exit
    iny

    ;; Gives the result.
    Exit:
    tya
    rts
.endproc

;; TrackZoom: follows the mouse while its button is down in a window's zoom box. The caller's result isn't 0 if it was
;; released there.
;; Out: A = 0, carry = clear
.proc TrackZoom
    jsr BeginWindowCall
    lda #FOUND_ZOOM
    bra TrackGoAway::Track
.endproc

;; TrackGoAway: follows the mouse while its button is down in a window's close box. The caller's result isn't 0 if it
;; was released there.
;; Out: A = 0, carry = clear
.proc TrackGoAway
    ;; The place where the button went down: its line.
    Line = $0D

    ;; Its column.
    Column = $0F

    ;; The caller's result.
    Result = $11

    ;; The mouse's line, for the definition procedure.
    HitLine = $C4

    ;; Its column.
    HitColumn = $C6

    jsr BeginWindowCall
    lda #FOUND_CLOSE

    ;; Follows the mouse in the part in A.
    Track:
    sta TrackedPart
    lda #0
    sta Result,s
    jsr RemoveFrontWindows
    jsr LoadFrame
    lda Line,s
    sta HitLine
    lda Column,s
    sta HitColumn
    jsr PushMessageArgument
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    jsr ShowHit
    lda Result,s
    beq End

    ;; Has the box be highlighted while the mouse is in it.
    NextPlace:
    jsr WaitForMouse
    sty HitLine
    sta HitColumn
    bne Released
    jsr ShowHit
    bra NextPlace

    ;; The button is up: has it not be highlighted any more.
    Released:
    jsr ShowHit
    lda #0
    jsr DrawPart

    ;; Ends the call.
    End:
    jsr EndFrame
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; Has the box be highlighted if the mouse is in it, unless it already is as it should be.
.proc ShowHit
    ;; The state of the box: $FFFF for highlighted, and 0 for not.
    State = $13

    ldx #WINDOW_MESSAGE_HIT
    jsr SendWindowMessage
    ldx #0
    cmp TrackedPart
    bne HasState
    ldx #$FFFF

    ;; X has the state.
    HasState:
    txa
    cmp State,s
    beq DrawPart::Exit
    sta State,s
.endproc

;; Draws the box in one of its states.
;; In: A = the state
.proc DrawPart
    pei (TrackGoAway::HitColumn)
    pei (TrackGoAway::HitLine)
    sta TrackGoAway::HitColumn
    lda TrackedPart
    sec
    sbc #FOUND_CLOSE - 1
    sta TrackGoAway::HitLine
    pei (BoxBottom)
    pei (BoxRight)
    ldx #WINDOW_MESSAGE_DRAW
    jsr SendWindowMessage
    pla
    sta BoxRight
    pla
    sta BoxBottom
    stz BoxTop
    stz BoxLeft
    pla
    sta TrackGoAway::HitLine
    pla
    sta TrackGoAway::HitColumn

    ;; Returns.
    Exit:
    rts
.endproc
