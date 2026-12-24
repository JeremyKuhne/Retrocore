; retrocore: style=strict
;; TOS 1.04: WHAT THE DESKTOP DOES WITH FILES AND ICONS
;;
;; Alerts, windows that are read anew, new folders, and what happens when icons are dropped somewhere. Then the objects
;; for the icons, and the start of a program. Tos.asm describes the system as a whole.

;; Shows one of the Desktop's alerts.
;; Out: d0 = the number of the button
.proc ShowDesktopAlert
    .enum Frame
        BUTTON = 8
        NUMBER = $A
        VALUES = $C
    .endenum
    ; A5: the text.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [DesktopBuffer],a5
    movea.l [DesktopState],a4
    pea [DesktopData::MESSAGE_TEXT,a4]
    move.w [Frame::NUMBER,a6],-[a7]
    move.w #TEXT_RESOURCE,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7

    ; With values, the text is one for <FormatText>.
    tst.l [Frame::VALUES,a6]
    beq DoShowAlertAndYield
    move.l [Frame::VALUES,a6],[a7]
    move.l [DesktopData::MESSAGE_TEXT,a4],-[a7]
    move.l a5,-[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l a5,[DesktopData::MESSAGE_TEXT,a4]
    DoShowAlertAndYield:
    move.l [DesktopData::MESSAGE_TEXT,a4],[a7]
    move.w [Frame::BUTTON,a6],-[a7]
    CallGem ShowAlertAndYield
    addq.l #2,a7
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Sends a message about a window's rectangle.
.proc SendWindowMessage
    .enum Frame
        LOCALS = -$14
        UNUSED = -$14
        MESSAGE = -$10
        AREA = -8
        KIND = 8
        PROGRAM = $A
        WINDOW = $C
        X = $E
        Y = $10
        WIDTH = $12
        HEIGHT = $14
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::KIND,a6],[Frame::MESSAGE,a6]
    move.w [DesktopId],[Frame::MESSAGE + 2,a6]
    clr.w [Frame::MESSAGE + 4,a6]
    move.w [Frame::WINDOW,a6],[Frame::MESSAGE + 6,a6]
    move.w [Frame::X,a6],[Frame::AREA,a6]
    move.w [Frame::Y,a6],[Frame::AREA + Rectangle::Y,a6]
    move.w [Frame::WIDTH,a6],[Frame::AREA + Rectangle::WIDTH,a6]
    move.w [Frame::HEIGHT,a6],[Frame::AREA + Rectangle::HEIGHT,a6]
    pea [Frame::MESSAGE,a6]
    move.w #16,-[a7]
    move.w [DesktopId],-[a7]
    CallGem SendMessageAndYield
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Reads the folders of windows anew: those with a path, or all of a drive.
.proc RefreshPath
    .enum Frame
        PATH = 8
        IS_WHOLE_PATH = $C
    .endenum
    ; A5: the <DesktopWindow>. D7: its number, from the top window down.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    move.w #1,[a7]
    CallGem ShowBusy
    moveq #4,d7
    bra TestIndex
    RepeatDoFindWindowByOrder:
    move.w d7,[a7]
    CallGem FindWindowByOrder
    movea.l d0,a5
    tst.w [DesktopWindow::WINDOW,a5]
    beq StepIndex
    tst.w [Frame::IS_WHOLE_PATH,a6]
    beq TestPath
    move.l [Frame::PATH,a6],[a7]
    move.l [DesktopWindow::FOLDER,a5],-[a7]
    addq.l #8,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq Skip
    move.l a5,[a7]
    CallNear RefreshWindow
    Skip:
    bra StepIndex

    ; Only the first character, the drive's letter, counts.
    TestPath:
    movea.l [DesktopWindow::FOLDER,a5],a0
    move.b [8,a0],d0
    ext.w d0
    movea.l [Frame::PATH,a6],a1
    move.b [a1],d1
    ext.w d1
    cmp.w d1,d0
    bne StepIndex
    move.l a5,[a7]
    CallNear RefreshWindow
    StepIndex:
    subq.w #1,d7
    TestIndex:
    tst.w d7
    bne RepeatDoFindWindowByOrder
    clr.w [a7]
    CallGem ShowBusy
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Reads the folder of a window anew, in all windows that show it.
.proc RefreshSameFolder
    .enum Frame
        LOCALS = -4
        PATH = -4
        WINDOW = 8
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w #1,[a7]
    CallGem ShowBusy
    move.l [DesktopWindow::FOLDER,a5],d0
    addq.l #8,d0
    move.l d0,[Frame::PATH,a6]
    moveq #4,d7
    bra TestIndex
    RepeatDoFindWindowByOrder:
    move.w d7,[a7]
    CallGem FindWindowByOrder
    movea.l d0,a5
    tst.w [DesktopWindow::WINDOW,a5]
    beq StepIndex
    move.l [Frame::PATH,a6],[a7]
    move.l [DesktopWindow::FOLDER,a5],-[a7]
    addq.l #8,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq StepIndex
    move.l a5,[a7]
    CallNearest RefreshWindow
    StepIndex:
    subq.w #1,d7
    TestIndex:
    tst.w d7
    bne RepeatDoFindWindowByOrder
    clr.w [a7]
    CallGem ShowBusy
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Reads a window's folder anew, and has the window drawn.
.proc RefreshWindow
    .enum Frame
        LOCALS = -8
        AREA = -8
        WINDOW = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem ReadFolder
    move.w #1,[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.l a5,[a7]
    CallGem MakeInfoLine

    ; A new information line, and a message to the Desktop itself to draw the window.
    clr.l -[a7]
    pea [DesktopWindow::INFO,a5]
    move.w #WindowField::INFO,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.w #12,a7
    pea [Frame::AREA,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowArea
    addq.l #8,a7
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    move.w [DesktopId],-[a7]
    move.w #GemMessageKind::REDRAW,-[a7]
    CallNear SendWindowMessage
    adda.w #14,a7
    ReturnGem SAVED_A5
.endproc

;; Asks for a name and makes a folder in a window's folder.
;; Out: d0 = 1, or 0 when the window's folder is too deep
.proc MakeNewFolder
    .enum Frame
        LOCALS = -$4E
        FOUND = -$4C
        UNUSED = -$20
        NAME = -$1A
        FORM_NAME = -$C
        WINDOW = 8
    .endenum
    ; A3: the place. D5: the depth. D6: whether to go on. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopState],a0
    move.l [DesktopData::FOLDER_TREE,a0],d7
    movea.l [DesktopWindow::FOLDER,a5],a4
    movea.l [DesktopState],a3
    adda.l #DesktopData::SOURCE_PATH,a3
    move.l a3,[a7]
    pea [FolderRecord::PATH,a4]

    ; There may be 8 `\` in the path, that before the pattern included.
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w d5
    bra TestIt
    RepeatTestIt:
    cmpi.b #BACKSLASH,[a3]
    bne TestIt
    addq.w #1,d5
    TestIt:
    tst.b [a3]+
    bne RepeatTestIt
    cmp.w #8,d5
    ble RepeatClearFormName
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TOO_DEEP,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return

    ; The dialog. It comes again when the name was taken and the user wants to try another one.
    RepeatClearFormName:
    clr.b [Frame::FORM_NAME,a6]
    pea [Frame::FORM_NAME,a6]
    move.w #FolderDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    clr.w d6
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    cmp.w #FolderDialog::OK,d0
    bne.w TestGoesOn
    move.w #1,[a7]
    CallGem ShowBusy
    pea [Frame::FORM_NAME,a6]
    move.w #FolderDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    adda.w #10,a7
    pea [Frame::NAME,a6]
    pea [Frame::FORM_NAME,a6]
    CallGem JoinFileName
    addq.l #8,a7

    ; Without a name nothing is made.
    tst.b [Frame::NAME,a6]
    beq.w TestGoesOn
    pea [Frame::NAME,a6]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem PutNameIntoPath
    addq.l #8,a7
    move.l a6,[a7]
    addi.l #Frame::FOUND,[a7]
    CallGem CallFsetdta
    move.w #HIDDEN_AND_FOLDERS,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    tst.w d0
    beq DoCallDcreate
    clr.l [a7]
    move.l #1 << 16 | DesktopText::BAD_FOLDER_NAME,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    subq.w #1,d0
    beq SetGoesOn
    clr.w d0
    bra SetGoesOn2
    SetGoesOn:
    moveq #1,d0
    SetGoesOn2:
    move.w d0,d6
    bra DoPutPatternIntoPath

    ; `Dcreate`. The answer <GEM_NO_ACCESS> is taken for a full directory.
    DoCallDcreate:
    move.l [DesktopState],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CallDcreate
    cmpi.w #GEM_NO_ACCESS,[GemdosAnswer]
    bne DoCheckGemdosAnswer
    clr.l [a7]
    move.l #1 << 16 | DesktopText::DISK_FULL,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    bra DoPutPatternIntoPath
    DoCheckGemdosAnswer:
    CallGem CheckGemdosAnswer
    tst.w d0
    beq DoPutPatternIntoPath
    move.l a5,[a7]
    CallNear RefreshSameFolder
    DoPutPatternIntoPath:
    move.l [DesktopState],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem PutPatternIntoPath
    TestGoesOn:
    tst.w d6
    bne.w RepeatClearFormName
    clr.w [a7]
    CallGem ShowBusy
    moveq #1,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Counts the selected files, and then deletes, copies or moves them.
;; Out: d0 = 1 when that was done or tried, and 0 when it wasn't
.proc DoFileWork
    .enum Frame
        LOCALS = -8
        BYTES = -8
        FOLDERS = -4
        FILES = -2
        WORK = 8
        FOLDER = $A
    .endenum
    ; A4: the place. D6: the depth. D7: the work, <FileWork>.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    move.w [Frame::WORK,a6],d7
    movea.l [Frame::FOLDER,a6],a5
    cmp.w #-1,d7
    beq.w Answer
    pea [Frame::BYTES,a6]
    pea [Frame::FOLDERS,a6]
    pea [Frame::FILES,a6]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [FolderRecord::FILES,a5],-[a7]
    pea [FolderRecord::PATH,a5]
    clr.w -[a7]
    CallGem WorkOnFiles
    adda.w #26,a7
    tst.w d0
    bne TestWork
    clr.w d0
    bra.w Return
    TestWork:
    cmp.w #FileWork::COPY,d7
    beq DoCanCopyTo
    cmp.w #FileWork::MOVE,d7
    bne DoWorkOnFiles

    ; To copy, the target mustn't be in what is copied, and the path mustn't get too deep. The test adds the depth of
    ; the last selected folder at its old place to that of the target, so it isn't the depth that the copy gets. When
    ; only files are selected, <FolderDepth> is what earlier work has left.
    DoCanCopyTo:
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [FolderRecord::FILES,a5],-[a7]
    pea [FolderRecord::PATH,a5]
    CallGem CanCopyTo
    addq.l #8,a7
    tst.w d0
    beq Skip2
    move.w [FolderDepth],d6
    subq.w #2,d6
    movea.l [DesktopState],a4
    adda.l #DesktopData::TEXT,a4
    bra TestIt
    RepeatTestIt:
    cmpi.b #BACKSLASH,[a4]
    bne TestIt
    addq.w #1,d6
    TestIt:
    tst.b [a4]+
    bne RepeatTestIt
    cmp.w #9,d6
    ble Skip
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TOO_DEEP,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra Return
    Skip:
    bra DoWorkOnFiles
    Skip2:
    clr.w d0
    bra Return
    DoWorkOnFiles:
    pea [Frame::BYTES,a6]
    pea [Frame::FOLDERS,a6]
    pea [Frame::FILES,a6]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [FolderRecord::FILES,a5],-[a7]
    pea [FolderRecord::PATH,a5]
    move.w d7,-[a7]
    CallGem WorkOnFiles
    adda.w #26,a7
    moveq #1,d0
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Does what dropping a folder's selected files on an icon means: a drive gets copies, and the trash can deletes them.
;; Out: d0 = 1 when that was done or tried, else 0
.proc DropOnItem
    .enum Frame
        LOCALS = -6
        RESULT = -6
        DETAILS = -4
        FOLDER = 8
        ITEM = $C
        OBJECT = $10
    .endenum
    ; D7: the work, <FileWork>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::ITEM,a6],a5
    moveq #-1,d7
    move.l a5,d0
    beq.w DoIt
    move.w [InstalledItem::KIND,a5],d0
    bra TestIt
    RepeatDoShowDesktopAlert:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    bra DoIt
    RepeatSetWork:
    moveq #1,d7
    bra DoIt

    ; The drive's root is the target.
    RepeatDoGetObjectDetails:
    move.w [Frame::OBJECT,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::DETAILS,a6]
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LETTER,a0],d0
    and.w #$FF,d0
    movea.l [DesktopState],a1
    move.b d0,[DesktopData::TEXT,a1]
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT + 1,[a7]
    move.l #DropPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    moveq #FileWork::COPY,d7
    bra DoIt
    TestIt:
    cmp.w #ItemKind::DRIVE,d0
    beq RepeatDoGetObjectDetails
    cmp.w #ItemKind::TRASH,d0
    beq RepeatSetWork
    cmp.w #ItemKind::CARTRIDGE,d0
    beq RepeatDoShowDesktopAlert

    ; After that the windows are read anew: for a drive those that show its root, and for both kinds those that show the
    ; files' folder.
    DoIt:
    move.l [Frame::FOLDER,a6],[a7]
    move.w d7,-[a7]
    CallNear DoFileWork
    addq.l #2,a7
    move.w d0,[Frame::RESULT,a6]
    tst.w [Frame::RESULT,a6]
    beq Answer
    cmpi.w #ItemKind::DRIVE,[InstalledItem::KIND,a5]
    bne TestKind
    move.w #1,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::TEXT,[a7]
    CallNear RefreshPath
    addq.l #4,a7
    bra DoRefreshPath
    TestKind:
    cmpi.w #ItemKind::TRASH,[InstalledItem::KIND,a5]
    bne Answer
    DoRefreshPath:
    move.w #1,[a7]
    move.l [Frame::FOLDER,a6],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallNear RefreshPath
    addq.l #4,a7
    Answer:
    move.w [Frame::RESULT,a6],d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Copies the selected files into a folder that a window shows, or into one in it.
;; Out: d0 = 1 when that was done or tried, else 0
.proc CopyIntoPath
    .enum Frame
        LOCALS = -2
        RESULT = -2
        FOLDER = 8
        PATH = $C
        ITEM = $10
        FILE = $14
    .endenum
    ; A3: the place.
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::ITEM,a6],a5
    movea.l [Frame::FILE,a6],a4
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [DesktopState],a3
    adda.l #DesktopData::TEXT,a3
    bra TestIt

    ; The pattern gives way to the folder's name.
    RepeatStepPlace:
    addq.l #1,a3
    TestIt:
    cmpi.b #'*',[a3]
    bne RepeatStepPlace
    clr.b [a3]
    move.l a5,d0
    beq DoAppendText
    cmpi.w #ItemKind::FOLDER,[InstalledItem::KIND,a5]
    bne DoAppendText
    move.l a3,[a7]
    pea [ListedFile::NAME,a4]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l d0,a3
    pea [-1,a3]
    move.l #FolderPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    bra DoCopyTextToEnd
    DoAppendText:
    move.l a3,[a7]
    move.l #AllFilesPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7

    ; The path is kept, as the work changes it, and the windows with either folder are read anew.
    DoCopyTextToEnd:
    move.l #RefreshedPath,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::TEXT,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::FOLDER,a6],[a7]
    move.w #FileWork::COPY,-[a7]
    CallNear DoFileWork
    addq.l #2,a7
    move.w d0,[Frame::RESULT,a6]
    tst.w [Frame::RESULT,a6]
    beq Answer
    move.w #1,[a7]
    move.l #RefreshedPath,-[a7]
    CallNear RefreshPath
    addq.l #4,a7
    move.w #1,[a7]
    move.l [Frame::FOLDER,a6],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallNear RefreshPath
    addq.l #4,a7
    Answer:
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Handles files that were dragged from a window to an icon on the desktop.
;; Out: d0 = what <DropOnItem> says, or for files of the cartridge what the alert has left
.proc DropFilesOnIcon
    .enum Frame
        LOCALS = -$C
        UNUSED = -$C
        ITEM = -8
        WINDOW_RECORD = -4
        WINDOW = 8
        OBJECT = $A
    .endenum
    link a6,#Frame::LOCALS
    clr.l [a7]
    clr.l -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    CallGem FindInstalledItem
    adda.w #10,a7
    move.l d0,[Frame::ITEM,a6]
    move.w [Frame::WINDOW,a6],[a7]
    CallGem FindDesktopWindow
    move.l d0,[Frame::WINDOW_RECORD,a6]

    ; From the cartridge nothing can be copied or deleted.
    movea.l [DesktopState],a0
    move.l [DesktopData::CARTRIDGE_NAME,a0],[a7]
    move.l [Frame::WINDOW_RECORD,a6],-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq DoDropOnItem
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::KIND,a0],d0
    bra TestIt
    RepeatDoShowDesktopAlert:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    bra Skip
    DoShowGemdosErrorAndYield:
    move.w #GEM_NO_ACCESS,[a7]
    CallGem ShowGemdosErrorAndYield
    bra Skip
    TestIt:
    cmp.w #ItemKind::DRIVE,d0
    beq RepeatDoShowDesktopAlert
    cmp.w #ItemKind::TRASH,d0
    beq DoShowGemdosErrorAndYield
    cmp.w #ItemKind::CARTRIDGE,d0
    beq RepeatDoShowDesktopAlert
    Skip:
    bra Return
    DoDropOnItem:
    move.w [Frame::OBJECT,a6],[a7]
    move.l [Frame::ITEM,a6],-[a7]
    movea.l [Frame::WINDOW_RECORD,a6],a0
    move.l [DesktopWindow::FOLDER,a0],-[a7]
    CallNear DropOnItem
    addq.l #8,a7
    Return:
    ReturnGem 0
.endproc

;; Handles a drive's icon that was dragged into a window: copies all that is in its root.
;; Out: d0 = 1 when that was done or tried, else 0, but the caller's D7 when there is no <FolderRecord> left
.proc DropDriveOnto
    .enum Frame
        LOCALS = -4
        DETAILS = -4
        OBJECT = 8
        WINDOW = $A
        ITEM = $E
        FILE = $12
        TARGET = $16
    .endenum
    ; D7: the result.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::OBJECT,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::DETAILS,a6]
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LETTER,a0],[a7]
    CallGem CanUseDrive
    tst.w d0
    bne DoMakeFolderRecord
    clr.w d0
    bra.w Return
    DoMakeFolderRecord:
    move.w #HIDDEN_AND_FOLDERS,[a7]

    ; A <FolderRecord> for the root, in which all files count as selected.
    move.l #EveryKind,-[a7]
    move.l #EveryName,-[a7]
    move.l #NoFolders4,-[a7]
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LETTER,a0],-[a7]
    CallGem MakeFolderRecord
    adda.w #14,a7
    movea.l d0,a4
    move.l a4,d0
    BranchOver beq, Answer
    move.l a4,[a7]
    CallGem ReadFolder
    clr.w d7
    tst.l [FolderRecord::FILES,a4]
    beq DoFreeFolderRecord
    movea.l [FolderRecord::FILES,a4],a5
    bra SetState
    RepeatClearItem:
    clr.w [ListedFile::ITEM,a5]
    movea.l [a5],a5
    SetState:
    move.l a5,d0
    bne RepeatClearItem
    movea.l [DesktopState],a0
    move.w #ObjectState::SELECTED,[DesktopData::ITEMS + ScreenObject::STATE,a0]
    tst.l [Frame::WINDOW,a6]
    beq DoDropOnItem
    move.l [Frame::FILE,a6],[a7]
    move.l [Frame::ITEM,a6],-[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::FOLDER,a0],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    move.l a4,-[a7]
    CallNear CopyIntoPath
    adda.w #12,a7
    move.w d0,d7
    bra ClearState

    ; Nothing calls it without a window. It would drop the files on an icon.
    DoDropOnItem:
    move.w [Frame::TARGET,a6],[a7]
    move.l [Frame::ITEM,a6],-[a7]
    move.l a4,-[a7]
    CallNear DropOnItem
    addq.l #8,a7
    move.w d0,d7
    ClearState:
    movea.l [DesktopState],a0
    clr.w [DesktopData::ITEMS + ScreenObject::STATE,a0]
    DoFreeFolderRecord:
    move.l a4,[a7]
    CallGem FreeFolderRecord
    clr.w [a7]
    CallGem ClearSelection
    Answer:
    move.w d7,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Handles icons that were dragged from the desktop into a window.
;; Out: d0 = 0
.proc DropIconsIntoWindow
    .enum Frame
        LOCALS = -$A
        IGNORED = -$A
        IS_PROGRAM = -6
        FILE = -4
        WINDOW = 8
        OBJECT = $A
    .endenum
    ; D6: the dragged icon. D7: the object.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    move.w [Frame::WINDOW,a6],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::FILE,a6]
    move.w d7,-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem FindItemOfObject
    adda.w #12,a7
    movea.l d0,a3
    clr.w d6
    bra DoFindNextSelected

    ; Each selected icon.
    RepeatDoFindItemOfObject:
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::IGNORED,a6]
    move.w d6,-[a7]
    clr.w -[a7]
    CallGem FindItemOfObject
    adda.w #12,a7
    movea.l d0,a4
    cmpi.w #ItemKind::TRASH,[InstalledItem::KIND,a4]
    bne TestKind
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TRASH_TO_WINDOW,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    bra DoFindNextSelected
    TestKind:
    cmpi.w #ItemKind::CARTRIDGE,[InstalledItem::KIND,a4]
    bne DoDropDriveOnto
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    bra DoFindNextSelected
    DoDropDriveOnto:
    move.w d7,[a7]
    move.l [Frame::FILE,a6],-[a7]
    move.l a3,-[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    CallNear DropDriveOnto
    adda.w #14,a7
    tst.w d0
    beq DoFindNextSelected
    move.l a5,[a7]
    CallNear RefreshSameFolder

    ; The next one.
    DoFindNextSelected:
    move.w d6,[a7]
    move.w #1,-[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,d6
    BranchOver bne, RepeatDoFindItemOfObject
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Handles icons that were dragged from the desktop to another icon there. A drive on another drive copies the whole
;; disk.
;; Out: d0 = 0
.proc DropIconsOnIcon
    .enum Frame
        LOCALS = -$34
        UNUSED_2 = -$34
        RESULT = -$30
        VALUES = -$2E
        VALUE_2 = -$2A
        VALUE_3 = -$26
        SOURCE_LETTER = -$22
        TARGET_LETTER = -$1F
        TARGET = -$14
        SOURCE = -$10
        UNUSED = -$C
        FILE = -8
        IS_PROGRAM = -4
        DRAGGED = -2
        OBJECT = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    clr.w [Frame::RESULT,a6]
    clr.l [a7]
    clr.l -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    CallGem FindInstalledItem
    adda.w #10,a7
    movea.l d0,a4
    clr.w [Frame::DRAGGED,a6]
    bra.w DoFindNextSelected
    RepeatDoFindItemOfObject:
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::FILE,a6]
    move.w [Frame::DRAGGED,a6],-[a7]
    clr.w -[a7]
    CallGem FindItemOfObject
    adda.w #12,a7
    movea.l d0,a5
    cmpa.l a4,a5
    beq.w DoFindNextSelected
    cmpi.w #ItemKind::CARTRIDGE,[InstalledItem::KIND,a5]
    beq DoShowDesktopAlert
    cmpi.w #ItemKind::TRASH,[InstalledItem::KIND,a5]
    bne UseKind
    DoShowDesktopAlert:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::ON_ICON,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    bra.w DoFindNextSelected
    UseKind:
    move.w [InstalledItem::KIND,a4],d0
    bra.w TestIt
    OntoTrash:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::DISK_TO_TRASH,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    OntoCartridge:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    bra.w DoFindNextSelected

    ; Only the drives A and B can be copied so.
    OntoDrive:
    move.w [Frame::DRAGGED,a6],[a7]
    pea [DesktopData::ITEMS,a3]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::SOURCE,a6]
    move.w [Frame::OBJECT,a6],[a7]
    pea [DesktopData::ITEMS,a3]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::TARGET,a6]
    movea.l [Frame::SOURCE,a6],a0
    move.w [IconDetails::LETTER,a0],d0
    and.w #$FF,d0
    move.b d0,[Frame::SOURCE_LETTER,a6]
    clr.b [Frame::SOURCE_LETTER + 1,a6]
    move.b #' ',[Frame::SOURCE_LETTER + 2,a6]
    movea.l [Frame::TARGET,a6],a0
    move.w [IconDetails::LETTER,a0],d0
    and.w #$FF,d0
    move.b d0,[Frame::TARGET_LETTER,a6]
    clr.b [Frame::TARGET_LETTER + 1,a6]
    cmpi.b #'B',[Frame::SOURCE_LETTER,a6]
    bgt DoShowDesktopAlert2
    cmpi.b #'A',[Frame::SOURCE_LETTER,a6]
    blt DoShowDesktopAlert2
    cmpi.b #'B',[Frame::TARGET_LETTER,a6]
    bgt DoShowDesktopAlert2
    cmpi.b #'A',[Frame::TARGET_LETTER,a6]
    bge SetValues
    DoShowDesktopAlert2:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::FLOPPY_ONLY,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return

    ; The question has the letters of the source and, twice, the target.
    SetValues:
    lea [Frame::SOURCE_LETTER,a6],a0
    move.l a0,[Frame::VALUES,a6]
    lea [Frame::TARGET_LETTER,a6],a0
    move.l a0,[Frame::VALUE_2,a6]
    lea [Frame::TARGET_LETTER,a6],a0
    move.l a0,[Frame::VALUE_3,a6]
    pea [Frame::VALUES,a6]
    move.l #2 << 16 | DesktopText::COPIES_DISK,-[a7]
    CallNear ShowDesktopAlert
    addq.l #8,a7
    cmp.w #1,d0
    bne Skip
    move.w #COPY_A_DISK,[a7]
    pea [Frame::SOURCE_LETTER,a6]
    CallGem RunDiskDialog
    addq.l #4,a7
    clr.w [Frame::RESULT,a6]
    Skip:
    bra DoFindNextSelected
    TestIt:
    cmp.w #ItemKind::DRIVE,d0
    beq.w OntoDrive
    cmp.w #ItemKind::TRASH,d0
    beq.w OntoTrash
    cmp.w #ItemKind::CARTRIDGE,d0
    beq.w OntoCartridge
    DoFindNextSelected:
    move.w [Frame::DRAGGED,a6],[a7]
    move.w #1,-[a7]
    pea [DesktopData::ITEMS,a3]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,[Frame::DRAGGED,a6]
    bne.w RepeatDoFindItemOfObject
    move.w [Frame::RESULT,a6],d0
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Handles icons that were dragged to somewhere else.
;; Out: d0 = 0
.proc DropIcons
    .enum Frame
        LOCALS = -8
        FILE = -8
        IS_PROGRAM = -4
        RESULT = -2
        SOURCE_WINDOW = 8
        WINDOW = $A
        ROOT = $C
        OBJECT = $E
    .endenum
    ; D4: the object. D5: the root. D6: the window. D7: the source window.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    move.w [Frame::SOURCE_WINDOW,a6],d7
    move.w [Frame::WINDOW,a6],d6
    move.w [Frame::ROOT,a6],d5
    move.w [Frame::OBJECT,a6],d4
    clr.w [Frame::RESULT,a6]
    tst.w d7
    beq.w TestWindow
    tst.w d6
    beq.w TestRoot

    ; From one window into another, or into a folder of the same one.
    move.w d7,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.w d6,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a4
    movea.l [DesktopState],a0
    move.l [DesktopData::CARTRIDGE_NAME,a0],[a7]
    pea [DesktopWindow::TITLE,a5]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne DoShowDesktopAlert
    movea.l [DesktopState],a0
    move.l [DesktopData::CARTRIDGE_NAME,a0],[a7]
    pea [DesktopWindow::TITLE,a4]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq DoFindItemOfObject
    DoShowDesktopAlert:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    bra Skip
    DoFindItemOfObject:
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::FILE,a6]
    move.w d4,-[a7]
    move.w d6,-[a7]
    CallGem FindItemOfObject
    adda.w #12,a7
    movea.l d0,a3
    move.l [Frame::FILE,a6],[a7]
    move.l a3,-[a7]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    move.l [DesktopWindow::FOLDER,a5],-[a7]
    CallNear CopyIntoPath
    adda.w #12,a7
    tst.w d0
    beq Skip
    cmp.w d6,d7
    beq Skip
    move.w d7,[a7]
    CallGem ClearSelection
    Skip:
    bra Skip2

    ; From a window to the desktop, where it has to be an icon.
    TestRoot:
    cmp.w d5,d4
    bne DoDropFilesOnIcon
    clr.l [a7]
    move.l #1 << 16 | DesktopText::FILE_TO_DESKTOP,-[a7]
    CallNear ShowDesktopAlert
    addq.l #4,a7
    bra Skip2
    DoDropFilesOnIcon:
    move.w d4,[a7]
    move.w d7,-[a7]
    CallNear DropFilesOnIcon
    addq.l #2,a7
    Skip2:
    bra Answer

    ; From the desktop.
    TestWindow:
    tst.w d6
    beq TestRoot2
    move.w d4,[a7]
    move.w d6,-[a7]
    CallNear DropIconsIntoWindow
    addq.l #2,a7
    bra Answer
    TestRoot2:
    cmp.w d5,d4
    beq Answer
    move.w d4,[a7]
    CallNear DropIconsOnIcon
    move.w d0,[Frame::RESULT,a6]
    Answer:
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Finds a window's object that isn't used, one without a size, and gives it a rectangle.
;; Out: d0 = the object, 2 to 5, or 0 when all are used
.proc TakeWindowObject
    .enum Frame
        PLACE = 8
        SIZE = $C
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    moveq #1,d7
    bra TestIndex
    RepeatTestWidth:
    movea.l a5,a0
    move.w d7,d1
    addq.w #1,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    tst.w [DesktopData::ITEMS + ScreenObject::WIDTH,a0]
    beq TestIndex2
    movea.l a5,a0
    move.w d7,d1
    addq.w #1,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    tst.w [DesktopData::ITEMS + ScreenObject::HEIGHT,a0]
    beq TestIndex2
    addq.w #1,d7
    TestIndex:
    cmp.w #5,d7
    blt RepeatTestWidth
    TestIndex2:
    cmp.w #5,d7
    bge Answer
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.l a5,d0
    move.w d7,d1
    addq.w #1,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    adda.w #12,a7
    move.w d7,d0
    addq.w #1,d0
    bra Return
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Gives an object a rectangle, and frees all objects that it contains.
;; Out: d0 = -1
.proc StartItems
    .enum Frame
        PARENT = 8
        PLACE = $A
        SIZE = $E
    .endenum
    ; D6: the next one. D7: the object.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    movea.l [DesktopState],a5
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.l a5,d0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    adda.w #12,a7
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [DesktopData::ITEMS + ScreenObject::FIRST,a0],d7
    bra TestParent
    RepeatSetNext:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [DesktopData::ITEMS,a0],d6
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #-1,[DesktopData::ITEMS,a0]
    move.w d6,d7
    TestParent:
    cmp.w [Frame::PARENT,a6],d7
    bgt RepeatSetNext
    movea.l a5,a0
    move.w [Frame::PARENT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    moveq #-1,d0
    move.w d0,[DesktopData::ITEMS + ScreenObject::LAST,a0]
    movea.l a5,a1
    move.w [Frame::PARENT,a6],d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    move.w d0,[DesktopData::ITEMS + ScreenObject::FIRST,a1]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Takes a free object for an icon or a line of text, and adds it to another one.
;; Out: d0 = its number, or 0 when there is none left
.proc TakeItem
    .enum Frame
        PARENT = 8
        PLACE = $A
        SIZE = $E
    .endenum
    ; D7: the object.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    moveq #6,d7
    bra TestObject
    RepeatTestItems:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmpi.w #-1,[DesktopData::ITEMS,a0]
    beq TestObject2
    addq.w #1,d7
    TestObject:
    cmp.w #MOST_ITEMS,d7
    blt RepeatTestItems
    TestObject2:
    cmp.w #MOST_ITEMS,d7
    bge Answer
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    moveq #-1,d0
    move.w d0,[DesktopData::ITEMS + ScreenObject::LAST,a0]
    movea.l a5,a1
    move.w d7,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    move.w d0,[DesktopData::ITEMS + ScreenObject::FIRST,a1]
    move.w d7,[a7]
    move.w [Frame::PARENT,a6],-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a5],-[a7]
    CallGem AddObjectAndYield
    addq.l #6,a7
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.l a5,d0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    adda.w #12,a7
    move.w d7,d0
    bra Return
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Makes a folder the current one of its drive. For the cartridge it only clears <GemdosFailed>.
;; Out: d0 = 1
.proc OpenPath
    .enum Frame
        DRIVE = 8
        FOLDERS = $A
    .endenum
    ; A5: the text. D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopBuffer],a5
    cmpi.w #'c',[Frame::DRIVE,a6]
    bne TestDrive
    clr.w [GemdosFailed]
    moveq #1,d0
    BranchOver bra, Return
    TestDrive:
    tst.w [Frame::DRIVE,a6]
    beq Answer

    ; The folders with a `\` in front, up to a space or a pattern.
    move.b #BACKSLASH,[$100,a5]
    pea [$101,a5]
    move.l [Frame::FOLDERS,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    moveq #1,d7
    bra TestIt
    RepeatTestIt:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    cmpi.b #' ',[$100,a0]
    beq Skip
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    cmpi.b #'*',[$100,a0]
    bne StepIndex
    Skip:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    clr.b [$100,a0]
    bra DoGoToFolder
    bra TestIt
    StepIndex:
    addq.w #1,d7
    TestIt:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    tst.b [$100,a0]
    bne RepeatTestIt
    DoGoToFolder:
    pea [$100,a5]
    move.w [Frame::DRIVE,a6],-[a7]
    addi.w #-$41,[a7]
    CallGem GoToFolder
    addq.l #6,a7
    Answer:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Has a program run after the Desktop, which <DesktopData::PROGRAM> and <DesktopData::COMMAND> name.
;; Out: d0 = what `shel_write` returns
.proc SetProgram
    .enum Frame
        LOCALS = -4
        COUNT = -4
        RESULT = -2
        USES_GEM = 8
        IS_FROM_DESKTOP = $A
        WINDOW = $C
        OBJECT = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    tst.b [DesktopData::COMMAND,a5]
    bne DoShowBusy

    ; The command line gets its count and a carriage return, unless there is a count.
    move.l a5,[a7]
    addi.l #DesktopData::COMMAND + 1,[a7]
    CallGem MeasureText
    move.w d0,[Frame::COUNT,a6]
    move.b d0,[DesktopData::COMMAND,a5]
    movea.l a5,a0
    movea.w [Frame::COUNT,a6],a1
    adda.l a1,a0
    move.b #$D,[DesktopData::COMMAND + 1,a0]
    DoShowBusy:
    move.w #1,[a7]
    CallGem ShowBusy
    move.l [DesktopData::COMMAND_ADDRESS,a5],[a7]
    move.l [DesktopData::PROGRAM_ADDRESS,a5],-[a7]
    move.l [Frame::USES_GEM,a6],-[a7]
    move.w #1,-[a7]
    CallGem SetProgramToRunAndYield
    adda.w #10,a7
    move.w d0,[Frame::RESULT,a6]
    clr.b [DesktopData::COMMAND,a5]

    ; A box grows from the icon to the whole desktop, unless there is none.
    cmpi.w #-1,[Frame::WINDOW,a6]
    beq Answer
    move.l [DesktopData::AREA + Rectangle::WIDTH,a5],-[a7]
    move.l [DesktopData::AREA,a5],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    clr.w -[a7]
    CallGem GrowFromIcon
    adda.w #14,a7
    Answer:
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_A5
.endproc
