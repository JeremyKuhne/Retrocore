; retrocore: style=strict
;; The definition procedures of size boxes and scroll bars.

;; Handles a message to a size box.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
.proc SizeBoxDefinition
    cmp #MESSAGES_KNOWN
    bcc Known
    brl IgnoreMessage

    ;; It is one of the messages in the table.
    Known:
    asl a
    tax
    jmp (SizeBoxMessages,x)
.endproc

;; The routines of a size box's messages.
SizeBoxMessages:
    .word DrawSizeBox
    .word IgnoreMessage
    .word TestSizeBox
    .word InitializeSizeBox
    .word IgnoreMessage
    .word DrawSizeBox
    .word IgnoreMessage
    .word DragSizeBox
    .word IgnoreMessage
    .word DrawSizeBox
    .word IgnoreMessage
    .word IgnoreMessage
    .word ButtonRecordSize
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word InvalidateControl

;; The message to draw a size box: a frame, and the icon unless the control is inactive.
.proc DrawSizeBox
    jsr ReturnIfInvisible
    jsr LoadColors
    ldy #GLOBALS_HIGHLIGHT
    lda [GlobalPointer],y
    clc
    adc #2
    tay
    lda [ColorPointer],y
    and #$00F0
    tay
    lda [ColorPointer]
    and #$00F0
    jsr DrawColoredBox
    ldy #GLOBALS_INACTIVE
    lda [GlobalPointer],y
    bmi Exit
    ldx #16
    jsr MeasureIcon
    jsr CenterIcon
    bcc Exit
    lda #$0010
    brl DrawIcon

    ;; Returns.
    Exit:
    rts
.endproc

;; Out: A = the part of a size box, which can be dragged if it changes the window's size itself
.proc TestSizeBox
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #SIZE_BOX_WINDOW
    beq NotDragged
    lda #PART_DRAGGED
    rts

    ;; The program does that.
    NotDragged:
    lda #PART_SIZE_BOX
    rts
.endproc

;; The message to drag: has the user choose the window's size, and sets it. The program's origin of the port is kept.
.proc DragSizeBox
    lda Argument
    tax
    beq Exit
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
    lda #0
    pha
    pha
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher
    ldy #CONTROL_DATA
    lda [ControlPointer],y
    bne HasHeight
    lda #50

    ;; The least height is the control's, or 50.
    HasHeight:
    tax
    iny
    iny
    lda [ControlPointer],y
    bne HasWidth
    lda #130

    ;; The least width is the control's, or 130.
    HasWidth:
    pha
    pha
    pha
    phx
    pha
    pha
    pha
    ldx #TOOL_READ_MOUSE
    jsl ToolDispatcher
    pla
    jsr PushOwner
    ldx #TOOL_GROW_WINDOW
    jsl ToolDispatcher
    jsr PushOwner
    ldx #TOOL_SIZE_WINDOW
    jsl ToolDispatcher
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher
    pla
    pla
    lda Argument
    tax

    ;; Returns.
    Exit:
    rts
.endproc

;; Pushes the pointer to the control's window, under the return address.
.proc PushOwner
    plx
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    pha
    dey
    dey
    lda [ControlPointer],y
    pha
    phx
    rts
.endproc

;; The message for a new size box: takes the color table from its template, or has the standard colors.
.proc InitializeSizeBox
    ;; The pointer to the template, for an extended control.
    Template = $29

    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl CheckColors
    ldy #TEMPLATE_COUNT
    lda [Template],y
    cmp #SIZE_COUNT_WITH_COLORS
    bne CheckColors
    ldy #BAR_TEMPLATE_TOTAL
    lda [Template],y
    tax
    iny
    iny
    lda [Template],y
    ldy #CONTROL_COLORS + 2
    sta [ControlPointer],y
    dey
    dey
    txa
    sta [ControlPointer],y

    ;; Has it a color table?
    CheckColors:
    ldy #CONTROL_COLORS + 2
    lda [ControlPointer],y
    dey
    dey
    ora [ControlPointer],y
    bne Exit
    lda #SizeBoxColors & $FFFF
    sta [ControlPointer],y
    iny
    iny
    lda #FIRMWARE_BANK >> 16
    sta [ControlPointer],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Handles a message to a scroll bar.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
.proc ScrollBarDefinition
    cmp #MESSAGES_KNOWN
    bcc Known
    brl IgnoreMessage

    ;; It is one of the messages in the table.
    Known:
    asl a
    tax
    jmp (ScrollBarMessages,x)
.endproc

;; The routines of a scroll bar's messages.
ScrollBarMessages:
    .word DrawScrollBar
    .word IgnoreMessage
    .word TestScrollBar
    .word InitializeScrollBar
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word NewScrollBarValue
    .word NewScrollBarSizes
    .word MoveScrollBar
    .word ScrollBarRecordSize
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word IgnoreMessage
    .word InvalidateControl

;; The message for the size of the control's record. A control that isn't extended has no template.
.proc ScrollBarRecordSize
    lda Argument
    ora Argument + 2
    beq NotExtended
    lda #CONTROL_RECORD_SIZE
    bra End

    ;; It isn't extended.
    NotExtended:
    lda #SCROLL_RECORD_SIZE

    ;; Gives the size.
    End:
    ldx #0
    rts
.endproc

;; The message for a new scroll bar: takes what is in its template, and finds the rectangles of its parts.
;;
;; Where the bottom or the right side of the control's rectangle is 0, the scroll bar gets the height or the width of
;; its arrows.
.proc InitializeScrollBar
    ;; The pointer to the control's record.
    ControlPointer = $05

    ;; The pointer to the template, for an extended control.
    Template = $29

    ;; The part of the data that shows.
    NewView = $29

    ;; The size of the data.
    NewTotal = $2B

    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl HasSizes
    ldy #30
    lda [Template],y
    ldy #CONTROL_VALUE
    sta [ControlPointer],y
    ldy #0
    lda [Template],y
    cmp #SCROLL_COUNT_WITHOUT_COLORS
    beq TakeSizes
    ldy #32
    lda [Template],y
    tax
    iny
    iny
    lda [Template],y
    ldy #CONTROL_COLORS + 2
    sta [ControlPointer],y
    dey
    dey
    txa
    sta [ControlPointer],y

    ;; Takes the two sizes.
    TakeSizes:
    ldy #26
    lda [Template],y
    tax
    ldy #28
    lda [Template],y
    sta NewView
    stx NewTotal

    ;; The scroll bar's value can't be over the difference of the sizes.
    HasSizes:
    lda NewTotal
    sec
    sbc NewView
    ldy #CONTROL_VALUE
    cmp [ControlPointer],y
    bcs StoreSizes
    lda [ControlPointer],y
    clc
    adc NewView
    sta NewTotal

    ;; The size of the data is enough for the value.
    StoreSizes:
    cmp NewView
    ldy #SCROLL_BAR_VIEW
    lda NewView
    sta [ControlPointer],y
    iny
    iny
    lda NewTotal
    sta [ControlPointer],y
    ldy #CONTROL_COLORS + 1
    lda [ControlPointer],y
    dey
    ora [ControlPointer],y
    bne HasColors
    lda #ScrollBarColors & $FFFF
    sta [ControlPointer],y
    iny
    iny
    lda #FIRMWARE_BANK >> 16
    sta [ControlPointer],y

    ;; The color table is there.
    HasColors:
    jsr LoadBox
    ldx #82
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #$0010
    beq MeasureArrows
    ldx #90

    ;; The box of an arrow is 3 lines higher and 8 columns wider than the arrow.
    MeasureArrows:
    txy
    lda [GlobalPointer],y
    clc
    adc #3
    ldy #GLOBALS_ICON_HEIGHT
    sta [GlobalPointer],y
    txy
    iny
    iny
    lda [GlobalPointer],y
    clc
    adc #8
    ldy #GLOBALS_ICON_WIDTH
    sta [GlobalPointer],y
    lda BoxBottom
    bne HasBottom
    lda BoxTop
    clc
    ldy #GLOBALS_ICON_HEIGHT
    adc [GlobalPointer],y
    sta BoxBottom
    ldy #CONTROL_RECTANGLE + 4
    sta [ControlPointer],y

    ;; The bottom is there.
    HasBottom:
    lda BoxRight
    bne HasRight
    lda BoxLeft
    clc
    ldy #GLOBALS_ICON_WIDTH
    adc [GlobalPointer],y
    sta BoxRight
    ldy #CONTROL_RECTANGLE + 6
    sta [ControlPointer],y

    ;; The right side is there. The part between the arrows is what the arrows leave.
    HasRight:
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    pha
    and #1
    beq CheckDown
    lda BoxTop
    clc
    ldy #GLOBALS_ICON_HEIGHT
    adc [GlobalPointer],y
    sta BoxTop

    ;; Is there a down arrow?
    CheckDown:
    lda 1,s
    and #2
    beq CheckLeft
    lda BoxBottom
    sec
    ldy #GLOBALS_ICON_HEIGHT
    sbc [GlobalPointer],y
    sta BoxBottom

    ;; Is there a left arrow?
    CheckLeft:
    lda 1,s
    and #4
    beq CheckRight
    lda BoxLeft
    clc
    ldy #GLOBALS_ICON_WIDTH
    adc [GlobalPointer],y
    sta BoxLeft

    ;; Is there a right arrow?
    CheckRight:
    pla
    and #8
    beq StoreBoxes
    lda BoxRight
    sec
    ldy #GLOBALS_ICON_WIDTH
    sbc [GlobalPointer],y
    sta BoxRight

    ;; The thumb's rectangle is that part without its outline at first.
    StoreBoxes:
    ldy #54
    jsr StoreBox
    jsr PushBox
    jsr PushPenWidth
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr LoadControl
    ldy #46
    jsr StoreBox
    brl PlaceThumb
.endproc

;; Stores the rectangle in <BoxTop> in the control's record.
;; In: Y = the place for its last word
.proc StoreBox
    ldx #6

    ;; The next word, from the end.
    CopyWord:
    lda BoxTop,x
    sta [ControlPointer],y
    dey
    dex
    bpl CopyWord
    rts
.endproc

;; Finds the part that the mouse is in. A scroll bar whose data all shows has none.
;; Out: A = the part or 0
.proc TestScrollBar
    ;; The pointer to the control's record.
    ControlPointer = $05

    ;; The mouse's line.
    Line = $29

    ;; The mouse's column.
    Column = $2B

    ldy #SCROLL_BAR_VIEW
    lda [ControlPointer],y
    iny
    iny
    cmp [ControlPointer],y
    bcc CheckPage
    lda #0
    rts

    ;; Is it between the arrows?
    CheckPage:
    ldy #48
    jsr TestPlace
    beq InArrow
    ldy #40
    jsr TestPlace
    ldx #PART_THUMB
    tay
    bne End
    ldx #PART_PAGE_UP
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #$0010
    bne Horizontal
    lda Line
    ldy #SCROLL_BAR_THUMB_TOP
    cmp [ControlPointer],y
    bcc End
    inx
    bra End

    ;; Is it left of the thumb, or right of it?
    Horizontal:
    lda Column
    ldy #SCROLL_BAR_THUMB_LEFT
    cmp [ControlPointer],y
    bcc End
    inx
    bra End

    ;; It is in an arrow: the one before the part between them, or the one after it.
    InArrow:
    ldx #PART_UP
    ldy #SCROLL_BAR_PAGE_TOP
    lda Line
    cmp [ControlPointer],y
    bcc End
    inx
    ldy #SCROLL_BAR_PAGE_BOTTOM
    cmp [ControlPointer],y
    bcs End
    dex
    ldy #SCROLL_BAR_PAGE_LEFT
    lda Column
    cmp [ControlPointer],y
    bcc End
    inx

    ;; Gives the part. The next one is for below the thumb, or the other arrow.
    End:
    txa
    rts
.endproc

;; Is the mouse in a rectangle of the control's record?
;; In: Y = the rectangle's place
;; Out: A = not 0 if it is
.proc TestPlace
    pha
    lda #Argument
    jsr PushPagePlace
    tya
    jsr PushRecordPlace
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    jsr LoadControl
    pla
    rts
.endproc

;; The message to draw a scroll bar, or the part in <Argument>.
.proc DrawScrollBar
    jsr ReturnIfInvisible
    jsr LoadColors
    lda Argument
    and #$7F
    asl a
    tax
    jmp (ScrollBarParts,x)
.endproc

;; The routines that draw the parts of a scroll bar: all of it, the thumb, and from the fifth on the arrows and the
;; parts beside the thumb. Between those are three that aren't used.
ScrollBarParts:
    .word DrawWholeScrollBar
    .word DrawThumb
    .word 0
    .word 0
    .word 0
    .word DrawFirstArrow
    .word DrawSecondArrow
    .word IgnoreMessage
    .word IgnoreMessage

;; Draws all of a scroll bar. An inactive one is only a rectangle.
.proc DrawWholeScrollBar
    ;; The flags with the arrows that the scroll bar has.
    Arrows = $01

    ldy #GLOBALS_INACTIVE
    lda [GlobalPointer],y
    bpl Active
    ldy #14
    lda [ColorPointer],y
    and #$00F0
    tay
    lda [ColorPointer]
    and #$00F0
    brl DrawColoredBox

    ;; Draws the part between the arrows, and the arrows that it has.
    Active:
    jsr DrawMiddle
    jsr LoadControl
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    pha
    and #1
    beq CheckDown
    jsr DrawUpArrow

    ;; Is there a down arrow?
    CheckDown:
    lda Arrows,s
    and #2
    beq CheckLeft
    jsr DrawDownArrow

    ;; Is there a left arrow?
    CheckLeft:
    lda Arrows,s
    and #4
    beq CheckRight
    jsr DrawLeftArrow

    ;; Is there a right arrow?
    CheckRight:
    pla
    and #8
    beq Exit
    brl DrawRightArrow

    ;; Returns.
    Exit:
    rts
.endproc

;; Draws the part between the arrows, with the thumb. Without a thumb it has the thumb's color, and the control counts
;; as inactive.
.proc DrawMiddle
    ;; The pointer to the control's record.
    ControlPointer = $05

    jsr LoadControl
    ldy #SCROLL_BAR_VIEW
    lda [ControlPointer],y
    iny
    iny
    cmp [ControlPointer],y
    bcc HasThumb
    ldy #GLOBALS_INACTIVE
    lda #$FFFF
    sta [GlobalPointer],y
    ldy #SCROLL_COLOR_THUMB
    brl DrawPage

    ;; The control has a thumb.
    HasThumb:
    ldy #SCROLL_COLOR_PAGE
    jsr DrawPage
    brl DrawThumb
.endproc

;; Draws the up arrow, or the left one of a horizontal scroll bar.
.proc DrawFirstArrow
    jsr LoadControl
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #$0010
    bne DrawLeftArrow
.endproc

;; Draws the up arrow.
.proc DrawUpArrow
    jsr DrawUpBox
    ldx #ICON_UP
    brl DrawArrow
.endproc

;; Draws the down arrow, or the right one of a horizontal scroll bar.
.proc DrawSecondArrow
    jsr LoadControl
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #$0010
    bne DrawRightArrow
.endproc

;; Draws the down arrow.
.proc DrawDownArrow
    jsr DrawDownBox
    ldx #ICON_DOWN
    brl DrawArrow
.endproc

;; Draws the left arrow.
.proc DrawLeftArrow
    jsr DrawLeftBox
    ldx #ICON_LEFT
    brl DrawArrow
.endproc

;; Draws the right arrow.
.proc DrawRightArrow
    jsr DrawRightBox
    ldx #ICON_RIGHT
    brl DrawArrow
.endproc

;; Draws the part between the arrows: a frame, and the inside.
;; In: Y = the place in the color table of the color for the inside
.proc DrawPage
    phy
    lda [ColorPointer]
    tay
    jsr MakePattern
    phx
    phy
    ldx #TOOL_SET_PEN_PAT
    jsl ToolDispatcher
    ldy #SCROLL_BAR_PAGE_RIGHT
    jsr LoadBoxFrom
    ply
    jsr PushBox
    phy
    jsr PushBox
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    jsr PushBox
    jsr PushPenWidth
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    ply
    lda [ColorPointer],y
    tay
    jsr MakePattern
    phx
    phy
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    brl LoadControl
.endproc

;; Draws the thumb.
.proc DrawThumb
    ldy #SCROLL_BAR_THUMB_RIGHT
    jsr LoadBoxFrom
    ldy #SCROLL_COLOR_THUMB
    lda [ColorPointer],y
    and #$00F0
    tay
    lda [ColorPointer]
    and #$00F0
    jsr DrawColoredBox
    brl LoadControl
.endproc

;; Draws the box around the up arrow.
.proc DrawUpBox
    ;; The pointer to the control's record.
    ControlPointer = $05

    jsr LoadBox
    jsr LoadControl
    ldy #SCROLL_BAR_PAGE_TOP
    lda [ControlPointer],y
    inc a
    sta BoxBottom
    bra DrawRightBox::Draw
.endproc

;; Draws the box around the down arrow.
.proc DrawDownBox
    ;; The pointer to the control's record.
    ControlPointer = $05

    jsr LoadBox
    jsr LoadControl
    ldy #SCROLL_BAR_PAGE_BOTTOM
    lda [ControlPointer],y
    dec a
    sta BoxTop
    bra DrawRightBox::Draw
.endproc

;; Draws the box around the left arrow.
.proc DrawLeftBox
    ;; The pointer to the control's record.
    ControlPointer = $05

    jsr LoadBox
    jsr LoadControl
    ldy #SCROLL_BAR_PAGE_LEFT
    lda [ControlPointer],y
    inc a
    sta BoxRight
    bra DrawRightBox::Draw
.endproc

;; Draws the box around the right arrow.
.proc DrawRightBox
    ;; The pointer to the control's record.
    ControlPointer = $05

    jsr LoadBox
    jsr LoadControl
    ldy #SCROLL_BAR_PAGE_RIGHT
    lda [ControlPointer],y
    dec a
    sta BoxLeft

    ;; Draws the box in <BoxTop>. Its inside has another color while the arrow is highlighted.
    Draw:
    lda #SCROLL_COLOR_ARROW
    clc
    ldy #GLOBALS_HIGHLIGHT
    adc [GlobalPointer],y
    tay
    lda [ColorPointer],y
    and #$00F0
    tay
    lda [ColorPointer]
    and #$00F0
    jsr DrawColoredBox
    brl LoadControl
.endproc

;; Draws an arrow in the middle of the box in <BoxTop>, if there is room for it.
;; In: X = its character
.proc DrawArrow
    phx
    lda FIRMWARE_BANK + ArrowPlaces - ICON_UP,x
    tay
    lda [GlobalPointer],y
    tyx
    ldy #GLOBALS_ICON_HEIGHT
    sta [GlobalPointer],y
    txy
    iny
    iny
    lda [GlobalPointer],y
    ldy #GLOBALS_ICON_WIDTH
    sta [GlobalPointer],y
    plx
    jsr CenterIcon
    bcc Exit
    jsr DrawStateIcon
    brl LoadControl

    ;; Returns.
    Exit:
    rts
.endproc

;; Moves the left side of the box in <BoxTop>, for the icon to be in its middle.
;; Out: carry = set if there is room for it
.proc CenterIcon
    lda BoxRight
    sec
    sbc BoxLeft
    sec
    ldy #GLOBALS_ICON_WIDTH
    sbc [GlobalPointer],y
    bcc Exit
    lsr a
    clc
    adc BoxLeft
    sta BoxLeft
    sec

    ;; Returns.
    Exit:
    rts
.endproc

;; The message for new parameters: stores the two sizes, and draws the scroll bar if one of them is another. It isn't
;; drawn if it had no thumb and still has none.
.proc NewScrollBarSizes
    ;; The pointer to the control's record.
    ControlPointer = $05

    ;; The part of the data that shows, or <SAME_VALUE>.
    NewView = $29

    ;; The size of the data, or <SAME_VALUE>.
    NewTotal = $2B

    jsr NeedsThumb
    php
    jsr LoadControl
    ldy #SCROLL_BAR_TOTAL
    lda NewTotal
    cmp #SAME_VALUE
    bne HasTotal
    lda [ControlPointer],y

    ;; The size of the data is there.
    HasTotal:
    sta NewTotal
    dey
    dey
    lda NewView
    cmp #SAME_VALUE
    bne HasView
    lda [ControlPointer],y

    ;; The other size is there.
    HasView:
    sta NewView
    lda NewTotal
    sec
    sbc NewView
    bcs HasRange
    lda #0

    ;; The value can't be over the difference of the two.
    HasRange:
    ldy #CONTROL_VALUE
    cmp [ControlPointer],y
    bcs CheckSame
    sta [ControlPointer],y
    bra StoreSizes

    ;; Are both sizes as they were?
    CheckSame:
    ldy #SCROLL_BAR_TOTAL
    lda NewTotal
    cmp [ControlPointer],y
    bne StoreSizes
    dey
    dey
    lda NewView
    cmp [ControlPointer],y
    bne StoreSizes
    plp
    rts

    ;; Stores them, and finds the thumb's place.
    StoreSizes:
    ldy #SCROLL_BAR_TOTAL
    lda NewTotal
    sta [ControlPointer],y
    dey
    dey
    lda NewView
    sta [ControlPointer],y
    jsr PlaceThumb
    jsr NeedsThumb
    bcc DrawAgain
    plp
    bcc HadThumb
    rts

    ;; It had a thumb until now.
    HadThumb:
    php

    ;; Draws the part between the arrows.
    DrawAgain:
    plp
    jsr LoadColors
    brl DrawMiddle
.endproc

;; The message for a new value: moves the thumb, and fills the part of its old place that it leaves.
.proc NewScrollBarValue
    ;; The pointer to the control's record.
    ControlPointer = $05

    ;; The value.
    NewValue = $29

    ;; 2 for a horizontal scroll bar and 0 for a vertical one: the place of the coordinate in a rectangle.
    Direction = $2D

    ;; The start of the thumb's old place.
    OldStart = $35

    ;; Its end.
    OldEnd = $39

    ldy #SCROLL_BAR_TOTAL
    lda [ControlPointer],y
    dey
    dey
    sec
    sbc [ControlPointer],y
    cmp NewValue
    bcs PlaceIt
    lda [ControlPointer],y
    clc
    adc NewValue
    iny
    iny
    sta [ControlPointer],y

    ;; The size of the data is enough for the value.
    PlaceIt:
    jsr PlaceThumb
    jsr NeedsThumb
    bcs Exit
    ldy #SCROLL_BAR_THUMB_RIGHT
    jsr LoadBoxFrom
    jsr LoadColors
    ldx Direction
    lda BoxTop,x
    cmp OldStart,x
    beq DrawIt
    bcc MovedBack
    cmp OldEnd,x
    bcs Erase
    sta OldEnd,x
    bra Erase

    ;; The thumb has moved up, or to the left.
    MovedBack:
    lda BoxBottom,x
    cmp OldStart,x
    bcc Erase
    sta OldStart,x

    ;; Fills what is left of the old place.
    Erase:
    lda #OldStart
    jsr PushPagePlace
    ldy #SCROLL_COLOR_PAGE
    lda [ColorPointer],y
    tay
    jsr MakePattern
    phx
    phy
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher

    ;; Draws the thumb.
    DrawIt:
    jsr LoadControl
    ldx #0
    ldy #CONTROL_HIGHLIGHT
    lda [ControlPointer],y
    and #$00FF
    cmp #PART_THUMB
    bne HasHighlight
    inx
    inx

    ;; The control counts as highlighted while the user drags the thumb, which is drawn the same.
    HasHighlight:
    ldy #GLOBALS_HIGHLIGHT
    txa
    sta [GlobalPointer],y
    ldy #GLOBALS_INACTIVE
    lda #0
    sta [GlobalPointer],y
    jsr DrawThumb

    ;; Returns.
    Exit:
    rts
.endproc

