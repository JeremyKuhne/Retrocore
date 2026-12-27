; retrocore: style=strict

;; The rows of dots that <Font> and <HighFont> are drawn with.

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
