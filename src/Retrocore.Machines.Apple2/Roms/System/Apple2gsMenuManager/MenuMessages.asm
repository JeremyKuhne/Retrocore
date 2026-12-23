; retrocore: style=strict
;; The messages to a menu's definition procedure, and the standard procedure.

;; Sends a message to the definition procedure of the menu: the program's own, or the routines of
;; <StandardMenuMessages>.
;; In: A = the message's argument, X = the message
;; Out: A = the result
.proc SendMenuMessage
    sta MessageItem
    ldy #MENU_PROCEDURE + 1
    lda [MenuPointer],y
    bne SendCustomMessage
    txa
    asl a
    tax
    jmp (StandardMenuMessages,x)
.endproc

;; The routines of the standard definition procedure, by their message.
StandardMenuMessages:
    .word DrawItems
    .word ChooseItem
    .word SizeMenu
    .word DrawMenuTitle
    .word DrawMenuItem
    .word GiveItemNumber

;; Calls the program's definition procedure. The pointers are loaded again after it, as the program may have moved the
;; menu.
;;
;; A disabled menu has no items to choose, unless <GlobalFlags> says so. If the procedure gives 0 for the title, it is
;; drawn here.
;; In: X = the message
;; Out: A = the result
.proc SendCustomMessage
    cpx #MENU_MESSAGE_CHOOSE
    bne Send
    lda GlobalFlags
    and #FLAG_HIGHLIGHTS_DISABLED
    bne Send
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_DISABLED
    beq Send
    lda #0
    rts

    ;; Has the parameters on the stack: room for the result, the message, the handle, the rectangle, the mouse's place
    ;; and the argument.
    Send:
    phx
    pei (MenuHandle + 2)
    pei (MenuHandle)
    pha
    phx
    pei (MenuHandle + 2)
    pei (MenuHandle)
    jsr PushMenuRectangle
    pei (PointColumn)
    pei (PointLine)
    pei (MessageItem)
    ldy #MENU_PROCEDURE + 1
    lda [MenuPointer],y
    tax
    dey
    lda [MenuPointer],y
    jsl FIRMWARE_BANK + CallProgram
    pla
    plx
    stx MenuHandle
    plx
    stx MenuHandle + 2
    pha
    jsr LockBar
    jsr LoadMenuPointer
    pla
    plx
    cpx #MENU_MESSAGE_DRAW_TITLE
    bne Exit
    tay
    bne Exit
    brl DrawMenuTitle

    ;; Returns.
    Exit:
    rts
.endproc

;; Goes to a routine of the program, as a jsl to it does.
;; In: A = the low 2 bytes of the address, X = the high 2 bytes of its 3
.proc CallProgram
    dec a
    phx
    tsx
    inx
    txs
    pha
    rtl
.endproc

;; <MENU_MESSAGE_DRAW>: draws the items in sight and the arrows.
.proc DrawItems
    ;; How many items are left.
    ItemsLeft = $EE

    pea MODE_TEXT_ON_COLOR
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    lda LastShown
    sec
    sbc FirstShown
    inc a
    sta ItemsLeft
    beq CheckTopArrow
    lda FirstShown
    jsr PlaceItem
    bne DrawItem
    rts

    ;; Has the rectangle go on below.
    AnotherItem:
    jsr GetItemHeight
    clc
    adc ItemTop
    sta ItemBottom

    ;; Draws the item, not highlighted.
    DrawItem:
    lda #0
    jsr DrawItemText
    lda ItemBottom
    sta ItemTop
    jsr NextItem
    dec ItemsLeft
    bne AnotherItem

    ;; Is there an arrow at the top?
    CheckTopArrow:
    lda HasTopArrow
    beq CheckBottomArrow
    jsr DrawTopArrow

    ;; Is there one at the bottom?
    CheckBottomArrow:
    lda HasBottomArrow
    beq Exit
    jsr DrawBottomArrow

    ;; Returns.
    Exit:
    clc
    rts
.endproc

;; <MENU_MESSAGE_CHOOSE>: finds the item that the mouse is on.
;; Out: A = its number with <HIGHLIGHTED>, and <ITEM_IS_DISABLED> for a disabled one, or 0
.proc ChooseItem
    lda FirstShown
    dec a
    sta WorkItem

    ;; Goes to the next item.
    AnotherItem:
    inc WorkItem
    lda WorkItem
    jsr PlaceItem
    beq NoItem
    ldx #0
    tdc
    clc
    adc #ItemTop
    jsr IsMouseIn
    beq AnotherItem
    jsr TakeItemTitle
    lda [TextPointer]
    cmp #TITLE_LINE
    beq NoItem
    lda WorkItem
    ora #HIGHLIGHTED
    tax
    ldy #ITEM_FLAGS - 1
    lda [ItemPointer],y
    bmi IsDisabled
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_DISABLED
    beq HasResult

    ;; The item or the menu is disabled.
    IsDisabled:
    txa
    ora #ITEM_IS_DISABLED
    rts

    ;; It is on none, or on a line.
    NoItem:
    ldx #0

    ;; X has the result.
    HasResult:
    txa
    rts
.endproc

;; <MENU_MESSAGE_SIZE>: finds the menu's width and height, where they are 0.
;;
;; The widest title counts, with 3 times the width of a W, or 5 and a half times for an item with a key.
.proc SizeMenu
    stz ItemBottom
    stz ItemRight
    jsr FirstItem
    beq Exit

    ;; Finds the item's width.
    CheckItem:
    jsr SetItemStyle
    pha
    jsr TakeItemTitle
    phx
    pha
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    lda LetterWidth
    clc
    adc LetterWidth
    adc LetterWidth
    tax
    ldy #ITEM_KEYS
    lda [ItemPointer],y
    and #$00FF
    beq HasWidth
    lda LetterWidth
    clc
    ror a
    clc
    adc LetterWidth
    adc LetterWidth
    adc LetterWidth
    adc LetterWidth
    adc LetterWidth
    tax

    ;; X has the width without the title.
    HasWidth:
    txa
    clc
    adc 1,s
    plx
    cmp ItemRight
    bcc AddHeight
    sta ItemRight

    ;; Adds the item's height.
    AddHeight:
    jsr GetItemHeight
    clc
    adc ItemBottom
    sta ItemBottom
    jsr NextItem
    bne CheckItem
    ldy #MENU_WIDTH
    lda [MenuPointer],y
    bne CheckHeight
    lda ItemRight
    sta [MenuPointer],y

    ;; Is the height to be found?
    CheckHeight:
    iny
    iny
    lda [MenuPointer],y
    bne Exit
    lda ItemBottom
    inc a
    inc a
    sta [MenuPointer],y

    ;; Has the plain style again.
    Exit:
    jsr SetPlainStyle
    rts
.endproc

;; <MENU_MESSAGE_DRAW_TITLE>: draws the menu's title in the rectangle of the menu, or only exchanges its colors.
;; In: MessageItem = 0 for a title that isn't highlighted, and with <HIGHLIGHTED> to exchange the colors
.proc DrawMenuTitle
    ;; The colors.
    TitleColors = $01

    ;; The same with a word on the stack.
    TitleColorsKept = $03

    ;; The same with a pointer on the stack.
    TitleColorsBelow = $05

    pha
    jsr TakeBarColors
    jsr SetPlainStyle
    jsr PushMenuRectangle
    lda MessageItem
    bpl Redraw
    ldx #TOOL_INVERT_RECT
    jsl ToolDispatcher
    pla
    rts

    ;; Fills the rectangle and draws the title.
    Redraw:
    ldy NormalColors
    lda MessageItem
    beq HasColors
    ldy SelectedColors

    ;; Y has the colors.
    HasColors:
    tya
    sta TitleColorsBelow,s
    jsr PushColorPattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    jsr LoadMenuTitle
    sta TextPointer
    stx TextPointer + 2
    lda [TextPointer]
    cmp #TITLE_LOGO_READY
    beq DrawLogo
    cmp #TITLE_LOGO
    bne DrawText

    ;; Makes the apple's pixels with the background's color, and paints them.
    DrawLogo:
    ; The title is the apple.
    lda TitleColors,s
    jsr MakeLogo
    lda #GLOBALS_LOGO
    jsr PushBlockPointer
    lda #GLOBALS_LOGO_BOX
    jsr PushBlockPointer
    lda MenuLeft
    clc
    adc #4
    pha
    ldy #MENU_BAR_BOTTOM
    lda [BarPointer],y
    sec
    sbc #8
    sbc TextDescent
    pha
    pea 0
    ldx #TOOL_PP_TO_PORT
    jsl ToolDispatcher
    bra CheckDisabled

    ;; Draws the title's text.
    DrawText:
    pha
    ldx #TOOL_GET_FORE_COLOR
    jsl ToolDispatcher
    lda TitleColorsKept,s
    and #$000F
    jsr SpreadLowColor
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_TEXT_MODE
    jsl ToolDispatcher
    pea MODE_TEXT_ON_COLOR
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    ldy #MENU_BAR_BOTTOM
    lda [BarPointer],y
    sec
    sbc TextDescent
    tay
    ldx MenuLeft
    jsr DrawTextAt

    ; In the tool set's own port the color and the mode needn't be set back.
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    plx
    sec
    sbc #GLOBALS_PORT
    bcs HasBlock
    dex

    ;; A and X would be the pointer to the tool set's block.
    HasBlock:
    cmp MenuBlock
    bne RestoreText
    cpx MenuBlock + 2
    bne RestoreText
    pla
    pla
    bra CheckDisabled

    ;; Sets the text's mode and color back.
    RestoreText:
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher

    ;; Is the menu disabled?
    CheckDisabled:
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_DISABLED
    beq Exit
    pea FIRMWARE_BANK >> 16
    pea DimMask
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher
    jsr PushMenuRectangle
    lda TitleColorsBelow,s
    jsr PushColorPattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    pea FIRMWARE_BANK >> 16
    pea FullMask
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    pla
    rts
.endproc

;; <MENU_MESSAGE_DRAW_ITEM>: draws an item. A disabled one that the mouse is on gets a dim outline.
;; In: MessageItem = the item's number, with <HIGHLIGHTED>
.proc DrawMenuItem
    ;; Not 0 for a highlighted item, below a pointer.
    IsHighlighted = $05

    ldx #0
    lda MessageItem
    bpl HasState
    inx

    ;; The stack has 1 for a highlighted item.
    HasState:
    phx
    and #ITEM_NUMBER_MASK
    jsr PlaceItem
    jsr PushItemRectangle
    lda JustDraws
    bne Redraw
    lda MessageItem
    and #ITEM_IS_DISABLED
    beq CheckExchange
    pea MODE_XOR
    ldx #TOOL_SET_PEN_MODE
    jsl ToolDispatcher

    ; Draws the outline.
    pea FIRMWARE_BANK >> 16
    pea DimMask
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher
    pea ALL_OF_PEN
    ldx #TOOL_SET_SOLID_PEN_PAT
    jsl ToolDispatcher
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    ldx #TOOL_PEN_NORMAL
    jsl ToolDispatcher
    pla
    rts

    ;; Is the item highlighted by exchanging its colors?
    CheckExchange:
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #ITEM_FLAG_XOR
    beq Redraw
    ldx #TOOL_INVERT_RECT
    jsl ToolDispatcher
    pla
    rts

    ;; Fills the rectangle, and draws the item.
    Redraw:
    ldy NormalColors
    lda IsHighlighted,s
    beq HasColors
    ldy SelectedColors

    ;; Y has the colors.
    HasColors:
    tya
    jsr PushColorPattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    pla
    brl DrawItemText
.endproc

;; Draws every second pixel of a disabled item in the background's color.
.proc DimItem
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #ITEM_FLAG_DISABLED
    bne IsDisabled
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_DISABLED
    beq Exit

    ;; The item or the menu is.
    IsDisabled:
    pea FIRMWARE_BANK >> 16
    pea DimMask
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher
    jsr PushItemRectangle
    lda NormalColors
    and #$00FF
    jsr PushColorPattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    pea FIRMWARE_BANK >> 16
    pea FullMask
    ldx #TOOL_SET_PEN_MASK
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Draws an item's title, mark and key, or the line that the title "-" stands for, and the line below the item.
;; In: A = 0 for an item that isn't highlighted
.proc DrawItemText
    ldy NormalColors
    tax
    beq HasColors
    ldy SelectedColors

    ;; Y has the colors.
    HasColors:
    tya
    and #$000F
    jsr SpreadLowColor
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    jsr SetItemStyle
    jsr TakeItemTitle
    lda [TextPointer]
    cmp #TITLE_LINE
    bne DrawTitle
    lda ItemBottom
    sec
    sbc ItemTop
    lsr a
    clc
    adc ItemTop
    tay
    lda ItemLeft
    ldx ItemRight
    dex
    jsr DrawLineAcross
    bra Finish

    ;; Draws the title.
    DrawTitle:
    lda ItemBottom
    sec
    sbc TextDescent
    tay
    lda LetterWidth
    clc
    ror a
    clc
    adc ItemLeft
    adc LetterWidth
    tax
    jsr DrawTextAt
    jsr SetPlainStyle
    ldy #ITEM_MARK
    lda [ItemPointer],y
    and #$00FF
    beq CheckKey
    ldy #GLOBALS_MARK
    sta [MenuBlock],y
    jsr PushMarkText
    pla
    sta TextPointer
    pla
    sta TextPointer + 2
    lda ItemBottom
    sec
    sbc TextDescent
    tay
    ldx ItemLeft
    inx
    inx
    jsr DrawTextAt

    ;; Has the item a key?
    CheckKey:
    ldy #ITEM_KEYS
    lda [ItemPointer],y
    and #$00FF
    beq Finish
    ldy #GLOBALS_KEY
    sta [MenuBlock],y
    jsr PushKeyText
    pla
    sta TextPointer
    pla
    sta TextPointer + 2
    lda ItemBottom
    sec
    sbc TextDescent
    tay
    lda ItemRight
    sec
    sbc LetterWidth
    sbc LetterWidth
    tax
    jsr DrawTextAt

    ;; Dims a disabled item.
    Finish:
    jsr DimItem
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #ITEM_FLAG_DIVIDER
    beq Exit
    lda ItemLeft
    ldx ItemRight
    dex
    ldy ItemBottom
    dey
    jsr DrawLineAcross

    ;; Returns.
    Exit:
    rts
