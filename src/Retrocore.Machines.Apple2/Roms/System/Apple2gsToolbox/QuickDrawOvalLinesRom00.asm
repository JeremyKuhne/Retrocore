; retrocore: style=strict
;; The lines of ovals in ROM 00, which only regions use: this ROM draws ovals, rounded rectangles and arcs as
;; rectangles ($5DA8-$601E).

;; The width of the round corners together, or the rectangle's width for an oval.
OvalWidth = $AE

;; The height of the round corners together, or the rectangle's height for an oval.
OvalHeight = $B0

;; The left end of the oval on the line, a fixed-point number.
OvalLineLeft = $C8

;; The column right of the oval on the line, a fixed-point number.
OvalLineRight = $CC

;; Twice the line's distance from the center, which starts negative.
OvalLine = $D0

;; The square of the width that the oval has, scaled, a number with 32 bits of fraction.
OvalSquare = $D2

;; What <OvalSquare> is compared with on the line.
OvalTarget = $DA

;; What a step of the width by a pixel adds to the square.
OvalStep = $DE

;; What each step adds to <OvalStep>.
OvalStepChange = $E6

;; Prepares an oval, or a rectangle with round corners, for <StepOval>, through <StartOvalVector>.
;; In: ShapeTop = the rectangle, OvalHeight = the height of the corners, OvalWidth = their width
.proc StartOval
    lda OvalHeight
    bpl HaveHeight
    stz OvalHeight

    ;; No height is negative.
    HaveHeight:
    lda OvalWidth
    bpl HaveWidth
    stz OvalWidth

    ;; No width either.
    HaveWidth:
    sec
    lda ShapeRight
    sbc ShapeLeft
    cmp OvalWidth
    bpl WidthFits
    sta OvalWidth

    ;; The corners are not wider than the rectangle.
    WidthFits:
    sec
    lda ShapeBottom
    sbc ShapeTop
    cmp OvalHeight
    bpl HeightFits
    sta OvalHeight

    ;; Nor higher. Both ends of the first line are in the middle of the corners.
    HeightFits:
    stz OvalLineRight
    lda ShapeRight
    sta OvalLineRight + 2
    stz OvalLineLeft
    lda ShapeLeft
    sta OvalLineLeft + 2
    stz Work
    lda OvalWidth
    sta Work + 2
    lsr Work + 2
    ror Work
    clc
    lda OvalLineLeft
    adc Work
    sta OvalLineLeft
    lda OvalLineLeft + 2
    adc Work + 2
    sta OvalLineLeft + 2
    sec
    lda OvalLineRight
    sbc Work
    sta OvalLineRight
    lda OvalLineRight + 2
    sbc Work + 2
    sta OvalLineRight + 2
    clc
    lda #$8000
    adc OvalLineRight
    sta OvalLineRight
    bcc HaveEnds
    inc OvalLineRight + 2

    ;; The first line, and the square of the width: 0.
    HaveEnds:
    lda OvalHeight
    eor #$FFFF
    inc a
    inc a
    sta OvalLine
    lda OvalHeight
    asl a
    dec a

    ; The first line has the target 2h - 1.
    sta OvalTarget
    stz OvalTarget + 2
    stz OvalSquare
    stz OvalSquare + 2
    stz OvalSquare + 4
    stz OvalSquare + 6

    ; The square of the height by the width is what a step of a pixel adds.
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    pei (OvalHeight)
    pei (OvalWidth)
    ldx #TOOL_FIX_RATIO
    jsl ToolDispatcher
    lda 3,s
    pha
    lda 3,s
    pha
    ldx #TOOL_LONG_MUL
    jsl ToolDispatcher
    pla
    sta OvalStep
    sta OvalStepChange
    asl OvalStepChange
    pla
    sta OvalStep + 2
    sta OvalStepChange + 2
    rol OvalStepChange + 2
    pla
    sta OvalStep + 4
    sta OvalStepChange + 4
    rol OvalStepChange + 4
    pla
    sta OvalStep + 6
    sta OvalStepChange + 6
    rol OvalStepChange + 6
    rtl
.endproc

;; Goes to the next line of an oval: moves both ends until the square of the width fits, through <StepOvalVector>.
;; In: LineNumber = the line
.proc StepOval
    lda LineNumber
    cmp ShapeTop
    bmi Done
    cmp ShapeBottom
    bmi CheckWider

    ;; The line is not in the oval.
    Done:
    rtl

    ;; Both ends go out by a half of a pixel.
    Widen:
    lda OvalLineRight
    clc
    adc #$8000
    sta OvalLineRight
    bcc HaveRight
    inc OvalLineRight + 2

    ;; The left end.
    HaveRight:
    lda OvalLineLeft
    sec
    sbc #$8000
    sta OvalLineLeft
    bcs HaveLeft
    dec OvalLineLeft + 2

    ;; The square and its step.
    HaveLeft:
    clc
    lda OvalSquare
    adc OvalStep
    sta OvalSquare
    lda OvalSquare + 2
    adc OvalStep + 2
    sta OvalSquare + 2
    lda OvalSquare + 4
    adc OvalStep + 4
    sta OvalSquare + 4
    lda OvalSquare + 6
    adc OvalStep + 6
    sta OvalSquare + 6
    clc
    lda OvalStep
    adc OvalStepChange
    sta OvalStep
    lda OvalStep + 2
    adc OvalStepChange + 2
    sta OvalStep + 2
    lda OvalStep + 4
    adc OvalStepChange + 4
    sta OvalStep + 4
    lda OvalStep + 6
    adc OvalStepChange + 6
    sta OvalStep + 6

    ;; Is the square smaller than the target?
    CheckWider:
    lda OvalSquare + 6
    cmp OvalTarget + 2
    bcc Widen
    bne GoNarrower
    lda OvalSquare + 4
    cmp OvalTarget
    bcc Widen

    ;; It is not.
    GoNarrower:
    bra CheckNarrower

    ;; Both ends go in by a half of a pixel.
    Narrow:
    sec
    lda OvalLineRight
    sbc #$8000
    sta OvalLineRight
    bcs HaveRightIn
    dec OvalLineRight + 2

    ;; The left end.
    HaveRightIn:
    clc
    lda OvalLineLeft
    adc #$8000
    sta OvalLineLeft
    bcc HaveLeftIn
    inc OvalLineLeft + 2

    ;; The square and its step.
    HaveLeftIn:
    sec
    lda OvalStep
    sbc OvalStepChange
    sta OvalStep
    lda OvalStep + 2
    sbc OvalStepChange + 2
    sta OvalStep + 2
    lda OvalStep + 4
    sbc OvalStepChange + 4
    sta OvalStep + 4
    lda OvalStep + 6
    sbc OvalStepChange + 6
    sta OvalStep + 6
    sec
    lda OvalSquare
    sbc OvalStep
    sta OvalSquare
    lda OvalSquare + 2
    sbc OvalStep + 2
    sta OvalSquare + 2
    lda OvalSquare + 4
    sbc OvalStep + 4
    sta OvalSquare + 4
    lda OvalSquare + 6
    sbc OvalStep + 6
    sta OvalSquare + 6

    ;; Is the square larger than the target?
    CheckNarrower:
    lda OvalTarget + 2
    cmp OvalSquare + 6
    bcc Narrow
    bne NextTarget
    lda OvalTarget
    cmp OvalSquare + 4
    bcc Narrow

    ;; The target of the next line.
    NextTarget:
    lda OvalLine
    inc a
    sta Work
    inc a
    sta OvalLine
    stz Work + 2
    lda Work
    bpl HaveChange
    lda #$FFFF
    sta Work + 2

    ;; Four times that: the squares of two distances from the middle differ by it.
    HaveChange:
    asl Work
    rol Work + 2
    asl Work
    rol Work + 2
    sec
    lda OvalTarget
    sbc Work
    sta OvalTarget
    lda OvalTarget + 2
    sbc Work + 2
    sta OvalTarget + 2
    rtl
.endproc

;; Adds the points of an oval to the open region, through <AddOvalToRegionVector>.
;; Out: carry = set for an error
.proc AddOvalToRegion
    ;; The address of the points.
    Points = $C0

    ;; The offset of the next point.
    PointPlace = $C6

    ;; The last left end.
    OvalLeft = $F2

    ;; The line where the upper corners end.
    LastRoundTop = $EE

    ;; The line where the lower corners start.
    FirstRoundBottom = $F0

    ;; The last right end.
    OvalRight = $F4

    jsl StartOvalVector
    lda OvalLineLeft + 2
    sta OvalLeft
    lda OvalLineRight + 2
    sta OvalRight
    lda OvalHeight
    lsr a
    clc
    adc ShapeTop
    sta LastRoundTop
    clc
    adc ShapeBottom
    sec
    sbc ShapeTop
    sec
    sbc OvalHeight
    sta FirstRoundBottom
    ldx #PointsHandle
    jsr LockRegion
    sta Points
    stx Points + 2
    ldy #POINTS_USED
    lda [Points],y
    sta PointPlace
    lda ShapeTop
    sta LineNumber
    ldx OvalLeft
    jsr AddOvalPoint
    ldx OvalRight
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
    jsl StepOvalVector
    ldx OvalLineLeft + 2
    cpx OvalLeft
    beq SameLeft
    jsr AddOvalPoint
    ldx OvalLeft
    jsr AddOvalPoint
    ldx OvalLineLeft + 2
    stx OvalLeft

    ;; The right end.
    SameLeft:
    ldx OvalLineRight + 2
    cpx OvalRight
    beq SameRight
    jsr AddOvalPoint
    ldx OvalRight
    jsr AddOvalPoint
    ldx OvalLineRight + 2
    stx OvalRight

    ;; Goes on to the next line.
    SameRight:
    lda LineNumber
    inc a
    sta LineNumber
    cmp ShapeBottom
    bmi NextLine
    ldx OvalLeft
    jsr AddOvalPoint
    ldx OvalRight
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
;; In: X = the column
.proc AddOvalPoint
    ;; The address of the points.
    Points = $C0

    ;; The offset of the next point.
    PointPlace = $C6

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
