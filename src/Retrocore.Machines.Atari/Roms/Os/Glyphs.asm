;; THE CHARACTER SETS' MACROS
;;
;; A character set is 128 characters of 8 rows, in ANTIC's internal order, on a 1K boundary. Each character is a
;; <GLYPH> and eight <ROW>s.

;; Starts a character: checks that it lands at its place in the set.
;;
;; Parameters: code = the character's internal code, $00-$7F
;; See: <ROW>
.macro GLYPH code
    .assert (* & $03FF) = (code) * 8, "A GLYPH is out of order."
.endmacro

;; One row of dots: eight characters from left to right, # for a lit dot and . for a dark one.
;;
;; Parameters: dots = the row's dots
;; See: <GLYPH>
.macro ROW dots
    .assert .strlen(dots) = 8, "A ROW has eight dots."
    Lit .set ((.strat(dots, 0) = '#') << 7) | ((.strat(dots, 1) = '#') << 6) | ((.strat(dots, 2) = '#') << 5)
    Lit .set Lit | ((.strat(dots, 3) = '#') << 4) | ((.strat(dots, 4) = '#') << 3) | ((.strat(dots, 5) = '#') << 2)
    .byte Lit | ((.strat(dots, 6) = '#') << 1) | (.strat(dots, 7) = '#')
.endmacro
