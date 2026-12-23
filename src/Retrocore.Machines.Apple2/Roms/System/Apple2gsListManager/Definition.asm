; retrocore: style=strict
;; The definition procedure of a list's control: its messages, and how the members are drawn.

;; Handles a message to a list's control, from the Control Manager or from the List Manager's own calls. The caller
;; pushes a long result, the message, its parameter and the control's handle, and the procedure takes the last three
;; away.
;;
;; Every message but <MESSAGE_RECORD_SIZE> locks the control's record, and unlocks it at the end. The routines of the
;; messages use this direct page.
.proc ListDefinition
    ;; The kind of the last event.
    EventKind = $01

    ;; The port's font flags, to put them back.
    FontFlags = $03

    ;; 1 for strings that a zero ends.
    StringsEnd = $05

    ;; The pointer to the members.
    MembersPointer = $07

    ;; The port's text mode, to put it back.
    TextMode = $0B

    ;; The number of the first member that shows.
    First = $0D

    ;; The number of members that show at once.
    View = $0F

    ;; The number of members.
    Count = $11

    ;; The height of a member in lines.
    MemberHeight = $13

    ;; The top of a rectangle: the list's, or a member's.
    Top = $15

    ;; Its left side.
    Left = $17

    ;; Its bottom.
    Bottom = $19

    ;; Its right side.
    Right = $1B

    ;; The pointer to the control's record.
    ControlPointer = $1D

    ;; The pointer to a member.
    MemberPointer = $21

    ;; The pointer to a member's string. Other routines have other pointers here.
    TextPointer = $25

    ;; The color of the frame.
    FrameColor = $29

    ;; The color of the text of a member that isn't highlighted.
    NormalText = $2B

    ;; The color of the text of a member that is.
    HighlightedText = $2D

    ;; The color behind a member that isn't highlighted.
    NormalBackground = $2F

    ;; The color behind a member that is.
    HighlightedBackground = $31

    ;; The text's color in the port.
    TextColor = $33

    ;; The background's color in the port.
    BackgroundColor = $35

    ;; The byte before the routine for the way of selecting, for an rts.
    SelectRoutine = $37

    ;; The number of the member under the mouse.
    Clicked = $39

    ;; The first member to select, or $FFFF where the others stay as they are.
    RangeStart = $3B

    ;; The last member to select, then the one after it.
    RangeEnd = $3D

    ;; The end of the range that stays while the mouse moves.
    Anchor = $3F

    ;; The handle of the region that has the port's clip region.
    SavedClip = $41

    ;; The control's handle.
    ControlHandle = $4A

    ;; The message's parameter: a value, a pointer, or the mouse's place.
    Parameter = $4E

    ;; The message.
    Message = $52

    ;; The result.
    Result = $54

    phd
    tsc
    sec
    sbc #68
    tcs
    tcd
    lda Message
    cmp #MESSAGE_RECORD_SIZE
    bne Prepare
    lda #LIST_CONTROL_SIZE
    sta Result
    stz Result + 2
    brl Exit

    ;; Copies what the messages use from the control's record.
    Prepare:
    jsr PrepareMessage
    jsr LoadRectangle
    ldy #LIST_CONTROL_MEMBER_HEIGHT
    lda [ControlPointer],y
    sta MemberHeight
    ldy #LIST_CONTROL_VIEW
    lda [ControlPointer],y
    sta View
    iny
    iny
    lda [ControlPointer],y
    sta Count
    ldy #CONTROL_VALUE
    lda [ControlPointer],y
    sta First
    ldy #CONTROL_FLAGS
    lda [ControlPointer],y
    and #LIST_C_STRINGS
    sta StringsEnd
    stz Result
    stz Result + 2
    lda Message
    bmi OwnMessage
    cmp #MESSAGES_KNOWN
    bcs Unlock
    asl a
    tax
    jsr (ListMessages,x)
    bra StoreResult

    ;; One of the List Manager's own messages.
    OwnMessage:
    and #$00FF
    asl a
    tax
    jsr (OwnMessages,x)

    ;; The result.
    StoreResult:
    sta Result
    stx Result + 2

    ;; Unlocks the control's record, and the members of an extended control that isn't new.
    Unlock:
    ldy #HANDLE_ATTRIBUTES
    lda [ControlHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [ControlHandle],y
    ldy #CONTROL_PROCEDURE + 2
    lda [ControlPointer],y
    bpl Exit
    lda Message
    cmp #MESSAGE_INITIALIZE
    beq Exit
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

    ;; Takes the work area and the parameters away.
    Exit:
    tsc
    clc
    adc #68
    tcs
    ldx #10
    ply
    tsc
    tcd
    lda 2,s
    sta 2,x
    lda 0,s
    sta 0,x
    tsc
    phx
    clc
    adc 1,s
    tcs
    tya
    tcd
    rtl
.endproc

;; The routines of the Control Manager's messages, from 0 on. The entry of <MESSAGE_RECORD_SIZE> is never used.
ListMessages:
    .word DrawList
    .word FindMember::None
    .word TestList
    .word InitializeList
    .word FindMember::None
    .word FindMember::None
    .word FindMember::None
    .word TrackList
    .word FindMember::None
    .word SetListValue
    .word FindMember::None
    .word FindMember::None
    .word 0
    .word FindMember::None
    .word FindMember::None
    .word FindMember::None
    .word FindMember::None
    .word FindMember::None
    .word NotifyParts
    .word FindMember::None

;; The routines of the messages from <MESSAGE_NEXT_MEMBER> on.
OwnMessages:
    .word FindSelected
    .word TakeListRecord
    .word DrawList::DrawMember

;; Draws the members that show, or one of them where the message's parameter has a pointer.
;;
;; The program's routine, if the control has one, gets a long result of 0, and the pointers to the member's rectangle
;; and to the member, and the control's handle. A result that isn't 0 is the pointer to a string to draw.
.proc DrawMembers
    ldy #CONTROL_FLAGS - 1
    lda [ListDefinition::ControlPointer],y
    bpl Start
    rts

    ;; The control is visible.
    Start:
    stz ListDefinition::TextColor
    stz ListDefinition::BackgroundColor
    lda ListDefinition::Count
    beq Exit
    lda ListDefinition::First
    bne PrepareFirst

    ;; There is nothing to draw.
    Exit:
    rts

    ;; The first member that shows. Its rectangle starts at the list's top.
    PrepareFirst:
    jsr LocateMember
    lda ListDefinition::Top
    sta ListDefinition::Bottom
    lda ListDefinition::View
    cmp ListDefinition::Count
    bcc CountLeft
    lda ListDefinition::Count

    ;; The number of members to draw.
    CountLeft:
    pha

    ;; The rectangle of the member. Is it to be drawn?
    NextMember:
    lda ListDefinition::Bottom
    sta ListDefinition::Top
    clc
    adc ListDefinition::MemberHeight
    sta ListDefinition::Bottom

    ; The parameter is 0 for all members. Its middle bytes are 0 for no pointer.
    lda ListDefinition::Parameter + 1
    beq CheckRoutine
    cmp ListDefinition::MemberPointer + 1
    bne Skip
    lda ListDefinition::Parameter
    cmp ListDefinition::MemberPointer
    bne Skip

    ;; Has the program a routine?
    CheckRoutine:
    ldy #LIST_CONTROL_DRAW
    lda [ListDefinition::ControlPointer],y
    bne CallRoutine
    iny
    lda [ListDefinition::ControlPointer],y
    beq DrawText

    ;; Calls the program's routine.
    CallRoutine:
    lda #0
    pha
    pha
    jsr PushRectangle
    pei (ListDefinition::MemberPointer + 2)
    pei (ListDefinition::MemberPointer)
    pei (ListDefinition::ControlHandle + 2)
    pei (ListDefinition::ControlHandle)
    ldy #LIST_CONTROL_DRAW + 1
    lda [ListDefinition::ControlPointer],y
    tax
    dey
    lda [ListDefinition::ControlPointer],y
    jsl FIRMWARE_BANK + JumpToRoutine
    pla
    plx
    bne StoreText
    tay
    bne StoreText

    ;; Goes on with the next member.
    Skip:
    brl Advance

    ;; The routine has a string to draw.
    StoreText:
    sta ListDefinition::TextPointer
    stx ListDefinition::TextPointer + 2

    ;; Draws the string, in the colors of a member that is highlighted or not.
    DrawText:
    lda ListDefinition::Left
    clc
    adc #MEMBER_TEXT_OFFSET
    pha
    lda ListDefinition::Bottom
    dec a
    dec a
    pha
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    ldx #0
    ldy #MEMBER_FLAGS
    lda [ListDefinition::MemberPointer],y
    and #MEMBER_SELECTED | MEMBER_DISABLED
    cmp #MEMBER_SELECTED
    bne ChooseColors
    inx
    inx

    ;; X is 2 for a highlighted member.
    ChooseColors:
    lda ListDefinition::NormalBackground,x
    ldy ListDefinition::NormalText,x
    jsr SetColors
    jsr EraseRectangle
    lda ListDefinition::TextPointer + 2
    and #$00FF
    pha
    pei (ListDefinition::TextPointer)
    ldx #TOOL_DRAW_C_STRING
    lda ListDefinition::StringsEnd
    bne DrawString
    ldx #TOOL_DRAW_STRING

    ;; Draws it, and dims a member that is disabled.
    DrawString:
    jsl ToolDispatcher
    ldy #MEMBER_FLAGS
    lda [ListDefinition::MemberPointer],y
    and #MEMBER_DISABLED
    beq Advance

    ; Erases every other pixel.
    lda #DimMask
    jsr UsePenMask
    jsr EraseRectangle
    lda #WholeMask
    jsr UsePenMask

    ;; The pointer to the next member.
    Advance:
    lda ListDefinition::MemberPointer
    ldy #LIST_CONTROL_MEMBER_SIZE
    clc
    adc [ListDefinition::ControlPointer],y
    bcc CountMember
    inc ListDefinition::MemberPointer + 2

    ;; One member less to draw.
    CountMember:
    sta ListDefinition::MemberPointer
    pla
    dec a
    beq UsePenMask::Exit
    pha
    jsr LoadMemberText
    jmp NextMember
.endproc

;; Has the pen draw through a mask.
;; In: A = the mask's address in this bank
.proc UsePenMask
    pea FIRMWARE_BANK >> 16
    pha
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; The mask that leaves every other pixel.
DimMask:
    .byte $55, $AA, $55, $AA, $55, $AA, $55, $AA

;; The mask that draws every pixel.
WholeMask:
    .res 8, $FF

;; Erases the rectangle at <ListDefinition::Top>, with the background's color.
.proc EraseRectangle
    jsr PushRectangle
    ldx #TOOL_ERASE_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Loads the list's colors, and keeps the port's text mode and font flags.
.proc StartListDrawing
    ldy #CONTROL_COLORS
    lda [ListDefinition::ControlPointer],y
    tax
    iny
    iny
    lda [ListDefinition::ControlPointer],y
    bne CopyColors
    txy
    bne CopyColors
    lda #FIRMWARE_BANK >> 16
    ldx #DefaultColors

    ;; The pointer to the color table.
    CopyColors:
    stx ListDefinition::TextPointer
    sta ListDefinition::TextPointer + 2
    ldy #LIST_COLORS_SIZE - 2

    ;; The next color, from the last one on.
    CopyColor:
    lda [ListDefinition::TextPointer],y
    tyx
    sta ListDefinition::FrameColor,x
    dey
    dey
    bpl CopyColor
    ldx #TOOL_PEN_NORMAL
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_TEXT_MODE
    jsl ToolDispatcher
    pla
    sta ListDefinition::TextMode
    pha
    ldx #TOOL_GET_FONT_FLAGS
    jsl ToolDispatcher
    pla
    sta ListDefinition::FontFlags
    lda #TEXT_FOREGROUND_COPY
.endproc

;; Sets the port's text mode.
;; In: A = the text mode
.proc SetTextMode
    pha
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    rts
.endproc

;; The colors of a list without a color table: the frame, the text of a normal and of a highlighted member, and the
;; background of each.
DefaultColors:
    .word 0, 0, $0F, $0F, 0

;; Keeps the port's clip region in a new region, and has the drawing be clipped to the list.
.proc KeepClip
    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    lda 1,s
    sta ListDefinition::SavedClip
    lda 3,s
    sta ListDefinition::SavedClip + 2
    ldx #TOOL_GET_CLIP
    jsl ToolDispatcher
.endproc

;; Has the drawing be clipped to the inside of the list's frame.
.proc ClipToList
    jsr ShrinkRectangle
    jsr PushRectangle
    ldx #TOOL_CLIP_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Sets the background's color and the text's, if they aren't the port's already. The text's color is the same in each
;; four bits of a word, for both widths of the screen.
;; In: A = the background's color, Y = the text's color
.proc SetColors
    cpy ListDefinition::TextColor
    bne Set
    cmp ListDefinition::BackgroundColor
    beq Exit

    ;; Sets both.
    Set:
    sty ListDefinition::TextColor
    sta ListDefinition::BackgroundColor
    pha
    ldx #TOOL_SET_SOLID_BACK_PAT
    jsl ToolDispatcher
    lda ListDefinition::TextColor
    asl a
    asl a
    asl a
    asl a
    ora ListDefinition::TextColor
    pha
    xba
    ora 1,s
    sta 1,s
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; The message for a click at the mouse's place: the list has one part.
;; Out: A = the low word of the result, X = its high word
.proc TestList
    lda #LIST_PART
    ldx #0
    rts
.endproc
