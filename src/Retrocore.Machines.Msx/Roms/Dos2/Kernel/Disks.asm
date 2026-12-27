; retrocore: style=strict

;; Disks and their drivers: formatting, telling whether the disk in a drive was changed, and errors.

;; Gives the text that asks for the kind of a new disk.
;; In: HL = the address of the <DriveUnit>
;; Out: A = 0, or <DOSERR_IFORM> if the drive has no text, or another error, DE = the text's address in the driver's
;; ROM, 0 if there is no choice
;; Keeps: HL
.proc GetFormatChoices
    LD A,DRIVER_CHOICES
    CALL CallDriver
    RET NZ
    LD A,E
    OR D
    RET Z
    PUSH HL
    EX [SP],IX
    EX DE,HL
    LD A,[IX+DriveUnit::SLOT]
    CALL KernelBase::ReadSlot
    EX DE,HL
    EX [SP],IX
    POP HL
    OR A
    LD A,DOSERR_IFORM
    RET Z
    XOR A
    RET
.endproc

;; Formats a disk, and gives it a boot sector with a number and a program.
;; In: A = the choice from 1 to 9, $FF for a new boot sector alone or $FE for one that keeps its code, HL = the address
;; of the <DriveUnit>, IX = the address of memory for the driver in page 2, D = its segment, BC = its size
;; Out: A = 0 or the error, zero = set for 0
.proc FormatTheDisk
    BIT 7,A
    JR NZ,Formatted
    LD E,C
    LD C,D
    LD D,B
    LD B,A
    LD A,DRIVER_FORMAT
    CALL CallDriver
    RET NZ
    INC A                               ; with code
    Formatted:
    PUSH AF
    LD IX,DiskSector
    LD DE,0
    LD B,1
    LD A,[DataSegment]
    LD C,A
    LD A,DRIVER_READ
    CALL CallDriver
    POP BC
    RET NZ
    PUSH BC
    CALL CheckParameters                ; where is the FAT?
    LD DE,1
    JR NZ,ReadFat
    LD E,[IX+DiskHeader::RESERVED]
    LD D,[IX+DiskHeader::RESERVED+1]
    ReadFat:
    LD B,1
    LD A,[DataSegment]
    LD C,A
    LD A,DRIVER_READ
    CALL CallDriver
    POP BC
    RET NZ
    LD A,[IX+1]                         ; after the media descriptor a FAT has $FF two times
    AND [IX+2]
    INC A
    JR NZ,NoDosDisk
    LD A,[IX]
    CP MEDIA_LOWEST
    JR C,NoDosDisk
    LD C,A
    PUSH BC
    LD DE,0
    LD B,1
    LD A,[DataSegment]
    LD C,A
    LD A,DRIVER_READ
    CALL CallDriver
    POP BC
    RET NZ
    PUSH BC
    LD A,C
    CALL MakeParameters
    POP BC
    RET NZ
    BIT 0,B
    JR Z,WriteBoot
    PUSH HL
    CALL GetVolume
    JR Z,SetVolume                      ; the code is there already
    LD HL,VolumeBootCode
    LD DE,DiskSector + DiskHeader::CODE
    LD BC,VolumeBootCodeEnd - VolumeBootCode
    LDIR
    EX DE,HL
    LD DE,(VolumeBootCodeEnd - VolumeBootCode + DiskHeader::CODE - 256) & $FFFF
    Clear:
    LD [HL],B
    INC HL
    INC DE
    LD A,D
    OR E
    JR NZ,Clear

    ; The disk's number is random. The highest bits of its bytes are 0.
    SetVolume:
    LD HL,[RandomSource]
    LD A,[RandomSource+2]
    LD B,A
    XOR A
    SRL L
    RLA
    SRL H
    RLA
    SRL B
    RLA
    LD C,A
    LD [DiskSector + DiskHeader::VOLUME],HL
    LD [DiskSector + DiskHeader::VOLUME + 2],BC
    XOR A
    LD [DiskSector + DiskHeader::UNDELETE],A
    POP HL
    WriteBoot:
    LD DE,0
    LD B,1
    LD A,[DataSegment]
    LD C,A
    LD A,DRIVER_WRITE
    CALL CallDriver
    RET
    NoDosDisk:
    LD A,DOSERR_NDOS
    RET
.endproc

;; How a boot sector of MSX-DOS2 starts. Nothing uses it.
NewDiskHeader:
    .byte $EB, $FE, $90, "MSXDOS23"

;; The program of the boot sector, with the disk's number before it. It loads MSXDOS.SYS, so that a disk with MSX-DOS1
;; also starts.
;;
;; It does what <BootSector> does for MSX-DOS1.
VolumeBootCode:
.logicalorg BOOT_CODE

.proc VolumeBootSector
    JR Start
    .byte "VOL_ID"
    ; Whether deleted files can be brought back.
    .byte 0
    ; The disk's number, which <FormatTheDisk> sets.
    .res 4, $FF
    .res 5, $00
    Start:
    RET NC
    LD [DiskError + 1],DE
    LD [CheckBasic + 1],A
    LD [HL],<ErrorVector
    INC HL
    LD [HL],>ErrorVector
    Again:
    LD SP,BOOT_STACK
    LD DE,VolumeSystemFcb
    LD C,DOS_FOPEN
    CALL FunctionsJump
    INC A                               ; $FF if there is no such file
    JR Z,CheckBasic
    LD DE,PROGRAM
    LD C,DOS_SETDTA
    CALL FunctionsJump
    LD HL,1
    LD [VolumeSystemFcb + ControlBlock::RECORD_SIZE],HL
    LD HL,SYSTEM_BYTES
    LD DE,VolumeSystemFcb
    LD C,DOS_RDBLK
    CALL FunctionsJump
    JP PROGRAM
    ErrorVector:
    .word DiskError

    ; A disk error comes here with its code in C.
    DiskError:
    CALL 0                              ; the start's routine for the disk ROM in page 1
    LD A,C
    AND %11111110
    SUB 2                               ; the drive wasn't ready
    CheckBasic:
    OR 0                                ; 0 if Disk BASIC can start
    JP Z,StartBasic
    LD DE,VolumeErrorText
    LD C,DOS_STROUT
    CALL FunctionsJump
    LD C,DOS_DIRIN
    CALL FunctionsJump
    JR Again
.endproc

;; What <VolumeBootSector> shows before it waits for a key.
VolumeErrorText:
    .byte "Boot error", 13, 10
    .byte "Press any key for retry", 13, 10, "$"

;; The file control block for the system: the drive at hand, and the name.
VolumeSystemFcb:
    .byte 0, "MSXDOS  SYS"

.logicalorg VolumeBootCode + * - BOOT_CODE

VolumeBootCodeEnd:

;; Checks which disk is in a drive before the drive is used.
;;
;; If <DriveUnit::STATE> says that it may be another one than before, the disk is looked at.
;; In: C = the drive, 0 for the current one, B = <CHECK_ANY_DISK>, <CHECK_SAME_DISK> or <CHECK_NOTHING>, IX = the
;; address of the <FileInfo> or <OpenFile>, whose disk's number is wanted, or else set
;; Out: A = 0 or the error, HL = the address of the <DriveUnit>
;; Keeps: IX
.proc CheckDisk
    LD A,C
    CALL GetDrive
    LD [CheckedDrive],A
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    LD A,C
    RET Z
    PUSH DE
    DEC B
    JR NZ,AnyDisk
    Again:
    PUSH IX
    POP HL
    LD BC,FileInfo::VOLUME
    ADD HL,BC
    EX DE,HL
    POP HL
    CALL AgeDisks
    PUSH IX
    PUSH HL
    LD C,DriveUnit::STATE
    ADD HL,BC
    LD A,[HL]
    OR A
    JR Z,ReadIt
    LD C,DriveUnit::VOLUME - DriveUnit::STATE
    ADD HL,BC
    LD C,A
    PUSH DE
    CALL CompareVolumes
    POP DE
    JR Z,Known                          ; the unit has this disk
    LD A,[CheckedDrive]                 ; it has another one: write its buffers, though that disk should be in for it
    CALL FlushDrive
    ReadIt:
    POP HL
    CALL ReadDiskBootSector
    PUSH HL
    LD C,1                              ; the unit has another disk
    JR Compare
    Known:
    POP HL
    PUSH HL
    DEC C                               ; <DISK_UNSURE>
    JR Z,LookAgain
    DEC C                               ; <DISK_OLD>
    JR NZ,Same
    CALL AskDriver
    JR Z,Same
    LookAgain:
    CALL ReadDiskBootSector
    LD C,0
    Compare:
    CALL MarkChecked
    PUSH DE
    CALL GetVolume
    POP DE
    CALL CompareVolumes
    POP HL
    PUSH HL
    JR NZ,WrongDisk
    DEC C
    JR NZ,Same
    CALL SetUnit
    CALL ForgetUnit
    Same:
    JR Finish
    WrongDisk:
    LD A,DOSERR_WFILE
    LD DE,$FFFF
    CALL ReportSeriousError
    POP HL
    JR NZ,TakeDisk                      ; the user ignored it
    POP IX
    PUSH HL
    JR Again

    ; Any disk will do.
    AnyDisk:
    POP HL
    CALL FlushUnit
    CALL AgeDisks
    PUSH IX
    PUSH HL
    LD DE,DriveUnit::STATE
    ADD HL,DE
    LD A,[HL]
    POP HL
    DEC B
    JR Z,MarkIt
    OR A                                ; <DISK_UNKNOWN>
    JR Z,ReadAny
    DEC A                               ; <DISK_UNSURE>
    JR Z,ReadAny
    DEC A                               ; <DISK_OLD>
    JR NZ,CopyVolume
    CALL AskDriver
    JR C,ReadAny
    JR Z,CopyVolume
    ReadAny:
    CALL ReadDiskBootSector
    TakeDisk:
    CALL SetUnit
    CALL ForgetUnit
    MarkIt:
    CALL MarkChecked
    CopyVolume:
    POP DE
    PUSH DE
    PUSH HL
    LD BC,DriveUnit::VOLUME
    ADD HL,BC
    EX DE,HL
    LD C,FileInfo::VOLUME
    ADD HL,BC
    EX DE,HL
    LD C,4
    LDIR
    Finish:
    POP HL
    POP IX
    XOR A
    RET
.endproc

;; Calls a drive's driver to read or write, after checking that the disk is still the same. It is called as <CallDriver>
;; is. It returns what <CallDriver> does.
.proc CallDriverSafely
    CALL WaitForDisk
    CALL CallDriver
.endproc

;; Notes that the disk in a drive was just used.
;; In: HL = the address of the <DriveUnit>, A = the error
;; Out: zero = set for A = 0, carry = clear
;; Keeps: A, BC, DE, HL, IX
.proc MarkChecked
    PUSH HL
    CALL AgeDisks
    EX [SP],IX
    LD [IX+DriveUnit::STATE],DISK_CHECKED
    EX [SP],IX
    POP HL
    OR A
    RET
.endproc

;; Checks that a drive still has the disk that its <DriveUnit> has the parameters of, and asks for it if not.
;; In: HL = the address of the <DriveUnit>
;; Keeps: AF, BC, DE, HL
.proc WaitForDisk
    CALL AgeDisks
    PUSH AF
    PUSH DE
    PUSH HL
    LD DE,DriveUnit::STATE
    ADD HL,DE
    LD A,DISK_OLD
    CP [HL]
    POP HL
    JR C,Return
    PUSH BC
    CALL Z,AskDriver
    JR Z,Finish
    PUSH IX
    Look:
    CALL ReadDiskBootSector
    CALL IsSameDisk
    JR Z,Right
    LD A,DOSERR_WDISK
    LD DE,$FFFF
    CALL ReportSeriousError
    JR Look
    Right:
    POP IX
    Finish:
    POP BC
    Return:
    POP DE
    POP AF
    RET
.endproc

;; Asks a drive's driver whether the disk was changed.
;; In: HL = the address of the <DriveUnit>
;; Out: carry = set if the driver can't tell, zero = set if it is the same, or if the driver can't tell and the user
;;   turned the check off
;; Keeps: BC, DE, HL
.proc AskDriver
    PUSH BC
    PUSH DE
    LD A,DRIVER_CHANGED
    CALL CallDriver
    JR Z,HaveAnswer
    CP DOSERR_NRDY
    LD DE,$FFFF
    CALL Z,ReportSeriousError
    LD B,$FF
    HaveAnswer:
    DEC B                               ; 1 for the same disk
    JR Z,Finish
    INC B                               ; 0 if it isn't known
    JR NZ,Finish
    LD A,[DiskCheckOff]
    INC A                               ; then it counts as the same, if the user turned the check off
    SCF
    Finish:
    POP DE
    POP BC
    RET
.endproc

;; Tells whether a boot sector is of the disk that a <DriveUnit> has the parameters of.
;; In: HL = the address of the <DriveUnit>, IX = the address of the sector
;; Out: zero = set if it is
;; Keeps: HL, IX
.proc IsSameDisk
    PUSH HL
    CALL GetVolume
    EX DE,HL
    POP HL
    PUSH HL
    LD BC,DriveUnit::VOLUME
    ADD HL,BC
    CALL CompareVolumes
    JR NZ,Finish
    LD A,[HL]
    CP [IX+DiskHeader::MEDIA]
    Finish:
    POP HL
    RET
.endproc

;; Gives the number of a disk from its boot sector.
;; In: IX = the address of the sector
;; Out: HL = the address of the 4 bytes, zero = clear if the disk has no number, then they are $FF
;; Keeps: C, IX
.proc GetVolume
    PUSH IX
    POP HL
    LD DE,DiskHeader::VOLUME_MARK
    ADD HL,DE
    LD DE,VolumeMark
    LD B,6
    Compare:
    LD A,[DE]
    CP [HL]
    JR NZ,None
    INC HL
    INC DE
    DJNZ Compare
    INC HL                              ; after the byte for <DriveUnit::UNDELETE>
    XOR A
    RET
    None:
    LD HL,NoVolume
    XOR A
    DEC A
    RET
.endproc

;; What a disk with a number has in its boot sector. The 0 isn't compared.
VolumeMark:
    .byte "VOL_ID", 0

;; The number of a disk without one.
NoVolume:
    .byte $FF, $FF, $FF, $FF

;; Compares the numbers of two disks.
;; In: DE = the address of the one's 4 bytes, HL = the address of the other's
;; Out: zero = set if they are the same, then HL and DE = the addresses after them
;; Keeps: C
.proc CompareVolumes
    LD B,4
    Next:
    LD A,[DE]
    SUB [HL]
    RET NZ
    INC DE
    INC HL
    DJNZ Next
    RET
