; retrocore: style=strict

;; The first bytes of the +2A's and +3's editor ROM.

;; The start, after a reset. It waits for about a fifth of a second.
.proc Reset
    DI
    LD BC,$6C03                         ; 26 T-states each
    Wait:
    DEC BC
    LD A,B
    OR C
    JR NZ,Wait
    JP Start
    .byte "ED"                          ; not used
    .res 2,0                            ; not used
.endproc
