; retrocore: style=strict

;; The characters' shapes.

;; Starts a character: checks that it lands at its code's place.
;; Parameters: code = the character
.macro GLYPH code
    .assert * = Font + (code) * 8, "A GLYPH is out of order."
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

;; The characters with the codes $00 to $3F, with 8 bytes each, a row each from the top.
Font:
    GLYPH ' '
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '"'
    ROW "........"
    ROW "...#.#.."
    ROW "...#.#.."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $02
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."

    GLYPH $03
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"

    GLYPH $04
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $05
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $06
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."

    GLYPH $07
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"

    GLYPH $08
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."

    GLYPH $09
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"

    GLYPH $0A
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"

    GLYPH $0B
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH POUND
    ROW "........"
    ROW "...####."
    ROW "..#....#"
    ROW ".####..."
    ROW "..#....."
    ROW "..#....."
    ROW ".#######"
    ROW "........"

    GLYPH '$'
    ROW "........"
    ROW "....#..."
    ROW "..#####."
    ROW ".#..#..."
    ROW "..#####."
    ROW "....#..#"
    ROW "..#####."
    ROW "....#..."

    GLYPH ':'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "....#..."
    ROW "........"
    ROW "........"
    ROW "....#..."
    ROW "........"

    GLYPH '?'
    ROW "........"
    ROW "..#####."
    ROW ".#.....#"
    ROW ".....##."
    ROW "....#..."
    ROW "........"
    ROW "....#..."
    ROW "........"

    GLYPH '('
    ROW "........"
    ROW ".....#.."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW ".....#.."
    ROW "........"

    GLYPH ')'
    ROW "........"
    ROW "...#...."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "...#...."
    ROW "........"

    GLYPH '-'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "..#####."
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '+'
    ROW "........"
    ROW "........"
    ROW "....#..."
    ROW "....#..."
    ROW "..#####."
    ROW "....#..."
    ROW "....#..."
    ROW "........"

    GLYPH '*'
    ROW "........"
    ROW "........"
    ROW "..#.#.#."
    ROW "...###.."
    ROW "....#..."
    ROW "...###.."
    ROW "..#.#.#."
    ROW "........"

    GLYPH '/'
    ROW "........"
    ROW "........"
    ROW "......#."
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW "..#....."
    ROW "........"

    GLYPH '='
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "..#####."
    ROW "........"
    ROW "..#####."
    ROW "........"
    ROW "........"

    GLYPH '>'
    ROW "........"
    ROW "........"
    ROW "...#...."
    ROW "....#..."
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW "........"

    GLYPH '<'
    ROW "........"
    ROW "........"
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW "....#..."
    ROW ".....#.."
    ROW "........"

    GLYPH ';'
    ROW "........"
    ROW "........"
    ROW "....#..."
    ROW "........"
    ROW "........"
    ROW "....#..."
    ROW "....#..."
    ROW "...#...."

    GLYPH ','
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "....#..."
    ROW "....#..."
    ROW "...#...."

    GLYPH '.'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "....##.."
    ROW "....##.."
    ROW "........"

    GLYPH '0'
    ROW "........"
    ROW "...###.."
    ROW "..#...#."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "..#...#."
    ROW "...###.."
    ROW "........"

    GLYPH '1'
    ROW "........"
    ROW "....##.."
    ROW "...#.#.."
    ROW ".....#.."
    ROW ".....#.."
    ROW ".....#.."
    ROW "...####."
    ROW "........"

    GLYPH '2'
    ROW "........"
    ROW "..#####."
    ROW ".#.....#"
    ROW ".......#"
    ROW "..#####."
    ROW ".#......"
    ROW ".#######"
    ROW "........"

    GLYPH '3'
    ROW "........"
    ROW "..#####."
    ROW ".#.....#"
    ROW ".....##."
    ROW ".......#"
    ROW ".#.....#"
    ROW "..#####."
    ROW "........"

    GLYPH '4'
    ROW "........"
    ROW "....##.."
    ROW "...#.#.."
    ROW "..#..#.."
    ROW ".#...#.."
    ROW ".#######"
    ROW ".....#.."
    ROW "........"

    GLYPH '5'
    ROW "........"
    ROW ".#######"
    ROW ".#......"
    ROW ".######."
    ROW ".......#"
    ROW ".#.....#"
    ROW "..#####."
    ROW "........"

    GLYPH '6'
    ROW "........"
    ROW "..#####."
    ROW ".#......"
    ROW ".######."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "..#####."
    ROW "........"

    GLYPH '7'
    ROW "........"
    ROW ".#######"
    ROW ".......#"
    ROW "......#."
    ROW ".....#.."
    ROW "....#..."
    ROW "....#..."
    ROW "........"

    GLYPH '8'
    ROW "........"
    ROW "..#####."
    ROW ".#.....#"
    ROW "..#####."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "..#####."
    ROW "........"

    GLYPH '9'
    ROW "........"
    ROW "..#####."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "..######"
    ROW ".......#"
    ROW "..#####."
    ROW "........"

    GLYPH 'A'
    ROW "........"
    ROW "..#####."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#######"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "........"

    GLYPH 'B'
    ROW "........"
    ROW ".######."
    ROW ".#.....#"
    ROW ".######."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".######."
    ROW "........"

    GLYPH 'C'
    ROW "........"
    ROW "...####."
    ROW "..#....#"
    ROW ".#......"
    ROW ".#......"
    ROW "..#....#"
    ROW "...####."
    ROW "........"

    GLYPH 'D'
    ROW "........"
    ROW ".#####.."
    ROW ".#....#."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#....#."
    ROW ".#####.."
    ROW "........"

    GLYPH 'E'
    ROW "........"
    ROW ".#######"
    ROW ".#......"
    ROW ".#####.."
    ROW ".#......"
    ROW ".#......"
    ROW ".#######"
    ROW "........"

    GLYPH 'F'
    ROW "........"
    ROW ".#######"
    ROW ".#......"
    ROW ".#####.."
    ROW ".#......"
    ROW ".#......"
    ROW ".#......"
    ROW "........"

    GLYPH 'G'
    ROW "........"
    ROW "...####."
    ROW "..#....#"
    ROW ".#......"
    ROW ".#...###"
    ROW "..#....#"
    ROW "...####."
    ROW "........"

    GLYPH 'H'
    ROW "........"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#######"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "........"

    GLYPH 'I'
    ROW "........"
    ROW "..#####."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "..#####."
    ROW "........"

    GLYPH 'J'
    ROW "........"
    ROW "......#."
    ROW "......#."
    ROW "......#."
    ROW ".#....#."
    ROW "..#...#."
    ROW "...###.."
    ROW "........"

    GLYPH 'K'
    ROW "........"
    ROW ".#....#."
    ROW ".#...#.."
    ROW ".####..."
    ROW ".#...#.."
    ROW ".#....#."
    ROW ".#.....#"
    ROW "........"

    GLYPH 'L'
    ROW "........"
    ROW ".#......"
    ROW ".#......"
    ROW ".#......"
    ROW ".#......"
    ROW ".#......"
    ROW ".#######"
    ROW "........"

    GLYPH 'M'
    ROW "........"
    ROW ".#.....#"
    ROW ".##...##"
    ROW ".#.#.#.#"
    ROW ".#..#..#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "........"

    GLYPH 'N'
    ROW "........"
    ROW ".##....#"
    ROW ".#.#...#"
    ROW ".#..#..#"
    ROW ".#...#.#"
    ROW ".#....##"
    ROW ".#.....#"
    ROW "........"

    GLYPH 'O'
    ROW "........"
    ROW "..#####."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "..#####."
    ROW "........"

    GLYPH 'P'
    ROW "........"
    ROW ".######."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".######."
    ROW ".#......"
    ROW ".#......"
    ROW "........"

    GLYPH 'Q'
    ROW "........"
    ROW "..#####."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#..#..#"
    ROW ".#...#.#"
    ROW "..#####."
    ROW "........"

    GLYPH 'R'
    ROW "........"
    ROW ".######."
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".######."
    ROW ".#...#.."
    ROW ".#....#."
    ROW "........"

    GLYPH 'S'
    ROW "........"
    ROW "..#####."
    ROW ".#......"
    ROW "..#####."
    ROW ".......#"
    ROW ".#.....#"
    ROW "..#####."
    ROW "........"

    GLYPH 'T'
    ROW "........"
    ROW ".#######"
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "........"

    GLYPH 'U'
    ROW "........"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "..#####."
    ROW "........"

    GLYPH 'V'
    ROW "........"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW "..#...#."
    ROW "...#.#.."
    ROW "....#..."
    ROW "........"

    GLYPH 'W'
    ROW "........"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#.....#"
    ROW ".#..#..#"
    ROW ".#.#.#.#"
    ROW "..#...#."
    ROW "........"

    GLYPH 'X'
    ROW "........"
    ROW "..#....#"
    ROW "...#..#."
    ROW "....##.."
    ROW "....##.."
    ROW "...#..#."
    ROW "..#....#"
    ROW "........"

    GLYPH 'Y'
    ROW "........"
    ROW ".#.....#"
    ROW "..#...#."
    ROW "...###.."
    ROW "....#..."
    ROW "....#..."
    ROW "....#..."
    ROW "........"

    GLYPH 'Z'
    ROW "........"
    ROW ".#######"
    ROW "......#."
    ROW ".....#.."
    ROW "....#..."
    ROW "...#...."
    ROW ".#######"
    ROW "........"
