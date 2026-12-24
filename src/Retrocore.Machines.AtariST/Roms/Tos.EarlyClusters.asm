; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S SECTORS AND CLUSTERS
;;
;; The buffers for sectors, the file allocation table, and reading and writing a file by its clusters. Tos.Clusters.asm
;; has the later versions'. Tos.asm describes the system as a whole.

;; Writes a buffer that was changed. A sector of the table goes to the second table first and then to the first one. A
;; buffer that wasn't changed becomes empty instead.
;; In: a7 = the stack, with the return address and the buffer
.proc WriteBuffer
    .enum Frame
        BUFFER = 8
    .endenum
    ; D6: the drive. D7: the kind.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::BUFFER,a6],a4
    cmpi.w #-1,[SectorBuffer::DRIVE,a4]
    beq Empty
    tst.w [SectorBuffer::CHANGED,a4]
    bne Write
    Empty:
    move.w #-1,[SectorBuffer::DRIVE,a4]
    bra.w Return
    Write:
    movea.l [SectorBuffer::DISK,a4],a5
    move.w [SectorBuffer::KIND,a4],d7
    move.w [SectorBuffer::DRIVE,a4],d6
    move.w #-1,[SectorBuffer::DRIVE,a4]
    move.w d6,[a7]
    movea.w d7,a0
    adda.l a0,a0
    move.w [0,a5,a0.l],-[a7]
    move.w [SectorBuffer::SECTOR,a4],d0
    add.w d0,[a7]
    move.w #1,-[a7]
    move.l [SectorBuffer::BYTES,a4],-[a7]
    move.w #1,-[a7]
    move.w #4,-[a7]
    jsr [CallBios]
    adda.l #12,a7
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

    ; The first table, too.
    move.w d6,[a7]
    move.w [SectorBuffer::SECTOR,a4],-[a7]
    move.w [a5],d0
    add.w d0,[a7]
    move.w [Disk::TABLE_SECTORS,a5],d0
    sub.w d0,[a7]
    move.w #1,-[a7]
    move.l [SectorBuffer::BYTES,a4],-[a7]
    move.w #1,-[a7]
    move.w #4,-[a7]
    jsr [CallBios]
    adda.l #12,a7
    move.l d0,[LastError]
    beq Written
    move.w d6,[ErrorDrive]
    move.l [LastError],[a7]
    move.l #CallReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    Written:
    move.w d6,[SectorBuffer::DRIVE,a4]
    clr.w [SectorBuffer::CHANGED,a4]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Reads or writes a file's sectors without the buffers. Buffers that have any of these sectors are written before if
;; they were changed, or else become empty. A fault: a written one stays valid, with its old bytes after a write.
.proc TransferDirectly
    .enum Frame
        WRITES = 8
        COUNT = $A
        SECTOR = $C
        ADDRESS = $E
        DISK = $12
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [_bufl + 4],a5
    bra TestBuffer
    NextBuffer:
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
    move.l a5,[a7]
    bsr.w WriteBuffer
    StepBuffer:
    movea.l [a5],a5
    TestBuffer:
    move.l a5,d0
    bne NextBuffer
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::DRIVE,a0],[a7]
    movea.l [Frame::DISK,a6],a0
    move.w [Disk::FILE_OFFSET,a0],-[a7]
    move.w [Frame::SECTOR,a6],d0
    add.w d0,[a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.l [Frame::ADDRESS,a6],-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    move.w #BIOS_SECTORS,-[a7]
    jsr [CallBios]
    adda.l #12,a7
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
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Finds a disk's sector in the buffers, or reads it into the one that has been unused longest.
;; Out: d0 = the address of the sector's bytes
.proc GetSector
    .enum Frame
        LOCALS = -$10
        LIST = -$10
        PREVIOUS = -$C
        EMPTY = -8
        LAST = -4
        SECTOR = 8
        DISK = $A
        CHANGES = $E
    .endenum
    ; D6: the sector's cluster. D7: the kind.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    movea.l [Frame::DISK,a6],a5
    move.w [Frame::SECTOR,a6],d6
    move.w [Disk::CLUSTER_SECTORS_SHIFT,a5],d0

    ; The kind of the sector, and the list of its buffers.
    asr.w d0,d6
    movea.l [Disk::ROOT,a5],a0
    cmp.w [Directory::CLUSTER,a0],d6
    bge IsNotTable
    clr.w d7
    bra HasKind
    IsNotTable:
    tst.w [Frame::SECTOR,a6]
    bge IsFileSector
    moveq #1,d7
    bra HasKind
    IsFileSector:
    moveq #2,d7
    HasKind:
    clr.l [Frame::EMPTY,a6]
    tst.w d7
    bne IsSecondList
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
    movea.l [Frame::LIST,a6],a0
    move.l a0,[Frame::PREVIOUS,a6]
    movea.l [a0],a4
    bra TestBuffer
    NextBuffer:
    move.w [SectorBuffer::DRIVE,a4],d0
    cmp.w [Disk::DRIVE,a5],d0
    bne TestEmpty
    move.w [SectorBuffer::SECTOR,a4],d0
    cmp.w [Frame::SECTOR,a6],d0
    beq TestFound
    TestEmpty:
    cmpi.w #NO_DRIVE,[SectorBuffer::DRIVE,a4]
    bne StepBuffer
    move.l a4,[Frame::EMPTY,a6]
    StepBuffer:
    movea.l a4,a0
    move.l a0,[Frame::PREVIOUS,a6]
    movea.l [a0],a4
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
    Read:
    movea.l [Frame::LIST,a6],a0
    move.l a0,[Frame::PREVIOUS,a6]
    move.l [a0],[Frame::LAST,a6]
    bra TestLast
    NextLast:
    cmpa.l [Frame::LAST,a6],a4
    beq HasBuffer
    movea.l [Frame::LAST,a6],a0
    move.l a0,[Frame::PREVIOUS,a6]
    move.l [a0],[Frame::LAST,a6]
    TestLast:
    movea.l [Frame::LAST,a6],a0
    tst.l [a0]
    bne NextLast
    HasBuffer:
    movea.l [Frame::LAST,a6],a4
    move.l a4,[a7]
    bsr.w WriteBuffer
    move.w [Disk::DRIVE,a5],[a7]
    movea.w d7,a0
    adda.l a0,a0
    move.w [0,a5,a0.l],-[a7]
    move.w [Frame::SECTOR,a6],d0
    add.w d0,[a7]
    move.w #1,-[a7]
    move.l [SectorBuffer::BYTES,a4],-[a7]
    clr.w -[a7]
    move.w #BIOS_SECTORS,-[a7]
    jsr [CallBios]
    adda.l #12,a7
    move.l d0,[LastError]
    beq IsRead
    move.w [Disk::DRIVE,a5],[ErrorDrive]
    move.l [LastError],[a7]
    move.l #CallReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7
    IsRead:
    move.w [Frame::SECTOR,a6],[SectorBuffer::SECTOR,a4]
    clr.w [SectorBuffer::CHANGED,a4]
    move.w d7,[SectorBuffer::KIND,a4]
    move.w [Disk::DRIVE,a5],[SectorBuffer::DRIVE,a4]
    move.l a5,[SectorBuffer::DISK,a4]
    bra MoveToFront

    ; The sector is there, but the disk may be another.
    IsFound:
    move.w [SectorBuffer::DRIVE,a4],[a7]
    move.w #BIOS_MEDIA_CHANGE,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    move.w d0,d5
    beq MoveToFront
    cmp.w #1,d5
    beq.w Read
    cmp.w #2,d5
    bne MoveToFront
    move.w [SectorBuffer::DRIVE,a4],[ErrorDrive]
    move.l #ERROR_DISK_CHANGED,[LastError]
    move.l [LastError],[a7]
    move.l #CallReturnPoint,-[a7]
    jsr [GoToReturnPoint]
    addq.l #4,a7

    ; The buffer is now the list's first.
    MoveToFront:
    movea.l [Frame::PREVIOUS,a6],a0
    move.l [a4],[a0]
    movea.l [Frame::LIST,a6],a0
    move.l [a0],[a4]
    movea.l [Frame::LIST,a6],a0
    move.l a4,[a0]
    tst.w [Frame::CHANGES,a6]
    beq Answer
    move.w #1,[SectorBuffer::CHANGED,a4]
    Answer:
    move.l [SectorBuffer::BYTES,a4],d0
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a4-a5
    unlk a6
    rts
.endproc

;; Makes the record of a directory's file, which has no end but that of its clusters.
;; Out: d0 = the address of the <OpenFile>, or 0 without memory for it
.proc OpenDirectory
    .enum Frame
        DIRECTORY = 8
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a4
    move.w #4,[a7]
    jsr [TakeRecord]
    movea.l d0,a5
    move.l a5,d0
    bne HasRecord
    clr.l d0
    bra Return
    HasRecord:
    move.w [Directory::CLUSTER,a4],[OpenFile::CLUSTER,a5]
    move.l #DIRECTORY_BYTES,[OpenFile::BYTES,a5]
    move.l [Directory::PARENT_FILE,a4],[OpenFile::PARENT_FILE,a5]
    move.l [Directory::PARENT,a4],[OpenFile::DIRECTORY,a5]
    move.l [Directory::ENTRY_PLACE,a4],[OpenFile::ENTRY_PLACE,a5]
    move.w [Directory::DATE,a4],[OpenFile::DATE,a5]
    move.w [Directory::TIME,a4],[OpenFile::TIME,a5]
    move.l [Directory::DISK,a4],[OpenFile::DISK,a5]
    move.l a5,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; Sees whether a directory's entry matches a pattern, and whether it has one of the attributes after it. An entry
;; without attributes matches all, except when only a volume's name is wanted.
;; Out: d0 = 1 when it does, or else 0
.proc MatchesPattern
    .enum Frame
        PATTERN = 8
        ENTRY = $C
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::PATTERN,a6],a5
    movea.l [Frame::ENTRY,a6],a4

    ; An erased entry matches only a pattern that starts so.
    cmpi.b #ERASED,[a4]
    bne CompareNames
    cmpi.b #'?',[a5]
    bne TestErased
    clr.w d0
    bra.w Return
    Unreached:
    bra CompareNames
    TestErased:
    cmpi.b #ERASED,[a5]
    bne CompareNames
    moveq #1,d0
    bra Return
    CompareNames:
    clr.w d7
    bra TestCharacter
    NextCharacter:
    cmpi.b #'?',[a5]
    beq StepCharacter
    move.b [a4],d0
    ext.w d0
    move.w d0,[a7]
    bsr.w MakeCapital
    move.w d0,-[a7]
    move.b [a5],d0
    ext.w d0
    move.w d0,-[a7]
    bsr.w MakeCapital
    addq.l #2,a7
    cmp.w [a7]+,d0
    beq StepCharacter
    clr.w d0
    bra Return
    StepCharacter:
    addq.w #1,d7
    addq.l #1,a5
    addq.l #1,a4
    TestCharacter:
    cmp.w #PACKED_NAME_BYTES,d7
    blt NextCharacter
    cmpi.b #8,[a5]
    beq CompareAttributes

    ; The attributes.
    tst.b [a4]
    bne CompareAttributes
    moveq #1,d0
    bra Return
    CompareAttributes:
    move.b [a5],d0
    ext.w d0
    move.b [a4],d1
    ext.w d1
    and.w d1,d0
    beq HasNoMatch
    moveq #1,d0
    bra Return
    HasNoMatch:
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Makes a name as a directory has it from a path's text. A star becomes question marks.
.proc PackName
    .enum Frame
        TEXT = 8
        NAME = $C
    .endenum
    ; D6: the filler. D7: the count.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::NAME,a6],a4
    clr.w d7
    bra TestCharacter
    NextCharacter:
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a7]
    bsr.w MakeCapital
    move.b d0,[a4]+
    addq.w #1,d7
    TestCharacter:
    cmp.w #NAME_CHARACTERS,d7
    bge NameDone
    tst.b [a5]
    beq NameDone
    cmpi.b #'*',[a5]
    beq NameDone
    cmpi.b #BACKSLASH,[a5]
    beq NameDone
    cmpi.b #'.',[a5]
    beq NameDone
    cmpi.b #' ',[a5]
    bne NextCharacter

    ; What is too long is left out.
    NameDone:
    cmp.w #NAME_CHARACTERS,d7
    bne Skipped
    bra TestSkipped
    SkipCharacter:
    addq.l #1,a5
    TestSkipped:
    tst.b [a5]
    beq Skipped
    cmpi.b #'.',[a5]
    beq Skipped
    cmpi.b #BACKSLASH,[a5]
    bne SkipCharacter
    Skipped:
    cmpi.b #'*',[a5]
    bne IsNoStar
    moveq #'?',d0
    bra HasFiller
    IsNoStar:
    moveq #' ',d0
    HasFiller:
    move.b d0,d6
    cmpi.b #'*',[a5]
    bne TestPeriod
    addq.l #1,a5
    TestPeriod:
    cmpi.b #'.',[a5]
    bne FillName
    addq.l #1,a5
    FillName:
    bra TestFiller
    NextFiller:
    move.b d6,[a4]+
    addq.w #1,d7
    TestFiller:
    cmp.w #NAME_CHARACTERS,d7
    blt NextFiller

    ; The extension.
    clr.w d7
    bra TestExtension
    NextExtension:
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a7]
    bsr.w MakeCapital
    move.b d0,[a4]+
    addq.w #1,d7
    TestExtension:
    cmp.w #EXTENSION_CHARACTERS,d7
    bge ExtensionDone
    tst.b [a5]
    beq ExtensionDone
    cmpi.b #'*',[a5]
    beq ExtensionDone
    cmpi.b #BACKSLASH,[a5]
    beq ExtensionDone
    cmpi.b #'.',[a5]
    beq ExtensionDone
    cmpi.b #' ',[a5]
    bne NextExtension
    ExtensionDone:
    cmpi.b #'*',[a5]
    bne ExtensionHasNoStar
    moveq #'?',d0
    bra HasExtensionFiller
    ExtensionHasNoStar:
    moveq #' ',d0
    HasExtensionFiller:
    move.b d0,d6
    bra TestExtensionFiller
    NextExtensionFiller:
    move.b d6,[a4]+
    addq.w #1,d7
    TestExtensionFiller:
    cmp.w #EXTENSION_CHARACTERS,d7
    blt NextExtensionFiller
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Reads a directory's name from a path. The last name isn't one, unless the caller wants it.
;; Out: d0 = its length, 0 for the last name or an empty one, -1 for `.` or -2 for `..`
.proc ReadPathName
    .enum Frame
        PATH = 8
        NAME = $C
        TO_END = $10
    .endenum
    ; D6: the dots. D7: the length.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    movea.l [Frame::NAME,a6],a4
    clr.w d7
    movea.l a5,a3
    bra TestCharacter
    NextCharacter:
    cmpi.b #'\',[a3]
    beq NameDone
    addq.l #1,a3
    addq.w #1,d7
    TestCharacter:
    tst.b [a3]
    bne NextCharacter
    NameDone:
    tst.b [a3]
    bne HasName
    tst.w [Frame::TO_END,a6]
    beq IsLast
    HasName:
    move.b [a3],d0
    ext.w d0
    move.w d0,[a7]
    move.l a5,-[a7]
    bsr.w CountDots
    addq.l #4,a7
    move.w d0,d6
    bge IsNoDots
    move.w d6,d0
    bra Return
    IsNoDots:
    tst.w d7
    beq HasLength
    move.l a4,[a7]
    move.l a5,-[a7]
    bsr.w PackName
    addq.l #4,a7
    HasLength:
    move.w d7,d0
    bra Return
    IsLast:
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fread`: reads from a file.
;; Out: d0 = the number of bytes, or an error
.proc Read
    .enum Frame
        HANDLE = 8
        BYTES = $A
        MEMORY = $E
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w [Frame::HANDLE,a6],[a7]
    bsr.w GetOpenFile
    movea.l d0,a5
    move.l a5,d0
    beq IsBadHandle
    move.l [Frame::MEMORY,a6],[a7]
    move.l [Frame::BYTES,a6],-[a7]
    move.l a5,-[a7]
    bsr ReadFile
    addq.l #8,a7
    bra Return
    IsBadHandle:
    moveq #ERROR_BAD_HANDLE,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Reads from a file, but not beyond its end.
;; Out: d0 = the number of bytes, or with `Frame::MEMORY` 0 the address of the bytes in the buffer, or 0 when there are
;;   none
.proc ReadFile
    .enum Frame
        FILE = 8
        BYTES = $C
        MEMORY = $10
    .endenum
    ; D6: the left. D7: the bytes.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    move.l [Frame::BYTES,a6],d7
    movea.l [Frame::MEMORY,a6],a4
    move.l [OpenFile::BYTES,a5],d6
    sub.l [OpenFile::PLACE,a5],d6
    move.l d6,d0
    cmp.l d0,d7
    ble HasBytes
    move.l d6,d7
    HasBytes:
    tst.l d7
    ble IsAtEnd
    move.l #CopyFromBuffer,[a7]
    move.l a4,-[a7]
    move.l d7,-[a7]
    move.l a5,-[a7]
    clr.w -[a7]
    bsr.w TransferBytes
    adda.l #14,a7
    bra Return
    IsAtEnd:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fwrite`: writes to a file.
;; Out: d0 = the number of bytes, or an error
.proc Write
    .enum Frame
        HANDLE = 8
        BYTES = $A
        MEMORY = $E
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w [Frame::HANDLE,a6],[a7]
    bsr.w GetOpenFile
    movea.l d0,a5
    move.l a5,d0
    beq IsBadHandle
    move.l [Frame::MEMORY,a6],[a7]
    move.l [Frame::BYTES,a6],-[a7]
    move.l a5,-[a7]
    bsr WriteFile
    addq.l #8,a7
    bra Return
    IsBadHandle:
    moveq #ERROR_BAD_HANDLE,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Writes to a file.
;; Out: d0 = the number of bytes
.proc WriteFile
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        FILE = 8
        BYTES = $C
        MEMORY = $10
    .endenum
    link a6,#Frame::LOCALS
    move.l #CopyToBuffer,[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.l [Frame::BYTES,a6],-[a7]
    move.l [Frame::FILE,a6],-[a7]
    move.w #1,-[a7]
    bsr.w TransferBytes
    adda.l #14,a7
    unlk a6
    rts
.endproc

;; Changes a cluster's entry in the file allocation table.
.proc SetNextCluster
    .enum Frame
        LOCALS = -4
        KEPT_BITS = -4
        ENTRY = -2
        CLUSTER = 8
        NEXT = $A
        DISK = $C
    .endenum
    ; D6: the entry's place in the table. D7: the cluster.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::CLUSTER,a6],d7
    movea.l [Frame::DISK,a6],a5

    ; A table with 16 bits for a cluster.
    tst.w [Disk::HAS_WORDS,a5]
    beq Has12Bits
    move.l a6,[a7]
    addi.l #Frame::NEXT,[a7]
    jsr [SwapWord]
    .if TOS_VERSION < $102
    move.w d7,d0
    asl.w #1,d0
    ext.l d0
    move.l d0,d6
    .else
    move.w d7,d6
    ext.l d6
    asl.l #1,d6
    .endif
    move.l d6,[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::NEXT,[a7]
    move.l #2,-[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr WriteFile
    addq.l #8,a7
    bra.w Return
    Has12Bits:
    move.w d7,d0
    move.w d7,d1
    asr.w #1,d1
    add.w d1,d0
    ext.l d0
    move.l d0,d6

    ; With 12 bits for a cluster, two share three bytes: an even one has the first and the low half of the second.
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
    move.w #$F000,[Frame::KEPT_BITS,a6]
    HasBits:
    move.l d6,[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    move.l #2,-[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    jsr [SwapWord]
    move.w [Frame::ENTRY,a6],d0
    and.w [Frame::KEPT_BITS,a6],d0
    or.w [Frame::NEXT,a6],d0
    move.w d0,[Frame::ENTRY,a6]
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    jsr [SwapWord]
    move.l d6,[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    move.l #2,-[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a5
    unlk a6
    rts
.endproc

;; Reads a cluster's entry in the file allocation table. After a cluster of a root directory comes simply the next one.
;;
;; A fault: only $FFF, or $FFFF with 16 bits for a cluster, is the end of a file. The other marks for it, from $FF8 or
;; $FFF8 on, are taken for numbers of clusters.
;; Out: d0 = the file's next cluster, 0 for a free cluster, or <LAST_CLUSTER> after the last
.proc GetNextCluster
    .enum Frame
        LOCALS = -2
        ENTRY = -2
        CLUSTER = 8
        DISK = $A
    .endenum
    ; D7: the cluster.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    move.w [Frame::CLUSTER,a6],d7
    movea.l [Frame::DISK,a6],a5
    tst.w d7
    bge IsInTable
    move.w d7,d0
    addq.w #1,d0
    bra.w Return
    IsInTable:
    tst.w [Disk::HAS_WORDS,a5]
    beq Has12Bits
    move.w d7,d0
    .if TOS_VERSION < $102
    asl.w #1,d0
    .endif
    ext.l d0
    .if TOS_VERSION >= $102
    asl.l #1,d0
    .endif
    move.l d0,[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    move.l #2,-[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    jsr [SwapWord]
    clr.w d0
    move.w [Frame::ENTRY,a6],d0
    bra Return

    ; With 12 bits for a cluster.
    Has12Bits:
    move.w d7,d0
    move.w d7,d1
    asr.w #1,d1
    add.w d1,d0
    ext.l d0
    move.l d0,[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    move.l #2,-[a7]
    move.l [Disk::TABLE,a5],-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    jsr [SwapWord]
    btst #0,d7
    beq IsEven
    move.w [Frame::ENTRY,a6],d7
    asr.w #4,d7
    bra TestLast
    IsEven:
    move.w [Frame::ENTRY,a6],d7
    and.w #CLUSTER_BITS_12,d7
    TestLast:
    cmp.w #CLUSTER_BITS_12,d7
    bne IsNumber
    moveq #LAST_CLUSTER,d0
    bra Return
    IsNumber:
    move.w d7,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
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
    ; D4: the candidate. D5: the next one. D6: the cluster. D7: the tries.
    link a6,#0
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::FILE,a6],a4
    move.w [OpenFile::PLACE_CLUSTER,a4],d6
    movea.l [OpenFile::DISK,a4],a5
    tst.w d6
    bge IsInTable
    move.w d6,d5
    addq.w #1,d5
    bra.w GoThere
    IsInTable:
    tst.w d6
    ble TestFirst
    move.l a5,[a7]
    move.w d6,-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    move.w d0,d5
    TestFirst:
    tst.w d6
    bne TestNext
    tst.w [OpenFile::CLUSTER,a4]
    beq HasNone
    move.w [OpenFile::CLUSTER,a4],d0
    bra HasFirst
    HasNone:
    moveq #-1,d0
    HasFirst:
    move.w d0,d5
    TestNext:
    tst.w [Frame::GROWS,a6]
    beq.w TestCluster
    cmp.w #LAST_CLUSTER,d5
    bne TestCluster

    ; The first free cluster, after the file's last.
    move.w d6,d4
    moveq #FIRST_FILE_CLUSTER,d7
    bra TestCount
    NextCandidate:
    cmp.w #FIRST_FILE_CLUSTER,d4
    bge TestCandidate
    moveq #FIRST_FILE_CLUSTER,d4
    TestCandidate:
    move.l a5,[a7]
    move.w d4,-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    move.w d0,d5
    beq HasCandidate
    addq.w #1,d4
    ext.l d4
    divs [Disk::CLUSTERS,a5],d4
    swap d4
    addq.w #1,d7
    TestCount:
    cmp.w [Disk::CLUSTERS,a5],d7
    blt NextCandidate
    HasCandidate:
    move.w d4,d5
    cmp.w [Disk::CLUSTERS,a5],d7
    bge IsDiskFull
    move.l a5,[a7]
    move.w #LAST_CLUSTER,-[a7]
    move.w d5,-[a7]
    bsr.w SetNextCluster
    addq.l #4,a7

    ; The cluster is linked to the last one, or to the directory's entry.
    tst.w d6
    beq IsFirst
    move.l a5,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    bsr.w SetNextCluster
    addq.l #4,a7
    bra Link
    IsFirst:
    move.w d5,[OpenFile::CLUSTER,a4]
    ori.w #1,[OpenFile::CHANGES,a4]
    Link:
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
    move.w d5,[OpenFile::PLACE_CLUSTER,a4]
    move.l a5,[a7]
    move.w d5,-[a7]
    bsr.w GetClusterStart
    addq.l #2,a7
    move.w d0,[OpenFile::PLACE_SECTOR,a4]
    clr.w [OpenFile::PLACE_BYTE,a4]
    moveq #0,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d4-d7/a4-a5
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
;; disk with one call of the BIOS, and then the sectors of the last cluster. A fault: the first part takes as many
;; sectors as the cluster has before the place, which is always right only with two sectors in a cluster.
;; Out: d0 = the number of bytes, or with `Frame::MEMORY` 0 the address of the bytes in the buffer, or 0 when there are
;;   none
.proc TransferBytes
    .enum Frame
        LOCALS = -$36
        WHOLE_BYTES = -$36
        SECTORS_LEFT = -$32
        START = -$2E
        ANSWER = -$2A
        RUN_LENGTH = -$26
        IS_END = -$22
        RUN_SECTORS = -$20
        RUN_SECTOR = -$1E
        LAST_SECTORS = -$1C
        PART_CLUSTER_BYTES = -$1A
        PLACE_SECTOR = -$18
        CLUSTERS_LEFT = -$16
        TAIL = -$14
        OLD_CLUSTER = -$12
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
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FILE,a6],a4
    movea.l [OpenFile::DISK,a4],a5
    move.w [Disk::SECTOR_BYTES,a5],[Frame::SECTOR_BYTES,a6]
    move.w [Disk::CLUSTER_SECTORS,a5],[Frame::CLUSTER_SECTORS,a6]
    move.w [Disk::CLUSTER_BYTES,a5],[Frame::CLUSTER_BYTES,a6]
    move.l [OpenFile::PLACE,a4],[Frame::START,a6]
    move.w [OpenFile::PLACE_CLUSTER,a4],[Frame::OLD_CLUSTER,a6]
    move.w [Disk::SECTOR_SHIFT,a5],[a7]
    movea.w [OpenFile::PLACE_BYTE,a4],a0
    move.l a0,-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PLACE,[a7]
    bsr.w SplitPlace
    addq.l #8,a7
    move.w d0,[Frame::SECTOR,a6]
    move.w [OpenFile::PLACE_SECTOR,a4],d0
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
    move.l a5,-[a7]
    move.w [Frame::SECTOR,a6],-[a7]
    bsr.w GetSector
    addq.l #6,a7
    move.l d0,[Frame::BUFFER,a6]
    move.w #1,[a7]
    movea.w [Frame::PART,a6],a0
    move.l a0,-[a7]
    move.l a4,-[a7]
    bsr.w MovePlace
    addq.l #8,a7
    move.w [Frame::PART,a6],d0
    ext.l d0
    sub.l d0,[Frame::BYTES,a6]
    addq.w #1,[Frame::SECTOR,a6]

    ; Without an address in memory, the caller gets that of the bytes themselves.
    tst.l [Frame::MEMORY,a6]
    bne Copy
    move.l [Frame::BUFFER,a6],d0
    move.w [Frame::PLACE,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::ANSWER,a6]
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
    adda.l #10,a7
    move.w [Frame::PART,a6],d0
    ext.l d0
    add.l d0,[Frame::MEMORY,a6]

    ; The whole sectors.
    IsAtSector:
    move.w [Disk::SECTOR_MASK,a5],d0
    ext.l d0
    and.l [Frame::BYTES,a6],d0
    move.w d0,[Frame::TAIL,a6]
    move.l [Frame::BYTES,a6],d0
    move.w [Frame::TAIL,a6],d1
    ext.l d1
    sub.l d1,d0
    move.l d0,[Frame::WHOLE_BYTES,a6]
    beq.w TestTail
    move.w [Disk::CLUSTER_SECTORS_MASK,a5],d0
    and.w [Frame::SECTOR,a6],d0
    move.w d0,[Frame::PLACE_SECTOR,a6]
    tst.w [Frame::PLACE_SECTOR,a6]
    beq IsAtCluster
    move.l a5,[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.w [Frame::SECTOR,a6],-[a7]
    move.w [Frame::PLACE_SECTOR,a6],-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    bsr.w TransferDirectly
    adda.l #10,a7
    move.w [Frame::PLACE_SECTOR,a6],d0
    move.w [Disk::SECTOR_SHIFT,a5],d1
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
    move.l a4,-[a7]
    bsr.w MovePlace
    addq.l #8,a7

    ; Whole clusters.
    IsAtCluster:
    move.l [Frame::WHOLE_BYTES,a6],d0
    move.w [Disk::SECTOR_SHIFT,a5],d1
    asr.l d1,d0
    move.l d0,[Frame::SECTORS_LEFT,a6]
    move.w [Disk::CLUSTER_SECTORS_SHIFT,a5],[a7]
    move.l [Frame::SECTORS_LEFT,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::LAST_SECTORS,[a7]
    bsr.w SplitPlace
    addq.l #8,a7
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
    move.l a4,-[a7]
    bsr.w GoToNextCluster
    addq.l #4,a7
    ext.l d0
    move.l d0,[Frame::ANSWER,a6]
    tst.l [Frame::ANSWER,a6]
    bne TestRunEnd
    move.w [Frame::RUN_SECTOR,a6],d0
    add.w [Frame::RUN_SECTORS,a6],d0
    cmp.w [OpenFile::PLACE_SECTOR,a4],d0
    bne TestRunEnd
    move.w [Frame::CLUSTER_SECTORS,a6],d0
    add.w d0,[Frame::RUN_SECTORS,a6]
    move.w [Frame::CLUSTER_BYTES,a6],d0
    ext.l d0
    add.l d0,[Frame::RUN_LENGTH,a6]
    tst.w [Frame::CLUSTERS_LEFT,a6]
    beq TransferRun
    bra.w TestClusters
    TestRunEnd:
    tst.w [Frame::CLUSTERS_LEFT,a6]
    bne TransferRun
    move.w #1,[Frame::IS_END,a6]

    ; Transfers the run, and starts another with this cluster.
    TransferRun:
    tst.w [Frame::RUN_SECTORS,a6]
    beq RunDone
    move.l a5,[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.w [Frame::RUN_SECTOR,a6],-[a7]
    move.w [Frame::RUN_SECTORS,a6],-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    bsr.w TransferDirectly
    adda.l #10,a7
    RunDone:
    move.l [Frame::RUN_LENGTH,a6],d0
    add.l d0,[Frame::MEMORY,a6]
    clr.w [a7]
    move.l [Frame::RUN_LENGTH,a6],-[a7]
    move.l a4,-[a7]
    bsr.w MovePlace
    addq.l #8,a7
    tst.l [Frame::ANSWER,a6]
    bne.w GetCount
    move.w [OpenFile::PLACE_SECTOR,a4],[Frame::RUN_SECTOR,a6]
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
    tst.w [Frame::LAST_SECTORS,a6]
    beq TestTail
    move.w [Frame::WRITES,a6],[a7]
    move.l a4,-[a7]
    bsr.w GoToNextCluster
    addq.l #4,a7
    tst.w d0
    bne.w GetCount
    move.w [Frame::LAST_SECTORS,a6],d0
    move.w [Disk::SECTOR_SHIFT,a5],d1
    asl.w d1,d0
    move.w d0,[Frame::PART_CLUSTER_BYTES,a6]
    move.w #1,[a7]
    movea.w [Frame::PART_CLUSTER_BYTES,a6],a0
    move.l a0,-[a7]
    move.l a4,-[a7]
    bsr.w MovePlace
    addq.l #8,a7
    move.l a5,[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.w [OpenFile::PLACE_SECTOR,a4],-[a7]
    move.w [Frame::LAST_SECTORS,a6],-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    bsr.w TransferDirectly
    adda.l #10,a7
    move.w [Frame::PART_CLUSTER_BYTES,a6],d0
    ext.l d0
    add.l d0,[Frame::MEMORY,a6]

    ; The part of a sector at the end.
    TestTail:
    tst.w [Frame::TAIL,a6]
    beq.w GetCount
    move.w [Disk::SECTOR_SHIFT,a5],[a7]
    movea.w [OpenFile::PLACE_BYTE,a4],a0
    move.l a0,-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::PLACE,[a7]
    bsr.w SplitPlace
    addq.l #8,a7
    move.w d0,[Frame::SECTOR,a6]
    tst.w [Frame::SECTOR,a6]
    beq StepCluster
    move.w [Frame::SECTOR,a6],d0
    cmp.w [Frame::CLUSTER_SECTORS,a6],d0
    bne GetTail
    StepCluster:
    move.w [Frame::WRITES,a6],[a7]
    move.l a4,-[a7]
    bsr.w GoToNextCluster
    addq.l #4,a7
    tst.w d0
    bne GetCount
    clr.w [Frame::SECTOR,a6]
    GetTail:
    move.w [Frame::WRITES,a6],[a7]
    move.l a5,-[a7]
    move.w [OpenFile::PLACE_SECTOR,a4],-[a7]
    move.w [Frame::SECTOR,a6],d0
    add.w d0,[a7]
    bsr.w GetSector
    addq.l #6,a7
    move.l d0,[Frame::BUFFER,a6]
    move.w #1,[a7]
    movea.w [Frame::TAIL,a6],a0
    move.l a0,-[a7]
    move.l a4,-[a7]
    bsr.w MovePlace
    addq.l #8,a7
    tst.l [Frame::MEMORY,a6]
    bne CallIt
    move.l [Frame::BUFFER,a6],[Frame::ANSWER,a6]
    bra Return
    CallIt:
    move.w [Frame::WRITES,a6],-[a7]
    move.l [Frame::MEMORY,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w [Frame::TAIL,a6],-[a7]
    movea.l [Frame::COPY,a6],a0
    jsr [a0]
    adda.l #12,a7
    GetCount:
    move.l [OpenFile::PLACE,a4],d0
    sub.l [Frame::START,a6],d0
    move.l d0,[Frame::ANSWER,a6]
    Return:
    move.l [Frame::ANSWER,a6],d0
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc
