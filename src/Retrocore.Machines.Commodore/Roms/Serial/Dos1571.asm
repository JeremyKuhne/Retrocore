;; COMMODORE 1571 DOS 3.0: ROM 310654 ($8000-$FFFF)
;;
;; The 1571 disk drive's DOS, one 32K chip. The drive is a 6502 computer of its own: 2K of RAM, VIA 1 at $1800 (the
;; serial bus, the side select, 1 or 2 MHz, the fast bus's direction), VIA 2 at $1C00 (the GCR head, the motor, the
;; stepper and the LED), a WD1770 at $2000 for MFM disks and a 6526 CIA at $4000 whose serial port is the fast bus to
;; the 128. $C000-$FFFF is the 1541's DOS 2.6 (Dos1541.asm) with hooks into patches; $8000-$BFFF is new: the fast
;; serial bus and the burst commands, the MFM controller, the fast loader, a rewritten GCR controller for both sides
;; at 2 MHz, the patches and a jump table. In 1541 mode the drive runs at 1 MHz with the 1541's controller.
;;
;; THE LAYOUT
;;
;; - $8000 (Dos1571.Burst.asm): the signature, the fast serial bus, the burst commands and their utilities.
;; - $86B9 (Dos1571.Mfm.asm): the MFM controller and its commands, through the WD1770.
;; - $8FA4 (Dos1571.FastLoad.asm): the utility loader, the fast loader and the ROM signature check.
;; - $92BA (Dos1571.Gcr.asm): the GCR controller for both sides, its format and interrupt handlers, the GCR tables.
;; - $A40D (Dos1571.Patches.asm): the second side's BAM, the patches the old code jumps to, the jump table at $BF00,
;;   and the checksum, copyright and patches at $C000.
;; - $C100 (Dos1571.Commands.asm) to $FE85 (Dos1571.Tables.asm): the 1541's parts, at the same addresses: commands,
;;   files, relative files, errors, the serial bus, start-up, the directory, the 1541's controller and the tables.
;;
;; REVISION picks the chip: 3 for 310654-03 or 5 for -05. -05 adds the patches at $AA3F and $C038 and changes code in
;; place: the 6526's serial-port interrupt in place of its alarm ($88, not $84), the slow bus's bit loop, the retry's
;; job slot, the fast loader's file-type test, writing 4 to 7 sectors ahead (WRTMIN to WRTMAX, not 9 to 11), each
;; track's density from WORKTABLE, a verify that U0>V can turn off, byte ready turned off after each controller pass,
;; SWAPFG on a disk change, the MFM format verify, error 74's message, and the ROM test's first page. It also changes
;; the signature at $8000 and the checksum at $C000, and adds a copyright at $C001 and its programmer's name at $A4D6.
;;
;; Names follow Commodore's listing of 310654-05 (D1571). The listing's numbered local labels are our own names, after
;; what the code does. The listing of -03 in the same collection doesn't match the -03 chip and isn't cited.
;;
;; Maintained by hand. C128RomSourceTests check that each revision assembles byte-identically to its chip.

.cpu Mos6502

.ifndef REVISION
;; The chip: 3 for 310654-03, 5 for -05.
REVISION = 5
.endif
.assert REVISION = 3 .or REVISION = 5, "REVISION is 3 (310654-03) or 5 (-05)."

.include "Dos1571.Equates.asm"

.org $8000

.include "Dos1571.Burst.asm"
.include "Dos1571.Mfm.asm"
.include "Dos1571.FastLoad.asm"
.include "Dos1571.Gcr.asm"
.include "Dos1571.Patches.asm"
.include "Dos1571.Commands.asm"
.include "Dos1571.Files.asm"
.include "Dos1571.Relative.asm"
.include "Dos1571.Errors.asm"
.include "Dos1571.Serial.asm"
.include "Dos1571.Startup.asm"
.include "Dos1571.Directory.asm"
.include "Dos1571.Controller.asm"
.include "Dos1571.Tables.asm"
