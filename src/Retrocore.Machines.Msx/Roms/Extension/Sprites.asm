; retrocore: style=strict

;; The sprites: their patterns, their places and their colors in video RAM.

;; Clears all the sprites and their patterns, but in an MSX2+ and after not on screen 0.
.proc ClearSprites
    CALL ClearPatterns

    ; Leave the video chip's address at the start of the active page.
    PUSH HL
    LD HL,0
    CALL SetVramWrite
    POP HL
    RET
.endproc

;; Writes register 1, which has the sprites' size, and clears the sprites' patterns and then their places. An MSX2+ and
;; after leaves both alone on screen 0.
.proc ClearPatterns
    LD A,[VdpRegister1]
    .if MODEL < MODEL_FSA1WX
    LD B,A
    .endif

    LD C,1
    .if MODEL < MODEL_FSA1WX
    CALL WriteVdp
    .else
    CALL ScreenOff::WriteFromA
    LD A,[ScreenMode]
    AND A
    RET Z
    .endif
    LD HL,[SpritePatterns]
    LD BC,$0800
    XOR A
    CALL FillVram
.endproc

;; Puts each sprite under the screen, with the pattern of its own number and the foreground color.
.proc ResetSprites
    ; A sprite has 4 bytes: Y, X, its pattern and its color. X stays as it was.
    LD A,[ForegroundColor]
    LD E,A
    LD HL,[SpriteTable]
    LD BC,32 << 8                       ; B = the sprites, C = the pattern
    NextSprite:

    ; A Y under the screen, but not 208, which would end the sprites; from screen 4 on it's 216 that does.
    CALL CheckNewScreen
    LD A,209
    JR C,HideSprite
    LD A,217
    HideSprite:
    CALL WriteVram
    INC HL
    INC HL
    LD A,C                              ; the pattern
    CALL WriteVram
    INC HL
    INC C

    ; A sprite of 16 by 16 pixels takes four patterns.
    LD A,[VdpRegister1]
    RRCA
    RRCA
    JR NC,SetColor
    INC C
    INC C
    INC C
    SetColor:
    LD A,E
    CALL WriteVram
    INC HL
    DJNZ NextSprite

    ; From screen 4 on, each line of a sprite has a color of its own, in the 512 bytes before the table.
    CALL CheckNewScreen
    RET C
    LD HL,[SpriteTable]
    LD BC,512
    SBC HL,BC
    LD A,[ForegroundColor]
    JP FillVram
.endproc

;; Finds a sprite pattern in video RAM.
;; In: A = the pattern's number
;; Out: HL = its address
;; Keeps: BC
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
;; Keeps: BC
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

;; Finds the 16 colors of a sprite's lines, for screens 4 and up.
;; In: A = the sprite, 0 to 31
;; Out: HL = their address in video RAM
;; Keeps: BC
.proc SpriteColorsAddress
    ADD A,A
    ADD A,A
    CALL SpriteAddress
    LD DE,-512 & $FFFF
    ADD HL,DE
    RET
.endproc

;; Gets the bytes in a sprite's pattern.
;; Out: A = 8, or 32 with 16 by 16 sprites, carry = set for 32
;; Keeps: BC, DE, HL
.proc SpriteSize
    LD A,[VdpRegister1]
    RRCA
    RRCA
    LD A,8
    RET NC
    LD A,32
    RET
.endproc
