; retrocore: style=strict
;; The calls that make, change, show and draw controls.

;; NewControl: makes a control, puts it first in its window's list, and has its definition procedure initialize it.
;; The caller's result is its handle, or 0.
;; Out: A = the error or 0, carry = set for an error
.proc NewControl
    ;; The pointer to its color table, or 0.
    ColorTable = $4E

    ;; The long word for the program.
    Reference = $52

    ;; Its definition procedure: an address, or one of the ROM's in the high byte.
    Procedure = $56

    ;; Its second parameter.
    Parameter2 = $5A

    ;; Its first parameter.
    Parameter1 = $5C

    ;; Its value.
    NewValue = $5E

    ;; Its flags. The high byte is the highlighted part.
    NewFlags = $60

    ;; The pointer to its title, or a scroll bar's two sizes.
    Title = $62

    ;; The pointer to its rectangle.
    NewRectangle = $66

    ;; The pointer to its window.
    Owner = $6A

    ;; The control's handle.
    Result = $6E

    jsr BeginCall
    ldx Owner + 2
    lda Owner
    jsr SetWindowRecord
    stz Argument
    stz Argument + 2
    ldx Procedure + 1
    lda Procedure
    bne AskAddress
    txy
    bne AskAddress
    lda Procedure + 2
    ldx #MESSAGE_RECORD_SIZE
    jsr GoToRomDefinition
    bra MakeRecord

    ;; The procedure has an address.
    AskAddress:
    ldy #MESSAGE_RECORD_SIZE
    jsr CallDefinition

    ;; A has the size of its record.
    MakeRecord:
    pha
    pha
    pha
    phx
    pha
    ldy #GLOBALS_USER
    lda [GlobalPointer],y
    pha
    lda #0
    pha
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    tay
    pla
    sta ControlHandle
    sta Result
    pla
    sta ControlHandle + 2
    sta Result + 2
    plx
    bcc HasRecord
    brl End

    ;; The record is there.
    HasRecord:
    phx
    jsr LoadControl
    ply
    sep #%00100000

    ;; Clears the record from its end on, but not the last byte.
    ClearRecord:
    .a8
    dey
    lda #0

    ;; The next byte.
    ClearByte:
    dey
    sta [ControlPointer],y
    bne ClearByte
    rep #%00100000
    .a16

    ; The window's first control is the next one now.
    ldy #WINDOW_RECORD_CONTROLS
    lda [WindowRecord],y
    sta [ControlPointer]
    lda ControlHandle
    sta [WindowRecord],y
    iny
    iny
    lda [WindowRecord],y
    tax
    lda ControlHandle + 2
    sta [WindowRecord],y
    ldy #CONTROL_NEXT + 2
    txa
    sta [ControlPointer],y
    iny
    iny
    lda Owner
    sta [ControlPointer],y
    iny
    iny
    lda Owner + 2
    sta [ControlPointer],y
    ldy #6
    ldx #CONTROL_RECTANGLE + 6

    ;; Copies the rectangle.
    CopyWord:
    lda [NewRectangle],y
    phy
    txy
    sta [ControlPointer],y
    ply
    dex
    dex
    dey
    dey
    bpl CopyWord
    lda NewFlags
    ldy #CONTROL_FLAGS
    sta [ControlPointer],y
    lda NewValue
    ldy #CONTROL_VALUE
    sta [ControlPointer],y
    lda Procedure
    ldy #CONTROL_PROCEDURE
    sta [ControlPointer],y
    iny
    iny
    lda Procedure + 2
    sta [ControlPointer],y
    lda Title
    ldy #CONTROL_DATA
    sta [ControlPointer],y
    iny
    iny
    lda Title + 2
    sta [ControlPointer],y
    lda Reference
    ldy #CONTROL_REFERENCE
    sta [ControlPointer],y
    iny
    iny
    lda Reference + 2
    sta [ControlPointer],y
    lda ColorTable
    ldy #CONTROL_COLORS
    sta [ControlPointer],y
    iny
    iny
    lda ColorTable + 2
    sta [ControlPointer],y
    lda Parameter1
    ldy Parameter2
    ldx #MESSAGE_INITIALIZE
    jsr SendArgument

    ;; There is no error.
    Initialized:
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithEightLongs
.endproc

;; DisposeControl: takes a control out of its window's list and frees it.
;; Out: A = the error or 0, carry = set for an error
.proc DisposeControl
    jsr BeginCall
    jsr LoadSubject
    bcs End
    jsr RemoveControl

    ;; Ends the call.
    End:
    brl EndWithLong
.endproc

;; KillControls: frees all the controls of a window.
;;
;; For a tool set that isn't active, the error is 1.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
;; Out: A = the error or 0, carry = set for an error
.proc KillControls
    cmp #0
    bne Active
    cpy #0
    bne Active
    lda #1
    sec
    rtl

    ;; The tool set is active.
    Active:
    jsr BeginCall

    ;; Frees the window's first control. The owner is stored in its record again before that.
    NextControl:
    jsr LoadWindow
    bcs DisposeControl::End
    ldy #CONTROL_OWNER
    lda Subject
    sta [ControlPointer],y
    iny
    iny
    lda Subject + 2
    sta [ControlPointer],y
    jsr RemoveControl
    bcc NextControl
    bra DisposeControl::End
.endproc

;; Takes a control out of its window's list and frees it, unless its definition procedure doesn't allow it.
;; Out: Y = the error or 0, carry = set for an error
.proc RemoveControl
    ;; The pointer to the record of the control.
    OldPointer = $2D

    ldx #MESSAGE_DISPOSE
    jsr SendArgument
    clc
    tax
    bne End
    pei (ControlHandle + 2)
    pei (ControlHandle)
    jsr LoadControl
    sta OldPointer
    stx OldPointer + 2
    jsr LoadOwner
    clc

    ; The place of the handle of the window's first control is like the one of a control's next one.
    adc #WINDOW_RECORD_CONTROLS
    bcc HasPointer
    inx

    ;; The pointer is right.
    HasPointer:
    sta ControlPointer
    stx ControlPointer + 2

    ;; Is this control's next one the one that goes away?
    FindControlBefore:
    ldy #CONTROL_NEXT + 2
    lda [ControlPointer],y
    tax
    lda [ControlPointer]
    tay
    cmp 1,s
    bne NotThis
    txa
    cmp 3,s
    beq Found

    ;; It isn't. Is there another?
    NotThis:
    sty ControlHandle
    stx ControlHandle + 2
    ora ControlHandle
    bne GoOn
    pla
    pla
    sec
    ldy #ERROR_NOT_IN_LIST
    rts

    ;; Goes on with the next control.
    GoOn:
    jsr LoadControl
    bra FindControlBefore

    ;; It is: the control's next one takes its place.
    Found:
    lda [OldPointer]
    sta [ControlPointer]
    ldy #CONTROL_NEXT + 2
    lda [OldPointer],y
    sta [ControlPointer],y
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; There is no error.
    End:
    ldy #0
    rts
.endproc

;; SetCtlIcons: has another font be the one with the icons, and puts the handle of the one before in the caller's
;; result.
;; Out: A = 0, carry = clear
.proc SetCtlIcons
    ;; The font from before.
    Result = $52

    ; With bit 31 of the handle set, the call only gives the font.
    jsr BeginCall
    jsr PushIconFont
    pla
    sta Result
    pla
    sta Result + 2
    ldx Subject + 2
    bmi End
    lda Subject
    jsr SetIconFont

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithLong
.endproc

;; SetCtlTitle: gives a control another title, or a scroll bar two other sizes, and draws it.
;; Out: A = 0, carry = clear
.proc SetCtlTitle
    ;; The reference to the title.
    Title = $52

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #CONTROL_DATA
    lda Title
    sta [ControlPointer],y
    iny
    iny
    lda Title + 2
    sta [ControlPointer],y
    jsr LoadVisibleBox
    jsr KeepDrawingState
    jsr DrawControl
    jsr RestoreDrawingState

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithTwoLongs
.endproc

;; GetCtlTitle: puts the reference to a control's title in the caller's result.
;; Out: A = 0, carry = clear
.proc GetCtlTitle
    ;; The reference.
    Result = $52

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #CONTROL_DATA
    lda [ControlPointer],y
    sta Result
    iny
    iny
    lda [ControlPointer],y
    sta Result + 2

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithLong
.endproc

