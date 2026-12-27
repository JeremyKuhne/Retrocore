; retrocore: style=strict

;; The calls of the disk drivers, the timer, the console for the ROM's own messages, and slots.

;; Reads or writes sectors for a program that calls the BIOS, for <HookDiskSectors>.
;; In: A = the drive, from 0, B = the number of sectors, C = the media's code, DE = the first sector, HL = the address,
;; F = carry to write
;; Out: F = carry for an error, A = its code, B = the sectors left, all of them when no interface has the drive
.proc SectorsHook
    EI
    PUSH HL
    PUSH AF
    CALL FindInterface
    JR C,Found
    SCF
    LD A,12                             ; another error
    POP HL
    POP HL
    RET
    Found:
    LD L,A
    POP AF
    LD A,L
    POP HL
    PUSH HL
    LD IX,TransferEntry
    CALL CallDiskDriver
    POP HL
    RET
.endproc

;; Finds the interface that has a drive.
;; In: A = the drive, from 0, also for <DriverDrive>
;; Out: F = carry if there is one, A = the drive within the interface, IY = the interface's slot in its high byte
;; Keeps: BC, DE
.proc FindInterface
    PUSH BC
    LD [DriverDrive],A
    LD HL,Interfaces
    LD B,4
    NextInterface:
    SUB [HL]
    JR NC,Skip
    ADD A,[HL]
    INC HL
    LD H,[HL]
    PUSH HL
    POP IY
    POP BC
    RET
    Skip:
    INC HL
    INC HL
    DJNZ NextInterface
    POP BC
    RET
.endproc

;; Has the drivers of all interfaces turn their motors off.
.proc StopAllMotors
    LD HL,Interfaces
    LD B,4
    NextInterface:
    INC HL
    LD A,[HL]
    PUSH AF
    POP IY
    INC HL
    PUSH HL
    PUSH BC
    LD HL,StopMotorsEntry
    PUSH HL
    POP IX
    OR A
    CALL NZ,Bios::ReadSlot              ; the driver may not have the entry
    OR A
    CALL NZ,CallDiskDriver
    POP BC
    POP HL
    DJNZ NextInterface
    RET
.endproc

;; Runs with every interrupt of the timer, for <HookTimer>: does the kernel's work for it and that of the drivers, and
;; calls what was in the hook.
.proc TimerHook
    PUSH AF
    CALL CountTicks
    CALL CallDriverTimers
    POP AF
    JP OldTimerHook
.endproc

;; Calls the routines that the interfaces' drivers have for the timer.
.proc CallDriverTimers
    LD DE,Interfaces
    LD HL,TimerCalls
    LD B,4
    NextInterface:
    LD A,[DE]
    AND A
    RET Z
    INC DE
    LD A,[DE]
    INC DE
    CP [HL]                             ; the interface has no routine
    JR NZ,Skip
    LD A,[DiskRomSlot]
    CP [HL]
    LD A,[HL]
    PUSH BC
    PUSH DE
    PUSH HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH AF
    POP IY
    PUSH DE
    POP IX
    CALL CallTimer
    POP HL
    POP DE
    POP BC
    Skip:
    INC HL
    INC HL
    INC HL
    DJNZ NextInterface
    RET
.endproc

;; Calls a routine for the timer, which may be in this ROM.
;; In: F = Z for one here, IX = its address, IY = its slot in the high byte
.proc CallTimer
    JP NZ,Bios::CallSlot
    JP [IX]
.endproc

;; Asks for the disk of the drive in <DriverDrive>, when one drive acts as two, and waits for a key.
.proc AskForDisk
    LD A,[DriverDrive]
    ADD A,'A'
    CALL HookAskForDisk
    PUSH AF                             ; the drive's letter
    CALL StartNewLine
    LD A,MESSAGE_INSERT_DISK
    CALL ShowMessage
    POP AF
    CALL ShowCharacter
    LD A,MESSAGE_DISK_END
    CALL ShowMessage
    CALL StartNewLine
    LD A,MESSAGE_DISK_READY
    CALL ShowMessage
    WaitForKey:
    CALL ReadKey
    JR Z,WaitForKey                     ; not for control C
    JR StartNewLine
.endproc

;; Reads a key.
;; Out: A = the key, F = Z for control C
;; Keeps: HL, IX
.proc ReadKey
    CALL ReadCharacter
    CP CHAR_CTRL_C
    RET
.endproc

;; Starts a new line on the screen.
;; Keeps: AF, BC, DE, HL
.proc StartNewLine
    PUSH AF
    LD A,CHAR_RETURN
    CALL ShowCharacter
    LD A,CHAR_LINE_FEED
    CALL ShowCharacter
    POP AF
    RET
.endproc

;; Shows one of the texts of the second bank.
;; In: A = its number, a MESSAGE_ name
;; Keeps: DE, HL
.proc ShowMessage
    PUSH HL
    PUSH DE
    LD DE,[SectorBuffer]
    CALL CopyMessage
    CALL ShowText
    POP DE
    POP HL
    RET
.endproc

;; Shows a text.
;; In: DE = the text, with a 0 at its end
;; Out: DE = past the 0, A = 0
.proc ShowText
    LD A,[DE]
    INC DE
    OR A
    RET Z
    CALL ShowCharacter
    JR ShowText
.endproc

;; Reads a character that is typed from now on.
;; Out: A = the character
;; Keeps: HL, IX
.proc ReadCharacter
    PUSH IX
    PUSH HL
    LD IX,Bios::ClearKeyBuffer
    CALL CallMainRom
    POP HL
    LD IX,Bios::CharacterIn
    JR ShowCharacter::Call
.endproc

;; Shows a character.
;; In: A = the character
;; Keeps: AF, BC, DE, HL, IX
.proc ShowCharacter
    PUSH IX
    LD IX,Bios::CharacterOut
    Call:
    CALL CallMainRom
    POP IX
    RET
.endproc

;; Calls the main ROM, and turns interrupts on.
;; The results are the routine's.
;; In: IX = the address
.proc CallMainRom
    PUSH IY
    LD IY,[ExpandedSlots-1]
    CALL Bios::CallSlot
    EI
    POP IY
    RET
.endproc

;; Finds the driver's work area, in the memory that the start took for it.
;; Out: HL = its address, IX = the same
;; Keeps: DE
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
    IN A,[SlotSelect]

    ; The place is the primary slot, the secondary one, and page 1.
    AND $0C
    RRCA
    RRCA
    LD HL,ExpandedSlots
    CALL AddIndex
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    INC A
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
    ;; Adds A to HL, and gives BC = A.
    AddIndex:
    LD C,A
    LD B,0
    ADD HL,BC
    RET
.endproc

;; Puts a driver's routine for the timer into <TimerCalls>.
;; In: HL = the routine
.proc SetInterruptHook
    EX DE,HL
    CALL GetPageSlot
    PUSH AF
    LD A,[DeviceId]                     ; the interfaces that started before
    LD HL,TimerCalls
    CALL FindSlotWork::AddIndex
    ADD HL,BC
    ADD HL,BC
    POP AF
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
.endproc

;; Does nothing: <CallDriverTimers> calls the other drivers' routines.
.proc CallOldInterrupt
    RET
.endproc

;; Finds the slot that page 0 has now. Nothing calls it.
;; Out: A = the slot, as <Bios::ReadSlot> takes it
;; Keeps: BC, DE, HL
.proc GetSlotOfPage0
    PUSH HL
    PUSH BC
    IN A,[SlotSelect]
    CALL GetSecondaries
    JR Z,GetSlotOfPage3::Finish
    RLCA
    RLCA
    JR GetSlotOfPage3::AddSecondary
.endproc

;; Finds the slot that page 1 has now, where the ROM itself is.
;; Out: A = the slot
;; Keeps: BC, DE, HL
.proc GetSlot
    PUSH HL
    PUSH BC
    IN A,[SlotSelect]
    RRCA
    RRCA
    CALL GetSecondaries
    JR Z,GetSlotOfPage3::Finish
    JR GetSlotOfPage3::AddSecondary
.endproc

;; Finds the slot that page 2 has now.
;; Out: A = the slot
;; Keeps: BC, DE, HL
.proc GetSlotOfPage2
    PUSH HL
    PUSH BC
    IN A,[SlotSelect]
    RRCA
    RRCA
    RRCA
    RRCA
    CALL GetSecondaries
    JR Z,GetSlotOfPage3::Finish
    JR GetSlotOfPage3::ShiftRight
.endproc

;; Finds the slot that page 3 has now.
;; Out: A = the slot
;; Keeps: BC, DE, HL
.proc GetSlotOfPage3
    PUSH HL
    PUSH BC
    IN A,[SlotSelect]
    RLCA
    RLCA
    CALL GetSecondaries
    JR Z,Finish
    RRCA
    RRCA
    ShiftRight:
    RRCA
    RRCA
    AddSecondary:
    AND $0C
    OR $80
    OR C
    Finish:
    POP BC
    POP HL
    RET
.endproc

;; Gives the secondary slots of a primary slot: the last part of the routines before it.
;; In: A = the primary slot in the lowest two bits
;; Out: C = the primary slot, F = Z if it isn't expanded, A = the secondary slot of each page, or if F = Z the primary
;;   slot
.proc GetSecondaries
    AND 3
    LD C,A
    LD B,0
    LD HL,ExpandedSlots
    ADD HL,BC
    BIT 7,[HL]
    RET Z
    INC HL                              ; to the slot's byte in <SecondarySlots>
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    RET
.endproc

;; Divides a number of 16 bits.
;; In: BC = the number, DE = the divisor
;; Out: BC = the quotient, HL = the remainder
;; Keeps: DE
.proc Divide
    LD HL,0
    LD A,17
    NextBit:
    RL C
    RL B
    DEC A
    RET Z
    ADC HL,HL
    JR NC,Compare
    OR A
    SBC HL,DE
    JR NextBit
    Compare:
    SBC HL,DE
    JR NC,PutBit
    ADD HL,DE
    PutBit:
    CCF
    JR NextBit
.endproc
