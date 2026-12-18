;; COMMODORE 64 CHARACTER ROM 901225-01
;;
;; The 64's VIC-II draws its text from a 4K character ROM: two sets of 128 characters, eight bytes each, one a
;; scanline from the top of the cell, each set followed by its reversed copy. Bit 7 of a row is its leftmost dot
;; and a lit dot is 1. The VIC-II has no reverse of its own, so the 64's screen editor stores a reversed character as
;; its code plus $80, which is the copy.
;;
;;   $000-$3FF  the first set, capitals and graphics: $00 @, $01-$1A A-Z, $1B-$1F [ £ ] ↑ ←, $20-$3F space, signs
;;              and digits, $40-$7F graphics
;;   $400-$7FF  the first set reversed
;;   $800-$BFF  the second set: as the first, but $01-$1A a-z and $41-$5A A-Z, with four other graphics at $5E,
;;              $5F, $69 and $7A
;;   $C00-$FFF  the second set reversed
;;
;; The VIC-II sees the ROM at $1000-$1FFF and $9000-$9FFF of its banks 0 and 2, and the processor at $D000-$DFFF
;; when the 6510's port maps it in; bit 1 of the VIC-II's memory pointers ($D018) picks the set. SHIFT and the
;; Commodore key together switch between them.
;;
;; The sets are the VIC-20's (the 2001-N's with £ at $1C, in the shared ../CharacterGenerator.asm), character for
;; character, drawn again for the 64's screen: most strokes are two dots wide, so that a character stays sharp on a
;; television. Each code holds the same character, so the macros below have the same shape as the PET's.
;;
;; One byte is not the reverse of its character: the sixth row of the reversed @ in each set ($405 and $C05) is
;; $99, the reverse of ".##..##.", where the @'s own row, ".##...#.", reversed would be $9D. <AtSign> draws it.
;;
;; The 128's character ROM, 390059-01, is twice as long: this ROM for C64 mode, then the 128's own 4K, which is the same
;; but for sixteen lowercase letters drawn again, b c d e f h i j k l m s t u w y (the Redrawn branches of LOWERCASE);
;; and in its second set's reversed copy the @'s sixth row is the true reverse, $9D at $1C05 (the first set's, $1405, is
;; still $99). C128 = 1 builds it (the root in ../C128/CharacterGenerator.asm); 0, the default, builds 901225-01.
;;
;; Maintained by hand; C64RomSourceTests and C128RomSourceTests check that it assembles byte-identically.

.ifndef C128
C128 = 0
.endif

; 1 while ROW draws a set's reversed copy, with each dot lit and dark the other way round.
Reversed .set 0

; 1 while LOWERCASE draws the 128's letters, in the second half of 390059-01.
Redrawn .set 0

;; Starts a character: checks that it lands in its place in the set.
;;
;; Parameters: code = the character's code in its set, $00-$7F
;; See: <ROW>
.macro GLYPH code
    .assert ((* >> 3) & $7F) = (code), "A GLYPH is out of order."
.endmacro

;; One row of dots: eight characters from left to right, # for a lit dot and . for a dark one; while a reversed copy
;; is drawn, each dot is the other way round.
;;
;; Parameters: dots = the row
.macro ROW dots
    .assert .strlen(dots) = 8, "A ROW has eight dots."
.if Reversed
    .byte $FF ^ (((.strat(dots, 0) = '#') << 7) | ((.strat(dots, 1) = '#') << 6) | ((.strat(dots, 2) = '#') << 5) | ((.strat(dots, 3) = '#') << 4) | ((.strat(dots, 4) = '#') << 3) | ((.strat(dots, 5) = '#') << 2) | ((.strat(dots, 6) = '#') << 1) | (.strat(dots, 7) = '#'))
