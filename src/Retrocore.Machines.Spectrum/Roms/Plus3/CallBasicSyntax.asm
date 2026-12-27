; retrocore: style=strict

;; The call of 48 BASIC's routines from the +2A's and +3's ROM 1.

;; Goes to a routine of ROM 3, which <ReturnToSyntaxRom> comes back from.
;;
;; The stack has the caller's HL, which the routine gets.
;; In: HL = the routine; ReturnAddress = where it goes back to in this ROM
;; Out: AF, BC, DE, HL = what the routine gives
.proc CallBasicRoutine
    LD [CallTarget],HL
    LD HL,ReturnToSyntaxRom
    EX [SP],HL
    PUSH HL
    LD HL,[CallTarget]
    EX [SP],HL
    PUSH AF
    PUSH BC
    DI                                  ; as <SwapSyntaxRom> wants it
    JP SwapSyntaxRom
.endproc
