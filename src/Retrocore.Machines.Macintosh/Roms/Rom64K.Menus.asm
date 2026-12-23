; retrocore: style=strict
;; Macintosh 64K ROM: the Menu Manager ($40C764-$40D15D)
;;
;; The menu bar's menus are in a list (<MenuBarList>, <MenuList>), each a <MenuRecord>, whose definition procedure draws
;; the menu's items and finds which one the mouse is on. While a menu is open, what it covers on the screen is kept in
;; memory (<UnderMenu>). Without room for that the computer stops.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the menus' records.

;; What goes after a menu's last item, more than any menu has.
AFTER_LAST_ITEM = 999

;; What <MenuList> is a handle to.
.enum MenuBarList
    ;; Where the last menu's entry is, or 0 without menus: a word.
    LAST = 0
    ;; Where the last title ends, a column: a word.
    RIGHT = 2
    ;; The entries, <MENU_ENTRY_BYTES> each, from the left of the bar to the right.
    ENTRIES = 6
.endenum

;; A menu's entry in <MenuBarList>.
.enum MenuEntry
    ;; The menu's handle.
    MENU = 0
    ;; Where the title starts, a column: a word.
    LEFT = 4
.endenum

;; The bytes of a <MenuEntry>.
MENU_ENTRY_BYTES = 6

;; How many menus the menu bar can have.
MENUS = 16

;; The bytes of a <MenuBarList>.
MENU_LIST_BYTES = MenuBarList::ENTRIES + MENUS * MENU_ENTRY_BYTES

;; Where the first title starts.
FIRST_TITLE_LEFT = 10

;; How much wider than its text a title's place is.
TITLE_MARGIN = 13

;; How far from the left of its place a title is written.
TITLE_INDENT = 8

;; What a menu's definition procedure is asked to do. It gets the message, the menu's handle, the address of the menu's
;; rectangle, the mouse's point and the address of a word for the item.
.enum MenuMessage
    ;; To draw the menu's items.
    ;; Also: mDrawMsg (INSIDEMAC3)
    DRAW = 0
    ;; To find the item that the mouse is on, and invert it instead of the one in the word.
    ;; Also: mChooseMsg (INSIDEMAC3)
    CHOOSE = 1
    ;; To find the menu's width and height.
    ;; Also: mSizeMsg (INSIDEMAC3)
    SIZE = 2
.endenum

;; What the pen does to a title in gray: the pattern's black points become white.
GRAY_MODE = Mode::PATTERN + Mode::CLEAR

;; How far a menu stays from the screen's right edge.
MENU_RIGHT_MARGIN = 8

;; How far around a menu <OpenMenu> keeps the screen: the frame and the shadow.
MENU_FRAME = 4

;; The size of the pen for a menu's shadow, and how far the shadow is from the menu's top and left, in both words.
MENU_SHADOW = 2 << 16 | 2

;; The ticks that a chosen item stays inverted, or not, while it blinks.
BLINK_TICKS = 3

;; The height of the menu bar, with the line under it.
MENU_BAR_HEIGHT = 20

;; The line of the menu bar that its titles stand on.
TITLE_LINE = 14

;; How round the screen's corners are.
MENU_BAR_CORNER = 16

;; The character for the mark that <CheckItem> gives an item.
;; Also: checkMark (INSIDEMAC3)
CHECK_MARK = $12

;; The bytes of a <MenuRecord> without its title, and with the 0 that ends its items.
EMPTY_MENU_BYTES = 16

;; The bytes of an <ItemMarks>.
ITEM_MARKS_BYTES = 4

;; The bytes of a menu's item without the characters of its text: the text's length and the <ItemMarks>.
ITEM_BYTES = 1 + ITEM_MARKS_BYTES

;; How many characters <ItemCodes> has.
ITEM_CODES = 7

;; How many letters <StyleLetters> has.
STYLES = 5

;; Of <SPMisc2>, how many times a chosen item blinks.
BLINK_BITS = %1100

;; The parameters of <MenuSelect> and its frame, from A6.
.enum MenuSelectFrame
    ;; The port that was in use.
    PORT = -32
    LOCALS = -32
    ;; The menu's rectangle.
    MENU = -28
    ;; The <BitMap> of what is kept.
    KEPT = -20
    ;; Where the mouse's button was pressed, a point of the screen.
    START = 8
    ;; What is chosen: the menu's number, a word, and the item's, a word; or 0.
    RESULT = 12
.endenum

;; The parameters of <AppendMenu> and its frame, from A6.
.enum NewItemFrame
    LOCALS = -280
    ;; Which of the marks the next character is for, from 1, or 0 for none: a byte. (<NewItemFrame::MARKS> - 1 + this)
    ;; is its place.
    PENDING = -276
    ;; Nonzero for an item that can't be chosen: a byte.
    DISABLED = -275
    ;; The bytes of its text: a word.
    LENGTH = -274
    ;; The item's marks, an <ItemMarks>.
    MARKS = -272
    ;; Its text.
    TEXT = -268
    ;; The address of the items' text.
    ITEMS = 8
    ;; The menu's handle.
    MENU = 12
.endenum

;; The parameters of <InsertResMenu> and its frame, from A6.
.enum ResourceMenuFrame
    LOCALS = -270
    ;; Room for a resource's name, and for the marks of an item with it.
    NAME = -270
    ;; Room for its type.
    FOUND_TYPE = -8
    ;; Room for its number: a word.
    NUMBER = -4
    ;; The item that the new ones go behind: a word.
    AFTER = 8
    ;; The type of the resources.
    TYPE = 10
    ;; The menu's handle.
    MENU = 14
.endenum

;; Sets up the Menu Manager, and draws an empty menu bar: the InitMenus trap.
;; Keeps: d3-d7, a2-a6
.proc InitMenus
    bsr NewMenuList
    move.l a0,[MenuList].w

    ; Two bits have how many times an item blinks.
    moveq #BLINK_BITS,d0
    and.b [SPMisc2].w,d0
    lsr.w #2,d0
    move.w d0,[MenuFlash].w
    clr.w [MBarEnable].w
    clr.l [MBarHook].w
    clr.l [MenuHook].w
    Trap ClearMenuBar
    Trap DrawMenuBar
    rts
.endproc

;; Makes a list of menus without any.
;; Out: a0 = its handle
;; Keeps: d1-d7, a2-a7
.proc NewMenuList
    moveq #MENU_LIST_BYTES,d0
    Trap NewHandle

    ;; Takes all menus out of a list.
    ;; In: a0 = its handle
    Clear:
    movea.l [a0],a1
    clr.w [a1]+
    move.w #FIRST_TITLE_LEFT,[a1]+
    clr.w [a1]+
    moveq #MENUS * MENU_ENTRY_BYTES / 4 - 1,d0
    NextLong:
    clr.l [a1]+
    dbf d0,NextLong
    rts
.endproc

;; Takes all menus out of the menu bar's list: the ClearMenuBar trap.
;; Keeps: d1-d7, a2-a7
.proc ClearMenuBar
    movea.l [MenuList].w,a0
    bsr NewMenuList::Clear
    clr.w [TheMenu].w
    rts
.endproc

;; Puts a menu in the menu bar's list, unless one of its number is there or the list is full: the InsertMenu trap.
;; In: 4(a7) = the number of the menu that it goes before, or 0 for the last place, a word, 6(a7) = the menu's handle
;;   (<MenuRecord>)
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc InsertMenu
    movem.l d3-d4/a2-a4,-[a7]
    movea.l [MenuList].w,a3
    movea.l [a3],a3
    cmpi.w #MENUS * MENU_ENTRY_BYTES,[a3]
    bge Done
    movea.l [$001A,a7],a4
    movea.l [a4],a2
    move.w [a2],d1
    bsr FindMenu
    bne Done
    jsr [UseScreenPort,pc]

    ; The title's width in the system font, with room around it.
    clr.l -[a7]
    Trap TextFont
    Trap TextFace
    clr.w -[a7]
    pea [MenuRecord::TITLE,a2]
    Trap StringWidth
    moveq #TITLE_MARGIN,d3
    add.w [a7]+,d3
    move.w [5 * 4 + 4,a7],d1
    bsr FindMenu
    bne Before

    ; In the last place.
    move.w [a3],d0
    addq.w #MENU_ENTRY_BYTES,d0
    move.w [MenuBarList::RIGHT,a3],d1
    bra Fill

    ; The entries from that menu's on move up, and their titles to the right.
    Before:
    move.w [MenuEntry::LEFT,a3,d0.w],d1
    move.w [a3],d2
    NextEntry:
    move.l [MenuEntry::MENU,a3,d2.w],[MENU_ENTRY_BYTES + MenuEntry::MENU,a3,d2.w]
    move.w [MenuEntry::LEFT,a3,d2.w],[MENU_ENTRY_BYTES + MenuEntry::LEFT,a3,d2.w]
    add.w d3,[MENU_ENTRY_BYTES + MenuEntry::LEFT,a3,d2.w]
    subq.w #MENU_ENTRY_BYTES,d2
    cmp.w d0,d2
    bge NextEntry
    Fill:
    add.w d3,[MenuBarList::RIGHT,a3]
    move.l a4,[MenuEntry::MENU,a3,d0.w]
    move.w d1,[MenuEntry::LEFT,a3,d0.w]
    addq.w #MENU_ENTRY_BYTES,[a3]
    jsr [RestorePort,pc]
    Done:
    movem.l [a7]+,d3-d4/a2-a4
    DropSixBytes:
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Finds a menu in the menu bar's list by its number.
;; In: d1 = the number, a word
;; Out: d0 = where its entry is in the list, a word, or 0 if there is none, zero = set if there is none, a1 = the list
;;   (<MenuBarList>), unless the number is 0
;; Keeps: d1, d3-d7, a2-a7
.proc FindMenu
    tst.w d1
    beq None
    movea.l [MenuList].w,a1
    movea.l [a1],a1
    move.w [a1],d2
    beq None
    NextEntry:
    move.l [MenuEntry::MENU,a1,d2.w],d0
    beq Other
    movea.l d0,a0
    movea.l [a0],a0
    cmp.w [a0],d1
    beq Found
    Other:
    subq.w #MENU_ENTRY_BYTES,d2
    bne NextEntry
    None:
    moveq #0,d2
    Found:
    move.w d2,d0
    rts
.endproc

;; Takes a menu out of the menu bar's list: the DeleteMenu trap.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DeleteMenu
    move.w [4,a7],d1
    bsr FindMenu
    beq DropWord
    movea.l [MenuList].w,a1
    movea.l [a1],a1
    cmp.w [a1],d0
    bne NotLast
    move.w [MenuEntry::LEFT,a1,d0.w],[MenuBarList::RIGHT,a1]
    bra Shorten

    ; Those after it move down, and their titles to the left.
    NotLast:
    move.w [MENU_ENTRY_BYTES + MenuEntry::LEFT,a1,d0.w],d2
    sub.w [MenuEntry::LEFT,a1,d0.w],d2
    sub.w d2,[MenuBarList::RIGHT,a1]
    NextEntry:
    move.l [MENU_ENTRY_BYTES + MenuEntry::MENU,a1,d0.w],[MenuEntry::MENU,a1,d0.w]
    move.w [MENU_ENTRY_BYTES + MenuEntry::LEFT,a1,d0.w],[MenuEntry::LEFT,a1,d0.w]
    sub.w d2,[MenuEntry::LEFT,a1,d0.w]
    addq.w #MENU_ENTRY_BYTES,d0
    cmp.w [a1],d0
    ble NextEntry
    Shorten:
    subq.w #MENU_ENTRY_BYTES,[a1]
    DropWord:
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Finds the rectangle of a menu's title.
;; In: a1 = the list (<MenuBarList>), d0 = where the menu's entry is in it, a word
;; Out: Scratch8 = the rectangle
;; Keeps: d1-d7, a1-a7
.proc FindTitle
    lea [Scratch8].w,a0
    move.w #1,[a0]+
    move.w [MenuEntry::LEFT,a1,d0.w],[a0]
    subq.w #1,[a0]+
    move.w #MENU_BAR_HEIGHT - 1,[a0]+
    cmp.w [a1],d0
    beq Last
    addq.w #MENU_ENTRY_BYTES,d0
    move.w [MenuEntry::LEFT,a1,d0.w],[a0]
    bra RightKnown
    Last:
    move.w [MenuBarList::RIGHT,a1],[a0]
    RightKnown:
    addq.w #4,[a0]
    rts
.endproc

;; Draws an empty menu bar: white, with round corners at the top and a line under it. The clipping region of the Window
;; Manager's port, which has to be in use, is then the menu bar's rectangle.
;; Out: a3 = the Window Manager's port
;; Keeps: d3-d7, a2, a4-a7
.proc EraseMenuBar
    movea.l [WMgrPort].w,a3
    move.l [DrawingPort::CLIP,a3],-[a7]
    clr.l -[a7]
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a3],-[a7]
    move.w #MENU_BAR_HEIGHT,-[a7]
    Trap SetRecRgn
    pea [DrawingPort::RECTANGLE,a3]
    move.l #MENU_BAR_CORNER << 16 | MENU_BAR_CORNER,-[a7]
    Trap EraseRoundRect
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a3],-[a7]
    moveq #MENU_BAR_HEIGHT - 1,d0
    move.w d0,-[a7]
    swap d0
    move.l d0,-[a7]
    Trap MoveTo
    Trap LineTo
    rts
.endproc

;; Draws the menu bar with its titles, a disabled menu's in gray: the DrawMenuBar trap.
;; Keeps: d3-d7, a2-a7
.proc DrawMenuBar
    movem.l d3-d5/a3-a4,-[a7]
    jsr [UseScreenPort,pc]
    bsr EraseMenuBar
    jsr [ClipToScreen,pc]
    moveq #MenuBarList::ENTRIES,d3
    movea.l [MenuList].w,a3
    movea.l [a3],a3
    tst.w [a3]
    beq Done
    NextTitle:
    move.w [MenuEntry::LEFT,a3,d3.w],-[a7]
    addq.w #TITLE_INDENT,[a7]
    move.w #TITLE_LINE,-[a7]
    Trap MoveTo
    move.w d3,d5
    bsr.w GetMenu
    movea.l a0,a4
    pea [MenuRecord::TITLE,a4]
    Trap DrawString
    btst #0,[MenuRecord::ENABLED + 3,a4]
    beq Disabled
    move.w [TheMenu].w,d0
    cmp.w [a4],d0
    bne Drawn
    move.w d3,d0
    bsr.w InvertTitle
    bra Drawn
    Disabled:
    move.w d3,d0
    movea.l a3,a1
    bsr.w FindTitle
    bsr GrayTitle
    Drawn:
    addq.w #MENU_ENTRY_BYTES,d3
    cmp.w [a3],d3
    ble NextTitle
    Done:
    jsr [RestorePort,pc]
    movem.l [a7]+,d3-d5/a3-a4
    rts
.endproc

;; Draws gray over a title.
;; In: Scratch8 = its rectangle
;; Keeps: d3-d7, a2-a7
.proc GrayTitle
    move.w #GRAY_MODE,-[a7]
    Trap PenMode
    pea [OutlinePattern,pc]
    Trap PenPat
    pea [Scratch8].w
    Trap PaintRect
    Trap PenNormal
    rts
.endproc

;; Inverts a menu's title, instead of the one that was inverted: the HiliteMenu trap.
;; In: 4(a7) = the menu's number, a word, or 0 for none
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc HiliteMenu
    move.l d4,-[a7]
    jsr [UseScreenPort,pc]
    bsr.w ClipToScreen
    move.w [TheMenu].w,d1
    cmp.w [8,a7],d1
    beq Done
    bsr InvertTitleOf
    move.w [8,a7],d1
    move.w d1,[TheMenu].w
    bsr InvertTitleOf
    Done:
    jsr [RestorePort,pc]
    move.l [a7]+,d4
    bra.w DeleteMenu::DropWord
.endproc

;; Has an item of a menu, or the menu, usable: the EnableItem trap.
;; In: 4(a7) = the item, a word, or 0 for the menu, 6(a7) = the menu's handle (<MenuRecord>)
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a1-a6
.proc EnableItem
    bsr GetEnabled
    bset d0,d1
    Store:
    move.l d1,[$000A,a0]
    bra.w InsertMenu::DropSixBytes
.endproc

;; Gets the parameters of <EnableItem> and <DisableItem>, and which items of the menu can be used.
;; In: 8(a7) = the item, a word, 10(a7) = the menu's handle
;; Out: a0 = the menu (<MenuRecord>), d0 = the item, a word, d1 = <MenuRecord::ENABLED>'s bits
;; Keeps: d2-d7, a1-a7
.proc GetEnabled
    movea.l [$000A,a7],a0
    movea.l [a0],a0
    move.w [8,a7],d0
    move.l [MenuRecord::ENABLED,a0],d1
    rts
.endproc

;; Has an item of a menu, or the menu, not usable: the DisableItem trap.
;; In: 4(a7) = the item, a word, or 0 for the menu, 6(a7) = the menu's handle (<MenuRecord>)
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a1-a6
.proc DisableItem
    bsr GetEnabled
    bclr d0,d1
    bra EnableItem::Store
.endproc

;; Gets a menu of the menu bar's list.
;; In: d5 = where its entry is in the list, a word
;; Out: a1 = its handle, a0 = the address of its <MenuRecord>
;; Keeps: d0-d7, a2-a7
.proc GetMenu
    movea.l [MenuList].w,a0
    movea.l [a0],a0
    movea.l [MenuEntry::MENU,a0,d5.w],a1
    movea.l [a1],a0
    Return:
    rts
.endproc

;; Inverts the title of a menu of the menu bar, in the port in use.
;; In: d1 = its number, a word, or 0 for none
;; Keeps: d3-d7, a2-a7
.proc InvertTitleOf
    bsr.w FindMenu
    beq GetMenu::Return
.endproc

;; Inverts a title of the menu bar, in the port in use.
;; In: d0 = where the menu's entry is in the list, a word; nothing happens for 0 or beyond the last one
;; Keeps: d3-d7, a2-a7
.proc InvertTitle
    movea.l [MenuList].w,a1
    movea.l [a1],a1
    cmp.w [a1],d0
    bgt Done

    ; An even number, like every entry's place.
    andi.w #$FFFE,d0
    beq Done
    bsr.w FindTitle
    pea [Scratch8].w
    Trap InverRect
    Done:
    rts
.endproc

;; Follows the mouse from the menu bar while the button is held, and opens the menus it comes to, until an item is
;; chosen or not: the MenuSelect trap. An item of a desk accessory goes to it (<SystemMenuRoutine>).
;; In: 4(a7) = where the button was pressed, a point of the screen
;; Out: a7 = without the parameter, (a7) = the menu's number and the item's, a word each, or 0 if the choice went to a
;;   desk accessory or none was chosen (but then only the number is 0, and the item's is the last one, if the mouse went
;;   from it straight to a place in the bar without a title), or the menu's number and 0 if <MBarHook>'s routine ended
;;   the call, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc MenuSelect
    link a6,#MenuSelectFrame::LOCALS
    movem.l d3-d7/a3,-[a7]
    clr.l -[a7]
    Trap HiliteMenu
    clr.l [MenuSelectFrame::RESULT,a6]
    Trap WaitMouseUp
    tst.b [a7]+
    beq.w Done
    pea [MenuSelectFrame::PORT,a6]
    Trap GetPort
    move.l [WMgrPort].w,-[a7]
    Trap SetPort

    ; D3 is the mouse's point, D4 the open menu's entry in the list, and D5 the entry of the menu that the mouse is at,
    ; which are 0 for none.
    bsr.w ClipToScreen
    clr.w d4
    move.l [MenuSelectFrame::START,a6],d3
    bra InBar
    NextPlace:
    cmpi.l #MENU_BAR_HEIGHT << 16,d3
    bge.w InMenu

    ; Which title is it?
    InBar:
    clr.w d5
    movea.l [MenuList].w,a0
    movea.l [a0],a0
    cmp.w [MenuBarList::RIGHT,a0],d3
    bge TitleKnown
    move.w [a0],d5
    NextTitle:
    cmp.w [MenuEntry::LEFT,a0,d5.w],d3
    bgt TitleKnown
    subq.w #MENU_ENTRY_BYTES,d5
    bne NextTitle
    TitleKnown:
    move.w [MenuEntry::LEFT,a0,d5.w],d6
    cmp.w d5,d4
    beq InMenu

    ; Another than before: closes the menu.
    tst.w d4
    beq Closed
    bsr.w CloseMenu
    move.w d4,d0
    bsr.w InvertTitle
    Closed:
    move.w d5,d4
    clr.w [MenuSelectFrame::RESULT,a6]
    tst.w d5
    beq Choose
    bsr.w GetMenu
    move.w [a0],[MenuSelectFrame::RESULT,a6]
    clr.w [MenuSelectFrame::RESULT + 2,a6]

    ; The menu goes under its title, or further to the left if it would leave the screen.
    movea.l [WMgrPort].w,a1
    move.w d6,d0
    add.w [MenuRecord::WIDTH,a0],d0
    addq.w #MENU_RIGHT_MARGIN,d0
    cmp.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a1],d0
    ble PlaceKnown
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a1],d6
    subq.w #MENU_RIGHT_MARGIN,d6
    sub.w [MenuRecord::WIDTH,a0],d6
    PlaceKnown:
    lea [MenuSelectFrame::MENU,a6],a1
    moveq #MENU_BAR_HEIGHT,d0
    move.w d0,[a1]+
    move.w d6,[a1]+
    add.w [MenuRecord::HEIGHT,a0],d0
    move.w d0,[a1]+
    add.w [MenuRecord::WIDTH,a0],d6
    move.w d6,[a1]+

    ; <MBarHook>'s routine gets the rectangle, and can end the call with a result other than 0. The menu's title stays
    ; inverted then, and the result is the menu's number with item 0.
    move.w d5,d0
    bsr.w InvertTitle
    move.l [MBarHook].w,d0
    beq Open
    movea.l d0,a0
    pea [MenuSelectFrame::MENU,a6]
    jsr [a0]
    tst.w d0
    bne RestorePort
    Open:
    bsr.w OpenMenu
    InMenu:
    tst.w d5
    Choose:
    beq ItemKnown

    ; The definition procedure inverts the item that the mouse is on, and puts its number in the result.
    pea [MenuSelectFrame::MENU,a6]
    Trap ClipRect
    bsr.w GetMenu
    move.w #MenuMessage::CHOOSE,-[a7]
    move.l a1,-[a7]
    pea [MenuSelectFrame::MENU,a6]
    move.l d3,-[a7]
    pea [MenuSelectFrame::RESULT + 2,a6]
    bsr.w GetMenuProcedure
    jsr [a0]
    bsr.w UnlockProcedure
    bsr.w ClipToScreen
    ItemKnown:
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetMouse
    move.l [a7]+,d3
    move.l [MenuHook].w,d0
    beq Hooked
    movea.l d0,a0
    jsr [a0]
    Hooked:
    clr.w -[a7]
    Trap WaitMouseUp
    tst.b [a7]+
    bne.w NextPlace
    tst.w d5
    beq MenuClosed
    bsr.w BlinkItem
    bsr CloseMenu
    MenuClosed:
    tst.w [MenuSelectFrame::RESULT + 2,a6]
    bne TitleDone
    clr.w [MenuSelectFrame::RESULT,a6]
    move.w d5,d0
    bsr.w InvertTitle

    ; The chosen menu's title stays inverted. A number below 0 is a desk accessory's menu's, and all are its own while
    ; <MBarEnable> is below 0.
    TitleDone:
    move.w [MenuSelectFrame::RESULT,a6],[TheMenu].w
    bmi DeskAccessory
    tst.w [MBarEnable].w
    bmi DeskAccessory
    RestorePort:
    move.l [MenuSelectFrame::PORT,a6],-[a7]
    Trap SetPort
    Done:
    movem.l [a7]+,d3-d7/a3
    unlk a6
    move.l [a7]+,[a7]
    rts
    DeskAccessory:
    move.l [MenuSelectFrame::RESULT,a6],-[a7]
    Trap SystemMenu
    clr.l [MenuSelectFrame::RESULT,a6]
    bra RestorePort
.endproc

;; Puts back what was on the screen under the open menu.
;; In: a6 = <MenuSelectFrame>
;; Keeps: d3-d6, a2-a7
.proc CloseMenu
    movea.l [UnderMenu].w,a0
    move.l [a0],[MenuSelectFrame::KEPT,a6]
    pea [MenuSelectFrame::KEPT,a6]
    movea.l [WMgrPort].w,a0
    pea [DrawingPort::BITS,a0]
    bsr CopyUnderMenu
    movea.l [UnderMenu].w,a0
    Trap DisposHandle
    rts
.endproc

;; Copies what is under the open menu between the screen and memory.
;; In: 4(a7) = the address of the <BitMap> that it is copied to, 8(a7) = that of the one it comes from, a6 =
;;   <MenuSelectFrame>
;; Out: a7 = without the parameters, d7 = the address it returns to
;; Keeps: d3-d6, a2-a6
.proc CopyUnderMenu
    move.l [a7]+,d7
    pea [MenuSelectFrame::KEPT + BitMap::BOUNDS,a6]
    move.l [a7],-[a7]
    clr.w -[a7]
    clr.l -[a7]
    Trap CopyBits
    move.l d7,-[a7]
    rts
.endproc

;; Stops the computer, as there is no memory for what a menu covers.
.proc StopWithoutMemory
    moveq #OUT_OF_MEMORY_ERROR,d0
    Trap SysError
.endproc

;; Keeps what a menu will cover on the screen, and draws the menu.
;; In: d5 = where its entry is in the menu bar's list, a word, a6 = <MenuSelectFrame>, with the menu's rectangle
;; Keeps: d3-d6, a2-a7
.proc OpenMenu
    movem.l d4/a2-a4,-[a7]
    move.l #MENU_SHADOW,d4

    ; The rectangle with the frame and the shadow.
    lea [Scratch8].w,a3
    lea [MenuSelectFrame::MENU,a6],a4
    movea.l a4,a2
    move.l a3,-[a7]
    move.l [a2]+,[a3]+
    move.l [a2],[a3]+
    move.l #-MENU_FRAME << 16 | -MENU_FRAME & $FFFF,-[a7]
    Trap InsetRect

    ; A line's bytes, an even number, and the lines: right less left, and bottom less top.
    moveq #15,d0
    add.w -[a3],d0
    move.w -[a3],d1
    sub.w -[a3],d0
    sub.w -[a3],d1
    lsr.w #4,d0
    add.w d0,d0
    move.w d0,[MenuSelectFrame::KEPT + BitMap::ROW_BYTES,a6]
    mulu d1,d0
    Trap NewHandle
    bne StopWithoutMemory
    move.l a0,[UnderMenu].w
    move.l [a0],[MenuSelectFrame::KEPT,a6]
    move.l [a3]+,[MenuSelectFrame::KEPT + BitMap::BOUNDS,a6]
    move.l [a3],[MenuSelectFrame::KEPT + BitMap::BOUNDS + Rectangle::BOTTOM,a6]
    movea.l [WMgrPort].w,a0
    pea [DrawingPort::BITS,a0]
    pea [MenuSelectFrame::KEPT,a6]
    bsr CopyUnderMenu
    move.l a4,-[a7]
    Trap EraseRect
    Trap PenNormal

    ; The frame's left, bottom and right side. The points for that are pushed first, the last one first.
    move.l [a2],-[a7]
    move.l [a7],-[a7]
    move.l [a4],-[a7]
    subq.w #1,[Point::ACROSS,a7]
    move.l [a7],-[a7]
    move.w [a2],[4 + Point::DOWN,a7]
    move.w [a4],[3 * 4 + Point::DOWN,a7]
    Trap MoveTo
    Trap LineTo
    Trap LineTo
    Trap LineTo
    bsr DrawShadow
    move.l a4,-[a7]
    Trap ClipRect

    ; The definition procedure draws the items. The last two parameters are only room.
    clr.w -[a7]
    bsr.w GetMenu
    move.l a1,-[a7]
    move.l a4,-[a7]
    subq.w #8,a7
    bsr GetMenuProcedure
    jsr [a0]
    bsr UnlockProcedure
    bsr.w ClipToScreen
    movem.l [a7]+,d4/a2-a4
    rts
