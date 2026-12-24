; retrocore: style=strict
;; TOS 1.04: THE DESKTOP'S WORK WITH FILES
;;
;; Counting, deleting, copying and moving files and folders, and what is shown meanwhile. Paths end with a pattern, as
;; in `A:\TEXTS\*.*`, and the routines replace the pattern with names and put it back. Tos.asm describes the system as a
;; whole.

;; Finds the last backslash of a path. There has to be one.
;; Out: d0 = its address
.proc FindLastSlash
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    bra TestIt
    RepeatTestIt:
    addq.l #1,a5
    TestIt:
    tst.b [a5]
    bne RepeatTestIt
    bra TestIt2
    RepeatTestIt2:
    subq.l #1,a5
    TestIt2:
    cmpi.b #BACKSLASH,[a5]
    bne RepeatTestIt2
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Ends a dialog: the place it was at will be drawn again.
.proc HideDialog
    .enum Frame
        LOCALS = -$C
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        TREE = 8
    .endenum
    link a6,#Frame::LOCALS
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialogAndYield
    adda.w #20,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.w #3,-[a7]
    CallGem PrepareDialogAndYield
    adda.w #16,a7
    ReturnGem 0
.endproc

;; Puts a dialog into the middle of the screen and draws it.
.proc ShowDialog
    .enum Frame
        LOCALS = -$C
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        TREE = 8
    .endenum
    link a6,#Frame::LOCALS
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialogAndYield
    adda.w #20,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.w -[a7]
    CallGem PrepareDialogAndYield
    adda.w #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    adda.w #14,a7
    ReturnGem 0
.endproc

;; Draws one object of a dialog again.
.proc ShowDialogObject
    .enum Frame
        LOCALS = -$C
        X = -8
        Y = -6
        SIZE = -4
        TREE = 8
        OBJECT = $C
    .endenum
    link a6,#Frame::LOCALS
    move.w #4,[a7]
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    pea [Frame::X,a6]
    CallGem CopyWordsDown
    addq.l #8,a7
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindObjectPlaceAndYield
    adda.w #14,a7
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    clr.w -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    adda.w #16,a7
    ReturnGem 0
.endproc

;; The same as <ShowDialogObject>, but without letting other processes run.
.proc ShowProgressObject
    .enum Frame
        LOCALS = -$C
        X = -8
        Y = -6
        TREE = 8
        OBJECT = $C
    .endenum
    link a6,#Frame::LOCALS
    move.w #4,[a7]
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    pea [Frame::X,a6]
    CallGem CopyWordsDown
    addq.l #8,a7
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindObjectPlace
    adda.w #14,a7
    move.l a6,[a7]
    subq.l #8,[a7]
    CallGem SetDrawingArea
    clr.w [a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Replaces a path's pattern, from its first `*` on, by a name.
.proc PutNameIntoPath
    .enum Frame
        PATH = 8
        NAME = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    bra TestIt
    RepeatTestIt:
    addq.l #1,a5
    TestIt:
    cmpi.b #'*',[a5]
    bne RepeatTestIt
    move.l a5,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Replaces the name at the end of a path by the pattern `*.*`.
.proc PutPatternIntoPath
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    move.l a5,[a7]
    CallNear FindLastSlash
    movea.l d0,a5
    move.l a5,[a7]
    move.l #FolderPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Takes the last name of a path and spreads it to the 8 and 3 places of a dialog.
.proc GetFormName
    .enum Frame
        PATH = 8
        NAME = $C
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    movea.l [Frame::NAME,a6],a4
    movea.l [DesktopState],a3
    move.l a5,[a7]
    CallNear FindLastSlash
    movea.l d0,a5
    addq.l #1,a5
    pea [DesktopData::PLAIN_NAME,a3]
    move.l a5,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    move.l a4,[a7]
    pea [DesktopData::PLAIN_NAME,a3]
    CallGem SplitFileName
    addq.l #4,a7
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Shows an alert when the last GEMDOS call has failed. The answers from -1 to -31 show none, as <TakeErrorRoutine>'s
;; alerts have told of them already, and those from 0 on, some of which the calls here leave for the AES, show none
;; either.
;; Out: d0 = 1 when the call was right, and 0 when it has failed
.proc CheckGemdosAnswer
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    tst.w [GemdosFailed]
    beq Answer
    cmpi.w #NO_ACCESS_ERROR,[GemdosAnswer]
    bne TestGemdosAnswer
    clr.l [a7]
    move.l #1 << 16 | DesktopText::BAD_COPY,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra Skip
    TestGemdosAnswer:
    cmpi.w #-$20,[GemdosAnswer]
    bgt Skip

    ; The AES's numbers of the errors are other ones: GEMDOS's number, made positive, less 31.
    move.w [GemdosAnswer],d0
    not.w d0
    move.w d0,[a7]
    addi.w #-$1E,[a7]
    CallGem ShowGemdosErrorAndYield
    Skip:
    clr.w d0
    bra Return
    Answer:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Prepares <WorkOnFiles>: starts counting at 0, or shows what is to be done and waits for the button, if the
;; preferences want that. For copying and moving it takes the largest free piece of memory.
;; Out: d0 = 1 to begin, and 0 when there is no memory or the user doesn't want it
.proc StartFileWork
    .enum Frame
        LOCALS = -$E
        FOLDERS = -$E
        FILES = -$A
        TITLE_NUMBER = -6
        TITLE = -4
        WORK = 8
        FILE_COUNT = $12
        FOLDER_COUNT = $16
    .endenum
    ; D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    clr.l d7
    clr.l [DesktopData::COPY_BUFFER,a5]
    clr.w [DesktopData::SHOWS_PROGRESS,a5]
    clr.w [DesktopData::SHOWED_CONFLICT,a5]
    movea.l [Frame::FILE_COUNT,a6],a0
    move.w [a0],d0
    swap d0
    clr.w d0
    swap d0
    move.l d0,[DesktopData::FILE_COUNT,a5]
    movea.l [Frame::FOLDER_COUNT,a6],a0
    move.w [a0],d0
    swap d0
    clr.w d0
    swap d0
    move.l d0,[DesktopData::FOLDER_COUNT,a5]
    move.w [Frame::WORK,a6],d0
    bra.w ChooseWork
    StartCounting:
    clr.l [DesktopData::FILE_COUNT,a5]
    clr.l [DesktopData::FOLDER_COUNT,a5]
    clr.l [DesktopData::BYTE_COUNT,a5]
    bra.w ShowWork
    PrepareMove:
    move.w #DesktopText::MOVES,[Frame::TITLE_NUMBER,a6]
    tst.w [DesktopData::ASKS_TO_COPY,a5]
    bne AsksForMove
    tst.w [DesktopData::ASKS_TO_DELETE,a5]
    beq Skip
    AsksForMove:
    move.w #1,[DesktopData::SHOWS_PROGRESS,a5]
    Skip:
    bra TakeBuffer
    PrepareCopy:
    move.w #DesktopText::COPIES,[Frame::TITLE_NUMBER,a6]
    tst.w [DesktopData::ASKS_TO_COPY,a5]
    beq TakeBuffer
    move.w #1,[DesktopData::SHOWS_PROGRESS,a5]
    TakeBuffer:
    CallGem MeasureFreeMemory
    move.l d0,[DesktopData::COPY_BYTES,a5]
    tst.l [DesktopData::COPY_BYTES,a5]
    bne DoCallMalloc
    move.w #DesktopText::OUT_OF_MEMORY,[a7]
    CallGem ShowPlainAlert
    clr.w d0
    bra.w Return
    DoCallMalloc:
    move.l [DesktopData::COPY_BYTES,a5],[a7]
    CallGem CallMalloc
    move.l d0,[DesktopData::COPY_BUFFER,a5]
    bra ShowWork
    PrepareDelete:
    move.w #DesktopText::DELETES,[Frame::TITLE_NUMBER,a6]
    tst.w [DesktopData::ASKS_TO_DELETE,a5]
    beq Skip2
    move.w #1,[DesktopData::SHOWS_PROGRESS,a5]
    Skip2:
    bra ShowWork
    ChooseWork:
    tst.w d0
    BranchOver beq, StartCounting
    cmp.w #1,d0
    beq PrepareDelete
    cmp.w #FileWork::COPY,d0
    beq PrepareCopy
    cmp.w #FileWork::MOVE,d0
    BranchOver beq, PrepareMove

    ; The dialog has the totals that were counted, and its names of the file and the folder are hidden until the work
    ; starts.
    ShowWork:
    tst.w [DesktopData::SHOWS_PROGRESS,a5]
    beq.w Answer
    move.l [DesktopData::COPY_TREE,a5],d7
    pea [Frame::TITLE,a6]
    move.w [Frame::TITLE_NUMBER,a6],-[a7]
    move.w #TEXT_RESOURCE,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    movea.l #$B4,a0
    movea.l [0,a0,d7.l],a0
    move.l [Frame::TITLE,a6],[a0]
    movea.l [Frame::FILE_COUNT,a6],a0
    move.w [a0],d0
    swap d0
    clr.w d0
    swap d0
    move.l d0,[Frame::FILES,a6]
    movea.l [Frame::FOLDER_COUNT,a6],a0
    move.w [a0],d0
    swap d0
    clr.w d0
    swap d0
    move.l d0,[Frame::FOLDERS,a6]
    clr.w [a7]
    move.w #CopyDialog::FILES,-[a7]
    move.l d7,-[a7]
    pea [DesktopData::FILES_TEXT,a5]
    pea [Frame::FILES,a6]
    CallGem PutIntoDialog
    adda.w #14,a7
    clr.w [a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    move.l d7,-[a7]
    pea [DesktopData::FOLDERS_TEXT,a5]
    pea [Frame::FOLDERS,a6]
    CallGem PutIntoDialog
    adda.w #14,a7
    move.l #NoText2,[a7]
    move.w #CopyDialog::FILE,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l #NoText3,[a7]
    move.w #CopyDialog::FOLDER,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    movea.l d7,a0
    adda.l #CopyDialog::FILE * ScreenObject::SIZE + ScreenObject::FLAGS,a0
    move.w #128,[a0]
    movea.l d7,a0
    adda.l #CopyDialog::FOLDER * ScreenObject::SIZE + ScreenObject::FLAGS,a0
    move.w #128,[a0]
    move.l d7,[a7]
    CallNear ShowDialog
    movea.l d7,a0
    adda.l #CopyDialog::FILE * ScreenObject::SIZE + ScreenObject::FLAGS,a0
    clr.w [a0]
    movea.l d7,a0
    adda.l #CopyDialog::FOLDER * ScreenObject::SIZE + ScreenObject::FLAGS,a0
    clr.w [a0]
    move.w #-1,[a7]
    move.l d7,-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    move.w #CopyDialog::CANCEL,[a7]
    move.w #CopyDialog::OK,-[a7]
    move.l d7,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    tst.w d0
    bne Answer
    clr.w d0
    bra Return
    Answer:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Counts, deletes, copies or moves the selected files and folders of a list. With the key Control, copying becomes
;; moving.
;;
;; A fault: when counting, a file that is selected itself, and not in a folder, adds the bytes of whatever a search has
;; found last. Nothing uses this total.
;; Out: d0 = 1 when all was done, and 0 when it was stopped or has failed on the way. It has no meaning, being the
;;   caller's D6, when <StartFileWork> says no or nothing is selected. For counting, the last three arguments' addresses
;;   get the totals.
.proc WorkOnFiles
    .enum Frame
        WORK = 8
        SOURCE = $A
        FILES = $E
        TARGET = $12
        FILE_COUNT = $16
        FOLDER_COUNT = $1A
        BYTE_COUNT = $1E
    .endenum
    ; A5: the <ListedFile> records. A4: <DesktopData>. D6: whether it goes on. D7 isn't set, but given to
    ; <WorkOnFolder>, which doesn't use it.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::FILES,a6],a5
    movea.l [DesktopState],a4
    move.l #WorkSource,[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l #WorkTarget,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    btst #CONTROL_KEY,[HeldKeys + 1]
    beq SetWork
    cmpi.w #FileWork::COPY,[Frame::WORK,a6]
    bne SetWork
    moveq #3,d0
    bra SetWork2
    SetWork:
    move.w [Frame::WORK,a6],d0
    SetWork2:
    move.w d0,[Frame::WORK,a6]

    ; Each selected file or folder.
    move.l [Frame::FOLDER_COUNT,a6],[a7]
    move.l [Frame::FILE_COUNT,a6],-[a7]
    move.l #WorkTarget,-[a7]
    move.l #WorkSource,-[a7]
    move.w [Frame::WORK,a6],-[a7]
    CallNear StartFileWork
    adda.w #14,a7
    tst.w d0
    beq.w TestShowsProgress3
    move.w #1,[a7]
    CallGem ShowBusy
    bra.w TestShowsProgress2
    RepeatTestItem:
    cmpi.w #-1,[ListedFile::ITEM,a5]
    beq.w TestShowsProgress
    movea.l a4,a0
    move.w [ListedFile::ITEM,a5],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[DesktopData::ITEMS + ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    BranchOver beq, TestShowsProgress
    cmpi.b #FOLDER_ATTRIBUTE,[ListedFile::ATTRIBUTES,a5]
    bne DoWorkOnFile
    pea [ListedFile::NAME,a5]
    move.l #WorkSource,-[a7]
    CallNear PutFolderIntoPath
    addq.l #8,a7
    move.l [Frame::FOLDER_COUNT,a6],[a7]
    move.l [Frame::FILE_COUNT,a6],-[a7]
    move.l #WorkTarget,-[a7]
    move.l #WorkSource,-[a7]
    move.l d7,-[a7]
    move.w [Frame::WORK,a6],-[a7]
    CallNear WorkOnFolder
    adda.w #18,a7
    move.w d0,d6
    move.l #WorkSource,[a7]
    CallNear LeaveFolder
    bra TestGoesOn
    DoWorkOnFile:
    move.l [ListedFile::TIME,a5],-[a7]
    move.b [ListedFile::ATTRIBUTES,a5],d0
    ext.w d0
    move.w d0,-[a7]
    pea [ListedFile::NAME,a5]
    move.l #WorkTarget,-[a7]
    move.l #WorkSource,-[a7]
    move.w [Frame::WORK,a6],-[a7]
    CallNear WorkOnFile
    adda.w #20,a7
    move.w d0,d6
    TestGoesOn:
    tst.w d6
    beq TestShowsProgress3
    TestShowsProgress:
    movea.l [a5],a5
    TestShowsProgress2:
    move.l a5,d0
    bne.w RepeatTestItem

    ; The dialogs are taken away, the totals are told, and the memory is given back.
    TestShowsProgress3:
    tst.w [DesktopData::SHOWS_PROGRESS,a4]
    beq TestShowedConflict
    move.l [DesktopData::COPY_TREE,a4],[a7]
    CallNear HideDialog
    bra UseWork
    TestShowedConflict:
    tst.w [DesktopData::SHOWED_CONFLICT,a4]
    beq UseWork
    move.l [DesktopData::CONFLICT_TREE,a4],[a7]
    CallNear HideDialog
    UseWork:
    move.w [Frame::WORK,a6],d0
    bra TestIt
    RepeatUseByteCount:
    move.l [DesktopData::FILE_COUNT,a4],d0
    movea.l [Frame::FILE_COUNT,a6],a1
    move.w d0,[a1]
    move.l [DesktopData::FOLDER_COUNT,a4],d0
    movea.l [Frame::FOLDER_COUNT,a6],a1
    move.w d0,[a1]
    movea.l [Frame::BYTE_COUNT,a6],a0
    move.l [DesktopData::BYTE_COUNT,a4],[a0]
    bra DoShowBusy
    RepeatTestCopyBuffer:
    tst.l [DesktopData::COPY_BUFFER,a4]
    beq Skip
    move.l [DesktopData::COPY_BUFFER,a4],[a7]
    CallGem CallMfree, CallMfree2
    Skip:
    bra DoShowBusy
    TestIt:
    tst.w d0
    beq RepeatUseByteCount
    cmp.w #FileWork::COPY,d0
    beq RepeatTestCopyBuffer
    cmp.w #FileWork::MOVE,d0
    beq RepeatTestCopyBuffer
    DoShowBusy:
    clr.w [a7]
    CallGem ShowBusy
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Does the work for a folder with all that is in it. It goes down into a folder as it comes to it, and deletes a folder
;; after its files. A search for each depth is kept in <DesktopData::SEARCHES>.
;; Out: d0 = 1 when all was done, and 0 when it was stopped or has failed
.proc WorkOnFolder
    .enum Frame
        LOCALS = -$18
        DESKTOP = -$18
        PLACE = -$14
        NEW_NAME = -$10
        WORK = 8
        UNUSED = $A
        SOURCE = $E
        TARGET = $12
        FILE_COUNT = $16
        FOLDER_COUNT = $1A
    .endenum
    ; A5, A4: the two paths. A3: a place in a path. D6: how deep it is. D5: the answer. D7: a call's answer.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::SOURCE,a6],a5
    movea.l [Frame::TARGET,a6],a4
    clr.w d5
    move.l [DesktopState],[Frame::DESKTOP,a6]

    ; The name of the folder in hand.
    clr.w d6
    move.l a5,[a7]
    CallNear FindLastSlash
    movea.l d0,a3
    move.l a3,[Frame::PLACE,a6]
    movea.l a3,a0
    clr.b [a0]
    subq.l #1,a3
    bra DoCopyTextToEnd
    RepeatTestFiles:
    movea.l a3,a0
    cmpi.b #BACKSLASH,[a0]
    move sr,d0
    subq.l #1,a3
    move d0,ccr
    beq DoCopyTextToEnd2
    DoCopyTextToEnd:
    move.l a3,d0
    bne RepeatTestFiles
    DoCopyTextToEnd2:
    addq.l #2,a3
    move.l #NameNow,[a7]
    move.l a3,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [Frame::PLACE,a6],a0
    move.b #BACKSLASH,[a0]

    ; How deep the folder is, with the root as 0: in the source to count or delete, and one more than the target to copy
    ; or move.
    clr.w [FolderDepth]
    tst.w [Frame::WORK,a6]
    beq UseSource
    cmpi.w #FileWork::DELETE,[Frame::WORK,a6]
    bne SetPlace
    UseSource:
    move.l a5,[Frame::PLACE,a6]
    bra Skip
    SetPlace:
    move.l a4,[Frame::PLACE,a6]
    addq.w #1,[FolderDepth]
    Skip:
    bra TestFiles
    RepeatTestFiles2:
    movea.l [Frame::PLACE,a6],a0
    cmpi.b #BACKSLASH,[a0]
    move sr,d0
    addq.l #1,[Frame::PLACE,a6]
    move d0,ccr
    bne TestFiles
    addq.w #1,[FolderDepth]
    TestFiles:
    movea.l [Frame::PLACE,a6],a0
    tst.b [a0]
    bne RepeatTestFiles2
    subq.w #1,[FolderDepth]
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l a5,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; A new folder. The path can't be deeper than <FOLDER_DEPTH>.
    EnterFolder:
    cmpi.w #FOLDER_DEPTH,[FolderDepth]
    ble ChooseWork
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TOO_DEEP,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d5
    bra.w Return
    ChooseWork:
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES,[a7]
    CallGem CallFsetdta
    move.w [Frame::WORK,a6],d0
    bra.w ByWork
    CountFolder:
    movea.l [Frame::DESKTOP,a6],a0
    move.l [DesktopData::FOLDER_COUNT,a0],d0
    movea.l [Frame::DESKTOP,a6],a1
    addq.l #1,[DesktopData::FOLDER_COUNT,a1]
    bra.w FindFirst

    ; To copy, a folder of the name is made. When there is one already, the user is asked for another name, or to use
    ; the one that is there.
    MakeTheFolder:
    move.l #FolderNow,[a7]
    move.l #NameNow,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l #FolderNow,[a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallNear PutNameIntoPath
    addq.l #4,a7
    TestIfThere:
    move.w #HIDDEN_AND_FOLDERS,[a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    tst.w d0
    bne AskName
    cmpi.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    beq.w MakeIt
    CallNear CheckGemdosAnswer
    bra.w Return
    bra.w MakeIt
    AskName:
    pea [Frame::NEW_NAME,a6]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallNear AskForNewName
    addq.l #8,a7
    move.w d0,d7
    tst.w d7
    beq.w Return
    cmp.w #1,d7
    bne.w LeaveItOut
    tst.b [Frame::NEW_NAME,a6]
    beq AskName
    move.l #FolderNow,[a7]
    pea [Frame::NEW_NAME,a6]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq TryNewName

    ; With the same name, the files go into the folder that is there, unless that is the source itself.
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l #FolderPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallNear IsOutside
    addq.l #4,a7
    move.w d0,d7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallNear FindLastSlash
    movea.l d0,a3
    clr.b [a3]
    tst.w d7
    BranchOver beq, AskName
    bra.w FolderIsReady

    ; A fault: the new name is put into the path that the work has started with. For a folder inside a copied one, the
    ; new folder is therefore made at the top of the target, and what is copied after it goes there too.
    TryNewName:
    move.l #FolderNow,[a7]
    pea [Frame::NEW_NAME,a6]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l #FolderNow,[a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallNear PutNameIntoPath
    addq.l #4,a7
    bra.w TestIfThere
    bra MakeIt
    LeaveItOut:
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l #FolderPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    bra.w TellIt
    MakeIt:
    movea.l [Frame::DESKTOP,a6],a0
    move.l [DesktopData::FOLDER_COUNT,a0],d0
    movea.l [Frame::DESKTOP,a6],a1
    addq.l #1,[DesktopData::FOLDER_COUNT,a1]
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l #FolderPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    clr.w [a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallNear ShowProgress
    addq.l #4,a7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallNear FindLastSlash
    movea.l d0,a3
    clr.b [a3]
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CallDcreate
    cmpi.w #GEM_NO_ACCESS,[GemdosAnswer]
    bne FolderIsReady
    move.w #-$24,[GemdosAnswer]
    CallNear CheckGemdosAnswer
    tst.w d0
    beq.w Return
    FolderIsReady:
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l #FolderPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    bra FindFirst
    ByWork:
    tst.w d0
    beq.w CountFolder
    cmp.w #FileWork::COPY,d0
    beq.w MakeTheFolder
    cmp.w #FileWork::MOVE,d0
    beq.w MakeTheFolder
    FindFirst:
    move.w #EVERY_FILE,[a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    move.w d0,d7
    bra.w StartTest
    TestFound:
    tst.w d7
    bne TestKind
    cmpi.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    beq.w FolderIsDone
    CallNear CheckGemdosAnswer
    bra.w Return

    ; A folder in it is entered, but `.` and `..` are left out. A file is worked on.
    TestKind:
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    movea.l d0,a0
    btst #4,[DesktopData::SEARCHES + FileMatch::ATTRIBUTES,a0]
    beq DoTheFile
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    movea.l d0,a0
    cmpi.b #'.',[DesktopData::SEARCHES + FileMatch::NAME,a0]
    beq Skip2
    addq.w #1,d6
    move.l #NameNow,[a7]
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    move.l d0,-[a7]
    addi.l #DesktopData::SEARCHES + FileMatch::NAME,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    addq.w #1,[FolderDepth]
    move.l #NameNow,[a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallNear PutFolderIntoPath
    addq.l #4,a7
    bra.w EnterFolder
    Skip2:
    BranchOver bra, FindNext
    DoTheFile:
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    movea.l d0,a0
    move.w [DesktopData::SEARCHES + FileMatch::DATE,a0],[a7]
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    movea.l d0,a0
    move.w [DesktopData::SEARCHES + FileMatch::TIME,a0],-[a7]
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    movea.l d0,a0
    move.b [DesktopData::SEARCHES + FileMatch::ATTRIBUTES,a0],d0
    ext.w d0
    move.w d0,-[a7]
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    move.l d0,-[a7]
    addi.l #DesktopData::SEARCHES + FileMatch::NAME,[a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.w [Frame::WORK,a6],-[a7]
    CallNear WorkOnFile
    adda.w #18,a7
    tst.w d0
    beq.w Return
    FindNext:
    CallGem CallFsnext
    move.w d0,d7
    StartTest:
    bra.w TestFound

    ; At the folder's end, it is deleted when it was moved or is to be, and it isn't the root.
    FolderIsDone:
    cmpi.w #FileWork::DELETE,[Frame::WORK,a6]
    beq DoFindLastSlash
    cmpi.w #FileWork::MOVE,[Frame::WORK,a6]
    bne TellIt
    DoFindLastSlash:
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallNear FindLastSlash
    move.l d0,[Frame::PLACE,a6]
    movea.l [Frame::PLACE,a6],a0
    cmpi.b #':',[-1,a0]
    beq TellIt
    movea.l [Frame::PLACE,a6],a0
    clr.b [a0]
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CallDdelete
    movea.l [Frame::PLACE,a6],a0
    move.b #BACKSLASH,[a0]
    CallNear CheckGemdosAnswer
    tst.w d0
    beq.w Return
    TellIt:
    move.w [Frame::WORK,a6],d0
    bra ChooseTelling
    TellCopy:
    clr.w [a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallNear ShowProgress
    addq.l #4,a7
    tst.w d0
    beq.w Return
    bra GoUp
    TellDelete:
    clr.w [a7]
    move.l [Frame::DESKTOP,a6],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallNear ShowProgress
    addq.l #4,a7
    tst.w d0
    BranchOver beq, Return
    bra GoUp
    ChooseTelling:
    cmp.w #1,d0
    beq TellDelete
    cmp.w #FileWork::COPY,d0
    beq TellCopy
    cmp.w #FileWork::MOVE,d0
    beq TellCopy

    ; Back to the folder above, to go on with its search.
    GoUp:
    tst.w d6
    beq AllDone
    cmpi.w #FileWork::COPY,[Frame::WORK,a6]
    beq LeaveTarget
    cmpi.w #FileWork::MOVE,[Frame::WORK,a6]
    bne LeaveSource
    LeaveTarget:
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallNear LeaveFolder
    LeaveSource:
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallNear LeaveFolder
    subq.w #1,d6
    subq.w #1,[FolderDepth]
    move.w [FolderDepth],d0
    muls #FileMatch::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES,[a7]
    CallGem CallFsetdta
    bra.w FindNext
    bra Return
    AllDone:
    moveq #1,d5
    Return:
    move.w d5,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Counts, deletes, copies or moves a file. To move it, a new name is enough when both places are on the same drive, and
;; otherwise it is copied and the old one deleted.
;;
;; For a file with the same name at the new place, the user can give another name, or leave it as it is to write over
;; that file. A file isn't copied onto itself.
;;
;; A fault: a file that fills the buffer exactly, once or several times, is copied whole, but the answer is 0, as the
;; last read gives no bytes. So the copy doesn't get the file's time, the work stops, and a file that was to be moved
;; stays where it was too.
;; Out: d0 = 1 to go on, and 0 when it was stopped or has failed
.proc WorkOnFile
    .enum Frame
        LOCALS = -$28
        PLACE = -$28
        NEW_NAME = -$24
        OLD_NAME = -$14
        WRITTEN = -4
        WORK = 8
        SOURCE = $A
        TARGET = $E
        NAME = $12
        ATTRIBUTES = $16
        TIME = $18
    .endenum
    ; A5, A4: the two paths. D5, D6: the handles. D4: the bytes read. D3: the answer. D7: the user's choice about the
    ; name.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a3-a5,-[a7]
    moveq #1,d7
    movea.l [Frame::SOURCE,a6],a5
    movea.l [Frame::TARGET,a6],a4
    movea.l [DesktopState],a3
    tst.w [Frame::WORK,a6]
    bne PutNames
    addq.l #1,[DesktopData::FILE_COUNT,a3]
    movea.l a3,a0
    move.w [FolderDepth],d1
    muls #FileMatch::SIZE,d1
    adda.l d1,a0
    move.l [DesktopData::SEARCHES + FileMatch::BYTES,a0],d0
    add.l d0,[DesktopData::BYTE_COUNT,a3]
    moveq #1,d0
    bra.w Return
    PutNames:
    move.l [Frame::NAME,a6],[a7]
    move.l a5,-[a7]
    CallNear PutNameIntoPath
    addq.l #4,a7
    cmpi.w #FileWork::DELETE,[Frame::WORK,a6]
    beq SetAnswer
    move.l [Frame::NAME,a6],[a7]
    move.l a4,-[a7]
    CallNear PutNameIntoPath
    addq.l #4,a7
    pea [Frame::OLD_NAME,a6]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    SetAnswer:
    clr.w d3
    move.w [Frame::WORK,a6],d0
    bra.w ChooseWork
    DeleteIt:
    move.w #1,[a7]
    move.l a5,-[a7]
    CallNear ShowProgress
    addq.l #4,a7
    tst.w d0
    beq.w AfterWork
    move.l a5,[a7]
    CallGem CallFdelete
    cmpi.w #-$24,[GemdosAnswer]
    bne TestError
    moveq #1,d3
    move.w #GEM_NO_ACCESS,[a7]
    CallGem ShowGemdosErrorAndYield
    bra Skip
    TestError:
    CallNear CheckGemdosAnswer
    tst.w d0
    beq Skip
    moveq #1,d3
    Skip:
    bra.w AfterWork
    MoveIt:
    move.b [a5],d0
    ext.w d0
    cmp.b [a4],d0
    bne CopyIt
    move.w #1,[a7]
    move.l a4,-[a7]
    CallNear ShowProgress
    addq.l #4,a7
    tst.w d0
    beq.w AfterWork
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem CallFrename
    addq.l #4,a7
    tst.w [GemdosFailed]
    bne TestGemdosAnswer
    moveq #1,d3
    bra.w PutPatterns
    TestGemdosAnswer:
    cmpi.w #-$24,[GemdosAnswer]
    beq OpenSource
    CallNear CheckGemdosAnswer
    bra.w PutPatterns
    CopyIt:
    move.w #1,[a7]
    move.l a4,-[a7]
    CallNear ShowProgress
    addq.l #4,a7
    tst.w d0
    beq.w AfterWork
    OpenSource:
    clr.w [a7]
    move.l a5,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d5
    CallNear CheckGemdosAnswer
    tst.w d0
    beq.w AfterWork
    move.l [DesktopData::COPY_BUFFER,a3],[a7]
    move.l [DesktopData::COPY_BYTES,a3],-[a7]
    move.w d5,-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,d4
    CallNear CheckGemdosAnswer
    tst.w d0
    beq.w CloseSource

    ; A file of the name at the new place.
    TestIfThere:
    clr.w [a7]
    move.l a4,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d6
    tst.w [GemdosFailed]
    beq IsThere
    cmpi.w #GEM_NO_FILE,[GemdosAnswer]
    beq.w MakeTarget
    CallNear CheckGemdosAnswer
    bra.w CloseSource
    bra AskName
    IsThere:
    move.w d6,[a7]
    CallGem CallFclose
    AskName:
    tst.w [DesktopData::OVERWRITES,a3]
    bne KeepName
    pea [Frame::NEW_NAME,a6]
    move.l a4,-[a7]
    CallNear AskForNewName
    addq.l #8,a7
    move.w d0,d7
    beq.w CloseSource
    cmp.w #2,d7
    bne TestName
    moveq #1,d3
    bra.w CloseSource
    TestName:
    tst.b [Frame::NEW_NAME,a6]
    beq AskName
    bra TakeName
    KeepName:
    pea [Frame::NEW_NAME,a6]
    pea [Frame::OLD_NAME,a6]
    CallGem CopyTextToEnd
    addq.l #8,a7
    TakeName:
    move.l a4,[a7]
    CallNear FindLastSlash
    move.l d0,[Frame::PLACE,a6]
    move.l [Frame::PLACE,a6],[a7]
    addq.l #1,[a7]
    pea [Frame::NEW_NAME,a6]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a5,[a7]
    move.l a4,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq CompareName
    moveq #1,d3
    bra.w CloseSource
    CompareName:
    pea [Frame::OLD_NAME,a6]
    pea [Frame::NEW_NAME,a6]
    CallGem IsSameText
    addq.l #8,a7
    tst.w d0
    bne MakeTarget
    pea [Frame::OLD_NAME,a6]
    pea [Frame::NEW_NAME,a6]
    CallGem CopyTextToEnd
    addq.l #8,a7
    bra.w TestIfThere
    MakeTarget:
    move.w #1,[a7]
    move.l a4,-[a7]
    CallNear ShowProgress
    addq.l #4,a7
    tst.w d0
    beq.w CloseSource

    ; It is made without the write protection, which the copy doesn't get back.
    move.w [Frame::ATTRIBUTES,a6],[a7]
    andi.w #~READ_ONLY_ATTRIBUTE,[a7]
    move.l a4,-[a7]
    CallGem CallFcreate
    addq.l #4,a7
    move.w d0,d6
    CallNear CheckGemdosAnswer
    tst.w d0
    beq.w CloseSource
    addq.l #1,[DesktopData::FILE_COUNT,a3]
    WriteBytes:
    move.l [DesktopData::COPY_BUFFER,a3],[a7]
    move.l d4,-[a7]
    move.w d6,-[a7]
    move.w #GEMDOS_FWRITE,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,[Frame::WRITTEN,a6]
    CallNear CheckGemdosAnswer
    tst.w d0
    BranchOver beq, CloseTarget
    cmp.l [Frame::WRITTEN,a6],d4
    beq TestLast
    clr.l [a7]
    move.l #1 << 16 | DesktopText::DISK_FULL,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d6,[a7]
    CallGem CallFclose
    move.l a4,[a7]
    CallGem CallFdelete
    CallNear CheckGemdosAnswer
    bra CloseSource
    TestLast:
    cmp.l [DesktopData::COPY_BYTES,a3],d4
    bge ReadMore
    move.l [Frame::TIME,a6],-[a7]
    move.w d6,-[a7]
    CallGem CallFdatime
    addq.l #6,a7
    moveq #1,d3
    bra CloseTarget
    bra GoOn
    ReadMore:
    move.l [DesktopData::COPY_BUFFER,a3],[a7]
    move.l [DesktopData::COPY_BYTES,a3],-[a7]
    move.w d5,-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,d4
    tst.l d4
    beq CloseTarget
    CallNear CheckGemdosAnswer
    tst.w d0
    beq CloseTarget
    GoOn:
    BranchOver bra, WriteBytes
    CloseTarget:
    move.w d6,[a7]
    CallGem CallFclose
    CloseSource:
    move.w d5,[a7]
    CallGem CallFclose
    bra AfterWork
    ChooseWork:
    cmp.w #1,d0
    beq.w DeleteIt
    cmp.w #FileWork::COPY,d0
    beq.w CopyIt
    cmp.w #FileWork::MOVE,d0
    beq.w MoveIt

    ; A file that was moved by copying is deleted at the old place.
    AfterWork:
    cmpi.w #FileWork::MOVE,[Frame::WORK,a6]
    bne PutPatterns
    cmp.w #1,d3
    bne PutPatterns
    cmp.w #1,d7
    bne PutPatterns
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne PutPatterns
    move.l a5,[a7]
    CallGem CallFdelete
    tst.w [GemdosFailed]
    beq PutPatterns
    clr.w d3
    cmpi.w #-$24,[GemdosAnswer]
    bne TestDeleted
    moveq #1,d3
    move.w #GEM_NO_ACCESS,[a7]
    CallGem ShowGemdosErrorAndYield
    bra PutPatterns
    TestDeleted:
    CallNear CheckGemdosAnswer
    PutPatterns:
    move.l a5,[a7]
    CallNear PutPatternIntoPath
    cmpi.w #FileWork::DELETE,[Frame::WORK,a6]
    beq Answer
    move.l a4,[a7]
    CallNear PutPatternIntoPath
    Answer:
    move.w d3,d0
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Replaces a path's pattern by a folder's name, a backslash and the pattern `*.*`.
.proc PutFolderIntoPath
    .enum Frame
        PATH = 8
        FOLDER = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    bra TestIt
    RepeatTestIt:
    addq.l #1,a5
    TestIt:
    cmpi.b #'*',[a5]
    bne RepeatTestIt
    move.l a5,[a7]
    move.l [Frame::FOLDER,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a5,[a7]
    move.l #FolderPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Shows the dialog about a name that is there already, with the name in both places.
;; Out: d0 = 1 to go on with the name that the last argument's address gets, 2 to leave the file out, and 0 to stop
.proc AskForNewName
    .enum Frame
        LOCALS = -$18
        FORM_NAME = -$18
        X = -8
        Y = -6
        WIDTH = -4
        HEIGHT = -2
        PATH = 8
        NAME = $C
    .endenum
    ; D6: the button. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    movea.l [DesktopState],a5
    clr.w [a7]
    CallGem ShowBusy
    move.l [DesktopData::CONFLICT_TREE,a5],d7
    pea [Frame::FORM_NAME,a6]
    move.l [Frame::PATH,a6],-[a7]
    CallNear GetFormName
    addq.l #8,a7
    pea [Frame::FORM_NAME,a6]
    move.w #ConflictDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    pea [Frame::FORM_NAME,a6]
    move.w #ConflictDialog::NEW_NAME,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    move.l d7,[a7]
    CallNear ShowDialog
    move.w #1,[DesktopData::SHOWED_CONFLICT,a5]
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    move.w d0,d6
    and.w #$7FFF,d6
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]

    ; The dialog about the progress was covered, so all of it is drawn again.
    tst.w [DesktopData::SHOWS_PROGRESS,a5]
    beq TakeAnswer
    move.l [DesktopData::COPY_TREE,a5],d7
    cmp.w #ConflictDialog::SKIP,d6
    bne DoCenterDialogAndYield
    move.l #NoText4,[a7]
    move.w #CopyDialog::FILE,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    DoCenterDialogAndYield:
    movea.l d7,a0
    adda.l #CopyDialog::OK * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #1,[a0]
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.l d7,-[a7]
    CallGem CenterDialogAndYield
    adda.w #20,a7
    move.l [Frame::WIDTH,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l d7,-[a7]
    CallGem DrawObjectsAndYield
    adda.w #16,a7
    movea.l d7,a0
    adda.l #CopyDialog::OK * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    TakeAnswer:
    move.w #1,[a7]
    CallGem ShowBusy
    cmp.w #ConflictDialog::COPY,d6
    bne TestButton
    moveq #1,d6
    bra DoGetDialogText
    TestButton:
    cmp.w #ConflictDialog::QUIT,d6
    bne SetButton
    clr.w d0
    bra SetButton2
    SetButton:
    moveq #2,d0
    SetButton2:
    move.w d0,d6
    DoGetDialogText:
    pea [DesktopData::NEW_NAME,a5]
    move.w #ConflictDialog::NEW_NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a5],-[a7]
    CallGem GetDialogText
    adda.w #10,a7
    move.l [Frame::NAME,a6],[a7]
    pea [DesktopData::NEW_NAME,a5]
    CallGem JoinFileName
    addq.l #4,a7
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Whether a folder is outside of another one, by their paths.
;; Out: d0 = 0 when the second path is the first one or a folder in it, and otherwise 1
.proc IsOutside
    .enum Frame
        FOLDER = 8
        PATH = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FOLDER,a6],a5
    movea.l [Frame::PATH,a6],a4
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne Answer
    bra TestIt3
    RepeatTestIt:
    move.b [a5],d0
    ext.w d0
    cmp.b [a4],d0
    beq TestIt
    cmpi.b #'*',[a5]
    beq Answer
    moveq #1,d0
    bra Return
    TestIt:
    tst.b [a4]
    bne TestIt2
    moveq #1,d0
    bra Return
    TestIt2:
    addq.l #1,a5
    addq.l #1,a4
    TestIt3:
    tst.b [a5]
    bne RepeatTestIt
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Whether none of the selected folders would be copied into itself. An alert tells of the first one that would.
;; Out: d0 = 1 when files can be copied, and 0 when not
.proc CanCopyTo
    .enum Frame
        SOURCE = 8
        FILES = $C
        TARGET = $10
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FILES,a6],a5
    movea.l [DesktopState],a4
    movea.l [Frame::SOURCE,a6],a0
    move.b [a0],d0
    ext.w d0
    movea.l [Frame::TARGET,a6],a1
    move.b [a1],d1
    ext.w d1
    cmp.w d1,d0
    beq Skip
    moveq #1,d0
    bra.w Return
    Skip:
    BranchOver bra, TestItem
    RepeatTestItem:
    cmpi.w #-1,[ListedFile::ITEM,a5]
    beq NextItem
    movea.l a4,a0
    move.w [ListedFile::ITEM,a5],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[DesktopData::ITEMS + ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq NextItem
    cmpi.b #FOLDER_ATTRIBUTE,[ListedFile::ATTRIBUTES,a5]
    bne NextItem
    pea [DesktopData::SOURCE_PATH,a4]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    pea [ListedFile::NAME,a5]
    pea [DesktopData::SOURCE_PATH,a4]
    CallNear PutFolderIntoPath
    addq.l #8,a7
    pea [DesktopData::TARGET_PATH,a4]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    pea [DesktopData::TARGET_PATH,a4]
    pea [DesktopData::SOURCE_PATH,a4]
    CallNear IsOutside
    addq.l #8,a7
    tst.w d0
    bne NextItem
    clr.l [a7]
    move.l #1 << 16 | DesktopText::BAD_COPY,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra Return
    NextItem:
    movea.l [a5],a5
    TestItem:
    move.l a5,d0
    bne RepeatTestItem
    moveq #1,d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Shows the file or the folder in hand and how many are left. When the key Undo was pressed, it asks whether to stop.
;; Out: d0 = 1 to go on, and 0 to stop
.proc ShowProgress
    .enum Frame
        LOCALS = -$28
        FOLDER_NAME = -$28
        FILE_NAME = -$18
        FOLDERS = -8
        FILES = -4
        PATH = 8
        IS_FILE = $C
    .endenum
    ; D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    move.l #BIOS_INPUT_STATUS << 16 | 2,[a7]
    CallGem AskBios
    tst.l d0
    beq TestShowsProgress
    move.l #BIOS_INPUT << 16 | 2,[a7]
    CallGem AskBios
    cmp.l #UNDO_KEY,d0
    bne TestShowsProgress
    clr.l [a7]
    move.l #1 << 16 | DesktopText::ABORT,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    cmp.w #1,d0
    bne TestShowsProgress
    clr.w d0
    bra.w Return
    TestShowsProgress:
    tst.w [DesktopData::SHOWS_PROGRESS,a5]
    beq.w Answer
    move.l [DesktopData::COPY_TREE,a5],d7
    pea [Frame::FOLDER_NAME,a6]
    pea [Frame::FILE_NAME,a6]
    move.l [Frame::PATH,a6],-[a7]
    CallNear SplitPath
    adda.w #12,a7
    pea [Frame::FILE_NAME,a6]
    move.w #CopyDialog::FILE,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    pea [Frame::FOLDER_NAME,a6]
    move.w #CopyDialog::FOLDER,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    tst.w [Frame::IS_FILE,a6]
    beq DoSetDialogText
    move.l [DesktopData::FILE_COUNT,a5],[Frame::FILES,a6]
    clr.w [a7]
    move.w #CopyDialog::FILES,-[a7]
    move.l d7,-[a7]
    pea [DesktopData::FILES_TEXT,a5]
    pea [Frame::FILES,a6]
    CallGem PutIntoDialog
    adda.w #14,a7
    move.w #2,[a7]
    move.l d7,-[a7]
    CallNear ShowProgressObject
    addq.l #4,a7
    subq.l #1,[DesktopData::FILE_COUNT,a5]
    bra DoShowProgressObject
    DoSetDialogText:
    move.l #NoText5,[a7]
    move.w #CopyDialog::FILE,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    tst.l [DesktopData::FOLDER_COUNT,a5]
    beq SetFolders
    subq.l #1,[DesktopData::FOLDER_COUNT,a5]
    SetFolders:
    move.l [DesktopData::FOLDER_COUNT,a5],[Frame::FOLDERS,a6]
    clr.w [a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    move.l d7,-[a7]
    pea [DesktopData::FOLDERS_TEXT,a5]
    pea [Frame::FOLDERS,a6]
    CallGem PutIntoDialog
    adda.w #14,a7
    move.w #1,[a7]
    move.l d7,-[a7]
    CallNear ShowProgressObject
    addq.l #4,a7
    DoShowProgressObject:
    move.w #CopyDialog::FILE,[a7]
    move.l d7,-[a7]
    CallNear ShowProgressObject
    addq.l #4,a7
    move.w #CopyDialog::FOLDER,[a7]
    move.l d7,-[a7]
    CallNear ShowProgressObject
    addq.l #4,a7
    Answer:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Takes the last name of a path and the name of the folder that it is in, both spread to the 8 and 3 places of a
;; dialog. In the root the folder's name is empty.
.proc SplitPath
    .enum Frame
        PATH = 8
        NAME = $C
        FOLDER = $10
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    move.l [Frame::NAME,a6],[a7]
    move.l a5,-[a7]
    CallNear GetFormName
    addq.l #4,a7
    move.l a5,[a7]
    CallNear FindLastSlash
    movea.l d0,a5
    cmpi.b #':',[-1,a5]
    bne DoGetFormName
    movea.l [Frame::FOLDER,a6],a0
    clr.b [a0]
    bra Return
    DoGetFormName:
    clr.b [a5]
    move.l [Frame::FOLDER,a6],[a7]
    move.l a5,-[a7]
    CallNear GetFormName
    addq.l #4,a7
    move.b #BACKSLASH,[a5]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Takes the last folder out of a path, so that its pattern is that of the folder above.
.proc LeaveFolder
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    move.l a5,[a7]
    CallNear FindLastSlash
    movea.l d0,a5
    subq.l #1,a5
    bra TestIt
    RepeatTestIt:
    subq.l #1,a5
    TestIt:
    cmpi.b #BACKSLASH,[a5]
    bne RepeatTestIt
    move.l a5,[a7]
    move.l #FolderPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Fills in the <GlobalArray> of the Desktop, as `appl_init` does for a program. The two first words are exchanged: the
;; version gets 1, and the number of programs <GEM_VERSION>.
;; Out: d0 = 1
.proc StartDesktopGlobals
    lea [DesktopGlobals],a1
    move.l #1 << 16 | GEM_VERSION,[a1]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[GlobalArray::ID,a1]
    move.w [ScreenPlaneCount],[GlobalArray::PLANES,a1]
    move.l #GemData,[GlobalArray::MEMORY,a1]
    move.w [IconDrives],[GlobalArray::ICON_DRIVES,a1]
    move.w [NoDrives],[GlobalArray::NO_DRIVES,a1]
    move.w [ProcessRecord::ID,a0],[DesktopId]
    moveq #1,d0
    rts
.endproc

;; Keeps the drives that have icons on the desktop.
;; In: a7 = the stack, with the return address and two words, for <IconDrives> and <NoDrives>
;; Out: d0 = 1
.proc KeepDriveBits
    move.w [4,a7],[IconDrives]
    move.w [6,a7],[NoDrives]
    moveq #1,d0
    rts
.endproc
