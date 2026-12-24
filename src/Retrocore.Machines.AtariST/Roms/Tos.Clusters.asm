; retrocore: style=strict
;; TOS: GEMDOS'S SECTORS AND CLUSTERS
;;
;; What GEMDOS keeps of a disk, its four buffers for sectors, the file allocation table, and the transfers between a
;; file and the memory. The table and the root directory count as files whose clusters come before those of the files,
;; and so have negative numbers: a sector's number is then a cluster's times the cluster's sectors, and <Disk> has what
;; is to be added for the disk's own number. Tos.asm describes the system as a whole.

;; Finds a directory's record that can be spared, and takes it out of the tree of its disk.
;; Out: d0 = the address of the record, or 0
.proc TakeUnusedDirectory
    ; D7: the drive.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    clr.w d7
    bra TestDrive
    NextDrive:
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Disks,a0
    movea.l [a0],a5
    move.l a5,d0
    beq StepDrive
    movea.l [Disk::ROOT,a5],a4
    move.l a4,d0
    beq StepDrive
    move.l a4,[a7]
    bsr FindUnusedDirectory
    movea.l d0,a4
    move.l a4,d0
    beq StepDrive
    tst.l [Directory::FILE,a4]
    beq HasNoFile
    move.l [Directory::FILE,a4],[a7]
    jsr [FreeRecord]

    ; The directory that it is in no longer has it.
    HasNoFile:
    movea.l [Directory::PARENT,a4],a3
    cmpa.l [Directory::CHILD,a3],a4
    bne IsNotFirst
    move.l [Directory::NEXT,a4],[Directory::CHILD,a3]
    bra Found
    IsNotFirst:
    movea.l [Directory::CHILD,a3],a3
    bra TestChild
    NextChild:
    movea.l [Directory::NEXT,a3],a3
    TestChild:
    cmpa.l [Directory::NEXT,a3],a4
    bne NextChild
    move.l [Directory::NEXT,a4],[Directory::NEXT,a3]
    Found:
    move.l a4,d0
    bra Return
    StepDrive:
    addq.w #1,d7
    TestDrive:
    cmp.w #DRIVE_COUNT,d7
    blt NextDrive
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; Looks in a directory and those after it for one without known directories in it and without open files that isn't a
;; program's current one, isn't a root, and hasn't been used in this call.
;; In: a7 = the stack, with the return address and the first directory
;; Out: d0 = the address of the record, or 0
.proc FindUnusedDirectory
    .enum Frame
        DIRECTORY = 8
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a5
    NextDirectory:
    tst.b [Directory::IS_BUSY,a5]
    bne LookInside
    tst.l [Directory::CHILD,a5]
    bne LookInside
    tst.l [Directory::FILES,a5]
    bne LookInside
    tst.l [Directory::PARENT,a5]
    beq LookInside
    move.b [RecordGroup::LAST_USE - RecordGroup::RECORDS,a5],d0
    ext.w d0
    cmp.b [CallCount],d0
    beq LookInside

    ; No program may be in it.
    clr.w d7
    bra TestCurrent
    NextCurrent:
    movea.l #DirectoryUses,a0
    tst.b [0,a0,d7.w]
    beq StepCurrent
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    cmpa.l [a0],a5
    beq TestFound
    StepCurrent:
    addq.w #1,d7
    TestCurrent:
    cmp.w #DIRECTORY_COUNT,d7
    blt NextCurrent
    TestFound:
    cmp.w #DIRECTORY_COUNT,d7
    bne LookInside
    move.l a5,d0
    bra Return

    ; Those in it.
    LookInside:
    movea.l [Directory::CHILD,a5],a4
    move.l a4,d0
    beq StepDirectory
    move.l a4,[a7]
    bsr FindUnusedDirectory
    movea.l d0,a4
    move.l a4,d0
    beq StepDirectory
    move.l a4,d0
    bra Return
    StepDirectory:
    movea.l [Directory::NEXT,a5],a5
    move.l a5,d0
    bne HasNext
    clr.l d0
    bra Return
    HasNext:
    bra NextDirectory
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Makes the records of a disk, its root directory and the two files for the root directory and the table.
;; Out: d0 = the address of the <Disk>
.proc MakeDisk
    .enum Frame
        DRIVE = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    jsr [TakeRecord]
    movea.l d0,a5
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Disks,a0
    move.l a5,[a0]
    jsr [TakeRecord]
    move.l d0,[Disk::ROOT,a5]
    jsr [TakeRecord]
    move.l d0,-[a7]
    movea.l [Disk::ROOT,a5],a0
    move.l [a7]+,[Directory::FILE,a0]
    jsr [TakeRecord]
    move.l d0,[Disk::TABLE,a5]
    move.l a5,d0
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Makes the records of a disk with the parameters that the BIOS has read from it.
;; Out: d0 = 0
.proc AddDisk
    .enum Frame
        LOCALS = -$20
        UNUSED = -$20
        TABLE_CLUSTERS = -$1C
        ROOT_CLUSTERS = -$1A
        TABLE_SECTORS = -$18
        ROOT_SECTORS = -$16
        CLUSTER_SECTORS = -$14
        SECTOR_BYTES = -$12
        DISK = -$10
        ROOT = -$C
        ROOT_FILE = -8
        TABLE = -4
        PARAMETERS = 8
        DRIVE = $C
    .endenum
    link a6,#Frame::LOCALS
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [a0],[Frame::SECTOR_BYTES,a6]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::CLUSTER_SECTORS,a0],[Frame::CLUSTER_SECTORS,a6]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::ROOT_SECTORS,a0],[Frame::ROOT_SECTORS,a6]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::TABLE_SECTORS,a0],[Frame::TABLE_SECTORS,a6]
    move.w [Frame::DRIVE,a6],[a7]
    bsr MakeDisk
    move.l d0,[Frame::DISK,a6]

    ; The parameters.
    movea.l [Frame::DISK,a6],a0
    move.l [Disk::ROOT,a0],[Frame::ROOT,a6]
    movea.l [Frame::DISK,a6],a0
    move.w [Frame::TABLE_SECTORS,a6],[Disk::TABLE_SECTORS,a0]
    movea.l [Frame::ROOT,a6],a0
    move.l [Directory::FILE,a0],[Frame::ROOT_FILE,a6]
    movea.l [Frame::DISK,a6],a0
    move.w [Frame::DRIVE,a6],[Disk::DRIVE,a0]
    movea.l [Frame::ROOT_FILE,a6],a0
    move.l [Frame::DISK,a6],[OpenFile::DISK,a0]
    movea.l [Frame::ROOT,a6],a0
    move.l [Frame::DISK,a6],[Directory::DISK,a0]
    movea.l [Frame::ROOT,a6],a0
    clr.b [a0]
    movea.l [Frame::DISK,a6],a0
    movea.l [Frame::PARAMETERS,a6],a1
    move.w [Bpb::SECOND_TABLE,a1],[Disk::SECOND_TABLE,a0]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::FLAGS,a0],d0
    and.w #1,d0
    movea.l [Frame::DISK,a6],a1
    move.w d0,[Disk::HAS_WORDS,a1]
    .if TOS_VERSION >= $206
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::FLAGS,a0],d0
    and.w #BPB_ONE_TABLE,d0
    movea.l [Frame::DISK,a6],a1
    move.w d0,[Disk::HAS_ONE_TABLE,a1]
    .endif
    movea.l [Frame::DISK,a6],a0
    move.w [Frame::CLUSTER_SECTORS,a6],[Disk::CLUSTER_SECTORS,a0]
    movea.l [Frame::DISK,a6],a0
    movea.l [Frame::PARAMETERS,a6],a1
    move.w [Bpb::CLUSTER_BYTES,a1],[Disk::CLUSTER_BYTES,a0]
    movea.l [Frame::DISK,a6],a0
    move.w [Frame::SECTOR_BYTES,a6],[Disk::SECTOR_BYTES,a0]
    movea.l [Frame::DISK,a6],a0
    movea.l [Frame::PARAMETERS,a6],a1
    move.w [Bpb::CLUSTERS,a1],[Disk::CLUSTERS,a0]

    ; The logarithms and masks, with which shifts do for divisions.
    move.w [Frame::CLUSTER_SECTORS,a6],[a7]
    jsr [GetLogarithm]
    move.w d0,-[a7]
    movea.l [Frame::DISK,a6],a0
    move.w [a7]+,[Disk::CLUSTER_SECTORS_SHIFT,a0]
    movea.l [Frame::DISK,a6],a0
    movea.l [Frame::DISK,a6],a1
    movea.w [Disk::CLUSTER_SECTORS_SHIFT,a1],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],[Disk::CLUSTER_SECTORS_MASK,a0]
    move.w [Frame::SECTOR_BYTES,a6],[a7]
    jsr [GetLogarithm]
    move.w d0,-[a7]
    movea.l [Frame::DISK,a6],a0
    move.w [a7]+,[Disk::SECTOR_SHIFT,a0]
    movea.l [Frame::DISK,a6],a0
    movea.l [Frame::DISK,a6],a1
    movea.w [Disk::SECTOR_SHIFT,a1],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],[Disk::SECTOR_MASK,a0]
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::CLUSTER_BYTES,a0],[a7]
    jsr [GetLogarithm]
    move.w d0,-[a7]
    movea.l [Frame::DISK,a6],a0
    move.w [a7]+,[Disk::CLUSTER_SHIFT,a0]

    ; The root directory's file, whose clusters end with -2.
    move.w [Frame::ROOT_SECTORS,a6],d0
    muls [Frame::SECTOR_BYTES,a6],d0
    movea.l [Frame::ROOT_FILE,a6],a1
    move.l d0,[OpenFile::BYTES,a1]
    move.w [Frame::ROOT_SECTORS,a6],d0
    add.w [Frame::CLUSTER_SECTORS,a6],d0
    subq.w #1,d0
    ext.l d0
    divs [Frame::CLUSTER_SECTORS,a6],d0
    move.w d0,[Frame::ROOT_CLUSTERS,a6]
    moveq #-1,d0
    sub.w [Frame::ROOT_CLUSTERS,a6],d0
    movea.l [Frame::ROOT_FILE,a6],a1
    move.w d0,[OpenFile::CLUSTER,a1]
    movea.l [Frame::ROOT,a6],a1
    move.w d0,[Directory::CLUSTER,a1]

    ; The table's file, whose clusters come before those.
    move.w [Frame::TABLE_SECTORS,a6],d0
    add.w [Frame::CLUSTER_SECTORS,a6],d0
    subq.w #1,d0
    ext.l d0
    divs [Frame::CLUSTER_SECTORS,a6],d0
    move.w d0,[Frame::TABLE_CLUSTERS,a6]
    movea.l [Frame::DISK,a6],a0
    move.l [Disk::TABLE,a0],[Frame::TABLE,a6]
    movea.l [Frame::ROOT,a6],a0
    move.w [Directory::CLUSTER,a0],d0
    sub.w [Frame::TABLE_CLUSTERS,a6],d0
    movea.l [Frame::TABLE,a6],a1
    move.w d0,[OpenFile::CLUSTER,a1]
    movea.l [Frame::TABLE,a6],a0
    move.l [Frame::DISK,a6],[OpenFile::DISK,a0]

    ; What the numbers of the sectors need added.
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::SECOND_TABLE,a0],d0
    movea.l [Frame::TABLE,a6],a1
    move.w [OpenFile::CLUSTER,a1],d1
    muls [Frame::CLUSTER_SECTORS,a6],d1
    sub.w d1,d0
    movea.l [Frame::DISK,a6],a1
    move.w d0,[a1]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::SECOND_TABLE,a0],d0
    add.w [Frame::TABLE_SECTORS,a6],d0
    movea.l [Frame::ROOT,a6],a1
    move.w [Directory::CLUSTER,a1],d1
    muls [Frame::CLUSTER_SECTORS,a6],d1
    sub.w d1,d0
    movea.l [Frame::DISK,a6],a1
    move.w d0,[Disk::ROOT_OFFSET,a1]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::FIRST_CLUSTER,a0],d0
    move.w [Frame::CLUSTER_SECTORS,a6],d1
    asl.w #1,d1
    sub.w d1,d0
    movea.l [Frame::DISK,a6],a1
    move.w d0,[Disk::FILE_OFFSET,a1]

    ; The table's first three bytes aren't for clusters, nor is the fourth of one with 16 bits.
    movea.l [Frame::TABLE,a6],a0
    move.l #3,[OpenFile::PLACE,a0]
    movea.l [Frame::TABLE,a6],a0
    move.w #3,[OpenFile::PLACE_BYTE,a0]
    move.w [Frame::TABLE_SECTORS,a6],d0
    muls [Frame::SECTOR_BYTES,a6],d0
    movea.l [Frame::TABLE,a6],a1
    move.l d0,[OpenFile::BYTES,a1]
    clr.l d0
    unlk a6
    rts
.endproc

.if TOS_VERSION >= $206
;; Empties the buffers of a drive that haven't changed: its disk may be another one.
;; In: a7 = the stack, with the return address and the drive
.proc ForgetBuffers
    .enum Frame
        DRIVE = 8
    .endenum
    ; D7: the drive. A4: the list. A5: the buffer.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::DRIVE,a6],d7
    movea.l #_bufl,a4
    bra TestList
    NextList:
    movea.l [a4],a5
    bra TestBuffer
    NextBuffer:
    cmp.w [SectorBuffer::DRIVE,a5],d7
    bne StepBuffer
    tst.w [SectorBuffer::CHANGED,a5]
    bne StepBuffer
    move.w #NO_DRIVE,[SectorBuffer::DRIVE,a5]
    StepBuffer:
    movea.l [a5],a5
    TestBuffer:
    move.l a5,d0
    bne NextBuffer
    addq.l #4,a4
    TestList:
    cmpa.l #_bufl + 4 * BUFFER_LISTS,a4
    bcs NextList
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc
.endif

;; Writes a buffer that was changed, and with it all changed ones of the same drive and kind; from TOS 2.05 on, all
;; changed ones of the drive that are in the same list, also when the buffer itself hasn't changed. A sector of the
;; table goes to both tables; from TOS 2.06 on only to one, if the disk has no other.
;; In: a7 = the stack, with the return address and the buffer
.proc WriteBuffer
    .enum Frame
        .if TOS_VERSION >= $200
        LOCALS = -2
        LIST = -2
        .endif
        BUFFER = 8
    .endenum
    ; D6: the drive. D7: the kind.
    .if TOS_VERSION >= $200
    link a6,#Frame::LOCALS
    .else
    link a6,#0
    .endif
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::BUFFER,a6],a5
    .if TOS_VERSION < $200
    cmpi.w #NO_DRIVE,[SectorBuffer::DRIVE,a5]
    beq.w Return
    tst.w [SectorBuffer::CHANGED,a5]
    beq.w Return
    .endif
    movea.l [SectorBuffer::DISK,a5],a4
    move.w [SectorBuffer::KIND,a5],d7
    move.w [SectorBuffer::DRIVE,a5],d6
    cmp.w #FILE_SECTOR,d7
    beq IsFiles
    clr.w d0
    bra HasList
    IsFiles:
    moveq #1,d0
    HasList:
    .if TOS_VERSION >= $200
    move.w d0,[Frame::LIST,a6]
    movea.w [Frame::LIST,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #_bufl,a0
    movea.l [a0],a5
    .else
    asl.w #2,d0
    ext.l d0
    movea.l d0,a5
    adda.l #_bufl,a5
    .endif
    bra.w TestBuffer
    NextBuffer:
    cmp.w [SectorBuffer::DRIVE,a5],d6
    bne.w StepBuffer
    tst.w [SectorBuffer::CHANGED,a5]
    beq.w StepBuffer
    .if TOS_VERSION >= $200
    move.w [SectorBuffer::KIND,a5],d7
    .else
    cmp.w [SectorBuffer::KIND,a5],d7
    bne.w StepBuffer
    .endif

    ; An error leaves the buffer empty.
    move.w #NO_DRIVE,[SectorBuffer::DRIVE,a5]
    move.w d6,[a7]
    movea.w d7,a0
    adda.l a0,a0
    move.w [Disk::TABLE_OFFSET,a4,a0.l],-[a7]
    move.w [SectorBuffer::SECTOR,a5],d0
    add.w d0,[a7]
    move.w #1,-[a7]
    move.l [SectorBuffer::BYTES,a5],-[a7]
    move.l #WRITE_SECTORS,-[a7]
    jsr [CallBios]
    adda.w #$C,a7
    move.l d0,[LastError]
    beq TestTable
    move.w d6,[ErrorDrive]
    move.l [LastError],[a7]
    move.l #CallReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    TestTable:
    tst.w d7
    bne Written
    .if TOS_VERSION >= $206
    tst.w [Disk::HAS_ONE_TABLE,a4]
    bne Written
    .endif

    ; The first table, too.
    move.w d6,[a7]
    move.w [SectorBuffer::SECTOR,a5],-[a7]
    move.w [a4],d0
    add.w d0,[a7]
    move.w [Disk::TABLE_SECTORS,a4],d0
    sub.w d0,[a7]
    move.w #1,-[a7]
    move.l [SectorBuffer::BYTES,a5],-[a7]
    move.l #WRITE_SECTORS,-[a7]
    jsr [CallBios]
    adda.w #$C,a7
    move.l d0,[LastError]
    beq Written
    move.w d6,[ErrorDrive]
    move.l [LastError],[a7]
    move.l #CallReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    Written:
    move.w d6,[SectorBuffer::DRIVE,a5]
    clr.w [SectorBuffer::CHANGED,a5]
    StepBuffer:
    movea.l [a5],a5
    TestBuffer:
    move.l a5,d0
    bne.w NextBuffer
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

.if TOS_VERSION >= $200
;; Writes all buffers that have changed, drive by drive, for each the files' first and then the tables' and the
;; directories'.
.proc WriteBuffers
    ; D6: the list. D7: the drive.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    clr.w d7
    bra TestDrive
    NextDrive:
    moveq #BUFFER_LISTS - 1,d6
    bra TestList
    NextList:
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #_bufl,a0
    movea.l [a0],a5
    bra TestBuffer

    ; The first one that has changed is enough: <WriteBuffer> writes the others with it.
    NextBuffer:
    cmp.w [SectorBuffer::DRIVE,a5],d7
    bne StepBuffer
    tst.w [SectorBuffer::CHANGED,a5]
    beq StepBuffer
    move.l a5,[a7]
    bsr.w WriteBuffer
    bra StepList
    StepBuffer:
    movea.l [a5],a5
    TestBuffer:
    move.l a5,d0
    bne NextBuffer
    StepList:
    subq.w #1,d6
    TestList:
    tst.w d6
    bge NextList
    addq.w #1,d7
    TestDrive:
    cmp.w #MOST_DRIVES,d7
    blt NextDrive
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a5
    unlk a6
    rts
.endproc
.endif

;; Reads or writes a file's sectors without the buffers. Buffers that have any of these sectors are written before, and
;; then are empty.
.proc TransferDirectly
    .enum Frame
        WRITES = 8
        COUNT = $A
        SECTOR = $C
        ADDRESS = $E
        DISK = $12
    .endenum
    link a6,#0
    .if TOS_VERSION >= $200
    ; D5: the first sector. D6: the one after the last. D7: the drive.
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::SECTOR,a6],d5
    move.w d5,d6
    add.w [Frame::COUNT,a6],d6
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::DRIVE,a0],d7
    .if TOS_VERSION >= $206

    ; When the disk may be another, its buffers are of no use.
    move.w d7,[a7]
    move.w #BIOS_MEDIA_CHANGE,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    cmp.l #MAYBE_OTHER_DISK,d0
    bne IsSameDisk
    move.w d7,[a7]
    bsr.w ForgetBuffers
    IsSameDisk:
    .endif
    .else
    movem.l d7/a5,-[a7]
    .endif
    movea.l [_bufl + 4],a5
    bra TestBuffer
    NextBuffer:
    .if TOS_VERSION >= $200
    cmp.w [SectorBuffer::DRIVE,a5],d7
    bne StepBuffer
    cmp.w [SectorBuffer::SECTOR,a5],d5
    bgt StepBuffer
    cmp.w [SectorBuffer::SECTOR,a5],d6
    ble StepBuffer
    tst.w [SectorBuffer::CHANGED,a5]
    beq HasNoChange
    .else
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::DRIVE,a0],d0
    cmp.w [SectorBuffer::DRIVE,a5],d0
    bne StepBuffer
    move.w [SectorBuffer::SECTOR,a5],d0
    cmp.w [Frame::SECTOR,a6],d0
    blt StepBuffer
    move.w [Frame::SECTOR,a6],d0
    add.w [Frame::COUNT,a6],d0
    cmp.w [SectorBuffer::SECTOR,a5],d0
    ble StepBuffer
    .endif
    move.l a5,[a7]
    bsr.w WriteBuffer
    HasNoChange:
    move.w #NO_DRIVE,[SectorBuffer::DRIVE,a5]
    StepBuffer:
    movea.l [a5],a5
    TestBuffer:
    move.l a5,d0
    bne NextBuffer
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::DRIVE,a0],[a7]
    .if TOS_VERSION >= $200
    move.w d5,-[a7]
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::FILE_OFFSET,a0],d0
    .else
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::FILE_OFFSET,a0],-[a7]
    move.w [Frame::SECTOR,a6],d0
    .endif
    add.w d0,[a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.l [Frame::ADDRESS,a6],-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    move.w #BIOS_SECTORS,-[a7]
    jsr [CallBios]
    adda.w #$C,a7
    move.l d0,[LastError]
    beq Return
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::DRIVE,a0],[ErrorDrive]
    move.l [LastError],[a7]
    move.l #CallReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    Return:
    tst.l [a7]+
    .if TOS_VERSION >= $200
    movem.l [a7]+,d5-d7/a5
    .else
    movem.l [a7]+,a5
    .endif
    unlk a6
    rts
.endproc

;; Finds a disk's sector in the buffers, or reads it into the one that has been unused longest.
;; Out: d0 = the address of the sector's bytes
.proc GetSector
    .enum Frame
        LOCALS = -$10
        NUMBER = -$10
        LIST = -$C
        .if TOS_VERSION >= $206
        LINK = -8
        EMPTY = -4
        .else
        EMPTY = -8
        LAST = -4
        .endif
        SECTOR = 8
        DISK = $A
        CHANGES = $E
    .endenum
    ; D3, from TOS 2.06 on: the drive. D4: the change. D6: the kind. D7: the sector.
    link a6,#Frame::LOCALS
    .if TOS_VERSION >= $206
    movem.l d2-d7/a3-a5,-[a7]
    .else
    movem.l d3-d7/a3-a5,-[a7]
    .endif

    ; Only the numbers just below 0 are negative ones, those of the root directory and the table. All others are numbers
    ; over $7FFF of a large disk.
    move.w [Frame::SECTOR,a6],d7
    movea.l [Frame::DISK,a6],a5
    .if TOS_VERSION >= $206
    move.w [Disk::DRIVE,a5],d3
    .endif
    movea.w d7,a0
    move.l a0,[Frame::NUMBER,a6]
    tst.w d7
    bge IsUnsigned
    move.w [a5],d0
    neg.w d0
    sub.w [Disk::SECOND_TABLE,a5],d0
    cmp.w d0,d7
    bge HasNumber
    IsUnsigned:
    move.l #$FFFF,d0
    and.l d0,[Frame::NUMBER,a6]

    ; The kind of the sector, and the list of its buffers.
    HasNumber:
    movea.l [Disk::ROOT,a5],a0
    move.w [Directory::CLUSTER,a0],d0
    move.w [Disk::CLUSTER_SECTORS_SHIFT,a5],d1
    asl.w d1,d0
    ext.l d0
    move.l [Frame::NUMBER,a6],d1
    cmp.l d1,d0
    ble TestRoot
    clr.w d6
    bra HasKind
    TestRoot:
    tst.l [Frame::NUMBER,a6]
    bge IsFile
    moveq #1,d6
    bra HasKind
    IsFile:
    moveq #FILE_SECTOR,d6
    HasKind:
    clr.l [Frame::EMPTY,a6]
    cmp.w #FILE_SECTOR,d6
    beq IsSecondList
    clr.w d0
    bra HasList
    IsSecondList:
    moveq #1,d0
    HasList:
    asl.w #2,d0

    ; Looks for the sector, and for an empty buffer.
    ext.l d0
    add.l #_bufl,d0
    move.l d0,[Frame::LIST,a6]
    .if TOS_VERSION >= $206
    movea.l [Frame::LIST,a6],a0
    move.l a0,[Frame::LINK,a6]
    movea.l [a0],a4
    bra TestBuffer
    .else
    movea.l [Frame::LIST,a6],a3
    movea.l [a3],a4
    bra TestBuffer
    .endif
    NextBuffer:
    .if TOS_VERSION >= $206
    cmp.w [SectorBuffer::DRIVE,a4],d3
    .else
    move.w [SectorBuffer::DRIVE,a4],d0
    cmp.w [Disk::DRIVE,a5],d0
    .endif
    bne TestEmpty
    cmp.w [SectorBuffer::SECTOR,a4],d7
    bne TestEmpty
    bra TestFound
    TestEmpty:
    cmpi.w #NO_DRIVE,[SectorBuffer::DRIVE,a4]
    bne StepBuffer
    move.l a4,[Frame::EMPTY,a6]
    StepBuffer:
    .if TOS_VERSION >= $206
    movea.l a4,a0
    move.l a0,[Frame::LINK,a6]
    movea.l [a0],a4
    .else
    movea.l a4,a3
    movea.l [a3],a4
    .endif
    TestBuffer:
    move.l a4,d0
    bne NextBuffer
    TestFound:
    move.l a4,d0
    bne.w IsFound
    tst.l [Frame::EMPTY,a6]
    beq Read
    movea.l [Frame::EMPTY,a6],a4

    ; The empty buffer, or else the last in the list, which is written first. A buffer whose disk may be another also
    ; comes here.
    .if TOS_VERSION >= $206
    Read:
    move.w d3,[a7]
    move.w #BIOS_MEDIA_CHANGE,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    cmp.l #MAYBE_OTHER_DISK,d0
    bne ReadAgain
    move.w d3,[a7]
    bsr.w ForgetBuffers
    ReadAgain:
    movea.l [Frame::LIST,a6],a0
    move.l a0,[Frame::LINK,a6]
    movea.l [a0],a3
    .else
    Read:
    movea.l [Frame::LIST,a6],a3
    move.l [a3],[Frame::LAST,a6]
    .endif
    bra TestLast
    NextLast:
    .if TOS_VERSION >= $206
    cmpa.l a3,a4
    .else
    cmpa.l [Frame::LAST,a6],a4
    .endif
    beq HasBuffer
    .if TOS_VERSION >= $206
    movea.l a3,a0
    move.l a0,[Frame::LINK,a6]
    movea.l [a0],a3
    .else
    movea.l [Frame::LAST,a6],a3
    move.l [a3],[Frame::LAST,a6]
    .endif
    TestLast:
    .if TOS_VERSION >= $206
    tst.l [a3]
    .else
    movea.l [Frame::LAST,a6],a0
    tst.l [a0]
    .endif
    bne NextLast
    HasBuffer:
    .if TOS_VERSION >= $206
    movea.l a3,a4
    cmpi.w #NO_DRIVE,[SectorBuffer::DRIVE,a4]
    beq IsWritten
    tst.w [SectorBuffer::CHANGED,a4]
    beq IsWritten
    move.l a4,[a7]
    bsr.w WriteBuffer
    IsWritten:
    move.w #NO_DRIVE,[SectorBuffer::DRIVE,a4]
    move.w d3,[a7]
    .else
    movea.l [Frame::LAST,a6],a4
    .if TOS_VERSION = $205
    cmpi.w #NO_DRIVE,[SectorBuffer::DRIVE,a4]
    beq IsWritten
    tst.w [SectorBuffer::CHANGED,a4]
    beq IsWritten
    .endif
    move.l a4,[a7]
    bsr.w WriteBuffer
    IsWritten:
    move.w #-1,[SectorBuffer::SECTOR,a4]
    move.w [Disk::DRIVE,a5],[a7]
    .endif
    move.w d7,-[a7]
    movea.w d6,a0
    adda.l a0,a0
    move.w [Disk::TABLE_OFFSET,a5,a0.l],d0
    add.w d0,[a7]
    move.w #1,-[a7]
    move.l [SectorBuffer::BYTES,a4],-[a7]
    clr.w -[a7]
    move.w #BIOS_SECTORS,-[a7]
    jsr [CallBios]
    adda.w #$C,a7
    move.l d0,[LastError]
    beq IsRead
    .if TOS_VERSION >= $206
    move.w d3,[ErrorDrive]
    .else
    move.w [Disk::DRIVE,a5],[ErrorDrive]
    .endif
    move.l [LastError],[a7]
    move.l #CallReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    IsRead:
    move.w d7,[SectorBuffer::SECTOR,a4]
    clr.w [SectorBuffer::CHANGED,a4]
    move.w d6,[SectorBuffer::KIND,a4]
    .if TOS_VERSION >= $206
    move.w d3,[SectorBuffer::DRIVE,a4]
    .else
    move.w [Disk::DRIVE,a5],[SectorBuffer::DRIVE,a4]
    .endif
    move.l a5,[SectorBuffer::DISK,a4]
    bra MoveToFront

    ; The sector is there, but the disk may be another.
    IsFound:
    move.w [SectorBuffer::DRIVE,a4],[a7]
    move.w #BIOS_MEDIA_CHANGE,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    move.w d0,d4
    beq MoveToFront
    cmp.w #MAYBE_OTHER_DISK,d4
    .if TOS_VERSION >= $206
    bne TestOther
    move.w [SectorBuffer::DRIVE,a4],[a7]
    bsr.w ForgetBuffers
    bra.w ReadAgain
    bra MoveToFront
    TestOther:
    .else
    beq.w Read
    .endif
    cmp.w #OTHER_DISK,d4
    bne MoveToFront
    move.w [SectorBuffer::DRIVE,a4],[ErrorDrive]
    move.l #ERROR_DISK_CHANGED,[LastError]
    move.l [LastError],[a7]
    move.l #CallReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7

    ; The buffer is now the list's first.
    MoveToFront:
    .if TOS_VERSION >= $206
    movea.l [Frame::LINK,a6],a0
    move.l [a4],[a0]
    .else
    move.l [a4],[a3]
    .endif
    movea.l [Frame::LIST,a6],a0
    move.l [a0],[a4]
    movea.l [Frame::LIST,a6],a0
    move.l a4,[a0]
    tst.w [Frame::CHANGES,a6]
    beq Return
    move.w #1,[SectorBuffer::CHANGED,a4]
    Return:
    move.l [SectorBuffer::BYTES,a4],d0
    tst.l [a7]+
    .if TOS_VERSION >= $206
    movem.l [a7]+,d3-d7/a3-a5
    .else
    movem.l [a7]+,d4-d7/a3-a5
    .endif
    unlk a6
    rts
.endproc

;; Gets a sector of the file allocation table, and keeps in <TableSector> and the variables with it which one that was.
;; Out: d0 = the address of the sector's bytes
.proc GetTableSector
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        SECTOR = 8
        DISK = $A
        CHANGES = $E
    .endenum
    link a6,#Frame::LOCALS
    move.w #1,[TableSectorIsOld]
    move.w [Frame::CHANGES,a6],[a7]
    move.l [Frame::DISK,a6],-[a7]
    move.w [Frame::SECTOR,a6],-[a7]
    movea.l [Frame::DISK,a6],a0
    move.w [a0],d0
    movea.l [Frame::DISK,a6],a1
    move.w [Disk::SECOND_TABLE,a1],d1
    sub.w d1,d0
    sub.w d0,[a7]
    bsr.w GetSector
    addq.l #6,a7
    move.l d0,[TableSectorBytes]
    move.w [Frame::SECTOR,a6],[TableSector]
    move.l [Frame::DISK,a6],[TableDisk]
    move.w [Frame::CHANGES,a6],[TableSectorChanges]
    clr.w [TableSectorIsOld]
    move.l [TableSectorBytes],d0
    unlk a6
    rts
.endproc

;; Changes a cluster's entry in the file allocation table.
.proc SetNextCluster
    .enum Frame
        LOCALS = -$E
        ADDRESS = -$E
        ENTRY = -$A
        KEPT_BITS = -8
        IS_IN_TWO = -6
        PLACE = -2
        CLUSTER = 8
        NEXT = $A
        DISK = $C
    .endenum
    ; D5: the byte. D6: the sector. D7: the cluster.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    move.w [Frame::CLUSTER,a6],d7
    movea.l [Frame::DISK,a6],a5
    tst.w [Disk::HAS_WORDS,a5]
    beq.w Has12Bits

    ; A table with 16 bits for a cluster.
    move.w d7,d5
    ext.l d5
    asl.l #1,d5
    move.l d5,d0
    movea.w [Disk::SECTOR_SHIFT,a5],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],d1
    ext.l d1
    and.l d1,d0
    move.w d0,[Frame::PLACE,a6]
    move.l d5,d0
    move.w [Disk::SECTOR_SHIFT,a5],d1
    asr.l d1,d0
    move.w d0,d6
    tst.w [TableSectorIsOld]
    bne ReadWord
    cmpa.l [TableDisk],a5
    bne ReadWord
    cmp.w [TableSector],d6
    bne ReadWord
    tst.w [TableSectorChanges]
    bne HasWord
    ReadWord:
    move.w #1,[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    bsr.w GetTableSector
    addq.l #6,a7
    bra SetWord
    HasWord:
    move.l [TableSectorBytes],d0
    SetWord:
    movea.l d0,a4
    move.l a6,[a7]
    addi.l #Frame::NEXT,[a7]
    jsr [SwapWord]
    movea.l a4,a0
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a0
    move.w [Frame::NEXT,a6],[a0]
    bra.w Return
    Unreached:
    bra.w Return

    ; With 12 bits for a cluster, two share three bytes: an even one has the first and the low half of the second. Its
    ; two bytes can be in two sectors.
    Has12Bits:
    lea [Frame::ENTRY,a6],a3
    move.w d7,d0
    move.w d7,d1
    asr.w #1,d1
    add.w d1,d0
    ext.l d0
    move.l d0,d5
    move.w [Frame::NEXT,a6],d0
    and.w #CLUSTER_BITS_12,d0
    move.w d0,[Frame::NEXT,a6]
    btst #0,d7
    beq IsEven
    move.w [Frame::NEXT,a6],d0
    asl.w #4,d0
    move.w d0,[Frame::NEXT,a6]
    move.w #$F,[Frame::KEPT_BITS,a6]
    bra HasBits
    IsEven:
    move.w #~CLUSTER_BITS_12 & $FFFF,[Frame::KEPT_BITS,a6]
    HasBits:
    move.l d5,d0
    movea.w [Disk::SECTOR_SHIFT,a5],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],d1
    ext.l d1
    and.l d1,d0
    move.w d0,[Frame::PLACE,a6]
    move.l d5,d0
    move.w [Disk::SECTOR_SHIFT,a5],d1
    asr.l d1,d0
    move.w d0,d6
    tst.w [TableSectorIsOld]
    bne ReadFirst
    cmpa.l [TableDisk],a5
    bne ReadFirst
    cmp.w [TableSector],d6
    bne ReadFirst
    tst.w [TableSectorChanges]
    bne HasFirst
    ReadFirst:
    move.w #1,[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    bsr.w GetTableSector
    addq.l #6,a7
    bra SetFirst
    HasFirst:
    move.l [TableSectorBytes],d0
    SetFirst:
    movea.l d0,a4
    movea.l a4,a0
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a0
    move.l a0,[Frame::ADDRESS,a6]
    move.b [a0],[1,a3]
    move.w [Disk::SECTOR_BYTES,a5],d0
    subq.w #1,d0
    cmp.w [Frame::PLACE,a6],d0
    bne IsInOne
    move.l a4,[Frame::IS_IN_TWO,a6]
    tst.w [TableSectorIsOld]
    bne ReadSecond
    cmpa.l [TableDisk],a5
    bne ReadSecond
    move.w d6,d0
    addq.w #1,d0
    cmp.w [TableSector],d0
    bne ReadSecond
    tst.w [TableSectorChanges]
    bne HasSecond
    ReadSecond:
    move.w #1,[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    addq.w #1,[a7]
    bsr.w GetTableSector
    addq.l #6,a7
    bra SetSecond
    HasSecond:
    move.l [TableSectorBytes],d0
    SetSecond:
    movea.l d0,a4
    move.b [a4],[a3]
    bra Change
    IsInOne:
    clr.l [Frame::IS_IN_TWO,a6]
    movea.l [Frame::ADDRESS,a6],a0
    move.b [1,a0],[a3]

    ; The new bits, and both bytes back.
    Change:
    move.w [Frame::ENTRY,a6],d0
    and.w [Frame::KEPT_BITS,a6],d0
    or.w [Frame::NEXT,a6],d0
    move.w d0,[Frame::ENTRY,a6]
    tst.l [Frame::IS_IN_TWO,a6]
    bne IsInTwo
    movea.l [Frame::ADDRESS,a6],a0
    move.b [1,a3],[a0]
    movea.l [Frame::ADDRESS,a6],a0
    move.b [a3],[1,a0]
    bra Return
    IsInTwo:
    movea.l [Frame::ADDRESS,a6],a0
    move.b [1,a3],[a0]
    move.b [a3],[a4]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a3-a5
    unlk a6
    rts
.endproc

;; Reads a cluster's entry in the file allocation table. After a cluster of a root directory comes simply the next one.
;; Out: d0 = the file's next cluster, 0 for a free cluster, or after the last a negative number: <LAST_CLUSTER>, or what
;;   else the table has from $FF0 or $FFF0 on
.proc GetNextCluster
    .enum Frame
        LOCALS = -8
        ADDRESS = -8
        ENTRY = -4
        PLACE = -2
        CLUSTER = 8
        DISK = $A
    .endenum
    ; D5: the sector. D6: the byte. D7: the cluster.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    move.w [Frame::CLUSTER,a6],d7
    movea.l [Frame::DISK,a6],a5
    tst.w d7
    bge IsInTable
    movea.l [Disk::ROOT,a5],a0
    cmp.w [Directory::CLUSTER,a0],d7
    blt IsInTable
    move.w d7,d0
    addq.w #1,d0
    bra.w Return
    IsInTable:
    tst.w [Disk::HAS_WORDS,a5]
    beq.w Has12Bits
    move.w d7,d6
    ext.l d6
    asl.l #1,d6
    move.l d6,d0
    movea.w [Disk::SECTOR_SHIFT,a5],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],d1
    ext.l d1
    and.l d1,d0
    move.w d0,[Frame::PLACE,a6]
    move.l d6,d0
    move.w [Disk::SECTOR_SHIFT,a5],d1
    asr.l d1,d0
    move.w d0,d5
    tst.w [TableSectorIsOld]
    bne ReadWord
    cmpa.l [TableDisk],a5
    bne ReadWord
    cmp.w [TableSector],d5
    bne ReadWord
    bra HasWord
    Unreached:
    tst.w [TableSectorChanges]
    bne HasWord
    ReadWord:
    clr.w [a7]
    move.l a5,-[a7]
    move.w d5,-[a7]
    bsr.w GetTableSector
    addq.l #6,a7
    bra TakeWord
    HasWord:
    move.l [TableSectorBytes],d0
    TakeWord:
    movea.l d0,a4
    movea.l a4,a0
    suba.l a1,a1
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a0
    move.w [a0],[Frame::ENTRY,a6]
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    jsr [SwapWord]
    move.w [Frame::ENTRY,a6],d0
    bra.w Return
    Unreached2:
    bra.w Return

    ; With 12 bits for a cluster.
    Has12Bits:
    lea [Frame::ENTRY,a6],a3
    move.w d7,d0
    move.w d7,d1
    asr.w #1,d1
    add.w d1,d0
    ext.l d0
    move.l d0,d6
    move.l d6,d0
    movea.w [Disk::SECTOR_SHIFT,a5],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],d1
    ext.l d1
    and.l d1,d0
    move.w d0,[Frame::PLACE,a6]
    move.l d6,d0
    move.w [Disk::SECTOR_SHIFT,a5],d1
    asr.l d1,d0
    move.w d0,d5
    tst.w [TableSectorIsOld]
    bne ReadFirst
    cmpa.l [TableDisk],a5
    bne ReadFirst
    cmp.w [TableSector],d5
    bne ReadFirst
    bra HasFirst
    Unreached3:
    tst.w [TableSectorChanges]
    bne HasFirst
    ReadFirst:
    clr.w [a7]
    move.l a5,-[a7]
    move.w d5,-[a7]
    bsr.w GetTableSector
    addq.l #6,a7
    bra TakeFirst
    HasFirst:
    move.l [TableSectorBytes],d0
    TakeFirst:
    movea.l d0,a4
    movea.l a4,a0
    suba.l a1,a1
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a0
    move.l a0,[Frame::ADDRESS,a6]
    move.b [a0],[1,a3]
    move.w [Disk::SECTOR_BYTES,a5],d0
    subq.w #1,d0
    cmp.w [Frame::PLACE,a6],d0
    bne IsInOne
    tst.w [TableSectorIsOld]
    bne ReadSecond
    cmpa.l [TableDisk],a5
    bne ReadSecond
    move.w d5,d0
    addq.w #1,d0
    cmp.w [TableSector],d0
    bne ReadSecond
    bra HasSecond
    Unreached4:
    tst.w [TableSectorChanges]
    bne HasSecond
    ReadSecond:
    clr.w [a7]
    move.l a5,-[a7]
    move.w d5,-[a7]
    addq.w #1,[a7]
    bsr.w GetTableSector
    addq.l #6,a7
    bra TakeSecond
    HasSecond:
    move.l [TableSectorBytes],d0
    TakeSecond:
    movea.l d0,a4
    move.b [a4],[a3]
    bra TestOdd
    IsInOne:
    movea.l [Frame::ADDRESS,a6],a0
    move.b [1,a0],[a3]
    TestOdd:
    btst #0,d7
    beq IsEven
    move.w [Frame::ENTRY,a6],d7
    asr.w #4,d7
    bra TestLast
    IsEven:
    move.w [Frame::ENTRY,a6],d7
    TestLast:
    move.w d7,d0
    and.w #LAST_CLUSTERS_12,d0
    cmp.w #LAST_CLUSTERS_12,d0
    bne IsNumber

    ; The numbers for a file's end become negative ones, as in the other table.
    or.w #~CLUSTER_BITS_12 & $FFFF,d7
    bra HasNext
    IsNumber:
    and.w #CLUSTER_BITS_12,d7
    HasNext:
    move.w d7,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a3-a5
    unlk a6
    rts
.endproc

;; Moves a file's place to the start of its next cluster, and gives the file one more when it has none.
;; Out: d0 = 0, or -1 when there is no next cluster
.proc GoToNextCluster
    .enum Frame
        FILE = 8
        GROWS = $C
    .endenum
    ; D3: the clusters. D4: the candidate. D5: the next one. D6: the cluster. D7: the tries.
    link a6,#0
    movem.l d2-d7/a4-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    move.w [OpenFile::PLACE_CLUSTER,a5],d6
    movea.l [OpenFile::DISK,a5],a4
    movea.l [Disk::ROOT,a4],a0
    cmp.w [Directory::CLUSTER,a0],d6
    bge TestStart
    move.w d6,d5
    addq.w #1,d5
    bra.w GoThere
    Unreached:
    bra TestNext
    TestStart:
    tst.w d6
    beq IsAtStart
    move.l a4,[a7]
    move.w d6,-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    move.w d0,d5
    bra TestNext
    IsAtStart:
    tst.w [OpenFile::CLUSTER,a5]
    beq HasNone
    move.w [OpenFile::CLUSTER,a5],d0
    bra HasFirst
    HasNone:
    moveq #-1,d0
    HasFirst:
    move.w d0,d5
    TestNext:
    tst.w [Frame::GROWS,a6]
    beq.w TestCluster
    cmp.w #LAST_CLUSTER,d5
    bne.w TestCluster

    ; The first free cluster, after the file's last.
    move.w [Disk::CLUSTERS,a4],d3
    tst.w d6
    bne SearchTable
    tst.w [Disk::HAS_WORDS,a4]
    beq SearchTable
    clr.w [a7]
    move.w d3,-[a7]
    move.l a4,-[a7]
    bsr.w SearchWordTable
    addq.l #6,a7
    move.w d0,d5
    beq IsFull
    clr.w d7
    bra Found16
    IsFull:
    move.w d3,d7
    Found16:
    bra TestFound
    SearchTable:
    move.w d6,d4
    moveq #FIRST_FILE_CLUSTER,d7
    bra TestCount
    NextCandidate:
    cmp.w #FIRST_FILE_CLUSTER,d4
    bge TestCandidate
    moveq #FIRST_FILE_CLUSTER,d4
    TestCandidate:
    move.l a4,[a7]
    move.w d4,-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    tst.w d0
    beq HasCandidate
    addq.w #1,d4
    ext.l d4
    divs d3,d4
    swap d4
    addq.w #1,d7
    TestCount:
    cmp.w d3,d7
    blt NextCandidate
    HasCandidate:
    move.w d4,d5
    TestFound:
    cmp.w d3,d7
    bge IsDiskFull

    ; The cluster is linked to the last one, or to the directory's entry.
    tst.w d6
    beq IsFirst
    move.l a4,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    bsr.w SetNextCluster
    addq.l #4,a7
    bra Link
    IsFirst:
    move.w d5,[OpenFile::CLUSTER,a5]
    ori.w #1,[OpenFile::CHANGES,a5]
    Link:
    move.l a4,[a7]
    move.w #LAST_CLUSTER,-[a7]
    move.w d5,-[a7]
    bsr.w SetNextCluster
    addq.l #4,a7
    bra TestCluster
    IsDiskFull:
    moveq #-1,d0
    bra Return
    TestCluster:
    cmp.w #LAST_CLUSTER,d5
    bne GoThere
    moveq #-1,d0
    bra Return
    GoThere:
    move.w d5,[OpenFile::PLACE_CLUSTER,a5]
    move.w d5,d0
    muls [Disk::CLUSTER_SECTORS,a4],d0
    move.w d0,[OpenFile::PLACE_SECTOR,a5]
    clr.w [OpenFile::PLACE_BYTE,a5]
    moveq #0,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d3-d7/a4-a5
    unlk a6
    rts
.endproc

