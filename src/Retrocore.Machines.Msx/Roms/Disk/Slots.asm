; retrocore: style=strict

;; The slots of the disk interfaces, and the calls of their drivers ($5F95-$60AF).

;; Finds the slot that page 3 has now, where the stack and the work area are.
;; Out: A = the slot
.proc FindSlotOfPage3
    LD B,6
    .byte $21                           ; LD HL,nn: skips the next two bytes
    ;; Finds the slot that page 2 has now.
    FindSlotOfPage2:
    LD B,4
    CALL ReadPrimarySlots
    PUSH BC
    NextPrimary:
    RRCA
    DJNZ NextPrimary
    CALL FindPrimary::Find
    POP BC
    OR [HL]
    LD C,A
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    DEC B
    DEC B
    NextSecondary:
    RRCA
    DJNZ NextSecondary
    JR GetSlot::AddSecondary
.endproc

;; Finds the slot that page 1 has now, where the ROM itself is.
;; Out: A = the slot, as <Bios::ReadSlot> takes it
;; Keeps: DE, IX, IY
;; Also: GETSLOT (MSXTDB)
.proc GetSlot
    CALL FindPrimary
    OR [HL]
    RET P
    LD C,A
    INC HL                              ; to the secondary slots, <SecondarySlots>
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    AddSecondary:
    AND $0C
    OR C
    RET
.endproc

;; Finds the driver's work area, in the memory that the start took for it.
;; Out: HL = its address, IX = its address
;; Keeps: DE, IY
;; Also: GETWRK (MSXTDB)
.proc GetDriverWork
    CALL FindSlotWork
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    PUSH HL
    POP IX
    RET
.endproc

;; Finds the ROM's entry in <SlotWork>, of two bytes for each page of a slot. It has the address of the driver's work
;; area.
;; Out: HL = the entry
;; Keeps: DE, IX, IY
.proc FindSlotWork
    CALL FindPrimary

    ; The place is the primary slot, the secondary one, and page 1.
    ADD A,A
    ADD A,A
    ADD A,A
    SCF
    ADC A,A
    LD C,A
    LD A,[HL]
    ADD A,A
    SBC A,A
    AND $0C
    INC HL
    INC HL
    INC HL
    INC HL
    AND [HL]
    OR C
    ADD A,A
    LD HL,SlotWork
    JR FindPrimary::Add
.endproc

;; Finds the primary slot that page 1 has now.
;; Out: A = the slot, 0 to 3, HL = its place in <ExpandedSlots>, B = 0
.proc FindPrimary
    CALL ReadPrimarySlots
    RRCA
    RRCA
    ;; Takes the lowest two bits of A.
    Find:
    AND 3
    LD HL,ExpandedSlots
    ;; Adds A to HL.
    AddIndex:
    LD B,0
    Add:
    LD C,A
    ADD HL,BC
    RET
.endproc

;; Sets the hook of the interrupt from the picture for a driver, and keeps what was there.
;; In: HL = the driver's routine
;; Also: SETINT (MSXTDB)
.proc SetInterruptHook
    LD A,[HookTimer]
    CP $C9
    JR Z,PutHook

    ; There is something: put it in the ROM's place in <TimerCalls>.
    PUSH HL
    LD A,[DeviceId]
    LD HL,TimerCalls
    CALL FindPrimary::AddIndex
    ADD HL,BC
    ADD HL,BC
    EX DE,HL
    LD HL,HookTimer+1
    LD C,3
    LDIR
    POP HL
    PutHook:
    DI
    LD A,$F7
    LD [HookTimer],A
    LD [HookTimer+2],HL
    LD A,$C9
    LD [HookTimer+4],A
    CALL GetPageSlot
    LD [HookTimer+1],A
    RET
.endproc

;; Calls what was at the hook of the interrupt before <SetInterruptHook> changed it.
;; Keeps: A
;; Also: PRVINT (MSXTDB)
.proc CallOldInterrupt
    PUSH AF
    CALL GetPageSlot
    LD B,4
    LD DE,TimerCalls
    LD HL,Interfaces+1
    NextInterface:
    CP [HL]
    JR Z,Found
    INC DE
    INC DE
    INC DE
    INC HL
    INC HL
    DJNZ NextInterface
    Done:
    POP AF
    RET
    Found:
    EX DE,HL
    LD A,[HL]
    AND A
    JR Z,Done
    PUSH AF
    POP IY
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    POP IX
    POP AF
    JP Bios::CallSlot
.endproc

;; Reads sectors, through the driver of the drive.
;; In: A = the drive, C = the media's code, B = the number of sectors, DE = the first one, HL = the address
;; Out: carry = set for an error, A = its code, B = the sectors not done
;; Keeps: HL, IX, IY
.proc CallRead
    AND A
    .byte $38                           ; JR C,nn: skips the next byte
    ;; Writes sectors.
    Write:
    SCF
    ;; Writes with carry set, and reads without. BASIC's hook for <Bios::DiskSectors> calls this.
    Transfer:
    PUSH IX
    PUSH IY
    PUSH HL
    PUSH AF
    CALL FindInterface
    LD L,A
    POP AF
    LD A,L
    LD IX,TransferEntry
    JR CallMakeTable::CallDriver
.endproc

;; Asks the driver of a drive if its disk was changed. It takes what <CheckChangeEntry> takes.
;; Keeps: HL, IX, IY
.proc CallCheckChange
    PUSH IX
    LD IX,CheckChangeEntry
    JR CallMakeTable::FindAndCall
.endproc

;; Has the driver of a drive fill in its <DriveTable>. It takes what <MakeTableEntry> takes.
;; Keeps: HL, IX, IY
.proc CallMakeTable
    PUSH IX
    LD IX,MakeTableEntry
    FindAndCall:
    PUSH IY
    PUSH HL
    CALL FindInterface
    CallDriver:
    POP HL
    PUSH HL
    CALL Bios::CallSlot
    JP RamInterrupt::Return
    .res 3, $00
.endproc

;; Finds the interface that has a drive.
;; In: A = the drive
;; Out: A = the drive within the interface, also in <DriverDrive>, IY = the interface's slot in its high byte
;; Keeps: BC, DE, IX
.proc FindInterface
    LD [DriverDrive],A
    LD HL,Interfaces
    NextInterface:
    SUB [HL]
    JR C,Found
    INC HL
    INC HL
    JR NextInterface
    Found:
    ADD A,[HL]
    INC HL
    LD H,[HL]
    PUSH HL
    POP IY
    RET
.endproc

;; Makes MSX-DOS read a drive's FAT again.
;; In: A = the drive
;; Keeps: A, IX, IY
.proc ForgetFat
    LD HL,DriveTables
    CALL FindPrimary::AddIndex
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,DriveTable::FAT
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC DE
    EX DE,HL
    LD [HL],FAT_UNKNOWN
    RET
.endproc
