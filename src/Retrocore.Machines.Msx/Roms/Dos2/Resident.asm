; retrocore: style=strict

;; The part of MSX-DOS2 that is always in RAM, in page 3: it changes the slots and the segments of the other pages.
;;
;; <InstallResident> copies <ResidentCode> to the highest free place, so the source gives offsets from its start. It
;; adds the start to every address in <ResidentAddresses>: those are the instructions with a label `Moved`, with a
;; number after the first in a routine, and a few others. It also puts the numbers of the computer's slots into the
;; instructions that have 0 for them here.
;;
;; Slots are in two levels. The register <SlotSelect> has two bits for each page of 16K, page 0 in the lowest ones, and
;; a primary slot may have four secondary slots, with a register like that at <SecondarySlotRegister> in the slot
;; itself. So that register can only be changed while page 3 has the slot, and this code is in page 3.
;; <RestoreSecondaryInPage0> and <WritePrimaryInPage0> do that from page 0.

;; Puts the disk ROM into page 1: <SelectDiskRom>.
;; Keeps: AF, BC, DE, HL
.proc SelectDiskRomCode
    PUSH AF
    LD A,I                              ; bit P/V tells whether interrupts are on
    PUSH AF
    LD A,[DiskRomSlot]
    JR SelectRamCode::Select
.endproc

;; Puts RAM into page 1: <SelectRam>.
;; Keeps: AF, BC, DE, HL
.proc SelectRamCode
    PUSH AF
    LD A,I
    PUSH AF
    LD A,[RamSlot1]
    Select:
    PUSH HL
    PUSH DE
    PUSH BC
    LD H,$40                            ; page 1
    CALL Bios::SelectSlot
    POP BC
    POP DE
    POP HL
    POP AF
    Restore:
    JP PE,Finish
    EI                                  ; only if they were off before: `JP PO` would give them back as they were
    Finish:
    POP AF
    RET
.endproc

;; Copies bytes while page 1 has RAM, and gives page 1 its slot back: <CopyWithRam>.
;; In: HL = the first byte, DE = the place, BC = the number of bytes
;; Out: HL = the byte after the last one, DE = the byte after the place, BC = 0
.proc CopyWithRamCode
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetPageSlot
    PUSH AF
    LD A,[RamSlot1]
    LD H,$40
    CALL Bios::SelectSlot
    POP AF
    POP BC
    POP DE
    POP HL
    LDIR
    PUSH HL
    PUSH DE
    PUSH BC
    LD H,$40
    CALL Bios::SelectSlot               ; the slot that was there
    POP BC
    POP DE
    POP HL
    POP AF
    RET
.endproc

;; Copies bytes between RAM and page 1 of a slot, and leaves the disk ROM in page 1: <CopyFromSlot>.
;; In: B = the slot, HL = the address in it, DE = the number of bytes, SlotAddress = the address in the program's
;;   memory, F' = carry to write to the slot, and no carry to read it
.proc CopyFromSlotCode
    PUSH DE
    PUSH HL
    LD A,B
    LD H,$40
    CALL Bios::SelectSlot
    EI
    POP DE                              ; the address in the slot
    POP BC                              ; the number of bytes
    LD HL,[SlotAddress]
    EX AF,AF'
    JR C,Copy
    EX DE,HL                            ; read the slot
    Copy:
    EX AF,AF'
    LDIR
    LD A,[DiskRomSlot]
    LD H,$40
    CALL Bios::SelectSlot
    EI
    RET
.endproc

;; Calls a function of MSX-DOS, by the routine at <FunctionsAddress> in the disk ROM: <FunctionsJump>.
;; In: C = the function, with its parameters
;; Out: A = the function's answer, with the other results
.proc CallFunctionCode
    LD [FunctionIx],IX
    LD IY,[DriveCount]                  ; its slot, <DiskRomSlot>, in the high byte
    LD IX,[FunctionsAddress]
    JP Bios::CallSlot
.endproc

;; Jumps to the address that HL points to: <JumpThrough>.
;; In: HL = where the address is
;; Keeps: DE
.proc JumpThroughCode
    EI
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
    JP [HL]
.endproc

;; Calls a disk driver with the Z80 running, whichever processor the program has chosen: <CallDiskDriver>.
;;
;; Until it is back a call of <SelectDiskRom> does nothing, because page 1 has the driver, and <HookAskForDisk> goes to
;; <AskForDiskCode>.
;; In: IX = the driver's entry, IY = its slot in the high byte, with the entry's parameters
;; Out: AF = the driver's results, with the other registers
.proc CallDiskDriverCode
    EXX
    EX AF,AF'
    Moved:
    CALL StartDriverCall
    PUSH IX
    LD IX,GetCpu
    CALL CallBios
    PUSH AF                             ; the processor now
    XOR A                               ; the Z80
    LD IX,ChangeCpu
    CALL CallBios
    POP AF
    POP IX
    PUSH AF
    EX AF,AF'
    EXX
    CALL Bios::CallSlot                 ; the driver
    EX AF,AF'
    POP AF
    PUSH IX
    LD IX,ChangeCpu
    CALL CallBios
    POP IX
    EX AF,AF'
.endproc

;; Lets <SelectDiskRom> work again and gives <HookAskForDisk> back what it had.
.proc EndDriverCall
    EXX
    EX AF,AF'
    LD A,[SelectRam]                    ; the first byte of a `JP`
    LD [SelectDiskRom],A
    Moved:
    CALL SwapHook
    EX AF,AF'
    EXX
    RET
.endproc

;; Asks for a disk while a driver runs: <HookAskForDisk> comes here from <CallDiskDriver>.
;;
;; It gives the program its memory back for the message, by the routine at <AskForDiskAddress> in the disk ROM, and
;; returns to the caller of the routine that called the hook.
.proc AskForDiskCode
    POP AF                              ; not back to the hook's caller
    Moved:
    CALL EndDriverCall
    CALL GetPageSlot
    PUSH AF                             ; the driver's slot
    Moved2:
    CALL GetPage2Code
    PUSH AF
    Moved3:
    CALL LeaveKernelCode
    LD IY,[DriveCount]                  ; the slot is in the high byte
    LD IX,[AskForDiskAddress]
    CALL Bios::CallSlot
    Moved4:
    CALL EnterKernelCode
    POP AF
    Moved5:
    CALL PutPage2Code
    POP AF
    LD H,$40
    CALL Bios::SelectSlot
.endproc

;; Makes <SelectDiskRom> do nothing and points <HookAskForDisk> to <AskForDiskCode>.
.proc StartDriverCall
    LD A,$C9                            ; `RET`
    LD [SelectDiskRom],A
.endproc

;; Exchanges the first 3 bytes of <HookAskForDisk> with <OtherHook>.
.proc SwapHook
    LD HL,HookAskForDisk
    Moved:
    LD DE,OtherHook
    LD B,3
    NextByte:
    LD C,[HL]
    LD A,[DE]
    LD [HL],A
    LD A,C
    LD [DE],A
    INC HL
    INC DE
    DJNZ NextByte
    RET
.endproc

;; What <HookAskForDisk> has during a driver's call. While the driver runs, the computer's own 3 bytes are here.
.proc OtherHook
    JP AskForDiskCode
.endproc

;; Calls a routine with the kernel in page 0 and its variables in page 2: <CallInKernel>.
;; In: HL = the routine, with its parameters
;; Out: AF = the routine's results, with the other registers
.proc CallInKernelCode
    CALL EnterKernelCode
    CALL CallIx+1
    JR LeaveKernelCode
.endproc

;; Calls a function of MSX-DOS in the kernel, and goes on into <LeaveKernelCode>: <CallKernel>.
;; In: C = the function, with its parameters
;; Out: A = the function's answer, with the other results
.proc CallKernelCode
    CALL EnterKernelCode
    CALL FunctionEntryInPage0
.endproc

;; Gives pages 0 and 2 the slots and segments that <EnterKernelCode> took from them.
;; Keeps: AF, BC, DE, HL
.proc LeaveKernelCode
    DI
    PUSH AF
    Skip:
    JR Primary                          ; to go on if RAM is in a secondary slot
    LD A,[ProgramSecondary]
    SecondaryCopy:
    LD [0],A                            ; RAM's place in <SecondarySlots>
    LD [SecondarySlotRegister],A
    Primary:
    LD A,[ProgramSlots]
    OUT [SlotSelect],A
    LD A,[ProgramSegments]
    Moved:
    CALL PutPage0Code
    LD A,[ProgramSegments+2]
    Moved2:
    CALL PutPage2Code
    POP AF
    EI
    RET
.endproc

;; Puts the kernel into page 0 and its variables into page 2, and keeps what the program had there.
;; Keeps: AF, BC, DE, HL
.proc EnterKernelCode
    DI
    PUSH AF
    Skip:
    JR Primary                          ; to go on if RAM is in a secondary slot
    LD A,[SecondarySlotRegister]
    CPL                                 ; the register reads inverted
    LD [ProgramSecondary],A
    AND $CC                             ; pages 1 and 3 stay
    SecondarySlot:
    OR 0                                ; RAM's secondary slot for pages 0 and 2
    SecondaryCopy:
    LD [0],A                            ; RAM's place in <SecondarySlots>
    LD [SecondarySlotRegister],A
    Primary:
    IN A,[SlotSelect]
    LD [ProgramSlots],A
    AND $CC
    PrimarySlot:
    OR 0                                ; RAM's primary slot for pages 0 and 2
    OUT [SlotSelect],A
    Moved:
    CALL GetPage0Code
    LD [ProgramSegments],A
    Moved2:
    CALL GetPage1Code
    LD [ProgramSegments+1],A
    Moved3:
    CALL GetPage2Code
    LD [ProgramSegments+2],A
    LD A,[KernelSegment]
    Moved4:
    CALL PutPage0Code
    LD A,[DataSegment]
    Moved5:
    CALL PutPage2Code
    POP AF
    EI
    RET
.endproc

;; Copies bytes for the kernel while page 0 has another segment than the kernel: <CopyWithSegment>.
;; In: A = the segment, HL = the first byte, DE = the place, BC = the number of bytes
;; Out: HL = the byte after the last one, DE = the byte after the place, BC = 0
.proc CopyWithSegmentCode
    PUSH AF
    DI
    Moved:
    CALL PutPage0Code
    LDIR
    LD A,[KernelSegment]
    Moved2:
    CALL PutPage0Code
    EI
    POP AF
    RET
.endproc

;; Calls the BIOS for the kernel, with the program's memory back in page 2: <CallBios>.
;; In: IX = the entry, with its parameters
;; Out: AF = the entry's results, with the other registers
.proc CallBiosCode
    EX AF,AF'
    PUSH AF                             ; AF' stays the same
    Moved:
    CALL SelectBios
    KeepSecondary:
    NOP                                 ; `PUSH AF` if the BIOS is in a secondary slot, and RAM in another primary slot
    Moved2:
    CALL GetPage2Code
    PUSH AF
    Moved3:
    CALL GetPage0Code
    PUSH AF
    LD A,[ProgramSegments]
    Moved4:
    CALL PutPage0Code
    LD A,[ProgramSegments+2]
    Moved5:
    CALL PutPage2Code
    EI
    EX AF,AF'
    CALL CallIx
    EX AF,AF'
    Moved6:
    CALL SelectRamPage0Code
    POP AF
    Moved7:
    CALL PutPage0Code
    POP AF
    Moved8:
    CALL PutPage2Code
    Skip:
    JR Finish                           ; to go on in that case
    POP AF
    Moved9:
    CALL RestoreSecondarySlots
    Finish:
    POP AF
    EX AF,AF'
    EI
    RET
.endproc

;; Prints characters for the kernel: <PrintCharacters>.
;; In: HL = the characters, B = their number
;; Out: HL = the byte after the last one, B = 0
.proc PrintCharactersCode
    CALL SelectBios
    KeepSecondary:
    NOP                                 ; `PUSH AF` if the BIOS is in a secondary slot, and RAM in another primary slot
    LD A,[ProgramSegments]
    Moved:
    CALL PutPage0Code
    NextCharacter:
    PUSH HL
    PUSH BC
    LD B,[HL]
    LD A,[ProgramSegments+2]
    Moved2:
    CALL PutPage2Code
    LD A,B
    EI
    CALL Bios::CharacterOut
    DI
    LD A,[DataSegment]
    Moved3:
    CALL PutPage2Code
    POP BC
    POP HL
    INC HL
    DJNZ NextCharacter
    LD A,[KernelSegment]
    Moved4:
    CALL PutPage0Code
    Moved5:
    CALL SelectRamPage0Code
    Skip:
    JR Finish                           ; to go on in that case
    POP AF
    Moved6:
    CALL RestoreSecondarySlots
    Finish:
    EI
    RET
.endproc

;; Runs the interrupt of the BIOS, on a stack of its own, while page 0 has RAM.
;; Keeps: AF, BC, DE, HL
.proc InterruptCode
    DI
    PUSH AF
    PUSH HL
    PUSH BC
    LD HL,[InterruptStack]
    OR A
    SBC HL,SP
    JR C,OtherStack                     ; the stack is above the interrupts' one
    LD BC,INTERRUPT_STACK
    SBC HL,BC
    JR C,SameStack                      ; already on the interrupts' stack
    OtherStack:
    LD [InterruptedStack],SP
    LD SP,[InterruptStack]
    Moved:
    CALL RunInterrupt
    LD SP,[InterruptedStack]
    JR Finish
    SameStack:
    CALL RunInterrupt
    Finish:
    POP BC
    POP HL
    POP AF
    EI
    RET
.endproc

;; Calls the interrupt of the BIOS, with the program's memory if the kernel is in page 0 now.
.proc RunInterrupt
    CALL SelectBios
    KeepSecondary:
    NOP                                 ; `PUSH AF` if the BIOS is in a secondary slot, and RAM in another primary slot
    Moved:
    CALL GetPage0Code
    KernelSegment:
    CP 0                                ; the kernel's segment
    JR NZ,InProgram                     ; the program is running
    PUSH AF
    Moved2:
    CALL GetPage1Code
    PUSH AF
    Moved3:
    CALL GetPage2Code
    PUSH AF
    LD A,[ProgramSegments+2]
    Moved4:
    CALL PutPage2Code
    LD A,[ProgramSegments+1]
    Moved5:
    CALL PutPage1Code
    LD A,[ProgramSegments]
    Moved6:
    CALL PutPage0Code
    CALL Bios::Interrupt
    DI
    POP AF
    Moved7:
    CALL PutPage2Code
    POP AF
    Moved8:
    CALL PutPage1Code
    POP AF
    Moved9:
    CALL PutPage0Code
    JR End
    InProgram:
    CALL Bios::Interrupt
    End:
    JP SelectRamPage0Code               ; `CALL` if the BIOS is in a secondary slot, and RAM in another primary slot
    POP AF                              ; the secondary slots that were there
.endproc

;; Writes the secondary slots of the BIOS's slot, while page 0 has RAM.
;; In: A = the secondary slots
.proc RestoreSecondarySlots
    PUSH BC
    PUSH DE
    LD E,A                              ; the parameter of <RestoreSecondaryInPage0>
    IN A,[SlotSelect]
    LD B,A
    AND $3F
    PrimarySlot:
    OR 0                                ; the BIOS's primary slot for page 3
    CALL RestoreSecondaryInPage0
    POP DE
    POP BC
    RET
.endproc

;; Puts the BIOS into page 0, and turns interrupts off.
;; Out: A = the secondary slots that the BIOS's slot had, if it has any
;; Keeps: BC, DE, HL
.proc SelectBios
    DI
    Skip:
    JR Primary                          ; to go on if the BIOS is in a secondary slot
    SecondaryCopy:
    LD A,[0]                            ; its place in <SecondarySlots>
    LD [SavedSecondary],A
    AND $FC                             ; page 0
    SecondarySlot:
    OR 0                                ; the BIOS's secondary slot
    NewSecondary:
    LD [0],A                            ; its place in <SecondarySlots>
    WriteSecondary:
    CALL RestoreSecondarySlots          ; `LD [SecondarySlotRegister],A` if the BIOS and RAM share a primary slot
    Primary:
    IN A,[SlotSelect]
    AND $FC
    PrimarySlot:
    OR 0                                ; the BIOS's primary slot
    OUT [SlotSelect],A
    LD A,[SavedSecondary]
    RET
.endproc

;; Puts RAM into page 0, and turns interrupts off.
;; Out: A = <SavedSecondary>: with RAM in a secondary slot, the secondary slots that RAM's slot had
;; Keeps: BC, DE, HL
.proc SelectRamPage0Code
    DI
    Skip:
    JR Primary                          ; to go on if RAM is in a secondary slot
    LD A,[SecondarySlotRegister]
    CPL
    LD [SavedSecondary],A
    AND $FC                             ; page 0
    SecondarySlot:
    OR 0                                ; RAM's secondary slot
    SecondaryCopy:
    LD [0],A                            ; RAM's place in <SecondarySlots>
    LD [SecondarySlotRegister],A
    Primary:
    IN A,[SlotSelect]
    AND $FC
    PrimarySlot:
    OR 0                                ; RAM's primary slot
    OUT [SlotSelect],A
    LD A,[SavedSecondary]
    RET
.endproc

;; Writes the secondary slots of RAM's slot. Nothing calls it.
;;
;; It is only a `RET` if RAM isn't in a secondary slot. If it is, <InstallResident> makes the first bytes an instruction
;; `LD [address],A`, with the slot's place in <SecondarySlots>.
;; In: A = the secondary slots
.proc WriteRamSecondary
    RET
    Address:
    .word 0
    LD [SecondarySlotRegister],A
    RET
.endproc

;; Gives a program a free segment of memory: `TakeSystemSegment` with the kernel in page 0.
;; In: A = 0 for the program's own segment, which it loses at its end, or another value for one that the system keeps, B
;; = the mapper's slot and how to look for one
;; Out: A = the segment, B = the mapper's slot, F = carry if there is none
;; Also: ALL_SEG (MSXDOS2P)
.proc TakeSegmentCode
    PUSH HL
    LD HL,TakeSegmentInPage0
    JR GiveSegmentCode::Call
.endproc

;; Takes a segment of memory back: `GiveSegment` with the kernel in page 0.
;; In: A = the segment, B = the mapper's slot, or 0 for the first mapper
;; Out: F = carry on an error
;; Also: FRE_SEG (MSXDOS2P)
.proc GiveSegmentCode
    PUSH HL
    LD HL,GiveSegmentInPage0
    Call:
    PUSH DE
    CALL CallInKernel
    POP DE
    POP HL
    RET
.endproc

;; Reads a byte of a segment, through page 2, and turns interrupts off.
;; In: A = the segment, HL = the address, of which the two highest bits don't count
;; Out: A = the byte
;; Keeps: BC, DE, HL
;; Also: RD_SEG (MSXDOS2P)
.proc ReadSegmentCode
    DI
    PUSH HL
    PUSH BC
    LD B,A
    Moved:
    CALL GetPage2Code
    LD C,A                              ; the segment of page 2
    LD A,B
    Moved2:
    CALL PutPage2Code
    RES 6,H                             ; an address in page 2
    SET 7,H
    LD B,[HL]
    LD A,C
    Moved3:
    CALL PutPage2Code
    LD A,B
    POP BC
    POP HL
    RET
.endproc

;; Writes a byte into a segment, through page 2, and turns interrupts off.
;; In: A = the segment, HL = the address, of which the two highest bits don't count, E = the byte
;; Keeps: BC, DE, HL
;; Also: WR_SEG (MSXDOS2P)
.proc WriteSegmentCode
    DI
    PUSH HL
    PUSH BC
    LD B,A
    Moved:
    CALL GetPage2Code
    LD C,A                              ; the segment of page 2
    LD A,B
    Moved2:
    CALL PutPage2Code
    RES 6,H                             ; an address in page 2
    SET 7,H
    LD [HL],E
    LD A,C
    Moved3:
    CALL PutPage2Code
    POP BC
    POP HL
    RET
.endproc

;; Calls a routine in a segment, whose number and address are in the 3 bytes after the call.
;; Out: AF = the routine's results, with the other registers
;; Also: CALLS (MSXDOS2P)
.proc CallSegmentInlineCode
    EXX
    EX [SP],HL
    LD D,[HL]                           ; the segment
    INC HL
    PUSH DE
    POP IY                              ; in the high byte
    LD E,[HL]                           ; the address
    INC HL
    LD D,[HL]
    INC HL
    PUSH DE
    POP IX
    EX [SP],HL                          ; return after them
    EXX
.endproc

;; Calls a routine in a segment, in the page that its address is in. A segment for page 3 isn't put there.
;; In: IX = the address, IY = the segment in the high byte, with the routine's parameters
;; Out: AF = the routine's results, with the other registers
;; Also: CAL_SEG (MSXDOS2P)
.proc CallSegmentCode
    EXX
    EX AF,AF'
    PUSH IX
    POP HL
    Moved:
    CALL GetPageCode
    PUSH AF                             ; the page's segment
    PUSH HL
    PUSH IY
    POP AF
    Moved2:
    CALL PutPageCode
    EX AF,AF'
    EXX
    CALL CallIx
    EXX
    EX AF,AF'
    POP HL
    POP AF
    Moved3:
    CALL PutPageCode
    EX AF,AF'
    EXX
    RET
.endproc

;; Changes the segment of the page that an address is in. Page 3 stays the same.
;; In: HL = the address, A = the segment
;; Keeps: BC, DE, HL
;; Also: PUT_PH (MSXDOS2P)
.proc PutPageCode
    BIT 7,H
    JR NZ,High
    BIT 6,H
    JR Z,PutPage0Code
    JR PutPage1Code
    High:
    BIT 6,H
    JR Z,PutPage2Code
    JR PutPage3Code
.endproc

;; Gives the segment of the page that an address is in.
;; In: HL = the address
;; Out: A = the segment
;; Keeps: BC, DE, HL
;; Also: GET_PH (MSXDOS2P)
.proc GetPageCode
    BIT 7,H
    JR NZ,High
    BIT 6,H
    JR Z,GetPage0Code
    JR GetPage1Code
    High:
    BIT 6,H
    JR Z,GetPage2Code
    JR GetPage3Code
.endproc

;; Changes the segment of page 0.
;; In: A = the segment
;; Keeps: AF, BC, DE, HL
;; Also: PUT_P0 (MSXDOS2P)
.proc PutPage0Code
    LD [Segments],A
    OUT [MapperPage0],A
    RET
.endproc

;; Gives the segment of page 0.
;; Out: A = the segment
;; Keeps: BC, DE, HL
;; Also: GET_P0 (MSXDOS2P)
.proc GetPage0Code
    LD A,[Segments]
    RET
.endproc

;; Changes the segment of page 1.
;; In: A = the segment
;; Keeps: AF, BC, DE, HL
;; Also: PUT_P1 (MSXDOS2P)
.proc PutPage1Code
    LD [Segments+1],A
    OUT [MapperPage1],A
    RET
.endproc

;; Gives the segment of page 1.
;; Out: A = the segment
;; Keeps: BC, DE, HL
;; Also: GET_P1 (MSXDOS2P)
.proc GetPage1Code
    LD A,[Segments+1]
    RET
.endproc

;; Changes the segment of page 2.
;; In: A = the segment
;; Keeps: AF, BC, DE, HL
;; Also: PUT_P2 (MSXDOS2P)
.proc PutPage2Code
    LD [Segments+2],A
    OUT [MapperPage2],A
    RET
.endproc

;; Gives the segment of page 2.
;; Out: A = the segment
;; Keeps: BC, DE, HL
;; Also: GET_P2 (MSXDOS2P)
.proc GetPage2Code
    LD A,[Segments+2]
    RET
.endproc

;; Gives the segment of page 3.
;; Out: A = the segment
;; Keeps: BC, DE, HL
;; Also: GET_P3 (MSXDOS2P)
.proc GetPage3Code
    LD A,[Segments+3]
.endproc

;; Does nothing: this code and the stack are in page 3, so its segment never changes.
;; Keeps: AF, BC, DE, HL
;; Also: PUT_P3 (MSXDOS2P)
.proc PutPage3Code
    RET
.endproc

;; Reads a byte of a slot, and turns interrupts off. The address can't be in page 3.
;; In: A = the slot, HL = the address
;; Out: A = the byte, E = the byte
;; Keeps: HL
.proc ReadSlot
    RES 6,D                             ; bit 14 of the second word tells reading and writing apart
    JR WriteSlot::Go
.endproc

;; Writes a byte into a slot, and turns interrupts off. The address can't be in page 3.
;; In: A = the slot, HL = the address, E = the byte
;; Keeps: HL
.proc WriteSlot
    SET 6,D
    Go:
    DI
    Moved:
    LD [AccessPrimary::Address+1],HL
    EX DE,HL
    Moved2:
    LD [AccessPrimary::Value+1],HL
    LD C,A
    LD B,D                              ; the high byte of the address
    Moved3:
    CALL GetSlotMask
    BIT 7,C                             ; bit 7 set for a secondary slot
    JR Z,AccessPrimary
    Moved4:
    CALL SelectSecondary
    PUSH DE
    PUSH BC
    PUSH AF
    Moved5:
    CALL AccessPrimary
    LD C,A                              ; what was read
    POP AF                              ; A and F of <SelectSecondary>
    POP DE                              ; its BC
    LD B,D                              ; the parameter of <RestoreSecondaryInPage0>
    EX [SP],HL                          ; the place in <SecondarySlots>
    JR NZ,Restore
    LD A,E
    LD [SecondarySlotRegister],A
    Restore:
    CALL NZ,RestoreSecondaryInPage0     ; page 3 has another primary slot
    LD [HL],E
    POP HL
    LD A,C
    LD E,C
    RET
.endproc

;; Reads or writes a byte of a primary slot: the end of <ReadSlot> and <WriteSlot>, which put the values into it.
;; In: HL = the page's two bytes in <SlotMasks>
;; Out: A = the byte that was read
.proc AccessPrimary
    IN A,[SlotSelect]
    LD B,A
    AND [HL]
    INC HL
    OR [HL]
    DI
    Address:
    LD HL,0                             ; the address
    Value:
    LD DE,0                             ; the byte, and bit 14 set to write it
    BIT 6,D
    LD D,B                              ; the slots to go back to
    JP NZ,WritePrimary
    CALL ReadPrimary
    LD A,E
    RET
.endproc

;; Calls a routine in a slot, whose number and address are in the 3 bytes after the call.
;; Out: AF = the routine's results, with the other registers
.proc CallSlotInline
    EXX
    EX AF,AF'
    POP HL
    LD A,[HL]                           ; the slot
    INC HL
    LD C,[HL]                           ; the address
    INC HL
    LD B,[HL]
    INC HL
    PUSH HL                             ; return after them
    PUSH BC
    POP IX
    JR CallSlot::Go
.endproc

;; Calls a routine in a slot. The address can't be in page 3.
;; In: IX = the address, IY = the slot in the high byte, with the routine's parameters
;; Out: AF = the routine's results, with the other registers
.proc CallSlot
    EXX
    EX AF,AF'
    PUSH IX
    POP BC
    PUSH IY
    POP AF
    Go:
    LD C,A
    Moved:
    CALL GetSlotMask
    BIT 7,C                             ; bit 7 set for a secondary slot
    JR Z,CallInPrimary
    Moved2:
    CALL SelectSecondary
    PUSH BC
    PUSH DE
    PUSH AF
    Moved3:
    CALL CallInPrimary
    EXX
    EX AF,AF'
    POP BC                              ; <SlotSelect> with the slot in page 3
    POP HL                              ; the place in <SecondarySlots>
    LD A,I                              ; bit P/V tells whether interrupts are on
    DI
    POP DE                              ; <SlotSelect> from before, and the secondary slots
    PUSH AF
    LD A,B
    CP D
    LD B,D                              ; the parameter of <RestoreSecondaryInPage0>
    JR NZ,Restore
    LD A,E
    LD [SecondarySlotRegister],A
    Restore:
    CALL NZ,RestoreSecondaryInPage0
    LD [HL],E
    POP AF
    Moved4:
    JP PO,Finish
    EI
    Finish:
    EX AF,AF'
    EXX
    RET
.endproc

;; Calls the routine for <CallSlot> after its secondary slot has been chosen.
;; In: HL = the page's two bytes in <SlotMasks>
.proc CallInPrimary
    IN A,[SlotSelect]
    PUSH AF                             ; <CallPrimary> takes it back
    AND [HL]
    INC HL
    OR [HL]
    EXX
    DI
    JP CallPrimary
.endproc

;; Puts a slot into the page that an address is in, and turns interrupts off. The address can't be in page 3.
;; In: A = the slot, HL = the address
;; Keeps: HL
.proc SelectSlot
    PUSH HL
    LD C,A
    LD B,H
    Moved:
    CALL GetSlotMask
    BIT 7,C                             ; bit 7 set for a secondary slot
    Moved2:
    CALL NZ,SelectSecondary
    IN A,[SlotSelect]
    AND [HL]
    INC HL
    OR [HL]
    DI
    OUT [SlotSelect],A
    POP HL
    RET
.endproc

;; Chooses a secondary slot for a page, and turns interrupts off.
;; In: A = the primary slot in the two lowest bits, B = the high byte of the address, C = the slot, D = 0
;; Out: A = <SlotSelect> with the primary slot in page 3, B = <SlotSelect> now, C = the secondary slots from before, DE
;; = the primary slot's place in <SecondarySlots>, F = NZ if A and B differ
.proc SelectSecondary
    PUSH HL
    AND 3
    LD E,A
    LD HL,SecondarySlots
    ADD HL,DE
    PUSH HL
    LD A,C
    RRCA                                ; the secondary slot in the lowest bits, the primary one in the highest
    RRCA
    LD C,A
    Moved:
    CALL GetSlotMask
    DI
    POP DE
    LD A,[DE]
    LD [SavedSecondary],A
    AND [HL]
    INC HL
    OR [HL]
    LD [DE],A
    LD L,A
    IN A,[SlotSelect]
    LD B,A
    XOR C                               ; bits 6 and 7 of C, the others of A
    AND $3F
    XOR C
    LD H,A
    CP B
    JR NZ,Write                         ; page 3 has another primary slot
    LD A,L
    LD [SecondarySlotRegister],A
    Write:
    CALL NZ,WritePrimaryInPage0
    LD A,[SavedSecondary]
    LD C,A                              ; the slots from before
    LD A,H
    POP HL
    RET
.endproc

;; Finds the bits of a page and a slot in <SlotMasks>.
;; In: A = the slot in the two lowest bits, B = the high byte of the address
;; Out: A = the slot in the two lowest bits, HL = the two bytes, D = 0
;; Keeps: BC
.proc GetSlotMask
    AND 3
    LD D,A
    LD A,B
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0C                             ; 4 times the page
    OR D
    LD E,A
    LD D,0
    Moved:
    LD HL,SlotMasks
    ADD HL,DE
    ADD HL,DE
    RET
.endproc

;; For each page and each slot the mask that clears the page's bits in a slot register, and the page's bits for the
;; slot.
SlotMasks:
    .byte $FC, $00
    .byte $FC, $01
    .byte $FC, $02
    .byte $FC, $03
    .byte $F3, $00
    .byte $F3, $04
    .byte $F3, $08
    .byte $F3, $0C
    .byte $CF, $00
    .byte $CF, $10
    .byte $CF, $20
    .byte $CF, $30
    .byte $3F, $00
    .byte $3F, $40
    .byte $3F, $80
    .byte $3F, $C0
