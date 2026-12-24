; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S DIRECTORIES
;;
;; The records of directories, the current directory of each drive, and the search for names. Tos.Directories.asm has
;; the later versions'. Tos.asm describes the system as a whole.

;; Makes the record of a directory from its entry, and puts it first among those known in its parent.
;; Out: d0 = the address of the record, or 0 without memory for it
.proc KnowDirectory
    .enum Frame
        LOCALS = -4
        PARENT_FILE = -4
        PARENT = 8
        ENTRY = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PARENT,a6],a5
    movea.l [Frame::ENTRY,a6],a4
    move.l [Directory::FILE,a5],[Frame::PARENT_FILE,a6]
    move.w #4,[a7]
    jsr [TakeRecord]
    movea.l d0,a3
    move.l a3,d0
    bne HasRecord
    clr.l d0
    bra Return
    HasRecord:
    tst.l [Directory::CHILD,a5]
    beq Link
    move.l [Directory::CHILD,a5],[Directory::NEXT,a3]
    Link:
    move.l a3,[Directory::CHILD,a5]
    move.l a5,[Directory::PARENT,a3]
    clr.l [Directory::FILE,a3]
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
    move.w [DirectoryEntry::TIME,a4],[Directory::TIME,a3]
    move.w [DirectoryEntry::DATE,a4],[Directory::DATE,a3]
    move.l a3,[a7]
    move.l a4,-[a7]
    move.w #PACKED_NAME_BYTES,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    move.l a3,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; Looks for a name in a directory, from an entry on. Each directory that is passed beyond <Directory::SEARCHED> gets a
;; record, until a search has failed once. A fault: only a search for a directory moves that on, so others can make a
;; second record of the same directory. With the long -1 at `Frame::PLACE` it is a directory that is looked for: from
;; where the search for directories has got to, <Directory::SEARCHED>.
;; Out: d0 = the address of the entry, or of the directory's record, or 0. A free entry at the directory's end counts as
;;   found when an erased one is looked for. The place after the entry is where `Frame::PLACE` says, unless -1 is there.
.proc FindEntry
    .enum Frame
        LOCALS = -$18
        PATTERN = -$18
        WANTED = -$D
        START = -$C
        IS_KNOWN = -8
        MATCHES = -6
        FOUND = -4
        DIRECTORY = 8
        NAME = $C
        ATTRIBUTES = $10
        PLACE = $12
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::DIRECTORY,a6],a5
    clr.w [Frame::MATCHES,a6]
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l [Frame::NAME,a6],-[a7]
    bsr.w PackName
    addq.l #4,a7
    move.w [Frame::ATTRIBUTES,a6],d0
    move.b d0,[Frame::WANTED,a6]
    movea.l [Directory::FILE,a5],a4
    move.l a4,d0
    bne HasFile
    move.l a5,[a7]
    bsr.w OpenDirectory
    movea.l d0,a4
    move.l a4,[Directory::FILE,a5]
    bne HasFile
    clr.l d0
    bra.w Return
    HasFile:
    movea.l [Frame::PLACE,a6],a0
    move.l [a0],d0
    move.l d0,[Frame::START,a6]
    cmp.l #-1,d0
    bne HasStart
    move.l [Directory::SEARCHED,a5],[Frame::START,a6]
    HasStart:
    move.l [Frame::START,a6],[a7]
    move.l a4,-[a7]
    bsr.w GoToPlace
    addq.l #4,a7

    ; Whether the name is that of a directory with a record.
    clr.w [Frame::IS_KNOWN,a6]
    move.l [Directory::CHILD,a5],[Frame::FOUND,a6]
    bra TestKnown
    NextKnown:
    move.l [Frame::FOUND,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    bsr.w AreNamesEqual
    addq.l #4,a7
    move.w d0,[Frame::IS_KNOWN,a6]
    bne EndKnown
    movea.l [Frame::FOUND,a6],a0
    move.l [Directory::NEXT,a0],[Frame::FOUND,a6]
    TestKnown:
    tst.l [Frame::FOUND,a6]
    bne NextKnown
    EndKnown:
    bra.w ReadEntry
    NextEntry:
    move.l [OpenFile::PLACE,a4],d0
    cmp.l [Directory::SEARCHED,a5],d0
    ble TestName
    btst #1,[OpenFile::CHANGES + 1,a4]
    bne TestName
    cmpi.b #'.',[a3]
    beq TestName
    btst #SUBDIRECTORY_BIT,[DirectoryEntry::ATTRIBUTES,a3]
    beq TestName
    cmpi.b #ERASED,[a3]
    beq TestName
    move.l a3,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    bsr.w AreNamesEqual
    addq.l #4,a7
    tst.w d0
    beq Know
    tst.w [Frame::IS_KNOWN,a6]
    bne TestName
    Know:
    move.l a3,[a7]
    move.l a5,-[a7]
    bsr.w KnowDirectory
    addq.l #4,a7
    move.l d0,[Frame::FOUND,a6]
    bne TestName
    clr.l d0
    bra.w Return
    TestName:
    move.l a3,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    bsr.w MatchesPattern
    addq.l #4,a7
    move.w d0,[Frame::MATCHES,a6]
    bne Done
    ReadEntry:
    clr.l [a7]
    move.l #DirectoryEntry::SIZE,-[a7]
    move.l a4,-[a7]
    bsr.w ReadFile
    addq.l #8,a7
    movea.l d0,a3
    move.l a3,d0
    beq Done
    tst.b [a3]
    bne.w NextEntry

    ; The end of the directory, or the entry.
    Done:
    movea.l [Frame::PLACE,a6],a0
    cmpi.l #-1,[a0]
    bne TestPlace
    move.l [OpenFile::PLACE,a4],d0
    cmp.l [Directory::SEARCHED,a5],d0
    ble IsNoFurther
    move.l [OpenFile::PLACE,a4],[Directory::SEARCHED,a5]
    IsNoFurther:
    bra TestMatch
    TestPlace:
    movea.l [Frame::PLACE,a6],a0
    move.l [OpenFile::PLACE,a4],[a0]
    TestMatch:
    tst.w [Frame::MATCHES,a6]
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
    ori.w #2,[OpenFile::CHANGES,a4]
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
    bsr.w GoToPlace
    addq.l #4,a7
    move.l [Frame::FOUND,a6],d0
    bra Return
    IsFile:
    move.l a3,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; Sees that a drive's disk has been read, and that the program has a current directory on it.
;; Out: d0 = the drive, or an error
.proc UseDrive
    .enum Frame
        DRIVE = 8
    .endenum
    ; D6: the entry of <Directories>. D7: the drive's bit.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    moveq #1,d7
    move.w [Frame::DRIVE,a6],d0
    asl.w d0,d7
    move.w d7,d0
    and.w [UsedDrives],d0
    bne IsUsed
    move.w [Frame::DRIVE,a6],[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasParameters
    moveq #-1,d0
    bra.w Return
    HasParameters:
    move.w [Frame::DRIVE,a6],[a7]
    move.l a5,-[a7]
    bsr.w AddDisk
    addq.l #4,a7
    tst.l d0
    beq IsAdded
    moveq #ERROR_NO_MEMORY,d0
    bra.w Return
    IsAdded:
    or.w d7,[UsedDrives]
    IsUsed:
    movea.w [Frame::DRIVE,a6],a0
    movea.l [CurrentProgram],a1

    ; The root directory is the current one of a program without another.
    tst.b [BasePage::DIRECTORIES,a0,a1.l]
    beq HasNoDirectory
    movea.w [Frame::DRIVE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [BasePage::DIRECTORIES,a0,a1.l],d0
    ext.w d0
    movea.w d0,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Directories,a1
    tst.l [0,a0,a1.l]
    bne HasDirectory
    HasNoDirectory:
    moveq #1,d6
    bra TestEntry
    NextEntry:
    movea.l #DirectoryUses,a0
    tst.b [0,a0,d6.w]
    beq TestIfFound
    addq.w #1,d6
    TestEntry:
    cmp.w #DIRECTORY_COUNT,d6
    blt NextEntry
    TestIfFound:
    cmp.w #DIRECTORY_COUNT,d6
    bne TakeEntry
    moveq #-1,d0
    bra Return
    TakeEntry:
    movea.l #DirectoryUses,a0
    move.b [0,a0,d6.w],d0
    ext.w d0
    movea.w d6,a1
    adda.l #DirectoryUses,a1
    addq.b #1,[a1]
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    movea.w [Frame::DRIVE,a6],a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #Disks,a1
    movea.l [a1],a1
    move.l [Disk::ROOT,a1],[a0]
    move.w d6,d0
    movea.l [CurrentProgram],a1
    movea.w [Frame::DRIVE,a6],a2
    adda.l a2,a1
    move.b d0,[BasePage::DIRECTORIES,a1]
    HasDirectory:
    move.w [Frame::DRIVE,a6],d0
    ext.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a5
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
    bsr.w MakeCapital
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
    bsr.w UseDrive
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
    movea.l [Disk::ROOT,a0],a4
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
    move.l a4,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Goes along a path, from directory to directory.
;; Out: d0 = the address of the last directory, or 0. `Frame::REST` gets the address of what is left of the path,
;;   without `Frame::TO_END` the file's name; but nothing for a bad drive.
.proc FindDirectory
    .enum Frame
        LOCALS = -$18
        NAME = -$18
        CHILD = -8
        NEXT = -4
        PATH = 8
        REST = $C
        TO_END = $10
    .endenum
    ; D7: the length.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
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
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l [Frame::NEXT,a6],-[a7]
    bsr.w ReadPathName
    addq.l #8,a7
    move.w d0,d7
    beq.w Done

    ; `..` is the directory's parent, and `.` the directory itself.
    tst.w d7
    bge IsName
    cmp.w #-2,d7
    bne IsDots
    movea.l [Directory::PARENT,a5],a5
    IsDots:
    move.w d7,d0
    neg.w d0
    move.w d0,d7
    bra.w StepName


    ; The directories known in it, and then those on the disk.
    IsName:
    move.l [Directory::CHILD,a5],[Frame::CHILD,a6]
    bne HasChild
    move.l #FromSearched,[a7]
    move.w #SUBDIRECTORY,-[a7]
    move.l [Frame::NEXT,a6],-[a7]
    move.l a5,-[a7]
    bsr.w FindEntry
    adda.l #10,a7
    move.l d0,[Frame::CHILD,a6]
    HasChild:
    movea.l a5,a4
    movea.l [Frame::CHILD,a6],a5
    move.l a5,d0
    beq.w Done
    bra TestName
    TestNext:
    move.l [Directory::NEXT,a5],[Frame::CHILD,a6]
    bne HasNext
    suba.l a5,a5
    move.l a4,d0
    beq HasSearched
    movea.l [Directory::FILE,a4],a0
    btst #1,[OpenFile::CHANGES + 1,a0]
    bne HasSearched
    move.l #FromSearched,[a7]
    move.w #SUBDIRECTORY,-[a7]
    move.l [Frame::NEXT,a6],-[a7]
    move.l a4,-[a7]
    bsr.w FindEntry
    adda.l #10,a7
    movea.l d0,a5
    HasSearched:
    bra TestName
    HasNext:
    movea.l [Frame::CHILD,a6],a5
    TestName:
    move.l a5,d0
    beq StepName
    move.l a5,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    bsr.w AreNamesEqual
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
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Dsetpath`: changes the program's current directory on a drive. A fault: a drive in the path is taken
;; off before the directory is looked for, which so happens on the current drive, but is then the named drive's.
;; Out: d0 = 0, or an error
.proc SetDirectory
    .enum Frame
        REST = -8
        ANSWER = -4
        PATH = 8
    .endenum
    ; D5: the drive. D7: the entry of <Directories>.
    link a6,#-8
    movem.l d4-d7,-[a7]
    movea.l [Frame::PATH,a6],a0
    cmpi.b #':',[1,a0]
    bne IsCurrentDrive
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    bsr.w MakeCapital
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
    move.w d5,[a7]
    bsr.w UseDrive
    move.l d0,[Frame::ANSWER,a6]
    bge HasDisk
    move.l [Frame::ANSWER,a6],d0
    bra.w Return
    HasDisk:
    movea.l [CurrentProgram],a0
    move.b [BasePage::DIRECTORIES,a0,d5.w],d0
    ext.w d0
    move.w d0,d7
    beq IsGivenUp
    movea.w d7,a0
    adda.l #DirectoryUses,a0
    subq.b #1,[a0]
    IsGivenUp:
    ; A free entry. The old one may have become free.
    moveq #1,d7
    bra TestEntry
    NextEntry:
    movea.l #DirectoryUses,a0
    tst.b [0,a0,d7.w]
    beq TestIfFree
    addq.w #1,d7
    TestEntry:
    cmp.w #DIRECTORY_COUNT,d7
    blt NextEntry
    TestIfFree:
    cmp.w #DIRECTORY_COUNT,d7
    blt HasEntry
    moveq #ERROR_NO_PATH,d0
    bra Return
    HasEntry:
    move.w #1,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::REST,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    bne IsFound
    moveq #ERROR_NO_PATH,d0
    bra Return
    IsFound:
    movea.l #DirectoryUses,a0
    move.b [0,a0,d7.w],d0
    ext.w d0
    movea.w d7,a1
    adda.l #DirectoryUses,a1
    addq.b #1,[a1]
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    move.l [Frame::ANSWER,a6],[a0]
    move.w d7,d0
    movea.w d5,a1
    adda.l [CurrentProgram],a1
    move.b d0,[BasePage::DIRECTORIES,a1]
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7
    unlk a6
    rts
.endproc

;; Writes a directory's name of a file as text, with a period before the extension.
;; Out: d0 = the address of the text's end, a 0
.proc UnpackName
    .enum Frame
        NAME = 8
        TEXT = $C
    .endenum
    ; D7: the count. A3: the name.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    movea.l [Frame::TEXT,a6],a4
    tst.b [a5]
    beq Answer
    movea.l a5,a3
    clr.w d7
    bra TestCharacter
    NextCharacter:
    move.b [a5]+,[a4]+
    addq.w #1,d7
    TestCharacter:
    cmp.w #8,d7
    bge NameDone
    tst.b [a5]
    beq NameDone
    cmpi.b #' ',[a5]
    bne NextCharacter
    NameDone:
    cmpi.b #'.',[a3]
    beq Answer
    lea [8,a3],a5
    cmpi.b #' ',[a5]
    beq IsWithoutExtension
    move.b #'.',[a4]+
    bra HasExtension
    IsWithoutExtension:
    bra Answer
    HasExtension:
    clr.w d7
    bra TestExtension
    NextOfExtension:
    move.b [a5]+,[a4]+
    addq.w #1,d7
    TestExtension:
    cmp.w #3,d7
    bge Answer
    tst.b [a5]
    beq Answer
    cmpi.b #' ',[a5]
    bne NextOfExtension
    Answer:
    clr.b [a4]
    move.l a4,d0
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; Writes a directory's path as text, those that it is in first, each with a backslash after it.
;; Out: d0 = the address after the text
.proc WritePath
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        DIRECTORY = 8
        TEXT = $C
    .endenum
    link a6,#Frame::LOCALS
    movea.l [Frame::DIRECTORY,a6],a0
    tst.l [Directory::PARENT,a0]
    beq WriteName
    move.l [Frame::TEXT,a6],[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::PARENT,a0],-[a7]
    bsr WritePath
    addq.l #4,a7
    move.l d0,[Frame::TEXT,a6]
    WriteName:
    move.l [Frame::TEXT,a6],[a7]
    move.l [Frame::DIRECTORY,a6],-[a7]
    bsr.w UnpackName
    addq.l #4,a7
    move.l d0,[Frame::TEXT,a6]
    movea.l [Frame::TEXT,a6],a0
    move.b #BACKSLASH,[a0]
    addq.l #1,[Frame::TEXT,a6]
    move.l [Frame::TEXT,a6],d0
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
    bsr.w UseDrive
    tst.l d0
    bge HasDisk
    movea.l [Frame::PATH,a6],a0
    clr.b [a0]
    moveq #ERROR_NO_DRIVE,d0
    bra Return
    HasDisk:
    movea.w [Frame::DRIVE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [BasePage::DIRECTORIES,a0,a1.l],d0
    ext.w d0
    movea.w d0,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    movea.l [a0],a5
    move.l [Frame::PATH,a6],[a7]
    move.l a5,-[a7]
    bsr.w WritePath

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
    bsr FindFile
    addq.l #6,a7
    unlk a6
    rts
.endproc

;; Looks for a file, and fills in what `Fsfirst` has to say of it.
;; Out: d0 = 0, or an error
.proc FindFile
    .enum Frame
        LOCALS = -$18
        PLACE = -$18
        DIRECTORY = -$14
        REST = -4
        PATH = 8
        ATTRIBUTES = $C
        MATCH = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]

    ; Read-only and written files always match, except when a volume's name is wanted.
    cmpi.w #VOLUME,[Frame::ATTRIBUTES,a6]
    beq HasAttributes
    ori.w #READ_ONLY | ARCHIVE,[Frame::ATTRIBUTES,a6]
    HasAttributes:
    clr.w [a7]
    move.l a6,-[a7]
    subq.l #-Frame::REST,[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr.w FindDirectory
    addq.l #8,a7
    move.l d0,[Frame::DIRECTORY,a6]
    bne HasDirectory
    moveq #ERROR_NO_FILE,d0
    bra.w Return
    HasDirectory:
    clr.l [Frame::PLACE,a6]
    tst.l [Frame::DIRECTORY,a6]
    beq HasNoDirectory
    move.l a6,[a7]
    addi.l #Frame::PLACE,[a7]
    move.w [Frame::ATTRIBUTES,a6],-[a7]
    move.l [Frame::REST,a6],-[a7]
    move.l [Frame::DIRECTORY,a6],-[a7]
    bsr.w FindEntry
    adda.l #10,a7
    movea.l d0,a5
    move.l a5,d0
    bne IsThere
    moveq #ERROR_NO_FILE,d0
    bra.w Return
    IsThere:
    bra IsFound
    HasNoDirectory:
    moveq #ERROR_NO_FILE,d0
    bra Return
    IsFound:
    tst.l [Frame::MATCH,a6]
    beq IsDone
    move.l [Frame::MATCH,a6],[a7]
    move.l [Frame::REST,a6],-[a7]
    move.w #PACKED_NAME_BYTES + 1,-[a7]
    bsr.w MoveBytes

    ; Where `Fsnext` goes on.
    addq.l #6,a7
    move.w [Frame::ATTRIBUTES,a6],d0
    movea.l [Frame::MATCH,a6],a1
    move.b d0,[FileMatch::WANTED,a1]
    move.l [Frame::MATCH,a6],[a7]
    addi.l #FileMatch::PLACE,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PLACE,[a7]
    move.w #4,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    move.l [Frame::MATCH,a6],[a7]
    addi.l #FileMatch::DIRECTORY,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DIRECTORY,[a7]
    move.w #4,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    move.l [Frame::MATCH,a6],[a7]
    move.l a5,-[a7]
    bsr.w FillMatch
    addq.l #4,a7
    IsDone:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Fsnext`: finds the next file for `Fsfirst`'s pattern.
;; Out: d0 = 0, or <ERROR_NO_MORE_FILES>
.proc FindNextFile
    .enum Frame
        PLACE = -$A
        WANTED = -6
        DIRECTORY = -4
    .endenum
    link a6,#-$A
    movem.l d7/a5,-[a7]
    move.l a6,[a7]
    subq.l #-Frame::DIRECTORY,[a7]
    movea.l [CurrentProgram],a0
    move.l [BasePage::MATCH,a0],-[a7]
    addi.l #FileMatch::DIRECTORY,[a7]
    move.w #4,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::PLACE,[a7]
    movea.l [CurrentProgram],a0
    move.l [BasePage::MATCH,a0],-[a7]
    addi.l #FileMatch::PLACE,[a7]
    move.w #4,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    movea.l [CurrentProgram],a0
    movea.l [BasePage::MATCH,a0],a0
    move.b [FileMatch::WANTED,a0],[Frame::WANTED,a6]
    move.l a6,[a7]
    addi.l #Frame::PLACE,[a7]
    move.b [Frame::WANTED,a6],d0
    ext.w d0
    move.w d0,-[a7]
    movea.l [CurrentProgram],a0
    move.l [BasePage::MATCH,a0],-[a7]
    move.l [Frame::DIRECTORY,a6],-[a7]
    bsr.w FindEntry
    adda.l #10,a7
    movea.l d0,a5
    move.l a5,d0
    bne IsFound
    moveq #ERROR_NO_MORE_FILES,d0
    bra Return
    IsFound:
    movea.l [CurrentProgram],a0
    move.l [BasePage::MATCH,a0],[a7]
    addi.l #FileMatch::PLACE,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PLACE,[a7]
    move.w #4,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    movea.l [CurrentProgram],a0
    move.l [BasePage::MATCH,a0],[a7]
    move.l a5,-[a7]
    bsr FillMatch
    addq.l #4,a7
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
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::MATCH,a6],a0
    movea.l [Frame::ENTRY,a6],a1
    move.b [DirectoryEntry::ATTRIBUTES,a1],[FileMatch::ATTRIBUTES,a0]
    move.l [Frame::MATCH,a6],[a7]
    addi.l #FileMatch::TIME,[a7]
    move.l [Frame::ENTRY,a6],-[a7]
    addi.l #DirectoryEntry::TIME,[a7]
    move.w #4,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    move.l [Frame::MATCH,a6],[a7]
    addi.l #FileMatch::TIME,[a7]
    jsr [SwapWord]
    move.l [Frame::MATCH,a6],[a7]
    addi.l #FileMatch::DATE,[a7]
    jsr [SwapWord]
    move.l [Frame::MATCH,a6],[a7]
    addi.l #FileMatch::BYTES,[a7]
    move.l [Frame::ENTRY,a6],-[a7]
    addi.l #DirectoryEntry::BYTES,[a7]
    move.w #4,-[a7]
    bsr.w MoveBytes
    addq.l #6,a7
    move.l [Frame::MATCH,a6],[a7]
    addi.l #FileMatch::BYTES,[a7]
    jsr [SwapLong]
    move.l [Frame::MATCH,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.l [Frame::ENTRY,a6],-[a7]
    bsr.w UnpackName
    addq.l #4,a7
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc
