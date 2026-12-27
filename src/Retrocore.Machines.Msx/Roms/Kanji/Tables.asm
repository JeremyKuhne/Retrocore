; retrocore: style=strict

;; TABLES ($7234-$7453)

;; The colors that `CALL PALETTE` sets without arguments: for each a byte with red in the high half and blue in the low
;; one, and one with green.
UsualPalette:
    .byte $00, $00, $00, $00, $11, $06, $33, $07
    .byte $17, $01, $27, $03, $51, $01, $27, $06
    .byte $71, $01, $73, $03, $61, $06, $64, $06
    .byte $11, $04, $65, $02, $55, $05, $77, $07

;; Makes 6 dots out of 8, for a byte of a character that is shown 12 dots wide instead of 16. Dots that stand next to
;; each other in the middle of each half are joined: bits 7, 6 or 5, 4, 3, 2 or 1, and 0 of the index make bits 7 to 2.
SqueezeTable:
    .byte $00, $04, $08, $0C, $08, $0C, $08, $0C, $10, $14, $18, $1C, $18, $1C, $18, $1C
    .byte $20, $24, $28, $2C, $28, $2C, $28, $2C, $30, $34, $38, $3C, $38, $3C, $38, $3C
    .byte $40, $44, $48, $4C, $48, $4C, $48, $4C, $50, $54, $58, $5C, $58, $5C, $58, $5C
    .byte $60, $64, $68, $6C, $68, $6C, $68, $6C, $70, $74, $78, $7C, $78, $7C, $78, $7C
    .byte $40, $44, $48, $4C, $48, $4C, $48, $4C, $50, $54, $58, $5C, $58, $5C, $58, $5C
    .byte $60, $64, $68, $6C, $68, $6C, $68, $6C, $70, $74, $78, $7C, $78, $7C, $78, $7C
    .byte $40, $44, $48, $4C, $48, $4C, $48, $4C, $50, $54, $58, $5C, $58, $5C, $58, $5C
    .byte $60, $64, $68, $6C, $68, $6C, $68, $6C, $70, $74, $78, $7C, $78, $7C, $78, $7C
    .byte $80, $84, $88, $8C, $88, $8C, $88, $8C, $90, $94, $98, $9C, $98, $9C, $98, $9C
    .byte $A0, $A4, $A8, $AC, $A8, $AC, $A8, $AC, $B0, $B4, $B8, $BC, $B8, $BC, $B8, $BC
    .byte $C0, $C4, $C8, $CC, $C8, $CC, $C8, $CC, $D0, $D4, $D8, $DC, $D8, $DC, $D8, $DC
    .byte $E0, $E4, $E8, $EC, $E8, $EC, $E8, $EC, $F0, $F4, $F8, $FC, $F8, $FC, $F8, $FC
    .byte $C0, $C4, $C8, $CC, $C8, $CC, $C8, $CC, $D0, $D4, $D8, $DC, $D8, $DC, $D8, $DC
    .byte $E0, $E4, $E8, $EC, $E8, $EC, $E8, $EC, $F0, $F4, $F8, $FC, $F8, $FC, $F8, $FC
    .byte $C0, $C4, $C8, $CC, $C8, $CC, $C8, $CC, $D0, $D4, $D8, $DC, $D8, $DC, $D8, $DC
    .byte $E0, $E4, $E8, $EC, $E8, $EC, $E8, $EC, $F0, $F4, $F8, $FC, $F8, $FC, $F8, $FC

;; The half-wide katakana for each place in the rows of kana in JIS, from $21 on: the character and the sound mark after
;; it, or 0 for none. The rows of hiragana, $24, and katakana, $25, share the table. Those at the end that have no
;; half-wide form get the nearest one. Vu is wrong: it has be, $CD and $DE, for u with the sound mark.
HalfKana:
    .byte $A7, $00,  $B1, $00,  $A8, $00,  $B2, $00,  $A9, $00,  $B3, $00  ; small a, a, small i, i, small u, u
    .byte $AA, $00,  $B4, $00,  $AB, $00,  $B5, $00,  $B6, $00,  $B6, $DE  ; small e, e, small o, o, ka, ga
    .byte $B7, $00,  $B7, $DE,  $B8, $00,  $B8, $DE,  $B9, $00,  $B9, $DE  ; ki, gi, ku, gu, ke, ge
    .byte $BA, $00,  $BA, $DE,  $BB, $00,  $BB, $DE,  $BC, $00,  $BC, $DE  ; ko, go, sa, za, si, zi
    .byte $BD, $00,  $BD, $DE,  $BE, $00,  $BE, $DE,  $BF, $00,  $BF, $DE  ; su, zu, se, ze, so, zo
    .byte $C0, $00,  $C0, $DE,  $C1, $00,  $C1, $DE,  $AF, $00,  $C2, $00  ; ta, da, ti, di, small tu, tu
    .byte $C2, $DE,  $C3, $00,  $C3, $DE,  $C4, $00,  $C4, $DE,  $C5, $00  ; du, te, de, to, do, na
    .byte $C6, $00,  $C7, $00,  $C8, $00,  $C9, $00,  $CA, $00,  $CA, $DE  ; ni, nu, ne, no, ha, ba
    .byte $CA, $DF,  $CB, $00,  $CB, $DE,  $CB, $DF,  $CC, $00,  $CC, $DE  ; pa, hi, bi, pi, hu, bu
    .byte $CC, $DF,  $CD, $00,  $CD, $DE,  $CD, $DF,  $CE, $00,  $CE, $DE  ; pu, he, be, pe, ho, bo
    .byte $CE, $DF,  $CF, $00,  $D0, $00,  $D1, $00,  $D2, $00,  $D3, $00  ; po, ma, mi, mu, me, mo
    .byte $AC, $00,  $D4, $00,  $AD, $00,  $D5, $00,  $AE, $00,  $D6, $00  ; small ya, ya, small yu, yu, small yo, yo
    .byte $D7, $00,  $D8, $00,  $D9, $00,  $DA, $00,  $DB, $00,  $DC, $00  ; ra, ri, ru, re, ro, small wa
    .byte $DC, $00,  $B2, $00,  $B4, $00,  $A6, $00,  $DD, $00,  $CD, $DE  ; wa, wi, we, wo, n, vu
    .byte $B6, $00,  $B9, $00  ; small ka, small ke

;; The place in row $21 of JIS for each sign of <SingleSigns>.
WideSigns:
    .byte $21, $2A, $49, $74, $70, $73, $75, $47, $4A, $4B, $76, $5C, $24, $3D
    .byte $25, $3F, $27, $28, $63, $61, $64, $29, $77, $4E, $6F, $4F, $30, $32
    .byte $46, $50, $43, $51, $41, $23, $56, $57, $22, $26, $3C, $5D, $2B, $2C

;; The signs of one byte: those of ASCII, and the Japanese ones from $A1 on.
SingleSigns:
    .byte " !", $22, "#$%&'()*+,-./:;<=>?@[", $5C, "]^_`{|"
    .byte "}~", $A1, $A2, $A3, $A4, $A5, $B0, "-", $DE, $DF
