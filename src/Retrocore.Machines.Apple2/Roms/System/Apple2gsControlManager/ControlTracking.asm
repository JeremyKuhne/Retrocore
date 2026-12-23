; retrocore: style=strict
;; The calls that find, follow and move controls.

;; GrowSize: puts the height and the width of a size box in the caller's result.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
;; Out: A = the error or 0, carry = set for an error
.proc GrowSize
    ;; The height.
    HeightResult = $4E

    ;; The width.
    WidthResult = $50

    cmp #0
    bne Active
    cpy #0
    bne Active
    lda #ERROR_NOT_STARTED
    sec
    rtl

    ;; The tool set is active.
    Active:
    jsr BeginCall
    ldx #ICON_SIZE_BOX
    jsr MeasureIcon
    ldy #GLOBALS_ICON_HEIGHT
    lda [GlobalPointer],y
    clc
    adc #4
    sta HeightResult
    ldy #GLOBALS_ICON_WIDTH
    lda [GlobalPointer],y
    clc
    adc #8
    sta WidthResult
    ldy #0
    brl EndPlainly
.endproc

;; TrackControl: follows the mouse in a control until the button is up, highlights the part that it is in, and calls
;; the action procedure. A thumb is dragged. The caller's result is the part where the button went up, or 0.
;; Out: A = 0, carry = clear
.proc TrackControl
    ;; The control's handle.
    TrackedControl = $4E

    ;; The program's action procedure, 0 for none. With bit 31 set, the control's own is used.
    ActionProcedure = $52

    ;; The line where the button went down, on the screen.
    StartLine = $56

    ;; Its column.
    StartColumn = $58

    ;; The part.
    Result = $5A

    ;; The part where the button went down.
    StartPart = $2D

    jsr BeginCall
    jsr LoadSubject
    bcc HasControl
    brl EndWithThreeLongs

    ;; There is a control.
    HasControl:
    stz Result
    stz StartPart
    jsr SetOwnerPort
    jsr KeepDrawingState
    ldx StartColumn
    lda StartLine
    jsr LoadLocalPlace
    jsr FindPart
    sta StartPart
    bne InPart
    brl End

    ;; The mouse is in a part of it.
    InPart:
    tax
    and #PART_DRAGGED
    bne DragPart

    ;; Highlights the part, and calls the action procedure if the mouse is in it.
    Follow:
    jsr HighlightTracked
    lda Result
    beq CheckButton
    sta Argument
    stz Argument + 2
    jsr CallAction

    ;; Is the button still down?
    CheckButton:
    jsr LoadMousePlace
    jsr CheckButtonUp
    bcs Follow
    sta MouseLine
    stx MouseColumn
    jsr HighlightTracked
    lda Result
    beq Act
    lda #0
    jsr Highlight
    bra End

    ;; The part can be dragged. Does the definition procedure do it?
    DragPart:
    stx Result
    ldy #0
    txa
    ldx #MESSAGE_DRAG
    jsr SendArgument
    pha
    cmp #0
    beq CheckDragged
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl CheckDragged
    stx Result

    ;; It gives a part in the high word, or 0 for this routine to do it.
    CheckDragged:
    pla
    bne End

    ; The pointer is 4 bytes before the block, a bug of Apple's, so limits that a definition procedure stores are read
    ; from the wrong place.
    jsr PushLimitBlock
    pla
    ply
    ldx #MESSAGE_THUMB
    jsr SendArgument
    tax
    bne Drag
    jsr SetThumbLimits

    ;; The limits are there: drags the thumb.
    Drag:
    jsr LoadDraggedBox
    pha
    pha
    lda #0
    pha
    pha
    jsr PushDragPattern
    pei (MouseColumn)
    pei (MouseLine)
    jsr PushDraggedBox
    jsr PushLimitBox
    jsr PushSlopBox
    jsr PushAxis
    ldx #TOOL_DRAG_RECT
    jsl ToolDispatcher
    pla
    sta Argument
    pla
    sta Argument + 2
    ora Argument
    beq End
    ldx #MESSAGE_POSITION
    jsr SendMessage
    tax
    bne Act
    jsr ThumbDragged

    ;; Calls the action procedure, for a thumb or for a button that went up outside the part.
    Act:
    jsr CallAction

    ;; Ends the call.
    End:
    jsr RestoreDrawingState
    ldy #0
    brl EndWithThreeLongs
.endproc

;; Highlights the part where the button went down while the mouse is in it, and no part while it isn't.
.proc HighlightTracked
    lda MouseLine
    ldx MouseColumn
    jsr FindPart
    beq Changed
    cmp TrackControl::StartPart
    beq Changed
    lda #0

    ;; Has that changed?
    Changed:
    cmp TrackControl::Result
    beq Exit
    sta TrackControl::Result
    brl Highlight

    ;; It hasn't.
    Exit:
    rts
.endproc

;; Pushes the pointer to a place in the control's record, under the return address.
;; In: A = the place
.proc PushRecordPlace
    ply
    ldx ControlPointer + 2
    clc
    adc ControlPointer
    bcc HasPointer
    inx

    ;; The pointer is right.
    HasPointer:
    phx
    pha
    phy
    rts
.endproc

;; Calls the action procedure: the program's, the control's own, or the definition procedure with <MESSAGE_TRACK>.
.proc CallAction
    lda TrackControl::ActionProcedure
    ora TrackControl::ActionProcedure + 2
    beq Exit
    lda TrackControl::ActionProcedure + 2
    bpl ProgramAction
    jsr LoadControl
    ldy #CONTROL_ACTION
    lda [ControlPointer],y
    iny
    iny
    ora [ControlPointer],y
    beq Exit
    lda [ControlPointer],y
    bpl OwnAction
    ldx #MESSAGE_TRACK
    brl SendMessage

    ;; The control's own has an address.
    OwnAction:
    dey
    lda [ControlPointer],y
    tax
    ldy #CONTROL_ACTION
    lda [ControlPointer],y
    bra Call

    ;; The program's.
    ProgramAction:
    ldx TrackControl::ActionProcedure + 1
    lda TrackControl::ActionProcedure

    ;; Calls it with the part and the control's handle, in the program's direct page.
    Call:
    tay
    pei (ControlHandle + 2)
    pei (ControlHandle)
    phd
    pha
    pei (TrackControl::Result)
    pei (ControlHandle + 2)
    pei (ControlHandle)
    lda KeptPage
    tcd
    tya
    jsl FIRMWARE_BANK + CallAddress
    pla
    pld
    pla
    sta ControlHandle
    pla
    sta ControlHandle + 2
    brl LoadControl

    ;; There is none.
    Exit:
    rts
.endproc

;; Asks which part of the control a place in the window is in.
;; In: A = the line, X = the column
;; Out: A = the part or 0, zero = set for 0
.proc FindPart
    sta Argument
    stx Argument + 2
    jsr LoadControl
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #CONTROL_INVISIBLE
    bne None
    iny
    lda [ControlPointer],y
    and #$00FF
    cmp #PART_INACTIVE
    bne CheckBox

    ;; The control isn't visible or isn't active.
    None:
    lda #0
    rts

    ;; Is the place in the control's rectangle?
    CheckBox:
    ldy #8
    jsr TestPlace
    beq Exit
    ldx #MESSAGE_TEST
    jsr SendMessage
    tay

    ;; Returns the part.
    Exit:
    rts
.endproc

;; Makes the call <HiliteControl> for the control.
;; In: A = the part
.proc Highlight
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_HILITE_CONTROL
    jsl ToolDispatcher
    brl LoadControl
.endproc

;; Looks whether the mouse's button is up.
;; Out: carry = clear once it is up, A = the line of the mouse in the window then, X = its column
.proc CheckButtonUp
    pha
    pea RELEASE_EVENTS
    jsr PushEvent
    ldx #TOOL_GET_NEXT_EVENT
    jsl ToolDispatcher
    pla
    bne IsUp
    ldy #GLOBALS_EVENT_MODIFIERS
    lda [GlobalPointer],y
    and #MODIFIER_BUTTON_UP
    bne IsUp
    sec
    rts

    ;; It is: loads its place.
    IsUp:
    jsr PushEventPlace
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    ldy #GLOBALS_EVENT_PLACE + 2
    lda [GlobalPointer],y
    tax
    dey
    dey
    lda [GlobalPointer],y
    clc
    rts
.endproc

;; Stores the mouse's place in the window in <MouseLine>.
.proc LoadMousePlace
    lda #MouseLine
    jsr PushPagePlace
    ldx #TOOL_GET_MOUSE
    jsl ToolDispatcher
    rts
.endproc

;; Goes to an address, as a jsl to it does.
;; In: A = the low word of the address, X = its bits 8 to 23
.proc CallAddress
    ;; The address less one, for the rtl.
    AddressLow = $01

    phx
    phb
    dec a
    sta AddressLow,s
    rtl
.endproc

;; MoveControl: moves a control to another place in its window. A visible control is erased first, and drawn there.
;; Out: A = 0, carry = clear
.proc MoveControl
    ;; The new top, then how far it moves.
    LineChange = $52

    ;; The new left side, then how far it moves.
    ColumnChange = $54

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #HANDLE_ATTRIBUTES
    lda [ControlHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [ControlHandle],y
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #CONTROL_INVISIBLE
    pha
    bne Move
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_HIDE_CONTROL
    jsl ToolDispatcher

    ;; Moves its rectangle.
    Move:
    lda #CONTROL_RECTANGLE
    jsr PushRecordPlace
    lda ColumnChange
    ldy #CONTROL_RECTANGLE + 2
    sec
    sbc [ControlPointer],y
    sta ColumnChange
    pha
    lda LineChange
    dey
    dey
    sec
    sbc [ControlPointer],y
    sta LineChange
    pha
    ldx #TOOL_OFFSET_RECT
    jsl ToolDispatcher
    ldy ColumnChange
    lda LineChange
    ldx #MESSAGE_MOVE
    jsr SendArgument
    pla
    bne End
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_SHOW_CONTROL
    jsl ToolDispatcher

    ;; Ends the call. The record isn't locked any more, even where the program had locked it.
    End:
    ldy #HANDLE_ATTRIBUTES
    lda [ControlHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [ControlHandle],y
    ldy #0
    brl EndWithTwoLongs
.endproc

;; FindControl: finds the control at a place on the screen, and puts the part in the caller's result. The control's
;; handle goes to the program's pointer.
;;
;; It looks from the last control of the window's list to the first. For a place in none of them, the first one's handle
;; goes to the pointer. For a window without controls, nothing does.
;; Out: A = 0, carry = clear
.proc FindControl
    ;; The pointer to the window.
    WindowToSearch = $4E

    ;; The line on the screen, then in the window.
    Line = $52

    ;; The column.
    Column = $54

    ;; The pointer to where the control's handle goes.
    HandlePointer = $56

    ;; The part.
    Result = $5A

    jsr BeginCall
    stz Result
    jsr LoadWindow
    bcs End
    jsr SetOwnerPort
    ldx Column
    lda Line
    jsr LoadLocalPlace
    sta Line
    stx Column
    stz ControlHandle
    stz ControlHandle + 2
    jsr LoadControlBefore

    ;; Is the place in this control?
    CheckControl:
    ldx Column
    lda Line
    jsr FindPart
    sta Result
    tax
    bne Store
    jsr LoadControl
    jsr LoadControlBefore
    bcc CheckControl

    ;; Stores the handle of the control, or of the window's first one if the place is in none.
    Store:
    lda ControlHandle
    sta [HandlePointer]
    ldy #2
    lda ControlHandle + 2
    sta [HandlePointer],y

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithThreeLongs
.endproc

;; Loads the control that is before this one in the window's list, or the last one for the handle 0.
;; Out: carry = set when there is none
.proc LoadControlBefore
    ;; The handle of the control that is after it.
    NextHandle = $2D

    lda ControlHandle
    sta NextHandle
    lda ControlHandle + 2
    sta NextHandle + 2
    jsr LoadFirstControl
    lda ControlHandle
    cmp NextHandle
    bne CheckNext
    lda ControlHandle + 2
    cmp NextHandle + 2
    beq Exit

    ;; Is it after this control?
    CheckNext:
    lda [ControlPointer]
    cmp NextHandle
    bne GoOn
    ldy #CONTROL_NEXT + 2
    lda [ControlPointer],y
    cmp NextHandle + 2
    clc
    beq Exit

    ;; It isn't: goes on with the next one.
    GoOn:
    jsr LoadNextControl
    bne CheckNext
    sec

    ;; Returns.
    Exit:
    rts
.endproc

;; Turns a place on the screen to one in the port.
;; In: A = the line, X = the column
;; Out: A = the line, X = the column
.proc LoadLocalPlace
    sta MouseLine
    stx MouseColumn
    jsr PushMousePlace
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    lda MouseLine
    ldx MouseColumn
    rts
.endproc

;; TestControl: puts the part of a control that a place in the window is in, or 0, in the caller's result.
;; Out: A = 0, carry = clear
.proc TestControl
    ;; The line.
    Line = $52

    ;; The column.
    Column = $54

    ;; The part.
    Result = $56

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldx Column
    lda Line
    jsr FindPart
    sta Result

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithTwoLongs
.endproc

;; DragControl: has the user drag a control to another place, and moves it there.
;; Out: A = 0, carry = clear
.proc DragControl
    ;; The direction that it can be dragged in, or 0 for both.
    Axis = $52

    ;; The pointer to the rectangle that the mouse may leave the limits into.
    SlopPointer = $54

    ;; The pointer to the rectangle with the limits.
    LimitPointer = $58

    ;; The place where the button went down.
    StartPlace = $5C

    ;; How far it was dragged.
    LineChange = $2D

    ;; The columns.
    ColumnChange = $2F

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #0
    tya
    ldx #MESSAGE_DRAG
    jsr SendArgument
    tax
    bne End
    stz Argument
    jsr LoadDraggedBox
    pha
    pha
    lda #0
    pha
    pha
    ldy #PATTERN_WHITE
    jsr MakePattern
    phx
    phy
    pei (StartPlace + 2)
    pei (StartPlace)
    jsr PushDraggedBox
    pei (LimitPointer + 2)
    pei (LimitPointer)
    pei (SlopPointer + 2)
    pei (SlopPointer)
    pei (Axis)
    ldx #TOOL_DRAG_RECT
    jsl ToolDispatcher
    pla
    sta LineChange
    pla
    sta ColumnChange
    ora LineChange
    beq End
    jsr LoadControl
    ldy #CONTROL_RECTANGLE + 2
    lda [ControlPointer],y
    clc
    adc ColumnChange
    pha
    dey
    dey
    lda [ControlPointer],y
    clc
    adc LineChange
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_MOVE_CONTROL
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithNineWords
.endproc

;; Has the rectangle to drag be the one of the control, or of its thumb, unless the definition procedure stores one
;; itself.
;; In: Argument = 0 for the control, or another number for its thumb
.proc LoadDraggedBox
    ;; The high word of the pointer to the rectangle.
    PointerHigh = $03

    jsr PushDraggedBox
    lda Argument
    beq Ask
    lda PointerHigh,s
    ora #$8000
    sta PointerHigh,s

    ;; Bit 31 of the pointer is 1 for the thumb.
    Ask:
    pla
    ply
    ldx #MESSAGE_DRAGGED_RECTANGLE
    jsr SendArgument
    tax
    bne Exit
    jsr LoadControl
    ldy #CONTROL_RECTANGLE
    lda Argument + 2
    bpl Copy
    ldy #SCROLL_BAR_THUMB_TOP

    ;; Copies the rectangle from the control's record.
    Copy:
    ldx #GLOBALS_DRAGGED

    ;; The next word.
    CopyWord:
    lda [ControlPointer],y
    phy
    txy
    sta [GlobalPointer],y
    ply
    iny
    iny
    inx
    inx
    cpx #GLOBALS_DRAGGED + RECTANGLE_BYTES
    bne CopyWord

    ;; Returns.
    Exit:
    rts
.endproc

;; CallCtlDefProc: sends a message to a control's definition procedure, and puts what it gives in the caller's result.
;;
;; The handle comes from the stack in the direct page, which has the same place.
;; Out: A = 0, carry = clear
.proc CallCtlDefProc
    ;; The long word for it.
    MessageArgument = $4E

    ;; The message.
    Message = $52

    ;; The control's handle.
    MessageControl = $54

    ;; What it gives.
    Result = $58

    jsr BeginCall
    lda MessageControl,s
    sta ControlHandle
    lda MessageControl + 2,s
    sta ControlHandle + 2
    jsr LoadControl
    jsr LoadVisibleBox
    jsr KeepDrawingState
    jsr PrepareDrawing
    lda MessageArgument
    ldy MessageArgument + 2
    ldx Message
    jsr SendArgument
    sta Result
    stx Result + 2
    jsr RestoreDrawingState
    ldy #0
    brl EndWithFiveWords
.endproc

;; SetCtlParamPtr: keeps a pointer to the texts that go in static texts.
;; Out: A = 0, carry = clear
.proc SetCtlParamPtr
    ;; The pointer.
    NewPointer = $4E

    jsr BeginCall
    lda NewPointer
    ldy #GLOBALS_PARAMETERS
    sta [GlobalPointer],y
    iny
    iny
    lda NewPointer + 2
    sta [GlobalPointer],y
    ldy #0
    brl EndWithLong
.endproc

;; GetCtlParamPtr: puts the pointer of <SetCtlParamPtr> in the caller's result.
;; Out: A = 0, carry = clear
.proc GetCtlParamPtr
    ;; The pointer.
    Result = $4E

    jsr BeginCall
    ldy #GLOBALS_PARAMETERS
    lda [GlobalPointer],y
    sta Result
    iny
    iny
    lda [GlobalPointer],y
    sta Result + 2
    ldy #0
    brl EndPlainly
.endproc
