; retrocore: style=strict
;; The making of regions: from points, from two regions, and with other sides ($5604-$6244).

;; Adds the points of the first region to the open one, through <AddRegionToRegionVector>.
;; In: RegionA = the handle
;; Out: A = the error, carry = set for an error
.proc AddRegionToRegion
    ;; The offset of the next point.
    PointPlace = $C6

    ;; The offset in the region.
    RegionPlace = $C8

    ldx #PointsHandle
    jsr LockRegion
    sta Points
    stx Points + 2
    ldx #RegionA
    jsr LockRegion
    sta RegionAData
    stx RegionAData + 2
    ldy #POINTS_USED
    lda [Points],y
    sta PointPlace
    lda [RegionAData]
    asl a
    clc
    adc PointPlace
    cmp [RegionAData]
    bcc HaveRoom
    beq HaveRoom
    adc #256
    bcs TooLong
    ldx #PointsHandle
    jsr SizeRegion
    bcc HaveMemory
    bra Failed

    ;; The list would have more than 64 KB.
    TooLong:
    lda #ERROR_REGION_FULL

    ;; Gives the error.
    Failed:
    pha
    ldx #PointsHandle
    jsr UnlockRegion
    pla
    sec
    rtl

    ;; The list has more memory.
    HaveMemory:
    sta Points
    stx Points + 2

    ;; A rectangle has its four corners.
    HaveRoom:
    lda #REGION_RECTANGLE_SIZE
    cmp [RegionAData]
    bne HasLines

    ; The right edge, the bottom and the left edge stay on the stack.
    ldy #REGION_RIGHT
    lda [RegionAData],y
    pha
    ldy #REGION_BOTTOM
    lda [RegionAData],y
    pha
    ldy #REGION_LEFT
    lda [RegionAData],y
    pha
    ldy #REGION_TOP
    lda [RegionAData],y
    ldy PointPlace
    tax
    sta [Points],y
    iny
    iny
    lda 1,s
    sta [Points],y
    iny
    iny
    txa
    sta [Points],y
    iny
    iny
    lda 5,s
    sta [Points],y
    iny
    iny
    lda 3,s
    tax
    sta [Points],y
    iny
    iny
    pla
    sta [Points],y
    iny
    iny
    pla
    sta [Points],y
    iny
    iny
    pla
    sta [Points],y
    iny
    iny
    tya

    ;; Sets how many points there are.
    SetCount:
    ldy #POINTS_USED
    sta [Points],y
    lsr a
    lsr a
    dec a
    sta PointCount
    ldx #PointsHandle
    jsr UnlockRegion
    clc
    rtl

    ;; Has all lines.
    Finish:
    lda PointPlace
    bra SetCount

    ;; The region has lines.
    HasLines:
    ldy #REGION_LINES

    ;; A line of the region.
    NextLine:
    lda [RegionAData],y
    cmp #REGION_END
    beq Finish
    sta Work
    iny
    iny

    ;; Adds both ends of a span.
    NextSpan:
    lda [RegionAData],y
    iny
    iny
    cmp #REGION_END
    beq NextLine
    tax
    lda [RegionAData],y
    sta Work + 2
    iny
    iny
    sty RegionPlace
    ldy PointPlace
    lda Work
    sta [Points],y
    iny
    iny
    txa
    sta [Points],y
    iny
    iny
    lda Work
    sta [Points],y
    iny
    iny
    lda Work + 2
    sta [Points],y
    iny
    iny
    sty PointPlace
    ldy RegionPlace
    bra NextSpan
.endproc

.if ROM_VERSION = 0
.include "QuickDrawOvalLinesRom00.asm"
.endif

;; Removes the points that a list has twice, or any even number of times, and keeps one of the others, through
;; <DropPairsVector>.
;; In: Points = the list, in order, PointCount = the count
;; Out: PointCount = the new count
.proc DropPairs
    ;; Not 0 once a point is gone.
    HasGap = $DA

    ;; The offset of the point that is read.
    ReadPlace = $DC

    ;; The offset for the next point that stays.
    WritePlace = $DE

    ;; The line of the point that waits for its pair.
    PairLine = $E0

    ;; The column of that point.
    PairColumn = $E2

    ldx PointCount
    beq Done
    ldy #POINTS_FIRST
    lda [Points],y
    sta PairLine
    ldy #POINTS_FIRST + 2
    lda [Points],y
    sta PairColumn
    ldy #POINTS_FIRST + 4
    sty ReadPlace
    stz HasGap
    bra NextPoint

    ;; The list is empty.
    Done:
    rtl

    ;; The last two points are a pair.
    AllGone:
    lda HasGap
    bne GoCount
    sec
    lda ReadPlace
    sbc #8
    sta WritePlace

    ;; Counts the points.
    GoCount:
    brl Count

    ;; Both points go.
    IsPair:
    dex
    dex
    beq AllGone
    lda HasGap
    bne TakeNext
    inc HasGap
    lda ReadPlace
    sec
    sbc #8
    sta WritePlace

    ;; The next point waits for its pair.
    TakeNext:
    lda [Points],y
    sta PairLine
    iny
    iny
    lda [Points],y
    sta PairColumn
    iny
    iny
    sty ReadPlace
    cpx #1
    beq LastAlone

    ;; Compares the next point.
    NextPoint:
    ldy ReadPlace
    lda [Points],y
    sta Work
    iny
    iny
    lda [Points],y
    sta Work + 2
    iny
    iny
    sty ReadPlace
    cmp PairColumn
    bne IsAlone
    lda Work
    cmp PairLine
    beq IsPair

    ;; The point stays.
    IsAlone:
    lda HasGap
    beq LeftOne
    ldy WritePlace
    lda PairLine
    sta [Points],y
    iny
    iny
    lda PairColumn
    sta [Points],y
    iny
    iny
    sty WritePlace

    ;; The next point waits for its pair.
    LeftOne:
    dex
    beq Count
    cpx #1
    beq KeepLast
    lda Work
    sta PairLine
    lda Work + 2
    sta PairColumn
    bra NextPoint

    ;; The last point stays.
    LastAlone:
.if ROM_VERSION = 0

    ; A bug of Apple's: <Work> has the last pair's point, not the one that is left.
.else
    lda PairLine
    sta Work
    lda PairColumn
    sta Work + 2
.endif

    ;; Writes it when there is a gap.
    KeepLast:
    lda HasGap
    beq Finish
    lda Work
    ldy WritePlace
    sta [Points],y
    lda Work + 2
    iny
    iny
    sta [Points],y
    iny
    iny
    sty WritePlace

    ;; The new count.
    Count:
    lda WritePlace
    lsr a
    lsr a
    dec a
    sta PointCount

    ;; Returns.
    Finish:
    rtl
.endproc

;; Sorts the points by line and column, through <SortPointsVector>. It is a quicksort, which has the parts that wait
;; on the stack.
;; In: Points = the list, PointCount = the count
.proc SortPoints
    ;; Goes up from the first point of the part.
    LowPlace = $C6

    ;; Goes down from the last point.
    HighPlace = $C8

    ;; The offset of the first point of the part.
    FirstPlace = $D0

    ;; The offset of the last point.
    LastPlace = $D2

    ;; The line of the point in the middle.
    MiddleLine = $D4

    ;; Its column.
    MiddleColumn = $D6

    ;; The parts on the stack.
    PartsWaiting = $D8

    ldy #4
    sty FirstPlace
    ldx #1
    stx PartsWaiting
    tya
    pha
    lda PointCount
    asl a
    asl a
    pha

    ;; Takes a part.
    NextPart:
    pla
    sta LastPlace
    pla
    sta FirstPlace
    dec PartsWaiting

    ;; The point in the middle of the part.
    SplitPart:
    lda FirstPlace
    sta LowPlace
    lda LastPlace
    sta HighPlace
    clc
    adc LowPlace
    ror a
    and #$FFFC
    tay
    lda [Points],y
    sta MiddleLine
    iny
    iny
    lda [Points],y
    sta MiddleColumn

    ;; Looks for a point from below that is not before the middle one.
    NextSwap:
    ldy LowPlace
    lda MiddleLine
    bra CompareLow

    ;; The next point.
    Higher:
    iny
    iny
    iny
    iny

    ;; Compares the point.
    CompareLow:
    cmp [Points],y
    bmi HaveLow
    bne Higher
    lda MiddleColumn
    iny
    iny
    cmp [Points],y
    bmi LowLine
    beq LowLine
    iny
    iny
    lda MiddleLine
    bra CompareLow

    ;; Goes back to the point's line.
    LowLine:
    dey
    dey
    lda MiddleLine

    ;; Looks for one from above that is not after it.
    HaveLow:
    sty LowPlace
    ldy HighPlace
    bra CompareHigh

    ;; The point before.
    Lower:
    dey
    dey
    dey
    dey

    ;; Compares the point.
    CompareHigh:
    cmp [Points],y
    bmi Lower
    bne HaveHigh
    lda MiddleColumn
    iny
    iny
    cmp [Points],y
    bpl HighLine
    tya
    sec
    sbc #6
    tay
    lda MiddleLine
    bra CompareHigh

    ;; Goes back to the point's line.
    HighLine:
    dey
    dey

    ;; Exchanges the two points.
    HaveHigh:
    sty HighPlace
    cpy LowPlace
    bcc PartDone
    beq Exchanged
    lda [Points],y
    sta Work
    iny
    iny
    lda [Points],y
    sta Work + 2
    ldy LowPlace
    lda [Points],y
    tax
    iny
    iny
    lda [Points],y
    ldy HighPlace
    iny
    iny
    sta [Points],y
    txa
    dey
    dey
    sta [Points],y
    ldy LowPlace
    lda Work
    sta [Points],y
    iny
    iny
    lda Work + 2
    sta [Points],y

    ;; Goes on with the points between.
    Exchanged:
    ldy LowPlace
    iny
    iny
    iny
    iny
    sty LowPlace
    ldy HighPlace
    dey
    dey
    dey
    dey
    sty HighPlace
    cpy LowPlace
    bcc PartDone
    jmp NextSwap

    ;; Puts the larger part on the stack.
    PartDone:
    ; The part below against the part above.
    sec
    lda LastPlace
    sbc LowPlace
    sta Work
    sec
    lda HighPlace
    sbc FirstPlace
    cmp Work
    bcs HighSmaller
    lda LowPlace
    cmp LastPlace
    bcs KeepLow
    inc PartsWaiting
    pha
    lda LastPlace
    pha

    ;; Goes on with the points below.
    KeepLow:
    lda HighPlace
    sta LastPlace
    bra CheckPart

    ;; The part above is the smaller one.
    HighSmaller:
    lda FirstPlace
    cmp HighPlace
    bcs KeepHigh
    inc PartsWaiting
    pha
    lda HighPlace
    pha

    ;; Goes on with the points above.
    KeepHigh:
    lda LowPlace
    sta FirstPlace

    ;; Has the part more than one point?
    CheckPart:
    lda FirstPlace
    cmp LastPlace
    bcs PartEmpty
    jmp SplitPart

    ;; Takes a part from the stack.
    PartEmpty:
    lda PartsWaiting
    beq Done
    jmp NextPart

    ;; Has all parts.
    Done:
    rtl
.endproc

;; Makes the first region from a list of points in order, through <PointsToRegionVector>.
;; In: Points = the list, PointCount = the count, RegionA = the region's handle, RegionAData = its address
;; Out: carry = set for an error
.proc PointsToRegion
    ;; The offset of the next point.
    PointPlace = $C6

    ;; The offset in the region.
    RegionPlace = $C8

    ;; The left edge of the region.
    LeftMost = $CA

    ;; The right edge of the region.
    RightMost = $CC

    ;; The line at work.
    RegionLine = $CE

    lda #REGION_RECTANGLE_SIZE
    sta [RegionAData]
    lda #0
    ldy #REGION_TOP
    sta [RegionAData],y
    ldy #REGION_LEFT
    sta [RegionAData],y
    ldy #REGION_BOTTOM
    sta [RegionAData],y
    ldy #REGION_RIGHT
    sta [RegionAData],y
    lda #4
    cmp PointCount
    bcc HasLines
    bne HaveBounds
    tay
    lda [Points],y
    ldy #REGION_TOP
    sta [RegionAData],y
    ldy #POINTS_FIRST + 2
    lda [Points],y
    ldy #REGION_LEFT
    sta [RegionAData],y
    ldy #POINTS_FIRST + 12
    lda [Points],y
    ldy #REGION_BOTTOM
    sta [RegionAData],y
    ldy #POINTS_FIRST + 14
    lda [Points],y
    ldy #REGION_RIGHT
    sta [RegionAData],y

    ;; Four points are a rectangle, and fewer none.
    HaveBounds:
    ldy #REGION_RECTANGLE_SIZE
    jmp SetSize

    ;; The top, and the first column.
    HasLines:
    ldy #POINTS_FIRST
    lda [Points],y
    ldy #REGION_TOP
    sta [RegionAData],y
    ldy #POINTS_FIRST + 2
    lda [Points],y
    sta LeftMost
    sta RightMost
    ldx PointCount

    ;; Looks for the left and the right edge.
    NextPoint:
    dex
    beq HaveEdges
    iny
    iny
    iny
    iny
    lda [Points],y
    cmp LeftMost
    bpl NotLeft
    sta LeftMost
    bra NextPoint

    ;; Is it more to the right?
    NotLeft:
    cmp RightMost
    bmi NextPoint
    sta RightMost
    bra NextPoint

    ;; The edges, the bottom and the size.
    HaveEdges:
    ldy #REGION_LEFT
    lda LeftMost
    sta [RegionAData],y
    ldy #REGION_RIGHT
    lda RightMost
    sta [RegionAData],y
    lda PointCount
    asl a
    asl a
    tay
    lda [Points],y
    ldy #REGION_BOTTOM
    sta [RegionAData],y
    lda PointCount
    inc a
    asl a
    asl a
    adc #REGION_LINES + 2
    ldx #RegionA
    jsr SizeRegion
    bcs Failed
    sta RegionAData
    stx RegionAData + 2
    ldy #POINTS_FIRST
    sty PointPlace
    lda #REGION_LINES
    sta RegionPlace
    lda [Points],y
    ldx PointCount
    bra NewLine

    ;; Returns the error.
    Failed:
    rtl

    ;; Is it the same line?
    NextSpan:
    ldy PointPlace
    lda [Points],y
    cmp RegionLine
    beq SameLine
    sty PointPlace
    ldy RegionPlace
    lda #REGION_END
    sta [RegionAData],y
    iny
    iny
    sty RegionPlace

    ;; Writes the line's number.
    NewLine:
    ldy PointPlace
    lda [Points],y
    sty PointPlace
    ldy RegionPlace
    sta RegionLine
    sta [RegionAData],y
    iny
    iny
    sty RegionPlace
    ldy PointPlace

    ;; Writes the column.
    SameLine:
    iny
    iny
    lda [Points],y
    iny
    iny
    sty PointPlace
    ldy RegionPlace
    sta [RegionAData],y
    iny
    iny
    sty RegionPlace
    dex
    bne NextSpan
    lda #REGION_END
    sta [RegionAData],y
    iny
    iny
    sta [RegionAData],y
    iny
    iny

    ;; Gives the region its size.
    SetSize:
    tya
    ldx #RegionA
    jsr SizeRegion
    sta RegionAData
    stx RegionAData + 2
    rtl
.endproc

;; OpenRgn: from now on lines and frames add to a region, and nothing is drawn.
;; Out: A = 0 or the error, carry = set for an error
.proc OpenRgn
    StartQuickDrawCall 0
    jsr FindOpenRegion
    bcs AlreadyOpen
    ldy #PORT_REGION + 2
    lda [Port],y
    bne AlreadyOpen
    ldx #PointsHandle
    lda #256
    jsr NewRegionMemory
    bcs Failed
    sta Points
    stx Points + 2
    lda PointsHandle
    ldy #PORT_REGION
    sta [Port],y
    lda PointsHandle + 2
    ldy #PORT_REGION + 2
    sta [Port],y
    ldy #POINTS_USED
    lda #POINTS_FIRST
    sta [Points],y
    ldx #PointsHandle
    jsr UnlockRegion
    ldx #TOOL_HIDE_PEN
    jsl ToolDispatcher
    jmp ReturnBusy0::PullPage

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy0::PullPageWithError

    ;; The port has an open region.
    AlreadyOpen:
    ldx #ERROR_REGION_OPEN
    jmp ReturnBusy0::PullPageWithError
.endproc

;; CloseRgn: ends the open region, and makes the caller's region from its points.
;; Out: A = 0 or the error, carry = set for an error
.proc CloseRgn
    ;; The handle of the caller's region.
    Region = $09

    ;; The error of the region's making.
    MakerError = $BA

    StartQuickDrawCall 4
    jsr FindOpenRegion
.if ROM_VERSION = 3
    bcs IsOpen
    lda #ERROR_NO_OPEN_REGION
    bra Failed

    ;; There is one.
    IsOpen:
.else
    bcc Done
.endif
    lda #0
    ldy #PORT_REGION
    sta [Port],y
    ldy #PORT_REGION + 2
    sta [Port],y
    ldx #TOOL_SHOW_PEN
    jsl ToolDispatcher
    ldx #PointsHandle
    jsr LockRegion
    sta Points
    stx Points + 2
    ldy #POINTS_USED
    lda [Points],y
    lsr a
    lsr a
    dec a
    sta PointCount
    lda Region,s
    sta RegionA
    lda Region + 2,s
    sta RegionA + 2
    ldx #RegionA
    jsr LockRegion
    sta RegionAData
    stx RegionAData + 2
    jsl SortPointsVector
    jsl DropPairsVector
    jsl PointsToRegionVector

    ; <PointCount> now is a flag for an error.
    stz PointCount
    bcc HaveRegion
    inc PointCount
    sta MakerError

    ;; Disposes of the points.
    HaveRegion:
    ldx #PointsHandle
    jsr UnlockRegion
    ldx #RegionA
    jsr UnlockRegion
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    ldy PointCount
    beq CheckDispose
    ldx MakerError
    jmp ReturnBusy4::PullPageWithError

    ;; Has that an error?
    CheckDispose:
    bcs Failed

    ;; There is no error.
    Done:
    jmp ReturnBusy4::PullPage

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; Finds the lines of the first region. A rectangle gets its lines in the memory of the spans.
;; Out: LinesA = the address, PlaceA = the offset of the first line
.proc PlaceLinesA
    lda #REGION_RECTANGLE_SIZE
    cmp [RegionAData]
    bne HasLines
    lda Spans
    sta LinesA
    lda Spans + 2
    sta LinesA + 2
    ldy #REGION_TOP
    lda [RegionAData],y
    sta [LinesA]
    ldy #REGION_LEFT
    lda [RegionAData],y
    ldy #2
    sta [LinesA],y
    ldy #10
    sta [LinesA],y
    ldy #REGION_BOTTOM
    lda [RegionAData],y
    ldy #8
    sta [LinesA],y
    lda [RegionAData],y
    ldy #4
    sta [LinesA],y
    ldy #12
    sta [LinesA],y
    lda #REGION_END
    ldy #6
    sta [LinesA],y
    ldy #14
    sta [LinesA],y
    ldy #16
    sta [LinesA],y
    stz PlaceA
    rts

    ;; The region has lines.
    HasLines:
    lda RegionAData
    sta LinesA
    lda RegionAData + 2
    sta LinesA + 2
    lda #REGION_LINES
    sta PlaceA
    rts
