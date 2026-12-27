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

;; Puts eight rows of all 256 characters of a set in the ROM, character by character.
;; Parameters: set = the set, first = the first row, rows = how many rows from there it has, where 0s make eight
.macro SET set, first, rows
    .repeat 256, character
        .repeat rows, row
            .byte .ident(.sprintf("Dots%d_%d_%d", set, character, first + row))
        .endrepeat
        .res 8-(rows), 0
    .endrepeat
.endmacro
