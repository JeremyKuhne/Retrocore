; retrocore: style=strict

;; BASIC'S VOICES ($6E0C-$760B)

;; A voice of <Voices>: its name, transposition, feedback, and the bytes of the two operators.
.macro FmVoice name, transpose, feedback, a0, a1, a2, a3, a4, b0, b1, b2, b3, b4
    .byte name
    .word transpose
    .byte feedback, 0, 0, 0, 0, 0
    .byte a0, a1, a2, a3, a4, 0, 0, 0
    .byte b0, b1, b2, b3, b4, 0, 0, 0
.endmacro

;; The 64 voices of `CALL VOICE` and the command @ of `PLAY`, 32 bytes each. The names are not used here.
;;
;; - 0-7: the name.
;; - 8-9 (<FM_VOICE_TRANSPOSE>): a transposition, in 256ths of a semitone.
;; - 10 (<FM_VOICE_FEEDBACK>): the feedback in bits 1 to 3; the others are for the MSX-AUDIO.
;; - 16-20 (<FM_VOICE_OPERATOR_0>) and 24-28: for each of the two operators, the tremolo, vibrato, envelope and multiple
;;   of the frequency; the key scale and level; the attack and decay; the sustain level and release rate; and how much
;;   the velocity does, for the MSX-AUDIO.
;; - The rest is 0.
Voices:
    FmVoice "Piano 1 ", 0, $0A, $31, $0E, $D9, $11, $30, $11, $00, $B2, $F4, $70 ; 0
    FmVoice "Piano 2 ", 3072, $08, $30, $0F, $D9, $10, $30, $10, $00, $B2, $F3, $70 ; 1
    FmVoice "Violin  ", 3072, $6E, $61, $12, $B4, $14, $10, $61, $00, $56, $17, $80 ; 2
    FmVoice "Flute   ", 3072, $0E, $61, $20, $6C, $18, $40, $31, $03, $43, $26, $80 ; 3
    FmVoice "Clarinet", 3072, $0E, $A2, $A0, $88, $14, $40, $30, $00, $54, $06, $80 ; 4
    FmVoice "Oboe    ", 0, $0A, $31, $20, $72, $0A, $40, $34, $01, $56, $1C, $80 ; 5
    FmVoice "Trumpet ", 0, $6E, $31, $16, $51, $26, $40, $71, $03, $52, $24, $60 ; 6
    FmVoice "PipeOrgn", 1, $0C, $34, $37, $50, $76, $30, $30, $00, $30, $06, $80 ; 7
    FmVoice "Xylophon", 0, $0A, $17, $18, $88, $66, $80, $52, $00, $D9, $24, $80 ; 8
    FmVoice "Organ   ", 0, $ED, $E1, $0A, $FC, $28, $70, $63, $05, $F8, $29, $70 ; 9
    FmVoice "Guitar  ", 0, $0A, $02, $15, $A3, $75, $20, $41, $00, $A3, $05, $60 ; 10
    FmVoice "Santool ", -1792 & $FFFF, $0C, $19, $0C, $C7, $11, $10, $53, $03, $F5, $03, $60 ; 11
    FmVoice "Elecpian", -4864 & $FFFF, $0E, $23, $0F, $DD, $4A, $20, $43, $00, $BF, $05, $50 ; 12
    FmVoice "Clavicod", -4864 & $FFFF, $0C, $03, $11, $D2, $F4, $20, $09, $08, $B4, $F5, $60 ; 13
    FmVoice "Harpsicd", 3072, $0D, $01, $06, $A3, $F4, $40, $00, $19, $E2, $F4, $00 ; 14
    FmVoice "Harpscd2", 0, $0C, $01, $11, $C0, $01, $20, $01, $08, $B4, $F6, $80 ; 15
    FmVoice "Vibraphn", 0, $EC, $F9, $24, $95, $E5, $80, $F1, $00, $D1, $F2, $70 ; 16
    FmVoice "Koto    ", 0, $0C, $13, $0C, $FC, $33, $30, $11, $00, $D2, $83, $80 ; 17
    FmVoice "Taiko   ", -3072 & $FFFF, $0E, $01, $0E, $CA, $44, $20, $10, $00, $E6, $24, $80 ; 18
    FmVoice "Engine  ", -6144 & $FFFF, $6E, $E0, $1B, $11, $04, $40, $F4, $80, $F0, $08, $50 ; 19
    FmVoice "UFO     ", 3072, $EE, $FF, $19, $50, $05, $60, $70, $00, $1F, $01, $40 ; 20
    FmVoice "SynBell ", 0, $0E, $13, $11, $FA, $21, $30, $11, $00, $F2, $F4, $80 ; 21
    FmVoice "Chime   ", 0, $EA, $A6, $10, $FB, $11, $20, $42, $0B, $B9, $02, $60 ; 22
    FmVoice "SynBass ", -3080 & $FFFF, $0C, $40, $89, $C7, $14, $40, $31, $00, $F9, $04, $80 ; 23
    FmVoice "Synthsiz", -6144 & $FFFF, $6C, $42, $0B, $94, $33, $00, $44, $05, $B0, $F6, $50 ; 24
    FmVoice "SynPercu", -3072 & $FFFF, $0E, $01, $0B, $BA, $25, $60, $03, $00, $D9, $06, $80 ; 25
    FmVoice "SynRhyth", 3072, $0E, $40, $00, $FA, $37, $40, $00, $00, $D9, $04, $00 ; 26
    FmVoice "HarmDrum", -7936 & $FFFF, $0E, $02, $09, $CB, $39, $60, $03, $00, $FF, $06, $80 ; 27
    FmVoice "Cowbell ", -3072 & $FFFF, $0A, $18, $09, $F8, $26, $20, $11, $00, $F5, $26, $60 ; 28
    FmVoice "ClseHiht", 6144, $0E, $0B, $09, $F0, $01, $80, $04, $00, $F5, $27, $80 ; 29
    FmVoice "SnareDrm", 0, $6E, $40, $07, $D0, $01, $80, $40, $00, $D6, $27, $80 ; 30
    FmVoice "BassDrum", -3072 & $FFFF, $0C, $00, $07, $CB, $36, $40, $01, $00, $E3, $25, $80 ; 31
    FmVoice "Piano 3 ", 0, $08, $11, $08, $FA, $20, $30, $11, $00, $B2, $F4, $70 ; 32
    FmVoice "Elecpia2", 0, $00, $11, $11, $C0, $01, $10, $11, $00, $B2, $F4, $80 ; 33
    FmVoice "Santool2", -4864 & $FFFF, $0E, $19, $15, $E7, $21, $80, $53, $03, $95, $03, $60 ; 34
    FmVoice "Brass   ", 0, $6E, $30, $19, $42, $26, $40, $70, $00, $62, $24, $60 ; 35
    FmVoice "Flute 2 ", 3072, $0E, $62, $25, $64, $12, $40, $71, $03, $43, $26, $80 ; 36
    FmVoice "Clavicd2", 3072, $0A, $21, $0B, $90, $02, $50, $03, $03, $D4, $F5, $60 ; 37
    FmVoice "Clavicd3", 3072, $0A, $01, $0A, $90, $03, $40, $03, $03, $A4, $F5, $60 ; 38
    FmVoice "Koto 2  ", -4864 & $FFFF, $0A, $43, $0E, $B5, $84, $50, $53, $81, $E9, $04, $60 ; 39
    FmVoice "PipeOrg2", 0, $0C, $34, $26, $50, $76, $30, $30, $00, $30, $06, $80 ; 40
    FmVoice "PohdsPLA", -4864 & $FFFF, $0C, $73, $5A, $99, $14, $60, $33, $00, $F5, $15, $80 ; 41
    FmVoice "RohdsPRA", -4864 & $FFFF, $0A, $73, $16, $F9, $33, $60, $13, $00, $F5, $03, $50 ; 42
    FmVoice "Orch L  ", 3072, $0E, $61, $15, $76, $23, $40, $21, $00, $54, $06, $70 ; 43
    FmVoice "Orch R  ", 0, $0E, $63, $1B, $75, $45, $60, $70, $00, $4B, $15, $70 ; 44
    FmVoice "SynViol ", 3072, $0A, $61, $0A, $76, $12, $40, $A1, $02, $54, $07, $80 ; 45
    FmVoice "SynOrgan", -3072 & $FFFF, $0A, $61, $0D, $85, $14, $40, $78, $08, $F2, $03, $60 ; 46
    FmVoice "SynBrass", -3072 & $FFFF, $0E, $31, $15, $B6, $03, $40, $71, $00, $F9, $26, $60 ; 47
    FmVoice "Tube    ", -3072 & $FFFF, $0A, $61, $0D, $75, $18, $40, $71, $00, $F2, $03, $60 ; 48
    FmVoice "Shamisen", -4864 & $FFFF, $0C, $03, $14, $A7, $13, $50, $0C, $03, $FC, $15, $60 ; 49
    FmVoice "Magical ", -3072 & $FFFF, $06, $13, $80, $20, $03, $60, $32, $00, $85, $AF, $40 ; 50
    FmVoice "Huwawa  ", 0, $0A, $F1, $17, $23, $14, $20, $31, $00, $40, $09, $80 ; 51
    FmVoice "WnderFlt", 0, $EE, $F0, $17, $5A, $06, $40, $74, $40, $43, $FC, $80 ; 52
    FmVoice "Hardrock", 0, $6C, $20, $0D, $C1, $56, $20, $71, $02, $D5, $06, $60 ; 53
    FmVoice "Machine ", -3072 & $FFFF, $0C, $30, $06, $40, $04, $80, $32, $00, $40, $74, $30 ; 54
    FmVoice "MachineV", -3072 & $FFFF, $06, $30, $03, $40, $04, $80, $32, $00, $40, $74, $30 ; 55
    FmVoice "Comic   ", -3072 & $FFFF, $0E, $01, $0D, $78, $7F, $40, $08, $00, $F8, $F9, $00 ; 56
    FmVoice "SE_Comic", -6144 & $FFFF, $6A, $C8, $0B, $76, $11, $40, $C0, $00, $F7, $F9, $00 ; 57
    FmVoice "SE_Laser", 12288, $6E, $49, $0B, $B4, $FF, $20, $40, $00, $F9, $05, $60 ; 58
    FmVoice "SE_Noise", 9216, $AC, $CD, $0C, $A2, $00, $80, $42, $00, $F0, $01, $80 ; 59
    FmVoice "SE_Star ", 0, $6E, $51, $13, $13, $42, $40, $42, $00, $10, $01, $50 ; 60
    FmVoice "SE_Star2", 9216, $6E, $51, $13, $13, $42, $40, $42, $00, $10, $01, $50 ; 61
    FmVoice "Engine 2", -6144 & $FFFF, $0C, $30, $12, $23, $26, $40, $34, $07, $70, $02, $50 ; 62
    FmVoice "Silence ", 0, $00, $00, $FF, $00, $FF, $00, $00, $FF, $00, $FF, $00 ; 63
