; retrocore: style=strict
;; The definition procedure of LineEdit controls, which <NewControl2> makes.

;; Handles a message of the Control Manager to a LineEdit control. The caller pushes a long result, the message, its
;; parameter and the control's handle, and the procedure takes the last three away.
;; Out: A = what the message's routine left, carry = set if that isn't 0. It is no error.
.proc EditDefinition
    ;; The pointer to the control's record.
    ControlPointer = $00

    ;; The top of the control's rectangle.
    Top = $04

    ;; Its left side.
    Left = $06

    ;; Its bottom.
    Bottom = $08

    ;; Its right side.
    Right = $0A

    ;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above the base line.
    Ascent = $0C

    ;; The lines below it.
    Descent = $0E

    ;; The greatest width of a character.
    Widest = $10

    ;; The leading.
    Leading = $12

    ;; The edit record's handle, then the pointer to it.
    Edit = $0C

    ;; The reference to the text of a new control, then its handle, then the pointer to it.
    Text = $04

    ;; The height of a line of text.
    TextHeight = $14

    ;; The rectangle for the text.
    Inside = $16

    ;; The control's handle.
    ControlHandle = $21

    ;; The message's parameter.
    Parameter = $25

    ;; The message.
    Message = $29

    ;; The result.
    Result = $2B

    tsc
    sec
    sbc #30
    tcs
    phd
    inc a
    tcd
    stz Result
    stz Result + 2
    lda Message
    cmp #MESSAGE_RECORD_SIZE
    beq Dispatch
    jsr LoadControl
    ldy #CONTROL_RECTANGLE
    lda [ControlPointer],y
    sta Top
    iny
    iny
    lda [ControlPointer],y
    sta Left
    iny
    iny
    lda [ControlPointer],y
    sta Bottom
    iny
    iny
    lda [ControlPointer],y
    sta Right

    ;; Goes to the message's routine.
    Dispatch:
    lda Message
    cmp #MESSAGES_KNOWN
    bcs Exit
    asl a
    tax
    jsr (EditMessages,x)

    ;; Takes the work area and the parameters away.
    Exit:
    pld
    tay
    lda 32,s
    sta 42,s
    lda 31,s
    sta 41,s
    tsc
    clc
    adc #40
    tcs
    tya

    ; The carry tells an error by what the message's routine left in A.
    cmp #1
    rtl
.endproc

;; The routines of the messages, from 0 on.
EditMessages:
    .word DrawEdit
    .word IgnoreMessage
    .word TestEdit
    .word InitializeEdit
    .word DisposeEdit
    .word IgnoreMessage
    .word IgnoreMessage
    .word TrackEdit
    .word IgnoreMessage
    .word DrawEdit
    .word IgnoreMessage
    .word MoveEdit
    .word RecordSize
    .word HandleEvent
    .word ChangeTarget
    .word IgnoreMessage
    .word IgnoreMessage
    .word SelectAll
    .word IgnoreMessage
    .word InvalidateEdit

;; A message that the control doesn't handle.
.proc IgnoreMessage
    rts
.endproc

;; The message to draw the control: a frame, and the text in it.
.proc DrawEdit
    jsr ReadVisible
    beq Start
    rts

    ;; The control is visible.
    Start:
    pea 0
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    pea $FFFF
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    lda EditDefinition::Parameter + 2
    beq CheckTarget

    ;; It isn't the target: hides the caret.
    Deactivate:
    jsr DeactivateEdit
    bra DrawFrame

    ;; Is it the one that gets the keys?
    CheckTarget:
    ldy #CONTROL_MORE_FLAGS
    lda [EditDefinition::ControlPointer],y
    and #CONTROL_TARGET
    beq Deactivate
    jsr ActivateEdit

    ;; Draws a black frame with a white inside.
    DrawFrame:
    pea 0
    tdc
    clc
    adc #EditDefinition::Top
    pha
    pea 0
    pea $FFFF
    ldx #TOOL_SPECIAL_RECT
    jsl ToolDispatcher
    bcc DrawText
    tsc
    clc
    adc #8
    tcs
    pea 0
    tdc
    clc
    adc #EditDefinition::Top
    pha
    ldx #TOOL_ERASE_RECT
    jsl ToolDispatcher
    ldx #TOOL_PEN_NORMAL
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_MASTER_SCB
    jsl ToolDispatcher
    pla
    and #MASTER_SCB_640
    beq NarrowPen
    pea 2
    bra SetPen

    ;; The pen is 1 column wide on a screen of 320.
    NarrowPen:
    pea 1

    ;; Draws the frame as QuickDraw II can, without <TOOL_SPECIAL_RECT>.
    SetPen:
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    pea 0
    ldx #TOOL_SET_SOLID_PEN_PAT
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditDefinition::Top
    pha
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher

    ;; Draws the text.
    DrawText:
    jsr PushEdit
    ldx #TOOL_LE_UPDATE
    jsl ToolDispatcher
    rts
.endproc

;; The message to test for a click: the control has one part.
.proc TestEdit
    lda #CONTROLS_PART
    sta EditDefinition::Result
    rts
.endproc

;; The message for a control that Tab has made the target: selects all the text.
.proc SelectAll
    jsr ReadVisible
    beq Select
    rts

    ;; The control is visible.
    Select:
    pea 0
    pea SELECT_TO_END
    jsr PushEdit
    ldx #TOOL_LE_SET_SELECT
    jsl ToolDispatcher
    rts
.endproc

;; The message to drag the control: has it be the target, and selects text while the button is down.
.proc TrackEdit
    lda EditDefinition::Parameter
    bne Start
    rts

    ;; There is a part.
    Start:
    ldy #CONTROL_MORE_FLAGS
    lda [EditDefinition::ControlPointer],y
    and #CONTROL_TARGET
    bne MakeEvent
    pea 0
    pea 0
    pea 0
    pea LINE_EDIT_TOOL_SET
    ldx #TOOL_GET_WAP
    jsl ToolDispatcher
    plx
    pla

    ; Another control was the target: the last click was not in this one, and doesn't make a double click.
    lda #0
    sta l:LastClickTime,x
    sta l:LastClickTime + 2,x
    pei (EditDefinition::ControlHandle + 2)
    pei (EditDefinition::ControlHandle)
    ldx #TOOL_MAKE_THIS_CTL_TARGET
    jsl ToolDispatcher

    ;; Makes the record of an event for <LEClick> on the stack.
    MakeEvent:
    lda #0
    pha
    pha
    pha
    pha
    pha
    pha
    pha
    pha
    pha
    pha
    pha
    ldx #TOOL_READ_MOUSE
    jsl ToolDispatcher
    pla
    pla
    plx
    sta 11,s
    txa
    sta 13,s
    lda #EVENT_MOUSE_DOWN
    sta 1,s
    pha
    pha
    ldx #TOOL_TICK_COUNT
    jsl ToolDispatcher
    pla
    plx
    sta 7,s
    txa
    sta 9,s
    lda #MODIFIER_TRACK
    sta 15,s
    tsc
    inc a
    pea 0
    pha
    jsr PushEdit
    ldx #TOOL_LE_CLICK
    jsl ToolDispatcher
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    lda #$FFFF
    sta EditDefinition::Result
    lda #CONTROLS_PART
    sta EditDefinition::Result + 2
    rts
.endproc

