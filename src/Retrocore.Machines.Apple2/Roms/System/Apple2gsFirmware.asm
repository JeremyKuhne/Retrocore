; retrocore: style=strict
;; The Apple IIgs's 80-column firmware ($C300-$C3FF and $C800-$CFFF of bank $FF)
;;
;; The Apple IIgs's built-in slot 3 firmware, which its slot register and its `$C800` switch show in bank $00 as on the
;; IIe, assembles byte-identically from these files, in address order:
;;
;; - Apple2gsFirmware/SlotEntry.asm, $C300-$C3FF: the entries for `PR#3` and the BASIC hooks, the Pascal 1.1 table and
;;   its entries, and the 128K routines <AuxMove> and <AuxTransfer>.
;; - Apple2gsFirmware/CharacterIo.asm, $C800-$CA7B: BASIC's output and input with the escape sequences, and Pascal's
;;   init, read, write and GOTOXY.
;; - Apple2gsFirmware/Control.asm, $CA7C-$CC60: the control characters.
;; - Apple2gsFirmware/Columns.asm, $CC61-$CDAC: 40 and 80 columns, and the line base.
;; - Apple2gsFirmware/Screen.asm, $CDAD-$CEFB: reading and writing the screen through 80STORE, and the cursor.
;; - Apple2gsFirmware/KeyWait.asm, $CEFC-$CFFF: the wait for a key, which blinks the cursor and takes keys from the
;;   Event Manager when it runs.
;;
;; It is the Enhanced IIe's 80-column firmware (Firmware.Enhanced.asm), made shorter with the 65C816's instructions,
;; with a cursor a program can choose (Control-^) and keys from the Event Manager. Programs call it in emulation mode in
;; bank $00. Most of the functions the Monitor calls through <Apple2gsMonitor:CallFirmware> are lower in bank $FF, and
;; call routines here for both 40 and 80 columns; a few are routines here, such as <CharacterIo::Output>. They run in
;; that bank, in native mode with 8-bit registers.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. ROM 00 and ROM 01 have the same bytes here; ROM 03 differs only
;; in the addresses of its memory in bank $E1.
;;
;; Maintained by hand. Apple2gsSourceTests checks that every build assembles byte-identically, and the root refuses any
;; other `ROM_VERSION`.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the three builds the digest tests check.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; A program calls the firmware in emulation mode, and the firmware's functions in native mode with 8-bit registers.
.a8
.i8

; Apple II text has bit 7 set, so this source's characters and strings assemble that way.
.repeat 128, character
.charmap character, character | $80
.endrepeat

; The Enhanced IIe's mode bits, which this firmware keeps.
ENHANCED = 1

; The IIe's page zero, soft switches and keys, the Monitor's entry points, and the equates the IIe's firmware shares.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"
.include "FirmwareEquates.asm"

; The Apple IIgs's soft switches, and the firmware's memory in bank $E1.
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsFirmware/Equates.asm"

.org $C300

.include "Apple2gsFirmware/SlotEntry.asm"

.org $C800

.include "Apple2gsFirmware/CharacterIo.asm"
.include "Apple2gsFirmware/Control.asm"
.include "Apple2gsFirmware/Columns.asm"
.include "Apple2gsFirmware/Screen.asm"
.include "Apple2gsFirmware/KeyWait.asm"