;; Finds the thumb's rectangle from the sizes and the value. The rectangle that it had is in
;; <NewScrollBarValue::OldStart> after that.
.proc PlaceThumb
    ;; The pointer to the control's record.
    ControlPointer = $05

    ;; 2 for a horizontal scroll bar and 0 for a vertical one: the place of the coordinate in a rectangle.
    Direction = $2D

    ;; The length of the part between the arrows, and then what the thumb leaves of it.
    Room = $2F

    ;; Its start.
    Start = $31

    ;; The thumb's length.
    ThumbLength = $33

    ;; The thumb's rectangle until now.
    OldThumb = $35

    jsr LoadControl
    ldx #0
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #$0010
    beq HasDirection
    inx
    inx

    ;; X has the place of the coordinate.
    HasDirection:
    stx Direction
    ldy #SCROLL_BAR_PAGE_RIGHT
    jsr LoadBoxFrom
    jsr PushBox
    jsr PushPenWidth
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr LoadControl
    ldx Direction
    lda BoxTop,x
    sta Start
    lda BoxBottom,x
    sec
    sbc BoxTop,x
    sta Room
    ldy #SCROLL_BAR_THUMB_RIGHT
    jsr LoadBoxFrom
    ldx #6

    ;; Keeps the old rectangle.
    CopyWord:
    lda BoxTop,x
    sta OldThumb,x
    dex
    dex
    bpl CopyWord
    ldy #SCROLL_BAR_VIEW
    lda [ControlPointer],y
    tax
    iny
    iny
    lda [ControlPointer],y
    ldy Room
    jsr ScaleValue
    txa
    ldx Direction
    beq Vertical
    ldy #GLOBALS_LEAST_THUMB_WIDTH
    cmp [GlobalPointer],y
    bcs HasLength
    lda [GlobalPointer],y

    ;; The thumb of a vertical scroll bar has 8 lines or more.
    Vertical:
    cmp #THUMB_LEAST
    bcs HasLength
    lda #THUMB_LEAST

    ;; The thumb's length is right.
    HasLength:
    sta ThumbLength
    lda Room
    sec
    sbc ThumbLength
    sta Room
    jsr LoadControl
    ldy #CONTROL_VALUE
    lda [ControlPointer],y
    tax
    ldy #SCROLL_BAR_TOTAL
    lda [ControlPointer],y
    dey
    dey
    sec
    sbc [ControlPointer],y
    ldy Room
    jsr ScaleValue
    phx
    jsr LoadControl
    lda #SCROLL_BAR_THUMB_TOP
    clc
    adc Direction
    tay
    pla
    clc
    adc Start
    sta [ControlPointer],y
    iny
    iny
    iny
    iny
    clc
    adc ThumbLength
    sta [ControlPointer],y
    rts
.endproc

;; The message for a control that has moved: moves the rectangles of the thumb and of the part between the arrows with
;; it.
.proc MoveScrollBar
    lda #SCROLL_BAR_THUMB_TOP
    jsr MoveBox
    lda #SCROLL_BAR_PAGE_TOP

    ;; Moves the rectangle at the place A in the record.
    MoveBox:
    jsr PushRecordPlace
    pei (Argument + 2)
    pei (Argument)
    ldx #TOOL_OFFSET_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Stores the limits for dragging the thumb of a scroll bar, for a definition procedure that doesn't do so itself.
;;
;; The mouse may leave a vertical scroll bar by 25 columns to the sides and by 50 lines above and below, and a
;; horizontal one by 80 columns and 16 lines. On a screen of 640 columns, it is twice as many columns.
.proc SetThumbLimits
    ;; The columns to make the rectangle smaller by: less than 0.
    Columns = $03

    ;; The pointer to the control's record.
    ControlPointer = $05

    jsr LoadColors
    ldy #SCROLL_COLOR_PAGE
    lda [ColorPointer],y
    tay
    jsr MakePattern
    tya
    ldy #GLOBALS_DRAG_PATTERN
    sta [GlobalPointer],y
    iny
    iny
    txa
    sta [GlobalPointer],y
    jsr LoadControl
    ldy #SCROLL_BAR_PAGE_RIGHT
    ldx #GLOBALS_SLOP + 6

    ;; The next word, from the end.
    CopySlop:
    lda [ControlPointer],y
    phy
    txy
    sta [GlobalPointer],y
    ply
    dex
    dex
    dey
    dey
    cpy #SCROLL_BAR_PAGE_TOP
    bcs CopySlop
    ldy #SCROLL_BAR_PAGE_RIGHT
    ldx #GLOBALS_LIMIT + 6

    ;; The next word, from the end.
    CopyLimit:
    lda [ControlPointer],y
    phy
    txy
    sta [GlobalPointer],y
    ply
    dex
    dex
    dey
    dey
    cpy #SCROLL_BAR_PAGE_TOP
    bcs CopyLimit
    jsr PushLimitBox
    jsr PushPenWidth
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr PushSlopBox
    jsr LoadControl
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    ldy #-50 & $FFFF
    ldx #-25 & $FFFF
    and #$0010
    beq HasMargins
    ldy #-16 & $FFFF
    ldx #-80 & $FFFF

    ;; X has the columns, and Y the lines.
    HasMargins:
    phx
    phy
    ldy #GLOBALS_SCREEN_640
    lda [GlobalPointer],y
    beq Widen
    lda Columns,s
    asl a
    sta Columns,s

    ;; Makes the rectangle larger.
    Widen:
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr LoadControl
    ldx #2
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #$0010
    beq HasAxis
    dex

    ;; A has the direction.
    HasAxis:
    txa
    ldy #GLOBALS_AXIS
    sta [GlobalPointer],y
    rts
.endproc

;; Has the value be the one for the place that the user has dragged the thumb to.
.proc ThumbDragged
    ;; The thumb's length, and then what the thumb leaves of the part between the arrows.
    ThumbRoom = $03

    ;; The pointer to the control's record.
    ControlPointer = $05

    ;; How far it was dragged: the lines.
    LineChange = $29

    ;; The columns.
    ColumnChange = $2B

    jsr LoadControl
    ldy #SCROLL_BAR_THUMB_RIGHT
    jsr LoadBoxFrom
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    ldy LineChange
    ldx ColumnChange
    and #$0010
    beq Vertical
    txy
    ldx #2
    bra HasChange

    ;; The lines count.
    Vertical:
    ldx #0

    ;; X has the place of the coordinate in a rectangle.
    HasChange:
    tya
    clc
    adc BoxTop,x
    tay
    lda BoxBottom,x
    sec
    sbc BoxTop,x
    pha
    phy
    phx
    ldy #SCROLL_BAR_PAGE_RIGHT
    jsr LoadBoxFrom
    jsr PushBox
    jsr PushPenWidth
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr LoadControl
    plx
    lda BoxBottom,x
    sec
    sbc BoxTop,x
    sec
    sbc ThumbRoom,s
    sta ThumbRoom,s
    pla
    sec
    sbc BoxTop,x
    tax
    ldy #SCROLL_BAR_TOTAL
    lda [ControlPointer],y
    dey
    dey
    sec
    sbc [ControlPointer],y
    tay
    pla
    jsr ScaleValue
    phx
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    rts
.endproc

;; Is the scroll bar one with a thumb? It isn't if all of the data shows, or if the control is invisible or inactive.
;; Out: carry = clear if it is
.proc NeedsThumb
    ;; The pointer to the control's record.
    ControlPointer = $05

    jsr LoadControl
    ldy #SCROLL_BAR_VIEW
    lda [ControlPointer],y
    iny
    iny
    cmp [ControlPointer],y
    bcs Exit
    sec
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #$0080
    bne Exit
    ldy #GLOBALS_INACTIVE
    lda [GlobalPointer],y
    bmi Exit
    clc

    ;; Returns.
    Exit:
    rts
.endproc

;; Returns to the caller's caller for an invisible control.
;; Out: A = 0 for an invisible control, X = 0 for one
.proc ReturnIfInvisible
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    bit #$0080
    beq Visible
    lda #0
    tax
    ply

    ;; The control is visible.
    Visible:
    rts
.endproc

;; Loads the pointer to the control's color table, from a pointer, a handle or a resource.
.proc LoadColors
    ldy #CONTROL_COLORS
    lda [ControlPointer],y
    sta ColorPointer
    iny
    iny
    lda [ControlPointer],y
    sta ColorPointer + 2
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl Exit
    jsr LoadMoreFlags
    and #12
    beq Exit
    cmp #4
    beq TakeHandle
    pha
    pha
    pea RESOURCE_CONTROL_COLORS
    pei (ColorPointer + 2)
    pei (ColorPointer)
    jsr LoadResourceHandle
    pla
    sta ColorPointer
    pla
    sta ColorPointer + 2
    jsr LoadControl

    ;; It is a handle.
    TakeHandle:
    ldy #2
    lda [ColorPointer],y
    tax
    lda [ColorPointer]
    sta ColorPointer
    stx ColorPointer + 2

    ;; Returns.
    Exit:
    rts
.endproc
