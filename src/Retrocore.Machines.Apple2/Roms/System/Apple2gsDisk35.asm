; retrocore: style=strict
;; The Apple IIgs's 3.5-inch disk firmware ($5600-$653F of ROM 01's bank $FF)
;;
;; The driver of the Apple 3.5 drives on the disk port, which the SmartPort firmware calls, assembles byte-identically
;; from these files, in ROM 01's address order:
;;
;; - Apple2gsDisk35/Call.asm, $5600-$5690: <CallDrives>, SmartPort's entry, and what the start sets.
;; - Apple2gsDisk35/Tables.asm, $5691-$5857: the nibbles, the hooks and the marks.
;; - Apple2gsDisk35/Commands.asm, $5858-$5A32: the commands, and reading and writing a block.
;; - Apple2gsDisk35/FormatTracks.asm, $5A33-$5C27: `Format`.
;; - Apple2gsDisk35/Controls.asm, $5C28-$5DAE: Control and Init.
;; - Apple2gsDisk35/StartCall.asm, $5DAF-$5E0C: the start of a call, and what disks there are.
;; - Apple2gsDisk35/SelectDrives.asm, $5E0D-$5E21: selecting a drive.
;; - Apple2gsDisk35/Drives.asm, $5E22-$5FE5: the motors, the heads and the lines, and in it
;; - Apple2gsDisk35/Waits.asm, $5E84-$5EA5: the waits.
;; - Apple2gsDisk35/Blocks.asm, $5FE6-$60C0: where a block is on the disk.
;; - Apple2gsDisk35/Fields.asm, $60C1-$64AA: address and data fields.
;; - Apple2gsDisk35/FindDrives.asm, $64AB-$64FA: finding the drives.
;; - Apple2gsDisk35/StatusAddresses.asm, $64FB-$6530: the addresses of the drives' memory.
;;
;; ROM 00 has `Apple2gsDisk35/CheckSwitched.asm` in the last one's place: the check for a disk that was switched.
;;
;; ROM 03 has them in another order, and four more:
;;
;; - Apple2gsDisk35/FormatOptions.asm: the choices for a format, for GS/OS.
;; - Apple2gsDisk35/CheckDrives.asm: what has become of a drive's disk since the last call.
;; - Apple2gsDisk35/DirectReads.asm: reading a block right into the buffer.
;; - Apple2gsDisk35/RawReads.asm: reading tracks, and nibbles as they are.
;;
;; It runs in bank $FF, in native mode with 8-bit registers but where a routine says otherwise, with interrupts off and
;; the data bank $E1, where its memory and the switches are. It is fast but for <Wait>. The source assembles in bank
;; $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; The routines that <SetHook> can change are reached through jumps in bank $E1, from <HookTable>.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's, but in the files that only another ROM has. In bank $FF, ROM 00 has this at $6500-$73FF, after SmartPort's
;; code, and ROM 03 at $3C00-$55FF.
;;
;; Maintained by hand. Apple2gsSourceTests checks that every build assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest test checks.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; The firmware runs in native mode with 8-bit registers.
.a8
.i8

; The Apple IIgs's soft switches, and the drives' memory.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"
.include "Apple2gsMonitor/Equates.asm"
.include "IwmSwitches.asm"
.include "Apple2gsDisk35/Equates.asm"

.if ROM_VERSION = 3
.org $3C00
.elseif ROM_VERSION = 0
.org $6500
.else
.org $5600
.endif

.include "Apple2gsDisk35/Call.asm"
.include "Apple2gsDisk35/Tables.asm"
.include "Apple2gsDisk35/Commands.asm"
.include "Apple2gsDisk35/FormatTracks.asm"
.if ROM_VERSION = 3
.include "Apple2gsDisk35/FormatOptions.asm"
.include "Apple2gsDisk35/Controls.asm"
.include "Apple2gsDisk35/StatusAddresses.asm"
.include "Apple2gsDisk35/StartCall.asm"
.include "Apple2gsDisk35/FindDrives.asm"
.include "Apple2gsDisk35/Drives.asm"
.include "Apple2gsDisk35/SelectDrives.asm"
.include "Apple2gsDisk35/CheckDrives.asm"
.include "Apple2gsDisk35/Waits.asm"
.else
.include "Apple2gsDisk35/Controls.asm"
.include "Apple2gsDisk35/StartCall.asm"
.include "Apple2gsDisk35/SelectDrives.asm"
.include "Apple2gsDisk35/Drives.asm"
.endif
.include "Apple2gsDisk35/Blocks.asm"
.include "Apple2gsDisk35/Fields.asm"
.if ROM_VERSION = 3
.include "Apple2gsDisk35/RawReads.asm"

    ; Not used.
    .res $5600 - *
.else
.include "Apple2gsDisk35/FindDrives.asm"
.if ROM_VERSION = 0
.include "Apple2gsDisk35/CheckSwitched.asm"
.else
.include "Apple2gsDisk35/StatusAddresses.asm"

    ; Not used.
    .res 15
.endif
.endif
