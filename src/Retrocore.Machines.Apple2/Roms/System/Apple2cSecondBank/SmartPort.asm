; retrocore: style=strict
;; SmartPort in the second bank of the IIc's ROMs 0, 3 and 4, from $C880 on: the calls to the devices on the disk port,
;; whose bus the UniDisk 3.5 is on.

.include "SmartPortEquates.asm"

.scope SmartPort continued

;; Performs a call to the devices on the disk port, for the first bank.
;;
;; At $C880.
;; In: carry = clear, X = the port, 5
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
.proc Perform
    .assert * = SecondBank::SmartPortCall, "SmartPort::Perform must stay at $C880."
    jmp PerformCall
.endproc
.if ROM_VERSION = 0

;; Performs a SmartPort call from this bank: after the jsr come the command and the address of its list.
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
.proc CallFromHere
    jmp PerformFromHere
.endproc
.endif

.endscope

.include "SmartPortPackets.asm"
.include "SmartPortCalls.asm"
