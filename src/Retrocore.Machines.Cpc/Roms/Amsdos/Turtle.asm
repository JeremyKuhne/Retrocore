; retrocore: style=strict

;; Dr. LOGO's turtle: its commands, and lines that are cut at the edges.
;;
;; The turtle's place is a double from the center, x to the right and y up. A point on the screen has whole numbers: x
;; from the left side and y from the top, with 640 by 400 of them.

.scope Turtle continued

;; Sets up what depends on the size of the graphics.
.proc Initialize
    LD HL,0
    LD [Limits+4],HL                    ; the lowest y
    LD [Limits],HL                      ; the lowest x
    LD HL,[Width]
    DEC HL
    LD [Limits+2],HL
    LD HL,[Width]
    LD [Wraps],HL
    CALL CLibrary::Negate
    LD [Wraps+2],HL                     ; what moves the points back from the right side
    LD HL,[Width]
    LD DE,1
    EX DE,HL                            ; half of it
    CALL CLibrary::ShiftRight
    LD [CenterX],HL
    LD HL,[Height]
    LD [GraphicsHeight],HL
    DEC HL
    LD DE,1
    EX DE,HL
    CALL CLibrary::ShiftRight
    LD [CenterY],HL
    RET
.endproc

;; Sets the split and the sizes after a change of <ScreenKind>. A text screen before it becomes a clean one with
;; graphics.
.proc UpdateScreen
    CALL GetScreenKind
    LD DE,Screens::SPLIT
    CALL CLibrary::IsEqual
    JR Z,IsFull
    LD HL,[Height]
    EX DE,HL
    LD HL,[TextLines]
    CALL CLibrary::Divide               ; the height of a text line
    PUSH HL
    CALL GetSplitLine
    DEC HL                              ; the line before the text belongs to the graphics
    POP DE
    CALL CLibrary::Multiply
    JR SetHeight
    IsFull:
    LD HL,[Height]
    SetHeight:
    LD [GraphicsHeight],HL
    LD HL,[KindBefore]
    LD DE,Screens::SPLIT
    CALL CLibrary::IsEqual
    JR Z,SetSplit
    LD HL,[TextLines]
    PUSH HL
    CALL GetSplitLine
    PUSH HL
    CALL LogoDevices::ClearLines        ; clears the lines of the text
    POP DE
    POP DE
    SetSplit:
    CALL GetScreenKind
    LD DE,Screens::SPLIT
    CALL CLibrary::IsEqual
    JR Z,NoText
    CALL GetSplitLine
    JR Go
    NoText:
    LD HL,0
    Go:
    PUSH HL
    CALL LogoDevices::SetTextStart
    POP DE
    LD HL,[GraphicsHeight]
    DEC HL
    LD [Limits+6],HL
    LD HL,[GraphicsHeight]
    LD [Wraps+4],HL
    CALL CLibrary::Negate               ; what moves the points back from the bottom
    LD [Wraps+6],HL
    CALL IsWrapping
    JR Z,TestText
    CALL WrapTurtle
    TestText:
    LD HL,[KindBefore]
    LD DE,Screens::TEXT
    CALL CLibrary::IsEqual
    RET Z                               ; there were graphics on the screen
    CALL Clean
    RET
.endproc

;; Notes what the screen shows, before a change.
.proc NoteScreenKind
    LD HL,[ScreenKind]
    LD [KindBefore],HL
    RET
.endproc

;; FULLSCREEN: shows graphics only.
.proc ShowGraphics
    CALL NoteScreenKind
    LD HL,Screens::FULL
    LD [ScreenKind],HL
    JP UpdateScreen
.endproc

;; SPLITSCREEN: shows graphics and text.
.proc ShowSplit
    CALL NoteScreenKind
    LD HL,Screens::SPLIT
    LD [ScreenKind],HL
    JP UpdateScreen
.endproc

;; TEXTSCREEN: shows text only.
.proc ShowText
    LD HL,Screens::TEXT
    LD [ScreenKind],HL
    JP LogoDevices::ShowText
.endproc

;; Gives what the screen shows.
;; Out: HL = one of <Screens>
.proc GetScreenKind
    CALL CLibrary::Enter
    LD HL,[ScreenKind]
    RET
.endproc

;; SETSPLIT: sets the first line of the text on a split screen, for the next change of the screen.
;; In: SP = the stack, which after the return address has the line, counted from 1
.proc SetSplitLine
    CALL CLibrary::Enter
    LD HL,8
    ADD HL,SP
    LD E,[HL]                           ; the argument
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [SplitLine],HL
    RET
.endproc

;; Gives the first line of the text on a split screen.
;; Out: HL = the line, counted from 1
.proc GetSplitLine
    CALL CLibrary::Enter
    LD HL,[SplitLine]
    RET
.endproc

;; Gives the background's pen.
;; Out: HL = the pen
.proc GetBackground
    CALL CLibrary::Enter
    LD HL,[Background]
    RET
.endproc

;; SETBG: sets the background's pen.
;; In: SP = the stack, which after the return address has the pen
.proc SetBackground
    CALL CLibrary::Enter
    CALL ToggleTurtle                   ; takes the turtle away
    LD HL,8
    ADD HL,SP
    LD E,[HL]                           ; the argument
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [Background],HL
    PUSH HL
    CALL LogoDevices::BackgroundChanged
    POP DE
    JP ToggleTurtle                     ; shows it again
.endproc

;; PD: the turtle draws with its pen.
.proc LowerPen
    LD HL,Pens::DOWN
    LD A,L
    LD [PenState],A
    CALL GetPenColor
    LD A,L
    LD [PenInUse],A
    RET
.endproc

;; PU: the turtle doesn't draw.
.proc LiftPen
    LD HL,Pens::UP
    LD A,L
    LD [PenState],A
    RET
.endproc

;; PE: the turtle erases what it goes over.
.proc ErasePen
    LD HL,Pens::ERASE
    LD A,L
    LD [PenState],A
    CALL GetBackground
    LD A,L
    LD [PenInUse],A
    RET
.endproc

;; PX: the turtle turns the points that it goes over around.
.proc ReversePen
    LD HL,Pens::REVERSE
    LD A,L
    LD [PenState],A
    CALL GetPenColor
    LD A,L
    LD [PenInUse],A
    RET
.endproc

;; Gives what the pen does.
;; Out: HL = one of <Pens>
.proc GetPenState
    CALL CLibrary::Enter
    LD HL,[PenState]
    LD H,0
    RET
.endproc

;; SETPC: sets the turtle's pen.
;; In: SP = the stack, which after the return address has the pen
.proc SetPenColor
    CALL CLibrary::Enter
    CALL ToggleTurtle
    LD HL,8
    ADD HL,SP
    LD E,[HL]                           ; the argument
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [PenColor],HL
    CALL ToggleTurtle
    CALL GetPenState
    LD DE,Pens::ERASE
    CALL CLibrary::IsEqual
    RET NZ                              ; it is still erasing
    LD HL,[PenColor]
    LD A,L
    LD [PenInUse],A
    RET
.endproc

;; Gives the turtle's pen.
;; Out: HL = the pen
.proc GetPenColor
    CALL CLibrary::Enter
    LD HL,[PenColor]
    RET
.endproc

;; FD: moves the turtle in the direction of its heading, and draws if the pen is down.
;; In: SP = the stack, which after the return address has the distance, a double
.proc MoveForward
    CALL CLibrary::Enter

    ; y = the cosine of the heading times the distance, and the old y.
    LD HL,Heading
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL Doubles::Cosine
    CALL CLibrary::DropDouble           ; the heading goes off the stack
    LD HL,8                             ; the distance
    ADD HL,SP
    CALL Doubles::LoadSecond
    CALL Doubles::Multiply
    LD HL,PositionY
    CALL Doubles::LoadSecond
    CALL Doubles::Add
    CALL Doubles::Push                  ; the second argument of <MoveTo>

    ; x = the sine of the heading times the distance, and the old x.
    LD HL,Heading
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL Doubles::Sine
    CALL CLibrary::DropDouble
    LD HL,$10                           ; the distance, under y
    ADD HL,SP
    CALL Doubles::LoadSecond
    CALL Doubles::Multiply
    LD HL,PositionX
    CALL Doubles::LoadSecond
    CALL Doubles::Add
    CALL Doubles::Push
    CALL MoveTo
    EX DE,HL                            ; the arguments go off the stack
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    RET
.endproc

;; SETPOS: moves the turtle to a place, and draws if the pen is down.
;; In: SP = the stack, which after the return address has x and y, doubles
.proc SetPosition
    CALL CLibrary::Enter
    LD HL,$10                           ; y
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    LD HL,$10                           ; x, because y is on the stack again
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL MoveTo
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    RET
.endproc

;; RT: turns the turtle.
;; In: SP = the stack, which after the return address has the angle in degrees, a double, a negative one turns it to the
;;   left
.proc TurnRight
    CALL CLibrary::Enter
    LD HL,Heading
    CALL Doubles::LoadFirst
    LD HL,8
    ADD HL,SP
    CALL Doubles::LoadSecond
    CALL Doubles::Add
    CALL Doubles::Push
    CALL SetHeading
    EX DE,HL
    CALL CLibrary::DropDouble
    RET
.endproc

;; SETH: sets the turtle's heading.
;; In: SP = the stack, which after the return address has the heading in degrees, a double
.proc SetHeading
    CALL CLibrary::Enter
    CALL ToggleTurtle                   ; takes the turtle away
    LD HL,Heading
    PUSH HL
    LD HL,$0A                           ; the argument
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL NormalizeAngle
    CALL CLibrary::DropDouble
    POP HL
    CALL Doubles::Store
    CALL Doubles::ToInteger
    LD [HeadingDegrees],HL
    JP ToggleTurtle                     ; shows it again
.endproc

;; Gives the turtle's heading.
;; Out: Doubles::First = the degrees
.proc GetHeading
    LD HL,Heading
    JP Doubles::LoadFirst
.endproc

;; CLEAN: clears the graphics, but leaves the turtle where it is.
.proc Clean
    LD HL,[Limits+6]
    PUSH HL
    LD HL,[Background]
    PUSH HL
    CALL LogoDevices::ClearGraphics
    POP DE
    POP DE
    JP ToggleTurtle
.endproc

;; Gives the point for DOT. If the edges are connected, a place outside gets the point on the other side.
;; In: SP = the stack, which after the return address has x and y, doubles
;; Out: TargetX, TargetY = the point
.proc GetDotPoint
    CALL CLibrary::Enter
    LD HL,$10
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL CheckRange
    CALL CLibrary::DropDouble
    CALL Doubles::Push
    LD HL,$10
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL CheckRange
    CALL CLibrary::DropDouble
    CALL Doubles::Push
    CALL ToPoint                        ; the point of what <CheckRange> has left
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    LD HL,[TargetY]
    PUSH HL
    LD HL,[TargetX]
    PUSH HL
    CALL CheckFence
    POP DE
    POP DE
    CALL IsWrapping
    JR Z,Done

    ; The point on the other side.
    LD HL,[Width]
    LD DE,[TargetX]
    CALL CLibrary::Remainder            ; the rest of a division by the width
    LD [TargetX],HL
    LD DE,0
    EX DE,HL
    CALL CLibrary::IsDeLower
    JR Z,WrapY
    LD HL,[Width]
    EX DE,HL
    LD HL,[TargetX]
    ADD HL,DE
    LD [TargetX],HL
    WrapY:
    LD HL,[GraphicsHeight]
    LD DE,[TargetY]
    CALL CLibrary::Remainder
    LD [TargetY],HL
    LD DE,0
    EX DE,HL
    CALL CLibrary::IsDeLower
    JR Z,Done
    LD HL,[GraphicsHeight]
    EX DE,HL
    LD HL,[TargetY]
    ADD HL,DE
    LD [TargetY],HL
    Done:
    RET
.endproc

;; DOT: draws a point.
;; In: SP = the stack, which after the return address has x and y, doubles
.proc DrawDotAt
    CALL CLibrary::Enter
    LD HL,$10
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    LD HL,$10
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL GetDotPoint
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    LD HL,[PenInUse]                    ; <PenInUse> and <PenState>
    PUSH HL
    LD HL,[TargetY]
    PUSH HL
    LD HL,[TargetX]
    PUSH HL
    CALL DrawDot
    POP DE
    POP DE
    POP DE
    RET
.endproc

;; Gives the turtle's x.
;; Out: Doubles::First = x
.proc GetX
    LD HL,PositionX
    JP Doubles::LoadFirst
.endproc

;; Gives the turtle's y.
;; Out: Doubles::First = y
.proc GetY
    LD HL,PositionY
    JP Doubles::LoadFirst
.endproc

;; Gives the point on the screen for a place.
;; In: SP = the stack, which after the return address has x and y, doubles
;; Out: TargetX, TargetY = the point
.proc ToPoint
    CALL CLibrary::EnterWithLocals
    .word -16 & $FFFF
    LD HL,$18                           ; x
    ADD HL,SP
    PUSH HL
    LD HL,[CenterX]                     ; x from the left side = the center's + x
    CALL Doubles::FromInteger
    CALL Doubles::Swap
    POP HL
    PUSH HL
    CALL Doubles::LoadFirst
    CALL Doubles::Add
    POP HL
    CALL Doubles::Store
    LD HL,$20                           ; y
    ADD HL,SP
    PUSH HL
    LD HL,[CenterY]                     ; y from the top = the center's - y
    CALL Doubles::FromInteger
    LD HL,$22
    ADD HL,SP
    CALL Doubles::LoadSecond
    CALL Doubles::Subtract
    POP HL
    CALL Doubles::Store
    LD HL,$18                           ; x
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL Round
    EX DE,HL
    CALL CLibrary::DropDouble
    EX DE,HL
    LD [TargetX],HL
    LD HL,$20                           ; y
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL Round
    EX DE,HL
    CALL CLibrary::DropDouble
    EX DE,HL
    LD [TargetY],HL
    RET
.endproc

;; Sets the turtle's point from its place.
;; Out: PointX, PointY, TargetX, TargetY = the point
.proc UpdatePoint
    LD HL,PositionY
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    LD HL,PositionX
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL ToPoint
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    LD HL,[TargetX]
    LD [PointX],HL
    LD HL,[TargetY]
    LD [PointY],HL
    RET
.endproc

;; HT: takes the turtle away.
.proc HideTurtle
    CALL GetIsShown
    RET Z
    CALL ToggleTurtle
    LD HL,0
    LD [IsShown],HL
    RET
.endproc

;; ST: shows the turtle.
.proc ShowTurtle
    CALL GetIsShown
    RET NZ
    LD HL,1
    LD [IsShown],HL
    CALL ToggleTurtle
    RET
.endproc

;; Tells if the turtle is shown.
;; Out: HL = 1 if it is, or 0; zero = set for 0
.proc GetIsShown
    CALL CLibrary::Enter
    LD HL,[IsShown]
    RET
.endproc

;; WINDOW: the turtle can leave the screen.
.proc SetWindow
    LD HL,Edges::WINDOW
    LD [EdgeKind],HL
    RET
.endproc

;; WRAP: the turtle comes back on the other side.
.proc SetWrap
    CALL ToggleTurtle
    LD HL,Edges::WRAP
    LD [EdgeKind],HL
    LD HL,[GraphicsHeight]
    LD A,H
    OR L
    JR Z,Done
    CALL WrapTurtle
    Done:
    JP ToggleTurtle
.endproc

;; FENCE: the turtle can't leave the screen. It is an error if it is outside now.
.proc SetFence
    LD HL,[PointY]
    PUSH HL
    LD HL,[PointX]
    PUSH HL
    CALL IsOutside
    POP DE
    POP DE
    JR Z,Set
    CALL OutOfBounds
    Set:
    LD HL,Edges::FENCE
    LD [EdgeKind],HL
    RET
.endproc

;; Gives what happens at the edge.
;; Out: HL = one of <Edges>
.proc GetEdgeKind
    CALL CLibrary::Enter
    LD HL,[EdgeKind]
    RET
.endproc

;; Moves the turtle's place by whole screens until it is on the screen.
.proc WrapTurtle
    JR TestLeft
    Left:
    CALL UpdatePoint
    TestLeft:
    LD HL,[PointX]
    LD DE,0
    EX DE,HL
    CALL CLibrary::IsDeLower
    JR Z,GoRight
    LD HL,PositionY
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    LD HL,PositionX
    PUSH HL
    LD HL,[Width]                       ; x + the width
    CALL Doubles::FromInteger
    CALL Doubles::Swap
    POP HL
    PUSH HL
    CALL Doubles::LoadFirst
    CALL Doubles::Add
    POP HL
    CALL Doubles::Store
    CALL Doubles::Push
    CALL ToPoint
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    JR Left
    GoRight:
    JR TestRight
    Right:
    CALL UpdatePoint
    TestRight:
    LD HL,[PointX]
    EX DE,HL
    LD HL,[Width]
    CALL CLibrary::IsDeNotLower
    JR Z,GoTop
    LD HL,PositionY
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    LD HL,PositionX
    PUSH HL
    LD HL,[Width]                       ; x - the width
    CALL Doubles::FromInteger
    CALL Doubles::Swap
    POP HL
    PUSH HL
    CALL Doubles::LoadFirst
    CALL Doubles::Subtract
    POP HL
    CALL Doubles::Store
    CALL Doubles::Push
    CALL ToPoint
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    JR Right
    GoTop:
    JR TestTop
    Top:
    CALL UpdatePoint
    TestTop:
    LD HL,[PointY]
    LD DE,0
    EX DE,HL
    CALL CLibrary::IsDeLower
    JR Z,GoBottom
    LD HL,PositionY
    PUSH HL
    LD HL,[GraphicsHeight]              ; y - the height, because y counts up
    CALL Doubles::FromInteger
    CALL Doubles::Swap
    POP HL
    PUSH HL
    CALL Doubles::LoadFirst
    CALL Doubles::Subtract
    POP HL
    CALL Doubles::Store
    CALL Doubles::Push
    LD HL,PositionX
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL ToPoint
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    JR Top
    GoBottom:
    JR TestBottom
    Bottom:
    CALL UpdatePoint
    TestBottom:
    LD HL,[PointY]
    EX DE,HL
    LD HL,[GraphicsHeight]
    CALL CLibrary::IsDeNotLower
    RET Z
    LD HL,PositionY
    PUSH HL
    LD HL,[GraphicsHeight]              ; y + the height
    CALL Doubles::FromInteger
    CALL Doubles::Swap
    POP HL
    PUSH HL
    CALL Doubles::LoadFirst
    CALL Doubles::Add
    POP HL
    CALL Doubles::Store
    CALL Doubles::Push
    LD HL,PositionX
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL ToPoint
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    JR Bottom
.endproc

;; Does nothing, and nothing calls it.
.proc Nothing
    RET
.endproc

;; Rounds a number to a whole one.
;; In: SP = the stack, which after the return address has the number, a double
;; Out: HL = the whole number
.proc Round
    CALL CLibrary::Enter
    LD HL,8                             ; the argument
    ADD HL,SP
    CALL Doubles::LoadFirst
    LD HL,Zero
    CALL Doubles::LoadSecond
    CALL Doubles::IsNotLower
    JR Z,Negative                       ; it is negative
    CALL Doubles::LoadFirstNext
    .byte $40, $80, $00, $00, $00, $00, $00, $00 ; 0.5
    JR Add
    Negative:
    CALL Doubles::LoadFirstNext
    .byte $C0, $7F, $FF, $FF, $FF, $FF, $FF, $B8 ; just above -0.5
    Add:
    LD HL,8
    ADD HL,SP
    CALL Doubles::LoadSecond
    CALL Doubles::Add
    JP Doubles::ToInteger
.endproc

;; Goes to LOGO's error if a coordinate is too large, more than 16000 to either side.
;; In: SP = the stack, which after the return address has the coordinate, a double
;; Out: Doubles::First = the coordinate
.proc CheckRange
    CALL CLibrary::Enter
    LD HL,8                             ; the argument
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::LoadSecondNext
    .byte $C2, $3E, $80, $00, $00, $00, $00, $00 ; -16000
    CALL Doubles::IsNotLower
    JR Z,Fail
    LD HL,8
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::LoadSecondNext
    .byte $42, $3E, $80, $00, $00, $00, $00, $00 ; 16000
    CALL Doubles::IsNotHigher
    JR Z,Fail
    LD HL,8
    ADD HL,SP
    JP Doubles::LoadFirst
    Fail:
    JP OutOfBounds
.endproc

;; Turns one coordinate of the turtle's corners by half circles.
;; In: SP = the stack, which after the return address has the coordinate, a signed byte in a word, the quarter circles
;; Out: HL = the coordinate
.proc TurnCorner
    CALL CLibrary::Enter
    LD HL,8                             ; the first argument
    ADD HL,SP
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD H,B
    LD L,C
    LD DE,$80
    CALL CLibrary::And
    JR Z,Turn
    LD HL,$FF00
    LD D,B
    LD E,C
    CALL CLibrary::Or
    LD B,H
    LD C,L
    Turn:
    LD HL,$0A                           ; the second argument
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,2                             ; after 2 or 3 quarter circles: the other direction
    CALL CLibrary::And
    JR Z,Done
    LD H,B
    LD L,C
    CALL CLibrary::Negate
    RET
    Done:
    LD H,B
    LD L,C
    RET
.endproc

;; Draws the turtle if it is to be shown, or takes it away: its points are turned around.
.proc ToggleTurtle
    CALL CLibrary::Enter
    CALL GetIsShown
    RET Z
    CALL GetPenColor
    LD A,L
    LD [TurtlePen],A
    LD HL,[HeadingDegrees]
    INC HL
    INC HL
    INC HL
    LD DE,6                             ; a picture for each 6 degrees
    EX DE,HL
    CALL CLibrary::Divide
    LD DE,15                            ; 15 pictures in a quarter circle
    EX DE,HL
    CALL CLibrary::Remainder
    LD [Shape],HL
    LD HL,[HeadingDegrees]
    INC HL
    INC HL
    INC HL
    LD DE,90
    EX DE,HL
    CALL CLibrary::Divide
    LD [Quadrant],HL
    LD DE,1                             ; the second and the fourth quarter are a mirror's picture
    CALL CLibrary::And
    JR Z,GetShape
    LD HL,[Shape]
    LD DE,15
    CALL CLibrary::Xor
    LD [Shape],HL
    GetShape:
    LD HL,[Shape]
    LD DE,6                             ; 6 bytes for each picture
    CALL CLibrary::Multiply
    LD DE,Shapes
    ADD HL,DE
    LD [NextOffset],HL
    LD HL,[PointX]
    LD [Corners],HL
    LD HL,[PointY]
    LD [Corners+2],HL
    LD HL,Corners+4
    LD B,H                              ; BC = the first corner
    LD C,L
    JR Loop
    Next:
    LD HL,4
    LD D,B
    LD E,C
    ADD HL,DE
    LD B,H
    LD C,L
    Loop:
    LD D,B
    LD E,C
    LD HL,NextOffset
    CALL CLibrary::IsDeBelow            ; all three corners are done
    JR Z,Close

    ; The line starts at the point before.
    LD HL,-4 & $FFFF
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [Line],HL
    LD HL,-2 & $FFFF
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [Line+2],HL
    LD HL,[Quadrant]
    PUSH HL
    LD HL,[NextOffset]
    INC HL
    LD [NextOffset],HL
    LD E,[HL]
    LD D,0
    PUSH DE
    CALL TurnCorner
    POP DE
    POP DE
    EX DE,HL
    LD HL,[Corners]                     ; x of the corner
    ADD HL,DE
    EX DE,HL
    LD H,B
    LD L,C
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL
    LD [Line+4],HL
    LD HL,[Quadrant]
    INC HL
    PUSH HL
    LD HL,[NextOffset]
    INC HL
    LD [NextOffset],HL
    LD E,[HL]
    LD D,0
    PUSH DE
    CALL TurnCorner
    POP DE
    POP DE
    EX DE,HL
    LD HL,[Corners+2]                   ; y of the corner
    ADD HL,DE
    EX DE,HL
    LD HL,2
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL
    LD [Line+6],HL
    LD HL,[TurtlePen]
    PUSH HL
    LD HL,[Line+6]
    PUSH HL
    LD HL,[Line+4]
    PUSH HL
    CALL DrawDot                        ; the corner itself, which the two lines turn around twice
    POP DE
    POP DE
    LD HL,[TurtlePen]
    EX [SP],HL
    CALL DrawLine
    POP DE
    JP Next
    Close:
    LD HL,[Corners+12]
    LD [Line],HL
    LD HL,[Corners+14]
    LD [Line+2],HL
    LD HL,[Corners]
    LD [Line+4],HL
    LD HL,[Corners+2]
    LD [Line+6],HL
    LD HL,[TurtlePen]
    PUSH HL
    CALL DrawLine
    POP DE
    RET
.endproc

;; Moves the turtle to a place, and draws if the pen is down.
;; In: SP = the stack, which after the return address has x and y, doubles
.proc MoveTo
    CALL CLibrary::Enter
    LD HL,$10
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL CheckRange
    CALL CLibrary::DropDouble
    CALL Doubles::Push
    LD HL,$10
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::Push
    CALL CheckRange
    CALL CLibrary::DropDouble
    CALL Doubles::Push
    CALL ToPoint
    EX DE,HL
    LD HL,$10
    ADD HL,SP
    LD SP,HL
    LD HL,[TargetY]
    PUSH HL
    LD HL,[TargetX]
    PUSH HL
    CALL CheckFence                     ; an error if there is a fence and the point is outside
    POP DE
    POP DE
    CALL ToggleTurtle                   ; takes the turtle away
    LD HL,[PointX]
    LD [Line],HL
    LD HL,[PointY]
    LD [Line+2],HL
    LD HL,[TargetX]
    LD [PointX],HL
    LD [Line+4],HL
    LD HL,[TargetY]
    LD [PointY],HL
    LD [Line+6],HL
    LD HL,PositionX
    PUSH HL
    LD HL,$0A                           ; x
    ADD HL,SP
    CALL Doubles::LoadFirst
    POP HL
    CALL Doubles::Store
    LD HL,PositionY
    PUSH HL
    LD HL,$12                           ; y
    ADD HL,SP
    CALL Doubles::LoadFirst
    POP HL
    CALL Doubles::Store
    CALL IsWrapping
    JP Z,NoWrap
    CALL GetPenState
    JP Z,Wrap
    Next:
    LD HL,[PenInUse]
    PUSH HL
    CALL DrawLine
    POP DE
    LD [CutEdge],HL                     ; the edge where the line left the screen
    LD DE,1
    EX DE,HL
    CALL CLibrary::ShiftRight
    LD B,H
    LD C,L
    LD HL,[TargetY]
    PUSH HL
    LD HL,[TargetX]
    PUSH HL
    CALL IsOutside
    POP DE
    POP DE
    JR Z,Wrap                           ; the end is on the screen

    ; The line goes on from the other side, and its end moves by the same distance.
    LD HL,[Line+4]
    LD [Line],HL
    LD HL,[Line+6]
    LD [Line+2],HL
    LD HL,[CutEdge]
    ADD HL,HL
    LD DE,Wraps
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD HL,Line
    ADD HL,BC
    ADD HL,BC
    POP DE
    PUSH HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADD HL,DE
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,[TargetX]
    LD [Line+4],HL
    LD HL,[TargetY]
    LD [Line+6],HL
    LD HL,[CutEdge]
    ADD HL,HL
    LD DE,Wraps
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD HL,Line+4
    ADD HL,BC
    ADD HL,BC
    POP DE
    PUSH HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADD HL,DE
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,[Line+4]
    LD [TargetX],HL
    LD HL,[Line+6]
    LD [TargetY],HL
    JP Next
    Wrap:
    CALL WrapTurtle
    JR Done
    NoWrap:
    CALL GetPenState
    JR Z,Done
    LD HL,[PenInUse]
    PUSH HL
    CALL DrawLine
    POP DE
    Done:
    JP ToggleTurtle                     ; shows the turtle again
.endproc

;; Draws the part of a line that is on the screen.
;; In: Line = the line; SP = the stack, which after the return address has the pen in the low byte, and one of <Pens> in
;;   the high one
;; Out: HL = the last edge where the line was cut, or -1; <Line> = the part of it
.proc DrawLine
    CALL CLibrary::Enter
    LD HL,-1 & $FFFF
    LD [EdgeBefore],HL
    LD [LastEdge],HL
    LD [ResultEdge],HL
    LD HL,0
    LD [IsLineOutside],HL
    LD HL,-1 & $FFFF
    LD [LineEnd],HL
    NextEnd:
    LD HL,[LineEnd]
    INC HL
    LD [LineEnd],HL
    LD DE,2
    EX DE,HL
    CALL CLibrary::IsDeLower
    JP Z,Draw
    LD HL,-1 & $FFFF
    LD B,H
    LD C,L
    NextCoordinate:
    INC BC                              ; BC = 0 for x, 1 for y
    LD H,B
    LD L,C
    LD DE,2
    EX DE,HL
    CALL CLibrary::IsDeLower
    JR Z,GoEnd
    LD H,B
    LD L,C
    ADD HL,HL
    ADD HL,HL
    LD DE,Limits                        ; the lowest value
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD H,B
    LD L,C
    ADD HL,HL
    PUSH HL
    LD HL,[LineEnd]
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Line
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [Coordinate],HL
    POP DE
    EX DE,HL
    CALL CLibrary::IsDeLower
    JR Z,TestHigh
    LD HL,0                             ; the lower edge
    PUSH HL
    PUSH BC
    LD HL,[LineEnd]
    PUSH HL
    CALL CutLine
    POP DE
    POP DE
    POP DE
    LD [ResultEdge],HL
    JR GoCoordinate
    TestHigh:
    LD H,B
    LD L,C
    ADD HL,HL
    ADD HL,HL
    LD DE,Limits+2                      ; the highest value
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD HL,[Coordinate]
    POP DE
    EX DE,HL
    CALL CLibrary::IsHlLower
    JR Z,GoCoordinate
    LD HL,1                             ; the higher edge
    PUSH HL
    PUSH BC
    LD HL,[LineEnd]
    PUSH HL
    CALL CutLine
    POP DE
    POP DE
    POP DE
    LD [ResultEdge],HL
    GoCoordinate:
    JR NextCoordinate
    GoEnd:
    JP NextEnd
    Draw:
    LD HL,[IsLineOutside]
    LD A,H
    OR L
    JR NZ,Done
    LD HL,[Line+2]
    PUSH HL
    LD HL,[Line]
    PUSH HL
    CALL IsOutside
    POP DE
    POP DE
    JR NZ,Done
    LD HL,[Line+6]
    PUSH HL
    LD HL,[Line+4]
    PUSH HL
    CALL IsOutside
    POP DE
    POP DE
    JR NZ,Done
    LD HL,8
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD HL,[Line+6]
    PUSH HL
    LD HL,[Line+4]
    PUSH HL
    LD HL,[Line+2]
    PUSH HL
    LD HL,[Line]
    PUSH HL
    CALL LogoDevices::PlotLine
    EX DE,HL
    LD HL,$0A
    ADD HL,SP
    LD SP,HL
    Done:
    LD HL,[ResultEdge]
    RET
.endproc

;; Cuts a line at an edge: moves one end of it there. If the line is parallel to the edge, the end gets the coordinate
;; in <Limit>, which is still that of an earlier cut, if there was one.
;; In: SP = the stack, which after the return address has the end, 0 or 1, 0 for x or 1 for y, 0 for the lower edge or 1
;;   for the higher one
;; Out: HL = the edge's number; <IsLineOutside> = 1 if the line was cut at this edge before
.proc CutLine
    CALL CLibrary::Enter
    LD HL,$0A                           ; BC = 0 for x, 1 for y
    ADD HL,SP
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD HL,8
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [EndToCut],HL
    LD H,B
    LD L,C
    ADD HL,HL
    PUSH HL
    LD HL,[EndToCut]
    LD DE,1
    CALL CLibrary::Subtract             ; the other end's coordinate
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Line
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD H,B
    LD L,C
    ADD HL,HL
    PUSH HL
    LD HL,[EndToCut]
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Line
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    CALL CLibrary::Subtract             ; this end's coordinate less the other's
    LD [Extent],HL
    LD A,H
    OR L
    JP Z,SetCoordinate                  ; the line is parallel to the edge: <Limit> stays as it was
    LD HL,[Extent]
    CALL Doubles::FromInteger
    CALL Doubles::Push

    ; The other coordinate moves in proportion: by the difference of the ends in it, times the distance from the edge,
    ; divided by the size.
    LD HL,1
    LD D,B
    LD E,C
    EX DE,HL
    CALL CLibrary::Subtract
    ADD HL,HL
    PUSH HL
    LD HL,[EndToCut]
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Line
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD HL,1
    LD D,B
    LD E,C
    EX DE,HL
    CALL CLibrary::Subtract
    ADD HL,HL
    PUSH HL
    LD HL,[EndToCut]
    LD DE,1
    CALL CLibrary::Subtract
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Line
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    CALL CLibrary::Subtract             ; the other end's less this end's
    CALL Doubles::FromInteger
    CALL Doubles::Push
    LD HL,$1C                           ; the third argument, under two doubles
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    ADD HL,HL
    PUSH HL
    LD H,B
    LD L,C
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Limits
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [Limit],HL
    PUSH HL
    LD H,B
    LD L,C
    ADD HL,HL
    PUSH HL
    LD HL,[EndToCut]
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Line
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    CALL CLibrary::Subtract             ; this end's distance from the edge
    CALL Doubles::FromInteger
    CALL Doubles::Pop
    CALL Doubles::Multiply
    CALL Doubles::Pop
    CALL Doubles::Divide
    CALL Doubles::Push
    CALL Round                          ; the change, rounded
    EX DE,HL
    CALL CLibrary::DropDouble
    PUSH DE
    LD HL,1
    LD D,B
    LD E,C
    EX DE,HL
    CALL CLibrary::Subtract
    ADD HL,HL
    PUSH HL
    LD HL,[EndToCut]
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Line
    ADD HL,DE
    POP DE
    PUSH HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADD HL,DE
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    SetCoordinate:
    LD HL,[Limit]
    PUSH HL
    LD H,B
    LD L,C
    ADD HL,HL
    PUSH HL
    LD HL,[EndToCut]
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    LD DE,Line
    ADD HL,DE
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    LD H,B
    LD L,C
    ADD HL,HL
    EX DE,HL
    LD HL,$0C                           ; the third argument
    ADD HL,SP
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADD HL,DE
    LD [Edge],HL                        ; 2 for y, and 1 for the higher edge
    EX DE,HL
    LD HL,[LastEdge]
    CALL CLibrary::IsEqual
    JR Z,TestBefore
    LD HL,1
    LD [IsLineOutside],HL
    TestBefore:
    LD HL,[Edge]
    EX DE,HL
    LD HL,[EdgeBefore]
    CALL CLibrary::IsEqual
    JR Z,NoteEdge
    LD HL,1
    LD [IsLineOutside],HL
    NoteEdge:
    LD HL,[LastEdge]
    LD [EdgeBefore],HL
    LD HL,[Edge]
    LD [LastEdge],HL
    LD HL,[Edge]
    RET
.endproc

;; Tells if the turtle comes back on the other side at the edges.
;; Out: HL = 1 if it does, or 0; zero = set for 0
.proc IsWrapping
    CALL CLibrary::Enter
    LD HL,[EdgeKind]
    LD DE,Edges::WRAP
    CALL CLibrary::IsEqual
    JR Z,No
    LD HL,[GraphicsHeight]
    LD A,H
    OR L
    JR NZ,Yes
    No:
    LD HL,0
    RET
    Yes:
    LD HL,1
    RET
.endproc

;; Goes to LOGO's error if a point is outside and there is a fence.
;; In: SP = the stack, which after the return address has x and y of the point
.proc CheckFence
    CALL CLibrary::Enter
    LD HL,[EdgeKind]
    LD DE,Edges::FENCE
    CALL CLibrary::IsEqual
    JR Z,Done
    LD HL,$0A                           ; y
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD HL,$0A                           ; x
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    CALL IsOutside
    POP DE
    POP DE
    JR Z,Done
    CALL OutOfBounds
    Done:
    RET
.endproc

;; Makes an angle one from 0 up to 360 degrees.
;; In: SP = the stack, which after the return address has the angle, a double
;; Out: Doubles::First = the angle
.proc NormalizeAngle
    CALL CLibrary::Enter
    TestHigh:
    LD HL,8
    ADD HL,SP
    CALL Doubles::LoadFirst
    LD HL,FullCircle
    CALL Doubles::LoadSecond
    CALL Doubles::IsNotLower
    JR Z,TestLow
    LD HL,8
    ADD HL,SP
    PUSH HL
    LD HL,FullCircle                    ; less 360
    CALL Doubles::LoadFirst
    CALL Doubles::Swap
    POP HL
    PUSH HL
    CALL Doubles::LoadFirst
    CALL Doubles::Subtract
    POP HL
    CALL Doubles::Store
    JR TestHigh
    TestLow:
    LD HL,8
    ADD HL,SP
    CALL Doubles::LoadFirst
    CALL Doubles::LoadSecondNext
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; 0
    CALL Doubles::IsLower
    JR Z,Done
    LD HL,8
    ADD HL,SP
    PUSH HL
    LD HL,FullCircle                    ; plus 360
    CALL Doubles::LoadFirst
    CALL Doubles::Swap
    POP HL
    PUSH HL
    CALL Doubles::LoadFirst
    CALL Doubles::Add
    POP HL
    CALL Doubles::Store
    JR TestLow
    Done:
    LD HL,8
    ADD HL,SP
    JP Doubles::LoadFirst
.endproc

;; Tells if a point is outside of the graphics.
;; In: SP = the stack, which after the return address has x and y of the point
;; Out: HL = 0 and zero = set if it is inside, or L = 1 and zero = clear if not
.proc IsOutside
    PUSH BC
    LD HL,4
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD HL,[Limits+6]                    ; the highest y
    LD A,H
    RLA
    JR C,Yes                            ; there are no graphics
    SBC HL,BC                           ; a negative y is too large as well
    JR C,Yes
    LD HL,[Limits+2]
    SBC HL,DE
    JR C,Yes
    POP BC
    LD HL,0
    AND L
    RET
    Yes:
    POP BC
    LD HL,1
    OR L
    RET
.endproc

;; Draws a point if it is on the screen. The arguments stay where they are for the routines that it calls.
;; In: SP = the stack, which after the return address has x and y of the point, the pen in the low byte, and one of
;;   <Pens> in the high one
.proc DrawDot
    POP HL
    LD [DotReturn],HL
    CALL IsOutside
    JR NZ,Return
    CALL LogoDevices::PlotDot
    Return:
    LD HL,[DotReturn]
    JP [HL]
.endproc

.endscope
