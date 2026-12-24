; retrocore: style=strict
;; TOS 2.06: THE BIOS'S DISK CALLS
;;
;; The routines behind the disks' vectors for drives A and B: finding the drives, a disk's parameters, whether it was
;; changed, reading and writing by sector numbers, and the boot sector. They are compiled C: the arguments are on the
;; stack, and the registers from D3 and A3 on are kept. Tos.asm describes the system as a whole.

;; <hdv_init>'s routine: counts the drives that are there, and adds both A and B to <_drvbits> if there is one.
.proc FindDrives
    .enum Frame
        LOCALS = -$10
        DRIVE = -2
    .endenum
    link a6,#Frame::LOCALS

    ; A drive's disk can be another one after about a second and a half.
    move.l #$52,[ChangeDelay]
    clr.w d0
    move.w d0,[_nflops]
    move.w d0,[DriveInUse]
    move.w d0,[Frame::DRIVE,a6]
    bra TestDrive

    ; A drive that answers counts.
    RepeatDoResetDrive:
    movea.l #DiskStates,a0
    movea.w [Frame::DRIVE,a6],a1
    adda.l a1,a0
    clr.b [a0]
    clr.l -[a7]
    clr.w -[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    clr.l -[a7]
    jsr [ResetDrive]
    adda.w #$10,a7
    move.w d0,-[a7]
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l #DriveErrors,a0
    move.w [a7]+,[a0]
    bne StepDrive
    addq.w #1,[_nflops]
    ori.l #DRIVES_A_AND_B,[_drvbits]
    StepDrive:
    addq.w #1,[Frame::DRIVE,a6]
    TestDrive:
    cmpi.w #FLOPPY_DRIVES,[Frame::DRIVE,a6]
    blt RepeatDoResetDrive
    unlk a6
    rts
.endproc

;; The XBIOS call 11, which has no debugger to talk to.
;; Out: d0 = 0
.proc GetDebugMessage
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    clr.l d0
    unlk a6
    rts
.endproc

;; <hdv_bpb>'s routine, for the BIOS call `Getbpb`: reads a disk's first six sectors, works out the disk's parameters by
;; its boot sector, and keeps the sectors' sums, by which <CheckDisk> knows the disk. It then counts as unchanged, or as
;; maybe changed when it is write protected.
;; Out: d0 = the address of the drive's <Bpb>, or 0 after an error or for a disk that has none
.proc GetDiskParameters
    .enum Frame
        LOCALS = -$10
        SECTOR = -$10
        RESULT = -$C
        DRIVE = 8
    .endenum
    ; D6: the cluster's sectors. D7: a sector's bytes, and then the index.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    cmpi.w #FLOPPY_DRIVES,[Frame::DRIVE,a6]
    blt UseDiskBuffer
    clr.l d0
    bra.w Return
    UseDiskBuffer:
    move.w [Frame::DRIVE,a6],d0
    muls #Bpb::SIZE,d0
    movea.l d0,a5
    adda.l #DriveBpbs,a5
    movea.l a5,a4

    ; The first six sectors, with <etv_critic>'s routine after an error.
    RepeatDoReadFloppy:
    move.w #SUMMED_SECTORS,[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    move.l [_dskbufp],-[a7]
    jsr [ReadFloppy]
    adda.w #$10,a7
    move.l d0,[Frame::RESULT,a6]
    tst.l [Frame::RESULT,a6]
    bge TestResult
    move.w [Frame::DRIVE,a6],[a7]
    move.l [Frame::RESULT,a6],d0
    move.w d0,-[a7]
    jsr [CallCritic]
    addq.l #2,a7
    move.l d0,[Frame::RESULT,a6]
    TestResult:
    move.l [Frame::RESULT,a6],d0
    cmp.l #RETRY,d0
    beq RepeatDoReadFloppy
    tst.l [Frame::RESULT,a6]
    bge DoReadIntelWord
    clr.l d0
    bra.w Return

    ; A disk without a size for its sectors or its clusters isn't one with files.
    DoReadIntelWord:
    move.l [_dskbufp],[a7]
    addi.l #BootSector::SECTOR_BYTES,[a7]
    bsr.w ReadIntelWord
    move.w d0,d7
    ble NotADisk
    movea.l [_dskbufp],a0
    move.b [BootSector::CLUSTER_SECTORS,a0],d0
    ext.w d0
    move.w d0,d6
    and.w #$FF,d6
    bgt SetSectorBytes
    NotADisk:
    clr.l d0
    bra.w Return

    ; The parameters.
    SetSectorBytes:
    move.w d7,[a4]
    move.w d6,[Bpb::CLUSTER_SECTORS,a4]
    move.l [_dskbufp],[a7]
    addi.l #BootSector::TABLE_SECTORS,[a7]
    bsr.w ReadIntelWord
    move.w d0,[Bpb::TABLE_SECTORS,a4]
    move.w [Bpb::TABLE_SECTORS,a4],d0
    addq.w #1,d0
    move.w d0,[Bpb::SECOND_TABLE,a4]
    move.w [a4],d0
    muls [Bpb::CLUSTER_SECTORS,a4],d0
    move.w d0,[Bpb::CLUSTER_BYTES,a4]

    ; An entry of the root directory has 32 bytes.
    move.l [_dskbufp],[a7]
    addi.l #BootSector::ROOT_ENTRIES,[a7]
    bsr.w ReadIntelWord
    asl.w #5,d0
    ext.l d0
    divs [a4],d0
    move.w d0,[Bpb::ROOT_SECTORS,a4]
    move.w [Bpb::SECOND_TABLE,a4],d0
    add.w [Bpb::ROOT_SECTORS,a4],d0
    add.w [Bpb::TABLE_SECTORS,a4],d0
    move.w d0,[Bpb::FIRST_CLUSTER,a4]
    move.l [_dskbufp],[a7]
    addi.l #BootSector::SECTORS,[a7]
    bsr.w ReadIntelWord
    sub.w [Bpb::FIRST_CLUSTER,a4],d0
    ext.l d0
    divs [Bpb::CLUSTER_SECTORS,a4],d0
    move.w d0,[Bpb::CLUSTERS,a4]
    clr.w [Bpb::FLAGS,a4]
    movea.l [_dskbufp],a0
    cmpi.b #2,[BootSector::TABLES,a0]
    bge HasTwoTables
    ori.w #BPB_ONE_TABLE,[Bpb::FLAGS,a4]
    HasTwoTables:
    move.l [_dskbufp],[a7]
    addi.l #BootSector::SIDES,[a7]
    bsr.w ReadIntelWord
    move.w d0,[Bpb::SIDES,a5]
    move.l [_dskbufp],[a7]
    addi.l #BootSector::TRACK_SECTORS,[a7]
    bsr.w ReadIntelWord
    move.w d0,[Bpb::TRACK_SECTORS,a5]
    move.w [Bpb::SIDES,a5],d0
    muls [Bpb::TRACK_SECTORS,a5],d0
    move.w d0,[Bpb::CYLINDER_SECTORS,a5]
    move.l [_dskbufp],[a7]
    addi.l #BootSector::HIDDEN_SECTORS,[a7]
    bsr.w ReadIntelWord
    move.w d0,[Bpb::HIDDEN_SECTORS,a5]
    move.l [_dskbufp],[a7]
    addi.l #BootSector::SECTORS,[a7]
    bsr.w ReadIntelWord
    ext.l d0
    divs [Bpb::CYLINDER_SECTORS,a5],d0
    move.w d0,[Bpb::TRACKS,a5]

    ; The two serial numbers.
    clr.w d7
    bra TestIndex
    RepeatSetSerial:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    movea.w d7,a1
    adda.l [_dskbufp],a1
    move.b [BootSector::SERIAL,a1],[Bpb::SERIAL,a0]
    addq.w #1,d7
    TestIndex:
    cmp.w #BPB_SERIAL_BYTES,d7
    blt RepeatSetSerial
    clr.w d7
    bra TestIndex2
    RepeatSetVolume:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    movea.w d7,a1
    adda.l [_dskbufp],a1
    move.b [BootSector::VOLUME_SERIAL,a1],[Bpb::VOLUME_SERIAL,a0]
    addq.w #1,d7
    TestIndex2:
    cmp.w #VOLUME_SERIAL_BYTES,d7
    blt RepeatSetVolume

    ; The sectors' sums. A fault: those of drive B go where those of drive A are, and <CheckDisk> looks for them behind.
    move.l [_dskbufp],[Frame::SECTOR,a6]
    clr.w d7
    bra TestIndex3
    RepeatDoSumWords:
    move.w #SECTOR_WORDS,[a7]
    move.l [Frame::SECTOR,a6],-[a7]
    bsr.w SumWords
    addq.l #4,a7
    move.w d0,-[a7]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #SectorSums,a0
    move.w [a7]+,[a0]
    addi.l #SECTOR_BYTES,[Frame::SECTOR,a6]
    addq.w #1,d7
    TestIndex3:
    cmp.w #SUMMED_SECTORS,d7
    blt RepeatDoSumWords

    ; The disk's state.
    movea.l #ProtectedSince,a0
    movea.w [Frame::DRIVE,a6],a1
    adda.l a1,a0
    movea.l #ProtectedNow,a1
    movea.w [Frame::DRIVE,a6],a2
    adda.l a2,a1
    move.b [a1],[a0]
    beq Answer
    moveq #1,d0
    bra Answer2
    Answer:
    clr.w d0
    Answer2:
    movea.l #DiskStates,a1
    movea.w [Frame::DRIVE,a6],a2
    adda.l a2,a1
    move.b d0,[a1]
    move.l a5,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; <hdv_mediach>'s routine, for the BIOS call `Mediach`: whether a disk may have been changed since it was last looked
;; at. A drive that was used a moment ago can't have another disk yet.
;; Out: d0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>, or an error's code. 0 and <MAYBE_CHANGED> are only words: the high
;;   word is what the frames since the drive's last use left there
.proc CheckMediaChange
    .enum Frame
        DRIVE = 8
    .endenum
    ; D7: the drive.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    cmpi.w #FLOPPY_DRIVES,[Frame::DRIVE,a6]
    blt SetDrive
    moveq #ERROR_NO_DEVICE,d0
    bra Return
    SetDrive:
    move.w [Frame::DRIVE,a6],d7
    movea.w d7,a5
    adda.l #DiskStates,a5
    cmpi.b #SURELY_CHANGED,[a5]
    bne TestProtectedSince
    moveq #SURELY_CHANGED,d0
    bra Return

    ; A disk whose write protection was seen may be on its way out.
    TestProtectedSince:
    movea.l #ProtectedSince,a0
    tst.b [0,a0,d7.w]
    beq TestChangeDelay
    move.b #MAYBE_CHANGED,[a5]

    ; The time since the drive was used last.
    TestChangeDelay:
    move.l [_frclock],d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #LastUses,a1
    move.l [a1],d1
    sub.l d1,d0
    cmp.l [ChangeDelay],d0
    bge Answer
    clr.w d0
    bra Return
    Answer:
    move.b [a5],d0
    ext.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; Finds out for certain whether a disk that may have been changed was: by the two serial numbers in its
;; boot sector, and the sums of its first six sectors.
;; Out: d0 = 0, <SURELY_CHANGED> or an error's code
.proc CheckDisk
    .enum Frame
        LOCALS = -4
        SUMS = -4
        DRIVE = 8
    .endenum
    ; D6: the result. D7: the state, and then the index. A4: the sector.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::DRIVE,a6],d0
    muls #Bpb::SIZE,d0
    movea.l d0,a5
    adda.l #DriveBpbs,a5
    move.w [Frame::DRIVE,a6],[a7]
    bsr.w CheckMediaChange
    move.w d0,d7
    cmp.w #SURELY_CHANGED,d7
    bne TestState
    move.w d7,d0
    bra.w Return
    bra.w Answer
    TestState:
    cmp.w #MAYBE_CHANGED,d7
    bne.w Answer

    ; Reads the first six sectors, with <etv_critic>'s routine after an error.
    RepeatDoReadFloppy:
    move.w #SUMMED_SECTORS,[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    move.l [_dskbufp],-[a7]
    jsr [ReadFloppy]
    adda.w #$10,a7
    move.l d0,d6
    tst.l d6
    bge TestResult
    move.w [Frame::DRIVE,a6],[a7]
    move.l d6,d0
    move.w d0,-[a7]
    jsr [CallCritic]
    addq.l #2,a7
    move.l d0,d6
    TestResult:
    cmp.l #RETRY,d6
    beq RepeatDoReadFloppy
    tst.l d6
    bge CompareSerial
    move.l d6,d0
    bra.w Return

    ; Compares the two serial numbers.
    CompareSerial:
    movea.l [_dskbufp],a4
    addq.l #BootSector::SERIAL,a4
    lea [Bpb::SERIAL,a5],a3
    move.b [a4],d0
    ext.w d0
    cmp.b [a3],d0
    bne IsOtherSerial
    move.b [1,a4],d0
    ext.w d0
    cmp.b [1,a3],d0
    bne IsOtherSerial
    move.b [2,a4],d0
    ext.w d0
    cmp.b [2,a3],d0
    beq CompareVolume
    IsOtherSerial:
    moveq #SURELY_CHANGED,d0
    bra.w Return
    CompareVolume:
    movea.l [_dskbufp],a4
    adda.l #BootSector::VOLUME_SERIAL,a4
    lea [Bpb::VOLUME_SERIAL,a5],a3
    move.b [a4],d0
    ext.w d0
    cmp.b [a3],d0
    bne IsOtherVolume
    move.b [1,a4],d0
    ext.w d0
    cmp.b [1,a3],d0
    bne IsOtherVolume
    move.b [2,a4],d0
    ext.w d0
    cmp.b [2,a3],d0
    bne IsOtherVolume
    move.b [3,a4],d0
    ext.w d0
    cmp.b [3,a3],d0
    beq CompareSums
    IsOtherVolume:
    moveq #SURELY_CHANGED,d0
    bra.w Return

    ; Compares the sectors' sums.
    CompareSums:
    movea.l [_dskbufp],a4
    tst.w [Frame::DRIVE,a6]
    beq IsFirst
    moveq #SUMMED_SECTORS,d0
    bra HasIndex
    IsFirst:
    clr.w d0
    HasIndex:
    asl.w #1,d0
    ext.l d0
    add.l #SectorSums,d0
    move.l d0,[Frame::SUMS,a6]
    clr.w d7
    bra TestState2
    RepeatTestSum:
    move.w #SECTOR_WORDS,[a7]
    move.l a4,-[a7]
    bsr.w SumWords
    addq.l #4,a7
    movea.w d7,a1
    adda.l a1,a1
    adda.l [Frame::SUMS,a6],a1
    move.w [a1],d1
    cmp.w d1,d0
    beq StepState
    moveq #SURELY_CHANGED,d0
    bra Return
    StepState:
    adda.l #SECTOR_BYTES,a4
    addq.w #1,d7
    TestState2:
    cmp.w #SUMMED_SECTORS,d7
    blt RepeatTestSum

    ; It is the same disk.
    movea.l #ProtectedSince,a0
    movea.w [Frame::DRIVE,a6],a1
    adda.l a1,a0
    movea.l #ProtectedNow,a1
    movea.w [Frame::DRIVE,a6],a2
    adda.l a2,a1
    move.b [a1],[a0]
    bne Answer
    movea.l #DiskStates,a0
    movea.w [Frame::DRIVE,a6],a1
    adda.l a1,a0
    clr.b [a0]
    Answer:
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; <hdv_rw>'s routine, for the BIOS call `Rwabs`: reads or writes sectors by their numbers. A buffer at address 0 only
;; marks the disk's state.
;; Out: d0 = 0, or an error's code
.proc TransferDisk
    .enum Frame
        DIRECTION = 8
        BUFFER = $A
        COUNT = $E
        SECTOR = $10
        DRIVE = $12
    .endenum
    ; D6: the result. D7: the drive.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DRIVE,a6],d7
    move.w d7,d0
    cmp.w #FLOPPY_DRIVES,d0
    blt TestNflops
    moveq #ERROR_NO_DEVICE,d0
    bra.w Return
    TestNflops:
    tst.w [_nflops]
    bne TestBuffer
    moveq #ERROR_NOT_READY,d0
    bra Return
    TestBuffer:
    tst.l [Frame::BUFFER,a6]
    bne TestDirection
    move.w [Frame::COUNT,a6],d0
    movea.l #DiskStates,a1
    movea.w [Frame::DRIVE,a6],a2
    adda.l a2,a1
    move.b d0,[a1]
    clr.l d0
    bra Return
    TestDirection:
    cmpi.w #ANY_DISK,[Frame::DIRECTION,a6]
    bge DoTransferSectors
    move.w d7,[a7]
    bsr.w CheckDisk
    ext.l d0
    move.l d0,d6
    tst.l d6
    beq DoTransferSectors
    cmp.l #SURELY_CHANGED,d6
    bne SetAnswer
    moveq #ERROR_CHANGED,d6
    SetAnswer:
    move.l d6,d0
    bra Return
    DoTransferSectors:
    move.w [Frame::COUNT,a6],[a7]
    move.w d7,-[a7]
    move.w [Frame::SECTOR,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w [Frame::DIRECTION,a6],-[a7]
    bsr TransferSectors
    adda.w #$A,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; Reads or writes sectors by their numbers: as many as are left on one side of a track at once, or one at a time
;; through the buffer at <_dskbufp> when the caller's is at an odd address, as the DMA chip only has even ones.
;; Out: d0 = 0, or an error's code
.proc TransferSectors
    .enum Frame
        LOCALS = -$C
        INDEX = -$C
        SUMMED = -$A
        TARGET = -6
        IS_ODD = -2
        DIRECTION = 8
        BUFFER = $A
        SECTOR = $E
        DRIVE = $10
        COUNT = $12
    .endenum
    ; D3: the sector count. D4: the track sector. D5: the side. D6: the track. D7: the result.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::DRIVE,a6],d0
    muls #Bpb::SIZE,d0
    movea.l d0,a5
    adda.l #DriveBpbs,a5
    btst #ODD_BIT,[Frame::BUFFER + 3,a6]
    bne SetIsOdd
    clr.w d0
    bra SetIsOdd2
    SetIsOdd:
    moveq #1,d0
    SetIsOdd2:
    move.w d0,[Frame::IS_ODD,a6]

    ; Nothing is known of the disk: the usual sectors, on one side.
    tst.w [Bpb::CYLINDER_SECTORS,a5]
    bne SizeKnown
    moveq #USUAL_TRACK_SECTORS,d0
    move.w d0,[Bpb::CYLINDER_SECTORS,a5]
    move.w d0,[Bpb::TRACK_SECTORS,a5]
    SizeKnown:
    bra.w TestCount2

    ; The place on the disk, and how many sectors to take at once.
    RepeatTestIsOdd:
    tst.w [Frame::IS_ODD,a6]
    beq SetTarget
    move.l [_dskbufp],d0
    bra SetTarget2
    SetTarget:
    move.l [Frame::BUFFER,a6],d0
    SetTarget2:
    move.l d0,[Frame::TARGET,a6]
    move.w [Frame::SECTOR,a6],d6
    ext.l d6
    divs [Bpb::CYLINDER_SECTORS,a5],d6
    move.w [Frame::SECTOR,a6],d4
    ext.l d4
    divs [Bpb::CYLINDER_SECTORS,a5],d4
    swap d4
    cmp.w [Bpb::TRACK_SECTORS,a5],d4
    bge SetSide
    clr.w d5
    bra TestIsOdd
    SetSide:
    moveq #1,d5
    sub.w [Bpb::TRACK_SECTORS,a5],d4
    TestIsOdd:
    tst.w [Frame::IS_ODD,a6]
    beq TestCount
    moveq #1,d3
    bra StepTrackSector
    TestCount:
    move.w [Bpb::TRACK_SECTORS,a5],d0
    sub.w d4,d0
    cmp.w [Frame::COUNT,a6],d0
    bge SetSectorCount
    move.w [Bpb::TRACK_SECTORS,a5],d3
    sub.w d4,d3
    bra StepTrackSector
    SetSectorCount:
    move.w [Frame::COUNT,a6],d3

    ; What is written from an odd address goes through the buffer. A read copies too, for nothing.
    StepTrackSector:
    move.l [Frame::TARGET,a6],d0
    cmp.l [Frame::BUFFER,a6],d0
    beq TestWrites
    move.l [Frame::TARGET,a6],[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    jsr [CopySector]
    addq.l #4,a7

    ; New sums for the disk's first six sectors. Two faults: they are always drive A's, and all the sectors of a call
    ; that starts in the first six are summed, so that sums go behind the drive's own.
    TestWrites:
    btst #WRITES_BIT,[Frame::DIRECTION + 1,a6]
    beq SumsDone
    move.w d6,d0
    or.w d5,d0
    bne SumsDone
    cmp.w #SUMMED_SECTORS,d4
    bge SumsDone
    move.l [Frame::TARGET,a6],[Frame::SUMMED,a6]
    clr.w [Frame::INDEX,a6]
    bra TestSummed
    RepeatDoSumWords:
    move.w #SECTOR_WORDS,[a7]
    move.l [Frame::SUMMED,a6],-[a7]
    bsr.w SumWords
    addq.l #4,a7
    move.w d0,-[a7]
    movea.w d4,a0
    adda.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l #SectorSums,a0
    move.w [a7]+,[a0]
    addi.l #SECTOR_BYTES,[Frame::SUMMED,a6]
    addq.w #1,[Frame::INDEX,a6]
    TestSummed:
    cmp.w [Frame::INDEX,a6],d3
    bgt RepeatDoSumWords
    SumsDone:
    addq.w #1,d4

    ; Writes, and reads back what it has written if <_fverify> says so.
    RepeatTestDirection:
    btst #WRITES_BIT,[Frame::DIRECTION + 1,a6]
    beq DoReadFloppy
    DoWriteFloppy:
    move.w d3,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    move.l [Frame::TARGET,a6],-[a7]
    jsr [WriteFloppy]
    adda.w #$10,a7
    move.l d0,d7
    tst.l d7
    bne WriteChecked
    tst.w [_fverify]
    beq WriteChecked
    move.w d3,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    move.l [_dskbufp],-[a7]
    jsr [VerifyFloppy]
    adda.w #$10,a7
    move.l d0,d7
    tst.l d7
    bne WriteChecked
    move.l [_dskbufp],[a7]
    bsr.w ReadIntelWord
    tst.w d0
    beq WriteChecked
    moveq #ERROR_BAD_SECTORS,d7
    WriteChecked:
    bra TestResult

    ; Reads.
    DoReadFloppy:
    move.w d3,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    move.l [Frame::TARGET,a6],-[a7]
    jsr [ReadFloppy]
    adda.w #$10,a7
    move.l d0,d7
    move.l [Frame::TARGET,a6],d0
    cmp.l [Frame::BUFFER,a6],d0
    beq TestResult
    move.l [Frame::BUFFER,a6],[a7]
    move.l [Frame::TARGET,a6],-[a7]
    jsr [CopySector]
    addq.l #4,a7

    ; An error: <etv_critic>'s routine can ask for another try, but not with another disk.
    TestResult:
    tst.l d7
    bge TestResult2
    move.w [Frame::DRIVE,a6],[a7]
    move.l d7,d0
    move.w d0,-[a7]
    jsr [CallCritic]
    addq.l #2,a7
    move.l d0,d7
    cmpi.w #ANY_DISK,[Frame::DIRECTION,a6]
    bge TestResult2
    cmp.l #RETRY,d7
    bne TestResult2
    move.w [Frame::DRIVE,a6],[a7]
    bsr.w CheckDisk
    cmp.w #SURELY_CHANGED,d0
    bne TestResult2
    moveq #ERROR_CHANGED,d7
    TestResult2:
    cmp.l #RETRY,d7
    beq.w RepeatTestDirection
    tst.l d7
    bge StepBuffer
    move.l d7,d0
    bra Return

    ; On to the next sectors.
    StepBuffer:
    move.w d3,d0
    ext.l d0
    moveq #SECTOR_SHIFT,d1
    asl.l d1,d0
    add.l d0,[Frame::BUFFER,a6]
    add.w d3,[Frame::SECTOR,a6]
    sub.w d3,[Frame::COUNT,a6]
    TestCount2:
    tst.w [Frame::COUNT,a6]
    bne.w RepeatTestIsOdd
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d3-d7/a5
    unlk a6
    rts
.endproc

;; The XBIOS call `Random`: a random number of 24 bits. The first comes from the time since the start.
;; Out: d0 = the number
.proc GetRandomNumber
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    tst.l [RandomSeed]
    bne DoMultiplyLongs
    move.l [_hz_200],d0
    moveq #$10,d1
    asl.l d1,d0
    or.l [_hz_200],d0
    move.l d0,[RandomSeed]

    ; The next number, of which the low eight bits are not good.
    DoMultiplyLongs:
    move.l #RANDOM_FACTOR,-[a7]
    move.l [RandomSeed],-[a7]
    jsr [MultiplyLongs]
    addq.l #8,a7
    addq.l #1,d0
    move.l d0,[RandomSeed]
    move.l [RandomSeed],d0
    asr.l #8,d0
    and.l #RANDOM_BITS,d0
    unlk a6
    rts
.endproc

;; <hdv_boot>'s routine: reads the first sector of the disk in drive A, and finds out whether it can be started.
;; Out: d0 = 0 for a sector that can be, <BOOT_NO_DRIVE>, <BOOT_NOT_READY>, <BOOT_UNREADABLE> or <BOOT_NOT_A_PROGRAM>
.proc LoadBootSector
    ; D7: the result.
    link a6,#0
    movem.l d6-d7,-[a7]
    jsr [InitializeDrives]
    tst.w [_nflops]
    beq SetResult
    moveq #BOOT_NOT_READY,d7
    move.w #1,[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    clr.l -[a7]
    move.l [_dskbufp],-[a7]
    jsr [ReadFloppy]
    adda.w #$10,a7
    tst.l d0
    bne TestProtectedNow
    clr.w d7
    bra HasResult

    ; A drive with a disk that can't be read, or with none. An empty drive looks write protected.
    TestProtectedNow:
    tst.b [ProtectedNow]
    bne HasResult
    moveq #BOOT_UNREADABLE,d0
    bra Return
    HasResult:
    bra TestResult
    SetResult:
    moveq #BOOT_NO_DRIVE,d7
    TestResult:
    tst.w d7
    beq DoSumWords
    move.w d7,d0
    bra Return
    DoSumWords:
    move.w #SECTOR_WORDS,[a7]
    move.l [_dskbufp],-[a7]
    bsr.w SumWords
    addq.l #4,a7
    cmp.w #BOOT_CHECKSUM,d0
    bne Answer
    clr.w d0
    bra Return
    Answer:
    moveq #BOOT_NOT_A_PROGRAM,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The XBIOS call `Protobt`: makes a boot sector in the caller's buffer, or changes parts of the one that is there.
.proc MakeBootSector
    .enum Frame
        LOCALS = -6
        SUM = -6
        WORD = -4
        TARGET = 8
        SERIAL = $C
        KIND = $10
        CAN_START = $12
    .endenum
    ; D6: the prototype place. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]

    ; A negative <Frame::CAN_START>: as the sector is.
    tst.w [Frame::CAN_START,a6]
    bge TestSerial
    move.w #SECTOR_WORDS,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    bsr.w SumWords
    addq.l #4,a7
    cmp.w #BOOT_CHECKSUM,d0
    beq SetCanStart
    clr.w d0
    bra SetCanStart2
    SetCanStart:
    moveq #1,d0
    SetCanStart2:
    move.w d0,[Frame::CAN_START,a6]

    ; The serial number, unless it is negative: a random one for a number over 24 bits.
    TestSerial:
    tst.l [Frame::SERIAL,a6]
    blt TestKind
    move.l [Frame::SERIAL,a6],d0
    cmp.l #RANDOM_BITS,d0
    ble SetIndex
    bsr.w GetRandomNumber
    move.l d0,[Frame::SERIAL,a6]
    SetIndex:
    clr.w d7
    bra TestIndex
    RepeatSetSerial:
    move.l [Frame::SERIAL,a6],d0
    and.l #$FF,d0
    movea.w d7,a1
    adda.l [Frame::TARGET,a6],a1
    move.b d0,[8,a1]
    move.l [Frame::SERIAL,a6],d0
    asr.l #8,d0
    move.l d0,[Frame::SERIAL,a6]
    addq.w #1,d7
    TestIndex:
    cmp.w #BPB_SERIAL_BYTES,d7
    blt RepeatSetSerial

    ; The parameters, from <BootSectorPrototypes>, unless <Frame::KIND> is negative or not one of its <PROTOTYPES>.
    TestKind:
    tst.w [Frame::KIND,a6]
    blt ClearSum
    cmpi.w #PROTOTYPES,[Frame::KIND,a6]
    bge ClearSum
    move.w [Frame::KIND,a6],d6
    muls #PROTOTYPE_BYTES,d6
    clr.w d7
    bra TestIndex2
    RepeatStepPrototypePlace:
    movea.w d7,a0
    adda.l [Frame::TARGET,a6],a0
    movea.w d6,a1
    adda.l #BootSectorPrototypes,a1
    move.b [a1],[$B,a0]
    addq.w #1,d6
    addq.w #1,d7
    TestIndex2:
    cmp.w #PROTOTYPE_BYTES,d7
    blt RepeatStepPrototypePlace

    ; The last word makes the sum right for a sector that can be started, and wrong for one that can't.
    ClearSum:
    clr.w [Frame::SUM,a6]
    move.l [Frame::TARGET,a6],[Frame::WORD,a6]
    bra TestWord
    RepeatStepSum:
    movea.l [Frame::WORD,a6],a0
    move.w [a0],d0
    add.w d0,[Frame::SUM,a6]
    addq.l #2,[Frame::WORD,a6]
    TestWord:
    move.l [Frame::TARGET,a6],d0
    add.l #SECTOR_BYTES - 2,d0
    cmp.l [Frame::WORD,a6],d0
    bhi RepeatStepSum
    move.w #BOOT_CHECKSUM,d0
    sub.w [Frame::SUM,a6],d0
    movea.l [Frame::WORD,a6],a1
    move.w d0,[a1]
    tst.w [Frame::CAN_START,a6]
    bne Return
    movea.l [Frame::WORD,a6],a0
    addq.w #1,[a0]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a5
    unlk a6
    rts
