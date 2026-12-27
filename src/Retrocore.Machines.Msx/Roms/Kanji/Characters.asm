; retrocore: style=strict

;; DRAWING CHARACTERS ($585A-$5D12)
;;
;; A character's dots are put in <GlyphBuffer> as the kanji ROM has them: 8 bytes each for its upper left, upper right,
;; lower left and lower right quarter. One of a single byte uses only the left ones. They come from the kanji ROM, from
;; the ROM of characters 12 dots wide, or made of the BIOS's font of 8 by 8 dots.
;;
;; In SCREEN 5 to 8 the dots then go to the video chip, a V9938 or V9958, one by one, for a command (LMMC) that draws
;; them. Nothing checks that the chip is ready for the next dot. An interlaced picture has its even lines in one page
;; and its odd lines in the next. For SCREEN 2 to 4, see `Kanji/PatternScreens.asm`.

;; Draws a character of one byte. The first byte of a kanji is kept, and the kanji is drawn when its second byte comes,
;; from the column before on.
;; In:    C = the byte, H = the column, L = the row, IX = the driver's work
;; Keeps: AF, BC, DE, HL
.proc DrawHalf
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL DrawByte
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; <DrawHalf>, without saving registers.
;; In:    C = the byte, H = the column, L = the row, IX = the driver's work
.proc DrawByte
    CALL GetLeftColumns
    ADD A,H
    LD H,A
    LD A,[IX + DRIVER_LEAD_BYTE]
    LD [IX + DRIVER_LEAD_BYTE],0
    AND A
    LD B,A
    JP NZ,DrawKanji
    LD A,C
    CALL IsSingleByte
    JR C,DrawSingle
    LD [IX + DRIVER_LEAD_BYTE],A
    RET
.endproc

;; Asks whether the screen is SCREEN 10, where the high four bits of a byte are a color, if bit 3 is set.
;; Out:   zero = set if so
.proc IsScreen10
    LD A,[Bios::Version + 2]
    CP 2
    RET C
    LD A,[VdpRegister25]
    AND $18                             ; both YJK and YAE are on
    CP $18
    RET NZ

    ; Bit 5 of <ScreenFlags> is set in SCREEN 11.
    LD A,[ScreenFlags]
    AND $20
    RET
.endproc

;; Lets the rest of the routine that calls this draw. In SCREEN 10 it calls that rest itself, with the colors in the
;; high bits: twice for a plain drawing, first to keep only the low bits of what is there and then to add the color. In
;; another screen it just returns.
;;
;; It may be called only when nothing else is on the stack.
;; In:    BC/HL = what the rest takes
.proc DrawInColors
    CALL IsScreen10
    RET NZ
    POP IY

    ; The logical operation is in the low bits of <KanjiFlags>.
    LD A,[KanjiFlags]
    PUSH AF
    AND $0F
    LD DE,[ForegroundColor]
    PUSH DE
    JR NZ,ShiftColors
    LD DE,$0F0F                         ; colors for an AND
    LD [ForegroundColor],DE
    LD A,[KanjiFlags]
    AND $F0
    OR 1                                ; AND
    LD [KanjiFlags],A
    PUSH IY
    PUSH BC
    PUSH HL
    CALL JumpToIy
    POP HL
    POP BC
    POP IY
    LD A,[KanjiFlags]
    AND $F0
    OR 2                                ; OR
    LD [KanjiFlags],A
    POP DE
    PUSH DE
    SCF                                 ; for bit 3, which says that the byte has a color
    ShiftColors:
    PUSH AF
    LD A,E
    RLA
    RLA
    RLA
    RLA
    LD E,A
    POP AF
    LD A,D
    RLA
    RLA
    RLA
    RLA
    LD D,A
    LD [ForegroundColor],DE
    CALL JumpToIy
    POP DE
    LD [ForegroundColor],DE
    POP AF
    LD [KanjiFlags],A
    RET
.endproc

;; Goes to a routine.
;; In:    IY = the routine
.proc JumpToIy
    JP [IY]
.endproc

;; Draws a character of one byte.
;; In:    C = the character, or $FF for an empty place, H = the column of the screen's 8 or 6 dots, L = the row; IX =
;;   the driver's work
.proc DrawSingle
    CALL DrawInColors
    LD A,C
    CP $FF
    JR NZ,NotEmpty
    LD C,$20
    LD A,C

    ; A space only needs its place cleared.
    NotEmpty:
    CP $20
    JR NZ,GetDots
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    LD A,1                              ; one column
    JP NC,EraseColumns
    GetDots:
    LD A,[IX + DRIVER_MODE]

    ; The ROM of characters 12 dots wide has those of 6 as well.
    AND $50
    CP $50
    JR NZ,NotNarrow
    PUSH HL
    LD L,C
    LD H,0
    CALL ReadNarrowCharacter
    POP HL
    JR Draw

    ; The kanji ROM has them 8 dots wide.
    NotNarrow:
    LD A,[IX + DRIVER_MODE]
    AND $48
    CP 8
    JR Z,FromKanjiRom
    CALL MakeCharacter
    JR Draw

    ; ASCII is in place of the first 96 characters, and $80 to $FF start at character $340.
    FromKanjiRom:
    LD A,C
    AND A
    JP M,Upper
    SUB $20
    LD B,0
    JR PutNumber
    Upper:
    SUB $80
    LD B,$0D
    PutNumber:
    CP $40
    JR C,Read
    SUB $40
    INC B
    Read:
    OUT [KanjiLevel1Low],A
    LD A,B
    OUT [KanjiLevel1High],A
    PUSH HL
    LD HL,GlyphBuffer
    LD BC,$18D9                         ; port $D9, 24 bytes, which has the left quarters
    INIR
    POP HL
    Draw:
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    JP C,DrawSinglePattern
    LD A,[IX + DRIVER_MODE]
    ADD A,A
    JR C,Interlaced
    JP P,Wide8
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    LD E,L
    LD D,H
    ADD HL,HL
    ADD HL,DE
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
    LD [BlockWidth],HL
    LD A,L
    LD [BlockDotsPerByte],A
    POP HL
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [BlockY],HL
    LD HL,16
    LD [BlockHeight],HL
    LD A,8
    LD [BlockLines],A
    LD A,1
    LD [BlockLineStep],A
    LD DE,GlyphBuffer
    JR SendSingle
    Interlaced:
    JP P,InterlacedWide8
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    LD E,L
    LD D,H
    ADD HL,HL
    ADD HL,DE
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
    LD [BlockWidth],HL
    LD A,L
    LD [BlockDotsPerByte],A
    POP HL
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [BlockY],HL

    ; The even lines, and then the odd ones in the next page.
    LD HL,8
    LD [BlockHeight],HL
    LD A,4
    LD [BlockLines],A
    LD A,2
    LD [BlockLineStep],A
    LD DE,GlyphBuffer
    CALL SendSingle
    LD HL,BlockY + 1
    SET 0,[HL]
    LD DE,GlyphBuffer + 1
.endproc

;; Draws the block of a character of one byte, from <BlockX> and the other variables.
;; In:    DE = the dots of its first line
.proc SendSingle
    .if MODEL = MODEL_FSA1WX
    CALL StartBlockCommand
    INC C                               ; the port that writes the registers in turn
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
    EI
    OUT [C],A
    INC C
    INC C
    LD A,[BlockDotsPerByte]
    DEC A
    LD B,A
    .else
    CALL StartBlock
    .endif
    CALL SendHalf
    LD A,8
    ADD A,L
    LD L,A
    .if MODEL = MODEL_FSA1ST
    CALL SendHalf
    .endif
.endproc

.if MODEL = MODEL_FSA1ST
;; Ends the video chip's command, with a 0 in its register 46.
;; In:    C = the port that writes the registers in turn
;; Keeps: AF, BC, DE, HL
.proc StopCommand
    PUSH AF
    PUSH BC
    DEC C
    DEC C
    XOR A
    DI
    OUT [C],A
    LD A,$AE                            ; register 46
    OUT [C],A
    EI
    POP BC
    POP AF
    RET
.endproc
.endif

;; Sends the dots of half of the lines of a character of one byte.
;; In:    HL = the dots, B = how many are left of the first line, C = the port, D/E = the colors behind the character
;;   and of it
;; Out:   HL = the address after them
.proc SendHalf
    LD A,[BlockLines]
    NextLine:
    PUSH AF
    LD A,[HL]
    NextDot:
    RLA
    JP NC,Background
    OUT [C],E
    DJNZ NextDot
    JP LineDone
    Background:
    OUT [C],D
    DJNZ NextDot
    LineDone:
    LD A,[BlockDotsPerByte]
    LD B,A
    LD A,[BlockLineStep]
    ADD A,L
    LD L,A
    POP AF
    DEC A
    JR NZ,NextLine
    RET
.endproc

;; Draws a kanji.
;; In:    B/C = its bytes, in shift JIS, H = the column of its second half, L = the row, IX = the driver's work
.proc DrawKanji
    LD A,C
    CALL IsNotSecondByte
    JR C,Nothing
    LD A,B
    CP $98
    JR NZ,Draw
    LD A,C
    CP $80
    JR C,Draw
    CP $9F
    JR NC,Draw

    ; Bytes that are no kanji are a space.
    Nothing:
    LD BC,FULL_WIDTH_SPACE
    Draw:
    CALL DrawInColors
    DEC H
    EX DE,HL
    LD HL,FULL_WIDTH_SPACE
    AND A
    SBC HL,BC
    EX DE,HL
    JR NZ,GetDots
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    LD A,2                              ; two columns
    JP NC,EraseColumns
    GetDots:
    PUSH HL

    ; Carry is set for a character of level 2, which starts at $989F. Is there a ROM with it 12 dots wide?
    LD HL,$989E
    AND A
    SBC HL,BC
    POP HL
    BIT 6,[IX + DRIVER_MODE]
    JR Z,NotNarrow
    BIT 4,[IX + DRIVER_MODE]
    JR NC,HasNarrow
    BIT 6,[IX + DRIVER_SCREEN]
    HasNarrow:
    JR Z,NotNarrow
    PUSH HL

    ; It counts the characters by their two bytes.
    LD A,B
    AND $3F
    ADD A,$0D
    LD H,A
    LD A,C
    SUB $40
    LD L,A
    CALL ReadNarrowCharacter
    POP HL
    JP Send
    NotNarrow:
    BIT 3,[IX + DRIVER_MODE]
    JR NC,HasKanjiRom
    LD A,[ScreenFlags]
    AND $40
    HasKanjiRom:
    JP NZ,FromKanjiRom
    PUSH HL

    ; Without a kanji ROM, a space, letters, signs and kana are made of the BIOS's characters.
    LD HL,FULL_WIDTH_SPACE
    AND A
    SBC HL,BC
    JR NZ,NotSpace
    LD HL,GlyphBuffer
    LD DE,GlyphBuffer + 1
    LD BC,31
    LD [HL],0
    LDIR
    JP Made
    NotSpace:
    CALL GetRowAndPlace
    CP 1
    JR NZ,NotSign

    ; Signs.
    LD A,C
    ADD A,$20
    LD HL,WideSigns + 41
    LD BC,42
    CPDR
    JR NZ,UnknownSign
    LD HL,SingleSigns
    ADD HL,BC
    LD A,[HL]
    JR Single
    UnknownSign:
    SUB $20
    LD C,A
    LD A,1
    NotSign:
    CP 3
    JR NZ,NotLetter

    ; Digits and letters.
    LD A,C
    ADD A,$20
    Single:
    LD HL,Single + 16                   ; an address whose next byte is 0, as in <HalfKana>: no second character
    CP A
    JR DrawFirst
    NotLetter:
    CP 4
    JR Z,Kana
    CP 5
    JR NZ,Code

    ; Zero set for katakana. Hiragana are the same with bit 5 changed.
    Kana:
    CP 5
    FindKana:
    LD B,0
    LD HL,HalfKana - 2
    ADD HL,BC
    ADD HL,BC
    LD A,[HL]
    DrawFirst:
    PUSH AF
    JR Z,NotHiragana
    XOR $20
    NotHiragana:
    LD C,A
    CALL MakeCharacter
    POP AF
    JR Z,DrawSecond

    ; In characters 12 dots wide, a hiragana goes in the middle, or closer together to leave room for its mark.
    BIT 6,[IX + DRIVER_MODE]
    JR Z,DrawSecond
    INC HL
    LD A,[HL]
    AND A
    DEC HL
    JR NZ,SqueezeHalf
    CALL Center
    JR Made
    SqueezeHalf:
    LD B,$18
    PUSH HL
    CALL Squeeze
    POP HL

    ; A mark for a voiced sound goes in the right half. Without it, the character is made as wide as a kanji.
    DrawSecond:
    INC HL
    LD A,[HL]
    AND A
    PUSH AF
    CALL Z,Widen
    POP AF
    LD C,A
    LD DE,GlyphBuffer + 8
    CALL NZ,MakeCharacterAt
    JR Made

    ; A kanji is drawn as its JIS code, four hexadecimal digits in two rows.
    Code:
    PUSH BC
    LD DE,GlyphBuffer
    CALL MakeCodeDigits
    POP BC
    LD A,C
    CALL MakeCodeDigits
    Made:
    POP HL
    JR Send
    FromKanjiRom:
    PUSH HL
    CALL GetRowAndPlace

    ; The kanji's number in the ROM: 96 for each row, and the place in it. In the first ROM, row 16 and what
    ; follows come 512 characters sooner, as few of the rows before are used. The second starts at row 48.
    LD E,C
    LD D,0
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
    CP $30
    JR C,Level1
    LD A,H
    SUB $12
    LD H,A
    LD C,$DA
    JR PutNumber
    Level1:
    CP $10
    JR C,SetPort
    DEC H
    DEC H
    SetPort:
    LD C,$D8
    PutNumber:
    OUT [C],L

    ; The low six bits go to the first port, and the high six to the second, where the 32 bytes are then read.
    ADD HL,HL
    ADD HL,HL
    INC C
    OUT [C],H
    LD HL,GlyphBuffer
    LD B,$20
    INIR
    BIT 6,[IX + DRIVER_MODE]
    CALL NZ,SqueezeKanji
    POP HL
    Send:
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    JP C,DrawKanjiPattern
    LD A,[IX + DRIVER_MODE]
    ADD A,A
    JR C,Interlaced
    JP P,Wide16
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    LD E,L
    LD D,H
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    LD [BlockX],HL
    LD HL,12
    LD [BlockWidth],HL
    LD A,6
    JR SetWidth
    Wide16:
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [BlockX],HL
    LD HL,16
    LD [BlockWidth],HL
    LD A,8
    SetWidth:
    LD [BlockDotsPerByte],A
    POP HL
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [BlockY],HL
    LD HL,16
    LD [BlockHeight],HL
    LD A,8
    LD [BlockLines],A
    LD A,$F9                            ; -7: from the right quarter's line to the next line of the left one
    LD [BlockLineStep],A
    LD DE,GlyphBuffer
    JR SendKanji
    Interlaced:
    JP P,InterlacedWide16
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    LD E,L
    LD D,H
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    LD [BlockX],HL
    LD HL,12
    LD [BlockWidth],HL
    LD A,6
    JR SetInterlacedWidth
    InterlacedWide16:
    PUSH HL
    LD L,H
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [BlockX],HL
    LD HL,16
    LD [BlockWidth],HL
    LD A,8
    SetInterlacedWidth:
    LD [BlockDotsPerByte],A
    POP HL
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [BlockY],HL
    LD HL,8
    LD [BlockHeight],HL
    LD A,4
    LD [BlockLines],A
    LD A,$FA                            ; -6
    LD [BlockLineStep],A
    LD DE,GlyphBuffer
    CALL SendKanji
    LD HL,BlockY + 1
    SET 0,[HL]
    LD DE,GlyphBuffer + 1
.endproc

;; Draws the block of a kanji, from <BlockX> and the other variables.
;; In:    DE = the dots of its first line
.proc SendKanji
    .if MODEL = MODEL_FSA1WX
    CALL StartBlockCommand
    INC C                               ; the port that writes the registers in turn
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
    EI
    OUT [C],A
    INC C
    INC C
    LD A,[BlockDotsPerByte]
    DEC A
    LD B,A
    .else
    CALL StartBlock
    .endif
    CALL SendKanjiHalf
    LD A,8
    ADD A,L
    LD L,A
    .if MODEL = MODEL_FSA1ST
    CALL SendKanjiHalf
    JP StopCommand
    .endif
.endproc

;; Sends the dots of half of the lines of a kanji.
;; In:    HL = the dots, B = how many are left of the first byte, C = the port, D/E = the colors behind the character
;;   and of it
;; Out:   HL = 8 bytes further, which is 8 before the lower half
.proc SendKanjiHalf
    LD A,[BlockLines]
    NextLine:
    PUSH AF
    LD A,[HL]
    NextDot:
    RLA
    JP NC,Background
    OUT [C],E
    DJNZ NextDot
    JP RightHalf
    Background:
    OUT [C],D
    DJNZ NextDot
    RightHalf:
    LD A,[BlockDotsPerByte]
    LD B,A
    LD A,8
    ADD A,L
    LD L,A
    LD A,[HL]
    NextRightDot:
    RLA
    JP NC,RightBackground
    OUT [C],E
    DJNZ NextRightDot
    JP LineDone
    RightBackground:
    OUT [C],D
    DJNZ NextRightDot
    LineDone:
    LD A,[BlockDotsPerByte]
    LD B,A
    LD A,[BlockLineStep]
    ADD A,L
    LD L,A
    POP AF
    DEC A
    JR NZ,NextLine
    RET
.endproc
