; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Menu Manager ($412198-$412D17 and $40C854-$40D345)
;;
;; The menu bar's menus are in a list (<MenuBarList>, <MenuList>), each a <MenuRecord>, whose definition procedure draws
;; the menu's items and finds which one the mouse is on. While a menu is open, what it covers on the screen is kept in
;; memory (<UnderMenu>), or, without room for that, drawn again by the windows' programs.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the menus' records.

;; What <MenuList> is a handle to.
.enum MenuBarList
    ;; Where the last menu's entry is, or 0 without menus: a word.
    LAST = 0
    ;; Where the last title ends, a column: a word.
    RIGHT = 2
    ;; Which kind of menu bar, for its definition procedure, which only the Macintosh SE's ROM has: a word.
    VARIANT = 4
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

;; How much higher than its text the menu bar is.
MENU_BAR_MARGIN = 5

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

;; The error number of <SysError> for a menu, or their list, that has been purged.
;; Also: menuPrgErr (INSIDEMAC5)
MENU_PURGED = 84

;; What the pen does to a title in gray: the pattern's black points become white.
GRAY_MODE = Mode::PATTERN + Mode::CLEAR

;; How far a menu stays from the screen's right edge.
MENU_RIGHT_MARGIN = 8

;; How far around a menu <OpenMenu> keeps the screen: the frame and the shadow. It adds as much to the top first, as
;; nothing is above the menu.
MENU_FRAME = 4

;; The size of the pen for a menu's shadow, and how far the shadow is from the menu's top and left, in both words.
MENU_SHADOW = 2 << 16 | 2

;; The ticks that a chosen item stays inverted, or not, while it blinks.
BLINK_TICKS = 3

;; How many of the screen's lines <FlashMenuBarRoutine> inverts in the Macintosh Plus, whatever the menu bar's height.
FLASH_LINES = 20

;; How round the screen's corners are.
MENU_BAR_CORNER = 16

.if SE_ROM

;; The type of the menu bar's definition procedure as a resource.
MENU_BAR_TYPE = 'M' << 24 | 'B' << 16 | 'D' << 8 | 'F'

;; The error number of <SysError> without <MENU_BAR_TYPE>'s resource 0.
MENU_BAR_NOT_FOUND = -126

;; The colors of a window's or a control's parts: a block in the lists of <AuxWinHead> and <AuxCtlHead>.
.enum ColorRecord
    ;; The next record's handle.
    NEXT = 0
    ;; The window or the control, or 0 in the last record, for all others.
    ;; Also: auxWinOwner (INSIDEMAC5), acOwner (INSIDEMAC5)
    OWNER = 4
    ;; The color table's handle.
    ;; Also: awCTable (INSIDEMAC5), acCTable (INSIDEMAC5)
    COLORS = 8
.endenum

;; The bytes of a <ColorRecord>.
COLOR_RECORD_BYTES = $1C

;; The parameters of <SetWindowColors> and <SetControlColors>, from A6.
.enum SetColorsFrame
    ;; The color table's handle.
    COLORS = 16
    ;; The window or the control.
    OWNER = 20
.endenum
.endif

;; The character for the mark that <CheckItem> gives an item.
;; Also: checkMark (INSIDEMAC3)
CHECK_MARK = $12

;; What goes after a menu's last item, more than any menu has.
AFTER_LAST_ITEM = 999

;; Of a handle's master pointer, whose high byte has flags, set for a resource's block.
RESOURCE_BLOCK_BIT = 5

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
    ;; What the open menu covers, a rectangle, if there was no room to keep that, and otherwise 0 in the first long.
    ;; Only the Macintosh Plus uses this and <KEPT>.
    COVERED = -40 + SE_ROM * $14
    LOCALS = -40 + SE_ROM * $14
    ;; The port that was in use.
    PORT = -32 + SE_ROM * $14
    ;; The menu's rectangle.
    MENU = -28 + SE_ROM * $14
    ;; The <BitMap> of what is kept.
    KEPT = -20 + SE_ROM * $14
    ;; Where the mouse's button was pressed, a point of the screen.
    START = 8
    ;; What is chosen: the menu's number, a word, and the item's, a word; or 0.
    RESULT = 12
.endenum

;; The parameters of <InsMenuItem> and <InsertResMenu> and their frame, from A6.
.enum NewItemFrame
    ;; The item's marks, an <ItemMarks>.
    MARKS = -280
    LOCALS = -280
    ;; Which of the marks the next character is for, from 1, or 0 for none: a byte. (<NewItemFrame::MARKS> - 1 + this)
    ;; is its place.
    PENDING = -276
    ;; Nonzero for an item that can't be chosen: a byte.
    DISABLED = -275
    ;; The bytes of its text: a word, whose low byte is also the length of the text as a string.
    LENGTH = -274
    ;; Its text.
    TEXT = -272
    ;; The item that the new ones go behind: a word.
    AFTER = 8
    ;; For <InsMenuItem>, the address of the items' text, and for <InsertResMenu> a type of resource.
    ITEMS = 10
    ;; The menu's handle.
    MENU = 14
.endenum


.if SE_ROM

;; Sets two colors, of three words each. Nothing calls it.
;; In: 4(a7) = the address of the first, 8(a7) = that of the second
;; Out: a7 = without the parameters
;; Keeps: d0-d7, a2-a6
.proc SetTwoColors
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l [a1]+,[FirstColor].w
    move.w [a1],[FirstColor + 4].w
    movea.l [a7]+,a1
    move.l [a1]+,[SecondColor].w
    move.w [a1],[SecondColor + 4].w
    jmp [a0]
.endproc

;; Sets a window's color table: what the Macintosh II has as the SetWinColor trap. No trap of the Macintosh SE leads
;; here, nor to the next three. The color table of the last record of the list counts for all windows that have none.
;; In: 4(a7) = the color table's handle, 8(a7) = the window
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetWindowColors
    movem.l a2-a3,-[a7]
    movea.l [AuxWinHead].w,a2
    lea [AuxWinHead].w,a3
    bra SetControlColors::SetColors
.endproc

;; Sets a control's color table: what the Macintosh II has as the SetCtlColor trap.
;; In: 4(a7) = the color table's handle, 8(a7) = the control
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetControlColors
    movem.l a2-a3,-[a7]
    movea.l [AuxCtlHead].w,a2
    lea [AuxCtlHead].w,a3

    ; Is it the color table of the last record?
    SetColors:
    link a6,#0
    clr.l -[a7]
    clr.w -[a7]
    clr.l -[a7]
    pea [6,a7]
    movea.l a2,a1
    bsr.w GetControlColors::GetColors
    addq.w #2,a7
    movea.l [a7]+,a0
    movea.l [a0],a0
    movea.l [ColorRecord::COLORS,a0],a0
    cmpa.l [SetColorsFrame::COLORS,a6],a0
    beq RemoveRecord
    clr.l -[a7]
    clr.w -[a7]
    move.l [SetColorsFrame::OWNER,a6],-[a7]
    pea [6,a7]
    movea.l a2,a1
    bsr GetControlColors::GetColors
    move.b [a7]+,d0
    movea.l [a7]+,a0
    beq AddRecord
    movea.l [a0],a0
    move.l [SetColorsFrame::COLORS,a6],[ColorRecord::COLORS,a0]
    Done:
    unlk a6
    movem.l [a7]+,a2-a3
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]

    ; It has none of its own yet: a new record goes in front of the list.
    AddRecord:
    moveq #COLOR_RECORD_BYTES,d0
    Trap NewHandle, CLEAR
    move.l a0,[a3]
    movea.l [a0],a0
    move.l a2,[a0]
    move.l [SetColorsFrame::COLORS,a6],[ColorRecord::COLORS,a0]
    move.l [SetColorsFrame::OWNER,a6],[ColorRecord::OWNER,a0]
    bra Done

    ; It needs none of its own then. If it has none, this goes on beyond the list's end.
    RemoveRecord:
    movea.l a3,a1
    NextRecord:
    movea.l [a1],a0
    move.l a0,d1
    movea.l [a0],a0
    move.l [ColorRecord::OWNER,a0],d0
    cmp.l [SetColorsFrame::OWNER,a6],d0
    beq Remove
    movea.l a0,a1
    bra NextRecord
    Remove:
    move.l [a0],[a1]
    movea.l [ColorRecord::COLORS,a0],a0
    Trap DisposHandle
    movea.l d1,a0
    Trap DisposHandle
    bra Done
.endproc

;; Gets the <ColorRecord> of a window: what the Macintosh II has as the GetAuxWin trap.
;; In: 4(a7) = where to put its handle, 8(a7) = the window, or 0 for the last record
;; Out: a7 = without the parameters, (a7) = nonzero if it has one of its own, and otherwise the handle is the last
;;   record's: a byte in a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetWindowColors
    movea.l [AuxWinHead].w,a1
    bra GetControlColors::GetColors
.endproc

;; Gets the <ColorRecord> of a control: what the Macintosh II has as the GetAuxCtl trap.
;; In: 4(a7) = where to put its handle, 8(a7) = the control, or 0 for the last record
;; Out: a7 = without the parameters, (a7) = nonzero if it has one of its own, and otherwise the handle is the last
;;   record's: a byte in a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc GetControlColors
    movea.l [AuxCtlHead].w,a1

    ;; Looks through a list of them.
    ;; In: a1 = the first one's handle, a7 = as for the routine
    GetColors:
    move.b #1,[$0C,a7]
    move.l [8,a7],d0
    NextRecord:
    movea.l [a1],a0
    cmp.l [ColorRecord::OWNER,a0],d0
    beq Found
    move.l a1,d2
    move.l [a0],d1
    movea.l d1,a1
    bne NextRecord
    tst.l d0
    beq Found
    clr.b [$0C,a7]
    movea.l d2,a1
    Found:
    movea.l [4,a7],a0
    move.l a1,[a0]
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Sets up the Menu Manager for a program with its own menu bar definition procedure, a resource MBDF: the InitProcMenu
;; trap. Without that resource it does what <InitMenus> does. *Inside Macintosh* has the variant in the low 3 bits of
;; the number, but this ROM takes them apart. It then calls its own procedure all the same (<CallMenuBar>).
;; In: 4(a7) = which kind of menu bar, a word for the procedure, 6(a7) = the resource's number, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc InitProcMenu
    subq.w #4,a7
    move.l #MENU_BAR_TYPE,-[a7]
    move.w [$0E,a7],-[a7]
    Trap GetResource
    move.l [a7]+,[MenuBarProcedure].w
    beq Usual
    bsr InitMenus::HasProcedure
    movea.l [MenuList].w,a1
    movea.l [a1],a1
    movea.l [a7]+,a0
    move.w [a7]+,[MenuBarList::VARIANT,a1]
    addq.w #2,a7
    Return:
    jmp [a0]
    Usual:
    movea.l [a7]+,a0
    addq.w #4,a7
    move.l a0,-[a7]
    bsr InitMenus
    movea.l [a7]+,a0
    bra Return
.endproc
.endif

;; Sets up the Menu Manager, and draws an empty menu bar: the InitMenus trap. In the Macintosh SE it does nothing more
;; if there is a menu bar already.
;; Keeps: d3-d7, a2-a6
.proc InitMenus
    .if SE_ROM
    moveq #0,d0
    subq.w #4,a7
    move.l #MENU_BAR_TYPE,-[a7]
    move.w d0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResource
    move.l [a7]+,[MenuBarProcedure].w
    bne HasProcedure
    move.w #MENU_BAR_NOT_FOUND & $FFFF,d0
    Trap SysError

    ; With a list there already, nothing is changed.
    HasProcedure:
    move.l [MenuList].w,d0
    bne.w Done
    .endif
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
    .if SE_ROM
    clr.w [OpenMenuRectangle + Rectangle::BOTTOM].w
    move.w #MenuBarMessage::START,d0
    moveq #0,d1
    bsr.w CallMenuBar
    .else
    bsr MeasureMenuBar
    .endif
    Trap ClearMenuBar
    Trap DrawMenuBar
    .if SE_ROM
    Done:
    .endif
    rts
.endproc

;; Finds how high the menu bar is, for the system font.
;; Keeps: d3-d7, a2-a7
.proc MeasureMenuBar
    bsr SystemFontHeight
    moveq #MENU_BAR_MARGIN,d1
    add.w d0,d1
    swap d0
    add.w d0,d1
    move.w d1,[MBarHeight].w
    rts
.endproc

;; Gets the measures of the Window Manager's port's font, the system's.
;; Out: d0 = the ascent in the high word and the descent in the low one
;; Keeps: d3-d7, a2-a7
.proc SystemFontHeight
    move.l d4,-[a7]
    jsr [UseScreenPort,pc]
    subq.w #8,a7
    move.l a7,-[a7]
    Trap GetFontInfo
    jsr [RestorePort,pc]
    move.l [a7]+,d0
    addq.w #4,a7
    move.l [a7]+,d4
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
    bsr.w GetMenuList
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
    bsr.w GetMenuList
    movea.l a0,a3
    cmpi.w #MENUS * MENU_ENTRY_BYTES,[a3]
    bge Done
    movea.l [$001A,a7],a4
    movea.l [a4],a2
    move.w [a2],d1
    bsr FindMenu
    bne Done
    .if SE_ROM = 0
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
    .endif
    move.w [5 * 4 + 4,a7],d1
    bsr FindMenu
    bne Before

    ; In the last place.
    move.w [a3],d0
    addq.w #MENU_ENTRY_BYTES,d0
    .if SE_ROM = 0
    move.w [MenuBarList::RIGHT,a3],d1
    .endif
    bra Fill

    ; The entries from that menu's on move up, and their titles to the right.
    Before:
    .if SE_ROM = 0
    move.w [MenuEntry::LEFT,a3,d0.w],d1
    .endif
    move.w [a3],d2
    NextEntry:
    move.l [MenuEntry::MENU,a3,d2.w],[MENU_ENTRY_BYTES + MenuEntry::MENU,a3,d2.w]
    move.w [MenuEntry::LEFT,a3,d2.w],[MENU_ENTRY_BYTES + MenuEntry::LEFT,a3,d2.w]
    .if SE_ROM = 0
    add.w d3,[MENU_ENTRY_BYTES + MenuEntry::LEFT,a3,d2.w]
    .endif
    subq.w #MENU_ENTRY_BYTES,d2
    cmp.w d0,d2
    bge NextEntry
    Fill:
    .if SE_ROM = 0
    add.w d3,[MenuBarList::RIGHT,a3]
    .endif
    move.l a4,[MenuEntry::MENU,a3,d0.w]
    .if SE_ROM = 0
    move.w d1,[MenuEntry::LEFT,a3,d0.w]
    .endif
    addq.w #MENU_ENTRY_BYTES,[a3]
    .if SE_ROM
    move.w #MenuBarMessage::PLACE,d0
    moveq #0,d1
    bsr.w CallMenuBar
    .else
    jsr [RestorePort,pc]
    .endif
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
    bsr.w GetMenuListInA1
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
    bsr.w GetMenuListInA1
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


.if SE_ROM
;; Draws an empty menu bar. The clipping region of the Window Manager's port is then the menu bar's rectangle.
;; Keeps: d3-d7, a2-a7
.proc EraseMenuBar
    clr.w d0
    moveq #-1,d1
    bsr.w CallMenuBar
    rts
.endproc

;; Draws the menu bar with its titles, a disabled menu's in gray: the DrawMenuBar trap.
;; Keeps: d3-d7, a2-a7
.proc DrawMenuBar
    ; The Apple menu's title isn't inverted by the alarm then.
    bset #7,[AlarmState].w
    clr.w d0
    moveq #0,d1
    bsr.w CallMenuBar
    rts
.endproc

;; Inverts a menu's title, instead of the one that was inverted: the HiliteMenu trap.
;; In: 4(a7) = the menu's number, a word, or 0 for none
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc HiliteMenu
    move.w [TheMenu].w,d1
    beq NoneWas
    cmp.w [4,a7],d1
    beq SetNumber
    bsr.w FindMenu
    beq NoneWas
    moveq #TitleState::PLAIN,d1
    move.w d0,d1
    move.w #MenuBarMessage::SHOW_TITLE,d0
    bsr.w CallMenuBar
    NoneWas:
    move.w [4,a7],d1
    bsr.w FindMenu
    beq None
    swap d0
    move.w #TitleState::SELECTED,d0
    swap d0
    move.l d0,d1
    move.w #MenuBarMessage::SHOW_TITLE,d0
    bsr.w CallMenuBar
    SetNumber:
    movea.l [a7]+,a0
    move.w [a7]+,[TheMenu].w
    jmp [a0]
    None:
    movea.l [a7]+,a0
    addq.l #2,a7
    clr.w [TheMenu].w
    jmp [a0]
.endproc
.else

;; Finds the rectangle of a menu's title.
;; In: a1 = the list (<MenuBarList>), d0 = where the menu's entry is in it, a word
;; Out: Scratch8 = the rectangle
;; Keeps: d1-d7, a1-a7
.proc FindTitle
    lea [Scratch8].w,a0
    move.w #1,[a0]+
    move.w [MenuEntry::LEFT,a1,d0.w],[a0]
    subq.w #1,[a0]+
    move.w [MBarHeight].w,[a0]
    subq.w #1,[a0]+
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
    move.w [MBarHeight].w,-[a7]
    Trap SetRecRgn
    pea [DrawingPort::RECTANGLE,a3]
    move.l #MENU_BAR_CORNER << 16 | MENU_BAR_CORNER,-[a7]
    Trap EraseRoundRect
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a3],-[a7]
    moveq #0,d0
    move.w [MBarHeight].w,d0
    subq.w #1,d0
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
    movem.l d3-d6/a3-a4,-[a7]

    ; The Apple menu's title isn't inverted by the alarm then.
    bset #7,[AlarmState].w
    jsr [UseScreenPort,pc]
    bsr EraseMenuBar
    jsr [ClipToScreen,pc]
    moveq #MenuBarList::ENTRIES,d3
    bsr.w GetMenuList
    movea.l a0,a3
    tst.w [a3]
    beq Done

    ; D6 is the base line.
    bsr.w SystemFontHeight
    swap d0
    move.w d0,d6
    addq.w #2,d6
    NextTitle:
    move.w [MenuEntry::LEFT,a3,d3.w],-[a7]
    addq.w #TITLE_INDENT,[a7]
    move.w d6,-[a7]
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
    movem.l [a7]+,d3-d6/a3-a4
    rts
.endproc


;; Draws gray over a title.
;; In: Scratch8 = its rectangle
;; Keeps: d3-d7, a2-a7
.proc GrayTitle
    move.w #GRAY_MODE,-[a7]
    Trap PenMode
    pea [GrayPattern,pc]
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
.endif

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

;; Gets a menu of the menu bar's list. Without it, the computer stops with <MENU_PURGED>.
;; In: d5 = where its entry is in the list, a word
;; Out: a0 = the menu (<MenuRecord>), a1 = its handle
;; Keeps: d0-d7, a2-a7
.proc GetMenu
    bsr GetMenuList
    movea.l [MenuEntry::MENU,a0,d5.w],a1
    tst.l [a1]
    beq StopWithoutMenu
    movea.l [a1],a0
    Return:
    rts
.endproc

;; Gets the menu bar's list. Without it, the computer stops with <MENU_PURGED>.
;; Out: a0 = the list (<MenuBarList>)
;; Keeps: d0-d7, a1-a7
.proc GetMenuList
    movea.l [MenuList].w,a0

    ;; Gets a block.
    ;; In: a0 = its handle
    ;; Out: a0 = its address
    GetBlock:
    tst.l [a0]
    beq StopWithoutMenu
    movea.l [a0],a0
    rts
.endproc

;; Gets the menu bar's list. Without it, the computer stops with <MENU_PURGED>.
;; Out: a1 = the list (<MenuBarList>)
;; Keeps: d0-d7, a0, a2-a7
.proc GetMenuListInA1
    movea.l [MenuList].w,a1
    tst.l [a1]
    beq StopWithoutMenu
    movea.l [a1],a1
    rts
.endproc

;; Stops the computer with <MENU_PURGED>.
.proc StopWithoutMenu
    moveq #MENU_PURGED,d0
    Trap SysError
.endproc


.if SE_ROM
;; Shows a title of the menu bar as usual, by inverting it.
;; In: d0 = where its entry is in the menu bar's list, a word, or 0 for the whole menu bar
;; Keeps: d3-d7, a2-a7
.proc ShowTitlePlain
    moveq #TitleState::PLAIN,d1
    bra ShowTitleSelected::Show
.endproc

;; Inverts a title of the menu bar.
;; In: d0 = where its entry is in the menu bar's list, a word, or 0 for the whole menu bar
;; Keeps: d3-d7, a2-a7
.proc ShowTitleSelected
    moveq #TitleState::SELECTED,d1
    Show:
    swap d1
    move.w d0,d1
    move.w #MenuBarMessage::SHOW_TITLE,d0
    bsr.w CallMenuBar
    rts
.endproc
.else

;; Inverts the title of a menu of the menu bar, in the port in use.
;; In: d1 = its number, a word, or 0 for none
;; Keeps: d3-d7, a2-a7
.proc InvertTitleOf
    bsr.w FindMenu
    beq GetMenu::Return
.endproc

;; Inverts a title of the menu bar, in the port in use.
;; In: d0 = where its entry is in the menu bar's list, a word, or 0 for none
;; Keeps: d3-d7, a2-a7
.proc InvertTitle
    bsr GetMenuListInA1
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
.endif

;; Follows the mouse from the menu bar while the button is held, and opens the menus it comes to, until an item is
;; chosen or not: the MenuSelect trap. An item of a desk accessory goes to it (<SystemMenuRoutine>).
;; In: 4(a7) = where the button was pressed, a point of the screen
;; Out: a7 = without the parameter, (a7) = the menu's number and the item's, a word each, or 0 if none was chosen or the
;;   choice went to a desk accessory, or the menu's number and 0 if <MBarHook>'s routine ended the call, a long that the
;;   caller has made room for
;; Keeps: d3-d7, a2-a6
.proc MenuSelect
    link a6,#MenuSelectFrame::LOCALS
    movem.l d3-d7/a3,-[a7]
    clr.l -[a7]
    Trap HiliteMenu
    clr.l [MenuSelectFrame::RESULT,a6]
    .if SE_ROM = 0
    clr.l [MenuSelectFrame::COVERED,a6]
    .endif
    Trap WaitMouseUp
    tst.b [a7]+
    beq.w Done
    pea [MenuSelectFrame::PORT,a6]
    Trap GetPort
    move.l [WMgrPort].w,-[a7]
    Trap SetPort

    ; D3 is the mouse's point, D4 the open menu's entry in the list, and D5 the entry of the menu that the mouse is at,
    ; which are 0 for none. In the Macintosh SE D5 stays when the mouse goes beside the titles.
    .if SE_ROM
    clr.w d5
    .else
    bsr.w ClipToScreen
    .endif
    clr.w d4
    move.l [MenuSelectFrame::START,a6],d3
    .if SE_ROM
    NextPlace:
    move.w #MenuBarMessage::HIT,d0
    move.l d3,d1
    bsr.w CallMenuBar
    tst.l d0
    bmi.w InMenu
    beq.w Chosen
    move.l d0,d5
    bsr.w GetMenu
    move.w [a0],[MenuSelectFrame::RESULT,a6]
    .else
    bra InBar
    NextPlace:
    moveq #0,d0
    move.w [MBarHeight].w,d0
    swap d0
    cmp.l d0,d3
    bge.w InMenu

    ; Which title is it?
    InBar:
    clr.w d5
    bsr GetMenuList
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
    .endif
    cmp.w d5,d4
    beq.w InMenu

    ; Another than before: closes the menu.
    tst.w d4
    beq Closed
    bsr.w CloseMenu
    move.w d4,d0
    .if SE_ROM
    bsr ShowTitlePlain
    .else
    bsr.w InvertTitle
    .endif
    Closed:
    move.w d5,d4
    .if SE_ROM
    clr.w [MenuSelectFrame::RESULT + 2,a6]
    .else
    clr.l [MenuSelectFrame::RESULT,a6]
    .endif
    tst.w d5
    beq Choose
    .if SE_ROM = 0
    bsr.w GetMenu

    ; Its size has to be found first if the width is below 0.
    tst.l [MenuRecord::WIDTH,a0]
    bpl SizeKnown
    move.l a0,-[a7]
    move.l a1,-[a7]
    Trap CalcMenuSize
    movea.l [a7]+,a0
    SizeKnown:
    move.w [a0],[MenuSelectFrame::RESULT,a6]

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
    move.w [MBarHeight].w,d1
    move.w d1,[a1]+
    move.w d6,[a1]+
    add.w [MenuRecord::HEIGHT,a0],d1
    move.w d1,[a1]+
    add.w [MenuRecord::WIDTH,a0],d6
    move.w d6,[a1]+
    .endif

    ; <MBarHook>'s routine gets the rectangle, which in the Macintosh SE isn't set yet: it is still the last menu's, or
    ; for the first one what was on the stack. It can end the call with a result other than 0. The menu's title stays
    ; inverted then, and the result is the menu's number with item 0.
    move.w d5,d0
    .if SE_ROM
    bsr ShowTitleSelected
    .else
    bsr.w InvertTitle
    .endif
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

    ; The definition procedure inverts the item that the mouse is on, and puts its number in the result.
    Choose:
    beq Chosen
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
    Chosen:
    clr.w -[a7]
    Trap WaitMouseUp
    tst.b [a7]+
    beq Released
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetMouse
    move.l [a7]+,d3
    move.l [MenuHook].w,d0
    beq Hooked
    movea.l d0,a0
    jsr [a0]
    Hooked:
    bra.w NextPlace
    Released:
    tst.w d5
    beq MenuClosed
    bsr.w BlinkItem
    bsr CloseMenu
    MenuClosed:
    tst.w [MenuSelectFrame::RESULT + 2,a6]
    bne TitleDone
    clr.w [MenuSelectFrame::RESULT,a6]
    move.w d5,d0
    .if SE_ROM
    beq TitleDone
    bsr.w ShowTitlePlain
    .else
    bsr.w InvertTitle
    .endif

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
    .if SE_ROM
    moveq #0,d1
    .endif
    rts
    DeskAccessory:
    move.l [MenuSelectFrame::RESULT,a6],-[a7]
    Trap SystemMenu
    clr.l [MenuSelectFrame::RESULT,a6]
    bra RestorePort
.endproc

.if SE_ROM

;; Puts back what was on the screen under the open menu.
;; In: d4 = where its entry is in the menu bar's list, a word
;; Keeps: d3-d7, a2-a7
.proc CloseMenu
    movem.l d4/a2-a4,-[a7]
    move.w #MenuBarMessage::CLOSE_MENU,d0
    move.l d4,d1
    bsr.w CallMenuBar
    movem.l [a7]+,d4/a2-a4
    rts
.endproc

;; Keeps what a menu will cover on the screen, and draws the menu.
;; In: d4 = where its entry is in the menu bar's list, a word, d5 = the same, a6 = <MenuSelectFrame>
;; Out: MenuSelectFrame::MENU = the menu's rectangle
;; Keeps: d3-d7, a2-a7
.proc OpenMenu
    movem.l d4/a2-a4,-[a7]
    move.w #MenuBarMessage::OPEN_MENU,d0
    move.l d4,d1
    bsr.w CallMenuBar
    movea.l d0,a0
    move.l [a0],[MenuSelectFrame::MENU,a6]
    move.l [Rectangle::BOTTOM,a0],[MenuSelectFrame::MENU + Rectangle::BOTTOM,a6]
    pea [MenuSelectFrame::MENU,a6]
    Trap ClipRect

    ; The definition procedure draws the items. The last two parameters are only room.
    clr.w -[a7]
    bsr.w GetMenu
    move.l a1,-[a7]
    pea [MenuSelectFrame::MENU,a6]
    subq.w #8,a7
    bsr GetMenuProcedure
    jsr [a0]
    bsr UnlockProcedure
    movem.l [a7]+,d4/a2-a4
    rts
.endproc
.else

;; Puts back what was on the screen under the open menu.
;; In: a6 = <MenuSelectFrame>
;; Keeps: d3-d6, a2-a7
.proc CloseMenu
    tst.l [MenuSelectFrame::COVERED,a6]
    bne DrawAgain
    movea.l [UnderMenu].w,a0
    move.l [a0],[MenuSelectFrame::KEPT,a6]
    pea [MenuSelectFrame::KEPT,a6]
    movea.l [WMgrPort].w,a0
    pea [DrawingPort::BITS,a0]
    bsr CopyUnderMenu
    movea.l [UnderMenu].w,a0
    Trap DisposHandle
    rts

    ; It isn't kept: the windows are drawn again there.
    DrawAgain:
    subq.w #4,a7
    Trap NewRgn
    move.l [a7],-[a7]
    pea [MenuSelectFrame::COVERED,a6]
    Trap RectRgn
    subq.w #4,a7
    Trap FrontWindow
    move.l [4,a7],-[a7]
    Trap PaintBehind
    Trap DisposRgn
    bsr.w ClipToScreen
    clr.l [MenuSelectFrame::COVERED,a6]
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

;; Goes on for <OpenMenu> without memory for what the menu covers: notes the rectangle.
;; In: a3 = the rectangle
.proc NoRoomToKeep
    move.l [a3]+,[MenuSelectFrame::COVERED,a6]
    move.l [a3],[MenuSelectFrame::COVERED + Rectangle::BOTTOM,a6]
    bra OpenMenu::Draw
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
    move.w [a2]+,[a3]
    addq.w #MENU_FRAME,[a3]+
    move.w [a2]+,[a3]+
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
    bne NoRoomToKeep
    move.l a0,[UnderMenu].w
    move.l [a0],[MenuSelectFrame::KEPT,a6]
    move.l [a3]+,[MenuSelectFrame::KEPT + BitMap::BOUNDS,a6]
    move.l [a3],[MenuSelectFrame::KEPT + BitMap::BOUNDS + Rectangle::BOTTOM,a6]
    movea.l [WMgrPort].w,a0
    pea [DrawingPort::BITS,a0]
    pea [MenuSelectFrame::KEPT,a6]
    bsr CopyUnderMenu
    Draw:
    move.l a4,-[a7]
    Trap EraseRect
    subq.w #2,a7
    move.l a4,-[a7]
    Trap EmptyRect
    tst.b [a7]+
    bne Done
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
    Done:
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
.endif

;; Gets a menu's definition procedure into memory, and locks it.
;; In: a0 = the menu (<MenuRecord>)
;; Out: a0 = the procedure's address, or that of <NoProcedure> if the menu has none
;; Keeps: d3-d7, a2-a7
.proc GetMenuProcedure
    move.l [MenuRecord::DEFINITION,a0],d0
    lea [NoProcedure,pc],a0
    beq Done
    movea.l d0,a0
    move.l a0,-[a7]
    Trap LoadResource
    .if SE_ROM
    Trap HLock
    .else
    bset #LOCKED_BIT,[a0]
    .endif
    movea.l [a0],a0
    Done:
    rts
.endproc

;; Takes the place of a menu's definition procedure and does nothing. It takes only 12 of the 18 bytes of parameters
;; from the stack.
;; In: 4(a7) = the parameters
;; Out: a7 = without the last 12 bytes of them
;; Keeps: d0-d7, a1-a6
.proc NoProcedure
    movea.l [a7]+,a0
    adda.w #12,a7
    jmp [a0]
