; retrocore: style=strict

;; Code that the start copies to RAM ($62E8-$6575): the hooks that need more than a call, and for MSX-DOS the calls
;; between slots, the interrupt, and the switches between the disk ROM and RAM.
;;
;; With RAM in page 0 the BIOS isn't there, so MSX-DOS has its own <Bios::ReadSlot>, <Bios::WriteSlot>,
;; <Bios::CallSlot>, <Bios::SelectSlot> and <Bios::CallSlotInline>, with jumps to them at the same addresses. They go to
;; the top of memory wherever there is room, so <Relocate> changes the addresses in them.

;; What <HookPossibleDisk> becomes: it drops the call, and goes on in BASIC as if the name had a device, so that a name
;; without one is a disk's and not a cassette's.
.proc PossibleDiskHook
    INC SP
    INC SP
    JP Basic::NameWithoutDevice
.endproc

;; Loads a file for `BLOAD`: from the cassette as BASIC does, or from a disk.
.proc RamLoadBinary
    LD A,D
    CP DRIVE_LIMIT
    JP NC,Basic::LoadBinary
    RST $30                             ; <Bios::CallSlotInline>
    ;; The disk ROM's slot, which <PrepareBasic> fills in.
    Slot:
    .byte 0
    .word LoadBinaryFile
    PUSH HL
    JP Basic::FinishBload
.endproc

;; Saves a file for `BSAVE`: to the cassette as BASIC does, or to a disk.
.proc RamSaveBinary
    LD A,D
    CP DRIVE_LIMIT
    JP NC,Basic::SaveBinary
    RST $30                             ; <Bios::CallSlotInline>
    ;; The disk ROM's slot, as above.
    Slot:
    .byte 0
    .word SaveBinaryFile
    RET
.endproc

;; Changes the addresses in code for the place it was copied to.
;; In: DE = the code's place, BC = its address here, HL = the places in it of the addresses less 1, then $FFFF
.proc Relocate
    PUSH DE
    EX DE,HL
    AND A
    SBC HL,BC
    PUSH HL
    POP IX
    EX DE,HL
    POP DE
    NextAddress:
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,C
    AND B
    INC A
    RET Z
    PUSH DE
    EX DE,HL
    ADD HL,BC
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH HL
    PUSH IX
    POP HL
    ADD HL,BC
    LD C,L
    LD B,H
    POP HL
    LD [HL],B
    DEC HL
    LD [HL],C
    EX DE,HL
    POP DE
    JR NextAddress
.endproc

;; Where <RamInterrupt> has addresses to change, less 1.
RamInterruptAddresses:
    .word RamInterrupt::TakeSaved-RamInterrupt
    .word RamInterrupt::PutSaved-RamInterrupt+1
    .word RamInterrupt::ClearSaved-RamInterrupt
    .word $FFFF

;; MSX-DOS's interrupt routine: it calls the one in the main ROM, on a stack of its own unless it is on that already.
.proc RamInterrupt
    PUSH IX
    PUSH IY
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    EXX
    EX AF,AF'
    PUSH AF
    PUSH HL
    TakeSaved:
    LD HL,[SavedStack+1]
    LD A,L
    OR H
    POP HL
    LD IX,$0038
    LD IY,[ExpandedSlots-1]
    JR NZ,Nested
    POP AF
    PutSaved:
    LD [SavedStack+1],SP
    Stack:
    LD SP,0                             ; the start puts <DosBottom> here
    CALL Bios::CallSlot
    DI
    SavedStack:
    LD SP,0                             ; the program's stack, 0 while there is none
    PUSH HL
    LD HL,0
    ClearSaved:
    LD [SavedStack+1],HL
    POP HL
    Restore:
    EX AF,AF'
    EXX
    POP AF
    POP BC
    POP DE
    ;; The end of a driver's call too, for <CallRead>.
    Return:
    POP HL
    POP IY
    POP IX
    EI
    RET
    Nested:
    POP AF
    CALL Bios::CallSlot
    JR Restore
.endproc

;; Copies bytes with RAM in page 1, for <CopyWithRam>.
;; In: HL = from, DE = to, BC = the number of bytes
;; Out: HL and DE = the next addresses, BC = 0
;; Keeps: AF, IX, IY
.proc RamTransfer
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetPageSlot
    PUSH AF
    LD H,>DiskHeader
    LD A,[RamSlot1]
    CALL Bios::SelectSlot
    POP AF
    POP BC
    POP DE
    POP HL
    LDIR
    PUSH HL
    PUSH DE
    PUSH BC
    CALL SelectDiskRom                  ; the disk ROM first, then what page 1 had
    LD H,>DiskHeader
    CALL Bios::SelectSlot
    POP BC
    POP DE
    POP HL
    POP AF
    RET
.endproc

;; Puts the disk ROM that runs MSX-DOS in page 1, for <SelectDiskRom>.
;;
;; Interrupts are off when it returns.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc RamPageSwitches
    JR ToDiskRom
    ;; Puts RAM there, for <SelectRam>.
    ToRam:
    PUSH AF
    LD A,[RamSlot1]
    JR Select
    ToDiskRom:
    PUSH AF
    LD A,[DiskRomSlot]
    Select:
    PUSH HL
    PUSH DE
    PUSH BC
    LD H,>DiskHeader
    CALL Bios::SelectSlot
    POP BC
    POP DE
    POP HL
    POP AF
    RET
.endproc

;; Where the code from <RamReadSlot> on has addresses to change, less 1.
RamSlotsAddresses:
    .word $0000, $0003, $0017, $001C, $0022, $0025, $0039, $003F
    .word $0069, $006C, $007E, $0094, $00A8, $00AB, $00BC, $0010
    .word $0013, $0031, $0034, $0078, $007B, $00B5, $00B8, $012A
    .word $0131, $0138, $0145, $014D, $FFFF

;; MSX-DOS's <Bios::ReadSlot>, with the same registers.
;;
;; It differs from the BIOS's where page 0 is to change and the slot is one of those in the RAM's primary slot: then
;; page 3 has the register for the secondary slots in view already, and must not change.
.proc RamReadSlot
    CALL RamFindSlotBits
    JP M,Expanded
    IN A,[SlotSelect]
    LD D,A
    AND C
    OR B
    CALL ReadPrimary
    LD A,E
    RET
    Expanded:
    CALL IsRamPrimary
    JP Z,ReadSecondary
    PUSH HL
    CALL RamSelectSecondary
    EX [SP],HL
    PUSH BC
    CALL RamReadSlot
    JR RamWriteSlot::Restore
.endproc

;; MSX-DOS's <Bios::WriteSlot>.
.proc RamWriteSlot
    PUSH DE
    CALL RamFindSlotBits
    JP M,Expanded
    POP DE
    IN A,[SlotSelect]
    LD D,A
    AND C
    OR B
    JP WritePrimary
    Expanded:
    CALL IsRamPrimary
    JP Z,WriteSecondary
    EX [SP],HL
    PUSH HL
    CALL RamSelectSecondary
    POP DE
    EX [SP],HL
    PUSH BC
    CALL RamWriteSlot
    ;; Puts the slots back, for <RamReadSlot> too. On the stack: BC, with the primary slots before in B and the slot's
    ;; bits for page 3 in C, and under it the secondary slots before.
    Restore:
    POP BC
    EX [SP],HL
    PUSH AF
    LD A,B
    AND $3F
    OR C
    CALL SecondaryInPage0+RamSecondary::RestoreForPut-RamSecondary
    POP AF
    POP HL
    RET
.endproc

;; MSX-DOS's <Bios::CallSlotInline>.
.proc RamCallInline
    EX [SP],HL
    PUSH AF
    PUSH DE
    LD A,[HL]
    PUSH AF
    POP IY
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH DE
    POP IX
    POP DE
    POP AF
    EX [SP],HL
.endproc

;; MSX-DOS's <Bios::CallSlot>.
.proc RamCallSlot
    EXX
    EX AF,AF'
    PUSH IY
    POP AF
    PUSH IX
    POP HL
    CALL RamFindSlotBits
    JP M,Expanded
    IN A,[SlotSelect]
    PUSH AF
    AND C
    OR B
    EXX
    JP CallPrimary
    Expanded:
    CALL IsRamPrimary
    JP Z,CallSecondary

    ; Select the secondary slot, call the routine as in a slot that isn't expanded, and put it back.
    CALL RamSelectSecondary
    PUSH AF
    POP IY
    PUSH HL
    PUSH BC
    LD C,A
    LD B,0
    LD A,L
    AND H
    OR D
    LD HL,SecondarySlots
    ADD HL,BC
    LD [HL],A
    PUSH HL
    EX AF,AF'
    EXX
    CALL RamCallSlot
    EXX
    EX AF,AF'
    POP HL
    POP BC
    POP DE
    LD A,B
    AND $3F
    OR C
    DI
    CALL SecondaryInPage0+RamSecondary::RestoreForCall-RamSecondary
    LD [HL],E
    EX AF,AF'
    EXX
    RET
.endproc

;; MSX-DOS's <Bios::SelectSlot>.
.proc RamSelectSlot
    CALL RamFindSlotBits
    JP M,Expanded
    ;; Selects a slot that isn't expanded, from <RamFindSlotBits>.
    SelectPrimary:
    IN A,[SlotSelect]
    AND C
    OR B
    OUT [SlotSelect],A
    RET
    Expanded:
    CALL IsRamPrimary
    JP Z,SelectSecondaryPage0
    ;; Selects a slot that is expanded.
    SelectExpanded:
    PUSH HL
    CALL RamSelectSecondary

    ; Note the secondary slots in <SecondarySlots>.
    LD C,A
    LD B,0
    LD A,L
    AND H
    OR D
    LD HL,SecondarySlots
    ADD HL,BC
    LD [HL],A
    POP HL
    LD A,C
    JR RamSelectSlot
.endproc

;; Works out the bits of the slot register for a slot and a page.
;; In: A = the slot, HL = an address in the page
;; Out: C = the mask that keeps the other pages' bits, B = the slot's bits, E = the page's mask, D = the slot in all
;;   four places, A = the slot, negative = set for an expanded one
;; Keeps: HL
.proc RamFindSlotBits
    DI
    PUSH AF
    LD A,H
    RLCA
    RLCA
    AND 3
    LD E,A
    INC E
    LD A,$C0
    NextPage:
    RLCA
    RLCA
    DEC E
    JR NZ,NextPage
    LD E,A
    CPL
    LD C,A
    POP AF
    PUSH AF
    AND 3
    LD B,A
    INC B
    LD A,$AB
    NextSlot:
    ADD A,$55
    DJNZ NextSlot
    LD D,A
    AND E
    LD B,A
    POP AF
    AND A
    RET
.endproc

;; Selects the secondary slot for a page, through page 3.
;; In: A = the slot, and B, C, D and E from <RamFindSlotBits>
;; Out: L = the register before, H and D = the masks for <SecondarySlots>, A = the primary slot
.proc RamSelectSecondary
    PUSH AF
    LD A,D
    AND $C0
    LD C,A
    POP AF
    PUSH AF
    LD D,A
    IN A,[SlotSelect]
    LD B,A
    AND $3F
    OR C
    PUSH AF
    LD A,D
    RRCA
    RRCA
    AND 3
    LD D,A
    INC D
    LD A,$AB
    NextSlot:
    ADD A,$55
    DEC D
    JR NZ,NextSlot
    AND E
    LD D,A
    LD A,E
    CPL
    LD H,A
    POP AF
    SecondaryCall:
    CALL RamSecondary                   ; the copy calls <SecondaryInPage0>
    POP AF
    AND 3
    RET
.endproc

;; Checks if page 0 is to change to a slot in the RAM's primary slot.
;; In: B = the slot's bits and E = the page's mask, from <RamFindSlotBits>
;; Out: zero = set if so, C = A
;; Keeps: A, B, D, E, HL
.proc IsRamPrimary
    LD C,A
    LD A,E
    CP 3                                ; page 0's mask
    LD A,C
    RET NZ
    LD A,[RamSlot0]
    AND E                               ; its bits 0 and 1
    CP B
    LD A,C
    RET
.endproc

;; Reads the byte for <RamReadSlot> from page 0 in such a slot.
.proc ReadSecondary
    CALL SetSecondaryPage0
    LD E,[HL]
    JR WriteSecondary::PutBack
.endproc

;; Writes the byte for <RamWriteSlot>.
.proc WriteSecondary
    POP DE
    CALL SetSecondaryPage0
    LD [HL],E
    ;; Puts the register back: B = its contents before.
    PutBack:
    LD A,B
    JR SetSecondaryPage0::PutRegister
.endproc

;; Calls the routine for <RamCallSlot> in such a slot.
.proc CallSecondary
    CALL SelectSecondaryPage0
    PUSH HL
    PUSH BC
    EX AF,AF'
    EXX
    CALL $F398                          ; a `JP [IX]` in it
    EXX
    EX AF,AF'
    POP BC
    CALL WriteSecondary::PutBack
    POP HL
    LD [HL],B
    EX AF,AF'
    EXX
    RET
.endproc

;; Selects such a slot for page 0, and notes it in <SecondarySlots>.
;; Out: B = the register before
.proc SelectSecondaryPage0
    CALL SetSecondaryPage0
    LD HL,SecondarySlots
    LD [HL],D
    RET
.endproc

;; Selects such a slot for page 0.
;; In: A = the slot
;; Out: B = the register before, D = what it is now, A = E
.proc SetSecondaryPage0
    RRCA
    RRCA
    AND 3
    LD D,A
    LD A,[SecondarySlotRegister]
    CPL
    LD B,A
    AND $FC
    OR D
    LD D,A
    PutRegister:
    LD [SecondarySlotRegister],A
    LD A,E
    RET
.endproc

;; The part of <RamSelectSecondary> that must not be in page 3, since it changes that page. The start copies it to
;; <SecondaryInPage0>, where nothing else of the BIOS's is needed.
;; In: A = the primary slots with the slot's in page 3, B = the primary slots, H = the mask, D = the bits
;; Out: L = the register before
.proc RamSecondary
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD L,A
    AND H
    OR D
    JR PutRegister
    ;; <RamReadSlot> and <RamWriteSlot> put the register back from L with this.
    RestoreForPut:
    OUT [SlotSelect],A
    LD A,L
    JR PutRegister
    ;; <RamCallSlot> puts it back from E with this.
    RestoreForCall:
    OUT [SlotSelect],A
    LD A,E
    PutRegister:
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    RET
.endproc
