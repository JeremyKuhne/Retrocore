; retrocore: style=strict

;; The non-maskable interrupt, in ROMs 0 and 1.

;; What a non-maskable interrupt does, as in 48 BASIC: goes to <NmiRoutine>, if it isn't 0.
;; In: NmiRoutine = the routine
;; Keeps: BC, DE, IX, IY
.proc RestartNmi
    PUSH AF
    PUSH HL
    LD HL,[NmiRoutine]
    LD A,H
    OR L
    JR Z,Done
    JP [HL]
    Done:
    POP HL
    POP AF
    RETN
.endproc
