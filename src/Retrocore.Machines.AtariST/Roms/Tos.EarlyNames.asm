; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S ENTRIES
;;
;; What removes a file's entry or a directory, renames a file, finds a disk's free room, and goes to a place in a file,
;; with the smaller tools of GEMDOS. Tos.Names.asm has the later versions'. Tos.asm describes the system as a whole.

;; Frees a file's clusters and erases its entry. The program's own open files on it are closed for that.
;; Out: d0 = 0, or <ERROR_NO_ACCESS> when another program has the file open
.proc RemoveEntry
    .enum Frame
        LOCALS = -4
        ERASED_MARK = -4
        CLUSTER = -2
        DIRECTORY = 8
        ENTRY = $C
        PLACE = $10
    .endenum
    ; D7: the next cluster.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    movea.l [Directory::FILES,a0],a4
    bra TestFile
    NextFile:
    move.l [OpenFile::ENTRY_PLACE,a4],d0
    cmp.l [Frame::PLACE,a6],d0
    bne StepFile
    ; Here the word for the cluster counts the handles.
    clr.w [Frame::CLUSTER,a6]
    bra TestHandle
    NextHandle:
    move.w [Frame::CLUSTER,a6],d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    cmpa.l [a0],a4
    bne StepHandle
    move.w [Frame::CLUSTER,a6],d0
    muls #Handle::SIZE,d0
    movea.l d0,a0
    movea.l #Handles,a1
    move.l [Handle::OWNER,a0,a1.l],d0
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
    addq.w #1,[Frame::CLUSTER,a6]
    TestHandle:
    cmpi.w #HANDLE_COUNT,[Frame::CLUSTER,a6]
    blt NextHandle
    StepFile:
    movea.l [a4],a4
    TestFile:
    move.l a4,d0
    bne NextFile
    movea.l [Frame::DIRECTORY,a6],a0

    ; Its clusters.
    movea.l [Directory::DISK,a0],a5
    movea.l [Frame::ENTRY,a6],a0
    move.w [DirectoryEntry::CLUSTER,a0],[Frame::CLUSTER,a6]
    move.l a6,[a7]
    subq.l #-Frame::CLUSTER,[a7]
    jsr [SwapWord]
    bra TestCluster
    NextCluster:
    move.l a5,[a7]
    move.w [Frame::CLUSTER,a6],-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    move.w d0,d7
    move.l a5,[a7]
    clr.w -[a7]
    move.w [Frame::CLUSTER,a6],-[a7]
    bsr.w SetNextCluster
    addq.l #4,a7
    move.w d7,[Frame::CLUSTER,a6]
    TestCluster:
    tst.w [Frame::CLUSTER,a6]
    beq Erase
    cmpi.w #LAST_CLUSTER,[Frame::CLUSTER,a6]
    bne NextCluster
    Erase:
    movea.l [Frame::DIRECTORY,a6],a0

    ; The entry.
    movea.l [Directory::FILE,a0],a4
    move.l [Frame::PLACE,a6],[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.b #ERASED,[Frame::ERASED_MARK,a6]
    move.l a6,[a7]
    subq.l #-Frame::ERASED_MARK,[a7]
    move.l #1,-[a7]
    move.l a4,-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    move.w #CLOSE_DIRECTORY,[a7]
    move.l a4,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Ddelete`: removes a directory, which must be empty.
;; Out: d0 = 0, or an error
.proc DeleteDirectory
    .enum Frame
        LOCALS = -$1C
        REST = -$1C
        PARENT_FILE = -$10
        FILE = -$C
        LINK = -8
        OTHER = -4
        PATH = 8
    .endenum
    ; D7: the entry's place.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    move.w #1,[a7]
    move.l a6,-[a7]
    addi.l #Frame::REST,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    HasDirectory:
    move.l [Directory::FILE,a5],[Frame::FILE,a6]
    bne HasFile
    move.l a5,[a7]
    bsr.w OpenDirectory
    move.l d0,[Frame::FILE,a6]
    bne HasFile
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    HasFile:
    ; Whether there is an entry after `.` and `..` that isn't erased.
    move.l #2 * DirectoryEntry::SIZE,[a7]
    move.l [Frame::FILE,a6],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    NextEntry:
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l [Frame::FILE,a6],-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    movea.l d0,a4
    move.l a4,d0
    beq TestIfEmpty
    cmpi.b #ERASED,[a4]
    beq NextEntry
    TestIfEmpty:
    move.l a4,d0
    beq IsEmpty
    tst.b [a4]
    beq IsEmpty
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    IsEmpty:
    ; Its place among the known directories.
    movea.l [Directory::PARENT,a5],a0
    adda.l #Directory::CHILD,a0
    move.l a0,[Frame::LINK,a6]
    move.l [a0],[Frame::OTHER,a6]
    bra TestOther
    NextOther:
    movea.l [Frame::OTHER,a6],a0
    adda.l #Directory::NEXT,a0
    move.l a0,[Frame::LINK,a6]
    move.l [a0],[Frame::OTHER,a6]
    TestOther:
    cmpa.l [Frame::OTHER,a6],a5
    bne NextOther
    cmpa.l [Frame::OTHER,a6],a5
    beq IsListed
    moveq #ERROR_INTERNAL,d0
    bra.w Return
    IsListed:
    tst.l [Directory::FILES,a5]
    beq HasNoFiles
    moveq #ERROR_INTERNAL,d0
    bra.w Return
    HasNoFiles:
    tst.l [Directory::CHILD,a5]
    beq HasNoChild
    moveq #ERROR_INTERNAL,d0
    bra Return
    HasNoChild:
    movea.l [Frame::LINK,a6],a0
    move.l [Directory::NEXT,a5],[a0]
    tst.l [Directory::FILE,a5]
    beq HasNoFile
    move.l [Directory::FILE,a5],[a7]
    jsr [FreeRecord]
    HasNoFile:
    move.l [Directory::PARENT,a5],[Frame::OTHER,a6]
    move.l a5,[a7]
    jsr [FreeRecord]
    movea.l [Frame::FILE,a6],a0
    move.l [OpenFile::ENTRY_PLACE,a0],d7
    move.l d7,[a7]
    movea.l [Frame::FILE,a6],a0
    move.l [OpenFile::PARENT_FILE,a0],d0
    move.l d0,[Frame::PARENT_FILE,a6]
    move.l d0,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l [Frame::PARENT_FILE,a6],-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    movea.l d0,a4
    move.l d7,[a7]
    move.l a4,-[a7]
    move.l [Frame::OTHER,a6],-[a7]
    bsr.w RemoveEntry
    addq.l #8,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Dfree`: how much of a disk is free.
;; Out: d0 = 0, or -1 when there is no such drive
.proc GetFreeSpace
    .enum Frame
        SPACE = 8
        DRIVE = $C
    .endenum
    ; D6: the count of the free clusters. D7: the drive, and then the cluster.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::SPACE,a6],a4

    ; Drive 0 is the current one, 1 is A.
    tst.w [Frame::DRIVE,a6]
    beq IsCurrent
    move.w [Frame::DRIVE,a6],d0
    subq.w #1,d0
    bra HasDrive
    IsCurrent:
    movea.l [CurrentProgram],a0
    move.b [BasePage::DRIVE,a0],d0
    ext.w d0
    HasDrive:
    move.w d0,[Frame::DRIVE,a6]
    move.w [Frame::DRIVE,a6],[a7]
    bsr.w UseDrive
    move.w d0,d7
    bge HasDisk
    moveq #-1,d0
    bra Return
    HasDisk:
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Disks,a0
    movea.l [a0],a5
    clr.w d6
    moveq #FIRST_FILE_CLUSTER,d7
    bra TestCluster
    NextCluster:
    move.l a5,[a7]
    move.w d7,-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    tst.w d0
    bne StepCluster
    addq.w #1,d6
    StepCluster:
    addq.w #1,d7
    TestCluster:
    cmp.w [Disk::CLUSTERS,a5],d7
    blt NextCluster
    movea.w d6,a0
    move.l a0,[a4]+
    movea.w [Disk::CLUSTERS,a5],a0
    move.l a0,[a4]+
    movea.w [Disk::SECTOR_BYTES,a5],a0
    move.l a0,[a4]+
    movea.w [Disk::CLUSTER_SECTORS,a5],a0
    move.l a0,[a4]+
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Frename`: gives a file another name, and possibly another directory of the drive. A directory can't
;; be renamed, as it can't be opened.
;; Out: d0 = 0, or an error
.proc RenameFile
    .enum Frame
        LOCALS = -$24
        NEW_DIRECTORY = -$24
        OLD_DIRECTORY = -$20
        ENTRY_ADDRESS = -$1C
        ATTRIBUTES = -$18
        NEW_HANDLE = -$16
        ENTRY = -$14
        NEW_REST = -8
        OLD_REST = -4
        UNUSED = 8
        OLD = $A
        NEW = $E
    .endenum
    ; D6: the old file's handle. D7: the answer.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]

    ; No file may have the new name. A directory, or a file that is only hidden or a system's, isn't noticed.
    clr.l [a7]
    clr.w -[a7]
    move.l [Frame::NEW,a6],-[a7]
    bsr.w FindFile
    addq.l #6,a7
    tst.l d0
    bne IsFreeName
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return
    IsFreeName:
    clr.w [a7]
    move.l a6,-[a7]
    subq.l #-Frame::OLD_REST,[a7]
    move.l [Frame::OLD,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    move.l d0,[Frame::OLD_DIRECTORY,a6]
    bne HasOldDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    HasOldDirectory:
    clr.w [a7]
    move.l a6,-[a7]
    subq.l #-Frame::NEW_REST,[a7]
    move.l [Frame::NEW,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    move.l d0,[Frame::NEW_DIRECTORY,a6]
    bne HasDirectories
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    HasDirectories:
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

    ; Opening the file finds its entry.
    IsSameDrive:
    move.w #2,[a7]
    move.l [Frame::OLD,a6],-[a7]
    bsr.w Open
    addq.l #4,a7
    move.l d0,d6
    bge IsOpen
    move.l d6,d0
    bra.w Return
    IsOpen:
    move.l d6,d0
    move.w d0,[a7]
    bsr.w GetOpenFile
    movea.l d0,a5
    movea.l [OpenFile::PARENT_FILE,a5],a4
    move.b #ERASED,[Frame::ENTRY,a6]
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l [Frame::OLD_DIRECTORY,a6],d0
    cmp.l [Frame::NEW_DIRECTORY,a6],d0
    beq.w IsSameDirectory

    ; Another directory: the old entry is erased, and a new file gets its time, date, first cluster and size. A fault:
    ; when the new file can't be made, which isn't tested, the old entry is gone already.
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l a4,-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.l d0,[Frame::ENTRY_ADDRESS,a6]
    movea.l [Frame::ENTRY_ADDRESS,a6],a0
    move.b [DirectoryEntry::ATTRIBUTES,a0],d0
    ext.w d0
    move.w d0,[Frame::ATTRIBUTES,a6]
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::ENTRY,[a7]
    move.l #1,-[a7]
    move.l a4,-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    move.l [OpenFile::ENTRY_PLACE,a5],[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::ENTRY,[a7]
    move.l #DETAILS_BYTES,-[a7]
    move.l a4,-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    move.w [Frame::ATTRIBUTES,a6],[a7]
    move.l [Frame::NEW,a6],-[a7]
    bsr.w CreateAndOpen
    addq.l #4,a7
    move.w d0,[Frame::NEW_HANDLE,a6]
    move.w [Frame::NEW_HANDLE,a6],[a7]
    bsr.w GetOpenFile
    movea.l d0,a3
    move.l [OpenFile::ENTRY_PLACE,a3],[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    move.l [OpenFile::PARENT_FILE,a3],-[a7]
    bsr.w GoToPlace
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::ENTRY,[a7]
    move.l #DETAILS_BYTES,-[a7]
    move.l [OpenFile::PARENT_FILE,a3],-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    andi.w #$FFFE,[OpenFile::CHANGES,a3]
    move.w [Frame::NEW_HANDLE,a6],[a7]
    bsr.w CloseHandle
    move.w #CLOSE_DIRECTORY,[a7]
    move.l [OpenFile::PARENT_FILE,a3],-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    bra Close

    ; The same directory: the entry gets the new name.
    IsSameDirectory:
    move.l a6,[a7]
    addi.l #Frame::ENTRY,[a7]
    move.l [Frame::NEW_REST,a6],-[a7]
    bsr.w PackName
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::ENTRY,[a7]
    move.l #PACKED_NAME_BYTES,-[a7]
    move.l a4,-[a7]
    bsr.w WriteFile
    addq.l #8,a7
    Close:
    move.l d6,d0
    move.w d0,[a7]
    bsr.w CloseHandle
    move.l d0,d7
    bge IsClosed
    move.l d7,d0
    bra Return
    IsClosed:
    move.w #CLOSE_DIRECTORY,[a7]
    move.l a4,-[a7]
    bsr.w CloseFile
    addq.l #4,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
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
    bsr.w GetOpenFile
    movea.l d0,a5
    move.l a5,d0
    bne IsFile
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
        LOCALS = -6
        IS_AT_EDGE = -6
        KNOWN_CLUSTERS = -2
        FILE = 8
        PLACE = $C
    .endenum
    ; D5: the count. D6: the cluster. D7: how many clusters to go.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    movea.l [Frame::FILE,a6],a4
    move.l [OpenFile::BYTES,a4],d0
    cmp.l [Frame::PLACE,a6],d0
    bge IsInside
    moveq #ERROR_BAD_PLACE,d0
    bra.w Return
    IsInside:
    tst.l [Frame::PLACE,a6]
    bge IsPlace
    moveq #ERROR_BAD_PLACE,d0
    bra.w Return
    IsPlace:
    movea.l [OpenFile::DISK,a4],a5
    tst.l [Frame::PLACE,a6]
    bne IsNotStart
    clr.w d6
    clr.w [OpenFile::PLACE_BYTE,a4]
    bra.w Set
    IsNotStart:
    tst.w [OpenFile::PLACE_BYTE,a4]
    beq IsNoEdge
    move.w [OpenFile::PLACE_BYTE,a4],d0
    cmp.w [Disk::CLUSTER_BYTES,a5],d0
    beq IsNoEdge
    clr.w d0
    bra HasEdge
    IsNoEdge:
    moveq #1,d0
    HasEdge:
    move.w d0,[Frame::IS_AT_EDGE,a6]
    move.w [Disk::CLUSTER_SHIFT,a5],[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.l a4,-[a7]
    addi.l #OpenFile::PLACE_BYTE,[a7]
    bsr.w SplitPlace
    addq.l #8,a7
    move.w d0,d7
    tst.w [OpenFile::PLACE_CLUSTER,a4]
    beq FromTheStart
    move.l [OpenFile::PLACE,a4],d0
    cmp.l [Frame::PLACE,a6],d0
    bgt FromTheStart
    move.l [OpenFile::PLACE,a4],d0
    move.w [Disk::CLUSTER_SHIFT,a5],d1
    asr.l d1,d0
    move.w d0,[Frame::KNOWN_CLUSTERS,a6]
    sub.w [Frame::KNOWN_CLUSTERS,a6],d7
    add.w [Frame::IS_AT_EDGE,a6],d7
    move.w [OpenFile::PLACE_CLUSTER,a4],d6
    bra HasCluster
    FromTheStart:
    move.w [OpenFile::CLUSTER,a4],d6
    HasCluster:
    moveq #1,d5
    bra TestCount
    NextCluster:
    move.l a5,[a7]
    move.w d6,-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    move.w d0,d6
    cmp.w #LAST_CLUSTER,d6
    bne CountCluster
    moveq #-1,d0
    bra Return
    CountCluster:
    addq.w #1,d5
    TestCount:
    cmp.w d7,d5
    blt NextCluster
    tst.w [OpenFile::PLACE_BYTE,a4]
    beq Set
    tst.w d7
    beq Set
    move.l a5,[a7]
    move.w d6,-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    move.w d0,d6
    Set:
    move.w d6,[OpenFile::PLACE_CLUSTER,a4]
    move.l a5,[a7]
    move.w d6,-[a7]
    bsr.w GetClusterStart
    addq.l #2,a7
    move.w d0,[OpenFile::PLACE_SECTOR,a4]
    move.l [Frame::PLACE,a6],[OpenFile::PLACE,a4]
    move.l [Frame::PLACE,a6],d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a4-a5
    unlk a6
    rts
.endproc

;; Divides a place by a power of 2, with the remainder: into a cluster and the byte in it, or a sector and the byte.
;; In: a7 = the stack, with the return address, the address for the remainder, a word, the place, a long, and the
;;   logarithm of the divisor, a word
;; Out: d0 = the quotient
;; Uses: d1, a0-a1
.proc SplitPlace
    .enum Frame
        REMAINDER = 8
        PLACE = $C
        SHIFT = $10
    .endenum
    link a6,#-4
    movea.w [Frame::SHIFT,a6],a0
    adda.l a0,a0
    movea.l #BitMasks,a1
    move.w [0,a0,a1.l],d0
    ext.l d0
    and.l [Frame::PLACE,a6],d0
    movea.l [Frame::REMAINDER,a6],a1
    move.w d0,[a1]
    move.l [Frame::PLACE,a6],d0
    move.w [Frame::SHIFT,a6],d1
    asr.l d1,d0
    unlk a6
    rts
.endproc

;; Sees whether a path's name is `.` or `..`.
;; Out: d0 = -1 for `.`, -2 for `..`, 1 when the text is at its end, or else 0
.proc CountDots
    .enum Frame
        NAME = 8
        END = $C
    .endenum
    ; D7: the dots.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    tst.b [a5]
    bne HasName
    moveq #1,d0
    bra Return
    HasName:
    clr.w d7
    bra StepCharacter
    NextCharacter:
    cmpi.b #'.',[a5]+
    bne IsName
    move.b [a5],d0
    ext.w d0
    cmp.b [Frame::END + 1,a6],d0
    bne StepCharacter
    move.w d7,d0
    bra Return
    StepCharacter:
    subq.w #1,d7
    move.w d7,d0
    cmp.w #-3,d0
    bgt NextCharacter
    IsName:
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; Compares bytes.
;; Out: d0 = 1 when all are equal, or else 0
.proc AreBytesEqual
    .enum Frame
        COUNT = 8
        FIRST = $A
        SECOND = $E
    .endenum
    link a6,#-4
    bra TestByte
    NextByte:
    movea.l [Frame::FIRST,a6],a0
    move.b [a0],d0
    ext.w d0
    movea.l [Frame::SECOND,a6],a1
    move.b [a1],d1
    ext.w d1
    cmp.w d1,d0
    move sr,d0
    addq.l #1,[Frame::SECOND,a6]
    addq.l #1,[Frame::FIRST,a6]
    move d0,ccr
    beq TestByte
    clr.w d0
    bra Return
    TestByte:
    move.w [Frame::COUNT,a6],d0
    subq.w #1,[Frame::COUNT,a6]
    tst.w d0
    bne NextByte
    moveq #1,d0
    Return:
    unlk a6
    rts
.endproc

;; Takes words from the memory that GEMDOS has for its own records. They are never given back: <FreeRecord> keeps them
;; in its lists.
;; In: a7 = the stack, with the return address and the number of words
;; Out: d0 = their address, or 0 when there are too few left
.proc TakeOwnWords
    .enum Frame
        WORDS = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w [Frame::WORDS,a6],d0
    cmp.w [OwnMemoryLeft],d0
    ble IsEnough
    clr.l d0
    bra Return
    IsEnough:
    move.w [Frame::WORDS,a6],d0
    sub.w d0,[OwnMemoryLeft]
    move.w [OwnMemoryNext],d0
    asl.w #1,d0
    ext.l d0
    movea.l d0,a5
    adda.l #OwnMemory,a5
    move.w [Frame::WORDS,a6],d0
    add.w d0,[OwnMemoryNext]
    move.l a5,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Gives a cleared record: one of the same size that was freed, or a new one. The word before it has its size for
;; <FreeRecord>.
;; In: a7 = the stack, with the return address and the size in pieces of 16 bytes, a word
;; Out: d0 = the record's address, or 0
;; Uses: a0-a1
.proc TakeRecord
    .enum Frame
        LOCALS = -$12
        LIST = -$E
        WORD = -$A
        RECORD = -6
        WORDS = -2
        SIZE = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::SIZE,a6],d0
    asl.w #3,d0
    move.w d0,[Frame::WORDS,a6]
    movea.w [Frame::SIZE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #OwnMemoryRoot,a0
    move.l a0,[Frame::LIST,a6]
    tst.l [a0]
    beq TakeNew
    movea.l [Frame::LIST,a6],a0
    move.l [a0],[Frame::RECORD,a6]
    movea.l [Frame::LIST,a6],a0
    movea.l [Frame::RECORD,a6],a1
    move.l [a1],[a0]
    bra HasRecord
    TakeNew:
    move.w [Frame::WORDS,a6],[a7]
    addq.w #1,[a7]
    bsr.w TakeOwnWords
    move.l d0,[Frame::RECORD,a6]
    beq HasRecord
    movea.l [Frame::RECORD,a6],a0
    move.w [Frame::SIZE,a6],[a0]
    addq.l #2,[Frame::RECORD,a6]
    HasRecord:
    ; Here the size counts the words.
    move.l [Frame::RECORD,a6],[Frame::WORD,a6]
    beq Answer
    clr.w [Frame::SIZE,a6]
    bra TestWord
    ClearWord:
    movea.l [Frame::WORD,a6],a0
    clr.w [a0]
    addq.l #2,[Frame::WORD,a6]
    addq.w #1,[Frame::SIZE,a6]
    TestWord:
    move.w [Frame::SIZE,a6],d0
    cmp.w [Frame::WORDS,a6],d0
    blt ClearWord
    Answer:
    move.l [Frame::RECORD,a6],d0
    unlk a6
    rts
.endproc

;; Frees a record: puts it first in the list of the free ones of its size, which the word before it has. One that is
;; free already isn't noticed.
.proc FreeRecord
    .enum Frame
        RECORD = 8
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [Frame::RECORD,a6],a0
    move.w [-2,a0],d7
    movea.l [Frame::RECORD,a6],a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #OwnMemoryRoot,a1
    move.l [a1],[a0]
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #OwnMemoryRoot,a0
    move.l [Frame::RECORD,a6],[a0]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc
