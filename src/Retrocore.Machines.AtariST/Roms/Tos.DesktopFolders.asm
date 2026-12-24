; retrocore: style=strict
;; TOS 1.04: THE DESKTOP'S FOLDERS
;;
;; The records of directories and their files, how they are read, and how they are sorted. Tos.asm describes the system
;; as a whole.

;; Makes the Desktop ready to read another directory: no memory is taken for its files yet.
.proc StartListing
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    clr.l [a5]
    clr.w [DesktopData::LISTED,a5]
    clr.w [DesktopData::MOST_LISTED,a5]
    ReturnGem SAVED_A5
.endproc

;; Makes all <FolderRecord> records free.
.proc StartFolders
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    lea [DesktopData::FOUND,a5],a0
    move.l a0,[DesktopData::FOUND_ADDRESS,a5]
    CallNearest StartListing
    moveq #4,d7
    bra TestIndex
    RepeatSetFolders:
    move.l a5,d0
    move.w d7,d1
    addq.w #1,d1
    muls #FolderRecord::SIZE,d1
    add.l d1,d0
    addq.l #DesktopData::FOLDERS,d0
    movea.l a5,a1
    move.w d7,d2
    muls #FolderRecord::SIZE,d2
    adda.l d2,a1
    move.l d0,[DesktopData::FOLDERS,a1]
    movea.l a5,a0
    move.w d7,d1
    muls #FolderRecord::SIZE,d1
    adda.l d1,a0
    move.l #0,[DesktopData::FOLDERS + FolderRecord::FILES,a0]
    subq.w #1,d7
    TestIndex:
    tst.w d7
    bge RepeatSetFolders

    ; The loop has given the last record a next one that isn't there, so that is cleared.
    lea [DesktopData::FOLDERS,a5],a0
    move.l a0,[DesktopData::FREE_FOLDER,a5]
    clr.l [DesktopData::USED_FOLDER,a5]
    clr.l [DesktopData::FOLDERS + 4 * FolderRecord::SIZE + FolderRecord::NEXT,a5]
    ReturnGem SAVED_D7 | SAVED_A5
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
    beq TestIt3
    bra TestIt2
    RepeatTestIt:
    move.b [a5]+,[a3]+
    TestIt2:
    tst.b [a5]
    bne RepeatTestIt
    tst.b [a4]
    beq TestIt3
    move.b #BACKSLASH,[a3]+
    TestIt3:
    tst.b [a4]
    beq Answer
    bra TestIt4
    RepeatTestIt2:
    move.b [a4]+,[a3]+
    TestIt4:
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
    tst.b [a5]+
    beq DoCallDgetdrv
    cmpi.b #':',[a5]
    bne DoCallDgetdrv
    subq.l #1,a5
    move.b [a5],d0
    ext.w d0
    movea.l [Frame::DRIVE,a6],a1
    move.w d0,[a1]
    addq.l #2,a5
    cmpi.b #BACKSLASH,[a5]
    bne Skip
    addq.l #1,a5
    Skip:
    bra SetFrom
    DoCallDgetdrv:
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
    bne Skip2
    movea.l a5,a3
    Skip2:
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
    bne Skip3
    addq.l #1,a4
    Skip3:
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

;; Gives back the memory for the files of a <FolderRecord>.
.proc FreeFiles
    .enum Frame
        FILES = 8
    .endenum
    ; A5: the files.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::FILES,a6],a5
    tst.l [a5]
    beq Return
    move.l [a5],[a7]
    CallGem CallMfree, CallMfree2
    clr.l [a5]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Takes a <ListedFile>. For the first one it takes all free memory.
;; Out: d0 = its address, or 0 when there is none left
.proc TakeFileRecord
    .enum Frame
        LOCALS = -4
        FIRST = -4
    .endenum
    ; D7: the bytes.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    tst.l [a5]
    bne TestMostListed
    CallGem MeasureFreeMemory
    move.l d0,d7
    cmp.l #ListedFile::SIZE,d7
    blt Skip
    move.l d7,[a7]
    CallGem CallMalloc
    move.l d0,[a5]
    clr.w [DesktopData::LISTED,a5]
    move.l #ListedFile::SIZE,-[a7]
    move.l d7,-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.w d0,[DesktopData::MOST_LISTED,a5]
    bra TestMostListed
    Skip:
    bra Answer
    TestMostListed:
    move.w [DesktopData::LISTED,a5],d0
    cmp.w [DesktopData::MOST_LISTED,a5],d0
    bcc Answer
    move.l [a5],[Frame::FIRST,a6]
    move.w [DesktopData::LISTED,a5],d0
    mulu #ListedFile::SIZE,d0
    add.l [Frame::FIRST,a6],d0
    addq.w #1,[DesktopData::LISTED,a5]
    bra Return
    Answer:
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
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
    CallNearest TakeFolderRecord
    movea.l d0,a5
    move.l a5,d0
    beq Answer
    pea [FolderRecord::PATH,a5]
    move.l [Frame::KIND,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    CallNear MakePath
    adda.w #18,a7
    tst.w d0
    beq Answer
    move.w [Frame::ATTRIBUTES,a6],[FolderRecord::ATTRIBUTES,a5]
    move.l a5,d0
    bra Return
    Answer:
    clr.l d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Gives a <FolderRecord> and the memory for its files back.
.proc FreeFolderRecord
    .enum Frame
        FOLDER = 8
    .endenum
    ; A4: the link.
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::FOLDER,a6],a5
    movea.l [DesktopState],a3
    move.l a5,[a7]
    addi.l #FolderRecord::FILES,[a7]
    CallNear FreeFiles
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

;; Sorts the files of a directory, folders first, and links them in this order.
;; Out: d0 = the first <ListedFile>
.proc SortFiles
    .enum Frame
        LOCALS = -$2E
        ORDER = -$2E
        SAVED = -$2C
        FIRST = -4
        COUNT = 8
        FILES = $A
    .endenum
    ; D7: the number of files. D6: the place in the list. D5: the one it is compared with. D4: how far the two are from
    ; each other. A5: a <ListedFile>.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]

    ; With a number of -1 the files in the list are counted first, and their addresses noted.
    move.w [Frame::COUNT,a6],d7
    cmp.w #-1,d7
    bne TestCount2
    clr.w d7
    movea.l [Frame::FILES,a6],a5
    bra TestCount
    RepeatSetByNumber:
    move.w d7,d0
    muls #ListedFile::SIZE,d0
    add.l [Frame::FILES,a6],d0
    movea.l d0,a0
    move.l a5,[ListedFile::BY_NUMBER,a0]
    addq.w #1,d7
    movea.l [a5],a5
    TestCount:
    move.l a5,d0
    bne RepeatSetByNumber
    TestCount2:
    tst.w d7
    bne SetStep
    move.l [Frame::FILES,a6],d0
    bra.w Return

    ; It is Shell's method: the files that are half the number of all from each other are sorted first, then those with
    ; half that distance, down to neighbors.
    SetStep:
    move.w d7,d4
    ext.l d4
    divs #2,d4
    bra.w TestStep
    RepeatSetPlace:
    move.w d4,d6
    bra.w TestCount3
    RepeatSetLow:
    move.w d6,d5
    sub.w d4,d5
    bra.w TestLow
    RepeatUseByNumber:
    movea.l [Frame::FILES,a6],a0
    move.w d5,d1
    muls #ListedFile::SIZE,d1
    movea.l [ListedFile::BY_NUMBER,a0,d1.l],a0
    move.b [9,a0],d0
    ext.w d0
    move.w d5,d1
    add.w d4,d1
    muls #ListedFile::SIZE,d1
    add.l [Frame::FILES,a6],d1
    movea.l d1,a1
    movea.l [ListedFile::BY_NUMBER,a1],a1
    move.b [9,a1],d1
    ext.w d1
    eor.w d1,d0
    and.w #$10,d0
    beq DoCompareFiles
    movea.l [Frame::FILES,a6],a0
    move.w d5,d1
    muls #ListedFile::SIZE,d1
    movea.l [ListedFile::BY_NUMBER,a0,d1.l],a0
    btst #4,[9,a0]
    beq SetOrder
    moveq #-1,d0
    bra SetOrder2
    SetOrder:
    moveq #1,d0
    SetOrder2:
    move.w d0,[Frame::ORDER,a6]
    bra TestOrder
    DoCompareFiles:
    movea.l [DesktopState],a0
    move.w [DesktopData::SORT_ORDER,a0],[a7]
    movea.l [Frame::FILES,a6],a0
    move.w d5,d1
    add.w d4,d1
    muls #ListedFile::SIZE,d1
    move.l [ListedFile::BY_NUMBER,a0,d1.l],-[a7]
    movea.l [Frame::FILES,a6],a0
    move.w d5,d1
    muls #ListedFile::SIZE,d1
    move.l [ListedFile::BY_NUMBER,a0,d1.l],-[a7]
    CallNear CompareFiles
    addq.l #8,a7
    move.w d0,[Frame::ORDER,a6]
    TestOrder:
    tst.w [Frame::ORDER,a6]
    ble StepPlace
    move.w d5,d0
    muls #ListedFile::SIZE,d0
    add.l [Frame::FILES,a6],d0
    movea.l d0,a0
    movea.l [ListedFile::BY_NUMBER,a0],a5
    move.w d5,d0
    muls #ListedFile::SIZE,d0
    add.l [Frame::FILES,a6],d0
    movea.l d0,a0
    move.w d5,d1
    add.w d4,d1
    muls #ListedFile::SIZE,d1
    add.l [Frame::FILES,a6],d1
    movea.l d1,a1
    move.l [ListedFile::BY_NUMBER,a1],[ListedFile::BY_NUMBER,a0]
    move.w d5,d0
    add.w d4,d0
    muls #ListedFile::SIZE,d0
    add.l [Frame::FILES,a6],d0
    movea.l d0,a0
    move.l a5,[ListedFile::BY_NUMBER,a0]
    sub.w d4,d5
    TestLow:
    tst.w d5
    bge.w RepeatUseByNumber
    StepPlace:
    addq.w #1,d6
    TestCount3:
    cmp.w d7,d6
    blt.w RepeatSetLow
    ext.l d4
    divs #2,d4
    TestStep:
    tst.w d4
    bgt.w RepeatSetPlace

    ; The files are linked in the order that the addresses have now.
    clr.l [Frame::FIRST,a6]
    lea [Frame::FIRST,a6],a5
    clr.w d6
    bra TestCount4
    RepeatSetNext:
    move.w d6,d0
    muls #ListedFile::SIZE,d0
    add.l [Frame::FILES,a6],d0
    movea.l d0,a0
    move.l [ListedFile::BY_NUMBER,a0],[a5]
    move.w d6,d0
    muls #ListedFile::SIZE,d0
    add.l [Frame::FILES,a6],d0
    movea.l d0,a0
    movea.l [ListedFile::BY_NUMBER,a0],a5
    addq.w #1,d6
    TestCount4:
    cmp.w d7,d6
    blt RepeatSetNext
    clr.l [a5]

    ; The first file's record changes places with the one at the block's start, so that <FolderRecord::FILES> is the
    ; block's address too, and the two links to them follow.
    pea [Frame::SAVED,a6]
    move.l [Frame::FIRST,a6],-[a7]
    move.w #ListedFile::SIZE,-[a7]
    CallGem CopyCountedBytes
    adda.w #10,a7
    move.l [Frame::FIRST,a6],[a7]
    move.l [Frame::FILES,a6],-[a7]
    move.w #ListedFile::SIZE,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    move.l [Frame::FILES,a6],[a7]
    pea [Frame::SAVED,a6]
    move.w #ListedFile::SIZE,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    clr.w d6
    bra TestCount5
    RepeatTestFiles:
    movea.l [Frame::FILES,a6],a0
    move.w d6,d1
    muls #ListedFile::SIZE,d1
    move.l [ListedFile::NEXT,a0,d1.l],d0
    cmp.l [Frame::FILES,a6],d0
    bne TestFirst
    move.w d6,d0
    muls #ListedFile::SIZE,d0
    add.l [Frame::FILES,a6],d0
    movea.l d0,a0
    move.l [Frame::FIRST,a6],[a0]
    bra StepPlace2
    TestFirst:
    movea.l [Frame::FILES,a6],a0
    move.w d6,d1
    muls #ListedFile::SIZE,d1
    move.l [ListedFile::NEXT,a0,d1.l],d0
    cmp.l [Frame::FIRST,a6],d0
    bne StepPlace2
    move.w d6,d0
    muls #ListedFile::SIZE,d0
    add.l [Frame::FILES,a6],d0
    movea.l d0,a0
    move.l [Frame::FILES,a6],[a0]
    StepPlace2:
    addq.w #1,d6
    TestCount5:
    cmp.w d7,d6
    blt RepeatTestFiles
    move.l [Frame::FILES,a6],d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Reads the files and folders of a directory and sorts them. Hidden files and those of the system are left out, as are
;; the two entries of the folder itself and the one above it.
;; Out: d0 = what the last GEMDOS call has returned, or <NO_RECORDS_LEFT> when there was no memory for even one file.
;;   When there was some, but not for all, nothing tells of it.
.proc ReadFolder
    .enum Frame
        LOCALS = -4
        FIRST = -4
        FOLDER = 8
    .endenum
    ; A5: the <FolderRecord>. A4: the last <ListedFile>. A3: <DesktopData>. D5: whether it is the cartridge. D7: what
    ; `Fsfirst` or `Fsnext` has returned: not 0 while there are files.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::FOLDER,a6],a5
    cmpi.b #'c',[FolderRecord::PATH,a5]
    bne SetIsCartridge
    moveq #1,d5
    bra ClearFileCount
    SetIsCartridge:
    clr.w d5
    ClearFileCount:
    movea.l [DesktopState],a3
    clr.w [FolderRecord::FILE_COUNT,a5]
    clr.l [FolderRecord::BYTES,a5]
    move.l a5,[a7]
    addi.l #FolderRecord::FILES,[a7]
    CallNear FreeFiles
    suba.l a4,a4
    tst.w d5
    beq DoCallFsetdta
    move.w [FolderRecord::ATTRIBUTES,a5],[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::FOUND_ADDRESS,a0],-[a7]
    CallGem FindFirstCartridge
    addq.l #4,a7
    move.w d0,d7
    bra Skip
    DoCallFsetdta:
    movea.l [DesktopState],a0
    move.l [DesktopData::FOUND_ADDRESS,a0],[a7]
    CallGem CallFsetdta
    move.w [FolderRecord::ATTRIBUTES,a5],[a7]
    pea [FolderRecord::PATH,a5]
    CallGem CallFsfirst
    addq.l #4,a7
    move.w d0,d7
    Skip:
    bra.w TestGoesOn

    ; The names `.` and `..`, and what is hidden or belongs to the system.
    RepeatTestName:
    movea.l [DesktopState],a0
    cmpi.b #'.',[DesktopData::FOUND + FileMatch::NAME,a0]
    bne DoTakeFileRecord
    movea.l [DesktopState],a0
    cmpi.b #'.',[DesktopData::FOUND + FileMatch::NAME + 1,a0]
    beq TestIsCartridge
    movea.l [DesktopState],a0
    tst.b [DesktopData::FOUND + FileMatch::NAME + 1,a0]
    beq TestIsCartridge
    DoTakeFileRecord:
    movea.l [DesktopState],a0
    move.b [DesktopData::FOUND + FileMatch::ATTRIBUTES,a0],d0
    ext.w d0
    and.w #HIDDEN | SYSTEM_FILE,d0
    bne TestIsCartridge
    CallNear TakeFileRecord
    movea.l d0,a4
    move.l a4,d0
    bne DoCopyCountedBytes
    clr.w d7
    move.w #NO_RECORDS_LEFT,[GemdosAnswer]
    bra TestFileCount
    DoCopyCountedBytes:
    pea [8,a4]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::FOUND + FileMatch::WANTED,[a7]
    move.w #FileMatch::SIZE - FileMatch::ATTRIBUTES,-[a7]
    CallGem CopyCountedBytes
    adda.w #10,a7
    move.l [ListedFile::BYTES,a4],d0
    add.l d0,[FolderRecord::BYTES,a5]
    move.l a4,[ListedFile::BY_NUMBER,a4]
    tst.w [FolderRecord::FILE_COUNT,a5]
    bne StepFileCount
    move.l a4,[FolderRecord::FILES,a5]
    StepFileCount:
    addq.w #1,[FolderRecord::FILE_COUNT,a5]
    TestIsCartridge:
    tst.w d5
    beq DoCallFsnext
    CallGem FindNextCartridge
    move.w d0,d7
    bra TestGoesOn
    DoCallFsnext:
    CallGem CallFsnext
    move.w d0,d7
    TestGoesOn:
    tst.w d7
    bne.w RepeatTestName

    ; The files are sorted, and the memory that they do not need is given back.
    TestFileCount:
    tst.w [FolderRecord::FILE_COUNT,a5]
    beq TestFiles
    move.l [FolderRecord::FILES,a5],[a7]
    move.w [FolderRecord::FILE_COUNT,a5],-[a7]
    CallNear SortFiles
    addq.l #2,a7
    move.l d0,[FolderRecord::FILES,a5]
    move.l [a3],[Frame::FIRST,a6]
    clr.l d6
    move.w [DesktopData::LISTED,a3],d6
    move.l #ListedFile::SIZE,-[a7]
    move.l d6,-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,d6
    add.l [Frame::FIRST,a6],d6
    sub.l [a3],d6
    move.l d6,[a7]
    move.l [a3],-[a7]
    clr.w -[a7]
    move.w #GEMDOS_MSHRINK,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    bra DoStartListing
    TestFiles:
    tst.l [FolderRecord::FILES,a5]
    beq ClearFiles
    move.l [FolderRecord::FILES,a5],[a7]
    CallGem CallMfree, CallMfree2
    ClearFiles:
    clr.l [FolderRecord::FILES,a5]
    DoStartListing:
    CallNear StartListing
    move.w [GemdosAnswer],d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
