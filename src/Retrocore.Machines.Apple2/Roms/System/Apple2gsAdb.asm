; retrocore: style=strict
;; The Apple IIgs's Apple Desktop Bus tools ($8000-$86BA of ROM 01's bank $FF)
;;
;; The Toolbox's set for the keyboard, the mouse and the other devices of the bus, and the reset of the microcontroller
;; that runs it, assemble byte-identically from these files, in address order:
;;
;; - Apple2gsAdb/Tools.asm, $8000-$80FB: <AdbFunctions>, the set's table, and its small functions.
;; - Apple2gsAdb/ServiceRequests.asm, $80FC-$829D: <PollDevice>, and the devices that ask for service.
;; - Apple2gsAdb/Commands.asm, $829E-$839A: <SendMicroCommand>, <StartReceive> and the others that send commands.
;; - Apple2gsAdb/Transfers.asm, $839B-$84F8: the bytes to and from the microcontroller.
;; - Apple2gsAdb/Reset.asm, $84F9-$86BA: `ResetAdb` and `SendAdbSettings`.
;;
;; The *Apple IIGS Toolbox Reference* has the functions, which a program calls through the Toolbox's dispatcher, and the
;; *Firmware Reference* (IIGSFR87) the microcontroller's commands. The names here are Retrocore's; a function's comment
;; starts with the Toolbox's name.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's. ROM 00 has this at $8000-$86CB of bank $FF, and ROM 03 at $D6B2-$DBDE of bank $FC, without
;; Apple2gsAdb/Reset.asm.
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

; The Apple IIgs's soft switches, and the tools' memory.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsAdb/Equates.asm"

.if ROM_VERSION = 3
.org $D6B2
.else
.org $8000
.endif

.include "Apple2gsAdb/Tools.asm"
.include "Apple2gsAdb/ServiceRequests.asm"
.include "Apple2gsAdb/Commands.asm"
.include "Apple2gsAdb/Transfers.asm"
.if ROM_VERSION != 3
.include "Apple2gsAdb/Reset.asm"
.endif
