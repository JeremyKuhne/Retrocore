; retrocore: style=strict

;; Functions for the drives, the RAM disk, the sector buffers, the environment and the system itself.

;; Gives the version of CP/M whose functions these follow. Function <DOS_CPMVER>.
;; Out: A = 0, HL = $0022 for version 2.2
.proc GetCpmVersion
    LD HL,$0022
    XOR A
    RET
.endproc

;; Writes the changed buffers out, and goes back to drive A and the first transfer address. Function <DOS_DSKRST>.
;; Out: A = 0, HL = 0
.proc ResetDisks
    LD B,$FF                            ; all drives
    LD D,0                              ; keep the buffers
    CALL WriteChangedBuffers
    LD A,1
    LD [CurrentDrive],A
    LD HL,$0080
    LD [TransferAddress],HL
    XOR A
    LD H,A
    LD L,A
    RET
.endproc

;; Makes a drive the current one. Function <DOS_SELDSK>.
;; In: E = the drive, from 0
;; Out: A = 0 or the error, L = the number of drives, H = 0
.proc SelectDrive
    INC E
    LD A,E
    LD C,DOSERR_IDRV
    CALL NZ,GetDrive
    JR Z,Finish
    LD A,[HL]
    INC HL
    OR [HL]
    JR Z,Finish
    LD A,E
    LD [CurrentDrive],A
    LD C,0
    Finish:
    LD HL,[DriveCount]
    LD H,0
    LD A,C
    RET
.endproc

;; Tells which drives there are. Function <DOS_LOGIN>.
;; Out: A = 0, HL = a bit for each drive, bit 0 for drive A
.proc GetDriveBits
    LD B,8                              ; drives
    LD HL,0
    NextDrive:
    ADD HL,HL
    PUSH HL
    LD A,B
    CALL GetDrive
    LD A,[HL]
    INC HL
    OR [HL]
    POP HL
    JR Z,Count
    INC HL
    Count:
    DJNZ NextDrive
    XOR A
    RET
.endproc

;; Gives the current drive. Function <DOS_CURDRV>.
;; Out: A = 0, L = the drive, from 0, H = 0
.proc GetCurrentDrive
    LD A,[CurrentDrive]
    DEC A
    LD L,A
    XOR A
    LD H,A
    RET
.endproc

;; Sets the address for transfers with file control blocks. Function <DOS_SETDTA>.
;; In: DE = the address
;; Out: A = 0, HL = 0
.proc SetTransferAddress
    LD [TransferAddress],DE
    XOR A
    LD H,A
    LD L,A
    RET
.endproc

;; Counts a disk's free clusters. Function <DOS_ALLOC>.
;; In: E = the drive, 0 for the current one
;; Out: A = 0, C = the sectors in a cluster, DE = the number of clusters, HL = the number of free ones, IX = the address
;; of the driver's parameters, IY = the address of a copy of the FAT's first sector, or on an error A = its code and C =
;; $FF
.proc CountFreeClusters
    LD C,E
    LD B,CHECK_ANY_DISK
    LD IX,OwnFileInfo
    CALL CheckDisk
    OR A
    LD C,DOSERR_NCOMP
    RET NZ
    PUSH HL
    POP IX
    LD E,[IX+DriveUnit::LAST_CLUSTER]
    LD D,[IX+DriveUnit::LAST_CLUSTER+1]
    PUSH DE
    LD DE,2                             ; the first cluster
    LD B,D
    LD C,D
    NextCluster:
    PUSH DE
    CALL ReadFatEntry
    LD A,D
    OR E                                ; 0 for a free one
    JR NZ,Count
    INC BC
    Count:
    POP DE
    EX [SP],HL
    SBC HL,DE
    ADD HL,DE
    EX [SP],HL
    INC DE
    JR NZ,NextCluster
    PUSH BC
    LD E,[IX+DriveUnit::FIRST_FAT]
    LD D,[IX+DriveUnit::FIRST_FAT+1]
    CALL GetFatSector
    LD DE,Buffer::DATA
    ADD HL,DE
    LD DE,[SectorBuffer]
    PUSH DE
    LD BC,512
    LDIR
    POP IY
    POP HL
    POP DE
    DEC DE
    NOP
    LD C,[IX+DriveUnit::TABLE]
    LD B,[IX+DriveUnit::TABLE+1]
    PUSH BC
    LD C,[IX+DriveUnit::SECTOR_MASK]
    INC C
    POP IX
    XOR A
    RET
.endproc

;; Has writes checked, or not. Function <DOS_VERIFY>.
;; In: E = 0 for no checks
;; Out: A = 0, HL = 0
.proc SetVerify
    LD A,E
    LD [VerifyWrites],A
    XOR A
    LD H,A
    LD L,A
    RET
.endproc

;; Gives a disk's parameters. Function <DOS_DPARM>.
;; In: DE = the address for 32 bytes, L = the drive, 0 for the current one
;; Out: A = 0 or the error
;; Keeps: DE
.proc FillParameters
    LD IX,OwnFileInfo
    LD B,CHECK_ANY_DISK
    LD C,L
    PUSH DE
    CALL CheckDisk
    POP DE
    OR A
    RET NZ
    PUSH HL
    POP IX
    PUSH DE
    LD BC,DriveUnit::LETTER
    ADD HL,BC
    LDI
    LD BC,512                           ; the sector's size
    LD A,C
    LD [DE],A
    INC DE
    LD A,B
    LD [DE],A
    INC DE
    INC HL
    LD A,[HL]
    INC HL
    INC A                               ; the sectors in a cluster
    LD [DE],A
    INC DE
    INC HL
    LDI                                 ; the first FAT
    LDI
    LDI                                 ; the number of FATs
    LD A,[HL]                           ; the root directory's entries: those of its last sector, and 16 for each other
    INC HL
    PUSH HL
    LD L,[HL]
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD A,L
    LD [DE],A
    INC DE
    LD A,H
    LD [DE],A
    INC DE
    POP HL
    INC HL
    INC DE                              ; leave two bytes for the disk's size
    INC DE
    PUSH DE
    INC DE                              ; and one for its media descriptor
    LD BC,12                            ; from the sectors of a FAT to the disk's number
    LDIR
    PUSH DE
    EX DE,HL
    LD BC,-7 & $FFFF
    ADD HL,BC
    INC [HL]                            ; the last cluster's number, plus 1
    JR NZ,ClearEnd
    INC HL
    INC [HL]
    ClearEnd:
    EX DE,HL
    POP DE
    LD B,8
    XOR A
    Clear:
    LD [DE],A
    INC DE
    DJNZ Clear
    POP DE
    LDI                                 ; the media descriptor

    ; The disk's size is the sectors of its clusters and those before them.
    LD L,[IX+DriveUnit::LAST_CLUSTER]
    LD H,[IX+DriveUnit::LAST_CLUSTER+1]
    DEC HL
    LD B,[IX+DriveUnit::SECTOR_SHIFT]
    JR Count
    Double:
    ADD HL,HL
    Count:
    DJNZ Double
    LD C,[IX+DriveUnit::FIRST_DATA]
    LD B,[IX+DriveUnit::FIRST_DATA+1]
    ADD HL,BC
    EX DE,HL
    DEC HL
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
    POP DE
    XOR A
    RET
.endproc

;; Gives the address for transfers with file control blocks. Function <DOS_GETDTA>.
;; Out: DE = the address, A = 0
.proc GetTransferAddress
    LD DE,[TransferAddress]
    XOR A
    RET
.endproc

;; Tells whether writes are checked. Function <DOS_GETVFY>.
;; Out: B = 0 for no checks, else $FF, A = 0
.proc GetVerify
    LD A,[VerifyWrites]
    OR A
    JR Z,HaveIt
    LD A,DOSERR_NCOMP
    HaveIt:
    LD B,A
    XOR A
    RET
.endproc

;; Writes the changed buffers of a drive to the disk. Function <DOS_FLUSH>.
;; In: B = the drive, 0 for the current one, $FF for all, D = 0 to keep the buffers' sectors, else to forget them
;; Out: A = 0 or the error
.proc WriteChangedBuffers
    LD A,B
    CP $FF
    JR Z,HaveDrive
    CALL GetDrive
    LD B,A
    LD A,C
    RET Z
    HaveDrive:
    LD A,B
    CALL FlushDrive
    LD A,D
    OR A
    RET Z
    LD A,B
    CALL ForgetDrive
    CALL DoubtDisks
    XOR A
    RET
.endproc

;; Ends the program. Function <DOS_TERM0>.
.proc TerminateZero
    LD B,0
.endproc

;; Ends the program with an error code. Function <DOS_TERM>.
;; In: B = the code
.proc Terminate
    LD A,B
    LD B,0                              ; there is no second code
    CALL AbortProgram
    Forever:
    JR Forever
.endproc

;; Gives the code of the last error. Function <DOS_ERROR>.
;; Out: B = the code, A = 0
.proc GetLastError
    LD B,[IY+LastError-KernelState]
    XOR A
    RET
.endproc

;; Gives the text of an error code. Function <DOS_EXPLAIN>.
;;
;; The texts are in the ROM's second bank. For a code without one it gives one that ends with the number.
;; In: B = the code, DE = the address for up to 64 bytes
;; Out: B = 0 if there was a text, else the code, A = 0
;; Keeps: DE
.proc GiveErrorText
    LD A,B
    PUSH DE
    PUSH IY
    LD IY,[DriveCount]                  ; its high byte is <DiskRomSlot>
    LD IX,[ErrorTextRoutine]
    CALL KernelBase::CallSlot
    EI
    POP IY
    LD B,A
    OR A
    DEC HL
    CALL NZ,WriteNumber
    XOR A
    LD [HL],A
    POP DE
    RET
.endproc

;; Writes a number with as many digits as it needs.
;; In: A = the number, HL = the address
;; Out: HL = the address after it
.proc WriteNumber
    LD C,DOSERR_NCOMP
    CountTens:
    INC C
    SUB $0A
    JR NC,CountTens
    ADD A,'0' + 10
    PUSH AF
    LD A,C
    OR A
    CALL NZ,WriteNumber                 ; the digits before
    POP AF
    LD [HL],A
    INC HL
    RET
.endproc

;; Formats a disk, or gives the text to choose the format from. Function <DOS_FORMAT>.
;; In: A = 0 for the text, the choice from 1 to 9, $FF for a new boot sector alone, or $FE for one that keeps its code,
;; so that only the disk's parameters are set, B = the drive, 0 for the current one, HL = the address of memory to
;; format in, DE = its size
;; Out: A = 0 or the error, B = the slot of the text, HL = its address
.proc Format
    EX AF,AF'
    PUSH HL
    POP IX
    LD A,B
    CALL GetDrive
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    LD A,C
    RET Z                               ; no such drive
    EX AF,AF'
    OR A
    JR NZ,FormatIt
    CALL GetFormatChoices
    PUSH HL
    POP IX
    LD B,[IX]
    EX DE,HL
    OR A
    RET
    FormatIt:
    EX AF,AF'
    CALL FlushUnit
    CALL ForgetUnit
    PUSH HL

    ; The driver gets the memory in page 2, so what lies in one page must do: the first piece that is as large as
    ; the rest is taken.
    NextPiece:
    PUSH DE
    PUSH IX
    POP DE
    XOR A                               ; the program's
    CALL GetSegment
    LD HL,$4000
    OR A
    SBC HL,DE
    EX [SP],HL
    POP BC
    SBC HL,BC
    JR C,LastPiece
    SBC HL,BC
    JR C,HavePiece
    ADD HL,BC
    EX DE,HL
    ADD IX,BC
    JR NextPiece
    LastPiece:
    ADD HL,BC
    LD B,H
    LD C,L
    HavePiece:
    SET 7,D                             ; in page 2
    PUSH DE
    POP IX
    LD D,A
    EX AF,AF'
    POP HL
    CALL FormatTheDisk
    LD BC,DriveUnit::STATE
    ADD HL,BC
    LD [HL],0
    RET
.endproc

;; Makes the RAM disk, removes it or tells its size. Function <DOS_RAMD>.
;; In: B = 0 to remove it, $FF to tell its size, else the largest number of segments
;; Out: A = 0 or the error, B = the number of its segments
.proc RamDisk
    PUSH BC
    LD B,8                              ; drive H means itself
    LD D,B
    CALL AssignDrive
    POP BC
    INC B
    JP Z,GiveSize
    DEC B
    JP Z,Remove
    LD HL,[RamDiskEntry]
    LD A,H
    OR L
    LD C,DOSERR_RAMDX
    JP NZ,Finish
    CALL ClearRamDisk
    LD DE,RamDiskSegments + 2
    LD HL,RamDiskSegments

    ; Take segments of 16K as long as there are any.
    NextSegment:
    EXX
    LD A,1                              ; a segment for the system
    LD B,%00110000                      ; from any slot, the one with the kernel last
    CALL TakeSystemSegment
    JR C,HaveSegments
    PUSH BC
    EXX
    INC [HL]
    LD [DE],A
    INC DE
    POP AF
    LD [DE],A
    INC DE
    DJNZ NextSegment
    HaveSegments:
    LD A,[RamDiskSegments]
    OR A
    LD A,C
    LD C,DOSERR_NORAM
    JP Z,Finish
    LD HL,[RamDiskUnit]
    LD [RamDiskEntry],HL
    LD A,8
    PUSH HL
    POP IX
    LD [IX+DriveUnit::LETTER],A
    LD [IX+DriveUnit::STATE],0
    LD [IX+DriveUnit::DIRECTORY+1],$FF
    LD C,A
    LD IX,OwnFileInfo
    LD B,CHECK_ANY_DISK
    CALL CheckDisk
    LD A,MEDIA_RAM_DISK
    CALL ClearFat
    LD DE,0
    CALL ClearCluster                   ; the root directory
    CALL FlushUnit
    JR GiveSize
    Remove:
    LD HL,[RamDiskEntry]
    LD A,H
    OR L
    JR Z,GiveSize
    LD A,8
    CALL ForgetDrive
    LD HL,0
    LD [RamDiskEntry],HL
    XOR A
    LD [RamDiskSegments],A
    LD HL,RamDiskSegments + 2
    GiveNext:
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,B
    OR A
    JR Z,GiveSize
    PUSH HL
    LD A,C
    CALL GiveSegment
    POP HL
    JR GiveNext
    GiveSize:
    LD C,0
    Finish:
    LD A,[RamDiskSegments]
    LD B,A
    LD A,C
    RET
.endproc

;; Clears the boot sector, FAT and directory of the RAM disk, and its list of segments.
;; Out: A = 0
.proc ClearRamDisk
    LD HL,RamDiskSystem
    LD DE,1024
    Clear:
    LD [HL],0
    INC HL
    DEC DE
    LD A,D
    OR E
    JR NZ,Clear
    RET
.endproc

;; Sets the number of sector buffers. Function <DOS_BUFFER>.
;; In: B = the number, or below 2 to tell only
;; Out: B = the number, A = 0
.proc SetBufferCount
    LD A,B
    CP 2
    JR C,Tell
    Again:
    LD A,B
    CP [IY+BufferCount-KernelState]
    JR Z,Tell
    JR NC,AddOne

    ; Too many: give the first one back.
    LD HL,[Buffers]
    CALL WriteDiskBuffer
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    LD [Buffers],DE
    CALL GiveMemory
    LD HL,0
    LD [CurrentBuffer],HL
    LD HL,BufferCount
    DEC [HL]
    JR Again
    AddOne:
    LD HL,.sizeof(Buffer)
    CALL TakeHeapMemory
    JR NZ,Tell
    LD DE,[Buffers]
    LD [Buffers],HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,BufferCount
    INC [HL]
    JR Again
    Tell:
    LD B,[IY+BufferCount-KernelState]
    XOR A
    RET
.endproc

;; Has a drive's letter mean another drive. Function <DOS_ASSIGN>.
;; In: B = the drive, or 0 to have all mean themselves again, D = the drive that it should mean, 0 for itself, $FF to
;; tell only
;; Out: D = the drive that it means, A = 0 or the error
.proc AssignDrive
    LD HL,DriveAssignments
    LD A,B
    OR A
    JR Z,ResetAll
    CP 9
    LD A,DOSERR_IDRV
    RET NC
    LD C,B
    LD B,0
    ADD HL,BC
    LD A,D
    INC A
    JR Z,Tell
    DEC A
    JR Z,Set
    CP 9
    LD A,DOSERR_IDRV
    RET NC
    LD C,D
    Set:
    LD [HL],C
    Tell:
    LD D,[HL]
    XOR A
    RET
    ResetAll:
    LD [HL],A
    INC HL
    INC A
    CP 9
    JR NZ,ResetAll
    XOR A
    LD D,A
    RET
.endproc

;; Has disks checked by their boot sectors, or not, or tells which. Function <DOS_DSKCHK>.
;; In: A = 0 to tell, 1 to set, B = 0 for checks, else for none
;; Out: B = 0 for checks, $FF for none, A = 0
.proc SetDiskCheck
    OR A
    JR Z,Tell
    LD A,B
    OR A
    JR Z,Set
    LD A,DOSERR_NCOMP
    Set:
    LD [DiskCheckOff],A
    Tell:
    LD A,[DiskCheckOff]
    LD B,A
    XOR A
    RET
.endproc

;; Gives the kernel's version. Function <DOS_DOSVER>.
;;
;; The program gets it with the version of MSXDOS2.SYS in DE, which the kernel doesn't know.
;; Out: BC = $0230 for version 2.30, DE = 0, HL = 0, A = 0
.proc GetVersion
    LD B,2
    LD C,$30
    XOR A
    LD H,A
    LD L,A
    LD D,A
    LD E,A
    RET
.endproc

;; Tells whether standard input and output are redirected, or sets it for a program that changes them for a while.
;; Function <DOS_REDIR>.
;; In: A = 0 to tell, 1 to set, B = the new <Redirection>
;; Out: B = the old one, A = 0
.proc Redirect
    LD C,[IY+Redirection-KernelState]
    OR A
    JR Z,Tell
    LD [IY+Redirection-KernelState],B
    Tell:
    LD B,C
    XOR A
    RET
.endproc

;; Gives an environment item. Function <DOS_GENV>.
;; In: HL = the address of the name, DE = the address for the value, B = its size
;; Out: A = 0 or the error
.proc GetItem
    XOR A
.endproc

;; Gives an environment item to a program or to the kernel itself.
;; In: A = <OwnText>, HL = the address of the name, DE = the address for the value, B = its size
;; Out: A = 0 or the error, DE = the address for the value
.proc GetItemFrom
    LD [OwnText],A
    XOR A
    PUSH BC
    CALL CheckText
    POP BC
    RET NZ
    PUSH DE
    PUSH BC
    LD DE,EnvironmentItems
    CALL FindItem
    LD DE,EmptyText                     ; there is no such item
    JR NC,HaveValue
    LD D,B
    LD E,C
    HaveValue:
    POP BC
    POP HL
    CALL CopyTextOut
    EX DE,HL
    RET
.endproc

;; Sets an environment item, or removes it if the value is empty. Function <DOS_SENV>.
;; In: HL = the address of the name, DE = the address of the value
;; Out: A = 0 or the error
.proc SetItem
    XOR A
    LD [OwnText],A
    XOR A                               ; a name
    CALL CheckText
    RET NZ
    LD A,B
    OR A
    RET Z
    EX AF,AF'
    EX DE,HL
    LD A,DOSERR_NCOMP                   ; a value
    CALL CheckText
    RET NZ
    LD A,B
    OR A
    JR Z,Remove
    EX AF,AF'
    ADD A,B                             ; the length of both
    LD C,A
    LD A,0
    ADC A,A
    LD B,A
    PUSH HL
    LD HL,4                             ; two for the link, and the 0 after each text
    ADD HL,BC
    CALL TakeHeapMemory
    POP BC
    RET NZ

    ; Put the item in front of the others, and then remove an older one with the name.
    PUSH BC
    LD BC,[EnvironmentItems]
    LD [EnvironmentItems],HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    EX DE,HL
    XOR A
    CALL CopyTextIn
    EX [SP],HL
    LD A,DOSERR_NCOMP
    CALL CopyTextIn
    POP HL
    LD DE,[EnvironmentItems]
    JR RemoveOld
    Remove:
    EX DE,HL
    LD DE,EnvironmentItems
    RemoveOld:
    CALL FindItem
    LD HL,EnvironmentItems
    CALL C,DropFromList
    XOR A
    RET
.endproc

;; Gives the name of an environment item. Function <DOS_FENV>.
;; In: DE = the item's number, from 1, HL = the address for the name, B = its size
;; Out: A = 0 or the error, an empty name when there are fewer items
.proc FindItemName
    XOR A
    LD [OwnText],A
    PUSH HL
    PUSH BC
    LD B,D
    LD C,E
    LD HL,[EnvironmentItems]
    Next:
    LD A,H
    OR L
    LD DE,EmptyText
    JR Z,Found
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    DEC BC
    LD A,B
    OR C
    JR NZ,Next
    Found:
    POP BC
    POP HL
    JP CopyTextOut
.endproc

;; An empty text.
EmptyText:
    .byte 0, 0

;; Gives the memory of all environment items back. Nothing calls it.
.proc RemoveAllItems
    LD HL,[EnvironmentItems]
    Loop:
    LD A,H
    OR L
    RET Z
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    CALL GiveMemory
    EX DE,HL
    LD [EnvironmentItems],HL
    JR Loop
.endproc

;; Looks for an environment item.
;; In: DE = the address of the link to start from, HL = the address of the name
;; Out: carry = set if it is found, with BC = the address of its value and HL = that of the item
.proc FindItem
    EX DE,HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    EX DE,HL
    RET Z
    PUSH DE
    PUSH HL
    INC DE                              ; the item's name follows its link
    INC DE
    CALL CompareName
    LD B,D
    LD C,E
    POP HL
    POP DE
    JR NZ,FindItem
    SCF
    RET
.endproc

;; Checks a name or value for the environment, and counts it.
;; In: HL = the address of the text, A = 0 for a name, $FF for a value
;; Out: A = 0, B = the number of characters, or on an error A = its code
;; Keeps: HL
.proc CheckText
    PUSH HL
    AND 1
    LD C,A
    LD B,$FF
    Next:
    CALL ReadText
    INC HL
    CALL Capitalize
    JR Z,End                            ; the end
    BIT 0,C                             ; a value may have any character
    JR NZ,Count
    BIT 4,C                             ; a character that names can't have
    LD A,DOSERR_IENV
    JR NZ,Finish
    Count:
    DJNZ Next
    LD A,DOSERR_ELONG
    JR Finish
    End:
    DEC A
    SUB B
    LD B,A
    XOR A
    Finish:
    POP HL
    OR A
    RET
.endproc

;; Copies a text for the program.
;; In: DE = the address of the text, HL = the address for it, B = the size there
;; Out: A = 0, or <DOSERR_ELONG> when it is cut off
;; Keeps: DE, HL
.proc CopyTextOut
    PUSH HL
    PUSH DE
    Next:
    LD A,B
    DEC B
    OR A
    LD A,DOSERR_ELONG
    JR Z,Done
    LD A,[DE]
    CALL WriteText
    INC HL
    LD A,[DE]
    INC DE
    OR A
    JR NZ,Next
    Done:
    POP DE
    POP HL
    OR A
    RET
.endproc

;; Copies a name or a value from the program, a name in capital letters.
;; In: HL = the address of the text, DE = the address for it, A = 0 for a name, $FF for a value
;; Out: DE = the address after it
;; Keeps: HL
.proc CopyTextIn
    PUSH HL
    AND 1
    LD C,A
    Next:
    CALL ReadText
    INC HL
    CALL Capitalize
    LD [DE],A
    INC DE
    OR A
    JR NZ,Next
    POP HL
    RET
.endproc

;; Compares a program's name, in capital letters, with an item's.
;; In: HL = the address of the name, DE = the address of the item's
;; Out: zero = set if they are the same, with DE = the address after the item's name
.proc CompareName
    LD C,0
    Next:
    CALL ReadText
    INC HL
.endproc

;; Compares a character with the next one of an item's name.
.proc CompareCharacter
    CALL Capitalize
    LD B,A
    LD A,[DE]
    INC DE
    CP B
    RET NZ
    OR A
    JR NZ,CompareName::Next
    RET
.endproc

;; Reads a byte of a text for the environment.
;; In: HL = its address in the program's memory, or in the kernel's if <OwnText> is set
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadText
    PUSH HL
    EX DE,HL
    LD A,[OwnText]
    CALL GetSegment
    EX DE,HL
    CALL ReadSegment
    EI
    POP HL
    RET
.endproc

;; Writes a byte of a text from the environment.
;; In: A = the byte, HL = its address in the program's memory, or in the kernel's if <OwnText> is set
;; Keeps: BC, DE, HL
.proc WriteText
    PUSH HL
    PUSH DE
    LD E,A
    EX DE,HL
    LD A,[OwnText]
    CALL GetSegment
    EX DE,HL
    CALL WriteSegment
    EI
    POP DE
    POP HL
    RET
.endproc
