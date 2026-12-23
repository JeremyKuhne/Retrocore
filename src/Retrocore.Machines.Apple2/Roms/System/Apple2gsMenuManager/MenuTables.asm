; retrocore: style=strict
;; The pixels, patterns and colors of the Menu Manager, and what its block starts with.

;; The pixels around the apple, on a screen of 320 columns: 8 lines of 16 pixels.
LogoMask320:
    .byte $FF, $FF, $FF, $FF, $00, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $0F, $FF, $FF, $FF
    .byte $FF, $F0, $00, $0F, $00, $00, $FF, $FF, $FF, $00, $00, $00, $00, $0F, $FF, $FF
    .byte $FF, $00, $00, $00, $00, $0F, $FF, $FF, $FF, $00, $00, $00, $00, $00, $0F, $FF
    .byte $FF, $F0, $00, $00, $00, $00, $FF, $FF, $FF, $FF, $00, $0F, $00, $0F, $FF, $FF

;; The apple's pixels, in color 1.
LogoPixels320:
    .byte $00, $00, $00, $00, $01, $00, $00, $00, $00, $00, $00, $00, $10, $00, $00, $00
    .byte $00, $00, $11, $10, $01, $10, $00, $00, $00, $01, $11, $11, $11, $00, $00, $00
    .byte $00, $01, $11, $11, $11, $00, $00, $00, $00, $01, $11, $11, $11, $11, $00, $00
    .byte $00, $00, $11, $11, $11, $10, $00, $00, $00, $00, $01, $10, $11, $00, $00, $00

;; The pixels around the apple, on a screen of 640 columns: 8 lines of 16 pixels.
LogoMask640:
    .byte $FF, $FF, $F0, $3F, $FF, $FF, $00, $FF, $F0, $00, $F0, $03, $00, $00, $00, $0F
    .byte $00, $00, $00, $3F, $00, $00, $00, $00, $C0, $00, $00, $03, $F0, $03, $00, $3F

;; The apple's pixels, in color 1.
LogoPixels640:
    .byte $00, $00, $01, $00, $00, $00, $14, $00, $01, $54, $01, $50, $15, $55, $55, $40
    .byte $15, $55, $55, $00, $15, $55, $55, $54, $05, $55, $55, $50, $01, $54, $15, $00

;; The record for the arrow at the bottom of a menu, on a screen of 640 columns: the mode, the pointer to the pixels,
;; the bytes of a line and the rectangle.
DownArrow640:
    .word MODE_640
    .dword FIRMWARE_BANK + DownArrowPixels
    .word 4, 0, 0, 8, 16

;; The same on a screen of 320 columns.
DownArrow320:
    .word 0
    .dword FIRMWARE_BANK + DownArrowPixels
    .word 4, 0, 0, 8, 8

;; Its pixels.
DownArrowPixels:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00, $00, $00, $00, $F0, $00, $00, $0F
    .byte $FF, $00, $00, $FF, $FF, $F0, $0F, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; The record for the arrow at the top of a menu, on a screen of 640 columns.
UpArrow640:
    .word MODE_640
    .dword FIRMWARE_BANK + UpArrowPixels
    .word 4, 0, 0, 8, 16

;; The same on a screen of 320 columns.
UpArrow320:
    .word 0
    .dword FIRMWARE_BANK + UpArrowPixels
    .word 4, 0, 0, 8, 8

;; Its pixels.
UpArrowPixels:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $0F, $FF, $FF, $00, $00, $FF
    .byte $F0, $00, $00, $0F, $00, $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; Color 1 of the color tables 1 to 6: green, yellow, orange, red, purple and blue.
LogoColors:
    .word $00C0, $0FF0, $0F80, $0F00, $0F0F, $0004

;; The color tables of lines 2 to 9 of the screen.
LogoLineTables:
    .byte 1, 1, 1, 2, 3, 4, 5, 6
LogoLineTablesEnd:

;; The patterns of the 16 colors, 32 bytes for each.
MenuPatterns:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11
    .byte $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11, $11
    .byte $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22
    .byte $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22, $22
    .byte $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33
    .byte $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33, $33
    .byte $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44
    .byte $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44, $44
    .byte $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55
    .byte $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55, $55
    .byte $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66
    .byte $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66, $66
    .byte $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77
    .byte $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77, $77
    .byte $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88
    .byte $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88, $88
    .byte $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99
    .byte $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99, $99
    .byte $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA
    .byte $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA, $AA
    .byte $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB
    .byte $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB, $BB
    .byte $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC
    .byte $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC, $CC
    .byte $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD
    .byte $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD, $DD
    .byte $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE
    .byte $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; The mask of a pen that draws every second pixel.
DimMask:
    .byte $55, $AA, $55, $AA, $55, $AA, $55, $AA

;; The mask of a pen that draws all.
FullMask:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; What the first bytes of the tool set's block start with.
FirstMenuGlobals:
    ; The strings with the mark and the key, whose first character is the Apple.
    .byte 1, 0, 0, 2, $11, 0, 0
    ; The records of the screen's pixels and of saved ones.
    .word 0
    .dword $E12000
    .word SCREEN_LINE_BYTES, 0, 0, SCREEN_LINES, 320
    .word 0
    .dword 0
    .word 0, 0, 0, 0, 0
    ; Two words that nothing uses, and the logo's rectangle.
    .word 1, 1
    .word 0, 0, 8, 16
    ; The record of the logo's pixels.
    .word 0
    .dword 0
    .word 8, 0, 0, 8, 16
    ; The record of a menu bar: its rectangle, the start of the titles, and the definition procedure, which is a number.
    .dword 0, 0
    .word 0, 0, 13, 320
    .byte 0, 10
    .word 0
    .dword 12, 0, 0, 0, 0, 0
;; The standard colors of a menu bar: what isn't selected, what is, and the outline.
StandardBarColors:
    .word $00F0, $000F, $0000
FirstMenuGlobalsEnd:
