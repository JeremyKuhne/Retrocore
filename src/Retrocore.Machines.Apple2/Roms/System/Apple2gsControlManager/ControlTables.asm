; retrocore: style=strict
;; The tables for drawing: colors, patterns and the two fonts of icons.

;; The places in the tool set's block of the sizes of the arrows, by the arrow's character from <ICON_UP> on.
ArrowPlaces:
    .word GLOBALS_UP_SIZE, GLOBALS_DOWN_SIZE, GLOBALS_LEFT_SIZE, GLOBALS_RIGHT_SIZE

;; The mask of the pen that leaves out every other pixel, for an inactive control.
DimMask:
    .byte $55, $AA, $55, $AA, $55, $AA, $55, $AA

;; The mask of the pen that draws all pixels.
WholeMask:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; The pattern for the color 0.
BlackPattern:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; The pattern for the color 15.
WhitePattern:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; The colors of a button: the outline, the inside of one that isn't highlighted and of one that is, and the text of
;; both.
ButtonColors:
    .word $0000, $00F0, $0000, $00F0, $000F

;; The colors of a check box or a radio button: a word that isn't used, the icon that isn't highlighted and the one
;; that is, and the title.
BoxColors:
    .word $0000, $00F0, $00F0, $00F0

;; The colors of a scroll bar: the outlines, the arrows that aren't highlighted and the one that is, the boxes around
;; them, the thumb, a word that isn't used, the part between the arrows, which has dots, and an inactive scroll bar.
ScrollBarColors:
    .word $0000, $00F0, $00F0, $00F0, $00F0, $0000, $010F, $00F0

;; The colors of a size box: the outline, and the box that isn't highlighted and the one that is.
SizeBoxColors:
    .word $0000, $00F0, $000F

;; The font of icons for a screen of 320 columns, from the character <ICON_CHECK_BOX> to <ICON_SIZE_BOX>, as QuickDraw
;; II has its fonts: a header, the image of nine lines, and the tables of the places and of the offsets and widths.
NarrowIcons:
    .word $0006, $00D1, $0000, $000A, $0100, $000D
    .word $9001, $0000, $0010, $000D, $0000, $FFF7, $000D
    .word $0009, $0084, $0000, $0009, $0000, $000C
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $F0, $F0, $0F, $00, $F0, $0F, $00, $80, $40, $F8, $7C, $08, $04, $02, $01, $0F
    .byte $80, $00
    .byte $80, $0F, $FF, $F0, $07, $FF, $F3, $0C, $39, $C3, $0C, $39, $C1, $40, $E0, $88, $7C, $18, $0C, $03, $01, $88
    .byte $80, $00
    .byte $80, $0F, $01, $EC, $1B, $E0, $F4, $02, $60, $64, $F2, $6F, $62, $21, $F0, $88, $7C, $2F, $9F, $FE, $9F, $C8
    .byte $F8, $00
    .byte $80, $0F, $01, $E3, $63, $DB, $78, $01, $C0, $39, $F9, $DF, $B4, $13, $F8, $88, $7C, $40, $BF, $E0, $5F, $E8
    .byte $88, $00
    .byte $80, $0F, $01, $E0, $83, $C4, $78, $01, $C0, $3B, $FD, $DF, $BE, $3F, $FF, $8F, $FF, $80, $FF, $E0, $3F, $FF
    .byte $88, $00
    .byte $80, $0F, $01, $E3, $63, $DB, $78, $01, $C0, $39, $F9, $DF, $B2, $21, $F1, $04, $FE, $40, $BF, $E0, $5F, $E2
    .byte $08, $00
    .byte $80, $0F, $01, $EC, $1B, $E0, $F4, $02, $60, $64, $F2, $6F, $62, $21, $F0, $88, $7C, $2F, $9F, $FE, $9F, $C2
    .byte $08, $00
    .byte $80, $0F, $FF, $F0, $07, $FF, $F3, $0C, $39, $C3, $0C, $39, $C2, $21, $F0, $50, $38, $18, $0C, $03, $01, $82
    .byte $08, $00
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $F0, $F0, $0F, $00, $F0, $0F, $03, $E1, $F0, $20, $10, $08, $04, $02, $01, $03
    .byte $F8, $00
    .word $0000, $000D, $001A, $0027, $0034, $0040, $004C, $0058, $0064, $006D
    .word $0076, $007F, $0088, $0091, $009A, $00A3, $00AC, $00B5, $00B5
    .word $000D, $000D, $000D, $000D, $000B, $000B, $000B, $000B, $0009, $0009
    .word $0009, $0009, $0009, $0009, $0009, $0009, $0009, $0404, $0000

;; The font of icons for a screen of 640 columns, from the character <ICON_CHECK_BOX> to <ICON_SIZE_BOX>, as QuickDraw
;; II has its fonts: a header, the image of nine lines, and the tables of the places and of the offsets and widths.
WideIcons:
    .word $0006, $00D2, $0000, $000A, $0100, $0017
    .word $9001, $0000, $0010, $0017, $0000, $FFF7, $0017
    .word $0009, $00DE, $0000, $0009, $0000, $0016
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $3F, $E0, $01, $FF, $00, $0F, $F8, $00, $7F, $C0
    .byte $00, $C0
    .byte $00, $30, $00, $FF, $C0, $3F, $F0, $00, $E0, $00, $38, $00, $1C, $00, $07, $00, $FF, $C0, $00, $00
    .byte $C0, $00, $07, $FF, $FF, $FF, $C0, $00, $7F, $FF, $FF, $F1, $C0, $1C, $0F, $FF, $E0, $70, $07, $03, $FF, $F8
    .byte $03, $30
    .byte $00, $FC, $00, $C0, $C0, $3F, $F0, $03, $60, $00, $F8, $00, $1B, $00, $07, $C0, $C0, $C0, $07, $F0
    .byte $C0, $00, $07, $F0, $00, $7F, $38, $03, $9F, $F0, $07, $F6, $00, $03, $3F, $01, $F9, $87, $F0, $CF, $C0, $7E
    .byte $0C, $0C
    .byte $03, $FF, $00, $C0, $C0, $3F, $F0, $0C, $7F, $C3, $FF, $FF, $F8, $C3, $FF, $F0, $C0, $FF, $C0, $7F
    .byte $C0, $00, $07, $F0, $00, $7F, $07, $1C, $1F, $CE, $39, $FC, $00, $01, $FC, $00, $7F, $1F, $FC, $7F, $1F, $1F
    .byte $30, $03
    .byte $0F, $FF, $C0, $C0, $C0, $3F, $F0, $30, $00, $CF, $FF, $FC, $00, $33, $FF, $FC, $C0, $C0, $C3, $03
    .byte $C0, $00, $07, $F0, $00, $7F, $00, $E0, $1F, $C1, $C1, $FC, $00, $01, $F8, $00, $3F, $3F, $FE, $7E, $3F, $8F
    .byte $FC, $0F
    .byte $FF, $FF, $FF, $C0, $FF, $FF, $FF, $C0, $00, $FF, $FF, $FC, $00, $0F, $FF, $FF, $FF, $C0, $C7, $0C
    .byte $C0, $00, $07, $F0, $00, $7F, $07, $1C, $1F, $CE, $39, $FC, $00, $01, $FC, $00, $7F, $1F, $FC, $7F, $1F, $1F
    .byte $0C, $0C
    .byte $03, $FF, $03, $00, $30, $FF, $FC, $30, $00, $CF, $FF, $FC, $00, $33, $FF, $FC, $18, $00, $C3, $D8
    .byte $C0, $00, $07, $F0, $00, $7F, $38, $03, $9F, $F0, $07, $F6, $00, $03, $3F, $01, $F9, $87, $F0, $CF, $C0, $7E
    .byte $0C, $0C
    .byte $03, $FF, $00, $C0, $C0, $3F, $F0, $0C, $7F, $C3, $FF, $FF, $F8, $C3, $FF, $F0, $18, $00, $C0, $C0
    .byte $C0, $00, $07, $FF, $FF, $FF, $C0, $00, $7F, $FF, $FF, $F1, $C0, $1C, $0F, $FF, $E0, $70, $07, $03, $FF, $F8
    .byte $0C, $0C
    .byte $03, $FF, $00, $33, $00, $0F, $C0, $03, $60, $00, $F8, $00, $1B, $00, $07, $C0, $18, $00, $C7, $FE
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $3F, $E0, $01, $FF, $00, $0F, $F8, $00, $7F, $C0
    .byte $0F, $FC
    .byte $03, $FF, $00, $0C, $00, $03, $00, $00, $E0, $00, $38, $00, $1C, $00, $07, $00, $1F, $FF, $C0, $AF
    .word $0000, $0017, $002E, $0045, $005C, $0071, $0086, $009B, $00B0, $00C2
    .word $00D4, $00E6, $00F8, $010A, $011C, $012E, $0140, $0152, $0152
    .word $0017, $0017, $0017, $0017, $0015, $0015, $0015, $0015, $0012, $0012
    .word $0012, $0012, $0012, $0012, $0012, $0012, $0012, $0404, $0000
