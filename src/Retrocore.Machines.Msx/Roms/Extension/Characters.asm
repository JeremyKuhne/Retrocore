; retrocore: style=strict

;; Characters on the bitmap screens, and those of the kanji character ROM.

;; Draws a character of the kanji character ROM on a bitmap screen at <GraphicCursorX> and <GraphicCursorY>, in
;; <DrawColor> on <BackgroundColor>, and moves the cursor right by 16 pixels.
;;
;; A character that the ROM doesn't have, by its code, draws nothing.
;; In: B, C = the character's JIS code, its row and column, A = 0 for all 16 lines, 1 for only the even ones, and 2 for
;;   the odd ones
;; Keeps: BC, DE, HL
.proc PutKanji
    PUSH AF

    ; Rows $21 to $27 and $30 to $4F have characters, each from column $21 to $7E, and with a second ROM $50 to $74.
    LD A,B
    CP $21
    JR C,WaitFrame::PopReturn
    CP $28
    JR C,CheckColumn
    CP $30
    JR C,WaitFrame::PopReturn
    .if MODEL < MODEL_FSA1WX
    CP $50
    .else
    CP $75
    .endif
    JR NC,WaitFrame::PopReturn
    CheckColumn:
    LD A,C
    CP $21
    JR C,WaitFrame::PopReturn
    CP $7E + 1
    JR NC,WaitFrame::PopReturn

    POP AF

    ; The character's number is 96 times its row, from $20, plus its column. 512 are left out before row $30, of the
    ; rows $28 to $2F that have none.
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,C
    SUB $20
    LD E,A
    LD D,0
    LD A,B
    SUB $20
    LD L,A
    LD H,D
    LD C,L
    LD B,H
    ADD HL,HL
    ADD HL,BC
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE

    .if MODEL >= MODEL_FSA1WX
    ; The rows from $50 on are the rarer kanji, in the second ROM.
    CP $50 - $20
    JR C,FirstRom
    LD A,H
    SUB (($50 - $20)*96) >> 8
    LD H,A
    LD C,KanjiColumn2
    JR SendNumber
    FirstRom:
    .endif
    CP $30 - $20
    JR C,ReadCharacter
    DEC H
    DEC H

    .if MODEL < MODEL_FSA1WX
    ; The ROM's ports take the number's low 6 bits and its high ones, and then give the 32 bytes one by one.
    ReadCharacter:
    LD A,L
    OUT [KanjiColumn],A
    .else
    ; A ROM's ports take the number's low 6 bits and its high ones, and then give the 32 bytes one by one.
    ReadCharacter:
    LD C,KanjiColumn
    SendNumber:
    OUT [C],L
    .endif
    ADD HL,HL
    ADD HL,HL
    .if MODEL < MODEL_FSA1WX
    LD A,H
    OUT [KanjiRow],A
    LD BC,32 << 8 | KanjiRow
    .else
    INC C                               ; the port for the row and the bytes
    OUT [C],H
    LD B,32
    .endif
    LD HL,LineWork
    INIR
    POP AF
    PUSH AF
    AND A
    LD C,2                              ; the rows of 8 lines
    JR Z,Draw

    ; Half the lines: the first and third squares of 8 by 8 pixels become the upper left one, the second and fourth the
    ; upper right one.
    LD HL,LineWork
    LD E,L
    LD D,H
    DEC A
    JR Z,HalfReady
    INC HL
    HalfReady:
    LD C,2
    NextHalf:
    LD B,8
    NextLine:
    LD A,[HL]
    LD [DE],A
    INC HL
    INC HL
    INC DE
    LD A,B
    CP 5
    JR NZ,LineDone
    PUSH BC
    LD BC,8                             ; past the square on the right
    ADD HL,BC
    POP BC
    LineDone:
    DJNZ NextLine
    PUSH BC
    LD BC,-16 & $FFFF                   ; the square on the right
    ADD HL,BC
    POP BC
    DEC C
    JR NZ,NextHalf
    LD C,1

    ; Draw it as squares of 8 by 8 pixels, each as a character.
    Draw:
    LD HL,[GraphicCursorX]
    PUSH HL
    LD HL,[GraphicCursorY]
    PUSH HL
    LD DE,LineWork
    NextRow:
    LD HL,[GraphicCursorY]
    PUSH HL
    LD HL,[GraphicCursorX]
    PUSH HL
    LD B,2
    NextSquare:
    PUSH BC
    EX DE,HL
    LD DE,PatternWork
    LD BC,8
    LDIR
    PUSH HL
    CALL GraphicCharacterOut::DrawPattern
    POP DE
    POP BC
    DJNZ NextSquare
    POP HL
    LD [GraphicCursorX],HL
    POP HL
    PUSH BC
    LD BC,8
    ADD HL,BC
    POP BC
    LD [GraphicCursorY],HL
    DEC C
    JR NZ,NextRow
    POP HL
    LD [GraphicCursorY],HL
    POP HL
    LD BC,16
    ADD HL,BC
    LD [GraphicCursorX],HL
    ;; Pops AF, BC, DE and HL and returns, for the routines after this too.
    RestoreAll:
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Draws a character on a bitmap screen at <GraphicCursorX> and <GraphicCursorY>, and moves the cursor. Only the return
;; key's code does anything of the control codes.
;; In: A = the character
;; Keeps: AF, BC, DE, HL
.proc GraphicCharacterOut
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD HL,PutKanji::RestoreAll
    PUSH HL
    CALL ConvertCharacter
    RET NC                              ; the first byte of a graphic character
    JR NZ,Draw
    CP CHAR_RETURN
    JP Z,NewGraphicLine
    CP ' '
    RET C
    Draw:
    CALL GetCharacterPattern
    LD A,[ForegroundColor]
    LD [DrawColor],A

    ; A place off the screen draws nothing.
    ;; Draws the 8 lines of <PatternWork>, and moves the cursor right.
    DrawPattern:
    LD HL,[GraphicCursorY]
    EX DE,HL
    LD BC,[GraphicCursorX]
    CALL ClipPoint
    RET NC
    CALL SelectPixel
    .if MODEL < MODEL_FSA1WX
    LD DE,PatternWork
    CALL WaitCommand
    PUSH DE
    .else
    CALL SendPattern

    ; Move right by 8 pixels, and at the edge go to the next line. Screens 6 and 7 have 512 pixels to a line.
    LD A,[ScreenMode]
    AND %11111110
    CP 6
    JR Z,Wide
    LD A,[GraphicCursorX]
    ADD A,8
    JR C,NewGraphicLine
    LD [GraphicCursorX],A
    RET
    Wide:
    LD HL,[GraphicCursorX]
    LD BC,8
    ADD HL,BC
    LD A,H
    AND %11111110
    JR NZ,NewGraphicLine
    LD [GraphicCursorX],HL
    RET
    ;; Goes to the start of the next line of characters on a bitmap screen, or of the top one after the last.
    NewGraphicLine:
    LD HL,0
    LD [GraphicCursorX],HL
    LD A,[GraphicCursorY]
    ADD A,8
    CP 212
    JR C,Store
    XOR A
    Store:
    LD [GraphicCursorY],A
    RET
    ;; Draws the 8 lines of <PatternWork> at the current pixel, as <SelectPixel> sets it.
    SendPattern:
    CALL DrawOnScreen10
    CALL WaitCommand
    .endif
    XOR A
    CALL SetCommandArgument
    CALL GetPixelPlace                  ; HL = X, A = Y
    LD E,A
    CALL SetDestination

    ; The lines end at the bottom of a screen of 212.
    LD A,E
    SUB 212 - 7
    LD L,8
    JR C,HaveLines
    LD L,A
    LD A,7
    SUB L
    LD L,A
    HaveLines:
    LD B,L
    LD DE,8
    LD H,D
    CALL SetCommandSize
    .if MODEL < MODEL_FSA1WX
    POP DE

    ; L is the color of a set pixel, and H of one that isn't. The first pixel goes along with the command.
    LD A,[DrawColor]
    LD L,A
    .else
    LD HL,[DrawColor]
    .endif
    LD A,[BackgroundColor]
    LD H,A
    .if MODEL >= MODEL_FSA1WX
    LD DE,PatternWork
    .endif
    LD A,[DE]
    ADD A,A
    LD C,A
    LD A,H
    JR NC,SendFirst
    LD A,L
    SendFirst:
    CALL SetCommandColor
    LD A,[LogicalOperation]
    AND $0F
    OR COMMAND_SEND_PIXELS
    CALL StartCommand
    DI

    ; The others go to register 44 one by one, through <VdpIndirect>, whose register 17 stays the same with bit 7 set.
    LD A,VDP_FIXED | 44
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD A,C
    LD C,VdpIndirect
    DI
    JR Pixel1
    NextLine:
    DI
    LD A,VDP_FIXED | 44
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    INC DE
    LD A,[DE]
    RLCA
    JR NC,Clear0
    OUT [C],L
    JP Pixel1
    Clear0:
    OUT [C],H
    Pixel1:
    RLCA
    JR NC,Clear1
    OUT [C],L
    JP Pixel2
    Clear1:
    OUT [C],H
    Pixel2:
    RLCA
    JR NC,Clear2
    OUT [C],L
    JP Pixel3
    Clear2:
    OUT [C],H
    Pixel3:
    RLCA
    JR NC,Clear3
    OUT [C],L
    JP Pixel4
    Clear3:
    OUT [C],H
    Pixel4:
    RLCA
    JR NC,Clear4
    OUT [C],L
    JP Pixel5
    Clear4:
    OUT [C],H
    Pixel5:
    RLCA
    JR NC,Clear5
    OUT [C],L
    JP Pixel6
    Clear5:
    OUT [C],H
    Pixel6:
    RLCA
    JR NC,Clear6
    OUT [C],L
    JP Pixel7
    Clear6:
    OUT [C],H
    Pixel7:
    RLCA
    JR NC,Clear7
    OUT [C],L
    JP LineDone
    Clear7:
    OUT [C],H
    LineDone:
    EI
    DJNZ NextLine

    .if MODEL < MODEL_FSA1WX
    ; Move right by 8 pixels, and at the edge go to the next line. Screens 6 and 7 have 512 pixels to a line.
    LD A,[ScreenMode]
    AND %11111110
    CP 6
    JR Z,Wide
    LD A,[GraphicCursorX]
    ADD A,8
    JR C,NewGraphicLine
    LD [GraphicCursorX],A
    RET
    Wide:
    LD HL,[GraphicCursorX]
    LD BC,8
    ADD HL,BC
    LD A,H
    AND %11111110
    JR NZ,NewGraphicLine
    LD [GraphicCursorX],HL
    RET
    ;; Goes to the start of the next line of characters on a bitmap screen, or of the top one after the last.
    NewGraphicLine:
    LD HL,0
    LD [GraphicCursorX],HL
    LD A,[GraphicCursorY]
    ADD A,8
    CP 212
    JR C,Store
    XOR A
    Store:
    LD [GraphicCursorY],A
    .endif
    RET
.endproc

;; Draws a character on screen 6 with each pixel doubled, for the logo's screen: color 3 on color 1. The current pixel
;; moves right by 16.
;; In: A = the character
;; Keeps: AF, BC, DE, HL
.proc DrawWideCharacter
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD HL,PutKanji::RestoreAll
    PUSH HL
    CALL ConvertCharacter
    RET NC
    JR NZ,Draw
    CP CHAR_BELL
    JP Z,Beep
    CP ' '
    RET C
    Draw:
    CALL GetCharacterPattern
    LD DE,PatternWork
    PUSH DE
    CALL WaitCommand
    XOR A
    CALL SetCommandArgument
    CALL GetPixelPlace
    CALL SetDestination
    LD HL,8                             ; lines
    LD DE,16                            ; pixels
    CALL SetCommandSize
    POP DE
    LD HL,1 << 8 | 3
    LD A,[DE]
    ADD A,A
    LD C,A
    LD A,H
    JR NC,SendFirst
    LD A,L
    SendFirst:
    PUSH AF
    CALL SetCommandColor
    LD A,COMMAND_SEND_PIXELS
    CALL StartCommand
    DI
    LD A,VDP_FIXED | 44
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A

    ; The first pixel's second half.
    POP AF
    OUT [VdpIndirect],A
    LD A,C
    LD C,VdpIndirect
    LD B,8
    PUSH BC
    DEC B
    JR NextPixel
    NextLine:
    INC DE
    LD A,[DE]
    PUSH BC
    LD B,8
    NextPixel:
    RLCA
    JR NC,Clear
    OUT [C],L
    PUSH AF
    POP AF
    OUT [C],L
    JR PixelDone
    Clear:
    OUT [C],H
    PUSH AF
    POP AF
    OUT [C],H
    PixelDone:
    DJNZ NextPixel
    POP BC
    DJNZ NextLine
    LD HL,[PixelAddress]
    LD BC,16
    ADD HL,BC
    JP SelectPixel::StoreAddress
.endproc

;; Follows the two bytes of a graphic character: 1, and then its code plus $40.
;; In: A = the byte
;; Out: carry = clear for the first byte, which prints nothing, zero = clear for a graphic character, A = the character
;; Keeps: BC, DE, HL
.proc ConvertCharacter
    PUSH HL
    PUSH AF
    LD HL,GraphicHeader
    XOR A
    CP [HL]
    LD [HL],A
    JR Z,NotHeaded
    POP AF

    ; The second byte: only $40 to $5F stand for graphic characters.
    SUB $40
    CP ' '
    JR C,Return
    ADD A,$40
    Plain:
    CP A
    SCF
    Return:
    POP HL
    RET
    NotHeaded:
    POP AF
    CP CHAR_GRAPHIC_HEADER
    JR NZ,Plain
    LD [HL],A
    POP HL
    RET
.endproc
