; retrocore: style=strict
;; LISA FLOPPY DISK CONTROLLER ROM (341-0290-B, $1000-$1FFF)
;;
;; The Lisa 2's floppy disk controller program, for its single-sided 400K Sony drive. FloppyRom.Program.asm holds the
;; program, shared with Sun Remarketing's ROM for its 800K drive (SunFloppyRom.asm).
;;
;; Maintained by hand. LisaChipSourceTests check that it assembles byte-identically to the ROM (MAME's 341-0290-b).

;; Whether this is Sun Remarketing's build, 0: the build switch of `FloppyRom.Program.asm`.
SUN_800K = 0

.cpu Mos6502

.include "FloppyRom.Program.asm"
