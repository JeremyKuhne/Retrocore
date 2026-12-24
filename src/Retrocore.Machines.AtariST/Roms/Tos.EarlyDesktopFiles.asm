; retrocore: style=strict
;; TOS 1.00 AND 1.02: COPYING AND DELETING
;;
;; What walks through folders to count, copy and delete what is in them, with its dialogs. Tos.DesktopFiles.asm has the
;; later versions'. Tos.asm describes the system as a whole.

;; Draws a dialog in the middle of the screen where one was shown already.
;; In: a7 = the stack, with the return address and the dialog's tree
;; Uses: d0-d2, a0-a2
.proc RedrawDialog
    .enum Frame
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        TREE = 8
    .endenum
    link a6,#-$C
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    ReturnGem 0
.endproc

;; Shows <DesktopDialog::CONFLICT> and waits for a button. When there is a dialog with the numbers of the files, it is
;; drawn again after it, with its button `OK` pressed as it was.
;; Uses: d0-d2, a0-a2
.proc ShowNameConflict
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    .if TOS_VERSION < $102
    clr.w [a7]
    CallGem ShowBusy
    .endif
    tst.w [DesktopData::SHOWED_CONFLICT,a5]
    beq IsFirst
    move.l [DesktopData::CONFLICT_TREE,a5],[a7]
    CallGem RedrawDialog
    bra RunIt
    IsFirst:
    move.l [DesktopData::CONFLICT_TREE,a5],[a7]
    CallGem ShowDialog
    move.w #1,[DesktopData::SHOWED_CONFLICT,a5]
    RunIt:
    clr.w [a7]
    move.l [DesktopData::CONFLICT_TREE,a5],-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    tst.w [DesktopData::SHOWS_PROGRESS,a5]
    beq Return
    clr.w [a7]
    .if TOS_VERSION < $102
    move.w #ObjectState::SELECTED,-[a7]
    move.w #CopyDialog::OK,-[a7]
    .else
    move.l #CopyDialog::OK << 16 | ObjectState::SELECTED,-[a7]
    .endif
    move.l [DesktopData::COPY_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    move.l [DesktopData::COPY_TREE,a5],[a7]
    CallGem RedrawDialog
    clr.w [a7]
    clr.w -[a7]
    move.w #CopyDialog::OK,-[a7]
    move.l [DesktopData::COPY_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    Return:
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
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    clr.l -[a7]
    .endif
    move.w #3,-[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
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
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    clr.l -[a7]
    .endif
    clr.w -[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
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
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    move.l a6,[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindObjectPlaceAndYield
    adda.l #10,a7
    .if TOS_VERSION < $102
    move.w [Frame::SIZE + 2,a6],[a7]
    move.w [Frame::SIZE,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    .endif
    clr.w -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    .if TOS_VERSION < $102
    adda.l #14,a7
    .else
    adda.l #16,a7
    .endif
    ReturnGem 0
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

;; Takes the last folder out of a path, so that its pattern is that of the folder above.
.proc LeaveFolder
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    bra FindEnd
    RepeatTestIt2:
    addq.l #1,a5
    FindEnd:
    tst.b [a5]
    bne RepeatTestIt2
    bra FindLastBackslash
    RepeatTestIt3:
    subq.l #1,a5
    FindLastBackslash:
    cmpi.b #'\',[a5]
    bne RepeatTestIt3
    subq.l #1,a5
    bra FindBackslashBefore
    RepeatTestIt:
    subq.l #1,a5
    FindBackslashBefore:
    cmpi.b #BACKSLASH,[a5]
    bne RepeatTestIt
    move.l a5,[a7]
    move.l #FolderPattern2,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem SAVED_A5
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
    cmpi.b #'\',[a5]
    bne RepeatTestIt2
    move.l a5,[a7]
    move.l #FolderPattern3,-[a7]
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
    cmpi.b #'\',[a5]
    bne RepeatTestIt2
    addq.l #1,a5
    move.l a3,[a7]
    addi.l #DesktopData::LAST_NAME,[a7]
    move.l a5,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a4,[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::LAST_NAME,[a7]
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
    cmpi.w #-$20,[GemdosAnswer]
    bgt HasFailed

    ; The AES's numbers of the errors are other ones: GEMDOS's number, made positive, less 31.
    move.w [GemdosAnswer],d0
    not.w d0
    move.w d0,[a7]
    addi.w #-$1E,[a7]
    CallGem ShowGemdosErrorAndYield
    HasFailed:
    clr.w d0
    bra Return
    Answer:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Deletes a file, and shows an alert for an error as <CheckGemdosAnswer>.
;; In: a7 = the stack, with the return address and the file's path
;; Out: d0 = 1 when it was deleted, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc DeleteOneFile
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-4
    move.l [Frame::PATH,a6],[a7]
    CallGem CallFdelete
    CallGem CheckGemdosAnswer
    ReturnGem 0
.endproc

.if TOS_VERSION < $102

;; Copies a file. When there is one of its name, <DesktopDialog::CONFLICT> asks for another name; with the same one,
;; that file is replaced, and `Cancel` leaves out only this file.
;;
;; Two faults: the source stays open when the name was made empty, or when an alert has told of an error in the copy
;; other than a full disk, and then so does the target.
;; In: a7 = the stack, with the return address, the file's path, that of the copy, which changes with the name, and the
;;   file's time, date and attributes, three words
;; Out: d0 = 1, or 0 after an error
;; Uses: d1-d2, a0-a2
.proc CopyFile
    .enum Frame
        WRITTEN = -8
        READ = -6
        TARGET_HANDLE = -4
        SOURCE_HANDLE = -2
        SOURCE = 8
        TARGET = $C
        TIME = $10
        DATE = $12
        ATTRIBUTES = $14
    .endenum
    link a6,#-8
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::SOURCE,a6],a5
    movea.l [DesktopState],a4
    ; D7: whether to copy. D6: whether to look for a file of the name. D5: the answer.
    moveq #1,d7
    clr.w [a7]
    move.l a5,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,[Frame::SOURCE_HANDLE,a6]
    CallGem CheckGemdosAnswer
    move.w d0,d5
    bne IsOpen
    move.w d5,d0
    bra.w Return
    IsOpen:
    moveq #1,d6
    bra.w TestIfNamed
    TestName:
    clr.w d7
    moveq #1,d5
    clr.w [a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,[Frame::TARGET_HANDLE,a6]
    tst.w [GemdosFailed]
    beq IsThere
    cmpi.w #GEM_NO_FILE,[GemdosAnswer]
    bne IsOtherError
    ; There is no file of this name: the copy can be made.
    moveq #1,d7
    bra IsTested
    IsOtherError:
    CallGem CheckGemdosAnswer
    move.w d0,d5
    IsTested:
    clr.w d6
    bra.w TestIfNamed
    IsThere:
    ; A file of this name is there: the dialog shows its name twice, the second time to change it.
    move.w [Frame::TARGET_HANDLE,a6],[a7]
    CallGem CallFclose
    move.l a4,[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    move.l a5,-[a7]
    CallGem GetFormName
    addq.l #4,a7
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem GetFormName
    addq.l #4,a7
    move.l a4,[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    move.w #ConflictDialog::NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.w #ConflictDialog::NEW_NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a4,[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    CallGem ShowNameConflict
    move.w #ConflictDialog::QUIT,[a7]
    move.w #ConflictDialog::COPY,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    move.w d0,d7
    tst.w d7
    beq IsLeftOut
    move.w #1,[a7]
    CallGem ShowBusy
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.w #ConflictDialog::NEW_NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq TakeName
    clr.w d6
    TakeName:
    move.l a4,[a7]
    addi.l #DesktopData::PLAIN_NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    tst.b [DesktopData::PLAIN_NAME,a4]
    bne HasName
    clr.w d6
    move.w d6,d7
    bra NameTaken
    HasName:
    move.l [Frame::TARGET,a6],[a7]
    CallGem PutPatternIntoPath
    move.l a4,[a7]
    addi.l #DesktopData::PLAIN_NAME,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    NameTaken:
    bra TestIfNamed
    IsLeftOut:
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    clr.w d7
    move.w d7,d6
    TestIfNamed:
    tst.w d6
    bne.w TestName
    tst.w d7
    beq StartCopy
    tst.w d5
    beq StartCopy

    ; The copy isn't read-only.
    move.w [Frame::ATTRIBUTES,a6],[a7]
    andi.w #~1 & $FFFF,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CallFcreate
    addq.l #4,a7
    move.w d0,[Frame::TARGET_HANDLE,a6]
    StartCopy:
    move.w d7,[Frame::READ,a6]
    bra TestIfMore
    CopyPart:
    CallGem CheckGemdosAnswer
    move.w d0,d5
    beq TestIfMore

    ; Each turn tests what the last call has answered.
    move.l [DesktopData::COPY_BUFFER,a4],[a7]
    move.w [DesktopData::COPY_BYTES,a4],-[a7]
    move.w [Frame::SOURCE_HANDLE,a6],-[a7]
    CallGem CallFread
    addq.l #4,a7
    move.w d0,[Frame::READ,a6]
    CallGem CheckGemdosAnswer
    move.w d0,d5
    beq TestIfMore
    tst.w [Frame::READ,a6]
    beq TestIfMore
    move.l [DesktopData::COPY_BUFFER,a4],[a7]
    move.w [Frame::READ,a6],-[a7]
    move.w [Frame::TARGET_HANDLE,a6],-[a7]
    CallGem CallFwrite
    addq.l #4,a7
    move.w d0,[Frame::WRITTEN,a6]
    CallGem CheckGemdosAnswer
    move.w d0,d5
    beq TestIfMore
    move.w [Frame::READ,a6],d0
    cmp.w [Frame::WRITTEN,a6],d0
    beq TestIfMore
    clr.l [a7]
    move.w #DesktopText::DISK_FULL,-[a7]
    move.w #1,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d5
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    move.w [Frame::TARGET_HANDLE,a6],[a7]
    CallGem CallFclose
    move.l [Frame::TARGET,a6],[a7]
    CallGem DeleteOneFile
    TestIfMore:
    tst.w [Frame::READ,a6]
    beq IsCopied
    tst.w d5
    bne CopyPart
    IsCopied:
    ; It gets the date and the time of the file.
    tst.w d7
    beq HasClosed
    tst.w d5
    beq HasClosed
    move.w [Frame::DATE,a6],[a7]
    move.w [Frame::TIME,a6],-[a7]
    move.w [Frame::TARGET_HANDLE,a6],-[a7]
    CallGem CallFdatime
    addq.l #4,a7
    CallGem CheckGemdosAnswer
    move.w d0,d5
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    move.w [Frame::TARGET_HANDLE,a6],[a7]
    CallGem CallFclose
    HasClosed:
    move.w d5,d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

.else

;; Copies a file. When there is one of its name, <DesktopDialog::CONFLICT> asks for another name; with the same one,
;; that file is replaced, and `Cancel` leaves out only this file. A file that fits into the memory is read whole before
;; the copy is made.
;;
;; Two faults: after an error in writing, the answer is that of setting the date. The source, when it doesn't fit into
;; the memory, then stays open.
;; In: a7 = the stack, with the return address, the file's path, that of the copy, which changes with the name, and the
;;   file's time, date and attributes, three words
;; Out: d0 = 1, or 0 after an error
;; Uses: d1-d2, a0-a2
.proc CopyFile
    .enum Frame
        WRITTEN = -$C
        READ = -8
        TARGET_HANDLE = -4
        SOURCE_HANDLE = -2
        SOURCE = 8
        TARGET = $C
        TIME = $10
        ATTRIBUTES = $14
    .endenum
    link a6,#-$C
    movem.l d4-d7/a4-a5,-[a7]
    movea.l [Frame::SOURCE,a6],a5
    movea.l [DesktopState],a4
    ; D7: whether the file has more than what was read, and is still open. D6: the answer. D5: whether to look for a
    ; file of the name.
    clr.w d7
    clr.w [a7]
    move.l a5,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,[Frame::SOURCE_HANDLE,a6]
    CallGem CheckGemdosAnswer
    move.w d0,d6
    bne IsOpen
    move.w d6,d0
    bra.w Return
    IsOpen:
    move.l [DesktopData::COPY_BUFFER,a4],[a7]
    move.l [DesktopData::COPY_BYTES,a4],-[a7]
    move.w [Frame::SOURCE_HANDLE,a6],-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,[Frame::READ,a6]
    CallGem CheckGemdosAnswer
    move.w d0,d6
    bne IsRead
    move.w d6,d0
    bra.w Return
    IsRead:
    move.l [DesktopData::COPY_BYTES,a4],d0
    cmp.l [Frame::READ,a6],d0
    bne IsWhole
    moveq #1,d7
    bra TakeNames
    IsWhole:
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    TakeNames:
    move.l a4,[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    move.l a5,-[a7]
    CallGem GetFormName
    addq.l #4,a7
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem GetFormName
    addq.l #4,a7
    TestName:
    moveq #1,d5
    clr.w [a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,[Frame::TARGET_HANDLE,a6]
    tst.w [GemdosFailed]
    beq IsThere
    cmpi.w #GEM_NO_FILE,[GemdosAnswer]
    beq.w MakeTarget
    CallGem CheckGemdosAnswer
    move.w d0,d6
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    move.w d6,d0
    bra.w Return
    bra.w TestIfNamed
    IsThere:
    ; A file of this name is there: the dialog shows its name twice, the second time to change it.
    move.w [Frame::TARGET_HANDLE,a6],[a7]
    CallGem CallFclose
    move.l a4,[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    move.w #ConflictDialog::NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.w #ConflictDialog::NEW_NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    CallGem ShowNameConflict
    move.w #ConflictDialog::QUIT,[a7]
    move.w #ConflictDialog::COPY,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    tst.w d0
    beq.w IsLeftOut
    move.w #1,[a7]
    CallGem ShowBusy
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.w #ConflictDialog::NEW_NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq TakeName
    ; The file itself needs no copy.
    move.l [Frame::TARGET,a6],[a7]
    move.l a5,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq IsReplaced
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    moveq #1,d0
    bra.w Return
    bra TakeName
    IsReplaced:
    clr.w d5
    TakeName:
    move.l a4,[a7]
    addi.l #DesktopData::PLAIN_NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    tst.b [DesktopData::PLAIN_NAME,a4]
    bne HasName
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    moveq #1,d0
    bra.w Return
    HasName:
    bra NameTaken
    IsLeftOut:
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    moveq #1,d0
    bra.w Return
    NameTaken:
    move.l [Frame::TARGET,a6],[a7]
    CallGem PutPatternIntoPath
    move.l a4,[a7]
    addi.l #DesktopData::PLAIN_NAME,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    move.l a4,[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    TestIfNamed:
    tst.w d5
    bne.w TestName
    MakeTarget:
    ; The copy isn't read-only.
    move.w [Frame::ATTRIBUTES,a6],[a7]
    andi.w #~1 & $FFFF,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CallFcreate
    addq.l #4,a7
    move.w d0,[Frame::TARGET_HANDLE,a6]
    CallGem CheckGemdosAnswer
    move.w d0,d6
    bne CopyPart
    move.w d6,d0
    bra.w Return
    CopyPart:
    move.l [DesktopData::COPY_BUFFER,a4],[a7]
    move.l [Frame::READ,a6],-[a7]
    move.w [Frame::TARGET_HANDLE,a6],-[a7]
    move.w #GEMDOS_FWRITE,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,[Frame::WRITTEN,a6]
    CallGem CheckGemdosAnswer
    move.w d0,d6
    beq TestIfMore
    move.l [Frame::READ,a6],d0
    cmp.l [Frame::WRITTEN,a6],d0
    beq TestIfMore
    clr.l [a7]
    move.l #1 << 16 | DesktopText::DISK_FULL,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w [Frame::TARGET_HANDLE,a6],[a7]
    CallGem CallFclose
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    move.l [Frame::TARGET,a6],[a7]
    CallGem DeleteOneFile
    clr.w d0
    bra Return
    TestIfMore:
    tst.w d7
    beq NoMore
    tst.w d6
    beq NoMore
    move.l [DesktopData::COPY_BUFFER,a4],[a7]
    move.l [DesktopData::COPY_BYTES,a4],-[a7]
    move.w [Frame::SOURCE_HANDLE,a6],-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,[Frame::READ,a6]
    CallGem CheckGemdosAnswer
    move.w d0,d6
    move.l [DesktopData::COPY_BYTES,a4],d0
    cmp.l [Frame::READ,a6],d0
    beq IsReadToo
    move.w [Frame::SOURCE_HANDLE,a6],[a7]
    CallGem CallFclose
    clr.w d7
    IsReadToo:
    bra TestRead
    NoMore:
    bra IsCopied
    TestRead:
    tst.w d6
    bne.w CopyPart
    IsCopied:
    ; It gets the date and the time of the file.
    move.l [Frame::TIME,a6],-[a7]
    move.w [Frame::TARGET_HANDLE,a6],-[a7]
    CallGem CallFdatime
    addq.l #6,a7
    CallGem CheckGemdosAnswer
    move.w d0,d6
    move.w [Frame::TARGET_HANDLE,a6],[a7]
    CallGem CallFclose
    move.w d6,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

.endif

;; Does the work for a folder with all that is in it. It goes down into a folder as it comes to it, and deletes a folder
;; after its files. A search for each depth is kept in <DesktopData::SEARCHES>.
;;
;; Three faults: a folder deeper than <FOLDER_DEPTH> is left out without a word, and so is one whose name starts with a
;; point. When a folder of the name is already where one is copied to, the work ends there.
;; In: a7 = the stack, with the return address, the work, <FileWork::COUNT>, <FileWork::DELETE> or <FileWork::COPY>, a
;;   word, the tree of the dialog with the numbers, or 0, the folder's path and that for the copy, both with the pattern
;;   `*.*`, and the addresses of the words with the files and the folders that are left
;; Out: d0 = 1 when all was done, and 0 after an error; <FolderDepth> = how many folders were in each other at most
;; Uses: d1-d2, a0-a2
.proc WorkOnFolder
    .enum Frame
        WORK = 8
        DIALOG = $A
        SOURCE = $E
        TARGET = $12
        FILE_COUNT = $16
        FOLDER_COUNT = $1A
    .endenum
    link a6,#0
    movem.l d2-d7/a3-a5,-[a7]
    ; A5: the path for the copy. A4: a place in the path. A3: <DesktopData>. D7: whether there is more. D6: whether the
    ; search has been at a folder's end. D5: the answer. D4: how deep the folder is. D3: the same, counted from the last
    ; folder that has ended.
    movea.l [Frame::TARGET,a6],a5
    movea.l [DesktopState],a3
    clr.w d4
    moveq #1,d3
    move.w #1,[FolderDepth]
    move.l a3,d0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES,[a7]
    CallGem CallFsetdta
    move.w #HIDDEN_AND_FOLDERS,[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    moveq #1,d5
    move.w d5,d7
    bra.w TestIfMore
    TestFound:
    clr.w d6
    tst.w [GemdosFailed]
    beq.w TestItem
    cmpi.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    beq IsFolderEnd
    cmpi.w #GEM_NO_FILE,[GemdosAnswer]
    bne.w IsOtherError
    ; No more files: that is the end of a folder.
    IsFolderEnd:
    move.w [Frame::WORK,a6],d0
    bra ChooseFolderWork
    CountFolder:
    addq.l #1,[DesktopData::FOLDER_COUNT,a3]
    bra ShowFolders
    DeleteFolder:
    movea.l [Frame::SOURCE,a6],a4
    bra TestLetter
    NextLetter:
    move.b [a4]+,d0
    ext.w d0
    TestLetter:
    cmpi.b #'*',[a4]
    bne NextLetter
    subq.l #1,a4
    clr.b [a4]
    move.l [Frame::SOURCE,a6],[a7]
    CallGem CallDdelete
    CallGem CheckGemdosAnswer
    move.w d0,d5
    move.l [Frame::SOURCE,a6],[a7]
    move.l #SourcePattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    bra ShowFolders
    IsCopied:
    bra ShowFolders
    ChooseFolderWork:
    tst.w d0
    beq CountFolder
    cmp.w #FileWork::DELETE,d0
    beq DeleteFolder
    cmp.w #FileWork::COPY,d0
    beq IsCopied
    ShowFolders:
    tst.l [Frame::DIALOG,a6]
    beq LeaveIt
    movea.l [Frame::FOLDER_COUNT,a6],a0
    subq.w #1,[a0]
    move.l [Frame::FOLDER_COUNT,a6],[a7]
    move.l #FolderCountFormat,-[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::FOLDERS_TEXT,[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l a3,[a7]
    addi.l #DesktopData::FOLDERS_TEXT,[a7]
    move.w [DesktopData::FOLDERS_FIELD,a3],-[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w [DesktopData::FOLDERS_FIELD,a3],[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem ShowDialogObject
    addq.l #4,a7
    LeaveIt:
    moveq #1,d6
    cmp.w [FolderDepth],d3
    ble GoUp
    move.w d3,[FolderDepth]
    GoUp:
    moveq #1,d3
    subq.w #1,d4
    tst.w d4
    bge IsNotTop
    clr.w d7
    bra HasLeft
    IsNotTop:
    move.l [Frame::SOURCE,a6],[a7]
    CallGem LeaveFolder
    cmpi.w #FileWork::COPY,[Frame::WORK,a6]
    bne UseSearch
    move.l a5,[a7]
    CallGem LeaveFolder
    UseSearch:
    move.l a3,d0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES,[a7]
    CallGem CallFsetdta
    HasLeft:
    bra TestItem
    IsOtherError:
    CallGem CheckGemdosAnswer
    move.w d0,d5
    TestItem:
    tst.w d6
    bne.w FindNext
    tst.w d5
    beq.w FindNext
    movea.l a3,a0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    adda.l d1,a0

    ; A folder in it is entered, and the search below passes over its first entry, `.`, at once. A file is worked on.
    btst #4,[DesktopData::SEARCHES + FileMatch::ATTRIBUTES,a0]
    beq.w IsFile
    movea.l a3,a0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    adda.l d1,a0
    cmpi.b #'.',[DesktopData::SEARCHES + FileMatch::NAME,a0]
    beq.w ItemDone
    cmp.w #FOLDER_DEPTH,d4
    bge ItemDone
    move.l a3,d0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES + FileMatch::NAME,[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem PutFolderIntoPath
    addq.l #4,a7
    cmpi.w #FileWork::COPY,[Frame::WORK,a6]
    bne EnterIt
    move.l a3,d0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES + FileMatch::NAME,[a7]
    move.l a5,-[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    move.l a5,[a7]
    CallGem CallDcreate
    CallGem CheckGemdosAnswer
    move.w d0,d5
    move.l a5,[a7]
    move.l #TargetPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    EnterIt:
    addq.w #1,d4
    addq.w #1,d3
    move.l a3,d0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES,[a7]
    CallGem CallFsetdta
    tst.w d5
    beq ItemDone
    move.w #HIDDEN_AND_FOLDERS,[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    ItemDone:
    bra.w FindNext
    IsFile:
    tst.w [Frame::WORK,a6]
    beq HasPath
    move.l a3,d0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES + FileMatch::NAME,[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    HasPath:
    move.w [Frame::WORK,a6],d0
    bra.w ChooseFileWork
    CountFile:
    addq.l #1,[DesktopData::FILE_COUNT,a3]
    movea.l a3,a0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    adda.l d1,a0
    move.l [DesktopData::SEARCHES + FileMatch::BYTES,a0],d0
    add.l d0,[DesktopData::BYTE_COUNT,a3]
    bra.w RestorePath
    DeleteIt:
    move.l [Frame::SOURCE,a6],[a7]
    CallGem DeleteOneFile
    move.w d0,d5
    bra RestorePath
    CopyIt:
    move.l a3,d0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SEARCHES + FileMatch::NAME,[a7]
    move.l a5,-[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    movea.l a3,a0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    adda.l d1,a0
    move.b [DesktopData::SEARCHES + FileMatch::ATTRIBUTES,a0],d0
    ext.w d0
    move.w d0,[a7]
    movea.l a3,a0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    adda.l d1,a0
    move.w [DesktopData::SEARCHES + FileMatch::DATE,a0],-[a7]
    movea.l a3,a0
    move.w d4,d1
    muls #FileMatch::SIZE,d1
    adda.l d1,a0
    move.w [DesktopData::SEARCHES + FileMatch::TIME,a0],-[a7]
    move.l a5,-[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem CopyFile
    adda.l #12,a7
    move.w d0,d5
    move.l a5,[a7]
    CallGem PutPatternIntoPath
    bra RestorePath
    ChooseFileWork:
    tst.w d0
    beq.w CountFile
    cmp.w #FileWork::DELETE,d0
    beq DeleteIt
    cmp.w #FileWork::COPY,d0
    beq CopyIt
    RestorePath:
    tst.w [Frame::WORK,a6]
    beq ShowFiles
    move.l [Frame::SOURCE,a6],[a7]
    CallGem PutPatternIntoPath
    ShowFiles:
    tst.l [Frame::DIALOG,a6]
    beq FindNext
    movea.l [Frame::FILE_COUNT,a6],a0
    subq.w #1,[a0]
    move.l [Frame::FILE_COUNT,a6],[a7]
    move.l #FileCountFormat,-[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::FILES_TEXT,[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l a3,[a7]
    addi.l #DesktopData::FILES_TEXT,[a7]
    move.w [DesktopData::FILES_FIELD,a3],-[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w [DesktopData::FILES_FIELD,a3],[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem ShowDialogObject
    addq.l #4,a7
    FindNext:
    tst.w d7
    beq TestIfMore
    CallGem CallFsnext
    TestIfMore:
    tst.w d7
    beq Return
    tst.w d5
    bne.w TestFound
    Return:
    move.w d5,d0
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the next part of a path, and ends the path behind it.
;; In: a7 = the stack, with the return address, the address in the path from which to look for a backslash, and that of
;;   the whole path
;; Out: d0 = the address of the part, behind the backslash
;; Uses: d1-d2, a0-a2
.proc CutNextPart
    .enum Frame
        PART = 8
        PATH = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PART,a6],a5
    movea.l [Frame::PATH,a6],a4
    bra FindStart
    NextLetter:
    move.b [a5]+,d0
    ext.w d0
    FindStart:
    cmpi.b #BACKSLASH,[a5]
    beq IsFound
    tst.b [a5]
    bne NextLetter
    IsFound:
    move.b [a5]+,d0
    ext.w d0
    bra TestPlace
    GoOn:
    move.b [a4]+,d0
    ext.w d0
    TestPlace:
    cmpa.l a5,a4
    bne GoOn
    bra FindEnd
    NextLetter2:
    move.b [a4]+,d0
    ext.w d0
    FindEnd:
    cmpi.b #BACKSLASH,[a4]
    beq EndIt
    tst.b [a4]
    bne NextLetter2
    EndIt:
    clr.b [a4]
    move.l a5,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Whether a selected folder would be copied into itself, which an alert then tells.
;;
;; Two faults: only the last of the selected folders is looked at. And only the last pair of names at the same depth is
;; compared, so that a folder can't go to another branch that has a folder of its name at its place, nor to the folder
;; it is in or one above, but for the root.
;; In: a7 = the stack, with the return address, the path of the files, the first <ListedFile>, and the path to copy to
;; Out: d0 = 1 when files can be copied, and 0 when not
;; Uses: d1-d2, a0-a2
.proc CanCopyTo
    .enum Frame
        DESKTOP = -$E
        LENGTH = -$A
        FOLDER = -8
        HAS_FOLDER = -4
        IS_SAME = -2
        SOURCE = 8
        FILES = $C
        TARGET = $10
    .endenum
    link a6,#-$E
    movem.l d7/a3-a5,-[a7]
    move.l [DesktopState],[Frame::DESKTOP,a6]
    movea.l [Frame::SOURCE,a6],a0
    move.b [a0],d0
    ext.w d0
    movea.l [Frame::TARGET,a6],a1
    move.b [a1],d1
    ext.w d1
    cmp.w d1,d0
    beq IsSameDrive
    moveq #1,d0
    bra.w Return
    IsSameDrive:
    clr.w [Frame::HAS_FOLDER,a6]
    movea.l [Frame::FILES,a6],a3
    bra TestFile
    NextFile:
    cmpi.w #-1,[ListedFile::ITEM,a3]
    beq StepFile
    move.w [ListedFile::ITEM,a3],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::DESKTOP,a6],d0
    movea.l d0,a0
    btst #0,[DesktopData::ITEMS + ScreenObject::STATE + 1,a0]
    beq StepFile
    cmpi.b #FOLDER_ATTRIBUTE,[ListedFile::ATTRIBUTES,a3]
    bne StepFile
    move.w #1,[Frame::HAS_FOLDER,a6]
    move.l a3,[Frame::FOLDER,a6]
    StepFile:
    movea.l [a3],a3
    TestFile:
    move.l a3,d0
    bne NextFile
    tst.w [Frame::HAS_FOLDER,a6]
    beq.w CanCopy
    movea.l [Frame::DESKTOP,a6],a5
    adda.l #DesktopData::SOURCE_PATH,a5
    movea.l [Frame::DESKTOP,a6],a4
    adda.l #DesktopData::TARGET_PATH,a4
    clr.w [Frame::IS_SAME,a6]
    NextPart:
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem MeasureText

    ; The folder's name takes the place of the pattern `*.*`.
    move.w d0,[Frame::LENGTH,a6]
    movea.w [Frame::LENGTH,a6],a0
    adda.l [Frame::DESKTOP,a6],a0
    clr.b [DesktopData::SOURCE_PATH - 3,a0]
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l [Frame::FOLDER,a6],-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l #TargetPattern2,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l a5,-[a7]
    CallGem CutNextPart
    addq.l #4,a7
    movea.l d0,a5
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l a4,-[a7]
    CallGem CutNextPart
    addq.l #4,a7
    movea.l d0,a4
    move.l #AllFilesPattern,[a7]
    move.l a5,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne IsEnd
    move.l #AllFilesPattern2,[a7]
    move.l a4,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne IsEnd
    move.l a5,[a7]
    move.l a4,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq IsOther
    moveq #1,d0
    bra HasCompared
    IsOther:
    clr.w d0
    HasCompared:
    move.w d0,[Frame::IS_SAME,a6]
    bra GoOn
    IsEnd:
    bra HasEnd
    GoOn:
    bra.w NextPart
    HasEnd:
    tst.w [Frame::IS_SAME,a6]
    beq CanCopy
    clr.l [a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::BAD_COPY,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | DesktopText::BAD_COPY,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra Return
    CanCopy:
    moveq #1,d0
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Counts, deletes or copies the selected files and folders of a list. To delete or copy, a dialog can show how many
;; are left, and it starts with a question.
;;
;; A fault: `Cancel` in the dialog for a folder whose name is taken ends all the work, while for a file it leaves out
;; only this one.
;; In: a7 = the stack, with the return address, the work, <FileWork::COUNT>, <FileWork::DELETE> or <FileWork::COPY>, a
;;   word, the path of the files, the first <ListedFile>, the path to copy to, and three addresses: of the words with
;;   the files and the folders, which are told or, to delete or copy, given to count down, and for the bytes, a long
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc WorkOnFiles
    .enum Frame
        IS_GOING_ON = -$10
        IS_WANTED = -$E
        NEXT = -$C
        FREE = -8
        DIALOG = -4
        WORK = 8
        SOURCE = $A
        FILES = $E
        TARGET = $12
        FILE_COUNT = $16
        FOLDER_COUNT = $1A
        BYTE_COUNT = $1E
    .endenum
    ; A5: the <ListedFile> records. A4: <DesktopData>.
    link a6,#-$18
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [DesktopState],a4
    clr.l [Frame::DIALOG,a6]
    clr.w [DesktopData::SHOWED_CONFLICT,a4]
    clr.w [DeepestFolder]
    move.w [Frame::WORK,a6],d0
    bra.w ChooseStart
    StartToCount:
    clr.l [DesktopData::FILE_COUNT,a4]
    clr.l [DesktopData::FOLDER_COUNT,a4]
    clr.l [DesktopData::BYTE_COUNT,a4]
    bra.w TestDialog
    StartToDelete:
    move.w [DesktopData::ASKS_TO_DELETE,a4],[DesktopData::SHOWS_PROGRESS,a4]
    beq IsUnasked
    move.l [DesktopData::DELETE_TREE,a4],[Frame::DIALOG,a6]
    move.w #CopyDialog::FILES,[DesktopData::FILES_FIELD,a4]
    move.w #CopyDialog::FOLDERS,[DesktopData::FOLDERS_FIELD,a4]
    move.w #CopyDialog::OK,[DesktopData::OK_BUTTON,a4]
    move.w #CopyDialog::CANCEL,[DesktopData::CANCEL_BUTTON,a4]
    IsUnasked:
    .if TOS_VERSION < $102
    bra.w TestDialog
    .else
    bra TestDialog
    .endif
    StartToCopy:
    CallGem MeasureFreeMemory
    .if TOS_VERSION < $102
    move.l d0,[Frame::FREE,a6]
    move.l [Frame::FREE,a6],d0
    cmp.l #MOST_COPY_BYTES,d0
    ble IsLess
    moveq #MOST_COPY_BYTES - $10000,d0
    bra HasSize
    IsLess:
    move.l [Frame::FREE,a6],d0
    HasSize:
    move.w d0,[DesktopData::COPY_BYTES,a4]
    subi.w #512,[DesktopData::COPY_BYTES,a4]
    clr.l d0
    move.w [DesktopData::COPY_BYTES,a4],d0
    move.l d0,[a7]
    .else
    move.l d0,[DesktopData::COPY_BYTES,a4]
    subi.l #512,[DesktopData::COPY_BYTES,a4]
    move.l [DesktopData::COPY_BYTES,a4],[a7]
    .endif
    CallGem CallMalloc
    move.l d0,[DesktopData::COPY_BUFFER,a4]
    move.w [DesktopData::ASKS_TO_COPY,a4],[DesktopData::SHOWS_PROGRESS,a4]
    beq IsUnasked2
    move.l [DesktopData::COPY_TREE,a4],[Frame::DIALOG,a6]
    move.w #CopyDialog::FILES,[DesktopData::FILES_FIELD,a4]
    move.w #CopyDialog::FOLDERS,[DesktopData::FOLDERS_FIELD,a4]
    move.w #CopyDialog::OK,[DesktopData::OK_BUTTON,a4]
    move.w #CopyDialog::CANCEL,[DesktopData::CANCEL_BUTTON,a4]
    IsUnasked2:
    .if TOS_VERSION < $102
    bra TestDialog
    .endif
    bra TestDialog
    ChooseStart:
    tst.w d0
    .if TOS_VERSION < $102
    beq.w StartToCount
    .else
    beq StartToCount
    .endif
    cmp.w #FileWork::DELETE,d0
    .if TOS_VERSION < $102
    beq.w StartToDelete
    .else
    beq StartToDelete
    .endif
    cmp.w #FileWork::COPY,d0
    beq StartToCopy
    TestDialog:
    tst.l [Frame::DIALOG,a6]
    beq.w HasNoDialog
    move.l [Frame::FILE_COUNT,a6],[a7]
    move.l #FileCountFormat2,-[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::FILES_TEXT,[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l a4,[a7]
    addi.l #DesktopData::FILES_TEXT,[a7]
    move.w [DesktopData::FILES_FIELD,a4],-[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l [Frame::FOLDER_COUNT,a6],[a7]
    move.l #FolderCountFormat2,-[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::FOLDERS_TEXT,[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l a4,[a7]
    addi.l #DesktopData::FOLDERS_TEXT,[a7]
    move.w [DesktopData::FOLDERS_FIELD,a4],-[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #1,[DesktopData::SHOWED_CONFLICT,a4]
    move.l [Frame::DIALOG,a6],[a7]
    CallGem ShowDialog
    clr.w [a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    .if TOS_VERSION < $102
    move.w [DesktopData::CANCEL_BUTTON,a4],[a7]
    move.w [DesktopData::OK_BUTTON,a4],-[a7]
    .else
    move.l [DesktopData::OK_BUTTON,a4],-[a7]
    .endif
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem TakeSelection
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    move.w d0,[Frame::IS_WANTED,a6]
    tst.w [Frame::IS_WANTED,a6]
    beq IsAnswered
    move.w #1,[a7]
    CallGem ShowBusy
    IsAnswered:
    bra TestAnswer
    HasNoDialog:
    move.w #1,[Frame::IS_WANTED,a6]
    TestAnswer:
    tst.w [Frame::IS_WANTED,a6]
    beq.w EndWork
    movea.l [Frame::FILES,a6],a5
    move.w #1,[Frame::IS_GOING_ON,a6]
    bra.w TestFile
    ; Each selected file or folder.
    NextFile:
    move.l [a5],[Frame::NEXT,a6]
    cmpi.w #-1,[ListedFile::ITEM,a5]
    beq.w StepFile
    movea.l a4,a0
    move.w [ListedFile::ITEM,a5],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[DesktopData::ITEMS + ScreenObject::STATE + 1,a0]
    beq.w StepFile
    move.l a4,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    cmpi.w #FileWork::COPY,[Frame::WORK,a6]
    bne HasPaths
    move.l a4,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l [Frame::TARGET,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    HasPaths:
    cmpi.b #FOLDER_ATTRIBUTE,[ListedFile::ATTRIBUTES,a5]
    bne.w IsFile
    move.l a5,[a7]
    addi.l #ListedFile::NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem PutFolderIntoPath
    addq.l #4,a7
    move.w [Frame::WORK,a6],d0
    bra.w ChooseFolderWork
    MakeFolder:
    move.l a5,[a7]
    addi.l #ListedFile::NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    move.l #PathEndText,[a7]
    CallGem CallFsetdta
    move.w #HIDDEN_AND_FOLDERS,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    tst.w d0
    beq IsNew

    ; A folder or a file of the name counts as an error of `Dcreate`.
    move.w #1,[GemdosFailed]
    move.w #GEM_NO_ACCESS,[GemdosAnswer]
    bra TryIt
    IsNew:
    move.l a4,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CallDcreate
    TryIt:
    bra.w TestIfMade
    TestFolderError:
    cmpi.w #GEM_NO_ACCESS,[GemdosAnswer]
    bne.w IsOtherError
    move.l a4,[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    move.l a5,-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem SplitFileName
    addq.l #4,a7
    clr.b [DesktopData::NEW_NAME,a4]
    move.l a4,[a7]
    addi.l #DesktopData::OLD_NAME,[a7]
    move.w #ConflictDialog::NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.w #ConflictDialog::NEW_NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    CallGem ShowNameConflict
    move.w #ConflictDialog::QUIT,[a7]
    move.w #ConflictDialog::COPY,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    move.w d0,[Frame::IS_GOING_ON,a6]
    tst.w [Frame::IS_GOING_ON,a6]
    beq.w IsAsked
    move.w #1,[a7]
    CallGem ShowBusy
    move.l a4,[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    move.w #ConflictDialog::NEW_NAME,-[a7]
    move.l [DesktopData::CONFLICT_TREE,a4],-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a4,[a7]
    addi.l #DesktopData::PLAIN_NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::NEW_NAME,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    move.l a4,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem PutPatternIntoPath
    tst.b [DesktopData::PLAIN_NAME,a4]
    beq IsEmpty
    move.l a4,[a7]
    addi.l #DesktopData::PLAIN_NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    move.w #HIDDEN_AND_FOLDERS,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    tst.w d0
    beq IsNew2
    move.w #1,[GemdosFailed]
    move.w #GEM_NO_ACCESS,[GemdosAnswer]
    bra IsTried
    IsNew2:
    move.l a4,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CallDcreate
    IsTried:
    bra IsAsked
    IsEmpty:
    clr.w [Frame::IS_GOING_ON,a6]
    IsAsked:
    bra TestIfMade
    IsOtherError:
    clr.w [Frame::IS_GOING_ON,a6]
    TestIfMade:
    tst.w [GemdosFailed]
    beq FolderMade
    tst.w [Frame::IS_GOING_ON,a6]
    bne.w TestFolderError
    FolderMade:
    move.l a4,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l #TargetPattern3,-[a7]
    CallGem AppendText
    addq.l #4,a7
    bra WorkInFolder
    ChooseFolderWork:
    cmp.w #FileWork::COPY,d0
    beq.w MakeFolder
    WorkInFolder:
    tst.w [Frame::IS_GOING_ON,a6]
    beq FolderDone
    move.l [Frame::FOLDER_COUNT,a6],[a7]
    move.l [Frame::FILE_COUNT,a6],-[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    move.w [Frame::WORK,a6],-[a7]
    CallGem WorkOnFolder
    adda.l #18,a7
    move.w d0,[Frame::IS_GOING_ON,a6]
    move.w [FolderDepth],d0
    cmp.w [DeepestFolder],d0
    ble FolderDone
    move.w [FolderDepth],[DeepestFolder]
    FolderDone:
    bra.w StepFile
    IsFile:
    tst.w [Frame::WORK,a6]
    beq HasPath
    move.l a5,[a7]
    addi.l #ListedFile::NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    HasPath:
    move.w [Frame::WORK,a6],d0
    bra ChooseFileWork
    CountIt:
    addq.l #1,[DesktopData::FILE_COUNT,a4]
    move.l [ListedFile::BYTES,a5],d0
    add.l d0,[DesktopData::BYTE_COUNT,a4]
    bra IsDone
    DeleteIt:
    move.l a4,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem DeleteOneFile
    move.w d0,[Frame::IS_GOING_ON,a6]
    bra IsDone
    CopyIt:
    move.l a5,[a7]
    addi.l #ListedFile::NAME,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    move.b [ListedFile::ATTRIBUTES,a5],d0
    ext.w d0
    move.w d0,[a7]
    .if TOS_VERSION < $102
    move.w [ListedFile::DATE,a5],-[a7]
    move.w [ListedFile::TIME,a5],-[a7]
    .else
    move.l [ListedFile::TIME,a5],-[a7]
    .endif
    move.l a4,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CopyFile
    adda.l #12,a7
    move.w d0,[Frame::IS_GOING_ON,a6]
    move.l a4,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem PutPatternIntoPath
    bra IsDone
    ChooseFileWork:
    tst.w d0
    beq CountIt
    cmp.w #FileWork::DELETE,d0
    beq DeleteIt
    cmp.w #FileWork::COPY,d0
    beq CopyIt
    IsDone:
    tst.w [Frame::WORK,a6]
    beq ShowFiles
    move.l [Frame::SOURCE,a6],[a7]
    CallGem PutPatternIntoPath
    ShowFiles:
    tst.l [Frame::DIALOG,a6]
    beq StepFile
    movea.l [Frame::FILE_COUNT,a6],a0
    subq.w #1,[a0]
    move.l [Frame::FILE_COUNT,a6],[a7]
    move.l #FileCountFormat3,-[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::FILES_TEXT,[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l a4,[a7]
    addi.l #DesktopData::FILES_TEXT,[a7]
    move.w [DesktopData::FILES_FIELD,a4],-[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w [DesktopData::FILES_FIELD,a4],[a7]
    move.l [Frame::DIALOG,a6],-[a7]
    CallGem ShowDialogObject
    addq.l #4,a7
    StepFile:
    movea.l [Frame::NEXT,a6],a5
    TestFile:
    move.l a5,d0
    beq EndWork
    tst.w [Frame::IS_GOING_ON,a6]
    bne.w NextFile
    EndWork:
    move.w [Frame::WORK,a6],d0
    bra ChooseEnd
    TellCounts:
    move.l [DesktopData::FILE_COUNT,a4],d0
    movea.l [Frame::FILE_COUNT,a6],a1
    move.w d0,[a1]
    move.l [DesktopData::FOLDER_COUNT,a4],d0
    movea.l [Frame::FOLDER_COUNT,a6],a1
    move.w d0,[a1]
    movea.l [Frame::BYTE_COUNT,a6],a0
    move.l [DesktopData::BYTE_COUNT,a4],[a0]
    bra HideIt
    HasDeleted:
    bra HideIt
    FreeBuffer:
    move.l [DesktopData::COPY_BUFFER,a4],[a7]
    CallGem CallMfree, CallMfree2
    bra HideIt
    ChooseEnd:
    tst.w d0
    beq TellCounts
    cmp.w #FileWork::DELETE,d0
    beq HasDeleted
    cmp.w #FileWork::COPY,d0
    beq FreeBuffer
    HideIt:
    ; What the dialogs have covered is drawn again, by the place of <DesktopDialog::CONFLICT>.
    tst.w [DesktopData::SHOWED_CONFLICT,a4]
    beq Return
    move.l [DesktopData::CONFLICT_TREE,a4],[a7]
    CallGem HideDialog
    Return:
    moveq #1,d0
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc
