; retrocore: style=strict

;; A LOGO WHEN THE COMPUTER STARTS
;;
;; This draws the letters MSX and slides them in from both sides of the screen, in SCREEN 6 of the V9958, in the color
;; that `SET TITLE` left. It takes the rest of a page in another ROM that has room for it, and uses nothing of that:
;;
;; - The FS-A1WX's is at $7A00 in the <KanjiDriver.asm>, in slot 3-1. The sub ROM calls $7A00 in slot 0 at the start,
;;   where BASIC is, so this one probably never shows.
;; - The FS-A1ST's is at $7900 in the <FmMusic.asm>, in slot 0-2, and the sub ROM calls it there. In it each line of
;;   the logo has a speed of its own.

;; The lines that slide in.
LOGO_LINES = 85

.if MODEL = MODEL_FSA1WX
;; Draws the logo and slides it in.
.proc ShowLogo
    DI
    CALL DrawLogo
    CALL SlideIn
    EI
    RET
.endproc

;; Slides the logo in, with the even lines from one side and the odd ones from the other: 45 moves that get
;; smaller, from 9 steps to 1, and five more in place. A step is two dots of SCREEN 6. Interrupts stay off.
.proc SlideIn
    ; First everything is out of sight.
    LD HL,255
    CALL GetScroll
    LD E,H
    LD D,$1A                            ; the video chip's register 26
    CALL WriteVdpRegister
    LD E,L
    LD D,$1B                            ; register 27
    CALL WriteVdpRegister
    CALL WaitForPicture

    ; The picture is shown now.
    LD DE,$0163                         ; register 1
    CALL WriteVdpRegister
    LD HL,5 * (9 + 8 + 7 + 6 + 5 + 4 + 3 + 2 + 1) ; the way to go
    LD DE,-10 & $FFFF
    Slower:
    INC DE
    LD B,5
    NextRound:
    PUSH BC
    PUSH DE
    CALL ShowStep
    POP DE
    POP BC
    ADD HL,DE
    DJNZ NextRound
    LD A,E
    OR A
    JR NZ,Slower

    ; Without the wider scrolling and its mask, page 0 stays.
    LD DE,$1900                         ; register 25
    CALL WriteVdpRegister
    LD DE,$021F                         ; register 2
    CALL WriteVdpRegister
    RET
.endproc

;; Shows the logo for a step, some way off its place, from the next picture on.
;; In:    HL = the steps still to go
;; Keeps: HL
.proc ShowStep
    PUSH HL
    CALL WaitForPicture

    ; Every other line is HL steps to one side, and those between as many to the other, as the scrolling goes round
    ; after 512.
    XOR A
    SUB L
    LD E,A
    LD A,2
    SBC A,H
    LD D,A
    CALL GetScroll
    EX DE,HL
    CALL GetScroll

    ; Each time around the loop, the video chip gets the scrolling for the next line when the beam reaches the two
    ; sprites that overlap at the right edge: bit 5 of status register 0.
    LD BC,LOGO_LINES * $100 + VdpIndirect
    NextLine:
    LD A,$1A                            ; register 26, and then 27
    OUT [VdpControl],A
    LD A,$91                            ; register 17
    OUT [VdpControl],A
    EX DE,HL
    IN A,[VdpControl]
    WaitForSprites:
    IN A,[VdpControl]
    AND $20
    JP Z,WaitForSprites
    OUT [C],H
    OUT [C],L
    DJNZ NextLine
    POP HL
    LD DE,$1A00                         ; register 26
    CALL WriteVdpRegister
    LD DE,$1B00                         ; register 27
    CALL WriteVdpRegister
    RET
.endproc

.else
;; Draws the logo and slides it in, with the R800 so that all of it is fast enough. The Z80 runs again afterwards.
.proc ShowLogo
    CALL UseR800
    DI
    CALL DrawLogo
    CALL SlideIn
    CALL UseZ80
    RET
.endproc

;; Turns the R800 on, with its programs in ROM.
.proc UseR800
    LD A,1
    JR UseZ80::ChangeCpu
.endproc

;; Turns the Z80 on.
.proc UseZ80
    XOR A
    ChangeCpu:
    CALL Bios::ChangeCpu
    RET
.endproc

;; Slides the logo in within 21 rounds, with the even lines from one side and the odd ones from the other. Each line
;; has its own speed, from <LineSpeeds>, and stops when it is in place. The slowest ones, with a speed of 12, aren't
;; there yet after the last round, and jump the rest. Interrupts stay off.
.proc SlideIn
    ; First everything is out of sight: all lines are 255 steps away.
    LD HL,255
    LD [LineBuffer],HL
    LD HL,LineBuffer
    LD DE,LineBuffer + 2
    LD BC,(LOGO_LINES - 1) * 2
    LDIR
    LD HL,255
    CALL GetScroll
    LD E,H
    LD D,$1A                            ; the video chip's register 26
    CALL WriteVdpRegister
    LD E,L
    LD D,$1B                            ; register 27
    CALL WriteVdpRegister
    CALL WaitForPicture

    ; The picture is shown now.
    LD DE,$0163                         ; register 1
    CALL WriteVdpRegister
    LD B,21
    NextRound:
    PUSH BC
    CALL ShowStep

    ; The even lines go from 255 down to 0, and the odd ones up to 512, which is 0 again.
    LD IX,LineBuffer
    LD IY,LineSpeeds
    LD B,(LOGO_LINES + 1) / 2
    LD D,0
    NextLines:
    LD L,[IX]
    LD H,[IX + 1]
    LD E,[IY]
    OR A
    SBC HL,DE
    JR NC,HaveEven
    LD HL,0
    HaveEven:
    LD [IX],L
    LD [IX + 1],H
    INC IX
    INC IX
    INC IY
    LD L,[IX]
    LD H,[IX + 1]
    LD E,[IY]
    ADD HL,DE
    LD A,H
    CP >512
    JR C,HaveOdd
    LD HL,512
    HaveOdd:
    LD [IX],L
    LD [IX + 1],H
    INC IX
    INC IX
    INC IY
    DJNZ NextLines
    POP BC
    DJNZ NextRound

    ; Without the wider scrolling and its mask, page 0 stays.
    LD DE,$1900                         ; register 25
    CALL WriteVdpRegister
    LD DE,$021F                         ; register 2
    CALL WriteVdpRegister
    RET
.endproc

;; How far each line moves at a time, in steps, for <LOGO_LINES> lines and one that isn't shown. A step is two dots of
;; SCREEN 6.
LineSpeeds:
    .byte 19, 13,  21, 18,  20, 14,  16, 23,  19, 17,  21, 17
    .byte 14, 13,  17, 21,  12, 17,  19, 17,  21, 21,  18, 12
    .byte 15, 16,  14, 14,  21, 13,  15, 17,  17, 17,  23, 20
    .byte 13, 13,  12, 12,  13, 16,  21, 18,  23, 16,  14, 23
    .byte 17, 12,  18, 19,  23, 14,  22, 20,  20, 14,  20, 21
    .byte 14, 14,  19, 15,  17, 19,  19, 15,  23, 21,  13, 21
    .byte 15, 23,  12, 13,  22, 12,  17, 14,  18, 20,  13, 17
    .byte 23, 13

;; Shows the logo once, line by line as the screen is drawn, each line as far off its place as <LineBuffer> has it.
.proc ShowStep
    LD HL,LineBuffer
    LD BC,LOGO_LINES * $100 + VdpIndirect
    NextLine:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL

    ; This works out registers 26 and 27: D counts 8 steps each, and E the steps to go back from there.
    DEC DE
    LD A,E
    SRL D
    RRA
    RRCA
    RRCA
    INC A
    AND $3F
    LD D,A
    INC E
    LD A,E
    NEG
    AND 7
    LD E,A

    ; The video chip gets them when the beam reaches the two sprites that overlap at the right edge: bit 5 of status
    ; register 0.
    LD A,$1A                            ; register 26, and then 27
    OUT [VdpControl],A
    LD A,$91                            ; register 17
    OUT [VdpControl],A
    IN A,[VdpControl]
    WaitForSprites:
    IN A,[VdpControl]
    AND $20
    JP Z,WaitForSprites
    OUT [C],D
    OUT [C],E
    DJNZ NextLine
    LD DE,$1A00                         ; register 26
    CALL WriteVdpRegister
    LD DE,$1B00                         ; register 27
    CALL WriteVdpRegister
    RET
.endproc
.endif

;; Waits until the next picture starts.
;; Out:   A = $8F
;; Keeps: BC, DE, HL
.proc WaitForPicture
    LD A,2
    OUT [VdpControl],A
    LD A,$8F                            ; register 15: read status register 2
    OUT [VdpControl],A
    WaitForBlank:
    IN A,[VdpControl]
    AND $40
    JR Z,WaitForBlank
    WaitForEnd:
    IN A,[VdpControl]
    AND $40
    JR NZ,WaitForEnd
    XOR A
    OUT [VdpControl],A
    LD A,$8F
    OUT [VdpControl],A
    RET
.endproc

.if MODEL = MODEL_FSA1WX
;; Works out the video chip's registers to scroll some way.
;; In:    HL = the steps, from 0 to 512
;; Out:   H = register 26, which counts 8 steps each, L = register 27, the steps to go back from there
;; Keeps: BC, DE
.proc GetScroll
    DEC HL
    LD A,L
    SRL H
    RRA
    RRCA
    RRCA
    INC A
    AND $3F
    LD H,A
    INC L
    LD A,L
    NEG
    AND 7
    LD L,A
    RET
.endproc
.else
;; Does nothing: <SlideIn> still calls it, as the FS-A1WX's does, but what it writes then hardly matters, as each
;; line gets its own scrolling before the beam comes to the letters.
;; Keeps: AF, BC, DE, HL
.proc GetScroll
    RET
.endproc
.endif

;; Sprites in the color of the border, three below each other at either edge of the screen, that hide the letters until
;; they have come past: Y, X, the pattern and a 0. Those at the right are there twice, so that they overlap, which
;; <ShowStep> waits for in each line. Y = 216 ends them.
LogoSprites:
    .byte 28, 232, 0, 0
    .byte 28, 232, 0, 0
    .byte 60, 232, 0, 0
    .byte 60, 232, 0, 0
    .byte 92, 232, 0, 0
    .byte 92, 232, 0, 0
    .byte 28, 0, 4, 0
    .byte 60, 0, 4, 0
    .byte 92, 0, 4, 0
    .byte 216, 0, 0, 0

;; Sets the video chip up, and draws the logo in page 0 of SCREEN 6, with nothing in page 1.
.proc DrawLogo
    CALL WaitForPicture
    LD DE,$0123                         ; register 1: the screen is off
    CALL WriteVdpRegister
    CALL SetLogoRegisters

    ; Both pages are filled with color 1.
    LD A,$55
    LD HL,0
    LD C,L
    LD B,L
    CALL FillVram
    CALL SetLogoPalette

    ; The border has color 1 for both dots, too.
    LD DE,$0705                         ; register 7
    CALL WriteVdpRegister

    ; The sprites' patterns: number 0 is 16 dots wide, and number 4 is 12. They are shown twice as large.
    LD HL,$7800
    LD BC,48
    LD A,$FF
    CALL FillVram
    LD HL,$7830
    LD BC,16
    LD A,$F0
    CALL FillVram

    ; Their colors, for each line, and their places.
    LD HL,$7400
    LD A,5
    LD BC,$0200
    CALL FillVram
    LD HL,LogoSprites
    LD DE,$7600
    LD BC,40
    CALL CopyToVram
    LD DE,$1903                         ; register 25: scrolling over both pages, and the first 16 dots hidden
    CALL WriteVdpRegister
    LD DE,$023F                         ; register 2: page 1
    CALL WriteVdpRegister

    ; The parts of the video chip's drawing commands that don't change: registers 45, 42, 43 and 39.
    LD DE,$2D00
    CALL WriteVdpRegister
    LD D,$2A
    CALL WriteVdpRegister
    INC D
    CALL WriteVdpRegister
    LD D,$27
    CALL WriteVdpRegister
    LD E,$20                            ; the first line
    LD HL,LogoRuns
    EXX
    LD HL,LogoEdges
    EXX

    ; A row of the picture is runs of colors 0 and 3 in turn. HL' has a bit for each run that is set if the dot
    ; before the next run is grey, color 2, to make the edge smooth.
    NextRow:
    LD A,3
    PUSH AF
    LD BC,45                            ; the first dot
    LD D,$26                            ; register 38
    CALL WriteVdpRegister
    EXX
    LD B,8
    LD C,[HL]
    INC HL
    EXX
    NextRun:
    CALL SetColumn
    LD A,[HL]
    INC HL
    CP $FE
    JR Z,EndOfRow
    PUSH HL
    PUSH BC
    LD BC,422                           ; a run of $FF is all of the row
    JR NC,HaveLength
    LD B,0
    LD C,A
    HaveLength:
    CALL SetLength
    POP HL
    ADD HL,BC
    LD C,L
    LD B,H
    POP HL
    POP AF
    XOR 3
    CALL SetDrawingColor
    PUSH AF
    CALL DrawRun
    EXX
    SLA C
    DJNZ PutEdge
    LD B,8
    LD C,[HL]
    INC HL
    PutEdge:
    EXX
    JR NC,NextRun
    DEC BC
    CALL SetColumn
    INC BC
    LD A,2
    CALL SetDrawingColor
    CALL DrawDot
    JR NextRun
    EndOfRow:
    INC E
    POP AF
    LD A,[HL]
    CP $FE
    JR NZ,NextRow
    RET
.endproc

;; Writes a register of the video chip.
;; In:    D = the register, E = the value
;; Keeps: AF, BC, DE, HL
.proc WriteVdpRegister
    PUSH AF
    LD A,E
    OUT [VdpControl],A
    LD A,D
    OR $80
    OUT [VdpControl],A
    POP AF
    RET
.endproc

;; Waits until the video chip has done a drawing command.
;; Out:   carry = clear
;; Keeps: BC, DE, HL
.proc WaitForDrawing
    LD A,2
    CALL ReadVdpStatus
    RRCA
    JR C,WaitForDrawing
    RLCA
    RET
.endproc

;; Reads a status register of the video chip.
;; In:    A = the register
;; Out:   A = its value
;; Keeps: BC, DE, HL
.proc ReadVdpStatus
    OUT [VdpControl],A
    LD A,$8F                            ; register 15
    OUT [VdpControl],A
    PUSH HL                             ; some time for it
    POP HL
    IN A,[VdpControl]
    PUSH AF
    XOR A
    OUT [VdpControl],A
    LD A,$8F
    OUT [VdpControl],A
    POP AF
    RET
.endproc

;; Fills video RAM.
;; In:    A = the byte, HL = the address, in the first 64K, BC = the length, or 0 for 64K
;; Keeps: A, DE, HL
.proc FillVram
    PUSH AF
    CALL SetVramAddress
    LD A,C
    OR A
    JR Z,HaveCount
    INC B
    HaveCount:
    POP AF
    NextByte:
    OUT [VdpData],A
    DEC C
    JP NZ,NextByte
    DJNZ NextByte
    RET
.endproc

;; Copies to video RAM.
;; In:    HL = the address of the bytes, DE = the address in video RAM, in the first 64K, BC = the length
.proc CopyToVram
    EX DE,HL
    CALL SetVramAddress
    EX DE,HL
    LD A,C
    OR A
    LD A,B
    LD B,C
    LD C,VdpData
    JR Z,NextPart
    INC A
    NextPart:
    OTIR
    DEC A
    JR NZ,NextPart
    EX DE,HL
    RET
.endproc

;; Gets the video chip ready for writing to video RAM.
;; In:    HL = the address, in the first 64K
;; Keeps: BC, DE, HL
.proc SetVramAddress
    LD A,H
    AND $3F
    OR $40
    EX AF,AF'
    LD A,H
    AND $C0
    RLCA
    RLCA
    OUT [VdpControl],A
    LD A,$8E                            ; register 14
    OUT [VdpControl],A
    LD A,L
    OUT [VdpControl],A
    EX AF,AF'
    OUT [VdpControl],A
    EX [SP],HL
    EX [SP],HL
    RET
.endproc

; retrocore: ignore=keeps:AF|E -- WriteLast takes back the E that WriteWord saved, and WriteVdpRegister keeps AF
;; Sets the length for a drawing command, registers 40 and 41.
;; In:    BC = the length
;; Out:   D = $28
;; Keeps: AF, BC, E, HL
.proc SetLength
    LD D,$28
    JR SetColumn::WriteWord
.endproc

; retrocore: ignore=keeps:AF|E -- WriteLast takes back the E that WriteWord saved, and WriteVdpRegister keeps AF
;; Sets the first dot for a drawing command, registers 36 and 37.
;; In:    BC = the dot
;; Out:   D = $24
;; Keeps: AF, BC, E, HL
.proc SetColumn
    LD D,$24
    WriteWord:
    PUSH DE
    LD E,C
    CALL WriteVdpRegister
    LD E,B
    INC D
    JR SetDrawingColor::WriteLast
.endproc

;; Sets the color for a drawing command, register 44.
;; In:    A = the color
;; Keeps: AF, BC, DE, HL
.proc SetDrawingColor
    PUSH DE
    LD E,A
    LD D,$2C
    WriteLast:
    CALL WriteVdpRegister
    POP DE
    RET
.endproc

;; Draws a line to the right, and waits until it is done.
;; Keeps: BC, DE, HL
.proc DrawRun
    PUSH DE
    LD E,$70                            ; the command LINE
    StartCommand:
    LD D,$2E                            ; register 46
    CALL WriteVdpRegister
    CALL WaitForDrawing
    POP DE
    RET
.endproc

;; Draws a dot, and waits until it is done.
;; Keeps: BC, DE, HL
.proc DrawDot
    PUSH DE
    LD E,$50                            ; the command PSET
    JR DrawRun::StartCommand
.endproc

;; Sets colors 0 to 3, the first two for the color of the title in the clock chip's memory.
.proc SetLogoPalette
    LD A,$0D                            ; the clock chip's mode register
    OUT [ClockRegister],A
    IN A,[ClockData]
    AND $0C
    OR 2                                ; block 2
    OUT [ClockData],A
    LD A,$0B                            ; the color of the title
    OUT [ClockRegister],A
    IN A,[ClockData]
    RLCA
    RLCA
    AND $0C
    LD C,A
    LD B,0
    LD HL,TitleColors
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD DE,$1000                         ; register 16: color 0 is first
    CALL WriteVdpRegister
    CALL WritePaletteColor
    POP HL
    CALL WritePaletteColor
    LD HL,$0444                         ; grey
    CALL WritePaletteColor
    LD HL,$0777                         ; white
.endproc

;; Writes the next color of the palette.
;; In:    L = red in the high half, and blue in the low one, H = green
;; Keeps: AF, BC, DE, HL
.proc WritePaletteColor
    PUSH BC
    LD C,VdpPalette
    OUT [C],L
    EX [SP],HL
    EX [SP],HL
    OUT [C],H
    POP BC
    RET
.endproc

;; Sets the video chip up for SCREEN 6 and sprites.
.proc SetLogoRegisters
    LD B,8
    LD HL,LogoRegisters
    NextRegister:
    LD D,[HL]
    INC HL
    LD E,[HL]
    INC HL
    CALL WriteVdpRegister
    DJNZ NextRegister
    RET
.endproc

;; Registers of the video chip and their values.
LogoRegisters:
    .byte $00, $08
    .byte $01, $23
    .byte $08, $28
    .byte $09, $00
    .byte $02, $1F
    .byte $05, $EF
    .byte $0B, $00
    .byte $06, $0F

;; Color 1, behind all, and color 0, behind the letters, for each color of the title, as <WritePaletteColor> takes them.
TitleColors:
    .byte $07, $00, $00, $00
    .byte $20, $04, $27, $02
    .byte $72, $02, $56, $00
    .byte $70, $05, $70, $00

;; For each row, a byte, and one more after every 8 runs of <LogoRuns>. A bit is set for each run, from bit 7 on, that
;; ends in a grey dot.
LogoEdges:
    .byte $00,  $00,  $00,  $00,  $00,  $00,  $00,  $00
    .byte $00,  $6E, $00,  $9F, $00,  $6F, $00,  $9F, $00,  $6F, $00,  $9F, $00,  $6F, $00
    .byte $9F, $00,  $6F, $00,  $9F, $00,  $6F, $00,  $9F, $00,  $6F, $00,  $FF, $00,  $07, $00
    .byte $FC,  $07, $00,  $F7, $00,  $07, $00,  $F3, $00,  $07, $00,  $F7, $00,  $07, $00
    .byte $FF, $00,  $07, $00,  $FF, $00,  $0F, $00,  $FC,  $3C,  $FC,  $3C
    .byte $FC,  $3C,  $87, $C0,  $7B, $C0,  $87, $C0,  $7B, $C0,  $86, $C0,  $7B, $C0
    .byte $86, $C0,  $7A, $C0,  $86, $C0,  $78, $C0,  $86, $90,  $7A, $F0,  $86, $F0,  $7F, $C0
    .byte $83, $C0,  $7F, $C0,  $D7, $C0,  $2F, $C0,  $D7, $C0,  $2F, $C0,  $D7, $C0,  $2F, $C0
    .byte $D7, $C0,  $2F, $C0,  $D7, $C0,  $2F, $C0,  $D7, $C0,  $2F, $C0,  $D5, $80,  $00
    .byte $00,  $00,  $00,  $00,  $00,  $00,  $00,  $00

;; The rows of the logo, 422 dots each: how many dots have color 0, how many color 3 and so on, with $FE at the end of
;; the row. $FF is a row without letters. Another $FE ends them all.
LogoRuns:
    .byte $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE
    .byte 68, 29, 29, 28, 48, 103, 43, 40, 34, $FE
    .byte 68, 29, 28, 30, 42, 109, 41, 41, 34, $FE
    .byte 67, 31, 27, 30, 38, 115, 37, 41, 36, $FE
    .byte 67, 31, 26, 32, 34, 119, 35, 41, 37, $FE
    .byte 66, 33, 25, 32, 31, 124, 31, 41, 39, $FE
    .byte 66, 33, 24, 34, 27, 128, 29, 41, 40, $FE
    .byte 65, 35, 23, 34, 25, 132, 26, 40, 42, $FE
    .byte 65, 35, 22, 36, 23, 134, 23, 41, 43, $FE
    .byte 64, 37, 21, 36, 21, 138, 20, 40, 45, $FE
    .byte 64, 37, 20, 38, 19, 140, 17, 41, 46, $FE
    .byte 63, 39, 19, 38, 18, 143, 14, 41, 47, $FE
    .byte 63, 39, 18, 40, 16, 145, 12, 40, 49, $FE
    .byte 62, 41, 17, 40, 15, 148, 8, 41, 50, $FE
    .byte 62, 42, 15, 42, 13, 150, 6, 40, 52, $FE
    .byte 61, 43, 14, 43, 12, 153, 2, 41, 53, $FE
    .byte 61, 44, 13, 44, 11, 194, 55, $FE
    .byte 60, 45, 12, 45, 10, 38, 76, 80, 56, $FE
    .byte 60, 46, 11, 46, 9, 35, 81, 76, 58, $FE
    .byte 59, 47, 10, 47, 9, 33, 84, 74, 59, $FE
    .byte 59, 48, 9, 48, 8, 32, 87, 70, 61, $FE
    .byte 58, 49, 8, 49, 8, 33, 87, 68, 62, $FE
    .byte 58, 50, 7, 50, 7, 35, 87, 65, 63, $FE
    .byte 57, 51, 6, 51, 7, 38, 85, 62, 65, $FE
    .byte 57, 52, 5, 52, 7, 70, 54, 59, 66, $FE
    .byte 56, 53, 4, 53, 7, 75, 50, 56, 68, $FE
    .byte 56, 54, 3, 54, 7, 78, 48, 53, 69, $FE
    .byte 55, 55, 2, 55, 8, 80, 46, 50, 71, $FE
    .byte 55, 113, 8, 82, 45, 47, 72, $FE
    .byte 54, 114, 9, 84, 43, 44, 74, $FE
    .byte 54, 115, 9, 85, 43, 41, 75, $FE
    .byte 53, 116, 10, 85, 41, 42, 75, $FE
    .byte 53, 117, 11, 85, 37, 45, 74, $FE
    .byte 52, 118, 12, 85, 35, 48, 72, $FE
    .byte 52, 31, 1, 55, 1, 31, 13, 84, 32, 51, 71, $FE
    .byte 51, 32, 2, 54, 2, 30, 16, 82, 30, 54, 69, $FE
    .byte 51, 31, 3, 53, 3, 31, 18, 80, 27, 57, 68, $FE
    .byte 50, 32, 4, 52, 4, 30, 21, 78, 25, 60, 66, $FE
    .byte 50, 31, 5, 51, 5, 31, 24, 74, 24, 62, 65, $FE
    .byte 49, 32, 6, 50, 6, 30, 29, 70, 21, 66, 63, $FE
    .byte 49, 31, 7, 49, 7, 31, 60, 38, 20, 68, 62, $FE
    .byte 48, 32, 8, 48, 8, 30, 64, 34, 18, 72, 60, $FE
    .byte 48, 31, 9, 47, 9, 31, 65, 32, 17, 74, 59, $FE
    .byte 47, 32, 10, 46, 10, 30, 65, 32, 15, 78, 57, $FE
    .byte 47, 31, 11, 45, 11, 31, 64, 32, 14, 40, 1, 39, 56, $FE
    .byte 46, 32, 12, 44, 12, 30, 62, 34, 12, 41, 4, 39, 54, $FE
    .byte 46, 31, 13, 43, 13, 31, 57, 38, 11, 41, 6, 39, 53, $FE
    .byte 45, 32, 14, 42, 14, 125, 10, 40, 10, 39, 51, $FE
    .byte 45, 31, 15, 41, 15, 124, 9, 41, 12, 39, 50, $FE
    .byte 44, 32, 16, 40, 16, 123, 8, 40, 16, 39, 48, $FE
    .byte 44, 31, 17, 39, 17, 122, 7, 41, 18, 39, 47, $FE
    .byte 43, 31, 19, 37, 19, 120, 7, 40, 22, 39, 45, $FE
    .byte 43, 31, 19, 37, 19, 119, 6, 41, 24, 39, 44, $FE
    .byte 42, 31, 21, 35, 21, 117, 6, 40, 28, 39, 42, $FE
    .byte 42, 31, 21, 35, 21, 116, 6, 39, 31, 39, 41, $FE
    .byte 41, 31, 23, 33, 23, 113, 6, 40, 34, 39, 39, $FE
    .byte 41, 31, 23, 33, 23, 112, 6, 39, 37, 39, 38, $FE
    .byte 40, 31, 25, 31, 25, 109, 6, 40, 40, 39, 36, $FE
    .byte 40, 31, 25, 31, 25, 106, 8, 39, 43, 39, 35, $FE
    .byte 39, 31, 27, 29, 27, 102, 9, 40, 46, 39, 33, $FE
    .byte 39, 31, 27, 29, 27, 99, 11, 39, 49, 39, 32, $FE
    .byte 38, 31, 29, 27, 29, 95, 12, 40, 52, 39, 30, $FE
    .byte 38, 31, 29, 27, 29, 90, 15, 40, 55, 39, 29, $FE
    .byte $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE,  $FF, $FE
    .byte $FE

.if MODEL = MODEL_FSA1WX
;; Not used.
AfterLogo:
    .byte $FF, $FF
.endif
