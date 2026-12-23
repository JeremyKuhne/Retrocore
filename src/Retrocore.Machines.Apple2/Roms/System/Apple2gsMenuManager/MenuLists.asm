; retrocore: style=strict
;; The calls that find the sizes of a menu bar and its menus, and that insert and delete menus and items.

;; FixMenuBar: finds the sizes of all menus and titles that have none, and the height of the bar.
;; Out: A = 0, carry = clear
.proc FixMenuBar
    ;; The title's width.
    Width = $01

    ;; The bar's height, for the caller.
    Result = $0A

    ;; The pointer to the title.
    TitlePointer = $EA

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    jsr UseBarPort
    jsr FindFirstMenu
    beq CheckHeight

    ;; Has the title a width?
    CheckTitle:
    ldy #MENU_TITLE_WIDTH
    lda [MenuPointer],y
    bne SizeIt
    pha
    jsr LoadMenuTitle
    stx TitlePointer + 2
    sta TitlePointer
    lda [TitlePointer]
    cmp #TITLE_LOGO_READY
    beq IsLogo
    cmp #TITLE_LOGO
    bne IsText

    ;; It is the apple.
    IsLogo:
    lda #LOGO_TITLE_WIDTH
    sta Width,s
    bra StoreWidth

    ;; It is a text.
    IsText:
    lda TitlePointer + 2
    pha
    lda TitlePointer
    pha
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher

    ;; Stores the width.
    StoreWidth:
    pla
    ldy #MENU_TITLE_WIDTH
    sta [MenuPointer],y

    ;; Has <CalcMenuSize> find what is 0 of the menu's size.
    SizeIt:
    lda #$FFFF
    pha
    pha
    lda [MenuPointer]
    pha
    ldx #TOOL_CALC_MENU_SIZE
    jsl ToolDispatcher
    jsr NextMenu
    bne CheckTitle

    ;; Has the bar a bottom?
    CheckHeight:
    ldy #MENU_BAR_BOTTOM
    lda [BarPointer],y
    bne GiveHeight
    ldy #MENU_BAR_TOP
    lda [BarPointer],y
    sec
    adc ItemHeight
    ldy #MENU_BAR_BOTTOM
    sta [BarPointer],y

    ;; Gives the height.
    GiveHeight:
    ldy #MENU_BAR_TOP
    sec
    sbc [BarPointer],y
    sta Result,s
    jsr RestoreMenuPort
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithNone
.endproc

;; CalcMenuSize: sets a menu's width and height, or finds them for 0. $FFFF leaves what the menu has, and finds it if
;; that is 0.
;; Out: A = 0, carry = clear
.proc CalcMenuSize
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The height.
    NewHeight = $0C

    ;; The width.
    NewWidth = $0E

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    jsr UseBarPort
    lda MenuNumber,s
    jsr FindMenu
    beq Finish
    jsr DisposeMenuCache
    ldy #MENU_WIDTH
    lda NewWidth,s
    bpl HasWidth
    lda [MenuPointer],y

    ;; A has the width.
    HasWidth:
    sta [MenuPointer],y
    tax
    iny
    iny
    lda NewHeight,s
    bpl HasHeight
    lda [MenuPointer],y

    ;; A has the height.
    HasHeight:
    sta [MenuPointer],y
    beq FindSize
    txa
    bne Finish

    ;; Asks the definition procedure.
    FindSize:
    ldx #MENU_MESSAGE_SIZE
    jsr SendMenuMessage

    ;; Has the old port again.
    Finish:
    jsr RestoreMenuPort
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithThreeWords
.endproc

;; Pushes the pointer to the mouse's place, under the return address.
.proc PushMouse
    lda #PointLine
    bra PushItemRectangle::Push
.endproc

;; Pushes the pointer to the rectangle of the menu that is shown.
.proc PushMenuRectangle
    lda #MenuTop
    bra PushItemRectangle::Push
.endproc

;; Pushes the pointer to the record of the port's pixels.
.proc PushScreenRecord
    lda #ScreenRecord
    bra PushItemRectangle::Push
.endproc

;; Pushes the pointer to the item's rectangle.
.proc PushItemRectangle
    lda #ItemTop

    ;; A has the place in the direct page.
    Push:
    brl PushVariable
.endproc

;; InsertMItem2: inserts an item from a template into a menu.
;; Out: A = 0, carry = clear
.proc InsertMItem2
    ;; The reference to the template.
    Template = $0E

    ;; The kind of the reference.
    Kind = $12

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    jsr OpenItemGap
    bcs Unlock
    lda Template,s
    sta SourcePointer
    lda Template + 2,s
    sta SourcePointer + 2
    lda Kind,s
    ldy StringPointer
    jsr CopyItem
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    inc a
    sta [MenuPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithFiveWords
.endproc

;; InsertMItem: inserts an item from a text, which <ParseLine> reads, into a menu.
;;
;; The text starts with two characters that aren't part of the title, as in the text of <NewMenu>.
;; Out: A = 0, carry = clear
.proc InsertMItem
    ;; The pointer to the text.
    ItemText = $0E

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    jsr OpenItemGap
    bcs Unlock
    lda ItemText,s
    sta TextPointer
    lda ItemText + 2,s
    sta TextPointer + 2
    ldx #1
    jsr AddParsedItem

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithTwoLongs
.endproc

;; Makes room for an item in a menu for <InsertMItem> and <InsertMItem2>, whose parameters it uses.
;; Out: ItemPointer = the place, StringPointer = the place in the record, carry = set if there is no such menu or
;;   item, or no room
.proc OpenItemGap
    ;; The menu's ID, 0 for the first.
    MenuNumber = $0C

    ;; The ID of the item before the place, 0 for the start, $FFFF for the end.
    InsertAfter = $0E

    ;; The same with a word on the stack.
    InsertAfterBelow = $10

    ;; The number of bytes, and then the size of the record.
    AddedBytes = $EA

    lda MenuNumber,s
    jsr FindMenu
    beq Failed
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    bne FindPlace
    lda InsertAfter,s
    cmp #0
    beq AtStart
    cmp #$FFFF
    bne Failed

    ;; The menu has no items.
    AtStart:
    lda #0
    sta InsertAfter,s
    bra MakeRoom

    ;; Is there such an item?
    FindPlace:
    lda InsertAfter,s
    jsr FindItemInMenu
    beq Failed

    ;; Has the record be larger.
    MakeRoom:
    ldx MenuHandle + 2
    lda MenuHandle
    ldy #ITEM_RECORD_SIZE
    jsr ChangeRecordSize
    bcs Failed
    jsr DisposeMenuCache
    pei (AddedBytes)
    lda InsertAfterBelow,s
    jsr FindItemInMenu
    pla
    sta AddedBytes
    lda InsertAfter,s
    beq HasPlace
    jsr NextItem

    ;; <ItemPointer> has the place.
    HasPlace:
    lda ItemPointer
    sec
    sbc MenuPointer
    sta StringPointer
    lda ItemPointer
    ldx ItemPointer + 2
    ldy #ITEM_RECORD_SIZE
    jsr OpenGap
    clc
    rts

    ;; The item can't be inserted.
    Failed:
    sec
    rts
.endproc

;; InsertMenu: inserts a menu into the menu bar. A menu in a window has no cache.
;; Out: A = 0, carry = clear
.proc InsertMenu
    ;; The ID of the menu before the place, or 0.
    InsertAfter = $0A

    ;; The menu's handle.
    NewMenuHandle = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda InsertAfter,s
    beq MakeRoom
    jsr FindMenu
    beq Unlock

    ;; Has the record be larger.
    MakeRoom:
    ldx BarHandle + 2
    lda BarHandle
    ldy #4
    jsr ChangeRecordSize
    bcs Unlock
    lda NewMenuHandle,s
    sta MenuHandle
    lda NewMenuHandle + 2,s
    sta MenuHandle + 2
    jsr LockMenu
    jsr LoadMenuPointer
    ldy #MENU_BAR_PORT + 2
    lda [BarPointer],y
    bpl CheckPlace
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #$FFFF - MENU_FLAG_CACHED
    sta [MenuPointer],y

    ;; Is the place the start?
    CheckPlace:
    lda InsertAfter,s
    bne HasPlace
    lda #MENU_BAR_MENUS
    sta ListPlace

    ;; <ListPlace> has the place in the record.
    HasPlace:
    ldx BarPointer + 2
    lda BarPointer
    clc
    adc ListPlace
    bcc OpenRoom
    inx

    ;; A and X have the pointer to it.
    OpenRoom:
    ldy ListPlace
    sty StringPointer
    ldy #4
    jsr OpenGap
    lda NewMenuHandle,s
    sta [SourcePointer]
    ldy #2
    lda NewMenuHandle + 2,s
    sta [SourcePointer],y
    jsr DisposeAllCaches

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithThreeWords
.endproc

;; DeleteMItem: takes an item out of its menu. A pop-up menu that has the item in its box is drawn without it.
;; Out: A = 0, carry = clear
.proc DeleteMItem
    ;; The item's ID.
    ItemNumber = $0A

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda ItemNumber,s
    jsr FindItem
    beq Unlock

    ;; Has the next item take the place of this one.
    MoveItem:
    ldy #ITEM_RECORD_SIZE + 10
    ldx #ITEM_RECORD_SIZE - 2

    ;; Moves a word of it.
    MoveWord:
    lda [ItemPointer],y
    phy
    txy
    sta [ItemPointer],y
    ply
    dey
    dey
    dex
    dex
    bpl MoveWord
    jsr NextItem
    bne MoveItem
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    dec a
    sta [MenuPointer],y
    ldx MenuHandle + 2
    lda MenuHandle

    ; The record gets 10 bytes smaller, not 12.
    ldy #$FFFF - 9
    jsr ChangeRecordSize
    jsr DisposeMenuCache
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_POP_UP
    beq Unlock
    ldy #MENU_BAR_PROCEDURE + 2
    lda [BarPointer],y
    bpl Unlock
    ldy #MENU_BAR_VALUE
    lda [BarPointer],y
    cmp ItemNumber,s
    bne Unlock
    ldy #MENU_BAR_PORT + 2
    lda [BarPointer],y
    pha
    dey
    dey
    lda [BarPointer],y
    pha
    ldx #TOOL_START_DRAWING
    jsl ToolDispatcher
    pea 0

    ; Has no item be chosen, which has <ShowNewValue> draw the box.
    pei (BarHandle + 2)
    pei (BarHandle)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    lda #0
    pha
    pha
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; DeleteMenu: takes a menu out of the menu bar. The menu itself stays.
;; Out: A = 0, carry = clear
.proc DeleteMenu
    ;; The menu's ID.
    MenuNumber = $0A

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    jsr DisposeMenuCache

    ;; Has the next menu's handle take the place of this one.
    MoveHandle:
    jsr NextMenu
    lda ListPlace
    sec
    sbc #8
    tay
    lda MenuHandle
    sta [BarPointer],y
    lda MenuHandle + 2
    iny
    iny
    sta [BarPointer],y
    ora MenuHandle
    bne MoveHandle
    ldx BarHandle + 2
    lda BarHandle
    ldy #$FFFF - 3
    jsr ChangeRecordSize
    jsr DisposeAllCaches

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; Changes the size of a menu's or a menu bar's record, which isn't locked for that. The variable with the bytes to add
;; has the new size then.
;; In: A = the low word of its handle, X = its high word, Y = the bytes to add
;; Out: carry = set if there is no room
.proc ChangeRecordSize
    sta StringPointer
    stx StringPointer + 2
    sty OpenItemGap::AddedBytes
    pha
    pha
    phx
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    jsr UnlockBar
    pla
    clc
    adc OpenItemGap::AddedBytes
    sta OpenItemGap::AddedBytes
    pha
    pei (StringPointer + 2)
    pei (StringPointer)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    php
    jsr LockBar
    jsr LoadMenuPointer
    plp
    rts
.endproc

;; Moves the end of a record up, and has the gap be 0.
;; In: A = the low word of the pointer to the place, X = its high word, Y = the bytes, StringPointer = the place in
;;   the record
.proc OpenGap
    ;; The bytes of the gap.
    GapBytes = $EC

    sta SourcePointer
    stx SourcePointer + 2
    sty GapBytes
    lda OpenItemGap::AddedBytes
    sec
    sbc StringPointer
    dec a
    dec a
    tax
    sbc GapBytes
    tay

    ;; Moves a word.
    MoveWord:
    lda [SourcePointer],y
    phy
    txy
    sta [SourcePointer],y
    ply
    lda #0
    sta [SourcePointer],y
    dex
    dex
    dey
    dey
    bpl MoveWord
    rts
.endproc
