; retrocore: style=strict

;; The start of MSX-DOS2's kernel, and the routines that take and give back memory from its heap.
;;
;; The kernel is in the third bank of the ROM, but doesn't run there: at the start it is copied to a segment of RAM,
;; which page 0 has while the kernel runs, with the segment of its variables in page 2. So its addresses start from
;; $0000, and its first bytes are the ones that every page 0 has: the jumps of MSX-DOS and the BIOS that a program or an
;; interrupt may use, and after them the kernel's own.
;;
;; A number of 0 in A means that all went well, and any other is an error's code, a DOSERR_ name of `Functions.asm`. In
;; the whole kernel IY points to <KernelState>.

;; The bytes at the bottom of the kernel's segment, which the addresses of the kernel count from.
;;
;; `KernelCopied` calls it once to start the kernel.
.proc KernelBase
    JP StartKernel
    .byte 0, 0
    FunctionEntry:
    JP CallFunction
    .byte 0, 0, 0, 0
    ReadSlot:
    JP ReadSlotJump
    .byte 0, 0, 0, 0, 0
    WriteSlot:
    JP WriteSlotJump
    .byte 0, 0, 0, 0, 0
    CallSlot:
    JP CallSlotJump
    .byte 0, 0, 0, 0, 0
    SelectSlot:
    JP SelectSlotJump

    ; `rst $28` goes to $C206, where the system has nothing.
    .byte 0
    JP $C206
    .byte 0, 0, 0, 0, 0
    CallSlotInline:
    JP CallSlotInlineJump
    .byte 0, 0, 0, 0, 0
    Interrupt:
    JP InterruptJump

    ; Reads and sets the secondary slot of a page, for <ResidentCode>, which does the rest: this has to be in page
    ; 0, since page 3 has the other slot meanwhile. A program's page 0 has the same bytes at these addresses.
    ReadPrimary:
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD L,A
    AND H
    OR D
    JR SetSecondary
    WritePrimary:
    OUT [SlotSelect],A
    LD A,L
    JR SetSecondary
    RestoreSecondary:
    OUT [SlotSelect],A
    LD A,E
    SetSecondary:
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    RET
    .byte 0, 0, 0, 0, 0, 0, 0
    TakeSegmentJump:
    JP TakeSystemSegment
    GiveSegmentJump:
    JP GiveSegment
    .res 30, $00

    ; The first bank's entries for the console call the first three of these, and nothing in this ROM the others.
    CharacterIn:
    JP BiosCharacterIn
    CharacterOut:
    JP BiosWriteC
    KeyWaiting:
    JP BiosKeyWaiting
    PrinterOut:
    JP BiosPrinterOut
    PrinterReady:
    JP BiosPrinterReady
    AuxiliaryOut:
    JP AuxiliaryWriteC
    AuxiliaryIn:
    JP AuxiliaryCharacterIn
.endproc

;; Starts the kernel: makes the drives and devices, five sector buffers and the first process.
;; Out: carry = clear, or set when there isn't enough memory
.proc StartKernel
    LD IY,KernelState
    LD DE,RamDiskTable
    LD A,[DiskRomSlot]                  ; the disk ROM's slot
    LD C,A

    ; The RAM disk comes first. Its driver is in this ROM's bank 0, with the entries at $4080, and it has no letter
    ; yet.
    LD L,$80
    LD B,1
    CALL AddDrives
    JR NZ,CheckMemory

    ; The drives of up to four disk interfaces, whose drivers have their entries at $4010.
    LD HL,Interfaces
    LD DE,DriveTables
    LD B,4
    NextInterface:
    LD A,[HL]                           ; the number of drives
    INC HL
    LD C,[HL]                           ; the slot
    INC HL
    OR A
    PUSH HL
    PUSH BC
    LD B,A
    LD L,$10
    CALL NZ,AddDrives
    POP BC
    POP HL
    JR NZ,CheckMemory
    DJNZ NextInterface
    LD D,B
    CALL AssignDrive                    ; every letter means its own drive

    ; The devices.
    LD HL,DeviceTable
    NextDevice:
    LD A,[HL]
    OR A
    JR Z,DevicesDone
    INC HL
    PUSH HL
    LD HL,.sizeof(DeviceBlock)
    CALL TakeHeapMemory
    POP DE
    CheckMemory:
    JR NZ,NoMemory
    LD BC,[Devices]
    LD [Devices],HL                     ; each is in front of those before
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    EX DE,HL
    LDI
    LDI
    EX DE,HL
    LD BC,6                             ; on to the flags, which the name follows
    ADD HL,BC
    EX DE,HL
    LD BC,12
    LDIR
    LD A,$80
    LD [DE],A
    LD B,20
    XOR A
    Clear:
    INC DE
    LD [DE],A
    DJNZ Clear
    JR NextDevice
    DevicesDone:
    LD B,5                              ; five sector buffers
    CALL SetBufferCount

    ; End all processes, which starts the first one.
    LD B,0
    CALL JoinProcess
    CALL ClearRamDisk
    CALL StartConsole
    LD HL,CursorTexts
    LD DE,CursorOnText
    LD BC,6
    LDIR
    LD A,1
    LD [BreakCheckCount],A
    LD [IY+RecordsDrive-KernelState],$FF ; the record buffer has nothing
    CALL StartClock
    OR A
    RET
    NoMemory:
    SCF
    RET
.endproc

;; The devices, each with a mark, the address of its driver, its flags and its name, ending with a 0.
DeviceTable:
    .byte $FF
    .word ConsoleDriver
    .byte IS_DEVICE | DEVICE_CONSOLE_IN | DEVICE_CONSOLE_OUT | DEVICE_ASCII, "CON        "
    .byte $FF
    .word PrinterDriver
    .byte IS_DEVICE | DEVICE_ASCII, "LST        "
    .byte $FF
    .word PrinterDriver
    .byte IS_DEVICE | DEVICE_ASCII, "PRN        "
    .byte $FF
    .word NullDriver
    .byte IS_DEVICE | DEVICE_ASCII, "NUL        "
    .byte $FF
    .word AuxiliaryDriver
    .byte IS_DEVICE | DEVICE_ASCII, "AUX        "
    .byte 0

;; What shows the cursor, and what hides it.
CursorTexts:
    .byte $1B, "y5", $1B, "x5"

;; Makes a <DriveUnit> for each drive of a disk interface.
;; In: B = the number of drives, C = the interface's slot, DE = the address of the words with the addresses of their
;; parameters, L = the low byte of the driver's first entry
;; Out: A = 0, or zero = clear when there isn't enough memory, DE = the address of the next words
.proc AddDrives
    XOR A
    NextDrive:
    EX AF,AF'                           ; the drive's number for its driver
    PUSH HL
    LD HL,.sizeof(DriveUnit)
    CALL TakeHeapMemory
    JR NZ,NoMemory
    EX DE,HL
    PUSH DE
    POP IX
    PUSH BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH HL
    LD [IX+DriveUnit::TABLE],C
    LD [IX+DriveUnit::TABLE+1],B
    LD A,[BC]                           ; the drive, from 0, or $FF for the RAM disk
    INC A
    LD [IX+DriveUnit::LETTER],A
    LD L,A
    LD H,0
    INC BC
    LD A,[BC]
    LD [IX+DriveUnit::MEDIA],A
    LD BC,RamDiskUnit
    JR Z,HaveTable
    LD BC,DriveUnits
    HaveTable:
    ADD HL,HL
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    POP DE
    POP BC
    POP HL
    LD [IX+DriveUnit::SLOT],C
    LD [IX+DriveUnit::ENTRIES],L
    EX AF,AF'                           ; <DriveUnit::NUMBER>
    LD [IX+DriveUnit::NUMBER],A
    INC A
    LD [IX+DriveUnit::DIRECTORY+1],$FF  ; the root directory is the current one
    DJNZ NextDrive
    XOR A
    RET
    NoMemory:
    POP HL
    RET
.endproc

;; Takes a block of memory from the heap, and clears it.
;;
;; Each block has its size before it, with bit 0 set while the block is taken, and the block after the last has the size
;; 0. The smallest free block that is large enough is not looked for: the first one does.
;; In: HL = the size
;; Out: HL = the block's address, A = 0, or zero = clear with A = <DOSERR_NORAM>
;; Keeps: BC, DE
.proc TakeHeapMemory
    PUSH DE
    PUSH BC
    INC HL
    RES 0,L                             ; an even size
    LD B,H
    LD C,L
    LD HL,[HeapStart]
    NextBlock:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    OR E
    JR Z,Extend
    BIT 0,E
    JR NZ,Taken
    EX DE,HL
    SBC HL,BC
    JR NC,Found
    ADD HL,BC
    EX DE,HL
    Taken:
    RES 0,E
    ADD HL,DE
    JR NextBlock
    Found:
    EX DE,HL
    DEC HL
    DEC HL
    JR Z,TakeIt                         ; the size is right
    DEC DE
    DEC DE
    LD A,D
    OR E
    JR Z,WholeBlock

    ; Leave the rest as a free block.
    LD [HL],E                           ; its size, two bytes less
    INC HL
    LD [HL],D
    INC HL
    ADD HL,DE
    JR TakeIt
    WholeBlock:
    INC BC
    INC BC
    JR TakeIt

    ; No free block is large enough: put one in front of the lowest.
    Extend:
    LD A,DOSERR_NORAM
    INC BC
    INC BC
    CheckLowest:
    LD HL,[HeapStart]
    OR A

    ; The heap's lowest address is $8000.
    Split:
    SBC HL,BC
    JR C,Finish                         ; there isn't enough
    JP P,Finish
    LD [HeapStart],HL
    DEC BC                              ; without the size's own two bytes
    DEC BC
    TakeIt:
    LD [HL],C
    SET 0,[HL]
    INC HL
    LD [HL],B
    INC HL
    PUSH HL
    ClearByte:
    LD [HL],0
    INC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,ClearByte
    POP HL
    Finish:
    POP BC
    POP DE
    OR A
    RET
.endproc

;; Gives a block back to the heap, and joins free blocks that lie together.
;; In: HL = the block's address
;; Out: HL = undefined
;; Keeps: BC, DE
.proc GiveMemory
    DEC HL
    DEC HL
    RES 0,[HL]                          ; free from now on
    PUSH DE
    PUSH BC
    LD HL,[HeapStart]

    ; The lowest blocks go away, if they are free.
    SkipFree:
    LD C,[HL]
    BIT 0,C
    JR NZ,TakenFound
    INC HL
    LD B,[HL]
    INC HL
    ADD HL,BC
    JR SkipFree
    TakenFound:
    LD [HeapStart],HL
    NextBlock:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    OR E
    JR Z,Done
    BIT 0,E
    JR NZ,Skip
    JoinNext:
    PUSH HL
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    POP HL
    BIT 0,C                             ; the next one is taken
    JR NZ,SetSize
    INC BC                              ; its size and its own two bytes
    INC BC
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    JR JoinNext
    SetSize:
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
    INC HL
    INC HL
    Skip:
    RES 0,E
    ADD HL,DE
    JR NextBlock
    Done:
    POP BC
    POP DE
    RET
.endproc
