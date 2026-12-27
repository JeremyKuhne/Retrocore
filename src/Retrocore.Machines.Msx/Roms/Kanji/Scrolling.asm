; retrocore: style=strict

;; THE CURSOR, SCROLLING AND ERASING ($5D13-$620C)
;;
;; In SCREEN 5 to 8 the video chip does all of this with its commands, while <WaitForCommand> waits. The whole text
;; screen goes up or down without a copy: the line that register 23 has the picture start at moves by a line of text,
;; and only what has to stay in place is copied, such as the texts of the function keys and the characters that are kept
;; below the picture. The page is 256 lines, and its end goes on at its start.
;;
;; Lines and columns here are those of dots, before register 23 is added unless a routine says otherwise. An interlaced
;; picture has half of the lines in each of two pages.

;; Inverts the place of the cursor.
;; In:    H = the column, L = the row, E = 0 for a character, with bit 0 set for the bottom of it and bit 1 for two
;;   columns, IX = the driver's work
;; Keeps: HL
.proc InvertCursor
    PUSH HL
    CALL InvertPlace
    POP HL
    RET
.endproc

;; <InvertCursor>, without saving HL. It takes what <InvertCursor> does.
.proc InvertPlace
    CALL GetLeftColumns
    ADD A,H
    LD H,A
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    JP C,InvertPattern
    LD A,[IX + DRIVER_MODE]
    ADD A,A
    JP C,Interlaced
    JP P,Wide8
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    LD C,L
    LD B,H
    ADD HL,HL
    ADD HL,BC
    ADD HL,HL
    LD [BlockX],HL
    LD HL,6
    JR SetWidth
    Wide8:
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [BlockX],HL
    LD HL,8
    SetWidth:
    BIT 1,E
    JR Z,SetX
    ADD HL,HL
    SetX:
    LD [BlockWidth],HL
    POP HL
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL

    ; The last 6 lines of 16.
    LD D,0
    BIT 0,E
    LD E,0
    JR Z,SetY
    LD E,$0A
    SetY:
    ADD HL,DE
    LD [BlockY],HL
    LD HL,16
    SBC HL,DE
    LD [BlockHeight],HL
    JR InvertBlock
    Interlaced:
    BIT 6,[IX + DRIVER_MODE]
    JR Z,InterlacedWide8
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    LD C,L
    LD B,H
    ADD HL,HL
    ADD HL,BC
    ADD HL,HL
    LD [BlockX],HL
    LD HL,6
    JR SetInterlacedWidth
    InterlacedWide8:
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [BlockX],HL
    LD HL,8
    SetInterlacedWidth:
    BIT 1,E
    JR Z,SetInterlacedX
    ADD HL,HL
    SetInterlacedX:
    LD [BlockWidth],HL
    POP HL
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL

    ; The last 3 lines of 8 in each page.
    LD D,0
    BIT 0,E
    LD E,0
    JR Z,SetInterlacedY
    LD E,5
    SetInterlacedY:
    ADD HL,DE
    LD [BlockY],HL
    LD HL,8
    SBC HL,DE
    LD [BlockHeight],HL
    CALL InvertBlock
    LD HL,BlockY + 1
    SET 0,[HL]
.endproc

;; Inverts the block of <BlockX> and what follows it: a command (LMMV) that does an exclusive or with a color.
;; In:    BlockX/BlockY/BlockWidth/BlockHeight = the block
.proc InvertBlock
    CALL StartBlockCommand
    INC C
    INC C
    LD HL,[BlockX]
    OUT [C],L
    OUT [C],H
    LD HL,[BlockY]
    LD A,[VdpRegister23]
    ADD A,L
    OUT [C],A
    LD A,[ActivePage]
    ADD A,H
    OUT [C],A
    LD HL,[BlockWidth]
    OUT [C],L
    OUT [C],H
    LD HL,[BlockHeight]
    OUT [C],L
    OUT [C],H

    ; This turns the color behind the characters into theirs, and back.
    LD A,[ForegroundColor]
    LD B,A
    LD A,[BackgroundColor]
    XOR B
    LD B,A
    CALL IsScreen10
    LD A,B                              ; the flags stay
    JR NZ,PutColor
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    PutColor:
    OUT [C],A
    XOR A
    OUT [C],A
    LD A,$83                            ; LMMV with XOR
    OUT [C],A
    RET
.endproc