.endproc

;; Adds up words.
;; Out: d0 = the sum
.proc SumWords
    .enum Frame
        WORDS = 8
        COUNT = $C
    .endenum
    ; D6: the words that are left. D7: the sum.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::COUNT,a6],d6
    movea.l [Frame::WORDS,a6],a5
    clr.w d7
    bra StepCount
    RepeatStepSum:
    add.w [a5]+,d7
    StepCount:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    bne RepeatStepSum
    move.w d7,d0
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a5
    unlk a6
    rts
.endproc

;; Reads a word that has its low byte first, as a boot sector's parameters have.
;; Out: d0 = the word
.proc ReadIntelWord
    .enum Frame
        WORD = 8
    .endenum
    link a6,#-4
    movea.l [Frame::WORD,a6],a0
    move.b [1,a0],d0
    ext.w d0
    and.w #$FF,d0
    asl.w #8,d0
    movea.l [Frame::WORD,a6],a1
    move.b [a1],d1
    ext.w d1
    and.w #$FF,d1
    or.w d1,d0
    unlk a6
    rts
.endproc

;; Asks <prv_lsto>'s routine whether the printer is ready, for <PrintPicture>.
;; Out: d0 = -1 when it is, or 0
.proc GetPrinterStatus
    movem.l d3-d7/a3-a6,-[a7]
    suba.l a5,a5
    movea.l [prv_lsto,a5],a0
    jsr [a0]
    movem.l [a7]+,d3-d7/a3-a6
    rts
.endproc

;; Gives a byte to <prv_lst>'s routine for the printer, for <PrintPicture>. The byte is on the stack twice: for that
;; routine, and for the one that a program may have put before it.
;; Out: d0 = 0 when the printer didn't answer
.proc PrintCharacter
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d0
    movem.l d3-d7/a3-a6,-[a7]
    move.w d0,-[a7]
    move.w d0,-[a7]
    suba.l a5,a5
    movea.l [prv_lst,a5],a0
    jsr [a0]
    addq.w #4,a7
    movem.l [a7]+,d3-d7/a3-a6
    rts
.endproc

;; Asks <prv_auxo>'s routine whether the serial port can take a byte, for <PrintPicture>.
;; Out: d0 = -1 when it can, or 0
.proc GetSerialStatus
    movem.l d3-d7/a3-a6,-[a7]
    suba.l a5,a5
    movea.l [prv_auxo,a5],a0
    jsr [a0]
    movem.l [a7]+,d3-d7/a3-a6
    rts
.endproc

;; Gives a byte to <prv_aux>'s routine for the serial port, for <PrintPicture>.
.proc SendCharacter
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d0
    movem.l d3-d7/a3-a6,-[a7]
    move.w d0,-[a7]
    move.w d0,-[a7]
    suba.l a5,a5
    movea.l [prv_aux,a5],a0
    jsr [a0]
    addq.w #4,a7
    movem.l [a7]+,d3-d7/a3-a6
    rts
.endproc
