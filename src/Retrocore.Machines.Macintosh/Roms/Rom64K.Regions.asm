; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's regions ($408D18-$409449)
;;
;; A <Region> has a rectangle around it, and unless it is one, the columns where each line differs from the one before.
;; To make one from lines and shapes, those leave points, the ends of its edges, which are sorted and packed. Two
;; regions are combined line by line (<CombineRegions>). *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls.

;; How many bytes new edges have.
EDGES_START_BYTES = 256

;; The parameters of <CopyRgn>, from A6.
.enum CopyCall
    ;; A handle to the region to write.
    TO = 8
    ;; A handle to the one to copy.
    FROM = 12
.endenum

;; The parameters of <SetRectRgn>, from A6.
.enum SetRegionCall
    ;; The bottom and the right side, two words.
    BOTTOM_RIGHT = 8
    ;; The top and the left side, two words.
    TOP_LEFT = 12
    ;; A handle to the region.
    REGION = 16
.endenum

;; The parameters of <InsetRgn>, from A6.
.enum InsetCall
    ;; How many lines, and how many columns, two words.
    DISTANCES = 8
    ;; A handle to the region.
    REGION = 12
.endenum

;; The frame and the parameters of <CombineTwo>, from A6.
.enum TwoRegions
    ;; What the two rectangles have in common.
    BOX = -8
    LOCALS = -8
    ;; A handle to the region for the result.
    ANSWER = 8
    ;; A handle to the second region.
    SECOND = 12
    ;; A handle to the first region.
    FIRST = 16
.endenum

;; The frame and the parameters of <PtInRgn> and <RectInRgn>, from A6.
.enum InRegionCall
    ;; What the rectangle and the region's have in common.
    BOX = -8
    ;; Where the registers are.
    STACK = -12
    ;; A <RegionMask> of the region.
    MASK = -36
    LOCALS = -36
    ;; A handle to the region.
    REGION = 8
    ;; The point, or the rectangle's address.
    WHAT = 12
    ;; What the trap returns, a byte.
    INSIDE = 16
.endenum

;; The frame and the parameters of <TrimRectangle>, from A6.
.enum TrimFrame
    ;; Room for six points, of which a rectangle needs four.
    POINTS = -24
    ;; Its address, which serves as a handle to it.
    POINTS_ADDRESS = -28
    ;; The rectangle as a <Region>.
    BOX = -38
    ;; Its address, which serves as a handle to it.
    BOX_ADDRESS = -42
    LOCALS = -42
    ;; The rectangle.
    RECTANGLE = 8
    ;; A handle to the region.
    REGION = 12
    ;; Not 0 if what they have in common is a rectangle: a byte.
    IS_RECTANGLE = 16
.endenum

;; The frame of <MapRgn>, from A6.
.enum MapFrame
    ;; The number of bytes that its edges use: a word.
    BYTES = -2
    ;; The edges' room in bytes: a word.
    ROOM = -4
    ;; How many points there are: a word.
    COUNT = -6
    LOCALS = -6
.endenum

;; Draws a region: the StdRgn trap. If a picture is kept, it goes in it, and if a region is open, the edges of one that
;; is framed go in that.
;; In: 4(a7) = a handle to the <Region>, 8(a7) = a <Verb>, a byte, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc StdRgn
    link a6,#0
    movem.l d6-d7/a2-a4,-[a7]
    move.b [ShapeCall::VERB,a6],d7
    jsr [KeepPort,pc]
    ble.w Draw
    move.b d7,-[a7]
    jsr [KeepVerb,pc]
    move.w #PictureCode::REGION,d0
    add.w d7,d0
    move.b d0,-[a7]
    jsr [KeepStackByte,pc]
    move.l [ShapeCall::RECTANGLE,a6],-[a7]
    jsr [KeepBlock,pc]
    Draw:
    move.l [ShapeCall::RECTANGLE,a6],-[a7]
    jsr [PushVerbPattern,pc]
    tst.b d7
    bne Fill
    tst.l [DrawingPort::REGION,a3]
    beq Frame
    move.l [ShapeCall::RECTANGLE,a6],-[a7]
    move.l [QuickDrawGlobals::EDGES,a4],-[a7]
    pea [QuickDrawGlobals::EDGE_BYTES,a4]
    pea [QuickDrawGlobals::EDGE_ROOM,a4]
    jsr [AddRegionEdges,pc]
    Frame:
    jsr [FrameRegion,pc]
    bra Done
    Fill:
    jsr [FillRegion,pc]
    Done:
    movem.l [a7]+,d6-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Has the port's own routine, or <StdRgn>, draw a region.
;; In: d0 = a <Verb>, a byte, 4(a7) = a handle to the <Region>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc CallRegionRoutine
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.b d0,-[a7]
    move.l a1,-[a7]
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    lea [StdRgn,pc],a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::REGION,a0],a0
    Call:
    jmp [a0]
.endproc

;; Draws around a region's inside with the pen: the FrameRgn trap.
;; In: 4(a7) = a handle to the <Region>
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc FrameRgn
    moveq #Verb::FRAME,d0
    jmp [CallRegionRoutine,pc]
.endproc

;; Fills a region with the pen's pattern and mode: the PaintRgn trap.
;; In: 4(a7) = a handle to the <Region>
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc PaintRgn
    moveq #Verb::PAINT,d0
    jmp [CallRegionRoutine,pc]
.endproc

;; Fills a region with the background's pattern: the EraseRgn trap.
;; In: 4(a7) = a handle to the <Region>
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc EraseRgn
    moveq #Verb::ERASE,d0
    jmp [CallRegionRoutine,pc]
.endproc

;; Inverts a region: the InverRgn trap.
;; In: 4(a7) = a handle to the <Region>
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc InverRgn
    moveq #Verb::INVERT,d0
    jmp [CallRegionRoutine,pc]
.endproc

;; Fills a region with a pattern: the FillRgn trap.
;; In: 4(a7) = the pattern's address, 8(a7) = a handle to the <Region>
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
FillRgn:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::FILL_PATTERN,a0],a0
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    moveq #Verb::FILL,d0
    jmp [CallRegionRoutine,pc]

;; Draws a pattern in a region, unless the pen is hidden.
;; In: 4(a7) = the pattern's address, 8(a7) = the mode, a word, 10(a7) = a handle to the region, a5 = where the address
;;   of <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc FillRegion
    link a6,#0
    movea.l [a5],a0
    movea.l [a0],a0
    tst.w [DrawingPort::PEN_VISIBLE,a0]
    bmi Done
    pea [DrawingPort::BITS,a0]
    move.l [a7],-[a7]
    pea [DrawingPort::BITS + BitMap::BOUNDS,a0]
    move.l [a7],-[a7]
    move.w [FillCall::MODE,a6],-[a7]
    move.l [FillCall::PATTERN,a6],-[a7]
    move.l [DrawingPort::CLIP,a0],-[a7]
    move.l [DrawingPort::VISIBLE,a0],-[a7]
    move.l [FillCall::SHAPE,a6],-[a7]
    jsr [DrawImage,pc]
    Done:
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000A,a7
    jmp [a0]
.endproc

;; Draws around a region's inside with the pen, unless it is hidden: fills what a copy that is smaller by the pen's size
;; leaves.
;; In: 4(a7) = the pattern's address, 8(a7) = the mode, a word, 10(a7) = a handle to the region, a5 = where the address
;;   of <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc FrameRegion
    link a6,#0
    movem.l d7/a3-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a3
    tst.w [DrawingPort::PEN_VISIBLE,a3]
    bmi.w Done
    movea.l [FillCall::SHAPE,a6],a0
    movea.l [a0],a0
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    bne NotRectangle
    pea [Region::BOX,a0]
    jsr [FrameRectangle,pc]
    bra Done
    NotRectangle:
    clr.l -[a7]
    jsr [NewRgn,pc]
    move.l [a7]+,d7
    move.l [FillCall::SHAPE,a6],-[a7]
    move.l d7,-[a7]
    jsr [CopyRgn,pc]
    move.l d7,-[a7]
    move.l [DrawingPort::PEN_SIZE,a3],-[a7]
    jsr [InsetRgn,pc]
    move.l [FillCall::SHAPE,a6],-[a7]
    move.l d7,-[a7]
    move.l d7,-[a7]
    jsr [DiffRgn,pc]
    move.l d7,-[a7]
    move.w [FillCall::MODE,a6],-[a7]
    move.l [FillCall::PATTERN,a6],-[a7]
    jsr [FillRegion,pc]
    move.l d7,-[a7]
    jsr [DisposRgn,pc]
    Done:
    movem.l [a7]+,d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000A,a7
    jmp [a0]
.endproc

;; Makes an empty region: the NewRgn trap.
;; Out: (a7) = a handle to it, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc NewRgn
    movem.l d3/a2,-[a7]
    clr.l -[a7]
    move.w #RECTANGLE_REGION_BYTES,-[a7]
    jsr [NewBlock,pc]
    movea.l [a7]+,a0
    movem.l [a7]+,d3/a2
    move.l a0,[4,a7]
    movea.l [a0],a0
    move.w #RECTANGLE_REGION_BYTES,[a0]+
    clr.l [a0]+
    clr.l [a0]+
    rts
.endproc

;; Frees a region: the DisposRgn trap.
;; In: 4(a7) = a handle to it
;; Out: a7 = after the handle
;; Keeps: d1-d7, a2-a6
.proc DisposRgn
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    movem.l d3/a0/a2,-[a7]
    move.l a1,-[a7]
    jsr [DisposeBlock,pc]
    movem.l [a7]+,d3/a0/a2
    jmp [a0]
.endproc

;; Starts to keep the edges of lines and framed shapes, and hides the pen: the OpenRgn trap.
;; In: a5 = where the address of <QuickDrawGlobals> is
;; Keeps: d3-d7, a2-a6
.proc OpenRgn
    movem.l d3/a2-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a0
    move.l #1,[DrawingPort::REGION,a0]
    clr.w [QuickDrawGlobals::EDGE_BYTES,a4]
    clr.l -[a7]
    move.w #EDGES_START_BYTES,-[a7]
    move.w [a7],[QuickDrawGlobals::EDGE_ROOM,a4]
    jsr [NewBlock,pc]
    move.l [a7]+,[QuickDrawGlobals::EDGES,a4]
    jsr [HidePen,pc]
    movem.l [a7]+,d3/a2-a4
    rts
.endproc

;; Makes a region of the edges that were kept since <OpenRgn>, and shows the pen again: the CloseRgn trap. Does nothing
;; if no region is open.
;; In: 4(a7) = a handle to the region to write, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc CloseRgn
    link a6,#-2
    movem.l d3/a2-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a0
    tst.l [DrawingPort::REGION,a0]
    beq Done
    clr.l [DrawingPort::REGION,a0]
    jsr [ShowPen,pc]
    move.w [QuickDrawGlobals::EDGE_BYTES,a4],d0
    lsr.w #2,d0
    move.w d0,[-2,a6] ; how many points there are
    movea.l [QuickDrawGlobals::EDGES,a4],a3
    move.l [a3],-[a7]
    move.w d0,-[a7]
    jsr [SortPoints,pc]
    move.l [a3],-[a7]
    pea [-2,a6]
    jsr [RemovePairs,pc]
    move.l a3,-[a7]
    move.w [-2,a6],-[a7]
    move.l [8,a6],-[a7]
    jsr [PackRegion,pc]
    move.l a3,-[a7]
    jsr [DisposeBlock,pc]
    Done:
    movem.l [a7]+,d3/a2-a4
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc

;; Copies a region over another: the CopyRgn trap.
;; In: 4(a7) = a handle to the one to write, 8(a7) = a handle to the one to copy
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc CopyRgn
    link a6,#0
    movea.l [CopyCall::FROM,a6],a0
    movea.l [CopyCall::TO,a6],a1
    cmpa.l a0,a1
    beq Done
    movea.l [a0],a0
    movea.l [a1],a1
    move.w [a0],d0
    cmp.w [a1],d0
    beq SameSize
    movem.l d0/d3/a2,-[a7]
    move.l [CopyCall::TO,a6],-[a7]
    move.w d0,-[a7]
    jsr [SetBlockSize,pc]
    movem.l [a7]+,d0/d3/a2
    movea.l [CopyCall::FROM,a6],a0
    movea.l [CopyCall::TO,a6],a1
    movea.l [a0],a0
    movea.l [a1],a1
    SameSize:
    lsr.w #2,d0
    bcc CountLong
    move.w [a0]+,[a1]+
    bra CountLong
    NextLong:
    move.l [a0]+,[a1]+
    CountLong:
    dbf d0,NextLong
    Done:
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Makes a region empty: the SetEmptyRgn trap.
;; In: 4(a7) = a handle to it
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc SetEmptyRgn
    movea.l [a7]+,a0
    clr.l -[a7]
    clr.l -[a7]
    move.l a0,-[a7]
    jmp [SetRectRgn,pc]
.endproc

;; Makes a region a rectangle, or empty if that is: the SetRectRgn trap.
;; In: 4(a7) = its bottom, 6(a7) = its right side, 8(a7) = its top, 10(a7) = its left side, words, 12(a7) = a handle to
;;   the region
;; Out: a7 = after the five
;; Keeps: d3-d7, a2-a6
.proc SetRectRgn
    link a6,#0
    movem.l d3/a2,-[a7]
    movea.l [SetRegionCall::REGION,a6],a0
    movea.l [a0],a1
    cmpi.w #RECTANGLE_REGION_BYTES,[a1]
    beq HasSize
    move.l a0,-[a7]
    move.w #RECTANGLE_REGION_BYTES,-[a7]
    jsr [SetBlockSize,pc]
    movea.l [SetRegionCall::REGION,a6],a0
    movea.l [a0],a1
    move.w #RECTANGLE_REGION_BYTES,[a1]
    HasSize:
    move.l [SetRegionCall::TOP_LEFT,a6],[Region::BOX,a1]
    move.l [SetRegionCall::BOTTOM_RIGHT,a6],[Region::BOX + Rectangle::BOTTOM,a1]
    move.w [Region::BOX + Rectangle::LEFT,a1],d0
    cmp.w [Region::BOX + Rectangle::RIGHT,a1],d0
    bge Empty
    move.w [Region::BOX,a1],d0
    cmp.w [Region::BOX + Rectangle::BOTTOM,a1],d0
    blt Done
    Empty:
    clr.l [Region::BOX,a1]
    clr.l [Region::BOX + Rectangle::BOTTOM,a1]
    Done:
    movem.l [a7]+,d3/a2
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc

;; Makes a region a rectangle: the RectRgn trap.
;; In: 4(a7) = the rectangle, 8(a7) = a handle to the region
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc RectRgn
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l [a1]+,-[a7]
    move.l [a1]+,-[a7]
    move.l a0,-[a7]
    jmp [SetRectRgn,pc]
.endproc

;; Moves a region: the OfsetRgn trap.
;; In: 4(a7) = how far down, a word, 6(a7) = how far across, a word, 8(a7) = a handle to the region
;; Out: a7 = after the three
;; Keeps: d2-d7, a2-a6
.proc OfsetRgn
    movea.l [a7]+,a1
    move.w [a7]+,d1
    move.w [a7]+,d0
    movea.l [a7]+,a0
    movea.l [a0],a0
    addq.w #2,a0 ; its rectangle
    add.w d1,[a0]+
    add.w d0,[a0]+
    add.w d1,[a0]+
    add.w d0,[a0]+
    cmpi.w #RECTANGLE_REGION_BYTES,[-RECTANGLE_REGION_BYTES,a0]
    beq Return
    NextLine:
    add.w d1,[a0]+
    NextColumns:
    add.w d0,[a0]+
    add.w d0,[a0]+
    cmpi.w #REGION_END,[a0]
    bne NextColumns
    addq.w #2,a0
    cmpi.w #REGION_END,[a0]
    bne NextLine
    Return:
    jmp [a1]
.endproc

