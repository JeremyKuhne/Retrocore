; retrocore: style=strict
;; TOS 1.04: THE DESKTOP
;;
;; The Desktop itself: what it does with menus, clicks, keys and messages, how it starts, and how it ends. Tos.asm
;; describes the system as a whole.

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
    beq DoSetMouseShapeAndYield
    move.w #2,-[a7]
    bra DoSetMouseShapeAndYield2
    DoSetMouseShapeAndYield:
    clr.w -[a7]
    DoSetMouseShapeAndYield2:
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Finds what belongs to an object on the desktop or in a window.
;; Out: d0 = the <InstalledItem>, or 0; at the last two arguments' addresses the <ListedFile>, a long that is 0 on the
;;   desktop, and, only when a record was found for a file, a word that isn't 0 for a program's own name and is 0 for
;;   its documents
.proc FindItemOfObject
    .enum Frame
        LOCALS = -$86
        PLACE = -$86
        PATH = -$82
        WINDOW_RECORD = -8
        NAME = -4
        WINDOW = 8
        OBJECT = $A
        FILE = $C
        IS_PROGRAM = $10
    .endenum
    ; A5: whether it is program. D6: the object. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.w [Frame::OBJECT,a6],d6
    movea.l [Frame::IS_PROGRAM,a6],a5
    suba.l a4,a4
    suba.l a3,a3

    ; The desktop's icons belong to a drive, the trash can or the cartridge.
    tst.w d7
    bne TestObject
    move.w d6,[a7]
    CallGem GetIconName
    move.l d0,[Frame::NAME,a6]
    move.l a5,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w d6,-[a7]
    move.l #1 << 16 | $FFFF,-[a7]
    CallGem FindInstalledItem
    adda.w #10,a7
    movea.l d0,a4
    bra.w Answer

    ; In a window it is the file that has the object.
    TestObject:
    cmp.w #-1,d6
    beq.w Answer
    move.w d7,[a7]
    CallGem FindDesktopWindow
    move.l d0,[Frame::WINDOW_RECORD,a6]
    movea.l [Frame::WINDOW_RECORD,a6],a0
    movea.l [DesktopWindow::FOLDER,a0],a0
    movea.l [FolderRecord::FILES,a0],a3
    bra DoCopyTextToEnd
    RepeatTestItem:
    cmp.w [ListedFile::ITEM,a3],d6
    beq DoCopyTextToEnd2
    movea.l [a3],a3
    DoCopyTextToEnd:
    move.l a3,d0
    bne RepeatTestItem
    DoCopyTextToEnd2:
    move.l a3,d0
    beq.w Answer

    ; Its whole path, in capitals, decides which pattern fits.
    pea [Frame::PATH,a6]
    movea.l [Frame::WINDOW_RECORD,a6],a0
    move.l [DesktopWindow::FOLDER,a0],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    CallGem FindFileName
    move.l d0,[Frame::PLACE,a6]
    movea.l [Frame::PLACE,a6],a0
    clr.b [a0]
    movea.l [Frame::PLACE,a6],a0
    cmpi.b #BACKSLASH,[-1,a0]
    bne SetPlace
    pea [Frame::PATH,a6]
    pea [ListedFile::NAME,a3]
    CallGem AppendText
    addq.l #8,a7
    SetPlace:
    lea [Frame::PATH,a6],a0
    move.l a0,[Frame::PLACE,a6]
    bra TestPlace
    RepeatDoToCapital:
    move.l [Frame::PLACE,a6],-[a7]
    movea.l [Frame::PLACE,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,-[a7]
    CallGem ToCapital
    addq.l #2,a7
    movea.l [a7]+,a0
    move.b d0,[a0]
    addq.l #1,[Frame::PLACE,a6]
    TestPlace:
    movea.l [Frame::PLACE,a6],a0
    tst.b [a0]
    bne RepeatDoToCapital
    move.l a5,[a7]
    pea [Frame::PATH,a6]
    move.w #-1,-[a7]
    btst #4,[ListedFile::ATTRIBUTES,a3]
    beq DoFindInstalledItem
    move.w #1,-[a7]
    bra DoFindInstalledItem2
    DoFindInstalledItem:
    clr.w -[a7]
    DoFindInstalledItem2:
    clr.w -[a7]
    CallGem FindInstalledItem
    adda.w #10,a7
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
    link a6,#Frame::LOCALS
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
    CallNearest EnableItems
    addq.l #8,a7
    clr.w d5
    clr.w d6
    bra.w DoFindNextSelected

    ; Each selected icon takes away what isn't for its kind.
    RepeatDoFindItemOfObject:
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::FILE,a6]
    move.w d6,-[a7]
    movea.l [DesktopState],a0
    move.w [DesktopData::WINDOW,a0],-[a7]
    CallNear FindItemOfObject
    adda.w #12,a7
    movea.l d0,a5
    move.w [InstalledItem::KIND,a5],d0
    bra TestIt
    ForFile:
    tst.w [Frame::IS_PROGRAM,a6]
    beq SetList
    move.l #OffForProgram,d0
    bra SetList2
    SetList:
    move.l #OffForFile,d0
    SetList2:
    move.l d0,[Frame::LIST,a6]
    bra DoEnableItems
    ForFolder:
    move.l #OffForFile,[Frame::LIST,a6]
    bra DoEnableItems
    ForCartridge:
    move.l #OffForCartridge,[Frame::LIST,a6]
    bra DoEnableItems
    ForDrive:
    move.w [InstalledItem::LETTER,a5],d0
    ext.w d0
    cmp.w #'B',d0
    ble SetList3
    move.l #OffForHardDisk,d0
    bra SetList4
    SetList3:
    move.l #OffForFloppy,d0
    SetList4:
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
    CallNear EnableItems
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
    beq SetList5
    move.l #WindowAndViewItems,d0
    bra SetList6
    SetList5:
    move.l #WindowItems,d0
    SetList6:
    move.l d0,[Frame::LIST,a6]
    move.l [Frame::LIST,a6],d0
    cmp.l #WindowAndViewItems,d0
    beq DoEnableItems2
    clr.w [a7]
    bra DoEnableItems3
    DoEnableItems2:
    move.w #1,[a7]
    DoEnableItems3:
    move.l [Frame::LIST,a6],-[a7]
    move.l d7,-[a7]
    CallNear EnableItems
    addq.l #8,a7

    ; In the cartridge there can't be a new folder.
    CallGem FindTopWindow
    move.l d0,[Frame::WINDOW,a6]
    tst.l [Frame::WINDOW,a6]
    beq TestCount
    movea.l [DesktopState],a0
    move.l [DesktopData::CARTRIDGE_NAME,a0],[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq SetEnables
    clr.w [Frame::ENABLES,a6]
    bra DoEnableItems4
    SetEnables:
    move.w #1,[Frame::ENABLES,a6]
    DoEnableItems4:
    move.w [Frame::ENABLES,a6],[a7]
    move.l #NewFolderItem,-[a7]
    move.l d7,-[a7]
    CallNear EnableItems
    addq.l #8,a7

    ; Some lines need one single icon.
    TestCount:
    cmp.w #1,d5
    beq Return
    tst.w d5
    beq SetList7
    move.l #OffForMany,d0
    bra SetList8
    SetList7:
    move.l #OffForNothing,d0
    SetList8:
    move.l d0,[Frame::LIST,a6]
    clr.w [a7]
    move.l [Frame::LIST,a6],-[a7]
    move.l d7,-[a7]
    CallNear EnableItems
    addq.l #8,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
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
    pea [DesktopData::ITEMS,a3]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,d6
    move.w [Frame::ITEM,a6],d0
    BranchOver bra, ByItem
    OpenChosen:
    tst.w d6
    beq Skip
    move.w d6,[a7]
    CallGem OpenSelected
    move.w d0,d7
    Skip:
    bra.w Answer
    ShowChosenInfo:
    tst.w d6
    beq Skip2
    move.w d6,[a7]
    CallGem ShowInfo
    move.w d0,d7
    Skip2:
    BranchOver bra, Answer
    MakeFolder:
    move.l a5,d0
    beq Skip3
    move.l a5,[a7]
    CallGem MakeNewFolder
    clr.w [a7]
    CallGem ClearSelection
    Skip3:
    bra Answer
    GoUp:
    move.l a5,d0
    beq Skip4
    move.w [DesktopData::WINDOW,a3],[a7]
    CallGem ClearSelection
    clr.w [a7]
    move.l a5,-[a7]
    CallGem CloseFolder
    addq.l #4,a7
    Skip4:
    bra Answer
    CloseTop:
    move.l a5,d0
    beq Skip5
    move.w [DesktopData::WINDOW,a3],[a7]
    CallGem ClearSelection
    move.w #1,[a7]
    move.l a5,-[a7]
    CallGem CloseFolder
    addq.l #4,a7
    Skip5:
    bra Answer
    Format:
    tst.w d6
    beq Skip6
    move.w d6,[a7]
    CallGem FormatDisk
    move.w d0,d7
    Skip6:
    bra Answer
    ByItem:
    sub.w #MenuItem::OPEN,d0
    cmp.w #MenuItem::FORMAT - MenuItem::OPEN,d0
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
    bne TestShowsText2
    cmp.w [DesktopData::SORT_ORDER,a5],d4
    beq Answer
    TestShowsText2:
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
        LOCALS = -$14
        UNUSED = -$14
        IS_PROGRAM = -$E
        FILE = -$C
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        ITEM = 8
    .endenum
    ; D6: the object. D7: whether the Desktop has to end.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    suba.l a5,a5
    clr.l [Frame::FILE,a6]
    clr.w [Frame::IS_PROGRAM,a6]
    movea.l [DesktopState],a4

    ; The rectangle isn't used. The first selected icon, if any, is what is installed.
    clr.w d7
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w [DesktopData::ROOT,a4],-[a7]
    pea [DesktopData::ITEMS,a4]
    CallGem GetPlaceInTree
    adda.w #22,a7
    clr.w [a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    pea [DesktopData::ITEMS,a4]
    CallGem FindNextSelected
    addq.l #6,a7
    move.w d0,d6
    tst.w d6
    beq UseItem
    pea [Frame::IS_PROGRAM,a6]
    pea [Frame::FILE,a6]
    move.w d6,-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallNear FindItemOfObject
    adda.w #12,a7
    movea.l d0,a5
    UseItem:
    move.w [Frame::ITEM,a6],d0
    bra.w ByItem
    InstallADrive:
    move.l a5,d0
    beq Skip
    move.l a5,[a7]
    CallGem InstallDrive
    tst.w d0
    beq Skip
    CallGem PlaceDesktopIcons
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    clr.w -[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    addq.l #8,a7
    Skip:
    bra.w Answer

    ; The top window's folder is read anew, as for the key `Esc`.
    InstallAProgram:
    move.l a5,d0
    beq Skip2
    tst.w [Frame::IS_PROGRAM,a6]
    beq Skip2
    move.l a5,[a7]
    move.l [Frame::FILE,a6],-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem InstallProgram
    addq.l #4,a7
    tst.w d0
    beq Skip2
    move.w #KEY_ESCAPE,[a7]
    CallNear HandleKey
    Skip2:
    bra.w Answer
    Choose:
    CallGem ChoosePreferences
    move.w d0,d7
    bra.w Answer
    Save:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::SAVE_DESKTOP,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    cmp.w #1,d0
    bne Skip3
    move.w #1,[a7]
    CallNear ShowBusy
    CallNear KeepSettings
    move.w #1,[a7]
    CallGem WriteDesktopFile
    clr.w [a7]
    CallNear ShowBusy
    Skip3:
    bra.w Answer
    Print:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::PRINT_SCREEN,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    cmp.w #1,d0
    bne Skip4
    move.w #1,[a7]
    CallNear ShowBusy
    CallGem PrintGemScreen
    clr.w [a7]
    CallNear ShowBusy
    Skip4:
    bra Answer

    ; The XBIOS's `Blitmode`.
    SwitchBlitter:
    tst.w [DesktopData::USES_BLITTER,a4]
    beq DoAskXbios
    clr.w [a7]
    bra DoAskXbios2
    DoAskXbios:
    move.w #1,[a7]
    DoAskXbios2:
    move.w #BLITTER_CALL,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    tst.w [DesktopData::USES_BLITTER,a4]
    beq SetUsesBlitter
    clr.w d0
    bra SetUsesBlitter2
    SetUsesBlitter:
    moveq #1,d0
    SetUsesBlitter2:
    move.w d0,[DesktopData::USES_BLITTER,a4]
    move.w [DesktopData::USES_BLITTER,a4],[a7]
    move.w #MenuItem::BLITTER,-[a7]
    move.l [DesktopData::MENU_TREE,a4],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    bra Answer
    ByItem:
    sub.w #MenuItem::INSTALL_DRIVE,d0
    cmp.w #MenuItem::BLITTER - MenuItem::INSTALL_DRIVE,d0
    bhi Answer
    asl.w #2,d0
    movea.w d0,a0
    adda.l #OptionsMenuRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Answer:
    move.w d7,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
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
    move.l [Frame::X,a6],-[a7]
    CallGem FindWindowAtAndYield
    addq.l #4,a7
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
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowArea
    addq.l #4,a7

    ; One click selects, and with the button still down the icons are dragged.
    cmpi.w #1,[Frame::CLICKS,a6]
    bne.w DoClickIcon
    clr.w [a7]
    move.l a3,-[a7]
    move.w [Frame::KEYS,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a4],-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallGem ClickIcon
    adda.w #18,a7
    pea [Frame::IGNORED,a6]
    pea [Frame::BUTTONS,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    CallGem ReadMouseStateAndYield
    adda.w #16,a7
    btst #0,[Frame::BUTTONS + 1,a6]
    beq Skip
    pea [Frame::TARGET,a6]
    move.l a3,-[a7]
    move.l [Frame::X,a6],-[a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a4],-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallGem DragIcons
    adda.w #20,a7
    move.w d0,d4
    cmp.w #-1,d4
    beq Skip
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
    Skip:
    bra DoUpdateMenu

    ; Two clicks open the icon.
    DoClickIcon:
    move.w #1,[a7]
    pea [Frame::AREA,a6]
    move.w [Frame::KEYS,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    move.w [DesktopData::ROOT,a4],-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a4],-[a7]
    move.w [DesktopData::WINDOW,a4],-[a7]
    CallGem ClickIcon
    adda.w #18,a7
    move.w #MenuItem::OPEN,[a7]
    CallNear ChooseFromFile
    move.w d0,[Frame::ENDS,a6]
    DoUpdateMenu:
    move.l [DesktopData::MENU_TREE,a4],[a7]
    CallNear UpdateMenu
    move.w [Frame::ENDS,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Handles a key: `Esc` has the disk of the top window's drive read anew.
;; Out: d0 = 0
.proc HandleKey
    .enum Frame
        LOCALS = -$A
        UNUSED = -$A
        RESULT = -6
        WINDOW = -4
        KEY = 8
    .endenum
    link a6,#Frame::LOCALS
    cmpi.w #KEY_ESCAPE,[Frame::KEY,a6]
    BranchOver bne, Answer
    CallGem FindTopWindow
    move.l d0,[Frame::WINDOW,a6]
    BranchOver beq, Answer
    move.l [Frame::WINDOW,a6],[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::CARTRIDGE_NAME,a0],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne DoRefreshSameFolder

    ; GEMDOS has to forget what it keeps of the disk. When that has gone well, the window is read.
    movea.l [Frame::WINDOW,a6],a0
    movea.l [DesktopWindow::FOLDER,a0],a0
    move.b [8,a0],d0
    ext.w d0
    move.w d0,[a7]
    CallGem CanUseDrive
    tst.w d0
    beq Skip
    move.w #1,[a7]
    CallNear ShowBusy
    movea.l [Frame::WINDOW,a6],a0
    movea.l [DesktopWindow::FOLDER,a0],a0
    move.b [8,a0],d0
    ext.w d0
    move.w d0,[a7]
    addi.w #-$41,[a7]
    CallGem RenewDisk
    move.w d0,[Frame::RESULT,a6]
    clr.w [a7]
    CallNear ShowBusy
    tst.w [Frame::RESULT,a6]
    bne Answer
    bra DoRefreshSameFolder
    Skip:
    bra Answer
    DoRefreshSameFolder:
    move.l [Frame::WINDOW,a6],[a7]
    CallGem RefreshSameFolder
    Answer:
    clr.w d0
    ReturnGem 0
.endproc

;; Does what a choice from the menus says.
;; Out: d0 = 1 when the Desktop has to end
.proc HandleMenu
    .enum Frame
        TITLE = 8
        ITEM = $A
    .endenum
    ; D4: the index. D5: whether the Desktop has to end. D6: the item. D7: the title.
    link a6,#0
    movem.l d3-d7/a5,-[a7]
    move.w [Frame::TITLE,a6],d7
    move.w [Frame::ITEM,a6],d6
    movea.l [DesktopState],a5
    clr.w d5
    move.w d7,d0
    bra.w TestIt

    ; The dialog about the Desktop, with the rainbow.
    RepeatTestItem:
    cmp.w #MenuItem::DESKTOP_INFO,d6
    bne Skip
    CallGem StartRainbow
    move.w #AboutDialog::OK,[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::ABOUT_TREE,a0],-[a7]
    CallGem RunDialogWithOneButton
    addq.l #4,a7
    CallGem StopRainbow
    Skip:
    bra.w DoSetMenuTitleAndYield
    RepeatDoChooseFromFile:
    move.w d6,[a7]
    CallNear ChooseFromFile
    move.w d0,d5
    bra.w DoSetMenuTitleAndYield

    ; After each choice, also one that changes nothing, the files of each window are sorted again, and all windows are
    ; drawn.
    RepeatDoChooseFromView:
    move.w d6,[a7]
    CallNear ChooseFromView
    move.w d0,d5
    move.w #1,[a7]
    CallNear ShowBusy
    clr.w d4
    bra TestIndex
    RepeatTestDesktopWindows:
    move.w d4,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    movea.l d0,a0
    tst.w [6,a0]
    beq StepIndex
    movea.l [DesktopWindows],a0
    move.w d4,d1
    muls #DesktopWindow::SIZE,d1
    movea.l [DesktopWindow::FOLDER,a0,d1.l],a0
    move.l [FolderRecord::FILES,a0],[a7]
    move.w #-1,-[a7]
    CallGem SortFiles
    addq.l #2,a7
    move.l d0,-[a7]
    movea.l [DesktopWindows],a0
    move.w d4,d1
    muls #DesktopWindow::SIZE,d1
    movea.l [DesktopWindow::FOLDER,a0,d1.l],a0
    move.l [a7]+,[FolderRecord::FILES,a0]
    StepIndex:
    addq.w #1,d4
    TestIndex:
    cmp.w #MOST_WINDOWS,d4
    blt RepeatTestDesktopWindows
    CallGem RefreshAllWindows
    clr.w [a7]
    CallNear ShowBusy
    bra DoSetMenuTitleAndYield
    RepeatDoChooseFromOptions:
    move.w d6,[a7]
    CallNear ChooseFromOptions
    move.w d0,d5
    bra DoSetMenuTitleAndYield
    TestIt:
    cmp.w #MenuItem::DESK,d0
    beq.w RepeatTestItem
    cmp.w #MenuItem::FILE,d0
    beq.w RepeatDoChooseFromFile
    cmp.w #MenuItem::VIEW,d0
    beq.w RepeatDoChooseFromView
    cmp.w #MenuItem::OPTIONS,d0
    beq RepeatDoChooseFromOptions
    DoSetMenuTitleAndYield:
    move.w #1,[a7]
    move.w d7,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem SetMenuTitleAndYield
    addq.l #6,a7
    move.w d5,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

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
    ; D6: whether it has new area. D7: whether the Desktop has to end.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [DesktopState],a4
    clr.w d6
    move.w d6,d7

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
    CallNear HandleMenu
    addq.l #4,a7
    move.w d0,d7
    bra.w TestNewArea
    Redraw:
    tst.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4]
    beq Skip
    move.l [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::WIDTH,a4],-[a7]
    move.l [DesktopData::MESSAGE + GemMessage::WORDS,a4],-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem RedrawPlace
    adda.w #10,a7
    Skip:
    bra.w TestNewArea
    BringToTop:
    clr.l [a7]
    clr.l -[a7]
    move.w #WindowField::TOP,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SetWindowFieldAndYield
    addq.l #8,a7
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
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
    CallNear ChooseFromFile
    bra.w TestNewArea
    FullSize:
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],[a7]
    CallGem ChangeWindowSize
    move.w #1,[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    moveq #1,d6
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
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    CallGem AlignPlace
    addq.l #8,a7
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::WIDTH,a4],[Frame::WIDTH,a6]
    move.w [DesktopData::MESSAGE + GemMessage::WORDS + Rectangle::HEIGHT,a4],[Frame::HEIGHT,a6]
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SetWindowFieldAndYield
    adda.w #10,a7
    cmpi.w #GemMessageKind::SIZE,[DesktopData::MESSAGE,a4]
    bne DoGetWindowFieldAndYield
    move.w #1,[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem SelectWindow
    addq.l #2,a7
    bra SetHasNewArea
    DoGetWindowFieldAndYield:
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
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
    adda.w #10,a7
    SetHasNewArea:
    moveq #1,d6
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
    tst.w d6
    beq ClearMessage
    pea [Frame::HEIGHT,a6]
    pea [Frame::WIDTH,a6]
    pea [Frame::Y,a6]
    pea [Frame::X,a6]
    move.w #WindowField::AREA,-[a7]
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
    move.w [DesktopData::MESSAGE + GemMessage::WINDOW,a4],[a7]
    CallGem FindDesktopWindow
    movea.l d0,a5
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    pea [DesktopWindow::AREA,a5]
    CallGem MakeRectangle
    adda.w #10,a7
    ClearMessage:
    clr.w [DesktopData::MESSAGE,a4]
    move.l [DesktopData::MENU_TREE,a4],[a7]
    CallNear UpdateMenu
    move.w d7,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Notes how the Desktop looks now, for DESKTOP.INF: the menus' choices and the windows.
.proc KeepSettings
    ; D6: the count. D7: the index.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    move.w [DesktopData::VIEW_CHOICE,a3],d0
    add.w #-$1B,d0
    move.w d0,[DesktopData::SAVED_VIEW,a3]
    move.w [DesktopData::SORT_CHOICE,a3],d0
    add.w #-$1E,d0
    move.w d0,[DesktopData::SAVED_SORT,a3]
    move.w [DesktopData::ASKS_TO_COPY,a3],[DesktopData::SAVED_ASKS_TO_COPY,a3]
    move.w [DesktopData::ASKS_TO_DELETE,a3],[DesktopData::SAVED_ASKS_TO_DELETE,a3]
    move.w [DesktopData::USES_BLITTER,a3],[DesktopData::SAVED_BLITTER,a3]
    move.w [DesktopData::OVERWRITES,a3],[DesktopData::SAVED_OVERWRITES,a3]
    .if TOS_VERSION >= $162
    move.w [DesktopData::UNUSED_SETTING,a3],[DesktopData::SAVED_UNUSED_SETTING,a3]
    move.w [NextResolution],[DesktopData::SAVED_RESOLUTION,a3]
    .else
    move.w [NextResolution],d0
    subq.w #1,d0
    move.w d0,[DesktopData::SAVED_RESOLUTION,a3]
    .endif

    ; The places of windows that aren't open.
    clr.w d7
    bra TestIndex
    RepeatUseWindowPlaces:
    move.w #Rectangle::SIZE,[a7]
    move.w d7,d0
    asl.w #3,d0
    ext.l d0
    add.l #WindowPlaces,d0
    move.l d0,-[a7]
    move.l a3,d0
    move.w d7,d1
    muls #SavedWindow::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::SAVED_WINDOWS,[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.w #1,d7
    TestIndex:
    cmp.w #MOST_WINDOWS,d7
    blt RepeatUseWindowPlaces

    ; The windows that are, from the lowest to the top.
    clr.w d6
    clr.w d7
    bra TestIndex2
    RepeatDoFindWindowByOrder:
    move.w d7,[a7]
    addq.w #1,[a7]
    CallGem FindWindowByOrder
    movea.l d0,a4
    tst.w [DesktopWindow::WINDOW,a4]
    beq StepIndex
    movea.l a3,a5
    move.w d6,d0
    muls #SavedWindow::SIZE,d0
    adda.l d0,a5
    adda.l #DesktopData::SAVED_WINDOWS,a5
    addq.w #1,d6
    pea [SavedWindow::AREA + Rectangle::HEIGHT,a5]
    pea [SavedWindow::AREA + Rectangle::WIDTH,a5]
    pea [SavedWindow::AREA + Rectangle::Y,a5]
    move.l a5,-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a4],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
    pea [SavedWindow::AREA + Rectangle::Y,a5]
    move.l a5,-[a7]
    CallGem AlignPlace
    addq.l #8,a7
    move.w [DesktopWindow::COLUMN,a4],[SavedWindow::COLUMN,a5]
    move.w [DesktopWindow::ROW,a4],[SavedWindow::ROW,a5]
    move.w [DesktopWindow::ITEM,a4],[SavedWindow::ITEM,a5]
    pea [SavedWindow::PATH,a5]
    move.l [DesktopWindow::FOLDER,a4],-[a7]
    addq.l #FolderRecord::PATH,[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    StepIndex:
    addq.w #1,d7
    TestIndex2:
    cmp.w #MOST_WINDOWS,d7
    blt RepeatDoFindWindowByOrder

    ; The others are empty.
    bra TestCount
    RepeatClearPath:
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
    blt RepeatClearPath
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
    CallNear ChooseFromView
    move.w [DesktopData::SAVED_SORT,a3],[a7]
    addi.w #MenuItem::BY_NAME,[a7]
    CallNear ChooseFromView
    move.w [DesktopData::SAVED_ASKS_TO_COPY,a3],[DesktopData::ASKS_TO_COPY,a3]
    move.w [DesktopData::SAVED_ASKS_TO_DELETE,a3],[DesktopData::ASKS_TO_DELETE,a3]
    move.w [DesktopData::SAVED_BLITTER,a3],[DesktopData::USES_BLITTER,a3]
    move.w [DesktopData::SAVED_OVERWRITES,a3],[DesktopData::OVERWRITES,a3]
    .if TOS_VERSION >= $162
    move.w [DesktopData::SAVED_UNUSED_SETTING,a3],[DesktopData::UNUSED_SETTING,a3]
    .endif
    move.w #1,[a7]
    move.w #3,-[a7]
    CallGem SetClickSpeedAndYield
    addq.l #2,a7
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
    BranchOver beq, StepIndex
    move.w [SavedWindow::COLUMN,a5],[DesktopWindow::COLUMN,a4]
    move.w [SavedWindow::ROW,a5],[DesktopWindow::ROW,a4]
    pea [Frame::KIND,a6]
    pea [Frame::NAME,a6]
    pea [DesktopData::TEXT,a3]
    pea [Frame::DRIVE,a6]
    pea [SavedWindow::PATH,a5]
    CallGem TakePathApart
    adda.w #20,a7
    pea [SavedWindow::AREA + Rectangle::Y,a5]
    move.l a5,-[a7]
    CallGem AlignPlace
    addq.l #8,a7
    pea [DesktopData::TEXT,a3]
    move.w [Frame::DRIVE,a6],-[a7]
    CallGem OpenPath
    addq.l #6,a7
    tst.w [GemdosFailed]
    bne GiveWindowBack
    move.w [Frame::DRIVE,a6],[a7]
    CallGem CanUseDrive
    tst.w d0
    beq GiveWindowBack
    move.l a5,[a7]
    pea [Frame::KIND,a6]
    pea [Frame::NAME,a6]
    pea [DesktopData::TEXT,a3]
    move.w [Frame::DRIVE,a6],-[a7]
    move.w [SavedWindow::ITEM,a5],-[a7]
    move.w #1,-[a7]
    move.l a4,-[a7]
    CallGem ShowFolder
    adda.w #22,a7
    bra StepIndex
    GiveWindowBack:
    move.l a4,[a7]
    CallGem FreeWindow
    StepIndex:
    addq.w #1,d7
    TestIndex:
    cmp.w #MOST_WINDOWS,d7
    blt.w RepeatTestPath
    CallNear KeepSettings
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Runs the Desktop: takes memory, reads its resource and DESKTOP.INF, draws the screen, and handles events until it has
;; to end for a program or another resolution.
;; Out: d0 = 0 when GEM starts again in another resolution, else 1
.proc RunDesktop
    .enum Frame
        LOCALS = -$4E
        UNUSED = -$4E
        CLICKS = -$18
        KEY = -$16
        KEYS = -$14
        BUTTONS = -$12
        MOUSE_Y = -$10
        MOUSE_X = -$E
        MENU = -$C
        RIGHT = -8
        WIDTH = -6
        X = -4
        HAPPENED = -2
    .endenum
    ; A5: <DesktopData>. D4: the events. D5: whether to end.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]

    ; Memory for <DesktopData>, <DesktopBuffer> and the <DesktopWindow> records.
    move.l #DesktopData::SIZE,[a7]
    CallGem CallMalloc
    move.l d0,[DesktopState]
    move.l [DesktopState],[a7]
    clr.w -[a7]
    move.w #DesktopData::SIZE,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l #DESKTOP_BUFFER_BYTES,[a7]
    CallGem CallMalloc
    move.l d0,[DesktopBuffer]
    move.l #4 * DesktopWindow::SIZE,[a7]
    CallGem CallMalloc
    move.l d0,[DesktopWindows]
    movea.l [DesktopState],a5
    CallGem StartDesktopGlobals
    move.w #1,[a7]
    CallGem LockScreenAndYield

    ; How large the desktop is, and the inside of a window that fills it.
    pea [DesktopData::AREA + Rectangle::HEIGHT,a5]
    pea [DesktopData::AREA + Rectangle::WIDTH,a5]
    pea [DesktopData::AREA + Rectangle::Y,a5]
    pea [DesktopData::AREA,a5]
    move.w #WindowField::WORK_AREA,-[a7]
    clr.w -[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
    pea [DesktopData::FULL_AREA + Rectangle::HEIGHT,a5]
    pea [DesktopData::FULL_AREA + Rectangle::WIDTH,a5]
    pea [DesktopData::FULL_AREA + Rectangle::Y,a5]
    pea [DesktopData::FULL_AREA,a5]
    move.l [DesktopData::AREA + Rectangle::WIDTH,a5],-[a7]
    move.l [DesktopData::AREA,a5],-[a7]
    move.l #1 << 16 | $FFFF,-[a7]
    CallGem FindWindowSizeAndYield
    adda.w #28,a7
    lea [DesktopData::PROGRAM,a5],a0
    move.l a0,[DesktopData::PROGRAM_ADDRESS,a5]
    lea [DesktopData::COMMAND,a5],a0
    move.l a0,[DesktopData::COMMAND_ADDRESS,a5]
    lea [DesktopData::MESSAGE,a5],a0
    move.l a0,[DesktopData::MESSAGE_ADDRESS,a5]

    ; The resource, and the addresses of its trees.
    move.w #1,[a7]
    CallNear ShowBusy
    move.l #DesktopGlobals,[a7]
    move.w #1,-[a7]
    CallGem ChooseResource
    addq.l #2,a7
    pea [DesktopData::CARTRIDGE_NAME,a5]
    move.l #TEXT_RESOURCE << 16 | DesktopText::CARTRIDGE,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    clr.w d6
    bra TestIndex
    DoFindResourceAndYield:
    move.l a5,d0
    move.w d6,d1
    asl.w #2,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::MENU_TREE,[a7]
    move.w d6,-[a7]
    clr.w -[a7]
    CallGem FindResourceAndYield
    addq.l #4,a7
    addq.w #1,d6
    TestIndex:
    cmp.w #16,d6
    blt DoFindResourceAndYield

    ; DESKTOP.INF. Its answer is always 1, so that the Desktop doesn't end here.
    CallGem ReadDesktopFile
    tst.w d0
    bne DoStartObjects
    CallGem LeaveGem
    clr.w d0
    bra.w Return

    ; The menu bar. The lines of `View` can be chosen, but for the one between them, and so can't be the one above
    ; `Blitter` when there is no drive.
    DoStartObjects:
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
    CallNear UpdateMenu
    clr.w d6
    bra TestIndex2
    RepeatDoChangeObject:
    clr.l -[a7]
    move.w d6,-[a7]
    addi.w #MenuItem::ICONS,[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ChangeObject
    adda.w #10,a7
    addq.w #1,d6
    TestIndex2:
    cmp.w #7,d6
    blt RepeatDoChangeObject
    clr.w [a7]
    move.l #(MenuItem::BY_NAME - 1) << 16 | ObjectState::DISABLED,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    CallGem ReadDrives
    tst.w d0
    bne SetViewChoice
    clr.w [a7]
    move.l #MenuItem::LINE << 16 | ObjectState::DISABLED,-[a7]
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

    ; The icons on the desktop, the tree that the AES draws behind the windows, and the windows of the last time.
    CallGem PlaceDesktopIcons
    move.l [DesktopData::AREA + Rectangle::WIDTH,a5],-[a7]
    move.l [DesktopData::AREA,a5],-[a7]
    clr.w -[a7]
    CallGem RedrawPlace
    adda.w #10,a7
    clr.w [a7]
    move.w #1,-[a7]
    move.l [DesktopData::ITEMS_ADDRESS,a5],-[a7]
    move.w #WindowField::DESKTOP,-[a7]
    clr.w -[a7]
    CallGem SetWindowFieldAndYield
    adda.w #10,a7
    clr.l -[a7]
    CallGem SelectWindow
    addq.l #4,a7
    clr.w [DesktopData::CLICKED_WINDOW,a5]
    CallNear UseSettings

    ; `Blitmode` tells whether there is a blitter. With one, the menu `Options` has two lines more, and else its links
    ; and its height leave them out.
    move.l [DesktopData::MENU_TREE,a5],[Frame::MENU,a6]
    move.w #-1,[a7]
    move.w #BLITTER_CALL,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    move.w d0,d5
    btst #1,d5
    beq SetIndex
    movea.l [Frame::MENU,a6],a0
    adda.l #MenuItem::OPTIONS_MENU * ScreenObject::SIZE + ScreenObject::LAST,a0
    move.w #MenuItem::BLITTER,[a0]
    movea.l [Frame::MENU,a6],a0
    adda.l #MenuItem::PRINT_SCREEN * ScreenObject::SIZE + ScreenObject::NEXT,a0
    move.w #MenuItem::LINE,[a0]
    move.w [LetterHeight],d0
    asl.w #3,d0
    movea.l [Frame::MENU,a6],a1
    adda.l #MenuItem::OPTIONS_MENU * ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w d0,[a1]
    move.w [DesktopData::SAVED_BLITTER,a5],[DesktopData::USES_BLITTER,a5]
    move.w [DesktopData::USES_BLITTER,a5],[a7]
    move.w #MenuItem::BLITTER,-[a7]
    move.l [DesktopData::MENU_TREE,a5],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    move.w [DesktopData::USES_BLITTER,a5],[a7]
    move.w #XBIOS_BLITMODE,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    bra SetIndex2
    SetIndex:
    movea.l [Frame::MENU,a6],a0
    adda.l #MenuItem::OPTIONS_MENU * ScreenObject::SIZE + ScreenObject::LAST,a0
    move.w #MenuItem::PRINT_SCREEN,[a0]
    movea.l [Frame::MENU,a6],a0
    adda.l #MenuItem::PRINT_SCREEN * ScreenObject::SIZE + ScreenObject::NEXT,a0
    move.w #MenuItem::OPTIONS_MENU,[a0]
    move.w [LetterHeight],d0
    muls #6,d0
    movea.l [Frame::MENU,a6],a1
    adda.l #MenuItem::OPTIONS_MENU * ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w d0,[a1]

    ; A menu that would reach the screen's right edge or go over it is moved to the left.
    SetIndex2:
    clr.w d6
    bra.w Skip
    NextMenu:
    movea.w d6,a0
    adda.l a0,a0
    adda.l #MenuFirstLines,a0
    move.w [a0],d7
    move.w d7,d0
    addq.w #1,d6
    tst.w d0
    beq DoLockScreenAndYield
    subq.w #1,d7
    pea [Frame::WIDTH,a6]
    pea [Frame::X,a6]
    move.w d7,-[a7]
    move.l [Frame::MENU,a6],-[a7]
    CallGem FindObjectPlaceAndYield
    adda.w #14,a7
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::MENU,a6],d0
    add.l #ScreenObject::WIDTH,d0
    movea.l d0,a0
    move.w [a0],[Frame::WIDTH,a6]
    move.w [Frame::X,a6],d0
    add.w [Frame::WIDTH,a6],d0
    move.w d0,[Frame::RIGHT,a6]
    move.w [DesktopData::AREA + Rectangle::WIDTH,a5],d0
    cmp.w [Frame::RIGHT,a6],d0
    bgt Skip
    move.w [Frame::X,a6],d0
    sub.w [Frame::RIGHT,a6],d0
    add.w [DesktopData::AREA + Rectangle::WIDTH,a5],d0
    sub.w [LetterWidth],d0
    move.w d0,[Frame::X,a6]
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::MENU,a6],d0
    add.l #ScreenObject::X,d0
    movea.l d0,a0
    move.w [Frame::X,a6],[a0]
    Skip:
    bra.w NextMenu

    ; Now the events: keys, clicks and messages.
    DoLockScreenAndYield:
    clr.w [a7]
    CallGem LockScreenAndYield
    moveq #GemEvent::KEY | GemEvent::BUTTON | GemEvent::MESSAGE,d4
    clr.w d5
    clr.w [a7]
    CallNear ShowBusy
    bra.w TestEnds
    NextEvent:
    pea [Frame::CLICKS,a6]
    pea [Frame::KEY,a6]
    pea [Frame::KEYS,a6]
    pea [Frame::BUTTONS,a6]
    pea [Frame::MOUSE_Y,a6]
    pea [Frame::MOUSE_X,a6]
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
    adda.w #60,a7
    move.w d0,[Frame::HAPPENED,a6]
    move.w #1,[a7]
    CallGem LockScreenAndYield

    ; The messages come first, then the keys, then the clicks.
    btst #4,[Frame::HAPPENED + 1,a6]
    beq TestHappened
    CallNear HandleMessage
    move.w d0,d5
    TestHappened:
    btst #0,[Frame::HAPPENED + 1,a6]
    beq TestHappened2
    move.w [Frame::KEY,a6],[a7]
    CallNear HandleKey
    move.w d0,d5
    TestHappened2:
    btst #1,[Frame::HAPPENED + 1,a6]
    beq DoLockScreenAndYield2
    move.w [Frame::KEYS,a6],[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    move.w [Frame::MOUSE_Y,a6],-[a7]
    move.w [Frame::MOUSE_X,a6],-[a7]
    move.w [Frame::CLICKS,a6],-[a7]
    CallNear HandleClick
    addq.l #8,a7
    move.w d0,d5
    DoLockScreenAndYield2:
    clr.w [a7]
    CallGem LockScreenAndYield
    TestEnds:
    tst.w d5
    beq.w NextEvent

    ; The end: DESKTOP.INF goes to the AES, and the memory is given back.
    CallNear KeepSettings
    clr.w [a7]
    CallGem WriteDesktopFile
    clr.w [a7]
    clr.l -[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    clr.w d6
    bra TestIndex3
    RepeatTestFiles:
    movea.l a5,a0
    move.w d6,d1
    muls #FolderRecord::SIZE,d1
    adda.l d1,a0
    tst.l [DesktopData::FOLDERS + FolderRecord::FILES,a0]
    beq SetFiles
    movea.l a5,a0
    move.w d6,d1
    muls #FolderRecord::SIZE,d1
    adda.l d1,a0
    move.l [DesktopData::FOLDERS + FolderRecord::FILES,a0],[a7]
    CallGem CallMfree, CallMfree2
    SetFiles:
    movea.l a5,a0
    move.w d6,d1
    muls #FolderRecord::SIZE,d1
    adda.l d1,a0
    move.l #0,[DesktopData::FOLDERS + FolderRecord::FILES,a0]
    addq.w #1,d6
    TestIndex3:
    cmp.w #5,d6
    blt RepeatTestFiles
    CallGem LeaveGem
    moveq #1,d7

    ; For another resolution, the drive C, or else A, becomes the current one, and <ReadsDesktopFile> says whether it
    ; can be read.
    tst.w [ChangesResolution]
    beq DoCallMfree
    CallGem SetStartDrive
    CallGem ReadDrives
    tst.w d0
    beq SetObject
    CallGem CallDgetdrv
    move.w d0,[a7]
    addi.w #65,[a7]
    CallGem CanUseDrive
    move.w d0,[ReadsDesktopFile]
    SetObject:
    clr.w d7
    DoCallMfree:
    move.l [DesktopBuffer],[a7]
    CallGem CallMfree, CallMfree2
    move.l [DesktopState],[a7]
    CallGem CallMfree, CallMfree2
    move.l [DesktopWindows],[a7]
    CallGem CallMfree, CallMfree2
    move.w d7,d0
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc
