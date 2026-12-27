; retrocore: style=strict

;; The screen's modes: setting each up, and the video chip's registers for it.
;;
;; A mode's setup has three parts: what BASIC knows of the screen, the registers, from the tables' addresses, and the
;; screen's contents. Screens 0 to 3 have their addresses in the work area, where a program may change them, but for
;; screen 0's colors, and its patterns with 80 characters to a line. Screen 4 has screen 2's, but its sprites' places
;; are fixed, as all of the bitmap screens' addresses are.

;; Changes the screen's mode, with the first palette.
;; In: A = the mode, 0 to 8
.proc ChangeScreenMode
    LD HL,InitializePalette
    PUSH HL
.endproc

;; Changes the screen's mode. A mode that doesn't exist changes nothing.
;; In: A = the mode, 0 to 8
.proc SetScreenMode
    CP 8 + 1
    RET NC
    LD HL,StartScreenRoutines
.endproc

;; Goes to a routine from a table.
;; In: A = the mode, HL = the table
;; Entry: ModeInC = with the mode in C
.proc GoByMode
    LD C,A
    ModeInC:
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD H,[HL]
    LD L,C
    JP [HL]
.endproc

;; What sets each mode up, 0 to 8.
StartScreenRoutines:
    .word StartScreen0, StartScreen1, StartScreen2, StartScreen3, StartScreen4
    .word StartScreen5, StartScreen6, StartScreen7, StartScreen8

;; Sets screen 0 up: 40 characters to a line, or 80, two colors, no sprites.
.proc StartScreen0
    XOR A
    LD [TextMode],A
    CALL BeginScreen
    LD A,[LineLength40]
    LD [LineLength],A

    ; With 80 characters to a line the name table is twice as long, so the patterns are further on.
    LD HL,$0800
    LD [Screen0Colors],HL
    LD HL,[Screen0Names]
    LD [NameTable],HL
    LD HL,[Screen0Patterns]
    CP 40 + 1
    JR C,Narrow
    LD HL,$1000
    Narrow:
    LD [PatternTable],HL
    CALL SetScreen0
    ;; Fills a new text screen and shows it, for screen 1 too.
    ShowText:
    CALL SetColors
    CALL ClearTextScreen
    CALL LoadFont
    JP ScreenOn
.endproc

;; Sets screen 1 up: 32 characters to a line, a color for each 8 characters, and sprites.
.proc StartScreen1
    LD A,1
    LD [TextMode],A
    CALL BeginScreen
    LD A,[LineLength32]
    LD [LineLength],A
    LD HL,[Screen1Names]
    LD [NameTable],HL
    LD HL,[Screen1Patterns]
    LD [PatternTable],HL
    LD HL,[Screen1SpritePatterns]
    LD [SpritePatterns],HL
    LD HL,[Screen1Sprites]
    LD [SpriteTable],HL
    CALL SetScreen1
    CALL ResetSprites
    JR StartScreen0::ShowText
.endproc

;; Sets screen 2 up: 256 by 192 pixels, two colors to each eight of them, and sprites.
.proc StartScreen2
    LD A,2
    CALL BeginScreen
    LD HL,[Screen2Sprites]
    CALL SetTables2
    PUSH HL                             ; the name table
    CALL SetScreen2
    FillNames:
    POP HL
    CALL SetVramWrite

    ; Each name shows its own pattern: 0 to 255 for each third of the screen.
    XOR A
    LD B,3
    NextName:
    OUT [VdpData],A
    INC A
    JR NZ,NextName
    DJNZ NextName
    CALL ClearScreen2
    ;; Puts the colors on a new screen, resets the sprites, and shows it.
    ShowGraphics:
    CALL SetColors
    CALL ResetSprites
    JP ScreenOn
.endproc

;; Sets screen 4 up: screen 2 with a color for each line of a sprite.
.proc StartScreen4
    LD A,4
    CALL BeginScreen
    LD HL,$1E00                         ; the sprite table
    CALL SetTables2
    PUSH HL
    CALL SetScreen4
    JR StartScreen2::FillNames
.endproc

;; Sets the addresses of the tables of screens 2 and 4.
;; In: HL = the sprite table's
;; Out: HL = the name table's
;; Keeps: AF, BC, DE
.proc SetTables2
    LD [SpriteTable],HL
    LD HL,[Screen2SpritePatterns]
    LD [SpritePatterns],HL
    LD HL,[Screen2Patterns]
    LD [PatternTable],HL
    LD HL,[Screen2Names]
    LD [NameTable],HL
    RET
.endproc

;; Sets screen 3 up: 64 by 48 blocks, each of its own color, and sprites.
.proc StartScreen3
    LD A,3
    CALL BeginScreen
    LD HL,[Screen3SpritePatterns]
    LD [SpritePatterns],HL
    LD HL,[Screen3Sprites]
    LD [SpriteTable],HL
    LD HL,[Screen3Patterns]
    LD [PatternTable],HL
    LD HL,[Screen3Names]
    LD [NameTable],HL
    PUSH HL
    CALL SetScreen3
    POP HL
    CALL SetVramWrite

    ; Each name is for a square of 8 by 8 pixels. Four rows of names use the same patterns, so that a pattern has the
    ; blocks of one below the other.
    LD DE,6
    NextRows:
    LD C,4
    NextRow:
    LD A,D
    LD B,32
    NextName:
    OUT [VdpData],A
    INC A
    DJNZ NextName
    DEC C
    JR NZ,NextRow
    LD D,A
    DEC E
    JR NZ,NextRows
    CALL ClearScreen3
    JR StartScreen2::ShowGraphics
.endproc

;; Sets screen 5 up: 256 by 212 pixels of 16 colors.
.proc StartScreen5
    LD A,5
    LD DE,$7876                         ; the sprites' patterns at $7800, and the table at $7600
    CALL BeginBitmap
    CALL SetScreen5
    JR StartScreen8::ShowBitmap
.endproc

;; Sets screen 6 up: 512 by 212 pixels of 4 colors.
.proc StartScreen6
    LD A,6
    LD DE,$7876
    CALL BeginBitmap
    CALL SetScreen6
    JR StartScreen8::ShowBitmap
.endproc

;; Sets screen 7 up: 512 by 212 pixels of 16 colors.
.proc StartScreen7
    LD A,7
    LD DE,$F0FA                         ; the sprites' patterns at $F000, and the table at $FA00
    CALL BeginBitmap
    CALL SetScreen7
    JR StartScreen8::ShowBitmap
.endproc

;; Sets screen 8 up: 256 by 212 pixels of 256 colors.
.proc StartScreen8
    LD A,8
    LD DE,$F0FA
    CALL BeginBitmap
    CALL SetScreen8
    ShowBitmap:
    CALL SetColors
    CALL ClearScreen::Bitmap
    CALL ResetSprites
    JP ScreenOn
.endproc

;; Begins the setup of a bitmap screen, which starts at 0 in its page.
;; In: A = the mode, D, E = the high bytes of the sprites' patterns and their table
.proc BeginBitmap
    LD L,0
    LD H,D
    LD [SpritePatterns],HL
    LD H,E
    LD [SpriteTable],HL
    LD H,L
    LD [NameTable],HL
.endproc

;; Begins a mode's setup: on page 0, with square circles, the picture off and not scrolled.
;; In: A = the mode
.proc BeginScreen
    LD [ScreenMode],A
    XOR A
    LD [DisplayPage],A
    LD [ActivePage],A
    LD HL,1 << 8
    LD [AspectWide],HL
    LD [AspectTall],HL
    CALL WaitCommand
    CALL ScreenOff

    ; Register 23 is the line at the top. A V9958 scrolls to the side by 26 and 27 too, and 25 keeps only the choices of
    ; its waits, pins and commands.
    LD B,0
    LD C,23
    .if MODEL < MODEL_FSA1WX
    JP WriteVdp
    .else
    CALL WriteVdp
    LD C,26
    CALL WriteVdp
    LD C,27
    CALL WriteVdp
    LD A,[VdpRegister25]
    AND %11100100
    LD C,25
    JP ScreenOff::WriteFromA
    .endif
.endproc

;; Sets only the video chip to screen 0, with the tables at the addresses from <Screen0Names> on. With more than 40
;; characters to a line, the characters' patterns are at the address in <PatternTable>.
.proc SetScreen0
    CALL Set192Lines
    LD A,[LineLength]
    CP $29
    LD B,0
    JR C,Narrow
    LD B,%100                           ; the mode's bit M4, for 80 characters
    Narrow:
    LD C,%10000                         ; its bit M1
    CALL SetModeBits
    LD A,[LineLength]
    CP 40 + 1
    LD A,[DisplayPage]
    JR NC,Wide

    ; A page has 4K. <SetPatternRegister> and <SetNameRegister> take the page in the units of their registers.
    ADD A,A                             ; in units of 2K
    LD HL,[Screen0Patterns]
    LD B,0
    CALL SetPatternRegister
    ADD A,A                             ; in units of 1K
    LD HL,[Screen0Names]
    CALL SetNameRegister
    JP WriteAllRegisters
    Wide:
    LD A,[DisplayPage]
    PUSH AF
    ADD A,A                             ; a page has 8K here
    ADD A,A
    LD B,0
    LD HL,[PatternTable]
    CALL SetPatternRegister
    ADD A,A
    LD B,%11                            ; the table starts at a multiple of 4K: the low bits are 1
    LD HL,[Screen0Names]
    CALL SetNameRegister
    POP AF
    LD HL,[Screen0Colors]
    LD E,0
    SRL A
    RR E
    LD D,A
    LD B,%111
    CALL SetColorRegister
    JP WriteAllRegisters
.endproc

;; Sets only the video chip to screen 1, with the tables at the addresses from <Screen1Names> on.
.proc SetScreen1
    CALL Set192Lines
    LD BC,0
    CALL SetModeBits
    LD A,[DisplayPage]
    LD C,A
    LD B,0
    LD HL,[Screen1Patterns]
    ADD A,A                             ; a page has 16K: in units of 2K
    ADD A,A
    ADD A,A
    CALL SetPatternRegister
    LD HL,[Screen1SpritePatterns]
    CALL SetSpritePatternRegister::FromHl
    LD HL,[Screen1Names]
    ADD A,A
    CALL SetNameRegister

    ; DE is the page times 256, as <SetColorRegister> takes it, and then half of it for the sprites.
    LD E,B
    LD D,C
    LD HL,[Screen1Colors]
    CALL SetColorRegister
    SRL D
    RR E
    LD HL,[Screen1Sprites]
    JR SetScreen4::SpritesAndWrite
.endproc

;; Sets only the video chip to screen 2, with the tables at the addresses from <Screen2Names> on.
.proc SetScreen2
    XOR A
    PUSH AF
    LD BC,%0010 << 8
    JR SetScreen4::Common
.endproc

;; Sets only the video chip to screen 4, whose sprite table's address is in <SpriteTable>.
.proc SetScreen4
    LD A,%11
    OR A
    PUSH AF
    LD BC,%0100 << 8
    Common:
    CALL SetModeBits
    CALL Set192Lines
    LD A,[DisplayPage]
    LD C,A

    ; The masks of the pattern and color tables are all ones, for three different thirds.
    LD B,%11
    LD HL,[Screen2Patterns]
    ADD A,A
    ADD A,A
    ADD A,A
    CALL SetPatternRegister
    LD HL,[Screen2SpritePatterns]
    CALL SetSpritePatternRegister::FromHl
    LD HL,[Screen2Names]
    ADD A,A
    LD B,0
    CALL SetNameRegister
    LD E,B
    LD D,C
    LD B,%01111111
    LD HL,[Screen2Colors]
    CALL SetColorRegister
    SRL D
    RR E
    POP AF
    LD B,A
    LD HL,[Screen2Sprites]
    JR Z,SpritesAndWrite
    LD HL,[SpriteTable]
    ;; Sets the register of the sprite table's address, for screens 1 and 3 too, and writes all the registers.
    SpritesAndWrite:
    CALL SetSpriteRegister::FromHl
    JP WriteAllRegisters
.endproc

;; Sets only the video chip to screen 3, with the tables at the addresses from <Screen3Names> on.
.proc SetScreen3
    CALL Set192Lines
    LD BC,%01000
    CALL SetModeBits
    LD A,[DisplayPage]
    LD C,A
    LD B,0
    LD HL,[Screen3Patterns]
    ADD A,A
    ADD A,A
    ADD A,A
    CALL SetPatternRegister
    LD HL,[Screen3SpritePatterns]
    CALL SetSpritePatternRegister::FromHl
    LD HL,[Screen3Names]
    ADD A,A
    LD B,0
    CALL SetNameRegister
    LD E,B
    LD D,C
    SRL D
    RR E
    LD B,0
    LD HL,[Screen3Sprites]
    JR SetScreen4::SpritesAndWrite
.endproc

;; Sets only the video chip to screen 5.
.proc SetScreen5
    CALL Set212Lines
    LD BC,%0110 << 8
    CALL SetModeBits
    ;; For screens 5 and 6: a page has 32K.
    Pages32K:
    LD A,[DisplayPage]
    LD C,A
    LD B,0
    ADD A,A                             ; in units of 2K
    ADD A,A
    ADD A,A
    ADD A,A
    CALL SetSpritePatternRegister
    LD HL,[NameTable]
    ADD A,A                             ; in units of 1K
    LD B,%00011111
    CALL SetNameRegister
    LD D,C
    SpritesAndWrite:
    LD E,0
    LD B,%11
    CALL SetSpriteRegister
    JP WriteAllRegisters
.endproc

;; Sets the video chip to screen 6, and for `CIRCLE` that circles are twice as wide in pixels.
.proc SetScreen6
    CALL Set212Lines
    LD BC,%1000 << 8
    CALL SetModeBits
    LD HL,2 << 8
    LD [AspectWide],HL
    LD HL,$80
    LD [AspectTall],HL
    JR SetScreen5::Pages32K
.endproc

;; Sets the video chip to screen 7, and for `CIRCLE` that circles are twice as wide in pixels.
.proc SetScreen7
    CALL Set212Lines
    LD BC,%1010 << 8
    CALL SetModeBits
    LD HL,2 << 8
    LD [AspectWide],HL
    LD HL,$80
    LD [AspectTall],HL
    ;; For screens 7 and 8: a page has 64K.
    Pages64K:
    LD A,[DisplayPage]
    LD C,A
    LD B,0
    RRCA
    RRCA
    RRCA
    AND %11100000                       ; in units of 2K
    CALL SetSpritePatternRegister

    ; In these modes register 2 has the page in bit 5.
    LD HL,[NameTable]
    LD B,%00011111
    CALL SetNameRegister
    LD A,C
    ADD A,A
    LD D,A
    JR SetScreen5::SpritesAndWrite
.endproc

;; Sets only the video chip to screen 8.
.proc SetScreen8
    CALL Set212Lines
    LD BC,%1110 << 8
    CALL SetModeBits

    ; Unused: <SetNameRegister> sets it again.
    LD A,[VdpRegister2]
    SRL A
    LD [VdpRegister2],A
    JR SetScreen7::Pages64K
.endproc

;; Sets the copy of register 2, the name table's address.
;; In: H = the high byte of the address, A = the page in units of 1K, B = the register's bits that are always set
;; Out: A = as it was
;; Keeps: BC, DE
.proc SetNameRegister
    LD L,A
    SRL H
    SRL H
    ADD A,H
    OR B
    LD [VdpRegister2],A
    LD A,L
    RET
.endproc

;; Sets the copy of register 4, the pattern table's address.
;; In: H = the high byte of the address, A = the page in units of 2K, B = the register's bits that are always set
;; Out: A = as it was
;; Keeps: BC, DE
.proc SetPatternRegister
    LD L,A
    SRL H
    SRL H
    SRL H
    ADD A,H
    OR B
    LD [VdpRegister4],A
    LD A,L
    RET
.endproc

;; Sets the copies of registers 3 and 10, the color table's address.
;; In: HL = the address, DE = the page in units of 64 bytes, B = the bits of register 3 that are always set
;; Keeps: AF, BC, DE
.proc SetColorRegister
    PUSH AF
    XOR A
    ADD HL,HL
    ADC A,A
    ADD HL,HL
    ADC A,A
    LD L,H
    LD H,A
    ADD HL,DE
    LD A,L
    OR B
    LD [VdpRegister3],A
    LD A,H
    LD [VdpRegister8+2],A
    POP AF
    RET
.endproc

;; Sets the copies of registers 5 and 11, the sprite table's address, which is in <SpriteTable>.
;; In: DE = the page in units of 128 bytes, B = the bits of register 5 that are always set
;; Keeps: AF, BC, DE
;; Entry: FromHl = with the address in HL
.proc SetSpriteRegister
    LD HL,[SpriteTable]
    FromHl:
    PUSH AF
    XOR A
    ADD HL,HL
    ADC A,A
    LD L,H
    LD H,A
    ADD HL,DE
    LD A,L
    OR B
    LD [VdpRegister5],A
    LD A,H
    LD [VdpRegister8+3],A
    POP AF
    RET
.endproc

;; Sets the copy of register 6, the address of the sprites' patterns, which is in <SpritePatterns>.
;; In: A = the page in units of 2K
;; Out: A = as it was
;; Keeps: BC, DE
;; Entry: FromHl = with the address in HL
.proc SetSpritePatternRegister
    LD HL,[SpritePatterns]
    FromHl:
    LD L,A
    SRL H
    SRL H
    SRL H
    ADD A,H
    LD [VdpRegister6],A
    LD A,L
    RET
.endproc

;; Clears bit 7 of register 9's copy: the picture has 192 lines.
;; Keeps: BC, DE, HL
.proc Set192Lines
    LD A,[VdpRegister8+1]
    AND %01111111
    .if MODEL < MODEL_FSA1WX
    LD [VdpRegister8+1],A
    RET
    .else
    JR Set212Lines::Store
    .endif
.endproc

;; Sets bit 7 of register 9's copy: the picture has 212 lines.
;; Keeps: BC, DE, HL
.proc Set212Lines
    LD A,[VdpRegister8+1]
    OR %10000000
    .if MODEL >= MODEL_FSA1WX
    Store:
    .endif
    LD [VdpRegister8+1],A
    RET
.endproc

;; Sets the mode in the copies of registers 0 and 1.
;; In: B = its bits M3 to M5, as register 0 has them, C = M1 and M2, as register 1 has them
;; Keeps: BC, DE, HL
.proc SetModeBits
    LD A,[VdpRegister0]
    AND %11110001
    OR B
    LD [VdpRegister0],A
    LD A,[VdpRegister1]
    AND %11100111
    OR C
    LD [VdpRegister1],A
    RET
.endproc
