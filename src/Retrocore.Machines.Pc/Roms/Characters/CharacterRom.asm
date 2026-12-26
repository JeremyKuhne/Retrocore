; retrocore: style=strict

;; THE CHARACTER GENERATOR OF THE IBM PC'S DISPLAY ADAPTERS (part 5788005)
;;
;; The 8K ROM is the same part on the Monochrome Display and Printer Adapter and on the Color/Graphics Adapter. No
;; program can read it. The adapter's address has the character's code, and three bits of the row:
;;
;; - $0000: the monochrome adapter's characters, rows 0 to 7, and at $0800 rows 8 to 13.
;; - $1000: the color adapter's characters of thin lines, and at $1800 its usual ones.
;;
;; The characters are those of code page 437. In the graphics modes the BIOS draws the first 128 from <Font> instead,
;; which PcBios.asm has.

.cpu I8086
.org $0000

.include "CharacterMacros.asm"

MONOCHROME = 0
THIN = 1
THICK = 2

.include "MonochromeCharacters.asm"
.include "ThinCharacters.asm"
.include "ThickCharacters.asm"

MonochromeTop:
    SET MONOCHROME, 0, 8
MonochromeBottom:
    SET MONOCHROME, 8, 6
ThinSet:
    SET THIN, 0, 8
ThickSet:
    SET THICK, 0, 8