;; Makes a region smaller on all sides, or larger: the InsetRgn trap.
;; In: 4(a7) = by how many lines at the top and the bottom, a word, 6(a7) = by how many columns at the left and the
;;   right, a word, 8(a7) = a handle to the region
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc InsetRgn
    link a6,#0
    movem.l d3-d7/a2-a4,-[a7]
    move.l [InsetCall::DISTANCES,a6],d6
    beq.w Done
    movea.l [InsetCall::REGION,a6],a4
    movea.l [a4],a3
    move.w [a3]+,d7
    cmpi.w #RECTANGLE_REGION_BYTES,d7
    bne NotRectangle
    move.l a3,-[a7]
    move.l d6,-[a7]
    jsr [InsetRect,pc]
    move.w [Rectangle::LEFT,a3],d0
    cmp.w [Rectangle::RIGHT,a3],d0
    bge NoneLeft
    move.w [a3],d0
    cmp.w [Rectangle::BOTTOM,a3],d0
    blt.w Done
    NoneLeft:
    clr.l [a3]+
    clr.l [a3]+
    bra.w Done

    ; Each turn moves the sides in the lines, and then makes the lines columns and the columns lines, so the second one
    ; moves the tops and bottoms, and turns the region back.
    NotRectangle:
    add.w d7,d7
    clr.l -[a7]
    move.w d7,-[a7]
    jsr [NewBlock,pc]
    movea.l [a7]+,a3
    bsr MoveSides
    swap d6
    bsr MoveSides
    bra.w FreePoints
    MoveSides:
    clr.w -[a7]
    move.l a4,-[a7]
    move.l a4,-[a7]
    move.l a3,-[a7]
    move.w d7,-[a7]
    move.w #COMBINE_INSET,-[a7]
    move.w d6,-[a7]
    st -[a7]
    jsr [CombineRegions,pc]
    move.w [a7]+,d5
    movea.l [a3],a0
    move.w d5,d1
    bra CountPoint
    NextPoint:
    move.l [a0],d0
    swap d0
    move.l d0,[a0]+
    CountPoint:
    dbf d1,NextPoint
    move.l [a3],-[a7]
    move.w d5,-[a7]
    jsr [SortPoints,pc]
    move.l a3,-[a7]
    move.w d5,-[a7]
    move.l a4,-[a7]
    jsr [PackRegion,pc]
    rts
    FreePoints:
    move.l a3,-[a7]
    jsr [DisposeBlock,pc]
    Done:
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Finds if a region has no points: the EmptyRgn trap.
;; In: 4(a7) = a handle to it
;; Out: a7 = after the handle, (a7) = 1 if it has none, or 0, a byte
;; Keeps: d2-d7, a2-a6
.proc EmptyRgn
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    movea.l [a1],a1
    pea [Region::BOX,a1]
    move.l a0,-[a7]
    jmp [EmptyRect,pc]
.endproc

;; Finds if two regions are the same: the EqualRgn trap.
;; In: 4(a7) = a handle to one, 8(a7) = a handle to the other
;; Out: a7 = after the two, (a7) = 1 if they are the same, or 0, a byte
;; Keeps: d2-d7, a2-a6
.proc EqualRgn
    movea.l [4,a7],a0
    movea.l [8,a7],a1
    cmpa.l a0,a1
    beq Same
    movea.l [a0],a0
    movea.l [a1],a1
    move.w [a0],d0
    move.w d0,d1
    lsr.w #2,d1
    subq.w #1,d1
    NextLong:
    cmpm.l [a0]+,[a1]+
    dbne d1,NextLong
    bne Different
    andi.w #3,d0
    beq Same
    NextByte:
    cmpm.b [a0]+,[a1]+
    bne Different
    subq.w #1,d0
    bne NextByte
    Same:
    move.b #1,[$000C,a7]
    bra Return
    Different:
    clr.b [$000C,a7]
    Return:
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Gets what two regions have in common: the SectRgn trap.
;; In: 4(a7) = a handle to the region for it, 8(a7) = one to the second region, 12(a7) = one to the first
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc SectRgn
    moveq #COMBINE_SECT,d0
    jmp [CombineTwo,pc]
.endproc

;; Gets what is in either of two regions: the UnionRgn trap.
;; In: 4(a7) = a handle to the region for it, 8(a7) = one to the second region, 12(a7) = one to the first
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc UnionRgn
    moveq #COMBINE_UNION,d0
    jmp [CombineTwo,pc]
.endproc

;; Gets what is in a region and not in another: the DiffRgn trap.
;; In: 4(a7) = a handle to the region for it, 8(a7) = one to the region to take away, 12(a7) = one to the first
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc DiffRgn
    moveq #COMBINE_DIFFERENCE,d0
    jmp [CombineTwo,pc]
.endproc

;; Gets what is in one of two regions, but not in both: the XOrRgn trap.
;; In: 4(a7) = a handle to the region for it, 8(a7) = one to the second region, 12(a7) = one to the first
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
XOrRgn:
    moveq #COMBINE_XOR,d0
    jmp [CombineTwo,pc]

;; Combines two regions. It is known without a look at the lines for the same region twice and for an empty one, and for
;; what they have in common and the difference also if they are apart. So is what two rectangles have in common.
;; In: d0 = how, <COMBINE_SECT> to <COMBINE_XOR>, a word, 4(a7) = a handle to the region for the result, 8(a7) = one to
;;   the second region, 12(a7) = one to the first
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc CombineTwo
    link a6,#TwoRegions::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    move.w d0,d5
    movea.l [TwoRegions::FIRST,a6],a2
    movea.l [TwoRegions::SECOND,a6],a3
    movea.l [TwoRegions::ANSWER,a6],a4
    clr.b -[a7]
    move.l a2,-[a7]
    move.l a3,-[a7]
    jsr [EqualRgn,pc]
    tst.b [a7]+

    ; The same region twice: it, for what it has in common with itself and for both, and nothing for the other two.
    beq Differ
    andi.w #2,d5 ; the bit that <COMBINE_DIFFERENCE> and <COMBINE_XOR> have
    bne AnswerNothing
    AnswerFirst:
    move.l a2,-[a7]
    move.l a4,-[a7]
    jsr [CopyRgn,pc]
    bra.w Done
    AnswerNothing:
    move.l a4,-[a7]
    jsr [SetEmptyRgn,pc]
    bra.w Done
    Differ:
    movea.l [a2],a0
    movea.l [a3],a1
    cmpi.w #COMBINE_DIFFERENCE,d5
    bgt CheckEmpty
    blt CheckBoxes

    ; The difference: the first one, if the second is empty.
    move.w [Region::BOX + Rectangle::LEFT,a1],d0
    cmp.w [Region::BOX + Rectangle::RIGHT,a1],d0
    bge AnswerFirst
    CheckBoxes:
    pea [Region::BOX,a0]
    pea [Region::BOX,a1]
    move.w #2,-[a7] ; two rectangles
    pea [TwoRegions::BOX,a6]
    jsr [IntersectRectangles,pc]
    bne CheckRectangles

    ; Rectangles with nothing in common.
    tst.w d5
    beq AnswerNothing
    bra AnswerFirst
    CheckRectangles:
    movea.l [a2],a0
    movea.l [a3],a1
    tst.w d5
    bne Combine
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    bne Combine
    cmpi.w #RECTANGLE_REGION_BYTES,[a1]
    bne Combine
    move.l a4,-[a7]
    pea [TwoRegions::BOX,a6]
    jsr [RectRgn,pc]
    bra.w Done

    ; For both, or only one of the two: the other one, if one is empty.
    CheckEmpty:
    move.w [Region::BOX + Rectangle::LEFT,a1],d0
    cmp.w [Region::BOX + Rectangle::RIGHT,a1],d0
    bge AnswerFirst
    move.w [Region::BOX + Rectangle::LEFT,a0],d0
    cmp.w [Region::BOX + Rectangle::RIGHT,a0],d0
    blt Combine
    movea.l a3,a2
    bra.w AnswerFirst
    Combine:
    move.w [a0],d4
    add.w [a1],d4
    add.w d4,d4
    clr.l -[a7]
    move.w d4,-[a7]
    jsr [NewBlock,pc]
    movea.l [a7]+,a3
    clr.w -[a7]
    move.l [TwoRegions::FIRST,a6],-[a7]
    move.l [TwoRegions::SECOND,a6],-[a7]
    move.l a3,-[a7]
    move.w d4,-[a7]
    move.w d5,-[a7]
    clr.w -[a7]
    st -[a7]
    jsr [CombineRegions,pc]
    move.w [a7]+,d6
    move.l a3,-[a7]
    move.w d6,-[a7]
    move.l a4,-[a7]
    jsr [PackRegion,pc]
    move.l a3,-[a7]
    jsr [DisposeBlock,pc]
    Done:
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc

;; Finds if a point is in a region: the PtInRgn trap.
;; In: 4(a7) = a handle to the region, 8(a7) = the point
;; Out: a7 = after the two, (a7) = 1 if it is, or 0, a byte
;; Keeps: d3-d7, a2-a6
.proc PtInRgn
    link a6,#0
    move.l d3,-[a7]
    move.w [InRegionCall::WHAT + Point::ACROSS,a6],d1
    move.w [InRegionCall::WHAT,a6],d2
    clr.w d3
    movea.l [InRegionCall::REGION,a6],a0
    movea.l [a0],a0
    cmp.w [Region::BOX + Rectangle::LEFT,a0],d1
    blt Done
    cmp.w [Region::BOX + Rectangle::RIGHT,a0],d1
    bge Done
    cmp.w [Region::BOX,a0],d2
    blt Done
    cmp.w [Region::BOX + Rectangle::BOTTOM,a0],d2
    bge Done
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    bne NotRectangle
    not.w d3
    bra Done

    ; Goes down to the point's line, and changes the answer for each column up to the point's where a line changes.
    NotRectangle:
    lea [RECTANGLE_REGION_BYTES,a0],a0
    NextLine:
    cmp.w [a0]+,d2
    blt Done
    NextColumn:
    move.w [a0]+,d0
    cmpi.w #REGION_END,d0
    beq NextLine
    cmp.w d1,d0
    bgt NextColumn
    not.w d3
    bra NextColumn
    Done:
    neg.b d3
    move.b d3,[InRegionCall::INSIDE,a6]
    move.l [a7]+,d3
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Finds if any point of a rectangle is in a region: the RectInRgn trap. For a rectangle far from column 0 the answer
;; can be wrong, as it doesn't look at just the mask that it makes.
;; In: 4(a7) = a handle to the region, 8(a7) = the rectangle
;; Out: a7 = after the two, (a7) = 1 if one is, or 0, a byte
;; Keeps: d0-d7, a1-a6
.proc RectInRgn
    link a6,#InRegionCall::LOCALS
    movem.l d0-d7/a1-a5,-[a7]
    move.l a7,[InRegionCall::STACK,a6]
    clr.b [InRegionCall::INSIDE,a6]
    movea.l [InRegionCall::REGION,a6],a1
    movea.l [a1],a1
    move.l [InRegionCall::WHAT,a6],-[a7]
    pea [Region::BOX,a1]
    move.w #2,-[a7]
    pea [InRegionCall::BOX,a6]
    jsr [IntersectRectangles,pc]
    beq.w Done
    cmpi.w #RECTANGLE_REGION_BYTES,[a1]
    beq.w Inside

    ; Makes a mask of the rectangle's columns for each line where the region changes, and looks for a point in it.
    movea.l a1,a0
    lea [InRegionCall::MASK,a6],a1
    move.w [InRegionCall::BOX + Rectangle::LEFT,a6],d0
    move.w [InRegionCall::BOX + Rectangle::RIGHT,a6],d1
    move.w d0,d2
    jsr [StartRegionMask,pc]
    move.w [RegionMask::RIGHT,a1],d5

    ; A mistake, as this is the right column in longs, and not the mask's size: with a left side far from 0 it looks at
    ; more or fewer longs than the mask has.
    lsr.w #5,d5
    move.w [InRegionCall::BOX,a6],d0
    jsr [MaskRegionLine,pc]
    move.w [InRegionCall::BOX + Rectangle::BOTTOM,a6],d6
    CheckMask:
    movea.l [RegionMask::MASK,a1],a0
    move.w d5,d0
    NextLong:
    tst.l [a0]+
    dbne d0,NextLong
    bne Inside
    move.w [RegionMask::NEXT_LINE,a1],d0
    cmp.w d0,d6
    ble Done
    jsr [MaskRegionLine,pc]
    bra CheckMask
    Inside:
    addq.b #1,[InRegionCall::INSIDE,a6]
    Done:
    movea.l [InRegionCall::STACK,a6],a7
    movem.l [a7]+,d0-d7/a1-a5
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Finds what a rectangle and a region have in common, if that is a rectangle.
;; In: 4(a7) = the rectangle, 8(a7) = a handle to the region
;; Out: a7 = after the two, (a7) = 0 if it is another shape, a byte that the caller has made room for; otherwise 1, and
;;   the rectangle is then what they have in common, all 0 for nothing
;; Keeps: d0-d7, a1-a6
.proc TrimRectangle
    link a6,#TrimFrame::LOCALS
    movem.l d0-d7/a1-a4,-[a7]
    clr.b [TrimFrame::IS_RECTANGLE,a6]
    lea [TrimFrame::POINTS,a6],a0
    move.l a0,[TrimFrame::POINTS_ADDRESS,a6]
    lea [TrimFrame::BOX,a6],a1
    move.l a1,[TrimFrame::BOX_ADDRESS,a6]
    move.w #RECTANGLE_REGION_BYTES,[a1]+
    movea.l [TrimFrame::RECTANGLE,a6],a0
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+

    ; Four points are a rectangle, whose first and last are its corners.
    clr.w -[a7]
    move.l [TrimFrame::REGION,a6],-[a7]
    pea [TrimFrame::BOX_ADDRESS,a6]
    pea [TrimFrame::POINTS_ADDRESS,a6]
    move.w #6 * POINT_BYTES,-[a7]
    clr.l -[a7] ; <COMBINE_SECT>, and no distance
    clr.b -[a7] ; no more room than that
    jsr [CombineRegions,pc]
    movea.l [TrimFrame::RECTANGLE,a6],a0
    cmpi.w #4,[a7]+
    bgt Done
    blt Nothing
    move.l [TrimFrame::POINTS,a6],[a0]+
    move.l [TrimFrame::POINTS + 3 * POINT_BYTES,a6],[a0]+
    bra IsRectangle
    Nothing:
    clr.l [a0]+
    clr.l [a0]+
    IsRectangle:
    addq.b #1,[TrimFrame::IS_RECTANGLE,a6]
    Done:
    movem.l [a7]+,d0-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Moves and enlarges a region as one rectangle has to be to become another: the MapRgn trap.
