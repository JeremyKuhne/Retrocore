; retrocore: style=strict
;; The calls that change the order of the windows, and which are visible.

;; BringToFront: puts a window before all others, without making it the active one.
;; Out: A = 0, carry = clear
.proc BringToFront
    jsr BeginWindowCall
    lda #0
    bra SelectWindow::ToFront
.endproc

;; SelectWindow: makes a window the first and the active one.
;;
;; Where the window is visible and another one was active, the call doesn't draw more than it has to. Other cases use
;; <ReorderWindow>.
;; Out: A = 0, carry = clear
.proc SelectWindow
    ;; The pointer to the window: its low word.
    WindowLow = $09

    ;; Its high word.
    WindowHigh = $0B

    ;; The handle of the region of the window.
    Region = $DE

    jsl IncrementBusyVector
    phd
    tcd
    lda WindowLow,s
    sec
    sbc #WINDOW_POINTER_PORT
    sta Subject
    lda WindowHigh,s
    sbc #0
    sta Subject + 2
    lda FirstWindow
    ldx FirstWindow + 2
    bra HasNext

    ;; Is this the window? One that isn't in the list is left alone.
    CheckWindow:
    lda WindowPointer
    cmp Subject
    bne GoOn
    lda WindowPointer + 2
    cmp Subject + 2
    beq Found

    ;; It isn't: goes on with the next one.
    GoOn:
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tax
    lda [WindowPointer]

    ;; Is there another?
    HasNext:
    sta WindowPointer
    stx WindowPointer + 2
    ora WindowPointer + 2
    bne CheckWindow
    brl End

    ;; It is.
    Found:
    jsr IsWindowVisible
    beq Plainly
    lda FirstWindow
    ldx FirstWindow + 2
    cmp WindowPointer
    bne CheckFirst
    cpx WindowPointer + 2
    beq Plainly

    ;; Is the first window visible, and the active one?
    CheckFirst:
    sta WindowPointer
    stx WindowPointer + 2
    jsr IsWindowVisible
    beq Plainly
    lda [WindowPointer],y
    and #FRAME_HIGHLIGHTED
    bne Quickly

    ;; It isn't, or the window itself is the first: uses the way of <BringToFront>.
    Plainly:
    lda Subject
    ldx Subject + 2
    sta WindowPointer
    stx WindowPointer + 2
    lda #ORDER_ACTIVATE

    ;; Puts the window before all others.
    ToFront:
    ldx #NO_WINDOW
    txy
    jsr ReorderWindow
    brl End

    ;; The first window isn't the active one any more.
    Quickly:
    jsr UseWindowPort
    jsr ClipToDesktop
    jsr ClearHighlighted
    jsr Deactivate
    jsr DrawFrame
    ldy #WINDOW_STRUCTURE + 2
    lda [Subject],y
    sta Region + 2
    dey
    dey
    lda [Subject],y
    sta Region
    lda FirstWindow
    ldx FirstWindow + 2

    ;; Each window before the one selected loses the part that this one covers now.
    NextBefore:
    sta WindowPointer
    stx WindowPointer + 2
    cmp Subject
    bne CheckVisible
    cpx Subject + 2
    beq ReachedIt

    ;; Is it visible?
    CheckVisible:
    jsr IsWindowVisible
    beq GoOnBefore
    lda Region
    ldx Region + 2
    jsr RegionToPort
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    pei (Region + 2)
    pei (Region)
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    lda Region
    ldx Region + 2
    jsr RegionToScreen

    ;; Goes on with the next one.
    GoOnBefore:
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tax
    lda [WindowPointer]
    bra NextBefore

    ;; Puts the window first. What was not visible of its content is to be drawn.
    ReachedIt:
    jsr RemoveFromList
    lda #NO_WINDOW
    sta Subject
    sta Subject + 2
    jsr InsertInList
    jsr NewWorkRegion
    ldy #WINDOW_VISIBLE + 2
    lda [WindowPointer],y
    tax
    dey
    dey
    lda [WindowPointer],y
    jsr RegionToScreen
    ldy #WINDOW_CONTENT + 2
    jsr PushWindowLong
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    pei (WorkRegion + 2)
    pei (WorkRegion)
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    pei (WorkRegion + 2)
    pei (WorkRegion)
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldx #TOOL_UNION_RGN
    jsl ToolDispatcher
    ldy #WINDOW_CONTENT + 2
    jsr PushWindowLong
    jsr PushDesktopRegion
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    ldy #WINDOW_VISIBLE + 2
    lda [WindowPointer],y
    tax
    dey
    dey
    lda [WindowPointer],y
    jsr RegionToPort
    jsr SetHighlighted
    jsr Activate
    jsr DrawFrame
    pei (WorkRegion + 2)
    pei (WorkRegion)
    lda WindowPointer
    ldx WindowPointer + 2
    clc
    adc #WINDOW_BACKGROUND
    bcc HasPattern
    inx

    ;; The pointer to its background pattern is right.
    HasPattern:
    phx
    pha
    ldx #TOOL_FILL_RGN
    jsl ToolDispatcher
    jsr DisposeWorkRegion
    jsr RestorePort

    ;; Ends the call.
    End:
    phb
    brl EndWithLong & $FFFF
.endproc

;; Has a region be in the coordinates of the window's port.
;; In: A = the low word of its handle, X = its high word
.proc RegionToPort
    phx
    pha
    ldy #WINDOW_BOUNDS_LEFT
    jsr PushWindowLong
    bra RegionToScreen::Move
.endproc

;; Has a region of the window's port be in the coordinates of the screen.
;; In: A = the low word of its handle, X = its high word
.proc RegionToScreen
    phx
    pha
    ldy #WINDOW_BOUNDS_LEFT
    lda [WindowPointer],y
    eor #$FFFF
    inc a
    pha
    dey
    dey
    lda [WindowPointer],y
    eor #$FFFF
    inc a
    pha

    ;; The handle and the change are on the stack.
    Move:
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    rts
.endproc

;; Draws all of the window's frame.
.proc DrawFrame
    jsr LoadFrame
    stz MessageArgument
    stz MessageArgument + 2
    ldx #WINDOW_MESSAGE_DRAW
    jsr SendWindowMessage
    brl EndFrame
.endproc

;; SendBehind: puts a window behind another, or with -2 behind all others. With -1 it is the first one.
;; Out: A = 0, carry = clear
.proc SendBehind
    jsr BeginWindowCall
    jsr LoadBehind
    tay
    lda #ORDER_ACTIVATE
    jsr ReorderWindow
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; Changes the pointer to a window in <Subject> to one to its record, unless it is negative.
;; Out: A = its low word, X = its high word
.proc LoadBehind
    lda Subject
    ldx Subject + 2
    bmi Exit
    sec
    sbc #WINDOW_POINTER_PORT
    bcs Store
    dex

    ;; The pointer is right.
    Store:
    sta Subject
    stx Subject + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Puts the window behind another, and draws what changes.
;; In: A = <ORDER_ACTIVATE> to have the first visible window be the active one, with bit 15 if the window wasn't
;;   visible before, Y = the low word of the pointer to the record of the window to put it behind, or of one of the two
;;   special places, X = its high word
.proc ReorderWindow
    ;; The pointer to the record of the next window until now: its low word.
    NextLow = $01

    ;; Its high word.
    NextHigh = $03

    ;; The window to put it behind: the low word.
    BehindLow = $05

    ;; The high word.
    BehindHigh = $07

    ;; The flags.
    Flags = $09

    ;; Not 0 once the first visible window has been found.
    HasActive = $DE

    pha
    sty Subject
    stx Subject + 2
    phx
    phy
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    pha
    lda [WindowPointer]
    pha
    jsr UseWindowPort
    jsr NewWorkRegion
    lda Flags,s
    bmi MoveIt
    jsr IsWindowVisible
    beq MoveIt
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr RemoveFrontWindows
    jsr PushClip
    jsr PushWorkRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher

    ;; Takes the window out of the list, and puts it in at its new place.
    MoveIt:
    jsr RemoveFromList
    bpl WasFound
    brl End

    ;; It was in the list.
    WasFound:
    lda BehindLow,s
    sta Subject
    lda BehindHigh,s
    sta Subject + 2
    jsr InsertInList
    jsr IsWindowVisible
    bne IsVisible
    brl End

    ;; It is visible.
    IsVisible:
    lda #NO_WINDOW
    cmp BehindLow,s
    bne IsBehind
    cmp BehindHigh,s
    bne IsBehind

    ; What A and X have for the next call isn't used there.
    lda NextHigh,s
    tax
    lda NextLow,s
    bra FindChange

    ;; It goes behind another one: A and X are 0.
    IsBehind:
    inc a
    tax

    ;; What the window has more or less than before is to be drawn.
    FindChange:
    jsr FindVisibleRegions
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr RemoveFrontWindows
    jsr PushWorkRegion
    jsr PushClip
    jsr PushWorkRegion
    ldx #TOOL_XOR_RGN
    jsl ToolDispatcher
    lda Flags,s
    and #ORDER_ACTIVATE
    beq DrawRest
    stz HasActive
    lda FirstWindow
    ldx FirstWindow + 2
    bra HasNext

    ;; Is this window visible, and should it be the active one?
    CheckActive:
    jsr IsWindowVisible
    beq GoOn
    lda [WindowPointer],y
    and #FRAME_HIGHLIGHTED
    ldx HasActive
    bne NotFirst
    tax
    bne DrawRest
    inc HasActive
    jsr SetHighlighted
    jsr Activate
    bra DrawIt

    ;; It isn't the first one that is visible: it shouldn't be.
    NotFirst:
    tax
    beq GoOn
    jsr ClearHighlighted
    jsr Deactivate

    ;; Draws its frame, which has changed.
    DrawIt:
    jsr DrawChangedFrame

    ;; Goes on with the next one.
    GoOn:
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tax
    lda [WindowPointer]

    ;; Is there another?
    HasNext:
    sta WindowPointer
    stx WindowPointer + 2
    ora WindowPointer + 2
    bne CheckActive

    ;; Draws what is left.
    DrawRest:
    lda FirstWindow
    sta WindowPointer
    lda FirstWindow + 2
    sta WindowPointer + 2
    jsr DrawUncovered

    ;; Frees the region, and returns.
    End:
    jsr DisposeWorkRegion
    jsr ResetOrigin
    jsr RestorePort
    pla
    pla
    pla
    pla
    pla
    rts
.endproc

;; Draws the frame of the window in its new state, and takes it from the region that is to be drawn.
.proc DrawChangedFrame
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    ldy #WINDOW_CONTENT + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    jsr RemoveFrontWindows
    jsr PushWorkRegion
    jsr PushClip
    jsr PushWorkRegion
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    brl DrawChanged
.endproc

;; ShowWindow: makes a window visible. If no other one before it is, it becomes the active one.
;; Out: A = 0, carry = clear
.proc ShowWindow
    jsr BeginWindowCall
    jsr IsWindowVisible
    bne End
    lda FirstWindow + 2
    ldx FirstWindow

    ;; Is there a window before it?
    CheckBefore:
    cmp WindowPointer + 2
    bne IsBefore
    cpx WindowPointer
    beq IsFirst

    ;; There is. Is it visible?
    IsBefore:
    stx Subject
    sta Subject + 2
    ldy #WINDOW_FRAME
    lda [Subject],y
    and #FRAME_VISIBLE
    bne Show
    lda [Subject]
    tax
    ldy #WINDOW_NEXT + 2
    ora [Subject],y
    beq End
    lda [Subject],y
    bra CheckBefore

    ;; There is none that is visible.
    IsFirst:
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    ora #FRAME_VISIBLE
    sta [WindowPointer],y
    lda #$8000 | ORDER_ACTIVATE
    ldx #NO_WINDOW
    txy
    jsr ReorderWindow
    bra End

    ;; Draws it where it is.
    Show:
    pea FRAME_VISIBLE
    jsr LoadWindowPointer
    phx
    pha
    ldx #TOOL_SHOW_HIDE
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    phb
    brl EndWithLong & $FFFF
.endproc

;; HideWindow: makes a window invisible. If it was the first one, the next visible one becomes the active one.
;; Out: A = 0, carry = clear
.proc HideWindow
    ;; The pointer to the window: its low word.
    WindowLow = $09

    ;; Its high word.
    WindowHigh = $0B

    ;; Each half of it, as it is pushed.
    WindowPart = $11

    jsr BeginWindowCall
    jsr IsWindowVisible
    beq End
    jsr LoadFirstVisible
    jsr ToWindowPointer
    phx
    pha
    pea 0
    lda WindowPart,s
    pha
    lda WindowPart,s
    pha
    ldx #TOOL_SHOW_HIDE
    jsl ToolDispatcher
    pla
    plx
    cmp WindowLow,s
    bne End
    txa
    cmp WindowHigh,s
    bne End
    jsr LoadFirstVisible
    beq End
    jsr ToWindowPointer
    phx
    pha
    ldx #TOOL_SELECT_WINDOW
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    phb
    brl EndWithLong & $FFFF
.endproc

;; ShowHide: makes a window visible or invisible, and leaves the order as it is. No window gets an
;; event for being active, but one that is hidden isn't highlighted any more.
;; Out: A = 0, carry = clear
.proc ShowHide
    ;; Not 0 to make it visible.
    Show = $0D

    ;; <FRAME_VISIBLE> for a visible window, or 0.
    NewState = $AE

    jsr BeginWindowCall
    lda Show,s
    beq HasState
    lda #FRAME_VISIBLE

    ;; A has the state.
    HasState:
    sta NewState
    tax
    jsr IsWindowVisible
    eor NewState
    beq End
    lda [WindowPointer],y
    eor #FRAME_VISIBLE
    cpx #0
    bne StoreState
    and #$FFFF - FRAME_HIGHLIGHTED

    ;; Stores the frame's bits.
    StoreState:
    sta [WindowPointer],y
    txa
    bne Draw
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldx #TOOL_SET_EMPTY_RGN
    jsl ToolDispatcher

    ;; Draws the window, or what it leaves.
    Draw:
    jsr UseWindowPort
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr RemoveFrontWindows
    bne Finish
    jsr NewWorkRegion
    jsr PushClip
    jsr PushWorkRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    lda FirstWindow
    sta WindowPointer
    lda FirstWindow + 2
    sta WindowPointer + 2
    jsr DrawUncovered
    jsr DisposeWorkRegion

    ;; Finds the visible regions.
    Finish:
    jsr FindVisibleRegions
    jsr RestorePort

    ;; Ends the call.
    End:
    phb
    brl EndWithThreeWords & $FFFF
.endproc

;; Has an event come for the window being the active one, through <ToolPatchVector>.
.proc Activate
    ldx #2
    jml ToolPatchVector

    ;; The vector comes here.
    Start:
    inc ActivateCount
    jsr LoadWindowPointer
    sta ActivatedWindow
    stx ActivatedWindow + 2
    rts
.endproc

;; Has an event come for the window not being the active one any more, through <ToolPatchVector>.
.proc Deactivate
    ldx #4
    jml ToolPatchVector

    ;; The vector comes here.
    Start:
    inc DeactivateCount
    jsr LoadWindowPointer
    sta DeactivatedWindow
    stx DeactivatedWindow + 2
    rts
.endproc

;; Has the window's frame be that of an active one.
.proc SetHighlighted
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    ora #FRAME_HIGHLIGHTED
    bra ClearHighlighted::Store
.endproc

;; Has the window's frame be that of one that isn't active.
.proc ClearHighlighted
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    and #$FFFF - FRAME_HIGHLIGHTED

    ;; Stores the frame's bits.
    Store:
    sta [WindowPointer],y
    rts
.endproc

;; Takes the window out of the list.
;; Out: negative = set if it isn't there
.proc RemoveFromList
    jsr FindBefore
    bmi Exit
    php
    ldy #WINDOW_NEXT
    lda [WindowPointer],y
    sta [Subject],y
    iny
    iny
    lda [WindowPointer],y
    sta [Subject],y
    plp

    ;; Returns.
    Exit:
    rts
.endproc

;; Puts the window in the list behind the one in <Subject>, or with one of the two special places before or behind all
;; others.
.proc InsertInList
    lda Subject + 2
    bpl Insert
    lda Subject
    cmp #LAST_PLACE
    beq AtEnd

    ;; The place is the start of the list.
    AtStart:
    stz Subject + 2
    tdc
    clc
    adc #FirstWindow
    sta Subject
    bra Insert

    ;; Looks for the last window.
    AtEnd:
    stz Subject + 2
    ldx FirstWindow
    lda FirstWindow + 1
    beq AtStart
    ldy #1

    ;; Has this one another behind it?
    NextWindow:
    stx Subject
    sta Subject + 1
    lda [Subject]
    tax
    lda [Subject],y
    bne NextWindow

    ;; Subject has the record, or the start of the list, that is to point to the window.
    Insert:
    ldy #WINDOW_NEXT + 2
    lda [Subject],y
    sta [WindowPointer],y
    lda WindowPointer + 2
    sta [Subject],y
    lda [Subject]
    sta [WindowPointer]
    lda WindowPointer
    sta [Subject]
    rts
.endproc

;; HiliteWindow: draws a window's frame as that of an active one, or as one that isn't. The low word of <Subject> has
;; the caller's word.
;; Out: A = 0, carry = clear
.proc HiliteWindow
    jsr BeginWindowCall
    jsr UseWindowPort
    lda Subject
    bne Highlight
    jsr ClearHighlighted
    bra Draw

    ;; It is to be the one of an active window.
    Highlight:
    jsr SetHighlighted

    ;; Draws it.
    Draw:
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr RemoveFrontWindows
    jsr DrawChanged
    jsr RestorePort
    phb
    brl EndWithThreeWords & $FFFF
.endproc

;; Draws the window's frame, for a frame whose state has changed.
.proc DrawChanged
    jsr LoadFrame
    ldy #GLOBALS_HAS_DRAW_PART
    lda [GlobalPointer],y
    beq HasPart
    lda #DRAW_OTHER

    ;; A has the part to draw.
    HasPart:
    sta MessageArgument
    stz MessageArgument + 2
    ldx #WINDOW_MESSAGE_DRAW
    jsr SendWindowMessage
    brl EndFrame
.endproc

;; Copies the rectangle in <BoxTop> to <OtherTop>.
.proc CopyBox
    ldx #6

    ;; The next word, from the end.
    CopyWord:
    lda BoxTop,x
    sta OtherTop,x
    dex
    dex
    bpl CopyWord
    rts
.endproc
