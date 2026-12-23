; retrocore: style=strict
;; The calls that set and give what an item has.

;; SetMItemID: gives an item another ID.
;; Out: A = 0, carry = clear
.proc SetMItemID
    ;; The item's ID.
    ItemNumber = $0A

    ;; The new one.
    NewNumber = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    beq Unlock
    lda NewNumber,s
    sta [ItemPointer]

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithLong
.endproc

;; SetMItem2: gives an item the title of a template. The other parts of the template aren't used.
;; Out: A = 0, carry = clear
.proc SetMItem2
    ;; The item's ID.
    ItemNumber = $0A

    ;; The reference to the template.
    Template = $0C

    ;; Its kind.
    Kind = $10

    ;; The pointer to the template.
    TemplatePointer = $EA

    jsr BeginMenuCall
    jsr LockBar
    beq TakeNewItem::Exit
    lda ItemNumber,s
    jsr FindItem
    beq TakeNewItem::Unlock
    jsr ForgetMenuImage
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #$FFFF - TITLE_KIND_MASK
    sta [ItemPointer],y
    lda Template,s
    sta TemplatePointer
    lda Template + 2,s
    sta TemplatePointer + 2
    lda Kind,s
    asl a
    tax
    jmp (TemplateKindPlaces,x)
.endproc

;; Where <TakeNewItem> starts for each kind of reference.
TemplateKindPlaces:
    .word TakeNewItem::FromPointer
    .word TakeNewItem::FromHandle
    .word TakeNewItem::FromResource

;; Takes the title from the template, and ends the call.
.proc TakeNewItem
    ;; The reference to the template.
    Template = $0C

    ;; The kind of the reference to the title.
    TitleKind = $EE

    ;; The template is a resource.
    FromResource:
    lda Template + 2,s
    tax
    lda Template,s
    ldy #RESOURCE_MENU_ITEM
    jsr LoadAndRelease
    sta SetMItem2::TemplatePointer
    stx SetMItem2::TemplatePointer + 2

    ;; The variable has a handle.
    FromHandle:
    ldy #HANDLE_BLOCK + 2
    lda [SetMItem2::TemplatePointer],y
    tax
    lda [SetMItem2::TemplatePointer]
    sta SetMItem2::TemplatePointer
    stx SetMItem2::TemplatePointer + 2

    ;; The variable has the pointer.
    FromPointer:
    ldy #ITEM_TEMPLATE_FLAGS
    lda [SetMItem2::TemplatePointer],y
    and #TITLE_KIND_MASK
    sta TitleKind
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    ora TitleKind
    sta [ItemPointer],y
    ldy #ITEM_TEMPLATE_TITLE
    lda [SetMItem2::TemplatePointer],y
    ldy #ITEM_TITLE
    sta [ItemPointer],y
    ldy #ITEM_TEMPLATE_TITLE + 2
    lda [SetMItem2::TemplatePointer],y
    ldy #ITEM_TITLE + 2
    sta [ItemPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithTwoLongs
.endproc

;; SetMItem: gives an item the title of a text, which <ParseLine> reads. What follows a backslash isn't used.
;; Out: A = 0, carry = clear
.proc SetMItem
    ;; The item's ID.
    ItemNumber = $0A

    ;; The pointer to the text.
    ItemText = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    beq Unlock
    jsr ForgetMenuImage
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #$FFFF - TITLE_KIND_MASK
    sta [ItemPointer],y
    lda ItemText,s
    sta TextPointer
    lda ItemText + 2,s
    sta TextPointer + 2

    ; X, which says if the title's length is stored, is what <ForgetMenuImage> left.
    jsr ParseLine
    ldy #ITEM_TITLE
    lda TextPointer
    sta [ItemPointer],y
    lda TextPointer + 1
    iny
    sta [ItemPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithThreeWords
.endproc

;; GetMItem: gives the reference to an item's title.
;; Out: A = 0 or <ERROR_ITEM_NOT_FOUND>, carry = set with the error
.proc GetMItem
    ;; The item's ID.
    ItemNumber = $0A

    ;; The reference.
    Result = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    bne Found
    jsr UnlockBar
    ldy #ERROR_ITEM_NOT_FOUND
    brl EndWithWordAndError

    ;; The item is there.
    Found:
    ldy #ITEM_TITLE
    lda [ItemPointer],y
    sta Result,s
    iny
    iny
    lda [ItemPointer],y
    sta Result + 2,s
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; SetMItemName2: gives an item another title, by a pointer, a handle or a resource's number.
;; Out: A = 0, carry = clear
.proc SetMItemName2
    ;; The item's ID.
    ItemNumber = $0A

    ;; The reference to the title.
    TitleReference = $0C

    ;; Its kind.
    Kind = $10

    jsr BeginMenuCall
    jsr LockBar
    beq StoreNameKind::Exit
    lda ItemNumber,s
    jsr FindItem
    beq StoreNameKind::Unlock
    jsr ForgetMenuImage
    ldy #ITEM_TITLE
    lda TitleReference,s
    sta [ItemPointer],y
    iny
    iny
    lda TitleReference + 2,s
    sta [ItemPointer],y
    lda Kind,s
    asl a
    tax
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #$FFFF - TITLE_KIND_MASK
    jmp (NameKindPlaces,x)
.endproc

;; Where <StoreNameKind> starts for each kind of reference.
NameKindPlaces:
    .word StoreNameKind::IsPointer
    .word StoreNameKind::IsHandle
    .word StoreNameKind::IsResource

;; Stores the item's flags with the kind of the title, and ends the call.
.proc StoreNameKind
    ;; The title is a resource.
    IsResource:
    ora #TITLE_KIND_RESOURCE
    bra IsPointer

    ;; It has a handle.
    IsHandle:
    ora #TITLE_KIND_HANDLE

    ;; The kind is in the flags.
    IsPointer:
    sta [ItemPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithTwoLongs
.endproc

;; SetMItemName: gives an item another title, by its pointer.
;; Out: A = 0, carry = clear
.proc SetMItemName
    ;; The item's ID.
    ItemNumber = $0A

    ;; The pointer to the title.
    TitleReference = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    beq Unlock
    jsr ForgetMenuImage
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #$FFFF - TITLE_KIND_MASK
    sta [ItemPointer],y
    ldy #ITEM_TITLE
    lda TitleReference,s
    sta [ItemPointer],y
    iny
    iny
    lda TitleReference + 2,s
    sta [ItemPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithThreeWords
.endproc

;; EnableMItem: has the user be able to choose an item.
;; Out: A = 0, carry = clear
.proc EnableMItem
    ;; The item's ID, with a word on the stack.
    ItemNumber = $0C

    jsr BeginMenuCall
    lda #$FFFF - ITEM_FLAG_DISABLED

    ;; Has <SetMItemFlag> set or clear the bit.
    ChangeFlag:
    pha
    lda ItemNumber,s
    pha
    ldx #TOOL_SET_M_ITEM_FLAG
    jsl ToolDispatcher
    brl EndWithWord
.endproc

;; DisableMItem: has the user not be able to choose an item.
;; Out: A = 0, carry = clear
.proc DisableMItem
    jsr BeginMenuCall
    lda #ITEM_FLAG_DISABLED
    bra EnableMItem::ChangeFlag
.endproc

;; SetMItemStyle: sets the style of an item's text.
;; Out: A = 0, carry = clear
.proc SetMItemStyle
    ;; The style as flags.
    Flags = $01

    ;; The style, and with a word on the stack the item's ID.
    NewStyle = $0C

    jsr BeginMenuCall
    pea $FFFF - ITEM_FLAG_MORE_STYLE - ITEM_FLAG_STYLE
    lda NewStyle,s
    pha
    ldx #TOOL_SET_M_ITEM_FLAG
    jsl ToolDispatcher
    lda NewStyle,s
    tax
    and #ITEM_FLAG_STYLE
    pha
    txa
    xba
    and #ITEM_FLAG_MORE_STYLE
    ora Flags,s
    sta Flags,s
    lda NewStyle,s
    pha
    ldx #TOOL_SET_M_ITEM_FLAG
    jsl ToolDispatcher
    brl EndWithLong
.endproc

;; GetMItemStyle: gives the style of an item's text.
;; Out: A = 0, carry = clear
.proc GetMItemStyle
    ;; The item's ID.
    ItemNumber = $0A

    ;; The style.
    Result = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    beq Unlock
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    tax
    and #ITEM_FLAG_STYLE
    sta Result,s
    txa
    and #ITEM_FLAG_MORE_STYLE
    xba
    ora Result,s
    sta Result,s

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; SetMItemFlag: sets or clears bits of an item's flags.
;; Out: A = 0, carry = clear
.proc SetMItemFlag
    ;; The item's ID.
    ItemNumber = $0A

    ;; The bits to set, or with bit 15 the bits to keep.
    NewFlags = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    beq Unlock
    jsr ForgetMenuImage
    ldy #ITEM_FLAGS
    lda NewFlags,s
    bmi KeepBits
    ora [ItemPointer],y
    bra StoreFlags

    ;; The others are cleared.
    KeepBits:
    and [ItemPointer],y

    ;; Stores the flags.
    StoreFlags:
    sta [ItemPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithLong
.endproc

;; CheckMItem: gives an item a check mark, or takes its mark away. <SetMItemMark> does the rest.
;; Out: A = 0, carry = clear
.proc CheckMItem
    ;; Not 0 for a check mark.
    IsChecked = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq SetMItemMark::Exit
    lda IsChecked,s
    beq SetMItemMark::StoreMark
    lda #STANDARD_CHECK_MARK
    sta IsChecked,s
    bra SetMItemMark::StoreMark
.endproc

;; SetMItemMark: sets the character before an item, or 0 for none.
;; Out: A = 0, carry = clear
.proc SetMItemMark
    ;; The item's ID.
    ItemNumber = $0A

    ;; The character.
    NewMark = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit

    ;; Stores it in the item's record.
    StoreMark:
    lda ItemNumber,s
    jsr FindItem
    beq Unlock
    jsr ForgetMenuImage
    ldy #ITEM_MARK
    lda [ItemPointer],y
    and #$FF00
    ora NewMark,s
    sta [ItemPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithLong
.endproc

;; GetMItemMark: gives the character before an item, or 0.
;; Out: A = 0, carry = clear
.proc GetMItemMark
    ;; The item's ID.
    ItemNumber = $0A

    ;; The character.
    Result = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    beq Unlock
    ldy #ITEM_MARK
    lda [ItemPointer],y
    and #$00FF
    sta Result,s

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; GetMItemFlag: gives an item's flags.
;; Out: A = 0, carry = clear
.proc GetMItemFlag
    ;; The item's ID.
    ItemNumber = $0A

    ;; The flags.
    Result = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    beq Unlock
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    sta Result,s

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; SetMItemBlink: sets how many times an item blinks when it is chosen.
;; Out: A = 0, carry = clear
.proc SetMItemBlink
    ;; The number.
    Times = $0A

    jsr BeginMenuCall
    lda Times,s
    sta BlinkCount
    brl EndWithWord
.endproc
