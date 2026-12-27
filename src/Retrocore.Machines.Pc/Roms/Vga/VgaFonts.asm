; retrocore: style=strict

;; The characters' shapes in the ROM. Those of 8 and of 14 lines are the same as the EGA's.

;; The set of the characters of 16 lines, for <CHARACTERS>.
TEXT = 5

;; The set of those of 16 lines for 9 dots.
WIDE_TEXT = 6

.include "../Bios/FontMacros.asm"
.include "../Characters/CharacterMacros.asm"
.include "../Ega/WideCharacters.asm"
.include "../Ega/TallCharacters.asm"
.include "../Characters/ThickCharacters.asm"
.include "TextCharacters.asm"

;; What <ReadAboutSets> tells for BH = 2 to 7.
RomSets:
    .word TallFont-VGA_BASE
    .word SmallFont-VGA_BASE
    .word UpperFont-VGA_BASE
    .word WideCharacters-VGA_BASE
    .word TextFont-VGA_BASE
    .word WideTextCharacters-VGA_BASE

;; All 256 characters with 8 bytes each. The first 128 are the same as in the PC's BIOS, and the others as on the CGA.
SmallFont:
.include "../Bios/Font.asm"

;; Characters 128 to 255 with 8 bytes each, for interrupt $1F.
UpperFont:
    SHAPES THICK, 128, 128, 8

;; All 256 characters with 14 bytes each, a line each from the top.
TallFont:
    SHAPES TALL, 0, 256, 14

;; The shapes that some characters of <TallFont> have in 9 dots, each with its code and 14 lines. <LoadCharacters> takes
;; them for mode 7 with 350 lines. A 0 is the end.
WideCharacters:
    WIDE_TALL_CHARACTERS
    .byte 0

;; All 256 characters with 16 bytes each, a line each from the top.
TextFont:
    SHAPES TEXT, 0, 256, 16

; The characters of 16 lines that look better in 9 dots with other shapes, as drawn here, eight side by side.

    ; an arrow to both sides, 0, M, T, V, W, X, Y.
    CHARACTERS WIDE_TEXT, 0
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ..####.. ##....## ######## ##....## ##....## ##....## ##....##"
    DOTS "........ .##..##. ###..### ##.##.## ##....## ##....## ##....## ##....##"
    DOTS "........ ##....## ######## #..##..# ##....## ##....## .##..##. ##....##"
    DOTS "..#..#.. ##....## ######## ...##... ##....## ##....## ..####.. .##..##."
    DOTS ".##..##. ##.##.## ##.##.## ...##... ##....## ##....## ...##... ..####.."
    DOTS "######## ##.##.## ##....## ...##... ##....## ##.##.## ...##... ...##..."
    DOTS ".##..##. ##....## ##....## ...##... ##....## ##.##.## ..####.. ...##..."
    DOTS "..#..#.. ##....## ##....## ...##... .##..##. ######## .##..##. ...##..."
    DOTS "........ .##..##. ##....## ...##... ..####.. .##..##. ##....## ...##..."
    DOTS "........ ..####.. ##....## ..####.. ...##... .##..##. ##....## ..####.."
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"

    ; Z, m, v, w, x, ae, cent, yen.
    CHARACTERS WIDE_TEXT, 8
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ...##... ........"
    DOTS "######## ........ ........ ........ ........ ........ ...##... ##....##"
    DOTS "##....## ........ ........ ........ ........ ........ .######. .##..##."
    DOTS "#....##. ........ ........ ........ ........ ........ ##....## ..####.."
    DOTS "....##.. ###..##. ##....## ##....## ##....## .##.###. ##...... ...##..."
    DOTS "...##... ######## ##....## ##....## .##..##. ..###.## ##...... ########"
    DOTS "..##.... ##.##.## ##....## ##....## ..####.. ...##.## ##...... ...##..."
    DOTS ".##..... ##.##.## ##....## ##.##.## ...##... .######. ##....## ########"
    DOTS "##.....# ##.##.## .##..##. ##.##.## ..####.. ##.##... .######. ...##..."
    DOTS "##....## ##.##.## ..####.. ######## .##..##. ##.###.. ...##... ...##..."
    DOTS "######## ##.##.## ...##... .##..##. ##....## .###.### ...##... ...##..."
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"

    ; pesetas, a half, a quarter, and five that aren't used.
    CHARACTERS WIDE_TEXT, 16
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "######.. ##...... ##...... ........ ........ ........ ........ ........"
    DOTS ".##..##. ##...... ##...... ........ ........ ........ ........ ........"
    DOTS ".##..##. ##....#. ##....#. ........ ........ ........ ........ ........"
    DOTS ".#####.. ##...##. ##...##. ........ ........ ........ ........ ........"
    DOTS ".##...#. ##..##.. ##..##.. ........ ........ ........ ........ ........"
    DOTS ".##..##. ...##... ...##... ........ ........ ........ ........ ........"
    DOTS ".##.#### ..##.... ..##.... ........ ........ ........ ........ ........"
    DOTS ".##..##. .##..... .##..##. ........ ........ ........ ........ ........"
    DOTS ".##..##. ##..###. ##..###. ........ ........ ........ ........ ........"
    DOTS ".##..##. #..##.## #..#.##. ........ ........ ........ ........ ........"
    DOTS "####..## .....##. ..#####. ........ ........ ........ ........ ........"
    DOTS "........ ....##.. .....##. ........ ........ ........ ........ ........"
    DOTS "........ ...##### .....##. ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"
    DOTS "........ ........ ........ ........ ........ ........ ........ ........"

;; The shapes that some characters of <TextFont> have in 9 dots, each with its code and 16 lines. <LoadCharacters> takes
;; them for the text modes with 400 lines. A 0 is the end.
WideTextCharacters:
    WIDE_CHARACTER WIDE_TEXT, 0, $1D, 16
    WIDE_CHARACTER WIDE_TEXT, 1, '0', 16
    WIDE_CHARACTER WIDE_TEXT, 2, 'M', 16
    WIDE_CHARACTER WIDE_TEXT, 3, 'T', 16
    WIDE_CHARACTER WIDE_TEXT, 4, 'V', 16
    WIDE_CHARACTER WIDE_TEXT, 5, 'W', 16
    WIDE_CHARACTER WIDE_TEXT, 6, 'X', 16
    WIDE_CHARACTER WIDE_TEXT, 7, 'Y', 16
    WIDE_CHARACTER WIDE_TEXT, 8, 'Z', 16
    WIDE_CHARACTER WIDE_TEXT, 9, 'm', 16
    WIDE_CHARACTER WIDE_TEXT, 10, 'v', 16
    WIDE_CHARACTER WIDE_TEXT, 11, 'w', 16
    WIDE_CHARACTER WIDE_TEXT, 12, 'x', 16
    WIDE_CHARACTER WIDE_TEXT, 13, $91, 16
    WIDE_CHARACTER WIDE_TEXT, 14, $9B, 16
    WIDE_CHARACTER WIDE_TEXT, 15, $9D, 16
    WIDE_CHARACTER WIDE_TEXT, 16, $9E, 16
    WIDE_CHARACTER WIDE_TEXT, 17, $AB, 16
    WIDE_CHARACTER WIDE_TEXT, 18, $AC, 16
    .byte 0

;; The rest of the 24K isn't used.
Unused:
    .res VGA_BASE + $5FFF - *, 0

;; What makes the sum of the ROM's bytes 0.
Checksum:
    .byte $1E
