; retrocore: style=strict

;; The computer's keyboard, for the monitor. It scans the keys itself, as BASIC's ROM isn't there.

;; Takes the key found, if any.
;; Out: A = the key, or 0
;; Keeps: BC, DE, HL
.proc ReadComputerKey
    DI
    LD A,[FoundKey]
    PUSH AF
    XOR A
    LD [FoundKey],A
    POP AF
    EI
    RET
.endproc

;; Waits for a key, up to 24 interrupts of the video chip.
.proc WaitComputerKey
    LD HL,KeyWait
    LD [HL],24
    Wait:
    LD A,[FoundKey]
    AND A
    JR NZ,Return
    LD A,[HL]
    AND A
    JR NZ,Wait
    Return:
    RET
.endproc

;; Waits until no key is down.
.proc WaitKeyUp
    LD A,[HeldKey]
    AND A
    JR NZ,WaitKeyUp
.endproc

;; Forgets the keys found.
.proc ClearComputerKeys
    DI
    XOR A
    LD [FoundKey],A
    LD [HeldKey],A
    LD [LastKey],A
    LD A,1
    LD [KeyRepeat],A
    EI
    RET
.endproc

;; Looks for a key, at each interrupt of the video chip. A key counts when two scans in a row find it, and repeats.
.proc ScanComputerKeys
    CALL FindComputerKey

    ; See if it is the last scan's.
    LD C,A
    LD HL,KeyRepeat
    DI
    LD A,[LastKey]
    CP C
    LD A,C
    LD [LastKey],A
    CALL Z,TakeKey
    EI
    RET
.endproc

;; Handles a key that two scans found.
;; In: C = the key, or 0; A = the same; HL = <KeyRepeat>
.proc TakeKey
    AND A
    JR Z,NoKey
    LD A,[HeldKey]
    CP C
    JR NZ,NewKey
    DEC [HL]
    RET NZ
    LD [HL],4
    JR Store
    NewKey:
    LD [HL],32
    Store:
    LD A,C
    LD [FoundKey],A
    LD [HeldKey],A
    RET
    NoKey:
    LD [HeldKey],A
    XOR A
    LD [FoundKey],A
    LD [HL],1
    RET
.endproc

;; Finds a key that is down.
;; Out: A = the key's code in <ComputerKeys>, or 0
.proc FindComputerKey
    LD BC,8<<8
    LD HL,UsedKeys
    NextRow:
    CALL ReadKeyRow
    AND [HL]
    JR NZ,Found
    INC C
    INC HL
    DJNZ NextRow

    ; Row 8 has other codes with SHIFT.
    CALL ReadKeyRow
    AND [HL]
    RET Z
    LD B,A
    PUSH BC
    LD C,6
    CALL ReadKeyRow
    POP BC
    BIT 0,A
    JR Z,GotRow
    INC C
    GotRow:
    LD A,B

    ; The code is in the row's 8, bit 7's first.
    Found:
    PUSH AF
    LD A,C
    ADD A,A
    ADD A,A
    ADD A,A
    LD E,A
    LD D,0
    LD HL,ComputerKeys-1
    ADD HL,DE
    POP AF
    NextBit:
    INC HL
    RLCA
    JR NC,NextBit
    LD A,[HL]
    JP FilterKeyEntry
.endproc

;; Which bits of the keyboard's rows 0 to 8 have keys that the monitor uses.
UsedKeys:
    .byte $FF, $83, $C0, $FF, $FF, $FF, $E4, $FF, $FF

;; The code of each key, bit 7's first, in rows 0 to 8 and then row 8 with SHIFT; $FF for a key not used, or
;; $00 in row 6.
;;
;; Letters and digits have their ASCII codes. The others are $1C to $1F for the arrows right, left, up and
;; down, $0E and $0F for those right and left with SHIFT, $0D RETURN, $08 BS, $18 SELECT, $1B `ESC`, $09 TAB, $7F DEL,
;; $12 INS, $07 HOME, $06 STOP, $15 GRAPH, and 1 to 5 for F1 to F5.
ComputerKeys:
    .byte $37, $36, $35, $34, $33, $32, $31, $30
    .byte $3B, $FF, $FF, $FF, $FF, $FF, $39, $38
    .byte $42, $41, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $4A, $49, $48, $47, $46, $45, $44, $43
    .byte $52, $51, $50, $4F, $4E, $4D, $4C, $4B
    .byte $5A, $59, $58, $57, $56, $55, $54, $53
    .byte $03, $02, $01, $00, $00, $15, $00, $00
    .byte $0D, $18, $08, $06, $09, $1B, $05, $04
    .byte $1C, $1F, $1E, $1D, $7F, $12, $07, $20
    .byte $0E, $1F, $1E, $0F, $7F, $12, $07, $20

;; Reads a row of the keyboard.
;; In: C = the row
;; Out: A = a bit set for each key that is down
;; Keeps: BC, DE, HL
.proc ReadKeyRow
    DI
    IN A,[KeyboardRow]
    AND $F0
    OR C
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    CPL
    EI
    RET
.endproc

    .res 21, $FF
