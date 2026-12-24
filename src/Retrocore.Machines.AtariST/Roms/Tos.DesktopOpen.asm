; retrocore: style=strict
;; TOS 1.04: HOW THE DESKTOP OPENS THINGS
;;
;; What <MenuItem::OPEN> and <MenuItem::SHOW_INFO> do, and how windows open, change and close. Tos.asm describes the
;; system as a whole.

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
    pea [Frame::AREA,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    addq.l #8,a7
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
    pea [Frame::AREA,a6]
    move.l #DesktopArea,-[a7]
    clr.w -[a7]
    move.w d6,-[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],-[a7]
    move.w d7,-[a7]
    CallGem SetIconsInArea
    adda.w #24,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Makes a window, or the desktop for 0, the one whose icons count as selected.
.proc SelectWindow
    .enum Frame
        LOCALS = -8
        AREA = -8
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
    beq SetRoot2
    move.w d7,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5

    ; If that is wanted, the window's icons are placed anew.
    tst.w d6
    beq SetRoot
    pea [Frame::AREA,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    addq.l #8,a7
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.l a5,-[a7]
    CallGem PlaceFiles
    adda.w #12,a7
    SetRoot:
    move.w [DesktopWindow::ROOT,a5],[DesktopData::ROOT,a4]
    bra SetWindow
    SetRoot2:
    move.w #1,[DesktopData::ROOT,a4]
    SetWindow:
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
    move.w #WindowField::FIRST_VISIBLE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    addq.l #4,a7
    bra TestWidth
    RepeatDoIntersectRectangles:
    move.l a4,[a7]
    pea [Frame::AREA,a6]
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
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    move.w #8,-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallGem DrawObjectsAndYield
    adda.w #16,a7
    DoGetWindowArea:
    move.l a4,[a7]
    move.w #WindowField::NEXT_VISIBLE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    addq.l #4,a7
    TestWidth:
    tst.w [Rectangle::WIDTH,a4]
    beq DoSetMouseShapeAndYield2
    tst.w [Rectangle::HEIGHT,a4]
    bne RepeatDoIntersectRectangles
    DoSetMouseShapeAndYield2:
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
.proc AlignPlace
    .enum Frame
        LOCALS = -8
        AREA = -8
        X = 8
        Y = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::X,a6],a5
    movea.l [Frame::Y,a6],a4
    pea [Frame::AREA,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    clr.w -[a7]
    CallGem GetWindowArea
    addq.l #8,a7
    move.w [a5],[Frame::AREA,a6]
    move.w [Frame::AREA,a6],d0
    and.w #$F,d0
    move.w d0,[a5]
    cmpi.w #8,[a5]
    bge DoGetLarger
    move.w [Frame::AREA,a6],d0
    and.w #$FFF0,d0
    move.w d0,[a5]
    bra DoGetLarger2
    DoGetLarger:
    move.w [Frame::AREA,a6],d0
    and.w #$FFF0,d0
    add.w #16,d0
    move.w d0,[a5]
    DoGetLarger2:
    move.w [Frame::AREA + Rectangle::Y,a6],[a7]
    move.w [a4],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[a4]
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Draws a box that grows from a selected icon to a rectangle, makes the icon normal, and opens the window, if that is
;; wanted.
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
    ; A3: the parent area. D5: the object. D6: the window. D7: whether to open the window.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    move.w [Frame::OPENS,a6],d7
    move.w [Frame::WINDOW,a6],d6
    move.w [Frame::OBJECT,a6],d5
    lea [Frame::PARENT_AREA,a6],a3
    movea.l [DesktopState],a4
    pea [Frame::AREA + Rectangle::Y,a6]
    pea [Frame::AREA,a6]
    CallNear AlignPlace
    addq.l #8,a7
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w d5,-[a7]
    pea [DesktopData::ITEMS,a4]
    CallNear GetPlaceInTree
    adda.w #22,a7
    pea [6,a3]
    pea [4,a3]
    pea [2,a3]
    move.l a3,-[a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    pea [DesktopData::ITEMS,a4]
    CallNear GetPlaceInTree
    adda.w #22,a7
    move.w [a3],d0
    add.w d0,[Frame::X,a6]
    move.w [2,a3],d0
    add.w d0,[Frame::Y,a6]

    ; For a line of text the box starts as wide as it gets.
    movea.l a4,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmpi.w #ObjectKind::OWN_DRAWING,[DesktopData::ITEMS + ScreenObject::KIND,a0]
    bne DoGrowBoxAndYield
    move.w [Frame::AREA + Rectangle::WIDTH,a6],[Frame::WIDTH,a6]
    DoGrowBoxAndYield:
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::HEIGHT,a6],-[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    CallGem GrowBoxAndYield
    adda.w #16,a7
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
    adda.w #20,a7
    tst.w d7
    beq SetClickedWindow
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w d6,-[a7]
    CallGem OpenWindowAndYield
    adda.w #10,a7
    SetClickedWindow:
    move.w d6,[DesktopData::CLICKED_WINDOW,a4]
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Closes a window, if that is wanted, and draws a box that shrinks from it to an icon's place.
.proc ShrinkWindow
    .enum Frame
        LOCALS = -8
        AREA = -8
        CLOSES = 8
        WINDOW = $A
        PLACE = $C
    .endenum
    ; D6: the window. D7: whether to close the window.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::CLOSES,a6],d7
    move.w [Frame::WINDOW,a6],d6
    movea.l [DesktopState],a5
    pea [Frame::AREA,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d6,-[a7]
    CallGem GetWindowArea
    addq.l #8,a7
    tst.w d7
    beq DoShrinkBoxAndYield
    move.w d6,[a7]
    CallGem CloseWindowAndYield
    DoShrinkBoxAndYield:
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.l [DesktopData::ICON_WIDTH,a5],-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallGem ShrinkBoxAndYield
    adda.w #16,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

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
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    addq.l #4,a7
    move.l a4,[a7]
    move.w #WindowField::AREA_BEFORE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    addq.l #4,a7
    move.l a3,[a7]
    move.w #WindowField::FULL_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    addq.l #4,a7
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
    adda.w #12,a7
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.l [a3],-[a7]
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    CallGem ShrinkBoxAndYield
    adda.w #16,a7
    bra Return
    DoGrowBoxAndYield:
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.l [a3],-[a7]
    move.l [Rectangle::WIDTH,a5],-[a7]
    move.l [a5],-[a7]
    CallGem GrowBoxAndYield
    adda.w #16,a7
    move.l [Rectangle::WIDTH,a3],-[a7]
    move.l [a3],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem SetWindowFieldAndYield
    adda.w #12,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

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
    movem.l d4-d7/a4-a5,-[a7]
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
    adda.w #14,a7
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
    move.w [DesktopWindow::WINDOW,a5],d0
    bra SetClickedWindow2
    SetClickedWindow:
    clr.w d0
    SetClickedWindow2:
    movea.l [DesktopState],a1
    move.w d0,[DesktopData::CLICKED_WINDOW,a1]
    move.w #1,[a7]
    movea.l [DesktopState],a0
    move.w [DesktopData::CLICKED_WINDOW,a0],-[a7]
    CallNear SelectWindow
    addq.l #2,a7
    bra.w DoShowBusy
    bra DoReadFolder
    SetFolder:
    move.l [Frame::FOLDER,a6],[DesktopWindow::FOLDER,a5]

    ; The files, the title, and the information line. The cartridge has a title of its own.
    DoReadFolder:
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem ReadFolder
    cmp.w #'c',d5
    bne DoMakeTitle
    pea [DesktopWindow::TITLE,a5]
    movea.l [DesktopState],a0
    move.l [DesktopData::CARTRIDGE_NAME,a0],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    bra DoMakeInfoLine
    DoMakeTitle:
    move.l a5,[a7]
    CallGem MakeTitle
    DoMakeInfoLine:
    move.l a5,[a7]
    CallGem MakeInfoLine
    clr.l [a7]
    pea [DesktopWindow::TITLE,a5]
    move.w #WindowField::NAME,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SetWindowFieldAndYield
    addq.l #8,a7
    clr.l [a7]
    pea [DesktopWindow::INFO,a5]
    move.w #WindowField::INFO,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SetWindowFieldAndYield
    addq.l #8,a7

    ; The window opens from its icon.
    tst.w d6
    ble DoSelectWindow
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    move.w d6,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    move.w d7,-[a7]
    CallNear GrowFromIcon
    adda.w #14,a7
    tst.w d7
    beq DoSelectWindow
    move.l a5,[a7]
    CallGem PutWindowOnTop

    ; A window that is open already is drawn.
    DoSelectWindow:
    move.w #1,[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallNear SelectWindow
    addq.l #2,a7
    tst.w d7
    bne DoShowBusy
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallNear RedrawPlace
    adda.w #10,a7
    DoShowBusy:
    clr.w [a7]
    CallGem ShowBusy
    moveq #1,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Opens a file: starts a program or the program that belongs to a document, or shows or prints a document without one.
;; Out: d0 = 1 when the Desktop ends for a program, else 0. For a document that was shown it is 1 too.
.proc OpenListedFile
    .enum Frame
        LOCALS = -$38
        KEEPS_COMMAND = -$38
        NAME_TEXT = -$36
        COMMAND = -$1C
        HEIGHT = -$18
        WIDTH = -$16
        Y = -$14
        X = -$12
        PARENT_HEIGHT = -$10
        PARENT_WIDTH = -$E
        PARENT_Y = -$C
        PARENT_X = -$A
        IS_GENERAL = -8
        HAS_PARAMETERS = -6
        IS_FROM_DESKTOP = -4
        IS_GEM = -2
        WINDOW = 8
        ITEM = $C
        IS_PROGRAM = $10
        OBJECT = $12
        DRIVE = $14
        FOLDERS = $16
        NAME = $1A
    .endenum
    ; A5: the <InstalledItem> that the file's name fits. A4: <DesktopData>. A3: the program's path. D7: whether
    ; something is to be started. D6: a dialog's tree.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::ITEM,a6],a5
    movea.l [DesktopState],a4
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w [Frame::OBJECT,a6],-[a7]
    pea [DesktopData::ITEMS,a4]
    CallNear GetPlaceInTree
    adda.w #22,a7
    pea [Frame::PARENT_HEIGHT,a6]
    pea [Frame::PARENT_WIDTH,a6]
    pea [Frame::PARENT_Y,a6]
    pea [Frame::PARENT_X,a6]
    move.w [DesktopData::ROOT,a4],-[a7]
    pea [DesktopData::ITEMS,a4]
    CallNear GetPlaceInTree
    adda.w #22,a7

    ; The place of the icon isn't used.
    move.w [Frame::PARENT_X,a6],d0
    add.w d0,[Frame::X,a6]
    move.w [Frame::PARENT_Y,a6],d0
    add.w d0,[Frame::Y,a6]

    ; The flags, and whether the record is one for any name.
    move.w [InstalledItem::FLAGS,a5],d0
    and.w #2,d0
    move.w d0,[Frame::IS_GEM,a6]
    move.w #1,[Frame::IS_FROM_DESKTOP,a6]
    move.w [InstalledItem::FLAGS,a5],d0
    and.w #8,d0
    move.w d0,[Frame::HAS_PARAMETERS,a6]
    move.w [InstalledItem::FLAGS,a5],d0
    and.w #$10,d0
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
    bra SetIsGeneral2
    SetIsGeneral:
    moveq #1,d0
    SetIsGeneral2:
    move.w d0,[Frame::IS_GENERAL,a6]
    clr.l d0
    move.l d0,[Frame::COMMAND,a6]
    movea.l d0,a3
    clr.b [DesktopData::PROGRAM,a4]
    clr.b [DesktopData::COMMAND + 1,a4]
    moveq #1,d7

    ; A document with a program: the name is the command line.
    tst.w [Frame::IS_GENERAL,a6]
    bne TestIsProgram
    tst.w [Frame::IS_PROGRAM,a6]
    bne TestIsProgram
    movea.l [InstalledItem::NAME,a5],a3
    lea [DesktopData::SOURCE_PATH,a4],a0
    move.l a0,[Frame::COMMAND,a6]
    pea [DesktopData::SOURCE_PATH,a4]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    pea [DesktopData::PROGRAM,a4]
    move.l a3,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    move.l [Frame::WINDOW,a6],[a7]
    CallGem PutWindowOnTop
    bra.w StartIt

    ; A program, for which the dialog may ask for parameters.
    TestIsProgram:
    tst.w [Frame::IS_PROGRAM,a6]
    beq.w DoShowDesktopAlert
    tst.w [Frame::HAS_PARAMETERS,a6]
    beq TestStarts
    lea [DesktopData::COMMAND + 1,a4],a0
    move.l a0,[Frame::COMMAND,a6]
    move.l [DesktopData::OPEN_TREE,a4],d6
    move.w #1,[a7]
    move.w #1,-[a7]
    move.l d6,-[a7]
    pea [Frame::NAME_TEXT,a6]
    move.l [Frame::NAME,a6],-[a7]
    CallGem PutIntoDialog
    adda.w #14,a7
    move.l #NoParameters,[a7]
    move.w #OpenDialog::PARAMETERS,-[a7]
    move.l d6,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #OpenDialog::PARAMETERS,[a7]
    move.l d6,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    cmp.w #OpenDialog::OK,d0
    beq SetStarts
    clr.w d0
    bra SetStarts2
    SetStarts:
    moveq #1,d0
    SetStarts2:
    move.w d0,d7
    beq TestStarts
    move.l [Frame::COMMAND,a6],[a7]
    move.w #OpenDialog::PARAMETERS,-[a7]
    move.l d6,-[a7]
    CallGem GetDialogText
    addq.l #6,a7

    ; The path of the program is made of its parts.
    TestStarts:
    tst.w d7
    beq Skip
    lea [DesktopData::PROGRAM,a4],a3
    move.w [Frame::DRIVE,a6],d0
    ext.w d0
    move.b d0,[a3]
    clr.b [DesktopData::PROGRAM + 1 - DesktopData::PROGRAM,a3]
    move.l a3,[a7]
    move.l #RootText,-[a7]
    CallGem AppendText
    addq.l #4,a7
    movea.l [Frame::FOLDERS,a6],a0
    tst.b [a0]
    beq DoAppendText
    move.l a3,[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l a3,[a7]
    move.l #PathSeparator,-[a7]
    CallGem AppendText
    addq.l #4,a7
    DoAppendText:
    move.l a3,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem AppendText
    addq.l #4,a7
    Skip:
    bra.w StartIt

    ; A document without a program. The alert has buttons to show it, to print it and to stop.
    DoShowDesktopAlert:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::DOCUMENT,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d0,d7
    cmp.w #3,d7
    bne TestStarts2
    clr.w d0
    bra.w Return
    TestStarts2:
    cmp.w #1,d7
    bne PrintIt
    clr.l [a7]
    move.w #HIDE_POINTER,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    move.w #3,[a7]
    CallGem SwitchScreen
    clr.w [a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem TypeFile
    addq.l #4,a7
    move.w #2,[a7]
    CallGem SwitchScreen
    clr.l [a7]
    move.w #SHOW_POINTER,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    moveq #1,d0
    bra.w Return
    bra StartIt

    ; The dialog with the name stays while it is printed.
    PrintIt:
    move.l [DesktopData::PRINT_TREE,a4],d6
    pea [DesktopData::PRINTED_NAME,a4]
    move.l [Frame::NAME,a6],-[a7]
    CallGem SplitFileName
    addq.l #8,a7
    pea [DesktopData::PRINTED_NAME,a4]
    move.w #1,-[a7]
    move.l d6,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    move.w #1,[a7]
    CallGem ShowBusy
    move.l d6,[a7]
    CallGem ShowDialog
    move.w #1,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem TypeFile
    addq.l #4,a7
    move.l d6,[a7]
    CallGem HideDialog
    clr.w [a7]
    CallGem ShowBusy
    clr.w d0
    bra Return

    ; The command line is copied to <DesktopData::COMMAND>, unless it is there.
    StartIt:
    tst.w d7
    beq Answer
    move.l a4,d0
    add.l #DesktopData::COMMAND + 1,d0
    cmp.l [Frame::COMMAND,a6],d0
    beq TestKeepsCommand
    tst.l [Frame::COMMAND,a6]
    beq TestKeepsCommand
    pea [DesktopData::COMMAND + 1,a4]
    move.l [Frame::COMMAND,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7

    ; <ItemFlag::KEEPS_COMMAND> has <SetProgram> leave the command line as it is.
    TestKeepsCommand:
    tst.w [Frame::KEEPS_COMMAND,a6]
    beq DoSetProgram
    move.b #$FF,[DesktopData::COMMAND,a4]
    DoSetProgram:
    move.w [Frame::OBJECT,a6],[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    move.w [Frame::IS_FROM_DESKTOP,a6],-[a7]
    move.w [Frame::IS_GEM,a6],-[a7]
    CallGem SetProgram
    addq.l #6,a7
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Opens a window for a drive or the cartridge.
;; Out: d0 = 0
.proc OpenDrive
    .enum Frame
        OBJECT = 8
    .endenum
    ; D6: the drive. D7: the object.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    movea.l [DesktopState],a3
    move.w d7,[a7]
    pea [DesktopData::ITEMS,a3]
    CallNear GetObjectDetails
    addq.l #4,a7
    movea.l d0,a4
    move.w #1,[a7]
    CallGem ShowBusy
    move.w [IconDetails::LETTER,a4],d6
    and.w #$FF,d6
    move.w d7,[a7]
    CallGem TakeWindow
    movea.l d0,a5
    move.l a5,d0
    beq DoShowDesktopAlert
    move.w d6,[a7]
    CallNear CanUseDrive
    tst.w d0
    beq DoFreeWindow
    cmp.w #'c',d6
    beq UseNoFolders2
    move.l #NoFolders,[a7]
    move.w d6,-[a7]

    ; All in the root.
    CallGem OpenPath
    addq.l #2,a7
    UseNoFolders2:
    move.l a3,d0
    move.w [DesktopWindow::ROOT,a5],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    move.l #AnyKind,-[a7]
    move.l #AnyName,-[a7]
    move.l #NoFolders2,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w #1,-[a7]
    move.l a5,-[a7]
    CallNear ShowFolder
    adda.w #22,a7
    bra Skip
    DoFreeWindow:
    move.l a5,[a7]
    CallGem FreeWindow
    Skip:
    bra DoShowBusy
    DoShowDesktopAlert:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::NO_WINDOW,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    DoShowBusy:
    clr.w [a7]
    CallGem ShowBusy
    clr.w d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Has a window show another folder.
;; Out: d0 = 0
.proc GoToFolderInWindow
    .enum Frame
        LOCALS = -$A
        AREA = -$A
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
    move.l a4,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowArea
    addq.l #4,a7
    move.w #1,[a7]
    CallGem ShowBusy
    move.w [Frame::DRIVE,a6],[a7]
    CallNear CanUseDrive
    tst.w d0
    beq DoShowBusy
    move.l [Frame::FOLDERS,a6],[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    CallGem OpenPath
    addq.l #2,a7
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem FreeFolderRecord
    tst.w [GemdosFailed]
    beq DoShowFolder

    ; When the folder can't be opened, it shows the root.
    move.l #NoFolders3,[Frame::FOLDERS,a6]
    move.l #AnyName2,[Frame::NAME,a6]
    move.l #AnyKind2,[Frame::KIND,a6]
    DoShowFolder:
    move.l a4,[a7]
    move.l [Frame::KIND,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    move.l [Frame::OBJECT,a6],-[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallNear ShowFolder
    adda.w #22,a7
    DoShowBusy:
    clr.w [a7]
    CallGem ShowBusy
    clr.w d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Opens an icon.
;; Out: d0 = 1 when the Desktop ends for a program. After a document was shown it is 1 too.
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
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::FILE,a6]
    move.w d7,-[a7]
    move.w [DesktopData::WINDOW,a3],-[a7]
    CallGem FindItemOfObject
    adda.w #12,a7
    movea.l d0,a5
    tst.w [DesktopData::WINDOW,a3]
    bne DoFindDesktopWindow
    clr.w [Frame::DRIVE,a6]
    bra UseKind

    ; The parts of the window's path.
    DoFindDesktopWindow:
    move.w [DesktopData::WINDOW,a3],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a4
    move.l [DesktopData::CARTRIDGE_NAME,a3],[a7]
    pea [DesktopWindow::TITLE,a4]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq SetFromCartridge
    moveq #1,d0
    bra SetFromCartridge2
    SetFromCartridge:
    clr.w d0
    SetFromCartridge2:
    move.w d0,[FromCartridge]
    tst.l [Frame::FILE,a6]
    beq UseKind
    pea [Frame::KIND,a6]
    pea [Frame::NAME,a6]
    pea [Frame::FOLDERS,a6]
    pea [Frame::DRIVE,a6]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem TakePathApart
    adda.w #20,a7
    UseKind:
    move.l a5,d0
    beq.w Answer
    move.w [InstalledItem::KIND,a5],d0
    bra.w TestIt
    OpenIt:
    move.l [Frame::FILE,a6],[a7]
    addi.l #ListedFile::NAME,[a7]
    pea [Frame::FOLDERS,a6]
    move.w [Frame::DRIVE,a6],-[a7]
    move.w d7,-[a7]
    move.w [Frame::IS_PROGRAM,a6],-[a7]
    move.l a5,-[a7]
    move.l a4,-[a7]
    CallNear OpenListedFile
    adda.w #18,a7
    move.w d0,[Frame::RESULT,a6]
    BranchOver bra, Answer

    ; A folder's name goes behind the path in the window.
    OpenAFolder:
    tst.b [Frame::FOLDERS,a6]
    beq DoAppendText
    pea [Frame::FOLDERS,a6]
    move.l #FolderSeparator,-[a7]
    CallGem AppendText
    addq.l #8,a7
    DoAppendText:
    pea [Frame::FOLDERS,a6]
    move.l [Frame::FILE,a6],-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem AppendText
    addq.l #8,a7
    pea [Frame::KIND,a6]
    pea [Frame::NAME,a6]
    pea [Frame::FOLDERS,a6]
    move.w [Frame::DRIVE,a6],-[a7]
    move.w d7,-[a7]
    move.l a4,-[a7]
    CallNear GoToFolderInWindow
    adda.w #20,a7
    bra Answer
    OpenADrive:
    move.w d7,[a7]
    CallNear OpenDrive
    bra Answer
    TellOfTrash:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::OPENS_TRASH,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra Answer
    TestIt:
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
;; Out: d0 = 0
.proc ShowInfo
    .enum Frame
        LOCALS = -$A
        DETAILS = -$A
        FILE = -6
        IS_PROGRAM = -2
        OBJECT = 8
    .endenum
    ; D7: the object.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    movea.l [DesktopState],a3
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::FILE,a6]
    move.w d7,-[a7]
    move.w [DesktopData::WINDOW,a3],-[a7]
    CallGem FindItemOfObject
    adda.w #12,a7
    movea.l d0,a5
    tst.w [DesktopData::WINDOW,a3]
    beq UseKind
    move.w [DesktopData::WINDOW,a3],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a4
    UseKind:
    move.l a5,d0
    beq.w Answer
    move.w [InstalledItem::KIND,a5],d0
    BranchOver bra, TestIt
    AboutTrash:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TRASH_INFO,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra.w Answer

    ; The file's window is read anew when something was changed.
    AboutFile:
    movea.l [DesktopWindow::FOLDER,a4],a0
    move.b [8,a0],d0
    ext.w d0
    move.w d0,[a7]
    CallNear CanUseDrive
    tst.w d0
    BranchOver beq, Answer
    move.w [InstalledItem::KIND,a5],[a7]
    move.l [Frame::FILE,a6],-[a7]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem ShowFileInfo
    addq.l #8,a7
    tst.w d0
    beq Skip
    move.l a4,[a7]
    CallGem RefreshSameFolder
    Skip:
    bra Answer
    AboutDisk:
    move.w d7,[a7]
    pea [DesktopData::ITEMS,a3]
    CallNear GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::DETAILS,a6]
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LETTER,a0],[a7]
    andi.w #$FF,[a7]
    CallNear CanUseDrive
    tst.w d0
    beq Answer
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LETTER,a0],[a7]
    andi.w #$FF,[a7]
    CallGem ShowDiskInfo
    bra Answer
    TestIt:
    tst.w d0
    beq AboutFile
    cmp.w #1,d0
    beq AboutFile
    cmp.w #ItemKind::DRIVE,d0
    beq AboutDisk
    cmp.w #ItemKind::TRASH,d0
    beq.w AboutTrash
    Answer:
    clr.w d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Asks whether to format the disk of a drive's icon, and starts the dialog for it.
;; Out: d0 = 0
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
    movem.l d6-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    movea.l [DesktopState],a3
    suba.l a5,a5

    ; Only an icon on the desktop can be a drive's.
    tst.w [DesktopData::WINDOW,a3]
    bne TestKind
    move.w d7,[a7]
    CallGem GetIconName
    move.l d0,[Frame::NAME,a6]
    pea [Frame::IS_PROGRAM,a6]
    move.l [Frame::NAME,a6],-[a7]
    move.w d7,-[a7]
    move.l #1 << 16 | $FFFF,-[a7]
    CallGem FindInstalledItem
    adda.w #14,a7
    movea.l d0,a5
    TestKind:
    move.l a5,d0
    beq Answer
    cmpi.w #ItemKind::DRIVE,[InstalledItem::KIND,a5]
    bne Answer
    move.w d7,[a7]
    pea [DesktopData::ITEMS,a3]
    CallNear GetObjectDetails
    addq.l #4,a7
    movea.l d0,a4
    move.w [IconDetails::LETTER,a4],d0
    and.w #$FF,d0
    move.b d0,[Frame::LETTER,a6]
    clr.b [Frame::LETTER + 1,a6]
    lea [Frame::LETTER,a6],a0
    move.l a0,[Frame::VALUES,a6]
    pea [Frame::VALUES,a6]
    move.l #2 << 16 | DesktopText::ERASES_DISK,-[a7]
    CallGem ShowDesktopAlert
    addq.l #8,a7
    cmp.w #1,d0
    bne Answer
    move.w #FORMAT_A_DISK,[a7]
    pea [Frame::LETTER,a6]
    CallGem RunDiskDialog
    addq.l #4,a7
    Answer:
    clr.w d0
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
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
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopState],a4
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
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
    CallNear ShrinkWindow
    addq.l #6,a7
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem FreeFolderRecord
    move.l a5,[a7]
    CallGem FreeWindow

    ; The window that is on top now is selected.
    CallGem FindTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq SetClickedWindow
    move.w [DesktopWindow::WINDOW,a5],d0
    bra SetClickedWindow2
    SetClickedWindow:
    clr.w d0
    SetClickedWindow2:
    move.w d0,[DesktopData::CLICKED_WINDOW,a4]
    move.w #1,[a7]
    move.w [DesktopData::CLICKED_WINDOW,a4],-[a7]
    CallNear SelectWindow
    addq.l #2,a7
    clr.w d0
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Has a window show the folder above, with a box that shrinks to the window's middle.
;; Out: d0 = 0
.proc GoUpInWindow
    .enum Frame
        LOCALS = -$E
        MIDDLE_Y = -$E
        MIDDLE_X = -$C
        AREA = -$A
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
    move.l a3,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowArea
    addq.l #4,a7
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
    CallNear ShrinkWindow
    addq.l #6,a7
    clr.w [DesktopWindow::COLUMN,a5]
    clr.w [DesktopWindow::ROW,a5]
    move.l [Frame::KIND,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallNear GoToFolderInWindow
    adda.w #16,a7
    clr.w d0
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
    move.w #1,[a7]
    CallGem ShowBusy
    pea [Frame::KIND,a6]
    pea [Frame::NAME,a6]
    pea [Frame::FOLDERS,a6]
    pea [Frame::DRIVE,a6]
    move.l [DesktopWindow::FOLDER,a5],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem TakePathApart
    adda.w #20,a7
    tst.w d7
    beq TestFolders
    clr.b [Frame::FOLDERS,a6]
    TestFolders:
    tst.b [Frame::FOLDERS,a6]
    bne SetPlace
    move.l a5,[a7]
    CallNear CloseFolderWindow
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
    pea [Frame::KIND,a6]
    pea [Frame::NAME,a6]
    pea [Frame::FOLDERS,a6]
    move.w [Frame::DRIVE,a6],-[a7]
    move.l a5,-[a7]
    CallNear GoUpInWindow
    adda.w #18,a7
    move.w d0,d6
    DoShowBusy:
    clr.w [a7]
    CallGem ShowBusy
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Whether a drive exists and has a disk that can be read. A missing drive gets an alert, and a disk that can't be read
;; the system's own.
;; Out: d0 = 1 when it can be used, else 0
.proc CanUseDrive
    .enum Frame
        LOCALS = -$C
        PATH = -$C
        NUMBER = -2
        DRIVE = 8
    .endenum
    ; D6: the answer. D7: the drives.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.w [Frame::DRIVE,a6],d0
    ext.w d0
    cmp.w #'c',d0
    bne DoShowBusy
    moveq #1,d0
    bra.w Return

    ; The BIOS knows which drives there are.
    DoShowBusy:
    move.w #1,[a7]
    CallGem ShowBusy
    move.w #BIOS_DRIVES,[a7]
    CallGem AskBios, AskBios2
    move.l d0,d7
    move.w [Frame::DRIVE,a6],d0
    add.w #-$41,d0
    move.w d0,[Frame::NUMBER,a6]
    move.w [Frame::NUMBER,a6],d0
    asr.l d0,d7
    and.l #1,d7
    moveq #1,d6
    tst.l d7
    bne SetPath
    move.w #GEM_NO_DRIVE,[a7]
    CallGem ShowGemdosError
    clr.w d6
    bra DoShowBusy2

    ; A search in the root tries the disk. An empty one is fine.
    SetPath:
    move.w [Frame::DRIVE,a6],d0
    ext.w d0
    move.b d0,[Frame::PATH,a6]
    move.b #':',[Frame::PATH + 1,a6]
    pea [Frame::PATH + 2,a6]
    move.l #FolderPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    move.l [DesktopState],[a7]
    addi.l #DesktopData::SEARCHES,[a7]
    CallGem CallFsetdta
    move.w #HIDDEN_AND_FOLDERS,[a7]
    pea [Frame::PATH,a6]
    CallGem CallFsfirst
    addq.l #4,a7
    tst.w d0
    bne DoShowBusy2
    cmpi.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    beq DoShowBusy2
    clr.w d6
    DoShowBusy2:
    clr.w [a7]
    CallGem ShowBusy
    move.w d6,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc
