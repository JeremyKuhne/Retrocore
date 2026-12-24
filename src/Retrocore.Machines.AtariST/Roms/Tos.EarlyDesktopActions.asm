; retrocore: style=strict
;; TOS 1.00 AND 1.02: WHAT THE DESKTOP DOES WITH FILES AND DISKS
;;
;; Alerts, starting programs, and what happens to icons that are dropped on others. Tos.DesktopActions.asm has the later
;; versions'. Tos.asm describes the system as a whole.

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
    move.l a4,[a7]
    addi.l #DesktopData::MESSAGE_TEXT,[a7]
    move.w [Frame::NUMBER,a6],-[a7]
    move.w #TEXT_RESOURCE,-[a7]
    CallGem FindResourceAndYield
    addq.l #4,a7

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
    move.w [DesktopId],[Frame::MESSAGE + GemMessage::SENDER,a6]
    clr.w [Frame::MESSAGE + GemMessage::MORE_BYTES,a6]
    move.w [Frame::WINDOW,a6],[Frame::MESSAGE + GemMessage::WINDOW,a6]
    move.w [Frame::X,a6],[Frame::AREA,a6]
    move.w [Frame::Y,a6],[Frame::AREA + 2,a6]
    move.w [Frame::WIDTH,a6],[Frame::AREA + Rectangle::WIDTH,a6]
    move.w [Frame::HEIGHT,a6],[Frame::AREA + Rectangle::HEIGHT,a6]
    move.l a6,[a7]
    addi.l #Frame::MESSAGE,[a7]
    move.w #16,-[a7]
    move.w [DesktopId],-[a7]
    CallGem SendMessageAndYield
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Reads the folder of a window anew, in all windows that show it.
;; In: a7 = the stack, with the return address and the <DesktopWindow>
;; Uses: d0-d2, a0-a2
.proc RefreshSameFolder
    .enum Frame
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        WINDOW = 8
    .endenum
    ; D7: the window's place, 4 for the top one. A4: the folder's path. A5: a window.
    link a6,#-8
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    clr.l [a7]
    move.w #BEE_SHAPE,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    movea.l [DesktopWindow::FOLDER,a5],a4
    addq.l #FolderRecord::PATH,a4
    moveq #MOST_WINDOWS,d7
    bra.w TestIfWindow
    TestWindow:
    move.w d7,[a7]
    CallGem FindWindowByOrder
    movea.l d0,a5
    tst.w [DesktopWindow::WINDOW,a5]
    beq.w StepWindow
    move.l a4,[a7]
    move.l [DesktopWindow::FOLDER,a5],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq StepWindow
    move.l [DesktopWindow::FOLDER,a5],[a7]
    CallGem ReadFolder
    move.w d0,d6
    move.w #1,[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.l a5,[a7]
    CallGem MakeInfoLine
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l a5,-[a7]
    addi.l #DesktopWindow::INFO,[a7]
    move.w #WindowField::INFO,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SetWindowFieldAndYield
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    move.w [DesktopId],-[a7]
    move.w #GemMessageKind::REDRAW,-[a7]
    CallGem SendWindowMessage
    adda.l #12,a7
    StepWindow:
    subq.w #1,d7
    TestIfWindow:
    tst.w d7
    bne.w TestWindow
    clr.l [a7]
    clr.w -[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Asks for a name and makes a folder in a window's folder.
;; In: a7 = the stack, with the return address and the <DesktopWindow>
;; Out: d0 = 1, or 0 when the window's folder is too deep
;; Uses: d1-d2, a0-a2
.proc MakeNewFolder
    .enum Frame
        LOCALS = -$1C
        ALERT = -$1C
        NAME = -$1A
        FORM_NAME = -$C
        WINDOW = 8
    .endenum
    ; D7: the tree. D5: whether to ask again. D3: how many `\` the path has. A5: the <DesktopWindow>. A3: a place in the
    ; path.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopState],a0
    move.l [DesktopData::FOLDER_TREE,a0],d7
    movea.l [DesktopWindow::FOLDER,a5],a4
    movea.l [DesktopState],a3
    adda.l #DesktopData::SOURCE_PATH,a3
    move.l a3,[a7]
    move.l a4,-[a7]
    addq.l #FolderRecord::PATH,[a7]

    CallGem CopyTextToEnd
    addq.l #4,a7

    ; There may be 8 `\` in the path, that before the pattern included.
    clr.w d3
    bra TestIfLetter
    TestLetter:
    cmpi.b #BACKSLASH,[a3]
    bne TestIfLetter
    addq.w #1,d3
    TestIfLetter:
    tst.b [a3]+
    bne TestLetter
    cmp.w #FOLDER_DEPTH,d3
    ble IsPossible
    clr.l [a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::TOO_DEEP,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | DesktopText::TOO_DEEP,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return

    ; The dialog. It comes again when the name was taken and the user wants to try another one.
    IsPossible:
    moveq #1,d5
    bra.w TestIfAgain
    ShowIt:
    clr.b [Frame::FORM_NAME,a6]
    move.l a6,[a7]
    addi.l #Frame::FORM_NAME,[a7]
    move.w #FolderDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l d7,[a7]
    CallGem ShowDialog
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    clr.w d5
    move.w #FolderDialog::CANCEL,[a7]
    move.w #FolderDialog::OK,-[a7]
    move.l d7,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    tst.w d0
    beq.w TestIfAgain
    move.w #1,[a7]
    CallGem ShowBusy
    move.l a6,[a7]
    addi.l #Frame::FORM_NAME,[a7]
    move.w #FolderDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FORM_NAME,[a7]
    CallGem JoinFileName
    addq.l #4,a7

    ; Without a name nothing is made.
    tst.b [Frame::NAME,a6]
    beq.w TestIfAgain
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem PutNameIntoPath
    addq.l #4,a7
    move.l #PathEndText,[a7]
    CallGem CallFsetdta
    move.w #HIDDEN_AND_FOLDERS,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    tst.w d0
    beq MakeIt
    move.w #1,[GemdosFailed]
    move.w #GEM_NO_ACCESS,[GemdosAnswer]
    move.w #DesktopText::BAD_FOLDER_NAME,[Frame::ALERT,a6]
    bra TestIfMade

    ; `Dcreate`. The answer <GEM_NO_ACCESS> is taken for a full directory.
    MakeIt:
    move.l [DesktopState],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CallDcreate
    move.w #DesktopText::DISK_FULL,[Frame::ALERT,a6]
    TestIfMade:
    tst.w [GemdosFailed]
    beq IsMade
    cmpi.w #GEM_NO_ACCESS,[GemdosAnswer]
    bne IsMade
    clr.l [a7]
    move.w [Frame::ALERT,a6],-[a7]
    move.w #1,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d0,d5
    subq.w #1,d5
    move.l [DesktopState],[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem PutPatternIntoPath
    bra TestIfAgain
    IsMade:
    CallGem CheckGemdosAnswer
    move.w d0,d6
    beq TestIfAgain
    move.l a5,[a7]
    CallGem RefreshSameFolder
    TestIfAgain:
    tst.w d5
    bne.w ShowIt
    clr.w [a7]
    CallGem ShowBusy
    move.l d7,[a7]
    CallGem HideDialog
    moveq #1,d0
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Counts the selected files, and then deletes or copies them.
;; In: a7 = the stack, with the return address, <FileWork::DELETE>, <FileWork::COPY> or -1 for nothing, a word, and the
;;   <FolderRecord> of the files. To copy, <DesktopData::TEXT> has the path to copy to.
;; Out: d0 = 1 when that was done or tried, and 0 when it wasn't
;; Uses: d1-d2, a0-a2
.proc DoFileWork
    .enum Frame
        DEPTH = -$C
        BYTES = -8
        FOLDERS = -4
        FILES = -2
        WORK = 8
        FOLDER = $A
    .endenum
    ; A5: the <FolderRecord>. A4: a place in the path.
    link a6,#-$E
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FOLDER,a6],a5
    cmpi.w #-1,[Frame::WORK,a6]
    beq.w Answer

    ; To copy, no folder may go into itself, and the path mustn't get too deep.
    cmpi.w #FileWork::COPY,[Frame::WORK,a6]
    bne.w DoIt
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [FolderRecord::FILES,a5],-[a7]
    move.l a5,-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem CanCopyTo
    addq.l #8,a7
    tst.w d0
    beq CantCopy
    move.l a6,[a7]
    subq.l #-Frame::BYTES,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FOLDERS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILES,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [FolderRecord::FILES,a5],-[a7]
    move.l a5,-[a7]
    addq.l #FolderRecord::PATH,[a7]
    clr.w -[a7]
    CallGem WorkOnFiles
    adda.l #22,a7
    move.w [DeepestFolder],[Frame::DEPTH,a6]
    movea.l [DesktopState],a4
    adda.l #DesktopData::TEXT,a4
    bra TestIfLetter
    TestLetter:
    cmpi.b #BACKSLASH,[a4]
    bne TestIfLetter
    addq.w #1,[Frame::DEPTH,a6]
    TestIfLetter:
    tst.b [a4]+
    bne TestLetter
    cmpi.w #FOLDER_DEPTH + 1,[Frame::DEPTH,a6]
    ble IsPossible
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
    IsPossible:
    bra DoIt
    CantCopy:
    clr.w d0
    bra Return
    DoIt:
    move.l a6,[a7]
    subq.l #-Frame::BYTES,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FOLDERS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILES,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [FolderRecord::FILES,a5],-[a7]
    move.l a5,-[a7]
    addq.l #FolderRecord::PATH,[a7]
    clr.w -[a7]
    CallGem WorkOnFiles
    adda.l #22,a7
    move.l a6,[a7]
    subq.l #-Frame::BYTES,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FOLDERS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILES,[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [FolderRecord::FILES,a5],-[a7]
    move.l a5,-[a7]
    addq.l #FolderRecord::PATH,[a7]
    move.w [Frame::WORK,a6],-[a7]
    CallGem WorkOnFiles
    adda.l #22,a7
    moveq #1,d0
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Does what dropping a folder's selected files on an icon means: a drive gets copies, and the trash can deletes them.
;; In: a7 = the stack, with the return address, the <FolderRecord>, the <InstalledItem>, and the icon's object, a word
;; Out: d0 = 1 when that was done or tried, else 0
;; Uses: d1-d2, a0-a2
.proc DropOnItem
    .enum Frame
        LOCALS = -4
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
    bra ChooseWork
    OntoCartridge:
    clr.l [a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::TO_CARTRIDGE,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra Return
    bra DoIt
    OntoTrash:
    moveq #FileWork::DELETE,d7
    bra DoIt

    ; The drive's root is the target.
    OntoDrive:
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
    ChooseWork:
    cmp.w #ItemKind::DRIVE,d0
    beq OntoDrive
    cmp.w #ItemKind::TRASH,d0
    beq OntoTrash
    cmp.w #ItemKind::CARTRIDGE,d0
    beq OntoCartridge

    DoIt:
    move.l [Frame::FOLDER,a6],[a7]
    move.w d7,-[a7]
    CallGem DoFileWork
    addq.l #2,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Copies the selected files into a folder that a window shows, or into one in it.
;; In: a7 = the stack, with the return address, the <FolderRecord> of the files, the path of the window with its
;;   pattern, the <InstalledItem> of the icon that they were dropped on, or 0, and the <ListedFile> of that icon
;; Out: d0 = 1 when that was done or tried, else 0
;; Uses: d1-d2, a0-a2
.proc CopyIntoPath
    .enum Frame
        FOLDER = 8
        PATH = $C
        ITEM = $10
        FILE = $14
    .endenum
    ; A5: the <InstalledItem>. A4: the <ListedFile>. A3: a place in the path.
    link a6,#0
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
    bra TestLetter

    NextLetter:
    addq.l #1,a3
    TestLetter:
    cmpi.b #'*',[a3]
    bne NextLetter

    ; The pattern gives way to the folder's name.
    clr.b [a3]
    move.l a5,d0
    beq IntoWindow
    cmpi.w #ItemKind::FOLDER,[InstalledItem::KIND,a5]
    bne IntoWindow
    move.l a3,[a7]
    move.l a4,-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l d0,a3
    move.l a3,[a7]
    subq.l #1,[a7]
    move.l #CopyPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra HasPath
    IntoWindow:
    move.l a3,[a7]
    move.l #AllFilesPattern3,-[a7]
    CallGem AppendText
    addq.l #4,a7
    HasPath:
    move.l [Frame::FOLDER,a6],[a7]
    move.w #FileWork::COPY,-[a7]
    CallGem DoFileWork
    addq.l #2,a7
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Handles files that were dragged from a window into a window, which can be the same one, or onto a folder there. From
;; TOS 1.02 on it refuses that when one of them shows the cartridge.
;; In: a7 = the stack, with the return address, the window of the files, that where they were dropped, and the object
;;   there, three words
;; Uses: d0-d2, a0-a2
.proc DropFilesOnWindow
    .enum Frame
        FILE = -8
        IS_PROGRAM = -4
        RESULT = -2
        SOURCE = 8
        TARGET = $A
        OBJECT = $C
    .endenum
    link a6,#-8
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::SOURCE,a6],d7
    move.w [Frame::TARGET,a6],d6
    move.w d7,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.w d6,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a4
    .if TOS_VERSION >= $102
    move.l #CartridgeTitle,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne IsCartridge
    move.l #CartridgeTitle,[a7]
    move.l a4,-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq CopyThem
    IsCartridge:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra Return
    .endif
    CopyThem:
    move.l a6,[a7]
    subq.l #-Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILE,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.w d6,-[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a3
    move.l [Frame::FILE,a6],[a7]
    move.l a3,-[a7]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    move.l [DesktopWindow::FOLDER,a5],-[a7]
    CallGem CopyIntoPath
    adda.l #12,a7
    move.w d0,[Frame::RESULT,a6]
    tst.w [Frame::RESULT,a6]
    beq Return
    cmp.w d6,d7
    beq IsClear
    move.w d7,[a7]
    CallGem ClearSelection
    IsClear:
    move.l a4,[a7]
    CallGem RefreshSameFolder
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Handles files that were dragged from a window to an icon on the desktop.
;; In: a7 = the stack, with the return address, the window and the icon's object, two words
;; Uses: d0-d2, a0-a2
.proc DropFilesOnIcon
    .enum Frame
        LOCALS = -$E
        ITEM = -$A
        WINDOW_RECORD = -6
        RESULT = -2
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
    adda.l #10,a7
    move.l d0,[Frame::ITEM,a6]
    move.w [Frame::WINDOW,a6],[a7]
    CallGem FindDesktopWindow
    move.l d0,[Frame::WINDOW_RECORD,a6]
    .if TOS_VERSION >= $102
    ; From the cartridge nothing can be copied or deleted.
    move.l #CartridgeTitle,[a7]
    move.l [Frame::WINDOW_RECORD,a6],-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq DropThem
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::KIND,a0],d0
    bra ChooseAlert
    OntoDrive:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra IsRefused
    OntoTrash:
    move.w #GEM_NO_ACCESS,[a7]
    CallGem ShowGemdosError
    bra IsRefused
    ChooseAlert:
    cmp.w #ItemKind::DRIVE,d0
    beq OntoDrive
    cmp.w #ItemKind::TRASH,d0
    beq OntoTrash
    cmp.w #ItemKind::CARTRIDGE,d0
    beq OntoDrive
    IsRefused:
    bra Return
    .endif
    DropThem:
    move.w [Frame::OBJECT,a6],[a7]
    move.l [Frame::ITEM,a6],-[a7]
    movea.l [Frame::WINDOW_RECORD,a6],a0
    move.l [DesktopWindow::FOLDER,a0],-[a7]
    CallGem DropOnItem
    addq.l #8,a7
    move.w d0,[Frame::RESULT,a6]
    tst.w [Frame::RESULT,a6]
    beq Return
    move.l [Frame::WINDOW_RECORD,a6],[a7]
    CallGem RefreshSameFolder
    Return:
    ReturnGem 0
.endproc

;; Handles a drive's icon that was dragged into a window: copies all that is in its root.
;; In: a7 = the stack, with the return address, the drive's object, a word, the <DesktopWindow>, the <InstalledItem> of
;;   the icon that it was dropped on in the window, the <ListedFile> of that icon, and its object, a word
;; Out: d0 = 1 when that was done or tried, else 0, but the caller's D7 when there is no <FolderRecord> left
;; Uses: d1-d2, a0-a2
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
    move.w #HIDDEN_AND_FOLDERS,[a7]

    ; A <FolderRecord> for the root, in which all files count as selected.
    move.l #EveryKind,-[a7]
    move.l #EveryName,-[a7]
    move.l #NoFolders4,-[a7]
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LETTER,a0],-[a7]
    CallGem MakeFolderRecord
    adda.l #14,a7
    movea.l d0,a4
    move.l a4,d0
    beq.w Answer
    move.l a4,[a7]
    CallGem ReadFolder
    move.w d0,d7
    cmp.w #NO_MORE_FILES_ERROR,d7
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
    CallGem CopyIntoPath
    adda.l #12,a7
    move.w d0,d7
    bra ClearState

    ; Nothing calls it without a window. It would drop the files on an icon.
    DoDropOnItem:
    move.w [Frame::TARGET,a6],[a7]
    move.l [Frame::ITEM,a6],-[a7]
    move.l a4,-[a7]
    CallGem DropOnItem
    addq.l #8,a7
    move.w d0,d7
    ClearState:
    movea.l [DesktopState],a0
    clr.w [DesktopData::ITEMS + ScreenObject::STATE,a0]
    DoFreeFolderRecord:
    move.l a4,[a7]
    CallGem FreeFolder
    clr.w [a7]
    CallGem ClearSelection
    Answer:
    move.w d7,d0
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Handles icons that were dragged from the desktop into a window.
;; In: a7 = the stack, with the return address, the window, and the object there, two words
;; Out: d0 = 0
;; Uses: d1-d2, a0-a2
.proc DropIconsIntoWindow
    .enum Frame
        LOCALS = -$C
        OTHER_FILE = -$C
        IS_PROGRAM = -8
        RESULT = -6
        FILE = -4
        WINDOW = 8
        OBJECT = $A
    .endenum
    ; D7: the object. D6: the dragged icon. A5: the <DesktopWindow>. A3: the <InstalledItem> of the object.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::OBJECT,a6],d7
    move.w [Frame::WINDOW,a6],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.l a6,[a7]
    subq.l #-Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILE,[a7]
    move.w d7,-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a3
    clr.w d6
    bra NextIcon

    TestIcon:
    move.l a6,[a7]
    subq.l #-Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    addi.l #Frame::OTHER_FILE,[a7]
    move.w d6,-[a7]
    clr.w -[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a4
    cmpi.w #ItemKind::TRASH,[InstalledItem::KIND,a4]
    bne IsNotTrash
    clr.l [a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::TRASH_TO_WINDOW,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | DesktopText::TRASH_TO_WINDOW,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra NextIcon
    IsNotTrash:
    cmpi.w #ItemKind::CARTRIDGE,[InstalledItem::KIND,a4]
    bne IsDrive
    clr.l [a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::TO_CARTRIDGE,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra NextIcon
    IsDrive:
    move.w d7,[a7]
    move.l [Frame::FILE,a6],-[a7]
    move.l a3,-[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    CallGem DropDriveOnto
    adda.l #14,a7
    move.w d0,[Frame::RESULT,a6]
    tst.w [Frame::RESULT,a6]
    beq NextIcon
    move.l a5,[a7]
    CallGem RefreshSameFolder

    ; Each selected icon.
    NextIcon:
    move.w d6,[a7]
    move.w #1,-[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,d6
    .if TOS_VERSION < $102
    bne.w TestIcon
    .else
    bne TestIcon
    .endif
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.if TOS_VERSION < $102

;; Handles icons that were dragged from the desktop to another icon there. A drive on another drive copies the whole
;; disk, for which the Desktop ends.
;;
;; A fault: after an alert about the trash can or the cartridge, the other icons are left out.
;; In: a7 = the stack, with the return address and the object that they were dropped on, a word
;; Out: d0 = 1 when a disk is to be copied, and otherwise 0; also 0 when an alert for a later icon comes after that
;; Uses: d1-d2, a0-a2
.proc DropIconsOnIcon
    .enum Frame
        LOCALS = -$2C
        RESULT = -$2C
        VALUES = -$2A
        VALUE_2 = -$26
        VALUE_3 = -$22
        SOURCE_LETTER = -$1E
        TARGET_LETTER = -$1B
        LETTER = -$18
        TARGET = -$16
        SOURCE = -$12
        LETTER_ADDRESS = -$E
        ANSWER = -$A
        FILE = -8
        IS_PROGRAM = -4
        DRAGGED = -2
        OBJECT = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    clr.w [Frame::RESULT,a6]
    clr.l [a7]
    clr.l -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    CallGem FindInstalledItem
    adda.l #10,a7
    movea.l d0,a4
    clr.w [Frame::DRAGGED,a6]
    bra.w NextIcon
    TestIcon:
    move.l a6,[a7]
    subq.l #-Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILE,[a7]
    move.w [Frame::DRAGGED,a6],-[a7]
    clr.w -[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a5
    cmpa.l a4,a5
    beq.w NextIcon
    cmpi.w #ItemKind::TRASH,[InstalledItem::KIND,a5]
    bne IsNotTrash
    clr.l [a7]
    move.w #DesktopText::ON_ICON,-[a7]
    move.w #1,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    bra.w NextIcon
    IsNotTrash:
    cmpi.w #ItemKind::CARTRIDGE,[InstalledItem::KIND,a5]
    bne IsDrive
    clr.l [a7]
    move.w #DesktopText::ON_ICON,-[a7]
    move.w #1,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    bra.w NextIcon
    IsDrive:
    move.w #1,[Frame::ANSWER,a6]
    move.w [InstalledItem::KIND,a4],d0
    bra.w ChooseTarget
    OntoTrash:
    move.w [Frame::DRAGGED,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::SOURCE,a6]
    movea.l [Frame::SOURCE,a6],a0
    move.w [IconDetails::LETTER,a0],d0
    and.w #$FF,d0
    move.b d0,[Frame::LETTER,a6]
    clr.b [Frame::LETTER + 1,a6]
    lea [Frame::LETTER,a6],a0
    move.l a0,[Frame::LETTER_ADDRESS,a6]
    move.l a6,[a7]
    addi.l #Frame::LETTER_ADDRESS,[a7]
    move.w #DesktopText::DISK_TO_TRASH,-[a7]
    move.w #2,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    clr.w d0
    bra.w Return
    bra.w NextIcon
    OntoCartridge:
    clr.l [a7]
    move.w #DesktopText::TO_CARTRIDGE,-[a7]
    move.w #1,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    bra.w NextIcon

    OntoDrive:
    move.w [Frame::DRAGGED,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::SOURCE,a6]
    move.w [Frame::OBJECT,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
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
    clr.b [Frame::TARGET_LETTER + 2,a6]

    ; The question has the letters of the source and, twice, the target. The program gets both as its command line.
    lea [Frame::SOURCE_LETTER,a6],a0
    move.l a0,[Frame::VALUES,a6]
    lea [Frame::TARGET_LETTER,a6],a0
    move.l a0,[Frame::VALUE_2,a6]
    lea [Frame::TARGET_LETTER,a6],a0
    move.l a0,[Frame::VALUE_3,a6]
    move.l a6,[a7]
    addi.l #Frame::VALUES,[a7]
    move.w #DesktopText::COPIES_DISK,-[a7]
    move.w #2,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    move.b #':',[Frame::SOURCE_LETTER + 1,a6]
    move.b #':',[Frame::TARGET_LETTER + 1,a6]
    cmpi.w #1,[Frame::ANSWER,a6]
    bne DriveDone
    move.w #COPY_A_DISK,[a7]
    move.w #1,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::SOURCE_LETTER,[a7]
    move.w #DesktopText::DISKCOPY,-[a7]
    CallGem GetProgramName
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem KeepProgramToRun
    adda.l #10,a7
    move.w d0,[Frame::ANSWER,a6]
    tst.w [Frame::ANSWER,a6]
    beq DriveDone
    move.w [Frame::OBJECT,a6],[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    CallGem SetProgram
    addq.l #6,a7
    move.w #1,[Frame::RESULT,a6]
    DriveDone:
    bra NextIcon
    bra NextIcon
    ChooseTarget:
    cmp.w #ItemKind::DRIVE,d0
    beq.w OntoDrive
    cmp.w #ItemKind::TRASH,d0
    beq.w OntoTrash
    cmp.w #ItemKind::CARTRIDGE,d0
    beq.w OntoCartridge
    NextIcon:
    move.w [Frame::DRAGGED,a6],[a7]
    move.w #1,-[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,[Frame::DRAGGED,a6]
    bne.w TestIcon
    move.w [Frame::RESULT,a6],d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

.else

;; Handles icons that were dragged from the desktop to another icon there. A drive on another drive copies the whole
;; disk, for which the Desktop ends.
;;
;; A fault: after an alert about the trash can or the cartridge, the other icons are left out.
;; In: a7 = the stack, with the return address and the object that they were dropped on, a word
;; Out: d0 = 1 when a disk is to be copied, and otherwise 0; also 0 when an alert for a later icon comes after that
;; Uses: d1-d2, a0-a2
.proc DropIconsOnIcon
    .enum Frame
        LOCALS = -$2C
        RESULT = -$2C
        VALUES = -$2A
        VALUE_2 = -$26
        VALUE_3 = -$22
        SOURCE_LETTER = -$1E
        TARGET_LETTER = -$1B
        LETTER = -$18
        TARGET = -$16
        SOURCE = -$12
        LETTER_ADDRESS = -$E
        ANSWER = -$A
        FILE = -8
        IS_PROGRAM = -4
        DRAGGED = -2
        OBJECT = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    clr.w [Frame::RESULT,a6]
    clr.l [a7]
    clr.l -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    CallGem FindInstalledItem
    adda.l #10,a7
    movea.l d0,a4
    clr.w [Frame::DRAGGED,a6]
    bra.w NextIcon
    TestIcon:
    move.l a6,[a7]
    subq.l #-Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILE,[a7]
    move.w [Frame::DRAGGED,a6],-[a7]
    clr.w -[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a5
    cmpa.l a4,a5
    beq.w NextIcon
    cmpi.w #ItemKind::CARTRIDGE,[InstalledItem::KIND,a5]
    beq CantDrag
    cmpi.w #ItemKind::TRASH,[InstalledItem::KIND,a5]
    bne IsDrive
    CantDrag:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::ON_ICON,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    bra.w NextIcon
    IsDrive:
    move.w #1,[Frame::ANSWER,a6]
    move.w [InstalledItem::KIND,a4],d0
    bra.w ChooseTarget
    OntoTrash:
    move.w [Frame::DRAGGED,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::SOURCE,a6]
    movea.l [Frame::SOURCE,a6],a0
    move.w [IconDetails::LETTER,a0],d0
    and.w #$FF,d0
    move.b d0,[Frame::LETTER,a6]
    clr.b [Frame::LETTER + 1,a6]
    lea [Frame::LETTER,a6],a0
    move.l a0,[Frame::LETTER_ADDRESS,a6]
    move.l a6,[a7]
    addi.l #Frame::LETTER_ADDRESS,[a7]
    move.l #2 << 16 | DesktopText::DISK_TO_TRASH,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    clr.w d0
    bra.w Return
    bra.w NextIcon
    OntoCartridge:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::TO_CARTRIDGE,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return
    bra.w NextIcon

    OntoDrive:
    move.w [Frame::DRAGGED,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetObjectDetails
    addq.l #4,a7
    move.l d0,[Frame::SOURCE,a6]
    move.w [Frame::OBJECT,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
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
    clr.b [Frame::TARGET_LETTER + 2,a6]

    ; The question has the letters of the source and, twice, the target. The program gets both as its command line.
    lea [Frame::SOURCE_LETTER,a6],a0
    move.l a0,[Frame::VALUES,a6]
    lea [Frame::TARGET_LETTER,a6],a0
    move.l a0,[Frame::VALUE_2,a6]
    lea [Frame::TARGET_LETTER,a6],a0
    move.l a0,[Frame::VALUE_3,a6]
    move.l a6,[a7]
    addi.l #Frame::VALUES,[a7]
    move.l #2 << 16 | DesktopText::COPIES_DISK,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    move.b #':',[Frame::SOURCE_LETTER + 1,a6]
    move.b #':',[Frame::TARGET_LETTER + 1,a6]
    cmpi.w #1,[Frame::ANSWER,a6]
    bne DriveDone
    move.w #COPY_A_DISK,[a7]
    move.w #1,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::SOURCE_LETTER,[a7]
    move.w #DesktopText::DISKCOPY,-[a7]
    CallGem GetProgramName
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem KeepProgramToRun
    adda.l #10,a7
    move.w d0,[Frame::ANSWER,a6]
    tst.w [Frame::ANSWER,a6]
    beq DriveDone
    move.w [Frame::OBJECT,a6],[a7]
    clr.w -[a7]
    move.l #1 << 16 | 1,-[a7]
    CallGem SetProgram
    addq.l #6,a7
    move.w #1,[Frame::RESULT,a6]
    DriveDone:
    bra NextIcon
    ChooseTarget:
    cmp.w #ItemKind::DRIVE,d0
    beq.w OntoDrive
    cmp.w #ItemKind::TRASH,d0
    beq.w OntoTrash
    cmp.w #ItemKind::CARTRIDGE,d0
    beq.w OntoCartridge
    NextIcon:
    move.w [Frame::DRAGGED,a6],[a7]
    move.w #1,-[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,[Frame::DRAGGED,a6]
    bne.w TestIcon
    move.w [Frame::RESULT,a6],d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

.endif

;; Handles icons that were dragged to somewhere else.
;; In: a7 = the stack, with the return address, the window they come from and the one they were dropped on, 0 for the
;;   desktop, the object of the latter, and the one they were dropped on, four words
;; Out: d0 = 1 when the Desktop has to end to copy a disk, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc DropIcons
    .enum Frame
        LOCALS = -2
        RESULT = -2
        SOURCE_WINDOW = 8
        WINDOW = $A
        ROOT = $C
        OBJECT = $E
    .endenum
    ; D4: the object. D5: the root. D6: the window. D7: the source window.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]
    move.w [Frame::SOURCE_WINDOW,a6],d7
    move.w [Frame::WINDOW,a6],d6
    move.w [Frame::ROOT,a6],d5
    move.w [Frame::OBJECT,a6],d4
    clr.w [Frame::RESULT,a6]
    tst.w d7
    beq TestWindow
    tst.w d6
    beq TestRoot

    ; From one window into another, or into a folder of the same one.
    move.w d4,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem DropFilesOnWindow
    addq.l #4,a7
    bra FilesDone

    ; From a window to the desktop, where it has to be an icon.
    TestRoot:
    cmp.w d5,d4
    bne IsOnIcon
    clr.l [a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::FILE_TO_DESKTOP,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | DesktopText::FILE_TO_DESKTOP,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra FilesDone
    IsOnIcon:
    move.w d4,[a7]
    move.w d7,-[a7]
    CallGem DropFilesOnIcon
    addq.l #2,a7
    FilesDone:
    bra Answer

    ; From the desktop.
    TestWindow:
    tst.w d6
    beq TestTargetIcon
    move.w d4,[a7]
    move.w d6,-[a7]
    CallGem DropIconsIntoWindow
    addq.l #2,a7
    bra Answer
    TestTargetIcon:
    cmp.w d5,d4
    beq Answer
    move.w d4,[a7]
    CallGem DropIconsOnIcon
    move.w d0,[Frame::RESULT,a6]
    Answer:
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Makes <DesktopData::ITEMS>: the root over the whole screen, and in it an object for the desktop and one for each
;; window. All others are free.
;; Uses: d0-d2, a0-a2
.proc StartItems
    .enum Frame
        TREE = -4
    .endenum
    ; D7: the object.
    link a6,#-4
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    lea [DesktopData::ITEMS,a5],a0
    move.l a0,[DesktopData::ITEMS_ADDRESS,a5]
    move.l a0,d0
    move.l d0,[Frame::TREE,a6]
    clr.w d7
    bra TestObject
    NextObject:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #-1,[DesktopData::ITEMS + ScreenObject::FIRST,a0]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #-1,[DesktopData::ITEMS,a0]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #-1,[DesktopData::ITEMS + ScreenObject::LAST,a0]
    addq.w #1,d7
    TestObject:
    cmp.w #OBJECT_COUNT,d7
    blt NextObject
    move.l a5,[a7]
    addi.l #DesktopData::ITEMS,[a7]
    move.l #RootObject,-[a7]
    move.w #ScreenObject::SIZE,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    move.w [GemScreenHeight],[a7]
    move.w [GemScreenWidth],-[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l a5,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    clr.w d7
    bra TestWindow
    NextWindow:
    move.l a5,d0
    move.w d7,d1
    addq.w #1,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::ITEMS,[a7]
    move.l #WindowObject,-[a7]
    move.w #ScreenObject::SIZE,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    move.w d7,[a7]
    addq.w #1,[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem AddObjectAndYield
    addq.l #6,a7
    addq.w #1,d7
    TestWindow:
    cmp.w #WINDOW_OBJECT_COUNT,d7
    blt NextWindow
    ReturnGem SAVED_D7 | SAVED_A5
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
    beq TestIfFound
    movea.l a5,a0
    move.w d7,d1
    addq.w #1,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    tst.w [DesktopData::ITEMS + ScreenObject::HEIGHT,a0]
    beq TestIfFound
    addq.w #1,d7
    TestIndex:
    cmp.w #5,d7
    blt RepeatTestWidth
    TestIfFound:
    cmp.w #5,d7
    bge Answer
    .if TOS_VERSION < $102
    move.w [Frame::SIZE + 2,a6],[a7]
    move.w [Frame::SIZE,a6],-[a7]
    move.w [Frame::PLACE + 2,a6],-[a7]
    move.w [Frame::PLACE,a6],-[a7]
    .else
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    .endif
    move.l a5,d0
    move.w d7,d1
    addq.w #1,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.w d7,d0
    addq.w #1,d0
    bra Return
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Gives a window's object a rectangle, and frees all objects that it contains.
;; In: a7 = the stack, with the return address, the object and the rectangle, five words
;; Uses: d0-d2, a0-a2
.proc SetWindowObject
    .enum Frame
        OBJECT = 8
        X = $A
        Y = $C
        WIDTH = $E
        HEIGHT = $10
    .endenum
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    movea.l [DesktopState],a5
    .if TOS_VERSION < $102
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::WIDTH,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    .endif
    move.l a5,d0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0

    ; D7: an object in it. The last one's next is the window's object.
    move.w [DesktopData::ITEMS + ScreenObject::FIRST,a0],d7
    bra TestObject
    FreeOne:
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
    TestObject:
    cmp.w [Frame::OBJECT,a6],d7
    bgt FreeOne
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    moveq #-1,d0
    move.w d0,[DesktopData::ITEMS + ScreenObject::LAST,a0]
    movea.l a5,a1
    move.w [Frame::OBJECT,a6],d2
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
    beq TestIfFound
    addq.w #1,d7
    TestObject:
    cmp.w #OBJECT_COUNT,d7
    blt RepeatTestItems
    TestIfFound:
    cmp.w #OBJECT_COUNT,d7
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
    .if TOS_VERSION < $102
    move.w [Frame::SIZE + 2,a6],[a7]
    move.w [Frame::SIZE,a6],-[a7]
    move.w [Frame::PLACE + 2,a6],-[a7]
    move.w [Frame::PLACE,a6],-[a7]
    .else
    move.l [Frame::SIZE,a6],-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    .endif
    move.l a5,d0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.w d7,d0
    bra Return
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

.if TOS_VERSION < $102

;; Makes a folder the current one of its drive. For the drive 0 it does nothing. The cartridge's letter, a small c,
;; isn't left out.
;; In: a7 = the stack, with the return address, the drive's letter, a word, and the folders without the first `\`
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc OpenPath
    .enum Frame
        DRIVE = 8
        FOLDERS = $A
    .endenum
    ; A5: <DesktopData>.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    tst.w [Frame::DRIVE,a6]
    beq Answer
    move.w [Frame::DRIVE,a6],[a7]
    addi.w #-'A',[a7]
    CallGem CallDsetdrv
    move.w [Frame::DRIVE,a6],d0
    move.b d0,[DesktopData::SOURCE_PATH,a5]
    move.b #':',[DesktopData::SOURCE_PATH + 1,a5]
    move.b #BACKSLASH,[DesktopData::SOURCE_PATH + 2,a5]
    move.l a5,[a7]
    addi.l #DesktopData::SOURCE_PATH + 3,[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a5,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CallDsetpath
    Answer:
    moveq #1,d0
    ReturnGem SAVED_A5
.endproc

.else

;; Makes a folder the current one of its drive. For the cartridge it only clears <GemdosFailed>.
;; In: a7 = the stack, with the return address, the drive's letter, a word, and the folders without the first `\`
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc OpenPath
    .enum Frame
        BUFFER = -6
        INDEX = -2
        DRIVE = 8
        FOLDERS = $A
    .endenum
    link a6,#-$A
    move.l [DesktopBuffer],[Frame::BUFFER,a6]
    cmpi.w #'c',[Frame::DRIVE,a6]
    bne TestDrive
    clr.w [GemdosFailed]
    moveq #1,d0
    bra.w Return
    TestDrive:
    tst.w [Frame::DRIVE,a6]
    beq.w Answer
    move.w [Frame::DRIVE,a6],[a7]
    addi.w #-'A',[a7]
    CallGem CallDsetdrv
    movea.l [Frame::BUFFER,a6],a0

    ; The folders with a `\` in front, up to a space or a pattern.
    move.b #BACKSLASH,[PATH_IN_BUFFER,a0]
    move.l [Frame::BUFFER,a6],[a7]
    addi.l #PATH_IN_BUFFER + 1,[a7]
    move.l [Frame::FOLDERS,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #1,[Frame::INDEX,a6]
    bra TestIfLetter
    TestLetter:
    movea.l [Frame::BUFFER,a6],a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    cmpi.b #' ',[PATH_IN_BUFFER,a0]
    beq IsAtEnd
    movea.l [Frame::BUFFER,a6],a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    cmpi.b #'*',[PATH_IN_BUFFER,a0]
    bne StepIndex
    IsAtEnd:
    movea.l [Frame::BUFFER,a6],a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    clr.b [PATH_IN_BUFFER,a0]
    bra OpenIt
    bra TestIfLetter
    StepIndex:
    addq.w #1,[Frame::INDEX,a6]
    TestIfLetter:
    movea.l [Frame::BUFFER,a6],a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    tst.b [PATH_IN_BUFFER,a0]
    bne TestLetter
    OpenIt:
    move.l [Frame::BUFFER,a6],[a7]
    addi.l #PATH_IN_BUFFER,[a7]
    CallGem CallDsetpath
    Answer:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

.endif

;; Keeps the name and the command line of the program that runs next.
;; In: a7 = the stack, with the return address, the name, the command line, a word that isn't used, and one for the byte
;;   that comes before the command line: <SHOW_A_FILE>, <PRINT_A_FILE> or <COPY_A_DISK> for a routine of the system
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc KeepProgramToRun
    .enum Frame
        PROGRAM = 8
        COMMAND = $C
        UNUSED = $10
        COUNT = $12
    .endenum
    link a6,#-4
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    move.l a5,[a7]
    addi.l #DesktopData::PROGRAM,[a7]
    move.l [Frame::PROGRAM,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a5,[a7]
    addi.l #DesktopData::COMMAND + 1,[a7]
    move.l [Frame::COMMAND,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w [Frame::COUNT,a6],d0
    move.b d0,[DesktopData::COMMAND,a5]
    moveq #1,d0
    ReturnGem SAVED_A5
.endproc

;; Has a program run after the Desktop, which <DesktopData::PROGRAM> and <DesktopData::COMMAND> name, and draws a box
;; that grows from its icon.
;; In: a7 = the stack, with the return address, not 0 when it uses GEM, a word that is 0 in TOS 1.00 to run it at once
;;   and that TOS 1.02 doesn't use, the window with the icon, 0 for the desktop or -1 for none, and the icon's object,
;;   four words
;; Out: d0 = what `shel_write` returns
;; Uses: d1-d2, a0-a2
.proc SetProgram
    .enum Frame
        LOCALS = -4
        COUNT = -4
        RESULT = -2
        USES_GEM = 8
        WAITS = $A
        WINDOW = $C
        OBJECT = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    tst.b [DesktopData::COMMAND,a5]
    bne HasCount

    ; The command line gets its count and a carriage return, unless there is a count.
    move.l a5,[a7]
    addi.l #DesktopData::COMMAND + 1,[a7]
    CallGem MeasureText
    move.w d0,[Frame::COUNT,a6]
    move.b d0,[DesktopData::COMMAND,a5]
    movea.l a5,a0
    movea.w [Frame::COUNT,a6],a1
    adda.l a1,a0
    move.b #RETURN,[DesktopData::COMMAND + 1,a0]
    HasCount:
    move.l [DesktopData::COMMAND_ADDRESS,a5],[a7]
    move.l [DesktopData::PROGRAM_ADDRESS,a5],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::WAITS,a6],-[a7]
    move.w [Frame::USES_GEM,a6],-[a7]
    .else
    move.l [Frame::USES_GEM,a6],-[a7]
    .endif
    CallGem SetProgramWithBusyShape
    addq.l #8,a7
    move.w d0,[Frame::RESULT,a6]
    clr.b [DesktopData::COMMAND,a5]

    ; A box grows from the icon to the whole desktop, unless there is none.
    cmpi.w #-1,[Frame::WINDOW,a6]
    beq Answer
    .if TOS_VERSION < $102
    move.w [DesktopData::AREA + Rectangle::HEIGHT,a5],[a7]
    move.w [DesktopData::AREA + Rectangle::WIDTH,a5],-[a7]
    move.w [DesktopData::AREA + Rectangle::Y,a5],-[a7]
    move.w [DesktopData::AREA,a5],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    .else
    move.l [DesktopData::AREA + Rectangle::WIDTH,a5],-[a7]
    move.l [DesktopData::AREA,a5],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    .endif
    clr.w -[a7]
    CallGem GrowFromIcon
    .if TOS_VERSION < $102
    adda.l #12,a7
    .else
    adda.l #14,a7
    .endif
    Answer:
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_A5
.endproc

;; Shows the bee and sets the program that runs next.
;; In: a7 = the stack, with the return address, not 0 when it uses GEM, a word that is 0 in TOS 1.00 to run it at once
;;   and that TOS 1.02 doesn't use, and the addresses of its path and its command line
;; Out: d0 = what `shel_write` returns
;; Uses: d1-d2, a0-a2
.proc SetProgramWithBusyShape
    .enum Frame
        RESULT = -2
        USES_GEM = 8
        WAITS = $A
        PROGRAM = $C
        COMMAND = $10
    .endenum
    link a6,#-6
    clr.l [a7]
    move.w #BEE_SHAPE,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    move.l [Frame::COMMAND,a6],[a7]
    move.l [Frame::PROGRAM,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::WAITS,a6],-[a7]
    move.w [Frame::USES_GEM,a6],-[a7]
    .else
    move.l [Frame::USES_GEM,a6],-[a7]
    .endif
    move.w #1,-[a7]
    CallGem SetProgramToRunAndYield
    adda.l #10,a7
    move.w d0,[Frame::RESULT,a6]
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Goes back to the Desktop's resource.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc UseDesktopResource
    link a6,#-6
    clr.w [a7]
    move.l #DesktopGlobals,-[a7]
    move.w #DESKTOP_RESOURCE,-[a7]
    CallGem ChooseResource
    addq.l #6,a7
    moveq #1,d0
    ReturnGem 0
.endproc

;; Finds one of the Desktop's dialogs.
;; In: a7 = the stack, with the return address, the address for that of its tree, and its number, <DesktopDialog>, a
;;   word
;; Out: d0 = what `rsrc_gaddr` returns: 1, or 0 when there is none
;; Uses: d1-d2, a0-a2
.proc GetDesktopResource
    .enum Frame
        RESULT = -2
        ADDRESS = 8
        DIALOG = $C
    .endenum
    link a6,#-6
    move.l [Frame::ADDRESS,a6],[a7]
    move.w [Frame::DIALOG,a6],-[a7]
    clr.w -[a7]
    CallGem FindResourceAndYield
    addq.l #4,a7
    move.w d0,[Frame::RESULT,a6]
    ReturnGem 0
.endproc

;; Copies one of the Desktop's texts to memory, for the names of the system's routines that run as programs.
;; In: a7 = the stack, with the return address and the text's number, <DesktopText>, a word
;; Out: d0 = the address of the copy
;; Uses: d1-d2, a0-a2
.proc GetProgramName
    .enum Frame
        FOUND = -4
        TEXT = 8
    .endenum
    link a6,#-8
    move.l a6,[a7]
    subq.l #-Frame::FOUND,[a7]
    move.w [Frame::TEXT,a6],-[a7]
    move.w #TEXT_RESOURCE,-[a7]
    CallGem FindResourceAndYield
    addq.l #4,a7
    move.l [Frame::FOUND,a6],[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::PROGRAM_NAME,[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l [DesktopState],d0
    add.l #DesktopData::PROGRAM_NAME,d0
    ReturnGem 0
.endproc
