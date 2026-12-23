; retrocore: style=strict
;; The List Manager's table of functions, and the calls that take the program's list record.

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
ListFunctions:
    .dword (ListVersion - ListFunctions) / 4
    .dword FIRMWARE_BANK + ReturnWithoutError - 1
    .dword FIRMWARE_BANK + ReturnWithoutError - 1
    .dword FIRMWARE_BANK + ReturnWithoutError - 1
    .dword FIRMWARE_BANK + ListVersion - 1
    .dword FIRMWARE_BANK + ReturnWithoutError - 1
    .dword FIRMWARE_BANK + ListStatus - 1
    .dword FIRMWARE_BANK + ReturnWithoutError - 1
    .dword FIRMWARE_BANK + ReturnWithoutError - 1
    .dword FIRMWARE_BANK + CreateList - 1
    .dword FIRMWARE_BANK + SortList - 1
    .dword FIRMWARE_BANK + NextMember - 1
    .dword FIRMWARE_BANK + DrawMember - 1
    .dword FIRMWARE_BANK + SelectMember - 1
    .dword FIRMWARE_BANK + GetListDefProc - 1
    .dword FIRMWARE_BANK + ResetMember - 1
    .dword FIRMWARE_BANK + NewList - 1
    .dword FIRMWARE_BANK + DrawMember2 - 1
    .dword FIRMWARE_BANK + NextMember2 - 1
    .dword FIRMWARE_BANK + ResetMember2 - 1
    .dword FIRMWARE_BANK + SelectMember2 - 1
    .dword FIRMWARE_BANK + SortList2 - 1
    .dword FIRMWARE_BANK + NewList2 - 1

;; ListVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
.proc ListVersion
    lda #$0300
    bra ListStatus::StoreResult
.endproc

;; ListStatus: puts 2 for true in the caller's result, as the tool set is always active.
;; Out: A = 0, carry = clear
.proc ListStatus
    lda #2

    ;; Stores the word.
    StoreResult:
    sta 7,s
    brl ReturnWithoutError
.endproc

;; GetListDefProc: puts the address of <ListDefinition> in the caller's result.
;; Out: A = 0, carry = clear
.proc GetListDefProc
    lda #FIRMWARE_BANK >> 16
    sta 9,s
    lda #ListDefinition
    sta 7,s
    brl ReturnWithoutError
.endproc

;; NewList: has a list's control take the program's list record again, selects a member and draws the list.
;; Out: A = 0, carry = clear
.proc NewList
    ;; The pointer to the list record.
    ListPointer = $09

    ;; The pointer to the member to select.
    MemberPointer = $0D

    phd
    tsc
    tcd
    lda ListPointer
    ldx ListPointer + 2

    ; Visible controls count as not visible while they change, so that nothing is drawn. Hidden ones count as visible.
    jsr ToggleListRecord
    lda #MESSAGE_NEW_LIST
    ldx ListPointer
    ldy ListPointer + 2
    jsr CallForRecord
    pei (MemberPointer + 2)
    pei (MemberPointer)
    pei (ListPointer + 2)
    pei (ListPointer)
    ldx #TOOL_SELECT_MEMBER
    jsl ToolDispatcher
    lda ListPointer
    ldx ListPointer + 2
    jsr ToggleListRecord
    phx
    pha
    ldx #TOOL_DRAW_ONE_CTL
    jsl ToolDispatcher

    ; The message 0 draws the control.
    lda #0
    tax
    tay
    jsr CallForRecord
    brl CreateList::EndCall
.endproc

;; Changes whether a list's control and its scroll bar count as visible, without drawing anything.
;; In: A = the low word of the pointer to the list record, X = its high word
.proc ToggleListRecord
    ;; The pointer to the list record, then to the control's record.
    Record = $01

    phd
    phx
    pha
    tsc
    tcd
    ldy #LIST_RECORD_CONTROL + 2
    lda [Record],y
    tax
    dey
    dey
    lda [Record],y
    jsr ToggleControl
    ldy #LIST_CONTROL_SCROLL_BAR + 2
    lda [Record],y
    tax
    dey
    dey
    lda [Record],y
    phx
    pha
    jsr ToggleControl
    pla
    plx
    ply
    ply
    pld
    rts
.endproc

;; Changes whether a control counts as visible, and leaves the pointer to its record in place of the direct page's
;; first four bytes.
;; In: A = the low word of the control's handle, X = its high word
.proc ToggleControl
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

;; CreateList: makes a list's control from the program's list record, and puts its handle in the record and in the
;; caller's result.
;;
;; A record with 0 members to show at once gets as many as fit, and its rectangle then ends after the last of them.
;; Out: A = 0, carry = clear
.proc CreateList
    ;; The pointer to the list record.
    ListPointer = $09

    ;; The pointer to the window.
    WindowPointer = $0D

    ;; The control's handle.
    Result = $11

    phd
    tsc
    tcd
    ldy #LIST_RECORD_VIEW
    lda [ListPointer],y
    bne MakeControl
    pha
    pha
    ldy #LIST_RECORD_RECTANGLE + 4
    lda [ListPointer],y
    ldy #LIST_RECORD_RECTANGLE
    sec
    sbc [ListPointer],y
    pha
    ldy #LIST_RECORD_MEMBER_HEIGHT
    lda [ListPointer],y
    pha
    ldx #TOOL_U_DIVIDE
    jsl ToolDispatcher
    pla
    ldy #LIST_RECORD_VIEW
    sta [ListPointer],y

    ; The bottom goes up by the lines that are left over, but for the two of the frame.
    pla
    sec
    sbc #2
    pha
    ldy #LIST_RECORD_RECTANGLE + 4
    lda [ListPointer],y
    sec
    sbc 1,s
    sta [ListPointer],y
    pla

    ;; Makes the control, with the record for its rectangle too.
    MakeControl:
    pha
    pha
    pei (WindowPointer + 2)
    pei (WindowPointer)
    pei (ListPointer + 2)
    pei (ListPointer)
    ldy #LIST_RECORD_COUNT - 2

    ;; Pushes the members, those that show at once, the type and the first member for the title, the flags and the
    ;; value: the definition procedure takes them from the record.
    PushParameters:
    iny
    iny
    lda [ListPointer],y
    pha
    cpy #LIST_RECORD_START
    bne PushParameters
    ldy #LIST_RECORD_COUNT
    lda [ListPointer],y
    beq StoreStart
    ldy #LIST_RECORD_VIEW
    sec
    sbc [ListPointer],y
    bcs CheckStart
    lda #0

    ;; The highest first member is one more.
    CheckStart:
    inc a
    ldy #LIST_RECORD_START
    cmp [ListPointer],y
    bcs PushRecord

    ;; Has the control start at the member in A.
    StoreStart:
    sta 1,s

    ;; The parameters are the pointer to the record, with its low word first.
    PushRecord:
    pei (ListPointer)
    pei (ListPointer + 2)
    pea FIRMWARE_BANK >> 16
    pea ListDefinition
    ldy #LIST_RECORD_COLORS + 2
    lda [ListPointer],y
    pha
    dey
    dey
    lda [ListPointer],y
    pha
    lda #0
    pha
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    pla
    sta Result
    ldy #LIST_RECORD_CONTROL
    sta [ListPointer],y
    pla
    sta Result + 2
    iny
    iny
    sta [ListPointer],y
    ldy #LIST_RECORD_REFERENCE + 2
    lda [ListPointer],y
    pha
    dey
    dey
    lda [ListPointer],y
    pha
    pei (Result + 2)
    pei (Result)
    ldx #TOOL_SET_CTL_REF_CON
    jsl ToolDispatcher

    ;; Ends a call with two long parameters.
    EndCall:
    ldx #8
.endproc

;; Ends a call, whose direct page is still pushed, and takes its parameters away under the two return addresses.
;; In: X = the bytes of the parameters
;; Out: A = 0, carry = clear
.proc RemoveParameters
    ply
    tsc
    tcd
    lda 5,s
    sta 5,x
    lda 3,s
    sta 3,x
    lda 1,s
    sta 1,x
    tsc
    phx
    clc
    adc 1,s
    tcs
    tya
    tcd
.endproc

;; Ends a call without an error. The calls that start, end and reset the tool set do nothing else.
;; Out: A = 0, carry = clear
.proc ReturnWithoutError
    clc
    lda #0
    rtl
.endproc

;; SortList: sorts the members of a list record, by their strings or with the program's routine. It is an insertion
;; sort: each member, from the second one on, moves back to its place among those before it.
;; Out: A = 0, carry = clear
.proc SortList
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

    ;; The pointer to the list record.
    ListPointer = $27

    ;; The program's routine that compares two members, or 0.
    Compare = $2B

    phd
    tsc
    sec
    sbc #30
    tcs
    tcd
    ldy #LIST_RECORD_COUNT
    lda [ListPointer],y
    beq NothingToSort
    dec a
    bne Start

    ;; A list of one member at most is sorted.
    NothingToSort:
    brl Finish

    ;; Begins with the second member.
    Start:
    sta Left
    ldy #LIST_RECORD_MEMBER_SIZE
    lda [ListPointer],y
    sta MemberSize
    ldy #LIST_RECORD_TYPE
    lda [ListPointer],y
    and #LIST_C_STRINGS
    sta StringsEnd
    jsr LoadMembers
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
    jsr CompareMembers
    bcs Count

    ;; Goes back to the first member that comes before it.
    FindPlace:
    lda Other
    beq Insert
    sec
    sbc MemberSize
    sta Other
    jsr CompareMembers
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

    ; The pointer is not used any more.
    jsr LoadMembers

    ;; Takes the work area away.
    Finish:
    tsc
    clc
    adc #30
    tcs
    brl CreateList::EndCall
.endproc

;; Compares the member at <SortList::Moved> with the one at <SortList::Other>.
;;
;; The program's routine gets the pointers to the other member and to the moved one. A string comes before another
;; that starts with it.
;; Out: carry = set when the moved member stays after the other one
.proc CompareMembers
    ldx SortList::Compare + 1
    beq CompareStrings
    lda SortList::Other
    jsr PushMember
    lda SortList::Moved
    jsr PushMember

    ; X has the high two bytes of the routine's address, and A the low two.
    ldx SortList::Compare + 1
    lda SortList::Compare
    jsl FIRMWARE_BANK + JumpToRoutine
    rts

    ;; The members' strings.
    CompareStrings:
    ldy SortList::Moved
    lda [SortList::MembersPointer],y
    sta SortList::MovedText
    iny
    iny
    lda [SortList::MembersPointer],y
    sta SortList::MovedText + 2
    ldy SortList::Other
    lda [SortList::MembersPointer],y
    sta SortList::OtherText
    iny
    iny
    lda [SortList::MembersPointer],y
    sta SortList::OtherText + 2
    sep #%00110000
    .a8
    .i8
    lda SortList::StringsEnd
    bne EndedStrings
    ldy #0

    ;; The next byte of strings that start with their length.
    PascalByte:
    iny
    tya
    dec a
    cmp [SortList::OtherText]
    beq StaysAfter
    cmp [SortList::MovedText]
    beq GoesBefore
    lda [SortList::MovedText],y
    cmp [SortList::OtherText],y
    beq PascalByte
    bra Exit

    ;; Strings that a zero ends.
    EndedStrings:
    ldy #255

    ;; The next byte of them.
    NextByte:
    iny
    lda [SortList::OtherText],y
    beq StaysAfter
    lda [SortList::MovedText],y
    beq GoesBefore
    cmp [SortList::OtherText],y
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

;; Pushes the pointer to a member of <SortList>, under the return address.
;; In: A = the member's place
.proc PushMember
    plx
    ldy SortList::MembersPointer + 2
    clc
    adc SortList::MembersPointer
    bcc Push
    iny

    ;; The address is complete.
    Push:
    phy
    pha
    phx
    rts
.endproc

;; Loads the pointer to the members of <SortList>.
;; Out: A = the low word, X = the high word
.proc LoadMembers
    ldy #LIST_RECORD_MEMBERS + 2
    lda [SortList::ListPointer],y
    tax
    dey
    dey
    lda [SortList::ListPointer],y
    sta SortList::MembersPointer
    stx SortList::MembersPointer + 2
    rts
.endproc

;; ResetMember: finds the first selected member of a list record, has it be not selected, and puts its pointer or 0 in
;; the caller's result.
;; Out: A = 0, carry = clear
.proc ResetMember
    ;; The pointer to the list record.
    ListPointer = $09

    ;; The pointer to the member.
    Result = $0D

    phd
    tsc
    tcd
    ldx #0
    txy
    lda #MESSAGE_NEXT_MEMBER
    jsr CallForRecord
    stx Result + 2
    sta Result
    ldx #4
    brl RemoveParameters
.endproc

;; NextMember: finds the selected member after another, or the first one for 0, and puts its pointer or 0 in the
;; caller's result. The member stays selected.
;; Out: A = 0, carry = clear
.proc NextMember
    ;; The pointer to the list record.
    ListPointer = $09

    ;; The pointer to the member to start after.
    MemberPointer = $0D

    ;; The pointer to the member that was found.
    Result = $11

    phd
    tsc
    tcd
    ldx MemberPointer
    ldy MemberPointer + 2
    lda #MESSAGE_NEXT_MEMBER
    jsr CallForRecord
    stx Result + 2
    sta Result
    ora Result + 2
    beq Finish
    ldy #MEMBER_FLAGS
    lda [Result],y
    ora #MEMBER_SELECTED
    sta [Result],y

    ;; Ends the call.
    Finish:
    brl CreateList::EndCall
.endproc

;; DrawMember: draws a member of a list record, or all of them for 0.
;; Out: A = 0, carry = clear
.proc DrawMember
    ;; The pointer to the list record.
    ListPointer = $09

    ;; The pointer to the member.
    MemberPointer = $0D

    phd
    tsc
    tcd
    lda #MESSAGE_DRAW_MEMBER
    ldx MemberPointer
    ldy MemberPointer + 2
    jsr CallForRecord
    brl CreateList::EndCall
.endproc

;; SelectMember: selects a member of a list record alone, and has the list show it.
;;
;; The call tests the middle two bytes of the pointer to see if there is a member.
;; Out: A = 0, carry = clear
.proc SelectMember
    ;; The pointer to a member, to count them.
    Pointer = $01

    ;; The pointer to the list record.
    ListPointer = $0D

    ;; The pointer to the member to select.
    MemberPointer = $11

    phd
    pha
    pha
    tsc
    tcd
    bra ClearNext

    ;; Draws a member that isn't selected any more.
    DrawCleared:
    phx
    pha
    pei (ListPointer + 2)
    pei (ListPointer)
    ldx #TOOL_DRAW_MEMBER
    jsl ToolDispatcher

    ;; The next selected member.
    ClearNext:
    pha
    pha
    pei (ListPointer + 2)
    pei (ListPointer)
    ldx #TOOL_RESET_MEMBER
    jsl ToolDispatcher
    pla
    plx
    bne DrawCleared
    tay
    bne DrawCleared
    lda MemberPointer + 1
    bne Select
    brl Finish

    ;; Selects the member, if it can be.
    Select:
    ldy #MEMBER_FLAGS
    lda [MemberPointer],y
    bit #MEMBER_INACTIVE
    bne Draw
    ora #MEMBER_SELECTED
    sta [MemberPointer],y

    ;; Draws it, and finds its number.
    Draw:
    pei (MemberPointer + 2)
    pei (MemberPointer)
    pei (ListPointer + 2)
    pei (ListPointer)
    ldx #TOOL_DRAW_MEMBER
    jsl ToolDispatcher
    ldy #LIST_RECORD_MEMBERS
    lda [ListPointer],y
    sta Pointer
    iny
    lda [ListPointer],y
    sta Pointer + 1
    ldy #LIST_RECORD_MEMBER_SIZE
    ldx #0

    ;; Is it this member?
    CountMembers:
    inx
    lda Pointer
    cmp MemberPointer
    bne NextPointer
    lda Pointer + 1
    cmp MemberPointer + 1
    beq CheckView

    ;; The member after it.
    NextPointer:
    lda Pointer
    clc
    adc [ListPointer],y
    sta Pointer
    bcc CountMembers
    inc Pointer + 2
    bra CountMembers

    ;; Does the member show?
    CheckView:
    phx
    pha
    ldy #LIST_RECORD_CONTROL + 2
    lda [ListPointer],y
    pha
    dey
    dey
    lda [ListPointer],y
    pha
    ldx #TOOL_GET_CTL_VALUE
    jsl ToolDispatcher
    lda 3,s
    sec
    sbc 1,s
    beq AlreadyShows
    bcc DropValue
    ldy #LIST_RECORD_VIEW
    sbc [ListPointer],y
    beq JustAfter
    bcc AlreadyShows

    ;; It is before the first that shows, or more than one after the last: has it be the first.
    DropValue:
    pla

    ;; Has the member whose number is on the stack be the first that shows.
    SetValue:
    ldy #LIST_RECORD_CONTROL + 2
    lda [ListPointer],y
    pha
    dey
    dey
    lda [ListPointer],y
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Ends the call.
    Finish:
    pla
    pla
    brl CreateList::EndCall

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

