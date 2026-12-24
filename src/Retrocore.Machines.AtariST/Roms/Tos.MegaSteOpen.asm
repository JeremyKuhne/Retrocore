; retrocore: style=strict
;; TOS 2.05 AND 2.06: HOW THE DESKTOP OPENS AND DESCRIBES THINGS
;;
;; What a window shows, the dialogs about files, folders and drives, and how icons, folders and programs are opened.
;; Tos.asm describes the system as a whole.

;; Reads the folder that a window shows, and sets the window's title, its sliders and what it shows.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and four words: the icon or the item
;;   that it opens from, or 0; 1 to open the window on the screen; 1 to set both sliders to their start; and 1 to have
;;   the window drawn
;; Out: d0 = 1, or 0 when the folder can't be shown
.proc FillWindow
    .enum Frame
        LOCALS = -$E
        PATH = -$E
        ANSWER = -$A
        HANDLE = -2
        WINDOW = 8
        ICON = $C
        OPENS = $E
        RESETS_SLIDERS = $10
        DRAWS = $12
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w #1,[a7]
    CallGem ShowBusy

    ; Read the folder.
    clr.w [Frame::ANSWER,a6]
    move.l [DesktopWindow::PATH,a5],[a7]
    CallGem IsPathAllowed
    tst.w d0
    beq.w TestIfDrawn
    move.l [DesktopWindow::PATH,a5],[Frame::PATH,a6]
    move.w [DesktopWindow::HANDLE,a5],[Frame::HANDLE,a6]
    move.w #HIDDEN_AND_FOLDERS,[a7]
    move.l a5,-[a7]
    CallGem ReadFolder
    addq.l #4,a7
    tst.w d0
    beq.w TestIfDrawn

    ; Put the sliders to the start.
    tst.w [Frame::RESETS_SLIDERS,a6]
    beq ShowTexts
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #WindowField::SLIDER_X,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #WindowField::SLIDER_Y,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    clr.w [DesktopWindow::COLUMN,a5]
    clr.w [DesktopWindow::ROW,a5]
    movea.l [DesktopWindow::TREE,a5],a0
    move.w [DesktopWindow::INSIDE + Rectangle::WIDTH,a5],[ScreenObject::WIDTH,a0]
    ShowTexts:
    move.l a5,[a7]
    CallNear SetWindowTitle
    move.l a5,[a7]
    CallGem SetInfoLine

    ; Open the window, and lay out its content for its size.
    tst.w [Frame::OPENS,a6]
    beq ShowSliders
    clr.w [a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    move.w [Frame::ICON,a6],-[a7]
    move.l a5,-[a7]
    CallNear DrawOpening
    adda.l #10,a7
    move.w [Frame::ICON,a6],[DesktopWindow::ICON,a5]
    move.w [Frame::HANDLE,a6],[a7]
    CallGem ShowNewWindow
    move.l a5,[a7]
    CallGem LayOutWindow
    ShowSliders:
    move.l a5,[a7]
    CallGem SetSliders
    move.w #1,[Frame::ANSWER,a6]
    TestIfDrawn:
    tst.w [Frame::ANSWER,a6]
    beq EndBusy
    tst.w [Frame::DRAWS,a6]
    beq EndBusy
    clr.w [a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    move.w [Frame::ANSWER,a6],d0
    ReturnGem SAVED_A5
.endproc

;; Does the menu's Show Information: for the selected items, or without any for the drive of the window on top.
.proc ShowInformation
    link a6,#0
    movem.l d7/a5,-[a7]
    tst.w [HasSelection]
    beq TestDrive
    bsr ShowItemInformation
    bra Return

    ; The drive that the window on top shows.
    TestDrive:
    CallGem GetTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq Return
    move.l [DesktopWindow::ITEM_PATH,a5],[a7]
    move.l #DrivePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [DesktopWindow::ITEM_PATH,a5],a0
    movea.l [DesktopWindow::PATH,a5],a1
    move.b [a1],[a0]
    move.l [DesktopWindow::ITEM_PATH,a5],[a7]
    CallNear ShowDriveInformation
    Return:
    ReturnGem SAVED_A5
.endproc

;; Shows the information dialog for each selected item in turn, and renames a file or folder and changes its attribute
;; when the user asks for that. At the end, what shows a changed drive is drawn again.
.proc ShowItemInformation
    .enum Frame
        LOCALS = -$7C
        KEPT_PATH_FIELD = -$7C
        PATH = -$78
        FIRST_LETTER = -$74
        LENGTH = -$72
        OLD_PATH = -$70
        NEW_PATH = -$6C
        NEW_NAME = -$58
        TEXT = -$4A
        BYTES = -$36
        FILES = -$32
        FOLDERS = -$2E
        KIND = -$2A
        IS_SHOWN = -$28
        COUNT = -$26
        HAS_CHANGED = -$24
        GOES_ON = -$22
        ITEMS = -$20
        ITEM = -$1C
    .endenum
    ; D7: the place of the item. D6: a text's number, or the new attributes. D5: the button. A4: the dialog's tree. A5:
    ; the address of the <FolderItem>.
    link a6,#Frame::LOCALS

    ; Nothing has changed yet, on any drive.
    movem.l d4-d7/a4-a5,-[a7]
    clr.w [Frame::HAS_CHANGED,a6]
    move.w #1,[Frame::GOES_ON,a6]
    clr.w [Frame::IS_SHOWN,a6]
    clr.w [IconPathsChanged]
    move.w #DesktopTree::FILE,[a7]
    CallGem GetTree
    movea.l d0,a4
    move.l #ChangedDrives,[a7]
    clr.w -[a7]
    move.w #DRIVE_LETTERS,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    tst.w [SelectionIsInWindow]
    bne ForWindow
    movea.l [DesktopTreeAddress],a0
    move.w [ScreenObject::LAST,a0],[Frame::COUNT,a6]
    moveq #1,d7
    bra Begin
    ForWindow:
    movea.l [SelectedWindow],a0
    move.l [DesktopWindow::ITEMS,a0],[Frame::ITEMS,a6]
    movea.l [SelectedWindow],a0
    move.w [DesktopWindow::ITEM_COUNT,a0],[Frame::COUNT,a6]
    clr.w d7
    Begin:
    bra.w TestIfMore
    NextOne:
    tst.w [SelectionIsInWindow]
    bne.w FindSelectedItem
    FindSelectedIcon:
    bra TestIfAllIcons
    TestIcon:
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopTreeAddress],d0
    movea.l d0,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    bne DescribeIcon
    addq.w #1,d7
    TestIfAllIcons:
    cmp.w [Frame::COUNT,a6],d7
    ble TestIcon
    bra.w HideIt

    ; What does the icon stand for?
    DescribeIcon:
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.w [a0],[Frame::KIND,a6]
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.l [DesktopIcon::PATH,a0],[Frame::PATH,a6]
    moveq #DesktopText::IS_PRINTER,d6
    move.w [Frame::KIND,a6],d0
    bra ChooseKind
    OnTrash:
    moveq #DesktopText::TRASH,d6
    ShowKind:
    move.w d6,[a7]
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    move.l d0,-[a7]
    addi.l #DesktopIcon::LABEL,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    addq.w #1,d7
    bra FindSelectedIcon
    OnDrive:
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.l #DrivePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [DesktopTreeAddress],a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    movea.l [ScreenObject::DETAILS,a0,d1.l],a0
    move.b [IconDetails::LETTER + 1,a0],[Frame::TEXT,a6]
    addq.w #1,d7
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    CallNear ShowDriveInformation
    tst.w d0
    bne.w FindSelectedIcon
    bra.w HideIt
    bra OnFile
    ChooseKind:
    cmp.w #DesktopKind::DRIVE,d0
    beq OnDrive
    cmp.w #DesktopKind::TRASH,d0
    beq OnTrash
    cmp.w #DesktopKind::PRINTER,d0
    beq ShowKind

    ; A file or a folder, but not on the cartridge.
    OnFile:
    addq.w #1,d7
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne LookForIt
    move.w #DesktopText::NO_CARTRIDGE_INFO,[a7]
    CallGem ShowPlainAlert
    bra.w FindSelectedIcon
    LookForIt:
    cmpi.w #DesktopKind::FILE,[Frame::KIND,a6]
    bne TakeFound
    move.w #READABLE_FILES,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem LookForFile
    addq.l #4,a7
    tst.w d0
    beq TakeFound
    move.w #DesktopText::NOT_FOUND,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    bra.w FindSelectedIcon
    TakeFound:
    movea.l #FoundItem,a1
    movea.l a6,a0
    adda.l #Frame::ITEM,a0
    moveq #FolderItem::SIZE / 2 - 1,d0
    CopyFoundWord:
    move.w [a1]+,[a0]+
    dbf d0,CopyFoundWord
    bra.w MakeRoom
    FindSelectedItem:
    bra TestIfAllItems
    TestItem:
    move.w d7,d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    movea.l d0,a0
    btst #0,[FolderItem::STATE + 1,a0] ; <ObjectState::SELECTED>
    bne DescribeFound
    addq.w #1,d7
    TestIfAllItems:
    cmp.w [Frame::COUNT,a6],d7
    blt TestItem
    bra.w HideIt

    ; Copy the item's record, and get its path.
    DescribeFound:
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    add.l [Frame::ITEMS,a6],d1
    movea.l a6,a0
    adda.l #Frame::ITEM,a0
    movea.l d1,a1
    moveq #FolderItem::SIZE / 2 - 1,d0
    CopyItemWord:
    move.w [a1]+,[a0]+
    dbf d0,CopyItemWord
    move.w d7,d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    move.l d0,[a7]
    addi.l #FolderItem::NAME,[a7]
    move.l [SelectedWindow],-[a7]
    CallGem GetItemPath
    addq.l #4,a7
    move.l d0,[Frame::PATH,a6]
    addq.w #1,d7
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne MakeRoom
    move.w #DesktopText::NO_CARTRIDGE_INFO,[a7]
    CallGem ShowPlainAlert
    bra.w FindSelectedIcon

    ; Get memory for its path and for the new one.
    MakeRoom:
    lea [Frame::ITEM,a6],a5
    move.l [Frame::PATH,a6],[a7]
    CallGem MeasureText
    add.w #$14,d0
    move.w d0,[Frame::LENGTH,a6]
    clr.l d0
    move.w [Frame::LENGTH,a6],d0
    move.l d0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::NEW_PATH,a6]
    clr.l d0
    move.w [Frame::LENGTH,a6],d0
    move.l d0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::OLD_PATH,a6]
    tst.l [Frame::NEW_PATH,a6]
    beq NoMemoryLeft
    tst.l [Frame::OLD_PATH,a6]
    bne KeepOldPath
    NoMemoryLeft:
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    bra.w HideIt
    KeepOldPath:
    move.l [Frame::OLD_PATH,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    tst.w [SelectionIsInWindow]
    bne TestIfFolder
    cmpi.w #DesktopKind::FOLDER,[Frame::KIND,a6]
    bne TestIfFolder

    ; A folder's icon has the path of what is in the folder: take the folder's own, and look for it.
    move.l [Frame::OLD_PATH,a6],[a7]
    CallGem FindLastSlash
    movea.l d0,a0
    clr.b [a0]
    move.w #READABLE_FILES,[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallGem LookForFile
    addq.l #4,a7
    tst.w d0
    beq TakeFolder
    move.w #DesktopText::NOT_FOUND,[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    moveq #FileDialog::OK,d5
    bra.w EndPaths
    TakeFolder:
    movea.l #FoundItem,a1
    movea.l a5,a0
    moveq #FolderItem::SIZE / 2 - 1,d0
    CopyFolderWord:
    move.w [a1]+,[a0]+
    dbf d0,CopyFolderWord
    TestIfFolder:
    move.l [Frame::NEW_PATH,a6],[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; Count what is in a folder.
    btst #4,[FolderItem::ATTRIBUTES + 1,a5] ; <FOLDER_ATTRIBUTE>
    beq.w ShowAsFile
    move.l [Frame::NEW_PATH,a6],[a7]
    move.l #FolderFiles,-[a7]
    CallGem AppendText
    addq.l #4,a7
    clr.w [a7]
    move.w #2,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::BYTES,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FILES,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS,[a7]
    move.w #FileOperation::COUNT,-[a7]
    move.l [Frame::NEW_PATH,a6],-[a7]
    move.l [Frame::NEW_PATH,a6],-[a7]
    CallGem HandleFiles
    adda.l #24,a7
    tst.w d0
    beq CountingEnded
    move.l [Frame::FOLDERS,a6],[a7]
    move.w #FileDialog::FOLDERS,-[a7]
    move.l a4,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    move.l [Frame::FILES,a6],[a7]
    move.w #FileDialog::FILES,-[a7]
    move.l a4,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    move.l [Frame::BYTES,a6],[a7]
    move.w #FileDialog::BYTES,-[a7]
    move.l a4,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    bra ShowAsFolder
    CountingEnded:
    bra.w HideIt
    ShowAsFolder:
    move.l [Frame::NEW_PATH,a6],[a7]
    CallGem FindLastSlash
    movea.l d0,a0
    clr.b [a0]
    movea.l [FileDialog::TITLE * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a0
    move.l #FolderInfoText,[a0]
    bra ShowTimes

    ; A file has no numbers of files and folders.
    ShowAsFile:
    movea.l [FileDialog::FOLDERS * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a0
    movea.l [a0],a0
    clr.b [a0]
    movea.l [FileDialog::FILES * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a0
    movea.l [a0],a0
    clr.b [a0]
    move.l [FolderItem::BYTES,a5],[a7]
    move.w #FileDialog::BYTES,-[a7]
    move.l a4,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    movea.l [FileDialog::TITLE * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a0
    move.l #FileInfoText,[a0]

    ; The time and the date.
    ShowTimes:
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.w [FolderItem::TIME,a5],-[a7]
    CallGem PutTime
    addq.l #2,a7
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.w #FileDialog::TIME,-[a7]
    move.l a4,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.w [FolderItem::DATE,a5],-[a7]
    CallGem PutDate
    addq.l #2,a7
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.w #FileDialog::DATE,-[a7]
    move.l a4,-[a7]
    CallGem SetDialogText
    addq.l #6,a7

    ; The dialog shows the path in this text instead of its own.
    movea.l [FileDialog::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a0
    move.l [a0],[Frame::KEPT_PATH_FIELD,a6]
    move.l [Frame::KEPT_PATH_FIELD,a6],[a7]
    CallGem MeasureText
    move.w d0,[Frame::LENGTH,a6]

    ; The buttons for the attribute: a folder has none.
    ShowDetails:
    btst #4,[FolderItem::ATTRIBUTES + 1,a5] ; <FOLDER_ATTRIBUTE>
    bne NoAttribute
    btst #0,[FolderItem::ATTRIBUTES + 1,a5]
    beq CanWrite
    moveq #1,d0
    bra MarkReadOnly
    CanWrite:
    clr.w d0
    MarkReadOnly:
    move.w d0,[FileDialog::READ_ONLY * ScreenObject::SIZE + ScreenObject::STATE,a4]
    btst #0,[FolderItem::ATTRIBUTES + 1,a5]
    beq MarkWritable
    clr.w d0
    bra MarkOther
    MarkWritable:
    moveq #1,d0
    MarkOther:
    move.w d0,[FileDialog::READ_WRITE * ScreenObject::SIZE + ScreenObject::STATE,a4]
    bra ShowName
    NoAttribute:
    move.w #ObjectState::DISABLED,[FileDialog::READ_ONLY * ScreenObject::SIZE + ScreenObject::STATE,a4]
    move.w #ObjectState::DISABLED,[FileDialog::READ_WRITE * ScreenObject::SIZE + ScreenObject::STATE,a4]
    ShowName:
    move.l a5,[a7]
    addi.l #FolderItem::NAME,[a7]
    move.w #FileDialog::NAME,-[a7]
    move.l a4,-[a7]
    CallGem SetNameField
    addq.l #6,a7
    movea.l [FileDialog::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a0
    move.l [Frame::OLD_PATH,a6],[a0]
    clr.w [Frame::FIRST_LETTER,a6]
    move.w #DesktopTree::FILE,[a7]
    CallGem ShowDialog
    move.w #1,[Frame::IS_SHOWN,a6]
    Ask:
    clr.w [a7]
    move.l a4,-[a7]
    CallGem AskInDialog
    addq.l #4,a7
    move.w d0,d5
    cmp.w #FileDialog::RIGHT,d5
    bne TestLeft

    ; The arrow to the right moves the path by one letter, as long as there is more of it.
    addq.w #1,[Frame::FIRST_LETTER,a6]
    move.l [Frame::OLD_PATH,a6],d0
    clr.l d1
    move.w [Frame::FIRST_LETTER,a6],d1
    add.l d1,d0
    move.l d0,[a7]
    CallGem MeasureText
    cmp.w [Frame::LENGTH,a6],d0
    bcc CanMove
    subq.w #1,[Frame::FIRST_LETTER,a6]
    bra Ask
    bra TestLeft
    CanMove:
    bra MovePath
    TestLeft:
    cmp.w #FileDialog::LEFT,d5
    bne EndDialog
    tst.w [Frame::FIRST_LETTER,a6]
    bls AskMore
    subq.w #1,[Frame::FIRST_LETTER,a6]
    MovePath:
    move.l [Frame::OLD_PATH,a6],d0
    clr.l d1
    move.w [Frame::FIRST_LETTER,a6],d1
    add.l d1,d0
    movea.l [FileDialog::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a1
    move.l d0,[a1]
    move.w #FileDialog::PATH,[a7]
    move.l a4,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    AskMore:
    bra Ask

    ; Give the dialog its own text back.
    EndDialog:
    move.w #1,[a7]
    CallGem ShowBusy
    movea.l [FileDialog::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a0
    move.l [Frame::KEPT_PATH_FIELD,a6],[a0]
    cmp.w #FileDialog::OK,d5
    bne.w ItemDone

    ; Take the new name.
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.w #FileDialog::NAME,-[a7]
    move.l a4,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NEW_NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::TEXT,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    move.l [Frame::NEW_PATH,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_NAME,[a7]
    CallGem SetNameInPath
    addq.l #4,a7

    ; Has the attribute been changed?
    btst #4,[FolderItem::ATTRIBUTES + 1,a5] ; <FOLDER_ATTRIBUTE>
    bne TestName
    btst #0,[FileDialog::READ_ONLY * ScreenObject::SIZE + ScreenObject::STATE + 1,a4]
    beq TestWritable
    btst #0,[FolderItem::ATTRIBUTES + 1,a5]
    bne TestName
    ori.w #READ_ONLY_ATTRIBUTE,[a5]
    move.w [a5],d6
    bra ChangeAttribute
    TestWritable:
    btst #0,[FolderItem::ATTRIBUTES + 1,a5]
    beq SameAttribute
    andi.w #~READ_ONLY_ATTRIBUTE & $FFFF,[a5]
    move.w [a5],d6
    bra ChangeAttribute
    SameAttribute:
    bra TestName

    ; Give the file its new attributes, and note the drive.
    ChangeAttribute:
    move.w d6,[a7]
    move.w #1,-[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    move.w #GEMDOS_FATTRIB,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    move.w d6,[a5]
    move.w #1,[Frame::HAS_CHANGED,a6]
    movea.l [Frame::OLD_PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    ext.l d0
    add.l #ChangedDrives,d0
    movea.l d0,a0
    move.b #1,[-'A',a0]

    ; Has the name been changed?
    TestName:
    move.l a6,[a7]
    addi.l #Frame::NEW_NAME,[a7]
    move.l a5,-[a7]
    addi.l #FolderItem::NAME,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne ItemDone

    ; Rename it, and in the icons and programs too.
    move.l [Frame::NEW_PATH,a6],[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    clr.w -[a7]
    move.w #GEMDOS_FRENAME,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    tst.l d0
    beq Renamed
    move.w #DesktopText::RENAME_FAILED,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    beq.w ShowDetails
    bra ItemDone
    Renamed:
    move.l [Frame::NEW_PATH,a6],[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallNear RenameIcons
    addq.l #4,a7
    move.w #1,[Frame::HAS_CHANGED,a6]
    movea.l [Frame::OLD_PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    ext.l d0
    add.l #ChangedDrives,d0
    movea.l d0,a0
    move.b #1,[-'A',a0]
    ItemDone:
    clr.w [a7]
    CallGem ShowBusy
    EndPaths:
    move.l [Frame::NEW_PATH,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [Frame::OLD_PATH,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    cmp.w #FileDialog::CANCEL,d5
    beq HideIt
    TestIfMore:
    tst.w [Frame::GOES_ON,a6]
    bne.w NextOne
    HideIt:
    tst.w [Frame::IS_SHOWN,a6]
    beq Renew
    move.w #DesktopTree::FILE,[a7]
    CallGem HideDialog

    ; Draw the windows of what has changed again.
    Renew:
    tst.w [Frame::HAS_CHANGED,a6]
    beq Return
    cmpi.w #1,[SelectionIsInWindow]
    bne AfterIcons
    move.w #1,[a7]
    movea.l [SelectedWindow],a0
    move.l [DesktopWindow::PATH,a0],-[a7]
    CallGem RenewPathWindows
    addq.l #4,a7
    bra KeepPaths
    AfterIcons:
    clr.w d6
    bra TestIfAllDrives
    TestDriveChanged:
    movea.l #ChangedDrives,a0
    tst.b [0,a0,d6.w]
    beq NextDrive
    move.w d6,d0
    add.w #'A',d0
    move.b d0,[Frame::TEXT,a6]
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::TEXT,[a7]
    CallGem RenewPathWindows
    addq.l #4,a7
    NextDrive:
    addq.w #1,d6
    TestIfAllDrives:
    cmp.w #DRIVE_LETTERS,d6
    blt TestDriveChanged
    KeepPaths:
    tst.w [IconPathsChanged]
    beq Return
    CallGem CollectPaths
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Shows the information dialog for a drive: its label, what is on it and how much is free.
;; In: a7 = the stack, with the return address, the path's address, which starts with the drive's letter. The rest of it
;;   can be changed
;; Out: d0 = 0 when the user has pressed Cancel, and otherwise 1
.proc ShowDriveInformation
    .enum Frame
        LOCALS = -$2A
        SPACE = -$2A
        FREE = -$26
        BYTES_PER_SECTOR = -$22
        SECTORS_PER_CLUSTER = -$1E
        TEXT = -$1A
        BYTES = -$C
        FILES = -8
        FOLDERS = -4
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS

    ; Only the drive's letter is wanted, and not the cartridge's.
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a0
    clr.b [1,a0]
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne TestLetter
    move.w #DesktopText::NO_CARTRIDGE_INFO,[a7]
    CallGem ShowPlainAlert
    moveq #1,d0
    bra.w Return
    TestLetter:
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    CallNear IsDriveAllowed
    tst.w d0
    bne Count
    moveq #1,d0
    bra.w Return

    ; Count what is on it.
    Count:
    move.w #DesktopTree::DISK,[a7]
    CallGem GetTree
    movea.l d0,a5
    move.l [Frame::PATH,a6],[a7]
    move.w #DiskDialog::DRIVE,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    movea.l [Frame::PATH,a6],a0
    move.b #':',[1,a0]
    clr.l d0
    move.l d0,[Frame::BYTES,a6]
    move.l d0,[Frame::FILES,a6]
    move.l d0,[Frame::FOLDERS,a6]
    clr.w [a7]
    move.w #2,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::BYTES,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.w #FileOperation::COUNT,-[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem HandleFiles
    adda.l #24,a7
    tst.w d0
    beq.w Answer
    move.l [Frame::FOLDERS,a6],[a7]
    move.w #DiskDialog::FOLDERS,-[a7]
    move.l a5,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    move.l [Frame::FILES,a6],[a7]
    move.w #DiskDialog::FILES,-[a7]
    move.l a5,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    move.l [Frame::BYTES,a6],[a7]
    move.w #DiskDialog::USED,-[a7]
    move.l a5,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7

    ; Its free space is the free clusters, times the sectors of one, times the bytes of one.
    move.w #1,[a7]
    CallGem ShowBusy
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    addi.w #1 - 'A' & $FFFF,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SPACE,[a7]
    move.w #GEMDOS_DFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.l [Frame::SECTORS_PER_CLUSTER,a6],-[a7]
    move.l [Frame::BYTES_PER_SECTOR,a6],-[a7]
    move.l [Frame::SPACE,a6],-[a7]
    CallGem MultiplyNumbers
    addq.l #8,a7
    move.l d0,-[a7]
    CallGem MultiplyNumbers
    addq.l #8,a7
    move.l d0,[Frame::FREE,a6]
    move.l [Frame::FREE,a6],[a7]
    move.w #DiskDialog::FREE,-[a7]
    move.l a5,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7

    ; Its label is an entry of the root.
    move.l #DesktopSearch,[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w #DISK_NAME_ATTRIBUTE,[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    tst.w d0
    beq HasLabel
    clr.b [Frame::TEXT,a6]
    bra ShowLabel
    HasLabel:
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.l #DesktopSearch + FileMatch::NAME,-[a7]
    CallGem SplitFileName
    addq.l #4,a7
    ShowLabel:
    move.l a6,[a7]
    addi.l #Frame::TEXT,[a7]
    move.w #DiskDialog::LABEL,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    clr.w [a7]
    CallGem ShowBusy
    clr.w [a7]
    move.w #DesktopTree::DISK,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    cmp.w #DiskDialog::CANCEL,d0
    bne Answer
    clr.w d0
    bra Return
    Answer:
    moveq #1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Makes a window show the folder one level up. From the top level on, the window is closed.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc CloseFolder
    .enum Frame
        LOCALS = -$14
        NAME = -$14
        UNSET = -6
        WINDOW = 8
    .endenum
    link a6,#Frame::LOCALS

    ; Keep the folder's name, and leave it.
    movem.l d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem CopyFolderName
    addq.l #4,a7
    move.l [DesktopWindow::PATH,a5],[a7]
    CallGem LeaveFolder
    tst.w d0
    beq AtTop
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallNear DrawOpening
    adda.l #10,a7
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w [Frame::UNSET,a6],-[a7]
    move.l a5,-[a7]
    CallNear FillWindow
    adda.l #10,a7
    tst.w d0
    bne FolderClosed

    ; It failed: go back into the folder.
    move.l [DesktopWindow::PATH,a5],[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem EnterFolder
    addq.l #4,a7
    FolderClosed:
    bra Return
    AtTop:
    bsr CloseTopWindow
    Return:
    ReturnGem SAVED_A5
.endproc

;; Closes the window on top.
.proc CloseTopWindow
    link a6,#0
    movem.l d7/a5,-[a7]
    CallGem GetTopWindowAgain
    movea.l d0,a5
    move.l a5,d0
    beq Return
    clr.w [a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w [DesktopWindow::ICON,a5],-[a7]
    move.l a5,-[a7]
    CallNear DrawOpening
    adda.l #10,a7
    move.w #1,[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem DiscardWindow
    addq.l #2,a7
    Return:
    ReturnGem SAVED_A5
.endproc

;; Opens something: a window for a drive or a folder, or a program or a document. An icon whose file isn't there any
;; more can be removed or given another file.
;; In: a7 = the stack, with the return address, the place of the icon on the desktop or of the item in the window, and 0
;;   for the desktop or 1 for a window, two words, and the address of the <DesktopWindow>, or 0
.proc OpenItem
    .enum Frame
        LOCALS = -$12
        ANSWER = -$12
        PATH = -$10
        PLACE = 8
        IS_IN_WINDOW = $A
        WINDOW = $C
    .endenum
    ; D7: the place. A5: the address of the <DesktopIcon>.
    link a6,#Frame::LOCALS

    ; Is it on the desktop?
    movem.l d6-d7/a5,-[a7]
    move.w [Frame::PLACE,a6],d7
    move.w [Frame::IS_IN_WINDOW,a6],d0
    bra.w ChoosePlace

    ; What does the icon stand for?
    OnDesktop:
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    movea.l d0,a5
    adda.l [DesktopIcons],a5
    move.w [a5],d0
    bra.w ChooseKind
    OnFile:
    move.w #READABLE_FILES,[a7]
    move.l [DesktopIcon::PATH,a5],-[a7]
    CallGem LookForFile
    addq.l #4,a7
    tst.w d0
    beq StartIt
    move.w #DesktopText::LOCATE,[a7]
    move.l [DesktopIcon::PATH,a5],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    bra TestRemove
    bra FileDone
    StartIt:
    move.l #NoLabel,[a7]
    move.w d7,-[a7]
    clr.l -[a7]
    CallNear OpenIconFile
    addq.l #6,a7
    FileDone:
    bra.w Deselect
    OnFolder:
    move.w #READABLE_FILES,[a7]
    move.l [DesktopIcon::PATH,a5],-[a7]
    CallGem LookForFile
    addq.l #4,a7
    tst.w d0
    beq.w OpenFolder
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    move.l [DesktopIcon::PATH,a5],-[a7]
    CallGem CopyFolderName
    addq.l #4,a7
    move.w #DesktopText::LOCATE,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]

    ; The user wants the icon removed: hide it.
    TestRemove:
    cmpi.w #1,[Frame::ANSWER,a6]
    bne TestLocate
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopTreeAddress],d0
    movea.l d0,a0
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    CallGem CollectPaths
    clr.w [a7]
    move.l #DesktopSpace,-[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7

    ; The user wants to give it another path.
    TestLocate:
    cmpi.w #2,[Frame::ANSWER,a6]
    bne LocateDone
    cmpi.w #DesktopKind::FILE,[a5]
    bne ForFolder
    move.w #1,[a7]
    bra Locate
    ForFolder:
    clr.w [a7]
    Locate:
    move.l a5,-[a7]
    addi.l #DesktopIcon::PATH,[a7]
    move.w d7,-[a7]
    CallNear LocateItem
    addq.l #6,a7
    LocateDone:
    bra FolderDone
    OpenFolder:
    move.w #1,[a7]
    move.l [DesktopIcon::PATH,a5],-[a7]
    move.w d7,-[a7]
    CallNear OpenWindowFor
    addq.l #6,a7
    FolderDone:
    bra Deselect
    OnDrive:
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    move.l #DrivePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.b [DesktopIcon::ICON + IconDetails::LETTER + 1,a5],[Frame::PATH,a6]
    move.w #1,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    move.w d7,-[a7]
    CallNear OpenWindowFor
    addq.l #6,a7
    bra Deselect
    NothingToOpen:
    cmpi.w #DesktopKind::PRINTER,[a5]
    bne IsTrash
    move.w #DesktopText::IS_PRINTER,[a7]
    bra ShowIt
    IsTrash:
    move.w #DesktopText::TRASH,[a7]
    ShowIt:
    move.l a5,-[a7]
    addi.l #DesktopIcon::LABEL,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    bra Deselect
    NothingDone:
    bra Return
    bra Deselect
    ChooseKind:
    subq.w #DesktopKind::DRIVE,d0
    cmp.w #DesktopKind::FOLDER - DesktopKind::DRIVE,d0
    bhi NothingDone
    asl.w #2,d0
    movea.w d0,a0
    adda.l #OpenRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; Show the icon without the selection.
    Deselect:
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopTreeAddress],d0
    movea.l d0,a0
    clr.w [ScreenObject::STATE,a0]
    move.w d7,[a7]
    move.l #DesktopSpace,-[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    bra Return
    InWindow:
    move.l #NoLabel,[a7]
    move.w d7,-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    bsr OpenIconFile
    addq.l #6,a7
    bra Return
    bra Return
    ChoosePlace:
    tst.w d0
    beq.w OnDesktop
    cmp.w #1,d0
    beq InWindow
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Opens a file or a folder. A folder opens in the same window, or with the Alternate key in a new one. A file is
;; started, shown or printed.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, or 0 for an icon of the desktop; the
;;   item's place, a word; and the address of the command line that the program gets, with its length in front
.proc OpenIconFile
    .enum Frame
        LOCALS = -$14
        KEYS = -6
        UNUSED = -4
        WINDOW = 8
        PLACE = $C
        COMMAND = $E
    .endenum
    link a6,#Frame::LOCALS

    ; An icon has the path of its file.
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.l a5,d0
    bne OpenWindowItem
    move.l [Frame::COMMAND,a6],[a7]
    move.w [Frame::PLACE,a6],-[a7]
    move.l a5,-[a7]
    movea.l [DesktopIcons],a0
    move.w [Frame::PLACE,a6],d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],-[a7]
    CallGem StartFile
    adda.l #10,a7
    bra.w Return
    OpenWindowItem:
    move.w [Frame::PLACE,a6],[a7]
    move.l a5,-[a7]
    CallGem GetWindowItem
    addq.l #4,a7
    movea.l d0,a4
    btst #4,[FolderItem::ATTRIBUTES + 1,a4] ; <FOLDER_ATTRIBUTE>
    beq.w StartIt
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    cmpi.w #1 << ALTERNATE_BIT,[Frame::KEYS,a6]
    bne OpenHere

    ; With the Alternate key, the folder opens in a new window.
    move.l [DesktopPath],[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [DesktopPath],[a7]
    move.l a4,-[a7]
    addi.l #FolderItem::NAME,[a7]
    CallGem EnterFolder
    addq.l #4,a7
    clr.w [a7]
    move.l [DesktopPath],-[a7]
    clr.w -[a7]
    CallNear OpenWindowFor
    addq.l #6,a7
    bra FolderDone
    OpenHere:
    move.l [DesktopWindow::PATH,a5],[a7]
    move.l a4,-[a7]
    addi.l #FolderItem::NAME,[a7]
    CallGem EnterFolder
    addq.l #4,a7
    clr.w [a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w [Frame::PLACE,a6],-[a7]
    move.l a5,-[a7]
    CallNear DrawOpening
    adda.l #10,a7
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w [Frame::PLACE,a6],-[a7]
    move.l a5,-[a7]
    CallNear FillWindow

    ; It failed: leave the folder again.
    adda.l #10,a7
    tst.w d0
    bne FolderDone
    move.l [DesktopWindow::PATH,a5],[a7]
    CallGem LeaveFolder
    FolderDone:
    bra Return
    StartIt:
    move.l [Frame::COMMAND,a6],[a7]
    move.w [Frame::PLACE,a6],-[a7]
    move.l a5,-[a7]
    move.l a4,-[a7]
    addi.l #FolderItem::NAME,[a7]
    move.l a5,-[a7]
    CallGem GetItemPath
    addq.l #8,a7
    move.l d0,-[a7]
    CallGem StartFile
    adda.l #10,a7
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Opens a new window that shows a folder.
;; In: a7 = the stack, with the return address, the icon that the window opens from, or 0, a word; the path's address;
;;   and 1 to set both sliders to their start, a word
;; Out: d0 = 1, or 0 when it can't be shown
.proc OpenWindowFor
    .enum Frame
        LOCALS = -$A
        WINDOW = -6
        HANDLE = -2
        ICON = 8
        PATH = $A
        RESETS_SLIDERS = $E
    .endenum
    link a6,#Frame::LOCALS

    ; Drive `c` is the cartridge.
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne TestDrive
    CallGem FindCartridgePrograms
    tst.w d0
    bne HasPrograms
    move.w #DesktopText::NO_CARTRIDGE,[a7]
    CallGem ShowPlainAlert
    clr.w d0
    bra.w Return
    HasPrograms:
    bra TestPath
    TestDrive:
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    CallNear IsDriveAllowed
    tst.w d0
    bne TestPath
    clr.w d0
    bra.w Return
    TestPath:
    move.l [Frame::PATH,a6],[a7]
    CallGem IsPathAllowed
    tst.w d0
    beq.w Answer

    ; Make a window, and read the folder for it.
    CallGem MakeWindow
    move.w d0,[Frame::HANDLE,a6]
    cmp.w #-1,d0
    bne FillIt
    move.w #DesktopText::NO_MORE_WINDOWS,[a7]
    CallGem ShowPlainAlert
    bra Answer
    FillIt:
    move.w [Frame::HANDLE,a6],[a7]
    CallGem FindWindow
    move.l d0,[Frame::WINDOW,a6]
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::PATH,a0],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w [a7]
    move.w [Frame::RESETS_SLIDERS,a6],-[a7]
    move.w #1,-[a7]
    move.w [Frame::ICON,a6],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallNear FillWindow
    adda.l #10,a7
    tst.w d0
    beq Discard
    moveq #1,d0
    bra Return
    bra Answer
    Discard:
    clr.w [a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem DiscardWindow
    addq.l #2,a7
    Answer:
    clr.w d0
    Return:
    ReturnGem 0
.endproc

;; Draws a box that grows from an icon to a window, or shrinks the other way.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and four words: the icon or item, or
;;   0 for none; 1 when it is on the desktop, or 0 when it is in the window; 1 to let the box grow, or 0 to let it
;;   shrink; and 1 when it is to reach the whole desktop, or 0 for the window's inside
.proc DrawOpening
    .enum Frame
        LOCALS = -$18
        TREE = -$14
        AREA = -$10
        PLACE = -8
        PLACE_Y = -6
        WIDTH = -4
        HEIGHT = -2
        WINDOW = 8
        ICON = $C
        IS_ON_DESKTOP = $E
        GROWS = $10
        IS_WHOLE = $12
    .endenum
    link a6,#Frame::LOCALS

    ; Which tree is the icon in?
    tst.w [Frame::IS_ON_DESKTOP,a6]
    beq InWindow
    move.l [DesktopTreeAddress],d0
    bra KeepTree
    InWindow:
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::TREE,a0],d0

    ; The large end of the box is the desktop or the window's inside.
    KeepTree:
    move.l d0,[Frame::TREE,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    tst.w [Frame::IS_WHOLE,a6]
    beq TakeInside
    move.l #DesktopSpace,-[a7]
    bra PutArea
    TakeInside:
    move.l [Frame::WINDOW,a6],-[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    PutArea:
    CallGem CopyRectangle
    addq.l #4,a7

    ; The small end is the icon. Without one, or when it is hidden, it is a point: the top left corner of the window's
    ; inside, or in TOS 2.06 on the desktop the desktop's middle.
    move.w [Frame::ICON,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    btst #7,[ScreenObject::FLAGS + 1,a0] ; <ObjectFlag::HIDDEN>
    bne FromMiddle
    tst.w [Frame::ICON,a6]
    bne FromIcon
    FromMiddle:
    .if TOS_VERSION >= $206
    tst.w [Frame::IS_ON_DESKTOP,a6]
    beq FromInside
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l #DesktopSpace,-[a7]
    CallGem FindRectangleMiddle
    addq.l #4,a7
    bra WithoutSize
    .endif
    FromInside:
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    WithoutSize:
    clr.w [Frame::WIDTH,a6]
    clr.w [Frame::HEIGHT,a6]
    bra Draw
    FromIcon:
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w [Frame::ICON,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindObjectPlaceAndYield
    adda.l #10,a7
    move.w [BoxWidth],[Frame::WIDTH,a6]
    move.w [BoxHeight],[Frame::HEIGHT,a6]
    Draw:
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],[a7]
    move.w [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.w [Frame::HEIGHT,a6],-[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::PLACE_Y,a6],-[a7]
    move.w [Frame::PLACE,a6],-[a7]
    tst.w [Frame::GROWS,a6]
    beq Shrink
    move.w #1,-[a7]
    bra DrawIt
    Shrink:
    move.w #2,-[a7]
    DrawIt:
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    ReturnGem 0
.endproc

;; Tells whether the system has a drive.
;; In: a7 = the stack, with the return address, the drive's letter, a word
;; Out: d0 = 1 when it has, or 0
.proc IsDriveThere
    .enum Frame
        LOCALS = -2
        NUMBER = -2
        DRIVE = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.w #BIOS_DRIVES,[a7]
    CallGem AskDesktopBios
    move.l d0,d7
    move.w [Frame::DRIVE,a6],d0
    add.w #-'A' & $FFFF,d0
    move.w d0,[Frame::NUMBER,a6]
    move.w [Frame::NUMBER,a6],d0
    asr.l d0,d7
    btst #0,d7
    beq Answer
    moveq #1,d0
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Tells whether the system has a drive, and shows an alert when it hasn't.
;; In: a7 = the stack, with the return address, the drive's letter, a word
;; Out: d0 = 1 when it has, or 0
.proc IsDriveAllowed
    .enum Frame
        LOCALS = -8
        TEXT = -4
        TEXT_END = -3
        DRIVE = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::DRIVE,a6],[a7]
    bsr IsDriveThere
    tst.w d0
    bne Answer
    move.w [Frame::DRIVE,a6],d0
    move.b d0,[Frame::TEXT,a6]
    clr.b [Frame::TEXT_END,a6]
    move.w #DesktopText::NO_DRIVE,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    clr.w d0
    bra Return
    Answer:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Changes what the Desktop keeps about a file or a folder when its path has changed or it has gone: icons of the
;; desktop, installed applications and keys. An icon that has lost its file is hidden.
;; In: a7 = the stack, with the return address, the address of the old path, and that of the new one, or 0 when the file
;;   has gone
.proc RenameIcons
    .enum Frame
        LOCALS = -$A
        NEW_FOLDER = -$A
        PATH_END = -6
        IS_DOCUMENT = -2
        OLD_PATH = 8
        NEW_PATH = $C
    .endenum
    ; D7: the icon. D6: its kind. A5: the new path. A4: the desktop's tree. A3: the address of the <InstalledProgram>.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::NEW_PATH,a6],a5
    movea.l [DesktopTreeAddress],a4
    moveq #1,d7
    bra.w TestIfAllIcons

    ; Is it an icon with this path? A folder's is compared without the pattern at its end.
    TestIcon:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmpi.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    beq.w NextIcon
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.w [a0],d6
    cmp.w #DesktopKind::FOLDER,d6
    bne TestFile
    movea.l [DesktopIcons],a0
    move.w d7,d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],[a7]
    CallGem FindLastSlash
    move.l d0,[Frame::PATH_END,a6]
    movea.l [Frame::PATH_END,a6],a0
    clr.b [a0]
    bra ComparePath
    TestFile:
    cmp.w #DesktopKind::FILE,d6
    bne.w RestorePath
    ComparePath:
    movea.l [DesktopIcons],a0
    move.w d7,d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq.w RestorePath
    move.l a5,d0
    beq.w HideIcon
    cmp.w #DesktopKind::FOLDER,d6
    bne RenameFileIcon

    ; Give a folder's icon the new path with the pattern.
    move.l a5,[a7]
    CallGem MeasureText
    add.w #$A,d0
    ext.l d0
    move.l d0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::NEW_FOLDER,a6]
    beq FolderDone
    move.l [Frame::NEW_FOLDER,a6],[a7]
    move.l a5,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::NEW_FOLDER,a6],[a7]
    move.l #FolderFiles,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    move.l d0,[a7]
    addi.l #DesktopIcon::PATH,[a7]
    move.l [Frame::NEW_FOLDER,a6],-[a7]
    CallGem KeepPath
    addq.l #4,a7
    move.l [Frame::NEW_FOLDER,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    FolderDone:
    bra IconRenamed
    RenameFileIcon:
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    move.l d0,[a7]
    addi.l #DesktopIcon::PATH,[a7]
    move.l a5,-[a7]
    CallGem KeepPath
    addq.l #4,a7
    IconRenamed:
    bra PathsChanged
    HideIcon:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    PathsChanged:
    move.w #1,[IconPathsChanged]
    RestorePath:
    cmp.w #DesktopKind::FOLDER,d6
    bne NextIcon
    movea.l [Frame::PATH_END,a6],a0
    move.b #BACKSLASH,[a0]
    NextIcon:
    addq.w #1,d7
    TestIfAllIcons:
    cmp.w [ScreenObject::LAST,a4],d7
    ble.w TestIcon

    ; The record of the file when it is an installed program itself, and not a document of one.
    move.l a6,[a7]
    subq.l #2,[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallGem FindProgramFor
    addq.l #4,a7
    movea.l d0,a3
    tst.w [Frame::IS_DOCUMENT,a6]
    bne RenameKeys
    move.l [Frame::OLD_PATH,a6],[a7]
    move.l [InstalledProgram::PATH,a3],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq RenameKeys
    move.l a5,d0
    beq Remove
    move.l a3,[a7]
    addq.l #InstalledProgram::PATH,[a7]
    move.l a5,-[a7]
    CallGem KeepPath
    addq.l #4,a7
    bra ProgramChanged
    Remove:
    move.l a3,[a7]
    CallGem RemoveProgram
    ProgramChanged:
    move.w #1,[IconPathsChanged]
    RenameKeys:
    move.l a5,[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallGem RenamePaths
    addq.l #4,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Has the user look for a file with the file selector, and keeps its path.
;; In: a7 = the stack, with the return address, the icon, a word, the address of the path's address, and 1 when a file
;;   has to be chosen, a word
.proc LocateItem
    .enum Frame
        LOCALS = -$16
        NAME = -$12
        BUTTON = -2
        ICON = 8
        PATH = $A
        NEEDS_FILE = $E
    .endenum
    link a6,#Frame::LOCALS

    ; Start on drive C when there is one.
    Ask:
    move.l #CommandText,[a7]
    move.l #LocatePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    CallGem ReadDrives
    and.w #DRIVE_C_BIT,d0
    beq UseFloppy
    moveq #'C',d0
    bra PutDrive
    UseFloppy:
    moveq #'A',d0
    PutDrive:
    move.b d0,[CommandText]
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l #NoLabel,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l #LocateTitle,[a7]
    move.l a6,-[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l #CommandText,-[a7]
    CallGem AskForFileName
    adda.l #12,a7
    tst.w [Frame::BUTTON,a6]
    beq Return
    tst.w [Frame::NEEDS_FILE,a6]
    beq TakePath

    ; Is a file needed? Then ask until there is one.
    tst.b [Frame::NAME,a6]
    beq AskAgain
    tst.b [CommandText]
    beq AskAgain
    move.l #CommandText,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    bra TakePath
    AskAgain:
    bra.w Ask
    TakePath:
    move.l [Frame::PATH,a6],[a7]
    move.l #CommandText,-[a7]
    CallGem KeepPath
    addq.l #4,a7
    CallGem CollectPaths
    Return:
    ReturnGem 0
.endproc
