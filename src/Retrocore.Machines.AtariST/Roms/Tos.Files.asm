; retrocore: style=strict
;; TOS: GEMDOS'S FILES AND HANDLES
;;
;; The records of open files (<OpenFile>), the calls that make, open, read, write, rename and delete files, and the
;; handles. Tos.asm describes the system as a whole.

;; Writes a file's entry in its directory, when the file has changed, and all buffers. With <CLOSE_FOR_GOOD>, and with
;; bit 2 of the kind, the file also leaves the list of its directory's open files.
;; Out: d0 = 0, or <ERROR_INTERNAL>
.proc CloseFile
    .enum Frame
        LOCALS = -$3A
        ENTRY_BYTE = -$3A
        UNUSED2 = -$36
        TIME = -$30
        DATE = -$2E
        CLUSTER = -$2C
        BYTES = -$2A
        UNUSED = -$26
        BUFFER = -4
        FILE = 8
        KIND = $C
    .endenum
    ; D6: the list.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::FILE,a6],a5

    ; The entry's time, date, first cluster and size.
    btst #0,[OpenFile::CHANGES + 1,a5]
    beq.w TestKind
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    move.l [OpenFile::PARENT_FILE,a5],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.w [OpenFile::TIME,a5],[Frame::TIME,a6]
    move.w [OpenFile::DATE,a5],[Frame::DATE,a6]
    move.w [OpenFile::CLUSTER,a5],[Frame::CLUSTER,a6]
    move.l [OpenFile::BYTES,a5],[Frame::BYTES,a6]
    move.l a6,[a7]
    addi.l #Frame::CLUSTER,[a7]
    jsr [SwapWord]
    move.l a6,[a7]
    addi.l #Frame::BYTES,[a7]
    jsr [SwapLong]
    btst #1,[Frame::KIND + 1,a6]
    beq IsFile

    ; A directory's size is 0.
    clr.l [Frame::BYTES,a6]
    pea [Frame::TIME,a6]
    move.l #DETAILS_BYTES,-[a7]
    move.l [OpenFile::PARENT_FILE,a5],-[a7]
    bsr.w WriteFile
    adda.w #$C,a7
    bra IsWritten
    IsFile:
    pea [Frame::TIME,a6]
    move.l #10,-[a7]
    move.l [OpenFile::PARENT_FILE,a5],-[a7]
    bsr.w WriteFile

    ; The entry's attributes get <ARCHIVE>, but not those of a volume or a directory.
    adda.w #$C,a7
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    addi.l #DirectoryEntry::ATTRIBUTES,[a7]
    move.l [OpenFile::PARENT_FILE,a5],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    clr.l [a7]
    move.l #1,-[a7]
    move.l [OpenFile::PARENT_FILE,a5],-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.l d0,[Frame::ENTRY_BYTE,a6]
    movea.l [Frame::ENTRY_BYTE,a6],a0
    move.b [a0],d0
    ext.w d0
    and.w #SUBDIRECTORY | VOLUME | ARCHIVE,d0
    bne IsWritten
    movea.l [Frame::ENTRY_BYTE,a6],a0
    ori.b #ARCHIVE,[a0]
    IsWritten:
    andi.w #$FFFE,[OpenFile::CHANGES,a5]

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
    .if TOS_VERSION >= $200
    jsr [WriteBuffers]
    .else
    moveq #BUFFER_LISTS - 1,d6
    bra TestList
    NextList:
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #_bufl,a0
    move.l [a0],[Frame::BUFFER,a6]
    bra TestBuffer
    NextBuffer:
    movea.l [Frame::BUFFER,a6],a0
    tst.w [SectorBuffer::CHANGED,a0]
    beq StepBuffer
    move.l [Frame::BUFFER,a6],[a7]
    jsr [WriteBuffer]
    StepBuffer:
    movea.l [Frame::BUFFER,a6],a0
    move.l [a0],[Frame::BUFFER,a6]
    TestBuffer:
    tst.l [Frame::BUFFER,a6]
    bne NextBuffer
    subq.w #1,d6
    TestList:
    tst.w d6
    bge NextList
    .endif
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; Makes the record of a directory's file, which has no end but that of its clusters.
;; Out: d0 = the address of the <OpenFile>
.proc OpenDirectory
    .enum Frame
        DIRECTORY = 8
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a5
    jsr [TakeRecord]
    movea.l d0,a4
    move.w [Directory::CLUSTER,a5],[OpenFile::CLUSTER,a4]
    move.l #DIRECTORY_BYTES,[OpenFile::BYTES,a4]
    move.l [Directory::PARENT_FILE,a5],[OpenFile::PARENT_FILE,a4]
    move.l [Directory::PARENT,a5],[OpenFile::DIRECTORY,a4]
    move.l [Directory::ENTRY_PLACE,a5],[OpenFile::ENTRY_PLACE,a4]
    move.w [Directory::DATE,a5],[OpenFile::DATE,a4]
    move.w [Directory::TIME,a5],[OpenFile::TIME,a4]
    move.l [Directory::DISK,a5],[OpenFile::DISK,a4]
    clr.l [a4]
    clr.w [OpenFile::CHANGES,a4]
    move.l a4,d0
    tst.l [a7]+
    movem.l [a7]+,a4-a5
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
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    move.l [Frame::BYTES,a6],d7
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
    move.l [Frame::MEMORY,a6],-[a7]
    move.l d7,-[a7]
    move.l a5,-[a7]
    clr.w -[a7]
    jsr [TransferBytes]
    adda.w #$E,a7
    move.l d0,d7
    move.l d7,d0
    bra Return
    IsAtEnd:
    move.l d7,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a5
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
    jsr [TransferBytes]
    adda.w #$E,a7
    unlk a6
    rts
.endproc

;; Makes the record of an open file, for a handle. If the file is open already, the new record gets the time, date,
;; first cluster and size of the other. Later changes of the cluster and the size stay in one of them.
;; Out: d0 = the handle
.proc AddOpenFile
    .enum Frame
        LOCALS = -4
        OTHER = -4
        ENTRY = 8
        DIRECTORY = $C
        HANDLE = $10
        MODE = $12
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::ENTRY,a6],a5
    movea.l [Frame::DIRECTORY,a6],a0
    movea.l [Directory::DISK,a0],a3
    jsr [TakeRecord]
    movea.l d0,a4
    move.w [Frame::MODE,a6],[OpenFile::MODE,a4]
    move.l a3,[OpenFile::DISK,a4]
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l a4,[a0]
    clr.w [OpenFile::PLACE_BYTE + 2,a4]
    clr.w [OpenFile::PLACE_CLUSTER,a4]
    clr.w [OpenFile::PLACE_BYTE,a4]
    move.l [Frame::DIRECTORY,a6],[OpenFile::DIRECTORY,a4]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::FILE,a0],[OpenFile::PARENT_FILE,a4]
    movea.l [Frame::DIRECTORY,a6],a0
    movea.l [Directory::FILE,a0],a0
    move.l [OpenFile::PLACE,a0],d0
    add.l #-DirectoryEntry::SIZE,d0
    move.l d0,[OpenFile::ENTRY_PLACE,a4]

    ; Whether the file is open already.
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::FILES,a0],[Frame::OTHER,a6]
    bra TestFile
    NextFile:
    movea.l [Frame::OTHER,a6],a0
    move.l [OpenFile::ENTRY_PLACE,a0],d0
    cmp.l [OpenFile::ENTRY_PLACE,a4],d0
    beq IsKnown
    movea.l [Frame::OTHER,a6],a0
    move.l [a0],[Frame::OTHER,a6]
    TestFile:
    tst.l [Frame::OTHER,a6]
    bne NextFile
    IsKnown:
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::FILES,a0],[a4]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l a4,[Directory::FILES,a0]
    tst.l [Frame::OTHER,a6]
    beq IsNew
    ; Twelve bytes, so the first half of the disk's address too, which is the same.
    pea [OpenFile::TIME,a4]
    move.l [Frame::OTHER,a6],-[a7]
    addq.l #OpenFile::TIME,[a7]
    move.w #OpenFile::DISK + 2 - OpenFile::TIME,-[a7]
    jsr [MoveBytes]
    adda.w #$A,a7
    movea.l [Frame::OTHER,a6],a0
    move.l a4,[OpenFile::NEXT_OPENING,a0]
    bra Return

    ; The entry has it.
    IsNew:
    move.w [DirectoryEntry::CLUSTER,a5],[OpenFile::CLUSTER,a4]
    move.l a4,[a7]
    addi.l #OpenFile::CLUSTER,[a7]
    jsr [SwapWord]
    move.l [DirectoryEntry::BYTES,a5],[OpenFile::BYTES,a4]
    move.l a4,[a7]
    addi.l #OpenFile::BYTES,[a7]
    jsr [SwapLong]
    move.w [DirectoryEntry::DATE,a5],[OpenFile::DATE,a4]
    move.w [DirectoryEntry::TIME,a5],[OpenFile::TIME,a4]
    Return:
    move.w [Frame::HANDLE,a6],d0
    ext.l d0
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; Makes a file or a directory, and opens it. A file of the same name goes before.
;; Out: d0 = the handle, or an error
.proc CreateFile
    .enum Frame
        LOCALS = -$1A
        ANSWER = -$1A
        PLACE = -$16
        NAME = -$12
        FREE_PATTERN = -6
        FREE_PATTERN_END = -5
        REST = -4
        PATH = 8
        ATTRIBUTES = $C
    .endenum
    ; D6: the handle. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.b #ERASED,[Frame::FREE_PATTERN,a6]
    clr.b [Frame::FREE_PATTERN_END,a6]
    clr.w [a7]
    pea [Frame::REST,a6]
    move.l [Frame::PATH,a6],-[a7]
    jsr [FindDirectory]
    addq.l #8,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return

    ; `.` and `..` can't be made, and there must be a handle.
    HasDirectory:
    clr.w [a7]
    move.l [Frame::REST,a6],-[a7]
    jsr [CountDots]
    addq.l #4,a7
    tst.w d0
    beq IsName
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    IsName:
    jsr [FindFreeHandle]
    tst.w d0
    bge HasHandle
    moveq #ERROR_NO_HANDLE_LEFT,d0
    bra.w Return
    HasHandle:
    movea.l [Directory::FILE,a5],a3
    move.l a3,d0
    bne HasFile
    move.l a5,[a7]
    bsr.w OpenDirectory
    movea.l d0,a3
    move.l a3,[Directory::FILE,a5]
    HasFile:
    clr.l [Frame::PLACE,a6]

    ; A volume's name belongs in the root directory, and there is only one.
    cmpi.b #VOLUME,[Frame::ATTRIBUTES + 1,a6]
    bne IsNoVolume
    movea.l [Directory::DISK,a5],a0
    cmpa.l [Disk::ROOT,a0],a5
    beq IsInRoot
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    IsInRoot:
    pea [Frame::PLACE,a6]
    move.w #VOLUME,-[a7]
    move.l #AllNames,-[a7]
    move.l a5,-[a7]
    jsr [FindEntry]
    adda.w #$E,a7
    movea.l d0,a4
    move.l a4,d0
    beq HasNoVolume
    subi.l #DirectoryEntry::SIZE,[Frame::PLACE,a6]
    move.l [Frame::PLACE,a6],[a7]
    move.l a4,-[a7]
    move.l a5,-[a7]
    bsr.w RemoveEntry
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    beq VolumeGone
    move.l [Frame::ANSWER,a6],d0
    bra.w Return
    VolumeGone:
    bra VolumeDone
    HasNoVolume:
    clr.l [Frame::PLACE,a6]
    VolumeDone:
    bra FindFree

    ; An old file of the name can't be written over if it can only be read, or if one of the two is a directory.
    IsNoVolume:
    pea [Frame::PLACE,a6]
    move.w #NOT_VOLUMES,-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a5,-[a7]
    jsr [FindEntry]
    adda.w #$E,a7
    movea.l d0,a4
    move.l a4,d0
    beq HasNoOld
    move.b [DirectoryEntry::ATTRIBUTES,a4],d0
    ext.w d0
    and.w #READ_ONLY | SUBDIRECTORY,d0
    bne CantGo
    cmpi.b #SUBDIRECTORY,[Frame::ATTRIBUTES + 1,a6]
    bne CanGo
    CantGo:
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    CanGo:
    subi.l #DirectoryEntry::SIZE,[Frame::PLACE,a6]
    move.l [Frame::PLACE,a6],[a7]
    move.l a4,-[a7]
    move.l a5,-[a7]
    bsr.w RemoveEntry
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    beq OldGone
    move.l [Frame::ANSWER,a6],d0
    bra.w Return
    OldGone:
    bra FindFree
    HasNoOld:
    clr.l [Frame::PLACE,a6]

    ; A free entry. When there is none, the directory grows, but not a root.
    FindFree:
    pea [Frame::PLACE,a6]
    move.w #-1,-[a7]
    pea [Frame::FREE_PATTERN,a6]
    move.l a5,-[a7]
    jsr [FindEntry]
    adda.w #$E,a7
    movea.l d0,a4
    move.l a4,d0
    bne HasEntry
    tst.w [OpenFile::PLACE_CLUSTER,a3]
    bge CanGrow
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    CanGrow:
    move.w #1,[TableSectorIsOld]
    move.w #1,[a7]
    move.l a3,-[a7]
    jsr [GoToNextCluster]
    addq.l #4,a7
    ext.l d0
    move.l d0,[Frame::ANSWER,a6]
    move.w #1,[TableSectorIsOld]
    tst.l [Frame::ANSWER,a6]
    beq HasGrown
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    HasGrown:
    move.l a5,[a7]
    jsr [ClearCluster]
    clr.l [Frame::PLACE,a6]
    bra FindFree

    ; The entry.
    HasEntry:
    pea [Frame::NAME,a6]
    move.l [Frame::REST,a6],-[a7]
    jsr [PackName]
    addq.l #8,a7
    move.b [Frame::ATTRIBUTES + 1,a6],d0
    ext.w d0
    and.w #VOLUME | SUBDIRECTORY,d0
    bne HasAttributes
    ori.b #ARCHIVE,[Frame::ATTRIBUTES + 1,a6]
    HasAttributes:
    move.b [Frame::ATTRIBUTES + 1,a6],[DirectoryEntry::ATTRIBUTES,a4]
    clr.w d7
    bra TestUnused
    NextUnused:
    movea.l a4,a0
    movea.w d7,a1
    adda.l a1,a0
    clr.b [DirectoryEntry::UNUSED,a0]
    addq.w #1,d7
    TestUnused:
    cmp.w #DirectoryEntry::TIME - DirectoryEntry::UNUSED,d7
    blt NextUnused
    move.w [CurrentTime],[DirectoryEntry::TIME,a4]
    move.l a4,[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    jsr [SwapWord]
    move.w [CurrentDate],[DirectoryEntry::DATE,a4]
    move.l a4,[a7]
    addi.l #DirectoryEntry::DATE,[a7]
    jsr [SwapWord]
    clr.w [DirectoryEntry::CLUSTER,a4]
    clr.l [DirectoryEntry::BYTES,a4]
    subi.l #DirectoryEntry::SIZE,[Frame::PLACE,a6]

    ; The name, and the file is open.
    move.l [Frame::PLACE,a6],[a7]
    move.l a3,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    pea [Frame::NAME,a6]
    move.l #PACKED_NAME_BYTES,-[a7]
    move.l a3,-[a7]
    bsr.w WriteFile
    adda.w #$C,a7
    move.w #CLOSE_DIRECTORY,[a7]
    move.l a3,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    move.l [Frame::PLACE,a6],[a7]
    move.l a3,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l a3,-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.l d0,[Frame::REST,a6]
    btst #0,[DirectoryEntry::ATTRIBUTES,a4]
    beq IsNotReadOnly
    clr.w [a7]
    bra HasMode
    IsNotReadOnly:
    move.w #2,[a7]
    HasMode:
    move.l a5,-[a7]
    move.l [Frame::REST,a6],-[a7]
    jsr [MakeHandle]
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    move.w d0,d6
    tst.l [Frame::ANSWER,a6]
    bge HasFileHandle
    move.l [Frame::ANSWER,a6],d0
    bra Return
    HasFileHandle:
    move.w d6,[a7]
    jsr [GetOpenFile]
    movea.l d0,a0
    ori.w #1,[4,a0]
    move.w d6,d0
    ext.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; Opens a file.
;; Out: d0 = the handle, or an error
.proc OpenByName
    .enum Frame
        LOCALS = -8
        PLACE = -8
        REST = -4
        PATH = 8
        MODE = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    clr.w [a7]
    pea [Frame::REST,a6]
    move.l [Frame::PATH,a6],-[a7]
    jsr [FindDirectory]
    addq.l #8,a7
    movea.l d0,a4
    move.l a4,d0
    bne HasDirectory
    moveq #ERROR_NO_FILE,d0
    bra Return
    HasDirectory:
    clr.l [Frame::PLACE,a6]
    pea [Frame::PLACE,a6]
    move.w #FILE_ATTRIBUTES,-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a4,-[a7]
    jsr [FindEntry]
    adda.w #$E,a7
    movea.l d0,a5
    move.l a5,d0
    bne IsFound
    moveq #ERROR_NO_FILE,d0
    bra Return

    ; One that can only be read can't be opened to write.
    IsFound:
    btst #0,[DirectoryEntry::ATTRIBUTES,a5]
    beq CanOpen
    tst.w [Frame::MODE,a6]
    beq CanOpen
    moveq #ERROR_NO_ACCESS,d0
    bra Return
    CanOpen:
    move.w [Frame::MODE,a6],[a7]
    move.l a4,-[a7]
    move.l a5,-[a7]
    jsr [MakeHandle]
    addq.l #8,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fattrib`: reads or changes a file's attributes.
;; Out: d0 = the attributes, or an error
.proc GetOrSetAttributes
    .enum Frame
        LOCALS = -$A
        OLD = -$A
        PLACE = -8
        REST = -4
        PATH = 8
        CHANGES = $C
        ATTRIBUTES = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    clr.l [Frame::PLACE,a6]
    clr.w [a7]
    pea [Frame::REST,a6]
    move.l [Frame::PATH,a6],-[a7]
    jsr [FindDirectory]
    addq.l #8,a7
    movea.l d0,a4
    move.l a4,d0
    beq IsMissing
    pea [Frame::PLACE,a6]
    move.w #FILE_ATTRIBUTES,-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a4,-[a7]
    jsr [FindEntry]
    adda.w #$E,a7
    tst.l d0
    bne IsFound
    IsMissing:
    moveq #ERROR_NO_FILE,d0
    bra.w Return
    IsFound:
    subi.l #DirectoryEntry::SIZE - DirectoryEntry::ATTRIBUTES,[Frame::PLACE,a6]
    movea.l [Directory::FILE,a4],a5
    move.l [Frame::PLACE,a6],[a7]
    move.l a5,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    pea [Frame::OLD,a6]
    move.l #1,-[a7]
    move.l a5,-[a7]
    bsr.w ReadFile
    adda.w #$C,a7
    tst.w [Frame::CHANGES,a6]
    bne Change
    move.b [Frame::OLD,a6],d0
    ext.w d0
    ext.l d0
    and.l #$FF,d0
    bra Return
    Unreached:
    bra Changed

    ; No bit but those of files may be given.
    Change:
    move.b [Frame::ATTRIBUTES + 1,a6],d0
    ext.w d0
    and.w #~FILE_ATTRIBUTES,d0
    beq CanChange
    moveq #ERROR_NO_ACCESS,d0
    bra Return
    CanChange:
    move.l [Frame::PLACE,a6],[a7]
    move.l a5,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    pea [Frame::ATTRIBUTES + 1,a6]
    move.l #1,-[a7]
    move.l a5,-[a7]
    bsr.w WriteFile
    adda.w #$C,a7
    move.w #CLOSE_DIRECTORY,[a7]
    move.l a5,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    Changed:
    move.b [Frame::ATTRIBUTES + 1,a6],d0
    ext.w d0
    ext.l d0
    and.l #$FF,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fdatime`: reads or changes an open file's time and date.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
.proc GetOrSetTime
    .enum Frame
        LOCALS = -4
        TIME = -4
        DATE = -2
        TIME_AND_DATE = 8
        HANDLE = $C
        CHANGES = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    move.w [Frame::HANDLE,a6],[a7]
    jsr [GetOpenFile]
    movea.l d0,a5
    move.l a5,d0
    beq IsBad
    move.l a5,d0
    bge IsFile
    IsBad:
    moveq #ERROR_BAD_HANDLE,d0
    bra.w Return
    IsFile:
    tst.w [Frame::CHANGES,a6]
    bne Change
    movea.l [Frame::TIME_AND_DATE,a6],a0
    move.w [OpenFile::TIME,a5],[a0]
    movea.l [Frame::TIME_AND_DATE,a6],a0
    move.w [OpenFile::DATE,a5],[TimeAndDate::DATE,a0]
    move.l [Frame::TIME_AND_DATE,a6],[a7]
    jsr [SwapWord]
    move.l [Frame::TIME_AND_DATE,a6],[a7]
    addq.l #TimeAndDate::DATE,[a7]
    jsr [SwapWord]
    clr.l d0
    bra Return

    ; All open files of the directory with the same first cluster get the time, and so all empty ones when this one is
    ; empty.
    Change:
    movea.l [Frame::TIME_AND_DATE,a6],a0
    move.w [a0],[Frame::TIME,a6]
    movea.l [Frame::TIME_AND_DATE,a6],a0
    move.w [TimeAndDate::DATE,a0],[Frame::DATE,a6]
    move.l a6,[a7]
    subq.l #-Frame::TIME,[a7]
    jsr [SwapWord]
    move.l a6,[a7]
    subq.l #-Frame::DATE,[a7]
    jsr [SwapWord]
    movea.l [OpenFile::DIRECTORY,a5],a0
    movea.l [Directory::FILES,a0],a4
    bra TestFile
    NextFile:
    move.w [OpenFile::CLUSTER,a4],d0
    cmp.w [OpenFile::CLUSTER,a5],d0
    bne StepFile
    move.w [Frame::TIME,a6],[OpenFile::TIME,a4]
    move.w [Frame::DATE,a6],[OpenFile::DATE,a4]
    ori.w #1,[OpenFile::CHANGES,a4]
    StepFile:
    movea.l [a4],a4
    TestFile:
    move.l a4,d0
    bne NextFile
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fdelete`: deletes a file.
;; Out: d0 = 0, or an error
.proc DeleteFile
    .enum Frame
        LOCALS = -8
        PLACE = -8
        REST = -4
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    clr.l [Frame::PLACE,a6]
    clr.w [a7]
    pea [Frame::REST,a6]
    move.l [Frame::PATH,a6],-[a7]
    jsr [FindDirectory]
    addq.l #8,a7
    movea.l d0,a5
    move.l a5,d0
    beq IsMissing
    pea [Frame::PLACE,a6]
    move.w #FILE_ATTRIBUTES,-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a5,-[a7]
    jsr [FindEntry]
    adda.w #$E,a7
    movea.l d0,a4
    move.l a4,d0
    bne IsFound
    IsMissing:
    moveq #ERROR_NO_FILE,d0
    bra Return
    IsFound:
    btst #0,[DirectoryEntry::ATTRIBUTES,a4]
    beq CanDelete
    moveq #ERROR_NO_ACCESS,d0
    bra Return
    CanDelete:
    subi.l #DirectoryEntry::SIZE,[Frame::PLACE,a6]
    move.l [Frame::PLACE,a6],[a7]
    move.l a4,-[a7]
    move.l a5,-[a7]
    bsr RemoveEntry
    addq.l #8,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; Frees a file's clusters and erases its entry. The program's own open files on it leave the directory's list. A fault:
;; their handles and records stay.
;; Out: d0 = 0, or <ERROR_NO_ACCESS> when another program has the file open
.proc RemoveEntry
    .enum Frame
        LOCALS = -4
        CLUSTER = -4
        ERASED_MARK = -2
        DIRECTORY = 8
        ENTRY = $C
        PLACE = $10
    .endenum
    ; D6: the next one. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    movea.l [Directory::FILES,a0],a4
    bra TestFile
    NextFile:
    move.l [OpenFile::ENTRY_PLACE,a4],d0
    cmp.l [Frame::PLACE,a6],d0
    bne StepFile
    clr.w d7
    bra TestHandle
    NextHandle:
    move.w d7,d0
    mulu #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    cmpa.l [a0],a4
    bne StepHandle
    move.w d7,d0
    mulu #Handle::SIZE,d0
    movea.l d0,a0
    movea.l #Handles,a1
    move.l [4,a0,a1.l],d0
    cmp.l [CurrentProgram],d0
    bne IsOthers
    clr.w [a7]
    move.l a4,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    bra StepHandle
    IsOthers:
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    StepHandle:
    addq.w #1,d7
    TestHandle:
    cmp.w #HANDLE_COUNT,d7
    bcs NextHandle
    StepFile:
    movea.l [a4],a4
    TestFile:
    move.l a4,d0
    bne NextFile

    ; Its clusters.
    movea.l [Frame::DIRECTORY,a6],a0
    movea.l [Directory::DISK,a0],a5
    movea.l [Frame::ENTRY,a6],a0
    move.w [DirectoryEntry::CLUSTER,a0],[Frame::CLUSTER,a6]
    move.l a6,[a7]
    subq.l #-Frame::CLUSTER,[a7]
    jsr [SwapWord]
    move.w [Frame::CLUSTER,a6],d7
    move.w #1,[TableSectorIsOld]
    bra TestCluster
    NextCluster:
    move.l a5,[a7]
    move.w d7,-[a7]
    jsr [GetNextCluster]
    addq.l #2,a7
    move.w d0,d6
    tst.w d6
    beq IsDone
    cmp.w #LAST_CLUSTERS_16,d6
    bcs FreeCluster
    cmp.w #LAST_CLUSTER,d6
    beq FreeCluster
    IsDone:
    bra ClustersDone
    Unreached:
    bra StepCluster
    FreeCluster:
    move.l a5,[a7]
    clr.w -[a7]
    move.w d7,-[a7]
    jsr [SetNextCluster]
    addq.l #4,a7
    StepCluster:
    move.w d6,d7
    TestCluster:
    tst.w d7
    beq ClustersDone
    cmp.w #LAST_CLUSTER,d7
    bne NextCluster

    ; The entry.
    ClustersDone:
    move.w #1,[TableSectorIsOld]
    movea.l [Frame::DIRECTORY,a6],a0
    movea.l [Directory::FILE,a0],a4
    move.l [Frame::PLACE,a6],[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.b #ERASED,[Frame::ERASED_MARK,a6]
    pea [Frame::ERASED_MARK,a6]
    move.l #1,-[a7]
    move.l a4,-[a7]
    bsr.w WriteFile
    adda.w #$C,a7
    move.w #CLOSE_DIRECTORY,[a7]
    move.l a4,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Frename`: gives a file another name, and possibly another directory of the drive. A directory can
;; only change its name.
;; Out: d0 = 0, or an error
.proc RenameFile
    .enum Frame
        LOCALS = -$24
        PLACE = -$24
        NEW_DIRECTORY = -$20
        OLD_DIRECTORY = -$1C
        ENTRY_ADDRESS = -$18
        ENTRY = -$14
        NEW_REST = -8
        OLD_REST = -4
        UNUSED = 8
        OLD = $A
        NEW = $E
    .endenum
    ; D4: the old handle. D5: the answer. D6: the attributes. D7: the new handle.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    clr.l [Frame::PLACE,a6]
    clr.w [a7]
    pea [Frame::OLD_REST,a6]
    move.l [Frame::OLD,a6],-[a7]
    jsr [FindDirectory]
    addq.l #8,a7
    move.l d0,[Frame::OLD_DIRECTORY,a6]
    bne HasOldDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    HasOldDirectory:
    pea [Frame::PLACE,a6]
    move.w #NOT_VOLUMES,-[a7]
    move.l [Frame::OLD_REST,a6],-[a7]
    move.l [Frame::OLD_DIRECTORY,a6],-[a7]
    jsr [FindEntry]
    adda.w #$E,a7
    move.l d0,[Frame::ENTRY_ADDRESS,a6]
    bne IsFound
    moveq #ERROR_NO_FILE,d0
    bra.w Return

    ; No file may have the new name.
    IsFound:
    movea.l [Frame::ENTRY_ADDRESS,a6],a0
    move.b [DirectoryEntry::ATTRIBUTES,a0],d0
    ext.w d0
    move.w d0,d6
    clr.l [a7]
    move.w #ANY_ATTRIBUTES & $FFF7,-[a7]
    move.l [Frame::NEW,a6],-[a7]
    jsr [FindFile]
    addq.l #6,a7
    tst.l d0
    bne IsFreeName
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    IsFreeName:
    clr.w [a7]
    pea [Frame::NEW_REST,a6]
    move.l [Frame::NEW,a6],-[a7]
    jsr [FindDirectory]
    addq.l #8,a7
    move.l d0,[Frame::NEW_DIRECTORY,a6]
    bne HasNewDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    HasNewDirectory:
    movea.l [Frame::NEW_REST,a6],a0
    tst.b [a0]
    bne HasNewName
    moveq #ERROR_BAD_NAME,d0
    bra.w Return
    HasNewName:
    movea.l [Frame::OLD_DIRECTORY,a6],a0
    movea.l [Directory::DISK,a0],a0
    move.w [Disk::DRIVE,a0],d0
    movea.l [Frame::NEW_DIRECTORY,a6],a1
    movea.l [Directory::DISK,a1],a1
    move.w [Disk::DRIVE,a1],d1
    cmp.w d1,d0
    beq IsSameDrive
    moveq #ERROR_OTHER_DRIVE,d0
    bra.w Return

    ; A directory.
    IsSameDrive:
    cmp.w #SUBDIRECTORY,d6
    bne IsFile
    move.l [Frame::OLD_DIRECTORY,a6],d0
    cmp.l [Frame::NEW_DIRECTORY,a6],d0
    beq IsSameDirectory
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    IsSameDirectory:
    move.l [Frame::NEW_REST,a6],[a7]
    move.l [Frame::OLD,a6],-[a7]
    move.l [Frame::OLD_DIRECTORY,a6],-[a7]
    bsr.w RenameDirectory
    addq.l #8,a7
    bra.w Return

    ; A file. Opening it finds its entry.
    IsFile:
    move.w #2,[a7]
    move.l [Frame::OLD,a6],-[a7]
    jsr [Open]
    addq.l #4,a7
    move.l d0,d4
    bge IsOpen
    move.l d4,d0
    bra.w Return
    IsOpen:
    move.l d4,d0
    move.w d0,[a7]
    jsr [GetOpenFile]
    movea.l d0,a5
    movea.l [OpenFile::PARENT_FILE,a5],a4
    move.b #ERASED,[Frame::ENTRY,a6]
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l [Frame::OLD_DIRECTORY,a6],d0
    cmp.l [Frame::NEW_DIRECTORY,a6],d0
    beq.w IsSameDirectory2

    ; Another directory: the old entry is erased, and a new file gets its time, date, first cluster and size. A fault:
    ; when the new file can't be made, which isn't tested, the old entry is gone already.
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l a4,-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.l d0,[Frame::ENTRY_ADDRESS,a6]
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    pea [Frame::ENTRY,a6]
    move.l #1,-[a7]
    move.l a4,-[a7]
    bsr.w WriteFile
    adda.w #$C,a7
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    pea [Frame::ENTRY,a6]
    move.l #10,-[a7]
    move.l a4,-[a7]
    bsr.w ReadFile
    adda.w #$C,a7
    move.w d6,[a7]
    move.l [Frame::NEW,a6],-[a7]
    jsr [CreateAndOpen]
    addq.l #4,a7
    move.w d0,d7
    move.w d7,[a7]
    jsr [GetOpenFile]
    movea.l d0,a3
    move.l [OpenFile::ENTRY_PLACE,a3],[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    move.l [OpenFile::PARENT_FILE,a3],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    pea [Frame::ENTRY,a6]
    move.l #10,-[a7]
    move.l [OpenFile::PARENT_FILE,a3],-[a7]
    bsr.w WriteFile
    adda.w #$C,a7
    andi.w #$FFFE,[OpenFile::CHANGES,a3]
    move.w d7,[a7]
    jsr [CloseHandle]
    move.w #CLOSE_DIRECTORY,[a7]
    move.l [OpenFile::PARENT_FILE,a3],-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    bra Close

    ; The same directory: the entry gets the new name.
    IsSameDirectory2:
    pea [Frame::ENTRY,a6]
    move.l [Frame::NEW_REST,a6],-[a7]
    jsr [PackName]
    addq.l #8,a7
    pea [Frame::ENTRY,a6]
    move.l #PACKED_NAME_BYTES,-[a7]
    move.l a4,-[a7]
    bsr.w WriteFile
    adda.w #$C,a7
    Close:
    move.l d4,d0
    move.w d0,[a7]
    jsr [CloseHandle]
    move.l d0,d5
    bge IsClosed
    move.l d5,d0
    bra Return
    IsClosed:
    move.w #CLOSE_DIRECTORY,[a7]
    move.l a4,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d4-d7/a3-a5
    unlk a6
    rts
.endproc

;; Gives a directory another name, in its record and its entry.
;; Out: d0 = 0, or an error
.proc RenameDirectory
    .enum Frame
        LOCALS = -$1C
        DIRECTORY = -$1C
        REST = -$18
        NAME = -$14
        PARENT = 8
        OLD = $C
        NEW = $10
    .endenum
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    clr.w [a7]
    move.l [Frame::NEW,a6],-[a7]
    jsr [CountDots]
    addq.l #4,a7
    tst.w d0
    beq IsName
    moveq #ERROR_BAD_NAME,d0
    bra.w Return
    IsName:
    move.w #1,[a7]
    pea [Frame::REST,a6]
    move.l [Frame::OLD,a6],-[a7]
    jsr [FindDirectory]
    addq.l #8,a7
    move.l d0,[Frame::DIRECTORY,a6]
    bne IsFound
    moveq #ERROR_NO_PATH,d0
    bra Return
    IsFound:
    pea [Frame::NAME,a6]
    move.l [Frame::NEW,a6],-[a7]
    jsr [PackName]
    addq.l #8,a7
    move.l [Frame::DIRECTORY,a6],[a7]
    pea [Frame::NAME,a6]
    move.w #PACKED_NAME_BYTES,-[a7]
    jsr [MoveBytes]
    addq.l #6,a7
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::ENTRY_PLACE,a0],[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::PARENT_FILE,a0],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    pea [Frame::NAME,a6]
    move.l #PACKED_NAME_BYTES,-[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::PARENT_FILE,a0],-[a7]
    bsr.w WriteFile
    adda.w #$C,a7
    move.w #CLOSE_DIRECTORY,[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::PARENT_FILE,a0],-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fseek`: changes a file's place, from its start, its place or its end on.
;; Out: d0 = the place, or an error
.proc Seek
    .enum Frame
        OFFSET = 8
        HANDLE = $C
        FROM = $E
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w [Frame::HANDLE,a6],[a7]
    jsr [GetOpenFile]
    movea.l d0,a5
    move.l a5,d0
    beq IsBad
    move.l a5,d0
    bge IsFile
    IsBad:
    moveq #ERROR_BAD_HANDLE,d0
    bra Return
    IsFile:
    cmpi.w #FROM_END,[Frame::FROM,a6]
    bne TestFromHere
    move.l [OpenFile::BYTES,a5],d0
    add.l d0,[Frame::OFFSET,a6]
    bra HasPlace
    TestFromHere:
    cmpi.w #FROM_HERE,[Frame::FROM,a6]
    bne TestFromStart
    move.l [OpenFile::PLACE,a5],d0
    add.l d0,[Frame::OFFSET,a6]
    bra HasPlace
    TestFromStart:
    tst.w [Frame::FROM,a6]
    beq HasPlace
    moveq #ERROR_NOT_A_CALL,d0
    bra Return
    HasPlace:
    move.l [Frame::OFFSET,a6],[a7]
    move.l a5,-[a7]
    bsr GoToPlace
    addq.l #4,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Sets a file's place, and finds its cluster.
;; Out: d0 = the place, or an error
.proc GoToPlace
    .enum Frame
        LOCALS = -4
        IS_AT_EDGE = -4
        KNOWN_CLUSTERS = -2
        FILE = 8
        PLACE = $C
    .endenum
    ; D4: the index. D5: the cluster. D6: the clusters. D7: the place.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    move.l [Frame::PLACE,a6],d7
    cmp.l [OpenFile::BYTES,a5],d7
    ble IsNotAfterEnd
    moveq #ERROR_BAD_PLACE,d0
    bra.w Return
    IsNotAfterEnd:
    tst.l d7
    bge IsNotBeforeStart
    moveq #ERROR_BAD_PLACE,d0
    bra.w Return
    IsNotBeforeStart:
    movea.l [OpenFile::DISK,a5],a4
    tst.l d7
    bne IsNotStart
    clr.w d5
    clr.w [OpenFile::PLACE_BYTE,a5]
    bra.w SetCluster

    ; A place at a cluster's end still has the cluster before it.
    IsNotStart:
    tst.w [OpenFile::PLACE_BYTE,a5]
    beq IsAtEdge
    move.w [OpenFile::PLACE_BYTE,a5],d0
    cmp.w [Disk::CLUSTER_BYTES,a4],d0
    beq IsAtEdge
    clr.w d0
    bra HasSide
    IsAtEdge:
    moveq #1,d0
    HasSide:
    move.w d0,[Frame::IS_AT_EDGE,a6]
    move.l d7,d0
    movea.w [Disk::CLUSTER_SHIFT,a4],a1
    adda.l a1,a1
    adda.l #BitMasks,a1
    move.w [a1],d1
    ext.l d1
    and.l d1,d0
    move.w d0,[OpenFile::PLACE_BYTE,a5]

    ; How many clusters to go: from the file's present place if the new one isn't before it, or else from the start.
    move.l d7,d0
    move.w [Disk::CLUSTER_SHIFT,a4],d1
    asr.l d1,d0
    move.w d0,d6
    tst.w [OpenFile::PLACE_CLUSTER,a5]
    beq FromStart
    cmp.l [OpenFile::PLACE,a5],d7
    blt FromStart
    move.l [OpenFile::PLACE,a5],d0
    move.w [Disk::CLUSTER_SHIFT,a4],d1
    asr.l d1,d0
    move.w d0,[Frame::KNOWN_CLUSTERS,a6]
    sub.w [Frame::KNOWN_CLUSTERS,a6],d6
    add.w [Frame::IS_AT_EDGE,a6],d6
    move.w [OpenFile::PLACE_CLUSTER,a5],d5
    bra HasStart
    FromStart:
    move.w [OpenFile::CLUSTER,a5],d5
    HasStart:
    move.w #1,[TableSectorIsOld]
    moveq #1,d4
    bra TestCluster
    NextCluster:
    move.l a4,[a7]
    move.w d5,-[a7]
    jsr [GetNextCluster]
    addq.l #2,a7
    move.w d0,d5
    cmp.w #LAST_CLUSTER,d5
    bne StepCluster
    move.w #1,[TableSectorIsOld]
    moveq #-1,d0
    bra Return
    StepCluster:
    addq.w #1,d4
    TestCluster:
    cmp.w d6,d4
    blt NextCluster
    tst.w [OpenFile::PLACE_BYTE,a5]
    beq HasCluster
    tst.w d6
    beq HasCluster
    move.l a4,[a7]
    move.w d5,-[a7]
    jsr [GetNextCluster]
    addq.l #2,a7
    move.w d0,d5
    HasCluster:
    move.w #1,[TableSectorIsOld]
    SetCluster:
    move.w d5,[OpenFile::PLACE_CLUSTER,a5]
    move.w d5,d0
    muls [Disk::CLUSTER_SECTORS,a4],d0
    move.w d0,[OpenFile::PLACE_SECTOR,a5]
    move.l d7,[OpenFile::PLACE,a5]
    move.l d7,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d4-d7/a4-a5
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
    cmp.w #FIRST_HANDLE,d7
    bge IsFile
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0,d7.w],d0
    ext.w d0
    move.w d0,d7
    ble Return
    IsFile:
    subq.w #FIRST_HANDLE,d7
    Return:
    move.w d7,d0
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
    tst.w [Frame::HANDLE,a6]
    blt IsBad
    cmpi.w #HANDLE_LIMIT,[Frame::HANDLE,a6]
    blt IsHandle
    IsBad:
    clr.l d0
    bra Return
    IsHandle:
    move.w [Frame::HANDLE,a6],[a7]
    bsr GetHandleIndex
    move.w d0,[Frame::HANDLE,a6]
    tst.w [Frame::HANDLE,a6]
    bge IsFile
    clr.l d0
    bra Return
    IsFile:
    move.w [Frame::HANDLE,a6],d0
    muls #Handle::SIZE,d0
    movea.l d0,a0
    movea.l #Handles,a1
    move.l [0,a0,a1.l],d0
    Return:
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fdup`: makes another handle for what a standard handle stands for.
;; Out: d0 = the handle, or an error
.proc CopyHandle
    .enum Frame
        HANDLE = 8
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    tst.w [Frame::HANDLE,a6]
    blt IsBad
    cmpi.w #STANDARD_HANDLES,[Frame::HANDLE,a6]
    blt IsStandard
    IsBad:
    moveq #ERROR_BAD_HANDLE,d0
    bra Return
    IsStandard:
    bsr.w FindFreeHandle
    move.w d0,d7
    bge HasEntry
    moveq #ERROR_NO_HANDLE_LEFT,d0
    bra Return
    HasEntry:
    move.w d7,d0
    muls #Handle::SIZE,d0
    movea.l d0,a5
    adda.l #Handles,a5
    move.l [CurrentProgram],[Handle::OWNER,a5]
    movea.w [Frame::HANDLE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [$30,a0,a1.l],d0
    ext.w d0
    move.w d0,[Frame::HANDLE,a6]
    ble IsDevice
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [a0],[a5]
    bra Finish
    IsDevice:
    movea.w [Frame::HANDLE,a6],a0
    move.l a0,[a5]
    Finish:
    move.w #1,[Handle::USES,a5]
    move.w d7,d0
    addq.w #FIRST_HANDLE,d0
    ext.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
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
    move.l [Frame::BOTH_HANDLES,a6],-[a7]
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
    ; D5: the device. D6: the handle. D7: the standard.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    movea.l [Frame::BASE_PAGE,a6],a5
    move.w [Frame::STANDARD,a6],d7
    move.w [Frame::HANDLE,a6],d6
    tst.w d7
    blt IsBad
    cmp.w #STANDARD_HANDLES,d7
    blt IsStandard
    IsBad:
    moveq #ERROR_BAD_HANDLE,d0
    bra.w Return
    IsStandard:
    tst.w d6
    bge IsFile
    move.w d6,d0
    movea.l a5,a1
    movea.w d7,a2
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
    move.w d6,[a7]
    bsr.w GetOpenFile
    tst.l d0
    bne IsOpen
    moveq #ERROR_BAD_HANDLE,d0
    bra Return
    IsOpen:
    move.w d6,d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [a0],d5
    bge Share
    move.l d5,d0
    movea.l a5,a1
    movea.w d7,a2
    adda.l a2,a1
    move.b d0,[BasePage::HANDLES,a1]
    bra IsDone
    Share:
    move.w d6,d0
    movea.l a5,a1
    movea.w d7,a2
    adda.l a2,a1
    move.b d0,[BasePage::HANDLES,a1]
    move.w d6,d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    movea.l d0,a0
    movea.l #Handles,a1
    move.w [8,a0,a1.l],d0
    move.w d6,d1
    subq.w #FIRST_HANDLE,d1
    muls #Handle::SIZE,d1
    add.l #Handles,d1
    movea.l d1,a1
    addq.w #1,[8,a1]
    IsDone:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fclose`: closes a handle. A standard handle gets its device back. The file's entry is written, and
;; its record goes when the handle's <Handle::USES> are over: also when a handle that `Fdup` made still stands for it, a
;; fault.
;; Out: d0 = 0, or an error
.proc CloseHandle
    .enum Frame
        HANDLE = 8
    .endenum
    ; D6: the answer. D7: the handle.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    movea.l d0,a4
    adda.l #Handles,a4
    tst.w [Frame::HANDLE,a6]
    bge IsNoDevice
    clr.l d0
    bra.w Return
    IsNoDevice:
    move.w [Frame::HANDLE,a6],d7
    move.w d7,d0
    cmp.w #FIRST_HANDLE,d0
    bge IsNotStandard
    movea.w [Frame::HANDLE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [$30,a0,a1.l],d0
    ext.w d0
    move.w d0,[Frame::HANDLE,a6]
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    movea.l d0,a4
    adda.l #Handles,a4
    movea.w d7,a0
    adda.l [CurrentProgram],a0
    movea.w d7,a1
    adda.l #StandardHandles,a1
    move.b [a1],[$30,a0]
    tst.w [Frame::HANDLE,a6]
    bge IsFile
    clr.l d0
    bra Return
    IsFile:
    bra CloseIt
    IsNotStandard:
    tst.l [a4]
    bge CloseIt
    subq.w #1,[Handle::USES,a4]
    bne DeviceDone
    clr.l [a4]
    clr.l [Handle::OWNER,a4]
    DeviceDone:
    clr.l d0
    bra Return
    CloseIt:
    move.w [Frame::HANDLE,a6],[a7]
    bsr.w GetOpenFile
    movea.l d0,a5
    move.l a5,d0
    bne IsOpen
    moveq #ERROR_BAD_HANDLE,d0
    bra Return
    IsOpen:
    clr.w [a7]
    move.l a5,-[a7]
    jsr [CloseFile]
    addq.l #4,a7
    move.l d0,d6
    subq.w #1,[Handle::USES,a4]
    bne Answer
    move.l [a4],[a7]
    jsr [FreeRecord]
    clr.l [a4]
    clr.l [Handle::OWNER,a4]
    Answer:
    move.l d6,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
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
    beq IsBad
    tst.l [Frame::BYTES,a6]
    bne HasBytes
    clr.l d0
    bra Return
    HasBytes:
    move.l [Frame::MEMORY,a6],[a7]
    move.l [Frame::BYTES,a6],-[a7]
    move.l a5,-[a7]
    jsr [ReadFile]
    addq.l #8,a7
    bra Return
    IsBad:
    moveq #ERROR_BAD_HANDLE,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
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
    beq IsBad
    tst.l [Frame::BYTES,a6]
    bne HasBytes
    clr.l d0
    bra Return
    HasBytes:
    ori.w #1,[OpenFile::CHANGES,a5]
    move.l [Frame::MEMORY,a6],[a7]
    move.l [Frame::BYTES,a6],-[a7]
    move.l a5,-[a7]
    jsr [WriteFile]
    addq.l #8,a7
    bra Return
    IsBad:
    moveq #ERROR_BAD_HANDLE,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Makes a handle for a directory's entry.
;; Out: d0 = the handle, or <ERROR_NO_HANDLE_LEFT>
.proc MakeHandle
    .enum Frame
        ENTRY = 8
        DIRECTORY = $C
        MODE = $10
    .endenum
    ; D6: the handle. D7: the index.
    link a6,#0
    movem.l d5-d7,-[a7]
    bsr FindFreeHandle
    move.w d0,d7
    bge HasEntry
    moveq #ERROR_NO_HANDLE_LEFT,d0
    bra Return
    HasEntry:
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [CurrentProgram],[4,a0]
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.w #1,[8,a0]
    move.w d7,d6
    addq.w #FIRST_HANDLE,d6
    move.w [Frame::MODE,a6],[a7]
    move.w d6,-[a7]
    move.l [Frame::DIRECTORY,a6],-[a7]
    move.l [Frame::ENTRY,a6],-[a7]
    jsr [AddOpenFile]
    adda.w #$A,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; Finds a free entry of <Handles>.
;; Out: d0 = its number, or -1
.proc FindFreeHandle
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    clr.w d7
    movea.l #Handles,a5
    bra TestHandle
    NextHandle:
    tst.l [Handle::OWNER,a5]
    bne StepHandle
    move.w d7,d0
    bra Return
    StepHandle:
    addq.w #1,d7
    adda.l #Handle::SIZE,a5
    TestHandle:
    cmp.w #HANDLE_COUNT,d7
    blt NextHandle
    moveq #-1,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fgetdta`.
;; Out: d0 = the address of the program's <FileMatch>
.proc GetMatchAddress
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.l [BasePage::MATCH,a0],d0
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fsetdta`: changes the address of the program's <FileMatch>.
.proc SetMatchAddress
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        MATCH = 8
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.l [Frame::MATCH,a6],[BasePage::MATCH,a0]
    unlk a6
    rts
.endproc

;; The GEMDOS call `Dsetdrv`: changes the program's current drive.
;; Out: d0 = the drives that there are, as bits
.proc SetDrive
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        DRIVE = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::DRIVE,a6],d0
    movea.l [CurrentProgram],a1
    move.b d0,[BasePage::DRIVE,a1]
    move.w #BIOS_DRIVES,[a7]
    jsr [CallBios]
    unlk a6
    rts
.endproc

;; The GEMDOS call `Dgetdrv`.
;; Out: d0 = the program's current drive
.proc GetDrive
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::DRIVE,a0],d0
    ext.w d0
    ext.l d0
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fsfirst`: finds the first file that matches a pattern and the attributes (<MatchesPattern>).
;; Out: d0 = 0, or an error
.proc FindFirstFile
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        PATH = 8
        ATTRIBUTES = $C
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.l [BasePage::MATCH,a0],[a7]
    move.w [Frame::ATTRIBUTES,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    jsr [FindFile]
    addq.l #6,a7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fcreate`: makes a file and opens it.
;; Out: d0 = the handle, or an error
.proc CreateAndOpen
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        PATH = 8
        ATTRIBUTES = $C
    .endenum
    link a6,#Frame::LOCALS

    ; A directory can't be made so, and a volume's name must be nothing else.
    btst #SUBDIRECTORY_BIT,[Frame::ATTRIBUTES + 1,a6]
    bne IsWrong
    btst #VOLUME_BIT,[Frame::ATTRIBUTES + 1,a6]
    beq CanMake
    cmpi.b #VOLUME,[Frame::ATTRIBUTES + 1,a6]
    beq CanMake
    IsWrong:
    moveq #ERROR_BAD_NAME,d0
    bra Return
    CanMake:
    move.b [Frame::ATTRIBUTES + 1,a6],d0
    ext.w d0
    move.w d0,[a7]
    andi.w #FILE_ATTRIBUTES | VOLUME,[a7]
    move.l [Frame::PATH,a6],-[a7]
    jsr [CreateFile]
    addq.l #4,a7
    Return:
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fopen`: opens a file.
;; Out: d0 = the handle, or an error
.proc Open
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        PATH = 8
        MODE = $C
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::MODE,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    jsr [OpenByName]
    addq.l #4,a7
    unlk a6
    rts
.endproc
