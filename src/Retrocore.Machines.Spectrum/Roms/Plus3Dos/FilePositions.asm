; retrocore: style=strict

;; The place in a file, and its end. Both are numbers of three bytes.

;; Gives the place in a file.
;; In: B = the file's number
;; Out: carry = set if it worked, with E and HL = the place; or else A = the error
.proc GetPosition
    CALL GetOpenFile
    RET NC
.endproc

;; Gives the place in a file.
;; In: BC = the <FileBlock>
;; Out: E and HL = the place, carry = set
;; Keeps: BC, IX
.proc ReadPosition
    LD HL,$0026
    JR GetEnd::ReadNumber
.endproc

;; Gives where a file ends.
;; In: B = the file's number
;; Out: carry = set if it worked, with E and HL = the end; or else A = the error
.proc GetEnd
    CALL GetOpenFile
    RET NC
    LD HL,FileBlock::END
    ReadNumber:
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    EX DE,HL
    LD E,A
    LD D,0
    SCF
    RET
.endproc

;; Sets the place in a file.
;; In: B = the file's number, E and HL = the place
;; Out: carry = set if it worked; or else A = the error
.proc SetPosition
    CALL GetOpenFile
    RET NC
.endproc

;; Sets the place in a file.
;; In: BC = the <FileBlock>, E and HL = the place
;; Out: carry = set
;; Keeps: BC, IX
.proc MovePosition
    LD A,L
    LD D,E
    LD E,H
    LD HL,FileBlock::POSITION
    ADD HL,BC
    JR AdvancePosition::Store
.endproc

;; Adds a record's length to the place in a file.
;; In: BC = the <FileBlock>
;; Out: carry = set
;; Keeps: BC, IX
.proc AdvanceRecord
    LD A,RECORD_SIZE
    JR AdvancePosition
.endproc

;; Adds 1 to the place in a file.
;; In: BC = the <FileBlock>
;; Out: carry = set
;; Keeps: BC, IX
.proc AdvanceByte
    LD A,1
.endproc

;; Adds a number to the place in a file.
;; In: A = the number, BC = the <FileBlock>
;; Out: carry = set
;; Keeps: BC, IX
.proc AdvancePosition
    LD HL,FileBlock::POSITION
    ADD HL,BC
    ADD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    JR NC,HavePlace
    INC DE
    HavePlace:
    DEC HL
    DEC HL

    ; If it is in another record, that isn't the one in the cache any more.
    Store:
    PUSH HL
    PUSH AF
    XOR [HL]
    JP M,OtherRecord
    INC HL
    LD A,[HL]
    CP E
    JR NZ,OtherRecord
    INC HL
    LD A,[HL]
    CP D
    JR Z,SameRecord
    OtherRecord:
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    RES RECORD_IS_THERE,[HL]
    SameRecord:
    POP AF
    POP HL
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    SCF
    RET
.endproc

;; Makes the place in a file its end if it is after that.
;; In: BC = the <FileBlock>
;; Keeps: AF, BC, IX
.proc ExtendEnd
    PUSH BC
    PUSH AF
    LD HL,FileBlock::END-1
    ADD HL,BC
    EX DE,HL
    LD HL,FileBlock::POSITION-1
    ADD HL,BC
    LD B,3
    OR A
    Compare:
    INC DE
    INC HL
    LD A,[DE]
    SBC A,[HL]
    DJNZ Compare
    JR NC,Done
    LD BC,3
    LDDR
    Done:
    POP AF
    POP BC
    RET
.endproc
