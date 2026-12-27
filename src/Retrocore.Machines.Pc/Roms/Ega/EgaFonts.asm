; retrocore: style=strict

;; The characters' shapes in the ROM.

.include "../Bios/FontMacros.asm"
.include "../Characters/CharacterMacros.asm"
.include "WideCharacters.asm"
.include "TallCharacters.asm"
.include "../Characters/ThickCharacters.asm"

    .res 1, 0

;; All 256 characters with 14 bytes each, a line each from the top.
;; Also: CGMN (EGATR84)
TallFont:
    SHAPES TALL, 0, 256, 14

;; The shapes that some characters of <TallFont> have in mode 7, where a character is 9 dots wide: each has its code and
;; 14 lines. <SetMode> reads the code together with the first line, which must be empty, and a 0 for both is the end.
;; Also: CGMN_FOG (EGATR84)
WideCharacters:
    WIDE_TALL_CHARACTERS
    .word 0
    .res 2, 0

;; All 256 characters with 8 bytes each. The first 128 are the same as in the PC's BIOS, and the others as on the CGA.
;; Also: CGDDOT (EGATR84)
SmallFont:
.include "../Bios/Font.asm"

;; Characters 128 to 255 with 8 bytes each, for interrupt $1F.
;; Also: INT_1F_1 (EGATR84)
UpperFont:
    SHAPES THICK, 128, 128, 8

;; The rest of the 16K isn't used.
Unused:
    .res EGA_BASE + $3FFF - *, 0

;; What makes the sum of the ROM's bytes 0.
Checksum:
    .byte $46
