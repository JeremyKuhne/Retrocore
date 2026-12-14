; retrocore: style=strict
;; LISA BOOT ROM ($FE0000-$FE3FFF)
;;
;; The Lisa 2's 16K boot ROM, revision H (341-0175-H and 341-0176-H, the high and the low bytes). At reset it tests
;; the processor board, the MMU, memory, the I/O board, the keyboard and mouse COPS and the clock, shows what it found,
;; then boots from the floppy drive, the ProFile or a slot card, or enters its monitor. Other software calls its
;; routines through the jump table at $FE0084 (<JumpTable>, which starts an entry before it).
;;
;; Reset enters setup mode, where the MMU is bypassed and an address whose bits 14 to 16 are clear reads the ROM, so
;; the 68000 finds the ROM's vectors at address 0. The ROM runs at $FE0000, and before it leaves setup mode it maps
;; segment 127 there to special I/O space, which holds the ROM and the MMU's registers.
;;
;; Apple's Lisa Boot ROM Manual (LBRM84) describes this revision: its tests in the order they run, the jump table's
;; routines and the memory the ROM saves its results in. The names are this source's own, as no listing of the ROM
;; is at hand, the manual's descriptions naming the routines it documents. Apple's own source was six files: equates,
;; the kernel tests, the secondary tests, booting, the monitor and graphics (LBRM84, appendix E), as this one is,
;; with the data in its own file.
;;
;; Maintained by hand. LisaBootRomSourceTests check that it assembles byte-identically to the boot ROM.

.cpu M68000

.include "BootRom.Equates.asm"

.org $FE0000

.include "BootRom.Kernel.asm"
.include "BootRom.SecondaryTests.asm"
.include "BootRom.Boot.asm"
.include "BootRom.Monitor.asm"
.include "BootRom.Graphics.asm"
.include "BootRom.Code.asm"