.endproc

;; Draws a menu's shadow, at the right and under it.
;; In: a4 = the menu's rectangle, d4 = <MENU_SHADOW>
;; Keeps: d3-d7, a2-a7
.proc DrawShadow
    move.l d4,-[a7]
    Trap PenSize

    ; The points for the lines are pushed first, the last one first.
    move.w [Rectangle::RIGHT,a4],d0
    move.w d0,-[a7]
    move.w [a4],-[a7]
    add.w d4,[a7]
    move.w d0,-[a7]
    move.w [Rectangle::BOTTOM,a4],d0
    move.w d0,-[a7]
    move.w [Rectangle::LEFT,a4],-[a7]
    add.w d4,[a7]
    move.w d0,-[a7]
    Trap MoveTo
    Trap LineTo
    Trap LineTo
    Trap PenNormal
    rts
.endproc

;; Gets a menu's definition procedure into memory, and locks it.
;; In: a0 = the address of the <MenuRecord>
;; Out: a0 = the procedure's address
;; Keeps: d3-d7, a2-a7
.proc GetMenuProcedure
    movea.l [MenuRecord::DEFINITION,a0],a0
    move.l a0,-[a7]
    Trap LoadResource
    bset #LOCKED_BIT,[a0]
    movea.l [a0],a0
    rts
.endproc

;; Unlocks the definition procedure of a menu of the menu bar.
;; In: d5 = where the menu's entry is in the list, a word
;; Keeps: d1-d7, a2-a7
.proc UnlockProcedure
    bsr.w GetMenu

    ;; Unlocks a menu's definition procedure.
    ;; In: a0 = the address of the <MenuRecord>
    ;; Keeps: d0-d7, a1-a7
    OfMenu:
    movea.l [MenuRecord::DEFINITION,a0],a0
    bclr #LOCKED_BIT,[a0]
    rts
.endproc

;; Has the chosen item blink <MenuFlash> times.
;; In: d3 = the mouse's point, d5 = where the menu's entry is in the menu bar's list, a word, a6 = <MenuSelectFrame>
;; Keeps: d3-d7, a2-a7
.proc BlinkItem
    move.w d4,-[a7]
    move.w [MenuFlash].w,d4
    beq Done
    move.w [MenuSelectFrame::RESULT + 2,a6],[ToolScratch].w
    beq Done
    pea [MenuSelectFrame::MENU,a6]
    Trap ClipRect

    ; At the screen's top left the mouse is on no item.
    NextBlink:
    moveq #0,d1
    bsr ChooseItem
    move.l d3,d1
    bsr ChooseItem
    subq.w #1,d4
    bne NextBlink
    bsr ClipToScreen
    Done:
    move.w [a7]+,d4
    rts
.endproc

;; Has the port in use draw on the whole screen.
;; Keeps: d3-d7, a2-a7
.proc ClipToScreen
    movea.l [WMgrPort].w,a0
    pea [DrawingPort::RECTANGLE,a0]
    Trap ClipRect
    rts
.endproc

;; Has the definition procedure invert the item at a point, and not the one that was, and waits.
;; In: d1 = the point, d5 = where the menu's entry is in the menu bar's list, a word, ToolScratch = the item that is
;;   inverted, a6 = <MenuSelectFrame>
;; Out: ToolScratch = the item that is inverted, or 0
;; Keeps: d3-d7, a2-a7
.proc ChooseItem
    move.w #MenuMessage::CHOOSE,-[a7]
    bsr.w GetMenu
    move.l a1,-[a7]
    pea [MenuSelectFrame::MENU,a6]
    move.l d1,-[a7]
    pea [ToolScratch].w
    bsr GetMenuProcedure
    jsr [a0]
    bsr UnlockProcedure
    move.l [Ticks].w,d0
    addq.l #BLINK_TICKS,d0
    Wait:
    cmp.l [Ticks].w,d0
    bgt Wait
    rts
.endproc

;; Makes a copy of the menu bar's list: the GetMenuBar trap.
;; Out: (a7) = the copy's handle, a long that the caller has made room for
;; Keeps: d3-d7, a2-a7
.proc GetMenuBar
    bsr.w NewMenuList
    move.l a0,[4,a7]
    movea.l [a0],a1
    movea.l [MenuList].w,a0

    ;; Copies a list.
    ;; In: a0 = its handle, a1 = where to put it
    ;; Keeps: d3-d7, a2-a7
    Copy:
    movea.l [a0],a0
    moveq #MENU_LIST_BYTES,d0
    Trap BlockMove
    rts
.endproc

;; Sets the menu bar's list from a copy: the SetMenuBar trap.
;; In: 4(a7) = the copy's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc SetMenuBar
    movea.l [4,a7],a0
    movea.l [MenuList].w,a1
    movea.l [a1],a1
    move.l [a7]+,[a7]
    bra GetMenuBar::Copy
.endproc

;; Frees a menu's memory: the DisposMenu trap.
;; In: 4(a7) = the menu's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DisposMenu
    movea.l [4,a7],a0
    Trap DisposHandle
    move.l [a7]+,[a7]
    rts
.endproc

;; Inverts a menu's title, or the whole menu bar: the FlashMenuBar trap.
;; In: 4(a7) = the menu's number, a word, or 0 for the menu bar
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc FlashMenuBarRoutine
    move.l d4,-[a7]
    jsr [UseScreenPort,pc]
    bsr ClipToScreen
    move.w [8,a7],d1
    beq WholeBar
    bsr.w InvertTitleOf
    Restore:
    jsr [RestorePort,pc]
    move.l [a7]+,d4
    bra.w DeleteMenu::DropWord
    WholeBar:
    movea.l [WMgrPort].w,a0
    pea [DrawingPort::RECTANGLE,a0]
    move.l [DrawingPort::CLIP,a0],-[a7]
    clr.l -[a7]
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a0],-[a7]
    move.w #MENU_BAR_HEIGHT,-[a7]
    Trap SetRecRgn
    move.l #MENU_BAR_CORNER << 16 | MENU_BAR_CORNER,-[a7]
    Trap InverRoundRect
    bra Restore
.endproc

;; Finds an item in a menu.
;; In: d0 = its number, a word, a0 = the menu's <MenuRecord>
;; Out: zero = set if there is none, a0 = its text, a1 = its <ItemMarks>, both 0 for none, d0-d1 = changed
;; Keeps: d2-d7, a2-a7
.proc FindMenuItem
    tst.w d0
    ble NoItem
    moveq #0,d1
    lea [MenuRecord::TITLE,a0],a1
    move.b [a1]+,d1
    adda.w d1,a1
    NextItem:
    subq.w #1,d0
    beq CheckItem
    move.b [a1]+,d1
    beq NoItem
    addq.w #ITEM_MARKS_BYTES,d1
    adda.w d1,a1
    bra NextItem
    NoItem:
    suba.l a0,a0
    movea.l a0,a1
    move.l a0,d0
    rts
    CheckItem:
    tst.b [a1]
    beq NoItem
    movea.l a1,a0
    move.b [a1]+,d1
    adda.w d1,a1
    rts
.endproc

;; Changes one of an item's <ItemMarks>. The menu's size is then found again.
;; In: 4(a7) = the byte, in a word's low half, 6(a7) = the item, a word, 8(a7) = the menu's handle, d2 = one of
;;   <ItemMarks>, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetItemMark
    movea.l [8,a7],a0
    movea.l [a0],a0
    move.w [6,a7],d0
    bsr FindMenuItem
    beq Done
    move.b [4 + 1,a7],[0,a1,d2.w]
    move.l [8,a7],-[a7]
    Trap CalcMenuSize
    Done:
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Gets one of an item's <ItemMarks>.
;; In: 4(a7) = where to put it, a word, 8(a7) = the item, a word, 10(a7) = the menu's handle, d2 = one of <ItemMarks>, a
;;   word
;; Out: a7 = without the parameters
;; Keeps: d2-d7, a2-a6
.proc GetItemMark
    movea.l [$000A,a7],a0
    movea.l [a0],a0
    move.w [8,a7],d0
    bsr FindMenuItem
    movea.l [4,a7],a0
    clr.w [a0]
    move.l a1,d0
    beq DropTenBytes
    move.b [0,a1,d2.w],[1,a0]
    DropTenBytes:
    movea.l [a7]+,a0
    adda.w #10,a7
    jmp [a0]
.endproc

;; Gets the number of an item's icon, less 256: the GetItmIcon trap, whose parameters are <GetItemMark>'s.
.proc GetItmIcon
    moveq #ItemMarks::ICON,d2
    bra GetItemMark
.endproc

;; Sets the number of an item's icon, less 256: the SetItmIcon trap, whose parameters are <SetItemMark>'s.
.proc SetItmIcon
    moveq #ItemMarks::ICON,d2
    bra SetItemMark
.endproc

;; Gets the style of an item's text: the GetItmStyle trap, whose parameters are <GetItemMark>'s.
.proc GetItmStyle
    moveq #ItemMarks::STYLE,d2
    bra GetItemMark
.endproc

;; Sets the style of an item's text: the SetItmStyle trap, whose parameters are <SetItemMark>'s.
.proc SetItmStyle
    moveq #ItemMarks::STYLE,d2
    bra SetItemMark
.endproc

;; Gets the character that is before an item: the GetItmMark trap, whose parameters are <GetItemMark>'s.
.proc GetItmMark
    moveq #ItemMarks::MARK,d2
    bra GetItemMark
.endproc

;; Sets the character that is before an item: the SetItmMark trap, whose parameters are <SetItemMark>'s.
.proc SetItmMark
    moveq #ItemMarks::MARK,d2
    bra SetItemMark
.endproc

;; Puts a check mark before an item, or takes the mark away: the CheckItem trap.
;; In: 4(a7) = whether to, a word whose high byte isn't 0 if so, 6(a7) = the item, a word, 8(a7) = the menu's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc CheckItem
    tst.b [4,a7]
    beq NoMark
    move.w #CHECK_MARK,[4,a7]
    bra SetItmMark
    NoMark:
    clr.w [4,a7]
    bra SetItmMark
.endproc

;; Finds the item that a key chooses with the Command key, and inverts its menu's title: the MenuKey trap. While the
;; menu bar is a desk accessory's, the choice goes to it (<SystemMenuRoutine>), but as what <HiliteMenu> leaves in D0
;; instead of the item.
;; In: 4(a7) = the character, in a word's low half
;; Out: a7 = without the parameter, (a7) = the menu's number and the item's, a word each, or 0 if there is none or it
;;   went to a desk accessory, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc MenuKey
    movem.l d3-d5/a3,-[a7]
    move.b [$0015,a7],d4

    ; A small letter becomes a capital, here and in the menus.
    cmpi.b #'a' - 1,d4
    blt KeyKnown
    subi.b #'a' - 'A',d4
    KeyKnown:
    movea.l [MenuList].w,a0
    movea.l [a0],a0
    move.w [a0],d5
    NextMenu:
    bsr.w GetMenu
    movea.l a0,a3
    btst #0,[MenuRecord::ENABLED + 3,a3]
    beq MenuDone
    moveq #1,d3
    NextItem:
    move.l [MenuRecord::ENABLED,a3],d0
    btst d3,d0
    beq OtherItem
    movea.l a3,a0
    move.w d3,d0
    bsr.w FindMenuItem
    beq MenuDone
    move.b [ItemMarks::COMMAND,a1],d0
    cmpi.b #'a' - 1,d0
    blt Compare
    subi.b #'a' - 'A',d0
    Compare:
    cmp.b d0,d4
    beq Found
    OtherItem:
    addq.w #1,d3
    bra NextItem
    MenuDone:
    subq.w #MENU_ENTRY_BYTES,d5
    bne NextMenu
    clr.l [4 * 4 + 6,a7]
    Done:
    movem.l [a7]+,d3-d5/a3
    bra.w DeleteMenu::DropWord
    Found:
    bsr.w GetMenu
    move.w [a0],d0
    swap d0
    move.w d3,d0
    move.l d0,[4 * 4 + 6,a7]
    swap d0
    move.w d0,-[a7]
    Trap HiliteMenu
    tst.w [MBarEnable].w
    bmi DeskAccessory
    move.l [4 * 4 + 6,a7],d0
    bpl Done
    DeskAccessory:
    move.l d0,-[a7]
    Trap SystemMenu
    clr.l [4 * 4 + 6,a7]
    bra Done
.endproc

;; Copies an item's text: the GetItem trap.
;; In: 4(a7) = where to put it, a string, 8(a7) = the item, a word, 10(a7) = the menu's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc GetItem
    movea.l [$000A,a7],a0
    movea.l [a0],a0
    move.w [8,a7],d0
    bsr.w FindMenuItem
    movea.l [4,a7],a1
    beq None
    moveq #0,d0
    move.b [a0],d0
    addq.w #1,d0
    Trap BlockMove
    Done:
    bra.w GetItemMark::DropTenBytes
    None:
    clr.b [a1]
    bra Done
