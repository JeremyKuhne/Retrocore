; retrocore: style=strict

;; The last bytes of each of MSX-DOS2's three banks: the change to another bank, and the interrupt of the disk driver.
;; These must be in all of them.

    .res $7FD0 - *, $00

;; Puts a bank of the ROM into page 1. It is in all banks, so that the code goes on.
;; In: A = the bank
;; Keeps: AF, BC, DE, HL
.proc SelectBank
    LD [BankRegister],A
    RET
.endproc

;; Runs <DriverInterrupt> in the first bank, which has it for the timer.
;; Keeps: DE
.proc DriverInterruptEntry
    EX AF,AF'
    LD A,[BankNumber]
    PUSH AF
    XOR A
    CALL SelectBank
    EX AF,AF'
    CALL DriverInterrupt
    EX AF,AF'
    POP AF
    CALL SelectBank
    EX AF,AF'
    RET
.endproc

    ; The disk controller's registers are at $7FF2 to $7FF5, and the ROM's from $7FF0 on.
    .res $8000 - *, $FF
