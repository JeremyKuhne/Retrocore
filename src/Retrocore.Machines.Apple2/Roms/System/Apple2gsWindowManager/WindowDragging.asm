; retrocore: style=strict
;; The calls that move windows, and the one with which the user drags a rectangle.

;; Gives the mouse's place and its button without taking an event, for a caller in any bank. Nothing calls this. The
;; caller pushes room for the three words that it gives: the state of the button and of a second one, the line and the
;; column.
.proc PeekMouse
    ;; An event record: the kind.
    EventKind = $01

    ;; The mouse's line.
    EventLine = $0B

    ;; Its column.
    EventColumn = $0D

    ;; The modifiers.
    EventModifiers = $0F

    ;; The buttons that are down, in bits 14 and 15 of the modifiers' place, with the bytes exchanged.
    ResultButtons = $18

    ;; The line.
    ResultLine = $1A

    ;; The column.
    ResultColumn = $1C

    phd
    tsc
    sec
    sbc #18
    tcs
    tcd
    pha
    pea 0
    pea 0
    inc a
    pha
    ldx #TOOL_EVENT_AVAIL
    jsl ToolDispatcher
    plx
    lda EventLine
    sta ResultLine
    lda EventColumn
    sta ResultColumn
    lda EventModifiers
    and #$00C0
    eor #$00C0
    xba
    sta ResultButtons
    tsc
    clc
    adc #18
    tcs
    pld
    rtl
.endproc

;; DragWindow: has the user drag a window, and moves it there.
;; Out: A = 0, carry = clear
.proc DragWindow
    ;; Each half of the pointer to the window, as it is pushed.
    WindowPart = $07

    ;; The pointer to the rectangle that the mouse is kept in, or 0 for the desktop's.
    LimitPointer = $0D

    ;; How far the mouse may leave it.
    Grace = $11

    ;; The place where the button went down: its line.
    StartLine = $13

    ;; Its column.
    StartColumn = $15

    ;; The columns that the window can move by, or 0 for the usual ones. Bit 15 has the window be the first one after
    ;; that.
    Grid = $17

    ;; How far the window goes, with the parameters for <MoveWindow> on the stack.
    ChangeLater = $19

    ;; The columns that it can move by, with a pointer on the stack.
    GridLater = $1B

    ;; The grace distance, with a pointer on the stack.
    GraceLater = $15

    ;; The high word of the pointer to the rectangle, with one more on the stack.
    LimitHighLater = $13

    jsr BeginWindowCall
    lda Grid,s
    and #$00FF
    bne CheckLimit
    ldx #8
    ldy #GLOBALS_SCREEN - 1
    lda [GlobalPointer],y
    bmi HasGrid
    ldx #4

    ;; X has 4 columns, or 8 on a wide screen.
    HasGrid:
    txa
    ora Grid,s
    sta Grid,s

    ;; Is there a rectangle?
    CheckLimit:
    lda LimitPointer,s
    ora LimitPointer + 2,s
    bne HasLimit
    jsr LoadDesktopBox
    jsr PushBox
    lda GridLater,s
    and #$00FF
    pha
    pea 4
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    tdc
    clc
    adc #BoxTop
    sta Subject
    stz Subject + 2

    ;; The pointer to the rectangle is there. The place where the button went down is taken from it.
    HasLimit:
    lda StartLine,s
    sta MouseLine
    lda StartColumn,s
    sta MouseColumn
    ldy #6

    ;; The next word, from the end.
    CopyWord:
    lda [Subject],y
    pha
    tyx
    txa
    clc
    adc #GLOBALS_SLOP
    tay
    pla
    sta [GlobalPointer],y
    txy
    txa
    and #3
    tax
    lda [Subject],y
    sec
    sbc MouseLine,x
    pha
    tyx
    txa
    clc
    adc #GLOBALS_LIMIT
    tay
    pla
    sta [GlobalPointer],y
    txy
    dey
    dey
    bpl CopyWord
    jsr PushSlop
    lda GraceLater,s
    eor #$FFFF
    inc a
    pha
    pha
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr LoadWindowBox
    jsr UseWindowPort
    jsr ClipToDesktop
    lda Grid,s
    bmi Drag
    jsr RemoveWindows

    ;; Has the user drag the outline.
    Drag:
    lda Grid,s
    and #$00FF
    xba
    ora #DRAG_LIMITS_ARE_CHANGES
    sta Work
    ldx #WINDOW_MESSAGE_DRAG
    jsr SendWindowMessage
    sta Work + 2
    stx MoreWork
    ora MoreWork
    beq HasFlags
    lda Work
    ora #DRAG_OWN_ROUTINE
    sta Work

    ;; The flags are right.
    HasFlags:
    jsr DragOutline
    sta StartLine,s
    txa
    sta StartColumn,s
    jsr LoadWindowPointer
    phx
    pha

    ; This is to see if the window has moved. A bug of Apple's has it look at the grace distance and the rectangle
    ; instead: with 0 for the first, and no rectangle or one in bank 0, the window never moves. Otherwise it always goes
    ; on.
    lda GraceLater,s
    ora LimitHighLater,s
    beq Finish
    ldy #WINDOW_BOUNDS_LEFT
    lda [WindowPointer],y
    sec
    sbc ChangeLater,s
    eor #$FFFF
    inc a
    pha
    dey
    dey
    lda [WindowPointer],y
    sec
    sbc ChangeLater,s
    eor #$FFFF
    inc a
    pha
    lda WindowPart,s
    pha
    lda WindowPart,s
    pha
    ldx #TOOL_MOVE_WINDOW
    jsl ToolDispatcher

    ;; Has the window be the first one, if that is wanted.
    Finish:
    plx
    ply
    lda Grid,s
    bpl End
    phy
    phx
    ldx #TOOL_SELECT_WINDOW
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    jsr RestorePort
    jsr ClipToDesktop
    phb
    brl EndWithFourLongs & $FFFF
.endproc

;; Gives the mouse's place in the port, and whether its button is still down.
;; Out: A = the column, Y = the line, zero = clear once the button is up
.proc WaitForMouse
    ;; An event record: the kind.
    EventKind = $01

    ;; The mouse's line.
    EventLine = $0B

    ;; Its column.
    EventColumn = $0D

    ;; The modifiers.
    EventModifiers = $0F

    ;; The column, for the end.
    Result = $11

    phd
    tsc
    sec
    sbc #18
    tcs
    tcd
    pha
    pea MOUSE_UP_EVENTS
    pea 0
    inc a
    pha
    ldx #TOOL_GET_NEXT_EVENT
    jsl ToolDispatcher
    plx
    bne HasState
    lda EventModifiers
    and #MODIFIER_BUTTON_UP
    tax

    ;; X is 0 while the button is down.
    HasState:
    phx
    lda #EventLine
    jsr PushVariable & $FFFF
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    plx
    lda EventColumn
    sta Result
    ldy EventLine
    tsc
    clc
    adc #16
    tcs
    pla
    pld
    phx
    plx
    rts
.endproc

;; Is a number up to 4 over another, or up to 5 under it? Nothing calls this.
;; In: A = a number, X = the other, carry = set
;; Out: carry = clear if it is
.proc IsNear
    stx Work
    sbc Work
    bpl Compare
    eor #$FFFF

    ;; A has the difference.
    Compare:
    cmp #5
    rts
.endproc

;; Has the user drag an outline. The flags are in <Work>, and the pointer to the routine that draws it is in the
;; long word after that.
;; Out: A = the change in lines, X = that in columns
.proc DragOutline
    pha
    pha
    pei (MoreWork)
    pei (Work + 2)
    pea FIRMWARE_BANK >> 16
    pea WhiteWindowPattern
    pei (MouseColumn)
    pei (MouseLine)
    jsr PushBox
    jsr PushLimit
    jsr PushSlop
    pei (Work)
    ldx #TOOL_WIND_DRAG_RECT
    jsl ToolDispatcher
    pla
    plx
    rts
.endproc

;; MoveWindow: moves a window. The part of it that was visible is copied on the screen, and only the rest is drawn.
;; Out: A = 0, carry = clear
.proc MoveWindow
    ;; The place for its content: the line.
    NewLine = $0E

    ;; The column.
    NewColumn = $10

    ;; How far it moves: the lines.
    LineChange = $DE

    ;; The columns.
    ColumnChange = $E0

    jsr BeginWindowCall
    phb
    phk
    plb
    lda NewLine,s
    tax
    lda NewColumn,s
    tay
    lda #FRAME_CALL_MOVING
    jsr SendCall
    sta NewLine,s
    txa
    sta NewColumn,s
    jsr LoadWindowBox
    ldy #GLOBALS_MOVED_FROM + 6
    jsr KeepBox
    ldy #GLOBALS_MOVED_TO + 6
    jsr KeepBox
    jsr UseWindowPort
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    ldx #TOOL_SET_CLIP
    jsl ToolDispatcher
    jsr RemoveFrontWindows
    jsr NewWorkRegion
    jsr NewWorkRegion
    jsr PushClip
    jsr PushWorkRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr PushClip
    jsr PushOtherRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    lda NewLine,s
    tax
    lda NewColumn,s
    jsr MovePort
    stx LineChange
    sta ColumnChange
    ldy #WINDOW_STRUCTURE + 2
    jsr MoveRegion
    ldy #WINDOW_CONTENT + 2
    jsr MoveRegion
    ldy #WINDOW_UPDATE + 2
    jsr MoveRegion
    jsr IsWindowVisible
    bne IsVisible
    brl Finish

    ;; It is visible. Its old and its new region, each without the windows in front, have in common what can be
    ;; copied.
    IsVisible:
    jsr PushWorkRegion
    pei (ColumnChange)
    pei (LineChange)
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    jsr PushMovedTo
    pei (ColumnChange)
    pei (LineChange)
    ldx #TOOL_OFFSET_RECT
    jsl ToolDispatcher
    jsr PushWorkRegion
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr RemoveFrontWindows
    jsr PushClip
    jsr PushWorkRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    lda WorkRegion + 2
    ldy #GLOBALS_PAINT_CLIP + 2
    sta [GlobalPointer],y
    lda WorkRegion
    dey
    dey
    sta [GlobalPointer],y
    jsr PushPaintParameters
    ldx #TOOL_PAINT_PIXELS
    jsl ToolDispatcher

    ; What isn't copied is drawn, and what it leaves.
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushWorkRegion
    jsr PushWorkRegion
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    jsr ClipToDesktop
    jsr DrawFrameIn
    jsr PushOtherRegion
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushWorkRegion
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher
    jsr DrawBehind

    ;; Frees the second region, and ends the call.
    Finish:
    jsr DisposeWorkRegion
    pei (OtherRegion + 2)
    pei (OtherRegion)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    jsr FindVisibleRegions
    jsr RestorePort
    plb
    phb
    brl EndWithTwoLongs & $FFFF
.endproc

;; Moves a region of the window as far as the window.
;; In: Y = the place of its handle's high word
.proc MoveRegion
    jsr PushWindowLong
    pei (MoveWindow::ColumnChange)
    pei (MoveWindow::LineChange)
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    rts
.endproc

;; Copies the rectangle in <BoxTop> to the tool set's block.
;; In: Y = the place for its last word
.proc KeepBox
    ldx #6

    ;; The next word, from the end.
    CopyWord:
    lda BoxTop,x
    sta [GlobalPointer],y
    dey
    dey
    dex
    dex
    bpl CopyWord
    rts
.endproc

;; GDRPrivate: puts the address of <DragRect> less one in the caller's result, for the Control Manager's table of
;; functions.
;; Out: A = 0, carry = clear
.proc GDRPrivate
    ;; The low word of the address.
    ResultLow = $07

    ;; Its high word.
    ResultHigh = $09

    lda #DragRect - 1
    sta ResultLow,s
    lda #FIRMWARE_BANK >> 16
    sta ResultHigh,s
    lda #WindowFunctions
    clc
    rtl
.endproc

;; <DragRect> and WindDragRect: has the user drag the outline of a rectangle. The caller's result is how far it was
;; dragged: the lines in the low word, and the columns in the high one.
;;
;; Its own flags, besides those of the *Toolbox Reference*, are <DRAG_LIMITS_FROM_START> and <DRAG_CALL_ALWAYS>.
;; Out: A = 0, carry = clear
.proc DragRect
    ;; The columns that the rectangle can move by.
    Grid = $01

    ;; Half of them.
    HalfGrid = $03

    ;; The bits of a change that is on the grid.
    GridMask = $05

    ;; The least change in lines.
    LeastLines = $07

    ;; The least one in columns.
    LeastColumns = $09

    ;; The greatest change in lines.
    MostLines = $0B

    ;; The greatest one in columns.
    MostColumns = $0D

    ;; The rectangle as it is drawn: its top.
    DrawnTop = $0F

    ;; Its left side.
    DrawnLeft = $11

    ;; Its bottom.
    DrawnBottom = $13

    ;; Its right side.
    DrawnRight = $15

    ;; The rectangle as it was.
    StartBox = $17

    ;; The mouse's line.
    Line = $1F

    ;; Its column.
    Column = $21

    ;; What the program's routine is called for: 1 to draw or erase, and 0 only because the mouse is still down.
    Reason = $23

    ;; The flags. The high byte is the grid.
    Flags = $2D

    ;; The pointer to the rectangle that the mouse may leave the limits into.
    SlopPointer = $2F

    ;; The pointer to the limits.
    LimitPointer = $33

    ;; The pointer to the rectangle.
    BoxPointer = $37

    ;; The place where the button went down: its line.
    StartLine = $3B

    ;; Its column.
    StartColumn = $3D

    ;; The pointer to the pattern of the outline.
    PatternPointer = $3F

    ;; The program's routine, or 0.
    Routine = $43

    ;; The change in lines.
    LineResult = $47

    ;; That in columns.
    ColumnResult = $49

    jsl IncrementBusyVector
    phd
    tsc
    sec
    sbc #36
    tcs
    tcd
    stz Reason
    inc Reason
    ldy #6

    ;; Copies the rectangle and the limits.
    CopyWord:
    tyx
    lda [BoxPointer],y
    sta StartBox,x
    lda [LimitPointer],y
    sta LeastLines,x
    dey
    dey
    bpl CopyWord
    lda Flags + 1
    and #$00FF
    bne HasGrid
    inc a

    ;; Works out the mask.
    HasGrid:
    sta Grid
    sta HalfGrid
    lsr HalfGrid
    dec a
    eor #$FFFF
    sta GridMask
    lda Flags
    and #DRAG_LIMITS_ARE_CHANGES
    bne CheckAxis
    ldx #2
    lda Flags
    and #DRAG_LIMITS_FROM_START
    beq FromBox

    ;; The limits are for the mouse: takes the place where it was from them.
    FromStart:
    lda LeastLines,x
    sec
    sbc StartLine,x
    sta LeastLines,x
    lda MostLines,x
    sec
    sbc StartLine,x
    sta MostLines,x
    dex
    dex
    bpl FromStart
    bra RoundLeast

    ;; The limits are for the rectangle: takes the rectangle from them.
    FromBox:
    lda LeastLines,x
    sec
    sbc StartBox,x
    sta LeastLines,x
    lda MostLines,x
    sec
    sbc StartBox + 4,x
    sta MostLines,x
    dex
    dex
    bpl FromBox

    ;; Has the least change in columns be on the grid, up.
    RoundLeast:
    lda GridMask
    eor #$FFFF
    and LeastColumns
    beq RoundMost
    lda LeastColumns
    and GridMask
    clc
    adc HalfGrid
    adc HalfGrid
    sta LeastColumns

    ;; Has the greatest one be on it, down.
    RoundMost:
    lda MostColumns
    and GridMask
    sta MostColumns

    ;; Is one of the directions not for the user?
    CheckAxis:
    ldx #0
    lda Flags
    and #DRAG_AXIS_MASK
    beq StartDrag
    dec a
    beq OneAxis
    dec a
    bne StartDrag
    inx
    inx

    ;; X has the place of the direction without a change.
    OneAxis:
    stz LeastLines,x
    stz MostLines,x

    ;; Starts without a change, and draws the outline with exclusive or.
    StartDrag:
    stz LineResult
    stz ColumnResult
    pei (PatternPointer + 2)
    pei (PatternPointer)
    ldx #TOOL_SET_PEN_PAT
    jsl ToolDispatcher
    pea PEN_MODE_XOR
    ldx #TOOL_SET_PEN_MODE
    jsl ToolDispatcher
    pea 2
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher

    ;; Draws it.
    DrawOutline:
    jsr DrawDragged

    ;; Looks at the mouse.
    Wait:
    jsr WaitForMouse
    sty Line
    sta Column
    bne Released
    lda Flags
    and #DRAG_OWN_ROUTINE
    bne Follow
    ldx Routine + 1
    beq Follow
    lda Routine
    jsl FIRMWARE_BANK + CallRoutine

    ;; The button is down: has the outline follow the mouse.
    Follow:
    jsr FollowMouse
    bcc DrawOutline
    bra Wait

    ;; It is up: takes the last place, and erases the outline.
    Released:
    jsr FollowMouse
    bcc End
    jsr DrawDragged

    ;; Ends the call.
    End:
    ldx #TOOL_PEN_NORMAL
    jsl ToolDispatcher
    tsc
    clc
    adc #36
    tcs
    phb
    brl EndWithThirteenWords & $FFFF
