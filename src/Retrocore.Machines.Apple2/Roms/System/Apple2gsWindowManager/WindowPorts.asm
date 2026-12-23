; retrocore: style=strict
;; How the definition procedure of a window is called, the ports, and the list of the windows.

;; Has the Window Manager's port be right for the window's frame: the origin is at the window's top left corner, and
;; the port's record has the first control of the frame and its bits.
.proc LoadFrame
    jsr UseWindowPort
    jsr LoadWindowBox
    lda BoxLeft
    eor #$FFFF
    inc a
    tax
    lda BoxTop
    eor #$FFFF
    inc a
    jsr ResetOrigin::SetTo
    jsr PushClip
    lda BoxLeft
    eor #$FFFF
    inc a
    pha
    lda BoxTop
    eor #$FFFF
    inc a
    pha
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    ldy #WINDOW_FRAME_CONTROLS
    lda [WindowPointer],y
    tax
    iny
    iny
    lda [WindowPointer],y
    ldy #GLOBALS_CONTROLS + 2
    sta [GlobalPointer],y
    dey
    dey
    txa
    sta [GlobalPointer],y
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    and #$FFFF - FRAME_CONTROLS_INDEPENDENT
    ldy #GLOBALS_FRAME
    sta [GlobalPointer],y
    rts
.endproc

;; Ends what <LoadFrame> began: puts the origin and the clipping region back.
.proc EndFrame
    jsr PushClip
    ldy #GLOBALS_PORT + 10

    ;; The left side of the port's bounds, and then the top.
    NextSide:
    lda [GlobalPointer],y
    eor #$FFFF
    inc a
    pha
    dey
    dey
    cpy #GLOBALS_PORT + 8
    beq NextSide
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    jsr ResetOrigin
    brl RestorePort
.endproc

;; Sends a message to the window's definition procedure.
;; In: X = the message, MessageArgument = the long word for it
;; Out: A = the low word of the result, X = its high word, carry = set for an error
.proc SendWindowMessage
    ldy #WINDOW_DEFINITION + 1
    lda [WindowPointer],y
    pha
    dey
    lda [WindowPointer],y
    ply
.endproc

;; Sends a message to a definition procedure.
;; In: A = the two low bytes of the address, Y = the two high ones, X = the message
;; Out: A = the low word of the result, X = its high word, carry = set for an error
.proc CallDefinition
    pha
    pha
    pei (GlobalPointer + 2)
    pei (GlobalPointer)
    phx
    pei (WindowPointer + 2)
    pei (WindowPointer)
    pei (MessageArgument + 2)
    pei (MessageArgument)
    tyx
    jsl FIRMWARE_BANK + CallRoutine
    pla
    plx
    rts
.endproc

;; Has the Window Manager's port be the port, and keeps the one that is.
.proc UseWindowPort
    jsr KeepPort
    jsr PushWindowPort
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    rts
.endproc

;; Keeps the port, unless a caller has done so already.
.proc KeepPort
    inc PortCount
    lda KeptPort
    ora KeptPort + 2
    bne Exit
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    sta KeptPort
    pla
    sta KeptPort + 2

    ;; It is there.
    Exit:
    rts
.endproc

;; Has the kept port be the port again, once as many have ended as have begun.
.proc RestorePort
    lda KeptPort
    tay
    ldx KeptPort + 2
    ora KeptPort + 2
    beq Exit
    dec PortCount
    bne Exit
    phx
    phy
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    stz KeptPort
    stz KeptPort + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Has <Subject> be the pointer to the window behind it. Nothing calls this.
.proc LoadNextSubject
    ldy #WINDOW_NEXT + 2
    lda [Subject],y
    tay
    lda [Subject]
    sta Subject
    sty Subject + 2
    rts
.endproc

;; Has the window be the one whose port is the port.
.proc LoadPortWindow
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    plx
    brl BeginWindowCall::LoadRecord
.endproc

;; Finds the first visible window.
;; Out: A = the low word of the pointer to its record, X = its high word, zero = set without one
.proc LoadFirstVisible
    ldx FirstWindow + 2
    lda FirstWindow
    bra CheckWindow

    ;; Goes on with the next window.
    NextWindow:
    ldy #WINDOW_NEXT + 2
    lda [SearchPointer],y
    tax
    lda [SearchPointer]

    ;; Is this one visible?
    CheckWindow:
    sta SearchPointer
    stx SearchPointer + 2
    ora SearchPointer + 2
    beq Exit
    ldy #WINDOW_FRAME
    lda [SearchPointer],y
    and #FRAME_VISIBLE
    beq NextWindow
    php
    lda SearchPointer
    ldx SearchPointer + 2
    plp

    ;; Returns.
    Exit:
    rts
.endproc

;; Finds the place in the list with the pointer to the window: the start of the list, or the record of the window
;; before it.
;; Out: Subject = the pointer to the place, Y = 1 for the start and 0 for a record, negative = set if the window isn't
;;   in the list
.proc FindBefore
    lda FirstWindow
    ldx FirstWindow + 2
    cmp WindowPointer
    bne CheckWindow
    cpx WindowPointer + 2
    bne CheckWindow
    lda #0
    sta Subject + 2
    tdc
    ora #FirstWindow
    sta Subject
    ldy #1
    rts

    ;; Is this one there?
    CheckWindow:
    sta Subject
    stx Subject + 2
    ora Subject + 2
    bne IsWindow
    ldy #$FFFF
    rts

    ;; Is the window behind it the one?
    IsWindow:
    ldy #WINDOW_NEXT
    lda WindowPointer
    cmp [Subject],y
    bne GoOn
    iny
    iny
    lda WindowPointer + 2
    cmp [Subject],y
    beq Found

    ;; Goes on with the next one.
    GoOn:
    ldy #WINDOW_NEXT + 2
    lda [Subject],y
    tax
    dey
    dey
    lda [Subject],y
    bra CheckWindow

    ;; It is.
    Found:
    lda Subject
    ldx Subject + 2
    ldy #0
    rts
.endproc

;; Opens the Window Manager's port.
.proc OpenWindowPort
    ldx #TOOL_OPEN_PORT
    bra CloseWindowPort::Call
.endproc

;; Closes it.
.proc CloseWindowPort
    ldx #TOOL_CLOSE_PORT

    ;; X has the number of the call.
    Call:
    jsr PushWindowPort
    jsl ToolDispatcher
    rts
.endproc
