; retrocore: style=strict
;; SUN REMARKETING'S LISA FLOPPY DISK CONTROLLER ROM (341-8003-B, $1000-$1FFF)
;;
;; The floppy disk controller program of Sun Remarketing's 800K upgrade for the Lisa 2, which puts a double-sided
;; Sony drive in place of the 400K one, so MacWorks Plus can read 800K Macintosh disks. It is Apple's 341-0290-B
;; (FloppyRom.Program.asm) with three changes: it leaves out the check of an address field's second closing byte and a
;; call that does nothing, and puts a shorter routine in the speed calibration's place. Its 341-8003-A differs from it
;; only in keeping the closing byte's check.
;;
;; Maintained by hand. LisaChipSourceTests check that it assembles byte-identically to the ROM (341-8003-B, which MAME
;; has no set for: the plans repository keeps a dump in lisa-roms/extract/sun800k).

;; Whether this is Sun Remarketing's build, 1: the build switch of `FloppyRom.Program.asm`.
SUN_800K = 1

.cpu Mos6502

.include "FloppyRom.Program.asm"
