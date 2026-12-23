; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's round rectangles, ovals and arcs ($40AC70-$40B78F and $4153E0-$415EFF)
;;
;; A round rectangle is a rectangle with a quarter of an oval in each corner. An oval is one whose corners meet, and an
;; arc or a wedge is a part of an oval between two radii. So <DrawArc> draws them all, line by line, with an <OvalWalk>
;; for the outside, and one more for the inside if the pen draws around it.
;;
;; An angle goes clockwise from straight up, 0 to 359, where 45 is the direction of the rectangle's top right corner.
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls.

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
    ;; An <OvalWalk>.
    OVAL = -46
    ;; The line after the upper corners: a word.
    UPPER_END = -48
    ;; The first line of the lower corners: a word.
    LOWER_START = -50
    ;; The left side in the last line: a word.
    LEFT = -52
    ;; The right side in the last line: a word.
    RIGHT = -54
    LOCALS = -54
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
.endenum

;; The frame and the parameters of <DrawArc>, from A6. What says left or right is in columns from <ArcFrame::ORIGIN>.
.enum ArcFrame
    ;; The pattern as <ExpandPattern> writes it.
    EXPANDED = -64
    ;; The part of the rectangle that can be seen.
    SEEN = -72
    ;; A <RegionMask> of the clipping region.
    CLIP_MASK = -96
    ;; One of the visible region.
    VISIBLE_MASK = -120
    ;; Where the registers are.
    STACK = -148
    ;; Which of the two regions aren't rectangles: a word, 2 for the clipping region and 4 for the visible one.
    REGIONS = -150
    ;; The address of the line's mask: which points the regions allow.
    MASK = -154
    ;; The column of the image that a mask starts at: a word.
    ORIGIN = -156
    ;; How many longs a mask has, less 1: a word.
    MASK_LONGS = -158
    ;; The routine for <DrawRun> that draws the mode.
    RUN = -162
    ;; The address of the image's line, from <ArcFrame::ORIGIN> on.
    IMAGE_LINE = -166
    ;; A5, which the drawing changes.
    A5 = -170
    ;; The port.
    PORT = -174
    ;; Not 0 if all the points are drawn alike: a byte.
    ONE_COLOR = -176
    ;; The rectangle inside the frame.
    INNER_BOX = -184
    ;; The <OvalWalk> of its corners. With no frame, its first line is never reached.
    INNER = -230
    ;; The <OvalWalk> of the outside.
    OUTER = -276
    ;; The line after the upper corners: a word.
    UPPER_END = -278
    ;; The first line of the lower corners: a word.
    LOWER_START = -280
    ;; Not 0 if there is less than a whole turn: a byte.
    IS_PART = -281
    ;; Not 0 while the lines are in the upper half and the arc is in the lower one alone: a byte.
    IS_LOWER = -282
    ;; The angle that the arc ends at: a word.
    END = -284
    ;; The line in the middle of the oval: a word.
    MIDDLE_LINE = -286
    ;; The column in the middle of it: a word.
    MIDDLE_COLUMN = -288
    ;; The oval's width: a word.
    WIDTH = -290
    ;; Its height: a word.
    HEIGHT = -292
    ;; How far across the left radius goes for each line down, a fixed-point number. In the upper half that is the
    ;; radius that the arc starts at, and in the lower half the one it ends at.
    LEFT_SLOPE = -296
    ;; The same for the right radius.
    RIGHT_SLOPE = -300
    ;; The column of the left radius in the line, a fixed-point number.
    LEFT_RADIUS = -304
    ;; The column of the right radius, a fixed-point number.
    RIGHT_RADIUS = -308
    ;; Negative if the left radius is in the half that is being drawn: a word.
    LEFT_SIDE = -310
    ;; Negative if the right radius is: a word.
    RIGHT_SIDE = -312
    ;; The outside's first column, or the left radius's if that is further right: a word.
    OUTER_LEFT = -314
    ;; The column after the outside's last, or the right radius's if that is further left: a word.
    OUTER_RIGHT = -316
    ;; The inside's first column, or the right radius's if that is further left: a word.
    INNER_LEFT = -318
    ;; The column after the inside's last, or the left radius's if that is further right: a word.
    INNER_RIGHT = -320
    ;; The line's place in <ArcFrame::EXPANDED>: a word.
    PATTERN_LINE = -322
    LOCALS = -322
    ;; How far the arc goes, in degrees: a word.
    ANGLE = 8
    ;; The angle that it starts at: a word.
    START = 10
    ;; The pattern.
    PATTERN = 12
    ;; The mode: a word. For one color it becomes 0 to blacken, 1 to invert or 2 to whiten.
    MODE = 16
    ;; The height and the width of the corners' oval, a point.
    SIZE = 18
    ;; 1 to draw around the inside with the pen, or 0 to fill it: a byte.
    FRAMED = 22
    ;; The rectangle.
    RECTANGLE = 24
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
    ble Draw
    move.b d7,-[a7]
    jsr [KeepVerb,pc]
    movea.l [DrawingPort::PICTURE,a3],a0
    movea.l [a0],a0
    move.l [RoundRectCall::SIZE,a6],d0
    cmp.l [PictureSave::OVAL_SIZE,a0],d0
    beq KeepRectangle
    move.l d0,[PictureSave::OVAL_SIZE,a0]
    move.l d0,-[a7]
    moveq #PictureCode::OVAL_SIZE,d0
    jsr [KeepByte,pc]
    jsr [KeepLong,pc]
    KeepRectangle:
    moveq #PictureCode::ROUND_RECTANGLE,d0
    add.w d7,d0
    move.b d0,-[a7]
    move.l [RoundRectCall::RECTANGLE,a6],-[a7]
    jsr [KeepShape,pc]
    Draw:
    move.l [RoundRectCall::RECTANGLE,a6],-[a7]
    clr.b -[a7] ; not framed
    tst.b d7
    bne DrawAll
    tst.l [DrawingPort::REGION,a3]
    beq Frame
    move.l [RoundRectCall::RECTANGLE,a6],-[a7]
    move.l [RoundRectCall::SIZE,a6],-[a7]
    move.l [QuickDrawGlobals::EDGES,a4],-[a7]
    pea [QuickDrawGlobals::EDGE_BYTES,a4]
    pea [QuickDrawGlobals::EDGE_ROOM,a4]
    jsr [AddOvalEdges,pc]
    Frame:
    move.b #1,[a7]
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

