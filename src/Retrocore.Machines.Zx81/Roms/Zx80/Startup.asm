; retrocore: style=strict

;; LIST, and the start of the computer, which NEW does too.

;; The statement LIST: makes a line the current one, which the editor lists.
;; In: BC = the line, or 0
.proc ListStatement
    RES 7,B                             ; no higher than 16383
    RES 6,B
    LD [EditedLine],BC
    POP BC                              ; drops the return address
    JR NewLine
.endproc

;; Finds the end of RAM, and clears it.
;;
;; Each byte from the top down gets a 1. Then each one that a `DEC` makes 0 is RAM.
;; In: HL = the last address to try; A = the high byte of the one to stop at
.proc TestRam
    LD [HL],1
    DEC HL
    CP H
    JR NZ,TestRam
    NextByte:
    INC HL
    DEC [HL]
    JR Z,NextByte                       ; this is RAM, and is 0 now
    LD SP,HL
    PUSH AF                             ; the last word has the high byte <ROM_END>, for <ReturnStatement>
    LD A,>Font                          ; the hardware takes the characters' shapes from there
    LD I,A
    IM 1
    LD IY,ErrorNumber
    LD HL,ProgramStart
    LD [VariablesStart],HL
    LD [HL],VARIABLES_END
    INC HL
    LD [EditLine],HL
.endproc
