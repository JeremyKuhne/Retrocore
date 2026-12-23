; retrocore: style=strict
;; Showing a menu and taking it away.

;; Shows the menu <ShownMenu> below its highlighted title, and goes on in <ShowMenuImage>.
.proc OpenMenu
    pea HIGHLIGHTED + 1
    pei (ShownMenu)
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher
    jsr LockBar
    jsr LoadMenuPointer
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    bne HasItems
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_CUSTOM
    bne HasItems

    ; There is nothing to show: the rectangle is empty.
    lda #1
    sta MenuLeft
    dec a
    sta MenuRight
    rts

    ;; Finds the menu's rectangle on the screen, with its frame and its shadow.
    HasItems:
    ldy #MENU_BAR_BOTTOM
    lda [BarPointer],y
    dec a
    sta MenuTop
    ldy #MENU_HEIGHT
    clc
    adc [MenuPointer],y
    inc a
    sta MenuBottom
    ldy #MENU_WIDTH
    lda MenuLeft
    clc
    adc [MenuPointer],y
    adc #2
    ldx Is640Columns
    beq HasRight
    adc #2

    ;; A has the right side.
    HasRight:
    sta MenuRight
    lda #MenuTop
    jsr PushVariable
    ldx #TOOL_LOCAL_TO_GLOBAL
    jsl ToolDispatcher
    lda #MenuBottom
    jsr PushVariable
    ldx #TOOL_LOCAL_TO_GLOBAL
    jsl ToolDispatcher
    jsr TakeDrawingLimits
    jsr LimitMenuBottom
    lda LimitLeft
    bne RightFirst
    ldx LimitLeft
    lda LimitRight
    jsr LimitMenuLeft
    jsr LimitMenuRight
    bra ShowMenuImage

    ;; The right side first, and then the left one.
    RightFirst:
    ldx LimitLeft
    lda LimitRight
    jsr LimitMenuRight
    ldx LimitLeft
    lda LimitRight
    jsr LimitMenuLeft
.endproc

;; Keeps the screen's pixels, and shows the menu's pixels if its cache has them. Else goes on in <DrawMenuFrame>.
;;
;; The block is the menu's cache, or a new one for a menu without a cache. Without room for one, the desktop is drawn
;; again after the menu.
.proc ShowMenuImage
    stz SavedScreen + 2
    stz SavedScreen
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_CACHED
    bne HasCache
    jsr NewSavedBlock
    bcs HasPixels
    phx
    pha
    sta SavedScreen
    stx SavedScreen + 2
    ldy #HANDLE_BLOCK + 2
    lda [SavedScreen],y
    tay
    lda [SavedScreen]
    sta SavedScreen
    sty SavedScreen + 2
    lda #0
    sta [SavedScreen]
    pla
    sta SavedScreen
    pla
    ora #NOT_THE_CACHE
    sta SavedScreen + 2
    bra Exchange

    ;; The menu can have a cache: is it still there?
    HasCache:
    ldy #MENU_CACHE + 1
    lda [MenuPointer],y
    sta SavedScreen + 1
    beq MakeCache
    dey
    lda [MenuPointer],y
    sta SavedScreen
    ldy #HANDLE_BLOCK + 1
    lda [SavedScreen],y
    bne Exchange
    jsr DisposeMenuCache

    ;; It isn't: makes one.
    MakeCache:
    jsr NewMenuCache
    ldy #MENU_CACHE
    lda [MenuPointer],y
    sta SavedScreen
    iny
    lda [MenuPointer],y
    sta SavedScreen + 1

    ;; Has the block stay, and exchanges the pixels.
    Exchange:
    lda SavedScreen + 1
    beq HasPixels
    pea 0
    pei (SavedScreen + 2)
    pei (SavedScreen)
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher
    jsr ExchangeScreen

    ;; A is 0 if the menu has to be drawn.
    HasPixels:
    pha
    lda #MenuTop
    jsr PushVariable
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    lda #MenuBottom
    jsr PushVariable
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    ldy MenuRight
    dey
    dey
    lda Is640Columns
    beq HasWidth
    dey
    dey

    ;; The rectangle is that without the shadow.
    HasWidth:
    sty MenuRight
    dec MenuBottom
    pla
    beq DrawMenuFrame

    ; The menu is there.
    jsr PushMenuRectangle
    pei (LineWidth)
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Draws the menu's frame, background and shadow, and goes on in <DrawMenuItems> if <JustDraws> is 0.
;;
;; QuickDraw II's auxiliary tool set draws the rectangle at once, if it is there.
.proc DrawMenuFrame
    pei (LineWidth)
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    lda #MenuTop
    jsr PushVariable
    lda OutlineColors
    jsr SpreadHighColor
    lda NormalColors
    jsr SpreadHighColor
    ldx #TOOL_SPECIAL_RECT
    jsl ToolDispatcher
    bcc DrawShadow
    cmp #3

    ; The tool set isn't there: the parameters are still on the stack.
    bcs DrawShadow
    pla
    pla
    pla
    pla
    inc MenuTop
    lda #MenuTop
    jsr PushVariable
    lda #0
    jsr PushStatePattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    dec MenuTop
    lda OutlineColors
    jsr SetPenColor
    lda #MenuTop
    jsr PushVariable
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher

    ;; Draws the shadow at the right and at the bottom.
    DrawShadow:
    lda OutlineColors
    jsr SetPenColor
    ldy MenuRight
    phy
    lda MenuTop
    clc
    adc #4
    pha
    phy
    ldx MenuBottom
    phx
    lda MenuLeft
    clc
    adc #5
    pha
    phx
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    lda LineWidth
    asl a
    pha
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    lda #1
    pha
    pha
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    lda JustDraws
    beq DrawMenuItems
    rts
.endproc

;; Has the definition procedure draw the menu inside its frame.
.proc DrawMenuItems
    jsr PushMenuRectangle
    pei (LineWidth)
    pea 1
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    ldx #MENU_MESSAGE_DRAW
    brl SendMenuMessage
.endproc

;; Has each digit of a word be a color, and pushes the word under the return address.
;; In: A = the color, in bits 0 to 3
;; Out: A = the color in each digit
.proc SpreadLowColor
    asl a
    asl a
    asl a
    asl a
.endproc

;; The same for a color in bits 4 to 7.
;; In: A = the color
;; Out: A = the color in each digit
.proc SpreadHighColor
    ;; The color.
    Color = $01

    plx
    and #$00F0
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    ora Color,s
    sta Color,s
    xba
    ora Color,s
    sta Color,s
    phx
    rts
.endproc

;; Moves the menu to the left if its right side is outside the limits.
;; In: A = the limit
.proc LimitMenuRight
    clc
    sbc MenuRight
    bcs Exit
    tax
    clc
    adc MenuLeft
    sta MenuLeft
    txa
    clc
    adc MenuRight
    sta MenuRight

    ;; Returns.
    Exit:
    rts
.endproc

;; Moves the menu to the right if its left side is outside the limits.
;; In: X = the limit
;; Keeps: A, X
.proc LimitMenuLeft
    ;; The limit.
    Limit = $01

    pha
    phx
    lda MenuLeft
    cmp Limit,s
    bpl Exit
    lda MenuRight
    sec
    sbc MenuLeft
    clc
    adc Limit,s
    sta MenuRight
    lda Limit,s
    sta MenuLeft

    ;; Returns.
    Exit:
    plx
    pla
    rts
.endproc

;; Takes the menu away: puts the screen's pixels back, or has the desktop be drawn again. The title stays highlighted
;; if an item was chosen.
.proc CloseMenu
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    bne WasShown
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_CUSTOM
    bne WasShown
    brl CheckItem

    ;; The menu was shown.
    WasShown:
    jsr DropScrolledImage
    lda SavedScreen + 1
    beq NoPixels
    jsr PutScreenBack
    lda SavedScreen + 2
    bpl IsCache
    and #$00FF
    pha
    pei (SavedScreen)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bra CheckChosen

    ;; The block is the menu's cache, which the Memory Manager may take now.
    IsCache:
    pea CACHE_PURGE_LEVEL
    pei (SavedScreen + 2)
    pei (SavedScreen)
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher
    bra CheckChosen

    ;; There was no room for the pixels.
    NoPixels:
    jsr PushMenuRectangle
    pea $FFFF - 5
    pea $FFFF - 5
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    jsr PushMenuRectangle
    ldx #TOOL_REFRESH_DESKTOP
    jsl ToolDispatcher
    bcc CheckChosen

    ; The Window Manager isn't there: the pointer is still on the stack, and goes to the program's routine.
    lda RefreshRoutine
    ora RefreshRoutine + 2
    beq NoRoutine
    lda RefreshRoutine
    ldx RefreshRoutine + 1
    jsl FIRMWARE_BANK + CallProgram

    ;; There is none.
    NoRoutine:
    pla
    pla

    ;; Was the item disabled?
    CheckChosen:
    lda DisabledItem
    bne DrawTitle

    ;; Was one chosen?
    CheckItem:
    lda ShownItem
    bne Exit

    ;; None was: the title is as before.
    DrawTitle:
    pea HIGHLIGHTED
    pei (ShownMenu)
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher
    jsr LockBar
    jsr LoadMenuPointer
    stz ShownMenu

    ;; Returns.
    Exit:
    rts
.endproc

;; Has a menu that has been scrolled have no cache any more, as it starts with its first item the next time.
.proc DropScrolledImage
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_SCROLLS
    beq Exit
    lda FirstShown
    cmp #1
    beq Exit
    jsr DisposeMenuCache

    ;; Returns.
    Exit:
    rts
.endproc
