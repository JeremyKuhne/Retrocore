; retrocore: style=strict
;; Macintosh SE ROM: the menu bar's definition procedure ($43884C-$438DF9)
;;
;; A resource, like the definition procedures of menus and windows. It has what the Plus's Menu Manager does itself: it
;; draws the menu bar and its titles, finds the title that the mouse is on, and draws an open menu's frame. The Menu
;; Manager calls it with <CallMenuBar>, and a program can have another one with <InitProcMenu>.
;;
;; *Inside Macintosh*, Volume V (INSIDEMAC5), describes the calls.

;; What <MenuBarDefinition> is asked to do.
.enum MenuBarMessage
    ;; To draw the menu bar with its titles, or, for a parameter of -1, an empty one. The Window Manager's port is then
    ;; clipped to the screen, or for -1 to the menu bar.
    DRAW = 0
    ;; To find where a point of the screen, the parameter, is. The result is where the title's entry is in the
    ;; <MenuBarList>, 0 for the menu bar beside the titles, or -1 for under the menu bar.
    HIT = 1
    ;; To work out where the titles are, from an entry on, the parameter, or for all of them, 0.
    PLACE = 2
    ;; To get ready. The Macintosh SE's does nothing.
    START = 3
    ;; To end. The Macintosh SE's does nothing.
    END = 4
    ;; To show a title in another way. The parameter's low word is where its entry is, or 0 to invert the whole menu
    ;; bar, and its high word one of <TitleState>.
    SHOW_TITLE = 5
    ;; To find <MBarHeight>.
    HEIGHT = 6
    ;; To keep what a menu will cover, and draw its frame. The parameter is where its entry is, and the result the
    ;; address of the menu's rectangle.
    OPEN_MENU = 7
    ;; To put back what a menu covers. The parameter is where its entry is.
    CLOSE_MENU = 8
.endenum

;; How <MenuBarMessage::SHOW_TITLE> shows a title.
.enum TitleState
    ;; As usual: inverts it again.
    PLAIN = 0
    ;; Selected: inverts it.
    SELECTED = 1
    ;; In gray.
    GRAY = 2
    ;; With every other line white.
    STRIPED = 3
.endenum

;; The parameters of <MenuBarDefinition> and its frame, from A6. *Inside Macintosh* has another parameter, a word, which
;; this ROM doesn't give.
.enum MenuBarCall
    ;; Where the entry of <TheMenu>'s title is, while the titles are drawn: a word.
    SELECTED = -30
    LOCALS = -30
    ;; An open menu's rectangle.
    MENU = -8
    ;; A long that depends on the message.
    PARAMETER = 8
    ;; One of <MenuBarMessage>, a word.
    MESSAGE = 12
    ;; Which kind of menu bar: a word, <MenuBarList::VARIANT>. Nothing here uses it.
    VARIANT = 14
    ;; The result, a long.
    RESULT = 16
.endenum

    RomBlock 15, MenuBarDefinition, MenuDefinition

;; The menu bar's definition procedure, a resource. It draws in the Window Manager's port, on the whole screen, and
;; sets the port that was in use again at the end.
;; In: 4(a7) = the parameters of <MenuBarCall>
;; Out: a7 = without them, (a7) = the result, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc MenuBarDefinition
    bra Start
    .dbyt 0
    .byte "MBDF"
    .dbyt 0, 0 ; its number and version
    Start:
    link a6,#MenuBarCall::LOCALS
    movem.l d3-d5/a2-a4,-[a7]
    movea.l [a5],a0
    move.l [a0],-[a7] ; the port in use, for the end
    movea.l [WMgrPort].w,a2
    move.l a2,-[a7]
    Trap SetPort
    pea [DrawingPort::RECTANGLE,a2]
    Trap ClipRect
    clr.l -[a7]
    Trap TextFont
    Trap TextFace

    ; The menus' list stays where it is meanwhile.
    movea.l [MenuList].w,a0
    tst.l [a0]
    bne HasList
    moveq #MENU_PURGED,d0
    Trap SysError
    HasList:
    Trap HLock
    movea.l [a0],a3
    lea [Routines,pc],a0
    move.w [MenuBarCall::MESSAGE,a6],d0
    add.w d0,d0
    adda.w [Routines,pc,d0.w],a0
    jsr [a0]
    Trap SetPort
    movea.l [MenuList].w,a0
    Trap HUnlock
    movem.l [a7]+,d3-d5/a2-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #MenuBarCall::RESULT - MenuBarCall::PARAMETER,a7
    jmp [a0]

    ;; The routine of each message, a word from here. Each gets the Window Manager's port in A2, the menus' list
    ;; (<MenuBarList>) in A3, and <MenuBarCall> in A6, and may change D3 to D5 and A2 to A4.
    Routines:
    .dbyt DrawBar - Routines, HitBar - Routines, PlaceTitles - Routines
    .dbyt StartBar - Routines, EndBar - Routines, ShowTitle - Routines
    .dbyt FindBarHeight - Routines, OpenMenuFrame - Routines, CloseMenuFrame - Routines
.endproc

;; Does <MenuBarMessage::START>: nothing.
.proc StartBar
    rts
.endproc

;; Does <MenuBarMessage::END>: nothing.
.proc EndBar
    rts
.endproc

;; Does <MenuBarMessage::HEIGHT>: finds how high the menu bar is, for the system font.
;; Out: MBarHeight = the height
.proc FindBarHeight
    bsr GetBarFont
    moveq #MENU_BAR_MARGIN,d1
    add.w d0,d1
    swap d0
    add.w d0,d1
    move.w d1,[MBarHeight].w
    rts
.endproc

;; Gets the measures of the port's font.
;; Out: d0 = the ascent in the high word and the descent in the low one
;; Keeps: d3-d7, a2-a7
.proc GetBarFont
    subq.w #8,a7
    move.l a7,-[a7]
    Trap GetFontInfo
    move.l [a7]+,d0
    addq.w #4,a7
    rts
.endproc

;; Finds the titles' base line.
;; Out: d4 = the line, a word
;; Keeps: d3, d5-d7, a2-a7
.proc FindBaseLine
    bsr GetBarFont
    swap d0
    moveq #0,d4
    move.w d0,d4
    addq.w #2,d4
    rts
.endproc

;; Does <MenuBarMessage::DRAW>.
.proc DrawBar
    move.l [DrawingPort::CLIP,a2],-[a7]
    clr.l -[a7]
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a2],-[a7]
    move.w [MBarHeight].w,-[a7]
    Trap SetRecRgn
    pea [DrawingPort::RECTANGLE,a2]
    move.l #MENU_BAR_CORNER << 16 | MENU_BAR_CORNER,-[a7]
    Trap EraseRoundRect

    ; The line under it.
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a2],-[a7]
    moveq #0,d0
    move.w [MBarHeight].w,d0
    subq.w #1,d0
    move.w d0,-[a7]
    swap d0
    move.l d0,-[a7]
    Trap MoveTo
    Trap LineTo
    cmpi.l #$FFFFFFFF,[MenuBarCall::PARAMETER,a6]
    beq Done

    ; The titles.
    pea [DrawingPort::RECTANGLE,a2]
    Trap ClipRect
    tst.w [a3]
    beq Done
    clr.w [MenuBarCall::SELECTED,a6]
    moveq #MenuBarList::ENTRIES,d3
    NextTitle:
    move.w d3,d0
    bsr.w FindTitle
    bsr.w ShowTitle::Draw
    move.w [TheMenu].w,d0
    movea.l [MenuEntry::MENU,a3,d3.w],a4
    movea.l [a4],a4
    cmp.w [a4],d0
    bne Drawn
    move.w d3,[MenuBarCall::SELECTED,a6]
    Drawn:
    addq.w #MENU_ENTRY_BYTES,d3
    cmp.w [a3],d3
    ble NextTitle

    ; The title of the menu that was chosen last is inverted.
    move.w [MenuBarCall::SELECTED,a6],d0
    beq Done
    move.w d0,d3
    bsr.w FindTitle
    movea.l [MenuEntry::MENU,a3,d3.w],a0
    Trap HLock
    movea.l [a0],a4
    bsr.w SelectTitle
    movea.l [MenuEntry::MENU,a3,d3.w],a0
    Trap HUnlock
    Done:
    rts
.endproc

;; Does <MenuBarMessage::HIT>.
.proc HitBar
    move.l [MenuBarCall::PARAMETER,a6],d1
    swap d1
    cmp.w [MBarHeight].w,d1
    bgt Under
    swap d1
    cmp.w [MenuBarList::RIGHT,a3],d1
    bge Beside
    cmpi.w #FIRST_TITLE_LEFT,d1
    blt Beside
    moveq #0,d0
    move.w [a3],d0
    NextTitle:
    cmp.w [MenuEntry::LEFT,a3,d0.w],d1
    bge Found
    subq.w #MENU_ENTRY_BYTES,d0
    bra NextTitle
    Found:
    move.l d0,[MenuBarCall::RESULT,a6]
    Done:
    rts
    Beside:
    clr.l [MenuBarCall::RESULT,a6]
    bra Done
    Under:
    move.l #$FFFFFFFF,[MenuBarCall::RESULT,a6]
    bra Done
.endproc

;; Does <MenuBarMessage::PLACE>. From an entry on, D4 isn't set, so it only works for all titles, as the Menu Manager
;; asks for them.
.proc PlaceTitles
    move.l [MenuBarCall::PARAMETER,a6],d0
    tst.w d0
    beq All
    cmp.w [a3],d0
    bgt Done
    move.w [MenuEntry::LEFT,a3,d0.w],d3
    bra NextTitle
    All:
    moveq #FIRST_TITLE_LEFT,d3
    moveq #MenuBarList::ENTRIES,d4
    move.w d3,[MenuEntry::LEFT,a3,d4.w]

    ; D3 is where the title starts, and then where the next one does.
    NextTitle:
    movea.l [MenuEntry::MENU,a3,d4.w],a0
    movea.l [a0],a0
    clr.w -[a7]
    pea [MenuRecord::TITLE,a0]
    Trap StringWidth
    add.w [a7]+,d3
    addi.w #TITLE_MARGIN,d3
    addq.w #MENU_ENTRY_BYTES,d4
    cmp.w [a3],d4
    bgt Last
    move.w d3,[MenuEntry::LEFT,a3,d4.w]
    bra NextTitle
    Last:
    move.w d3,[MenuBarList::RIGHT,a3]
    Done:
    rts
.endproc

;; Does <MenuBarMessage::SHOW_TITLE>.
.proc ShowTitle
    move.l [MenuBarCall::PARAMETER,a6],d0
    cmpi.w #0,d0
    beq.w InvertBar

    ; This compares an entry's place with a column, but no place is that large.
    cmp.w [MenuBarList::RIGHT,a3],d0
    bgt.w PaintTitle::Done
    move.l d0,-[a7]
    bsr.w FindTitle
    move.l [a7]+,d0
    moveq #0,d3
    move.w d0,d3
    swap d0
    cmpi.w #TitleState::STRIPED,d0
    bgt.w PaintTitle::Done
    beq SelectTitle::Stripe
    cmpi.w #TitleState::GRAY,d0
    beq SelectTitle::Gray
    cmpi.w #TitleState::SELECTED,d0
    beq SelectTitle
    pea [Scratch8].w
    Trap InverRect
    bra.w PaintTitle::Done

    ; Nothing gets here.
    pea [Scratch8].w
    Trap EraseRect

    ;; Draws a title, in gray for a menu that can't be used.
    ;; In: d3 = where its entry is, a word, a3 = the list, Scratch8 = the title's rectangle
    ;; Out: d4, a4 = changed
    ;; Keeps: d3, d5-d7, a2-a3, a5-a7
    Draw:
    movea.l [MenuEntry::MENU,a3,d3.w],a0
    Trap HLock
    movea.l [a0],a4
    bsr.w FindBaseLine
    move.w [MenuEntry::LEFT,a3,d3.w],-[a7]
    addq.w #TITLE_INDENT,[a7]
    move.w d4,-[a7]
    Trap MoveTo
    pea [MenuRecord::TITLE,a4]
    Trap DrawString
    movea.l [MenuEntry::MENU,a3,d3.w],a4
    movea.l [a4],a4
    btst #0,[MenuRecord::ENABLED + 3,a4]
    beq SelectTitle::Gray
    bra PaintTitle::Unlock
.endproc

;; Inverts a title.
;; In: Scratch8 = its rectangle, d3 = where its entry is, a word, a3 = the list
;; Keeps: d3-d7, a2-a7
.proc SelectTitle
    pea [Scratch8].w
    Trap InverRect
    bra PaintTitle::Unlock

    ;; Makes every other line of a title white.
    ;; In: Scratch8 = its rectangle, d3 = where its entry is, a word, a3 = the list
    ;; Keeps: d3-d7, a2-a7
    Stripe:
    lea [StripePattern,pc],a0
    bra Paint

    ;; Makes a title gray.
    ;; In: Scratch8 = its rectangle, d3 = where its entry is, a word, a3 = the list
    ;; Keeps: d3-d7, a2-a7
    Gray:
    lea [BarGrayPattern,pc],a0
    Paint:
    move.l a0,-[a7]
.endproc

;; Makes a title white where a pattern is black.
;; In: (a7) = the pattern's address, Scratch8 = the title's rectangle, d3 = where its entry is, a word, a3 = the list
;; Keeps: d3-d7, a2-a6
.proc PaintTitle
    move.w #GRAY_MODE,-[a7]
    Trap PenMode
    Trap PenPat
    pea [Scratch8].w
    Trap PaintRect
    Trap PenNormal
    Unlock:
    movea.l [MenuEntry::MENU,a3,d3.w],a0
    Trap HUnlock
    Done:
    rts
.endproc

;; Inverts the whole menu bar.
.proc InvertBar
    moveq #0,d0
    bsr.w FindTitle
    pea [Scratch8].w
    Trap ClipRect
    pea [DrawingPort::RECTANGLE,a2]
    move.l #MENU_BAR_CORNER << 16 | MENU_BAR_CORNER,-[a7]
    Trap InverRoundRect
    pea [DrawingPort::RECTANGLE,a2]
    Trap ClipRect
    bra PaintTitle::Done
.endproc

;; Finds the rectangle of a menu's title.
;; In: a3 = the list, d0 = where the menu's entry is in it, a word, or 0 for the whole menu bar, a2 = the Window
;;   Manager's port
;; Out: Scratch8 = the rectangle, a0 = changed, d0 = changed
;; Keeps: d1-d7, a1-a7
.proc FindTitle
    tst.w d0
    beq WholeBar
    lea [Scratch8].w,a0
    move.w #1,[a0]+
    move.w [MenuEntry::LEFT,a3,d0.w],[a0]
    subq.w #1,[a0]+
    move.w [MBarHeight].w,[a0]
    subq.w #1,[a0]+
    cmp.w [a3],d0
    beq Last
    addq.w #MENU_ENTRY_BYTES,d0
    move.w [MenuEntry::LEFT,a3,d0.w],[a0]
    bra RightKnown
    Last:
    move.w [MenuBarList::RIGHT,a3],[a0]
    RightKnown:
    addq.w #4,[a0]
    Done:
    rts
    WholeBar:
    lea [Scratch8].w,a0
    clr.l [a0]+
    move.w [MBarHeight].w,[a0]+
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a2],[a0]
    bra Done
.endproc

;; Does <MenuBarMessage::OPEN_MENU>.
.proc OpenMenuFrame
    move.l [MenuBarCall::PARAMETER,a6],d0
    movea.l [MenuEntry::MENU,a3,d0.w],a1
    move.w [MenuEntry::LEFT,a3,d0.w],d3
    movea.l [a1],a0

    ; Its size has to be found first if the width is below 0.
    tst.l [MenuRecord::WIDTH,a0]
    bpl SizeKnown
    move.l a1,-[a7]
    move.l a1,-[a7]
    Trap CalcMenuSize
    movea.l [a7]+,a0
    movea.l [a0],a0
    SizeKnown:
    bsr.w FindMenuRectangle

    ; The rectangle with the frame and the shadow.
    lea [Scratch8].w,a3
    lea [MenuBarCall::MENU,a6],a4
    movea.l a4,a2
    move.l a3,-[a7]
    move.w [a2]+,[a3]
    addq.w #MENU_FRAME,[a3]+
    move.w [a2]+,[a3]+
    move.l [a2],[a3]+
    move.l #-MENU_FRAME << 16 | -MENU_FRAME & $FFFF,-[a7]
    Trap InsetRect

    ; A line's bytes, an even number, and the lines: right less left, and bottom less top.
    moveq #15,d3
    add.w -[a3],d3
    move.w -[a3],d4
    sub.w -[a3],d3
    sub.w -[a3],d4
    lsr.w #4,d3
    add.w d3,d3

    ; A block with a <BitMap> and what it needs after that.
    move.w d3,d0
    mulu d4,d0
    addi.w #BIT_MAP_BYTES,d0
    Trap NewHandle
    bne.w ForgetKept::NoRoom
    Trap HLock
    move.l a0,[UnderMenu].w
    movea.l [a0],a0
    move.w d3,[BitMap::ROW_BYTES,a0]
    move.l a0,[a0]
    addi.l #BIT_MAP_BYTES,[a0]
    move.l [a3],[BitMap::BOUNDS,a0]
    move.l [Rectangle::BOTTOM,a3],[BitMap::BOUNDS + Rectangle::BOTTOM,a0]
    movea.l [WMgrPort].w,a1
    pea [DrawingPort::BITS,a1]
    move.l a0,-[a7]
    bsr.w CopyUnderFrame

    ; The frame's left, bottom and right side. The points for that are pushed first, the last one first.
    Draw:
    lea [MenuBarCall::MENU,a6],a4
    move.l a4,-[a7]
    Trap EraseRect
    subq.w #2,a7
    move.l a4,-[a7]
    Trap EmptyRect
    tst.b [a7]+
    bne Drawn
    Trap PenNormal
    move.l [Rectangle::BOTTOM,a4],-[a7]
    move.l [a7],-[a7]
    move.l [a4],-[a7]
    subq.w #1,[Point::ACROSS,a7]
    move.l [a7],-[a7]
    move.w [Rectangle::BOTTOM,a4],[4 + Point::DOWN,a7]
    move.w [a4],[3 * 4 + Point::DOWN,a7]
    Trap MoveTo
    Trap LineTo
    Trap LineTo
    Trap LineTo

    ; The shadow, at the right and under it.
    move.l #MENU_SHADOW,-[a7]
    Trap PenSize
    move.w [Rectangle::RIGHT,a4],d0
    move.w d0,-[a7]
    move.w [a4],-[a7]
    addq.w #MENU_SHADOW & $FFFF,[a7]
    move.w d0,-[a7]
    move.w [Rectangle::BOTTOM,a4],d0
    move.w d0,-[a7]
    move.w [Rectangle::LEFT,a4],-[a7]
    addq.w #MENU_SHADOW & $FFFF,[a7]
    move.w d0,-[a7]
    Trap MoveTo
    Trap LineTo
    Trap LineTo
    Trap PenNormal
    Drawn:
    move.l [MenuBarCall::MENU,a6],[OpenMenuRectangle].w
    move.l [MenuBarCall::MENU + Rectangle::BOTTOM,a6],[OpenMenuRectangle + Rectangle::BOTTOM].w
    lea [OpenMenuRectangle].w,a0
    move.l a0,[MenuBarCall::RESULT,a6]
    rts
.endproc

;; Finds where a menu goes: under its title, or further to the left if it would leave the screen.
;; In: a0 = the menu (<MenuRecord>), d3 = where its title starts, a word, a2 = the Window Manager's port
;; Out: MenuBarCall::MENU = its rectangle, d0-d1, d3, a1 = changed
;; Keeps: d2, d4-d7, a0, a2-a7
.proc FindMenuRectangle
    move.w d3,d0
    add.w [MenuRecord::WIDTH,a0],d0
    addq.w #MENU_RIGHT_MARGIN,d0
    cmp.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a2],d0
    ble PlaceKnown
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a2],d3
    subq.w #MENU_RIGHT_MARGIN,d3
    sub.w [MenuRecord::WIDTH,a0],d3
    PlaceKnown:
    lea [MenuBarCall::MENU,a6],a1
    move.w [MBarHeight].w,d1
    move.w d1,[a1]+
    move.w d3,[a1]+
    add.w [MenuRecord::HEIGHT,a0],d1
    move.w d1,[a1]+
    add.w [MenuRecord::WIDTH,a0],d3
    move.w d3,[a1]
    rts
.endproc

;; Copies what is under the open menu between the screen and memory.
;; In: 4(a7) = the address of the <BitMap> that it is copied to, 8(a7) = that of the one it comes from, a0 = the one in
;;   memory, with the rectangle
;; Out: a7 = without the parameters, d4 = the address it returns to
;; Keeps: d3, d5-d7, a2-a6
.proc CopyUnderFrame
    move.l [a7]+,d4
    pea [BitMap::BOUNDS,a0]
    move.l [a7],-[a7]
    clr.w -[a7]
    clr.l -[a7]
    Trap CopyBits
    move.l d4,-[a7]
    rts
.endproc

;; Goes on for <OpenMenuFrame> without memory for what the menu covers. For an image in colors, which this ROM doesn't
;; make, it would free the image first.
.proc ForgetKept
    movea.l [UnderMenu].w,a0
    move.l a0,-[a7]
    Trap DisposPixMap
    NoRoom:
    clr.l [UnderMenu].w
    bra.w OpenMenuFrame::Draw
.endproc

;; Does <MenuBarMessage::CLOSE_MENU>.
.proc CloseMenuFrame
    move.l [UnderMenu].w,d0
    beq DrawAgain
    movea.l d0,a0
    movea.l [a0],a0
    move.l a0,-[a7]
    pea [DrawingPort::BITS,a2]
    bsr CopyUnderFrame
    movea.l [UnderMenu].w,a0
    Trap DisposHandle
    clr.l [UnderMenu].w
    rts

    ; It isn't kept: the windows are drawn again there.
    DrawAgain:
    move.l [MenuBarCall::PARAMETER,a6],d0
    move.w [MenuEntry::LEFT,a3,d0.w],d3
    movea.l [MenuEntry::MENU,a3,d0.w],a4
    movea.l [a4],a0
    tst.l [MenuRecord::WIDTH,a0]
    bpl SizeKnown
    move.l a4,-[a7]
    Trap CalcMenuSize
    movea.l [a4],a0
    SizeKnown:
    bsr.w FindMenuRectangle

    ; With the frame and the shadow.
    lea [MenuBarCall::MENU,a6],a1
    addq.w #Rectangle::LEFT,a1
    subq.w #1,[a1]+
    addq.w #2,[a1]+
    addq.w #2,[a1]
    subq.w #4,a7
    Trap NewRgn
    move.l [a7],-[a7]
    pea [MenuBarCall::MENU,a6]
    Trap RectRgn
    subq.w #4,a7
    Trap FrontWindow
    move.l [4,a7],-[a7]
    Trap PaintBehind
    Trap DisposRgn
    rts
.endproc

;; The pattern of <TitleState::STRIPED>.
StripePattern:
    .byte $FF, $00, $FF, $00, $FF, $00, $FF, $00

;; The pattern of <TitleState::GRAY>.
BarGrayPattern:
    .byte $AA, $55, $AA, $55, $AA, $55, $AA, $55

;; The Apple menu's title in colors, 16 lines of 16 points with four bits each, for a menu bar in colors, which this ROM
;; doesn't have. The first is on a white menu bar and the second on a black one. Nothing uses them, nor what follows.
ColorApples:
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $06, $60, $00, $00
    .byte $00, $00, $00, $00, $66, $00, $00, $00
    .byte $00, $00, $00, $00, $60, $00, $00, $00
    .byte $00, $00, $66, $66, $06, $66, $60, $00
    .byte $00, $06, $66, $66, $66, $66, $66, $00
    .byte $00, $02, $22, $22, $22, $22, $00, $00
    .byte $00, $0B, $BB, $BB, $BB, $BB, $00, $00
    .byte $00, $0B, $BB, $BB, $BB, $BB, $00, $00
    .byte $00, $0A, $AA, $AA, $AA, $AA, $AA, $00
    .byte $00, $00, $AA, $AA, $AA, $AA, $A0, $00
    .byte $00, $00, $88, $88, $88, $88, $80, $00
    .byte $00, $00, $0C, $CC, $CC, $CC, $00, $00
    .byte $00, $00, $00, $CC, $0C, $C0, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00

    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $F6, $6F, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $66, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $6F, $FF, $FF, $FF
    .byte $FF, $FF, $66, $66, $F6, $66, $6F, $FF
    .byte $FF, $F6, $66, $66, $66, $66, $66, $FF
    .byte $FF, $F2, $22, $22, $22, $22, $FF, $FF
    .byte $FF, $FB, $BB, $BB, $BB, $BB, $FF, $FF
    .byte $FF, $FB, $BB, $BB, $BB, $BB, $FF, $FF
    .byte $FF, $FA, $AA, $AA, $AA, $AA, $AA, $FF
    .byte $FF, $FF, $AA, $AA, $AA, $AA, $AF, $FF
    .byte $FF, $FF, $88, $88, $88, $88, $8F, $FF
    .byte $FF, $FF, $FC, $CC, $CC, $CC, $FF, $FF
    .byte $FF, $FF, $FF, $CC, $FC, $CF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; The apple in black and white, 16 lines of 16 points, and the same inverted.
PlainApples:
    .dbyt $0000, $0060, $00C0, $0080, $0F78, $1FFC, $1FF0, $1FF0
    .dbyt $1FF0, $1FFC, $0FF8, $0FF8, $07F0, $0360, $0000, $0000
    .dbyt $FFFF, $FF9F, $FF3F, $FF7F, $F087, $E003, $E00F, $E00F
    .dbyt $E00F, $E003, $F007, $F007, $F80F, $FC9F, $FFFF, $FFFF
