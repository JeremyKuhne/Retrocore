; retrocore: style=strict

;; HOW THE CHARACTERS ARE DRAWN
;;
;; Macros for characters of 16 dots by 16, six side by side.
;;
;; A line of text has two rows of a character's dots, so that it looks as it does on the screen: `'` is a dot in the
;; upper row, `.` one in the lower, `:` both, and a space none. These become numbers: bit 0 for the upper row, and bit 4
;; for the lower.

.charmap ' ', 0
.charmap $27, 1
.charmap '.', $10
.charmap ':', $11

;; Puts together eight dots across of two rows, the upper one in the low byte.
.define ROWS(left, right) (left & $0F) << 4 | right & $0F | (left & $F0 | right >> 4) << 8

;; Starts six characters. Their eight lines of <DotRows> follow, from the top down.
;; Parameters: code = the first one's code in JIS X 0208
.macro SixCharacters code
    .if code < $3000
        DotNumber: .set ((code >> 8) - $20) * 96 + (code & $FF) - $20
    .elseif code < $5000
        DotNumber: .set ((code >> 8) - $30) * 96 + (code & $FF) - $20 + 1024
    .else
        DotNumber: .set ((code >> 8) - $50) * 96 + (code & $FF) - $20 + 4096
    .endif
    DotLine: .set 0
.endmacro

;; Two rows of dots of six characters. It keeps them, as a word for each character's left half and one for its right,
;; with the upper row in the low byte. The eighth line puts all six in the ROM.
;; Parameters: row = each character's 16 dots, with a | between characters
.macro DotRows row
    .assert .strlen(row) = 6 * 17 - 1, "A line has six characters of 16 dots."
    .repeat 6, character
        ; Four dots across are a byte, with the upper row in its low half.
        At: .set character * 17
        Half: .set .strat(row, At) << 3 | .strat(row, At + 1) << 2 | .strat(row, At + 2) << 1 | .strat(row, At + 3)
        Rest: .set .strat(row, At + 4) << 3 | .strat(row, At + 5) << 2 | .strat(row, At + 6) << 1 | .strat(row, At + 7)
        .ident(.sprintf("Left%d_%d", character, DotLine)): .set ROWS Half, Rest
        At: .set At + 8
        Half: .set .strat(row, At) << 3 | .strat(row, At + 1) << 2 | .strat(row, At + 2) << 1 | .strat(row, At + 3)
        Rest: .set .strat(row, At + 4) << 3 | .strat(row, At + 5) << 2 | .strat(row, At + 6) << 1 | .strat(row, At + 7)
        .ident(.sprintf("Right%d_%d", character, DotLine)): .set ROWS Half, Rest
    .endrepeat
    DotLine: .set DotLine + 1
    .if DotLine = 8
        .assert * = DotNumber * CHARACTER_SIZE, "This is not the characters' place."
        .repeat 6, character
            HALF "Left", character, 0
            HALF "Right", character, 0
            HALF "Left", character, 4
            HALF "Right", character, 4
        .endrepeat
    .endif
.endmacro

;; Puts eight rows of eight dots in the ROM.
;; Parameters: side = "Left" or "Right", character = 0 to 5, line = the first of four lines
.macro HALF side, character, line
    .repeat 4, next
        .word .ident(.sprintf("%s%d_%d", side, character, line + next))
    .endrepeat
.endmacro
