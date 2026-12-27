; retrocore: style=strict

;; `PAINT`'s work along a line: on the bitmap screens the video chip looks for the border and draws, but on screen 10
;; the border is looked for in a copy of the line in RAM.

;; Sets the border's color for `PAINT`.
;; In: A = the color
;; Out: carry = set if it is over 15, but never on screen 8
;; Keeps: BC, DE, HL
.proc SetPaintBorder
    AND A
    PUSH AF
    LD A,[ScreenMode]
    CP 8
    JR Z,AnyColor
    POP AF
    CP $10
    CCF
    Store:
    LD [PaintBorder],A
    RET
    AnyColor:
    POP AF
    JR Store
.endproc

;; Paints to the right up to the border's color or the screen's edge, after passing pixels of the border's color.
;; In: DE = one more than the pixels that may be passed
;; Out: HL = the pixels painted, 0 for none, DE = one more than the pixels that may still be passed, or 0 if none are
;;   painted, C = 0 if all of them had <DrawColor> before; <SavedPixelAddress> and SavedPixelMask = the first one
.proc PaintRight
    LD HL,0
    LD C,L
    CALL CheckBitmapScreen
    JP C,PaintRightBlocks
    PUSH HL
    PUSH BC
    PUSH DE
    LD HL,[PixelAddress]
    LD A,[PixelMask]
    LD E,A
    LD D,0

    ; Find the first pixel that isn't the border's color.
    LD A,[PaintBorder]
    CALL FindColorLeft::FindOtherRight
    JR C,Found
    POP DE
    Nothing:
    POP BC
    POP HL
    LD D,H
    LD E,H
    RET

    ; Is it too far? BC was pushed, and becomes the 0 under it.
    Found:
    POP DE
    PUSH HL
    LD HL,[PixelAddress]
    ADD HL,DE
    POP DE
    OR A
    SBC HL,DE
    JR C,Nothing
    JR Z,Nothing
    POP BC
    POP BC
    PUSH HL
    EX DE,HL
    LD [SavedPixelAddress],HL
    LD A,[PixelMask]
    LD [SavedPixelMask],A
    LD E,A
    LD D,0

    ; Then the border, or else the screen's edge.
    LD A,[PaintBorder]
    CALL FindColorLeft::FindColorRight
    PUSH AF
    JR C,StoreEnd
    LD A,[ScreenMode]
    AND %10
    LD HL,511
    JR NZ,StoreEnd
    .if MODEL < MODEL_FSA1WX
    LD HL,255
    .else
    DEC H
    .endif
    StoreEnd:
    LD [PixelAddress],HL
    POP AF
    JR C,HaveEnd
    INC HL
    HaveEnd:
    PUSH HL
    EX DE,HL
    LD HL,[SavedPixelAddress]
    EX DE,HL
    OR A
    SBC HL,DE
    EX [SP],HL
    PUSH HL
    EX DE,HL
    LD A,[SavedPixelMask]
    LD E,A
    LD D,0

    ; Is there a pixel up to the end that doesn't have the color yet?
    LD A,[DrawColor]
    CALL FindColorLeft::FindOtherRight
    POP DE
    JR NC,AllDrawn
    RST $20
    JR NC,AllDrawn
    POP DE
    LD HL,[SavedPixelAddress]
    CALL PaintLeft::DrawRun
    POP DE
    RET
    AllDrawn:
    LD C,0
    POP HL
    POP DE
    RET
.endproc

;; Does <PaintRight>'s work on screen 3.
;; In: DE = one more than the blocks that may be passed, HL = 0, C = 0
;;
;; It gives what <PaintRight> does.
.proc PaintRightBlocks
    CALL PaintBlock
    JR NC,FirstPainted
    DEC DE
    LD A,D
    OR E
    RET Z
    CALL MoveRightInside
    JR NC,PaintRightBlocks
    LD DE,0
    RET
    FirstPainted:
    CALL GetPixelPlace
    LD [SavedPixelAddress],HL
    LD [SavedPixelMask],A
    LD HL,0
    Next:
    INC HL
    CALL MoveRightInside
    RET C
    CALL PaintBlock
    JR NC,Next
    RET
.endproc

;; Paints to the left of the current pixel up to the border's color or the screen's edge.
;; Out: HL = the pixels painted, C = 0 if all of them had <DrawColor> before
.proc PaintLeft
    LD HL,0
    LD C,L
    CALL CheckBitmapScreen
    JP C,PaintLeftBlocks
    CALL MoveLeftInside
    RET C
    LD HL,[PixelAddress]
    PUSH HL
    LD A,[PixelMask]
    LD E,A
    LD D,0

    ; Find the border, or else the screen's edge.
    LD A,[PaintBorder]
    CALL FindColorLeft
    PUSH AF
    JR C,HaveEnd
    LD HL,$FFFF
    HaveEnd:
    INC HL
    LD [PixelAddress],HL
    EX DE,HL
    POP HL
    EX [SP],HL
    PUSH HL
    OR A
    SBC HL,DE
    INC HL
    EX [SP],HL
    PUSH DE
    LD A,[PixelMask]
    LD E,A
    LD D,0

    ; Is there a pixel up to the end that doesn't have the color yet?
    LD A,[DrawColor]
    CALL FindColorLeft::FindOtherLeft
    JR NC,AllDrawn
    POP DE
    POP BC
    POP AF
    PUSH BC
    PUSH DE
    JR NC,PopRun
    RST $20
    JR C,AllDrawnToEnd
    PopRun:
    POP HL
    POP DE

    ;; Draws a line of pixels to the right, for <PaintRight> too.
    ;; In: HL = X, DE = the pixels; Y is in <PixelMask>
    ;; Out: HL = the pixels, C = $FF
    DrawRun:
    .if MODEL >= MODEL_FSA1WX
    CALL CheckScreen10
    JR NZ,OtherScreen

    ; Screen 10 keeps the low 3 bits of a pixel, and gets the color in bits 4 to 7, with bit 3 set.
    LD C,%0111
    LD A,COMMAND_FILL_PIXELS | LOGICAL_AND
    CALL Fill
    CALL WaitCommand
    LD A,[DrawColor]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR %1000
    LD C,A
    LD A,COMMAND_FILL_PIXELS | LOGICAL_OR
    JR FillAndReturn
    OtherScreen:
    LD A,[DrawColor]
    LD C,A
    LD A,[ScreenMode]
    CP 8
    LD A,COMMAND_FILL_PIXELS
    JR NZ,FillAndReturn
    LD A,COMMAND_FILL_BYTES
    FillAndReturn:
    CALL Fill
    EX DE,HL
    LD C,$FF
    RET
    ;; Fills the line.
    ;; In: C = the color, A = the command, HL, DE = as <DrawRun> takes them
    ;; Keeps: BC, DE, HL
    Fill:
    PUSH AF
    .endif

    ; Registers 36 to 46: where, how many by 1 line, the color, and the command.
    LD A,36
    DI
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD A,L
    OUT [VdpIndirect],A
    LD A,H
    OUT [VdpIndirect],A
    LD A,[PixelMask]
    OUT [VdpIndirect],A
    LD A,[ActivePage]
    OUT [VdpIndirect],A
    LD A,E
    OUT [VdpIndirect],A
    LD A,D
    OUT [VdpIndirect],A
    LD A,1
    OUT [VdpIndirect],A
    XOR A
    OUT [VdpIndirect],A
    .if MODEL < MODEL_FSA1WX
    LD A,[DrawColor]
    .else
    LD A,C
    .endif
    OUT [VdpIndirect],A
    XOR A
    OUT [VdpIndirect],A
    .if MODEL < MODEL_FSA1WX
    LD A,[ScreenMode]
    CP 8
    LD A,COMMAND_FILL_PIXELS
    JR NZ,Start
    LD A,COMMAND_FILL_BYTES
    Start:
    OUT [VdpIndirect],A
    EI
    EX DE,HL
    LD C,$FF
    .else
    POP AF
    EI
    OUT [VdpIndirect],A
    .endif
    RET
    AllDrawn:
    POP DE
    POP HL
    POP DE
    LD C,0
    RET
    AllDrawnToEnd:
    POP DE
    POP HL
    LD C,0
    RET
.endproc

;; Does <PaintLeft>'s work on screen 3.
;; In: HL = 0, C = 0
;;
;; It gives what <PaintLeft> does.
.proc PaintLeftBlocks
    CALL MoveLeftInside
    RET C
    CALL PaintBlock
    JP C,MoveRight
    INC HL
    JR PaintLeftBlocks
.endproc

;; Draws the current block of screen 3 unless it has the border's color.
;; Out: carry = set for the border's color, C = 1 if the block was drawn, or as it was
;; Keeps: DE, HL
.proc PaintBlock
    CALL ReadPixel
    LD B,A
    LD A,[PaintBorder]
    SUB B
    SCF
    RET Z
    LD A,[DrawColor]
    CP B
    RET Z
    CALL SetPixel
    LD C,1
    AND A
    RET
.endproc
