; retrocore: style=strict

;; The end of the +2A's and +3's editor ROM: the entry for +3DOS, and the byte for the ROM's sum.

    .res $3FF0 - *                      ; not used

;; Where +3DOS calls <AskOnLowerScreen>.
.proc DosMessageEntry
    JP AskOnLowerScreen
    .res $3FFF - *, $FF                 ; not used
    .byte $8B                           ; makes the sum of the ROM's bytes 0
.endproc
