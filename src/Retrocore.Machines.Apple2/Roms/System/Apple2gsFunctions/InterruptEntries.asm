; retrocore: style=strict
;; What the hardware's vectors in bank $00 go to. While I/O shadowing is on, the I/O space of bank $00 shows the ROM at
;; $C071-$C07F, so an interrupt finds this code there. A program that turns the shadowing off must copy it to
;; RAM to use it.

.a8
.i8

    ; Unused.
.if ROM_VERSION = 0
    .res NativeBreakEntry - *, $00
.else
.if ROM_VERSION = 3
    .res $C06E - *, $00
.else
    .res 4, $00
.endif

;; Goes to <ReinstallAccessories>, for the Desk Manager in bank $FE, which calls it far.
.proc ReinstallAccessoriesEntry
    jmp ReinstallAccessories
.endproc
.endif

;; Goes to <InterruptVectors>, for a BRK in native mode, and sets the V flag to say so.
;; Entry:
;;   Interrupt = for an IRQ in either mode or a BRK in emulation mode; clears the V flag
.proc NativeBreak
    sep #%01000000

    ; A bvc opcode, never taken, that takes the clv as its operand.
    .byte $50

    Interrupt:
    clv
    jml InterruptVectors
.endproc

;; Goes to <AbortOrCoprocessor> for an ABORT, and sets the carry to say so.
;; Entry:
;;   Coprocessor = for a COP; clears the carry
.proc Abort
    sec

    ; A bcc, never taken, that takes the clc as its operand.
    .byte BCC_OPCODE

    Coprocessor:
    clc
    jml FIRMWARE_BANK + AbortOrCoprocessor
.endproc

.assert NativeBreak = NativeBreakEntry, "The native BRK's code must stay at $C071."
.assert NativeBreak::Interrupt = InterruptEntry, "The interrupt's code must stay at $C074."
.assert Abort = AbortEntry, "ABORT's code must stay at $C079."
.assert Abort::Coprocessor = CoprocessorEntry, "COP's code must stay at $C07B."