;; SetCtlValue: gives a control another value, and sends <MESSAGE_NEW_VALUE> to its definition procedure if the value
;; changes.
;; Out: A = 0, carry = clear
.proc SetCtlValue
    ;; The value.
    NewValue = $52

    ;; The one from before.
    OldValue = $2D

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #CONTROL_VALUE
    lda [ControlPointer],y
    cmp NewValue
    beq End
    sta OldValue
    lda NewValue
    sta [ControlPointer],y
    jsr LoadVisibleBox
    jsr KeepDrawingState
    jsr PrepareDrawing
    ldy OldValue
    lda NewValue
    ldx #MESSAGE_NEW_VALUE
    jsr SendArgument
    jsr RestoreDrawingState

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithThreeWords
.endproc

;; GetCtlValue: puts a control's value in the caller's result.
;; Out: A = 0, carry = clear
.proc GetCtlValue
    ;; The value.
    Result = $52

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #CONTROL_VALUE
    lda [ControlPointer],y
    sta Result

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithLong
.endproc

;; SetCtlParams: sends other parameters to a control's definition procedure. For a scroll bar they are the size of the
;; data and of the part that shows.
;; Out: A = 0, carry = clear
.proc SetCtlParams
    ;; The low word for the procedure.
    Parameter1 = $52

    ;; The high word.
    Parameter2 = $54

    jsr BeginCall
    jsr LoadSubject
    bcs End
    jsr LoadVisibleBox
    jsr KeepDrawingState
    jsr PrepareDrawing
    lda Parameter1
    ldy Parameter2
    ldx #MESSAGE_NEW_PARAMETERS
    jsr SendArgument
    jsr RestoreDrawingState

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithTwoLongs
.endproc

;; GetCtlParams: puts the two words of a control's data in the caller's result, the high one first.
;; Out: A = 0, carry = clear
.proc GetCtlParams
    ;; The high word.
    Result2 = $52

    ;; The low word.
    Result1 = $54

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #CONTROL_DATA + 2
    lda [ControlPointer],y
    sta Result2
    dey
    dey
    lda [ControlPointer],y
    sta Result1

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithLong
.endproc

;; GetCtlDPage: puts the tool set's direct page, which other tool sets use too, in the caller's result.
;; Out: A = 0, carry = clear
.proc GetCtlDPage
    ;; The direct page.
    Result = $4E

    jsr BeginCall
    ldy #GLOBALS_PAGE
    lda [GlobalPointer],y
    sta Result
    ldy #0
    brl EndPlainly
.endproc

;; SetCtlAction: gives a control another action procedure.
;; Out: A = 0, carry = clear
.proc SetCtlAction
    jsr BeginCall
    jsr LoadSubject
    bcs SetCtlRefCon::End
    ldy #24
    bra SetCtlRefCon::StoreLong
.endproc

;; GetCtlAction: puts the address of a control's action procedure in the caller's result.
;; Out: A = 0, carry = clear
.proc GetCtlAction
    jsr BeginCall
    jsr LoadSubject
    bcs GetCtlRefCon::End
    ldy #24
    bra GetCtlRefCon::LoadLong
.endproc

;; SetCtlRefCon: gives a control another long word for the program.
;; Out: A = 0, carry = clear
.proc SetCtlRefCon
    ;; The long word to store.
    NewLong = $52

    jsr BeginCall
    jsr LoadSubject
    bcs Finish
    ldy #CONTROL_REFERENCE

    ;; Stores a long word at the place Y in the control's record. Other calls go on here.
    StoreLong:
    lda NewLong
    sta [ControlPointer],y
    iny
    iny
    lda NewLong + 2
    sta [ControlPointer],y

    ;; There is no error.
    Finish:
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithTwoLongs
.endproc

;; GetCtlRefCon: puts a control's long word for the program in the caller's result.
;; Out: A = 0, carry = clear
.proc GetCtlRefCon
    ;; The long word.
    Result = $52

    jsr BeginCall
    jsr LoadSubject
    bcs Finish
    ldy #CONTROL_REFERENCE

    ;; Gives the long word at the place Y in the control's record. Other calls go on here.
    LoadLong:
    lda [ControlPointer],y
    sta Result
    iny
    iny
    lda [ControlPointer],y
    sta Result + 2

    ;; There is no error.
    Finish:
    ldy #0

    ;; Ends the call.
    End:
    brl EndWithLong
.endproc

;; HiliteControl: highlights a part of a control, or no part for 0, or has the control be inactive for
;; <PART_INACTIVE>.
;; Out: A = 0, carry = clear
.proc HiliteControl
    ;; The part.
    Part = $52

    ;; The part to draw: the one that was highlighted, or 0 for the whole control if it was inactive.
    ChangedPart = $29

    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #CONTROL_HIGHLIGHT
    lda [ControlPointer],y
    and #$00FF
    sta ChangedPart
    cmp Part
    beq End
    cmp #PART_INACTIVE
    bne StorePart
    stz ChangedPart

    ;; Stores the part, and draws the control.
    StorePart:
    lda [ControlPointer],y
    and #$FF00
    ora Part
    sta [ControlPointer],y
    jsr LoadVisibleBox
    jsr KeepDrawingState
    jsr DrawPart
    jsr RestoreDrawingState

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithThreeWords
.endproc

;; HideControl: erases a control and has it be not visible. The window's update draws what is behind it.
;; Out: A = 0, carry = clear
.proc HideControl
    jsr BeginCall
    lda #PARTS_HIDE
    bra EraseControl::Erase
.endproc

;; EraseControl: erases a control and has it be not visible. The window's update leaves its place alone.
;; Out: A = 0, carry = clear
.proc EraseControl
    ;; <PARTS_HIDE> or <PARTS_ERASE>.
    KeptParts = $01

    jsr BeginCall
    lda #PARTS_ERASE

    ;; <HideControl> goes on here.
    Erase:
    pha
    jsr LoadSubject
    bcs End
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #CONTROL_INVISIBLE
    bne End
    lda [ControlPointer],y
    ora #CONTROL_INVISIBLE
    sta [ControlPointer],y
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl EraseBox
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #CONTROL_HAS_PARTS
    beq EraseBox
    lda KeptParts,s
    ldy #0
    ldx #MESSAGE_PARTS
    jsr SendArgument

    ;; Erases the control's rectangle, which is larger for a button with a bold outline.
    EraseBox:
    jsr SetOwnerPort
    jsr LoadBox

    ; Is it a control of the ROM with this flag? Its procedure has 0 in the lower 3 bytes. The kind isn't looked at.
    ldy #CONTROL_PROCEDURE
    lda [ControlPointer],y
    iny
    ora [ControlPointer],y
    bne HasBox
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #BUTTON_BOLD
    beq HasBox
    jsr WidenBox

    ;; The rectangle is right.
    HasBox:
    jsr PushBox
    ldx #TOOL_ERASE_RECT
    jsl ToolDispatcher
    lda KeptParts,s
    bne End
    jsr PushBox
    ldx #TOOL_INVAL_RECT
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    pla
    ldy #0
    brl EndWithLong
.endproc

;; DrawOneCtl: draws a control.
;; Out: A = 0, carry = clear
.proc DrawOneCtl
    jsr BeginCall
    jsr LoadSubject
    bcs ShowControl::End
    ldx #PARTS_DRAW
    bra ShowControl::Tell
.endproc

;; ShowControl: has a control be visible, and draws it.
;; Out: A = 0, carry = clear
.proc ShowControl
    jsr BeginCall
    jsr LoadSubject
    bcs End
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #CONTROL_INVISIBLE
    beq End
    lda [ControlPointer],y
    and #$FFFF - CONTROL_INVISIBLE
    sta [ControlPointer],y
    ldx #PARTS_SHOW

    ;; <DrawOneCtl> goes on here. A control of several parts gets <MESSAGE_PARTS>.
    Tell:
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl Draw
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #CONTROL_HAS_PARTS
    beq Draw
    txa
    ldy #0
    ldx #MESSAGE_PARTS
    jsr SendArgument

    ;; Draws it.
    Draw:
    jsr LoadVisibleBox
    jsr KeepDrawingState
    jsr DrawControl
    jsr RestoreDrawingState

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithLong
.endproc

;; DrawControls: draws all the controls of a window that is visible.
;; Out: A = 0, carry = clear
.proc DrawControls
    jsr BeginCall
    jsr LoadWindow
    bcs End
    ldy #WINDOW_RECORD_FRAME
    lda [WindowRecord],y
    and #FRAME_VISIBLE
    beq End
    jsr LoadVisibleBox
    jsr KeepDrawingState

    ;; Draws the next control.
    NextControl:
    jsr DrawControl
    jsr LoadControl
    jsr LoadNextControl
    bne NextControl
    jsr RestoreDrawingState

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithLong
.endproc

;; InvalCtls: has the window's update draw the places of all controls of a visible window.
;; Out: A = 0, carry = clear
.proc InvalCtls
    jsr BeginCall
    jsr LoadWindow
    bcs End
    ldy #WINDOW_RECORD_FRAME
    lda [WindowRecord],y
    and #FRAME_VISIBLE
    beq End

    ; Keeps the port and its origin.
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pei (Subject + 2)
    pei (Subject)
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pha
    pha
    pha
    pha
    tsc
    inc a
    pea 0
    pha
    ldx #TOOL_GET_PORT_RECT
    jsl ToolDispatcher
    pei (Subject + 2)
    pei (Subject)
    ldx #TOOL_START_DRAWING
    jsl ToolDispatcher

    ;; Adds the next control's rectangle to what the update draws.
    NextControl:
    lda ControlPointer
    clc
    adc #CONTROL_RECTANGLE
    tax
    lda ControlPointer + 2
    adc #0
    pha
    phx
    ldx #TOOL_INVAL_RECT
    jsl ToolDispatcher
    jsr LoadControl
    jsr LoadNextControl
    bne NextControl
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher
    pla
    pla
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithLong
.endproc

;; Function $36, which the guide doesn't have: sends <MESSAGE_WINDOW_STATE> to all extended controls of a visible
;; window. The window's update draws the places of the others.
;; Out: A = 0, carry = clear
.proc TellWindowState
    ;; The word for the definition procedures.
    WindowState = $52

    jsr BeginCall
    jsr LoadWindow
    bcs End
    ldy #WINDOW_RECORD_FRAME
    lda [WindowRecord],y
    and #FRAME_VISIBLE
    beq End
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pei (Subject + 2)
    pei (Subject)
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pha
    pha
    pha
    pha
    tsc
    inc a
    pea 0
    pha
    ldx #TOOL_GET_PORT_RECT
    jsl ToolDispatcher
    pei (Subject + 2)
    pei (Subject)
    ldx #TOOL_START_DRAWING
    jsl ToolDispatcher

    ;; Is the next control an extended one?
    NextControl:
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bmi Extended
    lda ControlPointer
    clc
    adc #CONTROL_RECTANGLE
    tax
    lda ControlPointer + 2
    adc #0
    pha
    phx
    ldx #TOOL_INVAL_RECT
    jsl ToolDispatcher
    bra GoOn

    ;; It is: sends the message.
    Extended:
    lda WindowState
    ldy #0
    ldx #MESSAGE_WINDOW_STATE
    jsr SendArgument

    ;; Goes on with the next one.
    GoOn:
    jsr LoadControl
    jsr LoadNextControl
    bne NextControl
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher
    pla
    pla
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    ldy #0
    brl EndWithThreeWords
.endproc

;; Stores the rectangle around the visible region of the control's port in the tool set's block, for <DrawControl>.
.proc LoadVisibleBox
    ;; The handle of the region, then the pointer to its rectangle.
    Region = $2D

    pei (Region + 2)
    pei (Region)
    jsr SetOwnerPort
    pha
    pha
    ldx #TOOL_GET_VIS_HANDLE
    jsl ToolDispatcher
    pla
    sta Region
    pla
    sta Region + 2
    ldy #2
    lda [Region],y
    tay
    lda [Region]
    clc
    adc #VISIBLE_REGION_BOX
    bcc HasPointer
    iny

    ;; The pointer is right.
    HasPointer:
    sta Region
    sty Region + 2
    ldy #6
    ldx #GLOBALS_VISIBLE_RIGHT

    ;; Copies the next word, from the end.
    CopyWord:
    lda [Region],y
    phy
    txy
    sta [GlobalPointer],y
    ply
    dex
    dex
    dey
    dey
    bpl CopyWord
    pla
    sta Region
    pla
    sta Region + 2
    rts
.endproc

;; Draws the control, if it is visible and its rectangle isn't outside the port's visible region.
.proc DrawControl
    stz Argument
.endproc

;; Draws a part of the control, or all of it for 0.
;; In: Argument = the part
.proc DrawPart
    stz Argument + 2
    jsr LoadControl
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #CONTROL_INVISIBLE
    bne Exit

    ; A button with a bold outline has a larger rectangle.
    jsr LoadBox
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    and #$FFFF - CONTROL_EXTENDED
    dey
    dey
    ora [ControlPointer],y
    bne CheckTop
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #BUTTON_BOLD
    beq CheckTop
    jsr WidenBox

    ;; Is the rectangle below the visible one?
    CheckTop:
    lda BoxTop
    bmi CheckLeft
    ldy #GLOBALS_VISIBLE_BOTTOM
    cmp [GlobalPointer],y
    bcs Exit

    ;; Is it to its right?
    CheckLeft:
    lda BoxLeft
    bmi CheckBottom
    ldy #GLOBALS_VISIBLE_RIGHT
    cmp [GlobalPointer],y
    bcs Exit

    ;; Is it above it, or to its left? Where the visible rectangle's top or left side is negative, the control is
    ;; drawn without looking further.
    CheckBottom:
    ldy #GLOBALS_VISIBLE_TOP
    lda [GlobalPointer],y
    bmi Draw
    lda BoxBottom
    bmi Exit
    ldy #GLOBALS_VISIBLE_TOP
    cmp [GlobalPointer],y
    bcc Exit
    ldy #GLOBALS_VISIBLE_LEFT
    lda [GlobalPointer],y
    bmi Draw
    lda BoxRight
    bmi Exit
    ldy #GLOBALS_VISIBLE_LEFT
    cmp [GlobalPointer],y
    bcs Draw

    ;; It isn't visible.
    Exit:
    rts

    ;; Sends <MESSAGE_DRAW> to the definition procedure.
    Draw:
    jsr PrepareDrawing
    ldx #MESSAGE_DRAW
    brl SendMessage
.endproc

;; Stores in the tool set's block whether the control is inactive or highlighted, for its definition procedure, and
;; has the pen be as usual.
;; Out: Argument = the highlighted part in its low word, which stays as it was without one; the high word is $FFFF for
;;   an inactive control, whose low word is 0, and 0 for others
.proc PrepareDrawing
    jsr LoadControl
    lda #0
    ldy #GLOBALS_INACTIVE
    sta [GlobalPointer],y
    ldy #GLOBALS_HIGHLIGHT
    sta [GlobalPointer],y
    stz Argument + 2
    jsr LoadOwner
    ldy #WINDOW_RECORD_FRAME
    lda [WindowRecord],y
    and #FRAME_HIGHLIGHTED + FRAME_CONTROLS_INDEPENDENT
    beq Inactive
    ldy #CONTROL_HIGHLIGHT
    lda [ControlPointer],y
    and #$00FF
    cmp #PART_INACTIVE
    bne CheckPart

    ;; The control isn't active, or its window isn't.
    Inactive:
    ldy #GLOBALS_INACTIVE
    lda #$FFFF
    sta [GlobalPointer],y
    sta Argument + 2
    stz Argument
    bra SetPen

    ;; Is a part of it highlighted?
    CheckPart:
    tax
    beq SetPen
    sta Argument
    ldy #GLOBALS_HIGHLIGHT
    lda #2
    sta [GlobalPointer],y

    ;; Loads the control's rectangle.
    SetPen:
    jsr LoadBox
    ldx #TOOL_PEN_NORMAL
    jsl ToolDispatcher
    bra SetPenWidth
.endproc

;; Has the pen be 1 line high, and as wide as the screen needs.
.proc SetPenWidth
    jsr PushPenWidth
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    rts
.endproc

;; Draws a line to the place in Y and X. Nothing calls this.
.proc DrawLineTo
    phx
    phy
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    rts
.endproc

;; Moves the sides of the rectangle in by the number in A. Nothing calls this.
;; In: A = the lines and columns
.proc ShrinkBox
    pha
    clc
    adc BoxTop
    sta BoxTop
    lda 1,s
    clc
    adc BoxLeft
    sta BoxLeft
    lda BoxBottom
    sec
    sbc 1,s
    sta BoxBottom
    lda BoxRight
    sec
    sbc 1,s
    sta BoxRight
    pla
    rts
.endproc
