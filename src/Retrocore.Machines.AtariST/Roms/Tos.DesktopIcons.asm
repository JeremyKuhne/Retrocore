; retrocore: style=strict
;; TOS 1.04: THE DESKTOP'S ICONS AND THE MOUSE
;;
;; Which icon the mouse is on, what is selected, and how icons are dragged. The desktop and its windows are one tree of
;; objects, <DesktopData::ITEMS>: the object 1 contains the icons on the desktop, and the objects 2 to 5 those of the
;; windows. Tos.asm describes the system as a whole.

;; Finds the icon or the line of text at a place.
;; Out: d0 = its object, or that of the desktop or the window when there is none there, or -1 outside of it
.proc FindIconAt
    .enum Frame
        TREE = 8
        PARENT = $C
        X = $E
        Y = $10
    .endenum
    ; D4: what was found. D7: the parent.
    link a6,#0
    movem.l d3-d7,-[a7]
    move.w [Frame::PARENT,a6],d7
    move.w [Frame::X,a6],d6
    move.w [Frame::Y,a6],d5
    move.w d5,[a7]
    move.w d6,-[a7]
    move.w #2,-[a7]
    move.w d7,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindObjectAndYield
    adda.w #10,a7
    move.w d0,d4
    cmp.w d7,d4
    beq Return
    cmp.w #-1,d4
    beq Return
    move.l #1 << 16 | 1,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w d7,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear IsOnIcon
    adda.w #12,a7
    move.w d0,d4
    Return:
    move.w d4,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Moves the selected icons to where they were dragged, to the nearest places of the grid, and draws the old and the new
;; places.
.proc MoveDesktopIcons
    .enum Frame
        LOCALS = -4
        OLD_Y = -4
        OLD_X = -2
        TREE = 8
        PARENT = $C
        X = $E
        Y = $10
        PLACES = $12
    .endenum
    ; A5: the tree. D6: the object's number. D7: how many were moved. A4: the <InstalledItem> records.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    movea.l [Frame::TREE,a6],a5
    clr.w d7
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::FIRST,a0],d6
    bra.w TestParent
    RepeatTestState:
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq.w SetItem
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],[Frame::OLD_X,a6]
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],[Frame::OLD_Y,a6]

    ; The place in the grid that is nearest to the dragged icon's place.
    move.l a5,d0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #ScreenObject::Y,[a7]
    move.l a5,d0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    movea.l [Frame::PLACES,a6],a0
    movea.w d7,a1
    adda.w a1,a1
    addq.w #1,a1
    adda.l a1,a1
    move.w [0,a0,a1.l],-[a7]
    move.w [Frame::Y,a6],d0
    add.w d0,[a7]
    movea.l [Frame::PLACES,a6],a0
    movea.w d7,a1
    adda.w a1,a1
    adda.w a1,a1
    move.w [0,a0,a1.w],-[a7]
    move.w [Frame::X,a6],d0
    add.w d0,[a7]
    CallGem PlaceInGrid
    addq.l #8,a7

    ; The record gets the new place too.
    movea.l [DesktopData::FIRST_INSTALLED,a3],a4
    bra DoRedrawPlace2
    RepeatTestItem:
    cmp.w [InstalledItem::ITEM,a4],d6
    bne DoRedrawPlace
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],[InstalledItem::X,a4]
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],[InstalledItem::Y,a4]
    DoRedrawPlace:
    movea.l [a4],a4
    DoRedrawPlace2:
    move.l a4,d0
    bne RepeatTestItem
    move.l [DesktopData::ICON_WIDTH,a3],-[a7]
    move.w [Frame::OLD_Y,a6],-[a7]
    move.w [Frame::OLD_X,a6],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    adda.w #10,a7
    move.l [DesktopData::ICON_WIDTH,a3],-[a7]
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::Y,a5,d0.l],-[a7]
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::X,a5,d0.l],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    adda.w #10,a7
    addq.w #1,d7
    SetItem:
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d6
    TestParent:
    cmp.w [Frame::PARENT,a6],d6
    bgt.w RepeatTestState
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the smallest rectangle that has all points in it.
.proc FindAreaOfPoints
    .enum Frame
        LOCALS = -2
        INDEX = -2
        COUNT = 8
        POINTS = $A
        AREA = $E
    .endenum
    ; D3: the bottom. D4: the right. D5: the top. D6: the left. D7: the point.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a4-a5,-[a7]
    movea.l [Frame::POINTS,a6],a5
    movea.l [Frame::AREA,a6],a4
    move.w #$2710,d5
    move.w d5,d6
    clr.w d4
    clr.w d3
    clr.w d7
    bra.w TestCount
    RepeatSetIndex:
    move.w d7,d0
    asl.w #1,d0
    move.w d0,[Frame::INDEX,a6]
    movea.l a5,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    cmp.w [a0],d6
    ble TestTop
    movea.l a5,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [a0],d6
    TestTop:
    movea.l a5,a0
    movea.w [Frame::INDEX,a6],a1
    addq.w #1,a1
    adda.l a1,a1
    adda.l a1,a0
    cmp.w [a0],d5
    ble TestRight
    movea.l a5,a0
    movea.w [Frame::INDEX,a6],a1
    addq.w #1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [a0],d5
    TestRight:
    movea.l a5,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    cmp.w [a0],d4
    bge TestBottom
    movea.l a5,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [a0],d4
    TestBottom:
    movea.l a5,a0
    movea.w [Frame::INDEX,a6],a1
    addq.w #1,a1
    adda.l a1,a1
    adda.l a1,a0
    cmp.w [a0],d3
    bge StepPoint
    movea.l a5,a0
    movea.w [Frame::INDEX,a6],a1
    addq.w #1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [a0],d3
    StepPoint:
    addq.w #1,d7
    TestCount:
    cmp.w [Frame::COUNT,a6],d7
    blt RepeatSetIndex
    move.w d3,[a7]
    move.w d5,d0
    sub.w d0,[a7]
    addq.w #1,[a7]
    move.w d4,-[a7]
    move.w d6,d0
    sub.w d0,[a7]
    addq.w #1,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.l a4,-[a7]
    CallGem MakeRectangle
    adda.w #10,a7
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws the same outline at each of some places.
.proc DrawOutlines
    .enum Frame
        X = 8
        Y = $A
        POINTS = $C
        OUTLINE = $E
        COUNT = $12
        PLACES = $14
    .endenum
    ; D5: the index. D6: the place. D7: the count.
    link a6,#0
    movem.l d4-d7/a4-a5,-[a7]
    movea.l [Frame::OUTLINE,a6],a5
    move.w [Frame::COUNT,a6],d7
    movea.l [Frame::PLACES,a6],a4
    clr.l [a7]
    move.w #HIDE_POINTER,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    clr.w d6
    bra TestCount
    RepeatSetIndex:
    move.w d6,d5
    asl.w #1,d5
    move.l a5,[a7]
    move.w [Frame::POINTS,a6],-[a7]
    movea.w d5,a0
    addq.w #1,a0
    adda.l a0,a0
    move.w [0,a4,a0.l],-[a7]
    move.w [Frame::Y,a6],d0
    add.w d0,[a7]
    movea.w d5,a0
    adda.l a0,a0
    move.w [0,a4,a0.l],-[a7]
    move.w [Frame::X,a6],d0
    add.w d0,[a7]
    CallGem DrawOutline
    addq.l #6,a7
    addq.w #1,d6
    TestCount:
    cmp.w d7,d6
    blt RepeatSetIndex
    clr.l [a7]
    move.w #SHOW_POINTER,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws the outlines of the dragged icons, waits until the mouse moves or its button goes up, and takes the outlines
;; away again.
;; Out: d0 = 1 while the button is down, and 0 when it went up
.proc HoldOutlines
    .enum Frame
        LOCALS = -$10
        HAPPENED = -$10
        CLICKS = -$E
        KEY = -$C
        MOUSE_X = -$A
        MOUSE_Y = -8
        BUTTONS = -6
        KEYS = -4
        IS_DOWN = -2
        PLACE = 8
        MOUSE_PLACE = $C
        POINTS = $10
        OUTLINE = $12
        COUNT = $16
        PLACES = $18
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PLACE,a6],a5
    movea.l [Frame::OUTLINE,a6],a4
    movea.l [Frame::PLACES,a6],a3
    move.l a3,[a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.l a4,-[a7]
    move.w [Frame::POINTS,a6],-[a7]
    move.l [a5],-[a7]
    CallNear DrawOutlines
    adda.w #12,a7
    pea [Frame::CLICKS,a6]
    pea [Frame::KEY,a6]
    pea [Frame::KEYS,a6]
    pea [Frame::BUTTONS,a6]
    pea [Frame::MOUSE_Y,a6]
    pea [Frame::MOUSE_X,a6]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.w -[a7]
    move.l #2 << 16 | 2,-[a7]
    move.l [Frame::MOUSE_PLACE,a6],-[a7]
    move.w #1,-[a7]
    move.l #1 << 16 | 0,-[a7]
    move.l #6 << 16 | 1,-[a7]
    CallGem WaitForEventsAndYield
    adda.w #60,a7
    move.w d0,[Frame::HAPPENED,a6]
    btst #1,[Frame::HAPPENED + 1,a6]
    beq SetIsDown
    clr.w d0
    bra SetIsDown2
    SetIsDown:
    moveq #1,d0
    SetIsDown2:
    move.w d0,[Frame::IS_DOWN,a6]
    move.l a3,[a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.l a4,-[a7]
    move.w [Frame::POINTS,a6],-[a7]
    move.l [a5],-[a7]
    CallNear DrawOutlines
    adda.w #12,a7
    move.w [Frame::IS_DOWN,a6],d0
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Moves the outlines of icons with the mouse until its button goes up. A folder, a drive, the cartridge or the trash
;; can under the mouse becomes selected, to show that it takes the icons.
.proc DragOutlines
    .enum Frame
        LOCALS = -$3C
        OUTLINE_AREA = -$3C
        DRAGGED = -$34
        IGNORED_FILE = -$2C
        IS_PROGRAM = -$28
        KEYS = -$26
        BUTTONS = -$24
        IS_DOWN = -$22
        TOP = -$20
        LEFT = -$1E
        WINDOW_NOW = -$1C
        SHOWN_OBJECT = -$1A
        SHOWN_PARENT = -$18
        SHOWN_WINDOW = -$16
        PLACE = -$14
        INDEX = -$12
        STATE = -$10
        PARENT = -$E
        WINDOW_RECORD = -$C
        SHOWN_TREE = -8
        TREE = -4
        X = 8
        Y = $A
        AREA = $C
        POINTS = $10
        OUTLINE = $12
        COUNT = $16
        PLACES = $18
        MOVED_X = $1C
        MOVED_Y = $20
        WINDOW = $24
        OBJECT = $28
    .endenum
    ; D7: the points of the outline. D6: the number of the places. A5: the address for the window. A4: the address for
    ; the object. A3: the <InstalledItem>.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::POINTS,a6],d7
    move.w [Frame::COUNT,a6],d6
    movea.l [Frame::WINDOW,a6],a5
    movea.l [Frame::OBJECT,a6],a4

    ; The rectangle around all outlines, and the places as distances from its corner.
    pea [Frame::OUTLINE_AREA,a6]
    move.l [Frame::OUTLINE,a6],-[a7]
    move.w d7,-[a7]
    CallNear FindAreaOfPoints
    adda.w #10,a7
    pea [Frame::DRAGGED,a6]
    move.l [Frame::PLACES,a6],-[a7]
    move.w d6,-[a7]
    CallNear FindAreaOfPoints
    adda.w #10,a7
    move.w [Frame::OUTLINE_AREA + Rectangle::WIDTH,a6],d0
    add.w d0,[Frame::DRAGGED + Rectangle::WIDTH,a6]
    move.w [Frame::OUTLINE_AREA + Rectangle::HEIGHT,a6],d0
    add.w d0,[Frame::DRAGGED + Rectangle::HEIGHT,a6]
    clr.w [Frame::INDEX,a6]
    bra TestIndex
    RepeatSetPlace:
    move.w [Frame::INDEX,a6],d0
    asl.w #1,d0
    move.w d0,[Frame::PLACE,a6]
    move.w [Frame::DRAGGED,a6],d0
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a1
    adda.l [Frame::PLACES,a6],a1
    sub.w d0,[a1]
    move.w [Frame::DRAGGED + Rectangle::Y,a6],d0
    movea.w [Frame::PLACE,a6],a1
    addq.w #1,a1
    adda.l a1,a1
    adda.l [Frame::PLACES,a6],a1
    sub.w d0,[a1]
    addq.w #1,[Frame::INDEX,a6]

    ; How far the corner is from the mouse.
    TestIndex:
    cmp.w [Frame::INDEX,a6],d6
    bgt RepeatSetPlace
    move.w [Frame::X,a6],d0
    sub.w [Frame::DRAGGED,a6],d0
    move.w d0,[Frame::LEFT,a6]
    move.w [Frame::Y,a6],d0
    sub.w [Frame::DRAGGED + Rectangle::Y,a6],d0
    move.w d0,[Frame::TOP,a6]
    clr.w [Frame::SHOWN_WINDOW,a6]
    clr.l [Frame::SHOWN_TREE,a6]
    clr.w [Frame::SHOWN_PARENT,a6]
    clr.w [Frame::SHOWN_OBJECT,a6]
    FollowMouse:
    move.l #ScreenArea,[a7]
    CallGem SetDrawingArea
    move.w #1,[a7]
    move.w #3,-[a7]
    clr.w -[a7]
    CallGem SetColors, SetColors2
    addq.l #4,a7
    pea [Frame::KEYS,a6]
    pea [Frame::BUTTONS,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    CallGem ReadMouseStateAndYield
    adda.w #16,a7
    move.w [Frame::X,a6],d0
    sub.w [Frame::LEFT,a6],d0
    move.w d0,[Frame::DRAGGED,a6]
    move.w [Frame::Y,a6],d0
    sub.w [Frame::TOP,a6],d0
    move.w d0,[Frame::DRAGGED + Rectangle::Y,a6]
    pea [Frame::DRAGGED,a6]
    move.l [Frame::AREA,a6],-[a7]
    CallGem KeepInRectangle, KeepInRectangle2
    addq.l #8,a7
    move.l [Frame::PLACES,a6],[a7]
    move.w d6,-[a7]
    move.l [Frame::OUTLINE,a6],-[a7]
    move.w d7,-[a7]
    move.l [Frame::X,a6],-[a7]
    pea [Frame::DRAGGED,a6]
    CallNear HoldOutlines
    adda.w #16,a7
    move.w d0,[Frame::IS_DOWN,a6]

    ; The window under the mouse, and in it the object. A window that isn't the Desktop's counts as the desktop.
    move.l [Frame::X,a6],-[a7]
    CallGem FindWindowAtAndYield
    addq.l #4,a7
    move.w d0,[Frame::WINDOW_NOW,a6]
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],[Frame::TREE,a6]
    move.w #1,[Frame::PARENT,a6]
    tst.w [Frame::WINDOW_NOW,a6]
    beq DoFindIconAt
    move.w [Frame::WINDOW_NOW,a6],[a7]
    CallGem FindDesktopWindow
    move.l d0,[Frame::WINDOW_RECORD,a6]
    tst.l [Frame::WINDOW_RECORD,a6]
    beq ClearWindowNow
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],[Frame::TREE,a6]
    movea.l [Frame::WINDOW_RECORD,a6],a0
    move.w [DesktopWindow::ROOT,a0],[Frame::PARENT,a6]
    bra DoFindIconAt
    ClearWindowNow:
    clr.w [Frame::WINDOW_NOW,a6]
    DoFindIconAt:
    move.l [Frame::X,a6],-[a7]
    move.w [Frame::PARENT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear FindIconAt
    adda.w #10,a7

    ; Over nothing, what was shown as selected becomes normal again.
    move.w d0,[a4]
    move.w [a4],d0
    cmp.w [Frame::PARENT,a6],d0
    beq TestShownObject
    cmpi.w #-1,[a4]
    bne TestShownObject2
    TestShownObject:
    tst.w [Frame::SHOWN_OBJECT,a6]
    beq Skip
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::SHOWN_OBJECT,a6],-[a7]
    move.w [Frame::SHOWN_PARENT,a6],-[a7]
    move.l [Frame::SHOWN_TREE,a6],-[a7]
    move.w [Frame::SHOWN_WINDOW,a6],-[a7]
    CallNear SetIconState
    adda.w #20,a7
    clr.w [Frame::SHOWN_WINDOW,a6]
    clr.l [Frame::SHOWN_TREE,a6]
    clr.w [Frame::SHOWN_PARENT,a6]
    clr.w [Frame::SHOWN_OBJECT,a6]
    Skip:
    bra.w TestButton

    ; Over another icon, the last one becomes normal, and this one selected if it takes files.
    TestShownObject2:
    move.w [a4],d0
    cmp.w [Frame::SHOWN_OBJECT,a6],d0
    beq.w TestButton
    tst.w [Frame::SHOWN_OBJECT,a6]
    beq SetState
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::SHOWN_OBJECT,a6],-[a7]
    move.w [Frame::SHOWN_PARENT,a6],-[a7]
    move.l [Frame::SHOWN_TREE,a6],-[a7]
    move.w [Frame::SHOWN_WINDOW,a6],-[a7]
    CallNear SetIconState
    adda.w #20,a7
    clr.w [Frame::SHOWN_WINDOW,a6]
    clr.l [Frame::SHOWN_TREE,a6]
    clr.w [Frame::SHOWN_PARENT,a6]
    clr.w [Frame::SHOWN_OBJECT,a6]
    SetState:
    move.w [a4],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    add.l #ScreenObject::STATE,d0
    movea.l d0,a0
    move.w [a0],[Frame::STATE,a6]
    btst #0,[Frame::STATE + 1,a6]
    BranchOver bne, TestButton
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::IGNORED_FILE,a6]
    move.w [a4],-[a7]
    move.w [Frame::WINDOW_NOW,a6],-[a7]
    CallGem FindItemOfObject
    adda.w #12,a7
    movea.l d0,a3
    cmpi.w #ItemKind::FOLDER,[InstalledItem::KIND,a3]
    beq ShowAsTarget
    cmpi.w #ItemKind::DRIVE,[InstalledItem::KIND,a3]
    beq ShowAsTarget
    cmpi.w #ItemKind::CARTRIDGE,[InstalledItem::KIND,a3]
    beq ShowAsTarget
    cmpi.w #ItemKind::TRASH,[InstalledItem::KIND,a3]
    bne TestButton
    ShowAsTarget:
    move.w [Frame::WINDOW_NOW,a6],[Frame::SHOWN_WINDOW,a6]
    move.l [Frame::TREE,a6],[Frame::SHOWN_TREE,a6]
    move.w [Frame::PARENT,a6],[Frame::SHOWN_PARENT,a6]
    move.w [a4],[Frame::SHOWN_OBJECT,a6]
    move.w #1,[a7]
    move.l #1 << 16 | 1,-[a7]
    move.w #1,-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::SHOWN_OBJECT,a6],-[a7]
    move.w [Frame::SHOWN_PARENT,a6],-[a7]
    move.l [Frame::SHOWN_TREE,a6],-[a7]
    move.w [Frame::SHOWN_WINDOW,a6],-[a7]
    CallNear SetIconState
    adda.w #20,a7
    TestButton:
    tst.w [Frame::IS_DOWN,a6]
    bne.w FollowMouse
    tst.w [Frame::SHOWN_OBJECT,a6]
    beq Answer
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::SHOWN_OBJECT,a6],-[a7]
    move.w [Frame::SHOWN_PARENT,a6],-[a7]
    move.l [Frame::SHOWN_TREE,a6],-[a7]
    move.w [Frame::SHOWN_WINDOW,a6],-[a7]
    CallNear SetIconState
    adda.w #20,a7
    Answer:
    movea.l [Frame::MOVED_X,a6],a0
    move.w [Frame::DRAGGED,a6],[a0]
    movea.l [Frame::MOVED_Y,a6],a0
    move.w [Frame::DRAGGED + Rectangle::Y,a6],[a0]
    move.w [Frame::WINDOW_NOW,a6],[a5]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Whether a rectangle touches an icon's picture or its name, or in a window with text the line. For a point its size is
;; 1 by 1.
;; Out: d0 = the object, or the one that contains it when not
.proc IsOnIcon
    .enum Frame
        LOCALS = -$12
        AREA = -$12
        ITEM_AREA = -$A
        SHOWS_TEXT = -2
        TREE = 8
        PARENT = $C
        OBJECT = $E
        X = $10
        Y = $12
        SIZE = $14
    .endenum
    ; D7, D6: the object's place on the screen. A3: <Frame::AREA>. A4: the picture's <IconDetails>. A5: the tree.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    lea [Frame::AREA,a6],a3
    movea.l [Frame::TREE,a6],a5
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],d7
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],d0
    add.w d0,d7
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],d6
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],d0
    add.w d0,d6

    ; The icons on the desktop are always pictures.
    cmpi.w #1,[Frame::PARENT,a6]
    bne SetShowsText
    clr.w d0
    bra SetShowsText2
    SetShowsText:
    movea.l [DesktopState],a0
    move.w [DesktopData::SHOWS_TEXT,a0],d0
    SetShowsText2:
    move.w d0,[Frame::SHOWS_TEXT,a6]
    move.w [Frame::SHOWS_TEXT,a6],d0
    bra.w TestIt
    RepeatDoMakeRectangle:
    move.w [LetterHeight],[a7]
    move.w [LetterWidth],d0
    muls #FILE_LINE_LETTERS,d0
    move.w d0,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    pea [Frame::ITEM_AREA,a6]
    CallGem MakeRectangle
    adda.w #10,a7
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    move.l a3,-[a7]
    CallGem MakeRectangle
    adda.w #12,a7
    move.l a3,[a7]
    pea [Frame::ITEM_AREA,a6]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    bne Skip
    move.w [Frame::PARENT,a6],d0
    bra.w Return
    Skip:
    bra.w Answer
    RepeatDoMakeRectangle2:
    move.l [Frame::SIZE,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w d6,d0
    sub.w d0,[a7]
    move.w [Frame::X,a6],-[a7]
    move.w d7,d0
    sub.w d0,[a7]
    pea [Frame::ITEM_AREA,a6]
    CallGem MakeRectangle
    adda.w #12,a7
    move.l [Frame::SIZE,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w d6,d0
    sub.w d0,[a7]
    move.w [Frame::X,a6],-[a7]
    move.w d7,d0
    sub.w d0,[a7]
    move.l a3,-[a7]
    CallGem MakeRectangle
    adda.w #12,a7
    movea.w [Frame::OBJECT,a6],a0
    adda.l a0,a0
    adda.l [DesktopState],a0
    move.w [DesktopData::ICON_NUMBERS,a0],d0
    muls #IconDetails::SIZE,d0
    movea.l d0,a4
    adda.l [DesktopState],a4
    adda.l #DesktopData::PICTURES,a4
    pea [Frame::ITEM_AREA,a6]
    pea [IconDetails::LABEL_AREA,a4]
    CallGem IntersectRectangles
    addq.l #8,a7
    tst.w d0
    bne Skip2
    move.l a3,[a7]
    pea [IconDetails::AREA,a4]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    bne Skip2
    move.w [Frame::PARENT,a6],d0
    bra Return
    Skip2:
    bra Answer
    TestIt:
    tst.w d0
    beq.w RepeatDoMakeRectangle2
    cmp.w #1,d0
    beq.w RepeatDoMakeRectangle
    Answer:
    move.w [Frame::OBJECT,a6],d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Sets or takes back a bit of an object's state, and draws it.
;; Out: d0 = 1, or 0 when the object is disabled and that counts
.proc SetIconState
    .enum Frame
        LOCALS = -$A
        AREA = -$A
        OLD_STATE = -2
        WINDOW = 8
        TREE = $A
        PARENT = $E
        OBJECT = $10
        CLIP = $12
        BIT = $16
        SETS = $18
        DRAWS = $1A
        SPARES_DISABLED = $1C
    .endenum
    ; A4: the tree. A5: the rectangle to draw in. A3: <Frame::AREA>. D6: the state. D7: the bit.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::CLIP,a6],a5
    move.w [Frame::BIT,a6],d7
    lea [Frame::AREA,a6],a3
    movea.l [Frame::TREE,a6],a4
    movea.l a4,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::STATE,a0],d6
    move.w d6,[Frame::OLD_STATE,a6]
    tst.w [Frame::SPARES_DISABLED,a6]
    beq DoCopyRectangle
    btst #3,d6
    beq DoCopyRectangle
    clr.w d0
    bra.w Return
    DoCopyRectangle:
    move.l a3,[a7]
    move.l a4,d0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    movea.l a4,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],d0
    add.w d0,[a3]
    movea.l a4,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],d0
    add.w d0,[2,a3]
    tst.w [Frame::SETS,a6]
    beq TestOldState
    or.w d7,d6
    bra TestOldState2
    TestOldState:
    move.w d7,d0
    not.w d0
    and.w d0,d6
    TestOldState2:
    cmp.w [Frame::OLD_STATE,a6],d6
    beq Answer
    clr.w [a7]
    move.w d6,-[a7]
    move.l [4,a5],-[a7]
    move.l [a5],-[a7]
    clr.w -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ChangeObjectAndYield
    adda.w #18,a7
    tst.w [Frame::DRAWS,a6]
    beq Answer
    move.l a3,[a7]
    move.l a5,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq Answer
    move.l [4,a3],-[a7]
    move.l [a3],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem RedrawPlace
    adda.w #10,a7
    Answer:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Sets or takes back a bit of the state of all icons in a rectangle but one, and draws the part of the screen that has