.endproc

;; Unlocks the definition procedure of a menu of the menu bar.
;; In: d5 = where the menu's entry is in the list, a word
;; Keeps: d1-d7, a2-a7
.proc UnlockProcedure
    bsr.w GetMenu

    ;; Unlocks a menu's definition procedure.
    ;; In: a0 = the menu (<MenuRecord>)
    OfMenu:
    move.l [MenuRecord::DEFINITION,a0],d0
    beq Done
    movea.l d0,a0
    .if SE_ROM
    Trap HUnlock
    .else
    bclr #LOCKED_BIT,[a0]
    .endif
    Done:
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
    bsr.w GetMenuList

    ;; Copies a list.
    ;; In: a0 = the list (<MenuBarList>), a1 = where to put it
    Copy:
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
    bsr.w GetMenuList::GetBlock
    bsr.w GetMenuListInA1
    move.l [a7]+,[a7]
    bra GetMenuBar::Copy
.endproc

;; Frees a menu's memory: the DisposMenu trap.
;; In: 4(a7) = the menu's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc DisposMenu
    movea.l [4,a7],a0
    btst #RESOURCE_BLOCK_BIT,[a0]
    beq NotResource
    move.l a0,-[a7]
    Trap ReleaseResource
    bra Freed
    NotResource:
    Trap DisposHandle
    Freed:
    move.l [a7]+,[a7]
    rts
.endproc

;; Inverts a menu's title, or the whole menu bar: the FlashMenuBar trap.
;; In: 4(a7) = the menu's number, a word, or 0 for the menu bar
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc FlashMenuBarRoutine
    move.l d4,-[a7]

    ; The port's clipping region is copied, and put back at the end. The parameters for that are pushed first.
    movea.l [WMgrPort].w,a0
    movea.l [DrawingPort::CLIP,a0],a0
    move.l a0,-[a7]
    Trap HandToHand
    move.l [a7]+,d0
    move.l a0,-[a7]
    move.l a0,-[a7]
    move.l d0,-[a7]
    .if SE_ROM = 0
    jsr [UseScreenPort,pc]
    bsr.w ClipToScreen
    .endif
    move.w [$0014,a7],d1
    beq WholeBar
    .if SE_ROM
    bsr.w FindMenu
    beq Restore
    cmp.w [TheMenu].w,d1
    beq IsSelected
    bsr.w ShowTitleSelected
    bra Restore
    IsSelected:
    bsr.w ShowTitlePlain
    Restore:
    .else
    bsr.w InvertTitleOf
    Restore:
    jsr [RestorePort,pc]
    .endif
    Trap CopyRgn
    Trap DisposRgn
    move.l [a7]+,d4
    bra.w DeleteMenu::DropWord
    WholeBar:
    .if SE_ROM
    moveq #0,d0

    ; What this turns over is part of the last open menu's rectangle too.
    not.w [OpenMenuRectangle + Rectangle::BOTTOM].w
    beq BarPlain
    bsr.w ShowTitleSelected
    .else
    movea.l [WMgrPort].w,a0
    pea [DrawingPort::RECTANGLE,a0]
    move.l [DrawingPort::CLIP,a0],-[a7]
    clr.l -[a7]
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a0],-[a7]
    move.w #FLASH_LINES,-[a7]
    Trap SetRecRgn
    move.l #MENU_BAR_CORNER << 16 | MENU_BAR_CORNER,-[a7]
    Trap InverRoundRect
    .endif
    bra Restore
    .if SE_ROM
    BarPlain:
    bsr.w ShowTitlePlain
    bra Restore
    .endif
.endproc

.if SE_ROM

;; Calls the menu bar's definition procedure, always the ROM's own (<MenuBarDefinition>).
;; In: d0 = one of <MenuBarMessage>, a word, d1 = its parameter, a long
;; Out: d0 = the result, a long, MenuBarProcedure = the procedure's handle
;; Keeps: d3-d7, a2-a7
.proc CallMenuBar
    clr.l -[a7]
    movea.l [MenuList].w,a0
    movea.l [a0],a0
    move.w [MenuBarList::VARIANT,a0],-[a7]
    move.w d0,-[a7]
    move.l d1,-[a7]
    subq.w #4,a7
    move.l #MENU_BAR_TYPE,-[a7]
    clr.w -[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResource
    move.l [a7]+,[MenuBarProcedure].w
    movea.l [MenuBarProcedure].w,a0
    Trap HLock
    movea.l [MenuBarProcedure].w,a0
    movea.l [a0],a0
    jsr [a0]
    movea.l [MenuBarProcedure].w,a0
    Trap HUnlock
    move.l [a7]+,d0
    rts
.endproc
.endif

;; Finds an item of a menu.
;; In: a0 = the menu (<MenuRecord>), d0 = the item, a word, from 1 on
;; Out: a0 = the item's text, a string, a1 = its <ItemMarks>; or if there is none a0 = 0, a1 = 0, d0 = 0, zero = set,
;;   d1 = where the items end, if the number is above 0
;; Keeps: d2-d7, a2-a7
.proc FindItem
    tst.w d0
    ble None
    moveq #0,d1
    lea [MenuRecord::TITLE,a0],a1
    move.b [a1]+,d1
    adda.w d1,a1
    NextItem:
    subq.w #1,d0
    beq Found
    move.b [a1],d1
    beq None
    addq.w #ITEM_BYTES,d1
    adda.w d1,a1
    bra NextItem
    None:
    move.l a1,d1
    suba.l a0,a0
    movea.l a0,a1
    move.l a0,d0
    rts
    Found:
    tst.b [a1]
    beq None
    movea.l a1,a0
    move.b [a1]+,d1
    adda.w d1,a1
    rts
.endproc

;; Changes one of an item's <ItemMarks>. As any but <ItemMarks::MARK> can change the menu's size, that is found again
;; before the menu is opened.
;; In: 4(a7) = the byte, in a word's low half, 6(a7) = the item, a word, 8(a7) = the menu's handle, d2 = one of
;;   <ItemMarks>, a word
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc SetItemMark
    movea.l [8,a7],a0
    movea.l [a0],a0
    move.w [6,a7],d0
    bsr FindItem
    beq Done
    move.b [4 + 1,a7],[0,a1,d2.w]
    subq.w #ItemMarks::MARK,d2
    beq Done
    move.l [8,a7],-[a7]
    bsr.w ForgetSize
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
    bsr FindItem
    movea.l [4,a7],a0
    clr.b [a0]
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

;; Changes a letter to a capital without a mark.
;; In: d0 = the character, a byte
;; Out: d0 = the capital, a byte
;; Keeps: d1-d7, a1-a7
.proc MakeCapital
    move.b d0,-[a7]
    movea.l a7,a0
    moveq #1,d0
    Trap UprString, IGNORE_MARKS
    move.b [a7]+,d0
    rts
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
    move.b [4 * 4 + 4 + 1,a7],d0
    bsr MakeCapital
    move.b d0,d4

    ; From the menu bar's last menu to the first.
    bsr.w GetMenuList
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
    bsr.w FindItem
    beq MenuDone
    move.b [ItemMarks::COMMAND,a1],d0
    bsr MakeCapital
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
    bsr.w FindItem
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

;; Has a menu's size found again before the menu is opened.
;; In: 4(a7) = the menu's handle
;; Out: a7 = without the parameter
;; Keeps: d0-d7, a1-a6
.proc ForgetSize
    movea.l [4,a7],a0
    movea.l [a0],a0
    move.l #-1,[MenuRecord::WIDTH,a0]
    bra CalcMenuSize::DropParameter
.endproc

;; Has a menu's definition procedure find its size: the CalcMenuSize trap.
;; In: 4(a7) = the menu's handle
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc CalcMenuSize
    move.w #MenuMessage::SIZE,-[a7]
    movea.l [2 + 4,a7],a0
    move.l a0,-[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    movea.l [a0],a0
    bsr.w GetMenuProcedure
    jsr [a0]
    movea.l [4,a7],a0
    movea.l [a0],a0
    bsr.w UnlockProcedure::OfMenu
    DropParameter:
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
    move.w #LOOK_IN_ROM,[RomMapInsert].w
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

;; Adds items to a menu's end: the AppendMenu trap. It goes on into <InsMenuItem>, with one more parameter.
;; In: 4(a7) = the items' text, as for <InsMenuItem>, 8(a7) = the menu's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc AppendMenu
    movea.l [a7]+,a0
    move.w #AFTER_LAST_ITEM,-[a7]
    move.l a0,-[a7]
.endproc

;; Puts items in a menu: the InsMenuItem trap. The text has a semicolon or a return between two items, and characters
;; that aren't shown: a circumflex and a digit for an icon, a slash and the key for the Command key, an exclamation mark
;; and a mark, a less-than sign and a letter for the style (<StyleLetters>), and a left parenthesis for an item that
;; can't be used. Each of several items goes where the first went, so they come out the other way round, unless that
;; number is so large that each goes to the end.
;; In: 4(a7) = the item that they go behind, a word, or 0 for the first place, 6(a7) = the items' text, a string that
;;   isn't empty, 10(a7) = the menu's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc InsMenuItem
    link a6,#NewItemFrame::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    movea.l [NewItemFrame::ITEMS,a6],a4
    movea.l [NewItemFrame::MENU,a6],a3
    move.w [NewItemFrame::AFTER,a6],d6
    addq.w #1,d6
    bsr AddItems
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    bra.w GetItemMark::DropTenBytes
.endproc

;; Puts items in a menu from their text.
;; In: a4 = the text, a string that isn't empty, a3 = the menu's handle, d6 = the first item's number, a word,
;;   a6 = <NewItemFrame>
;; Keeps: d6-d7, a3, a5-a7
.proc AddItems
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
    bsr.w ForgetSize
    rts
.endproc

;; Starts a new item, without marks and text.
;; In: a6 = <NewItemFrame>
;; Keeps: d0-d7, a1-a7
.proc StartItem
    lea [NewItemFrame::MARKS,a6],a0
    clr.l [a0]+
    clr.l [a0]
    rts
.endproc

;; The characters with a meaning in items' text: first those that a mark follows, in the order of <ItemMarks>, then
;; those that end an item, and last the one for an item that can't be used.
ItemCodes:
    .byte "^/!<", RETURN, ";("

;; The letters for an item's style: bold, italic, underlined, outlined and with a shadow, by <TextStyle>'s bits.
.if SE_ROM = 0
StyleLetters:
    .byte "BIUOS"
.endif


.if SE_ROM
StyleLetters:
    .byte $42, $49, $55, $4F, $53
.endif
;; Takes a character of an item's text.
;; In: d0 = the character, a byte, a3 = the menu's handle, d6 = the item's number, a word, a6 = <NewItemFrame>
;; Keeps: d3-d4, d6-d7, a3-a7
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

;; Puts the item in the menu, if it has any text, and starts the next.
;; In: a3 = the menu's handle, d6 = the item's number, a word, a6 = <NewItemFrame>
;; Keeps: d3-d4, d6-d7, a3-a7
.proc EndItem
    move.w [NewItemFrame::LENGTH,a6],d0
    beq Done
    bsr InsertItem
    bsr.w StartItem
    Done:
    rts
.endproc

;; Finds the number of a new item, which is at most the last item's and 1.
;; In: d6 = the number asked for, a word, a3 = the menu's handle
;; Out: d5 = the number, a word
;; Keeps: d3-d4, d6-d7, a2-a7
.proc LimitItem
    move.w d6,d5
    subq.w #2,a7
    move.l a3,-[a7]
    Trap CountMItems
    move.w [a7]+,d0
    addq.w #1,d0
    cmp.w d0,d5
    ble Done
    move.w d0,d5
    Done:
    rts
.endproc

;; Puts an item in a menu.
;; In: a3 = the menu's handle, d6 = the item's number, a word, a6 = <NewItemFrame>
;; Out: d5 = the item's number, a word
;; Keeps: d3-d4, d6-d7, a3-a7
.proc InsertItem
    bsr LimitItem
    move.w d5,d0
    movea.l [a3],a0
    bsr.w FindItem
    beq Insert
    move.l a0,d1
    movea.l [a3],a0
    bsr OpenItemBit

    ; The marks go behind the text, and before it the low byte of the length makes it a string.
    Insert:
    lea [NewItemFrame::TEXT,a6],a0
    movea.l a0,a2
    move.w [NewItemFrame::LENGTH,a6],d2
    adda.w d2,a0
    lea [NewItemFrame::MARKS,a6],a1
    moveq #ITEM_MARKS_BYTES - 1,d0
    NextMark:
    move.b [a1]+,[a0]+
    dbf d0,NextMark
    subq.w #1,a2
    addq.w #ITEM_BYTES,d2
    ext.l d2
    movea.l d1,a1
    suba.l [a3],a1

    ; <Munger> puts it in without looking for or taking out anything.
    subq.w #4,a7
    move.l a3,-[a7]
    move.l a1,-[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.l a2,-[a7]
    move.l d2,-[a7]
    Trap Munger
    addq.w #4,a7
    tst.b [NewItemFrame::DISABLED,a6]
    beq Done
    move.l a3,-[a7]
    move.w d5,-[a7]
    bsr.w DisableItem
    Done:
    rts
.endproc

;; Makes a place for a new item in the bits of those that can be used. It isn't checked if the item has a bit: from item
;; 33 on, this mixes up the others'.
;; In: a0 = the menu (<MenuRecord>), d5 = the item, a word, from 1 to 31
;; Keeps: d1, d3-d7, a0-a7
.proc OpenItemBit
    move.l [MenuRecord::ENABLED,a0],d2
    ror.l d5,d2

    ; The rest of the turn goes through the extend flag, which the subtraction sets: that is the new bit.
    move.w d5,d0
    subi.w #32,d0
    neg.w d0
    roxr.l d0,d2
    move.l d2,[MenuRecord::ENABLED,a0]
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

;; Takes an item out of a menu: the DelMenuItem trap.
;; In: 4(a7) = the item, a word, 6(a7) = the menu's handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc DelMenuItem
    ; The return address once more is room, so that the parameters are where <SetItem> has them.
    move.l [a7],-[a7]
    movem.l d3-d4/a2-a4,-[a7]
    movea.l [$001E,a7],a3
    movea.l [a3],a0
    move.w [$001C,a7],d0

    ; Its bit goes out of those of the items that can be used, and one that is set comes in at the top. From item 33 on,
    ; this mixes up the others'.
    move.l [MenuRecord::ENABLED,a0],d1
    move.w d0,d2
    subi.w #32,d2
    neg.w d2
    roxl.l d2,d1
    rol.l d0,d1
    move.l d1,[MenuRecord::ENABLED,a0]
    bsr.w FindItem
    beq SetItem::Done
    moveq #ITEM_BYTES,d4
    moveq #0,d2
    movea.l d2,a2
    bra SetItem::Replace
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
    bsr.w FindItem
    beq Done

    ; The text is replaced with its length, but not the marks.
    moveq #1,d4
    moveq #1,d2
    add.b [a2],d2
    Replace:
    movea.l a0,a4
    suba.l [a3],a4
    add.b [a0],d4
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
    bsr.w ForgetSize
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

;; Puts the names of all resources of a type in a menu, sorted: the InsertResMenu trap. Names that start with a period
;; or a percent sign are left out, and a name that the search for its place among the items from the first new one on
;; meets. For fonts, those of the families and those of the fonts are sorted together.
;; In: 4(a7) = the item that they go behind, a word, or 0 for the first place, 6(a7) = the type, 10(a7) = the menu's
;;   handle
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc InsertResMenu
    cmpi.l #FONT_RESOURCE,[4 + 2,a7]
    bne TypeKnown
    move.b #'D',[4 + 2 + 3,a7]
    TypeKnown:
    link a6,#NewItemFrame::LOCALS
    movem.l d3-d7/a2-a4,-[a7]

    ; Only the names are wanted, not the resources.
    move.w [ResLoad].w,-[a7]
    clr.w [ResLoad].w
    bsr.w StartItem
    movea.l [NewItemFrame::MENU,a6],a3
    move.w [NewItemFrame::AFTER,a6],d6
    addq.w #1,d6

    ; D5 is the first new item, and D7 is D5 plus the number of items added.
    bsr.w LimitItem
    move.w d5,d7
    NextType:
    subq.w #2,a7
    move.l [NewItemFrame::ITEMS,a6],-[a7]
    Trap CountResources
    move.w [a7]+,d4
    .if SE_ROM
    beq TypeDone
    .else
    beq.w TypeDone
    .endif
    moveq #1,d3
    NextResource:
    subq.w #4,a7
    move.l [NewItemFrame::ITEMS,a6],-[a7]
    move.w d3,-[a7]
    Trap GetIndResource
    lea [NewItemFrame::LENGTH + 1,a6],a4
    clr.l -[a7]
    clr.l -[a7]
    move.l a4,-[a7]
    Trap GetResInfo
    tst.b [a4]
    beq NameDone
    cmpi.b #'.',[1,a4]
    beq NameDone
    cmpi.b #'%',[1,a4]
    beq NameDone

    ; Its place among the items from the first new one to the menu's end, or in the Macintosh SE among the new ones, by
    ; the names' order. The first name goes there without a comparison. D6 is the item it is compared with.
    move.w d5,d6
    cmp.w d7,d6
    beq PlaceFound
    movea.l [a3],a0
    move.w d6,d0
    bsr.w FindItem
    movea.l a0,a2
    NextItem:
    tst.b [a2]
    beq PlaceFound
    movea.l a2,a0

    ; The two lengths go in D0's halves.
    movea.l a4,a1
    moveq #0,d0
    move.b [a0]+,d0
    swap d0
    move.b [a1]+,d0
    Trap RelString
    bgt PlaceFound
    beq NameDone
    .if SE_ROM
    cmp.w d7,d6
    beq PlaceFound
    .endif
    moveq #0,d0
    move.b [a2],d0
    addq.w #ITEM_BYTES,d0
    adda.l d0,a2
    addq.w #1,d6
    bra NextItem
    PlaceFound:
    move.w d5,-[a7]
    bsr.w EndItem
    move.w [a7]+,d5
    addq.w #1,d7
    NameDone:
    addq.w #1,d3
    cmp.w d4,d3
    ble NextResource
    TypeDone:
    cmpi.l #FAMILY_RESOURCE,[NewItemFrame::ITEMS,a6]
    bne AllDone
    move.b #'T',[NewItemFrame::ITEMS + 3,a6]
    bra.w NextType
    AllDone:
    move.l a3,-[a7]

    ; <ResLoad>'s value was pushed at the start.
    Trap CalcMenuSize
    Trap SetResLoad
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    bra.w GetItemMark::DropTenBytes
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
    bsr.w FindItem
    bne NextItem
    subq.w #1,d2
    move.w d2,[8,a7]
    move.l [a7]+,[a7]
    rts
.endproc
