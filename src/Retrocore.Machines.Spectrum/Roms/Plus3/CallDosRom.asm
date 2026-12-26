; retrocore: style=strict

;; The way from ROM 1 to +3DOS in ROM 2. It is in ROM 0 too, as that is in place between the two bits that change.

;; Calls a routine of +3DOS from ROM 1. The routine's address follows the call, as <CallDos> writes it.
;; In: AF, BC, DE, HL = what the routine takes
;; Out: AF, BC, DE, HL = what it gives
.proc CallDosRom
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

    ; ROM 0 for ROM 1, and ROM 2 for that.
    LD A,[BankSwitch]
    AND ~ROM_LOW & $FF
    DI
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    LD A,[PlusSwitch]
    OR ROM_HIGH
    LD [PlusSwitch],A
    LD BC,PlusPort
    OUT [C],A
    EI
    LD BC,ReturnToSyntax
    PUSH BC
    PUSH HL
    LD HL,[SavedAF]
    PUSH HL
    POP AF
    LD BC,[SavedBC]
    LD HL,[SavedHL]
    RET
.endproc

;; Where the routine comes back to: puts ROM 0 in place, and then ROM 1.
;; Keeps: AF, BC, DE, HL
.proc ReturnToSyntax
    PUSH BC
    PUSH AF
    LD A,[PlusSwitch]
    AND ~ROM_HIGH & $FF
    DI
    LD [PlusSwitch],A
    LD BC,PlusPort
    OUT [C],A
    LD A,[BankSwitch]
    OR ROM_LOW
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    EI
    POP AF
    POP BC
    RET
.endproc
