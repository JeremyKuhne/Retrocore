; retrocore: style=strict
;; The calls for a menu of the font families.

;; FixFontMenu: adds the names of the font families to a menu, in the order of the alphabet, and keeps the families'
;; numbers in that order.
;;
;; The error of NewHandle is lost, a bug of Apple's: <UnlockArea> stores another number in X.
;; Out: A = 0, or $24 for an error, carry = set for an error
.proc FixFontMenu
    ;; <CHOOSE_BASE> for base families only.
    Choose = $09

    ;; The number of the first item to add.
    FirstNumber = $0B

    ;; The menu's number.
    MenuNumber = $0D

    ;; The menu's number.
    MenuToFix = $A0

    ;; The families to do.
    Left = $A2

    phd
    tcd
    jsr LockArea
    jsr MakeMembers
    bcc AddItems
    jsr UnlockArea
    jmp FailWithThreeWords

    ;; The families are sorted.
    AddItems:
    jsr LockMembers
    lda MenuNumber,s
    sta MenuToFix
    lda FirstNumber,s
    sta FirstItem
    ldy #AREA_ITEM_NUMBER
    sta [Area],y
    ldy #AREA_FAMILY_COUNT
    lda [Area],y
    sta Left

    ;; Adds an item for the next family, at the end of the menu.
    AddItem:
    ldx Area + 2
    lda Area
    clc
    adc #AREA_MENU_ITEM
    bcc HasPointer
    inx

    ;; The pointer to the item is right.
    HasPointer:
    phx
    pha
    pea $FFFF
    pei (MenuToFix)
    ldx #TOOL_INSERT_M_ITEM
    jsl ToolDispatcher
    ldy #MEMBER_TEXT + 2
    lda [MembersPointer],y
    pha
    lda [MembersPointer]
    pha
    ldy #AREA_ITEM_NUMBER
    lda [Area],y
    pha
    ldx #TOOL_SET_M_ITEM_NAME
    jsl ToolDispatcher
    jsr NextMember
    ldy #AREA_ITEM_NUMBER
    lda [Area],y
    inc a
    sta [Area],y
    dec Left
    bne AddItem

    ; The block of a former call goes.
    lda HasMenu
    beq KeepNumbers
    pei (MenuHandle + 2)
    pei (MenuHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; The block of the members becomes the one of the families' numbers.
    KeepNumbers:
    lda MembersHandle
    sta MenuHandle
    lda MembersHandle + 2
    sta MenuHandle + 2
    jsr LockMembers
    jsr LockMenu
    ldy #AREA_FAMILY_COUNT
    lda [Area],y
    sta Left

    ;; Moves the number of the next family to its place.
    KeepNumber:
    ldy #MEMBER_FAMILY
    lda [MembersPointer],y
    sta [MenuPointer]
    jsr NextMember
    jsr NextMenuNumber
    dec Left
    bne KeepNumber
    jsr UnlockMembers
    pea 0
    ldy #AREA_FAMILY_COUNT
    lda [Area],y
    asl a
    pha
    sta MenuSize
    pei (MembersHandle + 2)
    pei (MembersHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    inc HasMenu
    jsr UnlockArea
    jmp EndWithThreeWords
.endproc

;; ItemID2FamNum: puts the number of the family of an item in the font menu in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc ItemID2FamNum
    ;; The item's number.
    Item = $09

    ;; The family's number.
    Result = $0B

    phd
    tcd
    lda HasMenu
    bne Find
    ldx #ERROR_NO_MENU

    ;; Ends with an error.
    Fail:
    ldy #2
    jml EndCallWithPage

    ;; There is a menu.
    Find:
    jsr LockMenu
    sec
    lda Item,s
    sbc FirstItem
    asl a
    tay
    cpy MenuSize
    bcc Found
    jsr UnlockMenu
    ldx #ERROR_FAMILY_NOT_FOUND
    bra Fail

    ;; The item is one of the menu's.
    Found:
    lda [MenuPointer],y
    sta Result,s
    jsr UnlockMenu
    ldy #2
    jml EndCallWithoutError
.endproc

;; FamNum2ItemID: puts the number of a family's item in the font menu in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc FamNum2ItemID
    ;; The family's number.
    Number = $09

    ;; The item's number.
    Result = $0B

    phd
    tcd
    lda HasMenu
    bne Find
    ldx #ERROR_NO_MENU

    ;; Ends with an error.
    Fail:
    ldy #2
    jml EndCallWithPage

    ;; There is a menu.
    Find:
    jsr LockMenu
    ldy #0

    ;; Is it the next item's?
    Compare:
    lda [MenuPointer],y
    cmp Number,s
    beq Found
    iny
    iny
    cpy MenuSize
    bcc Compare
    jsr UnlockMenu
    ldx #ERROR_FAMILY_NOT_FOUND
    bra Fail

    ;; Its place gives the item's number.
    Found:
    tya
    lsr a
    clc
    adc FirstItem
    sta Result,s
    jsr UnlockMenu
    ldy #2
    jml EndCallWithoutError
.endproc
