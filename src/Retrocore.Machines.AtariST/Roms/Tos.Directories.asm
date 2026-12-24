; retrocore: style=strict
;; TOS: GEMDOS'S DIRECTORIES
;;
;; The records of directories (<Directory>), the way from a path to a directory, and the calls that work on directories.
;; Tos.asm describes the system as a whole.

;; Sees that a drive's disk has been read, and that the program has a current directory on it.
;; Out: d0 = the drive, or an error
.proc UseDrive
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        DRIVE = 8
    .endenum
    ; D5: the index. D6: the bit. D7: the drive.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::DRIVE,a6],d7
    moveq #1,d6
    move.w d7,d0
    asl.w d0,d6

    ; A new drive.
    move.w d6,d0
    and.w [UsedDrives],d0
    bne HasDisk
    move.w d7,[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasParameters
    moveq #-1,d0
    bra.w Return
    HasParameters:
    move.w d7,[a7]
    move.l a5,-[a7]
    bsr.w AddDisk
    addq.l #4,a7
    tst.l d0
    beq IsAdded
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    IsAdded:
    or.w d6,[UsedDrives]

    ; The root directory, for a program without another.
    HasDisk:
    movea.l [CurrentProgram],a0
    tst.b [BasePage::DIRECTORIES,a0,d7.w]
    beq SetIndex
    movea.l [CurrentProgram],a0
    move.b [BasePage::DIRECTORIES,a0,d7.w],d0
    ext.w d0
    movea.w d0,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Directories,a1
    tst.l [0,a0,a1.l]
    bne HasDirectory
    SetIndex:
    moveq #1,d5
    bra TestEntry
    NextEntry:
    movea.l #DirectoryUses,a0
    tst.b [0,a0,d5.w]
    beq IsFree
    addq.w #1,d5
    TestEntry:
    cmp.w #DIRECTORY_COUNT,d5
    blt NextEntry
    moveq #-1,d0
    bra Return
    IsFree:
    movea.l #DirectoryUses,a0
    move.b [0,a0,d5.w],d0
    ext.w d0
    movea.w d5,a1
    adda.l #DirectoryUses,a1
    addq.b #1,[a1]
    movea.w d5,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #Disks,a1
    movea.l [a1],a1
    move.l [$26,a1],[a0]
    move.w d5,d0
    movea.w d7,a1
    adda.l [CurrentProgram],a1
    move.b d0,[$40,a1]
    HasDirectory:
    move.w d7,d0
    ext.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a5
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
    ; D4: the clusters. D5: the free. D6: the cluster. D7: the drive.
    link a6,#0
    movem.l d3-d7/a4-a5,-[a7]
    move.w [Frame::DRIVE,a6],d7

    ; Drive 0 is the current one, 1 is A.
    movea.l [Frame::SPACE,a6],a5
    tst.w d7
    beq IsCurrent
    move.w d7,d0
    subq.w #1,d0
    bra HasDrive
    IsCurrent:
    movea.l [CurrentProgram],a0
    move.b [BasePage::DRIVE,a0],d0
    ext.w d0
    HasDrive:
    move.w d0,d7
    move.w d7,[a7]
    bsr.w UseDrive
    move.w d0,d6
    bge HasDisk
    moveq #-1,d0
    bra.w Return
    HasDisk:
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Disks,a0
    movea.l [a0],a4

    ; The free clusters.
    clr.w d5
    move.w #1,[TableSectorIsOld]
    move.w [Disk::CLUSTERS,a4],d4
    tst.w [Disk::HAS_WORDS,a4]
    beq Has12Bits
    move.w #1,[a7]
    move.w d4,-[a7]
    move.l a4,-[a7]
    bsr.w SearchWordTable
    addq.l #6,a7
    move.w d0,d5
    bra IsCounted
    Has12Bits:
    moveq #FIRST_FILE_CLUSTER,d6
    bra TestCluster
    NextCluster:
    move.l a4,[a7]
    move.w d6,-[a7]
    bsr.w GetNextCluster
    addq.l #2,a7
    tst.w d0
    bne StepCluster
    addq.w #1,d5
    StepCluster:
    addq.w #1,d6
    TestCluster:
    cmp.w d4,d6
    blt NextCluster
    IsCounted:
    move.w #1,[TableSectorIsOld]
    movea.w d5,a0
    move.l a0,[a5]+
    movea.w [Disk::CLUSTERS,a4],a0
    move.l a0,[a5]+
    movea.w [Disk::SECTOR_BYTES,a4],a0
    move.l a0,[a5]+
    movea.w [Disk::CLUSTER_SECTORS,a4],a0
    move.l a0,[a5]+
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d4-d7/a4-a5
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

;; Makes the record of a directory from its entry, unless there is one.
;; Out: d0 = the address of the record
.proc KnowDirectory
    .enum Frame
        LOCALS = -6
        CLUSTER = -6
        PARENT_FILE = -4
        PARENT = 8
        ENTRY = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PARENT,a6],a5
    movea.l [Frame::ENTRY,a6],a4
    move.w [DirectoryEntry::CLUSTER,a4],[Frame::CLUSTER,a6]
    move.l a6,[a7]
    subq.l #-Frame::CLUSTER,[a7]
    jsr [SwapWord]
    movea.l [Directory::CHILD,a5],a3
    bra TestChild
    NextChild:
    move.l a3,[a7]
    move.l a4,-[a7]
    jsr [AreNamesEqual]
    addq.l #4,a7
    tst.w d0
    beq StepChild
    move.l a3,d0
    bra.w Return
    StepChild:
    movea.l [Directory::NEXT,a3],a3
    TestChild:
    move.l a3,d0
    bne NextChild

    ; A new record. The parent counts as used, so that it can't be taken for it.
    move.l [Directory::FILE,a5],[Frame::PARENT_FILE,a6]
    move.b [CallCount],[RecordGroup::LAST_USE - RecordGroup::RECORDS,a5]
    jsr [TakeRecord]
    movea.l d0,a3
    tst.l [Directory::CHILD,a5]
    beq IsFirst
    move.l [Directory::CHILD,a5],[Directory::NEXT,a3]
    IsFirst:
    move.l a3,[Directory::CHILD,a5]
    clr.l [Directory::FILE,a3]
    move.l a5,[Directory::PARENT,a3]
    move.w [DirectoryEntry::CLUSTER,a4],[Directory::CLUSTER,a3]
    move.l a3,[a7]
    addi.l #Directory::CLUSTER,[a7]
    jsr [SwapWord]
    move.l [Directory::DISK,a5],[Directory::DISK,a3]
    move.l [Frame::PARENT_FILE,a6],[Directory::PARENT_FILE,a3]
    movea.l [Frame::PARENT_FILE,a6],a0
    move.l [OpenFile::PLACE,a0],d0
    add.l #-DirectoryEntry::SIZE,d0
    move.l d0,[Directory::ENTRY_PLACE,a3]
    clr.b [Directory::IS_BUSY,a3]
    move.w [DirectoryEntry::TIME,a4],[Directory::TIME,a3]
    move.w [DirectoryEntry::DATE,a4],[Directory::DATE,a3]
    move.l a3,[a7]
    move.l a4,-[a7]
    move.w #PACKED_NAME_BYTES,-[a7]
    jsr [MoveBytes]
    addq.l #6,a7
    move.l a3,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; Looks for a name in a directory, from an entry on. With the long -1 at `Frame::PLACE` it is a directory that is
;; looked for, from the first entry on, and its record is made if it is there.
;; Out: d0 = the address of the entry, or of the directory's record, or 0. The place after the entry is where
;;   `Frame::PLACE` says, unless -1 is there.
.proc FindEntry
    .enum Frame
        LOCALS = -$14
        PATTERN = -$14
        WANTED = -9
        START = -8
        FOUND = -4
        DIRECTORY = 8
        NAME = $C
        ATTRIBUTES = $10
        PLACE = $12
    .endenum
    ; D7: whether it is found.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a5
    clr.l [Frame::FOUND,a6]
    move.b [CallCount],[RecordGroup::LAST_USE - RecordGroup::RECORDS,a5]
    clr.w d7
    pea [Frame::PATTERN,a6]
    move.l [Frame::NAME,a6],-[a7]
    jsr [PackName]
    addq.l #8,a7
    move.w [Frame::ATTRIBUTES,a6],d0
    move.b d0,[Frame::WANTED,a6]
    movea.l [Directory::FILE,a5],a4
    move.l a4,d0
    bne HasFile
    move.l a5,[a7]
    jsr [OpenDirectory]
    movea.l d0,a4
    move.l a4,[Directory::FILE,a5]
    HasFile:
    movea.l [Frame::PLACE,a6],a0
    move.l [a0],d0
    move.l d0,[Frame::START,a6]
    cmp.l #-1,d0
    bne HasStart
    clr.l [Frame::START,a6]
    HasStart:
    move.l [Frame::START,a6],[a7]
    move.l a4,-[a7]
    jsr [GoToPlace]
    addq.l #4,a7
    bra ReadEntry
    NextEntry:
    move.l a3,[a7]
    pea [Frame::PATTERN,a6]
    jsr [MatchesPattern]
    addq.l #4,a7
    move.w d0,d7
    beq ReadEntry

    ; An entry of a directory, when one is looked for.
    movea.l [Frame::PLACE,a6],a0
    cmpi.l #-1,[a0]
    bne EndSearch
    cmpi.b #'.',[a3]
    beq EndSearch
    btst #SUBDIRECTORY_BIT,[DirectoryEntry::ATTRIBUTES,a3]
    beq EndSearch
    cmpi.b #ERASED,[a3]
    beq EndSearch
    move.l a3,[a7]
    move.l a5,-[a7]
    bsr.w KnowDirectory
    addq.l #4,a7
    move.l d0,[Frame::FOUND,a6]
    bne EndSearch
    clr.l d0
    bra.w Return
    EndSearch:
    bra Done
    ReadEntry:
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l a4,-[a7]
    jsr [ReadFile]
    addq.l #8,a7
    movea.l d0,a3
    move.l a3,d0
    beq Done
    tst.b [a3]
    bne NextEntry

    ; The end of the directory, or the entry.
    Done:
    movea.l [Frame::PLACE,a6],a0
    cmpi.l #-1,[a0]
    beq TestFound
    movea.l [Frame::PLACE,a6],a0
    move.l [OpenFile::PLACE,a4],[a0]
    TestFound:
    tst.w d7
    bne IsMatch
    move.l a3,d0
    beq HasNone

    ; The end is a place for a new entry.
    movea.l [Frame::NAME,a6],a0
    cmpi.b #ERASED,[a0]
    bne HasNone
    move.l a3,d0
    bra Return
    HasNone:
    clr.l d0
    bra Return
    IsMatch:
    movea.l [Frame::PLACE,a6],a0
    cmpi.l #-1,[a0]
    bne IsFile

    ; A directory: its file goes back to its entry.
    move.l [OpenFile::PLACE,a4],[a7]
    addi.l #-DirectoryEntry::SIZE,[a7]
    move.l a4,-[a7]
    jsr [GoToPlace]
    addq.l #4,a7
    move.l [Frame::FOUND,a6],d0
    bra Return
    IsFile:
    move.l a3,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; Finds the directory that a path starts from: a drive before it, and the root for a backslash or else the current
;; directory.
;; Out: d0 = the address of the directory, or 0 for a bad drive. The long that `Frame::PATH` points to, the path's
;;   address, goes on to its rest, but not for a bad drive.
.proc GetPathStart
    .enum Frame
        PATH = 8
    .endenum
    ; D7: the drive.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::PATH,a6],a0
    movea.l [a0],a5
    cmpi.b #':',[1,a5]
    bne IsCurrentDrive
    move.b [a5],d0
    ext.w d0
    move.w d0,[a7]
    jsr [MakeCapital]
    move.w d0,d7
    add.w #-'A',d7
    addq.l #2,a5
    bra HasDrive
    IsCurrentDrive:
    movea.l [CurrentProgram],a0
    move.b [BasePage::DRIVE,a0],d0
    ext.w d0
    move.w d0,d7
    HasDrive:
    move.w d7,[a7]
    jsr [UseDrive]
    tst.l d0
    bge HasDisk
    clr.l d0
    bra Return
    HasDisk:
    cmpi.b #BACKSLASH,[a5]
    bne IsRelative
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    movea.l [0,a0,a1.l],a0
    movea.l [$26,a0],a4
    addq.l #1,a5
    bra HasDirectory
    IsRelative:
    movea.l [CurrentProgram],a0
    move.b [BasePage::DIRECTORIES,a0,d7.w],d0
    ext.w d0
    movea.w d0,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    movea.l [a0],a4
    HasDirectory:
    movea.l [Frame::PATH,a6],a0
    move.l a5,[a0]
    move.b [CallCount],[RecordGroup::LAST_USE - RecordGroup::RECORDS,a4]
    move.l a4,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Goes along a path, from directory to directory.
;; Out: d0 = the address of the last directory, or 0. `Frame::REST` gets the address of what is left of the path,
;;   without `Frame::TO_END` the file's name; but nothing for a bad drive or a pattern among the directories.
.proc FindDirectory
    .enum Frame
        LOCALS = -$14
        NAME = -$14
        NAME_END = -9
        CHILD = -8
        NEXT = -4
        PATH = 8
        REST = $C
        TO_END = $10
    .endenum
    ; D7: the length.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    move.l [Frame::PATH,a6],[Frame::NEXT,a6]
    move.l a6,[a7]
    subq.l #-Frame::NEXT,[a7]
    bsr.w GetPathStart
    movea.l d0,a5
    move.l a5,d0
    bne NextName
    move.l a5,d0
    bra.w Return
    NextName:
    move.w [Frame::TO_END,a6],[a7]
    pea [Frame::NAME,a6]
    move.l [Frame::NEXT,a6],-[a7]
    jsr [ReadPathName]
    addq.l #8,a7
    move.w d0,d7
    beq.w Done

    ; `..` is the directory's parent, and `.` the directory itself.
    tst.w d7
    bge IsName
    cmp.w #$FFFE,d7
    bne IsDots
    movea.l [Directory::PARENT,a5],a5
    IsDots:
    move.w d7,d0
    neg.w d0
    move.w d0,d7
    bra.w StepName

    ; A pattern is no directory's name.
    IsName:
    lea [Frame::NAME_END,a6],a3
    bra TestCharacter
    NextCharacter:
    cmpi.b #'?',-[a3]
    bne TestCharacter
    clr.l d0
    bra.w Return
    TestCharacter:
    move.l a6,d0
    add.l #Frame::NAME,d0
    cmpa.l d0,a3
    bhi NextCharacter

    ; The directories known in it, and then those on the disk.
    move.l [Directory::CHILD,a5],[Frame::CHILD,a6]
    bne HasChild
    move.l #FromTheStart,[a7]
    move.w #SUBDIRECTORY,-[a7]
    move.l [Frame::NEXT,a6],-[a7]
    move.l a5,-[a7]
    bsr.w FindEntry
    adda.w #$A,a7
    move.l d0,[Frame::CHILD,a6]
    HasChild:
    movea.l a5,a4
    movea.l [Frame::CHILD,a6],a5
    move.l a5,d0
    beq Done
    bra TestName
    TestNext:
    move.l [Directory::NEXT,a5],[Frame::CHILD,a6]
    bne HasNext
    suba.l a5,a5
    move.l a4,d0
    beq IsMissing
    move.l #FromTheStart,[a7]
    move.w #SUBDIRECTORY,-[a7]
    move.l [Frame::NEXT,a6],-[a7]
    move.l a4,-[a7]
    bsr.w FindEntry
    adda.w #$A,a7
    movea.l d0,a5
    IsMissing:
    bra TestName
    HasNext:
    movea.l [Frame::CHILD,a6],a5
    TestName:
    move.l a5,d0
    beq StepName
    move.l a5,[a7]
    pea [Frame::NAME,a6]
    jsr [AreNamesEqual]
    addq.l #4,a7
    tst.w d0
    beq TestNext

    ; On to the next name, after the backslash.
    StepName:
    movea.w d7,a0
    adda.l [Frame::NEXT,a6],a0
    move.l a0,[Frame::NEXT,a6]
    tst.b [a0]
    beq IsLast
    addq.l #1,[Frame::NEXT,a6]
    bra TestDirectory
    IsLast:
    bra Done
    TestDirectory:
    move.l a5,d0
    beq Done
    tst.w d7
    bne.w NextName
    Done:
    movea.l [Frame::REST,a6],a0
    move.l [Frame::NEXT,a6],[a0]
    move.l a5,d0
    beq GetAnswer
    move.b [CallCount],[RecordGroup::LAST_USE - RecordGroup::RECORDS,a5]
    GetAnswer:
    move.l a5,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Dsetpath`: changes the program's current directory on a drive. A fault: a drive in the path is taken
;; off before the directory is looked for, which so happens on the current drive, but is then the named drive's.
;; Out: d0 = 0, or an error
.proc SetDirectory
    .enum Frame
        LOCALS = -4
        REST = -4
        PATH = 8
    .endenum
    ; D4: the old index. D5: the drive. D6: the index. D7: the directory.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]
    movea.l [Frame::PATH,a6],a0
    cmpi.b #':',[1,a0]
    bne IsCurrentDrive
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    jsr [MakeCapital]
    move.w d0,d5
    add.w #-'A',d5
    addq.l #2,[Frame::PATH,a6]
    bra HasDrive
    IsCurrentDrive:
    movea.l [CurrentProgram],a0
    move.b [BasePage::DRIVE,a0],d0
    ext.w d0
    move.w d0,d5
    HasDrive:
    move.w #1,[a7]
    pea [Frame::REST,a6]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    move.l d0,d7
    bne HasDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return

    ; Another program may have the directory already.
    HasDirectory:
    movea.l [CurrentProgram],a0
    move.b [BasePage::DIRECTORIES,a0,d5.w],d0
    ext.w d0
    move.w d0,d4
    moveq #1,d6
    bra TestEntry
    NextEntry:
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    cmp.l [a0],d7
    bne StepEntry
    bra HasEntry
    StepEntry:
    addq.w #1,d6
    TestEntry:
    cmp.w #DIRECTORY_COUNT,d6
    blt NextEntry

    ; A free entry.
    moveq #1,d6
    bra TestFree
    NextFree:
    movea.l #DirectoryUses,a0
    tst.b [0,a0,d6.w]
    bne StepFree
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    move.l d7,[a0]
    bra HasEntry
    StepFree:
    addq.w #1,d6
    TestFree:
    cmp.w #DIRECTORY_COUNT,d6
    blt NextFree
    moveq #ERROR_NO_PATH,d0
    bra Return
    HasEntry:
    tst.w d4
    beq HadNone
    movea.l #DirectoryUses,a0
    tst.b [0,a0,d4.w]
    beq HadNone
    movea.w d4,a0
    adda.l #DirectoryUses,a0
    subq.b #1,[a0]
    HadNone:
    movea.l #DirectoryUses,a0
    move.b [0,a0,d6.w],d0
    ext.w d0
    movea.w d6,a1
    adda.l #DirectoryUses,a1
    addq.b #1,[a1]
    move.w d6,d0
    movea.w d5,a1
    adda.l [CurrentProgram],a1
    move.b d0,[$40,a1]
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d4-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Dgetpath`: writes the program's current directory on a drive as text.
;; Out: d0 = 0, or an error
.proc GetDirectory
    .enum Frame
        PATH = 8
        DRIVE = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]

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
    jsr [UseDrive]
    tst.l d0
    bge HasDisk
    movea.l [Frame::PATH,a6],a0
    clr.b [a0]
    moveq #ERROR_NO_DRIVE,d0
    bra Return
    HasDisk:
    movea.w [Frame::DRIVE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [$40,a0,a1.l],d0
    ext.w d0
    movea.w d0,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    movea.l [a0],a5
    move.l [Frame::PATH,a6],[a7]
    move.l a5,-[a7]
    jsr [WritePath]

    ; Without the last backslash.
    addq.l #4,a7
    move.l d0,[Frame::PATH,a6]
    subq.l #1,[Frame::PATH,a6]
    movea.l [Frame::PATH,a6],a0
    clr.b [a0]
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Copies an entry's attributes, time, date, size and name for `Fsfirst` and `Fsnext`.
;; In: a7 = the stack, with the return address, the entry and the <FileMatch> to fill in, whose words get the
;;   processor's order of bytes
.proc FillMatch
    .enum Frame
        ENTRY = 8
        MATCH = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::MATCH,a6],a4
    movea.l [Frame::ENTRY,a6],a5
    move.b [DirectoryEntry::ATTRIBUTES,a5],[FileMatch::ATTRIBUTES,a4]
    move.w [DirectoryEntry::TIME,a5],[FileMatch::TIME,a4]
    move.w [DirectoryEntry::DATE,a5],[FileMatch::DATE,a4]
    move.l a4,[a7]
    addi.l #FileMatch::TIME,[a7]
    jsr [SwapWord]
    move.l a4,[a7]
    addi.l #FileMatch::DATE,[a7]
    jsr [SwapWord]
    move.l [DirectoryEntry::BYTES,a5],[FileMatch::BYTES,a4]
    move.l a4,[a7]
    addi.l #FileMatch::BYTES,[a7]
    jsr [SwapLong]
    pea [FileMatch::NAME,a4]
    move.l a5,-[a7]
    jsr [UnpackName]
    addq.l #8,a7
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; Clears the cluster that a directory has just got.
;; Out: d0 = the address of its first sector's bytes
.proc ClearCluster
    .enum Frame
        LOCALS = -$A
        DISK = -$A
        ADDRESS = -6
        SECTOR_BYTES = -2
        DIRECTORY = 8
    .endenum
    ; D6: the sector. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a5
    movea.l [Directory::FILE,a5],a4
    movea.l [OpenFile::DISK,a4],a0
    move.l a0,[Frame::DISK,a6]
    move.w [Disk::SECTOR_BYTES,a0],[Frame::SECTOR_BYTES,a6]
    moveq #1,d6
    bra TestSector
    NextSector:
    move.w #1,[a7]
    move.l [Directory::DISK,a5],-[a7]
    move.w d6,-[a7]
    move.w [OpenFile::PLACE_SECTOR,a4],d0
    add.w d0,[a7]
    jsr [GetSector]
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

    ; The first sector last, so that it is the buffer used last.
    move.w #1,[a7]
    move.l [Directory::DISK,a5],-[a7]
    move.w [OpenFile::PLACE_SECTOR,a4],-[a7]
    jsr [GetSector]
    addq.l #6,a7
    move.l d0,[Frame::ADDRESS,a6]
    movea.l d0,a3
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
    move.l a3,d0
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Dcreate`: makes a directory, with the entries `.` and `..`.
;; Out: d0 = 0, or an error
.proc MakeDirectory
    .enum Frame
        LOCALS = -$32
        UNUSED = -$32
        ENTRY = -$2E
        FILE = -$E
        ANSWER = -$A
        ENTRIES = -6
        PARENT_CLUSTER = -4
        HANDLE = -2
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w #SUBDIRECTORY,[a7]
    move.l [Frame::PATH,a6],-[a7]
    jsr [CreateFile]
    addq.l #4,a7
    move.l d0,[Frame::ANSWER,a6]
    move.w d0,[Frame::HANDLE,a6]
    bge IsCreated
    move.l [Frame::ANSWER,a6],d0
    bra.w Return2
    IsCreated:
    move.w [Frame::HANDLE,a6],[a7]
    jsr [GetOpenFile]

    ; The first byte sees whether the disk has room. If not, the new entry goes.
    move.l d0,[Frame::FILE,a6]
    move.l #DotEntry,[a7]
    move.l #1,-[a7]
    move.l [Frame::FILE,a6],-[a7]
    jsr [WriteFile]
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    cmp.l #1,d0
    beq HasRoom
    movea.l [Frame::FILE,a6],a0
    move.w [OpenFile::CLUSTER,a0],[Frame::ENTRY + DirectoryEntry::CLUSTER,a6]
    movea.l [Frame::FILE,a6],a0
    move.l [OpenFile::ENTRY_PLACE,a0],[a7]
    pea [Frame::ENTRY,a6]
    movea.l [Frame::FILE,a6],a0
    move.l [OpenFile::DIRECTORY,a0],-[a7]
    jsr [RemoveEntry]
    addq.l #8,a7
    move.w [Frame::HANDLE,a6],[a7]
    jsr [CloseHandle]
    tst.l [Frame::ANSWER,a6]
    beq IsFull
    move.l [Frame::ANSWER,a6],d0
    bra Return
    IsFull:
    moveq #ERROR_NO_ACCESS,d0
    Return:
    bra.w Return2

    ; The directory's own entry.
    HasRoom:
    clr.l [a7]
    move.l [Frame::FILE,a6],-[a7]
    jsr [GoToPlace]
    addq.l #4,a7
    pea [Frame::ENTRY,a6]
    move.l #DotEntry,-[a7]
    move.w #DirectoryEntry::TIME,-[a7]
    jsr [MoveBytes]
    adda.w #$A,a7
    move.b #SUBDIRECTORY,[Frame::ENTRY + DirectoryEntry::ATTRIBUTES,a6]
    move.w [CurrentTime],[Frame::ENTRY + DirectoryEntry::TIME,a6]
    move.l a6,[a7]
    addi.l #Frame::ENTRY + DirectoryEntry::TIME,[a7]
    jsr [SwapWord]
    move.w [CurrentDate],[Frame::ENTRY + DirectoryEntry::DATE,a6]
    move.l a6,[a7]
    addi.l #Frame::ENTRY + DirectoryEntry::DATE,[a7]
    jsr [SwapWord]
    movea.l [Frame::FILE,a6],a0
    move.w [OpenFile::CLUSTER,a0],[Frame::ENTRY + DirectoryEntry::CLUSTER,a6]
    move.l a6,[a7]
    addi.l #Frame::ENTRY + DirectoryEntry::CLUSTER,[a7]
    jsr [SwapWord]
    clr.l [Frame::ENTRY + DirectoryEntry::BYTES,a6]
    pea [Frame::ENTRY,a6]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l [Frame::FILE,a6],-[a7]
    jsr [WriteFile]

    ; The entry of the directory that it is in, whose cluster is 0 for the root.
    adda.w #$C,a7
    pea [Frame::ENTRY,a6]
    move.l #DotDotEntry,-[a7]
    move.w #DirectoryEntry::TIME,-[a7]
    jsr [MoveBytes]
    adda.w #$A,a7
    move.b #SUBDIRECTORY,[Frame::ENTRY + DirectoryEntry::ATTRIBUTES,a6]
    movea.l [Frame::FILE,a6],a0
    movea.l [OpenFile::PARENT_FILE,a0],a0
    move.w [OpenFile::TIME,a0],[Frame::ENTRY + DirectoryEntry::TIME,a6]
    movea.l [Frame::FILE,a6],a0
    movea.l [OpenFile::PARENT_FILE,a0],a0
    move.w [OpenFile::DATE,a0],[Frame::ENTRY + DirectoryEntry::DATE,a6]
    movea.l [Frame::FILE,a6],a0
    movea.l [OpenFile::PARENT_FILE,a0],a0
    move.w [OpenFile::CLUSTER,a0],[Frame::PARENT_CLUSTER,a6]
    tst.w [Frame::PARENT_CLUSTER,a6]
    bge HasCluster
    clr.w [Frame::PARENT_CLUSTER,a6]
    HasCluster:
    move.l a6,[a7]
    subq.l #-Frame::PARENT_CLUSTER,[a7]
    jsr [SwapWord]
    move.w [Frame::PARENT_CLUSTER,a6],[Frame::ENTRY + DirectoryEntry::CLUSTER,a6]
    clr.l [Frame::ENTRY + DirectoryEntry::BYTES,a6]
    pea [Frame::ENTRY,a6]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l [Frame::FILE,a6],-[a7]
    jsr [WriteFile]

    ; The rest of the cluster is empty.
    adda.w #$C,a7
    pea [Frame::FILE,a6]
    pea [Frame::ENTRY,a6]
    jsr [ClearMemory]
    addq.l #8,a7
    movea.l [Frame::FILE,a6],a0
    movea.l [OpenFile::DISK,a0],a0
    move.w [Disk::CLUSTER_BYTES,a0],d0
    ext.l d0
    divs #DirectoryEntry::SIZE,d0
    subq.w #2,d0
    move.w d0,[Frame::ENTRIES,a6]
    bra TestEntry
    NextEntry:
    pea [Frame::ENTRY,a6]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l [Frame::FILE,a6],-[a7]
    jsr [WriteFile]
    adda.w #$C,a7
    subq.w #1,[Frame::ENTRIES,a6]
    TestEntry:
    tst.w [Frame::ENTRIES,a6]
    bne NextEntry
    movea.l [Frame::FILE,a6],a0
    move.l #0,[OpenFile::BYTES,a0]
    move.w [Frame::HANDLE,a6],[a7]
    jsr [CloseHandle]
    clr.l d0
    Return2:
    unlk a6
    rts
.endproc

;; The GEMDOS call `Ddelete`: removes a directory, which must be empty.
;; Out: d0 = 0, or an error
.proc DeleteDirectory
    .enum Frame
        LOCALS = -$10
        REST = -$10
        PARENT_FILE = -$C
        FILE = -8
        OTHER = -4
        PATH = 8
    .endenum
    ; D7: the place.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    move.w #1,[a7]
    pea [Frame::REST,a6]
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
    jsr [OpenDirectory]
    move.l d0,[Frame::FILE,a6]

    ; Whether there is an entry after `.` and `..` that isn't erased.
    HasFile:
    move.l #2 * DirectoryEntry::SIZE,[a7]
    move.l [Frame::FILE,a6],-[a7]
    jsr [GoToPlace]
    addq.l #4,a7
    NextEntry:
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l [Frame::FILE,a6],-[a7]
    jsr [ReadFile]
    addq.l #8,a7
    movea.l d0,a3
    move.l a3,d0
    beq TestEntry
    cmpi.b #ERASED,[a3]
    beq NextEntry
    TestEntry:
    move.l a3,d0
    beq IsEmpty
    tst.b [a3]
    beq IsEmpty
    moveq #ERROR_NO_ACCESS,d0
    bra.w Return

    IsEmpty:
    .if TOS_VERSION >= $200
    ; The root directory stays.
    tst.l [Directory::PARENT,a5]
    bne HasParent
    moveq #ERROR_BAD_NAME,d0
    bra.w Return
    HasParent:
    .endif

    ; Its place among the known directories.
    movea.l [Directory::PARENT,a5],a4
    adda.l #Directory::CHILD,a4
    move.l [a4],[Frame::OTHER,a6]
    bra TestChild
    NextChild:
    movea.l [Frame::OTHER,a6],a4
    adda.l #Directory::NEXT,a4
    move.l [a4],[Frame::OTHER,a6]
    TestChild:
    cmpa.l [Frame::OTHER,a6],a5
    bne NextChild
    cmpa.l [Frame::OTHER,a6],a5
    bne IsWrong
    tst.l [Directory::FILES,a5]
    bne IsWrong
    tst.l [Directory::CHILD,a5]
    beq CanGo
    IsWrong:
    moveq #ERROR_INTERNAL,d0
    bra Return

    ; The records go, but for that of a file that this call has opened, and then the entry.
    CanGo:
    move.l [Directory::NEXT,a5],[a4]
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
    jsr [GoToPlace]
    addq.l #4,a7
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l [Frame::PARENT_FILE,a6],-[a7]
    jsr [ReadFile]
    addq.l #8,a7
    movea.l d0,a3
    move.l d7,[a7]
    move.l a3,-[a7]
    move.l [Frame::OTHER,a6],-[a7]
    jsr [RemoveEntry]
    addq.l #8,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; Looks for a file, and fills in what `Fsfirst` has to say of it.
;; Out: d0 = 0, or an error
.proc FindFile
    .enum Frame
        LOCALS = -8
        PLACE = -8
        REST = -4
        PATH = 8
        ATTRIBUTES = $C
        MATCH = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]

    ; Read-only and written files always match, except when a volume's name is wanted.
    cmpi.w #VOLUME,[Frame::ATTRIBUTES,a6]
    beq HasAttributes
    ori.w #READ_ONLY | ARCHIVE,[Frame::ATTRIBUTES,a6]
    HasAttributes:
    clr.w [a7]
    pea [Frame::REST,a6]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasDirectory
    moveq #ERROR_NO_PATH,d0
    bra.w Return
    HasDirectory:
    clr.l [Frame::PLACE,a6]
    pea [Frame::PLACE,a6]
    move.w [Frame::ATTRIBUTES,a6],-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l a5,-[a7]
    bsr.w FindEntry
    adda.w #$E,a7
    movea.l d0,a4
    move.l a4,d0
    bne IsFound
    moveq #ERROR_NO_FILE,d0
    bra.w Return
    IsFound:
    tst.l [Frame::MATCH,a6]
    beq.w IsDone
    move.l [Frame::MATCH,a6],[a7]
    move.l [Frame::REST,a6],-[a7]
    move.w #PACKED_NAME_BYTES + 1,-[a7]
    jsr [MoveBytes]

    ; Where `Fsnext` goes on.
    addq.l #6,a7
    move.w [Frame::ATTRIBUTES,a6],d0
    movea.l [Frame::MATCH,a6],a1
    move.b d0,[FileMatch::WANTED,a1]
    tst.w [Directory::CLUSTER,a5]
    bge IsNoRoot
    movea.l [Frame::MATCH,a6],a0
    move.l [Frame::PLACE,a6],[FileMatch::PLACE,a0]
    bra AddDrive
    IsNoRoot:
    movea.l [Frame::MATCH,a6],a0
    move.l #0,[FileMatch::PLACE,a0]
    movea.l [Frame::MATCH,a6],a0
    movea.l [Directory::FILE,a5],a1
    move.w [OpenFile::PLACE_CLUSTER,a1],[FileMatch::CLUSTER,a0]
    movea.l [Frame::MATCH,a6],a0
    movea.l [Directory::FILE,a5],a1
    move.w [OpenFile::PLACE_BYTE,a1],[FileMatch::CLUSTER_BYTE,a0]
    AddDrive:
    movea.l [Directory::DISK,a5],a0
    move.w [Disk::DRIVE,a0],-[a7]
    movea.l [Frame::MATCH,a6],a0
    move.w [a7]+,d0
    ext.l d0
    or.l d0,[FileMatch::PLACE,a0]
    move.l [Frame::MATCH,a6],[a7]
    move.l a4,-[a7]
    bsr.w FillMatch
    addq.l #4,a7
    IsDone:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fsnext`: finds the next file for `Fsfirst`'s pattern.
;; Out: d0 = 0, or <ERROR_NO_MORE_FILES>
.proc FindNextFile
    .enum Frame
        LOCALS = -$1A
        ROOT = -$1A
        PATTERN = -$16
        WANTED = -$B
        ADDRESS = -$A
        PLACE = -6
        ATTRIBUTES = -2
    .endenum
    ; D5: whether it must read. D6: the cluster. D7: the place byte.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [CurrentProgram],a0
    movea.l [BasePage::MATCH,a0],a5
    move.l [FileMatch::PLACE,a5],d0
    and.l #DRIVE_BITS,d0
    movea.l d0,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Disks,a0
    movea.l [a0],a4
    move.b [FileMatch::WANTED,a5],[Frame::ATTRIBUTES,a6]
    move.w [FileMatch::CLUSTER_BYTE,a5],d7
    move.w [FileMatch::CLUSTER,a5],d6
    move.l [FileMatch::PLACE,a5],d0
    and.l #~DRIVE_BITS,d0
    move.l d0,[Frame::PLACE,a6]
    clr.w d5
    tst.b [a5]
    bne IsOpen
    moveq #ERROR_NO_MORE_FILES,d0
    bra.w Return
    IsOpen:
    tst.l [Frame::PLACE,a6]
    beq IsNoRoot

    ; A root directory.
    move.l [Disk::ROOT,a4],[Frame::ROOT,a6]
    pea [Frame::PLACE,a6]
    move.b [Frame::ATTRIBUTES,a6],d0
    ext.w d0
    move.w d0,-[a7]
    move.l a5,-[a7]
    move.l [Frame::ROOT,a6],-[a7]
    bsr.w FindEntry
    adda.w #$E,a7
    movea.l d0,a3
    move.l a3,d0
    bne IsInRoot
    bra.w HasNone
    Unreached:
    bra IsNoRoot
    IsInRoot:
    move.w [Disk::DRIVE,a4],d0
    ext.l d0
    or.l [Frame::PLACE,a6],d0
    move.l d0,[FileMatch::PLACE,a5]
    bra.w Found

    ; Another directory, cluster by cluster.
    IsNoRoot:
    pea [Frame::PATTERN,a6]
    move.l a5,-[a7]
    jsr [PackName]
    addq.l #8,a7
    move.b [FileMatch::WANTED,a5],[Frame::WANTED,a6]
    move.w #1,[TableSectorIsOld]
    moveq #1,d5
    bra.w Continue
    NextEntry:
    tst.w d5
    bne TestCluster
    clr.l d0
    move.w d7,d0
    divu [Disk::SECTOR_BYTES,a4],d0
    swap d0
    tst.w d0
    bne HasSector

    ; The next sector, or the next cluster.
    TestCluster:
    clr.w d5
    cmp.w [Disk::CLUSTER_BYTES,a4],d7
    bne ReadSector
    clr.w d7
    move.l a4,[a7]
    move.w d6,-[a7]
    jsr [GetNextCluster]
    addq.l #2,a7
    move.w d0,d6
    cmp.w #LAST_CLUSTER,d6
    bne ReadSector
    bra.w HasNone
    ReadSector:
    clr.w [a7]
    move.l a4,-[a7]
    move.w d6,d0
    mulu [Disk::CLUSTER_SECTORS,a4],d0
    move.w d0,-[a7]
    clr.l d0
    move.w d7,d0
    divu [Disk::SECTOR_BYTES,a4],d0
    add.w d0,[a7]
    jsr [GetSector]
    addq.l #6,a7
    move.l d0,[Frame::ADDRESS,a6]
    HasSector:
    clr.l d0
    move.w d7,d0
    divu [Disk::SECTOR_BYTES,a4],d0
    swap d0
    swap d0
    clr.w d0
    swap d0
    movea.l d0,a3
    adda.l [Frame::ADDRESS,a6],a3
    TestEntry:
    tst.b [a3]
    bne TestMatch
    bra HasNone
    TestMatch:
    move.l a3,[a7]
    pea [Frame::PATTERN,a6]
    jsr [MatchesPattern]
    addq.l #4,a7
    tst.w d0
    beq StepEntry
    move.w d7,d0
    add.w #DirectoryEntry::SIZE,d0
    move.w d0,[FileMatch::CLUSTER_BYTE,a5]
    move.w d6,[FileMatch::CLUSTER,a5]
    bra Found
    Unreached2:
    bra TestSector
    StepEntry:
    adda.l #DirectoryEntry::SIZE,a3
    add.w #$20,d7
    TestSector:
    clr.l d0
    move.w d7,d0
    divu [Disk::SECTOR_BYTES,a4],d0
    swap d0
    tst.w d0
    bne TestEntry
    Continue:
    bra.w NextEntry

    ; There is none. The search can't go on.
    HasNone:
    clr.b [a5]
    clr.b [FileMatch::NAME,a5]
    move.w #1,[TableSectorIsOld]
    moveq #ERROR_NO_MORE_FILES,d0
    bra Return
    Found:
    move.l a5,[a7]
    move.l a3,-[a7]
    bsr.w FillMatch
    addq.l #4,a7
    move.w #1,[TableSectorIsOld]
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a3-a5
    unlk a6
    rts
.endproc
