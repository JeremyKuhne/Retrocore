; retrocore: style=strict
;; The calls that change the size of a window.

;; SizeWindow: gives a window's content another size. A height or width of 0 becomes 1, but nothing happens
;; if both are 0.
;;
;; The call is to do nothing for the size that the window has. A bug of Apple's has it compare with 1 line and 1 column
;; more: that size is the one that nothing happens for.
;; Out: A = 0, carry = clear
.proc SizeWindow
    ;; The height.
    NewHeight = $0D

    ;; The width.
    NewWidth = $0F

    jsr BeginWindowCall
    lda NewWidth,s
    ora NewHeight,s
    beq End
    lda NewWidth,s
    bne CheckHeight
    inc a
    sta NewWidth,s

    ;; The width isn't 0.
    CheckHeight:
    lda NewHeight,s
    bne HasSize
    inc a
    sta NewHeight,s

    ;; Neither is the height. Is one of the two another than <LoadContentSize> gives?
    HasSize:
    jsr LoadContentSize
    lda BoxBottom
    cmp NewHeight,s
    bne Change
    lda BoxRight
    cmp NewWidth,s
    beq End

    ;; They are others: tells the definition procedure, and changes the size.
    Change:
    ldy #0
    tsc
    clc
    adc #NewHeight
    tax
    lda #FRAME_CALL_RESIZING
    jsr SendCall
    sta KeepsContent
    lda BoxTop
    sta OtherTop
    clc
    adc NewHeight,s
    sta OtherBottom
    lda BoxLeft
    sta OtherLeft
    clc
    adc NewWidth,s
    sta OtherRight
    jsr ChangeSize

    ;; Ends the call.
    End:
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; ResizeWindow: gives a window's content another place and another size.
;; Out: A = 0, carry = clear
.proc ResizeWindow
    ;; The pointer to the rectangle: its low word.
    PointerLow = $0D

    ;; Its high word.
    PointerHigh = $0F

    ;; Not 0 to have what stays visible of the content not be drawn again.
    KeepContent = $11

    ;; The pointer to the rectangle.
    NewBox = $DE

    jsr BeginWindowCall
    lda PointerLow,s
    sta NewBox
    lda PointerHigh,s
    sta NewBox + 2
    ldy #6

    ;; The next word, from the end.
    CopyWord:
    lda [NewBox],y
    tyx
    sta OtherTop,x
    dey
    dey
    bpl CopyWord
    lda KeepContent,s
    sta KeepsContent
    jsr ChangeSize
    phb
    brl EndWithFiveWords & $FFFF
.endproc

;; Changes the window's rectangle to the one in <OtherTop>, draws its frame, and has what has changed be drawn.
.proc ChangeSize
    jsr NewWorkRegion
    lda KeepsContent
    beq KeepFrame
    ldy #WINDOW_CONTENT + 2
    jsr PushWindowLong
    jsr PushWorkRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr NewWorkRegion

    ;; Keeps the region of the window as it is now.
    KeepFrame:
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushWorkRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr SetPortBox
    jsr LoadFrame
    ldx #WINDOW_MESSAGE_REGIONS
    jsr SendWindowMessage
    jsr TakeFrameControls
    jsr UseWindowPort
    jsr IsWindowVisible
    beq Finish
    jsr FindVisibleRegions
    jsr PushWorkRegion
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushWorkRegion
    ldx #TOOL_UNION_RGN

    ; The clipping region is the work region for this: the port has its handle.
    jsl ToolDispatcher
    jsr PushClip
    lda WorkRegion
    ldy #GLOBALS_CLIP
    sta [GlobalPointer],y
    lda WorkRegion + 2
    iny
    iny
    sta [GlobalPointer],y
    jsr RemoveWindows
    pla
    ldy #GLOBALS_CLIP
    sta [GlobalPointer],y
    pla
    iny
    iny
    sta [GlobalPointer],y
    lda KeepsContent
    beq LimitToDesktop
    jsr PushOtherRegion
    ldy #WINDOW_CONTENT + 2
    jsr PushWindowLong
    jsr PushOtherRegion
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr PushWorkRegion
    jsr PushOtherRegion
    jsr PushWorkRegion
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher

    ;; Only what is on the desktop is to be drawn.
    LimitToDesktop:
    ldx #DesktopRegion
    jsr PushPageLong
    jsr PushWorkRegion
    jsr PushWorkRegion
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr DrawUncovered

    ;; Frees the regions, and tells the controls that want to know that the window has another size.
    Finish:
    jsr DisposeWorkRegion
    lda KeepsContent
    beq TellControls
    jsr PushOtherRegion
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    stz KeepsContent

    ;; Tells them.
    TellControls:
    pea CONTROL_WANTS_WINDOW_SIZE
    pea MESSAGE_WINDOW_SIZE
    pea 0
    pea 0
    jsr LoadWindowPointer
    phx
    pha
    ldx #TOOL_NOTIFY_CTLS
    jsl ToolDispatcher
    brl RestorePort
.endproc

;; Has the window's port have the rectangle in <OtherTop>.
.proc SetPortBox
    jsr KeepPort
    jsr LoadWindowPointer
    phx
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    lda OtherRight
    sec
    sbc OtherLeft
    pha
    lda OtherBottom
    sec
    sbc OtherTop
    pha
    ldx #TOOL_SET_PORT_SIZE
    jsl ToolDispatcher
    ldx OtherTop
    lda OtherLeft
    jsr MovePort
    brl RestorePort
.endproc

;; Moves the bounds of the window's port, for its content to be at another place.
;; In: X = the line, A = the column
;; Out: X = how many lines it moves, A = how many columns
.proc MovePort
    ;; The change in lines.
    Lines = $01

    ;; That in columns.
    Columns = $03

    eor #$FFFF
    inc a
    pha
    txa
    eor #$FFFF
    inc a
    pha
    ldy #WINDOW_BOUNDS_LEFT
    lda [WindowPointer],y
    sec
    sbc Columns,s
    sta Columns,s
    dey
    dey
    lda [WindowPointer],y
    sec
    sbc Lines,s
    sta Lines,s

    ;; The next two sides.
    MoveSides:
    lda [WindowPointer],y
    sec
    sbc Lines,s
    sta [WindowPointer],y
    iny
    iny
    lda [WindowPointer],y
    sec
    sbc Columns,s
    sta [WindowPointer],y
    iny
    iny
    cpy #WINDOW_BOUNDS_RIGHT
    bcc MoveSides
    plx
    pla
    rts
.endproc

;; GrowWindow: has the user drag a window's size. The caller's result is the size, or 0 if it stays.
;; Out: A = 0, carry = clear
.proc GrowWindow
    ;; The place where the button went down: its line.
    StartLine = $0D

    ;; Its column.
    StartColumn = $0F

    ;; The least height of the content.
    LeastHeight = $11

    ;; Its least width.
    LeastWidth = $13

    ;; The caller's result: the height.
    ResultHeight = $15

    ;; The width.
    ResultWidth = $17

    ;; The routine that draws the outline.
    Routine = $E0

    jsr BeginWindowCall
    lda #FRAME_CALL_GROWING
    jsr SendCall
    jsr UseWindowPort
    jsr ClipToDesktop
    ldy #WINDOW_CONTENT
    jsr LoadRegionBox
    jsr CopyBox
    ldy #WINDOW_STRUCTURE
    jsr LoadRegionBox
    lda OtherBottom
    sec
    sbc OtherTop
    inc a
    sta HeightBefore
    lda OtherRight

    ; The least and the greatest size are changes for the mouse now.
    sec
    sbc OtherLeft
    inc a
    sta WidthBefore
    lda LeastHeight,s
    sec
    sbc HeightBefore
    ldy #GLOBALS_LIMIT
    sta [GlobalPointer],y
    lda LeastWidth,s
    sec
    sbc WidthBefore
    ldy #GLOBALS_LIMIT + 2
    sta [GlobalPointer],y
    lda #FRAME_CALL_GET_GROW_LIMITS
    jsr SendCall
    sec
    sbc HeightBefore
    ldy #GLOBALS_LIMIT + 4
    sta [GlobalPointer],y
    txa
    sec
    sbc WidthBefore
    ldy #GLOBALS_LIMIT + 6
    sta [GlobalPointer],y
    ldy #GLOBALS_SCREEN_BOX + 6
    ldx #GLOBALS_SLOP + 6

    ;; The mouse may go everywhere on the screen.
    CopyWord:
    lda [GlobalPointer],y
    phy
    txy
    sta [GlobalPointer],y
    ply
    dey
    dey
    dex
    dex
    cpx #GLOBALS_SLOP
    bcs CopyWord
    lda StartColumn,s
    sta MouseColumn
    lda StartLine,s
    sta MouseLine
    lda #$0100 | DRAG_STORE_BOX | DRAG_LIMITS_ARE_CHANGES | DRAG_OWN_ROUTINE | DRAG_RUBBER_BAND
    sta Work
    lda #FIRMWARE_BANK >> 16
    sta Routine + 2
    lda #DrawGrowOutline & $FFFF
    sta Routine
    jsr DragOutline
    tay
    bne HasChange
    txy
    beq StoreResult

    ;; It is another size.
    HasChange:
    clc
    adc HeightBefore
    dec a
    tay
    txa
    clc
    adc WidthBefore
    dec a

    ;; Stores the result.
    StoreResult:
    sta ResultWidth,s
    tya
    sta ResultHeight,s
    jsr RestorePort
    stz KeepsContent
    inc KeepsContent
    phb
    brl EndWithThreeLongs & $FFFF
.endproc

;; Draws the outline while the user drags the size: <DragRect> calls this with the change.
;;
;; The definition procedure can draw it instead. The pointer that it gets has its two words exchanged, a bug of
;; Apple's.
.proc DrawGrowOutline
    ;; The change in lines.
    LineOnStack = $04

    ;; That in columns.
    ColumnOnStack = $06

    ;; The change in lines, below the direct page.
    LineChange = $06

    ;; That in columns.
    ColumnChange = $08

    ;; The rectangle of the content: its top.
    ContentTop = $DE

    ;; Its left side.
    ContentLeft = $E0

    ;; Its bottom.
    ContentBottom = $E2

    ;; Its right side.
    ContentRight = $E4

    phd
    pha
    pha
    pea 0
    pea WINDOW_TOOL_SET
    ldx #TOOL_GET_WAP
    jsl ToolDispatcher
    pld
    pla
    stz MessageArgument
    tdc
    clc
    adc #BoxTop
    sta MessageArgument + 2
    ldx #WINDOW_MESSAGE_GROW
    jsr SendWindowMessage
    tax
    bne Exit
    jsr PushBox
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    lda OtherTop
    sta ContentTop
    lda OtherLeft
    sta ContentLeft
    lda OtherBottom
    clc
    adc LineChange,s
    sta ContentBottom
    lda OtherRight
    clc
    adc ColumnChange,s
    sta ContentRight
    jsr PushWork
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher

    ;; Moves the return address over the change.
    Exit:
    pld
    lda 0,s
    sta LineOnStack,s
    lda 2,s
    sta ColumnOnStack,s
    pla
    pla
    rtl
.endproc

;; PinRect: puts the place in a rectangle that is nearest to a place in the caller's result.
;; Out: A = 0, carry = clear
.proc PinRect
    ;; The pointer to the rectangle.
    BoxPointer = $09

    ;; The place: its line.
    Line = $0D

    ;; Its column.
    Column = $0F

    ;; The caller's result: the line.
    ResultLine = $11

    ;; The column.
    ResultColumn = $13

    jsl IncrementBusyVector
    phd
    tsc
    tcd
    lda Line
    sta ResultLine
    lda Column
    sta ResultColumn
    lda Line
    cmp [BoxPointer]
    bpl CheckBottom
    lda [BoxPointer]
    sta ResultLine
    bra CheckLeft

    ;; Is it below the last line?
    CheckBottom:
    ldy #4
    cmp [BoxPointer],y
    bmi CheckLeft
    lda [BoxPointer],y
    dec a
    sta ResultLine

    ;; The line is right. Is it left of the rectangle?
    CheckLeft:
    ldy #2
    lda Column
    cmp [BoxPointer],y
    bpl CheckRight
    lda [BoxPointer],y
    sta ResultColumn
    bra End

    ;; Is it right of it?
    CheckRight:
    ldy #6
    cmp [BoxPointer],y
    bmi End
    lda [BoxPointer],y
    dec a
    sta ResultColumn

    ;; Ends the call.
    End:
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; ZoomWindow: gives a window its other size, the one of the zoom box or the one before that.
;; Out: A = 0, carry = clear
.proc ZoomWindow
    jsr BeginWindowCall
    lda #FRAME_CALL_ZOOM
    jsr SendCall
    phb
    brl EndWithLong & $FFFF
.endproc
