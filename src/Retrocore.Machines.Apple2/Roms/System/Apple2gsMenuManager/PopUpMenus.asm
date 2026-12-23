; retrocore: style=strict
;; The call for a pop-up menu, and the routines that keep a menu in the part of the screen that it may use.

;; PopUpMenuSelect: shows a pop-up menu with the current item at its place, and follows the mouse in it.
;; Out: A = 0, carry = clear
.proc PopUpMenuSelect
    ;; The menu's handle.
    Subject = $0A

    ;; <POP_UP_TYPE_2>, with a word on the stack.
    Flags = $10

    ;; The top of the current item, on the screen.
    CurrentTop = $12

    ;; The left side of the menu, on the screen.
    CurrentLeft = $14

    ;; The ID of the current item, or 0.
    Selection = $16

    ;; The ID of the item that was chosen, or 0.
    Result = $18

    jsr BeginMenuCall
    jsr LockBar
    jsr KeepMenuColors
    jsr TakeBarColors
    lda Subject,s
    sta MenuHandle
    lda Subject + 2,s
    sta MenuHandle + 2
    jsr LockMenu
    jsr LoadMenuPointer
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    pha
    ora #MENU_FLAG_POP_UP
    and #$FFFF - MENU_FLAG_CACHED
    sta [MenuPointer],y
    jsr TakeDrawingLimits
    jsr FirstItem

    ;; Is it this item?
    CheckItem:
    beq NotFound
    inc ChosenNumber
    cmp Selection,s
    beq HasItem
    jsr NextItem
    bra CheckItem

    ;; There is none.
    NotFound:
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    bne TakeFirst
    lda #1
    sta MenuLeft
    dec a
    sta MenuRight
    brl IsEmpty

    ;; The first item is the current one.
    TakeFirst:
    lda #1
    sta ChosenNumber

    ;; Its number is there: finds the menu's rectangle.
    HasItem:
    ldx #MENU_MESSAGE_SIZE
    jsr SendMenuMessage
    lda CurrentTop,s
    dec a
    sta MenuTop
    lda CurrentLeft,s
    sta MenuLeft
    ldy #MENU_WIDTH
    clc
    adc [MenuPointer],y
    sta MenuRight
    ldy #MENU_HEIGHT
    lda [MenuPointer],y
    clc
    adc MenuTop
    inc a
    sta MenuBottom
    lda Flags,s
    and #POP_UP_TYPE_2
    sta SpaceTop
    lda ChosenNumber
    jsr MoveMenuUp
    lda ChosenNumber
    cmp #1
    beq CheckBottom
    jsr LimitMenuTop

    ;; Is the last item, or the one before it, the current one?
    CheckBottom:
    lda ChosenNumber
    cmp LastShown
    beq CheckSides
    inc a
    cmp LastShown
    bne LimitBottom
    lda SpaceTop
    beq CheckSides

    ;; Has the menu end in the limits.
    LimitBottom:
    jsr LimitMenuBottom

    ;; Has the sides be in the limits, first the right one if they don't start at 0.
    CheckSides:
    lda LimitLeft
    bne RightFirst
    ldx LimitLeft
    lda LimitRight
    jsr LimitMenuLeft
    jsr LimitMenuRight
    bra CheckSpace

    ;; Then the left one.
    RightFirst:
    ldx LimitLeft
    lda LimitRight
    jsr LimitMenuRight
    ldx LimitLeft
    lda LimitRight
    jsr LimitMenuLeft

    ;; May the menu have white space?
    CheckSpace:
    lda SpaceTop
    beq Show
    jsr GrowIntoSpace

    ;; Shows the menu without its items.
    Show:
    inc JustDraws
    jsr KeepPortPart
    jsr ShowMenuImage
    dec JustDraws

    ; The items start without the white space, and the grown menu is the limit for growing.
    lda MenuTop
    inc a
    pha
    lda MenuBottom
    dec a
    pha
    lda SpaceBottom
    bne SpaceBelow
    lda MenuTop
    clc
    adc SpaceTop
    sta MenuTop
    bra HasSpace

    ;; The space is at the bottom.
    SpaceBelow:
    lda MenuBottom
    sec
    sbc SpaceTop
    sta MenuBottom

    ;; Stores the limits.
    HasSpace:
    pla
    sta SpaceBottom
    pla
    sta SpaceTop
    jsr DrawMenuItems
    bra Track

    ;; Nothing is shown for a menu without items.
    IsEmpty:
    jsr KeepPortPart

    ;; Follows the mouse.
    Track:
    jsr TrackPopUpMenu
    jsr RestorePortPart
    lda ShownItem
    beq HasResult
    lda [ItemPointer]

    ;; A has the item's ID, or 0.
    HasResult:
    sta Result,s
    inc ShownItem
    jsr CloseMenu
    ldy #MENU_FLAGS
    pla
    sta [MenuPointer],y
    jsr UnlockMenu
    jsr RestoreMenuColors
    jsr UnlockBar
    brl EndWithThreeLongs
