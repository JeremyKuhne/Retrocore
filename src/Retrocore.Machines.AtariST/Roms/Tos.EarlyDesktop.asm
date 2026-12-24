; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE DESKTOP
;;
;; The start of the Desktop, its menus, and what it does with clicks, keys and messages. Tos.Desktop.asm has the later
;; versions'. Tos.asm describes the system as a whole.

;; Makes the mouse pointer the busy bee, or the arrow again.
.proc ShowBusy
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        IS_BUSY = 8
    .endenum
    link a6,#Frame::LOCALS
    clr.l [a7]
    tst.w [Frame::IS_BUSY,a6]
    beq ShowArrow
    move.w #2,-[a7]
    bra SetShape
    ShowArrow:
    clr.w -[a7]
    SetShape:
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Finds what belongs to an object on the desktop or in a window.
;; In: a7 = the stack, with the return address, the window, 0 for the desktop, the object, two words, and the addresses
;;   for the <ListedFile>, a long, and for whether it is a program, a word
;; Out: d0 = the <InstalledItem>, or 0; at the last two arguments' addresses the <ListedFile>, a long that is 0 on the
;;   desktop, and, only when a record was found for a file, a word that isn't 0 for a program's own name and is 0 for
;;   its documents
;; Uses: d1-d2, a0-a2
.proc FindItemOfObject
    .enum Frame
        LOCALS = -8
        WINDOW_RECORD = -8
        NAME = -4
        WINDOW = 8
        OBJECT = $A
        FILE = $C
        IS_PROGRAM = $10
    .endenum
    ; D7: the window. D6: the object. A5: the address for whether it is a program. A4: the <InstalledItem>. A3: the
    ; <ListedFile>.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.w [Frame::OBJECT,a6],d6
    movea.l [Frame::IS_PROGRAM,a6],a5
    suba.l a4,a4
    suba.l a3,a3

    ; The desktop's icons belong to a drive, the trash can or the cartridge.
    tst.w d7
    bne IsInWindow
    move.w d6,[a7]
    CallGem GetIconName
    move.l d0,[Frame::NAME,a6]
    move.l a5,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w d6,-[a7]
    .if TOS_VERSION < $102
    move.w #-1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | $FFFF,-[a7]
    .endif
    CallGem FindInstalledItem
    adda.l #10,a7
    movea.l d0,a4
    bra Answer

    ; In a window it is the file that has the object.
    IsInWindow:
    move.w d7,[a7]
    CallGem FindDesktopWindow
    move.l d0,[Frame::WINDOW_RECORD,a6]
    move.w d6,[a7]
    movea.l [Frame::WINDOW_RECORD,a6],a0
    movea.l [DesktopWindow::FOLDER,a0],a0
    move.l [FolderRecord::FILES,a0],-[a7]
    CallGem FindFileOfObject
    addq.l #4,a7
    movea.l d0,a3
    move.l a3,d0
    beq Answer
    lea [ListedFile::NAME,a3],a0
    move.l a0,[Frame::NAME,a6]
    move.l a5,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #-1,-[a7]
    btst #4,[ListedFile::ATTRIBUTES,a3]
    beq IsFile
    move.w #1,-[a7]
    bra HasKind
    IsFile:
    clr.w -[a7]
    HasKind:
    clr.w -[a7]
    CallGem FindInstalledItem
    adda.l #10,a7
    movea.l d0,a4
    Answer:
    movea.l [Frame::FILE,a6],a0
    move.l a3,[a0]
    move.l a4,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Makes lines of the menus ones that can be chosen, or not.
.proc EnableItems
    .enum Frame
        MENU = 8
        LIST = $C
        ENABLES = $10
    .endenum
    ; A5: the list. D6: whether they can be chosen. D7: the menu.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.l [Frame::MENU,a6],d7
    movea.l [Frame::LIST,a6],a5
    move.w [Frame::ENABLES,a6],d6
    bra TestIt
    DoEnableMenuItemAndYield:
    move.w d6,[a7]
    move.b [a5]+,d0
    ext.w d0
    move.w d0,-[a7]
    move.l d7,-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7
    TestIt:
    tst.b [a5]
    bne DoEnableMenuItemAndYield
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Makes the lines of the menus ones that can be chosen, by what is selected and which window is on top.
.proc UpdateMenu
    .enum Frame
        LOCALS = -$10
        WINDOW = -$10
        ENABLES = -$C
        LIST = -$A
        FILE = -6
        IS_PROGRAM = -2
        MENU = 8
    .endenum
    ; D7: the menu's tree. D6: an object. D5: how many icons are selected. A5: the icon's <InstalledItem>.
    .if TOS_VERSION < $102
    link a6,#-$A
    .else
    link a6,#Frame::LOCALS
    .endif
    movem.l d3-d7/a5,-[a7]
    move.l [Frame::MENU,a6],d7

    ; At first all from <MenuItem::OPEN> to <MenuItem::PREFERENCES>, but not the lines between them.
    moveq #MenuItem::OPEN,d6
    bra TestObject
    DoEnableMenuItemAndYield:
    move.w #1,[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7
    addq.w #1,d6
    TestObject:
    cmp.w #MenuItem::PREFERENCES,d6
    ble DoEnableMenuItemAndYield
    clr.w [a7]
    move.l #MenuLines,-[a7]
    move.l d7,-[a7]
    CallGem EnableItems
    addq.l #8,a7
    clr.w d5
    clr.w d6
    bra.w DoFindNextSelected

    ; Each selected icon takes away what isn't for its kind.
    RepeatDoFindItemOfObject:
    move.l a6,[a7]
    subq.l #-Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FILE,[a7]
    move.w d6,-[a7]
    movea.l [DesktopState],a0
    move.w [DesktopData::WINDOW,a0],-[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a5
    move.w [InstalledItem::KIND,a5],d0
    bra TestIt
    ForFile:
    tst.w [Frame::IS_PROGRAM,a6]
    beq IsDocument
    move.l #OffForProgram,d0
    bra KeepFileList
    IsDocument:
    move.l #OffForFile,d0
    KeepFileList:
    move.l d0,[Frame::LIST,a6]
    bra DoEnableItems
    ForFolder:
    move.l #OffForFolder,[Frame::LIST,a6]
    bra DoEnableItems
    ForCartridge:
    move.l #OffForCartridge,[Frame::LIST,a6]
    bra DoEnableItems
    ForDrive:
    move.w [InstalledItem::LETTER,a5],d0
    ext.w d0
    cmp.w #'B',d0
    ble IsFloppy
    move.l #OffForHardDisk,d0
    bra KeepDriveList
    IsFloppy:
    move.l #OffForFloppy,d0
    KeepDriveList:
    move.l d0,[Frame::LIST,a6]
    bra DoEnableItems
    ForTrash:
    move.l #OffForTrash,[Frame::LIST,a6]
    bra DoEnableItems
    TestIt:
    cmp.w #ItemKind::CARTRIDGE,d0
    bhi DoEnableItems
    asl.w #2,d0
    movea.w d0,a0
    adda.l #MenuKindRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    DoEnableItems:
    clr.w [a7]
    move.l [Frame::LIST,a6],-[a7]
    move.l d7,-[a7]
    CallGem EnableItems
    addq.l #8,a7
    addq.w #1,d5
    DoFindNextSelected:
    move.w d6,[a7]
    movea.l [DesktopState],a0
    move.w [DesktopData::ROOT,a0],-[a7]
    move.l [DesktopState],-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,d6
    bne.w RepeatDoFindItemOfObject

    ; Some lines need a window. With one, those of `View` are given back too.
    CallGem FindTopWindow
    tst.l d0
    beq HasNoWindow
    move.l #WindowAndViewItems,d0
    bra KeepWindowList
    HasNoWindow:
    move.l #WindowItems,d0
    KeepWindowList:
    move.l d0,[Frame::LIST,a6]
    move.l [Frame::LIST,a6],d0
    cmp.l #WindowAndViewItems,d0
    beq EnableWindowLines
    clr.w [a7]
    bra ApplyWindowLines
    EnableWindowLines:
    move.w #1,[a7]
    ApplyWindowLines:
    move.l [Frame::LIST,a6],-[a7]
    .if TOS_VERSION >= $102
    move.l d7,-[a7]
    CallGem EnableItems
    addq.l #8,a7

    ; In the cartridge there can't be a new folder.
    CallGem FindTopWindow
    move.l d0,[Frame::WINDOW,a6]
    tst.l [Frame::WINDOW,a6]
    beq TestCount
    move.l #CartridgeTitle,[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq SetEnables
    clr.w [Frame::ENABLES,a6]
    bra SwitchNewFolder
    SetEnables:
    move.w #1,[Frame::ENABLES,a6]
    SwitchNewFolder:
    move.w [Frame::ENABLES,a6],[a7]
    move.l #NewFolderItem,-[a7]
    .endif
    move.l d7,-[a7]
    CallGem EnableItems
    addq.l #8,a7

    ; Some lines need one single icon.
    TestCount:
    cmp.w #1,d5
    beq Return
    tst.w d5
    beq NothingSelected
    move.l #OffForMany,d0
    bra KeepCountList
    NothingSelected:
    move.l #OffForNothing,d0
    KeepCountList:
    move.l d0,[Frame::LIST,a6]
    clr.w [a7]
    move.l [Frame::LIST,a6],-[a7]
    move.l d7,-[a7]
    CallGem EnableItems
    addq.l #8,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Does what a choice from the menu `Desk` says: its only line of the Desktop's shows <DesktopDialog::ABOUT>.
;; In: a7 = the stack, with the return address and the menu's item, a word
;; Out: d0 = 0
;; Uses: d1-d2, a0-a2
.proc ChooseFromDesk
    .enum Frame
        ITEM = 8
    .endenum
    link a6,#0
    movem.l d4-d7,-[a7]
    move.w [Frame::ITEM,a6],d7
    clr.w d6
    cmp.w #MenuItem::DESKTOP_INFO,d7
    bne Return
    movea.l [DesktopState],a0
    move.l [DesktopData::ABOUT_TREE,a0],d5
    clr.w [a7]
    move.l d5,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    movea.l d5,a0
    adda.l #AboutDialog::OK * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    Return:
    move.w d6,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Does what a line of the menu `File` says.
;; Out: d0 = 1 when the Desktop has to end
.proc ChooseFromFile
    .enum Frame
        LOCALS = -$A
        UNUSED = -$A
        ITEM = 8
    .endenum
    ; D6: the first selected icon's object. A5: the top window.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    clr.w d7
    CallGem FindTopWindow
    movea.l d0,a5
    clr.w [a7]
    move.w [DesktopData::ROOT,a3],-[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,d6
    move.w [Frame::ITEM,a6],d0
    bra ByItem
    OpenChosen:
    tst.w d6
    beq OpenDone
    move.w d6,[a7]
    CallGem OpenSelected
    move.w d0,d7
    OpenDone:
    bra.w Answer
    ShowChosenInfo:
    tst.w d6
    beq InfoDone
    move.w d6,[a7]
    CallGem ShowInfo
    move.w d0,d7
    InfoDone:
    bra Answer
    MakeFolder:
    move.l a5,d0
    beq FolderDone
    move.l a5,[a7]
    CallGem MakeNewFolder
    clr.w [a7]
    CallGem ClearSelection
    FolderDone:
    bra Answer
    GoUp:
    move.l a5,d0
    beq GoUpDone
    move.w [DesktopData::WINDOW,a3],[a7]
    CallGem ClearSelection
    clr.w [a7]
    move.l a5,-[a7]
    CallGem CloseFolder
    addq.l #4,a7
    GoUpDone:
    bra Answer
    CloseTop:
    move.l a5,d0
    beq CloseDone
    move.w [DesktopData::WINDOW,a3],[a7]
    CallGem ClearSelection
    move.w #1,[a7]
    move.l a5,-[a7]
    CallGem CloseFolder
    addq.l #4,a7
    CloseDone:
    bra Answer
    Format:
    tst.w d6
    beq FormatDone
    move.w d6,[a7]
    CallGem FormatDisk
    move.w d0,d7
    FormatDone:
    bra Answer

    ; <MenuItem::UNUSED>.
    Unused:
    bra Answer
    ByItem:
    sub.w #MenuItem::OPEN,d0
    cmp.w #8,d0
    bhi Answer
    asl.w #2,d0
    movea.w d0,a0
    adda.l #FileMenuRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Answer:
    move.w d7,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Does what a line of the menu `View` says.
;; Out: d0 = 0
.proc ChooseFromView
    .enum Frame
        ITEM = 8
    .endenum
    ; D4: the sort order. D5: whether to show text. D6: whether the Desktop has to end. D7: the item.
    link a6,#0
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::ITEM,a6],d7
    movea.l [DesktopState],a5
    clr.w d6
    move.w [DesktopData::SHOWS_TEXT,a5],d5
    move.w [DesktopData::SORT_ORDER,a5],d4
    move.w d7,d0
    bra ByItem
    ToIcons:
    clr.w d5
    bra TestShowsText
    ToText:
    moveq #1,d5
    bra TestShowsText
    SortByName:
    clr.w d4
    bra TestShowsText
    SortByDate:
    moveq #SortOrder::BY_DATE,d4
    bra TestShowsText
    SortBySize:
    moveq #SortOrder::BY_SIZE,d4
    bra TestShowsText
    SortByKind:
    moveq #SortOrder::BY_KIND,d4
    bra TestShowsText
    ByItem:
    sub.w #MenuItem::ICONS,d0
    cmp.w #MenuItem::BY_KIND - MenuItem::ICONS,d0
    bhi TestShowsText
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ViewMenuRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; The check marks move to the new choices.
    TestShowsText:
    cmp.w [DesktopData::SHOWS_TEXT,a5],d5
    bne HasNewChoice
    cmp.w [DesktopData::SORT_ORDER,a5],d4
    beq Answer
    HasNewChoice:
    cmp.w [DesktopData::SHOWS_TEXT,a5],d5
    beq TestSortOrder
    clr.w [a7]
    move.w [DesktopData::VIEW_CHOICE,a5],-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    move.w d7,[DesktopData::VIEW_CHOICE,a5]
    move.w #1,[a7]
    move.w d7,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    TestSortOrder:
    cmp.w [DesktopData::SORT_ORDER,a5],d4
    beq DoSetView
    clr.w [a7]
    move.w [DesktopData::SORT_CHOICE,a5],-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    move.w d7,[DesktopData::SORT_CHOICE,a5]
    move.w #1,[a7]
    move.w d7,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    DoSetView:
    move.w d4,[a7]
    move.w d5,-[a7]
    CallGem SetView
    addq.l #2,a7
    Answer:
    move.w d6,d0
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Does what a line of the menu `Options` says.
;; Out: d0 = 1 when the Desktop has to end for another resolution
.proc ChooseFromOptions
    .enum Frame
        LOCALS = -$10
        IS_PROGRAM = -$E
        FILE = -$C
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        ITEM = 8
    .endenum
    ; D5: the object. D6: whether icons have changed. D7: whether the Desktop has to end.
    .if TOS_VERSION < $102
    link a6,#-$E
    movem.l d2-d7/a4-a5,-[a7]
    .else
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    .endif
    movea.l [DesktopState],a4

    ; The rectangle isn't used. The first selected icon, if any, is what is installed.
    clr.w d7
    clr.w d6
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem GetPlaceInTree
    adda.l #18,a7
    clr.w [a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l a4,-[a7]
    addi.l #DesktopData::ITEMS,[a7]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,d5
    tst.w d5
    beq UseItem
    move.l a6,[a7]
    addi.l #Frame::IS_PROGRAM,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FILE,[a7]
    move.w d5,-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallGem FindItemOfObject
    addq.l #8,a7
    movea.l d0,a5
    UseItem:
    move.w [Frame::ITEM,a6],d0
    bra.w ByItem
    InstallADrive:
    move.l a5,d0
    beq TestIt
    move.l a5,[a7]
    CallGem InstallDrive
    move.w d0,d6
    TestIt:
    tst.w d6
    beq DriveDone
    CallGem PlaceDesktopIcons
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    clr.w -[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    DriveDone:
    bra.w Answer

    ; The files of all windows are placed and drawn anew.
    InstallAProgram:
    move.l a5,d0
    beq ProgramDone
    tst.w [Frame::IS_PROGRAM,a6]
    beq ProgramDone
    move.l a5,[a7]
    move.l [Frame::FILE,a6],-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem InstallProgram
    addq.l #4,a7
    move.w d0,d6
    ProgramDone:
    tst.w d6
    beq InstallDone
    move.w #1,[a7]
    CallGem ShowBusy
    CallGem PlaceAllFiles
    CallGem RefreshAllWindows
    clr.w [a7]
    CallGem ShowBusy
    InstallDone:
    .if TOS_VERSION < $102
    bra Answer
    .else
    bra.w Answer
    .endif
    Choose:
    CallGem ChoosePreferences
    move.w d0,d7
    .if TOS_VERSION < $102
    bra Answer
    .else
    bra.w Answer
    .endif
    Save:
    .if TOS_VERSION >= $102
    move.l #SaveDesktopAlert,[a7]
    move.w #1,-[a7]
    CallGem ShowAlertAndYield
    addq.l #2,a7
    cmp.w #1,d0
    bne SaveDone
    .endif
    move.w #1,[a7]
    CallGem ShowBusy
    CallGem KeepSettings
    move.w #1,[a7]
    CallGem WriteDesktopFile
    clr.w [a7]
    CallGem ShowBusy
    SaveDone:
    .if TOS_VERSION < $102
    bra Answer
    .else
    bra.w Answer
    .endif
    Print:
    .if TOS_VERSION >= $102
    move.l #PrintScreenAlert,[a7]
    move.w #1,-[a7]
    CallGem ShowAlertAndYield
    addq.l #2,a7
    cmp.w #1,d0
    bne PrintDone
    .endif
    move.w #1,[a7]
    CallGem ShowBusy
    CallGem PrintGemScreen
    clr.w [a7]
    CallGem ShowBusy
    PrintDone:
    bra Answer
    .if TOS_VERSION >= $102

    ; The XBIOS's `Blitmode`.
    SwitchBlitter:
    tst.w [DesktopData::BLITTER_OR_CLICKS,a4]
    beq TurnBlitterOn
    clr.w [a7]
    bra TellBlitmode
    TurnBlitterOn:
    move.w #1,[a7]
    TellBlitmode:
    move.w #BLITTER_CALL,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    tst.w [DesktopData::BLITTER_OR_CLICKS,a4]
    beq SetUsesBlitter
    clr.w d0
    bra KeepBlitter
    SetUsesBlitter:
    moveq #1,d0
    KeepBlitter:
    move.w d0,[DesktopData::BLITTER_OR_CLICKS,a4]
    move.w [DesktopData::BLITTER_OR_CLICKS,a4],[a7]
    move.w #MenuItem::BLITTER,-[a7]
    move.l [DesktopData::MENU_TREE,a4],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    bra Answer
    .endif
    ByItem:
    sub.w #MenuItem::INSTALL_DRIVE,d0
    .if TOS_VERSION < $102
    cmp.w #5,d0
    .else
    cmp.w #MenuItem::BLITTER - MenuItem::INSTALL_DRIVE,d0
    .endif
    bhi Answer
    asl.w #2,d0
    movea.w d0,a0
    adda.l #OptionsMenuRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Answer:
    move.w d7,d0
    .if TOS_VERSION < $102
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
    .else
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
    .endif
.endproc

;; Handles a click on the desktop or in a window: selects, drags or opens icons.
;; Out: d0 = 1 when the Desktop has to end
.proc HandleClick
    .enum Frame
        LOCALS = -$E
        TARGET = -$E
        AREA = -$C
        IGNORED = -4
        ENDS = -2
        CLICKS = 8
        X = $A
        Y = $C
        BUTTONS = $E
        KEYS = $10
    .endenum
    ; D4: the target window. D6: the target root. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [DesktopState],a4
    lea [Frame::AREA,a6],a3
    clr.w [Frame::ENDS,a6]

    ; The window becomes the one with the selected icons.
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    CallGem FindWindowAtAndYield
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    move.w d0,d7
    cmp.w [DesktopData::WINDOW,a4],d7
    beq DoSelectWindow
    move.w [DesktopData::WINDOW,a4],[a7]
    CallGem ClearSelection
    DoSelectWindow:
    clr.w [a7]
    move.w d7,-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.w d7,[DesktopData::CLICKED_WINDOW,a4]
    move.l a3,[a7]
    addq.l #6,[a7]
    move.l a3,-[a7]
    addq.l #4,[a7]
    move.l a3,-[a7]
    addq.l #2,[a7]
    move.l a3,-[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7

    ; One click selects, and with the button still down the icons are dragged.
    cmpi.w #1,[Frame::CLICKS,a6]
    bne.w DoClickIcon
    clr.w [a7]
    move.l a3,-[a7]
    move.w [Frame::KEYS,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a4],-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallGem ClickIcon
    adda.l #18,a7
    move.l a6,[a7]
    subq.l #-Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::IGNORED,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::IGNORED,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    btst #0,[Frame::BUTTONS + 1,a6]
    beq ClickDone
    move.l a6,[a7]
    addi.l #Frame::TARGET,[a7]
    move.l a3,-[a7]
    move.w [Frame::KEYS,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a4],-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallGem DragIcons
    adda.l #18,a7
    move.w d0,d4
    cmp.w #-1,d4
    beq ClickDone
    tst.w d4
    beq SetTargetRoot
    move.w d4,[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.w [DesktopWindow::ROOT,a5],d6
    bra DoDropIcons
    SetTargetRoot:
    moveq #1,d6
    DoDropIcons:
    move.w [Frame::TARGET,a6],[a7]
    move.w d6,-[a7]
    move.w d4,-[a7]
    move.w d7,-[a7]
    CallGem DropIcons
    addq.l #6,a7
    move.w d0,[Frame::ENDS,a6]
    ClickDone:
    bra DoUpdateMenu

    ; Two clicks open the icon.
    DoClickIcon:
    move.w #1,[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    move.w [Frame::KEYS,a6],-[a7]
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a4],-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallGem ClickIcon
    adda.l #18,a7
    move.w #MenuItem::OPEN,[a7]
    CallGem ChooseFromFile
    move.w d0,[Frame::ENDS,a6]
    DoUpdateMenu:
    move.l [DesktopData::MENU_TREE,a4],[a7]
    CallGem UpdateMenu
    move.w [Frame::ENDS,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Handles a key: `Esc` has the folder of the top window read anew.
;; In: a7 = the stack, with the return address and the key, a word
;; Out: d0 = 0
;; Uses: d1-d2, a0-a2
.proc HandleKey
    .enum Frame
        LOCALS = -$A
        UNUSED = -$A
        WINDOW = -6
        RESULT = -2
        KEY = 8
    .endenum
    link a6,#Frame::LOCALS
    clr.w [Frame::RESULT,a6]
    cmpi.w #KEY_ESCAPE,[Frame::KEY,a6]
    bne Answer
    CallGem FindTopWindow
    move.l d0,[Frame::WINDOW,a6]
    tst.l [Frame::WINDOW,a6]
    beq Answer
    move.l [Frame::WINDOW,a6],[a7]
    CallGem RefreshSameFolder
    Answer:
    move.w [Frame::RESULT,a6],d0
    ReturnGem 0
.endproc

;; Does what a choice from the menus says.
;; Out: d0 = 1 when the Desktop has to end
.proc HandleMenu
    .enum Frame
        TITLE = 8
        ITEM = $A
    .endenum
    ; D5: whether the Desktop has to end. D6: the item. D7: the title.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::TITLE,a6],d7
    move.w [Frame::ITEM,a6],d6
    movea.l [DesktopState],a5
    clr.w d5
    move.w d7,d0
    bra TestIt

    ; The dialog about the Desktop.
    RepeatTestItem:
    move.w d6,[a7]
    CallGem ChooseFromDesk
    move.w d0,d5
    bra DoSetMenuTitleAndYield
    RepeatDoChooseFromFile:
    move.w d6,[a7]
    CallGem ChooseFromFile
    move.w d0,d5
    bra DoSetMenuTitleAndYield

    ; After each choice, also one that changes nothing, the files of each window are sorted again, and all windows are
    ; drawn.
    RepeatDoChooseFromView:
    move.w d6,[a7]
    CallGem ChooseFromView
    move.w d0,d5
    move.w #1,[a7]
    CallGem ShowBusy
    CallGem SortWindows
    CallGem PlaceAllFiles
    CallGem RefreshAllWindows
    clr.w [a7]
    CallGem ShowBusy
    bra DoSetMenuTitleAndYield
    RepeatDoChooseFromOptions:
    move.w d6,[a7]
    CallGem ChooseFromOptions
    move.w d0,d5
    bra DoSetMenuTitleAndYield
    TestIt:
    cmp.w #MenuItem::DESK,d0
    beq RepeatTestItem
    cmp.w #MenuItem::FILE,d0
    beq RepeatDoChooseFromFile
    cmp.w #MenuItem::VIEW,d0
    beq RepeatDoChooseFromView
    cmp.w #MenuItem::OPTIONS,d0
    beq RepeatDoChooseFromOptions
    DoSetMenuTitleAndYield:
    move.w #1,[a7]
    move.w d7,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem SetMenuTitleAndYield
    addq.l #6,a7
    move.w d5,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.if TOS_VERSION < $102

;; Handles a message from the AES about a window or a menu.
;; Out: d0 = 1 when the Desktop has to end
.proc HandleMessage
    .enum Frame
        LOCALS = -8
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
    .endenum
    ; D7: whether the Desktop has to end.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [DesktopState],a4
    clr.w d4
    move.w d4,d7

    ; Every message about a window, <GemMessageKind::REDRAW> too, first takes the selection back.
    move.w [DesktopData::MESSAGE,a4],d0
    bra TestIt
    ClearFirst:
    move.w [DesktopData::WINDOW,a4],[a7]
    CallGem ClearSelection
    bra DoMessage
    TestIt:
    sub.w #GemMessageKind::REDRAW,d0
    cmp.w #8,d0
    bhi DoMessage
    asl.w #2,d0
    movea.w d0,a0
    adda.l #WindowMessageRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    DoMessage:
    move.w [DesktopData::MESSAGE,a4],d0
    bra.w ByKind
    ChosenFromMenu:
    clr.w [a7]
    move.w [DesktopData::CLICKED_WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.w [DesktopData::MESSAGE + GemMessage::WORDS,a4],[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem HandleMenu
    addq.l #2,a7
    move.w d0,d7
    bra.w TestNewArea
    Redraw:
    tst.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4]
    beq RedrawDone
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::HEIGHT,a4],[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::WIDTH,a4],-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::Y,a4],-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS,a4],-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    RedrawDone:
    bra.w TestNewArea
    BringToTop:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #WindowField::TOP,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.l a5,[a7]
    CallGem PutWindowOnTop
    clr.w [a7]
    move.w [6,a5],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.w [6,a5],[DesktopData::CLICKED_WINDOW,a4]
    bra.w TestNewArea
    CloseIt:
    move.w #MenuItem::CLOSE,[a7]
    CallGem ChooseFromFile
    moveq #1,d4
    bra.w TestNewArea
    FullSize:
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],[a7]
    CallGem ChangeWindowSize
    move.w #1,[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    moveq #1,d4
    bra.w TestNewArea
    Step:
    move.w [DesktopData::MESSAGE + GemMessage::WORDS,a4],[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem StepWindow
    addq.l #2,a7
    bra.w TestNewArea
    SlideAcross:
    clr.w [a7]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS,a4],-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem MoveSlider
    addq.l #4,a7
    bra.w TestNewArea
    SlideDown:
    move.w #1,[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS,a4],-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem MoveSlider
    addq.l #4,a7
    bra.w TestNewArea

    ; A window's place is aligned. With another size its icons are placed anew, and with the same one only its object is
    ; moved.
    MoveOrSize:
    move.w [DesktopData::MESSAGE + GemMessage::WORDS,a4],[Frame::X,a6]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::Y,a4],[Frame::Y,a6]
    move.l a6,[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    CallGem AlignPlace
    addq.l #4,a7
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::WIDTH,a4],[Frame::WIDTH,a6]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::HEIGHT,a4],[Frame::HEIGHT,a6]
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    cmpi.w #GemMessageKind::SIZE,[DesktopData::MESSAGE,a4]
    bne DoGetWindowFieldAndYield
    move.w #1,[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    bra SetHasNewArea
    DoGetWindowFieldAndYield:
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.l a4,d0
    move.w [$A,a5],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    SetHasNewArea:
    moveq #1,d4
    bra TestNewArea
    ByKind:
    sub.w #GemMessageKind::MENU_CHOSEN,d0
    cmp.w #GemMessageKind::MOVE - GemMessageKind::MENU_CHOSEN,d0
    bhi TestNewArea
    asl.w #2,d0
    movea.w d0,a0
    adda.l #MessageRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; The window's new place is kept.
    TestNewArea:
    tst.w d4
    beq ClearMessage
    CallGem KeepSettings
    ClearMessage:
    clr.w [DesktopData::MESSAGE,a4]
    move.l [DesktopData::MENU_TREE,a4],[a7]
    CallGem UpdateMenu
    move.w d7,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

.else

;; Handles a message from the AES about a window or a menu.
;; Out: d0 = 1 when the Desktop has to end
.proc HandleMessage
    .enum Frame
        LOCALS = -8
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
    .endenum
    ; D7: whether the Desktop has to end.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [DesktopState],a4
    clr.w d4
    move.w d4,d7

    ; Every message about a window, <GemMessageKind::REDRAW> too, first takes the selection back.
    move.w [DesktopData::MESSAGE,a4],d0
    bra TestIt
    ClearFirst:
    move.w [DesktopData::WINDOW,a4],[a7]
    CallGem ClearSelection
    bra DoMessage
    TestIt:
    sub.w #GemMessageKind::REDRAW,d0
    cmp.w #8,d0
    bhi DoMessage
    asl.w #2,d0
    movea.w d0,a0
    adda.l #WindowMessageRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    DoMessage:
    move.w [DesktopData::MESSAGE,a4],d0
    bra.w ByKind
    ChosenFromMenu:
    clr.w [a7]
    move.w [DesktopData::CLICKED_WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.l [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem HandleMenu
    addq.l #4,a7
    move.w d0,d7
    bra.w TestNewArea
    Redraw:
    tst.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4]
    beq RedrawDone
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::HEIGHT,a4],[a7]
    move.l [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::Y,a4],-[a7]
    move.l [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    RedrawDone:
    bra.w TestNewArea
    BringToTop:
    clr.l -[a7]
    clr.l -[a7]
    move.w #WindowField::TOP,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #12,a7
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.l a5,[a7]
    CallGem PutWindowOnTop
    clr.w [a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.w [DesktopWindow::WINDOW,a5],[DesktopData::CLICKED_WINDOW,a4]
    bra.w TestNewArea
    CloseIt:
    move.w #MenuItem::CLOSE,[a7]
    CallGem ChooseFromFile
    moveq #1,d4
    bra.w TestNewArea
    FullSize:
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],[a7]
    CallGem ChangeWindowSize
    move.w #1,[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    moveq #1,d4
    bra.w TestNewArea
    Step:
    move.l [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem StepWindow
    addq.l #4,a7
    bra.w TestNewArea
    SlideAcross:
    clr.w [a7]
    move.l [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem MoveSlider
    addq.l #4,a7
    bra.w TestNewArea
    SlideDown:
    move.w #1,[a7]
    move.l [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem MoveSlider
    addq.l #4,a7
    bra.w TestNewArea

    ; A window's place is aligned. With another size its icons are placed anew, and with the same one only its object is
    ; moved.
    MoveOrSize:
    move.w [DesktopData::MESSAGE + GemMessage::WORDS,a4],[Frame::X,a6]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::Y,a4],[Frame::Y,a6]
    move.l a6,[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    CallGem AlignPlace
    addq.l #4,a7
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::WIDTH,a4],[Frame::WIDTH,a6]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::HEIGHT,a4],[Frame::HEIGHT,a6]
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    cmpi.w #GemMessageKind::SIZE,[DesktopData::MESSAGE,a4]
    bne DoGetWindowFieldAndYield
    move.w #1,[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    bra SetHasNewArea
    DoGetWindowFieldAndYield:
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.l a4,d0
    move.w [DesktopWindow::ROOT,a5],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::ITEMS + ScreenObject::X,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    SetHasNewArea:
    moveq #1,d4
    bra TestNewArea
    ByKind:
    sub.w #GemMessageKind::MENU_CHOSEN,d0
    cmp.w #GemMessageKind::MOVE - GemMessageKind::MENU_CHOSEN,d0
    bhi TestNewArea
    asl.w #2,d0
    movea.w d0,a0
    adda.l #MessageRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; The window's new place is kept.
    TestNewArea:
    tst.w d4
    beq ClearMessage
    CallGem KeepSettings
    ClearMessage:
    clr.w [DesktopData::MESSAGE,a4]
    move.l [DesktopData::MENU_TREE,a4],[a7]
    CallGem UpdateMenu
    move.w d7,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

.endif

;; Notes how the Desktop looks now, for DESKTOP.INF: the menus' choices and the windows.
;; Uses: d0-d2, a0-a2
.proc KeepSettings
    ; D7: the index. D6: how many windows are noted. A5: a <SavedWindow>. A4: the <DesktopWindow>. A3: <DesktopData>.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    move.w [DesktopData::VIEW_CHOICE,a3],d0
    add.w #-MenuItem::ICONS,d0
    move.w d0,[DesktopData::SAVED_VIEW,a3]
    move.w [DesktopData::SORT_CHOICE,a3],d0
    add.w #-MenuItem::BY_NAME,d0
    move.w d0,[DesktopData::SAVED_SORT,a3]
    move.w [DesktopData::ASKS_TO_COPY,a3],[DesktopData::SAVED_ASKS_TO_COPY,a3]
    move.w [DesktopData::ASKS_TO_DELETE,a3],[DesktopData::SAVED_ASKS_TO_DELETE,a3]
    move.w [DesktopData::BLITTER_OR_CLICKS,a3],[DesktopData::SAVED_BLITTER_OR_CLICKS,a3]
    move.w [NextResolution],d0
    subq.w #1,d0
    move.w d0,[DesktopData::SAVED_RESOLUTION,a3]

    ; The windows that are, from the lowest to the top.
    clr.w d6
    clr.w d7
    bra TestWindow
    NextWindow:
    move.w d7,[a7]
    addq.w #1,[a7]
    CallGem FindWindowByOrder
    movea.l d0,a4
    tst.w [DesktopWindow::WINDOW,a4]
    beq StepWindow
    movea.l a3,a5
    move.w d6,d0
    muls #SavedWindow::SIZE,d0
    adda.l d0,a5
    adda.l #DesktopData::SAVED_WINDOWS,a5
    addq.w #1,d6
    move.l a5,[a7]
    addq.l #6,[a7]
    move.l a5,-[a7]
    addq.l #4,[a7]
    move.l a5,-[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a4],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a5,[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    CallGem AlignPlace
    addq.l #4,a7
    move.w [DesktopWindow::COLUMN,a4],[SavedWindow::COLUMN,a5]
    move.w [DesktopWindow::ROW,a4],[SavedWindow::ROW,a5]
    move.w [DesktopWindow::ITEM,a4],[SavedWindow::ITEM,a5]
    move.l a5,[a7]
    addi.l #SavedWindow::PATH,[a7]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    StepWindow:
    addq.w #1,d7
    TestWindow:
    cmp.w #MOST_WINDOWS,d7
    blt NextWindow

    ; The others are empty.
    bra TestCount
    ClearNext:
    movea.l a3,a5
    move.w d6,d0
    muls #SavedWindow::SIZE,d0
    adda.l d0,a5
    adda.l #DesktopData::SAVED_WINDOWS,a5
    clr.b [SavedWindow::PATH,a5]
    clr.w [SavedWindow::ITEM,a5]
    addq.w #1,d6
    TestCount:
    cmp.w #MOST_WINDOWS,d6
    blt ClearNext
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Makes the Desktop look as DESKTOP.INF says, with its windows.
.proc UseSettings
    .enum Frame
        LOCALS = -$E
        KIND = -$E
        NAME = -$A
        DRIVE = -2
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3

    ; Choosing from the menus sets the order and the kind of the windows.
    move.w [DesktopData::SAVED_VIEW,a3],[a7]
    addi.w #MenuItem::ICONS,[a7]
    CallGem ChooseFromView
    move.w [DesktopData::SAVED_SORT,a3],[a7]
    addi.w #MenuItem::BY_NAME,[a7]
    CallGem ChooseFromView
    move.w [DesktopData::SAVED_ASKS_TO_COPY,a3],[DesktopData::ASKS_TO_COPY,a3]
    move.w [DesktopData::SAVED_ASKS_TO_DELETE,a3],[DesktopData::ASKS_TO_DELETE,a3]
    move.w [DesktopData::SAVED_BLITTER_OR_CLICKS,a3],[DesktopData::BLITTER_OR_CLICKS,a3]
    move.w #1,[a7]
    .if TOS_VERSION < $102
    move.w [DesktopData::BLITTER_OR_CLICKS,a3],-[a7]
    .else
    move.w #3,-[a7]
    .endif
    CallGem SetClickSpeedAndYield
    addq.l #2,a7
    .if TOS_VERSION < $102
    move.w d0,[DesktopData::BLITTER_OR_CLICKS,a3]
    .endif
    move.w [DesktopData::SAVED_RESOLUTION,a3],d0
    addq.w #1,d0
    move.w d0,[ChosenResolution]
    clr.w d7
    bra.w TestIndex

    ; Each window with a path opens, when its drive has a disk with this folder.
    RepeatTestPath:
    movea.l a3,a5
    move.w d7,d0
    muls #SavedWindow::SIZE,d0
    adda.l d0,a5
    adda.l #DesktopData::SAVED_WINDOWS,a5
    tst.b [SavedWindow::PATH,a5]
    beq.w StepIndex
    move.w [SavedWindow::ITEM,a5],[a7]
    CallGem TakeWindow
    movea.l d0,a4
    move.l a4,d0
    beq.w StepIndex
    move.w [SavedWindow::COLUMN,a5],[DesktopWindow::COLUMN,a4]
    move.w [SavedWindow::ROW,a5],[DesktopWindow::ROW,a4]
    move.l a6,[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::DRIVE,[a7]
    move.l a5,-[a7]
    addi.l #$E,[a7]
    CallGem TakePathApart
    adda.l #16,a7
    move.l a5,[a7]
    addq.l #2,[a7]
    move.l a5,-[a7]
    CallGem AlignPlace
    addq.l #4,a7
    move.l a3,[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    CallGem OpenPath
    addq.l #2,a7
    tst.w [GemdosFailed]
    bne GiveWindowBack
    move.l a5,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KIND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.w [SavedWindow::ITEM,a5],-[a7]
    move.w #1,-[a7]
    move.l a4,-[a7]
    CallGem ShowFolder
    adda.l #22,a7
    bra StepIndex
    GiveWindowBack:
    move.l a4,[a7]
    CallGem FreeWindow
    StepIndex:
    addq.w #1,d7
    TestIndex:
    cmp.w #MOST_WINDOWS,d7
    blt.w RepeatTestPath
    CallGem KeepSettings
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.if TOS_VERSION < $102

;; Runs the Desktop, whose memory <TakeDesktopMemory> has taken: reads its resource and DESKTOP.INF, draws the screen,
;; and handles events until it has to end for a program or another resolution.
;; Out: d0 = 0 when GEM starts again in another resolution, else 1
.proc RunDesktop
    .enum Frame
        LOCALS = -$44
        CLICKS = -$E
        KEY = -$C
        KEYS = -$A
        BUTTONS = -8
        MOUSE_Y = -6
        MOUSE_X = -4
        HAPPENED = -2
    .endenum
    ; A5: <DesktopData>. D4: the events. D5: whether to end.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]
    movea.l [DesktopState],a5
    CallGem StartDesktopGlobals
    move.w d0,d7
    move.w #1,[a7]
    CallGem LockScreenAndYield
    move.l a5,[a7]
    addi.l #DesktopData::AREA + Rectangle::HEIGHT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::AREA + Rectangle::WIDTH,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::AREA + Rectangle::Y,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::AREA,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    clr.w -[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a5,[a7]
    addi.l #DesktopData::FULL_AREA + Rectangle::HEIGHT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::FULL_AREA + Rectangle::WIDTH,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::FULL_AREA + Rectangle::Y,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::FULL_AREA,[a7]
    move.w [DesktopData::AREA + Rectangle::HEIGHT,a5],-[a7]
    move.w [DesktopData::AREA + Rectangle::WIDTH,a5],-[a7]
    move.w [DesktopData::AREA + Rectangle::Y,a5],-[a7]
    move.w [DesktopData::AREA,a5],-[a7]
    move.w #-1,-[a7]
    move.w #1,-[a7]
    CallGem FindWindowSizeAndYield
    adda.l #24,a7
    lea [DesktopData::PROGRAM,a5],a0
    move.l a0,[DesktopData::PROGRAM_ADDRESS,a5]
    lea [DesktopData::COMMAND,a5],a0
    move.l a0,[DesktopData::COMMAND_ADDRESS,a5]
    lea [DesktopData::SPARE_TEXT,a5],a0
    move.l a0,[DesktopData::SPARE_TEXT_ADDRESS,a5]
    lea [DesktopData::OTHER_SPARE_TEXT,a5],a0
    move.l a0,[DesktopData::OTHER_SPARE_ADDRESS,a5]
    lea [DesktopData::MESSAGE,a5],a0
    move.l a0,[DesktopData::MESSAGE_ADDRESS,a5]

    ; The resource, and the addresses of its trees.
    move.w #1,[a7]
    CallGem ShowBusy
    CallGem UseDesktopResource
    clr.w d6
    bra TestIndex
    DoFindResourceAndYield:
    move.w d6,[a7]
    move.l a5,d0
    move.w d6,d1
    asl.w #2,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::MENU_TREE,[a7]
    CallGem GetDesktopResource
    addq.l #4,a7
    addq.w #1,d6
    TestIndex:
    cmp.w #$E,d6
    blt DoFindResourceAndYield

    ; DESKTOP.INF. Its answer is always 1, so that the Desktop doesn't end here.
    CallGem ReadDesktopFile
    tst.w d0
    bne DoStartObjects
    CallGem LeaveGem
    clr.w d0
    bra.w Return

    ; The menu bar. The lines of `View` can be chosen, but for the one between them, and `Save Desktop` can't be when
    ; there is no drive.
    DoStartObjects:
    CallGem StartObjects
    CallGem StartFolders
    clr.w [a7]
    clr.w -[a7]
    CallGem SelectWindow
    addq.l #2,a7
    move.w #1,[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    move.l [DesktopData::MENU_TREE,a5],[a7]
    CallGem UpdateMenu
    clr.w d6
    bra TestIfEnabled
    RepeatDoChangeObject:
    clr.w [a7]
    clr.w -[a7]
    move.w d6,-[a7]
    addi.w #MenuItem::ICONS,[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    addq.w #1,d6
    TestIfEnabled:
    cmp.w #7,d6
    blt RepeatDoChangeObject
    clr.w [a7]
    move.w #ObjectState::DISABLED,-[a7]
    move.w #MenuItem::ICONS + 2,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    CallGem ReadDrives
    tst.w d0
    bne SetViewChoice
    clr.w [a7]
    move.w #ObjectState::DISABLED,-[a7]
    move.w #MenuItem::SAVE_DESKTOP,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7

    ; At first it shows icons by their names.
    SetViewChoice:
    move.w #MenuItem::ICONS,[DesktopData::VIEW_CHOICE,a5]
    move.w #1,[a7]
    move.w [DesktopData::VIEW_CHOICE,a5],-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    move.w #MenuItem::BY_NAME,[DesktopData::SORT_CHOICE,a5]
    move.w #1,[a7]
    move.w [DesktopData::SORT_CHOICE,a5],-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    move.w #1,[DesktopData::ASKS_TO_COPY,a5]
    move.w #1,[DesktopData::ASKS_TO_DELETE,a5]
    move.w #3,[DesktopData::BLITTER_OR_CLICKS,a5]

    ; The icons on the desktop, the tree that the AES draws behind the windows, and the windows of the last time.
    CallGem PlaceDesktopIcons
    move.w [DesktopData::AREA + Rectangle::HEIGHT,a5],[a7]
    move.w [DesktopData::AREA + Rectangle::WIDTH,a5],-[a7]
    move.w [DesktopData::AREA + Rectangle::Y,a5],-[a7]
    move.w [DesktopData::AREA,a5],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    clr.w [a7]
    move.w #1,-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a5],-[a7]
    move.w #WindowField::DESKTOP,-[a7]
    clr.w -[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    clr.w [a7]
    clr.w -[a7]
    CallGem SelectWindow
    addq.l #2,a7
    clr.w [DesktopData::CLICKED_WINDOW,a5]
    CallGem UseSettings

    ; Now the events: keys, clicks and messages.
    clr.w [a7]
    CallGem LockScreenAndYield
    moveq #GemEvent::KEY | GemEvent::BUTTON | GemEvent::MESSAGE,d4
    clr.w d5
    clr.w [a7]
    CallGem ShowBusy
    bra.w TestEnds
    NextEvent:
    move.l a6,[a7]
    addi.l #Frame::CLICKS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEY,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEYS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::MOUSE_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::MOUSE_X,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [DesktopData::MESSAGE_ADDRESS,a5],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    move.w #2,-[a7]
    move.w d4,-[a7]
    CallGem WaitForEventsAndYield
    adda.l #56,a7
    move.w d0,[Frame::HAPPENED,a6]
    move.w #1,[a7]
    CallGem LockScreenAndYield

    ; The messages come first, then the keys, then the clicks.
    btst #4,[Frame::HAPPENED + 1,a6]
    beq MessageDone
    CallGem HandleMessage
    move.w d0,d5
    MessageDone:
    btst #0,[Frame::HAPPENED + 1,a6]
    beq KeyDone
    move.w [Frame::KEY,a6],[a7]
    CallGem HandleKey
    move.w d0,d5
    KeyDone:
    btst #1,[Frame::HAPPENED + 1,a6]
    beq ClickDone
    move.w [Frame::KEYS,a6],[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    move.w [Frame::MOUSE_Y,a6],-[a7]
    move.w [Frame::MOUSE_X,a6],-[a7]
    move.w [Frame::CLICKS,a6],-[a7]
    CallGem HandleClick
    addq.l #8,a7
    move.w d0,d5
    ClickDone:
    clr.w [a7]
    CallGem LockScreenAndYield
    TestEnds:
    tst.w d5
    beq.w NextEvent

    ; The end: DESKTOP.INF goes to the AES.
    CallGem KeepSettings
    clr.w [a7]
    CallGem WriteDesktopFile
    clr.w [a7]
    clr.l -[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    CallGem LeaveGem
    move.w d0,d7

    ; For another resolution, the drive C, or else A, becomes the current one, and <ReadsDesktopFile> says whether it
    ; can be read.
    tst.w [ChangesResolution]
    beq IsForProgram
    CallGem SetStartDrive
    CallGem ReadDrives
    tst.w d0
    beq IsOtherResolution
    CallGem CallDgetdrv
    move.w d0,[a7]
    addi.w #'A',[a7]
    CallGem CanUseDrive
    tst.w [GemdosFailed]
    beq SetReadsDesktopFile
    clr.w [ReadsDesktopFile]
    bra IsOtherResolution
    SetReadsDesktopFile:
    move.w #1,[ReadsDesktopFile]
    IsOtherResolution:
    clr.w d0
    bra Return
    bra Return
    IsForProgram:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.else

;; Runs the Desktop, whose memory <TakeDesktopMemory> has taken: reads its resource and DESKTOP.INF, draws the screen,
;; and handles events until it has to end for a program or another resolution.
;; Out: d0 = 0 when GEM starts again in another resolution, else 1
;; Uses: d1-d2, a0-a2
.proc RunDesktop
    .enum Frame
        LOCALS = -$48
        CLICKS = -$12
        KEY = -$10
        KEYS = -$E
        BUTTONS = -$C
        MOUSE_Y = -$A
        MOUSE_X = -8
        MENU = -6
        HAPPENED = -2
    .endenum
    ; A5: <DesktopData>. D4: the events. D5: whether to end.
    ; D6: the index.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]
    movea.l [DesktopState],a5
    CallGem StartDesktopGlobals
    move.w d0,d7
    move.w #1,[a7]
    CallGem LockScreenAndYield
    move.l a5,[a7]
    addi.l #DesktopData::AREA + Rectangle::HEIGHT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::AREA + Rectangle::WIDTH,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::AREA + Rectangle::Y,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::AREA,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    clr.w -[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.l a5,[a7]
    addi.l #DesktopData::FULL_AREA + Rectangle::HEIGHT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::FULL_AREA + Rectangle::WIDTH,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::FULL_AREA + Rectangle::Y,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::FULL_AREA,[a7]
    move.l [DesktopData::AREA + Rectangle::WIDTH,a5],-[a7]
    move.l [DesktopData::AREA,a5],-[a7]
    move.l #1 << 16 | $FFFF,-[a7]
    CallGem FindWindowSizeAndYield
    adda.l #24,a7
    lea [DesktopData::PROGRAM,a5],a0
    move.l a0,[DesktopData::PROGRAM_ADDRESS,a5]
    lea [DesktopData::COMMAND,a5],a0
    move.l a0,[DesktopData::COMMAND_ADDRESS,a5]
    lea [DesktopData::SPARE_TEXT,a5],a0
    move.l a0,[DesktopData::SPARE_TEXT_ADDRESS,a5]
    lea [DesktopData::OTHER_SPARE_TEXT,a5],a0
    move.l a0,[DesktopData::OTHER_SPARE_ADDRESS,a5]
    lea [DesktopData::MESSAGE,a5],a0
    move.l a0,[DesktopData::MESSAGE_ADDRESS,a5]

    ; The resource, and the addresses of its trees.
    move.w #1,[a7]
    CallGem ShowBusy
    CallGem UseDesktopResource
    clr.w d6
    bra TestDialog
    NextDialog:
    move.w d6,[a7]
    move.l a5,d0
    move.w d6,d1
    asl.w #2,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::MENU_TREE,[a7]
    CallGem GetDesktopResource
    addq.l #4,a7
    addq.w #1,d6
    TestDialog:
    cmp.w #DESKTOP_DIALOG_COUNT,d6
    blt NextDialog

    ; DESKTOP.INF. Its answer is always 1, so that the Desktop doesn't end here.
    CallGem ReadDesktopFile
    tst.w d0
    bne HasSettings
    CallGem LeaveGem
    clr.w d0
    bra.w Return

    ; The menu bar. The lines of `View` can be chosen, but for the one between them, and `Save Desktop` can't be when
    ; there is no drive.
    HasSettings:
    CallGem StartObjects
    CallGem StartFolders
    clr.l -[a7]
    CallGem SelectWindow
    addq.l #4,a7
    move.w #1,[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    move.l [DesktopData::MENU_TREE,a5],[a7]
    CallGem UpdateMenu
    clr.w d6
    bra TestIfEnabled
    EnableNext:
    clr.w [a7]
    clr.w -[a7]
    move.w d6,-[a7]
    addi.w #MenuItem::ICONS,[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    addq.w #1,d6
    TestIfEnabled:
    cmp.w #7,d6
    blt EnableNext
    clr.w [a7]
    move.l #(MenuItem::BY_NAME - 1) << 16 | ObjectState::DISABLED,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    CallGem ReadDrives
    tst.w d0
    bne HasDrive
    clr.w [a7]
    move.l #MenuItem::SAVE_DESKTOP << 16 | ObjectState::DISABLED,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7

    ; At first it shows icons by their names.
    HasDrive:
    move.w #MenuItem::ICONS,[DesktopData::VIEW_CHOICE,a5]
    move.w #1,[a7]
    move.w [DesktopData::VIEW_CHOICE,a5],-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    move.w #MenuItem::BY_NAME,[DesktopData::SORT_CHOICE,a5]
    move.w #1,[a7]
    move.w [DesktopData::SORT_CHOICE,a5],-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    move.w #1,[DesktopData::ASKS_TO_COPY,a5]
    move.w #1,[DesktopData::ASKS_TO_DELETE,a5]

    ; The icons on the desktop, the tree that the AES draws behind the windows, and the windows of the last time.
    CallGem PlaceDesktopIcons
    move.w [DesktopData::AREA + Rectangle::HEIGHT,a5],[a7]
    move.l [DesktopData::AREA + Rectangle::Y,a5],-[a7]
    move.w [DesktopData::AREA,a5],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    clr.w [a7]
    move.w #1,-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a5],-[a7]
    move.w #WindowField::DESKTOP,-[a7]
    clr.w -[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    clr.l -[a7]
    CallGem SelectWindow
    addq.l #4,a7
    clr.w [DesktopData::CLICKED_WINDOW,a5]
    CallGem UseSettings
    move.l [DesktopData::MENU_TREE,a5],[Frame::MENU,a6]

    ; `Blitmode` tells whether there is a blitter. With one, the menu `Options` has two lines more, and else its links
    ; and its height leave them out.
    move.w #-1,[a7]
    move.w #BLITTER_CALL,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    move.w d0,d5
    btst #1,d5
    beq HasNoBlitter
    movea.l [Frame::MENU,a6],a0
    adda.l #OPTIONS_BOX * ScreenObject::SIZE + ScreenObject::LAST,a0
    move.w #MenuItem::BLITTER,[a0]
    movea.l [Frame::MENU,a6],a0
    adda.l #MenuItem::PRINT_SCREEN * ScreenObject::SIZE,a0
    move.w #MenuItem::LINE,[a0]
    move.w [LetterHeight],d0
    asl.w #3,d0
    movea.l [Frame::MENU,a6],a1
    adda.l #OPTIONS_BOX * ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w d0,[a1]
    move.w [DesktopData::SAVED_BLITTER_OR_CLICKS,a5],[DesktopData::BLITTER_OR_CLICKS,a5]
    move.w [DesktopData::BLITTER_OR_CLICKS,a5],[a7]
    move.w #MenuItem::BLITTER,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    move.w [DesktopData::BLITTER_OR_CLICKS,a5],[a7]
    move.w #XBIOS_BLITMODE,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    bra IsReady
    HasNoBlitter:
    movea.l [Frame::MENU,a6],a0
    adda.l #OPTIONS_BOX * ScreenObject::SIZE + ScreenObject::LAST,a0
    move.w #MenuItem::PRINT_SCREEN,[a0]
    movea.l [Frame::MENU,a6],a0
    adda.l #MenuItem::PRINT_SCREEN * ScreenObject::SIZE,a0
    move.w #OPTIONS_BOX,[a0]
    move.w [LetterHeight],d0
    muls #6,d0
    movea.l [Frame::MENU,a6],a1
    adda.l #OPTIONS_BOX * ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w d0,[a1]

    IsReady:

    ; Now the events: keys, clicks and messages.
    clr.w [a7]
    CallGem LockScreenAndYield
    moveq #GemEvent::KEY | GemEvent::BUTTON | GemEvent::MESSAGE,d4
    clr.w d5
    clr.w [a7]
    CallGem ShowBusy
    bra.w TestEnds
    NextEvent:
    move.l a6,[a7]
    addi.l #Frame::CLICKS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEY,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEYS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::BUTTONS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::MOUSE_Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::MOUSE_X,[a7]
    clr.l -[a7]
    move.l [DesktopData::MESSAGE_ADDRESS,a5],-[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.l #1 << 16 | 1,-[a7]
    move.w #2,-[a7]
    move.w d4,-[a7]
    CallGem WaitForEventsAndYield
    adda.l #56,a7
    move.w d0,[Frame::HAPPENED,a6]
    move.w #1,[a7]
    CallGem LockScreenAndYield

    ; The messages come first, then the keys, then the clicks.
    btst #4,[Frame::HAPPENED + 1,a6]
    beq MessageDone
    CallGem HandleMessage
    move.w d0,d5
    MessageDone:
    btst #0,[Frame::HAPPENED + 1,a6]
    beq KeyDone
    move.w [Frame::KEY,a6],[a7]
    CallGem HandleKey
    move.w d0,d5
    KeyDone:
    btst #1,[Frame::HAPPENED + 1,a6]
    beq ClickDone
    move.w [Frame::KEYS,a6],[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    move.w [Frame::MOUSE_Y,a6],-[a7]
    move.w [Frame::MOUSE_X,a6],-[a7]
    move.w [Frame::CLICKS,a6],-[a7]
    CallGem HandleClick
    addq.l #8,a7
    move.w d0,d5
    ClickDone:
    clr.w [a7]
    CallGem LockScreenAndYield
    TestEnds:
    tst.w d5
    beq.w NextEvent

    ; The end: DESKTOP.INF goes to the AES.
    CallGem KeepSettings
    clr.w [a7]
    CallGem WriteDesktopFile
    clr.w [a7]
    clr.l -[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    CallGem LeaveGem
    move.w d0,d7

    ; For another resolution, the drive C, or else A, becomes the current one, and <ReadsDesktopFile> says whether it
    ; can be read.
    tst.w [ChangesResolution]
    beq IsForProgram
    CallGem SetStartDrive
    CallGem ReadDrives
    tst.w d0
    beq IsOtherResolution
    CallGem CallDgetdrv
    move.w d0,[a7]
    addi.w #'A',[a7]
    CallGem CanUseDrive
    tst.w [GemdosFailed]
    beq CanReadIt
    clr.w [ReadsDesktopFile]
    bra IsOtherResolution
    CanReadIt:
    move.w #1,[ReadsDesktopFile]
    IsOtherResolution:
    clr.w d0
    bra Return
    bra Return
    IsForProgram:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.endif
