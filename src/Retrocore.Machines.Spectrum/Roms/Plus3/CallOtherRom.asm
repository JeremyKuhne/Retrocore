; retrocore: style=strict

;; The way between ROM 0 and ROM 1. It is in both ROMs, as each goes on where the other has stopped. Only the bit is the
;; other way around, so that each one's routine calls the other.

;; Calls a routine of the other ROM. Its address follows the call, as <CallSyntax> or <CallEditor> writes it.
;; In: AF, BC, DE, HL = what the routine takes
;; Out: AF, BC, DE, HL = what it gives
.proc CallOtherRom
    LD [SavedHL],HL
    LD [SavedBC],BC
    PUSH AF
    POP HL
    LD [SavedAF],HL

    ; The address after the call is the routine, and the call returns after it.
    EX [SP],HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    EX [SP],HL
    PUSH BC
    POP HL

    ; The other ROM.
    LD A,[BankSwitch]
    .if ROM_NUMBER = 0
    OR ROM_LOW
    .else
    AND ~ROM_LOW & $FF
    .endif
    DI
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    EI
    LD BC,ReturnToOtherRom
    PUSH BC
    PUSH HL
    LD HL,[SavedAF]
    PUSH HL
    POP AF
    LD BC,[SavedBC]
    LD HL,[SavedHL]
    RET
.endproc

;; Where the routine comes back to: puts the ROM that called it in place again.
;; Keeps: AF, BC, DE, HL
.proc ReturnToOtherRom
    PUSH AF
    PUSH BC
    LD A,[BankSwitch]
    .if ROM_NUMBER = 0
    OR ROM_LOW
    .else
    AND ~ROM_LOW & $FF
    .endif
    DI
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    EI
    POP BC
    POP AF
    RET
.endproc

    .res $3F00 - *                      ; not used