;; Looks through a table with 16 bits for a cluster, whole sectors at a time: for the first free cluster, or to count
;; the free ones.
;; Out: d0 = the first free cluster, or 0; or the number of free ones
.proc SearchWordTable
    .enum Frame
        DISK = 8
        CLUSTERS = $C
        COUNTS = $E
    .endenum
    ; D3: the table's words in a sector. D4: the clusters. D5: the sector. D6: the words left in it.
    link a6,#0
    movem.l d2-d7/a4-a5,-[a7]

    ; The first two words of the table aren't for clusters.
    move.w [Frame::CLUSTERS,a6],d4
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::SECTOR_BYTES,a0],d3
    asr.w #1,d3
    suba.l a4,a4
    clr.w d5
    moveq #FIRST_FILE_CLUSTER,d7
    cmp.w d4,d3
    bge FitsInOne
    move.w d3,d0
    bra HasCount
    FitsInOne:
    move.w d4,d0
    HasCount:
    move.w d0,d6
    subq.w #FIRST_FILE_CLUSTER,d6
    clr.w [a7]
    move.l [Frame::DISK,a6],-[a7]
    move.w d5,-[a7]
    bsr.w GetTableSector
    addq.l #6,a7
    movea.l d0,a5
    addq.l #4,a5
    NextSector:
    tst.w [Frame::COUNTS,a6]
    bne CountHere
    bra TestCluster
    StepCluster:
    addq.w #1,d7
    TestCluster:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    beq TestFound
    tst.w [a5]+
    bne StepCluster
    TestFound:
    tst.w d6
    blt IsNotHere
    move.w d7,d0
    bra Return
    IsNotHere:
    bra TestTable
    CountHere:
    bra TestWord
    NextWord:
    tst.w [a5]+
    bne StepWord
    addq.l #1,a4
    StepWord:
    addq.w #1,d7
    TestWord:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    bne NextWord
    cmp.w d4,d7
    bne TestTable
    move.l a4,d0
    bra Return
    TestTable:
    cmp.w d4,d7
    bge HasNone
    addq.w #1,d5
    move.w d4,d0
    sub.w d7,d0
    cmp.w d0,d3
    bge IsPart
    move.w d3,d0
    bra HasPart
    IsPart:
    move.w d4,d0
    sub.w d7,d0
    HasPart:
    move.w d0,d6
    clr.w [a7]
    move.l [Frame::DISK,a6],-[a7]
    move.w d5,-[a7]
    bsr.w GetTableSector
    addq.l #6,a7
    movea.l d0,a5
    bra NextSector
    HasNone:
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d3-d7/a4-a5
    unlk a6
    rts
.endproc

;; Moves a file's place on, and the file's end with it.
.proc MovePlace
    .enum Frame
        FILE = 8
        BYTES = $C
        IN_CLUSTER = $10
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::FILE,a6],a5

    ; The place in the cluster, when it stays the same one.
    move.l [Frame::BYTES,a6],d0
    add.l d0,[OpenFile::PLACE,a5]
    tst.w [Frame::IN_CLUSTER,a6]
    beq TestEnd
    move.l [Frame::BYTES,a6],d0
    add.w d0,[OpenFile::PLACE_BYTE,a5]
    TestEnd:
    move.l [OpenFile::PLACE,a5],d0
    cmp.l [OpenFile::BYTES,a5],d0
    ble Return
    move.l [OpenFile::PLACE,a5],[OpenFile::BYTES,a5]
    ori.w #1,[OpenFile::CHANGES,a5]
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Reads or writes a file from its place on. What doesn't fill a sector goes through a buffer, and whole sectors
;; directly: first those up to the end of the place's cluster, then all clusters, those that follow each other on the
;; disk with one call of the BIOS, and then the sectors of the last cluster.
;; Out: d0 = the number of bytes, or with `Frame::MEMORY` 0 the address of the bytes in the buffer, or 0 when there are
;;   none
.proc TransferBytes
    .enum Frame
        LOCALS = -$32
        FIRST_SECTORS = -$32
        WHOLE_BYTES = -$30
        SECTORS_LEFT = -$2C
        START = -$28
        RUN_LENGTH = -$24
        IS_END = -$20
        RUN_SECTORS = -$1E
        RUN_SECTOR = -$1C
        LAST_SECTORS = -$1A
        PART_CLUSTER_BYTES = -$18
        PLACE_SECTOR = -$16
        CLUSTERS_LEFT = -$14
        TAIL = -$12
        CLUSTER_BYTES = -$10
        CLUSTER_SECTORS = -$E
        PART = -$C
        SECTOR_BYTES = -$A
        SECTOR = -8
        PLACE = -6
        BUFFER = -4
        WRITES = 8
        FILE = $A
        BYTES = $E
        MEMORY = $12
        COPY = $16
    .endenum
    ; D7: the result.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    movea.l [OpenFile::DISK,a5],a4
    move.w [Disk::SECTOR_BYTES,a4],[Frame::SECTOR_BYTES,a6]
    move.w [Disk::CLUSTER_SECTORS,a4],[Frame::CLUSTER_SECTORS,a6]
    move.w [Disk::CLUSTER_BYTES,a4],[Frame::CLUSTER_BYTES,a6]
    move.l [OpenFile::PLACE,a5],[Frame::START,a6]
    move.w [OpenFile::PLACE_BYTE,a5],d0
    ext.l d0
    movea.w [Disk::SECTOR_SHIFT,a4],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],d1
    ext.l d1
    and.l d1,d0
    move.w d0,[Frame::PLACE,a6]
    move.w [OpenFile::PLACE_BYTE,a5],d0
    ext.l d0
    move.w [Disk::SECTOR_SHIFT,a4],d1
    ext.l d1
    asr.l d1,d0
    move.w d0,[Frame::SECTOR,a6]
    move.w [OpenFile::PLACE_SECTOR,a5],d0
    add.w d0,[Frame::SECTOR,a6]

    ; The part of a sector that has been begun.
    tst.w [Frame::PLACE,a6]
    beq.w IsAtSector
    move.w [Frame::SECTOR_BYTES,a6],d0
    sub.w [Frame::PLACE,a6],d0
    ext.l d0
    move.l [Frame::BYTES,a6],d1
    cmp.l d1,d0
    ble IsAll
    move.l [Frame::BYTES,a6],d0
    bra HasPart
    IsAll:
    move.w [Frame::SECTOR_BYTES,a6],d0
    sub.w [Frame::PLACE,a6],d0
    ext.l d0
    HasPart:
    move.w d0,[Frame::PART,a6]
    move.w [Frame::WRITES,a6],[a7]
    move.l a4,-[a7]
    move.w [Frame::SECTOR,a6],-[a7]
    bsr.w GetSector
    addq.l #6,a7
    move.l d0,[Frame::BUFFER,a6]
    move.w #1,[a7]
    movea.w [Frame::PART,a6],a0
    move.l a0,-[a7]
    move.l a5,-[a7]
    bsr.w MovePlace
    addq.l #8,a7
    move.w [Frame::PART,a6],d0
    ext.l d0
    sub.l d0,[Frame::BYTES,a6]
    addq.w #1,[Frame::SECTOR,a6]

    ; Without an address in memory, the caller gets that of the bytes themselves.
    tst.l [Frame::MEMORY,a6]
    bne Copy
    move.l [Frame::BUFFER,a6],d7
    move.w [Frame::PLACE,a6],d0
    ext.l d0
    add.l d0,d7
    bra.w Return
    Copy:
    move.l [Frame::MEMORY,a6],-[a7]
    move.l [Frame::BUFFER,a6],d0
    move.w [Frame::PLACE,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    move.w [Frame::PART,a6],-[a7]
    movea.l [Frame::COPY,a6],a0
    jsr [a0]
    adda.w #$A,a7
    move.w [Frame::PART,a6],d0
    ext.l d0
    add.l d0,[Frame::MEMORY,a6]

    ; The whole sectors.
    IsAtSector:
    move.w [Disk::SECTOR_MASK,a4],d0
    ext.l d0
    and.l [Frame::BYTES,a6],d0
    move.w d0,[Frame::TAIL,a6]
    move.w #1,[TableSectorIsOld]
    move.l [Frame::BYTES,a6],d0
    move.w [Frame::TAIL,a6],d1
    ext.l d1
    sub.l d1,d0
    move.l d0,[Frame::WHOLE_BYTES,a6]
    beq.w TestTail

    ; The rest of a cluster that has been begun.
    move.w [Disk::CLUSTER_SECTORS_MASK,a4],d0
    and.w [Frame::SECTOR,a6],d0
    move.w d0,[Frame::PLACE_SECTOR,a6]
    tst.w [Frame::PLACE_SECTOR,a6]
    beq IsAtCluster
    move.l [Frame::WHOLE_BYTES,a6],d0
    move.w [Disk::SECTOR_SHIFT,a4],d1
    asr.l d1,d0
    move.w d0,[Frame::FIRST_SECTORS,a6]
    move.w [Disk::CLUSTER_SECTORS,a4],d1
    sub.w [Frame::PLACE_SECTOR,a6],d1
    cmp.w d1,d0
    ble HasFirst
    move.w [Disk::CLUSTER_SECTORS,a4],d0
    sub.w [Frame::PLACE_SECTOR,a6],d0
    move.w d0,[Frame::FIRST_SECTORS,a6]
    HasFirst:
    move.l a4,[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.w [Frame::SECTOR,a6],-[a7]
    move.w [Frame::FIRST_SECTORS,a6],-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    bsr.w TransferDirectly
    adda.w #$A,a7
    move.w [Frame::FIRST_SECTORS,a6],d0
    move.w [Disk::SECTOR_SHIFT,a4],d1
    asl.w d1,d0
    move.w d0,[Frame::PART_CLUSTER_BYTES,a6]
    ext.l d0
    add.l d0,[Frame::MEMORY,a6]
    move.w [Frame::PART_CLUSTER_BYTES,a6],d0
    ext.l d0
    sub.l d0,[Frame::WHOLE_BYTES,a6]
    move.w #1,[a7]
    movea.w [Frame::PART_CLUSTER_BYTES,a6],a0
    move.l a0,-[a7]
    move.l a5,-[a7]
    bsr.w MovePlace
    addq.l #8,a7

    ; Whole clusters.
    IsAtCluster:
    move.l [Frame::WHOLE_BYTES,a6],d0
    move.w [Disk::SECTOR_SHIFT,a4],d1
    asr.l d1,d0
    move.l d0,[Frame::SECTORS_LEFT,a6]
    movea.w [Disk::CLUSTER_SECTORS_SHIFT,a4],a0
    adda.l a0,a0
    movea.l #BitMasks,a1
    move.w [0,a0,a1.l],d0
    ext.l d0
    and.l [Frame::SECTORS_LEFT,a6],d0
    move.w d0,[Frame::LAST_SECTORS,a6]
    move.l [Frame::SECTORS_LEFT,a6],d0
    move.w [Disk::CLUSTER_SECTORS_SHIFT,a4],d1
    asr.l d1,d0
    move.w d0,[Frame::CLUSTERS_LEFT,a6]
    clr.w d0
    move.w d0,[Frame::IS_END,a6]
    ext.l d0
    move.l d0,[Frame::RUN_LENGTH,a6]
    move.w d0,[Frame::RUN_SECTORS,a6]
    move.w d0,[Frame::RUN_SECTOR,a6]
    bra.w TestClusters
    NextCluster:
    move.w [Frame::WRITES,a6],[a7]
    move.l a5,-[a7]
    bsr.w GoToNextCluster
    addq.l #4,a7
    ext.l d0
    move.l d0,d7

    ; The cluster follows the last one: the run grows.
    tst.l d7
    bne TestRunEnd
    move.w [Frame::RUN_SECTOR,a6],d0
    add.w [Frame::RUN_SECTORS,a6],d0
    cmp.w [OpenFile::PLACE_SECTOR,a5],d0
    bne TestRunEnd
    move.w [Frame::CLUSTER_SECTORS,a6],d0
    add.w d0,[Frame::RUN_SECTORS,a6]
    move.w [Frame::CLUSTER_BYTES,a6],d0
    ext.l d0
    add.l d0,[Frame::RUN_LENGTH,a6]
    tst.w [Frame::CLUSTERS_LEFT,a6]
    beq TransferRun
    bra TestClusters
    TestRunEnd:
    tst.w [Frame::CLUSTERS_LEFT,a6]
    bne TransferRun
    move.w #1,[Frame::IS_END,a6]

    ; Transfers the run, and starts another with this cluster.
    TransferRun:
    tst.w [Frame::RUN_SECTORS,a6]
    beq RunDone
    move.l a4,[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.l [Frame::RUN_SECTORS,a6],-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    bsr.w TransferDirectly
    adda.w #$A,a7
    RunDone:
    move.l [Frame::RUN_LENGTH,a6],d0
    add.l d0,[Frame::MEMORY,a6]
    clr.w [a7]
    move.l [Frame::RUN_LENGTH,a6],-[a7]
    move.l a5,-[a7]
    bsr.w MovePlace
    addq.l #8,a7
    tst.l d7
    bne.w GetCount
    move.w [OpenFile::PLACE_SECTOR,a5],[Frame::RUN_SECTOR,a6]
    move.w [Frame::CLUSTER_SECTORS,a6],[Frame::RUN_SECTORS,a6]
    movea.w [Frame::CLUSTER_BYTES,a6],a0
    move.l a0,[Frame::RUN_LENGTH,a6]
    tst.w [Frame::CLUSTERS_LEFT,a6]
    bne TestClusters
    tst.w [Frame::IS_END,a6]
    beq TestClusters
    clr.w [Frame::IS_END,a6]
    bra TransferRun
    TestClusters:
    move.w [Frame::CLUSTERS_LEFT,a6],d0
    subq.w #1,[Frame::CLUSTERS_LEFT,a6]
    tst.w d0
    bne.w NextCluster

    ; The sectors of the last cluster.
    tst.w [Frame::LAST_SECTORS,a6]
    beq TestTail
    move.w [Frame::WRITES,a6],[a7]
    move.l a5,-[a7]
    bsr.w GoToNextCluster
    addq.l #4,a7
    tst.w d0
    bne.w GetCount
    move.w [Frame::LAST_SECTORS,a6],d0
    move.w [Disk::SECTOR_SHIFT,a4],d1
    asl.w d1,d0
    move.w d0,[Frame::PART_CLUSTER_BYTES,a6]
    move.w #1,[a7]
    movea.w [Frame::PART_CLUSTER_BYTES,a6],a0
    move.l a0,-[a7]
    move.l a5,-[a7]
    bsr.w MovePlace
    addq.l #8,a7
    move.l a4,[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.w [OpenFile::PLACE_SECTOR,a5],-[a7]
    move.w [Frame::LAST_SECTORS,a6],-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    bsr.w TransferDirectly
    adda.w #$A,a7
    move.w [Frame::PART_CLUSTER_BYTES,a6],d0
    ext.l d0
    add.l d0,[Frame::MEMORY,a6]

    ; The part of a sector at the end.
    TestTail:
    tst.w [Frame::TAIL,a6]
    beq.w GetCount
    move.w [OpenFile::PLACE_BYTE,a5],d0
    ext.l d0
    movea.w [Disk::SECTOR_SHIFT,a4],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],d1
    ext.l d1
    and.l d1,d0
    move.w d0,[Frame::PLACE,a6]
    move.w [OpenFile::PLACE_BYTE,a5],d0
    ext.l d0
    move.w [Disk::SECTOR_SHIFT,a4],d1
    ext.l d1
    asr.l d1,d0
    move.w d0,[Frame::SECTOR,a6]
    tst.w [Frame::SECTOR,a6]
    beq StepCluster
    move.w [Frame::SECTOR,a6],d0
    cmp.w [Frame::CLUSTER_SECTORS,a6],d0
    bne GetTail
    StepCluster:
    move.w [Frame::WRITES,a6],[a7]
    move.l a5,-[a7]
    bsr.w GoToNextCluster
    addq.l #4,a7
    tst.w d0
    bne GetCount
    clr.w [Frame::SECTOR,a6]
    GetTail:
    move.w [Frame::WRITES,a6],[a7]
    move.l a4,-[a7]
    move.w [OpenFile::PLACE_SECTOR,a5],-[a7]
    move.w [Frame::SECTOR,a6],d0
    add.w d0,[a7]
    bsr.w GetSector
    addq.l #6,a7
    move.l d0,[Frame::BUFFER,a6]
    move.w #1,[a7]
    movea.w [Frame::TAIL,a6],a0
    move.l a0,-[a7]
    move.l a5,-[a7]
    bsr.w MovePlace
    addq.l #8,a7
    tst.l [Frame::MEMORY,a6]
    bne CopyTail
    move.l [Frame::BUFFER,a6],d7
    bra Return
    CopyTail:
    move.w [Frame::WRITES,a6],-[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w [Frame::TAIL,a6],-[a7]
    movea.l [Frame::COPY,a6],a0
    jsr [a0]
    adda.w #$C,a7
    GetCount:
    move.l [OpenFile::PLACE,a5],d7
    sub.l [Frame::START,a6],d7
    Return:
    move.w #1,[TableSectorIsOld]
    move.l d7,d0
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc
