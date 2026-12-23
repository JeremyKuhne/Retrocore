; retrocore: style=strict
;; The definition procedures of buttons, check boxes and radio buttons.

;; Handles a message to a button.
;;
;; The routines of the messages get a number for the kind in X: $FFFF for a button, and the character of the empty
;; icon for the other two.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
.proc ButtonDefinition
    cmp #MESSAGES_KNOWN
    bcs IgnoreMessage
    asl a
    tax
    lda FIRMWARE_BANK + ButtonMessages,x
    pha
    ldx #$FFFF
    rts
.endproc

;; The routines of a button's messages, as places to return to.
ButtonMessages:
    .word DrawButton - 1
    .word IgnoreMessage - 1
    .word TestButton - 1
    .word InitializeButton - 1
    .word DisposeButton - 1
    .word DrawButton - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word DrawButton - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word ButtonRecordSize - 1
    .word PressByKey - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word InvalidateControl - 1

;; Gives 0 for a message that a control doesn't handle.
.proc IgnoreMessage
    lda #0
    tax
    rts
.endproc

;; The message for an event: a key of an extended button flashes it, and the control takes the event.
;; Out: A = $FFFF for an event that it takes and 0 for others, X = the same
.proc PressByKey
    ;; The pointer to the event record.
    EventPointer = $29

    ldy #CONTROL_HIGHLIGHT
    lda [ControlPointer],y
    and #$00FF
    cmp #PART_INACTIVE
    beq Refuse
    ldy #EVENT_KIND
    lda [EventPointer],y
    cmp #EVENT_KEY
    beq CheckKey
    cmp #EVENT_KEY_AGAIN
    bne Refuse

    ;; Are the modifiers those of the control, and is the character one of its two?
    CheckKey:
    ldy #EVENT_MODIFIERS
    lda [EventPointer],y
    and #$FF00
    ldy #BUTTON_RECORD_KEY_MASK
    and [ControlPointer],y
    dey
    dey
    cmp [ControlPointer],y
    bne Refuse
    dey
    dey
    lda [ControlPointer],y
    tax
    and #$00FF
    ldy #EVENT_MESSAGE
    cmp [EventPointer],y
    beq Press
    txa
    xba
    and #$00FF
    cmp [EventPointer],y
    bne Refuse

    ;; It is: highlights the control's part, and then no part.
    Press:
    ldy #CONTROL_PROCEDURE + 3
    lda [ControlPointer],y
    and #ROM_KINDS
    tax
    lda FIRMWARE_BANK + ButtonParts,x
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_HILITE_CONTROL
    jsl ToolDispatcher
    pea 0
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_HILITE_CONTROL
    jsl ToolDispatcher
    lda #$FFFF
    tax
    rts

    ;; The event isn't for this control.
    Refuse:
    lda #0
    tax
    rts
.endproc

;; The parts of a button, a check box and a radio button.
ButtonParts:
    .word PART_BUTTON, PART_CHECK_BOX, PART_RADIO

;; The message for a control that goes away: releases its title and its color table if they are resources.
.proc DisposeButton
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl Exit
    jsr LoadMoreFlags
    and #REFERENCE_KIND_MASK
    cmp #2
    bne CheckColors
    pea RESOURCE_PASCAL_STRING
    jsr LoadData
    phx
    pha
    jsr ReleaseResource

    ;; Is its color table one?
    CheckColors:
    jsr LoadMoreFlags
    and #COLORS_KIND_MASK
    cmp #COLORS_RESOURCE
    bne Exit
    pea RESOURCE_CONTROL_COLORS
    ldy #CONTROL_COLORS + 2
    lda [ControlPointer],y
    pha
    ldy #CONTROL_COLORS
    lda [ControlPointer],y
    pha
    jsr ReleaseResource

    ;; Has the control go away.
    Exit:
    lda #0
    tax
    rts
.endproc

;; The message for the size of the control's record. A control that isn't extended has no template.
.proc ButtonRecordSize
    lda Argument
    ora Argument + 2
    bne Extended
    lda #BUTTON_RECORD_SIZE
    ldx #0
    rts

    ;; It is extended.
    Extended:
    lda #CONTROL_RECORD_SIZE
    ldx #0
    rts
.endproc

;; The message for a new button, check box or radio button: takes what is in its template, finds the size of a
;; rectangle whose bottom is 0, and has the standard colors if there are none.
;; In: X = the number of the kind
.proc InitializeButton
    ;; The pointer to the template, for an extended control.
    Template = $29

    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bmi Extended
    brl CheckSize

    ;; It is extended.
    Extended:
    phx
    ldy #BUTTON_TEMPLATE_TITLE
    lda [Template],y
    tax
    iny
    iny
    lda [Template],y
    ldy #CONTROL_DATA + 2
    sta [ControlPointer],y
    dey
    dey
    txa
    sta [ControlPointer],y
    ldy #TEMPLATE_PROCEDURE + 3
    lda [Template],y
    and #ROM_KINDS
    bne HasBox
    lda [Template]
    cmp #COUNT_WITH_COLORS
    bcc TakeValue
    cmp #COUNT_WITH_COLORS + 1
    bcc TakeColors
    ldy #BUTTON_TEMPLATE_BUTTON_KEYS + 2

    ;; Copies the three words with the keys.
    TakeKeys:
    lda [Template],y
    tyx
    ldy #BUTTON_RECORD_KEY_MODIFIERS
    sta [ControlPointer],y
    txy
    iny
    iny
    lda [Template],y
    ldy #BUTTON_RECORD_KEY_MASK
    sta [ControlPointer],y
    txy
    dey
    dey
    lda [Template],y
    ldy #BUTTON_RECORD_KEYS
    sta [ControlPointer],y
    bra TakeColors

    ;; The template is that of a check box or a radio button.
    HasBox:
    lda [Template]
    cmp #COUNT_WITH_BOX_COLORS
    bcc TakeValue
    ldy #BUTTON_TEMPLATE_BOX_KEYS + 2
    bra TakeKeys

    ;; Takes the reference to the color table.
    TakeColors:
    jsr LoadTemplateColors
    ldy #CONTROL_COLORS
    sta [ControlPointer],y
    iny
    iny
    txa
    sta [ControlPointer],y

    ;; A check box or a radio button has a value.
    TakeValue:
    ldy #CONTROL_PROCEDURE + 3
    lda [ControlPointer],y
    and #ROM_KINDS
    beq HasTemplate
    ldy #BUTTON_TEMPLATE_COLORS_OR_VALUE
    lda [Template],y
    ldy #CONTROL_VALUE
    sta [ControlPointer],y

    ;; What the template has is in the record.
    HasTemplate:
    plx

    ;; Is the size to be found?
    CheckSize:
    ldy #CONTROL_RECTANGLE + 4
    lda [ControlPointer],y
    bne CheckColorTable
    phx
    jsr PushFontInfo
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    jsr LoadControl
    pha
    jsr PushTitle
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    jsr LoadControl
    pla
    ldy #CONTROL_RECTANGLE + 2
    clc
    adc [ControlPointer],y
    plx
    phx
    bmi SizeOfButton
    pha
    jsr MeasureIcon
    ldy #GLOBALS_FONT_ASCENT
    lda [GlobalPointer],y
    clc
    iny
    iny
    adc [GlobalPointer],y
    ldy #GLOBALS_ICON_HEIGHT
    cmp [GlobalPointer],y
    bcc HasHeight
    sta [GlobalPointer],y

    ;; The icon's height or the title's, whichever is more. The width is that of both with 4 columns between them.
    HasHeight:
    pla
    clc
    ldy #GLOBALS_ICON_WIDTH
    adc [GlobalPointer],y
    adc #4
    tax
    ldy #GLOBALS_ICON_HEIGHT
    lda [GlobalPointer],y
    bra StoreSize

    ;; A button has 15 columns on each side of its title, and 3 lines above and below it.
    SizeOfButton:
    adc #30
    tax
    ldy #GLOBALS_FONT_ASCENT
    lda [GlobalPointer],y
    clc
    iny
    iny
    adc [GlobalPointer],y
    clc
    adc #6

    ;; Stores the bottom and the right side.
    StoreSize:
    ldy #CONTROL_RECTANGLE
    clc
    adc [ControlPointer],y
    ldy #CONTROL_RECTANGLE + 4
    sta [ControlPointer],y
    iny
    iny
    txa
    sta [ControlPointer],y
    plx

    ;; Has it a color table?
    CheckColorTable:
    ldy #CONTROL_COLORS + 2
    lda [ControlPointer],y
    bne Exit
    dey
    dey
    lda [ControlPointer],y
    bne Exit
    iny
    lda #(FIRMWARE_BANK + ButtonColors) >> 8
    sta [ControlPointer],y
    dey
    lda #ButtonColors & $FFFF
    inx
    beq StoreColors
    lda #BoxColors & $FFFF

    ;; Stores the low word of the pointer, over the middle byte.
    StoreColors:
    sta [ControlPointer],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Out: A = the part of a button
.proc TestButton
    lda #PART_BUTTON
    rts
.endproc

;; The message to draw a button: a rectangle with round or square corners, with a bold outline or a shadow, and its
;; title.
.proc DrawButton
    ;; The width of the title.
    TitleWidth = $01

    ;; Not 0 for a bold outline or a shadow.
    IsBold = $2D

    ;; Not 0 for square corners.
    IsSquare = $2F

    ;; The call that draws the frame.
    FrameTool = $31

    ;; The call that fills the inside.
    FillTool = $33

    jsr LoadColors
    jsr ReturnIfInvisible
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    tax
    and #BUTTON_BOLD
    sta IsBold
    txa
    ldx #TOOL_FRAME_RECT
    ldy #TOOL_FILL_RECT
    and #BUTTON_SQUARE
    sta IsSquare
    bne SetTools
    ldx #TOOL_FRAME_R_RECT
    ldy #TOOL_FILL_R_RECT

    ;; Which calls draw it?
    SetTools:
    stx FrameTool
    sty FillTool
    jsr PushPenWidth
    pla
    inc a
    pha
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    jsr PushBox
    lda IsSquare
    bne FillInside
    ldx #13
    ldy #GLOBALS_SCREEN_640
    lda [GlobalPointer],y
    beq PushCorners
    ldx #26

    ;; Pushes the size of the corners: 13 columns, or 26 on the wide screen, and 8 lines.
    PushCorners:
    phx
    pea 8

    ;; Fills the inside, with its color for a highlighted button or the other one.
    FillInside:
    ldy #GLOBALS_HIGHLIGHT
    lda [GlobalPointer],y
    inc a
    inc a
    tay
    jsr PushColorPattern
    ldx FillTool
    jsl ToolDispatcher
    ldy #0
    jsr PushColorPattern
    ldx #TOOL_SET_PEN_PAT
    jsl ToolDispatcher
    jsr PushBox
    lda IsSquare
    bne DrawFrame
    ldx #13
    ldy #GLOBALS_SCREEN_640
    lda [GlobalPointer],y
    beq PushFrameCorners
    ldx #26

    ;; The corners of the frame.
    PushFrameCorners:
    phx
    pea 8

    ;; Draws the frame.
    DrawFrame:
    ldx FrameTool
    jsl ToolDispatcher
    lda IsBold
    beq PlaceTitle

    ; A square button has a shadow, below it and to its right.
    lda IsSquare
    beq DrawBold
    ldy BoxRight
    phy
    lda BoxTop
    inc a
    inc a
    pha
    phy
    ldx BoxBottom
    phx
    phx
    jsr PushPenWidth
    pla
    plx
    asl a
    clc
    adc BoxLeft
    pha
    phx
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    jsr PushPenWidth
    pla
    asl a
    pha
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    bra PlaceTitle

    ;; Draws the bold outline, around the button.
    DrawBold:
    jsr WidenBox
    jsr PushBox
    ldx #18
    ldy #GLOBALS_SCREEN_640
    lda [GlobalPointer],y
    beq PushOuterCorners
    ldx #36

    ;; The corners of the outline.
    PushOuterCorners:
    phx
    pea 12
    ldx #TOOL_FRAME_R_RECT
    jsl ToolDispatcher
    jsr LoadBox

    ;; Finds where the title starts, for the middle of the button.
    PlaceTitle:
    ldx #TOOL_PEN_NORMAL
    jsl ToolDispatcher
    jsr LoadControl
    pha
    jsr PushTitle
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    lda BoxRight
    sec
    sbc BoxLeft
    sbc TitleWidth,s
    lsr a
    clc
    adc BoxLeft
    tax
    pla
    brl DrawTitle
.endproc

;; Makes the control's rectangle larger by a button's bold outline.
.proc WidenBox
    jsr PushBox
    jsr PushPenWidth
    pla
    inc a
    eor #$FFFF
    pha
    pea -2 & $FFFF
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    rts
.endproc

;; The message for a change of the window's state: has the window's update draw the control.
.proc InvalidateControl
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
    tax
    rts
.endproc

