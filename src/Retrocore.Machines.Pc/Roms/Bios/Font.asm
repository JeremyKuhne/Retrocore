; retrocore: style=strict

;; The characters' shapes for the graphics modes.

;; Starts a character: checks that it lands at its code's place after <Font>.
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

;; Characters 0 to 127, with 8 bytes each, a row each from the top. The diamond of April 1981, for which
;; `FIRST_FONT` is defined, has a stray dot below it.
;; Also: CRT_CHAR_GEN (PCTR83)
Font:
    GLYPH 0                             ; the blank
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH 1                             ; a face
    ROW ".######."
    ROW "#......#"
    ROW "#.#..#.#"
    ROW "#......#"
    ROW "#.####.#"
    ROW "#..##..#"
    ROW "#......#"
    ROW ".######."

    GLYPH 2                             ; a dark face
    ROW ".######."
    ROW "########"
    ROW "##.##.##"
    ROW "########"
    ROW "##....##"
    ROW "###..###"
    ROW "########"
    ROW ".######."

    GLYPH 3                             ; a heart
    ROW ".##.##.."
    ROW "#######."
    ROW "#######."
    ROW "#######."
    ROW ".#####.."
    ROW "..###..."
    ROW "...#...."
    ROW "........"

    GLYPH 4                             ; a diamond
    ROW "...#...."
    ROW "..###..."
    ROW ".#####.."
    ROW "#######."
    ROW ".#####.."
    ROW "..###..."
    ROW "...#...."
.ifdef FIRST_FONT
    ROW "....#..."
.else
    ROW "........"
.endif

    GLYPH 5                             ; a club
    ROW "..###..."
    ROW ".#####.."
    ROW "..###..."
    ROW "#######."
    ROW "#######."
    ROW ".#####.."
    ROW "..###..."
    ROW ".#####.."

    GLYPH 6                             ; a spade
    ROW "...#...."
    ROW "...#...."
    ROW "..###..."
    ROW ".#####.."
    ROW "#######."
    ROW ".#####.."
    ROW "..###..."
    ROW ".#####.."

    GLYPH 7                             ; a dot
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "..####.."
    ROW "..####.."
    ROW "...##..."
    ROW "........"
    ROW "........"

    GLYPH 8                             ; a dot, in reverse
    ROW "########"
    ROW "########"
    ROW "###..###"
    ROW "##....##"
    ROW "##....##"
    ROW "###..###"
    ROW "########"
    ROW "########"

    GLYPH 9                             ; a ring
    ROW "........"
    ROW "..####.."
    ROW ".##..##."
    ROW ".#....#."
    ROW ".#....#."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH 10                            ; a ring, in reverse
    ROW "########"
    ROW "##....##"
    ROW "#..##..#"
    ROW "#.####.#"
    ROW "#.####.#"
    ROW "#..##..#"
    ROW "##....##"
    ROW "########"

    GLYPH 11                            ; the male sign
    ROW "....####"
    ROW ".....###"
    ROW "....####"
    ROW ".#####.#"
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."

    GLYPH 12                            ; the female sign
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "...##..."
    ROW ".######."
    ROW "...##..."

    GLYPH 13                            ; a note
    ROW "..######"
    ROW "..##..##"
    ROW "..######"
    ROW "..##...."
    ROW "..##...."
    ROW ".###...."
    ROW "####...."
    ROW "###....."

    GLYPH 14                            ; two notes
    ROW ".#######"
    ROW ".##...##"
    ROW ".#######"
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##..###"
    ROW "###..##."
    ROW "##......"

    GLYPH 15                            ; a sun
    ROW "#..##..#"
    ROW ".#.##.#."
    ROW "..####.."
    ROW "###..###"
    ROW "###..###"
    ROW "..####.."
    ROW ".#.##.#."
    ROW "#..##..#"

    GLYPH 16                            ; a triangle to the right
    ROW "#......."
    ROW "###....."
    ROW "#####..."
    ROW "#######."
    ROW "#####..."
    ROW "###....."
    ROW "#......."
    ROW "........"

    GLYPH 17                            ; a triangle to the left
    ROW "......#."
    ROW "....###."
    ROW "..#####."
    ROW "#######."
    ROW "..#####."
    ROW "....###."
    ROW "......#."
    ROW "........"

    GLYPH 18                            ; an arrow up and down
    ROW "...##..."
    ROW "..####.."
    ROW ".######."
    ROW "...##..."
    ROW "...##..."
    ROW ".######."
    ROW "..####.."
    ROW "...##..."

    GLYPH 19                            ; two exclamation marks
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"
    ROW ".##..##."
    ROW "........"

    GLYPH 20                            ; a paragraph sign
    ROW ".#######"
    ROW "##.##.##"
    ROW "##.##.##"
    ROW ".####.##"
    ROW "...##.##"
    ROW "...##.##"
    ROW "...##.##"
    ROW "........"

    GLYPH 21                            ; a section sign
    ROW "..#####."
    ROW ".##...##"
    ROW "..###..."
    ROW ".##.##.."
    ROW ".##.##.."
    ROW "..###..."
    ROW "##..##.."
    ROW ".####..."

    GLYPH 22                            ; a thick line
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW ".######."
    ROW ".######."
    ROW "........"

    GLYPH 23                            ; an arrow up and down, underlined
    ROW "...##..."
    ROW "..####.."
    ROW ".######."
    ROW "...##..."
    ROW ".######."
    ROW "..####.."
    ROW "...##..."
    ROW "########"

    GLYPH 24                            ; an arrow up
    ROW "...##..."
    ROW "..####.."
    ROW ".######."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    GLYPH 25                            ; an arrow down
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW ".######."
    ROW "..####.."
    ROW "...##..."
    ROW "........"

    GLYPH 26                            ; an arrow to the right
    ROW "........"
    ROW "...##..."
    ROW "....##.."
    ROW "#######."
    ROW "....##.."
    ROW "...##..."
    ROW "........"
    ROW "........"

    GLYPH 27                            ; an arrow to the left
    ROW "........"
    ROW "..##...."
    ROW ".##....."
    ROW "#######."
    ROW ".##....."
    ROW "..##...."
    ROW "........"
    ROW "........"

    GLYPH 28                            ; a right angle
    ROW "........"
    ROW "........"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "#######."
    ROW "........"
    ROW "........"

    GLYPH 29                            ; an arrow to the left and right
    ROW "........"
    ROW "..#..#.."
    ROW ".##..##."
    ROW "########"
    ROW ".##..##."
    ROW "..#..#.."
    ROW "........"
    ROW "........"

    GLYPH 30                            ; a triangle up
    ROW "........"
    ROW "...##..."
    ROW "..####.."
    ROW ".######."
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"

    GLYPH 31                            ; a triangle down
    ROW "........"
    ROW "########"
    ROW "########"
    ROW ".######."
    ROW "..####.."
    ROW "...##..."
    ROW "........"
    ROW "........"

    GLYPH ' '
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '!'
    ROW "..##...."
    ROW ".####..."
    ROW ".####..."
    ROW "..##...."
    ROW "..##...."
    ROW "........"
    ROW "..##...."
    ROW "........"

    GLYPH $22                           ; "
    ROW ".##.##.."
    ROW ".##.##.."
    ROW ".##.##.."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '#'
    ROW ".##.##.."
    ROW ".##.##.."
    ROW "#######."
    ROW ".##.##.."
    ROW "#######."
    ROW ".##.##.."
    ROW ".##.##.."
    ROW "........"

    GLYPH '$'
    ROW "..##...."
    ROW ".#####.."
    ROW "##......"
    ROW ".####..."
    ROW "....##.."
    ROW "#####..."
    ROW "..##...."
    ROW "........"

    GLYPH '%'
    ROW "........"
    ROW "##...##."
    ROW "##..##.."
    ROW "...##..."
    ROW "..##...."
    ROW ".##..##."
    ROW "##...##."
    ROW "........"

    GLYPH '&'
    ROW "..###..."
    ROW ".##.##.."
    ROW "..###..."
    ROW ".###.##."
    ROW "##.###.."
    ROW "##..##.."
    ROW ".###.##."
    ROW "........"

    GLYPH $27                           ; '
    ROW ".##....."
    ROW ".##....."
    ROW "##......"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '('
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW "..##...."
    ROW "...##..."
    ROW "........"

    GLYPH ')'
    ROW ".##....."
    ROW "..##...."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW "........"

    GLYPH '*'
    ROW "........"
    ROW ".##..##."
    ROW "..####.."
    ROW "########"
    ROW "..####.."
    ROW ".##..##."
    ROW "........"
    ROW "........"

    GLYPH '+'
    ROW "........"
    ROW "..##...."
    ROW "..##...."
    ROW "######.."
    ROW "..##...."
    ROW "..##...."
    ROW "........"
    ROW "........"

    GLYPH ','
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "..##...."
    ROW "..##...."
    ROW ".##....."

    GLYPH '-'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "######.."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '.'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "..##...."
    ROW "..##...."
    ROW "........"

    GLYPH '/'
    ROW ".....##."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW "##......"
    ROW "#......."
    ROW "........"

    GLYPH '0'
    ROW ".#####.."
    ROW "##...##."
    ROW "##..###."
    ROW "##.####."
    ROW "####.##."
    ROW "###..##."
    ROW ".#####.."
    ROW "........"

    GLYPH '1'
    ROW "..##...."
    ROW ".###...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "######.."
    ROW "........"

    GLYPH '2'
    ROW ".####..."
    ROW "##..##.."
    ROW "....##.."
    ROW "..###..."
    ROW ".##....."
    ROW "##..##.."
    ROW "######.."
    ROW "........"

    GLYPH '3'
    ROW ".####..."
    ROW "##..##.."
    ROW "....##.."
    ROW "..###..."
    ROW "....##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "........"

    GLYPH '4'
    ROW "...###.."
    ROW "..####.."
    ROW ".##.##.."
    ROW "##..##.."
    ROW "#######."
    ROW "....##.."
    ROW "...####."
    ROW "........"

    GLYPH '5'
    ROW "######.."
    ROW "##......"
    ROW "#####..."
    ROW "....##.."
    ROW "....##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "........"

    GLYPH '6'
    ROW "..###..."
    ROW ".##....."
    ROW "##......"
    ROW "#####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "........"

    GLYPH '7'
    ROW "######.."
    ROW "##..##.."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "........"

    GLYPH '8'
    ROW ".####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "........"

    GLYPH '9'
    ROW ".####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".#####.."
    ROW "....##.."
    ROW "...##..."
    ROW ".###...."
    ROW "........"

    GLYPH ':'
    ROW "........"
    ROW "..##...."
    ROW "..##...."
    ROW "........"
    ROW "........"
    ROW "..##...."
    ROW "..##...."
    ROW "........"

    GLYPH ';'
    ROW "........"
    ROW "..##...."
    ROW "..##...."
    ROW "........"
    ROW "........"
    ROW "..##...."
    ROW "..##...."
    ROW ".##....."

    GLYPH '<'
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW "##......"
    ROW ".##....."
    ROW "..##...."
    ROW "...##..."
    ROW "........"

    GLYPH '='
    ROW "........"
    ROW "........"
    ROW "######.."
    ROW "........"
    ROW "........"
    ROW "######.."
    ROW "........"
    ROW "........"

    GLYPH '>'
    ROW ".##....."
    ROW "..##...."
    ROW "...##..."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW "........"

    GLYPH '?'
    ROW ".####..."
    ROW "##..##.."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW "........"
    ROW "..##...."
    ROW "........"

    GLYPH '@'
    ROW ".#####.."
    ROW "##...##."
    ROW "##.####."
    ROW "##.####."
    ROW "##.####."
    ROW "##......"
    ROW ".####..."
    ROW "........"

    GLYPH 'A'
    ROW "..##...."
    ROW ".####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW "######.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "........"

    GLYPH 'B'
    ROW "######.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW "######.."
    ROW "........"

    GLYPH 'C'
    ROW "..####.."
    ROW ".##..##."
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH 'D'
    ROW "#####..."
    ROW ".##.##.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##.##.."
    ROW "#####..."
    ROW "........"

    GLYPH 'E'
    ROW "#######."
    ROW ".##...#."
    ROW ".##.#..."
    ROW ".####..."
    ROW ".##.#..."
    ROW ".##...#."
    ROW "#######."
    ROW "........"

    GLYPH 'F'
    ROW "#######."
    ROW ".##...#."
    ROW ".##.#..."
    ROW ".####..."
    ROW ".##.#..."
    ROW ".##....."
    ROW "####...."
    ROW "........"

    GLYPH 'G'
    ROW "..####.."
    ROW ".##..##."
    ROW "##......"
    ROW "##......"
    ROW "##..###."
    ROW ".##..##."
    ROW "..#####."
    ROW "........"

    GLYPH 'H'
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "######.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "........"

    GLYPH 'I'
    ROW ".####..."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW ".####..."
    ROW "........"

    GLYPH 'J'
    ROW "...####."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "........"

    GLYPH 'K'
    ROW "###..##."
    ROW ".##..##."
    ROW ".##.##.."
    ROW ".####..."
    ROW ".##.##.."
    ROW ".##..##."
    ROW "###..##."
    ROW "........"

    GLYPH 'L'
    ROW "####...."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##...#."
    ROW ".##..##."
    ROW "#######."
    ROW "........"

    GLYPH 'M'
    ROW "##...##."
    ROW "###.###."
    ROW "#######."
    ROW "#######."
    ROW "##.#.##."
    ROW "##...##."
    ROW "##...##."
    ROW "........"

    GLYPH 'N'
    ROW "##...##."
    ROW "###..##."
    ROW "####.##."
    ROW "##.####."
    ROW "##..###."
    ROW "##...##."
    ROW "##...##."
    ROW "........"

    GLYPH 'O'
    ROW "..###..."
    ROW ".##.##.."
    ROW "##...##."
    ROW "##...##."
    ROW "##...##."
    ROW ".##.##.."
    ROW "..###..."
    ROW "........"

    GLYPH 'P'
    ROW "######.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".##....."
    ROW ".##....."
    ROW "####...."
    ROW "........"

    GLYPH 'Q'
    ROW ".####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##.###.."
    ROW ".####..."
    ROW "...###.."
    ROW "........"

    GLYPH 'R'
    ROW "######.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".##.##.."
    ROW ".##..##."
    ROW "###..##."
    ROW "........"

    GLYPH 'S'
    ROW ".####..."
    ROW "##..##.."
    ROW "###....."
    ROW ".###...."
    ROW "...###.."
    ROW "##..##.."
    ROW ".####..."
    ROW "........"

    GLYPH 'T'
    ROW "######.."
    ROW "#.##.#.."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW ".####..."
    ROW "........"

    GLYPH 'U'
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "######.."
    ROW "........"

    GLYPH 'V'
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "..##...."
    ROW "........"

    GLYPH 'W'
    ROW "##...##."
    ROW "##...##."
    ROW "##...##."
    ROW "##.#.##."
    ROW "#######."
    ROW "###.###."
    ROW "##...##."
    ROW "........"

    GLYPH 'X'
    ROW "##...##."
    ROW "##...##."
    ROW ".##.##.."
    ROW "..###..."
    ROW "..###..."
    ROW ".##.##.."
    ROW "##...##."
    ROW "........"

    GLYPH 'Y'
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "..##...."
    ROW "..##...."
    ROW ".####..."
    ROW "........"

    GLYPH 'Z'
    ROW "#######."
    ROW "##...##."
    ROW "#...##.."
    ROW "...##..."
    ROW "..##..#."
    ROW ".##..##."
    ROW "#######."
    ROW "........"

    GLYPH '['
    ROW ".####..."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".####..."
    ROW "........"

    GLYPH $5C                           ; \
    ROW "##......"
    ROW ".##....."
    ROW "..##...."
    ROW "...##..."
    ROW "....##.."
    ROW ".....##."
    ROW "......#."
    ROW "........"

    GLYPH ']'
    ROW ".####..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW ".####..."
    ROW "........"

    GLYPH '^'
    ROW "...#...."
    ROW "..###..."
    ROW ".##.##.."
    ROW "##...##."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH '_'
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"

    GLYPH '`'
    ROW "..##...."
    ROW "..##...."
    ROW "...##..."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH 'a'
    ROW "........"
    ROW "........"
    ROW ".####..."
    ROW "....##.."
    ROW ".#####.."
    ROW "##..##.."
    ROW ".###.##."
    ROW "........"

    GLYPH 'b'
    ROW "###....."
    ROW ".##....."
    ROW ".##....."
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW "##.###.."
    ROW "........"

    GLYPH 'c'
    ROW "........"
    ROW "........"
    ROW ".####..."
    ROW "##..##.."
    ROW "##......"
    ROW "##..##.."
    ROW ".####..."
    ROW "........"

    GLYPH 'd'
    ROW "...###.."
    ROW "....##.."
    ROW "....##.."
    ROW ".#####.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".###.##."
    ROW "........"

    GLYPH 'e'
    ROW "........"
    ROW "........"
    ROW ".####..."
    ROW "##..##.."
    ROW "######.."
    ROW "##......"
    ROW ".####..."
    ROW "........"

    GLYPH 'f'
    ROW "..###..."
    ROW ".##.##.."
    ROW ".##....."
    ROW "####...."
    ROW ".##....."
    ROW ".##....."
    ROW "####...."
    ROW "........"

    GLYPH 'g'
    ROW "........"
    ROW "........"
    ROW ".###.##."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".#####.."
    ROW "....##.."
    ROW "#####..."

    GLYPH 'h'
    ROW "###....."
    ROW ".##....."
    ROW ".##.##.."
    ROW ".###.##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "###..##."
    ROW "........"

    GLYPH 'i'
    ROW "..##...."
    ROW "........"
    ROW ".###...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW ".####..."
    ROW "........"

    GLYPH 'j'
    ROW "....##.."
    ROW "........"
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."

    GLYPH 'k'
    ROW "###....."
    ROW ".##....."
    ROW ".##..##."
    ROW ".##.##.."
    ROW ".####..."
    ROW ".##.##.."
    ROW "###..##."
    ROW "........"

    GLYPH 'l'
    ROW ".###...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW ".####..."
    ROW "........"

    GLYPH 'm'
    ROW "........"
    ROW "........"
    ROW "##..##.."
    ROW "#######."
    ROW "#######."
    ROW "##.#.##."
    ROW "##...##."
    ROW "........"

    GLYPH 'n'
    ROW "........"
    ROW "........"
    ROW "#####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "........"

    GLYPH 'o'
    ROW "........"
    ROW "........"
    ROW ".####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "........"

    GLYPH 'p'
    ROW "........"
    ROW "........"
    ROW "##.###.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".##....."
    ROW "####...."

    GLYPH 'q'
    ROW "........"
    ROW "........"
    ROW ".###.##."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".#####.."
    ROW "....##.."
    ROW "...####."

    GLYPH 'r'
    ROW "........"
    ROW "........"
    ROW "##.###.."
    ROW ".###.##."
    ROW ".##..##."
    ROW ".##....."
    ROW "####...."
    ROW "........"

    GLYPH 's'
    ROW "........"
    ROW "........"
    ROW ".#####.."
    ROW "##......"
    ROW ".####..."
    ROW "....##.."
    ROW "#####..."
    ROW "........"

    GLYPH 't'
    ROW "...#...."
    ROW "..##...."
    ROW ".#####.."
    ROW "..##...."
    ROW "..##...."
    ROW "..##.#.."
    ROW "...##..."
    ROW "........"

    GLYPH 'u'
    ROW "........"
    ROW "........"
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".###.##."
    ROW "........"

    GLYPH 'v'
    ROW "........"
    ROW "........"
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".####..."
    ROW "..##...."
    ROW "........"

    GLYPH 'w'
    ROW "........"
    ROW "........"
    ROW "##...##."
    ROW "##.#.##."
    ROW "#######."
    ROW "#######."
    ROW ".##.##.."
    ROW "........"

    GLYPH 'x'
    ROW "........"
    ROW "........"
    ROW "##...##."
    ROW ".##.##.."
    ROW "..###..."
    ROW ".##.##.."
    ROW "##...##."
    ROW "........"

    GLYPH 'y'
    ROW "........"
    ROW "........"
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..##.."
    ROW ".#####.."
    ROW "....##.."
    ROW "#####..."

    GLYPH 'z'
    ROW "........"
    ROW "........"
    ROW "######.."
    ROW "#..##..."
    ROW "..##...."
    ROW ".##..#.."
    ROW "######.."
    ROW "........"

    GLYPH '{'
    ROW "...###.."
    ROW "..##...."
    ROW "..##...."
    ROW "###....."
    ROW "..##...."
    ROW "..##...."
    ROW "...###.."
    ROW "........"

    GLYPH '|'
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    GLYPH '}'
    ROW "###....."
    ROW "..##...."
    ROW "..##...."
    ROW "...###.."
    ROW "..##...."
    ROW "..##...."
    ROW "###....."
    ROW "........"

    GLYPH '~'
    ROW ".###.##."
    ROW "##.###.."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $7F                           ; a house
    ROW "........"
    ROW "...#...."
    ROW "..###..."
    ROW ".##.##.."
    ROW "##...##."
    ROW "##...##."
    ROW "#######."
    ROW "........"
