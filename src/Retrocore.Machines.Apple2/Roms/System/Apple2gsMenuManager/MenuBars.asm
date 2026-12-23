; retrocore: style=strict
;; Drawing, hiding and highlighting the menu bar.

;; DrawMenuBar: draws the menu bar and the titles.
;; Out: A = 0, carry = clear
.proc DrawMenuBar
    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    ldy #MENU_BAR_FLAGS
    lda [BarPointer],y
    and #MENU_BAR_INVISIBLE
    bne Exit
    jsr UseBarPort
    jsr TakeBarColors
    lda OutlineColors
    jsr SetPenColor
    pei (LineWidth)
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    ldy NormalColors
    ldx BarPointer + 2
    lda BarPointer
    clc
    adc #MENU_BAR_TOP
    bcc HasRectangle
    inx

    ;; A and X have the pointer to the bar's rectangle, Y its colors.
    HasRectangle:
    jsr FillAndFrame
    jsr FindFirstMenu
    beq Finish

    ;; Draws the next title.
    DrawTitle:
    pea 0
    lda [MenuPointer]
    pha
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher
    jsr LockBar
    jsr NextMenu
    bne DrawTitle

    ;; Has the old port again.
    Finish:
    jsr RestoreMenuPort
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithNone
.endproc

;; HideMenuBar: has the system menu bar not be visible, and gives its place to the desktop.
;; Out: A = 0, carry = clear
.proc HideMenuBar
    jsr BeginMenuCall
    lda SystemBar + 1
    beq Exit
    jsr UseSystemBar
    jsr LockBar
    ldy #MENU_BAR_FLAGS
    lda [BarPointer],y
    tax
    and #MENU_BAR_INVISIBLE
    bne Unlock
    txa
    ora #MENU_BAR_INVISIBLE
    sta [BarPointer],y
    lda #DESKTOP_ADD
    sta WorkFlag
    jsr ChangeDesktopRegion

    ; All lines have the same mode and colors now, without the stripes of the apple.
    pha
    ldx #TOOL_GET_MASTER_SCB
    jsl ToolDispatcher
    ldx #TOOL_SET_ALL_SCBS
    jsl ToolDispatcher
    ldx BarPointer + 2
    lda BarPointer
    clc
    adc #MENU_BAR_TOP
    bcc HasRectangle
    inx

    ;; A and X have the pointer to the bar's rectangle.
    HasRectangle:
    phx
    pha
    ldx #TOOL_REFRESH_DESKTOP
    jsl ToolDispatcher

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithNone
.endproc

;; ShowMenuBar: has the system menu bar be visible again.
;; Out: A = 0, carry = clear
.proc ShowMenuBar
    jsr BeginMenuCall
    lda SystemBar + 1
    beq Exit
    jsr UseSystemBar
    jsr LockBar
    ldy #MENU_BAR_FLAGS
    lda [BarPointer],y
    tax
    and #MENU_BAR_INVISIBLE
    beq Unlock
    txa
    and #$FFFF - MENU_BAR_INVISIBLE
    sta [BarPointer],y
    lda #DESKTOP_REMOVE
    sta WorkFlag
    jsr ChangeDesktopRegion
    ldx #TOOL_DRAW_MENU_BAR
    jsl ToolDispatcher
    ldx #TOOL_INIT_PALETTE
    jsl ToolDispatcher

    ;; Unlocks the bar.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithNone
.endproc

;; Gives the menu bar's place to the desktop, or takes it away.
;; In: WorkFlag = <DesktopCommand>'s number
.proc ChangeDesktopRegion
    ;; The handle of the region of the menu bar.
    BarRegion = $EA

    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    lda 1,s
    sta BarRegion
    lda 3,s
    sta BarRegion + 2
    lda BarPointer
    clc
    adc #MENU_BAR_TOP
    tax
    lda BarPointer + 2
    adc #0
    pha
    phx
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    pei (WorkFlag)
    pei (BarRegion + 2)
    pei (BarRegion)
    ldx #TOOL_DESKTOP
    jsl ToolDispatcher
    bcc DisposeRegion

    ; The Window Manager isn't there: the parameters are still on the stack.
    pla
    pla
    pla

    ;; The region isn't needed any more.
    DisposeRegion:
    pei (BarRegion + 2)
    pei (BarRegion)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    rts
.endproc

;; HiliteMenu: draws a menu's title, highlighted or not.
;; Out: A = 0, carry = clear
.proc HiliteMenu
    ;; The menu's ID.
    MenuNumber = $0A

    ;; 0 for the title as usual, or another number to highlight it. With <HIGHLIGHTED>, only the colors of a title
    ;; with <MENU_FLAG_XOR> are exchanged, and <HIGHLIGHTED> alone is 0 for the others.
    Highlight = $0C

    jsr BeginMenuCall
    jsr LockBar
    beq Exit
    ldy #MENU_BAR_FLAGS
    lda [BarPointer],y
    and #MENU_BAR_INVISIBLE
    bne Exit
    lda MenuNumber,s
    jsr FindMenu
    beq Unlock
    jsr UseBarPort
    ldx #TOOL_PEN_NORMAL
    jsl ToolDispatcher
    ldy #MENU_BAR_TOP
    lda [BarPointer],y
    sta MenuTop
    ldy #MENU_BAR_BOTTOM
    lda [BarPointer],y
    sta MenuBottom
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_POP_UP
    beq InBar
    ldy #MENU_BAR_LEFT
    lda [BarPointer],y
    sta MenuLeft
    ldy #MENU_TITLE_WIDTH
    clc
    adc [MenuPointer],y
    sta MenuRight
    dec MenuBottom
    bra HasRectangle

    ;; The title is one in the menu bar.
    InBar:
    inc MenuTop
    dec MenuBottom
    lda MenuNumber,s
    jsr FindTitleEdges
    stx MenuLeft
    sty MenuRight

    ;; The rectangle is there: how is the title highlighted?
    HasRectangle:
    lda Highlight,s
    tax
    bpl DrawTitle
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_XOR
    bne DrawTitle
    txa
    and #$FFFF - HIGHLIGHTED
    tax

    ;; Bit 15 of X is 1 for exchanging the colors.
    DrawTitle:
    txa
    ldx #MENU_MESSAGE_DRAW_TITLE
    jsr SendMenuMessage
    jsr RestoreMenuPort

    ;; Unlocks the bar and the menus.
    Unlock:
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithLong
.endproc

;; FlashMenuBar: draws the menu bar with its two pairs of colors exchanged, and then as before.
;; Out: A = 0, carry = clear
.proc FlashMenuBar
    jsr BeginMenuCall
    jsr ExchangeAndDraw
    jsr ExchangeAndDraw
    jsr UnlockBar
    brl EndWithNone
.endproc

;; Exchanges the colors in the menu bar's color table, and draws the bar.
.proc ExchangeAndDraw
    ;; The pointer to the color table.
    ColorPointer = $EA

    jsr LockBar
    beq Exit
    jsr TakeBarColors
    lda SelectedColors
    sta [ColorPointer]
    ldy #2
    lda NormalColors
    sta [ColorPointer],y
    ldx #TOOL_DRAW_MENU_BAR
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Finds the left and the right side of a menu's title.
;; In: A = the menu's ID
;; Out: X = the left side, Y = the right side, zero = set if the menu isn't in the bar
.proc FindTitleEdges
    ;; The left side of the next title.
    Edge = $01

    ;; The menu's ID.
    MenuNumber = $03

    pha
    ldy #MENU_BAR_TITLE_START
    lda [BarPointer],y
    and #TITLE_START_MASK
    clc
    adc LineWidth
    ldy #MENU_BAR_LEFT
    adc [BarPointer],y
    pha
    jsr FindFirstMenu
    beq Exit

    ;; Is it this one?
    CheckTitle:
    ldy #MENU_TITLE_WIDTH
    lda Edge,s
    tax
    clc
    adc [MenuPointer],y
    sta Edge,s
    lda [MenuPointer]
    cmp MenuNumber,s
    beq Exit
    jsr NextMenu
    bne CheckTitle

    ;; Returns.
    Exit:
    ply
    pla
    lda MenuPointer
    ora MenuPointer + 2
    rts
.endproc