.endproc

;; Reads a disk's boot sector. For a disk without parameters in it they come from the driver, by the media descriptor.
;;
;; It goes on until a disk could be read, or the user stops the program.
;; In: HL = the address of the <DriveUnit>
;; Out: IX = <DiskSector>, the address of the sector
;; Keeps: BC, DE, HL
.proc ReadDiskBootSector
    PUSH BC
    PUSH DE
    LD IX,DiskSector
    Again:
    LD DE,0
    LD B,1
    LD A,[DataSegment]
    LD C,A
    LD A,DRIVER_READ
    CALL CallDriver
    JR NZ,Failed
    CALL CheckParameters
    JR Z,Good
    LD DE,1                             ; the first sector of the FAT
    LD B,1
    LD A,[DataSegment]
    LD C,A
    LD A,DRIVER_READ
    CALL CallDriver
    JR NZ,Failed
    LD A,[IX+1]
    AND [IX+2]
    INC A
    JR NZ,NoDosDisk
    LD A,[IX]
    CP MEDIA_LOWEST
    JR C,NoDosDisk
    CALL MakeParameters
    JR NZ,Failed
    LD [IX+DiskHeader::VOLUME_MARK],0   ; the bytes there aren't a number
    Good:
    POP DE
    POP BC
    RET
    NoDosDisk:
    LD A,DOSERR_NDOS
    Failed:
    LD DE,$FFFF
    CALL ReportSeriousError
    JR Again
.endproc

;; Tells whether the parameters in a boot sector are possible ones, and gives the driver the media descriptor.
;; In: IX = the address of the sector, HL = the address of the <DriveUnit>
;; Out: zero = set if they are and the driver knows the descriptor, else A = the driver's error or another value
;; Keeps: HL, IX
.proc CheckParameters
    PUSH IX
    EX [SP],HL
    LD DE,DiskHeader::SECTOR_SIZE
    ADD HL,DE
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    SUB SECTOR_SIZE >> 8
    OR D
    JR NZ,Impossible
    OR [HL]
    JR Z,Impossible
    NEG                                 ; only one bit may be set in the sectors of a cluster
    AND [HL]
    CP [HL]
    INC HL
    JR NZ,Impossible
    INC HL
    INC HL
    LD A,[HL]
    DEC A
    CP 7                                ; 1 to 7 FATs
    JR NC,Impossible
    LD DE,DiskHeader::FAT_SECTORS - DiskHeader::FAT_COUNT
    ADD HL,DE
    LD A,[HL]
    INC HL
    DEC A
    CP 12                               ; of 1 to 12 sectors
    JR NC,Impossible
    LD A,[HL]
    OR A
    POP HL
    LD B,[IX+DiskHeader::MEDIA]
    LD A,DRIVER_TABLE
    CALL Z,CallDriver
    RET
    Impossible:
    POP HL
    OR H
    RET
.endproc

;; Fills the parameters in a boot sector in from the driver's <DriveTable>.
;; In: A = the media descriptor, HL = the address of the <DriveUnit>, IX = the address of the sector
;; Out: A = 0 or the driver's error, zero = set for 0
;; Keeps: HL, IX
.proc MakeParameters
    LD B,A
    LD A,DRIVER_TABLE
    CALL CallDriver
    RET NZ
    PUSH HL
    LD DE,DriveUnit::TABLE
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    EX [SP],IX
    POP HL
    PUSH HL
    LD DE,DiskHeader::SECTOR_SIZE
    ADD HL,DE
    LD C,[IX+DriveTable::SECTOR_SIZE]
    LD B,[IX+DriveTable::SECTOR_SIZE+1]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD A,[IX+DriveTable::CLUSTER_MASK]
    INC A                               ; the mask is one less than the number
    LD [HL],A
    INC HL
    LD C,[IX+DriveTable::FIRST_FAT]
    LD B,[IX+DriveTable::FIRST_FAT+1]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD A,[IX+DriveTable::FAT_COUNT]
    LD [HL],A
    INC HL
    EX DE,HL
    LD L,[IX+DriveTable::FIRST_DATA]
    LD H,[IX+DriveTable::FIRST_DATA+1]
    PUSH HL
    LD C,[IX+DriveTable::FIRST_DIRECTORY]
    LD B,[IX+DriveTable::FIRST_DIRECTORY+1]
    OR A                                ; the sectors of the root directory
    SBC HL,BC
    LD B,[IX+DriveTable::ENTRY_SHIFT]
    Entries:
    ADD HL,HL
    DJNZ Entries
    DEC HL                              ; its entries: the last sector may have fewer
    LD L,[IX+DriveTable::ENTRY_COUNT]
    DEC L
    INC HL
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    LD L,[IX+DriveTable::CLUSTER_LIMIT]
    LD H,[IX+DriveTable::CLUSTER_LIMIT+1]
    DEC HL
    LD B,[IX+DriveTable::CLUSTER_SHIFT]
    .byte $0E                          ; `ld c`, which skips the next instruction
    Double:
    ADD HL,HL
    DJNZ Double
    POP BC                              ; the sectors before the clusters
    ADD HL,BC
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD A,[IX+DriveTable::MEDIA]         ; the media descriptor
    LD [HL],A
    INC HL
    LD A,[IX+DriveTable::FAT_SECTORS]   ; the sectors of a FAT
    LD [HL],A
    INC HL
    XOR A
    LD [HL],A
    POP IX
    POP HL
    RET
.endproc

;; Fills a <DriveUnit> in from the disk's boot sector, and the <DriveTable> for the driver and old programs.
;; In: HL = the address of the <DriveUnit>, IX = the address of the sector
;; Keeps: HL, IX
.proc SetUnit
    PUSH HL
    LD BC,DriveUnit::SECTOR_MASK
    ADD HL,BC
    LD A,[IX+DiskHeader::CLUSTER_SECTORS]
    DEC A
    LD [HL],A
    INC HL
    LD C,0
    Shift:
    INC C
    RRCA
    JR C,Shift
    LD [HL],C
    INC HL
    LD E,[IX+DiskHeader::RESERVED]
    LD [HL],E
    INC HL
    LD D,[IX+DiskHeader::RESERVED+1]
    LD [HL],D
    INC HL
    PUSH DE
    LD B,[IX+DiskHeader::FAT_COUNT]
    LD [HL],B
    INC HL
    LD E,[IX+DiskHeader::ROOT_ENTRIES]
    LD D,[IX+DiskHeader::ROOT_ENTRIES+1]
    LD A,E
    AND %00001111                       ; 16 entries fit into a sector
    LD [HL],A
    LD A,4
    Divide:
    SRL D
    RR E
    DEC A
    JR NZ,Divide
    CP [HL]
    INC HL
    LD [HL],E
    INC HL
    JR NC,HaveSectors                   ; no carry means that there is no part of a sector
    INC DE
    HaveSectors:
    LD A,[IX+DiskHeader::FAT_SECTORS]
    LD [HL],A
    INC HL
    EX [SP],HL
    PUSH DE

    ; The sectors of all FATs.
    LD E,A
    XOR A
    LD D,A
    AddFat:
    ADD A,E
    JR NC,NextFat
    INC D
    NextFat:
    DJNZ AddFat
    LD E,A
    ADD HL,DE
    EX DE,HL
    POP HL
    ADD HL,DE
    EX [SP],HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    PUSH HL
    LD L,[IX+DiskHeader::SECTORS]
    LD H,[IX+DiskHeader::SECTORS+1]
    OR A
    SBC HL,DE
    Divide2:
    DEC C
    JR Z,HaveClusters
    SRL H
    RR L
    JR Divide2
    HaveClusters:
    INC HL                              ; the last cluster is one more than their number
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    PUSH HL
    CALL GetVolume
    POP DE
    DEC HL                              ; <DriveUnit::UNDELETE> is before the number
    LD BC,5
    LDIR
    EX DE,HL
    LD A,[IX+DiskHeader::MEDIA]
    LD [HL],A

    ; The table for the driver.
    POP HL
    PUSH HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    INC HL
    LD [HL],A                           ; <DriveTable::MEDIA>
    INC HL
    LD [HL],0                           ; <DriveTable::SECTOR_SIZE>
    INC HL
    LD [HL],SECTOR_SIZE >> 8
    INC HL
    LD [HL],15                          ; <DriveTable::ENTRY_MASK>
    INC HL
    LD [HL],4                           ; <DriveTable::ENTRY_SHIFT>
    INC HL
    EX DE,HL
    LD BC,DriveUnit::SECTOR_MASK - DriveUnit::TABLE - 1
    ADD HL,BC
    LD BC,5                             ; <DriveTable::CLUSTER_MASK> to <DriveTable::FAT_COUNT>
    LDIR
    LD C,[HL]
    INC HL
    LD A,[HL]
    INC HL
    ADD A,A                             ; 16 entries in each sector
    ADD A,A
    ADD A,A
    ADD A,A
    OR C
    LD [DE],A
    INC DE
    PUSH HL
    INC HL
    INC HL
    INC HL
    LD BC,4                             ; <DriveTable::FIRST_DATA> and <DriveTable::CLUSTER_LIMIT>
    LDIR
    POP HL
    LD BC,3                             ; <DriveTable::FAT_SECTORS> and <DriveTable::FIRST_DIRECTORY>
    LDIR
    POP HL
.endproc

;; Notes that the current directory of a drive must be looked for, unless it is the root.
;; In: HL = the address of the <DriveUnit>
;; Out: A = 0
;; Keeps: BC, DE, HL
.proc ForgetDirectory
    PUSH HL
    PUSH BC
    LD BC,DriveUnit::DIRECTORY + 1
    ADD HL,BC
    POP BC
    XOR A
    BIT 7,[HL]
    JR NZ,Finish
    LD [HL],A
    DEC HL
    LD [HL],A
    Finish:
    POP HL
    RET
.endproc

;; Calls a function of a drive's driver.
;; In: A = <DRIVER_READ> to <DRIVER_FORMAT>, HL = the address of the <DriveUnit>, for reading and writing DE = the
;; sector, B = the number of sectors, IX = the address in page 2, C = its segment, for <DRIVER_TABLE> B = the media
;; descriptor, for <DRIVER_FORMAT> B = the choice, IX = the address of memory in page 2, C = its segment, DE = its size
;; Out: A = 0 or the error, zero = set for 0, carry = clear, for reading and writing B = the number of sectors done, for
;; <DRIVER_CHANGED> B = 1 for the same disk, $FF for another, 0 if it isn't known, for <DRIVER_CHOICES> DE = the address
;; of the text
;; Keeps: HL, IX, IY
.proc CallDriver
    CP DRIVER_FORMAT + 1
    JR NC,NoFunction
    PUSH IY
    PUSH HL
    PUSH HL
    EX [SP],IX
    POP HL
    PUSH HL
    EXX
    PUSH HL
    PUSH DE
    PUSH BC
    EX AF,AF'
    PUSH AF
    LD A,[IX+DriveUnit::LETTER]
    DEC A
    LD [DriverDrive],A
    LD A,[IX+DriveUnit::NUMBER]
    EX AF,AF'
    LD C,A
    CP 1
    LD A,$FF
    JR Z,HaveWrites
    INC A
    HaveWrites:
    LD [DriverWrites],A
    LD HL,DriverCalls
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,[ProgramSegments+2]            ; the program keeps its page 2, but for the functions with memory
    EX AF,AF'
    CALL CallHl
    EX AF,AF'
    POP AF
    EX AF,AF'
    EXX
    POP BC
    POP DE
    POP HL
    EXX
    POP IX
    POP HL
    POP IY
    OR A
    RET
    NoFunction:
    LD A,DOSERR_INTER
    OR A
    RET
.endproc

;; Calls a routine.
;; In: HL = its address
.proc CallHl
    JP [HL]
.endproc

;; The routines for <DRIVER_READ> to <DRIVER_FORMAT>.
DriverCalls:
    .word DriverRead, DriverWrite
    .word DriverChanged, DriverTableCall
    .word DriverChoices, FormatByDriver

;; Reads sectors for <CallDriver>.
.proc DriverRead
    OR A
    JR TransferByDriver
.endproc

;; Writes sectors for <CallDriver>.
.proc DriverWrite
    SCF
.endproc

;; Calls the driver's routine that reads and writes.
;; In: carry = set to write
.proc TransferByDriver
    EX AF,AF'
    LD HL,TRANSFER_ENTRY
    EXX
    LD A,C
    LD C,[IX+DriveUnit::MEDIA]
    PUSH BC
    CALL EnterDriver
    JR C,Failed
    POP BC
    XOR A
    RET
    Failed:
    EX AF,AF'
    POP AF
    SUB B                               ; the driver gives the sectors left
    LD B,A
    EX AF,AF'
    JR DriverError
.endproc

;; Asks for <CallDriver> whether the disk was changed.
.proc DriverChanged
    EX AF,AF'
    LD HL,CHANGED_ENTRY
    EXX
    LD B,0
    LD C,[IX+DriveUnit::MEDIA]
    LD L,[IX+DriveUnit::TABLE]
    LD H,[IX+DriveUnit::TABLE+1]
    CALL EnterDriver
    JR C,Failed
    XOR A
    RET
    Failed:
    LD B,0
    JR DriverError
.endproc

;; Lets the driver fill its <DriveTable> in, for <CallDriver>.
.proc DriverTableCall
    EX AF,AF'
    LD HL,TABLE_ENTRY
    EXX                                 ; B still has the media descriptor
    LD C,[IX+DriveUnit::MEDIA]
    LD L,[IX+DriveUnit::TABLE]
    LD H,[IX+DriveUnit::TABLE+1]
    CALL EnterDriver
    LD A,DOSERR_NCOMP
    RET C
    XOR A
    RET
.endproc

;; Gets the driver's text with the kinds of disks for <CallDriver>.
.proc DriverChoices
    EX AF,AF'
    LD HL,CHOICES_ENTRY
    EXX
    CALL EnterDriver
    EX DE,HL
    XOR A
    RET
.endproc

;; Formats a disk for <CallDriver>.
.proc FormatByDriver
    LD HL,FORMAT_ENTRY
    EXX
    PUSH DE
    LD D,A
    LD A,B
    EX AF,AF'
    LD A,C
    POP BC
    CALL EnterDriver
    JR C,FormatError
    XOR A
    RET
.endproc

;; Gives the kernel's code for an error of the driver's formatting.
;; In: A = the driver's code
;; Out: A = the kernel's
.proc FormatError
    LD HL,FormatErrors
    JR DriverError::Look
.endproc

;; Gives the kernel's code for an error of the driver.
;; In: A = the driver's code
;; Out: A = the kernel's
.proc DriverError
    LD HL,DriverErrors
    Look:
    RRCA                                ; the codes are even
    CP [HL]
    JR NC,Unknown
    INC HL
    LD E,A
    LD D,0
    ADD HL,DE
    LD A,[HL]
    RET
    Unknown:
    LD A,DOSERR_DISK
    RET
.endproc

;; The number of the driver's errors plus 1, and the kernel's codes for them.
DriverErrors:
    .byte 14
    .byte DOSERR_WPROT, DOSERR_NRDY, DOSERR_DATA, DOSERR_SEEK, DOSERR_RNF, DOSERR_WRERR, DOSERR_DISK, DOSERR_DISK
    .byte DOSERR_DISK, DOSERR_NDOS, DOSERR_NCOMP, DOSERR_UFORM, DOSERR_NOUPB

;; The same for formatting, where two of the codes mean something else, and the table is shorter.
FormatErrors:
    .byte 10
    .byte DOSERR_WPROT, DOSERR_NRDY, DOSERR_DATA, DOSERR_SEEK, DOSERR_RNF, DOSERR_WRERR, DOSERR_IPARM, DOSERR_NORAM
    .byte DOSERR_DISK

;; Calls a routine in a disk ROM. It returns what the routine does.
;; In: HL' = its address for the interface's first entry, IX = the address of the <DriveUnit>, A = the segment for page
;; 2, and the routine's registers, with AF for it in the other set
.proc EnterDriver
    CALL FlushScreen
    EXX
    LD E,[IX+DriveUnit::ENTRIES]        ; the jumps may start later in the ROM
    LD D,0
    ADD HL,DE
    LD B,[IX+DriveUnit::SLOT]
    CALL PutPage2
    PUSH BC
    POP IY
    PUSH HL
    POP IX
    EXX
    EX AF,AF'
    CALL CallDiskDriver
    EI
    EX AF,AF'
    LD A,[DataSegment]
    CALL PutPage2
    EX AF,AF'
    RET
.endproc

;; Lets all disks be looked at again before they are used.
;; Out: A = 0
.proc DoubtDisks
    LD B,8
    Next:
    LD A,B
    CALL GetDrive
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    JR Z,Skip
    LD HL,DriveUnit::STATE
    ADD HL,DE
    LD A,[HL]
    OR A
    JR Z,Skip
    LD [HL],DISK_UNSURE
    Skip:
    DJNZ Next
    XOR A
    RET
.endproc

;; Finds the <DriveUnit> of a drive, by its assignment.
;; In: A = the drive from 1, 0 for the current one
;; Out: A = the drive that it means, HL = the address of its entry in <DriveUnits>, zero = set with A = 0 if there is no
;; such drive, C = <DOSERR_IDRV>
;; Keeps: B, DE
.proc GetDrive
    PUSH DE
    OR A
    JR NZ,HaveDrive
    LD A,[CurrentDrive]
    HaveDrive:
    LD C,DOSERR_IDRV
    CP DRIVE_LIMIT
    JR C,Look
    XOR A
    Look:
    LD HL,DriveAssignments
    LD E,A
    LD D,0
    ADD HL,DE
    LD A,[HL]
    LD E,A
    LD D,0
    LD HL,DriveUnits
    ADD HL,DE
    ADD HL,DE
    POP DE
    OR A
    RET
.endproc

;; Counts the states of the disks down by the time since the last call.
;; Keeps: AF, BC, DE, HL, IX
.proc AgeDisks
    PUSH AF
    PUSH HL
    LD HL,[SectorBuffer]
    DEC HL                              ; has an old program changed what is on the disk?
    LD A,[HL]
    INC A
    JR NZ,Count
    LD [HL],0
    LD A,[DriverDrive]
    PUSH DE
    LD E,A
    LD D,0
    LD HL,DriveUnits + 2
    ADD HL,DE
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,DriveUnit::STATE
    ADD HL,DE
    POP DE
    LD A,[HL]
    OR A
    JR Z,Count
    LD [HL],DISK_UNSURE
    Count:
    LD HL,StateTicks
    DI                                  ; the interrupt counts it
    LD A,[HL]
    EI
    LD [HL],0
    OR A
    JR Z,Finish
    PUSH BC
    PUSH DE
    PUSH IX
    LD C,A
    LD HL,DriveUnits + 2
    LD B,8
    Next:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    OR E
    JR Z,Skip
    PUSH DE
    POP IX
    LD A,[IX+DriveUnit::STATE]
    SUB DISK_OLD
    JR C,Skip
    SUB C
    JR NC,Store
    XOR A
    Store:
    ADD A,DISK_OLD
    LD [IX+DriveUnit::STATE],A
    Skip:
    DJNZ Next
    POP IX
    POP DE
    POP BC
    Finish:
    POP HL
    POP AF
    RET
.endproc

;; Tells the user of a disk error that may be ignored. It is called as <AskAboutError> is. It returns what
;; <AskAboutError> does.
.proc ReportFileError
    OR A
    JR AskAboutError
.endproc

;; Tells the user of a disk error that shouldn't be ignored. It is called as <AskAboutError> is. It returns what
;; <AskAboutError> does.
.proc ReportSeriousError
    SCF
.endproc

;; Tells the user of a disk error, and asks what to do.
;;
;; If the answer is to stop the program, this doesn't return.
;; In: A = the error, DE = the sector or $FFFF, HL = the address of the <DriveUnit>, carry = set if the error shouldn't
;; be ignored
;; Out: zero = set to try again with A = 0, or clear to go on with A = 1
;; Keeps: BC, DE, HL, IX
.proc AskAboutError
    PUSH BC
    PUSH DE
    PUSH HL
    EXX
    PUSH HL
    PUSH DE
    PUSH BC
    EXX
    EX AF,AF'
    PUSH AF
    EX AF,AF'
    PUSH IX
    PUSH AF
    LD C,0
    JR NC,CheckWrite
    SET ERROR_SERIOUS_BIT,C
    CheckWrite:
    LD A,[DriverWrites]
    OR A
    JR Z,CheckSector
    SET ERROR_WRITE_BIT,C
    CheckSector:
    LD A,D
    AND E
    INC A
    JR Z,MarkUnit
    SET ERROR_SECTOR_BIT,C
    MarkUnit:
    PUSH HL
    PUSH BC
    LD BC,DriveUnit::LETTER
    ADD HL,BC
    POP BC
    LD B,[HL]
    INC HL
    LD A,[HL]
    OR A
    JR Z,Marked
    LD [HL],DISK_UNSURE
    Marked:
    POP HL
    POP AF
    CP DOSERR_STOP
    JR Z,StopWithError
    CP DOSERR_NOUPB
    JR Z,Again
    CP DOSERR_IFAT
    JR NZ,FindOld
    SET ERROR_STOP_BIT,C

    ; A' gets the error's code for a routine from the time of MSX-DOS1.
    FindOld:
    PUSH AF
    LD HL,OldErrors - 1
    Next:
    INC HL
    CP [HL]
    INC HL
    JR Z,HaveOld
    BIT 7,[HL]                          ; the table's end
    JR Z,Next
    HaveOld:
    LD A,[HL]
    ADD A,A
    BIT ERROR_WRITE_BIT,C
    JR Z,HaveDirection
    INC A
    HaveDirection:
    BIT ERROR_STOP_BIT,C
    JR Z,CallRoutine
    SET 7,A
    CallRoutine:
    EX AF,AF'
    POP AF
    LD H,[IY+Redirection-KernelState]   ; output goes to the screen meanwhile
    PUSH HL
    LD [IY+Redirection-KernelState],0
    PUSH AF
    PUSH IY
    LD HL,[DiskErrorRoutine]
    CALL CallOutside
    POP IY
    POP BC
    POP HL
    LD [IY+Redirection-KernelState],H
    DEC A                               ; 1 to stop, 2 to try again, 3 to ignore
    CP 3
    JR C,Finish
    XOR A                               ; anything else is to stop
    JR Finish
    Again:
    LD A,1
    Finish:
    POP IX
    EX AF,AF'
    POP AF
    EX AF,AF'
    EXX
    POP BC
    POP DE
    POP HL
    EXX
    POP HL
    OR A
    JR Z,Stop
    POP DE
    POP BC
    DEC A
    RET
    Stop:
    LD A,DOSERR_ABORT
    StopWithError:
    PUSH AF
    CALL ForgetUnit
    POP AF
.endproc

;; Ends the program.
;; In: A = the error
.proc AbortProgram
    LD HL,[EndRoutine]
.endproc

;; Calls a routine outside the kernel, with the program's segments in all pages.
;; In: HL = its address, and its registers but for HL and IY
.proc CallOutside
    PUSH HL
    LD HL,EnterKernel
    EX [SP],HL
    PUSH HL
    JP LeaveKernel
.endproc

;; Errors of the disk, each with its code from MSX-DOS1. Bit 7 is set in the code for all others.
OldErrors:
    .byte DOSERR_WPROT, 0
    .byte DOSERR_NRDY, 1
    .byte DOSERR_DATA, 2
    .byte DOSERR_SEEK, 3
    .byte DOSERR_RNF, 4
    .byte DOSERR_WRERR, 5
    .byte DOSERR_DISK, 6
    .byte DOSERR_DISK, 7
    .byte DOSERR_DISK, 8
    .byte DOSERR_NDOS, 9
    .byte DOSERR_NCOMP, 10
    .byte DOSERR_UFORM, 11
    .byte DOSERR_NOUPB, 12
    .byte 0, $80 | 6
