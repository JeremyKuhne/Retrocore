; retrocore: style=strict
;; Rectangles and lines ($224B-$26A8).

;; FrameRect: draws the frame of a rectangle with the pen.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameRect
    ldx #VERB_FRAME
    bra InvertRect::HaveVerb
.endproc

;; PaintRect: fills a rectangle with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintRect
    ldx #VERB_PAINT
    bra InvertRect::HaveVerb
.endproc

;; EraseRect: fills a rectangle with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseRect
    ldx #VERB_ERASE
    bra InvertRect::HaveVerb
.endproc

;; InvertRect: turns the pixels of a rectangle over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertRect
    ldx #VERB_INVERT

    ;; Draws the caller's rectangle with the verb.
    HaveVerb:
    jsr StartCall
    stx Verb
    jsr ReadRectangle
    ldx Verb
    jsl FIRMWARE_BANK + CallRectangle
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; FillRect: fills a rectangle with a pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc FillRect
    ;; The address of the pattern.
    Pattern = $09

    ;; The address of the rectangle.
    Rectangle = $0D

    jsr StartCall
    jsl ReadPatternVector
    lda Rectangle,s
    sta Pattern,s
    lda Rectangle + 2,s
    sta Pattern + 2,s
    jsr ReadRectangle
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallRectangle
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; Copies the caller's rectangle to <ShapeTop>.
;; In: 11,s = the address of the rectangle, a long
.proc ReadRectangle
    ;; The address of the rectangle.
    Rectangle = $0B

    lda Rectangle,s
    sta Work
    lda Rectangle + 1,s
    sta Work + 1
    ldy #6

    ;; Copies a word.
    NextWord:
    tyx
    lda [Work],y
    sta ShapeTop,x
    dey
    dey
    bpl NextWord
    rts
.endproc

;; Goes to the standard procedure of rectangles: the vector or the program's own, whose address goes on the stack
;; under the bank.
;; In: X = the verb
.proc CallRectangle
    stx Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdRectVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #8
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Draws a rectangle, through <StdRectVector>. A frame goes into the open region.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing shows
.proc StdRect
    lda #SHAPE_RECTANGLE
    sta Shape
    jsl ShapeHookVector
    bcc Draw
    rtl

    ;; The hook has nothing against it.
    Draw:
    lda Verb
    bne NotFrame
    jsr FindOpenRegion
    bcc FrameRectangle
    jsl AddRectToRegionVector
    bcc FrameRectangle
    rtl

    ;; Fills the rectangle.
    NotFrame:
    jmp DrawShape
.endproc

;; Fills a rectangle, through <PaintRectangleVector> and the three after it.
;; Out: A = 0 or the error, carry = set for an error
.proc FillOneRectangle
    lda #SHAPE_RECTANGLE
    sta Shape
    jmp DrawShape
.endproc

;; Draws the frame of a rectangle as four boxes, or as one when the pen is larger than half of the rectangle, through
;; <FrameRectangleVector>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing shows
.proc FrameRectangle
    jsr ReturnIfPenEmpty
    jsr ReturnIfPenHidden
    ldx #6

    ;; Copies a word of the rectangle.
    NextWord:
    lda ShapeTop,x
    sta OuterTop,x
    dex
    dex
    bpl NextWord
    jsl PreparePenVector
    jsl LockPortRegionsVector
    jsl ClipShapeVector
    bcc Visible
    jsl UnlockClippingRegionsVector
    rtl

    ;; A part of the frame shows.
    Visible:
    jsl ShieldCursorVector
    ldx #2

    ;; Half of the width, and then of the height, against the pen.
    NextSide:
    lda OuterBottom,x
    sec
    sbc OuterTop,x
    lsr a
    cmp PenHeight,x
    bcc OneBox
    dex
    dex
    bpl NextSide
    bra FourBoxes

    ;; The pen leaves no hole.
    OneBox:
    jsl FillBoxVector
    bra Done

    ;; The top, the right, the bottom and the left side.
    FourBoxes:
    lda ShapeTop
    clc
    adc PenHeight
    sta ShapeBottom
    jsl FillBoxVector
    jsr RestoreRectangle
    lda ShapeRight
    sec
    sbc PenWidth
    sta ShapeLeft
    lda ShapeTop
    clc
    adc PenHeight
    sta ShapeTop
    jsl FillBoxVector
    jsr RestoreRectangle
    lda ShapeBottom
    sec
    sbc PenHeight
    sta ShapeTop
    lda ShapeRight
    sec
    sbc PenWidth
    sta ShapeRight
    jsl FillBoxVector
    jsr RestoreRectangle
    lda ShapeLeft
    clc
    adc PenWidth
    sta ShapeRight
    lda ShapeTop
    clc
    adc PenHeight
    sta ShapeTop
    lda ShapeBottom
    sec
    sbc PenHeight
    sta ShapeBottom
    jsl FillBoxVector

    ;; There is no error.
    Done:
    jsl UnshieldCursorVector
    jsl UnlockClippingRegionsVector
    lda #0
    clc
    rtl
.endproc

;; Copies the rectangle from <OuterTop> to <ShapeTop>.
.proc RestoreRectangle
    ldx #6

    ;; Copies a word.
    NextWord:
    lda OuterTop,x
    sta ShapeTop,x
    dex
    dex
    bpl NextWord
    rts
.endproc

;; Fills the part of a box that shows, line by line, through <FillBoxVector> and <FillShapeVector>.
.proc FillBox
    jsl ClipShapeVector
    jsr CopyClippedToShape
    bcc Visible
    rtl

    ;; A part of it shows.
    Visible:
    phb
    jsl StartTwoScansVector
    jsl ChooseSlabVector
    jsl FindEdgesVector
    jsr FindFirstLine

    ;; Draws a line.
    NextLine:
    jsr PickPatternLine
    jsl NextTwoScansVector
    jsl DrawSlabVector
    lda LineNumber
    inc a
    cmp ShapeBottom
    bpl Done
    sta LineNumber
    jsr NextImageLine
    bra NextLine

    ;; Has all lines.
    Done:
    plb
    rtl
.endproc

;; Returns to the caller's caller when the pen is hidden.
.proc ReturnIfPenHidden
    ldy #PORT_PEN_HIDDEN
    lda [Port],y
    bmi Hidden
    rts

    ;; There is no error.
    Hidden:
    pla
    clc
    lda #0
    rtl
.endproc

;; Gets the size of the pen, or returns to the caller's caller when it has no height or no width.
.proc ReturnIfPenEmpty
    ldy #PORT_PEN_SIZE
    lda [Port],y
    beq Empty
    sta PenHeight
    iny
    iny
    lda [Port],y
    beq Empty
    sta PenWidth
    rts

    ;; There is no error.
    Empty:
    pla
    clc
    lda #0
    rtl
.endproc

;; Finds the address of the line <ShapeTop> in the image, and makes its bank the data bank, which the caller keeps.
;; Out: LineNumber = the line, LinePlace = the address of the line
.proc FindFirstLine
    lda ShapeTop
    sta LineNumber
    sec
    sbc BoundsTop
    pha
    pha
    pha
    pei (PortRowBytes)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    clc
    adc PortImage
    sta LinePlace
    pla
    adc PortImage + 2
    and #$FF
    sta LinePlace + 2
    phb
    lda LinePlace + 1
    sta 0,s
    plb
    rts
.endproc

;; Gets the words of the pattern and of the mask for the line. The pattern turns over for a mode with bit 15 set.
.proc PickPatternLine
    lda LineNumber
    and #7
    asl a
    bit PortScb - 1
    bmi HaveOffset
    asl a

    ;; X is the offset of the line's words.
    HaveOffset:
    clc
    adc #QUICKDRAW_PAGE_1
    tax
    lda <PatternWork,x
    sta LinePattern
    lda <PatternWork + 2,x
    sta LinePattern + 2
    lda <MaskWork,x
    sta LineMask
    lda <MaskWork + 2,x
    sta LineMask + 2
    lda DrawingMode
    bpl Done
    lda LinePattern
    eor #$FFFF
    sta LinePattern
    lda LinePattern + 2
    eor #$FFFF
    sta LinePattern + 2

    ;; Returns.
    Done:
    rts
.endproc

;; Goes to the next line of the image, and to the next bank with it.
.proc NextImageLine
    lda LinePlace
    clc
    adc PortRowBytes
    sta LinePlace
    bcs NextBank
    rts

    ;; The line is in the next bank.
    NextBank:
    inc LinePlace + 2
    phb
    lda LinePlace + 1
    sta 0,s
    plb
    rts
.endproc

;; LineTo: draws a line from the pen to a point, and leaves the pen there.
;; Out: A = 0 or the error, carry = set for an error
.proc LineTo
    ;; The line of the end.
    NewLine = $09

    ;; The column of the end.
    NewColumn = $0B

    jsr StartCall
    jsr ReadPenPlace
    lda NewLine,s
    sta ShapeBottom
    sta EndTop
    lda NewColumn,s
    sta ShapeRight
    sta EndLeft

    ;; Moves the pen and draws the line.
    HaveEnd:
    jsr MovePen
    jsl FIRMWARE_BANK + CallLine
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; Line: draws a line from the pen over a distance, and leaves the pen there.
;; Out: A = 0 or the error, carry = set for an error
.proc Line
    ;; The distance down.
    Down = $09

    ;; The distance to the right.
    Across = $0B

    jsr StartCall
    jsr ReadPenPlace
    lda ShapeTop
    clc
    adc Down,s
    sta ShapeBottom
    sta EndTop
    lda ShapeLeft
    clc
    adc Across,s
    sta ShapeRight
    sta EndLeft
    bra LineTo::HaveEnd
.endproc

;; Goes to the standard procedure of lines: the vector or the program's own.
.proc CallLine
    jsr FindProcedures
    bcs OwnProcedure
    jml StdLineVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #4
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Draws a line from <StartTop> and <StartLeft> to <EndTop> and <EndLeft>, through <StdLineVector>. The line goes into
;; the open polygon and the open region.
;;
;; The pen hangs to the right of and below each point. The two edges of its track are fixed-point numbers, and each
;; line of the image has the pixels between them. A straight line is a box.
;; Out: A = 0 or the error, carry = set for an error
.proc StdLine
    lda #SHAPE_LINE
    jsl ShapeHookVector
    bcc AddPolygon
    rtl

    ;; Adds it to a polygon.
    AddPolygon:
    jsl AddToPolygonVector
    bcc AddRegion
    rtl

    ;; Adds it to a region.
    AddRegion:
    jsr FindOpenRegion
    bcc Draw
    jsl AddLineToRegionVector
    bcc Draw
    rtl

    ;; Finds the box around the line.
    Draw:
    jsr ReturnIfPenHidden
    jsr ReturnIfPenEmpty
    phb
    jsl PreparePenVector
    jsl LockPortRegionsVector
    lda ShapeBottom
    cmp ShapeTop
    bpl TopFirst
    ldy ShapeTop
    sty ShapeBottom
    sta ShapeTop

    ;; The top is above the bottom.
    TopFirst:
    lda ShapeRight
    cmp ShapeLeft
    bpl LeftFirst
    ldy ShapeLeft
    sta ShapeLeft
    sty ShapeRight

    ;; The left edge is left of the right edge.
    LeftFirst:
    lda ShapeBottom
    clc
    adc PenHeight
    sta ShapeBottom
    lda ShapeRight
    clc
    adc PenWidth
    sta ShapeRight
    jsl ClipShapeVector
    bcc Visible
    jmp Unlock

    ;; A part of it shows.
    Visible:
    jsl ShieldCursorVector
    jsr CopyClippedToShape
    lda EndLeft
    cmp StartLeft
    beq Straight
    lda StartTop
    cmp EndTop
    bmi Slanted
    beq Straight
    ldy EndTop
    sty StartTop
    sta EndTop
    lda StartLeft
    ldy EndLeft
    sty StartLeft
    sta EndLeft
    bra Slanted

    ;; The line goes straight down or across.
    Straight:
    jsl FillShapeVector
    jmp Finish

    ;; The start is above the end. Finds the slope.
    Slanted:
    ; The edges start in the middle of a pixel.
    lda #$8000
    sta SpanLeft
    sta SpanRight
    lda StartLeft
    sta SpanLeft + 2
    clc
    adc PenWidth
    sta SpanRight + 2
    pha
    pha
    lda EndLeft
    sec
    sbc StartLeft
    pha
    lda EndTop
    sec
    sbc StartTop
    pha
    ldx #TOOL_FIX_RATIO
    jsl ToolDispatcher
    pla
    sta LineSlope
    pla
    sta LineSlope + 2
    pha
    pha
    lda PenHeight
    pha
    lda #0
    pha
    lda LineSlope + 2
    pha
    lda LineSlope
    pha
    ldx #TOOL_FIX_MUL
    jsl ToolDispatcher
    pla
    sta PenSlope
    pla
    sta PenSlope + 2
    lda LineSlope + 2
    asl a
    lda LineSlope + 2
    ror a
    sta HalfSlope + 2
    lda LineSlope
    ror a
    sta HalfSlope
    ldx #4

    ;; Moves the edges by half a line, to the middle of the start's pixels.
    NextEdge:
    lda SpanLeft,x
    clc
    adc HalfSlope
    sta SpanLeft,x
    lda SpanLeft + 2,x
    adc HalfSlope + 2
    sta SpanLeft + 2,x
    dex
    dex
    dex
    dex
    bpl NextEdge
    bit LineSlope + 2
    bmi Leftward

    ; Going to the right, the left edge is behind by the height of the pen.
    lda SpanLeft
    sec
    sbc PenSlope
    sta SpanLeft
    lda SpanLeft + 2
    sbc PenSlope + 2
    sta SpanLeft + 2
    lda LineSlope + 2
    beq Steep
    dec SpanRight + 2
    bra HaveEdges

    ;; The line goes less than a pixel to the right for each line.
    Steep:
    lda SpanLeft
    clc
    adc LineSlope
    sta SpanLeft
    lda SpanLeft + 2
    adc LineSlope + 2
    sta SpanLeft + 2
    bra HaveEdges

    ;; The line goes to the left.
    Leftward:
    ; Going to the left, the right edge is behind.
    lda SpanRight
    sec
    sbc PenSlope
    sta SpanRight
    lda SpanRight + 2
    sbc PenSlope + 2
    sta SpanRight + 2
    lda LineSlope + 2
    cmp #$FFFF
    beq SteepLeftward
    inc SpanLeft + 2
    bra HaveEdges

    ;; It goes a pixel or less to the left for each line.
    SteepLeftward:
    lda SpanRight
    clc
    adc LineSlope
    sta SpanRight
    lda SpanRight + 2
    adc LineSlope + 2
    sta SpanRight + 2
    bra HaveEdges

    ;; Goes to the first line that shows.
    HaveEdges:
    jsl StartTwoScansVector
    jsl ChooseSlabVector
    lda ShapeTop
    cmp StartTop
    beq DrawLines
    sec

    ; Moves the edges by the lines that do not show.
    sbc StartTop
    pha
    pha
    pha
    pea 0
    pei (LineSlope + 2)
    pei (LineSlope)
    ldx #TOOL_FIX_MUL
    jsl ToolDispatcher
    plx
    ply
    txa
    clc
    adc SpanLeft
    sta SpanLeft
    tya
    adc SpanLeft + 2
    sta SpanLeft + 2
    txa
    clc
    adc SpanRight
    sta SpanRight
    tya
    adc SpanRight + 2
    sta SpanRight + 2

    ;; The part that shows becomes the limits.
    DrawLines:
    jsr FindFirstLine
    lda ShapeLeft
    sta StartLeft
    lda ShapeBottom
    sta EndTop
    lda ShapeRight
    sta EndLeft

    ; Nothing uses this.
    txa

    ;; The right end of the pixels on this line.
    NextLine:
    lda SpanRight + 2
    cmp EndLeft
    bmi HaveRight
    lda EndLeft

    ;; The left end.
    HaveRight:
    sta ShapeRight
    lda SpanLeft + 2
    cmp StartLeft
    bpl HaveLeft
    lda StartLeft

    ;; Draws them, if there are any.
    HaveLeft:
    sta ShapeLeft
    cmp ShapeRight
    bpl LineDone
    jsl FindEdgesVector
    jsr PickPatternLine
    jsl NextTwoScansVector
    jsl DrawSlabVector

    ;; Moves the edges by a line.
    LineDone:
    lda LineNumber
    inc a
    cmp ShapeBottom
    bpl Finish
    sta LineNumber
    lda SpanLeft
    clc
    adc LineSlope
    sta SpanLeft
    lda SpanLeft + 2
    adc LineSlope + 2
    sta SpanLeft + 2
    lda SpanRight
    clc
    adc LineSlope
    sta SpanRight
    lda SpanRight + 2
    adc LineSlope + 2
    sta SpanRight + 2
    jsr NextImageLine
    jmp NextLine

    ;; Has all lines.
    Finish:
    jsl UnshieldCursorVector

    ;; Unlocks the regions.
    Unlock:
    jsl UnlockClippingRegionsVector
    plb
    lda #0
    clc
    rtl
.endproc

;; Copies the pen's place to the start of the line, and to the shape's rectangle.
.proc ReadPenPlace
    ldy #PORT_PEN_PLACE
    lda [Port],y
    sta ShapeTop
    sta StartTop
    iny
    iny
    lda [Port],y
    sta ShapeLeft
    sta StartLeft
    rts
.endproc

;; Sets the pen's place to the end of the line.
.proc MovePen
    ldy #PORT_PEN_PLACE
    lda ShapeBottom
    sta [Port],y
    iny
    iny
    lda ShapeRight
    sta [Port],y
    rts
.endproc