;; Handles a message to a check box.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
.proc CheckBoxDefinition
    cmp #MESSAGES_KNOWN
    bcc Known
    brl IgnoreMessage

    ;; It is one of the messages in the table.
    Known:
    asl a
    tax
    lda FIRMWARE_BANK + CheckBoxMessages,x
    pha
    ldx #ICON_CHECK_BOX
    rts
.endproc

;; The routines of a check box's messages, as places to return to.
CheckBoxMessages:
    .word DrawCheckBox - 1
    .word IgnoreMessage - 1
    .word TestCheckBox - 1
    .word InitializeButton - 1
    .word DisposeButton - 1
    .word DrawCheckBox - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word DrawCheckBox - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word ButtonRecordSize - 1
    .word PressByKey - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word InvalidateControl - 1

;; Out: A = the part of a check box
.proc TestCheckBox
    lda #PART_CHECK_BOX
    rts
.endproc

;; The message to draw a check box.
.proc DrawCheckBox
    ldx #ICON_CHECK_BOX
.endproc

;; Draws a check box or a radio button: the icon, and the title for a message to draw all of it.
;; In: X = the character of the empty icon
.proc DrawIconAndTitle
    jsr ReturnIfInvisible
    phx
    jsr LoadColors
    plx
    phx
    ldy #CONTROL_VALUE
    lda [ControlPointer],y
    beq DrawTheIcon
    inx
    inx

    ;; Two characters on is the icon for a value that isn't 0.
    DrawTheIcon:
    jsr DrawStateIcon
    plx
    lda Argument
    beq DrawAll
    rts

    ;; The title starts 4 columns after the icon.
    DrawAll:
    jsr MeasureIcon
    ldy #GLOBALS_ICON_WIDTH
    lda [GlobalPointer],y
    clc
    adc BoxLeft
    adc #4
    tax
.endproc

;; Draws the control's title, in the middle of the rectangle's height. An inactive control is dimmed.
;; In: X = the title's column
.proc DrawTitle
    ;; The width of the outline.
    PenWidth = $01

    phx
    jsr PushFontInfo
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    plx
    lda BoxBottom
    sec
    sbc BoxTop
    ldy #GLOBALS_FONT_ASCENT
    sbc [GlobalPointer],y
    bcc CheckInactive
    lsr a
    clc
    adc BoxTop
    clc
    adc [GlobalPointer],y
    tay
    jsr MovePenTo
    pha
    ldx #TOOL_GET_FONT_FLAGS
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_TEXT_MODE
    jsl ToolDispatcher
    lda #6
    jsr SetTextColors
    pea FONT_FLAGS_ICONS
    ldx #TOOL_SET_FONT_FLAGS
    jsl ToolDispatcher
    jsr LoadControl
    jsr PushTitle
    ldx #TOOL_DRAW_STRING
    jsl ToolDispatcher
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    ldx #TOOL_SET_FONT_FLAGS
    jsl ToolDispatcher

    ;; Is the control inactive?
    CheckInactive:
    ldy #GLOBALS_INACTIVE
    lda [GlobalPointer],y
    bpl Exit
    pea FIRMWARE_BANK >> 16
    pea DimMask & $FFFF
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher
    jsr PushBox
    jsr LoadControl
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    and #$FFFF - CONTROL_EXTENDED
    bne DimBox
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #BUTTON_SQUARE
    bne DimBox
    pea 12
    pea 12
    inc BoxTop
    dec BoxBottom
    jsr PushPenWidth
    lda BoxLeft
    clc
    adc PenWidth,s
    sta BoxLeft
    lda BoxRight
    sec
    sbc PenWidth,s
    sta BoxRight
    pla
    ldy #6
    jsr PushColorPattern
    ldx #TOOL_FILL_R_RECT
    jsl ToolDispatcher
    bra WholePen

    ;; Dims the rectangle. A button with round corners is dimmed inside its outline.
    DimBox:
    ldy #6
    jsr PushColorPattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher

    ;; Has the pen draw all pixels again.
    WholePen:
    pea FIRMWARE_BANK >> 16
    pea WholeMask & $FFFF
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Draws an icon, or the next character for a highlighted part.
;; In: X = the character
.proc DrawStateIcon
    ldy #GLOBALS_HIGHLIGHT
    lda [GlobalPointer],y
    beq Draw
    txa
    ora #1
    tax

    ;; The character is right.
    Draw:
    txa
.endproc

;; Draws an icon at the left side of the rectangle, in the middle of its height.
;; In: A = its character
.proc DrawIcon
    sta Work
    jsr MeasureWorkIcon
    lda BoxBottom
    sec
    sbc BoxTop
    ldy #GLOBALS_ICON_HEIGHT
    sbc [GlobalPointer],y
    bcc DrawWorkIcon::Exit
    lsr a
    clc
    adc BoxTop
    tay
    ldx BoxLeft
    jsr MovePenTo
    pha
    ldx #TOOL_GET_FONT_FLAGS
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_TEXT_MODE
    jsl ToolDispatcher
    lda #2
    jsr SetTextColors
    lda #DrawWorkIcon
    jsr UseIconFont
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    ldx #TOOL_SET_FONT_FLAGS
    jsl ToolDispatcher
    rts
.endproc

;; Draws the icon in <Work>, once <UseIconFont> has the font be the port's.
.proc DrawWorkIcon
    pei (Work)
    ldx #TOOL_DRAW_CHAR
    jsl ToolDispatcher

    ;; There is no room for the icon.
    Exit:
    rts
.endproc

;; Moves the pen.
;; In: X = the column, Y = the line
.proc MovePenTo
    phx
    phy
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    rts
.endproc

;; Handles a message to a radio button.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
.proc RadioDefinition
    cmp #MESSAGES_KNOWN
    bcc Known
    brl IgnoreMessage

    ;; It is one of the messages in the table.
    Known:
    asl a
    tax
    lda FIRMWARE_BANK + RadioMessages,x
    pha
    ldx #ICON_RADIO
    rts
.endproc

;; The routines of a radio button's messages, as places to return to.
RadioMessages:
    .word DrawRadio - 1
    .word IgnoreMessage - 1
    .word TestRadio - 1
    .word InitializeButton - 1
    .word DisposeButton - 1
    .word DrawRadio - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word NewRadioValue - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word ButtonRecordSize - 1
    .word PressByKey - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word IgnoreMessage - 1
    .word InvalidateControl - 1

;; Out: A = the part of a radio button
.proc TestRadio
    lda #PART_RADIO
    rts
.endproc

;; The message to draw a radio button.
.proc DrawRadio
    ldx #ICON_RADIO
    brl DrawIconAndTitle
.endproc

;; The message for a new value: draws the radio button. One that is on now has the other one of its family that is on
;; be off.
.proc NewRadioValue
    ;; The number of the family.
    Family = $2D

    ;; The handle of the button that is on now.
    NewHandle = $2F

    jsr DrawRadio
    jsr LoadControl
    ldy #CONTROL_VALUE
    lda [ControlPointer],y
    tax
    beq Exit
    lda ControlHandle
    sta NewHandle
    lda ControlHandle + 2
    sta NewHandle + 2
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #FAMILY_MASK
    sta Family
    ldy #WINDOW_RECORD_CONTROLS
    lda [WindowRecord],y
    sta ControlHandle
    iny
    lda [WindowRecord],y
    sta ControlHandle + 1
    jsr LoadControl

    ;; Finds the next button of the family that is on, and goes on after the new one.
    NextButton:
    jsr FindRadio
    beq Exit
    lda ControlHandle
    cmp NewHandle
    bne TurnOff
    lda ControlHandle + 1
    cmp NewHandle + 1
    bne TurnOff
    jsr LoadNextControl
    bne NextButton
    rts

    ;; Has this one be off, and draws it if it is visible.
    TurnOff:
    ldy #CONTROL_VALUE
    lda #0
    sta [ControlPointer],y
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #CONTROL_INVISIBLE
    bne Exit
    ldy #GLOBALS_HIGHLIGHT
    lda #0
    sta [GlobalPointer],y
    jsr LoadBox
    jsr DrawRadio

    ;; There is no other one.
    Exit:
    rts
.endproc

;; Finds a radio button of the family that is on, from this control on.
;; Out: zero = set when there is none
.proc FindRadio
    jsr LoadControl

    ;; Is it one?
    CheckControl:
    ldy #CONTROL_PROCEDURE
    lda [ControlPointer],y
    bne GoOn
    iny
    iny
    lda [ControlPointer],y
    and #$FFFF - CONTROL_EXTENDED
    cmp #4 * $100
    bne GoOn
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #FAMILY_MASK
    cmp NewRadioValue::Family
    bne GoOn
    ldy #CONTROL_VALUE
    lda [ControlPointer],y
    bne Exit

    ;; It isn't: goes on with the next control.
    GoOn:
    jsr LoadNextControl
    bne CheckControl

    ;; Returns.
    Exit:
    rts
.endproc
