; retrocore: style=strict
;; How a list and its scroll bar show, and how the members are found.

;; The message to draw a control, and <MESSAGE_DRAW_MEMBER>, which has the pointer to a member as its parameter. The
;; number of a part to draw is not 0 either, and then no member is drawn.
.proc DrawList
    lda ListDefinition::Parameter
    sta ListDefinition::Parameter + 2

    ;; Draws the frame, and one member or all.
    DrawMember:
    ldy #CONTROL_FLAGS
    lda [ListDefinition::ControlPointer],y
    bit #$80
    beq Draw
    rts

    ;; The control is visible.
    Draw:
    jsr StartListDrawing
    pea 2
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    pei (ListDefinition::FrameColor)
    ldx #TOOL_SET_SOLID_PEN_PAT
    jsl ToolDispatcher
    jsr PushRectangle
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    jsr KeepClip
    lda ListDefinition::Parameter + 1
    bne DrawText
    lda ListDefinition::NormalBackground
    ldy ListDefinition::NormalText
    jsr SetColors
    jsr EraseRectangle

    ;; Draws the members.
    DrawText:
    jsr DrawMembers
    brl FinishDrawing
.endproc

;; The message ctlNotifyMultiPart: has the scroll bar be hidden, erased, shown or drawn with the list.
.proc NotifyParts
    ;; The scroll bar's handle.
    BarHandle = $21

    ;; The pointer to the scroll bar's record.
    Bar = $25

    ldy #LIST_CONTROL_SCROLL_BAR
    lda [ListDefinition::ControlPointer],y
    sta BarHandle
    iny
    iny
    lda [ListDefinition::ControlPointer],y
    sta BarHandle + 2
    ldy #2
    lda [BarHandle],y
    sta Bar + 2
    lda [BarHandle]
    sta Bar
    lda ListDefinition::Parameter
    cmp #4
    bcs Exit
    asl a
    tax
    jsr (NotifyRoutines,x)

    ;; Returns.
    Exit:
    rts
.endproc

;; The routines of <NotifyParts>, for the parameters 0 to 3.
NotifyRoutines:
    .word HideBar
    .word HideBar
    .word ShowBar
    .word DrawBar

;; Hides the scroll bar, or erases it for the parameter 1.
.proc HideBar
    lda NotifyParts::BarHandle + 2
    pha
    lda NotifyParts::BarHandle
    pha
    lda ListDefinition::Parameter
    beq Hide
    ldx #TOOL_ERASE_CONTROL
    jsl ToolDispatcher
    rts

    ;; Hides it.
    Hide:
    ldx #TOOL_HIDE_CONTROL
    jsl ToolDispatcher
    rts
.endproc

;; Shows the scroll bar.
.proc ShowBar
    lda NotifyParts::BarHandle + 2
    pha
    lda NotifyParts::BarHandle
    pha
    ldx #TOOL_SHOW_CONTROL
    jsl ToolDispatcher
    rts
.endproc

;; Draws the scroll bar, if it is visible.
.proc DrawBar
    ldy #CONTROL_FLAGS
    lda [NotifyParts::Bar],y
    and #$80
    bne Exit
    lda NotifyParts::BarHandle + 2
    pha
    lda NotifyParts::BarHandle
    pha
    ldx #TOOL_DRAW_ONE_CTL
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Sets the value of the list, and the scroll bar's to one less.
;; In: A = the number of the first member to show
.proc SetValues
    pha
    pei (ListDefinition::ControlHandle + 2)
    pei (ListDefinition::ControlHandle)
    dec a
    pha
    ldy #54
    jsr PushField
    jsr UseSavedClip
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
.endproc

;; Locks the control's record, and loads the pointers to it and, for a control that isn't new, to the members.
.proc PrepareMessage
    ldy #HANDLE_ATTRIBUTES
    lda [ListDefinition::ControlHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [ListDefinition::ControlHandle],y
    dey
    dey
    lda [ListDefinition::ControlHandle],y
    sta ListDefinition::ControlPointer + 2
    lda [ListDefinition::ControlHandle]
    sta ListDefinition::ControlPointer
    lda ListDefinition::Message
    cmp #MESSAGE_INITIALIZE
    beq Exit
    ldy #LIST_CONTROL_MEMBERS + 2
    lda [ListDefinition::ControlPointer],y
    sta ListDefinition::MembersPointer + 2
    dey
    dey
    lda [ListDefinition::ControlPointer],y
    sta ListDefinition::MembersPointer
    ldy #CONTROL_PROCEDURE + 2
    lda [ListDefinition::ControlPointer],y
    bpl Exit
    pha
    pha
    lda ListDefinition::MembersPointer + 2
    pha
    lda ListDefinition::MembersPointer
    pha
    ldy #CONTROL_MORE_FLAGS
    lda [ListDefinition::ControlPointer],y
    pha
    jsr LockMembers
    pla
    sta ListDefinition::MembersPointer
    pla
    sta ListDefinition::MembersPointer + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; The message <MESSAGE_NEXT_MEMBER>: finds the first selected member, or the first one after the member at the
;; parameter, and has it be not selected.
;; Out: A = the low word of the pointer to the member or 0, X = its high word
.proc FindSelected
    lda #ClearSelected
    jsr ForEachMember
    lda ListDefinition::MemberPointer
    ldx ListDefinition::MemberPointer + 2
    bcs Exit
    lda #0
    tax

    ;; Returns the pointer.
    Exit:
    rts
.endproc

;; Has a member be not selected, if it is and the member to start after has gone by.
;; Out: carry = set for the member that was selected, to stop
.proc ClearSelected
    lda ListDefinition::Parameter + 1
    bne CheckStart
    ldy #MEMBER_FLAGS
    lda [ListDefinition::MemberPointer],y
    and #MEMBER_SELECTED
    beq GoOn
    lda [ListDefinition::MemberPointer],y
    and #$FFFF - MEMBER_SELECTED
    sta [ListDefinition::MemberPointer],y
    sec
    rts

    ;; Is this the member to start after?
    CheckStart:
    cmp ListDefinition::MemberPointer + 1
    bne GoOn
    lda ListDefinition::Parameter
    cmp ListDefinition::MemberPointer
    bne GoOn
    stz ListDefinition::Parameter + 1

    ;; Goes on with the next member.
    GoOn:
    clc
    rts
.endproc

;; Calls a routine for each member, until it returns with the carry set. The routine gets the member's number in A,
;; and <ListDefinition::MemberPointer>.
;; In: A = the routine's address
;; Out: carry = set when the routine ended it
.proc ForEachMember
    dec a
    pha
    lda #0
    bra Next

    ;; Calls the routine.
    Call:
    pha
    jsr CallMemberRoutine
    pla
    bcs Exit
    cmp ListDefinition::Count
    beq Finished

    ;; The next member.
    Next:
    inc a
    pha
    jsr LocateMember
    pla
    cmp ListDefinition::Count
    beq Call
    bcc Call

    ;; There are no more.
    Finished:
    clc

    ;; Takes the routine's address away.
    Exit:
    ply
    rts
.endproc

;; Goes to the routine whose address less one is on the stack, under two other words.
;; In: A = the member's number
.proc CallMemberRoutine
    tax
    lda 5,s
    pha
    txa
    rts
.endproc

;; Has the rectangle at <ListDefinition::Top> be the inside of a frame, which is 2 pixels wide and 1 line high.
.proc ShrinkRectangle
    jsr PushRectangle
    pea 2
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Loads the pointers to a member and to its string.
;; In: A = the member's number
.proc LocateMember
    pha
    pha
    dec a
    pha
    ldy #LIST_CONTROL_MEMBER_SIZE
    lda [ListDefinition::ControlPointer],y
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    clc
    adc ListDefinition::MembersPointer
    sta ListDefinition::MemberPointer
    pla
    adc ListDefinition::MembersPointer + 2
    sta ListDefinition::MemberPointer + 2
.endproc

;; Loads the pointer to the string of the member at <ListDefinition::MemberPointer>, which can be a handle or a
;; resource in an extended control.
.proc LoadMemberText
    ldy #MEMBER_TEXT + 2
    lda [ListDefinition::MemberPointer],y
    sta ListDefinition::TextPointer + 2
    lda [ListDefinition::MemberPointer]
    sta ListDefinition::TextPointer
    ldy #CONTROL_PROCEDURE + 2
    lda [ListDefinition::ControlPointer],y
    bpl Exit
    ldy #MEMBER_FLAGS
    lda [ListDefinition::MemberPointer],y
    and #REFERENCE_KIND_MASK
    beq Exit
    dec a
    beq TakeHandle
    pha
    pha
    ldy #CONTROL_FLAGS
    lda [ListDefinition::ControlPointer],y
    and #LIST_C_STRINGS
    bne StringEnds
    lda #RESOURCE_PASCAL_STRING
    bra LoadString

    ;; The resource is a string that a zero ends.
    StringEnds:
    lda #RESOURCE_C_STRING

    ;; Loads the resource.
    LoadString:
    pha
    lda ListDefinition::TextPointer + 2
    pha
    lda ListDefinition::TextPointer
    pha
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta ListDefinition::TextPointer
    pla
    sta ListDefinition::TextPointer + 2

    ;; A bug of Apple's: this stores the handle's attributes as they were, where it should lock the string's block.
    TakeHandle:
    ldy #HANDLE_ATTRIBUTES
    lda [ListDefinition::TextPointer],y
    sta [ListDefinition::TextPointer],y
    ldy #2
    lda [ListDefinition::TextPointer],y
    tax
    lda [ListDefinition::TextPointer]
    sta ListDefinition::TextPointer
    stx ListDefinition::TextPointer + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Loads the control's rectangle at <ListDefinition::Top>.
.proc LoadRectangle
    ldy #CONTROL_RECTANGLE + 6
    ldx #6

    ;; The next word, from the right side to the top.
    CopyWord:
    lda [ListDefinition::ControlPointer],y
    sta ListDefinition::Top,x
    dey
    dey
    dex
    dex
    bpl CopyWord
    rts
.endproc

;; Pushes the pointer to <ListDefinition::Parameter>, the mouse's place, under the return address.
.proc PushMouse
    lda #ListDefinition::Parameter
    bra PushRectangle::PushPointer
.endproc

;; Pushes the pointer to the rectangle at <ListDefinition::Top>, under the return address.
.proc PushRectangle
    lda #ListDefinition::Top

    ;; Adds the direct page to the place in A.
    PushPointer:
    plx
    pea 0
    pha
    tdc
    clc
    adc 1,s
    sta 1,s
    phx
    rts
.endproc

;; Goes to a routine of the program, as a jsl to it.
;; In: A = the low two bytes of the routine's address, X = the high two bytes
.proc JumpToRoutine
    phx
    phb
    dec a
    sta 1,s
    rtl
.endproc
