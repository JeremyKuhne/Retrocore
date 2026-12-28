; retrocore: style=strict

;; Finds which key is down.

;; Finds a key's number and character.
;; In: BC = the keys as <ReadKeyboard> gives them
;; Out: carry = clear if more than one key is down; E = the key's number, from 1 on, with <KEYS> more for SHIFT; D = 0;
;; HL = its character's address
;; Also: DECODE (ZX81ROM)
.proc DecodeKey
    LD D,0
    SRA B                               ; carry = clear with SHIFT
    SBC A,A
    OR KEYS-1                           ; $FF without SHIFT
    LD L,5                              ; the keys in a half row
    SUB L
    ;; Also: KEY_LINE (ZX81ROM)
    NextBit:
    ADD A,L
    SCF
    RR C
    JR C,NextBit                        ; the half row, and the second time the key, has a 0
    INC C
    RET NZ                              ; there is another 0
    LD C,B
    DEC L
    LD L,1                              ; the keys count one each
    JR NZ,NextBit
    LD HL,PlainKeys-1
    LD E,A
    ADD HL,DE
    SCF
    RET
.endproc
