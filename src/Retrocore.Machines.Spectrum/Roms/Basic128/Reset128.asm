; retrocore: style=strict

;; The first bytes of the 128's and +2's editor ROM.

;; The start, after a reset. It waits for about a fifth of a second.
.proc Reset
    DI
    LD BC,$692B                         ; 26 T-states each
    Wait:
    DEC BC
    LD A,B
    OR C
    JR NZ,Wait
    JP Start
    .res 4,0                            ; not used
.endproc
