; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S DISKS AND HANDLES
;;
;; The records of a disk, the handles of files and of devices, and closing files. Tos.asm describes the system as a
;; whole.

;; Makes the records of a disk, its root directory and the two files for the root directory and the table.
;; Out: d0 = the address of the <Disk>, or 0 without memory for it
.proc MakeDisk
    .enum Frame
        DRIVE = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w #3,[a7]
    jsr [TakeRecord]
    movea.l d0,a5
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Disks,a0
    move.l a5,[a0]
    beq HasNoDisk
    move.w #4,[a7]
    jsr [TakeRecord]
    move.l d0,[Disk::ROOT,a5]
    beq HasNoRoot
    move.w #4,[a7]
    jsr [TakeRecord]
    move.l d0,-[a7]
    movea.l [Disk::ROOT,a5],a0
    move.l [a7]+,[Directory::FILE,a0]
    beq HasNoRootFile
    move.w #4,[a7]
    jsr [TakeRecord]
    move.l d0,[Disk::TABLE,a5]
    beq HasNoTable
    move.l a5,d0
    bra Return
    HasNoTable:
    movea.l [Disk::ROOT,a5],a0
    move.l [Directory::FILE,a0],[a7]
    jsr [FreeRecord]
    HasNoRootFile:
    move.l [Disk::ROOT,a5],[a7]
    jsr [FreeRecord]
    HasNoRoot:
    move.l a5,[a7]
    jsr [FreeRecord]
    HasNoDisk:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Finds what a handle stands for.
;; Out: d0 = the number in <Handles>, or a negative number for a character device
.proc GetHandleIndex
    .enum Frame
        HANDLE = 8
    .endenum
    ; D7: the handle.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::HANDLE,a6],d7
    cmp.w #6,d7
    blt UseHandles
    move.w d7,d0
    subq.w #6,d0
    bra Return
    UseHandles:
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0,d7.w],d0
    ext.w d0
    move.w d0,d7
    ble Answer
    move.w d7,d0
    subq.w #6,d0
    bra Return
    Answer:
    move.w d7,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; Finds a handle's file.
;; Out: d0 = the address of the <OpenFile>, 0, or a character device's negative number for a handle that `Fdup` made
.proc GetOpenFile
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        HANDLE = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::HANDLE,a6],[a7]
    bsr GetHandleIndex
    muls #Handle::SIZE,d0
    movea.l d0,a0
    movea.l #Handles,a1
    move.l [0,a0,a1.l],d0
    unlk a6
    rts
.endproc

;; Gives a new program its parent's current directory on a drive.
.proc InheritDirectory
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        DRIVE = 8
        INDEX = $A
        BASE_PAGE = $C
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::INDEX,a6],d0
    movea.l [Frame::BASE_PAGE,a6],a1
    movea.w [Frame::DRIVE,a6],a2
    adda.l a2,a1
    move.b d0,[BasePage::DIRECTORIES,a1]
    movea.w [Frame::INDEX,a6],a0
    movea.l #DirectoryUses,a1
    move.b [0,a0,a1.l],d0
    ext.w d0
    movea.l #DirectoryUses,a1
    movea.w [Frame::INDEX,a6],a2
    adda.l a2,a1
    addq.b #1,[a1]
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fdup`: makes another handle for what a standard handle stands for.
;; Out: d0 = the handle, or an error
.proc CopyHandle
    .enum Frame
        HANDLE = 8
    .endenum
    ; D6: the standard handle, and then what it stands for. D7: the index.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::HANDLE,a6],d6
    tst.w d6
    blt IsBad
    cmp.w #STANDARD_HANDLES,d6
    blt IsStandard
    IsBad:
    moveq #ERROR_BAD_HANDLE,d0
    bra.w Return
    IsStandard:
    clr.w d7
    bra TestHandle
    NextHandle:
    move.w d7,d0
    muls #Handle::SIZE,d0
    movea.l d0,a0
    movea.l #Handles,a1
    tst.l [Handle::OWNER,a0,a1.l]
    beq TestIfFound
    addq.w #1,d7
    TestHandle:
    cmp.w #HANDLE_COUNT,d7
    blt NextHandle
    TestIfFound:
    cmp.w #HANDLE_COUNT,d7
    bne HasHandle
    moveq #ERROR_NO_HANDLE_LEFT,d0
    bra.w Return
    HasHandle:
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [CurrentProgram],[Handle::OWNER,a0]
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0,d6.w],d0
    ext.w d0
    move.w d0,d6
    ble IsDevice
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.w d6,d1
    subq.w #FIRST_HANDLE,d1
    muls #Handle::SIZE,d1
    add.l #Handles,d1
    movea.l d1,a1
    move.l [a1],[a0]
    bra CountUse
    IsDevice:
    move.w d6,d0
    ext.l d0
    move.w d7,d1
    muls #Handle::SIZE,d1
    add.l #Handles,d1
    movea.l d1,a1
    move.l d0,[a1]
    CountUse:
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.w #1,[Handle::USES,a0]
    move.w d7,d0
    addq.w #FIRST_HANDLE,d0
    ext.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fforce`: makes a standard handle stand for what another handle does.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
.proc RedirectHandle
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        BOTH_HANDLES = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [CurrentProgram],[a7]
    move.w [Frame::BOTH_HANDLES + 2,a6],-[a7]
    move.w [Frame::BOTH_HANDLES,a6],-[a7]
    bsr SetStandardHandle
    addq.l #4,a7
    unlk a6
    rts
.endproc

;; Makes a program's standard handle stand for what another handle does.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
.proc SetStandardHandle
    .enum Frame
        STANDARD = 8
        HANDLE = $A
        BASE_PAGE = $C
    .endenum
    ; D5: the standard handle. D6: the handle. D7: its file.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    movea.l [Frame::BASE_PAGE,a6],a5
    move.w [Frame::HANDLE,a6],d6
    move.w [Frame::STANDARD,a6],d5
    tst.w d5
    blt IsBad
    cmp.w #6,d5
    blt IsStandard
    IsBad:
    moveq #ERROR_BAD_HANDLE,d0
    bra.w Return
    IsStandard:
    tst.w d6
    bge IsFile
    move.w d6,d0
    movea.l a5,a1
    movea.w d5,a2
    adda.l a2,a1
    move.b d0,[BasePage::HANDLES,a1]
    bra IsDone

    ; A file.
    IsFile:
    cmp.w #FIRST_HANDLE,d6
    bge IsHandle
    moveq #ERROR_BAD_HANDLE,d0
    bra Return
    IsHandle:
    move.w d6,d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [a0],d7
    bge Share
    move.l d7,d0
    movea.l a5,a1
    movea.w d5,a2
    adda.l a2,a1
    move.b d0,[BasePage::HANDLES,a1]
    bra IsDone
    Share:
    move.w d6,d0
    movea.l a5,a1
    movea.w d5,a2
    adda.l a2,a1
    move.b d0,[BasePage::HANDLES,a1]
    move.w d6,d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    movea.l d0,a0
    movea.l #Handles,a1
    move.w [Handle::USES,a0,a1.l],d0
    move.w d6,d1
    subq.w #FIRST_HANDLE,d1
    muls #Handle::SIZE,d1
    add.l #Handles,d1
    movea.l d1,a1
    addq.w #1,[Handle::USES,a1]
    IsDone:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a5
    unlk a6
    rts
.endproc

;; Finds the number of the highest bit of a number that is a power of two, up to $4000. With $8000 it never ends, as the
;; shift keeps the sign.
;; Out: d0 = the bit's number, or -1 for 0
.proc GetLogarithm
    .enum Frame
        NUMBER = 8
    .endenum
    ; D7: the bit.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::NUMBER,a6],d6
    clr.w d7
    bra TestBits
    NextBit:
    asr.w #1,d6
    addq.w #1,d7
    TestBits:
    tst.w d6
    bne NextBit
    move.w d7,d0
    subq.w #1,d0
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; Makes the records of a disk with the parameters that the BIOS has read from it.
;; Out: d0 = 0, or <ERROR_NO_MEMORY>
.proc AddDisk
    .enum Frame
        LOCALS = -$24
        TABLE_CLUSTERS = -$20
        ROOT_CLUSTERS = -$1E
        TABLE_SECTORS = -$1C
        ROOT_SECTORS = -$1A
        CLUSTER_SECTORS = -$18
        SECTOR_BYTES = -$16
        DISK = -$14
        ROOT = -$10
        ROOT_FILE = -$C
        TABLE = -8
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
    bsr.w MakeDisk
    move.l d0,[Frame::DISK,a6]
    bne HasDisk
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    HasDisk:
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
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::FLAGS,a0],d0
    and.w #1,d0
    movea.l [Frame::DISK,a6],a1
    move.w d0,[Disk::HAS_WORDS,a1]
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
    move.w [Frame::CLUSTER_SECTORS,a6],[a7]
    bsr.w GetLogarithm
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
    bsr.w GetLogarithm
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
    bsr.w GetLogarithm
    move.w d0,-[a7]
    movea.l [Frame::DISK,a6],a0
    move.w [a7]+,[Disk::CLUSTER_SHIFT,a0]
    move.w [Frame::ROOT_SECTORS,a6],d0
    muls [Frame::SECTOR_BYTES,a6],d0
    movea.l [Frame::ROOT_FILE,a6],a1

    ; The root directory's file, whose clusters end with -2.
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
    move.w [Frame::TABLE_SECTORS,a6],d0
    add.w [Frame::CLUSTER_SECTORS,a6],d0
    subq.w #1,d0
    ext.l d0
    divs [Frame::CLUSTER_SECTORS,a6],d0
    move.w d0,[Frame::TABLE_CLUSTERS,a6]
    movea.l [Frame::DISK,a6],a0

    ; The table's file, whose clusters come before those.
    move.l [Disk::TABLE,a0],[Frame::TABLE,a6]
    movea.l [Frame::ROOT,a6],a0
    move.w [Directory::CLUSTER,a0],d0
    sub.w [Frame::TABLE_CLUSTERS,a6],d0
    movea.l [Frame::TABLE,a6],a1
    move.w d0,[OpenFile::CLUSTER,a1]
    movea.l [Frame::TABLE,a6],a0
    move.l [Frame::DISK,a6],[OpenFile::DISK,a0]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::SECOND_TABLE,a0],d0
    movea.l [Frame::TABLE,a6],a1
    move.w [OpenFile::CLUSTER,a1],d1
    muls [Frame::CLUSTER_SECTORS,a6],d1
    sub.w d1,d0
    movea.l [Frame::DISK,a6],a1

    ; The distances that turn a cluster's number into a sector's, for the second table, the root directory and the
    ; files.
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
    movea.l [Frame::TABLE,a6],a0
    move.l #3,[OpenFile::PLACE,a0]
    movea.l [Frame::TABLE,a6],a0
    move.w #3,[OpenFile::PLACE_BYTE,a0]
    move.w [Frame::TABLE_SECTORS,a6],d0
    muls [Frame::SECTOR_BYTES,a6],d0
    movea.l [Frame::TABLE,a6],a1
    move.l d0,[OpenFile::BYTES,a1]
    clr.l d0
    Return:
    unlk a6
    rts
.endproc

;; Turns a cluster into the number of its first sector, less <Disk::FILE_OFFSET>.
;; In: a7 = the stack, with the return address, the cluster, a word, and the <Disk>
;; Out: d0 = the sector's number, a word
;; Uses: a0
.proc GetClusterStart
    .enum Frame
        CLUSTER = 8
        DISK = $A
    .endenum
    link a6,#-4
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::CLUSTER_SECTORS,a0],d0
    muls [Frame::CLUSTER,a6],d0
    unlk a6
    rts
.endproc

;; Copies the bytes of a buffer to a program's memory, one by one. <TransferBytes> gets its address for reading.
;; In: a7 = the stack, with the return address, the number of bytes, a word, the address in the buffer and that in
;;   memory
;; Out: d0 = 0, a word
;; Uses: a0-a1
.proc CopyFromBuffer
    .enum Frame
        COUNT = 8
        FROM = $A
        TO = $E
    .endenum
    link a6,#-4
    bra TestByte
    NextByte:
    movea.l [Frame::TO,a6],a0
    movea.l [Frame::FROM,a6],a1
    move.b [a1],[a0]
    addq.l #1,[Frame::FROM,a6]
    addq.l #1,[Frame::TO,a6]
    TestByte:
    move.w [Frame::COUNT,a6],d0
    subq.w #1,[Frame::COUNT,a6]
    tst.w d0
    bne NextByte
    unlk a6
    rts
.endproc

;; Copies bytes from a program's memory to a buffer, one by one. <TransferBytes> gets its address for writing.
;; In: a7 = the stack, with the return address, the number of bytes, a word, the address in the buffer and that in
;;   memory
;; Out: d0 = 0, a word
;; Uses: a0-a1
.proc CopyToBuffer
    .enum Frame
        COUNT = 8
        TO = $A
        FROM = $E
    .endenum
    link a6,#-4
    bra TestByte
    NextByte:
    movea.l [Frame::TO,a6],a0
    movea.l [Frame::FROM,a6],a1
    move.b [a1],[a0]
    addq.l #1,[Frame::FROM,a6]
    addq.l #1,[Frame::TO,a6]
    TestByte:
    move.w [Frame::COUNT,a6],d0
    subq.w #1,[Frame::COUNT,a6]
    tst.w d0
    bne NextByte
    unlk a6
    rts
.endproc

;; Copies bytes, one by one.
.proc MoveBytes
    .enum Frame
        COUNT = 8
        FROM = $A
        TO = $E
    .endenum
    link a6,#-4
    bra TestByte
    NextByte:
    movea.l [Frame::TO,a6],a0
    movea.l [Frame::FROM,a6],a1
    move.b [a1],[a0]
    addq.l #1,[Frame::FROM,a6]
    addq.l #1,[Frame::TO,a6]
    TestByte:
    move.w [Frame::COUNT,a6],d0
    subq.w #1,[Frame::COUNT,a6]
    tst.w d0
    bne NextByte
    unlk a6
    rts
.endproc

;; Compares two names, large and small letters alike.
;; Out: d0 = 1 when they are equal, or else 0
.proc AreNamesEqual
    .enum Frame
        FIRST = 8
        SECOND = $C
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestCharacter
    NextCharacter:
    movea.l [Frame::SECOND,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    bsr.w MakeCapital
    move.w d0,-[a7]
    movea.l [Frame::FIRST,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,-[a7]
    bsr.w MakeCapital
    addq.l #2,a7
    cmp.w [a7]+,d0
    move sr,d0
    addq.l #1,[Frame::SECOND,a6]
    addq.l #1,[Frame::FIRST,a6]
    move d0,ccr
    beq StepCharacter
    clr.w d0
    bra Return
    StepCharacter:
    addq.w #1,d7
    TestCharacter:
    cmp.w #PACKED_NAME_BYTES,d7
    blt NextCharacter
    moveq #1,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fclose`: closes a handle. A standard handle doesn't get its device back: it becomes 0, which stands
;; for nothing. The file's entry is written, and its record goes when the handle's <Handle::USES> are over: also when a
;; handle that `Fdup` made still stands for it, a fault.
;; Out: d0 = 0, or an error
.proc CloseHandle
    .enum Frame
        HANDLE = 8
    .endenum
    ; D6: the answer. D7: the handle.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::HANDLE,a6],d7
    tst.w d7
    bge IsHandle
    clr.l d0
    bra.w Return
    IsHandle:
    move.w d7,d6
    move.w d6,d0
    cmp.w #6,d0
    bge TestFile
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0,d7.w],d0
    ext.w d0
    move.w d0,d7
    movea.w d6,a0
    adda.l [CurrentProgram],a0
    clr.b [BasePage::HANDLES,a0]
    tst.w d7
    bge StandardIsFile
    clr.l d0
    bra.w Return
    StandardIsFile:
    bra CloseIt
    TestFile:
    move.w d7,d0
    subq.w #6,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    tst.l [a0]
    bge CloseIt
    move.w d7,d0
    subq.w #6,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    subq.w #1,[Handle::USES,a0]
    bne DeviceDone
    move.w d7,d0
    subq.w #6,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[a0]
    move.w d7,d0
    subq.w #6,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[Handle::OWNER,a0]
    DeviceDone:
    clr.l d0
    bra.w Return
    CloseIt:
    move.w d7,[a7]
    bsr.w GetOpenFile
    movea.l d0,a5
    move.l a5,d0
    bne IsOpen
    moveq #ERROR_BAD_HANDLE,d0
    bra Return
    IsOpen:
    clr.w [a7]
    move.l a5,-[a7]
    bsr CloseFile
    addq.l #4,a7
    move.l d0,d5
    move.w d7,d0
    subq.w #6,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    subq.w #1,[Handle::USES,a0]
    bne Answer
    move.w d7,d0
    subq.w #6,d0
    muls #Handle::SIZE,d0
    movea.l d0,a0
    movea.l #Handles,a1
    move.l [0,a0,a1.l],[a7]
    jsr [FreeRecord]
    move.w d7,d0
    subq.w #6,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[a0]
    move.w d7,d0
    subq.w #6,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[Handle::OWNER,a0]
    Answer:
    move.l d5,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a5
    unlk a6
    rts
.endproc

;; Writes a file's entry in its directory, when the file has changed. With <CLOSE_FOR_GOOD>, and with bit 2 of the kind,
;; the file also leaves the list of its directory's open files. Then all buffers of all drives are written, and those
;; that weren't changed become empty.
;; Out: d0 = 0, or <ERROR_INTERNAL>
.proc CloseFile
    .enum Frame
        LOCALS = -$C
        BUFFER = -$C
        SAVED_BYTES = -8
        DISK = -4
        FILE = 8
        KIND = $C
    .endenum
    ; D6: the list. A3: the place of the link to the file of A4.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    move.l [OpenFile::DISK,a5],[Frame::DISK,a6]

    ; The entry's time, date, first cluster and size.
    btst #0,[OpenFile::CHANGES + 1,a5]
    beq.w TestKind
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    move.l [OpenFile::PARENT_FILE,a5],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a5,[a7]
    addi.l #OpenFile::CLUSTER,[a7]
    jsr [SwapWord]
    move.l a5,[a7]
    addi.l #OpenFile::BYTES,[a7]
    jsr [SwapLong]

    ; A directory's size is 0.
    btst #1,[Frame::KIND + 1,a6]
    beq IsFile
    move.l [OpenFile::BYTES,a5],[Frame::SAVED_BYTES,a6]
    clr.l [OpenFile::BYTES,a5]
    move.l a5,[a7]
    addq.l #OpenFile::TIME,[a7]
    move.l #DETAILS_BYTES,-[a7]
    move.l [OpenFile::PARENT_FILE,a5],-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    move.l [Frame::SAVED_BYTES,a6],[OpenFile::BYTES,a5]
    bra IsWritten
    IsFile:
    move.l a5,[a7]
    addq.l #OpenFile::TIME,[a7]
    move.l #DETAILS_BYTES,-[a7]
    move.l [OpenFile::PARENT_FILE,a5],-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    IsWritten:
    move.l a5,[a7]
    addi.l #OpenFile::CLUSTER,[a7]
    jsr [SwapWord]
    move.l a5,[a7]
    addi.l #OpenFile::BYTES,[a7]
    jsr [SwapLong]

    ; Takes it out of the list.
    TestKind:
    tst.w [Frame::KIND,a6]
    beq Remove
    btst #2,[Frame::KIND + 1,a6]
    beq WriteThem
    Remove:
    movea.l [OpenFile::DIRECTORY,a5],a3
    adda.l #Directory::FILES,a3
    movea.l [a3],a4
    bra TestFile
    NextFile:
    cmpa.l a5,a4
    beq TestFound
    movea.l a4,a3
    movea.l [a3],a4
    TestFile:
    move.l a4,d0
    bne NextFile
    TestFound:
    move.l a4,d0
    beq IsWrong
    move.l [a4],[a3]
    bra WriteThem
    IsWrong:
    moveq #ERROR_INTERNAL,d0
    bra Return

    ; Writes the buffers.
    WriteThem:
    clr.w d6
    bra TestList
    NextList:
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #_bufl,a0
    move.l [a0],[Frame::BUFFER,a6]
    bra TestBuffer
    NextBuffer:
    move.l [Frame::BUFFER,a6],[a7]
    bsr WriteBuffer
    movea.l [Frame::BUFFER,a6],a0
    move.l [a0],[Frame::BUFFER,a6]
    TestBuffer:
    tst.l [Frame::BUFFER,a6]
    bne NextBuffer
    addq.w #1,d6
    TestList:
    cmp.w #BUFFER_LISTS,d6
    blt NextList
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc
