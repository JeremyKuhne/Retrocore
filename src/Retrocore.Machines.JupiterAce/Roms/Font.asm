; retrocore: style=strict

;; The characters' shapes.

;; Starts a character: checks that it lands at its place.
;; Parameters: code = the character
.macro GLYPH code
    .if (code) < '?'
        .assert * = Font + 7 * ((code) - ' '), "A GLYPH is out of order."
    .elseif (code) < '_'
        .assert * = Font + 7 * ('?' - ' ') + 6 * ((code) - '?'), "A GLYPH is out of order."
    .else
        .assert * = Font + 7 * ('?' - ' ') + 6 * ('_' - '?') + 7 * ((code) - '_'), "A GLYPH is out of order."
    .endif
.endmacro

;; One line of a character.
;; Parameters: dots = its eight dots, # for one that is set and . for one that isn't
.macro ROW dots
    .assert .strlen(dots) = 8, "A ROW has eight dots."
    RowBits: .set 0
    .repeat 8, dot
        RowBits: .set (RowBits << 1) | (.strat(dots, dot) = '#')
    .endrepeat
    .byte RowBits
.endmacro

;; The characters from the space on, seven bytes each, but six from `?` to `^` and eight for the copyright sign. <Start>
;; adds the rows that are missing.
;;
;; Codes $5F and up have their lowest row for the parts below the line.
Font:
    GLYPH ' '
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '!'
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "........"
    ROW "...#...."
    ROW "........"

    GLYPH '"'
    ROW "..#..#.."
    ROW "..#..#.."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '#'
    ROW "..#..#.."
    ROW ".######."
    ROW "..#..#.."
    ROW "..#..#.."
    ROW ".######."
    ROW "..#..#.."
    ROW "........"

    GLYPH '$'
    ROW "....#..."
    ROW "..#####."
    ROW "..#.#..."
    ROW "..#####."
    ROW "....#.#."
    ROW "..#####."
    ROW "....#..."

    GLYPH '%'
    ROW ".##...#."
    ROW ".##..#.."
    ROW "....#..."
    ROW "...#...."
    ROW "..#..##."
    ROW ".#...##."
    ROW "........"

    GLYPH '&'
    ROW "...#...."
    ROW "..#.#..."
    ROW "...#...."
    ROW "..#.#.#."
    ROW ".#...#.."
    ROW "..###.#."
    ROW "........"

    GLYPH $27
    ROW "....#..."
    ROW "...#...."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '('
    ROW ".....#.."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW ".....#.."
    ROW "........"

    GLYPH ')'
    ROW "..#....."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "..#....."
    ROW "........"

    GLYPH '*'
    ROW "........"
    ROW "...#.#.."
    ROW "....#..."
    ROW "..#####."
    ROW "....#..."
    ROW "...#.#.."
    ROW "........"

    GLYPH '+'
    ROW "........"
    ROW "....#..."
    ROW "....#..."
    ROW "..#####."
    ROW "....#..."
    ROW "....#..."
    ROW "........"

    GLYPH ','
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "....#..."
    ROW "....#..."
    ROW "...#...."

    GLYPH '-'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "..#####."
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '.'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    GLYPH '/'
    ROW "........"
    ROW "......#."
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW "..#....."
    ROW "........"

    GLYPH '0'
    ROW "..####.."
    ROW ".#...##."
    ROW ".#..#.#."
    ROW ".#.#..#."
    ROW ".##...#."
    ROW "..####.."
    ROW "........"

    GLYPH '1'
    ROW "...##..."
    ROW "..#.#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "..#####."
    ROW "........"

    GLYPH '2'
    ROW "..####.."
    ROW ".#....#."
    ROW "......#."
    ROW "..####.."
    ROW ".#......"
    ROW ".######."
    ROW "........"

    GLYPH '3'
    ROW "..####.."
    ROW ".#....#."
    ROW "....##.."
    ROW "......#."
    ROW ".#....#."
    ROW "..####.."
    ROW "........"

    GLYPH '4'
    ROW "....#..."
    ROW "...##..."
    ROW "..#.#..."
    ROW ".#..#..."
    ROW ".######."
    ROW "....#..."
    ROW "........"

    GLYPH '5'
    ROW ".######."
    ROW ".#......"
    ROW ".#####.."
    ROW "......#."
    ROW ".#....#."
    ROW "..####.."
    ROW "........"

    GLYPH '6'
    ROW "..####.."
    ROW ".#......"
    ROW ".#####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW "..####.."
    ROW "........"

    GLYPH '7'
    ROW ".######."
    ROW "......#."
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW "...#...."
    ROW "........"

    GLYPH '8'
    ROW "..####.."
    ROW ".#....#."
    ROW "..####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW "..####.."
    ROW "........"

    GLYPH '9'
    ROW "..####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW "..#####."
    ROW "......#."
    ROW "..####.."
    ROW "........"

    GLYPH ':'
    ROW "........"
    ROW "........"
    ROW "...#...."
    ROW "........"
    ROW "........"
    ROW "...#...."
    ROW "........"

    GLYPH ';'
    ROW "........"
    ROW "...#...."
    ROW "........"
    ROW "........"
    ROW "...#...."
    ROW "...#...."
    ROW "..#....."

    GLYPH '<'
    ROW "........"
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW "....#..."
    ROW ".....#.."
    ROW "........"

    GLYPH '='
    ROW "........"
    ROW "........"
    ROW "..#####."
    ROW "........"
    ROW "..#####."
    ROW "........"
    ROW "........"

    GLYPH '>'
    ROW "........"
    ROW "...#...."
    ROW "....#..."
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW "........"

    GLYPH '?'
    ROW "..####.."
    ROW ".#....#."
    ROW ".....#.."
    ROW "....#..."
    ROW "........"
    ROW "....#..."

    GLYPH '@'
    ROW "..####.."
    ROW ".#..#.#."
    ROW ".#.#.##."
    ROW ".#.####."
    ROW ".#......"
    ROW "..####.."

    GLYPH 'A'
    ROW "..####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".######."
    ROW ".#....#."
    ROW ".#....#."

    GLYPH 'B'
    ROW ".#####.."
    ROW ".#....#."
    ROW ".#####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#####.."

    GLYPH 'C'
    ROW "..####.."
    ROW ".#....#."
    ROW ".#......"
    ROW ".#......"
    ROW ".#....#."
    ROW "..####.."

    GLYPH 'D'
    ROW ".####..."
    ROW ".#...#.."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#...#.."
    ROW ".####..."

    GLYPH 'E'
    ROW ".######."
    ROW ".#......"
    ROW ".#####.."
    ROW ".#......"
    ROW ".#......"
    ROW ".######."

    GLYPH 'F'
    ROW ".######."
    ROW ".#......"
    ROW ".#####.."
    ROW ".#......"
    ROW ".#......"
    ROW ".#......"

    GLYPH 'G'
    ROW "..####.."
    ROW ".#....#."
    ROW ".#......"
    ROW ".#..###."
    ROW ".#....#."
    ROW "..####.."

    GLYPH 'H'
    ROW ".#....#."
    ROW ".#....#."
    ROW ".######."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."

    GLYPH 'I'
    ROW "..#####."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "..#####."

    GLYPH 'J'
    ROW "......#."
    ROW "......#."
    ROW "......#."
    ROW ".#....#."
    ROW ".#....#."
    ROW "..####.."

    GLYPH 'K'
    ROW ".#...#.."
    ROW ".#..#..."
    ROW ".###...."
    ROW ".#..#..."
    ROW ".#...#.."
    ROW ".#....#."

    GLYPH 'L'
    ROW ".#......"
    ROW ".#......"
    ROW ".#......"
    ROW ".#......"
    ROW ".#......"
    ROW ".######."

    GLYPH 'M'
    ROW ".#....#."
    ROW ".##..##."
    ROW ".#.##.#."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."

    GLYPH 'N'
    ROW ".#....#."
    ROW ".##...#."
    ROW ".#.#..#."
    ROW ".#..#.#."
    ROW ".#...##."
    ROW ".#....#."

    GLYPH 'O'
    ROW "..####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW "..####.."

    GLYPH 'P'
    ROW ".#####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#####.."
    ROW ".#......"
    ROW ".#......"

    GLYPH 'Q'
    ROW "..####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#.#..#."
    ROW ".#..#.#."
    ROW "..####.."

    GLYPH 'R'
    ROW ".#####.."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#####.."
    ROW ".#...#.."
    ROW ".#....#."

    GLYPH 'S'
    ROW "..####.."
    ROW ".#......"
    ROW "..####.."
    ROW "......#."
    ROW ".#....#."
    ROW "..####.."

    GLYPH 'T'
    ROW "#######."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."

    GLYPH 'U'
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW "..#####."

    GLYPH 'V'
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW "..#..#.."
    ROW "...##..."

    GLYPH 'W'
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".#.##.#."
    ROW "..#..#.."

    GLYPH 'X'
    ROW ".#....#."
    ROW "..#..#.."
    ROW "...##..."
    ROW "...##..."
    ROW "..#..#.."
    ROW ".#....#."

    GLYPH 'Y'
    ROW "#.....#."
    ROW ".#...#.."
    ROW "..#.#..."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."

    GLYPH 'Z'
    ROW ".######."
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW "..#....."
    ROW ".######."

    GLYPH '['
    ROW "....###."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....###."

    GLYPH '\'
    ROW "........"
    ROW ".#......"
    ROW "..#....."
    ROW "...#...."
    ROW "....#..."
    ROW ".....#.."

    GLYPH ']'
    ROW ".###...."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW ".###...."

    GLYPH '^'
    ROW "...#...."
    ROW "..###..."
    ROW ".#.#.#.."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."

    GLYPH '_'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"

    GLYPH POUND
    ROW "...###.."
    ROW "..#...#."
    ROW ".####..."
    ROW "..#....."
    ROW "..#....."
    ROW ".######."
    ROW "........"

    GLYPH 'a'
    ROW "........"
    ROW "..###..."
    ROW ".....#.."
    ROW "..####.."
    ROW ".#...#.."
    ROW "..#####."
    ROW "........"

    GLYPH 'b'
    ROW "..#....."
    ROW "..#....."
    ROW "..####.."
    ROW "..#...#."
    ROW "..#...#."
    ROW "..####.."
    ROW "........"

    GLYPH 'c'
    ROW "........"
    ROW "...###.."
    ROW "..#....."
    ROW "..#....."
    ROW "..#....."
    ROW "...###.."
    ROW "........"

    GLYPH 'd'
    ROW ".....#.."
    ROW ".....#.."
    ROW "..####.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "..#####."
    ROW "........"

    GLYPH 'e'
    ROW "........"
    ROW "..###..."
    ROW ".#...#.."
    ROW ".####..."
    ROW ".#......"
    ROW "..####.."
    ROW "........"

    GLYPH 'f'
    ROW "....##.."
    ROW "...#...."
    ROW "...##..."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "........"

    GLYPH 'g'
    ROW "........"
    ROW "..####.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "..####.."
    ROW ".....#.."
    ROW "..###..."

    GLYPH 'h'
    ROW ".#......"
    ROW ".#......"
    ROW ".####..."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "........"

    GLYPH 'i'
    ROW "...#...."
    ROW "........"
    ROW "..##...."
    ROW "...#...."
    ROW "...#...."
    ROW "..###..."
    ROW "........"

    GLYPH 'j'
    ROW ".....#.."
    ROW "........"
    ROW ".....#.."
    ROW ".....#.."
    ROW ".....#.."
    ROW "..#..#.."
    ROW "...##..."

    GLYPH 'k'
    ROW "..#....."
    ROW "..#.#..."
    ROW "..##...."
    ROW "..##...."
    ROW "..#.#..."
    ROW "..#..#.."
    ROW "........"

    GLYPH 'l'
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "....##.."
    ROW "........"

    GLYPH 'm'
    ROW "........"
    ROW ".##.#..."
    ROW ".#.#.#.."
    ROW ".#.#.#.."
    ROW ".#.#.#.."
    ROW ".#.#.#.."
    ROW "........"

    GLYPH 'n'
    ROW "........"
    ROW ".####..."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "........"

    GLYPH 'o'
    ROW "........"
    ROW "..###..."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "..###..."
    ROW "........"

    GLYPH 'p'
    ROW "........"
    ROW ".####..."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW ".####..."
    ROW ".#......"
    ROW ".#......"

    GLYPH 'q'
    ROW "........"
    ROW "..####.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "..####.."
    ROW ".....#.."
    ROW ".....##."

    GLYPH 'r'
    ROW "........"
    ROW "...###.."
    ROW "..#....."
    ROW "..#....."
    ROW "..#....."
    ROW "..#....."
    ROW "........"

    GLYPH 's'
    ROW "........"
    ROW "..###..."
    ROW ".#......"
    ROW "..###..."
    ROW ".....#.."
    ROW ".####..."
    ROW "........"

    GLYPH 't'
    ROW "...#...."
    ROW "..###..."
    ROW "...#...."
    ROW "...#...."
    ROW "...#...."
    ROW "....##.."
    ROW "........"

    GLYPH 'u'
    ROW "........"
    ROW ".#...#.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "..####.."
    ROW "........"

    GLYPH 'v'
    ROW "........"
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "..#.#..."
    ROW "..#.#..."
    ROW "...#...."
    ROW "........"

    GLYPH 'w'
    ROW "........"
    ROW ".#...#.."
    ROW ".#.#.#.."
    ROW ".#.#.#.."
    ROW ".#.#.#.."
    ROW "..#.#..."
    ROW "........"

    GLYPH 'x'
    ROW "........"
    ROW ".#...#.."
    ROW "..#.#..."
    ROW "...#...."
    ROW "..#.#..."
    ROW ".#...#.."
    ROW "........"

    GLYPH 'y'
    ROW "........"
    ROW ".#...#.."
    ROW ".#...#.."
    ROW ".#...#.."
    ROW "..####.."
    ROW ".....#.."
    ROW "..###..."

    GLYPH 'z'
    ROW "........"
    ROW ".#####.."
    ROW "....#..."
    ROW "...#...."
    ROW "..#....."
    ROW ".#####.."
    ROW "........"

    GLYPH '{'
    ROW "....###."
    ROW "....#..."
    ROW "..##...."
    ROW "..##...."
    ROW "....#..."
    ROW "....###."
    ROW "........"

    GLYPH '|'
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "........"

    GLYPH '}'
    ROW ".###...."
    ROW "...#...."
    ROW "....##.."
    ROW "....##.."
    ROW "...#...."
    ROW ".###...."
    ROW "........"

    GLYPH '~'
    ROW "..##..#."
    ROW ".#..##.."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH COPYRIGHT
    ROW "..####.."
    ROW ".#....#."
    ROW "#..##..#"
    ROW "#.#....#"
    ROW "#.#....#"
    ROW "#..##..#"
    ROW ".#....#."
    ROW "..####.."

;; Not used.
Unused:
    .byte $FF

;; The end of the ROM's words: an entry of the vocabulary `FORTH` with no name. The words of the RAM come after it.
LastWord = * + 2
    Link UnsignedFloat, 0
