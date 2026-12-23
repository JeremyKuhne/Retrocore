; retrocore: style=strict
;; How a list's control starts, and how it follows its scroll bar.

;; The message for a new control: takes the program's list record, or the template of an extended control, and makes
;; the scroll bar.
.proc InitializeList
    ;; The pointer to the template or the list record, the message's parameter.
    Source = $4E

    ldy #CONTROL_PROCEDURE + 2
    lda [ListDefinition::ControlPointer],y
    bmi Extended
    brl TakeRecord

    ;; A template with 15 parameters has a color table.
    Extended:
    ldy #LIST_TEMPLATE_PARAMETERS
    lda [Source],y
    cmp #15
    bne TakeCount
    ldy #LIST_TEMPLATE_COLORS
    lda [Source],y
    ldy #CONTROL_COLORS
    sta [ListDefinition::ControlPointer],y
    ldy #LIST_TEMPLATE_COLORS + 2
    lda [Source],y
    ldy #CONTROL_COLORS + 2
    sta [ListDefinition::ControlPointer],y

    ;; The number of members.
    TakeCount:
    ldy #LIST_TEMPLATE_COUNT
    lda [Source],y
    ldy #LIST_CONTROL_COUNT
    sta [ListDefinition::ControlPointer],y
    sta ListDefinition::Count
    ldy #LIST_TEMPLATE_VIEW
    lda [Source],y
    bne TakeView
    pha
    pha
    ldy #LIST_TEMPLATE_RECTANGLE + 4
    lda [Source],y
    ldy #LIST_TEMPLATE_RECTANGLE
    sec
    sbc [Source],y
    pha
    ldy #LIST_TEMPLATE_MEMBER_HEIGHT
    lda [Source],y
    pha
    ldx #TOOL_U_DIVIDE
    jsl ToolDispatcher
    pla
    ldy #LIST_CONTROL_VIEW
    sta [ListDefinition::ControlPointer],y
    sta ListDefinition::View
    pla
    sec
    sbc #2
    pha
    ldy #LIST_TEMPLATE_RECTANGLE + 4
    lda [Source],y
    sec
    sbc 1,s
    ldy #CONTROL_RECTANGLE + 4
    sta [ListDefinition::ControlPointer],y
    sta ListDefinition::Bottom
    pla
    bra TakeType

    ;; The template has the number that show at once.
    TakeView:
    ldy #LIST_CONTROL_VIEW
    sta [ListDefinition::ControlPointer],y
    sta ListDefinition::View

    ;; The flags and the first member to show.
    TakeType:
    ldy #LIST_TEMPLATE_TYPE
    lda [Source],y
    ldy #CONTROL_FLAGS
    and #$FF
    ora [ListDefinition::ControlPointer],y
    sta [ListDefinition::ControlPointer],y
    ldy #LIST_TEMPLATE_START
    lda [Source],y
    bne StoreValue
    inc a

    ;; It is 1 at least.
    StoreValue:
    ldy #CONTROL_VALUE
    sta [ListDefinition::ControlPointer],y
    lda ListDefinition::Count
    sec
    sbc ListDefinition::View
    bpl CheckValue
    lda #0

    ;; It is not after the last one that can be first.
    CheckValue:
    inc a
    cmp [ListDefinition::ControlPointer],y
    bcs PushTemplate
    sta [ListDefinition::ControlPointer],y

    ;; Pushes the template's fields from the reference to the members back to the routine.
    PushTemplate:
    ldy #LIST_TEMPLATE_MEMBERS + 2

    ;; The next word.
    PushWord:
    lda [Source],y
    pha
    dey
    dey
    cpy #LIST_TEMPLATE_DRAW
    bcs PushWord
    bra PullFields

    ;; A program's list record: pushes the same fields.
    TakeRecord:
    ldy #LIST_RECORD_MEMBERS + 2

    ;; The next word.
    PushRecordWord:
    lda [Source],y
    pha
    dey
    dey
    cpy #LIST_RECORD_DRAW
    bcs PushRecordWord

    ;; Stores them in the control's record.
    PullFields:
    ldy #LIST_CONTROL_DRAW

    ;; The next word.
    PullWord:
    pla
    sta [ListDefinition::ControlPointer],y
    iny
    iny
    cpy #LIST_CONTROL_SCROLL_BAR
    bne PullWord
    ldy #CONTROL_FLAGS
    lda [ListDefinition::ControlPointer],y
    and #LIST_SCROLL_BAR_INSIDE
    bne BarInside
    lda ListDefinition::Right
    dec a
    dec a
    sta ListDefinition::Left

    ; The right side 0 gives the scroll bar its own width.
    stz ListDefinition::Right
    bra MakeBar

    ;; The scroll bar takes its width from the list.
    BarInside:
    lda [ListDefinition::ControlPointer],y
    and #$FFFF - LIST_SCROLL_BAR_INSIDE
    sta [ListDefinition::ControlPointer],y
    pha
    pha
    ldx #TOOL_GROW_SIZE
    jsl ToolDispatcher
    ldy #CONTROL_RECTANGLE + 6
    lda [ListDefinition::ControlPointer],y
    sec
    sbc 3,s
    inc a
    inc a
    sta [ListDefinition::ControlPointer],y
    lda ListDefinition::Right
    sec
    sbc 3,s
    sta ListDefinition::Left
    stz ListDefinition::Right
    pla
    pla

    ;; Makes the scroll bar, whose <ScrollAction> scrolls the list.
    MakeBar:
    pea FIRMWARE_BANK >> 16
    pea ScrollAction
    pha
    pha
    ldy #6
    jsr PushField
    jsr PushRectangle
    lda #0
    pha
    pha
    ldy #CONTROL_FLAGS
    lda [ListDefinition::ControlPointer],y
    and #$80
    ora #SCROLL_BAR_VERTICAL
    pha
    ldy #CONTROL_VALUE
    lda [ListDefinition::ControlPointer],y
    beq PushValue
    dec a

    ;; The scroll bar's value starts at 0.
    PushValue:
    pha
    pei (ListDefinition::View)
    pei (ListDefinition::Count)
    pea SCROLL_BAR_PROCEDURE >> 16
    pea 0
    pei (ListDefinition::ControlHandle + 2)
    pei (ListDefinition::ControlHandle)
    lda #0
    pha
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    ldy #LIST_CONTROL_SCROLL_BAR
    lda 1,s
    sta [ListDefinition::ControlPointer],y
    iny
    iny
    lda 3,s
    sta [ListDefinition::ControlPointer],y
    ldx #TOOL_SET_CTL_ACTION
    jsl ToolDispatcher
    rts
.endproc

;; Pushes a long field of the control's record, under the return address.
;; In: Y = the place of its high word
.proc PushField
    plx
    lda [ListDefinition::ControlPointer],y
    pha
    dey
    dey
    lda [ListDefinition::ControlPointer],y
    pha
    phx
    rts
.endproc

;; The message for a new value: scrolls the list so that it starts with the member of that number, and draws the
;; members that come into view.
.proc SetListValue
    ;; The number of the first member to show, the message's parameter.
    NewValue = $4E

    ;; The number of the one that shows now.
    OldValue = $50

    jsr StartListDrawing
    jsr KeepClip
    ldy #LIST_CONTROL_COUNT
    lda [ListDefinition::ControlPointer],y
    dey
    dey
    sec
    sbc [ListDefinition::ControlPointer],y
    bcs CheckValue
    lda #1
    bra UseHighest

    ;; Is there a view's worth of members after it?
    CheckValue:
    cmp NewValue
    bcs Scroll
    inc a

    ;; The highest value that there can be.
    UseHighest:
    sta NewValue
    ldy #CONTROL_VALUE
    sta [ListDefinition::ControlPointer],y

    ;; Scrolls a control that is visible.
    Scroll:
    ldy #CONTROL_FLAGS - 1
    lda [ListDefinition::ControlPointer],y
    bmi Finish
    lda OldValue
    sec
    sbc NewValue
    pha
    bcs Multiply
    eor #$FFFF
    inc a

    ;; By how many lines?
    Multiply:
    pha
    pha
    pha
    pei (ListDefinition::MemberHeight)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    plx
    beq ApplySign
    lda #200

    ;; More than 65,535 lines are 200, which is the whole screen.
    ApplySign:
    ply
    bpl MoveNow
    eor #$FFFF
    inc a

    ;; Moves the members, and draws the others in the region that this uncovers.
    MoveNow:
    tax
    jsr ScrollList
    phx
    pha
    jsr SetClipRegion
    lda NewValue
    sta ListDefinition::First

    ; All members are to be drawn.
    stz ListDefinition::Parameter
    stz ListDefinition::Parameter + 2
    jsr DrawMembers
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher

    ;; Puts the port back, and has the scroll bar follow.
    Finish:
    jsr FinishDrawing
    ldy #CONTROL_VALUE
    lda [ListDefinition::ControlPointer],y
    dec a
    pha
    ldy #LIST_CONTROL_SCROLL_BAR + 2
    lda [ListDefinition::ControlPointer],y
    pha
    dey
    dey
    lda [ListDefinition::ControlPointer],y
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    rts
.endproc

;; Scrolls the list's rectangle.
;; In: X = the lines to scroll down, negative for up
;; Out: A = the low word of the handle of the region that was uncovered, X = its high word
.proc ScrollList
    phx
    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    jsr PushRectangle
    pea 0
    lda 11,s
    pha
    lda 11,s
    pha
    lda 11,s
    pha
    ldx #TOOL_SCROLL_RECT
    jsl ToolDispatcher
    pla
    plx
    ply
    rts
.endproc

;; The action procedure of a list's scroll bar: the Control Manager calls it while the button is down on a part. It
;; changes the scroll bar's value, and gives the list the value and one more.
.proc ScrollAction
    ;; The pointer to the scroll bar's record.
    Bar = $01

    ;; The scroll bar's handle.
    BarHandle = $0A

    ;; The part of the scroll bar.
    Part = $0E

    phd
    pha
    pha
    tsc
    tcd
    lda [BarHandle]
    sta Bar
    ldy #2
    lda [BarHandle],y
    sta Bar + 2
    ldy #18
    lda Part
    and #$7F
    beq ChangeValue::Exit
    asl a
    tax
    jmp (ScrollParts - 2,x)
.endproc

;; The routines of the parts, from 1 on: the thumb, whose number is 129, and the arrows and the page regions, 5 to 8.
ScrollParts:
    .word ChangeValue::SetList
    .word ChangeValue::Exit
    .word ChangeValue::Exit
    .word ChangeValue::Exit
    .word ChangeValue::LineUp
    .word ChangeValue::LineDown
    .word ChangeValue::PageUp
    .word ChangeValue::PageDown

;; The routines of <ScrollParts>, which end <ScrollAction>.
.proc ChangeValue
    ;; The up arrow: one less.
    LineUp:
    lda [ScrollAction::Bar],y
    sec
    sbc #1
    bra CheckLowest

    ;; The down arrow: one more.
    LineDown:
    lda #1
    bra Add

    ;; The region above the thumb: goes up by the members that show.
    PageUp:
    lda [ScrollAction::Bar],y
    ldy #CONTROL_DATA
    sec
    sbc [ScrollAction::Bar],y

    ;; The value is 0 at least.
    CheckLowest:
    bcs PushValue
    lda #0
    bra PushValue

    ;; The region below the thumb: goes down by the members that show.
    PageDown:
    ldy #CONTROL_DATA
    lda [ScrollAction::Bar],y
    ldy #CONTROL_VALUE

    ;; The value is the number of members that don't show at most.
    Add:
    clc
    adc [ScrollAction::Bar],y
    pha
    ldy #CONTROL_DATA + 2
    lda [ScrollAction::Bar],y
    dey
    dey
    sec
    sbc [ScrollAction::Bar],y
    cmp 1,s
    bcs SetBar
    plx

    ;; The value for the scroll bar.
    PushValue:
    pha

    ;; Sets the scroll bar's value.
    SetBar:
    pei (ScrollAction::BarHandle + 2)
    pei (ScrollAction::BarHandle)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Has the list start with the member of that value.
    SetList:
    lda [ScrollAction::BarHandle]
    sta ScrollAction::Bar
    ldy #2
    lda [ScrollAction::BarHandle],y
    sta ScrollAction::Bar + 2
    ldy #CONTROL_VALUE
    lda [ScrollAction::Bar],y
    inc a
    pha
    ldy #CONTROL_REFERENCE + 2
    lda [ScrollAction::Bar],y
    pha
    dey
    dey
    lda [ScrollAction::Bar],y
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Takes the parameters away.
    Exit:
    pla
    pla
    pld
    lda 0,s
    sta 6,s
    lda 2,s
    sta 8,s
    pla
    pla
    pla
    rtl
.endproc

;; The message <MESSAGE_NEW_LIST>: takes the number of members, the first to show and the members from a list record.
.proc TakeListRecord
    ;; The pointer to the list record, the message's parameter.
    ListPointer = $4E

    ;; The scroll bar's handle.
    BarHandle = $21

    ldy #LIST_RECORD_COUNT
    lda [ListPointer],y
    pha
    ldy #LIST_CONTROL_COUNT
    sta [ListDefinition::ControlPointer],y
    pea $FFFF
    ldy #LIST_CONTROL_SCROLL_BAR + 2
    lda [ListDefinition::ControlPointer],y
    sta BarHandle + 2
    pha
    dey
    dey
    lda [ListDefinition::ControlPointer],y
    sta BarHandle
    pha
    ldx #TOOL_SET_CTL_PARAMS
    jsl ToolDispatcher
    ldy #LIST_RECORD_START
    lda [ListPointer],y
    ldy #CONTROL_VALUE
    sta [ListDefinition::ControlPointer],y
    tax
    beq SetBar
    dec a

    ;; Has the scroll bar follow.
    SetBar:
    pha
    pei (BarHandle + 2)
    pei (BarHandle)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    ldy #LIST_RECORD_MEMBERS + 2
    lda [ListPointer],y
    tax
    dey
    dey
    lda [ListPointer],y
    ldy #LIST_CONTROL_MEMBERS
    sta [ListDefinition::ControlPointer],y
    iny
    iny
    txa
    sta [ListDefinition::ControlPointer],y
    rts
.endproc
