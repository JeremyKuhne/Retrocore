; retrocore: style=strict

;; Lines, boxes and pixels on the bitmap screens, by the video chip's commands.
;;
;; Registers 32 to 46 have a command's parameters. Register 17 tells which one goes first through <VdpIndirect>, and
;; then counts up.

;; Sets the logical operation for the commands, by its token.
;; In: A = the token, 0 for none, D = <LOGICAL_TRANSPARENT>, or 0
;; Out: carry = set if there is no such operation, or for any but 0 on a screen that isn't a bitmap, A = the operation
;; Keeps: BC, DE, HL
.proc SetLogicalOperation
    AND A
    JR Z,Store
    PUSH BC
    LD B,A
    CALL CheckBitmapScreen
    LD A,B
    POP BC
    RET C
    CP TOKEN_XOR
    JR Z,Xor
    CP TOKEN_OR
    JR Z,Or
    CP TOKEN_AND
    JR Z,And
    CP TOKEN_PRESET
    JR Z,Preset
    CP TOKEN_PSET
    SCF
    RET NZ

    ; Each byte that isn't an instruction here makes a jump that is never taken out of the next one.
    XOR A
    .byte $C2                           ; JP NZ,nn, never taken: skips the next two bytes
    Preset:
    LD A,LOGICAL_NOT
    .byte $C2                           ; JP NZ,nn
    And:
    LD A,LOGICAL_AND
    .byte $C2                           ; JP NZ,nn
    Or:
    LD A,LOGICAL_OR
    .byte $C2                           ; JP NZ,nn
    Xor:
    LD A,LOGICAL_XOR
    Store:
    OR D
    LD [LogicalOperation],A
    RET
.endproc

;; Draws a box in <DrawColor>.
;; In: BC, DE = a corner, GraphicX/GraphicY = the other one
.proc DrawBox
    ; Both corners come onto the screen, and the first is up and left of the second. A box without a width or height is
    ; a line.
    CALL ClipAndExchange
    CALL ClipAndExchange
    CALL GetXDistance
    JR Z,DrawLine
    CALL C,ClipAndExchange::ExchangeX
    CALL GetYDistance
    JR Z,DrawLine
    CALL C,ExchangeY

    ; The top and the bottom.
    LD HL,[GraphicY]
    PUSH HL
    PUSH DE
    EX DE,HL
    CALL DrawLine
    POP HL
    LD [GraphicY],HL
    EX DE,HL
    CALL DrawLine

    ; The sides, between them; but a box of two lines has its corners drawn again.
    POP HL
    DEC HL
    INC DE
    LD [GraphicY],HL
    LD HL,[GraphicX]
    PUSH BC
    LD C,L
    LD B,H
    CALL DrawLine
    POP HL
    LD [GraphicX],HL
    LD C,L
    LD B,H
    ;; Draws a line in <DrawColor>.
    ;; In: BC, DE = an end, GraphicX/GraphicY = the other one
    ;; Keeps: BC, DE, HL
    DrawLine:
    .if MODEL >= MODEL_FSA1WX
    CALL DrawOnScreen10
    .endif
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,[GraphicY]
    PUSH HL
    LD HL,[GraphicX]
    PUSH HL

    ; Start from the upper end.
    CALL ClipAndExchange
    CALL ClipPoint
    CALL GetYDistance
    CALL C,ClipAndExchange::ExchangePoints
    PUSH DE
    PUSH HL

    ; A' = the direction, right or left, and which distance is the longer.
    EX AF,AF'
    XOR A
    EX AF,AF'
    CALL GetXDistance
    EX DE,HL
    JR NC,HaveDirection
    EX AF,AF'
    OR %0100
    EX AF,AF'
    HaveDirection:
    POP HL
    RST $20
    JR C,HaveLonger
    EX DE,HL
    EX AF,AF'
    OR %0001
    EX AF,AF'

    ; Registers 36 to 46: the start, the longer distance, the shorter one, the color, the direction, and the command.
    HaveLonger:
    EX [SP],HL
    CALL WaitCommand
    LD A,36
    DI
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD A,C
    OUT [VdpIndirect],A
    .if MODEL < MODEL_FSA1WX
    LD A,B
    OUT [VdpIndirect],A
    LD A,L
    OUT [VdpIndirect],A
    .else
    LD C,VdpIndirect
    OUT [C],B
    OUT [C],L
    .endif
    LD A,[ActivePage]
    OUT [VdpIndirect],A
    .if MODEL < MODEL_FSA1WX
    LD A,E
    OUT [VdpIndirect],A
    LD A,D
    OUT [VdpIndirect],A
    POP HL
    LD A,L
    OUT [VdpIndirect],A
    LD A,H
    OUT [VdpIndirect],A
    .else
    OUT [C],E
    OUT [C],D
    POP HL
    OUT [C],L
    OUT [C],H
    .endif
    LD A,[DrawColor]
    OUT [VdpIndirect],A
    EX AF,AF'
    OUT [VdpIndirect],A
    LD A,[LogicalOperation]
    AND $0F
    OR COMMAND_LINE
    OUT [VdpIndirect],A
    EI
    POP HL
    LD [GraphicX],HL
    POP HL
    LD [GraphicY],HL
    POP HL
    POP DE
    POP BC
    RET
.endproc

.if MODEL >= MODEL_FSA1WX
;; Asks whether the screen is screen 10, whose bytes may have a color of the palette in their high half, with bit 3 set.
;; Out: zero = set if it is; A is changed
;; Keeps: BC, DE, HL
.proc CheckScreen10
    LD A,[VdpRegister25]
    AND %11000
    CP %11000
    RET NZ
    LD A,[ScreenFlags]
    AND %100000
    RET
.endproc

;; Lets the routine that called it draw on screen 10, and returns to it on the others.
;;
;; The rest of the caller runs from here, with <DrawColor> and <BackgroundColor> as a byte has them. Without a logical
;; operation it runs twice: the first clears the bytes' high halves, and the second sets them, and bit 3.
;;
;; On screen 10 it returns to the caller's caller, with what the rest of the caller has given, but for A. That gets BC,
;; DE and HL as they were.
.proc DrawOnScreen10
    CALL CheckScreen10
    RET NZ

    ; The colors and the operation are kept, with flags: carry is clear, and zero, but for the background's, is clear
    ; for an operation.
    POP IX
    LD A,[LogicalOperation]
    AND A
    PUSH AF
    EX AF,AF'
    LD A,[BackgroundColor]
    AND A
    PUSH AF
    EX AF,AF'
    LD A,[DrawColor]
    PUSH AF
    JR NZ,DrawAndRestore
    LD A,%1111
    LD [DrawColor],A
    LD [BackgroundColor],A
    LD A,LOGICAL_AND
    LD [LogicalOperation],A
    PUSH IX
    CALL JumpToIx
    POP IX

    ; The stack's values stay for the second time; carry goes to bit 3 of each color.
    LD A,LOGICAL_OR
    LD [LogicalOperation],A
    POP AF
    EX AF,AF'
    POP AF
    PUSH AF
    SCF
    EX AF,AF'
    PUSH AF
    SCF
    DrawAndRestore:
    RLA
    RLA
    RLA
    RLA
    LD [DrawColor],A
    EX AF,AF'
    RLA
    RLA
    RLA
    RLA
    LD [BackgroundColor],A
    CALL JumpToIx
    POP AF
    LD [DrawColor],A
    POP AF
    LD [BackgroundColor],A
    POP AF
    LD [LogicalOperation],A
    RET
.endproc
.endif

;; Draws a filled box in <DrawColor>.
;;
;; An MSX2's has no return, and goes on with <FindColorLeft>: a search that nothing asked for runs after it.
;; In: BC, DE = a corner, GraphicX/GraphicY = the other one
.proc FillBox
    .if MODEL >= MODEL_FSA1WX
    CALL DrawOnScreen10
    Fill:
    PUSH BC
    PUSH DE
    .endif
    CALL ClipPoint
    LD L,C
    LD H,B
    LD A,E
    CALL SetDestination
    CALL ClipAndExchange::ExchangePoints
    CALL ClipAndExchange
    EX AF,AF'
    XOR A
    EX AF,AF'
    CALL GetXDistance
    JR NC,HaveWidth
    EX AF,AF'
    OR %0100
    EX AF,AF'
    HaveWidth:
    INC HL
    PUSH HL
    CALL GetYDistance
    JR NC,HaveHeight
    EX AF,AF'
    OR %1000
    EX AF,AF'
    HaveHeight:
    INC HL
    POP DE
    CALL SetCommandSize
    EX AF,AF'
    CALL SetCommandArgument
    EX AF,AF'
    LD A,[DrawColor]
    CALL SetCommandColor
    LD A,[LogicalOperation]
    AND $0F
    ADD A,COMMAND_FILL_PIXELS
    CALL StartCommand
    .if MODEL >= MODEL_FSA1WX
    CALL WaitCommand
    POP DE
    POP BC
    RET
    .endif
.endproc

;; Finds a color on the current page, at a pixel or to the left of it.
;; In: A = the color, HL = X, E = Y
;; Out: carry = set if it was found, with HL = its X; on screen 10 DE is changed
.proc FindColorLeft
    LD B,%0100
    JR Find
    ;; Finds a pixel that doesn't have a color, as <FindColorLeft>.
    FindOtherLeft:
    LD B,%0110
    JR Find
    ;; Finds a pixel that doesn't have a color, at a pixel or to the right of it.
    ;; In: A = the color, HL = X, E = Y
    ;; Out: carry = set if it was found, with HL = its X; on screen 10 DE is changed
    FindOtherRight:
    LD B,%0010
    JR Find
    ;; Finds a color, as <FindOtherRight>.
    FindColorRight:
    LD B,%0000
    Find:
    .if MODEL >= MODEL_FSA1WX
    LD C,A
    CALL CheckScreen10
    LD A,C
    JR Z,SetSearchStart::FindInLine
    .endif
    PUSH BC
    CALL SetSearchStart
    POP AF
    DI
    OUT [VdpControl],A
    LD A,$80 | 45
    OUT [VdpControl],A
    LD A,COMMAND_SEARCH
    OUT [VdpControl],A
    LD A,$80 | 46
    OUT [VdpControl],A
    CALL WaitCommand
    AND $10                             ; the color was found
    RET Z

    ; Status registers 8 and 9 have the place. Register 15 goes back to 0, for the interrupts.
    LD A,8
    DI
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    IN A,[VdpControl]
    LD L,A
    LD A,9
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    IN A,[VdpControl]
    PUSH AF
    XOR A
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    EI
    POP AF
    AND 1
    LD H,A
    SCF
    RET
.endproc

;; Sets where a search starts, and its color.
;; In: A = the color, HL = X, E = Y
;; Keeps: BC, DE, HL
.proc SetSearchStart
    PUSH AF
    CALL WaitCommand
    LD A,32
    DI
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD A,L
    OUT [VdpIndirect],A
    LD A,H
    OUT [VdpIndirect],A
    LD A,E
    OUT [VdpIndirect],A
    LD A,[ActivePage]
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpControl],A
    LD A,$80 | 44
    OUT [VdpControl],A
    EI
    RET

    .if MODEL >= MODEL_FSA1WX
    ; The chip can't look for a color's high half, so screen 10's line goes to the RAM.
    FindInLine:
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR %1000
    LD C,A
    PUSH BC
    PUSH HL
    LD H,E
    LD L,0
    LD DE,LineBuffer
    LD BC,256
    CALL CopyFromVram
    POP DE
    LD HL,LineBuffer
    ADD HL,DE
    POP BC
    LD A,E
    INC E

    ; Bit 2 looks to the left, and bit 1 for another color.
    BIT 2,B
    JR NZ,ToLeft
    NEG
    BIT 1,B
    LD B,A
    JR NZ,OtherRight
    ColorRight:
    LD A,[HL]
    AND %11111000
    CP C
    JR Z,FoundInLine
    INC HL
    DJNZ ColorRight
    AND A
    RET
    OtherRight:
    LD A,[HL]
    AND %11111000
    CP C
    JR NZ,FoundInLine
    INC HL
    DJNZ OtherRight
    AND A
    RET
    ToLeft:
    BIT 1,B
    LD B,E
    JR NZ,OtherLeft
    ColorLeft:
    LD A,[HL]
    AND %11111000
    CP C
    JR Z,FoundInLine
    DEC HL
    DJNZ ColorLeft
    AND A
    RET
    OtherLeft:
    LD A,[HL]
    AND %11111000
    CP C
    JR NZ,FoundInLine
    DEC HL
    DJNZ OtherLeft
    AND A
    RET
    FoundInLine:
    LD DE,LineBuffer
    AND A
    SBC HL,DE
    SCF
    RET
    .endif
.endproc

;; Reads a pixel of a bitmap screen, on the current page.
;; In: HL = X, A = Y
;; Out: A = its color; on screen 10, $FF for a pixel whose color isn't one of the palette's
;; Keeps: BC, DE, HL
.proc ReadBitmapPoint
    PUSH DE
    CALL SetSource
    XOR A
    CALL SetCommandArgument
    LD A,COMMAND_POINT
    CALL StartCommand
    CALL WaitCommand
    LD A,7
    CALL ReadVdpStatus
    EI
    .if MODEL < MODEL_FSA1WX
    POP DE
    RET
    .else
    LD E,A

    ; On screen 10, a pixel of the palette has its color in the high half, and others give $FF.
    CALL CheckScreen10
    LD A,E
    POP DE
    RET NZ
    AND %11111000
    RRA
    RRA
    RRA
    RRA
    RET C
    LD A,$FF
    RET
    DrawPointNow:
    LD B,A
    CALL DrawOnScreen10
    LD A,B
    .endif
.endproc

;; Draws a pixel of a bitmap screen in <DrawColor>, on the current page.
;; In: HL = X, A = Y
;; Keeps: BC, DE, HL
.proc DrawPoint
    CALL SetDestination
    LD A,44
    DI
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD A,[DrawColor]
    OUT [VdpIndirect],A
    XOR A
    OUT [VdpIndirect],A
    LD A,[LogicalOperation]
    AND $0F
    OR COMMAND_PSET
    OUT [VdpIndirect],A
    EI
    RET
.endproc

;; Waits until the video chip's last command is done.
;; Out: A = its status register 2, carry = clear
;; Keeps: BC, DE, HL
.proc WaitCommand
    LD A,2
    CALL ReadVdpStatus
    EI
    RRCA
    JR C,WaitCommand
    RLCA
    RET
.endproc

;; Reads a status register of the video chip. Interrupts are off when it returns.
;; In: A = the register
;; Out: A = its value
;; Keeps: BC, DE, HL
.proc ReadVdpStatus
    DI
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    PUSH HL                             ; a pause for the chip
    POP HL
    IN A,[VdpControl]
    PUSH AF
    XOR A
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    POP AF
    RET
.endproc

;; Sets where a command reads, on the current page, after the last one is done.
;; In: HL = X, A = Y
;; Keeps: BC, DE, HL
.proc SetSource
    PUSH AF
    LD A,32
    JR SetDestination::SetPlace
.endproc

;; Sets where a command draws, on the current page, after the last one is done.
;; In: HL = X, A = Y
;; Keeps: BC, DE, HL
.proc SetDestination
    PUSH AF
    LD A,36
    SetPlace:
    PUSH AF
    CALL WaitCommand
    DI
    POP AF
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD A,L
    OUT [VdpIndirect],A
    LD A,H
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpIndirect],A
    LD A,[ActivePage]
    OUT [VdpIndirect],A
    EI
    RET
.endproc

;; Sets the width and height for a command.
;; In: DE = the width, HL = the height
;; Keeps: BC, DE, HL
.proc SetCommandSize
    LD A,40
    DI
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD A,E
    OUT [VdpIndirect],A
    LD A,D
    OUT [VdpIndirect],A
    LD A,L
    OUT [VdpIndirect],A
    LD A,H
    OUT [VdpIndirect],A
    EI
    RET
.endproc

;; Sets a command's directions, register 45.
;; In: A = the bits
;; Keeps: AF, BC, DE, HL
.proc SetCommandArgument
    PUSH AF
    DI
    OUT [VdpControl],A
    LD A,$80 | 45
    JR SetCommandColor::WriteRegister
.endproc

;; Starts a command, by register 46.
;; In: A = the command
;; Keeps: AF, BC, DE, HL
.proc StartCommand
    PUSH AF
    DI
    OUT [VdpControl],A
    LD A,$80 | 46
    JR SetCommandColor::WriteRegister
.endproc

;; Sets a command's color, register 44.
;; In: A = the color
;; Keeps: AF, BC, DE, HL
.proc SetCommandColor
    PUSH AF
    DI
    OUT [VdpControl],A
    LD A,$80 | 44
    WriteRegister:
    .if MODEL < MODEL_FSA1WX
    OUT [VdpControl],A
    EI
    .else
    EI
    OUT [VdpControl],A
    .endif
    POP AF
    RET
.endproc

;; The registers 0 to 23, and for a V9958 24 to 27.
VdpDefaults:
    .byte $00, $20, $00, $00, $00, $00, $00, $00
    .if MODEL < MODEL_FSA1WX
    .byte $08, $02, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $3B, $05, $00
    .else
    .byte $08, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $3B, $05, $00
    .res 4, $00
    .endif
