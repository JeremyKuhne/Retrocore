; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE WINDOWS OF THE DESKTOP
;;
;; The Desktop's windows: their places, sliders and texts, how they are read again, moved and drawn. Tos.asm describes
;; the system as a whole.

;; Shows in a window's information line how many items there are, or how many are selected, and their bytes.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc SetInfoLine
    .enum Frame
        LOCALS = -$1C
        TEXT = -$1C
        BYTES = -$18
        COUNT = -$14
        SELECTED_BYTES = -$A
        ALL_BYTES = -6
        SELECTED = -2
        WINDOW = 8
    .endenum
    ; D7: the item. A5: the address of the first <FolderItem>.
    link a6,#Frame::LOCALS

    ; Count the bytes of all items, and of the selected ones.
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a0
    movea.l [DesktopWindow::ITEMS,a0],a5
    clr.w [Frame::SELECTED,a6]
    clr.l [Frame::ALL_BYTES,a6]
    clr.l [Frame::SELECTED_BYTES,a6]
    clr.w d7
    bra TestIfAll
    AddItem:
    movea.l a5,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    move.l [FolderItem::BYTES,a0],d0
    add.l d0,[Frame::ALL_BYTES,a6]
    movea.l a5,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #0,[FolderItem::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq NextItem
    movea.l a5,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    move.l [FolderItem::BYTES,a0],d0
    add.l d0,[Frame::SELECTED_BYTES,a6]
    addq.w #1,[Frame::SELECTED,a6]
    NextItem:
    addq.w #1,d7
    TestIfAll:
    movea.l [Frame::WINDOW,a6],a0
    cmp.w [DesktopWindow::ITEM_COUNT,a0],d7
    blt AddItem
    tst.w [Frame::SELECTED,a6]
    beq CountAll

    ; The text about the selected ones.
    move.l [Frame::SELECTED_BYTES,a6],[Frame::BYTES,a6]
    move.w [Frame::SELECTED,a6],[Frame::COUNT,a6]
    cmpi.w #1,[Frame::SELECTED,a6]
    bne SelectedItems
    move.l #SelectedItemText,d0
    bra PutSelected
    SelectedItems:
    move.l #SelectedItemsText,d0
    PutSelected:
    move.l d0,[Frame::TEXT,a6]
    bra PutLine

    ; The text about all of them.
    CountAll:
    move.l [Frame::ALL_BYTES,a6],[Frame::BYTES,a6]
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::ITEM_COUNT,a0],[Frame::COUNT,a6]
    movea.l [Frame::WINDOW,a6],a0
    cmpi.w #1,[DesktopWindow::ITEM_COUNT,a0]
    bne AllItems
    move.l #OneItemText,d0
    bra PutAll
    AllItems:
    move.l #ItemsText,d0
    PutAll:
    move.l d0,[Frame::TEXT,a6]
    PutLine:
    move.l a6,[a7]
    addi.l #Frame::BYTES,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    addi.l #DesktopWindow::INFO,[a7]
    CallGem FormatText
    addq.l #8,a7
    clr.w [a7]
    clr.w -[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    addi.l #DesktopWindow::INFO,[a7]
    move.w #WindowField::INFO,-[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::HANDLE,a0],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Goes on to the next open window down, for <GetTopWindow>.
;; Out: d0 = the address of its <DesktopWindow>, or 0
.proc GetNextWindow
    .enum Frame
        LOCALS = -8
        WINDOW = -4
    .endenum
    link a6,#Frame::LOCALS
    bra TestIfMore
    TestIfOpen:
    move.l [WindowIterator],[Frame::WINDOW,a6]
    movea.l [WindowIterator],a0
    move.l [a0],[WindowIterator]
    movea.l [Frame::WINDOW,a6],a0
    cmpi.w #-1,[DesktopWindow::HANDLE,a0]
    beq TestIfMore
    move.l [Frame::WINDOW,a6],d0
    bra Return
    TestIfMore:
    tst.l [WindowIterator]
    bne TestIfOpen
    clr.l d0
    Return:
    ReturnGem 0
.endproc

;; Finds the Desktop's window that lies on top.
;; Out: d0 = the address of its <DesktopWindow>, or 0
.proc GetTopWindow
    link a6,#-4
    move.l [FirstDesktopWindow],[WindowIterator]
    bsr GetNextWindow
    ReturnGem 0
.endproc

.if TOS_VERSION >= $206
;; Reads the folder again in each window that shows one of a drive. A folder that has gone gives way to the top level.
;; In: a7 = the stack, with the return address, the address of a path that starts with the drive's letter
.proc RenewDriveWindows
    .enum Frame
        PATH = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    bsr GetTopWindow
    movea.l d0,a5
    bra TestIfMore

    ; Does it show the drive?
    TestWindow:
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    movea.l [DesktopWindow::PATH,a5],a1
    move.b [a1],d1
    ext.w d1
    cmp.w d1,d0
    bne NextWindow
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallGem FillWindow
    adda.l #10,a7
    tst.w d0
    bne NextWindow

    ; The folder has gone: show the drive's root.
    move.l [DesktopWindow::PATH,a5],[a7]
    addq.l #2,[a7]
    move.l #FolderFiles,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallGem FillWindow
    adda.l #10,a7
    NextWindow:
    CallNear GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne TestWindow
    ReturnGem SAVED_A5
.endproc
.endif

;; Reads the folder again in each window that shows a path or a drive.
;; In: a7 = the stack, with the return address, the address of the path, or of an empty text for all windows; 1 for
;;   windows with just this path, or 0 for its whole drive; and 1 to have GEMDOS look at the disk again, two words
.proc RenewWindows
    .enum Frame
        PATH = 8
        ONLY_PATH = $C
        RENEWS_DISK = $E
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    .if TOS_VERSION >= $206
    CallNear GetTopWindow
    .else
    CallNearest GetTopWindow
    .endif
    movea.l d0,a5
    bra.w TestIfMore
    TestWindow:
    movea.l [Frame::PATH,a6],a0
    tst.b [a0]
    beq ReadAgain

    ; Compare the whole path.
    tst.w [Frame::ONLY_PATH,a6]
    beq TestDrive
    move.l [DesktopWindow::PATH,a5],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne ReadAgain
    bra NextWindow

    ; Compare the drive.
    TestDrive:
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    movea.l [DesktopWindow::PATH,a5],a1
    move.b [a1],d1
    ext.w d1
    cmp.w d1,d0
    bne NextWindow
    ReadAgain:
    move.w [Frame::RENEWS_DISK,a6],[a7]
    move.l a5,-[a7]
    bsr ReadFolderAgain
    addq.l #4,a7
    tst.w d0
    bne NextWindow

    ; The disk can't be read: show the drive's root.
    move.l [DesktopWindow::PATH,a5],[a7]
    addq.l #2,[a7]
    move.l #FolderFiles,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w [a7]
    move.l a5,-[a7]
    bsr ReadFolderAgain
    addq.l #4,a7
    NextWindow:
    CallNear GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne TestWindow
    ReturnGem SAVED_A5
.endproc

;; Does <RenewWindows> without looking at the disk again.
;; In: a7 = the stack, with the return address, the address of the path, and 1 for windows with just this path, or 0 for
;;   its whole drive, a word
.proc RenewPathWindows
    .enum Frame
        PATH = 8
        ONLY_PATH = $C
    .endenum
    link a6,#-4
    clr.w [a7]
    move.w [Frame::ONLY_PATH,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallNear RenewWindows
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Reads the folder of a window again.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and 1 to have GEMDOS look at the
;;   disk again, a word
;; Out: d0 = 0 when the disk can't be read; otherwise 1, or what <FillWindow> gives for the top level when a folder that
;;   has gone gives way to it. Without looking at the disk again, a folder that has gone is left, and d0 = 1
.proc ReadFolderAgain
    .enum Frame
        LOCALS = -$A
        CAN_READ = -6
        PATH = -4
        WINDOW = 8
        RENEWS_DISK = $C
    .endenum
    link a6,#Frame::LOCALS

    ; The cartridge doesn't change.
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::PATH,a0],[Frame::PATH,a6]
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    beq FillAgain
    tst.w [Frame::RENEWS_DISK,a6]
    beq FillAgain
    move.w #1,[a7]
    CallGem ShowBusy
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    CallGem HasFiles
    move.w d0,[Frame::CAN_READ,a6]
    beq EndBusy
    movea.l [Frame::PATH,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    addi.w #-'A' & $FFFF,[a7]
    CallGem RenewDisk
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    tst.w [Frame::CAN_READ,a6]
    bne FillAgain
    clr.w d0
    bra Return
    FillAgain:
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallGem FillWindow
    adda.l #10,a7
    tst.w d0
    bne HasRead

    ; The folder has gone: show the drive's root.
    tst.w [Frame::RENEWS_DISK,a6]
    beq HasRead
    tst.w [Frame::CAN_READ,a6]
    beq HasRead
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::PATH,a0],[a7]
    addq.l #2,[a7]
    move.l #FolderFiles,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallGem FillWindow
    adda.l #10,a7
    bra Return
    HasRead:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Does the menu's Bottom to Top.
.proc RaiseLowestWindow
    .enum Frame
        LOCALS = -$16
        MESSAGE = -$16
        WINDOW = -4
    .endenum
    link a6,#Frame::LOCALS

    ; Find the last window.
    movem.l d7/a5,-[a7]
    CallNear GetTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq Return
    bra TestIfMore
    KeepLast:
    move.l a5,[Frame::WINDOW,a6]
    CallNear GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne KeepLast
    move.l [Frame::WINDOW,a6],d0
    cmp.l [FirstDesktopWindow],d0
    beq Return

    ; Do what a click on it does.
    move.w #GemMessageKind::TO_TOP,[Frame::MESSAGE,a6]
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::HANDLE,a0],[Frame::MESSAGE + GemMessage::WINDOW,a6]
    move.l a6,[a7]
    addi.l #Frame::MESSAGE,[a7]
    CallGem HandleMessage
    Return:
    ReturnGem SAVED_A5
.endproc

;; Makes room for paths with more levels of folders, for all windows at once: doubles <FolderLevels> until it is enough.
;; In: a7 = the stack, with the return address, the levels, a word
;; Out: d0 = 1, or 0 when there is not enough memory
.proc SetFolderLevels
    .enum Frame
        LOCALS = -$C
        ROOM = -$C
        BYTES = -8
        PATH_BYTES = -4
        OLD_LEVELS = -2
        LEVELS = 8
    .endenum
    ; D7: the window. A5: the place in the new memory.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    move.w [FolderLevels],[Frame::OLD_LEVELS,a6]
    bra TestIfEnough
    DoubleLevels:
    move.w [FolderLevels],d0
    asl.w #1,d0
    move.w d0,[FolderLevels]
    TestIfEnough:
    move.w [FolderLevels],d0
    cmp.w [Frame::LEVELS,a6],d0
    ble DoubleLevels

    ; There are 16 paths for the windows and one for the Desktop, with 13 letters for each level. But the 1 is added
    ; after the multiplication: the memory has 16 paths and one byte, and the last window's <DesktopWindow::ITEM_PATH>
    ; lies behind it.
    move.w [FolderLevels],d0
    addq.w #1,d0
    muls #PATH_LEVEL_BYTES,d0
    addq.w #3,d0
    move.w d0,[Frame::PATH_BYTES,a6]
    clr.w d0
    move.w [Frame::PATH_BYTES,a6],d0
    lsl.w #4,d0
    addq.w #1,d0
    swap d0
    clr.w d0
    swap d0
    move.l d0,[Frame::BYTES,a6]
    move.l [Frame::BYTES,a6],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::ROOM,a6]
    movea.l d0,a5
    tst.l [Frame::ROOM,a6]
    beq.w NoMemoryLeft

    ; Move the paths to it.
    move.l a5,[DesktopPath]
    move.w [Frame::PATH_BYTES,a6],d0
    ext.l d0
    adda.l d0,a5
    clr.w d7
    bra.w TestIfAll
    MovePath:
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a0
    movea.l #WindowList,a1
    tst.l [DesktopWindow::PATH,a0,a1.l]
    beq ClearPath
    move.l a5,[a7]
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a0
    movea.l #WindowList,a1
    move.l [DesktopWindow::PATH,a0,a1.l],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra SetPaths
    ClearPath:
    clr.b [a5]
    SetPaths:
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l #WindowList,d0
    movea.l d0,a0
    move.l a5,[DesktopWindow::PATH,a0]
    move.w [Frame::PATH_BYTES,a6],d0
    ext.l d0
    adda.l d0,a5
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l #WindowList,d0
    movea.l d0,a0
    move.l a5,[DesktopWindow::ITEM_PATH,a0]
    move.w [Frame::PATH_BYTES,a6],d0
    ext.l d0
    adda.l d0,a5
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l #WindowList,d0
    movea.l d0,a0
    move.w [FolderLevels],[DesktopWindow::LEVELS,a0]
    addq.w #1,d7
    TestIfAll:
    cmp.w #DESKTOP_WINDOWS,d7
    blt.w MovePath

    ; Free the old ones.
    bsr FreePaths
    move.l [Frame::ROOM,a6],[DesktopWindowMemory]
    moveq #1,d0
    bra Return
    bra KeepOldLevels
    NoMemoryLeft:
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    KeepOldLevels:
    move.w [Frame::OLD_LEVELS,a6],[FolderLevels]
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Gives the memory of the windows' paths back.
.proc FreePaths
    link a6,#-4
    tst.l [DesktopWindowMemory]
    beq Return
    move.l [DesktopWindowMemory],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.l [DesktopWindowMemory]
    Return:
    ReturnGem 0
.endproc

;; Takes the selection from everything in windows.
.proc DeselectAllWindows
    link a6,#0
    movem.l d7/a5,-[a7]
    CallNear GetTopWindow
    movea.l d0,a5
    bra TestIfMore
    DeselectNext:
    move.w #1,[a7]
    move.l a5,-[a7]
    bsr DeselectWindow
    addq.l #4,a7
    CallNear GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne DeselectNext
    ReturnGem SAVED_A5
.endproc

;; Takes the selection from what a window shows.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and 1 to write the information line
;;   again, a word
.proc DeselectWindow
    .enum Frame
        LOCALS = -$10
        AREA = -$10
        IS_VISIBLE = -8
        HAD_SELECTION = -6
        TREE = -4
        WINDOW = 8
        WRITES_INFO = $C
    .endenum
    ; D7: the item. A5: the address of the <DesktopWindow>. A4: that of its first <FolderItem>.
    link a6,#Frame::LOCALS

    ; What part of the window has selected items?
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopWindow::ITEMS,a5],a4
    move.l [DesktopWindow::TREE,a5],[Frame::TREE,a6]
    movea.l [Frame::TREE,a6],a0
    move.w [ScreenObject::SIZE + ScreenObject::HEIGHT,a0],[a7]
    movea.l [Frame::TREE,a6],a0
    move.w [ScreenObject::SIZE + ScreenObject::WIDTH,a0],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindSelectedArea
    adda.l #10,a7
    move.w d0,[Frame::IS_VISIBLE,a6]
    clr.w [Frame::HAD_SELECTION,a6]
    clr.w d7
    bra TestIfAll
    TestItem:
    movea.l a4,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #0,[FolderItem::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq NextItem
    move.w #1,[Frame::HAD_SELECTION,a6]
    movea.l a4,a0
    move.w d7,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    clr.w [FolderItem::STATE,a0]
    NextItem:
    addq.w #1,d7
    TestIfAll:
    cmp.w [DesktopWindow::ITEM_COUNT,a5],d7
    blt TestItem

    ; Have that part drawn.
    tst.w [Frame::HAD_SELECTION,a6]
    beq TestIfInfo
    move.l a5,[a7]
    move.w [DesktopWindow::FIRST_ITEM,a5],-[a7]
    CallGem FillObjects
    addq.l #2,a7
    tst.w [Frame::IS_VISIBLE,a6]
    beq TestIfInfo
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::AREA,[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallNear DrawPieces
    addq.l #6,a7
    TestIfInfo:
    tst.w [Frame::HAD_SELECTION,a6]
    beq Return
    tst.w [Frame::WRITES_INFO,a6]
    beq Return
    move.l a5,[a7]
    CallNear SetInfoLine
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Shows the part of a window that the slider at the right was moved to.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and the slider's place, from 0 to
;;   1000, a word
.proc MoveSliderY
    .enum Frame
        LOCALS = -$A
        DIRECTION = -$A
        STEPS = -8
        LINE = -6
        PRODUCT = -4
        WINDOW = 8
        PLACE = $C
    .endenum
    link a6,#Frame::LOCALS

    ; The line that the place stands for.
    movem.l d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [DesktopWindow::LAST_ROW,a5],d0
    mulu [Frame::PLACE,a6],d0
    move.l d0,[Frame::PRODUCT,a6]
    move.l #WHOLE_SLIDER,-[a7]
    move.l [Frame::PRODUCT,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.w d0,[Frame::LINE,a6]
    move.w [DesktopWindow::ROW,a5],d0
    cmp.w [Frame::LINE,a6],d0
    beq.w Return

    ; How far is it, and which way?
    clr.w d0
    move.w [Frame::LINE,a6],d0
    sub.w [DesktopWindow::ROW,a5],d0
    move.w d0,[Frame::STEPS,a6]
    tst.w [Frame::STEPS,a6]
    bge Down
    neg.w [Frame::STEPS,a6]
    clr.w [Frame::DIRECTION,a6]
    bra TestDistance
    Down:
    move.w #1,[Frame::DIRECTION,a6]

    ; Is some of the content still to be seen? Then scroll.
    TestDistance:
    move.w [DesktopWindow::ROWS_SHOWN,a5],d0
    cmp.w [Frame::STEPS,a6],d0
    ble ShowFar
    move.w [Frame::DIRECTION,a6],[a7]
    move.w [Frame::STEPS,a6],-[a7]
    move.l a5,-[a7]
    CallNear ScrollLines
    addq.l #6,a7
    bra Return

    ; Otherwise set the slider and draw everything.
    ShowFar:
    move.w [Frame::LINE,a6],[DesktopWindow::ROW,a5]
    tst.w [DesktopWindow::LAST_ROW,a5]
    beq AtStart
    move.w [DesktopWindow::ROW,a5],d0
    muls #WHOLE_SLIDER,d0
    move.l d0,[Frame::PRODUCT,a6]
    move.w [DesktopWindow::LAST_ROW,a5],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Frame::PRODUCT,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,[Frame::PRODUCT,a6]
    bra SetSlider
    AtStart:
    clr.l [Frame::PRODUCT,a6]
    SetSlider:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::PRODUCT,a6],d0
    move.w d0,-[a7]
    move.w #WindowField::SLIDER_Y,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    movea.l [DesktopWindow::TREE,a5],a0
    move.w [DesktopWindow::INSIDE + Rectangle::Y,a5],[ScreenObject::Y,a0]
    move.w [DesktopWindow::COLUMNS,a5],d0
    mulu [Frame::LINE,a6],d0
    move.w d0,[DesktopWindow::FIRST_ITEM,a5]
    move.l a5,[a7]
    CallGem RedrawContent
    Return:
    ReturnGem SAVED_A5
.endproc

;; Shows the part of a window that the slider at the bottom was moved to.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and the slider's place, from 0 to
;;   1000, a word
.proc MoveSliderX
    .enum Frame
        LOCALS = -$A
        DIRECTION = -$A
        WIDTH = -8
        X = -6
        PRODUCT = -4
        WINDOW = 8
        PLACE = $C
    .endenum
    ; D7: how many columns it moves. D6: the first column. A5: the address of the <DesktopWindow>. A4: its tree.
    link a6,#Frame::LOCALS

    ; The column that the place stands for.
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [DesktopWindow::LAST_COLUMN,a5],d0
    mulu [Frame::PLACE,a6],d0
    move.l d0,[Frame::PRODUCT,a6]
    move.l #WHOLE_SLIDER,-[a7]
    move.l [Frame::PRODUCT,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.w d0,d6
    cmp.w [DesktopWindow::COLUMN,a5],d6
    beq.w Return

    ; How far is it, and which way?
    move.w d6,d7
    sub.w [DesktopWindow::COLUMN,a5],d7
    tst.w d7
    bge ToRight
    move.w #3,[Frame::DIRECTION,a6]
    neg.w d7
    bra TestDistance
    ToRight:
    move.w #2,[Frame::DIRECTION,a6]

    ; Is some of the content still to be seen? Then scroll.
    TestDistance:
    cmp.w [DesktopWindow::COLUMNS_SHOWN,a5],d7
    bge ShowFar
    move.w [Frame::DIRECTION,a6],[a7]
    move.w d7,-[a7]
    move.l a5,-[a7]
    CallNear ScrollColumns
    addq.l #6,a7
    bra.w Return

    ; Otherwise set the slider and draw everything.
    ShowFar:
    move.w d6,[DesktopWindow::COLUMN,a5]
    tst.w [DesktopWindow::LAST_COLUMN,a5]
    beq AtStart
    move.w [DesktopWindow::COLUMN,a5],d0
    muls #WHOLE_SLIDER,d0
    move.l d0,[Frame::PRODUCT,a6]
    move.w [DesktopWindow::LAST_COLUMN,a5],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Frame::PRODUCT,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,[Frame::PRODUCT,a6]
    bra SetSlider
    AtStart:
    clr.l [Frame::PRODUCT,a6]
    SetSlider:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::PRODUCT,a6],d0
    move.w d0,-[a7]
    move.w #WindowField::SLIDER_X,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.w [DesktopWindow::INSIDE,a5],[Frame::X,a6]
    move.w [DesktopWindow::INSIDE + Rectangle::WIDTH,a5],[Frame::WIDTH,a6]
    movea.l [DesktopWindow::TREE,a5],a4
    move.w [Frame::X,a6],[ScreenObject::X,a4]

    ; The tree starts to the left of the window by the columns that aren't shown.
    move.w [Frame::WIDTH,a6],[ScreenObject::WIDTH,a4]
    muls [WindowCellWidth],d6
    sub.w d6,[ScreenObject::X,a4]
    add.w d6,[ScreenObject::WIDTH,a4]
    move.w [DesktopWindow::INSIDE + Rectangle::HEIGHT,a5],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [DesktopWindow::INSIDE + Rectangle::Y,a5],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l a4,-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Moves a window's content up or down, as far as there is some.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, how many lines, and 1 for later
;;   lines or 0 for earlier ones, two words
.proc ScrollLines
    .enum Frame
        LOCALS = -2
        REST = -2
        WINDOW = 8
        LINES = $C
        DIRECTION = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    cmpi.w #1,[Frame::DIRECTION,a6]
    bne ToEarlier

    ; Later lines: no more than are left.
    move.w [DesktopWindow::LAST_ROW,a5],d0
    sub.w [DesktopWindow::ROW,a5],d0
    move.w d0,[Frame::REST,a6]
    tst.w [Frame::REST,a6]
    beq ScrollDone
    move.w [Frame::LINES,a6],d0
    cmp.w [Frame::REST,a6],d0
    ble ToLater
    move.w [Frame::REST,a6],[Frame::LINES,a6]
    ToLater:
    move.l a5,[a7]
    move.w [DesktopWindow::COLUMNS,a5],d0
    muls [Frame::LINES,a6],d0
    move.w d0,-[a7]
    move.w [DesktopWindow::FIRST_ITEM,a5],d0
    add.w d0,[a7]
    CallGem FillObjects
    addq.l #2,a7
    move.w [Frame::LINES,a6],[a7]
    move.w #1,-[a7]
    move.l a5,-[a7]
    CallNear ScrollWindow
    addq.l #6,a7
    ScrollDone:
    bra Return

    ; Earlier lines.
    ToEarlier:
    tst.w [DesktopWindow::ROW,a5]
    beq Return
    move.w [DesktopWindow::ROW,a5],d0
    sub.w [Frame::LINES,a6],d0
    bge ScrollBack
    move.w [DesktopWindow::ROW,a5],[Frame::LINES,a6]
    ScrollBack:
    move.l a5,[a7]
    move.w [DesktopWindow::FIRST_ITEM,a5],-[a7]
    move.w [DesktopWindow::COLUMNS,a5],d0
    muls [Frame::LINES,a6],d0
    sub.w d0,[a7]
    CallGem FillObjects
    addq.l #2,a7
    move.w [Frame::LINES,a6],[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallNear ScrollWindow
    addq.l #6,a7
    Return:
    ReturnGem SAVED_A5
.endproc

;; Moves a window's content to the left or right, as far as there is some.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, how many columns, and 2 for those at
;;   the right or 3 for those at the left, two words
.proc ScrollColumns
    .enum Frame
        WINDOW = 8
        COLUMNS = $C
        DIRECTION = $E
    .endenum
    ; D7: the number of columns. A5: the address of the <DesktopWindow>.
    link a6,#0

    ; To the left.
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [Frame::COLUMNS,a6],d7
    cmpi.w #3,[Frame::DIRECTION,a6]
    bne ToTheRight
    tst.w [DesktopWindow::COLUMN,a5]
    ble ScrollDone
    move.w [DesktopWindow::COLUMN,a5],d0
    sub.w d7,d0
    bge ScrollLeft
    move.w [DesktopWindow::COLUMN,a5],d7
    ScrollLeft:
    move.w d7,[a7]
    move.w #3,-[a7]
    move.l a5,-[a7]
    bsr ScrollWindow
    addq.l #6,a7
    ScrollDone:
    bra Return

    ; To the right.
    ToTheRight:
    move.w [DesktopWindow::COLUMN,a5],d0
    cmp.w [DesktopWindow::LAST_COLUMN,a5],d0
    bge Return
    move.w d7,d0
    add.w [DesktopWindow::COLUMN,a5],d0
    cmp.w [DesktopWindow::LAST_COLUMN,a5],d0
    ble ScrollRight
    move.w [DesktopWindow::LAST_COLUMN,a5],d7
    sub.w [DesktopWindow::COLUMN,a5],d7
    ScrollRight:
    move.w d7,[a7]
    move.w #2,-[a7]
    move.l a5,-[a7]
    bsr ScrollWindow
    addq.l #6,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Copies what stays in a window to its new place, draws the rest, and sets the slider.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, the direction as for <ScrollLines>
;;   and <ScrollColumns>, and how many lines or columns, two words
.proc ScrollWindow
    .enum Frame
        LOCALS = -$36
        AREA = -$2E
        OBJECT = -$2A
        HEIGHT = -$28
        WIDTH = -$26
        DISTANCE = -$24
        BOTTOM = -$22
        PLACE = -$20
        SCREEN = -$1C
        FROM = -$18
        TO = -$10
        TO_CORNERS = -8
        WINDOW = 8
        DIRECTION = $C
        STEPS = $E
    .endenum
    ; D7 and D6: the left and the top of what is drawn. A5: the address of the <DesktopWindow>. A4: its tree.
    link a6,#Frame::LOCALS

    ; The part of the inside that is on the screen, and its corners.
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w #HIDE_POINTER,[a7]
    CallGem SetPointer
    movea.l [DesktopWindow::TREE,a5],a4
    clr.l [Frame::SCREEN,a6]
    move.l a6,[a7]
    addi.l #Frame::FROM,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::FROM,[a7]
    move.l #DesktopSpace,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    move.w [Frame::FROM,a6],d7
    move.w [Frame::FROM + Rectangle::Y,a6],d6
    move.w [Frame::FROM + Rectangle::WIDTH,a6],[Frame::WIDTH,a6]
    move.w [Frame::FROM + Rectangle::HEIGHT,a6],[Frame::HEIGHT,a6]
    move.w [Frame::FROM + Rectangle::WIDTH,a6],d0
    add.w [Frame::FROM,a6],d0
    move.w d0,[Frame::FROM + Rectangle::WIDTH,a6]
    move.w [Frame::FROM + Rectangle::Y,a6],d0
    add.w [Frame::FROM + Rectangle::HEIGHT,a6],d0
    move.w d0,[Frame::FROM + Rectangle::HEIGHT,a6]
    move.w [Frame::FROM + Rectangle::HEIGHT,a6],[Frame::BOTTOM,a6]
    move.l a6,[a7]
    addi.l #Frame::FROM,[a7]
    move.w #1,-[a7]
    CallGem SetClippingArea
    addq.l #2,a7

    ; Up and down, or to the sides?
    tst.w [Frame::DIRECTION,a6]
    beq UpOrDown
    cmpi.w #1,[Frame::DIRECTION,a6]
    bne.w Sideways

    ; The distance is the bottom of the last object in that many lines.
    UpOrDown:
    move.w [DesktopWindow::COLUMNS,a5],d0
    muls [Frame::STEPS,a6],d0
    move.w d0,[Frame::OBJECT,a6]
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::HEIGHT,a4,d0.l],d0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    move.w [ScreenObject::Y,a4,d1.l],d1
    add.w d1,d0
    move.w d0,[Frame::DISTANCE,a6]
    move.w d6,d0
    add.w [Frame::HEIGHT,a6],d0
    subq.w #1,d0
    move.w d0,[Frame::FROM + Rectangle::HEIGHT,a6]
    move.w d0,[Frame::TO_CORNERS + Rectangle::HEIGHT,a6]
    move.w d6,d0

    ; What stays is copied from one place to the other.
    add.w [Frame::DISTANCE,a6],d0
    move.w d0,[Frame::FROM + Rectangle::Y,a6]
    move.w [Frame::FROM + Rectangle::Y,a6],d0
    cmp.w [Frame::FROM + Rectangle::HEIGHT,a6],d0
    ble PutCorners
    move.w [Frame::FROM + Rectangle::HEIGHT,a6],[Frame::FROM + Rectangle::Y,a6]
    PutCorners:
    move.w [Frame::FROM + Rectangle::Y,a6],[Frame::TO_CORNERS + Rectangle::Y,a6]
    move.w d7,d0
    move.w d0,[Frame::FROM,a6]
    move.w d0,[Frame::TO,a6]
    move.w d0,[Frame::TO_CORNERS,a6]
    move.w d7,d0
    add.w [Frame::WIDTH,a6],d0
    subq.w #1,d0
    move.w d0,[Frame::FROM + Rectangle::WIDTH,a6]
    move.w d0,[Frame::TO + Rectangle::WIDTH,a6]
    move.w d0,[Frame::TO_CORNERS + Rectangle::WIDTH,a6]
    move.w d6,[Frame::TO + Rectangle::Y,a6]
    move.w [Frame::FROM + Rectangle::HEIGHT,a6],d0
    sub.w [Frame::FROM + Rectangle::Y,a6],d0
    add.w [Frame::TO + Rectangle::Y,a6],d0
    move.w d0,[Frame::TO + Rectangle::HEIGHT,a6]
    tst.w [Frame::DIRECTION,a6]
    bne ToLater

    ; Earlier lines: copy the other way, and draw the top.
    move.w [Frame::STEPS,a6],d0
    sub.w d0,[DesktopWindow::ROW,a5]
    lea [Frame::TO,a6],a0
    move.l a0,[Frame::AREA,a6]
    move.w [Frame::TO + Rectangle::Y,a6],d6
    bra TestIfStays

    ; Later lines: draw the bottom.
    ToLater:
    move.w [Frame::STEPS,a6],d0
    add.w d0,[DesktopWindow::ROW,a5]
    lea [Frame::FROM,a6],a0
    move.l a0,[Frame::AREA,a6]
    move.w [Frame::TO + Rectangle::HEIGHT,a6],d6

    ; Does something stay?
    TestIfStays:
    movea.l [Frame::AREA,a6],a0
    move.w [Rectangle::Y,a0],d0
    cmp.w [Frame::BOTTOM,a6],d0
    bgt DrawAll
    move.l a6,[a7]
    addi.l #Frame::SCREEN,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SCREEN,[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w #LogicRules::COPY,-[a7]
    CallGem VdiCopyOpaque
    adda.l #10,a7
    bra DrawNewLines
    DrawAll:
    move.w [DesktopWindow::INSIDE + Rectangle::Y,a5],d6
    DrawNewLines:
    move.w [Frame::DISTANCE,a6],[a7]
    addq.w #1,[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l a4,-[a7]
    CallGem DrawObjectsAndYield

    ; Set the slider.
    adda.l #14,a7
    tst.w [DesktopWindow::LAST_ROW,a5]
    beq AtTop
    move.w [DesktopWindow::ROW,a5],d0
    muls #WHOLE_SLIDER,d0
    move.l d0,[Frame::PLACE,a6]
    move.w [DesktopWindow::LAST_ROW,a5],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,[Frame::PLACE,a6]
    bra SetSliderY
    AtTop:
    clr.l [Frame::PLACE,a6]
    SetSliderY:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::PLACE,a6],d0
    move.w d0,-[a7]
    move.w #WindowField::SLIDER_Y,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    bra.w BringPointer

    ; The distance is the right edge of the object in that column of the first line.
    Sideways:
    move.w [Frame::STEPS,a6],d0
    muls #ScreenObject::SIZE,d0
    move.w [ScreenObject::WIDTH,a4,d0.l],d0
    move.w [Frame::STEPS,a6],d1
    muls #ScreenObject::SIZE,d1
    move.w [ScreenObject::X,a4,d1.l],d1
    add.w d1,d0
    move.w d0,[Frame::DISTANCE,a6]
    move.w d7,d0
    add.w [Frame::WIDTH,a6],d0
    subq.w #1,d0
    move.w d0,[Frame::FROM + Rectangle::WIDTH,a6]
    move.w d0,[Frame::TO_CORNERS + Rectangle::WIDTH,a6]
    move.w d7,d0
    add.w [Frame::DISTANCE,a6],d0
    move.w d0,[Frame::FROM,a6]
    move.w [Frame::FROM + Rectangle::WIDTH,a6],d0
    cmp.w [Frame::FROM,a6],d0
    bge PutSideCorners
    move.w [Frame::FROM + Rectangle::WIDTH,a6],[Frame::FROM,a6]
    PutSideCorners:
    move.w [Frame::FROM,a6],[Frame::TO_CORNERS,a6]
    move.w d6,d0
    move.w d0,[Frame::FROM + Rectangle::Y,a6]
    move.w d0,[Frame::TO + Rectangle::Y,a6]
    move.w d0,[Frame::TO_CORNERS + Rectangle::Y,a6]
    move.w d6,d0
    add.w [Frame::HEIGHT,a6],d0
    subq.w #1,d0
    move.w d0,[Frame::FROM + Rectangle::HEIGHT,a6]
    move.w d0,[Frame::TO_CORNERS + Rectangle::HEIGHT,a6]
    move.w d0,[Frame::TO + Rectangle::HEIGHT,a6]
    move.w d7,[Frame::TO,a6]
    move.w [Frame::FROM + Rectangle::WIDTH,a6],d0
    sub.w [Frame::FROM,a6],d0
    add.w [Frame::TO,a6],d0
    move.w d0,[Frame::TO + Rectangle::WIDTH,a6]
    cmpi.w #3,[Frame::DIRECTION,a6]
    bne ToRight

    ; Columns at the left: copy the other way, and draw the left side.
    move.w [Frame::STEPS,a6],d0
    sub.w d0,[DesktopWindow::COLUMN,a5]
    move.w [Frame::DISTANCE,a6],d0
    add.w d0,[ScreenObject::X,a4]
    move.w [Frame::DISTANCE,a6],d0
    sub.w d0,[ScreenObject::WIDTH,a4]
    move.w [Frame::TO,a6],d7
    lea [Frame::TO,a6],a0
    move.l a0,[Frame::AREA,a6]
    bra TestIfSideStays

    ; Columns at the right: draw the right side.
    ToRight:
    move.w [Frame::STEPS,a6],d0
    add.w d0,[DesktopWindow::COLUMN,a5]
    move.w [Frame::DISTANCE,a6],d0
    sub.w d0,[ScreenObject::X,a4]
    move.w [Frame::DISTANCE,a6],d0
    add.w d0,[ScreenObject::WIDTH,a4]
    move.w [Frame::TO + Rectangle::WIDTH,a6],d7
    lea [Frame::FROM,a6],a0
    move.l a0,[Frame::AREA,a6]

    ; Does something stay?
    TestIfSideStays:
    move.w [Frame::DISTANCE,a6],d0
    cmp.w [Frame::WIDTH,a6],d0
    ble SetPart
    move.w [DesktopWindow::INSIDE,a5],d7
    bra DrawColumns
    bra CopyColumns
    SetPart:
    move.w [Frame::DISTANCE,a6],d0
    addq.w #1,d0
    move.w d0,[Frame::WIDTH,a6]
    CopyColumns:
    move.l a6,[a7]
    addi.l #Frame::SCREEN,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SCREEN,[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w #LogicRules::COPY,-[a7]
    CallGem VdiCopyOpaque
    adda.l #10,a7
    DrawColumns:
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l a4,-[a7]
    CallGem DrawObjectsAndYield

    ; Set the slider.
    adda.l #14,a7
    tst.w [DesktopWindow::LAST_COLUMN,a5]
    beq AtLeft
    move.w [DesktopWindow::COLUMN,a5],d0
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
    AtLeft:
    clr.l [Frame::PLACE,a6]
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
    BringPointer:
    move.w #SHOW_POINTER,[a7]
    CallGem SetPointer
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Works out how many lines and columns of a window can be seen, sets both sliders, and puts the items into the objects.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc SetSliders
    .enum Frame
        LOCALS = -8
        SLIDER = -8
        PRODUCT = -6
        VISIBLE_LINES = -2
        WINDOW = 8
    .endenum
    ; D7: the lines, and then the columns. D6: the columns that can be seen. A5: the address of the <DesktopWindow>. A4:
    ; its tree.
    link a6,#Frame::LOCALS

    ; The number of lines, at least one.
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopWindow::TREE,a5],a4
    move.w [DesktopWindow::ITEM_COUNT,a5],d7
    clr.l d0
    move.w d7,d0
    divu [DesktopWindow::COLUMNS,a5],d0
    move.w d0,d7
    move.w [DesktopWindow::ITEM_COUNT,a5],d0
    ext.l d0
    divs [DesktopWindow::COLUMNS,a5],d0
    swap d0
    tst.w d0
    beq HasLines
    addq.w #1,d7
    HasLines:
    .if TOS_VERSION >= $206
    tst.w d7
    bne KeepLines
    moveq #1,d7
    KeepLines:
    .endif

    ; How many can be seen?
    move.w [DesktopWindow::INSIDE + Rectangle::HEIGHT,a5],d0
    ext.l d0
    divs [WindowCellHeight],d0
    move.w d0,[Frame::VISIBLE_LINES,a6]
    .if TOS_VERSION < $206
    tst.w d7
    bne KeepOneLine
    moveq #1,d7
    KeepOneLine:
    .endif

    ; How many can be before the first one that is seen?
    move.w [Frame::VISIBLE_LINES,a6],[DesktopWindow::ROWS_SHOWN,a5]
    cmp.w [Frame::VISIBLE_LINES,a6],d7
    bcc SomeAreHidden
    clr.w d0
    bra PutLastRow
    SomeAreHidden:
    clr.w d0
    move.w d7,d0
    sub.w [Frame::VISIBLE_LINES,a6],d0
    PutLastRow:
    move.w d0,[DesktopWindow::LAST_ROW,a5]

    ; The slider is as large as the part that can be seen.
    .if TOS_VERSION >= $206
    cmp.w [Frame::VISIBLE_LINES,a6],d7
    bls ShowsAll
    .endif
    clr.w d0
    move.w [Frame::VISIBLE_LINES,a6],d0
    mulu #WHOLE_SLIDER,d0
    move.l d0,[Frame::PRODUCT,a6]
    clr.w d0
    move.w d7,d0
    swap d0
    clr.w d0
    swap d0
    move.l d0,-[a7]
    move.l [Frame::PRODUCT,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.w d0,[Frame::SLIDER,a6]
    .if TOS_VERSION >= $206
    bra SetHeight
    ShowsAll:
    move.w #WHOLE_SLIDER,[Frame::SLIDER,a6]
    .endif
    SetHeight:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w [Frame::SLIDER,a6],-[a7]
    move.w #WindowField::SLIDER_HEIGHT,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.w [DesktopWindow::ROW,a5],d0
    cmp.w [DesktopWindow::LAST_ROW,a5],d0
    ble TestIfAtTop
    move.w [DesktopWindow::LAST_ROW,a5],[DesktopWindow::ROW,a5]

    ; Its place, from 0 to 1000.
    TestIfAtTop:
    tst.w [DesktopWindow::LAST_ROW,a5]
    bne CountPlaceY
    clr.w [Frame::SLIDER,a6]
    bra SetSliderY
    CountPlaceY:
    move.w [DesktopWindow::ROW,a5],d0
    muls #WHOLE_SLIDER,d0
    move.l d0,[Frame::PRODUCT,a6]
    move.l [Frame::PRODUCT,a6],d0
    divs [DesktopWindow::LAST_ROW,a5],d0
    ext.l d0
    move.w d0,[Frame::SLIDER,a6]
    SetSliderY:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w [Frame::SLIDER,a6],-[a7]
    move.w #WindowField::SLIDER_Y,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield

    ; The same for the columns.
    adda.l #10,a7
    cmpi.w #1,[DesktopWindow::COLUMNS,a5]
    bgt CountColumns
    moveq #1,d6
    bra TestIfNone
    CountColumns:
    move.w [DesktopWindow::INSIDE + Rectangle::WIDTH,a5],d6
    clr.l d0
    move.w d6,d0
    divu [WindowCellWidth],d0
    move.w d0,d6
    TestIfNone:
    tst.w d6
    bne TestIfOneLine
    moveq #1,d6

    ; Fewer items than columns.
    TestIfOneLine:
    move.w [DesktopWindow::ITEM_COUNT,a5],d0
    cmp.w [DesktopWindow::COLUMNS,a5],d0
    ble OneLine
    move.w [DesktopWindow::COLUMNS,a5],d0
    bra PutColumns
    OneLine:
    move.w [DesktopWindow::ITEM_COUNT,a5],d0
    PutColumns:
    move.w d0,d7
    move.w d6,[DesktopWindow::COLUMNS_SHOWN,a5]
    cmp.w d6,d7
    bhi SomeColumnsAreHidden
    clr.w d0
    bra PutLastColumn
    SomeColumnsAreHidden:
    clr.w d0
    move.w d7,d0
    sub.w d6,d0
    PutLastColumn:
    move.w d0,[DesktopWindow::LAST_COLUMN,a5]
    tst.w d7
    bne CountWidth
    move.w #WHOLE_SLIDER,[Frame::SLIDER,a6]
    bra SetWidth
    CountWidth:
    clr.w d0
    move.w d6,d0
    mulu #WHOLE_SLIDER,d0
    move.l d0,[Frame::PRODUCT,a6]
    clr.w d0
    move.w d7,d0
    swap d0
    clr.w d0
    swap d0
    move.l d0,-[a7]
    move.l [Frame::PRODUCT,a6],-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.w d0,[Frame::SLIDER,a6]
    SetWidth:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w [Frame::SLIDER,a6],-[a7]
    move.w #WindowField::SLIDER_WIDTH,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.w [DesktopWindow::COLUMN,a5],d0
    cmp.w [DesktopWindow::LAST_COLUMN,a5],d0
    ble PutTree
    move.w [DesktopWindow::LAST_COLUMN,a5],[DesktopWindow::COLUMN,a5]

    ; The tree starts to the left of the window by the columns that aren't shown.
    PutTree:
    move.w [DesktopWindow::INSIDE,a5],[ScreenObject::X,a4]
    move.w [DesktopWindow::COLUMN,a5],d0
    muls [WindowCellWidth],d0
    sub.w d0,[ScreenObject::X,a4]
    move.w [DesktopWindow::INSIDE + Rectangle::WIDTH,a5],[ScreenObject::WIDTH,a4]
    move.w [DesktopWindow::COLUMN,a5],d0
    muls [WindowCellWidth],d0
    add.w d0,[ScreenObject::WIDTH,a4]
    tst.w [DesktopWindow::LAST_COLUMN,a5]
    bne CountPlaceX
    clr.w [Frame::SLIDER,a6]
    bra SetSliderX
    CountPlaceX:
    move.w [DesktopWindow::COLUMN,a5],d0
    muls #WHOLE_SLIDER,d0
    move.l d0,[Frame::PRODUCT,a6]
    move.l [Frame::PRODUCT,a6],d0
    divs [DesktopWindow::LAST_COLUMN,a5],d0
    ext.l d0
    move.w d0,[Frame::SLIDER,a6]
    SetSliderX:
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w [Frame::SLIDER,a6],-[a7]
    move.w #WindowField::SLIDER_X,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield

    ; Put the items into the objects.
    adda.l #10,a7
    move.l a5,[a7]
    move.w [DesktopWindow::ROW,a5],d0
    muls [DesktopWindow::COLUMNS,a5],d0
    move.w d0,-[a7]
    CallGem FillObjects
    addq.l #2,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Sorts or lays out the items of all windows again, and draws them.
;; In: a7 = the stack, with the return address, the new order, one of <SortOrder>, and 1 when icons and text have been
;;   switched or the windows' size matters now, two words
.proc RenewAllWindows
    .enum Frame
        ORDER = 8
        LAYS_OUT = $A
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w #1,[a7]
    CallGem ShowBusy
    CallNear GetTopWindow
    movea.l d0,a5
    bra TestIfMore
    RenewNext:
    tst.w [Frame::LAYS_OUT,a6]
    beq SortIt
    move.l a5,[a7]
    bsr LayOutWindow
    move.l a5,[a7]
    CallNear SetSliders
    clr.w [a7]
    move.l #DesktopSpace,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallNear DrawPieces
    addq.l #6,a7
    bra NextWindow
    SortIt:
    move.w [Frame::ORDER,a6],[a7]
    move.l a5,-[a7]
    CallGem SortItems
    addq.l #4,a7
    move.l a5,[a7]
    CallGem RedrawContent
    NextWindow:
    CallNear GetNextWindow
    movea.l d0,a5
    TestIfMore:
    move.l a5,d0
    bne RenewNext
    clr.w [a7]
    CallGem ShowBusy
    ReturnGem SAVED_A5
.endproc

;; Gives the objects of a window their places and sizes, for icons or for lines of text.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc LayOutWindow
    .enum Frame
        LOCALS = -$22
        FIELD = -$22
        TREE = -$1E
        TEXT = -$1A
        ICON = -$16
        IS_FIRST_LINE = -$12
        LINES = -$10
        COLUMNS = -$E
        TEXT_BYTES = -$C
        GAP_Y = -$A
        KIND = -8
        BOTTOM = -6
        RIGHT = -4
        HEIGHT = -2
        WINDOW = 8
    .endenum
    ; D7 and D6: the object's place. D5: its width. D4: the object. D3: the space between two objects. A5: the window's
    ; tree.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a0
    movea.l [DesktopWindow::TREE,a0],a5
    tst.w [ShowsText]
    bne ForText

    ; Icons: with low letters, the space between them is smaller.
    move.w [IconWidth],d5
    move.w [IconHeight],[Frame::HEIGHT,a6]
    cmpi.w #8,[LetterHeight]
    bne WideGap
    move.w [LetterWidth],d0
    ext.l d0
    divs #2,d0
    bra PutGap
    WideGap:
    move.w [LetterWidth],d0
    PutGap:
    move.w d0,d3
    move.w [LetterHeight],d0
    ext.l d0
    divs #2,d0
    move.w d0,[Frame::GAP_Y,a6]
    move.w #ObjectKind::ICON,[Frame::KIND,a6]
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::ICONS,a0],[Frame::ICON,a6]
    bra SetCell

    ; A line of text is one letter shorter than the text of the dialog's object, whose last byte is for the 0.
    ForText:
    move.w #DesktopTree::TEXT_LINE,[a7]
    CallGem GetTree
    move.l d0,[Frame::TREE,a6]
    movea.l [Frame::TREE,a6],a0
    movea.l [TextLineDialog::LINE * ScreenObject::SIZE + ScreenObject::DETAILS,a0],a0
    move.l [a0],[a7]
    CallGem MeasureText
    move.w d0,[Frame::TEXT_BYTES,a6]
    move.w [Frame::TEXT_BYTES,a6],d5
    subq.w #1,d5
    muls [LetterWidth],d5
    move.w [LetterHeight],[Frame::HEIGHT,a6]
    move.w [LetterWidth],d3
    muls #3,d3
    move.w #2,[Frame::GAP_Y,a6]
    move.w #ObjectKind::TEXT,[Frame::KIND,a6]
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::TEXTS,a0],[Frame::TEXT,a6]
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::FIELDS,a0],[Frame::FIELD,a6]

    ; The cell is an object with the space around it.
    SetCell:
    move.w d5,d0
    add.w d3,d0
    move.w d0,[WindowCellWidth]
    move.w [Frame::HEIGHT,a6],d0
    add.w [Frame::GAP_Y,a6],d0
    move.w d0,[WindowCellHeight]
    tst.w [FitsToWindow]
    beq ForScreen

    ; The width is the window's, or the whole screen's.
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::INSIDE + Rectangle::WIDTH,a0],[Frame::RIGHT,a6]
    bra Begin
    ForScreen:
    move.w [DesktopSpace + Rectangle::WIDTH],d0
    sub.w [BoxWidth],d0
    move.w d0,[Frame::RIGHT,a6]
    Begin:
    move.w [DesktopSpace + Rectangle::HEIGHT],d0
    move.w [BoxHeight],d1
    muls #3,d1
    sub.w d1,d0
    move.w d0,[Frame::BOTTOM,a6]
    move.w d3,d7
    move.w [Frame::GAP_Y,a6],d6
    clr.w [Frame::COLUMNS,a6]
    clr.w [Frame::LINES,a6]
    move.w #1,[Frame::IS_FIRST_LINE,a6]
    moveq #1,d4
    bra.w TestIfAll

    ; Its kind, place and size, and the object after it.
    PutObject:
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [Frame::KIND,a6],[ScreenObject::KIND,a0]
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d7,[ScreenObject::X,a0]
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d6,[ScreenObject::Y,a0]
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d5,[ScreenObject::WIDTH,a0]
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [Frame::HEIGHT,a6],[ScreenObject::HEIGHT,a0]
    move.w d4,d0
    addq.w #1,d0
    movea.l a5,a1
    move.w d4,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    move.w d0,[a1]
    tst.w [ShowsText]
    bne PutTextField

    ; An icon has its <IconDetails>.
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.l [Frame::ICON,a6],[ScreenObject::DETAILS,a0]
    addi.l #IconDetails::SIZE,[Frame::ICON,a6]
    bra NextColumn

    ; A text has its <EditedText>.
    PutTextField:
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.l [Frame::FIELD,a6],[ScreenObject::DETAILS,a0]
    movea.l [Frame::FIELD,a6],a0
    move.l [Frame::TEXT,a6],[a0]
    move.w [Frame::TEXT_BYTES,a6],d0
    ext.l d0
    add.l d0,[Frame::TEXT,a6]
    addi.l #EditedText::SIZE,[Frame::FIELD,a6]

    ; The next place, or the next line when there is no more room.
    NextColumn:
    addq.w #1,[Frame::COLUMNS,a6]
    add.w d5,d7
    add.w d3,d7
    move.w d7,d0
    add.w d5,d0
    cmp.w [Frame::RIGHT,a6],d0
    ble TestIfBottom
    move.w d3,d7
    add.w [Frame::HEIGHT,a6],d6
    add.w [Frame::GAP_Y,a6],d6
    addq.w #1,[Frame::LINES,a6]
    tst.w [Frame::IS_FIRST_LINE,a6]
    beq TestIfBottom
    movea.l [Frame::WINDOW,a6],a0
    move.w [Frame::COLUMNS,a6],[DesktopWindow::COLUMNS,a0]
    clr.w [Frame::IS_FIRST_LINE,a6]
    TestIfBottom:
    cmp.w [Frame::BOTTOM,a6],d6
    bge EndTree
    addq.w #1,d4
    TestIfAll:
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::OBJECT_COUNT,a0],d0
    addq.w #1,d0
    cmp.w d0,d4
    blt.w PutObject

    ; The last object points back to the first one.
    EndTree:
    movea.l [Frame::WINDOW,a6],a0
    move.w [Frame::LINES,a6],[DesktopWindow::ROWS,a0]
    move.w d4,[ScreenObject::LAST,a5]
    movea.l a5,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [a0]
    movea.l [Frame::WINDOW,a6],a0
    move.w d4,[DesktopWindow::LAST_OBJECT,a0]
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Makes a window the first one of the Desktop's list.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, or 0
.proc PutWindowOnTop
    .enum Frame
        WINDOW = 8
    .endenum
    ; A5: the address of the <DesktopWindow>. A4: that of the one before.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.l a5,d0
    beq Return
    cmpa.l [FirstDesktopWindow],a5
    beq Return
    movea.l [FirstDesktopWindow],a4
    bra TestIfMore
    TestIfBefore:
    cmpa.l [a4],a5
    bne NextWindow
    move.l [a5],[a4]
    move.l [FirstDesktopWindow],[a5]
    move.l a5,[FirstDesktopWindow]
    bra Return
    NextWindow:
    movea.l [a4],a4
    TestIfMore:
    move.l a4,d0
    bne TestIfBefore
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Gets the memory for a window's objects, with their icons and texts: as many as can be on the screen, whichever way
;; they are shown.
;; In: a7 = the stack, with the return address, a word that isn't used, and the address of the <DesktopWindow>
;; Out: d0 = 1, or 0 when there is not enough memory
.proc MakeWindowTree
    .enum Frame
        LOCALS = -$14
        BYTES = -$14
        TEXT_COUNT = -$10
        FIELD = -$E
        ICON = -$A
        TEXT_BYTES = -6
        UNUSED = 8
        WINDOW = $A
    .endenum
    ; D7 and D6: how many fit side by side and below each other, then D7 the object. D5: the number of objects. A5: the
    ; address of the <DesktopWindow>. A4: the place in the memory. A3: the tree of a line of text.
    link a6,#Frame::LOCALS

    ; How many icons fit, also partly?
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [DesktopSpace + Rectangle::WIDTH],d7
    ext.l d7
    divs [IconWidth],d7
    move.w [DesktopSpace + Rectangle::WIDTH],d0
    ext.l d0
    divs [IconWidth],d0
    swap d0
    tst.w d0
    beq CountIconRows
    addq.w #1,d7
    CountIconRows:
    move.w [DesktopSpace + Rectangle::HEIGHT],d6
    ext.l d6
    divs [IconHeight],d6
    move.w [DesktopSpace + Rectangle::HEIGHT],d0
    ext.l d0
    divs [IconHeight],d0
    swap d0
    tst.w d0
    beq KeepIconCount
    addq.w #1,d6
    KeepIconCount:
    move.w d7,d5
    mulu d6,d5
    move.w #DesktopTree::TEXT_LINE,[a7]
    CallGem GetTree

    ; How many lines of text?
    movea.l d0,a3
    move.w [DesktopSpace + Rectangle::WIDTH],d7
    ext.l d7
    divs [TextLineDialog::LINE * ScreenObject::SIZE + ScreenObject::WIDTH,a3],d7
    move.w [DesktopSpace + Rectangle::WIDTH],d0
    ext.l d0
    divs [TextLineDialog::LINE * ScreenObject::SIZE + ScreenObject::WIDTH,a3],d0
    swap d0
    tst.w d0
    beq CountTextRows
    addq.w #1,d7
    CountTextRows:
    move.w [DesktopSpace + Rectangle::HEIGHT],d6
    ext.l d6
    divs [TextLineDialog::LINE * ScreenObject::SIZE + ScreenObject::HEIGHT,a3],d6
    move.w [DesktopSpace + Rectangle::HEIGHT],d0
    ext.l d0
    divs [TextLineDialog::LINE * ScreenObject::SIZE + ScreenObject::HEIGHT,a3],d0
    swap d0
    tst.w d0
    beq KeepTextCount
    addq.w #1,d6

    ; The larger number holds.
    KeepTextCount:
    move.w d7,d0
    muls d6,d0
    move.w d0,[Frame::TEXT_COUNT,a6]
    cmp.w [Frame::TEXT_COUNT,a6],d5
    bcc CountBytes
    move.w [Frame::TEXT_COUNT,a6],d5

    ; The memory for the objects, the texts, the texts' records and the icons.
    CountBytes:
    movea.l [TextLineDialog::LINE * ScreenObject::SIZE + ScreenObject::DETAILS,a3],a0
    move.l [a0],[a7]
    CallGem MeasureText
    move.w d0,[Frame::TEXT_BYTES,a6]
    clr.l [Frame::BYTES,a6]
    clr.w d0
    move.w d5,d0
    addq.w #1,d0
    mulu #ScreenObject::SIZE,d0
    add.l d0,[Frame::BYTES,a6]
    clr.w d0
    move.w d5,d0
    mulu [Frame::TEXT_BYTES,a6],d0
    add.l d0,[Frame::BYTES,a6]
    clr.w d0
    move.w d5,d0
    mulu #EditedText::SIZE,d0
    add.l d0,[Frame::BYTES,a6]
    clr.w d0
    move.w d5,d0
    mulu #IconDetails::SIZE,d0
    add.l d0,[Frame::BYTES,a6]
    move.l [Frame::BYTES,a6],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[DesktopWindow::TREE,a5]
    beq.w NoMemoryLeft

    ; The objects: the window's own, and the others as copies of the one for an icon.
    movea.l [DesktopWindow::TREE,a5],a4
    move.w #ScreenObject::SIZE,[a7]
    move.l #WindowRoot,-[a7]
    move.l a4,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    adda.l #ScreenObject::SIZE,a4
    clr.w d7
    bra TestIfAllObjects
    CopyObject:
    move.w #ScreenObject::SIZE,[a7]
    move.l [IconTreeObjects],-[a7]
    addi.l #ScreenObject::SIZE * 2,[a7]
    move.l a4,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    adda.l #ScreenObject::SIZE,a4
    addq.w #1,d7
    TestIfAllObjects:
    cmp.w d5,d7
    bcs CopyObject

    ; The icons.
    move.l a4,d0
    move.l d0,[Frame::ICON,a6]
    move.l d0,[DesktopWindow::ICONS,a5]
    clr.w d7
    bra TestIfAllIcons
    CopyIcon:
    move.w #IconDetails::SIZE,[a7]
    movea.l [IconTreeObjects],a0
    move.l [ScreenObject::SIZE * 2 + ScreenObject::DETAILS,a0],-[a7]
    move.l [Frame::ICON,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addi.l #IconDetails::SIZE,[Frame::ICON,a6]
    addq.w #1,d7
    TestIfAllIcons:
    cmp.w d5,d7
    bcs CopyIcon

    ; The texts' records, and behind them the texts.
    move.l [Frame::ICON,a6],d0
    move.l d0,[Frame::FIELD,a6]
    move.l d0,[DesktopWindow::FIELDS,a5]
    clr.w d7
    bra TestIfAllFields
    CopyTextField:
    move.w #EditedText::SIZE,[a7]
    move.l [TextLineDialog::LINE * ScreenObject::SIZE + ScreenObject::DETAILS,a3],-[a7]
    move.l [Frame::FIELD,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addi.l #EditedText::SIZE,[Frame::FIELD,a6]
    addq.w #1,d7
    TestIfAllFields:
    cmp.w d5,d7
    bcs CopyTextField
    move.l [Frame::FIELD,a6],[DesktopWindow::TEXTS,a5]
    move.w d5,[DesktopWindow::OBJECT_COUNT,a5]
    moveq #1,d0
    bra Return
    bra Return
    NoMemoryLeft:
    clr.w [DesktopWindow::OBJECT_COUNT,a5]
    move.w #DesktopText::NO_WINDOW_MEMORY,[a7]
    CallGem ShowPlainAlert
    clr.w d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Sets up <WindowList>, with the memory of their paths and objects.
;; Out: d0 = the address of the last <DesktopWindow>
.proc PrepareWindows
    ; D7: the window. A5: the address of its <DesktopWindow>.
    link a6,#0

    ; Clear them.
    movem.l d6-d7/a5,-[a7]
    move.w #FIRST_FOLDER_LEVELS,[FolderLevels]
    movea.l #WindowList,a5
    clr.w d7
    bra TestIfAllCleared
    ClearWindow:
    clr.l [DesktopWindow::PATH,a5]
    clr.l [DesktopWindow::ITEM_PATH,a5]
    clr.w [DesktopWindow::IS_FREE,a5]
    clr.w [DesktopWindow::LEVELS,a5]
    move.w #-1,[DesktopWindow::HANDLE,a5]
    clr.w [DesktopWindow::ROW,a5]
    clr.w [DesktopWindow::COLUMN,a5]
    clr.l [DesktopWindow::ITEMS,a5]
    move.l a5,[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    move.l #FirstWindowArea,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA,[a7]
    move.l #FirstWindowArea,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    addq.w #1,d7
    adda.l #DesktopWindow::SIZE,a5
    TestIfAllCleared:
    cmp.w #DESKTOP_WINDOWS,d7
    blt ClearWindow

    ; Get the memory for the paths, and for each window's objects.
    move.w #4,[a7]
    CallNear SetFolderLevels
    movea.l #WindowList,a5
    clr.w d7
    bra TestIfAllMade
    MakeNext:
    move.l a5,[a7]
    clr.w -[a7]
    CallNear MakeWindowTree
    addq.l #2,a7
    tst.w d0
    bne Link
    move.w #DesktopText::NO_WINDOW_MEMORY,[a7]
    CallGem ShowPlainAlert
    bra EndList
    Link:
    move.w d7,d0
    addq.w #1,d0
    muls #DesktopWindow::SIZE,d0
    add.l #WindowList,d0
    move.l d0,[a5]
    move.w #1,[DesktopWindow::IS_FREE,a5]
    addq.w #1,d7
    adda.l #DesktopWindow::SIZE,a5
    TestIfAllMade:
    cmp.w #DESKTOP_WINDOWS,d7
    blt MakeNext

    ; The last one that could be made ends the list.
    EndList:
    move.w d7,d0
    subq.w #1,d0
    muls #DesktopWindow::SIZE,d0
    add.l #WindowList,d0
    movea.l d0,a0
    move.l #0,[a0]
    move.l #WindowList,[FirstDesktopWindow]
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Finds a <DesktopWindow> that isn't used, and takes it.
;; Out: d0 = its address, or 0
.proc TakeFreeWindow
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [FirstDesktopWindow],a5
    bra TestIfMore
    TestIfFree:
    tst.w [DesktopWindow::IS_FREE,a5]
    beq NextWindow
    clr.w [DesktopWindow::IS_FREE,a5]
    move.l a5,d0
    bra Return
    NextWindow:
    movea.l [a5],a5
    TestIfMore:
    move.l a5,d0
    bne TestIfFree
    clr.l d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Finds the <DesktopWindow> for one of the AES's windows.
;; In: a7 = the stack, with the return address, the AES's number of the window, a word
;; Out: d0 = its address, or 0
.proc FindWindow
    .enum Frame
        HANDLE = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [FirstDesktopWindow],a5
    bra TestIfMore
    TestWindow:
    clr.w d0
    move.w [DesktopWindow::HANDLE,a5],d0
    cmp.w [Frame::HANDLE,a6],d0
    beq Finish
    movea.l [a5],a5
    TestIfMore:
    move.l a5,d0
    bne TestWindow
    Finish:
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Opens a window on the screen, and puts it on top.
;; In: a7 = the stack, with the return address, the AES's number of the window, a word
.proc ShowNewWindow
    .enum Frame
        HANDLE = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w [Frame::HANDLE,a6],[a7]
    bsr FindWindow

    ; Its background, and a place that is on the screen.
    movea.l d0,a5
    movea.l [DesktopWindow::TREE,a5],a0
    clr.l d0
    move.w [WindowBackground],d0
    move.l d0,[ScreenObject::DETAILS,a0]
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA,[a7]
    CallNear FitOnScreen
    move.w [DesktopWindow::AREA + Rectangle::HEIGHT,a5],[a7]
    move.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],-[a7]
    move.w [DesktopWindow::AREA + Rectangle::Y,a5],-[a7]
    move.w [DesktopWindow::AREA,a5],-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem OpenWindowAndYield
    addq.l #8,a7

    ; Ask the AES for the place that it really has, and for the inside.
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA + Rectangle::HEIGHT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::AREA + Rectangle::WIDTH,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::AREA + Rectangle::Y,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::AREA,[a7]
    move.w #WindowField::AREA,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem GetWindowFieldAndYield
    adda.l #16,a7
    move.l a5,[a7]
    addi.l #DesktopWindow::INSIDE + Rectangle::HEIGHT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INSIDE + Rectangle::WIDTH,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INSIDE + Rectangle::Y,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem GetWindowFieldAndYield

    ; The inside is the place of the window's tree.
    adda.l #16,a7
    move.l [DesktopWindow::TREE,a5],[a7]
    addi.l #ScreenObject::X,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a5,[a7]
    CallNear PutWindowOnTop
    ReturnGem SAVED_A5
.endproc

;; Takes a free <DesktopWindow>, and creates the AES's window for it.
;; Out: d0 = the AES's number of the window, or -1 when there is none left
.proc MakeWindow
    .enum Frame
        LOCALS = -2
        HANDLE = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    CallNear TakeFreeWindow
    movea.l d0,a5
    move.l a5,d0
    beq NoneLeft
    move.w [DesktopWindow::AREA + Rectangle::HEIGHT,a5],[a7]
    move.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],-[a7]
    move.w [DesktopWindow::AREA + Rectangle::Y,a5],-[a7]
    move.w [DesktopWindow::AREA,a5],-[a7]
    move.w #EVERY_WINDOW_PART,-[a7]
    CallGem CreateWindowAndYield
    addq.l #8,a7
    move.w d0,[Frame::HANDLE,a6]
    tst.w [Frame::HANDLE,a6]
    bge KeepHandle
    move.w #1,[DesktopWindow::IS_FREE,a5]
    bra NoneLeft
    KeepHandle:
    move.w [Frame::HANDLE,a6],[DesktopWindow::HANDLE,a5]
    move.w [Frame::HANDLE,a6],d0
    bra Return
    NoneLeft:
    moveq #-1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Does <GetTopWindow>.
;; Out: d0 = the address of the <DesktopWindow>, or 0
.proc GetTopWindowAgain
    link a6,#-4
    CallNear GetTopWindow
    ReturnGem 0
.endproc

;; Closes and deletes one of the AES's windows, and frees its <DesktopWindow>.
;; In: a7 = the stack, with the return address, the AES's number of the window, and 1 when it is open, two words
.proc DiscardWindow
    .enum Frame
        HANDLE = 8
        IS_OPEN = $A
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    tst.w [Frame::IS_OPEN,a6]
    beq MakeFree
    move.w [Frame::HANDLE,a6],[a7]
    CallGem CloseWindowAndYield
    MakeFree:
    move.w [Frame::HANDLE,a6],[a7]
    CallNear FindWindow
    movea.l d0,a5
    move.l a5,d0
    beq Return
    move.w #-1,[DesktopWindow::HANDLE,a5]
    move.w #1,[DesktopWindow::IS_FREE,a5]
    tst.l [DesktopWindow::ITEMS,a5]
    beq DeleteIt
    move.l [DesktopWindow::ITEMS,a5],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.l [DesktopWindow::ITEMS,a5]
    DeleteIt:
    move.w [Frame::HANDLE,a6],[a7]
    CallGem DeleteWindowAndYield

    ; Another open window comes to the top.
    tst.w [Frame::IS_OPEN,a6]
    beq Return
    bra TestIfMore
    TestIfOpen:
    cmpi.w #-1,[DesktopWindow::HANDLE,a5]
    beq NextWindow
    move.l a5,[a7]
    CallNear PutWindowOnTop
    bra Return
    bra TestIfMore
    NextWindow:
    movea.l [a5],a5
    TestIfMore:
    move.l a5,d0
    bne TestIfOpen
    Return:
    ReturnGem SAVED_A5
.endproc

;; Discards all windows and gives their memory back.
.proc DiscardAllWindows
    .enum Frame
        LOCALS = -2
        INDEX = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    clr.w [Frame::INDEX,a6]
    bra TestIfAll
    DiscardNext:
    move.w [Frame::INDEX,a6],d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a5
    adda.l #WindowList,a5
    tst.l [DesktopWindow::TREE,a5]
    beq CloseIt
    move.l [DesktopWindow::TREE,a5],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.l [DesktopWindow::TREE,a5]
    CloseIt:
    cmpi.w #-1,[DesktopWindow::HANDLE,a5]
    beq NextWindow
    clr.w [a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallNear DiscardWindow
    addq.l #2,a7
    NextWindow:
    addq.w #1,[Frame::INDEX,a6]
    TestIfAll:
    cmpi.w #DESKTOP_WINDOWS,[Frame::INDEX,a6]
    blt DiscardNext
    CallNear FreePaths
    ReturnGem SAVED_A5
.endproc

;; Draws a rectangle of the desktop, or of the inside of a window, where nothing covers it.
;; In: a7 = the stack, with the return address, the AES's number of the window, or 0 for the desktop, a word; the
;;   address of the <Rectangle>; and an object to draw in its place, or 0, a word
.proc DrawPieces
    .enum Frame
        LOCALS = -$14
        DRAWN = -$14
        WINDOW = -$C
        PIECE = -8
        PIECE_Y = -6
        PIECE_WIDTH = -4
        PIECE_HEIGHT = -2
        HANDLE = 8
        AREA = $A
        OBJECT = $E
    .endenum
    ; D7: the AES's number of the window. A5: the tree.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    move.w [Frame::HANDLE,a6],d7
    move.l a6,[a7]
    addi.l #Frame::DRAWN,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; The first piece that nothing covers.
    move.l a6,[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w #WindowField::FIRST_VISIBLE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowFieldAndYield
    adda.l #16,a7
    tst.w d7
    ble OnDesktop
    move.w d7,[a7]
    CallNear FindWindow
    move.l d0,[Frame::WINDOW,a6]
    movea.l [Frame::WINDOW,a6],a0
    movea.l [DesktopWindow::TREE,a0],a5
    bra TestForObject
    OnDesktop:
    movea.l [DesktopTreeAddress],a5
    TestForObject:
    tst.w [Frame::OBJECT,a6]
    beq AreaKnown

    ; Take the object's area instead.
    move.l a6,[a7]
    addi.l #Frame::DRAWN + Rectangle::Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DRAWN,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l a5,-[a7]
    CallGem FindObjectPlaceAndYield
    adda.l #10,a7
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::WIDTH,a0],[Frame::DRAWN + Rectangle::WIDTH,a6]
    movea.l a5,a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::HEIGHT,a0],[Frame::DRAWN + Rectangle::HEIGHT,a6]
    AreaKnown:
    bra TestIfEnd

    ; Draw what the piece and the area have in common.
    DrawPiece:
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DRAWN,[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq NextPiece
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l #DesktopSpace,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    tst.w d0
    beq NextPiece
    move.w [Frame::PIECE_HEIGHT,a6],[a7]
    move.w [Frame::PIECE_WIDTH,a6],-[a7]
    move.w [Frame::PIECE_Y,a6],-[a7]
    move.w [Frame::PIECE,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    NextPiece:
    move.l a6,[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w #WindowField::NEXT_VISIBLE,-[a7]
    move.w d7,-[a7]
    CallGem GetWindowFieldAndYield
    adda.l #16,a7
    TestIfEnd:
    tst.w [Frame::PIECE_WIDTH,a6]
    beq Return
    tst.w [Frame::PIECE_HEIGHT,a6]
    bne DrawPiece
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Shrinks a rectangle for a window to at most the desktop's size, has it start no further than right behind the
;; desktop's right and bottom edges, and puts its left at the nearest multiple of 16 pixels.
;; In: a7 = the stack, with the return address, the address of the <Rectangle>
.proc FitOnScreen
    .enum Frame
        LOCALS = -8
        SCREEN = -8
        AREA = 8
    .endenum
    link a6,#Frame::LOCALS

    ; It isn't larger than the desktop.
    movem.l d7/a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l #DesktopSpace,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::SCREEN + Rectangle::WIDTH,a6],[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[Rectangle::WIDTH,a5]
    move.w [Frame::SCREEN + Rectangle::HEIGHT,a6],[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    CallGem GetSmaller
    addq.l #2,a7

    ; It starts at the desktop's left and top edges at the least, and right behind the right and bottom ones at the
    ; most.
    move.w d0,[Rectangle::HEIGHT,a5]
    move.w [Frame::SCREEN + Rectangle::WIDTH,a6],d0
    add.w [Frame::SCREEN,a6],d0
    cmp.w [a5],d0
    bgt TestLeft
    move.w [Frame::SCREEN + Rectangle::WIDTH,a6],d0
    add.w [Frame::SCREEN,a6],d0
    move.w d0,[a5]
    TestLeft:
    move.w [a5],d0
    cmp.w [Frame::SCREEN,a6],d0
    bge TestBottom
    move.w [Frame::SCREEN,a6],[a5]
    TestBottom:
    move.w [Frame::SCREEN + Rectangle::Y,a6],d0
    add.w [Frame::SCREEN + Rectangle::HEIGHT,a6],d0
    cmp.w [Rectangle::Y,a5],d0
    bgt TestTop
    move.w [Frame::SCREEN + Rectangle::Y,a6],d0
    add.w [Frame::SCREEN + Rectangle::HEIGHT,a6],d0
    move.w d0,[Rectangle::Y,a5]
    TestTop:
    move.w [Frame::SCREEN + Rectangle::Y,a6],d0
    cmp.w [Rectangle::Y,a5],d0
    ble ToMultiple
    move.w [Frame::SCREEN + Rectangle::Y,a6],[Rectangle::Y,a5]

    ; Go to the nearest multiple of 16.
    ToMultiple:
    move.w [a5],[Frame::SCREEN,a6]
    move.w [Frame::SCREEN,a6],d0
    and.w #$F,d0
    move.w d0,[a5]
    cmpi.w #8,[a5]
    bge ToNextMultiple
    move.w [Frame::SCREEN,a6],d0
    and.w #$FFF0,d0
    move.w d0,[a5]
    bra KeepTop
    ToNextMultiple:
    move.w [Frame::SCREEN,a6],d0
    and.w #$FFF0,d0
    add.w #$10,d0
    move.w d0,[a5]
    KeepTop:
    move.w [Frame::SCREEN + Rectangle::Y,a6],[a7]
    move.w [Rectangle::Y,a5],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[Rectangle::Y,a5]
    ReturnGem SAVED_A5
.endproc
