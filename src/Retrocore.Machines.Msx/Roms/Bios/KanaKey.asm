; retrocore: style=strict

;; Unused.
UnusedC24:
    .byte 0

;; Turns kana typing on: with SHIFT kana in Roman letters, and without it the kana keys. The NMS 8250 has no kana key
;; and never comes here.
;; In: HL = <ScreenFlags>
.proc StartKana
    LD A,[NewKeys+6]
    RRCA                                ; SHIFT, 0 if down
    JR C,KanaKeys
    XOR A
    LD [RomanCount],A
    INC A
    SET 0,[HL]
    JR Light
    KanaKeys:
    LD A,$FF
    Store:
    LD [DeadKey],A
    Light:
    .if MODEL < MODEL_FSA1WX
    JP DeadKeyPressed::Store-2
    .else
    JP KanaKeyPressed::ToLight
    .endif
.endproc
