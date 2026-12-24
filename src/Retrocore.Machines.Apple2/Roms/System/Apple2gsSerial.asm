; retrocore: style=strict
;; The Apple IIgs's serial firmware ($4800-$55FF and $C100-$C2FF of ROM 01's bank $FF)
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
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's. ROM 00 has this at $4B00-$58FF and $C100-$C2FF of bank $FF, and ROM 03 at $0000-$0F12 and $C100-$C2FF. ROM 03
;; has Apple2gsSerial/PortCalls.asm and SendQueue.asm from $0DFA, where the others have them in the slots' pages, and
;; Apple2gsSerial/PortChoice.asm after them.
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
.include "Apple2gsSlots/NetworkEquates.asm"

.if ROM_VERSION = 3
.org $0000
.elseif ROM_VERSION = 0
.org $4B00
.else
.org $4800
.endif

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
.if ROM_VERSION = 3
.include "Apple2gsSerial/SendQueue.asm"
.include "Apple2gsSerial/PortCalls.asm"

    ; Unused.
    .res $0ED5 - *, 0

.include "Apple2gsSerial/PortChoice.asm"
.endif

.org $C100

.include "Apple2gsSerial/SlotPages.asm"
