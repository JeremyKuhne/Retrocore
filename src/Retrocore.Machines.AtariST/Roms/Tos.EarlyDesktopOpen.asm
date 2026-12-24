; retrocore: style=strict
;; TOS 1.00 AND 1.02: OPENING ICONS
;;
;; What opens a disk, a folder or a program, and shows what an icon stands for. Tos.DesktopOpen.asm has the later
;; versions'. Tos.asm describes the system as a whole.

;; Makes all icons of a window, or of the desktop for 0, normal.
.proc ClearSelection
    .enum Frame
        LOCALS = -8
        AREA = -8
        WINDOW = 8
    .endenum
    ; D6: the root. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.l a6,[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    tst.w d7
    beq SetRoot
    move.w d7,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.w [DesktopWindow::ROOT,a5],d6
    bra DoSetIconsInArea
    SetRoot:
    moveq #1,d6
    DoSetIconsInArea:
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA,[a7]
    move.l #DesktopArea,-[a7]
    clr.w -[a7]
    move.w d6,-[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],-[a7]
    move.w d7,-[a7]
    CallGem SetIconsInArea
    adda.l #24,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Makes a window, or the desktop for 0, the one whose icons count as selected.
;; In: a7 = the stack, with the return address, the window, a word, and one that isn't 0 to place the window's files
;;   anew
;; Uses: d0-d2, a0-a2
.proc SelectWindow
    .enum Frame
        LOCALS = -8
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        WINDOW = 8
        PLACES_ICONS = $A
    .endenum
    ; D6: whether to place the icons. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.w [Frame::PLACES_ICONS,a6],d6
    movea.l [DesktopState],a4
    tst.w d7
    beq IsDesktop
    move.w d7,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5

    ; If that is wanted, the window's icons are placed anew.
    tst.w d6
    beq IsPlaced
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.l a5,-[a7]
    CallGem PlaceFiles
    adda.l #10,a7
    IsPlaced:
    move.w [DesktopWindow::ROOT,a5],[DesktopData::ROOT,a4]
    bra HasRoot
    IsDesktop:
    move.w #1,[DesktopData::ROOT,a4]
    HasRoot:
    move.w d7,[DesktopData::WINDOW,a4]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws what is visible of a rectangle of a window, or of the desktop for 0.
.proc RedrawPlace
    .enum Frame
        LOCALS = -8
        VISIBLE = -8
        WINDOW = 8
        AREA = $A
    .endenum
    ; D5: the root. D6: the tree. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    lea [Frame::VISIBLE,a6],a4
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],d6
    tst.w d7
    beq SetRoot
    move.w d7,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.w [DesktopWindow::ROOT,a5],d5
    bra DoSetMouseShapeAndYield
    SetRoot:
    moveq #1,d5
    DoSetMouseShapeAndYield:
    clr.l [a7]
    move.w #HIDE_POINTER,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7

    ; Each of the window's visible rectangles, in which only what is on the screen and in the wanted one is drawn.
    move.l a4,[a7]
    addq.l #6,[a7]
    move.l a4,-[a7]
    addq.l #4,[a7]
    move.l a4,-[a7]
    addq.l #2,[a7]
    move.l a4,-[a7]
    move.w #WindowField::FIRST_VISIBLE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    bra TestWidth
    DrawVisiblePart:
    move.l a4,[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq DoGetWindowArea
    move.l a4,[a7]
    move.l #ScreenArea,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq DoGetWindowArea
    .if TOS_VERSION < $102
    move.w [6,a4],[a7]
    move.w [4,a4],-[a7]
    move.w [2,a4],-[a7]
    move.w [a4],-[a7]
    .else
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    .endif
    move.w #8,-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallGem DrawObjectsAndYield
    .if TOS_VERSION < $102
    adda.l #14,a7
    .else
    adda.l #16,a7
    .endif
    DoGetWindowArea:
    move.l a4,[a7]
    addq.l #6,[a7]
    move.l a4,-[a7]
    addq.l #4,[a7]
    move.l a4,-[a7]
    addq.l #2,[a7]
    move.l a4,-[a7]
    move.w #WindowField::NEXT_VISIBLE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    TestWidth:
    tst.w [Rectangle::WIDTH,a4]
    beq ShowThePointer
    tst.w [Rectangle::HEIGHT,a4]
    bne DrawVisiblePart
    ShowThePointer:
    clr.l [a7]
    move.w #SHOW_POINTER,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Tells an object's rectangle, as it is in the tree.
.proc GetPlaceInTree
    .enum Frame
        TREE = 8
        OBJECT = $C
        X = $E
        Y = $12
        WIDTH = $16
        HEIGHT = $1A
    .endenum
    ; D7: the object.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::OBJECT,a6],d7
    movea.l [Frame::X,a6],a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    movea.l d1,a1
    move.w [ScreenObject::X,a1],[a0]
    movea.l [Frame::Y,a6],a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    movea.l d1,a1
    move.w [ScreenObject::Y,a1],[a0]
    movea.l [Frame::WIDTH,a6],a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    movea.l d1,a1
    move.w [ScreenObject::WIDTH,a1],[a0]
    movea.l [Frame::HEIGHT,a6],a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    movea.l d1,a1
    move.w [ScreenObject::HEIGHT,a1],[a0]
    ReturnGem SAVED_D7
.endproc

;; Tells an object's <ScreenObject::DETAILS>.
;; Out: d0 = the details
.proc GetObjectDetails
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        TREE = 8
        OBJECT = $C
    .endenum
    link a6,#Frame::LOCALS
    movea.l [Frame::TREE,a6],a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    move.l [ScreenObject::DETAILS,a0,d1.l],d0
    ReturnGem 0
.endproc

;; Moves a place to the nearest column that is a multiple of 16, and below the menu bar.
;; In: a7 = the stack, with the return address and the addresses of the column and the line, words
;; Uses: d0-d2, a0-a2
.proc AlignPlace
    .enum Frame
        LOCALS = -8
        AREA_HEIGHT = -8
        AREA_WIDTH = -6
        AREA_Y = -4
        COLUMN = -2
        X = 8
        Y = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::X,a6],a5
    movea.l [Frame::Y,a6],a4
    move.l a6,[a7]
    subq.l #-Frame::AREA_HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA_WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::COLUMN,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    clr.w -[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [a5],[Frame::COLUMN,a6]
    move.w [Frame::COLUMN,a6],d0
    and.w #15,d0
    move.w d0,[a5]
    cmpi.w #8,[a5]
    bge RoundUp
    move.w [Frame::COLUMN,a6],d0
    and.w #~15 & $FFFF,d0
    move.w d0,[a5]
    bra HasColumn
    RoundUp:
    move.w [Frame::COLUMN,a6],d0
    and.w #~15 & $FFFF,d0
    add.w #16,d0
    move.w d0,[a5]
    HasColumn:
    move.w [Frame::AREA_Y,a6],[a7]
    move.w [a4],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[a4]
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Draws a box that grows from a selected icon to a rectangle, makes the icon normal, and opens the window, if that is
;; wanted.
;; In: a7 = the stack, with the return address, not 0 to open the window, the window, the icon's object, three words,
;;   and the rectangle, whose place is moved by <AlignPlace>
;; Uses: d0-d2, a0-a2
.proc GrowFromIcon
    .enum Frame
        LOCALS = -$10
        PARENT_AREA = -$10
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        OPENS = 8
        WINDOW = $A
        OBJECT = $C
        AREA = $E
    .endenum
    ; A4: <DesktopData>. A3: the parent area. D5: the object. D6: the window. D7: whether to open the window.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    move.w [Frame::OPENS,a6],d7
    move.w [Frame::WINDOW,a6],d6
    move.w [Frame::OBJECT,a6],d5
    lea [Frame::PARENT_AREA,a6],a3
    movea.l [DesktopState],a4
    move.l a6,[a7]
    addi.l #Frame::AREA + Rectangle::Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem AlignPlace
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w d5,-[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetPlaceInTree
    adda.l #18,a7
    move.l a3,[a7]
    addq.l #6,[a7]
    move.l a3,-[a7]
    addq.l #4,[a7]
    move.l a3,-[a7]
    addq.l #2,[a7]
    move.l a3,-[a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetPlaceInTree
    adda.l #18,a7
    move.w [a3],d0
    add.w d0,[Frame::X,a6]
    move.w [Rectangle::Y,a3],d0
    add.w d0,[Frame::Y,a6]

    ; For a line of text the box starts as wide as it gets.
    movea.l a4,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmpi.w #ObjectKind::OWN_DRAWING,[DesktopData::ITEMS + ScreenObject::KIND,a0]
    bne HasWidth
    move.w [Frame::AREA + Rectangle::WIDTH,a6],[Frame::WIDTH,a6]
    HasWidth:
    .if TOS_VERSION < $102
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],[a7]
    move.w [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    move.w [Frame::AREA,a6],-[a7]
    .else
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    .endif
    move.w [Frame::HEIGHT,a6],-[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    CallGem GrowBoxAndYield
    .if TOS_VERSION < $102
    adda.l #14,a7
    .else
    adda.l #16,a7
    .endif
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l a3,-[a7]
    move.w d5,-[a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a4],-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallGem SetIconState
    adda.l #20,a7
    tst.w d7
    beq IsDone
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],[a7]
    .if TOS_VERSION < $102
    move.w [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    .else
    move.l [Frame::AREA + Rectangle::Y,a6],-[a7]
    .endif
    move.w [Frame::AREA,a6],-[a7]
    move.w d6,-[a7]
    CallGem OpenWindowAndYield
    addq.l #8,a7
    IsDone:
    move.w d6,[DesktopData::CLICKED_WINDOW,a4]
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Closes a window, if that is wanted, and draws a box that shrinks from it to an icon's place.
;; In: a7 = the stack, with the return address, not 0 to close the window, the window, and the column and the line of
;;   the place, four words
;; Uses: d0-d2, a0-a2
.proc ShrinkWindow
    .enum Frame
        LOCALS = -8
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        CLOSES = 8
        WINDOW = $A
        ICON_X = $C
        ICON_Y = $E
    .endenum
    ; D6: the window. D7: whether to close the window.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    move.w [Frame::CLOSES,a6],d7
    move.w [Frame::WINDOW,a6],d6
    move.w [Frame::ICON_X,a6],d5
    move.w [Frame::ICON_Y,a6],d4
    movea.l [DesktopState],a5
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d6,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    tst.w d7
    beq IsClosed
    move.w d6,[a7]
    CallGem CloseWindowAndYield
    IsClosed:
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [DesktopData::ICON_HEIGHT,a5],-[a7]
    move.w [DesktopData::ICON_WIDTH,a5],-[a7]
    .else
    move.l [DesktopData::ICON_WIDTH,a5],-[a7]
    .endif
    move.w d4,-[a7]
    move.w d5,-[a7]
    CallGem ShrinkBoxAndYield
    adda.l #14,a7
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.if TOS_VERSION < $102

;; Gives a window its full size, or when it has that its last one.
.proc ChangeWindowSize
    .enum Frame
        LOCALS = -$18
        FULL_AREA = -$18
        LAST_AREA = -$10
        AREA = -8
        WINDOW = 8
    .endenum
    ; D7: the window.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    lea [Frame::AREA,a6],a5
    lea [Frame::LAST_AREA,a6],a4
    lea [Frame::FULL_AREA,a6],a3
    move.l a5,[a7]
    addq.l #6,[a7]
    move.l a5,-[a7]
    addq.l #4,[a7]
    move.l a5,-[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a4,[a7]
    addq.l #6,[a7]
    move.l a4,-[a7]
    addq.l #4,[a7]
    move.l a4,-[a7]
    addq.l #2,[a7]
    move.l a4,-[a7]
    move.w #WindowField::AREA_BEFORE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a3,[a7]
    addq.l #6,[a7]
    move.l a3,-[a7]
    addq.l #4,[a7]
    move.l a3,-[a7]
    addq.l #2,[a7]
    move.l a3,-[a7]
    move.w #WindowField::FULL_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a3,[a7]
    move.l a5,-[a7]
    CallGem IsSameRectangle
    addq.l #4,a7
    tst.w d0
    beq DoGrowBoxAndYield
    move.w [6,a4],[a7]
    move.w [4,a4],-[a7]
    move.w [2,a4],-[a7]
    move.w [a4],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.w [6,a3],[a7]
    move.w [4,a3],-[a7]
    move.w [2,a3],-[a7]
    move.w [a3],-[a7]
    move.w [6,a4],-[a7]
    move.w [4,a4],-[a7]
    move.w [2,a4],-[a7]
    move.w [a4],-[a7]
    CallGem ShrinkBoxAndYield
    adda.l #14,a7
    bra Return
    DoGrowBoxAndYield:
    move.w [6,a3],[a7]
    move.w [4,a3],-[a7]
    move.w [2,a3],-[a7]
    move.w [a3],-[a7]
    move.w [6,a5],-[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    CallGem GrowBoxAndYield
    adda.l #14,a7
    move.w [6,a3],[a7]
    move.w [4,a3],-[a7]
    move.w [2,a3],-[a7]
    move.w [a3],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.else

;; Gives a window its full size, or when it has that its last one.
.proc ChangeWindowSize
    .enum Frame
        LOCALS = -$18
        FULL_AREA = -$18
        LAST_AREA = -$10
        AREA = -8
        WINDOW = 8
    .endenum
    ; D7: the window.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    lea [Frame::AREA,a6],a5
    lea [Frame::LAST_AREA,a6],a4
    lea [Frame::FULL_AREA,a6],a3
    move.l a5,[a7]
    addq.l #6,[a7]
    move.l a5,-[a7]
    addq.l #4,[a7]
    move.l a5,-[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a4,[a7]
    addq.l #6,[a7]
    move.l a4,-[a7]
    addq.l #4,[a7]
    move.l a4,-[a7]
    addq.l #2,[a7]
    move.l a4,-[a7]
    move.w #WindowField::AREA_BEFORE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a3,[a7]
    addq.l #6,[a7]
    move.l a3,-[a7]
    addq.l #4,[a7]
    move.l a3,-[a7]
    addq.l #2,[a7]
    move.l a3,-[a7]
    move.w #WindowField::FULL_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a3,[a7]
    move.l a5,-[a7]
    CallGem IsSameRectangle, IsSameRectangle2
    addq.l #4,a7
    tst.w d0
    beq DoGrowBoxAndYield
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #12,a7
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.l [a3],-[a7]
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    CallGem ShrinkBoxAndYield
    adda.l #16,a7
    bra Return
    DoGrowBoxAndYield:
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.l [a3],-[a7]
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    CallGem GrowBoxAndYield
    adda.l #16,a7
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.l [a3],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #12,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.endif

.if TOS_VERSION < $102

;; Reads a folder and shows it in a window.
;; Out: d0 = 1
.proc ShowFolder
    .enum Frame
        LOCALS = -4
        FOLDER = -4
        WINDOW = 8
        OPENS = $C
        OBJECT = $E
        DRIVE = $10
        FOLDERS = $12
        NAME = $16
        KIND = $1A
        AREA = $1E
    .endenum
    ; D5: the drive. D6: the object. D7: whether to open the window.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [Frame::OPENS,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w [Frame::DRIVE,a6],d5
    movea.l [Frame::AREA,a6],a4
    move.w #1,[a7]
    CallGem ShowBusy
    move.w #FOLDER_ATTRIBUTE,[a7]
    move.l [Frame::KIND,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    move.w d5,-[a7]
    CallGem MakeFolderRecord
    adda.l #14,a7
    move.l d0,[Frame::FOLDER,a6]

    ; Without a record, or for too long a path, there is an alert, and the top window is selected.
    tst.l [Frame::FOLDER,a6]
    bne SetFolder
    clr.l [a7]
    move.w #DesktopText::TOO_DEEP,-[a7]
    move.w #1,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    CallGem FindTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq SetClickedWindow
    movea.l [DesktopState],a0
    move.w [6,a5],[DesktopData::CLICKED_WINDOW,a0]
    bra SelectTopWindow
    SetClickedWindow:
    movea.l [DesktopState],a0
    clr.w [DesktopData::CLICKED_WINDOW,a0]
    SelectTopWindow:
    move.w #1,[a7]
    movea.l [DesktopState],a0
    move.w [DesktopData::CLICKED_WINDOW,a0],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    bra.w DoShowBusy
    bra DoReadFolder
    SetFolder:
    move.l [Frame::FOLDER,a6],[DesktopWindow::FOLDER,a5]

    ; The files, the title, and the information line. The cartridge has a title of its own.
    DoReadFolder:
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem ReadFolder
    move.w d0,d4
    cmp.w #'c',d5
    bne DoMakeTitle
    move.l a5,[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    move.l #CartridgeName,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra DoMakeInfoLine
    DoMakeTitle:
    move.l a5,[a7]
    CallGem MakeTitle
    DoMakeInfoLine:
    move.l a5,[a7]
    CallGem MakeInfoLine
    clr.w [a7]
    clr.w -[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    move.w #WindowField::NAME,-[a7]
    move.w [6,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    clr.w [a7]
    clr.w -[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INFO,[a7]
    move.w #WindowField::INFO,-[a7]
    move.w [6,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7

    ; The window opens from its icon.
    tst.w d6
    ble DoSelectWindow
    move.w [6,a4],[a7]
    move.w [4,a4],-[a7]
    move.w [2,a4],-[a7]
    move.w [a4],-[a7]
    move.w d6,-[a7]
    move.w [6,a5],-[a7]
    move.w d7,-[a7]
    CallGem GrowFromIcon
    adda.l #12,a7
    tst.w d7
    beq DoSelectWindow
    move.l a5,[a7]
    CallGem PutWindowOnTop

    ; A window that is open already is drawn.
    DoSelectWindow:
    move.w #1,[a7]
    move.w [6,a5],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    tst.w d7
    bne DoShowBusy
    move.w [6,a4],[a7]
    move.w [4,a4],-[a7]
    move.w [2,a4],-[a7]
    move.w [a4],-[a7]
    move.w [6,a5],-[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    DoShowBusy:
    clr.w [a7]
    CallGem ShowBusy
    moveq #1,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

.else

;; Reads a folder and shows it in a window.
;; Out: d0 = 1
.proc ShowFolder
    .enum Frame
        LOCALS = -4
        FOLDER = -4
        WINDOW = 8
        OPENS = $C
        OBJECT = $E
        DRIVE = $10
        FOLDERS = $12
        NAME = $16
        KIND = $1A
        AREA = $1E
    .endenum
    ; D5: the drive. D6: the object. D7: whether to open the window.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [Frame::OPENS,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.w [Frame::DRIVE,a6],d5
    movea.l [Frame::AREA,a6],a4
    move.w #1,[a7]
    CallGem ShowBusy
    move.w #FOLDER_ATTRIBUTE,[a7]
    move.l [Frame::KIND,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    move.w d5,-[a7]
    CallGem MakeFolderRecord
    adda.l #14,a7
    move.l d0,[Frame::FOLDER,a6]

    ; Without a record, or for too long a path, there is an alert, and the top window is selected.
    tst.l [Frame::FOLDER,a6]
    bne SetFolder
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TOO_DEEP,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    CallGem FindTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq SetClickedWindow
    movea.l [DesktopState],a0
    move.w [DesktopWindow::WINDOW,a5],[DesktopData::CLICKED_WINDOW,a0]
    bra SelectTopWindow
    SetClickedWindow:
    movea.l [DesktopState],a0
    clr.w [DesktopData::CLICKED_WINDOW,a0]
    SelectTopWindow:
    move.w #1,[a7]
    movea.l [DesktopState],a0
    move.w [DesktopData::CLICKED_WINDOW,a0],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    bra.w DoShowBusy
    bra DoReadFolder
    SetFolder:
    move.l [Frame::FOLDER,a6],[DesktopWindow::FOLDER,a5]

    ; The files, the title, and the information line. The cartridge has a title of its own.
    DoReadFolder:
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem ReadFolder
    move.w d0,d4
    cmp.w #'c',d5
    bne DoMakeTitle
    move.l a5,[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    move.l #CartridgeName,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l #CartridgeTitle,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra DoMakeInfoLine
    DoMakeTitle:
    move.l a5,[a7]
    CallGem MakeTitle
    DoMakeInfoLine:
    move.l a5,[a7]
    CallGem MakeInfoLine
    clr.l -[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    move.w #WindowField::NAME,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #12,a7
    clr.l -[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INFO,[a7]
    move.w #WindowField::INFO,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #12,a7

    ; The window opens from its icon.
    tst.w d6
    ble DoSelectWindow
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    move.w d6,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    move.w d7,-[a7]
    CallGem GrowFromIcon
    adda.l #14,a7
    tst.w d7
    beq DoSelectWindow
    move.l a5,[a7]
    CallGem PutWindowOnTop

    ; A window that is open already is drawn.
    DoSelectWindow:
    move.w #1,[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    tst.w d7
    bne DoShowBusy
    move.w [Rectangle::HEIGHT,a4],[a7]
    move.l [Rectangle::Y,a4],-[a7]
    move.w [a4],-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    DoShowBusy:
    clr.w [a7]
    CallGem ShowBusy
    moveq #1,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

.endif

;; Opens a file: has a program run or the program that belongs to a document, or one of the system's own routines to
;; show or print a document without one. The Desktop ends for each of them.
;; In: a7 = the stack, with the return address, the <InstalledItem> that the file's name fits, a word that isn't 0 for a
;;   program, the file's object and the drive's letter, words, and the addresses of its folders and its name
;; Out: d0 = 1 when the Desktop has to end, else 0
;; Uses: d1-d2, a0-a2
.proc OpenListedFile
    .enum Frame
        LOCALS = -$2C
        KEEPS_COMMAND = -$2C
        COMMAND = -$1C
        HEIGHT = -$14
        WIDTH = -$12
        Y = -$10
        X = -$E
        PARENT_HEIGHT = -$C
        PARENT_WIDTH = -$A
        PARENT_Y = -8
        PARENT_X = -6
        ENDS = -4
        GOES_ON = -2
        ITEM = 8
        IS_PROGRAM = $C
        OBJECT = $E
        DRIVE = $10
        FOLDERS = $12
        NAME = $16
    .endenum
    ; A5: the <InstalledItem>. A4: the program's path. A3: <DesktopData>. D7: whether the program uses GEM. D5: whether
    ; it takes parameters. D4: whether the record is a general one.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [Frame::ITEM,a6],a5
    movea.l [DesktopState],a3
    move.l a6,[a7]

    ; The place of the icon isn't used.
    addi.l #Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::WIDTH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::X,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetPlaceInTree
    adda.l #18,a7
    move.l a6,[a7]
    addi.l #Frame::PARENT_HEIGHT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PARENT_WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PARENT_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PARENT_X,[a7]
    move.w [DesktopData::ROOT,a3],-[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetPlaceInTree
    adda.l #18,a7
    move.w [Frame::PARENT_X,a6],d0
    add.w d0,[Frame::X,a6]
    move.w [Frame::PARENT_Y,a6],d0
    add.w d0,[Frame::Y,a6]
    clr.w [Frame::ENDS,a6]
    move.w [InstalledItem::FLAGS,a5],d7
    and.w #ItemFlag::IS_GEM_PROGRAM,d7
    moveq #1,d6
    move.w [InstalledItem::FLAGS,a5],d5
    and.w #ItemFlag::TAKES_PARAMETERS,d5
    move.w [InstalledItem::FLAGS,a5],d0
    and.w #ItemFlag::KEEPS_COMMAND,d0
    move.w d0,[Frame::KEEPS_COMMAND,a6]
    movea.l [InstalledItem::NAME,a5],a0
    cmpi.b #'*',[a0]
    beq SetIsGeneral
    movea.l [InstalledItem::NAME,a5],a0
    cmpi.b #'?',[a0]
    beq SetIsGeneral
    movea.l [InstalledItem::NAME,a5],a0
    tst.b [a0]
    beq SetIsGeneral
    clr.w d0
    bra HasIsGeneral
    SetIsGeneral:
    moveq #1,d0
    HasIsGeneral:
    move.w d0,d4
    tst.w [Frame::KEEPS_COMMAND,a6]
    bne IsInFolder
    move.l [Frame::FOLDERS,a6],[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    CallGem OpenPath
    addq.l #2,a7
    IsInFolder:
    ; Nothing is known yet: no program and no command line.
    clr.l d0
    move.l d0,[Frame::COMMAND,a6]
    movea.l d0,a4
    clr.b [DesktopData::PROGRAM,a3]
    clr.b [DesktopData::COMMAND + 1,a3]
    move.w #1,[Frame::GOES_ON,a6]
    tst.w d4
    bne IsGeneral

    ; A document with a program: the name is the command line.
    tst.w [Frame::IS_PROGRAM,a6]
    bne IsGeneral
    movea.l [InstalledItem::NAME,a5],a4
    move.l [Frame::NAME,a6],[Frame::COMMAND,a6]
    bra.w TestIfGoesOn

    ; A program, for which the dialog may ask for parameters.
    IsGeneral:
    tst.w [Frame::IS_PROGRAM,a6]
    beq IsDocument
    tst.w d5
    beq TakesNothing
    lea [DesktopData::PROGRAM,a3],a4
    lea [DesktopData::COMMAND + 1,a3],a0
    move.l a0,[Frame::COMMAND,a6]
    move.l [Frame::COMMAND,a6],[a7]
    move.l a4,-[a7]
    move.l #NoParameters,-[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem AskForParameters
    adda.l #12,a7
    move.w d0,[Frame::GOES_ON,a6]
    bra IsAsked
    TakesNothing:
    movea.l [Frame::NAME,a6],a4
    IsAsked:
    bra.w TestIfGoesOn
    IsDocument:
    clr.l [a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::DOCUMENT,-[a7]
    move.w #3,-[a7]
    .else
    move.l #1 << 16 | DesktopText::DOCUMENT,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d0,[Frame::GOES_ON,a6]
    lea [DesktopData::PROGRAM,a3],a4
    lea [DesktopData::COMMAND + 1,a3],a0
    move.l a0,[Frame::COMMAND,a6]
    move.w [Frame::GOES_ON,a6],d0
    bra ChooseButton
    ShowTheFile:
    move.w #SHOW_A_FILE,[a7]
    move.w #1,-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DesktopText::TYPE,-[a7]
    CallGem GetProgramName
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem KeepProgramToRun
    adda.l #10,a7
    move.w d0,[Frame::GOES_ON,a6]
    bra TestIfGoesOn
    PrintTheFile:
    move.w #PRINT_A_FILE,[a7]
    move.w #1,-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DesktopText::PRINT,-[a7]
    CallGem GetProgramName
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem KeepProgramToRun
    adda.l #10,a7
    move.w d0,[Frame::GOES_ON,a6]
    moveq #1,d7
    bra TestIfGoesOn
    IsCanceled:
    clr.w [Frame::GOES_ON,a6]
    bra TestIfGoesOn
    ChooseButton:
    cmp.w #1,d0
    beq ShowTheFile
    cmp.w #2,d0
    beq PrintTheFile
    cmp.w #3,d0
    beq IsCanceled
    TestIfGoesOn:
    ; The program and the command line are copied to <DesktopData::PROGRAM> and <DesktopData::COMMAND>, unless they are
    ; there.
    tst.w [Frame::GOES_ON,a6]
    beq Return
    move.l a3,d0
    add.l #DesktopData::PROGRAM,d0
    cmpa.l d0,a4
    beq HasProgram
    move.l a4,d0
    beq HasProgram
    move.l a3,[a7]
    addi.l #DesktopData::PROGRAM,[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    HasProgram:
    move.l a3,d0
    add.l #DesktopData::COMMAND + 1,d0
    cmp.l [Frame::COMMAND,a6],d0
    beq HasCommand
    tst.l [Frame::COMMAND,a6]
    beq HasCommand
    move.l a3,[a7]
    addi.l #DesktopData::COMMAND + 1,[a7]
    move.l [Frame::COMMAND,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; <ItemFlag::KEEPS_COMMAND> is that of a program in the cartridge, for which <SetProgram> doesn't count the command
    ; line.
    HasCommand:
    tst.w [Frame::KEEPS_COMMAND,a6]
    beq RunIt
    move.b #COMMAND_FROM_CARTRIDGE,[DesktopData::COMMAND,a3]
    RunIt:
    move.w [Frame::OBJECT,a6],[a7]
    move.w [DesktopData::WINDOW,a3],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem SetProgram
    addq.l #6,a7
    move.w d0,[Frame::ENDS,a6]
    Return:
    move.w [Frame::ENDS,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Opens a window for a drive or the cartridge.
;; Out: d0 = 0
.proc OpenDrive
    .enum Frame
        OBJECT = 8
    .endenum
    ; D4: the drive's letter. D5: the result. D7: the object. A4: the <IconDetails>. A5: the <DesktopWindow>.
    link a6,#0
    movem.l d3-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    movea.l [DesktopState],a3
    clr.w d5
    move.w d7,[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    movea.l d0,a4
    move.w #1,[a7]
    CallGem ShowBusy
    move.w [IconDetails::LETTER,a4],d4
    and.w #$FF,d4
    move.w d7,[a7]
    CallGem TakeWindow
    movea.l d0,a5
    move.l a5,d0
    bne HasWindow
    move.l a3,[a7]
    addi.l #DesktopData::MESSAGE_TEXT,[a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::NO_WINDOW,-[a7]
    move.w #TEXT_RESOURCE,-[a7]
    .else
    move.l #TEXT_RESOURCE << 16 | DesktopText::NO_WINDOW,-[a7]
    .endif
    CallGem FindResourceAndYield
    addq.l #4,a7
    move.l [DesktopData::MESSAGE_TEXT,a3],[a7]
    move.w #1,-[a7]
    CallGem ShowAlertAndYield
    addq.l #2,a7
    move.w d0,d6
    bra IsDone
    HasWindow:
    cmp.w #'c',d4
    beq IsCartridge
    move.w d4,[a7]
    CallGem CanUseDrive
    bra TestGemdosFailed
    IsCartridge:
    clr.w [GemdosFailed]
    TestGemdosFailed:
    tst.w [GemdosFailed]
    bne DoFreeWindow
    .if TOS_VERSION >= $102
    cmp.w #'c',d4
    beq ShowRoot
    .endif
    move.l #NoFolders,[a7]
    move.w d4,-[a7]

    ; All in the root.
    CallGem OpenPath
    addq.l #2,a7
    ShowRoot:
    move.l a3,d0
    move.w [DesktopWindow::ROOT,a5],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    move.l #AnyKind,-[a7]
    move.l #AnyName,-[a7]
    move.l #NoFolders2,-[a7]
    move.w d4,-[a7]
    move.w d7,-[a7]
    move.w #1,-[a7]
    move.l a5,-[a7]
    CallGem ShowFolder
    adda.l #22,a7
    bra IsDone
    DoFreeWindow:
    move.l a5,[a7]
    CallGem FreeWindow
    IsDone:
    clr.w [a7]
    CallGem ShowBusy
    move.w d5,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Has a window show another folder.
;; In: a7 = the stack, with the return address, the <DesktopWindow>, the object of the folder's icon, or 0, and the
;;   drive's letter, words, and the addresses of the folders and of the name and the kind in the pattern
;; Out: d0 = 0
;; Uses: d1-d2, a0-a2
.proc GoToFolderInWindow
    .enum Frame
        LOCALS = -$C
        AREA = -$C
        RESULT = -4
        WINDOW = 8
        OBJECT = $C
        DRIVE = $E
        FOLDERS = $10
        NAME = $14
        KIND = $18
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    lea [Frame::AREA,a6],a4
    clr.w [Frame::RESULT,a6]
    move.l a4,[a7]
    addq.l #6,[a7]
    move.l a4,-[a7]
    addq.l #4,[a7]
    move.l a4,-[a7]
    addq.l #2,[a7]
    move.l a4,-[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w #1,[a7]
    CallGem ShowBusy
    move.w [Frame::DRIVE,a6],[a7]
    CallGem CanUseDrive
    tst.w [GemdosFailed]
    bne IsDone
    move.l #NoFolders5,[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    CallGem OpenPath
    addq.l #2,a7
    move.l [Frame::FOLDERS,a6],[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    CallGem OpenPath
    addq.l #2,a7
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem FreeFolder
    tst.w [GemdosFailed]
    beq IsOpen

    ; When the folder can't be opened, it shows the root.
    move.l #NoFolders3,[Frame::FOLDERS,a6]
    move.l #AnyName2,[Frame::NAME,a6]
    move.l #AnyKind2,[Frame::KIND,a6]
    IsOpen:
    move.l a4,[a7]
    move.l [Frame::KIND,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::DRIVE,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    .else
    move.l [Frame::OBJECT,a6],-[a7]
    .endif
    clr.w -[a7]
    move.l a5,-[a7]
    CallGem ShowFolder
    adda.l #22,a7
    IsDone:
    clr.w [a7]
    CallGem ShowBusy
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Opens an icon.
;; In: a7 = the stack, with the return address and the object, a word
;; Out: d0 = 1 when the Desktop has to end for a program, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc OpenSelected
    .enum Frame
        LOCALS = -$92
        KIND = -$92
        NAME = -$8E
        FOLDERS = -$84
        IS_PROGRAM = -$A
        DRIVE = -8
        FILE = -6
        RESULT = -2
        OBJECT = 8
    .endenum
    ; A5: the icon's <InstalledItem>. A4: the <DesktopWindow> it is in. A3: <DesktopData>. D7: the icon's object.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    movea.l [DesktopState],a3
    clr.w [Frame::RESULT,a6]
    move.l a6,[a7]
    addi.l #Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILE,[a7]
    move.w d7,-[a7]
    move.w [DesktopData::WINDOW,a3],-[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a5
    tst.w [DesktopData::WINDOW,a3]
    bne IsInWindow
    clr.w [Frame::DRIVE,a6]
    bra HasPath

    ; The parts of the window's path.
    IsInWindow:
    move.w [DesktopData::WINDOW,a3],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a4
    .if TOS_VERSION >= $102
    move.l #CartridgeTitle,[a7]
    move.l a4,-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq ClearFromCartridge
    move.w #1,[FromCartridge]
    bra TestFile
    ClearFromCartridge:
    clr.w [FromCartridge]
    .endif
    TestFile:
    tst.l [Frame::FILE,a6]
    beq HasPath
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::DRIVE,[a7]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem TakePathApart
    adda.l #16,a7
    HasPath:
    move.l a5,d0
    beq.w Answer
    move.w [InstalledItem::KIND,a5],d0
    bra.w ChooseKind
    OpenIt:
    move.l [Frame::FILE,a6],[a7]
    addi.l #ListedFile::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.w d7,-[a7]
    move.w [Frame::IS_PROGRAM,a6],-[a7]
    move.l a5,-[a7]
    CallGem OpenListedFile
    adda.l #14,a7
    move.w d0,[Frame::RESULT,a6]
    bra.w Answer
    OpenAFolder:
    ; A folder's name goes behind the path in the window.
    tst.b [Frame::FOLDERS,a6]
    beq HasSeparator
    move.l a6,[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.l #FolderSeparator,-[a7]
    CallGem AppendText
    addq.l #4,a7
    HasSeparator:
    move.l a6,[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.l [Frame::FILE,a6],-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.w d7,-[a7]
    move.l a4,-[a7]
    CallGem GoToFolderInWindow
    adda.l #16,a7
    move.w d0,[Frame::RESULT,a6]
    bra Answer
    OpenADrive:
    move.w d7,[a7]
    CallGem OpenDrive
    move.w d0,[Frame::RESULT,a6]
    bra Answer
    OpenTheCartridge:
    move.w d7,[a7]
    CallGem OpenDrive
    move.w d0,[Frame::RESULT,a6]
    bra Answer
    TellOfTrash:
    move.l a3,[a7]
    addi.l #DesktopData::MESSAGE_TEXT,[a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::OPENS_TRASH,-[a7]
    move.w #TEXT_RESOURCE,-[a7]
    .else
    move.l #TEXT_RESOURCE << 16 | DesktopText::OPENS_TRASH,-[a7]
    .endif
    CallGem FindResourceAndYield
    addq.l #4,a7
    move.l [DesktopData::MESSAGE_TEXT,a3],[a7]
    move.w #1,-[a7]
    CallGem ShowAlertAndYield
    addq.l #2,a7
    bra Answer
    ChooseKind:
    cmp.w #ItemKind::CARTRIDGE,d0
    bhi Answer
    asl.w #2,d0
    movea.w d0,a0
    adda.l #OpenRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Answer:
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Shows what is known of an icon.
;; In: a7 = the stack, with the return address and the object, a word
;; Out: d0 = 0
;; Uses: d1-d2, a0-a2
.proc ShowInfo
    .enum Frame
        LOCALS = -$E
        DETAILS = -$E
        FILE = -$A
        IS_PROGRAM = -6
        IS_CONFIRMED = -4
        RESULT = -2
        OBJECT = 8
    .endenum
    ; D7: the object. A5: its <InstalledItem>. A4: the <DesktopWindow>. A3: <DesktopData>.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    movea.l [DesktopState],a3
    clr.w [Frame::RESULT,a6]
    move.l a6,[a7]
    subq.l #-Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FILE,[a7]
    move.w d7,-[a7]
    move.w [DesktopData::WINDOW,a3],-[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a5
    tst.w [DesktopData::WINDOW,a3]
    beq TestItem
    move.w [DesktopData::WINDOW,a3],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a4
    TestItem:
    move.l a5,d0
    beq.w Answer
    move.w [InstalledItem::KIND,a5],d0
    bra.w ChooseKind
    AboutAFile:
    movea.l [DesktopWindow::FOLDER,a4],a0
    move.b [FolderRecord::PATH,a0],d0
    ext.w d0
    move.w d0,[a7]
    CallGem CanUseDrive
    tst.w [GemdosFailed]
    bne.w Answer
    move.l [Frame::FILE,a6],[a7]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem ShowFileInfo
    addq.l #4,a7
    move.w d0,[Frame::IS_CONFIRMED,a6]

    ; The file's window is read anew after `OK`, even when nothing was changed.
    tst.w [Frame::IS_CONFIRMED,a6]
    beq FileDone
    move.l a4,[a7]
    CallGem RefreshSameFolder
    FileDone:
    bra.w Answer

    AboutFolder:
    movea.l [DesktopWindow::FOLDER,a4],a0
    move.b [FolderRecord::PATH,a0],d0
    ext.w d0
    move.w d0,[a7]
    CallGem CanUseDrive
    tst.w [GemdosFailed]
    bne.w Answer
    move.l [Frame::FILE,a6],[a7]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem ShowFolderInfo
    addq.l #4,a7
    bra Answer
    AboutDisk:
    move.w d7,[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::DETAILS,a6]
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LETTER,a0],[a7]
    andi.w #$FF,[a7]
    CallGem CanUseDrive
    tst.w [GemdosFailed]
    bne Answer
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LETTER,a0],[a7]
    andi.w #$FF,[a7]
    CallGem ShowDiskInfo
    bra Answer
    AboutTrash:
    move.l [DesktopData::TRASH_TREE,a3],d6
    clr.w [a7]
    move.l d6,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    movea.l d6,a0
    adda.l #TRASH_OK * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    bra Answer
    ChooseKind:
    tst.w d0
    beq.w AboutAFile
    cmp.w #ItemKind::FOLDER,d0
    beq.w AboutFolder
    cmp.w #ItemKind::DRIVE,d0
    beq AboutDisk
    cmp.w #ItemKind::TRASH,d0
    beq AboutTrash
    Answer:
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Asks whether to format the disk of a drive's icon, and starts the dialog for it.
;; Out: d0 = 1 when the Desktop has to end for it, and otherwise 0
.proc FormatDisk
    .enum Frame
        LOCALS = -$10
        LETTER = -$10
        NAME = -$A
        VALUES = -6
        IS_PROGRAM = -2
        OBJECT = 8
    .endenum
    ; D7: the object.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    movea.l [DesktopState],a3
    clr.w d6
    suba.l a5,a5

    ; Only an icon on the desktop can be a drive's.
    tst.w [DesktopData::WINDOW,a3]
    bne TestKind
    move.w d7,[a7]
    CallGem GetIconName
    move.l d0,[Frame::NAME,a6]
    move.l a6,[a7]
    subq.l #-Frame::IS_PROGRAM,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w d7,-[a7]
    .if TOS_VERSION < $102
    move.w #-1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | $FFFF,-[a7]
    .endif
    CallGem FindInstalledItem
    adda.l #10,a7
    movea.l d0,a5
    TestKind:
    move.l a5,d0
    beq.w IsDone
    move.w [InstalledItem::KIND,a5],d0
    bra.w ChooseKind
    AskToFormat:
    move.w d7,[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    movea.l d0,a4
    move.w [IconDetails::LETTER,a4],d0
    and.w #$FF,d0
    move.b d0,[Frame::LETTER,a6]
    clr.b [Frame::LETTER + 1,a6]
    lea [Frame::LETTER,a6],a0
    move.l a0,[Frame::VALUES,a6]
    move.l a6,[a7]
    subq.l #-Frame::VALUES,[a7]
    .if TOS_VERSION < $102
    move.w #9,-[a7]
    move.w #2,-[a7]
    .else
    move.l #2 << 16 | DesktopText::ERASES_DISK,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d0,d5
    move.l a6,[a7]
    addi.l #Frame::LETTER + 1,[a7]
    move.l #FormatOption,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    cmp.w #1,d5
    bne Answer
    move.w #FORMAT_A_DISK,[a7]
    move.w #1,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::LETTER,[a7]
    move.w #3,-[a7]
    CallGem GetProgramName
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem KeepProgramToRun
    adda.l #10,a7
    move.w d0,d5
    tst.w d5
    beq Answer
    move.w d7,[a7]
    move.w [DesktopData::WINDOW,a3],-[a7]
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | 1,-[a7]
    .endif
    CallGem SetProgram
    addq.l #6,a7
    move.w d0,d6
    Answer:
    .if TOS_VERSION < $102
    bra IsDone
    .endif
    bra IsDone
    ChooseKind:
    cmp.w #2,d0
    beq.w AskToFormat
    IsDone:
    move.w d6,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Closes a window for good, with a box that shrinks to the icon it was opened from.
;; Out: d0 = 0
.proc CloseFolderWindow
    .enum Frame
        LOCALS = -8
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        WINDOW = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopState],a4
    clr.w d6
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    movea.l a4,a0
    move.w [DesktopWindow::ITEM,a5],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [DesktopData::ITEMS + ScreenObject::Y,a0],[a7]
    movea.l a4,a0
    move.w [DesktopWindow::ITEM,a5],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [DesktopData::ITEMS + ScreenObject::X,a0],-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    move.w #1,-[a7]
    CallGem ShrinkWindow
    addq.l #6,a7
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem FreeFolder
    move.l a5,[a7]
    CallGem FreeWindow

    ; The window that is on top now is selected.
    CallGem FindTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq SetClickedWindow
    move.w [DesktopWindow::WINDOW,a5],[DesktopData::CLICKED_WINDOW,a4]
    bra SelectTopWindow
    SetClickedWindow:
    clr.w [DesktopData::CLICKED_WINDOW,a4]
    SelectTopWindow:
    move.w #1,[a7]
    move.w [DesktopData::CLICKED_WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Has a window show the folder above, with a box that shrinks to the window's middle.
;; In: a7 = the stack, with the return address, the <DesktopWindow>, the drive's letter, a word, and the addresses of
;;   the folders and of the name and the kind in the pattern
;; Out: d0 = 0
;; Uses: d1-d2, a0-a2
.proc GoUpInWindow
    .enum Frame
        LOCALS = -$10
        MIDDLE_Y = -$10
        MIDDLE_X = -$E
        AREA = -$C
        RESULT = -4
        WINDOW = 8
        DRIVE = $C
        FOLDERS = $E
        NAME = $12
        KIND = $16
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    lea [Frame::AREA,a6],a3
    movea.l [DesktopState],a4
    clr.w [Frame::RESULT,a6]
    move.l a3,[a7]
    addq.l #6,[a7]
    move.l a3,-[a7]
    addq.l #4,[a7]
    move.l a3,-[a7]
    addq.l #2,[a7]
    move.l a3,-[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [Rectangle::WIDTH,a3],d0
    ext.l d0
    divs #2,d0
    add.w [a3],d0
    move.w [DesktopData::ICON_WIDTH,a4],d1
    ext.l d1
    divs #2,d1
    sub.w d1,d0
    move.w d0,[Frame::MIDDLE_X,a6]
    move.w [Rectangle::HEIGHT,a3],d0
    ext.l d0
    divs #2,d0
    add.w [Rectangle::Y,a3],d0
    move.w [DesktopData::ICON_HEIGHT,a4],d1
    ext.l d1
    divs #2,d1
    sub.w d1,d0
    move.w d0,[Frame::MIDDLE_Y,a6]
    move.w [Frame::MIDDLE_Y,a6],[a7]
    move.w [Frame::MIDDLE_X,a6],-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    clr.w -[a7]
    CallGem ShrinkWindow
    addq.l #6,a7
    move.l [Frame::KIND,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallGem GoToFolderInWindow
    adda.l #16,a7
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Closes a window's folder: it shows the one above, and the window closes for a root or when that is wanted.
;; Out: d0 = 0
.proc CloseFolder
    .enum Frame
        LOCALS = -$8A
        KIND = -$8A
        NAME = -$86
        FOLDERS = -$7C
        DRIVE = -2
        WINDOW = 8
        CLOSES_WINDOW = $C
    .endenum
    ; A3: the place. A4: the start. D6: the result. D7: whether to close the window.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [Frame::CLOSES_WINDOW,a6],d7
    clr.w d6
    clr.l [a7]
    move.w #2,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::DRIVE,[a7]
    move.l [DesktopWindow::FOLDER,a5],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem TakePathApart
    adda.l #16,a7
    tst.w d7
    beq TestFolders
    clr.b [Frame::FOLDERS,a6]
    TestFolders:
    tst.b [Frame::FOLDERS,a6]
    bne SetPlace
    move.l a5,[a7]
    CallGem CloseFolderWindow
    move.w d0,d6
    bra DoShowBusy

    ; The last folder is taken from the path.
    SetPlace:
    lea [Frame::FOLDERS,a6],a3
    move.l a3,d0
    movea.l d0,a4
    move.l a6,[a7]
    addi.l #Frame::FOLDERS,[a7]
    CallGem MeasureText
    subq.w #1,d0
    ext.l d0
    adda.l d0,a3
    bra TestStart
    RepeatStepPlace:
    subq.l #1,a3
    TestStart:
    cmpa.l a4,a3
    beq DoGoUpInWindow
    cmpi.b #BACKSLASH,[a3]
    bne RepeatStepPlace
    DoGoUpInWindow:
    clr.b [a3]
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.l a5,-[a7]
    CallGem GoUpInWindow
    adda.l #14,a7
    move.w d0,d6
    DoShowBusy:
    clr.l [a7]
    clr.w -[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Whether a drive exists and has a disk that can be read. A missing drive gets an alert, and so does a disk in the
;; drives A and B that can't be read, which can be tried again. Other drives aren't read.
;; In: a7 = the stack, with the return address and the drive's letter, a word
;; Out: GemdosFailed = 1 when it can't be used, else 0; without memory to read a sector there is an alert, but it is 0
;; Uses: d0-d2, a0-a2
.proc CanUseDrive
    .enum Frame
        LOCALS = -4
        DRIVES = -4
        LETTER = 8
    .endenum
    ; D7: the memory for a sector. D6: the answer. D5: whether to try again. D4: the drive's number.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]
    moveq #1,d5
    clr.w [GemdosFailed]

    ; The BIOS knows which drives there are.
    move.w #BIOS_DRIVES,[a7]
    CallGem AskBios, AskBios2
    move.l d0,[Frame::DRIVES,a6]
    move.w [Frame::LETTER,a6],d4
    add.w #-'A',d4
    move.l [Frame::DRIVES,a6],d0
    move.w d4,d1
    asr.l d1,d0
    move.l d0,[Frame::DRIVES,a6]
    move.l [Frame::DRIVES,a6],d0
    and.l #1,d0
    move.l d0,[Frame::DRIVES,a6]
    tst.l [Frame::DRIVES,a6]
    bne IsThere
    move.w #GEM_NO_DRIVE,[a7]
    CallGem ShowGemdosError
    move.w #1,[GemdosFailed]
    bra.w Return

    IsThere:
    cmpi.w #'C',[Frame::LETTER,a6]
    bge.w IsDone
    move.l #512,[a7]
    CallGem CallMalloc
    move.l d0,d7
    tst.l d7
    beq.w HasNoMemory
    bra TestIfTryAgain
    TryIt:
    move.w #1,[a7]
    CallGem ShowBusy
    move.w #1,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w #1,-[a7]
    move.w [Frame::LETTER,a6],-[a7]
    addi.w #-'A',[a7]
    clr.l -[a7]
    move.l d7,-[a7]
    move.w #READ_DISK_CALL,-[a7]
    CallGem AskXbios
    adda.l #18,a7
    move.w d0,d6
    tst.w d6
    beq IsRead
    cmp.w #DISK_CHANGED_ERROR,d6
    beq IsRead
    move.w [Frame::LETTER,a6],[a7]
    addi.w #-'A',[a7]
    cmp.w #SEEK_ERROR,d6
    bne IsNoDisk
    move.w #1,-[a7]
    bra HasKind

    IsNoDisk:
    move.w #2,-[a7]
    HasKind:
    CallGem ShowErrorAlert
    addq.l #2,a7
    move.w d0,d5
    bra TestIfTryAgain
    IsRead:
    clr.w d5
    TestIfTryAgain:
    tst.w d5
    bne TryIt

    ; `Rwabs` without a buffer tells the BIOS that the disk has been changed, by the number 2 in place of the count.
    move.w [Frame::LETTER,a6],[a7]
    addi.w #-'A',[a7]
    clr.w -[a7]
    move.w #2,-[a7]
    clr.l -[a7]
    clr.w -[a7]
    move.w #BIOS_SECTORS,-[a7]
    CallGem AskBios, AskBios2
    adda.l #12,a7
    move.l d7,[a7]
    CallGem CallMfree, CallMfree2
    tst.w d6
    beq IsTried
    cmp.w #DISK_CHANGED_ERROR,d6
    beq IsTried
    move.w #1,[GemdosFailed]
    IsTried:
    bra IsDone
    HasNoMemory:
    move.w #GEM_NO_MEMORY,[a7]
    CallGem ShowGemdosError
    IsDone:
    clr.w [a7]
    CallGem ShowBusy
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc
