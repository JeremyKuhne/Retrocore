; retrocore: style=strict

;; Drawing: PLOT, POINT, CIRCLE and DRAW. The screen has 256 by 176 dots for them, with 0, 0 at the bottom left; the two
;; lowest lines aren't in it.

;; Gets where a dot is on the screen.
;; In: C = the dot's x; B = its y
;; Out: HL = its byte's address; A = its bit there, 0 for the left one
;; Errors: Integer out of range
;; Also: PIXEL_ADD (SPECROM)
.proc GetDotAddress
    LD A,175
    SUB B
    JP C,DrawLine::OutOfRange
    LD B,A                              ; B = the row from the top

    ; H = 0 1 0, the row's bits 7 and 6, its bits 2 to 0.
    AND A
    RRA
    SCF
    RRA
    AND A
    RRA
    XOR B
    AND %11111000
    XOR B
    LD H,A

    ; L = the row's bits 5 to 3, x's bits 7 to 3.
    LD A,C
    RLCA
    RLCA
    RLCA
    XOR B
    AND %11000111
    XOR B
    RLCA
    RLCA
    LD L,A
    LD A,C
    AND 7
    RET
.endproc

;; Gets whether a dot is set, for POINT.
;; Out: CalculatorStack = 1 if it is, or 0
;; Also: POINT_SUB (SPECROM)
.proc GetPoint
    CALL GetCoordinates
    CALL GetDotAddress
    LD B,A
    INC B
    LD A,[HL]
    ;; Also: POINT_LP (SPECROM)
    Rotate:
    RLCA
    DJNZ Rotate
    AND 1
    JP PushDigit::PushA
.endproc

;; The statement PLOT.
;; Errors: Integer out of range
;; Also: PLOT (SPECROM)
.proc PlotStatement
    CALL GetCoordinates
    CALL Plot
    JP SetTemporaryColors
    ;; Plots a dot, with OVER and INVERSE as they are.
    ;; In: C = the dot's x; B = its y
    ;; Also: PLOT_SUB (SPECROM)
    Plot:
    LD [PlotPosition],BC
    ;; 128 BASIC, in the other ROM, starts here.
    PlotUnrecorded:
    CALL GetDotAddress
    LD B,A
    INC B
    LD A,%11111110
    ;; Also: PLOT_LOOP (SPECROM)
    Rotate:
    RRCA
    DJNZ Rotate
    LD B,A                              ; B = all bits but the dot's
    LD A,[HL]
    LD C,[IY+PrintFlags-ErrorNumber]
    BIT 0,C
    JR NZ,TestInverse
    AND B                               ; not OVER: it is 0 to start with
    ;; Also: PL_TST_IN (SPECROM)
    TestInverse:
    BIT 2,C
    JR NZ,Store
    XOR B                               ; changes the dot
    CPL
    ;; Also: PLOT_END (SPECROM)
    Store:
    LD [HL],A
    JP SetColor
.endproc

;; Takes two numbers off the calculator's stack, x and then y on top.
;; Out: C = x without its sign; E = 1 or -1, its sign; B = y without its sign; D = its sign
;; Errors: Integer out of range
;; Also: STK_TO_BC (SPECROM)
.proc GetCoordinates
    CALL GetSignedByte
    LD B,A
    PUSH BC
    CALL GetSignedByte
    LD E,C
    POP BC
    LD D,C
    LD C,A
    RET
.endproc

;; Takes a number off the calculator's stack.
;; Out: A = the number without its sign; C = 1 or -1, its sign
;; Errors: Integer out of range
;; Also: STK_TO_A (SPECROM)
.proc GetSignedByte
    CALL GetDigitsOfPower::PopByte
    JP C,DrawLine::OutOfRange
    LD C,1
    RET Z
    LD C,$FF
    RET
.endproc

;; The statement CIRCLE. Its center is on the calculator's stack.
;;
;; It draws straight lines from the right side round, as DRAW does for an arc.
;; Errors: Integer out of range, Nonsense in BASIC
;; Also: CIRCLE (SPECROM)
.proc CircleStatement
    RST $18
    CP ','
    JP NZ,GetNumber::Nonsense
    RST $20
    CALL GetNumber
    CALL EndOfStatement
    ;; 128 BASIC, in the other ROM, starts here.
    Draw:
    RST $28
    .byte CalcOp::ABS                   ; x, y, r
    .byte CalcOp::FULL_FORM
    .byte CalcOp::END
    LD A,[HL]
    CP EXPONENT_OF_1
    JR NC,NotADot                       ; r is 1 or more
    RST $28
    .byte CalcOp::DELETE                ; x, y
    .byte CalcOp::END
    JR PlotStatement
    ;; Also: C_R_GRE_1 (SPECROM)
    NotADot:
    RST $28
    .byte CalcOp::HALF_PI               ; x, y, r, pi/2
    .byte CalcOp::END
    LD [HL],EXPONENT_OF_1+2             ; times 4
    RST $28
    .byte CalcOp::STORE+5               ; memory 5 = the angle, 2 pi
    .byte CalcOp::DELETE                ; x, y, r
    .byte CalcOp::END
    CALL PrepareArc                     ; B = the lines; memory 1 = the sine of half a line's angle
    PUSH BC
    RST $28
    .byte CalcOp::DUPLICATE             ; x, y, r, r
    .byte CalcOp::RECALL+1
    .byte CalcOp::MULTIPLY              ; x, y, r, s: half a line's length
    .byte CalcOp::END
    LD A,[HL]
    CP EXPONENT_OF_1-1
    JR NC,LongEnough                    ; it is 1/2 or more
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::DELETE                ; x, y
    .byte CalcOp::END
    POP BC
    JP PlotStatement
    ;; Also: C_ARC_GE1 (SPECROM)
    LongEnough:
    RST $28
    .byte CalcOp::STORE+2               ; memory 2 = s
    .byte CalcOp::EXCHANGE              ; x, y, s, r
    .byte CalcOp::STORE+0
    .byte CalcOp::DELETE                ; x, y, s
    .byte CalcOp::SUBTRACT              ; x, y-s
    .byte CalcOp::EXCHANGE              ; y-s, x
    .byte CalcOp::RECALL+0
    .byte CalcOp::ADD                   ; y-s, x+r
    .byte CalcOp::STORE+0               ; memory 0 = x+r
    .byte CalcOp::EXCHANGE              ; x+r, y-s: where the last line ends,
    .byte CalcOp::DUPLICATE
    .byte CalcOp::RECALL+0
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::RECALL+0              ; and x+r, y-s, y-s, x+r: where the first one starts
    .byte CalcOp::ZERO
    .byte CalcOp::STORE+1               ; memory 1 = 0, the first line's x
    .byte CalcOp::DELETE
    .byte CalcOp::END
    INC [IY+CalculatorCells+2*NUMBER_SIZE-ErrorNumber] ; memory 2 = 2s, the first line's y
    CALL GetByte
    LD L,A                              ; x
    PUSH HL
    CALL GetByte
    POP HL
    LD H,A                              ; y
    LD [PlotPosition],HL
    POP BC
    JP DrawLines
.endproc

;; The statement DRAW: a line, or with a third number, an arc, which turns by that angle.
;; Errors: Integer out of range, Nonsense in BASIC
;; Also: DRAW (SPECROM)
.proc DrawStatement
    RST $18
    CP ','
    JR Z,Arc
    CALL EndOfStatement
    JP DrawLines::Straight
    ;; Also: DR_3_PRMS (SPECROM)
    Arc:
    RST $20
    CALL GetNumber
    CALL EndOfStatement
    ;; 128 BASIC, in the other ROM, starts here.
    DrawArc:
    RST $28
    .byte CalcOp::STORE+5               ; memory 5 = the angle, a
    .byte CalcOp::HALF
    .byte CalcOp::MULTIPLY
    .byte CalcOp::SIN                   ; x, y, sin(a/2)
    .byte CalcOp::DUPLICATE
    .byte CalcOp::NOT
    .byte CalcOp::NOT
    CalcJumpTrue HasSine                ; it isn't 0
    .byte CalcOp::DELETE
    .byte CalcOp::END
    JP DrawLines::Straight
    ;; Also: DR_SIN_NZ (SPECROM)
    HasSine:
    .byte CalcOp::STORE+0               ; memory 0 = sin(a/2)
    .byte CalcOp::DELETE
    .byte CalcOp::STORE+1               ; memory 1 = y
    .byte CalcOp::DELETE                ; x
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ABS
    .byte CalcOp::RECALL+1
    .byte CalcOp::EXCHANGE
    .byte CalcOp::RECALL+1
    .byte CalcOp::ABS
    .byte CalcOp::ADD                   ; x, y, |x|+|y|
    .byte CalcOp::RECALL+0
    .byte CalcOp::DIVIDE
    .byte CalcOp::ABS                   ; x, y, d: about the circle's diameter
    .byte CalcOp::RECALL+0
    .byte CalcOp::EXCHANGE              ; x, y, sin(a/2), d
    .byte CalcOp::FULL_FORM
    .byte CalcOp::END
    LD A,[HL]
    CP EXPONENT_OF_1
    JR NC,GetLines                      ; it is 1 or more
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::DELETE                ; x, y
    .byte CalcOp::END
    JP DrawLines::Straight
    ;; Also: DR_PRMS (SPECROM)
    GetLines:
    CALL PrepareArc
    PUSH BC
    RST $28

    ; Memory 5 = a, and b = the angle of one line: 0 = b, 1 = sin(b/2), 3 = cos(b), 4 = sin(b).
    .byte CalcOp::DELETE                ; x, y, sin(a/2)
    .byte CalcOp::RECALL+1
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DIVIDE                ; x, y, w = sin(b/2)/sin(a/2)
    .byte CalcOp::STORE+1
    .byte CalcOp::DELETE                ; x, y
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::RECALL+1
    .byte CalcOp::MULTIPLY
    .byte CalcOp::STORE+2               ; memory 2 = xw
    .byte CalcOp::DELETE                ; y, x
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::RECALL+1
    .byte CalcOp::MULTIPLY              ; x, y, yw
    .byte CalcOp::RECALL+2
    .byte CalcOp::RECALL+5
    .byte CalcOp::RECALL+0
    .byte CalcOp::SUBTRACT
    .byte CalcOp::HALF
    .byte CalcOp::MULTIPLY              ; x, y, yw, xw, f = (a-b)/2
    .byte CalcOp::DUPLICATE
    .byte CalcOp::SIN
    .byte CalcOp::STORE+5               ; memory 5 = sin(f)
    .byte CalcOp::DELETE
    .byte CalcOp::COS
    .byte CalcOp::STORE+0               ; memory 0 = cos(f)
    .byte CalcOp::DELETE                ; x, y, yw, xw
    .byte CalcOp::STORE+2
    .byte CalcOp::DELETE                ; x, y, yw
    .byte CalcOp::STORE+1
    .byte CalcOp::RECALL+5
    .byte CalcOp::MULTIPLY
    .byte CalcOp::RECALL+0
    .byte CalcOp::RECALL+2
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ADD                   ; x, y, yw sin(f)+xw cos(f)
    .byte CalcOp::RECALL+1
    .byte CalcOp::EXCHANGE
    .byte CalcOp::STORE+1               ; memory 1 = that, the first line's x
    .byte CalcOp::DELETE                ; x, y, yw
    .byte CalcOp::RECALL+0
    .byte CalcOp::MULTIPLY
    .byte CalcOp::RECALL+2
    .byte CalcOp::RECALL+5
    .byte CalcOp::MULTIPLY
    .byte CalcOp::SUBTRACT              ; x, y, yw cos(f)-xw sin(f)
    .byte CalcOp::STORE+2               ; memory 2 = that, the first line's y
    .byte CalcOp::ABS
    .byte CalcOp::RECALL+1
    .byte CalcOp::ABS
    .byte CalcOp::ADD
    .byte CalcOp::DELETE                ; x, y; DE = the two's sum without signs
    .byte CalcOp::END
    LD A,[DE]
    CP EXPONENT_OF_1
    POP BC
    JP C,DrawLines::Straight            ; it is less than 1: the lines are too short
    PUSH BC
    RST $28
    .byte CalcOp::EXCHANGE              ; y, x
    .byte CalcOp::END
    LD A,[PlotPosition]
    CALL PushDigit::PushA
    RST $28
    .byte CalcOp::STORE+0               ; memory 0 = the last x
    .byte CalcOp::ADD
    .byte CalcOp::EXCHANGE              ; x+last x, y
    .byte CalcOp::END
    LD A,[PlotPosition+1]
    CALL PushDigit::PushA
    RST $28
    .byte CalcOp::STORE+5               ; memory 5 = the last y
    .byte CalcOp::ADD
    .byte CalcOp::RECALL+0
    .byte CalcOp::RECALL+5              ; and where the arc ends, y too, and the last x and y
    .byte CalcOp::END
    POP BC
.endproc

;; Draws the lines of an arc or a circle. The last one goes to the end's exact place.
;; In: B = the lines; CalculatorStack = where the arc ends, x and y, and where it starts; CalculatorCells = in 1
;; and 2 the first line's x and y, in 3 and 4 the cosine and the sine of the angle from line to line
;; Also: DRW_STEPS (SPECROM)
.proc DrawLines
    DEC B
    JR Z,LastLine
    JR Draw
    ;; Also: ARC_LOOP (SPECROM)
    NextLine:
    RST $28
    .byte CalcOp::RECALL+1              ; turns the line: its x is
    .byte CalcOp::DUPLICATE
    .byte CalcOp::RECALL+3
    .byte CalcOp::MULTIPLY
    .byte CalcOp::RECALL+2
    .byte CalcOp::RECALL+4
    .byte CalcOp::MULTIPLY
    .byte CalcOp::SUBTRACT
    .byte CalcOp::STORE+1               ; x cos-y sin
    .byte CalcOp::DELETE
    .byte CalcOp::RECALL+4
    .byte CalcOp::MULTIPLY
    .byte CalcOp::RECALL+2
    .byte CalcOp::RECALL+3
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ADD
    .byte CalcOp::STORE+2               ; and its y x sin+y cos
    .byte CalcOp::DELETE
    .byte CalcOp::END
    ;; Also: ARC_START (SPECROM)
    Draw:
    PUSH BC
    RST $28
    .byte CalcOp::STORE+0               ; memory 0 = y
    .byte CalcOp::DELETE
    .byte CalcOp::RECALL+1
    .byte CalcOp::ADD                   ; x
    .byte CalcOp::DUPLICATE
    .byte CalcOp::END
    LD A,[PlotPosition]
    CALL PushDigit::PushA
    RST $28
    .byte CalcOp::SUBTRACT              ; x, x less the last dot's
    .byte CalcOp::RECALL+0
    .byte CalcOp::RECALL+2
    .byte CalcOp::ADD
    .byte CalcOp::STORE+0               ; memory 0 = y, the exact one
    .byte CalcOp::EXCHANGE
    .byte CalcOp::RECALL+0
    .byte CalcOp::END
    LD A,[PlotPosition+1]
    CALL PushDigit::PushA
    RST $28
    .byte CalcOp::SUBTRACT              ; x, y, and the line's x and y in dots
    .byte CalcOp::END
    CALL DrawLine
    POP BC
    DJNZ NextLine
    ;; Also: ARC_END (SPECROM)
    LastLine:
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::DELETE
    .byte CalcOp::EXCHANGE              ; the end's y, x
    .byte CalcOp::END
    LD A,[PlotPosition]
    CALL PushDigit::PushA
    RST $28
    .byte CalcOp::SUBTRACT
    .byte CalcOp::EXCHANGE              ; the line's x, the end's y
    .byte CalcOp::END
    LD A,[PlotPosition+1]
    CALL PushDigit::PushA
    RST $28
    .byte CalcOp::SUBTRACT
    .byte CalcOp::END
    ;; Draws a line by the numbers on the calculator's stack, and ends the statement.
    ;; Also: LINE_DRAW (SPECROM)
    Straight:
    CALL DrawLine
    JP SetTemporaryColors
.endproc

;; Finds how many lines an arc needs, a multiple of 4 up to 252, and the angle's sines.
;; In: CalculatorStack = DRAW's circle's diameter, or CIRCLE's radius, d; CalculatorCells = in 5 the angle, a
;; Out: B = the lines; CalculatorCells = in 0 the angle of one line, b, in 1 sin(b/2), in 3 cos(b), in 4 sin(b)
;; Also: CD_PRMS1 (SPECROM)
.proc PrepareArc
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::SQR
    .byte CalcOp::NUMBER,$32,$00        ; 2
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DIVIDE                ; 2/sqr(d)
    .byte CalcOp::RECALL+5
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DIVIDE
    .byte CalcOp::ABS                   ; a sqr(d)/2
    .byte CalcOp::END
    CALL GetDigitsOfPower::PopByte
    JR C,Most
    AND %11111100
    ADD A,4
    JR NC,GetAngles
    ;; Also: USE_252 (SPECROM)
    Most:
    LD A,252
    ;; Also: DRAW_SAVE (SPECROM)
    GetAngles:
    PUSH AF
    CALL PushDigit::PushA
    RST $28
    .byte CalcOp::RECALL+5
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DIVIDE                ; d, b
    .byte CalcOp::DUPLICATE
    .byte CalcOp::SIN
    .byte CalcOp::STORE+4
    .byte CalcOp::DELETE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::HALF
    .byte CalcOp::MULTIPLY
    .byte CalcOp::SIN
    .byte CalcOp::STORE+1
    .byte CalcOp::EXCHANGE
    .byte CalcOp::STORE+0
    .byte CalcOp::DELETE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::MULTIPLY
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT
    .byte CalcOp::NEGATE                ; 1-2 sin(b/2)^2
    .byte CalcOp::STORE+3
    .byte CalcOp::DELETE
    .byte CalcOp::END
    POP BC
    RET
.endproc

;; Draws a line from the last dot plotted.
;;
;; Each step goes by one in the longer direction. A count goes up by the shorter side each time; when it reaches the
;; longer side, the step goes by one in the other direction too.
;; In: CalculatorStack = the line's x and y
;; Out: PlotPosition = its end
;; Errors: Integer out of range
;; Also: DRAW_LINE (SPECROM)
.proc DrawLine
    CALL GetCoordinates
    LD A,C
    CP B
    JR NC,Wide                          ; |x| is the longer or as long
    LD L,C                              ; L = the shorter side, B = the longer
    PUSH DE                             ; the step in both directions
    XOR A
    LD E,A                              ; DE = the step up or down only
    JR Start
    ;; Also: DL_X_GE_Y (SPECROM)
    Wide:
    OR C
    RET Z                               ; there is no line
    LD L,B
    LD B,C
    PUSH DE
    LD D,0                              ; the step to the side only
    ;; Also: DL_LARGER (SPECROM)
    Start:
    LD H,B
    LD A,B
    RRA                                 ; starts at half the longer side
    ;; Also: D_L_LOOP (SPECROM)
    NextStep:
    ADD A,L
    JR C,Both
    CP H
    JR C,One
    ;; Also: D_L_DIAG (SPECROM)
    Both:
    SUB H
    LD C,A
    EXX
    POP BC                              ; BC = the step in both directions
    PUSH BC
    JR Step
    ;; Also: D_L_HR_VT (SPECROM)
    One:
    LD C,A
    PUSH DE
    EXX
    POP BC
    ;; Also: D_L_STEP (SPECROM)
    Step:
    LD HL,[PlotPosition]
    LD A,B
    ADD A,H
    LD B,A
    LD A,C
    INC A
    ADD A,L
    JR C,TestEdge                       ; past 255, or 255 with a 1 too many
    JR Z,OutOfRange                     ; past 0
    ;; Also: D_L_PLOT (SPECROM)
    Plot:
    DEC A
    LD C,A
    CALL PlotStatement::Plot
    EXX
    LD A,C
    DJNZ NextStep
    POP DE
    RET
    ;; Also: D_L_RANGE (SPECROM)
    TestEdge:
    JR Z,Plot
    OutOfRange:
    RST $08
    .byte ErrorCode::INTEGER_OUT_OF_RANGE
.endproc
