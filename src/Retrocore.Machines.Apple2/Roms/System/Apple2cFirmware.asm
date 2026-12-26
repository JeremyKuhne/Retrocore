; retrocore: style=strict
;; APPLE IIC FIRMWARE ($C100-$CFFF)
;;
;; The Apple IIc's $C100-$CFFF ROM, by ROM_VERSION, the ROM's own version byte at $FBBF: $FF for the first ROM, of 1984,
;; the only one here so far. It is always there, as the IIc has no slots: each page serves as a port. It assembles
;; byte-identically from these files, in address order:
;;
;; - Apple2cFirmware/SerialPages.asm, $C100-$C2FF: port 1, for a printer, and port 2, for a modem.
;; - Apple2cFirmware/VideoEntry.asm, $C300-$C3FF: port 3, the 40 and 80-column video firmware's entries, <Port3>, with
;;   the 128K routines <Port3::AuxMove> and <Port3::AuxTransfer>.
;; - Apple2cFirmware/Mouse.asm, $C400-$C5FF: port 4, the mouse.
;; - Apple2cFirmware/DiskBoot.asm, $C600-$C73F: port 6, the disk's start, and the external drive's.
;; - Apple2cFirmware/SelfTestPage.asm, $C740-$C7FF: the memory exercise that a reset with both Apple keys held starts,
;;   and the mouse for `BASIC`.
;; - Apple2cFirmware/Interrupts.asm, $C800-$C9C6: <HandleInterrupt>, where the IRQ vector at $FFFE points, and the
;;   buffers of the keyboard and the serial ports.
;; - Apple2cFirmware/SerialCommands.asm, $C9C7-$CB2F: the commands typed to a serial port.
;; - Apple2cFirmware/VideoScreen.asm, VideoControl.asm, VideoMode.asm and Pascal.asm, $CB30-$CF85: the video firmware:
;;   scrolling and clearing, the cursor, the escape sequences and control characters, 40 and 80 columns, and Pascal's
;;   screen.
;; - Apple2cFirmware/AuxiliaryMoves.asm, $CF86-$CFFF: the 128K routines.
;;
;; The Monitor of the same ROM (Monitor.asm with MONITOR 3) calls into it at fixed addresses, and it calls the Monitor
;; at those in Apple2cFirmware/Equates.asm. The names come from Apple's own listing of this ROM (IICREF84), which each
;; one's Also line gives; the code's comments and structure are Retrocore's.
;;
;; Maintained by hand. The SystemSourceTests digests check that it assembles byte-identically.

.cpu Rockwell65C02

; Apple II text has bit 7 set, so this source's characters and strings assemble that way.
.repeat 128, character
.charmap character, character | $80
.endrepeat

; The ROM's version, which the SDK predefines; this is the default.
.ifndef ROM_VERSION
ROM_VERSION = $FF
.endif
.assert ROM_VERSION = $FF, "Apple2cFirmware.asm is the first IIc ROM's firmware."

; The page zero, soft switches and keys the IIc shares with the IIe, the names of the control characters, what the
; Monitor and the firmware share, and the firmware's own equates.
.include "IIeEquates.asm"
.include "ControlCodes.asm"
.include "Apple2cMemory.asm"
.include "Apple2cFirmware/Equates.asm"

.org $C100
.include "Apple2cFirmware/SerialPages.asm"
.include "Apple2cFirmware/VideoEntry.asm"
.include "Apple2cFirmware/Mouse.asm"
.include "Apple2cFirmware/DiskBoot.asm"
.include "Apple2cFirmware/SelfTestPage.asm"
.include "Apple2cFirmware/Interrupts.asm"
.include "Apple2cFirmware/SerialCommands.asm"
.include "Apple2cFirmware/VideoScreen.asm"
.include "Apple2cFirmware/VideoControl.asm"
.include "Apple2cFirmware/VideoMode.asm"
.include "Apple2cFirmware/Pascal.asm"
.include "Apple2cFirmware/AuxiliaryMoves.asm"
