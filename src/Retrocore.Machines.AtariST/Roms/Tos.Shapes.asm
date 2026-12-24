; retrocore: style=strict
;; TOS: THE VDI'S SHAPES
;;
;; Lines from point to point, cut to the rectangle to draw in, and what is made of them: polygons, rectangles with round
;; corners, arcs, circles, wide lines and arrows. The routines take their points where <PointInput> says and their
;; number from <CallControl>, as a program's call does, and write new points over those that they got, which in a
;; program's call are the copy in <CallPoints>. Coordinates are words that count pixels from the screen's left upper
;; corner. Tos.asm describes the system as a whole.

;; Draws lines of one pixel from each point to the next, with <LineMask> and the color in <ColorBit0> and on.
;; In: CallControl, PointInput = the number of points and the points
.proc DrawPolyline
    .enum Frame
        LOCALS = -6
        NEXT_POINT = -6
        LEFT_TO_DRAW = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    clr.w [IsLastLine]
    move.l [PointInput],[Frame::NEXT_POINT,a6]
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_POINTS,a0],d0
    subq.w #1,d0
    move.w d0,[Frame::LEFT_TO_DRAW,a6]
    bra TestEnd
    NextLine:
    cmpi.w #1,[Frame::LEFT_TO_DRAW,a6]
    bne GetEnds
    move.w #1,[IsLastLine]
    GetEnds:
    movea.l [Frame::NEXT_POINT,a6],a5
    move.w [a5]+,[X1]
    move.w [a5]+,[Y1]
    move.w [a5],[X2]
    move.w [2,a5],[Y2]
    move.l a5,[Frame::NEXT_POINT,a6]
    tst.w [Clips]
    beq DrawWhole
    bsr ClipLine
    tst.w d0
    beq Skip
    jsr [DrawLine]
    Skip:
    bra CountLine
    DrawWhole:
    jsr [DrawLine]
    CountLine:
    subq.w #1,[Frame::LEFT_TO_DRAW,a6]
    TestEnd:
    tst.w [Frame::LEFT_TO_DRAW,a6]
    bgt NextLine
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Cuts a line to the rectangle to draw in. As long as an end is outside, it goes to where the line crosses one of the
;; edges that it is beyond.
;; In: X1, Y1, X2, Y2 = the line's ends
;; Out: d0 = 1, or 0 when no part of the line is inside; X1, Y1, X2, Y2 = the ends of the part
.proc ClipLine
    .enum Frame
        LOCALS = -$A
        SIDES = -$A
        SIDES_2 = -8
        SIDES_1 = -6
        DOWN = -4
        ACROSS = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    bra.w TestEnds

    ; Both ends are beyond the same edge, so that all of the line is.
    CutLine:
    move.w [Frame::SIDES_1,a6],d0
    and.w [Frame::SIDES_2,a6],d0
    beq ChooseEnd
    clr.w d0
    bra.w Return

    ; The end to move is the first one, if it is outside.
    ChooseEnd:
    tst.w [Frame::SIDES_1,a6]
    beq UseSecond
    move.w [Frame::SIDES_1,a6],[Frame::SIDES,a6]
    movea.l #X1,a5
    movea.l #Y1,a4
    bra GetSpans
    UseSecond:
    move.w [Frame::SIDES_2,a6],[Frame::SIDES,a6]
    movea.l #X2,a5
    movea.l #Y2,a4
    GetSpans:
    move.w [X2],d0
    sub.w [X1],d0
    move.w d0,[Frame::ACROSS,a6]
    move.w [Y2],d0
    sub.w [Y1],d0
    move.w d0,[Frame::DOWN,a6]
    btst #0,[Frame::SIDES + 1,a6]
    beq TestRight
    move.w [Frame::ACROSS,a6],[a7]
    move.w [ClipLeft],-[a7]
    move.w [X1],d0
    sub.w d0,[a7]
    move.w [Frame::DOWN,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    add.w [Y1],d0
    move.w d0,[a4]
    move.w [ClipLeft],[a5]
    bra.w TestEnds
    TestRight:
    btst #1,[Frame::SIDES + 1,a6]
    beq TestTop
    move.w [Frame::ACROSS,a6],[a7]
    move.w [ClipRight],-[a7]
    move.w [X1],d0
    sub.w d0,[a7]
    move.w [Frame::DOWN,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    add.w [Y1],d0
    move.w d0,[a4]
    move.w [ClipRight],[a5]
    bra TestEnds
    TestTop:
    btst #2,[Frame::SIDES + 1,a6]
    beq TestBottom
    move.w [Frame::DOWN,a6],[a7]
    move.w [ClipTop],-[a7]
    move.w [Y1],d0
    sub.w d0,[a7]
    move.w [Frame::ACROSS,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    add.w [X1],d0
    move.w d0,[a5]
    move.w [ClipTop],[a4]
    bra TestEnds
    TestBottom:
    btst #3,[Frame::SIDES + 1,a6]
    beq TestEnds
    move.w [Frame::DOWN,a6],[a7]
    move.w [ClipBottom],-[a7]
    move.w [Y1],d0
    sub.w d0,[a7]
    move.w [Frame::ACROSS,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    add.w [X1],d0
    move.w d0,[a5]
    move.w [ClipBottom],[a4]
    TestEnds:
    move.w [Y2],[a7]
    move.w [X2],-[a7]
    bsr FindSides
    addq.l #2,a7
    move.w d0,[Frame::SIDES_2,a6]
    move.w d0,-[a7]
    move.w [Y1],-[a7]
    move.w [X1],-[a7]
    bsr FindSides
    addq.l #4,a7
    move.w d0,[Frame::SIDES_1,a6]
    or.w [a7]+,d0
    bne.w CutLine
    moveq #1,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; Tells beyond which edges of the rectangle to draw in a point is.
;; In: a7 = the stack, with the return address, the column and the line, words
;; Out: d0 = bit 0 for the left edge, bit 1 for the right one, bit 2 for the upper one and bit 3 for the lower one, set
;;   when the point is beyond it
.proc FindSides
    .enum Frame
        LOCALS = -6
        SIDES = -2
        X = 8
        Y = $A
    .endenum
    link a6,#Frame::LOCALS
    clr.w [Frame::SIDES,a6]
    move.w [Frame::X,a6],d0
    cmp.w [ClipLeft],d0
    bge TestRight
    move.w #1,[Frame::SIDES,a6]
    bra TestTop
    TestRight:
    move.w [Frame::X,a6],d0
    cmp.w [ClipRight],d0
    ble TestTop
    move.w #2,[Frame::SIDES,a6]
    TestTop:
    move.w [Frame::Y,a6],d0
    cmp.w [ClipTop],d0
    bge TestBottom
    addq.w #4,[Frame::SIDES,a6]
    bra Return
    TestBottom:
    move.w [Frame::Y,a6],d0
    cmp.w [ClipBottom],d0
    ble Return
    addq.w #8,[Frame::SIDES,a6]
    Return:
    move.w [Frame::SIDES,a6],d0
    unlk a6
    rts
.endproc

;; Fills a polygon, line by line from its lowest one up, but for its uppermost line, and draws its outline if that is
;; set. The room for the points must have a place for one more, the first again.
;; In: CallControl, PointInput = the number of points and the points
.proc FillPolygon
    ; D6: the line. D7: the left.
    link a6,#-2
    movem.l d4-d7/a5,-[a7]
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

    ; <IsLastLine> stays 0 until the outline's last line.
    clr.w [IsLastLine]

    ; The first and the last line.
    movea.l [PointInput],a5
    addq.l #2,a5
    move.w [a5]+,d0
    move.w d0,[PolygonTop]
    move.w d0,[PolygonBottom]
    addq.l #2,a5
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_POINTS,a0],d7
    subq.w #1,d7
    bra TestEnd
    NextPoint:
    move.w [a5]+,d6
    addq.l #2,a5
    cmp.w [PolygonTop],d6
    bge TestBottom
    move.w d6,[PolygonTop]
    bra CountPoint
    TestBottom:
    cmp.w [PolygonBottom],d6
    ble CountPoint
    move.w d6,[PolygonBottom]
    CountPoint:
    subq.w #1,d7
    TestEnd:
    tst.w d7
    bgt NextPoint

    ; Only the lines within the rectangle count.
    tst.w [Clips]
    beq Close
    move.w [PolygonTop],d0
    cmp.w [ClipTop],d0
    bge CutBottom
    move.w [PolygonBottom],d0
    cmp.w [ClipTop],d0
    blt Outside
    move.w [ClipTop],d0
    subq.w #1,d0
    move.w d0,[PolygonTop]
    .if TOS_VERSION < $104
    cmpi.w #1,[PolygonTop]
    bge HasTop
    move.w #1,[PolygonTop]
    HasTop:
    .endif
    bra CutBottom
    Outside:
    bra.w Return
    CutBottom:
    move.w [PolygonBottom],d0
    cmp.w [ClipBottom],d0
    ble Close
    move.w [PolygonTop],d0
    cmp.w [ClipBottom],d0
    bgt OutsideToo
    move.w [ClipBottom],[PolygonBottom]
    bra Close
    OutsideToo:
    bra.w Return

    ; The first point goes to the end once more.
    Close:
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_POINTS,a0],d6
    asl.w #1,d6
    movea.l [PointInput],a5
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [a5],[a0]
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [2,a5],[2,a0]
    move.w [PolygonBottom],[Y1]
    bra TestLine
    NextLine:
    clr.w [Crossings]
    jsr [DrawPolygonRow]
    subq.w #1,[Y1]
    TestLine:
    move.w [Y1],d0
    cmp.w [PolygonTop],d0
    bgt NextLine

    ; The outline has one line more than a program's `v_pline` with the same points would have. It has no pattern, and
    ; the color of the filling.
    movea.l [CurrentWorkstation],a0
    cmpi.w #1,[Workstation::OUTLINES_FILLS,a0]
    bne Return
    move.w #$FFFF,[LineMask]
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_POINTS,a0],d0
    movea.l [CallControl],a1
    addq.w #1,[ControlArray::INPUT_POINTS,a1]
    bsr.w DrawPolyline
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a5
    unlk a6
    rts
.endproc

;; Draws a rectangle with round corners as a polygon of 20 points, filled or not. Each corner has five points, at 0,
;; 22.5, 45, 67.5 and 90 degrees of an ellipse.
;; In: a5 = the address in <PointInput>, of two corners of the rectangle
.proc DrawRoundedBox
    .enum Frame
        LOCALS = -4
        HALF_HEIGHT = -4
        HALF_WIDTH = -2
    .endenum
    ; D6: the place to write to. D7: the place to read from.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]

    ; The left lower corner comes first here.
    clr.w [a7]
    move.l a5,-[a7]
    jsr [OrderCorners]
    addq.l #4,a7
    movea.l [PointInput],a5
    move.w [a5]+,[X1]
    move.w [a5]+,[Y1]
    move.w [a5]+,[X2]
    move.w [a5],[Y2]
    move.w [X2],d0
    sub.w [X1],d0
    ext.l d0
    divs #2,d0
    move.w d0,[Frame::HALF_WIDTH,a6]
    move.w [Y1],d0
    sub.w [Y2],d0
    ext.l d0
    divs #2,d0
    move.w d0,[Frame::HALF_HEIGHT,a6]

    ; The corners are as wide as the 64th part of the screen, or half of the rectangle if that is less.
    move.w [DeviceTable],d0
    asr.w #6,d0
    move.w d0,[RadiusX]
    move.w [RadiusX],d0
    cmp.w [Frame::HALF_WIDTH,a6],d0
    ble GetHeight
    move.w [Frame::HALF_WIDTH,a6],[RadiusX]
    GetHeight:
    move.w [PixelHeight],[a7]
    move.w [PixelWidth],-[a7]
    move.w [RadiusX],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[RadiusY]
    move.w [RadiusY],d0
    cmp.w [Frame::HALF_HEIGHT,a6],d0
    ble GetCorner
    move.w [Frame::HALF_HEIGHT,a6],[RadiusY]

    ; The five points of one corner, as distances from the ellipse's center, go to the start of the points.
    GetCorner:
    movea.l [PointInput],a5
    clr.w [a5]+
    move.w [RadiusY],[a5]+
    move.w #WHOLE,[a7]
    move.w [RadiusX],-[a7]
    move.w #ANGLE_67_5,-[a7]
    jsr [GetCosine]
    addq.l #2,a7
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[a5]+
    move.w #WHOLE,[a7]
    move.w [RadiusY],-[a7]
    move.w #ANGLE_67_5,-[a7]
    jsr [GetSine]
    addq.l #2,a7
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[a5]+
    move.w #WHOLE,[a7]
    move.w [RadiusX],-[a7]
    move.w #ANGLE_45,-[a7]
    jsr [GetCosine]
    addq.l #2,a7
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[a5]+
    move.w #WHOLE,[a7]
    move.w [RadiusY],-[a7]
    move.w #ANGLE_45,-[a7]
    jsr [GetSine]
    addq.l #2,a7
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[a5]+
    move.w #WHOLE,[a7]
    move.w [RadiusX],-[a7]
    move.w #ANGLE_22_5,-[a7]
    jsr [GetCosine]
    addq.l #2,a7
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[a5]+
    move.w #WHOLE,[a7]
    move.w [RadiusY],-[a7]
    move.w #ANGLE_22_5,-[a7]
    jsr [GetSine]
    addq.l #2,a7
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[a5]+
    move.w [RadiusX],[a5]+
    clr.w [a5]

    ; The right lower corner gets the points 5 to 9. The points' order goes around the rectangle, so every other corner
    ; takes them from the last to the first.
    movea.l [PointInput],a5
    move.w [X2],d0
    sub.w [RadiusX],d0
    move.w d0,[CenterX]
    move.w [Y1],d0
    sub.w [RadiusY],d0
    move.w d0,[CenterY]
    moveq #10,d6
    moveq #9,d7
    bra TestSecond
    NextOfSecond:
    movea.w d7,a0
    adda.l a0,a0
    move.w [0,a5,a0.l],d0
    add.w [CenterY],d0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[2,a1]
    subq.w #1,d7
    movea.w d7,a0
    adda.l a0,a0
    move.w [0,a5,a0.l],d0
    add.w [CenterX],d0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    addq.w #2,d6
    subq.w #1,d7
    TestSecond:
    tst.w d7
    bge NextOfSecond

    ; The left lower corner.
    move.w [X1],d0
    add.w [RadiusX],d0
    move.w d0,[CenterX]
    moveq #20,d6
    clr.w d7
    bra TestThird
    NextOfThird:
    move.w [CenterX],d0
    movea.w d7,a1
    adda.l a1,a1
    move.w [0,a5,a1.l],d1
    sub.w d1,d0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    addq.w #1,d7
    addq.w #1,d6
    movea.w d7,a0
    adda.l a0,a0
    move.w [0,a5,a0.l],d0
    add.w [CenterY],d0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    addq.w #1,d6
    addq.w #1,d7
    TestThird:
    cmp.w #10,d7
    blt NextOfThird

    ; The left upper corner.
    move.w [Y2],d0
    add.w [RadiusY],d0
    move.w d0,[CenterY]
    moveq #30,d6
    moveq #9,d7
    bra TestFourth
    NextOfFourth:
    move.w [CenterY],d0
    movea.w d7,a1
    adda.l a1,a1
    move.w [0,a5,a1.l],d1
    sub.w d1,d0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[2,a1]
    subq.w #1,d7
    move.w [CenterX],d0
    movea.w d7,a1
    adda.l a1,a1
    move.w [0,a5,a1.l],d1
    sub.w d1,d0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    addq.w #2,d6
    subq.w #1,d7
    TestFourth:
    tst.w d7
    bge NextOfFourth

    ; The right upper corner, whose points take the place of the distances.
    move.w [X2],d0
    sub.w [RadiusX],d0
    move.w d0,[CenterX]
    clr.w d6
    clr.w d7
    bra TestFirst
    NextOfFirst:
    movea.w d7,a0
    adda.l a0,a0
    move.w [0,a5,a0.l],d0
    add.w [CenterX],d0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    addq.w #1,d7
    addq.w #1,d6
    move.w [CenterY],d0
    movea.w d7,a1
    adda.l a1,a1
    move.w [0,a5,a1.l],d1
    sub.w d1,d0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    addq.w #1,d6
    addq.w #1,d7
    TestFirst:
    cmp.w #10,d7
    blt NextOfFirst

    ; The first point again closes the shape.
    move.w [a5],[$50,a5]
    move.w [2,a5],[$52,a5]
    movea.l [CallControl],a5
    move.w #21,[ControlArray::INPUT_POINTS,a5]

    ; `v_rbox` draws the lines as <DrawLines> does, and `v_rfbox` fills the shape.
    cmpi.w #8,[ControlArray::SUBFUNCTION,a5]
    bne.w Fill
    movea.l [CurrentWorkstation],a4
    move.w [Workstation::LINE_STYLE,a4],d7
    cmp.w #6,d7
    bge UseOwnStyle
    movea.w d7,a0
    adda.l a0,a0
    movea.l #LineStyles,a1
    move.w [0,a0,a1.l],d0
    bra SetStyle
    UseOwnStyle:
    move.w [Workstation::OWN_LINE_STYLE,a4],d0
    SetStyle:
    move.w d0,[LineMask]
    move.w [Workstation::LINE_COLOR,a4],d7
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
    cmpi.w #1,[Workstation::LINE_WIDTH,a4]
    bne DrawWide
    bsr.w DrawPolyline
    bra ToReturn
    DrawWide:
    bsr.w DrawWideLines
    ToReturn:
    bra Return
    Fill:
    bsr.w FillPolygon
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; `v_arc` and `v_pieslice`: draws an arc of a circle, or fills it with the two lines to the center. The radius is in
;; the fourth point, and the angles are the words given, counterclockwise from the right.
.proc DrawCircleArc
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [IntegerInput],a5
    move.w [a5]+,[ArcStart]
    move.w [a5],[ArcEnd]

    ; From an angle to itself the arc has no length.
    move.w [ArcEnd],d0
    sub.w [ArcStart],d0
    move.w d0,[ArcSpan]
    tst.w [ArcSpan]
    bge GetRadius
    addi.w #ANGLE_360,[ArcSpan]
    GetRadius:
    movea.l [PointInput],a5
    move.w [$C,a5],[RadiusX]
    move.w [PixelHeight],[a7]
    move.w [PixelWidth],-[a7]
    move.w [RadiusX],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[RadiusY]
    bsr SetArcSteps
    .if TOS_VERSION < $102
    move.w #$E10,[a7]
    move.w [ArcSteps],-[a7]
    move.w [ArcSpan],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[ArcSteps]
    tst.w [ArcSteps]
    beq Return
    .endif
    move.w [a5]+,[CenterX]
    move.w [a5],[CenterY]
    bsr.w DrawArc
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Chooses the number of straight pieces for an arc: a quarter of the larger radius, from 32 to 128. Its angle doesn't
;; count.
;; In: RadiusX, RadiusY = the radii
;; Out: ArcSteps = the number
.proc SetArcSteps
    link a6,#-4
    move.w [RadiusX],d0
    cmp.w [RadiusY],d0
    ble UseHeight
    move.w [RadiusX],[ArcSteps]
    bra Divide
    UseHeight:
    move.w [RadiusY],[ArcSteps]
    Divide:
    move.w [ArcSteps],d0
    asr.w #2,d0
    move.w d0,[ArcSteps]
    cmpi.w #32,[ArcSteps]
    bge TestMost
    move.w #32,[ArcSteps]
    bra Return
    TestMost:
    cmpi.w #128,[ArcSteps]
    ble Return
    move.w #128,[ArcSteps]
    Return:
    unlk a6
    rts
.endproc

;; `v_ellarc` and `v_ellpie`: draws an arc of an ellipse, or fills it with the two lines to the center. The radii are
;; the second point.
.proc DrawEllipseArc
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [IntegerInput],a5
    move.w [a5]+,[ArcStart]
    move.w [a5],[ArcEnd]
    move.w [ArcEnd],d0
    sub.w [ArcStart],d0
    move.w d0,[ArcSpan]
    tst.w [ArcSpan]
    bge GetCenter
    addi.w #ANGLE_360,[ArcSpan]
    GetCenter:
    movea.l [PointInput],a5
    move.w [a5]+,[CenterX]
    move.w [a5]+,[CenterY]
    move.w [a5]+,[RadiusX]
    move.w [a5],[RadiusY]

    ; With coordinates that count from the bottom, the second radius is made a distance from the screen's last line.
    movea.l [CurrentWorkstation],a0
    cmpi.w #2,[Workstation::RAW_POINTS,a0]
    bge Draw
    move.w [LastLine],d0
    sub.w [RadiusY],d0
    move.w d0,[RadiusY]
    Draw:
    bsr.w SetArcSteps
    .if TOS_VERSION < $102
    move.w #$E10,[a7]
    move.w [ArcSteps],-[a7]
    move.w [ArcSpan],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[ArcSteps]
    tst.w [ArcSteps]
    beq Return
    .endif
    bsr DrawArc
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Draws an arc's line, or fills it: an arc on its own, a slice with its center as another corner, or a whole circle or
;; ellipse. One that is outside the rectangle to draw in is left out.
;; In: CenterX, CenterY, RadiusX, RadiusY, ArcStart, ArcSpan, ArcEnd, ArcSteps = the arc
.proc DrawArc
    .enum Frame
        LOCALS = -4
        PLACE = -4
        STEP = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    tst.w [Clips]
    beq MakePoints
    move.w [CenterX],d0
    add.w [RadiusX],d0
    cmp.w [ClipLeft],d0
    blt.w Return
    move.w [CenterX],d0
    sub.w [RadiusX],d0
    cmp.w [ClipRight],d0
    bgt.w Return
    move.w [CenterY],d0
    add.w [RadiusY],d0
    cmp.w [ClipTop],d0
    blt.w Return
    move.w [CenterY],d0
    sub.w [RadiusY],d0
    cmp.w [ClipBottom],d0
    bgt.w Return

    ; The points of the arc.
    MakePoints:
    move.w [ArcStart],d0
    move.w d0,[ArcAngle]
    move.w d0,[ArcFirst]
    clr.w d0
    move.w d0,[Frame::PLACE,a6]
    move.w d0,[Frame::STEP,a6]
    move.w [Frame::PLACE,a6],[a7]
    bsr.w MakeArcPoint
    move.w #1,[Frame::STEP,a6]
    bra TestStep
    NextStep:
    addq.w #2,[Frame::PLACE,a6]
    move.w [ArcSteps],[a7]
    move.w [Frame::STEP,a6],-[a7]
    move.w [ArcSpan],-[a7]
    jsr [Scale]
    addq.l #4,a7
    add.w [ArcFirst],d0
    move.w d0,[ArcAngle]
    move.w [Frame::PLACE,a6],[a7]
    bsr.w MakeArcPoint
    addq.w #1,[Frame::STEP,a6]
    TestStep:
    move.w [Frame::STEP,a6],d0
    cmp.w [ArcSteps],d0
    blt NextStep

    ; The last point is that of the arc's end, whatever the steps add up to.
    addq.w #2,[Frame::PLACE,a6]
    move.w [ArcSteps],[Frame::STEP,a6]
    move.w [ArcEnd],[ArcAngle]
    move.w [Frame::PLACE,a6],[a7]
    bsr.w MakeArcPoint
    movea.l [CallControl],a5
    movea.l [PointInput],a4
    move.w [ArcSteps],d0
    addq.w #1,d0
    move.w d0,[ControlArray::INPUT_POINTS,a5]

    ; A slice gets the center as its last corner.
    cmpi.w #3,[ControlArray::SUBFUNCTION,a5]
    beq AddCenter
    cmpi.w #7,[ControlArray::SUBFUNCTION,a5]
    bne TestArc
    AddCenter:
    addq.w #1,[ArcSteps]
    addq.w #2,[Frame::PLACE,a6]
    movea.l a4,a0
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [CenterX],[a0]
    movea.l a4,a0
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [CenterY],[2,a0]
    move.w [ArcSteps],d0
    addq.w #1,d0
    move.w d0,[ControlArray::INPUT_POINTS,a5]

    ; An arc on its own is a line, and all others are filled.
    TestArc:
    cmpi.w #2,[ControlArray::SUBFUNCTION,a5]
    beq DrawLine
    cmpi.w #6,[ControlArray::SUBFUNCTION,a5]
    bne Fill
    DrawLine:
    bsr.w DrawLines
    bra Return
    Fill:
    bsr.w FillPolygon
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; Writes a point of an arc among the points.
;; In: a7 = the stack, with the return address and the point's place as the number of its first word, a word; ArcAngle =
;;   its angle
.proc MakeArcPoint
    .enum Frame
        LOCALS = -2
        COORDINATE = -2
        PLACE = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [PointInput],a5
    move.w #WHOLE,[a7]
    move.w [RadiusX],-[a7]
    move.w [ArcAngle],-[a7]
    jsr [GetCosine]
    addq.l #2,a7
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    add.w [CenterX],d0
    move.w d0,[Frame::COORDINATE,a6]
    movea.l a5,a0
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [Frame::COORDINATE,a6],[a0]
    move.w #WHOLE,[a7]
    move.w [RadiusY],-[a7]
    move.w [ArcAngle],-[a7]
    jsr [GetSine]
    addq.l #2,a7
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,-[a7]
    move.w [CenterY],d0
    sub.w [a7]+,d0
    move.w d0,[Frame::COORDINATE,a6]
    movea.l a5,a0
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [Frame::COORDINATE,a6],[2,a0]
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Sets the workstation's pattern to fill with, by <Workstation::FILL_KIND> and <Workstation::FILL_INDEX>. The patterns
;; and hatchings are in two tables each, with the mask for a line's number before the first pattern.
.proc ChoosePattern
    ; D6: the mask. D7: the index.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [CurrentWorkstation],a4
    move.w [Workstation::FILL_INDEX,a4],d7
    clr.w d6
    move.w [Workstation::FILL_KIND,a4],d0
    bra.w GoToKind
    Hollow:
    movea.l #HollowPattern,a5
    bra.w Set
    Solid:
    movea.l #SolidPattern,a5
    bra.w Set
    Pattern:
    cmp.w #8,d7
    bge LaterPattern
    move.w [FirstPatternsMask],d6
    move.w d7,d0
    move.w d6,d1
    addq.w #1,d1
    muls d1,d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #FirstPatterns,a5
    bra EndPattern
    LaterPattern:
    move.w [LaterPatternsMask],d6
    move.w d7,d0
    subq.w #8,d0
    move.w d6,d1
    addq.w #1,d1
    muls d1,d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #LaterPatterns,a5
    EndPattern:
    bra Set
    Hatch:
    cmp.w #6,d7
    bge LaterHatch
    move.w [FirstHatchesMask],d6
    move.w d7,d0
    move.w d6,d1
    addq.w #1,d1
    muls d1,d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #FirstHatches,a5
    bra EndHatch
    LaterHatch:
    move.w [LaterHatchesMask],d6
    move.w d7,d0
    subq.w #6,d0
    move.w d6,d1
    addq.w #1,d1
    muls d1,d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #LaterHatches,a5
    EndHatch:
    bra Set
    Own:
    moveq #15,d6
    lea [Workstation::OWN_PATTERN,a4],a5
    bra Set
    .if TOS_VERSION < $104
    bra Set
    .endif
    GoToKind:
    cmp.w #4,d0
    bhi Set
    asl.w #2,d0
    movea.w d0,a0
    adda.l #PatternParts,a0
    movea.l [a0],a0
    jmp [a0]
    Set:
    move.l a5,[Workstation::PATTERN,a4]
    move.w d6,[Workstation::PATTERN_MASK,a4]
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Prepares <RoundHalves> for a wide line: how far a circle as wide as the line reaches to the side on each line from
;; its middle on.
.proc MakeRoundEnd
    .enum Frame
        LOCALS = -8
        SUMMED = -8
        LINE = -6
    .endenum
    ; D7: the first line to sum up. D6: the last one, and before that half of the width. D5: the sum, and before that
    ; what decides on the next step.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    movea.l [CurrentWorkstation],a0
    move.w [Workstation::LINE_WIDTH,a0],d5
    move.w d5,d0
    muls [PixelWidth],d0
    ext.l d0
    divs [PixelHeight],d0
    ext.l d0
    divs #2,d0
    addq.w #1,d0
    move.w d0,[RoundLines]

    ; First a circle for pixels that are square, whose radius is half of the width rounded up. One eighth gives another
    ; one with the line and the column exchanged.
    move.w d5,[RoundWidth]
    move.w d5,d6
    addq.w #1,d6
    ext.l d6
    divs #2,d6
    clr.w d7
    moveq #3,d5
    move.w d6,d0
    asl.w #1,d0
    sub.w d0,d5
    move.w d7,d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #RoundHalves,a5
    move.w d6,d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a4
    adda.l #RoundHalves,a4
    bra TestLine
    NextLine:
    move.w d7,[a4]
    move.w d6,[a5]
    tst.w d5
    bge StepIn
    move.w d7,d0
    asl.w #2,d0
    add.w d0,d5
    addq.w #6,d5
    bra CountLine
    StepIn:
    move.w d7,d0
    sub.w d6,d0
    asl.w #2,d0
    add.w d0,d5
    add.w #10,d5
    subq.l #2,a4
    subq.w #1,d6
    CountLine:
    addq.l #2,a5
    addq.w #1,d7
    TestLine:
    cmp.w d6,d7
    blt NextLine
    cmp.w d6,d7
    bne Fit
    movea.w d7,a0
    adda.l a0,a0
    adda.l #RoundHalves,a0
    move.w d7,[a0]

    ; Then the lines are fitted to the pixels' height: each takes the average of the lines that it covers.
    Fit:
    clr.w d7
    movea.l #RoundHalves,a4
    clr.w [Frame::LINE,a6]
    bra TestFitted
    NextFitted:
    move.w [Frame::LINE,a6],d6
    asl.w #1,d6
    addq.w #1,d6
    muls [PixelHeight],d6
    ext.l d6
    divs [PixelWidth],d6
    ext.l d6
    divs #2,d6
    clr.w d5
    move.w d7,d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #RoundHalves,a5
    move.w d7,[Frame::SUMMED,a6]
    bra TestAdded
    AddLine:
    add.w [a5]+,d5
    addq.w #1,[Frame::SUMMED,a6]
    TestAdded:
    cmp.w [Frame::SUMMED,a6],d6
    bge AddLine
    move.w d5,d0
    ext.l d0
    move.w d6,d1
    sub.w d7,d1
    addq.w #1,d1
    divs d1,d0
    move.w d0,[a4]+
    move.w d6,d7
    addq.w #1,d7
    addq.w #1,[Frame::LINE,a6]
    TestFitted:
    move.w [Frame::LINE,a6],d0
    cmp.w [RoundLines],d0
    blt NextFitted
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a4-a5
    unlk a6
    rts
.endproc

;; Draws lines of more than one pixel from each point to the next: each is a filled rectangle, with a circle at the
;; points between two lines, and at the first and last point when the end isn't <LineEnd::SQUARE>.
;; In: CallControl, PointInput = the number of points and the points
.proc DrawWideLines
    .enum Frame
        LOCALS = -$30
        NEXT_POINT = -$30
        KEPT_POINTS = -$2C
        SIDE_Y = -$26
        SIDE_X = -$24
        Y2 = -$22
        X2 = -$20
        Y1 = -$1E
        X1 = -$1C
        POINTS = -$1A
        CORNERS = -$18
        NEW_X = -4
        INDEX = -2
    .endenum
    ; D4: the side y. D5: the side x.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_POINTS,a0],d0
    move.w d0,[Frame::POINTS,a6]
    cmp.w #2,d0
    blt.w Return
    movea.l [CurrentWorkstation],a4
    move.w [Workstation::LINE_WIDTH,a4],d0
    cmp.w [RoundWidth],d0
    beq TestArrows
    bsr.w MakeRoundEnd

    ; Arrows make the line shorter.
    TestArrows:
    move.w [Workstation::LINE_START,a4],d0
    or.w [Workstation::LINE_END,a4],d0
    and.w #1,d0
    beq Start
    bsr.w DrawArrows
    Start:
    bsr.w KeepFillSettings
    movea.l [PointInput],a5
    move.l a5,[Frame::KEPT_POINTS,a6]
    move.w [a5]+,[Frame::X1,a6]
    move.w [a5]+,[Frame::Y1,a6]
    move.l a5,[Frame::NEXT_POINT,a6]
    tst.w [KeptLineStart]
    beq First
    move.w [Frame::Y1,a6],[a7]
    move.w [Frame::X1,a6],-[a7]
    bsr.w DrawRoundEnd
    addq.l #2,a7
    First:
    move.w #1,[Frame::INDEX,a6]
    bra.w TestEnd
    NextLine:
    movea.l [Frame::NEXT_POINT,a6],a5
    move.w [a5]+,[Frame::X2,a6]
    move.w [a5]+,[Frame::Y2,a6]
    move.l a5,[Frame::NEXT_POINT,a6]
    move.w [Frame::X2,a6],d0
    sub.w [Frame::X1,a6],d0
    move.w d0,[Frame::SIDE_X,a6]
    move.w [Frame::Y2,a6],d0
    sub.w [Frame::Y1,a6],d0
    move.w d0,[Frame::SIDE_Y,a6]

    ; A line without a length is left out.
    tst.w [Frame::SIDE_X,a6]
    bne TestUpright
    tst.w [Frame::SIDE_Y,a6]
    beq.w CountLine
    TestUpright:
    tst.w [Frame::SIDE_X,a6]
    bne TestLevel
    move.w [RoundHalves],[Frame::SIDE_X,a6]
    clr.w [Frame::SIDE_Y,a6]
    bra MakeCorners
    TestLevel:
    tst.w [Frame::SIDE_Y,a6]
    bne GetSide
    clr.w [Frame::SIDE_X,a6]
    move.w [RoundLines],d0
    subq.w #1,d0
    move.w d0,[Frame::SIDE_Y,a6]
    bra MakeCorners

    ; A line across this one: the two distances exchanged, one of them with the other sign, and as many pixels as that
    ; is on the screen.
    GetSide:
    move.w [PixelWidth],[a7]
    move.w [PixelHeight],-[a7]
    move.w [Frame::SIDE_Y,a6],d0
    neg.w d0
    move.w d0,-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::NEW_X,a6]
    move.w [PixelHeight],[a7]
    move.w [PixelWidth],-[a7]
    move.w [Frame::SIDE_X,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::SIDE_Y,a6]
    move.w [Frame::NEW_X,a6],[Frame::SIDE_X,a6]
    .if TOS_VERSION < $104
    move.l a6,[a7]
    addi.l #Frame::SIDE_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SIDE_X,[a7]
    .else
    pea [Frame::SIDE_Y,a6]
    pea [Frame::SIDE_X,a6]
    .endif
    bsr.w FitToRoundEnd
    .if TOS_VERSION < $104
    addq.l #4,a7
    .else
    addq.l #8,a7
    .endif

    ; The four corners are on both sides of the two ends.
    MakeCorners:
    movea.l [CallControl],a0
    move.w #4,[ControlArray::INPUT_POINTS,a0]
    lea [Frame::CORNERS,a6],a5
    move.l a5,d0
    move.l d0,[PointInput]
    move.w [Frame::X1,a6],d7
    move.w [Frame::Y1,a6],d6
    move.w [Frame::SIDE_X,a6],d5
    move.w [Frame::SIDE_Y,a6],d4
    move.w d7,d0
    add.w d5,d0
    move.w d0,[a5]+
    move.w d6,d0
    add.w d4,d0
    move.w d0,[a5]+
    move.w d7,d0
    sub.w d5,d0
    move.w d0,[a5]+
    move.w d6,d0
    sub.w d4,d0
    move.w d0,[a5]+
    move.w [Frame::X2,a6],d7
    move.w [Frame::Y2,a6],d6
    move.w d7,d0
    sub.w d5,d0
    move.w d0,[a5]+
    move.w d6,d0
    sub.w d4,d0
    move.w d0,[a5]+
    move.w d7,d0
    add.w d5,d0
    move.w d0,[a5]+
    move.w d6,d0
    add.w d4,d0
    move.w d0,[a5]
    bsr.w FillPolygon

    ; The circle at the line's end.
    move.l [Frame::KEPT_POINTS,a6],[PointInput]
    move.w [Frame::POINTS,a6],d0
    subq.w #1,d0
    cmp.w [Frame::INDEX,a6],d0
    bgt DrawEnd
    tst.w [KeptLineEnd]
    beq GoOn
    DrawEnd:
    move.w [Frame::Y2,a6],[a7]
    move.w [Frame::X2,a6],-[a7]
    bsr.w DrawRoundEnd
    addq.l #2,a7
    GoOn:
    move.w [Frame::X2,a6],[Frame::X1,a6]
    move.w [Frame::Y2,a6],[Frame::Y1,a6]
    CountLine:
    addq.w #1,[Frame::INDEX,a6]
    TestEnd:
    move.w [Frame::INDEX,a6],d0
    cmp.w [Frame::POINTS,a6],d0
    blt.w NextLine
    bsr.w RestoreFillSettings
    Return:
    tst.l [a7]+
    movem.l [a7]+,d4-d7/a4-a5
    unlk a6
    rts
