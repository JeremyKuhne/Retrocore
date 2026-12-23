; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the menus' definition procedure ($41BF38-$41C33D and $438DFA-$439209)
;;
;; The resource 'MDEF' 0, version 4, which draws a menu's items, says which one the mouse is at, and measures a menu.
;; The Menu Manager calls it with a <MenuMessage>. An item has a text, and can have an icon, a mark at the left, a key
;; for the keyboard and a style of its own.
;;
;; A menu that is too long for the screen scrolls while the mouse is above or below it: <MenuTopItem> is the first item
;; that is seen, or in the Macintosh SE the line of the screen where the first item starts.

;; The stack of the definition procedure, as offsets from A6: the font's measures as <GetFontInfo> gives them, then a
;; line's height in place of <FontInfo::LEADING>, and the parameters.
.enum MenuDefinitionCall
    ASCENT = -8
    DESCENT = -6
    WIDEST = -4
    LINE = -2
    ;; The address of the item's number, a word: for <MenuMessage::CHOOSE> the one that is chosen now, and the new one.
    ITEM = 8
    ;; Where the mouse is: a point.
    POINT = 12
    ;; The address of the menu's rectangle on the screen.
    RECTANGLE = 16
    ;; The menu's handle.
    MENU = 20
    ;; One of <MenuMessage>: a word.
    MESSAGE = 24
.endenum

;; How many bytes the parameters have.
MENU_DEFINITION_PARAMETERS = 18

;; The menu bar's height, for a ROM without <MBarHeight>.
MENU_BAR_LINES = 20

;; The last item that has a bit of its own in <MenuRecord::ENABLED>.
LAST_ENABLED_ITEM = 31

;; How many lines an item with an icon has, and how many points the icon takes at the item's side.
ICON_ITEM_LINES = 36
ICON_ITEM_WIDTH = 40

;; The number of the resource for an item's icon 0.
FIRST_ITEM_ICON = 256

;; The width of the widest character of the system's font.
CHICAGO_WIDEST = 14

;; The character of the key's sign.
COMMAND_SIGN = $11

;; The bit of an item's number, for <InvertItem>, to make the item gray.
GRAY_ITEM = $8000

;; The first character of an item that is a line.
LINE_ITEM = '-'

    .if SE_ROM
    RomBlock 16, MenuDefinition, RoundedWindowDefinition
    .else
    RomBlock 6, MenuDefinition, WindowDefinition
    .endif

;; Draws a menu, chooses an item, or measures a menu.
;; In: 4(a7) = the address of the item's number, 8(a7) = the mouse's point, 12(a7) = the address of the menu's
;;   rectangle, 16(a7) = the menu's handle, 20(a7) = one of <MenuMessage>, a word
;; Out: d0-d2, a0-a1 = changed
.proc MenuDefinition
    bra Start
    .dbyt 0
    .byte "MDEF"
    .dbyt 0, 4 ; its number and version
    Start:
    link a6,#-8
    movem.l d3-d7/a2-a4,-[a7]
    movea.l [MenuDefinitionCall::MENU,a6],a3
    move.w [MenuDefinitionCall::MESSAGE,a6],d0
    beq.w DrawMenu
    subq.w #MenuMessage::CHOOSE,d0
    bne.w MeasureMenu

    ; Chooses an item. D3 is the one until now, and D4 the first one that is seen, or in the Macintosh SE
    ; the line where the first item starts.
    bsr.w GetFont
    movea.l [MenuDefinitionCall::ITEM,a6],a4
    move.w [a4],d3
    clr.w [a4]
    movea.l [MenuDefinitionCall::RECTANGLE,a6],a2
    move.w [MenuTopItem].w,d4
    move.l [MenuDefinitionCall::POINT,a6],d5
    .if SE_ROM
    beq.w Chosen
    .else
    beq Chosen
    .endif
    clr.w -[a7]
    move.l d5,-[a7]
    move.l a2,-[a7]
    Trap PtInRect
    tst.b [a7]+
    bne InMenu

    ; The mouse isn't in the menu. Above and below it, the menu scrolls by a line, if there are more items.
    move.w [MenuDefinitionCall::LINE,a6],d7
    swap d5
    cmp.w [a2],d5
    bge CheckBelow
    .if SE_ROM
    add.w d7,d4
    cmp.w [a2],d4
    bgt Chosen
    .else
    subq.w #1,d4
    ble Chosen
    .endif
    Scroll:
    move.w d3,d0
    bsr.w InvertItem
    move.w d4,[MenuTopItem].w
    clr.l -[a7]
    Trap NewRgn
    .if SE_ROM
    move.l [a7],d6
    clr.l -[a7]
    Trap NewRgn
    .else
    move.l [a7],d0
    .endif
    move.l a2,-[a7]
    clr.w -[a7]
    move.w d7,-[a7]
    .if SE_ROM
    move.l d6,-[a7]
    .else
    move.l d0,-[a7]
    .endif
    Trap ScrollRect
    .if SE_ROM
    move.l [a7],-[a7]
    Trap GetClip
    move.l d6,-[a7]
    Trap SetClip
    .else
    Trap DisposRgn
    .endif
    bsr.w DrawMenu::DrawItems
    .if SE_ROM
    move.l [a7],-[a7]
    Trap SetClip
    Trap DisposRgn
    Trap DisposRgn
    .endif
    bra Done
    CheckBelow:
    .if SE_ROM
    move.w [Rectangle::BOTTOM,a2],d0
    cmp.w d0,d5
    .else
    cmp.w [Rectangle::BOTTOM,a2],d5
    .endif
    blt Chosen
    .if SE_ROM
    cmp.w [MenuAtEnd].w,d0
    bge Chosen
    .else
    tst.w [MenuAtEnd].w
    bne Chosen
    .endif
    neg.w d7
    .if SE_ROM
    add.w d7,d4
    .else
    addq.w #1,d4
    .endif
    bra Scroll

    ; D2 becomes the bottom of each item in turn.
    InMenu:
    .if SE_ROM
    move.w d4,d2
    moveq #1,d4
    .else
    bsr GetTop
    move.w d0,d2
    .endif
    NextItem:
    movea.l [a3],a0
    move.w d4,d0
    bsr.w FindMenuItem
    beq Chosen
    bsr GetHeight
    add.w d0,d2
    cmp.w [MenuDefinitionCall::POINT,a6],d2 ; Down is the point's first word.
    bgt Found
    addq.w #1,d4
    bra NextItem
    Found:
    bsr IsEnabled
    beq Chosen
    move.w d4,[a4]
    Chosen:
    cmp.w [a4],d3
    beq Done
    move.w d3,d0
    bsr InvertItem
    move.w [a4],d0
    bsr InvertItem
    Done:
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #MENU_DEFINITION_PARAMETERS,a7
    jmp [a0]

    .if SE_ROM = 0
    ;; Gets how high the menu bar is, where the first item starts.
    ;; Out: d0 = the height, a word
    ;; Keeps: d1-d7, a0-a7
    GetTop:
    tst.w [ROM85].w
    bmi OldRom
    move.w [MBarHeight].w,d0
    bne HasTop
    OldRom:
    move.w #MENU_BAR_LINES,d0
    HasTop:
    rts
    .endif

    ;; Gets the font's measures into <MenuDefinitionCall>.
    ;; In: a6 = <MenuDefinitionCall>
    ;; Out: d0-d2, a0-a2 = changed
    GetFont:
    lea [MenuDefinitionCall::ASCENT,a6],a2
    move.l a2,-[a7]
    Trap GetFontInfo
    move.w [a2]+,d0
    add.w [a2]+,d0
    cmpi.w #CHICAGO_WIDEST,[a2]
    bne WidestSet
    subq.w #2,[a2]
    WidestSet:
    addq.w #2,a2
    add.w d0,[a2]
    rts

    ;; Gets how many lines an item has.
    ;; In: a1 = its <ItemMarks>, a6 = <MenuDefinitionCall>
    ;; Out: d0 = the number, a word
    ;; Keeps: d1-d7, a0-a7
    GetHeight:
    move.w [MenuDefinitionCall::LINE,a6],d0
    tst.b [a1]
    beq HeightKnown
    moveq #ICON_ITEM_LINES,d0
    HeightKnown:
    rts

    ;; Checks whether an item and its menu can be chosen. For an item after <LAST_ENABLED_ITEM> the Macintosh
    ;; Plus goes by the bit of the item 32 before. The SE is to go by the menu only, but by a mistake jumps over the
    ;; load of the menu's bits too, and looks at what the caller has in D0.
    ;; In: d4 = its number, a word, a3 = the menu's handle, d0 = in the Macintosh SE, bit 0 for an item after
    ;;   <LAST_ENABLED_ITEM>
    ;; Out: zero = set if not, d0, a0 = changed
    ;; Keeps: d1-d7, a1-a7
    IsEnabled:
    .if SE_ROM
    cmpi.w #LAST_ENABLED_ITEM,d4
    bgt CheckMenu
    .endif
    movea.l [a3],a0
    move.l [MenuRecord::ENABLED,a0],d0
    btst d4,d0
    beq EnabledKnown
    .if SE_ROM
    CheckMenu:
    .endif
    btst #0,d0
    EnabledKnown:
    rts
.endproc

;; Inverts an item, to show that it is chosen or isn't any more, or makes it gray.
;; In: d0 = its number, 0 for none, with <GRAY_ITEM> to make it gray, a word, a3 = the menu's handle,
;;   a6 = <MenuDefinitionCall>
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc InvertItem
    movem.l d3-d4,-[a7]
    move.w d0,d3
    beq Done
    .if SE_ROM
    move.w [MenuTopItem].w,d2
    moveq #1,d4
    .else
    bsr MenuDefinition::GetTop
    move.w d0,d2
    move.w [MenuTopItem].w,d4
    .endif
    NextItem:
    move.w d4,d0
    movea.l [a3],a0
    bsr.w FindMenuItem
    bsr MenuDefinition::GetHeight
    cmp.b d3,d4
    beq Found
    add.w d0,d2
    addq.w #1,d4
    bra NextItem
    Found:
    move.b [1,a0],d1 ; the text's first character
    lea [Scratch8].w,a0
    movea.l [MenuDefinitionCall::RECTANGLE,a6],a1
    move.l [a1]+,[a0]
    move.l [a1],[Rectangle::BOTTOM,a0]
    move.w d2,[a0]
    add.w d0,d2
    move.w d2,[Rectangle::BOTTOM,a0]
    tst.w d3
    bmi Gray
    move.l a0,-[a7]
    Trap InverRect
    Done:
    movem.l [a7]+,d3-d4
    rts
    Gray:
    cmpi.b #LINE_ITEM,d1
    beq Done
    bsr.w GrayRectangle
    bra Done
.endproc

;; Takes the place for a part of an item from its line, at the side where the text starts.
;; In: d0 = the part's width, a word, d5 = the line's left end, a word, d6 = its right one, a word
;; Out: d2 = where the part goes, a word, d5 or d6 = the line's new end, words
;; Keeps: d0-d1, d3-d4, d7, a0-a7
.proc TakeWidth
    move.w d5,d2
    addq.w #2,d2
    add.w d0,d5
    tst.b [MenuTextSide + 1].w
    bpl Done
    sub.w d0,d6
    sub.w d0,d5
    move.w d6,d2
    Done:
    rts
.endproc

;; Draws the menu, from its first item on.
.proc DrawMenu
    .if SE_ROM
    movea.l [MenuDefinitionCall::RECTANGLE,a6],a0
    move.w [a0],[MenuTopItem].w
    .else
    move.w #1,[MenuTopItem].w
    .endif
    bsr DrawItems
    bra.w MenuDefinition::Done
    AtEnd:
    .if SE_ROM
    sub.w [MenuDefinitionCall::ASCENT,a6],d3
    move.w d3,[MenuAtEnd].w
    movem.l [a7]+,d3-d6/a4
    .else
    st [MenuAtEnd].w
    Done:
    movem.l [a7]+,d3-d4/a4
    .endif
    rts

    ;; Draws the items from <MenuTopItem> on, as many as there is room for. In the Macintosh SE that is where the first
    ;; item goes, and all are drawn.
    ;; In: a3 = the menu's handle, a6 = <MenuDefinitionCall>
    ;; Out: d0-d2, d5-d7, a0-a2 = changed
    ;; Keeps: d3-d4, a3-a7
    DrawItems:
    .if SE_ROM
    movem.l d3-d6/a4,-[a7]
    .else
    movem.l d3-d4/a4,-[a7]
    clr.w [MenuAtEnd].w
    .endif
    bsr.w MenuDefinition::GetFont
    .if SE_ROM
    moveq #1,d4
    move.w [MenuTopItem].w,d3
    .else
    move.w [MenuTopItem].w,d4
    bsr.w MenuDefinition::GetTop
    move.w d0,d3
    .endif
    add.w [MenuDefinitionCall::ASCENT,a6],d3

    ; D5 and D6 are the item's left and right ends, D2 in the Macintosh Plus the menu's bottom, D3 the text's line, and
    ; D4 the number.
    NextItem:
    movea.l [MenuDefinitionCall::RECTANGLE,a6],a0
    move.l [a0]+,d5
    .if SE_ROM
    move.l [a0],d6
    .else
    move.w [a0]+,d2
    move.w [a0],d6
    .endif
    move.w d4,d0
    movea.l [a3],a0
    bsr.w FindMenuItem
    beq AtEnd
    .if SE_ROM = 0
    cmp.w d2,d3
    bge Done
    .endif
    movea.l a0,a2 ; Its text and its marks.
    movea.l a1,a4
    move.b [ItemMarks::STYLE,a4],d0
    cmpi.b #LINE_ITEM,[1,a2]
    beq.w DrawLine
    move.b [a4],d0
    beq DrawMark

    ; Beside an icon the text is in the middle.
    moveq #ICON_ITEM_LINES,d0
    sub.w [MenuDefinitionCall::LINE,a6],d0
    move.w d0,d7
    lsr.w #1,d0
    add.w d0,d3
    DrawMark:
    move.w [MenuDefinitionCall::WIDEST,a6],d0
    .if SE_ROM
    bsr TakeWidth
    .else
    bsr.w TakeWidth
    .endif
    tst.b [ItemMarks::MARK,a4]
    beq DrawIcon
    move.w d2,-[a7]
    move.w d3,-[a7]
    Trap MoveTo
    clr.w d0
    move.b [ItemMarks::MARK,a4],d0
    move.w d0,-[a7]
    Trap DrawChar
    DrawIcon:
    tst.b [a4]
    beq DrawKey
    moveq #ICON_ITEM_WIDTH,d0
    bsr.w TakeWidth
    lea [Scratch8].w,a0
    move.l a0,-[a7]
    move.w d3,d1
    move.w d7,d0
    lsr.w #1,d0
    sub.w d0,d1
    sub.w [MenuDefinitionCall::ASCENT,a6],d1
    addq.w #2,d1
    move.w d1,[a0]+
    move.w d2,[a0]
    addq.w #3,[a0]+
    move.l [-4,a0],[a0]
    addi.w #ICON_POINTS,[a0]+
    addi.w #ICON_POINTS,[a0]

    ; The icon may be missing: then this draws nothing.
    clr.l -[a7]
    move.l #ICON_RESOURCE,-[a7]
    move.w #FIRST_ITEM_ICON,d0
    move.b [a4],d0
    move.w d0,-[a7]
    Trap GetResource
    Trap PlotIcon
    DrawKey:
    tst.b [ItemMarks::COMMAND,a4]
    beq DrawText
    move.w [MenuDefinitionCall::WIDEST,a6],d0
    add.w d0,d0
    sub.w d0,d6
    move.w d6,-[a7]
    tst.b [MenuTextSide + 1].w
    bpl KeyPlaced
    move.w d5,[a7]
    addq.w #2,[a7]
    add.w d0,d5
    add.w d0,d6
    KeyPlaced:
    move.w d3,-[a7]
    Trap MoveTo
    move.w #COMMAND_SIGN,-[a7]
    Trap DrawChar
    clr.w d0
    move.b [ItemMarks::COMMAND,a4],d0
    move.w d0,-[a7]
    Trap DrawChar
    clr.w -[a7]
    Trap TextFace
    DrawText:
    clr.w d0
    move.b [ItemMarks::STYLE,a4],d0
    move.w d0,-[a7]
    Trap TextFace
    move.b [MenuTextSide + 1].w,d1
    ext.w d1
    bne DrawAtSide
    move.w d5,-[a7]
    move.w d3,-[a7]
    Trap MoveTo
    move.l a2,-[a7]
    Trap DrawString
    bra TextDrawn
    DrawAtSide:
    lea [Scratch8].w,a0
    subq.w #1,d5
    move.w d3,[a0]
    move.w [MenuDefinitionCall::ASCENT,a6],d0
    sub.w d0,[a0]+
    move.w d5,[a0]+
    move.w d3,[a0]
    move.w [MenuDefinitionCall::DESCENT,a6],d0
    add.w d0,[a0]+
    move.w d6,[a0]
    moveq #0,d0
    move.b [a2]+,d0
    move.l a2,-[a7]
    move.l d0,-[a7]
    pea [Scratch8].w
    move.w d1,-[a7]
    Trap TextBox
    TextDrawn:
    clr.w -[a7]
    Trap TextFace
    bsr.w MenuDefinition::IsEnabled
    bne GoToNext
    move.w d4,d0
    ori.w #GRAY_ITEM,d0
    bsr.w InvertItem
    GoToNext:
    tst.b [a4]
    beq AddLine
    move.w d7,d0
    lsr.w #1,d0
    sub.w d0,d7
    add.w d7,d3
    AddLine:
    add.w [MenuDefinitionCall::LINE,a6],d3
    addq.w #1,d4
    bra.w NextItem

    ; A line in gray through the middle of the item's place.
    DrawLine:
    movea.l [a5],a0
    pea [QuickDrawGlobals::GRAY,a0]
    Trap PenPat
    move.w d3,-[a7]
    move.w d5,-[a7]
    move.w [MenuDefinitionCall::LINE,a6],d0
    lsr.w #1,d0
    sub.w [MenuDefinitionCall::ASCENT,a6],d0
    add.w d0,d3
    move.w d3,-[a7]
    Trap MoveTo
    move.w d6,-[a7]
    move.w d3,-[a7]
    Trap LineTo
    move.w [a7]+,d3
    Trap PenNormal
    bra GoToNext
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

;; Finds how wide and how high a menu is, in the font of the Window Manager's port, for <MenuMessage::SIZE>.
.proc MeasureMenu
    subq.w #4,a7
    move.l a7,-[a7]
    Trap GetPort
    move.l [WMgrPort].w,-[a7]
    Trap SetPort
    movea.l [WMgrPort].w,a0
    move.w [DrawingPort::RECTANGLE + Rectangle::BOTTOM,a0],d5
    .if SE_ROM
    tst.w [ROM85].w
    bmi OldSystem
    sub.w [MBarHeight].w,d5
    bne BarTaken
    OldSystem:
    subi.w #MENU_BAR_LINES,d5
    BarTaken:
    .else
    bsr.w MenuDefinition::GetTop
    sub.w d0,d5
    .endif
    subq.w #MENU_FRAME,d5
    bsr.w MenuDefinition::GetFont
    moveq #0,d6 ; The height goes into its high word, and the width into the low one.
    moveq #1,d0
    movea.l [a3],a0
    bsr FindMenuItem
    beq Measured
    movea.l a0,a4
    NextItem:
    moveq #0,d7
    movea.l [a3],a0
    moveq #0,d0
    move.b [a4],d0
    beq AllMeasured
    lea [1,a4,d0.w],a1
    bsr.w MenuDefinition::GetHeight
    tst.b [a1]
    beq HeightKnown
    moveq #ICON_ITEM_WIDTH,d7
    moveq #ICON_ITEM_LINES,d0

    ; What doesn't fit on the screen isn't counted.
    HeightKnown:
    swap d6
    add.w d0,d6
    cmp.w d5,d6
    blt HeightAdded
    sub.w d0,d6
    HeightAdded:
    swap d6
    move.w [MenuDefinitionCall::WIDEST,a6],d1
    add.w d1,d7
    tst.b [ItemMarks::COMMAND,a1]
    beq AddText
    add.w d1,d7
    add.w d1,d7
    addq.w #MENU_RIGHT_MARGIN,d7
    AddText:
    moveq #0,d1
    move.b [ItemMarks::STYLE,a1],d1
    move.w d1,-[a7]
    Trap TextFace
    clr.w -[a7]
    move.l a4,-[a7]
    Trap StringWidth
    add.w [a7]+,d7
    cmp.w d7,d6
    bge NotWider
    move.w d7,d6
    NotWider:
    moveq #0,d0
    move.b [a4],d0
    lea [1 + ITEM_MARKS_BYTES,a4,d0.w],a4
    bra NextItem
    AllMeasured:
    addq.w #4,d6
    Measured:
    movea.l [a3],a0
    move.w d6,[MenuRecord::WIDTH,a0]
    swap d6
    move.w d6,[MenuRecord::HEIGHT,a0]
    clr.w -[a7]
    Trap TextFace
    Trap SetPort
    bra.w MenuDefinition::Done
.endproc

;; Takes every other point out of a rectangle.
;; In: a0 = the rectangle
;; Out: d0-d2, a0-a1 = changed
.proc GrayRectangle
    move.l a0,-[a7]
    movea.l [a5],a0
    pea [QuickDrawGlobals::GRAY,a0]
    Trap PenPat
    move.w #GRAY_MODE,-[a7]
    Trap PenMode
    Trap PaintRect
    Trap PenNormal
    rts
.endproc
