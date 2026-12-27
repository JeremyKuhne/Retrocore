; retrocore: style=strict

;; THE KANJI AND OTHER CHARACTERS OF PANASONIC'S MSX2+ AND MSX TURBO R
;;
;; The 256K ROM with the shapes of 8,192 characters, 16 dots by 16, which the FS-A1WX (1988) and the FS-A1ST (1990)
;; have in common. The processor doesn't see it in memory: it writes a character's number to two ports and reads its 32
;; bytes from one, ports $D8 and $D9 for the first half of the ROM and $DA and $DB for the second.
;;
;; A character has four parts of eight bytes, a byte for each row and its left dot in bit 7: the upper left, the upper
;; right, the lower left and the lower right one.
;;
;; The characters are in the order of the Japanese standard JIS X 0208, which has a code of two bytes for each. There
;; are 96 for each first byte, of which the standard uses the 94 from $21 to $7E. The number of a character is:
;;
;; - From $2020: 96 * (first byte - $20) + second byte - $20.
;; - From $3020, the kanji of level 1: 1024 more, with $30 for the first $20.
;; - From $5020, the kanji of level 2: 4096 more, with $50.

; There is no program here. As the Z80 has only 64K of addresses, this is assembled for a processor that has more.
.cpu I8086
.org $00000

;; The bytes of a character.
CHARACTER_SIZE = 32

.include "Characters/KanjiMacros.asm"
.include "Characters/Signs.asm"
.include "Characters/Level1A.asm"
.include "Characters/Level1B.asm"
.include "Characters/Level2A.asm"
.include "Characters/Level2B.asm"
.include "Characters/Level2C.asm"

; retrocore: sdk-image=$0, $40000
