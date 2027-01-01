; retrocore: style=strict
;; The calls for ovals, rounded rectangles and arcs ($8064-$84BC).

;; FrameOval: draws the frame of an oval with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameOval
    ;; The address of the oval's rectangle.
    Rectangle = $09

    ;; The height of the oval. Nothing reads it.
    OvalHeight = $B0

    ;; The width of the oval. Nothing reads it.
    OvalWidth = $AE

    jsr StartCall
    jsr ReadShape
    sec
    lda ShapeBottom
    sbc ShapeTop
    sta OvalHeight
    sec
    lda ShapeRight
    sbc ShapeLeft
    sta OvalWidth
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallOval
    tax
    ldy #4
    jmp EndBusyCall::WithError
.endproc

;; PaintOval: fills an oval with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintOval
    ;; The address of the oval's rectangle.
    Rectangle = $09

    jsr StartCall
    jsr ReadShape
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallOval
    tax
    ldy #4
    jmp EndBusyCall::WithError
.endproc

;; EraseOval: fills an oval with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseOval
    ;; The address of the oval's rectangle.
    Rectangle = $09

    jsr StartCall
    jsr ReadShape
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallOval
    tax
    ldy #4
    jmp EndBusyCall::WithError
.endproc

;; InvertOval: turns the pixels of an oval over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertOval
    ;; The address of the oval's rectangle.
    Rectangle = $09

    jsr StartCall
    jsr ReadShape
    ldx #VERB_INVERT
    jsl FIRMWARE_BANK + CallOval
    tax
    ldy #4
    jmp EndBusyCall::WithError
.endproc

;; FillOval: fills an oval with a pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc FillOval
    ;; The address of the pattern.
    Pattern = $09

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    jsr StartCall
    jsl ReadPatternVector

    ; <ReadShape> wants the rectangle's address in the pattern's place.
    lda Rectangle,s
    sta Pattern,s
    lda Rectangle + 2,s
    sta Pattern + 2,s
    jsr ReadShape
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallOval
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; Goes to the standard procedure of ovals: the vector or the program's own.
;; In: X = the verb
.proc CallOval
    stx Verb
.if ROM_VERSION != 3
    jsr FindProcedures
    bcs OwnProcedure
.endif

    ; All of the oval, whose round corners are the whole rectangle.
    lda #360
    sta ArcAngle
    stz StartAngle
    ldx #QUICKDRAW_PAGE_2
    sec
    lda ShapeBottom
    sbc ShapeTop
    sta OVAL_HEIGHT,x
    sec
    lda ShapeRight
    sbc ShapeLeft
    sta OVAL_WIDTH,x
.if ROM_VERSION = 3
    jsr FindProcedures
    bcs OwnProcedure
.else
    lda #SHAPE_OVAL
.endif
.if ROM_VERSION = 3
    jml StdOvalVector
.else
    jml DrawArcShapeVector
.endif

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

;; Draws an arc, through <StdArcVector>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
.proc StdArc
    lda #SHAPE_ARC
    bra DrawArcShape
.endproc

;; Draws an oval, through <StdOvalVector>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
.proc StdOval
    lda #SHAPE_OVAL
    bra DrawArcShape
.endproc

;; Draws a rounded rectangle, through <StdRRectVector>. Goes on into <DrawArcShape>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
.proc StdRRect
    lda #SHAPE_ROUND_RECTANGLE
.endproc

;; Draws an oval, a rounded rectangle or an arc, through <DrawArcShapeVector>.
;; In: A = the kind of shape, Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
.proc DrawArcShape
    sta Shape
    jsl ShapeHookVector
    bcc Draw
    rtl

    ;; The hook has nothing against it.
    Draw:
    stz SpanStart
    lda Verb
    bne NotFrame
    lda Shape

    ; An arc does not add to an open region.
    cmp #SHAPE_ARC
    beq Frame
    jsr FindOpenRegion
    bcc Frame
    jsl AddOvalToRegionVector
    bcc Frame
    rtl

    ;; Draws the frame.
    Frame:
    inc SpanStart
    brl FrameArcShape

    ;; Fills the shape.
    NotFrame:
    jmp DrawShape
.endproc

;; FrameRRect: draws the frame of a rounded rectangle with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameRRect
    ;; The height of an oval of the corners.
    CornerHeight = $09

    ;; The width of that oval.
    CornerWidth = $0B

    ;; The address of the rectangle.
    Rectangle = $0D

    ;; The height of the corners. Nothing reads it.
    OvalHeight = $B0

    ;; The width of the corners. Nothing reads it.
    OvalWidth = $AE

    jsr StartCall
    jsr ReadCorners
    ldx #QUICKDRAW_PAGE_2
    lda OVAL_HEIGHT,x
    sta OvalHeight
    lda OVAL_WIDTH,x
    sta OvalWidth
    lda Rectangle,s
    sta CornerHeight,s
    lda Rectangle + 2,s
    sta CornerWidth,s
    jsr ReadShape
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; PaintRRect: fills a rounded rectangle with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintRRect
    ;; The height of an oval of the corners.
    CornerHeight = $09

    ;; The width of that oval.
    CornerWidth = $0B

    ;; The address of the rectangle.
    Rectangle = $0D

    jsr StartCall
    jsr ReadCorners
    lda Rectangle,s
    sta CornerHeight,s
    lda Rectangle + 2,s
    sta CornerWidth,s
    jsr ReadShape
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; EraseRRect: fills a rounded rectangle with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseRRect
    ;; The height of an oval of the corners.
    CornerHeight = $09

    ;; The width of that oval.
    CornerWidth = $0B

    ;; The address of the rectangle.
    Rectangle = $0D

    jsr StartCall
    jsr ReadCorners
    lda Rectangle,s
    sta CornerHeight,s
    lda Rectangle + 2,s
    sta CornerWidth,s
    jsr ReadShape
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; InvertRRect: turns the pixels of a rounded rectangle over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertRRect
    ;; The height of an oval of the corners.
    CornerHeight = $09

    ;; The width of that oval.
    CornerWidth = $0B

    ;; The address of the rectangle.
    Rectangle = $0D

    jsr StartCall
    jsr ReadCorners
    lda Rectangle,s
    sta CornerHeight,s
    lda Rectangle + 2,s
    sta CornerWidth,s
    jsr ReadShape
    ldx #VERB_INVERT
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; FillRRect: fills a rounded rectangle with a pattern.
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

    jsr StartCall
    jsl ReadPatternVector
    ldx #QUICKDRAW_PAGE_2
    lda CornerHeight,s
    sta OVAL_HEIGHT,x
    lda CornerWidth,s
    sta OVAL_WIDTH,x
    lda Rectangle,s
    sta Pattern,s
    lda Rectangle + 2,s
    sta Pattern + 2,s
    jsr ReadShape
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallRoundRectangle
    tax
    ldy #12
    jmp EndBusyCall::WithError
.endproc

;; Goes to the standard procedure of rounded rectangles: the vector or the program's own.
;; In: X = the verb
.proc CallRoundRectangle
    stx Verb
.if ROM_VERSION != 3
    jsr FindProcedures
    bcs OwnProcedure
.endif
    lda #360
    sta ArcAngle
    stz StartAngle
.if ROM_VERSION = 3
    jsr FindProcedures
    bcs OwnProcedure
.else
    lda #SHAPE_ROUND_RECTANGLE
.endif
.if ROM_VERSION = 3
    jml StdRRectVector
.else
    jml DrawArcShapeVector
.endif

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

;; FrameArc: draws the frame of a part of an oval, like a piece of pie, with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
.proc FrameArc
    ;; The angle of the arc, in degrees.
    GivenAngle = $09

    ;; The angle where it starts.
    GivenStart = $0B

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    jsr StartCall
    jsr ReadAngles
    lda Rectangle,s
    sta GivenAngle,s
    lda Rectangle + 2,s
    sta GivenStart,s
    jsr ReadShape
    ldx #VERB_FRAME
    jsl FIRMWARE_BANK + CallArc
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; PaintArc: fills a part of an oval, like a piece of pie, with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintArc
    ;; The angle of the arc, in degrees.
    GivenAngle = $09

    ;; The angle where it starts.
    GivenStart = $0B

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    jsr StartCall
    jsr ReadAngles
    lda Rectangle,s
    sta GivenAngle,s
    lda Rectangle + 2,s
    sta GivenStart,s
    jsr ReadShape
    ldx #VERB_PAINT
    jsl FIRMWARE_BANK + CallArc
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; EraseArc: fills a part of an oval, like a piece of pie, with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
.proc EraseArc
    ;; The angle of the arc, in degrees.
    GivenAngle = $09

    ;; The angle where it starts.
    GivenStart = $0B

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    jsr StartCall
    jsr ReadAngles
    lda Rectangle,s
    sta GivenAngle,s
    lda Rectangle + 2,s
    sta GivenStart,s
    jsr ReadShape
    ldx #VERB_ERASE
    jsl FIRMWARE_BANK + CallArc
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; InvertArc: turns the pixels of a part of an oval, like a piece of pie, over.
;; Out: A = 0 or the error, carry = set for an error
.proc InvertArc
    ;; The angle of the arc, in degrees.
    GivenAngle = $09

    ;; The angle where it starts.
    GivenStart = $0B

    ;; The address of the oval's rectangle.
    Rectangle = $0D

    jsr StartCall
    jsr ReadAngles
    lda Rectangle,s
    sta GivenAngle,s
    lda Rectangle + 2,s
    sta GivenStart,s
    jsr ReadShape
    ldx #VERB_INVERT
    jsl FIRMWARE_BANK + CallArc
    tax
    ldy #8
    jmp EndBusyCall::WithError
.endproc

;; FillArc: fills a part of an oval, like a piece of pie, with a pattern.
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

    jsr StartCall
    jsl ReadPatternVector
    lda GivenStart,s
    sta StartAngle
    lda GivenAngle,s
    sta ArcAngle
    lda Rectangle,s
    sta Pattern,s
    lda Rectangle + 2,s
    sta Pattern + 2,s
    jsr ReadShape
    ldx #VERB_FILL
    jsl FIRMWARE_BANK + CallArc
    tax
    ldy #12
    jmp EndBusyCall::WithError
.endproc

;; Goes to the standard procedure of arcs: the vector or the program's own.
;; In: X = the verb
.proc CallArc
    stx Verb
.if ROM_VERSION != 3
    jsr FindProcedures
    bcs OwnProcedure
.endif
    ldx #QUICKDRAW_PAGE_2
    sec
    lda ShapeBottom
    sbc ShapeTop
    sta OVAL_HEIGHT,x
    sec
    lda ShapeRight
    sbc ShapeLeft
    sta OVAL_WIDTH,x
.if ROM_VERSION = 3
    jsr FindProcedures
    bcs OwnProcedure
.else
    lda #SHAPE_ARC
.endif
.if ROM_VERSION = 3
    jml StdArcVector
.else
    jml DrawArcShapeVector
.endif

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

;; Copies the caller's rectangle to <ShapeTop> and to the oval's record.
.proc ReadShape
    ;; The address of the rectangle.
    Rectangle = $0B

    lda Rectangle,s
    sta Work
    lda Rectangle + 2,s
    sta Work + 2
    ldx #QUICKDRAW_PAGE_2 + 6
    ldy #6

    ;; Copies a word.
    NextWord:
    phx
    tyx
    lda [Work],y
    sta ShapeTop,x
    plx
    sta OVAL_TOP,x
    dex
    dex
    dey
    dey
    bpl NextWord
    rts
.endproc

;; Copies the size of the corners to the oval's record.
.proc ReadCorners
    ;; The height of an oval of the corners.
    CornerHeight = $0B

    ;; The width of that oval.
    CornerWidth = $0D

    ldx #QUICKDRAW_PAGE_2
    lda CornerHeight,s
    sta OVAL_HEIGHT,x
    lda CornerWidth,s
    sta OVAL_WIDTH,x
    rts
.endproc

;; Gets the angles of an arc.
.proc ReadAngles
    ;; The angle of the arc, in degrees.
    GivenAngle = $0B

    ;; The angle where it starts.
    GivenStart = $0D

    lda GivenStart,s
    sta StartAngle
    lda GivenAngle,s
    sta ArcAngle
    rts
.endproc

;; Finds the angle of a line, through <SlopeToAngleVector>. Nothing in the ROM calls it.
;; In: SlopeToAngle::Slope = the columns for one line up, a fixed-point number
;; Out: SlopeToAngle::Angle = the angle in degrees
.proc SlopeToAngle
    ;; The angle, in degrees from the top, clockwise.
    Angle = $2A

    ;; Not 0 when the slope is negative, or in <AngleToSlope> for an angle above 90 degrees.
    IsMirrored = $2C

    ;; The slope of the line.
    Slope = $2E

    ;; The tangent of the angle.
    Tangent = $E2

    stz IsMirrored

    ; This gets the sign, but the slope's high word stays doubled.
    asl Slope + 2
    rol IsMirrored
    beq Positive
    lda Slope
    eor #$FFFF
    inc a
    sta Slope
    beq HaveLow
    dec Slope + 2

    ;; The high word.
    HaveLow:
    lda Slope + 2
    eor #$FFFF
    sta Slope + 2

    ;; Lowers the slope a little, for rounding.
    Positive:
    sec
    lda Slope
    sbc #500
    bcs HaveSlope
    dec Slope + 2

    ;; Tries all angles from 0 on.
    HaveSlope:
    stz Angle
    bra Compare

    ;; The next angle.
    NextAngle:
    inc Angle

    ;; Is its tangent as large as the slope?
    Compare:
    jsr FindTangent
    lda Tangent + 2
    cmp Slope + 2
    bmi NextAngle
    bne HaveAngle
    lda Tangent
    cmp Slope
    bmi NextAngle

    ;; Is it on the other side?
    HaveAngle:
    lda IsMirrored
    beq Done
    sec
    lda #180
    sbc Angle
    sta Angle

    ;; Returns.
    Done:
    rtl
.endproc

;; Finds the slope of a line, through <AngleToSlopeVector>.
;; In: SlopeToAngle::Angle = the angle in degrees
;; Out: SlopeToAngle::Tangent = the columns for one line down, a fixed-point number
.proc AngleToSlope
    lda SlopeToAngle::Angle
    bra CheckLarge

    ;; Takes a half turn away.
    TooLarge:
    sec
    sbc #180

    ;; Is the angle a half turn or more?
    CheckLarge:
    cmp #180
    bpl TooLarge
    tax
    bpl InHalfTurn

    ;; Adds a half turn.
    TooSmall:
    clc
    adc #180
    bmi TooSmall

    ;; The angle is from 0 to 179.
    InHalfTurn:
    sta SlopeToAngle::Angle
    stz SlopeToAngle::IsMirrored
    cmp #91
    bmi HaveAngle
    inc SlopeToAngle::IsMirrored
    sec
    sbc #180
    eor #$FFFF
    inc a
    sta SlopeToAngle::Angle

    ;; Gets the tangent.
    HaveAngle:
    jsr FindTangent
    lda SlopeToAngle::IsMirrored
    bne Done
    lda SlopeToAngle::Tangent
    eor #$FFFF
    inc a
    sta SlopeToAngle::Tangent
    bne HaveLow
    dec SlopeToAngle::Tangent + 2

    ;; The line goes to the left.
    HaveLow:
    lda SlopeToAngle::Tangent + 2
    eor #$FFFF
    sta SlopeToAngle::Tangent + 2

    ;; Returns.
    Done:
    rtl
.endproc

;; Finds the tangent of an angle from 0 to 90 degrees.
;; In: SlopeToAngle::Angle = the angle
;; Out: SlopeToAngle::Tangent = the tangent, a fixed-point number
.proc FindTangent
    lda #90
    cmp SlopeToAngle::Angle
    bne NotUpright
    lda #$3FFF
    sta SlopeToAngle::Tangent + 2
    lda #$FFFF
    sta SlopeToAngle::Tangent
    rts

    ;; Finds the whole part: 0 below 45 degrees, and 1 below 64.
    NotUpright:
    stz SlopeToAngle::Tangent + 2
    lda SlopeToAngle::Angle
    cmp #45
    bmi HaveWhole
    inc SlopeToAngle::Tangent + 2
    cmp #64
    bmi HaveWhole
    tax
    lda l:FIRMWARE_BANK + TangentWholes - 60,x
    and #$FF
    sta SlopeToAngle::Tangent + 2
    lda SlopeToAngle::Angle

    ;; The fraction.
    HaveWhole:
    asl a
    tax
    lda l:FIRMWARE_BANK + TangentFractions,x
    sta SlopeToAngle::Tangent
    rts
.endproc

;; The whole part of the tangent for 60 to 89 degrees.
TangentWholes:
    .byte 1, 1, 1, 1, 2, 2, 2, 2, 2, 2
    .byte 2, 2, 3, 3, 3, 3, 4, 4, 4, 5
    .byte 5, 6, 7, 8, 9, 11, 14, 19, 28, 57

;; The fraction of the tangent for 0 to 90 degrees.
TangentFractions:
    .word $0000, $0478, $08F1, $0D6B, $11E7, $1666, $1AE8, $1F6F, $23FA, $288C
    .word $2D24, $31C3, $366A, $3B1A, $3FD4, $4498, $4968, $4E44, $532E, $5826
    .word $5D2D, $6245, $676E, $6CAA, $71FB, $7760, $7CDC, $8270, $881E, $8DE7
    .word $93CD, $99D2, $9FF7, $A640, $ACAD, $B341, $B9FF, $C0E9, $C802, $CF4E
    .word $D6CF, $DE8A, $E681, $EEB9, $F737, $0000, $0919, $1287, $1C51, $267F
    .word $3117, $3C22, $47AA, $53B9, $605B, $6D98, $7B89, $8A35, $99AF, $AA0E
    .word $BB68, $CDD6, $E177, $F66E, $0CE1, $24FE, $3EFC, $5B19, $799F, $9AE7
    .word $BF5B, $E77A, $13E3, $4556, $7CC7, $BB68, $02C2, $54DB, $B462, $2501
    .word $ABD9, $5051, $1D88, $24F3, $83AD, $6E17, $4CF5, $14BD, $A2D7, $4A30
    .word $FFFF
