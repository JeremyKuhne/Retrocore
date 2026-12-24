; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE MENUS AND KEYS OF THE DESKTOP
;;
;; What the menu items and the keys do, and what the AES's messages do. Tos.asm describes the system as a whole.

;; Writes a menu item's key into its text, or takes it from there.
;; In: a7 = the stack, with the return address, the index in <MenuKeyItems>, a word
.proc ShowMenuKey
    .enum Frame
        LOCALS = -4
        TREE = -4
        INDEX = 8
    .endenum
    ; D7: the length of the text. A5: the text.
    link a6,#Frame::LOCALS

    ; Where does the item's text end?
    movem.l d6-d7/a5,-[a7]
    move.l [DesktopMenu],[Frame::TREE,a6]
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    movea.l #MenuKeyItems,a1
    move.w [0,a0,a1.l],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    movea.l [ScreenObject::DETAILS,a0],a5
    move.l a5,[a7]
    CallGem MeasureText
    move.w d0,d7
    movea.w [Frame::INDEX,a6],a0
    movea.l #MenuKeys,a1
    tst.b [0,a0,a1.l]
    beq NoKey

    ; Put `[ ]` at its end, and the key between the brackets.
    move.l a5,d0
    move.w d7,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    subq.l #3,[a7]
    move.l #MenuKeyFrame,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    movea.l #MenuKeys,a1
    movea.w [Frame::INDEX,a6],a2
    adda.l a2,a1
    move.b [a1],[-2,a0]
    bra Return
    NoKey:
    move.l a5,d0
    move.w d7,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    subq.l #3,[a7]
    move.l #NoMenuKey,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Writes the keys into the texts of all menu items.
.proc ShowMenuKeys
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestIfAll
    ShowNext:
    move.w d7,[a7]
    CallNear ShowMenuKey
    addq.w #1,d7
    TestIfAll:
    cmp.w #MENU_KEYS,d7
    blt ShowNext
    ReturnGem SAVED_D7
.endproc

;; Looks for a key in a table.
;; In: a7 = the stack, with the return address, the key, a word; the address of the table, which ends with a 0; and that
;;   for the index, a word
;; Out: d0 = 1, or 0
.proc FindKey
    .enum Frame
        KEY = 8
        TABLE = $A
        INDEX = $E
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestIfEnd
    TestKey:
    movea.l [Frame::TABLE,a6],a0
    movea.w d7,a1
    adda.l a1,a1
    move.w [0,a0,a1.l],d0
    cmp.w [Frame::KEY,a6],d0
    bne NextKeyOfTable
    movea.l [Frame::INDEX,a6],a0
    move.w d7,[a0]
    moveq #1,d0
    bra Return
    bra TestIfEnd
    NextKeyOfTable:
    addq.w #1,d7
    TestIfEnd:
    movea.l [Frame::TABLE,a6],a0
    movea.w d7,a1
    adda.l a1,a1
    tst.w [0,a0,a1.l]
    bne TestKey
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Enables the menu items that can be used now, and disables the others.
.proc EnableMenuItems
    .enum Frame
        LOCALS = -$C
        PATH = -$C
        KIND = -8
        IS_ENABLED = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    CallGem FindSelectedPlace
    CallGem FindSelection

    ; The items that need a window.
    movea.l [FirstDesktopWindow],a0
    cmpi.w #-1,[DesktopWindow::HANDLE,a0]
    bne HasWindow
    clr.w d0
    bra KeepHasWindow
    HasWindow:
    moveq #1,d0
    KeepHasWindow:
    move.w d0,[Frame::IS_ENABLED,a6]
    clr.w d7
    bra TestIfAllForWindow
    EnableNext:
    move.w [Frame::IS_ENABLED,a6],[a7]
    movea.w d7,a0
    adda.l a0,a0
    movea.l #WindowMenuItems,a1
    move.w [0,a0,a1.l],-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7
    addq.w #1,d7
    TestIfAllForWindow:
    movea.w d7,a0
    adda.l a0,a0
    movea.l #WindowMenuItems,a1
    tst.w [0,a0,a1.l]
    bne EnableNext

    ; The items that need a selection.
    clr.w d7
    tst.w [HasSelection]
    beq NoSelection
    move.w #1,[Frame::IS_ENABLED,a6]
    cmpi.w #1,[SelectionIsInWindow]
    bne SelectionKnown
    moveq #1,d7
    SelectionKnown:
    bra BeginSelection
    NoSelection:
    clr.w [Frame::IS_ENABLED,a6]
    BeginSelection:
    bra TestIfAllForSelection
    EnableNextForSelection:
    move.w [Frame::IS_ENABLED,a6],[a7]
    movea.w d7,a0
    adda.l a0,a0
    movea.l #SelectionMenuItems,a1
    move.w [0,a0,a1.l],-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7
    addq.w #1,d7
    TestIfAllForSelection:
    movea.w d7,a0
    adda.l a0,a0
    movea.l #SelectionMenuItems,a1
    tst.w [0,a0,a1.l]
    bne EnableNextForSelection

    ; Deleting and installing need something with a path: a file, a folder or a drive.
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    move.w d0,[Frame::IS_ENABLED,a6]
    move.w [Frame::IS_ENABLED,a6],[a7]
    move.w #MenuItem::DELETE,-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7
    move.w [Frame::IS_ENABLED,a6],[a7]
    move.w #MenuItem::INSTALL_PROGRAM,-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7

    ; To bring up the lowest window takes two of them. The search and the information need one, or a selection.
    clr.w [Frame::IS_ENABLED,a6]
    CallGem GetTopWindow
    tst.l d0
    beq EnableRaise
    CallGem GetNextWindow
    tst.l d0
    beq EnableSearch
    move.w #1,[Frame::IS_ENABLED,a6]
    EnableSearch:
    move.w #1,[a7]
    move.w #MenuItem::SEARCH,-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7
    move.w #1,[a7]
    move.w #MenuItem::SHOW_INFO,-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7
    EnableRaise:
    move.w [Frame::IS_ENABLED,a6],[a7]
    move.w #MenuItem::BOTTOM_TO_TOP,-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7

    ; The blitter or the caches, and printing the screen, which only works with the ST's resolutions.
    clr.w [a7]
    CallGem SetCacheItem
    cmpi.w #RESOLUTIONS_TO_PRINT,[NextResolution]
    bgt CannotPrint
    move.w #1,[a7]
    bra EnablePrint
    CannotPrint:
    clr.w [a7]
    EnablePrint:
    move.w #MenuItem::PRINT_SCREEN,-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem EnableMenuItemAndYield
    addq.l #6,a7
    ReturnGem SAVED_D7
.endproc

;; Selects all items of the top window that its pattern allows.
.proc SelectAllItems
    .enum Frame
        LOCALS = -$E
        PATTERN = -$E
    .endenum
    ; D7: the item. A5: the address of the <DesktopWindow>. A4: that of the items.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    CallGem GetTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq Return
    CallGem DeselectIcons
    movea.l [DesktopWindow::ITEMS,a5],a4
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem FindNameInPath
    addq.l #4,a7
    move.l d0,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w d7
    bra TestIfAll
    TestItem:
    move.l a4,d0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #FolderItem::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq NextItem
    movea.l a4,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    move.w #1,[FolderItem::STATE,a0]
    NextItem:
    addq.w #1,d7
    TestIfAll:
    cmp.w [DesktopWindow::ITEM_COUNT,a5],d7
    blt TestItem

    ; Have the window show it.
    move.l a5,[a7]
    CallGem RenewWindow
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Does what a key asks for: starts the program of a function key, chooses a menu item, changes the resolution, opens or
;; shows a drive, moves a window's content, prints a window, shows the help, ends the selection, or reads a window's
;; folder again.
;; In: a7 = the stack, with the return address, the key, a word
.proc HandleKey
    .enum Frame
        LOCALS = -$2C
        PROGRAM = -$2C
        INDEX = -$24
        PATTERN = -$22
        MESSAGE = -$14
        WINDOW_HANDLE = -$E
        STEP = -$C
        KEY = 8
    .endenum
    ; D7: the character. A5: the address of the <DesktopWindow>.
    link a6,#Frame::LOCALS

    ; Does the key start a program?
    movem.l d6-d7/a5,-[a7]
    move.w [Frame::KEY,a6],[a7]
    CallGem FindProgramByKey
    move.l d0,[Frame::PROGRAM,a6]
    beq TestMenus
    move.l #NoLabel,[a7]
    clr.w -[a7]
    clr.l -[a7]
    movea.l [Frame::PROGRAM,a6],a0
    move.l [InstalledProgram::PATH,a0],-[a7]
    CallGem StartFile
    adda.l #10,a7
    bra.w Return

    ; Is it one of the menus' keys? Small letters count as capitals.
    TestMenus:
    CallGem GetTopWindowAgain
    movea.l d0,a5
    move.w [Frame::KEY,a6],[a7]
    CallGem ToCapital
    move.w d0,d7
    clr.w [Frame::INDEX,a6]
    bra.w TestIfAllMenuKeys
    TestMenuKey:
    movea.w [Frame::INDEX,a6],a0
    movea.l #MenuKeys,a1
    tst.b [0,a0,a1.l]
    beq.w NextMenuKey
    movea.w [Frame::INDEX,a6],a0
    movea.l #MenuKeys,a1
    move.b [0,a0,a1.l],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    cmp.w d7,d0
    bne NextMenuKey
    move.w [Frame::INDEX,a6],d0
    bra ChooseMenu
    InFileMenu:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    movea.l #MenuKeyItems,a1
    move.w [0,a0,a1.l],[a7]
    CallNear ChooseFileItem
    bra.w Return
    InViewMenu:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    movea.l #MenuKeyItems,a1
    move.w [0,a0,a1.l],[a7]
    CallNear ChooseView
    bra.w Return
    InOptionsMenu:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    movea.l #MenuKeyItems,a1
    move.w [0,a0,a1.l],[a7]
    CallNear ChooseOption
    bra.w Return
    bra NoMenu
    ChooseMenu:
    cmp.w #MENU_KEYS - 1,d0
    bhi NoMenu
    asl.w #2,d0
    movea.w d0,a0
    adda.l #MenuKeyRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    NoMenu:
    bra TestResolution
    NextMenuKey:
    addq.w #1,[Frame::INDEX,a6]
    TestIfAllMenuKeys:
    cmpi.w #MENU_KEYS,[Frame::INDEX,a6]
    blt.w TestMenuKey

    ; Is it a key for another resolution that the monitor has?
    TestResolution:
    move.l a6,[a7]
    addi.l #Frame::INDEX,[a7]
    move.l #ResolutionKeys,-[a7]
    move.w [Frame::KEY,a6],-[a7]
    CallNear FindKey
    addq.l #6,a7
    tst.w d0
    beq TestDriveKey
    movea.w [Frame::INDEX,a6],a0
    movea.l #ResolutionsAllowed,a1
    tst.b [0,a0,a1.l]
    beq TestDriveKey
    move.w [Frame::INDEX,a6],[a7]
    addq.w #1,[a7]
    CallGem SetNextResolution
    tst.w d0
    beq TestDriveKey
    move.w #EndReason::RESOLUTION,[EndReasonNow]
    bra.w Return

    ; Does it open a window for a drive?
    TestDriveKey:
    move.l a6,[a7]
    addi.l #Frame::INDEX,[a7]
    move.l #DriveKeys,-[a7]
    move.w [Frame::KEY,a6],-[a7]
    CallNear FindKey
    addq.l #6,a7
    tst.w d0
    beq TestWindowDrive
    move.l a5,d0
    beq ShowDrive
    move.w #1,[a7]
    move.l a5,-[a7]
    CallGem DeselectWindow
    addq.l #4,a7
    ShowDrive:
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l #DrivePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w [Frame::INDEX,a6],d0
    add.w #'A',d0
    move.b d0,[Frame::PATTERN,a6]
    move.w #1,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    clr.w -[a7]
    CallGem OpenWindowFor
    addq.l #6,a7
    bra.w Return

    ; Does it show a drive in the top window?
    TestWindowDrive:
    move.l a6,[a7]
    addi.l #Frame::INDEX,[a7]
    move.l #WindowDriveKeys,-[a7]
    move.w [Frame::KEY,a6],-[a7]
    CallNear FindKey
    addq.l #6,a7
    tst.w d0
    beq.w TestScroll
    move.w [Frame::INDEX,a6],[a7]
    addi.w #'A',[a7]
    CallGem IsDriveAllowed
    tst.w d0
    beq.w TestScroll
    move.l a5,d0
    beq.w WithoutWindow

    ; Put the drive's root into the window's path, with the pattern that it had.
    move.l [DesktopWindow::ITEM_PATH,a5],[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem FindNameInPath
    addq.l #4,a7
    move.l d0,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [DesktopWindow::PATH,a5],[a7]
    move.l #DrivePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w [Frame::INDEX,a6],d0
    add.w #'A',d0
    movea.l [DesktopWindow::PATH,a5],a1
    move.b d0,[a1]
    move.l [DesktopWindow::PATH,a5],[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    clr.w [a7]
    move.l a5,-[a7]
    CallGem ReadFolderAgain
    addq.l #4,a7
    tst.w d0
    bne WindowDriveDone

    ; It failed: take the old path again. Nothing comes here, as <ReadFolderAgain> gives 1 when it doesn't look at the
    ; disk.
    move.l [DesktopWindow::PATH,a5],[a7]
    move.l [DesktopWindow::ITEM_PATH,a5],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    WindowDriveDone:
    bra.w Return
    bra TestScroll
    WithoutWindow:
    bra.w ShowDrive

    ; Does it move the window's content? Then it does what the message `WM_ARROWED` does.
    TestScroll:
    move.l a5,d0
    beq TestPrint
    move.l a6,[a7]
    addi.l #Frame::INDEX,[a7]
    move.l #ScrollKeys,-[a7]
    move.w [Frame::KEY,a6],-[a7]
    CallNear FindKey
    addq.l #6,a7
    tst.w d0
    beq TestPrint
    move.w #GemMessageKind::STEP,[Frame::MESSAGE,a6]
    move.w [DesktopWindow::HANDLE,a5],[Frame::WINDOW_HANDLE,a6]
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l #ScrollKeySteps,a0
    move.w [a0],[Frame::STEP,a6]
    move.l a6,[a7]
    addi.l #Frame::MESSAGE,[a7]
    CallNear StepWindow
    bra Return

    ; `>` prints the window's list.
    TestPrint:
    cmp.w #'>',d7
    bne TestHelp
    CallGem PrintTopWindow
    bra Return

    ; Help shows two dialogs.
    TestHelp:
    cmpi.w #HELP_KEY,[Frame::KEY,a6]
    bne TestReturn
    move.w #-1,[a7]
    move.w #DesktopTree::HELP,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    cmp.w #HelpDialog::OK,d0
    bne HelpDone
    move.w #-1,[a7]
    move.w #DesktopTree::MORE_HELP,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    HelpDone:
    bra Return

    ; Return ends the selection.
    TestReturn:
    cmp.w #RETURN,d7
    bne TestEscape
    CallGem DeselectAllWindows
    CallGem DeselectIcons

    ; Escape reads the window's folder again.
    TestEscape:
    cmp.w #ESCAPE,d7
    bne Return
    move.l a5,d0
    beq Return
    move.w #1,[a7]
    move.l a5,-[a7]
    CallGem ReadFolderAgain
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Asks for the pattern that the files in a window have to fit.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc SetFileMask
    .enum Frame
        LOCALS = -$2A
        OLD_PATTERN = -$2A
        PATTERN = -$1C
        FIELD = -$E
        WINDOW = 8
    .endenum
    ; A5: the address of the <DesktopWindow>. A4: the dialog's tree.
    link a6,#Frame::LOCALS

    ; Show the pattern that is in the path.
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w #DesktopTree::FILE_MASK,[a7]
    CallGem GetTree
    movea.l d0,a4
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem CopyItemName
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::OLD_PATTERN,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.w #MaskDialog::PATTERN,-[a7]
    move.l a4,-[a7]
    CallGem SetNameField
    addq.l #6,a7
    clr.w [a7]
    move.w #DesktopTree::FILE_MASK,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    cmp.w #MaskDialog::OK,d0
    bne.w Return

    ; Take the new one, and all files when there is none.
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.w #MaskDialog::PATTERN,-[a7]
    move.l a4,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FIELD,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    tst.b [Frame::PATTERN,a6]
    bne TestIfChanged
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l #AllFilesPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    TestIfChanged:
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l a6,-[a7]
    addi.l #Frame::OLD_PATTERN,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne Return

    ; Read the folder with it.
    move.l [DesktopWindow::PATH,a5],[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    clr.w [a7]
    move.l a5,-[a7]
    CallGem ReadFolderAgain
    addq.l #4,a7
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Moves a window's content for a click on an arrow or beside a slider. For an arrow, it goes on while the button is
;; held.
;; In: a7 = the stack, with the return address, the address of the <GemMessage>
.proc StepWindow
    .enum Frame
        LOCALS = -6
        MOUSE_Y = -6
        KEYS = -4
        BUTTONS = -2
        MESSAGE = 8
    .endenum
    ; D7: what to do. A5: the address of the <DesktopWindow>.
    link a6,#Frame::LOCALS

    ; What is to be done, and which window is it?
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],d7
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WINDOW,a0],[a7]
    CallGem FindWindow
    movea.l d0,a5
    move.l a5,d0
    beq.w Finish
    move.w d7,d0
    bra.w ChooseStep

    ; A page is as many lines as the window shows.
    PageUpOrDown:
    cmp.w #ScrollStep::PAGE_DOWN,d7
    bne PageUp
    move.w #1,[a7]
    bra ScrollPage
    PageUp:
    clr.w [a7]
    ScrollPage:
    move.w [DesktopWindow::ROWS_SHOWN,a5],-[a7]
    move.l a5,-[a7]
    CallGem ScrollLines
    addq.l #6,a7
    bra.w Finish

    ; Line by line, as long as the button is held.
    OnRow:
    cmp.w #ScrollStep::ROW_UP,d7
    bne RowDown
    clr.w [a7]
    bra ScrollRow
    RowDown:
    move.w #1,[a7]
    ScrollRow:
    move.w #1,-[a7]
    move.l a5,-[a7]
    CallGem ScrollLines
    addq.l #6,a7
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    tst.w [Frame::BUTTONS,a6]
    bne OnRow
    bra.w Finish
    PageLeftOrRight:
    cmp.w #ScrollStep::PAGE_LEFT,d7
    bne PageRight
    move.w #3,[a7]
    bra ScrollPageAcross
    PageRight:
    move.w #2,[a7]
    ScrollPageAcross:
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],-[a7]
    move.l a5,-[a7]
    CallGem ScrollColumns
    addq.l #6,a7
    bra Finish
    OnColumn:
    cmp.w #ScrollStep::COLUMN_LEFT,d7
    bne ColumnRight
    move.w #3,[a7]
    bra ScrollColumn
    ColumnRight:
    move.w #2,[a7]
    ScrollColumn:
    move.w #1,-[a7]
    move.l a5,-[a7]
    CallGem ScrollColumns
    addq.l #6,a7
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    CallGem ReadMouseStateAndYield
    adda.l #12,a7
    tst.w [Frame::BUTTONS,a6]
    bne OnColumn
    bra Finish
    bra Finish
    ChooseStep:
    cmp.w #ScrollStep::COLUMN_RIGHT,d0
    bhi Finish
    asl.w #2,d0
    movea.w d0,a0
    adda.l #StepRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Finish:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Handles the items of the menu "Options".
;; In: a7 = the stack, with the return address, the item, a word
.proc ChooseOption
    .enum Frame
        LOCALS = -$1A
        PATH = -$1A
        NAME = -$16
        FILE = -6
        KIND = -4
        ANSWER = -2
        ITEM = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.w [Frame::ITEM,a6],d0
    bra.w ChooseItem

    ; The selection tells whether it is about the desktop's icons or those in the windows; without one, ask.
    OnInstallIcon:
    tst.w [HasSelection]
    beq AskWhichIcon
    tst.w [SelectionIsInWindow]
    beq ForDesktop
    bra ForWindows
    AskWhichIcon:
    move.w #DesktopText::WHICH_ICON,[a7]
    CallGem ShowPlainAlert
    move.w d0,[Frame::ANSWER,a6]
    cmpi.w #2,[Frame::ANSWER,a6]
    bne TestForDesktop
    ForWindows:
    CallGem InstallWindowIcon
    TestForDesktop:
    cmpi.w #1,[Frame::ANSWER,a6]
    bne InstallIconDone
    ForDesktop:
    CallGem InstallIcon
    InstallIconDone:
    bra.w OnLine
    OnInstallProgram:
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    tst.w d0
    beq InstallProgramDone
    CallGem InstallApplication
    InstallProgramDone:
    bra.w OnLine
    OnInstallDevices:
    CallGem InstallDevices
    bra.w OnLine
    OnRemoveIcon:
    CallGem RemoveIcons
    bra.w OnLine
    OnPreferences:
    CallGem SetPreferences
    bra.w OnLine

    ; Ask for the settings file, from drive C when there is one.
    OnReadSettings:
    move.l #CommandText,[a7]
    move.l #SettingsPattern,-[a7]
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
    move.l #SettingsFile + 3,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l #SettingsTitle,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l #CommandText,-[a7]
    CallGem AskForFileName
    adda.l #12,a7
    tst.w [Frame::KIND,a6]
    beq.w ReadSettingsDone

    ; Read it.
    move.w #1,[a7]
    CallGem ShowBusy
    move.l #CommandText,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    .if TOS_VERSION >= $206
    clr.w [a7]
    .else
    move.w #2,[a7]
    .endif
    move.l #CommandText,-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::FILE,a6]
    tst.w [Frame::FILE,a6]
    ble.w FileNotFound

    ; The settings have to start with `#a`.
    move.l #SettingLines,[a7]
    clr.w -[a7]
    move.w #SETTINGS_ROOM,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l #SettingLines,[a7]
    move.l #SETTINGS_ROOM,-[a7]
    move.w [Frame::FILE,a6],-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    move.w [Frame::FILE,a6],[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    cmpi.b #'#',[SettingLines]
    bne WrongFile
    cmpi.b #'a',[SettingLines + 1]
    bne WrongFile

    ; Give them to the shell, and end the Desktop, which then starts with them and keeps this path.
    move.w #SETTINGS_ROOM,[a7]
    move.l #SettingLines,-[a7]
    CallGem PutDesktopTextAndYield
    addq.l #4,a7
    move.w #EndReason::SETTINGS,[EndReasonNow]
    CallGem WaitForDesktopEvent
    move.l #SettingsPath,[a7]
    move.l #CommandText,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra SettingsRead
    WrongFile:
    move.w #DesktopText::BAD_SETTINGS,[a7]
    CallGem ShowPlainAlert
    SettingsRead:
    bra EndBusy
    FileNotFound:
    move.w #DesktopText::NOT_FOUND,[a7]
    move.l #CommandText,-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    ReadSettingsDone:
    bra.w OnLine
    OnConfiguration:
    CallNear ConfigureDesktop
    bra.w OnLine
    OnSaveDesktop:
    move.w #DesktopText::SAVE_DESKTOP,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    bne SaveDone
    move.w #1,[a7]
    CallGem WriteSettings
    SaveDone:
    bra.w OnLine
    OnPrintScreen:
    movea.l [DesktopMenu],a0
    btst #3,[MenuItem::PRINT_SCREEN * ScreenObject::SIZE + ScreenObject::STATE + 1,a0] ; <ObjectState::DISABLED>
    bne PrintDone
    move.w #DesktopText::PRINT_SCREEN,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    bne PrintDone
    move.w #1,[a7]
    CallGem ShowBusy
    CallGem PrintGemScreen
    clr.w [a7]
    CallGem ShowBusy
    PrintDone:
    bra OnLine

    ; The caches of a 68030, or else the blitter: turn them the other way.
    OnCache:
    cmpi.w #30,[ProcessorNumber]
    beq TurnCaches
    tst.w [BlitterIsOn]
    beq TurnBlitterOn
    clr.w d0
    bra KeepBlitter
    TurnBlitterOn:
    moveq #1,d0
    KeepBlitter:
    move.w d0,[BlitterIsOn]
    bra SetItem
    TurnCaches:
    tst.w [UsesCaches]
    beq TurnCachesOn
    clr.w d0
    bra KeepCaches
    TurnCachesOn:
    moveq #1,d0
    KeepCaches:
    move.w d0,[UsesCaches]
    SetItem:
    move.w #1,[a7]
    CallGem SetCacheItem
    bra OnLine
    bra OnLine
    ChooseItem:
    sub.w #MenuItem::INSTALL_ICON,d0
    cmp.w #MenuItem::CACHE - MenuItem::INSTALL_ICON,d0
    bhi OnLine
    asl.w #2,d0
    movea.w d0,a0
    adda.l #OptionsMenuRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    OnLine:
    ReturnGem SAVED_A5
.endproc

;; Handles the items of the menu "View", and puts the check marks there.
;; In: a7 = the stack, with the return address, the item, a word
.proc ChooseView
    .enum Frame
        LOCALS = -8
        GROUP = -4
        CHOICE = -2
        ITEM = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::ITEM,a6],d0
    bra.w ChooseItem
    OnColors:
    CallGem SetColorsAndStyles
    bra.w Return
    OnSizeToFit:
    tst.w [FitsToWindow]
    beq FitToWindow
    clr.w d0
    bra KeepFits
    FitToWindow:
    moveq #1,d0
    KeepFits:
    move.w d0,[FitsToWindow]
    move.w #1,[a7]
    clr.w -[a7]
    CallGem RenewAllWindows
    addq.l #2,a7
    bra.w MarkFits
    OnIcons:
    clr.w [Frame::CHOICE,a6]
    bra UseView
    OnText:
    move.w #1,[Frame::CHOICE,a6]

    ; Icons or text: draw the windows again when it is another choice.
    UseView:
    clr.w [Frame::GROUP,a6]
    move.w [Frame::CHOICE,a6],d0
    cmp.w [ShowsText],d0
    beq.w MarkChoice
    move.w [Frame::CHOICE,a6],[ShowsText]
    move.w #1,[a7]
    clr.w -[a7]
    CallGem RenewAllWindows
    addq.l #2,a7
    bra MarkChoice
    OnByName:
    clr.w [Frame::CHOICE,a6]
    bra SetOrder
    OnByDate:
    move.w #1,[Frame::CHOICE,a6]
    bra SetOrder
    OnBySize:
    move.w #SortOrder::BYTES,[Frame::CHOICE,a6]
    bra SetOrder
    OnByKind:
    move.w #SortOrder::KIND,[Frame::CHOICE,a6]
    bra SetOrder
    OnUnsorted:
    move.w #SortOrder::NONE,[Frame::CHOICE,a6]

    ; The order: sort them again when it is another one.
    SetOrder:
    move.w #3,[Frame::GROUP,a6]
    move.w [Frame::CHOICE,a6],d0
    cmp.w [SortsBy],d0
    beq MarkChoice
    move.w [Frame::CHOICE,a6],[SortsBy]
    clr.w [a7]
    move.w [SortsBy],-[a7]
    CallGem RenewAllWindows
    addq.l #2,a7
    bra MarkChoice
    bra MarkChoice
    ChooseItem:
    sub.w #MenuItem::ICONS,d0
    cmp.w #MenuItem::COLORS - MenuItem::ICONS,d0
    bhi MarkChoice
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ViewMenuRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; Take the mark from the items of the group, and give it to the one that was chosen.
    MarkChoice:
    bra TestIfAll
    Unmark:
    clr.w [a7]
    movea.w [Frame::GROUP,a6],a0
    adda.l a0,a0
    movea.l #ViewMenuItems,a1
    move.w [0,a0,a1.l],-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    addq.w #1,[Frame::GROUP,a6]
    TestIfAll:
    movea.w [Frame::GROUP,a6],a0
    adda.l a0,a0
    movea.l #ViewMenuItems,a1
    tst.w [0,a0,a1.l]
    bne Unmark
    move.w #1,[a7]
    move.w [Frame::ITEM,a6],-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    MarkFits:
    move.w [FitsToWindow],[a7]
    move.w #MenuItem::SIZE_TO_FIT,-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem CheckMenuItemAndYield
    addq.l #6,a7
    Return:
    ReturnGem 0
.endproc

;; Handles the items of the menu "File".
;; In: a7 = the stack, with the return address, the item, a word
.proc ChooseFileItem
    .enum Frame
        LOCALS = -$2C
        PATH = -$2C
        DRIVE = -$28
        NAME = -$24
        FIELD = -$16
        KIND = -8
        ANSWER = -6
        TREE = -4
        ITEM = 8
    .endenum
    ; A5: the address of the top window's <DesktopWindow>, or 0.
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    CallGem GetTopWindowAgain
    movea.l d0,a5
    move.w [Frame::ITEM,a6],d0
    bra.w ChooseItem

    ; Without a selection, ask for a command.
    OnOpen:
    tst.w [HasSelectedObject]
    beq AskForCommand
    move.l [WindowOfSelection],[a7]
    move.w [ObjectIsInWindow],-[a7]
    move.w [SelectedObject],-[a7]
    CallGem OpenItem
    addq.l #4,a7
    bra OpenDone
    AskForCommand:
    CallGem RunCommand
    OpenDone:
    bra.w Return
    OnShowInfo:
    CallGem ShowInformation
    bra.w Return

    ; It needs a selection or a window.
    OnSearch:
    tst.w [HasSelection]
    bne AskForSearch
    CallGem GetTopWindow
    tst.l d0
    beq.w SearchDone

    ; Ask for the name.
    AskForSearch:
    move.w #DesktopTree::SEARCH,[a7]
    CallGem GetTree
    move.l d0,[Frame::TREE,a6]
    move.l #NoLabel,[a7]
    move.w #SearchDialog::NAME,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #SearchDialog::NAME,[a7]
    move.w #DesktopTree::SEARCH,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    cmp.w #SearchDialog::OK,d0
    bne SearchDone
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.w #SearchDialog::NAME,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FIELD,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    tst.b [Frame::NAME,a6]
    beq SearchDone
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    CallGem SearchItems
    SearchDone:
    bra.w Return

    ; An icon of the desktop is either taken away, or what it stands for is deleted.
    OnDelete:
    movea.l [DesktopMenu],a0
    btst #3,[MenuItem::DELETE * ScreenObject::SIZE + ScreenObject::STATE + 1,a0] ; <ObjectState::DISABLED>
    bne DeleteDone
    .if TOS_VERSION >= $206
    tst.w [HasSelection]
    beq DeleteDone
    tst.w [SelectionIsInWindow]
    .else
    tst.l [WindowOfSelection]
    .endif
    bne Delete
    move.w #DesktopText::REMOVE_OR_DELETE,[a7]
    CallGem ShowPlainAlert
    move.w d0,[Frame::ANSWER,a6]
    cmpi.w #1,[Frame::ANSWER,a6]
    bne TestIfCancelled
    CallGem RemoveIcons
    bra.w Return
    TestIfCancelled:
    cmpi.w #3,[Frame::ANSWER,a6]
    beq.w Return
    Delete:
    clr.w [a7]
    move.l #NoLabel,-[a7]
    CallGem HandleSelection
    addq.l #4,a7
    DeleteDone:
    bra.w Return
    OnNewFolder:
    move.l a5,d0
    beq NewFolderDone
    move.l a5,[a7]
    CallGem MakeFolder
    NewFolderDone:
    bra.w Return
    OnClose:
    move.l a5,d0
    beq CloseDone
    move.l a5,[a7]
    CallGem CloseFolder
    CloseDone:
    bra.w Return
    OnCloseWindow:
    CallGem CloseTopWindow
    bra.w Return
    OnBottomToTop:
    CallGem RaiseLowestWindow
    bra.w Return
    OnSelectAll:
    CallNear SelectAllItems
    bra.w Return
    OnFileMask:
    move.l a5,d0
    beq FileMaskDone
    move.l a5,[a7]
    CallNear SetFileMask
    FileMaskDone:
    bra.w Return

    ; Is one of the floppy drives selected? Without one, it is drive A.
    OnFormat:
    move.l #FirstDrive,[Frame::DRIVE,a6]
    tst.w [HasSelection]
    beq Format
    tst.w [SelectionIsInWindow]
    bne Format
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    bra TestIfMore
    TestDrive:
    cmpi.w #DesktopKind::DRIVE,[Frame::KIND,a6]
    bne NextDrive
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'A',[a0]
    beq TakeDrive
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'B',[a0]
    bne NextDrive
    TakeDrive:
    move.l [Frame::PATH,a6],[Frame::DRIVE,a6]
    bra Format
    NextDrive:
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem GetNextSelected
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    TestIfMore:
    tst.w [Frame::ANSWER,a6]
    bne TestDrive
    Format:
    clr.w [a7]
    move.l [Frame::DRIVE,a6],-[a7]
    CallGem RunDiskDialog
    addq.l #4,a7
    CallGem DeselectIcons
    bra Return
    bra Return
    ChooseItem:
    sub.w #MenuItem::OPEN,d0
    cmp.w #MenuItem::FORMAT - MenuItem::OPEN,d0
    bhi Return
    asl.w #2,d0
    movea.w d0,a0
    adda.l #FileMenuRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Handles the choice of a menu item.
;; In: a7 = the stack, with the return address, the address of the <GemMessage>
.proc HandleMenu
    .enum Frame
        MESSAGE = 8
    .endenum
    link a6,#-4

    ; Which menu is it?
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WINDOW,a0],d0
    bra ChooseMenu

    ; The dialog about the Desktop.
    InDesktopMenu:
    clr.w [a7]
    move.w #DesktopTree::ABOUT,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    bra EndMenu
    InFileMenu:
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],[a7]
    CallNear ChooseFileItem
    bra EndMenu

    ; <ChooseView> sorts or draws the windows again only when a choice changes something.
    InViewMenu:
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],[a7]
    CallNear ChooseView
    bra EndMenu
    InOptionsMenu:
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],[a7]
    CallNear ChooseOption
    bra EndMenu
    bra EndMenu
    ChooseMenu:
    cmp.w #MenuItem::DESK,d0
    beq InDesktopMenu
    cmp.w #MenuItem::FILE,d0
    beq InFileMenu
    cmp.w #MenuItem::VIEW,d0
    beq InViewMenu
    cmp.w #MenuItem::OPTIONS,d0
    beq InOptionsMenu

    ; Show the menu's title without the selection.
    EndMenu:
    move.w #1,[a7]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WINDOW,a0],-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem SetMenuTitleAndYield
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Handles a message of the AES.
;; In: a7 = the stack, with the return address, the address of the <GemMessage>
.proc HandleMessage
    .enum Frame
        LOCALS = -$16
        PLACE = -$16
        AREA = -$12
        AREA_Y = -$10
        AREA_WIDTH = -$E
        AREA_HEIGHT = -$C
        COLUMNS = -4
        IS_SMALLER = -2
        MESSAGE = 8
    .endenum
    ; D7: the window's number. A5: the address of its <DesktopWindow>. A4: its tree.
    link a6,#Frame::LOCALS

    ; The menu.
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::MESSAGE,a6],a0
    cmpi.w #GemMessageKind::MENU_CHOSEN,[a0]
    bne TestWindow
    move.l [Frame::MESSAGE,a6],[a7]
    CallNear HandleMenu
    bra.w Return

    ; The other messages are about a window.
    TestWindow:
    move.l [Frame::MESSAGE,a6],d0
    addq.l #8,d0
    move.l d0,[Frame::PLACE,a6]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WINDOW,a0],d7
    move.w d7,[a7]
    CallGem FindWindow
    movea.l d0,a5
    move.l a5,d0
    beq.w Return
    movea.l [DesktopWindow::TREE,a5],a4
    movea.l [Frame::MESSAGE,a6],a0
    move.w [a0],d0
    bra ChooseForAny
    Redraw:
    clr.w [a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.w d7,-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    bra.w Return

    ; Bring the window to the top.
    ToTop:
    CallGem DeselectAllWindows
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #WindowField::TOP,-[a7]
    move.w d7,-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.l a5,[a7]
    CallGem PutWindowOnTop
    bra.w Return
    bra TestIfOnTop
    ChooseForAny:
    tst.w d0
    beq Redraw
    cmp.w #GemMessageKind::REDRAW,d0
    beq Redraw
    cmp.w #GemMessageKind::TO_TOP,d0
    beq ToTop
    cmp.w #$1D,d0
    beq ToTop

    ; The messages that are left are only for the window on top.
    TestIfOnTop:
    CallGem GetTopWindowAgain
    movea.l d0,a0
    clr.w d0
    move.w [DesktopWindow::HANDLE,a0],d0
    cmp.w d7,d0
    bne.w Return
    movea.l [Frame::MESSAGE,a6],a0
    move.w [a0],d0
    bra.w ChooseForTop
    OnClose:
    move.l a5,[a7]
    CallGem CloseFolder
    bra.w Return
    OnStep:
    move.l [Frame::MESSAGE,a6],[a7]
    CallNear StepWindow
    bra.w Return
    OnSlideAcross:
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],[a7]
    move.l a5,-[a7]
    CallGem MoveSliderX
    addq.l #4,a7
    bra.w Return
    OnSlideDown:
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],[a7]
    move.l a5,-[a7]
    CallGem MoveSliderY
    addq.l #4,a7
    bra.w Return

    ; Take the new place as far as it fits, and move the objects with it.
    OnMove:
    move.l [Frame::MESSAGE,a6],[a7]
    addq.l #GemMessage::WORDS,[a7]
    CallGem FitOnScreen
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS + Rectangle::HEIGHT,a0],[a7]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS + Rectangle::WIDTH,a0],-[a7]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS + Rectangle::Y,a0],-[a7]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],d0
    sub.w [DesktopWindow::AREA,a5],d0
    add.w d0,[ScreenObject::X,a4]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS + Rectangle::Y,a0],d0
    sub.w [DesktopWindow::AREA + Rectangle::Y,a5],d0
    add.w d0,[ScreenObject::Y,a4]
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA,[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; Ask the AES where the inside is now.
    move.l [Frame::MESSAGE,a6],[a7]
    addi.l #GemMessage::WORDS + Rectangle::HEIGHT,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addi.l #GemMessage::WORDS + Rectangle::WIDTH,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addi.l #GemMessage::WORDS + Rectangle::Y,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addq.l #GemMessage::WORDS,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowFieldAndYield
    adda.l #16,a7
    move.l a5,[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    bra.w Return

    ; As large as the desktop, or back when it is so already.
    OnFullSize:
    move.l [Frame::MESSAGE,a6],[a7]
    addi.l #GemMessage::WORDS + Rectangle::HEIGHT,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addi.l #GemMessage::WORDS + Rectangle::WIDTH,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addi.l #GemMessage::WORDS + Rectangle::Y,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addq.l #GemMessage::WORDS,[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowFieldAndYield

    ; The box shrinks to the size before.
    adda.l #16,a7
    move.l #DesktopSpace,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addq.l #GemMessage::WORDS,[a7]
    CallGem IsSameRectangle
    addq.l #4,a7
    tst.w d0
    beq.w ToFullSize
    move.l [Frame::MESSAGE,a6],[a7]
    addi.l #GemMessage::WORDS + Rectangle::HEIGHT,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addi.l #GemMessage::WORDS + Rectangle::WIDTH,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addi.l #GemMessage::WORDS + Rectangle::Y,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    addq.l #GemMessage::WORDS,[a7]
    move.w #WindowField::AREA_BEFORE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowFieldAndYield
    adda.l #16,a7
    move.w [DesktopSpace + Rectangle::HEIGHT],[a7]
    move.w [DesktopSpace + Rectangle::WIDTH],-[a7]
    move.w [DesktopSpace + Rectangle::Y],-[a7]
    move.w [DesktopSpace],-[a7]
    movea.l [Frame::PLACE,a6],a0
    move.w [Rectangle::HEIGHT,a0],-[a7]
    movea.l [Frame::PLACE,a6],a0
    move.w [Rectangle::WIDTH,a0],-[a7]
    movea.l [Frame::PLACE,a6],a0
    move.w [Rectangle::Y,a0],-[a7]
    movea.l [Frame::PLACE,a6],a0
    move.w [a0],-[a7]
    move.w #2,-[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    bra.w OnSize

    ; The box grows from the window's middle.
    ToFullSize:
    move.l [Frame::PLACE,a6],[a7]
    move.l #DesktopSpace,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    CallGem FindRectangleMiddle
    addq.l #4,a7
    movea.l [Frame::PLACE,a6],a0
    move.w [Rectangle::HEIGHT,a0],[a7]
    movea.l [Frame::PLACE,a6],a0
    move.w [Rectangle::WIDTH,a0],-[a7]
    movea.l [Frame::PLACE,a6],a0
    move.w [Rectangle::Y,a0],-[a7]
    movea.l [Frame::PLACE,a6],a0
    move.w [a0],-[a7]
    move.w [Frame::AREA_HEIGHT,a6],-[a7]
    move.w [Frame::AREA_WIDTH,a6],-[a7]
    move.w [Frame::AREA_Y,a6],-[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.w #1,-[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7

    ; Take the new size, and ask where the inside is.
    OnSize:
    move.l [Frame::MESSAGE,a6],[a7]
    addq.l #GemMessage::WORDS,[a7]
    CallGem FitOnScreen
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS + Rectangle::HEIGHT,a0],[a7]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS + Rectangle::WIDTH,a0],-[a7]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS + Rectangle::Y,a0],-[a7]
    movea.l [Frame::MESSAGE,a6],a0
    move.w [GemMessage::WORDS,a0],-[a7]
    move.w #WindowField::AREA,-[a7]
    move.w d7,-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA,[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a4,[a7]
    addi.l #ScreenObject::HEIGHT,[a7]
    move.l a4,-[a7]
    addi.l #ScreenObject::WIDTH,[a7]
    move.l a4,-[a7]
    addi.l #ScreenObject::Y,[a7]
    move.l a4,-[a7]
    addi.l #ScreenObject::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowFieldAndYield

    ; A window that has only become smaller isn't drawn by the AES.
    adda.l #16,a7
    clr.w [Frame::IS_SMALLER,a6]
    move.w [ScreenObject::WIDTH,a4],d0
    cmp.w [DesktopWindow::INSIDE + Rectangle::WIDTH,a5],d0
    bge TestShorter
    move.w [ScreenObject::HEIGHT,a4],d0
    cmp.w [DesktopWindow::INSIDE + Rectangle::HEIGHT,a5],d0
    bgt TestShorter
    move.w #1,[Frame::IS_SMALLER,a6]
    TestShorter:
    move.w [ScreenObject::HEIGHT,a4],d0
    cmp.w [DesktopWindow::INSIDE + Rectangle::HEIGHT,a5],d0
    bge KeepInside
    move.w [ScreenObject::WIDTH,a4],d0
    cmp.w [DesktopWindow::INSIDE + Rectangle::WIDTH,a5],d0
    bgt KeepInside
    move.w #1,[Frame::IS_SMALLER,a6]

    ; Keep it, and set the title and the sliders for it.
    KeepInside:
    move.l a5,[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    move.l a4,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a5,[a7]
    CallGem SetWindowTitle
    tst.w [Frame::IS_SMALLER,a6]
    beq LayOut
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],[Frame::COLUMNS,a6]
    LayOut:
    tst.w [FitsToWindow]
    beq SetWindowSliders
    move.l a5,[a7]
    CallGem LayOutWindow
    SetWindowSliders:
    move.l a5,[a7]
    CallGem SetSliders
    tst.w [FitsToWindow]
    beq SizeDone
    tst.w [Frame::IS_SMALLER,a6]
    beq SizeDone

    ; With another number of columns, draw all of it.
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],d0
    cmp.w [Frame::COLUMNS,a6],d0
    beq SizeDone
    clr.w [a7]
    move.l #DesktopSpace,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    SizeDone:
    bra Return
    NoSuchMessage:
    bra Return
    bra Return
    ChooseForTop:
    sub.w #GemMessageKind::CLOSE,d0
    cmp.w #GemMessageKind::MOVE - GemMessageKind::CLOSE,d0
    bhi NoSuchMessage
    asl.w #2,d0
    movea.w d0,a0
    adda.l #MessageRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Waits for clicks, keys and messages, and handles them until <EndReasonNow> is set.
.proc RunDesktop
    .enum Frame
        LOCALS = -$22
        MESSAGE = -$1E
        MOUSE_Y = -$E
        MOUSE_X = -$C
        CLICKS = -$A
        BUTTONS = -8
        KEY = -6
        KEYS = -4
        EVENTS = -2
        EVENT_BITS = -1
    .endenum
    link a6,#Frame::LOCALS
    clr.w [EndReasonNow]
    bra.w TestIfEnded

    ; What can be chosen now, and are the settings to be kept?
    NextEvents:
    CallNear EnableMenuItems
    CallGem SaveSettings

    ; Wait for a key, for up to two clicks of the left button, or for a message.
    move.l a6,[a7]
    addi.l #Frame::CLICKS,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    addi.l #Frame::MOUSE_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::MOUSE_X,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l a6,-[a7]
    addi.l #Frame::MESSAGE,[a7]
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
    move.w #GemEvent::KEY | GemEvent::BUTTON | GemEvent::MESSAGE,-[a7]
    CallGem WaitForEventsAndYield
    adda.l #56,a7
    move.w d0,[Frame::EVENTS,a6]
    move.w #1,[a7]
    CallGem LockScreenAndYield

    ; The events: messages, clicks and keys.
    btst #4,[Frame::EVENT_BITS,a6] ; <GemEvent::MESSAGE>
    beq TestButton
    move.l a6,[a7]
    addi.l #Frame::MESSAGE,[a7]
    CallNear HandleMessage
    TestButton:
    btst #1,[Frame::EVENT_BITS,a6] ; <GemEvent::BUTTON>
    beq TestKey
    move.w [Frame::MOUSE_Y,a6],[a7]
    move.w [Frame::MOUSE_X,a6],-[a7]
    move.w [Frame::KEYS,a6],-[a7]
    move.w [Frame::CLICKS,a6],-[a7]
    CallGem ClickItem
    addq.l #6,a7
    TestKey:
    btst #0,[Frame::EVENT_BITS,a6] ; <GemEvent::KEY>
    beq EndEvents
    move.w [Frame::KEY,a6],[a7]
    CallNear HandleKey
    EndEvents:
    clr.w [a7]
    CallGem LockScreenAndYield
    TestIfEnded:
    tst.w [EndReasonNow]
    beq.w NextEvents
    ReturnGem 0
.endproc

;; Adds up all free memory: takes all pieces, and gives them back.
;; Out: d0 = the number of bytes
.proc CountFreeMemory
    .enum Frame
        LOCALS = -8
        PIECE = -8
        SUM = -4
    .endenum
    ; A5: the first piece. A4: the piece. A3: the piece before.
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    clr.l [Frame::SUM,a6]
    suba.l a5,a5
    bra TakeNext

    ; Take the largest piece, and link it to the one before.
    GetPiece:
    move.l #-1,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::PIECE,a6]
    cmpi.l #4,[Frame::PIECE,a6]
    blt EndList
    move.l [Frame::PIECE,a6],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a4
    move.l [Frame::PIECE,a6],d0
    add.l d0,[Frame::SUM,a6]
    move.l a5,d0
    bne LinkPiece
    movea.l a4,a5
    bra KeepPiece
    LinkPiece:
    move.l a4,[a3]
    KeepPiece:
    movea.l a4,a3
    bra TakeNext
    EndList:
    move.l a5,d0
    beq AllTaken
    clr.l [a3]
    AllTaken:
    bra GiveBack
    TakeNext:
    bra GetPiece

    ; Give all back.
    GiveBack:
    move.l a5,d0
    beq Finish
    movea.l a5,a3
    bra TestIfMore
    FreePiece:
    movea.l [a3],a4
    move.l a3,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l a4,a3
    TestIfMore:
    move.l a3,d0
    bne FreePiece
    Finish:
    move.l [Frame::SUM,a6],d0
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Shows the dialog about the keys of the menu items, the function keys' programs, and what programs are started with.
.proc ConfigureDesktop
    .enum Frame
        LOCALS = -$2E
        KEY_TEXT = -$2E
        KEY_END = -$2D
        MENU = -$2C
        OLD_KEYS = -$28
        TEXT = -$A
        PROGRAM = -6
        LENGTH = -2
    .endenum
    ; D7: the index of the function key. D6: how far the path is scrolled. D5: the index. D4: the index of the menu
    ; item. D3: the button. A5: the dialog's tree. A4: the address of the <InstalledProgram>, or 0.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a4-a5,-[a7]
    move.w #DesktopTree::CONFIGURATION,[a7]
    CallGem GetTree

    ; Keep the menu's keys, for Cancel.
    movea.l d0,a5
    move.l [DesktopMenu],[Frame::MENU,a6]
    clr.w d5
    bra TestIfAllKept
    KeepKey:
    movea.w d5,a0
    adda.l a6,a0
    movea.w d5,a1
    adda.l #MenuKeys,a1
    move.b [a1],[Frame::OLD_KEYS,a0]
    addq.w #1,d5
    TestIfAllKept:
    cmp.w #MENU_KEYS,d5
    blt KeepKey

    ; Show the first menu item and its key.
    movea.l [ConfigurationDialog::ITEM * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.w [MenuKeyItems],d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::MENU,a6],d1
    movea.l d1,a1
    move.l [ScreenObject::DETAILS,a1],[a0]
    clr.b [Frame::KEY_END,a6]
    move.b [MenuKeys],[Frame::KEY_TEXT,a6]
    move.l a6,[a7]
    addi.l #Frame::KEY_TEXT,[a7]
    move.w #ConfigurationDialog::LETTER,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    clr.w d4
    clr.w [ConfigurationDialog::OWN_FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a5]

    ; Show the choices for programs.
    clr.w [ConfigurationDialog::WINDOW_FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ConfigurationDialog::FULL_PATH * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ConfigurationDialog::FILE_NAME * ScreenObject::SIZE + ScreenObject::STATE,a5]
    tst.w [UsesOwnFolder]
    beq UsesTopWindow
    move.w #ObjectState::SELECTED,[ConfigurationDialog::OWN_FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    bra TestPassing
    UsesTopWindow:
    move.w #ObjectState::SELECTED,[ConfigurationDialog::WINDOW_FOLDER * ScreenObject::SIZE + ScreenObject::STATE,a5]
    TestPassing:
    tst.w [PassesFullPath]
    beq PassesName
    move.w #ObjectState::SELECTED,[ConfigurationDialog::FULL_PATH * ScreenObject::SIZE + ScreenObject::STATE,a5]
    bra ShowMemory
    PassesName:
    move.w #ObjectState::SELECTED,[ConfigurationDialog::FILE_NAME * ScreenObject::SIZE + ScreenObject::STATE,a5]
    ShowMemory:
    CallNear CountFreeMemory
    move.l d0,[a7]
    move.w #ConfigurationDialog::FREE_MEMORY,-[a7]
    move.l a5,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7

    ; No function key is chosen yet, and there is no path.
    movea.l [ConfigurationDialog::KEY * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    movea.l [a0],a0
    clr.b [a0]
    movea.l [ConfigurationDialog::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [a0],[Frame::TEXT,a6]
    move.l [Frame::TEXT,a6],[a7]
    CallGem MeasureText
    move.w d0,[Frame::LENGTH,a6]
    movea.l [Frame::TEXT,a6],a0
    clr.b [a0]
    suba.l a4,a4
    moveq #ConfigurationDialog::LATER_KEY,d3
    clr.l d7
    move.w #DesktopTree::CONFIGURATION,[a7]
    CallGem ShowDialog
    bra.w ChooseIt
    bra.w AskAgain
    Ask:
    move.w #ConfigurationDialog::LETTER,[a7]
    move.l a5,-[a7]
    CallGem AskInDialog
    addq.l #4,a7

    ; These buttons take the letter that the user has typed.
    move.w d0,d3
    cmp.w #ConfigurationDialog::EARLIER_ITEM,d3
    beq PutTypedKey
    cmp.w #ConfigurationDialog::LATER_ITEM,d3
    beq PutTypedKey
    cmp.w #ConfigurationDialog::OK,d3
    bne.w ChooseIt
    PutTypedKey:
    move.l a6,[a7]
    addi.l #Frame::KEY_TEXT,[a7]
    move.w #ConfigurationDialog::LETTER,-[a7]
    move.l a5,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.b [Frame::KEY_TEXT,a6],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.b d0,[Frame::KEY_TEXT,a6]
    tst.b [Frame::KEY_TEXT,a6]
    beq PutKey

    ; Has another item this key?
    clr.w d5
    bra TestIfAllTested
    TestOtherKey:
    cmp.w d4,d5
    beq NextOtherKey
    movea.l #MenuKeys,a0
    move.b [0,a0,d5.w],d0
    ext.w d0
    cmp.b [Frame::KEY_TEXT,a6],d0
    bne NextOtherKey
    move.w #DesktopText::KEY_IN_USE,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    bne KeepOther
    movea.w d5,a0
    adda.l #MenuKeys,a0
    clr.b [a0]
    bra NextOtherKey

    ; The other item keeps it: show the old key again.
    KeepOther:
    cmp.w #ConfigurationDialog::OK,d3
    bne OldKey
    move.w #ConfigurationDialog::OK,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    OldKey:
    bra.w ShowItsKey
    NextOtherKey:
    addq.w #1,d5
    TestIfAllTested:
    cmp.w #MENU_KEYS,d5
    blt TestOtherKey
    PutKey:
    movea.w d4,a0
    adda.l #MenuKeys,a0
    move.b [Frame::KEY_TEXT,a6],[a0]
    ChooseIt:
    move.w d3,d0
    bra.w ChooseButton
    OnClear:
    clr.w d5
    bra TestIfAllCleared
    ClearKey:
    movea.w d5,a0
    adda.l #MenuKeys,a0
    clr.b [a0]
    addq.w #1,d5
    TestIfAllCleared:
    cmp.w #MENU_KEYS,d5
    blt ClearKey
    CallNear ShowMenuKeys
    bra ShowItem
    OnEarlierItem:
    tst.w d4
    beq NoEarlierItem
    subq.w #1,d4
    bra ShowItem
    NoEarlierItem:
    bra.w WaitABit
    OnLaterItem:
    move.w d4,d0
    addq.w #1,d0
    cmp.w #MENU_KEYS,d0
    bge ItemDone
    addq.w #1,d4

    ; Show the item with its key.
    ShowItem:
    move.w d4,[a7]
    CallNear ShowMenuKey
    movea.l [ConfigurationDialog::ITEM * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    movea.w d4,a1
    adda.l a1,a1
    adda.l #MenuKeyItems,a1
    move.w [a1],d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::MENU,a6],d1
    movea.l d1,a1
    move.l [ScreenObject::DETAILS,a1],[a0]
    move.w #ConfigurationDialog::ITEM,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    ShowItsKey:
    clr.b [Frame::KEY_END,a6]
    movea.w d4,a0
    adda.l #MenuKeys,a0
    move.b [a0],[Frame::KEY_TEXT,a6]
    move.l a6,[a7]
    addi.l #Frame::KEY_TEXT,[a7]
    move.w #ConfigurationDialog::LETTER,-[a7]
    move.l a5,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #ConfigurationDialog::LETTER,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    ItemDone:
    bra.w WaitABit

    ; Put the old keys back.
    OnCancel:
    clr.w d5
    bra TestIfAllRestored
    RestoreKey:
    movea.w d5,a0
    adda.l #MenuKeys,a0
    movea.w d5,a1
    adda.l a6,a1
    move.b [Frame::OLD_KEYS,a1],[a0]
    addq.w #1,d5
    TestIfAllRestored:
    cmp.w #MENU_KEYS,d5
    blt RestoreKey
    bra.w Close
    OnOk:
    ; <ObjectState::SELECTED>
    btst #0,[ConfigurationDialog::OWN_FOLDER * ScreenObject::SIZE + ScreenObject::STATE + 1,a5]
    beq UseTopWindow
    move.w #1,[UsesOwnFolder]
    bra TakePassing
    UseTopWindow:
    clr.w [UsesOwnFolder]
    TakePassing:
    btst #0,[ConfigurationDialog::FULL_PATH * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq PassName
    move.w #1,[PassesFullPath]
    bra ChoicesDone
    PassName:
    clr.w [PassesFullPath]
    ChoicesDone:
    bra.w Close

    ; Go to the next function key that has a program, one way or the other.
    OnEarlierKey:
    subq.l #1,d7
    tst.l d7
    bne TestFunctionKey
    addq.l #1,d7
    bra.w WaitABit
    OnLaterKey:
    addq.l #1,d7
    cmp.l #FUNCTION_KEYS,d7
    bgt NoLaterKey
    TestFunctionKey:
    movea.l d7,a0
    adda.l a0,a0
    movea.l #FunctionKeys,a1
    move.w [0,a0,a1.l],[a7]
    CallGem FindProgramByKey
    move.l d0,[Frame::PROGRAM,a6]
    beq.w ChooseIt
    movea.l [Frame::PROGRAM,a6],a4
    clr.w d6
    movea.l [ConfigurationDialog::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [InstalledProgram::PATH,a4],[a0]
    move.w #ConfigurationDialog::PATH,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.l d7,[a7]
    move.w #ConfigurationDialog::KEY,-[a7]
    move.l a5,-[a7]
    CallGem PutNumberIntoField
    addq.l #6,a7
    move.w #ConfigurationDialog::KEY,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    bra FunctionKeyDone
    NoLaterKey:
    subq.l #1,d7
    FunctionKeyDone:
    bra.w WaitABit

    ; An arrow moves the path by one letter.
    MovePath:
    move.l a4,d0
    beq.w AskAgain
    cmp.w #ConfigurationDialog::LEFT,d3
    bne StepRight
    tst.w d6
    ble AtStart
    subq.w #1,d6
    bra MovedLeft
    AtStart:
    bra AskAgain
    MovedLeft:
    bra ShowPath
    StepRight:
    addq.w #1,d6
    move.w d6,d0
    ext.l d0
    add.l [InstalledProgram::PATH,a4],d0
    move.l d0,[a7]
    CallGem MeasureText
    cmp.w [Frame::LENGTH,a6],d0
    bge ShowPath
    subq.w #1,d6
    bra AskAgain
    ShowPath:
    move.w d6,d0
    ext.l d0
    add.l [InstalledProgram::PATH,a4],d0
    movea.l [ConfigurationDialog::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a1
    move.l d0,[a1]
    move.w #ConfigurationDialog::PATH,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    bra.w Ask
    bra WaitABit
    ChooseButton:
    sub.w #ConfigurationDialog::LEFT,d0
    cmp.w #ConfigurationDialog::CANCEL - ConfigurationDialog::LEFT,d0
    bhi WaitABit
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ConfigurationRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    WaitABit:
    CallGem WaitForClickSpeed
    AskAgain:
    bra.w Ask

    ; Show the menu's keys in the menu again, and give the dialog its own text back.
    Close:
    CallNear ShowMenuKeys
    movea.l [ConfigurationDialog::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,a5],a0
    move.l [Frame::TEXT,a6],[a0]
    movea.l [Frame::TEXT,a6],a0
    move.b #1,[a0]
    move.w #DesktopTree::CONFIGURATION,[a7]
    CallGem HideDialog
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc
