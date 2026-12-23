; retrocore: style=strict
;; Following the mouse while a menu is shown, and scrolling the menu.

;; Follows the mouse in a pop-up menu until its button is up, and lets the chosen item blink.
;; Out: ShownItem = the item's number, or 0
.proc TrackPopUpMenu
    stz ShownItem
    stz DisabledItem

    ;; Is the button still down?
    NextTurn:
    pha
    pea 0
    ldx #TOOL_WAIT_MOUSE_UP
    jsl ToolDispatcher
    pla
    bne IsDown
    lda BlinkCount
    asl a

    ;; Draws the item the other way.
    Blink:
    sta WorkItem
    lda ShownItem
    beq Exit
    eor #HIGHLIGHTED
    sta ShownItem
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage
    ldy #BLINK_WAIT

    ;; Waits.
    Wait:
    dey
    bne Wait
    lda WorkItem
    dec a
    bpl Blink

    ;; Goes to the end.
    Exit:
    brl Finish

    ;; Is the mouse in the menu?
    IsDown:
    lda #PointLine
    jsr PushVariable
    ldx #TOOL_GET_MOUSE
    jsl ToolDispatcher
    lda PointColumn
    cmp MenuLeft
    bcc Outside
    cmp MenuRight
    bcs Outside
    jsr CheckArrows
    bcc Inside

    ;; It isn't: no item is highlighted.
    Outside:
    stz WorkItem
    stz DisabledItem
    brl CheckItem

    ;; Which item is it on?
    Inside:
    ldx #MENU_MESSAGE_CHOOSE
    jsr SendMenuMessage
    tay
    lda GlobalFlags
    and #FLAG_HIGHLIGHTS_DISABLED
    bne HasItem
    tya
    and #ITEM_IS_DISABLED
    beq HasItem
    ldy #0

    ;; Y has the item, or 0.
    HasItem:
    tya
    sta WorkItem
    stz DisabledItem
    tax
    and #ITEM_IS_DISABLED
    beq CheckItem
    stx DisabledItem

    ;; Is another item highlighted?
    CheckItem:
    lda ShownItem
    cmp WorkItem
    beq GoOn
    tax
    beq HighlightNew
    and #$FFFF - HIGHLIGHTED
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage

    ;; Highlights this one.
    HighlightNew:
    lda WorkItem
    sta ShownItem
    beq GoOn
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage

    ;; Scrolls if the mouse is on an arrow.
    GoOn:
    jsr ScrollMenu
    brl NextTurn

    ;; Returns.
    Finish:
    rts
.endproc

;; Follows the mouse for <MenuSelect>, and opens the menus whose titles it is on.
;; In: X = 0 as the mouse's button is down, 2 for menus that open without it
;; Out: PointLine = the item's ID or 0, PointColumn = the menu's ID, or 0 for no item, or the ID of a disabled item
.proc TrackMenus
    stx TrackKind
    jsr UseBarPort
    jsr TakeBarColors
    lda NormalColors
    jsr PushColorPattern
    ldx #TOOL_SET_BACK_PAT
    jsl ToolDispatcher
    stz EventRecord
    bra NoMenu

    ;; The next turn without a menu.
    NextTurn:
    jsr GetMenuEvent

    ;; No menu is shown.
    NoMenu:
    stz ShownItem
    stz DisabledItem
    lda EventRecord
    cmp #EVENT_BUTTON_UP
    bne CheckDown
    brl TakeResult

    ;; Has the button gone down?
    CheckDown:
    cmp #EVENT_BUTTON_DOWN
    bne CheckBar
    stz TrackKind

    ;; Is the mouse in the bar?
    CheckBar:
    jsr IsMouseInBar
    bne FindTitle
    lda TrackKind
    beq NextTurn
    brl TakeResult

    ;; Which title is it on?
    FindTitle:
    jsr FindFirstMenu
    beq NextTurn

    ;; Is it on this one?
    CheckTitle:
    lda [MenuPointer]
    sta ShownMenu
    jsr FindTitleEdges
    stx TitleLeft
    sty TitleRight
    stx MenuLeft
    cpy PointColumn
    bcc NextTitle
    cpx PointColumn
    bcc Open

    ;; It isn't: goes on with the next.
    NextTitle:
    jsr NextMenu
    bne CheckTitle
    beq NextTurn

    ;; Opens the menu.
    Open:
    jsr OpenMenu

    ;; The next turn with the menu.
    NextEvent:
    lda EventRecord
    cmp #EVENT_BUTTON_DOWN
    bne CheckUp
    stz TrackKind
    bra FollowMouse

    ;; Has the button gone up?
    CheckUp:
    cmp #EVENT_BUTTON_UP
    bne FollowMouse
    lda BlinkCount
    asl a

    ;; Draws the item the other way.
    Blink:
    sta WorkItem
    lda ShownItem
    beq BlinkEnds
    eor #HIGHLIGHTED
    sta ShownItem
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage
    ldy #BLINK_WAIT

    ;; Waits.
    Wait:
    dey
    bne Wait
    lda WorkItem
    dec a
    bpl Blink

    ;; The item has been shown as chosen, or there is none.
    BlinkEnds:
    brl Close

    ;; Where is the mouse?
    FollowMouse:
    jsr GetMenuEvent
    stz WorkItem
    jsr IsMouseInBar
    beq CheckMenu

    ; The mouse is in the bar: is it on the same title?
    lda TitleLeft
    cmp PointColumn
    bcs LeavesTitle
    lda TitleRight
    cmp PointColumn
    bcc LeavesTitle
    lda HasTopArrow
    beq InTitle
    inc ScrollsDown

    ;; It is: no item is highlighted.
    InTitle:
    brl CheckItem

    ;; It isn't: closes the menu.
    LeavesTitle:
    lda ShownItem
    beq CloseIt
    and #$FFFF - HIGHLIGHTED
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage
    stz ShownItem

    ;; Closes it, and looks for the title.
    CloseIt:
    jsr CloseMenu
    brl NoMenu

    ;; Is the mouse in the menu?
    CheckMenu:
    lda PointColumn
    cmp MenuLeft
    bcc Outside
    cmp MenuRight
    bcs Outside
    jsr CheckArrows
    bcc Inside

    ;; It isn't, but the program's procedure may want to know.
    Outside:
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_ALWAYS_CHOOSE
    beq NoItem
    lda ShownItem
    bne NoItem
    bra Inside

    ;; No item is highlighted.
    NoItem:
    stz WorkItem
    stz DisabledItem
    lda TrackKind
    beq CheckItem

    ; A menu that is open without the button is closed when the mouse is well outside.
    jsr PushMenuRectangle
    pea $FFFF - 11
    pea $FFFF - 15
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pha
    jsr PushMouse
    jsr PushMenuRectangle
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    jsr PushMenuRectangle
    pea 12
    pea 16
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    pla
    bne CheckItem
    stz ShownItem
    bra Close

    ;; Which item is it on?
    Inside:
    ldx #MENU_MESSAGE_CHOOSE
    jsr SendMenuMessage
    tay
    lda GlobalFlags
    and #FLAG_HIGHLIGHTS_DISABLED
    bne HasItem
    tya
    and #ITEM_IS_DISABLED
    beq HasItem
    ldy #0

    ;; Y has the item, or 0.
    HasItem:
    tya
    sta WorkItem
    stz DisabledItem
    tax
    and #ITEM_IS_DISABLED
    beq CheckItem
    stx DisabledItem

    ;; Is another item highlighted?
    CheckItem:
    lda ShownItem
    cmp WorkItem
    beq GoOn
    tax
    beq HighlightNew
    and #$FFFF - HIGHLIGHTED
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage

    ;; Highlights this one.
    HighlightNew:
    lda WorkItem
    sta ShownItem
    beq GoOn
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage

    ;; Scrolls if the mouse is on an arrow.
    GoOn:
    jsr ScrollMenu
    brl NextEvent

    ;; Closes the menu.
    Close:
    jsr CloseMenu

    ;; Gives the item that was highlighted.
    TakeResult:
    stz PointLine
    stz PointColumn
    lda ShownItem
    beq Finish
    and #ITEM_NUMBER_MASK
    sta ShownItem

    ; Of a disabled item only the menu's place has the ID.
    lda DisabledItem
    beq IsEnabled
    and #ITEM_NUMBER_MASK
    sta ShownItem
    jsr TakeItemResult
    sta PointColumn
    stz PointLine
    bra Finish

    ;; Gives the IDs of the menu and the item.
    IsEnabled:
    jsr TakeItemResult

    ;; Has the old port again.
    Finish:
    brl RestoreMenuPort
.endproc

;; Is the mouse on one of the menu's arrows, or outside its lines? <ScrollsDown> and <ScrollsUp> have the arrow.
;; Out: carry = clear if the mouse is on the items
.proc CheckArrows
    lda HasTopArrow
    beq CheckTop
    lda PointLine
    bmi OnTopArrow
    lda MenuTop
    clc
    adc ItemHeight
    cmp PointLine
    bcc CheckBottomArrow

    ;; It is on the arrow at the top, or above it.
    OnTopArrow:
    inc ScrollsDown
    bra NotOnItems

    ;; There is no arrow: is the mouse above the menu?
    CheckTop:
    lda MenuTop
    cmp PointLine
    bcs NotOnItems

    ;; The same at the bottom.
    CheckBottomArrow:
    lda HasBottomArrow
    beq CheckBottom
    lda PointLine
    bmi NotOnItems
    lda MenuBottom
    sec
    sbc ItemHeight
    dec a
    cmp PointLine
    bcs OnItems
    inc ScrollsUp
    bra NotOnItems

    ;; There is no arrow there: is the mouse below the menu?
    CheckBottom:
    lda MenuBottom
    cmp PointLine
    bcs OnItems

    ;; It isn't on an item.
    NotOnItems:
    sec
    rts

    ;; It is on the items.
    OnItems:
    clc
    rts
.endproc

