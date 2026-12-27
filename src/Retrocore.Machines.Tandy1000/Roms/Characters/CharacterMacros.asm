; retrocore: style=strict

;; Macros that draw a character generator's characters, eight side by side.

;; Starts eight characters. Their <DOTS> follow, from the top row down.
;; Parameters: set = the set they belong to, a number, code = the first one's code
.macro CHARACTERS set, code
    DotSet: .set set
    DotCode: .set code
    DotRow: .set 0
.endmacro

;; One row of eight characters. It only keeps the dots, for <SET> to put them where the ROM has them.
;; Parameters: dots = each character's eight dots, # for a lit one and . for a dark one, with a space between characters
.macro DOTS dots
    .assert .strlen(dots) = 8 * 9 - 1, "A row has eight characters of eight dots."
    .repeat 8, character
        RowBits: .set 0
        .repeat 8, dot
            RowBits: .set (RowBits << 1) | (.strat(dots, character * 9 + dot) = '#')
        .endrepeat
        .ident(.sprintf("Dots%d_%d_%d", DotSet, DotCode + character, DotRow)) = RowBits
    .endrepeat
    DotRow: .set DotRow + 1
.endmacro

;; Takes characters from another set.
;; Parameters: set = the set that they belong to, a number, from = the set that has them, first = the first one's code,
;;     last = the last one's
.macro SAME set, from, first, last
    .repeat (last)-(first)+1, character
        .repeat ROWS, y
            DotCode: .set (first) + character
            .ifdef .ident(.sprintf("Dots%d_%d_%d", from, DotCode, y))
                .ident(.sprintf("Dots%d_%d_%d", set, DotCode, y)) = .ident(.sprintf("Dots%d_%d_%d", from, DotCode, y))
            .endif
        .endrepeat
    .endrepeat
.endmacro

;; Puts all 256 characters of a set in the ROM, row by row, and makes them <ROWS> rows high with 0s.
;; Parameters: set = the set, rows = how many rows it has
.macro SET set, rows
    .repeat rows, row
        .repeat 256, character
            .byte .ident(.sprintf("Dots%d_%d_%d", set, character, row))
        .endrepeat
    .endrepeat
    .res (ROWS-(rows))*256, 0
.endmacro
