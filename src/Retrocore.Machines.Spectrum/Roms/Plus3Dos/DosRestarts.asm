; retrocore: style=strict

;; The start of +3DOS's ROM: the interrupts, and nothing else that runs.

;; Nothing runs here. A RST in ROM 2 finds zeros and the ROM's name.
DosRomStart:
    .res 8
    .byte "PLUS3DOS"
    .res $0038 - *

;; The interrupt: counts it in <FrameCounter>, reads the keyboard, and sees to the disk drives' motor.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc Restart38Dos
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

;; The interrupt that can't be turned off: nothing.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc NmiDos
    RETN
.endproc
