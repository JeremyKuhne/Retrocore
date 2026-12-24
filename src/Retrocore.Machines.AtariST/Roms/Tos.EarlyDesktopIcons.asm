; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE DESKTOP'S ICONS
;;
;; Finding, selecting and dragging icons and lines of text. Tos.DesktopIcons.asm has the later versions'. Tos.asm
;; describes the system as a whole.

;; Finds the icon or the line of text at a place.
;; Out: d0 = its object, or that of the desktop or the window when there is none there, or -1 outside of it
.proc FindIconAt
    .enum Frame
        TREE = 8
        PARENT = $C
        X = $E
        Y = $10
    .endenum
    ; D7: the tree. D6: the parent. D5, D4: the place. D3: what was found.
    link a6,#0
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::PARENT,a6],d6
    move.w [Frame::X,a6],d5
    move.w [Frame::Y,a6],d4
    move.w d4,[a7]
    move.w d5,-[a7]
    move.w #2,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem FindObjectAndYield
    adda.l #10,a7
    move.w d0,d3
    cmp.w d6,d3
    beq UseY
    cmp.w #-1,d3
    beq UseY
    move.w #1,[a7]
    move.w #1,-[a7]
    move.w d4,-[a7]
    move.w d5,-[a7]
    move.w d3,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem IsOnIcon
    adda.l #14,a7
    move.w d0,d3
    UseY:
    move.w d3,d0
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.if TOS_VERSION < $102

;; Waits until the mouse's button goes up or the mouse comes into a rectangle or leaves it.
;; In: a7 = the stack, with the return address, a word, 1 to wait for the mouse to leave the rectangle or 0 for it to
;;   come in, the rectangle's four words, and the addresses for the mouse's place, x and y, its buttons, and the keys of
;;   `Kbshift`
;; Out: d0 = 0 when the button went up, and otherwise 1
;; Uses: d1-d2, a0-a2
.proc IsButtonHeld
    .enum Frame
        CLICKS = -$10
        KEY = -$E
        HAPPENED = -4
        EVENTS = -2
        LEAVES = 8
        X = $A
        Y = $C
        WIDTH = $E
        HEIGHT = $10
        MOUSE_X = $12
        MOUSE_Y = $16
        BUTTONS = $1A
        KEYS = $1E
    .endenum
    link a6,#-$14
    move.w #GemEvent::BUTTON | GemEvent::PLACE_1,[Frame::EVENTS,a6]
    move.l a6,[a7]
    addi.l #Frame::CLICKS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEY,[a7]
    move.l [Frame::KEYS,a6],-[a7]
    move.l [Frame::BUTTONS,a6],-[a7]
    move.l [Frame::MOUSE_Y,a6],-[a7]
    move.l [Frame::MOUSE_X,a6],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.l -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w [Frame::HEIGHT,a6],-[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [Frame::LEAVES,a6],-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    move.w [Frame::EVENTS,a6],-[a7]
    CallGem WaitForEventsAndYield
    adda.l #56,a7
    move.w d0,[Frame::HAPPENED,a6]
    btst #1,[Frame::HAPPENED + 1,a6]
    beq IsHeld
    clr.w d0
    bra Return
    IsHeld:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

.else

;; Waits until the mouse's button goes up or the mouse comes into a rectangle or leaves it.
;; In: a7 = the stack, with the return address, a word, 1 to wait for the mouse to leave the rectangle or 0 for it to
;;   come in, the rectangle's four words, and the addresses for the mouse's place, x and y, its buttons, and the keys of
;;   `Kbshift`
;; Out: d0 = 0 when the button went up, and otherwise 1
;; Uses: d1-d2, a0-a2
.proc IsButtonHeld
    .enum Frame
        CLICKS = -$10
        KEY = -$E
        HAPPENED = -4
        EVENTS = -2
        LEAVES = 8
        X = $A
        Y = $C
        WIDTH = $E
        HEIGHT = $10
        MOUSE_X = $12
        MOUSE_Y = $16
        BUTTONS = $1A
        KEYS = $1E
    .endenum
    link a6,#-$14
    move.w #GemEvent::BUTTON | GemEvent::PLACE_1,[Frame::EVENTS,a6]
    move.l a6,[a7]
    addi.l #Frame::CLICKS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEY,[a7]
    move.l [Frame::KEYS,a6],-[a7]
    move.l [Frame::BUTTONS,a6],-[a7]
    move.l [Frame::MOUSE_Y,a6],-[a7]
    move.l [Frame::MOUSE_X,a6],-[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.w -[a7]
    move.l [Frame::WIDTH,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    move.w [Frame::LEAVES,a6],-[a7]
    clr.w -[a7]
    move.l #1 << 16 | 1,-[a7]
    move.w [Frame::EVENTS,a6],-[a7]
    CallGem WaitForEventsAndYield
    adda.l #56,a7
    move.w d0,[Frame::HAPPENED,a6]
    btst #1,[Frame::HAPPENED + 1,a6]
    beq IsHeld
    clr.w d0
    bra Return
    IsHeld:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

.endif

;; Collects the places of the selected objects of a window or the desktop, at most <DRAGGED_COUNT>.
;; In: a7 = the stack, with the return address, the tree, the parent of the objects, a word, the address for their
;;   number, and that for their places, two words each
;; Uses: d0-d2, a0-a2
.proc CollectIconPlaces
    .enum Frame
        Y = -4
        X = -2
        TREE = 8
        PARENT = $C
        COUNT = $E
        PLACES = $12
    .endenum
    link a6,#-4
    movem.l d3-d7/a4-a5,-[a7]
    move.w [Frame::PARENT,a6],d7
    movea.l [Frame::PLACES,a6],a5
    movea.l [Frame::TREE,a6],a4
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],[Frame::X,a6]
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],[Frame::Y,a6]
    ; D7: the parent. D6: the count. D4: the object. D5: the place's index. A4: the tree. A5: the places.
    clr.w d6
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::FIRST,a0],d4
    bra TestObject
    NextObject:
    movea.l a4,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0]
    beq StepObject
    move.w d6,d5
    asl.w #1,d5
    move.w d4,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::X,a4,d0.l],d0
    add.w [Frame::X,a6],d0
    movea.l a5,a1
    movea.w d5,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    move.w d4,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::Y,a4,d0.l],d0
    add.w [Frame::Y,a6],d0
    movea.l a5,a1
    movea.w d5,a2
    addq.w #1,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    addq.w #1,d6
    StepObject:
    cmp.w #DRAGGED_COUNT,d6
    bge Answer
    movea.l a4,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [a0],d4
    TestObject:
    cmp.w d7,d4
    bgt NextObject
    Answer:
    movea.l [Frame::COUNT,a6],a0
    move.w d6,[a0]
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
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
    beq.w StepObject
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
    bra TestRecord
    RepeatTestItem:
    cmp.w [InstalledItem::ITEM,a4],d6
    bne StepRecord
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
    StepRecord:
    movea.l [a4],a4
    TestRecord:
    move.l a4,d0
    bne RepeatTestItem
    move.w [DesktopData::ICON_HEIGHT,a3],[a7]
    move.w [DesktopData::ICON_WIDTH,a3],-[a7]
    move.w [Frame::OLD_Y,a6],-[a7]
    move.w [Frame::OLD_X,a6],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    move.w [DesktopData::ICON_HEIGHT,a3],[a7]
    move.w [DesktopData::ICON_WIDTH,a3],-[a7]
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::Y,a5,d0.l],-[a7]
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::X,a5,d0.l],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    addq.w #1,d7
    StepObject:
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
    move.w #10000,d5
    move.w d5,d6
    clr.w d3
    move.w d3,d4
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
    adda.l #10,a7
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Makes places on the screen distances from a point.
;; In: a7 = the stack, with the return address, the number of the places, the point's x and y, three words, and the
;;   address of the places, two words each
;; Uses: d0-d2, a0-a2
.proc MakePlacesRelative
    .enum Frame
        COUNT = 8
        X = $A
        Y = $C
        PLACES = $E
    .endenum
    link a6,#0
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::COUNT,a6],d7
    move.w [Frame::X,a6],d6
    move.w [Frame::Y,a6],d5
    movea.l [Frame::PLACES,a6],a5
    ; D4: the place. D3: its index.
    clr.w d4
    bra TestPlace
    NextPlace:
    move.w d4,d3
    asl.w #1,d3
    move.w d6,d0
    movea.l a5,a1
    movea.w d3,a2
    adda.l a2,a2
    adda.l a2,a1
    sub.w d0,[a1]
    move.w d5,d0
    movea.l a5,a1
    movea.w d3,a2
    addq.w #1,a2
    adda.l a2,a2
    adda.l a2,a1
    sub.w d0,[a1]
    addq.w #1,d4
    TestPlace:
    cmp.w d7,d4
    blt NextPlace
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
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
    ; D7, D6: the distance to add, x and y. D5: the count. D4: the index. D3: that of the place's x.
    link a6,#0
    movem.l d2-d7/a4-a5,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    movea.l [Frame::OUTLINE,a6],a5
    move.w [Frame::COUNT,a6],d5
    movea.l [Frame::PLACES,a6],a4
    clr.l [a7]
    move.w #HIDE_POINTER,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    clr.w d4
    bra TestCount
    RepeatSetIndex:
    move.w d4,d3
    asl.w #1,d3
    move.l a5,[a7]
    move.w [Frame::POINTS,a6],-[a7]
    move.w d6,-[a7]
    movea.w d3,a0
    addq.w #1,a0
    adda.l a0,a0
    move.w [0,a4,a0.l],d0
    add.w d0,[a7]
    move.w d7,-[a7]
    movea.w d3,a0
    adda.l a0,a0
    move.w [0,a4,a0.l],d0
    add.w d0,[a7]
    CallGem DrawOutline
    addq.l #6,a7
    addq.w #1,d4
    TestCount:
    cmp.w d5,d4
    blt RepeatSetIndex
    clr.l [a7]
    move.w #SHOW_POINTER,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws the outlines of the dragged icons, waits until the mouse moves or its button goes up, and takes the outlines
;; away again.
;; Out: d0 = 1 while the button is down, and 0 when it went up
.proc HoldOutlines
    .enum Frame
        LOCALS = -$A
        IS_DOWN = -2
        PLACE = 8
        MOUSE_PLACE = $C
        POINTS = $10
        OUTLINE = $12
        COUNT = $16
        PLACES = $18
    .endenum
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [Frame::PLACE,a6],a5
    move.w [Frame::MOUSE_PLACE,a6],d7
    move.w [Frame::MOUSE_PLACE + 2,a6],d6
    move.w [Frame::POINTS,a6],d5
    movea.l [Frame::OUTLINE,a6],a4
    move.w [Frame::COUNT,a6],d4
    movea.l [Frame::PLACES,a6],a3
    move.l a3,[a7]
    move.w d4,-[a7]
    move.l a4,-[a7]
    move.w d5,-[a7]
    .if TOS_VERSION < $102
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    .else
    move.l [a5],-[a7]
    .endif
    CallGem DrawOutlines
    adda.l #12,a7
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    addi.l #-10,[a7]
    .if TOS_VERSION < $102
    move.w #2,-[a7]
    move.w #2,-[a7]
    .else
    move.l #2 << 16 | 2,-[a7]
    .endif
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w #1,-[a7]
    CallGem IsButtonHeld
    adda.l #22,a7
    move.w d0,[Frame::IS_DOWN,a6]
    move.l a3,[a7]
    move.w d4,-[a7]
    move.l a4,-[a7]
    move.w d5,-[a7]
    .if TOS_VERSION < $102
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    .else
    move.l [a5],-[a7]
    .endif
    CallGem DrawOutlines
    adda.l #12,a7
    move.w [Frame::IS_DOWN,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Moves the outlines of icons with the mouse until its button goes up. A folder, a drive, the cartridge or the trash
;; can under the mouse becomes selected, to show that it takes the icons.
.proc DragOutlines
    .enum Frame
        LOCALS = -$38
        OUTLINE_AREA = -$38
        DRAGGED = -$30
        FILE = -$28
        IS_PROGRAM = -$24
        KEYS = -$22
        BUTTONS = -$20
        IS_DOWN = -$1E
        TOP = -$1C
        LEFT = -$1A
        WINDOW_NOW = -$18
        SHOWN_OBJECT = -$16
        SHOWN_PARENT = -$14
        SHOWN_WINDOW = -$12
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
    move.l a6,[a7]
    addi.l #Frame::OUTLINE_AREA,[a7]
    move.l [Frame::OUTLINE,a6],-[a7]
    move.w d7,-[a7]

    ; The rectangle around all outlines, and the places as distances from its corner.
    CallGem FindAreaOfPoints
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::DRAGGED,[a7]
    move.l [Frame::PLACES,a6],-[a7]
    move.w d6,-[a7]
    CallGem FindAreaOfPoints
    addq.l #6,a7
    move.w [Frame::OUTLINE_AREA + 4,a6],d0
    add.w d0,[Frame::DRAGGED + 4,a6]
    move.w [Frame::OUTLINE_AREA + 6,a6],d0
    add.w d0,[Frame::DRAGGED + 6,a6]
    move.l [Frame::PLACES,a6],[a7]
    .if TOS_VERSION < $102
    move.w [Frame::DRAGGED + 2,a6],-[a7]
    move.w [Frame::DRAGGED,a6],-[a7]
    .else
    move.l [Frame::DRAGGED,a6],-[a7]
    .endif
    move.w d6,-[a7]
    CallGem MakePlacesRelative
    addq.l #6,a7

    ; How far the corner is from the mouse.
    move.w [Frame::X,a6],d0
    sub.w [Frame::DRAGGED,a6],d0
    move.w d0,[Frame::LEFT,a6]
    move.w [Frame::Y,a6],d0
    sub.w [Frame::DRAGGED + 2,a6],d0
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
    move.l a6,[a7]
    addi.l #Frame::KEYS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::Y,[a7]
    move.l a6,-[a7]
    addq.l #Frame::X,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    move.w [Frame::X,a6],d0
    sub.w [Frame::LEFT,a6],d0
    move.w d0,[Frame::DRAGGED,a6]
    move.w [Frame::Y,a6],d0
    sub.w [Frame::TOP,a6],d0
    move.w d0,[Frame::DRAGGED + 2,a6]
    move.l a6,[a7]
    addi.l #Frame::DRAGGED,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem KeepInRectangle, KeepInRectangle2
    addq.l #4,a7
    move.l [Frame::PLACES,a6],[a7]
    move.w d6,-[a7]
    move.l [Frame::OUTLINE,a6],-[a7]
    move.w d7,-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    move.l a6,-[a7]
    addi.l #Frame::DRAGGED,[a7]
    CallGem HoldOutlines
    adda.l #16,a7
    move.w d0,[Frame::IS_DOWN,a6]
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    ; The window under the mouse, and in it the object. A window that isn't the Desktop's counts as the desktop.
    CallGem FindWindowAtAndYield
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    move.w d0,[Frame::WINDOW_NOW,a6]
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],[Frame::TREE,a6]
    move.w #1,[Frame::PARENT,a6]
    tst.w [Frame::WINDOW_NOW,a6]
    beq FindIcon
    move.w [Frame::WINDOW_NOW,a6],[a7]
    CallGem FindDesktopWindow
    move.l d0,[Frame::WINDOW_RECORD,a6]
    tst.l [Frame::WINDOW_RECORD,a6]
    beq IsNotDesktops
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],[Frame::TREE,a6]
    movea.l [Frame::WINDOW_RECORD,a6],a0
    move.w [DesktopWindow::ROOT,a0],[Frame::PARENT,a6]
    bra FindIcon
    IsNotDesktops:
    clr.w [Frame::WINDOW_NOW,a6]
    FindIcon:
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [Frame::PARENT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindIconAt
    addq.l #8,a7

    ; Over nothing, what was shown as selected becomes normal again.
    move.w d0,[a4]
    move.w [a4],d0
    cmp.w [Frame::PARENT,a6],d0
    beq IsOverNothing
    cmpi.w #-1,[a4]
    bne IsOverIcon
    IsOverNothing:
    tst.w [Frame::SHOWN_OBJECT,a6]
    beq IsNormal
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::SHOWN_OBJECT,a6],-[a7]
    move.w [Frame::SHOWN_PARENT,a6],-[a7]
    move.l [Frame::SHOWN_TREE,a6],-[a7]
    move.w [Frame::SHOWN_WINDOW,a6],-[a7]
    CallGem SetIconState
    adda.l #20,a7
    clr.w [Frame::SHOWN_WINDOW,a6]
    clr.l [Frame::SHOWN_TREE,a6]
    clr.w [Frame::SHOWN_PARENT,a6]
    clr.w [Frame::SHOWN_OBJECT,a6]
    IsNormal:
    bra.w TestButton

    ; Over another icon, the last one becomes normal, and this one selected if it takes files.
    IsOverIcon:
    move.w [a4],d0
    cmp.w [Frame::SHOWN_OBJECT,a6],d0
    beq.w TestButton
    tst.w [Frame::SHOWN_OBJECT,a6]
    beq TestIcon
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::SHOWN_OBJECT,a6],-[a7]
    move.w [Frame::SHOWN_PARENT,a6],-[a7]
    move.l [Frame::SHOWN_TREE,a6],-[a7]
    move.w [Frame::SHOWN_WINDOW,a6],-[a7]
    CallGem SetIconState
    adda.l #20,a7
    clr.w [Frame::SHOWN_WINDOW,a6]
    clr.l [Frame::SHOWN_TREE,a6]
    clr.w [Frame::SHOWN_PARENT,a6]
    clr.w [Frame::SHOWN_OBJECT,a6]
    TestIcon:
    move.w [a4],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    add.l #ScreenObject::STATE,d0
    movea.l d0,a0
    move.w [a0],[Frame::STATE,a6]
    btst #0,[Frame::STATE + 1,a6]
    bne.w TestButton
    move.l a6,[a7]
    addi.l #Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FILE,[a7]
    move.w [a4],-[a7]
    move.w [Frame::WINDOW_NOW,a6],-[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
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
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | 1,-[a7]
    .endif
    move.w #1,-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [Frame::SHOWN_OBJECT,a6],-[a7]
    move.w [Frame::SHOWN_PARENT,a6],-[a7]
    move.l [Frame::SHOWN_TREE,a6],-[a7]
    move.w [Frame::SHOWN_WINDOW,a6],-[a7]
    CallGem SetIconState
    adda.l #20,a7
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
    CallGem SetIconState
    adda.l #20,a7
    Answer:
    movea.l [Frame::MOVED_X,a6],a0
    move.w [Frame::DRAGGED,a6],[a0]
    movea.l [Frame::MOVED_Y,a6],a0
    move.w [Frame::DRAGGED + 2,a6],[a0]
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
    bne IsInWindow
    clr.w d0
    bra HasView
    IsInWindow:
    movea.l [DesktopState],a0
    move.w [DesktopData::SHOWS_TEXT,a0],d0
    HasView:
    move.w d0,[Frame::SHOWS_TEXT,a6]
    move.w [Frame::SHOWS_TEXT,a6],d0
    bra.w ChooseView
    TestLine:
    move.w [LetterHeight],[a7]
    move.w [LetterWidth],d0
    muls #FILE_LINE_LETTERS,d0
    move.w d0,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::ITEM_AREA,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    .if TOS_VERSION < $102
    move.w [Frame::SIZE + 2,a6],[a7]
    move.w [Frame::SIZE,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    .endif
    move.l a3,-[a7]
    CallGem MakeRectangle
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.l a3,[a7]
    move.l a6,-[a7]
    addi.l #Frame::ITEM_AREA,[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    bne TouchesLine
    move.w [Frame::PARENT,a6],d0
    bra.w Return
    TouchesLine:
    bra.w Answer
    TestPicture:
    .if TOS_VERSION < $102
    move.w [Frame::SIZE + 2,a6],[a7]
    move.w [Frame::SIZE,a6],-[a7]
    .else
    move.l [Frame::SIZE,a6],-[a7]
    .endif
    move.w [Frame::Y,a6],-[a7]
    move.w d6,d0
    sub.w d0,[a7]
    move.w [Frame::X,a6],-[a7]
    move.w d7,d0
    sub.w d0,[a7]
    move.l a6,-[a7]
    addi.l #Frame::ITEM_AREA,[a7]
    CallGem MakeRectangle
    .if TOS_VERSION < $102
    adda.l #10,a7
    move.w [Frame::SIZE + 2,a6],[a7]
    move.w [Frame::SIZE,a6],-[a7]
    .else
    adda.l #12,a7
    move.l [Frame::SIZE,a6],-[a7]
    .endif
    move.w [Frame::Y,a6],-[a7]
    move.w d6,d0
    sub.w d0,[a7]
    move.w [Frame::X,a6],-[a7]
    move.w d7,d0
    sub.w d0,[a7]
    move.l a3,-[a7]
    CallGem MakeRectangle
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    movea.w [Frame::OBJECT,a6],a0
    adda.l a0,a0
    adda.l [DesktopState],a0
    move.w [DesktopData::ICON_NUMBERS,a0],d0
    muls #IconDetails::SIZE,d0
    movea.l d0,a4
    adda.l [DesktopState],a4
    adda.l #DesktopData::PICTURES,a4
    move.l a6,[a7]
    addi.l #Frame::ITEM_AREA,[a7]
    move.l a4,-[a7]
    addi.l #IconDetails::LABEL_AREA,[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    bne TouchesIcon
    move.l a3,[a7]
    move.l a4,-[a7]
    addi.l #IconDetails::AREA,[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    bne TouchesIcon
    move.w [Frame::PARENT,a6],d0
    bra Return
    TouchesIcon:
    .if TOS_VERSION < $102
    bra Answer
    .endif
    bra Answer
    ChooseView:
    tst.w d0
    beq.w TestPicture
    cmp.w #1,d0
    beq.w TestLine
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
    beq ClearBit
    or.w d7,d6
    bra HasState
    ClearBit:
    move.w d7,d0
    not.w d0
    and.w d0,d6
    HasState:
    cmp.w [Frame::OLD_STATE,a6],d6
    beq Answer
    clr.w [a7]
    move.w d6,-[a7]
    .if TOS_VERSION < $102
    move.w [6,a5],-[a7]
    move.w [4,a5],-[a7]
    move.w [2,a5],-[a7]
    move.w [a5],-[a7]
    .else
    move.l [4,a5],-[a7]
    move.l [a5],-[a7]
    .endif
    clr.w -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem ChangeObjectAndYield
    adda.l #18,a7
    tst.w [Frame::DRAWS,a6]
    beq Answer
    move.l a3,[a7]
    move.l a5,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq Answer
    move.w [6,a3],[a7]
    .if TOS_VERSION < $102
    move.w [4,a3],-[a7]
    move.w [2,a3],-[a7]
    .else
    move.l [2,a3],-[a7]
    .endif
    move.w [a3],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem RedrawPlace
    addq.l #8,a7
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
    clr.w d0
    move.w d0,[6,a3]
    move.w d0,[4,a3]
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::FIRST,a0],d7
    bra.w TestParent
    RepeatTestExcept:
    cmp.w [Frame::EXCEPT,a6],d7
    beq.w StepObject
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
    beq.w StepObject
    .if TOS_VERSION < $102
    move.w [6,a4],[a7]
    move.w [4,a4],-[a7]
    move.w [2,a4],-[a7]
    move.w [a4],-[a7]
    .else
    move.l [4,a4],-[a7]
    move.l [a4],-[a7]
    .endif
    move.w d7,-[a7]
    move.w [Frame::PARENT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem IsOnIcon
    .if TOS_VERSION < $102
    adda.l #14,a7
    .else
    adda.l #16,a7
    .endif
    cmp.w [Frame::PARENT,a6],d0
    beq.w StepObject
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::STATE,a0],d6
    tst.w [Frame::SETS,a6]
    beq ClearBit
    or.w [Frame::BIT,a6],d6
    bra HasState
    ClearBit:
    move.w [Frame::BIT,a6],d0
    not.w d0
    and.w d0,d6
    HasState:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::STATE,a0],d6
    beq StepObject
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
    bra StepObject
    DoCopyRectangle:
    move.l a3,[a7]
    move.l a4,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    StepObject:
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
    move.w [6,a3],[a7]
    .if TOS_VERSION < $102
    move.w [4,a3],-[a7]
    move.w [2,a3],-[a7]
    .else
    move.l [2,a3],-[a7]
    .endif
    move.w [a3],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Selects what is clicked. With a key Shift it changes only this icon. Without it, it takes the selection from all
;; others, but leaves them as they are when this icon is selected already and the last argument is 0. A click on nothing
;; takes the selection from all, with Shift too.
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
    btst #1,[Frame::KEYS + 1,a6]
    bne SetWithShift
    btst #0,[Frame::KEYS + 1,a6]
    bne SetWithShift
    clr.w d0
    bra HasShift
    SetWithShift:
    moveq #1,d0
    HasShift:
    move.w d0,[Frame::WITH_SHIFT,a6]
    move.w [Frame::PLACE + 2,a6],[a7]
    move.w [Frame::PLACE,a6],-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallGem FindIconAt
    addq.l #8,a7
    move.w d0,d4

    ; A click on nothing takes all selections back, with Shift too.
    cmp.w d5,d4
    beq IsOnNothing
    cmp.w #-1,d4
    bne SetState
    IsOnNothing:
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
    CallGem SetIconsInArea
    adda.l #24,a7
    bra.w Return

    ; Without Shift, an icon that is selected already stays so with the others, unless the last argument is set.
    SetState:
    movea.l d6,a4
    movea.l a4,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [$A,a0],[Frame::STATE,a6]
    tst.w [Frame::WITH_SHIFT,a6]
    bne FlipState
    tst.w [Frame::ONLY_THIS,a6]
    bne SelectOnlyThis
    btst #0,[Frame::STATE + 1,a6]
    bne HasNewState
    SelectOnlyThis:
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
    CallGem SetIconsInArea
    adda.l #24,a7
    ori.w #1,[Frame::STATE,a6]
    HasNewState:
    bra DoSetIconState
    FlipState:
    btst #0,[Frame::STATE + 1,a6]
    beq SelectToo
    andi.w #~ObjectState::SELECTED & $FFFF,[Frame::STATE,a6]
    bra DoSetIconState
    SelectToo:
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
    CallGem SetIconState
    adda.l #20,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; What follows when the mouse's button stays down. On an icon it drags the selected ones, and otherwise a rubber box,
;; which selects what it touches. Icons that are dragged on the desktop itself get new places here.
;; In: a7 = the stack, with the return address, the window, a word, the tree, the parent of the icons, a word, the
;;   mouse's place, x and y, the keys, a word, the address of the rectangle to draw in, and the address for the object
;; Out: d0 = the window that icons were dropped on, 0 for the desktop, or -1 when there is nothing more to do; the word
;;   at the last argument's address = the object there
;; Uses: d1-d2, a0-a2
.proc DragIcons
    .enum Frame
        LOCALS = -$1C
        BOX = -$1C
        OUTLINE = -$14
        POINTS = -$10
        SHOWS_TEXT = -$E
        MOVED_Y = -$C
        MOVED_X = -$A
        TARGET_WINDOW = -8
        BUTTONS = -6
        COUNT = -4
        OBJECT = -2
        WINDOW = 8
        TREE = $A
        PARENT = $E
        PLACE = $10
        KEYS = $14
        CLIP = $16
        TARGET = $1A
    .endenum
    ; D5: the parent. D6: the tree. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.l [Frame::TREE,a6],d6
    move.w [Frame::PARENT,a6],d5
    lea [Frame::BOX,a6],a3
    movea.l [DesktopState],a4
    move.w #-1,[Frame::TARGET_WINDOW,a6]
    movea.l [Frame::TARGET,a6],a0
    move.w d5,[a0]
    move.w [Frame::PLACE + 2,a6],[a7]
    move.w [Frame::PLACE,a6],-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallGem FindIconAt
    addq.l #8,a7
    move.w d0,[Frame::OBJECT,a6]
    cmp.w [Frame::OBJECT,a6],d5
    beq DragBox
    cmpi.w #-1,[Frame::OBJECT,a6]
    bne TestState

    ; The rubber box.
    DragBox:
    move.w #6,[a7]
    move.w #6,-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::PLACE + 2,a6],-[a7]
    move.w [Frame::PLACE,a6],-[a7]
    .else
    move.l [Frame::PLACE,a6],-[a7]
    .endif
    move.l a3,-[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.l a3,[a7]
    addq.l #6,[a7]
    move.l a3,-[a7]
    addq.l #4,[a7]
    .if TOS_VERSION < $102
    move.w #6,-[a7]
    move.w #6,-[a7]
    move.w [2,a3],-[a7]
    move.w [a3],-[a7]
    .else
    move.l #6 << 16 | 6,-[a7]
    move.l [a3],-[a7]
    .endif
    CallGem DragRubberBoxAndYield
    adda.l #12,a7
    move.w #1,[a7]
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | 1,-[a7]
    .endif
    move.w #1,-[a7]
    move.l [Frame::CLIP,a6],-[a7]
    move.l a3,-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    move.w d7,-[a7]
    CallGem SetIconsInArea
    adda.l #24,a7
    bra.w AwaitRelease

    ; The places of the selected icons, at most <DRAGGED_COUNT>.
    TestState:
    movea.l d6,a5
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq.w AwaitRelease
    move.l a4,[a7]
    addi.l #DesktopData::DRAGGED,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::COUNT,[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallGem CollectIconPlaces
    adda.l #10,a7
    tst.w [Frame::COUNT,a6]
    beq.w AwaitRelease

    ; On the desktop the outline is an icon's, and in a window it depends on the view.
    cmp.w #1,d5
    bne IsInWindow
    clr.w d0
    bra HasView
    IsInWindow:
    move.w [DesktopData::SHOWS_TEXT,a4],d0

    HasView:
    move.w d0,[Frame::SHOWS_TEXT,a6]
    tst.w [Frame::SHOWS_TEXT,a6]
    bne IsText
    move.w [DesktopData::ICON_OUTLINE_POINTS,a4],[Frame::POINTS,a6]
    lea [DesktopData::ICON_OUTLINE,a4],a0
    move.l a0,[Frame::OUTLINE,a6]
    bra HasOutline
    IsText:
    move.w [DesktopData::TEXT_OUTLINE_POINTS,a4],[Frame::POINTS,a6]
    lea [DesktopData::TEXT_OUTLINE,a4],a0
    move.l a0,[Frame::OUTLINE,a6]
    HasOutline:
    move.l [Frame::TARGET,a6],[a7]
    move.l a6,-[a7]
    subq.l #-Frame::TARGET_WINDOW,[a7]
    move.l a6,-[a7]
    addi.l #Frame::MOVED_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::MOVED_X,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::DRAGGED,[a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.l [Frame::OUTLINE,a6],-[a7]
    move.w [Frame::POINTS,a6],-[a7]
    move.l #DesktopArea,-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::PLACE + 2,a6],-[a7]
    move.w [Frame::PLACE,a6],-[a7]
    .else
    move.l [Frame::PLACE,a6],-[a7]
    .endif
    CallGem DragOutlines
    adda.l #32,a7

    ; A window's icon that is dropped on itself needs nothing more. The desktop's that are dropped on nothing there
    ; are moved.
    tst.w [Frame::TARGET_WINDOW,a6]
    beq IsOnDesktop
    cmp.w [Frame::TARGET_WINDOW,a6],d7
    bne IsForOther
    movea.l [Frame::TARGET,a6],a0
    move.w [a0],d0
    cmp.w [Frame::OBJECT,a6],d0
    bne IsForOther
    move.w #-1,[Frame::TARGET_WINDOW,a6]
    IsForOther:
    bra AwaitRelease
    IsOnDesktop:
    tst.w d7
    bne AwaitRelease
    movea.l [Frame::TARGET,a6],a0
    cmp.w [a0],d5
    bne AwaitRelease
    move.l a4,[a7]
    addi.l #DesktopData::DRAGGED,[a7]
    move.w [Frame::MOVED_Y,a6],-[a7]
    move.w [Frame::MOVED_X,a6],-[a7]
    move.w d5,-[a7]
    move.l d6,-[a7]
    CallGem MoveDesktopIcons
    adda.l #10,a7
    move.w #-1,[Frame::TARGET_WINDOW,a6]
    AwaitRelease:
    move.l a6,[a7]
    addi.l #Frame::KEYS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PLACE + 2,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PLACE,[a7]
    clr.w -[a7]
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | 1,-[a7]
    .endif
    CallGem WaitForButtonAndYield
    adda.l #18,a7
    move.w [Frame::TARGET_WINDOW,a6],d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
