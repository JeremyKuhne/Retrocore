; retrocore: style=strict

;; The characters' shapes in the ROM.

;; The sets, for <CHARACTERS>.
THICK = 2
TALL = 3
WIDE = 4

;; Puts characters that <DOTS> drew in the ROM, one after the other.
;; Parameters: set = the set, first = the first one's code, count = how many, lines = the lines of each
.macro SHAPES set, first, count, lines
    .repeat count, character
        .repeat lines, row
            .byte .ident(.sprintf("Dots%d_%d_%d", set, (first) + character, row))
        .endrepeat
    .endrepeat
.endmacro

;; Puts a character of <WideCharacters> in the ROM: its code, and its 14 lines.
;; Parameters: number = which it is of the ones drawn in <WIDE>, code = the character
.macro WIDE_CHARACTER number, code
    .byte code
    .repeat 14, row
        .byte .ident(.sprintf("Dots%d_%d_%d", WIDE, number, row))
    .endrepeat
.endmacro

.include "../Bios/FontMacros.asm"
.include "../Characters/CharacterMacros.asm"
.include "TallCharacters.asm"
.include "../Characters/ThickCharacters.asm"

    .res 1, 0

;; All 256 characters with 14 bytes each, a line each from the top.
;; Also: CGMN (EGATR84)
TallFont:
    SHAPES TALL, 0, 256, 14

; The characters that look better in 9 dots with other shapes, as drawn here, eight side by side.

    ; an arrow to both sides, ", +, -, M, T, V, W.
    CHARACTERS WIDE, 0
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ .##...## ........ ........ ........ ........ ........ ........"
    DOTS "........ .##...## ........ ........ ##....## ######## ##....## ##....##"
    DOTS "........ .##...## ...##... ........ ###..### ##.##.## ##....## ##....##"
    DOTS "..#..#.. ..#...#. ...##... ........ ######## #..##..# ##....## ##....##"
    DOTS ".##..##. ........ ...##... ........ ##.##.## ...##... ##....## ##....##"
    DOTS "######## ........ ######## ######## ##....## ...##... ##....## ##.##.##"
    DOTS ".##..##. ........ ...##... ........ ##....## ...##... ##....## ##.##.##"
    DOTS "..#..#.. ........ ...##... ........ ##....## ...##... .##..##. ########"
    DOTS "........ ........ ...##... ........ ##....## ...##... ..####.. .##..##."
    DOTS "........ ........ ........ ........ ##....## ..####.. ...##... .##..##."
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"

    ; X, Y, Z, m, v, w, ae, cent.
    CHARACTERS WIDE, 8
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ...##..."
    DOTS "##....## ##....## ######## ........ ........ ........ ........ ...##..."
    DOTS "##....## ##....## ##....## ........ ........ ........ ........ .######."
    DOTS ".##..##. ##....## #....##. ........ ........ ........ .##.###. ##....##"
    DOTS "..####.. .##..##. ....##.. ###..##. ##....## ##....## ..###.## ##......"
    DOTS "...##... ..####.. ...##... ######## ##....## ##....## ...##.## ##......"
    DOTS "..####.. ...##... ..##.... ##.##.## ##....## ##.##.## .######. ##....##"
    DOTS ".##..##. ...##... .##....# ##.##.## .##..##. ##.##.## ##.##... .######."
    DOTS "##....## ...##... ##....## ##.##.## ..####.. ######## ##.###.. ...##..."
    DOTS "##....## ..####.. ######## ##.##.## ...##... .##..##. .###.### ...##..."
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"

    ; yen, pesetas, plus or minus, divided by, and four that aren't used.
    CHARACTERS WIDE, 16
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ######.. ........ ........ ........ ........ ........ ........"
    DOTS "##....## .##..##. ...##... ...##... ........ ........ ........ ........"
    DOTS ".##..##. .##..##. ...##... ...##... ........ ........ ........ ........"
    DOTS "..####.. .#####.. ...##... ........ ........ ........ ........ ........"
    DOTS "...##... .##...#. ######## ........ ........ ........ ........ ........"
    DOTS "######## .##..##. ...##... ######## ........ ........ ........ ........"
    DOTS "...##... .##.#### ...##... ........ ........ ........ ........ ........"
    DOTS "######## .##..##. ...##... ........ ........ ........ ........ ........"
    DOTS "...##... .##..##. ........ ...##... ........ ........ ........ ........"
    DOTS "...##... ####..## ######## ...##... ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"

;; The shapes that some characters of <TallFont> have in mode 7, where a character is 9 dots wide: each has its code and
;; 14 lines. <SetMode> reads the code together with the first line, which must be empty, and a 0 for both is the end.
;; Also: CGMN_FOG (EGATR84)
WideCharacters:
    WIDE_CHARACTER 0, $1D
    WIDE_CHARACTER 1, $22
    WIDE_CHARACTER 2, '+'
    WIDE_CHARACTER 3, '-'
    WIDE_CHARACTER 4, 'M'
    WIDE_CHARACTER 5, 'T'
    WIDE_CHARACTER 6, 'V'
    WIDE_CHARACTER 7, 'W'
    WIDE_CHARACTER 8, 'X'
    WIDE_CHARACTER 9, 'Y'
    WIDE_CHARACTER 10, 'Z'
    WIDE_CHARACTER 11, 'm'
    WIDE_CHARACTER 12, 'v'
    WIDE_CHARACTER 13, 'w'
    WIDE_CHARACTER 14, $91
    WIDE_CHARACTER 15, $9B
    WIDE_CHARACTER 16, $9D
    WIDE_CHARACTER 17, $9E
    WIDE_CHARACTER 18, $F1
    WIDE_CHARACTER 19, $F6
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
