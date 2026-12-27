; retrocore: style=strict

;; THE FM BIOS'S VOICES ($4751-$4FFF)
;;
;; The 64 voices of the FM BIOS, each as the chip's registers 0 to 7. Their numbers are those of BASIC's <Voices>, and
;; most bytes are the same. But register 3 is always $20, and so is register 2 for 48 voices; and register 6, the first
;; operator's sustain and release, repeats register 7, the second's, for all but number 39.

    .res $4C00 - *, $FF

;; Each voice's 8 bytes: for the first and the second operator, the tremolo, vibrato, envelope and multiple of the
;; frequency; the level of the first operator; the feedback and wave shapes; and the attack and decay, and the sustain
;; level and release rate, for the two operators again.
RomVoices:
    .byte $11, $11, $20, $20, $FF, $B2, $F4, $F4 ; 0, Piano 1
    .byte $30, $10, $20, $20, $FB, $B2, $F3, $F3 ; 1, Piano 2
    .byte $61, $61, $20, $20, $B4, $56, $17, $17 ; 2, Violin
    .byte $31, $31, $20, $20, $43, $43, $26, $26 ; 3, Flute
    .byte $A2, $30, $20, $20, $88, $54, $06, $06 ; 4, Clarinet
    .byte $31, $34, $20, $20, $72, $56, $1C, $1C ; 5, Oboe
    .byte $71, $71, $20, $20, $53, $52, $24, $24 ; 6, Trumpet
    .byte $34, $30, $20, $20, $50, $30, $06, $06 ; 7, PipeOrgn
    .byte $FF, $52, $20, $20, $D9, $D9, $24, $24 ; 8, Xylophon
    .byte $63, $63, $20, $20, $FC, $F8, $29, $29 ; 9, Organ
    .byte $41, $41, $20, $20, $A3, $A3, $05, $05 ; 10, Guitar
    .byte $53, $53, $20, $20, $F5, $F5, $03, $03 ; 11, Santool
    .byte $23, $43, $29, $20, $BF, $BF, $05, $05 ; 12, Elecpian
    .byte $03, $09, $20, $20, $D2, $B4, $F5, $F5 ; 13, Clavicod
    .byte $01, $00, $20, $20, $A3, $E2, $F4, $F4 ; 14, Harpsicd
    .byte $01, $01, $20, $20, $C0, $B4, $F6, $F6 ; 15, Harpscd2
    .byte $F1, $F1, $20, $20, $D1, $D1, $F2, $F2 ; 16, Vibraphn
    .byte $11, $11, $20, $20, $FC, $D2, $83, $83 ; 17, Koto
    .byte $01, $10, $20, $20, $CA, $E6, $24, $24 ; 18, Taiko
    .byte $E0, $F4, $20, $20, $F1, $F0, $08, $08 ; 19, Engine
    .byte $FF, $70, $20, $20, $1F, $1F, $01, $01 ; 20, UFO
    .byte $11, $11, $20, $20, $FA, $F2, $F4, $F4 ; 21, SynBell
    .byte $A6, $42, $20, $20, $B9, $B9, $02, $02 ; 22, Chime
    .byte $31, $31, $20, $20, $F9, $F9, $04, $04 ; 23, SynBass
    .byte $42, $44, $20, $20, $94, $B0, $F6, $F6 ; 24, Synthsiz
    .byte $03, $03, $20, $20, $D9, $D9, $06, $06 ; 25, SynPercu
    .byte $40, $00, $20, $20, $D9, $D9, $04, $04 ; 26, SynRhyth
    .byte $03, $03, $20, $20, $FF, $FF, $06, $06 ; 27, HarmDrum
    .byte $18, $11, $20, $20, $F5, $F5, $26, $26 ; 28, Cowbell
    .byte $0B, $04, $20, $20, $F5, $F5, $27, $27 ; 29, ClseHiht
    .byte $40, $40, $20, $20, $D0, $D6, $27, $27 ; 30, SnareDrm
    .byte $00, $01, $20, $20, $E3, $E3, $25, $25 ; 31, BassDrum
    .byte $11, $11, $08, $20, $FA, $B2, $F4, $F4 ; 32, Piano 3
    .byte $11, $11, $BD, $20, $C0, $B2, $F4, $F4 ; 33, Elecpia2
    .byte $19, $53, $FF, $20, $E7, $95, $03, $03 ; 34, Santool2
    .byte $30, $70, $FF, $20, $42, $62, $24, $24 ; 35, Brass
    .byte $62, $71, $25, $20, $64, $43, $26, $26 ; 36, Flute 2
    .byte $21, $03, $2B, $20, $90, $D4, $F5, $F5 ; 37, Clavicd2
    .byte $01, $03, $0A, $20, $90, $A4, $F5, $F5 ; 38, Clavicd3
    .byte $43, $53, $0E, $20, $B5, $E9, $84, $04 ; 39, Koto 2
    .byte $34, $30, $20, $20, $50, $30, $06, $06 ; 40, PipeOrg2
    .byte $33, $33, $20, $20, $F5, $F5, $15, $15 ; 41, PohdsPLA
    .byte $13, $13, $34, $20, $F5, $F5, $03, $03 ; 42, RohdsPRA
    .byte $61, $21, $20, $20, $76, $54, $06, $06 ; 43, Orch L
    .byte $63, $70, $20, $20, $4B, $4B, $15, $15 ; 44, Orch R
    .byte $A1, $A1, $20, $20, $76, $54, $07, $07 ; 45, SynViol
    .byte $61, $78, $20, $20, $85, $F2, $03, $03 ; 46, SynOrgan
    .byte $31, $71, $35, $20, $B6, $F9, $26, $26 ; 47, SynBrass
    .byte $61, $71, $AD, $20, $75, $F2, $03, $03 ; 48, Tube
    .byte $03, $0C, $14, $20, $A7, $FC, $15, $15 ; 49, Shamisen
    .byte $13, $32, $20, $20, $20, $85, $AF, $AF ; 50, Magical
    .byte $F1, $31, $FF, $20, $23, $40, $09, $09 ; 51, Huwawa
    .byte $F0, $74, $B7, $20, $5A, $43, $FC, $FC ; 52, WnderFlt
    .byte $20, $71, $20, $20, $D5, $D5, $06, $06 ; 53, Hardrock
    .byte $30, $32, $20, $20, $40, $40, $74, $74 ; 54, Machine
    .byte $30, $32, $20, $20, $40, $40, $74, $74 ; 55, MachineV
    .byte $01, $08, $20, $20, $78, $F8, $F9, $F9 ; 56, Comic
    .byte $C8, $C0, $20, $20, $F7, $F7, $F9, $F9 ; 57, SE_Comic
    .byte $49, $40, $29, $20, $F9, $F9, $05, $05 ; 58, SE_Laser
    .byte $CD, $42, $20, $20, $A2, $F0, $01, $01 ; 59, SE_Noise
    .byte $51, $42, $20, $20, $13, $10, $01, $01 ; 60, SE_Star
    .byte $51, $42, $20, $20, $13, $10, $01, $01 ; 61, SE_Star2
    .byte $30, $34, $20, $20, $23, $70, $02, $02 ; 62, Engine 2
    .byte $00, $00, $20, $20, $00, $00, $FF, $FF ; 63, Silence
    .res $5000 - *, $FF