;; The message for a new control: makes its edit record, with the template's text, and has it be the target if it is
;; visible.
.proc InitializeEdit
    ;; The pointer to the template, the message's parameter.
    Template = $25

    ldy #CONTROL_MORE_FLAGS
    lda #CONTROL_CAN_BE_TARGET | CONTROL_WANTS_EVENTS
    ora [EditDefinition::ControlPointer],y
    sta [EditDefinition::ControlPointer],y
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    ldy #CONTROL_OWNER + 2
    lda [EditDefinition::ControlPointer],y
    pha
    dey
    dey
    lda [EditDefinition::ControlPointer],y
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditDefinition::Top
    pha
    pea 2
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditDefinition::Ascent
    pha
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    lda EditDefinition::Ascent
    clc
    adc EditDefinition::Descent
    adc EditDefinition::Leading
    sta EditDefinition::TextHeight
    lda EditDefinition::Top
    sta EditDefinition::Inside
    lda EditDefinition::Left
    sta EditDefinition::Inside + 2
    lda EditDefinition::Bottom
    sta EditDefinition::Inside + 4
    lda EditDefinition::Right
    sta EditDefinition::Inside + 6
    lda EditDefinition::Bottom
    sec
    sbc EditDefinition::Top
    sbc EditDefinition::TextHeight
    lsr a
    tax
    pea 0
    tdc
    clc
    adc #EditDefinition::Inside
    pha
    pea 4
    phx
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pha
    pha
    pea 0
    tdc
    clc
    adc #EditDefinition::Inside
    pha
    pea 0
    tdc
    clc
    adc #EditDefinition::Top
    pha
    ldy #EDIT_TEMPLATE_LIMIT
    lda [Template],y
    pha
    ldx #TOOL_LE_NEW
    jsl ToolDispatcher
    jsr LoadControl
    ldy #EDIT_CONTROL_EDIT
    pla
    sta [EditDefinition::ControlPointer],y
    iny
    iny
    pla
    sta [EditDefinition::ControlPointer],y
    ldy #EDIT_TEMPLATE_TEXT
    lda [Template],y
    bne LoadText
    iny
    iny
    lda [Template],y
    bne LoadText
    brl Finish

    ;; There is a text. What is its reference?
    LoadText:
    ldy #EDIT_TEMPLATE_TEXT
    lda [Template],y
    sta EditDefinition::Text
    iny
    iny
    lda [Template],y
    sta EditDefinition::Text + 2
    ldy #CONTROL_MORE_FLAGS
    lda [EditDefinition::ControlPointer],y
    and #REFERENCE_KIND_MASK
    tax
    beq SetText
    cmp #1
    beq TakeHandle
    pha
    pha
    pea RESOURCE_PASCAL_STRING
    pei (EditDefinition::Text + 2)
    pei (EditDefinition::Text)
    ldx #TOOL_CM_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta EditDefinition::Text
    pla
    sta EditDefinition::Text + 2
    jsr LoadControl

    ;; A handle, also of a resource: the pointer to its block.
    TakeHandle:
    lda [EditDefinition::Text]
    tax
    ldy #2
    lda [EditDefinition::Text],y
    sta EditDefinition::Text + 2
    stx EditDefinition::Text

    ;; The text is a string that starts with its length. All of it is selected.
    SetText:
    lda EditDefinition::Text + 2
    ldx EditDefinition::Text
    inx
    bne PushPointer
    inc a

    ;; The pointer to the first character.
    PushPointer:
    pha
    phx
    lda [EditDefinition::Text]
    and #$FF
    pha
    jsr PushEdit
    ldx #TOOL_LE_SET_TEXT
    jsl ToolDispatcher
    jsr LoadControl
    pea 0
    pea SELECT_TO_END
    jsr PushEdit
    ldx #TOOL_LE_SET_SELECT
    jsl ToolDispatcher
    ldy #CONTROL_MORE_FLAGS
    lda [EditDefinition::ControlPointer],y
    and #REFERENCE_KIND_MASK
    cmp #2
    bne Finish
    pea RESOURCE_PASCAL_STRING
    ldy #EDIT_TEMPLATE_TEXT + 2
    lda [Template],y
    pha
    dey
    dey
    lda [Template],y
    pha
    ldx #TOOL_CM_RELEASE_RESOURCE
    jsl ToolDispatcher

    ;; Has a visible control be the target, without drawing.
    Finish:
    ldy #CONTROL_FLAGS
    lda [EditDefinition::ControlPointer],y
    and #$0080
    bne RestorePort
    ldx #TOOL_HIDE_PEN
    jsl ToolDispatcher
    pei (EditDefinition::ControlHandle + 2)
    pei (EditDefinition::ControlHandle)
    ldx #TOOL_MAKE_THIS_CTL_TARGET
    jsl ToolDispatcher
    ldx #TOOL_SHOW_PEN
    jsl ToolDispatcher

    ;; The program's port.
    RestorePort:
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    rts
.endproc

;; The message for a control that has another place: has the edit record's rectangles be in the control's.
.proc MoveEdit
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    ldy #CONTROL_OWNER + 2
    lda [EditDefinition::ControlPointer],y
    pha
    dey
    dey
    lda [EditDefinition::ControlPointer],y
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditDefinition::Top
    pha
    pea 2
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pea 0
    tdc
    clc
    adc #EditDefinition::Ascent
    pha
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    lda EditDefinition::Ascent
    clc
    adc EditDefinition::Descent
    adc EditDefinition::Leading
    sta EditDefinition::TextHeight
    lda EditDefinition::Top
    sta EditDefinition::Inside
    lda EditDefinition::Left
    sta EditDefinition::Inside + 2
    lda EditDefinition::Bottom
    sta EditDefinition::Inside + 4
    lda EditDefinition::Right
    sta EditDefinition::Inside + 6
    lda EditDefinition::Bottom
    sec
    sbc EditDefinition::Top
    sbc EditDefinition::TextHeight
    lsr a
    tax
    pea 0
    tdc
    clc
    adc #EditDefinition::Inside
    pha
    pea 4
    phx
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    ldy #EDIT_CONTROL_EDIT + 2
    lda [EditDefinition::ControlPointer],y
    sta EditDefinition::Edit + 2
    dey
    dey
    lda [EditDefinition::ControlPointer],y
    sta EditDefinition::Edit
    lda [EditDefinition::Edit]
    tax
    ldy #2
    lda [EditDefinition::Edit],y
    sta EditDefinition::Edit + 2
    stx EditDefinition::Edit
    ldy #8
    ldx #0

    ;; The rectangle for the text.
    CopyInside:
    lda EditDefinition::Inside,x
    sta [EditDefinition::Edit],y
    iny
    iny
    inx
    inx
    cpx #8
    bcc CopyInside
    ldy #16
    ldx #0

    ;; The rectangle for the view.
    CopyView:
    lda EditDefinition::Top,x
    sta [EditDefinition::Edit],y
    iny
    iny
    inx
    inx
    cpx #8
    bcc CopyView
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    rts
.endproc

;; The message for a control that goes away: frees its edit record.
.proc DisposeEdit
    jsr PushEdit
    ldx #TOOL_LE_DISPOSE
    jsl ToolDispatcher
    rts
.endproc

;; The message for a control that is the target now, or isn't any more: shows or hides its selection.
.proc ChangeTarget
    jsr ReadVisible
    beq Start
    rts

    ;; The control is visible.
    Start:
    ldy #CONTROL_MORE_FLAGS
    lda [EditDefinition::ControlPointer],y
    and #CONTROL_TARGET
    beq Deactivate
    jsr ActivateEdit
    bra Exit

    ;; It isn't the target.
    Deactivate:
    jsr DeactivateEdit

    ;; Returns.
    Exit:
    rts
.endproc

;; Shows the control's selection or caret.
.proc ActivateEdit
    jsr PushEdit
    ldx #TOOL_LE_ACTIVATE
    jsl ToolDispatcher
    rts
.endproc

;; Hides the control's selection or caret.
.proc DeactivateEdit
    jsr PushEdit
    ldx #TOOL_LE_DEACTIVATE
    jsl ToolDispatcher
    rts
.endproc

;; The message for an event: blinks the caret, and takes the keys but for Return, and for those with Apple that aren't
;; an arrow. Tab has the next control be the target.
.proc HandleEvent
    ;; The pointer to the event's record, the message's parameter.
    EventRecord = $25

    jsr ReadVisible
    beq Start
    rts

    ;; The control is visible. Is it active?
    Start:
    ldy #CONTROL_FLAGS
    lda [EditDefinition::ControlPointer],y
    and #$FF00
    cmp #$FF00
    beq NotHandled
    lda [EventRecord]
    bne CheckKind
    jsr PushEdit
    ldx #TOOL_LE_IDLE
    jsl ToolDispatcher
    lda #$FFFF
    brl StoreResult

    ;; An event: is it for a key?
    CheckKind:
    cmp #EVENT_KEY
    beq Key
    cmp #EVENT_KEY_AGAIN
    beq Key

    ;; The program gets the event.
    NotHandled:
    lda #0
    bra StoreResult

    ;; A key.
    Key:
    ldy #EVENT_MODIFIERS
    lda [EventRecord],y
    and #MODIFIER_APPLE
    beq TypeKey
    ldy #EVENT_MESSAGE
    lda [EventRecord],y
    cmp #KEY_LEFT
    beq TypeKey
    cmp #KEY_RIGHT
    bne NotHandled

    ;; LineEdit takes the key.
    TypeKey:
    ldy #EVENT_MESSAGE
    lda [EventRecord],y
    cmp #KEY_TAB
    beq NextControl
    cmp #KEY_RETURN
    beq NotHandled
    pha
    ldy #EVENT_MODIFIERS
    lda [EventRecord],y
    pha
    jsr PushEdit
    ldx #TOOL_LE_KEY
    jsl ToolDispatcher

    ;; The control has taken the event.
    Handled:
    lda #$FFFF

    ;; Stores the result. The high word stays 0.
    StoreResult:
    sta EditDefinition::Result
    rts

    ;; Tab: is there another control for the keys?
    NextControl:
    pha
    pha
    ldx #TOOL_MAKE_NEXT_CTL_TARGET
    jsl ToolDispatcher
    pla
    plx
    cmp EditDefinition::ControlHandle
    bne TellNext
    cpx EditDefinition::ControlHandle + 2
    beq Handled

    ;; Tells it that Tab has made it the target.
    TellNext:
    pha
    pha
    phx
    pha
    pea MESSAGE_HANDLE_TAB
    pea 0
    pea 0
    ldx #TOOL_CALL_CTL_DEF_PROC
    jsl ToolDispatcher
    pla
    pla
    bra Handled
.endproc

;; The message for the size of the control's record.
.proc RecordSize
    lda #CONTROL_RECORD_SIZE
    sta EditDefinition::Result
    rts
.endproc

;; The message for a change of the window's state: has the control be drawn at the next update.
.proc InvalidateEdit
    pea 0
    tdc
    clc
    adc #EditDefinition::Top
    pha
    ldx #TOOL_INVAL_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Reads whether the control is visible.
;; Out: zero = set for a visible control
.proc ReadVisible
    ldy #CONTROL_FLAGS
    lda [EditDefinition::ControlPointer],y
    and #CONTROL_INVISIBLE
    rts
.endproc

;; Pushes the handle of the control's edit record, under the return address.
.proc PushEdit
    plx
    ldy #EDIT_CONTROL_EDIT + 2
    lda [EditDefinition::ControlPointer],y
    pha
    dey
    dey
    lda [EditDefinition::ControlPointer],y
    pha
    phx
    rts
.endproc

;; Loads the pointer to the control's record, which may have moved.
.proc LoadControl
    lda [EditDefinition::ControlHandle]
    sta EditDefinition::ControlPointer
    ldy #2
    lda [EditDefinition::ControlHandle],y
    sta EditDefinition::ControlPointer + 2
    rts
.endproc

;; GetLEDefProc: puts the address of <EditDefinition> in the caller's result.
;; Out: A = 0, carry = clear
.proc GetLEDefProc
    lda #EditDefinition
    sta 7,s
    lda #FIRMWARE_BANK >> 16
    sta 9,s
    lda #0
    clc
    rtl
.endproc
