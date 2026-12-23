; retrocore: style=strict
;; The calls of the List Manager's version 3, which take the list's control and a member's number, and the ways to
;; call <ListDefinition>.

;; Finds a member by its number.
;;
;; The caller pushes a long result, the number and the control's handle, and the routine takes the last two away. The
;; result is 0 for the number 0. The members' block stays locked until a message to the definition procedure ends.
.proc MemberAddress
    ;; The handle, then the pointer to the control's record.
    ControlPointer = $05

    ;; The member's number, from 1.
    Number = $09

    ;; The pointer to the member.
    Result = $0B

    phd
    tsc
    tcd
    ldy #2
    lda [ControlPointer],y
    tax
    lda [ControlPointer]
    stx ControlPointer + 2
    sta ControlPointer
    ldy #LIST_CONTROL_MEMBER_SIZE
    lda [ControlPointer],y
    pha
    ldy #LIST_CONTROL_MEMBERS + 2
    lda [ControlPointer],y
    sta Result + 2
    dey
    dey
    lda [ControlPointer],y
    sta Result
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl Multiply
    pha
    pha
    lda Result + 2
    pha
    lda Result
    pha
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    pha
    jsr LockMembers
    pla
    sta Result
    pla
    sta Result + 2

    ;; The member's place is its number less one, times the size.
    Multiply:
    ply
    lda Number
    bne Add
    lda #0
    ldx #0
    bra Exit

    ;; The members before it.
    Add:
    dec a
    pha
    pha
    pha
    phy
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    ply
    clc
    adc Result
    tax

    ; The carry of the low word.
    lda #0
    adc Result + 2

    ;; Takes the parameters away.
    Exit:
    sta Result + 2
    stx Result
    pld
    plx
    pla
    pla
    pla
    phx
    rts
.endproc

;; Finds the number of a member.
;;
;; The caller pushes a word for the result, the pointer to the member and the control's handle, and the routine takes
;; the last two away.
.proc MemberNumber
    ;; The pointer to the members.
    MembersPointer = $03

    ;; The handle, then the pointer to the control's record.
    ControlPointer = $09

    ;; The pointer to the member, of which the low word is enough.
    MemberPointer = $0D

    ;; The size of a member's record, then the member's number.
    Result = $11

    pha
    pha
    phd
    tsc
    tcd
    ldy #2
    lda [ControlPointer],y
    tax
    lda [ControlPointer]
    sta ControlPointer
    stx ControlPointer + 2
    ldy #LIST_CONTROL_MEMBER_SIZE
    lda [ControlPointer],y
    sta Result
    ldy #LIST_CONTROL_MEMBERS + 2
    lda [ControlPointer],y
    tax
    dey
    dey
    lda [ControlPointer],y
    sta MembersPointer
    stx MembersPointer + 2
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl Divide
    pha
    pha
    lda MembersPointer + 2
    pha
    lda MembersPointer
    pha
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    pha
    jsr LockMembers
    pla
    sta MembersPointer
    pla
    sta MembersPointer + 2

    ;; The member's place, by the size of a record.
    Divide:
    lda MemberPointer
    sec
    sbc MembersPointer
    pha
    pha
    pha
    lda Result
    pha
    ldx #TOOL_U_DIVIDE
    jsl ToolDispatcher
    pla
    plx
    inc a
    sta Result
    pld
    pla
    pla
    plx
    pla
    pla
    pla
    pla
    phx
    rts
.endproc

;; DrawMember2: draws a member of a list's control, or all of them for the number 0.
;; Out: A = 0, carry = clear
.proc DrawMember2
    ;; The control's handle.
    ControlHandle = $09

    ;; The member's number.
    Number = $0D

    phd
    tsc
    tcd
    pha
    pha
    lda Number
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    jsr MemberAddress
    plx
    ply
    lda #MESSAGE_DRAW_MEMBER
    jsr CallForControl
    ldx #6
    brl RemoveParameters
.endproc

