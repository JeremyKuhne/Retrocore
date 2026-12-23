; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's pen and lines ($409668-$409E7D and $413DD8-$4145ED)
;;
;; The pen has a place, a size, a mode and a pattern, and hangs below and to the right of its place. A line goes from
;; there to a point, which the pen moves to. While a polygon or a region is open, lines go in that instead, as those
;; calls hide the pen. *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls.

;; The parameters of <StdLine> and <DrawLine>, from A6.
.enum LineCall
    ;; Where the line ends, a point.
    TO = 8
    ;; Where <DrawLine>'s starts, a point.
    FROM = 12
.endenum

;; The frame of <DrawLine>, from A6.
.enum LineFrame
    ;; The pen's pattern as <ExpandPattern> writes it.
    PATTERN = -64
    ;; The rectangle around what the pen covers.
    BOX = -72
    ;; The part of it that can be seen.
    SEEN = -80
    ;; A <RegionMask> of the clipping region.
    CLIP_MASK = -104
    ;; One of the visible region.
    VISIBLE_MASK = -128
    ;; Where the registers are.
    STACK = -156
    ;; Which of the two regions aren't rectangles: a word, 2 for the clipping region and 4 for the visible one.
    REGIONS = -158
    ;; The address of the line's mask: which points the regions allow.
    MASK = -162
    ;; The column of the image that a mask starts at: a word.
    ORIGIN = -164
    ;; How many longs a mask has, less 1: a word.
    MASK_LONGS = -166
    ;; The line that is being drawn: a word.
    LINE = -168
    ;; The pattern that is drawn: the pen's, or what the port's colors make of it.
    PEN_PATTERN = -176
    ;; The first column that the pen covers in a line, a fixed-point number.
    LEFT = -180
    ;; The column after the last one that it covers, a fixed-point number.
    RIGHT = -184
    ;; How far those two move from a line to the next, a fixed-point number.
    SLOPE = -188
    ;; The address of the image's line, from <LineFrame::ORIGIN> on.
    IMAGE_LINE = -192
    ;; A5, which the drawing changes.
    A5 = -196
    ;; The port.
    PORT = -200
    ;; The mode: a word. For one color it becomes 0 to blacken, 1 to invert or 2 to whiten.
    MODE = -202
    ;; Not 0 if all the points are drawn alike: a byte.
    ONE_COLOR = -204
    ;; A handle to a region of all points.
    WIDE_REGION = -208
    LOCALS = -208
.endenum

;; The parameters of <AddLineEdges>, from A7 with its eight registers on the stack.
.enum LineEdgesCall
    ;; Where the edges' room in bytes is, a word.
    ROOM = 36
    ;; Where the number of bytes used is, a word.
    BYTES = 40
    ;; A handle to the edges.
    EDGES = 44
    ;; Where the line ends, a point.
    TO = 48
    ;; Where it starts, a point.
    FROM = 52
.endenum

;; The bytes of a <Polygon> before its points.
POLYGON_HEADER_BYTES = 10

;; A line above all others, for a <RegionMask> with no lines yet.
FIRST_LINE = $8001

;; How many bytes more than it needs <AddLineEdges> gives the edges.
MORE_EDGE_ROOM = $0200

;; An entry of a table that says where to go on from, relative to itself.
;; Parameters:
;;   table = the table
;;   entry = where to go
.macro WayFrom table, entry
    .byte > (entry - table), < (entry - table)
.endmacro

;; Draws a line from the pen to a point, and moves the pen there: the StdLine trap. If a picture is kept, the line and
;; what has changed for it since the last one go in it.
;; In: 4(a7) = the point, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the point
;; Keeps: d3-d7, a2-a6
.proc StdLine
    link a6,#0
    movem.l d5-d7/a3-a4,-[a7]
    jsr [KeepPort,pc]
    ble Draw
    clr.b -[a7] ; what <Verb::FRAME> uses
    jsr [KeepVerb,pc]

    ; The code for a line, plus 1 if it goes on from the last one, and plus 2 if both distances go in a byte.
    moveq #PictureCode::LINE,d7
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l [DrawingPort::PEN,a3],d0
    cmp.l [PictureSave::LINE_PEN,a4],d0
    bne HasStart
    addq.w #1,d7
    HasStart:
    move.w [LineCall::TO + Point::ACROSS,a6],d6
    sub.w d0,d6
    move.w d6,d0
    ext.w d0
    cmp.w d6,d0
    bne KeepCode
    move.w [LineCall::TO,a6],d5
    sub.w [DrawingPort::PEN,a3],d5
    move.w d5,d0
    ext.w d0
    cmp.w d5,d0
    bne KeepCode
    addq.w #2,d7
    KeepCode:
    move.b d7,-[a7]
    jsr [KeepStackByte,pc]
    ror.w #1,d7
    bcs KeepEnd
    move.l [DrawingPort::PEN,a3],-[a7]
    jsr [KeepLong,pc]
    KeepEnd:
    ror.w #1,d7
    bcs KeepDistances
    move.l [LineCall::TO,a6],-[a7]
    jsr [KeepLong,pc]
    bra KeepPen
    KeepDistances:
    move.b d6,-[a7]
    jsr [KeepStackByte,pc]
    move.b d5,-[a7]
    jsr [KeepStackByte,pc]
    KeepPen:
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l [LineCall::TO,a6],[PictureSave::LINE_PEN,a4]
    Draw:
    move.l [LineCall::TO,a6],-[a7]
    jsr [DrawToPoint,pc]
    movem.l [a7]+,d5-d7/a3-a4
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc

;; Draws a line from the pen to a point, and moves the pen there: the LineTo trap.
;; In: 4(a7) = the point
;; Out: a7 = after the point
;; Keeps: d3-d7, a2-a6
.proc LineTo
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    movea.l [StdLineVector].w,a0
    beq Draw
    movea.l d0,a0
    movea.l [DrawingRoutines::LINE,a0],a0
    Draw:
    jmp [a0]
.endproc

;; Draws a line from the pen to a point that is some way from it, and moves the pen there: the Line trap.
;; In: 4(a7) = how far down, a word, 6(a7) = how far across, a word
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
;; Also: Line (INSIDEMAC3)
.proc LineBy
    movea.l [a5],a0
    movea.l [a0],a0
    move.w [DrawingPort::PEN + Point::ACROSS,a0],d0
    add.w d0,[6,a7]
    move.w [DrawingPort::PEN,a0],d0
    add.w d0,[4,a7]
    jmp [LineTo,pc]
.endproc

;; Moves the pen to a point: the MoveTo trap.
;; In: 4(a7) = the point
;; Out: a7 = after the point
;; Keeps: d0-d7, a2-a6
.proc MoveTo
    movea.l [a7]+,a0
    movea.l [a5],a1
    movea.l [a1],a1
    move.l [a7]+,[DrawingPort::PEN,a1]
    jmp [a0]
.endproc

;; Moves the pen: the Move trap.
;; In: 4(a7) = how far down, a word, 6(a7) = how far across, a word
;; Out: a7 = after the two
;; Keeps: d2-d7, a2-a6
;; Also: Move (INSIDEMAC3)
.proc MoveBy
    movea.l [a7]+,a0
    move.w [a7]+,d0
    move.w [a7]+,d1
    movea.l [a5],a1
    movea.l [a1],a1
    add.w d0,[DrawingPort::PEN,a1]
    add.w d1,[DrawingPort::PEN + Point::ACROSS,a1]
    jmp [a0]
.endproc

;; Draws a line from the pen to a point, and moves the pen there. If a polygon or a region is open, the line goes in it
;; too.
;; In: 4(a7) = the point, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the point
;; Keeps: d3-d7, a2-a6
.proc DrawToPoint
    movem.l d6-d7/a3-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a3
    move.l [4 * 4 + 4,a7],d7
    move.l [DrawingPort::PEN,a3],d6
    tst.l [DrawingPort::POLYGON,a3]
    beq CheckRegion
    movea.l [QuickDrawGlobals::POLYGON,a4],a1
    movea.l [a1],a0

    ; A polygon gets the line's end, and before the first one its start too.
    move.w [a0],d0
    cmpi.w #POLYGON_HEADER_BYTES,d0
    bne AddEnd
    move.l d6,[0,a0,d0.w]
    addq.w #4,d0
    AddEnd:
    move.l d7,[0,a0,d0.w]
    addq.w #4,d0
    move.w d0,[a0]
    cmp.w [QuickDrawGlobals::POLYGON_ROOM,a4],d0
    blt Added
    addi.w #$0100,[QuickDrawGlobals::POLYGON_ROOM,a4]
    move.l a1,-[a7]
    move.w [QuickDrawGlobals::POLYGON_ROOM,a4],-[a7]
    jsr [SetBlockSize,pc]
    Added:
    bra Draw
    CheckRegion:
    tst.l [DrawingPort::REGION,a3]
    beq Draw
    move.l d6,-[a7]
    move.l d7,-[a7]
    move.l [QuickDrawGlobals::EDGES,a4],-[a7]
    pea [QuickDrawGlobals::EDGE_BYTES,a4]
    pea [QuickDrawGlobals::EDGE_ROOM,a4]
    jsr [AddLineEdges,pc]
    Draw:
    move.l d6,-[a7]
    move.l d7,-[a7]
    jsr [DrawLine,pc]
    move.l d7,[DrawingPort::PEN,a3]
    movem.l [a7]+,d6-d7/a3-a4
    move.l [a7]+,[a7]
    rts
.endproc

;; Has lines and shapes not drawn, until <ShowPen> is called as often: the HidePen trap.
;; Keeps: d1-d7, a1-a6
.proc HidePen
    moveq #-1,d0
    bra ShowPen::Count
.endproc

;; Has lines and shapes drawn again, once it was called as often as <HidePen>: the ShowPen trap.
;; Keeps: d1-d7, a1-a6
.proc ShowPen
    moveq #1,d0
    Count:
    movea.l [a5],a0
    movea.l [a0],a0
    add.w d0,[DrawingPort::PEN_VISIBLE,a0]
    rts
.endproc

;; Copies the pen's place, size, mode and pattern: the GetPenState trap.
;; In: 4(a7) = where to, 18 bytes
;; Out: a7 = after the address
;; Keeps: d1-d7, a2-a6
.proc GetPenState
    moveq #1,d0
    bra SetPenState::Copy
.endproc

;; Sets the pen's place, size, mode and pattern: the SetPenState trap.
;; In: 4(a7) = where they are, 18 bytes as <GetPenState> copies them
;; Out: a7 = after the address
;; Keeps: d1-d7, a2-a6
.proc SetPenState
    clr.w d0
    Copy:
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::PEN,a0],a0
    movea.l [4,a7],a1
    tst.w d0
    bne Ordered
    exg a0,a1
    Ordered:
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.w [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a7]+,[a7]
    rts
.endproc

;; Gets the pen's place: the GetPen trap.
;; In: 4(a7) = where to write it, a point
;; Out: a7 = after the address
;; Keeps: d0-d7, a2-a6
.proc GetPen
    movea.l [a5],a0
    movea.l [a0],a0
    movea.l [4,a7],a1
    move.l [DrawingPort::PEN,a0],[a1]
    move.l [a7]+,[a7]
    rts
.endproc

;; Sets the pen's size: the PenSize trap.
;; In: 4(a7) = the size, its height and its width, two words
;; Out: a7 = after the size
;; Keeps: d0-d7, a1-a6
.proc PenSize
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [4,a7],[DrawingPort::PEN_SIZE,a0]
    move.l [a7]+,[a7]
    rts
.endproc

;; Sets how the pen changes the image: the PenMode trap.
;; In: 4(a7) = the mode, a word
;; Out: a7 = after the mode
;; Keeps: d1-d7, a2-a6
.proc PenMode
    moveq #DrawingPort::PEN_MODE,d0
    jmp [SetPortWord,pc]
.endproc

;; Sets the pen's pattern: the PenPat trap.
;; In: 4(a7) = the pattern's address
;; Out: a7 = after the address
;; Keeps: d0-d7, a2-a6
.proc PenPat
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::PEN_PATTERN,a0],a0
    movea.l [4,a7],a1
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    move.l [a7]+,[a7]
    rts
.endproc

;; Sets a black pen of one point that covers what it draws on: the PenNormal trap.
;; Keeps: d1-d7, a1-a6
.proc PenNormal
    movea.l [a5],a0
    movea.l [a0],a0
    move.l #ONE_BY_ONE,[DrawingPort::PEN_SIZE,a0]
    move.w #Mode::PATTERN | Mode::COPY,[DrawingPort::PEN_MODE,a0]
    moveq #-1,d0
    move.l d0,[DrawingPort::PEN_PATTERN,a0]
    move.l d0,[DrawingPort::PEN_PATTERN + 4,a0]
    rts
.endproc

