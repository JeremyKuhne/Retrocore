; retrocore: style=strict
;; TOS 2.06: THE START'S DATA
;;
;; What only the start of TOS 2.06 uses. Tos.asm describes the system as a whole.

;; The picture that the start shows: Atari's sign, <LOGO_LINES> lines of <LOGO_WORDS> words.
AtariLogo:
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $79FF, $3C00, $0000, $0000
    .dbyt $0000, $0000, $F9FF, $3E00, $0000, $0000
    .dbyt $0000, $0000, $F9FF, $3E00, $0000, $0000
    .dbyt $0000, $0000, $F9FF, $3E00, $0000, $0000
    .dbyt $0000, $0000, $F9FF, $3E00, $0000, $0000
    .dbyt $0000, $0000, $F9FF, $3E00, $0000, $0000
    .dbyt $0000, $0000, $F9FF, $3E00, $0000, $0000
    .dbyt $0000, $0001, $F9FF, $3F00, $0000, $0000
    .dbyt $0000, $0001, $F9FF, $3F00, $0000, $0000
    .dbyt $0000, $0001, $F9FF, $3F00, $0000, $0000
    .dbyt $0000, $0001, $F9FF, $3F00, $0000, $0000
    .dbyt $0000, $0003, $F9FF, $3F80, $0000, $0000
    .dbyt $0000, $0003, $F9FF, $3F80, $0000, $0000
    .dbyt $0000, $0003, $F9FF, $3F80, $0000, $0000
    .dbyt $0000, $0007, $F1FF, $1FC0, $0000, $0000
    .dbyt $0000, $0007, $F1FF, $1FC0, $0000, $0000
    .dbyt $0000, $000F, $F1FF, $1FE0, $0000, $0000
    .dbyt $0000, $000F, $F1FF, $1FE0, $0000, $0000
    .dbyt $0000, $001F, $E1FF, $0FF0, $0000, $0000
    .dbyt $0000, $003F, $E1FF, $0FF8, $0000, $0000
    .dbyt $0000, $003F, $E1FF, $0FF8, $0000, $0000
    .dbyt $0000, $007F, $C1FF, $07FC, $0000, $0000
    .dbyt $0000, $00FF, $C1FF, $07FE, $0000, $0000
    .dbyt $0000, $01FF, $81FF, $03FF, $0000, $0000
    .dbyt $0000, $03FF, $81FF, $03FF, $8000, $0000
    .dbyt $0000, $07FF, $01FF, $01FF, $C000, $0000
    .dbyt $0000, $0FFE, $01FF, $00FF, $E000, $0000
    .dbyt $0000, $1FFE, $01FF, $00FF, $F000, $0000
    .dbyt $0000, $7FFC, $01FF, $007F, $FC00, $0000
    .dbyt $0000, $FFF8, $01FF, $003F, $FE00, $0000
    .dbyt $0003, $FFF0, $01FF, $001F, $FF80, $0000
    .dbyt $001F, $FFE0, $01FF, $000F, $FFF0, $0000
    .dbyt $00FF, $FFC0, $01FF, $0007, $FFFE, $0000
    .dbyt $00FF, $FF80, $01FF, $0003, $FFFE, $0000
    .dbyt $00FF, $FF00, $01FF, $0001, $FFFE, $0000
    .dbyt $00FF, $FC00, $01FF, $0000, $7FFE, $0000
    .dbyt $00FF, $F800, $01FF, $0000, $3FFE, $0000
    .dbyt $00FF, $E000, $01FF, $0000, $0FFE, $0000
    .dbyt $00FF, $8000, $01FF, $0000, $03FE, $0000
    .dbyt $00FC, $0000, $01FF, $0000, $007E, $0000
    .dbyt $00E0, $0000, $01FF, $0000, $000E, $0000
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $C07F, $FE03, $0007, $C01E, $0700
    .dbyt $0001, $E07F, $FE07, $801F, $F81E, $18C0
    .dbyt $0003, $E07F, $FE0F, $803F, $FC1E, $1740
    .dbyt $0003, $F07F, $FE0F, $C03F, $FE1E, $2520
    .dbyt $0003, $F07F, $FE0F, $C03F, $FE1E, $2620
    .dbyt $0007, $F803, $C01F, $E03C, $1F1E, $2520
    .dbyt $0007, $F803, $C01F, $E03C, $0F1E, $1540
    .dbyt $0007, $F803, $C01F, $E03C, $0F1E, $18C0
    .dbyt $000F, $7C03, $C03D, $F03C, $0F1E, $0700
    .dbyt $000F, $3C03, $C03C, $F03C, $0F1E, $0000
    .dbyt $000F, $3C03, $C03C, $F03C, $1E1E, $0000
    .dbyt $001E, $3E03, $C078, $F83C, $7E1E, $0000
    .dbyt $001E, $1E03, $C078, $783D, $FC1E, $0000
    .dbyt $001E, $1E03, $C078, $783D, $F81E, $0000
    .dbyt $003E, $1F03, $C0F8, $7C3D, $E01E, $0000
    .dbyt $003F, $FF03, $C0FF, $FC3D, $E01E, $0000
    .dbyt $003F, $FF03, $C0FF, $FC3D, $E01E, $0000
    .dbyt $007F, $FF83, $C1FF, $FE3C, $F01E, $0000
    .dbyt $007F, $FF83, $C1FF, $FE3C, $F81E, $0000
    .dbyt $0078, $0783, $C1E0, $1E3C, $781E, $0000
    .dbyt $00F8, $07C3, $C3E0, $1F3C, $3C1E, $0000
    .dbyt $00F0, $07C3, $C3C0, $1F3C, $3E1E, $0000
    .dbyt $00F0, $03C3, $C3C0, $0F3C, $1E1E, $0000
    .dbyt $01F0, $03E3, $C7C0, $0FBC, $1F1E, $0000
    .dbyt $01E0, $01E3, $C780, $07B8, $0F1E, $0000

;; An entry of <ChecksumTable>: the remainder of a byte, taken bit by bit.
;; Parameters:
;;   value = the byte
.macro ChecksumEntry value
    ChecksumRest .set value << 8
    .repeat 8
        .if ChecksumRest & $8000
            ChecksumRest .set (ChecksumRest << 1 ^ CHECKSUM_POLYNOMIAL) & $FFFF
        .else
            ChecksumRest .set ChecksumRest << 1
        .endif
    .endrepeat
    .dbyt ChecksumRest
.endmacro

;; The remainders by which <Checksum> takes a whole byte at once: a word for each byte.
ChecksumTable:
    .repeat 256, Value
    ChecksumEntry Value
    .endrepeat
