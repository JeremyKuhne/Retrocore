; retrocore: style=strict
;; The Apple IIgs's Apple Desktop Bus tools, ROM 01 ($8000-$86BA of bank $FF)
;;
;; The Toolbox's set for the keyboard, the mouse and the other devices of the bus, and the reset of the microcontroller
;; that runs it, assemble byte-identically from these files, in address order:
;;
;; - Apple2gsAdb/Tools.asm, $8000-$80FB: <AdbFunctions>, the set's table, and its small functions.
;; - Apple2gsAdb/ServiceRequests.asm, $80FC-$829D: <PollDevice>, and the devices that ask for service.
;; - Apple2gsAdb/Commands.asm, $829E-$839A: <SendMicroCommand>, <StartReceive> and the others that send commands.
;; - Apple2gsAdb/Transfers.asm, $839B-$84F8: the bytes to and from the microcontroller.
;; - Apple2gsAdb/Reset.asm, $84F9-$86BA: <ResetAdb> and <SendAdbSettings>.
;;
;; The *Apple IIGS Toolbox Reference* has the functions, which a program calls through the Toolbox's dispatcher, and the
;; *Firmware Reference* (IIGSFR87) the microcontroller's commands. The names here are Retrocore's; a function's comment
;; starts with the Toolbox's name.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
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

; The Apple IIgs's soft switches, and the tools' memory.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsAdb/Equates.asm"

.org $8000

.include "Apple2gsAdb/Tools.asm"
.include "Apple2gsAdb/ServiceRequests.asm"
.include "Apple2gsAdb/Commands.asm"
.include "Apple2gsAdb/Transfers.asm"
.include "Apple2gsAdb/Reset.asm"
