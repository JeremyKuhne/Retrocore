; retrocore: style=strict

;; The graphics statements: PSET, PRESET, POINT, LINE, PAINT, CIRCLE and DRAW.

;; Reads the first point of LINE, PAINT and CIRCLE, which may start with `@`, or for LINE be left out: the last point.
;;
;; In: HL = the text
;; Out: BC, DE = its X and Y, also in <GraphicX> and <GraphicY>, HL = the text after it
;; Errors: Syntax error, Type mismatch, Overflow
.proc ReadFirstPoint
    LD A,[HL]
    CP '@'
    CALL Z,GetNextCharacter
    LD BC,0
    LD D,B
    LD E,C
    CP TOKEN_MINUS
    JR Z,ReadPoint::AddLastPoint
.endproc

;; Reads a point, `(x,y)` or `STEP(x,y)`, which counts from the last point.
;;
;; In: HL = the text
;; Out: BC, DE = its X and Y, also in <GraphicX> and <GraphicY> and as the new last point, HL = the text after it
;; Errors: Syntax error, Type mismatch, Overflow
.proc ReadPoint
    LD A,[HL]
    CP TOKEN_STEP
    PUSH AF
    CALL Z,GetNextCharacter
    RST $08                             ; CheckNextCharacter
    .byte '('
    CALL EvaluateInteger
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateInteger
    RST $08                             ; CheckNextCharacter
    .byte ')'
    POP BC
    POP AF
    AddLastPoint:
    PUSH HL
    LD HL,[GraphicCursorX]
    JR Z,AddX
    LD HL,0
    AddX:
    ADD HL,BC
    LD [GraphicCursorX],HL
    LD [GraphicX],HL
    LD B,H
    LD C,L
    LD HL,[GraphicCursorY]
    JR Z,AddY
    LD HL,0
    AddY:
    ADD HL,DE
    LD [GraphicCursorY],HL
    LD [GraphicY],HL
    EX DE,HL
    POP HL
    RET
.endproc

;; The PRESET statement: sets a point to a color, the background's if none is given.
.proc PresetStatement
    LD A,[BackgroundColor]
    JR PsetStatement::WithColor
.endproc

;; The PSET statement: sets a point to a color, the foreground's if none is given.
.proc PsetStatement
    LD A,[ForegroundColor]
    WithColor:
    .if MODEL < MODEL_NMS8250
    PUSH AF
    CALL ReadPoint
    .else
    JP BeginPset
    .byte $57                           ; unused
    HavePoint:
    .endif
    POP AF
    CALL ReadDrawColor::WithDefault
    PUSH HL
    CALL Bios::ClipPoint
    JR NC,Finish
    CALL Bios::SelectPixel
    CALL Bios::SetPixel
    Finish:
    POP HL
    RET
.endproc

;; The POINT function: gives a point's color, or -1 for one that is off the screen.
;;
;; The last point and the current pixel stay as they were.
.proc EvaluatePoint
    RST $10                             ; GetNextCharacter
    PUSH HL
    CALL Bios::GetPixelPlace
    POP DE
    PUSH HL
    PUSH AF
    LD HL,[GraphicY]
    PUSH HL
    LD HL,[GraphicX]
    PUSH HL
    LD HL,[GraphicCursorY]
    PUSH HL
    LD HL,[GraphicCursorX]
    PUSH HL
    EX DE,HL
    CALL ReadPoint
    PUSH HL
    CALL Bios::ClipPoint
    LD HL,$FFFF
    JR NC,ReturnColor
    CALL Bios::SelectPixel
    CALL Bios::ReadPixel
    LD L,A
    LD H,0
    ReturnColor:
    CALL CintFunction::StoreInteger
    POP DE
    POP HL
    LD [GraphicCursorX],HL
    POP HL
    LD [GraphicCursorY],HL
    POP HL
    LD [GraphicX],HL
    POP HL
    LD [GraphicY],HL
    POP AF
    POP HL
    PUSH DE
    CALL Bios::SetPixelPlace
    POP HL
    RET
.endproc

;; Reads a comma and a color, if they are there, and makes it the color to draw in: the foreground's if none is given.
;;
;; In: HL = the text
;; Out: HL = the text after it, zero = set at the end of the statement
;; Entry: WithDefault = takes the default in A
;; Keeps: BC, DE
;; Errors: Illegal function call on a text screen or for a color that <Bios::SetDrawColor> doesn't take
.proc ReadDrawColor
    LD A,[ForegroundColor]
    WithDefault:
    PUSH BC
    PUSH DE
    LD E,A
    CALL RequireGraphicsMode
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,SetColor
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP ','                              ; no color: something else follows
    JR Z,SetColor
    CALL EvaluateByte
    SetColor:
    LD A,E
    PUSH HL
    CALL Bios::SetDrawColor
    JP C,IllegalFunctionCall
    POP HL
    POP DE
    POP BC
    JP GetNextCharacter::CurrentCharacter
.endproc

;; Gives how far apart the X of <GraphicX> and BC are.
;; Out: HL = the distance, carry = set if BC is the larger
.proc GetXDistance
    LD HL,[GraphicX]
    LD A,L
    SUB C
    LD L,A
    LD A,H
    SBC A,B
    LD H,A
    Absolute:
    RET NC
.endproc

;; Negates HL.
;; Out: HL = -HL, carry = set
;; Keeps: BC, DE
.proc NegateHl
    XOR A
    SUB L
    LD L,A
    SBC A,H
    SUB L
    LD H,A
    SCF
    RET
.endproc

;; Gives how far apart the Y of <GraphicY> and DE are.
;; Out: HL = the distance, carry = set if DE is the larger
.proc GetYDistance
    LD HL,[GraphicY]
    LD A,L
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    JR GetXDistance::Absolute
.endproc

;; Exchanges <GraphicY> and DE.
;; Keeps: AF, BC, HL
.proc ExchangeY
    PUSH HL
    LD HL,[GraphicY]
    EX DE,HL
    LD [GraphicY],HL
    POP HL
    RET
.endproc

;; Exchanges the point in <GraphicX> and <GraphicY> and the one in BC and DE.
;; Keeps: AF, HL
.proc ExchangePoints
    CALL ExchangeY
.endproc

;; Exchanges <GraphicX> and BC.
;; Keeps: AF, DE, HL
.proc ExchangeX
    PUSH HL
    PUSH BC
    LD HL,[GraphicX]
    EX [SP],HL
    LD [GraphicX],HL
    POP BC
    POP HL
    RET
.endproc

;; The LINE statement: draws a line, a box with `B`, or a filled box with `BF`.
;;
;; In: HL = the text after LINE
.proc DrawLineStatement
    .if MODEL < MODEL_NMS8250
    CALL ReadFirstPoint
    .else
    JP BeginLine
    HaveFirstPoint:
    .endif
    PUSH BC
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_MINUS
    CALL ReadPoint
    CALL ReadDrawColor
    POP DE
    POP BC
    JR Z,DrawLineToLast                 ; just the line
    RST $08                             ; CheckNextCharacter
    .byte ','
    RST $08                             ; CheckNextCharacter
    .byte 'B'
    JP Z,DrawBox                        ; B alone: a box
    RST $08                             ; CheckNextCharacter
    .byte 'F'

    ; A filled box: from its upper left corner, DE pixels wide and BC high.
    PUSH HL
    CALL Bios::ClipPoint
    CALL ExchangePoints
    CALL Bios::ClipPoint
    CALL GetYDistance
    CALL C,ExchangeY
    INC HL
    PUSH HL
    CALL GetXDistance
    CALL C,ExchangeX
    INC HL
    PUSH HL
    CALL Bios::SelectPixel
    POP DE
    POP BC
    NextRow:
    PUSH DE
    PUSH BC
    CALL Bios::GetPixelPlace
    PUSH AF
    PUSH HL
    EX DE,HL
    CALL Bios::SetPixels
    POP HL
    POP AF
    CALL Bios::SetPixelPlace
    CALL Bios::MoveDown
    POP BC
    POP DE
    DEC BC
    LD A,B
    OR C
    JR NZ,NextRow
    POP HL
    RET
.endproc

;; Draws a line from the point in BC and DE to that in <GraphicX> and <GraphicY>, and puts the last point there.
;; Keeps: BC, DE, HL
.proc DrawLineToLast
    PUSH BC
    PUSH DE
    PUSH HL
    CALL DrawLine
    LD HL,[GraphicCursorX]
    LD [GraphicX],HL
    LD HL,[GraphicCursorY]
    LD [GraphicY],HL
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Draws the four sides of a box, between the point in BC and DE and that in <GraphicX> and <GraphicY>.
;; Keeps: HL
.proc DrawBox
    PUSH HL
    LD HL,[GraphicY]
    PUSH HL
    PUSH DE
    EX DE,HL
    CALL DrawLineToLast
    POP HL
    LD [GraphicY],HL
    EX DE,HL
    CALL DrawLineToLast
    POP HL
    LD [GraphicY],HL
    LD HL,[GraphicX]
    PUSH BC
    LD B,H
    LD C,L
    CALL DrawLineToLast
    POP HL
    LD [GraphicX],HL
    LD B,H
    LD C,L
    CALL DrawLineToLast
    POP HL
    RET
.endproc

;; Draws a line, one pixel for each step along the longer axis.
;;
;; <LineMajorStep> moves the pixel along the longer axis, and <LineMinorStep> along the other when the sum of its
;; length passes that of the longer.
;;
;; Points off the screen are brought to its edge.
;;
;; In: BC, DE = the X and Y of one end, GraphicX = the other's X, GraphicY = the other's Y
;; Out: BC, DE, HL = changed
.proc DrawLine
    CALL HookDrawLine
    .if MODEL < MODEL_NMS8250
    CALL Bios::ClipPoint
    .else
    JP BeginDrawLine
    FirstClipped:
    .endif
    CALL ExchangePoints
    CALL Bios::ClipPoint
    CALL GetYDistance
    CALL C,ExchangePoints
    PUSH DE
    PUSH HL
    CALL GetXDistance
    EX DE,HL
    LD HL,Bios::MoveRight
    JR NC,HaveDirection
    LD HL,Bios::MoveLeft
    HaveDirection:
    EX [SP],HL
    RST $20                             ; CompareHlDe
    JR NC,Steep
    LD [MinorDelta],HL
    POP HL
    LD [LineMajorStep+1],HL
    LD HL,Bios::MoveDown
    LD [LineMinorStep+1],HL
    EX DE,HL
    JR Start
    Steep:
    EX [SP],HL
    LD [LineMinorStep+1],HL
    LD HL,Bios::MoveDown
    LD [LineMajorStep+1],HL
    EX DE,HL
    LD [MinorDelta],HL
    POP HL
    Start:
    POP DE
    PUSH HL
    CALL NegateHl
    LD [MajorDelta],HL
    CALL Bios::SelectPixel

    ; The sum starts at half the longer length.
    POP DE
    PUSH DE
    CALL HalveDe
    POP BC
    INC BC
    JR Plot
    Next:
    POP HL
    LD A,B
    OR C
    RET Z
    Step:
    CALL LineMajorStep
    Plot:
    CALL Bios::SetPixel
    DEC BC
    PUSH HL
    LD HL,[MinorDelta]
    ADD HL,DE
    EX DE,HL
    LD HL,[MajorDelta]
    ADD HL,DE
    JR NC,Next
    EX DE,HL
    POP HL
    LD A,B
    OR C
    RET Z
    CALL LineMinorStep
    JR Step
.endproc

;; Divides DE by 2, without its sign.
;; Keeps: BC, HL
.proc HalveDe
    LD A,D
    OR A
    RRA
    LD D,A
    LD A,E
    RRA
    LD E,A
    RET
.endproc

;; Checks that the screen is one for graphics.
;; Errors: Illegal function call
.proc RequireGraphicsMode
    LD A,[ScreenMode]
    CP 2
    RET P
    JP IllegalFunctionCall
.endproc

;; The PAINT statement: paints an area up to a border.
;;
;; The area is painted a span at a time. The stack holds the spans yet to be looked above and below: the address and
;; mask of a span's first pixel, the direction to look in, with $40 for down and $C0 for up, and its length. A direction
;; of 0 ends it.
.proc PaintStatement
    .if MODEL < MODEL_NMS8250
    CALL ReadFirstPoint
    .else
    JP BeginPaint
    HaveFirstPoint:
    .endif
    PUSH BC
    PUSH DE
    CALL ReadDrawColor
    LD A,[DrawColor]
    LD E,A
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,HaveBorder
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte
    HaveBorder:
    LD A,E
    CALL Bios::StartPaint
    JP C,IllegalFunctionCall
    POP DE
    POP BC
    PUSH HL
    CALL RequireOnScreen
    CALL Bios::SelectPixel
    LD DE,1
    LD B,0
    CALL PaintSpanRight
    JR Z,PopTextAndReturn
    PUSH HL
    CALL PaintSpanLeft
    POP DE
    ADD HL,DE
    EX DE,HL
    XOR A
    CALL PushSpanIfPainted::WithDirection
    LD A,PAINT_DOWN
    CALL PushSpanIfPainted::WithDirection
    LD B,PAINT_UP
    JR PaintNextSpan::LookAt
.endproc

;; Ends PAINT and CIRCLE: pops the text pointer.
.proc PopTextAndReturn
    POP HL
    RET
.endproc

;; Looks above or below the next span kept, and paints there.
.proc PaintNextSpan
    CALL Bios::CheckBreakRunning
    LD A,[PaintHeldDirection]
    OR A
    JR Z,PopSpan
    LD HL,[PaintHeldAddress]
    PUSH HL
    LD HL,[PaintHeldMask]
    PUSH HL
    LD HL,[PaintHeldCount]
    PUSH HL
    PopSpan:
    POP DE
    POP BC
    POP HL
    LD A,C
    CALL Bios::SetPixelPlace
    LookAt:
    LD A,B
    LD [PaintDirection],A
    ADD A,A
    JR Z,PopTextAndReturn
    PUSH DE
    JR NC,Down
    CALL Bios::MoveUpInside
    JR Moved
    Down:
    CALL Bios::MoveDownInside
    Moved:
    POP DE
    JR C,PopSpan

    ; Paint to the right, from the first pixel that isn't the border's color.
    LD B,0
    CALL PaintSpanRight
    JP Z,PopSpan
    XOR A

    ; And to the left of it.
    LD [PaintHeldDirection],A
    CALL PaintSpanLeft
    LD E,L
    LD D,H
    OR A
    JR Z,KeepRest

    ; What sticks out by 2 pixels or more to the left has to be looked at the other way too.
    DEC HL
    DEC HL
    LD A,H
    ADD A,A
    JR C,KeepRest
    LD [PaintHeldCount],DE
    CALL Bios::GetPixelPlace
    LD [PaintHeldAddress],HL
    LD [PaintHeldMask],A
    LD A,[PaintDirection]
    CPL
    LD [PaintHeldDirection],A

    ; Keep this span, to go on in the same direction.
    KeepRest:
    LD HL,[PaintMoved]
    ADD HL,DE
    EX DE,HL
    CALL PushSpanIfPainted
    LD HL,[SavedPixelAddress]
    LD A,[SavedPixelMask]
    CALL Bios::SetPixelPlace

    ; Look for more parts to paint, over the rest of the span it came from.
    NextPart:
    LD HL,[PaintSkip]
    LD DE,[PaintMoved]
    OR A
    SBC HL,DE
    JR Z,Finish
    JR C,PastEnd
    EX DE,HL
    LD B,1
    CALL PaintSpanRight
    JR Z,Finish
    OR A
    JR Z,NextPart
    EX DE,HL
    LD HL,[SavedPixelAddress]
    LD A,[SavedPixelMask]
    LD C,A
    LD A,[PaintDirection]
    LD B,A
    CALL PushSpanIfPainted::HavePlace
    JR NextPart

    ; What sticks out by 2 pixels or more to the right has to be looked at the other way too.
    PastEnd:
    CALL NegateHl
    DEC HL
    DEC HL
    LD A,H
    ADD A,A
    JR C,Finish
    INC HL
    PUSH HL
    NextLeft:
    CALL Bios::MoveLeft
    DEC HL
    LD A,H
    OR L
    JR NZ,NextLeft
    POP DE
    LD A,[PaintDirection]
    CPL
    CALL PushSpanIfPainted::WithDirection
    Finish:
    JP PaintNextSpan
.endproc

;; Keeps a span if any of its pixels was painted.
;; In: DE = the length
.proc PushSpanIfPainted
    LD A,[PaintedLeft]
    LD C,A
    LD A,[PaintedRight]
    OR C
    RET Z
    LD A,[PaintDirection]

    ;; Keeps a span with the direction in A.
    WithDirection:
    LD B,A
    CALL Bios::GetPixelPlace
    LD C,A
    HavePlace:
    EX [SP],HL
    PUSH BC
    PUSH DE
    PUSH HL
    LD C,2
    JP CheckStackRoom
.endproc

;; Paints to the right from the current pixel: <Bios::PaintRight>.
;; In: B, DE = as its
;; Out: HL = the pixels painted, zero = set if none
.proc PaintSpanRight
    CALL Bios::PaintRight
    LD [PaintSkip],DE
    LD [PaintMoved],HL
    LD A,H
    OR L
    LD A,C
    LD [PaintedRight],A
    RET
.endproc

;; Paints to the left of the pixel in <SavedPixelAddress>, and saves the current pixel in its place.
;; Out: HL = the pixels painted
.proc PaintSpanLeft
    CALL Bios::GetPixelPlace
    PUSH HL
    PUSH AF
    LD HL,[SavedPixelAddress]
    LD A,[SavedPixelMask]
    CALL Bios::SetPixelPlace
    POP AF
    POP HL
    LD [SavedPixelAddress],HL
    LD [SavedPixelMask],A
    CALL Bios::PaintLeft
    LD A,C
    LD [PaintedLeft],A
    RET
.endproc

;; Negates DE.
;; Out: DE = -DE, carry = set
;; Keeps: BC, HL
.proc NegateDe
    EX DE,HL
    CALL NegateHl
    EX DE,HL
    RET
.endproc

;; The CIRCLE statement: draws a circle, an ellipse or an arc.
;;
;; An eighth of the circle is worked out, with a point for each step of Y, and each point is drawn in the 8 places
;; it has around the center. The points are numbered from the angle 0, and only those between the numbers of the start
;; and the end are drawn. An aspect ratio, times 256 in <CircleAspect>, shortens one of the axes.
.proc CircleStatement
    CALL ReadFirstPoint
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateInteger
    PUSH HL
    EX DE,HL
    LD [GraphicX],HL
    CALL CintFunction::StoreInteger
    CALL CsngFunction

    ; SQR(1/2) times the radius: the points in an eighth.
    LD BC,$7040                         ; BCDE = .707107
    LD DE,$0771
    CALL MultiplySingle
    CALL CintFunction
    LD [CirclePoints],HL
    XOR A
    LD [CircleLines],A
    LD [CircleScaleX],A
    POP HL
    CALL ReadDrawColor

    ; The start and the end, as the numbers of points from the angle 0.
    LD C,1
    LD DE,0                             ; the start is 0
    CALL ReadCircleAngle
    PUSH DE
    LD C,$80
    LD DE,$FFFF                         ; the end is past all
    CALL ReadCircleAngle
    EX [SP],HL
    XOR A
    EX DE,HL

    ; An end before the start: draw what is outside, and exchange the lines to the center too.
    RST $20                             ; CompareHlDe
    LD A,0
    JR NC,HaveArc
    DEC A
    EX DE,HL
    PUSH AF
    LD A,[CircleLines]
    LD C,A
    RLCA
    RLCA
    OR C
    RRCA
    LD [CircleLines],A
    POP AF
    HaveArc:
    LD [CirclePlotOutside],A
    LD [CircleStartCount],DE
    LD [CircleEndCount],HL

    ; The aspect ratio.
    POP HL
    DEC HL
    RST $10                             ; GetNextCharacter
    JR NZ,ReadAspect
    PUSH HL
    CALL Bios::GetAspect                ; the screen's own
    LD A,H
    OR A
    JR Z,Start
    LD A,1
    LD [CircleScaleX],A
    EX DE,HL
    JR Start
    ReadAspect:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateExpression
    PUSH HL
    CALL CsngFunction
    CALL GetFloatSign
    JP Z,IllegalFunctionCall
    JP M,IllegalFunctionCall
    CALL CompareWithOne                 ; above 1: its reciprocal shortens X
    JR NZ,HaveAspect
    INC A
    LD [CircleScaleX],A
    CALL DivideSingle
    HaveAspect:
    LD BC,$2543                         ; BCDE = 256
    LD DE,$0060
    CALL MultiplySingle
    CALL CintFunction
    Start:
    LD [CircleAspect],HL
    LD DE,0
    LD [CircleSum],DE

    ; X starts at the radius, times 2, and Y at 0.
    LD HL,[GraphicX]
    ADD HL,HL
    NextPoint:
    CALL Bios::CheckBreakRunning
    LD A,E
    RRA
    JR C,NextY
    PUSH DE
    PUSH HL
    INC HL
    EX DE,HL
    CALL HalveDe
    EX DE,HL
    INC DE
    CALL HalveDe
    CALL PlotEighths
    POP DE
    POP HL
    RST $20                             ; CompareHlDe
    JP NC,PopTextAndReturn
    EX DE,HL

    ; Add 2 * Y + 1 to the error, and when that isn't negative take 2 * X - 1 off and step X.
    NextY:
    LD B,H
    LD C,L
    LD HL,[CircleSum]
    INC HL
    ADD HL,DE
    ADD HL,DE
    LD A,H
    ADD A,A
    JR C,KeepSum
    PUSH DE
    EX DE,HL
    LD H,B
    LD L,C
    ADD HL,HL
    DEC HL
    EX DE,HL
    OR A
    SBC HL,DE
    DEC BC
    POP DE
    KeepSum:
    LD [CircleSum],HL
    LD H,B
    LD L,C
    INC DE
    JR NextPoint
.endproc

;; Applies the aspect ratio to a distance from the center.
;; In: DE = the distance
;; Out: HL, DE = the distance along the X and the Y, one of them scaled
.proc ScalePoint
    PUSH DE
    CALL ScaleByAspect
    POP HL
    LD A,[CircleScaleX]
    OR A
    RET Z
    EX DE,HL
    RET
.endproc

;; Draws the 8 points for one of an eighth.
;; In: HL = the point's X from the center, DE = its Y and number
.proc PlotEighths
    LD [CircleCount],DE
    PUSH HL
    LD HL,0
    LD [CircleCount8],HL
    CALL ScalePoint
    LD [CircleX],HL
    POP HL
    EX DE,HL
    PUSH HL
    CALL ScalePoint
    LD [CircleY],DE
    POP DE
    CALL NegateDe
    CALL PlotFour
    PUSH HL
    PUSH DE
    LD HL,[CirclePoints]
    LD [CircleCount8],HL
    LD DE,[CircleCount]
    OR A
    SBC HL,DE
    LD [CircleCount],HL
    LD HL,[CircleX]
    CALL NegateHl
    LD [CircleX],HL
    POP DE
    POP HL
    CALL NegateDe

    ;; Draws a point and those a quarter, a half and three quarters round from it.
    PlotFour:
    LD A,4
    NextQuarter:
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH HL
    PUSH DE

    ; DE = the point's number; <CircleCount8> goes on by a quarter.
    LD DE,[CircleCount8]
    LD HL,[CirclePoints]
    ADD HL,HL
    ADD HL,DE
    LD [CircleCount8],HL
    LD HL,[CircleCount]
    ADD HL,DE
    EX DE,HL
    LD HL,[CircleStartCount]
    RST $20                             ; CompareHlDe
    JR Z,AtStart
    JR NC,Outside
    LD HL,[CircleEndCount]
    RST $20                             ; CompareHlDe
    JR Z,AtEnd
    JR NC,Inside
    Outside:
    LD A,[CirclePlotOutside]
    OR A
    JR NZ,Plot
    JR Skip
    AtEnd:
    LD A,[CircleLines]
    ADD A,A
    JR NC,Plot
    JR DrawToCenter
    AtStart:
    LD A,[CircleLines]
    RRA
    JR NC,Plot
    DrawToCenter:
    POP DE
    POP HL
    CALL AddLastPoint
    CALL DrawLineFromLast
    JR Turn
    Inside:
    LD A,[CirclePlotOutside]
    OR A
    JR Z,Plot
    Skip:
    POP DE
    POP HL
    JR Turn
    Plot:
    POP DE
    POP HL
    CALL AddLastPoint
    CALL Bios::ClipPoint
    JR NC,Turn
    CALL Bios::SelectPixel
    CALL Bios::SetPixel
    Turn:
    POP DE
    POP HL
    POP AF
    DEC A
    RET Z
    PUSH AF

    ; Turn a quarter: X becomes Y, and Y becomes -X.
    PUSH DE
    LD DE,[CircleX]
    CALL NegateDe
    LD [CircleX],HL
    EX DE,HL
    POP DE
    PUSH HL
    LD HL,[CircleY]
    EX DE,HL
    LD [CircleY],HL
    CALL NegateDe
    POP HL
    POP AF
    JP NextQuarter
.endproc

;; Draws a line from the last point to the one in BC and DE.
.proc DrawLineFromLast
    LD HL,[GraphicCursorX]
    LD [GraphicX],HL
    LD HL,[GraphicCursorY]
    LD [GraphicY],HL
    JP DrawLine
.endproc

;; Makes a distance from the last point a place on the screen.
;; In: HL, DE = the distance in X and Y
;; Out: BC, DE = the X and Y
.proc AddLastPoint
    PUSH DE
    LD DE,[GraphicCursorX]
    ADD HL,DE
    LD B,H
    LD C,L
    POP DE
    LD HL,[GraphicCursorY]
    ADD HL,DE
    EX DE,HL
    RET
.endproc

;; Multiplies DE by <CircleAspect> / 256, rounded.
;; In: DE = the number
;; Out: DE = the product
.proc ScaleByAspect
    LD HL,[CircleAspect]
    LD A,L
    OR A
    JR NZ,Scale
    OR H
    RET NZ
    EX DE,HL
    RET
    Scale:
    LD C,D
    LD D,0
    PUSH AF
    CALL MultiplyByByte
    LD E,$80
    ADD HL,DE
    LD E,C
    LD C,H
    POP AF
    CALL MultiplyByByte
    LD E,C
    ADD HL,DE
    EX DE,HL
    RET
.endproc

;; Multiplies DE by A.
;; Out: HL = the product, B = 0
;; Keeps: C, DE
.proc MultiplyByByte
    LD B,8
    LD HL,0
    NextBit:
    ADD HL,HL
    ADD A,A
    JR NC,CountBit
    ADD HL,DE
    CountBit:
    DJNZ NextBit
    RET
.endproc

;; Reads a comma and an angle, if they are there, of CIRCLE's start or end. A negative one asks for a line to the
;; center.
;;
;; In: HL = the text, DE = the number of the point if no angle is given, C = the bit for a line in <CircleLines>
;; Out: DE = the number of the point at the angle, HL = the text after it
;; Errors: Illegal function call for an angle of more than a turn
.proc ReadCircleAngle
    DEC HL
    RST $10                             ; GetNextCharacter
    RET Z
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP ','
    RET Z
    PUSH BC
    CALL EvaluateExpression
    EX [SP],HL
    PUSH HL
    CALL CsngFunction
    POP BC
    LD HL,Accumulator
    LD A,[HL]
    OR A
    JP P,Positive
    AND $7F
    LD [HL],A
    LD HL,CircleLines
    LD A,[HL]
    OR C
    LD [HL],A
    Positive:
    LD BC,$1540                         ; BCDE = 1/(2*pi)
    LD DE,$5591
    CALL MultiplySingle
    CALL CompareWithOne
    JP Z,IllegalFunctionCall            ; more than a turn
    CALL PushSingle

    ; Times the points in the circle, 8 eighths.
    LD HL,[CirclePoints]
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    CALL CintFunction::StoreInteger
    CALL CsngFunction
    POP BC
    POP DE
    CALL MultiplySingle
    CALL CintFunction
    POP DE
    EX DE,HL
    RET
.endproc

;; Compares the single-precision <Accumulator> with 1.
;; Out: zero = set if it is larger, BC/DE = 1
.proc CompareWithOne
    LD BC,$1041
    LD DE,0
    CALL CompareSingle
    DEC A
    RET
.endproc

;; The DRAW statement: runs a string of drawing commands.
.proc DrawStatement
    LD A,[ScreenMode]
    CP 2
    JP C,IllegalFunctionCall
    LD DE,DrawCommands
    XOR A
    LD [DrawFlags],A
    LD [MacroIsPlay],A
    JP RunMacro
.endproc

;; DRAW's commands, for <RunMacro>.
DrawCommands:
    .byte 'U' | $80
    .word DrawUp
    .byte 'D' | $80
    .word DrawDown
    .byte 'L' | $80
    .word DrawLeft
    .byte 'R' | $80
    .word DrawRight
    .byte 'M'
    .word DrawMove
    .byte 'E' | $80
    .word DrawUpRight
    .byte 'F' | $80
    .word DrawDownRight
    .byte 'G' | $80
    .word DrawDownLeft
    .byte 'H' | $80
    .word DrawUpLeft
    .byte 'A' | $80
    .word DrawSetAngle
    .byte 'B'
    .word DrawBlank
    .byte 'N'
    .word DrawAndReturn
    .byte 'X'
    .word RunMacroVariable
    .byte 'C' | $80
    .word DrawSetColor
    .byte 'S' | $80
    .word DrawSetScale
    .byte 0

;; The command U: draws up.
;; In: DE = the distance
.proc DrawUp
    CALL NegateDe
.endproc

;; The command D: draws down.
;; In: DE = the distance
.proc DrawDown
    LD BC,0
    JR DrawByDistance
.endproc

;; The command L: draws to the left.
;; In: DE = the distance
.proc DrawLeft
    CALL NegateDe
.endproc

;; The command R: draws to the right.
;; In: DE = the distance
.proc DrawRight
    LD B,D
    LD C,E
    LD DE,0
    JR DrawByDistance
.endproc

;; The command H: draws up and to the left.
;; In: DE = the distance
.proc DrawUpLeft
    CALL NegateDe
.endproc

;; The command F: draws down and to the right.
;; In: DE = the distance
.proc DrawDownRight
    LD B,D
    LD C,E
    JR DrawByDistance
.endproc

;; The command E: draws up and to the right.
;; In: DE = the distance
.proc DrawUpRight
    LD B,D
    LD C,E
    NegateY:
    CALL NegateDe
    JR DrawByDistance
.endproc

;; The command G: draws down and to the left.
;; In: DE = the distance
.proc DrawDownLeft
    CALL NegateDe
    LD B,D
    LD C,E
    JR DrawUpRight::NegateY
.endproc

;; The command M: draws to a point, or by a distance if a sign comes before the X.
.proc DrawMove
    CALL ReadRequiredCharacter
    LD B,0                              ; 0: by a distance
    CP '+'
    JR Z,HaveKind
    CP '-'
    JR Z,HaveKind
    INC B
    HaveKind:
    LD A,B
    PUSH AF
    CALL UnreadMacroCharacter
    CALL ReadMacroNumber
    PUSH DE
    CALL ReadRequiredCharacter
    CP ','
    JP NZ,IllegalFunctionCall
    CALL ReadMacroNumber
    POP BC
    POP AF
    OR A
    JR NZ,DrawByDistance::DrawTo
.endproc

;; Draws by a distance, scaled and turned.
;; In: BC, DE = the distance in X and Y
.proc DrawByDistance
    CALL ScaleDistance
    PUSH DE
    LD D,B
    LD E,C
    CALL ScaleDistance
    EX DE,HL
    POP DE

    ; Turn by DrawAngle quarters.
    LD A,[DrawAngle]
    RRA
    JR NC,CheckHalf
    PUSH AF
    CALL NegateHl
    EX DE,HL
    POP AF
    CheckHalf:
    RRA
    JR NC,AddPoint
    CALL NegateHl
    CALL NegateDe
    AddPoint:
    CALL AddLastPoint

    ;; Draws to the point in BC and DE.
    DrawTo:
    LD A,[DrawFlags]
    ADD A,A
    JR C,CheckReturn
    PUSH AF
    PUSH BC
    PUSH DE
    CALL DrawLineFromLast
    POP DE
    POP BC
    POP AF
    CheckReturn:
    ADD A,A
    JR C,Finish
    LD [GraphicCursorY],DE
    LD H,B
    LD L,C
    LD [GraphicCursorX],HL
    Finish:
    XOR A
    LD [DrawFlags],A
    RET
.endproc

;; The command N: the next command goes back to its start.
.proc DrawAndReturn
    LD A,DRAW_RETURN
    JR DrawBlank::SetFlag
.endproc

;; The command B: the next command moves without drawing.
.proc DrawBlank
    LD A,DRAW_BLANK
    SetFlag:
    LD HL,DrawFlags
    OR [HL]
    LD [HL],A
    RET
.endproc

;; The command A: turns the drawing by quarters.
;; In: DE = 0 to 3, carry = set for a number given
;; Errors: Illegal function call
.proc DrawSetAngle
    JR NC,DrawSetScale
    LD A,E
    CP 4
    JR NC,DrawSetScale
    LD [DrawAngle],A
    RET
.endproc

;; The command S: sets the scale, in quarters of a pixel, or 0 for whole pixels.
;; In: DE = 0 to 255, carry = set for a number given
;; Errors: Illegal function call
.proc DrawSetScale
    JP NC,IllegalFunctionCall
    LD A,D
    OR A
    JP NZ,IllegalFunctionCall
    LD A,E
    LD [DrawScale],A
    RET
.endproc

;; Scales a distance by <DrawScale> quarters.
;; In: DE = the distance
;; Out: DE = the distance scaled
.proc ScaleDistance
    LD A,[DrawScale]
    OR A
    RET Z
    LD HL,0
    NextTime:
    ADD HL,DE
    DEC A
    JR NZ,NextTime
    EX DE,HL
    LD A,D
    ADD A,A
    PUSH AF
    JR NC,Divide
    DEC DE
    Divide:
    CALL HalveDe
    CALL HalveDe
    POP AF
    RET NC
    LD A,D
    OR $C0
    LD D,A
    INC DE
    RET
.endproc

;; The command C: sets the color.
;; In: DE = the color, carry = set for a number given
;; Errors: Illegal function call
.proc DrawSetColor
    JR NC,DrawSetScale
    LD A,E
    CALL Bios::SetDrawColor
    JP C,IllegalFunctionCall
    RET
.endproc

;; Checks that a point is on the screen.
;; In: BC, DE = its X and Y
;; Errors: Illegal function call
.proc RequireOnScreen
    PUSH HL
    CALL Bios::ClipPoint
    JP NC,IllegalFunctionCall
    POP HL
    RET
.endproc
