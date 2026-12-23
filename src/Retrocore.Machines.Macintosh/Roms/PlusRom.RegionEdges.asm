; retrocore: style=strict
;; Macintosh Plus ROM: the lines, edges and points of QuickDraw's regions ($40C2C6-$40C8CB)
;;
;; This makes masks of a region's lines, combines two regions line by line, and makes a region of points. In a line, a
;; region is a row: the columns where it starts and stops, in pairs, and <REGION_END>.

;; How <CombineRegions> combines: what is in both regions.
COMBINE_SECT = 0

;; What is in the first one and not in the second.
COMBINE_DIFFERENCE = 2

;; What is in either.
COMBINE_UNION = 4

;; What is in one of them, but not in both.
COMBINE_XOR = 6

;; What is in the first one, with its sides moved.
COMBINE_INSET = 8

;; The frame and the parameters of <CombineRegions>, from A6.
.enum CombineFrame
    ;; Where the first region's row is at the start. The four rows change places.
    FIRST_ROW = -4
    ;; Where the second region's row is at the start.
    SECOND_ROW = -8
    ;; Where the last line's result is at the start.
    LAST_ROW = -12
    ;; Room for one more row, at the start.
    NEW_ROW = -16
    ;; Where the columns are in which the result changes from the last line.
    CHANGES = -20
    ;; The next line where the first region changes: a word.
    FIRST_LINE = -22
    ;; The next line where the second region changes: a word.
    SECOND_LINE = -24
    ;; The line that is being done: a word.
    LINE = -26
    ;; Where the next point goes.
    POINT = -30
    ;; Where there is no more room for points.
    ROOM_END = -34
    ;; Room for the data of two regions that are rectangles, for <GetRegionData>.
    RECTANGLES = -78
    ;; The routine that combines two rows.
    COMBINE = -82
    ;; Where the registers are.
    STACK = -86
    LOCALS = -86
    ;; Not 0 if the points' block can be made larger: a byte.
    CAN_GROW = 8
    ;; For <COMBINE_INSET>, how many columns to move the sides: a word.
    DISTANCE = 10
    ;; How to combine: a word.
    OPERATION = 12
    ;; How many bytes there are for the points: a word.
    ROOM = 14
    ;; A handle to the points.
    POINTS = 16
    ;; A handle to the second region, or what serves as one.
    SECOND = 20
    ;; A handle to the first region, or what serves as one.
    FIRST = 24
    ;; The result, how many points there are: a word.
    COUNT = 28
.endenum

;; The parameters of <SortPoints>, from A6.
.enum SortCall
    ;; How many points there are: a word.
    COUNT = 8
    ;; Where they are.
    POINTS = 10
.endenum

;; The parameters of <RemovePairs>, from A6.
.enum PairsCall
    ;; Where the number of points is, a word.
    COUNT = 8
    ;; Where they are.
    POINTS = 12
.endenum

;; The frame and the parameters of <PackRegion>, from A6.
.enum PackFrame
    ;; The rectangle around the region.
    BOX = -8
    LOCALS = -8
    ;; A handle to the region.
    REGION = 8
    ;; How many points there are: a word.
    COUNT = 12
    ;; A handle to them.
    POINTS = 14
.endenum

;; The least bytes that <CombineRegions> gives a row, for want of memory.
LEAST_ROW_BYTES = 40

;; What it gives one where the division for its share overflows.
LARGE_ROW_BYTES = 30000

;; The memory that it leaves between the stack and the heap.
ROW_STACK_LEFT = $0400

;; Starts a <RegionMask>, whose mask it puts on the stack, all clear.
;; In: d0 = the first column to have in it, a word, d1 = the column after the last, a word, d2 = the mask's first
;;   column, a word, a0 = the <Region>, a1 = where the <RegionMask> goes
;; Out: a7 = the mask, before what was on the stack
;; Keeps: d0, d2-d7, a1-a6
.proc StartRegionMask
    move.w d0,[RegionMask::LEFT,a1]
    move.w d1,[RegionMask::RIGHT,a1]
    move.w d2,[RegionMask::ORIGIN,a1]
    move.l a0,[a1]
    move.w #FIRST_LINE,[RegionMask::LINE,a1]
    move.w [Region::BOX,a0],[RegionMask::NEXT_LINE,a1]
    lea [RECTANGLE_REGION_BYTES,a0],a0
    move.l a0,[RegionMask::NEXT,a1]
    movea.l [a7]+,a0
    sub.w d2,d1
    lsr.w #5,d1
    move.w d1,[RegionMask::LONGS,a1]
    NextLong:
    clr.l -[a7]
    dbf d1,NextLong
    move.l a7,[RegionMask::MASK,a1]
    jmp [a0]
.endproc

;; Makes the mask for a line. For a line above those that the mask is for it starts again from the region's top.
;; In: d0 = the line, a word, a1 = the <RegionMask>
;; Out: d1 = 1 if the mask can have changed, or 0 if it can't, a word, zero = set for 0
;; Keeps: d0, d2-d7, a1-a7
.proc MaskRegionLine
    cmp.w [RegionMask::NEXT_LINE,a1],d0
    bge GoDown
    cmp.w [RegionMask::LINE,a1],d0
    blt Restart
    clr.w d1
    rts
    Restart:
    movea.l [RegionMask::MASK,a1],a0
    move.w [RegionMask::LONGS,a1],d1
    NextLong:
    clr.l [a0]+
    dbf d1,NextLong
    movea.l [a1],a0
    move.w [Region::BOX,a0],[RegionMask::NEXT_LINE,a1]
    move.w #FIRST_LINE,[RegionMask::LINE,a1]
    lea [RECTANGLE_REGION_BYTES,a0],a0
    move.l a0,[RegionMask::NEXT,a1]
    cmp.w [RegionMask::NEXT_LINE,a1],d0
    blt.w Changed
    GoDown:
    movem.l d0-d6/a2-a3,-[a7]
    move.w d0,d2
    movea.l [RegionMask::NEXT,a1],a2

    ; Each line has pairs of columns to invert the mask between.
    NextLine:
    move.w [a2]+,[RegionMask::LINE,a1]
    NextRun:
    move.w [a2]+,d3
    cmpi.w #REGION_END,d3
    beq LineDone
    move.w [a2]+,d4
    cmp.w [RegionMask::LEFT,a1],d4
    ble NextRun
    cmp.w [RegionMask::RIGHT,a1],d3
    bge NextRun
    cmp.w [RegionMask::LEFT,a1],d3
    bge HasStart
    move.w [RegionMask::LEFT,a1],d3
    HasStart:
    cmp.w [RegionMask::RIGHT,a1],d4
    ble HasEnd
    move.w [RegionMask::RIGHT,a1],d4
    HasEnd:
    sub.w [RegionMask::ORIGIN,a1],d3
    sub.w [RegionMask::ORIGIN,a1],d4
    lea [BitsBefore,pc],a0
    moveq #$0F,d0
    move.w d3,d5
    and.w d0,d5
    add.w d5,d5
    move.w [0,a0,d5.w],d5
    not.w d5
    move.w d4,d6
    and.w d0,d6
    add.w d6,d6
    move.w [0,a0,d6.w],d6
    lsr.w #4,d3
    movea.l [RegionMask::MASK,a1],a3
    adda.w d3,a3
    adda.w d3,a3
    lsr.w #4,d4
    sub.w d3,d4
    bgt ManyWords
    and.w d5,d6
    eor.w d6,[a3]
    bra NextRun
    ManyWords:
    eor.w d5,[a3]+
    bra CountWords
    NextLongOfRun:
    not.l [a3]+
    CountWords:
    subq.w #2,d4
    bgt NextLongOfRun
    blt LastWord
    not.w [a3]+
    LastWord:
    eor.w d6,[a3]
    bra NextRun
    LineDone:
    move.l a2,[RegionMask::NEXT,a1]
    move.w [a2],[RegionMask::NEXT_LINE,a1]
    cmp.w [RegionMask::NEXT_LINE,a1],d2
    bge.w NextLine
    movem.l [a7]+,d0-d6/a2-a3
    Changed:
    moveq #1,d1
    rts