.endproc

;; Finds the change for the mouse's place, and erases the outline if it is another.
;; Out: carry = clear if it is
.proc FollowMouse
    pha
    lda #DragRect::Line
    jsr PushVariable & $FFFF
    pei (DragRect::SlopPointer + 2)
    pei (DragRect::SlopPointer)
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    pla
    bne HasPlace
    lda DragRect::StartLine
    sta DragRect::Line
    lda DragRect::StartColumn
    sta DragRect::Column

    ;; A place outside of the wider rectangle counts as the one where the button went down.
    HasPlace:
    jsr FindChange
    cmp DragRect::LineResult
    bne Changed
    cpx DragRect::ColumnResult
    beq Same

    ;; It is another one: erases the outline, and stores the change.
    Changed:
    jsr DrawDragged
    jsr FindChange
    sta DragRect::LineResult
    stx DragRect::ColumnResult
    clc
    rts

    ;; It is the same.
    Same:
    lda DragRect::Flags
    and #DRAG_CALL_ALWAYS
    beq End
    stz DragRect::Reason
    jsr DrawDragged
    inc DragRect::Reason

    ;; The outline is still there.
    End:
    sec
    rts
.endproc

;; Finds the change for the mouse's place, on the grid and in the limits.
;; Out: A = the change in lines, X = that in columns
.proc FindChange
    ;; The change in columns, on the grid.
    Rounded = $01

    lda DragRect::Column
    sec
    sbc DragRect::StartColumn
    tax
    and DragRect::GridMask
    pha
    txa
    and DragRect::HalfGrid
    beq Limit
    asl a
    clc
    adc Rounded,s
    sta Rounded,s

    ;; The change is on the nearest place of the grid.
    Limit:
    pla
    ldx #2
    jsr LimitChange
    tya
    and DragRect::GridMask
    pha
    tya
    and DragRect::HalfGrid
    beq HasColumns
    asl a
    clc
    adc Rounded,s
    sta Rounded,s

    ;; The limited one is too.
    HasColumns:
    lda DragRect::Line
    sec
    sbc DragRect::StartLine
    ldx #0
    jsr LimitChange
    tya
    plx
    rts
.endproc

;; Has a change be in the limits. Limits that don't have 0 between them are moved for that.
;; In: A = the change, X = 0 for lines and 2 for columns
;; Out: Y = the change
.proc LimitChange
    ldy DragRect::LeastLines,x
    jsr OrderNumbers
    ldy DragRect::LeastLines,x
    bmi CheckMost
    sec
    sbc DragRect::LeastLines,x
    bcs CheckMost
    lda #0

    ;; A is the least change or more.
    CheckMost:
    ldy DragRect::MostLines,x
    jsr OrderNumbers
    lda DragRect::MostLines,x
    bpl Exit
    tya
    sec
    sbc DragRect::MostLines,x
    tay
    bmi Exit
    ldy #0

    ;; Returns.
    Exit:
    rts
.endproc

;; Orders two numbers with signs.
;; In: A = a number, Y = another
;; Out: A = the greater one, Y = the other
.proc OrderNumbers
    ;; The other number.
    Other = $01

    phx
    phy
    tax
    sec
    sbc Other,s
    bvs Overflowed
    bmi Exchange
    bra InOrder

    ;; The sign of the difference is wrong.
    Overflowed:
    bmi InOrder

    ;; Y had the greater one.
    Exchange:
    txy
    pla
    plx
    rts

    ;; A had it.
    InOrder:
    txa
    ply
    plx
    rts
.endproc

;; Draws the outline at the change, or erases it, or has the program's routine do so.
.proc DrawDragged
    lda DragRect::Flags
    and #DRAG_RUBBER_BAND
    beq MoveAll
    ldx #2

    ;; Only the bottom and the right side move, and the smaller side is the first.
    StretchWord:
    ldy DragRect::StartBox,x
    lda DragRect::StartBox + 4,x
    clc
    adc DragRect::LineResult,x
    jsr OrderNumbers
    sty DragRect::DrawnTop,x
    sta DragRect::DrawnBottom,x
    dex
    dex
    bpl StretchWord
    bra StoreBox

    ;; All sides move.
    MoveAll:
    ldx #2

    ;; The next two sides.
    MoveWord:
    lda DragRect::StartBox,x
    clc
    adc DragRect::LineResult,x
    sta DragRect::DrawnTop,x
    lda DragRect::StartBox + 4,x
    clc
    adc DragRect::LineResult,x
    sta DragRect::DrawnBottom,x
    dex
    dex
    bpl MoveWord

    ;; Is the rectangle to be stored for the program?
    StoreBox:
    lda DragRect::Flags
    and #DRAG_STORE_BOX
    beq CheckRoutine
    ldy #6

    ;; The next word, from the end.
    CopyWord:
    tyx
    lda DragRect::DrawnTop,x
    sta [DragRect::BoxPointer],y
    dey
    dey
    bpl CopyWord

    ;; Is there a routine for the outline?
    CheckRoutine:
    lda DragRect::Flags
    and #DRAG_OWN_ROUTINE
    beq Draw
    lda DragRect::Flags
    and #DRAG_CALL_ALWAYS
    beq Call
    pei (DragRect::Reason)

    ;; Calls it with the change.
    Call:
    pei (DragRect::ColumnResult)
    pei (DragRect::LineResult)
    ldx DragRect::Routine + 1
    lda DragRect::Routine
    jsl FIRMWARE_BANK + CallRoutine
    rts

    ;; Draws the four lines, each only once.
    Draw:
    pei (DragRect::DrawnLeft)
    pei (DragRect::DrawnTop)
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    lda DragRect::DrawnRight
    dec a
    dec a
    pha
    pei (DragRect::DrawnTop)
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    pea 0
    pea 1
    ldx #TOOL_MOVE
    jsl ToolDispatcher
    lda DragRect::DrawnRight
    dec a
    dec a
    pha
    lda DragRect::DrawnBottom
    dec a
    pha
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    pea -2 & $FFFF
    pea 0
    ldx #TOOL_MOVE
    jsl ToolDispatcher
    pei (DragRect::DrawnLeft)
    lda DragRect::DrawnBottom
    dec a
    pha
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    pea 0
    pea -1 & $FFFF
    ldx #TOOL_MOVE
    jsl ToolDispatcher
    pei (DragRect::DrawnLeft)
    lda DragRect::DrawnTop
    inc a
    pha
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    rts
.endproc

;; Stores the mouse's place in <MouseLine>. Nothing calls this.
.proc ReadMousePlace
    lda #MouseLine
    jsr PushVariable & $FFFF
    ldx #TOOL_GET_MOUSE
    jsl ToolDispatcher
    rts
.endproc