;; In: 4(a7) = the rectangle to map to, 8(a7) = the one to map from, 12(a7) = a handle to the region
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc MapRgn
    link a6,#MapFrame::LOCALS
    movem.l d3/d6-d7/a2-a4,-[a7]
    movea.l [MapCall::FROM,a6],a0
    movea.l [MapCall::TO,a6],a1
    cmpm.l [a0]+,[a1]+
    bne Differ
    cmpm.l [a0]+,[a1]+
    beq.w Done
    Differ:
    movea.l [MapCall::SHAPE,a6],a4
    movea.l [a4],a0
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    bne NotRectangle
    pea [Region::BOX,a0]
    move.l [MapCall::FROM,a6],-[a7]
    move.l [MapCall::TO,a6],-[a7]
    jsr [MapRect,pc]
    bra Done

    ; Makes edges of it, maps those, and makes the region of them again.
    NotRectangle:
    clr.l -[a7]
    move.w #EDGES_START_BYTES,-[a7]
    jsr [NewBlock,pc]
    movea.l [a7]+,a3
    clr.w [MapFrame::BYTES,a6]
    move.w #EDGES_START_BYTES,[MapFrame::ROOM,a6]
    move.l a4,-[a7]
    move.l a3,-[a7]
    pea [MapFrame::BYTES,a6]
    pea [MapFrame::ROOM,a6]
    jsr [AddRegionEdges,pc]
    move.w [MapFrame::BYTES,a6],d7
    lsr.w #2,d7
    move.w d7,d6
    movea.l [a3],a2
    bra CountPoint
    NextPoint:
    move.l a2,-[a7]
    move.l [MapCall::FROM,a6],-[a7]
    move.l [MapCall::TO,a6],-[a7]
    jsr [MapPt,pc]
    addq.l #4,a2
    CountPoint:
    dbf d6,NextPoint
    move.l [a3],-[a7]
    move.w d7,-[a7]
    jsr [SortPoints,pc]
    move.l [a3],-[a7]
    move.w d7,[MapFrame::COUNT,a6]
    pea [MapFrame::COUNT,a6]
    jsr [RemovePairs,pc]
    move.l a3,-[a7]
    move.w [MapFrame::COUNT,a6],-[a7]
    move.l a4,-[a7]
    jsr [PackRegion,pc]
    move.l a3,-[a7]
    jsr [DisposeBlock,pc]
    Done:
    movem.l [a7]+,d3/d6-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc
