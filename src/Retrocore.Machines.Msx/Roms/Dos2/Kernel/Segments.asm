; retrocore: style=strict

;; The segments of memory: programs, the RAM disk and the kernel take them from here, and give them back.
;;
;; A memory mapper divides its RAM into segments of 16K, of which each page of memory can have any. <SlotSegments> has
;; two addresses for each slot with one: that of the number of its segments in <MapperTable>, which the numbers of free
;; segments, the system's and the programs' follow, and that of a byte for each segment. The byte is 0 for a free one,
;; $FF for the system's, and else the number of the process that has it.

;; Takes a segment for a program or for the system. Programs call it through <MapperJumps>.
;; In: A = 0 for a segment that goes back when the program ends, else for the system's, B = the slot, 0 for the one with
;; the kernel, and in its bits 4 to 6 where to look: 0 in this slot only, 1 in the others only, 2 in this one first, 3
;; in this one last
;; Out: A = the segment, B = its slot, carry = set if none is free
.proc TakeSystemSegment
    OR A
    LD A,[ProcessNumber]                ; the program's process
    JR Z,HaveOwner
    LD A,$FF                            ; the system
    HaveOwner:
    EX AF,AF'
    LD C,B
    LD A,C
    AND %10001111
    JR NZ,HaveSlot
    LD A,[RamSlot3]
    OR C
    LD C,A
    HaveSlot:
    LD A,C
    AND %01110000
    JR NZ,CheckFirst
    JR TakeFromSlot
    CheckFirst:
    LD B,C
    CP %00100000
    JR NZ,Others
    CALL TakeFromSlot
    JR NC,Finish

    ; Go through all slots but this one.
    Others:
    XOR A
    LD HL,ExpandedSlots
    NextPrimary:
    BIT 7,[HL]
    JR Z,NextSecondary
    SET 7,A
    NextSecondary:
    LD C,A
    XOR B
    AND %10001111
    JR Z,AfterSlot
    PUSH HL
    CALL TakeFromSlot
    POP HL
    JR NC,Finish
    AfterSlot:
    LD A,C
    BIT 7,A
    JR Z,AfterPrimary
    ADD A,4                             ; the next secondary slot
    BIT 4,A
    JR Z,NextSecondary
    AfterPrimary:
    INC HL
    INC A
    AND %00000011
    JR NZ,NextPrimary
    LD A,B
    AND %01110000
    CP %00110000
    SCF
    JR NZ,Finish
    LD C,B
    CALL TakeFromSlot
    Finish:
    PUSH AF
    LD A,C
    AND %10001111
    LD B,A
    POP AF
    RET
.endproc

;; Takes a segment from a slot.
;;
;; Programs get the lowest free segments, and the system the highest.
;; In: C = the slot, the alternate A = the byte for the owner
;; Out: A = the segment, carry = set if none is free
;; Keeps: BC
.proc TakeFromSlot
    PUSH BC
    LD A,C
    AND %00001111
    ADD A,A
    ADD A,A
    LD E,A
    LD D,0
    LD HL,SlotSegments
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    JR Z,None
    LD A,[DE]
    INC DE
    LD C,A
    EX AF,AF'
    LD B,A
    EX AF,AF'
    INC B                               ; $FF for the system
    JR Z,FromTop
    LD B,0
    NextLowest:
    LD A,[HL]
    OR A
    JR Z,Lowest
    INC B
    INC HL
    DEC C
    JR NZ,NextLowest
    JR None
    Lowest:
    EX DE,HL
    DEC [HL]                            ; one free segment less
    INC HL
    INC HL
    INC [HL]                            ; and one more for programs
    JR Take
    FromTop:
    ADD HL,BC
    NextHighest:
    DEC HL
    LD A,[HL]
    OR A
    JR Z,Highest
    DEC C
    JR NZ,NextHighest
    JR None
    Highest:
    LD B,C
    DEC B
    EX DE,HL
    DEC [HL]                            ; one free segment less
    INC HL
    INC [HL]                            ; and one more for the system
    Take:
    EX AF,AF'
    LD [DE],A
    EX AF,AF'
    LD A,B
    POP BC
    OR A
    RET
    None:
    POP BC
    SCF
    RET
.endproc

;; Gives a segment back. Programs call it through <FreeSegmentJump>.
;; In: A = the segment, B = its slot, 0 for the one with the kernel
;; Out: carry = set if it wasn't taken
.proc GiveSegment
    LD C,A
    LD A,B
    AND %10001111
    JR NZ,HaveSlot
    LD A,[RamSlot3]
    HaveSlot:
    AND %00001111
    ADD A,A
    ADD A,A
    LD E,A
    LD D,0
    LD HL,SlotSegments
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    JR Z,Bad
    LD A,[DE]
    CP C
    JR C,Bad
    JR Z,Bad
    LD B,0
    ADD HL,BC
    LD A,[HL]
    OR A
    JR Z,Bad
    LD [HL],B
    EX DE,HL
    INC HL
    INC [HL]                            ; one free segment more
    INC HL
    INC A
    JR Z,CountOwner
    INC HL
    CountOwner:
    DEC [HL]                            ; and one less for its owner
    OR A
    RET
    Bad:
    SCF
    RET
.endproc

;; Gives back the segments of processes that have ended.
;; In: B = the number of the process that goes on
;; Out: B = the same
.proc GiveSegments
    LD C,16                             ; slots
    LD HL,SlotSegments
    NextSlot:
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL
    LD A,H
    OR L
    JR Z,NoMapper
    PUSH BC
    LD C,[HL]
    NextSegment:
    LD A,[DE]
    INC A                               ; the system's
    JR Z,Skip
    DEC A
    JR Z,Skip
    DEC A
    CP B
    JR C,Skip
    PUSH HL
    XOR A
    LD [DE],A
    INC HL
    INC [HL]
    INC HL
    INC HL
    DEC [HL]
    POP HL
    Skip:
    INC DE
    DEC C
    JR NZ,NextSegment
    POP BC
    NoMapper:
    POP HL
    DEC C
    JR NZ,NextSlot
    RET
.endproc
