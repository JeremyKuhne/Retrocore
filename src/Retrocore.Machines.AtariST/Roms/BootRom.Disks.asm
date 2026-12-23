; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE DISKS
;;
;; The BIOS's disk calls and the search for a disk to start from. This part was compiled from C: the arguments are on
;; the stack, and the last one of each call goes to a word that the routine keeps free for it. A drive's number from 2
;; on goes to the vectors that a hard disk's driver sets. BootRom.asm describes the program as a whole.

;; Looks for the floppy drives, and clears what is known of them.
;; Out: _nflops = the number of drives; _drvbits = drives A and B, if there is one
.proc FindDrives
    link a6,#-16
    jsr [InitializeDrives]
    clr.w d0
    move.w d0,[_nflops]
    move.w d0,[SharedDrive]
    move.w d0,[FindDrivesFrame::DRIVE,a6]
    bra.w DriveTest

    ; The drive's state is cleared, and then written again by <ResetDrive>.
    NextDrive:
    clr.w [FindDrivesFrame::WORD,a6]
    bra StateTest
    ClearWord:
    move.w [FindDrivesFrame::DRIVE,a6],d0
    muls #BPB_BYTES,d0
    move.w [FindDrivesFrame::WORD,a6],d1
    asl.w #1,d1
    ext.l d1
    add.l d1,d0
    add.l #DriveBpbs,d0
    movea.l d0,a0
    clr.w [Bpb::STATE,a0]
    addq.w #1,[FindDrivesFrame::WORD,a6]
    StateTest:
    cmpi.w #STATE_WORDS,[FindDrivesFrame::WORD,a6]
    blt ClearWord
    movea.l #DiskChanged,a0
    movea.w [FindDrivesFrame::DRIVE,a6],a1
    adda.l a1,a0
    clr.b [a0]

    ; The arguments that a call of `Floprd` would have, but for the last, the number of sectors.
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w [FindDrivesFrame::DRIVE,a6],-[a7]
    move.w [FindDrivesFrame::DRIVE,a6],d0
    muls #BPB_BYTES,d0
    add.l #DriveBpbs,d0
    move.l d0,-[a7]
    addi.l #Bpb::STATE,[a7]
    clr.l -[a7]
    jsr [ResetDrive]
    adda.l #14,a7

    ; A drive that finds its track 0 is there.
    move.w d0,-[a7]
    movea.w [FindDrivesFrame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l #DriveErrors,a0
    move.w [a7]+,[a0]
    bne DriveDone
    addq.w #1,[_nflops]
    ori.l #DRIVES_A_AND_B,[_drvbits]
    DriveDone:
    addq.w #1,[FindDrivesFrame::DRIVE,a6]
    DriveTest:
    cmpi.w #FLOPPY_DRIVES,[FindDrivesFrame::DRIVE,a6]
    blt.w NextDrive
    unlk a6
    rts
.endproc

;; The XBIOS call 11, which gives the address of a floppy drive's <DriveState>, for `Floprd`. For another drive it is
;; the answer of the routine that <swv_vec> has.
;; In: A7 = the stack, which after the return address has the drive, a word
;; Out: D0 = the address
.proc GetDriveState
    link a6,#-4
    cmpi.w #FLOPPY_DRIVES,[DriveFrame::DRIVE,a6]
    bge OtherDrive
    move.w [DriveFrame::DRIVE,a6],d0
    muls #BPB_BYTES,d0
    add.l #DriveBpbs,d0
    add.l #Bpb::STATE,d0
    bra Done
    OtherDrive:
    move.w [DriveFrame::DRIVE,a6],[a7]
    jsr [CallSwitchVector]
    Done:
    unlk a6
    rts
.endproc

;; The BIOS call `Getbpb`, which reads a disk's first sector and works out the disk's parameters from it.
;; In: A7 = the stack, which after the return address has the drive, a word
;; Out: D0 = the address of the drive's <Bpb>, or 0 if the disk can't be read or has none
.proc GetParameters
    link a6,#-12
    movem.l d5-d7/a4-a5,-[a7]
    cmpi.w #FLOPPY_DRIVES,[DriveFrame::DRIVE,a6]
    blt IsFloppy
    move.w [DriveFrame::DRIVE,a6],[a7]
    jsr [CallParameters]
    bra.w Done
    IsFloppy:
    move.w [DriveFrame::DRIVE,a6],d0
    muls #BPB_BYTES,d0
    movea.l d0,a5
    adda.l #DriveBpbs,a5
    movea.l a5,a4

    ; The disk's first sector: side 0, track 0, sector 1.
    Read:
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w [DriveFrame::DRIVE,a6],-[a7]
    move.l a4,-[a7]
    addi.l #Bpb::STATE,[a7]
    move.l #SectorBuffer,-[a7]
    jsr [ReadFloppy]
    adda.l #16,a7
    ext.l d0
    move.l d0,[DriveFrame::RESULT,a6]
    tst.l [DriveFrame::RESULT,a6]
    bge HasResult
    ; The handler could ask for another try with <RETRY>, but its answer is cut to a word here, so that never happens.
    move.w [DriveFrame::DRIVE,a6],[a7]
    move.l [DriveFrame::RESULT,a6],d0
    move.w d0,-[a7]
    jsr [ReportDiskError]
    addq.l #2,a7
    ext.l d0
    move.l d0,[DriveFrame::RESULT,a6]
    HasResult:
    move.l [DriveFrame::RESULT,a6],d0
    cmp.l #RETRY,d0
    beq Read
    tst.l [DriveFrame::RESULT,a6]
    bge WasRead
    clr.l d0
    bra.w Done

    ; The bytes of a sector and the sectors of a cluster have to be there.
    WasRead:
    move.l #SectorBuffer + BootSector::SECTOR_BYTES,[a7]
    bsr.w GetSwappedWord
    move.w d0,d7
    beq NoParameters
    move.b [SectorBuffer + BootSector::CLUSTER_SECTORS],d6
    ext.w d6
    and.w #$FF,d6
    bne HasParameters
    NoParameters:
    clr.l d0
    bra.w Done

    ; The parameters that `Getbpb` returns. The first file allocation table starts at sector 1.
    HasParameters:
    move.w d7,[a4]
    move.w d6,[Bpb::CLUSTER_SECTORS,a4]
    move.l #SectorBuffer + BootSector::TABLE_SECTORS,[a7]
    bsr.w GetSwappedWord
    move.w d0,[Bpb::TABLE_SECTORS,a4]
    move.w [Bpb::TABLE_SECTORS,a4],d0
    addq.w #1,d0
    move.w d0,[Bpb::SECOND_TABLE,a4]
    move.w [a4],d0
    muls [Bpb::CLUSTER_SECTORS,a4],d0
    move.w d0,[Bpb::CLUSTER_BYTES,a4]
    move.l #SectorBuffer + BootSector::ROOT_ENTRIES,[a7]
    bsr.w GetSwappedWord
    asl.w #5,d0 ; an entry has 32 bytes
    ext.l d0
    divs [a4],d0
    move.w d0,[Bpb::ROOT_SECTORS,a4]
    move.w [Bpb::SECOND_TABLE,a4],d0
    add.w [Bpb::ROOT_SECTORS,a4],d0
    add.w [Bpb::TABLE_SECTORS,a4],d0
    move.w d0,[Bpb::FIRST_CLUSTER,a4]
    move.l #SectorBuffer + BootSector::SECTORS,[a7]
    bsr.w GetSwappedWord
    sub.w [Bpb::FIRST_CLUSTER,a4],d0
    ext.l d0
    divs [Bpb::CLUSTER_SECTORS,a4],d0
    move.w d0,[Bpb::CLUSTERS,a4]

    ; The disk's shape, which the program itself uses.
    move.l #SectorBuffer + BootSector::SIDES,[a7]
    bsr.w GetSwappedWord
    move.w d0,[Bpb::SIDES,a5]
    move.l #SectorBuffer + BootSector::TRACK_SECTORS,[a7]
    bsr.w GetSwappedWord
    move.w d0,[Bpb::TRACK_SECTORS,a5]
    move.w [Bpb::SIDES,a5],d0
    muls [Bpb::TRACK_SECTORS,a5],d0
    move.w d0,[Bpb::CYLINDER_SECTORS,a5]
    move.l #SectorBuffer + BootSector::HIDDEN_SECTORS,[a7]
    bsr.w GetSwappedWord
    move.w d0,[Bpb::HIDDEN_SECTORS,a5]
    move.l #SectorBuffer + BootSector::SECTORS,[a7]
    bsr.w GetSwappedWord
    ext.l d0
    divs [Bpb::CYLINDER_SECTORS,a5],d0
    move.w d0,[Bpb::TRACKS,a5]

    ; The serial number, to know the disk again.
    clr.w d7
    bra SerialTest
    NextByte:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    movea.w d7,a1
    adda.l #SectorBuffer,a1
    move.b [8,a1],[Bpb::SERIAL,a0]
    addq.w #1,d7
    SerialTest:
    cmp.w #SERIAL_BYTES,d7
    blt NextByte

    ; From now on only another change counts. A write-protected disk still looks changed.
    movea.l #ProtectedSince,a0
    movea.w [DriveFrame::DRIVE,a6],a1
    adda.l a1,a0
    movea.l #ProtectedNow,a1
    movea.w [DriveFrame::DRIVE,a6],a2
    adda.l a2,a1
    move.b [a1],[a0]
    bne HasAddress
    movea.l #DiskChanged,a0
    movea.w [DriveFrame::DRIVE,a6],a1
    adda.l a1,a0
    clr.b [a0]
    HasAddress:
    move.l a5,d0
    Done:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Finds out whether a drive's disk may have been changed, as the BIOS call `Mediach` does in TOS. The write
;; protection's sensor tells: it is covered for a moment as a disk is taken out.
;; In: A7 = the stack, which after the return address has the drive, a word
;; Out: D0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>
.proc CheckMediaChange
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    cmpi.w #FLOPPY_DRIVES,[DriveFrame::DRIVE,a6]
    blt IsFloppy

    ; Another drive's routine should get its number here, but D7 doesn't have it yet.
    move.w d7,[a7]
    jsr [CallMediaChange]
    bra Done

    ; A sure change stays one until the parameters are asked for.
    IsFloppy:
    move.w [DriveFrame::DRIVE,a6],d7
    movea.w d7,a5
    adda.l #DiskChanged,a5
    cmpi.b #SURELY_CHANGED,[a5]
    bne NotSure
    moveq #SURELY_CHANGED,d0
    bra Done
    NotSure:
    movea.l #ProtectedSince,a0
    tst.b [0,a0,d7.w]
    beq Known
    move.b #MAYBE_CHANGED,[a5]

    ; A disk isn't taken out while the motor runs.
    Known:
    cmpi.b #MAYBE_CHANGED,[a5]
    bne NotChanged
    tst.w [MotorOn]
    bne NotChanged
    moveq #MAYBE_CHANGED,d0
    bra Done
    NotChanged:
    clr.w d0
    Done:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The BIOS call `Rwabs`, which reads sectors by their numbers on the disk. Writing always fails (<WriteFloppy>).
;; In: A7 = the stack, which after the return address has <RwabsFrame>'s arguments
;; Out: D0 = 0, or the error's code
.proc ReadWriteSectors
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.w [RwabsFrame::DRIVE,a6],d6
    cmpi.w #ANY_DISK,[RwabsFrame::DIRECTION,a6]
    bge.w Transfer
    cmp.w #FLOPPY_DRIVES,d6
    bge.w Transfer

    ; Is it still the disk whose parameters are known?
    move.w d6,d0
    muls #BPB_BYTES,d0
    movea.l d0,a5
    adda.l #DriveBpbs,a5
    move.w d6,[a7]
    bsr.w CheckMediaChange
    move.w d0,d7
    cmp.w #SURELY_CHANGED,d7
    bne NotSure
    moveq #ERROR_CHANGED,d0
    bra.w Done
    bra.w Transfer ; nothing comes here
    NotSure:
    cmp.w #MAYBE_CHANGED,d7
    bne.w Transfer

    ; It may be another: its first sector tells.
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w d6,-[a7]
    move.w d6,d0
    muls #BPB_BYTES,d0
    add.l #DriveBpbs,d0
    move.l d0,-[a7]
    addi.l #Bpb::STATE,[a7]
    move.l #SectorBuffer,-[a7]
    jsr [ReadFloppy]
    adda.l #16,a7
    tst.w d0
    beq WasRead
    moveq #ERROR_CHANGED,d0
    bra.w Done
    WasRead:
    clr.w d7
    bra SerialTest
    NextByte:
    movea.l #SectorBuffer,a0
    move.b [BootSector::SERIAL,a0,d7.w],d0
    ext.w d0
    move.b [Bpb::SERIAL,a5,d7.w],d1
    ext.w d1
    cmp.w d1,d0
    beq SameByte
    moveq #ERROR_CHANGED,d0
    bra.w Done
    SameByte:
    addq.w #1,d7
    SerialTest:
    cmp.w #SERIAL_BYTES,d7
    blt NextByte

    ; The same serial number: it is the same disk.
    movea.w d6,a0
    adda.l #ProtectedSince,a0
    movea.w d6,a1
    adda.l #ProtectedNow,a1
    move.b [a1],[a0]
    bne Transfer
    movea.w d6,a0
    adda.l #DiskChanged,a0
    clr.b [a0]

    ; The transfer itself.
    Transfer:
    cmp.w #FLOPPY_DRIVES,d6
    blt IsFloppy
    move.w [RwabsFrame::COUNT,a6],[a7]
    move.w d6,-[a7]
    move.w [RwabsFrame::SECTOR,a6],-[a7]
    move.l [RwabsFrame::BUFFER,a6],-[a7]
    move.w [RwabsFrame::DIRECTION,a6],-[a7]
    jsr [CallReadWrite]
    adda.l #10,a7
    ext.l d0
    bra Done
    bra Done ; nothing comes here
    IsFloppy:
    tst.w [_nflops]
    bne HasDrive
    moveq #ERROR_NOT_READY,d0
    bra Done

    ; From here on, only the direction matters.
    HasDrive:
    cmpi.w #ANY_DISK - 1,[RwabsFrame::DIRECTION,a6]
    ble IsDirection
    subq.w #ANY_DISK,[RwabsFrame::DIRECTION,a6]
    IsDirection:
    move.w [RwabsFrame::COUNT,a6],[a7]
    move.w d6,-[a7]
    move.w [RwabsFrame::SECTOR,a6],-[a7]
    move.l [RwabsFrame::BUFFER,a6],-[a7]
    move.w [RwabsFrame::DIRECTION,a6],-[a7]
    bsr TransferSectors
    adda.l #10,a7
    Done:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a5
    unlk a6
    rts
.endproc

;; Reads or writes sectors of a floppy disk, a track's worth at a time, and tells <etv_critic>'s routine of errors.
;; Sectors for an odd address go through <SectorBuffer>, one at a time.
;; In: A7 = the stack, which after the return address has <TransferFrame>'s arguments
;; Out: D0 = 0, or the error's code
.proc TransferSectors
    link a6,#-6
    movem.l d2-d7/a5,-[a7]
    move.w [TransferFrame::DRIVE,a6],d0
    muls #BPB_BYTES,d0
    movea.l d0,a5
    adda.l #DriveBpbs,a5
    btst #0,[TransferFrame::BUFFER_LOW,a6]
    bne IsOdd
    clr.w d0
    bra HasOdd
    IsOdd:
    moveq #1,d0
    HasOdd:
    move.w d0,[TransferFrame::ODD,a6]

    ; A disk whose parameters nothing has asked for gets nine sectors to a track, and one side.
    tst.w [Bpb::CYLINDER_SECTORS,a5]
    bne ParametersKnown
    moveq #USUAL_TRACK_SECTORS,d0
    move.w d0,[Bpb::CYLINDER_SECTORS,a5]
    move.w d0,[Bpb::TRACK_SECTORS,a5]
    ParametersKnown:
    bra.w Loop

    ; Where to read the next part.
    NextPart:
    tst.w [TransferFrame::ODD,a6]
    beq IsEven
    move.l #SectorBuffer,d0
    bra HasTarget
    IsEven:
    move.l [TransferFrame::BUFFER,a6],d0
    HasTarget:
    move.l d0,[TransferFrame::TARGET,a6]

    ; The sector's place: track D6, side D5 and sector D4.
    move.w [TransferFrame::SECTOR,a6],d6
    ext.l d6
    divs [Bpb::CYLINDER_SECTORS,a5],d6
    move.w [TransferFrame::SECTOR,a6],d4
    ext.l d4
    divs [Bpb::CYLINDER_SECTORS,a5],d4
    swap d4
    cmp.w [Bpb::TRACK_SECTORS,a5],d4
    bge IsSide1
    clr.w d5
    bra HasSide
    IsSide1:
    moveq #1,d5
    sub.w [Bpb::TRACK_SECTORS,a5],d4

    ; The number of sectors, D3: what is left of the track, or of the call.
    HasSide:
    tst.w [TransferFrame::ODD,a6]
    beq WholePart
    moveq #1,d3
    bra HasCount
    WholePart:
    move.w [Bpb::TRACK_SECTORS,a5],d0
    sub.w d4,d0
    cmp.w [TransferFrame::COUNT,a6],d0
    bge LastPart
    move.w [Bpb::TRACK_SECTORS,a5],d3
    sub.w d4,d3
    bra HasCount
    LastPart:
    move.w [TransferFrame::COUNT,a6],d3
    HasCount:
    addq.w #1,d4 ; the sectors of a track start at 1

    ; To write, a sector for an odd address is copied first.
    Transfer:
    tst.w [TransferFrame::DIRECTION,a6]
    beq.w Read
    move.l [TransferFrame::TARGET,a6],d0
    cmp.l [TransferFrame::BUFFER,a6],d0
    beq Write
    move.l [TransferFrame::TARGET,a6],[a7]
    move.l [TransferFrame::BUFFER,a6],-[a7]
    jsr [CopySector]
    addq.l #4,a7
    Write:
    move.w d3,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w [TransferFrame::DRIVE,a6],-[a7]
    move.l a5,-[a7]
    addi.l #Bpb::STATE,[a7]
    move.l [TransferFrame::TARGET,a6],-[a7]
    jsr [WriteFloppy]
    adda.l #16,a7
    move.l d0,d7
    tst.l d7
    bne WriteDone

    ; To check what was written, the sectors are to be read back, with a list of the bad ones left in <SectorBuffer>.
    ; The routine for it is missing too.
    tst.w [_fverify]
    beq WriteDone
    move.w d3,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w [TransferFrame::DRIVE,a6],-[a7]
    move.l a5,-[a7]
    addi.l #Bpb::STATE,[a7]
    move.l #SectorBuffer,-[a7]
    jsr [WriteFloppy]
    adda.l #16,a7
    move.l d0,d7
    tst.l d7
    bne WriteDone
    move.l #SectorBuffer,[a7]
    bsr.w GetSwappedWord
    tst.w d0
    beq WriteDone
    moveq #ERROR_BAD_SECTORS,d7
    WriteDone:
    bra HasResult

    ; To read.
    Read:
    move.w d3,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w [TransferFrame::DRIVE,a6],-[a7]
    move.l a5,-[a7]
    addi.l #Bpb::STATE,[a7]
    move.l [TransferFrame::TARGET,a6],-[a7]
    jsr [ReadFloppy]
    adda.l #16,a7
    ext.l d0
    move.l d0,d7
    move.l [TransferFrame::TARGET,a6],d0
    cmp.l [TransferFrame::BUFFER,a6],d0
    beq HasResult
    move.l [TransferFrame::BUFFER,a6],[a7]
    move.l [TransferFrame::TARGET,a6],-[a7]
    jsr [CopySector]
    addq.l #4,a7

    ; An error. As in <GetParameters>, the answer <RETRY> is lost here.
    HasResult:
    tst.l d7
    bge Test
    move.w [TransferFrame::DRIVE,a6],[a7]
    move.l d7,d0
    move.w d0,-[a7]
    jsr [ReportDiskError]
    addq.l #2,a7
    ext.l d0
    move.l d0,d7
    Test:
    cmp.l #RETRY,d7
    bge.w Transfer
    tst.l d7
    bge PartDone
    move.l d7,d0
    bra Done

    ; On to the next part.
    PartDone:
    move.w d3,d0
    ext.l d0
    moveq #SECTOR_SHIFT,d1
    asl.l d1,d0
    add.l d0,[TransferFrame::BUFFER,a6]
    add.w d3,[TransferFrame::SECTOR,a6]
    sub.w d3,[TransferFrame::COUNT,a6]
    Loop:
    tst.w [TransferFrame::COUNT,a6]
    bne.w NextPart
    clr.l d0
    Done:
    tst.l [a7]+
    movem.l [a7]+,d3-d7/a5
    unlk a6
    rts
.endproc

;; Reads the first sector of the disk in drive A, or if that can't be started, in drive B.
;; Out: D0 = 0 when <SectorBuffer> has a program to start, and otherwise <BOOT_NO_DRIVE>, <BOOT_UNREADABLE> or
;;   <BOOT_NOT_A_PROGRAM>
.proc LoadBootSector
    link a6,#0
    movem.l d6-d7,-[a7]
    bsr.w FindDrives
    moveq #BOOT_NO_DRIVE,d7
    cmpi.w #1,[_nflops]
    blt TryB
    clr.w [a7]
    bsr ReadFirstSector
    move.w d0,d7

    ; Drive B.
    TryB:
    tst.w d7
    beq TryHardDisk
    cmpi.w #2,[_nflops]
    blt TryHardDisk
    move.w #1,[a7]
    bsr ReadFirstSector
    move.w d0,d7

    ; No floppy disk: a hard disk's driver can try, though its answer isn't used.
    TryHardDisk:
    tst.w d7
    beq Done
    jsr [CallBoot]
    Done:
    move.w d7,d0
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; Reads a disk's first sector, and sees whether it is a program: its words add up to <BOOT_CHECKSUM>.
;; In: A7 = the stack, which after the return address has the drive, a word
;; Out: D0 = 0, <BOOT_UNREADABLE> or <BOOT_NOT_A_PROGRAM>
.proc ReadFirstSector
    link a6,#-4
    move.w [DriveFrame::DRIVE,a6],[_bootdev]

    ; Side 0, track 0, sector 1.
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w [_bootdev],-[a7]
    move.w [_bootdev],d0
    muls #BPB_BYTES,d0
    add.l #DriveBpbs,d0
    move.l d0,-[a7]
    addi.l #Bpb::STATE,[a7]
    move.l #SectorBuffer,-[a7]
    jsr [ReadFloppy]
    adda.l #16,a7
    tst.w d0
    beq WasRead
    moveq #BOOT_UNREADABLE,d0
    bra Done
    WasRead:
    move.w #SECTOR_WORDS,[a7]
    move.l #SectorBuffer,-[a7]
    bsr SumWords
    addq.l #4,a7
    cmp.w #BOOT_CHECKSUM,d0
    bne NotAProgram
    clr.w d0
    bra Done
    NotAProgram:
    moveq #BOOT_NOT_A_PROGRAM,d0
    Done:
    unlk a6
    rts
.endproc

;; Adds words.
;; In: A7 = the stack, which after the return address has <SumFrame>'s arguments
;; Out: D0 = the sum
.proc SumWords
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra Test
    NextWord:
    movea.l [SumFrame::WORDS,a6],a0
    move.w [a0],d0
    add.w d0,d7
    addq.l #2,[SumFrame::WORDS,a6]
    Test:
    move.w [SumFrame::COUNT,a6],d0
    subq.w #1,[SumFrame::COUNT,a6]
    tst.w d0
    bne NextWord
    move.w d7,d0
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; Reads a word that has its low byte first, at any address, such as those of a disk's first sector.
;; In: A7 = the stack, which after the return address has <SwapFrame>'s argument
;; Out: D0 = the word
.proc GetSwappedWord
    link a6,#-4
    movea.l [SwapFrame::WORD,a6],a0
    move.b [1,a0],d0
    ext.w d0
    and.w #$FF,d0
    asl.w #8,d0
    movea.l [SwapFrame::WORD,a6],a1
    move.b [a1],d1
    ext.w d1
    and.w #$FF,d1
    or.w d1,d0
    unlk a6
    rts
.endproc
