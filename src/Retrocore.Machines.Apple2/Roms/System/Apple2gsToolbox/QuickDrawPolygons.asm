; retrocore: style=strict
;; Polygons: a list of points with lines between them ($8BA0-$9009).

.if ROM_VERSION = 0
;; FramePoly: draws the lines of a polygon with the pen. A bug of Apple's: with the pen shown and no error, the low word
;; of the polygon's handle comes back as an error.
;; Out: A = 0, the error or the handle's low word, carry = set when it is not 0
.proc FramePoly
    StartQuickDrawCall 4
    jsr TakePolygon
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallPolygon
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; PaintPoly: fills a polygon with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintPoly
    StartQuickDrawCall 4
    jsr TakePolygon
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallPolygon
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; ErasePoly: fills a polygon with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc ErasePoly
    StartQuickDrawCall 4
    jsr TakePolygon
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallPolygon
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; InvertPoly: turns the pixels of a polygon over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertPoly
    StartQuickDrawCall 4
    jsr TakePolygon
    ldx #VERB_INVERT
    jsl FIRMWARE_BANK + CallPolygon
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; FillPoly: fills a polygon with a pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc FillPoly
    ;; The address of the pattern.
    Pattern = $09

    ;; The handle of the polygon.
    Polygon = $0D

    ; The function has 8 bytes of parameters, a bug of Apple's when QuickDraw II has not started.
    StartQuickDrawCall 4
    jsl ReadPatternVector

    ; <TakePolygon> wants the handle in the pattern's place.
    lda Polygon,s
    sta Pattern,s
    lda Polygon + 2,s
    sta Pattern + 2,s
    jsr TakePolygon
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallPolygon
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; Copies the handle of the caller's polygon.
;; Out: RegionA = the handle
.proc TakePolygon
    ;; The handle of the polygon.
    Polygon = $0B

    lda Polygon,s
    sta RegionA
    lda Polygon + 2,s
    sta RegionA + 2
    rts
.endproc
.else
;; FramePoly: draws the lines of a polygon with the pen.
;; Out: A = 0 or the error, carry = set for an error
.proc FramePoly
    ldx #VERB_FRAME
    bra InvertPoly::HaveVerb
.endproc

;; PaintPoly: fills a polygon with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintPoly
    ldx #VERB_PAINT
    bra InvertPoly::HaveVerb
.endproc

;; ErasePoly: fills a polygon with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc ErasePoly
    ldx #VERB_ERASE
    bra InvertPoly::HaveVerb
.endproc

;; InvertPoly: turns the pixels of a polygon over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertPoly
    ;; The handle of the polygon.
    Polygon = $09

    ldx #VERB_INVERT

    ;; Draws the caller's polygon with the verb.
    HaveVerb:
    StartQuickDrawCall 4
    lda Polygon,s
    sta RegionA
    lda Polygon + 2,s
    sta RegionA + 2
    jsl FIRMWARE_BANK + CallPolygon
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; FillPoly: fills a polygon with a pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc FillPoly
    ;; The address of the pattern.
    Pattern = $09

    ;; The handle of the polygon.
    Polygon = $0D

    StartQuickDrawCall 8
    jsl ReadPatternVector
    lda Polygon,s
    sta RegionA
    lda Polygon + 2,s
    sta RegionA + 2
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallPolygon
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc
.endif

;; Goes to the standard procedure of polygons: the vector or the program's own.
;; In: X = the verb
.proc CallPolygon
    stx Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdPolyVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #24
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Draws a polygon, through <StdPolyVector>. For the frame, ROM 00 has the bug of <FramePolygon>.
;; In: Verb = the verb, RegionA = the polygon's handle
;; Out: A = 0 or the error, carry = set for an error
.proc StdPoly
    lda #SHAPE_POLYGON
    jsl ShapeHookVector
    bcc Draw
    rtl

    ;; The hook has nothing against it.
    Draw:
    lda Verb
    beq FramePolygon
    dec a
    asl a
    tax
    jmp (PolygonRoutines,x)
.endproc

;; The routine of each verb but the frame's.
PolygonRoutines:
    .word PaintPolygon, ErasePolygon, InvertPolygon, FillPolygon

;; Draws the lines of a polygon. In ROM 01 their errors are lost. A bug of Apple's in ROM 00: without an error A is the
;; low word of the polygon's handle, which <FramePoly> gives as an error.
;;
;; A bug of Apple's in ROM 03: it has lost its return, so it goes on into <PaintPolygon>, and the polygon is painted
;; too.
;; Out: A = 0, carry = clear, in ROM 01. In ROM 00 A = the error or the handle's low word, or 0 for a hidden pen
.proc FramePolygon
.if ROM_VERSION != 3
    jsr ReturnIfPenHidden
.endif
    lda RegionA
    ldx RegionA + 2
    jsr DrawPolygonLines
.if ROM_VERSION = 3
    ; Falls into <PaintPolygon>.
.elseif ROM_VERSION = 1
    lda #0
    clc
    rtl
.else
    rtl
.endif
.endproc

;; Paints a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintPolygon
.if ROM_VERSION = 3
    jsr ReturnIfPenIsHidden
.else
    jsr ReturnIfPenHidden
.endif
    jsr SaveOpenRegion
    jsr MakePolygonRegion
.if ROM_VERSION = 3
    bcs RestoreOpenRegion
.else
    bcs Finish
.endif
    jsl PaintRegionVector
    pha
    jsr DisposePolygonRegion
    pla

    ;; Gives the port its region and pen back.
    Finish:
    bra RestoreOpenRegion
.endproc

;; Erases a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
.proc ErasePolygon
.if ROM_VERSION = 3
    jsr ReturnIfPenIsHidden
.else
    jsr ReturnIfPenHidden
.endif
    jsr SaveOpenRegion
    jsr MakePolygonRegion
.if ROM_VERSION = 3
    bcs RestoreOpenRegion
.else
    bcs Finish
.endif
    jsl EraseRegionVector
    pha
    jsr DisposePolygonRegion
    pla

    ;; Gives the port its region and pen back.
    Finish:
    bra RestoreOpenRegion
.endproc

;; Inverts a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertPolygon
.if ROM_VERSION = 3
    jsr ReturnIfPenIsHidden
.else
    jsr ReturnIfPenHidden
.endif
    jsr SaveOpenRegion
    jsr MakePolygonRegion
.if ROM_VERSION = 3
    bcs RestoreOpenRegion
.else
    bcs Finish
.endif
    jsl InvertRegionVector
    pha
    jsr DisposePolygonRegion
    pla

    ;; Gives the port its region and pen back.
    Finish:
    bra RestoreOpenRegion
.endproc

;; Fills a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
.proc FillPolygon
.if ROM_VERSION = 3
    jsr ReturnIfPenIsHidden
.endif
    jsr SaveOpenRegion
    jsr MakePolygonRegion
.if ROM_VERSION = 3
    bcs RestoreOpenRegion
.else
    bcs Finish
.endif
    jsl FillRegionVector
    pha
    jsr DisposePolygonRegion
    pla

    ;; Gives the port its region and pen back.
    Finish:
    bra RestoreOpenRegion
.endproc

.if ROM_VERSION = 3
;; Returns to the caller's caller when the pen is hidden, as <ReturnIfPenHidden> does, but it doesn't set
;; <PORT_PEN_SHOWN>.
.proc ReturnIfPenIsHidden
    ldy #PORT_PEN_HIDDEN
    lda [Port],y
    bpl Shown
    plx
    lda #0
    clc
    rtl

    ;; The pen draws.
    Shown:
    rts
.endproc
.endif

;; Gives the port the pen's level and the open region that <SaveOpenRegion> has put on the stack.
;; In: A = 0 or the error
;; Out: A = 0 or the error, carry = set for an error
.proc RestoreOpenRegion
    tax
    ldy #PORT_PEN_HIDDEN
    pla
    sta [Port],y
    ldy #PORT_REGION
    pla
    sta [Port],y
    iny
    iny
    pla
    sta [Port],y
    txa
    cmp #1
    rtl
.endproc

;; Puts the port's open region and the pen's level on the stack, below the return address, and leaves the port without
;; a region and with a pen that draws.
.proc SaveOpenRegion
    plx
    ldy #PORT_REGION + 2
    lda [Port],y
    pha
    dey
    dey
    lda [Port],y
    pha
    lda #0
    sta [Port],y
    iny
    iny
    sta [Port],y
    ldy #PORT_PEN_HIDDEN
    lda [Port],y
    pha
    lda #0
    sta [Port],y
    phx
    rts
.endproc

;; Makes a region from the lines of a polygon.
;;
;; A bug of Apple's in ROM 00 and ROM 01: without the memory for the region, the space for its handle stays on the stack
;; and the return goes wrong.
;; Out: RegionC = the region's handle, carry = set for an error, A = the error
.proc MakePolygonRegion
    pei (RegionA + 2)
    pei (RegionA)
    ldx #TOOL_OPEN_RGN
    jsl ToolDispatcher
    bcc IsOpen
    plx
    plx
    rts

    ;; The lines add to the region.
    IsOpen:
    pla
    plx
    jsr DrawPolygonLines
.if ROM_VERSION = 3
    bcs Dispose
.else
    bcs Failed
.endif
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    bcs Failed
    lda 3,s
    pha
    lda 3,s
    pha
    ldx #TOOL_CLOSE_RGN
    jsl ToolDispatcher
    plx
    stx RegionC
    plx
    stx RegionC + 2
    rts

    ;; Disposes of the open region's points.
    Failed:
.if ROM_VERSION = 3
    plx
    plx

    ;; The stack has only the return address.
    Dispose:
.endif
    pha
    ldy #PORT_REGION + 2
    lda [Port],y
    pha
    lda #0
    sta [Port],y
    dey
    dey
    lda [Port],y
    pha
    lda #0
    sta [Port],y
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pla
    sec
    rts
.endproc

;; Disposes of the region of a polygon.
.proc DisposePolygonRegion
    pei (RegionC + 2)
    pei (RegionC)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    rts
.endproc

;; Draws the lines of a polygon, and the one from its last to its first point.
;;
;; A bug of Apple's in ROM 00 and ROM 01: a polygon without points gives a set carry, and the end takes A from the
;; stack. So for that and for an error of the last line A is the low word of the handle. ROM 03 gives no error for
;; either.
;; In: A = the low word of the handle, X = the high word
;; Out: carry = set for an error, A = the error of a line but the last. In ROM 03 A = 0, carry = clear otherwise
.proc DrawPolygonLines
    ;; The address of the polygon.
    PolygonData = $03

    ;; The handle of the polygon.
    PolygonHandle = $07

    phx
    pha
    pha
    pha
    phd
    tsc
    tcd
    ldy #HandleAttributes
    lda [PolygonHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [PolygonHandle],y
    lda [PolygonHandle]
    sta PolygonData
    dey
    dey
    lda [PolygonHandle],y
    sta PolygonData + 2
    lda #POLYGON_HEAD_SIZE
    cmp [PolygonData]
    bcs Finish

    ; The offset of the next point stays on the stack.
    tay
    lda [PolygonData],y
    tax
    iny
    iny
    lda [PolygonData],y
    iny
    iny
    phy
    pha
    phx
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher

    ;; A line to the next point.
    NextLine:
    pla
    cmp [PolygonData]
    bcs CloseIt
    tay
    lda [PolygonData],y
    tax
    iny
    iny
    lda [PolygonData],y
    iny
    iny
    phy
    pha
    phx
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher
    bcc NextLine
    ply
    pha
    ldy #HandleAttributes
    lda [PolygonHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [PolygonHandle],y
    pla
    pld
    plx
    plx
    plx
    plx
    sec
    rts

    ;; A line to the first point.
    CloseIt:
    ldy #POLYGON_HEAD_SIZE + 2
    lda [PolygonData],y
    pha
    dey
    dey
    lda [PolygonData],y
    pha
    ldx #TOOL_LINE_TO
    jsl ToolDispatcher

    ;; Unlocks the polygon.
    Finish:
    ldy #HandleAttributes
    lda [PolygonHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [PolygonHandle],y
    pld
    pla
    pla
    pla
    plx
.if ROM_VERSION = 3
    lda #0
    clc
.endif
    rts
.endproc

;; OpenPoly: makes a polygon, to which lines add from now on, and nothing is drawn.
;; Out: A = 0 or the error, carry = set for an error
.proc OpenPoly
    ;; The handle of the polygon.
    Result = $09

    StartQuickDrawCall 0
    ldy #PORT_POLYGON
    lda [Port],y
    iny
    iny
    ora [Port],y
    beq NotOpen
    ldx #ERROR_POLYGON_OPEN
    jmp ReturnBusy0::PullPageWithError

    ;; The port has no open polygon.
    NotOpen:
.if ROM_VERSION = 0
    pea 0
    pea 0
    pea 0
    pea 256
    pei (QuickDrawOwner)
    pea 0
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HaveMemory
    plx
    plx
    tax
    jmp ReturnBusy0::PullPageWithError

    ;; The polygon has no points yet.
    HaveMemory:
    ldy #PORT_POLYGON
    pla
    sta RegionA
    sta [Port],y
    iny
    iny
    pla
    sta RegionA + 2
    sta [Port],y
.else
    lda #256
    ldx QuickDrawOwner
    ldy #0
    jsr MakeHandle
    bcc HaveMemory
    tax
    jmp ReturnBusy0::PullPageWithError

    ;; The polygon has no points yet.
    HaveMemory:
    stx RegionA
    sty RegionA + 2
    ldy #PORT_POLYGON
    txa
    sta [Port],y
    iny
    iny
    lda RegionA + 2
    sta [Port],y
.endif
    jsr LockRegionA
    lda #POLYGON_HEAD_SIZE
    sta [RegionAData]
    ldy #REGION_TOP
    lda #0

    ;; Clears a word.
    NextWord:
    sta [RegionAData],y
    iny
    iny
    cpy #POLYGON_HEAD_SIZE
    bcc NextWord
    lda RegionA
    sta Result,s
    lda RegionA + 2
    sta Result + 2,s
    jsr UnlockRegionA
    ldx #TOOL_HIDE_PEN
    jsl ToolDispatcher
    jmp ReturnBusy0::PullPage
.endproc

;; ClosePoly: ends the open polygon, and finds its rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc ClosePoly
    StartQuickDrawCall 0
    ldy #PORT_POLYGON
    lda [Port],y
    sta RegionA
    lda #0
    sta [Port],y
    iny
    iny
    lda [Port],y
    sta RegionA + 2
    lda #0
    sta [Port],y
    lda RegionA
    ora RegionA + 2
    bne IsOpen
    ldx #ERROR_NO_POLYGON
    jmp ReturnBusy0::PullPageWithError

    ;; Gives the polygon its size.
    IsOpen:
    jsr LockRegionA
    lda [RegionAData]
    pea 0
    pha
    pei (RegionA + 2)
    pei (RegionA)
    jsr UnlockRegionA
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc HaveSize
    tax
    jmp ReturnBusy0::PullPageWithError

    ;; Is there a point?
    HaveSize:
    jsr LockRegionA
    lda [RegionAData]
    cmp #POLYGON_HEAD_SIZE
    beq Finish
    ldy #POLYGON_HEAD_SIZE
    lda [RegionAData],y
    sta ShapeTop
    sta ShapeBottom
    iny
    iny
    lda [RegionAData],y
    sta ShapeLeft
    sta ShapeRight
    ldy #POLYGON_HEAD_SIZE + 4

    ;; Looks for the smallest and the largest line and column.
    NextPoint:
    lda [RegionAData],y
    cmp ShapeTop
    bpl NotTop
    sta ShapeTop

    ;; The largest line.
    NotTop:
    cmp ShapeBottom
    bmi NotBottom
    sta ShapeBottom

    ;; The column.
    NotBottom:
    iny
    iny
    lda [RegionAData],y
    cmp ShapeLeft
    bpl NotLeft
    sta ShapeLeft

    ;; The largest column.
    NotLeft:
    cmp ShapeRight
    bmi NotRight
    sta ShapeRight

    ;; The next point.
    NotRight:
    iny
    iny
    tya
    cmp [RegionAData]
    bcc NextPoint
    ldy #REGION_TOP
    lda ShapeTop
    sta [RegionAData],y
    lda ShapeLeft
    iny
    iny
    sta [RegionAData],y
    lda ShapeBottom
    iny
    iny
    sta [RegionAData],y
    lda ShapeRight
    iny
    iny
    sta [RegionAData],y

    ;; Unlocks the polygon.
    Finish:
    jsr UnlockRegionA
    ldx #TOOL_SHOW_PEN
    jsl ToolDispatcher
    jmp ReturnBusy0::PullPage
.endproc

;; KillPoly: disposes of a polygon.
;; Out: A = 0 or the error, carry = set for an error
.proc KillPoly
    ;; The handle of the polygon.
    Polygon = $07

.if ROM_VERSION = 0
    ldx #4
    jsr StartCall
.endif
    lda Polygon,s
    tax
    lda Polygon + 2,s
    pha
    phx
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    tax
.if ROM_VERSION = 0
    jmp ReturnBusy4Here::WithError
.else
    jmp Return4::WithError
.endif
.endproc

;; OffsetPoly: moves a polygon.
;; Out: A = 0, carry = clear
.proc OffsetPoly
    ;; The distance down.
    Down = $09

    ;; The distance to the right.
    Across = $0B

    ;; The handle of the polygon.
    Polygon = $0D

    StartQuickDrawCall 8
    lda Polygon,s
    sta RegionA
    lda Polygon + 2,s
    sta RegionA + 2
    jsr LockRegionA
    ldy #REGION_TOP

    ;; Moves a point, from the rectangle on.
    NextPoint:
    lda [RegionAData],y
    clc
    adc Down,s
    sta [RegionAData],y
    iny
    iny
    lda [RegionAData],y
    clc
    adc Across,s
    sta [RegionAData],y
    iny
    iny
    tya
    cmp [RegionAData]
    bcc NextPoint
    jsr UnlockRegionA
    jmp ReturnBusy8::PullPage
.endproc

;; MapPoly: moves and stretches a polygon like one rectangle to another.
;; Out: A = 0, carry = clear
.proc MapPoly
    ;; The address of the rectangle that is mapped to.
    TargetRectangle = $09

    ;; The address of the rectangle that is mapped from.
    FirstRectangle = $0D

    ;; The handle of the polygon.
    Polygon = $11

    StartQuickDrawCall 12
    jsr ReadMapRectangles
.if ROM_VERSION = 0
    jsr FindMapSizes
.else
    jsl FindMapSizesVector
.endif
    lda Polygon,s
    sta RegionB
    lda Polygon + 2,s
    sta RegionB + 2
    jsr LockRegionB

    ; The offset of the point stays on the stack.
    pea 2

    ;; Maps a point, from the rectangle on.
    NextPoint:
    lda 1,s
    cmp [RegionBData]
    bcs Finish
    tay
    jsr MapPointAt
    lda 1,s
    clc
    adc #4
    sta 1,s
    bra NextPoint

    ;; Unlocks the polygon.
    Finish:
    pla
    jsr UnlockRegionB
    jmp ReturnBusy12::PullPage
.endproc

;; Adds a line to the open polygon, if there is one, through <AddToPolygonVector>.
;; In: ShapeTop = the line of the start, ShapeLeft = its column, ShapeBottom = the line of the end, ShapeRight = its
;;   column
;; Out: A = 0 or the error, carry = set for an error
.proc AddToPolygon
    ldy #PORT_POLYGON
    lda [Port],y
    sta RegionA
    iny
    iny
    lda [Port],y
    sta RegionA + 2
    ora RegionA
    bne IsOpen
    clc
    lda #0
    rtl

    ;; The smaller one of the line's height and width.
    IsOpen:
    jsr LockRegionA
    lda ShapeRight
    sec
    sbc ShapeLeft
    bpl HaveWidth
    eor #$FFFF
    inc a

    ;; Its height.
    HaveWidth:
    sta Work
    lda ShapeBottom
    sec
    sbc ShapeTop
    beq SizeFits
    bpl HaveHeight
    eor #$FFFF
    inc a

    ;; Compares both.
    HaveHeight:
    cmp Work
    bcc HaveLeast
    lda Work

    ;; Adds it to the count in the polygon's first coordinate.
    HaveLeast:
    inc a
    ldy #REGION_TOP
    clc
    adc [RegionAData],y
    sta [RegionAData],y
    lda [RegionAData]
    cmp #POLYGON_HEAD_SIZE
    beq SizeFits
    ldy #POLYGON_HEAD_SIZE + 2
    lda [RegionAData],y
    sec
    sbc ShapeRight
    bpl HaveWidthBack
    eor #$FFFF
    inc a

    ;; The same for the line back to the first point.
    HaveWidthBack:
    sta Work
    dey
    dey
    lda [RegionAData],y
    sec
    sbc ShapeBottom
    bpl HaveHeightBack
    eor #$FFFF
    inc a

    ;; Compares both.
    HaveHeightBack:
    cmp Work
    bcc HaveLeastBack
    lda Work

    ;; Would the polygon's region be too large?
    HaveLeastBack:
    inc a
    ldy #REGION_TOP
    clc
    adc [RegionAData],y
    cmp #POLYGON_MOST
    bcc SizeFits
    jsr UnlockRegionA
    lda #ERROR_POLYGON_TOO_BIG
    rtl

    ;; Has the memory room for the point?
    SizeFits:
    pea 0
    pea 0
    pei (RegionA + 2)
    pei (RegionA)
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc HaveSize
    plx
    plx
    bra Done

    ;; Compares the size.
    HaveSize:
    pla
    plx
    sec
    sbc #4
    cmp [RegionAData]
    bcc MoreMemory
    beq MoreMemory

    ;; The first line adds its start too.
    AddPoints:
    lda [RegionAData]
    cmp #POLYGON_HEAD_SIZE
    bne AddEnd
    tay
    lda ShapeTop
    sta [RegionAData],y
    iny
    iny
    lda ShapeLeft
    sta [RegionAData],y
    iny
    iny
    tya

    ;; Adds the line's end.
    AddEnd:
    tay
    lda ShapeBottom
    sta [RegionAData],y
    iny
    iny
    lda ShapeRight
    sta [RegionAData],y
    iny
    iny
    tya
    sta [RegionAData]
    jsr UnlockRegionA
    clc
    lda #0
    rtl

    ;; Makes the memory larger.
    MoreMemory:
    clc
    adc #256 + 4
    pea 0
    pha
    pei (RegionA + 2)
    pei (RegionA)
    jsr UnlockRegionA
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Done
    jsr LockRegionA
    bra AddPoints

    ;; Returns.
    Done:
    rtl
.endproc
