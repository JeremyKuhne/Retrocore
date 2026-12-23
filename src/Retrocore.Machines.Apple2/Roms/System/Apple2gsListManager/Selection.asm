; retrocore: style=strict
;; How the user selects members with the mouse, and the scrolling when the mouse goes above or below the list.

;; The message to drag a control: selects members while the button is down.
;;
;; A click selects one member. With Shift it selects a range, whose other end is the first selected member, or the
;; last one for a click at the first or before it. With Apple it changes one member after another, and the others stay
;; as they are.
;; Out: A = 1, X = 1
.proc TrackList
    ldx #SelectOne - 1
    ldy #CONTROL_FLAGS
    lda [ListDefinition::ControlPointer],y
    and #LIST_SINGLE
    bne Start
    lda l:KeyModifiers
    and #$81
    beq Start
    ldx #SelectMore - 1
    and #$80
    bne Start
    ldx #SelectRange - 1

    ;; Prepares the drawing, and finds the member under the mouse.
    Start:
    stx ListDefinition::SelectRoutine
    jsr StartListDrawing
    jsr LoadRectangle
    jsr KeepClip
    jsr ReadEvent
    jsr FindMember
    bne Began
    brl FinishDrawing

    ;; There is a member. A range needs its other end.
    Began:
    sta ListDefinition::Clicked
    lda ListDefinition::SelectRoutine
    cmp #SelectRange - 1
    bne CallSelect
    lda #$FFFF
    jsr FindEnd
    sta ListDefinition::RangeEnd
    lda #1
    jsr FindEnd
    sta ListDefinition::RangeStart
    cmp ListDefinition::Clicked
    beq UseLast
    ldx ListDefinition::Clicked
    stx ListDefinition::RangeEnd
    bra StoreAnchor

    ;; The click is the first of the range: the last selected member is the other end.
    UseLast:
    lda ListDefinition::RangeEnd

    ;; The end that stays.
    StoreAnchor:
    sta ListDefinition::Anchor
    bra CallSelect

    ;; Waits for the button's release, or another member under the mouse.
    Track:
    lda ListDefinition::EventKind
    cmp #EVENT_MOUSE_UP
    beq FinishDrawing
    jsr ReadEvent
    jsr LoadRectangle
    jsr ShrinkRectangle
    jsr FindMember
    tax
    beq Track
    cmp ListDefinition::Clicked
    beq Track
    sta ListDefinition::Clicked

    ;; Goes to the routine for the way of selecting.
    CallSelect:
    pei (ListDefinition::SelectRoutine)
    rts

    ;; Selects the member under the mouse alone.
    SelectOne:
    lda ListDefinition::Clicked
    sta ListDefinition::RangeStart
    sta ListDefinition::RangeEnd
    bra Change

    ;; Changes the member under the mouse, and leaves the others.
    SelectMore:
    stz ListDefinition::RangeStart
    dec ListDefinition::RangeStart
    bra Change

    ;; Selects from the anchor to the member under the mouse, whichever is first.
    SelectRange:
    lda ListDefinition::Clicked
    ldx ListDefinition::Anchor
    cmp ListDefinition::Anchor
    bcc StoreRange
    txy
    tax
    tya

    ;; The range.
    StoreRange:
    sta ListDefinition::RangeStart
    stx ListDefinition::RangeEnd

    ;; Changes the members, and goes on.
    Change:
    jsr ChangeSelection
    bra Track
.endproc

;; Puts the port's clip region, text mode and font flags back, and has it draw black text on white.
;; Out: A = 1, X = 1
.proc FinishDrawing
    jsr UseSavedClip
    pei (ListDefinition::SavedClip + 2)
    pei (ListDefinition::SavedClip)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    ldy #0
    lda #15
    jsr SetColors
    lda ListDefinition::TextMode
    jsr SetTextMode
    pei (ListDefinition::FontFlags)
    ldx #TOOL_SET_FONT_FLAGS
    jsl ToolDispatcher
    lda #1
    tax
    rts
.endproc

;; Takes the next event, and stores its kind and the mouse's place in the window.
;;
;; The event's record is on the stack.
.proc ReadEvent
    tsc
    sec
    sbc #16
    tcs
    pha
    pea SELECTION_EVENTS
    pea 0
    inc a
    pha
    ldx #TOOL_GET_NEXT_EVENT
    jsl ToolDispatcher
    pla
    pla
    sta ListDefinition::EventKind
    pla
    pla
    pla
    pla
    pla
    sta ListDefinition::Parameter
    pla
    sta ListDefinition::Parameter + 2
    pla
    jsr PushMouse
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    rts
.endproc

;; Looks for the first member from one end of the list that is selected, or is the one under the mouse.
;; In: A = 1 to start with the first member, or $FFFF with the last
;; Out: A = the member's number, carry = set when there is none
.proc FindEnd
    ;; What to add for the next member, in <ListDefinition::Anchor>.
    Step = $3F

    ;; The member's number, in <ListDefinition::RangeStart>.
    Number = $3B

    sta Step
    lda #0
    ldx Step
    bpl StoreNumber
    lda ListDefinition::Count
    inc a

    ;; One before the first member to look at.
    StoreNumber:
    sta Number

    ;; The next member.
    Next:
    lda Number
    clc
    adc Step
    sta Number
    beq None
    cmp ListDefinition::Count
    bcc Check
    bne None

    ;; Is it the one, or selected?
    Check:
    cmp ListDefinition::Clicked
    beq Found
    jsr LocateMember
    ldy #MEMBER_FLAGS
    lda [ListDefinition::MemberPointer],y
    and #MEMBER_SELECTED
    beq Next

    ;; This is the member.
    Found:
    lda Number
    clc
    rts

    ;; There are no more.
    None:
    sec
    rts
.endproc

;; Has the members be selected as <ListDefinition::RangeStart> and <ListDefinition::RangeEnd> say, and draws those
;; that change.
.proc ChangeSelection
    inc ListDefinition::RangeEnd
    lda #ChangeMember
    brl ForEachMember
.endproc

;; Selects a member or not, and draws it if it changes.
;; In: A = the member's number
;; Out: carry = clear, to go on with the next member
.proc ChangeMember
    tax
    ldy #MEMBER_FLAGS
    lda [ListDefinition::MemberPointer],y
    pha
    cpx ListDefinition::Clicked
    bne CheckRange
    ldy ListDefinition::RangeStart
    bmi Toggle
    tax
    bit #MEMBER_SELECTED
    bne Exit

    ;; Changes the member.
    Toggle:
    eor #MEMBER_SELECTED
    bra Store

    ;; Another member. Is it in the range?
    CheckRange:
    ldy ListDefinition::RangeStart
    bmi Exit
    cpx ListDefinition::RangeStart
    bcc ClearNow
    cpx ListDefinition::RangeEnd
    bcc Select

    ;; It isn't: has it be not selected.
    ClearNow:
    eor #MEMBER_SELECTED
    bit #MEMBER_SELECTED
    bne Exit
    bra Store

    ;; It is: selects it.
    Select:
    eor #MEMBER_SELECTED
    bit #MEMBER_SELECTED
    beq Exit

    ;; Stores the flags. A list can refuse to select inactive members.
    Store:
    sep #%00100000
    .a8
    tax
    ldy #CONTROL_FLAGS
    lda [ListDefinition::ControlPointer],y
    bit #LIST_KEEPS_INACTIVE
    beq StoreFlags
    txa
    bit #MEMBER_INACTIVE
    beq StoreFlags
    and #$FF - MEMBER_SELECTED
    tax

    ;; The flags are ready.
    StoreFlags:
    ldy #MEMBER_FLAGS
    txa
    sta [ListDefinition::MemberPointer],y
    rep #%00100000
    .a16
    pha
    jsr LoadRectangle
    jsr ShrinkRectangle
    lda ListDefinition::MemberPointer
    sta ListDefinition::Parameter
    lda ListDefinition::MemberPointer + 2
    sta ListDefinition::Parameter + 2
    pla
    cmp 1,s
    beq Exit
    jsr DrawMembers

    ;; Goes on with the next member.
    Exit:
    pla
    clc
    rts
.endproc

;; Finds the member under the mouse, and scrolls the list by one member if the mouse is above or below it.
;; Out: A = the member's number or 0, zero = set for 0
.proc FindMember
    ;; The number after the last member's.
    NumberLimit = $50

    pha
    jsr PushMouse
    jsr PushRectangle
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    pla
    bne Inside
    lda ListDefinition::Parameter
    bmi Above
    cmp ListDefinition::Top
    bcc Above
    cmp ListDefinition::Bottom
    bcs Below

    ;; There is no member. The messages that a list doesn't handle come here too.
    None:
    lda #0
    rts

    ;; The mouse is above the list, whose first member shows.
    FirstMember:
    lda #1
    rts

    ;; The mouse is below the list, whose last member shows.
    LastMember:
    lda ListDefinition::Count

    ;; Returns the number.
    Exit:
    rts

    ;; Goes to the member before the first that shows.
    Above:
    lda ListDefinition::First
    beq Exit
    dec a
    beq FirstMember
    pha
    bra Scroll

    ;; Goes to the member after the last that shows.
    Below:
    lda ListDefinition::First
    clc
    adc ListDefinition::View
    cmp ListDefinition::Count
    beq ScrollUp
    bcs LastMember

    ;; Has the second member that shows be the first.
    ScrollUp:
    pha
    lda ListDefinition::First
    inc a

    ;; Scrolls, and loads the list's rectangle again.
    Scroll:
    sta ListDefinition::First
    jsr SetValues
    jsr LoadRectangle
    jsr ClipToList
    pla
    rts

    ;; Goes down the members that show.
    Inside:
    lda ListDefinition::Count
    inc a
    sta NumberLimit
    lda ListDefinition::First
    beq ReturnNumber
    tay
    dey
    ldx ListDefinition::Parameter

    ;; The next member, but not after the last.
    Next:
    iny
    cpy NumberLimit
    bcc CheckBottom
    lda ListDefinition::Count
    rts

    ;; Is the mouse above its bottom?
    CheckBottom:
    lda ListDefinition::Top
    clc
    adc ListDefinition::MemberHeight
    sta ListDefinition::Top
    cpx ListDefinition::Top
    bcs Next
    tya

    ;; Returns the number.
    ReturnNumber:
    tay
    rts
.endproc

;; Puts the port's clip region back.
.proc UseSavedClip
    ldx ListDefinition::SavedClip + 2
    lda ListDefinition::SavedClip
.endproc

;; Sets the port's clip region.
;; In: A = the low word of the region's handle, X = its high word
.proc SetClipRegion
    phx
    pha
    ldx #TOOL_SET_CLIP
    jsl ToolDispatcher
    rts
.endproc
