; retrocore: style=strict

;; The start's screen with the MSX2 logo.

;; Shows the logo, the machine's memory and the title.
.proc ShowLogo
    CALL DrawLogo
    JP ShowMemory
.endproc

;; Draws the logo on screen 6 while it scrolls into the picture.
.proc DrawLogo
    CALL SetLogoScreen
    DI
    LD A,%01010101                      ; color 1 everywhere
    LD HL,0
    LD BC,$8000
    CALL FillVram
    CALL SetLogoPalette
    LD DE,7 << 8 | %0101                ; the border's color
    CALL WriteRegister
    LD DE,45 << 8
    CALL WriteRegister
    LD D,42                             ; the height's high byte; and what comes next, the width's
    CALL WriteRegister
    INC D
    CALL WriteRegister
    LD D,39
    CALL WriteRegister
    LD E,55
    LD HL,LogoRuns
    EXX
    LD HL,LogoEdges
    EXX
    LD DE,1 << 8 | $60                  ; the picture on
    CALL WriteRegister
    LD A,$F0
    LD [LineBuffer],A

    ; A line a frame, with the picture moved by register 23.
    NextLine:
    DI
    CALL WaitFrame
    LD A,[LineBuffer]
    LD B,A
    LD C,23
    CALL WriteVdp
    LD A,B
    INC A
    LD [LineBuffer],A
    EI

    ; Runs of the colors 0 and 3 in turn.
    LD A,3
    PUSH AF
    LD BC,45
    LD D,38
    CALL WriteRegister
    EXX
    LD B,8
    LD C,[HL]
    INC HL
    EXX
    NextRun:
    CALL SetRunWidth::SetX
    LD A,[HL]
    INC HL
    CP LOGO_LINE_END
    JR Z,LineDone
    PUSH HL
    PUSH BC
    LD BC,422                           ; a whole line
    JR NC,HaveLength
    LD B,0
    LD C,A
    HaveLength:
    CALL SetRunWidth
    POP HL
    ADD HL,BC
    LD C,L
    LD B,H
    POP HL
    POP AF
    XOR 3
    CALL SetColor
    PUSH AF
    CALL DrawRun
    EXX

    ; A bit for each run tells if the pixel where it ends gets color 2, which rounds the edge.
    SLA C
    DJNZ HaveBit
    LD B,8
    LD C,[HL]
    INC HL
    HaveBit:
    EXX
    JR NC,NextRun
    DEC BC
    CALL SetRunWidth::SetX
    INC BC
    LD A,2
    CALL SetColor
    CALL DrawEdge
    JR NextRun
    LineDone:
    INC E
    POP AF
    LD A,[HL]
    CP LOGO_LINE_END
    JR NZ,NextLine
    EI
    RET
.endproc

;; Writes a register of the video chip.
;; In: D = the register, E = the value
;; Keeps: AF, BC, DE, HL
.proc WriteRegister
    PUSH BC
    PUSH AF
    DI
    LD C,$99
    OUT [C],E
    LD A,D
    OR $80
    EX [SP],HL
    EX [SP],HL
    OUT [C],A
    EI
    POP AF
    POP BC
    RET
.endproc

;; Sets a command's width.
;; In: BC = the width
;; Keeps: BC, DE, HL
.proc SetRunWidth
    LD D,40
    JR WriteWord
    ;; Sets where a command draws.
    ;; In: BC = X
    ;; Keeps: BC, DE, HL
    SetX:
    LD D,36
    WriteWord:
    PUSH DE
    LD E,C
    CALL WriteRegister
    LD E,B
    INC D
    JR SetColor::WriteAndReturn
.endproc

;; Sets a command's color.
;; In: A = the color
;; Keeps: AF, BC, DE, HL
.proc SetColor
    PUSH DE
    LD E,A
    LD D,44
    WriteAndReturn:
    CALL WriteRegister
    POP DE
    RET
.endproc

;; Draws a line, and waits until it's done.
;; Keeps: BC, DE, HL
.proc DrawRun
    PUSH DE
    LD E,COMMAND_LINE
    Start:
    LD D,46
    CALL WriteRegister
    CALL WaitCommand
    DI
    POP DE
    RET
.endproc

;; Draws a pixel, and waits until it's done.
;; Keeps: BC, DE, HL
.proc DrawEdge
    PUSH DE
    LD E,COMMAND_PSET
    JR DrawRun::Start
.endproc

;; Sets the screen's colors, by <SetTitle>'s color combination.
.proc SetLogoPalette
    LD A,2
    CALL SelectSettingsBlock::SelectBlock
    LD B,11
    CALL ReadNextClock
    RLCA
    RLCA
    AND $0C
    LD C,A
    LD B,0
    LD HL,LogoPalettes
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
    LD DE,16 << 8                       ; the palette's first color
    CALL WriteRegister
    CALL WriteColor
    POP HL
    CALL WriteColor
    LD HL,$0444
    CALL WriteColor
    LD HL,$0777
    ;; Sets the palette's next color.
    ;; In: HL = the color
    ;; Keeps: AF, BC, DE, HL
    WriteColor:
    PUSH BC
    LD C,VdpPalette
    DI
    OUT [C],L
    EX [SP],HL
    EX [SP],HL
    OUT [C],H
    EI
    POP BC
    RET
.endproc

;; Sets screen 6 up, dark.
.proc SetLogoScreen
    LD B,8
    LD HL,LogoRegisters
    NextRegister:
    LD D,[HL]
    INC HL
    LD E,[HL]
    INC HL
    CALL WriteRegister
    DJNZ NextRegister
    RET
.endproc

;; A register and its value, each.
LogoRegisters:
    .byte 0,$08, 1,$20, 8,$2A, 9,$02, 2,$1F, 5,$F7, 11,$00, 6,$0E

;; The colors 1 and 0 for the four combinations, as the chip's palette has them.
LogoPalettes:
    .word $0007,$0000
    .word $0420,$0227
    .word $0272,$0056
    .word $0570,$0070

;; A bit for each run of <LogoRuns>, set if the pixel where it ends is rounded.
LogoEdges:
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$6E,$00,$9F,$00,$6F,$00,$9F
    .byte $00,$6F,$00,$9F,$00,$6F,$00,$9F,$00,$6F,$00,$9F,$00,$6F,$00,$9F
    .byte $00,$6F,$00,$FF,$00,$07,$00,$FC,$07,$00,$F7,$00,$07,$00,$F3,$00
    .byte $07,$00,$F7,$00,$07,$00,$FF,$00,$07,$00,$FF,$00,$0F,$00,$FC,$3C
    .byte $FC,$3C,$FC,$3C,$87,$C0,$7B,$C0,$87,$C0,$7B,$C0,$86,$C0,$7B,$C0
    .byte $86,$C0,$7A,$C0,$86,$C0,$78,$C0,$86,$90,$7A,$F0,$86,$F0,$7F,$C0
    .byte $83,$C0,$7F,$C0,$D7,$C0,$2F,$C0,$D7,$C0,$2F,$C0,$D7,$C0,$2F,$C0
    .byte $D7,$C0,$2F,$C0,$D7,$C0,$2F,$C0,$D7,$C0,$2F,$C0,$D5,$80,$00,$00
    .byte $00,$00,$00,$00,$00,$00,$00

;; The lengths of the runs of each line, which <LOGO_LINE_END> ends; <LOGO_FULL_LINE> is a whole line's. Another
;;   <LOGO_LINE_END> ends the logo.
LogoRuns:
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte 68,29,29,28,47,104,43,40,34,LOGO_LINE_END
    .byte 68,29,28,30,42,109,41,41,34,LOGO_LINE_END
    .byte 67,31,27,30,38,115,37,41,36,LOGO_LINE_END
    .byte 67,31,26,32,34,119,35,41,37,LOGO_LINE_END
    .byte 66,33,25,32,31,124,31,41,39,LOGO_LINE_END
    .byte 66,33,24,34,27,128,29,41,40,LOGO_LINE_END
    .byte 65,35,23,34,25,132,26,40,42,LOGO_LINE_END
    .byte 65,35,22,36,23,134,23,41,43,LOGO_LINE_END
    .byte 64,37,21,36,21,138,20,40,45,LOGO_LINE_END
    .byte 64,37,20,38,19,140,17,41,46,LOGO_LINE_END
    .byte 63,39,19,38,18,143,14,41,47,LOGO_LINE_END
    .byte 63,39,18,40,16,145,12,40,49,LOGO_LINE_END
    .byte 62,41,17,40,15,148,8,41,50,LOGO_LINE_END
    .byte 62,42,15,42,13,150,6,40,52,LOGO_LINE_END
    .byte 61,43,14,43,12,153,2,41,53,LOGO_LINE_END
    .byte 61,44,13,44,11,194,55,LOGO_LINE_END
    .byte 60,45,12,45,10,38,76,80,56,LOGO_LINE_END
    .byte 60,46,11,46,9,35,81,76,58,LOGO_LINE_END
    .byte 59,47,10,47,9,33,84,74,59,LOGO_LINE_END
    .byte 59,48,9,48,8,32,87,70,61,LOGO_LINE_END
    .byte 58,49,8,49,8,33,87,68,62,LOGO_LINE_END
    .byte 58,50,7,50,7,35,87,65,63,LOGO_LINE_END
    .byte 57,51,6,51,7,38,85,62,65,LOGO_LINE_END
    .byte 57,52,5,52,7,71,53,59,66,LOGO_LINE_END
    .byte 56,53,4,53,7,75,50,56,68,LOGO_LINE_END
    .byte 56,54,3,54,7,78,48,53,69,LOGO_LINE_END
    .byte 55,55,2,55,8,80,46,50,71,LOGO_LINE_END
    .byte 55,113,8,82,45,47,72,LOGO_LINE_END
    .byte 54,114,9,84,43,44,74,LOGO_LINE_END
    .byte 54,115,9,85,43,41,75,LOGO_LINE_END
    .byte 53,116,10,85,41,42,75,LOGO_LINE_END
    .byte 53,117,11,85,37,45,74,LOGO_LINE_END
    .byte 52,118,12,85,35,48,72,LOGO_LINE_END
    .byte 52,31,1,55,1,31,13,84,32,51,71,LOGO_LINE_END
    .byte 51,32,2,54,2,30,16,82,30,54,69,LOGO_LINE_END
    .byte 51,31,3,53,3,31,18,80,27,57,68,LOGO_LINE_END
    .byte 50,32,4,52,4,30,21,78,25,60,66,LOGO_LINE_END
    .byte 50,31,5,51,5,31,24,74,24,62,65,LOGO_LINE_END
    .byte 49,32,6,50,6,30,28,71,21,66,63,LOGO_LINE_END
    .byte 49,31,7,49,7,31,60,38,20,68,62,LOGO_LINE_END
    .byte 48,32,8,48,8,30,64,34,18,72,60,LOGO_LINE_END
    .byte 48,31,9,47,9,31,65,32,17,74,59,LOGO_LINE_END
    .byte 47,32,10,46,10,30,65,32,15,78,57,LOGO_LINE_END
    .byte 47,31,11,45,11,31,64,32,14,40,1,39,56,LOGO_LINE_END
    .byte 46,32,12,44,12,30,62,34,12,41,4,39,54,LOGO_LINE_END
    .byte 46,31,13,43,13,31,57,38,11,41,6,39,53,LOGO_LINE_END
    .byte 45,32,14,42,14,125,10,40,10,39,51,LOGO_LINE_END
    .byte 45,31,15,41,15,124,9,41,12,39,50,LOGO_LINE_END
    .byte 44,32,16,40,16,123,8,40,16,39,48,LOGO_LINE_END
    .byte 44,31,17,39,17,122,7,41,18,39,47,LOGO_LINE_END
    .byte 43,31,19,37,19,120,7,40,22,39,45,LOGO_LINE_END
    .byte 43,31,19,37,19,119,6,41,24,39,44,LOGO_LINE_END
    .byte 42,31,21,35,21,117,6,40,28,39,42,LOGO_LINE_END
    .byte 42,31,21,35,21,116,6,39,31,39,41,LOGO_LINE_END
    .byte 41,31,23,33,23,113,6,40,34,39,39,LOGO_LINE_END
    .byte 41,31,23,33,23,112,6,39,37,39,38,LOGO_LINE_END
    .byte 40,31,25,31,25,109,6,40,40,39,36,LOGO_LINE_END
    .byte 40,31,25,31,25,106,8,39,43,39,35,LOGO_LINE_END
    .byte 39,31,27,29,27,102,9,40,46,39,33,LOGO_LINE_END
    .byte 39,31,27,29,27,99,11,39,49,39,32,LOGO_LINE_END
    .byte 38,31,29,27,29,95,12,40,52,39,30,LOGO_LINE_END
    .byte 38,31,29,27,29,91,14,40,55,39,29,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_FULL_LINE,LOGO_LINE_END
    .byte LOGO_LINE_END
