; retrocore: style=strict
;; The Apple IIgs's 3.5-inch disk firmware, ROM 01 ($5600-$653F of bank $FF)
;;
;; The driver of the Apple 3.5 drives on the disk port, which the SmartPort firmware calls, assembles byte-identically
;; from these files, in address order:
;;
;; - Apple2gsDisk35/Call.asm, $5600-$5690: <CallDrives>, SmartPort's entry, and what the start sets.
;; - Apple2gsDisk35/Tables.asm, $5691-$5857: the nibbles, the hooks and the marks.
;; - Apple2gsDisk35/Commands.asm, $5858-$5A32: the commands, and reading and writing a block.
;; - Apple2gsDisk35/FormatTracks.asm, $5A33-$5C27: `Format`.
;; - Apple2gsDisk35/Controls.asm, $5C28-$5DAE: Control and Init.
;; - Apple2gsDisk35/Drives.asm, $5DAF-$5FE5: the motors, the heads and the lines.
;; - Apple2gsDisk35/Blocks.asm, $5FE6-$60C0: where a block is on the disk.
;; - Apple2gsDisk35/Fields.asm, $60C1-$64AA: address and data fields.
;; - Apple2gsDisk35/FindDrives.asm, $64AB-$653F: finding the drives.
;;
;; It runs in bank $FF, in native mode with 8-bit registers but where a routine says otherwise, with interrupts off and
;; the data bank $E1, where its memory and the switches are. It is fast but for <Wait>. The source assembles in bank
;; $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; The routines that <SetHook> can change are reached through jumps in bank $E1, from <HookTable>.
;;
;; `ROM_VERSION` is 1: ROM 00 and ROM 03 have other versions of this code, which this source does not build.
;;
;; Maintained by hand. Apple2gsSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 1, "ROM_VERSION is 1."
.cpu W65C816

; The firmware runs in native mode with 8-bit registers.
.a8
.i8

; The Apple IIgs's soft switches, and the drives' memory.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsDisk35/Equates.asm"

.org $5600

.include "Apple2gsDisk35/Call.asm"
.include "Apple2gsDisk35/Tables.asm"
.include "Apple2gsDisk35/Commands.asm"
.include "Apple2gsDisk35/FormatTracks.asm"
.include "Apple2gsDisk35/Controls.asm"
.include "Apple2gsDisk35/Drives.asm"
.include "Apple2gsDisk35/Blocks.asm"
.include "Apple2gsDisk35/Fields.asm"
.include "Apple2gsDisk35/FindDrives.asm"
