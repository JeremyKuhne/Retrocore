; retrocore: style=strict
;; TOS: THE VISIBLE PARTS OF WINDOWS
;;
;; Which parts of the windows can be seen: each window has a list of rectangles, <VisiblePiece>, that together are what
;; no higher window covers. <ChangeWindow> has them made anew, from the lowest window up. A new window gets a single
;; piece, and the pieces of all lower ones are cut around it.

.if TOS_VERSION < $104
;; Puts all the 80 records for the windows' parts, <GemMemory::PIECES>, into the list of the free ones.
.proc FreeAllPieces
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.l [FreePieces]
    clr.w d7
    bra TestIfDone
    FreeNext:
    move.w d7,d0
    muls #VisiblePiece::SIZE,d0
    add.l #GemData,d0
    movea.l d0,a0
    move.l [FreePieces],[GemMemory::PIECES,a0]
    move.w d7,d0
    muls #VisiblePiece::SIZE,d0
    add.l #GemData,d0
    add.l #GemMemory::PIECES,d0
    move.l d0,[FreePieces]
    addq.w #1,d7
    TestIfDone:
    cmp.w #PIECE_COUNT,d7
    blt FreeNext
    ReturnGem SAVED_D7
.endproc
.endif

;; Takes a <VisiblePiece> that isn't used.
;; Out: d0 = its address, or 0 when there is none
;; Uses: d1-d2, a0-a2
.proc TakePiece
    .enum Frame
        LOCALS = -8
        PIECE = -4
    .endenum
    link a6,#Frame::LOCALS
    move.l [FreePieces],[Frame::PIECE,a6]
    beq Return
    movea.l [FreePieces],a0
    move.l [a0],[FreePieces]
    Return:
    move.l [Frame::PIECE,a6],d0
    ReturnGem 0
.endproc

;; Makes the piece at one side of a window that covers a part of another piece. It doesn't look whether there is a free
;; <VisiblePiece>, and would write to the address 0.
;; In: a7 = the stack, with the return address, the side, a word, 0 above, 1 at the left, 2 at the right and 3 below,
;;   the covering window's place as a <VisiblePiece>, and the covered piece
;; Out: d0 = the new piece, whose next one is the covered one
;; Uses: d1-d2, a0-a2
.proc MakePiece
    .enum Frame
        SIDE = 8
        COVERING = $A
        COVERED = $E
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::COVERING,a6],a5
    movea.l [Frame::COVERED,a6],a4
    CallNearest TakePiece
    movea.l d0,a3
    move.l a4,[a3]
    move.w [VisiblePiece::AREA,a4],[VisiblePiece::AREA,a3]

    ; At the left and at the right it is as high as what both have in common.
    move.w [VisiblePiece::AREA + Rectangle::WIDTH,a4],[VisiblePiece::AREA + Rectangle::WIDTH,a3]
    move.w [VisiblePiece::AREA + Rectangle::Y,a5],[a7]
    move.w [VisiblePiece::AREA + Rectangle::Y,a4],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[VisiblePiece::AREA + Rectangle::Y,a3]
    move.w [VisiblePiece::AREA + Rectangle::Y,a5],[a7]
    move.w [VisiblePiece::AREA + Rectangle::HEIGHT,a5],d0
    add.w d0,[a7]
    move.w [VisiblePiece::AREA + Rectangle::Y,a4],-[a7]
    move.w [VisiblePiece::AREA + Rectangle::HEIGHT,a4],d0
    add.w d0,[a7]
    CallGem GetSmaller
    addq.l #2,a7
    sub.w [VisiblePiece::AREA + Rectangle::Y,a3],d0
    move.w d0,[VisiblePiece::AREA + Rectangle::HEIGHT,a3]
    move.w [Frame::SIDE,a6],d0
    bra ChooseSide
    Above:
    move.w [VisiblePiece::AREA + Rectangle::Y,a4],[VisiblePiece::AREA + Rectangle::Y,a3]
    move.w [VisiblePiece::AREA + Rectangle::Y,a5],d0
    sub.w [VisiblePiece::AREA + Rectangle::Y,a4],d0
    move.w d0,[VisiblePiece::AREA + Rectangle::HEIGHT,a3]
    bra Return
    AtLeft:
    move.w [VisiblePiece::AREA,a5],d0
    sub.w [VisiblePiece::AREA,a4],d0
    move.w d0,[VisiblePiece::AREA + Rectangle::WIDTH,a3]
    bra Return
    AtRight:
    move.w [VisiblePiece::AREA,a5],d0
    add.w [VisiblePiece::AREA + Rectangle::WIDTH,a5],d0
    move.w d0,[VisiblePiece::AREA,a3]
    move.w [VisiblePiece::AREA,a4],d0
    add.w [VisiblePiece::AREA + Rectangle::WIDTH,a4],d0
    move.w [VisiblePiece::AREA,a5],d1
    add.w [VisiblePiece::AREA + Rectangle::WIDTH,a5],d1
    sub.w d1,d0
    move.w d0,[VisiblePiece::AREA + Rectangle::WIDTH,a3]
    bra Return
    Below:
    move.w [VisiblePiece::AREA + Rectangle::Y,a5],d0
    add.w [VisiblePiece::AREA + Rectangle::HEIGHT,a5],d0
    move.w d0,[VisiblePiece::AREA + Rectangle::Y,a3]
    move.w [VisiblePiece::AREA + Rectangle::Y,a4],d0
    add.w [VisiblePiece::AREA + Rectangle::HEIGHT,a4],d0
    move.w [VisiblePiece::AREA + Rectangle::Y,a5],d1
    add.w [VisiblePiece::AREA + Rectangle::HEIGHT,a5],d1
    sub.w d1,d0
    move.w d0,[VisiblePiece::AREA + Rectangle::HEIGHT,a3]
    bra Return
    ChooseSide:
    tst.w d0
    beq Above
    cmp.w #1,d0
    beq AtLeft
    cmp.w #2,d0
    beq AtRight
    cmp.w #3,d0
    beq Below
    Return:
    move.l a3,d0
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Cuts a window's place out of a piece of a lower window: the piece is replaced by up to four around the place.
;; In: a7 = the stack, with the return address, the place as a <VisiblePiece>, the piece, and the piece before it, or
;;   the address where the list starts
;; Out: d0 = the last of the new pieces, or what the third argument has been when nothing of the piece is left, or 0
;;   when the two have nothing in common
;; Uses: d1-d2, a0-a2
.proc SplitPiece
    .enum Frame
        LOCALS = -8
        HAS_ABOVE = -8
        HAS_LEFT = -6
        HAS_RIGHT = -4
        HAS_BELOW = -2
        COVERING = 8
        PIECE = $C
        BEFORE = $10
    .endenum
    ; D7: the side.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::COVERING,a6],a5
    movea.l [Frame::PIECE,a6],a4
    movea.l [Frame::BEFORE,a6],a3
    move.w [VisiblePiece::AREA,a4],d0
    add.w [VisiblePiece::AREA + Rectangle::WIDTH,a4],d0
    cmp.w [VisiblePiece::AREA,a5],d0
    ble.w AnswerNo
    move.w [VisiblePiece::AREA,a5],d0
    add.w [VisiblePiece::AREA + Rectangle::WIDTH,a5],d0
    cmp.w [VisiblePiece::AREA,a4],d0
    ble.w AnswerNo
    move.w [VisiblePiece::AREA + Rectangle::Y,a4],d0
    add.w [VisiblePiece::AREA + Rectangle::HEIGHT,a4],d0
    cmp.w [VisiblePiece::AREA + Rectangle::Y,a5],d0
    ble.w AnswerNo
    move.w [VisiblePiece::AREA + Rectangle::Y,a5],d0
    add.w [VisiblePiece::AREA + Rectangle::HEIGHT,a5],d0
    cmp.w [VisiblePiece::AREA + Rectangle::Y,a4],d0
    ble.w AnswerNo

    ; On which sides something of the piece is left.
    move.w [VisiblePiece::AREA + Rectangle::Y,a5],d0
    cmp.w [VisiblePiece::AREA + Rectangle::Y,a4],d0
    bgt IsAbove
    clr.w d0
    bra KeepAbove
    IsAbove:
    moveq #1,d0
    KeepAbove:
    move.w d0,[Frame::HAS_ABOVE,a6]
    move.w [VisiblePiece::AREA,a5],d0
    cmp.w [VisiblePiece::AREA,a4],d0
    bgt IsAtLeft
    clr.w d0
    bra KeepLeft
    IsAtLeft:
    moveq #1,d0
    KeepLeft:
    move.w d0,[Frame::HAS_LEFT,a6]
    move.w [VisiblePiece::AREA,a5],d0
    add.w [VisiblePiece::AREA + Rectangle::WIDTH,a5],d0
    move.w [VisiblePiece::AREA,a4],d1
    add.w [VisiblePiece::AREA + Rectangle::WIDTH,a4],d1
    cmp.w d1,d0
    blt IsAtRight
    clr.w d0
    bra KeepRight
    IsAtRight:
    moveq #1,d0
    KeepRight:
    move.w d0,[Frame::HAS_RIGHT,a6]
    move.w [VisiblePiece::AREA + Rectangle::Y,a5],d0
    add.w [VisiblePiece::AREA + Rectangle::HEIGHT,a5],d0
    move.w [VisiblePiece::AREA + Rectangle::Y,a4],d1
    add.w [VisiblePiece::AREA + Rectangle::HEIGHT,a4],d1
    cmp.w d1,d0
    blt IsBelow
    clr.w d0
    bra KeepBelow
    IsBelow:
    moveq #1,d0
    KeepBelow:
    move.w d0,[Frame::HAS_BELOW,a6]
    clr.w d7
    bra TestIfMore
    TestSide:
    movea.w d7,a0
    adda.l a0,a0
    tst.w [-8,a6,a0.l]
    beq TryNext
    move.l a4,[a7]
    move.l a5,-[a7]
    move.w d7,-[a7]
    CallNear MakePiece
    addq.l #6,a7
    move.l d0,[a3]
    movea.l d0,a3
    TryNext:
    addq.w #1,d7
    TestIfMore:
    cmp.w #4,d7
    blt TestSide

    ; The piece itself isn't used any more.
    move.l [a4],[a3]
    move.l [FreePieces],[a4]
    move.l a4,[FreePieces]
    move.l a3,d0
    bra Return
    AnswerNo:
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Cuts <CoveringPiece> out of a window's visible pieces, and notes in the bit 1 of <WindowRecord::FLAGS> when that has
;; changed them. <VisitObjects> calls it for each window below another.
;; In: a7 = the stack, with the return address, the tree, and the window, a word
;; Uses: d0-d2, a0-a2
.proc CutPieces
    .enum Frame
        LOCALS = -4
        COVERING = -4
        TREE = 8
        WINDOW = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d0
    muls #WindowRecord::SIZE,d0
    movea.l d0,a5
    adda.l #GemData,a5
    adda.l #GemMemory::WINDOWS,a5
    move.l #CoveringPiece,[Frame::COVERING,a6]
    lea [WindowRecord::VISIBLE,a5],a3
    movea.l a3,a0
    movea.l [a0],a4
    bra TestIfMore
    TestPiece:
    move.l a3,[a7]
    move.l a4,-[a7]
    move.l [Frame::COVERING,a6],-[a7]
    CallNear SplitPiece
    addq.l #8,a7
    movea.l d0,a3
    move.l a3,d0
    beq KeepPiece
    ori.w #2,[a5]
    movea.l [a3],a4
    bra TestIfMore
    KeepPiece:
    movea.l a4,a3
    movea.l [a3],a4
    TestIfMore:
    move.l a4,d0
    bne TestPiece
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Gives a window its visible pieces anew: a single one for its whole place, which is cut out of those of all lower
;; windows. A window without a size gets none. <VisitObjects> calls it for each window from the lowest up.
;; In: a7 = the stack, with the return address, the tree, and the window, a word
;; Uses: d0-d2, a0-a2
.proc FindPieces
    .enum Frame
        LOCALS = -4
        PIECES = -4
        TREE = 8
        WINDOW = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d0
    muls #WindowRecord::SIZE,d0
    movea.l d0,a5
    adda.l #GemData,a5
    adda.l #GemMemory::WINDOWS,a5

    ; The old pieces are given back.
    move.l [WindowRecord::VISIBLE,a5],[Frame::PIECES,a6]
    tst.l [Frame::PIECES,a6]
    beq ClearPieces
    movea.l [Frame::PIECES,a6],a3
    bra TestIfLast
    TryNext:
    movea.l [a3],a3
    TestIfLast:
    tst.l [a3]
    bne TryNext
    move.l [FreePieces],[a3]
    move.l [Frame::PIECES,a6],[FreePieces]
    ClearPieces:
    clr.l [WindowRecord::VISIBLE,a5]
    andi.w #$FFFD,[a5]
    move.l #CoveringArea,[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    move.w #WindowPlace::WITH_SHADOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    tst.w [CoveringArea + Rectangle::WIDTH]
    beq Return
    tst.w [CoveringArea + Rectangle::HEIGHT]
    beq Return
    clr.l [CoveringPiece]
    move.w #8,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l #CutPieces,-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem VisitObjects, VisitObjects2
    DropFewArguments 16
    CallNear TakePiece
    movea.l d0,a4
    clr.l [a4]
    .if TOS_VERSION < $104
    move.l a4,[a7]
    addq.l #4,[a7]
    .else
    pea [VisiblePiece::AREA,a4]
    .endif
    move.w [Frame::WINDOW,a6],-[a7]
    move.w #WindowPlace::WITH_SHADOW,-[a7]
    CallGem GetWindowPlace
    .if TOS_VERSION < $104
    addq.l #4,a7
    .else
    addq.l #8,a7
    .endif
    move.l a4,[WindowRecord::VISIBLE,a5]
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