;; NextMember2: finds the selected member after another, or the first one for the number 0, and puts its number or 0
;; in the caller's result. The member stays selected, but for an inactive one.
;; Out: A = 0, carry = clear
.proc NextMember2
    ;; The control's handle.
    ControlHandle = $09

    ;; The number of the member to start after.
    Number = $0D

    ;; The pointer to the member that was found, over the number and the result.
    Found = $0D

    ;; The number of the member that was found.
    Result = $0F

    phd
    tsc
    tcd
    pha
    pha
    lda Number
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    jsr MemberAddress
    plx
    ply
    lda #MESSAGE_NEXT_MEMBER
    jsr CallForControl
    stx Result
    sta Found
    ora Result
    beq Finish
    ldy #MEMBER_FLAGS
    lda [Found],y
    bit #MEMBER_INACTIVE
    bne FindNumber
    ora #MEMBER_SELECTED
    sta [Found],y

    ;; Has its number be the result.
    FindNumber:
    pha
    phx
    lda Found
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    jsr MemberNumber
    pla
    sta Result

    ;; Ends the call. The high word of the pointer 0 is the result where there is no member.
    Finish:
    ldx #6
    brl RemoveParameters
.endproc

;; ResetMember2: finds the first selected member of a list's control, has it be not selected, and puts its number or 0
;; in the caller's result.
;; Out: A = 0, carry = clear
.proc ResetMember2
    ;; The control's handle.
    ControlHandle = $09

    ;; The member's number.
    Result = $0D

    phd
    tsc
    tcd
    ldx #0
    txy
    lda #MESSAGE_NEXT_MEMBER
    jsr CallForControl
    cmp #0
    bne FindNumber
    cpx #0
    bne FindNumber
    stz Result
    bra Finish

    ;; Has its number be the result.
    FindNumber:
    pha
    phx
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    jsr MemberNumber
    pla
    sta Result

    ;; Ends the call.
    Finish:
    ldx #4
    brl RemoveParameters
.endproc

;; SelectMember2: selects a member of a list's control alone, and has the list show it.
;; Out: A = 0, carry = clear
.proc SelectMember2
    ;; The pointer to the member, then to the control's record.
    Pointer = $01

    ;; The control's handle.
    ControlHandle = $0D

    ;; The number of the member to select.
    Number = $11

    phd
    pha
    pha
    tsc
    tcd
    bra ClearNext

    ;; Draws a member that isn't selected any more.
    DrawCleared:
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_DRAW_MEMBER2
    jsl ToolDispatcher

    ;; The next selected member.
    ClearNext:
    pha
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_RESET_MEMBER2
    jsl ToolDispatcher
    pla
    plx
    cmp #0
    bne DrawCleared
    lda Number
    bne Select
    brl Finish

    ;; Selects the member, if it can be.
    Select:
    pha
    pha
    pha
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    jsr MemberAddress
    pla
    sta Pointer
    pla
    sta Pointer + 2
    ldy #MEMBER_FLAGS
    lda [Pointer],y
    bit #MEMBER_INACTIVE
    bne Draw
    ora #MEMBER_SELECTED
    sta [Pointer],y

    ;; Draws it. Does it show?
    Draw:
    lda Number
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_DRAW_MEMBER2
    jsl ToolDispatcher
    ldx Number
    phx
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_GET_CTL_VALUE
    jsl ToolDispatcher
    lda 3,s
    sec
    sbc 1,s
    beq AlreadyShows
    bcc DropValue
    pha
    lda [ControlHandle]
    sta Pointer
    ldy #2
    lda [ControlHandle],y
    sta Pointer + 2
    pla
    ldy #LIST_CONTROL_VIEW
    sbc [Pointer],y
    beq JustAfter
    bcc AlreadyShows

    ;; It is before the first that shows, or more than one after the last: has it be the first.
    DropValue:
    pla

    ;; Has the member whose number is on the stack be the first that shows.
    SetValue:
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Ends the call.
    Finish:
    pla
    pla
    ldx #6
    brl RemoveParameters

    ;; Nothing to scroll.
    AlreadyShows:
    pla
    pla
    bra Finish

    ;; The first member that doesn't show: scrolls by one.
    JustAfter:
    plx
    pla
    inx
    phx
    bra SetValue
.endproc

;; NewList2: gives a list's control other members, another number of them, another first member to show and another
;; routine to draw them, and has the window's update draw the list. A word with all bits 1 leaves what the control
;; has, and so does a reference whose high word has them.
;; Out: A = 0, carry = clear
.proc NewList2
    ;; The handle of the list's scroll bar, then the pointer to its record.
    ScrollBar = $01

    ;; The pointer to the control's record.
    ControlPointer = $05

    ;; The control's handle.
    ControlHandle = $11

    ;; The number of members.
    Count = $15

    ;; The kind of the reference to the members.
    Kind = $17

    ;; The reference to the members.
    MembersPointer = $19

    ;; The number of the first member that shows.
    Start = $1D

    ;; The pointer to the program's routine that draws a member, or 0.
    DrawRoutine = $1F

    phd
    pha
    pha
    pha
    pha
    tsc
    tcd
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    lda [ControlHandle]
    sta ControlPointer
    lda ControlHandle
    ldx ControlHandle + 2
    jsr ReadInvisible
    pha
    cmp #0
    bne SetCount
    lda ControlHandle
    ldx ControlHandle + 2
    jsr ToggleListControl

    ;; The number of members goes to the scroll bar too.
    SetCount:
    lda Count
    cmp #$FFFF
    beq SetStart
    pha
    ldy #LIST_CONTROL_COUNT
    sta [ControlPointer],y
    pea $FFFF
    ldy #LIST_CONTROL_SCROLL_BAR + 2
    lda [ControlPointer],y
    sta ScrollBar + 2
    pha
    dey
    dey
    lda [ControlPointer],y
    sta ScrollBar
    pha
    ldx #TOOL_SET_CTL_PARAMS
    jsl ToolDispatcher

    ;; The first member that shows.
    SetStart:
    lda Start
    cmp #$FFFF
    beq SetMembers
    pha
    pei (ControlHandle + 2)
    pei (ControlHandle)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; The members.
    SetMembers:
    ldx MembersPointer + 2
    cpx #$FFFF
    beq SetDrawRoutine
    lda MembersPointer
    ldy #LIST_CONTROL_MEMBERS
    sta [ControlPointer],y
    iny
    iny
    txa
    sta [ControlPointer],y
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    and #$FFFF - REFERENCE_KIND_MASK
    ora Kind
    sta [ControlPointer],y

    ;; A bug of Apple's: this compares A, which isn't the routine's address. So the routine stays as it is when both
    ;; the members and the first member stay, and any other time it takes the call's, even one with all bits 1.
    SetDrawRoutine:
    ldx DrawRoutine + 2
    cmp #$FFFF
    beq ShowAgain
    lda DrawRoutine
    ldy #LIST_CONTROL_DRAW
    sta [ControlPointer],y
    iny
    iny
    txa
    sta [ControlPointer],y

    ;; Has the control be visible again, if it was.
    ShowAgain:
    pla
    bne Invalidate
    lda ControlHandle
    ldx ControlHandle + 2
    jsr ToggleListControl

    ;; Adds the rectangles of the list and its scroll bar to what the window has to update.
    Invalidate:
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    ldy #CONTROL_OWNER + 2
    lda [ControlPointer],y
    pha
    ldy #CONTROL_OWNER
    lda [ControlPointer],y
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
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
    ldy #LIST_CONTROL_SCROLL_BAR + 2
    lda [ControlPointer],y
    sta ScrollBar + 2
    dey
    dey
    lda [ControlPointer],y
    sta ScrollBar
    ldy #2
    lda [ScrollBar],y
    tax
    lda [ScrollBar]
    sta ScrollBar
    stx ScrollBar + 2
    lda ScrollBar
    clc
    adc #CONTROL_RECTANGLE
    tax
    lda ScrollBar + 2
    adc #0
    pha
    phx
    ldx #TOOL_INVAL_RECT
    jsl ToolDispatcher
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pla
    pla
    pla
    pla
    ldx #18
    brl RemoveParameters
.endproc

;; Changes whether a list's control and its scroll bar count as visible, without drawing anything.
;; In: A = the low word of the control's handle, X = its high word
.proc ToggleListControl
    ;; The control's handle, then the pointer to its record.
    Record = $01

    phd
    phx
    pha
    tsc
    tcd
    lda Record
    ldx Record + 2
    jsr ToggleVisible
    ldy #LIST_CONTROL_SCROLL_BAR + 2
    lda [Record],y
    tax
    dey
    dey
    lda [Record],y
    phx
    pha
    jsr ToggleVisible
    pla
    plx
    ply
    ply
    pld
    rts
.endproc

;; The same as <ToggleControl>, for <ToggleListControl>.
;; In: A = the low word of the control's handle, X = its high word
.proc ToggleVisible
    ;; The handle, then the pointer to the control's record.
    Record = $01

    sta Record
    stx Record + 2
    ldy #2
    lda [Record],y
    tay
    lda [Record]
    sta Record
    sty Record + 2
    ldy #CONTROL_FLAGS
    lda [Record],y
    eor #$0080
    sta [Record],y
    rts
.endproc

;; Reads whether a control counts as not visible.
;; In: A = the low word of the control's handle, X = its high word
;; Out: A = 0 for a visible control, or $80
.proc ReadInvisible
    ;; The handle, then the pointer to the control's record.
    Record = $01

    phd
    phx
    pha
    tsc
    tcd
    ldy #2
    lda [Record],y
    tay
    lda [Record]
    sta Record
    sty Record + 2
    ldy #CONTROL_FLAGS
    lda [Record],y
    and #$0080
    ply
    ply
    pld
    rts
.endproc

;; SortList2: sorts the members of a list's control, by their strings or with the program's routine, as <SortList>
;; does.
;; Out: A = 0, carry = clear
.proc SortList2
    ;; The bytes of a member's record.
    MemberSize = $01

    ;; 1 for strings that a zero ends.
    StringsEnd = $03

    ;; The members to place.
    Left = $05

    ;; The pointer to the byte a member's size before the members, to move them up.
    MembersBefore = $0B

    ;; The pointer to the string of the member to place.
    MovedText = $0F

    ;; The pointer to the string of a member before it.
    OtherText = $13

    ;; The pointer to the members.
    MembersPointer = $17

    ;; The place of the member to place.
    Moved = $1B

    ;; The place of the member that it is compared with.
    Other = $1D

    ;; The pointer to the control's record.
    ControlPointer = $21

    ;; The control's handle.
    ControlHandle = $2E

    ;; The program's routine that compares two members, or 0.
    Compare = $32

    phd
    tsc
    sec
    sbc #37
    tcs
    tcd
    lda [ControlHandle]
    sta ControlPointer
    ldy #2
    lda [ControlHandle],y
    sta ControlPointer + 2
    ldy #LIST_CONTROL_COUNT
    lda [ControlPointer],y
    beq NothingToSort
    dec a
    bne Start

    ;; A list of one member at most is sorted.
    NothingToSort:
    brl Finish

    ;; Begins with the second member.
    Start:
    sta Left
    ldy #LIST_CONTROL_MEMBER_SIZE
    lda [ControlPointer],y
    sta MemberSize
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #LIST_C_STRINGS
    sta StringsEnd
    pha
    pha
    ldy #LIST_CONTROL_MEMBERS + 2
    lda [ControlPointer],y
    pha
    dey
    dey
    lda [ControlPointer],y
    pha
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    pha
    jsr LockMembers
    pla
    sta MembersPointer
    tay
    pla
    sta MembersPointer + 2
    tax
    tya
    sec
    sbc MemberSize
    bcs StoreBefore
    dex

    ;; The pointer is complete.
    StoreBefore:
    sta MembersBefore
    stx MembersBefore + 2
    stz Other
    stz Moved
    bra PlaceMember

    ;; The member before the next to place.
    NextMember:
    lda Other
    clc
    adc MemberSize
    sta Other

    ;; Is the member after the one before it?
    PlaceMember:
    lda Moved
    clc
    adc MemberSize
    sta Moved
    jsr CompareMembers2
    bcs Count

    ;; Goes back to the first member that comes before it.
    FindPlace:
    lda Other
    beq Insert
    sec
    sbc MemberSize
    sta Other
    jsr CompareMembers2
    bcc FindPlace
    lda Other
    clc
    adc MemberSize
    sta Other

    ;; Puts the member on the stack, moves those between up, and stores it in its place.
    Insert:
    sep #%00100000
    .a8
    ldx MemberSize
    ldy Moved

    ;; Pushes the member, from its first byte on.
    PushByte:
    lda [MembersPointer],y
    pha
    iny
    dex
    bne PushByte
    dey

    ;; Moves the members between up by one, from the end.
    MoveUp:
    lda [MembersBefore],y
    sta [MembersPointer],y
    dey
    cpy Other
    bne MoveUp
    rep #%00100000
    .a16
    lda Other
    clc
    adc MemberSize
    dec a
    tay
    sep #%00100000
    .a8
    ldx MemberSize

    ;; Pulls the member into its place, from its last byte on.
    PullByte:
    pla
    sta [MembersPointer],y
    dey
    dex
    bne PullByte
    rep #%00100000
    .a16
    lda Moved
    sec
    sbc MemberSize
    sta Other

    ;; One member less to place.
    Count:
    dec Left
    bne NextMember
    ldy #LIST_CONTROL_MEMBERS + 2
    lda [ControlPointer],y
    pha
    dey
    dey
    lda [ControlPointer],y
    pha
    ldy #CONTROL_MORE_FLAGS
    lda [ControlPointer],y
    pha
    jsr UnlockMembers

    ;; Takes the work area away.
    Finish:
    tsc
    clc
    adc #37
    tcs
    brl CreateList::EndCall
.endproc

;; Compares two members of <SortList2>, as <CompareMembers> does. The strings can be handles and resources too.
;; Out: carry = set when the moved member stays after the other one
.proc CompareMembers2
    ldx SortList2::Compare + 1
    beq LoadMoved
    lda SortList2::Other
    jsr PushMember2
    lda SortList2::Moved
    jsr PushMember2
    ldx SortList2::Compare + 1
    lda SortList2::Compare
    jsl FIRMWARE_BANK + JumpToRoutine
    rts

    ;; The string of the member to place.
    LoadMoved:
    ldy SortList2::Moved
    lda [SortList2::MembersPointer],y
    sta SortList2::MovedText
    iny
    iny
    lda [SortList2::MembersPointer],y
    sta SortList2::MovedText + 2
    iny
    iny
    lda [SortList2::MembersPointer],y
    and #REFERENCE_KIND_MASK
    beq LoadOther
    dec a
    beq MovedHandle
    pha
    pha
    lda SortList2::StringsEnd
    bne MovedEnds
    lda #RESOURCE_PASCAL_STRING
    bra LoadMovedResource

    ;; The resource is a string that a zero ends.
    MovedEnds:
    lda #RESOURCE_C_STRING

    ;; Loads the resource.
    LoadMovedResource:
    pha
    lda SortList2::MovedText + 2
    pha
    lda SortList2::MovedText
    pha
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta SortList2::MovedText
    pla
    sta SortList2::MovedText + 2

    ;; The string is the handle's block.
    MovedHandle:
    ldy #2
    lda [SortList2::MovedText],y
    tax
    lda [SortList2::MovedText]
    sta SortList2::MovedText
    stx SortList2::MovedText + 2

    ;; The string of the member before it.
    LoadOther:
    ldy SortList2::Other
    lda [SortList2::MembersPointer],y
    sta SortList2::OtherText
    iny
    iny
    lda [SortList2::MembersPointer],y
    sta SortList2::OtherText + 2
    iny
    iny
    lda [SortList2::MembersPointer],y
    and #REFERENCE_KIND_MASK
    beq CompareStrings
    dec a
    beq OtherHandle
    pha
    pha
    lda SortList2::StringsEnd
    bne OtherEnds
    lda #RESOURCE_PASCAL_STRING
    bra LoadOtherResource

    ;; The resource is a string that a zero ends.
    OtherEnds:
    lda #RESOURCE_C_STRING

    ;; Loads the resource.
    LoadOtherResource:
    pha
    lda SortList2::OtherText + 2
    pha
    lda SortList2::OtherText
    pha
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta SortList2::OtherText
    pla
    sta SortList2::OtherText + 2

    ;; The string is the handle's block.
    OtherHandle:
    ldy #2
    lda [SortList2::OtherText],y
    tax
    lda [SortList2::OtherText]
    sta SortList2::OtherText
    stx SortList2::OtherText + 2

    ;; Compares the strings.
    CompareStrings:
    sep #%00110000
    .a8
    .i8
    lda SortList2::StringsEnd
    bne EndedStrings
    ldy #0

    ;; The next byte of strings that start with their length.
    PascalByte:
    iny
    tya
    dec a
    cmp [SortList2::OtherText]
    beq StaysAfter
    cmp [SortList2::MovedText]
    beq GoesBefore
    lda [SortList2::MovedText],y
    cmp [SortList2::OtherText],y
    beq PascalByte
    bra Exit

    ;; Strings that a zero ends.
    EndedStrings:
    ldy #255

    ;; The next byte of them.
    NextByte:
    iny
    lda [SortList2::OtherText],y
    beq StaysAfter
    lda [SortList2::MovedText],y
    beq GoesBefore
    cmp [SortList2::OtherText],y
    beq NextByte
    bra Exit

    ;; The other string ended first.
    StaysAfter:
    sec
    bra Exit

    ;; The moved string ended first.
    GoesBefore:
    clc

    ;; Returns the carry of the comparison.
    Exit:
    rep #%00110000
    .a16
    .i16
    rts
.endproc

;; Pushes the pointer to a member of <SortList2>, under the return address.
;; In: A = the member's place
.proc PushMember2
    plx
    ldy SortList2::MembersPointer + 2
    clc
    adc SortList2::MembersPointer
    bcc Push
    iny

    ;; The address is complete.
    Push:
    phy
    pha
    phx
    rts
.endproc

;; Sends a message to the definition procedure of the list whose record's pointer is the caller's last parameter.
;; In: A = the message, X = the low word of the message's parameter, Y = its high word
;; Out: A = the low word of the result, X = its high word
.proc CallForRecord
    ;; The pointer to the list record.
    ListPointer = $09

    pha
    pha
    pha
    phy
    phx
    ldy #LIST_RECORD_CONTROL + 2
    lda [ListPointer],y
    pha
    dey
    dey
    lda [ListPointer],y
    pha
    jsl FIRMWARE_BANK + ListDefinition
    pla
    plx
    rts
.endproc

;; Sends a message to the definition procedure of the list whose control's handle is the caller's last parameter.
;; In: A = the message, X = the low word of the message's parameter, Y = its high word
;; Out: A = the low word of the result, X = its high word
.proc CallForControl
    ;; The control's handle.
    ControlHandle = $09

    pha
    pha
    pha
    phy
    phx
    lda ControlHandle + 2
    pha
    lda ControlHandle
    pha
    jsl FIRMWARE_BANK + ListDefinition
    pla
    plx
    rts
.endproc
