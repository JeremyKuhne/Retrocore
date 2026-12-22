; retrocore: style=strict
;; What the file's length takes in after the interpreter's last routine: 8 zeros or 9, and then what was in memory when
;; Apple built each file. Pascal 1.0's and SOS 1.1's run up to $B800, where SOS starts, and what they have there is code
;; from an older <UnitIo.asm>. SOS 1.0's runs up to $C000. Nothing uses any of it.

.if VERSION < 100
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $FE, $30
.elseif SYSTEM_UTILITIES && VERSION < 110
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $0E, $28, $00, $00, $02, $00, $01
    .byte $01, $7E, $F0, $0D, $A5, $8D, $D0, $0D, $A0, $00, $A9, $03, $91, $9C, $4C, $F5
    .byte $96, $A5, $89, $F0, $F3, $AD, $99, $16, $8D, $7D, $16, $A6, $7A, $4C, $87, $B5
    .byte $A5, $7E, $D0, $3F, $20, $59, $B6, $20, $5A, $B4, $A2, $00, $81, $7C, $A4, $80
    .byte $D0, $24, $A0, $52, $D1, $9C, $D0, $1E, $A0, $01, $C4, $86, $F0, $03, $4C, $F5
    .byte $96, $A9, $00, $81, $7C, $E6, $7C, $D0, $02, $E6, $7D, $C6, $7A, $D0, $F4, $C6
    .byte $7B, $10, $F0, $4C, $F5, $96, $A4, $76, $D0, $10, $20, $9D, $B5, $20, $0A, $B6
    .byte $4C, $7F, $B5, $A2, $00, $A1, $7C, $20, $9D, $B5, $E6, $7C, $D0, $02, $E6, $7D
    .byte $C6, $7A, $D0, $AC, $C6, $7B, $10, $A8, $A5, $7E, $F0, $09, $A5, $86, $C9, $03
    .byte $B0, $03, $20, $0A, $B6, $4C, $F5, $96, $A4, $80, $D0, $2B, $A4, $86, $B6, $C7
    .byte $F0, $1B, $38, $E9, $1F, $85, $90, $A9, $20, $C6, $90, $F0, $09, $20, $4C, $B6
    .byte $20, $64, $B4, $4C, $AC, $B5, $A2, $00, $A4, $86, $96, $C7, $60, $C9, $10, $D0
    .byte $06, $A9, $01, $99, $C7, $00, $60, $A4, $82, $D0, $13, $C9, $0D, $D0, $0F, $20
    .byte $4C, $B6, $20, $64, $B4, $A9, $0A, $20, $4C, $B6, $20, $64, $B4, $60, $20, $4C
    .byte $B6, $20, $64, $B4, $60, $A8, $38, $A5, $AB, $E5, $5C, $A5, $AC, $E5, $5D, $90
    .byte $06, $20, $0A, $B6, $4C, $FE, $B5, $A2, $00, $98, $A0
.elseif SYSTEM_UTILITIES
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $2A, $34, $00, $00, $02, $00
.elseif VERSION < 110
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $E0, $35, $00, $00, $02, $00, $01
    .byte $01, $7E, $F0, $0D, $A5, $8D, $D0, $0D, $A0, $00, $A9, $03, $91, $9C, $4C, $F5
    .byte $89, $A5, $89, $F0, $F3, $AD, $99, $16, $8D
.elseif VERSION < 120
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $3A, $42, $00, $00, $02
.else
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $9C, $43, $00, $00, $02, $00
.endif
