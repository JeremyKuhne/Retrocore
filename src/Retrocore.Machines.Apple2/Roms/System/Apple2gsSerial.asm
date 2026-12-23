; retrocore: style=strict
;; The Apple IIgs's serial firmware, ROM 01 ($4800-$55FF and $C100-$C2FF of bank $FF)
;;
;; The firmware of the printer port and the modem port, in slots 1 and 2, assembles byte-identically from these files,
;; in address order:
;;
;; - Apple2gsSerial/BasicIo.asm, $4800-$4964: <SerialEntries>, BASIC's output and input, and terminal mode.
;; - Apple2gsSerial/PascalIo.asm, $4965-$49E5: Pascal's init, read, write and status.
;; - Apple2gsSerial/Characters.asm, $49E6-$4B7C: sending and receiving a character.
;; - Apple2gsSerial/Commands.asm, $4B7D-$4E62: the commands among the characters.
;; - Apple2gsSerial/CommandTables.asm, $4E63-$4EA0: the commands' tables.
;; - Apple2gsSerial/BufferMemory.asm, $4EA1-$4F51: the memory for the buffers.
;; - Apple2gsSerial/Extended.asm, $4F52-$50C5: the extended interface.
;; - Apple2gsSerial/PortInterrupts.asm, $50C6-$52F5: the interrupts, which fill and empty the queues.
;; - Apple2gsSerial/Queues.asm, $52F6-$5427: the queues.
;; - Apple2gsSerial/PortSetup.asm, $5428-$55FF: the Control Panel's settings, and the serial chip's registers.
;; - Apple2gsSerial/SlotPages.asm, $C100-$C2FF: the slots' pages, with their entries from Apple2gsSerial/PortPage.asm.
;;
;; Programs call the slots' pages in emulation mode in bank $00. Everything else runs in bank $FF, in native mode with
;; 8-bit registers but where a routine says otherwise, at the fast speed. The source assembles in bank $00, and
;; <FIRMWARE_BANK> is in the addresses that need the bank.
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

; Apple II text has bit 7 set, so this source's characters and strings assemble that way.
.repeat 128, character
.charmap character, character | $80
.endrepeat

; The IIe's page zero, soft switches and keys, and the Monitor's entry points.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"

; The Apple IIgs's soft switches, and the names of what this source does not have.
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsFunctions/Equates.asm"
.include "Apple2gsSerial/Equates.asm"

.org $4800

.include "Apple2gsSerial/BasicIo.asm"
.include "Apple2gsSerial/PascalIo.asm"
.include "Apple2gsSerial/Characters.asm"
.include "Apple2gsSerial/Commands.asm"
.include "Apple2gsSerial/CommandTables.asm"
.include "Apple2gsSerial/BufferMemory.asm"
.include "Apple2gsSerial/Extended.asm"
.include "Apple2gsSerial/PortInterrupts.asm"
.include "Apple2gsSerial/Queues.asm"
.include "Apple2gsSerial/PortSetup.asm"

.org $C100

.include "Apple2gsSerial/SlotPages.asm"