.endproc

;; The same for the second region.
;; Out: LinesB = the address, PlaceB = the offset of the first line
.proc PlaceLinesB
    lda #REGION_RECTANGLE_SIZE
    cmp [RegionBData]
    bne HasLines
    lda Spans
    sta LinesB
    lda Spans + 2
    sta LinesB + 2
    ldy #REGION_TOP
    lda [RegionBData],y
    ldy #18
    sta [LinesB],y
    ldy #REGION_LEFT
    lda [RegionBData],y
    ldy #20
    sta [LinesB],y
    ldy #28
    sta [LinesB],y
    ldy #REGION_BOTTOM
    lda [RegionBData],y
    ldy #26
    sta [LinesB],y
    ldy #REGION_RIGHT
    lda [RegionBData],y
    ldy #22
    sta [LinesB],y
    ldy #30
    sta [LinesB],y
    lda #REGION_END
    ldy #24
    sta [LinesB],y
    ldy #32
    sta [LinesB],y
    ldy #34
    sta [LinesB],y
    lda #18
    sta PlaceB
    rts

    ;; The region has lines.
    HasLines:
    lda RegionBData
    sta LinesB
    lda RegionBData + 2
    sta LinesB + 2
    lda #REGION_LINES
    sta PlaceB
    rts
.endproc

;; The columns that both lines of spans have.
.proc SectSpans
    stz InsideA
    stz InsideB
    bra JoinSpans::Start
.endproc

;; The columns of the first line that the second one does not have.
.proc SubtractSpans
    stz InsideA
    lda #$FFFF
    bra JoinSpans::HaveInsideB
.endproc

;; The columns that one of the lines has.
.proc JoinSpans
    lda #$FFFF
    sta InsideA

    ;; Which side of an edge counts for the first line.
    HaveInsideB:
    sta InsideB

    ;; The first columns.
    Start:
    ldy SourcePlace
    lda [Source],y
    sta ColumnA
    iny
    iny
    sty SourcePlace
    ldy SecondPlace
    lda [Spans],y
    sta ColumnB
    iny
    iny
    sty SecondPlace

    ;; The smaller column is next.
    NextColumn:
    lda ColumnB
    cmp ColumnA
    bmi FromB
    bne FromA
    cmp #REGION_END
    beq Finish
    lda InsideA
    cmp InsideB
    bne SkipBoth
    lda ColumnA
    ldy TargetPlace
    sta [Spans],y
    iny
    iny
    sty TargetPlace

    ;; Both lines change here.
    SkipBoth:
    ldy SourcePlace
    lda [Source],y
    sta ColumnA
    iny
    iny
    sty SourcePlace
    lda InsideA
    eor #$FFFF
    sta InsideA
    ldy SecondPlace
    lda [Spans],y
    sta ColumnB
    iny
    iny
    sty SecondPlace
    lda InsideB
    eor #$FFFF
    sta InsideB
    bra NextColumn

    ;; The first line changes: that counts when the second one's side does.
    FromA:
    lda InsideB
    beq SkipA
    lda ColumnA
    ldy TargetPlace
    sta [Spans],y
    iny
    iny
    sty TargetPlace

    ;; The next column of the first line.
    SkipA:
    ldy SourcePlace
    lda [Source],y
    sta ColumnA
    iny
    iny
    sty SourcePlace
    lda InsideA
    eor #$FFFF
    sta InsideA
    bra NextColumn

    ;; The second line changes.
    FromB:
    lda InsideA
    beq SkipB
    lda ColumnB
    ldy TargetPlace
    sta [Spans],y
    iny
    iny
    sty TargetPlace

    ;; The next column of the second line.
    SkipB:
    ldy SecondPlace
    lda [Spans],y
    sta ColumnB
    iny
    iny
    sty SecondPlace
    lda InsideB
    eor #$FFFF
    sta InsideB
    jmp NextColumn

    ;; Ends the line.
    Finish:
    lda #REGION_END
    ldy TargetPlace
    sta [Spans],y
    iny
    iny
    iny
    iny
    sty TargetPlace
    rts
.endproc

;; Takes <InsetBy> columns from both ends of each span, or adds them for a negative one.
;;
;; A bug of Apple's in ROM 00 and ROM 01: for a span that now meets the last one, its start becomes the end of the last
;; one, not its end.
.proc InsetSpans
    lda InsetBy
    bmi Widen

    ;; A span that has columns left stays.
    NextSpan:
    ldy SourcePlace
    lda [Source],y
    sta Work
    cmp #REGION_END
    beq Finish
    iny
    iny
    lda [Source],y
    iny
    iny
    sty SourcePlace
    sec
    sbc InsetBy
    sta Work + 2
    lda Work
    clc
    adc InsetBy
    sta Work
    cmp Work + 2
    bpl NextSpan
    ldy TargetPlace
    sta [Spans],y
    iny
    iny
    lda Work + 2
    sta [Spans],y
    iny
    iny
    sty TargetPlace
    bra NextSpan

    ;; Keeps the place.
    SetPlace:
    sty SourcePlace

    ;; Ends the line.
    Finish:
    ldy TargetPlace
    lda #REGION_END
    sta [Spans],y
    iny
    iny
    sty TargetPlace
    rts

    ;; Adds columns.
    Widen:
    lda #LOWEST_COORDINATE

    ;; A span. The last one may reach it now.
    NextWider:
    sta LastEnd
    ldy SourcePlace
    lda [Source],y
    iny
    iny
    sta Work
    cmp #REGION_END
    beq SetPlace
    lda [Source],y
    iny
    iny
    sty SourcePlace
    ldy TargetPlace
    sec
    sbc InsetBy
    sta Work + 2
    lda Work
    clc
    adc InsetBy
    cmp LastEnd
.if ROM_VERSION = 3
    beq Meets
.endif
    bpl IsApart
.if ROM_VERSION = 3

    ;; It meets or overlaps the last one, and only moves its end.
    Meets:
.endif
    dey
    dey
.if ROM_VERSION = 3
    bra WriteWiderEnd
.else
    bra WriteEnd
.endif

    ;; It is a span of its own.
    IsApart:
    sta [Spans],y
    iny
    iny
.if ROM_VERSION = 3

    ;; Writes its end, or the new end of the last one.
    WriteWiderEnd:
    lda Work + 2
.else
    lda Work + 2

    ;; Writes its end, or the start of a span that meets the last one.
    WriteEnd:
.endif
    sta [Spans],y
    iny
    iny
    sty TargetPlace
    bra NextWider
.endproc

;; The columns that only one of the lines has.
;; In: Source = the first line, SecondPlace = the second one, TargetPlace = the result
.proc ExclusiveOrSpans
.if ROM_VERSION = 3
    ; X has the place for the next column of the result.
    ldx TargetPlace
    ldy SecondPlace

    ;; The smaller column is next.
    NextColumn:
    lda [Spans],y
    ldy SourcePlace
    cmp [Source],y
    bmi FromB
    bne FromA

    ;; Both change here, which leaves nothing.
    Same:
    ldy SourcePlace
    iny
    iny
    sty SourcePlace
    ldy SecondPlace
    iny
    iny
    sty SecondPlace
    cmp #REGION_END
    bne NextColumn
    txy
    sta [Spans],y
    rts

    ;; The second line's.
    FromB:
    txy
    sta [Spans],y
    inx
    inx
    ldy SecondPlace
    iny
    iny
    sty SecondPlace
    lda [Spans],y
    ldy SourcePlace
    cmp [Source],y
    bmi FromB
    bne FromA
    bra Same

    ;; The first line's.
    FromA:
    lda [Source],y
    iny
    iny
    sty SourcePlace
    txy
    sta [Spans],y
    inx
    inx
    ldy SecondPlace
    lda [Spans],y
    ldy SourcePlace
    cmp [Source],y
    bmi FromB
    bne FromA
    bra Same
.else
    ldy SourcePlace
    lda [Source],y
    sta ColumnA
    iny
    iny
    sty SourcePlace
    ldy SecondPlace
    lda [Spans],y
    sta ColumnB
    iny
    iny
    sty SecondPlace

    ;; The smaller column is next.
    NextColumn:
    ldy TargetPlace
    lda ColumnB
    cmp ColumnA
    beq Same
    bpl FromA
    sta [Spans],y
    iny
    iny
    sty TargetPlace
    ldy SecondPlace
    lda [Spans],y
    sta ColumnB
    iny
    iny
    sty SecondPlace
    bra NextColumn

    ;; The first line's.
    FromA:
    lda ColumnA
    sta [Spans],y
    iny
    iny
    sty TargetPlace
    ldy SourcePlace
    lda [Source],y
    sta ColumnA
    iny
    iny
    sty SourcePlace
    bra NextColumn

    ;; Both change here, which leaves nothing.
    Same:
    cmp #REGION_END
    bne ExclusiveOrSpans
    sta [Spans],y
    iny
    iny
    sty TargetPlace
    rts
.endif
.endproc

;; Makes a list of points from the first and the second region, or from the first one for <InsetRgn>, through
;; <CombineRegionsVector>.
;; In: X = the columns of an inset, RegionOperation = the operation, PointCount = the size for the list
;; Out: A = the error, carry = set for an error
.proc CombineRegions
    stx InsetBy
    stz PointsHandle
    stz PointsHandle + 2
.if ROM_VERSION = 3
    ;; Locks the memory for the spans, which may have been purged.
    LockSpans:
    ldx #RegionWorkHandle
    jsr LockRegion
    cmp #0
    bne HaveSpans
    cpx #0
    bne HaveSpans
    ldx #RegionWorkHandle
    lda <2,x
    pha
    lda <0,x
    pha
    ldx #TOOL_RESTORE_HANDLE
    jsl ToolDispatcher
    bcc LockSpans
    sec
.else
    ldx #SpansHandle
    lda #SPANS + 5 * SPAN_SIZE + 4
    jsr NewRegionMemory
    bcc HaveSpans
.endif
    rtl

    ;; Has the memory for the spans.
    HaveSpans:
    sta Spans
    stx Spans + 2
    lda PointCount
    ldx #PointsHandle
    jsr NewRegionMemory
    bcc HavePoints
    brl CombineResult::Failed

    ;; Has the memory for the points.
    HavePoints:
    sta Points
    stx Points + 2
    ldy #POINTS_USED
    lda #4
    sta [Points],y
    jsr PlaceLinesA
    jsr PlaceLinesB
    sec
    lda PointCount
    sbc #4
    and #$FFF8
    clc
    adc #4
    sta PointLimit
    ldy #4
    sty PointPlace
    ldy #SPANS
    lda #REGION_END
    sta [Spans],y
    sty SpansA
    ldy #SPANS + SPAN_SIZE
    sta [Spans],y
    sty SpansB
    ldy #SPANS + 2 * SPAN_SIZE
    sta [Spans],y
    sty SpansResult
    ldy #SPANS + 3 * SPAN_SIZE
    sty SpansFree
    ldy #SPANS + 4 * SPAN_SIZE
    sty SpansChanged
    lda Spans
    sta Source
    lda Spans + 2
    sta Source + 2
    ldy PlaceA
    lda [LinesA],y
    sta NextLineA
    iny
    iny
    sty PlaceA
    ldy PlaceB
    lda [LinesB],y
    sta NextLineB
    iny
    iny
    sty PlaceB
    lda RegionOperation
    cmp #REGION_INSET
    bne NextLine
    lda #REGION_END
    sta NextLineB

    ;; The next line where one of the regions changes.
    NextLine:
    lda NextLineA
    cmp NextLineB
    beq SameLine
    bpl StepB
    jsr StepA
    bra Combine

    ;; The first region changes: its new spans for the line.
    StepA:
    lda NextLineA
    sta ThisLine
    lda LinesA
    sta Source
    lda LinesA + 2
    sta Source + 2
    ldy PlaceA
    sty SourcePlace
    ldy SpansA
    sty SecondPlace
    ldy SpansFree
    sty TargetPlace
    jsr ExclusiveOrSpans
    lda Spans
    sta Source
    lda Spans + 2
    sta Source + 2
    ldy SourcePlace
    lda [LinesA],y
    sta NextLineA
    iny
    iny
    sty PlaceA
    ldx SpansFree
    lda SpansA
    stx SpansA
    sta SpansFree
    rts

    ;; Both regions are at their end.
    GoFinish:
    jmp CombineResult::Finish

    ;; Both change on the line.
    SameLine:
    cmp #REGION_END
    beq GoFinish
    jsr StepA

    ;; The second region changes.
    StepB:
    lda NextLineB
    sta ThisLine
    lda LinesB
    sta Source
    lda LinesB + 2
    sta Source + 2
    lda PlaceB
    sta SourcePlace
    lda SpansB
    sta SecondPlace
    lda SpansFree
    sta TargetPlace
    jsr ExclusiveOrSpans
    lda Spans
    sta Source
    lda Spans + 2
    sta Source + 2
    ldy SourcePlace
    lda [LinesB],y
    sta NextLineB
    iny
    iny
    sty PlaceB
    ldx SpansFree
    lda SpansB
    stx SpansB
    sta SpansFree

    ;; Combines the spans.
    Combine:
    lda SpansA
    sta SourcePlace
    lda SpansB
    sta SecondPlace
    lda SpansFree
    sta TargetPlace
    ldx RegionOperation
    jsr (RegionOperations,x)
    bra CombineResult
.endproc

;; The routine for the spans of each operation.
RegionOperations:
    .word SectSpans, SubtractSpans, JoinSpans, ExclusiveOrSpans, InsetSpans

;; The rest of <CombineRegions>: adds the points where the result changes against the line before.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the way out for an error calls code that ends with rtl, which takes a byte of
;; the error for the bank. So an error does not come back.
;; Out: A = the error, carry = set for an error
.proc CombineResult
    lda SpansFree
    sta SourcePlace
    lda SpansResult
    sta SecondPlace
    ldy SpansChanged
    sty TargetPlace
    jsr ExclusiveOrSpans
    ldx SpansFree
    lda SpansResult
    stx SpansResult
    sta SpansFree
    ldy SpansChanged
    sty SourcePlace
    ldy PointPlace
    bra CheckRoom

    ;; Adds both ends of a changed span.
    NextSpan:
    lda [Spans],y
    sta Work
    iny
    iny
    lda [Spans],y
    sta Work + 2
    iny
    iny
    sty SourcePlace
    ldy PointPlace
    lda ThisLine
    sta [Points],y
    iny
    iny
    lda Work
    sta [Points],y
    iny
    iny
    lda ThisLine
    sta [Points],y
    iny
    iny
    lda Work + 2
    sta [Points],y
    iny
    iny
    sty PointPlace

    ;; Is there room for two points?
    CheckRoom:
    cpy PointLimit
    bcc HaveRoom
    lda PointLimit
    clc
    adc #256
    sta PointLimit
    ldx #PointsHandle
    jsr SizeRegion
    bcs Failed
    sta Points
    stx Points + 2

    ;; Has all changed spans?
    HaveRoom:
    ldy SourcePlace
    lda [Spans],y
    cmp #REGION_END
    bne NextSpan
    jmp CombineRegions::NextLine

    ;; Gives the error.
    Failed:
    pha
.if ROM_VERSION = 3
    ldx #RegionWorkHandle
    jsr UnlockRegion
.else
    jsr DropSpans
.endif
    pla
    sec
    rtl

    ;; Has all lines: sets how many points there are.
    Finish:
    ldy #POINTS_USED
    lda PointPlace
    sta [Points],y
    lsr a
    lsr a
    dec a
    sta PointCount

    ;; Lets go of the memory for the spans. ROM 00 and ROM 01 dispose of it, and ROM 03 keeps it for the next time.
    DropSpans:
.if ROM_VERSION = 3
    ldx #RegionWorkHandle
    jsr UnlockRegion
    clc
.else
    ldx #SpansHandle
    jsr UnlockRegion
    lda SpansHandle + 2
    pha
    lda SpansHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
.endif
    rtl
.endproc

;; Whether the first region has pixels.
;; Out: negative = set when it has
.proc HasAreaA
    ldy #REGION_LEFT
    lda [RegionAData],y
    ldy #REGION_RIGHT
    cmp [RegionAData],y
    bpl Done
    ldy #REGION_TOP
    lda [RegionAData],y
    ldy #REGION_BOTTOM
    cmp [RegionAData],y

    ;; Returns.
    Done:
    rts
.endproc

;; Whether the second region has pixels.
;; Out: negative = set when it has
.proc HasAreaB
    ldy #REGION_LEFT
    lda [RegionBData],y
    ldy #REGION_RIGHT
    cmp [RegionBData],y
    bpl Done
    ldy #REGION_TOP
    lda [RegionBData],y
    ldy #REGION_BOTTOM
    cmp [RegionBData],y

    ;; Returns.
    Done:
    rts
.endproc

;; Finds the rectangle that the rectangles of the first and the second region share.
;; Out: OuterTop, OuterLeft, OuterBottom, OuterRight = the rectangle
.proc SectBounds
    ldy #REGION_TOP
    lda [RegionAData],y
    cmp [RegionBData],y
    bpl HaveTop
    lda [RegionBData],y

    ;; The top.
    HaveTop:
    sta OuterTop
    ldy #REGION_BOTTOM
    lda [RegionBData],y
    cmp [RegionAData],y
    bmi HaveBottom
    lda [RegionAData],y

    ;; The line below.
    HaveBottom:
    sta OuterBottom
    ldy #REGION_RIGHT
    lda [RegionBData],y
    cmp [RegionAData],y
    bmi HaveRight
    lda [RegionAData],y

    ;; The column right of it.
    HaveRight:
    sta OuterRight
    ldy #REGION_LEFT
    lda [RegionAData],y
    cmp [RegionBData],y
    bpl HaveLeft
    lda [RegionBData],y

    ;; The left edge.
    HaveLeft:
    sta OuterLeft
    rts
.endproc

;; SectRgn: finds the pixels that two regions share.
;; Out: A = 0 or the error, carry = set for an error
.proc SectRgn
    StartQuickDrawCall 12
    lda #REGION_SECT
    jmp OperateOnRegions
.endproc

;; UnionRgn: finds the pixels that one of two regions has.
;; Out: A = 0 or the error, carry = set for an error
.proc UnionRgn
    StartQuickDrawCall 12
    lda #REGION_UNION
    jmp OperateOnRegions
.endproc

;; DiffRgn: finds the pixels of a region that another one does not have.
;; Out: A = 0 or the error, carry = set for an error
.proc DiffRgn
    StartQuickDrawCall 12
    lda #REGION_DIFF
    jmp OperateOnRegions
.endproc

;; XorRgn: finds the pixels that only one of two regions has.
;; Out: A = 0 or the error, carry = set for an error
.proc XorRgn
    StartQuickDrawCall 12
    lda #REGION_XOR
    jmp OperateOnRegions
.endproc

;; Finds the result of an operation on two regions.
;; In: A = the operation
;; Out: A = 0 or the error, carry = set for an error
.proc OperateOnRegions
    ;; The handle of the region for the result.
    Result = $09

    ;; The handle of the second region.
    Second = $0D

    ;; The handle of the first region.
    First = $11

    ;; The operation.
    Operation = $BA

    sta Operation
    pha

    ; The space for the answer and the words that are pushed move the parameters.
    lda First + 2 + 2,s
    pha
    lda First + 4,s
    pha
    lda Second + 2 + 6,s
    pha
    lda Second + 8,s
    pha
    ldx #TOOL_EQUAL_RGN
    jsl ToolDispatcher
    pla
    beq Differ

    ; The same regions: a union and a cut are the region, and the others are empty.
    lda Operation
    and #2
    bne MakeEmpty

    ;; The result is the first region.
    CopyFirst:
    lda First + 2,s
    pha
    lda First + 2,s
    pha
    lda Result + 2 + 4,s
    pha
    lda Result + 6,s
    pha
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    bcs Failed
    jsr UnlockBothRegions
    jmp ReturnBusy12::PullPage

    ;; The result is empty.
    MakeEmpty:
    lda Result + 2,s
    pha
    lda Result + 2,s
    pha
    ldx #TOOL_SET_EMPTY_RGN
    jsl ToolDispatcher
    bcs Failed
    jsr UnlockBothRegions
    jmp ReturnBusy12::PullPage

    ;; Gives the error.
    Failed:
    pha
    jsr UnlockBothRegions
    plx
    jmp ReturnBusy12::PullPageWithError

    ;; The two are not the same.
    Differ:
    lda First,s
    sta RegionA
    lda First + 2,s
    sta RegionA + 2
    LockA
    lda Second,s
    sta RegionB
    lda Second + 2,s
    sta RegionB + 2
    LockB
    lda #REGION_DIFF
    cmp Operation
    bcc MayBeEmpty
    bne NotUnion
    jsr HasAreaB
    bpl CopyFirst

    ;; The rectangle that both share.
    NotUnion:
    jsr SectBounds
    lda OuterLeft
    cmp OuterRight
    bpl Apart
    lda OuterTop
    cmp OuterBottom
    bmi Overlap

    ;; They share nothing.
    Apart:
    lda Operation
    beq MakeEmpty

    ;; A difference has the first region.
    GoCopyFirst:
    jmp CopyFirst

    ;; They share a rectangle.
    Overlap:
    lda Operation
    bne Combine

    ; Two rectangles share a rectangle.
    lda #REGION_RECTANGLE_SIZE
    cmp [RegionAData]
    bne Combine
    cmp [RegionBData]
    bne Combine
    lda Result + 2,s
    pha
    lda Result + 2,s
    pha
    clc
    lda #0
    pha
    tdc
    adc #OuterTop
    pha
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    bcs RectangleFailed
    jsr UnlockBothRegions
    jmp ReturnBusy12::PullPage

    ;; Gives the error.
    RectangleFailed:
    pha
    jsr UnlockBothRegions
    plx
    jmp ReturnBusy12::PullPageWithError

    ;; A union, or an exclusive or, with an empty region is the other one.
    MayBeEmpty:
    jsr HasAreaB
    bmi SecondHasArea
    brl CopyFirst

    ;; The second one is not empty.
    SecondHasArea:
    jsr HasAreaA
    bmi Combine
    lda Second + 2,s
    pha
    lda Second + 2,s
    pha
    lda Result + 2 + 4,s
    pha
    lda Result + 6,s
    pha
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    bcs CopyFailed
    jsr UnlockBothRegions
    jmp ReturnBusy12::PullPage

    ;; Gives the error.
    CopyFailed:
    pha
    jsr UnlockBothRegions
    plx
    jmp ReturnBusy12::PullPageWithError

    ;; Makes points from both regions.
    Combine:
    ; Each word of the regions gives a list of twice their size.
    clc
    lda [RegionAData]
    adc [RegionBData]
    asl a
    sta PointCount
    ldx #0
    jsl CombineRegionsVector
    bcs CombineFailed
    lda Result,s
    sta RegionA
    lda Result + 2,s
    sta RegionA + 2
    LockA
    jsl PointsToRegionVector
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcs DisposeFailed
    jsr UnlockBothRegions
    jmp ReturnBusy12::PullPage

    ;; Gives the error.
    DisposeFailed:
    pha
    jsr UnlockBothRegions
    plx
    jmp ReturnBusy12::PullPageWithError

    ;; Gives the error.
    CombineFailed:
    pha
.if ROM_VERSION = 3
    ldx #TOOL_SYS_BEEP
    jsl ToolDispatcher
    ldx #TOOL_SYS_BEEP
    jsl ToolDispatcher
.endif
    lda PointsHandle
    ora PointsHandle + 2
    beq Unlock
    ldx #PointsHandle
    jsr UnlockRegion
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Unlocks the regions.
    Unlock:
    jsr UnlockBothRegions
    plx
    jmp ReturnBusy12::PullPageWithError
.endproc

;; Unlocks the first and the second region.
.proc UnlockBothRegions
    ldx #RegionA
    jsr UnlockRegion
    ldx #RegionB
    jsr UnlockRegion
    rts
.endproc

;; InsetRgn: moves the sides of a region inward, or outward for negative distances.
;; Out: A = 0 or the error, carry = set for an error
.proc InsetRgn
    ;; The distance down and up.
    Down = $09

    ;; The distance to the right and to the left.
    Across = $0B

    ;; The handle of the region.
    Region = $0D

    ;; The distance down and up.
    DownBy = $B6

    ;; The distance to the right and to the left.
    AcrossBy = $B8

.if ROM_VERSION = 0
    ; A bug of Apple's: <StartCall> is missing, so the system is not busy meanwhile, and nothing checks that QuickDraw
    ; II has started.
    phd
    tcd
.else
    jsr StartCall
.endif
    lda Region,s
    sta RegionA
    lda Region + 2,s
    sta RegionA + 2
    ldx #RegionA
    jsr LockRegion
    sta RegionAData
    stx RegionAData + 2
    lda [RegionAData]
    cmp #REGION_RECTANGLE_SIZE
    bne HasLines
    lda Across,s
    sta AcrossBy
    lda Down,s
    sta DownBy

    ; A rectangle's sides move.
    ldy #REGION_TOP
    lda [RegionAData],y
    clc
    adc DownBy
    sta [RegionAData],y
    ldy #REGION_LEFT
    lda [RegionAData],y
    clc
    adc AcrossBy
    sta [RegionAData],y
    ldy #REGION_BOTTOM
    lda [RegionAData],y
    sec
    sbc DownBy
    sta [RegionAData],y
    ldy #REGION_RIGHT
    lda [RegionAData],y
    sec
    sbc AcrossBy
    sta [RegionAData],y

    ;; Unlocks the region.
    Finish:
    ldx #RegionA
    jsr UnlockRegion
.if ROM_VERSION = 0
    jmp Return8::PullPage
.else
    jmp ReturnBusy8::PullPage
.endif

    ;; Gives the error. Nothing comes here.
    Failed:
    pha
    ldx #RegionA
    jsr UnlockRegion
    plx
.if ROM_VERSION = 0
    jmp Return8::PullPageWithError
.else
    jmp ReturnBusy8::PullPageWithError
.endif

    ;; Moves the sides across, and with the lines and columns exchanged down.
    HasLines:
    lda Across,s
    tax
    jsr InsetAndTurn
    lda Down,s
    tax
    jsr InsetAndTurn
    bra Finish
.endproc

;; Moves the left and right sides of the first region, and exchanges its lines and columns.
;; In: X = the distance
.proc InsetAndTurn
    ;; The operation.
    Operation = $BA

    ;; The offset after the last point.
    PointsEnd = $C4

    lda RegionA
    sta RegionB
    lda RegionA + 2
    sta RegionB + 2
    lda RegionAData
    sta RegionBData
    lda RegionAData + 2
    sta RegionBData + 2
    lda [RegionAData]
    asl a
    sta PointCount
    lda #REGION_INSET
    sta Operation
    jsl CombineRegionsVector
    bcs CombineFailed
    ldy #POINTS_USED
    lda [Points],y
    sta PointsEnd
    cmp #POINTS_FIRST + 1
    bpl HasPoints

    ;; Nothing is left.
    IsEmpty:
    ldx #PointsHandle
    jsr UnlockRegion
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcs DisposeFailed
    lda RegionA + 2
    pha
    lda RegionA
    pha
    ldx #TOOL_SET_EMPTY_RGN
    jsl ToolDispatcher
    bcs DisposeFailed

    ;; The region is done: leaves out the second turn.
    GoFinish:
    plx
    brl InsetRgn::Finish

    ;; Gives the error, and ends the call.
    DisposeFailed:
    tax
    ply
.if ROM_VERSION = 0
    jmp Return8::PullPageWithError
.else
    jmp ReturnBusy8::PullPageWithError
.endif

    ;; Exchanges the lines and columns.
    HasPoints:
    ldy #POINTS_FIRST

    ;; Exchanges a point's.
    NextPoint:
    lda [Points],y
    pha
    iny
    iny
    lda [Points],y
    tax
    pla
    sta [Points],y
    txa
    dey
    dey
    sta [Points],y
    iny
    iny
    iny
    iny
    cpy PointsEnd
    bne NextPoint
    tya
    lsr a
    lsr a
    dec a
    sta PointCount
    jsl SortPointsVector
    jsl PointsToRegionVector
    bcs RegionFailed
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcs LastFailed
    rts

    ;; Gives the error, and ends the call.
    CombineFailed:
    pha
    ldx #RegionA
    jsr UnlockRegion
    lda PointsHandle
    ora PointsHandle + 2
    beq GiveError
    lda PointsHandle + 2
    pha
    lda PointsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; The error is on the stack.
    GiveError:
    plx
    ply
.if ROM_VERSION = 0
    jmp Return8::PullPageWithError
.else
    jmp ReturnBusy8::PullPageWithError
.endif

    ;; Gives the error, and ends the call.
    RegionFailed:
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
    ply
.if ROM_VERSION = 0
    jmp Return8::PullPageWithError
.else
    jmp ReturnBusy8::PullPageWithError
.endif

    ;; Gives the error, and ends the call.
    LastFailed:
    tax
    ply
.if ROM_VERSION = 0
    jmp Return8::PullPageWithError
.else
    jmp ReturnBusy8::PullPageWithError
.endif
.endproc

;; OffsetRgn: moves a region.
;; Out: A = 0, carry = clear
.proc OffsetRgn
    ;; The distance down.
    Down = $09

    ;; The distance to the right.
    Across = $0B

    ;; The handle of the region.
    Region = $0D

    ;; The distance down.
    DownBy = $B6

    ;; The distance to the right.
    AcrossBy = $B8

.if ROM_VERSION = 0
    ; A bug of Apple's: <StartCall> is missing, so the system is not busy meanwhile, and nothing checks that QuickDraw
    ; II has started.
    phd
    tcd
.else
    jsr StartCall
.endif
    lda Region,s
    sta RegionA
    lda Region + 2,s
    sta RegionA + 2
    lda Across,s
    sta AcrossBy
    lda Down,s
    sta DownBy
    ldx #RegionA
    jsr LockRegion
    sta RegionAData
    stx RegionAData + 2
    ldy #REGION_TOP
    lda [RegionAData],y
    clc
    adc DownBy
    sta [RegionAData],y
    ldy #REGION_LEFT
    lda [RegionAData],y
    clc
    adc AcrossBy
    sta [RegionAData],y
    ldy #REGION_BOTTOM
    lda [RegionAData],y
    clc
    adc DownBy
    sta [RegionAData],y
    ldy #REGION_RIGHT
    lda [RegionAData],y
    clc
    adc AcrossBy
    sta [RegionAData],y
    lda #REGION_RECTANGLE_SIZE
    cmp [RegionAData]
    beq Finish
    tay
    lda [RegionAData],y

    ;; Moves a line's number.
    NextLine:
    clc
    adc DownBy
    sta [RegionAData],y
    iny
    iny
    lda [RegionAData],y

    ;; Moves both ends of a span.
    NextSpan:
    clc
    adc AcrossBy
    sta [RegionAData],y
    iny
    iny
    lda [RegionAData],y
    clc
    adc AcrossBy
    sta [RegionAData],y
    iny
    iny
    lda [RegionAData],y
    cmp #REGION_END
    bne NextSpan
    iny
    iny
    lda [RegionAData],y
    cmp #REGION_END
    bne NextLine

    ;; Unlocks the region.
    Finish:
    ldx #RegionA
    jsr UnlockRegion
.if ROM_VERSION = 0
    jmp Return8::PullPage
.else
    jmp ReturnBusy8::PullPage
.endif
.endproc
