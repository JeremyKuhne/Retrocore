; retrocore: style=strict
;; The Apple IIgs's SmartPort firmware ($6540-$713F of ROM 01's bank $FF)
;;
;; The code that SmartPort's and ProDOS's calls to slot 5 go to, which passes them to the RAM disk, a ROM disk, the
;; 3.5-inch drives or a device on the bus, assembles byte-identically from these files, in address order:
;;
;; - Apple2gsSmartPort/Entries.asm, $6540-$65B9: the entries for the rest of the firmware, and the 5.25-inch disk's
;;   start.
;; - Apple2gsSmartPort/Packets.asm, $65BA-$6861: <SendPacket> and <ReceivePacket>.
;; - Apple2gsSmartPort/Bus.asm, $6862-$696E: the bus's lines, and the tries.
;; - Apple2gsSmartPort/PacketTables.asm, $696F-$6AB4: <PreparePacket>, and the IWM's mode.
;; - Apple2gsSmartPort/Calls.asm, $6AB5-$6E19: <SmartPortCall>, and each kind of call.
;; - Apple2gsSmartPort/Units.asm, $6E1A-$6F41: <FindDevices> gives the devices their units.
;; - Apple2gsSmartPort/State.asm, $6F42-$6FC7: the data bank and page zero.
;; - Apple2gsSmartPort/StartDisk.asm, $6FC8-$70A9: <StartFromDisk>, and its messages.
;; - Apple2gsSmartPort/MemoryDisks.asm, $70AA-$713F: the RAM disk and the ROM disk.
;;
;; The *Apple IIgs Firmware Reference* (chapter 7) has the calls, the bus's packets and the ROM disk's interface. The
;; names here are Retrocore's, except those with an "Also:" line.
;;
;; The bus's lines are the IWM's: phases 1 and 3 on enable it, phase 0 is the request, REQ, and phases 0 and 2 on reset
;; it. ACK, the device's answer, is the sense line when it is high.
;;
;; It runs in bank $FF, in native mode with 8-bit registers but where a routine says otherwise, with interrupts off and
;; at the fast speed: <SPEED_SLOT_6_MOTOR> is clear, so slot 6's motor does not slow it. The source assembles in bank
;; $00, and <FIRMWARE_BANK> is in the addresses that need the bank. A routine that changes the data bank leaves it
;; $FF unless its lines say otherwise.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's. In bank $FF, ROM 00 has this at $5900-$64FF, and ROM 03 at $5600-$63FF.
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

; The Apple IIgs's soft switches, the IWM's, and SmartPort's memory.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"
.include "Apple2gsMonitor/Equates.asm"
.include "../DiskII/Switches.asm"
.include "Apple2gsSmartPort/Equates.asm"

.if ROM_VERSION = 3
.org $5600
.elseif ROM_VERSION = 0
.org $5900
.else
.org $6540
.endif

.include "Apple2gsSmartPort/Entries.asm"
.include "Apple2gsSmartPort/Packets.asm"
.include "Apple2gsSmartPort/Bus.asm"
.include "Apple2gsSmartPort/PacketTables.asm"
.include "Apple2gsSmartPort/Calls.asm"
.include "Apple2gsSmartPort/Units.asm"
.include "Apple2gsSmartPort/State.asm"
.include "Apple2gsSmartPort/StartDisk.asm"
.include "Apple2gsSmartPort/MemoryDisks.asm"