.else
    .byte ((.strat(dots, 0) = '#') << 7) | ((.strat(dots, 1) = '#') << 6) | ((.strat(dots, 2) = '#') << 5) | ((.strat(dots, 3) = '#') << 4) | ((.strat(dots, 4) = '#') << 3) | ((.strat(dots, 5) = '#') << 2) | ((.strat(dots, 6) = '#') << 1) | (.strat(dots, 7) = '#')
.endif
.endmacro

;; The @, the first character of each set. In the reversed copies its sixth row is drawn as ".##..##." would be,
;; reversed: the ROM's one byte that is not the reverse of its character; but not in the 128's second set.
;;
;; Parameters: second = 1 in the second set, 0 in the first
.macro AtSign second
    GLYPH $00    ; @
    ROW "..####.."
    ROW ".##..##."
    ROW ".##.###."
    ROW ".##.###."
    ROW ".##....."
.if Reversed && (Redrawn = 0 || (second) = 0)
    ROW ".##..##."
.else
    ROW ".##...#."
.endif
    ROW "..####.."
    ROW "........"
.endmacro

;; The capitals A-Z.
;;
;; Parameters: first = the code of A
.macro UPPERCASE first
    GLYPH first    ; A
    ROW "...##..."
    ROW "..####.."
    ROW ".##..##."
    ROW ".######."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"

    GLYPH first + 1    ; B
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW "........"

    GLYPH first + 2    ; C
    ROW "..####.."
    ROW ".##..##."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH first + 3    ; D
    ROW ".####..."
    ROW ".##.##.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##.##.."
    ROW ".####..."
    ROW "........"

    GLYPH first + 4    ; E
    ROW ".######."
    ROW ".##....."
    ROW ".##....."
    ROW ".####..."
    ROW ".##....."
    ROW ".##....."
    ROW ".######."
    ROW "........"

    GLYPH first + 5    ; F
    ROW ".######."
    ROW ".##....."
    ROW ".##....."
    ROW ".####..."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW "........"

    GLYPH first + 6    ; G
    ROW "..####.."
    ROW ".##..##."
    ROW ".##....."
    ROW ".##.###."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH first + 7    ; H
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".######."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"

    GLYPH first + 8    ; I
    ROW "..####.."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"

    GLYPH first + 9    ; J
    ROW "...####."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW ".##.##.."
    ROW "..###..."
    ROW "........"

    GLYPH first + 10    ; K
    ROW ".##..##."
    ROW ".##.##.."
    ROW ".####..."
    ROW ".###...."
    ROW ".####..."
    ROW ".##.##.."
    ROW ".##..##."
    ROW "........"

    GLYPH first + 11    ; L
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".######."
    ROW "........"

    GLYPH first + 12    ; M
    ROW ".##...##"
    ROW ".###.###"
    ROW ".#######"
    ROW ".##.#.##"
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##...##"
    ROW "........"

    GLYPH first + 13    ; N
    ROW ".##..##."
    ROW ".###.##."
    ROW ".######."
    ROW ".######."
    ROW ".##.###."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"

    GLYPH first + 14    ; O
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH first + 15    ; P
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW "........"

    GLYPH first + 16    ; Q
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "....###."
    ROW "........"

    GLYPH first + 17    ; R
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".####..."
    ROW ".##.##.."
    ROW ".##..##."
    ROW "........"

    GLYPH first + 18    ; S
    ROW "..####.."
    ROW ".##..##."
    ROW ".##....."
    ROW "..####.."
    ROW ".....##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH first + 19    ; T
    ROW ".######."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    GLYPH first + 20    ; U
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH first + 21    ; V
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "...##..."
    ROW "........"

    GLYPH first + 22    ; W
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##...##"
    ROW ".##.#.##"
    ROW ".#######"
    ROW ".###.###"
    ROW ".##...##"
    ROW "........"

    GLYPH first + 23    ; X
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "...##..."
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"

    GLYPH first + 24    ; Y
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    GLYPH first + 25    ; Z
    ROW ".######."
    ROW ".....##."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW ".######."
    ROW "........"
.endmacro

;; The lowercase letters a-z, with the 128's sixteen redrawn ones while Redrawn is 1.
;;
;; Parameters: first = the code of a
.macro LOWERCASE first
    GLYPH first    ; a
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW "..#####."
    ROW "........"

    GLYPH first + 1    ; b
.if Redrawn
    ROW ".##....."
    ROW ".##....."
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW "........"
.else
    ROW "........"
    ROW ".##....."
    ROW ".##....."
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW "........"
.endif

    GLYPH first + 2    ; c
.if Redrawn
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW ".##..##."
    ROW ".##....."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"
.else
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW "..####.."
    ROW "........"
.endif

    GLYPH first + 3    ; d
.if Redrawn
    ROW ".....##."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW "........"
.else
    ROW "........"
    ROW ".....##."
    ROW ".....##."
    ROW "..#####."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW "........"
.endif

    GLYPH first + 4    ; e
.if Redrawn
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW ".##..##."
    ROW ".######."
    ROW ".##....."
    ROW "..#####."
    ROW "........"
.else
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW ".##..##."
    ROW ".######."
    ROW ".##....."
    ROW "..####.."
    ROW "........"
.endif

    GLYPH first + 5    ; f
.if Redrawn
    ROW "...###.."
    ROW "..##.##."
    ROW "..##...."
    ROW ".####..."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "........"
.else
    ROW "........"
    ROW "....###."
    ROW "...##..."
    ROW "..#####."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"
.endif

    GLYPH first + 6    ; g
    ROW "........"
    ROW "........"
    ROW "..#####."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW ".....##."
    ROW ".#####.."

    GLYPH first + 7    ; h
.if Redrawn
    ROW ".##....."
    ROW ".##....."
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"
.else
    ROW "........"
    ROW ".##....."
    ROW ".##....."
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"
.endif

    GLYPH first + 8    ; i
.if Redrawn
    ROW "...##..."
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"
.else
    ROW "........"
    ROW "...##..."
    ROW "........"
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"
.endif

    GLYPH first + 9    ; j
.if Redrawn
    ROW ".....##."
    ROW "........"
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW ".##..##."
    ROW "..####.."
.else
    ROW "........"
    ROW ".....##."
    ROW "........"
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW "..####.."
.endif

    GLYPH first + 10    ; k
.if Redrawn
    ROW ".##....."
    ROW ".##....."
    ROW ".##..##."
    ROW ".##.##.."
    ROW ".####..."
    ROW ".#####.."
    ROW ".##..##."
    ROW "........"
.else
    ROW "........"
    ROW ".##....."
    ROW ".##....."
    ROW ".##.##.."
    ROW ".####..."
    ROW ".##.##.."
    ROW ".##..##."
    ROW "........"
.endif

    GLYPH first + 11    ; l
.if Redrawn
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"
.else
    ROW "........"
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"
.endif

    GLYPH first + 12    ; m
.if Redrawn
    ROW "........"
    ROW "........"
    ROW ".##...##"
    ROW ".###.###"
    ROW ".#######"
    ROW ".##.#.##"
    ROW ".##...##"
    ROW "........"
.else
    ROW "........"
    ROW "........"
    ROW ".##..##."
    ROW ".#######"
    ROW ".#######"
    ROW ".##.#.##"
    ROW ".##...##"
    ROW "........"
.endif

    GLYPH first + 13    ; n
    ROW "........"
    ROW "........"
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"

    GLYPH first + 14    ; o
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH first + 15    ; p
    ROW "........"
    ROW "........"
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".#####.."
    ROW ".##....."
    ROW ".##....."

    GLYPH first + 16    ; q
    ROW "........"
    ROW "........"
    ROW "..#####."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW ".....##."
    ROW ".....##."

    GLYPH first + 17    ; r
    ROW "........"
    ROW "........"
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW "........"

    GLYPH first + 18    ; s
.if Redrawn
    ROW "........"
    ROW "........"
    ROW "..####.."
    ROW ".##....."
    ROW "..####.."
    ROW ".....##."
    ROW ".#####.."
    ROW "........"
.else
    ROW "........"
    ROW "........"
    ROW "..#####."
    ROW ".##....."
    ROW "..####.."
    ROW ".....##."
    ROW ".#####.."
    ROW "........"
.endif

    GLYPH first + 19    ; t
.if Redrawn
    ROW "..##...."
    ROW "..##...."
    ROW "######.."
    ROW "..##...."
    ROW "..##...."
    ROW "..##.##."
    ROW "...###.."
    ROW "........"
.else
    ROW "........"
    ROW "...##..."
    ROW ".######."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "....###."
    ROW "........"
.endif

    GLYPH first + 20    ; u
.if Redrawn
    ROW "........"
    ROW "........"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"
.else
    ROW "........"
    ROW "........"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW "........"
.endif

    GLYPH first + 21    ; v
    ROW "........"
    ROW "........"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "...##..."
    ROW "........"

    GLYPH first + 22    ; w
.if Redrawn
    ROW "........"
    ROW "........"
    ROW ".##...##"
    ROW ".##.#.##"
    ROW ".#######"
    ROW "..##.##."
    ROW "..#...#."
    ROW "........"
.else
    ROW "........"
    ROW "........"
    ROW ".##...##"
    ROW ".##.#.##"
    ROW ".#######"
    ROW "..#####."
    ROW "..##.##."
    ROW "........"
.endif

    GLYPH first + 23    ; x
    ROW "........"
    ROW "........"
    ROW ".##..##."
    ROW "..####.."
    ROW "...##..."
    ROW "..####.."
    ROW ".##..##."
    ROW "........"

    GLYPH first + 24    ; y
.if Redrawn
    ROW "........"
    ROW "........"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW ".....##."
    ROW ".#####.."
.else
    ROW "........"
    ROW "........"
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW "....##.."
    ROW ".####..."
.endif

    GLYPH first + 25    ; z
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW ".######."
    ROW "........"
.endmacro

;; [ £ ] ↑ ←, the space, and the signs and digits of ASCII's $21-$3F, at the same codes in both sets.
.macro SIGNS
    GLYPH $1B    ; [
    ROW "..####.."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..####.."
    ROW "........"

    GLYPH $1C    ; £
    ROW "....##.."
    ROW "...#..#."
    ROW "..##...."
    ROW ".#####.."
    ROW "..##...."
    ROW ".##...#."
    ROW "######.."
    ROW "........"

    GLYPH $1D    ; ]
    ROW "..####.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "..####.."
    ROW "........"

    GLYPH $1E    ; ↑
    ROW "........"
    ROW "...##..."
    ROW "..####.."
    ROW ".######."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $1F    ; ←
    ROW "........"
    ROW "...#...."
    ROW "..##...."
    ROW ".#######"
    ROW ".#######"
    ROW "..##...."
    ROW "...#...."
    ROW "........"

    GLYPH $20    ; space
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $21    ; !
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "........"

    GLYPH $22    ; "
    ROW ".##..##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $23    ; #
    ROW ".##..##."
    ROW ".##..##."
    ROW "########"
    ROW ".##..##."
    ROW "########"
    ROW ".##..##."
    ROW ".##..##."
    ROW "........"

    GLYPH $24    ; $
    ROW "...##..."
    ROW "..#####."
    ROW ".##....."
    ROW "..####.."
    ROW ".....##."
    ROW ".#####.."
    ROW "...##..."
    ROW "........"

    GLYPH $25    ; %
    ROW ".##...#."
    ROW ".##..##."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW ".##..##."
    ROW ".#...##."
    ROW "........"

    GLYPH $26    ; &
    ROW "..####.."
    ROW ".##..##."
    ROW "..####.."
    ROW "..###..."
    ROW ".##..###"
    ROW ".##..##."
    ROW "..######"
    ROW "........"

    GLYPH $27    ; '
    ROW ".....##."
    ROW "....##.."
    ROW "...##..."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $28    ; (
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "...##..."
    ROW "....##.."
    ROW "........"

    GLYPH $29    ; )
    ROW "..##...."
    ROW "...##..."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW "........"

    GLYPH $2A    ; *
    ROW "........"
    ROW ".##..##."
    ROW "..####.."
    ROW "########"
    ROW "..####.."
    ROW ".##..##."
    ROW "........"
    ROW "........"

    GLYPH $2B    ; +
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW ".######."
    ROW "...##..."
    ROW "...##..."
    ROW "........"
    ROW "........"

    GLYPH $2C    ; ,
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "..##...."

    GLYPH $2D    ; -
    ROW "........"
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $2E    ; .
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    GLYPH $2F    ; /
    ROW "........"
    ROW "......##"
    ROW ".....##."
    ROW "....##.."
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW "........"

    GLYPH $30    ; 0
    ROW "..####.."
    ROW ".##..##."
    ROW ".##.###."
    ROW ".###.##."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH $31    ; 1
    ROW "...##..."
    ROW "...##..."
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW ".######."
    ROW "........"

    GLYPH $32    ; 2
    ROW "..####.."
    ROW ".##..##."
    ROW ".....##."
    ROW "....##.."
    ROW "..##...."
    ROW ".##....."
    ROW ".######."
    ROW "........"

    GLYPH $33    ; 3
    ROW "..####.."
    ROW ".##..##."
    ROW ".....##."
    ROW "...###.."
    ROW ".....##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH $34    ; 4
    ROW ".....##."
    ROW "....###."
    ROW "...####."
    ROW ".##..##."
    ROW ".#######"
    ROW ".....##."
    ROW ".....##."
    ROW "........"

    GLYPH $35    ; 5
    ROW ".######."
    ROW ".##....."
    ROW ".#####.."
    ROW ".....##."
    ROW ".....##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH $36    ; 6
    ROW "..####.."
    ROW ".##..##."
    ROW ".##....."
    ROW ".#####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH $37    ; 7
    ROW ".######."
    ROW ".##..##."
    ROW "....##.."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "........"

    GLYPH $38    ; 8
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH $39    ; 9
    ROW "..####.."
    ROW ".##..##."
    ROW ".##..##."
    ROW "..#####."
    ROW ".....##."
    ROW ".##..##."
    ROW "..####.."
    ROW "........"

    GLYPH $3A    ; :
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "........"
    ROW "........"

    GLYPH $3B    ; ;
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "........"
    ROW "........"
    ROW "...##..."
    ROW "...##..."
    ROW "..##...."

    GLYPH $3C    ; <
    ROW "....###."
    ROW "...##..."
    ROW "..##...."
    ROW ".##....."
    ROW "..##...."
    ROW "...##..."
    ROW "....###."
    ROW "........"

    GLYPH $3D    ; =
    ROW "........"
    ROW "........"
    ROW ".######."
    ROW "........"
    ROW ".######."
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $3E    ; >
    ROW ".###...."
    ROW "...##..."
    ROW "....##.."
    ROW ".....##."
    ROW "....##.."
    ROW "...##..."
    ROW ".###...."
    ROW "........"

    GLYPH $3F    ; ?
    ROW "..####.."
    ROW ".##..##."
    ROW ".....##."
    ROW "....##.."
    ROW "...##..."
    ROW "........"
    ROW "...##..."
    ROW "........"
.endmacro

;; The graphics, $40-$7F, typed with SHIFT.
;;
;; Remarks: in the second set, $41-$5A hold the capitals instead, and $5E, $5F, $69 and $7A other graphics.
;; Parameters: second = 1 for the second set
.macro GRAPHICS second
    GLYPH $40
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

.if second
    UPPERCASE $41
.else
    GLYPH $41
    ROW "....#..."
    ROW "...###.."
    ROW "..#####."
    ROW ".#######"
    ROW ".#######"
    ROW "...###.."
    ROW "..#####."
    ROW "........"

    GLYPH $42
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $43
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $44
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $45
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $46
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"

    GLYPH $47
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."
    ROW "..##...."

    GLYPH $48
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."
    ROW "....##.."

    GLYPH $49
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "###....."
    ROW "####...."
    ROW "..###..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $4A
    ROW "...##..."
    ROW "...##..."
    ROW "...###.."
    ROW "....####"
    ROW ".....###"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $4B
    ROW "...##..."
    ROW "...##..."
    ROW "..###..."
    ROW "####...."
    ROW "###....."
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $4C
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "########"
    ROW "########"

    GLYPH $4D
    ROW "##......"
    ROW "###....."
    ROW ".###...."
    ROW "..###..."
    ROW "...###.."
    ROW "....###."
    ROW ".....###"
    ROW "......##"

    GLYPH $4E
    ROW "......##"
    ROW ".....###"
    ROW "....###."
    ROW "...###.."
    ROW "..###..."
    ROW ".###...."
    ROW "###....."
    ROW "##......"

    GLYPH $4F
    ROW "########"
    ROW "########"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"

    GLYPH $50
    ROW "########"
    ROW "########"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"

    GLYPH $51
    ROW "........"
    ROW "..####.."
    ROW ".######."
    ROW ".######."
    ROW ".######."
    ROW ".######."
    ROW "..####.."
    ROW "........"

    GLYPH $52
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "........"

    GLYPH $53
    ROW "..##.##."
    ROW ".#######"
    ROW ".#######"
    ROW ".#######"
    ROW "..#####."
    ROW "...###.."
    ROW "....#..."
    ROW "........"

    GLYPH $54
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."
    ROW ".##....."

    GLYPH $55
    ROW "........"
    ROW "........"
    ROW "........"
    ROW ".....###"
    ROW "....####"
    ROW "...###.."
    ROW "...##..."
    ROW "...##..."

    GLYPH $56
    ROW "##....##"
    ROW "###..###"
    ROW ".######."
    ROW "..####.."
    ROW "..####.."
    ROW ".######."
    ROW "###..###"
    ROW "##....##"

    GLYPH $57
    ROW "........"
    ROW "..####.."
    ROW ".######."
    ROW ".##..##."
    ROW ".##..##."
    ROW ".######."
    ROW "..####.."
    ROW "........"

    GLYPH $58
    ROW "...##..."
    ROW "...##..."
    ROW ".##..##."
    ROW ".##..##."
    ROW "...##..."
    ROW "...##..."
    ROW "..####.."
    ROW "........"

    GLYPH $59
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."
    ROW ".....##."

    GLYPH $5A
    ROW "....#..."
    ROW "...###.."
    ROW "..#####."
    ROW ".#######"
    ROW "..#####."
    ROW "...###.."
    ROW "....#..."
    ROW "........"
.endif

    GLYPH $5B
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "########"
    ROW "########"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $5C
    ROW "##......"
    ROW "##......"
    ROW "..##...."
    ROW "..##...."
    ROW "##......"
    ROW "##......"
    ROW "..##...."
    ROW "..##...."

    GLYPH $5D
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

.if second
    GLYPH $5E
    ROW "..##..##"
    ROW "..##..##"
    ROW "##..##.."
    ROW "##..##.."
    ROW "..##..##"
    ROW "..##..##"
    ROW "##..##.."
    ROW "##..##.."
.else
    GLYPH $5E
    ROW "........"
    ROW "........"
    ROW "......##"
    ROW "..#####."
    ROW ".###.##."
    ROW "..##.##."
    ROW "..##.##."
    ROW "........"
.endif

.if second
    GLYPH $5F
    ROW "..##..##"
    ROW "#..##..#"
    ROW "##..##.."
    ROW ".##..##."
    ROW "..##..##"
    ROW "#..##..#"
    ROW "##..##.."
    ROW ".##..##."
.else
    GLYPH $5F
    ROW "########"
    ROW ".#######"
    ROW "..######"
    ROW "...#####"
    ROW "....####"
    ROW ".....###"
    ROW "......##"
    ROW ".......#"
.endif

    GLYPH $60
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $61
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."

    GLYPH $62
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "########"

    GLYPH $63
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $64
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"

    GLYPH $65
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"

    GLYPH $66
    ROW "##..##.."
    ROW "##..##.."
    ROW "..##..##"
    ROW "..##..##"
    ROW "##..##.."
    ROW "##..##.."
    ROW "..##..##"
    ROW "..##..##"

    GLYPH $67
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"

    GLYPH $68
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "##..##.."
    ROW "##..##.."
    ROW "..##..##"
    ROW "..##..##"

.if second
    GLYPH $69
    ROW "##..##.."
    ROW "#..##..#"
    ROW "..##..##"
    ROW ".##..##."
    ROW "##..##.."
    ROW "#..##..#"
    ROW "..##..##"
    ROW ".##..##."
.else
    GLYPH $69
    ROW "########"
    ROW "#######."
    ROW "######.."
    ROW "#####..."
    ROW "####...."
    ROW "###....."
    ROW "##......"
    ROW "#......."
.endif

    GLYPH $6A
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"

    GLYPH $6B
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...#####"
    ROW "...#####"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $6C
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"

    GLYPH $6D
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "...#####"
    ROW "...#####"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $6E
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "#####..."
    ROW "#####..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $6F
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"

    GLYPH $70
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "...#####"
    ROW "...#####"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $71
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $72
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $73
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "#####..."
    ROW "#####..."
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."

    GLYPH $74
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"

    GLYPH $75
    ROW "###....."
    ROW "###....."
    ROW "###....."
    ROW "###....."
    ROW "###....."
    ROW "###....."
    ROW "###....."
    ROW "###....."

    GLYPH $76
    ROW ".....###"
    ROW ".....###"
    ROW ".....###"
    ROW ".....###"
    ROW ".....###"
    ROW ".....###"
    ROW ".....###"
    ROW ".....###"

    GLYPH $77
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $78
    ROW "########"
    ROW "########"
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $79
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "########"
    ROW "########"
    ROW "########"

.if second
    GLYPH $7A
    ROW ".......#"
    ROW "......##"
    ROW ".....##."
    ROW ".##.##.."
    ROW ".####..."
    ROW ".###...."
    ROW ".##....."
    ROW "........"
.else
    GLYPH $7A
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "......##"
    ROW "########"
    ROW "########"
.endif

    GLYPH $7B
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."

    GLYPH $7C
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $7D
    ROW "...##..."
    ROW "...##..."
    ROW "...##..."
    ROW "#####..."
    ROW "#####..."
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $7E
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    GLYPH $7F
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "####...."
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
.endmacro


.org $0000

;; The first set, capitals and graphics.
.macro FirstSet
    AtSign 0
    UPPERCASE $01
    SIGNS
    GRAPHICS 0
.endmacro

;; The second set, with lowercase.
.macro SecondSet
    AtSign 1
    LOWERCASE $01
    SIGNS
    GRAPHICS 1
.endmacro

;; The 64's four sets: $000-$7FF the first set and its reversed copy, $800-$FFF the second set and its copy.
.macro FourSets
    FirstSet
Reversed .set 1
    FirstSet
Reversed .set 0
    SecondSet
Reversed .set 1
    SecondSet
Reversed .set 0
.endmacro

    FourSets

.if C128
; $1000-$1FFF: the 128's own sets, with the letters drawn again.
Redrawn .set 1
    FourSets
Redrawn .set 0

.assert * = $2000, "The 128's character ROM is 8K."
.else
.assert * = $1000, "The 64's character ROM is 4K."
.endif