.endproc

;; Has a menu's definition procedure find its size: the CalcMenuSize trap.
;; In: 4(a7) = the menu's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc CalcMenuSize
    move.w #MenuMessage::SIZE,-[a7]
    movea.l [2 + 4,a7],a0
    move.l a0,-[a7]
    suba.w #$000C,a7
    movea.l [a0],a0
    bsr.w GetMenuProcedure
    jsr [a0]
    movea.l [4,a7],a0
    movea.l [a0],a0
    bsr.w UnlockProcedure::OfMenu
    move.l [a7]+,[a7]
    rts
.endproc

;; Says whether an item can be used. Nothing calls it.
;; In: a3 = the menu's handle, d4 = the item, from 1 to 31
;; Out: zero = set if it or the menu can't be used
;; Keeps: d1-d7, a1-a7
.proc IsItemEnabled
    movea.l [a3],a0
    move.l [MenuRecord::ENABLED,a0],d0
    btst d4,d0
    beq Done
    btst #0,d0
    Done:
    rts
.endproc

;; Makes a menu without items: the NewMenu trap.
;; In: 4(a7) = the title's address, 8(a7) = the menu's number, a word
;; Out: a7 = without the parameters, (a7) = the menu's handle (<MenuRecord>), a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc NewMenu
    moveq #0,d1
    moveq #EMPTY_MENU_BYTES,d0
    movea.l [4,a7],a0
    move.b [a0],d1
    add.w d1,d0
    Trap NewHandle
    move.l a0,[4 + 6,a7]

    ; The length is kept on the stack.
    movea.l [a0],a1
    move.w d1,-[a7]
    move.w [2 + 8,a7],[a1]+
    clr.l [a1]+
    subq.w #4,a7
    move.l #MENU_RESOURCE,-[a7]
    clr.w -[a7]
    Trap GetResource
    movea.l [a7]+,a0
    movea.l [2 + 4 + 6,a7],a1
    movea.l [a1],a1
    addq.w #MenuRecord::DEFINITION,a1
    move.l a0,[a1]+

    ; All items can be used.
    move.l [MinusOne].w,[a1]+
    move.w [a7]+,d1
    movea.l [4,a7],a0
    NextCharacter:
    move.b [a0]+,[a1]+
    dbf d1,NextCharacter
    clr.b [a1]+
    bra.w InsertMenu::DropSixBytes
.endproc

;; Adds items to a menu's end: the AppendMenu trap. The items' text is a string, in which <ItemCodes>'s characters have
;; a meaning.
;; In: 4(a7) = the items' text, 8(a7) = the menu's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc AppendMenu
    link a6,#NewItemFrame::LOCALS
    movem.l d3-d4/a3-a4,-[a7]
    movea.l [NewItemFrame::ITEMS,a6],a4
    movea.l [NewItemFrame::MENU,a6],a3
    clr.w d3
    move.b [a4]+,d3
    bsr StartItem
    subq.w #1,d3
    NextCharacter:
    move.b [a4]+,d0
    bsr AddCharacter
    dbf d3,NextCharacter
    bsr.w EndItem
    move.l a3,-[a7]
    Trap CalcMenuSize
    movem.l [a7]+,d3-d4/a3-a4
    unlk a6
    bra.w SetItemMark::Done
.endproc

;; Starts a new item, without marks and text.
;; In: a6 = <NewItemFrame>
;; Keeps: d0-d7, a1-a7
.proc StartItem
    lea [NewItemFrame::PENDING,a6],a0
    clr.l [a0]+
    clr.l [a0]
    rts
.endproc

;; The characters with a meaning in items' text: first those that a mark follows, in the order of <ItemMarks>, then
;; those that end an item, and last the one for an item that can't be used.
ItemCodes:
    .byte "^/!<", RETURN_CHARACTER, ";("

;; The letters for an item's style: bold, italic, underlined, outlined and with a shadow, by <TextStyle>'s bits.
StyleLetters:
    .byte "BIUOS"

;; Takes a character of an item's text.
;; In: d0 = the character, a byte, a3 = the menu's handle, a6 = <NewItemFrame>
;; Keeps: d3-d7, a3-a7
.proc AddCharacter
    clr.w d1
    move.b [NewItemFrame::PENDING,a6],d1
    beq NoMark

    ; It is one of the marks. An icon's is a digit.
    cmpi.b #ItemMarks::ICON + 1,d1
    bne NotIcon
    subi.w #'0',d0
    NotIcon:
    cmpi.b #ItemMarks::STYLE + 1,d1

    ; For the style, a letter. The mark goes on until there is a known one.
    bne SetMark
    moveq #STYLES - 1,d2
    NextStyle:
    cmp.b [StyleLetters,pc,d2.w],d0
    beq StyleFound
    dbf d2,NextStyle
    rts
    StyleFound:
    lea [NewItemFrame::MARKS - 1,a6],a0
    move.b [0,a0,d1.w],d0
    bset d2,d0
    SetMark:
    lea [NewItemFrame::MARKS - 1,a6],a0
    move.b d0,[0,a0,d1.w]
    clr.b [NewItemFrame::PENDING,a6]
    rts
    NoMark:
    lea [ItemCodes,pc],a0
    move.w #ITEM_CODES - 1,d1
    NextCode:
    cmp.b [0,a0,d1.w],d0
    beq Code
    dbf d1,NextCode

    ; It is a character of the text.
    move.w [NewItemFrame::LENGTH,a6],d1
    lea [NewItemFrame::TEXT,a6],a0
    move.b d0,[0,a0,d1.w]
    addq.w #1,[NewItemFrame::LENGTH,a6]
    rts
    Code:
    cmpi.w #ItemMarks::STYLE,d1
    bgt NotMarkCode
    addq.w #1,d1
    move.b d1,[NewItemFrame::PENDING,a6]
    rts
    NotMarkCode:
    subq.w #ITEM_CODES - 1,d1
    bne EndItem
    st [NewItemFrame::DISABLED,a6]
    rts
.endproc

;; Puts the item at the menu's end, if it has any text, and starts the next.
;; In: a3 = the menu's handle, a6 = <NewItemFrame>
;; Keeps: d3-d7, a3-a7
.proc EndItem
    move.w [NewItemFrame::LENGTH,a6],d1
    beq NextOne
    movea.l a3,a0
    Trap GetHandleSize
    addq.w #ITEM_BYTES,d0
    add.w d1,d0
    Trap SetHandleSize
    clr.w d0
    movea.l [a3],a1

    ; Its end is behind the last item, where the 0 is. D2 becomes the new item's number.
    lea [MenuRecord::TITLE,a1],a1
    move.b [a1]+,d0
    adda.w d0,a1
    moveq #1,d2
    NextItem:
    move.b [a1],d0
    beq AtEnd
    adda.w d0,a1
    addq.w #ITEM_MARKS_BYTES + 1,a1
    addq.w #1,d2
    bra NextItem
    AtEnd:
    lea [NewItemFrame::TEXT,a6],a0
    move.b d1,[a1]+
    NextCharacter:
    move.b [a0]+,[a1]+
    subq.w #1,d1
    bne NextCharacter
    lea [NewItemFrame::MARKS,a6],a0
    move.w #ITEM_MARKS_BYTES - 1,d1
    NextMark:
    move.b [a0]+,[a1]+
    dbf d1,NextMark
    clr.b [a1]+
    tst.b [NewItemFrame::DISABLED,a6]
    beq NextOne
    move.l a3,-[a7]
    move.w d2,-[a7]
    bsr.w DisableItem
    NextOne:
    bsr.w StartItem
    rts