.endproc

;; Finds the point of a wide line's round end that is in a direction from its middle. The two words of the direction
;; become the point's distance from the middle.
;; In: a7 = the stack, with the return address, and the addresses of the direction's two parts, across and down, longs
.proc FitToRoundEnd
    .enum Frame
        LOCALS = -$10
        BEST_Y = -$10
        BEST_X = -$E
        LEAST = -$C
        DIFFERENCE = -$A
        QUARTER = -8
        LENGTH_Y = -6
        LENGTH_X = -4
        ACROSS = 8
        DOWN = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::ACROSS,a6],a5
    movea.l [Frame::DOWN,a6],a4

    ; The quarter of the circle: 1 for right and down, 2 for left and down, 3 for left and up, and 4 for right and up.
    ; The search is in the first one.
    movea.l #RoundHalves,a3
    tst.w [a5]
    blt IsLeft
    tst.w [a4]
    blt InFourth
    moveq #1,d0
    bra SetRightQuarter
    InFourth:
    moveq #4,d0
    SetRightQuarter:
    move.w d0,[Frame::QUARTER,a6]
    bra Search
    IsLeft:
    tst.w [a4]
    blt InThird
    moveq #2,d0
    bra SetLeftQuarter
    InThird:
    moveq #3,d0
    SetLeftQuarter:
    move.w d0,[Frame::QUARTER,a6]
    Search:
    .if TOS_VERSION < $104
    move.l a6,[a7]
    subq.l #6,[a7] ; <Frame::LENGTH_Y>
    move.l a6,-[a7]
    subq.l #4,[a7] ; <Frame::LENGTH_X>
    .else
    pea [Frame::LENGTH_Y,a6]
    pea [Frame::LENGTH_X,a6]
    .endif
    move.w [a4],-[a7]
    move.w [a5],-[a7]
    move.w [Frame::QUARTER,a6],-[a7]
    bsr.w TurnToQuarter
    .if TOS_VERSION < $104
    DropFewArguments 10
    .else
    DropFewArguments $E
    .endif
    move.w #$7FFF,[Frame::LEAST,a6]
    move.w [a3],d7
    clr.w d6

    ; The smaller this is, the nearer the point's direction is to the one asked for.
    NextPoint:
    move.w d7,d0
    muls [Frame::LENGTH_Y,a6],d0
    move.w d6,d1
    muls [Frame::LENGTH_X,a6],d1
    sub.w d1,d0
    blt Negate
    move.w d7,d0
    muls [Frame::LENGTH_Y,a6],d0
    move.w d6,d1
    muls [Frame::LENGTH_X,a6],d1
    sub.w d1,d0
    bra Compare
    Negate:
    move.w d7,d0
    muls [Frame::LENGTH_Y,a6],d0
    move.w d6,d1
    muls [Frame::LENGTH_X,a6],d1
    sub.w d1,d0
    neg.w d0
    Compare:
    move.w d0,[Frame::DIFFERENCE,a6]
    cmp.w [Frame::LEAST,a6],d0
    blt TakeIt

    ; Of two points that are as good, the one nearer to the middle of the quarter is taken.
    move.w [Frame::DIFFERENCE,a6],d0
    cmp.w [Frame::LEAST,a6],d0
    bne Stop
    move.w d7,d0
    sub.w d6,d0
    blt NegateNew
    move.w d7,d0
    sub.w d6,d0
    bra GetOld
    NegateNew:
    move.w d7,d0
    sub.w d6,d0
    neg.w d0
    GetOld:
    move.w [Frame::BEST_X,a6],d1
    sub.w [Frame::BEST_Y,a6],d1
    blt NegateOld
    move.w [Frame::BEST_X,a6],d1
    sub.w [Frame::BEST_Y,a6],d1
    bra CompareMiddles
    NegateOld:
    move.w [Frame::BEST_X,a6],d1
    sub.w [Frame::BEST_Y,a6],d1
    neg.w d1
    CompareMiddles:
    cmp.w d1,d0
    bge Stop
    TakeIt:
    move.w [Frame::DIFFERENCE,a6],[Frame::LEAST,a6]
    move.w d7,[Frame::BEST_X,a6]
    move.w d6,[Frame::BEST_Y,a6]
    bra GoOn
    Stop:
    bra SetSigns

    ; The next point on the circle, up to the end of the last line.
    GoOn:
    move.w [RoundLines],d0
    subq.w #1,d0
    cmp.w d0,d6
    bne TestNextLine
    cmp.w #1,d7
    beq SetSigns
    subq.w #1,d7
    bra ToNext
    TestNextLine:
    movea.w d6,a0
    addq.w #1,a0
    adda.l a0,a0
    move.w [0,a3,a0.l],d0
    move.w d7,d1
    subq.w #1,d1
    cmp.w d1,d0
    blt StepIn
    addq.w #1,d6
    movea.l a3,a0
    movea.w d6,a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [a0],d7
    bra ToNext
    StepIn:
    subq.w #1,d7
    ToNext:
    bra.w NextPoint
    SetSigns:
    move.l a4,[a7]
    move.l a5,-[a7]
    move.w [Frame::BEST_Y,a6],-[a7]
    move.w [Frame::BEST_X,a6],-[a7]
    move.w [Frame::QUARTER,a6],-[a7]
    bsr TurnToQuarter
    DropFewArguments $A
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; Gives a distance the signs that it has in a quarter of the circle. As it changes each sign or leaves it, it also
;; takes them away.
;; In: a7 = the stack, with the return address, the quarter from 1 to 4, the parts across and down, words, and the
;;   addresses for the two answers, longs
.proc TurnToQuarter
    .enum Frame
        QUARTER = 8
        X = $A
        Y = $C
        X_ANSWER = $E
        Y_ANSWER = $12
    .endenum
    link a6,#-4
    move.w [Frame::QUARTER,a6],d0
    bra TestX
    KeepX:
    movea.l [Frame::X_ANSWER,a6],a0
    move.w [Frame::X,a6],[a0]
    bra GetY
    NegateX:
    move.w [Frame::X,a6],d0
    neg.w d0
    movea.l [Frame::X_ANSWER,a6],a1
    move.w d0,[a1]
    bra GetY
    bra GetY
    TestX:
    cmp.w #1,d0
    beq KeepX
    cmp.w #2,d0
    beq NegateX
    cmp.w #3,d0
    beq NegateX
    cmp.w #4,d0
    beq KeepX
    GetY:
    move.w [Frame::QUARTER,a6],d0
    bra TestY
    KeepY:
    movea.l [Frame::Y_ANSWER,a6],a0
    move.w [Frame::Y,a6],[a0]
    bra Return
    NegateY:
    move.w [Frame::Y,a6],d0
    neg.w d0
    movea.l [Frame::Y_ANSWER,a6],a1
    move.w d0,[a1]
    bra Return
    .if TOS_VERSION < $106
    bra Return
    .endif
    TestY:
    cmp.w #1,d0
    beq KeepY
    cmp.w #2,d0
    beq KeepY
    cmp.w #3,d0
    beq NegateY
    cmp.w #4,d0
    beq NegateY
    Return:
    unlk a6
    rts
.endproc

;; Draws a circle as wide as a wide line, with horizontal lines from the middle on up and down.
;; In: a7 = the stack, with the return address, the column and the line of the middle, words
.proc DrawRoundEnd
    .enum Frame
        LOCALS = -2
        LINE = -2
        X = 8
        Y = $A
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    tst.w [RoundLines]
    ble.w Return
    movea.l #RoundHalves,a5
    move.w [Frame::X,a6],d0
    sub.w [a5],d0
    move.w d0,[X1]
    move.w [a5],d0
    add.w [Frame::X,a6],d0
    move.w d0,[X2]
    move.w [Frame::Y,a6],d0
    move.w d0,[Y2]
    move.w d0,[Y1]
    bsr.w ClipLine
    tst.w d0
    beq Start
    jsr [DrawLine]
    Start:
    move.w #1,[Frame::LINE,a6]
    bra.w TestEnd
    NextLine:
    move.w [Frame::LINE,a6],d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #RoundHalves,a5
    move.w [Frame::X,a6],d0
    sub.w [a5],d0
    move.w d0,[X1]
    move.w [a5],d0
    add.w [Frame::X,a6],d0
    move.w d0,[X2]
    move.w [Frame::Y,a6],d0
    sub.w [Frame::LINE,a6],d0
    move.w d0,[Y2]
    move.w d0,[Y1]
    bsr.w ClipLine
    tst.w d0
    beq DrawLower
    jsr [DrawLine]
    move.w [Frame::LINE,a6],d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #RoundHalves,a5
    DrawLower:
    move.w [Frame::X,a6],d0
    sub.w [a5],d0
    move.w d0,[X1]
    move.w [a5],d0
    add.w [Frame::X,a6],d0
    move.w d0,[X2]
    move.w [Frame::Y,a6],d0
    add.w [Frame::LINE,a6],d0
    move.w d0,[Y2]
    move.w d0,[Y1]
    bsr.w ClipLine
    tst.w d0
    beq CountLine
    jsr [DrawLine]
    CountLine:
    addq.w #1,[Frame::LINE,a6]
    TestEnd:
    move.w [Frame::LINE,a6],d0
    cmp.w [RoundLines],d0
    blt.w NextLine
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Has shapes filled for a wide line or an arrow: solid, with the lines' color, and with an outline, whose lines have no
;; special ends. <RestoreFillSettings> undoes it, but for <PatternPlace>, <PatternMask>, <PatternPlanes> and <LineMask>,
;; which the next call sets anyway.
.proc KeepFillSettings
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [CurrentWorkstation],a5
    move.w [LineStyles],[LineMask]
    move.w [Workstation::FILL_COLOR,a5],[KeptFillColor]
    move.w [Workstation::LINE_COLOR,a5],[Workstation::FILL_COLOR,a5]
    move.w [Workstation::OUTLINES_FILLS,a5],[KeptOutlines]
    move.w #1,[Workstation::OUTLINES_FILLS,a5]
    move.l #SolidPattern,[PatternPlace]
    clr.w [PatternMask]
    clr.w [PatternPlanes]
    move.w [Workstation::LINE_START,a5],[KeptLineStart]
    move.w [Workstation::LINE_END,a5],[KeptLineEnd]
    clr.w [Workstation::LINE_START,a5]
    clr.w [Workstation::LINE_END,a5]
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Undoes <KeepFillSettings>.
.proc RestoreFillSettings
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [CurrentWorkstation],a5
    move.w [KeptFillColor],[Workstation::FILL_COLOR,a5]
    move.w [KeptOutlines],[Workstation::OUTLINES_FILLS,a5]
    move.w [KeptLineStart],[Workstation::LINE_START,a5]
    move.w [KeptLineEnd],[Workstation::LINE_END,a5]
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Draws the arrows at the first and the last point of a line, and moves these points to where the arrows start.
;; In: CallControl, PointInput = the number of points and the points
.proc DrawArrows
    .enum Frame
        LOCALS = -8
        NEW_Y = -8
        NEW_X = -6
        OLD_Y = -4
        OLD_X = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    bsr.w KeepFillSettings
    movea.l [PointInput],a5
    move.w [a5],d0
    move.w d0,[Frame::OLD_X,a6]
    move.w d0,[Frame::NEW_X,a6]
    move.w [2,a5],d0
    move.w d0,[Frame::OLD_Y,a6]
    move.w d0,[Frame::NEW_Y,a6]
    btst #0,[KeptLineStart + 1]
    beq TestEnd
    move.w #2,[a7]
    move.l a5,-[a7]
    bsr DrawArrow
    addq.l #4,a7
    movea.l [PointInput],a5
    move.w [a5],[Frame::NEW_X,a6]
    move.w [2,a5],[Frame::NEW_Y,a6]
    TestEnd:
    btst #0,[KeptLineEnd + 1]
    beq Restore

    ; The second arrow is drawn while the first point is where it was.
    move.w [Frame::OLD_X,a6],[a5]
    move.w [Frame::OLD_Y,a6],[2,a5]
    move.w #$FFFE,[a7]
    move.l a5,d0
    movea.l [CallControl],a1
    move.w [ControlArray::INPUT_POINTS,a1],d1
    asl.w #2,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    subq.l #4,[a7]
    bsr DrawArrow
    addq.l #4,a7
    movea.l [PointInput],a5
    move.w [Frame::NEW_X,a6],[a5]
    move.w [Frame::NEW_Y,a6],[2,a5]
    Restore:
    bsr.w RestoreFillSettings
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Draws an arrow whose point is an end of a line. It is 8 pixels long for a thin line, and else three times as long as
;; the line is wide, less 1, and as wide as it is long. When no point of the line is that far away, it isn't drawn.
;; In: a7 = the stack, with the return address, the address of the end's point, a long, and the words from there to the
;;   next point, 2 or -2, a word
.proc DrawArrow
    .enum Frame
        LOCALS = -$2C
        KEPT_POINTS = -$2C
        BACK_Y = -$28
        BACK_X = -$26
        SIDE_Y = -$24
        SIDE_X = -$22
        DOWN = -$20
        ACROSS = -$1E
        CORNERS = -$1C
        KEPT_COUNT = -$C
        FAR_POINT = -$A
        DISTANCE = -6
        HALF_WIDTH = -4
        LENGTH = -2
        END = 8
        STEP = $C
    .endenum
    ; D6: the index. D7: the points.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [CurrentWorkstation],a0
    move.w [Workstation::LINE_WIDTH,a0],d7
    cmp.w #1,d7
    bne GetLength
    moveq #8,d0
    bra SetLength
    GetLength:
    move.w d7,d0
    muls #3,d0
    subq.w #1,d0
    SetLength:
    move.w d0,[Frame::LENGTH,a6]
    ext.l d0
    divs #2,d0
    move.w d0,[Frame::HALF_WIDTH,a6]

    ; The first point that is far enough says the direction.
    movea.l [Frame::END,a6],a4
    movea.l a4,a5
    move.l a5,[Frame::FAR_POINT,a6]
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_POINTS,a0],d7
    moveq #1,d6
    bra TestEnd
    NextPoint:
    move.w [Frame::STEP,a6],d0
    asl.w #1,d0
    ext.l d0
    adda.l d0,a5
    move.w [a4],d0
    sub.w [a5],d0
    move.w d0,[Frame::ACROSS,a6]
    move.w [PixelWidth],[a7]
    move.w [PixelHeight],-[a7]
    move.w [2,a4],-[a7]
    move.w [2,a5],d0
    sub.w d0,[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::DOWN,a6]
    tst.w [Frame::DOWN,a6]
    blt NegateDown
    move.w [Frame::DOWN,a6],[a7]
    bra TestAcross
    NegateDown:
    move.w [Frame::DOWN,a6],d0
    neg.w d0
    move.w d0,[a7]
    TestAcross:
    tst.w [Frame::ACROSS,a6]
    blt NegateAcross
    move.w [Frame::ACROSS,a6],-[a7]
    bra GetLengthOfPart
    NegateAcross:
    move.w [Frame::ACROSS,a6],d0
    neg.w d0
    move.w d0,-[a7]
    GetLengthOfPart:
    jsr [GetDistance]
    addq.l #2,a7
    move.w d0,[Frame::DISTANCE,a6]
    cmp.w [Frame::LENGTH,a6],d0
    bge HasPoint
    addq.w #1,d6
    TestEnd:
    cmp.w d7,d6
    blt NextPoint
    HasPoint:
    move.l a5,[Frame::FAR_POINT,a6]
    move.w [Frame::DISTANCE,a6],d0
    cmp.w [Frame::LENGTH,a6],d0
    blt.w Return

    ; The way from the arrow's point back to its base, and that from the base's middle to its corners. The directions
    ; are calculated in thousandths.
    move.w #1000,[a7]
    move.w [Frame::DISTANCE,a6],-[a7]
    move.w #1000,-[a7]
    move.w [Frame::ACROSS,a6],-[a7]
    jsr [Scale]
    addq.l #6,a7
    move.w d0,-[a7]
    move.w [Frame::LENGTH,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::BACK_X,a6]
    move.w #1000,[a7]
    move.w [Frame::DISTANCE,a6],-[a7]
    move.w #1000,-[a7]
    move.w [Frame::DOWN,a6],-[a7]
    jsr [Scale]
    addq.l #6,a7
    move.w d0,-[a7]
    move.w [Frame::LENGTH,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::BACK_Y,a6]
    move.w #1000,[a7]
    move.w [Frame::DISTANCE,a6],-[a7]
    move.w #$FC18,-[a7]
    move.w [Frame::DOWN,a6],-[a7]
    jsr [Scale]
    addq.l #6,a7
    move.w d0,-[a7]
    move.w [Frame::HALF_WIDTH,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::SIDE_X,a6]
    move.w #1000,[a7]
    move.w [Frame::DISTANCE,a6],-[a7]
    move.w #1000,-[a7]
    move.w [Frame::ACROSS,a6],-[a7]
    jsr [Scale]
    addq.l #6,a7
    move.w d0,-[a7]
    move.w [Frame::HALF_WIDTH,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::SIDE_Y,a6]
    move.w [PixelHeight],[a7]
    move.w [PixelWidth],-[a7]
    move.w [Frame::BACK_Y,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::BACK_Y,a6]
    move.w [PixelHeight],[a7]
    move.w [PixelWidth],-[a7]
    move.w [Frame::SIDE_Y,a6],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[Frame::SIDE_Y,a6]

    ; The arrow is a filled polygon with three corners.
    movea.l [CallControl],a5
    move.w [ControlArray::INPUT_POINTS,a5],[Frame::KEPT_COUNT,a6]
    move.w #3,[ControlArray::INPUT_POINTS,a5]
    lea [Frame::CORNERS,a6],a5
    movea.l [Frame::END,a6],a4
    move.w [a4],d0
    add.w [Frame::SIDE_X,a6],d0
    sub.w [Frame::BACK_X,a6],d0
    move.w d0,[a5]
    move.w [2,a4],d0
    add.w [Frame::SIDE_Y,a6],d0
    sub.w [Frame::BACK_Y,a6],d0
    move.w d0,[2,a5]
    move.w [a4],d0
    sub.w [Frame::SIDE_X,a6],d0
    sub.w [Frame::BACK_X,a6],d0
    move.w d0,[4,a5]
    move.w [2,a4],d0
    sub.w [Frame::SIDE_Y,a6],d0
    sub.w [Frame::BACK_Y,a6],d0
    move.w d0,[6,a5]
    move.w [a4],[8,a5]
    move.w [2,a4],[$A,a5]
    move.l [PointInput],[Frame::KEPT_POINTS,a6]
    move.l a5,[PointInput]
    bsr.w FillPolygon
    move.l [Frame::KEPT_POINTS,a6],[PointInput]
    movea.l [CallControl],a0
    move.w [Frame::KEPT_COUNT,a6],[ControlArray::INPUT_POINTS,a0]

    ; The line's end moves to the middle of the arrow's base, and the points up to the one that was found with it.
    movea.l [Frame::END,a6],a5
    movea.l [Frame::FAR_POINT,a6],a4
    move.w [Frame::BACK_X,a6],d0
    sub.w d0,[a5]
    move.w [Frame::BACK_Y,a6],d0
    sub.w d0,[2,a5]
    move.w [Frame::STEP,a6],d7
    bra TestNear
    NextNear:
    move.w [a5],[a4]
    move.w [2,a5],[2,a4]
    TestNear:
    move.w d7,d0
    asl.w #1,d0
    ext.l d0
    suba.l d0,a4
    cmpa.l a4,a5
    bne NextNear
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc
