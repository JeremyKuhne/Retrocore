; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's round rectangles, ovals and arcs ($407C8A-$40882F)
;;
;; A round rectangle is a rectangle with a quarter of an oval in each corner. An oval is one whose corners meet, and an
;; arc or a wedge is a part of an oval between two radii. So <DrawArc> draws them all, line by line, with an <OvalSides>
;; for the outside, and one more for the inside if the pen draws around it.
;;
;; An angle goes clockwise from straight up, 0 to 359, where 45 is the direction of the rectangle's top right corner.
;; *Inside Macintosh*, Volume I (INSIDEMAC1), lists the calls.

;; A whole turn, in degrees.
WHOLE_TURN = 360

;; A quarter of one.
QUARTER_TURN = 90

;; The parameters of <StdRRect>, from A6.
.enum RoundRectCall
    ;; The height and the width of the oval that the corners are of, a point.
    SIZE = 8
    ;; The rectangle.
    RECTANGLE = 12
    ;; The <Verb>, a byte.
    VERB = 16
.endenum

;; A walk down the lines of an oval, or of the round corners of a rectangle, which finds the oval's sides in each line.
;; It counts in half points: the square of half the height is the square of how far a line is from the middle and that
;; of how far the side is, times the height, by the width.
.enum OvalSides
    ;; The oval's first line: a word.
    TOP = 0
    ;; The line after its last: a word.
    BOTTOM = 2
    ;; How far the next line is from the middle, in half points, negative above it: a word.
    FROM_MIDDLE = 4
    ;; The first column, a fixed-point number.
    LEFT = 6
    ;; The column after the last, a fixed-point number.
    RIGHT = 10
    ;; The square of half the height less that of <OvalSides::FROM_MIDDLE>: a long.
    LIMIT = 14
    ;; The square of how far the sides are from the middle, in half points, times the height, by the width: a
    ;; fixed-point number of 8 bytes, half of them for the fraction, as the next two.
    SQUARE = 18
    ;; What that grows by when the sides go half a point further.
    STEP = 26
    ;; What <OvalSides::STEP> grows by then.
    STEP_STEP = 34
.endenum

;; Half a point, a fixed-point number.
HALF_POINT = $8000

;; The parameters of <StartOval>, from A6.
.enum StartOvalCall
    ;; The height of the corners' oval, a word.
    HEIGHT = 8
    ;; Its width, a word.
    WIDTH = 10
    ;; Where to write the <OvalSides>.
    OVAL = 12
    ;; The rectangle.
    RECTANGLE = 16
.endenum

;; The parameters of <MoveOval>, from A6.
.enum MoveOvalCall
    ;; The line, a word.
    LINE = 8
    ;; The <OvalSides>.
    OVAL = 10
.endenum

;; The frame of <StdOval> and <StdArc>, from A6.
.enum OvalSize
    ;; The rectangle's height and width, a point.
    SIZE = -4
    LOCALS = -4
.endenum

;; The parameters of <StdArc>, from A6.
.enum ArcCall
    ;; How far the arc goes, in degrees: a word.
    ANGLE = 8
    ;; The angle that it starts at: a word.
    START = 10
    ;; The oval's rectangle.
    RECTANGLE = 12
    ;; The <Verb>, a byte.
    VERB = 16
.endenum

;; The frame and the parameters of <AddOvalEdges>, from A6.
.enum OvalEdgesFrame
    ;; Where the edges' room in bytes is, a word.
    ROOM = 8
    ;; Where the number of bytes used is, a word.
    BYTES = 12
    ;; A handle to the edges.
    EDGES = 16
    ;; The height and the width of the corners' oval, a point.
    SIZE = 20
    ;; The rectangle.
    RECTANGLE = 24
    ;; An <OvalSides>.
    OVAL = -42
    ;; The line after the upper corners: a word.
    UPPER_END = -44
    ;; The first line of the lower corners: a word.
    LOWER_START = -46
    ;; The left side in the last line: a word.
    LEFT = -48
    ;; The right side in the last line: a word.
    RIGHT = -50
    LOCALS = -50
.endenum

;; The frame and the parameters of <DrawArc>, from A6. What says left or right is in columns from <ArcFrame::ORIGIN>.
.enum ArcFrame
    ;; The angle that the arc ends at: a word.
    END = -266
    ;; The line in the middle of the oval: a word.
    MIDDLE_LINE = -268
    ;; The column in the middle of it: a word.
    MIDDLE_COLUMN = -270
    ;; The oval's width: a word.
    WIDTH = -272
    ;; Its height: a word.
    HEIGHT = -274
    ;; How far across the left radius goes for each line down, a fixed-point number. In the upper half that is the
    ;; radius that the arc starts at, and in the lower half the one it ends at.
    LEFT_SLOPE = -278
    ;; The same for the right radius.
    RIGHT_SLOPE = -282
    ;; The column of the left radius in the line, a fixed-point number.
    LEFT_RADIUS = -286
    ;; The column of the right radius, a fixed-point number.
    RIGHT_RADIUS = -290
    ;; Negative if the left radius is in the half that is being drawn: a word.
    LEFT_SIDE = -292
    ;; Negative if the right radius is: a word.
    RIGHT_SIDE = -294
    ;; The outside's first column, or the left radius's if that is further right: a word.
    OUTER_LEFT = -296
    ;; The column after the outside's last, or the right radius's if that is further left: a word.
    OUTER_RIGHT = -298
    ;; The inside's first column, or the right radius's if that is further left: a word.
    INNER_LEFT = -300
    ;; The column after the inside's last, or the left radius's if that is further right: a word.
    INNER_RIGHT = -302
    LOCALS = -302
    ;; How far the arc goes, in degrees: a word.
    ANGLE = 8
    ;; The angle that it starts at: a word.
    START = 10
    ;; The pattern.
    PATTERN = 12
    ;; The mode: a word.
    MODE = 16
    ;; The height and the width of the corners' oval, a point.
    SIZE = 18
    ;; 1 to draw around the inside with the pen, or 0 to fill it: a byte.
    FRAMED = 22
    ;; The rectangle.
    RECTANGLE = 24
    ;; A <RegionMask> of the clipping region.
    CLIP_MASK = -24
    ;; One of the visible region.
    VISIBLE_MASK = -48
    ;; Where the registers are.
    STACK = -52
    ;; The pattern as <ExpandPattern> writes it.
    EXPANDED = -116
    ;; The part of the rectangle that can be seen.
    SEEN = -124
    ;; The rectangle inside the frame.
    INNER_BOX = -132
    ;; The <OvalSides> of its corners. With no frame, its first line is never reached.
    INNER = -174
    ;; The <OvalSides> of the outside.
    OUTER = -216
    ;; Which of the two regions aren't rectangles: a word, 2 for the clipping region and 4 for the visible one.
    REGIONS = -224
    ;; The address of the line's mask: which points the regions allow.
    MASK = -236
    ;; The column of the image that a mask starts at: a word.
    ORIGIN = -238
    ;; How many longs a mask has, less 1: a word.
    MASK_LONGS = -240
    ;; The address of the image's line, from <ArcFrame::ORIGIN> on.
    IMAGE_LINE = -244
    ;; The line that is being drawn: a word.
    LINE = -246
    ;; The routine for <DrawRun> that draws the mode.
    RUN = -250
    ;; The line after the upper corners: a word.
    UPPER_END = -252
    ;; The first line of the lower corners: a word.
    LOWER_START = -254
    ;; The port.
    PORT = -258
    ;; A5, which the drawing changes.
    A5 = -262
    ;; Not 0 if there is less than a whole turn: a byte.
    IS_PART = -263
    ;; Not 0 while the lines are in the upper half and the arc is in the lower one alone: a byte.
    IS_LOWER = -264
.endenum

;; Draws a round rectangle: the StdRRect trap. If a picture is kept, it goes in it, and if a region is open, the outside
;; of one that is framed goes in that.
;; In: 4(a7) = the height and the width of the corners' oval, two words, 8(a7) = the rectangle, 12(a7) = a <Verb>, a
;;   byte, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc StdRRect
    link a6,#0
    movem.l d7/a3-a4,-[a7]
    move.b [RoundRectCall::VERB,a6],d7
    jsr [KeepPort,pc]
    ble.w Draw
    move.b d7,-[a7]
    jsr [KeepVerb,pc]
    movea.l [DrawingPort::PICTURE,a3],a0
    movea.l [a0],a0
    move.l [RoundRectCall::SIZE,a6],d0
    cmp.l [PictureState::OVAL_SIZE,a0],d0
    beq KeepRectangle
    move.l d0,[PictureState::OVAL_SIZE,a0]
    move.l d0,-[a7]
    move.b #PictureCode::OVAL_SIZE,-[a7]
    jsr [KeepStackByte,pc]
    jsr [KeepLong,pc]
    KeepRectangle:
    moveq #PictureCode::ROUND_RECTANGLE,d0
    add.w d7,d0
    move.b d0,-[a7]
    move.l [RoundRectCall::RECTANGLE,a6],-[a7]
    jsr [KeepShape,pc]
    Draw:
    move.l [RoundRectCall::RECTANGLE,a6],-[a7]
    tst.b d7
    bne Fill
    tst.l [DrawingPort::REGION,a3]
    beq Frame
    move.l [RoundRectCall::RECTANGLE,a6],-[a7]
    move.l [RoundRectCall::SIZE,a6],-[a7]
    move.l [QuickDrawGlobals::EDGES,a4],-[a7]
    pea [QuickDrawGlobals::EDGE_BYTES,a4]
    pea [QuickDrawGlobals::EDGE_ROOM,a4]
    jsr [AddOvalEdges,pc]
    Frame:
    move.b #1,-[a7] ; framed
    bra DrawAll
    Fill:
    clr.b -[a7] ; not framed
    DrawAll:
    move.l [RoundRectCall::SIZE,a6],-[a7]
    jsr [PushVerbPattern,pc]
    clr.w -[a7]
    move.w #WHOLE_TURN,-[a7]
    jsr [DrawArc,pc]
    movem.l [a7]+,d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000A,a7
    jmp [a0]
.endproc

;; Has the port's own routine, or <StdRRect>, draw a round rectangle.
;; In: d0 = a <Verb>, a byte, 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle,
;;   a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc CallRoundRectRoutine
    movea.l [a7]+,a0
    move.l [a7]+,d1
    movea.l [a7]+,a1
    move.b d0,-[a7]
    move.l a1,-[a7]
    move.l d1,-[a7]
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    lea [StdRRect,pc],a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::ROUND_RECTANGLE,a0],a0
    Call:
    jmp [a0]
.endproc

;; Draws around a round rectangle's inside with the pen: the FrameRoundRect trap.
;; In: 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc FrameRoundRect
    moveq #Verb::FRAME,d0
    jmp [CallRoundRectRoutine,pc]
.endproc

;; Fills a round rectangle with the pen's pattern and mode: the PaintRoundRect trap.
;; In: 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc PaintRoundRect
    moveq #Verb::PAINT,d0
    jmp [CallRoundRectRoutine,pc]
.endproc

;; Fills a round rectangle with the background's pattern: the EraseRoundRect trap.
;; In: 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc EraseRoundRect
    moveq #Verb::ERASE,d0
    jmp [CallRoundRectRoutine,pc]
.endproc

;; Inverts a round rectangle: the InverRoundRect trap.
;; In: 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc InverRoundRect
    moveq #Verb::INVERT,d0
    jmp [CallRoundRectRoutine,pc]
.endproc

;; Fills a round rectangle with a pattern: the FillRoundRect trap.
;; In: 4(a7) = the pattern's address, 8(a7) = the height and the width of its corners' oval, two words, 12(a7) = the
;;   rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
FillRoundRect:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::FILL_PATTERN,a0],a0
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    moveq #Verb::FILL,d0
    jmp [CallRoundRectRoutine,pc]

;; Draws an oval: the StdOval trap. If a picture is kept, it goes in it, and if a region is open, the outside of one
;; that is framed goes in that.
;; In: 4(a7) = its rectangle, 8(a7) = a <Verb>, a byte, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc StdOval
    link a6,#OvalSize::LOCALS
    movem.l d7/a3-a4,-[a7]
    move.b [ShapeCall::VERB,a6],d7
    jsr [KeepPort,pc]
    ble.w Draw
    move.b d7,-[a7]
    jsr [KeepVerb,pc]
    moveq #PictureCode::OVAL,d0
    add.w d7,d0
    move.b d0,-[a7]
    move.l [ShapeCall::RECTANGLE,a6],-[a7]
    jsr [KeepShape,pc]
    Draw:
    movea.l [ShapeCall::RECTANGLE,a6],a0
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    move.w d0,[OvalSize::SIZE + Point::ACROSS,a6]
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    move.w d0,[OvalSize::SIZE,a6]
    move.l a0,-[a7]
    tst.b d7
    bne Fill
    tst.l [DrawingPort::REGION,a3]
    beq Frame
    move.l a0,-[a7]
    move.l [OvalSize::SIZE,a6],-[a7]
    move.l [QuickDrawGlobals::EDGES,a4],-[a7]
    pea [QuickDrawGlobals::EDGE_BYTES,a4]
    pea [QuickDrawGlobals::EDGE_ROOM,a4]
    jsr [AddOvalEdges,pc]
    Frame:
    move.b #1,-[a7]
    bra DrawAll
    Fill:
    clr.b -[a7]
    DrawAll:
    move.l [OvalSize::SIZE,a6],-[a7]
    jsr [PushVerbPattern,pc]
    clr.w -[a7]
    move.w #WHOLE_TURN,-[a7]
    jsr [DrawArc,pc]
    movem.l [a7]+,d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Has the port's own routine, or <StdOval>, draw an oval.
;; In: d0 = a <Verb>, a byte, 4(a7) = the oval's rectangle, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc CallOvalRoutine
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.b d0,-[a7]
    move.l a1,-[a7]
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    lea [StdOval,pc],a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::OVAL,a0],a0
    Call:
    jmp [a0]
.endproc

;; Draws around an oval's inside with the pen: the FrameOval trap.
;; In: 4(a7) = the oval's rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc FrameOval
    moveq #Verb::FRAME,d0
    jmp [CallOvalRoutine,pc]
.endproc

;; Fills an oval with the pen's pattern and mode: the PaintOval trap.
;; In: 4(a7) = the oval's rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc PaintOval
    moveq #Verb::PAINT,d0
    jmp [CallOvalRoutine,pc]
.endproc

;; Fills an oval with the background's pattern: the EraseOval trap.
;; In: 4(a7) = the oval's rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc EraseOval
    moveq #Verb::ERASE,d0
    jmp [CallOvalRoutine,pc]
.endproc

;; Inverts an oval: the InverOval trap.
;; In: 4(a7) = the oval's rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc InverOval
    moveq #Verb::INVERT,d0
    jmp [CallOvalRoutine,pc]
.endproc

;; Fills an oval with a pattern: the FillOval trap.
;; In: 4(a7) = the pattern's address, 8(a7) = the oval's rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
FillOval:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::FILL_PATTERN,a0],a0
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    moveq #Verb::FILL,d0
    jmp [CallOvalRoutine,pc]

;; Adds an oval, or a round rectangle, to a region's edges, as <AddLineEdges> does for a line.
;; In: 4(a7) = where the edges' room in bytes is, a word, 8(a7) = where the number of bytes used is, a word, 12(a7) = a
;; handle to the edges, 16(a7) = the height and the width of the corners' oval, two words, 20(a7) = the rectangle
;; Out: a7 = after the five
;; Keeps: d0-d7, a1-a6
.proc AddOvalEdges
    link a6,#OvalEdgesFrame::LOCALS
    movem.l d0-d7/a1-a5,-[a7]

    ; A2 is where the edges start, A3 the next one and A1 the end of their room.
    movea.l [OvalEdgesFrame::EDGES,a6],a3
    movea.l [a3],a3
    movea.l a3,a2
    movea.l [OvalEdgesFrame::BYTES,a6],a0
    adda.w [a0],a3
    movea.l a2,a1
    movea.l [OvalEdgesFrame::ROOM,a6],a0
    adda.w [a0],a1
    move.l [OvalEdgesFrame::RECTANGLE,a6],-[a7]
    pea [OvalEdgesFrame::OVAL,a6]
    move.w [OvalEdgesFrame::SIZE + Point::ACROSS,a6],-[a7]
    move.w [OvalEdgesFrame::SIZE,a6],-[a7]
    jsr [StartOval,pc]
    move.w [OvalEdgesFrame::OVAL + OvalSides::LEFT,a6],[OvalEdgesFrame::LEFT,a6]
    move.w [OvalEdgesFrame::OVAL + OvalSides::RIGHT,a6],[OvalEdgesFrame::RIGHT,a6]
    move.w [OvalEdgesFrame::SIZE,a6],d0
    asr.w #1,d0
    add.w [OvalEdgesFrame::OVAL,a6],d0
    move.w d0,[OvalEdgesFrame::UPPER_END,a6]
    movea.l [OvalEdgesFrame::RECTANGLE,a6],a0
    add.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    sub.w [OvalEdgesFrame::SIZE,a6],d0
    move.w d0,[OvalEdgesFrame::LOWER_START,a6]

    ; The first line has both sides.
    move.w [OvalEdgesFrame::OVAL,a6],d6
    move.w [OvalEdgesFrame::LEFT,a6],d5
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::RIGHT,a6],d5
    jsr [AddEdgePoint,pc]

    ; In the corners' lines, a side that moves adds an edge from the new column to the old one.
    NextLine:
    cmp.w [OvalEdgesFrame::UPPER_END,a6],d6
    blt Corners
    cmp.w [OvalEdgesFrame::LOWER_START,a6],d6
    blt CountLine
    Corners:
    pea [OvalEdgesFrame::OVAL,a6]
    move.w d6,-[a7]
    jsr [MoveOval,pc]
    move.w [OvalEdgesFrame::OVAL + OvalSides::LEFT,a6],d5
    cmp.w [OvalEdgesFrame::LEFT,a6],d5
    beq CheckRight
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::LEFT,a6],d5
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::OVAL + OvalSides::LEFT,a6],[OvalEdgesFrame::LEFT,a6]
    CheckRight:
    move.w [OvalEdgesFrame::OVAL + OvalSides::RIGHT,a6],d5
    cmp.w [OvalEdgesFrame::RIGHT,a6],d5
    beq CountLine
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::RIGHT,a6],d5
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::OVAL + OvalSides::RIGHT,a6],[OvalEdgesFrame::RIGHT,a6]
    CountLine:
    addq.w #1,d6
    cmp.w [OvalEdgesFrame::OVAL + OvalSides::BOTTOM,a6],d6
    blt NextLine

    ; The line after the last has both sides too.
    move.w [OvalEdgesFrame::LEFT,a6],d5
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::RIGHT,a6],d5
    jsr [AddEdgePoint,pc]
    suba.l a2,a3
    movea.l [OvalEdgesFrame::BYTES,a6],a0
    move.w a3,[a0]
    movem.l [a7]+,d0-d7/a1-a5
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0014,a7
    jmp [a0]
.endproc

;; Adds a point to the edges of <AddOvalEdges>. If the last one is the same, takes that away instead, as the two change
;; nothing.
;; In: d5 = its column, a word, d6 = its line, a word, a1 = the end of the edges' room, a2 = where they start, a3 = the
;;   next one, a6 = <AddOvalEdges>'s frame
;; Out: a1-a3 = the same after it
;; Keeps: d0-d7, a4-a7
.proc AddEdgePoint
    cmpa.l a1,a3
    blt HasRoom
    suba.l a2,a3
    suba.l a2,a1
    adda.w #MORE_RECTANGLE_ROOM,a1
    movem.l d0-d7/a0-a3,-[a7]
    movea.l [OvalEdgesFrame::ROOM,a6],a0
    move.w a1,[a0]
    move.l [OvalEdgesFrame::EDGES,a6],-[a7]
    move.w a1,-[a7]
    jsr [SetBlockSize,pc]
    movem.l [a7]+,d0-d7/a0-a3
    movea.l [OvalEdgesFrame::EDGES,a6],a2
    movea.l [a2],a2
    adda.l a2,a3
    adda.l a2,a1
    HasRoom:
    cmpa.l a2,a3
    beq Add
    cmp.w [-2,a3],d5
    bne Add
    cmp.w [-4,a3],d6
    bne Add
    subq.w #4,a3
    rts
    Add:
    move.w d6,[a3]+
    move.w d5,[a3]+
    rts
.endproc

;; Draws an arc or a wedge of an oval: the StdArc trap. If a picture is kept, it goes in it.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's
;;   rectangle, 12(a7) = a <Verb>, a byte, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
.proc StdArc
    link a6,#OvalSize::LOCALS
    movem.l d4/d7/a3-a4,-[a7]
    move.b [ArcCall::VERB,a6],d7
    jsr [KeepPort,pc]
    ble.w Draw
    move.b d7,-[a7]
    jsr [KeepVerb,pc]
    moveq #PictureCode::ARC,d0
    add.w d7,d0
    move.b d0,-[a7]
    move.l [ArcCall::RECTANGLE,a6],-[a7]
    jsr [KeepShape,pc]
    move.w [ArcCall::START,a6],-[a7]
    jsr [KeepWord,pc]
    move.w [ArcCall::ANGLE,a6],-[a7]
    jsr [KeepWord,pc]
    Draw:
    movea.l [ArcCall::RECTANGLE,a6],a0
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    move.w d0,[OvalSize::SIZE + Point::ACROSS,a6]
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    move.w d0,[OvalSize::SIZE,a6]
    move.l a0,-[a7]
    tst.b d7
    bne Fill
    move.b #1,-[a7] ; framed
    bra HasFramed
    Fill:
    clr.b -[a7] ; not framed
    HasFramed:
    move.l [OvalSize::SIZE,a6],-[a7]
    jsr [PushVerbPattern,pc]
    move.w [ArcCall::START,a6],-[a7]
    move.w [ArcCall::ANGLE,a6],-[a7]
    jsr [DrawArc,pc]
    movem.l [a7]+,d4/d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000A,a7
    jmp [a0]
.endproc

;; Has the port's own routine, or <StdArc>, draw a wedge of an oval.
;; In: d0 = a <Verb>, a byte, 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7)
;;   = the oval's rectangle, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc CallArcRoutine
    movea.l [a7]+,a0
    move.l [a7]+,d1
    movea.l [a7]+,a1
    move.b d0,-[a7]
    move.l a1,-[a7]
    move.l d1,-[a7]
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    lea [StdArc,pc],a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::ARC,a0],a0
    Call:
    jmp [a0]
.endproc

;; Draws an arc with the pen, on the inside of the oval: the FrameArc trap.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc FrameArc
    moveq #Verb::FRAME,d0
    jmp [CallArcRoutine,pc]
.endproc

;; Fills a wedge of an oval with the pen's pattern and mode: the PaintArc trap.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc PaintArc
    moveq #Verb::PAINT,d0
    jmp [CallArcRoutine,pc]
.endproc

;; Fills a wedge of an oval with the background's pattern: the EraseArc trap.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc EraseArc
    moveq #Verb::ERASE,d0
    jmp [CallArcRoutine,pc]
.endproc

;; Inverts a wedge of an oval: the InverArc trap.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc InverArc
    moveq #Verb::INVERT,d0
    jmp [CallArcRoutine,pc]
.endproc

;; Fills a wedge of an oval with a pattern: the FillArc trap.
;; In: 4(a7) = the pattern's address, 8(a7) = how far it goes, in degrees, a word, 10(a7) = the angle it starts at, a
;;   word, 12(a7) = the oval's rectangle
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
FillArc:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::FILL_PATTERN,a0],a0
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    moveq #Verb::FILL,d0
    jmp [CallArcRoutine,pc]

;; Draws a pattern in an arc of an oval or of a round rectangle, or around its inside with the pen, unless that is
;; hidden.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the pattern's
;;   address, 12(a7) = the mode, a word, 14(a7) = the height and the width of the corners' oval, two words, 18(a7) = 1
;;   to draw around the inside, or 0 to fill it, a byte, 20(a7) = the rectangle, a5 = where the address of
;;   <QuickDrawGlobals> is
;; Out: a7 = after the seven
;; Keeps: d0-d7, a1-a6
.proc DrawArc
    link a6,#ArcFrame::LOCALS
    movem.l d0-d7/a1-a5,-[a7]
    move.l a7,[ArcFrame::STACK,a6]
    move.l a5,[ArcFrame::A5,a6]
    movea.l [a5],a0
    movea.l [a0],a3
    tst.w [DrawingPort::PEN_VISIBLE,a3]
    blt.w Done
    move.l a3,[ArcFrame::PORT,a6]
    move.w [ArcFrame::ANGLE,a6],d0
    beq.w Done
    bpl.w Forward
    add.w d0,[ArcFrame::START,a6]
    neg.w d0
    move.w d0,[ArcFrame::ANGLE,a6]
    Forward:
    cmpi.w #WHOLE_TURN,d0
    slt [ArcFrame::IS_PART,a6]
    moveq #-8,d0 ; all but the lowest three bits
    and.w [ArcFrame::MODE,a6],d0
    cmpi.w #Mode::PATTERN,d0
    bne.w Done

    ; What the port's colors make of the pattern and the mode.
    move.w [ArcFrame::MODE,a6],-[a7]
    move.l [ArcFrame::PATTERN,a6],-[a7]
    jsr [ColorPattern,pc]
    move.l [a7]+,[ArcFrame::PATTERN,a6]
    move.w [a7]+,[ArcFrame::MODE,a6]
    movea.l [ArcFrame::PORT,a6],a5
    movea.l [DrawingPort::CLIP,a5],a2
    movea.l [a2],a2
    movea.l [DrawingPort::VISIBLE,a5],a3
    movea.l [a3],a3

    ; What can be seen.
    move.l [ArcFrame::RECTANGLE,a6],-[a7]
    pea [DrawingPort::BITS + BitMap::BOUNDS,a5]
    pea [Region::BOX,a2]
    pea [Region::BOX,a3]
    move.w #4,-[a7]
    pea [ArcFrame::SEEN,a6]
    jsr [IntersectRectangles,pc]
    beq.w Done
    clr.b [ArcFrame::IS_LOWER,a6]
    tst.b [ArcFrame::IS_PART,a6]
    beq.w StartOvals

    ; An arc has two radii, at its angles from 0 to 359.
    move.w [ArcFrame::START,a6],d0
    ext.l d0
    divs #WHOLE_TURN,d0
    swap d0
    tst.w d0
    bpl HasStart
    addi.w #WHOLE_TURN,d0
    HasStart:
    move.w d0,[ArcFrame::START,a6]
    add.w [ArcFrame::ANGLE,a6],d0
    cmpi.w #WHOLE_TURN,d0
    blt HasEnd
    subi.w #WHOLE_TURN,d0
    HasEnd:
    move.w d0,[ArcFrame::END,a6]

    ; The middle and the size.
    movea.l [ArcFrame::RECTANGLE,a6],a0
    move.w [a0],d0
    add.w [Rectangle::BOTTOM,a0],d0
    asr.w #1,d0
    move.w d0,[ArcFrame::MIDDLE_LINE,a6]
    move.w [Rectangle::LEFT,a0],d0
    add.w [Rectangle::RIGHT,a0],d0
    asr.w #1,d0
    move.w d0,[ArcFrame::MIDDLE_COLUMN,a6]
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    move.w d0,[ArcFrame::WIDTH,a6]
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    move.w d0,[ArcFrame::HEIGHT,a6]

    ; The slopes of the two radii, for the oval that the rectangle makes of a circle.
    clr.l -[a7]
    move.w [ArcFrame::WIDTH,a6],-[a7]
    move.w [ArcFrame::HEIGHT,a6],-[a7]
    jsr [FixRatioRoutine,pc]
    move.l [a7]+,d7
    clr.l -[a7]
    move.w [ArcFrame::START,a6],-[a7]
    jsr [SlopeFromAngle,pc]
    move.l [a7]+,d0
    clr.l -[a7]
    move.l d0,-[a7]
    move.l d7,-[a7]
    jsr [FixMulRoutine,pc]
    move.l [a7]+,[ArcFrame::LEFT_SLOPE,a6]
    clr.l -[a7]
    move.w [ArcFrame::END,a6],-[a7]
    jsr [SlopeFromAngle,pc]
    move.l [a7]+,d0
    clr.l -[a7]
    move.l d0,-[a7]
    move.l d7,-[a7]
    jsr [FixMulRoutine,pc]
    move.l [a7]+,[ArcFrame::RIGHT_SLOPE,a6]

    ; Where the two are in the oval's first line: the middle less the slope times half the height.
    move.w [ArcFrame::MIDDLE_COLUMN,a6],d6
    swap d6
    clr.w d6
    move.w [ArcFrame::HEIGHT,a6],d7
    lsr.w #1,d7
    move.w [ArcFrame::LEFT_SLOPE + 2,a6],d0
    mulu d7,d0
    move.l d0,[ArcFrame::LEFT_RADIUS,a6]
    move.w [ArcFrame::LEFT_SLOPE,a6],d0
    muls d7,d0
    add.w d0,[ArcFrame::LEFT_RADIUS,a6]
    move.l d6,d0
    sub.l [ArcFrame::LEFT_RADIUS,a6],d0
    move.l d0,[ArcFrame::LEFT_RADIUS,a6]
    move.w [ArcFrame::RIGHT_SLOPE + 2,a6],d0
    mulu d7,d0
    move.l d0,[ArcFrame::RIGHT_RADIUS,a6]
    move.w [ArcFrame::RIGHT_SLOPE,a6],d0
    muls d7,d0
    add.w d0,[ArcFrame::RIGHT_RADIUS,a6]
    sub.l [ArcFrame::RIGHT_RADIUS,a6],d6
    move.l d6,[ArcFrame::RIGHT_RADIUS,a6]

    ; Which half each is in: how far its angle is from a quarter of a turn, or from three, negative if it is above them.
    move.w [ArcFrame::START,a6],d0
    cmpi.w #2 * QUARTER_TURN,d0
    bge StartsLeft
    subi.w #QUARTER_TURN,d0
    bra HasLeftSide
    StartsLeft:
    subi.w #3 * QUARTER_TURN,d0
    neg.w d0
    HasLeftSide:
    move.w d0,[ArcFrame::LEFT_SIDE,a6]
    move.w [ArcFrame::END,a6],d0
    cmpi.w #2 * QUARTER_TURN,d0
    bge EndsLeft
    subi.w #QUARTER_TURN,d0
    bra HasRightSide
    EndsLeft:
    subi.w #3 * QUARTER_TURN,d0
    neg.w d0
    HasRightSide:
    move.w d0,[ArcFrame::RIGHT_SIDE,a6]

    ; With no more than half a turn, the upper half can be empty.
    move.w [ArcFrame::ANGLE,a6],d0
    cmpi.w #2 * QUARTER_TURN,d0
    bgt StartOvals
    blt LessThanHalf
    cmpi.w #QUARTER_TURN,[ArcFrame::START,a6]
    seq [ArcFrame::IS_LOWER,a6]
    bra StartOvals
    LessThanHalf:
    move.w [ArcFrame::LEFT_SIDE,a6],d0
    or.w [ArcFrame::RIGHT_SIDE,a6],d0
    spl [ArcFrame::IS_LOWER,a6]

    ; The outside, and the inside if the pen has room to draw around it.
    StartOvals:
    move.l [ArcFrame::RECTANGLE,a6],-[a7]
    pea [ArcFrame::OUTER,a6]
    move.w [ArcFrame::SIZE + Point::ACROSS,a6],-[a7]
    move.w [ArcFrame::SIZE,a6],-[a7]
    jsr [StartOval,pc]
    move.w [ArcFrame::SIZE,a6],d0
    asr.w #1,d0
    add.w [ArcFrame::OUTER,a6],d0
    move.w d0,[ArcFrame::UPPER_END,a6]
    movea.l [ArcFrame::RECTANGLE,a6],a0
    add.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    sub.w [ArcFrame::SIZE,a6],d0
    move.w d0,[ArcFrame::LOWER_START,a6]
    move.w #REGION_END,[ArcFrame::INNER,a6]
    tst.b [ArcFrame::FRAMED,a6]
    beq FindOrigin
    movea.l [ArcFrame::RECTANGLE,a6],a0
    move.w [a0],d2
    add.w [DrawingPort::PEN_SIZE,a5],d2
    move.w [Rectangle::BOTTOM,a0],d3
    sub.w [DrawingPort::PEN_SIZE,a5],d3
    cmp.w d3,d2
    bge FindOrigin
    move.w [Rectangle::LEFT,a0],d0
    add.w [DrawingPort::PEN_SIZE + Point::ACROSS,a5],d0
    move.w [Rectangle::RIGHT,a0],d1
    sub.w [DrawingPort::PEN_SIZE + Point::ACROSS,a5],d1
    cmp.w d1,d0
    bge FindOrigin
    move.w d0,[ArcFrame::INNER_BOX + Rectangle::LEFT,a6]
    move.w d1,[ArcFrame::INNER_BOX + Rectangle::RIGHT,a6]
    move.w d2,[ArcFrame::INNER_BOX,a6]
    move.w d3,[ArcFrame::INNER_BOX + Rectangle::BOTTOM,a6]
    pea [ArcFrame::INNER_BOX,a6]
    pea [ArcFrame::INNER,a6]
    move.w [ArcFrame::SIZE + Point::ACROSS,a6],d0
    sub.w [DrawingPort::PEN_SIZE + Point::ACROSS,a5],d0
    sub.w [DrawingPort::PEN_SIZE + Point::ACROSS,a5],d0
    move.w d0,-[a7]
    move.w [ArcFrame::SIZE,a6],d0
    sub.w [DrawingPort::PEN_SIZE,a5],d0
    sub.w [DrawingPort::PEN_SIZE,a5],d0
    move.w d0,-[a7]
    jsr [StartOval,pc]

    ; The masks, as in <DrawLine>.
    FindOrigin:
    pea [ArcFrame::SEEN,a6]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a5],-[a7]
    movea.l [ArcFrame::A5,a6],a5
    jsr [ShieldCursorTrap,pc]
    movea.l [ArcFrame::PORT,a6],a5
    movem.w [ArcFrame::SEEN,a6],d1-d4 ; not used
    move.w #FIRST_LINE,[ArcFrame::CLIP_MASK + RegionMask::LINE,a6]
    move.w #FIRST_LINE,[ArcFrame::VISIBLE_MASK + RegionMask::LINE,a6]
    move.w #REGION_END,[ArcFrame::CLIP_MASK + RegionMask::NEXT_LINE,a6]
    move.w #REGION_END,[ArcFrame::VISIBLE_MASK + RegionMask::NEXT_LINE,a6]
    move.w [ArcFrame::SEEN + Rectangle::LEFT,a6],d2
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    andi.w #$FFF0,d2
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    move.w d2,[ArcFrame::ORIGIN,a6]
    move.w [ArcFrame::SEEN + Rectangle::RIGHT,a6],d0
    sub.w d2,d0
    lsr.w #5,d0
    move.w d0,[ArcFrame::MASK_LONGS,a6]
    NextMaskLong:
    clr.l -[a7]
    dbf d0,NextMaskLong
    move.l a7,[ArcFrame::MASK,a6]
    clr.w [ArcFrame::REGIONS,a6]
    cmpi.w #RECTANGLE_REGION_BYTES,[a2]
    beq CheckVisible
    addq.w #2,[ArcFrame::REGIONS,a6]
    movea.l a2,a0
    lea [ArcFrame::CLIP_MASK,a6],a1
    move.w [ArcFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [ArcFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [ArcFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]
    CheckVisible:
    cmpi.w #RECTANGLE_REGION_BYTES,[a3]
    beq MasksStarted
    addq.w #4,[ArcFrame::REGIONS,a6]
    movea.l a3,a0
    lea [ArcFrame::VISIBLE_MASK,a6],a1
    move.w [ArcFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [ArcFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [ArcFrame::ORIGIN,a6],d2
    jsr [StartRegionMask,pc]
    MasksStarted:
    tst.w [ArcFrame::REGIONS,a6]
    bne FindLine

    ; Only rectangles: one mask serves for all lines.
    movea.l [ArcFrame::MASK,a6],a0
    move.w [ArcFrame::SEEN + Rectangle::LEFT,a6],d3
    sub.w [ArcFrame::ORIGIN,a6],d3
    move.w [ArcFrame::SEEN + Rectangle::RIGHT,a6],d4
    sub.w [ArcFrame::ORIGIN,a6],d4
    jsr [InvertColumns,pc]
    FindLine:
    move.w [ArcFrame::SEEN,a6],d1
    sub.w [DrawingPort::BITS + BitMap::BOUNDS,a5],d1
    mulu [DrawingPort::BITS + BitMap::ROW_BYTES,a5],d1
    add.l [DrawingPort::BITS,a5],d1
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    lsr.w #3,d2
    ext.l d2
    add.l d2,d1
    move.l d1,[ArcFrame::IMAGE_LINE,a6]
    clr.l d7
    move.w [ArcFrame::MODE,a6],d2
    bclr #2,d2 ; <Mode::NOT>
    beq HasInversion
    not.l d7
    HasInversion:
    jsr [SelectMaskedRun,pc]
    move.l a0,[ArcFrame::RUN,a6]
    move.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    movea.l [ArcFrame::PATTERN,a6],a0
    lea [ArcFrame::EXPANDED,a6],a1
    movea.l [ArcFrame::A5,a6],a5
    jsr [ExpandPattern,pc]
    movea.l [ArcFrame::PORT,a6],a5
    moveq #$0F,d7
    and.w [ArcFrame::SEEN,a6],d7
    lsl.w #2,d7
    move.l [ArcFrame::EXPANDED,a6,d7.w],d6
    move.w [ArcFrame::ORIGIN,a6],d1
    sub.w d1,[ArcFrame::SEEN + Rectangle::LEFT,a6]
    sub.w d1,[ArcFrame::SEEN + Rectangle::RIGHT,a6]
    sub.w d1,[ArcFrame::OUTER + OvalSides::LEFT,a6]
    sub.w d1,[ArcFrame::OUTER + OvalSides::RIGHT,a6]
    sub.w d1,[ArcFrame::INNER + OvalSides::LEFT,a6]
    sub.w d1,[ArcFrame::INNER + OvalSides::RIGHT,a6]
    sub.w d1,[ArcFrame::LEFT_RADIUS,a6]
    sub.w d1,[ArcFrame::RIGHT_RADIUS,a6]

    ; From the oval's first line on, even if it can't be seen.
    move.w [ArcFrame::OUTER,a6],[ArcFrame::LINE,a6]
    NextLine:
    move.w [ArcFrame::LINE,a6],d0
    cmp.w [ArcFrame::UPPER_END,a6],d0
    blt Corners
    cmp.w [ArcFrame::LOWER_START,a6],d0
    blt CheckMiddle
    Corners:
    pea [ArcFrame::OUTER,a6]
    move.w d0,-[a7]
    jsr [MoveOval,pc]
    pea [ArcFrame::INNER,a6]
    move.w d0,-[a7]
    jsr [MoveOval,pc]

    ; In the middle, what was in the half that is being drawn isn't any more, and left and right change places.
    CheckMiddle:
    cmp.w [ArcFrame::MIDDLE_LINE,a6],d0
    bne CheckLine
    tst.b [ArcFrame::IS_PART,a6]
    beq CheckLine
    neg.w [ArcFrame::LEFT_SIDE,a6]
    neg.w [ArcFrame::RIGHT_SIDE,a6]
    clr.b [ArcFrame::IS_LOWER,a6]
    move.w [ArcFrame::ANGLE,a6],d0
    cmpi.w #2 * QUARTER_TURN,d0
    bgt SwapRadii
    blt UnderHalf
    cmpi.w #3 * QUARTER_TURN,[ArcFrame::START,a6]
    bne SwapRadii
    bra.w Drawn
    UnderHalf:
    move.w [ArcFrame::LEFT_SIDE,a6],d0
    or.w [ArcFrame::RIGHT_SIDE,a6],d0
    bpl.w Drawn
    SwapRadii:
    move.w [ArcFrame::LEFT_SIDE,a6],d0
    move.w [ArcFrame::RIGHT_SIDE,a6],[ArcFrame::LEFT_SIDE,a6]
    move.w d0,[ArcFrame::RIGHT_SIDE,a6]
    move.l [ArcFrame::LEFT_RADIUS,a6],d0
    move.l [ArcFrame::RIGHT_RADIUS,a6],[ArcFrame::LEFT_RADIUS,a6]
    move.l d0,[ArcFrame::RIGHT_RADIUS,a6]
    move.l [ArcFrame::LEFT_SLOPE,a6],d0
    move.l [ArcFrame::RIGHT_SLOPE,a6],[ArcFrame::LEFT_SLOPE,a6]
    move.l d0,[ArcFrame::RIGHT_SLOPE,a6]
    move.w [ArcFrame::LINE,a6],d0
    CheckLine:
    cmp.w [ArcFrame::SEEN,a6],d0
    blt.w CountLine
    tst.b [ArcFrame::IS_LOWER,a6]
    bne.w NextPatternLine
    jsr [MaskLine,pc]
    tst.b [ArcFrame::IS_PART,a6]
    bne CutOutside
    move.w [ArcFrame::LINE,a6],d0
    cmp.w [ArcFrame::INNER,a6],d0
    blt.w WholeLine
    cmp.w [ArcFrame::INNER + OvalSides::BOTTOM,a6],d0
    bge.w WholeLine
    bra.w WholeWithInside

    ; A part of the oval: the radii in this half cut the outside, and the inside of a frame.
    CutOutside:
    move.w [ArcFrame::OUTER + OvalSides::LEFT,a6],d1
    tst.w [ArcFrame::LEFT_SIDE,a6]
    bpl HasOuterLeft
    cmp.w [ArcFrame::LEFT_RADIUS,a6],d1
    bge HasOuterLeft
    move.w [ArcFrame::LEFT_RADIUS,a6],d1
    HasOuterLeft:
    move.w d1,[ArcFrame::OUTER_LEFT,a6]
    move.w [ArcFrame::OUTER + OvalSides::RIGHT,a6],d2
    tst.w [ArcFrame::RIGHT_SIDE,a6]
    bpl HasOuterRight
    cmp.w [ArcFrame::RIGHT_RADIUS,a6],d2
    ble HasOuterRight
    move.w [ArcFrame::RIGHT_RADIUS,a6],d2
    HasOuterRight:
    move.w d2,[ArcFrame::OUTER_RIGHT,a6]
    move.w [ArcFrame::LINE,a6],d0
    cmp.w [ArcFrame::INNER,a6],d0
    blt.w NoInside
    cmp.w [ArcFrame::INNER + OvalSides::BOTTOM,a6],d0
    bge.w NoInside
    move.w [ArcFrame::INNER + OvalSides::LEFT,a6],d0
    tst.w [ArcFrame::RIGHT_SIDE,a6]
    bpl HasInnerLeft
    cmp.w [ArcFrame::RIGHT_RADIUS,a6],d0
    ble HasInnerLeft
    move.w [ArcFrame::RIGHT_RADIUS,a6],d0
    HasInnerLeft:
    move.w d0,[ArcFrame::INNER_LEFT,a6]
    move.w [ArcFrame::INNER + OvalSides::RIGHT,a6],d0
    tst.w [ArcFrame::LEFT_SIDE,a6]
    bpl HasInnerRight
    cmp.w [ArcFrame::LEFT_RADIUS,a6],d0
    bge HasInnerRight
    move.w [ArcFrame::LEFT_RADIUS,a6],d0
    HasInnerRight:
    move.w d0,[ArcFrame::INNER_RIGHT,a6]
    cmp.w d2,d1
    bge AroundInside

    ; The arc is between the radii, or they don't cut this line: what is left of the inside, and what is right of it.
    move.w [ArcFrame::INNER_LEFT,a6],d2
    bsr DrawColumns
    move.w [ArcFrame::INNER_RIGHT,a6],d1
    move.w [ArcFrame::OUTER_RIGHT,a6],d2
    bra.w DrawLast

    ; The radii have changed sides. An arc of more than half a turn is then what is left of the right radius, and what
    ; is right of the left one.
    AroundInside:
    move.w [ArcFrame::LEFT_SIDE,a6],d0
    and.w [ArcFrame::RIGHT_SIDE,a6],d0
    bpl.w NextPatternLine
    cmpi.w #2 * QUARTER_TURN,[ArcFrame::ANGLE,a6]
    ble.w NextPatternLine
    cmp.w [ArcFrame::INNER_LEFT,a6],d2
    bne CheckInnerRight
    move.w [ArcFrame::INNER + OvalSides::LEFT,a6],d2
    bra.w DrawMiddle
    CheckInnerRight:
    move.w [ArcFrame::OUTER_LEFT,a6],d0
    cmp.w [ArcFrame::INNER_RIGHT,a6],d0
    bne DrawSides
    move.w [ArcFrame::INNER + OvalSides::RIGHT,a6],d1
    move.w [ArcFrame::OUTER_RIGHT,a6],d2
    DrawMiddle:
    bsr DrawColumns
    DrawSides:
    move.w [ArcFrame::OUTER + OvalSides::LEFT,a6],d1
    move.w [ArcFrame::INNER_LEFT,a6],d2
    bsr DrawColumns
    move.w [ArcFrame::INNER_RIGHT,a6],d1
    move.w [ArcFrame::OUTER + OvalSides::RIGHT,a6],d2
    bra DrawLast

    ; Draws the line from the column D1 to before D2.
    DrawColumns:
    movea.l [ArcFrame::RUN,a6],a0
    movea.l [ArcFrame::IMAGE_LINE,a6],a1
    movea.l [ArcFrame::MASK,a6],a2
    lea [ArcFrame::SEEN,a6],a3
    jmp [DrawRun,pc]

    ; A line without an inside.
    NoInside:
    cmp.w d2,d1
    blt DrawLast
    move.w [ArcFrame::LEFT_SIDE,a6],d0
    and.w [ArcFrame::RIGHT_SIDE,a6],d0
    bpl.w NextPatternLine
    cmpi.w #2 * QUARTER_TURN,[ArcFrame::ANGLE,a6]
    ble NextPatternLine
    move.w [ArcFrame::OUTER + OvalSides::LEFT,a6],d1
    bsr DrawColumns
    move.w [ArcFrame::OUTER_LEFT,a6],d1
    move.w [ArcFrame::OUTER + OvalSides::RIGHT,a6],d2
    bra DrawLast

    ; A whole turn: the left side of the frame and the right one.
    WholeWithInside:
    move.w [ArcFrame::OUTER + OvalSides::LEFT,a6],d1
    move.w [ArcFrame::INNER + OvalSides::LEFT,a6],d2
    bsr DrawColumns
    move.w [ArcFrame::INNER + OvalSides::RIGHT,a6],d1
    move.w [ArcFrame::OUTER + OvalSides::RIGHT,a6],d2
    bsr DrawColumns
    bra NextPatternLine
    WholeLine:
    move.w [ArcFrame::OUTER + OvalSides::LEFT,a6],d1
    move.w [ArcFrame::OUTER + OvalSides::RIGHT,a6],d2
    DrawLast:
    bsr DrawColumns
    NextPatternLine:
    addq.w #4,d7
    andi.w #$003F,d7
    move.l [ArcFrame::EXPANDED,a6,d7.w],d6
    move.w [DrawingPort::BITS + BitMap::ROW_BYTES,a5],d0
    ext.l d0
    add.l d0,[ArcFrame::IMAGE_LINE,a6]
    CountLine:
    move.l [ArcFrame::LEFT_SLOPE,a6],d0
    add.l d0,[ArcFrame::LEFT_RADIUS,a6]
    move.l [ArcFrame::RIGHT_SLOPE,a6],d0
    add.l d0,[ArcFrame::RIGHT_RADIUS,a6]
    addq.w #1,[ArcFrame::LINE,a6]
    move.w [ArcFrame::LINE,a6],d0
    cmp.w [ArcFrame::SEEN + Rectangle::BOTTOM,a6],d0
    blt.w NextLine
    Drawn:
    movea.l [ArcFrame::A5,a6],a5
    jsr [ShowCursorTrap,pc]
    Done:
    movea.l [ArcFrame::STACK,a6],a7
    movem.l [a7]+,d0-d7/a1-a5
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0014,a7
    jmp [a0]

    ; Makes the mask for the line <ArcFrame::LINE>, as in <DrawLine>.
    MaskLine:
    move.w [ArcFrame::REGIONS,a6],d0
    move.w [MaskWays,pc,d0.w],d0
    jmp [MaskWays,pc,d0.w]

    ;; Where <MaskLine> goes for each <ArcFrame::REGIONS>.
    MaskWays:
    WayFrom MaskWays, HasMask
    WayFrom MaskWays, MaskClip
    WayFrom MaskWays, MaskVisible
    WayFrom MaskWays, MaskBoth
    HasMask:
    rts
    MaskClip:
    move.w [ArcFrame::LINE,a6],d0
    lea [ArcFrame::CLIP_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.l [RegionMask::MASK,a1],[ArcFrame::MASK,a6]
    rts
    MaskVisible:
    move.w [ArcFrame::LINE,a6],d0
    lea [ArcFrame::VISIBLE_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    move.l [RegionMask::MASK,a1],[ArcFrame::MASK,a6]
    rts
    MaskBoth:
    move.w [ArcFrame::LINE,a6],d0
    lea [ArcFrame::CLIP_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    lea [ArcFrame::VISIBLE_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    movea.l [ArcFrame::CLIP_MASK + RegionMask::MASK,a6],a0
    movea.l [ArcFrame::VISIBLE_MASK + RegionMask::MASK,a6],a1
    movea.l [ArcFrame::MASK,a6],a2
    move.w [ArcFrame::MASK_LONGS,a6],d1
    NextBoth:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextBoth
    rts
.endproc

;; Starts an <OvalSides> for a rectangle with round corners, which make an oval if they are as large as it.
;; In: 4(a7) = the height of the corners' oval, 6(a7) = its width, words, 8(a7) = where to write the <OvalSides>, 12(a7)
;;   = the rectangle
;; Out: a7 = after the four
;; Keeps: d0-d7, a1-a6
.proc StartOval
    link a6,#0
    movem.l d0-d7/a0-a5,-[a7]
    movea.l [StartOvalCall::RECTANGLE,a6],a0
    movea.l [StartOvalCall::OVAL,a6],a1

    ; The corners are no larger than the rectangle, and no smaller than nothing.
    move.w [a0],[a1]
    move.w [Rectangle::BOTTOM,a0],[OvalSides::BOTTOM,a1]
    move.w [StartOvalCall::WIDTH,a6],d2
    bge HasWidth
    clr.w d2
    HasWidth:
    move.w [StartOvalCall::HEIGHT,a6],d1
    bge HasHeight
    clr.w d1
    HasHeight:
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    cmp.w d0,d2
    ble WidthFits
    move.w d0,d2
    WidthFits:
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    cmp.w d0,d1
    ble HeightFits
    move.w d0,d1

    ; Both sides start in the middle of the corners, the right one with half a point to round it.
    HeightFits:
    move.w [Rectangle::RIGHT,a0],[OvalSides::RIGHT,a1]
    clr.w [OvalSides::RIGHT + 2,a1]
    move.w [Rectangle::LEFT,a0],[OvalSides::LEFT,a1]
    clr.w [OvalSides::LEFT + 2,a1]
    move.w d2,d0
    swap d0
    clr.w d0
    lsr.l #1,d0
    add.l d0,[OvalSides::LEFT,a1]
    sub.l d0,[OvalSides::RIGHT,a1]
    addi.l #HALF_POINT,[OvalSides::RIGHT,a1]

    ; The first line is half of its own height from the outside.
    moveq #1,d0
    sub.w d1,d0
    move.w d0,[OvalSides::FROM_MIDDLE,a1]
    move.w d1,d0
    ext.l d0
    add.l d0,d0
    subq.l #1,d0
    move.l d0,[OvalSides::LIMIT,a1]
    clr.l [OvalSides::SQUARE,a1]
    clr.l [OvalSides::SQUARE + 4,a1]

    ; The height by the width, and its square.
    clr.l -[a7]
    move.w d1,-[a7]
    move.w d2,-[a7]
    jsr [FixRatioRoutine,pc]
    move.l [a7],-[a7]
    pea [OvalSides::STEP,a1]
    jsr [LongMulRoutine,pc]
    move.l [OvalSides::STEP + 4,a1],d0
    add.l d0,d0 ; the high bit of the fraction goes on
    move.l d0,[OvalSides::STEP_STEP + 4,a1]
    move.l [OvalSides::STEP,a1],d0
    addx.l d0,d0
    move.l d0,[OvalSides::STEP_STEP,a1]
    movem.l [a7]+,d0-d7/a0-a5
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc

;; Goes on to the next line of an <OvalSides>, if the oval has the line.
;; In: 4(a7) = the line, a word, 6(a7) = the <OvalSides>
;; Out: a7 = after the two
;; Keeps: d0-d7, a1-a6
.proc MoveOval
    link a6,#0
    movem.l d0-d7/a0-a5,-[a7]
    movea.l [MoveOvalCall::OVAL,a6],a2
    move.w [MoveOvalCall::LINE,a6],d0
    cmp.w [a2],d0
    blt.w Done
    cmp.w [OvalSides::BOTTOM,a2],d0
    bge.w Done
    move.l #HALF_POINT,d3

    ; While the sides are too far in, they go out by half a point at a time, and then in while they are too far out. The
    ; 8 bytes of <OvalSides::SQUARE> and <OvalSides::STEP> are added a long at a time, from the end.
    move.l [OvalSides::RIGHT,a2],d2
    move.l [OvalSides::LEFT,a2],d1
    move.l [OvalSides::LIMIT,a2],d4
    bra CheckOut
    GoOut:
    add.l d3,d2
    sub.l d3,d1
    lea [OvalSides::STEP + 8,a2],a0
    lea [OvalSides::SQUARE + 8,a2],a1
    sub.w d0,d0 ; no carry
    addx.l -[a0],-[a1]
    addx.l -[a0],-[a1]
    lea [OvalSides::STEP_STEP + 8,a2],a0
    lea [OvalSides::STEP + 8,a2],a1
    sub.w d0,d0
    addx.l -[a0],-[a1]
    addx.l -[a0],-[a1]
    CheckOut:
    cmp.l [OvalSides::SQUARE,a2],d4
    bgt GoOut
    bra CheckIn
    GoIn:
    sub.l d3,d2
    add.l d3,d1
    lea [OvalSides::STEP_STEP + 8,a2],a0
    lea [OvalSides::STEP + 8,a2],a1
    sub.w d0,d0
    subx.l -[a0],-[a1]
    subx.l -[a0],-[a1]
    lea [OvalSides::STEP + 8,a2],a0
    lea [OvalSides::SQUARE + 8,a2],a1
    sub.w d0,d0
    subx.l -[a0],-[a1]
    subx.l -[a0],-[a1]
    CheckIn:
    cmp.l [OvalSides::SQUARE,a2],d4
    blt GoIn
    move.l d2,[OvalSides::RIGHT,a2]
    move.l d1,[OvalSides::LEFT,a2]

    ; The limit for the next line: its distance from the middle is two half points more.
    move.w [OvalSides::FROM_MIDDLE,a2],d0
    addq.w #1,d0
    ext.l d0
    asl.l #2,d0
    sub.l d0,[OvalSides::LIMIT,a2]
    addq.w #2,[OvalSides::FROM_MIDDLE,a2]
    Done:
    movem.l [a7]+,d0-d7/a0-a5
    unlk a6
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc
