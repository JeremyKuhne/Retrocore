; retrocore: style=strict
;; The calls that set and give what a menu bar and a menu have.

;; GetSysBar: gives the handle of the system menu bar.
;; Out: A = 0, carry = clear
.proc GetSysBar
    ;; The handle.
    Result = $0A

    jsr BeginMenuCall
    lda SystemBar
    sta Result,s
    lda SystemBar + 2
    sta Result + 2,s
    brl EndWithNone
.endproc

;; SetSysBar: has another menu bar be the system menu bar.
;;
;; The current menu bar stays as it is. Volume 1 of the *Toolbox Reference* says that it changes too, and volume 3
;; corrects that.
;; Out: A = 0, carry = clear
.proc SetSysBar
    ;; The menu bar's handle.
    BarReference = $0A

    jsr BeginMenuCall
    lda BarReference,s
    sta SystemBar
    lda BarReference + 2,s
    sta SystemBar + 2
    brl EndWithLong
.endproc

;; SetMenuBar: has a menu bar be the current one, or the system menu bar for 0.
;; Out: A = 0, carry = clear
.proc SetMenuBar
    jsr BeginMenuCall
    jsr TakeBarParameter
    brl EndWithLong
.endproc

;; GetMenuBar: gives the handle of the current menu bar.
;; Out: A = 0, carry = clear
.proc GetMenuBar
    ;; The handle.
    Result = $0A

    jsr BeginMenuCall
    lda BarHandle
    sta Result,s
    lda BarHandle + 2
    sta Result + 2,s
    brl EndWithNone
.endproc

;; CountMItems: gives the number of items in a menu. The result for no such menu isn't what the call stored first.
;; Out: A = 0, carry = clear
.proc CountMItems
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The number.
    Result = $0C

    ;; The number so far.
    ItemCount = $EA

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda #$FFFF
    sta Result,s
    lda MenuNumber,s
    jsr FindMenu
    beq StoreCount
    stz ItemCount
    jsr FirstItem
    beq StoreCount

    ;; Counts an item.
    CountItem:
    inc ItemCount
    jsr NextItem
    bne CountItem

    ;; Stores the number. Without the menu it is what the word had before.
    StoreCount:
    lda ItemCount
    sta Result,s
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; SetBarColors: changes the menu bar's color table. A value with bit 15 leaves its word. A bar without a table keeps
;; the standard colors.
;; Out: A = 0, carry = clear
.proc SetBarColors
    ;; The outline's color.
    NewOutline = $0A

    ;; The colors of what is selected.
    NewSelected = $0C

    ;; Those of what isn't.
    NewNormal = $0E

    ;; The pointer to the color table.
    ColorPointer = $EA

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    ldy #MENU_BAR_COLORS
    lda [BarPointer],y
    iny
    iny
    ora [BarPointer],y
    beq Unlock
    jsr ForgetAllImages
    jsr TakeBarColors
    ldy #0
    lda NewNormal,s
    bmi CheckSelected
    sta [ColorPointer],y

    ;; Is the second word to be changed?
    CheckSelected:
    iny
    iny
    lda NewSelected,s
    bmi CheckOutline
    sta [ColorPointer],y

    ;; Is the third one?
    CheckOutline:
    iny
    iny
    lda NewOutline,s
    bmi Unlock
    sta [ColorPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithThreeWords
.endproc

;; GetBarColors: gives the menu bar's colors.
;; Out: A = 0, carry = clear
.proc GetBarColors
    ;; The colors, those of what is selected in the high byte.
    ResultColors = $0A

    ;; The outline's color.
    ResultOutline = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    jsr TakeBarColors
    lda OutlineColors
    sta ResultOutline,s
    lda SelectedColors
    xba
    ora NormalColors
    sta ResultColors,s
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithNone
.endproc

;; SetMTitleStart: sets the columns before the first title.
;; Out: A = 0, carry = clear
.proc SetMTitleStart
    ;; The columns, up to 127.
    Columns = $0A

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    ldy #MENU_BAR_TITLE_START
    lda [BarPointer],y
    and #$FF80
    ora Columns,s
    sta [BarPointer],y
    jsr DisposeAllCaches
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; GetMTitleStart: gives the columns before the first title.
;; Out: A = 0, carry = clear
.proc GetMTitleStart
    ;; The columns.
    Result = $0A

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    ldy #MENU_BAR_TITLE_START
    lda [BarPointer],y
    and #TITLE_START_MASK
    sta Result,s
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithNone
.endproc

;; GetMHandle: gives a menu's handle, or 0.
;; Out: A = 0, carry = clear
.proc GetMHandle
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The handle.
    Result = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    lda MenuHandle
    sta Result,s
    lda MenuHandle + 2
    sta Result + 2,s
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; SetMenuID: gives a menu another ID.
;; Out: A = 0, carry = clear
.proc SetMenuID
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The new one.
    NewNumber = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    lda NewNumber,s
    sta [MenuPointer]

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithLong
.endproc

;; SetMTitleWidth: sets the width of a menu's title.
;; Out: A = 0, carry = clear
.proc SetMTitleWidth
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The width.
    NewWidth = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    ldy #MENU_TITLE_WIDTH
    lda NewWidth,s
    sta [MenuPointer],y
    jsr DisposeAllCaches

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithLong
.endproc

;; GetMTitleWidth: gives the width of a menu's title.
;; Out: A = 0, carry = clear
.proc GetMTitleWidth
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The width.
    Result = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    ldy #MENU_TITLE_WIDTH
    lda [MenuPointer],y
    sta Result,s

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; SetMenuFlag: sets or clears bits of a menu's flags.
;; Out: A = 0, carry = clear
.proc SetMenuFlag
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The bits to set, or with bit 15 the bits to keep.
    NewFlags = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    jsr ForgetMenuImage
    ldy #MENU_FLAGS
    lda NewFlags,s
    bmi KeepBits
    ora [MenuPointer],y
    bra StoreFlags

    ;; The others are cleared.
    KeepBits:
    and [MenuPointer],y

    ;; Stores the flags.
    StoreFlags:
    sta [MenuPointer],y

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithLong
.endproc

;; GetMenuFlag: gives a menu's flags.
;; Out: A = 0, carry = clear
.proc GetMenuFlag
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The flags.
    Result = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    sta Result,s

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; SetMenuTitle2: gives a menu another title, by a pointer, a handle or a resource's number.
;; Out: A = 0, carry = clear
.proc SetMenuTitle2
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The reference to the title.
    TitleReference = $0C

    ;; Its kind.
    Kind = $10

    jsr BeginMenuCall
    jsr LockBar
    beq StoreTitleKind::Exit
    lda MenuNumber,s
    jsr FindMenu
    beq StoreTitleKind::Unlock
    ldy #MENU_TITLE
    lda TitleReference,s
    sta [MenuPointer],y
    iny
    iny
    lda TitleReference + 2,s
    sta [MenuPointer],y
    lda Kind,s
    asl a
    tax
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #$FFFF - TITLE_KIND_MASK
    jmp (TitleKindPlaces,x)
.endproc

;; Where <StoreTitleKind> starts for each kind of reference.
TitleKindPlaces:
    .word StoreTitleKind::IsPointer
    .word StoreTitleKind::IsHandle
    .word StoreTitleKind::IsResource

;; Stores the menu's flags with the kind of the title, finds the title's width, and ends the call.
.proc StoreTitleKind
    ;; The title is a resource.
    IsResource:
    ora #TITLE_KIND_RESOURCE
    bra IsPointer

    ;; It has a handle.
    IsHandle:
    ora #TITLE_KIND_HANDLE
    bra IsPointer

    ;; The kind is in the flags.
    IsPointer:
    ldy #MENU_FLAGS
    sta [MenuPointer],y
    pha
    jsr LoadMenuTitle
    phx
    pha
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    pla
    ldy #MENU_TITLE_WIDTH
    sta [MenuPointer],y
    jsr DisposeAllCaches

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithTwoLongs
.endproc

;; SetMenuTitle: gives a menu another title, by its pointer.
;; Out: A = 0, carry = clear
.proc SetMenuTitle
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The pointer to the title.
    TitleReference = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #$FFFF - TITLE_KIND_MASK
    sta [MenuPointer],y
    ldy #MENU_TITLE
    lda TitleReference,s
    sta [MenuPointer],y
    tax
    iny
    iny
    lda TitleReference + 2,s
    sta [MenuPointer],y
    pha
    pha
    phx
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    pla
    ldy #MENU_TITLE_WIDTH
    sta [MenuPointer],y
    jsr DisposeAllCaches

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithThreeWords
.endproc

;; GetMenuTitle: gives the reference to a menu's title.
;; Out: A = 0, carry = clear
.proc GetMenuTitle
    ;; The menu's ID.
    MenuNumber = $0A

    ;; The reference.
    Result = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    ldy #MENU_TITLE
    lda [MenuPointer],y
    sta Result,s
    iny
    iny
    lda [MenuPointer],y
    sta Result + 2,s

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithWord
.endproc

;; Finds an item in the menus of the menu bar.
;; In: A = its ID
;; Out: ItemPointer = the item, zero = set if there is none
.proc FindItem
    ;; The ID.
    ItemNumber = $EA

    sta ItemNumber
    jsr FindFirstMenu
    beq Exit

    ;; Is it in this menu?
    CheckMenu:
    jsr LookForItem
    bne Exit
    jsr NextMenu
    bne CheckMenu

    ;; Returns.
    Exit:
    rts
.endproc

;; Finds an item in one menu, in <LookForItem>.
;; In: A = its ID, 0 for the first, $FFFF for the last
.proc FindItemInMenu
    sta FindItem::ItemNumber
.endproc

;; Looks for the item in the menu.
;; Out: ItemPointer = the item, zero = set if there is none
.proc LookForItem
    jsr FirstItem
    bne CheckItem
    rts

    ;; Is it this one?
    CheckItem:
    lda FindItem::ItemNumber
    beq Found
    cmp #$FFFF
    beq CheckLast
    cmp [ItemPointer]
    bne GoOn
    bra Found

    ;; Is it the last one?
    CheckLast:
    ldy #ITEM_RECORD_SIZE + ITEM_ID
    lda [ItemPointer],y
    bne GoOn

    ;; It is.
    Found:
    lda #1
    rts

    ;; It isn't: goes on.
    GoOn:
    jsr NextItem
    bne CheckItem
    rts
.endproc