;; the changed ones.
.proc SetIconsInArea
    .enum Frame
        LOCALS = -$14
        CHANGED = -$14
        ITEM_AREA = -$C
        Y = -4
        X = -2
        WINDOW = 8
        TREE = $A
        PARENT = $E
        EXCEPT = $10
        AREA = $12
        CLIP = $16
        BIT = $1A
        SETS = $1C
        DRAWS = $1E
    .endenum
    ; A5: the tree. A4: <Frame::ITEM_AREA>. A3: <Frame::CHANGED>. D7: the object. D6: its state.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    lea [Frame::ITEM_AREA,a6],a4
    lea [Frame::CHANGED,a6],a3
    movea.l [Frame::TREE,a6],a5
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],[Frame::X,a6]
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],[Frame::Y,a6]
    clr.w [4,a3]
    clr.w [6,a3]
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::FIRST,a0],d7
    bra.w TestParent
    RepeatTestExcept:
    cmp.w [Frame::EXCEPT,a6],d7
    beq.w SetItem
    move.l a4,[a7]
    move.l a5,d0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::X,a6],d0
    add.w d0,[a4]
    move.w [Frame::Y,a6],d0
    add.w d0,[2,a4]
    move.l a4,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq.w SetItem
    move.l [4,a4],-[a7]
    move.l [a4],-[a7]
    move.w d7,-[a7]
    move.w [Frame::PARENT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear IsOnIcon
    adda.w #16,a7
    cmp.w [Frame::PARENT,a6],d0
    beq.w SetItem
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::STATE,a0],d6
    tst.w [Frame::SETS,a6]
    beq TestState
    or.w [Frame::BIT,a6],d6
    bra TestState2
    TestState:
    move.w [Frame::BIT,a6],d0
    not.w d0
    and.w d0,d6
    TestState2:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::STATE,a0],d6
    beq SetItem
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d6,[ScreenObject::STATE,a0]
    move.l a4,[a7]
    move.l a5,d0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::X,a6],d0
    add.w d0,[a4]
    move.w [Frame::Y,a6],d0
    add.w d0,[2,a4]
    tst.w [4,a3]
    beq DoCopyRectangle
    move.l a3,[a7]
    move.l a4,-[a7]
    CallGem UniteRectangles
    addq.l #4,a7
    bra SetItem
    DoCopyRectangle:
    move.l a3,[a7]
    move.l a4,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    SetItem:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d7
    TestParent:
    cmp.w [Frame::PARENT,a6],d7
    bgt.w RepeatTestExcept
    tst.w [Frame::DRAWS,a6]
    beq Return
    move.l a3,[a7]
    move.l [Frame::CLIP,a6],-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq Return
    move.l [4,a3],-[a7]
    move.l [a3],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem RedrawPlace
    adda.w #10,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Selects what is clicked. With a key Shift it changes only this icon. Without it, it takes the selection from all
;; others, but leaves them as they are when this icon is selected already and the last argument is 0.
;; Out: d0 = nothing of use: what the last call has left
.proc ClickIcon
    .enum Frame
        LOCALS = -4
        STATE = -4
        WITH_SHIFT = -2
        WINDOW = 8
        TREE = $A
        PARENT = $E
        PLACE = $10
        KEYS = $14
        CLIP = $16
        ONLY_THIS = $1A
    .endenum
    ; D4: the item. D5: the parent. D6: the tree. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.l [Frame::TREE,a6],d6
    move.w [Frame::PARENT,a6],d5
    movea.l [Frame::CLIP,a6],a5
    move.w [Frame::KEYS,a6],d0
    and.w #3,d0
    move.w d0,[Frame::WITH_SHIFT,a6]
    move.l [Frame::PLACE,a6],-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallNear FindIconAt
    adda.w #10,a7
    move.w d0,d4

    ; A click on nothing takes all selections back, but not with Shift, unless the last argument is set.
    cmp.w d5,d4
    beq TestWithShift
    cmp.w #-1,d4
    bne SetState
    TestWithShift:
    tst.w [Frame::WITH_SHIFT,a6]
    beq DoSetIconsInArea
    tst.w [Frame::ONLY_THIS,a6]
    beq Skip
    DoSetIconsInArea:
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l a5,-[a7]
    move.l #DesktopArea,-[a7]
    move.w d4,-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    move.w d7,-[a7]
    CallNear SetIconsInArea
    adda.w #24,a7
    Skip:
    bra.w Return

    ; Without Shift, an icon that is selected already stays so with the others, unless the last argument is set.
    SetState:
    movea.l d6,a4
    movea.l a4,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::STATE,a0],[Frame::STATE,a6]
    tst.w [Frame::WITH_SHIFT,a6]
    bne TestState
    tst.w [Frame::ONLY_THIS,a6]
    bne DoSetIconsInArea2
    btst #0,[Frame::STATE + 1,a6]
    bne Skip2
    DoSetIconsInArea2:
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l a5,-[a7]
    move.l #DesktopArea,-[a7]
    move.w d4,-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    move.w d7,-[a7]
    CallNear SetIconsInArea
    adda.w #24,a7
    ori.w #1,[Frame::STATE,a6]
    Skip2:
    bra DoSetIconState
    TestState:
    btst #0,[Frame::STATE + 1,a6]
    beq SetState2
    andi.w #$FFFE,[Frame::STATE,a6]
    bra DoSetIconState
    SetState2:
    ori.w #1,[Frame::STATE,a6]
    DoSetIconState:
    move.w #1,[a7]
    move.w #1,-[a7]
    move.w [Frame::STATE,a6],-[a7]
    andi.w #1,[a7]
    move.w #1,-[a7]
    move.l a5,-[a7]
    move.w d4,-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    move.w d7,-[a7]
    CallNear SetIconState
    adda.w #20,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; What follows when the mouse's button stays down. On an icon it drags the selected ones, and otherwise a rubber box,
;; which selects what it touches. Icons that are dragged on the desktop itself get new places here.
;; Out: d0 = the window that icons were dropped on, 0 for the desktop, or -1 when there is nothing more to do; the word
;;   at the last argument's address = the object there
.proc DragIcons
    .enum Frame
        LOCALS = -$24
        BOX = -$24
        PLACES = -$1C
        POINTS = -$18
        SHOWS_TEXT = -$16
        PLACE_INDEX = -$14
        INDEX = -$12
        MOVED_Y = -$10
        MOVED_X = -$E
        TARGET_WINDOW = -$C
        BUTTONS = -$A
        COUNT = -8
        PARENT_Y = -6
        PARENT_X = -4
        OBJECT = -2
        WINDOW = 8
        TREE = $A
        PARENT = $E
        PLACE = $10
        CLIP = $14
        TARGET = $18
    .endenum
    ; D4: the item. D5: the parent. D6: the tree. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.l [Frame::TREE,a6],d6
    move.w [Frame::PARENT,a6],d5
    lea [Frame::BOX,a6],a4
    movea.l [DesktopState],a3
    move.w #-1,[Frame::TARGET_WINDOW,a6]
    movea.l [Frame::TARGET,a6],a0
    move.w d5,[a0]
    move.l [Frame::PLACE,a6],-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallNear FindIconAt
    adda.w #10,a7
    move.w d0,[Frame::OBJECT,a6]
    cmp.w [Frame::OBJECT,a6],d5
    beq DoMakeRectangle
    cmpi.w #-1,[Frame::OBJECT,a6]
    bne TestState

    ; The rubber box.
    DoMakeRectangle:
    move.l #6 << 16 | 6,[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.l a4,-[a7]
    CallGem MakeRectangle
    addq.l #8,a7
    pea [6,a4]
    pea [4,a4]
    move.l #6 << 16 | 6,-[a7]
    move.l [a4],-[a7]
    CallGem DragRubberBoxAndYield
    adda.w #16,a7
    move.w #1,[a7]
    move.l #1 << 16 | 1,-[a7]
    move.w #1,-[a7]
    move.l [Frame::CLIP,a6],-[a7]
    move.l a4,-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    move.w d7,-[a7]
    CallNear SetIconsInArea
    adda.w #24,a7
    bra.w DoWaitForButtonAndYield

    ; The places of the selected icons, at most <DRAGGED_COUNT>.
    TestState:
    movea.l d6,a5
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq.w DoWaitForButtonAndYield
    lea [DesktopData::DRAGGED,a3],a0
    move.l a0,[Frame::PLACES,a6]
    movea.l d6,a5
    movea.l a5,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],[Frame::PARENT_X,a6]
    movea.l a5,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],[Frame::PARENT_Y,a6]
    clr.w [Frame::INDEX,a6]
    movea.l a5,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::FIRST,a0],d4
    bra TestParent
    RepeatTestState:
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq TestIndex
    move.w [Frame::INDEX,a6],d0
    asl.w #1,d0
    move.w d0,[Frame::PLACE_INDEX,a6]
    move.w d4,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::X,a5,d0.l],d0
    add.w [Frame::PARENT_X,a6],d0
    movea.w [Frame::PLACE_INDEX,a6],a1
    adda.l a1,a1
    adda.l [Frame::PLACES,a6],a1
    move.w d0,[a1]
    move.w d4,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::Y,a5,d0.l],d0
    add.w [Frame::PARENT_Y,a6],d0
    movea.w [Frame::PLACE_INDEX,a6],a1
    addq.w #1,a1
    adda.l a1,a1
    adda.l [Frame::PLACES,a6],a1
    move.w d0,[a1]
    addq.w #1,[Frame::INDEX,a6]
    TestIndex:
    cmpi.w #DRAGGED_COUNT,[Frame::INDEX,a6]
    bge SetCount
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d4
    TestParent:
    cmp.w d5,d4
    bgt RepeatTestState
    SetCount:
    move.w [Frame::INDEX,a6],[Frame::COUNT,a6]
    tst.w [Frame::COUNT,a6]
    beq.w DoWaitForButtonAndYield

    ; On the desktop the outline is an icon's, and in a window it depends on the view.
    cmp.w #1,d5
    bne SetShowsText
    clr.w d0
    bra SetShowsText2
    SetShowsText:
    move.w [DesktopData::SHOWS_TEXT,a3],d0

    ; From here on, `PLACES` is the address of the outline's points.
    SetShowsText2:
    move.w d0,[Frame::SHOWS_TEXT,a6]
    tst.w [Frame::SHOWS_TEXT,a6]
    bne SetPoints
    move.w [DesktopData::ICON_OUTLINE_POINTS,a3],[Frame::POINTS,a6]
    lea [DesktopData::ICON_OUTLINE,a3],a0
    move.l a0,[Frame::PLACES,a6]
    bra DoDragOutlines
    SetPoints:
    move.w [DesktopData::TEXT_OUTLINE_POINTS,a3],[Frame::POINTS,a6]
    lea [DesktopData::TEXT_OUTLINE,a3],a0
    move.l a0,[Frame::PLACES,a6]
    DoDragOutlines:
    move.l [Frame::TARGET,a6],[a7]
    pea [Frame::TARGET_WINDOW,a6]
    pea [Frame::MOVED_Y,a6]
    pea [Frame::MOVED_X,a6]
    pea [DesktopData::DRAGGED,a3]
    move.w [Frame::COUNT,a6],-[a7]
    move.l [Frame::PLACES,a6],-[a7]
    move.w [Frame::POINTS,a6],-[a7]
    move.l #DesktopArea,-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallNear DragOutlines
    adda.w #32,a7

    ; A window's icon that is dropped on itself needs nothing more. The desktop's that are dropped on nothing there are
    ; moved.
    tst.w [Frame::TARGET_WINDOW,a6]
    beq TestWindow
    cmp.w [Frame::TARGET_WINDOW,a6],d7
    bne Skip
    movea.l [Frame::TARGET,a6],a0
    move.w [a0],d0
    cmp.w [Frame::OBJECT,a6],d0
    bne Skip
    move.w #-1,[Frame::TARGET_WINDOW,a6]
    Skip:
    bra DoWaitForButtonAndYield
    TestWindow:
    tst.w d7
    bne DoWaitForButtonAndYield
    movea.l [Frame::TARGET,a6],a0
    cmp.w [a0],d5
    bne DoWaitForButtonAndYield
    pea [DesktopData::DRAGGED,a3]
    move.w [Frame::MOVED_Y,a6],-[a7]
    move.w [Frame::MOVED_X,a6],-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallNear MoveDesktopIcons
    adda.w #14,a7
    move.w #-1,[Frame::TARGET_WINDOW,a6]
    DoWaitForButtonAndYield:
    move.l #HeldKeys,[a7]
    pea [Frame::BUTTONS,a6]
    pea [Frame::PLACE + 2,a6]
    pea [Frame::PLACE,a6]
    move.l #1 << 16 | 0,-[a7]
    move.w #1,-[a7]
    CallGem WaitForButtonAndYield
    adda.w #18,a7
    move.w [Frame::TARGET_WINDOW,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
