; retrocore: style=strict
;; The calls for what is to be drawn, and the drawing of what windows uncover.

;; CheckUpdate: finds a visible window with something to be drawn, and makes an update event for it. The caller's
;; result is 0 if there is none.
;; Out: A = 0, carry = clear
.proc CheckUpdate
    ;; The pointer to the event record.
    EventPointer = $09

    ;; Not 0 for an event.
    Result = $0D

    jsl IncrementBusyVector
    phd
    tcd
    lda EventPointer,s
    sta Subject
    lda EventPointer + 2,s
    sta Subject + 2
    lda FirstWindow
    ldx FirstWindow + 2

    ;; Is this window visible, with a region to draw that isn't empty?
    CheckWindow:
    stx WindowPointer + 2
    sta WindowPointer
    ora WindowPointer + 2
    beq End
    jsr IsWindowVisible
    beq NextWindow
    pha
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldx #TOOL_EMPTY_RGN
    jsl ToolDispatcher
    pla
    bne NextWindow
    lda #EVENT_UPDATE
    sta [Subject]
    jsr LoadWindowPointer
    ldy #2
    sta [Subject],y
    iny
    iny
    txa
    sta [Subject],y
    lda #$FFFF
    bra End

    ;; Goes on with the next one.
    NextWindow:
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tax
    lda [WindowPointer]
    bra CheckWindow

    ;; Stores the result.
    End:
    sta Result,s
    phb
    jmp EndWithLong & $FFFF
.endproc

;; RefreshDesktop: draws the desktop and all windows again, in a rectangle or everywhere.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, or 2 with carry set for a tool set that hasn't started
.proc RefreshDesktop
    ;; The pointer to the rectangle, or 0.
    BoxPointer = $09

    tax
    bne IsActive
    lda #2
    sec
    rtl

    ;; The tool set is active.
    IsActive:
    jsl IncrementBusyVector
    phd
    tcd
    lda BoxPointer + 2,s
    tay
    lda BoxPointer,s
    tax
    bne HasBox
    tya
    bne HasBox
    jsr PushClipBox
    plx
    ply

    ;; The pointer to the rectangle is in X and Y.
    HasBox:
    sty Work + 2
    stx Work
    jsr NewWorkRegion
    jsr PushWorkRegion
    pei (Work + 2)
    pei (Work)
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    jsr UseWindowPort
    jsr ClipToDesktop
    pei (DesktopRegion + 2)
    pei (DesktopRegion)
    jsr PushWorkRegion
    jsr PushWorkRegion
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    lda FirstWindow
    sta WindowPointer
    lda FirstWindow + 2
    sta WindowPointer + 2
    jsr DrawUncovered
    jsr DisposeWorkRegion
    jsr RestorePort
    phb
    jmp EndWithLong & $FFFF
.endproc

;; WindVersion: puts the tool set's version in the caller's result.
;; Out: A = 0, carry = clear
.proc WindVersion
    ;; The caller's result.
    Result = $07

    lda #WINDOW_VERSION
    sta Result,s
    brl WindBootInit
.endproc

;; GetWMgrPort: puts the pointer to the Window Manager's port in the caller's result.
;; Out: A = 0, carry = clear
.proc GetWMgrPort
    jsl IncrementBusyVector
    phd
    tcd
    jsr PushWindowPort
    pla
    plx
    bra GetFirstWindow::StoreResult
.endproc

;; FrontWindow: puts the pointer to the first visible window in the caller's result, or 0.
;; Out: A = 0, carry = clear
.proc FrontWindow
    jsl IncrementBusyVector
    phd
    tcd
    jsr LoadFirstVisible
    jsr ToWindowPointer
    bra GetFirstWindow::StoreResult
.endproc

;; GetFirstWindow: puts the pointer to the first window in the caller's result, or 0, even if it isn't visible.
;; Out: A = 0, carry = clear
.proc GetFirstWindow
    ;; The caller's result.
    Result = $09

    jsl IncrementBusyVector
    phd
    tcd
    lda FirstWindow
    ldx FirstWindow + 2
    bne HasWindow
    tay
    beq StoreResult

    ;; There is one.
    HasWindow:
    clc
    adc #WINDOW_POINTER_PORT
    bcc StoreResult
    inx

    ;; Stores the result.
    StoreResult:
    sta Result,s
    txa
    sta Result + 2,s
    phb
    jmp EndWithNone & $FFFF