.endproc

;; <MENU_MESSAGE_GET_ID>: gives the ID of the item in <ItemPointer>. The message's argument isn't used.
.proc GiveItemNumber
    lda [ItemPointer]
    rts
.endproc

;; Finds an item and its rectangle.
;; In: A = the item's number
;; Out: ItemPointer = the item, ItemTop = the top of its rectangle, which goes on after it, zero = set if there is
;;   none; in a menu without items, ItemPointer = the end of the list, zero = clear
.proc PlaceItem
    sec
    sbc FirstShown
    pha
    jsr FirstItem
    jsr PlaceFirstItem
    bra CheckCount

    ;; Goes to the next item.
    AnotherItem:
    ldy #ITEM_RECORD_SIZE + ITEM_ID
    lda [ItemPointer],y
    bne HasNext
    jsr GetItemHeight
    stz ItemPointer
    stz ItemPointer + 2
    bra HasHeight

    ;; There is one.
    HasNext:
    jsr GetItemHeight
    clc
    adc ItemTop
    sta ItemTop
    jsr NextItem

    ;; Is it this one?
    CheckCount:
    pla
    dec a
    pha
    bpl AnotherItem
    jsr GetItemHeight

    ;; A has the item's height.
    HasHeight:
    clc
    adc ItemTop
    sta ItemBottom
    pla
    lda MenuLeft
    sta ItemLeft
    lda MenuRight
    sta ItemRight
    lda ItemPointer
    ora ItemPointer + 2
    rts
.endproc

;; Finds the first item in sight, and its top.
.proc PlaceFirstItem
    lda FirstShown
    cmp #1
    beq NoArrow
    lda MenuTop
    clc
    adc ItemHeight
    bra HasTop

    ;; There is no arrow above it.
    NoArrow:
    lda MenuTop

    ;; A has its top.
    HasTop:
    sta ItemTop
    ldy FirstShown
    dey

    ;; Goes to the item with the number.
    AnotherItem:
    beq Exit
    jsr NextItem
    dey
    bra AnotherItem

    ;; Returns.
    Exit:
    rts
.endproc

;; Gives an item's height: 0 for one with <ITEM_FLAG_HIDDEN>.
;; Out: A = the height
.proc GetItemHeight
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #ITEM_FLAG_HIDDEN
    eor #ITEM_FLAG_HIDDEN
    beq Exit
    lda ItemHeight

    ;; Returns.
    Exit:
    rts
.endproc

;; Has <TextPointer> point to the item's title.
;; Out: A = the low word of the pointer, X = its high word
.proc TakeItemTitle
    jsr LoadItemTitle
    sta TextPointer
    stx TextPointer + 2
    rts
.endproc

;; Has <ItemPointer> point to the menu's first item.
;; Out: A = its ID, zero = set if the menu has none
.proc FirstItem
    ldx MenuPointer + 2
    lda MenuPointer
    clc
    adc #MENU_ITEMS
    bcc Store
    inx

    ;; A and X have the pointer.
    Store:
    sta ItemPointer
    stx ItemPointer + 2
    lda [ItemPointer]
    rts
.endproc

;; Has <ItemPointer> point to the next item.
;; Out: A = its ID, zero = set after the last
.proc NextItem
    lda ItemPointer
    clc
    adc #ITEM_RECORD_SIZE
    bcc Store
    inc ItemPointer + 2

    ;; A has the low word of the pointer.
    Store:
    sta ItemPointer
    lda [ItemPointer]
    rts
.endproc

;; Draws a line in the outline's color.
;; In: A = the left side, X = the right side, Y = the line
.proc DrawLineAcross
    ;; The line, with the right side on the stack.
    LineRow = $03

    ;; The right side.
    LineEnd = $05

    phx
    pha
    phy
    pha
    phy
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    lda OutlineColors
    jsr SetPenColor
    lda LineEnd,s
    pha
    lda LineRow,s
    pha
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    ply
    pla
    plx
    rts
.endproc
