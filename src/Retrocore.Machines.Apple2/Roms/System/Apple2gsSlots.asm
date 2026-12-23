; retrocore: style=strict
;; The Apple IIgs's ROM pages of slots 4 to 7 ($C400-$C7FF of ROM 01's bank $FF)
;;
;; The pages of the devices that are built in assemble byte-identically from these files, in address order:
;;
;; - Apple2gsSlots/MousePage.asm, $C400-$C4FF: slot 4's, the mouse.
;; - Apple2gsSlots/SmartPortPage.asm, $C500-$C5FF: slot 5's, SmartPort for the 3.5-inch drives and the RAM disk.
;; - Apple2gsSlots/DiskPage.asm, $C600-$C6FF: slot 6's, the start from a 5.25-inch disk.
;; - Apple2gsSlots/NetworkPage.asm, $C700-$C7FF: slot 7's, AppleTalk.
;;
;; Programs call the pages in emulation mode in bank $00. The mouse's, SmartPort's and AppleTalk's go to native mode
;; for the code lower in bank $FF, AppleTalk's through jumps in bank $E1; the disk's stays in emulation mode. The
;; Monitor and `BASIC` are called in bank $00. Bank $FF has the pages at the same addresses for the firmware's own use.
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; `ROM_VERSION` picks the ROM: 1 (the default) or 3. The address ranges here and at the top of the files are ROM 01's.
;; ROM 03 has them at the same addresses, and AppleTalk's entries in the pages of slots 1 and 2 too, which
;; Apple2gsSerial.asm has. ROM 00 has another version, which this source does not build.
;;
;; Maintained by hand. Apple2gsSourceTests checks that both builds assemble byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest test checks.
.assert ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 1 or 3."
.cpu W65C816

; The entries are called in emulation mode, and the firmware runs in native mode with 8-bit registers.
.a8
.i8

; Apple II text has bit 7 set, so this source's characters and strings assemble that way.
.repeat 128, character
.charmap character, character | $80
.endrepeat

; The IIe's page zero, soft switches and keys, and the Monitor's entry points.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"

; The Apple IIgs's soft switches, the Disk II's switches, and the names of what this source does not have.
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsFunctions/Equates.asm"
.include "../DiskII/Switches.asm"
.include "Apple2gsSlots/Equates.asm"
.include "Apple2gsSlots/NetworkEquates.asm"

.org $C400

.include "Apple2gsSlots/MousePage.asm"
.include "Apple2gsSlots/SmartPortPage.asm"
.include "Apple2gsSlots/DiskPage.asm"
.include "Apple2gsSlots/NetworkPage.asm"
