; retrocore: style=strict

;; Printing of texts.

;; Prints a text whose last character has bit 7 set.
;; In: DE = the text
;; Out: DE = the byte after it
.proc PrintText
    LD A,[DE]
    AND $7F
    PUSH DE
    RST $10
    POP DE
    LD A,[DE]
    INC DE
    ADD A,A
    JR NC,PrintText
    RET
.endproc
