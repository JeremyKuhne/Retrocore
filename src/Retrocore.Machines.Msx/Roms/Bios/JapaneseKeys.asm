; retrocore: style=strict

; The keys of the Japanese keyboard, with its kana, which the extension ROM's <Extension::TypeKana> also takes from
; words typed in Roman letters.

;; What each key does, for <KeyPressed>: the number after a range's last key, and its routine.
KeyRoutines:
    .byte $0A
    .word DigitKey
    .byte $16
    .word SignKey
    .byte FIRST_PLAIN_KEY
    .word LetterKey
    .byte $33
    .word PlainKey                      ; SHIFT, CTRL, GRAPH
    .byte $34
    .word CapsLockKey
    .byte $35
    .word KanaKeyPressed
    .byte $3A
    .word FunctionKeyPressed
    .byte $3C
    .word PlainKey                      ; ESC, TAB
    .byte $3D
    .word StopKey
    .byte $41
    .word PlainKey                      ; BS, SELECT, RETURN, the space bar
    .byte $42
    .word HomeKey
    .byte $FF
    .word PlainKey                      ; INS, DEL, the cursor keys, the keypad

;; The digits' keys with SHIFT: nothing for the 0.
ShiftedDigits:
    .byte $FF, "!", '"', "#$%&'()"

;; What a letter's key does, with SHIFT and CTRL, with CTRL, with SHIFT, and alone.
LetterRoutines:
    .word TypeCharacter, TypeCharacter, LetterKey::Shifted, LetterKey::Cased

;; The tables of the keys between the digits and the letters, in the same order.
SignTables:
    .word SignsShiftControl-FIRST_SIGN_KEY, SignsControl-FIRST_SIGN_KEY
    .word SignsShift-FIRST_SIGN_KEY, SignsAlone-FIRST_SIGN_KEY

;; Those keys' characters alone. 255 is nothing.
SignsAlone:
    .byte "-^", $5C, "@[;:],./", $FF

;; Those with SHIFT.
SignsShift:
    .byte "=~|`{+*}<>?_"

;; Those with CTRL.
SignsControl:
    .byte "-", CHAR_UP, CHAR_RIGHT, 0, CHAR_ESCAPE, ";:", CHAR_LEFT, ",./", $FF

;; Those with SHIFT and CTRL.
SignsShiftControl:
    .byte "=", CHAR_UP, CHAR_RIGHT, 0, CHAR_ESCAPE, "+*", CHAR_LEFT, "<>?", CHAR_DOWN

;; What the keys from row 6 on type, 0 for nothing.
PlainKeyCodes:
    .byte 0, 0, 0, 0, 0, 0, 0, 0                          ; row 6: SHIFT, CTRL, GRAPH, CAPS LOCK, kana, F1 to F3

    ; Row 7: F4, F5, ESC, TAB, STOP, BS, SELECT, RETURN. Row 8: the space bar, HOME, INS, DEL and the cursor keys.
    .byte 0, 0, CHAR_ESCAPE, CHAR_TAB, 0, CHAR_BACKSPACE, CHAR_SELECT, CHAR_RETURN
    .byte " ", CHAR_CLEAR_SCREEN, CHAR_INSERT, CHAR_RUBOUT, CHAR_LEFT, CHAR_UP, CHAR_DOWN, CHAR_RIGHT
    .byte "*+/01234"                                      ; row 9: the keypad's
    .byte "56789-,."                                      ; row 10

;; Acts on a newly pressed key, as <KeyRoutines> says for its number. The first 48 keys have kana and graphic characters
;; too.
;; In: C = the number: eight times its row, plus its column
;; Also: KEYCOD (MSXTDB)
.proc KeyPressed
    LD A,C
    CP $FF
    RET Z
    LD HL,KeyRoutines
    CALL HookKeyDown
    CP FIRST_PLAIN_KEY
    JR NC,NextRange
    LD A,[NewKeys+6]                    ; 0 for each key that is down
    RRCA
    RRCA
    JR NC,Ordinary                      ; CTRL
    RRCA
    JP NC,GraphKey
    LD A,[DeadKey]                      ; not 0 for kana
    AND A
    JP NZ,KanaCharacterKey
    Ordinary:
    LD A,C
    NextRange:
    CP [HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH DE
    RET C
    POP DE
    JR NextRange
.endproc

;; A digit's key.
;; In: A, C = the key's number, the digit
.proc DigitKey
    ADD A,'0'
    LD B,A
    LD A,[NewKeys+6]
    RRCA                                ; SHIFT, 0 if down
    LD A,B
    JR C,Type
    LD B,0
    LD HL,ShiftedDigits
    ADD HL,BC
    LD A,[HL]
    CP $FF
    RET Z
    Type:
    JP TypeCharacter
.endproc

;; A letter's key.
;; In: C = the key's number
.proc LetterKey
    LD A,[NewKeys+6]
    AND $03                             ; SHIFT and CTRL, 0 if down
    ADD A,A
    LD E,A
    LD D,0
    LD HL,LetterRoutines
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,C
    SUB FIRST_PLAIN_KEY-26-1            ; 1 for the A: with CTRL, its code
    JP [HL]

    ; CAPS LOCK changes the case that SHIFT chose.
    Shifted:
    ADD A,$20
    Cased:
    LD B,A
    LD A,[CapsLock]
    CPL
    AND $20
    XOR B
    ADD A,'A'-1
    JR DigitKey::Type
.endproc

;; A key between the digits and the letters.
;; In: C = the key's number
.proc SignKey
    LD HL,SignTables
    LD A,[NewKeys+6]
    AND $03                             ; SHIFT and CTRL, 0 if down
    ADD A,A
    LD E,A
    LD D,0
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD E,C
    ADD HL,DE
    LD A,[HL]
    CP $FF
    JP NZ,TypeCharacter
    RET
.endproc

;; F1 to F5: F6 to F10 with SHIFT.
;; In: C = the key's number
.proc FunctionKeyPressed
    LD A,[NewKeys+6]
    RRCA
    JR C,FunctionKey
    LD A,C
    ADD A,5
    LD C,A
.endproc
