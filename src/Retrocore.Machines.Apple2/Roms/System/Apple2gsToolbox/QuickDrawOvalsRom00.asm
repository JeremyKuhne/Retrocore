; retrocore: style=strict
;; The calls for ovals, rounded rectangles and arcs in ROM 00 ($88CA-$8B87).

; This ROM has the lines of ovals only for regions (<StartOval>). So it draws all these shapes as rectangles.

;; FrameOval: draws the frame of an oval with the pen, inside of its rectangle. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameOval
    StartQuickDrawCall 4
    jsr ReadRectangle
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallOval
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; PaintOval: fills an oval with the pen's pattern. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintOval
    StartQuickDrawCall 4
    jsr ReadRectangle
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallOval
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; EraseOval: fills an oval with the background's pattern. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseOval
    StartQuickDrawCall 4
    jsr ReadRectangle
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallOval
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; InvertOval: turns the pixels of an oval over. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertOval
    StartQuickDrawCall 4
    jsr ReadRectangle
    ldx #VERB_INVERT
    jsl FIRMWARE_BANK + CallOval
    tax
    jmp ReturnBusy4::PullPageWithError
.endproc

;; FillOval: fills an oval with a pattern. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc FillOval
    ;; The address of the pattern.
    Pattern = $09

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsl ReadPatternVector

    ; <ReadRectangle> wants the rectangle's address in the pattern's place.
    lda Rectangle,s
    sta Pattern,s
    lda Rectangle + 2,s
    sta Pattern + 2,s
    jsr ReadRectangle
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallOval
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; Goes to the standard procedure of ovals: the vector or the program's own.
;; In: X = the verb
.proc CallOval
    stx Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdOvalVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #16
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Draws an oval, through <StdOvalVector>: only an open region gets its shape.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing of a frame shows
.proc StdOval
    lda ShapeRight
    sec
    sbc ShapeLeft
    sta OvalWidth
    lda ShapeBottom
    sec
    sbc ShapeTop
    sta OvalHeight
    lda #SHAPE_OVAL
    jsl ShapeHookVector
    bcc Draw
    rtl

    ;; The hook has nothing against it.
    Draw:
    lda Verb
    bne NotFrame

    ; With a region open, the frame adds the oval to it first, and is then drawn too.
    jsr FindOpenRegion
    bcc DrawFrame
    jsl AddOvalToRegionVector
    bcc DrawFrame
    rtl

    ;; Goes to the verb's routine.
    NotFrame:
    dec a
    asl a
    tax
    jmp (Routines,x)

    ;; The routine of each verb but the frame's.
    Routines:
    .word DrawPaint, DrawErase, DrawInvert, DrawFill

    ;; Draws the frame of the rectangle.
    DrawFrame:
    jml FrameRectangleVector

    ;; Paints the rectangle.
    DrawPaint:
    jml PaintRectangleVector

    ;; Erases the rectangle.
    DrawErase:
    jml EraseRectangleVector

    ;; Inverts the rectangle.
    DrawInvert:
    jml InvertRectangleVector

    ;; Fills the rectangle.
    DrawFill:
    jml FillRectangleVector
.endproc

;; FrameArc: draws the frame of a part of an oval, like a piece of pie, with the pen, inside of its rectangle. This ROM
;; draws the whole rectangle's.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameArc
    ;; The angle of the arc, in degrees.
    GivenAngle = $09

    ;; The angle where it starts.
    GivenStart = $0B

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsr ReadAngles
    lda Rectangle,s
    sta GivenAngle,s
    lda Rectangle + 2,s
    sta GivenStart,s
    jsr ReadRectangle
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallArc
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; PaintArc: fills a part of an oval, like a piece of pie, with the pen's pattern. This ROM does it to the whole
;; rectangle.
;;
;; A bug of Apple's: it calls the standard procedure of rectangles, so the program's own one for arcs doesn't see it.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintArc
    ;; The angle of the arc, in degrees.
    GivenAngle = $09

    ;; The angle where it starts.
    GivenStart = $0B

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsr ReadAngles
    lda Rectangle,s
    sta GivenAngle,s
    lda Rectangle + 2,s
    sta GivenStart,s
    jsr ReadRectangle
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallRectangle
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; EraseArc: fills a part of an oval, like a piece of pie, with the background's pattern. This ROM does it to the whole
;; rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseArc
    ;; The angle of the arc, in degrees.
    GivenAngle = $09

    ;; The angle where it starts.
    GivenStart = $0B

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsr ReadAngles
    lda Rectangle,s
    sta GivenAngle,s
    lda Rectangle + 2,s
    sta GivenStart,s
    jsr ReadRectangle
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallArc
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; InvertArc: turns the pixels of a part of an oval, like a piece of pie, over. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertArc
    ;; The angle of the arc, in degrees.
    GivenAngle = $09

    ;; The angle where it starts.
    GivenStart = $0B

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsr ReadAngles
    lda Rectangle,s
    sta GivenAngle,s
    lda Rectangle + 2,s
    sta GivenStart,s
    jsr ReadRectangle
    ldx #VERB_INVERT
    jsl FIRMWARE_BANK + CallArc
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; FillArc: fills a part of an oval, like a piece of pie, with a pattern. This ROM does it to the whole rectangle.
;;
;; A bug of Apple's: it reads the angles from the place of the pattern's address, and leaves that as the address of the
;; rectangle. So it fills the rectangle that the pattern's bytes make.
;; Out: A = 0 or the error, carry = set for an error
.proc FillArc
    ;; The address of the pattern.
    Pattern = $09

    ;; The angle of the arc, in degrees.
    GivenAngle = $0D

    ;; The angle where it starts.
    GivenStart = $0F

    ;; The address of the oval's rectangle.
    Rectangle = $11

    StartQuickDrawCall 12
    jsl ReadPatternVector
    lda Pattern,s
    sta StartAngle
    lda Pattern + 2,s
    sta ArcAngle
    lda GivenAngle,s
    sta Rectangle,s
    lda GivenStart,s
    sta Rectangle + 2,s
    jsr ReadRectangle
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallArc
    tax
    jmp ReturnBusy12::PullPageWithError
.endproc

;; Gets the angles of an arc. Nothing uses them.
.proc ReadAngles
    ;; The angle of the arc, in degrees.
    GivenAngle = $0B

    ;; The angle where it starts.
    GivenStart = $0D

    lda GivenAngle,s
    sta ArcAngle
    lda GivenStart,s
    sta StartAngle
    rts
.endproc

;; Goes to the standard procedure of arcs: the vector or the program's own.
;;
;; The vector goes to <StdRect>, as this ROM has no `StdArc`.
;; In: X = the verb
.proc CallArc
    stx Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdArcVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #20
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; FrameRRect: draws the frame of a rounded rectangle with the pen, inside of its rectangle. This ROM draws the whole
;; rectangle's.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameRRect
    ;; The height of an oval of the corners.
    CornerHeight = $09

    ;; The width of that oval.
    CornerWidth = $0B

    ;; The address of the rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsr ReadCorners
    lda Rectangle,s
    sta CornerHeight,s
    lda Rectangle + 2,s
    sta CornerWidth,s
    jsr ReadRectangle
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; PaintRRect: fills a rounded rectangle with the pen's pattern. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintRRect
    ;; The height of an oval of the corners.
    CornerHeight = $09

    ;; The width of that oval.
    CornerWidth = $0B

    ;; The address of the rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsr ReadCorners
    lda Rectangle,s
    sta CornerHeight,s
    lda Rectangle + 2,s
    sta CornerWidth,s
    jsr ReadRectangle
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; EraseRRect: fills a rounded rectangle with the background's pattern. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseRRect
    ;; The height of an oval of the corners.
    CornerHeight = $09

    ;; The width of that oval.
    CornerWidth = $0B

    ;; The address of the rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsr ReadCorners
    lda Rectangle,s
    sta CornerHeight,s
    lda Rectangle + 2,s
    sta CornerWidth,s
    jsr ReadRectangle
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; InvertRRect: turns the pixels of a rounded rectangle over. This ROM does it to the whole rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertRRect
    ;; The height of an oval of the corners.
    CornerHeight = $09

    ;; The width of that oval.
    CornerWidth = $0B

    ;; The address of the rectangle.
    Rectangle = $0D

    StartQuickDrawCall 8
    jsr ReadCorners
    lda Rectangle,s
    sta CornerHeight,s
    lda Rectangle + 2,s
    sta CornerWidth,s
    jsr ReadRectangle
    ldx #VERB_INVERT
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    jmp ReturnBusy8::PullPageWithError
.endproc

;; FillRRect: fills a rounded rectangle with a pattern.
;;
;; A bug of Apple's: <StdRRect> draws the frame instead.
;; Out: A = 0 or the error, carry = set for an error
.proc FillRRect
    ;; The address of the pattern.
    Pattern = $09

    ;; The height of an oval of the corners.
    CornerHeight = $0D

    ;; The width of that oval.
    CornerWidth = $0F

    ;; The address of the rectangle.
    Rectangle = $11

    StartQuickDrawCall 12
    jsl ReadPatternVector
    lda CornerHeight,s
    sta OvalHeight
    lda CornerWidth,s
    sta OvalWidth
    lda Rectangle,s
    sta Pattern,s
    lda Rectangle + 2,s
    sta Pattern + 2,s
    jsr ReadRectangle
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    jmp ReturnBusy12::PullPageWithError
.endproc

;; Copies the size of the corners to <OvalWidth> and <OvalHeight>.
.proc ReadCorners
    ;; The height of an oval of the corners.
    CornerHeight = $0B

    ;; The width of that oval.
    CornerWidth = $0D

    lda CornerHeight,s
    sta OvalHeight
    lda CornerWidth,s
    sta OvalWidth
    rts
.endproc

;; Goes to the standard procedure of rounded rectangles: the vector or the program's own.
;; In: X = the verb
.proc CallRoundRectangle
    stx Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdRRectVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #12
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Draws a rounded rectangle, through <StdRRectVector>: only an open region gets its shape.
;;
;; A bug of Apple's: the verb to fill draws the frame, with the pen's pattern.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing of a frame shows
.proc StdRRect
    lda #SHAPE_ROUND_RECTANGLE
    jsl ShapeHookVector
    bcc Draw
    rtl

    ;; The hook has nothing against it.
    Draw:
    lda Verb
    bne NotFrame

    ; With a region open, the frame adds the shape to it first, and is then drawn too.
    jsr FindOpenRegion
    bcc DrawFrame
    jsl AddOvalToRegionVector
    bcc DrawFrame
    rtl

    ;; Goes to the verb's routine.
    NotFrame:
    dec a
    asl a
    tax
    jmp (Routines,x)

    ;; The routine of each verb but the frame's.
    Routines:
    .word DrawPaint, DrawErase, DrawInvert, FrameRectangle

    ;; Draws the frame of the rectangle.
    DrawFrame:
    jml FrameRectangleVector

    ;; Paints the rectangle.
    DrawPaint:
    jml PaintRectangleVector

    ;; Erases the rectangle.
    DrawErase:
    jml EraseRectangleVector

    ;; Inverts the rectangle.
    DrawInvert:
    jml InvertRectangleVector
.endproc

;; SetArcRot: sets the rotation of arcs, which is not used.
;; Out: A = 0, carry = clear
.proc SetArcRot
    ldy #PORT_ARC_ROTATION
    jmp SetPortWord
.endproc

;; GetArcRot: gives the rotation of arcs, which is not used.
;; Out: A = 0, carry = clear
.proc GetArcRot
    ldy #PORT_ARC_ROTATION
    jmp GetPortWord
.endproc
