; retrocore: style=strict

;; `COLOR`, `SCREEN`, `WIDTH`, `PUT SPRITE` and BASIC's other statements and functions for the video chip.

;; Runs `COLOR`, with its forms for the palette and for sprites.
;; In: HL = the text at A, zero = set at the statement's end
.proc ColorStatement
    JP Z,ColorEqualsStatement::OwnPalette
    CP TOKEN_EQUAL
    JP Z,ColorEqualsStatement
    CP TOKEN_SPRITE

    JP Z,ColorSpriteStatement

    ; The colors go on the stack, in D the background and in E the foreground, and change there.
    LD DE,[ForegroundColor]
    PUSH DE
    CP ','
    JR Z,GetBackground
    RST $28
    CALL RequireColor
    POP DE
    LD E,A
    PUSH DE
    DEC HL
    RST $10
    JR Z,Store
    GetBackground:
    RST $08
    .byte ','
    CP ','
    JR Z,GetBorder
    RST $28
    CALL RequireColor
    POP DE
    LD D,A
    PUSH DE
    DEC HL
    RST $10
    JR Z,Store
    GetBorder:
    RST $08
    .byte ','
    RST $28
    CALL RequireColor
    LD [BorderColor],A
    DEC HL
    RST $10
    Store:
    EX [SP],HL
    LD [ForegroundColor],HL
    LD A,L
    LD [DrawColor],A
    CALL SetColors
    POP HL
    RET
    ;; Checks a color as <CheckColor> does.
    ;; Errors: the mode doesn't have it: illegal function call
    RequireColor:
    CALL CheckColor
    RET NC
    JP IllegalFunctionCall
.endproc

;; Checks a color for the screen's mode. On screen 6 it gets the form for two pixels.
;; In: A = the color
;; Out: carry = set if the mode doesn't have it, A = the color
;; Keeps: BC, DE, HL
.proc CheckColor
    PUSH AF
    .if MODEL >= MODEL_FSA1WX
    CALL CheckScreen10
    JR Z,UpTo15
    .endif
    LD A,[ScreenMode]
    CP 6
    JR Z,Screen6
    CP 8
    JR Z,AnyColor
    .if MODEL >= MODEL_FSA1WX
    UpTo15:
    .endif
    POP AF
    CP 15 + 1
    CCF
    RET
    AnyColor:
    POP AF
    AND A
    RET
    Screen6:
    POP AF
    CP 31 + 1
    CCF
    RET C

    ; From 16 on, the two pixels' colors are given on their own.
    CP $10
    JR C,SamePixels
    AND %1111
    RET
    SamePixels:
    AND %11
    PUSH BC
    LD B,A
    ADD A,A
    ADD A,A
    ADD A,B
    POP BC
    RET
.endproc

;; Runs `COLOR=(N,R,G,B)`. What is left out stays.
;; In: HL = the text at "("
.proc SetPaletteStatement
    RST $10
    LD A,15
    CALL ColorEqualsStatement::EvaluateUpTo
    PUSH AF
    CALL ReadPalette
    PUSH BC
    RST $08
    .byte ','
    CP ','
    JR Z,GetGreen
    .if MODEL < MODEL_FSA1WX
    LD A,7
    CALL ColorEqualsStatement::EvaluateUpTo
    .else
    CALL ColorEqualsStatement::EvaluateUpTo7
    .endif
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A

    ; B has the red in its high half and the blue in the low one; C has the green.
    LD E,A
    POP BC
    LD A,B
    AND $0F
    OR E
    LD B,A
    PUSH BC
    DEC HL
    RST $10
    CP ')'
    JR Z,Finish
    GetGreen:
    RST $08
    .byte ','
    CP ','
    JR Z,GetBlue
    .if MODEL < MODEL_FSA1WX
    LD A,7
    CALL ColorEqualsStatement::EvaluateUpTo
    .else
    CALL ColorEqualsStatement::EvaluateUpTo7
    .endif
    POP BC
    LD C,A
    PUSH BC
    DEC HL
    RST $10
    CP ')'
    JR Z,Finish
    GetBlue:
    RST $08
    .byte ','
    .if MODEL < MODEL_FSA1WX
    LD A,7
    CALL ColorEqualsStatement::EvaluateUpTo
    .else
    CALL ColorEqualsStatement::EvaluateUpTo7
    .endif
    POP BC
    LD A,B
    AND $F0
    OR E
    LD B,A
    PUSH BC
    Finish:
    RST $08
    .byte ')'
    POP BC
    LD A,B
    LD E,C
    POP BC
    LD D,B
    PUSH AF
    CALL WaitFrame
    POP AF
    .if MODEL < MODEL_FSA1WX
    CALL SetPalette
    RET
    .else
    JP SetPalette
    .endif
.endproc

;; Runs `COLOR=`: `(` sets a color, `RESTORE` takes the palette from the video RAM, and `NEW` is the machine's own.
;; In: HL = the text at the equals sign
;; Errors: in an MSX2+ and after, the kanji driver has the text screen: illegal function call
.proc ColorEqualsStatement
    .if MODEL >= MODEL_FSA1WX
    CALL CheckKanjiText
    JP C,IllegalFunctionCall
    .endif
    RST $10
    CP '('
    JR Z,SetPaletteStatement
    CP $8C
    JR Z,PaletteFromVram
    RST $08
    .byte TOKEN_NEW
    OwnPalette:
    .if MODEL >= MODEL_FSA1WX
    CALL CheckKanjiText
    JP C,IllegalFunctionCall
    .endif
    JP InitializePalette
    PaletteFromVram:
    RST $10
    JP RestorePalette
    .if MODEL >= MODEL_FSA1WX
    ;; Asks whether the kanji driver has the text screen: its extended BIOS call $1100 gives its mode.
    ;; Out: carry = set if it has, on screens 0 and 1
    ;; Keeps: HL
    CheckKanjiText:
    LD A,[ScreenMode]
    CP 2
    RET NC
    PUSH HL
    XOR A
    LD DE,$1100
    CALL CallExtended
    POP HL
    AND A
    RET Z
    SCF
    RET
    .endif
    .if MODEL >= MODEL_FSA1WX
    ;; Evaluates a number up to 7, as <EvaluateUpTo>.
    EvaluateUpTo7:
    LD A,7
    .endif
    ;; Evaluates a number up to a limit.
    ;; In: A = the limit
    ;; Out: A, E = the number, HL = the text after it
    ;; Errors: it is greater: illegal function call
    EvaluateUpTo:
    PUSH AF
    RST $28
    POP AF
    CP E
    LD A,E
    RET NC
    JP IllegalFunctionCall
.endproc

;; Runs `SCREEN`. An MSX2+'s modes 10 to 12 are screen 8 with register 25's bits for the V9958's colors: in <ScreenMode>
;; they are 8.
;; In: HL = the text at A
.proc ScreenStatement
    CP ','
    JR Z,GetSpriteSize
    RST $28
    .if MODEL < MODEL_FSA1WX
    CP 8 + 1
    JP NC,IllegalFunctionCall
    CP 5
    JR C,ChangeMode
    PUSH AF

    ; Screens 5 and 6 need 64K of video RAM, 7 and 8 need 128K.
    LD A,[ScreenFlags]
    RRCA
    AND 3
    LD C,A
    POP AF
    CP 7
    PUSH AF
    LD A,C
    JR NC,Needs128K
    CP 1
    JR C,CheckSize
    JR PopMode
    Needs128K:
    CP 2
    CheckSize:
    JP C,IllegalFunctionCall
    PopMode:
    POP AF
    ChangeMode:
    PUSH HL
    CALL ChangeScreenMode
    .else
    CP 12 + 1
    JP NC,IllegalFunctionCall
    CP 9
    JP Z,IllegalFunctionCall
    PUSH HL
    JR C,ChangeMode

    ; Bit 3 of register 25 is for colors as brightness and two differences, in fours of pixels. Bit 4 is for pixels of
    ; the palette among them, on screens 10 and 11; and bit 5 of <ScreenFlags> tells these two apart.
    LD HL,VdpRegister25
    LD B,[HL]
    LD C,B
    SET 3,B
    RES 4,B
    CP 12
    JR Z,Screen12
    SET 4,B
    LD HL,ScreenFlags
    CP 11
    SET 5,[HL]
    JR Z,FlagSet
    RES 5,[HL]
    FlagSet:
    BIT 3,C
    JR Z,NewMode
    BIT 4,C
    JR NZ,ModeDone

    ; From screen 12 to 10 or 11, the picture stays: clearing bit 3 of all its bytes makes the pixels no palette's.
    BIT 4,[HL]
    LD HL,212-1
    JR Z,HaveBottom
    LD HL,256-1
    HaveBottom:
    PUSH BC
    LD [GraphicY],HL
    LD HL,255
    LD [GraphicX],HL
    LD A,LOGICAL_AND
    LD [LogicalOperation],A
    LD A,%11110111
    LD [DrawColor],A
    LD BC,0
    LD DE,0
    CALL FillBox::Fill
    JR PopRegister
    Screen12:
    BIT 3,C
    JR NZ,WriteRegister25
    NewMode:
    PUSH BC
    LD A,8
    CALL ChangeScreenMode
    PopRegister:
    POP BC
    WriteRegister25:
    LD C,25
    CALL WriteVdp
    JR ModeDone
    ChangeMode:
    CALL ChangeScreenMode
    ModeDone:
    .endif
    LD A,[LineLength]
    LD E,A
    CALL SetWidth::SetLastCommaColumn
    POP HL
    DEC HL
    RST $10
    RET Z
    GetSpriteSize:
    RST $08
    .byte ','
    CP ','
    JR Z,GetKeyClick
    RST $28
    CP 3 + 1
    JP NC,IllegalFunctionCall
    LD A,[VdpRegister1]
    AND %11111100
    OR E
    LD [VdpRegister1],A
    PUSH HL
    CALL ClearSprites
    POP HL
    DEC HL
    RST $10
    RET Z
    GetKeyClick:
    RST $08
    .byte ','
    CP ','
    JR Z,GetCassetteSpeed
    RST $28
    LD [KeyClickEnabled],A
    RET Z
    GetCassetteSpeed:
    RST $08
    .byte ','
    CP ','
    JR Z,GetPrinter
    CALL SetCassetteSpeed
    DEC HL
    RST $10
    RET Z
    GetPrinter:
    RST $08
    .byte ','
    CP ','
    JR Z,GetInterlace
    RST $28
    LD [PlainPrinter],A
    RET Z

    ; Bit 0 is interlace, and bit 1 shows two pages in turn.
    GetInterlace:
    RST $08
    .byte ','
    RST $28
    CP 3 + 1
    JP NC,IllegalFunctionCall
    ADD A,A
    BIT 1,A
    JR Z,HaveInterlace
    SET 3,A
    HaveInterlace:
    AND %00001100
    LD B,A
    LD A,[VdpRegister8 + 1]
    AND %11110011
    OR B
    LD C,9
    ;; In: C = the video chip's register, A = the value
    WriteRegister:
    LD B,A
    JP WriteVdp
    ;; Evaluates 1 or 2 and sets the cassette's speed, 1200 or 2400 baud.
    ;; Out: HL = the text after it
    SetCassetteSpeed:
    RST $28
    DEC A
    CP 2
    JP NC,IllegalFunctionCall
    PUSH HL
    LD BC,5
    AND A
    LD HL,Baud1200
    JR Z,Copy
    ADD HL,BC
    Copy:
    LD DE,CassetteZero
    LDIR                                ; copies the speed's five bytes
    POP HL
    RET
.endproc

;; Checks a page's number for the screen's mode.
;; In: A = the page
;; Out: carry = set if there isn't one, also on a screen that isn't a bitmap
;; Keeps: A, BC, DE, HL
.proc CheckPage
    PUSH BC
    LD B,A
    CALL CheckBitmapScreen
    JR C,Finish
    CP 7
    LD A,1
    JR NC,Compare
    .if MODEL < MODEL_FSA1WX
    LD A,[ScreenFlags]
    AND %110
    CP 4                                ; 128K
    LD A,1
    JR C,Compare
    .endif
    LD A,3
    Compare:
    CP B
    Finish:
    LD A,B
    POP BC
    RET
.endproc

;; Runs `SET PAGE`: the page shown, and the one that is drawn on.
;; In: HL = the text at A
.proc SetPageStatement
    LD DE,[DisplayPage]                 ; D = <ActivePage>
    CP ','
    JR Z,GetActivePage
    PUSH DE
    RST $28
    POP DE
    CALL CheckPage
    CheckRange:
    JP C,IllegalFunctionCall
    LD E,A
    DEC HL
    RST $10
    JR Z,Store
    GetActivePage:
    PUSH DE
    RST $08
    .byte ','
    RST $28
    POP DE
    CALL CheckPage
    JR C,CheckRange
    LD D,A
    Store:
    LD [DisplayPage],DE
    PUSH HL
    CALL WaitCommand
    CALL SetPage
    POP HL
    RET
.endproc

.if MODEL >= MODEL_FSA1WX

;; Runs `SET SCROLL X,Y,M,P`: moves the picture over the screen, X by registers 26 and 27, and Y by register 23. M not 0
;; hides the 8 pixels at the left, and P not 0 makes two pages one picture. What is left out stays.
;; In: HL = the text at A
.proc SetScrollStatement
    CP ','
    JR Z,GetY
    CALL EvaluateInteger
    LD A,D
    CP (511 >> 8) + 1
    JP NC,IllegalFunctionCall

    ; Register 26 gets X in steps of 8 pixels, rounded up, and register 27 how many pixels less it is.
    LD B,E
    DEC DE
    RR D
    RR E
    SRL E
    SRL E
    INC E
    LD A,E
    AND %111111
    LD E,A
    LD A,B
    NEG
    AND %111
    LD D,A
    LD [VdpRegister25 + 1],DE
    LD A,[HL]
    CP ','
    JR NZ,WriteRegisters
    GetY:
    RST $10
    CP ','
    JR Z,GetMask
    RST $28
    LD [VdpRegister8 + 15],A            ; register 23
    LD A,[HL]
    CP ','
    JR NZ,WriteRegisters
    GetMask:
    RST $10
    CP ','
    JR Z,GetPages
    RST $28
    CP 1 + 1
    JP NC,IllegalFunctionCall
    AND A
    PUSH HL
    LD HL,VdpRegister25
    RES 1,[HL]
    JR Z,MaskSet
    SET 1,[HL]
    MaskSet:
    POP HL
    LD A,[HL]
    CP ','
    JR NZ,WriteRegisters
    GetPages:
    RST $10
    RST $28
    CP 1 + 1
    JP NC,IllegalFunctionCall
    AND A
    PUSH HL
    LD HL,VdpRegister25
    RES 0,[HL]
    JR Z,PagesSet
    SET 0,[HL]
    PagesSet:
    POP HL
    WriteRegisters:
    JP WriteAllRegisters
.endproc
.endif

;; Runs `WIDTH`.
;; In: E = the width, zero = set for 0
.proc WidthStatement
    JP Z,IllegalFunctionCall
    LD A,[TextMode]
    AND A
    LD A,E
    JR Z,CheckLargest
    CP 32 + 1
    JP NC,IllegalFunctionCall
    CheckLargest:
    CP 40 + 1
    JR C,Change
    CP 80 + 1
    JP NC,IllegalFunctionCall
    Change:
    LD A,[LineLength]
    CP E
    RET Z
    LD A,CHAR_CLEAR_SCREEN
    RST $18
.endproc

;; Sets the width of the lines, and clears the screen.
;; In: E = the width
.proc SetWidth
    LD A,E
    LD [LineLength],A
    CALL SetLastCommaColumn
    LD A,[TextMode]
    DEC A
    LD A,E
    JR NZ,Screen0                       ; not screen 1
    LD [LineLength32],A
    LD A,CHAR_CLEAR_SCREEN
    RST $18
    RET

    ; Between 40 or less and more, screen 0's mode changes.
    Screen0:
    LD C,40 + 1
    LD A,[LineLength40]
    CP C
    LD A,E
    LD [LineLength40],A
    PUSH AF
    LD A,CHAR_CLEAR_SCREEN
    RST $18
    POP AF
    JR C,WasNarrow
    CP C
    RET NC
    LD C,A
    WasNarrow:
    CP C
    RET C
    PUSH AF
    PUSH HL
    XOR A
    CALL ChangeScreenMode
    POP HL
    POP AF
    LD E,A
    ;; Sets where <LastCommaColumn> is for a width: `PRINT`'s commas go to a new line from there on.
    ;; In: A, E = the width
    ;; Keeps: BC, DE, HL
    SetLastCommaColumn:
    SUB 14
    JR NC,SetLastCommaColumn
    ADD A,2*14
    CPL
    INC A
    ADD A,E
    LD [LastCommaColumn],A
    RET
.endproc

;; Runs `COLOR SPRITE(N)=` a color, and `COLOR SPRITE$(N)=` a string with the color of each line.
;; In: HL = the text at `SPRITE`
.proc ColorSpriteStatement
    CALL CheckNewScreen
    JP C,IllegalFunctionCall
    RST $10
    CP '$'
    JR Z,String
    LD A,31
    CALL EvaluateInParentheses
    PUSH HL
    CALL SpriteColorsAddress
    EX [SP],HL
    RST $08
    .byte TOKEN_EQUAL
    RST $28
    AND A
    JP M,IllegalFunctionCall
    LD BC,16
    EX [SP],HL
    CALL FillVram
    POP HL
    RET
    String:
    RST $08
    .byte '$'
    LD A,31
    CALL EvaluateInParentheses
    PUSH HL
    CALL SpriteColorsAddress
    EX [SP],HL
    RST $08
    .byte TOKEN_EQUAL
    CALL EvaluateExpression
    PUSH HL
    CALL FreeStringOperand
    LD A,[HL]
    CP 16 + 1
    JR C,HaveLength
    LD A,16
    HaveLength:
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    EX [SP],HL
    AND A
    LD B,A
    EX DE,HL
    CALL NZ,WriteVideoBytes
    POP HL
    RET
.endproc

;; Runs `PUT SPRITE` for the new kind of sprites, whose lines have colors of their own.
;;
;; The sprites after it whose colors have bit 6 set for a line move along: the chip draws them together.
;; In: HL = the text at `SPRITE`
;; Errors: a number out of its range: illegal function call
.proc PutSpriteStatement
    RST $10
    RST $28
    CP 31 + 1
    JP NC,IllegalFunctionCall
    LD [SpriteNumber],A
    PUSH HL
    PUSH AF

    ; The sprite's 16 lines' colors.
    CALL SpriteColorsAddress
    LD [LineWork],HL
    LD DE,SpriteColors
    LD B,16
    CALL ReadVideoBytes

    ; The place, pattern and a byte that isn't used: 4 bytes a sprite. As many bytes are read as there are sprites from
    ; this one on, which is less than they have.
    POP AF
    PUSH AF
    CALL SpriteAddress
    LD [SpriteVideoAddress],HL
    POP AF
    LD B,A
    LD A,32
    SUB B
    LD B,A
    LD [SpritesFromHere],A
    LD DE,SpritePlaces
    PUSH DE
    CALL ReadVideoBytes
    POP HL
    EX [SP],HL
    RST $08
    .byte ','
    CP ','
    JR Z,GetColor

    ; The place: with X below 0, bit 7 of the colors puts the sprite 32 pixels to the left.
    CALL ReadFirstPoint
    EX [SP],HL
    LD [HL],E
    INC HL
    LD A,B
    ADD A,A
    LD A,C
    LD C,0
    JR NC,HaveX
    ADD A,32
    LD C,$80
    HaveX:
    LD [HL],A
    PUSH HL
    LD HL,SpriteColors
    LD B,16
    NextLine:
    LD A,[HL]
    AND $7F
    OR C
    LD [HL],A
    INC HL
    DJNZ NextLine
    CALL WriteSpriteColors
    POP HL
    INC HL
    EX [SP],HL
    DEC HL
    RST $10
    POP BC
    JR Z,WritePlaces
    PUSH BC
    GetColor:
    RST $08
    .byte ','
    CP ','
    JR Z,GetPattern
    RST $28
    AND A
    JP M,IllegalFunctionCall
    PUSH HL
    LD HL,SpriteColors
    LD C,A
    LD B,16
    NextLineColor:
    LD A,[HL]
    AND $80
    OR C
    LD [HL],A
    INC HL
    DJNZ NextLineColor
    CALL WriteSpriteColors
    POP HL
    DEC HL
    RST $10
    POP BC
    JR Z,WritePlaces
    PUSH BC
    GetPattern:
    RST $08
    .byte ','
    RST $28
    CALL SpriteSize
    LD A,E
    JR NC,StorePattern
    CP 63 + 1                           ; patterns of 16 by 16 pixels are 4 of the small ones
    JP NC,IllegalFunctionCall
    ADD A,A
    ADD A,A
    StorePattern:
    EX [SP],HL
    LD [HL],A
    LD B,H
    LD C,L
    POP HL
    WritePlaces:
    PUSH HL

    ; Look for sprites that are joined to this one.
    LD A,[SpriteNumber]
    SUB 31
    JR Z,Write
    LD HL,[LineWork]
    LD A,[SpritesFromHere]
    LD B,A
    NextSprite:
    LD DE,16
    ADD HL,DE
    PUSH HL
    PUSH BC
    LD DE,SpriteColors
    LD B,16
    CALL ReadVideoBytes
    CALL CheckJoined
    POP BC
    POP HL
    JR Z,HaveCount
    DJNZ NextSprite
    HaveCount:
    LD A,[SpritesFromHere]
    SUB B
    JR Z,Write
    LD B,A
    LD HL,SpritePlaces + 4
    LD DE,[SpritePlaces]
    NextPlace:
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    INC HL
    INC HL
    DJNZ NextPlace
    ;; In: A = the sprites that move along
    Write:
    INC A
    ADD A,A
    ADD A,A
    LD B,A
    LD HL,SpritePlaces
    LD DE,[SpriteVideoAddress]
    CALL WriteVideoBytes
    POP HL
    RET
.endproc

;; Writes the colors of the lines of the sprite in <PutSpriteStatement>.
.proc WriteSpriteColors
    LD HL,SpriteColors
    LD DE,[LineWork]
    LD B,16
    CALL WriteVideoBytes
    RET
.endproc

;; Checks if a sprite's colors join it to the one before.
;; In: SpriteColors = the colors
;; Out: zero = clear if they do
;; Keeps: C, DE
.proc CheckJoined
    LD HL,SpriteColors
    LD B,16
    NextLine:
    LD A,[HL]
    AND $40
    RET NZ
    INC HL
    DJNZ NextLine
    XOR A
    RET
.endproc

;; Runs `PUT KANJI`.
;; In: HL = the text at the word's last character, B = 1 for `PUT`
;; Errors: `GET KANJI`: syntax error; a screen that isn't a bitmap: illegal function call
.proc PutKanjiStatement
    DEC B
    JP M,SyntaxError
    LD A,[ScreenMode]
    CP 5
    JP C,IllegalFunctionCall
    RST $10
    CP ','
    CALL NZ,ReadFirstPoint
    RST $08
    .byte ','
    CALL EvaluateInteger
    PUSH DE
    CALL EvaluateDrawColor
    CALL EvaluateLogicalOperation
    DEC HL
    RST $10
    CP ','
    LD A,0
    JR NZ,Draw
    RST $10
    RST $28
    CP 2 + 1
    JP NC,IllegalFunctionCall
    Draw:
    POP BC
    JP PutKanji
.endproc

;; Runs `VDP(N)=`. From 9 on, N is one more than the register's number: 8 is the status. The numbers up to 32 that have
;; no register are errors: a V9958 has 25 to 27 too.
;; In: HL = the text at "("
.proc VdpStatement
    LD A,47
    CALL EvaluateInParentheses
    CP 8
    JR C,GetValue
    JP Z,IllegalFunctionCall
    DEC E
    DEC A
    .if MODEL < MODEL_FSA1WX
    CP 23 + 1
    JR C,GetValue
    CP 32
    .else
    CP 24
    JR C,GetValue
    JP Z,IllegalFunctionCall
    CP 27 + 1
    JR C,GetValue
    CP 31 + 1
    .endif
    JP C,IllegalFunctionCall
    GetValue:
    PUSH DE
    RST $08
    .byte TOKEN_EQUAL
    RST $28
    POP BC
    JP ScreenStatement::WriteRegister
.endproc

;; Gets `VDP(N)`: what was written to a register or, below 0 and for 8, a status register.
;; In: HL = the text at `VDP`
;; Out: HL = the text after it; the number is in the <Accumulator>
.proc VdpFunction
    RST $10
    RST $08
    .byte '('
    CALL EvaluateInteger
    RST $08
    .byte ')'
    PUSH HL
    LD A,D
    RLCA
    JR C,Status
    AND A
    JR NZ,CheckRange
    LD A,E
    .if MODEL < MODEL_FSA1WX
    CP 24 + 1
    .else
    CP 28 + 1
    .endif
    CheckRange:
    JP NC,IllegalFunctionCall
    CP 9
    JR NC,NewRegister
    LD HL,VdpRegister0
    JR ReadValue
    NewRegister:
    .if MODEL >= MODEL_FSA1WX
    CP 25
    JR Z,CheckRange
    LD HL,VdpRegister25 - 26
    JR NC,ReadValue
    .endif
    LD HL,VdpRegister8 - 9
    ReadValue:
    ADD HL,DE                           ; 8 is <VdpStatus>, after register 7
    LD A,[HL]
    ReturnValue:
    CALL ReturnByte
    POP HL
    RET
    Status:
    EX DE,HL
    CALL NegateHl
    EX DE,HL
    LD HL,9
    RST $20
    JP C,IllegalFunctionCall
    LD A,E
    CALL ReadVdpStatus
    JR ReturnValue
.endproc

;; Runs `BASE(N)=` for screens 0 to 3, and shows the change if the screen is on.
;; In: HL = the text at "("
.proc BaseStatement
    LD A,19
    CALL EvaluateInParentheses
    LD D,0
    PUSH DE
    RST $08
    .byte TOKEN_EQUAL
    CALL EvaluateInteger
    CP '@'
    JP NC,IllegalFunctionCall
    EX [SP],HL
    PUSH HL
    LD C,E
    LD B,D

    ; The address may not have bits that the chip's register leaves out.
    POP HL
    LD A,L
    PUSH AF
    ADD HL,HL
    EX DE,HL
    LD HL,BaseMasks
    ADD HL,DE
    LD A,C
    AND [HL]
    JR NZ,Check
    INC HL
    LD A,B
    AND [HL]
    Check:
    JP NZ,IllegalFunctionCall
    LD HL,Screen0Names
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B

    ; E = the mode, a fifth of N.
    POP AF
    LD E,$FF
    NextMode:
    INC E
    SUB 5
    JR NC,NextMode
    LD A,[ScreenMode]
    CP E
    CALL Z,SetMode
    POP HL
    RET
    ;; In: A = the mode, 0 to 3
    SetMode:
    DEC A
    JP M,SetScreen0
    JP Z,SetScreen1
    DEC A
    JP Z,SetScreen2
    JP SetScreen3
.endproc

;; The bits that must be 0 in an address, for each table of the screens 0 to 3: the names, colors, patterns, sprites'
;; attributes and sprites' patterns.
BaseMasks:
    .word $03FF,$003F,$07FF,$007F,$07FF
    .word $03FF,$003F,$07FF,$007F,$07FF
    .word $03FF,$1FFF,$1FFF,$007F,$07FF
    .word $03FF,$003F,$07FF,$007F,$07FF

;; Gets `BASE(N)`: a table's address in the video RAM, five for each screen.
;; In: HL = the text at `BASE`
;; Out: HL = the text after it; the number is in the <Accumulator>
.proc BaseFunction
    RST $10
    .if MODEL < MODEL_FSA1WX
    LD A,44
    CALL EvaluateInParentheses
    .else
    LD A,64
    CALL EvaluateInParentheses
    CP 45
    JR C,CheckOld
    CP 50
    JP C,IllegalFunctionCall

    ; Screens 10 to 12, from 50 on, have screen 8's.
    NextScreen:
    SUB 5
    CP 45
    JR NC,NextScreen
    CheckOld:
    .endif
    CP 20
    JR NC,NewScreens
    PUSH HL

    ; With more than 40 characters to a line, screen 0's patterns are at $1000, whatever the work area has.
    FromWorkArea:
    CP 2
    JR NZ,ReadAddress
    LD A,[LineLength]
    CP 40 + 1
    JR C,ReadAddress
    LD HL,$1000
    JR ReturnAddress
    ReadAddress:
    LD HL,Screen0Names
    LD D,0
    ADD HL,DE
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ReturnAddress:
    CALL UnsignedToSingle
    POP HL
    RET
    NewScreens:
    PUSH HL

    ; Screen 4 has screen 2's tables, but for the sprites' attributes.
    SUB 25
    JR NC,BitmapScreens
    ADD A,25 - 10
    LD E,A
    CP 13
    JR NZ,FromWorkArea
    LD HL,[Screen4Attributes]
    JR ReturnAddress
    BitmapScreens:
    LD D,0
    LD E,A
    LD HL,BitmapBases
    ADD HL,DE
    LD H,[HL]
    LD L,D
    JR ReturnAddress
.endproc

;; Where the sprites' attributes are on screen 4.
Screen4Attributes:
    .word $1E00

;; The high bytes for the screens 5 to 8, as <BaseMasks> has them.
BitmapBases:
    .byte $00,$00,$00,$76,$78
    .byte $00,$00,$00,$76,$78
    .byte $00,$00,$00,$FA,$F0
    .byte $00,$00,$00,$FA,$F0

;; Runs `VPOKE`.
;; In: HL = the text
;; Out: HL = the text after it
.proc VpokeStatement
    CALL EvaluateAddress
    PUSH DE
    RST $08
    .byte ','
    RST $28
    EX [SP],HL
    CALL WriteVram

    ; Put the chip's address back at the start of the active page.
    LD HL,0
    CALL ReadVram
    POP HL
    RET
.endproc

;; Gets `VPEEK`: a byte of the video RAM.
;; In: Accumulator = the address
;; Out: Accumulator = the byte
.proc VpeekFunction
    CALL NumberToAddress
    CALL ReadVram
    PUSH AF
    LD HL,0
    CALL ReadVram
    POP AF
    JP ReturnByte
.endproc

;; Evaluates a number in parentheses.
;; In: A = the greatest it may be, HL = the text at "("
;; Out: A, E = the number, HL = the text after it
;; Errors: it is greater: illegal function call
.proc EvaluateInParentheses
    PUSH AF
    RST $08
    .byte '('
    RST $28
    POP AF
    CP E
    JP C,IllegalFunctionCall
    RST $08
    .byte ')'
    LD A,E
    RET
.endproc

;; Checks the type of the number in the <Accumulator>, as the main ROM's restart does. Only <ConvertToInteger> uses it.
;; Out: negative = set for an integer, zero = set for a string, carry = clear for a double
;; Keeps: BC, DE, HL
.proc CheckType
    LD A,[ValueType]
    CP 8
    JR NC,Double
    SUB 3
    OR A
    SCF
    RET
    Double:
    SUB 3
    OR A
    RET
.endproc

;; Makes the number in the <Accumulator> an integer. Nothing here calls this.
;; Out: HL = the integer
.proc ConvertToInteger
    CALL CheckType
    LD HL,[Accumulator + 2]
    RET M
    JP Z,TypeMismatchError
    JP FloatToInteger
.endproc
