; retrocore: style=strict

;; Small routines of the monitor: arithmetic, tables, and the place of a setting's line on the screen.

;; Divides.
;; In: L = the number; A = what to divide it by
;; Out: L = the quotient; H = the rest; carry = set if A was 0
;; Keeps: BC, DE
.proc Divide
    PUSH BC
    LD H,0
    OR A
    JR Z,Zero
    LD C,A
    LD B,8
    NextBit:
    ADD HL,HL
    LD A,H
    SUB C
    JR C,NoBit
    LD H,A
    SET 0,L
    NoBit:
    DJNZ NextBit
    OR A
    JR Return
    Zero:
    SCF
    Return:
    POP BC
    RET
.endproc

;; Multiplies.
;; In: H, A = the numbers
;; Out: HL = the product
;; Keeps: BC, DE
.proc MultiplyByte
    PUSH BC
    PUSH DE
    LD E,A
    XOR A
    LD D,A
    LD L,A
    LD B,8
    NextBit:
    ADD HL,HL
    JR NC,NoBit
    ADD HL,DE
    NoBit:
    DJNZ NextBit
    POP DE
    POP BC
    RET
.endproc

;; Jumps to the routine whose address is in memory. Nothing in the ROM calls it.
;; In: HL = the address of the word
.proc JumpThrough
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
.endproc

;; Jumps to the routine at HL, for a `CALL` to here.
.proc JumpToRoutine
    JP [HL]
.endproc

;; Turns a number into two digits.
;; In: A = the number
;; Out: carry = set, E = the tens' digit's character, and D = the ones'; or carry = clear for 100 and more
;; Keeps: A, HL
.proc ToDecimal
    CP $64
    RET NC
    PUSH AF
    PUSH HL
    LD L,A
    LD A,10
    CALL Divide
    LD DE,'0'<<8|'0'
    ADD HL,DE
    LD E,L
    LD D,H
    POP HL
    POP AF
    RET
.endproc

;; Reads a word of a table.
;; In: HL = the table; A = the number of the word
;; Out: BC = the word, HL = the address of its high byte
;; Keeps: A, DE
.proc ReadTableWord
    PUSH AF
    RLCA
    ADD A,L
    LD L,A
    JR NC,GotEntry
    INC H
    GotEntry:
    LD C,[HL]
    INC HL
    LD B,[HL]
    POP AF
    RET
.endproc

;; Finds where a line of the settings is on the screen.
;; In: B = the line
;; Out: carry = set if it isn't on the screen; otherwise A, B = its place below the pointer's line, negative for above
;; Keeps: C, DE, HL
.proc FindRowOnScreen
    ; Only the solo and the poly screens have lines.
    LD A,[Screen]
    CP 2
    JR NC,No
    LD A,[FirstShown]
    OR A
    JR Z,CheckLast
    DEC A
    CP B
    JR NC,No
    CheckLast:
    LD A,[LastShown]
    CP B
    RET C
    PUSH BC
    LD A,[ChosenRow]
    LD C,A
    LD A,B
    SUB C
    OR A
    POP BC
    LD B,A
    RET
    No:
    SCF
    RET
.endproc
