; retrocore: style=strict
;; Rectangles and lines ($224B-$26A8).

.if ROM_VERSION = 0
.include "QuickDrawRectanglesRom00.asm"
.else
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
.if ROM_VERSION = 3
    ; <StartCall> in line, for its time.
    phd
    tcd
    lda BusyWord
    inc a
    sta BusyWord
.else
    jsr StartCall
.endif
    stx Verb
    jsr ReadRectangle
    ldx Verb
    jsl FIRMWARE_BANK + CallRectangle
    tax
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + ReturnBusy4::PullPageWithError
.else
    jmp ReturnBusy4::PullPageWithError
.endif
.endproc

;; FillRect: fills a rectangle with a pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc FillRect
    ;; The address of the pattern.
    Pattern = $09

    ;; The address of the rectangle.
    Rectangle = $0D

.if ROM_VERSION = 3
    phd
    tcd
    lda BusyWord
    inc a
    sta BusyWord
.else
    jsr StartCall
.endif
    jsl ReadPatternVector
    lda Rectangle,s
    sta Pattern,s
    lda Rectangle + 2,s
    sta Pattern + 2,s
    jsr ReadRectangle
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallRectangle
    tax
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + ReturnBusy8::PullPageWithError
.else
    jmp ReturnBusy8::PullPageWithError
.endif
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
.if ROM_VERSION = 3
    lda #SHAPE_RECTANGLE
    sta Shape
    ; Is it known that the pen draws, and that nothing else wants the shape: no procedure of the program's, no open
    ; region, and no picture?
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST | PORT_STATE_BITS
    cmp #PORT_FAST | PORT_STATE_BITS
    beq DrawRectangleAtOnce
.endif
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

.if ROM_VERSION = 3
;; Draws a rectangle without the hook, for a pen that isn't hidden and a port without an open region.
;; Out: A = 0 or the error, carry = set for an error
.proc DrawRectangleAtOnce
    lda Verb
    bne FillAtOnce
    jmp FrameRectangle

    ;; Fills the rectangle.
    FillAtOnce:
    jmp DrawShape::HavePortHead
.endproc
.endif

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
.if ROM_VERSION = 3
    lda ShapeTop
    sta OuterTop
    lda ShapeLeft
    sta OuterLeft
    lda ShapeBottom
    sta OuterBottom
    lda ShapeRight
    sta OuterRight
.else
    ldx #6

    ;; Copies a word of the rectangle.
    NextWord:
    lda ShapeTop,x
    sta OuterTop,x
    dex
    dex
    bpl NextWord
.endif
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
.if ROM_VERSION = 3
    lda OuterRight
    sta ShapeRight
    sec
    sbc PenWidth
    sta ShapeLeft
    lda OuterBottom
    sta ShapeBottom
    lda OuterTop
    clc
    adc PenHeight
    sta ShapeTop
    jsl FillBoxVector
    lda OuterRight
    sec
    sbc PenWidth
    sta ShapeRight
    lda OuterBottom
    sta ShapeBottom
    sec
    sbc PenHeight
    sta ShapeTop
    lda OuterLeft
    sta ShapeLeft
    jsl FillBoxVector
    lda OuterBottom
    sec
    sbc PenHeight
    sta ShapeBottom
    lda OuterLeft
    sta ShapeLeft
    clc
    adc PenWidth
    sta ShapeRight
    lda OuterTop
    clc
    adc PenHeight
    sta ShapeTop
.else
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
.endif
    jsl FillBoxVector

    ;; There is no error.
    Done:
    jsl UnshieldCursorVector
    jsl UnlockClippingRegionsVector
    lda #0
    clc
    rtl
.endproc

.if ROM_VERSION != 3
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
.endif

;; Fills the part of a box that shows, line by line, through <FillBoxVector> and <FillShapeVector>.
.proc FillBox
    jsl ClipShapeVector
    jsr CopyClippedToShape
    bcc Visible
    rtl

    ;; A part of it shows.
    Visible:
    phb
.if ROM_VERSION = 3
    lda [RegionAData]
    ora [RegionBData]
    cmp #REGION_RECTANGLE_SIZE
    bne ByScans
    stz RegionsClip
    jsl ChooseSlabVector
    bcc FillPlainBox

    ;; Lets the scans of the regions and the pen's mask cut it.
    ByScans:
.endif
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

.if ROM_VERSION = 3
.include "QuickDrawBoxRom03.asm"
.endif
.endif

;; Returns to the caller's caller when the pen is hidden.
.proc ReturnIfPenHidden
    ldy #PORT_PEN_HIDDEN
    lda [Port],y
    bmi Hidden
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    ora #PORT_PEN_SHOWN
    sta <PortKnown,x
.endif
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

.if ROM_VERSION != 0
;; Finds the address of the line <ShapeTop> in the image, and makes its bank the data bank, which the caller keeps.
;; Out: LineNumber = the line, LinePlace = the address of the line
.proc FindFirstLine
.if ROM_VERSION = 3
    ; For the sign of the line's number.
    pea 0
    lda ShapeTop
    sta LineNumber
    sec
    sbc BoundsTop
    bpl HaveLine

    ; The image starts below the line: a word that isn't 0 says so.
    sta 1,s
    eor #$FFFF
    inc a

    ;; Has the lines from the image's start.
    HaveLine:
    sta LinePlace
    cmp #400
    bcs Multiply
    lda PortRowBytes
    cmp #160
    bne Multiply

    ; For a line of the screen: 32 times the line's number, and 128 times.
    lda LinePlace
    asl a
    asl a
    asl a
    asl a
    asl a
    sta LinePlace
    asl a
    asl a
    clc
    adc LinePlace
    pea 0
    pha
    bra HaveOffset

    ;; Multiplies the line's number by the size of a line.
    Multiply:
    pha
    pha
    pei (LinePlace)
    pei (PortRowBytes)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    bra HaveOffset

    ; Nothing uses these.
    .res 20, 0

    ;; Adds the image's address, or takes the distance from it.
    HaveOffset:
    lda 5,s
    bne Above
    pla
    clc
    adc PortImage
    sta LinePlace
    pla
    adc PortImage + 2
    and #$FF
    bra HavePlace

    ;; The line is above the image's start.
    Above:
    lda PortImage
    sec
    sbc 1,s
    sta LinePlace
    lda PortImage + 2
    sbc 3,s
    plx
    plx

    ;; Makes its bank the data bank.
    HavePlace:
    sta LinePlace + 2
    pla
    pei (LinePlace + 1)
    plb
.else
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
.endif
    plb
    rts
.endproc

;; Gets the words of the pattern and of the mask for the line. The pattern turns over for a mode with bit 15 set.
.proc PickPatternLine
    lda LineNumber
    and #7
    asl a
.if ROM_VERSION != 3
    bit PortScb - 1
    bmi HaveOffset
.endif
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
.if ROM_VERSION = 3
    pei (LinePlace + 1)
    plb
.else
    phb
    lda LinePlace + 1
    sta 0,s
.endif
    plb
    rts
.endproc
.endif

;; LineTo: draws a line from the pen to a point, and leaves the pen there.
;; Out: A = 0 or the error, carry = set for an error
.proc LineTo
    ;; The line of the end.
    NewLine = $09

    ;; The column of the end.
    NewColumn = $0B

    StartQuickDrawCall 4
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

    StartQuickDrawCall 4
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
.if ROM_VERSION = 3
    ; The same as in <CallRectangle>, with the pen's pattern and mask ready too.
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST | PORT_PEN_READY | PORT_MASK_READY | PORT_STATE_BITS
    cmp #PORT_FAST | PORT_PEN_READY | PORT_MASK_READY | PORT_STATE_BITS
    beq DrawLineAtOnce
.endif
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

.if ROM_VERSION = 3
;; Draws a line without the hook, when the pen isn't hidden, no region is open, and all is ready. An open
;; polygon isn't looked for.
;; Out: A = 0 or the error, carry = set for an error
.proc DrawLineAtOnce
    jsr ReturnIfPenEmpty
    phb
    ldy #PORT_PEN_MODE
    lda [Port],y
    sta DrawingMode
    jmp StdLine::HavePen
.endproc
.endif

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
.if ROM_VERSION = 3

    ;; The pen is ready.
    HavePen:
.endif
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
    PushRoom
    lda EndLeft
    sec
    sbc StartLeft
    pha
    lda EndTop
    sec
    sbc StartTop
    pha
.if ROM_VERSION = 3
    jsr DivideFixed
.else
    ldx #TOOL_FIX_RATIO
    jsl ToolDispatcher
.endif
    pla
    sta LineSlope
    pla
    sta LineSlope + 2
.if ROM_VERSION = 3
    lda LineSlope + 2
    sta PenSlope + 2
    lda LineSlope
    sta PenSlope
    lda PenHeight
    cmp #1
    beq HavePenSlope
    cmp #2
    beq DoubleSlope
    pha
    pha
.else
    PushRoom
    lda PenHeight
.endif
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
.if ROM_VERSION = 3
    bra HavePenSlope

    ;; For a pen of two lines it is twice the line's.
    DoubleSlope:
    asl PenSlope
    rol PenSlope + 2

    ;; Halves the line's slope.
    HavePenSlope:
.endif
    lda LineSlope + 2
    asl a
    lda LineSlope + 2
    ror a
.if ROM_VERSION = 3
    tay
    lda LineSlope
    ror a
    tax

    ; Moves the edges by half a line, to the middle of the start's pixels.
    clc
    adc SpanLeft
    sta SpanLeft
    tya
    adc SpanLeft + 2
    sta SpanLeft + 2
    clc
    txa
    adc SpanRight
    sta SpanRight
    tya
    adc SpanRight + 2
    sta SpanRight + 2
.else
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
.endif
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
.if ROM_VERSION != 3
    bra HaveEdges
.endif

    ;; Goes to the first line that shows.
    HaveEdges:
.if ROM_VERSION = 3
    ; Carry clear, on the stack, says that no region and no mask cuts the line.
    lda [RegionAData]
    ora [RegionBData]
    cmp #REGION_RECTANGLE_SIZE
    bne ByScans
    stz RegionsClip
    jsl ChooseSlabVector
    bcs ByScans

    ; <DrawPlainLine> looks at bit 14.
    cpx #MODE_COPY << 2
    beq CopyMode
    cpx #MODE_EXCLUSIVE_OR << 2
    bne Plain
    lda #%0100000000000000
    sta Work
    bra Plain

    ;; The mode is copy.
    CopyMode:
    lda #%1000000000000000
    sta Work
    bra Plain

    ;; Lets the scans of the regions and the pen's mask cut it.
    ByScans:
    jsl StartTwoScansVector
    jsl ChooseSlabVector
    bra KeepWay

    ;; Nothing cuts it.
    Plain:
    clc

    ;; Keeps which it is.
    KeepWay:
    php
.else
    jsl StartTwoScansVector
    jsl ChooseSlabVector
.endif
    lda ShapeTop
    cmp StartTop
    beq DrawLines
    sec

    ; Moves the edges by the lines that do not show.
    sbc StartTop
    PushRoom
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
.if ROM_VERSION = 0
    ; <FindFirstOffset> in line.
    lda ShapeTop
    sta LineNumber
    sec
    sbc BoundsTop
    PushRoom
    pha
    lda PortRowBytes
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    plx
    pla
    lda PortImage
    sta LinePlace
    phb
    lda PortImage + 1
    sta 0,s
    plb
.else
    jsr FindFirstLine
.endif
    lda ShapeLeft
    sta StartLeft
    lda ShapeBottom
    sta EndTop
    lda ShapeRight
    sta EndLeft
.if ROM_VERSION = 0
    txa

    ;; Goes to the line's address, by the bytes in A.
    MoveDown:
    clc
    adc LinePlace
    sta LinePlace
.else

    ; Nothing uses this.
    txa
.endif

.if ROM_VERSION = 3
    plp
    bcc DrawPlainLine
.endif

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
.if ROM_VERSION = 0
    PickPattern
.else
    jsr PickPatternLine
.endif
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
.if ROM_VERSION = 0
    lda PortRowBytes
    jmp MoveDown
.else
    jsr NextImageLine
    jmp NextLine
.endif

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

.if ROM_VERSION = 3
.include "QuickDrawLinesPlainRom03.asm"
.endif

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

.if ROM_VERSION = 3
;; Divides two integers and gives the ratio as a fixed-point number, as <FixRatio> does. It calls the
;; Toolbox's <LongDivide> only for a fraction.
;; In: 5,s = the dividend, 3,s = the divisor
;; Out: 3,s = the ratio, a long, in place of the space before the dividend: it is $7FFF in the high word for a divisor
;; of 0, and the low word isn't set; the two parameters are off the stack
.proc DivideFixed
    ;; The bits of the quotient, before the sign.
    Quotient = $01

    ;; The remainder.
    Remainder = $03

    ;; The divisor.
    Divisor = $09

    ;; The dividend.
    Dividend = $0B

    ;; The ratio.
    Ratio = $0D

    phd
    phx
    phx
    tsc
    tcd
    lda <Divisor
    bne HaveDivisor
    lda #$7FFF
    sta <Ratio + 2
    brl Return

    ;; Keeps the sign, and takes it from both.
    HaveDivisor:
    eor <Dividend
    pha
    lda <Dividend
    bpl DividendPositive
    eor #$FFFF
    inc a
    sta <Dividend

    ;; The dividend has no sign.
    DividendPositive:
    lda <Divisor
    bpl DivisorPositive
    eor #$FFFF
    inc a
    sta <Divisor

    ;; Neither has the divisor. Which is larger?
    DivisorPositive:
    cmp <Dividend
    bcs NotAboveOne
    stz <Quotient
    stz <Remainder
    lda <Dividend
    sta <Quotient
    ldy #16
    sec

    ;; Divides bit by bit.
    NextBit:
    rol <Quotient
    rol <Remainder
    sec
    lda <Remainder
    sbc <Divisor
    bcc BitDone
    sta <Remainder

    ;; Carry is the quotient's bit.
    BitDone:
    dey
    bne NextBit
    rol <Quotient
    bra HaveInteger

    ;; The ratio is one or less.
    NotAboveOne:
    beq One
    stz <Quotient
    lda <Dividend
    sta <Remainder
    bra HaveInteger

    ;; It is one.
    One:
    stz <Remainder
    lda #1
    sta <Quotient

    ;; Has the integer part. The remainder gives the fraction.
    HaveInteger:
    lda <Quotient
    sta <Ratio + 2
    stz <Ratio
    lda <Remainder
    beq HaveRatio
    pha
    pha
    pha
    pha
    pha
    pea 0
    pea 0
    lda <Divisor
    pha
    ldx #TOOL_LONG_DIVIDE
    jsl ToolDispatcher
    pla
    sta <Ratio
    pla
    pla
    pla

    ;; Gives it the sign.
    HaveRatio:
    pla
    bpl Return
    lda #0
    sec
    sbc <Ratio
    sta <Ratio
    lda #0
    sbc <Ratio + 2
    sta <Ratio + 2

    ;; Takes the parameters off the stack.
    Return:
    plx
    plx
    pld
    lda 1,s
    sta 5,s
    pla
    pla
    rts
.endproc
.endif
