; retrocore: style=strict
;; TOS 1.00: BOXES THAT FOLLOW THE MOUSE
;;
;; What the AES of TOS 1.00 does with boxes and the mouse: boxes that move, grow and shrink for show, and boxes that the
;; user drags. The lines are drawn so that they invert the pixels, and drawing them again takes them away.
;; Tos.AesMouse.asm has the routines of the later versions.

;; Waits until the mouse leaves or enters a rectangle or the button is let go.
;; In: a7 = the stack, with the return address, 1 to wait for the mouse outside the rectangle and 0 for the mouse in it,
;;   a word, and the rectangle itself, two longs
;; Out: d0 = 1 while the button is still held, and 0 when it was let go
;; Uses: d1-d2, a0-a2
.proc HoldMouse
    .enum Frame
        LOCALS = -$10
        ANSWERS = -$C
        OUTSIDE = 8
        X = $A
        Y = $C
        WIDTH = $E
        HEIGHT = $10
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    addi.l #Frame::ANSWERS,[a7]
    clr.l -[a7]
    move.l #1 << 16 | 256,-[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.l a6,-[a7]
    addq.l #Frame::OUTSIDE,[a7]
    move.w #6,-[a7]
    CallGem WaitForEvents
    adda.l #22,a7
    and.w #2,d0
    beq StillHeld
    clr.w d0
    bra Return
    StillHeld:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Has the VDI draw anywhere on the screen, with lines that invert the pixels.
;; In: a7 = the stack, with the return address and the lines' color, a word
;; Uses: d0-d2, a0-a2
.proc PrepareInverting
    .enum Frame
        COLOR = 8
    .endenum
    link a6,#-4
    move.l #ScreenArea,[a7]
    CallGem SetDrawingArea
    move.w [Frame::COLOR,a6],[a7]
    move.w #3,-[a7]
    clr.w -[a7]
    CallGem SetColors
    addq.l #4,a7
    ReturnGem 0
.endproc

;; The width and height of a box from a place to the mouse.
;; In: a7 = the stack, with the return address, the place, x and y, the smallest width and height, four words, and the
;;   addresses for the width and the height
;; Uses: d0-d2, a0-a1
.proc MeasureToMouse
    .enum Frame
        LOCALS = -8
        MOUSE_Y = -4
        MOUSE_X = -2
        X = 8
        Y = $A
        LEAST_WIDTH = $C
        LEAST_HEIGHT = $E
        WIDTH = $10
        HEIGHT = $14
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    subq.l #-Frame::MOUSE_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::MOUSE_X,[a7]
    CallGem GetMousePlace
    addq.l #4,a7
    move.w [Frame::LEAST_WIDTH,a6],[a7]
    move.w [Frame::MOUSE_X,a6],-[a7]
    move.w [Frame::X,a6],d0
    sub.w d0,[a7]
    addq.w #1,[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,-[a7]
    movea.l [Frame::WIDTH,a6],a0
    move.w [a7]+,[a0]
    move.w [Frame::LEAST_HEIGHT,a6],[a7]
    move.w [Frame::MOUSE_Y,a6],-[a7]
    move.w [Frame::Y,a6],d0
    sub.w d0,[a7]
    addq.w #1,[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,-[a7]
    movea.l [Frame::HEIGHT,a6],a0
    move.w [a7]+,[a0]
    ReturnGem 0
.endproc

;; Chooses how many boxes to show on a way: as many as the sum of the two distances has binary digits, and at least one.
;; It also prepares to draw inverting lines.
;; In: a7 = the stack, with the return address, the distances across and down, two words, and the addresses for three
;;   words: the number of boxes less 1, and the steps across and down, each at least 1
;; Uses: d0-d2, a0-a2
.proc ChooseSteps
    .enum Frame
        ACROSS = 8
        DOWN = $A
        COUNT = $C
        STEP_X = $10
        STEP_Y = $14
    .endenum
    ; A4: the step y. A5: the step x. D4: the sum. D5: the count. D6: the down. D7: the across.
    link a6,#0
    movem.l d3-d7/a4-a5,-[a7]
    move.w [Frame::ACROSS,a6],d7
    move.w [Frame::DOWN,a6],d6
    movea.l [Frame::STEP_X,a6],a5
    movea.l [Frame::STEP_Y,a6],a4
    move.w #1,[a7]
    CallGem PrepareInverting
    move.w d7,d4

    ; The sum's binary digits after the first.
    add.w d6,d4
    ext.l d4
    divs #2,d4
    clr.w d5
    bra TestSum
    NextDigit:
    ext.l d4
    divs #2,d4
    addq.w #1,d5
    TestSum:
    tst.w d4
    bne NextDigit
    movea.l [Frame::COUNT,a6],a0
    move.w d5,[a0]
    beq OneStep
    move.w d7,d0
    ext.l d0
    divs d5,d0
    move.w d0,[a7]
    move.w #1,-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[a5]
    move.w d6,d0
    ext.l d0
    divs d5,d0
    move.w d0,[a7]
    move.w #1,-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[a4]
    bra Return
    OneStep:
    moveq #1,d0
    move.w d0,[a4]
    move.w d0,[a5]
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Finds where a box is in the middle of a rectangle, and the steps from there to the rectangle's corner.
;; In: a7 = the stack, with the return address, the box's width and height, a long, the address of the rectangle, and
;;   the addresses for five words: the box's place, two words, and what <ChooseSteps> tells
;; Uses: d0-d2, a0-a2
.proc FindMiddle
    .enum Frame
        WIDTH = 8
        HEIGHT = $A
        AREA = $C
        X = $10
        Y = $14
        COUNT = $18
        STEP_X = $1C
        STEP_Y = $20
    .endenum
    ; A5: the area.
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    movea.l [Frame::X,a6],a4
    movea.l [Frame::Y,a6],a3
    move.w [Rectangle::WIDTH,a5],d0
    ext.l d0
    divs #2,d0
    move.w [Frame::WIDTH,a6],d1
    ext.l d1
    divs #2,d1
    sub.w d1,d0
    move.w d0,[a4]
    move.w [Rectangle::HEIGHT,a5],d0
    ext.l d0
    divs #2,d0
    move.w [Frame::HEIGHT,a6],d1
    ext.l d1
    divs #2,d1
    sub.w d1,d0
    move.w d0,[a3]
    move.l [Frame::STEP_Y,a6],[a7]
    move.l [Frame::STEP_X,a6],-[a7]
    move.l [Frame::COUNT,a6],-[a7]
    move.w [a3],-[a7]
    move.w [a4],-[a7]
    CallGem ChooseSteps
    adda.l #12,a7
    move.w [a5],d0
    add.w d0,[a4]
    move.w [Rectangle::Y,a5],d0
    add.w d0,[a3]
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Draws a row of boxes, each at a step's distance from the one before. Drawing them again takes them away.
;; In: a7 = the stack, with the return address, nine words: 0 for whole boxes or not 0 for their corners only, the
;;   number of boxes less 1, the first box's rectangle, what is taken from its place for the next one, across and down,
;;   and not 0 when each is larger than the one before by twice that much
;; Uses: d0-d2, a0-a2
.proc DrawBoxes
    .enum Frame
        CORNERS_ONLY = 8
        COUNT = $A
        AREA = $C
        STEP_X = $14
        STEP_Y = $16
        GROWS = $18
    .endenum
    ; D6: the step y. D7: the step x.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::STEP_X,a6],d7
    move.w [Frame::STEP_Y,a6],d6
    NextBox:
    tst.w [Frame::CORNERS_ONLY,a6]
    beq DrawWhole
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem DrawDottedCorners
    bra StepOn
    DrawWhole:
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem DrawDottedBox
    StepOn:
    sub.w d7,[Frame::AREA,a6]
    sub.w d6,[Frame::AREA + Rectangle::Y,a6]
    tst.w [Frame::GROWS,a6]
    beq TestCount
    move.w d7,d0
    asl.w #1,d0
    add.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.w d6,d0
    asl.w #1,d0
    add.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    TestCount:
    move.w [Frame::COUNT,a6],d0
    subq.w #1,[Frame::COUNT,a6]
    tst.w d0
    bne NextBox
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Draws the lines of a box that is dragged, and of a second one that goes with it.
;; In: a7 = the stack, with the return address, not 0 to draw the second one, a word, the address of the box's
;;   rectangle, and that of what is added to it for the second one
;; Uses: d0-d2, a0-a2
.proc DrawDraggedBox
    .enum Frame
        LOCALS = -8
        SECOND = -8
        HAS_SECOND = 8
        AREA = $A
        ADDED = $E
    .endenum
    ; A4: the added. A5: the area.
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    movea.l [Frame::ADDED,a6],a4
    move.l a5,[a7]
    CallGem DrawDottedBox
    tst.w [Frame::HAS_SECOND,a6]
    beq Return
    move.w [Rectangle::HEIGHT,a5],[a7]
    move.w [Rectangle::HEIGHT,a4],d0
    add.w d0,[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [Rectangle::WIDTH,a4],d0
    add.w d0,[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [Rectangle::Y,a4],d0
    add.w d0,[a7]
    move.w [a5],-[a7]
    move.w [a4],d0
    add.w d0,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::SECOND,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.l a6,[a7]
    subq.l #-Frame::SECOND,[a7]
    CallGem DrawDottedBox
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Shows a box until the mouse moves away from a point or the button is let go.
;; In: a7 = the stack, with the return address, the address of the box's rectangle, the address of what is added to it
;;   for a second box, or of <NoArea> for none, and the point, x and y in a long
;; Out: d0 = 1 when the button is still held, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc HoldBox
    .enum Frame
        AREA = 8
        ADDED = $C
        X = $10
        Y = $12
    .endenum
    ; A4: the added. A5: the area. D6: whether it is held. D7: whether it has second.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    movea.l [Frame::ADDED,a6],a4
    move.l a4,[a7]
    move.l #NoArea,-[a7]
    CallGem IsSameRectangle
    addq.l #4,a7
    tst.w d0
    beq SecondBox
    clr.w d0
    bra ShowIt
    SecondBox:
    moveq #1,d0
    ShowIt:
    move.w d0,d7
    CallGem HideMouse
    move.l a4,[a7]
    move.l a5,-[a7]
    move.w d7,-[a7]
    CallGem DrawDraggedBox
    addq.l #6,a7
    CallGem ShowMouse
    move.w #1,[a7]
    move.w #1,-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #1,-[a7]
    CallGem HoldMouse
    addq.l #8,a7
    move.w d0,d6
    CallGem HideMouse
    move.l a4,[a7]
    move.l a5,-[a7]
    move.w d7,-[a7]
    CallGem DrawDraggedBox
    addq.l #6,a7
    CallGem ShowMouse
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Follows the mouse with the lower right corner of a box as long as the button is held, and may show a second box in
;; it.
;; In: a7 = the stack, with the return address, the box's place, x and y, its smallest width and height, four words, the
;;   address of what is added to the box's rectangle for the second one, or of <NoArea>, and the addresses for the width
;;   and the height
;; Uses: d0-d2, a0-a2
.proc DragCorner
    .enum Frame
        LOCALS = -$10
        AREA = -$C
        IS_HELD = -4
        X = 8
        Y = $A
        LEAST_WIDTH = $C
        LEAST_HEIGHT = $E
        ADDED = $10
        WIDTH = $14
        HEIGHT = $18
    .endenum
    link a6,#Frame::LOCALS
    move.w #1,[a7]
    CallGem LockScreen
    move.w #1,[a7]
    CallGem PrepareInverting
    clr.w [a7]
    clr.w -[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    FollowMouse:
    move.l a6,[a7]
    subq.l #-Frame::AREA - Rectangle::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA - Rectangle::WIDTH,[a7]
    move.w [Frame::LEAST_HEIGHT,a6],-[a7]
    move.w [Frame::LEAST_WIDTH,a6],-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    move.w [Frame::AREA,a6],-[a7]
    CallGem MeasureToMouse
    adda.l #12,a7
    move.w [Frame::AREA + Rectangle::Y,a6],[a7]
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.w [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.w [Frame::AREA,a6],d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.l [Frame::ADDED,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem HoldBox
    adda.l #10,a7
    move.w d0,[Frame::IS_HELD,a6]
    tst.w [Frame::IS_HELD,a6]
    bne FollowMouse
    movea.l [Frame::WIDTH,a6],a0
    move.w [Frame::AREA + Rectangle::WIDTH,a6],[a0]
    movea.l [Frame::HEIGHT,a6],a0
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],[a0]
    clr.w [a7]
    CallGem LockScreen
    ReturnGem 0
.endproc

;; Has the user drag the lower right corner of a box: the AES's `graf_rubberbox`.
;; In: a7 = the stack, with the return address, the box's place, x and y, its smallest width and height, four words, and
;;   the addresses for the width and the height, two words
;; Uses: d0-d2, a0-a2
.proc DragRubberBox
    .enum Frame
        X = 8
        Y = $A
        LEAST_WIDTH = $C
        LEAST_HEIGHT = $E
        WIDTH = $10
        HEIGHT = $14
    .endenum
    link a6,#-4
    move.l [Frame::HEIGHT,a6],[a7]
    move.l [Frame::WIDTH,a6],-[a7]
    move.l #NoArea,-[a7]
    move.w [Frame::LEAST_HEIGHT,a6],-[a7]
    move.w [Frame::LEAST_WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    CallGem DragCorner
    adda.l #16,a7
    ReturnGem 0
.endproc

;; Has the user drag a box within a rectangle: the AES's `graf_dragbox`.
;; In: a7 = the stack, with the return address, the box's width and height, its place, x and y, four words, the address
;;   of the rectangle that it has to stay in, and the addresses for the new place, two words
;; Uses: d0-d2, a0-a2
.proc DragBox
    .enum Frame
        LOCALS = -$12
        MOUSE_Y = -$12
        MOUSE_X = -$10
        AREA = -$E
        IS_HELD = -6
        GRIP_Y = -4
        GRIP_X = -2
        WIDTH = 8
        HEIGHT = $A
        X = $C
        Y = $E
        ROOM = $10
        NEW_X = $14
        NEW_Y = $18
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    move.w #1,[a7]
    CallGem LockScreen
    move.w #1,[a7]
    CallGem PrepareInverting

    ; How far the mouse is from the box's corner.
    move.l a6,[a7]
    subq.l #-Frame::GRIP_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::GRIP_X,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w d6,-[a7]
    addq.w #1,[a7]
    move.w d7,-[a7]
    addq.w #1,[a7]
    CallGem MeasureToMouse
    adda.l #12,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    FollowMouse:
    move.l a6,[a7]
    addi.l #Frame::MOUSE_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::MOUSE_X,[a7]
    CallGem GetMousePlace
    addq.l #4,a7
    move.w [Frame::MOUSE_X,a6],d0
    sub.w [Frame::GRIP_X,a6],d0
    move.w d0,[Frame::AREA,a6]
    move.w [Frame::MOUSE_Y,a6],d0
    sub.w [Frame::GRIP_Y,a6],d0
    move.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l [Frame::ROOM,a6],-[a7]
    CallGem KeepInRectangle
    addq.l #4,a7
    move.w [Frame::MOUSE_Y,a6],[a7]
    move.w [Frame::MOUSE_X,a6],-[a7]
    move.l #NoArea,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem HoldBox
    adda.l #10,a7
    move.w d0,[Frame::IS_HELD,a6]
    tst.w [Frame::IS_HELD,a6]
    bne FollowMouse
    movea.l [Frame::NEW_X,a6],a0
    move.w [Frame::AREA,a6],[a0]
    movea.l [Frame::NEW_Y,a6],a0
    move.w [Frame::AREA + Rectangle::Y,a6],[a0]
    clr.w [a7]
    CallGem LockScreen
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Shows a box that moves from one place to another: the AES's `graf_movebox`.
;; In: a7 = the stack, with the return address, the box's width and height, a long, and the places to move from and to,
;;   x and y in a long each
;; Uses: d0-d2, a0-a2
.proc MoveBox
    .enum Frame
        LOCALS = -6
        STEP_Y = -6
        STEP_X = -4
        COUNT = -2
        WIDTH = 8
        HEIGHT = $A
        X = $C
        Y = $E
        NEW_X = $10
        NEW_Y = $12
    .endenum
    ; D3: the sign y. D4: the sign x. D5: the turn.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    cmp.w [Frame::NEW_X,a6],d7
    bge ToTheLeft
    moveq #-1,d0
    bra TestDown
    ToTheLeft:
    moveq #1,d0
    TestDown:
    move.w d0,d4
    cmp.w [Frame::NEW_Y,a6],d6
    bge Upwards
    moveq #-1,d0
    bra ShowIt
    Upwards:
    moveq #1,d0
    ShowIt:
    move.w d0,d3
    move.l a6,[a7]
    subq.l #-Frame::STEP_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::STEP_X,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::COUNT,[a7]
    move.w d3,d0
    move.w d6,d1
    sub.w [Frame::NEW_Y,a6],d1
    muls d1,d0
    move.w d0,-[a7]
    move.w d4,d0
    move.w d7,d1
    sub.w [Frame::NEW_X,a6],d1
    muls d1,d0
    move.w d0,-[a7]
    CallGem ChooseSteps
    adda.l #12,a7

    ; The second time takes the boxes away.
    CallGem HideMouse
    clr.w d5
    bra TestTurn
    Draw:
    clr.w [a7]
    move.w d3,d0
    muls [Frame::STEP_Y,a6],d0
    move.w d0,-[a7]
    move.w d4,d0
    muls [Frame::STEP_X,a6],d0
    move.w d0,-[a7]
    move.w [Frame::HEIGHT,a6],-[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w [Frame::COUNT,a6],-[a7]
    clr.w -[a7]
    CallGem DrawBoxes
    adda.l #16,a7
    addq.w #1,d5
    TestTurn:
    cmp.w #2,d5
    blt Draw
    CallGem ShowMouse
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Shows a box that moves to the middle of a rectangle and then grows to it: the AES's `graf_growbox`.
;; In: a7 = the stack, with the return address and the addresses of the small and the large rectangle
;; Uses: d0-d2, a0-a2
.proc GrowBox
    .enum Frame
        LOCALS = -$A
        STEP_Y = -$A
        STEP_X = -8
        COUNT = -6
        Y = -4
        X = -2
        SMALL = 8
        LARGE = $C
    .endenum
    ; A5: the small. D7: the turn.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::SMALL,a6],a5
    move.l a6,[a7]
    addi.l #Frame::STEP_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::STEP_X,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::COUNT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.l [Frame::LARGE,a6],-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    CallGem FindMiddle
    adda.l #24,a7
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [a5],-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    CallGem MoveBox
    adda.l #10,a7
    CallGem HideMouse
    clr.w d7
    bra TestTurn
    Draw:
    move.w #1,[a7]
    move.w [Frame::STEP_Y,a6],-[a7]
    move.w [Frame::STEP_X,a6],-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.w #1,-[a7]
    CallGem DrawBoxes
    adda.l #16,a7
    addq.w #1,d7
    TestTurn:
    cmp.w #2,d7
    blt Draw
    CallGem ShowMouse
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Shows a box that shrinks in the middle of a rectangle and then moves to its place: the AES's `graf_shrinkbox`.
;; In: a7 = the stack, with the return address and the addresses of the small and the large rectangle
;; Uses: d0-d2, a0-a2
.proc ShrinkBox
    .enum Frame
        LOCALS = -$A
        STEP_Y = -$A
        STEP_X = -8
        COUNT = -6
        Y = -4
        X = -2
        SMALL = 8
        LARGE = $C
    .endenum
    ; A4: the large. A5: the small. D7: the turn.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::SMALL,a6],a5
    movea.l [Frame::LARGE,a6],a4
    move.l a6,[a7]
    addi.l #Frame::STEP_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::STEP_X,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::COUNT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.l a4,-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    CallGem FindMiddle
    adda.l #24,a7
    CallGem HideMouse
    clr.w d7
    bra TestTurn
    Draw:
    move.w #1,[a7]
    move.w [Frame::STEP_Y,a6],d0
    neg.w d0
    move.w d0,-[a7]
    move.w [Frame::STEP_X,a6],d0
    neg.w d0
    move.w d0,-[a7]
    move.w [Rectangle::HEIGHT,a4],-[a7]
    move.w [Rectangle::WIDTH,a4],-[a7]
    move.w [Rectangle::Y,a4],-[a7]
    move.w [a4],-[a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.w #1,-[a7]
    CallGem DrawBoxes
    adda.l #16,a7
    addq.w #1,d7
    TestTurn:
    cmp.w #2,d7
    blt Draw
    CallGem ShowMouse
    move.w [Rectangle::Y,a5],[a7]
    move.w [a5],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    CallGem MoveBox
    adda.l #10,a7
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Follows the mouse with the button held, and shows an object in one state while the mouse is in it and in another
;; while it is not: the AES's `graf_watchbox`.
;; In: a7 = the stack, with the return address, the tree, the object, and the states for inside and outside, three words
;; Out: d0 = 1 when the button was let go inside, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc WatchObject
    .enum Frame
        LOCALS = -8
        AREA = -8
        TREE = 8
        OBJECT = $C
        INSIDE = $E
        OUTSIDE = $10
    .endenum
    ; D4: the state. D5: whether the mouse is inside. D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    move.l #ScreenArea,[a7]
    CallGem SetDrawingArea
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectArea
    addq.l #6,a7
    clr.w d5
    ShowOtherState:
    tst.w d5
    beq StateInside
    move.w [Frame::OUTSIDE,a6],d0
    bra ShowState
    StateInside:
    move.w [Frame::INSIDE,a6],d0
    ShowState:
    move.w d0,d4
    move.w #1,[a7]
    move.w d4,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    tst.w d5
    beq WasOutside
    clr.w d0
    bra WaitForMouse
    WasOutside:
    moveq #1,d0
    WaitForMouse:
    move.w d0,d5
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],[a7]
    move.w [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.w d5,-[a7]
    CallGem HoldMouse
    addq.l #8,a7
    tst.w d0
    bne ShowOtherState
    move.w d5,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Has the user drag an object within another one, and tells where it is then: the AES's `graf_slidebox`. The object
;; itself isn't moved.
;; In: a7 = the stack, with the return address, the tree, the object to stay in, the object to drag, and 0 for a slider
;;   that moves across or else one that moves down, three words
;; Out: d0 = the place, 0 at the left or top to 1000, a word. 0 when there is no room to move.
;; Uses: d1-d2, a0-a2
.proc DragObject
    .enum Frame
        LOCALS = -$10
        ROOM = -$10
        AREA = -8
        TREE = 8
        ROOM_OBJECT = $C
        OBJECT = $E
        IS_DOWN = $10
    .endenum
    ; A4: the room. A5: the area. D5: the room. D6: the way. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    move.l [Frame::TREE,a6],d7
    lea [Frame::AREA,a6],a5
    lea [Frame::ROOM,a6],a4
    move.l a4,[a7]
    move.w [Frame::ROOM_OBJECT,a6],-[a7]
    move.l d7,-[a7]
    CallGem GetObjectArea
    addq.l #6,a7
    move.l a5,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l d7,-[a7]
    CallGem GetObjectPlace
    addq.l #6,a7
    move.l a5,[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    move.l a4,-[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [Rectangle::Y,a4],d0
    add.w d0,[a7]
    move.w [a5],-[a7]
    move.w [a4],d0
    add.w d0,[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    CallGem DragBox
    adda.l #16,a7
    tst.w [Frame::IS_DOWN,a6]
    beq Across
    move.w [Rectangle::Y,a5],d6
    sub.w [Rectangle::Y,a4],d6
    move.w [Rectangle::HEIGHT,a4],d5
    sub.w [Rectangle::HEIGHT,a5],d5
    bra TestRoom
    Across:
    move.w [a5],d6
    sub.w [a4],d6
    move.w [Rectangle::WIDTH,a4],d5
    sub.w [Rectangle::WIDTH,a5],d5
    TestRoom:
    tst.w d5
    beq NoRoom
    move.w d5,[a7]
    move.w #1000,-[a7]
    move.w d6,-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    bra Return
    bra Return
    NoRoom:
    clr.w d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Tells the mouse's place and buttons and the keys Shift, Control and Alternate: the AES's `graf_mkstate`.
;; In: a7 = the stack, with the return address and the addresses for four words
;; Uses: d0-d1, a0-a2
.proc ReadMouseState
    .enum Frame
        X = 8
        Y = $C
        BUTTONS = $10
        KEYS = $14
    .endenum
    link a6,#-4
    movea.l [Frame::X,a6],a0
    move.w [GemMouseX],[a0]
    movea.l [Frame::Y,a6],a0
    move.w [GemMouseY],[a0]
    movea.l [Frame::BUTTONS,a6],a0
    move.w [GemButtons],[a0]
    movea.l [Frame::KEYS,a6],a0
    move.w [ShiftKeysNow],[a0]
    ReturnGem 0
.endproc
