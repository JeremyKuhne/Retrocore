; retrocore: style=strict

;; A key of rows 0 to 5 while kana are typed: its character is in one of four tables, for the two ways the keyboards
;; have the kana and for SHIFT.
;;
;; The tables have katakana. Without CAPS LOCK the hiragana of the same sound is typed.
;; In: C = the key's number
.proc KanaCharacterKey
    LD A,[KeyboardLayout]
    AND A                               ; zero = set for the kana in the order of the syllables
    LD A,[NewKeys+6]
    RRCA                                ; carry = clear with SHIFT; zero stays
    JR Z,InOrder
    LD HL,JisKana
    JR C,Get
    LD HL,JisKanaShifted
    JR Get
    InOrder:
    LD HL,OrderedKana
    JR C,Get
    LD HL,OrderedKanaShifted
    Get:
    LD B,0
    ADD HL,BC
    LD BC,TypeCharacter
    PUSH BC
    LD A,[CapsLock]
    AND A
    LD A,[HL]
    RET NZ

    ; The signs, the long sound's line and the sounds' marks are the same in hiragana.
    CP $A6
    RET C
    CP $B0
    RET Z
    CP $DE
    RET NC
    SUB $20
    CP $A0
    RET C
    ADD A,$40                           ; $C0 to $DD are at $E0 to $FD
    RET
.endproc

;; The kana of the first 48 keys, on a keyboard with them in the order of the syllables.
OrderedKana:
    .byte $C9, $B1, $B2, $B3, $B4, $B5, $C5, $C6
    .byte $C7, $C8, $D7, $D8, $D9, $DA, $DB, $D3
    .byte $DE, $DF, $D6, $DC, $A6, $DD, $BB, $C4
    .byte $C2, $BD, $B8, $BE, $BF, $CF, $CC, $D0
    .byte $D1, $D2, $D5, $D4, $CD, $CE, $B6, $B9
    .byte $BC, $BA, $CB, $C3, $B7, $C1, $CA, $C0

;; The same with SHIFT: the small ones and the signs.
OrderedKanaShifted:
    .byte $C9, $A7, $A8, $A9, $AA, $AB, $C5, $C6
    .byte $C7, $C8, $D7, $D8, $D9, $DA, $A2, $D3
    .byte $B0, $A3, $AE, $A4, $A1, $A5, $BB, $C4
    .byte $AF, $BD, $B8, $BE, $BF, $CF, $CC, $D0
    .byte $D1, $D2, $AD, $AC, $CD, $CE, $B6, $B9
    .byte $BC, $BA, $CB, $C3, $B7, $C1, $CA, $C0

;; The kana of the first 48 keys on a keyboard with Japan's standard layout.
JisKana:
    .byte $DC, $C7, $CC, $B1, $B3, $B4, $B5, $D4
    .byte $D5, $D6, $CE, $CD, $B0, $DE, $DF, $DA
    .byte $B9, $D1, $C8, $D9, $D2, $DB, $C1, $BA
    .byte $BF, $BC, $B2, $CA, $B7, $B8, $C6, $CF
    .byte $C9, $D8, $D3, $D0, $D7, $BE, $C0, $BD
    .byte $C4, $B6, $C5, $CB, $C3, $BB, $DD, $C2

;; The same with SHIFT.
JisKanaShifted:
    .byte $A6, $C7, $CC, $A7, $A9, $AA, $AB, $AC
    .byte $AD, $AE, $CE, $CD, $B0, $DE, $A2, $DA
    .byte $B9, $A3, $A4, $A1, $A5, $DB, $C1, $BA
    .byte $BF, $BC, $A8, $CA, $B7, $B8, $C6, $CF
    .byte $C9, $D8, $D3, $D0, $D7, $BE, $C0, $BD
    .byte $C4, $B6, $C5, $CB, $C3, $BB, $DD, $AF

;; A key of rows 0 to 5 with GRAPH.
;; In: C = the key's number
.proc GraphKey
    LD B,0
    LD HL,GraphicCharacters
    ADD HL,BC
    LD A,[HL]
    AND A
    RET Z
    CP $80
    PUSH AF
    LD A,CHAR_GRAPHIC_HEADER
    CALL C,TypeCharacter
    POP AF
    JP TypeCharacter
.endproc

;; The first 48 keys' graphic characters, 0 for none. One below $80 follows <CHAR_GRAPHIC_HEADER>.
GraphicCharacters:
    .byte $4F, $47, $41, $42, $43, $44, $45, $46
    .byte $4D, $4E, $57, $00, $49, $00, $84, $82
    .byte $81, $85, $5F, $5D, $80, $83, $00, $5B
    .byte $5A, $54, $58, $55, $53, $4A, $56, $00
    .byte $00, $5E, $4B, $00, $00, $50, $00, $52
    .byte $4C, $59, $00, $51, $00, $5C, $48, $00
