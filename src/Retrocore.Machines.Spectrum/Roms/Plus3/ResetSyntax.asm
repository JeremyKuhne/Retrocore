; retrocore: style=strict

;; The first bytes of the +2A's and +3's ROM 1. The machine never starts here: a reset puts ROM 0 in place.

;; Instructions that nothing runs.
NoReset:
    LD D,E
    LD A,C
    LD L,[HL]
    LD [HL],H
    LD H,C
    LD A,B
    .res 2,0

;; Makes an error: `RST $08` with the error's code after it, as in 48 BASIC.
.proc Restart08
    JP RaiseError
    .res 5,0                            ; not used
.endproc
