; retrocore: style=strict

;; The table of the services, and the modes' values.

;; What <DisplayServices> jumps to, by AH.
;; Also: T2 (EGATR84)
DisplayFunctions:
    .word SetMode-EGA_BASE
    .word SetCursorShape-EGA_BASE
    .word MoveCursor-EGA_BASE
    .word ReadCursor-EGA_BASE
    .word ReadPen-EGA_BASE
    .word ShowPage-EGA_BASE
    .word ScrollUp-EGA_BASE
    .word ScrollDown-EGA_BASE
    .word ReadCharacter-EGA_BASE
    .word WriteWithAttribute-EGA_BASE
    .word WriteCharacter-EGA_BASE
    .word SetColors-EGA_BASE
    .word WriteDot-EGA_BASE
    .word ReadDot-EGA_BASE
    .word WriteTerminal-EGA_BASE
    .word ReadMode-EGA_BASE
    .word SetPalette-EGA_BASE
    .word SetCharacters-EGA_BASE
    .word ReadStateOrPrint-EGA_BASE
    .word WriteString-EGA_BASE

; Where a mode's values have what.

;; The columns are first. Here is the number of the last row of text.
VALUES_LAST_ROW = 1

;; The lines of a character.
VALUES_HEIGHT = 2

;; The bytes of a page, a word.
VALUES_PAGE_LENGTH = 3

;; The sequencer's registers 1 to 4, and then the byte for <MiscellaneousOutput>.
VALUES_SEQUENCER = 5

;; The CRT controller's registers 0 to 24.
VALUES_CRTC = 10

;; The attribute controller's registers 0 to 19: 16 of the palette, and four more.
VALUES_ATTRIBUTES = 35

;; The graphics controllers' registers 0 to 8.
VALUES_GRAPHICS = 55

;; All of them.
VALUES_SIZE = 64

;; The mode numbers that <LoadCharacterSet> uses, first the one with a color monitor's signals, and then the one with a
;; monochrome monitor's. Neither shows a picture, and what is written goes to plane 2 alone.
LOADING_MODES = 11

;; The values of modes 0 to 16, <VALUES_SIZE> bytes each.
;; Also: VIDEO_PARMS (EGATR84)
ModeTables:
    ; Modes 0 and 1: 40 columns and 200 lines, 16 colors.
    .byte 40, 24, 8
    .word $0800
    .byte $0B, $03, $00, $03, $23
    .byte $37, $27, $2D, $37, $31, $15, $04, $11, $00, $07, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $08, $E0, $F0, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    .byte 40, 24, 8
    .word $0800
    .byte $0B, $03, $00, $03, $23
    .byte $37, $27, $2D, $37, $31, $15, $04, $11, $00, $07, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $08, $E0, $F0, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Modes 2 and 3: 80 columns and 200 lines, 16 colors.
    .byte 80, 24, 8
    .word $1000
    .byte $01, $03, $00, $03, $23
    .byte $70, $4F, $5C, $2F, $5F, $07, $04, $11, $00, $07, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $28, $08, $E0, $F0, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    .byte 80, 24, 8
    .word $1000
    .byte $01, $03, $00, $03, $23
    .byte $70, $4F, $5C, $2F, $5F, $07, $04, $11, $00, $07, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $28, $08, $E0, $F0, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Modes 4 and 5: 320 by 200 dots, 4 colors.
    .byte 40, 24, 8
    .word $4000
    .byte $0B, $03, $00, $02, $23
    .byte $37, $27, $2D, $37, $30, $14, $04, $11, $00, $01, $00, $00
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $00, $E0, $F0, $A2, $FF
    .byte $00, $13, $15, $17, $02, $04, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $01, $00, $03, $00
    .byte $00, $00, $00, $00, $00, $30, $0F, $00, $FF

    .byte 40, 24, 8
    .word $4000
    .byte $0B, $03, $00, $02, $23
    .byte $37, $27, $2D, $37, $30, $14, $04, $11, $00, $01, $00, $00
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $00, $E0, $F0, $A2, $FF
    .byte $00, $13, $15, $17, $02, $04, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $01, $00, $03, $00
    .byte $00, $00, $00, $00, $00, $30, $0F, $00, $FF

    ; Mode 6: 640 by 200 dots, 2 colors.
    .byte 80, 24, 8
    .word $4000
    .byte $01, $01, $00, $06, $23
    .byte $70, $4F, $59, $2D, $5E, $06, $04, $11, $00, $01, $00, $00
    .byte $00, $00, $00, $00, $E0, $23, $C7, $28, $00, $DF, $EF, $C2, $FF
    .byte $00, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17, $17
    .byte $01, $00, $01, $00
    .byte $00, $00, $00, $00, $00, $00, $0D, $00, $FF

    ; Mode 7: 80 columns and 350 lines on a monochrome monitor.
    .byte 80, 24, 14
    .word $1000
    .byte $00, $03, $00, $03, $A6
    .byte $60, $4F, $56, $3A, $51, $60, $70, $1F, $00, $0D, $0B, $0C
    .byte $00, $00, $00, $00, $5E, $2E, $5D, $28, $0D, $5E, $6E, $A3, $FF
    .byte $00, $08, $08, $08, $08, $08, $08, $08, $10, $18, $18, $18, $18, $18, $18, $18
    .byte $0E, $00, $0F, $08
    .byte $00, $00, $00, $00, $00, $10, $0A, $00, $FF

    ; Modes 8 to 10 don't exist.
    .byte 40, 24, 8
    .word $4000
    .byte $00, $00, $00, $03, $23
    .byte $37, $27, $2D, $37, $31, $15, $04, $11, $00, $07, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $08, $E0, $F0, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    .byte 40, 24, 8
    .word $4000
    .byte $00, $00, $00, $03, $23
    .byte $37, $27, $2D, $37, $31, $15, $04, $11, $00, $07, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $08, $E0, $F0, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    .byte 40, 24, 8
    .word $4000
    .byte $00, $00, $00, $03, $23
    .byte $37, $27, $2D, $37, $31, $15, $04, $11, $00, $07, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $08, $E0, $F0, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Mode 11, which loads characters with a color monitor.
    .byte 80, 24, 8
    .word $1000
    .byte $01, $04, $00, $07, $23
    .byte $70, $4F, $5C, $2F, $5F, $07, $04, $11, $00, $07, $06, $07
    .byte $00, $00, $00, $00, $E1, $24, $C7, $28, $08, $E0, $F0, $A3, $FF
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $04, $00, $FF

    ; Mode 12, which loads them with a monochrome one.
    .byte 80, 24, 14
    .word $1000
    .byte $00, $04, $00, $07, $A6
    .byte $60, $4F, $56, $3A, $51, $60, $70, $1F, $00, $0D, $0B, $0C
    .byte $00, $00, $00, $00, $5E, $2E, $5D, $28, $0D, $5E, $6E, $A3, $FF
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0E, $00, $0F, $08
    .byte $00, $00, $00, $00, $00, $00, $04, $00, $FF

    ; Mode 13: 320 by 200 dots, 16 colors.
    .byte 40, 24, 8
    .word $2000
    .byte $0B, $0F, $00, $06, $23
    .byte $37, $27, $2D, $37, $30, $14, $04, $11, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $E1, $24, $C7, $14, $00, $E0, $F0, $E3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

    ; Mode 14: 640 by 200 dots, 16 colors.
    .byte 80, 24, 8
    .word $4000
    .byte $01, $0F, $00, $06, $23
    .byte $70, $4F, $59, $2D, $5E, $06, $04, $11, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $E0, $23, $C7, $28, $00, $DF, $EF, $E3, $FF
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $10, $11, $12, $13, $14, $15, $16, $17
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

    ; Mode 15 with 64K: 640 by 350 dots on a monochrome monitor.
    .byte 80, 24, 14
    .word $8000
    .byte $05, $0F, $00, $00, $A2
    .byte $60, $4F, $56, $1A, $50, $E0, $70, $1F, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $5E, $2E, $5D, $14, $0D, $5E, $6E, $8B, $FF
    .byte $00, $08, $00, $00, $18, $18, $00, $00, $00, $08, $00, $00, $00, $18, $00, $00
    .byte $0B, $00, $05, $00
    .byte $00, $00, $00, $00, $00, $10, $07, $0F, $FF

    ; Mode 16 with 64K: 640 by 350 dots, 4 colors.
    .byte 80, 24, 14
    .word $8000
    .byte $05, $0F, $00, $00, $A7
    .byte $5B, $4F, $53, $17, $50, $BA, $6C, $1F, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $5E, $2B, $5D, $14, $0F, $5F, $0A, $8B, $FF
    .byte $00, $01, $00, $00, $04, $07, $00, $00, $00, $01, $00, $00, $04, $07, $00, $00
    .byte $01, $00, $05, $00
    .byte $00, $00, $00, $00, $00, $10, $07, $0F, $FF

;; The values of modes 15 and 16 with more than 64K.
;; Also: BASE_2 (EGATR84)
LargeMemoryModes:
    ; Mode 15.
    .byte 80, 24, 14
    .word $8000
    .byte $01, $0F, $00, $06, $A2
    .byte $60, $4F, $56, $3A, $50, $60, $70, $1F, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $5E, $2E, $5D, $28, $0D, $5E, $6E, $E3, $FF
    .byte $00, $08, $00, $00, $18, $18, $00, $00, $00, $08, $00, $00, $00, $18, $00, $00
    .byte $0B, $00, $05, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

    ; Mode 16, with 16 colors.
    .byte 80, 24, 14
    .word $8000
    .byte $01, $0F, $00, $06, $A7
    .byte $5B, $4F, $53, $37, $52, $00, $6C, $1F, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $5E, $2B, $5D, $28, $0F, $5F, $0A, $E3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $01, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $00, $05, $0F, $FF

;; The values of modes 0 to 3 with 350 lines, for an Enhanced Color Display.
;; Also: BASE_3 (EGATR84)
EnhancedModes:
    ; Modes 0 and 1.
    .byte 40, 24, 14
    .word $0800
    .byte $0B, $03, $00, $03, $A7
    .byte $2D, $27, $2B, $2D, $28, $6D, $6C, $1F, $00, $0D, $06, $07
    .byte $00, $00, $00, $00, $5E, $2B, $5D, $14, $0F, $5E, $0A, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    .byte 40, 24, 14
    .word $0800
    .byte $0B, $03, $00, $03, $A7
    .byte $2D, $27, $2B, $2D, $28, $6D, $6C, $1F, $00, $0D, $06, $07
    .byte $00, $00, $00, $00, $5E, $2B, $5D, $14, $0F, $5E, $0A, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    ; Modes 2 and 3.
    .byte 80, 24, 14
    .word $1000
    .byte $01, $03, $00, $03, $A7
    .byte $5B, $4F, $53, $37, $51, $5B, $6C, $1F, $00, $0D, $06, $07
    .byte $00, $00, $00, $00, $5E, $2B, $5D, $28, $0F, $5E, $0A, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF

    .byte 80, 24, 14
    .word $1000
    .byte $01, $03, $00, $03, $A7
    .byte $5B, $4F, $53, $37, $51, $5B, $6C, $1F, $00, $0D, $06, $07
    .byte $00, $00, $00, $00, $5E, $2B, $5D, $28, $0F, $5E, $0A, $A3, $FF
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $08, $00, $0F, $00
    .byte $00, $00, $00, $00, $00, $10, $0E, $00, $FF
