; retrocore: style=strict

;; The modes' memory and their values for the registers.

;; How the memory of the modes from 0 to $13 is laid out, a word each: 0, there is no such mode; 1, text; 2, the CGA's
;; graphics; 3, the four planes; 4, a byte for a dot. Mode 8 has 3, though IBM's documents don't have it.
MemoryKinds:
    .word 1, 1, 1, 1, 2, 2, 2, 1
    .word 3, 0, 0, 0, 0, 3, 3, 3
    .word 3, 3, 3, 4

;; The next four tables, by the lines that <FindTextLines> gives.
ModesByLines:
    .word ModesWith200-VGA_BASE
    .word ModesWith350-VGA_BASE
    .word ModesWith400-VGA_BASE
    .word ModesWith480-VGA_BASE

; Each has where the values of the modes from 0 on are, or 0 for a mode that <FindTextLines> has with other lines. A
; table goes on in the next one: only the entries that are asked for are its own.

;; The modes with 200 lines, 0 to 19.
ModesWith200:
    .word ModeTables+0*VALUES_SIZE-VGA_BASE, ModeTables+1*VALUES_SIZE-VGA_BASE
    .word ModeTables+2*VALUES_SIZE-VGA_BASE, ModeTables+3*VALUES_SIZE-VGA_BASE
    .word ModeTables+4*VALUES_SIZE-VGA_BASE, ModeTables+5*VALUES_SIZE-VGA_BASE, ModeTables+6*VALUES_SIZE-VGA_BASE, 0
    .word 0, ModeTables+9*VALUES_SIZE-VGA_BASE, ModeTables+10*VALUES_SIZE-VGA_BASE, MonochromeTestMode-VGA_BASE
    .word ColorTestMode-VGA_BASE, ModeTables+13*VALUES_SIZE-VGA_BASE, ModeTables+14*VALUES_SIZE-VGA_BASE, 0
    .word 0, 0, 0, ModeTables+28*VALUES_SIZE-VGA_BASE

;; The modes with 350 lines, 0 to 16. The last one is mode 16.
ModesWith350:
    .word ModeTables+19*VALUES_SIZE-VGA_BASE, ModeTables+20*VALUES_SIZE-VGA_BASE
    .word ModeTables+21*VALUES_SIZE-VGA_BASE, ModeTables+22*VALUES_SIZE-VGA_BASE
    .word 0, 0, 0, ModeTables+7*VALUES_SIZE-VGA_BASE
    .word 0, 0, 0, 0
    .word 0, 0, 0, ModeTables+17*VALUES_SIZE-VGA_BASE
    .word ModeTables+18*VALUES_SIZE-VGA_BASE

;; The modes with 400 lines, 0 to 8. The last one is mode 8.
ModesWith400:
    .word ModeTables+23*VALUES_SIZE-VGA_BASE, ModeTables+23*VALUES_SIZE-VGA_BASE
    .word ModeTables+24*VALUES_SIZE-VGA_BASE, ModeTables+24*VALUES_SIZE-VGA_BASE
    .word 0, 0, 0, ModeTables+25*VALUES_SIZE-VGA_BASE
    .word ModeTables+8*VALUES_SIZE-VGA_BASE

;; The modes with 480 lines, 0 to 18. Only 17 and 18 have any.
ModesWith480:
    .word 0, 0, 0, 0
    .word 0, 0, 0, 0
    .word 0, 0, 0, 0
    .word 0, 0, 0, 0
    .word 0, ModeTables+26*VALUES_SIZE-VGA_BASE, ModeTables+27*VALUES_SIZE-VGA_BASE

;; The values of the modes, <VALUES_SIZE> bytes each. <ModesByLines> says which is which.
ModeTables:
    ; Mode 0 with 200 lines: 40 columns, 16 colors.
    .byte 40, 24, 8
    .word $0800
    .byte $09, $03, $00, $02, $63
    .byte $2D, $27, $28, $90, $2B, $A0, $BF, $1F, $00, $C7, $06, $07
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $14, $1F, $96, $B9, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 1 with 200 lines, the same.
    .byte 40, 24, 8
    .word $0800
    .byte $09, $03, $00, $02, $63
    .byte $2D, $27, $28, $90, $2B, $A0, $BF, $1F, $00, $C7, $06, $07
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $14, $1F, $96, $B9, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 2 with 200 lines: 80 columns, 16 colors.
    .byte 80, 24, 8
    .word $1000
    .byte $01, $03, $00, $02, $63
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $C7, $06, $07
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $1F, $96, $B9, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 3 with 200 lines, the same.
    .byte 80, 24, 8
    .word $1000
    .byte $01, $03, $00, $02, $63
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $C7, $06, $07
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $1F, $96, $B9, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 4: 320 by 200 dots, 4 colors.
    .byte 40, 24, 8
    .word $4000
    .byte $09, $03, $00, $02, $63
    .byte $2D, $27, $28, $90, $2B, $80, $BF, $1F, $00, $C1, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $14, $00, $96, $B9, $A2, $FF
    .byte $00, $13, $15, $17, $02, $04, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $01, $00, $03, $00
    .byte $00, $00, $00, $00, $00, $30, $0F, $00, $FF

    ; Mode 5, the same.
    .byte 40, 24, 8
    .word $4000
    .byte $09, $03, $00, $02, $63
    .byte $2D, $27, $28, $90, $2B, $80, $BF, $1F, $00, $C1, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $14, $00, $96, $B9, $A2, $FF
    .byte $00, $13, $15, $17, $02, $04, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $01, $00, $03, $00
    .byte $00, $00, $00, $00, $00, $30, $0F, $00, $FF

    ; Mode 6: 640 by 200 dots, 2 colors.
    .byte 80, 24, 8
    .word $4000
    .byte $01, $01, $00, $06, $63
    .byte $5F, $4F, $50, $82, $54, $80, $BF, $1F, $00, $C1, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $00, $96, $B9, $C2, $FF
    .byte $00, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17
    .byte $01, $00, $01, $00
    .byte $00, $00, $00, $00, $00, $00, $0D, $00, $FF

    ; Mode 7 with 350 lines: 80 columns of 9 dots, for a monochrome monitor.
    .byte 80, 24, 14
    .word $1000
    .byte $00, $03, $00, $03, $A6
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $4D, $0B, $0C
    .byte $00, $00, $00, $00, $83, $85, $5D, $28, $0D, $63, $BA, $A3, $FF
    .byte $00, $08, $08, $08, $08, $08, $08, $08, $10, $18, $18, $18, $18, $18, $18, $18
    .byte $0E, $00, $0F, $08
    .byte $00, $00, $00, $00, $00, $10, $0A, $00, $FF

    ; Mode 8 with 400 lines: 640 by 400 dots, 16 colors, which IBM's documents don't have.
    .byte 80, 24, 16
    .word $7D00
    .byte $21, $0F, $00, $06, $63
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $40, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $1F, $96, $B9, $E3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

    ; Mode 9, which isn't there.
    .res VALUES_SIZE, 0

    ; Mode 10, which isn't there either: the values are what the EGA has for its modes 8 to 10, which don't
    ; exist, but for one byte.
    .byte 40, 24, 8
    .word $4000
    .byte $00, $00, $00, $03, $23
    .byte $37, $27, $2D, $37, $31, $15, $04, $11, $00, $47, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $08, $E0, $F0, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

;; The values for the tests at startup at the monochrome ports: 640 by 400 dots without a picture, with half the dots'
;; frequency. An EGA has its values for loading characters here.
MonochromeTestMode:
    .byte 80, 0, 0
    .word $0000
    .byte $29, $0F, $00, $06, $62
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $40, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $1F, $96, $B9, $E3, $FF
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $3F
    .byte $01, $00, $0F, $00
    .byte $00, $00, $0F, $00, $00, $08, $05, $0F, $FF

;; The same at the color ports.
ColorTestMode:
    .byte 80, 0, 0
    .word $0000
    .byte $29, $0F, $00, $06, $63
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $40, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $1F, $96, $B9, $E3, $FF
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $3F
    .byte $01, $00, $0F, $00
    .byte $00, $00, $0F, $00, $00, $08, $05, $0F, $FF

    ; Mode 13: 320 by 200 dots, 16 colors.
    .byte 40, 24, 8
    .word $2000
    .byte $09, $0F, $00, $06, $63
    .byte $2D, $27, $28, $90, $2B, $80, $BF, $1F, $00, $C0, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $14, $00, $96, $B9, $E3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

    ; Mode 14: 640 by 200 dots, 16 colors.
    .byte 80, 24, 8
    .word $4000
    .byte $01, $0F, $00, $06, $63
    .byte $5F, $4F, $50, $82, $54, $80, $BF, $1F, $00, $C0, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $00, $96, $B9, $E3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

    ; Mode 15 as an EGA with 64K has it, but for the underline's byte. Nothing uses it.
    .byte 80, 24, 14
    .word $8000
    .byte $05, $0F, $00, $00, $A2
    .byte $60, $4F, $56, $1A, $50, $E0, $70, $1F, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $5E, $2E, $5D, $14, $00, $5E, $6E, $8B, $FF
    .byte $00, $08, $00, $00, $18, $18, $00, $00, $00, $08, $00, $00, $00, $18, $00, $00
    .byte $0B, $00, $05, $00
    .byte $00, $00, $00, $00, $00, $10, $07, $0F, $FF

    ; Mode 16 as an EGA with 64K has it. Nothing uses it.
    .byte 80, 24, 14
    .word $8000
    .byte $05, $0F, $00, $00, $A7
    .byte $5B, $4F, $53, $17, $50, $BA, $6C, $1F, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $5E, $2B, $5D, $14, $0F, $5F, $0A, $8B, $FF
    .byte $00, $01, $00, $00, $04, $07, $00, $00, $00, $01, $00, $00, $04, $07, $00, $00
    .byte $01, $00, $05, $00
    .byte $00, $00, $00, $00, $00, $10, $07, $0F, $FF

    ; Mode 15: 640 by 350 dots, for a monochrome monitor.
    .byte 80, 24, 14
    .word $8000
    .byte $01, $0F, $00, $06, $A2
    .byte $5F, $4F, $50, $82, $54, $80, $BF, $1F, $00, $40, $00, $00
    .byte $00, $00, $00, $00, $83, $85, $5D, $28, $0F, $63, $BA, $E3, $FF
    .byte $00, $08, $00, $00, $18, $18, $00, $00, $00, $08, $00, $00, $00, $18, $00, $00
    .byte $0B, $00, $05, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $05, $FF

    ; Mode 16: 640 by 350 dots, 16 colors.
    .byte 80, 24, 14
    .word $8000
    .byte $01, $0F, $00, $06, $A3
    .byte $5F, $4F, $50, $82, $54, $80, $BF, $1F, $00, $40, $00, $00
    .byte $00, $00, $00, $00, $83, $85, $5D, $28, $0F, $63, $BA, $E3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

    ; Mode 0 with 350 lines: 40 columns, 16 colors.
    .byte 40, 24, 14
    .word $0800
    .byte $09, $03, $00, $02, $A3
    .byte $2D, $27, $28, $90, $2B, $A0, $BF, $1F, $00, $4D, $0B, $0C
    .byte $00, $00, $00, $00, $83, $85, $5D, $14, $1F, $63, $BA, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 1 with 350 lines, the same.
    .byte 40, 24, 14
    .word $0800
    .byte $09, $03, $00, $02, $A3
    .byte $2D, $27, $28, $90, $2B, $A0, $BF, $1F, $00, $4D, $0B, $0C
    .byte $00, $00, $00, $00, $83, $85, $5D, $14, $1F, $63, $BA, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 2 with 350 lines: 80 columns, 16 colors.
    .byte 80, 24, 14
    .word $1000
    .byte $01, $03, $00, $02, $A3
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $4D, $0B, $0C
    .byte $00, $00, $00, $00, $83, $85, $5D, $28, $1F, $63, $BA, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 3 with 350 lines, the same.
    .byte 80, 24, 14
    .word $1000
    .byte $01, $03, $00, $02, $A3
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $4D, $0B, $0C
    .byte $00, $00, $00, $00, $83, $85, $5D, $28, $1F, $63, $BA, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Modes 0 and 1 with 400 lines: 40 columns of 9 dots, 16 colors.
    .byte 40, 24, 16
    .word $0800
    .byte $08, $03, $00, $02, $67
    .byte $2D, $27, $28, $90, $2B, $A0, $BF, $1F, $00, $4F, $0D, $0E
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $14, $1F, $96, $B9, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $0C, $00, $0F, $08
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Modes 2 and 3 with 400 lines: 80 columns of 9 dots, 16 colors.
    .byte 80, 24, 16
    .word $1000
    .byte $00, $03, $00, $02, $67
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $4F, $0D, $0E
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $1F, $96, $B9, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $0C, $00, $0F, $08
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 7 with 400 lines: 80 columns of 9 dots, for a monochrome monitor.
    .byte 80, 24, 16
    .word $1000
    .byte $00, $03, $00, $02, $66
    .byte $5F, $4F, $50, $82, $55, $81, $BF, $1F, $00, $4F, $0D, $0E
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $0F, $96, $B9, $A3, $FF
    .byte $00, $08, $08, $08, $08, $08, $08, $08, $10, $18, $18, $18, $18, $18, $18, $18
    .byte $0E, $00, $0F, $08
    .byte $00, $00, $00, $00, $00, $10, $0A, $00, $FF

    ; Mode 17: 640 by 480 dots, 2 colors.
    .byte 80, 29, 16
    .word $A000
    .byte $01, $0F, $00, $06, $E3
    .byte $5F, $4F, $50, $82, $54, $80, $0B, $3E, $00, $40, $00, $00
    .byte $00, $00, $00, $00, $EA, $8C, $DF, $28, $00, $E7, $04, $C3, $FF
    .byte $00, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $01, $FF

    ; Mode 18: 640 by 480 dots, 16 colors.
    .byte 80, 29, 16
    .word $A000
    .byte $01, $0F, $00, $06, $E3
    .byte $5F, $4F, $50, $82, $54, $80, $0B, $3E, $00, $40, $00, $00
    .byte $00, $00, $00, $00, $EA, $8C, $DF, $28, $00, $E7, $04, $E3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

    ; Mode 19: 320 by 200 dots, 256 colors.
    .byte 40, 24, 8
    .word $2000
    .byte $01, $0F, $00, $0E, $63
    .byte $5F, $4F, $50, $82, $54, $80, $BF, $1F, $00, $41, $00, $00
    .byte $00, $00, $00, $00, $9C, $8E, $8F, $28, $40, $96, $B9, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $08, $09, $0A, $0B, $0C, $0D, $0E, $0F
    .byte $41, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $40, $05, $0F, $FF
