; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's angles ($40B790-$40B981 and $415F00-$4160F1)
;;
;; An angle goes clockwise from straight up, in degrees. A slope is how far across a line goes for each point down, so
;; it is negative to the upper right: the tangent with the other sign. *Inside Macintosh*, Volume III (INSIDEMAC3),
;; lists the calls.

;; How much more than the tangent of an angle a slope can be to still get the angle, of 65536.
SLOPE_LEEWAY = 500

;; The first angle whose tangent has its whole part in <TangentWholes>.
FIRST_WHOLE = 63

;; The parameters of <PtToAngle>, from A6.
.enum PointAngleCall
    ;; Where to write the angle, a word.
    ANGLE = 8
    ;; The point.
    POINT = 12
    ;; The rectangle.
    RECTANGLE = 16
.endenum

;; Gets the angle of a slope: the AngleFromSlope trap. It tries one angle after the other.
;; In: 4(a7) = the slope, a fixed-point number
;; Out: a7 = after the slope, (a7) = the angle, 0 to 180, a word
;; Keeps: d3-d7, a1-a6
.proc AngleFromSlope
    move.l [4,a7],d0
    smi d2
    bpl Positive
    neg.l d0
    Positive:
    subi.l #SLOPE_LEEWAY,d0
    move.l d0,[4,a7]
    lea [Compare,pc],a0
    moveq #-1,d1
    NextAngle:
    addq.w #1,d1
    move.w d1,d0
    clr.l -[a7]
    bra SlopeFromAngle::GetTangent
    Compare:
    move.l [8,a7],d0 ; the slope, over the tangent and the return address
    cmp.l [a7]+,d0
    bgt NextAngle
    move.w #2 * QUARTER_TURN,d0
    sub.w d1,d0
    tst.b d2
    bpl HasAngle
    move.w d1,d0
    HasAngle:
    move.l [a7]+,[a7]
    move.w d0,[4,a7]
    rts
.endproc

;; Gets the slope of an angle: the SlopeFromAngle trap.
;; In: 4(a7) = the angle, in degrees, a word
;; Out: a7 = after the angle, (a7) = the slope, a fixed-point number, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc SlopeFromAngle
    movea.l [a7]+,a0
    move.w [a7]+,d0
    ext.l d0
    divs #2 * QUARTER_TURN,d0
    swap d0
    tst.w d0
    bpl InHalfTurn
    addi.w #2 * QUARTER_TURN,d0

    ; A set highest bit is for a negative result.
    InHalfTurn:
    move.w #$8000,[a7]

    ; <AngleFromSlope> comes here with D0 = an angle, A0 = where to go after, and the result's room set to 0, so that it
    ; gets the tangent of up to a quarter of a turn as it is.
    GetTangent:
    cmpi.w #QUARTER_TURN,d0
    ble InQuarter
    clr.w [a7]
    subi.w #2 * QUARTER_TURN,d0
    neg.w d0
    InQuarter:
    cmpi.w #45,d0 ; the first tangent that isn't less than 1
    blt AddFraction
    addq.w #1,[a7]
    cmpi.w #FIRST_WHOLE + 1,d0 ; and the first of 2 or more
    blt AddFraction
    move.b [TangentWholes - FIRST_WHOLE,pc,d0.w],[1,a7]
    bpl AddFraction
    ori.b #$7F,[a7] ; a quarter of a turn: the largest number
    AddFraction:
    add.w d0,d0
    move.w [TangentFractions,pc,d0.w],[2,a7]
    bclr #7,[a7]
    beq Return
    neg.l [a7]
    Return:
    jmp [a0]
.endproc

;; The whole parts of the tangents from <FIRST_WHOLE> to 90 degrees.
TangentWholes:
    .byte 1, 2, 2, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 4
    .byte 4, 4, 5, 5, 6, 7, 8, 9, 11, 14, 19, 28, 57, 255

;; The fractions of the tangents of 0 to 90 degrees.
TangentFractions:
    .byte $00, $00, $04, $78, $08, $F1, $0D, $6B, $11, $E7, $16, $66, $1A, $E8, $1F, $6F, $23, $FA, $28, $8C ; 0
    .byte $2D, $24, $31, $C3, $36, $6A, $3B, $1A, $3F, $D4, $44, $98, $49, $68, $4E, $44, $53, $2E, $58, $26 ; 10
    .byte $5D, $2D, $62, $45, $67, $6E, $6C, $AA, $71, $FB, $77, $60, $7C, $DC, $82, $70, $88, $1E, $8D, $E7 ; 20
    .byte $93, $CD, $99, $D2, $9F, $F7, $A6, $40, $AC, $AD, $B3, $41, $B9, $FF, $C0, $E9, $C8, $02, $CF, $4E ; 30
    .byte $D6, $CF, $DE, $8A, $E6, $81, $EE, $B9, $F7, $37, $00, $00, $09, $19, $12, $87, $1C, $51, $26, $7F ; 40
    .byte $31, $17, $3C, $22, $47, $AA, $53, $B9, $60, $5B, $6D, $9B, $7B, $89, $8A, $35, $99, $AF, $AA, $0E ; 50
    .byte $BB, $68, $CD, $D6, $E1, $77, $F6, $6E, $0C, $E1, $24, $FE, $3E, $FC, $5B, $19, $79, $9F, $9A, $E7 ; 60
    .byte $BF, $5B, $E7, $7A, $13, $E3, $45, $56, $7C, $C7, $BB, $68, $02, $C2, $54, $DB, $B4, $62, $25, $01 ; 70
    .byte $AB, $D9, $50, $51, $1D, $88, $24, $F3, $83, $AD, $6E, $17, $4C, $F5, $14, $BD, $A2, $D7, $4A, $30 ; 80
    .byte $FF, $FF ; 90

;; Gets the angle from the middle of a rectangle to a point: the PtToAngle trap. 45 degrees is the direction of the
;; rectangle's top right corner, whatever its shape.
;; In: 4(a7) = where to write the angle, a word, 8(a7) = the point, 12(a7) = the rectangle
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc PtToAngle
    link a6,#0
    movem.l d6-d7/a4,-[a7]
    movea.l [PointAngleCall::RECTANGLE,a6],a4

    ; D1 is how far down the point is from the middle, and D7 how far across.
    move.w [Rectangle::BOTTOM,a4],d0
    add.w [a4],d0
    asr.w #1,d0
    move.w [PointAngleCall::POINT,a6],d1
    sub.w d0,d1
    move.w [Rectangle::RIGHT,a4],d0
    add.w [Rectangle::LEFT,a4],d0
    asr.w #1,d0
    move.w [PointAngleCall::POINT + Point::ACROSS,a6],d7
    sub.w d0,d7
    bne Slanted
    tst.w d1
    ble Up
    move.w #2 * QUARTER_TURN,d0
    bra HasAngle

    ; The slope to the point, as it would be if the rectangle were a square.
    Slanted:
    clr.l -[a7]
    move.w d7,-[a7]
    move.w d1,-[a7]
    Trap FixRatio
    move.l [a7]+,d6
    clr.l -[a7]
    move.w [Rectangle::BOTTOM,a4],d0
    sub.w [a4],d0
    move.w d0,-[a7]
    move.w [Rectangle::RIGHT,a4],d0
    sub.w [Rectangle::LEFT,a4],d0
    move.w d0,-[a7]
    Trap FixRatio
    move.l [a7]+,d0
    clr.l -[a7]
    move.l d6,-[a7]
    move.l d0,-[a7]
    Trap FixMul
    move.l [a7]+,d0
    clr.w -[a7]
    move.l d0,-[a7]
    jsr [AngleFromSlope,pc]
    move.w [a7]+,d0
    tst.w d7 ; a point on the left is half a turn further
    bpl HasAngle
    addi.w #2 * QUARTER_TURN,d0
    cmpi.w #WHOLE_TURN,d0
    bne HasAngle
    Up:
    clr.w d0
    HasAngle:
    movea.l [PointAngleCall::ANGLE,a6],a0
    move.w d0,[a0]
    movem.l [a7]+,d6-d7/a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]
.endproc
