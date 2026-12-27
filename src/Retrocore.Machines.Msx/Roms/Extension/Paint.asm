; retrocore: style=strict

;; `PAINT` on the bitmap screens, with the main ROM's method: it paints along lines, and keeps on the stack where to
;; look above and below them.

;; Runs `PAINT`.
;; In: HL = the text at the point
;; Errors: a point off the screen, or a color that the mode doesn't have: illegal function call; no room on the stack:
;;   out of memory
.proc PaintStatement
    CALL ReadFirstPoint
    PUSH BC
    PUSH DE
    CALL EvaluateDrawColor
    LD A,[DrawColor]                    ; without a border's color, it is the same
    LD E,A
    DEC HL
    RST $10
    JR Z,HaveBorder
    RST $08
    .byte ','
    RST $28
    HaveBorder:
    LD A,E
    AND A
    CALL SetPaintBorder
    JP C,IllegalFunctionCall
    POP DE
    POP BC
    .if MODEL >= MODEL_FSA1ST
    NOP                                 ; five instructions that do nothing, where other versions differ
    NOP
    NOP
    NOP
    NOP
    .endif
    PUSH HL
    CALL RequireOnScreen
    CALL SelectPixel
    LD DE,1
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
    PopTextAndReturn:
    POP HL
    RET
.endproc

;; Looks above or below the next span kept, and paints there.
.proc PaintNextSpan
    LD A,[BreakFlag]
    OR A
    CALL NZ,CheckBreakRunning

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
    CALL SetPixelPlace
    LookAt:
    LD A,B
    LD [PaintDirection],A
    ADD A,A
    JR Z,PaintStatement::PopTextAndReturn
    PUSH DE
    JR NC,Down
    CALL MoveUpInside
    JR Moved
    Down:
    CALL MoveDownInside
    Moved:
    POP DE
    JR C,PopSpan
    CALL PaintSpanRight
    JP Z,PopSpan

    ; And to the left of it.
    XOR A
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
    CALL GetPixelPlace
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
    CALL SetPixelPlace

    ; Look for more parts to paint, over the rest of the span it came from.
    NextPart:
    LD HL,[PaintSkip]
    LD DE,[PaintMoved]
    OR A
    SBC HL,DE
    .if MODEL < MODEL_FSA1WX
    JR Z,Finish
    JR C,PastEnd
    .else
    JP Z,PaintNextSpan
    JP C,KeepOverhang
    .endif
    EX DE,HL
    LD B,1
    CALL PaintSpanRight
    .if MODEL < MODEL_FSA1WX
    JR Z,Finish
    .else
    JP Z,PaintNextSpan
    .endif
    OR A
    JR Z,NextPart
    EX DE,HL
    LD HL,[SavedPixelAddress]
    LD A,[SavedPixelMask]
    LD C,A
    LD A,[PaintDirection]
    LD B,A
    .if MODEL < MODEL_FSA1WX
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
    EX DE,HL
    LD HL,[PixelAddress]
    OR A
    SBC HL,DE
    LD [PixelAddress],HL
    POP DE
    LD A,[PaintDirection]
    CPL
    CALL PushSpanIfPainted::WithDirection
    Finish:
    JP PaintNextSpan
    .else
    CALL PushSpanIfPainted::WithPlace
    JR NextPart
    .endif
.endproc

.if MODEL < MODEL_FSA1WX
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
    CALL GetPixelPlace
    LD C,A
    ;; Keeps a span whose place is in HL and C, and its direction in B. HL goes under the return address.
    HavePlace:
    EX [SP],HL
    PUSH BC
    PUSH DE
    PUSH HL

    ; Is there room, with 120 bytes to spare?
    LD C,2
    PUSH HL
    LD HL,[ArraysEnd]
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD A,<($FF88)
    SUB L
    LD L,A
    LD A,>($FF88)
    SBC A,H
    LD H,A
    JR C,NoRoom
    ADD HL,SP
    POP HL
    RET C
    NoRoom:
    JP OutOfMemoryError
.endproc

;; Paints to the right from the current pixel: <PaintRight>.
;; In: DE = as its
;; Out: HL = the pixels painted, zero = set if none
.proc PaintSpanRight
    CALL PaintRight
    LD [PaintSkip],DE
    LD [PaintMoved],HL
    LD A,H
    OR L
    LD A,C
    LD [PaintedRight],A
    RET
.endproc

;; Paints to the left of the pixel in <SavedPixelAddress>, and saves the current pixel in its place.
;; Out: HL = the pixels painted, A = 0 if all of them had <DrawColor> before
.proc PaintSpanLeft
    CALL GetPixelPlace
    PUSH HL
    PUSH AF
    LD HL,[SavedPixelAddress]
    LD A,[SavedPixelMask]
    CALL SetPixelPlace
    POP AF
    POP HL
    LD [SavedPixelAddress],HL
    LD [SavedPixelMask],A
    CALL PaintLeft
    LD A,C
    LD [PaintedLeft],A
    RET
.endproc

;; Brings a point onto the screen with <ClipPoint>.
;; In: BC, DE = the point
;; Out: BC, DE = the pixel
;; Keeps: HL
;; Errors: the point is off the screen: illegal function call
.proc RequireOnScreen
    PUSH HL
    CALL ClipPoint
    JP NC,IllegalFunctionCall
    POP HL
    RET
.endproc
.endif
