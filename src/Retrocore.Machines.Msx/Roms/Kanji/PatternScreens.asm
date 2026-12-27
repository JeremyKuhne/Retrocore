; retrocore: style=strict

;; THE KANJI SCREEN IN SCREEN 2 TO 4 ($63A6-$67EF)
;;
;; SCREEN 2 and 4 have bytes of 8 dots, 8 lines of them for each of the screen's 32 places in a row, and as many bytes
;; of colors $2000 further on. A line of text has two such rows, 256 bytes each. Characters 12 dots wide have 6 dots
;; for each column, so most columns start in the middle of a byte. SCREEN 3 has blocks of 4 by 4 dots, two in a byte,
;; each of which stands for a dot of the character, so a character of 8 dots takes 4 places.

;; Draws the kanji in <GlyphBuffer>.
;; In:    A = the driver's mode, 1 to 3 for SCREEN 2 to 4, H = the column of the screen, L = the row, IX = the driver's
;;   work
.proc DrawKanjiPattern
    CP 2
    JP Z,DrawKanjiBlocks
    LD E,$10
    JR DrawSinglePattern::Draw
.endproc

;; Draws the character of one byte in <GlyphBuffer>.
;; In:    A = the driver's mode, 1 to 3 for SCREEN 2 to 4, H = the column of the screen, L = the row, IX = the driver's
;;   work
.proc DrawSinglePattern
    CP 2
    JP Z,DrawSingleBlocks
    LD E,8
    Draw:
    LD A,L
    DEC A
    ADD A,A
    LD L,A
    LD A,H
    DEC A
    ADD A,A
    BIT 6,[IX + DRIVER_MODE]
    JR NZ,Wide6
    ADD A,A
    ADD A,A
    LD H,L
    LD L,A

    ; C becomes the port <VdpControl>. It is one less, <VdpData>, while bytes are sent.
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C
    LD A,E
    LD E,L
    LD D,H
    CALL SetWriteAddress
    LD HL,GlyphBuffer
    LD B,A
    DEC C
    PutUpper:
    OUTI
    JP NZ,PutUpper
    INC C
    LD L,E
    LD H,D
    INC H
    CALL SetWriteAddress
    LD HL,GlyphBuffer + 16
    LD B,A
    DEC C
    PutLower:
    OUTI
    JP NZ,PutLower
    INC C

    ; The colors.
    EX DE,HL
    SET 5,H
    LD B,A
    JP EraseToEdgeOfPattern::PutColors
    Wide6:
    LD B,A
    ADD A,A
    ADD A,B
    LD H,L
    LD L,A
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C
    LD A,E
    CP 8
    LD IY,GlyphBuffer
    JR Z,DrawSixDots

    ; A kanji's left half, and then its right one 6 dots on.
    PUSH HL
    CALL DrawSixDots
    POP HL
    LD A,6
    ADD A,L
    LD L,A
    LD IY,GlyphBuffer + 8
    INC C
.endproc

;; Draws one column of a character, 6 dots wide, in one or two bytes of a line.
;; In:    H = the row of patterns, L = the first dot, IY = the lines' dots, C = the port <VdpControl>
.proc DrawSixDots
    LD A,L
    RES 0,L
    RES 1,L
    RES 2,L

    ; D gets the dots to leave as they are. The 6 dots are moved to where they go in the byte first.
    AND 7
    LD D,3
    JR Z,MixTwoRows
    CP 2
    JR Z,At2
    CP 6
    JR Z,At6
    LD D,4
    PUSH HL
    CALL RotateBothQuarters
    POP HL
    LD D,$F0
    PUSH IY
    CALL MixTwoRows
    POP IY
    INC C

    ; Back from the lower row's colors, and one place on.
    LD DE,(-COLOR_TABLE_OFFSET - $100 + 8) & $FFFF
    ADD HL,DE
    LD D,$3F
    JR MixTwoRows
    At6:
    LD D,2
    PUSH HL
    CALL RotateBothQuarters
    POP HL
    LD D,$FC
    PUSH IY
    CALL MixTwoRows
    POP IY
    INC C
    LD DE,(-COLOR_TABLE_OFFSET - $100 + 8) & $FFFF
    ADD HL,DE
    LD D,$0F
    JR MixTwoRows
    At2:
    LD D,$FE                            ; right by 2
    PUSH HL
    CALL RotateBothQuarters
    POP HL
    LD D,$C0
.endproc

;; Puts dots in a place of the two rows of a line of text, and their colors.
;; In:    HL = the address in video RAM, IY = the dots, D = a mask of the dots to leave as they are, C = the port
;;   <VdpControl>
.proc MixTwoRows
    PUSH BC
    CALL MixPattern
    LD BC,8
    ADD IY,BC
    POP BC
    INC H
    CALL MixPattern
    DEC H
    SET 5,H
    PutColors:
    LD B,8
    JP EraseToEdgeOfPattern::PutColors
.endproc

;; Puts dots in the 8 bytes of a place.
;; In:    HL = the address in video RAM, IY = the dots, D = a mask of the dots to leave as they are, C = the port
;;   <VdpControl>
;; Out:   IY = the address after them
.proc MixPattern
    PUSH HL
    CALL SetReadAddress
    DEC C
    LD HL,PatternWork
    LD B,8
    NextLine:
    IN A,[C]
    AND D
    LD E,A
    LD A,D
    CPL
    AND [IY]
    OR E
    LD [HL],A
    INC HL
    INC IY
    DJNZ NextLine
    POP HL
    PUSH HL
    LD B,8
    JP InvertMaskedRow::Write
.endproc

;; Rotates the 8 lines of a character's upper and lower quarter.
;; In:    IY = the dots, with the lower quarter 16 bytes after the upper one, D = how many dots to the left, or a
;;   negative number for the right
.proc RotateBothQuarters
    PUSH IY
    POP HL
    CALL RotateQuarter
    LD A,8
    ADD A,L
    LD L,A
.endproc

;; Rotates 8 bytes.
;; In:    HL = the bytes; D as for <RotateBothQuarters>
;; Out:   HL = the address after them
.proc RotateQuarter
    LD E,8
    BIT 7,D
    JR NZ,NextRight
    NextLeft:
    LD B,D
    LD A,[HL]
    RotateLeft:
    RLCA
    DJNZ RotateLeft
    LD [HL],A
    INC HL
    DEC E
    JR NZ,NextLeft
    RET
    NextRight:
    LD B,D
    LD A,[HL]
    RotateRight:
    RRCA
    INC B
    JR NZ,RotateRight
    LD [HL],A
    INC HL
    DEC E
    JR NZ,NextRight
    RET
.endproc

;; Draws the kanji in <GlyphBuffer> in SCREEN 3.
;; In:    H = the column of the screen, L = the row, IX = the driver's work
.proc DrawKanjiBlocks
    LD E,2
    JR DrawSingleBlocks::Draw
.endproc

;; Draws the character of one byte in <GlyphBuffer> in SCREEN 3.
;; In:    H = the column of the screen, L = the row, IX = the driver's work
.proc DrawSingleBlocks
    LD E,1
    Draw:
    LD A,L
    DEC A
    ADD A,A
    LD L,A
    LD A,H
    DEC A
    CALL GetBlockColumn
    LD H,L
    LD L,A
    LD A,[Bios::VdpReadPort]
    LD C,A
    DEC E
    LD DE,GlyphBuffer
    JR Z,DrawBlocks
    PUSH HL
    CALL DrawBlocks
    POP HL
    BIT 6,[IX + DRIVER_MODE]
    LD DE,32
    JR Z,RightHalf
    LD DE,24
    RightHalf:
    ADD HL,DE
    LD DE,GlyphBuffer + 8
.endproc

;; Draws one column of a character in SCREEN 3: all of one of a single byte, or half of a kanji.
;; In:    HL = the address in video RAM, DE = the dots, with the lower ones 16 bytes on, C = the port <VdpData>; IX =
;;   the driver's work
.proc DrawBlocks
    PUSH HL
    CALL DrawBlockQuarter
    LD DE,16
    ADD HL,DE
    EX DE,HL
    POP HL
    INC H
.endproc

;; Draws 8 lines of 8 dots, or 6, in SCREEN 3.
;; In:    HL = the address in video RAM, DE = the dots, C = the port <VdpData>, IX = the driver's work
;; Out:   HL = the dots, whose bits aren't what they were
.proc DrawBlockQuarter
    INC C
    CALL SetWriteAddress
    EX DE,HL
    DEC C
    BIT 6,[IX + DRIVER_MODE]
    LD E,4
    JR Z,NextPair
    LD E,3
    NextPair:
    PUSH HL
    LD B,8
    NextLine:
    RL [HL]
    LD A,[BackgroundColor]
    JP NC,LeftDot
    LD A,[ForegroundColor]
    LeftDot:
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD D,A
    RL [HL]
    LD A,[BackgroundColor]
    JP NC,RightDot
    LD A,[ForegroundColor]
    RightDot:
    AND $0F
    OR D
    OUT [C],A
    INC HL
    DJNZ NextLine
    POP HL
    DEC E
    JR NZ,NextPair
    RET
.endproc

;; Gets a byte with the color behind the characters in both halves.
;; Out:   A = the byte
;; Keeps: BC, DE, HL
.proc GetErasedColors
    LD A,[BackgroundColor]
    JR GetTextColors::Combine
.endproc

;; Gets a byte with the characters' color in the high half, and the one behind them in the low one.
;; Out:   A = the byte
;; Keeps: BC, DE, HL
.proc GetTextColors
    LD A,[ForegroundColor]
    Combine:
    PUSH HL
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD HL,BackgroundColor
    OR [HL]
    POP HL
    RET
.endproc

;; Inverts the place of the cursor in SCREEN 2 to 4.
;; In:    A = the driver's mode, 1 to 3, H = the column of the screen, L = the row; E as for <InvertCursor>, IX = the
;;   driver's work
.proc InvertPattern
    CP 2
    JP Z,InvertBlocks
    LD A,L
    DEC A
    ADD A,A
    LD L,A
    LD A,H
    DEC A
    ADD A,A
    BIT 6,[IX + DRIVER_MODE]
    JR NZ,InvertBottom::Wide6
    ADD A,A
    ADD A,A
    LD H,L
    LD L,A
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C
    BIT 0,E
    JR NZ,InvertBytes::Bottom
    BIT 1,E
    LD B,8
    JR Z,InvertRows
    LD B,$10
    InvertRows:
    PUSH BC
    PUSH HL
    CALL InvertBytes
    POP HL
    POP BC
    INC H
.endproc

;; Inverts bytes of video RAM.
;; In:    HL = the address in video RAM, B = how many, C = the port <VdpControl>
;; Out:   HL = the address after them
.proc InvertBytes
    CALL SetReadAddress
    DEC C
    IN A,[C]
    INC C
    CPL
    CALL SetWriteAddress
    DEC C
    OUT [C],A
    INC C
    INC HL
    DJNZ InvertBytes
    RET

    ; The last 6 lines of the lower row.
    Bottom:
    INC H
    LD B,6
    CALL InvertBottom
    BIT 1,E
    RET Z
.endproc

;; Inverts 6 bytes of video RAM, after passing over two.
;; In:    HL = the address in video RAM, C = the port <VdpControl>
;; Out:   HL = the address after them
.proc InvertBottom
    INC L
    INC L
    LD B,6
    JR InvertBytes
    Wide6:
    LD B,A
    ADD A,A
    ADD A,B
    LD H,L
    LD L,A
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C
    BIT 1,E
    JR Z,InvertSixDots
    PUSH HL
    CALL InvertSixDots
    POP HL
    LD A,6
    ADD A,L
    LD L,A
.endproc

;; Inverts a column of 6 dots.
;; In:    H = the row of patterns, L = the first dot; bit 0 of E set for the bottom only, C = the port <VdpControl>
;; Keeps: E
.proc InvertSixDots
    LD A,L
    RES 1,L
    RES 2,L
    AND 7
    LD D,$FC                            ; the dots to invert
    JR Z,InvertMasked
    CP 2
    JR Z,At2
    CP 6
    JR Z,At6
    LD D,$0F
    CALL InvertMasked
    LD A,E
    LD DE,(8 - $100) & $FFFF
    ADD HL,DE
    LD E,A
    LD D,$C0
    JR InvertMasked
    At6:
    LD D,3
    CALL InvertMasked
    LD A,E
    LD DE,(8 - $100) & $FFFF
    ADD HL,DE
    LD E,A
    LD D,$F0
    JR InvertMasked
    At2:
    LD D,$3F
.endproc

;; Inverts dots of a place, in the lower row of a line of text and, unless only its bottom is to change, the upper one.
;; In:    HL = the address in video RAM, D = a mask of the dots; bit 0 of E set for the bottom only, C = the port
;;   <VdpControl>
;; Out:   H = the lower row
.proc InvertMasked
    BIT 0,E
    CALL Z,InvertMaskedRow
    INC H
.endproc

;; Inverts dots of a place's 8 lines, or of the last 6.
;; In:    HL = the address in video RAM, D = a mask of the dots; bit 0 of E set for 6 lines, C = the port <VdpControl>
;; Keeps: HL
.proc InvertMaskedRow
    PUSH HL
    LD B,8
    BIT 0,E
    JR Z,Read
    INC HL
    INC HL
    LD B,6
    Read:
    CALL SetReadAddress
    DEC C
    LD HL,PatternWork
    NextLine:
    IN A,[C]
    XOR D
    LD [HL],A
    INC HL
    DJNZ NextLine
    POP HL
    PUSH HL
    LD B,8
    BIT 0,E
    JR Z,Write
    INC HL
    INC HL
    LD B,6

    ; HL is still on the stack, for the end of <SendBytes>.
    Write:
    INC C
    CALL SetWriteAddress
    LD HL,PatternWork
    JP SendBytes
.endproc

;; Inverts the place of the cursor in SCREEN 3.
;; In:    H = the column of the screen, L = the row; E as for <InvertCursor>, IX = the driver's work
.proc InvertBlocks
    LD A,L
    DEC A
    ADD A,A
    LD L,A
    LD A,H
    DEC A
    CALL GetBlockColumn
    LD H,L
    LD L,A
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C

    ; This turns the color behind the characters into theirs, and back.
    LD A,[ForegroundColor]
    LD D,A
    LD A,[BackgroundColor]
    XOR D
    LD D,A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR D
    LD D,A
    BIT 0,E
    JR NZ,XorBytes::Bottom
    BIT 1,E
    LD B,$20
    LD E,$18
    JR Z,SetCount
    LD B,$40
    LD E,$30
    SetCount:
    BIT 6,[IX + DRIVER_MODE]
    JR Z,InvertRows
    LD B,E
    InvertRows:
    PUSH BC
    PUSH HL
    CALL XorBytes
    POP HL
    POP BC
    INC H
.endproc

;; Changes bytes of video RAM by an exclusive or.
;; In:    HL = the address in video RAM, B = how many, C = the port <VdpControl>, D = the byte
;; Out:   HL = the address after them
.proc XorBytes
    CALL SetReadAddress
    DEC C
    IN A,[C]
    INC C
    XOR D
    CALL SetWriteAddress
    DEC C
    OUT [C],A
    INC C
    INC HL
    DJNZ XorBytes
    RET
    Bottom:
    INC H
    PUSH DE
    CALL XorBottom
    POP DE
    BIT 1,E
    RET Z
.endproc

;; Changes the last 6 lines of a character's column in SCREEN 3.
;; In:    HL = the address in video RAM, C = the port <VdpControl>, D = the byte, IX = the driver's work
;; Out:   HL = the address after them
.proc XorBottom
    LD E,4
    BIT 6,[IX + DRIVER_MODE]
    JR Z,NextPair
    DEC E
    NextPair:
    INC L
    INC L
    LD B,6
    CALL XorBytes
    DEC E
    JR NZ,NextPair
    RET
.endproc

;; Moves lines of text up by one in SCREEN 2 to 4, 32 bytes at a time.
;; In:    A = the driver's mode, 1 to 3, L = the line that goes away, D = the lines below it to move
.proc MoveUpPattern
    PUSH AF
    LD A,D
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD E,A
    LD A,L
    ADD A,A
    LD H,A
    LD L,0
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C
    POP AF
    CP 2
    JR Z,CopyUp

    ; The colors too, except in SCREEN 3.
    PUSH DE
    PUSH HL
    SET 5,H
    CALL CopyUp
    POP HL
    POP DE
.endproc

;; Copies video RAM up by two rows of patterns.
;; In:    HL = the address in video RAM of the first 32 bytes, E = how many times 32 bytes, C = the port <VdpControl>
.proc CopyUp
    CALL Read32
    DEC H
    DEC H
    CALL Write32
    INC H
    INC H
    LD A,L
    ADD A,$20
    LD L,A
    JR NC,Next
    INC H
    Next:
    DEC E
    JR NZ,CopyUp
    RET
.endproc

;; Moves lines of text down by one in SCREEN 2 to 4, 32 bytes at a time.
;; In:    A = the driver's mode, 1 to 3, L = the last line, which goes away, D = the lines above it to move
.proc MoveDownPattern
    PUSH AF
    LD A,D
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD E,A
    LD A,L
    DEC A
    ADD A,A
    DEC A
    LD H,A
    LD L,$E0
    LD A,[Bios::VdpReadPort]
    LD C,A
    INC C
    POP AF
    CP 2
    JR Z,CopyDown

    ; The colors too, except in SCREEN 3.
    PUSH DE
    PUSH HL
    SET 5,H
    CALL CopyDown
    POP HL
    POP DE
.endproc

;; Copies video RAM down by two rows of patterns, from the end.
;; In:    HL = the address in video RAM of the last 32 bytes, E = how many times 32 bytes, C = the port <VdpControl>
.proc CopyDown
    CALL Read32
    INC H
    INC H
    CALL Write32
    DEC H
    DEC H
    LD A,L
    SUB $20
    LD L,A
    JR NC,Next
    DEC H
    Next:
    DEC E
    JR NZ,CopyDown
    RET
.endproc

;; Erases the picture of a line of text in SCREEN 2 to 4, from a column to the right edge.
;; In:    A = the driver's mode, 1 to 3, H = the column of the screen, L = the row, IX = the driver's work
.proc EraseToEdgeOfPattern
    LD BC,[Bios::VdpReadPort]
    INC C
    CP 2
    JR Z,Screen3
    LD A,L
    DEC A
    ADD A,A
    LD L,A
    LD A,H
    DEC A
    ADD A,A
    BIT 6,[IX + DRIVER_MODE]
    JR Z,Wide8
    LD B,A
    ADD A,A
    ADD A,B
    LD H,L
    LD L,A

    ; The dots of the first byte, if they start in the middle.
    AND 7
    JR Z,EraseRest
    RES 1,L
    RES 2,L
    PUSH HL
    CALL EraseRightDots
    INC C
    POP HL
    LD A,L
    ADD A,8
    LD L,A
    JR EraseRest
    Wide8:
    ADD A,A
    ADD A,A
    RET C
    LD H,L
    LD L,A
    EraseRest:
    LD A,L
    NEG
    LD B,A
    PUSH BC
    XOR A
    CALL FillTwoRows
    POP BC
    DEC H
    SET 5,H
    PutColors:
    CALL GetTextColors
    JR FillTwoRows
    Screen3:
    LD A,L
    DEC A
    ADD A,A
    LD L,A
    LD A,H
    DEC A
    CALL GetBlockColumn
    RET C
    LD H,L
    LD L,A
    NEG
    LD B,A
    CALL GetErasedColors
.endproc

;; Fills video RAM in the two rows of a line of text.
;; In:    HL = the address in video RAM, A = the byte, B = how many in each, 0 for 256, C = the port <VdpControl>
;; Out:   H = the lower row
;; Keeps: L
.proc FillTwoRows
    PUSH BC
    CALL FillRow
    POP BC
    INC H
.endproc

;; Fills video RAM with a byte.
;; In:    HL = the address in video RAM, A = the byte, B = how many, 0 for 256, C = the port <VdpControl>
;; Out:   C = the port <VdpData>
;; Keeps: HL
.proc FillRow
    CALL SetWriteAddress
    DEC C
    NextByte:
    OUT [C],A
    DJNZ NextByte
    RET
.endproc

;; Erases the dots from the middle of a byte on, in the two rows of a line of text, and puts their colors.
;; In:    A = the first dot in the byte, 2, 4 or 6, HL = the address in video RAM, C = the port <VdpControl>
.proc EraseRightDots
    LD D,$C0
    CP 2
    JR Z,Erase
    LD D,$FC
    CP 6
    JR Z,Erase
    LD D,$F0
    Erase:
    CALL MaskPattern
    INC H
    CALL MaskPattern
    DEC H
    SET 5,H
    JP MixTwoRows::PutColors
.endproc

;; Erases dots in the 8 bytes of a place.
;; In:    HL = the address in video RAM, D = a mask of the dots to leave, C = the port <VdpControl>
;; Keeps: HL
.proc MaskPattern
    PUSH HL
    LD B,8
    CALL SetReadAddress
    DEC C
    LD HL,PatternWork
    NextLine:
    IN A,[C]
    AND D
    LD [HL],A
    INC HL
    DJNZ NextLine
    POP HL
    PUSH HL
    LD B,8
    JP InvertMaskedRow::Write
.endproc

;; Gets the address of a column in a row of SCREEN 3: 32 bytes for each, or 24 for characters 6 dots wide.
;; In:    A = the column from 0, IX = the driver's work
;; Out:   A = the address, carry = set if it is out of the screen
.proc GetBlockColumn
    ADD A,A
    ADD A,A
    ADD A,A
    LD B,A
    ADD A,A
    BIT 6,[IX + DRIVER_MODE]
    JR NZ,Add
    LD B,A
    Add:
    ADD A,B
    RET
.endproc

;; Clears the screen in SCREEN 2 to 4.
;; In:    A = the driver's mode, 1 to 3
.proc ClearPatternPicture
    CP 2
    JR Z,FillPatterns::Screen3
    XOR A
    LD L,A
    LD H,A
    CALL FillPatterns
    CALL GetTextColors
    LD HL,COLOR_TABLE_OFFSET
.endproc

;; Fills the patterns of all three parts of the screen, or their colors.
;; In:    HL = the address in video RAM, A = the byte
.proc FillPatterns
    LD BC,$1800
    JP Bios::FillVram
    Screen3:
    CALL GetErasedColors
    LD HL,0
    LD BC,$0800
    JP Bios::FillVram
.endproc

;; Tells the video chip where in video RAM the next bytes go.
;; In:    HL = the address, below $4000, C = the port <VdpControl>
;; Keeps: AF, BC, DE, HL
.proc SetWriteAddress
    SET 6,H
.endproc

;; Tells the video chip where in video RAM the next bytes come from.
;; In:    HL = the address, below $4000, C = the port <VdpControl>
;; Keeps: AF, BC, DE, HL
.proc SetReadAddress
    DI
    OUT [C],L
    .if MODEL = MODEL_FSA1WX
    EI
    OUT [C],H
    .else
    OUT [C],H
    EI
    .endif
    EX [SP],HL
    EX [SP],HL
    RES 6,H
    RET
.endproc

;; Reads 32 bytes of video RAM to <GlyphBuffer>.
;; In:    HL = the address in video RAM, C = the port <VdpControl>
;; Keeps: C, DE, HL
.proc Read32
    PUSH HL
    CALL SetReadAddress
    LD HL,GlyphBuffer
    LD B,$20
    DEC C
    NextByte:
    INI
    JP NZ,NextByte
    INC C
    POP HL
    RET
.endproc

;; Writes 32 bytes of <GlyphBuffer> to video RAM.
;; In:    HL = the address in video RAM, C = the port <VdpControl>
;; Keeps: C, DE, HL
.proc Write32
    PUSH HL
    CALL SetWriteAddress
    LD HL,GlyphBuffer
    LD B,$20
.endproc

;; Sends bytes to the video chip, for a routine that has HL on the stack.
;; In:    HL = the bytes, B = how many, C = the port <VdpControl>; on the stack, what HL becomes
;; Keeps: C, DE
.proc SendBytes
    DEC C
    NextByte:
    OUTI
    JP NZ,NextByte
    INC C
    POP HL
    RET
.endproc
