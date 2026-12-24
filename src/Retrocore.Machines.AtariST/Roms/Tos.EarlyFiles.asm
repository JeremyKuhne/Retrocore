; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S FILES
;;
;; Making, opening and deleting files, and their attributes and times. Tos.Files.asm has the later versions'. Tos.asm
;; describes the system as a whole.

;; Makes a handle for a directory's entry.
;; Out: d0 = the handle, <ERROR_NO_HANDLE_LEFT> or <ERROR_NO_MEMORY>
.proc MakeHandle
    .enum Frame
        ENTRY = 8
        DIRECTORY = $C
        MODE = $10
    .endenum
    ; D6: the handle. D7: the index.
    link a6,#0
    movem.l d5-d7,-[a7]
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
    bra Return
    HasHandle:
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [CurrentProgram],[Handle::OWNER,a0]
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.w #1,[Handle::USES,a0]
    move.w d7,d6
    addq.w #FIRST_HANDLE,d6
    move.w [Frame::MODE,a6],[a7]
    move.w d6,-[a7]
    move.l [Frame::DIRECTORY,a6],-[a7]
    move.l [Frame::ENTRY,a6],-[a7]
    bsr AddOpenFile
    adda.l #10,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; Makes the record of an open file, for a handle. If the file is open already, the new record gets the time, date,
;; first cluster and size of the other. Later changes of the cluster and the size stay in one of them.
;; Out: d0 = the handle, or <ERROR_NO_MEMORY>
.proc AddOpenFile
    .enum Frame
        LOCALS = -6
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
    move.w #4,[a7]
    jsr [TakeRecord]
    movea.l d0,a4
    move.l a4,d0
    bne HasRecord
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    HasRecord:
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
    move.l a4,[a7]
    addq.l #OpenFile::TIME,[a7]
    move.l [Frame::OTHER,a6],-[a7]
    addq.l #OpenFile::TIME,[a7]

    ; Twelve bytes, so the first half of the disk's address too, which is the same.
    move.w #OpenFile::DISK + 2 - OpenFile::TIME,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    movea.l [Frame::OTHER,a6],a0
    move.l a4,[OpenFile::NEXT_OPENING,a0]
    bra Answer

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
    Answer:
    move.w [Frame::HANDLE,a6],d0
    ext.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; Clears the cluster that a directory has just got.
;; Out: d0 = the address of its first sector's bytes
.proc ClearCluster
    .enum Frame
        LOCALS = -$E
        ANSWER = -$E
        DISK = -$A
        ADDRESS = -6
        SECTOR_BYTES = -2
        DIRECTORY = 8
    .endenum
    ; D6: the sector in the cluster. D7: the byte.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    movea.l [Directory::FILE,a0],a5
    movea.l [OpenFile::DISK,a5],a0
    move.l a0,[Frame::DISK,a6]
    move.w [Disk::SECTOR_BYTES,a0],[Frame::SECTOR_BYTES,a6]
    moveq #1,d6
    bra TestSector
    NextSector:
    move.w #1,[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::DISK,a0],-[a7]
    move.w d6,-[a7]
    move.w [OpenFile::PLACE_SECTOR,a5],d0
    add.w d0,[a7]
    bsr.w GetSector
    addq.l #6,a7
    move.l d0,[Frame::ADDRESS,a6]
    clr.w d7
    bra TestByte
    NextByte:
    movea.l [Frame::ADDRESS,a6],a0
    clr.b [a0]
    addq.l #1,[Frame::ADDRESS,a6]
    addq.w #1,d7
    TestByte:
    cmp.w [Frame::SECTOR_BYTES,a6],d7
    blt NextByte
    addq.w #1,d6
    TestSector:
    movea.l [Frame::DISK,a6],a0
    cmp.w [Disk::CLUSTER_SECTORS,a0],d6
    blt NextSector
    move.w #1,[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::DISK,a0],-[a7]
    move.w [OpenFile::PLACE_SECTOR,a5],-[a7]
    bsr.w GetSector
    addq.l #6,a7
    move.l d0,[Frame::ADDRESS,a6]
    move.l d0,[Frame::ANSWER,a6]
    clr.w d7
    bra TestFirstByte
    NextFirstByte:
    movea.l [Frame::ADDRESS,a6],a0
    clr.b [a0]
    addq.l #1,[Frame::ADDRESS,a6]
    addq.w #1,d7
    TestFirstByte:
    cmp.w [Frame::SECTOR_BYTES,a6],d7
    blt NextFirstByte
    move.l [Frame::ANSWER,a6],d0
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a5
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
    move.b [Frame::ATTRIBUTES + 1,a6],d0
    ext.w d0
    move.w d0,[a7]
    andi.w #$EF,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr CreateFile
    addq.l #4,a7
    unlk a6
    rts
.endproc

;; Makes a file or a directory, and opens it. A file of the same name goes before.
;; Out: d0 = the handle, or an error
.proc CreateFile
    .enum Frame
        LOCALS = -$24
        ANSWER = -$24
        PLACE = -$20
        HANDLE = -$1C
        INDEX = -$18
        PACKED_NAME = -$16
        FREE_PATTERN = -$A
        FREE_PATTERN_END = -9
        REST = -4
        PATH = 8
        ATTRIBUTES = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    move.b #ERASED,[Frame::FREE_PATTERN,a6]
    clr.b [Frame::FREE_PATTERN_END,a6]
    clr.w [a7]
    move.l a6,-[a7]
    subq.l #-Frame::REST,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return

    ; `.`, `..` and an empty name can't be made. A fault: whether a handle is left is seen only after the entry was
    ; written.
    HasDirectory:
    clr.w [a7]
    move.l [Frame::REST,a6],-[a7]
    bsr.w CountDots
    addq.l #4,a7
    tst.w d0
    beq IsName
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    IsName:
    movea.l [Directory::FILE,a5],a3
    move.l a3,d0
    bne HasFile
    move.l a5,[a7]
    bsr.w OpenDirectory
    movea.l d0,a3
    move.l a3,[Directory::FILE,a5]
    bne HasFile
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    HasFile:
    clr.l [Frame::PLACE,a6]
    move.l a6,[a7]
    addi.l #Frame::PLACE,[a7]
    move.w #-1,-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a5,-[a7]
    bsr.w FindEntry
    adda.l #10,a7
    movea.l d0,a4
    move.l a4,d0
    beq HasNoOld
    move.b [DirectoryEntry::ATTRIBUTES,a4],d0
    ext.w d0
    and.w #READ_ONLY | SUBDIRECTORY,d0
    beq CanGo
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    CanGo:
    subi.l #DirectoryEntry::SIZE,[Frame::PLACE,a6]
    move.l [Frame::PLACE,a6],[a7]
    move.l a4,-[a7]
    move.l a5,-[a7]
    bsr.w RemoveEntry
    addq.l #8,a7
    bra FindFree
    HasNoOld:
    clr.l [Frame::PLACE,a6]

    ; A free entry. When there is none, the directory grows, but not a root.
    FindFree:
    move.l a6,[a7]
    addi.l #Frame::PLACE,[a7]
    move.w #-1,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::FREE_PATTERN,[a7]
    move.l a5,-[a7]
    bsr.w FindEntry
    adda.l #10,a7
    movea.l d0,a4
    move.l a4,d0
    bne HasEntry
    tst.w [OpenFile::PLACE_CLUSTER,a3]
    bge CanGrow
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    CanGrow:
    move.w #1,[a7]
    move.l a3,-[a7]
    bsr.w GoToNextCluster
    addq.l #4,a7
    tst.w d0
    beq HasGrown
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    HasGrown:
    move.l a5,[a7]
    bsr.w ClearCluster
    clr.l [Frame::PLACE,a6]
    bra FindFree

    ; The entry.
    HasEntry:
    subi.l #DirectoryEntry::SIZE,[Frame::PLACE,a6]
    move.l a6,[a7]
    addi.l #Frame::PACKED_NAME,[a7]
    move.l [Frame::REST,a6],-[a7]
    bsr.w PackName
    addq.l #4,a7
    move.b [Frame::ATTRIBUTES + 1,a6],[DirectoryEntry::ATTRIBUTES,a4]
    clr.w [Frame::INDEX,a6]
    bra TestUnused
    NextUnused:
    movea.l a4,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    clr.b [DirectoryEntry::UNUSED,a0]
    addq.w #1,[Frame::INDEX,a6]
    TestUnused:
    cmpi.w #DirectoryEntry::TIME - DirectoryEntry::UNUSED,[Frame::INDEX,a6]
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
    move.l [Frame::PLACE,a6],[a7]
    move.l a3,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::PACKED_NAME,[a7]
    move.l #PACKED_NAME_BYTES,-[a7]
    move.l a3,-[a7]
    bsr.w WriteFile
    addq.l #8,a7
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
    bsr.w MakeHandle
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    move.w d0,[Frame::HANDLE,a6]
    tst.l [Frame::ANSWER,a6]
    bge IsMade
    move.l [Frame::ANSWER,a6],d0
    bra Return
    IsMade:
    move.w [Frame::HANDLE,a6],[a7]
    bsr.w GetOpenFile
    movea.l d0,a0
    ori.w #1,[OpenFile::CHANGES,a0]
    move.w [Frame::HANDLE,a6],d0
    ext.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Dcreate`: makes a directory, with the entries `.` and `..`.
;; Out: d0 = 0, or an error
.proc MakeDirectory
    .enum Frame
        LOCALS = -$1C
        NEW_DIRECTORY = -$1C
        ENTRY = -$18
        NEW_FILE = -$14
        PARENT_FILE = -$10
        FILE = -$C
        ANSWER = -8
        PARENT_CLUSTER = -4
        HANDLE = -2
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.w #SUBDIRECTORY,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w CreateFile
    addq.l #4,a7
    move.l d0,[Frame::ANSWER,a6]
    move.w d0,[Frame::HANDLE,a6]
    bge IsMade
    move.l [Frame::ANSWER,a6],d0
    bra.w Return
    IsMade:
    move.w [Frame::HANDLE,a6],[a7]
    bsr.w GetOpenFile
    move.l d0,[Frame::FILE,a6]
    movea.l [Frame::FILE,a6],a0
    move.l [OpenFile::PARENT_FILE,a0],[Frame::PARENT_FILE,a6]
    movea.l [Frame::FILE,a6],a0
    move.l [OpenFile::ENTRY_PLACE,a0],[a7]
    move.l [Frame::PARENT_FILE,a6],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l [Frame::PARENT_FILE,a6],-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.l d0,[Frame::ENTRY,a6]
    move.l [Frame::ENTRY,a6],[a7]
    movea.l [Frame::FILE,a6],a0
    move.l [OpenFile::DIRECTORY,a0],-[a7]
    bsr.w KnowDirectory
    addq.l #4,a7
    move.l d0,[Frame::NEW_DIRECTORY,a6]
    bne IsKnown
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    IsKnown:
    move.l [Frame::NEW_DIRECTORY,a6],[a7]
    bsr.w OpenDirectory
    move.l d0,[Frame::NEW_FILE,a6]
    move.l d0,-[a7]
    movea.l [Frame::NEW_DIRECTORY,a6],a0
    move.l [a7]+,[Directory::FILE,a0]
    bne HasFile
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    HasFile:
    move.w #1,[a7]
    move.l [Frame::NEW_FILE,a6],-[a7]
    bsr.w GoToNextCluster
    addq.l #4,a7
    tst.w d0
    beq HasCluster
    move.w #6,[a7]
    move.l [Frame::FILE,a6],-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    move.l [Frame::FILE,a6],[a7]
    jsr [FreeRecord]
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    moveq #0,d0
    ext.l d0
    move.l d0,[a0]
    move.w [Frame::HANDLE,a6],d1
    subq.w #FIRST_HANDLE,d1
    muls #Handle::SIZE,d1
    add.l #Handles,d1
    movea.l d1,a1
    move.l d0,[Handle::OWNER,a1]
    move.l [Frame::PATH,a6],[a7]
    bsr.w DeleteDirectory
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    HasCluster:
    move.l [Frame::NEW_DIRECTORY,a6],[a7]
    bsr.w ClearCluster
    movea.l d0,a5
    move.l a5,[a7]

    ; The directory's own entry.
    move.l #DotEntry,-[a7]
    move.w #DirectoryEntry::TIME,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    move.b #SUBDIRECTORY,[DirectoryEntry::ATTRIBUTES,a5]
    move.w [CurrentTime],[DirectoryEntry::TIME,a5]
    move.w [CurrentDate],[DirectoryEntry::DATE,a5]
    movea.l [Frame::NEW_FILE,a6],a0
    move.w [OpenFile::CLUSTER,a0],[Frame::PARENT_CLUSTER,a6]
    move.l a6,[a7]
    subq.l #-Frame::PARENT_CLUSTER,[a7]
    jsr [SwapWord]
    move.w [Frame::PARENT_CLUSTER,a6],[DirectoryEntry::CLUSTER,a5]
    clr.l [DirectoryEntry::BYTES,a5]
    adda.l #DirectoryEntry::SIZE,a5
    move.l a5,[a7]

    ; The entry of the directory that it is in, whose cluster is 0 for the root.
    move.l #DotDotEntry,-[a7]
    move.w #DirectoryEntry::TIME,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    move.b #SUBDIRECTORY,[DirectoryEntry::ATTRIBUTES,a5]
    move.w [CurrentTime],[DirectoryEntry::TIME,a5]
    move.w [CurrentDate],[DirectoryEntry::DATE,a5]
    movea.l [Frame::FILE,a6],a0
    movea.l [OpenFile::PARENT_FILE,a0],a0
    move.w [OpenFile::CLUSTER,a0],[Frame::PARENT_CLUSTER,a6]
    tst.w [Frame::PARENT_CLUSTER,a6]
    bge HasParentCluster
    clr.w [Frame::PARENT_CLUSTER,a6]
    HasParentCluster:
    move.l a6,[a7]
    subq.l #-Frame::PARENT_CLUSTER,[a7]
    jsr [SwapWord]
    move.w [Frame::PARENT_CLUSTER,a6],[DirectoryEntry::CLUSTER,a5]
    clr.l [DirectoryEntry::BYTES,a5]
    move.l [Frame::FILE,a6],[a7]
    move.l [Frame::NEW_FILE,a6],-[a7]
    move.w #OpenFile::MODE + 2,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    movea.l [Frame::FILE,a6],a0
    ori.w #1,[OpenFile::CHANGES,a0]
    move.w #6,[a7]
    move.l [Frame::FILE,a6],-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    move.l [Frame::FILE,a6],[a7]
    jsr [FreeRecord]
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[Handle::OWNER,a0]
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[a0]
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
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
    bsr OpenByName
    addq.l #4,a7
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
    move.l a6,-[a7]
    subq.l #-Frame::REST,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    movea.l d0,a4
    move.l a4,d0
    bne HasDirectory
    moveq #ERROR_NO_FILE,d0
    bra Return
    HasDirectory:
    clr.l [Frame::PLACE,a6]
    move.l a6,[a7]
    subq.l #-Frame::PLACE,[a7]
    move.w #FILE_ATTRIBUTES,-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a4,-[a7]
    bsr.w FindEntry
    adda.l #10,a7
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
    bsr.w MakeHandle
    addq.l #8,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fattrib`: reads or changes a file's attributes. Any bits can be given.
;; Out: d0 = the attributes, or an error
.proc GetOrSetAttributes
    .enum Frame
        LOCALS = -8
        PLACE = -8
        REST = -4
        PATH = 8
        CHANGES = $C
        ATTRIBUTES = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    clr.w [a7]
    move.l a6,-[a7]
    subq.l #-Frame::REST,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    movea.l d0,a4
    move.l a4,d0
    bne HasDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    HasDirectory:
    clr.l [Frame::PLACE,a6]
    move.l a6,[a7]
    subq.l #-Frame::PLACE,[a7]
    move.w #FILE_ATTRIBUTES,-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a4,-[a7]
    bsr.w FindEntry
    adda.l #10,a7
    movea.l d0,a3
    move.l a3,d0
    bne IsFound
    moveq #ERROR_NO_FILE,d0
    bra Return
    IsFound:
    subi.l #DirectoryEntry::SIZE - DirectoryEntry::ATTRIBUTES,[Frame::PLACE,a6]
    movea.l [Directory::FILE,a4],a5
    move.l [Frame::PLACE,a6],[a7]
    move.l a5,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    tst.w [Frame::CHANGES,a6]
    bne IsRead
    move.l a6,[a7]
    addi.l #Frame::ATTRIBUTES + 1,[a7]
    move.l #1,-[a7]
    move.l a5,-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    IsRead:
    tst.w [Frame::CHANGES,a6]
    beq Answer
    move.l a6,[a7]
    addi.l #Frame::ATTRIBUTES + 1,[a7]
    move.l #1,-[a7]
    move.l a5,-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    move.w #CLOSE_DIRECTORY,[a7]
    move.l a5,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    Answer:
    move.b [Frame::ATTRIBUTES + 1,a6],d0
    ext.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fdatime`: reads or changes an open file's time and date.
;;
;; There are faults. A bad handle isn't refused. When the time is changed, the caller's own words keep the disk's order
;; of bytes. And the record of the open file keeps the old time, which it gives the entry again when the file is
;; written.
;; Out: d0 = 0 or <ERROR_INTERNAL> after a change; after reading, nothing of use: its low word is the date
.proc GetOrSetTime
    .enum Frame
        TIME_AND_DATE = 8
        HANDLE = $C
        CHANGES = $E
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    move.w [Frame::HANDLE,a6],[a7]
    bsr.w GetOpenFile
    movea.l d0,a5
    movea.l [OpenFile::PARENT_FILE,a5],a4
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    tst.w [Frame::CHANGES,a6]
    bne Change
    move.l [Frame::TIME_AND_DATE,a6],[a7]
    move.l #TimeAndDate::SIZE,-[a7]
    move.l a4,-[a7]
    bsr.w ReadFile
    addq.l #8,a7

    ; To or from the disk's order of bytes.
    Change:
    move.l [Frame::TIME_AND_DATE,a6],[a7]
    jsr [SwapWord]
    move.l [Frame::TIME_AND_DATE,a6],[a7]
    addq.l #TimeAndDate::DATE,[a7]
    jsr [SwapWord]
    tst.w [Frame::CHANGES,a6]
    beq Return
    move.l [Frame::TIME_AND_DATE,a6],[a7]
    move.l #TimeAndDate::SIZE,-[a7]
    move.l a4,-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    move.w #CLOSE_DIRECTORY,[a7]
    move.l a4,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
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
    clr.w [a7]
    move.l a6,-[a7]
    subq.l #-Frame::REST,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasDirectory
    moveq #ERROR_NO_FILE,d0
    bra Return
    HasDirectory:
    clr.l [Frame::PLACE,a6]
    move.l a6,[a7]
    subq.l #-Frame::PLACE,[a7]
    move.w #FILE_ATTRIBUTES,-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a5,-[a7]
    bsr.w FindEntry
    adda.l #10,a7
    movea.l d0,a4
    move.l a4,d0
    bne IsFound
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
