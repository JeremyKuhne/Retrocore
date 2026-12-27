; retrocore: style=strict

;; Small routines for characters, tables, comparisons and copies.

.scope Helpers

;; Out: carry = set if A was a letter; A = its capital
;; Keeps: BC, DE, HL, IX, IY
.proc IsLetter
    CALL ToUpper
    CP 'A'
    CCF
    RET NC
    CP 'Z'+1
    RET
.endproc

;; Out: carry = set if A was a letter, a digit or `.`; A = its capital
;; Keeps: BC, DE, HL, IX, IY
.proc IsNameCharacter
    CALL IsLetter
    RET C
    ; Falls into IsNumberCharacter.
.endproc

;; Out: carry = set if A is a digit or `.`
;; Keeps: A, BC, DE, HL, IX, IY
.proc IsNumberCharacter
    CP '.'
    SCF
    RET Z
    ; Falls into IsDigit.
.endproc

;; Out: carry = set if A is a digit
;; Keeps: A, BC, DE, HL, IX, IY
.proc IsDigit
    CP '0'
    CCF
    RET NC
    CP '9'+1
    RET
.endproc

;; Out: A = the capital, if A was a small letter
;; Keeps: BC, DE, HL, IX, IY
.proc ToUpper
    CP 'a'
    RET C
    CP 'z'+1
    RET NC
    SUB 'a'-'A'
    RET
.endproc

;; Looks for a byte in a table with routines.
;; In: A = the byte; HL = the table: the number of its entries, the routine for all other bytes, and the entries of a
;;   byte and its routine
;; Out: HL = the routine
;; Keeps: A, F, BC, DE, IX, IY
.proc Find
    PUSH AF
    PUSH BC
    LD B,[HL]
    INC HL
    PUSH HL
    Next:
    INC HL
    INC HL
    CP [HL]
    INC HL
    JR Z,IsFound
.if MODEL = 464
    DEC B
    JR NZ,Next
.else
    DJNZ Next
.endif
    EX [SP],HL
    IsFound:
    POP AF
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    POP BC
    POP AF
    RET
.endproc

;; Looks for a byte in a list.
;; In: A = the byte; HL = the list, which 0 ends
;; Out: carry = set if it is there; HL = the byte after it
;; Keeps: A, BC, DE, IX, IY
.proc Contains
    PUSH BC
    LD C,A
    Next:
    LD A,[HL]
    OR A
    JR Z,Return
    INC HL
    CP C
    JR NZ,Next
    SCF
    Return:
    LD A,C
    POP BC
    RET
.endproc

;; Compares HL with DE, without signs.
;; Out: carry = set if HL is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
.proc CompareDe
    LD A,H
    SUB D
    RET NZ
    LD A,L
    SUB E
    RET
.endproc

;; Compares HL with BC, without signs.
;; Out: carry = set if HL is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
.proc CompareBc
    LD A,H
    SUB B
    RET NZ
    LD A,L
    SUB C
    RET
.endproc

.if MODEL = 464

;; Nothing calls it.
;; Out: DE = HL - DE
;; Keeps: A, BC, HL, IX, IY
.proc SubtractToDe
    PUSH BC
    LD B,A
    LD A,L
    SUB E
    LD E,A
    LD A,H
    SBC A,D
    LD D,A
    LD A,B
    POP BC
    RET
.endproc

;; Out: HL = HL - DE; carry set if DE was higher
;; Keeps: A, BC, DE, IX, IY
.proc Subtract
    PUSH BC
    LD B,A
    LD A,L
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    LD A,B
    POP BC
    RET
.endproc

; retrocore: ignore=keeps:A -- it comes back from the stack
;; Out: BC = HL - DE
;; Keeps: A, DE, HL, IX, IY
.proc GetDistance
    PUSH HL
    LD H,A
    EX [SP],HL
    LD A,L
    SUB E
    LD C,A
    LD A,H
    SBC A,D
    LD B,A
    EX [SP],HL
    LD A,H
    POP HL
    RET
.endproc

.else

;; Out: BC = HL - DE
;; Keeps: A, DE, HL, IX, IY
.proc GetDistance
    PUSH HL
    OR A
    SBC HL,DE
    LD B,H
    LD C,L
    POP HL
    RET
.endproc

.endif

.if MODEL = 464

;; Nothing calls it.
;; Out: HL = HL - BC
;; Keeps: A, BC, DE, IX, IY
.proc SubtractBc
    PUSH DE
    LD D,A
    LD A,L
    SUB C
    LD L,A
    LD A,H
    SBC A,B
    LD H,A
    LD A,D
    POP DE
    RET
.endproc

;; Copies bytes from the first one on.
;; In: HL = from where; DE = to where; BC = how many, not 0
;; Out: HL, DE = the bytes after them; BC = 0
;; Keeps: A, IX, IY
.proc CopyUp
    LDIR
    RET
.endproc

.endif

.if MODEL != 464

;; Copies up to 255 bytes.
;; In: HL = from where; DE = to where; A = how many
;; Out: HL, DE = the bytes after them; BC = 0
;; Keeps: IX, IY
.proc CopyShort
    LD C,A
    LD B,0
    ; Falls into CopyIfAny.
.endproc

;; Copies bytes from the first one on.
;; In: HL = from where; DE = to where; BC = how many
;; Out: HL, DE = the bytes after them; BC = 0
;; Keeps: IX, IY
.proc CopyIfAny
    LD A,B
    OR C
    RET Z
    LDIR
    RET
.endproc

.endif

.if MODEL = 464

;; Copies bytes from the last one on.
;; In: HL = the last byte; DE = where it goes; BC = how many, not 0
;; Out: HL, DE = the bytes before them; BC = 0
;; Keeps: A, IX, IY
.proc CopyDown
    LDDR
    RET
.endproc

.else

;; Copies bytes from the last one on.
;; In: HL = the last byte; DE = where it goes; BC = how many
;; Out: HL, DE = the bytes before them; BC = 0
;; Keeps: IX, IY
.proc CopyDown
    LD A,B
    OR C
    RET Z
    LDDR
    RET
.endproc

.endif

.proc JumpToHl
    JP [HL]
.endproc

.proc JumpToBc
    PUSH BC
    RET
.endproc

.proc JumpToDe
    PUSH DE
    RET
.endproc

.if MODEL = 464

;; Nothing uses these bytes.
Unused:
    .byte $C7, $C7, $54

.endif

.endscope
