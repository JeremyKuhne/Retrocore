; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's rectangles ($406F1C-$407341)
;;
;; The five calls that draw a rectangle go through the port's own routine if it has one (<DrawingPort::ROUTINES>), and
;; otherwise to <StdRect>. The others calculate with rectangles or add one to a region. *Inside Macintosh*, Volume I
;; (INSIDEMAC1), lists the calls.

;; The parameters of <FillRectangle> and of the routines for other shapes like it, from A6.
.enum FillCall
    ;; The pattern.
    PATTERN = 8
    ;; The mode: a word.
    MODE = 12
    ;; The rectangle, or a handle to the polygon or region.
    SHAPE = 14
.endenum

;; The frame and the parameter of <FrameRectangle>, from A6.
.enum FrameParts
    ;; The rectangle's left side, a word.
    LEFT = -2
    ;; The end of the pen's way down the left side, a word.
    INNER_LEFT = -4
    ;; The start of its way down the right side, a word.
    INNER_RIGHT = -6
    ;; The rectangle's right side, a word.
    RIGHT = -10
    ;; Its top, a word.
    TOP = -12
    ;; The end of the pen's way across the top, a word.
    INNER_TOP = -14
    ;; The start of its way across the bottom, a word.
    INNER_BOTTOM = -16
    ;; The rectangle's bottom, a word.
    BOTTOM = -20
    ;; The part to draw.
    PART = -28
    LOCALS = -28
    ;; The rectangle.
    RECTANGLE = 8
.endenum

;; The parameters of <SectRect>, from A6.
.enum TwoRectangles
    ;; Where to write the result.
    ANSWER = 8
    ;; The second rectangle.
    SECOND = 12
    ;; The first one.
    FIRST = 16
    ;; What it returns, a byte.
    SHARED = 20
.endenum

;; The parameters of <IntersectRectangles>, from A6.
.enum ManyRectangles
    ;; Where to write the result.
    ANSWER = 8
    ;; How many rectangles there are, a word, and their addresses.
    COUNT = 12
.endenum

;; The parameters of <PtInRect>, from A6.
.enum PointInRectangle
    ;; The rectangle.
    RECTANGLE = 8
    ;; The point.
    POINT = 12
    ;; What it returns, a byte.
    INSIDE = 16
.endenum

;; The parameters of <AddRectangleEdges> and <AddRegionEdges>, from A6.
.enum RectangleEdgesCall
    ;; Where the edges' room in bytes is, a word.
    ROOM = 8
    ;; Where the number of bytes used is, a word.
    BYTES = 12
    ;; A handle to the edges.
    EDGES = 16
    ;; The rectangle, or a handle to the region.
    SHAPE = 20
.endenum

;; How many bytes more <AddRectangleEdges> gives the edges when there is no room.
MORE_RECTANGLE_ROOM = $0400

;; Draws a rectangle: the StdRect trap. If a picture is kept, the rectangle and what has changed for its <Verb> go in
;; it, and if a region is open, the edges of one that is framed go in that.
;; In: 4(a7) = the rectangle, 8(a7) = a <Verb>, a byte, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc StdRect
    link a6,#0
    movem.l d7/a3-a4,-[a7]
    move.b [ShapeCall::VERB,a6],d7
    jsr [KeepPort,pc]
    ble.w Draw
    move.b d7,-[a7]
    jsr [KeepVerb,pc]
    moveq #PictureCode::RECTANGLE,d0
    add.w d7,d0
    move.b d0,-[a7]
    move.l [ShapeCall::RECTANGLE,a6],-[a7]
    jsr [KeepShape,pc]
    Draw:
    move.l [ShapeCall::RECTANGLE,a6],-[a7]
    tst.b d7
    bne Fill
    tst.l [DrawingPort::REGION,a3]
    beq Frame
    move.l [ShapeCall::RECTANGLE,a6],-[a7]
    move.l [QuickDrawGlobals::EDGES,a4],-[a7]
    pea [QuickDrawGlobals::EDGE_BYTES,a4]
    pea [QuickDrawGlobals::EDGE_ROOM,a4]
    jsr [AddRectangleEdges,pc]
    Frame:
    jsr [FrameRectangle,pc]
    bra Done
    Fill:
    jsr [PushVerbPattern,pc]
    jsr [FillRectangle,pc]
    Done:
    movem.l [a7]+,d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Puts the mode and the pattern that a <Verb> draws with on the stack.
;; In: d7 = the verb, a byte, a3 = the <DrawingPort>, a4 = the <QuickDrawGlobals>
;; Out: a7 = before the two, (a7) = the pattern's address, 4(a7) = the mode, a word
;; Keeps: d0-d7, a1-a6
.proc PushVerbPattern
    movea.l [a7]+,a0
    cmpi.b #Verb::PAINT,d7
    ble Pen
    cmpi.b #Verb::INVERT,d7
    blt Erase
    beq Invert
    move.w #Mode::PATTERN | Mode::COPY,-[a7]
    pea [DrawingPort::FILL_PATTERN,a3]
    bra Return
    Erase:
    move.w #Mode::PATTERN | Mode::COPY,-[a7]
    pea [DrawingPort::BACK_PATTERN,a3]
    bra Return
    Invert:
    move.w #Mode::PATTERN | Mode::XOR,-[a7]
    pea [QuickDrawGlobals::BLACK,a4]
    bra Return
    Pen:
    move.w [DrawingPort::PEN_MODE,a3],-[a7]
    pea [DrawingPort::PEN_PATTERN,a3]
    Return:
    jmp [a0]
.endproc

;; Has the port's own routine, or <StdRect>, draw a rectangle.
;; In: d0 = a <Verb>, a byte, 4(a7) = the rectangle, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc CallRectangleRoutine
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.b d0,-[a7]
    move.l a1,-[a7]
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    lea [StdRect,pc],a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::RECTANGLE,a0],a0
    Call:
    jmp [a0]
.endproc

;; Draws around a rectangle's inside with the pen: the FrameRect trap.
;; In: 4(a7) = the rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc FrameRect
    moveq #Verb::FRAME,d0
    jmp [CallRectangleRoutine,pc]
.endproc

;; Fills a rectangle with the pen's pattern and mode: the PaintRect trap.
;; In: 4(a7) = the rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc PaintRect
    moveq #Verb::PAINT,d0
    jmp [CallRectangleRoutine,pc]
.endproc

;; Fills a rectangle with the background's pattern: the EraseRect trap.
;; In: 4(a7) = the rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc EraseRect
    moveq #Verb::ERASE,d0
    jmp [CallRectangleRoutine,pc]
.endproc

;; Inverts a rectangle: the InverRect trap.
;; In: 4(a7) = the rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc InverRect
    moveq #Verb::INVERT,d0
    jmp [CallRectangleRoutine,pc]
.endproc

;; Fills a rectangle with a pattern: the FillRect trap.
;; In: 4(a7) = the pattern's address, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc FillRect
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::FILL_PATTERN,a0],a0
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    moveq #Verb::FILL,d0
    jmp [CallRectangleRoutine,pc]
.endproc

;; Draws a pattern in a rectangle, unless the pen is hidden.
;; In: 4(a7) = the pattern's address, 8(a7) = the mode, a word, 10(a7) = the rectangle, a5 = where the address of
;; <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc FillRectangle
    link a6,#0
    movea.l [a5],a0
    movea.l [a0],a1
    tst.w [DrawingPort::PEN_VISIBLE,a1]
    blt Done
    pea [DrawingPort::BITS,a1]
    move.l [a7],-[a7]
    move.l [FillCall::SHAPE,a6],-[a7]
    move.l [a7],-[a7]
    move.w [FillCall::MODE,a6],-[a7]
    move.l [FillCall::PATTERN,a6],-[a7]
    move.l [DrawingPort::CLIP,a1],-[a7]
    move.l [DrawingPort::VISIBLE,a1],-[a7]
    move.l [QuickDrawGlobals::WIDE_REGION,a0],-[a7]
    jsr [DrawImage,pc]
    Done:
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000A,a7
    jmp [a0]
.endproc

;; Draws around a rectangle's inside with the pen, unless it is hidden.
;; In: 4(a7) = the rectangle, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc FrameRectangle
    link a6,#FrameParts::LOCALS
    movea.l [a5],a0
    movea.l [a0],a0
    tst.w [DrawingPort::PEN_VISIBLE,a0]
    blt.w Done
    movea.l [FrameParts::RECTANGLE,a6],a1
    move.l [a1]+,[FrameParts::PART,a6]
    move.l [a1]+,[FrameParts::PART + Rectangle::BOTTOM,a6]
    lea [FrameParts::PART,a6],a1
    move.w [DrawingPort::PEN_SIZE + Point::ACROSS,a0],d2
    move.w [Rectangle::LEFT,a1],d0
    move.w d0,[FrameParts::LEFT,a6]
    add.w d2,d0
    move.w d0,[FrameParts::INNER_LEFT,a6]
    move.w [Rectangle::RIGHT,a1],d1
    move.w d1,[FrameParts::RIGHT,a6]
    sub.w d2,d1
    move.w d1,[FrameParts::INNER_RIGHT,a6]
    cmp.w d1,d0
    bge.w DrawWhole
    move.w [DrawingPort::PEN_SIZE,a0],d2
    move.w [a1],d0
    move.w d0,[FrameParts::TOP,a6]
    add.w d2,d0
    move.w d0,[FrameParts::INNER_TOP,a6]
    move.w [Rectangle::BOTTOM,a1],d1
    move.w d1,[FrameParts::BOTTOM,a6]
    sub.w d2,d1
    move.w d1,[FrameParts::INNER_BOTTOM,a6]
    cmp.w d1,d0
    bge.w DrawWhole

    ; The frame is four parts, which don't overlap: the top, the right side, the bottom and the left side.
    move.w [FrameParts::LEFT,a6],[FrameParts::PART + Rectangle::LEFT,a6]
    move.w [FrameParts::INNER_RIGHT,a6],[FrameParts::PART + Rectangle::RIGHT,a6]
    move.w [FrameParts::TOP,a6],[FrameParts::PART,a6]
    move.w [FrameParts::INNER_TOP,a6],[FrameParts::PART + Rectangle::BOTTOM,a6]
    bsr DrawPart
    move.w [FrameParts::INNER_RIGHT,a6],[FrameParts::PART + Rectangle::LEFT,a6] ; from the top on, too
    move.w [FrameParts::RIGHT,a6],[FrameParts::PART + Rectangle::RIGHT,a6]
    move.w [FrameParts::INNER_BOTTOM,a6],[FrameParts::PART + Rectangle::BOTTOM,a6]
    bsr DrawPart
    move.w [FrameParts::INNER_LEFT,a6],[FrameParts::PART + Rectangle::LEFT,a6]
    move.w [FrameParts::INNER_BOTTOM,a6],[FrameParts::PART,a6]
    move.w [FrameParts::BOTTOM,a6],[FrameParts::PART + Rectangle::BOTTOM,a6]
    bsr DrawPart
    move.w [FrameParts::LEFT,a6],[FrameParts::PART + Rectangle::LEFT,a6]
    move.w [FrameParts::INNER_LEFT,a6],[FrameParts::PART + Rectangle::RIGHT,a6]
    move.w [FrameParts::INNER_TOP,a6],[FrameParts::PART,a6]
    bsr DrawPart
    bra Done

    ; Draws <FrameParts::PART>.
    DrawPart:
    movea.l [a5],a0
    movea.l [a0],a1
    pea [DrawingPort::BITS,a1]
    move.l [a7],-[a7]
    pea [FrameParts::PART,a6]
    move.l [a7],-[a7]
    move.w [DrawingPort::PEN_MODE,a1],-[a7]
    pea [DrawingPort::PEN_PATTERN,a1]
    move.l [DrawingPort::CLIP,a1],-[a7]
    move.l [DrawingPort::VISIBLE,a1],-[a7]
    move.l [QuickDrawGlobals::WIDE_REGION,a0],-[a7]
    jsr [DrawImage,pc]
    rts

    ; A rectangle that has nothing inside its frame is drawn whole.
    DrawWhole:
    bsr DrawPart
    Done:
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc

;; Writes a rectangle: the SetRect trap.
;; In: 4(a7) = its bottom, 6(a7) = its right side, 8(a7) = its top, 10(a7) = its left side, words, 12(a7) = where to
;; Out: a7 = after the five
;; Keeps: d2-d7, a2-a6
.proc SetRect
    movea.l [a7]+,a0
    move.l [a7]+,d1
    move.l [a7]+,d0
    movea.l [a7]+,a1
    move.l d0,[a1]+
    move.l d1,[a1]+
    jmp [a0]
.endproc

;; Finds if two rectangles are the same: the EqualRect trap.
;; In: 4(a7) = one, 8(a7) = the other
;; Out: a7 = after the two, (a7) = 1 if they are the same, or 0, a byte
;; Keeps: d1-d7, a2-a6
.proc EqualRect
    move.l [a7]+,d0
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    cmpm.l [a0]+,[a1]+
    bne Different
    cmpm.l [a0]+,[a1]+
    bne Different
    move.b #1,[a7]
    bra Return
    Different:
    clr.b [a7]
    Return:
    move.l d0,-[a7]
    rts
.endproc

;; Finds if a rectangle has no points: the EmptyRect trap.
;; In: 4(a7) = the rectangle
;; Out: a7 = after the rectangle, (a7) = 1 if it has none, or 0, a byte
;; Keeps: d2-d7, a2-a6
.proc EmptyRect
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    move.w [a0]+,d0
    move.w [a0]+,d1
    cmp.w [a0]+,d0
    bge Empty
    cmp.w [a0]+,d1
    bge Empty
    clr.b [a7]
    bra Return
    Empty:
    move.b #1,[a7]
    Return:
    jmp [a1]
.endproc

;; Moves a rectangle: the OffsetRect trap.
;; In: 4(a7) = how far down, a word, 6(a7) = how far across, a word, 8(a7) = the rectangle
;; Out: a7 = after the three
;; Keeps: d2-d7, a2-a6
.proc OffsetRect
    movea.l [a7]+,a0
    move.w [a7]+,d1
    move.w [a7]+,d0
    movea.l [a7]+,a1
    add.w d1,[a1]+
    add.w d0,[a1]+
    add.w d1,[a1]+
    add.w d0,[a1]+
    jmp [a0]
.endproc

;; Makes a rectangle smaller on all sides, or larger: the InsetRect trap.
;; In: 4(a7) = how many lines to take off at the top and at the bottom, a word, 6(a7) = how many columns at the left and
;;   at the right, a word, 8(a7) = the rectangle
;; Out: a7 = after the three
;; Keeps: d2-d7, a2-a6
.proc InsetRect
    movea.l [a7]+,a0
    move.w [a7]+,d1
    move.w [a7]+,d0
    movea.l [a7]+,a1
    add.w d1,[a1]+
    add.w d0,[a1]+
    sub.w d1,[a1]+
    sub.w d0,[a1]+
    jmp [a0]
.endproc

;; Gets the rectangle that two have in common: the SectRect trap.
;; In: 4(a7) = where to write it, 8(a7) = one, 12(a7) = the other
;; Out: a7 = after the three, (a7) = 1 if there is one, or 0 with all of the result 0, a byte
;; Keeps: d1-d7, a1-a6
.proc SectRect
    link a6,#0
    move.l [TwoRectangles::FIRST,a6],-[a7]
    move.l [TwoRectangles::SECOND,a6],-[a7]
    move.w #2,-[a7]
    move.l [TwoRectangles::ANSWER,a6],-[a7]
    bsr.w IntersectRectangles
    sne [TwoRectangles::SHARED,a6]
    neg.b [TwoRectangles::SHARED,a6]
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc

;; Gets the rectangle that several have in common.
;; In: 4(a7) = where to write it, 8(a7) = how many there are, a word, 10(a7) = their addresses
;; Out: a7 = after the addresses, zero = set if they have nothing in common, with all of the result 0
;; Keeps: d1-d7, a1-a6
.proc IntersectRectangles
    link a6,#0
    movem.l d1-d4/a1,-[a7]
    lea [ManyRectangles::COUNT,a6],a1
    move.w [a1]+,d0
    ble Nothing
    movea.l [a1]+,a0
    movem.w [a0]+,d1-d4
    subq.w #1,d0
    bra CountRectangle
    NextRectangle:
    movea.l [a1]+,a0
    cmp.w [a0]+,d1
    bge HasTop
    move.w [-2,a0],d1
    HasTop:
    cmp.w [a0]+,d2
    bge HasLeft
    move.w [-2,a0],d2
    HasLeft:
    cmp.w [a0]+,d3
    ble HasBottom
    move.w [-2,a0],d3
    HasBottom:
    cmp.w [a0]+,d4
    ble CountRectangle
    move.w [-2,a0],d4
    CountRectangle:
    cmp.w d1,d3
    ble Nothing
    cmp.w d2,d4
    ble Nothing
    dbf d0,NextRectangle
    bra Write
    Nothing:
    clr.w d1
    clr.w d2
    clr.w d3
    clr.w d4
    Write:
    movea.l [ManyRectangles::ANSWER,a6],a0
    move.w d1,[a0]+
    move.w d2,[a0]+
    move.w d3,[a0]+
    move.w d4,[a0]+
    move.w [ManyRectangles::COUNT,a6],d0
    lsl.w #2,d0 ; the addresses' bytes, and those of the count and the result's address
    addq.w #6,d0
    cmp.w d1,d3
    movem.l [a7]+,d1-d4/a1
    unlk a6
    movea.l [a7]+,a0
    adda.w d0,a7
    jmp [a0]
.endproc

;; Gets the smallest rectangle around two: the UnionRect trap.
;; In: 4(a7) = where to write it, 8(a7) = one, 12(a7) = the other
;; Out: a7 = after the three
;; Keeps: d2-d7, a2-a6
.proc UnionRect
    movea.l [$000C,a7],a0
    movea.l [8,a7],a1
    move.w [a0]+,d0
    cmp.w [a1]+,d0
    ble HasTop
    move.w [-2,a1],d0
    HasTop:
    swap d0
    move.w [a0]+,d0
    cmp.w [a1]+,d0
    ble HasLeft
    move.w [-2,a1],d0
    HasLeft:
    move.w [a0]+,d1
    cmp.w [a1]+,d1
    bge HasBottom
    move.w [-2,a1],d1
    HasBottom:
    swap d1
    move.w [a0]+,d1
    cmp.w [a1]+,d1
    bge HasRight
    move.w [-2,a1],d1
    HasRight:
    movea.l [4,a7],a0
    move.l d0,[a0]+
    move.l d1,[a0]+
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc

;; Gets the rectangle with two points as opposite corners: the Pt2Rect trap.
;; In: 4(a7) = where to write it, 8(a7) = one point, 12(a7) = the other
;; Out: a7 = after the three
;; Keeps: d2-d7, a2-a6
.proc Pt2Rect
    movea.l [4,a7],a0
    move.w [$000E,a7],d0
    move.w [$000A,a7],d1
    cmp.w d0,d1
    bge AcrossOrdered
    exg d0,d1
    AcrossOrdered:
    move.w d0,[Rectangle::LEFT,a0]
    move.w d1,[Rectangle::RIGHT,a0]
    move.w [$000C,a7],d0
    move.w [8,a7],d1
    cmp.w d0,d1
    bge DownOrdered
    exg d0,d1
    DownOrdered:
    move.w d0,[a0]
    move.w d1,[Rectangle::BOTTOM,a0]
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc

;; Finds if a point is in a rectangle: the PtInRect trap.
;; In: 4(a7) = the rectangle, 8(a7) = the point
;; Out: a7 = after the two, (a7) = 1 if it is, or 0, a byte
;; Keeps: d2-d7, a2-a6
.proc PtInRect
    link a6,#0
    movea.l [PointInRectangle::RECTANGLE,a6],a0
    move.w [PointInRectangle::POINT + Point::ACROSS,a6],d0
    move.w [PointInRectangle::POINT,a6],d1
    clr.b [PointInRectangle::INSIDE,a6]
    cmp.w [a0]+,d1
    blt Done
    cmp.w [a0]+,d0
    blt Done
    cmp.w [a0]+,d1
    bge Done
    cmp.w [a0]+,d0
    bge Done
    addq.b #1,[PointInRectangle::INSIDE,a6]
    Done:
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Adds a rectangle's top and bottom to a region's edges, as <AddLineEdges> does for a line.
;; In: 4(a7) = where the edges' room in bytes is, a word, 8(a7) = where the number of bytes used is, a word, 12(a7) = a
;; handle to the edges, 16(a7) = the rectangle
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
.proc AddRectangleEdges
    link a6,#0
    movea.l [RectangleEdgesCall::BYTES,a6],a0
    movea.l [RectangleEdgesCall::ROOM,a6],a1
    moveq #4 * POINT_BYTES,d0
    add.w [a0],d0
    cmp.w [a1],d0
    ble HasRoom
    addi.w #MORE_RECTANGLE_ROOM,[a1]
    movem.l d3/a2,-[a7]
    move.l [RectangleEdgesCall::EDGES,a6],-[a7]
    move.w [a1],-[a7]
    jsr [SetBlockSize,pc]
    movem.l [a7]+,d3/a2
    movea.l [RectangleEdgesCall::BYTES,a6],a0
    HasRoom:
    movea.l [RectangleEdgesCall::EDGES,a6],a1
    movea.l [a1],a1
    adda.w [a0],a1
    addi.w #4 * POINT_BYTES,[a0]
    movea.l [RectangleEdgesCall::SHAPE,a6],a0
    move.l [a0],[a1]+
    move.w [a0],[a1]+
    move.w [Rectangle::RIGHT,a0],[a1]+
    move.w [Rectangle::BOTTOM,a0],[a1]+
    move.w [Rectangle::LEFT,a0],[a1]+
    move.l [Rectangle::BOTTOM,a0],[a1]+
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0010,a7
    jmp [a0]
.endproc
