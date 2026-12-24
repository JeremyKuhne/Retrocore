; retrocore: style=strict
;; TOS 2.05 AND 2.06: HOW THE DESKTOP COPIES AND DELETES
;;
;; Files and folders are counted, copied, moved and deleted here. <HandleFiles> starts it all, and <SettleName> asks
;; what to do with a name that exists. Tos.asm describes the system as a whole.

;; Copies, moves, deletes or counts what is selected, with all that is in its folders.
;; In: a7 = the stack, with the return address, the address of the first item's path; that of the path where it goes;
;;   what to do, one of <FileOperation>, a word; the addresses for the number of folders, of files and of bytes, three
;;   long words, which all but counting takes them from; the item's kind; and 1 to go on with the other selected items,
;;   two words
;; Out: d0 = 0 when the target is the cartridge; 1 when <IsAborted> is set; and otherwise the result of the last item
;;   that was handled: 1, 0 when it failed, or 5 when it was skipped. It is 0 when there was none. Items of the
;;   cartridge, a drive that isn't to be deleted, and the end after <DesktopText::INTO_ITSELF> don't change it
.proc HandleFiles
    .enum Frame
        LOCALS = -$A
        DRIVE = -6
        DRIVE_END = -5
        RESULT = -2
        PATH = 8
        TARGET = $C
        OPERATION = $10
        FOLDERS = $12
        FILES = $16
        BYTES = $1A
        KIND = $1E
        HANDLES_ALL = $20
    .endenum
    link a6,#Frame::LOCALS

    ; Nothing can go to the cartridge, whose path begins with `c`: nothing is done.
    movea.l [Frame::TARGET,a6],a0
    cmpi.b #'c',[a0]
    bne Begin
    clr.w d0
    bra.w Return
    Begin:
    move.w #1,[a7]
    CallGem ShowBusy
    move.w #DesktopTree::COPY,[a7]
    CallGem GetTree

    ; Start with no folder open, no renaming, and no wish to stop.
    move.l d0,[CopyDialogTree]
    clr.w [FoldersDeep]
    clr.w [IsAborted]
    clr.w [WasRenamed]
    clr.b [Frame::DRIVE_END,a6]
    clr.w [Frame::RESULT,a6]
    move.w [Frame::OPERATION,a6],d0
    move.w d0,[OperationNow]
    cmp.w #FileOperation::COUNT,d0
    bne TakeCounts

    ; Counting starts at 0.
    clr.l [FilesLeft]
    clr.l [FoldersLeft]
    clr.l [BytesLeft]
    bra NextItem

    ; The other operations go down from what was counted.
    TakeCounts:
    movea.l [Frame::FOLDERS,a6],a0
    move.l [a0],[FoldersLeft]
    movea.l [Frame::FILES,a6],a0
    move.l [a0],[FilesLeft]
    movea.l [Frame::BYTES,a6],a0
    move.l [a0],[BytesLeft]

    ; Whatever has no drive is passed over.
    NextItem:
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    beq.w TestIfMore

    ; Show the drive in the dialog.
    movea.l [Frame::PATH,a6],a0
    move.b [a0],[Frame::DRIVE,a6]
    tst.w [ShowsProgress]
    beq CountOrAsk
    cmpi.w #FileOperation::COUNT,[Frame::OPERATION,a6]
    beq CountOrAsk
    move.l a6,[a7]
    subq.l #6,[a7]
    move.w #CopyDialog::SOURCE,-[a7]
    move.l [CopyDialogTree],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #CopyDialog::SOURCE,[a7]
    move.l [CopyDialogTree],-[a7]
    CallGem DrawPart
    addq.l #4,a7

    ; Counting has no questions.
    CountOrAsk:
    cmpi.w #FileOperation::COUNT,[Frame::OPERATION,a6]
    bne AskFirst
    move.l [Frame::PATH,a6],[a7]
    CallNear CountItem
    move.w d0,[Frame::RESULT,a6]
    beq.w Finish
    bra.w Deselect
    AskFirst:
    CallGem AskToGoOn
    tst.w d0
    bne TestWholeDrive
    move.w #1,[IsAborted]
    bra.w Finish

    ; Deleting a whole drive takes an extra confirmation.
    TestWholeDrive:
    cmpi.w #DesktopKind::DRIVE,[Frame::KIND,a6]
    bne TestIntoItself
    tst.w [Frame::OPERATION,a6]
    bne TestIntoItself
    move.w #DesktopText::DELETE_ALL,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    cmp.w #1,d0
    bne.w TestIfMore

    ; A drive or folder can't go into itself.
    TestIntoItself:
    cmpi.w #FileOperation::COPY,[Frame::OPERATION,a6]
    beq TestIfContainer
    cmpi.w #FileOperation::MOVE,[Frame::OPERATION,a6]
    bne Handle
    TestIfContainer:
    cmpi.w #DesktopKind::WINDOW_FOLDER,[Frame::KIND,a6]
    beq TestTarget
    cmpi.w #DesktopKind::FOLDER,[Frame::KIND,a6]
    beq TestTarget
    cmpi.w #DesktopKind::DRIVE,[Frame::KIND,a6]
    bne Handle
    TestTarget:
    move.l [Frame::TARGET,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem DiffersFromMask
    addq.l #4,a7
    tst.w d0
    bne Handle
    move.w #DesktopText::INTO_ITSELF,[a7]
    CallGem ShowPlainAlert
    cmp.w #2,d0
    beq.w Finish
    .if TOS_VERSION >= $206
    move.w #1,[Frame::RESULT,a6]
    .endif
    bra Deselect

    ; Make both paths, and handle the item.
    Handle:
    move.l [Frame::TARGET,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallNear PreparePaths
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    beq.w Finish
    cmpi.w #CopyResult::SKIPPED,[Frame::RESULT,a6]
    beq.w GoOn
    move.w [Frame::RESULT,a6],[a7]
    CallNear HandleItem
    move.w d0,[Frame::RESULT,a6]
    beq.w Finish
    cmpi.w #CopyResult::SKIPPED,[Frame::RESULT,a6]
    beq GoOn

    ; When the item is done, it isn't selected any more.
    Deselect:
    cmpi.w #FileOperation::COUNT,[Frame::OPERATION,a6]
    beq MarkSourceDrive
    CallGem DeselectItem

    ; Remember that the source's drive has changed.
    MarkSourceDrive:
    tst.w [Frame::OPERATION,a6]
    beq SourceChanged
    cmpi.w #FileOperation::MOVE,[Frame::OPERATION,a6]
    bne MarkTargetDrive
    SourceChanged:
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    ext.l d0
    add.l #ChangedDrives,d0
    movea.l d0,a0
    move.b #1,[-'A',a0]

    ; The same for the target's drive.
    MarkTargetDrive:
    cmpi.w #FileOperation::COPY,[Frame::OPERATION,a6]
    beq TargetChanged
    cmpi.w #FileOperation::MOVE,[Frame::OPERATION,a6]
    bne TestIfMore
    TargetChanged:
    movea.l [Frame::TARGET,a6],a0
    move.b [a0],d0
    ext.w d0
    ext.l d0
    add.l #ChangedDrives,d0
    movea.l d0,a0
    move.b #1,[-'A',a0]
    TestIfMore:
    tst.w [Frame::HANDLES_ALL,a6]
    beq GiveCounts

    ; The next of the selected items.
    GoOn:
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addq.l #8,[a7]
    CallGem GetNextSelected
    addq.l #4,a7
    tst.w d0
    bne.w NextItem

    ; Tell the caller what is left.
    GiveCounts:
    movea.l [Frame::FOLDERS,a6],a0
    move.l [FoldersLeft],[a0]
    movea.l [Frame::FILES,a6],a0
    move.l [FilesLeft],[a0]
    movea.l [Frame::BYTES,a6],a0
    move.l [BytesLeft],[a0]

    ; However it ended, mark the drives whose windows have to be read again.
    Finish:
    tst.w [Frame::OPERATION,a6]
    beq MarkSource
    cmpi.w #FileOperation::MOVE,[Frame::OPERATION,a6]
    bne TestIfTargetChanged
    MarkSource:
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    beq TestIfTargetChanged
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    ext.l d0
    add.l #ChangedDrives,d0
    movea.l d0,a0
    move.b #1,[-'A',a0]
    TestIfTargetChanged:
    cmpi.w #FileOperation::COPY,[Frame::OPERATION,a6]
    beq MarkTarget
    cmpi.w #FileOperation::MOVE,[Frame::OPERATION,a6]
    bne EndBusy
    MarkTarget:
    movea.l [Frame::TARGET,a6],a0
    move.b [a0],d0
    ext.w d0
    ext.l d0
    add.l #ChangedDrives,d0
    movea.l d0,a0
    move.b #1,[-'A',a0]
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    tst.w [IsAborted]
    beq Answer
    moveq #1,d0
    bra Return
    Answer:
    move.w [Frame::RESULT,a6],d0
    Return:
    ReturnGem 0
.endproc

;; Copies, moves or deletes one item, whose paths <PreparePaths> has made.
;; In: a7 = the stack, with the return address, 1 for a file or 3 for a folder, a word
;; Out: d0 = 1, 0 to end, or 5 when the file was skipped, or the last file in a folder that is copied
.proc HandleItem
    .enum Frame
        LOCALS = -$12
        NAME = -$12
        OLD_TARGET = -4
        KIND = 8
    .endenum
    ; D7: the user's answer. D6: the result.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    moveq #1,d6
    tst.w [OperationNow]
    bne TestIfFolder

    ; To delete, the source is what the routines below work on as the target.
    move.l [TargetPath],[Frame::OLD_TARGET,a6]
    move.l [SourcePath],[TargetPath]
    TestIfFolder:
    cmpi.w #CopyResult::FOLDER,[Frame::KIND,a6]
    bne HandleFile
    CallNear HandleFolder
    move.w d0,d6
    beq.w FreePaths
    cmpi.w #FileOperation::COPY,[OperationNow]
    beq FolderDone
    CallNear DeleteSourceFolder
    move.w d0,d6
    FolderDone:
    bra.w FreePaths

    ; A file: take its name and its folder's name from the target's path, which is the source's when deleting, and show
    ; them.
    HandleFile:
    move.l [TargetPath],[a7]
    move.l #ItemNameNow,-[a7]
    CallNear GetLastName
    addq.l #4,a7
    move.l [TargetPath],[a7]
    CallNear CutLastName
    move.l [TargetPath],[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallNear GetLastName
    addq.l #4,a7
    move.l [TargetPath],[a7]
    move.l #ItemNameNow,-[a7]
    CallGem AppendText
    addq.l #4,a7

    ; Show the file's name and its folder's.
    move.l #ItemNameNow,[a7]
    move.w #CopyDialog::FILE,-[a7]
    CallNear ShowProgressName
    addq.l #2,a7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.w #CopyDialog::FOLDER,-[a7]
    CallNear ShowProgressName
    addq.l #2,a7
    tst.w [OperationNow]
    beq DeleteSource

    ; Copy or move it, unless it is to be deleted.
    move.l #ItemNameNow,[a7]
    CallNear CopyFile
    move.w d0,d6
    beq.w FreePaths
    tst.w [WasRenamed]
    bne.w FreePaths
    cmp.w #CopyResult::SKIPPED,d6
    beq.w FreePaths

    ; Delete the file, unless it has been copied or its name changed already.
    DeleteSource:
    cmpi.w #FileOperation::COPY,[OperationNow]
    .if TOS_VERSION >= $206
    beq TestIfDeleted
    .else
    beq.w TestIfDeleted
    .endif
    Delete:
    move.l [SourcePath],[a7]
    move.w #GEMDOS_FDELETE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d0,d7
    beq Deleted
    .if TOS_VERSION < $206

    ; When the drive doesn't answer, the user has already seen an alert for it, and all ends.
    cmp.w #ERROR_SEEK,d7
    beq IsGone
    cmp.w #ERROR_NOT_READY,d7
    bne TellFailure
    IsGone:
    clr.w d6
    bra.w FreePaths
    TellFailure:
    .endif
    move.w #DesktopText::DELETE_FAILED,[a7]
    move.l [SourcePath],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7

    ; The answers: 1 leaves the file out, 2 tries again, 3 stops.
    move.w d0,d7
    cmp.w #2,d7
    beq Delete
    cmp.w #1,d7
    bne Stop
    moveq #CopyResult::SKIPPED,d6
    bra DeleteFailed
    Stop:
    move.w #1,[IsAborted]
    clr.w d6
    DeleteFailed:
    bra FreePaths
    bra TestIfDeleted
    Deleted:
    tst.w [OperationNow]
    bne TestIfDeleted
    subq.l #1,[FilesLeft]
    move.l [FilesLeft],[a7]
    move.w #CopyDialog::FILES,-[a7]
    CallNear ShowProgress
    addq.l #2,a7

    ; The icons on the desktop go with what is deleted; <CopyFile> has made them follow a file that moved.
    TestIfDeleted:
    cmp.w #1,d6
    bne FreePaths
    tst.w [OperationNow]
    bne FreePaths
    clr.l [a7]
    move.l [SourcePath],-[a7]
    CallGem RenameIcons
    addq.l #4,a7

    ; Give back the memory of the paths.
    FreePaths:
    move.l [SourcePath],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.w [OperationNow]
    bne FreeTarget
    move.l [Frame::OLD_TARGET,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    bra Answer
    FreeTarget:
    move.l [TargetPath],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    Answer:
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Copies, moves or deletes all that is in the folder of <SourcePath>. It calls itself for the folders in it.
;; Out: d0 = 1, 5 when the last file in it was left out, or 0 to end
.proc HandleFolder
    .enum Frame
        LOCALS = -$A
        ERROR = -$A
        FOUND = -8
        OLD_BUFFER = -4
    .endenum
    ; D7: the user's answer. D6: the result.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]

    ; At most 13 folders deep, and as long as there is memory for the search.
    cmpi.w #MOST_FOLDERS_DEEP + 1,[FoldersDeep]
    blt Begin
    TooDeep:
    move.w #DesktopText::TOO_DEEP,[a7]
    CallGem ShowPlainAlert
    clr.w d0
    bra.w Return
    Begin:
    move.l #FileMatch::SIZE,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::FOUND,a6]
    beq TooDeep
    addq.w #1,[FoldersDeep]
    moveq #1,d6
    move.w #GEMDOS_FGETDTA,[a7]
    CallGem AskDesktopGemdos
    move.l d0,[Frame::OLD_BUFFER,a6]
    move.l [Frame::FOUND,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7

    ; Look for all that is in it.
    move.l [SourcePath],[a7]
    move.l #AllFilesPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.w #EVERY_FILE,[a7]
    move.l [SourcePath],-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::ERROR,a6]
    bne.w TestError
    NextFile:
    CallGem AskToGoOn
    tst.w d0
    bne TestFile
    move.w #1,[IsAborted]
    clr.w d6
    bra.w EndSearch

    ; Pass over the folder itself and its parent.
    TestFile:
    movea.l [Frame::FOUND,a6],a0
    cmpi.b #'.',[FileMatch::NAME,a0]
    beq.w FindNext
    movea.l [Frame::FOUND,a6],a0
    btst #4,[FileMatch::ATTRIBUTES,a0] ; <FOLDER_ATTRIBUTE>
    beq.w HandleFile

    ; A folder: put its name into both paths, and a `\` behind it in the source's.
    move.l #SourcePath,[a7]
    move.w [SourceRoom],-[a7]
    move.w [SourceLength],-[a7]
    CallNear GrowPath
    addq.l #4,a7
    move.l [Frame::FOUND,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.l [SourcePath],-[a7]
    CallNear PutNameIntoPath
    addq.l #4,a7
    move.l [SourcePath],[a7]
    move.l #FolderEnd,-[a7]
    CallGem AppendText
    addq.l #4,a7
    tst.w [OperationNow]
    beq Enter
    move.l #TargetPath,[a7]
    move.w [TargetRoom],-[a7]
    move.w [TargetLength],-[a7]
    CallNear GrowPath
    addq.l #4,a7
    move.l [TargetPath],[a7]
    move.l [Frame::FOUND,a6],-[a7]
    addi.l #FileMatch::NAME,[a7]
    CallGem AppendText
    addq.l #4,a7
    bra MakeFolder
    Enter:
    bra.w HandleContents

    ; Make the folder at the target, unless the user wants another name for it or leaves it out.
    MakeFolder:
    move.l [Frame::FOUND,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    CallNear ShowFolderName
    AskForName:
    move.w #CopyDialog::FOLDER,[a7]
    move.l [Frame::FOUND,a6],-[a7]
    addi.l #FileMatch::NAME,[a7]
    CallNear SettleName
    addq.l #4,a7

    ; The answers of <SettleName>, through <FolderAnswers>.
    bra.w Dispatch
    Answer6:
    move.w #1,[IsAborted]
    clr.w d6
    bra.w EndSearch

    ; Left out: take the names off the paths again.
    Answer5:
    move.l [SourcePath],[a7]
    CallNear CutLastName
    move.l [TargetPath],[a7]
    CallNear CutLastName
    subq.l #1,[FoldersLeft]
    move.l [FoldersLeft],[a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    subi.w #COPY_NAME_LETTERS,[SourceLength]
    subi.w #COPY_NAME_LETTERS,[TargetLength]
    moveq #1,d6
    bra.w FindNext
    Answer0:
    bra.w EndSearch
    AnswerMinus9:
    bra AskForName

    ; The name is free: make the folder. When files are overwritten without a question, a failure isn't told either.
    Answer1:
    move.l [TargetPath],[a7]
    move.w #GEMDOS_DCREATE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.l d0
    beq.w Made
    tst.w [OverwritesUnasked]
    bne.w ShowFoldersLeft
    move.w #DesktopText::FOLDER_FAILED,[a7]
    move.l [TargetPath],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    bra TestAnswer
    LeaveFolderOut:
    move.l [SourcePath],[a7]
    CallNear CutLastName
    move.l [TargetPath],[a7]
    CallNear CutLastName
    subq.l #1,[FoldersLeft]
    move.l [FoldersLeft],[a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    subi.w #COPY_NAME_LETTERS,[SourceLength]
    subi.w #COPY_NAME_LETTERS,[TargetLength]
    bra.w FindNext
    TryAgain:
    bra Answer1
    Stop:
    move.w #1,[IsAborted]
    clr.w d6
    bra.w EndSearch
    bra Made
    TestAnswer:
    cmp.w #1,d0
    beq LeaveFolderOut
    cmp.w #2,d0
    beq TryAgain
    bra Stop
    Made:
    bra ShowFoldersLeft
    bra ShowFoldersLeft
    Dispatch:
    sub.w #RETRIES_NAME & $FFFF,d0
    cmp.w #$F,d0
    bhi ShowFoldersLeft
    asl.w #2,d0
    movea.w d0,a0
    adda.l #FolderAnswers,a0
    movea.l [a0],a0
    jmp [a0]
    ShowFoldersLeft:
    subq.l #1,[FoldersLeft]
    move.l [FoldersLeft],[a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    move.l [TargetPath],[a7]
    move.l #FolderEnd,-[a7]
    CallGem AppendText
    addq.l #4,a7
    HandleContents:
    CallNear HandleFolder
    tst.w d0
    bne DeleteEmptied
    clr.w d6
    bra.w EndSearch

    ; When its contents are moved or deleted, so is the folder.
    DeleteEmptied:
    cmpi.w #FileOperation::COPY,[OperationNow]
    beq.w LeaveFolder
    move.l [SourcePath],[a7]
    CallNear CutPattern
    tst.w [OperationNow]
    bne DeleteFolder
    move.l [SourcePath],[a7]
    move.l #ItemNameNow,-[a7]
    CallNear GetLastName
    addq.l #4,a7
    move.l #ItemNameNow,[a7]
    CallNear ShowFolderName
    DeleteFolder:
    move.l [SourcePath],[a7]
    move.w #GEMDOS_DDELETE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.l d0
    beq FolderDeleted
    move.w #DesktopText::FOLDER_DELETE_FAILED,[a7]
    move.l [SourcePath],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    move.w d0,d7
    cmp.w #2,d7
    beq DeleteFolder
    cmp.w #3,d7
    bne FolderStays
    move.w #1,[IsAborted]
    clr.w d6
    bra.w EndSearch
    FolderStays:
    bra LeaveFolder
    FolderDeleted:
    clr.l [a7]
    move.l [SourcePath],-[a7]
    CallGem RenameIcons
    addq.l #4,a7

    ; Take the folder's name off the paths.
    LeaveFolder:
    move.l [SourcePath],[a7]
    CallNear CutLastName
    subi.w #COPY_NAME_LETTERS,[SourceLength]
    tst.w [OperationNow]
    bne LeaveTarget
    subq.l #1,[FoldersLeft]
    move.l [FoldersLeft],[a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    bra FolderDone
    LeaveTarget:
    move.l [TargetPath],[a7]
    CallNear CutLastName
    subi.w #COPY_NAME_LETTERS,[TargetLength]
    FolderDone:
    bra.w FindNext

    ; A file: show its name and its folder's.
    HandleFile:
    move.l [TargetPath],[a7]
    move.l #ItemNameNow,-[a7]
    CallNear GetLastName
    addq.l #4,a7
    move.l #ItemNameNow,[a7]
    move.w #CopyDialog::FOLDER,-[a7]
    CallNear ShowProgressName
    addq.l #2,a7
    move.l [Frame::FOUND,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.w #CopyDialog::FILE,-[a7]
    CallNear ShowProgressName
    addq.l #2,a7

    ; Put its name into both paths.
    move.l #SourcePath,[a7]
    move.w [SourceRoom],-[a7]
    move.w [SourceLength],-[a7]
    CallNear GrowPath
    addq.l #4,a7
    move.l [Frame::FOUND,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.l [SourcePath],-[a7]
    CallNear PutNameIntoPath
    addq.l #4,a7
    tst.w [OperationNow]
    beq DeleteFile
    move.l #TargetPath,[a7]
    move.w [TargetRoom],-[a7]
    move.w [TargetLength],-[a7]
    CallNear GrowPath
    addq.l #4,a7
    move.l [Frame::FOUND,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.l [TargetPath],-[a7]
    CallNear PutNameIntoPath
    addq.l #4,a7

    ; Copy or move it.
    clr.w [WasRenamed]
    move.l [Frame::FOUND,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    CallNear CopyFile
    move.w d0,d6
    beq.w EndSearch
    tst.w [WasRenamed]
    .if TOS_VERSION >= $206
    bne LeaveFile
    cmp.w #CopyResult::SKIPPED,d6
    beq LeaveFile
    .else
    bne.w LeaveFile
    cmp.w #CopyResult::SKIPPED,d6
    beq.w LeaveFile
    .endif

    ; Delete it, unless it has been copied or its name changed.
    DeleteFile:
    cmpi.w #FileOperation::COPY,[OperationNow]
    beq LeaveFile
    Delete:
    move.l [SourcePath],[a7]
    move.w #GEMDOS_FDELETE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d0,d7
    beq FileDeleted
    .if TOS_VERSION < $206
    cmp.w #ERROR_SEEK,d7
    beq IsGone
    cmp.w #ERROR_NOT_READY,d7
    bne TellFailure
    IsGone:
    clr.w d6
    bra.w EndSearch
    TellFailure:
    .endif
    move.w #DesktopText::DELETE_FAILED,[a7]
    move.l [SourcePath],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    move.w d0,d7
    cmp.w #2,d7
    beq Delete
    cmp.w #3,d7
    bne FileStays
    move.w #1,[IsAborted]
    clr.w d6
    bra.w EndSearch
    FileStays:
    bra LeaveFile
    FileDeleted:
    clr.l [a7]
    move.l [SourcePath],-[a7]
    CallGem RenameIcons
    addq.l #4,a7

    ; Take its name off the paths.
    LeaveFile:
    move.l [SourcePath],[a7]
    CallNear CutLastName
    subi.w #COPY_NAME_LETTERS,[SourceLength]
    tst.w [OperationNow]
    bne LeaveFileTarget
    subq.l #1,[FilesLeft]
    move.l [FilesLeft],[a7]
    move.w #CopyDialog::FILES,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    bra FindNext
    LeaveFileTarget:
    move.l [TargetPath],[a7]
    CallNear CutLastName
    subi.w #COPY_NAME_LETTERS,[TargetLength]
    FindNext:
    move.w #GEMDOS_FSNEXT,[a7]
    CallGem AskDesktopGemdos
    tst.w d0
    beq.w NextFile
    bra EndSearch

    ; That there are no files is no error.
    TestError:
    cmpi.w #ERROR_NO_FILE,[Frame::ERROR,a6]
    beq EndSearch
    clr.w d6
    EndSearch:
    move.l [Frame::OLD_BUFFER,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    subq.w #1,[FoldersDeep]
    move.l [Frame::FOUND,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d6,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Counts a file, or all that is in a folder.
;; In: a7 = the stack, with the return address, the address of its path, which ends with `*` for a folder
;; Out: d0 = 1, or 0 when it failed
.proc CountItem
    .enum Frame
        LOCALS = -8
        END = -4
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PATH,a6],[Frame::END,a6]
    FindEnd:
    movea.l [Frame::END,a6],a0
    move.b [a0],d0
    ext.w d0
    addq.l #1,[Frame::END,a6]
    tst.b d0
    bne FindEnd

    ; A path that ends with `*` is a folder's.
    movea.l [Frame::END,a6],a0
    cmpi.b #'*',[-2,a0]
    bne StepFile
    move.l [Frame::PATH,a6],[a7]
    CallGem SetFolderOfPath
    tst.w d0
    beq NoFolder
    bsr CountFolder
    bra Return
    bra StepFile
    NoFolder:
    clr.w d0
    bra Return
    StepFile:
    addq.l #1,[FilesLeft]
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Counts the files, folders and bytes in the current folder. It calls itself for the folders in it.
;; Out: d0 = 1, or 0 when it failed
.proc CountFolder
    .enum Frame
        LOCALS = -8
        FOUND = -8
        OLD_BUFFER = -4
    .endenum
    ; D7: the result.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]

    ; Get memory for the search.
    move.l #FileMatch::SIZE,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::FOUND,a6]
    tst.l [Frame::FOUND,a6]
    bne Begin
    move.w #DesktopText::TOO_DEEP,[a7]
    CallGem ShowPlainAlert
    clr.w d0
    bra.w Return
    Begin:
    moveq #1,d7
    move.w #GEMDOS_FGETDTA,[a7]
    CallGem AskDesktopGemdos
    move.l d0,[Frame::OLD_BUFFER,a6]
    move.l [Frame::FOUND,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w #EVERY_FILE,[a7]
    move.l #CurrentFiles,-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    tst.w d0
    bne.w EndSearch

    ; Pass over the folder itself and its parent.
    NextFile:
    movea.l [Frame::FOUND,a6],a0
    cmpi.b #'.',[FileMatch::NAME,a0]
    beq.w FindNext
    movea.l [Frame::FOUND,a6],a0
    btst #4,[FileMatch::ATTRIBUTES,a0] ; <FOLDER_ATTRIBUTE>
    beq.w CountFile

    ; A folder: make it the current one, count what it has, and go back.
    move.l [Frame::FOUND,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.l d0
    beq CountIt
    clr.w d7
    bra.w EndSearch
    CountIt:
    addq.l #1,[FoldersLeft]
    addq.w #1,[FoldersDeep]
    move.w [FoldersDeep],d0
    cmp.w #MOST_FOLDERS_DEEP,d0
    ble Enter
    move.w #DesktopText::TOO_DEEP,[a7]
    CallGem ShowPlainAlert
    clr.w d7
    bra EndSearch
    Enter:
    CallNear CountFolder
    tst.w d0
    bne Leave
    clr.w d7
    bra EndSearch
    Leave:
    subq.w #1,[FoldersDeep]
    move.l #CurrentParent,[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.l d0
    beq FolderDone
    clr.w d7
    bra EndSearch
    FolderDone:
    bra FindNext

    ; A file, and its bytes.
    CountFile:
    addq.l #1,[FilesLeft]
    movea.l [Frame::FOUND,a6],a0
    move.l [FileMatch::BYTES,a0],d0
    add.l d0,[BytesLeft]
    FindNext:
    move.w #GEMDOS_FSNEXT,[a7]
    CallGem AskDesktopGemdos
    tst.w d0
    beq.w NextFile
    EndSearch:
    move.l [Frame::OLD_BUFFER,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [Frame::FOUND,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d7,d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Copies or moves the file of <SourcePath> to <TargetPath>. It moves by giving the file its new path, and copies it
;; when that fails. TOS 2.05 copies only between drives or when the new path is refused, and any other error ends all.
;; In: a7 = the stack, with the return address, the address of the file's name
;; Out: d0 = 1, 0 to end, or 5 when it was skipped
.proc CopyFile
    .enum Frame
        LOCALS = -$2A
        DRIVE = -$2A
        DRIVE_END = -$29
        IS_FIRST = -$28
        IS_CREATED = -$26
        PART = -$24
        WRITTEN = -$20
        BUFFER_SIZE = -$1C
        REST = -$18
        OLD_BUFFER = -$14
        BUFFER = -$10
        FOUND = -$C
        DATE_TIME = -8
        DATE = -6
        TARGET = -4
        SOURCE = -2
        NAME = 8
    .endenum
    ; D7: the user's answer. D6: the result.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]

    ; Open the file.
    clr.w [Frame::IS_CREATED,a6]
    move.w #1,[Frame::IS_FIRST,a6]
    moveq #1,d6
    clr.w [WasRenamed]
    Open:
    clr.w [a7]
    move.l [SourcePath],-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::SOURCE,a6]
    bge AskFirst
    .if TOS_VERSION < $206
    cmpi.w #ERROR_SEEK,[Frame::SOURCE,a6]
    beq IsGone
    cmpi.w #ERROR_NOT_READY,[Frame::SOURCE,a6]
    bne TellFailure
    IsGone:
    clr.w d0
    bra.w Return
    TellFailure:
    .endif
    move.w #DesktopText::OPEN_FAILED,[a7]
    move.l [SourcePath],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7

    ; The answers: 1 leaves the file out, 2 tries again, 3 stops.
    move.w d0,d7
    cmp.w #1,d7
    bne TestAnswer
    subq.l #1,[FilesLeft]
    move.l [FilesLeft],[a7]
    move.w #CopyDialog::FILES,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    moveq #CopyResult::SKIPPED,d0
    bra.w Return
    bra AskFirst
    TestAnswer:
    cmp.w #2,d7
    beq Open
    bra Stop

    ; Has the user pressed a key to stop?
    AskFirst:
    CallGem AskToGoOn
    tst.w d0
    bne GetSize
    move.w [Frame::SOURCE,a6],[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    Stop:
    move.w #1,[IsAborted]
    clr.w d0
    bra.w Return

    ; Look the file up, for its size and attributes.
    GetSize:
    move.w #GEMDOS_FGETDTA,[a7]
    CallGem AskDesktopGemdos
    move.l d0,[Frame::OLD_BUFFER,a6]
    move.l #FileMatch::SIZE,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::FOUND,a6]
    move.l d0,[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w #EVERY_FILE,[a7]
    move.l [SourcePath],-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    tst.w d0
    beq GetBuffer
    moveq #CopyResult::SKIPPED,d6
    move.w #DesktopText::READ_FAILED,[a7]
    CallGem ShowPlainAlert
    cmp.w #2,d0
    bne LeaveOut
    move.w #1,[IsAborted]
    clr.w d6
    LeaveOut:
    bra.w Finish

    ; Take all the memory there is as the buffer, and note the file's date and time.
    GetBuffer:
    move.l #-1,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::BUFFER_SIZE,a6]
    move.l [Frame::BUFFER_SIZE,a6],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::BUFFER,a6]
    movea.l [Frame::FOUND,a6],a0
    move.l [FileMatch::BYTES,a0],[Frame::REST,a6]
    clr.w [a7]
    move.w [Frame::SOURCE,a6],-[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w #GEMDOS_FDATIME,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    .if TOS_VERSION >= $206

    ; Unless the user renames it, leaves it out or stops, go on under the target's name.
    AskForName:
    move.w #CopyDialog::FILE,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear SettleName
    addq.l #4,a7
    bra TestName
    TryAgain:
    bra AskForName
    Skipped:
    moveq #CopyResult::SKIPPED,d6
    bra.w FreeBuffer
    StopAll:
    move.w #1,[IsAborted]
    clr.w d6
    bra.w FreeBuffer
    Failed:
    clr.w d6
    bra.w FreeBuffer
    bra TryToMove
    TestName:
    cmp.w #RETRIES_NAME,d0
    beq TryAgain
    tst.w d0
    beq Failed
    cmp.w #CopyResult::SKIPPED,d0
    beq Skipped
    cmp.w #CopyResult::STOPPED,d0
    beq StopAll

    ; To move the file, give it its new path, for which it has to be closed.
    TryToMove:
    cmpi.w #FileOperation::MOVE,[OperationNow]
    bne.w Copy
    move.l [TargetPath],[a7]
    move.l [SourcePath],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne.w Moved
    move.w [Frame::SOURCE,a6],[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [TargetPath],[a7]
    move.l [SourcePath],-[a7]
    clr.w -[a7]
    move.w #GEMDOS_FRENAME,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    tst.l d0
    blt Reopen
    clr.w [a7]
    move.l [TargetPath],-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7

    ; Give it the present date and time, unless it keeps its own.
    move.w d0,[Frame::SOURCE,a6]
    tst.w [KeepsDates]
    bne Moved
    move.w #GEMDOS_TGETTIME,[a7]
    CallGem AskDesktopGemdos
    move.w d0,[Frame::DATE_TIME,a6]
    move.w #GEMDOS_TGETDATE,[a7]
    CallGem AskDesktopGemdos
    move.w d0,[Frame::DATE,a6]
    move.w #1,[a7]
    move.w [Frame::SOURCE,a6],-[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w #GEMDOS_FDATIME,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    Moved:
    move.w #1,[WasRenamed]
    bra.w FreeBuffer
    bra Copy

    ; That failed, as on another drive: open the file again, to copy it.
    Reopen:
    clr.w [a7]
    move.l [SourcePath],-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::SOURCE,a6]
    .endif
    Copy:
    bra.w TestIfMore

    ; Read as much as the buffer takes.
    NextPart:
    move.l [Frame::REST,a6],d0
    cmp.l [Frame::BUFFER_SIZE,a6],d0
    ble ReadRest
    move.l [Frame::BUFFER_SIZE,a6],d0
    bra Read
    ReadRest:
    move.l [Frame::REST,a6],d0
    Read:
    move.l d0,[Frame::PART,a6]
    move.l [Frame::BUFFER,a6],[a7]
    move.l [Frame::PART,a6],-[a7]
    move.w [Frame::SOURCE,a6],-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    tst.l d0
    bge TestIfFirst

    ; Reading failed: delete what there is of the copy.
    moveq #CopyResult::SKIPPED,d6
    tst.w [Frame::IS_CREATED,a6]
    beq TellReadFailed
    move.l [TargetPath],[a7]
    move.w #GEMDOS_FDELETE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    TellReadFailed:
    move.w #DesktopText::READ_FAILED,[a7]
    CallGem ShowPlainAlert
    cmp.w #2,d0
    bne GiveUp
    move.w #1,[IsAborted]
    clr.w d6
    GiveUp:
    bra.w FreeBuffer

    ; Create the copy with the first part.
    TestIfFirst:
    tst.w [Frame::IS_FIRST,a6]
    .if TOS_VERSION >= $206
    beq Write
    .else
    beq.w Write
    .endif
    clr.w [Frame::IS_FIRST,a6]
    .if TOS_VERSION < $206

    ; TOS 2.05 looks for the name, and tries to move the file, only after the first part has been read.
    AskForName:
    move.w #CopyDialog::FILE,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear SettleName
    addq.l #4,a7
    bra TestName
    TryAgain:
    bra AskForName
    Skipped:
    moveq #CopyResult::SKIPPED,d6
    bra.w FreeBuffer
    StopAll:
    move.w #1,[IsAborted]
    clr.w d6
    bra.w FreeBuffer
    Failed:
    clr.w d6
    bra.w FreeBuffer
    bra TryToMove
    TestName:
    cmp.w #RETRIES_NAME,d0
    beq TryAgain
    tst.w d0
    beq Failed
    cmp.w #CopyResult::SKIPPED,d0
    beq Skipped
    cmp.w #CopyResult::STOPPED,d0
    beq StopAll
    TryToMove:
    cmpi.w #FileOperation::MOVE,[OperationNow]
    bne Create
    move.l [TargetPath],[a7]
    move.l [SourcePath],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne Moved

    ; The file can only be given its new path on the same drive.
    movea.l [SourcePath],a0
    move.b [a0],d0
    ext.w d0
    movea.l [TargetPath],a1
    move.b [a1],d1
    ext.w d1
    cmp.w d1,d0
    bne Create
    move.l [TargetPath],[a7]
    move.l [SourcePath],-[a7]
    clr.w -[a7]
    move.w #GEMDOS_FRENAME,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    move.w d0,d7
    beq Moved
    cmp.w #ERROR_NO_ACCESS,d7
    beq IsRefused
    clr.w d6
    bra Moved
    IsRefused:
    bra Create
    Moved:
    move.w #1,[WasRenamed]
    bra.w FreeBuffer
    Create:
    .endif

    ; Create it with the attributes for reading only, hidden and system that the file has.
    movea.l [Frame::FOUND,a6],a0
    move.b [FileMatch::ATTRIBUTES,a0],d0
    ext.w d0
    move.w d0,[a7]
    andi.w #7,[a7]
    move.l [TargetPath],-[a7]
    move.w #GEMDOS_FCREATE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::TARGET,a6]
    bge Created
    move.w #DesktopText::CREATE_FAILED,[a7]
    move.l [TargetPath],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    move.w d0,d7
    cmp.w #2,d7
    .if TOS_VERSION >= $206
    ; A fault: this is no longer the first part, so the file isn't created again.
    beq TestIfFirst
    .else
    beq Create
    .endif
    cmp.w #3,d7
    bne LeaveUncreated
    move.w #1,[IsAborted]
    clr.w d6
    bra EndWithoutCopy
    LeaveUncreated:
    moveq #CopyResult::SKIPPED,d6
    EndWithoutCopy:
    bra.w FreeBuffer
    Created:
    move.w #1,[Frame::IS_CREATED,a6]
    Write:
    move.l [Frame::BUFFER,a6],[a7]
    move.l [Frame::PART,a6],-[a7]
    move.w [Frame::TARGET,a6],-[a7]
    move.w #GEMDOS_FWRITE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    move.l d0,[Frame::WRITTEN,a6]
    bge TestIfFull
    moveq #CopyResult::SKIPPED,d6
    move.l [TargetPath],[a7]
    move.w #GEMDOS_FDELETE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w #DesktopText::COPY_FAILED,[a7]
    CallGem ShowPlainAlert
    cmp.w #2,d0
    bne EndCopy
    move.w #1,[IsAborted]
    clr.w d6
    EndCopy:
    bra.w CloseCopy

    ; When less was written than read, the disk is full: delete the copy and stop.
    TestIfFull:
    move.l [Frame::WRITTEN,a6],d0
    cmp.l [Frame::PART,a6],d0
    beq Written
    move.w #1,[IsAborted]
    clr.w d6
    move.l [TargetPath],[a7]
    move.w #GEMDOS_FDELETE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l [TargetPath],a0
    move.b [a0],[Frame::DRIVE,a6]
    clr.b [Frame::DRIVE_END,a6]
    move.w #DesktopText::DISK_FULL,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DRIVE,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    bra CloseCopy
    Written:
    move.l [Frame::PART,a6],d0
    sub.l d0,[Frame::REST,a6]
    tst.l [Frame::REST,a6]
    beq KeepDate
    TestIfMore:
    tst.l [Frame::REST,a6]
    bge.w NextPart

    ; Give the copy the file's date and time, when the user wants that.
    KeepDate:
    tst.w [KeepsDates]
    beq CloseCopy
    move.w #1,[a7]
    move.w [Frame::TARGET,a6],-[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w #GEMDOS_FDATIME,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    CloseCopy:
    move.w [Frame::TARGET,a6],[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    FreeBuffer:
    move.l [Frame::BUFFER,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7

    ; However it ended, count the file as done, and close it.
    Finish:
    subq.l #1,[FilesLeft]
    move.l [FilesLeft],[a7]
    move.w #CopyDialog::FILES,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    move.l [Frame::OLD_BUFFER,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w [Frame::SOURCE,a6],[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [Frame::FOUND,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7

    ; The icons on the desktop follow a file that has moved.
    cmpi.w #FileOperation::MOVE,[OperationNow]
    bne Answer
    cmp.w #1,d6
    bne Answer
    move.l [TargetPath],[a7]
    move.l [SourcePath],-[a7]
    CallGem RenameIcons
    addq.l #4,a7
    Answer:
    move.w d6,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Gets the memory for <SourcePath> and <TargetPath> and sets them up for an item, and makes the folder that a folder is
;; copied to.
;; In: a7 = the stack, with the return address, the address of the item's path, and that of the path where it goes
;; Out: d0 = 1 for a file, 3 for a folder, 5 when it was skipped, or 0 to end
.proc PreparePaths
    .enum Frame
        LOCALS = -$A
        RESULT = -6
        IS_TARGET_FOLDER = -4
        IS_FOLDER = -2
        PATH = 8
        TARGET = $C
    .endenum
    link a6,#Frame::LOCALS

    ; Get memory for both paths: 500 bytes, doubled until it is enough.
    move.l [Frame::PATH,a6],[a7]
    CallGem MeasureText
    addq.w #5,d0
    move.w d0,[SourceLength]
    move.l [Frame::TARGET,a6],[a7]
    CallGem MeasureText

    add.w #$11,d0
    move.w d0,[TargetLength]
    move.w #COPY_PATH_ROOM,[SourceRoom]
    move.w #COPY_PATH_ROOM,[TargetRoom]
    bra TestSource

    ; `ASL` without a size shifts a word.
    DoubleSource:
    asl [SourceRoom]
    TestSource:
    move.w [SourceLength],d0
    cmp.w [SourceRoom],d0
    bgt DoubleSource
    bra TestTarget
    DoubleTarget:
    asl [TargetRoom]
    TestTarget:
    move.w [TargetLength],d0
    cmp.w [TargetRoom],d0
    bgt DoubleTarget
    movea.w [SourceRoom],a0
    move.l a0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[SourcePath]
    movea.w [TargetRoom],a0
    move.l a0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7

    ; The source, up to its pattern; deleting has no target.
    move.l d0,[TargetPath]
    move.l [SourcePath],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallNear CopyPathStart
    addq.l #4,a7
    move.w d0,[Frame::IS_FOLDER,a6]
    tst.w [OperationNow]
    bne MakeTarget
    tst.w [Frame::IS_FOLDER,a6]
    beq IsFile
    moveq #CopyResult::FOLDER,d0
    bra AnswerKind
    IsFile:
    moveq #1,d0
    AnswerKind:
    bra.w Return
    bra.w Return
    MakeTarget:
    move.l [SourcePath],[a7]
    move.l #ItemNameNow,-[a7]
    CallNear GetLastName
    addq.l #4,a7
    move.l [TargetPath],[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallNear CopyPathStart
    addq.l #4,a7
    move.w d0,[Frame::IS_TARGET_FOLDER,a6]
    beq.w TestTargetFolder
    tst.w [Frame::IS_FOLDER,a6]
    beq.w TestTargetFolder

    ; A folder into a folder: make one with its name there.
    tst.b [ItemNameNow]
    beq.w AnswerFolder
    move.l #TargetPath,[a7]
    move.w [TargetRoom],-[a7]
    move.w [TargetLength],-[a7]
    CallNear GrowPath
    addq.l #4,a7
    move.l #ItemNameNow,[a7]
    move.l [TargetPath],-[a7]
    CallNear PutNameIntoPath
    addq.l #4,a7
    move.l #ItemNameNow,[a7]
    CallNear MakeTargetFolder
    move.w d0,[Frame::RESULT,a6]
    tst.w [Frame::RESULT,a6]
    beq FreePaths
    cmpi.w #CopyResult::SKIPPED,[Frame::RESULT,a6]
    bne AddBackslash
    FreePaths:
    move.l [SourcePath],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [TargetPath],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w [Frame::RESULT,a6],d0
    bra Return
    AddBackslash:
    move.l [TargetPath],[a7]
    move.l #FolderEnd,-[a7]
    CallGem AppendText
    addq.l #4,a7
    AnswerFolder:
    moveq #CopyResult::FOLDER,d0
    bra Return

    ; A file into a folder: put its name there.
    TestTargetFolder:
    tst.w [Frame::IS_TARGET_FOLDER,a6]
    beq AnswerFile
    move.l #TargetPath,[a7]
    move.w [TargetRoom],-[a7]
    move.w [TargetLength],-[a7]
    CallNear GrowPath
    addq.l #4,a7
    move.l [TargetPath],[a7]
    move.l #ItemNameNow,-[a7]
    CallGem AppendText
    addq.l #4,a7
    AnswerFile:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Creates the folder of <TargetPath>, after asking about one that exists.
;; In: a7 = the stack, with the return address, the address of its name
;; Out: d0 = 1, 5 to skip it, or 0 to end
.proc MakeTargetFolder
    .enum Frame
        LOCALS = -$A
        NAME_END = -6
        ANSWER = -2
        NAME = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::NAME,a6],[a7]
    CallNear ShowFolderName
    AskForName:
    move.w #CopyDialog::FOLDER,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear SettleName
    addq.l #4,a7
    bra.w Dispatch

    ; The answers of <SettleName>, through <TargetAnswers>.
    Answer6:
    move.w #1,[IsAborted]
    clr.w d0
    bra.w Return
    Answer5:
    moveq #CopyResult::SKIPPED,d0
    bra.w Return
    Answer0:
    clr.w d0
    bra.w Return
    AnswerMinus9:
    bra AskForName
    Answer1:
    move.l [TargetPath],[a7]
    move.w #GEMDOS_DCREATE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.l d0
    beq FollowIcons
    tst.w [OverwritesUnasked]
    bne.w ShowFoldersLeft
    move.w #DesktopText::FOLDER_FAILED,[a7]
    move.l [TargetPath],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    cmp.w #2,d0
    beq Answer1
    cmpi.w #3,[Frame::ANSWER,a6]
    bne FollowIcons
    move.w #1,[IsAborted]
    clr.w d0
    bra.w Return

    ; The icons on the desktop follow a folder that moves.
    FollowIcons:
    cmpi.w #FileOperation::MOVE,[OperationNow]
    bne Made
    move.l [SourcePath],[a7]
    CallGem FindLastSlash
    move.l d0,[Frame::NAME_END,a6]
    movea.l [Frame::NAME_END,a6],a0
    clr.b [a0]
    move.l [TargetPath],[a7]
    move.l [SourcePath],-[a7]
    CallGem RenameIcons
    addq.l #4,a7
    movea.l [Frame::NAME_END,a6],a0
    move.b #BACKSLASH,[a0]
    Made:
    bra ShowFoldersLeft
    bra ShowFoldersLeft
    Dispatch:
    sub.w #RETRIES_NAME & $FFFF,d0
    cmp.w #$F,d0
    bhi ShowFoldersLeft
    asl.w #2,d0
    movea.w d0,a0
    adda.l #TargetAnswers,a0
    movea.l [a0],a0
    jmp [a0]
    ShowFoldersLeft:
    subq.l #1,[FoldersLeft]
    move.l [FoldersLeft],[a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Deletes the empty folder of <SourcePath>, unless it is the root of a drive.
;; Out: d0 = 1, or 0 to end
.proc DeleteSourceFolder
    .enum Frame
        LOCALS = -$14
        NAME = -$10
        ANSWER = -2
    .endenum
    link a6,#Frame::LOCALS

    ; The root has no name behind the drive's.
    move.l [SourcePath],[a7]
    CallNear CutPattern
    movea.l [SourcePath],a0
    tst.b [2,a0]
    bne ShowName
    moveq #1,d0
    bra.w Return
    ShowName:
    move.l [SourcePath],[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallNear GetLastName
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    CallNear ShowFolderName
    Delete:
    move.l [SourcePath],[a7]
    move.w #GEMDOS_DDELETE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.l d0
    beq Deleted
    move.w #DesktopText::FOLDER_DELETE_FAILED,[a7]
    move.l [SourcePath],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7

    ; The answers: 1 leaves the folder, 2 tries again, 3 stops.
    move.w d0,[Frame::ANSWER,a6]
    cmp.w #2,d0
    beq Delete
    cmpi.w #3,[Frame::ANSWER,a6]
    bne FolderStays
    move.w #1,[IsAborted]
    clr.w d0
    bra Return
    FolderStays:
    bra TestIfDeleting
    Deleted:
    clr.l [a7]
    move.l [SourcePath],-[a7]
    CallGem RenameIcons
    addq.l #4,a7
    TestIfDeleting:
    tst.w [OperationNow]
    bne Answer
    subq.l #1,[FoldersLeft]
    move.l [FoldersLeft],[a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    CallNear ShowProgress
    addq.l #2,a7
    Answer:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Copies a path up to its `*`.
;; In: a7 = the stack, with the return address, the address of the path, and that for the copy
;; Out: d0 = 1 when it had a `*`, or 0
.proc CopyPathStart
    .enum Frame
        PATH = 8
        COPY = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    bra TestLetter
    CopyLetter:
    movea.l [Frame::COPY,a6],a0
    move.b [a5]+,[a0]
    addq.l #1,[Frame::COPY,a6]
    TestLetter:
    tst.b [a5]
    beq EndCopy
    cmpi.b #'*',[a5]
    bne CopyLetter
    EndCopy:
    movea.l [Frame::COPY,a6],a0
    clr.b [a0]
    cmpi.b #'*',[a5]
    bne NoPattern
    moveq #1,d0
    bra Return
    NoPattern:
    clr.w d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Gets twice the memory for a path when another name might not fit any more.
;; In: a7 = the stack, with the return address, its length and the size of its memory, two words, and the address of the
;;   path's address. The caller's length and size don't change (an original fault)
.proc GrowPath
    .enum Frame
        LOCALS = -8
        OLD_PATH = -4
        LENGTH = 8
        SIZE = $A
        PATH = $C
    .endenum
    link a6,#Frame::LOCALS

    ; 12 more bytes are for a name, without its `\`.
    move.w [Frame::LENGTH,a6],d0
    add.w #COPY_NAME_LETTERS,d0
    cmp.w [Frame::SIZE,a6],d0
    ble AddLength
    asl [Frame::SIZE,a6]
    movea.l [Frame::PATH,a6],a0
    move.l [a0],[Frame::OLD_PATH,a6]
    movea.w [Frame::SIZE,a6],a0
    move.l a0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,-[a7]
    movea.l [Frame::PATH,a6],a0
    move.l [a7]+,[a0]
    movea.l [Frame::PATH,a6],a0
    move.l [a0],[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::OLD_PATH,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7

    ; A fault: this changes the arguments, and not the caller's variables.
    AddLength:
    addi.w #COPY_NAME_LETTERS,[Frame::LENGTH,a6]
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
    FindEnd:
    tst.b [a5]+
    bne FindEnd
    cmpi.b #'*',[-2,a5]
    bne AddName

    ; Cut off `*.*`.
    clr.b [-4,a5]
    AddName:
    move.l [Frame::PATH,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem AppendText
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Takes the `\` from the end of a path, or the `\*.*`.
;; In: a7 = the stack, with the return address, the address of the path
.proc CutPattern
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    FindEnd:
    tst.b [a5]+
    bne FindEnd
    cmpi.b #BACKSLASH,[-2,a5]
    bne CutStars
    clr.b [-2,a5]
    bra Return
    CutStars:
    clr.b [-5,a5]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Takes the last name from a path, but not the `\` before it.
;; In: a7 = the stack, with the return address, the address of the path
.proc CutLastName
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    FindEnd:
    tst.b [a5]+
    bne FindEnd
    subq.l #2,a5
    cmpi.b #':',[-1,a5]
    beq Return

    ; Pass over a pattern and its `\`, and look for the `\` in front of the last name.
    cmpi.b #'*',[a5]
    bne FindBackslash
    subq.l #3,a5
    FindBackslash:
    cmpi.b #BACKSLASH,-[a5]
    bne FindBackslash
    clr.b [1,a5]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Finds out whether something with the name of a copy exists, and asks what to do then.
;; In: a7 = the stack, with the return address, the address of the name, and 7 for a file or 8 for a folder, a word
;; Out: d0 = 1 or 4 to go on, 0 to end, 5 to skip it, 6 to stop, or <RETRIES_NAME> when the name has been changed
.proc SettleName
    .enum Frame
        LOCALS = -6
        ANSWER = -6
        ASKS = -4
        IS_FIRST = -2
        NAME = 8
        FIELD = $C
    .endenum
    ; D7: GEMDOS's error, or the answer.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.w #1,[Frame::IS_FIRST,a6]
    move.w [AsksForNames],[Frame::ASKS,a6]
    cmpi.w #CopyDialog::FILE,[Frame::FIELD,a6]
    .if TOS_VERSION >= $206
    bne TryFolder
    .else
    bne.w TryFolder
    .endif

    ; A file: try to open it, unless the user wants the dialog for each one, or none at all.
    tst.w [AsksForNames]
    bne AskAboutFile
    tst.w [OverwritesUnasked]
    beq TryFile
    moveq #1,d0
    bra.w Return
    TryFile:
    clr.w [a7]
    move.l [TargetPath],-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,d7
    blt NoFile
    move.w d7,[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    AskAboutFile:
    move.w [Frame::ASKS,a6],[a7]
    move.w #CopyDialog::FILE,-[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear AskForName
    addq.l #6,a7
    move.w d0,d7
    cmp.w #RETRIES_NAME,d7
    bne AnswerFile
    .if TOS_VERSION < $206
    tst.w [Frame::IS_FIRST,a6]
    beq AnswerFile
    .endif
    tst.w [AsksForNames]
    beq AnswerFile
    .if TOS_VERSION < $206
    clr.w [Frame::IS_FIRST,a6]
    .endif
    clr.w [Frame::ASKS,a6]
    bra TryFile
    AnswerFile:
    move.w d7,d0
    bra.w Return
    NoFile:
    bra.w TestError

    ; A folder: try to go into it.
    TryFolder:
    tst.w [AsksForNames]
    bne AskAboutFolder
    TestFolder:
    movea.l [TargetPath],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    addi.w #-'A' & $FFFF,[a7]
    move.w #GEMDOS_DSETDRV,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [TargetPath],[a7]
    addq.l #2,[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d0,d7
    bne TestError
    AskAboutFolder:
    move.w [Frame::ASKS,a6],[a7]
    move.w #CopyDialog::FOLDER,-[a7]
    move.l [Frame::NAME,a6],-[a7]
    bsr AskForName
    addq.l #6,a7
    move.w d0,[Frame::ANSWER,a6]
    .if TOS_VERSION >= $206
    clr.w [Frame::ASKS,a6]
    cmpi.w #RETRIES_NAME,[Frame::ANSWER,a6]
    beq ClearIsFirst
    cmpi.w #ConflictDialog::OK,[Frame::ANSWER,a6]
    bne UseAnswer
    tst.w [AsksForNames]
    beq UseAnswer
    tst.w [Frame::IS_FIRST,a6]
    beq UseAnswer
    ClearIsFirst:
    clr.w [Frame::IS_FIRST,a6]
    .else
    cmpi.w #RETRIES_NAME,[Frame::ANSWER,a6]
    bne UseAnswer
    tst.w [Frame::IS_FIRST,a6]
    beq UseAnswer
    tst.w [AsksForNames]
    beq UseAnswer
    clr.w [Frame::IS_FIRST,a6]
    clr.w [Frame::ASKS,a6]
    .endif
    bra TestFolder
    UseAnswer:
    move.w [Frame::ANSWER,a6],d0
    bra Return

    ; The file or folder that isn't found, and the path that isn't, leave the name free.
    TestError:
    cmp.w #ERROR_NO_FILE,d7
    beq IsFree
    cmp.w #ERROR_NO_PATH,d7
    bne Failed
    IsFree:
    moveq #1,d0
    bra Return
    Failed:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Shows the dialog about two items with the same name, in which the user can change the new one's name.
;; In: a7 = the stack, with the return address, the address of the name; 7 for a file or 8 for a folder, a word; and 1
;;   when the user has asked for the dialog, or 0 for a name that exists, a word
;; Out: d0 = 4 to go on, 5 to skip it, 6 to stop, or <RETRIES_NAME>
.proc AskForName
    .enum Frame
        LOCALS = -2
        ANSWER = -2
        NAME = 8
        FIELD = $C
        IS_RENAMING = $E
    .endenum
    ; A5: the dialog's tree.
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.w #DesktopTree::CONFLICT,[a7]
    CallGem GetTree

    ; Put the name into both fields.
    movea.l d0,a5
    clr.w [a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear ConvertName
    addq.l #4,a7
    movea.l [ConflictDialog::NAME * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [a0],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [ConflictDialog::NEW_NAME * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [a0],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; The title says why the dialog comes: for the user's wish, or for a name that exists.
    tst.w [Frame::IS_RENAMING,a6]
    beq TellConflict
    move.l #NewNameText,d0
    bra Show
    TellConflict:
    move.l #ConflictText,d0
    Show:
    movea.l [ConflictDialog::TITLE * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a1
    move.l d0,[a1]
    clr.w [a7]
    CallGem ShowBusy
    move.w #DesktopTree::CONFLICT,[a7]
    CallGem ShowDialog
    clr.w [a7]
    move.l a5,-[a7]
    CallGem AskInDialog
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    bra.w TestAnswer

    ; OK was chosen. With another name, change the path, and have the caller try again.
    TestIfRenamed:
    move.l [Frame::NAME,a6],[a7]
    movea.l [ConflictDialog::NEW_NAME * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [a0],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne TestIfItself
    move.l [Frame::NAME,a6],[a7]
    movea.l [ConflictDialog::NEW_NAME * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [a0],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [CopyDialogTree],a0
    move.w [Frame::FIELD,a6],d1
    muls #ScreenObject::SIZE,d1
    movea.l [ScreenObject::DETAILS,a0,d1.l],a0
    move.l [a0],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #1,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear ConvertName
    addq.l #4,a7
    move.l [TargetPath],[a7]
    CallNear CutLastName
    move.l [TargetPath],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.w #RETRIES_NAME,[Frame::ANSWER,a6]
    bra EndOk

    ; With the same name, leave out what would be copied onto itself.
    TestIfItself:
    cmpi.w #CopyDialog::FOLDER,[Frame::FIELD,a6]
    bne ComparePaths
    move.l [SourcePath],[a7]
    CallNear CutPattern
    ComparePaths:
    move.l [TargetPath],[a7]
    move.l [SourcePath],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq RestoreBackslash
    move.w #ConflictDialog::SKIP,[Frame::ANSWER,a6]
    RestoreBackslash:
    cmpi.w #CopyDialog::FOLDER,[Frame::FIELD,a6]
    bne EndOk
    move.l [SourcePath],[a7]
    move.l #FolderEnd,-[a7]
    CallGem AppendText
    addq.l #4,a7
    EndOk:
    bra ShowCopying
    EndOther:
    bra ShowCopying
    bra ShowCopying
    TestAnswer:
    cmp.w #ConflictDialog::OK,d0
    beq.w TestIfRenamed
    cmp.w #ConflictDialog::SKIP,d0
    beq EndOther
    cmp.w #ConflictDialog::QUIT,d0
    beq EndOther

    ; Show the dialog about copying again.
    ShowCopying:
    move.w #1,[a7]
    CallGem ShowBusy
    tst.w [ShowsProgress]
    beq RestoreName
    move.w #DesktopTree::COPY,[a7]
    CallGem ShowDialog

    ; Turn the name back into GEMDOS's form, unless that is done already.
    RestoreName:
    cmpi.w #RETRIES_NAME,[Frame::ANSWER,a6]
    beq Answer
    move.w #1,[a7]
    move.l [Frame::NAME,a6],-[a7]
    bsr ConvertName
    addq.l #4,a7
    Answer:
    move.w [Frame::ANSWER,a6],d0
    ReturnGem SAVED_A5
.endproc

;; Converts a file's name into the form for a dialog, or back.
;; In: a7 = the stack, with the return address, the address of the name, and 0 for the dialog's form or 1 for GEMDOS's,
;;   a word
.proc ConvertName
    .enum Frame
        LOCALS = -$12
        COPY = -$E
        NAME = 8
        IS_BACK = $C
    .endenum
    link a6,#Frame::LOCALS
    tst.w [Frame::IS_BACK,a6]
    beq ToDialog
    move.l a6,[a7]
    addi.l #Frame::COPY,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem JoinFileName
    addq.l #4,a7
    bra PutBack
    ToDialog:
    move.l a6,[a7]
    addi.l #Frame::COPY,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem SplitFileName
    addq.l #4,a7
    PutBack:
    move.l [Frame::NAME,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::COPY,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Copies the last name of a path.
;; In: a7 = the stack, with the return address, the address for the name, and that of the path
.proc GetLastName
    .enum Frame
        NAME = 8
        PATH = $C
    .endenum
    ; A5: the place in the name. A4: the path. A3: the place in it.
    link a6,#0
    movem.l d7/a3-a5,-[a7]

    ; Find the last name, or that of the folder when the path ends with a pattern.
    movea.l [Frame::NAME,a6],a5
    movea.l [Frame::PATH,a6],a4
    movea.l a4,a3
    clr.b [a5]
    FindEnd:
    tst.b [a3]+
    bne FindEnd
    subq.l #2,a3
    cmpi.b #'*',[a3]
    bne TestIfRoot
    subq.l #3,a3
    TestIfRoot:
    cmpi.b #':',[-1,a3]
    bne FindBackslash
    moveq #1,d0
    bra Return
    FindBackslash:
    cmpi.b #BACKSLASH,-[a3]
    bne FindBackslash
    bra CopyLetter
    TestIfEnd:
    tst.b [a5]+
    bne CopyLetter
    moveq #1,d0
    bra Return

    ; Copy it up to its end or its `\`.
    CopyLetter:
    addq.l #1,a3
    move.b [a3],d0
    ext.w d0
    move.b d0,[a5]
    cmp.w #BACKSLASH,d0
    bne TestIfEnd

    ; End it without the `\`.
    clr.b [a5]
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Shows a number in the dialog about copying, when it is on the screen.
;; In: a7 = the stack, with the return address, the object, a word, and the number, a long word
.proc ShowProgress
    .enum Frame
        OBJECT = 8
        NUMBER = $A
    .endenum
    link a6,#-4
    tst.w [ShowsProgress]
    beq Return

    ; Put it into the field, and draw it.
    move.l [Frame::NUMBER,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [CopyDialogTree],-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    move.w [Frame::OBJECT,a6],[a7]
    move.l [CopyDialogTree],-[a7]
    CallGem DrawPart
    addq.l #4,a7
    Return:
    ReturnGem 0
.endproc

;; Shows a name in the dialog about copying, when it is on the screen.
;; In: a7 = the stack, with the return address, the object, a word, and the address of the name
.proc ShowProgressName
    .enum Frame
        OBJECT = 8
        NAME = $A
    .endenum
    link a6,#-4
    tst.w [ShowsProgress]
    beq Return

    ; The dialog has names in a form of their own; the caller gets the name back as it was.
    clr.w [a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear ConvertName
    addq.l #4,a7
    movea.l [CopyDialogTree],a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    movea.l [ScreenObject::DETAILS,a0,d1.l],a0
    move.l [a0],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #1,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear ConvertName
    addq.l #4,a7
    move.w [Frame::OBJECT,a6],[a7]
    move.l [CopyDialogTree],-[a7]
    CallGem DrawPart
    addq.l #4,a7
    Return:
    ReturnGem 0
.endproc

;; Shows a folder's name in the dialog about copying, and no file's name.
;; In: a7 = the stack, with the return address, the address of the name
.proc ShowFolderName
    .enum Frame
        NAME = 8
    .endenum
    link a6,#-4
    tst.w [ShowsProgress]
    beq Return

    ; Put the name into the folder's field.
    clr.w [a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear ConvertName
    addq.l #4,a7
    movea.l [CopyDialogTree],a0
    movea.l [CopyDialog::FOLDER * ScreenObject::SIZE + ScreenObject::DETAILS,a0],a0
    move.l [a0],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #1,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear ConvertName
    addq.l #4,a7

    ; No file.
    movea.l [CopyDialogTree],a0
    movea.l [CopyDialog::FILE * ScreenObject::SIZE + ScreenObject::DETAILS,a0],a0
    move.l [a0],[a7]
    move.l #EmptyNameField,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; Draw the box with the two names.
    move.w [DesktopSpace + Rectangle::HEIGHT],[a7]
    move.w [DesktopSpace + Rectangle::WIDTH],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #8,-[a7]
    move.w #CopyDialog::NAMES,-[a7]
    move.l [CopyDialogTree],-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    Return:
    ReturnGem 0
.endproc
