; retrocore: style=strict

;; The EGA's characters of 14 lines for 9 dots, which the VGA has too, and the macros that put characters in the ROM.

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

;; Puts a character of a list for 9 dots in the ROM: its code, and its lines.
;; Parameters: set = the set, number = which it is of the ones drawn in it, code = the character, lines = its lines
.macro WIDE_CHARACTER set, number, code, lines
    .byte code
    .repeat lines, row
        .byte .ident(.sprintf("Dots%d_%d_%d", set, number, row))
    .endrepeat
.endmacro

;; Puts the 20 characters of 14 lines in the ROM.
.macro WIDE_TALL_CHARACTERS
    WIDE_CHARACTER WIDE, 0, $1D, 14
    WIDE_CHARACTER WIDE, 1, $22, 14
    WIDE_CHARACTER WIDE, 2, '+', 14
    WIDE_CHARACTER WIDE, 3, '-', 14
    WIDE_CHARACTER WIDE, 4, 'M', 14
    WIDE_CHARACTER WIDE, 5, 'T', 14
    WIDE_CHARACTER WIDE, 6, 'V', 14
    WIDE_CHARACTER WIDE, 7, 'W', 14
    WIDE_CHARACTER WIDE, 8, 'X', 14
    WIDE_CHARACTER WIDE, 9, 'Y', 14
    WIDE_CHARACTER WIDE, 10, 'Z', 14
    WIDE_CHARACTER WIDE, 11, 'm', 14
    WIDE_CHARACTER WIDE, 12, 'v', 14
    WIDE_CHARACTER WIDE, 13, 'w', 14
    WIDE_CHARACTER WIDE, 14, $91, 14
    WIDE_CHARACTER WIDE, 15, $9B, 14
    WIDE_CHARACTER WIDE, 16, $9D, 14
    WIDE_CHARACTER WIDE, 17, $9E, 14
    WIDE_CHARACTER WIDE, 18, $F1, 14
    WIDE_CHARACTER WIDE, 19, $F6, 14
.endmacro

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
