; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's angles ($408830-$408A93)
;;
;; An angle goes clockwise from straight up, in degrees. A slope is how far across a line goes for each point down, so
;; it is negative to the upper right: the tangent with the other sign. *Inside Macintosh*, Volume III (INSIDEMAC3),
;; lists the calls.

;; How much more than the tangent of an angle a slope can be to still get the angle, of 65536.
SLOPE_LEEWAY = 500

;; The parameters of <PtToAngle>, from A6.
.enum PointAngleCall
    ;; Where to write the angle, a word.
    ANGLE = 8
    ;; The point.
    POINT = 12
    ;; The rectangle.
    RECTANGLE = 16
.endenum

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
    InHalfTurn:
    lsl.w #2,d0
    cmpi.w #4 * QUARTER_TURN,d0
    ble InQuarter
    subi.w #4 * 2 * QUARTER_TURN,d0
    neg.w d0
    move.l [Tangents,pc,d0.w],[a7]
    jmp [a0]
    InQuarter:
    move.l [Tangents,pc,d0.w],[a7]
    neg.l [a7]
    jmp [a0]
.endproc

;; The tangents of the angles from 0 to 90 degrees, fixed-point numbers. The last one is the largest number.
Tangents:
    .byte $00, $00, $00, $00, $00, $00, $04, $78, $00, $00, $08, $F1, $00, $00, $0D, $6B, $00, $00, $11, $E7 ; 0
    .byte $00, $00, $16, $66, $00, $00, $1A, $E8, $00, $00, $1F, $6F, $00, $00, $23, $FA, $00, $00, $28, $8C ; 5
    .byte $00, $00, $2D, $24, $00, $00, $31, $C3, $00, $00, $36, $6A, $00, $00, $3B, $1A, $00, $00, $3F, $D4 ; 10
    .byte $00, $00, $44, $98, $00, $00, $49, $68, $00, $00, $4E, $44, $00, $00, $53, $2E, $00, $00, $58, $26 ; 15
    .byte $00, $00, $5D, $2D, $00, $00, $62, $45, $00, $00, $67, $6E, $00, $00, $6C, $AA, $00, $00, $71, $FB ; 20
    .byte $00, $00, $77, $60, $00, $00, $7C, $DC, $00, $00, $82, $70, $00, $00, $88, $1E, $00, $00, $8D, $E7 ; 25
    .byte $00, $00, $93, $CD, $00, $00, $99, $D2, $00, $00, $9F, $F7, $00, $00, $A6, $40, $00, $00, $AC, $AD ; 30
    .byte $00, $00, $B3, $41, $00, $00, $B9, $FF, $00, $00, $C0, $E9, $00, $00, $C8, $02, $00, $00, $CF, $4E ; 35
    .byte $00, $00, $D6, $CF, $00, $00, $DE, $8A, $00, $00, $E6, $81, $00, $00, $EE, $B9, $00, $00, $F7, $37 ; 40
    .byte $00, $01, $00, $00, $00, $01, $09, $19, $00, $01, $12, $87, $00, $01, $1C, $51, $00, $01, $26, $7F ; 45
    .byte $00, $01, $31, $17, $00, $01, $3C, $22, $00, $01, $47, $AA, $00, $01, $53, $B9, $00, $01, $60, $5B ; 50
    .byte $00, $01, $6D, $9B, $00, $01, $7B, $89, $00, $01, $8A, $35, $00, $01, $99, $AF, $00, $01, $AA, $0E ; 55
    .byte $00, $01, $BB, $68, $00, $01, $CD, $D6, $00, $01, $E1, $77, $00, $01, $F6, $6E, $00, $02, $0C, $E1 ; 60
    .byte $00, $02, $24, $FE, $00, $02, $3E, $FC, $00, $02, $5B, $19, $00, $02, $79, $9F, $00, $02, $9A, $E7 ; 65
    .byte $00, $02, $BF, $5B, $00, $02, $E7, $7A, $00, $03, $13, $E3, $00, $03, $45, $56, $00, $03, $7C, $C7 ; 70
    .byte $00, $03, $BB, $68, $00, $04, $02, $C2, $00, $04, $54, $DB, $00, $04, $B4, $62, $00, $05, $25, $01 ; 75
    .byte $00, $05, $AB, $D9, $00, $06, $50, $51, $00, $07, $1D, $88, $00, $08, $24, $F3, $00, $09, $83, $AD ; 80
    .byte $00, $0B, $6E, $17, $00, $0E, $4C, $F5, $00, $13, $14, $BD, $00, $1C, $A2, $D7, $00, $39, $4A, $30 ; 85
    .byte $7F, $FF, $FF, $FF ; 90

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
    lea [Tangents,pc],a0
    move.w #2 * QUARTER_TURN,d1
    subi.l #SLOPE_LEEWAY,d0
    NextAngle:
    cmp.l [a0]+,d0
    dble d1,NextAngle
    move.w #2 * QUARTER_TURN,d0
    sub.w d1,d0
    tst.b d2
    bmi HasAngle
    move.w d1,d0
    HasAngle:
    move.l [a7]+,[a7]
    move.w d0,[4,a7]
    rts
.endproc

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
    jsr [FixRatioRoutine,pc]
    move.l [a7]+,d6
    clr.l -[a7]
    move.w [Rectangle::BOTTOM,a4],d0
    sub.w [a4],d0
    move.w d0,-[a7]
    move.w [Rectangle::RIGHT,a4],d0
    sub.w [Rectangle::LEFT,a4],d0
    move.w d0,-[a7]
    jsr [FixRatioRoutine,pc]
    move.l [a7]+,d0
    clr.l -[a7]
    move.l d6,-[a7]
    move.l d0,-[a7]
    jsr [FixMulRoutine,pc]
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
