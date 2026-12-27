; retrocore: style=strict

;; Starting MSX-DOS2 from a disk.

;; Sets memory up for a program of MSX-DOS2, and starts the system from a disk. It returns if no disk has it.
;; In: A = the drive to try first, or 0, HL = the command line, with a 0 at its end
.proc StartDos2System
    LD B,A
    LD A,[CurrentDrive]
    PUSH AF
    PUSH BC
    PUSH HL
    LD HL,[WorkBottom]
    LD [DosBottom],HL
    DI
    LD A,[FirstSegments]
    CALL PutPage0
    LD A,[FirstSegments+1]
    CALL PutPage1
    LD A,[FirstSegments+2]
    CALL PutPage2
    LD A,[RamSlot3]
    LD H,$80
    CALL Bios::SelectSlot
    CALL SelectRamPage0

    ; Clear page 0's first 256 bytes, and put the jumps there.
    LD HL,0
    ClearNext:
    LD [HL],H
    INC L
    JR NZ,ClearNext
    LD HL,PageZeroJumps
    NextJump:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    OR E
    JR Z,CopyCode
    LD A,$C3                            ; `JP`
    LD [DE],A
    INC DE
    LDI
    LDI
    JR NextJump

    ; The code that changes a secondary slot must be in page 0. Take it from the kernel's.
    CopyCode:
    CALL GetPage2
    EX AF,AF'
    LD A,[KernelSegment]
    CALL PutPage2
    LD HL,KERNEL_WINDOW + KernelBank::KernelBase::ReadPrimary
    LD DE,KernelBank::KernelBase::ReadPrimary
    LD BC,SECONDARY_SLOT_CODE_BYTES
    LDIR
    EX AF,AF'
    CALL PutPage2
    EI
    POP HL
    LD DE,COMMAND_TAIL + 1
    LD B,$FF
    CopyCommand:
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    INC B
    OR A
    JR NZ,CopyCommand
    LD A,B
    LD [COMMAND_TAIL],A                 ; the command's length
    POP AF
    OR A
    CALL NZ,LoadDos2
    POP AF                              ; the current drive
    CALL LoadDos2
    RET
.endproc

;; The entries in page 0 that a program can call, with the jumps in RAM that they go to, and a 0.
PageZeroJumps:
    .word Bios::ReadSlot, ReadSlotJump
    .word Bios::WriteSlot, WriteSlotJump
    .word Bios::CallSlot, CallSlotJump
    .word Bios::SelectSlot, SelectSlotJump
    .word Bios::CallSlotInline, CallSlotInlineJump
    .word Bios::Interrupt, InterruptJump
    .word 0

;; Looks for a boot sector on the first drive of each interface, and puts its first 256 bytes at <BOOT_SECTOR>.
;; Out: F = Z if there is none, or else CurrentDrive = the drive, BOOT_SECTOR = the sector's first 256 bytes
.proc ReadBootSector
    LD HL,StartDiskErrorEntry
    LD [DiskErrorEntry],HL
    LD HL,StartBreakEntry
    LD [BreakEntry],HL
    LD DE,[SectorBuffer]
    LD C,DOS_SETDTA
    CALL CallForStart
    LD C,1
    LD DE,Interfaces
    NextInterface:
    PUSH BC
    PUSH DE
    LD L,C
    DEC L                               ; L is the drive, and H one sector
    LD H,1
    LD DE,0
    LD C,DOS_RDABS
    CALL CallForStart
    POP DE
    POP BC
    JR NZ,NotThis
    LD HL,[SectorBuffer]
    LD A,[HL]
    OR 2                                ; so $E9 passes too: a jump, long or short
    CP $EB                              ; `JR` of the 8088
    JR Z,Found
    NotThis:
    LD A,[DE]                           ; the next interface's first drive
    ADD A,C
    LD C,A
    INC DE
    INC DE
    LD A,[DE]
    AND A
    JR NZ,NextInterface
    RET
    Found:
    LD A,C
    LD [CurrentDrive],A
    LD HL,[SectorBuffer]
    LD DE,BOOT_SECTOR
    LD BC,256
    LDIR
    OR A                                ; not 0
    RET
.endproc

;; Loads the file of MSX-DOS2 and starts it. It returns if there is no such file, or if it can't be read.
;; In: A = the drive
.proc LoadDos2
    LD [CurrentDrive],A
    LD HL,StartDiskErrorEntry
    LD [DiskErrorEntry],HL
    LD HL,StartBreakEntry
    LD [BreakEntry],HL

    ; Take back all assignments of drives.
    LD B,0
    LD D,B
    LD C,DOS_ASSIGN
    CALL CallForStart
    LD DE,SystemName
    XOR A
    LD C,DOS_OPEN
    CALL CallForStart
    JR NZ,Failed
    LD DE,PROGRAM
    LD HL,SYSTEM_BYTES
    LD C,DOS_READ
    PUSH BC
    CALL CallForStart
    POP BC
    PUSH AF
    LD C,DOS_CLOSE
    CALL CallForStart
    POP AF
    JR NZ,Failed
    LD A,[CurrentDrive]
    LD [SystemDrive],A

    ; Make the switches between the ROM and RAM work.
    LD A,$C3                            ; `JP`
    LD [SelectDiskRom],A
    LD [SelectRam],A
    LD [CopyWithRam],A
    JP PROGRAM
    Failed:
    RET
.endproc

;; The system's file.
SystemName:
    .asciiz "\MSXDOS2.SYS"

;; Calls a function, and gives the disk's error in place of <DOSERR_ABORT>.
;; The results are the function's.
;; In: C = the function, with its parameters
.proc CallForStart
    CALL FunctionsJump
    CP DOSERR_ABORT
    JR NZ,HaveError
    LD A,B
    HaveError:
    OR A
    RET
.endproc

;; Has the function that met a disk error end with it. Its last instruction is the routine for a program's end.
;; Out: C = 2, to stop
.proc StopOnStartError
    LD C,2
    Return:
    RET
.endproc

;; The routine for disk errors during the start.
StartDiskErrorEntry:
    .word StopOnStartError

;; The routine for the end of a program during the start.
StartBreakEntry:
    .word StopOnStartError::Return
