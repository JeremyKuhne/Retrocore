; retrocore: style=strict
;; TOS 2.05 AND 2.06: HOW THE DESKTOP READS FOLDERS
;;
;; What a window shows: a folder is read, sorted and put into the window's objects. A window's content is printed and a
;; new folder is made here too. Tos.asm describes the system as a whole.

;; Prints a text, and asks what to do when the printer doesn't take it. Control+C, Undo or Q ends the printing.
;; In: a7 = the stack, with the return address, 1 for a printer at the serial port or 0 at the parallel one, a word, and
;;   the address of the text
;; Out: d0 = 1, or 0 when it was ended
.proc PrintText
    .enum Frame
        LOCALS = -$A
        CHARACTER = -6
        KEY = -4
        IS_SERIAL = 8
        TEXT = $A
    .endenum
    link a6,#Frame::LOCALS
    bra.w TestIfEnd
    PrintLetter:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    move.w [Frame::IS_SERIAL,a6],-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    CallGem AskDesktopBios
    addq.l #4,a7
    addq.l #1,[Frame::TEXT,a6]
    tst.l d0
    bne TestKeyboard

    ; The printer doesn't take it: ask.
    move.w #DesktopText::PRINTER_SILENT,[a7]
    move.w #2,-[a7]
    CallGem ShowDesktopAlert
    addq.l #2,a7
    cmp.w #1,d0
    beq PrintLetter
    clr.w d0
    bra Return

    ; Has the user pressed a key that ends it?
    TestKeyboard:
    move.w #2,[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    CallGem AskDesktopBios
    addq.l #2,a7
    tst.l d0
    beq TestIfEnd
    move.w #2,[a7]
    move.w #BIOS_INPUT,-[a7]
    CallGem AskDesktopBios
    addq.l #2,a7
    move.l d0,[Frame::KEY,a6]
    move.w d0,[Frame::CHARACTER,a6]
    cmpi.w #3,[Frame::CHARACTER,a6]
    beq EndPrinting
    cmpi.w #'q',[Frame::CHARACTER,a6]
    beq EndPrinting
    cmpi.w #'Q',[Frame::CHARACTER,a6]
    beq EndPrinting
    move.l [Frame::KEY,a6],d0
    and.l #$FF0000,d0
    cmp.l #UNDO_KEY,d0
    bne TestIfEnd
    EndPrinting:
    clr.w d0
    bra Return
    TestIfEnd:
    movea.l [Frame::TEXT,a6],a0
    tst.b [a0]
    bne.w PrintLetter
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Prints what is in the top window as lines of text.
.proc PrintTopWindow
    .enum Frame
        LOCALS = -$68
        SUM = -$68
        BYTES = -$64
        ITEM_COUNT = -$60
        LINE = -$5A
        ITEMS = -$A
        ITEM = -4
        COUNT = -2
    .endenum
    ; D7: tells whether the printer is at the serial port. A5: the address of the <DesktopWindow>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    CallGem GetTopWindow
    movea.l d0,a5
    move.l a5,d0
    beq.w Return

    ; Which port is the printer at?
    move.w #1,[a7]
    CallGem ShowBusy
    move.w #-1,[a7]
    move.w #PRINTER_KIND_CALL,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    and.w #$10,d0
    beq IsParallel
    moveq #1,d0
    bra Begin
    IsParallel:
    clr.w d0

    ; The path.
    Begin:
    move.w d0,d7
    move.l [DesktopWindow::ITEMS,a5],[Frame::ITEMS,a6]
    move.w [DesktopWindow::ITEM_COUNT,a5],[Frame::COUNT,a6]
    clr.l [Frame::SUM,a6]
    move.l #LineEnd3,[a7]
    move.w d7,-[a7]
    CallNear PrintText
    addq.l #2,a7
    tst.w d0
    beq.w EndBusy
    move.l [DesktopWindow::PATH,a5],[a7]
    move.w d7,-[a7]
    CallNear PrintText
    addq.l #2,a7
    tst.w d0
    beq.w EndBusy
    move.l #PrintedLineEnd,[a7]
    move.w d7,-[a7]
    CallNear PrintText
    addq.l #2,a7
    tst.w d0
    beq.w EndBusy

    ; The items, a line for each.
    clr.w [Frame::ITEM,a6]
    bra TestIfAll
    PrintItem:
    move.w [Frame::ITEM,a6],d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    movea.l d0,a0
    move.l [FolderItem::BYTES,a0],d0
    add.l d0,[Frame::SUM,a6]
    move.l a6,[a7]
    addi.l #Frame::LINE,[a7]
    move.w [Frame::ITEM,a6],d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    move.l d0,-[a7]
    CallGem DescribeItem
    addq.l #4,a7
    move.l d0,[a7]
    move.l #LineEnd3,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::LINE,[a7]
    move.w d7,-[a7]
    CallNear PrintText
    addq.l #2,a7
    tst.w d0
    beq.w EndBusy
    addq.w #1,[Frame::ITEM,a6]
    TestIfAll:
    move.w [Frame::ITEM,a6],d0
    cmp.w [Frame::COUNT,a6],d0
    blt PrintItem

    ; The number of items, and their bytes.
    move.l [Frame::SUM,a6],[Frame::BYTES,a6]
    move.w [DesktopWindow::ITEM_COUNT,a5],[Frame::ITEM_COUNT,a6]
    move.l a6,[a7]
    addi.l #Frame::BYTES,[a7]
    cmpi.w #1,[DesktopWindow::ITEM_COUNT,a5]
    bne SeveralItems
    move.l #OneItemText,-[a7]
    bra FormatLine
    SeveralItems:
    move.l #ItemsText,-[a7]
    FormatLine:
    move.l a6,-[a7]
    addi.l #Frame::LINE,[a7]
    move.l #LineEnd3,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    move.l d0,-[a7]
    subq.l #1,[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l a6,[a7]
    addi.l #Frame::LINE,[a7]
    move.l #PrintedPageEnd,-[a7]
    CallGem AppendText
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::LINE,[a7]
    move.w d7,-[a7]
    CallNear PrintText
    addq.l #2,a7
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Asks for a name, and creates a folder with it in a window's folder.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc MakeFolder
    .enum Frame
        LOCALS = -$32
        DRIVE = -$32
        DRIVE_END = -$31
        IS_MADE = -$30
        ERROR = -$2E
        FIELD = -$2A
        NAME = -$E
        WINDOW = 8
    .endenum
    ; A5: the address of the <DesktopWindow>. A4: the dialog's tree.
    link a6,#Frame::LOCALS

    ; A folder can't be made on the cartridge.
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopWindow::PATH,a5],a0
    cmpi.b #'c',[a0]
    bne TestPath
    move.w #DesktopText::ILLEGAL,[a7]
    move.w #1,-[a7]
    CallGem ShowDesktopAlert
    addq.l #2,a7
    bra.w Return
    TestPath:
    move.l [DesktopWindow::PATH,a5],[a7]
    CallGem IsPathAllowed
    tst.w d0
    beq.w Return
    move.l [DesktopWindow::ITEM_PATH,a5],[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #DesktopTree::NEW_FOLDER,[a7]
    CallGem GetTree
    movea.l d0,a4
    bra.w AskAgain

    ; Ask for the name.
    Ask:
    clr.w [Frame::IS_MADE,a6]
    clr.b [Frame::FIELD,a6]
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.w #FolderDialog::NAME,-[a7]
    move.l a4,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #DesktopTree::NEW_FOLDER,[a7]
    CallGem ShowDialog
    clr.w [a7]
    move.l a4,-[a7]
    CallGem AskInDialog
    addq.l #4,a7
    cmp.w #FolderDialog::CANCEL,d0
    beq.w EndDialog
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.w #1,-[a7]
    move.l a4,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FIELD,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    tst.b [Frame::NAME,a6]
    beq.w EndDialog
    move.l [DesktopWindow::ITEM_PATH,a5],[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem SetNameInPath
    addq.l #4,a7

    ; Is there one with this name already?
    move.w #FOLDER_ATTRIBUTE,[a7]
    move.l [DesktopWindow::ITEM_PATH,a5],-[a7]
    CallGem LookForFile
    addq.l #4,a7
    move.w d0,[Frame::ERROR,a6]
    tst.w [Frame::ERROR,a6]
    beq NameIsUsed
    cmpi.w #ERROR_NO_FILE,[Frame::ERROR,a6]
    beq CreateIt
    cmpi.w #ERROR_NO_ACCESS,[Frame::ERROR,a6]
    bne CannotLook
    movea.l [DesktopWindow::ITEM_PATH,a5],a0
    move.b [a0],[Frame::DRIVE,a6]
    clr.b [Frame::DRIVE_END,a6]
    move.w #DesktopText::DISK_FULL,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DRIVE,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    CannotLook:
    bra EndDialog
    bra CreateIt
    NameIsUsed:
    move.w #DesktopText::BAD_FOLDER_NAME,[a7]
    CallGem ShowPlainAlert
    cmp.w #2,d0
    beq EndDialog
    bra AskAgain
    CreateIt:
    move.w #1,[a7]
    CallGem ShowBusy
    TryAgain:
    move.l [DesktopWindow::ITEM_PATH,a5],[a7]
    move.w #GEMDOS_DCREATE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    tst.l d0
    beq IsCreated
    move.w #DesktopText::FOLDER_FAILED,[a7]
    move.l [DesktopWindow::ITEM_PATH,a5],-[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    cmp.w #2,d0
    beq TryAgain
    bra EndBusy
    IsCreated:
    move.w #1,[Frame::IS_MADE,a6]
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    bra EndDialog
    AskAgain:
    bra.w Ask

    ; Read the windows that show the folder again.
    EndDialog:
    move.w #DesktopTree::NEW_FOLDER,[a7]
    CallGem HideDialog
    tst.w [Frame::IS_MADE,a6]
    beq Return
    move.w #1,[a7]
    move.l [DesktopWindow::PATH,a5],-[a7]
    CallGem RenewPathWindows
    addq.l #4,a7
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Sorts the items of a window with Shell's method. Folders come first, unless the order is <SortOrder::NONE>.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and the order, one of <SortOrder>, a
;;   word
.proc SortItems
    .enum Frame
        LOCALS = -$24
        OTHER_NAME = -$24
        NAME = -$20
        HELD = -$1C
        WINDOW = 8
        ORDER = $C
    .endenum
    ; D7: the number of items. D6: the distance between the two that are compared. D5: the item that is being placed.
    ; D4: the first of the two. D3: tells which one comes first. A5: the address of the items. A4 and A3: those of the
    ; two.
    link a6,#Frame::LOCALS

    ; The distance between the two starts at half the number, and is halved each time.
    movem.l d2-d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a0
    movea.l [DesktopWindow::ITEMS,a0],a5
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::ITEM_COUNT,a0],d7
    move.w d7,d6
    ext.l d6
    divs #2,d6
    bra.w TestIfDone
    SortByGap:
    move.w d6,d5
    bra.w TestIfAll
    PlaceItem:
    move.w d5,d4
    sub.w d6,d4
    bra.w TestIfFirst

    ; Folders come first.
    CompareItems:
    cmpi.w #SortOrder::NONE,[Frame::ORDER,a6]
    beq CompareThem
    movea.l a5,a0
    move.w d4,d1
    add.w d6,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    beq TestIfFile
    movea.l a5,a0
    move.w d4,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    bne CompareThem
    TestIfFile:
    movea.l a5,a0
    move.w d4,d1
    add.w d6,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    bne.w Exchange
    movea.l a5,a0
    move.w d4,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    bne.w NextItem

    ; Then the order that the user has chosen.
    CompareThem:
    movea.l a5,a3
    move.w d4,d0
    muls #FolderItem::SIZE,d0
    adda.l d0,a3
    movea.l a5,a4
    move.w d4,d0
    add.w d6,d0
    muls #FolderItem::SIZE,d0
    adda.l d0,a4
    move.l a5,d0
    move.w d4,d1
    muls #FolderItem::SIZE,d1
    add.l d1,d0
    add.l #FolderItem::NAME,d0
    move.l d0,[Frame::NAME,a6]
    move.l a5,d0
    move.w d4,d1
    add.w d6,d1
    muls #FolderItem::SIZE,d1
    add.l d1,d0
    add.l #FolderItem::NAME,d0
    move.l d0,[Frame::OTHER_NAME,a6]
    move.w [Frame::ORDER,a6],d0
    bra.w ChooseOrder
    OnNone:
    move.w [FolderItem::PLACE,a3],d0
    cmp.w [FolderItem::PLACE,a4],d0
    ble ComesFirst
    moveq #1,d3
    bra NoneCompared
    ComesFirst:
    moveq #-1,d3
    NoneCompared:
    bra.w TestIfInOrder

    ; The larger one first. With the same size, the names decide.
    OnBytes:
    move.l [FolderItem::BYTES,a4],d0
    cmp.l [FolderItem::BYTES,a3],d0
    ble TestIfLarger
    moveq #1,d3
    bra BytesCompared
    TestIfLarger:
    move.l [FolderItem::BYTES,a4],d0
    cmp.l [FolderItem::BYTES,a3],d0
    bge SameBytes
    moveq #-1,d3
    bra BytesCompared
    SameBytes:
    move.l [Frame::OTHER_NAME,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CompareTexts
    addq.l #4,a7
    move.w d0,d3
    BytesCompared:
    bra.w TestIfInOrder

    ; The extensions, from the period on, and then the names.
    OnKind:
    move.w #'.',[a7]
    move.l [Frame::OTHER_NAME,a6],-[a7]
    CallGem FindCharacter
    addq.l #4,a7
    move.l d0,[a7]
    move.w #'.',-[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem FindCharacter
    addq.l #6,a7
    move.l d0,-[a7]
    CallGem CompareTexts
    addq.l #4,a7
    move.w d0,d3
    bne TestIfInOrder
    OnName:
    move.l [Frame::OTHER_NAME,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CompareTexts
    addq.l #4,a7
    move.w d0,d3
    bra TestIfInOrder

    ; The later one first.
    OnDate:
    clr.w d3
    clr.w d0
    move.w [FolderItem::DATE,a4],d0
    cmp.w [FolderItem::DATE,a3],d0
    bls TestIfLater
    moveq #1,d3
    TestIfLater:
    clr.w d0
    move.w [FolderItem::DATE,a4],d0
    cmp.w [FolderItem::DATE,a3],d0
    bcc TestTime
    moveq #-1,d3
    TestTime:
    tst.w d3
    bne DateCompared
    clr.w d0
    move.w [FolderItem::TIME,a4],d0
    lsr.w #5,d0
    clr.w d1
    move.w [FolderItem::TIME,a3],d1
    lsr.w #5,d1
    cmp.w d1,d0
    bls DateCompared
    moveq #1,d3
    DateCompared:
    bra TestIfInOrder
    ChooseOrder:
    cmp.w #4,d0
    bhi TestIfInOrder
    asl.w #2,d0
    movea.w d0,a0
    adda.l #OrderRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    TestIfInOrder:
    tst.w d3
    ble NextItem

    ; Let the two change places.
    Exchange:
    movea.l a5,a1
    move.w d4,d2
    muls #FolderItem::SIZE,d2
    adda.l d2,a1
    movea.l a6,a0
    adda.l #Frame::HELD,a0
    moveq #FolderItem::SIZE / 2 - 1,d0
    CopyToHeld:
    move.w [a1]+,[a0]+
    dbf d0,CopyToHeld
    movea.l a5,a1
    move.w d4,d2
    add.w d6,d2
    muls #FolderItem::SIZE,d2
    adda.l d2,a1
    movea.l a5,a0
    move.w d4,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    moveq #FolderItem::SIZE / 2 - 1,d0
    CopyDown:
    move.w [a1]+,[a0]+
    dbf d0,CopyDown
    movea.l a6,a1
    adda.l #Frame::HELD,a1
    movea.l a5,a0
    move.w d4,d1
    add.w d6,d1
    muls #FolderItem::SIZE,d1
    adda.l d1,a0
    moveq #FolderItem::SIZE / 2 - 1,d0
    CopyFromHeld:
    move.w [a1]+,[a0]+
    dbf d0,CopyFromHeld
    sub.w d6,d4
    TestIfFirst:
    tst.w d4
    bge.w CompareItems
    NextItem:
    addq.w #1,d5
    TestIfAll:
    cmp.w d7,d5
    blt.w PlaceItem
    ext.l d6
    divs #2,d6
    TestIfDone:
    tst.w d6
    bgt.w SortByGap
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Puts the items of a window into its objects, from a certain one on.
;; In: a7 = the stack, with the return address, the first item, a word, and the address of the <DesktopWindow>
.proc FillObjects
    .enum Frame
        LOCALS = -$10
        TEXT = -$10
        SHAPE = -$C
        TEXT_BYTES = -$A
        TREE = -8
        ITEMS = -4
        ITEM = 8
        WINDOW = $A
    .endenum
    ; D7: the item. D6: the object. D5: the number of items. D4: the number of objects. A5: the address of the
    ; <DesktopWindow>. A4: that of the icon's shape. A3: that of the object.
    link a6,#Frame::LOCALS

    ; Without items, the tree has no objects.
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopWindow::TREE,a5],a3
    move.w #-1,[a3]
    move.w [DesktopWindow::ITEM_COUNT,a5],d5
    bne HasItems
    move.w #-1,[ScreenObject::FIRST,a3]
    move.w #-1,[ScreenObject::LAST,a3]
    bra.w Return
    bra Begin
    HasItems:
    move.w #1,[ScreenObject::FIRST,a3]
    move.w #1,[ScreenObject::LAST,a3]
    Begin:
    adda.l #ScreenObject::SIZE,a3
    move.l [DesktopWindow::ITEMS,a5],[Frame::ITEMS,a6]
    move.w [DesktopWindow::LAST_OBJECT,a5],d4
    addq.w #1,d4
    move.w #DesktopTree::TEXT_LINE,[a7]
    CallGem GetTree
    move.l d0,[Frame::TREE,a6]
    movea.l [Frame::TREE,a6],a0
    movea.l [ScreenObject::SIZE + ScreenObject::DETAILS,a0],a0
    move.l [a0],[a7]
    CallGem MeasureText
    move.w d0,[Frame::TEXT_BYTES,a6]
    move.l [DesktopWindow::TEXTS,a5],[Frame::TEXT,a6]
    moveq #1,d6
    move.w [Frame::ITEM,a6],d7
    bra.w TestIfRoom

    ; An icon: the shape for its name, with the name as the label.
    PutItem:
    tst.w [ShowsText]
    bne.w PutText
    move.l a6,[a7]
    addi.l #Frame::SHAPE,[a7]
    move.w d7,d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    movea.l d0,a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    beq IsFile
    clr.w -[a7]
    bra FindShape
    IsFile:
    move.w #-1,-[a7]
    FindShape:
    move.w d7,d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    move.l d0,-[a7]
    addi.l #FolderItem::NAME,[a7]
    CallGem FindIconFor
    addq.l #6,a7
    move.w [Frame::SHAPE,a6],[a7]
    CallGem GetIconShape
    movea.l d0,a4
    move.l [ScreenObject::DETAILS,a3],[a7]
    move.l a4,-[a7]
    CallGem CopyIconShape
    addq.l #4,a7
    movea.l [ScreenObject::DETAILS,a3],a0
    clr.b [IconDetails::LETTER + 1,a0]
    move.w d7,d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    add.l #FolderItem::NAME,d0
    movea.l [ScreenObject::DETAILS,a3],a1
    move.l d0,[IconDetails::LABEL,a1]
    bra EndObject

    ; A line of text.
    PutText:
    move.l [Frame::TEXT,a6],[a7]
    move.w d7,d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    move.l d0,-[a7]
    CallGem DescribeItem
    addq.l #4,a7
    move.w [Frame::TEXT_BYTES,a6],d0
    ext.l d0
    add.l d0,[Frame::TEXT,a6]
    movea.l [Frame::TEXT,a6],a0
    clr.b [-1,a0]

    ; The object is shown as the item is selected, and leads to the next one.
    EndObject:
    clr.w [ScreenObject::FLAGS,a3]
    move.w d7,d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    movea.l d0,a0
    move.w [FolderItem::STATE,a0],[ScreenObject::STATE,a3]
    move.w d6,d0
    addq.w #1,d0
    move.w d0,[a3]
    addq.w #1,d7
    addq.w #1,d6
    adda.l #ScreenObject::SIZE,a3
    TestIfRoom:
    cmp.w d5,d7
    bge EndObjects
    cmp.w d4,d6
    blt.w PutItem

    ; The last object leads back to the tree.
    EndObjects:
    suba.l #ScreenObject::SIZE,a3
    clr.w [a3]
    move.w d6,d0
    subq.w #1,d0
    movea.l [DesktopWindow::TREE,a5],a1
    move.w d0,[ScreenObject::LAST,a1]
    move.w [Frame::ITEM,a6],[DesktopWindow::FIRST_ITEM,a5]
    adda.l #ScreenObject::SIZE,a3
    bra TestIfAllHidden

    ; Hide the others.
    HideObject:
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a3]
    addq.w #1,d6
    adda.l #ScreenObject::SIZE,a3
    TestIfAllHidden:
    cmp.w d4,d6
    blt HideObject
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Reads a window's folder into the memory, and sorts it.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
;; Out: d0 = 1, or 0 when the first search had an error; a later error or a lack of memory only ends the reading
.proc ReadFolder
    .enum Frame
        LOCALS = -$16
        INDEX = -$16
        ERROR = -$14
        PATH = -$12
        PATTERN = -$E
        WINDOW = 8
    .endenum
    ; D7: the number of items. D6: the limit for them, which only TOS 2.06 takes from the room that there is. D5: the
    ; bytes in all files. A5: the address of the <DesktopWindow>. A4: that of the <FolderItem>.
    link a6,#Frame::LOCALS

    ; Take the pattern from the path, in capitals, and look for all files instead.
    movem.l d4-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    clr.l d7
    clr.l d5
    move.l #DesktopSearch,[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [DesktopWindow::PATH,a5],[Frame::PATH,a6]
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyItemName
    addq.l #4,a7
    clr.w [Frame::INDEX,a6]
    bra TestIfAllCapitals
    ToCapitalLetter:
    movea.l a6,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    move.l a0,-[a7]
    movea.w [Frame::INDEX,a6],a0
    move.b [Frame::PATTERN,a6,a0.w],d0
    ext.w d0
    move.w d0,-[a7]
    CallGem ToCapital
    addq.l #2,a7
    movea.l [a7]+,a0
    move.b d0,[Frame::PATTERN,a0]
    addq.w #1,[Frame::INDEX,a6]
    TestIfAllCapitals:
    movea.w [Frame::INDEX,a6],a0
    tst.b [Frame::PATTERN,a6,a0.w]
    bne ToCapitalLetter
    move.l [Frame::PATH,a6],[a7]
    move.l #AllFilesPattern,-[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne FindFirst

    ; The cartridge has its own search.
    move.l #DesktopSearch,[a7]
    CallGem FindFirstCartridge
    tst.w d0
    beq NoCartridgeFile
    clr.w d0
    bra KeepCartridgeAnswer
    NoCartridgeFile:
    moveq #1,d0
    KeepCartridgeAnswer:
    move.w d0,[Frame::ERROR,a6]
    bra TestAnswer
    FindFirst:
    move.w #READABLE_FILES,[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::ERROR,a6]
    TestAnswer:
    tst.w [Frame::ERROR,a6]
    beq FreeOld
    cmpi.w #ERROR_NO_FILE,[Frame::ERROR,a6]
    beq FreeOld
    move.l [Frame::PATH,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    clr.w d0
    bra.w Return

    ; Give back the memory of the items before.
    FreeOld:
    tst.l [DesktopWindow::ITEMS,a5]
    beq TestIfAny
    move.l [DesktopWindow::ITEMS,a5],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.l [DesktopWindow::ITEMS,a5]
    TestIfAny:
    cmpi.w #ERROR_NO_FILE,[Frame::ERROR,a6]
    beq.w EndReading

    ; Take the largest block that is free, and give back later what isn't used.
    move.l #-1,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a4
    move.l a4,d0
    bne CountRoom
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    bra.w SortThem
    CountRoom:
    .if TOS_VERSION >= $206
    move.l #FolderItem::SIZE,-[a7]
    move.l a4,-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,d6
    .endif
    move.l a4,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a4
    move.l a4,[DesktopWindow::ITEMS,a5]
    .if TOS_VERSION >= $206
    tst.l d6
    beq.w EndReading
    .else

    ; A fault: A4 is now the address of the memory and not its size, and it is divided by the size of an item twice. The
    ; limit has nothing to do with the room that there is.
    move.l #FolderItem::SIZE * FolderItem::SIZE,-[a7]
    move.l a4,-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,d6
    .endif

    ; No disk's name, and not the folders `.` and `..`. Files have to fit the pattern.
    TestFound:
    btst #3,[DesktopSearch + FileMatch::ATTRIBUTES]
    bne FindNext
    btst #4,[DesktopSearch + FileMatch::ATTRIBUTES]
    beq TestName
    cmpi.b #'.',[DesktopSearch + FileMatch::NAME]
    beq FindNext
    bra TestRoom
    TestName:
    move.l #DesktopSearch + FileMatch::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq FindNext
    TestRoom:
    cmp.l d6,d7
    bgt RoomIsFull
    move.w d7,[FoundItem + FolderItem::PLACE]
    clr.w [FoundItem + FolderItem::STATE]
    movea.l #FoundItem,a1
    movea.l a4,a0
    moveq #FolderItem::SIZE / 2 - 1,d0
    CopyWord:
    move.w [a1]+,[a0]+
    dbf d0,CopyWord
    adda.l #FolderItem::PLACE + 2,a4
    add.l [DesktopSearch + FileMatch::BYTES],d5
    addq.l #1,d7
    bra FindNext
    RoomIsFull:
    bra EndReading
    FindNext:
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne FindNextOnDisk
    CallGem FindNextCartridge
    tst.w d0
    beq NoMoreCartridge
    clr.w d0
    bra KeepNextAnswer
    NoMoreCartridge:
    moveq #1,d0
    KeepNextAnswer:
    move.w d0,[Frame::ERROR,a6]
    bra TestIfFound
    FindNextOnDisk:
    move.w #GEMDOS_FSNEXT,[a7]
    CallGem AskDesktopGemdos
    move.w d0,[Frame::ERROR,a6]
    TestIfFound:
    tst.w [Frame::ERROR,a6]
    beq.w TestFound

    ; Put the pattern back, and keep only the memory that is used.
    EndReading:
    move.l [Frame::PATH,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem SetNameInPath
    addq.l #4,a7
    tst.l d7
    beq FreeAll
    move.l a4,d0
    sub.l [DesktopWindow::ITEMS,a5],d0
    move.l d0,[a7]
    move.l [DesktopWindow::ITEMS,a5],-[a7]
    clr.w -[a7]
    move.w #GEMDOS_MSHRINK,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    bra SortThem
    FreeAll:
    move.l [DesktopWindow::ITEMS,a5],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.l [DesktopWindow::ITEMS,a5]
    SortThem:
    move.w d7,[DesktopWindow::ITEM_COUNT,a5]
    move.w [SortsBy],[a7]
    move.l a5,-[a7]
    CallNear SortItems
    addq.l #4,a7
    moveq #1,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc
