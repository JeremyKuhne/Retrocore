; retrocore: style=strict

;; What is left of the first bank's end at the end of the kernel's: the last bytes of <BootSectorCode>, from within an
;; instruction on. Nothing uses them.
KernelLeftover:
    .byte $9F, $C0, $0E, $0F, $CD, $7D, $F3, $3C, $CA, $63, $C0, $11
    .byte $00, $01, $0E, $1A, $CD, $7D, $F3, $21, $01, $00, $22, $AD
    .byte $C0, $21, $00, $3F, $11, $9F, $C0, $0E, $27, $CD, $7D, $F3
    .byte $C3, $00, $01, $58, $C0, $CD, $00, $00, $79, $E6, $FE, $FE
    .byte $02, $C2, $6A, $C0, $3A, $C4, $C0, $A7, $CA, $22, $40, $11
    .byte $79, $C0, $0E, $09, $CD, $7D, $F3, $0E, $07, $CD, $7D, $F3
    .byte $18, $B2
    .byte "Boot error", $0D, $0A, "Press any key for retry", $0D, $0A, "$", 0
    .byte "MSXDOS  SYS"
    .res 0, $00
