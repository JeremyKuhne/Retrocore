; retrocore: style=strict

;; The graphics pack: plotting and testing points, lines, characters at any place, and filling areas.
;;
;; A program's coordinates count from the origin that it sets, and are the same in all modes: 640 points across and 400
;; up, so that several of them are one pixel. <Graphics::FromUser> turns them into the pixel's x, from the left, and y,
;; from the bottom. "As the program counts" and "in pixels" say below which of the two a routine takes.
;;
;; Points outside the window are not drawn.

.scope Graphics continued

;; Sets the graphics up: pen 1, paper 0, and the origin and the position in the bottom left corner of the whole screen.
;; Keeps: IX, IY
;; Also: GRA_INITIALISE (SOFT968)
.proc Initialize
    CALL Reset
    LD HL,0<<8|1
    ; Falls into SetInks.
.endproc

;; Sets the inks, and the origin, the position and the window to their start. The screen's mode calls it.
;; In: H = the paper; L = the pen
;; Keeps: BC, IX, IY
.proc SetInks
    LD A,H
    CALL SetPaper
    LD A,L
    CALL SetPen
    LD HL,0
    LD D,H
    LD E,L
    CALL SetOrigin                      ; the origin, and the position with it
    LD DE,$8000                         ; from as far to the left and down as can be, which gets cut to the screen
    LD HL,$7FFF                         ; to as far to the right and up
    PUSH HL
    PUSH DE
    CALL SetWindowWidth
    POP HL
    POP DE
    JP SetWindowHeight
.endproc

;; Gets the inks, before the mode changes.
;; Out: H = the paper; L = the pen
;; Keeps: BC, DE, IX, IY
.proc GetInks
    CALL GetPaper
    LD H,A
    CALL GetPen
    LD L,A
    RET
.endproc

.if MODEL = 464

;; Sets the indirections to their start.
;; Keeps: A, IX, IY
;; Also: GRA_RESET (SOFT968)
.proc Reset
    LD HL,GraphicsJumps
    JP Machine::CopyJumps
.endproc

.else

;; Sets the indirections to their start, and the ways to draw.
;; Keeps: IX, IY
;; Also: GRA_RESET (SOFT968)
.proc Reset
    CALL SetLineDefaults
    LD HL,GraphicsJumps
    JP Machine::CopyJumps
.endproc

.endif

;; The graphics pack's indirections, for <Machine::CopyJumps>.
GraphicsJumps:
    .byte 9
    .word PlotJump
    JP Plot
    JP Test
    JP Line

.if MODEL != 464

;; Sets the ways to draw to their start: the ink replaces what is there, the paper is drawn, lines have no gaps and
;; their first points are drawn.
;; Keeps: BC, DE, IX, IY
;; Also: GRA_DEFAULT (SOFT968)
.proc SetDefaults
    XOR A
    CALL Screen::SetAccess
    ; Falls into SetLineDefaults.
.endproc

;; Does the part of <SetDefaults> that isn't the write mode.
;; Keeps: BC, DE, HL, IX, IY
.proc SetLineDefaults
    XOR A
    CALL SetBackground
    CPL                                 ; A = $FF
    CALL SetFirstPoint
    JP SetLineMask
.endproc

.endif

;; Moves the graphics position by a distance.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: A, BC, IX, IY
;; Also: GRA_MOVE_RELATIVE (SOFT968)
.proc MoveRelative
    CALL AddPosition
    ; Falls into MoveAbsolute.
.endproc

;; Moves the graphics position.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_MOVE_ABSOLUTE (SOFT968)
.proc MoveAbsolute
    LD [PositionX],DE
    LD [PositionY],HL
    RET
.endproc

;; Gets the graphics position.
;; Out: DE = the x; HL = the y, both as the program counts
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_ASK_CURSOR (SOFT968)
.proc GetPosition
    LD DE,[PositionX]
    LD HL,[PositionY]
    RET
.endproc

;; Sets the origin, and moves the position there.
;; In: DE = the x; HL = the y, both from the screen's bottom left corner
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_SET_ORIGIN (SOFT968)
.proc SetOrigin
    LD [OriginX],DE
    LD [OriginY],HL
    ; Falls into MoveToOrigin.
.endproc

;; Moves the graphics position to the origin.
;; Out: DE = 0; HL = 0
;; Keeps: A, F, BC, IX, IY
.proc MoveToOrigin
    LD DE,0
    LD H,D
    LD L,E
    JR MoveAbsolute
.endproc

;; Gets the origin.
;; Out: DE = the x; HL = the y, both from the screen's bottom left corner
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_GET_ORIGIN (SOFT968)
.proc GetOrigin
    LD DE,[OriginX]
    LD HL,[OriginY]
    RET
.endproc

;; Gets the graphics position in pixels.
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
.proc GetPixelPosition
    CALL GetPosition
    ; Falls into MoveToPixels.
.endproc

;; Moves the graphics position, and turns it into pixels.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
.proc MoveToPixels
    CALL MoveAbsolute
    ; Falls into FromUser.
.endproc

.if MODEL = 464

;; Turns a point as the program counts into pixels.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
.proc FromUser
    PUSH HL
    CALL Screen::GetMode
    CPL
    ADD A,1
    ADC A,2
    LD H,0
    LD L,A

    ; To the left of the origin x is rounded up to a whole pixel, so that it is rounded towards the origin on both
    ; sides.
    BIT 7,D
    JR Z,RoundX
    EX DE,HL
    ADD HL,DE
    EX DE,HL
    RoundX:
    CPL
    AND E
    LD E,A
    LD A,L
    LD HL,[OriginX]
    ADD HL,DE
    RRCA
    CALL C,HalveHl                      ; half of it in modes 0 and 1
    RRCA
    CALL C,HalveHl                      ; a quarter of it in mode 0
    POP DE
    PUSH HL
    LD A,D
    RLCA
    JR NC,RoundY
    INC DE
    RoundY:
    LD A,E
    AND $FE
    LD E,A
    LD HL,[OriginY]
    ADD HL,DE
    CALL HalveHl
    POP DE
    RET
.endproc

.else

;; Turns a point as the program counts into pixels.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
;; Also: GRA_FROM_USER (SOFT968)
.proc FromUser
    PUSH HL
    CALL Screen::GetMode

    ; A is 3, 1 or 0 in modes 0, 1 and 2: the points in a pixel, less 1.
    NEG
    SBC A,$FD
    LD H,0
    LD L,A

    ; To the left of the origin x is rounded up to a whole pixel, so that it is rounded towards the origin on both
    ; sides.
    BIT 7,D
    JR Z,RoundX
    EX DE,HL
    ADD HL,DE
    EX DE,HL
    RoundX:
    CPL
    AND E
    LD E,A
    LD A,L
    LD HL,[OriginX]
    ADD HL,DE
    RRCA
    CALL C,HalveHl                      ; half of it in modes 0 and 1
    RRCA
    CALL C,HalveHl                      ; a quarter of it in mode 0
    POP DE
    PUSH HL
    LD A,D
    RLCA
    JR NC,RoundY
    INC DE
    RoundY:
    RES 0,E
    LD HL,[OriginY]
    ADD HL,DE
    POP DE
    JP HalveHl                          ; two points up are a line
.endproc

.endif

;; Adds the graphics position to a distance.
;; In: DE = how far to the right; HL = how far up
;; Out: DE = the x; HL = the y
;; Keeps: A, BC, IX, IY
.proc AddPosition
    PUSH HL
    LD HL,[PositionX]
    ADD HL,DE
    POP DE
    PUSH HL
    LD HL,[PositionY]
    ADD HL,DE
    POP DE
    RET
.endproc

.if MODEL = 464

;; Cuts a vertical line to the window.
;; In: DE = the x; HL = the y of the lower end; BC = the y of the upper end
;; Out: carry = set if a part of it is in the window, and HL, BC = that part's ends
;; Keeps: DE, IX, IY
.proc ClipVertical
    PUSH DE
    PUSH HL
    LD HL,[WindowLeft]                  ; the line is to the left of the window
    DEC HL
    OR A
    SBC HL,DE
    JP P,OutsideWithY
    LD HL,[WindowRight]
    OR A
    SBC HL,DE
    JP M,OutsideWithY                   ; to the right of it
    POP DE
    LD HL,[WindowTop]
    OR A
    SBC HL,DE
    JP M,Outside                        ; above it
    LD HL,[WindowBottom]
    DEC HL
    OR A
    SBC HL,DE
    JP M,TestEnd
    LD DE,[WindowBottom]
    TestEnd:
    LD HL,[WindowBottom]
    DEC HL
    OR A
    SBC HL,BC
    JP P,Outside                        ; below it
    LD HL,[WindowTop]
    OR A
    SBC HL,BC
    JP P,Inside
    LD BC,[WindowTop]
    Inside:
    EX DE,HL
    POP DE
    SCF
    RET
    OutsideWithY:
    POP HL
    Outside:
    POP DE
    OR A
    RET
.endproc

;; Cuts a horizontal line to the window.
;; In: DE = the x of the left end; BC = the x of the right end; HL = the y
;; Out: carry = set if a part of it is in the window, and DE, BC = that part's ends
;; Keeps: HL, IX, IY
.proc ClipHorizontal
    PUSH HL
    PUSH DE
    EX DE,HL
    LD HL,[WindowBottom]
    DEC HL
    OR A
    SBC HL,DE
    JP P,OutsideWithX                   ; the line is below the window
    LD HL,[WindowTop]
    OR A
    SBC HL,DE
    JP M,OutsideWithX                   ; above it
    POP DE
    LD HL,[WindowRight]
    OR A
    SBC HL,DE
    JP M,Outside                        ; to the right of it
    LD HL,[WindowLeft]
    DEC HL
    OR A
    SBC HL,DE
    JP M,TestEnd
    LD DE,[WindowLeft]
    TestEnd:
    LD HL,[WindowLeft]
    DEC HL
    OR A
    SBC HL,BC
    JP P,Outside                        ; to the left of it
    LD HL,[WindowRight]
    OR A
    SBC HL,BC
    JP P,Inside
    LD BC,[WindowRight]
    Inside:
    POP HL
    SCF
    RET
    OutsideWithX:
    POP DE
    Outside:
    POP HL
    OR A
    RET
.endproc

.endif

.if MODEL != 464

;; Tells if an x is in the window.
;; In: DE = the x, in pixels
;; Out: carry = set if it is; otherwise A = 0 to the left of it and $FF to the right, with zero = set for 0
;; Keeps: BC, DE, IX, IY
.proc TestColumn
    LD HL,[WindowLeft]
    SCF
    SBC HL,DE
    JP P,BelowWindow
    LD HL,[WindowRight]
    OR A
    SBC HL,DE
    SCF
    RET P
    ; Falls into AboveWindow.
.endproc

;; Ends <TestColumn> and <TestRow> for a place past the window's right or top.
;; Out: A = $FF; carry = clear; zero = clear
;; Keeps: BC, DE, HL, IX, IY
.proc AboveWindow
    OR $FF
    RET
.endproc

;; Ends <TestColumn> and <TestRow> for a place before the window's left or bottom.
;; Out: A = 0; carry = clear; zero = set
;; Keeps: BC, DE, HL, IX, IY
.proc BelowWindow
    XOR A
    RET
.endproc

;; Tells if a y is in the window.
;; In: DE = the y, in pixels
;; Out: carry = set if it is; otherwise A = 0 below it and $FF above, with zero = set for 0
;; Keeps: BC, DE, IX, IY
.proc TestRow
    LD HL,[WindowTop]
    OR A
    SBC HL,DE
    JP M,AboveWindow
    LD HL,[WindowBottom]
    SCF
    SBC HL,DE
    JP P,BelowWindow
    SCF
    RET
.endproc

.endif

;; Moves the graphics position, turns it into pixels and tells if it is in the window.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels; carry = set if the point is in the window
;; Keeps: BC, IX, IY
.proc MoveAndTest
    CALL MoveToPixels
    ; Falls into IsInWindow.
.endproc

.if MODEL = 464

;; Tells if a point is in the window.
;; In: DE = the x; HL = the y, in pixels
;; Out: carry = set if it is
;; Keeps: BC, DE, HL, IX, IY
.proc IsInWindow
    PUSH HL
    LD HL,[WindowLeft]
    DEC HL
    OR A
    SBC HL,DE
    JP P,OutsideX
    LD HL,[WindowRight]
    OR A
    SBC HL,DE
    JP M,OutsideX
    POP HL
    PUSH DE
    EX DE,HL
    LD HL,[WindowBottom]
    DEC HL
    OR A
    SBC HL,DE
    JP P,OutsideY
    LD HL,[WindowTop]
    OR A
    SBC HL,DE
    JP M,OutsideY
    EX DE,HL
    POP DE
    SCF
    RET
    OutsideX:
    POP HL
    OR A
    RET
    OutsideY:
    EX DE,HL
    POP DE
    OR A
    RET
.endproc

.else

;; Tells if a point is in the window.
;; In: DE = the x; HL = the y, in pixels
;; Out: carry = set if it is
;; Keeps: BC, DE, HL, IX, IY
.proc IsInWindow
    PUSH HL
    CALL TestColumn
    POP HL
    RET NC
    PUSH DE
    EX DE,HL
    CALL TestRow
    EX DE,HL
    POP DE
    RET
.endproc

.endif

;; Sets the left and right sides of the window.
;; In: DE, HL = the x of the two sides, in points from the screen's left, in any order
;; Keeps: BC, IX, IY
;; Also: GRA_WIN_WIDTH (SOFT968)
.proc SetWindowWidth
    PUSH HL
    CALL LimitX
    POP DE
    PUSH HL
    CALL LimitX
    POP DE
    LD A,E
    SUB L
    LD A,D
    SBC A,H
    JR C,InOrder
    EX DE,HL

    ; The window has whole bytes, which are 8 points in every mode.
    InOrder:
    LD A,E
    AND $F8
    LD E,A
    LD A,L
    OR $07
    LD L,A
    CALL Screen::GetMode
    DEC A
    CALL M,HalveBoth                    ; half of it in mode 0
    DEC A
    CALL M,HalveBoth                    ; half of it in modes 0 and 1
    LD [WindowLeft],DE
    LD [WindowRight],HL
    RET
.endproc

;; Cuts an x to the screen.
;; In: DE = the x, in points from the screen's left
;; Out: HL = the x, 0 to 639
;; Keeps: BC, IX, IY
.proc LimitX
    LD A,D
    OR A
    LD HL,0
    RET M
    LD HL,SCREEN_WIDTH-1
    LD A,E
    SUB L
    LD A,D
    SBC A,H
    RET NC
    EX DE,HL
    RET
.endproc

;; Halves DE and HL.
;; In: DE, HL = the numbers, with signs
;; Out: DE, HL = the halves
;; Keeps: A, BC, IX, IY
.proc HalveBoth
    SRA D
    RR E
    ; Falls into HalveHl.
.endproc

;; Halves HL.
;; In: HL = the number, with a sign
;; Out: HL = the half
;; Keeps: A, BC, DE, IX, IY
.proc HalveHl
    SRA H
    RR L
    RET
.endproc

;; Sets the top and bottom of the window.
;; In: DE, HL = the y of the two sides, in points from the screen's bottom, in any order
;; Keeps: BC, IX, IY
;; Also: GRA_WIN_HEIGHT (SOFT968)
.proc SetWindowHeight
    PUSH HL
    CALL LimitY
    POP DE
    PUSH HL
    CALL LimitY
    POP DE
    LD A,L
    SUB E
    LD A,H
    SBC A,D
    JR C,InOrder
    EX DE,HL
    InOrder:
    LD [WindowTop],DE
    LD [WindowBottom],HL
    RET
.endproc

;; Cuts a y to the screen, and turns it into lines.
;; In: DE = the y, in points from the screen's bottom
;; Out: HL = the line, 0 to 199
;; Keeps: BC, IX, IY
.proc LimitY
    LD A,D
    OR A
    LD HL,0
    RET M
    SRL D
    RR E
    LD HL,SCREEN_LINES-1
    LD A,E
    SUB L
    LD A,D
    SBC A,H
    RET NC
    EX DE,HL
    RET
.endproc

;; Gets the left and right sides of the window.
;; Out: DE = the left side's x; HL = the right side's x, in points from the screen's left
;; Keeps: BC, IX, IY
;; Also: GRA_GET_W_WIDTH (SOFT968)
.proc GetWindowWidth
    LD DE,[WindowLeft]
    LD HL,[WindowRight]
    CALL Screen::GetMode
    DEC A
    CALL M,DoubleBoth                   ; mode 0
    DEC A
    RET P
    ; Falls into DoubleBoth.
.endproc

;; Turns a window's sides into points.
;; In: DE, HL = the pixels or lines
;; Out: DE = twice the number; HL = twice the number, plus 1
;; Keeps: A, BC, IX, IY
.proc DoubleBoth
    ADD HL,HL
    INC HL
    EX DE,HL
    ADD HL,HL
    EX DE,HL
    RET
.endproc

;; Gets the top and bottom of the window.
;; Out: DE = the top's y; HL = the bottom's y, plus 1, in points from the screen's bottom
;; Keeps: A, BC, IX, IY
;; Also: GRA_GET_W_HEIGHT (SOFT968)
.proc GetWindowHeight
    LD DE,[WindowTop]
    LD HL,[WindowBottom]
    JR DoubleBoth
.endproc

;; Fills the window with the paper, and moves the graphics position to the origin.
;; Keeps: IX, IY
;; Also: GRA_CLEAR_WINDOW (SOFT968)
.proc ClearWindow
    CALL GetWindowWidth
    OR A
    SBC HL,DE
    INC HL
    CALL HalveHl                        ; 8 points are a byte
    CALL HalveHl
    SRL L
    LD B,L
    LD DE,[WindowBottom]
    LD HL,[WindowTop]
    PUSH HL
    OR A
    SBC HL,DE
    INC HL
    LD C,L
    LD DE,[WindowLeft]
    POP HL
    PUSH BC                             ; B = the width in bytes, and C = the height in lines
    CALL Screen::GetDotPosition
    POP DE
    LD A,[Paper]
    LD C,A
    CALL Screen::FloodBox
    JP MoveToOrigin
.endproc

;; Sets the ink to draw with.
;; In: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_SET_PEN (SOFT968)
.proc SetPen
    CALL Screen::EncodeInk
    LD [Pen],A
    RET
.endproc

;; Sets the ink of the background, which a point outside the window has too.
;; In: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_SET_PAPER (SOFT968)
.proc SetPaper
    CALL Screen::EncodeInk
    LD [Paper],A
    RET
.endproc

;; Gets the ink to draw with.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_GET_PEN (SOFT968)
.proc GetPen
    LD A,[Pen]
.if MODEL = 464
    JP Screen::DecodeInk
.else
    JR GetPaper::Decode
.endif
.endproc

;; Gets the ink of the background.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_GET_PAPER (SOFT968)
.proc GetPaper
    LD A,[Paper]
.if MODEL != 464
    Decode:
.endif
    JP Screen::DecodeInk
.endproc

;; Draws a point at a distance from the graphics position, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_PLOT_RELATIVE (SOFT968)
.proc PlotRelative
    CALL AddPosition
    ; Falls into PlotAbsolute.
.endproc

;; Draws a point, and moves the graphics position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_PLOT_ABSOLUTE (SOFT968)
.proc PlotAbsolute
    JP PlotJump
.endproc

;; Draws a point in the write mode, and moves the graphics position there. This is what <PlotJump> has at the start.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
.proc Plot
    CALL MoveAndTest
    RET NC
    CALL Screen::GetDotPosition
    LD A,[Pen]
    LD B,A
    JP Screen::WriteJump
.endproc

;; Gets the ink of a point at a distance from the graphics position, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Out: A = the ink
;; Keeps: IX, IY
;; Also: GRA_TEST_RELATIVE (SOFT968)
.proc TestRelative
    CALL AddPosition
    ; Falls into TestAbsolute.
.endproc

;; Gets a point's ink, and moves the graphics position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: A = the ink
;; Keeps: IX, IY
;; Also: GRA_TEST_ABSOLUTE (SOFT968)
.proc TestAbsolute
    JP TestJump
.endproc

;; Gets a point's ink, and moves the graphics position there. This is what <TestJump> has at the start.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: A = the ink, which is the paper outside the window
;; Keeps: IX, IY
.proc Test
    CALL MoveAndTest
    JP NC,GetPaper
    CALL Screen::GetDotPosition
    JP Screen::ReadJump
.endproc

;; Draws a line from the graphics position to a point at a distance from it, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_LINE_RELATIVE (SOFT968)
.proc LineRelative
    CALL AddPosition
    ; Falls into LineAbsolute.
.endproc

;; Draws a line from the graphics position to a point, and moves the position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_LINE_ABSOLUTE (SOFT968)
.proc LineAbsolute
    JP LineJump
.endproc

.if MODEL != 464

;; Sets which pixels of a line are drawn with the pen.
;; In: A = the mask: a bit for each of eight pixels, the first one in bit 7, that is 1 for the pen and 0 for the paper
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_SET_LINE_MASK (SOFT968)
.proc SetLineMask
    LD [LineMask],A
    RET
.endproc

;; Sets if the first point of a line is drawn.
;; In: A = 0 for no, another number for yes
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_SET_FIRST (SOFT968)
.proc SetFirstPoint
    LD [DrawFirstPoint],A
    RET
.endproc

.endif

.if MODEL = 464

;; Draws a line from the graphics position to a point in the write mode, and moves the position there. This is what
;; <LineJump> has at the start.
;;
;; The line consists of runs, which are all horizontal if it is wider than high, and otherwise all vertical. It is drawn
;; from its left end in the first case, and from its lower end in the second.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
.proc Line
    PUSH HL
    PUSH DE
    CALL GetPixelPosition
    LD [LineX],DE
    LD [LineY],HL
    POP DE
    POP HL
    CALL MoveToPixels
    PUSH HL
    LD HL,[LineX]
    OR A
    SBC HL,DE

    ; BC is the line's width.
    LD B,H
    LD C,L
    JP M,ToRight
    LD HL,[LineX]                       ; the line goes to the left: its ends are swapped
    EX DE,HL
    LD [LineX],HL
    LD HL,[LineY]
    EX [SP],HL
    LD [LineY],HL
    JR GotWidth
    ToRight:
    LD HL,0
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    GotWidth:
    POP DE
    LD HL,[LineY]
    OR A
    SBC HL,DE                           ; the start's y less the end's
    EX DE,HL
    JP P,Down

    ; The line goes up. DE is its height.
    LD HL,0
    OR A                                ; minus the difference
    SBC HL,DE
    LD D,H
    LD E,L
    OR A
    SBC HL,BC
    LD HL,1                             ; the step of y or of x from run to run
    JR NC,Steep
    JR Wide

    ; The line goes down.
    Down:
    LD H,D
    LD L,E
    OR A
    SBC HL,BC
    LD HL,$FFFF
    JR NC,SteepDown
    Wide:
    LD [LineStep],HL
    LD H,B
    LD L,C
    LD A,$FF                            ; the runs are horizontal
    JR GotSides

    ; The runs are vertical, from the lower end, which is the right one here.
    SteepDown:
    PUSH HL
    LD HL,[LineX]
    ADD HL,BC
    LD [LineX],HL
    LD HL,[LineY]
    OR A
    SBC HL,DE
    LD [LineY],HL
    POP HL
    Steep:
    LD [LineStep],HL
    LD H,B
    LD L,C
    EX DE,HL                            ; HL = the height, and DE = the width
    XOR A
    GotSides:
    LD [LineIsWide],A
    INC DE                              ; one run more than the shorter side
    LD [LineRuns],DE
    INC HL                              ; and one point more than the longer one
    CALL Math::DivideUnsigned
    LD [LineRunPoints],HL
    LD [LineRemainder],DE

    ; The points that are left over from the division go to the runs one by one, evenly.
    LD BC,[LineRuns]
    LD D,B
    LD E,C
    SRL D
    RR E
    NextRun:
    PUSH BC
    LD BC,[LineRunPoints]
    LD HL,[LineRemainder]
    ADD HL,DE
    EX DE,HL
    LD HL,[LineRuns]
    OR A
    SBC HL,DE
    JR NC,GotRun
    ADD HL,DE
    EX DE,HL
    OR A
    SBC HL,DE
    EX DE,HL
    INC BC
    GotRun:
    PUSH DE
    LD A,[LineIsWide]
    OR A
    JR Z,Vertical
    LD HL,[LineX]
    LD D,H
    LD E,L
    ADD HL,BC                           ; the next run starts after this one
    LD [LineX],HL
    LD B,H
    LD C,L
    DEC BC                              ; BC = the x of the right end
    LD HL,[LineY]
    PUSH HL
    CALL ClipHorizontal
    LD A,[Pen]
    CALL C,Screen::HorizontalLine
    POP DE
    LD HL,[LineStep]
    ADD HL,DE
    LD [LineY],HL
    JR RunDone
    Vertical:
    LD HL,[LineY]
    LD D,H
    LD E,L
    ADD HL,BC
    LD [LineY],HL
    LD B,H
    LD C,L
    DEC BC                              ; BC = the y of the upper end
    EX DE,HL
    LD DE,[LineX]
    PUSH DE
    CALL ClipVertical
    LD A,[Pen]
    CALL C,Screen::VerticalLine
    POP DE
    LD HL,[LineStep]
    ADD HL,DE
    LD [LineX],HL
    RunDone:
    POP DE
    POP BC
    DEC BC
    LD A,B
    OR C
    JR NZ,NextRun
    RET
.endproc

.else

;; Draws a line from the graphics position to a point in the write mode, and moves the position there. This is what
;; <LineJump> has at the start.
;;
;; The line consists of runs, which are all horizontal if it is wider than high, and otherwise all vertical. It is drawn
;; from its left end in the first case, and from its lower end in the second.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
.proc Line
    PUSH HL
    CALL StoreLineStart
    POP HL
    CALL MoveToPixels
    PUSH HL
    LD HL,[LineX]
    OR A
    SBC HL,DE
    LD A,H                              ; bit 7 = does the line go to the right?
    LD [LineXSign],A
    CALL M,NegateHl
    POP DE
    PUSH HL                             ; the width
    LD HL,[LineY]
    OR A
    SBC HL,DE
    LD A,H                              ; bit 7 = does the line go up?
    LD [LineYSign],A
    CALL M,NegateHl
    POP DE                              ; HL is the height, and DE the width
    OR A
    SBC HL,DE
    ADD HL,DE
    SBC A,A                             ; $FF if it is wider than high, or 0
    LD [LineIsWide],A
    LD A,[LineYSign]
    JR Z,GotSides
    EX DE,HL                            ; HL is the longer side, and DE the shorter one
    LD A,[LineXSign]
    GotSides:
    PUSH AF
    LD [LineShortSide],DE
    LD B,H
    LD C,L
    LD A,[DrawFirstPoint]
    OR A
    JR Z,StorePoints
    INC BC                              ; as many points as the longer side, and the first one
    StorePoints:
    LD [LinePoints],BC
    CALL NegateHl
    PUSH HL

    ; The error decides when the next run starts. Each point adds the shorter side to it, and each run takes the
    ; longer one off.
    ADD HL,DE
    LD [LineErrorStep],HL
    POP HL
    SRA H
    RR L
    POP AF
    RLCA                                ; the sign of the runs' direction
    JR C,FromStart

    ; The line goes to the left or down: it is drawn from the other end.
    PUSH HL
    CALL StoreLineStart
    LD HL,[LineXSign]
    LD A,H
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    LD [LineXSign],HL
    JR GotStart
    FromStart:
    LD A,[DrawFirstPoint]
    OR A
    JR NZ,DrawRuns

    ; The first point is not drawn: a step from it.
    ADD HL,DE
    PUSH HL
    LD A,[LineIsWide]
    RLCA
    CALL C,StepX                        ; along a horizontal run
    CALL NC,StepY                       ; along a vertical run; carry is set after the other
    GotStart:
    POP HL
    DrawRuns:
    LD A,D
    OR E
    JP Z,DrawRun                        ; no runs to change between: it is all one
    PUSH IX

    ; BC is the points of a run, and IX is that many times the shorter side. The first run has about half as many as
    ; the others, which differ by one at most, and the last one gets what is left.
    LD BC,0
    PUSH BC
    POP IX
    NextRun:
    PUSH IX
    POP DE
    OR A
    ADC HL,DE
    LD DE,[LineShortSide]
    JP P,TestLess
    OneMore:
    INC BC
    ADD IX,DE
    ADD HL,DE
    JR NC,OneMore
    TestLess:
    XOR A                               ; DE = minus the shorter side
    SUB E
    LD E,A
    SBC A,A
    SUB D
    LD D,A
    OneLess:
    ADD HL,DE
    JR NC,GotRun
    ADD IX,DE
    DEC BC
    JR OneLess
    GotRun:
    LD DE,[LineErrorStep]
    ADD HL,DE
    PUSH BC
    PUSH HL
    LD HL,[LinePoints]
    OR A
    SBC HL,BC
    JR NC,StoreLeft
    ADD HL,BC                           ; fewer points are left than the run has
    LD B,H
    LD C,L
    LD HL,0
    StoreLeft:
    LD [LinePoints],HL
    CALL DrawRun
    POP HL
    POP BC
    JR NC,Done                          ; the line has left the window for good
    LD DE,[LinePoints]
    LD A,D
    OR E
    JR NZ,NextRun
    Done:
    POP IX
    RET
.endproc

.endif

.if MODEL != 464

;; Sets where the next run of a line starts to the graphics position.
;; Keeps: DE, BC, IX, IY
.proc StoreLineStart
    PUSH DE
    CALL GetPixelPosition
    LD [LineX],DE
    LD [LineY],HL
    POP DE
    RET
.endproc

;; Draws a run of a line, as far as it is in the window, and moves on to the start of the next one.
;; In: BC = the number of points, which can be 0
;; Out: carry = clear if neither the run nor any that follows is in the window
;; Keeps: IX, IY
.proc DrawRun
    LD A,[LineIsWide]
    RLCA
    JR C,DrawHorizontalRun
    LD A,B
    OR C
    JR Z,StepX
    LD HL,[LineY]
    ADD HL,BC                           ; BC = the y of the upper end
    DEC HL
    LD B,H
    LD C,L
    EX DE,HL
    CALL TestRow
    LD HL,[LineY]
    EX DE,HL
    INC HL
    LD [LineY],HL                       ; the next run starts above it
    JR C,TestStart
    JR Z,StepX                          ; the run is below the window
    LD BC,[WindowTop]                   ; it ends above the window: it is cut there
    TestStart:
    CALL TestRow
    JR C,TestX
    RET NZ                              ; all of it and the rest are above the window
    LD DE,[WindowBottom]                ; it starts below the window: it is cut there
    TestX:
    PUSH DE
    LD DE,[LineX]
    CALL TestColumn
    POP HL
    JR C,Draw

    ; The run is to the side of the window. If the line goes further away the rest are too.
    LD HL,LineXSign
    XOR [HL]
    RET P
    Draw:
    CALL C,Screen::DrawVertical
    ; Falls into StepX.
.endproc

;; Moves the start of the next vertical run by a pixel to the side.
;; Out: carry = set
;; Keeps: BC, DE, IX, IY
.proc StepX
    LD HL,[LineX]
    LD A,[LineXSign]
    RLCA
    INC HL
    JR C,Store
    DEC HL
    DEC HL
    Store:
    LD [LineX],HL
    SCF
    RET
.endproc

;; Does <DrawRun> for a horizontal run.
;; In: BC = the number of points, which can be 0
;; Out: carry = clear if neither the run nor any that follows is in the window
;; Keeps: IX, IY
.proc DrawHorizontalRun
    LD A,B
    OR C
    JR Z,StepY
    LD HL,[LineX]
    ADD HL,BC                           ; BC = the x of the right end
    DEC HL
    LD B,H
    LD C,L
    EX DE,HL
    CALL TestColumn
    LD HL,[LineX]
    EX DE,HL
    INC HL
    LD [LineX],HL                       ; the next run starts to the right of it
    JR C,TestStart
    JR Z,StepY                          ; the run is to the left of the window
    LD BC,[WindowRight]                 ; it ends to the right of the window: it is cut there
    TestStart:
    CALL TestColumn
    JR C,TestY
    RET NZ                              ; all of it and the rest are to the right of the window
    LD DE,[WindowLeft]                  ; it starts to the left of the window: it is cut there
    TestY:
    PUSH DE
    LD DE,[LineY]
    CALL TestRow
    POP HL
    JR C,Draw

    ; The run is above or below the window. If the line goes further away the rest are too.
    LD HL,LineYSign
    XOR [HL]
    RET P
    Draw:
    EX DE,HL
    CALL C,Screen::DrawHorizontal
    ; Falls into StepY.
.endproc

;; Moves the start of the next horizontal run by a line up or down.
;; Out: carry = set
;; Keeps: BC, DE, IX, IY
.proc StepY
    LD HL,[LineY]
    LD A,[LineYSign]
    RLCA
    INC HL
    JR C,Store
    DEC HL
    DEC HL
    Store:
    LD [LineY],HL
    SCF
    RET
.endproc

;; Negates HL.
;; In: HL = the number
;; Out: HL = minus the number
;; Keeps: BC, DE, IX, IY
.proc NegateHl
    XOR A
    SUB L
    LD L,A
    SBC A,A
    SUB H
    LD H,A
    RET
.endproc

.endif

;; Draws a character with its top left corner at the graphics position, in the write mode, and moves the position to the
;; right of it.
;; In: A = the character
;; Keeps: IX, IY
;; Also: GRA_WR_CHAR (SOFT968)
.proc WriteCharacter
    PUSH IX
    CALL Text::GetMatrix                ; HL = the matrix
.if MODEL = 464
    ; The matrix goes to the RAM, where its bits are rotated.
    LD DE,CharacterMatrix
    PUSH DE
    POP IX
    LD BC,CHARACTER_LINES
    LDIR
.else
    PUSH HL
    POP IX
.endif
    CALL GetPixelPosition

    ; If the first and the last point are in the window then all are.
    CALL IsInWindow
    JR NC,ByPoints
    PUSH HL
    PUSH DE
    LD BC,CHARACTER_LINES-1
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    OR A
    SBC HL,BC
    CALL IsInWindow
    POP DE
    POP HL
    JR NC,ByPoints
    CALL Screen::GetDotPosition
    LD D,CHARACTER_LINES
    NextRow:
    PUSH HL
.if MODEL = 464
    LD E,8
.else
    LD E,[IX]
    SCF                                 ; a 1 after the last bit tells when all are done
    RL E
.endif
    NextPoint:
    CALL WritePoint
    RRC C
    CALL C,Screen::NextByte
.if MODEL = 464
    RLC [IX]
    DEC E
.else
    SLA E
.endif
    JR NZ,NextPoint
    POP HL
    CALL Screen::NextLine
    INC IX
    DEC D
    JR NZ,NextRow

    ; The position moves by 8 pixels, which are 32, 16 or 8 points in modes 0, 1 and 2.
    Done:
    POP IX
    CALL GetPosition
    EX DE,HL
    CALL Screen::GetMode
    LD BC,8
.if MODEL = 464
    CP 1
.endif
    JR Z,ModeOne
    JR NC,ModeTwo
    ADD HL,BC
    ADD HL,BC
    ModeOne:
    ADD HL,BC
    ModeTwo:
    ADD HL,BC
    EX DE,HL
    JP MoveAbsolute

    ; A part of the character is outside the window, so that each point is tested.
    ByPoints:
.if MODEL = 464
    LD C,CHARACTER_LINES
    NextRowByPoints:
    PUSH DE
    LD B,8
    NextPointByPoints:
    CALL IsInWindow
    JR NC,Skip
    PUSH HL
    PUSH DE
    PUSH BC
    CALL Screen::GetDotPosition
    CALL WritePoint
    POP BC
    POP DE
    POP HL
    Skip:
    RLC [IX]
    INC DE
    DJNZ NextPointByPoints
.else
    LD B,CHARACTER_LINES
    NextRowByPoints:
    PUSH BC
    PUSH DE
    LD A,[IX]
    SCF                                 ; a 1 after the last bit
    ADC A,A
    NextPointByPoints:
    PUSH HL
    PUSH DE
    PUSH AF
    CALL IsInWindow
    JR NC,Skip
    CALL Screen::GetDotPosition
    POP AF
    PUSH AF
    CALL WritePoint
    Skip:
    POP AF
    POP DE
    POP HL
    INC DE
    ADD A,A
    JR NZ,NextPointByPoints
.endif
    POP DE
    DEC HL
    INC IX
.if MODEL = 464
    DEC C
    JR NZ,NextRowByPoints
.else
    POP BC
    DJNZ NextRowByPoints
.endif
    JR Done
.endproc

.if MODEL = 464

;; Draws a point of a character.
;; In: IX = the address of a byte, with bit 7 set for the pen and clear for the paper; HL = the address on the screen; C
;;   = the pixel's mask
;; Keeps: C, DE, HL, IX, IY
.proc WritePoint
    BIT 7,[IX]
    LD A,[Pen]
    JR NZ,Write
    LD A,[Paper]
    Write:
    LD B,A
    JP Screen::WriteJump
.endproc

.else

;; Draws a point of a character.
;; In: carry = set for the pen and clear for the paper; HL = the address on the screen; C = the pixel's mask
;; Keeps: C, DE, HL, IX, IY
.proc WritePoint
    LD A,[Pen]
    JR C,Write
    LD A,[KeepBackground]
    OR A
    RET NZ                              ; the paper isn't drawn
    LD A,[Paper]
    Write:
    LD B,A
    JP Screen::WriteJump
.endproc

.endif

.if MODEL = 464

    .byte $C7                           ; not used

.endif

.if MODEL != 464

;; Sets if the paper is drawn, in lines and behind characters.
;; In: A = 0 for yes, another number for no
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_SET_BACK (SOFT968)
.proc SetBackground
    LD [KeepBackground],A
    RET
.endproc

;; Fills an area, from the graphics position to a border of the pen's or the new ink.
;;
;; It goes from column to column, to the right and then to the left, and fills in each what is connected to the column
;; before. Regions that this passes by go to the program's buffer, 7 bytes each: the lower end's y, the column's x, the
;; y of the upper end that it is connected to, and the direction. They are done when there is no way on.
;; In: A = the ink; HL = the buffer; DE = its size in bytes, at least 1
;; Out: carry = set if the area is full, and clear if the buffer was too small or the position was not in the window or
;;   on the border
;; Keeps: IX, IY
;; Also: GRA_FILL (SOFT968)
.proc Fill
    LD [FillEntry],HL
    LD [HL],FILL_END
    DEC DE
    LD [FillSpace],DE
    CALL Screen::EncodeInk
    LD [FillInk],A
    CALL GetPixelPosition
    CALL IsInWindow
    CALL C,IsFillableAt
    RET NC
    PUSH HL
    CALL FillUp                         ; HL = the upper end of the column
    EX [SP],HL
    CALL FillDown
    POP BC                              ; BC = the upper end, and HL = the lower one
    LD A,$FF
    LD [FillComplete],A
    PUSH HL
    PUSH DE
    PUSH BC
    CALL FillDirection                  ; to the right
    POP BC
    POP DE
    POP HL
    XOR A
    ; Falls into FillDirection.
.endproc

;; Fills the area on one side of a column.
;; In: A = $FF for the right and 0 for the left; DE = the column's x; HL = the y of its lower end; BC = the y of its
;;   upper end
;; Out: carry = set if no region was lost for want of space
;; Keeps: IX, IY
.proc FillDirection
    LD [FillGoesRight],A
    NextColumn:
    CALL StepFill
    TryColumn:
    CALL IsInWindow
    CALL C,FillColumn
    JR C,NextColumn

    ; There is no way on: a region from the buffer.
    LD HL,[FillEntry]
    RST $20
    CP FILL_END
    JR Z,Done
    LD [FillGoesRight],A
    EX DE,HL
    LD HL,[FillSpace]
    LD BC,FILL_ENTRY_SIZE
    ADD HL,BC
    LD [FillSpace],HL
    EX DE,HL
    DEC HL
    RST $20
    LD B,A                              ; BC = the y of the upper end
    DEC HL
    RST $20
    LD C,A
    DEC HL
    RST $20
    LD D,A
    DEC HL
    RST $20
    LD E,A
    PUSH DE                             ; the x
    DEC HL
    RST $20
    LD D,A
    DEC HL
    RST $20
    LD E,A
    DEC HL
    LD [FillEntry],HL
    EX DE,HL                            ; HL = the y of the lower end
    POP DE
    JR TryColumn
    Done:
    LD A,[FillComplete]
    RRCA
    RET
.endproc

;; Fills the part of a column that is connected to the one before.
;; In: DE = the x; HL = the lower end of the column before; BC = its upper end
;; Out: carry = set if something was filled, with HL = its lower end and BC = its upper end
;; Keeps: DE, IX, IY
.proc FillColumn
    LD [FillUpperEnd],BC
    CALL IsFillableAt
    JR C,FillBelow
    CALL FindFillable
    RET NC                              ; nothing to fill next to the column before
    LD [FillRunStart],HL
    JR FillAbove

    ; It goes on below the column before. Below that column's end there may be a way back.
    FillBelow:
    PUSH HL
    CALL FillDown
    LD [FillRunStart],HL
    POP BC
    LD A,L
    SUB C
    LD A,H
    SBC A,B
    CALL C,TestBehindColumn
    LD H,B
    LD L,C
    FillAbove:
    CALL FillUp
    LD [FillRunEnd],HL
    LD BC,[FillUpperEnd]
    OR A
    SBC HL,BC
    ADD HL,BC
    JR Z,Done
    JR NC,TestBehind

    ; It ends below the end of the column before: there can be another region above.
    CALL FindFillable
    CALL C,AddFillRegion
    JR Done

    ; It goes on above the column before: there may be a way back.
    TestBehind:
    PUSH HL
    LD H,B
    LD L,C
    POP BC
    CALL TestBehindColumn
    Done:
    LD HL,[FillRunStart]
    LD BC,[FillRunEnd]
    SCF
    RET
.endproc

;; Puts a region into the buffer, or notes that there was no space for it.
;; In: DE = the column's x; HL = the y of the lower end; BC = the y of the upper end that it is connected to
;; Keeps: BC, DE, IX, IY
.proc AddFillRegion
    PUSH DE
    PUSH HL
    LD HL,[FillSpace]
    LD DE,-FILL_ENTRY_SIZE & $FFFF
    ADD HL,DE
    POP DE
    JR NC,NoSpace
    LD [FillSpace],HL
    LD HL,[FillEntry]
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD A,[FillGoesRight]
    LD [HL],A
    LD [FillEntry],HL
    RET
    NoSpace:
    XOR A
    LD [FillComplete],A
    POP DE
    RET
.endproc

;; Looks for something to fill in the column that the fill came from, and puts it into the buffer, to be done in the
;; other direction.
;; In: DE = the present column's x; HL = the y to look from; BC = the y to look up to
;; Keeps: BC, DE, IX, IY
.proc TestBehindColumn
    CALL TurnFill                       ; to the column before
    CALL IsFillableAt
    CALL NC,FindFillable
    CALL C,AddFillRegion
    ; Falls into TurnFill.
.endproc

;; Turns the direction of the fill, and goes a column that way.
;; In: DE = the x
;; Out: DE = the new x
;; Keeps: BC, HL, IX, IY
.proc TurnFill
    LD A,[FillGoesRight]
    CPL
    LD [FillGoesRight],A
    ; Falls into StepFill.
.endproc

;; Goes to the next column in the direction of the fill.
;; In: DE = the x
;; Out: DE = the new x
;; Keeps: BC, HL, IX, IY
.proc StepFill
    DEC DE
    LD A,[FillGoesRight]
    OR A
    RET Z
    INC DE
    INC DE
    RET
.endproc

;; Fills a column from a point upwards.
;; In: DE = the x; HL = the y, in pixels
;; Out: HL = the y of the last point that was filled, or a line below the first one if there was none
;; Keeps: DE, IX, IY
.proc FillUp
    XOR A
    LD BC,[WindowTop]
    CALL ScanUp
    DEC HL
    RET
.endproc

;; Looks upwards in a column for a point that can be filled.
;; In: DE = the x; HL = the y to look from; BC = the y to look up to, in pixels
;; Out: carry = set if there is one, and HL = its y
;; Keeps: BC, DE, IX, IY
.proc FindFillable
    LD A,$FF
    ; Falls into ScanUp.
.endproc

;; Does <FillUp> or <FindFillable>.
;; In: A = 0 to fill up to the first point that can't be filled, or $FF to look for the first one that can; DE = the x;
;;   HL = the first y; BC = the last y, in pixels
;; Out: HL = the y where it stopped, or a line above the last one; carry = set if it looked for a point
;;   that can be filled and found one
;; Keeps: BC, DE, IX, IY
.proc ScanUp
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH AF
    CALL GetColumn                      ; HL = the address of the point, and DE = that of the last one
    POP AF
    LD B,A
    Next:
    CALL IsFillable
    INC B
    DJNZ Test                           ; only when filling
    JR NC,IsFillableAt::Done
    XOR [HL]                            ; the point gets the new ink
    LD [HL],A
    Test:
    JR C,IsFillableAt::Done
    EX [SP],HL                          ; the y is on the stack
    INC HL
    EX [SP],HL
    SBC HL,DE
    JR Z,IsFillableAt::Done
    ADD HL,DE
    CALL Screen::PreviousLine
    JR Next
.endproc

;; Fills a column downwards from the point below a point.
;; In: DE = the x; HL = the y of the point, in pixels
;; Out: HL = the y of the last point that was filled, or the same y if there was none
;; Keeps: BC, DE, IX, IY
.proc FillDown
    PUSH BC
    PUSH DE
    PUSH HL
    LD BC,[WindowBottom]
    CALL GetColumn
    Next:
    OR A
    SBC HL,DE
    JR Z,IsFillableAt::Done
    ADD HL,DE
    CALL Screen::NextLine
    CALL IsFillable
    JR Z,IsFillableAt::Done
    XOR [HL]                            ; the point gets the new ink
    LD [HL],A
    EX [SP],HL                          ; the y is on the stack
    DEC HL
    EX [SP],HL
    JR Next
.endproc

;; Tells if a point can be filled: if it has neither the pen's nor the new ink.
;; In: HL = its address; C = its mask
;; Out: carry = set if it can be, and clear with zero = set if not; A = the bits in which it differs from the new ink,
;;   if it can be
;; Keeps: BC, DE, HL, IX, IY
.proc IsFillable
    LD A,[Pen]
    XOR [HL]
    AND C
    RET Z
    LD A,[FillInk]
    XOR [HL]
    AND C
    RET Z
    SCF
    RET
.endproc

;; Tells if a point can be filled.
;; In: DE = the x; HL = the y, in pixels
;; Out: carry = set if it can be
;; Keeps: BC, DE, HL, IX, IY
.proc IsFillableAt
    PUSH BC
    PUSH DE
    PUSH HL
    CALL Screen::GetDotPosition
    CALL IsFillable
    Done:
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Gets the addresses of two points in a column.
;; In: DE = the x; HL = the first y; BC = the second y, in pixels
;; Out: HL = the address of the first point; DE = the address of the second; C = the mask
;; Keeps: IX, IY
.proc GetColumn
    PUSH BC
    PUSH DE
    CALL Screen::GetDotPosition
    POP DE
    EX [SP],HL
    CALL Screen::GetDotPosition
    EX DE,HL
    POP HL
    RET
.endproc

.endif

.if MODEL = 664

    .res 4, $C7                         ; not used

.endif

.endscope
