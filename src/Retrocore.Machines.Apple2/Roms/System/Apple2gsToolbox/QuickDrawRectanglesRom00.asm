; retrocore: style=strict
;; QuickDraw II's rectangles in ROM 00 ($255C-$283A): the calls, and a routine for each verb. ROM 01 has one for all.

;; Finds the address of the image, and makes its bank the data bank, which the caller keeps. A bug of Apple's: only the
;; low word of the first line's offset counts, and the lines' addresses stay in this bank, so an image that crosses the
;; end of a bank is drawn in the wrong place.
;; Out: LineNumber = the line <ShapeTop>, LinePlace = the address of the image, A = the offset of the line
.macro FindFirstOffset
    lda ShapeTop
    sta LineNumber
    sec
    sbc BoundsTop
    PushRoom
    pha
    pei (PortRowBytes)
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
    txa
.endmacro

;; Gets the words of the pattern and of the mask for the line <LineNumber>. The pattern turns over for a mode with bit
;; 15 set.
.macro PickPattern
    .local HaveOffset
    .local HavePattern

    lda LineNumber
    and #7
    asl a
    bit PortScb - 1
    bmi HaveOffset
    asl a

    ; X is the offset of the line's words.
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
    bpl HavePattern
    lda LinePattern
    eor #$FFFF
    sta LinePattern
    lda LinePattern + 2
    eor #$FFFF
    sta LinePattern + 2
    HavePattern:
.endmacro

;; FrameRect: draws the frame of a rectangle with the pen.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameRect
    StartQuickDrawCall 4
    jsr ReadRectangle
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallRectangle
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; PaintRect: fills a rectangle with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintRect
    StartQuickDrawCall 4
    jsr ReadRectangle
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallRectangle
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; EraseRect: fills a rectangle with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseRect
    StartQuickDrawCall 4
    jsr ReadRectangle
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallRectangle
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; InvertRect: turns the pixels of a rectangle over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertRect
    StartQuickDrawCall 4
    jsr ReadRectangle
    ldx #VERB_INVERT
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

    ; The function has 8 bytes of parameters, a bug of Apple's when QuickDraw II has not started.
    StartQuickDrawCall 4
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
    dec a
    asl a
    tax
    jmp (RectangleFills,x)
.endproc

;; The routine that fills a rectangle for each verb after the frame.
RectangleFills:
    .word PaintRectangle, EraseRectangle, InvertRectangle, FillRectangle

;; Fills a rectangle with the pen's pattern, through <PaintRectangleVector>.
;; Out: A = 0, carry = clear
.proc PaintRectangle
    jsr ReturnIfPenHidden
    jsl PreparePenVector
    jsl LockPortRegionsVector
    jsl ClipShapeVector
    bcs Done
    jsr CopyClippedToShape
    jsl ShieldCursorVector
    jsl FillShapeVector
    jsl UnshieldCursorVector

    ;; There is no error.
    Done:
    jsl UnlockClippingRegionsVector
    lda #0
    clc
    rtl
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

;; Fills a rectangle with the background's pattern, through <EraseRectangleVector>.
;; Out: A = 0, carry = clear
.proc EraseRectangle
    jsr ReturnIfPenHidden
    jsl CopyPortHeadVector
    jsl LockPortRegionsVector
    jsl ClipShapeVector
    bcs Done
    jsr CopyClippedToShape
    jsl PrepareBackPatternVector
    jsl PreparePenMaskVector
    lda #MODE_COPY
    sta DrawingMode
    jsl ShieldCursorVector
    jsl FillShapeVector
    jsl UnshieldCursorVector

    ;; There is no error.
    Done:
    jsl UnlockClippingRegionsVector
    lda #0
    clc
    rtl
.endproc

;; Turns the pixels of a rectangle over, with a pattern of ones and exclusive OR, through <InvertRectangleVector>.
;; Out: A = 0, carry = clear
.proc InvertRectangle
    jsr ReturnIfPenHidden
    jsl CopyPortHeadVector
    jsl LockPortRegionsVector
    jsl ClipShapeVector
    bcs Done
    jsr CopyClippedToShape
    lda #$FFFF
    ldx #QUICKDRAW_PAGE_1

    ;; Sets a word of the pattern.
    NextWord:
    sta <PatternWork,x
    inx
    inx
    cpx #QUICKDRAW_PAGE_1 + 32
    bcc NextWord
    jsl PreparePenMaskVector
    lda #MODE_EXCLUSIVE_OR
    sta DrawingMode
    jsl ShieldCursorVector
    jsl FillShapeVector
    jsl UnshieldCursorVector

    ;; There is no error.
    Done:
    jsl UnlockClippingRegionsVector
    lda #0
    clc
    rtl
.endproc

;; Fills a rectangle with the pattern in <PatternWork>, through <FillRectangleVector>.
;; Out: A = 0, carry = clear
.proc FillRectangle
    jsr ReturnIfPenHidden
    jsl CopyPortHeadVector
    jsl LockPortRegionsVector
    jsl ClipShapeVector
    bcs Done
    jsr CopyClippedToShape
    lda BoundsLeft
    and #7
    tay
    jsl ShiftPatternVector
    jsl PreparePenMaskVector
    lda #MODE_COPY
    sta DrawingMode
    jsl ShieldCursorVector
    jsl FillShapeVector
    jsl UnshieldCursorVector

    ;; There is no error.
    Done:
    jsl UnlockClippingRegionsVector
    lda #0
    clc
    rtl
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
    FindFirstOffset

    ;; Draws a line.
    NextLine:
    clc
    adc LinePlace
    sta LinePlace
    PickPattern
    jsl NextTwoScansVector
    jsl DrawSlabVector
    lda LineNumber
    inc a
    cmp ShapeBottom
    bpl Done
    sta LineNumber
    lda PortRowBytes
    bra NextLine

    ;; Has all lines.
    Done:
    plb
    rtl
.endproc
