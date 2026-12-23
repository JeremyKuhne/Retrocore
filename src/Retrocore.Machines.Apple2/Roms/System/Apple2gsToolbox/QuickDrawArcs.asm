; retrocore: style=strict
;; The drawing of ovals, rounded rectangles and arcs, line by line ($84BD-$8B9F).

;; Prepares an oval, or a rectangle with round corners, for <StepOval>, through <StartOvalVector>.
;; In: X = the offset of the oval in the work area, with its rectangle and the size of its corners
.proc StartOval
    lda OVAL_HEIGHT,x
    bpl HaveHeight
    lda #0
    sta OVAL_HEIGHT,x

    ;; No height is negative.
    HaveHeight:
    lda OVAL_WIDTH,x
    bpl HaveWidth
    lda #0
    sta OVAL_WIDTH,x

    ;; No width either.
    HaveWidth:
    sec
    lda OVAL_RIGHT,x
    sbc OVAL_LEFT,x
    cmp OVAL_WIDTH,x
    bpl WidthFits
    sta OVAL_WIDTH,x

    ;; The corners are not wider than the rectangle.
    WidthFits:
    sec
    lda OVAL_BOTTOM,x
    sbc OVAL_TOP,x
    cmp OVAL_HEIGHT,x
    bpl HeightFits
    sta OVAL_HEIGHT,x

    ;; Nor higher. Both ends of the first line are in the middle of the corners.
    HeightFits:
    lda #0
    sta OVAL_LINE_RIGHT,x
    sta OVAL_LINE_LEFT,x
    sta OVAL_SQUARE,x
    sta OVAL_SQUARE + 2,x
    sta OVAL_SQUARE + 4,x
    sta OVAL_SQUARE + 6,x
    sta OVAL_TARGET + 2,x
    lda OVAL_RIGHT,x
    sta OVAL_LINE_RIGHT + 2,x
    lda OVAL_LEFT,x
    sta OVAL_LINE_LEFT + 2,x
    stz Work
    lda OVAL_WIDTH,x
    sta Work + 2
    lsr Work + 2
    ror Work
    clc
    lda OVAL_LINE_LEFT,x
    adc Work
    sta OVAL_LINE_LEFT,x
    lda OVAL_LINE_LEFT + 2,x
    adc Work + 2
    sta OVAL_LINE_LEFT + 2,x
    sec
    lda OVAL_LINE_RIGHT,x
    sbc Work
    sta OVAL_LINE_RIGHT,x
    lda OVAL_LINE_RIGHT + 2,x
    sbc Work + 2
    sta OVAL_LINE_RIGHT + 2,x
    clc
    lda #$8000
    adc OVAL_LINE_RIGHT,x
    sta OVAL_LINE_RIGHT,x
    bcc HaveEnds
    inc OVAL_LINE_RIGHT + 2,x

    ;; The first line, and the square of the width: 0.
    HaveEnds:
    lda OVAL_HEIGHT,x
    eor #$FFFF
    inc a
    inc a
    sta OVAL_LINE,x
    lda OVAL_HEIGHT,x
    asl a
    dec a

    ; The first line has the target 2h - 1.
    sta OVAL_TARGET,x
    phx

    ; The square of the height by the width is what a step of a pixel adds.
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    lda OVAL_HEIGHT,x
    pha
    lda OVAL_WIDTH,x
    pha
    ldx #TOOL_FIX_RATIO
    jsl ToolDispatcher
    lda 3,s
    pha
    lda 3,s
    pha
    ldx #TOOL_LONG_MUL
    jsl ToolDispatcher
    lda 9,s
    tax
    pla
    sta OVAL_STEP,x
    asl a
    sta OVAL_STEP_CHANGE,x
    pla
    sta OVAL_STEP + 2,x
    rol a
    sta OVAL_STEP_CHANGE + 2,x
    pla
    sta OVAL_STEP + 4,x
    rol a
    sta OVAL_STEP_CHANGE + 4,x
    pla
    sta OVAL_STEP + 6,x
    rol a
    sta OVAL_STEP_CHANGE + 6,x
    plx
    rtl
.endproc

;; Goes to the next line of an oval: moves both ends until the square of the width fits, through <StepOvalVector>.
;; In: X = the offset of the oval in the work area, LineNumber = the line
.proc StepOval
    lda LineNumber
    cmp OVAL_TOP,x
    bmi Done
    cmp OVAL_BOTTOM,x
    bmi CheckWider

    ;; The line is not in the oval.
    Done:
    rtl

    ;; Both ends go out by a half of a pixel.
    Widen:
    lda OVAL_LINE_RIGHT,x
    clc
    adc #$8000
    sta OVAL_LINE_RIGHT,x
    bcc HaveRight
    inc OVAL_LINE_RIGHT + 2,x

    ;; The left end.
    HaveRight:
    lda OVAL_LINE_LEFT,x
    sec
    sbc #$8000
    sta OVAL_LINE_LEFT,x
    bcs HaveLeft
    dec OVAL_LINE_LEFT + 2,x

    ;; The square and its step.
    HaveLeft:
    clc
    lda OVAL_SQUARE,x
    adc OVAL_STEP,x
    sta OVAL_SQUARE,x
    lda OVAL_SQUARE + 2,x
    adc OVAL_STEP + 2,x
    sta OVAL_SQUARE + 2,x
    lda OVAL_SQUARE + 4,x
    adc OVAL_STEP + 4,x
    sta OVAL_SQUARE + 4,x
    lda OVAL_SQUARE + 6,x
    adc OVAL_STEP + 6,x
    sta OVAL_SQUARE + 6,x
    clc
    lda OVAL_STEP,x
    adc OVAL_STEP_CHANGE,x
    sta OVAL_STEP,x
    lda OVAL_STEP + 2,x
    adc OVAL_STEP_CHANGE + 2,x
    sta OVAL_STEP + 2,x
    lda OVAL_STEP + 4,x
    adc OVAL_STEP_CHANGE + 4,x
    sta OVAL_STEP + 4,x
    lda OVAL_STEP + 6,x
    adc OVAL_STEP_CHANGE + 6,x
    sta OVAL_STEP + 6,x

    ;; Is the square smaller than the target?
    CheckWider:
    lda OVAL_SQUARE + 6,x
    cmp OVAL_TARGET + 2,x
    bcc Widen
    bne GoNarrower
    lda OVAL_SQUARE + 4,x
    cmp OVAL_TARGET,x
    bcc Widen

    ;; It is not.
    GoNarrower:
    bra CheckNarrower

    ;; Both ends go in by a half of a pixel.
    Narrow:
    sec
    lda OVAL_LINE_RIGHT,x
    sbc #$8000
    sta OVAL_LINE_RIGHT,x
    bcs HaveRightIn
    dec OVAL_LINE_RIGHT + 2,x

    ;; The left end.
    HaveRightIn:
    clc
    lda OVAL_LINE_LEFT,x
    adc #$8000
    sta OVAL_LINE_LEFT,x
    bcc HaveLeftIn
    inc OVAL_LINE_LEFT + 2,x

    ;; The square and its step.
    HaveLeftIn:
    sec
    lda OVAL_STEP,x
    sbc OVAL_STEP_CHANGE,x
    sta OVAL_STEP,x
    lda OVAL_STEP + 2,x
    sbc OVAL_STEP_CHANGE + 2,x
    sta OVAL_STEP + 2,x
    lda OVAL_STEP + 4,x
    sbc OVAL_STEP_CHANGE + 4,x
    sta OVAL_STEP + 4,x
    lda OVAL_STEP + 6,x
    sbc OVAL_STEP_CHANGE + 6,x
    sta OVAL_STEP + 6,x
    sec
    lda OVAL_SQUARE,x
    sbc OVAL_STEP,x
    sta OVAL_SQUARE,x
    lda OVAL_SQUARE + 2,x
    sbc OVAL_STEP + 2,x
    sta OVAL_SQUARE + 2,x
    lda OVAL_SQUARE + 4,x
    sbc OVAL_STEP + 4,x
    sta OVAL_SQUARE + 4,x
    lda OVAL_SQUARE + 6,x
    sbc OVAL_STEP + 6,x
    sta OVAL_SQUARE + 6,x

    ;; Is the square larger than the target?
    CheckNarrower:
    lda OVAL_TARGET + 2,x
    cmp OVAL_SQUARE + 6,x
    bcc Narrow
    bne NextTarget
    lda OVAL_TARGET,x
    cmp OVAL_SQUARE + 4,x
    bcc Narrow

    ;; The target of the next line.
    NextTarget:
    lda OVAL_LINE,x
    inc a
    sta Work
    inc a
    sta OVAL_LINE,x
    stz Work + 2
    lda Work
    bpl HaveChange
    lda #$FFFF
    sta Work + 2

    ;; Four times the line's number.
    HaveChange:
    asl Work
    rol Work + 2
    asl Work
    rol Work + 2
    sec
    lda OVAL_TARGET,x
    sbc Work
    sta OVAL_TARGET,x
    lda OVAL_TARGET + 2,x
    sbc Work + 2
    sta OVAL_TARGET + 2,x
    rtl
.endproc

;; Draws the frame of an arc's shape, unless the pen has no size.
.proc FrameArcShape
    jsr ReadPenSize
    jmp DrawShape
.endproc

;; Gets the size of the pen, or returns to the caller's caller when it is empty.
;; Out: ReadPenSize::PenAcross = the width, ReadPenSize::PenDown = the height
.proc ReadPenSize
    ;; The height of the pen.
    PenDown = $2E

    ;; The width of the pen.
    PenAcross = $30

    ldy #PORT_PEN_SIZE
    lda [Port],y
    beq Empty
    sta PenDown
    iny
    iny
    lda [Port],y
    beq Empty
    sta PenAcross
    rts

    ;; There is nothing to draw, and no error.
    Empty:
    pla
    clc
    lda #0
    rtl
.endproc

;; Draws an oval, a rounded rectangle or an arc line by line, through <FillArcShapeVector>.
.proc FillArcShape
    lda ArcAngle
    bne NotEmpty
    rtl

    ;; The arc has an angle.
    NotEmpty:
    phb
    jsl StartTwoScansVector
    jsl ChooseSlabVector
    lda ArcAngle
    bpl HaveDirection
    clc
    adc StartAngle
    sta StartAngle
.if ROM_VERSION = 3
    lda ArcAngle
.endif
    eor #$FFFF
    inc a
    sta ArcAngle

    ;; Is it all of the oval? A bug of Apple's in ROM 01: a negative angle becomes its size less the start, and
    ;; not its size alone.
    HaveDirection:
    stz HasAngles
    cmp #360
    bmi IsPart
    brl WholeOval

    ;; Finds the angle of the end, and the center.
    IsPart:
    lda StartAngle
    jsr ToFullTurn
    sta StartAngle
    clc
    adc ArcAngle
    jsr ToFullTurn
    sta SpanEnd
    ldx #QUICKDRAW_PAGE_2
    clc
    lda OVAL_TOP,x
    adc OVAL_BOTTOM,x
.if ROM_VERSION = 3
    ; Halves it with its sign.
    clc
    bpl MiddlePositive
    sec

    ;; Has the sign in the carry.
    MiddlePositive:
    ror a
.else
    lsr a
.endif
    sta MiddleLine
    clc
    lda OVAL_LEFT,x
    adc OVAL_RIGHT,x
.if ROM_VERSION = 3
    clc
    bpl HolePositive
    sec

    ;; Has the sign in the carry.
    HolePositive:
    ror a
.else
    lsr a
.endif
    sta HoleStart
    pea 0
    pea 0
    sec
    lda OVAL_RIGHT,x
    sbc OVAL_LEFT,x
    pha
    sec
    lda OVAL_BOTTOM,x
    sbc OVAL_TOP,x
    sta HasAngles
    pha
    ldx #TOOL_FIX_RATIO
    jsl ToolDispatcher
    pla
    sta StartEdge
    pla
    sta StartEdge + 2
    lda StartAngle
    sta SlopeToAngle::Angle
    jsl AngleToSlopeVector
    pea 0
    pea 0
    pei (SlopeToAngle::Tangent + 2)
    pei (SlopeToAngle::Tangent)
    pei (StartEdge + 2)
    pei (StartEdge)
    ldx #TOOL_FIX_MUL
    jsl ToolDispatcher
    pla
    sta StartSlope
    pla
    sta StartSlope + 2
    lda SpanEnd
    sta SlopeToAngle::Angle
    jsl AngleToSlopeVector
    pea 0
    pea 0
    pei (SlopeToAngle::Tangent + 2)
    pei (SlopeToAngle::Tangent)
    pei (StartEdge + 2)
    pei (StartEdge)
    ldx #TOOL_FIX_MUL
    jsl ToolDispatcher
    pla
    sta EndSlope
    pla
    sta EndSlope + 2
    pea 0
    pea 0
    lda HasAngles
    lsr a
    eor #$FFFF
    inc a
    sta HasAngles
    pha
    pea 0
    pei (StartSlope + 2)
    pei (StartSlope)
    ldx #TOOL_FIX_MUL
    jsl ToolDispatcher
    pla
    sta StartEdge
    pla
    clc
    adc HoleStart
    sta StartEdge + 2
    pea 0
    pea 0
    pei (HasAngles)
    pea 0
    pei (EndSlope + 2)
    pei (EndSlope)
    ldx #TOOL_FIX_MUL
    jsl ToolDispatcher
    pla
    sta EndEdge
    pla
    clc
    adc HoleStart
    sta EndEdge + 2
    lda StartAngle
    cmp #180
    bpl StartLeft
    sec
    sbc #90
    bra HaveStartSide

    ;; The arc starts on the left half.
    StartLeft:
    sec
    lda #270
    sbc StartAngle

    ;; Which side of the first edge the arc has.
    HaveStartSide:
    sta StartSide
    lda SpanEnd
    cmp #180
    bpl EndLeft
    sec
    sbc #90
    bra HaveEndSide

    ;; The arc ends on the left half.
    EndLeft:
    sec
    lda #270
    sbc SpanEnd

    ;; Can the upper half be without the arc?
    HaveEndSide:
    sta EndSide
    stz MayBeEmpty
    lda #180
    cmp ArcAngle
    bmi HaveEdges
    bne Smaller
    lda StartAngle
    cmp #90
    bne HaveEdges
    inc MayBeEmpty
    bra HaveEdges

    ;; The arc is less than a half turn.
    Smaller:
    lda StartSide
    ora EndSide
    bmi HaveEdges
    inc MayBeEmpty

    ;; The arc has its two edges.
    HaveEdges:
    lda #1
    sta HasAngles

    ;; Starts the oval, and finds the lines of its corners.
    WholeOval:
    ldx #QUICKDRAW_PAGE_2
.if ROM_VERSION = 3
    jsl StartOvalVector
.else
    jsl FIRMWARE_BANK + StartOval
.endif
    lda OVAL_HEIGHT,x
    lsr a
    sta Work
    adc OVAL_TOP,x
    sta LastRoundTop
    sec
    lda OVAL_BOTTOM,x
    sbc Work
    sta FirstRoundBottom
    stz HasHole
    ldx #QUICKDRAW_PAGE_2
    lda SpanStart
    beq HaveHole
    ldx #QUICKDRAW_PAGE_2
    jsr ReadPenSize
    sec
    lda OVAL_RIGHT,x
    sbc ReadPenSize::PenAcross
    sta HoleEnd
    clc
    lda OVAL_LEFT,x
    adc ReadPenSize::PenAcross
    sta HoleStart
    cmp HoleEnd
    bpl HaveHole
    sec
    lda OVAL_BOTTOM,x
    sbc ReadPenSize::PenDown
    sta SpanEnd
    clc
    lda OVAL_TOP,x
    adc ReadPenSize::PenDown
    sta SpanStart
    cmp SpanEnd
    bpl HaveHole
    inc HasHole
    ldx #INNER_OVAL
    lda HoleEnd
    sta OVAL_RIGHT,x
    lda HoleStart
    sta OVAL_LEFT,x
    lda SpanEnd
    sta OVAL_BOTTOM,x
    lda SpanStart
    sta OVAL_TOP,x
    ldx #QUICKDRAW_PAGE_2
    lda ReadPenSize::PenAcross
    asl a
    eor #$FFFF
    inc a
    clc
    adc OVAL_WIDTH,x
    sta HoleEnd
    lda ReadPenSize::PenDown
    asl a
    eor #$FFFF
    inc a
    clc
    adc OVAL_HEIGHT,x
    ldx #INNER_OVAL
    sta OVAL_HEIGHT,x
    lda HoleEnd
    sta OVAL_WIDTH,x
.if ROM_VERSION = 3
    jsl StartOvalVector
.else
    jsl FIRMWARE_BANK + StartOval
.endif

    ;; Finds the first line.
    HaveHole:
    ldx #QUICKDRAW_PAGE_2
    lda OVAL_TOP,x
    sta LineNumber
    sec
    sbc BoundsTop
    jsr FindFirstLine

    ;; Has the mask of a line, and the oval's right end.
    NextLine:
    jsr PickPatternLine
    jsl NextTwoScansVector
    ldx #QUICKDRAW_PAGE_2
    lda OVAL_LINE_LEFT,x
    sta OvalLeft
    lda OVAL_LINE_RIGHT + 2,x
    sta OvalRight
    lda LineNumber
    cmp LastRoundTop
    bmi StepBoth
    cmp FirstRoundBottom
    bmi HaveOval

    ;; The next line of the corners. The lines between them have the same ends.
    StepBoth:
    ldx #QUICKDRAW_PAGE_2
.if ROM_VERSION = 3
    jsl StepOvalVector
.else
    jsl FIRMWARE_BANK + StepOval
.endif
    lda HasHole
    beq HaveOval
    ldx #INNER_OVAL
.if ROM_VERSION = 3
    jsl StepOvalVector
.else
    jsl FIRMWARE_BANK + StepOval
.endif

    ;; Is it an arc?
    HaveOval:
    lda HasAngles
    bne IsArc
    brl NoAngles

    ;; At the center the edges change their sides.
    IsArc:
    lda LineNumber
    cmp MiddleLine
    bne CheckEmpty
    lda StartSide
    eor #$FFFF
    inc a
    sta StartSide
    lda EndSide
    eor #$FFFF
    inc a
    sta EndSide
    stz MayBeEmpty
    lda #180
    cmp ArcAngle
    bmi LowerHalf
    bne LowerSmaller
    lda StartAngle
    cmp #270
    bne LowerHalf
    brl Finish

    ;; Has the lower half a part of the arc?
    LowerSmaller:
    lda StartSide
    ora EndSide
    bmi LowerHalf
    brl Finish

    ;; The edges change their places.
    LowerHalf:
    jsr SwapEdges

    ;; Is this half empty?
    CheckEmpty:
    lda MayBeEmpty
    beq HasSpan
    brl LineDone

    ;; Is the line in the clip?
    HasSpan:
    lda LineNumber
    cmp DrawTop
    bpl FindSpan
    brl LineDone

    ;; The left end is the oval's or the first edge.
    FindSpan:
    ldx #QUICKDRAW_PAGE_2
    lda OVAL_LINE_LEFT + 2,x
    ldy StartSide
    bpl HaveSpanStart
    cmp StartEdge + 2
    bpl HaveSpanStart
    lda StartEdge + 2

    ;; The right end is the oval's or the second edge.
    HaveSpanStart:
    sta SpanStart
    lda OVAL_LINE_RIGHT + 2,x
    ldy EndSide
    bpl HaveSpanEnd
    cmp EndEdge + 2
    bmi HaveSpanEnd
    beq HaveSpanEnd
    lda EndEdge + 2

    ;; Is there a hole on the line?
    HaveSpanEnd:
    sta SpanEnd
    lda HasHole
    beq NoHole
    ldx #INNER_OVAL
    lda LineNumber
    cmp OVAL_TOP,x
    bmi NoHole
    cmp OVAL_BOTTOM,x
    bmi InHole

    ;; Draws the span, or two.
    NoHole:
    ldx #QUICKDRAW_PAGE_2
    lda SpanStart
    cmp SpanEnd
    bpl TwoSpans
    sta ShapeLeft
    lda SpanEnd
    sta ShapeRight
    jsr DrawSpan
    brl LineDone

    ;; The ends are the other way around: the arc can have a gap here.
    TwoSpans:
    lda StartSide
    and EndSide
    bpl GoLineDone
    lda #180
    cmp ArcAngle
    bpl GoLineDone
    lda OVAL_LINE_LEFT + 2,x
    sta ShapeLeft
    lda SpanEnd
    sta ShapeRight
    jsr DrawSpan
    ldx #QUICKDRAW_PAGE_2
    lda SpanStart
    sta ShapeLeft
    lda OVAL_LINE_RIGHT + 2,x
    sta ShapeRight
    jsr DrawSpan

    ;; The next line.
    GoLineDone:
    brl LineDone

    ;; The line has the hole.
    InHole:
    ldx #INNER_OVAL
    lda OVAL_LINE_LEFT + 2,x
    ldy EndSide
    bpl HaveHoleStart
    cmp EndEdge + 2
    bmi HaveHoleStart
    beq HaveHoleStart
    lda EndEdge + 2

    ;; The hole's left end, and its right end.
    HaveHoleStart:
    sta HoleStart
    lda OVAL_LINE_RIGHT + 2,x
    ldy StartSide
    bpl HaveHoleEnd
    cmp StartEdge + 2
    bpl HaveHoleEnd
    lda StartEdge + 2

    ;; Draws the parts left and right of the hole.
    HaveHoleEnd:
    sta HoleEnd
    lda SpanStart
    cmp SpanEnd
    bpl HoleAndGap
    sta ShapeLeft
    lda HoleStart
    sta ShapeRight
    jsr DrawSpan
    lda HoleEnd
    sta ShapeLeft
    lda SpanEnd
    sta ShapeRight
    jsr DrawSpan
    brl LineDone

    ;; The arc can have a gap here.
    HoleAndGap:
    lda StartSide
    and EndSide
    bmi MoreThanHalf
    brl LineDone

    ;; It is more than a half turn.
    MoreThanHalf:
    lda #180
    cmp ArcAngle
    bmi ThreeSpans
    brl LineDone

    ;; Draws the part next to the gap.
    ThreeSpans:
    lda HoleStart
    cmp SpanEnd
    bne CheckRightPart
    lda SpanStart
    sta ShapeLeft
    ldx #INNER_OVAL
    lda OVAL_LINE_LEFT + 2,x
    sta ShapeRight
    bra DrawPart

    ;; Is the gap in the right side?
    CheckRightPart:
    lda SpanStart
    cmp HoleEnd
    bne OuterParts
    lda OVAL_LINE_RIGHT + 2,x
    sta ShapeLeft
    lda SpanEnd
    sta ShapeRight

    ;; Draws it.
    DrawPart:
    jsr DrawSpan

    ;; Draws the two other parts.
    OuterParts:
    ldx #QUICKDRAW_PAGE_2
    lda OVAL_LINE_LEFT + 2,x
    sta ShapeLeft
    lda HoleStart
    sta ShapeRight
    jsr DrawSpan
    ldx #QUICKDRAW_PAGE_2
    lda HoleEnd
    sta ShapeLeft
    lda OVAL_LINE_RIGHT + 2,x
    sta ShapeRight
    jsr DrawSpan
    brl LineDone

    ;; An oval or a rounded rectangle.
    NoAngles:
    lda LineNumber
    cmp DrawTop
    bpl CheckHole
    brl LineDone

    ;; Is there a hole on the line?
    CheckHole:
    lda HasHole
    beq OneSpan
    ldx #INNER_OVAL
    lda LineNumber
    cmp OVAL_TOP,x
    bmi OneSpan
    cmp OVAL_BOTTOM,x
    bpl OneSpan
    ldx #QUICKDRAW_PAGE_2
    lda OVAL_LINE_RIGHT + 2,x
    pha
    lda OVAL_LINE_LEFT + 2,x
    sta ShapeLeft
    ldx #INNER_OVAL
    lda OVAL_LINE_RIGHT + 2,x
    pha
    lda OVAL_LINE_LEFT + 2,x
    sta ShapeRight
    jsr DrawSpan
    pla
    sta ShapeLeft
    pla
    sta ShapeRight
    jsr DrawSpan
    bra LineDone

    ;; Draws all of the line.
    OneSpan:
    ldx #QUICKDRAW_PAGE_2
    lda OVAL_LINE_LEFT + 2,x
    sta ShapeLeft
    lda OVAL_LINE_RIGHT + 2,x
    sta ShapeRight
    jsr DrawSpan

    ;; Is there another line?
    LineDone:
    lda LineNumber
    inc a
    cmp DrawBottom
    bmi HasLine

    ;; Has all lines.
    Finish:
    plb
    rtl

    ;; The arc's edges move.
    HasLine:
    sta LineNumber
    lda HasAngles
    beq NextImage
    clc
    lda StartSlope
    adc StartEdge
    sta StartEdge
    lda StartSlope + 2
    adc StartEdge + 2
    sta StartEdge + 2
    clc
    lda EndSlope
    adc EndEdge
    sta EndEdge
    lda EndSlope + 2
    adc EndEdge + 2
    sta EndEdge + 2

    ;; The next line of the image.
    NextImage:
    jsr NextImageLine
    brl NextLine
.endproc

;; Brings an angle to the range from 0 to 359.
;; In: A = the angle, negative = its sign
;; Out: A = the angle
.proc ToFullTurn
    bpl Check

    ;; Adds a full turn.
    Negative:
    clc
    adc #360
    bmi Negative
    rts

    ;; Takes a full turn away.
    TooLarge:
    sec
    sbc #360

    ;; Is it less than a full turn?
    Check:
    cmp #360
    bpl TooLarge
    rts
.endproc

;; Exchanges the two edges of an arc for the lower half.
.proc SwapEdges
    lda StartSide
    ldx EndSide
    stx StartSide
    sta EndSide
    lda StartEdge
    ldx EndEdge
    stx StartEdge
    sta EndEdge
    lda StartEdge + 2
    ldx EndEdge + 2
    stx StartEdge + 2
    sta EndEdge + 2
    lda StartSlope
    ldx EndSlope
    stx StartSlope
    sta EndSlope
    lda StartSlope + 2
    ldx EndSlope + 2
    stx StartSlope + 2
    sta EndSlope + 2
    rts
.endproc

;; Draws the part of a line that shows, from <ShapeLeft> to <ShapeRight>.
.proc DrawSpan
    lda ShapeRight
    cmp DrawLeft
    bmi Done
    cmp DrawRight
    bmi HaveRight
    lda DrawRight
    sta ShapeRight

    ;; The left end.
    HaveRight:
    lda ShapeLeft
    cmp DrawRight
    bpl Done
    cmp DrawLeft
    bpl HaveLeft
    lda DrawLeft
    sta ShapeLeft

    ;; Is there a pixel?
    HaveLeft:
    lda ShapeLeft
    cmp ShapeRight
    bpl Done
    jsl FindEdgesVector
    jsl DrawSlabVector

    ;; Returns.
    Done:
    rts
.endproc

;; Adds the points of an oval to the open region, through <AddOvalToRegionVector>.
;; Out: carry = set for an error
.proc AddOvalToRegion
    ;; The address of the points.
    Points = $C0

    ;; The offset of the next point.
    PointPlace = $C6

    ldx #QUICKDRAW_PAGE_2
    jsl StartOvalVector
    lda OVAL_LINE_LEFT + 2,x
    sta OvalLeft
    lda OVAL_LINE_RIGHT + 2,x
    sta OvalRight
    lda OVAL_HEIGHT,x
    lsr a
    clc
    adc OVAL_TOP,x
    sta LastRoundTop
    clc
    adc OVAL_BOTTOM,x
    sec
    sbc OVAL_TOP,x
    sec
    sbc OVAL_HEIGHT,x
    sta FirstRoundBottom
    ldx #PointsHandle
    jsr LockRegion
    sta Points
    stx Points + 2
    ldy #POINTS_USED
    lda [Points],y
    sta PointPlace
    ldx #QUICKDRAW_PAGE_2
    lda OVAL_TOP,x
    sta LineNumber
    lda OvalLeft
    jsr AddOvalPoint
    lda OvalRight
    jsr AddOvalPoint

    ;; The lines between the corners have the same ends.
    NextLine:
    lda LineNumber
    cmp LastRoundTop
    bmi StepIt
    cmp FirstRoundBottom
    bmi SameRight

    ;; The oval's next line.
    StepIt:
    ldx #QUICKDRAW_PAGE_2
    jsl StepOvalVector
    lda OVAL_LINE_LEFT + 2,x
    cmp OvalLeft
    beq SameLeft
    jsr AddOvalPoint
    lda OvalLeft
    jsr AddOvalPoint
    lda OVAL_LINE_LEFT + 2,x
    sta OvalLeft

    ;; The right end.
    SameLeft:
    lda OVAL_LINE_RIGHT + 2,x
    cmp OvalRight
    beq SameRight
    jsr AddOvalPoint
    lda OvalRight
    jsr AddOvalPoint
    lda OVAL_LINE_RIGHT + 2,x
    sta OvalRight

    ;; Goes on to the next line.
    SameRight:
    lda LineNumber
    inc a
    sta LineNumber
    cmp OVAL_BOTTOM,x
    bmi NextLine
    lda OvalLeft
    jsr AddOvalPoint
    lda OvalRight
    jsr AddOvalPoint
    ldy #POINTS_USED
    lda PointPlace
    sta [Points],y
    ldx #PointsHandle
    jsr UnlockRegion
    clc
    rtl
.endproc

;; Adds a point on this line, or returns to the caller's caller for an error.
;; In: A = the column
;; Out: X = the offset of the oval in the work area
.proc AddOvalPoint
    ;; The address of the points.
    Points = $C0

    ;; The offset of the next point.
    PointPlace = $C6

    tax
    clc
    lda PointPlace
    tay
    adc #4
    sta PointPlace
    cmp [Points]
    bcc HaveRoom
    beq HaveRoom
    phx
    phy
    clc
    adc #1024
    bcs TooLong
    ldx #PointsHandle
    jsr SizeRegion
    bcs Failed
    sta Points
    stx Points + 2
    ply
    plx

    ;; Writes the point.
    HaveRoom:
    lda LineNumber
    sta [Points],y
    iny
    iny
    txa
    sta [Points],y
    iny
    iny
    ldx #QUICKDRAW_PAGE_2
    rts

    ;; The list would have more than 64 KB.
    TooLong:
    lda #ERROR_REGION_FULL

    ;; Gives the error.
    Failed:
    ply
    plx
    plx
    pha
    ldx #PointsHandle
    jsr UnlockRegion
    sec
    pla
    rtl
.endproc
