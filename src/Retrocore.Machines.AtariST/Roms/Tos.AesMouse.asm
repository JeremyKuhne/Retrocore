; retrocore: style=strict
;; TOS: BOXES THAT FOLLOW THE MOUSE
;;
;; What the AES does with boxes and the mouse: boxes that move, grow and shrink for show, and boxes that the user drags.
;; The lines are drawn so that they invert the pixels, and drawing them again takes them away.

;; Half the difference between a side of a rectangle and one of another size.
;; In: a3 = the rectangle, d2 = 0 for the width and 2 for the height, a7 = the stack, where <FindMiddle> has the size
;; Out: d0 = the difference, a word
;; Uses: d1
.proc HalfDifference
    .enum Frame
        SIZE = $14
    .endenum
    move.w [Rectangle::WIDTH,a3,d2.w],d0
    lsr.w #1,d0
    move.w [Frame::SIZE,a7,d2.w],d1
    lsr.w #1,d1
    sub.w d1,d0
    rts
.endproc

;; Finds where a box is in the middle of a rectangle, and the steps from there to the rectangle's corner.
;; In: a7 = the stack, with the return address, the box's width and height, a long, the rectangle, and the addresses for
;;   five words: the box's place, two words, and what <ChooseSteps> tells
;; Uses: d0-d2, a0-a2
.proc FindMiddle
    ; A3: the rectangle. A4 and A5: the addresses for the box's place.
    movem.l a3-a5,-[a7]
    lea [$14,a7],a0
    movem.l [a0]+,a3-a5
    moveq #0,d2
    bsr HalfDifference
    move.w d0,[a4]
    moveq #2,d2
    bsr HalfDifference
    move.w d0,[a5]
    addq.l #8,a0
    move.l [a0],-[a7]
    move.l -[a0],-[a7]
    move.l -[a0],-[a7]
    move.w [a5],-[a7]
    move.w [a4],-[a7]
    CallNear ChooseSteps
    move.w [a3]+,d0
    add.w d0,[a4]
    move.w [a3],d0
    add.w d0,[a5]
    adda.w #16,a7
    movem.l [a7]+,a3-a5
    rts
.endproc

;; Takes the arguments of <GrowBox> and <ShrinkBox> and works out what they need. The five words go to the place of the
;; caller's registers D2, D3 and D4 on the stack.
;; In: a7 = the stack of its caller, with the return address, nine registers, the caller's return address, and the
;;   addresses of the small and the large rectangle
;; Out: a4 = the small rectangle, a5 = the large one, a6 = the five words: the place of the small box in the middle of
;;   the large one, what <ChooseSteps> tells
;; Uses: d0-d2, a0-a2
.proc PrepareBoxes
    ; A4: the small rectangle. A5: the large one. A6: the words.
    movem.l [$2C,a7],a4-a5
    lea [$10,a7],a6
    moveq #4,d0
    PushAddress:
    subq.l #2,a6
    move.l a6,-[a7]
    dbf d0,PushAddress
    move.l a5,-[a7]
    move.l [Rectangle::WIDTH,a4],-[a7]
    bsr FindMiddle
    adda.w #28,a7
    rts
.endproc

;; Shows a box that moves to the middle of a rectangle and then grows to it: the AES's `graf_growbox`.
;; In: a7 = the stack, with the return address and the addresses of the small and the large rectangle
;; Uses: d0-d2, a0-a2
.proc GrowBox
    ; A4: the small rectangle. A6: the words from <PrepareBoxes>. D7: 1 to draw the boxes, and 0 to take them away.
    movem.l d2-d7/a4-a6,-[a7]
    bsr PrepareBoxes
    move.l [a6],-[a7]
    move.l [a4]+,-[a7]
    move.l [a4],-[a7]
    CallNear MoveBox, MoveBox2
    CallGem HideMouse
    moveq #1,d7
    Draw:
    moveq #1,d0
    move.w d0,-[a7]
    move.l [6,a6],-[a7]
    move.l [a4],-[a7]
    move.l [a6],-[a7]
    move.w [4,a6],-[a7]
    move.w d0,-[a7]
    bsr DrawBoxes
    adda.w #18,a7
    dbf d7,Draw
    CallGem ShowMouse
    adda.w #24,a7
    movem.l [a7]+,d5-d7/a4-a6
    rts
.endproc

;; Shows a box that shrinks in the middle of a rectangle and then moves to its place: the AES's `graf_shrinkbox`.
;; In: a7 = the stack, with the return address and the addresses of the small and the large rectangle
;; Uses: d0-d2, a0-a2
.proc ShrinkBox
    ; A4: the small rectangle. A5: the large one. A6: the words from <PrepareBoxes>. D7: 1 to draw the boxes, and 0 to
    ; take them away.
    movem.l d2-d7/a4-a6,-[a7]
    bsr PrepareBoxes
    CallGem HideMouse
    moveq #1,d7
    Draw:
    addq.l #4,a5
    moveq #1,d0
    move.w d0,-[a7]
    move.w [8,a6],-[a7]
    neg.w [a7]
    move.w [6,a6],-[a7]
    neg.w [a7]
    move.l [a5],-[a7]

    ; The size goes first, and then the place.
    move.l -[a5],-[a7]
    move.w [4,a6],-[a7]
    move.w d0,-[a7]
    bsr DrawBoxes
    adda.w #18,a7
    dbf d7,Draw
    CallGem ShowMouse
    move.l [a4]+,-[a7]
    move.l [a6],-[a7]
    move.l [a4],-[a7]
    bsr MoveBox
    adda.w #24,a7
    movem.l [a7]+,d5-d7/a4-a6
    rts
.endproc

;; Draws a row of boxes, each at a step's distance from the one before. Drawing them again takes them away.
;; In: a7 = the stack, with the return address, nine words: 0 for whole boxes or not 0 for their corners only, the
;;   number of boxes less 1, the first box's rectangle, what is taken from its place for the next one, across and down,
;;   and not 0 when each is larger than the one before by twice that much
;; Uses: d0-d2, a0-a2
.proc DrawBoxes
    .enum Frame
        GROWS = $28
    .endenum
    ; D4: the corners only. D5: the count. D6: the step y. D7: the step x.
    movem.l d4-d7,-[a7]
    lea [$14,a7],a0
    move.w [a0]+,d4
    move.w [a0]+,d5
    move.l a0,-[a7]
    addq.l #8,a0
    move.w [a0]+,d7
    move.w [a0]+,d6
    Draw:
    tst.w d4
    beq DrawWhole
    CallGem DrawDottedCorners
    bra MoveOn
    DrawWhole:
    CallGem DrawDottedBox

    ; The arguments are the next box's rectangle.
    MoveOn:
    lea [$1C,a7],a0
    sub.w d7,[a0]+
    sub.w d6,[a0]+
    tst.w [Frame::GROWS,a7]
    beq TestIfDone
    move.w d7,d0
    add.w d0,d0
    add.w d0,[a0]+
    move.w d6,d0
    add.w d0,d0
    add.w d0,[a0]+
    TestIfDone:
    dbf d5,Draw
    addq.l #4,a7
    movem.l [a7]+,d4-d7
    rts
.endproc

;; Shows a box that moves from one place to another: the AES's `graf_movebox`.
;; In: a7 = the stack, with the return address, the box's width and height, a long, and the places to move from and to,
;;   x and y in a long each
;; Uses: d0-d2, a0-a2
.proc MoveBox
    ; D5: the size. D6: the place to start from. D7: the place to go to. D3 and D4: the distances.
    movem.l d1-d7/a5,-[a7]
    movea.l a7,a5
    movem.l [$24,a7],d5-d7
    move.w d6,d4
    sub.w d7,d4
    move.l d6,d3
    swap d3
    swap d7
    sub.w d7,d3

    ; What <ChooseSteps> tells goes to the place of the registers D1 and D2 on the stack.
    pea [6,a7]
    pea [8,a7]
    pea [$A,a7]
    move.w d3,d0
    bpl IsRight
    neg.w d0
    IsRight:
    swap d0
    move.w d4,d0
    bpl IsBelow
    neg.w d0
    IsBelow:
    move.l d0,-[a7]
    bsr ChooseSteps

    ; The steps get the direction of the way.
    move.l [a5]+,d0
    move.w [a5]+,d7
    tst.w d3
    bpl TurnY
    neg.w d7
    TurnY:
    swap d7
    move.w [a5]+,d7
    tst.w d4
    bpl DrawThem
    neg.w d7

    ; Then D4 to D7 are the arguments of <DrawBoxes>: whole boxes, their number less 1, the place and the size, and the
    ; step.
    DrawThem:
    moveq #0,d4
    move.w d0,d4
    CallGem HideMouse
    exg d5,d6
    moveq #1,d3
    Draw:
    clr.w -[a7]
    movem.l d4-d7,-[a7]
    CallNear DrawBoxes
    adda.w #18,a7
    dbf d3,Draw
    CallGem ShowMouse
    adda.w #24,a7
    movem.l [a7]+,d3-d7/a5
    rts
.endproc

;; Chooses how many boxes to show on a way: as many as the sum of the two distances has binary digits, and at least one.
;; It also prepares to draw inverting lines.
;; In: a7 = the stack, with the return address, the distances across and down, two words, and the addresses for three
;;   words: the number of boxes less 1, and the steps across and down, each at least 1
;; Uses: d0-d2, a0-a2
.proc ChooseSteps
    ; D7 and D6: the distances. D5: the number of boxes less 1. A4, A5 and A6: the addresses for the answers.
    movem.l d4-d7/a4-a6,-[a7]
    movem.l [$20,a7],d7/a4-a6
    move.w d7,d6
    swap d7
    move.w #1,-[a7]
    CallNear PrepareInverting
    addq.l #2,a7
    move.w d7,d4
    add.w d6,d4
    moveq #-1,d5
    CountBits:
    addq.w #1,d5
    lsr.w #1,d4
    bne CountBits
    moveq #1,d0
    moveq #1,d1
    move.w d5,[a4]
    beq TellSteps
    ext.l d7
    divs d5,d7
    cmp.w d7,d0
    bge DivideDown
    move.w d7,d0
    DivideDown:
    ext.l d6
    divs d5,d6
    cmp.w d6,d1
    bge TellSteps
    move.w d6,d1
    TellSteps:
    move.w d0,[a5]
    move.w d1,[a6]
    movem.l [a7]+,d4-d7/a4-a6
    rts
.endproc

;; Follows the mouse with the button held, and shows an object in one state while the mouse is in it and in another
;; while it is not: the AES's `graf_watchbox`.
;; In: a7 = the stack, with the return address, the tree, the object, and the states for inside and outside, three words
;; Out: d0 = 1 when the button was let go inside, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc WatchObject
    ; A5: the tree. D5: the object. D6: the two states, that for now in the low word after the swap. D7: whether the
    ; mouse is inside.
    movem.l d2-d7/a5-a6,-[a7]
    lea [$24,a7],a0
    movea.l [a0]+,a5
    move.w [a0]+,d5
    move.l [a0]+,d6

    ; The object's rectangle goes to the place of the registers D2 and D3 on the stack.
    movea.l a7,a6
    move.l [PrepareInverting::ScreenAreaAddress,pc],-[a7]
    .if TOS_VERSION < $104
    CallGem SetDrawingArea, SetDrawingArea2
    .else
    CallGem SetDrawingArea
    .endif
    move.l a6,-[a7]
    move.w d5,-[a7]
    move.l a5,-[a7]
    CallGem GetObjectArea
    moveq #0,d7
    moveq #1,d4
    Change:
    swap d6
    move.w d4,-[a7]
    move.w d6,-[a7]
    move.w d5,-[a7]
    move.l a5,-[a7]
    .if TOS_VERSION < $104
    CallGem ChangeObject, ChangeObject2
    .else
    CallGem ChangeObject
    .endif
    eor.w d4,d7
    addq.l #4,a6
    move.l [a6],-[a7]
    move.l -[a6],-[a7]
    move.w d7,-[a7]
    bsr HoldMouse
    adda.w #20,a7
    tst.w d0
    bne Change
    move.w d7,d0
    adda.w #22,a7
    movem.l [a7]+,d4-d7/a5-a6
    rts
.endproc

;; Waits until the mouse leaves or enters a rectangle or the button is let go.
;; In: a7 = the stack, with the return address, 1 to wait for the mouse outside the rectangle and 0 for the mouse in it,
;;   a word, and the rectangle itself, two longs
;; Out: d0 = 1 while the button is still held, and 0 when it was let go
;; Uses: d1-d2, a0-a2
.proc HoldMouse
    .enum Frame
        PLACE = $24
    .endenum
    ; What <WaitForEvents> tells about the mouse isn't used.
    suba.w #$C,a7
    move.l a7,-[a7]
    clr.l -[a7]

    ; One click, the left button, and that it isn't held.
    move.l #1 << 16 | 1 << 8,-[a7]
    clr.l -[a7]
    clr.l -[a7]
    pea [Frame::PLACE,a7]
    move.w #GemEvent::BUTTON | GemEvent::PLACE_1,-[a7]
    .if TOS_VERSION < $104
    CallGem WaitForEvents, WaitForEvents2
    .else
    CallGem WaitForEvents
    .endif
    adda.w #38,a7
    lsr.w #1,d0
    not.w d0
    andi.w #1,d0
    rts
.endproc

;; Draws the lines of a box that is dragged, and of a second one that goes with it.
;; In: a7 = the stack, with the return address, not 0 to draw the second one, a word, the address of the box's
;;   rectangle, and that of what is added to it for the second one
;; Uses: d0-d2, a0-a2
.proc DrawDraggedBox
    .enum Frame
        DRAWS_SECOND = $16
    .endenum
    ; A4: the box. A5: what is added for the second one. D7's low word: whether there is a second one.
    movem.l d0-d1/d7/a4-a5,-[a7]
    movem.l [Frame::DRAWS_SECOND,a7],d7/a4-a5
    move.l a4,-[a7]
    CallGem DrawDottedBox
    tst.w d7
    beq Return
    lea [4,a7],a0
    move.l a0,-[a7]
    moveq #3,d1
    AddNext:
    move.w [a5]+,d0
    add.w [a4]+,d0
    move.w d0,[a0]+
    dbf d1,AddNext
    CallGem DrawDottedBox
    addq.l #4,a7
    Return:
    adda.w #12,a7
    movem.l [a7]+,d7/a4-a5
    rts
.endproc

;; Draws the lines of <HoldBox> with the mouse pointer off the screen.
;; In: d7 = not 0 to draw the second box, a word, a4 = what is added for it, a5 = the box's rectangle
;; Uses: d0-d2, a0-a2
.proc DrawForHold
    CallGem HideMouse
    move.l a4,-[a7]
    move.l a5,-[a7]
    move.w d7,-[a7]
    bsr DrawDraggedBox
    adda.w #10,a7
    bra.w ShowMouse
.endproc

;; Shows a box until the mouse moves away from a point or the button is let go.
;; In: a7 = the stack, with the return address, the address of the box's rectangle, the address of what is added to it
;;   for a second box, or of <NoArea> for none, and the point, x and y in a long
;; Out: d0 = 1 when the button is still held, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc HoldBox
    ; A5: the box. A4: what is added for the second one. D5: the point. D7: whether there is a second one. D6: the
    ; result.
    movem.l d5-d7/a4-a5,-[a7]
    movem.l [$18,a7],d5/a4-a5
    exg d5,a5
    move.l a4,-[a7]

    .dbyt $2F3C ; a `move.l` instruction, whose number others read from here too
    NoAreaAddress:
    Long NoArea
    CallGem IsSameRectangle
    bchg #0,d0
    move.w d0,d7
    bsr DrawForHold

    ; The place to leave is a rectangle of 1 by 1 dot.
    moveq #1,d0
    move.w d0,-[a7]
    move.w d0,-[a7]
    move.l d5,-[a7]
    move.w d0,-[a7]
    CallNear HoldMouse
    move.w d0,d6
    bsr DrawForHold
    move.w d6,d0
    adda.w #18,a7
    movem.l [a7]+,d5-d7/a4-a5
    rts

.endproc

;; Has the VDI draw anywhere on the screen, with lines that invert the pixels.
;; In: a7 = the stack, with the return address and the lines' color, a word
;; Uses: d0-d2, a0-a2
.proc PrepareInverting
    .dbyt $2F3C ; a `move.l` instruction, whose number <WatchObject> reads too
    ScreenAreaAddress:
    Long ScreenArea
    .if TOS_VERSION < $104
    CallGem SetDrawingArea, SetDrawingArea2
    .else
    CallGem SetDrawingArea
    .endif
    move.w [8,a7],[a7]
    moveq #3,d0
    move.l d0,-[a7]
    CallGem SetColors
    addq.l #8,a7
    rts
.endproc

;; Has the user drag the lower right corner of a box: the AES's `graf_rubberbox`.
;; In: a7 = the stack, with the return address, the box's place, x and y, its smallest width and height, four words, and
;;   the addresses for the width and the height, two words
;; Uses: d0-d2, a0-a2
.proc DragRubberBox
    lea [$10,a7],a0
    move.l [a0],-[a7]
    move.l -[a0],-[a7]
    move.l [HoldBox::NoAreaAddress,pc],-[a7]
    move.l -[a0],-[a7]
    move.l -[a0],-[a7]
    bsr DragCorner
    adda.w #20,a7
    rts
.endproc

;; Follows the mouse with the lower right corner of a box as long as the button is held, and may show a second box in
;; it.
;; In: a7 = the stack, with the return address, the box's place, x and y, its smallest width and height, four words, the
;;   address of what is added to the box's rectangle for the second one, or of <NoArea>, and the addresses for the width
;;   and the height
;; Uses: d0-d2, a0-a2
.proc DragCorner
    ; A3: the box's rectangle, which lies in the place of the registers D3 and D4 on the stack. D5: its place. D6: its
    ; smallest size. A4: what is added for the second box. A5 and A6: the addresses for the answers.
    movem.l d3-d6/a3-a6,-[a7]
    move.w #1,-[a7]
    .if TOS_VERSION < $104
    CallGem LockScreen, LockScreen2
    .else
    CallGem LockScreen
    .endif
    bsr PrepareInverting
    movem.l [$26,a7],d5-d6/a4-a6
    lea [2,a7],a3
    movea.l a3,a0
    move.l d5,[a0]+
    clr.w [a0]+
    clr.w [a0]
    Follow:
    lea [Rectangle::HEIGHT,a3],a0
    move.l a0,-[a7]
    subq.l #2,a0
    move.l a0,-[a7]
    move.l d6,-[a7]
    move.l -[a0],-[a7]
    CallNear MeasureToMouse
    moveq #1,d1

    ; The point to hold is the corner: first its line and then its column.
    PushCorner:
    move.w [$14,a7],d0
    add.w [$18,a7],d0
    subq.w #1,d0
    move.w d0,-[a7]
    dbf d1,PushCorner
    move.l a4,-[a7]
    move.l a3,-[a7]
    CallNear HoldBox
    adda.w #28,a7
    tst.w d0
    bne Follow
    addq.l #Rectangle::WIDTH,a3
    move.w [a3]+,[a5]
    move.w [a3],[a6]
    clr.w -[a7]
    .if TOS_VERSION < $104
    CallGem LockScreen, LockScreen2
    .else
    CallGem LockScreen
    .endif
    adda.w #12,a7
    movem.l [a7]+,d5-d6/a3-a6
    rts
.endproc

;; Has the user drag a box within a rectangle: the AES's `graf_dragbox`.
;; In: a7 = the stack, with the return address, the box's width and height, its place, x and y, four words, the address
;;   of the rectangle that it has to stay in, and the addresses for the new place, two words
;; Uses: d0-d2, a0-a2
.proc DragBox
    ; D6: the box's size. D7: its place, and then a dot further. A4: the limits. A5 and A6: the addresses for the
    ; answers.
    movem.l d2-d7/a4-a6,-[a7]
    movem.l [$28,a7],d6-d7/a4-a6
    move.w #1,-[a7]
    .if TOS_VERSION < $104
    CallGem LockScreen, LockScreen2
    .else
    CallGem LockScreen
    .endif
    CallNear PrepareInverting

    ; In the place of the registers from D2 on are the mouse's place, the box's rectangle, and the mouse's distance from
    ; the box's corner.
    lea [6,a7],a0
    move.l d7,[a0]+
    move.l d6,[a0]+
    addq.l #2,a0
    move.l a0,-[a7]
    subq.l #2,a0
    move.l a0,-[a7]
    clr.l -[a7]
    moveq #1,d0
    add.w d0,d7
    swap d0
    add.l d0,d7
    move.l d7,-[a7]
    .if TOS_VERSION >= $200
    bsr MeasureToMouse
    .else
    CallNear MeasureToMouse
    .endif
    Follow:
    lea [$14,a7],a0
    move.l a0,-[a7]
    subq.l #2,a0
    move.l a0,-[a7]
    CallGem GetMousePlace
    movea.l [a7]+,a0
    move.w [a0]+,d0
    sub.w [$22,a7],d0
    move.w [a0]+,d1
    sub.w [$24,a7],d1
    move.w d0,[a0]+
    move.w d1,[a0]
    subq.l #2,a0
    move.l a0,-[a7]
    move.l a4,-[a7]
    CallGem KeepInRectangle
    lea [$1E,a7],a0
    move.l [a0]+,-[a7]
    move.l [HoldBox::NoAreaAddress,pc],-[a7]
    move.l a0,-[a7]
    CallNear HoldBox
    adda.w #24,a7
    tst.w d0
    bne Follow
    move.w [$16,a7],[a5]
    move.w [$18,a7],[a6]
    clr.w -[a7]
    .if TOS_VERSION < $104
    CallGem LockScreen, LockScreen2
    .else
    CallGem LockScreen
    .endif
    adda.w #36,a7
    movem.l [a7]+,d6-d7/a4-a6
    rts
.endproc

;; The size from a place to the mouse in one direction, with both ends counted, but at least a certain one.
;; In: d2 = 0 for the direction across and 2 for that down, a0 = the address of the address for the answer, a7 = the
;;   stack of <MeasureToMouse>
;; Out: a0 = the address behind that
;; Uses: d0-d1, a1
.proc DistanceFrom
    .enum Frame
        MOUSE = $C
        PLACE = $14
        SMALLEST = $18
    .endenum
    move.w [Frame::MOUSE,a7,d2.w],d0
    sub.w [Frame::PLACE,a7,d2.w],d0
    addq.w #1,d0
    move.w [Frame::SMALLEST,a7,d2.w],d1
    cmp.w d1,d0
    bge TellIt
    move.w d1,d0
    TellIt:
    movea.l [a0]+,a1
    move.w d0,[a1]
    rts
.endproc

;; The width and height of a box from a place to the mouse.
;; In: a7 = the stack, with the return address, the place, x and y, the smallest width and height, four words, and the
;;   addresses for the width and the height
;; Uses: d0-d2, a0-a1
.proc MeasureToMouse
    subq.l #4,a7
    pea [2,a7]
    pea [4,a7]
    CallGem GetMousePlace
    lea [$18,a7],a0
    moveq #0,d2
    bsr DistanceFrom
    moveq #2,d2
    bsr DistanceFrom
    adda.w #12,a7
    rts
.endproc

;; Has the user drag an object within another one, and tells where it is then: the AES's `graf_slidebox`. The object
;; itself isn't moved.
;; In: a7 = the stack, with the return address, the tree, the object to stay in, the object to drag, and 0 for a slider
;;   that moves across or else one that moves down, three words
;; Out: d0 = the place, 0 at the left or top to 1000, a word. 0 when there is no room to move.
;; Uses: d1-d2, a0-a2
.proc DragObject
    ; A4: the tree. A5: the dragged object's rectangle. A6: that of the object that it stays in. Both lie in the place
    ; of the registers from D0 on.
    movem.l d0-d7/a4-a6,-[a7]
    lea [$30,a7],a0
    movea.l [a0]+,a4
    movem.w [a0]+,d4-d6
    movea.l a7,a5
    lea [8,a7],a6
    move.l a6,-[a7]
    move.w d4,-[a7]
    move.l a4,-[a7]
    CallGem GetObjectArea
    move.l a5,-[a7]
    move.w d5,-[a7]
    move.l a4,-[a7]
    CallGem GetObjectPlace
    pea [2,a5]
    move.l a5,-[a7]
    move.l a6,-[a7]

    ; The dragged object's place is counted from the other one's.
    move.l [a5]+,d0
    swap d0
    add.w [a6]+,d0
    swap d0
    add.w [a6]+,d0
    move.l d0,-[a7]
    move.l [a5],-[a7]
    CallNear DragBox, DragBox2
    moveq #0,d0
    moveq #0,d1
    tst.w d6
    beq WorkOut
    moveq #2,d1
    WorkOut:
    move.w [-4,a5,d1.w],d2
    sub.w [-4,a6,d1.w],d2
    move.w [0,a6,d1.w],d6
    sub.w [0,a5,d1.w],d6
    beq Return
    move.w d6,-[a7]
    move.w #1000,-[a7]
    move.w d2,-[a7]
    CallGem ScaleRounded
    addq.l #6,a7
    Return:
    adda.w #56,a7
    movem.l [a7]+,d4-d7/a4-a6
    rts
.endproc

;; Tells the mouse's place and buttons and the keys Shift, Control and Alternate: the AES's `graf_mkstate`.
;; In: a7 = the stack, with the return address and the addresses for four words
;; Uses: d0-d1, a0-a2
.proc ReadMouseState
    lea [MouseStateWords,pc],a0
    lea [4,a7],a1
    moveq #3,d0
    TellNext:
    movea.l [a0]+,a2
    move.w [a2],d1
    movea.l [a1]+,a2
    move.w d1,[a2]
    dbf d0,TellNext
    rts
.endproc

;; Where the four words are: the mouse's place, x and y, its buttons, and the keys.
MouseStateWords:
    Long GemMouseX
    Long GemMouseY
    Long GemButtons
    Long ShiftKeysNow
