; retrocore: style=strict
;; Macintosh Plus and SE ROMs: making a region of its edges ($40C78E-$40C855 and $416F80-$417047)

;; Makes a region of sorted points, two for each edge.
;; In: 4(a7) = a handle to the region, 8(a7) = how many points there are, a word, 10(a7) = a handle to them
;; Out: a7 = after the three
;; Keeps: d0-d7, a1-a6
.proc PackRegion
    link a6,#PackFrame::LOCALS
    movem.l d0-d7/a1-a4,-[a7]
    movea.l [PackFrame::POINTS,a6],a4
    movea.l [PackFrame::REGION,a6],a3
    move.w [PackFrame::COUNT,a6],d6
    movea.l [a3],a1
    move.w [a1],d5
    movea.l [a4],a0
    moveq #RECTANGLE_REGION_BYTES,d7
    clr.l [PackFrame::BOX,a6]
    clr.l [PackFrame::BOX + Rectangle::BOTTOM,a6]
    cmpi.w #4,d6
    bgt NotRectangle
    blt SetBox ; less than a rectangle is nothing
    move.l [a0],[PackFrame::BOX,a6]
    move.l [3 * POINT_BYTES,a0],[PackFrame::BOX + Rectangle::BOTTOM,a6]
    bra SetBox

    ; The rectangle around them: the first line and the last, and the first and the last column of all.
    NotRectangle:
    move.w [a0],[PackFrame::BOX,a6]
    move.w [2,a0],d1
    move.w d1,d2
    move.w d6,d3
    NextPoint:
    subq.w #1,d3
    blt HasBox
    move.l [a0]+,d0
    cmp.w d1,d0
    bge CheckRight
    move.w d0,d1
    bra NextPoint
    CheckRight:
    cmp.w d2,d0
    ble NextPoint
    move.w d0,d2
    bra NextPoint
    HasBox:
    move.w d1,[PackFrame::BOX + Rectangle::LEFT,a6]
    move.w d2,[PackFrame::BOX + Rectangle::RIGHT,a6]
    move.w [-4,a0],[PackFrame::BOX + Rectangle::BOTTOM,a6]

    ; The room for the rectangle, the columns and as many lines and ends, which is always enough.
    moveq #3,d5
    add.w d6,d5
    lsl.w #2,d5
    move.l a3,-[a7]
    move.w d5,-[a7]
    jsr [SetBlockSize,pc]
    movea.l [a4],a0
    movea.l [a3],a1
    adda.w d7,a1
    subq.w #1,d6
    move.w [a0]+,d0
    move.w #REGION_END,d1
    bra SetLine
    NextColumn:
    cmp.w [a0]+,d0
    beq SetColumn
    move.w d1,[a1]+
    move.w [-2,a0],d0
    SetLine:
    move.w d0,[a1]+
    SetColumn:
    move.w [a0]+,[a1]+
    dbf d6,NextColumn
    move.w d1,[a1]+
    move.w d1,[a1]+
    movea.l [a3],a0
    suba.l a0,a1
    move.w a1,d7
    SetBox:
    movea.l [a3],a0
    move.w d7,[a0]+
    move.l [PackFrame::BOX,a6],[a0]+
    move.l [PackFrame::BOX + Rectangle::BOTTOM,a6],[a0]+
    cmp.w d7,d5
    beq Done
    move.l a3,-[a7]
    move.w d7,-[a7]
    jsr [SetBlockSize,pc]
    Done:
    movem.l [a7]+,d0-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000A,a7
    jmp [a0]
.endproc
