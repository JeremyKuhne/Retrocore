; retrocore: style=strict

;; Copies between BASIC's memory and page 7, and the end of the +2A's and +3's ROM 1.

;; Copies bytes from the memory with page 0 in it to that with page 7. A byte goes through A' while the pages change.
;;
;; It doesn't use the stack while the pages change, as BASIC's can be in page 0.
;; In: HL = the bytes; DE = where to; BC = how many, not 0
;; Out: HL = the byte after them; DE = the byte after the copy
;; Keeps: IX, IY
.proc CopyToPage7
    DI
    EXX
    LD BC,BankPort
    EXX
    Next:
    EXX
    LD A,ROM_LOW
    OUT [C],A
    EXX
    LD A,[HL]
    EX AF,AF'
    EXX
    LD A,ROM_LOW|BANK_PAGE
    OUT [C],A
    EXX
    EX AF,AF'
    LD [DE],A
    INC HL
    INC DE
    DEC BC
    LD A,B
    OR C
    JR NZ,Next
    LD A,[BankSwitch]
    LD BC,BankPort
    OUT [C],A
    EI
    RET
.endproc

;; Copies bytes from the memory with page 7 in it to that with page 0.
;; In: HL = the bytes; DE = where to; BC = how many, not 0
;; Out: HL = the byte after them; DE = the byte after the copy
;; Keeps: IX, IY
.proc CopyFromPage7
    DI
    EXX
    LD BC,BankPort
    EXX
    Next:
    EXX
    LD A,ROM_LOW|BANK_PAGE
    OUT [C],A
    EXX
    LD A,[HL]
    EX AF,AF'
    EXX
    LD A,ROM_LOW
    OUT [C],A
    EXX
    EX AF,AF'
    LD [DE],A
    INC HL
    INC DE
    DEC BC
    LD A,B
    OR C
    JR NZ,Next
    LD A,[BankSwitch]
    LD BC,BankPort
    OUT [C],A
    EI
    RET
    .res $3FFF - *, $FF                 ; not used
    .byte $72                           ; makes the sum of the ROM's bytes 0
.endproc
