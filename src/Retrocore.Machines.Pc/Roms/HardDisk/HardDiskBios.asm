; retrocore: style=strict

;; THE HARD DISK CARD'S ROM ($C8000-$C9FFF)
;;
;; The BIOS of Western Digital's hard disk controllers for the IBM PC XT and the machines like it, such as the
;; WD1002S-WX2: the "IDE Superbios", revision 2.0, of June 28, 1989. The PC's BIOS finds it by the bytes at its
;; start, and calls <Entry>, which adds the hard disks to interrupt $13, starts them by interrupt $19, and counts them
;; for the BIOS. A program in it, <Format>, formats a drive.
;;
;; A card may also be in another segment as the second controller. The ROM then uses the next four ports, so the code
;; asks for its own segment, and a label less <ROM_BASE> is an offset in it.
;;
;; The modules:
;;
;; - `Equates.asm`: the ports, the BIOS's variables, and the parameters of a drive.
;; - `Install.asm` ($C8000): the start, and the tables of the drives.
;; - `Services.asm` ($C8268): interrupts $13 and $19.
;; - `FormatData.asm`, `Format.asm` ($C8B60), `FormatInput.asm` ($C91A0) and `FormatTexts.asm` ($C94D0): the formatting
;;   program, its variables, how it reads a line, and its texts.

.cpu I8086
.org $C8000

.include "Equates.asm"
.include "FormatData.asm"
.include "Install.asm"
.include "Services.asm"
.include "Format.asm"
.include "FormatInput.asm"
.include "FormatTexts.asm"

; retrocore: sdk-image=$C8000, $2000
