; retrocore: style=strict

;; The statements and functions that draw at the graphics cursor.

.scope Drawing

;; ORIGIN: sets where the graphics coordinates are 0, and optionally the graphics window.
.proc Origin
    CALL GetCoordinates
    PUSH BC
    PUSH DE
    CALL Statements::SkipComma
    JR NC,NoWindow
    CALL GetCoordinates
    PUSH BC
    PUSH DE
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    CALL GetCoordinates
    ; on the stack: the origin, the left and right edges; now the top and bottom ones
    PUSH BC
    EX [SP],HL
    CALL Graphics::SetWindowHeight
    POP HL
    POP DE
    EX [SP],HL
    CALL Graphics::SetWindowWidth
    POP HL
    NoWindow:
    POP DE
    EX [SP],HL
    CALL Graphics::SetOrigin
    POP HL
    RET
.endproc

;; CLG: clears the graphics window, after it has set the paper if one is given.
.proc Clg
    CALL Statements::TestEnd
.if MODEL = 464
    JR C,NoPaper
    CALL Streams::GetInk
    CALL Graphics::SetPaper
    NoPaper:
.else
    CALL NC,SetPaper
.endif
    PUSH HL
    CALL Graphics::ClearWindow
    POP HL
    RET
.endproc

.if MODEL != 464

;; FILL: fills an area with an ink, in the memory that is free between the arrays and the strings.
.proc Fill
    CALL Streams::GetInk
    PUSH HL
    PUSH AF
    CALL Strings::CollectGarbage
    CALL Memory::GetFree                ; HL = the free bytes
    LD BC,29                            ; the least that BASIC gives the firmware
    CALL Helpers::CompareBc
    LD A,Error::MEMORY_FULL
    JP C,Errors::Raise
    EX DE,HL                            ; DE = the size, and HL = where it starts
    POP AF
    CALL Graphics::Fill
    POP HL
    RET
.endproc

;; MOVE: moves the graphics cursor.
.proc Move
    LD BC,Graphics::MoveAbsolute
    JR DrawWithInk
.endproc

;; MOVER: moves the graphics cursor by a distance.
.proc MoveR
    LD BC,Graphics::MoveRelative
    JR DrawWithInk
.endproc

.endif

;; DRAW: draws a line from the graphics cursor.
.proc Draw
    LD BC,Graphics::LineAbsolute
    JR DrawWithInk
.endproc

;; DRAWR: draws a line from the graphics cursor by a distance.
.proc DrawR
    LD BC,Graphics::LineRelative
    JR DrawWithInk
.endproc

;; PLOT: draws a point.
.proc Plot
    LD BC,Graphics::PlotAbsolute
    JR DrawWithInk
.endproc

;; PLOTR: draws a point at a distance from the graphics cursor.
.proc PlotR
    LD BC,Graphics::PlotRelative
    ; Falls into DrawWithInk.
.endproc

.if MODEL = 464

;; Calls BC with the coordinates from the statement, after its ink is set if it has one.
.proc DrawWithInk
    PUSH BC
    CALL GetCoordinates
    CALL Statements::SkipComma
    JR NC,NoInk
    CALL Streams::GetInk
    CALL Graphics::SetPen
    NoInk:
    JR MoveR::Call
.endproc

.elseif MODEL = 664

;; Calls BC with the coordinates from the statement, after its ink and mode are set if it has them.
.proc DrawWithInk
    PUSH BC
    CALL GetCoordinates
    CALL Statements::SkipComma
    JR NC,NoInk
    CP ','
    CALL NZ,SetPen
    NoInk:
    CALL Statements::SkipComma
    JR NC,Call
    LD A,4
    CALL Streams::GetByteBelow
    PUSH HL
    CALL Screen::SetAccess
    POP HL
    Call:
    EX [SP],HL
    PUSH BC
    EX [SP],HL
    POP BC                              ; BC = what to call, and the coordinates in DE and HL
    CALL Helpers::JumpToBc
    POP HL
    RET
.endproc

.else

;; Calls BC with the coordinates from the statement, after its ink and mode are set if it has them.
.proc DrawWithInk
    PUSH BC
    CALL GetCoordinates
    CALL Statements::SkipComma
    JR NC,NoInk
    CP ','
    CALL NZ,SetPen
    NoInk:
    CALL Statements::SkipComma
    JR NC,Call
    LD A,4
    CALL Streams::GetByteBelow
    PUSH HL
    CALL Screen::SetAccess
    POP HL
    Call:
    EX [SP],HL
    PUSH BC
    EX [SP],HL
    POP BC                              ; BC = what to call, and the coordinates in DE and HL
    CALL Helpers::JumpToBc
    POP HL
    RET
.endproc

.endif

;; TEST: gives the ink of a point.
.proc Test
    LD BC,Graphics::TestAbsolute
    JR TestR::WithCoordinates
.endproc

;; TESTR: gives the ink of a point at a distance from the graphics cursor.
.proc TestR
    LD BC,Graphics::TestRelative
    WithCoordinates:
    PUSH BC
    CALL GetCoordinates
.if MODEL = 464
    CALL Statements::Expect
    .byte ')'
.else
    CALL Statements::ExpectClose
.endif
    EX [SP],HL
    PUSH BC
    EX [SP],HL
    POP BC                              ; BC = what to call, and the coordinates in DE and HL
    CALL Helpers::JumpToBc
    CALL Values::SetByte
    POP HL
    RET
.endproc

.if MODEL = 464

;; MOVE: moves the graphics cursor.
.proc Move
    LD BC,Graphics::MoveAbsolute
    JR MoveR::WithCoordinates
.endproc

;; MOVER: moves the graphics cursor by a distance.
.proc MoveR
    LD BC,Graphics::MoveRelative
    WithCoordinates:
    PUSH BC
    CALL GetCoordinates
    Call:
    EX [SP],HL
    PUSH BC
    EX [SP],HL
    POP BC
    CALL Helpers::JumpToBc
    POP HL
    RET
.endproc

.endif

;; Reads two coordinates.
;; In: HL = the text
;; Out: DE = the first; BC = the second; HL = the text after them
.proc GetCoordinates
    CALL Arguments::GetInteger
    PUSH DE
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    CALL Arguments::GetInteger
    LD B,D
    LD C,E
    POP DE
    RET
.endproc

.if MODEL != 464

;; GRAPHICS PEN and GRAPHICS PAPER: set the inks for drawing, and whether the characters' background is drawn.
.proc GraphicsStatement
    CP Token::PAPER
    JR Z,Paper
    CALL Statements::Expect
    .byte Token::PEN
    CP ','                              ; only the mode is given
    CALL NZ,SetPen
    CALL Statements::SkipComma
    RET NC
    CALL Streams::GetSwitch
    JP Graphics::SetBackground
    Paper:
    CALL Statements::GetNext
    ; Falls into SetPaper.
.endproc

.proc SetPaper
    CALL Streams::GetInk
    JP Graphics::SetPaper
.endproc

.proc SetPen
    CALL Streams::GetInk
    JP Graphics::SetPen
.endproc

;; MASK: sets the pattern of lines, and whether they start with their first point.
;; Keeps: BC
.proc Mask
    CP ','
    JR Z,FirstPoint
    CALL Arguments::GetByte
    CALL Graphics::SetLineMask
    FirstPoint:
    CALL Statements::SkipComma
    RET NC
    CALL Streams::GetSwitch
    JP Graphics::SetFirstPoint
.endproc

.endif

.endscope
