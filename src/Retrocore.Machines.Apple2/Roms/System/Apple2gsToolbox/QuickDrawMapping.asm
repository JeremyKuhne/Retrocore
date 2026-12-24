; retrocore: style=strict
;; The mapping of points, rectangles and regions from one rectangle to another ($6245-$64CC).

;; MapRgn: moves and stretches a region like one rectangle to another.
;; Out: A = 0 or the error, carry = set for an error
.proc MapRgn
    ;; The address of the rectangle that is mapped to.
    TargetRectangle = $09

    ;; The address of the rectangle that is mapped from.
    FirstRectangle = $0D

    ;; The handle of the region.
    Region = $11

    StartQuickDrawCall 12
    jsr ReadMapRectangles
.if ROM_VERSION = 0
    ; Are the rectangles the same?
    lda FromTop
    cmp ToTop
    bne Differ
    lda FromLeft
    cmp ToLeft
    bne Differ
    lda FromBottom
    cmp ToBottom
    bne Differ
    lda FromRight
    cmp ToRight
    beq Finish

    ;; They are not.
    Differ:
    jsr FindMapSizes
.else
    ldx #6

    ;; Are the rectangles the same?
    NextWord:
    lda FromTop,x
    cmp ToTop,x
    bne Differ
    dex
    dex
    bpl NextWord
    bra Finish

    ;; They are not.
    Differ:
    jsl FindMapSizesVector
.endif
    lda Region,s
    sta RegionA
.if ROM_VERSION = 3
    sta RegionC
.endif
    lda Region + 2,s
    sta RegionA + 2
.if ROM_VERSION = 3
    sta RegionC + 2
.endif
    LockA
    lda [RegionAData]
    cmp #REGION_RECTANGLE_SIZE
    bne HasLines
.if ROM_VERSION = 0

    ; A bug of Apple's: <MapPointAt> uses <RegionBData>, which has the address of some earlier call.
.else
    lda RegionAData
    sta RegionBData
    lda RegionAData + 2
    sta RegionBData + 2
.endif
    ldy #2
    jsr MapPointAt
    ldy #6
    jsr MapPointAt

    ;; Unlocks the region.
    Finish:
    UnlockA
    jmp ReturnBusy12::PullPage

    ;; Makes points from its lines.
    HasLines:
    asl a
    clc
    adc #POINTS_FIRST
    ldx #PointsHandle
    jsr NewRegionMemory
    bcc HaveMemory
    pha
    ldx #RegionA
    jsr UnlockRegion
    plx
    jmp ReturnBusy12::PullPageWithError

    ;; Has the memory for the points.
    HaveMemory:
    sta Points
    stx Points + 2
    ldy #POINTS_USED
    lda #POINTS_FIRST
    sta [Points],y
    jsl AddRegionToRegionVector
    bcc HavePoints
    pha
    ldx #PointsHandle
    jsr UnlockRegion
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    ldx #RegionA
    jsr UnlockRegion
    plx
    jmp ReturnBusy12::PullPageWithError

    ;; Maps the points.
    HavePoints:
    ldy #POINTS_USED
    lda [Points],y
    sta PointsEnd
    ldy #4
    sty PointAfter

    ;; Maps a point.
    NextPoint:
    ldy PointAfter
    cpy PointsEnd
    bpl AllMapped
    sty PointAt
    lda [Points],y
    sta MapLine
    iny
    iny
    lda [Points],y
    sta MapColumn
    iny
    iny
    sty PointAfter
    jsr MapPoint
    ldy PointAt
    lda MapLine
    sta [Points],y
    iny
    iny
    lda MapColumn
    sta [Points],y
    bra NextPoint

    ;; Makes a region from them.
    AllMapped:
    lda PointsEnd
    lsr a
    lsr a
    dec a
    sta PointCount
    jsl SortPointsVector
    jsl DropPairsVector
    jsl PointsToRegionVector
    ldx #RegionA
    jsr UnlockRegion
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcs Failed
    jmp ReturnBusy12::PullPage

    ;; Nothing comes here: it would unlock the region and dispose of the points for an error on the stack.
    NeverReached:
    pha
    ldx #RegionA
    jsr UnlockRegion
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    plx
    jmp ReturnBusy12::PullPageWithError

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy12::PullPageWithError
.endproc

;; Gets the two rectangles of the caller.
;; In: 11,s = the address of the rectangle that is mapped to, 15,s = that of the rectangle that is mapped from
.proc ReadMapRectangles
    ;; The address of the rectangle that is mapped to.
    TargetRectangle = $0B

    ;; The address of the rectangle that is mapped from.
    FirstRectangle = $0F

    lda FirstRectangle,s
    sta Work
    lda FirstRectangle + 2,s
    sta Work + 2
    lda [Work]
    sta FromTop
    ldy #2
    lda [Work],y
    sta FromLeft
    ldy #4
    lda [Work],y
    sta FromBottom
    ldy #6
    lda [Work],y
    sta FromRight
    lda TargetRectangle,s
    sta Work
    lda TargetRectangle + 2,s
    sta Work + 2
    lda [Work]
    sta ToTop
    ldy #2
    lda [Work],y
    sta ToLeft
    ldy #4
    lda [Work],y
    sta ToBottom
    ldy #6
    lda [Work],y
    sta ToRight
    rts
.endproc

;; Finds the sizes of the two rectangles, through `FindMapSizesVector`, but not in ROM 00.
;;
;; A bug of Apple's in ROM 00: <HalfHeight>, <ToWidth> and <HalfWidth> are not in the direct page there but at $0100 to
;; $0105 of the program's data bank.
.proc FindMapSizes
    sec
    lda FromBottom
    sbc FromTop
    sta FromHeight
    lsr a
    sta HalfHeight
    sec
    lda FromRight
    sbc FromLeft
    sta FromWidth
    lsr a
    sta HalfWidth
    sec
    lda ToBottom
    sbc ToTop
    sta ToHeight
    sec
    sbc FromHeight
    sta HeightChange
    sec
    lda ToRight
    sbc ToLeft
    sta ToWidth
    sec
    sbc FromWidth
    sta WidthChange
.if ROM_VERSION = 0
    rts
.else
    rtl
.endif
.endproc

;; Maps the point in <MapLine> and <MapColumn>.
.proc MapPoint
    stz MapNegative
    sec
    lda MapLine
    sbc FromTop
    ldx HeightChange
    beq HaveLine
    tax
    bpl PositiveLine
    eor #$FFFF
    inc a
    inc MapNegative

    ;; Times the new height, with a half to round, by the old height.
    PositiveLine:
    ; Space for the quotient and the remainder of <LongDivide>, and for the product.
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    pha
    lda ToHeight
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    clc
    lda HalfHeight
    adc 1,s
    sta 1,s
    lda #0
    adc 3,s
    sta 3,s
    pea 0
    lda FromHeight
    pha
    ldx #TOOL_LONG_DIVIDE
    jsl ToolDispatcher
    pla
    plx
    plx
    plx
    ldx MapNegative
    beq HaveLine
    eor #$FFFF
    inc a
    stz MapNegative

    ;; From the top of the new rectangle.
    HaveLine:
    clc
    adc ToTop
    sta MapLine
    sec
    lda MapColumn
    sbc FromLeft
    ldx WidthChange
    beq HaveColumn
    tax
    bpl PositiveColumn
    eor #$FFFF
    inc a
    inc MapNegative

    ;; The same with the widths.
    PositiveColumn:
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    pea 0
    pha
    lda ToWidth
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    clc
    lda HalfWidth
    adc 1,s
    sta 1,s
    lda #0
    adc 3,s
    sta 3,s
    pea 0
    lda FromWidth
    pha
    ldx #TOOL_LONG_DIVIDE
    jsl ToolDispatcher
    pla
    plx
    plx
    plx
    ldx MapNegative
    beq HaveColumn
    eor #$FFFF
    inc a

    ;; From the left edge of the new rectangle.
    HaveColumn:
    clc
    adc ToLeft
    sta MapColumn
    rts
.endproc

;; Maps a point in memory.
;; In: RegionBData = the address, Y = the offset of the point
.proc MapPointAt
    lda [RegionBData],y
    sta MapLine
    iny
    iny
    lda [RegionBData],y
    sta MapColumn
    phy
    jsr MapPoint
    ply
    lda MapColumn
    sta [RegionBData],y
    dey
    dey
    lda MapLine
    sta [RegionBData],y
    rts
.endproc

;; MapRect: moves and stretches a rectangle like one rectangle to another.
;; Out: A = 0, carry = clear
.proc MapRect
    ;; The address of the rectangle that is mapped to.
    TargetRectangle = $09

    ;; The address of the rectangle that is mapped from.
    FirstRectangle = $0D

    ;; The address of the rectangle.
    Rectangle = $11

    StartQuickDrawCall 12
    jsr ReadMapRectangles
.if ROM_VERSION = 0
    jsr FindMapSizes
.else
    jsl FindMapSizesVector
.endif
    lda Rectangle,s
    sta RegionBData
    lda Rectangle + 2,s
    sta RegionBData + 2
    ldy #0
    jsr MapPointAt
    ldy #4
    jsr MapPointAt
    jmp ReturnBusy12::PullPage
.endproc

;; MapPt: moves a point like one rectangle to another.
;; Out: A = 0, carry = clear
.proc MapPt
    ;; The address of the rectangle that is mapped to.
    TargetRectangle = $09

    ;; The address of the rectangle that is mapped from.
    FirstRectangle = $0D

    ;; The address of the point.
    Point = $11

    StartQuickDrawCall 12
    jsr ReadMapRectangles
.if ROM_VERSION = 0
    jsr FindMapSizes
.else
    jsl FindMapSizesVector
.endif
    lda Point,s
    sta RegionBData
    lda Point + 2,s
    sta RegionBData + 2
    ldy #0
    jsr MapPointAt
    jmp ReturnBusy12::PullPage
.endproc
