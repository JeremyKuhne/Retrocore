; retrocore: style=strict
;; Points and rectangles against regions, and the open region's points ($523B-$5603).

;; PtInRgn: whether a region has a pixel.
;; Out: A = 0, carry = clear
.proc PtInRgn
    ;; The handle of the region.
    Region = $09

    ;; The address of the point.
    Point = $0D

    ;; 1 when the region has it, or 0. ROM 03 gives $FFFF.
    IsInside = $11

    ;; The handle of the region.
    TestedRegion = $BC

    ;; The address of the region.
    TestedLines = $C0

    ;; The line of the point.
    PointLine = $D6

    ;; The column of the point.
    PointColumn = $D8

    StartQuickDrawCall 8
.if ROM_VERSION = 3
    ; X counts the columns up to the point.
    lda #0
    tax
    sta IsInside,s
    lda Point,s
    sta Work
    lda Point + 2,s
    sta Work + 2
    ldy #2
    lda [Work]
    sta PointLine
    lda [Work],y
    sta PointColumn
    lda Region + 2,s
    sta Work + 2
    lda Region,s
    sta Work
    lda [Work],y
    sta TestedLines + 2
    lda [Work]
    sta TestedLines
    lda PointLine
    cmp [TestedLines],y
    bmi Finish
    ldy #REGION_BOTTOM
    cmp [TestedLines],y
    bpl Finish
    lda PointColumn
    ldy #REGION_LEFT
    cmp [TestedLines],y
    bmi Finish
    ldy #REGION_RIGHT
    cmp [TestedLines],y
    bpl Finish
    lda #REGION_RECTANGLE_SIZE
    cmp [TestedLines]
    beq Inside

    ;; A line of the region: ends after the point's line.
    NextLine:
    iny
    iny
    lda PointLine
    cmp [TestedLines],y
    bmi HaveCount
    lda PointColumn

    ;; Counts each column up to the point's.
    NextColumn:
    iny
    iny
    cmp [TestedLines],y
    bmi SkipLine
    inx
    bra NextColumn

    ;; Skips the others of the line.
    SkipLine:
    lda [TestedLines],y
    cmp #REGION_END
    beq NextLine
    iny
    iny
    bra SkipLine

    ;; An odd count says that the point is inside.
    HaveCount:
    txa
    lsr a
    bcc Finish

    ;; The region has the point.
    Inside:
    lda #$FFFF
    sta IsInside,s

    ;; Ends the call.
    Finish:
.else
    lda Point,s
    sta Work
    lda Point + 2,s
    sta Work + 2
    lda [Work]
    tax
    ldy #2
    lda [Work],y
    sta PointColumn
    stx PointLine
    lda #0
    sta IsInside,s
    lda Region,s
    sta TestedRegion
    lda Region + 2,s
    sta TestedRegion + 2
    ldx #TestedRegion
    jsr LockRegion
    sta TestedLines
    stx TestedLines + 2
    ldy #REGION_TOP
    lda PointLine
    cmp [TestedLines],y
    bmi Finish
    ldy #REGION_BOTTOM
    cmp [TestedLines],y
    bpl Finish
    lda PointColumn
    ldy #REGION_LEFT
    cmp [TestedLines],y
    bmi Finish
    ldy #REGION_RIGHT
    cmp [TestedLines],y
    bpl Finish
    lda #REGION_RECTANGLE_SIZE
    cmp [TestedLines]
    bne NextLine
    lda #$FFFF
    sta IsInside,s
    bra Finish

    ;; A line of the region: ends after the point's line.
    NextLine:
    iny
    iny
    lda PointLine
    cmp [TestedLines],y
    bmi Finish

    ;; Each column up to the point's changes the answer.
    NextColumn:
    iny
    iny
    lda [TestedLines],y
    cmp #REGION_END
    beq NextLine
    cmp PointColumn
    bmi Change
    bne NextColumn

    ;; The answer changes.
    Change:
    lda IsInside,s
    eor #$FFFF
    sta IsInside,s
    bra NextColumn

    ;; Makes the answer 0 or 1.
    Finish:
    lda IsInside,s
    eor #$FFFF
    inc a
    sta IsInside,s
    ldx #TestedRegion
    jsr UnlockRegion
.endif
    jmp ReturnBusy8::PullPage
.endproc

;; RectInRgn: whether a region and a rectangle share pixels.
;;
;; A bug of Apple's: the end takes the error from X, and the Memory Manager's is in A.
;; Out: A = 0 or the error, carry = set for an error
.proc RectInRgn
    ;; The handle of the region.
    Region = $09

    ;; The address of the rectangle.
    Rectangle = $0D

    ;; 1 when they do, or 0.
    IsShared = $11

    ;; The handle of a bit for each column of the shared part, or 0.
    BitsHandle = $BC

    ;; The address of the bits. A bit is 1 where the region changes on the line.
    ColumnBits = $C0

    ;; The bytes of the bits.
    BitsSize = $C4

    ;; Not 0 when the region has the pixels at the left side of the part, or on the way down to its top those at its
    ;; right side.
    InsideLeft = $C6

    StartQuickDrawCall 8
    lda #0
    sta IsShared,s
    sta BitsHandle
    sta BitsHandle + 2
    lda Region,s
    sta RegionA
    lda Region + 2,s
    sta RegionA + 2
    ldx #RegionA
    jsr LockRegion
    sta RegionAData
    stx RegionAData + 2
    lda Rectangle,s
    sec

    ; A rectangle has no size before it: goes two bytes back, so that both look like regions.
    sbc #REGION_TOP
    sta RegionBData
    lda Rectangle + 2,s
    sbc #0
    sta RegionBData + 2
    jsr SectBounds
    lda OuterTop
    cmp OuterBottom
    bpl GoApart
    lda OuterLeft
    cmp OuterRight
    bpl GoApart
    lda [RegionAData]
    cmp #REGION_RECTANGLE_SIZE
    bne HasLines
    brl FinishRectInRgn::Shared

    ;; They share nothing.
    GoApart:
    brl FinishRectInRgn::Finish

    ;; Makes room for the bits.
    HasLines:
    sec
    lda OuterRight
    sbc OuterLeft
    clc
    adc #15
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta BitsSize
    ldx #BitsHandle
    jsr NewRegionMemory
    bcc HaveMemory
    pha
    ldx #RegionA
    jsr UnlockRegion
    plx
    jmp ReturnBusy8::PullPageWithError

    ;; Clears the bits.
    HaveMemory:
    sta ColumnBits
    stx ColumnBits + 2
    ldy BitsSize
    dey
    dey
    lda #0

    ;; Clears a word.
    NextWord:
    sta [ColumnBits],y
    dey
    dey
    bpl NextWord
    stz InsideLeft
    ldy #REGION_LINES

    ;; The region's lines up to the top of the shared part.
    LinesAbove:
    lda OuterTop
    cmp [RegionAData],y
    bmi FinishRectInRgn
    iny
    iny

    ;; A column of the region: changes its bit.
    NextColumn:
    lda [RegionAData],y
    iny
    iny
    cmp #REGION_END
    beq LinesAbove
    cmp OuterRight
    bpl NextColumn
.if ROM_VERSION = 0

    ; A bug of Apple's: the column is lost here, so what follows works with <InsideLeft>.
.else
    pha
.endif
    lda InsideLeft
    eor #$FFFF
    sta InsideLeft
.if ROM_VERSION != 0
    pla
.endif
    cmp OuterLeft
    bmi NextColumn
    phy
    sec
    sbc OuterLeft
    sta Work
    and #15
    asl a
    tax
.if ROM_VERSION = 0
    ; A bug of Apple's: this reads the program's data bank, not the ROM's.
    lda a:ColumnBit,x
.else
    lda l:FIRMWARE_BANK + ColumnBit,x
.endif
    sta Work + 2
    lda Work
    lsr a
    lsr a
    lsr a
    and #$FFFE
    tay
    lda [ColumnBits],y
    eor Work + 2
    sta [ColumnBits],y
    ply
    bra NextColumn
.endproc

;; The bit of a column in a word: bit 15 for the leftmost one.
ColumnBit:
    .byte $00, $80, $00, $40, $00, $20, $00, $10
    .byte $00, $08, $00, $04, $00, $02, $00, $01
    .byte $80, $00, $40, $00, $20, $00, $10, $00
    .byte $08, $00, $04, $00, $02, $00, $01, $00

;; The rest of <RectInRgn>: looks at the bits of the first line, and at the lines that follow.
.proc FinishRectInRgn
    lda RectInRgn::InsideLeft
    bne Shared
    sty Work
    ldy RectInRgn::BitsSize
    dey
    dey

    ;; A bit that is 1 is a change in the part.
    NextWord:
    lda [RectInRgn::ColumnBits],y
    bne Shared
    dey
    dey
    bpl NextWord
    ldy Work

    ;; A line below the first one: ends below the part.
    NextLine:
    lda [RegionAData],y
    iny
    iny
    cmp OuterBottom
    bpl Finish

    ;; Columns left of the part change what the left side has.
    NextColumn:
    lda [RegionAData],y
    iny
    iny
    cmp #REGION_END
    beq NextLine
    cmp OuterLeft
    bpl FromPart
    lda RectInRgn::InsideLeft
    eor #$FFFF
    sta RectInRgn::InsideLeft
    bra NextColumn

    ;; A change in the part, or right of it.
    FromPart:
    cmp OuterRight
    bmi Shared
    lda RectInRgn::InsideLeft
    bne Shared

    ;; Skips the columns to the right.
    SkipLine:
    lda [RegionAData],y
    iny
    iny
    cmp #REGION_END
    bne SkipLine
    bra NextLine

    ;; They share pixels.
    Shared:
    lda #1
    sta RectInRgn::IsShared,s

    ;; Unlocks the region, and disposes of the bits.
    Finish:
    ldx #RegionA
    jsr UnlockRegion
.if ROM_VERSION = 3
    lda RectInRgn::BitsHandle
    ora RectInRgn::BitsHandle + 2
.else
    lda RectInRgn::ColumnBits
    ora RectInRgn::ColumnBits + 2
.endif
    beq Done
    ldx #RectInRgn::BitsHandle
    jsr UnlockRegion
    lda RectInRgn::BitsHandle + 2
    pha
    lda RectInRgn::BitsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcs Failed

    ;; There is no error.
    Done:
    jmp ReturnBusy8::PullPage

    ;; Gives the error.
    Failed:
    jmp ReturnBusy8::PullPageWithError
.endproc

;; Whether a region is open.
;; Out: carry = set when it is, PointsHandle = the handle of its points
.proc FindOpenRegion
    ldy #PORT_REGION
    lda [Port],y
    sta PointsHandle
    iny
    iny
    lda [Port],y
    sta PointsHandle + 2
    ora PointsHandle
    beq NoRegion
    sec
    rts

    ;; There is none.
    NoRegion:
.if ROM_VERSION = 3
    phx
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    ora #PORT_NO_REGION
    sta <PortKnown,x
    plx
    lda #0
.endif
    clc
    rts
.endproc

;; Adds a point to a list.
;; In: A = the line, X = the column, Y = the offset
;; Out: Y = the next offset
.proc AddPoint
    sta [Points],y
    iny
    iny
    txa
    sta [Points],y
    iny
    iny
    rts
.endproc

;; Adds the corners of the rectangle at <ShapeTop> to the open region, through <AddRectToRegionVector>.
;;
;; A bug of Apple's: with an error, the offset of the points is still on the stack, so the return goes wrong.
;; Out: A = the error, carry = set for an error
.proc AddRectToRegion
    ldx #PointsHandle
    jsr LockRegion
    sta Points
    stx Points + 2
    ldy #POINTS_USED
    lda [Points],y
    pha
    clc
    adc #16
    sta [Points],y
    cmp [Points]
    bcc HaveRoom
    beq HaveRoom
    lda [Points]
    clc
    adc #256
    bcs TooLong
    ldx #PointsHandle
    jsr SizeRegion
    bcs Failed
    sta Points
    stx Points + 2

    ;; Adds the four corners.
    HaveRoom:
    ply
    ldx ShapeLeft
    lda ShapeTop
    jsr AddPoint
    ldx ShapeRight
    lda ShapeTop
    jsr AddPoint
    ldx ShapeLeft
    lda ShapeBottom
    jsr AddPoint
    ldx ShapeRight
    lda ShapeBottom
    jsr AddPoint
    ldx #PointsHandle
    jsr UnlockRegion
    clc
    rtl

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
.endproc

;; Adds a line to the open region, through <AddLineToRegionVector>: two points for each place where it goes to another
;; column.
;; In: ShapeTop = the line of the start, ShapeLeft = its column, ShapeBottom = the line of the end, ShapeRight = its
;;   column
;; Out: A = the error, carry = set for an error
.proc AddLineToRegion
    ;; The offset of the next point.
    PointPlace = $C6

    ;; The columns of the line, negative to the left.
    LineAcross = $CA

    ;; The lines of the line.
    LineDown = $CC

    ;; The columns for one line down, a fixed-point number.
    Slope = $CE

    ;; The column on the line, a fixed-point number.
    Place = $D2

    ;; The line at work.
    PlaceLine = $D6

    ;; The column on the line before.
    LastColumn = $D8

    ldx #PointsHandle
    jsr LockRegion
    sta Points
    stx Points + 2
    ldy #POINTS_USED
    lda [Points],y
    sta PointPlace
    sec
    lda ShapeRight
    sbc ShapeLeft

    ; A line with one column has no change of its column.
    bne HasColumns
    jmp Unlock

    ;; The width without a sign.
    HasColumns:
    sta LineAcross
    bpl HaveAcross
    eor #$FFFF
    inc a

    ;; Copies the ends.
    HaveAcross:
    sta Work
    lda ShapeTop
    sta OuterTop
    lda ShapeLeft
    sta OuterLeft
    lda ShapeBottom
    sta OuterBottom
    lda ShapeRight
    sta OuterRight
    sec
    lda OuterBottom
    sbc OuterTop
    sta LineDown
    bpl HaveDown
    eor #$FFFF
    inc a

    ;; The smaller one of the width and the height,
    HaveDown:
    cmp Work
    bmi HaveLeast
    lda Work

    ;; with 1 added, times the 8 bytes of two points.
    HaveLeast:
    inc a
    cmp #$2000
    bcs TooLong
    asl a
    asl a
    asl a
    clc
    adc PointPlace
    bcs TooLong
    cmp [Points]
    bcc HaveRoom
    beq HaveRoom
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

    ;; A line on one line of the image has two points.
    HaveRoom:
    lda OuterTop
    cmp OuterBottom
    bne HasLines
    lda OuterTop
    ldx OuterLeft
    ldy PointPlace
    jsr AddPoint
    lda OuterBottom
    ldx OuterRight
    jsr AddPoint
    jmp Finish

    ;; Goes from the top to the bottom.
    HasLines:
    bmi FromTop
    ldx OuterBottom
    sta OuterBottom
    stx OuterTop
    lda OuterLeft
    ldx OuterRight
    sta OuterRight
    stx OuterLeft

    ;; The slope, and the first column with a half of the slope.
    FromTop:
    lda OuterTop
    sta PlaceLine
    pea 0
    pea 0
    pei (LineAcross)
    pei (LineDown)
    ldx #TOOL_FIX_RATIO
    jsl ToolDispatcher
    pla
    sta Slope
    pla
    sta Slope + 2
    lda OuterLeft
    sta Place + 2
    lda #$8000
    sta Place
    lda Slope + 2
    asl a
    lda Slope + 2
    ror a
    sta Work
    lda Slope
    ror a
    clc
    adc Place
    sta Place
    lda Work
    adc Place + 2
    sta Place + 2
    lda Slope + 2
    bmi GoLeft
    bne NextLine
    clc
    lda Slope
    adc Place
    sta Place
    lda Slope + 2
    adc Place + 2
    sta Place + 2
    bra NextLine

    ;; The slope is negative.
    GoLeft:
    eor #$FFFF
    beq NextLine
    inc Place + 2

    ;; The first line has the start's column.
    NextLine:
    lda OuterLeft
    sta LastColumn
    ldy PointPlace

    ;; Is it another column?
    Compare:
    lda LastColumn
    cmp Place + 2
    beq SameColumn
    lda PlaceLine
    sta [Points],y
    iny
    iny
    lda LastColumn
    sta [Points],y
    iny
    iny
    lda PlaceLine
    sta [Points],y
    iny
    iny
    lda Place + 2
    sta [Points],y
    sta LastColumn
    iny
    iny

    ;; Goes on to the next line.
    SameColumn:
    inc PlaceLine
    clc
    lda Slope
    adc Place
    sta Place
    lda Slope + 2
    adc Place + 2
    sta Place + 2
    lda PlaceLine
    cmp OuterBottom
    bne Compare
    lda LastColumn
    cmp OuterRight
    beq Finish
    lda PlaceLine
    sta [Points],y
    iny
    iny
    lda LastColumn
    sta [Points],y
    iny
    iny
    lda PlaceLine
    sta [Points],y
    iny
    iny
    lda OuterRight
    sta [Points],y
    iny
    iny

    ;; Sets how many points there are.
    Finish:
    tya
    ldy #POINTS_USED
    sta [Points],y
    lsr a
    lsr a
    dec a
    sta PointCount

    ;; Unlocks the points.
    Unlock:
    ldx #PointsHandle
    jsr UnlockRegion
    clc
    rtl
.endproc