;; Moves lines of text up by one, in the picture, over the line above them.
;; In:    L = the line that goes away, A = the lines below it to move, IX = the driver's work
;; Keeps: AF, HL
.proc ScrollUp
    PUSH HL
    PUSH AF
    CALL MoveLinesUp
    POP AF
    POP HL
    RET
.endproc

;; <ScrollUp>, without saving registers.
;; In:    L = the line that goes away, A = the lines below it to move, IX = the driver's work
.proc MoveLinesUp
    LD D,A
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    JP C,MoveUpPattern
    CALL MoveUpBitmap
    JP WaitForCommand
.endproc

;; <MoveLinesUp> for SCREEN 5 to 8. If the top line of a text screen goes away, register 23 does it.
;; In:    L = the line that goes away, D = the lines below it to move, IX = the driver's work
.proc MoveUpBitmap
    BIT 5,[IX + DRIVER_MODE]
    JP Z,CopyTextUp
    LD A,L
    DEC A
    JP NZ,CopyTextUp
    BIT 7,[IX + DRIVER_MODE]
    LD E,$10
    JR Z,MoveKeptText
    LD E,8

    ; The 15 lines after the picture, which have the characters, move down with it.
    MoveKeptText:
    PUSH AF
    LD HL,226
    LD A,$0F
    CALL CopyLinesBackward
    CALL GetLinesThatStay

    ; D is the number of lines at the bottom that stay.
    POP AF
    JR NZ,MovePicture::Interlaced
    LD A,D
    AND A
    JR Z,AdvancePicture

    ; The function keys' texts go 16 lines down. Their first 4 lines of dots would show already, so they wait out
    ; of sight until the picture has moved.
    LD HL,192
    LD E,$33
    LD A,4
    CALL CopyLines
    LD HL,196
    LD E,$10
    LD A,$0C
    CALL CopyLines
    CALL AdvancePicture
    LD HL,227
    LD E,$DD
    LD A,4
    JP CopyLines
.endproc

;; Clears the line of text that comes into view, and what is below it, and moves the picture up by 16 lines.
;; In:    IX = the driver's work
.proc AdvancePicture
    CALL ClearNextLine
    LD C,$10
.endproc

;; Changes the line that the picture starts at, in register 23, after the last command has ended.
;; In:    C = what to add, modulo 256
.proc MovePicture
    LD A,[VdpRegister23]
    ADD A,C
    LD B,A
    LD C,$17
    PUSH BC
    CALL WaitForCommand
    POP BC
    JP Bios::WriteVdp

    ; Both pages: what stays goes out of the way, the rest is cleared, the picture moves, and what stays comes back.
    Interlaced:
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD A,D
    ADD A,A
    ADD A,A
    ADD A,A
    LD E,$38                            ; 56 lines down
    PUSH AF
    PUSH HL
    CALL NZ,CopyLinesInBothPages
    POP HL
    PUSH HL
    LD A,$DC
    SUB L
    CALL ClearLinesInBothPages
    LD C,8
    CALL MovePicture
    POP HL
    POP AF
    LD DE,48
    ADD HL,DE
    LD E,$D0                            ; 48 lines up
    AND A
    CALL NZ,CopyLinesInBothPages
    RET
.endproc

;; Copies lines of text up by one.
;; In:    L = the number of the line they start at, less 1, D = how many, not 0, IX = the driver's work
.proc CopyTextUp
    LD A,D
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD A,A
    ADD A,A
    ADD A,A
    BIT 7,[IX + DRIVER_MODE]
    LD E,$F8
    JR NZ,CopyLinesInBothPages
    ADD HL,HL
    ADD A,A
    LD E,$F0
    JR CopyLines
.endproc

;; <CopyLines> in the first page and in the next.
;; In:    HL = the line, E = how far to copy, A = how many
.proc CopyLinesInBothPages
    PUSH HL
    PUSH DE
    PUSH AF
    CALL CopyLines
    POP AF
    POP DE
    POP HL
    SET 0,H
.endproc

;; Copies lines of dots from the first to the last, in parts where a page ends.
;; In:    HL = the line, with the page in H, E = how far to copy, modulo 256, A = how many lines, not 0
.proc CopyLines
    LD B,A
    LD A,[VdpRegister23]
    ADD A,L
    LD L,A
    LD A,E
    ADD A,L
    LD E,A
    LD D,H

    ; No further than to the end of the page, for where they come from and where they go.
    NextPart:
    LD A,E
    CP L
    JR NC,Limit
    LD A,L
    Limit:
    NEG
    CP B
    JR C,Copy
    LD A,B
    Copy:
    PUSH AF
    CALL SendCopy
    POP AF
    LD C,A
    LD A,L
    ADD A,C
    LD L,A
    LD A,E
    ADD A,C
    LD E,A
    LD A,B
    SUB C
    LD B,A
    JR NZ,NextPart
    RET
.endproc

;; Has the video chip copy whole lines of dots (YMMM), the first one first.
;; In:    HL = the line in the page, with register 23 added and the page in H, DE = the line to copy to, likewise, A =
;;   how many
.proc SendCopy
    .if MODEL = MODEL_FSA1WX
    PUSH AF
    LD A,34
    CALL SendCommand
    INC C
    INC C
    OUT [C],L
    LD A,[ActivePage]
    ADD A,H
    OUT [C],A
    XOR A
    OUT [C],A
    OUT [C],A
    OUT [C],E
    LD A,[ActivePage]
    ADD A,D
    OUT [C],A
    OUT [C],A
    OUT [C],A
    POP AF
    OUT [C],A
    XOR A
    OUT [C],A
    OUT [C],A
    .else
    CALL StartCopy
    .endif
    OUT [C],A
    LD A,$E0                            ; YMMM
    OUT [C],A
    RET
.endproc

;; Clears the 16 lines after the text and 4 more after a screen of 13 lines, where the picture will end.
;; In:    IX = the driver's work
.proc ClearNextLine
    CALL GetLinesThatStay
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD A,$10
    CALL ClearLines
    LD HL,224
    LD A,4
    JR ClearLines
.endproc

;; Clears the 16 lines before the picture, which are the last of the page.
;; In:    IX = the driver's work
.proc ClearLastLine
    LD HL,240
    LD A,$10
    JR ClearLines
.endproc

;; <ClearLines> in the first page and in the next.
;; In:    HL = the line, A = how many, IX = the driver's work
.proc ClearLinesInBothPages
    PUSH HL
    PUSH AF
    CALL ClearLines
    POP AF
    POP HL
    SET 0,H
.endproc

;; Clears whole lines of dots.
;; In:    HL = the line, with the page in H, A = how many, IX = the driver's work
.proc ClearLines
    PUSH AF
    LD C,0

    ; 256 dots, or 512 in SCREEN 6 and 7.
    LD A,[IX + DRIVER_MODE]
    INC A
    AND 2
    CP 1
    ADC A,C
    LD B,A
    LD E,C
    LD D,C
    POP AF
    CALL FillBlock
    JP WaitForCommand
.endproc

;; Counts the lines at the bottom that don't scroll: the function keys' texts and the converter's line.
;; Out:   L = the lines of text that scroll, D = the lines that stay
.proc GetLinesThatStay
    CALL GetRows
    LD L,A
    LD A,[FunctionKeysShown]
    AND 1
    LD D,A
    CALL HasOwnLine
    RET C
    INC D
    RET
.endproc

;; Moves lines of text down by one, in the picture, over the line below them.
;; In:    L = the last line, which goes away, A = the lines above it to move, IX = the driver's work
;; Keeps: AF, HL
.proc ScrollDown
    PUSH HL
    PUSH AF
    CALL MoveDownLines
    POP AF
    POP HL
    RET
.endproc

;; <ScrollDown>, without saving registers.
;; In:    L = the last line, which goes away, A = the lines above it to move, IX = the driver's work
.proc MoveDownLines
    LD D,A
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    JP C,MoveDownPattern
    CALL MoveDownBitmap
    JP WaitForCommand
.endproc

;; <MoveDownLines> for SCREEN 5 to 8. If all lines of a text screen move, register 23 does it.
;; In:    L = the last line, which goes away, D = the lines above it to move, IX = the driver's work
.proc MoveDownBitmap
    BIT 5,[IX + DRIVER_MODE]
    JR Z,CopyTextDown
    LD A,L
    SUB D
    DEC A
    JR NZ,CopyTextDown
    BIT 7,[IX + DRIVER_MODE]
    JR NZ,Interlaced
    CALL ClearLastLine
    LD C,$F0
    CALL MovePicture

    ; What stays moves back up, the 4 lines below 13 of text are cleared, and the characters follow.
    CALL GetLinesThatStay
    INC L
    LD A,D
    AND A
    CALL NZ,CopyTextUp
    LD HL,208
    LD A,4
    CALL ClearLines
    LD E,$F0
    LD HL,228
    LD A,$0F
    JP CopyLines
    Interlaced:
    CALL GetLinesThatStay
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD A,D
    ADD A,A
    ADD A,A
    ADD A,A
    LD E,$30                            ; 48 lines down
    PUSH AF
    PUSH HL
    CALL NZ,CopyLinesInBothPages
    POP HL
    PUSH HL
    LD A,$CC
    SUB L
    CALL ClearLinesInBothPages
    LD HL,248
    LD A,8
    CALL ClearLinesInBothPages
    LD C,$F8
    CALL MovePicture
    LD E,$F8
    LD HL,220
    LD A,$0F
    CALL CopyLines
    POP HL
    POP AF
    LD DE,56
    ADD HL,DE
    LD E,$C8                            ; 56 lines up
    AND A
    CALL NZ,CopyLinesInBothPages
    RET
.endproc

;; Copies lines of text down by one.
;; In:    L = the number of the last line, D = how many, that end with the line before it, IX = the driver's work
.proc CopyTextDown
    LD A,D
    LD H,0
    DEC L
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD A,A
    ADD A,A
    ADD A,A
    BIT 7,[IX + DRIVER_MODE]
    JR NZ,Interlaced
    ADD HL,HL
    DEC HL
    ADD A,A
    LD E,$10
    JR CopyLinesBackward
    Interlaced:
    DEC HL
    LD E,8
    PUSH HL
    PUSH DE
    PUSH AF
    CALL CopyLinesBackward
    POP AF
    POP DE
    POP HL
    SET 0,H
.endproc

;; Copies lines of dots from the last to the first, in parts where a page ends.
;; In:    HL = the last line, with the page in H, E = how far to copy, modulo 256, A = how many lines, not 0
.proc CopyLinesBackward
    LD B,A
    LD A,[VdpRegister23]
    ADD A,L
    LD L,A
    LD A,E
    ADD A,L
    LD E,A
    LD D,H

    ; No further than to the start of the page, for where they come from and where they go.
    NextPart:
    LD A,E
    CP L
    JR C,Limit
    LD A,L
    Limit:
    INC A
    CP B
    JR C,Copy
    LD A,B
    Copy:
    PUSH AF
    CALL SendCopyBackward
    POP AF
    LD C,A
    LD A,L
    SUB C
    LD L,A
    LD A,E
    SUB C
    LD E,A
    LD A,B
    SUB C
    LD B,A
    JR NZ,NextPart
    RET
.endproc

;; Has the video chip copy whole lines of dots (YMMM), the last one first.
;; In:    HL = the last line in the page, with register 23 added and the page in H, DE = the line to copy to, likewise,
;;   A = how many
.proc SendCopyBackward
    .if MODEL = MODEL_FSA1WX
    PUSH AF
    LD A,34
    CALL SendCommand
    INC C
    INC C
    OUT [C],L
    LD A,[ActivePage]
    ADD A,H
    OUT [C],A
    XOR A
    OUT [C],A
    OUT [C],A
    OUT [C],E
    LD A,[ActivePage]
    ADD A,D
    OUT [C],A
    OUT [C],A
    OUT [C],A
    POP AF
    OUT [C],A
    XOR A
    OUT [C],A
    OUT [C],A
    .else
    CALL StartCopy
    .endif
    LD A,8                              ; Y goes down
    OUT [C],A
    LD A,$E0                            ; YMMM
    OUT [C],A
    RET
.endproc

;; Erases the picture of a line of text, from a column to the right edge.
;; In:    H = the column, L = the row, IX = the driver's work
.proc EraseToEdge
    CALL GetLeftColumns
    ADD A,H
    LD H,A
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    JP C,EraseToEdgeOfPattern
    CALL EraseToEdgeOfBitmap
    JP WaitForCommand
.endproc

;; <EraseToEdge> for SCREEN 5 to 8.
;; In:    H = the column of the screen, L = the row, IX = the driver's work
.proc EraseToEdgeOfBitmap
    CALL DrawInColors
    SCF
.endproc

;; Erases columns of a line of text.
;; In:    H = the column of the screen, L = the row, A = 1 or 2 columns, or carry set for all to the right edge; IX =
;;   the driver's work
.proc EraseColumns
    PUSH HL
    PUSH AF
    LD L,H
    LD H,0
    DEC L
    ADD HL,HL
    BIT 6,[IX + DRIVER_MODE]

    ; The dot it starts at, in DE, and the width of two columns and of one.
    JR Z,Wide8
    LD E,L
    LD D,H
    ADD HL,HL
    ADD HL,DE
    EX DE,HL
    LD BC,$0C06
    JR GetWidth
    Wide8:
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD BC,$1008
    GetWidth:
    POP AF
    JR C,ToEdge
    DEC A
    JR Z,HasWidth
    LD C,B
    HasWidth:
    LD B,0
    POP HL
    JR GetLine
    ToEdge:
    LD L,0
    LD A,[IX + DRIVER_MODE]
    INC A
    AND 2
    CP 1
    ADC A,L
    LD H,A
    SBC HL,DE
    LD C,L
    LD B,H
    POP HL
    RET Z
    RET C
    GetLine:
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    BIT 7,[IX + DRIVER_MODE]
    JR NZ,Interlaced
    ADD HL,HL
    LD A,$10
    JR FillBlock
    Interlaced:
    PUSH BC
    PUSH HL
    CALL Fill8Lines
    POP HL
    POP BC
    SET 0,H
.endproc

;; <FillBlock>, for 8 lines. It takes what <FillBlock> does, but for the number of lines.
.proc Fill8Lines
    LD A,8
.endproc

;; Fills a block of dots with the color behind the characters, in two parts if it goes over the end of the page.
;; In:    HL = the line, with the page in H, DE = the first dot, BC = the width, A = how many lines, not 0, IX = the
;;   driver's work
.proc FillBlock
    PUSH AF
    LD A,[VdpRegister23]
    ADD A,L
    LD L,A
    POP AF
    NEG
    CP L
    JR NC,SendFill
    PUSH HL
    PUSH BC
    PUSH AF
    LD A,L
    CALL SendFill
    POP AF
    POP BC
    POP HL
    SUB L
    LD L,0
.endproc

;; Has the video chip fill a block of dots, by bytes (HMMV) if it consists of whole ones, and otherwise by dots (LMMV).
;; In:    HL = the line in the page, with the page in H, DE = the first dot, BC = the width, A = the lines, as a
;;   negative number, IX = the driver's work
.proc SendFill
    NEG
    PUSH AF
    PUSH BC
    CALL StartBlockCommand
    INC C
    INC C
    OUT [C],E
    OUT [C],D
    OUT [C],L
    LD A,[ActivePage]
    ADD A,H
    OUT [C],A
    POP HL
    OUT [C],L
    OUT [C],H
    POP AF
    OUT [C],A
    XOR A
    OUT [C],A

    ; An operation other than a plain copy needs dots, too.
    LD A,[KanjiFlags]
    AND $0F
    JR NZ,SendDots
    LD A,[IX + DRIVER_MODE]
    BIT 0,A
    JR Z,TwoDots
    BIT 1,A
    JR Z,FourDots
    LD A,[BackgroundColor]
    SendAll:
    OUT [C],A
    XOR A
    OUT [C],A
    LD A,$C0                            ; HMMV
    OUT [C],A
    RET

    ; SCREEN 5 and 7, with two dots in a byte.
    TwoDots:
    BIT 0,E
    JR NZ,SendDots
    BIT 0,L
    CheckEven:
    JR NZ,SendDots
    CALL GetBackgroundByte
    JR SendAll

    ; SCREEN 6.
    FourDots:
    LD A,E
    AND 3
    JR NZ,SendDots
    LD A,L
    AND 3
    JR CheckEven
    SendDots:
    LD A,[BackgroundColor]
    OUT [C],A
    XOR A
    OUT [C],A
    LD A,[KanjiFlags]
    AND $0F
    OR $80                              ; LMMV
    OUT [C],A
    RET
.endproc

;; Gets a byte of dots in the color behind the characters.
;; In:    IX = the driver's work
;; Out:   A = the byte
;; Keeps: C, DE, HL
.proc GetBackgroundByte
    LD A,[BackgroundColor]
    BIT 0,[IX + DRIVER_MODE]
    JR Z,TwoDots
    BIT 1,[IX + DRIVER_MODE]
    RET NZ
    LD B,A                              ; SCREEN 6
    ADD A,A
    ADD A,A
    OR B
    TwoDots:
    LD B,A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR B
    RET
.endproc

;; Fills the screen with the color behind the characters.
;; In:    IX = the driver's work
.proc ClearPicture
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    JP C,ClearPatternPicture
    LD H,0
    CALL ClearPage
    BIT 7,[IX + DRIVER_MODE]
    RET Z
    LD H,1
.endproc

;; <ClearPicture> for a page of SCREEN 5 to 8: 256 lines for text, and 212 for graphics.
;; In:    H = 0 for the active page, 1 for the next, IX = the driver's work
.proc ClearPage
    LD A,[ScreenMode]
    CP 2
    LD DE,$0100
    JR C,Send
    LD DE,212
    Send:
    CALL StartBlockCommand
    INC C
    INC C
    XOR A
    OUT [C],A
    OUT [C],A
    OUT [C],A
    LD A,[ActivePage]
    ADD A,H
    OUT [C],A
    OUT [C],A
    LD A,[IX + DRIVER_MODE]
    INC A
    AND 2
    CP 1
    ADC A,0
    OUT [C],A
    OUT [C],E
    OUT [C],D
    CALL GetBackgroundByte
    OUT [C],A
    XOR A
    OUT [C],A
    LD A,$C0

    ; The command goes to the port that takes it, and then <WaitForCommand>'s way.
    JR SendCommand::Send
.endproc

;; <SendCommand> with register 36, which is followed by those of a block's place and size.
;; Out:   C = the video chip's port for registers, <VdpControl>
.proc StartBlockCommand
    LD A,$24
.endproc

;; Has the video chip take its registers from one on in turn, at the port two after <VdpControl>, and waits until the
;; last command has ended.
;; In:    A = the register
;; Out:   C = the port <VdpControl>
.proc SendCommand
    PUSH AF
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C
    POP AF
    DI
    OUT [C],A
    LD A,$91
    .if MODEL = MODEL_FSA1WX
    EI
    .else
    OUT [C],A
    EI
    JR WaitForCommand
    .endif
    Send:
    OUT [C],A
.endproc

;; Waits until the video chip's command has ended.
;; Out:   C = the port <VdpControl>
;; Keeps: B, DE, HL
.proc WaitForCommand
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C

    ; Status register 2 has it in bit 0. The BIOS needs register 0 again right after.
    Wait:
    LD A,2
    DI
    OUT [C],A
    LD A,$8F
    OUT [C],A
    IN A,[C]
    RRA
    LD A,0
    OUT [C],A
    LD A,$8F
    .if MODEL = MODEL_FSA1WX
    EI
    OUT [C],A
    .else
    OUT [C],A
    EI
    .endif
    JR C,Wait
    RET
.endproc

.if MODEL = MODEL_FSA1ST
;; Starts the command that draws the block of a character, and gets ready to send the other dots to register 44.
;; In:    DE = the dots of its first line
;; Out:   HL = the dots, the same address, with the first byte shifted left by one, B = how many dots are left of that
;;   byte, C = the port that writes the registers in turn, D/E = the colors behind the character and of it
.proc StartBlock
    CALL StartBlockCommand
    INC C
    INC C
    LD HL,[BlockX]
    OUT [C],L
    OUT [C],H
    LD HL,[BlockY]
    LD A,[VdpRegister23]
    ADD A,L
    OUT [C],A
    LD A,[ActivePage]
    ADD A,H
    OUT [C],A
    LD HL,[BlockWidth]
    OUT [C],L
    OUT [C],H
    LD HL,[BlockHeight]
    OUT [C],L
    OUT [C],H

    ; The command starts with the color of the first dot.
    EX DE,HL
    LD DE,[ForegroundColor]
    RL [HL]
    JP NC,Background
    OUT [C],E
    .byte $D2                           ; `JP NC,nn`: skips the next instruction, as carry is set
    Background:
    OUT [C],D
    XOR A
    OUT [C],A
    LD A,[KanjiFlags]
    AND $0F
    OR $B0
    OUT [C],A
    DEC C
    DEC C

    ; From now on all goes to register 44, the color of the next dot.
    LD A,$AC
    DI
    OUT [C],A
    LD A,$91
    OUT [C],A
    EI
    INC C
    INC C
    LD A,[BlockDotsPerByte]
    DEC A
    LD B,A
    RET
.endproc

;; Starts a copy of whole lines, up to the register that has the direction.
;; In:    HL = the line in the page, with register 23 added and the page in H, DE = the line to copy to, likewise, A =
;;   how many
;; Out:   C = the port that writes the registers in turn
.proc StartCopy
    PUSH AF
    LD A,34
    CALL SendCommand
    INC C
    INC C
    OUT [C],L
    LD A,[ActivePage]
    ADD A,H
    OUT [C],A
    XOR A
    OUT [C],A
    OUT [C],A
    OUT [C],E
    LD A,[ActivePage]
    ADD A,D
    OUT [C],A
    OUT [C],A
    OUT [C],A
    POP AF
    OUT [C],A
    XOR A
    OUT [C],A
    OUT [C],A
    RET
.endproc
.endif
