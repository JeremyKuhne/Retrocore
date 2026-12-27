; retrocore: style=strict

;; Finds the memory mappers, and tells programs about them.
;;
;; A memory mapper divides its RAM into segments of 16K, and has a register for each page with the number of the segment
;; there: <MapperPage0> and the ones after it. All mappers share these registers, but only the one whose slot a page has
;; is seen there.

;; Makes the table of memory mappers, chooses the segments of the kernel, and makes the maps of the segments in the
;; kernel's variables.
;; In: A = the slot of the RAM in page 2
;; Out: F = carry if there is too little memory
.proc SetUpMappers
    LD [RamSlot2],A
    CALL FindMappers
    RET C
    EX DE,HL
    LD HL,MapperList
    SBC HL,DE
    ADD HL,HL                           ; 2 bytes become 8
    ADD HL,HL
    INC HL                              ; and a 0 at the end
    PUSH DE
    CALL TakeMemory
    POP DE
    RET C
    LD [MapperTable],HL
    EX DE,HL
    NextMapper:
    LD A,[HL]
    OR A
    JR Z,TableMade
    INC HL
    LDI                                 ; <Mapper::SLOT>
    LD [DE],A                           ; <Mapper::SEGMENTS>
    INC DE
    LD [DE],A                           ; <Mapper::FREE>
    INC DE
    XOR A
    LD B,5                              ; the others are 0
    ClearRest:
    LD [DE],A
    INC DE
    DJNZ ClearRest
    JR NextMapper
    TableMade:
    LD [DE],A

    ; The first mapper's RAM is the one for everything.
    LD HL,[MapperTable]
    LD A,[HL]
    PUSH HL
    LD [RamSlot3],A
    LD [RamSlot1],A
    LD [RamSlot0],A
    LD H,$80                            ; page 2
    CALL Bios::SelectSlot
    POP HL
    INC HL
    LD A,[HL]
    BIT 2,A                             ; four segments too few if the turbo R has the ROMs' copies in the last four
    JR Z,HaveCount
    ADD A,4
    LD [HL],A

    ; The last four stay free for those copies, the two before are the kernel's.
    HaveCount:
    SUB 4
    DEC A
    LD [DataSegment],A
    DEC A
    LD [KernelSegment],A
    SUB 4                               ; and a program's four
    INC HL
    LD [HL],A                           ; <Mapper::FREE>
    INC HL
    LD [HL],10                          ; <Mapper::SYSTEM>

    ; Pages 0 to 3 have the segments 3, 2, 1 and 0.
    LD DE,FirstSegments
    LD HL,Segments
    LD A,3
    NextPage:
    LD [DE],A
    INC DE
    LD [HL],A
    INC HL
    DEC A
    JP P,NextPage
    LD A,[DataSegment]
    OUT [MapperPage2],A
    LD HL,$BBFF                         ; the end of the kernel's variables
    ClearNext:
    LD [HL],0
    DEC HL
    BIT 7,H                             ; down to $8000
    JR NZ,ClearNext
    LD HL,HEAP_TOP
    LD [HeapStart],HL
    LD HL,[MapperTable]
    LD A,[HL]
    INC HL
    PUSH HL
    CALL MakeMap

    ; The last six segments are the system's, $FF in the map.
    DEC HL
    DEC [HL]
    DEC HL
    DEC [HL]
    DEC HL
    DEC [HL]
    DEC HL
    DEC [HL]
    DEC HL
    DEC [HL]
    DEC HL
    DEC [HL]
    EX DE,HL
    LD B,4                              ; and the first four, a program's
    TakeNext:
    DEC [HL]
    INC HL
    DJNZ TakeNext
    POP HL
    LD BC,.sizeof(Mapper) - 1
    ADD HL,BC
    NextMap:
    LD A,[HL]
    OR A
    JR Z,Finish
    INC HL
    PUSH HL
    CALL MakeMap
    POP HL
    LD BC,.sizeof(Mapper) - 1
    ADD HL,BC
    JR NextMap
    Finish:
    LD A,1
    OUT [MapperPage2],A
    OR A
    RET
.endproc

;; Finds the memory mappers in all slots, with the best one first, and has page 3 use the best one's RAM from now on.
;;
;; The best one is one in the computer, in primary slot 0 or 3, before one in a cartridge, and then the one with the
;; most segments. The list has two bytes for each mapper, the number of segments and the slot, and a 0 after the last.
;; In: A = the slot of the RAM in page 2
;; Out: HL = the list, which ends at <MapperList>, F = carry if the best one has less than <SEGMENTS_NEEDED> segments
.proc FindMappers
    DI
    PUSH AF
    LD HL,MapperList
    XOR A
    LD [HL],A
    PUSH HL
    LD HL,ExpandedSlots
    NextPrimary:
    BIT 7,[HL]
    JR Z,NextSecondary
    SET 7,A
    NextSecondary:
    PUSH HL
    PUSH AF
    LD H,$80                            ; page 2
    CALL Bios::SelectSlot
    CALL CountSegments
    OR A
    JR Z,NoMapper
    POP BC                              ; B is the slot
    POP HL
    EX [SP],HL
    PUSH BC
    LD C,A                              ; C is the number of segments
    LD A,[HL]
    OR A
    JR Z,Add                            ; it's the first one
    LD A,B
    DEC A                               ; 0 for slots 1 and 2, the cartridges, and 2 for slots 0 and 3
    AND 2
    LD B,A
    INC HL
    LD A,[HL]
    DEC HL
    DEC A
    AND 2
    CP B
    LD A,C                              ; B is the new one's slot again, C its segments
    POP BC
    PUSH BC
    LD C,A
    LD A,[HL]
    JR C,Add                            ; only the new one is in the computer
    JR NZ,Second                        ; only the first one is
    CP C                                ; the first one has fewer segments
    JR C,Add

    ; The new one takes the first one's place, and that goes before it.
    Second:
    LD [HL],C
    LD C,A
    INC HL
    LD A,[HL]
    LD [HL],B
    LD B,A
    DEC HL
    Add:
    DEC HL
    LD [HL],B
    DEC HL
    LD [HL],C
    POP BC
    EX [SP],HL
    PUSH HL
    PUSH BC
    NoMapper:
    POP AF
    POP HL
    BIT 7,A
    JR Z,NextSlot
    ADD A,4                             ; the next secondary slot
    BIT 4,A
    JR Z,NextSecondary
    NextSlot:
    INC HL
    INC A
    AND 3
    JR NZ,NextPrimary
    POP HL
    POP AF
    PUSH HL
    LD H,$80
    CALL Bios::SelectSlot
    POP HL
    LD A,[HL]
    CP SEGMENTS_NEEDED
    RET C
    PUSH HL
    INC HL
    CALL MoveToMapper
    POP HL
    XOR A
    RET
.endproc

;; Counts the segments of a memory mapper in page 2, which must have segment 1 now, and keeps all their bytes.
;; Out: A = the number of segments, or 0 without a mapper
.proc CountSegments
    ; Is there a mapper at all? Segments 0 and 1 have to be different RAM.
    LD HL,$8000
    LD B,[HL]
    LD [HL],$AA
    XOR A
    OUT [MapperPage2],A
    LD C,[HL]                           ; the byte of segment 0
    LD [HL],$55
    INC A
    OUT [MapperPage2],A
    LD E,[HL]
    XOR A
    OUT [MapperPage2],A
    LD [HL],C
    INC A
    OUT [MapperPage2],A
    LD [HL],B
    LD A,E
    CP $AA
    LD B,0
    JR NZ,Finish
    LD HL,$8000

    ; Keep a byte of each of the 256 segments, and write $AA over it.
    LD B,0
    NextKept:
    LD A,B
    OUT [MapperPage2],A
    LD A,[HL]
    PUSH AF
    INC SP                              ; one byte each
    LD [HL],$AA
    INC B

    ; Count those that still have it, and change each, since a small mapper repeats.
    JR NZ,NextKept
    NextCount:
    LD A,B
    OUT [MapperPage2],A
    LD A,[HL]
    CP $AA
    JR NZ,Counted
    LD A,$55
    LD [HL],A
    CP [HL]
    JR NZ,Counted
    INC B
    JR NZ,NextCount
    DEC B                               ; 255 at most

    ; Give the bytes back, from the last to the first.
    Counted:
    LD C,0
    NextBack:
    LD A,C
    DEC A
    OUT [MapperPage2],A
    DEC SP
    POP AF
    LD [HL],A
    DEC C
    JR NZ,NextBack
    Finish:
    LD A,1
    OUT [MapperPage2],A
    LD A,B
    RET
.endproc

;; Has page 3 use another slot's RAM: copies the stack and all above it to the slot's segment 0, and changes the slot.
;; In: HL = where the slot is
.proc MoveToMapper
    LD A,[HL]
    PUSH AF
    LD H,$80                            ; page 2
    CALL Bios::SelectSlot
    XOR A
    OUT [MapperPage2],A
    LD HL,0                             ; the number of bytes from the stack's end to the end of memory
    SBC HL,SP
    LD C,L
    LD B,H
    LD HL,0
    ADD HL,SP
    LD E,L
    LD D,H
    RES 6,D                             ; the same place in page 2
    LDIR
    OUT [MapperPage3],A                 ; 0, and 1, 2 and 3 for the other pages
    INC A
    OUT [MapperPage2],A
    INC A
    OUT [MapperPage1],A
    INC A
    OUT [MapperPage0],A
    POP AF
    LD HL,0                             ; page 3
    ADD HL,SP
    LD SP,$C000                         ; the stack in page 2, while page 3 changes
    PUSH AF
    PUSH HL
    CALL Bios::SelectSlot
    POP HL
    POP AF
    LD SP,HL

    ; Keep the new slot's register in <SecondarySlots>.
    BIT 7,A
    JR Z,Finish
    AND 3
    LD C,A
    LD B,0
    LD HL,SecondarySlots
    ADD HL,BC
    LD A,[SecondarySlotRegister]
    CPL
    LD [HL],A
    Finish:
    RET
.endproc

;; Makes the map of a mapper's segments below the kernel's heap, and puts it and the mapper into <SlotSegments>.
;; In: A = the mapper's slot, HL = the address of its <Mapper::SEGMENTS>
;; Out: DE = the map, HL = the byte after it
.proc MakeMap
    EX DE,HL
    AND $0F                             ; the primary and secondary slot
    ADD A,A
    ADD A,A
    LD C,A
    LD B,0
    LD HL,SlotSegments
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    LD C,[HL]                           ; the number of segments
    LD B,0
    LD HL,[HeapStart]
    OR A
    SBC HL,BC
    LD [HeapStart],HL
    INC HL
    INC HL
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD H,D
    LD L,E
    ADD HL,BC
    RET
.endproc

;; Answers programs that call the extended BIOS for the memory mappers, device 4, or ask which devices there are.
;; In: D = the device, or 0 for all, E = the function, with its parameters
;; Out: DE = the same, with the function's results
.proc ExtendedBios
    PUSH DE
    PUSH AF
    CALL AnswerExtended
    POP AF
    POP DE
    RET
.endproc

;; Does the work for <ExtendedBios>, whose stack it knows.
;; In: D = the device, E = the function
.proc AnswerExtended
    LD A,D
    OR E
    JR NZ,NotAll
    LD A,4
    CALL WriteAnswer
    JP WriteAnswer                      ; and a 0
    NotAll:
    LD A,D
    CP 4
    RET NZ
    LD A,E
    OR A
    JR Z,WriteTable
    DEC A
    JR Z,GetTable                       ; function 1
    DEC A
    JR Z,GetJumps                       ; function 2
    RET

    ; Function 0 writes 8 bytes for the first mapper into the program's table.
    WriteTable:
    PUSH HL
    LD HL,[MapperTable]
    LD C,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    POP HL
    LD A,C
    CALL WriteAnswer                    ; the slot
    LD A,MapperJumps & $FF
    CALL WriteAnswer
    LD A,MapperJumps / 256
    CALL WriteAnswer
    LD A,E                              ; the free segments
    CALL WriteAnswer
    LD A,D                              ; all the segments
    CALL WriteAnswer
    CALL WriteAnswer                    ; and three bytes of 0
    CALL WriteAnswer
    JP WriteAnswer

    ; Function 1 gives the table's address in HL, and its slot in A.
    GetTable:
    POP DE
    POP AF
    LD HL,[MapperTable]
    LD A,[HL]
    PUSH AF                             ; for the end of <ExtendedBios>
    PUSH DE
    RET

    ; Function 2 gives the jumps in HL, the slot in B, the segments in A and the free ones in C. Function 2 gives
    ; the jumps in HL, the slot in B, the segments in A and the free ones in C.
    GetJumps:
    POP DE
    POP AF
    LD HL,[MapperTable]
    LD B,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD C,[HL]
    LD HL,MapperJumps
    PUSH AF                             ; for the end of <ExtendedBios>
    PUSH DE
    RET
.endproc

;; Writes a byte into a program's table.
;; In: A = the byte, B = the table's slot, HL = the address
;; Out: A = 0, HL = the next address
;; Keeps: BC, DE
.proc WriteAnswer
    PUSH BC
    PUSH DE
    LD E,A
    LD A,B
    CALL Bios::WriteSlot
    POP DE
    POP BC
    INC HL
    XOR A
    RET
.endproc