.endproc

;; Has a pop-up menu that doesn't show all items at one end have white space at the other end. <SpaceTop> gets the
;; lines, and <SpaceBottom> a number that isn't 0 for space at the bottom.
.proc GrowIntoSpace
    ;; The number of items that aren't in sight at the top.
    HiddenAbove = $EA

    ;; The number at the bottom.
    HiddenBelow = $EC

    stz SpaceTop
    lda FirstShown
    sec
    sbc #1
    sta HiddenAbove
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    sec
    sbc LastShown
    sta HiddenBelow
    lda HiddenAbove
    bne CheckBelow
    lda HiddenBelow
    beq Exit
    jsr GrowAtTop
    bra Exit

    ;; There are some at the top: are there others at the bottom?
    CheckBelow:
    lda HiddenBelow
    bne Exit
    jsr GrowAtBottom

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the menu grow at the top by the items that aren't in sight at the bottom.
.proc GrowAtTop
    lda #0
    sta SpaceBottom

    ;; Is there another, and room for it?
    NextLine:
    dec GrowIntoSpace::HiddenBelow
    lda GrowIntoSpace::HiddenBelow
    beq Exit
    lda MenuTop
    sec
    sbc ItemHeight
    bmi Exit
    cmp LimitTop
    bcc Exit
    sta MenuTop
    lda SpaceTop
    clc
    adc ItemHeight
    sta SpaceTop
    bra NextLine

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the menu grow at the bottom by the items that aren't in sight at the top.
.proc GrowAtBottom
    lda #1
    sta SpaceBottom

    ;; Is there another, and room for it?
    NextLine:
    dec GrowIntoSpace::HiddenAbove
    lda GrowIntoSpace::HiddenAbove
    beq Exit
    lda MenuBottom
    clc
    adc ItemHeight
    cmp LimitBottom
    beq Exit
    bcs Exit
    sta MenuBottom
    lda SpaceTop
    clc
    adc ItemHeight
    sta SpaceTop
    bra NextLine

    ;; Returns.
    Exit:
    rts
.endproc

;; Keeps the three colors in the place that <TakeDrawingLimits> uses for the limits after that, so that
;; <RestoreMenuColors> gives other numbers. Every routine takes the bar's colors again before it draws.
.proc KeepMenuColors
    ;; The first pair.
    KeptNormal = $F0

    ;; The second pair.
    KeptSelected = $F2

    ;; The outline's color.
    KeptOutline = $F4

    lda NormalColors
    sta KeptNormal
    lda SelectedColors
    sta KeptSelected
    lda OutlineColors
    sta KeptOutline
    bra RestoreMenuColors::Exit
.endproc

;; Ends what <KeepMenuColors> began.
.proc RestoreMenuColors
    lda KeepMenuColors::KeptNormal
    sta NormalColors
    lda KeepMenuColors::KeptSelected
    sta SelectedColors
    lda KeepMenuColors::KeptOutline
    sta OutlineColors

    ;; Returns.
    Exit:
    rts
.endproc

;; Finds the rectangle that a menu may be in: what the port, its visible region and its clipping region have in
;; common, on the screen. All items count as in sight.
.proc TakeDrawingLimits
    lda #LimitTop
    jsr PushVariable
    ldx #TOOL_GET_PORT_RECT
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_GET_VIS_HANDLE
    jsl ToolDispatcher
    pla
    plx
    jsr ClipLimits
    pha
    pha
    ldx #TOOL_GET_CLIP_HANDLE
    jsl ToolDispatcher
    pla
    plx
    jsr ClipLimits
    lda #LimitTop
    jsr PushVariable
    ldx #TOOL_LOCAL_TO_GLOBAL
    jsl ToolDispatcher
    lda #LimitBottom
    jsr PushVariable
    ldx #TOOL_LOCAL_TO_GLOBAL
    jsl ToolDispatcher
    lda LimitTop
    bpl CheckBottom
    stz LimitTop

    ;; Does it end on the screen?
    CheckBottom:
    lda #SCREEN_LINES
    cmp LimitBottom
    bcs ClearSteps
    sta LimitBottom

    ;; Nothing has been scrolled.
    ClearSteps:
    stz ScrollsDown
    stz ScrollsUp
    stz HasTopArrow
    stz HasBottomArrow
    stz JustDraws
    stz ChosenNumber
    stz SpaceTop
    stz SpaceBottom
    stz FirstShown
    inc FirstShown
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    sta LastShown
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #$FFFF - MENU_FLAG_SCROLLS
    sta [MenuPointer],y
    rts
.endproc

;; Has the limits be in the rectangle around a region.
;;
;; When the place of the rectangle crosses into the next bank, the low word is stored in place of the high one.
;; In: A = the low word of the region's handle, X = its high word
.proc ClipLimits
    sta StringPointer
    stx StringPointer + 2
    ldy #2
    lda [StringPointer],y
    tax
    lda [StringPointer]
    sta StringPointer
    stx StringPointer + 2
    lda StringPointer
    ldx StringPointer + 2
    clc
    adc #2
    sta StringPointer
    bcc HasRectangle
    inx
    sta StringPointer + 2

    ;; The pointer is that to the rectangle.
    HasRectangle:
    pha
    lda #LimitTop
    jsr PushVariable
    pei (StringPointer + 2)
    pei (StringPointer)
    lda #LimitTop
    jsr PushVariable
    ldx #TOOL_SECT_RECT
    jsl ToolDispatcher
    pla
    rts
.endproc

;; Has the menu start in the limits: leaves items at the top out, and has an arrow there.
.proc LimitMenuTop
    lda ChosenNumber
    cmp FirstShown
    bne CheckTop
    lda SpaceTop
    beq GoesUp
    inc FirstShown
    brl HasArrow

    ;; The current item is where the arrow would be: there is one more item in sight.
    GoesUp:
    lda MenuTop
    sec
    sbc ItemHeight
    sta MenuTop
    lda FirstShown
    dec a
    cmp #1
    bne ShowArrow
    dec FirstShown
    brl Exit

    ;; Has the arrow.
    ShowArrow:
    brl HasArrow

    ;; Is the menu's top in the limits?
    CheckTop:
    lda MenuTop
    bmi DropFirst
    cmp LimitTop
    bcs IsInside

    ;; It isn't: leaves the first item out.
    DropFirst:
    clc
    adc ItemHeight
    sta MenuTop
    inc FirstShown
    bra LimitMenuTop

    ;; Is any item left out?
    IsInside:
    lda FirstShown
    cmp #1
    beq Exit
    inc FirstShown

    ;; Has the arrow at the top.
    HasArrow:
    inc HasTopArrow
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    ora #MENU_FLAG_SCROLLS
    sta [MenuPointer],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the menu end in the limits: leaves items at the bottom out, and has an arrow there. In a menu
;; without white space, at least 3 lines stay.
.proc LimitMenuBottom
    lda MenuBottom
    cmp LimitBottom
    bcc Exit
    lda SpaceTop
    bne AnotherItem
    lda LastShown
    cmp #4
    bcc Exit

    ;; Is the last item in sight the current one?
    AnotherItem:
    lda LastShown
    cmp ChosenNumber
    beq IsCurrent
    cmp #3
    bne CheckBottom
    lda SpaceTop
    beq HasRoom

    ;; Is the menu's bottom in the limits?
    CheckBottom:
    lda MenuBottom
    cmp LimitBottom
    bcc HasRoom
    sec
    sbc ItemHeight
    sta MenuBottom
    dec LastShown
    bra AnotherItem

    ;; It is: the arrow takes the place of one item more.
    HasRoom:
    dec LastShown
    bra HasArrow

    ;; It is the current item, which stays in sight in a menu without white space. With that, the arrow takes its place.
    IsCurrent:
    lda SpaceTop
    bne HasRoom
    lda MenuBottom
    clc
    adc ItemHeight
    sta MenuBottom

    ;; Has the arrow at the bottom.
    HasArrow:
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    ora #MENU_FLAG_SCROLLS
    sta [MenuPointer],y
    inc HasBottomArrow

    ;; Returns.
    Exit:
    rts
.endproc

;; Moves the menu's rectangle up, so that an item is at the place of the first.
;; In: A = the item's number
.proc MoveMenuUp
    tay

    ;; Moves it by one item.
    AnotherItem:
    dey
    beq Exit
    lda MenuTop
    sec
    sbc ItemHeight
    sta MenuTop
    lda MenuBottom
    sec
    sbc ItemHeight
    sta MenuBottom
    bra AnotherItem

    ;; Returns.
    Exit:
    rts
.endproc
