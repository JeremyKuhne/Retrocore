; retrocore: style=strict

;; The palette: 16 colors of 3 bits each of red, green and blue. The video chip can't give it back, so a copy is in
;; video RAM.

;; Reads a color of the palette from its copy.
;; In: A = the color's number
;; Out: B = red in bits 4 to 6 and blue in bits 0 to 2, C = green
;; Keeps: HL
.proc ReadPalette
    PUSH HL
    LD D,A
    CALL PaletteAddress
    CALL SetVramRead
    EX [SP],HL                          ; the video chip needs the time
    EX [SP],HL
    IN A,[VdpData]
    LD B,A
    NOP
    NOP
    IN A,[VdpData]
    LD C,A
    POP HL
    RET
.endproc

;; Sets the palette from its copy in video RAM.
;; Keeps: HL
.proc RestorePalette
    PUSH HL
    LD D,0
    CALL PaletteAddress
    CALL SetVramRead

    ; Register 16 is the color that <VdpPalette> sets; it moves on by itself.
    LD B,D
    LD C,16
    CALL WriteVdp
    LD B,16
    NextColor:
    IN A,[VdpData]
    NOP
    OUT [VdpPalette],A
    NOP
    IN A,[VdpData]
    NOP
    OUT [VdpPalette],A
    NOP
    DJNZ NextColor
    POP HL
    RET
.endproc

;; Sets the palette's first colors, which are near the MSX's 16, and copies them to video RAM.
;; Keeps: HL
.proc InitializePalette
    PUSH HL
    LD HL,FirstPalette
    LD B,16
    LD D,0
    NextColor:
    LD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    CALL SetPalette
    INC D
    DJNZ NextColor
    POP HL
    RET
.endproc

;; The palette's first colors: for each a byte of red and blue, and a byte of green.
FirstPalette:
    .byte $00, $00, $00, $00, $11, $06, $33, $07
    .byte $17, $01, $27, $03, $51, $01, $27, $06
    .byte $71, $01, $73, $03, $61, $06, $64, $06
    .byte $11, $04, $65, $02, $55, $05, $77, $07

;; Sets a color of the palette, and its copy.
;; In: D = the color's number, A = red in bits 4 to 6 and blue in bits 0 to 2, E = green
;; Keeps: BC, DE, HL
.proc SetPalette
    PUSH BC
    PUSH HL
    LD B,D
    LD C,16
    PUSH AF
    CALL WriteVdp
    POP AF
    LD C,VdpPalette
    OUT [C],A
    PUSH AF
    POP AF
    OUT [C],E
    .if MODEL < MODEL_FSA1WX
    CALL PaletteAddress
    PUSH AF
    .else
    PUSH AF
    CALL PaletteAddress
    .endif
    CALL SetVramWrite
    EX [SP],HL
    EX [SP],HL
    POP AF
    OUT [VdpData],A
    PUSH AF
    POP AF
    LD A,E
    OUT [VdpData],A
    POP HL
    POP BC
    RET
.endproc

;; Finds a color in the palette's copy.
;; In: D = the color's number
;; Out: HL = its address in video RAM
;; Keeps: AF, BC, DE
.proc PaletteAddress
    PUSH AF
    LD A,[ScreenMode]
    LD HL,PaletteTable
.endproc

;; Finds a word in a table of addresses for each mode, and adds twice an index to it.
;;
;; It pops AF, which the caller has pushed.
;; In: A = the mode, HL = the table, whose first word is for screen 0 with at most 40 characters to a line, its second
;;   for screen 0 with more, and the others for screens 1 to 8, D = the index
;; Out: HL = the address, A = the AF on the stack
;; Keeps: BC, DE
.proc FindByMode
    PUSH BC
    INC A
    LD C,A
    LD B,0
    DEC A
    JR NZ,LookUp
    LD A,[LineLength]
    CP 40 + 1
    JR NC,LookUp
    DEC C
    LookUp:
    ADD HL,BC
    ADD HL,BC
    POP BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    PUSH DE
    LD E,D
    LD D,0
    ADD HL,DE
    ADD HL,DE
    POP DE
    POP AF
    RET
.endproc

;; Where the palette's copy is in video RAM: for screen 0 with at most 40 characters to a line, for screen 0 with more,
;; and for screens 1 to 8.
PaletteTable:
    .word $0400, $0F00, $2020, $1B80, $2020
    .word $1B80, $7680, $7680, $FA80, $FA80

;; Waits for the start of the next vertical blank.
;; Keeps: BC, DE, HL
.proc WaitFrame
    LD A,2
    CALL ReadVdpStatus
    AND %01000000                       ; the bit for the vertical blank
    JR NZ,WaitFrame
    WaitBlank:
    LD A,2
    CALL ReadVdpStatus
    AND $40
    JR Z,WaitBlank
    RET
    PopReturn:
    POP AF
    RET
.endproc