;; Has the reference to a list's members be a pointer, and locks the members' block.
;;
;; The caller pushes a long result, the reference and its kind, and the routine takes the last two away.
.proc LockMembers
    ;; The kind of the reference.
    Kind = $05

    ;; The reference: a pointer, a handle or a resource's number.
    Reference = $07

    ;; The pointer to the members.
    Result = $0B

    phd
    tsc
    tcd
    lda Kind
    and #REFERENCE_KIND_MASK
    beq CopyPointer
    dec a
    beq LockHandle
    pha
    pha
    lda #RESOURCE_LIST_MEMBERS
    pha
    lda Reference + 2
    pha
    lda Reference
    pha
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta Reference
    pla
    sta Reference + 2

    ;; Locks the block, and takes its address.
    LockHandle:
    ldy #HANDLE_ATTRIBUTES
    lda [Reference],y
    ora #ATTRIBUTE_LOCKED
    sta [Reference],y
    dey
    dey
    lda [Reference],y
    sta Result + 2
    lda [Reference]
    sta Result
    bra Exit

    ;; A pointer is ready.
    CopyPointer:
    lda Reference
    sta Result
    lda Reference + 2
    sta Result + 2

    ;; Takes the parameters away.
    Exit:
    pld
    plx
    pla
    pla
    pla
    phx
    rts
.endproc

;; Unlocks the block of a list's members, unless the reference is a pointer.
;;
;; The caller pushes the reference and its kind, and the routine takes them away.
.proc UnlockMembers
    ;; The kind of the reference.
    Kind = $05

    ;; The reference: a pointer, a handle or a resource's number.
    Reference = $07

    phd
    tsc
    tcd
    lda Kind
    and #REFERENCE_KIND_MASK
    beq Exit
    dec a
    beq UnlockHandle
    lda #RESOURCE_LIST_MEMBERS
    pha
    pha
    pha
    lda Reference + 2
    pha
    lda Reference
    pha
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta Reference
    pla
    sta Reference + 2

    ;; Unlocks the block.
    UnlockHandle:
    ldy #HANDLE_ATTRIBUTES
    lda [Reference],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [Reference],y
    dey
    dey
    lda [Reference],y
    tax
    lda [Reference]
    stx Reference + 2
    sta Reference

    ;; Takes the parameters away.
    Exit:
    pld
    plx
    pla
    pla
    pla
    phx
    rts
.endproc
