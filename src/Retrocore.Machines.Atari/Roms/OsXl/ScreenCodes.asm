;; TEXT IN ANTIC'S CODES
;;
;; The macros that make a string's characters ANTIC's internal codes, for the self-test's texts.

;; Makes the strings after it ANTIC's internal codes: ASCII's capitals, digits and punctuation from $00, small letters
;; as capitals in inverse video, an underline as an inverse blank, and brackets as the bars at a key's sides.
;; See: <ASCII_CODES>
.macro SCREEN_CODES
.repeat $40, offset
.charmap $20 + offset, offset
.endrepeat
.repeat 26, letter
.charmap $61 + letter, $A1 + letter
.endrepeat
.charmap $5F, $80
.charmap $5B, $42
.charmap $5D, $56
.endmacro

;; Makes the strings after it ASCII again.
;; See: <SCREEN_CODES>
.macro ASCII_CODES
.repeat $80, code
.charmap code, code
.endrepeat
.endmacro