.endproc

;; Gets the handle of a menu of the menu bar: the GetMHandle trap.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter, (a7) = its handle, or 0 if there is none, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetMHandle
    clr.l [6,a7]
    move.w [4,a7],d1
    bsr.w FindMenu
    beq Done
    move.w d5,-[a7]
    move.w d0,d5
    bsr.w GetMenu
    move.w [a7]+,d5
    move.l a1,[6,a7]
    Done:
    bra.w DeleteMenu::DropWord
.endproc

;; Changes an item's text: the SetItem trap.
;; In: 4(a7) = the new text, a string, 8(a7) = the item, a word, 10(a7) = the menu's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetItem
    movem.l d3-d4/a2-a4,-[a7]
    movea.l [$001E,a7],a3
    move.w [$001C,a7],d3
    movea.l [$0018,a7],a2
    move.w d3,d0
    movea.l [a3],a0
    bsr.w FindMenuItem
    beq Done
    movea.l a0,a4
    suba.l [a3],a4

    ; The old and the new text, each with its length's byte.
    moveq #1,d4
    add.b [a0],d4
    moveq #1,d2
    add.b [a2],d2
    subq.w #4,a7
    move.l a3,-[a7]
    move.l a4,-[a7]
    clr.l -[a7]
    move.l d4,-[a7]
    move.l a2,-[a7]
    move.l d2,-[a7]
    Trap Munger
    addq.w #4,a7
    move.l a3,-[a7]
    Trap CalcMenuSize
    Done:
    movem.l [a7]+,d3-d4/a2-a4
    bra.w GetItemMark::DropTenBytes
.endproc

;; Sets how many times a chosen item blinks: the SetMFlash trap.
;; In: 4(a7) = the number, a word
;; Out: a7 = without the parameter
;; Keeps: d0-d7, a1-a6
.proc SetMFlash
    move.w [4,a7],[MenuFlash].w
    bra.w DeleteMenu::DropWord
.endproc

;; Adds the names of all resources of a type to a menu's end: the AddResMenu trap. It goes on into <InsertResMenu>, with
;; one more parameter.
;; In: 4(a7) = the type, 8(a7) = the menu's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc AddResMenu
    movea.l [a7]+,a0
    move.w #AFTER_LAST_ITEM,-[a7]
    move.l a0,-[a7]
.endproc

;; Puts the names of all resources of a type in a menu: the InsertResMenu trap. Names that start with a period or a
;; percent sign are left out. Each name goes in front of those before it, unless the menu ends there: then <AppendMenu>
;; adds it.
;; In: 4(a7) = the item that they go behind, a word, or 0 for the first place, 6(a7) = the type, 10(a7) = the menu's
;;   handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc InsertResMenu
    link a6,#ResourceMenuFrame::LOCALS
    movem.l d3-d6/a3-a4,-[a7]

    ; Only the names are wanted, not the resources.
    clr.w -[a7]
    Trap SetResLoad
    subq.w #2,a7
    move.l [ResourceMenuFrame::TYPE,a6],-[a7]
    Trap CountResources
    move.w [a7]+,d4
    beq.w Done
    moveq #1,d3
    NextResource:
    subq.w #4,a7
    move.l [ResourceMenuFrame::TYPE,a6],-[a7]
    move.w d3,-[a7]
    Trap GetIndResource
    lea [ResourceMenuFrame::NAME,a6],a3
    pea [ResourceMenuFrame::NUMBER,a6]
    pea [ResourceMenuFrame::FOUND_TYPE,a6]
    move.l a3,-[a7]
    Trap GetResInfo
    tst.b [a3]
    beq NameDone
    cmpi.b #'.',[1,a3]
    beq NameDone
    cmpi.b #'%',[1,a3]
    beq NameDone
    movea.l [ResourceMenuFrame::MENU,a6],a4
    movea.l [a4],a0
    move.w [ResourceMenuFrame::AFTER,a6],d0
    addq.w #1,d0 ; D6 is the new item
    move.w d0,d6
    bsr.w FindMenuItem
    beq AtEnd

    ; <Munger> puts it in without looking for or taking out anything: its length and text, and no marks.
    move.l a0,d0
    sub.l [a4],d0
    subq.w #4,a7
    move.l a4,-[a7]
    ext.l d0
    move.l d0,-[a7]
    move.l a0,-[a7]
    clr.l -[a7]
    moveq #0,d0
    move.b [a3],d0
    lea [1,a3,d0.w],a0
    clr.b [a0]+
    clr.b [a0]+
    clr.b [a0]+
    clr.b [a0]+
    addq.l #ITEM_BYTES,d0
    move.l a3,-[a7]
    move.l d0,-[a7]
    Trap Munger
    addq.w #4,a7

    ; Makes a place in the bits of the items that can be used, for a new one that can. An item from 32 on has no bit.
    movea.l [a4],a0
    move.l [MenuRecord::ENABLED,a0],d5
    moveq #31,d0
    NextBit:
    asl.l #1,d5
    roxl.l #1,d1
    cmp.w d6,d0
    bne NotNew
    asl.l #1,d1
    addq.w #1,d1
    NotNew:
    dbf d0,NextBit
    move.l d1,[MenuRecord::ENABLED,a0]
    NameDone:
    addq.w #1,d3
    cmp.w d4,d3
    ble.w NextResource

    ; If all names were left out, A4 is still what the caller had in it: a mistake.
    move.l a4,-[a7]
    Trap CalcMenuSize
    Done:
    move.w #$0100,-[a7] ; true
    Trap SetResLoad
    movem.l [a7]+,d3-d6/a3-a4
    unlk a6
    bra.w GetItemMark::DropTenBytes
    AtEnd:
    move.l a4,-[a7]
    move.l a3,-[a7]
    Trap AppendMenu
    bra NameDone
.endproc

;; Counts a menu's items: the CountMItems trap.
;; In: 4(a7) = the menu's handle
;; Out: a7 = without the parameter, (a7) = the number, a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc CountMItems
    moveq #0,d2
    NextItem:
    addq.w #1,d2
    movea.l [4,a7],a0
    movea.l [a0],a0
    move.w d2,d0
    bsr.w FindMenuItem
    bne NextItem
    subq.w #1,d2
    move.w d2,[8,a7]
    move.l [a7]+,[a7]
    rts
.endproc
