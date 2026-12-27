; retrocore: style=strict

;; Drawing on the graphic screens, 2 and 3: a current pixel that moves and is drawn or read.
;;
;; The current pixel is kept as the address of its byte in the pattern table and its mask there. Screen 2 has a bit for
;; each pixel, and its colors in the color table's byte $2000 further on; screen 3 has four bits for each block.
;;
;; An MSX2 and after have most of screen 3's part in the extension ROM. Screen 4 is as screen 2 here, and from screen 5
;; up the current pixel is kept as its X and Y, in the address's place and the mask's. Of that, <SetPixel> draws here,
;; and the extension ROM reads and paints, but <MoveRight>, <MoveRightInside>, <MoveLeft>, <MoveDown>, <MoveUp> and
;; <SetPixels> work only on the screens up to 4: BASIC doesn't use them on the others.

;; Draws a character on a graphic screen at <GraphicCursorX> and <GraphicCursorY>, and moves them. On screen 3 each of
;; its pixels is a block. Only the return key's code does anything of the control codes. The flags stay as they were in
;; the first MSXs alone.
;; In: A = the character
;; Keeps: A, BC, DE, HL
.proc GraphicCharacterOut
    .if MODEL >= MODEL_NMS8250
    CALL CheckBitmapScreen
    JR C,FirstScreens
    PUSH IX
    LD IX,Extension::GraphicCharacterOut
    JP GoToExtension
    FirstScreens:
    .endif
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL ConvertCharacter
    JR NC,Return
    JR NZ,Draw
    CP CHAR_RETURN
    JR Z,NewLine
    CP ' '
    JR C,Return

    ; Get the character's pattern, and its place.
    Draw:
    CALL GetCharacterPattern
    LD A,[ForegroundColor]
    LD [DrawColor],A
    LD HL,[GraphicCursorY]
    EX DE,HL
    LD BC,[GraphicCursorX]
    CALL ClipPoint
    JR NC,Return
    CALL SelectPixel

    ; Draw the pixels that are set, up to the screen's edges.
    LD DE,PatternWork
    LD C,8
    NextRow:
    LD B,8
    CALL GetPixelPlace
    PUSH HL
    PUSH AF
    LD A,[DE]
    NextPixel:
    ADD A,A
    PUSH AF
    CALL C,SetPixel
    CALL MoveRightInside
    POP HL
    JR C,RowDone
    PUSH HL
    POP AF
    DJNZ NextPixel
    RowDone:
    POP AF
    POP HL
    CALL SetPixelPlace
    CALL MoveDownInside
    JR C,Advance
    INC DE
    DEC C
    JR NZ,NextRow

    ; Move right by 8 pixels, or 8 blocks.
    Advance:
    CALL CheckScreen2
    LD A,[GraphicCursorX]
    JR Z,AdvancePixels
    ADD A,8*4
    JR C,NewLine
    JR StoreX
    AdvancePixels:
    ADD A,8
    JR C,NewLine
    StoreX:
    LD [GraphicCursorX],A
    Return:
    JP CharacterOut::RestoreAll

    ; Go to the next line, or to the top after the last.
    NewLine:
    XOR A
    LD [GraphicCursorX],A
    CALL CheckScreen2
    LD A,[GraphicCursorY]
    JR Z,NewLinePixels
    ADD A,8*4
    .byte $01                           ; LD BC takes the next two bytes
    NewLinePixels:
    ADD A,8
    CP SCREEN_HEIGHT
    JR C,StoreY
    XOR A
    StoreY:
    LD [GraphicCursorY],A
    JR Return
.endproc

;; Brings a point onto the screen, to the nearest pixel on its edges, and makes it a block's place on screen 3.
;; In: BC = X; DE = Y, both with a sign
;; Out: BC, DE = the pixel; carry = set if the point was on the screen
;; Keeps: HL
.proc ClipPoint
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
    .if MODEL >= MODEL_NMS8250
    LD A,[ScreenMode]
    CP 5
    .endif
    .if MODEL >= MODEL_FSA1WX
    CALL NC,GetScreenLines
    .byte 0                             ; a NOP
    .elseif MODEL >= MODEL_NMS8250
    JR C,HaveHeight
    LD E,212                            ; screens 5 to 8
    HaveHeight:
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
    XPositive:
    LD DE,SCREEN_WIDTH
    .if MODEL >= MODEL_NMS8250
    LD A,[ScreenMode]
    AND $07
    CP 6
    JR C,HaveWidth
    LD D,>512                           ; screens 6 and 7
    HaveWidth:
    .endif
    RST $20
    JR C,XDone
    EX DE,HL
    DEC HL
    XClipped:
    LD B,0
    XDone:
    POP DE

    ; A block of screen 3 has 4 by 4 pixels.
    .if MODEL < MODEL_NMS8250
    CALL CheckScreen2
    JR Z,Result
    .else
    LD A,[ScreenMode]
    CP 3
    JR NZ,Result
    .endif
    SRL L
    SRL L
    SRL E
    SRL E
    Result:
    LD A,B
    RRCA
    LD B,H
    LD C,L
    POP HL
    RET
.endproc

;; Asks whether screen 2 is shown, or 4, which only an MSX2 and after have.
;; Out: zero = set for them
;; Keeps: BC, DE, HL
.proc CheckScreen2
    LD A,[ScreenMode]
    .if MODEL < MODEL_NMS8250
    SUB 2
    .else
    CP 4
    RET Z
    CP 2
    .endif
    RET
.endproc

;; Makes a point the current pixel.
;; In: BC = X; DE = Y
;; Keeps: BC
.proc SelectPixel
    .if MODEL < MODEL_NMS8250
    PUSH BC
    CALL CheckScreen2
    JR NZ,SelectBlock
    .else
    LD A,[ScreenMode]
    CP 5
    JR NC,SelectBitmapPixel
    CP 3
    JR Z,SelectBlock
    PUSH BC
    .endif

    ; The mask is for X's last three bits.
    LD D,C
    LD A,C
    AND $07
    LD C,A
    LD HL,PixelMasks
    ADD HL,BC
    LD A,[HL]
    LD [PixelMask],A

    ; The address is Y's row of 8 lines, X's column of 8 pixels, and Y's last three bits.
    LD A,E
    RRCA
    RRCA
    RRCA
    AND $1F
    LD B,A
    LD A,D
    AND $F8
    LD C,A
    LD A,E
    AND $07
    OR C
    LD C,A
    LD HL,[Screen2Patterns]
    ADD HL,BC
    LD [PixelAddress],HL
    POP BC
    RET
.endproc

;; The masks of a byte's eight pixels, from the left.
PixelMasks:
    .byte %10000000, %01000000, %00100000, %00010000, %00001000, %00000100, %00000010, %00000001

.if MODEL < MODEL_NMS8250
;; Makes a block of screen 3 the current pixel, for <SelectPixel>.
;; In: BC = X, also on the stack; DE = Y
.proc SelectBlock
    LD A,C
    RRCA
    LD A,$F0
    JR NC,StoreMask
    LD A,$0F
    StoreMask:
    LD [PixelMask],A
    LD A,C
    ADD A,A
    ADD A,A
    AND $F8
    LD C,A
    LD A,E
    AND $07
    OR C
    LD C,A
    LD A,E
    RRCA
    RRCA
    RRCA
    AND $07
    LD B,A
    LD HL,[Screen3Patterns]
    ADD HL,BC
    LD [PixelAddress],HL
    POP BC
    RET
.endproc
.else
;; Makes a point the current pixel on screens 5 to 8, for <SelectPixel>.
;; In: BC = X; DE = Y
;; Keeps: BC, DE
.proc SelectBitmapPixel
    LD H,B
    LD L,C
    LD [PixelAddress],HL
    LD A,E
    LD [PixelMask],A
    RET
.endproc

;; Has the extension ROM make a block of screen 3 the current pixel, for <SelectPixel>.
;; In: BC = X; DE = Y
.proc SelectBlock
    PUSH IX
    LD IX,Extension::SelectPixel
    JP GoToExtension
.endproc
.endif

;; Gets the current pixel's address and mask.
;; Out: HL = the address; A = the mask
;; Keeps: BC, DE
.proc GetPixelPlace
    LD A,[PixelMask]
    LD HL,[PixelAddress]
    RET
.endproc

;; Sets the current pixel's address and mask.
;; In: HL = the address; A = the mask
;; Keeps: AF, BC, DE, HL
.proc SetPixelPlace
    LD [PixelMask],A
    LD [PixelAddress],HL
    RET
.endproc

;; Gets the current pixel's color.
;; Out: A = the color
;; Keeps: BC, DE, HL
.proc ReadPixel
    .if MODEL < MODEL_NMS8250
    PUSH BC
    PUSH HL
    CALL GetPixelPlace
    LD B,A
    CALL CheckScreen2
    JR NZ,Block
    .else
    CALL CheckBitmapScreen
    JR C,FirstScreens
    ToExtension:
    PUSH IX
    LD IX,Extension::ReadPixel
    JP GoToExtension
    FirstScreens:
    CALL CheckScreen2
    JR NZ,ToExtension                   ; screen 3
    PUSH BC
    PUSH HL
    CALL GetPixelPlace
    LD B,A
    .endif

    ; Screen 2: the byte of colors has that of the bits set in its high half.
    CALL ReadVram
    AND B
    PUSH AF
    LD BC,COLOR_TABLE_OFFSET
    ADD HL,BC
    CALL ReadVram
    LD B,A
    POP AF
    LD A,B
    JR Z,LowHalf
    HighHalf:
    RRCA
    RRCA
    RRCA
    RRCA
    LowHalf:
    AND $0F
    POP HL
    POP BC
    RET
    .if MODEL < MODEL_NMS8250

    ; Screen 3: the left block's color is the high half.
    Block:
    CALL ReadVram
    INC B
    DEC B
    JP P,LowHalf
    JR HighHalf
    .endif
.endproc

;; Sets the color to draw in.
;; In: A = the color
;; Out: carry = set if the screen doesn't have it, and then it is not set: over 15, but in an MSX2 and after over 31 on
;;   screen 6, and none on screen 8
;; Keeps: BC, DE, HL
.proc SetDrawColor
    .if MODEL < MODEL_NMS8250
    CP $10
    CCF
    .else
    CALL CheckColor
    .endif
    RET C
    LD [DrawColor],A
    RET
.endproc

.if MODEL >= MODEL_NMS8250
;; Checks a color for the screen, and on screen 6, which has only four, makes it the bits of two pixels.
;; In: A = the color
;; Out: A = the color for <DrawColor>: 0 to 15 on screen 6, as it was on others; carry = set if it is out of the range
;; Keeps: BC, DE, HL
.proc CheckColor
    PUSH AF
    LD A,[ScreenMode]
    CP 6
    JR Z,Screen6
    CP 8
    JR Z,Screen8
    POP AF
    CP 16
    CCF
    RET
    Screen8:
    POP AF
    AND A
    RET

    ; 16 to 31 give each of the two pixels its color, and 0 to 3 are the same for both.
    Screen6:
    POP AF
    CP 32
    CCF
    RET C
    CP 16
    JR C,Double
    AND $0F
    RET
    Double:
    AND $03
    PUSH BC
    LD B,A
    ADD A,A
    ADD A,A
    ADD A,B
    POP BC
    RET
.endproc
.endif

;; Draws the current pixel in <DrawColor>.
;; Keeps: BC, DE
.proc SetPixel
    .if MODEL < MODEL_NMS8250
    PUSH HL
    PUSH BC
    CALL CheckScreen2
    CALL GetPixelPlace
    JR NZ,Block
    PUSH DE
    CALL SetByteBits
    POP DE
    POP BC
    POP HL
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
    POP BC
    POP HL
    RET
    .else
    LD A,[ScreenMode]
    CP 5
    JR NC,Bitmap
    CP 3
    JR Z,InExtension
    PUSH HL
    PUSH BC
    PUSH DE
    LD A,[PixelMask]
    LD HL,[PixelAddress]
    CALL SetByteBits
    POP DE
    POP BC
    POP HL
    RET
    InExtension:
    PUSH IX
    LD IX,Extension::SetPixel
    JP GoToExtension

    ; Screens 5 and up: wait until the video chip has done its command, and give it one for the pixel.
    Bitmap:
    .if MODEL < MODEL_FSA1WX
    LD HL,[PixelAddress]                ; X
    .else
    CALL GetPixelAddress
    .endif
    LD A,[PixelMask]                    ; Y
    PUSH AF
    Wait:
    DI
    LD A,2
    OUT [VdpControl],A
    LD A,$80 | 15                       ; choose status register 2
    OUT [VdpControl],A
    PUSH HL
    POP HL
    IN A,[VdpControl]
    PUSH AF
    XOR A
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    POP AF
    EI
    RRCA                                ; bit 0: a command is running
    JR C,Wait
    DI
    LD A,36
    OUT [VdpControl],A
    LD A,$80 | 17                       ; the registers from 36 on, through the port for them
    OUT [VdpControl],A
    LD A,L
    OUT [VdpIndirect],A                 ; 36, 37: X
    LD A,H
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpIndirect],A                 ; 38, 39: Y and the page
    LD A,[ActivePage]
    OUT [VdpIndirect],A
    LD A,44
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD A,[DrawColor]
    OUT [VdpIndirect],A                 ; 44: the color
    XOR A
    OUT [VdpIndirect],A                 ; 45: in video RAM, as 46 says
    LD A,$50
    OUT [VdpIndirect],A                 ; 46: draw a point
    EI
    RET
    .endif
.endproc

;; Moves the current pixel right unless it is at the screen's edge.
;; Out: carry = set at the edge, where it stays
;; Keeps: BC, DE, HL
.proc MoveRightInside
    .if MODEL < MODEL_NMS8250
    PUSH HL
    CALL CheckScreen2
    JP NZ,BlockRightInside
    .else
    CALL CheckScreen2
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::MoveRightInside
    JP GoToExtension
    Screen2:
    PUSH HL
    .endif
    CALL GetPixelPlace
    RRCA
    JR NC,MoveLeft::StoreMask
    LD A,L                              ; the last column of 8 pixels?
    AND $F8
    CP $F8
    LD A,$80
    JR NZ,MoveRight::NextByte
    JP MoveUpInside::AtSideEdge
.endproc

;; Moves the current pixel right. Past the screen's edge it is in the next row of 8 lines.
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc MoveRight
    .if MODEL < MODEL_NMS8250
    PUSH HL
    CALL CheckScreen2
    JP NZ,BlockRight
    .else
    CALL CheckScreen2
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::MoveRight
    JP GoToExtension
    Screen2:
    PUSH HL
    .endif
    CALL GetPixelPlace
    RRCA
    JR NC,MoveLeft::StoreMask
    NextByte:
    PUSH DE
    LD DE,8
    JR MoveLeft::AddOffset
.endproc

;; Moves the current pixel left unless it is at the screen's edge.
;; Out: carry = set at the edge, where it stays
;; Keeps: BC, DE, HL
.proc MoveLeftInside
    .if MODEL < MODEL_NMS8250
    PUSH HL
    CALL CheckScreen2
    JP NZ,BlockLeftInside
    .else
    CALL CheckScreen2
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::MoveLeftInside
    JP GoToExtension
    Screen2:
    PUSH HL
    .endif
    CALL GetPixelPlace
    RLCA
    JR NC,MoveLeft::StoreMask
    LD A,L
    AND $F8
    LD A,1
    JR NZ,MoveLeft::PreviousByte
    .if MODEL < MODEL_NMS8250
    JR MoveUpInside::AtSideEdge
    .else
    JP MoveUpInside::AtSideEdge
    .endif
.endproc

;; Moves the current pixel left. Past the screen's edge it is in the row of 8 lines before.
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc MoveLeft
    .if MODEL < MODEL_NMS8250
    PUSH HL
    CALL CheckScreen2
    JP NZ,BlockLeft
    .else
    CALL CheckScreen2
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::MoveLeft
    JP GoToExtension
    Screen2:
    PUSH HL
    .endif
    CALL GetPixelPlace
    RLCA
    JR NC,StoreMask
    PreviousByte:
    PUSH DE
    LD DE,$FFF8
    AddOffset:
    ADD HL,DE
    LD [PixelAddress],HL
    POP DE
    StoreMask:
    LD [PixelMask],A
    AND A
    POP HL
    RET
.endproc

;; Moves the current pixel down unless it is at the screen's bottom.
;; Out: carry = set at the bottom, where it stays
;; Keeps: BC, DE, HL
.proc MoveDownInside
    .if MODEL < MODEL_NMS8250
    PUSH HL
    PUSH DE
    LD HL,[PixelAddress]
    CALL CheckScreen2
    JP NZ,BlockDownInside
    .else
    CALL CheckScreen2
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::MoveDownInside
    JP GoToExtension
    Screen2:
    PUSH HL
    PUSH DE
    LD HL,[PixelAddress]
    .endif

    ; The last row of 8 lines is 23 times 256 bytes on.
    PUSH HL
    LD HL,[Screen2Patterns]
    LD DE,23*256
    ADD HL,DE
    EX DE,HL
    POP HL
    RST $20
    JR C,MoveDown::Step
    LD A,L
    INC A
    AND $07
    JR NZ,MoveDown::Step
    JR MoveUpInside::AtEdge
.endproc

;; Moves the current pixel down.
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc MoveDown
    .if MODEL < MODEL_NMS8250
    PUSH HL
    PUSH DE
    LD HL,[PixelAddress]
    CALL CheckScreen2
    JP NZ,BlockDown
    .else
    CALL CheckScreen2
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::MoveDown
    JP GoToExtension
    Screen2:
    PUSH HL
    PUSH DE
    LD HL,[PixelAddress]
    .endif
    Step:
    INC HL
    LD A,L
    LD DE,256-8
    JR MoveUp::CrossRow
.endproc

;; Moves the current pixel up unless it is at the screen's top.
;; Out: carry = set at the top, where it stays
;; Keeps: BC, DE, HL
.proc MoveUpInside
    .if MODEL < MODEL_NMS8250
    PUSH HL
    PUSH DE
    LD HL,[PixelAddress]
    CALL CheckScreen2
    JP NZ,BlockUpInside
    .else
    CALL CheckScreen2
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::MoveUpInside
    JP GoToExtension
    Screen2:
    PUSH HL
    PUSH DE
    LD HL,[PixelAddress]
    .endif
    PUSH HL
    LD HL,[Screen2Patterns]
    LD DE,256
    ADD HL,DE
    EX DE,HL
    POP HL
    RST $20
    JR NC,MoveUp::Step
    LD A,L
    AND $07
    JR NZ,MoveUp::Step
    AtEdge:
    POP DE
    AtSideEdge:
    SCF
    POP HL
    RET
.endproc

;; Moves the current pixel up.
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc MoveUp
    .if MODEL < MODEL_NMS8250
    PUSH HL
    PUSH DE
    LD HL,[PixelAddress]
    CALL CheckScreen2
    JP NZ,BlockUp
    .else
    CALL CheckScreen2
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::MoveUp
    JP GoToExtension
    Screen2:
    PUSH HL
    PUSH DE
    LD HL,[PixelAddress]
    .endif
    Step:
    LD A,L
    DEC HL
    LD DE,(8-256) & $FFFF

    ;; Adds DE to HL if A's last three bits, those of the line in a row, are 0.
    CrossRow:
    AND $07
    JR NZ,Store
    ADD HL,DE
    Store:
    LD [PixelAddress],HL
    AND A
    POP DE
    POP HL
    RET
.endproc

.if MODEL < MODEL_NMS8250
;; Screen 3's part of <MoveRightInside>.
.proc BlockRightInside
    CALL GetPixelPlace
    AND A
    LD A,$0F
    JP M,BlockLeft::StoreMask
    LD A,L
    AND $F8
    CP $F8
    JR NZ,BlockRight::NextByte
    JR MoveUpInside::AtSideEdge
.endproc

;; Screen 3's part of <MoveRight>.
.proc BlockRight
    CALL GetPixelPlace
    AND A
    LD A,$0F
    JP M,BlockLeft::StoreMask
    NextByte:
    PUSH DE
    LD DE,8
    LD A,$F0
    JR BlockLeft::AddOffset
.endproc

;; Screen 3's part of <MoveLeftInside>.
.proc BlockLeftInside
    CALL GetPixelPlace
    AND A
    LD A,$F0
    JP P,BlockLeft::StoreMask
    LD A,L
    AND $F8
    JR NZ,BlockLeft::PreviousByte
    JR MoveUpInside::AtSideEdge
.endproc

;; Screen 3's part of <MoveLeft>.
.proc BlockLeft
    CALL GetPixelPlace
    AND A
    LD A,$F0
    JP P,StoreMask
    PreviousByte:
    PUSH DE
    LD DE,$FFF8
    LD A,$0F
    AddOffset:
    ADD HL,DE
    LD [PixelAddress],HL
    POP DE
    StoreMask:
    LD [PixelMask],A
    AND A
    POP HL
    RET
.endproc

;; Screen 3's part of <MoveDownInside>.
.proc BlockDownInside
    PUSH HL
    LD HL,[Screen3Patterns]
    LD DE,5*256
    ADD HL,DE
    POP HL
    RST $20
    JR C,BlockDown
    LD A,L
    INC A
    AND $07
    JR NZ,BlockDown
    SCF
    POP DE
    POP HL
    RET
.endproc

;; Screen 3's part of <MoveDown>.
.proc BlockDown
    INC HL
    LD A,L
    LD DE,256-8
    JR BlockUp::CrossRow
.endproc

;; Screen 3's part of <MoveUpInside>.
.proc BlockUpInside
    PUSH HL
    LD HL,[Screen3Patterns]
    LD DE,256
    ADD HL,DE
    POP HL
    RST $20
    JR NC,BlockUp
    LD A,L
    AND $07
    JR NZ,BlockUp
    SCF
    POP DE
    POP HL
    RET
.endproc

;; Screen 3's part of <MoveUp>.
.proc BlockUp
    LD A,L
    DEC HL
    LD DE,(8-256) & $FFFF
    CrossRow:
    AND $07
    JR NZ,Store
    ADD HL,DE
    Store:
    LD [PixelAddress],HL
    AND A
    POP DE
    POP HL
    RET
.endproc
.endif

;; Draws a row of pixels from the current one to the right.
;; In: HL = the count, at least 1
.proc SetPixels
    CALL CheckScreen2
    JP NZ,SetBlocks
    PUSH HL
    CALL GetPixelPlace
    EX [SP],HL

    ; Draw up to the next byte's start.
    ADD A,A
    JR C,WholeBytes
    PUSH AF
    LD BC,$FFFF
    RRCA
    NextPixel:
    ADD HL,BC
    JR NC,SetPixelsWithin
    RRCA
    JR NC,NextPixel
    POP AF
    DEC A
    EX [SP],HL
    PUSH HL
    CALL SetByteBits
    POP HL
    LD DE,8
    ADD HL,DE
    EX [SP],HL

    ; Draw whole bytes: all their pixels are the background, in the drawing color.
    WholeBytes:
    LD A,L
    AND $07
    LD C,A
    LD A,H
    RRCA
    LD A,L
    RRA
    RRCA
    RRCA
    AND $3F
    POP HL
    LD B,A
    JR Z,Rest
    NextByte:
    XOR A
    CALL WriteVram
    LD DE,COLOR_TABLE_OFFSET
    ADD HL,DE
    LD A,[DrawColor]
    CALL WriteVram
    LD DE,8+COLOR_TABLE_OFFSET          ; $4000 more is the same address in video RAM
    ADD HL,DE
    DJNZ NextByte

    ; Draw the pixels left of the last byte.
    Rest:
    DEC C
    RET M
    PUSH HL
    LD HL,LeftMasks
    ADD HL,BC
    LD A,[HL]
    JR SetPixelsWithin::WithAddress
.endproc

;; The masks of a byte's first 1 to 7 pixels.
LeftMasks:
    .byte %10000000, %11000000, %11100000, %11110000, %11111000, %11111100, %11111110

;; Draws a row of pixels that ends in its first byte, for <SetPixels>.
;; In: A = the mask of the pixel after the last; the first one's mask times 2, and the address, are on the stack
.proc SetPixelsWithin
    ADD A,A
    DEC A
    CPL
    LD B,A
    POP AF
    DEC A
    AND B
    WithAddress:
    POP HL
.endproc

;; Draws some pixels of a byte on screen 2 in <DrawColor>. A byte has only two colors: if neither is the one drawn in,
;; all the byte's other set bits change color too, or, if every bit is set or drawn, the drawn ones become the
;; background.
;; In: HL = the byte's address in the pattern table; A = the pixels' mask
.proc SetByteBits
    LD B,A
    CALL ReadVram
    LD C,A
    LD DE,COLOR_TABLE_OFFSET
    ADD HL,DE
    CALL ReadVram
    PUSH AF
    AND $0F                             ; E = the background
    LD E,A
    POP AF
    SUB E                               ; D = the foreground, times 16
    LD D,A
    LD A,[DrawColor]

    ; Is it one of the two colors?
    CP E
    JR Z,AsBackground
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    CP D
    JR Z,AsForeground

    ; Neither: the drawn pixels are set, unless that sets all.
    PUSH AF
    LD A,B
    OR C
    CP $FF
    JR Z,DrawnAsBackground
    PUSH HL
    PUSH DE
    CALL AsForeground
    POP DE
    POP HL
    POP AF
    OR E
    JR StoreByte
    AsBackground:
    LD A,B
    CPL
    AND C
    .byte $11                           ; LD DE takes the next two bytes
    AsForeground:
    LD A,B
    OR C

    ; From the color table, another $2000 comes back to the pattern table, as addresses have only 14 bits.
    StorePattern:
    LD DE,COLOR_TABLE_OFFSET
    ADD HL,DE
    JR StoreByte
    DrawnAsBackground:
    POP AF
    LD A,B
    CPL
    PUSH HL
    PUSH DE
    CALL StorePattern
    POP DE
    POP HL
    LD A,[DrawColor]
    OR D
    StoreByte:
    JP WriteVram
.endproc

;; Screen 3's part of <SetPixels>.
.proc SetBlocks
    PUSH HL
    CALL SetPixel
    CALL MoveRight
    POP HL
    DEC L
    JR NZ,SetBlocks
    RET
.endproc

;; Gets the screen's aspect ratio.
;; Out: DE = <AspectWide>; HL = <AspectTall>
;; Keeps: AF, BC
.proc GetAspect
    LD HL,[AspectWide]
    EX DE,HL
    LD HL,[AspectTall]
    RET
.endproc

;; Sets the border's color for `PAINT`: on screen 2 it is always <DrawColor>.
;; In: A = the color
;; Out: carry = set if it is over 15, but never on screen 2
;; Keeps: BC, DE, HL
.proc StartPaint
    PUSH AF
    CALL CheckScreen2
    JR Z,Screen2
    POP AF
    CP $10
    CCF
    JR Store
    Screen2:
    POP AF
    LD A,[DrawColor]
    AND A
    Store:
    LD [PaintBorder],A
    RET
.endproc

;; Paints to the right up to the border's color or the screen's edge, after passing pixels of the border's color.
;; In: B = 0 to only count on screen 2; DE = one more than the pixels that may be passed
;; Out: HL = the pixels painted; DE = one more than the pixels that may still be passed, 0 if nothing was found; C = 0
;;   if all of them had <DrawColor> before
.proc PaintRight
    LD HL,0
    LD C,L
    CALL CheckScreen2
    .if MODEL < MODEL_NMS8250
    JR NZ,PassBlocks
    .else
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::PaintRight
    JP GoToExtension
    Screen2:
    .endif
    LD A,B
    LD [FileName],A                     ; for this and PaintLeft: whether to draw
    XOR A
    LD [FileName+3],A                   ; whether a pixel had another color
    LD A,[PaintBorder]
    LD B,A
    PassBorder:
    CALL ReadPixel
    CP B
    JR NZ,Found
    DEC DE
    LD A,D
    OR E
    RET Z
    CALL MoveRightInside
    JR NC,PassBorder
    LD DE,0
    RET

    ; Keep the first pixel's place, and count to the border.
    Found:
    CALL NoteOtherColor
    PUSH DE
    CALL GetPixelPlace
    LD [SavedPixelAddress],HL
    LD [SavedPixelMask],A
    LD DE,0
    NextPixel:
    INC DE
    CALL MoveRightInside
    JR C,End
    CALL ReadPixel
    CP B
    JR Z,End
    CALL NoteOtherColor
    JR NextPixel

    ; Go back to the first, draw them all, and end where the scan did.
    End:
    PUSH DE
    CALL GetPixelPlace
    PUSH HL
    PUSH AF
    LD HL,[SavedPixelAddress]
    LD A,[SavedPixelMask]
    CALL SetPixelPlace
    EX DE,HL
    LD [FileName+1],HL                  ; the count, for PaintLeft
    LD A,[FileName]
    AND A
    CALL NZ,SetPixels
    POP AF
    POP HL
    CALL SetPixelPlace
    POP HL
    POP DE
    JP PaintLeft::Result

    .if MODEL < MODEL_NMS8250
    ; Screen 3: blocks are drawn one by one.
    PassBlocks:
    CALL PaintBlock
    JR NC,FoundBlock
    DEC DE
    LD A,D
    OR E
    RET Z
    CALL MoveRightInside
    JR NC,PassBlocks
    LD DE,0
    RET
    FoundBlock:
    CALL GetPixelPlace
    LD [SavedPixelAddress],HL
    LD [SavedPixelMask],A
    LD HL,0
    NextBlock:
    INC HL
    CALL MoveRightInside
    RET C
    CALL PaintBlock
    JR NC,NextBlock
    RET
    .endif
.endproc

;; Paints to the left of the current pixel up to the border's color or the screen's edge, and the pixels <PaintRight>
;; counted.
;; Out: HL = the pixels painted to the left; C = 0 if all of them had <DrawColor> before
.proc PaintLeft
    LD HL,0
    LD C,L
    CALL CheckScreen2
    .if MODEL < MODEL_NMS8250
    JR NZ,PaintBlocksLeft
    .else
    JR Z,Screen2
    PUSH IX
    LD IX,Extension::PaintLeft
    JP GoToExtension
    Screen2:
    .endif
    XOR A
    LD [FileName+3],A
    LD A,[PaintBorder]
    LD B,A
    NextPixel:
    CALL MoveLeftInside
    JR C,DrawAll
    CALL ReadPixel
    CP B
    JR Z,BorderFound
    CALL NoteOtherColor
    INC HL
    JR NextPixel
    BorderFound:
    CALL MoveRight
    DrawAll:
    PUSH HL
    LD DE,[FileName+1]
    ADD HL,DE
    CALL SetPixels
    POP HL
    Result:
    LD A,[FileName+3]
    LD C,A
    RET
.endproc

;; Notes a pixel that hasn't <DrawColor> yet.
;; In: A = its color
;; Keeps: BC, DE, HL
.proc NoteOtherColor
    PUSH HL
    LD HL,DrawColor
    CP [HL]
    POP HL
    RET Z
    INC A
    LD [FileName+3],A
    RET
.endproc

.if MODEL < MODEL_NMS8250
;; Screen 3's part of <PaintLeft>.
;; In: HL = 0; C = 0
.proc PaintBlocksLeft
    CALL MoveLeftInside
    RET C
    CALL PaintBlock
    JP C,MoveRight
    INC HL
    JR PaintBlocksLeft
.endproc

;; Draws the current block unless it has the border's color or <DrawColor>.
;; Out: carry = set if it has; C = 1 if it was drawn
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
.endif