;; Draws a line with the pen, whose place doesn't change. The line is what the pen covers on its way: the points that a
;; slanted one covers are worked out for each line of the image.
;; In: 4(a7) = where it ends, a point, 8(a7) = where it starts, a point, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d0-d7, a1-a6
.proc DrawLine
    link a6,#LineFrame::LOCALS
    movem.l d0-d7/a1-a5,-[a7]
    move.l a7,[LineFrame::STACK,a6]
    move.l a5,[LineFrame::A5,a6]
    movea.l [a5],a0
    move.l [QuickDrawGlobals::WIDE_REGION,a0],[LineFrame::WIDE_REGION,a6]
    movea.l [a0],a3
    tst.w [DrawingPort::PEN_VISIBLE,a3]
    blt.w Done
    move.l a3,[LineFrame::PORT,a6]
    moveq #-8,d0 ; all but the lowest three bits
    and.w [DrawingPort::PEN_MODE,a3],d0
    cmpi.w #Mode::PATTERN,d0
    bne.w Done
    move.w [DrawingPort::PEN_MODE,a3],-[a7]
    pea [DrawingPort::PEN_PATTERN,a3] ; the pattern and the mode, which <ColorPattern> can change
    tst.w [DrawingPort::COLOR_PLANE,a3]
    bmi HasPattern
    jsr [ColorPattern,pc]
    HasPattern:
    move.l [a7]+,[LineFrame::PEN_PATTERN,a6]
    move.w [a7]+,[LineFrame::MODE,a6]
    movea.l a3,a5
    movea.l [DrawingPort::CLIP,a5],a2
    movea.l [a2],a2
    movea.l [DrawingPort::VISIBLE,a5],a3
    movea.l [a3],a3

    ; The rectangle from the line's top left to its bottom right, and the pen's size beyond.
    movem.w [LineCall::TO,a6],d1-d4
    cmp.w d3,d1
    ble DownOrdered
    exg d1,d3
    DownOrdered:
    cmp.w d4,d2
    ble AcrossOrdered
    exg d2,d4
    AcrossOrdered:
    add.w [DrawingPort::PEN_SIZE + Point::ACROSS,a5],d4
    add.w [DrawingPort::PEN_SIZE,a5],d3
    movem.w d1-d4,[LineFrame::BOX,a6]

    ; What can be seen of it.
    pea [LineFrame::BOX,a6]
    pea [DrawingPort::BITS + BitMap::BOUNDS,a5]
    pea [Region::BOX,a2]
    pea [Region::BOX,a3]
    move.w #4,-[a7]
    pea [LineFrame::SEEN,a6]
    jsr [IntersectRectangles,pc]
    beq.w Done
    pea [LineFrame::SEEN,a6]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a5],-[a7]
    movea.l [LineFrame::A5,a6],a5
    jsr [ShieldCursorTrap,pc]
    movea.l [LineFrame::PORT,a6],a5

    ; If the clipping region is a rectangle, and what can be seen of the visible one too, a white or black pattern draws
    ; all points alike: finds if they become black, change or become white, or stay as they are.
    clr.b [LineFrame::ONE_COLOR,a6]
    cmpi.w #RECTANGLE_REGION_BYTES,[a2]
    bne ChooseWay
    cmpi.w #RECTANGLE_REGION_BYTES,[a3]
    beq CheckPattern
    move.l [DrawingPort::VISIBLE,a5],-[a7]
    pea [LineFrame::SEEN,a6]
    jsr [TrimRectangle,pc]
    blt.w Drawn
    bgt ChooseWay
    CheckPattern:
    movea.l [LineFrame::PEN_PATTERN,a6],a0
    move.l [a0]+,d0
    cmp.l [a0]+,d0
    bne ChooseWay
    not.l d0
    beq IsOneColor
    not.l d0
    bne ChooseWay
    eori.w #Mode::NOT,[LineFrame::MODE,a6] ; a white pattern does what a black one does in the inverted mode
    IsOneColor:
    st [LineFrame::ONE_COLOR,a6]
    moveq #7,d0
    and.w [LineFrame::MODE,a6],d0
    move.b [ColorActions,pc,d0.w],d0
    bmi.w Drawn
    move.w d0,[LineFrame::MODE,a6]
    bra ChooseWay

    ;; What a black pattern does in each mode: 0 blackens, 1 inverts, 2 whitens and $FF nothing.
    ColorActions:
    .byte 0, 0, 1, 2 ; <Mode::COPY>, <Mode::OR>, <Mode::XOR>, <Mode::CLEAR>
    .byte 2, $FF, $FF, $FF ; the same with <Mode::NOT>

    ; A line straight down or across is a rectangle, and with a pen of one point and one color it has its own loops.
    ChooseWay:
    movem.w [LineCall::TO,a6],d1-d4
    cmp.w d2,d4
    beq IsStraight
    cmp.w d1,d3
    bgt Slanted
    blt Reverse
    IsStraight:
    tst.b [LineFrame::ONE_COLOR,a6]
    beq DrawRectangle
    cmpi.l #ONE_BY_ONE,[DrawingPort::PEN_SIZE,a5]
    beq.w ThinLine
    DrawRectangle:
    pea [DrawingPort::BITS,a5]
    move.l [a7],-[a7]
    pea [LineFrame::SEEN,a6]
    move.l [a7],-[a7]
    move.w [DrawingPort::PEN_MODE,a5],-[a7]
    pea [DrawingPort::PEN_PATTERN,a5]
    move.l [DrawingPort::CLIP,a5],-[a7]
    move.l [DrawingPort::VISIBLE,a5],-[a7]
    move.l [LineFrame::WIDE_REGION,a6],-[a7]
    movea.l [LineFrame::A5,a6],a5
    jsr [DrawImage,pc]
    bra.w Drawn
    Reverse:
    exg d1,d3
    exg d2,d4

    ; Any other goes from its upper end down.
    Slanted:
    move.w d3,d0
    add.w [DrawingPort::PEN_SIZE,a5],d0
    cmp.w [Region::BOX,a2],d0 ; above or below the clipping region
    ble.w Drawn
    cmp.w [Region::BOX + Rectangle::BOTTOM,a2],d1
    bge.w Drawn

    ; The pen's left and right side at the line's top, with a half to round them.
    move.w d2,[LineFrame::LEFT,a6]
    move.w #$8000,[LineFrame::LEFT + 2,a6]
    move.l [LineFrame::LEFT,a6],[LineFrame::RIGHT,a6]
    move.w [DrawingPort::PEN_SIZE + Point::ACROSS,a5],d0
    ble.w Drawn
    add.w d0,[LineFrame::RIGHT,a6]
    move.w [DrawingPort::PEN_SIZE,a5],d6
    ble.w Drawn

    ; The slope: how far across the line goes for each line down.
    clr.l -[a7]
    move.w d4,-[a7]
    sub.w d2,[a7]
    move.w d3,-[a7]
    sub.w d1,[a7]
    Trap FixRatio
    move.l [a7]+,d7
    move.l d7,[LineFrame::SLOPE,a6]

    ; D6 is how far it goes over the pen's height.
    clr.l -[a7]
    clr.w -[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    Trap FixMul
    move.l [a7]+,d6

    ; The pen covers in one line all that it covers while its lower lines go through it, so one side starts before the
    ; top by the pen's height. That is too much by the slope if it is less than 1 point across to the right for each
    ; down, or up to 1 to the left, and otherwise the other side is moved in by a point.
    move.l d7,d0
    asr.l #1,d0
    add.l d0,[LineFrame::LEFT,a6]
    add.l d0,[LineFrame::RIGHT,a6]
    tst.l d7
    bmi ToLeft
    sub.l d6,[LineFrame::LEFT,a6]
    cmpi.l #$00010000,d7
    bge CutRight
    add.l d7,[LineFrame::LEFT,a6]
    bra SidesDone
    CutRight:
    subq.w #1,[LineFrame::RIGHT,a6]
    bra SidesDone
    ToLeft:
    sub.l d6,[LineFrame::RIGHT,a6]
    cmpi.l #$FFFF0000,d7
    blt CutLeft
    add.l d7,[LineFrame::RIGHT,a6]
    bra SidesDone
    CutLeft:
    addq.w #1,[LineFrame::LEFT,a6]

    ; Goes down to the first line that can be seen.
    SidesDone:
    movem.w [LineFrame::SEEN,a6],d1-d4
    cmp.w [LineFrame::BOX,a6],d1
    beq FindOrigin
    move.w d1,d0
    sub.w [LineFrame::BOX,a6],d0
    move.l d7,d5
    swap d5
    muls d0,d5
    swap d5
    clr.w d5
    move.l d7,d6
    mulu d0,d6
    add.l d6,d5
    add.l d5,[LineFrame::LEFT,a6]
    add.l d5,[LineFrame::RIGHT,a6]

    ; A mask starts at a word of the image.
    FindOrigin:
    move.w [LineFrame::SEEN + Rectangle::LEFT,a6],d2
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    andi.w #$FFF0,d2
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    move.w d2,[LineFrame::ORIGIN,a6]
    tst.b [LineFrame::ONE_COLOR,a6]
    bne.w FindLine

    ; The masks go on the stack: one for both regions, and one for each that isn't a rectangle.
    move.w [LineFrame::SEEN + Rectangle::RIGHT,a6],d0
    sub.w d2,d0
    lsr.w #5,d0
    move.w d0,[LineFrame::MASK_LONGS,a6]
    NextMaskLong:
    clr.l -[a7]
    dbf d0,NextMaskLong
    move.l a7,[LineFrame::MASK,a6]
    clr.w d5
    move.w #FIRST_LINE,[LineFrame::CLIP_MASK + RegionMask::LINE,a6]
    move.w #REGION_END,[LineFrame::CLIP_MASK + RegionMask::NEXT_LINE,a6]
    cmpi.w #RECTANGLE_REGION_BYTES,[a2]
    beq CheckVisible
    addq.w #2,d5
    movea.l a2,a0
    lea [LineFrame::CLIP_MASK,a6],a1
    bsr StartMask
    CheckVisible:
    move.w #FIRST_LINE,[LineFrame::VISIBLE_MASK + RegionMask::LINE,a6]
    move.w #REGION_END,[LineFrame::VISIBLE_MASK + RegionMask::NEXT_LINE,a6]
    cmpi.w #RECTANGLE_REGION_BYTES,[a3]
    beq MasksStarted
    addq.w #4,d5
    movea.l a3,a0
    lea [LineFrame::VISIBLE_MASK,a6],a1
    pea [MasksStarted,pc]
    StartMask:
    move.w [LineFrame::SEEN + Rectangle::LEFT,a6],d0
    move.w [LineFrame::SEEN + Rectangle::RIGHT,a6],d1
    move.w [LineFrame::ORIGIN,a6],d2
    jmp [StartRegionMask,pc]
    MasksStarted:
    move.w d5,[LineFrame::REGIONS,a6]
    bne FindLine

    ; Only rectangles: one mask serves for all lines.
    movea.l [LineFrame::MASK,a6],a0
    move.w [LineFrame::SEEN + Rectangle::LEFT,a6],d3
    sub.w [LineFrame::ORIGIN,a6],d3
    move.w [LineFrame::SEEN + Rectangle::RIGHT,a6],d4
    sub.w [LineFrame::ORIGIN,a6],d4
    jsr [InvertColumns,pc]
    FindLine:
    move.w [LineFrame::SEEN,a6],d1
    sub.w [DrawingPort::BITS + BitMap::BOUNDS,a5],d1
    mulu [DrawingPort::BITS + BitMap::ROW_BYTES,a5],d1
    add.l [DrawingPort::BITS,a5],d1
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    lsr.w #3,d2
    ext.l d2
    add.l d2,d1
    move.l d1,[LineFrame::IMAGE_LINE,a6]
    move.w [LineFrame::ORIGIN,a6],d1
    sub.w d1,[LineFrame::LEFT,a6]
    sub.w d1,[LineFrame::RIGHT,a6]
    sub.w d1,[LineFrame::SEEN + Rectangle::LEFT,a6]
    sub.w d1,[LineFrame::SEEN + Rectangle::RIGHT,a6]
    tst.b [LineFrame::ONE_COLOR,a6]
    beq UsePattern

    ; One color: each line is a run of points.
    move.w [LineFrame::MODE,a6],d2
    jsr [SelectRun,pc]
    lea [BitsBefore,pc],a0
    lea [LineFrame::SEEN,a6],a3
    move.l [LineFrame::SLOPE,a6],d7
    move.w [DrawingPort::BITS + BitMap::ROW_BYTES,a5],d6
    movea.l [LineFrame::IMAGE_LINE,a6],a5
    move.w [LineFrame::SEEN + Rectangle::BOTTOM,a6],d5
    sub.w [LineFrame::SEEN,a6],d5
    subq.w #1,d5
    NextRun:
    move.w [LineFrame::LEFT,a6],d1
    move.w [LineFrame::RIGHT,a6],d2
    movea.l a5,a1
    jsr [DrawRun,pc]
    adda.w d6,a5
    add.l d7,[LineFrame::LEFT,a6]
    add.l d7,[LineFrame::RIGHT,a6]
    dbf d5,NextRun
    bra.w Drawn

    ; A pattern, or a region that isn't a rectangle: each line goes through the mask.
    UsePattern:
    move.w [LineFrame::MODE,a6],d2
    jsr [SelectMaskedRun,pc]
    .if SE_ROM
    moveq #0,d7
    .else
    clr.l d7
    .endif
    move.w [LineFrame::MODE,a6],d2
    bclr #2,d2 ; <Mode::NOT>
    beq HasInversion
    not.l d7
    HasInversion:
    move.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    movea.l [LineFrame::PEN_PATTERN,a6],a0
    lea [LineFrame::PATTERN,a6],a1
    movea.l [LineFrame::A5,a6],a5
    jsr [ExpandPattern,pc]
    movea.l [LineFrame::PORT,a6],a5
    moveq #$0F,d7
    and.w [LineFrame::SEEN,a6],d7
    lsl.w #2,d7
    lea [LineFrame::SEEN,a6],a3
    move.w [DrawingPort::BITS + BitMap::ROW_BYTES,a5],d5
    movea.l [LineFrame::IMAGE_LINE,a6],a5
    move.l [LineFrame::SLOPE,a6],d4
    move.w [LineFrame::SEEN,a6],[LineFrame::LINE,a6]
    NextLine:
    bsr MaskLine
    move.l [LineFrame::PATTERN,a6,d7.w],d6
    move.w [LineFrame::LEFT,a6],d1
    move.w [LineFrame::RIGHT,a6],d2
    lea [BitsBefore,pc],a0
    movea.l a5,a1
    movea.l [LineFrame::MASK,a6],a2
    jsr [DrawRun,pc]
    addq.w #4,d7
    andi.w #$003F,d7
    adda.w d5,a5
    add.l d4,[LineFrame::LEFT,a6]
    add.l d4,[LineFrame::RIGHT,a6]
    addq.w #1,[LineFrame::LINE,a6]
    move.w [LineFrame::LINE,a6],d0
    cmp.w [LineFrame::SEEN + Rectangle::BOTTOM,a6],d0
    blt NextLine
    Drawn:
    movea.l [LineFrame::A5,a6],a5
    jsr [ShowCursorTrap,pc]
    Done:
    movea.l [LineFrame::STACK,a6],a7
    movem.l [a7]+,d0-d7/a1-a5
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]

    ; Makes the mask for the line D0 = <LineFrame::LINE>.
    MaskLine:
    move.w [LineFrame::LINE,a6],d0
    move.w [LineFrame::REGIONS,a6],d1
    move.w [MaskWays,pc,d1.w],d1
    jmp [MaskWays,pc,d1.w]

    ;; Where <MaskLine> goes for each <LineFrame::REGIONS>.
    MaskWays:
    WayFrom MaskWays, HasMask
    WayFrom MaskWays, MaskClip
    WayFrom MaskWays, MaskVisible
    WayFrom MaskWays, MaskBoth
    MaskClip:
    lea [LineFrame::CLIP_MASK,a6],a1
    MaskOne:
    jsr [MaskRegionLine,pc]
    move.l [RegionMask::MASK,a1],[LineFrame::MASK,a6]
    HasMask:
    rts
    MaskVisible:
    lea [LineFrame::VISIBLE_MASK,a6],a1
    bra MaskOne
    MaskBoth:
    lea [LineFrame::CLIP_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    lea [LineFrame::VISIBLE_MASK,a6],a1
    jsr [MaskRegionLine,pc]
    movea.l [LineFrame::CLIP_MASK + RegionMask::MASK,a6],a0
    movea.l [LineFrame::VISIBLE_MASK + RegionMask::MASK,a6],a1
    movea.l [LineFrame::MASK,a6],a2
    move.w [LineFrame::MASK_LONGS,a6],d1
    NextBoth:
    move.l [a0]+,d0
    and.l [a1]+,d0
    move.l d0,[a2]+
    dbf d1,NextBoth
    rts

    ; A straight line of one point. Across: D6 is a mask of its points in the first word and D3 of those in the last,
    ; and D2 the words from the one to the other.
    ThinLine:
    cmp.w d1,d3
    bne.w ThinDown
    bsr.w FindPoint
    move.w [BitsFrom - BitsBefore,a0,d0.w],d6
    move.w [LineFrame::SEEN + Rectangle::RIGHT,a6],d2
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d2
    move.w d2,d0
    andi.w #$000F,d0
    add.w d0,d0
    move.w [0,a0,d0.w],d3
    lsr.w #4,d2
    cmpi.w #1,[LineFrame::MODE,a6] ; blacken, invert or whiten
    blt BlackenAcross
    beq InvertAcross

    ; Whitens.
    not.w d6
    not.w d3
    sub.w d1,d2
    beq LastWhite
    and.w d6,[a4]+
    .if SE_ROM
    moveq #0,d6
    .else
    clr.l d6
    .endif
    subq.w #1,d2
    beq LastWhite
    lsr.w #1,d2
    bcc WhitenLongs
    move.w d6,[a4]+
    subq.w #1,d2
    bra MoreWhite
    NextTwoWhite:
    move.l d6,[a4]+
    WhitenLongs:
    move.l d6,[a4]+
    subq.w #2,d2
    MoreWhite:
    bgt NextTwoWhite
    beq WhitenLongs
    LastWhite:
    or.w d3,d6
    and.w d6,[a4]
    bra.w Drawn
    InvertAcross:
    sub.w d1,d2
    beq LastInverted
    eor.w d6,[a4]+
    moveq #-1,d6
    subq.w #1,d2
    beq LastInverted
    lsr.w #1,d2
    bcc InvertLongs
    eor.w d6,[a4]+
    subq.w #1,d2
    bra MoreInverted
    NextTwoInverted:
    not.l [a4]+
    InvertLongs:
    not.l [a4]+
    subq.w #2,d2
    MoreInverted:
    bgt NextTwoInverted
    beq InvertLongs
    LastInverted:
    and.w d3,d6
    eor.w d6,[a4]
    bra.w Drawn
    BlackenAcross:
    sub.w d1,d2
    beq LastBlack
    or.w d6,[a4]+
    moveq #-1,d6
    subq.w #1,d2
    beq LastBlack
    lsr.w #1,d2
    bcc BlackenLongs
    move.w d6,[a4]+
    subq.w #1,d2
    bra MoreBlack
    NextTwoBlack:
    move.l d6,[a4]+
    BlackenLongs:
    move.l d6,[a4]+
    subq.w #2,d2
    MoreBlack:
    bgt NextTwoBlack
    beq BlackenLongs
    LastBlack:
    and.w d3,d6
    or.w d6,[a4]
    bra.w Drawn

    ; Straight down: D0 is the point's bit.
    ThinDown:
    bsr FindPoint
    move.w [BitsAt - BitsBefore,a0,d0.w],d0
    move.w [LineFrame::SEEN + Rectangle::BOTTOM,a6],d1
    sub.w [LineFrame::SEEN,a6],d1
    subq.w #1,d1
    cmpi.w #1,[LineFrame::MODE,a6]
    blt NextBlack
    beq NextInverted
    not.w d0
    NextWhite:
    and.w d0,[a4]
    adda.w d7,a4
    dbf d1,NextWhite
    bra.w Drawn
    NextInverted:
    eor.w d0,[a4]
    adda.w d7,a4
    dbf d1,NextInverted
    bra.w Drawn
    NextBlack:
    or.w d0,[a4]
    adda.w d7,a4
    dbf d1,NextBlack
    bra.w Drawn

    ; Gets the top left point's word, A4, the image's bytes for a line, D7, the word's number in the line, D1, and the
    ; point's place in <BitsBefore>, A0, D0.
    FindPoint:
    movea.l [DrawingPort::BITS,a5],a4
    move.w [LineFrame::SEEN,a6],d0
    sub.w [DrawingPort::BITS + BitMap::BOUNDS,a5],d0
    move.w [DrawingPort::BITS + BitMap::ROW_BYTES,a5],d7
    mulu d7,d0
    adda.l d0,a4
    move.w [LineFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a5],d0
    move.w d0,d1
    lsr.w #4,d1
    adda.w d1,a4
    adda.w d1,a4
    lea [BitsBefore,pc],a0
    andi.w #$000F,d0
    add.w d0,d0
    rts
.endproc

;; Adds a line to a region's edges: for each line that it goes through, the column where it changes to the next one. An
;; edge is two points in the same line of the image, and the points between them change from outside to inside or back.
;; In: 4(a7) = where the edges' room in bytes is, a word, 8(a7) = where the number of bytes used is, a word, 12(a7) = a
;; handle to the edges, 16(a7) = where the line ends, a point, 20(a7) = where it starts, a point
;; Out: a7 = after the five
;; Keeps: d3-d7, a2-a6
.proc AddLineEdges
    movem.l d3-d7/a2-a4,-[a7]
    move.w [LineEdgesCall::FROM + Point::ACROSS,a7],d2
    move.w [LineEdgesCall::TO + Point::ACROSS,a7],d4
    cmp.w d2,d4 ; straight down has no edges
    beq.w Done
    move.w d2,d0
    sub.w d4,d0
    bpl AcrossPositive
    neg.w d0
    AcrossPositive:
    move.w [LineEdgesCall::FROM,a7],d1
    sub.w [LineEdgesCall::TO,a7],d1
    bpl DownPositive
    neg.w d1

    ; There can be as many edges as the smaller distance and 1, of 8 bytes each.
    DownPositive:
    cmp.w d1,d0
    ble HasCount
    move.w d1,d0
    HasCount:
    addq.w #1,d0
    lsl.w #3,d0
    movea.l [LineEdgesCall::EDGES,a7],a3
    movea.l [LineEdgesCall::BYTES,a7],a4
    add.w [a4],d0
    movea.l [LineEdgesCall::ROOM,a7],a0
    cmp.w [a0],d0
    ble HasRoom
    addi.w #MORE_EDGE_ROOM,d0
    move.w d0,[a0]
    move.l a3,-[a7]
    move.w d0,-[a7]
    jsr [SetBlockSize,pc]
    move.w [LineEdgesCall::FROM + Point::ACROSS,a7],d2
    HasRoom:
    movea.l [a3],a3
    adda.w [a4],a3
    move.w [LineEdgesCall::FROM,a7],d1
    move.w [LineEdgesCall::TO,a7],d3
    cmp.w d1,d3
    bne Slanted

    ; Straight across: one edge.
    move.w d1,[a3]+
    move.w d2,[a3]+
    move.w d3,[a3]+
    move.w d4,[a3]+
    bra SetBytes
    Slanted:
    bgt FromTop
    exg d1,d3
    exg d2,d4
    FromTop:
    move.w d1,d6
    clr.l -[a7]
    move.w d4,-[a7]
    sub.w d2,[a7]
    move.w d3,-[a7]
    sub.w d1,[a7]
    Trap FixRatio
    move.l [a7]+,d7

    ; D1 is the column, with a half to round it, where the edge changes from this line of the image to the next: at
    ; first the one at the middle of this line, and for a slope of less than a point to the right that of the next line.
    ; For one of more than a point to the left it is a point more.
    move.w d2,d1
    swap d1
    move.w #$8000,d1
    move.l d7,d0
    asr.l #1,d0
    add.l d0,d1 ; half of the slope
    move.l #1 << 16,d0 ; a point
    tst.l d7
    bmi ToLeft
    cmp.l d0,d7
    bge HasColumn
    add.l d7,d1
    bra HasColumn
    ToLeft:
    cmpi.l #$FFFF0000,d7
    bge HasColumn
    add.l d0,d1
    HasColumn:
    move.w d2,d5
    NextLine:
    swap d1
    cmp.w d1,d5
    beq SameColumn
    move.w d6,[a3]+
    move.w d5,[a3]+
    move.w d1,d5
    move.w d6,[a3]+
    move.w d5,[a3]+
    SameColumn:
    swap d1
    addq.w #1,d6
    add.l d7,d1
    cmp.w d6,d3
    bne NextLine

    ; What is left to the line's end.
    cmp.w d4,d5
    beq SetBytes
    move.w d6,[a3]+
    move.w d5,[a3]+
    move.w d6,[a3]+
    move.w d4,[a3]+
    SetBytes:
    movea.l [LineEdgesCall::EDGES,a7],a0
    suba.l [a0],a3
    move.w a3,[a4]
    Done:
    movem.l [a7]+,d3-d7/a2-a4
    movea.l [a7]+,a0
    adda.w #$0014,a7
    jmp [a0]
.endproc
