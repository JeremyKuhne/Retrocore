; retrocore: style=strict

;; THE CHARACTER GENERATOR OF THE TANDY 1000'S AND THE 1000 SX'S VIDEO ARRAY
;;
;; The video array is a chip of Tandy's own that has these 16K inside, so no program can read them. The 6845's row
;; address and the character's code choose a byte. A set is <ROWS> times 256 bytes: first the first row of all 256
;; characters, then the second row, and so on. There are four sets of 4K, and a Tandy 1000 only shows the first:
;;
;; - $0000: nine rows, code page 437, the characters of an IBM PC.
;; - $1000: nine rows, with more letters of Europe, as in code page 850.
;; - $2000: 14 rows, code page 437.
;; - $3000: 14 rows, with more letters of Europe.
;;
;; In the graphics modes the BIOS draws its own shapes, which its `Font.asm` and `HighFont.asm` have.

.cpu I8086
.org $0000

;; The rows that each set has room for.
ROWS = 16

.include "CharacterMacros.asm"

LOW = 0
LOW_EUROPE = 1
HIGH = 2
HIGH_EUROPE = 3

.include "LowCharacters.asm"
.include "HighCharacters.asm"
.include "EuropeanCharacters.asm"

LowSet:
    SET LOW, 9
LowEuropeSet:
    SET LOW_EUROPE, 9
HighSet:
    SET HIGH, 14
HighEuropeSet:
    SET HIGH_EUROPE, 14
