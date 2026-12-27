; retrocore: style=strict

;; The shapes of characters 128 to 255 for the graphics modes.

;; Starts a character: checks that it lands at its code's place after <HighFont>.
;; Parameters: code = the character
.macro HIGH_GLYPH code
    .assert * = HighFont + ((code) - 128) * 8, "A HIGH_GLYPH is out of order."
.endmacro

;; Characters 128 to 255, with 8 bytes each, a row each from the top. <FontVector> has it at first.
HighFont:
    HIGH_GLYPH 128                      ; C with a cedilla
    ROW "...####."
    ROW "..##..##"
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW "..##..##"
    ROW "...####."
    ROW "....##.."

    HIGH_GLYPH 129                      ; u with an umlaut
    ROW ".##..##."
    ROW "........"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..###.##"
    ROW "........"

    HIGH_GLYPH 130                      ; e with an acute accent
    ROW "....##.."
    ROW "...##..."
    ROW "..####.."
    ROW ".##..##."
    ROW ".######."
    ROW ".##....."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 131                      ; a with a circumflex
    ROW "..####.."
    ROW "##....##"
    ROW "..####.."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW "..######"
    ROW "........"

    HIGH_GLYPH 132                      ; a with an umlaut
    ROW ".##..##."
    ROW "........"
    ROW "..####.."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW "..######"
    ROW "........"

    HIGH_GLYPH 133                      ; a with a grave accent
    ROW "..##...."
    ROW "...##..."
    ROW "..####.."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW "..######"
    ROW "........"

    HIGH_GLYPH 134                      ; a with a ring
    ROW "...##..."
    ROW "........"
    ROW "..####.."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW "..######"
    ROW "........"

    HIGH_GLYPH 135                      ; c with a cedilla
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW ".##..##."
    ROW ".##....."
    ROW ".##..##."
    ROW "..####.."
    ROW "...##..."

    HIGH_GLYPH 136                      ; e with a circumflex
    ROW "..####.."
    ROW "##....##"
    ROW "..####.."
    ROW ".##..##."
    ROW ".######."
    ROW ".##....."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 137                      ; e with an umlaut
    ROW ".##..##."
    ROW "........"
    ROW "..####.."
    ROW ".##..##."
    ROW ".######."
    ROW ".##....."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 138                      ; e with a grave accent
    ROW "..##...."
    ROW "...##..."
    ROW "..####.."
    ROW ".##..##."
    ROW ".######."
    ROW ".##....."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 139                      ; i with an umlaut
    ROW ".##..##."
    ROW "........"
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 140                      ; i with a circumflex
    ROW "..###..."
    ROW "##...##."
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 141                      ; i with a grave accent
    ROW "..##...."
    ROW "...##..."
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 142                      ; A with an umlaut
    ROW ".##...##"
    ROW "...###.."
    ROW "..##.##."
    ROW ".##...##"
    ROW ".#######"
    ROW ".##...##"
    ROW ".##...##"
    ROW "........"

    HIGH_GLYPH 143                      ; A with a ring
    ROW "...###.."
    ROW "...###.."
    ROW "..#####."
    ROW ".##...##"
    ROW ".#######"
    ROW ".##...##"
    ROW ".##...##"
    ROW "........"

    HIGH_GLYPH 144                      ; E with an acute accent
    ROW ".....##."
    ROW "....##.."
    ROW ".#######"
    ROW "..##...#"
    ROW "..####.."
    ROW "..##...#"
    ROW ".#######"
    ROW "........"

    HIGH_GLYPH 145                      ; ae
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW "...##.##"
    ROW ".######."
    ROW "##.##..."
    ROW ".######."
    ROW "........"

    HIGH_GLYPH 146                      ; AE
    ROW "..######"
    ROW ".##.##.."
    ROW "##..##.."
    ROW "########"
    ROW "##..##.."
    ROW "##..##.."
    ROW "##..####"
    ROW "........"

    HIGH_GLYPH 147                      ; o with a circumflex
    ROW "..####.."
    ROW "##....##"
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 148                      ; o with an umlaut
    ROW ".##..##."
    ROW "........"
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 149                      ; o with a grave accent
    ROW "..##...."
    ROW "...##..."
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 150                      ; u with a circumflex
    ROW "..####.."
    ROW "##....##"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..###.##"
    ROW "........"

    HIGH_GLYPH 151                      ; u with a grave accent
    ROW "..##...."
    ROW "...##..."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..###.##"
    ROW "........"

    HIGH_GLYPH 152                      ; y with an umlaut
    ROW ".##..##."
    ROW "........"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW ".....##."
    ROW ".#####.."

    HIGH_GLYPH 153                      ; O with an umlaut
    ROW ".##...##"
    ROW "..#####."
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##...##"
    ROW "..#####."
    ROW "........"

    HIGH_GLYPH 154                      ; U with an umlaut
    ROW "..##.##."
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##...##"
    ROW "..#####."
    ROW "........"

    HIGH_GLYPH 155                      ; cent
    ROW "....##.."
    ROW "....##.."
    ROW "..######"
    ROW ".##....."
    ROW ".##....."
    ROW "..######"
    ROW "....##.."
    ROW "....##.."

    HIGH_GLYPH 156                      ; pound
    ROW "...###.."
    ROW "..##.##."
    ROW "..##..#."
    ROW ".####..."
    ROW "..##...."
    ROW ".###..##"
    ROW ".######."
    ROW "........"

    HIGH_GLYPH 157                      ; yen
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW ".######."
    ROW "...##..."
    ROW ".######."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 158                      ; peseta
    ROW "#####..."
    ROW "##..##.."
    ROW "##..##.."
    ROW "#####.#."
    ROW "##...##."
    ROW "##..####"
    ROW "##...##."
    ROW "##...###"

    HIGH_GLYPH 159                      ; florin
    ROW "....###."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW ".###...."

    HIGH_GLYPH 160                      ; a with an acute accent
    ROW "....##.."
    ROW "...##..."
    ROW "..####.."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW "..######"
    ROW "........"

    HIGH_GLYPH 161                      ; i with an acute accent
    ROW "...##..."
    ROW "..##...."
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 162                      ; o with an acute accent
    ROW "....##.."
    ROW "...##..."
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 163                      ; u with an acute accent
    ROW "....##.."
    ROW "...##..."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..###.##"
    ROW "........"

    HIGH_GLYPH 164                      ; n with a tilde
    ROW "..###.##"
    ROW ".##.####"
    ROW "........"
    ROW ".##.###."
    ROW "..##..##"
    ROW "..##..##"
    ROW "..##..##"
    ROW "........"

    HIGH_GLYPH 165                      ; N with a tilde
    ROW ".###.##."
    ROW "##.####."
    ROW ".###..##"
    ROW ".####.##"
    ROW ".##.####"
    ROW ".##..###"
    ROW ".##...##"
    ROW "........"

    HIGH_GLYPH 166                      ; feminine ordinal
    ROW "..####.."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW "..###.##"
    ROW "........"
    ROW "########"
    ROW "........"

    HIGH_GLYPH 167                      ; masculine ordinal
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"
    ROW "########"
    ROW "........"

    HIGH_GLYPH 168                      ; inverted question mark
    ROW "........"
    ROW "...##..."
    ROW "........"
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW ".##..##."
    ROW "..####.."

    HIGH_GLYPH 169                      ; left corner of a not sign
    ROW "........"
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW ".##....."
    ROW ".##....."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 170                      ; not sign
    ROW "........"
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW ".....##."
    ROW ".....##."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 171                      ; one half
    ROW "##....##"
    ROW "##...##."
    ROW "##..##.."
    ROW "##.####."
    ROW "..##..##"
    ROW ".##..##."
    ROW "##..##.."
    ROW "....####"

    HIGH_GLYPH 172                      ; one quarter
    ROW "##....##"
    ROW "##...##."
    ROW "##..##.."
    ROW "##.##..."
    ROW "..##.###"
    ROW ".##.####"
    ROW "##..####"
    ROW "......##"

    HIGH_GLYPH 173                      ; inverted exclamation mark
    ROW "........"
    ROW "...##..."
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "..####.."
    ROW "...##..."

    HIGH_GLYPH 174                      ; left guillemet
    ROW "........"
    ROW "..##..##"
    ROW ".##..##."
    ROW "##..##.."
    ROW ".##..##."
    ROW "..##..##"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 175                      ; right guillemet
    ROW "........"
    ROW "##..##.."
    ROW ".##..##."
    ROW "..##..##"
    ROW ".##..##."
    ROW "##..##.."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 176                      ; light shade
    ROW "..#...#."
    ROW "#...#..."
    ROW "..#...#."
    ROW "#...#..."
    ROW "..#...#."
    ROW "#...#..."
    ROW "..#...#."
    ROW "#...#..."

    HIGH_GLYPH 177                      ; medium shade
    ROW ".#.#.#.#"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "#.#.#.#."
    ROW ".#.#.#.#"
    ROW "#.#.#.#."

    HIGH_GLYPH 178                      ; dark shade
    ROW "##.##.##"
    ROW ".###.###"
    ROW "##.##.##"
    ROW "###.###."
    ROW "##.##.##"
    ROW ".###.###"
    ROW "##.##.##"
    ROW "###.###."

    ; 179 to 218 are boxes' lines, single and double.
    HIGH_GLYPH 179
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 180
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "#####..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 181
    ROW "...##..."
    ROW "...##..."
    ROW "#####..."
    ROW "...##..."
    ROW "#####..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 182
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "####.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 183
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "#######."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 184
    ROW "........"
    ROW "........"
    ROW "#####..."
    ROW "...##..."
    ROW "#####..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 185
    ROW "..##.##."
    ROW "..##.##."
    ROW "####.##."
    ROW ".....##."
    ROW "####.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 186
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 187
    ROW "........"
    ROW "........"
    ROW "#######."
    ROW ".....##."
    ROW "####.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 188
    ROW "..##.##."
    ROW "..##.##."
    ROW "####.##."
    ROW ".....##."
    ROW "#######."
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 189
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "#######."
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 190
    ROW "...##..."
    ROW "...##..."
    ROW "#####..."
    ROW "...##..."
    ROW "#####..."
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 191
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "#####..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 192
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...#####"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 193
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 194
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 195
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...#####"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 196
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 197
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "########"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 198
    ROW "...##..."
    ROW "...##..."
    ROW "...#####"
    ROW "...##..."
    ROW "...#####"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 199
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.###"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 200
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.###"
    ROW "..##...."
    ROW "..######"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 201
    ROW "........"
    ROW "........"
    ROW "..######"
    ROW "..##...."
    ROW "..##.###"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 202
    ROW "..##.##."
    ROW "..##.##."
    ROW "####.###"
    ROW "........"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 203
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "........"
    ROW "####.###"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 204
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.###"
    ROW "..##...."
    ROW "..##.###"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 205
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "........"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 206
    ROW "..##.##."
    ROW "..##.##."
    ROW "####.###"
    ROW "........"
    ROW "####.###"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 207
    ROW "...##..."
    ROW "...##..."
    ROW "########"
    ROW "........"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 208
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 209
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "........"
    ROW "########"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 210
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 211
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..######"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 212
    ROW "...##..."
    ROW "...##..."
    ROW "...#####"
    ROW "...##..."
    ROW "...#####"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 213
    ROW "........"
    ROW "........"
    ROW "...#####"
    ROW "...##..."
    ROW "...#####"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 214
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "..######"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 215
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "########"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."

    HIGH_GLYPH 216
    ROW "...##..."
    ROW "...##..."
    ROW "########"
    ROW "...##..."
    ROW "########"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 217
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "#####..."
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 218
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "...#####"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    HIGH_GLYPH 219                      ; a full block
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"

    HIGH_GLYPH 220                      ; a lower half block
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"

    HIGH_GLYPH 221                      ; a left half block
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."

    HIGH_GLYPH 222                      ; a right half block
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"

    HIGH_GLYPH 223                      ; an upper half block
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 224                      ; alpha
    ROW "........"
    ROW "........"
    ROW "..###.##"
    ROW ".##.###."
    ROW ".##..#.."
    ROW ".##.###."
    ROW "..###.##"
    ROW "........"

    HIGH_GLYPH 225                      ; beta
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##.###."
    ROW ".##....."

    HIGH_GLYPH 226                      ; Gamma
    ROW ".#######"
    ROW "..##..##"
    ROW "..##...#"
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW ".####..."
    ROW "........"

    HIGH_GLYPH 227                      ; pi
    ROW "........"
    ROW "........"
    ROW ".#######"
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##..##"
    ROW "........"

    HIGH_GLYPH 228                      ; Sigma
    ROW ".######."
    ROW ".##..##."
    ROW "..##...."
    ROW "...##..."
    ROW "..##...."
    ROW ".##..##."
    ROW ".######."
    ROW "........"

    HIGH_GLYPH 229                      ; sigma
    ROW "........"
    ROW "........"
    ROW "..######"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 230                      ; mu
    ROW "........"
    ROW "........"
    ROW "..##..##"
    ROW "..##..##"
    ROW "..##..##"
    ROW "..##..##"
    ROW "..#####."
    ROW ".##....."

    HIGH_GLYPH 231                      ; tau
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW "#..##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    HIGH_GLYPH 232                      ; Phi
    ROW ".######."
    ROW "...##..."
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "...##..."
    ROW ".######."

    HIGH_GLYPH 233                      ; Theta
    ROW "...###.."
    ROW "..##.##."
    ROW ".##...##"
    ROW ".#######"
    ROW ".##...##"
    ROW "..##.##."
    ROW "...###.."
    ROW "........"

    HIGH_GLYPH 234                      ; Omega
    ROW "..####.."
    ROW ".##..##."
    ROW "##....##"
    ROW "##....##"
    ROW "##....##"
    ROW ".##..##."
    ROW "###..###"
    ROW "........"

    HIGH_GLYPH 235                      ; delta
    ROW "....###."
    ROW "...##..."
    ROW "....##.."
    ROW "..#####."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    HIGH_GLYPH 236                      ; infinity
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW "##.##.##"
    ROW "##.##.##"
    ROW ".######."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 237                      ; phi
    ROW "........"
    ROW "......##"
    ROW "..#####."
    ROW ".##..###"
    ROW ".##.#.##"
    ROW ".###..##"
    ROW "..#####."
    ROW ".##....."

    HIGH_GLYPH 238                      ; epsilon
    ROW "...###.."
    ROW "..##...."
    ROW ".##....."
    ROW ".#####.."
    ROW ".##....."
    ROW "..##...."
    ROW "...###.."
    ROW "........"

    HIGH_GLYPH 239                      ; intersection
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"

    HIGH_GLYPH 240                      ; identical to
    ROW "........"
    ROW ".######."
    ROW "........"
    ROW ".######."
    ROW "........"
    ROW ".######."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 241                      ; plus or minus
    ROW "........"
    ROW "...##..."
    ROW ".######."
    ROW "...##..."
    ROW "........"
    ROW ".######."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 242                      ; greater or equal
    ROW "..##...."
    ROW "...##..."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW ".######."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 243                      ; less or equal
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW "...##..."
    ROW "....##.."
    ROW ".######."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 244                      ; top of an integral
    ROW ".....###"
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."

    HIGH_GLYPH 245                      ; bottom of an integral
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW ".##.##.."
    ROW ".##.##.."
    ROW "..###..."

    HIGH_GLYPH 246                      ; division sign
    ROW "...##..."
    ROW "...##..."
    ROW "........"
    ROW ".######."
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    HIGH_GLYPH 247                      ; about equal
    ROW "........"
    ROW "..###.##"
    ROW ".##.###."
    ROW "........"
    ROW "..###.##"
    ROW ".##.###."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 248                      ; degree
    ROW "...###.."
    ROW "..##.##."
    ROW "..##.##."
    ROW "...###.."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 249                      ; a dot
    ROW "........"
    ROW "...###.."
    ROW "...###.."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 250                      ; a small dot
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 251                      ; square root
    ROW "....####"
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "###.##.."
    ROW ".##.##.."
    ROW "..####.."
    ROW "...###.."

    HIGH_GLYPH 252                      ; superscript n
    ROW "..####.."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 253                      ; superscript 2
    ROW "..###..."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW "..####.."
    ROW "........"
    ROW "........"
    ROW "........"

    HIGH_GLYPH 254                      ; a small square
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW "..####.."
    ROW "..####.."
    ROW "..####.."
    ROW "........"
    ROW "........"

    HIGH_GLYPH 255                      ; a blank
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
