; retrocore: style=strict

;; The interrupt of the +2A's and +3's ROM 1.

;; The interrupt: counts it in <FrameCounter>, reads the keyboard, and sees to the disk drives' motor.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc Restart38Syntax
    PUSH AF
    PUSH HL
    LD HL,[FrameCounter]
    INC HL
    LD [FrameCounter],HL
    LD A,H
    OR L
    JR NZ,ReadKeys
    INC [IY+FrameCounter+2-ErrorNumber]
    ReadKeys:
    PUSH BC
    PUSH DE
    CALL ReadKeyboard
    CALL TimeMotor
    POP DE
    POP BC
    POP HL
    POP AF
    EI
    RET
    .res $0066 - *                      ; not used
.endproc
