; retrocore: style=strict
;; TOS 1.04: THE BIOS'S DISK CALLS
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

;; <hdv_bpb>'s routine, for the BIOS call `Getbpb`: reads a disk's boot sector and works out the disk's parameters. The
;; disk then counts as unchanged, or as maybe changed when it is write protected.
;; Out: d0 = the address of the drive's <Bpb>, or 0 after an error or for a disk that has none
.proc GetDiskParameters
    .enum Frame
        LOCALS = -$C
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
    asl.w #5,d0
    ext.l d0
    movea.l d0,a5
    adda.l #DriveBpbs,a5
    movea.l a5,a4

    ; The first sector, with <etv_critic>'s routine after an error.
    RepeatDoReadFloppy:
    move.w #1,[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    move.l #DiskBuffer,-[a7]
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
    move.l #DiskBuffer + BootSector::SECTOR_BYTES,[a7]
    bsr.w ReadIntelWord
    move.w d0,d7
    ble Skip
    move.b [DiskBuffer + BootSector::CLUSTER_SECTORS],d6
    ext.w d6
    and.w #$FF,d6
    bgt SetSectorBytes
    Skip:
    clr.l d0
    bra.w Return

    ; The parameters.
    SetSectorBytes:
    move.w d7,[a4]
    move.w d6,[Bpb::CLUSTER_SECTORS,a4]
    move.l #DiskBuffer + BootSector::TABLE_SECTORS,[a7]
    bsr.w ReadIntelWord
    move.w d0,[Bpb::TABLE_SECTORS,a4]
    move.w [Bpb::TABLE_SECTORS,a4],d0
    addq.w #1,d0
    move.w d0,[Bpb::SECOND_TABLE,a4]
    move.w [a4],d0
    muls [Bpb::CLUSTER_SECTORS,a4],d0
    move.w d0,[Bpb::CLUSTER_BYTES,a4]
    move.l #DiskBuffer + BootSector::ROOT_ENTRIES,[a7]

    ; An entry of the root directory has 32 bytes.
    bsr.w ReadIntelWord
    asl.w #5,d0
    ext.l d0
    divs [a4],d0
    move.w d0,[Bpb::ROOT_SECTORS,a4]
    move.w [Bpb::SECOND_TABLE,a4],d0
    add.w [Bpb::ROOT_SECTORS,a4],d0
    add.w [Bpb::TABLE_SECTORS,a4],d0
    move.w d0,[Bpb::FIRST_CLUSTER,a4]
    move.l #DiskBuffer + BootSector::SECTORS,[a7]
    bsr.w ReadIntelWord
    sub.w [Bpb::FIRST_CLUSTER,a4],d0
    ext.l d0
    divs [Bpb::CLUSTER_SECTORS,a4],d0
    move.w d0,[Bpb::CLUSTERS,a4]
    clr.w [Bpb::FLAGS,a4]
    move.l #DiskBuffer + BootSector::SIDES,[a7]
    bsr.w ReadIntelWord
    move.w d0,[Bpb::SIDES,a5]
    move.l #DiskBuffer + BootSector::TRACK_SECTORS,[a7]
    bsr.w ReadIntelWord
    move.w d0,[Bpb::TRACK_SECTORS,a5]
    move.w [Bpb::SIDES,a5],d0
    muls [Bpb::TRACK_SECTORS,a5],d0
    move.w d0,[Bpb::CYLINDER_SECTORS,a5]
    move.l #DiskBuffer + BootSector::HIDDEN_SECTORS,[a7]
    bsr.w ReadIntelWord
    move.w d0,[Bpb::HIDDEN_SECTORS,a5]
    move.l #DiskBuffer + BootSector::SECTORS,[a7]
    bsr.w ReadIntelWord
    ext.l d0
    divs [Bpb::CYLINDER_SECTORS,a5],d0
    move.w d0,[Bpb::TRACKS,a5]

    ; The serial number, and the disk's state.
    clr.w d7
    bra TestIndex
    RepeatSetSerial:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    movea.w d7,a1
    adda.l #DiskBuffer,a1
    move.b [BootSector::SERIAL,a1],[Bpb::SERIAL,a0]
    addq.w #1,d7
    TestIndex:
    cmp.w #BPB_SERIAL_BYTES,d7
    blt RepeatSetSerial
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
;; Out: d0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>, or an error's code: a word, whose high word is what the frames
;;   since the drive's last use left there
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

;; Finds out for certain whether a disk that may have been changed was: by the serial number in its boot sector.
;; Out: d0 = 0, <SURELY_CHANGED> or an error's code
.proc CheckDisk
    .enum Frame
        DRIVE = 8
    .endenum
    ; D5: the result. D6: the drive. D7: the state.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::DRIVE,a6],d6
    move.w d6,d0
    asl.w #5,d0
    ext.l d0
    movea.l d0,a5
    adda.l #DriveBpbs,a5
    move.w d6,[a7]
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

    ; Reads the boot sector, with <etv_critic>'s routine after an error.
    RepeatDoReadFloppy:
    move.w #1,[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    move.w d6,-[a7]
    clr.l -[a7]
    move.l #DiskBuffer,-[a7]
    jsr [ReadFloppy]
    adda.w #$10,a7
    move.l d0,d5
    tst.l d5
    bge TestResult
    move.w d6,[a7]
    move.l d5,d0
    move.w d0,-[a7]
    jsr [CallCritic]
    addq.l #2,a7
    move.l d0,d5
    TestResult:
    cmp.l #RETRY,d5
    beq RepeatDoReadFloppy
    tst.l d5
    bge SetState
    move.l d5,d0
    bra Return

    ; Compares the serial numbers.
    SetState:
    clr.w d7
    bra TestState2
    RepeatTestSerial:
    movea.l #DiskBuffer,a0
    move.b [BootSector::SERIAL,a0,d7.w],d0
    ext.w d0
    move.b [Bpb::SERIAL,a5,d7.w],d1
    ext.w d1
    cmp.w d1,d0
    beq StepState
    moveq #SURELY_CHANGED,d0
    bra Return
    StepState:
    addq.w #1,d7
    TestState2:
    cmp.w #3,d7
    blt RepeatTestSerial

    ; It is the same disk.
    movea.w d6,a0
    adda.l #ProtectedSince,a0
    movea.w d6,a1
    adda.l #ProtectedNow,a1
    move.b [a1],[a0]
    bne Answer
    movea.w d6,a0
    adda.l #DiskStates,a0
    clr.b [a0]
    Answer:
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a5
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
    bne Skip
    moveq #ERROR_CHANGED,d6
    Skip:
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
;; through <DiskBuffer> when the buffer's address is odd, as the DMA chip only has even ones.
;; Out: d0 = 0, or an error's code
.proc TransferSectors
    .enum Frame
        LOCALS = -6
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
    asl.w #5,d0
    ext.l d0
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
    bne Skip
    moveq #USUAL_TRACK_SECTORS,d0
    move.w d0,[Bpb::CYLINDER_SECTORS,a5]
    move.w d0,[Bpb::TRACK_SECTORS,a5]
    Skip:
    bra.w TestCount2

    ; The place on the disk, and how many sectors to take at once.
    RepeatTestIsOdd:
    tst.w [Frame::IS_ODD,a6]
    beq SetTarget
    move.l #DiskBuffer,d0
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
    StepTrackSector:
    addq.w #1,d4

    ; Writes, and reads back what it has written if <_fverify> says so.
    RepeatTestDirection:
    btst #WRITES_BIT,[Frame::DIRECTION + 1,a6]
    beq.w DoReadFloppy
    move.l [Frame::TARGET,a6],d0
    cmp.l [Frame::BUFFER,a6],d0
    beq DoWriteFloppy
    move.l [Frame::TARGET,a6],[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    jsr [CopySector]
    addq.l #4,a7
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
    bne Skip2
    tst.w [_fverify]
    beq Skip2
    move.w d3,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    move.l #DiskBuffer,-[a7]
    jsr [VerifyFloppy]
    adda.w #$10,a7
    move.l d0,d7
    tst.l d7
    bne Skip2
    move.l #DiskBuffer,[a7]
    bsr.w ReadIntelWord
    tst.w d0
    beq Skip2
    moveq #ERROR_BAD_SECTORS,d7
    Skip2:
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
    move.l #DiskBuffer,-[a7]
    jsr [ReadFloppy]
    adda.w #$10,a7
    tst.l d0
    bne TestProtectedNow
    clr.w d7
    bra Skip

    ; A drive with a disk that can't be read, or with none. An empty drive looks write protected.
    TestProtectedNow:
    tst.b [ProtectedNow]
    bne Skip
    moveq #BOOT_UNREADABLE,d0
    bra Return
    Skip:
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
    move.l #DiskBuffer,-[a7]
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

    ; The parameters, from <BootSectorPrototypes>, unless <Frame::KIND> is negative.
    TestKind:
    tst.w [Frame::KIND,a6]
    blt ClearSum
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
    ; D7: the sum.
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra StepCount
    RepeatStepSum:
    movea.l [Frame::WORDS,a6],a0
    move.w [a0],d0
    add.w d0,d7
    addq.l #2,[Frame::WORDS,a6]
    StepCount:
    move.w [Frame::COUNT,a6],d0
    subq.w #1,[Frame::COUNT,a6]
    tst.w d0
    bne RepeatStepSum
    move.w d7,d0
    tst.l [a7]+
    movem.l [a7]+,d7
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

;; Clears memory, 256 bytes at a time but for the ends.
;; Uses: d0-d2, a0-a2
.proc ClearMemory
    .enum Frame
        START = 4
        END = 8
    .endenum
    movea.l [Frame::START,a7],a0
    movea.l [Frame::END,a7],a1
    movem.l d3-d7/a3,-[a7]
    moveq #0,d1
    moveq #0,d2
    moveq #0,d3
    moveq #0,d4
    moveq #0,d5
    moveq #0,d6
    moveq #0,d7
    movea.w d7,a3
    move.l a0,d0
    btst #0,d0
    beq IsEven
    move.b d1,[a0]+
    IsEven:
    move.l a1,d0
    sub.l a0,d0
    and.l #$FFFFFF00,d0
    beq NextByte
    lea [0,a0,d0.l],a0
    movea.l a0,a2
    lsr.l #8,d0
    NextBlock:
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    subq.l #1,d0
    bne NextBlock
    NextByte:
    cmpa.l a0,a1
    beq Done
    move.b d1,[a0]+
    bra NextByte
    Done:
    movem.l [a7]+,d3-d7/a3
    rts
.endproc
