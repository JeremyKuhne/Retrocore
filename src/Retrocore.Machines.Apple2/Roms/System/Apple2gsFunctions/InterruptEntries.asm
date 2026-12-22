; retrocore: style=strict
;; What the hardware's vectors in bank $00 go to. The Mega II shows $C071-$C07F of the ROM in the I/O space of bank $00,
;; so an interrupt finds this code whatever else the space has.

.a8
.i8

    ; Unused.
    .res 4, $00

;; Goes to <ReinstallAccessories>, for the Desk Manager in bank $FE, which calls it far.
.proc ReinstallAccessoriesEntry
    jmp ReinstallAccessories
.endproc

;; Goes to <InterruptVectors>, for a BRK in native mode, with the V flag set.
;; Entry:
;;   Interrupt = for an IRQ in either mode or a BRK in emulation mode, with the V flag clear
.proc NativeBreak
    sep #%01000000

    ; A bvc opcode, never taken, that takes the clv as its operand.
    .byte $50

    Interrupt:
    clv
    jml InterruptVectors
.endproc

;; Goes to <AbortOrCoprocessor> for an ABORT, with the carry set.
;; Entry:
;;   Coprocessor = for a COP, with the carry clear
.proc Abort
    sec

    ; A bcc opcode, never taken, that takes the clc as its operand.
    .byte $90

    Coprocessor:
    clc
    jml FIRMWARE_BANK + AbortOrCoprocessor
.endproc

.assert NativeBreak = NativeBreakEntry, "The native BRK's code must stay at $C071."
.assert NativeBreak::Interrupt = InterruptEntry, "The interrupt's code must stay at $C074."
.assert Abort = AbortEntry, "ABORT's code must stay at $C079."
.assert Abort::Coprocessor = CoprocessorEntry, "COP's code must stay at $C07B."
