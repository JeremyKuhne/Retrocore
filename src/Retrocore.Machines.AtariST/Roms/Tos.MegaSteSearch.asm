; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE CHOICES OF THE DESKTOP, AND ITS SEARCH
;;
;; The dialogs for choices and colors, the search for files, and what finds the selected icons and items. Tos.asm
;; describes the system as a whole.

;; Shows the preferences dialog, and takes over what the user has chosen. A new resolution ends the Desktop.
.proc SetPreferences
    ; D7: a setting. D6: the resolution, or the object. D5: the object of the resolution. A5: the dialog's tree.
    link a6,#-4

    ; Show the settings: of each pair of buttons, one is selected.
    movem.l d4-d7/a5,-[a7]
    move.w #DesktopTree::PREFERENCES,[a7]
    CallGem GetTree
    movea.l d0,a5
    move.w [AsksToDelete],d7
    move.w d7,[PreferencesDialog::ASK_TO_DELETE * ScreenObject::SIZE + ScreenObject::STATE,a5]
    tst.w d7
    beq AskToDelete
    clr.w d0
    bra PutDelete
    AskToDelete:
    moveq #1,d0
    PutDelete:
    move.w d0,[PreferencesDialog::DELETE_UNASKED * ScreenObject::SIZE + ScreenObject::STATE,a5]
    move.w [OverwritesUnasked],d7
    tst.w d7
    beq AskToOverwrite
    clr.w d0
    bra PutOverwrite
    AskToOverwrite:
    moveq #1,d0
    PutOverwrite:
    move.w d0,[PreferencesDialog::ASK_TO_OVERWRITE * ScreenObject::SIZE + ScreenObject::STATE,a5]
    move.w d7,[PreferencesDialog::OVERWRITE_UNASKED * ScreenObject::SIZE + ScreenObject::STATE,a5]
    move.w [AsksToCopy],d7
    move.w d7,[PreferencesDialog::ASK_TO_COPY * ScreenObject::SIZE + ScreenObject::STATE,a5]
    tst.w d7
    beq CopyUnasked
    clr.w d0
    bra PutCopy
    CopyUnasked:
    moveq #1,d0
    PutCopy:
    move.w d0,[PreferencesDialog::COPY_UNASKED * ScreenObject::SIZE + ScreenObject::STATE,a5]
    moveq #PreferencesDialog::LOW,d6
    bra TestIfAllCleared
    ClearButton:
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [ScreenObject::STATE,a0]
    addq.w #1,d6
    TestIfAllCleared:
    cmp.w #PreferencesDialog::LOW + 5,d6
    ble ClearButton

    ; Disable the resolutions that the monitor doesn't have.
    clr.w d6
    moveq #PreferencesDialog::LOW,d5
    bra TestIfAllTested
    TestAllowed:
    movea.l #ResolutionsAllowed,a0
    tst.b [0,a0,d6.w]
    bne NextAllowed
    movea.l a5,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectState::DISABLED,[ScreenObject::STATE,a0]
    NextAllowed:
    addq.w #1,d6
    addq.w #1,d5
    TestIfAllTested:
    cmp.w #RESOLUTIONS_TO_CHOOSE,d6
    blt TestAllowed

    ; An ST hides those of the TT.
    tst.w [IsWithoutTtVideo]
    beq ShowNow
    moveq #PreferencesDialog::LOW + 3,d6
    bra TestIfAllHidden
    HideButton:
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    addq.w #1,d6
    TestIfAllHidden:
    cmp.w #PreferencesDialog::LOW + 5,d6
    ble HideButton
    ShowNow:
    tst.b [ResolutionsAllowed + 4]
    beq MarkResolution
    move.w [KeptSetting],d7
    MarkResolution:
    move.w [NextResolution],d0
    bra ChooseResolution
    Resolution1:
    moveq #PreferencesDialog::LOW,d5
    bra Show
    Resolution2:
    moveq #PreferencesDialog::LOW + 1,d5
    bra Show
    Resolution3:
    moveq #PreferencesDialog::LOW + 2,d5
    bra Show
    Resolution4:
    moveq #PreferencesDialog::LOW + 3,d5
    bra Show
    Resolution5:
    moveq #PreferencesDialog::LOW + 4,d5
    bra Show
    Resolution6:
    moveq #PreferencesDialog::LOW + 5,d5
    bra Show
    bra Show
    ChooseResolution:
    subq.w #1,d0
    cmp.w #RESOLUTIONS_TO_CHOOSE - 1,d0
    bhi Show
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ResolutionRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Show:
    movea.l a5,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectState::SELECTED,[ScreenObject::STATE,a0]
    clr.w [a7]
    move.w #DesktopTree::PREFERENCES,-[a7]
    CallGem RunDesktopDialog
    addq.l #2,a7
    cmp.w #PreferencesDialog::OK,d0
    bne.w Return

    ; Take what the user has chosen.
    move.w #PreferencesDialog::DELETE_UNASKED,[a7]
    move.w #PreferencesDialog::ASK_TO_DELETE,-[a7]
    move.l a5,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    move.w d0,[AsksToDelete]
    move.w #PreferencesDialog::COPY_UNASKED,[a7]
    move.w #PreferencesDialog::ASK_TO_COPY,-[a7]
    move.l a5,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    move.w d0,[AsksToCopy]
    move.w #PreferencesDialog::OVERWRITE_UNASKED,[a7]
    move.w #PreferencesDialog::ASK_TO_OVERWRITE,-[a7]
    move.l a5,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    tst.w d0
    beq Unasked
    clr.w d0
    bra PutChoice
    Unasked:
    moveq #1,d0
    PutChoice:
    move.w d0,[OverwritesUnasked]
    move.w #RESOLUTIONS_TO_CHOOSE,[a7]
    move.w #PreferencesDialog::LOW,-[a7]
    move.l a5,-[a7]
    CallGem FindSelected
    addq.l #6,a7

    ; A new resolution ends the Desktop.
    move.w d0,d5
    addq.w #1,d5
    move.w d5,[a7]
    CallGem SetNextResolution
    tst.w d0
    beq Return
    move.w #EndReason::RESOLUTION,[EndReasonNow]
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Shows the dialog for the colors and patterns of the desktop and of the windows, and changes both.
.proc SetColorsAndStyles
    .enum Frame
        LOCALS = -$12
        FIRST_COLOR = -$12
        INDEX = -$10
        OBJECT = -$E
        STYLE = -$C
        DESKTOP_STYLE = -8
        WINDOW_STYLE = -4
    .endenum
    ; D7: the button. A5: the dialog's tree. A4: the address of the <DesktopWindow>.
    link a6,#Frame::LOCALS

    ; Start with the desktop or the windows, whichever was chosen the last time.
    movem.l d6-d7/a4-a5,-[a7]
    move.w #DesktopTree::COLORS,[a7]
    CallGem GetTree
    movea.l d0,a5
    movea.l [DesktopTreeAddress],a0
    move.l [ScreenObject::DETAILS,a0],[Frame::DESKTOP_STYLE,a6]
    clr.l d0
    move.w [WindowBackground],d0
    move.l d0,[Frame::WINDOW_STYLE,a6]
    btst #0,[ColorsDialog::DESKTOP * ScreenObject::SIZE + ScreenObject::STATE + 1,a5] ; <ObjectState::SELECTED>
    beq ForWindows
    moveq #ColorsDialog::DESKTOP,d0
    bra HideColors
    ForWindows:
    moveq #ColorsDialog::WINDOWS,d0

    ; Hide the colors that the screen doesn't have.
    HideColors:
    move.w d0,d7
    move.w d7,[Frame::OBJECT,a6]
    move.w #ColorsDialog::COLORS,[Frame::FIRST_COLOR,a6]
    move.w [ScreenColorCount],[Frame::INDEX,a6]
    bra TestIfAllHidden
    HideColor:
    movea.l a5,a0
    move.w [Frame::FIRST_COLOR,a6],d1
    add.w [Frame::INDEX,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    addq.w #1,[Frame::INDEX,a6]
    TestIfAllHidden:
    cmpi.w #$10,[Frame::INDEX,a6]
    blt HideColor
    move.w #DesktopTree::COLORS,[a7]
    CallGem ShowDialog
    bra TestButton
    bra.w AskAgain
    Ask:
    clr.w [a7]
    move.l a5,-[a7]
    CallGem AskInDialog
    addq.l #4,a7
    move.w d0,d7
    TestButton:
    cmp.w #ColorsDialog::OK,d7
    beq.w EndDialog
    cmp.w #ColorsDialog::CANCEL,d7
    bne TestDesktop
    move.w #DesktopTree::COLORS,[a7]
    CallGem HideDialog
    bra.w Return
    TestDesktop:
    cmp.w #ColorsDialog::DESKTOP,d7
    bne TestWindows
    lea [Frame::DESKTOP_STYLE,a6],a0
    move.l a0,[Frame::STYLE,a6]
    move.w #ObjectState::SELECTED,[ColorsDialog::DESKTOP * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ColorsDialog::WINDOWS * ScreenObject::SIZE + ScreenObject::STATE,a5]
    bra ShowTarget
    TestWindows:
    cmp.w #ColorsDialog::WINDOWS,d7
    bne TestPattern
    lea [Frame::WINDOW_STYLE,a6],a0
    move.l a0,[Frame::STYLE,a6]
    move.w #ObjectState::SELECTED,[ColorsDialog::WINDOWS * ScreenObject::SIZE + ScreenObject::STATE,a5]
    clr.w [ColorsDialog::DESKTOP * ScreenObject::SIZE + ScreenObject::STATE,a5]

    ; Show the choice, and the sample as it is now.
    ShowTarget:
    move.w #ColorsDialog::DESKTOP,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.w #ColorsDialog::WINDOWS,[a7]
    move.l a5,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    movea.l [Frame::STYLE,a6],a0
    move.l [a0],[ColorsDialog::SAMPLE * ScreenObject::SIZE + ScreenObject::DETAILS,a5]

    ; A pattern goes into bits 4 to 7 of the sample's colors.
    TestPattern:
    cmp.w #ColorsDialog::PATTERNS,d7
    blt TestColor
    cmp.w #ColorsDialog::LAST_PATTERN,d7
    bgt TestColor
    andi.l #-241,[ColorsDialog::SAMPLE * ScreenObject::SIZE + ScreenObject::DETAILS,a5]
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    move.l [ScreenObject::DETAILS,a5,d0.l],d0
    and.l #$F0,d0
    or.l d0,[ColorsDialog::SAMPLE * ScreenObject::SIZE + ScreenObject::DETAILS,a5]
    bra ShowSample

    ; A color goes into bits 0 to 3.
    TestColor:
    cmp.w #ColorsDialog::COLORS,d7
    blt ShowSample
    cmp.w #ColorsDialog::LAST_COLOR,d7
    bgt ShowSample
    andi.l #-16,[ColorsDialog::SAMPLE * ScreenObject::SIZE + ScreenObject::DETAILS,a5]
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    move.l [ScreenObject::DETAILS,a5,d0.l],d0
    and.l #$F,d0
    or.l d0,[ColorsDialog::SAMPLE * ScreenObject::SIZE + ScreenObject::DETAILS,a5]

    ; Draw the sample, and keep its style for the desktop or the windows.
    ShowSample:
    move.w [DesktopSpace + Rectangle::HEIGHT],[a7]
    move.w [DesktopSpace + Rectangle::WIDTH],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #2,-[a7]
    move.w #ColorsDialog::PREVIEW,-[a7]
    move.l a5,-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    movea.l [Frame::STYLE,a6],a0
    move.l [ColorsDialog::SAMPLE * ScreenObject::SIZE + ScreenObject::DETAILS,a5],[a0]
    AskAgain:
    bra.w Ask

    ; Draw the desktop when its style has changed.
    EndDialog:
    move.w #DesktopTree::COLORS,[a7]
    CallGem HideDialog
    movea.l [DesktopTreeAddress],a0
    move.l [ScreenObject::DETAILS,a0],d0
    cmp.l [Frame::DESKTOP_STYLE,a6],d0
    beq TestIfWindowsChanged
    movea.l [DesktopTreeAddress],a0
    move.l [Frame::DESKTOP_STYLE,a6],[ScreenObject::DETAILS,a0]
    clr.w [a7]
    move.l #DesktopSpace,-[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7

    ; The windows too.
    TestIfWindowsChanged:
    movea.l [FirstDesktopWindow],a4
    move.l [Frame::WINDOW_STYLE,a6],d0
    clr.l d1
    move.w [WindowBackground],d1
    cmp.l d1,d0
    beq Return
    move.l [Frame::WINDOW_STYLE,a6],d0
    move.w d0,[WindowBackground]
    bra DrawWindows
    SetWindow:
    movea.l [DesktopWindow::TREE,a4],a0
    clr.l d0
    move.w [WindowBackground],d0
    move.l d0,[ScreenObject::DETAILS,a0]
    movea.l [a4],a4
    DrawWindows:
    move.l a4,d0
    bne SetWindow
    CallGem GetTopWindow
    movea.l d0,a4
    bra TestIfMore
    DrawNext:
    clr.w [a7]
    move.l #DesktopSpace,-[a7]
    move.w [DesktopWindow::HANDLE,a4],-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    CallGem GetNextWindow
    movea.l d0,a4
    TestIfMore:
    move.l a4,d0
    bne DrawNext
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Scrolls a window so far that one of its items can be seen, and draws it.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and the item's index, from 0 on, a
;;   word
.proc ShowItemAt
    .enum Frame
        LOCALS = -4
        PLACE = -4
        WINDOW = 8
        ITEM = $C
    .endenum
    ; D7: the number of lines, and then the item's column. D6: the first line, and then the first column. D5: how far
    ; the content is shifted.
    link a6,#Frame::LOCALS

    ; The item's line, and the number of lines.
    movem.l d4-d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [Frame::ITEM,a6],d6
    ext.l d6
    divs [DesktopWindow::COLUMNS,a5],d6
    move.w [DesktopWindow::ITEM_COUNT,a5],d7
    ext.l d7
    divs [DesktopWindow::COLUMNS,a5],d7
    move.w [DesktopWindow::ITEM_COUNT,a5],d0
    ext.l d0
    divs [DesktopWindow::COLUMNS,a5],d0
    swap d0
    tst.w d0
    beq TestIfShown
    addq.w #1,d7

    ; Start with a line that shows it.
    TestIfShown:
    cmp.w [DesktopWindow::ROWS_SHOWN,a5],d6
    blt FromStart
    sub.w [DesktopWindow::ROWS_SHOWN,a5],d6
    addq.w #1,d6
    bra PutRow
    FromStart:
    clr.w d6

    ; The slider's place, from 0 to 1000.
    PutRow:
    move.w d6,[DesktopWindow::ROW,a5]
    move.w d6,d0
    muls [DesktopWindow::COLUMNS,a5],d0
    move.w d0,[DesktopWindow::FIRST_ITEM,a5]
    cmp.w [DesktopWindow::ROWS_SHOWN,a5],d7
    ble AtEnd
    move.w d6,d0
    muls #WHOLE_SLIDER,d0
    move.l d0,[Frame::PLACE,a6]
    move.w d7,d1
    sub.w [DesktopWindow::ROWS_SHOWN,a5],d1
    ext.l d1
    move.l d1,-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,[Frame::PLACE,a6]
    bra SetSliderY
    AtEnd:
    move.l #WHOLE_SLIDER,[Frame::PLACE,a6]
    SetSliderY:
    movea.l [DesktopWindow::TREE,a5],a0
    move.w [DesktopWindow::INSIDE + Rectangle::Y,a5],[ScreenObject::Y,a0]
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::PLACE,a6],d0
    move.w d0,-[a7]
    move.w #WindowField::SLIDER_Y,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    movea.l [DesktopWindow::TREE,a5],a0
    move.w [DesktopWindow::INSIDE,a5],[ScreenObject::X,a0]
    movea.l [DesktopWindow::TREE,a5],a0
    move.w [DesktopWindow::INSIDE + Rectangle::WIDTH,a5],[ScreenObject::WIDTH,a0]

    ; The same for the columns.
    move.w [Frame::ITEM,a6],d7
    ext.l d7
    divs [DesktopWindow::COLUMNS,a5],d7
    swap d7
    addq.w #1,d7
    cmp.w [DesktopWindow::COLUMNS_SHOWN,a5],d7
    ble FromLeft
    move.w d7,d6
    sub.w [DesktopWindow::COLUMNS_SHOWN,a5],d6
    bra PutColumn
    FromLeft:
    clr.w d6
    PutColumn:
    move.w d6,[DesktopWindow::COLUMN,a5]
    move.w d6,d5
    muls [WindowCellWidth],d5
    move.w d5,d0
    movea.l [DesktopWindow::TREE,a5],a1
    sub.w d0,[ScreenObject::X,a1]
    move.w d5,d0
    movea.l [DesktopWindow::TREE,a5],a1
    add.w d0,[ScreenObject::WIDTH,a1]
    tst.w [DesktopWindow::LAST_COLUMN,a5]
    beq AtRight
    move.w d6,d0
    muls #WHOLE_SLIDER,d0
    move.l d0,[Frame::PLACE,a6]
    move.w [DesktopWindow::LAST_COLUMN,a5],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,[Frame::PLACE,a6]
    bra SetSliderX
    AtRight:
    move.l #WHOLE_SLIDER,[Frame::PLACE,a6]
    SetSliderX:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::PLACE,a6],d0
    move.w d0,-[a7]
    move.w #WindowField::SLIDER_X,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.l a5,[a7]
    CallGem RenewWindow
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Does the menu's Search: looks for the files that fit a name with wildcards on the selected drives and in the selected
;; folders, or in the window on top when nothing is selected, and selects what it finds. When only files are selected,
;; it finds nothing.
;; In: a7 = the stack, with the return address, the address of the name. It is changed: see <CompletePattern>
.proc SearchItems
    .enum Frame
        LOCALS = -$1C
        NAME = -$1C
        FIRST_FOUND = -$C
        HAS_FOUND = -$A
        KIND = -8
        HAS_MORE = -6
        PATH = -4
        PATTERN = 8
    .endenum
    ; D7: the item. A5: the address of the <DesktopWindow>. A4: that of its first <FolderItem>.
    link a6,#Frame::LOCALS

    ; Keep the name for the alert, and complete it.
    movem.l d6-d7/a4-a5,-[a7]
    move.w #1,[a7]
    CallGem ShowBusy
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::PATTERN,a6],[a7]
    CallNear CompletePattern
    clr.w [Frame::HAS_FOUND,a6]

    ; Is something selected?
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    CallGem GetFirstSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    beq.w SearchWindow
    clr.w [FoldersDeep]
    clr.w [AsksForNames]
    bra TestIfMore

    ; Search drives and folders, but not the cartridge.
    SearchSelected:
    cmpi.w #DesktopKind::DRIVE,[Frame::KIND,a6]
    beq TestCartridge
    cmpi.w #DesktopKind::WINDOW_FOLDER,[Frame::KIND,a6]
    beq TestCartridge
    cmpi.w #DesktopKind::FOLDER,[Frame::KIND,a6]
    bne NextOne
    TestCartridge:
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne SearchPath
    move.w #DesktopText::NO_CARTRIDGE_SEARCH,[a7]
    CallGem ShowPlainAlert
    bra NextOne
    SearchPath:
    move.l [Frame::PATH,a6],[a7]
    CallGem SetFolderOfPath
    move.l [Frame::PATTERN,a6],[a7]
    CallNear SearchFolder
    tst.w d0
    bne.w EndSelection
    NextOne:
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    CallGem GetNextSelected
    addq.l #4,a7
    move.w d0,[Frame::HAS_MORE,a6]
    TestIfMore:
    tst.w [Frame::HAS_MORE,a6]
    bne SearchSelected
    tst.w [AsksForNames]
    beq NothingFound
    move.w #DesktopText::NO_MORE_FILES,[a7]
    CallGem ShowPlainAlert
    bra.w EndSelection
    NothingFound:
    bra.w ShowNotFound

    ; Search the window on top.
    SearchWindow:
    CallGem GetTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq.w ShowNotFound
    movea.l [DesktopWindow::PATH,a5],a0
    cmpi.b #'c',[a0]
    bne SearchItsItems
    move.w #DesktopText::NO_CARTRIDGE_SEARCH,[a7]
    CallGem ShowPlainAlert
    bra.w EndIcons
    SearchItsItems:
    movea.l [DesktopWindow::ITEMS,a5],a4
    clr.w d7
    bra TestIfAll
    TestItem:
    move.l a4,d0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #FolderItem::NAME,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq NextItem
    movea.l a4,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    move.w #1,[FolderItem::STATE,a0]
    tst.w [Frame::HAS_FOUND,a6]
    bne Found
    move.w d7,[Frame::FIRST_FOUND,a6]
    Found:
    move.w #1,[Frame::HAS_FOUND,a6]
    NextItem:
    addq.w #1,d7
    TestIfAll:
    cmp.w [DesktopWindow::ITEM_COUNT,a5],d7
    blt TestItem
    tst.w [Frame::HAS_FOUND,a6]
    beq ShowNotFound
    move.w [Frame::FIRST_FOUND,a6],[a7]
    move.l a5,-[a7]
    CallNear ShowItemAt
    addq.l #4,a7
    bra EndIcons
    ShowNotFound:
    move.w #DesktopText::NOT_FOUND,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    bra EndBusy

    ; The search has ended: take the old selection away.
    EndSelection:
    cmpi.w #1,[SelectionIsInWindow]
    bne EndIcons
    tst.w [HasSelection]
    beq EndIcons
    move.w #1,[a7]
    move.l [SelectedWindow],-[a7]
    CallGem DeselectWindow
    addq.l #4,a7
    EndIcons:
    CallGem DeselectIcons
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Looks for files in GEMDOS's current folder and in all folders below it. A window shows each folder that has some, and
;; the user is asked whether to go on.
;; In: a7 = the stack, with the return address, the address of the name with wildcards
;; Out: d0 = 1 when the search is to end, or 0
.proc SearchFolder
    .enum Frame
        LOCALS = -8
        OLD_SEARCH = -8
        SEARCH = -4
        PATTERN = 8
    .endenum
    ; D7: 1 when the search is to end. D6: GEMDOS's answer.
    link a6,#Frame::LOCALS

    ; Get a search record of its own.
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::PATTERN,a6],a5
    move.l #FileMatch::SIZE + 4,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::SEARCH,a6]
    bne Begin
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    moveq #1,d0
    bra.w Return
    Begin:
    move.w #GEMDOS_FGETDTA,[a7]
    CallGem AskDesktopGemdos
    move.l d0,[Frame::OLD_SEARCH,a6]
    move.l [Frame::SEARCH,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7

    ; Look for the files that fit.
    clr.w d7
    move.w #1,[a7]
    CallGem ShowBusy
    move.w #READABLE_FILES,[a7]
    move.l a5,-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,d6
    bra TestIfFound

    ; GEMDOS's search also finds others, such as volume labels, so compare again.
    TestFile:
    move.l [Frame::SEARCH,a6],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.l a5,-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq NextFile
    move.l a5,[a7]
    CallNear ShowFound
    tst.w d0
    beq EndSearch
    move.w #DesktopText::SEARCH_ON,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    beq SearchBelow
    EndSearch:
    moveq #1,d7
    bra.w Restore
    NextFile:
    move.w #GEMDOS_FSNEXT,[a7]
    CallGem AskDesktopGemdos
    move.w d0,d6
    TestIfFound:
    tst.w d6
    beq TestFile

    ; Search each folder in it.
    SearchBelow:
    move.w #1,[a7]
    CallGem ShowBusy
    move.l [Frame::SEARCH,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w #READABLE_FILES,[a7]
    move.l #AllFilesPattern,-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,d6
    bra.w TestIfFolder
    TestFolder:
    movea.l [Frame::SEARCH,a6],a0
    btst #4,[FileMatch::ATTRIBUTES,a0] ; <FOLDER_ATTRIBUTE>
    beq.w NextFolder
    movea.l [Frame::SEARCH,a6],a0
    cmpi.b #'.',[FileMatch::NAME,a0]
    beq.w NextFolder
    move.b #'.',[PathRoom]
    move.b #BACKSLASH,[PathRoom + 1]
    move.l #PathRoom + 2,[a7]
    move.l [Frame::SEARCH,a6],-[a7]
    addi.l #FileMatch::NAME,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l #PathRoom,[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    addq.w #1,[FoldersDeep]
    cmpi.w #MOST_FOLDERS_DEEP,[FoldersDeep]
    ble SearchIt
    move.w #DesktopText::TOO_DEEP,[a7]
    CallGem ShowPlainAlert
    moveq #1,d7
    bra Restore
    SearchIt:
    move.l a5,[a7]
    CallNear SearchFolder
    move.w d0,d7
    subq.w #1,[FoldersDeep]
    tst.w d7
    bne Ended
    move.l #ParentFolder,[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    bra NextFolder
    Ended:
    bra Restore
    NextFolder:
    move.w #GEMDOS_FSNEXT,[a7]
    CallGem AskDesktopGemdos
    move.w d0,d6
    TestIfFolder:
    tst.w d6
    beq.w TestFolder

    ; Give the old search record back.
    Restore:
    move.l [Frame::SEARCH,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [Frame::OLD_SEARCH,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d7,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Shows the current folder in a window, and selects the files there that fit a name. The first time it opens a new
;; window, and later it uses the one on top.
;; In: a7 = the stack, with the return address, the address of the name with wildcards
;; Out: d0 = 1, or 0 when there is no memory or no window, or the folder can't be shown
.proc ShowFound
    .enum Frame
        LOCALS = -$A
        IS_FIRST = -$A
        IS_OPEN = -8
        FIRST_FOUND = -6
        ROOM = -4
        PATTERN = 8
    .endenum
    ; D7: the item. A5: the folder's path. A4: the address of the <DesktopWindow>. A3: that of its first <FolderItem>.
    link a6,#Frame::LOCALS

    ; Get the folder's path, first into all memory that is free, and then into as much as it needs.
    movem.l d6-d7/a3-a5,-[a7]
    move.l #-1,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::ROOM,a6]
    tst.l [Frame::ROOM,a6]
    beq.w Answer
    move.l [Frame::ROOM,a6],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a5
    clr.w [a7]
    move.l a5,-[a7]
    move.w #GEMDOS_DGETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.l a5,[a7]
    CallGem MeasureText
    move.w d0,d7
    add.w #$14,d7
    move.l a5,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.w d7,a0
    move.l a0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a5
    move.w #GEMDOS_DGETDRV,[a7]
    CallGem AskDesktopGemdos
    add.w #'A',d0
    move.b d0,[a5]
    move.b #':',[1,a5]
    clr.w [a7]
    move.l a5,-[a7]
    addq.l #2,[a7]
    move.w #GEMDOS_DGETPATH,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.l a5,[a7]
    move.l #FolderEnd,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l a5,[a7]
    move.l #AllFilesPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7

    ; The first time, open a new window.
    tst.w [AsksForNames]
    beq.w OpenNew
    move.l a5,[a7]
    CallGem IsPathAllowed
    tst.w d0
    beq.w WrongPath

    ; Later, fill the one on top.
    CallGem GetTopWindow
    movea.l d0,a4
    move.l [DesktopWindow::PATH,a4],[a7]
    move.l a5,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a5,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w #1,[Frame::IS_FIRST,a6]
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l a4,-[a7]
    CallGem FillWindow
    adda.l #10,a7
    tst.w d0
    beq FillingFailed
    movea.l [DesktopWindow::ITEMS,a4],a3
    clr.w d7
    bra TestIfAll
    TestItem:
    move.l a3,d0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #FolderItem::NAME,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq NextItem
    tst.w [Frame::IS_FIRST,a6]
    beq SelectItem
    move.w d7,[Frame::FIRST_FOUND,a6]
    clr.w [Frame::IS_FIRST,a6]
    SelectItem:
    movea.l a3,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    move.w #1,[FolderItem::STATE,a0]
    NextItem:
    addq.w #1,d7
    TestIfAll:
    cmp.w [DesktopWindow::ITEM_COUNT,a4],d7
    blt TestItem
    bra ItemsDone
    FillingFailed:
    clr.w d0
    bra.w Return
    ItemsDone:
    bra UseTop
    WrongPath:
    move.l a5,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.w d0
    bra.w Return
    UseTop:
    bra.w ShowFirst
    OpenNew:
    move.w #1,[AsksForNames]
    CallGem TakeFreeWindow
    movea.l d0,a4
    move.l a4,d0
    beq NoFreeWindow
    move.w #1,[DesktopWindow::IS_FREE,a4]
    clr.w [a7]
    move.l a5,-[a7]
    clr.w -[a7]
    CallGem OpenWindowFor
    addq.l #6,a7
    move.w d0,[Frame::IS_OPEN,a6]
    bra FreePath
    NoFreeWindow:
    clr.w [Frame::IS_OPEN,a6]
    FreePath:
    move.l a5,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.w [Frame::IS_OPEN,a6]
    bne SelectInNew
    clr.w d0
    bra.w Return
    SelectInNew:
    CallGem GetTopWindow
    movea.l d0,a4
    movea.l [DesktopWindow::ITEMS,a4],a3
    move.w #1,[Frame::IS_FIRST,a6]
    clr.w d7
    bra TestIfAllNew
    TestNewItem:
    move.l a3,d0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #FolderItem::NAME,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq NextNewItem
    tst.w [Frame::IS_FIRST,a6]
    beq SelectNewItem
    move.w d7,[Frame::FIRST_FOUND,a6]
    clr.w [Frame::IS_FIRST,a6]
    SelectNewItem:
    movea.l a3,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    move.w #1,[FolderItem::STATE,a0]
    NextNewItem:
    addq.w #1,d7
    TestIfAllNew:
    cmp.w [DesktopWindow::ITEM_COUNT,a4],d7
    blt TestNewItem
    CallGem WaitForDesktopEvent

    ; Show the first one that fits.
    ShowFirst:
    move.w [Frame::FIRST_FOUND,a6],[a7]
    move.l a4,-[a7]
    CallNear ShowItemAt
    addq.l #4,a7
    moveq #1,d0
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Makes a search name one that GEMDOS takes: puts a `*` behind the name and one behind an extension that are shorter
;; than they can be, and `*.*` behind a name without a period.
;; In: a7 = the stack, with the return address, the address of the name, with room for 4 more characters
.proc CompletePattern
    .enum Frame
        LOCALS = -6
        EXTENSION = -6
        PATTERN = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    clr.w d7
    bra.w TestIfEnd
    TestPeriod:
    movea.l [Frame::PATTERN,a6],a0
    cmpi.b #'.',[a0]
    bne.w NextLetter

    ; The name is shorter than 8 letters: put a `*` behind it.
    cmp.w #NAME_CHARACTERS,d7
    bge KeepName
    movea.l [Frame::PATTERN,a6],a0
    move.b #'*',[a0]
    addq.l #1,[Frame::PATTERN,a6]
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra TestExtension
    KeepName:
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l [Frame::PATTERN,a6],-[a7]
    addq.l #1,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; The extension is shorter than 3 letters: do the same there.
    TestExtension:
    move.l a6,[a7]
    subq.l #6,[a7]
    CallGem MeasureText
    move.w d0,d7
    cmp.w #EXTENSION_CHARACTERS,d7
    bge PutExtension
    movea.l a6,a0
    movea.w d7,a1
    adda.l a1,a0
    move.b #'*',[-6,a0]
    addq.w #1,d7
    PutExtension:
    movea.w d7,a0
    adda.l a6,a0
    clr.b [-6,a0]
    movea.l [Frame::PATTERN,a6],a0
    move.b #'.',[a0]
    addq.l #1,[Frame::PATTERN,a6]
    move.l [Frame::PATTERN,a6],[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra Return
    bra StepPlace
    NextLetter:
    addq.w #1,d7
    StepPlace:
    addq.l #1,[Frame::PATTERN,a6]
    TestIfEnd:
    movea.l [Frame::PATTERN,a6],a0
    tst.b [a0]
    bne.w TestPeriod

    ; There is no period.
    move.l [Frame::PATTERN,a6],[a7]
    move.l #AllFilesPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D7
.endproc

;; Takes the selection from the item that <GetNextSelected> has found last, without drawing it.
.proc DeselectItem
    .enum Frame
        LOCALS = -8
        ITEMS = -4
    .endenum
    link a6,#Frame::LOCALS
    cmpi.w #1,[SelectionIsInWindow]
    bne OnDesktop
    movea.l [SelectedWindow],a0
    move.l [DesktopWindow::ITEMS,a0],[Frame::ITEMS,a6]
    move.w [LastSelected],d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    movea.l d0,a0
    clr.w [FolderItem::STATE,a0]
    bra Return
    OnDesktop:
    move.w [LastSelected],d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopTreeAddress],d0
    movea.l d0,a0
    clr.w [ScreenObject::STATE,a0]
    Return:
    ReturnGem 0
.endproc

;; Finds the object of the desktop or of a window that is at a place on the screen. An icon counts where its picture or
;; its name is.
;; In: a7 = the stack, with the return address, the address of the tree; the place, a column and a line, two words; and
;;   1 to take the first object there, or 0 for the last one, which is drawn on top
;; Out: d0 = the object, 0 for the tree's own area, or -1 when the place is outside
.proc FindIconAt
    .enum Frame
        LOCALS = -$16
        AREA = -$16
        DETAILS = -$E
        OBJECT_Y = -$A
        OBJECT_X = -8
        TREE_Y = -6
        TREE_X = -4
        ANSWER = -2
        TREE = 8
        X = $C
        Y = $E
        TAKES_FIRST = $10
    .endenum
    ; D7 and D6: the place. D5: the object. D4: the last one. A5: the tree.
    link a6,#Frame::LOCALS

    ; The places of the objects are counted from the tree's.
    movem.l d3-d7/a5,-[a7]
    movea.l [Frame::TREE,a6],a5
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    move.w #-1,[Frame::ANSWER,a6]
    move.w [ScreenObject::X,a5],[Frame::TREE_X,a6]
    move.w [ScreenObject::Y,a5],[Frame::TREE_Y,a6]
    move.w [ScreenObject::LAST,a5],d4
    moveq #1,d5
    bra.w TestIfLast
    TestObject:
    movea.l a5,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #7,[ScreenObject::FLAGS + 1,a0] ; <ObjectFlag::HIDDEN>
    bne.w NextObject
    movea.l a5,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmpi.w #ObjectKind::ICON,[ScreenObject::KIND,a0]
    bne.w TestBox

    ; An icon has two areas: its picture, and its label.
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::X,a5,d0.l],d0
    add.w [Frame::TREE_X,a6],d0
    move.w d0,[Frame::OBJECT_X,a6]
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::Y,a5,d0.l],d0
    add.w [Frame::TREE_Y,a6],d0
    move.w d0,[Frame::OBJECT_Y,a6]
    movea.l a5,a0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.l [ScreenObject::DETAILS,a0],[Frame::DETAILS,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    addi.l #IconDetails::AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::OBJECT_X,a6],d0
    add.w d0,[Frame::AREA,a6]
    move.w [Frame::OBJECT_Y,a6],d0
    add.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    bne IsInPicture

    ; Is it in the label?
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    addi.l #IconDetails::LABEL_AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::OBJECT_X,a6],d0
    add.w d0,[Frame::AREA,a6]
    move.w [Frame::OBJECT_Y,a6],d0
    add.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq IconTested
    move.w d5,[Frame::ANSWER,a6]
    IconTested:
    bra IconDone
    IsInPicture:
    move.w d5,[Frame::ANSWER,a6]
    IconDone:
    bra TestIfFound

    ; Anything else has one.
    TestBox:
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.l a5,d0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::TREE_X,a6],d0
    add.w d0,[Frame::AREA,a6]
    move.w [Frame::TREE_Y,a6],d0
    add.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq TestIfFound
    move.w d5,[Frame::ANSWER,a6]
    TestIfFound:
    cmpi.w #-1,[Frame::ANSWER,a6]
    beq NextObject
    tst.w [Frame::TAKES_FIRST,a6]
    bne TestOutside
    NextObject:
    addq.w #1,d5
    TestIfLast:
    cmp.w d4,d5
    ble.w TestObject

    ; Nothing is there: is it inside at all?
    TestOutside:
    cmpi.w #-1,[Frame::ANSWER,a6]
    bne Finish
    move.l a5,[a7]
    addi.l #ScreenObject::X,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq Finish
    clr.w [Frame::ANSWER,a6]
    Finish:
    move.w [Frame::ANSWER,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Looks for a selected item, in the windows from the top on and then on the desktop, and sets <ObjectIsInWindow>,
;; <WindowOfSelection>, <SelectedObject> and <HasSelectedObject>.
.proc FindSelectedPlace
    ; D7: the object. D6: the last one. A5: the address of the <DesktopWindow>. A4: its tree.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    move.w #1,[ObjectIsInWindow]
    CallGem GetTopWindow
    movea.l d0,a5
    bra TestIfMore
    TestWindow:
    movea.l [DesktopWindow::TREE,a5],a4
    movea.l [DesktopWindow::TREE,a5],a0
    move.w [ScreenObject::LAST,a0],d6
    moveq #1,d7
    bra TestIfLast

    ; It has to be selected, not hidden, and to be seen.
    TestObject:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq NextObject
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    cmpi.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    beq NextObject
    move.w d7,[a7]
    move.l a4,-[a7]
    CallGem IsObjectVisible
    addq.l #4,a7
    tst.w d0
    beq NextObject
    move.w d7,[SelectedObject]
    move.l a5,[WindowOfSelection]
    move.w #1,[HasSelectedObject]
    moveq #1,d0
    move.w d0,[HasSelectedObject]
    bra Return
    NextObject:
    addq.w #1,d7
    TestIfLast:
    cmp.w d6,d7
    ble TestObject
    CallGem GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne TestWindow

    ; Then the desktop.
    clr.w [ObjectIsInWindow]
    clr.l [WindowOfSelection]
    move.l #SelectedObject,[a7]
    move.l [DesktopTreeAddress],-[a7]
    move.w #1,-[a7]
    CallNear FindSelectedObject
    addq.l #6,a7
    move.w d0,[HasSelectedObject]
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Finds out where the selected items are, and sets <SelectionIsInWindow>, <SelectedWindow> and <HasSelection>.
.proc FindSelection
    .enum Frame
        LOCALS = -2
        OBJECT = -2
    .endenum
    ; D7: the item. A5: the address of the <DesktopWindow>. A4: that of its first <FolderItem>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    clr.l [SelectedWindow]
    clr.w [SelectionIsInWindow]
    CallGem GetTopWindow
    movea.l d0,a5
    bra TestIfMore
    TestWindow:
    movea.l [DesktopWindow::ITEMS,a5],a4
    clr.w d7
    bra TestIfAll
    TestItem:
    movea.l a4,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #0,[FolderItem::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq NextItem
    move.l a5,[SelectedWindow]
    move.w #1,[SelectionIsInWindow]
    moveq #1,d0
    move.w d0,[HasSelection]
    bra Return
    NextItem:
    addq.w #1,d7
    TestIfAll:
    cmp.w [DesktopWindow::ITEM_COUNT,a5],d7
    blt TestItem
    CallGem GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne TestWindow
    move.l a6,[a7]
    subq.l #2,[a7]
    move.l [DesktopTreeAddress],-[a7]
    move.w #1,-[a7]
    CallNear FindSelectedObject
    addq.l #6,a7
    move.w d0,[HasSelection]
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Goes on to the next selected item, for <GetFirstSelected>.
;; In: a7 = the stack, with the return address, the address for the address of its path, and that for its kind,
;;   <DesktopKind>, a word
;; Out: d0 = 1, or 0 when there is no other
.proc GetNextSelected
    .enum Frame
        LOCALS = -6
        ITEM_PATH = -6
        COUNT = -2
        PATH = 8
        KIND = $C
    .endenum
    ; D7: the item. A5: the address of the first <FolderItem>.
    link a6,#Frame::LOCALS

    ; The items of the window, when the selection is in one.
    movem.l d6-d7/a5,-[a7]
    cmpi.w #1,[SelectionIsInWindow]
    bne.w OnDesktop
    movea.l [SelectedWindow],a0
    movea.l [DesktopWindow::ITEMS,a0],a5
    movea.l [SelectedWindow],a0
    move.w [DesktopWindow::ITEM_COUNT,a0],[Frame::COUNT,a6]
    move.w [NextSelected],d7
    bra.w TestIfAll
    TestItem:
    movea.l a5,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #0,[FolderItem::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq.w NextItem

    ; A folder's path gets the pattern for all files.
    move.l a5,d0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #FolderItem::NAME,[a7]
    move.l [SelectedWindow],-[a7]
    CallGem GetItemPath
    addq.l #4,a7
    move.l d0,[Frame::ITEM_PATH,a6]
    movea.l a5,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    beq IsFile
    move.l [Frame::ITEM_PATH,a6],[a7]
    move.l #FolderFiles,-[a7]
    CallGem AppendText
    addq.l #4,a7
    addq.w #1,[FoldersSelected]
    movea.l [Frame::KIND,a6],a0
    move.w #DesktopKind::WINDOW_FOLDER,[a0]
    bra PutPath
    IsFile:
    movea.l [Frame::KIND,a6],a0
    move.w [SelectionIsInWindow],[a0]
    PutPath:
    movea.l [Frame::PATH,a6],a0
    move.l [Frame::ITEM_PATH,a6],[a0]
    move.w d7,[LastSelected]
    move.w d7,d0
    addq.w #1,d0
    move.w d0,[NextSelected]
    moveq #1,d0
    bra Return
    NextItem:
    addq.w #1,d7
    TestIfAll:
    cmp.w [Frame::COUNT,a6],d7
    blt.w TestItem
    clr.w d0
    bra Return
    bra Return

    ; The desktop's icons.
    OnDesktop:
    move.l [Frame::KIND,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallNear GetNextIcon
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Finds the first selected item, on the desktop or in a window. The routines <GetNextSelected> and <DeselectItem> go on
;; from there.
;; In: a7 = the stack, with the return address, the address for the address of its path, and that for its kind,
;;   <DesktopKind>, a word
;; Out: d0 = 1, or 0 when nothing is selected, or on the desktop only icons without a path, such as the trash can
.proc GetFirstSelected
    .enum Frame
        LOCALS = -4
        ITEMS = -4
        PATH = 8
        KIND = $C
    .endenum
    ; D7: the item. D6: their number. A5: the address of the <DesktopWindow>.
    link a6,#Frame::LOCALS

    ; Is it on the desktop?
    movem.l d5-d7/a5,-[a7]
    clr.w [FoldersSelected]
    clr.w [SelectionIsInWindow]
    clr.l [SelectedWindow]
    move.l #NextSelected,[a7]
    move.l [DesktopTreeAddress],-[a7]
    move.w #1,-[a7]
    CallNear FindSelectedObject
    addq.l #6,a7
    tst.w d0
    beq TestWindows
    move.l [Frame::KIND,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallNear GetNextSelected
    addq.l #4,a7
    bra Return

    ; Or in a window?
    TestWindows:
    CallGem GetTopWindow
    movea.l d0,a5
    bra TestIfMore
    TestWindow:
    move.l [DesktopWindow::ITEMS,a5],[Frame::ITEMS,a6]
    move.w [DesktopWindow::ITEM_COUNT,a5],d6
    clr.w d7
    bra TestIfAll
    TestItem:
    move.w d7,d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    movea.l d0,a0
    btst #0,[FolderItem::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq NextItem
    move.w d7,[NextSelected]
    move.w #1,[SelectionIsInWindow]
    move.l a5,[SelectedWindow]
    move.l [Frame::KIND,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallNear GetNextSelected
    addq.l #4,a7
    bra Return
    NextItem:
    addq.w #1,d7
    TestIfAll:
    cmp.w d6,d7
    blt TestItem
    CallGem GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne TestWindow
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Finds what is at a place on the screen: something in a window, a window, or an icon of the desktop.
;; In: a7 = the stack, with the return address, the place, a column and a line, two words; the address for the address
;;   of the <DesktopWindow>; and those for the object and for 1 in a window or 0 on the desktop, two words. The object
;;   is 0 for no icon
;; Out: d0 = 1, or 0 when there is nothing of the Desktop
.proc FindUnderMouse
    .enum Frame
        X = 8
        Y = $A
        WINDOW = $C
        OBJECT = $10
        IS_IN_WINDOW = $14
    .endenum
    ; D7 and D6: the place. D5: the object. A5: the address of the <DesktopWindow>.
    link a6,#0

    ; The windows, from the top on.
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    CallGem GetTopWindow
    movea.l d0,a5
    bra TestIfMore
    TestWindow:
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq NextWindow
    movea.l [Frame::WINDOW,a6],a0
    move.l a5,[a0]
    movea.l [Frame::IS_IN_WINDOW,a6],a0
    move.w #1,[a0]

    ; Inside, is there an item?
    movea.l [Frame::OBJECT,a6],a0
    clr.w [a0]
    move.l a5,[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq InWindow
    move.w #1,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.l [DesktopWindow::TREE,a5],-[a7]
    CallNear FindIconAt
    addq.l #8,a7
    move.w d0,d5
    cmp.w #-1,d5
    beq InWindow
    movea.l [Frame::OBJECT,a6],a0
    move.w d5,[a0]
    InWindow:
    moveq #1,d0
    bra Return
    NextWindow:
    CallGem GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne TestWindow

    ; The desktop.
    clr.w [a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.l [DesktopTreeAddress],-[a7]
    CallNear FindIconAt
    addq.l #8,a7
    move.w d0,d5
    cmp.w #-1,d5
    beq NotFoundHere
    movea.l [Frame::OBJECT,a6],a0
    move.w d5,[a0]
    movea.l [Frame::IS_IN_WINDOW,a6],a0
    clr.w [a0]
    movea.l [Frame::WINDOW,a6],a0
    move.l #0,[a0]
    moveq #1,d0
    bra Return
    NotFoundHere:
    clr.w d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Finds the next selected object of a tree that isn't hidden.
;; In: a7 = the stack, with the return address, the object to start with, a word, the address of the tree, and that for
;;   the object, a word
;; Out: d0 = 1, or 0 when there is none
.proc FindSelectedObject
    .enum Frame
        FIRST = 8
        TREE = $A
        ANSWER = $E
    .endenum
    ; D7: the last object. D6: the object. A5: the tree.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::TREE,a6],a5
    move.w [ScreenObject::LAST,a5],d7
    move.w [Frame::FIRST,a6],d6
    bra TestIfLast
    TestObject:
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #7,[ScreenObject::FLAGS + 1,a0] ; <ObjectFlag::HIDDEN>
    bne NextObject
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq NextObject
    movea.l [Frame::ANSWER,a6],a0
    move.w d6,[a0]
    moveq #1,d0
    bra Return
    NextObject:
    addq.w #1,d6
    TestIfLast:
    cmp.w d7,d6
    ble TestObject
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Goes on to the next selected icon of the desktop that has a path, for <GetNextSelected>.
;; In: a7 = the stack, with the return address, the address for the address of its path, and that for its kind,
;;   <DesktopKind>, a word
;; Out: d0 = 1, or 0 when there is no other
.proc GetNextIcon
    .enum Frame
        LOCALS = -4
        ICON_KIND = -2
        PATH = 8
        KIND = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    bra.w FindIcon
    UseIcon:
    move.w [NextSelected],d0
    muls #DesktopIcon::SIZE,d0
    movea.l d0,a5
    adda.l [DesktopIcons],a5
    move.w [a5],[Frame::ICON_KIND,a6]
    cmpi.w #DesktopKind::DRIVE,[Frame::ICON_KIND,a6]
    bne TestIfPath

    ; A drive has its root as the path.
    move.l #CommandText,[a7]
    move.l #DrivePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.b [DesktopIcon::ICON + IconDetails::LETTER + 1,a5],[CommandText]
    movea.l [Frame::PATH,a6],a0
    move.l #CommandText,[a0]
    movea.l [Frame::KIND,a6],a0
    move.w [Frame::ICON_KIND,a6],[a0]
    bra KeepPlace
    bra FindIcon
    TestIfPath:
    tst.l [DesktopIcon::PATH,a5]
    beq NextIcon
    movea.l [Frame::PATH,a6],a0
    move.l [DesktopIcon::PATH,a5],[a0]
    movea.l [Frame::KIND,a6],a0
    move.w [Frame::ICON_KIND,a6],[a0]
    cmpi.w #DesktopKind::FOLDER,[Frame::ICON_KIND,a6]
    bne KeepPlace
    addq.w #1,[FoldersSelected]
    KeepPlace:
    move.w [NextSelected],[LastSelected]
    addq.w #1,[NextSelected]
    moveq #1,d0
    bra Return
    bra FindIcon
    NextIcon:
    addq.w #1,[NextSelected]
    FindIcon:
    move.l #NextSelected,[a7]
    move.l [DesktopTreeAddress],-[a7]
    move.w [NextSelected],-[a7]
    CallNear FindSelectedObject
    addq.l #6,a7
    tst.w d0
    bne.w UseIcon
    clr.w d0
    Return:
    ReturnGem SAVED_A5
.endproc
