; retrocore: style=strict

;; The start's look at the memory in all the slots of an MSX2+ and after.

;; Writes 0 to $4000 and $8000 in every slot, and to $C010. The start calls it when it isn't a reset, before the
;; cartridges' ROMs are looked for at the first two.
.proc ClearCartridgeMarks
    LD HL,ExpandedSlots
    LD B,0

    ; From slot 0 on, C has the slot's entry of <ExpandedSlots>; its bits 2 and 3 count the secondary slots.
    NextSlot:
    LD C,[HL]
    NextSecondary:
    LD A,C
    OR B
    CALL ClearSlotMarks
    BIT 7,C
    JR Z,SlotDone
    LD A,C
    ADD A,%100
    LD C,A
    BIT 4,C                             ; the next secondary slot, up to 3
    JR Z,NextSecondary
    SlotDone:
    INC HL
    INC B
    LD A,B
    CP 4
    JR C,NextSlot
    XOR A
    LD [$C010],A
    RET
.endproc

;; Writes 0 to $4000 and $8000 in a slot.
;; In: A = the slot, as <WriteAnySlot> takes it
;; Keeps: BC, HL
.proc ClearSlotMarks
    PUSH BC
    PUSH HL
    LD HL,$4000
    LD E,L
    PUSH AF
    CALL WriteAnySlot
    POP AF
    LD H,$80
    LD E,L
    CALL WriteAnySlot
    POP HL
    POP BC
    RET
.endproc

;; Counts the 16K segments of all the memory mappers.
;; Out: HL = their number; the main ROM's slot is in page 1
.proc CountMapperSegments
    LD HL,0
    LD DE,ExpandedSlots
    LD B,0
    NextSlot:
    LD A,[DE]
    LD C,A
    NextSecondary:
    LD A,C
    OR B
    CALL AddSlotSegments
    BIT 7,C
    JR Z,SlotDone
    LD A,C
    ADD A,%100
    LD C,A
    BIT 4,C                             ; the next secondary slot, up to 3
    JR Z,NextSecondary
    SlotDone:
    INC DE
    INC B
    LD A,B
    CP 4
    JR C,NextSlot
    PUSH HL
    LD H,$40
    LD A,[ExpandedSlots]
    CALL SelectSlot
    POP HL
    RET
.endproc

;; Adds the segments of a slot's memory mapper.
;; In: A = the slot, as <SelectSlot> takes it, HL = the sum so far
;; Out: HL = the sum; the slot is in page 1
;; Keeps: BC, DE
.proc AddSlotSegments
    PUSH BC
    PUSH DE
    PUSH HL
    LD H,$40
    CALL SelectSlot
    CALL CountSlotSegments
    POP HL
    JR C,Return
    LD C,A
    LD B,0
    AND A
    JR NZ,Add
    INC B                               ; it has 256
    Add:
    ADD HL,BC
    Return:
    POP DE
    POP BC
    RET
.endproc

;; Counts the segments of the memory mapper in page 1. Segment 2 is there afterwards.
;; Out: carry = set if there is none; otherwise A = the number, 0 for 256
.proc CountSlotSegments
    ; Segment 0 gets $AA and segment 1 $55. If the first still has its $AA, the slot is a mapper.
    LD HL,MemoryWindow
    XOR A
    OUT [MapperPage1],A
    LD [HL],$AA
    INC A
    OUT [MapperPage1],A
    LD [HL],$55
    DEC A
    OUT [MapperPage1],A
    LD A,[HL]
    CP $AA
    SCF
    JR NZ,Restore
    LD B,0

    ; Mark all 256, and then write $55 in them from segment 0 on. The first that has it already is segment 0 again.
    MarkNext:
    LD A,B
    OUT [MapperPage1],A
    LD [HL],$AA
    INC B
    JR NZ,MarkNext
    CountNext:
    LD A,B
    OUT [MapperPage1],A
    INC B
    LD A,[HL]
    CP $AA
    JR NZ,Counted
    LD A,$55
    LD [HL],A
    CP [HL]
    JR Z,CountNext
    Counted:
    DEC B
    AND A
    Restore:
    LD A,2
    OUT [MapperPage1],A
    LD A,B
    RET
.endproc