;; Scrolls the menu by one item if the mouse is on an arrow. A pop-up menu with white space first grows into it.
.proc ScrollMenu
    ;; The number of the item to draw, with the bits from <SCROLL_DROPS_TOP> to <SCROLL_WAITS>.
    NewItem = $50

    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_SCROLLS
    bne CanScroll
    brl Exit

    ;; Not all items are in sight.
    CanScroll:
    lda ScrollsDown
    bne GoesDown
    brl CheckUp

    ;; Scrolls down, for the item above.
    GoesDown:
    stz ScrollsDown
    dec FirstShown
    lda FirstShown
    sta NewItem
    cmp #2
    bne CheckSpaceBelow
    lda NewItem
    ora #SCROLL_DROPS_TOP
    sta NewItem
    dec FirstShown

    ;; Can the menu grow at the bottom?
    CheckSpaceBelow:
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_POP_UP
    beq LosesLast
    lda MenuBottom
    cmp SpaceBottom
    beq LosesLast
    clc
    adc ItemHeight
    sta MenuBottom
    bra HasNewTop

    ;; It can't: the last item in sight goes.
    LosesLast:
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    cmp LastShown
    bne DropLast
    lda NewItem
    ora #SCROLL_ADDS_BOTTOM
    sta NewItem
    dec LastShown

    ;; One item less at the bottom.
    DropLast:
    dec LastShown

    ;; Is it slow? Y has the lines to scroll.
    HasNewTop:
    jsr CheckSlowTop
    ldy ItemHeight
    bra ScrollItems

    ;; Is the mouse on the arrow at the bottom?
    CheckUp:
    lda ScrollsUp
    bne GoesUp
    brl Exit

    ;; Scrolls up, for the item below.
    GoesUp:
    stz ScrollsUp
    inc LastShown
    lda LastShown
    sta NewItem
    inc a
    ldy #MENU_ITEM_COUNT
    cmp [MenuPointer],y
    bne CheckSpaceAbove
    lda NewItem
    ora #SCROLL_DROPS_BOTTOM
    sta NewItem
    inc LastShown

    ;; Can the menu grow at the top?
    CheckSpaceAbove:
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_POP_UP
    beq LosesFirst
    lda MenuTop
    cmp SpaceTop
    beq LosesFirst
    sec
    sbc ItemHeight
    sta MenuTop
    bra HasNewBottom

    ;; It can't: the first item in sight goes.
    LosesFirst:
    lda FirstShown
    cmp #1
    bne DropFirst
    lda NewItem
    ora #SCROLL_ADDS_TOP
    sta NewItem
    inc FirstShown

    ;; One item less at the top.
    DropFirst:
    inc FirstShown

    ;; Is it slow? Y has the lines to scroll.
    HasNewBottom:
    jsr CheckSlowBottom
    lda ItemHeight
    eor #$FFFF
    inc a
    tay

    ;; Scrolls the lines between the arrows.
    ScrollItems:
    lda MenuTop
    ldx HasTopArrow
    beq HasTop
    clc
    adc ItemHeight

    ;; A has their top.
    HasTop:
    sta ItemTop
    lda MenuBottom
    ldx HasBottomArrow
    beq HasBottom
    sec
    sbc ItemHeight

    ;; A has their bottom.
    HasBottom:
    sta ItemBottom
    jsr PushItemRectangle
    pea 0
    phy
    pea 0
    pea 0
    ldx #TOOL_SCROLL_RECT
    jsl ToolDispatcher
    inc JustDraws
    lda NewItem
    and #SCROLL_ITEM_MASK
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage
    lda NewItem
    and #$F000
    beq CheckSlow
    lda NewItem
    and #SCROLL_DROPS_TOP
    bne DrawFirst
    lda NewItem
    and #SCROLL_DROPS_BOTTOM
    bne DrawLast
    bra CheckTopArrow

    ;; The first item is where the arrow was.
    DrawFirst:
    lda #1
    stz HasTopArrow
    bra DrawItem

    ;; The last item is where the arrow was.
    DrawLast:
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    stz HasBottomArrow

    ;; Draws the item.
    DrawItem:
    ldx #MENU_MESSAGE_DRAW_ITEM
    jsr SendMenuMessage

    ;; Is there a new arrow at the top?
    CheckTopArrow:
    lda NewItem
    and #SCROLL_ADDS_TOP
    beq CheckBottomArrow
    inc HasTopArrow
    jsr DrawTopArrow
    bra CheckSlow

    ;; Is there one at the bottom?
    CheckBottomArrow:
    lda NewItem
    and #SCROLL_ADDS_BOTTOM
    beq CheckSlow
    inc HasBottomArrow
    jsr DrawBottomArrow

    ;; Does the step take longer?
    CheckSlow:
    lda NewItem
    and #SCROLL_WAITS
    beq Finish
    pha
    pha
    ldx #TOOL_GET_TICK
    jsl ToolDispatcher
    pla
    plx
    sta StartTick

    ;; Waits.
    Wait:
    pha
    pha
    ldx #TOOL_GET_TICK
    jsl ToolDispatcher
    pla
    plx
    sec
    sbc StartTick
    cmp #SLOW_SCROLL_TICKS
    bcs Finish
    bra Wait

    ;; The step is done.
    Finish:
    stz NewItem
    stz JustDraws

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the scrolling be slow if the mouse is at the low part of the arrow at the top.
.proc CheckSlowTop
    lda PointLine
    bmi CheckSlowBottom::Exit
    lda MenuTop
    clc
    adc #FAST_ARROW_LINES
    cmp PointLine
    bcs CheckSlowBottom::Exit
    bra CheckSlowBottom::IsSlow
.endproc

;; Has the scrolling be slow if the mouse is at the high part of the arrow at the bottom.
.proc CheckSlowBottom
    lda MenuBottom
    sec
    sbc #FAST_ARROW_LINES
    cmp PointLine
    bcc Exit

    ;; It is.
    IsSlow:
    lda ScrollMenu::NewItem
    ora #SCROLL_WAITS
    sta ScrollMenu::NewItem

    ;; Returns.
    Exit:
    rts
.endproc

;; Draws the arrow at the top of the menu.
.proc DrawTopArrow
    lda MenuTop
    sta ItemTop
    clc
    adc ItemHeight
    sta ItemBottom
    jsr PushItemRectangle
    lda NormalColors
    jsr PushColorPattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    pea MODE_TEXT_ON_COLOR
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    lda Is640Columns
    beq Is320
    pea FIRMWARE_BANK >> 16
    pea UpArrow640
    pea FIRMWARE_BANK >> 16
    pea UpArrow640 + 8
    bra Draw

    ;; The screen has 320 columns.
    Is320:
    pea FIRMWARE_BANK >> 16
    pea UpArrow320
    pea FIRMWARE_BANK >> 16
    pea UpArrow320 + 8

    ;; The stack has the pointers to the record and to its rectangle.
    Draw:
    lda LetterWidth
    clc
    ror a
    clc
    adc MenuLeft
    adc LetterWidth
    pha
    lda MenuTop
    inc a
    inc a
    pha
    pea $8003
    ldx #TOOL_PP_TO_PORT
    jsl ToolDispatcher
    rts
.endproc

;; Draws the arrow at the bottom of the menu.
.proc DrawBottomArrow
    lda MenuBottom
    sta ItemBottom
    sec
    sbc ItemHeight
    sta ItemTop
    jsr PushItemRectangle
    lda NormalColors
    jsr PushColorPattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    pea MODE_TEXT_ON_COLOR
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    lda Is640Columns
    beq Is320
    pea FIRMWARE_BANK >> 16
    pea DownArrow640
    pea FIRMWARE_BANK >> 16
    pea DownArrow640 + 8
    bra Draw

    ;; The screen has 320 columns.
    Is320:
    pea FIRMWARE_BANK >> 16
    pea DownArrow320
    pea FIRMWARE_BANK >> 16
    pea DownArrow320 + 8

    ;; The stack has the pointers to the record and to its rectangle.
    Draw:
    lda LetterWidth
    clc
    ror a
    clc
    adc MenuLeft
    adc LetterWidth
    pha
    lda MenuBottom
    sec
    sbc #11
    pha
    pea $8003
    ldx #TOOL_PP_TO_PORT
    jsl ToolDispatcher
    rts
.endproc

;; Gives the IDs of the menu and of the item that was highlighted, in <PointColumn> and <PointLine>.
.proc TakeItemResult
    lda [MenuPointer]
    sta PointColumn
    lda ShownItem
    ldx #MENU_MESSAGE_GET_ID
    jsr SendMenuMessage
    sta PointLine
    rts
.endproc

;; Goes to the next menu of the menu bar's list, and loads the pointer to its record.
;; Out: zero = set after the last
.proc NextMenu
    ldy ListPlace
    lda [BarPointer],y
    sta MenuHandle
    iny
    iny
    lda [BarPointer],y
    sta MenuHandle + 2
    iny
    iny
    sty ListPlace
    brl LoadMenuPointer
.endproc

;; Gets the next event of the mouse's button, and the mouse's place in the port.
.proc GetMenuEvent
    pha
    pea BUTTON_EVENTS
    lda #EventRecord
    jsr PushVariable
    ldx #TOOL_GET_NEXT_EVENT
    jsl ToolDispatcher
    pla
    lda EventLine
    sta PointLine
    lda EventColumn
    sta PointColumn
    jsr PushMouse
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    rts
.endproc
