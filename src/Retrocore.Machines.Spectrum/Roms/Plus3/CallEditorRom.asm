; retrocore: style=strict

;; +3DOS's way to ROM 0, which is in both ROMs, as each goes on where the other has stopped.

;; Calls a routine of ROM 0 from ROM 2. The routine's address follows the call, as `CallEditor` writes it.
;; In: AF, DE, HL = what the routine takes
;; Out: AF, BC, DE, HL = what it gives
.proc CallEditorRom
    LD [SavedHL],HL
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

    ; ROM 0 for ROM 2.
    LD A,[PlusSwitch]
    LD BC,PlusPort
    RES ROM_HIGH_BIT,A
    DI
    LD [PlusSwitch],A
    OUT [C],A
    EI
    LD BC,ReturnToDos
    PUSH BC
    PUSH HL
    LD HL,[SavedAF]
    PUSH HL
    POP AF
    LD HL,[SavedHL]
    RET
.endproc

;; Where the routine comes back to: puts ROM 2 in place again.
;; Keeps: AF, BC, DE, HL
.proc ReturnToDos
    PUSH BC
    PUSH AF
    LD A,[PlusSwitch]
    LD BC,PlusPort
    SET ROM_HIGH_BIT,A
    DI
    LD [PlusSwitch],A
    OUT [C],A
    EI
    POP AF
    POP BC
    RET
.endproc

    .res $3E80 - *                      ; not used