.endproc

;; Combines two regions, line by line, and writes the points where the result changes, sorted, two for each edge.
;; In: 4(a7) = not 0 if their block can be made larger, or 0 to stop when it is full, a byte, 6(a7) = for
;;   <COMBINE_INSET> how many columns to move the sides in, a word, 8(a7) = how, <COMBINE_SECT> to <COMBINE_INSET>, a
;;   word, 10(a7) = how many bytes there are for the points, a word, 12(a7) = a handle to them, 16(a7) = a handle to the
;;   second region, 20(a7) = one to the first
;; Out: a7 = after the seven, (a7) = how many points there are, a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc CombineRegions
    link a6,#CombineFrame::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    move.l a7,[CombineFrame::STACK,a6]
    lea [CombineFrame::RECTANGLES,a6],a2
    lea [CombineFrame::FIRST,a6],a0
    bsr.w GetRegionData
    movea.l a0,a3
    lea [CombineFrame::SECOND,a6],a0
    bsr.w GetRegionData
    movea.l a0,a4
    lea [SectRows,pc],a0
    move.w [CombineFrame::OPERATION,a6],d0
    beq HasRoutine
    lea [DiffRows,pc],a0
    subq.w #2,d0
    beq HasRoutine
    lea [UnionRows,pc],a0
    subq.w #2,d0
    beq HasRoutine
    lea [XorRows,pc],a0
    subq.w #2,d0
    beq HasRoutine
    lea [InsetRow,pc],a0 ; <COMBINE_INSET>
    HasRoutine:
    move.l a0,[CombineFrame::COMBINE,a6]

    ; Five rows on the stack, with an equal share of the free memory each. It doesn't look if a row fits in that.
    move.l a7,d0
    sub.l [HeapEnd].w,d0
    subi.l #ROW_STACK_LEFT,d0
    cmpi.l #5 * LEAST_ROW_BYTES,d0
    bge Share
    move.w #LEAST_ROW_BYTES,d0
    bra MakeRows
    Share:
    divs #5,d0
    bvc HasShare
    move.w #LARGE_ROW_BYTES,d0
    HasShare:
    bclr #0,d0
    MakeRows:
    suba.w d0,a7
    move.l a7,[CombineFrame::FIRST_ROW,a6]
    suba.w d0,a7
    move.l a7,[CombineFrame::SECOND_ROW,a6]
    suba.w d0,a7
    move.l a7,[CombineFrame::LAST_ROW,a6]
    suba.w d0,a7
    move.l a7,[CombineFrame::NEW_ROW,a6]
    suba.w d0,a7
    move.l a7,[CombineFrame::CHANGES,a6]
    movea.l [CombineFrame::POINTS,a6],a0
    movea.l [a0],a0
    move.l a0,[CombineFrame::POINT,a6]
    andi.w #$FFF8,[CombineFrame::ROOM,a6] ; whole pairs of points
    adda.w [CombineFrame::ROOM,a6],a0
    move.l a0,[CombineFrame::ROOM_END,a6]

    ; All rows start empty: D4 is the first region's, D5 the second's, D6 the last line's and D7 the spare one. A3 and
    ; A4 are the regions' data.
    movea.l [CombineFrame::FIRST_ROW,a6],a0
    move.l a0,d4
    move.w #REGION_END,d0
    move.w d0,[a0]
    movea.l [CombineFrame::SECOND_ROW,a6],a0
    move.l a0,d5
    move.w d0,[a0]
    movea.l [CombineFrame::LAST_ROW,a6],a0
    move.l a0,d6
    move.w d0,[a0]
    movea.l [CombineFrame::NEW_ROW,a6],a0
    move.l a0,d7
    move.w [a3]+,[CombineFrame::FIRST_LINE,a6]
    move.w [a4]+,[CombineFrame::SECOND_LINE,a6]
    cmpi.w #COMBINE_INSET,[CombineFrame::OPERATION,a6]
    bne NextLine
    move.w d0,[CombineFrame::SECOND_LINE,a6] ; only the first region counts
    NextLine:
    move.w [CombineFrame::FIRST_LINE,a6],d0
    cmp.w [CombineFrame::SECOND_LINE,a6],d0
    beq SameLine
    bgt ChangeSecond
    bsr ChangeFirst
    bra CombineRows

    ; Takes the first region's changes in this line into its row.
    ChangeFirst:
    move.w [CombineFrame::FIRST_LINE,a6],[CombineFrame::LINE,a6]
    movea.l a3,a0
    movea.l d4,a1
    movea.l d7,a2
    jsr [XorRows,pc]
    movea.l a0,a3
    move.w [a3]+,[CombineFrame::FIRST_LINE,a6]
    exg d4,d7
    rts
    SameLine:
    cmpi.w #REGION_END,d0
    beq.w SetCount
    bsr ChangeFirst
    ChangeSecond:
    move.w [CombineFrame::SECOND_LINE,a6],[CombineFrame::LINE,a6]
    movea.l a4,a0
    movea.l d5,a1
    movea.l d7,a2
    jsr [XorRows,pc]
    movea.l a0,a4
    move.w [a4]+,[CombineFrame::SECOND_LINE,a6]
    exg d7,d5

    ; Combines the rows, and finds where that differs from the last line's.
    CombineRows:
    movea.l d4,a0
    movea.l d5,a1
    movea.l d7,a2
    move.w [CombineFrame::DISTANCE,a6],d2
    pea [RowsCombined,pc] ; the routine comes back to there
    move.l [CombineFrame::COMBINE,a6],-[a7]
    rts
    RowsCombined:
    movea.l d7,a0
    movea.l d6,a1
    movea.l [CombineFrame::CHANGES,a6],a2
    jsr [XorRows,pc]
    exg d7,d6

    ; Each difference is a point.
    movea.l [CombineFrame::CHANGES,a6],a0
    movea.l [CombineFrame::POINT,a6],a1
    movea.l [CombineFrame::ROOM_END,a6],a2
    move.l [CombineFrame::LINE,a6],d0
    bra CheckRoom
    NextPair:
    move.w [a0]+,d0
    move.l d0,[a1]+
    move.w [a0]+,d0
    move.l d0,[a1]+
    CheckRoom:
    cmpa.l a2,a1
    bcs HasRoom
    tst.b [CombineFrame::CAN_GROW,a6]
    beq.w FinishCombining

    ; The regions can move with the larger block, so the addresses become offsets for that.
    move.l a0,d1
    movea.l [CombineFrame::FIRST,a6],a0
    suba.l [a0],a3
    movea.l [CombineFrame::SECOND,a6],a0
    suba.l [a0],a4
    movea.l [CombineFrame::POINTS,a6],a0
    suba.l [a0],a1
    suba.l [a0],a2
    adda.w #EDGES_START_BYTES,a2
    movem.l d0-d2/a0-a2,-[a7]
    move.l a0,-[a7]
    move.w a2,-[a7]
    jsr [SetBlockSize,pc] ; the points
    movem.l [a7]+,d0-d2/a0-a2
    movea.l [CombineFrame::FIRST,a6],a0
    adda.l [a0],a3
    movea.l [CombineFrame::SECOND,a6],a0
    adda.l [a0],a4
    movea.l [CombineFrame::POINTS,a6],a0
    adda.l [a0],a1
    adda.l [a0],a2
    move.l a2,[CombineFrame::ROOM_END,a6]
    movea.l d1,a0
    HasRoom:
    cmpi.w #REGION_END,[a0]
    bne NextPair
    move.l a1,[CombineFrame::POINT,a6]
    bra.w NextLine
.endproc

;; Gets a region's data for <CombineRegions>. A rectangle gets some: its top and bottom, with the left and the right
;; side each.
;; In: a0 = where the handle to the region is, a2 = 22 bytes of room for that
;; Out: a0 = the data, a2 = after the room if that is used, and the handle is then one to it
;; Keeps: d1-d7, a3-a7
.proc GetRegionData
    movea.l [a0],a1
    movea.l [a1],a1
    cmpi.w #RECTANGLE_REGION_BYTES,[a1]
    bne HasData
    move.l a2,[a0]
    lea [-(RECTANGLE_REGION_BYTES - 4),a2],a0 ; the region's start, if its data is after this address
    move.l a0,[a2]+
    move.l [Region::BOX,a1],[a2]+
    move.w [Region::BOX + Rectangle::RIGHT,a1],[a2]+
    move.w #REGION_END,d0
    move.w d0,[a2]+
    move.w [Region::BOX + Rectangle::BOTTOM,a1],[a2]+
    move.w [Region::BOX + Rectangle::LEFT,a1],[a2]+
    move.w [Region::BOX + Rectangle::RIGHT,a1],[a2]+
    move.w d0,[a2]+
    move.w d0,[a2]+
    movea.l a0,a1
    HasData:
    lea [RECTANGLE_REGION_BYTES,a1],a0
    rts
.endproc

;; Ends <CombineRegions>.
FinishCombining:
    move.l a1,[CombineFrame::POINT,a6]
SetCount:
    move.l [CombineFrame::POINT,a6],d0
    movea.l [CombineFrame::POINTS,a6],a0
    sub.l [a0],d0
    lsr.w #2,d0
    move.w d0,[CombineFrame::COUNT,a6]
    movea.l [CombineFrame::STACK,a6],a7
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0014,a7
    jmp [a0]

;; Gets the row of what two rows have in common.
;; In: a0 = the first row, a1 = the second one, a2 = where the result goes
;; Keeps: d4-d7, a3-a7
SectRows:
    clr.w d2
    clr.w d3
    bra CombineRow

;; Gets the row of what is in the first row and not in the second.
;; In: a0 = the first row, a1 = the second one, a2 = where the result goes
;; Keeps: d4-d7, a3-a7
DiffRows:
    clr.w d2
    bra InvertSecond

;; Gets the row of what is in either of two rows.
;; In: a0 = the first row, a1 = the second one, a2 = where the result goes
;; Keeps: d4-d7, a3-a7
UnionRows:
    moveq #-1,d2

InvertSecond:
    moveq #-1,d3

;; Combines two rows.
;; In: d2 = 0 if the result is empty where the first row isn't, or -1 if it is the second row there, a word, d3 = the
;;   same for where the second row isn't, and the first one, a0 = the first row, a1 = the second one, a2 = where the
;;   result goes
;; Keeps: d4-d7, a3-a7
.proc CombineRow
    move.w [a0]+,d0
    move.w [a1]+,d1

    ; A side of one row counts if the other's word is -1 there, and a side that both have if both words are the same.
    NextColumn:
    cmp.w d1,d0
    blt FirstSide
    bgt SecondSide
    cmpi.w #REGION_END,d0
    beq Done
    cmp.w d3,d2
    bne SkipBoth
    move.w d0,[a2]+
    SkipBoth:
    move.w [a0]+,d0
    not.w d2
    move.w [a1]+,d1
    not.w d3
    bra NextColumn
    FirstSide:
    tst.w d3
    beq SkipFirst
    move.w d0,[a2]+
    SkipFirst:
    move.w [a0]+,d0
    not.w d2
    bra NextColumn
    SecondSide:
    tst.w d2
    beq SkipSecond
    move.w d1,[a2]+
    SkipSecond:
    move.w [a1]+,d1
    not.w d3
    bra NextColumn
    Done:
    move.w #REGION_END,[a2]+
    rts
.endproc

;; Moves the sides of a row in, or out if the distance is negative. What gets too narrow goes away, and what comes
;; together becomes one.
;; In: d2 = how many columns, a word, a0 = the row, a2 = where the result goes
;; Keeps: d2-d7, a3-a7
.proc InsetRow
    tst.w d2
    blt Outward
    NextNarrower:
    cmpi.w #REGION_END,[a0]
    beq Done
    move.w [a0]+,d0
    move.w [a0]+,d1
    add.w d2,d0
    sub.w d2,d1
    cmp.w d1,d0
    bge NextNarrower
    move.w d0,[a2]+
    move.w d1,[a2]+
    bra NextNarrower
    Outward:
    movea.w #FIRST_LINE,a1 ; before all columns
    bra CheckEnd
    NextWider:
    move.w [a0]+,d0
    move.w [a0]+,d1
    add.w d2,d0
    sub.w d2,d1
    cmp.w a1,d0
    bgt Apart
    subq.w #2,a2
    bra SetEnd
    Apart:
    move.w d0,[a2]+
    SetEnd:
    move.w d1,[a2]+
    movea.w d1,a1
    CheckEnd:
    cmpi.w #REGION_END,[a0]
    bne NextWider
    Done:
    move.w #REGION_END,[a2]+
    rts
.endproc

CheckRowsEnd:
    cmpi.w #REGION_END,d0
    beq InsetRow::Done

;; Gets the row of what is in one of two rows, but not in both. It also takes the columns where a line changes into a
;; row.
;; In: a0 = the first row, a1 = the second one, a2 = where the result goes
;; Out: a0 = after the first row
;; Keeps: d2-d7, a3-a7
.proc XorRows
    move.w [a0]+,d0
    move.w [a1]+,d1
    NextColumn:
    cmp.w d1,d0
    beq CheckRowsEnd
    blt FromFirst
    move.w d1,[a2]+
    move.w [a1]+,d1
    bra NextColumn
    FromFirst:
    move.w d0,[a2]+
    move.w [a0]+,d0
    bra NextColumn
.endproc

;; Sorts points by line, and those of a line by column. It splits them by the one in the middle, and does each part
;; again.
;; In: 4(a7) = how many there are, a word, 6(a7) = where they are
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc SortPoints
    link a6,#0
    movem.l d3-d4/a2-a4,-[a7]
    movea.l [SortCall::POINTS,a6],a3
    move.w a3,d3 ; the middle's address is a multiple of 4 further than the first one's
    andi.w #3,d3
    clr.l d0
    move.w [SortCall::COUNT,a6],d0
    ble Done
    lsl.l #2,d0
    movea.l a3,a4
    adda.l d0,a4
    subq.w #4,a4
    move.l a7,d4
    movem.l a3-a4,-[a7]
    NextPart:
    movem.l [a7]+,a3-a4

    ; A3 and A4 are the part's first point and last one, and A1 and A2 go from there to each other. D2 and D1 are the
    ; middle one's line and column.
    Split:
    movea.l a3,a1
    movea.l a4,a2
    move.l a3,d0
    add.l a4,d0
    roxr.l #1,d0
    andi.w #$FFFC,d0
    or.w d3,d0
    movea.l d0,a0
    move.w [2,a0],d1
    move.w [a0],d2
    FindUp:
    bra CheckUp
    NextUp:
    addq.w #4,a1
    CheckUp:
    cmp.w [a1],d2
    bgt NextUp
    blt FindDown
    cmp.w [2,a1],d1
    bgt NextUp
    FindDown:
    bra CheckDown
    NextDown:
    subq.w #4,a2
    CheckDown:
    cmp.w [a2],d2
    blt NextDown
    bgt Swap
    cmp.w [2,a2],d1
    blt NextDown
    Swap:
    cmpa.l a2,a1
    bgt CheckMet
    move.l [a1],d0
    move.l [a2],[a1]
    move.l d0,[a2]
    addq.w #4,a1
    subq.w #4,a2
    CheckMet:
    cmpa.l a2,a1
    bls FindUp
    cmpa.l a4,a1
    bcc DoLower
    movem.l a1/a4,-[a7] ; the upper part waits on the stack
    DoLower:
    movea.l a2,a4
    cmpa.l a4,a3
    bcs Split
    cmpa.l d4,a7
    bne NextPart
    Done:
    movem.l [a7]+,d3-d4/a2-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Removes each two points that are the same from sorted ones, as they change nothing.
