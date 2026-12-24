; retrocore: style=strict
;; TOS: THE CONTOUR FILL
;;
;; Fills an area of the screen whose border is known by its color. The fill goes from line to line by pieces: a run of
;; pixels that can be reached. The pieces whose neighbors are still to be looked at wait in <FillQueue>. <AskPixel>
;; tells a single pixel's color. Tos.asm describes the system as a whole.

;; The VDI's function 103, `v_contourfill`: <FillContour>, which nothing ends early.
.proc FillContourCall
    link a6,#-4
    move.l #NeverAbort,[FillAbort]
    bsr FillContour
    unlk a6
    rts
.endproc

;; The line-A routine 15: fills an area with the pattern, from a pixel on.
;; In: PointInput = the address of the pixel's place; IntegerInput = that of the color of the area's border, or of a
;;   negative word to fill what has the pixel's own color; CurrentWorkstation = the color to fill with; WriteMode = how
;;   to draw, with the pattern from <PatternPlace> on; ClipLeft = the rectangle to draw in, with <ClipTop>, <ClipRight>
;;   and <ClipBottom>, which is always kept to; FillAbort = a routine that is called now and then, and ends the fill
;;   when it answers with anything but 0
;; Uses: d0-d6, a0-a5
.proc FillContour
    ; D7: the color to fill with.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [PointInput],a0
    move.w [a0],[SeekLeft]
    movea.l [PointInput],a0
    move.w [2,a0],[FillLine]
    move.w [SeekLeft],d0
    cmp.w [ClipLeft],d0
    blt.w Return
    move.w [SeekLeft],d0
    cmp.w [ClipRight],d0
    bgt.w Return
    move.w [FillLine],d0
    cmp.w [ClipTop],d0
    blt.w Return
    move.w [FillLine],d0
    cmp.w [ClipBottom],d0
    bgt.w Return
    movea.l [IntegerInput],a0
    move.w [a0],[FillLimit]
    move.w [DeviceColors],d0
    cmp.w [FillLimit],d0
    ble.w Return

    ; What ends a piece: another color than the pixel's, or the border's color.
    tst.w [FillLimit]
    bge UseBorder
    jsr [GetPixel]
    move.w d0,[FillLimit]
    move.w #1,[FillsOneColor]
    bra SetColors
    UseBorder:
    movea.w [FillLimit],a0
    adda.l a0,a0
    movea.l #ColorNumbers,a1
    move.w [0,a0,a1.l],d0
    movea.w [DevicePlanes],a1
    subq.w #1,a1
    adda.l a1,a1
    adda.l #PlaneMasks,a1
    move.w [a1],d1
    and.w d1,d0
    move.w d0,[FillLimit]
    clr.w [FillsOneColor]
    SetColors:
    movea.l [CurrentWorkstation],a0
    move.w [Workstation::FILL_COLOR,a0],d7
    move.w d7,d0
    and.w #1,d0
    move.w d0,[ColorBit0]
    move.w d7,d0
    and.w #2,d0
    move.w d0,[ColorBit1]
    move.w d7,d0
    and.w #4,d0
    move.w d0,[ColorBit2]
    move.w d7,d0
    and.w #8,d0
    move.w d0,[ColorBit3]
    clr.w [IsLastLine]

    ; The first piece: the pixel's own. It goes into the queue as one that comes from above, and is drawn when it is
    ; taken out.
    move.l #FillRight,[a7]
    move.l #FillLeft,-[a7]
    move.w [FillLine],-[a7]
    move.w [SeekLeft],-[a7]
    jsr [SeekEnds]
    addq.l #8,a7
    move.w d0,[NextIsNew]
    clr.w d0
    move.w d0,[FillFirst]
    move.w d0,[FillNext]
    move.w #3,[FillEnd]
    move.w [FillLine],d0
    or.w #COMES_FROM_ABOVE,d0
    move.w d0,[FillQueue]
    move.w [FillLeft],[FillQueueLeft]
    move.w [FillRight],[FillQueueRight]
    clr.w [FillStops]
    tst.w [NextIsNew]
    bne.w GetStep
    bra.w Return
    TakePiece:
    bra TestPlace

    ; The next piece from the queue. Its place becomes free, and is given back when it was the last.
    StepNext:
    addq.w #3,[FillNext]
    move.w [FillNext],d0
    cmp.w [FillEnd],d0
    bne TestPlace
    move.w [FillFirst],[FillNext]
    TestPlace:
    movea.w [FillNext],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    cmpi.w #QUEUE_FREE,[a0]
    beq StepNext
    movea.w [FillNext],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    move.w [a0],[FillLine]
    movea.w [FillNext],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    move.w #QUEUE_FREE,[a0]
    addq.w #1,[FillNext]
    movea.w [FillNext],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    move.w [a0],[FillLeft]
    addq.w #1,[FillNext]
    movea.w [FillNext],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    move.w [a0],[FillRight]
    addq.w #1,[FillNext]
    move.w [FillNext],d0
    cmp.w [FillEnd],d0
    bne DrawPiece
    bsr.w TrimQueue
    DrawPiece:
    tst.w [FillStops]
    bne.w Return

    ; The piece is drawn when its turn comes.
    move.w [FillLine],[a7]
    andi.w #~COMES_FROM_ABOVE & $FFFF,[a7]
    move.w [FillRight],-[a7]
    move.w [FillLeft],-[a7]
    jsr [FillRow]
    addq.l #4,a7

    ; What touches it on the next line, away from where it comes from: the first piece from its left end on.
    GetStep:
    move.w [FillLine],d0
    and.w #COMES_FROM_ABOVE,d0
    beq GoUp
    moveq #1,d0
    bra SetStep
    GoUp:
    moveq #-1,d0
    SetStep:
    move.w d0,[FillStep]
    move.l #NextWasQueued,[a7]
    move.l #NextRight,-[a7]
    move.l #NextLeft,-[a7]
    move.w [FillLine],-[a7]
    move.w [FillStep],d0
    add.w d0,[a7]
    move.w [FillLeft],-[a7]
    bsr.w LookAt
    DropFewArguments $C
    move.w d0,[NextIsNew]

    ; At the left, that piece may reach further than this one. Then what is behind it is to be looked at too: back on
    ; this one's line, from this one's left end to that piece's, and so on, by turns, as long as the pieces reach
    ; further.
    move.w [FillStep],[LeftStep]
    move.w [NextIsNew],[LeftIsNew]
    move.w [NextWasQueued],[LeftWasQueued]
    move.w [FillLine],[LeftLine]
    bra.w TestLeft
    LookBackLeft:
    move.w [FillLeft],[SeekLeft]
    bra TestBackLeft
    NextBackLeft:
    move.l #LeftWasQueued,[a7]
    move.l #SeekRight,-[a7]
    move.l #SeekLeft,-[a7]
    move.w [LeftLine],d0
    move.w #COMES_FROM_ABOVE,d1
    eor.w d1,d0
    move.w d0,-[a7]
    subq.w #1,[SeekLeft]
    move.w [SeekLeft],-[a7]
    bsr.w LookAt
    DropFewArguments $C
    move.w d0,[LeftIsNew]
    TestBackLeft:
    move.w [SeekLeft],d0
    cmp.w [NextLeft],d0
    bgt NextBackLeft
    move.w [NextLeft],[FillLeft]
    move.w [NextLeft],d0
    subq.w #1,d0
    cmp.w [SeekLeft],d0
    ble TestLeft
    tst.w [LeftIsNew]
    bne TurnLeft
    tst.w [LeftWasQueued]
    beq TestLeft
    TurnLeft:
    move.w [SeekLeft],[NextLeft]
    move.w [LeftStep],d0
    add.w d0,[LeftLine]
    move.w [LeftStep],d0
    neg.w d0
    move.w d0,[LeftStep]
    eori.w #COMES_FROM_ABOVE,[LeftLine]
    TestLeft:
    move.w [FillLeft],d0
    subq.w #1,d0
    cmp.w [NextLeft],d0
    ble LookAhead
    tst.w [LeftIsNew]
    bne.w LookBackLeft
    tst.w [LeftWasQueued]
    bne.w LookBackLeft

    ; The other pieces that touch it on the next line, up to its right end.
    LookAhead:
    bra TestAhead
    NextAhead:
    move.l #NextWasQueued,[a7]
    move.l #NextRight,-[a7]
    move.l #SeekLeft,-[a7]
    move.w [FillLine],-[a7]
    move.w [FillStep],d0
    add.w d0,[a7]
    addq.w #1,[NextRight]
    move.w [NextRight],-[a7]
    bsr.w LookAt
    DropFewArguments $C
    move.w d0,[NextIsNew]
    TestAhead:
    move.w [NextRight],d0
    cmp.w [FillRight],d0
    blt NextAhead
    bra.w TestRight

    ; At the right, the same as at the left.
    LookBackRight:
    move.w [FillRight],[SeekRight]
    bra TestBackRight
    NextBackRight:
    move.l #NextWasQueued,[a7]
    move.l #SeekRight,-[a7]
    move.l #SeekLeft,-[a7]
    move.w [FillLine],d0
    move.w #COMES_FROM_ABOVE,d1
    eor.w d1,d0
    move.w d0,-[a7]
    addq.w #1,[SeekRight]
    move.w [SeekRight],-[a7]
    bsr.w LookAt
    DropFewArguments $C
    move.w d0,[NextIsNew]
    TestBackRight:
    move.w [SeekRight],d0
    cmp.w [NextRight],d0
    blt NextBackRight
    move.w [NextRight],[FillRight]
    move.w [NextRight],d0
    addq.w #1,d0
    cmp.w [SeekRight],d0
    bge TestRight
    tst.w [NextIsNew]
    bne TurnRight
    tst.w [NextWasQueued]
    beq TestRight
    TurnRight:
    move.w [SeekRight],[NextRight]
    move.w [FillStep],d0
    add.w d0,[FillLine]
    move.w [FillStep],d0
    neg.w d0
    move.w d0,[FillStep]
    eori.w #COMES_FROM_ABOVE,[FillLine]
    TestRight:
    move.w [FillRight],d0
    addq.w #1,d0
    cmp.w [NextRight],d0
    bge TestQueue
    tst.w [NextIsNew]
    bne.w LookBackRight
    tst.w [NextWasQueued]
    bne.w LookBackRight
    TestQueue:
    move.w [FillEnd],d0
    cmp.w [FillFirst],d0
    bne.w TakePiece
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; Takes the free places from the queue's end, and goes back to its start when <FillNext> is at the end. Then it asks
;; <FillAbort> whether to go on.
;; Uses: d0, a0
.proc TrimQueue
    link a6,#-4
    bra TestLast
    DropPlace:
    subq.w #3,[FillEnd]
    TestLast:
    movea.w [FillEnd],a0
    subq.w #3,a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    cmpi.w #QUEUE_FREE,[a0]
    bne TestNext
    move.w [FillEnd],d0
    cmp.w [FillFirst],d0
    bgt DropPlace
    TestNext:
    move.w [FillNext],d0
    cmp.w [FillEnd],d0
    blt Return
    move.w [FillFirst],[FillNext]
    movea.l [FillAbort],a0
    jsr [a0]
    move.w d0,[FillStops]
    Return:
    unlk a6
    rts
.endproc

;; Finds the piece at a pixel and puts it into the queue, unless it is waiting there for the way back: then nothing is
;; left to do from either side, and it is drawn and taken out.
;; In: a7 = the stack, with the return address, the pixel's column and its line with <COMES_FROM_ABOVE> or without it,
;;   words, and the addresses of words for the piece's first column, its last, and whether it was in the queue
;; Out: d0 = 1 when the piece is new in the queue, or else 0
;; Uses: d1-d7, a0-a5
.proc LookAt
    .enum Frame
        COLUMN = 8
        LINE = $A
        LEFT_PLACE = $C
        RIGHT_PLACE = $10
        WAS_QUEUED_PLACE = $14
    .endenum
    link a6,#-4
    movea.l [Frame::WAS_QUEUED_PLACE,a6],a0
    clr.w [a0]
    tst.w [FillStops]
    beq Seek
    clr.w d0
    bra.w Return

    ; No piece when the pixel isn't one to fill.
    Seek:
    move.l [Frame::RIGHT_PLACE,a6],[a7]
    move.l [Frame::LEFT_PLACE,a6],-[a7]
    move.w [Frame::LINE,a6],-[a7]
    andi.w #~COMES_FROM_ABOVE & $FFFF,[a7]
    move.w [Frame::COLUMN,a6],-[a7]
    jsr [SeekEnds]
    addq.l #8,a7
    tst.w d0
    beq.w HasNone

    ; The same piece with the other direction, and the first free place on the way.
    move.w [FillFirst],[FillSlot]
    move.w #QUEUE_FREE,[FillFree]
    bra.w TestSlots
    TestSlot:
    movea.w [FillSlot],a0
    addq.w #1,a0
    adda.l a0,a0
    movea.l #FillQueue,a1
    move.w [0,a0,a1.l],d0
    movea.l [Frame::LEFT_PLACE,a6],a1
    move.w [a1],d1
    cmp.w d1,d0
    bne.w TestFree
    movea.w [FillSlot],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    cmpi.w #QUEUE_FREE,[a0]
    beq TestFree
    movea.w [FillSlot],a0
    adda.l a0,a0
    movea.l #FillQueue,a1
    move.w [0,a0,a1.l],d0
    move.w #COMES_FROM_ABOVE,d1
    eor.w d1,d0
    cmp.w [Frame::LINE,a6],d0
    bne TestFree
    move.w [Frame::LINE,a6],[a7]
    andi.w #~COMES_FROM_ABOVE & $FFFF,[a7]
    movea.l [Frame::RIGHT_PLACE,a6],a0
    move.w [a0],-[a7]
    movea.l [Frame::LEFT_PLACE,a6],a0
    move.w [a0],-[a7]
    jsr [FillRow]
    addq.l #4,a7
    movea.w [FillSlot],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    move.w #QUEUE_FREE,[a0]
    move.w [FillSlot],d0
    addq.w #3,d0
    cmp.w [FillEnd],d0
    bne SetWasQueued
    bsr.w TrimQueue
    SetWasQueued:
    movea.l [Frame::WAS_QUEUED_PLACE,a6],a0
    move.w #1,[a0]
    clr.w d0
    bra.w Return
    TestFree:
    movea.w [FillSlot],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    cmpi.w #QUEUE_FREE,[a0]
    bne StepSlot
    cmpi.w #QUEUE_FREE,[FillFree]
    bne StepSlot
    move.w [FillSlot],[FillFree]
    StepSlot:
    addq.w #3,[FillSlot]
    TestSlots:
    move.w [FillSlot],d0
    cmp.w [FillEnd],d0
    blt.w TestSlot

    ; A place at the end when none is free. A full queue ends the fill.
    cmpi.w #QUEUE_FREE,[FillFree]
    bne UseFree
    addq.w #3,[FillEnd]
    move.w [FillEnd],d0
    cmp.w #QUEUE_WORDS,d0
    ble HasPlace
    move.w #1,[FillStops]
    movea.l [Frame::WAS_QUEUED_PLACE,a6],a0
    clr.w [a0]
    clr.w d0
    bra Return
    HasPlace:
    bra SetPiece
    UseFree:
    move.w [FillFree],[FillSlot]

    ; The piece goes into the queue.
    SetPiece:
    movea.w [FillSlot],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    move.w [Frame::LINE,a6],[a0]
    addq.w #1,[FillSlot]
    movea.w [FillSlot],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    movea.l [Frame::LEFT_PLACE,a6],a1
    move.w [a1],[a0]
    addq.w #1,[FillSlot]
    movea.w [FillSlot],a0
    adda.l a0,a0
    adda.l #FillQueue,a0
    movea.l [Frame::RIGHT_PLACE,a6],a1
    move.w [a1],[a0]
    moveq #1,d0
    bra Return
    bra Return
    HasNone:
    clr.w d0
    Return:
    unlk a6
    rts
.endproc

;; The VDI's function 105, `v_get_pixel`: answers with a pixel's bits on the screen, and with the number of its color.
.proc AskPixel
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    jsr [GetPixel]
    move.w d0,d7
    movea.l [IntegerOutput],a5
    move.w d7,[a5]+

    ; The color with all of the planes' bits is always the number 1, which the table has at its end.
    cmpi.w #1,[DevicePlanes]
    bne TestTwoPlanes
    tst.w d7
    bne UseLast
    TestTwoPlanes:
    cmpi.w #2,[DevicePlanes]
    bne Answer
    cmp.w #3,d7
    bne Answer
    UseLast:
    moveq #15,d7
    Answer:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ProgramColors,a0
    move.w [a0],[a5]
    movea.l [CallControl],a0
    move.w #2,[ControlArray::OUTPUT_WORDS,a0]
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc
