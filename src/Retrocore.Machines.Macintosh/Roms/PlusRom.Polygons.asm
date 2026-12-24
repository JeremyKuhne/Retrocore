; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's polygons ($40B982-$40BBF5 and $4160F2-$416365)
;;
;; A <Polygon> is the points that lines were drawn to while it was open. Drawing around it draws the lines again. To
;; fill it opens a region, draws the lines in that, and fills the region. *Inside Macintosh*, Volume III (INSIDEMAC3),
;; lists the calls.

;; How many bytes a new polygon has: room for 32 points.
POLYGON_START_BYTES = POLYGON_HEADER_BYTES + 32 * POINT_BYTES

;; The frame of <StdPoly>, from A6.
.enum PolygonBox
    ;; What the polygon's rectangle and those of the port's regions have in common.
    BOX = -8
    LOCALS = -8
.endenum

;; The parameters of <MapPoly>, <MapRgn> and the like, from A6.
.enum MapCall
    ;; The rectangle to map to.
    TO = 8
    ;; The rectangle to map from.
    FROM = 12
    ;; A handle to the polygon or region, or the address of the size, the point or the rectangle.
    SHAPE = 16
.endenum

;; Draws a polygon: the StdPoly trap. If a picture is kept, it goes in it.
;; In: 4(a7) = a handle to the <Polygon>, 8(a7) = a <Verb>, a byte, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc StdPoly
    link a6,#PolygonBox::LOCALS
    movem.l d5-d7/a2-a4,-[a7]
    move.b [ShapeCall::VERB,a6],d7
    jsr [KeepPort,pc]
    ble Draw
    move.b d7,-[a7]
    jsr [KeepVerb,pc]
    moveq #PictureCode::POLYGON,d0
    add.w d7,d0
    jsr [KeepByte,pc]
    move.l [ShapeCall::RECTANGLE,a6],-[a7]
    jsr [KeepBlock,pc]
    Draw:
    movea.l [ShapeCall::RECTANGLE,a6],a2
    tst.b d7
    bne Fill
    move.l a2,-[a7]
    jsr [DrawPolygonLines,pc]
    bra Done

    ; Nothing to do if no part can be seen.
    Fill:
    movea.l [a2],a0
    pea [Polygon::BOX,a0]
    movea.l [DrawingPort::VISIBLE,a3],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    movea.l [DrawingPort::CLIP,a3],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    move.w #3,-[a7]
    pea [PolygonBox::BOX,a6]
    jsr [IntersectRectangles,pc]
    beq Done
    move.l a2,-[a7]
    jsr [PushVerbPattern,pc]
    jsr [FillPolygon,pc]
    Done:
    movem.l [a7]+,d5-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Draws a polygon's lines with the pen: the FramePoly trap.
;; In: 4(a7) = a handle to the <Polygon>
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc FramePoly
    moveq #Verb::FRAME,d0
    bra CallPolygonRoutine
.endproc

;; Fills a polygon with the pen's pattern and mode: the PaintPoly trap.
;; In: 4(a7) = a handle to the <Polygon>
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc PaintPoly
    moveq #Verb::PAINT,d0
    bra CallPolygonRoutine
.endproc

;; Fills a polygon with the background's pattern: the ErasePoly trap.
;; In: 4(a7) = a handle to the <Polygon>
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc ErasePoly
    moveq #Verb::ERASE,d0
    bra CallPolygonRoutine
.endproc

;; Inverts a polygon: the InverPoly trap.
;; In: 4(a7) = a handle to the <Polygon>
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc InverPoly
    moveq #Verb::INVERT,d0
    bra CallPolygonRoutine
.endproc

;; Fills a polygon with a pattern: the FillPoly trap.
;; In: 4(a7) = the pattern's address, 8(a7) = a handle to the <Polygon>
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
FillPoly:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::FILL_PATTERN,a0],a0
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    moveq #Verb::FILL,d0
    nop

;; Has the port's own routine, or <StdPoly>, draw a polygon.
;; In: d0 = a <Verb>, a byte, 4(a7) = a handle to the <Polygon>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc CallPolygonRoutine
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.b d0,-[a7]
    move.l a1,-[a7]
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    movea.l [StdPolyVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::POLYGON,a0],a0
    Call:
    jmp [a0]
.endproc

;; Starts to keep lines as a polygon, and hides the pen: the OpenPoly trap.
;; In: a5 = where the address of <QuickDrawGlobals> is
;; Out: (a7) = a handle to the <Polygon>, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc OpenPoly
    jsr [HidePen,pc]
    clr.l -[a7]
    move.w #POLYGON_START_BYTES,-[a7]
    jsr [NewBlock,pc]
    movea.l [a7]+,a1
    move.l a1,[4,a7]
    movea.l [a5],a0
    move.l a1,[QuickDrawGlobals::POLYGON,a0]
    move.w #POLYGON_START_BYTES,[QuickDrawGlobals::POLYGON_ROOM,a0]
    movea.l [a0],a0
    moveq #1,d0
    move.l d0,[DrawingPort::POLYGON,a0]
    movea.l [a1],a1
    move.w #POLYGON_HEADER_BYTES,[a1]+
    clr.l [a1]+
    clr.l [a1]+
    rts
.endproc

;; Ends the polygon that is open: works out the rectangle around it, gives back the room that it doesn't need and shows
;; the pen again. The ClosePoly trap.
;; In: a5 = where the address of <QuickDrawGlobals> is
;; Keeps: d3-d7, a2-a6
.proc ClosePoly
    movem.l d3-d7/a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a0
    clr.l [DrawingPort::POLYGON,a0]
    movea.l [QuickDrawGlobals::POLYGON,a4],a4
    movea.l [a4],a0
    move.w [a0]+,d7
    clr.l [a0]+
    clr.l [a0]+
    move.w d7,d6
    subi.w #POLYGON_HEADER_BYTES,d6
    lsr.w #2,d6
    beq SetSize

    ; D1 is the top, D2 the bottom, D3 the left side and D4 the right one.
    move.w [a0]+,d1
    move.w d1,d2
    move.w [a0]+,d3
    move.w d3,d4
    subq.w #1,d6
    bra CountPoint
    NextPoint:
    move.w [a0]+,d0
    cmp.w d1,d0
    bge CheckBottom
    move.w d0,d1
    CheckBottom:
    cmp.w d2,d0
    ble CheckLeft
    move.w d0,d2
    CheckLeft:
    move.w [a0]+,d0
    cmp.w d3,d0
    bge CheckRight
    move.w d0,d3
    CheckRight:
    cmp.w d4,d0
    ble CountPoint
    move.w d0,d4
    CountPoint:
    dbf d6,NextPoint
    movea.l [a4],a0
    lea [Polygon::BOX,a0],a0
    move.w d1,[a0]+
    move.w d3,[a0]+
    move.w d2,[a0]+
    move.w d4,[a0]+
    SetSize:
    move.l a4,-[a7]
    move.w d7,-[a7]
    jsr [SetBlockSize,pc]
    jsr [ShowPen,pc]
    movem.l [a7]+,d3-d7/a4
    rts
.endproc

;; Frees a polygon: the KillPoly trap.
;; In: 4(a7) = a handle to it
;; Out: a7 = after the handle
;; Keeps: d1-d7, a2-a6
.proc KillPoly
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    Trap DisposHandle
    jmp [a1]
.endproc

;; Moves a polygon: the OffsetPoly trap.
;; In: 4(a7) = how far down, a word, 6(a7) = how far across, a word, 8(a7) = a handle to the polygon
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc OffsetPoly
    movea.l [a7]+,a0
    move.w [a7]+,d0
    move.w [a7]+,d1
    movea.l [a7]+,a1
    movea.l [a1],a1

    ; Its rectangle is two points, and moves like the others.
    move.w [a1]+,d2
    subq.w #2,d2
    lsr.w #2,d2
    subq.w #1,d2
    NextPoint:
    add.w d0,[a1]+
    add.w d1,[a1]+
    dbf d2,NextPoint
    jmp [a0]
.endproc

;; Moves and enlarges a polygon as one rectangle has to be to become another: the MapPoly trap.
;; In: 4(a7) = the rectangle to map to, 8(a7) = the one to map from, 12(a7) = a handle to the polygon
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc MapPoly
    link a6,#0
    movem.l d7/a2-a4,-[a7]
    movea.l [MapCall::FROM,a6],a2
    movea.l [MapCall::TO,a6],a3
    move.l [a2],d0
    cmp.l [a3],d0
    bne Map
    move.l [Rectangle::BOTTOM,a2],d0
    cmp.l [Rectangle::BOTTOM,a3],d0
    beq Done
    Map:
    movea.l [MapCall::SHAPE,a6],a4
    movea.l [a4],a4
    pea [Polygon::BOX,a4]
    move.l a2,-[a7]
    move.l a3,-[a7]
    jsr [MapRect,pc]
    moveq #POLYGON_HEADER_BYTES,d0
    move.w [a4],d7
    sub.w d0,d7
    lsr.w #2,d7
    adda.w d0,a4
    bra CountPoint
    NextPoint:
    move.l a4,-[a7]
    move.l a2,-[a7]
    move.l a3,-[a7]
    jsr [MapPt,pc]
    addq.w #4,a4
    CountPoint:
    dbf d7,NextPoint
    Done:
    movem.l [a7]+,d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc

;; Draws the lines of a polygon with the pen, from its first point on. The pen stays at the last one.
;; In: 4(a7) = a handle to it, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc DrawPolygonLines
    link a6,#0
    movem.l d6-d7/a4,-[a7]
    movea.l [8,a6],a4
    movea.l [a4],a0
    move.w [a0],d7
    subi.w #POLYGON_HEADER_BYTES,d7
    lsr.w #2,d7
    beq Done
    move.l [POLYGON_HEADER_BYTES,a0],-[a7]
    jsr [MoveTo,pc]
    moveq #POLYGON_HEADER_BYTES + POINT_BYTES,d6
    subq.w #1,d7
    bra CountLine
    NextLine:
    movea.l [a4],a0
    move.l [0,a0,d6.w],-[a7]
    addq.w #4,d6
    jsr [DrawToPoint,pc]
    CountLine:
    dbf d7,NextLine
    Done:
    movem.l [a7]+,d6-d7/a4
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc

;; Draws a pattern in a polygon, unless the pen is hidden: makes it a region.
;; In: 4(a7) = the pattern's address, 8(a7) = the mode, a word, 10(a7) = a handle to the polygon, a5 = where the address
;;   of <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc FillPolygon
    link a6,#0
    move.l a4,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    tst.w [DrawingPort::PEN_VISIBLE,a0]
    bmi Done
    jsr [OpenRgn,pc]
    move.l [FillCall::SHAPE,a6],-[a7]
    jsr [DrawPolygonLines,pc]
    movea.l [FillCall::SHAPE,a6],a0 ; back to its first point
    movea.l [a0],a0
    move.l [POLYGON_HEADER_BYTES,a0],-[a7]
    jsr [DrawToPoint,pc]
    clr.l -[a7]
    jsr [NewRgn,pc]
    movea.l [a7],a4 ; <CloseRgn>'s parameter stays on the stack until then
    jsr [CloseRgn,pc]
    move.l a4,-[a7]
    move.w [FillCall::MODE,a6],-[a7]
    move.l [FillCall::PATTERN,a6],-[a7]
    jsr [FillRegion,pc]
    movea.l a4,a0
    Trap DisposHandle
    Done:
    movem.l [a7]+,a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000A,a7
    jmp [a0]
.endproc
