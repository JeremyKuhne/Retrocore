;; COMMODORE 1581 DOS: ROM 318045 ($8000-$FFFF)
;;
;; The 1581 disk drive's DOS, one 32K chip, for 3.5-inch disks of 80 tracks and two sides. The drive is a 6502
;; computer of its own at 2 MHz: 8K of RAM at $0000, an 8520 CIA at $4000 (the serial bus, the motor, the side select
;; and the LEDs, the fast bus's shift register, and a timer for the interrupt), and a WD1770 or WD1772 at $6000 for
;; the MFM disk.
;;
;; The commands, files and channels are the 1541's DOS (Dos1541.asm), moved and changed. The rest is the 1581's own: a
;; cache of one side of a track in $0C00-$1FFF, which the controller reads and writes whole, partitions (the /
;; command), super side sectors for relative files as large as the disk, a jump table at $FF00 through vectors in RAM,
;; and the automatic start of a program. The DOS counts 40 sectors of 256 bytes on a track, 20 on each side; on the
;; disk these are ten sectors of 512 bytes a side.
;;
;; THE LAYOUT
;;
;; - $8000 (Dos1581.Commands.asm): the checksums, the parser and the commands.
;; - $8E0D (Dos1581.Files.asm): channels, buffers, the job queue, open and close.
;; - $9D8E (Dos1581.Relative.asm): the side sectors and the relative files.
;; - $A602 (Dos1581.Errors.asm): the error messages.
;; - $A86D (Dos1581.Serial.asm): the loader command, the drive's utilities, the serial bus and the ROM's test.
;; - $AEF2 (Dos1581.Startup.asm): start-up and the idle loop.
;; - $B17C (Dos1581.Directory.asm): the directory, validate, new, the BAM and partitions.
;; - $B8D2 (Dos1581.Burst.asm): the burst commands and the fast load.
;; - $C0BE (Dos1581.Controller.asm): the disk controller and the interrupt handler.
;; - $DB36 (Dos1581.Tables.asm): the tables, the patches, the jump table and the vectors.
;;
;; REVISION picks the chip: 1 for 318045-01 or 2 for -02. -02 changes eight bytes: the start-up test goes on whatever
;; the ROM's checksum comes to, and the controller masks interrupts before it runs a command's routine. The CRC at
;; $8000, which U0>T checks, is still -01's, so on -02 that test fails.
;;
;; Names follow Commodore's listing of 318045-01 (D1581). The listing's numbered local labels are our own names, after
;; what the code does.
;;
;; Maintained by hand. C128RomSourceTests check that each revision assembles byte-identically to its chip.

.cpu Mos6502

.ifndef REVISION
;; The chip: 1 for 318045-01, 2 for -02.
REVISION = 2
.endif
.assert REVISION = 1 .or REVISION = 2, "REVISION is 1 (318045-01) or 2 (-02)."

.include "Dos1581.Equates.asm"

.org $8000

.include "Dos1581.Commands.asm"
.include "Dos1581.Files.asm"
.include "Dos1581.Relative.asm"
.include "Dos1581.Errors.asm"
.include "Dos1581.Serial.asm"
.include "Dos1581.Startup.asm"
.include "Dos1581.Directory.asm"
.include "Dos1581.Burst.asm"
.include "Dos1581.Controller.asm"
.include "Dos1581.Tables.asm"
