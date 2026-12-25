; retrocore: style=strict

; The screen's modes.

;; Sets screen 0 up: 40 characters to a line, two colors, no sprites.
.proc StartScreen0
    CALL ScreenOff
    XOR A
    LD [ScreenMode],A
    LD [TextMode],A
    LD A,[LineLength40]
    LD [LineLength],A
    LD HL,[Screen0Names]
    LD [NameTable],HL
    LD HL,[Screen0Patterns]
    LD [PatternTable],HL
    CALL SetColors
    CALL ClearTextScreen
    CALL LoadFont
    CALL SetScreen0
    JR ScreenOn
.endproc

;; Sets screen 1 up: 32 characters to a line, a color for each 8 characters, and sprites.
.proc StartScreen1
    CALL ScreenOff
    LD A,1
    LD [ScreenMode],A
    LD [TextMode],A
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
    CALL SetColors
    CALL ClearTextScreen
    CALL LoadFont
    CALL HideSprites
    CALL SetScreen1
.endproc

;; Turns the picture on.
.proc ScreenOn
    LD A,[VdpRegister1]
    OR $40
    JR ScreenOff::Store
.endproc

;; Turns the picture off.
.proc ScreenOff
    LD A,[VdpRegister1]
    AND $BF
    Store:
    LD B,A
    LD C,1
.endproc

;; Writes a register of the video chip, and keeps what it holds from <VdpRegister0> on.
;; Interrupts are on when it returns.
;; In: B = the byte; C = the register, 0 to 7
;; Out: B = 0
;; Keeps: C, DE, HL
.proc WriteVdp
    LD A,B
    DI
    OUT [VdpControl],A
    LD A,C
    OR $80
    OUT [VdpControl],A
    EI
    PUSH HL
    LD A,B
    LD B,0
    LD HL,VdpRegister0
    ADD HL,BC
    LD [HL],A
    POP HL
    RET
.endproc

;; Sets only the video chip to screen 0, with the tables at the addresses from <Screen0Names> on.
.proc SetScreen0
    LD A,[VdpRegister0]
    AND $01
    LD B,A
    LD C,0
    CALL WriteVdp
    LD A,[VdpRegister1]
    AND $E7
    OR $10
    LD B,A
    INC C
    CALL WriteVdp
    LD HL,Screen0Names
    LD DE,0
    JP SetTableRegisters
.endproc

;; Sets only the video chip to screen 1, with the tables at the addresses from <Screen1Names> on.
.proc SetScreen1
    LD A,[VdpRegister0]
    AND $01
    LD B,A
    LD C,0
    CALL WriteVdp
    LD A,[VdpRegister1]
    AND $E7
    LD B,A
    INC C
    CALL WriteVdp
    LD HL,Screen1Names
    LD DE,0
    JP SetTableRegisters
.endproc

;; Sets screen 2 up: 256 by 192 pixels, two colors to each eight of them, and sprites.
.proc StartScreen2
    CALL ScreenOff
    LD A,2
    LD [ScreenMode],A
    LD HL,[Screen2SpritePatterns]
    LD [SpritePatterns],HL
    LD HL,[Screen2Sprites]
    LD [SpriteTable],HL
    LD HL,[Screen2Names]
    CALL SetVramWrite

    ; Each character of the names is its own place's, 0 to 255 in each third.
    XOR A
    LD B,3
    NextName:
    OUT [VdpData],A
    INC A
    JR NZ,NextName
    DJNZ NextName
    CALL ClearScreen2
    CALL HideSprites
    CALL SetScreen2
    JP ScreenOn
.endproc

;; Sets only the video chip to screen 2, with the tables at the addresses from <Screen2Names> on.
.proc SetScreen2
    LD A,[VdpRegister0]
    OR $02
    LD B,A
    LD C,0
    CALL WriteVdp
    LD A,[VdpRegister1]
    AND $E7
    LD B,A
    INC C
    CALL WriteVdp
    LD HL,Screen2Names
    LD DE,$7F03                         ; the bits that tell the chip the color and pattern tables have three thirds
    JR SetTableRegisters
.endproc

;; Sets screen 3 up: 64 by 48 blocks, each of its own color, and sprites.
.proc StartScreen3
    CALL ScreenOff
    LD A,3
    LD [ScreenMode],A
    LD HL,[Screen3SpritePatterns]
    LD [SpritePatterns],HL
    LD HL,[Screen3Sprites]
    LD [SpriteTable],HL
    LD HL,[Screen3Names]
    CALL SetVramWrite

    ; Each four lines of the names have the same 32 characters, the next 32 the next four.
    LD DE,6
    NextGroup:
    LD C,4
    NextLine:
    LD A,D
    LD B,$20
    NextName:
    OUT [VdpData],A
    INC A
    DJNZ NextName
    DEC C
    JR NZ,NextLine
    LD D,A
    DEC E
    JR NZ,NextGroup
    CALL ClearScreen3
    CALL HideSprites
    CALL SetScreen3
    JP ScreenOn
.endproc

;; Sets only the video chip to screen 3, with the tables at the addresses from <Screen3Names> on.
.proc SetScreen3
    LD A,[VdpRegister0]
    AND $01
    LD B,A
    LD C,0
    CALL WriteVdp
    LD A,[VdpRegister1]
    AND $E7
    OR $08
    LD B,A
    LD C,1
    CALL WriteVdp
    LD HL,Screen3Names
    LD DE,0
.endproc

;; Sets the video chip's registers 2 to 6 for a mode's five tables. Each holds an address's high bits.
;; In: HL = the tables' addresses; D = the color table's low bits; E = the pattern table's
.proc SetTableRegisters
    LD BC,SetScreen2                    ; 6 bits to shift, register 2
    CALL WithoutLowBits
    LD B,$0A
    LD A,D
    CALL WriteTable
    LD B,5
    LD A,E
    CALL WriteTable
    LD B,9
    CALL WithoutLowBits
    LD B,5
    WithoutLowBits:
    XOR A
    WriteTable:
    PUSH HL
    PUSH AF
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    XOR A
    Shift:
    ADD HL,HL
    ADC A,A
    DJNZ Shift
    LD L,A
    POP AF
    OR L
    LD B,A
    CALL WriteVdp
    POP HL
    INC HL
    INC HL
    INC C
    RET
.endproc

;; Clears all the sprites, with their patterns.
.proc ClearSprites
    LD A,[VdpRegister1]
    LD B,A
    LD C,1
    CALL WriteVdp
    LD HL,[SpritePatterns]
    LD BC,$0800
    XOR A
    CALL FillVram
.endproc

;; Puts the 32 sprites below the screen, each with its own pattern, in the foreground's color.
.proc HideSprites
    LD A,[ForegroundColor]
    LD E,A
    LD HL,[SpriteTable]
    LD BC,$2000                         ; 32 sprites, pattern 0
    NextSprite:
    LD A,$D1                            ; line 209, below the screen
    CALL WriteVram
    INC HL
    INC HL
    LD A,C
    CALL WriteVram
    INC HL
    INC C
    LD A,[VdpRegister1]
    RRCA
    RRCA
    JR NC,Color
    INC C
    INC C
    INC C
    Color:
    LD A,E
    CALL WriteVram
    INC HL
    DJNZ NextSprite
    RET
.endproc

;; Finds a sprite's pattern in video RAM.
;; In: A = the pattern's number
;; Out: HL = its address
.proc SpritePatternAddress
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    CALL SpriteSize
    CP 8
    JR Z,AddBase
    ADD HL,HL
    ADD HL,HL
    AddBase:
    EX DE,HL
    LD HL,[SpritePatterns]
    ADD HL,DE
    RET
.endproc

;; Finds a sprite's entry in the sprite table.
;; In: A = the sprite, 0 to 31
;; Out: HL = the entry's address in video RAM
.proc SpriteAddress
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD HL,[SpriteTable]
    ADD HL,DE
    RET
.endproc

;; Gets the bytes in a sprite's pattern.
;; Out: A = 8, or 32 with 16 by 16 sprites; carry = set for 32
;; Keeps: BC, DE, HL
.proc SpriteSize
    LD A,[VdpRegister1]
    RRCA
    RRCA
    LD A,8
    RET NC
    LD A,$20
    RET
.endproc

;; Copies video RAM to memory.
;; In: HL = the address in video RAM; DE = the address in memory; BC = the count
;; Out: BC = 0; DE = past the copy
.proc CopyFromVram
    CALL SetVramRead
    EX [SP],HL                          ; the video chip needs the time
    EX [SP],HL
    NextByte:
    IN A,[VdpData]
    LD [DE],A
    INC DE
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    RET
.endproc

;; Copies the character font to the pattern table.
;; Also: INIPAT (MSXTDB)
.proc LoadFont
    CALL HookLoadFont
    LD HL,[PatternTable]
    CALL SetVramWrite
    LD A,[FontSlot]
    LD HL,[FontAddress]
    LD BC,$0800
    PUSH AF
    NextByte:
    POP AF
    PUSH AF
    PUSH BC
    DI
    CALL ReadSlot
    EI
    POP BC
    OUT [VdpData],A
    INC HL
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    POP AF
    RET
.endproc

;; Copies memory to video RAM.
;; In: HL = the address in memory; DE = the address in video RAM; BC = the count
;; Out: BC = 0; DE = past the original
.proc CopyToVram
    EX DE,HL
    CALL SetVramWrite
    NextByte:
    LD A,[DE]
    OUT [VdpData],A
    INC DE
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    RET
.endproc

;; Copies a character's pattern from the font to <PatternWork>.
;; In: A = the character
.proc GetCharacterPattern
    LD H,0
    LD L,A
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD HL,[FontAddress]
    ADD HL,DE
    LD DE,PatternWork
    LD B,8
    LD A,[FontSlot]
    NextByte:
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH BC
    CALL ReadSlot
    EI
    POP BC
    POP DE
    POP HL
    LD [DE],A
    INC DE
    INC HL
    POP AF
    DJNZ NextByte
    RET
.endproc

;; Clears the screen in any mode.
.proc ClearAnyScreen
    CALL CheckTextScreen
    JR Z,ClearScreen2
    JR NC,ClearScreen3
.endproc

;; Clears a text screen, puts the cursor at its top left, and shows the function keys again.
.proc ClearTextScreen
    LD A,[ScreenMode]
    AND A
    LD HL,[NameTable]
    LD BC,40*24                         ; 40 by 24 characters
    JR Z,Fill
    LD BC,32*24
    Fill:
    LD A,$20
    CALL FillVram
    CALL CursorHome
    LD HL,LineEnds
    LD B,$18
    NextLine:
    LD [HL],B                           ; not 0: the line ends here
    INC HL
    DJNZ NextLine
    JP RefreshFunctionKeys
.endproc

;; Clears screen 2 to the background's color.
.proc ClearScreen2
    CALL SetBorderColor
    LD BC,$1800
    PUSH BC
    LD HL,[Screen2Colors]
    LD A,[BackgroundColor]
    CALL FillVram
    LD HL,[Screen2Patterns]
    POP BC
    XOR A
.endproc

.proc ToFillVram
    JP FillVram
.endproc

;; Clears screen 3 to the background's color.
.proc ClearScreen3
    CALL SetBorderColor
    LD HL,BackgroundColor
    LD A,[HL]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR [HL]
    LD HL,[Screen3Patterns]
    LD BC,$0600
    JR ToFillVram
.endproc

;; Writes a byte of video RAM.
;; Interrupts are on when it returns.
;; In: HL = the address; A = the byte
;; Keeps: A, BC, DE, HL
.proc WriteVram
    PUSH AF
    CALL SetVramWrite
    EX [SP],HL
    EX [SP],HL
    POP AF
    OUT [VdpData],A
    RET
.endproc

;; Reads a byte of video RAM.
;; Interrupts are on when it returns.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadVram
    CALL SetVramRead
    EX [SP],HL
    EX [SP],HL
    IN A,[VdpData]
    RET
.endproc

;; Readies the video chip for writing from an address on.
;; Interrupts are on when it returns.
;; In: HL = the address
;; Keeps: BC, DE, HL
.proc SetVramWrite
    LD A,L
    DI
    OUT [VdpControl],A
    LD A,H
    AND $3F
    OR $40
    OUT [VdpControl],A
    EI
    RET
.endproc

;; Readies the video chip for reading from an address on.
;; Interrupts are on when it returns.
;; In: HL = the address
;; Keeps: BC, DE, HL
.proc SetVramRead
    LD A,L
    DI
    OUT [VdpControl],A
    LD A,H
    AND $3F
    OUT [VdpControl],A
    EI
    RET
.endproc

;; Puts the colors on the screen: the border's, and a text screen's too.
.proc SetColors
    LD A,[ScreenMode]
    DEC A
    JP M,SetScreen0Colors
    PUSH AF
    CALL SetBorderColor
    POP AF
    RET NZ
    LD A,[ForegroundColor]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD HL,BackgroundColor
    OR [HL]
    LD HL,[Screen1Colors]
    LD BC,32
.endproc

;; Fills video RAM with a byte.
;; In: HL = the address; BC = the count; A = the byte
;; Out: BC = 0
;; Keeps: DE, HL
.proc FillVram
    PUSH AF
    CALL SetVramWrite
    NextByte:
    POP AF
    OUT [VdpData],A
    PUSH AF
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    POP AF
    RET
.endproc

;; Sets the foreground's and background's colors of screen 0, which has no other border.
.proc SetScreen0Colors
    LD A,[ForegroundColor]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD HL,BackgroundColor
    OR [HL]
    LD B,A
    JR SetBorderColor::FromA
.endproc

;; Sets the border's color.
.proc SetBorderColor
    LD A,[BorderColor]
    FromA:
    LD B,A
    LD C,7
    JP WriteVdp
.endproc

;; Goes back to the last text screen, if a graphic one is shown.
.proc TextScreen
    CALL CheckTextScreen
    IfGraphic:
    RET C
    LD A,[TextMode]
    CALL HookTextScreen
    JP SetScreenMode
.endproc

;; Clears the screen, for a statement at its end.
;; In: zero = set
;; Keeps: HL
.proc ClearScreen
    RET NZ
    PUSH HL
    CALL ClearAnyScreen
    POP HL
    RET
.endproc

;; Changes the screen's mode.
;; In: A = the mode, 0 to 3
.proc SetScreenMode
    DEC A
    JP M,StartScreen0
    JP Z,StartScreen1
    DEC A
    JP Z,StartScreen2
    JP StartScreen3
.endproc