.endproc

;; SetWindowIcons: has a font be the one with the icons, unless its handle is negative. The caller's result is the one
;; before.
;; Out: A = 0, carry = clear
.proc SetWindowIcons
    ;; The font's handle.
    NewIcons = $09

    ;; The handle of the font before.
    Result = $0D

    jsl IncrementBusyVector
    phd
    tcd
    ldy #GLOBALS_ICONS
    lda [GlobalPointer],y
    sta Result,s
    iny
    iny
    lda [GlobalPointer],y
    sta Result + 2,s
    lda NewIcons + 2,s
    bmi End
    sta [GlobalPointer],y
    dey
    dey
    lda NewIcons,s
    sta [GlobalPointer],y

    ;; Ends the call.
    End:
    phb
    jmp EndWithLong & $FFFF
.endproc

;; GetWindowMgrGlobals: puts the pointer to the tool set's block in the caller's result.
;; Out: A = 0, carry = clear
.proc GetWindowMgrGlobals
    ;; The caller's result.
    Result = $09

    jsl IncrementBusyVector
    phd
    tcd
    lda GlobalPointer
    sta Result,s
    lda GlobalPointer + 2
    sta Result + 2,s
    phb
    jmp EndWithNone & $FFFF
.endproc

;; StartFrameDrawing: has drawing go to a window's frame, in the Window Manager's port.
;; Out: A = 0, carry = clear
.proc StartFrameDrawing
    ;; The pointer to the window's record.
    Record = $09

    jsl IncrementBusyVector
    phd
    tcd
    lda Record,s
    sta WindowPointer
    lda Record + 2,s
    sta WindowPointer + 2
    jsr PushDesktopRegion
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr RemoveWindows
    jsr LoadFrame
    phb
    jmp EndWithLong & $FFFF
.endproc

;; EndFrameDrawing: ends what <StartFrameDrawing> began.
;; Out: A = 0, carry = clear
.proc EndFrameDrawing
    jsl IncrementBusyVector
    phd
    tcd
    jsr EndFrame
    jsr ClipToDesktop
    phb
    jmp EndWithNone & $FFFF
.endproc

;; ValidRgn: has a region of a window be one that needs no drawing.
;; Out: A = 0, carry = clear
.proc ValidRgn
    ldx #1
    bra InvalRgn::Change
.endproc

;; InvalRgn: has a region of a window be drawn again.
;; Out: A = 0, carry = clear
.proc InvalRgn
    ldx #0

    ;; X has 0 to add the region, and 1 to take it away.
    Change:
    jsl IncrementBusyVector
    phd
    tcd
    jsr ChangeUpdateRegion
    phb
    jmp EndWithLong & $FFFF
.endproc

;; ValidRect: has a rectangle of a window be one that needs no drawing.
;; Out: A = 0, carry = clear
.proc ValidRect
    ldx #1
    bra InvalRect::Change
.endproc

;; InvalRect: has a rectangle of a window be drawn again.
;; Out: A = 0, carry = clear
.proc InvalRect
    ldx #0

    ;; X has 0 to add the rectangle, and 1 to take it away.
    Change:
    jsl IncrementBusyVector
    jsr ChangeUpdateBox
    jsr DisposeWorkRegion
    phb
    brl EndWithLong & $FFFF
.endproc

;; Makes a region from the rectangle, puts its handle in the place of the pointer to it, and goes on in
;; <ChangeUpdateRegion>.
;; In: A = the direct page, X = 0 to add it and 1 to take it away
.proc ChangeUpdateBox
    ;; The pointer to the rectangle.
    BoxPointer = $0B

    ;; Each half of it, as it is pushed.
    BoxPart = $11

    ply
    phd
    tcd
    phy
    stx Work
    jsr NewWorkRegion
    jsr PushWorkRegion
    lda BoxPart,s
    pha
    lda BoxPart,s
    pha
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    lda WorkRegion
    sta BoxPointer,s
    lda WorkRegion + 2
    sta BoxPointer + 2,s
    ldx Work
.endproc

;; Changes the region to be drawn of the window whose port is the port. The region goes to the screen's coordinates,
;; and stays there.
;; In: X = 0 to add the region and 1 to take it away
.proc ChangeUpdateRegion
    ;; Each half of the region's handle, as it is pushed.
    RegionPart = $0D

    ;; The same with four more bytes on the stack.
    LaterPart = $11

    stx Work
    jsr LoadPortWindow
    lda RegionPart,s
    pha
    lda RegionPart,s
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
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    lda LaterPart,s
    pha
    lda LaterPart,s
    pha
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    lda Work
    beq Add
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    rts

    ;; Adds it.
    Add:
    ldx #TOOL_UNION_RGN
    jsl ToolDispatcher
    rts
.endproc

;; StartDrawing: has a window's port be the port, with the content's origin.
;; Out: A = 0, carry = clear
.proc StartDrawing
    jsr BeginWindowCall
    lda #FRAME_CALL_START_DRAWING
    jsr SendCall
    phb
    brl EndWithLong & $FFFF
.endproc

;; BeginUpdate: has the visible region of a window be only what is to be drawn, and its port be the port.
;; Out: A = 0, carry = clear
.proc BeginUpdate
    jsr BeginWindowCall
    jsr LimitToUpdate
    jsr LoadWindowPointer
    phx
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    phb
    brl EndWithLong & $FFFF
.endproc

;; Has the window's visible region change places with the part of it that is to be drawn.
.proc LimitToUpdate
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldy #WINDOW_BOUNDS_LEFT
    jsr PushWindowLong
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr SwapVisible
    jsr KeepPort
    rts
.endproc

;; EndUpdate: has the window's visible region be what it was, and nothing be left to draw.
;; Out: A = 0, carry = clear
.proc EndUpdate
    jsr BeginWindowCall
    jsr FinishUpdate
    phb
    brl EndWithLong & $FFFF
.endproc

;; Does so for the window in <WindowPointer>.
.proc FinishUpdate
    jsr SwapVisible
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldx #TOOL_SET_EMPTY_RGN
    jsl ToolDispatcher
    brl RestorePort
.endproc

;; Has the window's visible region and the one to be drawn change places.
.proc SwapVisible
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldy #WINDOW_VISIBLE
    pla
    sta [WindowPointer],y
    iny
    iny
    pla
    sta [WindowPointer],y
    ldy #WINDOW_UPDATE
    pla
    sta [WindowPointer],y
    iny
    iny
    pla
    sta [WindowPointer],y
    rts
.endproc

;; Goes to the next window, and on in <DrawUncovered>.
.proc DrawBehind
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tay
    lda [WindowPointer]
    sta WindowPointer
    sty WindowPointer + 2
.endproc

;; Draws what a region uncovers: the frames of the window and of those behind it, and the desktop. The contents are
;; left for update events.
.proc DrawUncovered
    jsr DrawFrameIn
    lda WindowPointer
    ora WindowPointer + 2
    bne DrawBehind
    rts
.endproc

;; Draws the part of a window's frame in the region, and has the part of the content be drawn later. The region loses
;; both. After the last window, draws the desktop.
.proc DrawFrameIn
    lda WindowPointer
    ora WindowPointer + 2
    bne IsWindow
    jsr PushWorkRegion
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr DrawDesktop
    jsr PushWorkRegion
    ldx #TOOL_SET_EMPTY_RGN
    jsl ToolDispatcher

    ;; Ends with the clipping region as it was.
    End:
    brl Finish

    ;; There is a window.
    IsWindow:
    jsr IsWindowVisible
    beq End
    jsr PushWorkRegion
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr IsClipEmpty
    bne End
    jsr RemoveFrontWindows
    bne End
    jsr DrawChanged
    jsr PushWorkRegion
    jsr PushClip
    jsr PushWorkRegion
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    ldy #WINDOW_CONTENT + 2
    jsr PushWindowLong
    jsr PushClip
    jsr PushClip
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr PushClip
    ldx WindowPointer + 2
    lda WindowPointer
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
    jsr PushClip
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldx #TOOL_UNION_RGN
    jsl ToolDispatcher

    ;; Has the clipping region be the desktop again.
    Finish:
    jsr ClipToDesktop
    rts
.endproc