;; In: 4(a7) = where the number of points is, a word, 8(a7) = where they are
;; Out: a7 = after the two
;; Keeps: d0-d7, a1-a6
.proc RemovePairs
    link a6,#0
    movem.l d0-d7/a1-a5,-[a7]
    movea.l [PairsCall::COUNT,a6],a0
    move.w [a0],d0
    ble.w Done
    movea.l [PairsCall::POINTS,a6],a1
    movea.l a1,a3
    ext.l d0
    lsl.l #2,d0
    adda.l d0,a3
    subq.w #4,a3
    move.l a1,d5
    movea.l a1,a2
    bra CheckEnd
    SkipPair:
    addq.w #4,a1
    bra CheckEnd
    NextPoint:
    move.l [a1]+,d0
    cmp.l [a1],d0
    beq SkipPair
    move.l d0,[a2]+
    CheckEnd:
    cmpa.l a3,a1
    blt NextPoint
    bgt SetCount
    move.l [a1]+,[a2]+
    SetCount:
    move.l a2,d0
    sub.l d5,d0
    lsr.w #2,d0
    movea.l [PairsCall::COUNT,a6],a0
    move.w d0,[a0]
    Done:
    movem.l [a7]+,d0-d7/a1-a5
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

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

;; Adds a region to the edges of another, as <AddLineEdges> does for a line. Of one that is a rectangle it only adds the
;; top left and the bottom right corner, a mistake, as <PackRegion> needs all four.
;; In: 4(a7) = where the edges' room in bytes is, a word, 8(a7) = where the number of bytes used is, a word, 12(a7) = a
;; handle to the edges, 16(a7) = a handle to the region
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
.proc AddRegionEdges
    link a6,#0
    movem.l d7/a2-a4,-[a7]
    movea.l [RectangleEdgesCall::EDGES,a6],a4
    movea.l [RectangleEdgesCall::SHAPE,a6],a3
    movea.l [RectangleEdgesCall::BYTES,a6],a2
    movea.l [a3],a0
    move.w [a0],d7
    add.w d7,d7
    add.w [a2],d7
    movea.l [RectangleEdgesCall::ROOM,a6],a1
    cmp.w [a1],d7
    ble HasRoom
    addi.w #EDGES_START_BYTES,d7
    move.w d7,[a1]
    move.l a4,-[a7]
    move.w d7,-[a7]
    jsr [SetBlockSize,pc]
    movea.l [a3],a0
    movea.l [RectangleEdgesCall::BYTES,a6],a2
    HasRoom:
    movea.l [a4],a1
    adda.w [a2],a1
    cmpi.w #$000A,[a0]
    bne NotRectangle
    addq.w #2,a0
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    bra SetBytes
    NotRectangle:
    lea [RECTANGLE_REGION_BYTES,a0],a0
    NextLine:
    move.l [a0]+,d7
    NextPair:
    move.l d7,[a1]+
    move.w [a0]+,d7
    move.l d7,[a1]+
    move.w [a0]+,d7
    cmpi.w #REGION_END,d7
    bne NextPair
    cmpi.w #REGION_END,[a0]
    bne NextLine
    SetBytes:
    suba.l [a4],a1
    move.w a1,[a2]
    movem.l [a7]+,d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0010,a7
    jmp [a0]
.endproc
