; retrocore: style=strict
;; TOS 2.05 AND 2.06: HOW THE DESKTOP SELECTS AND DRAGS
;;
;; What a click or a held button does to icons and to the items in the windows, and where dragged things go. Tos.asm
;; describes the system as a whole.

;; Finds out what is below the mouse, and whether the dragged items can be dropped there: on an icon of the desktop, a
;; folder, or a program that takes a file's path.
;; In: a7 = the stack, with the return address, the mouse's place, a column and a line, two words, and the addresses
;;   that <FindUnderMouse> fills in
;; Out: d0 = 1, or 0
.proc CanDropHere
    .enum Frame
        LOCALS = -$E
        PATH = -$E
        PROGRAM = -$A
        IS_DOCUMENT = -6
        RECORD = -4
        X = 8
        Y = $A
        WINDOW = $C
        ITEM = $10
        IS_IN_WINDOW = $14
    .endenum
    ; D7: the item.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]

    ; What is below the mouse?
    move.l [Frame::IS_IN_WINDOW,a6],[a7]
    move.l [Frame::ITEM,a6],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    CallGem FindUnderMouse
    adda.l #12,a7
    tst.w d0
    beq.w No
    movea.l [Frame::ITEM,a6],a0
    move.w [a0],d7
    tst.w d7
    beq.w No
    movea.l [Frame::IS_IN_WINDOW,a6],a0
    tst.w [a0]
    bne TestInWindow

    ; An icon of the desktop takes it, unless it stands for a file that isn't a program.
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.w #DesktopKind::FILE,[a0]
    bne IconTakesIt
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.l [DesktopIcon::PATH,a0],[Frame::PATH,a6]
    bra TestProgram
    IconTakesIt:
    moveq #1,d0
    bra.w Return
    bra.w No

    ; In a window, a folder takes it.
    TestInWindow:
    move.w d7,[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.l [a0],-[a7]
    CallGem GetWindowItem
    addq.l #4,a7
    move.l d0,[Frame::RECORD,a6]
    movea.l [Frame::RECORD,a6],a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    beq TestFile
    moveq #1,d0
    bra Return
    TestFile:
    move.l [Frame::RECORD,a6],[a7]
    addi.l #FolderItem::NAME,[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.l [a0],-[a7]
    CallGem GetItemPath
    addq.l #4,a7
    move.l d0,[Frame::PATH,a6]

    ; A document takes nothing, and a program of any kind takes them.
    TestProgram:
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem FindProgramFor
    addq.l #4,a7
    move.l d0,[Frame::PROGRAM,a6]
    tst.w [Frame::IS_DOCUMENT,a6]
    bne No
    movea.l [Frame::PROGRAM,a6],a0
    move.w [a0],d0
    bra ChooseKind
    TakesArguments:
    moveq #1,d0
    bra Return
    bra No
    ChooseKind:
    subq.w #1,d0
    cmp.w #9,d0
    bhi No
    asl.w #2,d0
    movea.w d0,a0
    adda.l #DropRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    No:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Asks whether to stop when the user has pressed Undo.
;; Out: d0 = 1 to go on, or 0
.proc AskToGoOn
    link a6,#-4
    move.w #2,[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    CallGem AskDesktopBios
    addq.l #2,a7
    tst.l d0
    beq GoOn
    move.w #2,[a7]
    move.w #BIOS_INPUT,-[a7]
    CallGem AskDesktopBios
    addq.l #2,a7
    cmp.l #UNDO_KEY,d0
    bne GoOn
    move.w #DesktopText::ABORT,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    bne GoOn
    clr.w d0
    bra Return
    GoOn:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Shows the dialog about copying, moving or deleting the selected items, does it, and draws the windows again that it
;; changes.
;; In: a7 = the stack, with the return address, the address of the path where they go, and what to do, one of
;;   <FileOperation>, a word. With Control held, copying becomes moving; with Alternate, the user can change the names
.proc HandleSelection
    .enum Frame
        LOCALS = -$26
        TITLE = -$26
        AREA = -$22
        DRIVE = -$1A
        DRIVE_END = -$19
        PATH = -$18
        BYTES = -$14
        FILES = -$10
        FOLDERS = -$C
        KEYS = -8
        KEY_BITS = -7
        INDEX = -6
        BUTTON = -4
        KIND = -2
        TARGET = 8
        OPERATION = $C
    .endenum
    ; D7: the result. A5: the dialog's tree.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]

    ; Which keys are held? With Alternate, the names can be changed.
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    btst #ALTERNATE_BIT,[Frame::KEY_BITS,a6]
    beq KeepNames
    moveq #1,d0
    bra SetNames
    KeepNames:
    clr.w d0
    SetNames:
    move.w d0,[AsksForNames]
    move.l a6,[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    tst.w d0
    beq.w Return
    .if TOS_VERSION >= $206

    ; A target on a disk has to be a drive that is there.
    tst.w [Frame::OPERATION,a6]
    beq Prepare
    movea.l [Frame::TARGET,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    CallGem IsDriveAllowed
    tst.w d0
    beq.w Return
    Prepare:
    .endif

    ; Everything of the dialog is shown at first.
    move.w #1,[ShowsProgress]
    clr.w [IconPathsChanged]
    clr.b [Frame::DRIVE_END,a6]
    move.w #DesktopTree::COPY,[a7]
    CallGem GetTree
    movea.l d0,a5
    clr.w [CopyDialog::TARGET * ScreenObject::SIZE + ScreenObject::FLAGS,a5]
    clr.w [CopyDialog::DATES * ScreenObject::SIZE + ScreenObject::FLAGS,a5]
    move.w [Frame::OPERATION,a6],d0
    bra.w ChooseTitle

    ; Deleting has no target and no dates. The dialog asks first only when the preferences say so.
    Deletes:
    move.l #DeletesText,[Frame::TITLE,a6]
    move.w #ObjectFlag::HIDDEN,[CopyDialog::TARGET * ScreenObject::SIZE + ScreenObject::FLAGS,a5]
    move.w #ObjectFlag::HIDDEN,[CopyDialog::DATES * ScreenObject::SIZE + ScreenObject::FLAGS,a5]
    tst.w [AsksToDelete]
    bne DeletesDone
    clr.w [ShowsProgress]
    DeletesDone:
    bra.w Count

    ; Copying with Control held is moving.
    Copies:
    btst #CONTROL_BIT,[Frame::KEY_BITS,a6]
    bne Moves
    tst.w [AsksForNames]
    beq OnlyCopies
    move.l #CopiesAndRenamesText,d0
    bra TitleCopies
    OnlyCopies:
    move.l #CopiesText,d0
    TitleCopies:
    move.l d0,[Frame::TITLE,a6]
    tst.w [AsksToCopy]
    bne CopiesDone
    clr.w [ShowsProgress]
    CopiesDone:
    bra Count
    Moves:
    move.w #FileOperation::MOVE,[Frame::OPERATION,a6]
    tst.w [AsksForNames]
    beq OnlyMoves
    move.l #MovesAndRenamesText,d0
    bra TitleMoves
    OnlyMoves:
    move.l #MovesText,d0
    TitleMoves:
    move.l d0,[Frame::TITLE,a6]
    tst.w [AsksToCopy]
    bne MovesDone
    tst.w [AsksToDelete]
    bne MovesDone
    clr.w [ShowsProgress]
    MovesDone:
    bra Count
    bra Count
    ChooseTitle:
    tst.w d0
    beq.w Deletes
    cmp.w #1,d0
    beq Copies
    cmp.w #2,d0
    beq Moves

    ; Where are the items, and what is in them?
    Count:
    move.w [IconOutlineBottom],[a7]
    move.w [IconOutlineEnd],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    move.l [DesktopTreeAddress],-[a7]
    CallNear FindSelectedArea
    adda.l #10,a7
    move.w #1,[a7]
    move.w [Frame::KIND,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::BYTES,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FILES,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.w #FileOperation::COUNT,-[a7]
    move.l [Frame::TARGET,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem HandleFiles
    adda.l #24,a7
    tst.w d0
    bne FillDialog
    move.w #DesktopText::ILLEGAL,[a7]
    CallGem ShowPlainAlert
    bra.w Return

    ; The selected folders count too. Fill in the dialog.
    FillDialog:
    move.w [FoldersSelected],d0
    ext.l d0
    add.l d0,[Frame::FOLDERS,a6]
    movea.l [CopyDialog::TITLE * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [Frame::TITLE,a6],[a0]
    move.l [Frame::FOLDERS,a6],[a7]
    move.w #CopyDialog::FOLDERS,-[a7]
    move.l a5,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    move.l [Frame::FILES,a6],[a7]
    move.w #CopyDialog::FILES,-[a7]
    move.l a5,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    move.w #ObjectFlag::HIDDEN,[CopyDialog::NAMES * ScreenObject::SIZE + ScreenObject::FLAGS,a5]
    move.l #NoLabel,[a7]
    move.w #CopyDialog::SOURCE,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    movea.l [Frame::TARGET,a6],a0
    move.b [a0],[Frame::DRIVE,a6]
    move.l a6,[a7]
    addi.l #Frame::DRIVE,[a7]
    move.w #CopyDialog::TARGET,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7

    ; Without a question, the dialog has no buttons.
    tst.w [ShowsProgress]
    beq HideButtons
    clr.w d0
    bra Show
    HideButtons:
    move.w #$80,d0
    Show:
    move.w d0,[CopyDialog::BUTTONS * ScreenObject::SIZE + ScreenObject::FLAGS,a5]
    move.w #DesktopTree::COPY,[a7]
    CallGem ShowDialog
    tst.w [ShowsProgress]
    beq NoQuestion
    clr.w [a7]
    move.l a5,-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    and.w #$7FFF,d0
    move.w d0,[Frame::BUTTON,a6]
    bra TestDates
    NoQuestion:
    move.w #CopyDialog::OK,[Frame::BUTTON,a6]
    TestDates:
    btst #0,[CopyDialog::KEEP_DATES * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq DropDates
    moveq #1,d0
    bra Start
    DropDates:
    clr.w d0
    Start:
    move.w d0,[KeepsDates]
    move.w #1,[ShowsProgress]
    cmpi.w #CopyDialog::OK,[Frame::BUTTON,a6]
    bne Hide

    ; Do it, from the first item on. <ChangedDrives> tells which drives' windows are to be read again.
    clr.w [CopyDialog::NAMES * ScreenObject::SIZE + ScreenObject::FLAGS,a5]
    move.l #ChangedDrives,[a7]
    clr.w -[a7]
    move.w #DRIVE_LETTERS,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    move.w #1,[a7]
    move.w [Frame::KIND,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::BYTES,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FILES,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.w [Frame::OPERATION,a6],-[a7]
    move.l [Frame::TARGET,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem HandleFiles
    adda.l #24,a7
    move.w d0,d7
    Hide:
    movea.l a5,a0
    move.w [Frame::BUTTON,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [ScreenObject::STATE,a0]
    move.w #DesktopTree::COPY,[a7]
    CallGem HideDialog
    cmpi.w #CopyDialog::OK,[Frame::BUTTON,a6]
    bne.w Return
    tst.w d7
    beq.w Return

    ; Renew the windows of each drive that has changed.
    clr.w [Frame::INDEX,a6]
    bra TestIfAll
    TestDrive:
    movea.w [Frame::INDEX,a6],a0
    movea.l #ChangedDrives,a1
    tst.b [0,a0,a1.l]
    beq NextDrive
    move.w [Frame::INDEX,a6],d0
    add.w #'A',d0
    move.b d0,[Frame::DRIVE,a6]
    .if TOS_VERSION >= $206
    move.l a6,[a7]
    addi.l #Frame::DRIVE,[a7]
    CallGem RenewDriveWindows
    .else
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::DRIVE,[a7]
    CallGem RenewPathWindows
    addq.l #4,a7
    .endif
    NextDrive:
    addq.w #1,[Frame::INDEX,a6]
    TestIfAll:
    cmpi.w #DRIVE_LETTERS,[Frame::INDEX,a6]
    blt TestDrive

    ; When icons stood for what is gone or has another path, collect the paths, and after deleting draw the whole
    ; desktop.
    tst.w [IconPathsChanged]
    beq TestWindow
    CallGem CollectPaths
    tst.w [Frame::OPERATION,a6]
    bne TestWindow
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l #DesktopSpace,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; Draw the window with the selected items again, unless its drive was among them.
    TestWindow:
    cmpi.w #1,[SelectionIsInWindow]
    bne DrawArea
    movea.l [SelectedWindow],a0
    movea.l [DesktopWindow::PATH,a0],a0
    move.b [a0],d0
    ext.w d0
    add.w #-'A' & $FFFF,d0
    move.w d0,[Frame::INDEX,a6]
    movea.w [Frame::INDEX,a6],a0
    movea.l #ChangedDrives,a1
    tst.b [0,a0,a1.l]
    bne DrawArea
    move.l [SelectedWindow],[a7]
    CallGem RenewWindow
    DrawArea:
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Finds the rectangle around the selected objects that can be seen.
;; In: a7 = the stack, with the return address, the address of the tree, that for the <Rectangle>, and the width and
;;   height of its objects, two words
;; Out: d0 = 1, or 0 when no selected object can be seen; the rectangle is then empty
.proc FindSelectedArea
    .enum Frame
        LOCALS = -2
        HAS_FOUND = -2
        TREE = 8
        AREA = $C
        WIDTH = $10
        HEIGHT = $12
    .endenum
    ; D7: the object. D6 and D5: the smallest column and line. D4 and D3: the largest ones. A5: the tree. A4: the
    ; address for the rectangle.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a4-a5,-[a7]

    ; Start with an empty rectangle: its left side at the space's right end, and so on.
    movea.l [Frame::TREE,a6],a5
    movea.l [Frame::AREA,a6],a4
    move.w [DesktopSpace],d6
    add.w [DesktopSpace + Rectangle::WIDTH],d6
    move.w [DesktopSpace + Rectangle::Y],d5
    add.w [DesktopSpace + Rectangle::HEIGHT],d5
    clr.w d4
    clr.w d3
    clr.w [Frame::HAS_FOUND,a6]
    moveq #1,d7
    bra.w TestIfLast
    TestObject:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq.w NextObject
    move.w d7,[a7]
    move.l a5,-[a7]
    CallGem IsObjectVisible
    addq.l #4,a7
    tst.w d0
    beq.w NextObject

    ; Widen the rectangle for it.
    move.w #1,[Frame::HAS_FOUND,a6]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::X,a0],d6
    ble TestTop
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],d6
    TestTop:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::Y,a0],d5
    ble TestRight
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],d5
    TestRight:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::X,a0],d4
    bge TestBottom
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],d4
    TestBottom:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::Y,a0],d3
    bge NextObject
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],d3
    NextObject:
    addq.w #1,d7
    TestIfLast:
    cmp.w [ScreenObject::LAST,a5],d7
    ble.w TestObject

    ; Turn it into a place on the screen, as large as the objects reach.
    tst.w [Frame::HAS_FOUND,a6]
    beq NothingFound
    move.w d6,d0
    add.w [ScreenObject::X,a5],d0
    move.w d0,[a4]
    move.w d5,d0
    add.w [ScreenObject::Y,a5],d0
    move.w d0,[Rectangle::Y,a4]
    move.w d4,d0
    sub.w d6,d0
    add.w [Frame::WIDTH,a6],d0
    move.w d0,[Rectangle::WIDTH,a4]
    move.w d3,d0
    sub.w d5,d0
    add.w [Frame::HEIGHT,a6],d0
    move.w d0,[Rectangle::HEIGHT,a4]
    bra Answer
    NothingFound:
    clr.w [a4]
    clr.w [Rectangle::Y,a4]
    clr.w [Rectangle::WIDTH,a4]
    clr.w [Rectangle::HEIGHT,a4]
    Answer:
    move.w [Frame::HAS_FOUND,a6],d0
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Selects what lies in a rectangle, of a window or of the desktop.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, or 0 for the desktop; that of the
;;   <Rectangle>; and the AES's number of the window, a word
.proc SelectInArea
    .enum Frame
        LOCALS = -$12
        IS_IN_WINDOW = -$12
        PART = -$10
        HAS_FOUND = -8
        TREE_Y = -6
        TREE_X = -4
        WINDOW = 8
        AREA = $C
        HANDLE = $10
    .endenum
    ; D7: the object. D6 and D5: the smallest column and line. D4 and D3: the largest ones. A5: the address of the
    ; <DesktopWindow>. A4: the tree.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.l a5,d0
    beq UseDesktop

    ; In a window, only what can be seen counts.
    move.l [Frame::AREA,a6],[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    move.w #1,[Frame::IS_IN_WINDOW,a6]
    movea.l [DesktopWindow::TREE,a5],a4
    bra Begin
    UseDesktop:
    movea.l [DesktopTreeAddress],a4
    clr.w [Frame::IS_IN_WINDOW,a6]

    ; Start with an empty rectangle for what gets drawn.
    Begin:
    move.w [ScreenObject::X,a4],[Frame::TREE_X,a6]
    move.w [ScreenObject::Y,a4],[Frame::TREE_Y,a6]
    clr.w [Frame::HAS_FOUND,a6]
    move.w [ScreenObject::WIDTH,a4],d6
    add.w [Frame::TREE_X,a6],d6
    move.w [ScreenObject::HEIGHT,a4],d5
    add.w [Frame::TREE_Y,a6],d5
    clr.w d4
    clr.w d3
    moveq #1,d7
    bra.w TestIfLast
    TestObject:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmpi.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    beq.w NextObject

    ; Does it touch the frame?
    move.l a6,[a7]
    addi.l #Frame::PART,[a7]
    move.l a4,d0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::TREE_X,a6],d0
    add.w d0,[Frame::PART,a6]
    move.w [Frame::TREE_Y,a6],d0
    add.w d0,[Frame::PART + Rectangle::Y,a6]
    move.l a6,[a7]
    addi.l #Frame::PART,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq.w NextObject

    ; Widen the rectangle for it.
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::X,a0],d6
    ble TestTop
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],d6
    TestTop:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::Y,a0],d5
    ble TestRight
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],d5
    TestRight:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::X,a0],d4
    bge TestBottom
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::X,a0],d4
    TestBottom:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::Y,a0],d3
    bge Select
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::Y,a0],d3

    ; Select it, and in a window its record too.
    Select:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectState::SELECTED,[ScreenObject::STATE,a0]
    move.w #1,[Frame::HAS_FOUND,a6]
    tst.w [Frame::IS_IN_WINDOW,a6]
    beq NextObject
    move.w d7,[a7]
    move.l a5,-[a7]
    CallGem GetWindowItem
    addq.l #4,a7
    movea.l d0,a0
    move.w #1,[FolderItem::STATE,a0]
    NextObject:
    addq.w #1,d7
    TestIfLast:
    cmp.w [ScreenObject::LAST,a4],d7
    ble.w TestObject
    tst.w [Frame::HAS_FOUND,a6]
    beq Return

    ; Draw what has changed. All objects are as large as the first one.
    move.w d4,d0
    sub.w d6,d0
    add.w [ScreenObject::SIZE + ScreenObject::WIDTH,a4],d0
    move.w d0,[Frame::PART + Rectangle::WIDTH,a6]
    move.w d3,d0
    sub.w d5,d0
    add.w [ScreenObject::SIZE + ScreenObject::HEIGHT,a4],d0
    move.w d0,[Frame::PART + Rectangle::HEIGHT,a6]
    move.w d6,d0
    add.w [ScreenObject::X,a4],d0
    move.w d0,[Frame::PART,a6]
    move.w d5,d0
    add.w [ScreenObject::Y,a4],d0
    move.w d0,[Frame::PART + Rectangle::Y,a6]
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::PART,[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws the dotted frame that follows the mouse, or takes it away.
;; In: a7 = the stack, with the return address, two opposite corners, a column and a line each, four words
.proc DrawFrameDotted
    .enum Frame
        LOCALS = -$18
        X1 = -$14
        Y1 = -$12
        X2 = -$10
        Y2 = -$E
        X3 = -$C
        Y3 = -$A
        X4 = -8
        Y4 = -6
        X5 = -4
        Y5 = -2
        X = 8
        Y = $A
        OTHER_X = $C
        OTHER_Y = $E
    .endenum
    link a6,#Frame::LOCALS

    ; Take the pointer from the screen.
    move.w #HIDE_POINTER,[a7]
    CallGem SetPointer

    ; The five corners of the closed frame.
    move.w [Frame::X,a6],d0
    move.w d0,[Frame::X5,a6]
    move.w d0,[Frame::X4,a6]
    move.w d0,[Frame::X1,a6]
    move.w [Frame::Y,a6],d0
    move.w d0,[Frame::Y5,a6]
    move.w d0,[Frame::Y2,a6]
    move.w d0,[Frame::Y1,a6]
    move.w [Frame::OTHER_X,a6],d0
    move.w d0,[Frame::X3,a6]
    move.w d0,[Frame::X2,a6]
    move.w [Frame::OTHER_Y,a6],d0
    move.w d0,[Frame::Y4,a6]
    move.w d0,[Frame::Y3,a6]
    move.w #1,[a7]
    move.w #3,-[a7]
    clr.w -[a7]
    CallGem SetColors
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::X1,[a7]
    move.w #5,-[a7]
    CallGem DrawDottedLines
    addq.l #2,a7

    ; Bring the pointer back.
    move.w #SHOW_POINTER,[a7]
    CallGem SetPointer
    ReturnGem 0
.endproc

;; While the left button is held, lets the user pull a frame around some items, and selects them.
;; In: a7 = the stack, with the return address, the AES's number of the window, or 0, a word, and the address of its
;;   <DesktopWindow>, or 0
.proc DragFrame
    .enum Frame
        LOCALS = -$10
        AREA = -$10
        KEYS = -8
        BUTTONS = -6
        MOUSE_Y = -4
        MOUSE_X = -2
        HANDLE = 8
        WINDOW = $A
    .endenum
    ; D7 and D6: the corner where it started. D5 and D4: the other corner.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]

    ; Is the button still held?
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #2,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    btst #0,[Frame::BUTTONS + 1,a6]
    beq.w Return

    ; `graf_mouse`, shape 3: the hand with the pointing finger.
    move.w #3,[a7]
    CallGem SetPointer

    ; Draw on the whole space of the desktop, while nothing else may.
    move.w [DesktopSpace],[Frame::AREA,a6]
    move.w [DesktopSpace + Rectangle::Y],[Frame::AREA + Rectangle::Y,a6]
    move.w [DesktopSpace],d0
    add.w [DesktopSpace + Rectangle::WIDTH],d0
    move.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.w [DesktopSpace + Rectangle::Y],d0
    add.w [DesktopSpace + Rectangle::HEIGHT],d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w #1,-[a7]
    CallGem SetClippingArea
    addq.l #2,a7
    move.w #1,[a7]
    CallGem LockScreenAndYield
    bra.w Start

    ; The frame starts at the mouse.
    Begin:
    btst #0,[Frame::BUTTONS + 1,a6]
    beq.w Finish
    move.w [Frame::MOUSE_Y,a6],d4
    move.w d4,d6
    move.w [Frame::MOUSE_X,a6],d5
    move.w d5,d7
    move.w d4,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallNear DrawFrameDotted
    addq.l #6,a7
    bra TestIfHeld
    TestIfMoved:
    cmp.w [Frame::MOUSE_X,a6],d5
    bne Follow
    cmp.w [Frame::MOUSE_Y,a6],d4
    beq AskAgain

    ; Take the old frame away, and draw the new one.
    Follow:
    btst #0,[Frame::BUTTONS + 1,a6]
    beq AskAgain
    move.w d4,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallNear DrawFrameDotted
    addq.l #6,a7
    move.w [Frame::MOUSE_Y,a6],[a7]
    move.w [Frame::MOUSE_X,a6],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallNear DrawFrameDotted
    addq.l #6,a7
    move.w [Frame::MOUSE_Y,a6],d4
    move.w [Frame::MOUSE_X,a6],d5
    AskAgain:
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #2,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    TestIfHeld:
    btst #0,[Frame::BUTTONS + 1,a6]
    bne TestIfMoved
    move.w d4,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallNear DrawFrameDotted
    addq.l #6,a7
    Finish:
    bra FindArea
    Start:
    bra.w Begin

    ; Take the two corners for a rectangle, and select what is in it.
    FindArea:
    move.w d5,[a7]
    move.w d7,-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[Frame::AREA,a6]
    move.w d4,[a7]
    move.w d6,-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.w d5,[a7]
    move.w d7,-[a7]
    bsr FindDistance
    addq.l #2,a7
    move.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.w d4,[a7]
    move.w d6,-[a7]
    bsr FindDistance
    addq.l #2,a7
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    tst.w [Frame::AREA + Rectangle::WIDTH,a6]
    beq Leave
    tst.w [Frame::AREA + Rectangle::HEIGHT,a6]
    beq Leave
    move.w [Frame::HANDLE,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallNear SelectInArea
    addq.l #8,a7
    Leave:
    clr.w [a7]
    CallGem LockScreenAndYield
    clr.w [a7]
    CallGem SetPointer
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Tells how far two numbers are apart.
;; In: a7 = the stack, with the return address, the numbers, two words
;; Out: d0 = the distance
.proc FindDistance
    .enum Frame
        FIRST = 8
        SECOND = $A
    .endenum
    link a6,#-4
    move.w [Frame::FIRST,a6],d0
    cmp.w [Frame::SECOND,a6],d0
    ble Reverse
    move.w [Frame::FIRST,a6],d0
    sub.w [Frame::SECOND,a6],d0
    bra Return
    bra Return
    Reverse:
    move.w [Frame::SECOND,a6],d0
    sub.w [Frame::FIRST,a6],d0
    Return:
    ReturnGem 0
.endproc

;; Handles items of a window that were dropped on the desktop: each gets an icon there, or the icon that they were
;; dropped on takes them.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>; the item that the mouse held, and
;;   the icon that it was dropped on, or 0, two words; and how far the items were moved, a column and a line,
;;   two words
.proc DropOnDesktop
    .enum Frame
        LOCALS = -$28
        COMMAND = -$28
        PATH = -$24
        NAME = -$20
        OBJECT_Y = -$12
        OBJECT_X = -$10
        ICON_KIND = -$E
        HAS_MORE = -$C
        KIND = -$A
        IS_FIRST = -8
        SHAPE = -6
        RECORD = -4
        WINDOW = 8
        ITEM = $C
        ICON = $E
        X = $10
        Y = $12
    .endenum
    ; D7: the new icon. A5: the address of the <DesktopWindow>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    tst.w [Frame::ICON,a6]
    bne.w DropOnIcon

    ; They were dropped on free space: make an icon for each selected item.
    move.w #1,[Frame::IS_FIRST,a6]
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    bra.w TestIfMore

    ; A folder or a file?
    NextItem:
    cmpi.w #DesktopKind::WINDOW_FOLDER,[Frame::KIND,a6]
    bne IsFile
    move.w #DesktopKind::FOLDER,[Frame::ICON_KIND,a6]
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyFolderName
    addq.l #4,a7
    bra FindShape
    IsFile:
    move.w #DesktopKind::FILE,[Frame::ICON_KIND,a6]
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyItemName
    addq.l #4,a7

    ; Find the icon that the settings have for the name.
    FindShape:
    move.l a6,[a7]
    subq.l #6,[a7]
    cmpi.w #DesktopKind::WINDOW_FOLDER,[Frame::KIND,a6]
    bne FindForFile
    clr.w -[a7]
    bra Find
    FindForFile:
    move.w #-1,-[a7]
    Find:
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem FindIconFor
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.w [Frame::ICON_KIND,a6],-[a7]
    move.w [Frame::SHAPE,a6],-[a7]
    clr.w -[a7]
    CallNear AddIcon
    addq.l #6,a7
    move.w d0,d7
    cmp.w #-1,d7
    bne Place
    move.w #DesktopText::NO_MORE_ICONS,[a7]
    CallGem ShowPlainAlert
    bra.w Finish

    ; The first one goes to where the item that the mouse held was dragged, even when that is another one; the others
    ; get the first free place.
    Place:
    tst.w [Frame::IS_FIRST,a6]
    beq SetPath
    move.l a6,[a7]
    addi.l #Frame::OBJECT_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::OBJECT_X,[a7]
    move.w [Frame::ITEM,a6],-[a7]
    move.l [DesktopWindow::TREE,a5],-[a7]
    CallGem FindObjectPlaceAndYield
    adda.l #10,a7
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopTreeAddress],d0
    move.l d0,[a7]
    addi.l #ScreenObject::Y,[a7]
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopTreeAddress],d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::OBJECT_Y,a6],d0
    add.w d0,[a7]
    move.w [Frame::X,a6],-[a7]
    move.w [Frame::OBJECT_X,a6],d0
    add.w d0,[a7]
    CallGem PlaceInGrid
    addq.l #8,a7
    clr.w [Frame::IS_FIRST,a6]

    ; It stands for the item's path.
    SetPath:
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    move.l d0,[a7]
    addi.l #DesktopIcon::PATH,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem KeepPath
    addq.l #4,a7
    movea.l [DesktopIcons],a0
    move.w d7,d1
    muls #DesktopIcon::SIZE,d1
    tst.l [DesktopIcon::PATH,a0,d1.l]
    bne Draw
    move.w #DesktopText::NO_MORE_ICONS,[a7]
    CallGem ShowPlainAlert
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopTreeAddress],d0
    movea.l d0,a0
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    bra Finish
    Draw:
    move.w d7,[a7]
    move.l #DesktopSpace,-[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetNextSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    TestIfMore:
    tst.w [Frame::HAS_MORE,a6]
    bne.w NextItem
    Finish:
    move.w #1,[a7]
    move.l a5,-[a7]
    CallGem DeselectWindow
    addq.l #4,a7
    bra.w Return

    ; An icon for a program gets the item's path as its command line, and others the selected items.
    DropOnIcon:
    move.w [Frame::ICON,a6],d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.w #DesktopKind::FILE,[a0]
    bne NoCommand
    move.w [Frame::ITEM,a6],[a7]
    move.l a5,-[a7]
    CallGem GetWindowItem
    addq.l #4,a7
    move.l d0,[Frame::RECORD,a6]
    move.l [DesktopWindow::ITEM_PATH,a5],[a7]
    addq.l #1,[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [DesktopWindow::ITEM_PATH,a5],[a7]
    addq.l #1,[a7]
    move.l [Frame::RECORD,a6],-[a7]
    addi.l #FolderItem::NAME,[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    move.l [DesktopWindow::ITEM_PATH,a5],-[a7]
    move.l [DesktopWindow::ITEM_PATH,a5],-[a7]
    addq.l #1,[a7]
    CallGem MeasureText
    addq.l #4,a7

    ; The length goes in front of the text.
    movea.l [a7]+,a0
    move.b d0,[a0]
    move.l [DesktopWindow::ITEM_PATH,a5],[Frame::COMMAND,a6]
    bra Give
    NoCommand:
    move.l #NoLabel,[Frame::COMMAND,a6]
    Give:
    move.l [Frame::COMMAND,a6],[a7]
    move.w [Frame::ICON,a6],-[a7]
    CallNear GiveToIcon
    addq.l #2,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Handles icons of the desktop that were dropped on the desktop: they move there, or the icon that they were dropped on
;; takes them. A floppy disk that is dropped on the other one is copied.
;; In: a7 = the stack, with the return address, the icon that the mouse held, and the one that it was dropped on, or 0,
;;   two words; and how far it was moved, two words
.proc DropIcon
    .enum Frame
        LOCALS = -$26
        COMMAND = -$26
        MOVED = -$1E
        AREA = -$18
        OTHER_DRIVE = -$10
        DRIVE_TEXT = -$E
        ICON = 8
        TARGET = $A
        DISTANCE_X = $C
        DISTANCE_Y = $E
    .endenum
    ; D7: the letter of the drive that was moved. A5: the desktop's tree.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopTreeAddress],a5

    ; They were dropped on free space: move each selected icon.
    tst.w [Frame::TARGET,a6]
    bne.w DropOnIcon
    tst.w [Frame::DISTANCE_X,a6]
    bne Moves
    tst.w [Frame::DISTANCE_Y,a6]
    beq.w Moved
    Moves:
    move.w #1,[Frame::MOVED,a6]
    bra.w FindNext
    MoveIcon:
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l #IconSize,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; Where it is now, to be drawn again, and the place in the grid that is next to the new one.
    move.w [Frame::MOVED,a6],d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::X,a5,d0.l],d0
    add.w [ScreenObject::X,a5],d0
    move.w d0,[Frame::AREA,a6]
    move.w [Frame::MOVED,a6],d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::Y,a5,d0.l],d0
    add.w [ScreenObject::Y,a5],d0
    move.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.l a5,d0
    move.w [Frame::MOVED,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #ScreenObject::Y,[a7]
    move.l a5,d0
    move.w [Frame::MOVED,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    move.w [Frame::DISTANCE_Y,a6],d0
    add.w d0,[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.w [Frame::DISTANCE_X,a6],d0
    add.w d0,[a7]
    CallGem PlaceInGrid
    addq.l #8,a7

    ; Draw the old place and the new one.
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    move.w [Frame::MOVED,a6],[a7]
    move.l #DesktopSpace,-[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    addq.w #1,[Frame::MOVED,a6]
    FindNext:
    move.l a6,[a7]
    addi.l #Frame::MOVED,[a7]
    move.l a5,-[a7]
    move.w [Frame::MOVED,a6],-[a7]
    CallGem FindSelectedObject
    addq.l #6,a7
    tst.w d0
    bne.w MoveIcon
    Moved:
    bra.w Return

    ; Two drives?
    DropOnIcon:
    move.w [Frame::ICON,a6],d0
    muls #ScreenObject::SIZE,d0
    movea.l [ScreenObject::DETAILS,a5,d0.l],a0
    move.b [IconDetails::LETTER + 1,a0],d7
    move.w [Frame::TARGET,a6],d0
    muls #ScreenObject::SIZE,d0
    movea.l [ScreenObject::DETAILS,a5,d0.l],a0
    move.b [IconDetails::LETTER + 1,a0],[Frame::OTHER_DRIVE,a6]
    move.w [Frame::ICON,a6],d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.w #DesktopKind::DRIVE,[a0]
    bne TestTarget
    move.w [Frame::TARGET,a6],d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.w #DesktopKind::DRIVE,[a0]
    bne TestTarget
    cmp.b [Frame::OTHER_DRIVE,a6],d7
    bne TestDrives

    ; A drive can't be copied to itself.
    move.w #DesktopText::ILLEGAL,[a7]
    CallGem ShowPlainAlert
    bra.w Return
    bra TestTarget

    ; One floppy disk onto the other is a copy of the whole disk.
    TestDrives:
    cmp.b #'A',d7
    beq TestOther
    cmp.b #'B',d7
    bne TestTarget
    TestOther:
    cmpi.b #'A',[Frame::OTHER_DRIVE,a6]
    beq CopyDisk
    cmpi.b #'B',[Frame::OTHER_DRIVE,a6]
    bne TestTarget
    CopyDisk:
    move.b d7,[Frame::DRIVE_TEXT,a6]
    move.w #1,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DRIVE_TEXT,[a7]
    CallGem RunDiskDialog
    addq.l #4,a7
    bra Return

    ; A program gets the icon's path as its command line, and others the selected icons.
    TestTarget:
    move.w [Frame::TARGET,a6],d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.w #DesktopKind::FILE,[a0]
    bne NoCommand
    move.l #PathRoom,[a7]
    movea.l [DesktopIcons],a0
    move.w [Frame::ICON,a6],d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],-[a7]
    CallGem MakeCommand
    addq.l #4,a7
    tst.w d0
    beq NoPath
    move.l #PathRoom,[Frame::COMMAND,a6]
    bra PathMade
    NoPath:
    bra Return
    PathMade:
    bra Give
    NoCommand:
    move.l #NoLabel,[Frame::COMMAND,a6]
    Give:
    move.l [Frame::COMMAND,a6],[a7]
    move.w [Frame::TARGET,a6],-[a7]
    CallNear GiveToIcon
    addq.l #2,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Works out the outlines of all selected objects that can be seen, for <DrawOutlines>. The memory for them is the
;; largest block that GEMDOS has free.
;; In: a7 = the stack, with the return address, the address of the tree, and 1 for icons or 0 for lines of text, a word
;; Out: d0 = 1, or 0 when there is no memory
.proc PrepareOutlines
    .enum Frame
        LOCALS = -$1E
        ROOT = -$1E
        SHAPE = -$1A
        POINTS = -$16
        COUNT = -$14
        OBJECT = -$12
        LAST = -$E
        TREE_Y = -$A
        TREE_X = -8
        POINT = -6
        Y = -4
        X = -2
        TREE = 8
        IS_ICONS = $C
    .endenum
    ; A5: the address of the object. A4: the place in the memory.
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]

    ; Get the largest free block.
    movea.l [Frame::TREE,a6],a5
    move.l #-1,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[OutlinePoints]
    bne TakeMemory
    clr.w d0
    bra.w Return
    TakeMemory:
    move.l [OutlinePoints],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7

    ; An outline of ten points takes 40 bytes. Are there more objects than that?
    move.l d0,[OutlinePoints]
    move.l #$28,-[a7]
    move.l [OutlinePoints],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,[Frame::OBJECT,a6]
    clr.l d0
    move.w [ScreenObject::LAST,a5],d0
    move.l d0,[Frame::LAST,a6]
    move.l [Frame::LAST,a6],d0
    cmp.l [Frame::OBJECT,a6],d0
    ble Begin
    move.l [Frame::OBJECT,a6],[Frame::LAST,a6]

    ; The first word is for the number of outlines, and the first object behind the root is next.
    Begin:
    move.w [ScreenObject::X,a5],[Frame::TREE_X,a6]
    move.w [ScreenObject::Y,a5],[Frame::TREE_Y,a6]
    movea.l [OutlinePoints],a4
    addq.l #2,a4
    move.l a5,[Frame::ROOT,a6]
    adda.l #ScreenObject::SIZE,a5
    tst.w [Frame::IS_ICONS,a6]
    beq UseText
    moveq #9,d0
    bra SetPoints
    UseText:
    moveq #5,d0
    SetPoints:
    move.w d0,[Frame::POINTS,a6]
    clr.w [Frame::COUNT,a6]
    clr.l [Frame::OBJECT,a6]
    bra.w TestIfLast

    ; Is it selected, and can it be seen?
    TestObject:
    btst #0,[ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq.w NextObject
    move.l [Frame::OBJECT,a6],d0
    move.w d0,[a7]
    addq.w #1,[a7]
    move.l [Frame::ROOT,a6],-[a7]
    CallGem IsObjectVisible
    addq.l #4,a7
    tst.w d0
    beq NextObject
    tst.w [Frame::IS_ICONS,a6]
    beq TextShape
    move.l #IconOutline,d0
    bra UseShape
    TextShape:
    move.l #TextOutline,d0
    UseShape:
    move.l d0,[Frame::SHAPE,a6]
    move.w [ScreenObject::X,a5],[Frame::X,a6]
    move.w [ScreenObject::Y,a5],[Frame::Y,a6]
    clr.w [Frame::POINT,a6]
    bra TestIfAllPoints

    ; Add the object's place to the outline's points.
    AddPoint:
    movea.l [Frame::SHAPE,a6],a0
    move.w [a0],d0
    add.w [Frame::X,a6],d0
    add.w [Frame::TREE_X,a6],d0
    move.w d0,[a4]+
    addq.l #2,[Frame::SHAPE,a6]
    movea.l [Frame::SHAPE,a6],a0
    move.w [a0],d0
    add.w [Frame::Y,a6],d0
    add.w [Frame::TREE_Y,a6],d0
    move.w d0,[a4]+
    addq.l #2,[Frame::SHAPE,a6]
    addq.w #1,[Frame::POINT,a6]
    TestIfAllPoints:
    move.w [Frame::POINT,a6],d0
    cmp.w [Frame::POINTS,a6],d0
    blt AddPoint
    addq.w #1,[Frame::COUNT,a6]
    NextObject:
    addq.l #1,[Frame::OBJECT,a6]
    adda.l #ScreenObject::SIZE,a5
    TestIfLast:
    move.l [Frame::OBJECT,a6],d0
    cmp.l [Frame::LAST,a6],d0
    blt.w TestObject
    movea.l [OutlinePoints],a4
    move.w [Frame::COUNT,a6],[a4]
    moveq #1,d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Moves the outlines that <PrepareOutlines> has made, and draws them, or takes them away.
;; In: a7 = the stack, with the return address, how far to move them, a column and a line, and 1 for icons or 0 for
;;   lines of text, three words
.proc DrawOutlines
    .enum Frame
        LOCALS = -$E
        OUTLINE = -$E
        AREA = -$A
        POINTS = -2
        DISTANCE_X = 8
        DISTANCE_Y = $A
        IS_ICONS = $C
    .endenum
    ; D7 and D6: how far to move them. D5: the point. D4: the object. D3: the number of objects. A5: the place in the
    ; outlines.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]

    ; Take the pointer from the screen, and draw only on the desktop.
    move.w [Frame::DISTANCE_X,a6],d7
    move.w [Frame::DISTANCE_Y,a6],d6
    move.w #HIDE_POINTER,[a7]
    CallGem SetPointer
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l #DesktopSpace,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::AREA + Rectangle::WIDTH,a6],d0
    add.w [Frame::AREA,a6],d0
    move.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.w [Frame::AREA + Rectangle::Y,a6],d0
    add.w [Frame::AREA + Rectangle::HEIGHT,a6],d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w #1,-[a7]
    CallGem SetClippingArea
    addq.l #2,a7

    ; Dotted lines that reverse what they cover, so that the second time takes them away.
    move.w #1,[a7]
    move.w #3,-[a7]
    clr.w -[a7]
    CallGem SetColors
    addq.l #4,a7
    movea.l [OutlinePoints],a5
    move.w [a5]+,d3
    tst.w [Frame::IS_ICONS,a6]
    beq UseText
    moveq #9,d0
    bra SetPoints
    UseText:
    moveq #5,d0
    SetPoints:
    move.w d0,[Frame::POINTS,a6]
    clr.w d4
    bra TestIfAll
    NextOutline:
    move.l a5,[Frame::OUTLINE,a6]
    clr.w d5
    bra TestIfAllPoints
    MovePoint:
    add.w d7,[a5]+
    add.w d6,[a5]+
    addq.w #1,d5
    TestIfAllPoints:
    cmp.w [Frame::POINTS,a6],d5
    blt MovePoint
    move.l [Frame::OUTLINE,a6],[a7]
    move.w [Frame::POINTS,a6],-[a7]
    CallGem DrawDottedLines
    addq.l #2,a7
    addq.w #1,d4
    TestIfAll:
    cmp.w d3,d4
    blt NextOutline

    ; Bring the pointer back.
    move.w #SHOW_POINTER,[a7]
    CallGem SetPointer
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Lets the user drag the selected items with the mouse, and does what their new place asks for.
;; In: a7 = the stack, with the return address, the item that the mouse holds, a word; 1 when it is in a window or 0 on
;;   the desktop, a word; and the address of the <DesktopWindow>
.proc DragSelection
    .enum Frame
        LOCALS = -$44
        START = -$44
        AREA = -$3C
        TARGET_WINDOW = -$34
        NEW_WINDOW = -$30
        OLD_Y = -$2C
        OLD_X = -$2A
        OVER_Y = -$28
        OVER_X = -$26
        WANTED_Y = -$24
        WANTED_X = -$22
        WAS_FREE = -$20
        TARGET_HANDLE = -$1E
        IS_TARGET_IN_WINDOW = -$1C
        IS_NEW_IN_WINDOW = -$1A
        NEW_TARGET = -$18
        Y = -$16
        X = -$14
        BUTTONS = -$12
        KEYS = -$10
        NEW_Y = -$E
        NEW_X = -$C
        TAKES_ITEMS = -$A
        HAS_MOVED = -8
        HEIGHT = -6
        WIDTH = -4
        IS_ICONS = -2
        ITEM = 8
        IS_IN_WINDOW = $A
        WINDOW = $C
    .endenum
    ; D7: the item. D6: tells whether it is in a window. D5: the object below the mouse. D4: that object's state before.
    ; A5: the address of the <DesktopWindow>. A4: the tree below the mouse. A3: the item's tree.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]

    ; Which button is held? Only a held item can be dragged.
    move.w [Frame::ITEM,a6],d7
    move.w [Frame::IS_IN_WINDOW,a6],d6
    movea.l [Frame::WINDOW,a6],a5
    move.l a6,[a7]
    addi.l #Frame::KEYS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::X,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    .if TOS_VERSION >= $206

    ; Something of the Desktop has to be below the mouse.
    move.l a6,[a7]
    addi.l #Frame::IS_TARGET_IN_WINDOW,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    addi.l #Frame::TARGET_WINDOW,[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    CallGem FindUnderMouse
    adda.l #12,a7
    tst.w d0
    beq.w Return
    .endif
    btst #0,[Frame::BUTTONS + 1,a6]
    beq.w Return
    tst.w d7
    beq.w Return
    move.w #1,[Frame::IS_ICONS,a6]
    move.w [IconOutlineEnd],[Frame::WIDTH,a6]
    move.w [IconOutlineBottom],[Frame::HEIGHT,a6]
    tst.w d6
    bne TestIfText
    movea.l [DesktopTreeAddress],a3
    bra TestIfSelected

    ; Lines of text have an outline of their own.
    TestIfText:
    tst.w [ShowsText]
    beq UseWindow
    clr.w [Frame::IS_ICONS,a6]
    move.w [TextOutlineRight],[Frame::WIDTH,a6]
    move.w [TextOutlineBottom],[Frame::HEIGHT,a6]
    UseWindow:
    movea.l [DesktopWindow::TREE,a5],a3
    TestIfSelected:
    movea.l a3,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    bne Prepare
    bra WaitOn

    ; An item that isn't selected can't be dragged: wait until the button is up.
    WaitForRelease:
    move.l a6,[a7]
    addi.l #Frame::KEYS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::X,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    btst #0,[Frame::BUTTONS + 1,a6]
    beq Released
    WaitOn:
    bra WaitForRelease
    Released:
    bra.w Return
    Prepare:
    move.w [Frame::IS_ICONS,a6],[a7]
    move.l a3,-[a7]
    CallNear PrepareOutlines
    addq.l #4,a7
    tst.w d0
    bne Begin
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    bra.w Return

    ; Shape 4, the open hand, and the outlines where the items are.
    Begin:
    move.w #4,[a7]
    CallGem SetPointer
    move.w [Frame::IS_ICONS,a6],[a7]
    clr.w -[a7]
    clr.w -[a7]
    CallNear DrawOutlines
    addq.l #4,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    move.l a3,-[a7]
    CallNear FindSelectedArea
    adda.l #10,a7
    move.l a6,[a7]
    addi.l #Frame::START,[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; Start with the item itself as what is below the mouse; its object is in <Frame::HAS_MOVED> for now.
    moveq #1,d4
    move.l a6,[a7]
    addi.l #Frame::IS_TARGET_IN_WINDOW,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    addi.l #Frame::TARGET_WINDOW,[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    CallGem FindUnderMouse
    adda.l #12,a7
    move.w [Frame::HAS_MOVED,a6],d5
    tst.w [Frame::IS_TARGET_IN_WINDOW,a6]
    bne UseTargetWindow
    move.l [DesktopTreeAddress],d0
    bra UseTree
    UseTargetWindow:
    movea.l [Frame::TARGET_WINDOW,a6],a0
    move.l [DesktopWindow::TREE,a0],d0
    UseTree:
    movea.l d0,a4
    tst.w [Frame::IS_TARGET_IN_WINDOW,a6]
    bne UseTargetHandle
    clr.w d0
    bra KeepHandle
    UseTargetHandle:
    movea.l [Frame::TARGET_WINDOW,a6],a0
    clr.w d0
    move.w [DesktopWindow::HANDLE,a0],d0
    KeepHandle:
    move.w d0,[Frame::TARGET_HANDLE,a6]
    clr.w [Frame::HAS_MOVED,a6]
    move.w [Frame::X,a6],[Frame::WANTED_X,a6]
    move.w [Frame::Y,a6],[Frame::WANTED_Y,a6]
    Follow:
    move.l a6,[a7]
    addi.l #Frame::KEYS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_X,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    btst #0,[Frame::BUTTONS + 1,a6]
    beq.w Drop

    ; Movements by up to two dots don't count.
    move.w [Frame::X,a6],[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    CallNear FindDistance
    addq.l #2,a7
    cmp.w #2,d0
    bgt Move
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::NEW_Y,a6],-[a7]
    CallNear FindDistance
    addq.l #2,a7
    cmp.w #2,d0
    ble.w NotMoved

    ; How far can the outlines go? They stay on the desktop, and wait at its edge until the mouse is back where it holds
    ; them.
    Move:
    move.w [Frame::AREA,a6],[Frame::OLD_X,a6]
    move.w [Frame::AREA + Rectangle::Y,a6],[Frame::OLD_Y,a6]
    move.w [Frame::OLD_X,a6],d0
    add.w [Frame::NEW_X,a6],d0
    sub.w [Frame::X,a6],d0
    move.w d0,[Frame::AREA,a6]
    move.w [Frame::OLD_Y,a6],d0
    add.w [Frame::NEW_Y,a6],d0
    sub.w [Frame::Y,a6],d0
    move.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l #DesktopSpace,-[a7]
    CallGem KeepInRectangle
    addq.l #4,a7
    move.w [Frame::AREA,a6],d0
    sub.w [Frame::OLD_X,a6],d0
    move.w d0,[Frame::OVER_X,a6]
    move.w [Frame::AREA + Rectangle::Y,a6],d0
    sub.w [Frame::OLD_Y,a6],d0
    move.w d0,[Frame::OVER_Y,a6]
    tst.w [Frame::OVER_X,a6]
    beq MoveColumn
    tst.w [Frame::OVER_X,a6]
    bge TestRightward
    move.w [Frame::WANTED_X,a6],d0
    cmp.w [Frame::NEW_X,a6],d0
    blt StayInColumn
    bra MoveColumn
    TestRightward:
    move.w [Frame::NEW_X,a6],d0
    cmp.w [Frame::WANTED_X,a6],d0
    bge MoveColumn
    StayInColumn:
    move.w [Frame::OVER_X,a6],d0
    sub.w d0,[Frame::AREA,a6]
    clr.w [Frame::OVER_X,a6]
    MoveColumn:
    move.w [Frame::OVER_X,a6],d0
    add.w d0,[Frame::WANTED_X,a6]
    tst.w [Frame::OVER_Y,a6]
    beq MoveLine
    tst.w [Frame::OVER_Y,a6]
    bge TestDownward
    move.w [Frame::WANTED_Y,a6],d0
    cmp.w [Frame::NEW_Y,a6],d0
    blt StayInLine
    bra MoveLine
    TestDownward:
    move.w [Frame::NEW_Y,a6],d0
    cmp.w [Frame::WANTED_Y,a6],d0
    bge MoveLine
    StayInLine:
    move.w [Frame::OVER_Y,a6],d0
    sub.w d0,[Frame::AREA + Rectangle::Y,a6]
    clr.w [Frame::OVER_Y,a6]

    ; Take the outlines away.
    MoveLine:
    move.w [Frame::OVER_Y,a6],d0
    add.w d0,[Frame::WANTED_Y,a6]
    move.w [Frame::IS_ICONS,a6],[a7]
    clr.w -[a7]
    clr.w -[a7]
    CallNear DrawOutlines
    addq.l #4,a7

    ; What is below the mouse now, and does it take the items?
    move.l a6,[a7]
    addi.l #Frame::IS_NEW_IN_WINDOW,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_TARGET,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_WINDOW,[a7]
    move.w [Frame::NEW_Y,a6],-[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    CallNear CanDropHere
    adda.l #12,a7
    move.w d0,[Frame::TAKES_ITEMS,a6]
    move.w #1,[Frame::HAS_MOVED,a6]
    move.l [Frame::TARGET_WINDOW,a6],d0
    cmp.l [Frame::NEW_WINDOW,a6],d0
    bne RestoreTarget
    cmp.w [Frame::NEW_TARGET,a6],d5
    bne RestoreTarget
    move.w [Frame::IS_TARGET_IN_WINDOW,a6],d0
    cmp.w [Frame::IS_NEW_IN_WINDOW,a6],d0
    beq.w DrawMoved

    ; It is another object: draw the one before as it was.
    RestoreTarget:
    tst.w d5
    beq TakeNewTarget
    movea.l a4,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmp.w [ScreenObject::STATE,a0],d4
    beq TakeNewTarget
    movea.l a4,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d4,[ScreenObject::STATE,a0]
    move.w d5,[a7]
    move.l #DesktopSpace,-[a7]
    move.w [Frame::TARGET_HANDLE,a6],-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    TakeNewTarget:
    tst.w [Frame::IS_NEW_IN_WINDOW,a6]
    bne TakeNewWindow
    clr.w [Frame::TARGET_HANDLE,a6]
    movea.l [DesktopTreeAddress],a4
    bra TestNewTarget
    TakeNewWindow:
    movea.l [Frame::NEW_WINDOW,a6],a0
    move.w [DesktopWindow::HANDLE,a0],[Frame::TARGET_HANDLE,a6]
    movea.l [Frame::NEW_WINDOW,a6],a0
    movea.l [DesktopWindow::TREE,a0],a4

    ; An object that was selected already is one of the dragged ones.
    TestNewTarget:
    movea.l a4,a0
    move.w [Frame::NEW_TARGET,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::STATE,a0],d4
    btst #0,d4
    beq IsFree
    clr.w d0
    bra KeepIfFree
    IsFree:
    moveq #1,d0
    KeepIfFree:
    move.w d0,[Frame::WAS_FREE,a6]
    tst.w [Frame::NEW_TARGET,a6]
    beq KeepTarget
    tst.w [Frame::TAKES_ITEMS,a6]
    beq KeepTarget
    movea.l a4,a0
    move.w [Frame::NEW_TARGET,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    bne KeepTarget

    ; It takes them: show it selected.
    movea.l a4,a0
    move.w [Frame::NEW_TARGET,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    ori.w #1,[ScreenObject::STATE,a0]
    move.w [Frame::NEW_TARGET,a6],[a7]
    move.l #DesktopSpace,-[a7]
    move.w [Frame::TARGET_HANDLE,a6],-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    KeepTarget:
    move.l [Frame::NEW_WINDOW,a6],[Frame::TARGET_WINDOW,a6]
    move.w [Frame::NEW_TARGET,a6],d5
    move.w [Frame::IS_NEW_IN_WINDOW,a6],[Frame::IS_TARGET_IN_WINDOW,a6]

    ; Draw the outlines at the new place.
    DrawMoved:
    move.w [Frame::IS_ICONS,a6],[a7]
    move.w [Frame::OVER_Y,a6],-[a7]
    move.w [Frame::OVER_X,a6],-[a7]
    CallNear DrawOutlines
    addq.l #4,a7
    move.w [Frame::NEW_X,a6],[Frame::X,a6]
    move.w [Frame::NEW_Y,a6],[Frame::Y,a6]
    NotMoved:
    bra.w Follow

    ; The button is up. Take the outlines away, and give back their memory.
    Drop:
    move.w [Frame::IS_ICONS,a6],[a7]
    clr.w -[a7]
    clr.w -[a7]
    CallNear DrawOutlines
    addq.l #4,a7
    move.l [OutlinePoints],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.w [a7]
    CallGem SetPointer
    tst.w [Frame::HAS_MOVED,a6]
    beq.w Return
    tst.w d5
    beq TestPlace

    ; Draw the object below the mouse as it was.
    movea.l a4,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d4,[ScreenObject::STATE,a0]
    move.w d5,[a7]
    move.l #DesktopSpace,-[a7]
    move.w [Frame::TARGET_HANDLE,a6],-[a7]
    CallGem DrawPieces
    addq.l #6,a7

    ; Nothing happens when the item is where it was.
    TestPlace:
    CallGem EnableMenuItems
    cmp.w [Frame::IS_NEW_IN_WINDOW,a6],d6
    bne Decide
    cmp.w [Frame::NEW_TARGET,a6],d7
    bne Decide
    cmpi.w #1,[Frame::IS_NEW_IN_WINDOW,a6]
    bne OnDesktopAgain
    cmpa.l [Frame::NEW_WINDOW,a6],a5
    beq.w Return
    bra Decide
    OnDesktopAgain:
    bra.w Return

    ; From a window to the desktop: to free space, or to an icon that takes it.
    Decide:
    cmp.w #1,d6
    bne FromDesktop
    tst.w [Frame::IS_NEW_IN_WINDOW,a6]
    bne FromWindowToWindow
    tst.w [Frame::NEW_TARGET,a6]
    beq FromWindowToDesktop
    tst.w [Frame::TAKES_ITEMS,a6]
    beq ToDesktopDone
    FromWindowToDesktop:
    move.w [Frame::AREA + Rectangle::Y,a6],[a7]
    move.w [Frame::START + Rectangle::Y,a6],d0
    sub.w d0,[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.w [Frame::START,a6],d0
    sub.w d0,[a7]
    move.w [Frame::NEW_TARGET,a6],-[a7]
    move.w d7,-[a7]
    move.l a5,-[a7]
    CallNear DropOnDesktop
    adda.l #10,a7
    ToDesktopDone:
    bra FromWindowDone

    ; From a window to a window: what doesn't take it stands for the window's own folder.
    FromWindowToWindow:
    tst.w [Frame::TAKES_ITEMS,a6]
    bne DropInWindow
    clr.w [Frame::NEW_TARGET,a6]
    DropInWindow:
    move.l [Frame::NEW_WINDOW,a6],[a7]
    move.w [Frame::NEW_TARGET,a6],-[a7]
    move.l a5,-[a7]
    move.w d7,-[a7]
    CallNear DropOnWindow
    addq.l #8,a7
    FromWindowDone:
    bra Return

    ; From the desktop to the desktop: onto one of the dragged icons is as to free space.
    FromDesktop:
    tst.w [Frame::IS_NEW_IN_WINDOW,a6]
    bne FromDesktopToWindow
    tst.w [Frame::WAS_FREE,a6]
    bne TestIconTarget
    clr.w [Frame::NEW_TARGET,a6]
    TestIconTarget:
    tst.w [Frame::NEW_TARGET,a6]
    beq MoveIcons
    tst.w [Frame::TAKES_ITEMS,a6]
    beq FromDesktopDone
    MoveIcons:
    move.w [Frame::AREA + Rectangle::Y,a6],[a7]
    move.w [Frame::START + Rectangle::Y,a6],d0
    sub.w d0,[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.w [Frame::START,a6],d0
    sub.w d0,[a7]
    move.w [Frame::NEW_TARGET,a6],-[a7]
    move.w d7,-[a7]
    CallNear DropIcon
    addq.l #6,a7
    FromDesktopDone:
    bra Return

    ; From the desktop to a window.
    FromDesktopToWindow:
    tst.w [Frame::TAKES_ITEMS,a6]
    bne DropIconInWindow
    clr.w [Frame::NEW_TARGET,a6]
    DropIconInWindow:
    move.l [Frame::NEW_WINDOW,a6],[a7]
    move.w [Frame::NEW_TARGET,a6],-[a7]
    clr.l -[a7]
    move.w d7,-[a7]
    CallNear DropOnWindow
    addq.l #8,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Gives what was dropped on an icon of the desktop to it: a drive or a folder copies it, the trash can deletes it, a
;; program gets it as its command line, and the printer prints it.
;; In: a7 = the stack, with the return address, the icon, a word, and the address of the command line for a program
.proc GiveToIcon
    .enum Frame
        LOCALS = -$10
        PATH = -$10
        ICON = 8
        COMMAND = $A
    .endenum
    ; A5: the address of the <DesktopIcon>.
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]

    ; What kind of icon is it?
    move.w [Frame::ICON,a6],d0
    muls #DesktopIcon::SIZE,d0
    movea.l d0,a5
    adda.l [DesktopIcons],a5
    move.w [a5],d0
    bra.w ChooseKind
    OnFolder:
    move.w #FileOperation::COPY,[a7]
    move.l [DesktopIcon::PATH,a5],-[a7]
    CallNear HandleSelection
    addq.l #4,a7
    bra.w Return

    ; A drive's root is where it goes.
    OnDrive:
    move.l a6,[a7]
    addi.l #Frame::PATH + 2,[a7]
    move.l #DrivePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.b [DesktopIcon::ICON + IconDetails::LETTER + 1,a5],[Frame::PATH + 2,a6]
    move.w #FileOperation::COPY,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH + 2,[a7]
    CallNear HandleSelection
    addq.l #4,a7
    bra Return

    ; The trash can works as the menu's item for deleting does.
    OnTrash:
    move.w #MenuItem::DELETE,[a7]
    CallGem ChooseFileItem
    bra Return
    OnFile:
    move.l [Frame::COMMAND,a6],[a7]
    move.w [Frame::ICON,a6],-[a7]
    clr.l -[a7]
    CallGem OpenIconFile
    addq.l #6,a7
    bra Return
    OnPrinter:
    CallGem PrintSelection
    bra Return
    Illegal:
    move.w #DesktopText::ILLEGAL,[a7]
    CallGem ShowPlainAlert
    bra Return
    bra Return
    ChooseKind:
    subq.w #DesktopKind::DRIVE,d0
    cmp.w #7,d0
    bhi Illegal
    asl.w #2,d0
    movea.w d0,a0
    adda.l #IconTargetRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Handles items that were dropped on a window: the folder or the program that they lie on takes them, or the window's
;; own folder.
;; In: a7 = the stack, with the return address, the item that the mouse held, a word; the address of its
;;   <DesktopWindow>, or 0 for the desktop; the item that it was dropped on, or 0, a word; and the address of the window
;;   that it was dropped on
.proc DropOnWindow
    .enum Frame
        ITEM = 8
        FROM = $A
        TARGET = $E
        WINDOW = $10
    .endenum
    ; A5: the address of the <FolderItem>. A4: that of the path or the command line.
    link a6,#0
    movem.l d7/a4-a5,-[a7]

    ; The path is put together in the window's room for it, or in another when the items come from the same window.
    move.l [Frame::FROM,a6],d0
    cmp.l [Frame::WINDOW,a6],d0
    bne UseWindowPath
    move.l [DesktopPath],d0
    bra MakePath
    UseWindowPath:
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::ITEM_PATH,a0],d0
    MakePath:
    movea.l d0,a4
    move.l a4,[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::PATH,a0],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    tst.w [Frame::TARGET,a6]
    beq.w CopyHere

    ; Onto a folder: its path is the target.
    move.w [Frame::TARGET,a6],[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallGem GetWindowItem
    addq.l #4,a7
    movea.l d0,a5
    btst #4,[FolderItem::ATTRIBUTES + 1,a5] ; <FOLDER_ATTRIBUTE>
    beq OnFile
    move.l a4,[a7]
    move.l a5,-[a7]
    addi.l #FolderItem::NAME,[a7]
    CallGem EnterFolder
    addq.l #4,a7
    bra.w CopyHere

    ; Onto a program: the path of the item from the other window, or from the desktop, is the command line, with its
    ; length in front.
    OnFile:
    tst.l [Frame::FROM,a6]
    beq GiveIcon
    move.l [Frame::FROM,a6],d0
    cmp.l [Frame::WINDOW,a6],d0
    beq GivePath
    movea.l [Frame::FROM,a6],a0
    movea.l [DesktopWindow::ITEM_PATH,a0],a4
    GivePath:
    move.w [Frame::ITEM,a6],[a7]
    move.l [Frame::FROM,a6],-[a7]
    CallGem GetWindowItem
    addq.l #4,a7
    movea.l d0,a5
    move.l a4,[a7]
    addq.l #1,[a7]
    movea.l [Frame::FROM,a6],a0
    move.l [DesktopWindow::PATH,a0],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a4,[a7]
    addq.l #1,[a7]
    move.l a5,-[a7]
    addi.l #FolderItem::NAME,[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    move.l a4,[a7]
    addq.l #1,[a7]
    CallGem MeasureText
    move.b d0,[a4]
    move.l a4,[a7]
    move.w [Frame::TARGET,a6],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallGem OpenIconFile
    addq.l #6,a7
    bra GivenAway
    GiveIcon:
    move.l #PathRoom,[a7]
    movea.l [DesktopIcons],a0
    move.w [Frame::ITEM,a6],d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],-[a7]
    CallGem MakeCommand
    addq.l #4,a7
    tst.w d0
    beq GivenAway
    move.l #PathRoom,[a7]
    move.w [Frame::TARGET,a6],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallGem OpenIconFile
    addq.l #6,a7
    GivenAway:
    bra Return
    CopyHere:
    move.l a4,[a7]
    move.l #AllFilesPattern,-[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    move.w #FileOperation::COPY,[a7]
    move.l a4,-[a7]
    CallNear HandleSelection
    addq.l #4,a7
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Puts a new icon on the desktop.
;; In: a7 = the stack, with the return address, the drive's letter, or 0; the shape of the icon; its kind; and the
;;   address of its label. The first three are words
;; Out: d0 = its number, or -1 when there is no room
.proc AddIcon
    .enum Frame
        LOCALS = -4
        TREE = -4
        LETTER = 8
        SHAPE = $A
        KIND = $C
        LABEL = $E
    .endenum
    ; D7: the icon. A5: the address of the <DesktopIcon>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]

    ; Is there a free one?
    CallGem TakeFreeIcon
    move.w d0,d7
    cmp.w #-1,d7
    beq Answer

    ; Give its object the shape, the letter and the label.
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    movea.l d0,a5
    adda.l [DesktopIcons],a5
    move.l [DesktopTreeAddress],[Frame::TREE,a6]
    movea.l [Frame::TREE,a6],a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    move.l [ScreenObject::DETAILS,a0,d1.l],[a7]
    move.w [Frame::SHAPE,a6],-[a7]
    CallGem GetIconShape
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem CopyIconShape
    addq.l #4,a7
    move.w [Frame::KIND,a6],[a5]
    move.w [Frame::LETTER,a6],d0
    ext.w d0
    move.b d0,[DesktopIcon::ICON + IconDetails::LETTER + 1,a5]
    move.w [Frame::SHAPE,a6],[DesktopIcon::SHAPE,a5]
    movea.l [Frame::TREE,a6],a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    movea.l [ScreenObject::DETAILS,a0,d1.l],a0
    move.l [IconDetails::LABEL,a0],[a7]
    move.l [Frame::LABEL,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    Answer:
    move.w d7,d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc
