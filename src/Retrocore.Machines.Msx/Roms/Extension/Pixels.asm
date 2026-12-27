; retrocore: style=strict

;; The current pixel, on screen 3 and the bitmap screens: it moves, and is drawn or read.
;;
;; On screen 3 it is a block, whose byte's address and mask are in <PixelAddress> and <PixelMask>, as the BIOS has them.
;; On the bitmap screens the two are the pixel's X and Y.

;; Brings a point onto the screen, to the nearest pixel on its edges, and makes it a block's place on screen 3.
;; In: BC = X, DE = Y, both with a sign
;; Out: BC, DE = the pixel, carry = set if the point was on the screen
;; Keeps: HL
.proc ClipPoint
    CALL CheckBitmapScreen
    JP NC,ClipBitmapPoint

    ; B stays 1 while the point is on the screen.
    PUSH HL
    PUSH BC
    LD B,1
    EX DE,HL
    LD A,H
    ADD A,A
    JR NC,YPositive
    LD HL,0
    JR YClipped
    YPositive:
    LD DE,SCREEN_HEIGHT
    RST $20
    JR C,YDone
    EX DE,HL
    DEC HL
    YClipped:
    LD B,0
    YDone:
    EX [SP],HL
    LD A,H
    ADD A,A
    JR NC,XPositive
    LD HL,0
    JR XClipped
    XPositive:
    LD DE,SCREEN_WIDTH
    RST $20
    JR C,XDone
    EX DE,HL
    DEC HL
    XClipped:
    LD B,0
    XDone:
    POP DE

    ; A block has 4 by 4 pixels.
    SRL L
    SRL L
    SRL E
    SRL E
    LD A,B
    RRCA
    LD C,L
    LD B,H
    POP HL
    RET
.endproc

;; Does <ClipPoint>'s work on a bitmap screen.
;; In: BC = X, DE = Y, both with a sign
;; Out: BC, DE = the pixel, carry = set if the point was on the screen
;; Keeps: HL
.proc ClipBitmapPoint
    PUSH HL
    PUSH BC
    LD B,1
    EX DE,HL
    LD A,H
    ADD A,A
    JR NC,YPositive
    LD HL,0
    JR YClipped
    YPositive:
    .if MODEL < MODEL_FSA1WX
    LD DE,212
    .else
    LD A,[ScreenFlags]
    AND %10000
    LD DE,212
    JR Z,CheckHeight
    LD DE,256
    CheckHeight:
    .endif
    RST $20
    JR C,YDone
    EX DE,HL
    DEC HL
    YClipped:
    LD B,0
    YDone:
    EX [SP],HL
    LD A,H
    ADD A,A
    JR NC,XPositive
    LD HL,0
    JR XClipped

    ; Screens 6 and 7 have 512 pixels to a line.
    XPositive:
    LD A,[ScreenMode]
    AND 2
    LD DE,512
    JR NZ,CheckWidth
    .if MODEL < MODEL_FSA1WX
    LD DE,256
    .else
    DEC D
    .endif
    CheckWidth:
    RST $20
    JR C,XDone
    EX DE,HL
    DEC HL
    XClipped:
    LD B,0
    XDone:
    LD A,B
    RRCA
    LD B,H
    LD C,L
    POP DE
    POP HL
    RET
.endproc

;; Makes a point the current pixel.
;; In: BC = X, DE = Y
;; Keeps: BC
.proc SelectPixel
    CALL CheckBitmapScreen
    JR C,Block
    LD H,B
    LD L,C
    LD A,E
    LD [PixelMask],A
    JR StoreAddress
    Block:
    PUSH BC

    ; The left block of a byte is the high half.
    LD A,C
    RRCA
    LD A,%11110000
    JR NC,StoreMask
    LD A,%00001111
    StoreMask:
    LD [PixelMask],A

    ; The address is Y's row of 8 blocks, X's column of 2, and Y's last three bits.
    LD A,C
    ADD A,A
    ADD A,A
    AND %11111000
    LD C,A
    LD A,E
    AND %111
    OR C
    LD C,A
    LD A,E
    RRCA
    RRCA
    RRCA
    AND %111
    LD B,A
    LD HL,[Screen3Patterns]
    ADD HL,BC
    POP BC
    StoreAddress:
    LD [PixelAddress],HL
    RET
.endproc

;; Gets the current pixel's place.
;; Out: HL = its address, or X, A = its mask, or Y
;; Keeps: BC, DE
.proc GetPixelPlace
    LD A,[PixelMask]
    LD HL,[PixelAddress]
    RET
.endproc

;; Sets the current pixel's place.
;; In: HL = its address, or X, A = its mask, or Y
;; Keeps: AF, BC, DE, HL
.proc SetPixelPlace
    LD [PixelMask],A
    LD [PixelAddress],HL
    RET
.endproc

;; Reads the current pixel.
;; Out: A = its color; on screen 10, $FF for a pixel whose color isn't one of the palette's
;; Keeps: BC, DE, HL
.proc ReadPixel
    CALL CheckBitmapScreen
    JP NC,ReadBitmapPixel
    PUSH BC
    PUSH HL
    CALL GetPixelPlace
    LD B,A
    CALL ReadFirst16K
    INC B
    DEC B
    JP P,Low
    RRCA
    RRCA
    RRCA
    RRCA
    Low:
    AND $0F
    POP HL
    POP BC
    RET
.endproc

;; Reads the current pixel of a bitmap screen, for <ReadPixel>.
;; Out: A = its color; on screen 10, $FF for a pixel whose color isn't one of the palette's
;; Keeps: BC, DE, HL
.proc ReadBitmapPixel
    PUSH HL
    LD HL,[PixelAddress]
    LD A,[PixelMask]
    CALL ReadBitmapPoint
    POP HL
    RET
.endproc

;; Sets the color to draw in.
;; In: A = the color
;; Out: carry = set if the mode doesn't have it, and then not set
;; Keeps: BC, DE, HL
.proc SetDrawColor
    CALL CheckColor
    RET C
    LD [DrawColor],A
    RET
.endproc

;; Draws the current pixel in <DrawColor>.
;; Keeps: BC, DE, HL
.proc SetPixel
    PUSH BC
    PUSH DE
    PUSH HL
    CALL CheckBitmapScreen
    LD A,[PixelMask]
    LD HL,[PixelAddress]
    JR C,Block
    .if MODEL < MODEL_FSA1WX
    CALL DrawPoint
    .else
    CALL ReadBitmapPoint::DrawPointNow
    .endif
    POP HL
    POP DE
    POP BC
    RET
    Block:
    LD B,A
    CALL ReadVram
    LD C,A
    LD A,B
    CPL
    AND C
    LD C,A
    LD A,[DrawColor]
    INC B
    DEC B
    JP P,Store
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    Store:
    OR C
    CALL WriteVram
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Moves the current pixel left unless it is at the edge.
;; Out: carry = set at the edge, where it stays
;; Keeps: BC, DE, HL
.proc MoveLeftInside
    PUSH HL
    CALL CheckBitmapScreen
    CALL GetPixelPlace
    JP C,BlockLeftInside
    DEC HL
    LD A,H
    OR A
    JP M,BlockLeftInside::AtEdge
    LD [PixelAddress],HL
    POP HL
    RET
.endproc

;; Moves the current pixel down unless it is at the bottom.
;; Out: carry = set at the bottom, where it stays
;; Keeps: BC, DE, HL
.proc MoveDownInside
    PUSH HL
    CALL CheckBitmapScreen
    CALL GetPixelPlace
    JP C,BlockDownInside
    .if MODEL < MODEL_FSA1WX
    LD A,[PixelMask]
    CP 212-1
    .else
    LD A,[ScreenFlags]
    AND %10000
    LD A,[PixelMask]
    JR Z,Shorter
    CP 256-1
    JR Compare
    Shorter:
    CP 212-1
    Compare:
    .endif
    JR NC,BlockLeftInside::AtEdge
    INC A
    LD [PixelMask],A
    POP HL
    AND A
    RET
.endproc

;; Moves the current pixel up unless it is at the top.
;; Out: carry = set at the top, where it stays
;; Keeps: BC, DE, HL
.proc MoveUpInside
    CALL CheckBitmapScreen
    JP C,BlockUpInside
    LD A,[PixelMask]
    OR A
    SCF
    RET Z
    DEC A
    LD [PixelMask],A
    OR A
    RET
.endproc

;; Moves the current block of screen 3 right unless it is at the edge.
;; Out: carry = set at the edge, where it stays
;; Keeps: BC, DE, HL
.proc MoveRightInside
    PUSH HL
    CALL GetPixelPlace
    AND A
    LD A,$0F
    JP M,MoveLeft::StoreMask
    LD A,L
    AND %11111000
    CP %11111000
    JR NZ,MoveRight::NextByte
    JR BlockLeftInside::AtEdge
.endproc

;; Moves the current block of screen 3 right.
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc MoveRight
    PUSH HL
    CALL GetPixelPlace
    AND A
    LD A,$0F
    JP M,MoveLeft::StoreMask
    NextByte:
    PUSH DE
    LD DE,8
    LD A,$F0
    JR MoveLeft::Store
.endproc

;; Moves the current block of screen 3 left.
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc MoveLeft
    PUSH HL
    CALL GetPixelPlace
    AND A
    LD A,$F0
    JP P,StoreMask
    PreviousByte:
    PUSH DE
    LD DE,-8 & $FFFF
    LD A,$0F
    Store:
    ADD HL,DE
    LD [PixelAddress],HL
    POP DE
    StoreMask:
    LD [PixelMask],A
    AND A
    POP HL
    RET
.endproc

;; Does <MoveLeftInside>'s work on screen 3, with HL already on the stack.
;; In: A, HL = the block's mask and address
.proc BlockLeftInside
    AND A
    LD A,$F0
    JP P,MoveLeft::StoreMask
    LD A,L
    AND %11111000
    JR NZ,MoveLeft::PreviousByte
    AtEdge:
    SCF
    POP HL
    RET
.endproc

;; Does <MoveDownInside>'s work on screen 3, with HL already on the stack.
;; In: HL = the block's address
.proc BlockDownInside
    ; The last row starts $500 bytes into the patterns.
    PUSH DE
    PUSH HL
    LD HL,[Screen3Patterns]
    LD DE,$0500
    ADD HL,DE
    EX DE,HL
    POP HL
    RST $20
    JR C,MoveDown::Move
    LD A,L
    INC A
    AND %111
    JR NZ,MoveDown::Move
    SCF
    POP DE
    POP HL
    RET
.endproc

;; Moves the current block of screen 3 down.
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc MoveDown
    PUSH HL
    PUSH DE
    Move:
    CALL GetPixelPlace
    INC HL
    LD A,L
    LD DE,$0100-8                       ; from a row's last line to the next row
    JR MoveUp::NextRow
.endproc

;; Moves the current block of screen 3 up.
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc MoveUp
    PUSH HL
    PUSH DE
    Move:
    CALL GetPixelPlace
    LD A,L
    DEC HL
    LD DE,(-$0100+8) & $FFFF
    ;; Adds DE to HL if A's last three bits, those of the line in a row, are 0, and stores the address.
    NextRow:
    AND %111
    JR NZ,Store
    ADD HL,DE
    Store:
    LD [PixelAddress],HL
    AND A
    POP DE
    POP HL
    RET
.endproc

;; Does <MoveUpInside>'s work on screen 3.
.proc BlockUpInside
    PUSH HL
    PUSH DE
    LD HL,[Screen3Patterns]
    LD DE,$0100
    ADD HL,DE
    EX DE,HL
    LD HL,[PixelAddress]
    RST $20
    JR NC,MoveUp::Move
    LD A,L
    AND %111
    JR NZ,MoveUp::Move
    SCF
    POP DE
    POP HL
    RET
.endproc