;; Draws around a round rectangle's inside with the pen: the FrameRoundRect trap.
;; In: 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc FrameRoundRect
    moveq #Verb::FRAME,d0
    bra CallRoundRectRoutine
.endproc

;; Fills a round rectangle with the pen's pattern and mode: the PaintRoundRect trap.
;; In: 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc PaintRoundRect
    moveq #Verb::PAINT,d0
    bra CallRoundRectRoutine
.endproc

;; Fills a round rectangle with the background's pattern: the EraseRoundRect trap.
;; In: 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc EraseRoundRect
    moveq #Verb::ERASE,d0
    bra CallRoundRectRoutine
.endproc

;; Inverts a round rectangle: the InverRoundRect trap.
;; In: 4(a7) = the height and the width of its corners' oval, two words, 8(a7) = the rectangle
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc InverRoundRect
    moveq #Verb::INVERT,d0
    bra CallRoundRectRoutine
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
    nop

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
    movea.l [StdRRectVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::ROUND_RECTANGLE,a0],a0
    Call:
    jmp [a0]
.endproc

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
    ble Draw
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

;; Draws around an oval's inside with the pen: the FrameOval trap.
;; In: 4(a7) = the oval's rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc FrameOval
    moveq #Verb::FRAME,d0
    bra CallOvalRoutine
.endproc

;; Fills an oval with the pen's pattern and mode: the PaintOval trap.
;; In: 4(a7) = the oval's rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc PaintOval
    moveq #Verb::PAINT,d0
    bra CallOvalRoutine
.endproc

;; Fills an oval with the background's pattern: the EraseOval trap.
;; In: 4(a7) = the oval's rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc EraseOval
    moveq #Verb::ERASE,d0
    bra CallOvalRoutine
.endproc

;; Inverts an oval: the InverOval trap.
;; In: 4(a7) = the oval's rectangle
;; Out: a7 = after the rectangle
;; Keeps: d3-d7, a2-a6
.proc InverOval
    moveq #Verb::INVERT,d0
    bra CallOvalRoutine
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
    nop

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
    movea.l [StdOvalVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::OVAL,a0],a0
    Call:
    jmp [a0]
.endproc

;; Adds an oval, or a round rectangle, to a region's edges, as <AddLineEdges> does for a line.
;; In: 4(a7) = where the edges' room in bytes is, a word, 8(a7) = where the number of bytes used is, a word, 12(a7) = a
;; handle to the edges, 16(a7) = the height and the width of the corners' oval, two words, 20(a7) = the rectangle
;; Out: a7 = after the five
;; Keeps: d0-d7, a1-a6
.proc AddOvalEdges
    link a6,#OvalEdgesFrame::LOCALS
    movem.l d0-d7/a1-a5,-[a7]
    movea.l [OvalEdgesFrame::RECTANGLE,a6],a0
    lea [OvalEdgesFrame::OVAL,a6],a1
    move.w [OvalEdgesFrame::SIZE + Point::ACROSS,a6],d2
    move.w [OvalEdgesFrame::SIZE,a6],d1
    jsr [StartOval,pc]
    move.w [OvalEdgesFrame::OVAL + OvalWalk::LEFT,a6],[OvalEdgesFrame::LEFT,a6]
    move.w [OvalEdgesFrame::OVAL + OvalWalk::RIGHT,a6],[OvalEdgesFrame::RIGHT,a6]
    move.w [OvalEdgesFrame::SIZE,a6],d0
    asr.w #1,d0
    add.w [OvalEdgesFrame::OVAL,a6],d0
    move.w d0,[OvalEdgesFrame::UPPER_END,a6]
    movea.l [OvalEdgesFrame::RECTANGLE,a6],a0
    add.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    sub.w [OvalEdgesFrame::SIZE,a6],d0
    move.w d0,[OvalEdgesFrame::LOWER_START,a6]

    ; A2 is where the edges start, A3 the next one and A1 the end of their room.
    movea.l [OvalEdgesFrame::EDGES,a6],a3
    movea.l [a3],a3
    movea.l a3,a2
    movea.l [OvalEdgesFrame::BYTES,a6],a0
    adda.w [a0],a3
    movea.l a2,a1
    movea.l [OvalEdgesFrame::ROOM,a6],a0
    adda.w [a0],a1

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
    movem.l d6/a1-a3,-[a7]
    lea [OvalEdgesFrame::OVAL,a6],a3
    move.w d6,d0
    jsr [MoveOval,pc]
    movem.l [a7]+,d6/a1-a3
    move.w [OvalEdgesFrame::OVAL + OvalWalk::LEFT,a6],d5
    cmp.w [OvalEdgesFrame::LEFT,a6],d5
    beq CheckRight
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::LEFT,a6],d5
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::OVAL + OvalWalk::LEFT,a6],[OvalEdgesFrame::LEFT,a6]
    CheckRight:
    move.w [OvalEdgesFrame::OVAL + OvalWalk::RIGHT,a6],d5
    cmp.w [OvalEdgesFrame::RIGHT,a6],d5
    beq CountLine
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::RIGHT,a6],d5
    jsr [AddEdgePoint,pc]
    move.w [OvalEdgesFrame::OVAL + OvalWalk::RIGHT,a6],[OvalEdgesFrame::RIGHT,a6]
    CountLine:
    addq.w #1,d6
    cmp.w [OvalEdgesFrame::OVAL + OvalWalk::BOTTOM,a6],d6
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
    ble Draw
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
    clr.b -[a7] ; not framed
    tst.b d7
    bne HasFramed
    move.b #1,[a7]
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

;; Draws an arc with the pen, on the inside of the oval: the FrameArc trap.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc FrameArc
    moveq #Verb::FRAME,d0
    bra CallArcRoutine
.endproc

;; Fills a wedge of an oval with the pen's pattern and mode: the PaintArc trap.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc PaintArc
    moveq #Verb::PAINT,d0
    bra CallArcRoutine
.endproc

;; Fills a wedge of an oval with the background's pattern: the EraseArc trap.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc EraseArc
    moveq #Verb::ERASE,d0
    bra CallArcRoutine
.endproc

;; Inverts a wedge of an oval: the InverArc trap.
;; In: 4(a7) = how far it goes, in degrees, a word, 6(a7) = the angle it starts at, a word, 8(a7) = the oval's rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc InverArc
    moveq #Verb::INVERT,d0
    bra CallArcRoutine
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
    nop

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
    movea.l [StdArcVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::ARC,a0],a0
    Call:
    jmp [a0]
.endproc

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
    moveq #-8,d0 ; all but the lowest three bits
    and.w [ArcFrame::MODE,a6],d0
    cmpi.w #Mode::PATTERN,d0
    bne.w Done
    tst.w [DrawingPort::COLOR_PLANE,a3]
    bmi HasPattern

    ; What the port's colors make of the pattern and the mode.
    move.w [ArcFrame::MODE,a6],-[a7]
    move.l [ArcFrame::PATTERN,a6],-[a7]
    jsr [ColorPattern,pc]
    move.l [a7]+,[ArcFrame::PATTERN,a6]
    move.w [a7]+,[ArcFrame::MODE,a6]
    HasPattern:
    movea.l a3,a5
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

    ; With no region but rectangles, a white or black pattern draws all points alike, as in <DrawLine>.
    clr.b [ArcFrame::ONE_COLOR,a6]
    cmpi.w #RECTANGLE_REGION_BYTES,[a2]
    bne FindAngles
    cmpi.w #RECTANGLE_REGION_BYTES,[a3]
    beq CheckPattern
    move.l [DrawingPort::VISIBLE,a5],-[a7]
    pea [ArcFrame::SEEN,a6]
    jsr [TrimRectangle,pc]
    blt.w Done
    bgt FindAngles
    CheckPattern:
    movea.l [ArcFrame::PATTERN,a6],a0
    move.l [a0]+,d0
    cmp.l [a0]+,d0
    bne FindAngles
    not.l d0
    beq IsOneColor
    not.l d0
    bne FindAngles
    eori.w #Mode::NOT,[ArcFrame::MODE,a6] ; a white pattern does what a black one does in the inverted mode
    IsOneColor:
    st [ArcFrame::ONE_COLOR,a6]
    moveq #7,d0
    and.w [ArcFrame::MODE,a6],d0
    move.b [ColorActions,pc,d0.w],d0
    bmi.w Done
    move.w d0,[ArcFrame::MODE,a6]
    bra FindAngles

    ;; What a black pattern does in each mode: 0 blackens, 1 inverts, 2 whitens and $FF nothing.
    ColorActions:
    .byte 0, 0, 1, 2 ; <Mode::COPY>, <Mode::OR>, <Mode::XOR>, <Mode::CLEAR>
    .byte 2, $FF, $FF, $FF ; the same with <Mode::NOT>

    ; An arc that goes back becomes one that goes on, from its other end.
    FindAngles:
    clr.b [ArcFrame::IS_LOWER,a6]
    move.w [ArcFrame::ANGLE,a6],d0
    beq.w Done
    bpl Forward
    add.w d0,[ArcFrame::START,a6]
    neg.w d0
    move.w d0,[ArcFrame::ANGLE,a6]
    Forward:
    cmpi.w #WHOLE_TURN,d0
    slt [ArcFrame::IS_PART,a6]
    bge.w StartOvals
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
    Trap FixRatio
    move.l [a7]+,d7
    clr.l -[a7]
    move.w [ArcFrame::START,a6],-[a7]
    jsr [SlopeFromAngle,pc]
    move.l [a7]+,d0
    clr.l -[a7]
    move.l d0,-[a7]
    move.l d7,-[a7]
    Trap FixMul
    move.l [a7]+,[ArcFrame::LEFT_SLOPE,a6]
    clr.l -[a7]
    move.w [ArcFrame::END,a6],-[a7]
    jsr [SlopeFromAngle,pc]
    move.l [a7]+,d0
    clr.l -[a7]
    move.l d0,-[a7]
    move.l d7,-[a7]
    Trap FixMul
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
    movea.l [ArcFrame::RECTANGLE,a6],a0
    lea [ArcFrame::OUTER,a6],a1
    move.w [ArcFrame::SIZE,a6],d1
    move.w [ArcFrame::SIZE + Point::ACROSS,a6],d2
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
    movem.w [a0],d0-d3
    move.l [DrawingPort::PEN_SIZE,a5],d4
    add.w d4,d1
    sub.w d4,d3
    cmp.w d3,d1
    bge FindOrigin
    swap d4
    add.w d4,d0
    sub.w d4,d2
    cmp.w d2,d0
    bge FindOrigin
    movem.w d0-d3,[ArcFrame::INNER_BOX,a6]
    lea [ArcFrame::INNER_BOX,a6],a0
    lea [ArcFrame::INNER,a6],a1
    move.w [ArcFrame::SIZE,a6],d1
    sub.w d4,d1
    sub.w d4,d1
    move.w [ArcFrame::SIZE + Point::ACROSS,a6],d2
    swap d4
    sub.w d4,d2
    sub.w d4,d2
    jsr [StartOval,pc]

    ; The masks, as in <DrawLine>.
    FindOrigin:
    pea [ArcFrame::SEEN,a6]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a5],-[a7]
    movea.l [ArcFrame::A5,a6],a5
    jsr [ShieldCursorTrap,pc]
    movea.l [ArcFrame::PORT,a6],a5
    move.w [ArcFrame::SEEN + Rectangle::LEFT,a6],d2
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    andi.w #$FFF0,d2
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    move.w d2,[ArcFrame::ORIGIN,a6]
    tst.b [ArcFrame::ONE_COLOR,a6]
    bne.w FindLine
    move.w [ArcFrame::SEEN + Rectangle::RIGHT,a6],d0
    sub.w d2,d0
    lsr.w #5,d0
    move.w d0,[ArcFrame::MASK_LONGS,a6]
    NextMaskLong:
    clr.l -[a7]
    dbf d0,NextMaskLong
    move.l a7,[ArcFrame::MASK,a6]
    clr.w d5
    move.w #FIRST_LINE,[ArcFrame::CLIP_MASK + RegionMask::LINE,a6]
    move.w #REGION_END,[ArcFrame::CLIP_MASK + RegionMask::NEXT_LINE,a6]
    cmpi.w #RECTANGLE_REGION_BYTES,[a2]
    beq CheckVisible
    addq.w #2,d5
    movea.l a2,a0
    lea [ArcFrame::CLIP_MASK,a6],a1
    bsr StartMask
    CheckVisible:
    move.w #FIRST_LINE,[ArcFrame::VISIBLE_MASK + RegionMask::LINE,a6]
    move.w #REGION_END,[ArcFrame::VISIBLE_MASK + RegionMask::NEXT_LINE,a6]
    cmpi.w #RECTANGLE_REGION_BYTES,[a3]
    beq MasksStarted
    addq.w #4,d5
    movea.l a3,a0
    lea [ArcFrame::VISIBLE_MASK,a6],a1
    pea [MasksStarted,pc]
    StartMask:
    move.w [ArcFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [ArcFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [ArcFrame::ORIGIN,a6],d2
    jmp [StartRegionMask,pc]
    MasksStarted:
    move.w d5,[ArcFrame::REGIONS,a6]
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
    move.w [ArcFrame::ORIGIN,a6],d1
    sub.w d1,[ArcFrame::SEEN + Rectangle::LEFT,a6]
    sub.w d1,[ArcFrame::SEEN + Rectangle::RIGHT,a6]
    sub.w d1,[ArcFrame::OUTER + OvalWalk::LEFT,a6]
    sub.w d1,[ArcFrame::OUTER + OvalWalk::RIGHT,a6]
    sub.w d1,[ArcFrame::INNER + OvalWalk::LEFT,a6]
    sub.w d1,[ArcFrame::INNER + OvalWalk::RIGHT,a6]
    sub.w d1,[ArcFrame::LEFT_RADIUS,a6]
    sub.w d1,[ArcFrame::RIGHT_RADIUS,a6]
    move.w [ArcFrame::MODE,a6],d2
    tst.b [ArcFrame::ONE_COLOR,a6]
    beq UsePattern
    jsr [SelectRun,pc]
    move.l a4,[ArcFrame::RUN,a6]
    clr.w [ArcFrame::PATTERN_LINE,a6]
    bra.w StartLines
    UsePattern:
    jsr [SelectMaskedRun,pc]
    move.l a4,[ArcFrame::RUN,a6]
    .if SE_ROM
    moveq #0,d7
    .else
    clr.l d7
    .endif
    move.w [ArcFrame::MODE,a6],d2
    bclr #2,d2 ; <Mode::NOT>
    beq HasInversion
    not.l d7
    HasInversion:
    move.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    movea.l [ArcFrame::PATTERN,a6],a0
    lea [ArcFrame::EXPANDED,a6],a1
    movea.l [ArcFrame::A5,a6],a5
    jsr [ExpandPattern,pc]
    movea.l [ArcFrame::PORT,a6],a5
    moveq #$0F,d0
    and.w [ArcFrame::SEEN,a6],d0
    lsl.w #2,d0
    move.w d0,[ArcFrame::PATTERN_LINE,a6]

    ; D7 is the line, from the oval's first one on, even if it can't be seen.
    StartLines:
    move.w [ArcFrame::OUTER,a6],d7
    NextLine:
    cmp.w [ArcFrame::UPPER_END,a6],d7
    blt Corners
    cmp.w [ArcFrame::LOWER_START,a6],d7
    blt CheckMiddle
    Corners:
    move.w d7,-[a7]
    move.w d7,d0
    lea [ArcFrame::OUTER,a6],a3
    jsr [MoveOval,pc]
    move.w [a7],d0
    lea [ArcFrame::INNER,a6],a3
    jsr [MoveOval,pc]
    move.w [a7]+,d7

    ; In the middle, what was in the half that is being drawn isn't any more, and left and right change places.
    CheckMiddle:
    cmp.w [ArcFrame::MIDDLE_LINE,a6],d7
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
    CheckLine:
    cmp.w [ArcFrame::SEEN,a6],d7
    blt.w CountLine
    tst.b [ArcFrame::IS_LOWER,a6]
    bne.w NextPatternLine
    tst.b [ArcFrame::ONE_COLOR,a6]
    bne HasMask
    bsr.w MaskLine
    HasMask:
    tst.b [ArcFrame::IS_PART,a6]
    bne CutOutside
    cmp.w [ArcFrame::INNER,a6],d7
    blt.w WholeLine
    cmp.w [ArcFrame::INNER + OvalWalk::BOTTOM,a6],d7
    bge.w WholeLine
    bra.w WholeWithInside

    ; A part of the oval: the radii in this half cut the outside, and the inside of a frame.
    CutOutside:
    move.w [ArcFrame::OUTER + OvalWalk::LEFT,a6],d1
    tst.w [ArcFrame::LEFT_SIDE,a6]
    bpl HasOuterLeft
    cmp.w [ArcFrame::LEFT_RADIUS,a6],d1
    bge HasOuterLeft
    move.w [ArcFrame::LEFT_RADIUS,a6],d1
    HasOuterLeft:
    move.w d1,[ArcFrame::OUTER_LEFT,a6]
    move.w [ArcFrame::OUTER + OvalWalk::RIGHT,a6],d2
    tst.w [ArcFrame::RIGHT_SIDE,a6]
    bpl HasOuterRight
    cmp.w [ArcFrame::RIGHT_RADIUS,a6],d2
    ble HasOuterRight
    move.w [ArcFrame::RIGHT_RADIUS,a6],d2
    HasOuterRight:
    move.w d2,[ArcFrame::OUTER_RIGHT,a6]
    cmp.w [ArcFrame::INNER,a6],d7
    blt.w NoInside
    cmp.w [ArcFrame::INNER + OvalWalk::BOTTOM,a6],d7
    bge.w NoInside
    move.w [ArcFrame::INNER + OvalWalk::LEFT,a6],d0
    tst.w [ArcFrame::RIGHT_SIDE,a6]
    bpl HasInnerLeft
    cmp.w [ArcFrame::RIGHT_RADIUS,a6],d0
    ble HasInnerLeft
    move.w [ArcFrame::RIGHT_RADIUS,a6],d0
    HasInnerLeft:
    move.w d0,[ArcFrame::INNER_LEFT,a6]
    move.w [ArcFrame::INNER + OvalWalk::RIGHT,a6],d0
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
    move.w [ArcFrame::INNER + OvalWalk::LEFT,a6],d2
    bra DrawMiddle
    CheckInnerRight:
    move.w [ArcFrame::OUTER_LEFT,a6],d0
    cmp.w [ArcFrame::INNER_RIGHT,a6],d0
    bne DrawSides
    move.w [ArcFrame::INNER + OvalWalk::RIGHT,a6],d1
    move.w [ArcFrame::OUTER_RIGHT,a6],d2
    DrawMiddle:
    bsr DrawColumns
    DrawSides:
    move.w [ArcFrame::OUTER + OvalWalk::LEFT,a6],d1
    move.w [ArcFrame::INNER_LEFT,a6],d2
    bsr DrawColumns
    move.w [ArcFrame::INNER_RIGHT,a6],d1
    move.w [ArcFrame::OUTER + OvalWalk::RIGHT,a6],d2
    bra DrawLast

    ; Draws the line D7 from the column D1 to before D2.
    DrawColumns:
    moveq #$3F,d6
    and.w [ArcFrame::PATTERN_LINE,a6],d6
    move.l [ArcFrame::EXPANDED,a6,d6.w],d6
    lea [BitsBefore,pc],a0
    movea.l [ArcFrame::IMAGE_LINE,a6],a1
    movea.l [ArcFrame::MASK,a6],a2
    lea [ArcFrame::SEEN,a6],a3
    movea.l [ArcFrame::RUN,a6],a4
    jmp [DrawRun,pc]

    ; A line without an inside.
    NoInside:
    cmp.w d2,d1
    blt DrawLast
    move.w [ArcFrame::LEFT_SIDE,a6],d0
    and.w [ArcFrame::RIGHT_SIDE,a6],d0
    bpl NextPatternLine
    cmpi.w #2 * QUARTER_TURN,[ArcFrame::ANGLE,a6]
    ble NextPatternLine
    move.w [ArcFrame::OUTER + OvalWalk::LEFT,a6],d1
    bsr DrawColumns
    move.w [ArcFrame::OUTER_LEFT,a6],d1
    move.w [ArcFrame::OUTER + OvalWalk::RIGHT,a6],d2
    bra DrawLast

    ; A whole turn: the left side of the frame and the right one.
    WholeWithInside:
    move.w [ArcFrame::OUTER + OvalWalk::LEFT,a6],d1
    move.w [ArcFrame::INNER + OvalWalk::LEFT,a6],d2
    bsr DrawColumns
    move.w [ArcFrame::INNER + OvalWalk::RIGHT,a6],d1
    move.w [ArcFrame::OUTER + OvalWalk::RIGHT,a6],d2
    bsr DrawColumns
    bra NextPatternLine
    WholeLine:
    move.w [ArcFrame::OUTER + OvalWalk::LEFT,a6],d1
    move.w [ArcFrame::OUTER + OvalWalk::RIGHT,a6],d2
    DrawLast:
    bsr DrawColumns
    NextPatternLine:
    addq.w #4,[ArcFrame::PATTERN_LINE,a6]
    move.w [DrawingPort::BITS + BitMap::ROW_BYTES,a5],d0
    ext.l d0
    add.l d0,[ArcFrame::IMAGE_LINE,a6]
    CountLine:
    move.l [ArcFrame::LEFT_SLOPE,a6],d0
    add.l d0,[ArcFrame::LEFT_RADIUS,a6]
    move.l [ArcFrame::RIGHT_SLOPE,a6],d0
    add.l d0,[ArcFrame::RIGHT_RADIUS,a6]
    addq.w #1,d7
    cmp.w [ArcFrame::SEEN + Rectangle::BOTTOM,a6],d7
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

    ; Makes the mask for the line D7, as in <DrawLine>.
    MaskLine:
    move.w d7,d0
    move.w [ArcFrame::REGIONS,a6],d1
    move.w [MaskWays,pc,d1.w],d1
    jmp [MaskWays,pc,d1.w]

    ;; Where <MaskLine> goes for each <ArcFrame::REGIONS>.
    MaskWays:
    WayFrom MaskWays, MaskDone
    WayFrom MaskWays, MaskClip
    WayFrom MaskWays, MaskVisible
    WayFrom MaskWays, MaskBoth
    MaskClip:
    lea [ArcFrame::CLIP_MASK,a6],a1
    MaskOne:
    jsr [MaskRegionLine,pc]
    move.l [RegionMask::MASK,a1],[ArcFrame::MASK,a6]
    MaskDone:
    rts
    MaskVisible:
    lea [ArcFrame::VISIBLE_MASK,a6],a1
    bra MaskOne
    MaskBoth:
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

;; Starts an <OvalWalk> for a rectangle with round corners, which make an oval if they are as large as it.
;; In: d1 = the height of the corners' oval, a word, d2 = its width, a word, a0 = the rectangle, a1 = where to write the
;;   walk
;; Keeps: d3-d7, a2-a7
.proc StartOval
    move.w [a0],[a1]
    move.w [Rectangle::BOTTOM,a0],[OvalWalk::BOTTOM,a1]

    ; The corners are no larger than the rectangle, and no smaller than nothing.
    tst.w d2
    bpl HasWidth
    clr.w d2
    HasWidth:
    tst.w d1
    bpl HasHeight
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
    move.w [Rectangle::RIGHT,a0],[OvalWalk::RIGHT,a1]
    clr.w [OvalWalk::RIGHT + 2,a1]
    move.w [Rectangle::LEFT,a0],[OvalWalk::LEFT,a1]
    clr.w [OvalWalk::LEFT + 2,a1]
    move.w d2,d0
    swap d0
    clr.w d0
    lsr.l #1,d0
    add.l d0,[OvalWalk::LEFT,a1]
    sub.l d0,[OvalWalk::RIGHT,a1]
    move.l #$00008000,d0 ; half a point
    move.l d0,[OvalWalk::HALF,a1]
    add.l d0,[OvalWalk::RIGHT,a1]

    ; The first line is half of its own height from the outside.
    moveq #1,d0
    sub.w d1,d0
    move.w d0,[OvalWalk::FROM_MIDDLE,a1]
    move.w d1,d0
    ext.l d0
    add.l d0,d0
    subq.l #1,d0
    move.l d0,[OvalWalk::LIMIT,a1]
    clr.l [OvalWalk::SQUARE,a1]
    clr.l [OvalWalk::SQUARE + 4,a1]

    ; The height by the width, and its square.
    clr.l -[a7]
    move.w d1,-[a7]
    move.w d2,-[a7]
    Trap FixRatio
    move.l [a7],-[a7]
    pea [OvalWalk::STEP,a1]
    Trap LongMul
    move.l [OvalWalk::STEP + 4,a1],d0
    add.l d0,d0
    move.l d0,[OvalWalk::STEP_STEP + 4,a1]
    move.l [OvalWalk::STEP,a1],d0
    addx.l d0,d0
    move.l d0,[OvalWalk::STEP_STEP,a1]
    rts
.endproc

;; Goes on to the next line of an <OvalWalk>, if the oval has the line.
;; In: d0 = the line, a word, a3 = the walk
;; Keeps: a4-a7
.proc MoveOval
    cmp.w [a3]+,d0
    blt Done
    cmp.w [a3]+,d0
    bge Done
    move.w [a3],d0
    addq.w #2,[a3]+
    movem.l [a3],d1-d7/a0-a2

    ; While the sides are too far in, they go out by half a point at a time, and then in while they are too far out.
    bra CheckIn
    GoOut:
    adda.l a2,a1
    suba.l a2,a0
    add.l d5,d3
    addx.l d4,d2
    add.l d7,d5
    addx.l d6,d4
    CheckIn:
    cmp.l d1,d2
    blt GoOut
    bra CheckOut
    GoIn:
    suba.l a2,a1
    adda.l a2,a0
    sub.l d7,d5
    subx.l d6,d4
    sub.l d5,d3
    subx.l d4,d2
    CheckOut:
    cmp.l d1,d2
    bgt GoIn

    ; The limit for the next line: its distance from the middle is two half points more.
    addq.w #1,d0
    ext.l d0
    asl.l #2,d0
    sub.l d0,d1
    movem.l d1-d7/a0-a2,[a3]
    Done:
    rts
.endproc
