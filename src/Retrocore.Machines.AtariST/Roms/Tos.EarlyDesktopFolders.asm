; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE FOLDERS THAT WINDOWS SHOW
;;
;; The records of the folders and their files, how they are read, and how they are sorted. Tos.DesktopFolders.asm has
;; the later versions'. Tos.asm describes the system as a whole.

;; Makes all 400 <ListedFile> records free.
;; Uses: d0-d2, a0-a2
.proc StartFileRecords
    link a6,#0
    .if TOS_VERSION < $102
    movem.l d6-d7/a5,-[a7]
    .else
    movem.l d6-d7/a4-a5,-[a7]
    .endif
    movea.l [DesktopState],a5
    .if TOS_VERSION >= $102
    movea.l [ListedFiles],a4
    .endif
    ; D7: a record's index. From TOS 1.02 on, A4: the records.
    move.w #398,d7
    bra TestRecord
    NextRecord:
    .if TOS_VERSION < $102
    move.l a5,d0
    .else
    move.l a4,d0
    .endif
    move.w d7,d1
    addq.w #1,d1
    muls #ListedFile::SIZE,d1
    add.l d1,d0
    .if TOS_VERSION < $102
    movea.l a5,a1
    .else
    movea.l a4,a1
    .endif
    move.w d7,d2
    muls #ListedFile::SIZE,d2
    adda.l d2,a1
    move.l d0,[a1]
    subq.w #1,d7
    TestRecord:
    tst.w d7
    bge NextRecord
    .if TOS_VERSION < $102
    move.l a5,[DesktopData::FREE_FILE,a5]
    clr.l [399 * ListedFile::SIZE + ListedFile::NEXT,a5]
    .else
    move.l a4,[a5] ; <DesktopData::FREE_FILE>
    clr.l [399 * ListedFile::SIZE + ListedFile::NEXT,a4]
    .endif
    .if TOS_VERSION < $102
    ReturnGem SAVED_D7 | SAVED_A5
    .else
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
    .endif
.endproc

;; Makes all 5 <FolderRecord> records free.
;; Uses: d0-d2, a0-a2
.proc StartFolderRecords
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    ; D7: a record's index.
    moveq #4,d7
    bra TestRecord
    NextRecord:
    move.l a5,d0
    move.w d7,d1
    addq.w #1,d1
    muls #FolderRecord::SIZE,d1
    add.l d1,d0
    .if TOS_VERSION < $102
    add.l #DesktopData::FOLDERS,d0
    .else
    addq.l #DesktopData::FOLDERS,d0
    .endif
    movea.l a5,a1
    move.w d7,d2
    muls #FolderRecord::SIZE,d2
    adda.l d2,a1
    move.l d0,[DesktopData::FOLDERS,a1]
    subq.w #1,d7
    TestRecord:
    tst.w d7
    bge NextRecord
    ; The loop has given the last record a next one that isn't there, so that is cleared.
    lea [DesktopData::FOLDERS,a5],a0
    move.l a0,[DesktopData::FREE_FOLDER,a5]
    clr.l [DesktopData::USED_FOLDER,a5]
    clr.l [DesktopData::FOLDERS + 4 * FolderRecord::SIZE,a5]
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Makes all <FolderRecord> and <ListedFile> records free, and sets the address for what `Fsfirst` finds.
.proc StartFolders
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    lea [DesktopData::FOUND,a5],a0
    move.l a0,[DesktopData::FOUND_ADDRESS,a5]
    lea [DesktopData::SPARE,a5],a0
    move.l a0,[DesktopData::SPARE_ADDRESS,a5]
    CallGem StartFileRecords
    CallGem StartFolderRecords
    ReturnGem SAVED_A5
.endproc

;; Makes a path of its parts: `C:\`, the folders, the name, a point, and what follows it.
;; Out: d0 = 1, or 0 when the folders have 108 characters or more. The test adds 13 for the rest. With the pattern `*.*`
;;   the rest has 7.
.proc MakePath
    .enum Frame
        DRIVE = 8
        FOLDERS = $A
        NAME = $E
        KIND = $12
        PATH = $16
    .endenum
    ; A3: the place to write to. A4: the name. A5: the folders. D7: the drive.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    move.w [Frame::DRIVE,a6],d7
    movea.l [Frame::FOLDERS,a6],a5
    movea.l [Frame::NAME,a6],a4
    movea.l [Frame::PATH,a6],a3
    move.l a5,[a7]
    CallGem MeasureText
    add.w #13,d0
    cmp.w #121,d0
    blt TestIt
    clr.w d0
    bra Return
    TestIt:
    move.b d7,[a3]+
    move.b #':',[a3]+
    move.b #BACKSLASH,[a3]+
    tst.b [a5]
    beq AddName
    bra TestIt2
    RepeatTestIt:
    move.b [a5]+,[a3]+
    TestIt2:
    tst.b [a5]
    bne RepeatTestIt
    tst.b [a4]
    beq AddName
    move.b #BACKSLASH,[a3]+
    AddName:
    tst.b [a4]
    beq Answer
    bra TestName
    RepeatTestIt2:
    move.b [a4]+,[a3]+
    TestName:
    tst.b [a4]
    bne RepeatTestIt2
    movea.l [Frame::KIND,a6],a0
    tst.b [a0]
    beq Answer
    move.b #'.',[a3]+
    bra TestKind
    RepeatStepKind:
    movea.l [Frame::KIND,a6],a0
    move.b [a0],[a3]+
    addq.l #1,[Frame::KIND,a6]
    TestKind:
    movea.l [Frame::KIND,a6],a0
    tst.b [a0]
    bne RepeatStepKind
    Answer:
    clr.b [a3]+
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Takes a path apart: the drive's letter, the folders, the name, and what follows its point. Without a letter it is the
;; current drive.
.proc TakePathApart
    .enum Frame
        LOCALS = -8
        FROM = -8
        START = -4
        PATH = 8
        DRIVE = $C
        FOLDERS = $10
        NAME = $14
        KIND = $18
    .endenum
    ; A3: the point. A4: the slash. A5: the place.
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    move.l a5,[Frame::START,a6]
    bra TestForColon
    RepeatTestIt2:
    addq.l #1,a5
    TestForColon:
    tst.b [a5]
    beq HasColonOrEnd
    cmpi.b #':',[a5]
    bne RepeatTestIt2
    HasColonOrEnd:
    cmpi.b #':',[a5]
    bne UseCurrentDrive
    subq.l #1,a5
    move.b [a5],d0
    ext.w d0
    movea.l [Frame::DRIVE,a6],a1
    move.w d0,[a1]
    addq.l #1,a5
    addq.l #1,a5
    cmpi.b #BACKSLASH,[a5]
    bne DriveDone
    addq.l #1,a5
    DriveDone:
    bra SetFrom
    UseCurrentDrive:
    CallGem CallDgetdrv
    move.w d0,-[a7]
    addi.w #65,[a7]
    movea.l [Frame::DRIVE,a6],a0
    move.w [a7]+,[a0]
    movea.l [Frame::START,a6],a5

    ; The last `\` and the last point.
    SetFrom:
    move.l a5,[Frame::FROM,a6]
    movea.l a5,a4
    suba.l a3,a3
    bra TestIt2
    RepeatTestIt:
    cmpi.b #BACKSLASH,[a5]
    bne TestIt
    movea.l a5,a4
    TestIt:
    cmpi.b #'.',[a5]
    bne StepPlace
    movea.l a5,a3
    StepPlace:
    addq.l #1,a5
    TestIt2:
    tst.b [a5]
    bne RepeatTestIt
    move.l a3,d0
    bne HasPoint
    movea.l a5,a3
    HasPoint:
    bra TestFrom
    RepeatStepFrom:
    movea.l [Frame::FOLDERS,a6],a0
    movea.l [Frame::FROM,a6],a1
    move.b [a1],[a0]
    addq.l #1,[Frame::FROM,a6]
    addq.l #1,[Frame::FOLDERS,a6]
    TestFrom:
    cmpa.l [Frame::FROM,a6],a4
    bne RepeatStepFrom
    movea.l [Frame::FOLDERS,a6],a0
    clr.b [a0]
    cmpi.b #BACKSLASH,[a4]
    bne FoldersDone
    addq.l #1,a4
    FoldersDone:
    bra TestPoint
    RepeatStepName:
    movea.l [Frame::NAME,a6],a0
    move.b [a4]+,[a0]
    addq.l #1,[Frame::NAME,a6]
    TestPoint:
    cmpa.l a3,a4
    bne RepeatStepName
    movea.l [Frame::NAME,a6],a0
    clr.b [a0]
    tst.b [a3]
    beq Answer
    addq.l #1,a3
    bra TestPlace
    RepeatStepKind:
    movea.l [Frame::KIND,a6],a0
    move.b [a3]+,[a0]
    addq.l #1,[Frame::KIND,a6]
    TestPlace:
    cmpa.l a5,a3
    bne RepeatStepKind
    Answer:
    movea.l [Frame::KIND,a6],a0
    clr.b [a0]
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the file that an object of a window shows.
;; In: a7 = the stack, with the return address, the first <ListedFile>, and the object, a word
;; Out: d0 = the <ListedFile>, or 0 when there is none
;; Uses: d1-d2, a0-a2
.proc FindFileOfObject
    .enum Frame
        FILES = 8
        OBJECT = $C
    .endenum
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::FILES,a6],a5
    move.w [Frame::OBJECT,a6],d7
    bra TestIfFile
    TestFile:
    cmp.w [ListedFile::ITEM,a5],d7
    bne StepFile
    move.l a5,d0
    bra Return
    StepFile:
    movea.l [a5],a5
    TestIfFile:
    move.l a5,d0
    bne TestFile
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Finds the record in a list that comes before another one, which must be in it, or with 0 the last record.
;; In: a7 = the stack, with the return address, the address of the first record's address, or for the last one the first
;;   record, and the other record or 0
;; Out: d0 = the record, or for the first one the first argument
;; Uses: d1-d2, a0-a2
.proc FindRecordBefore
    .enum Frame
        FIRST = 8
        RECORD = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::FIRST,a6],a5
    bra TestRecord
    NextRecord:
    movea.l [a5],a5
    TestRecord:
    move.l [a5],d0
    cmp.l [Frame::RECORD,a6],d0
    bne NextRecord
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Puts a <ListedFile> record back among the free ones.
;; In: a7 = the stack, with the return address and the record
;; Uses: d0-d2, a0-a2
.proc FreeFileRecord
    .enum Frame
        FILE = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    movea.l [DesktopState],a0
    .if TOS_VERSION < $102
    move.l [DesktopData::FREE_FILE,a0],[a5]
    .else
    move.l [a0],[a5] ; <DesktopData::FREE_FILE>
    .endif
    movea.l [DesktopState],a0
    .if TOS_VERSION < $102
    move.l a5,[DesktopData::FREE_FILE,a0]
    .else
    move.l a5,[a0] ; <DesktopData::FREE_FILE>
    .endif
    ReturnGem SAVED_A5
.endproc

;; Puts the <ListedFile> records of a folder, from the first one on, back among the free ones.
.proc FreeFiles
    .enum Frame
        FILES = 8
    .endenum
    ; A5: the files.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FILES,a6],a5
    move.l a5,d0
    beq TestFiles
    clr.l [a7]
    move.l a5,-[a7]
    CallGem FindRecordBefore
    addq.l #4,a7
    movea.l d0,a4
    movea.l [DesktopState],a0
    .if TOS_VERSION < $102
    move.l [DesktopData::FREE_FILE,a0],[a4]
    .else
    move.l [a0],[a4]
    .endif
    movea.l [DesktopState],a0
    .if TOS_VERSION < $102
    move.l a5,[DesktopData::FREE_FILE,a0]
    .else
    move.l a5,[a0]
    .endif
    TestFiles:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Takes a <ListedFile> from the free ones.
;; Out: d0 = its address, or 0 when there is none left
.proc TakeFileRecord
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [DesktopState],a4
    .if TOS_VERSION < $102
    tst.l [DesktopData::FREE_FILE,a4]
    .else
    tst.l [a4]
    .endif
    beq NoneLeft
    .if TOS_VERSION < $102
    movea.l [DesktopData::FREE_FILE,a4],a5
    movea.l [DesktopData::FREE_FILE,a4],a0
    move.l [a0],[DesktopData::FREE_FILE,a4]
    .else
    movea.l [a4],a5
    movea.l [a4],a0
    move.l [a0],[a4]
    .endif
    move.l a5,d0
    bra Return
    NoneLeft:
    clr.l d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Takes a <FolderRecord>.
;; Out: d0 = its address, or 0 when there is none left
.proc TakeFolderRecord
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [DesktopState],a4
    tst.l [DesktopData::FREE_FOLDER,a4]
    beq Answer
    movea.l [DesktopData::FREE_FOLDER,a4],a5
    movea.l [DesktopData::FREE_FOLDER,a4],a0
    move.l [a0],[DesktopData::FREE_FOLDER,a4]
    move.l [DesktopData::USED_FOLDER,a4],[a5]
    move.l a5,[DesktopData::USED_FOLDER,a4]
    clr.w [FolderRecord::FLAGS,a5]
    clr.l [FolderRecord::FILES,a5]
    move.l a5,d0
    bra Return
    Answer:
    clr.l d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Gives a <FolderRecord> and the records of its files back.
.proc FreeFolderRecord
    .enum Frame
        FOLDER = 8
    .endenum
    ; A4: the link.
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::FOLDER,a6],a5
    movea.l [DesktopState],a3
    move.l [FolderRecord::FILES,a5],[a7]
    CallGem FreeFiles
    lea [DesktopData::USED_FOLDER,a3],a4
    bra TestIt
    RepeatSetLink:
    movea.l [a4],a4
    TestIt:
    cmpa.l [a4],a5
    bne RepeatSetLink
    move.l [a5],[a4]
    move.l [DesktopData::FREE_FOLDER,a3],[a5]
    move.l a5,[DesktopData::FREE_FOLDER,a3]
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Takes a <FolderRecord> for a path. When the path is too long, the record isn't given back: it stays taken until the
;; Desktop starts again.
;; Out: d0 = its address, or 0 when there is none left or the path is too long
.proc MakeFolderRecord
    .enum Frame
        DRIVE = 8
        FOLDERS = $A
        NAME = $E
        KIND = $12
        ATTRIBUTES = $16
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    CallGem TakeFolderRecord
    movea.l d0,a5
    move.l a5,d0
    beq Answer
    move.l a5,[a7]
    addq.l #8,[a7]
    move.l [Frame::KIND,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    CallGem MakePath
    adda.l #14,a7
    tst.w d0
    beq PathTooLong
    move.w [Frame::ATTRIBUTES,a6],[FolderRecord::ATTRIBUTES,a5]
    move.l a5,d0
    bra Return
    bra Skip2
    PathTooLong:
    clr.l d0
    bra Return
    Skip2:
    bra Return
    Answer:
    clr.l d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Gives back a <FolderRecord>: <FreeFolderRecord> does it.
;; In: a7 = the stack, with the return address and the record
;; Uses: d0-d2, a0-a2
.proc FreeFolder
    .enum Frame
        FOLDER = 8
    .endenum
    link a6,#-4
    move.l [Frame::FOLDER,a6],[a7]
    CallGem FreeFolderRecord
    ReturnGem 0
.endproc

;; Tells in which order two files come.
;; Out: d0 = above 0 when the second one comes first, below 0 when the first does, and 0 when they are equal
.proc CompareFiles
    .enum Frame
        LOCALS = -4
        OTHER_NAME = -4
        FILE = 8
        OTHER = $C
        ORDER = $10
    .endenum
    ; A3: the name. D7: the result.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    movea.l [Frame::OTHER,a6],a4
    lea [ListedFile::NAME,a5],a3
    lea [ListedFile::NAME,a4],a0
    move.l a0,[Frame::OTHER_NAME,a6]
    move.w [Frame::ORDER,a6],d0
    bra.w TestIt
    BySize:
    move.l [ListedFile::BYTES,a4],d0
    cmp.l [ListedFile::BYTES,a5],d0
    ble TestBytes
    moveq #1,d0
    bra.w Return
    TestBytes:
    move.l [ListedFile::BYTES,a4],d0
    cmp.l [ListedFile::BYTES,a5],d0
    bge DoCompareTexts
    moveq #-1,d0
    bra.w Return
    DoCompareTexts:
    move.l [Frame::OTHER_NAME,a6],[a7]
    move.l a3,-[a7]
    CallGem CompareTexts
    addq.l #4,a7
    bra.w Return
    ByKind:
    move.w #'.',[a7]
    move.l [Frame::OTHER_NAME,a6],-[a7]
    CallGem FindCharacter
    addq.l #4,a7
    move.l d0,[a7]
    move.w #'.',-[a7]
    move.l a3,-[a7]
    CallGem FindCharacter
    addq.l #6,a7
    move.l d0,-[a7]
    CallGem CompareTexts
    addq.l #4,a7
    move.w d0,d7
    beq ByName
    move.w d7,d0
    bra Return
    ByName:
    move.l [Frame::OTHER_NAME,a6],[a7]
    move.l a3,-[a7]
    CallGem CompareTexts
    addq.l #4,a7
    bra Return
    ByDate:
    move.w [ListedFile::DATE,a4],d7
    sub.w [ListedFile::DATE,a5],d7
    tst.w d7
    beq UseTime
    move.w d7,d0
    bra Return
    bra Skip
    UseTime:
    move.w [ListedFile::TIME,a4],d0
    lsr.w #5,d0
    move.w [ListedFile::TIME,a5],d1
    lsr.w #5,d1
    sub.w d1,d0
    bra Return
    Skip:
    bra Return
    TestIt:
    tst.w d0
    beq ByName
    cmp.w #1,d0
    beq ByDate
    cmp.w #SortOrder::BY_SIZE,d0
    beq.w BySize
    cmp.w #SortOrder::BY_KIND,d0
    beq ByKind
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Compares two files for their order in a window: folders come before files, and the others are compared by
;; <CompareFiles>.
;; In: a7 = the stack, with the return address and the two <ListedFile> records
;; Out: d0 = less than 0 when the first one comes first, and more than 0 when the second one does
;; Uses: d1-d2, a0-a2
.proc CompareFoldersFirst
    .enum Frame
        FIRST = 8
        SECOND = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FIRST,a6],a5
    movea.l [Frame::SECOND,a6],a4
    move.b [ListedFile::ATTRIBUTES,a5],d0
    ext.w d0
    move.b [ListedFile::ATTRIBUTES,a4],d1
    ext.w d1
    eor.w d1,d0
    and.w #FOLDER_ATTRIBUTE,d0
    beq AreAlike
    btst #4,[ListedFile::ATTRIBUTES,a5]
    beq SecondFirst
    moveq #-1,d0
    bra IsKnown
    SecondFirst:
    moveq #1,d0
    IsKnown:
    bra Return
    bra Return
    AreAlike:
    movea.l [DesktopState],a0
    move.w [DesktopData::SORT_ORDER,a0],[a7]
    move.l a4,-[a7]
    move.l a5,-[a7]
    CallGem CompareFiles
    addq.l #8,a7
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Sorts the files of a directory, folders first, and links them in this order.
;; Out: d0 = the first <ListedFile>
.proc SortFiles
    .enum Frame
        LOCALS = -4
        FIRST = -4
        COUNT = 8
        FILES = $A
    .endenum
    ; D7: how far those that are compared are from each other. D6: the place in the list. D5: the first one's place. A5:
    ; a <ListedFile>.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3

    ; With a number of -1 the files in the list are counted first, and their addresses noted.
    cmpi.w #-1,[Frame::COUNT,a6]
    bne HasCount
    clr.w [Frame::COUNT,a6]
    movea.l [Frame::FILES,a6],a5
    bra TestIfFile
    NoteFile:
    movea.l a3,a0
    movea.w [Frame::COUNT,a6],a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.l a5,[DesktopData::SORTED,a0]
    addq.w #1,[Frame::COUNT,a6]
    movea.l [a5],a5
    TestIfFile:
    move.l a5,d0
    bne NoteFile
    HasCount:
    move.w [Frame::COUNT,a6],d7
    ext.l d7

    ; It is Shell's method: the files that are half the number of all from each other are sorted first, then those with
    ; half that distance, down to neighbors.
    divs #2,d7
    bra.w TestDistance
    UseDistance:
    move.w d7,d6
    bra TestIfPlace
    TestPlace:
    move.w d6,d5
    sub.w d7,d5
    bra TestFirst
    CompareThem:
    movea.l a3,a0
    movea.w d5,a1
    adda.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.l [DesktopData::SORTED,a0],[a7]
    movea.l a3,a0
    movea.w d5,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.l [DesktopData::SORTED,a0],-[a7]
    CallGem CompareFoldersFirst
    addq.l #4,a7
    tst.w d0
    ble InOrder
    movea.l a3,a0
    movea.w d5,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    movea.l [DesktopData::SORTED,a0],a4
    movea.l a3,a0
    movea.w d5,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    movea.l a3,a1
    movea.w d5,a2
    adda.w d7,a2
    adda.l a2,a2
    adda.l a2,a2
    adda.l a2,a1
    move.l [DesktopData::SORTED,a1],[DesktopData::SORTED,a0]
    movea.l a3,a0
    movea.w d5,a1
    adda.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.l a4,[DesktopData::SORTED,a0]
    sub.w d7,d5
    TestFirst:
    tst.w d5
    bge CompareThem
    InOrder:
    addq.w #1,d6
    TestIfPlace:
    cmp.w [Frame::COUNT,a6],d6
    blt TestPlace
    ext.l d7
    divs #2,d7
    TestDistance:
    tst.w d7
    bgt.w UseDistance

    ; The files are linked in the order that the addresses have now.
    clr.l [Frame::FIRST,a6]
    lea [Frame::FIRST,a6],a5
    clr.w d6
    bra TestIfLinked
    LinkFile:
    movea.l a3,a0
    movea.w d6,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    move.l [DesktopData::SORTED,a0],[a5]
    movea.l a3,a0
    movea.w d6,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l a1,a0
    movea.l [DesktopData::SORTED,a0],a5
    addq.w #1,d6
    TestIfLinked:
    cmp.w [Frame::COUNT,a6],d6
    blt LinkFile
    clr.l [a5]
    move.l [Frame::FIRST,a6],d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Reads the files and folders of a directory and sorts them. The entries whose name starts with two points, and the one
;; that is only a point, are left out.
;; In: a7 = the stack, with the return address and the <FolderRecord>. A path that starts with a small `c` is the
;;   cartridge.
;; Out: d0 = <GemdosAnswer>: <NO_MORE_FILES_ERROR> when all was read, another error, or <NO_RECORDS_LEFT> when there are
;;   more files than records
;; Uses: d1-d2, a0-a2
.proc ReadFolder
    .enum Frame
        FOLDER = 8
    .endenum
    ; A5: the <FolderRecord>. A4: a record for the next file, or 0. A3: where the file's address goes, which is the last
    ; record. D7: what `Fsfirst` or `Fsnext` has returned: not 0 while there are files. D4: whether it is the cartridge.
    link a6,#0
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [Frame::FOLDER,a6],a5
    cmpi.b #'c',[FolderRecord::PATH,a5]
    bne IsDisk
    moveq #1,d4
    bra HasKind
    IsDisk:
    clr.w d4
    HasKind:
    clr.w [FolderRecord::FILE_COUNT,a5]
    clr.l [FolderRecord::BYTES,a5]
    move.l [FolderRecord::FILES,a5],[a7]
    CallGem FreeFiles
    suba.l a4,a4
    lea [FolderRecord::FILES,a5],a3
    tst.w d4
    beq SearchDisk
    move.w [FolderRecord::ATTRIBUTES,a5],[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::FOUND_ADDRESS,a0],-[a7]
    CallGem FindFirstCartridge
    addq.l #4,a7
    move.w d0,d7
    bra IsFirst
    SearchDisk:
    movea.l [DesktopState],a0
    move.l [DesktopData::FOUND_ADDRESS,a0],[a7]
    CallGem CallFsetdta
    move.w [FolderRecord::ATTRIBUTES,a5],[a7]
    move.l a5,-[a7]
    addq.l #8,[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    move.w d0,d7
    IsFirst:
    bra.w TestIfFound

    TakeRecord:
    move.l a4,d0
    bne TestName
    CallGem TakeFileRecord
    movea.l d0,a4
    move.l a4,d0
    bne RecordTaken
    clr.w d7
    move.w #NO_RECORDS_LEFT,[GemdosAnswer]
    RecordTaken:
    bra.w TestIfFound
    TestName:
    movea.l [DesktopState],a0
    cmpi.b #'.',[DesktopData::FOUND + FileMatch::NAME,a0]
    bne AddFile
    movea.l [DesktopState],a0
    cmpi.b #'.',[DesktopData::FOUND + FileMatch::NAME + 1,a0]
    beq FindNext
    movea.l [DesktopState],a0
    tst.b [DesktopData::FOUND + FileMatch::NAME + 1,a0]
    beq FindNext
    AddFile:
    move.l a4,[a7]
    addq.l #8,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::FOUND + FileMatch::ATTRIBUTES - 1,[a7]
    move.w #FileMatch::SIZE - FileMatch::ATTRIBUTES,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    move.l [ListedFile::BYTES,a4],d0
    add.l d0,[FolderRecord::BYTES,a5]
    movea.w [FolderRecord::FILE_COUNT,a5],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l [DesktopState],a0
    move.l a4,d0
    move.l d0,[DesktopData::SORTED,a0]
    move.l d0,[a3]
    addq.w #1,[FolderRecord::FILE_COUNT,a5]
    movea.l a4,a3
    suba.l a4,a4
    FindNext:
    tst.w d4
    beq NextOnDisk
    CallGem FindNextCartridge
    move.w d0,d7
    bra TestIfFound
    NextOnDisk:
    CallGem CallFsnext
    move.w d0,d7
    TestIfFound:
    tst.w d7
    bne.w TakeRecord
    clr.l [a3]
    move.l a4,d0
    beq SortThem
    move.l a4,[a7]
    CallGem FreeFileRecord
    SortThem:
    move.l [FolderRecord::FILES,a5],[a7]
    move.w [FolderRecord::FILE_COUNT,a5],-[a7]
    CallGem SortFiles
    addq.l #2,a7
    move.l d0,[FolderRecord::FILES,a5]
    move.w [GemdosAnswer],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
