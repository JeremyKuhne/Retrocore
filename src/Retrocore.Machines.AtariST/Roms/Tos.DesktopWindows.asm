; retrocore: style=strict
;; TOS 1.04: THE DESKTOP'S WINDOWS
;;
;; The Desktop's records of its windows, how the files are placed in them, and how they scroll. Tos.asm describes the
;; system as a whole.

;; Sets how the windows show files, and the measures that follow from it.
.proc SetView
    .enum Frame
        SHOWS_TEXT = 8
        SORT_ORDER = $A
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    move.w [Frame::SHOWS_TEXT,a6],[DesktopData::SHOWS_TEXT,a5]
    move.w [Frame::SORT_ORDER,a6],[DesktopData::SORT_ORDER,a5]
    move.w [Frame::SHOWS_TEXT,a6],d0
    bra.w TestIt

    ; Text: lines of 45 characters, and 43 in the low resolution.
    MeasureText:
    cmpi.w #320,[GemScreenWidth]
    bne SetFileWidth
    moveq #43,d0
    bra SetFileWidth2
    SetFileWidth:
    moveq #45,d0
    SetFileWidth2:
    muls [LetterWidth],d0
    move.w d0,[DesktopData::FILE_WIDTH,a5]
    move.w [LetterHeight],[DesktopData::FILE_HEIGHT,a5]
    cmpi.w #320,[GemScreenWidth]
    bne SetFileGapX
    clr.w d0
    bra SetFileGapX2
    SetFileGapX:
    move.w [LetterWidth],d0
    asl.w #1,d0
    subq.w #1,d0
    SetFileGapX2:
    move.w d0,[DesktopData::FILE_GAP_X,a5]
    move.w #2,[DesktopData::FILE_GAP_Y,a5]
    move.w [DesktopData::TEXT_OUTLINE_POINTS,a5],[DesktopData::OUTLINE_POINTS,a5]
    lea [DesktopData::TEXT_OUTLINE,a5],a0
    move.l a0,[DesktopData::OUTLINE,a5]
    bra KeepMeasures

    ; Icons: on a screen with more than 300 lines they have a gap of 8 pixels between the columns. That between the rows
    ; is always 2.
    MeasureIcons:
    move.w [DesktopData::ICON_WIDTH,a5],[DesktopData::FILE_WIDTH,a5]
    move.w [DesktopData::ICON_HEIGHT,a5],[DesktopData::FILE_HEIGHT,a5]
    cmpi.w #300,[GemScreenHeight]
    bgt SetFileGapX3
    clr.w d0
    bra SetFileGapX4
    SetFileGapX3:
    moveq #8,d0
    SetFileGapX4:
    move.w d0,[DesktopData::FILE_GAP_X,a5]
    move.w #2,[DesktopData::FILE_GAP_Y,a5]
    move.w [DesktopData::ICON_OUTLINE_POINTS,a5],[DesktopData::OUTLINE_POINTS,a5]
    lea [DesktopData::ICON_OUTLINE,a5],a0
    move.l a0,[DesktopData::OUTLINE,a5]
    bra KeepMeasures
    TestIt:
    tst.w d0
    beq MeasureIcons
    cmp.w #1,d0
    beq.w MeasureText

    ; The distance between the columns, and how many there can be.
    KeepMeasures:
    move.w [DesktopData::FILE_WIDTH,a5],d0
    add.w [DesktopData::FILE_GAP_X,a5],d0
    move.w d0,[DesktopData::COLUMN_WIDTH,a5]
    move.w [DesktopData::FILE_HEIGHT,a5],d0
    add.w [DesktopData::FILE_GAP_Y,a5],d0
    move.w d0,[DesktopData::ROW_HEIGHT,a5]
    move.w [DesktopData::FULL_AREA + Rectangle::WIDTH,a5],d0
    ext.l d0
    divs [DesktopData::COLUMN_WIDTH,a5],d0
    move.w d0,[DesktopData::COLUMNS_ACROSS,a5]
    bne Return
    move.w #1,[DesktopData::COLUMNS_ACROSS,a5]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Prepares the tree of the objects: the root, the desktop and four windows, all others free. Then it prepares the
;; windows' records.
.proc StartObjects
    .enum Frame
        LOCALS = -4
        ITEMS = -4
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [DesktopState],a4
    lea [DesktopData::ITEMS,a4],a0
    move.l a0,[DesktopData::ITEMS_ADDRESS,a4]
    move.l a0,d0
    move.l d0,[Frame::ITEMS,a6]
    clr.w d7
    bra TestIndex
    RepeatSetFirst:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #-1,[DesktopData::ITEMS + ScreenObject::FIRST,a0]
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #-1,[DesktopData::ITEMS,a0]
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #-1,[DesktopData::ITEMS + ScreenObject::LAST,a0]
    addq.w #1,d7
    TestIndex:
    cmp.w #MOST_ITEMS,d7
    blt RepeatSetFirst
    pea [DesktopData::ITEMS,a4]
    move.l #RootObject,-[a7]
    move.w #ScreenObject::SIZE,-[a7]
    CallGem CopyCountedBytes
    adda.w #10,a7
    move.w [GemScreenHeight],[a7]
    move.w [GemScreenWidth],-[a7]
    clr.l -[a7]
    pea [DesktopData::ITEMS + ScreenObject::X,a4]
    CallGem MakeRectangle
    adda.w #10,a7
    clr.w d7
    bra TestIndex2
    RepeatDoCopyCountedBytes:
    move.l a4,d0
    move.w d7,d1
    addq.w #1,d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::ITEMS,[a7]
    move.l #WindowObject,-[a7]
    move.w #24,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    move.w d7,[a7]
    addq.w #1,[a7]
    clr.w -[a7]
    move.l [Frame::ITEMS,a6],-[a7]
    CallGem AddObjectAndYield
    addq.l #6,a7
    addq.w #1,d7
    TestIndex2:
    cmp.w #5,d7
    blt RepeatDoCopyCountedBytes

    ; The windows show icons by their names, until DESKTOP.INF says something else.
    clr.l -[a7]
    CallNear SetView
    addq.l #4,a7
    clr.w d7
    bra TestIndex3
    RepeatClearItem:
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a5
    adda.l [DesktopWindows],a5

    ; The records are free, and the windows' places are those of DESKTOP.INF.
    clr.w [DesktopWindow::ITEM,a5]
    clr.w [DesktopWindow::WINDOW,a5]
    move.w #Rectangle::SIZE,[a7]
    move.l a4,d0
    move.w d7,d1
    muls #SavedWindow::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::SAVED_WINDOWS,[a7]
    move.w d7,d0
    asl.w #3,d0
    ext.l d0
    add.l #WindowPlaces,d0
    move.l d0,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.w #1,d7
    TestIndex3:
    cmp.w #MOST_WINDOWS,d7
    blt RepeatClearItem
    movea.l [DesktopState],a0
    clr.w [DesktopData::WINDOW_COUNT,a0]
    clr.w [OpenedWindows]
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Takes a <DesktopWindow>, an object for it, and a window of the AES.
;; Out: d0 = the record, or 0 when four windows are open or the AES has none left
.proc TakeWindow
    .enum Frame
        ITEM = 8
    .endenum
    ; D7: the object.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    cmpi.w #MOST_WINDOWS,[DesktopData::WINDOW_COUNT,a3]
    bne DoTakeWindowObject
    clr.l d0
    bra.w Return
    DoTakeWindowObject:
    move.w [OpenedWindows],d0
    asl.w #3,d0
    ext.l d0
    movea.l d0,a4
    adda.l #WindowPlaces,a4
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    CallGem TakeWindowObject
    addq.l #8,a7
    move.w d0,d7
    tst.w d7
    beq.w Answer
    addq.w #1,[DesktopData::WINDOW_COUNT,a3]
    addq.w #1,[OpenedWindows]
    move.w d7,d0
    subq.w #2,d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a5
    adda.l [DesktopWindows],a5
    clr.w [DesktopWindow::FLAGS,a5]
    move.w [Frame::ITEM,a6],[DesktopWindow::ITEM,a5]
    move.w d7,[DesktopWindow::ROOT,a5]
    clr.w [DesktopWindow::COLUMN,a5]
    clr.w [DesktopWindow::ROW,a5]
    move.w [Rectangle::WIDTH,a4],d0
    ext.l d0
    divs [DesktopData::COLUMN_WIDTH,a3],d0
    move.w d0,[DesktopWindow::COLUMNS_SHOWN,a5]
    move.w [Rectangle::HEIGHT,a4],d0
    ext.l d0
    divs [DesktopData::ROW_HEIGHT,a3],d0
    move.w d0,[DesktopWindow::ROWS_SHOWN,a5]
    clr.w [DesktopWindow::COLUMNS,a5]
    clr.w [DesktopWindow::ROWS,a5]
    move.l [DesktopData::AREA + Rectangle::WIDTH,a3],-[a7]
    move.l [DesktopData::AREA,a3],-[a7]
    move.w #-1,-[a7]
    CallGem CreateWindowAndYield
    adda.w #10,a7
    move.w d0,[DesktopWindow::WINDOW,a5]
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    pea [DesktopWindow::AREA,a5]
    CallGem MakeRectangle
    adda.w #12,a7
    cmpi.w #-1,[DesktopWindow::WINDOW,a5]
    beq DoFreeWindow
    move.l a5,d0
    bra Return
    bra Answer
    DoFreeWindow:
    move.l a5,[a7]
    CallNearest FreeWindow
    Answer:
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Gives a window with its object back. The place that it had is the next window's.
.proc FreeWindow
    .enum Frame
        WINDOW = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    cmpi.w #-1,[DesktopWindow::WINDOW,a5]
    beq StepWindowCount
    move.w [DesktopWindow::WINDOW,a5],[a7]
    CallGem DeleteWindowAndYield
    StepWindowCount:
    movea.l [DesktopState],a0
    move.w [DesktopData::WINDOW_COUNT,a0],d0
    movea.l [DesktopState],a1
    subq.w #1,[DesktopData::WINDOW_COUNT,a1]
    clr.w [DesktopWindow::WINDOW,a5]
    clr.w [DesktopWindow::ITEM,a5]
    move.w #1,[a7]
    move.w [DesktopWindow::ROOT,a5],-[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],-[a7]
    CallGem ReorderObjectAndYield
    addq.l #6,a7
    clr.l [a7]
    clr.l -[a7]
    move.w [DesktopWindow::ROOT,a5],-[a7]
    CallGem StartItems
    addq.l #6,a7
    subq.w #1,[OpenedWindows]
    move.w #Rectangle::SIZE,[a7]
    pea [DesktopWindow::AREA,a5]
    move.w [OpenedWindows],d0
    asl.w #3,d0
    ext.l d0
    add.l #WindowPlaces,d0
    move.l d0,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    ReturnGem SAVED_A5
.endproc

;; Finds the record of a window.
;; Out: d0 = the <DesktopWindow>, or 0
.proc FindDesktopWindow
    .enum Frame
        WINDOW = 8
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestIndex
    RepeatTestWindow:
    movea.l [DesktopWindows],a0
    move.w d7,d1
    muls #DesktopWindow::SIZE,d1
    move.w [6,a0,d1.l],d0
    cmp.w [Frame::WINDOW,a6],d0
    bne StepIndex
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    bra Return
    StepIndex:
    addq.w #1,d7
    TestIndex:
    cmp.w #MOST_WINDOWS,d7
    blt RepeatTestWindow
    clr.l d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Puts a window's object above those of the others, and makes its folder the current one.
.proc PutWindowOnTop
    .enum Frame
        LOCALS = -2
        UNUSED = -2
        WINDOW = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w #-1,[a7]
    move.w [DesktopWindow::ROOT,a5],-[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],-[a7]
    CallGem ReorderObjectAndYield
    addq.l #6,a7
    pea [DesktopWindow::TITLE,a5]
    movea.l [DesktopState],a0
    move.l [DesktopData::CARTRIDGE_NAME,a0],-[a7]
    CallGem IsSameText
    addq.l #8,a7
    tst.w d0
    bne Return
    pea [$20,a5]
    move.b [DesktopWindow::TITLE + 1,a5],d0
    ext.w d0
    move.w d0,-[a7]
    CallGem OpenPath
    addq.l #6,a7
    Return:
    ReturnGem SAVED_A5
.endproc

;; Finds the window on top, and makes its folder the current one.
;; Out: d0 = the <DesktopWindow>, or 0 when there is no window
.proc FindTopWindow
    ; D7: the object.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [DesktopState],a5

    ; The last object in the root is the highest one. It has no size when no window is open.
    move.w [DesktopData::ITEMS + ScreenObject::LAST,a5],d7
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    tst.w [DesktopData::ITEMS + ScreenObject::WIDTH,a0]
    beq Answer
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    tst.w [DesktopData::ITEMS + ScreenObject::HEIGHT,a0]
    beq Answer
    move.w d7,d0
    subq.w #2,d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a4
    adda.l [DesktopWindows],a4
    pea [DesktopWindow::TITLE,a4]
    move.l [DesktopData::CARTRIDGE_NAME,a5],-[a7]
    CallGem IsSameText
    addq.l #8,a7
    tst.w d0
    bne Skip
    pea [$20,a4]
    move.b [DesktopWindow::TITLE + 1,a4],d0
    ext.w d0
    move.w d0,-[a7]
    CallGem OpenPath
    addq.l #6,a7
    Skip:
    move.l a4,d0
    bra Return
    bra Return
    Answer:
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Tells the record of a window by its place in the pile.
;; Out: d0 = the <DesktopWindow>, for 1 the lowest one's and for 4 the top one's; those of windows that aren't open are
;;   among them
.proc FindWindowByOrder
    .enum Frame
        NUMBER = 8
    .endenum
    ; D6: the object. D7: the count.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::NUMBER,a6],d7
    movea.l [DesktopState],a5
    move.w [DesktopData::ITEMS + ScreenObject::FIRST,a5],d6
    bra StepCount
    RepeatSetObject:
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [DesktopData::ITEMS,a0],d6
    StepCount:
    move.w d7,d0
    subq.w #1,d7
    tst.w d0
    bne RepeatSetObject
    move.w d6,d0
    subq.w #2,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Works out which files of its folder a window shows.
.proc PlanFiles
    .enum Frame
        WINDOW = 8
        COLUMNS = $C
        ROWS = $E
        FIRST = $10
    .endenum
    ; D5: how many are shown. D6: the count. D7: how many are skipped.
    link a6,#0
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopState],a3

    ; The files are counted, and none has an object now.
    clr.w d6
    movea.l [DesktopWindow::FOLDER,a5],a0
    movea.l [FolderRecord::FILES,a0],a4
    bra TestColumnsAcross
    RepeatSetItem:
    move.w #-1,[ListedFile::ITEM,a4]
    addq.w #1,d6
    movea.l [a4],a4
    TestColumnsAcross:
    move.l a4,d0
    bne RepeatSetItem

    ; How many columns and rows they fill, at least one each.
    cmp.w [DesktopData::COLUMNS_ACROSS,a3],d6
    bge SetColumns
    move.w d6,d0
    bra SetColumns2
    SetColumns:
    move.w [DesktopData::COLUMNS_ACROSS,a3],d0
    SetColumns2:
    move.w d0,[DesktopWindow::COLUMNS,a5]
    move.w d6,d0
    ext.l d0
    divs [DesktopData::COLUMNS_ACROSS,a3],d0
    move.w d0,[DesktopWindow::ROWS,a5]
    move.w d6,d0
    ext.l d0
    divs [DesktopData::COLUMNS_ACROSS,a3],d0
    swap d0
    tst.w d0
    beq TestRows
    addq.w #1,[DesktopWindow::ROWS,a5]
    TestRows:
    tst.w [DesktopWindow::ROWS,a5]
    bne TestColumns
    addq.w #1,[DesktopWindow::ROWS,a5]
    TestColumns:
    tst.w [DesktopWindow::COLUMNS,a5]
    bne TestColumns2
    addq.w #1,[DesktopWindow::COLUMNS,a5]

    ; How many of them the window shows, at least one. When it shows more than follows the first one, it goes back.
    TestColumns2:
    tst.w [Frame::COLUMNS,a6]
    bne DoGetSmaller
    addq.w #1,[Frame::COLUMNS,a6]
    DoGetSmaller:
    move.w [DesktopWindow::COLUMNS,a5],[a7]
    move.w [Frame::COLUMNS,a6],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[DesktopWindow::COLUMNS_SHOWN,a5]
    move.w d0,d5
    bra TestShown
    RepeatStepColumn:
    subq.w #1,[DesktopWindow::COLUMN,a5]
    TestShown:
    move.w [DesktopWindow::COLUMNS,a5],d0
    sub.w [DesktopWindow::COLUMN,a5],d0
    cmp.w d0,d5
    bgt RepeatStepColumn
    tst.w [Frame::ROWS,a6]
    bne DoGetSmaller2
    addq.w #1,[Frame::ROWS,a6]
    DoGetSmaller2:
    move.w [DesktopWindow::ROWS,a5],[a7]
    move.w [Frame::ROWS,a6],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[DesktopWindow::ROWS_SHOWN,a5]
    move.w d0,d5
    bra TestShown2
    RepeatStepRow:
    subq.w #1,[DesktopWindow::ROW,a5]
    TestShown2:
    move.w [DesktopWindow::ROWS,a5],d0
    sub.w [DesktopWindow::ROW,a5],d0
    cmp.w d0,d5
    bgt RepeatStepRow

    ; The first file that is shown.
    move.w [DesktopWindow::ROW,a5],d7
    muls [DesktopData::COLUMNS_ACROSS,a3],d7
    add.w [DesktopWindow::COLUMN,a5],d7
    movea.l [DesktopWindow::FOLDER,a5],a0
    movea.l [FolderRecord::FILES,a0],a4
    bra StepSkipped
    RepeatStepSkipped:
    movea.l [a4],a4
    StepSkipped:
    move.w d7,d0
    subq.w #1,d7
    tst.w d0
    beq Answer
    move.l a4,d0
    bne RepeatStepSkipped
    Answer:
    movea.l [Frame::FIRST,a6],a0
    move.l a4,[a0]
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Notes the <InstalledItem> whose pattern a file's name has.
.proc FindKindOfFile
    .enum Frame
        FILE = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    pea [ListedFile::IS_PROGRAM,a5]
    pea [ListedFile::NAME,a5]
    move.w #-1,-[a7]
    btst #4,[ListedFile::ATTRIBUTES,a5]
    beq DoFindInstalledItem
    move.w #1,-[a7]
    bra DoFindInstalledItem2
    DoFindInstalledItem:
    clr.w -[a7]
    DoFindInstalledItem2:
    clr.w -[a7]
    CallGem FindInstalledItem
    adda.w #14,a7
    move.l d0,[ListedFile::KIND,a5]
    ReturnGem SAVED_A5
.endproc

;; Gives the files that a window shows their objects, icons or lines of text, and sets the window's sliders.
.proc PlaceFiles
    .enum Frame
        LOCALS = -$16
        SLIDER_SIZE = -$16
        WINDOW_NUMBER = -$14
        Y = -$12
        X = -$10
        UNUSED = -$E
        IGNORED = -$C
        ICON = -$A
        ROWS = -8
        COLUMNS = -6
        FIRST = -4
        WINDOW = 8
        AREA = $C
    .endenum
    ; A5: the window. A4: the <ListedFile>. A3: <DesktopData>. D3, D4: the column and the row. D7: the object.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopState],a3
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [DesktopWindow::ROOT,a5],-[a7]
    CallGem StartItems
    adda.w #10,a7
    pea [Frame::FIRST,a6]
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],d0
    ext.l d0
    divs [DesktopData::ROW_HEIGHT,a3],d0
    move.w d0,-[a7]
    move.w [Frame::AREA + Rectangle::WIDTH,a6],d0
    ext.l d0
    divs [DesktopData::COLUMN_WIDTH,a3],d0
    move.w d0,-[a7]
    move.l a5,-[a7]
    CallNear PlanFiles
    adda.w #12,a7
    movea.l [Frame::FIRST,a6],a4

    ; One column and one row more than fit are filled, so that their parts show at the edges.
    move.w [DesktopWindow::COLUMNS,a5],[a7]
    move.w [DesktopWindow::COLUMN,a5],d0
    sub.w d0,[a7]
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],-[a7]
    addq.w #1,[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[Frame::COLUMNS,a6]
    move.w [DesktopWindow::ROWS,a5],[a7]
    move.w [DesktopWindow::ROW,a5],d0
    sub.w d0,[a7]
    move.w [DesktopWindow::ROWS_SHOWN,a5],-[a7]
    addq.w #1,[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[Frame::ROWS,a6]
    clr.w d3
    move.w d3,d4
    bra.w TestColumns
    RepeatSetY:
    move.w d4,d0
    muls [DesktopData::ROW_HEIGHT,a3],d0
    move.w d0,[Frame::Y,a6]
    move.w d3,d0
    muls [DesktopData::COLUMN_WIDTH,a3],d0
    move.w d0,[Frame::X,a6]
    move.l [DesktopData::FILE_WIDTH,a3],-[a7]
    move.w [DesktopData::FILE_GAP_Y,a3],-[a7]
    move.w [Frame::Y,a6],d0
    add.w d0,[a7]
    move.w [DesktopData::FILE_GAP_X,a3],-[a7]
    move.w [Frame::X,a6],d0
    add.w d0,[a7]
    move.w [DesktopWindow::ROOT,a5],-[a7]
    CallGem TakeItem
    adda.w #10,a7
    move.w d0,d7
    tst.w d7
    beq.w Return
    move.w d7,[ListedFile::ITEM,a4]
    movea.l a3,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectState::WITHOUT_MASK,[DesktopData::ITEMS + ScreenObject::STATE,a0]
    movea.l a3,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [DesktopData::ITEMS + ScreenObject::FLAGS,a0]
    move.w [DesktopData::SHOWS_TEXT,a3],d0
    bra.w TestIt

    ; A line of text is an <OwnDrawing>, whose parameter is the file's attributes with all that follows.
    MakeLine:
    movea.l a3,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectKind::OWN_DRAWING,[DesktopData::ITEMS + ScreenObject::KIND,a0]
    move.l a3,d0
    move.w d7,d1
    asl.w #3,d1
    ext.l d1
    add.l d1,d0
    add.l #DesktopData::TEXT_LINES,d0
    movea.l a3,a1
    move.w d7,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    move.l d0,[DesktopData::ITEMS + ScreenObject::DETAILS,a1]
    movea.l a3,a0
    move.w d7,d1
    asl.w #3,d1
    ext.l d1
    adda.l d1,a0
    move.l [FileTextDrawing],[DesktopData::TEXT_LINES,a0]
    movea.l a3,a1
    move.w d7,d2
    asl.w #3,d2
    ext.l d2
    adda.l d2,a1
    lea [ListedFile::ATTRIBUTES,a4],a0
    move.l a0,[DesktopData::TEXT_LINES + OwnDrawing::ARGUMENT,a1]
    move.l a4,[a7]
    CallNear FindKindOfFile
    bra.w GoToNextFile

    ; An icon gets a copy of the picture for its kind, with the file's name.
    MakeIcon:
    movea.l a3,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectKind::ICON,[DesktopData::ITEMS + ScreenObject::KIND,a0]
    move.l a4,[a7]
    CallNear FindKindOfFile
    tst.w [ListedFile::IS_PROGRAM,a4]
    beq SetIcon
    movea.l [ListedFile::KIND,a4],a0
    move.w [$12,a0],d0
    bra SetIcon2
    SetIcon:
    movea.l [ListedFile::KIND,a4],a0
    move.w [$14,a0],d0
    SetIcon2:
    move.w d0,[Frame::ICON,a6]
    movea.l a3,a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [Frame::ICON,a6],[DesktopData::ICON_NUMBERS,a0]
    move.l a3,d0
    move.w d7,d1
    muls #IconDetails::SIZE,d1
    add.l d1,d0
    add.l #DesktopData::ICONS,d0
    movea.l a3,a1
    move.w d7,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    move.l d0,[DesktopData::ITEMS + ScreenObject::DETAILS,a1]
    move.l a3,d0
    move.w d7,d1
    muls #IconDetails::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::ICONS,[a7]
    move.l a3,d0
    move.w [Frame::ICON,a6],d1
    muls #IconDetails::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::FILE_PICTURES,[a7]
    move.w #34,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    movea.l a3,a1
    move.w d7,d2
    muls #IconDetails::SIZE,d2
    adda.l d2,a1
    lea [ListedFile::NAME,a4],a0
    move.l a0,[DesktopData::ICONS + IconDetails::LABEL,a1]
    bra GoToNextFile
    TestIt:
    tst.w d0
    beq.w MakeIcon
    cmp.w #1,d0
    beq.w MakeLine
    GoToNextFile:
    movea.l [a4],a4
    addq.w #1,d3
    cmp.w [Frame::COLUMNS,a6],d3
    bne TestColumns
    addq.w #1,d4
    clr.w d3

    ; At the end of a row, the files to the right of the window, and those to its left in the next row, are left out.
    move.w [DesktopWindow::COLUMNS,a5],d6
    sub.w [Frame::COLUMNS,a6],d6
    bra StepRest
    RepeatStepRest:
    movea.l [a4],a4
    StepRest:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    beq TestColumns
    move.l a4,d0
    bne RepeatStepRest
    TestColumns:
    cmp.w [Frame::COLUMNS,a6],d3
    bge SetWindowNumber
    cmp.w [Frame::ROWS,a6],d4
    bge SetWindowNumber
    move.l a4,d0
    bne.w RepeatSetY

    ; The horizontal slider's size and place. The AES may make it larger than it was told.
    SetWindowNumber:
    move.w [DesktopWindow::WINDOW,a5],[Frame::WINDOW_NUMBER,a6]
    move.w [DesktopWindow::COLUMNS,a5],[a7]
    move.w #1000,-[a7]
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,[Frame::SLIDER_SIZE,a6]
    clr.w [a7]
    clr.l -[a7]
    move.w [Frame::SLIDER_SIZE,a6],-[a7]
    move.w #WindowField::SLIDER_WIDTH,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem SetWindowFieldAndYield
    adda.w #10,a7
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::SLIDER_SIZE,a6]
    move.w #WindowField::SLIDER_WIDTH,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
    move.w [DesktopWindow::COLUMNS,a5],d0
    cmp.w [DesktopWindow::COLUMNS_SHOWN,a5],d0
    ble SetSlider
    move.w [DesktopWindow::COLUMNS,a5],[a7]
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],d0
    sub.w d0,[a7]
    move.w #1000,-[a7]
    move.w [DesktopWindow::COLUMN,a5],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,d5
    bra DoSetWindowFieldAndYield
    SetSlider:
    clr.w d5
    DoSetWindowFieldAndYield:
    clr.w [a7]
    clr.l -[a7]
    move.w d5,-[a7]
    move.w #WindowField::SLIDER_X,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem SetWindowFieldAndYield
    adda.w #10,a7

    ; The vertical one's.
    move.w [DesktopWindow::ROWS,a5],[a7]
    move.w #1000,-[a7]
    move.w [DesktopWindow::ROWS_SHOWN,a5],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,[Frame::SLIDER_SIZE,a6]
    clr.w [a7]
    clr.l -[a7]
    move.w [Frame::SLIDER_SIZE,a6],-[a7]
    move.w #WindowField::SLIDER_HEIGHT,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem SetWindowFieldAndYield
    adda.w #10,a7
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::SLIDER_SIZE,a6]
    move.w #WindowField::SLIDER_HEIGHT,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
    move.w [DesktopWindow::ROWS,a5],d0
    cmp.w [DesktopWindow::ROWS_SHOWN,a5],d0
    ble SetSlider2
    move.w [DesktopWindow::ROWS,a5],[a7]
    move.w [DesktopWindow::ROWS_SHOWN,a5],d0
    sub.w d0,[a7]
    move.w #1000,-[a7]
    move.w [DesktopWindow::ROW,a5],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,d5
    bra DoSetWindowFieldAndYield2
    SetSlider2:
    clr.w d5
    DoSetWindowFieldAndYield2:
    clr.w [a7]
    clr.l -[a7]
    move.w d5,-[a7]
    move.w #WindowField::SLIDER_Y,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem SetWindowFieldAndYield
    adda.w #10,a7
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Moves what a window shows to another row or column.
.proc ScrollWindow
    .enum Frame
        LOCALS = -$1E
        VISIBLE = -$1E
        AREA = -$16
        SWAPPED = -$E
        GOES_BACK = -$C
        HEIGHT = -$A
        WIDTH = -8
        TO_Y = -6
        TO_X = -4
        SHOWN = -2
        WINDOW = 8
        IS_VERTICAL = $C
        PLACE = $E
    .endenum
    ; D6: the distance. D7: the place.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [Frame::PLACE,a6],d7
    lea [Frame::AREA,a6],a4

    ; From 0 to the last place that fills the window.
    tst.w d7
    ble SetPlace
    move.w d7,d0
    bra SetPlace2
    SetPlace:
    clr.w d0
    SetPlace2:
    move.w d0,d7
    tst.w [Frame::IS_VERTICAL,a6]
    beq DoGetSmaller
    move.w d7,[a7]
    move.w [DesktopWindow::ROWS,a5],-[a7]
    move.w [DesktopWindow::ROWS_SHOWN,a5],d0
    sub.w d0,[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,d7
    move.w [DesktopWindow::ROWS_SHOWN,a5],[Frame::SHOWN,a6]
    move.w d7,d6
    sub.w [DesktopWindow::ROW,a5],d6
    add.w d6,[DesktopWindow::ROW,a5]
    bra TestDistance
    DoGetSmaller:
    move.w d7,[a7]
    move.w [DesktopWindow::COLUMNS,a5],-[a7]
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],d0
    sub.w d0,[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,d7
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],[Frame::SHOWN,a6]
    move.w d7,d6
    sub.w [DesktopWindow::COLUMN,a5],d6
    add.w d6,[DesktopWindow::COLUMN,a5]
    TestDistance:
    tst.w d6
    bne DoGetWindowArea
    clr.w d0
    bra.w Return
    DoGetWindowArea:
    move.l a4,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallNear GetWindowArea
    addq.l #4,a7
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    move.l a5,-[a7]
    CallNear PlaceFiles
    adda.w #12,a7

    ; What stays in sight is copied on the screen, unless a part of the window is outside of the desktop, or nothing
    ; stays.
    pea [Frame::VISIBLE,a6]
    move.l a4,-[a7]
    CallGem CopyRectangle
    addq.l #8,a7
    pea [Frame::VISIBLE,a6]
    move.l #DesktopArea,-[a7]
    CallGem IntersectRectangles
    addq.l #8,a7
    pea [Frame::VISIBLE,a6]
    move.l a4,-[a7]
    CallGem IsSameRectangle, IsSameRectangle2
    addq.l #8,a7
    tst.w d0
    beq.w DoRedrawPlace2
    tst.w d6
    blt SetGoesBack
    clr.w d0
    bra SetGoesBack2
    SetGoesBack:
    moveq #1,d0
    SetGoesBack2:
    move.w d0,[Frame::GOES_BACK,a6]
    beq TestShown
    move.w d6,d0
    neg.w d0
    move.w d0,d6
    TestShown:
    cmp.w [Frame::SHOWN,a6],d6
    bge.w DoRedrawPlace2
    tst.w [Frame::IS_VERTICAL,a6]
    beq ClearToX
    clr.w d0
    move.w d0,[Frame::TO_X,a6]
    move.w d0,d5
    move.w d6,d4
    movea.l [DesktopState],a0
    move.w d4,d0
    muls [DesktopData::ROW_HEIGHT,a0],d0
    move.w d0,d4
    clr.w [Frame::TO_Y,a6]
    move.w [Rectangle::WIDTH,a4],[Frame::WIDTH,a6]
    move.w [Rectangle::HEIGHT,a4],d0
    sub.w d4,d0
    move.w d0,[Frame::HEIGHT,a6]
    bra TestGoesBack
    ClearToX:
    move.w d6,d5
    movea.l [DesktopState],a0
    move.w d5,d0
    muls [DesktopData::COLUMN_WIDTH,a0],d0
    move.w d0,d5
    clr.w [Frame::TO_X,a6]
    clr.w d0
    move.w d0,[Frame::TO_Y,a6]
    move.w d0,d4
    move.w [Rectangle::WIDTH,a4],d0
    sub.w d5,d0
    move.w d0,[Frame::WIDTH,a6]
    move.w [Rectangle::HEIGHT,a4],[Frame::HEIGHT,a6]

    ; To go back, the two places are exchanged.
    TestGoesBack:
    tst.w [Frame::GOES_BACK,a6]
    beq DoSetDrawingArea
    move.w d5,[Frame::SWAPPED,a6]
    move.w [Frame::TO_X,a6],d5
    move.w [Frame::SWAPPED,a6],[Frame::TO_X,a6]
    move.w d4,[Frame::SWAPPED,a6]
    move.w [Frame::TO_Y,a6],d4
    move.w [Frame::SWAPPED,a6],[Frame::TO_Y,a6]
    DoSetDrawingArea:
    move.l a4,[a7]
    CallGem SetDrawingArea
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Rectangle::Y,a4],-[a7]
    move.w [Frame::TO_Y,a6],d0
    add.w d0,[a7]
    move.w [a4],-[a7]
    move.w [Frame::TO_X,a6],d0
    add.w d0,[a7]
    move.w d4,-[a7]
    move.w [Rectangle::Y,a4],d0
    add.w d0,[a7]
    move.w d5,-[a7]
    move.w [a4],d0
    add.w d0,[a7]
    move.w #3,-[a7]
    CallGem CopyOnScreen
    adda.w #12,a7

    ; The rest is drawn.
    tst.w [Frame::IS_VERTICAL,a6]
    beq TestGoesBack2
    tst.w [Frame::GOES_BACK,a6]
    bne UseHeight
    move.w [Frame::HEIGHT,a6],d0
    add.w d0,[Rectangle::Y,a4]
    UseHeight:
    move.w [Frame::HEIGHT,a6],d0
    sub.w d0,[Rectangle::HEIGHT,a4]
    bra DoRedrawPlace2
    TestGoesBack2:
    tst.w [Frame::GOES_BACK,a6]
    bne DoRedrawPlace
    move.w [Frame::WIDTH,a6],d0
    add.w d0,[a4]
    DoRedrawPlace:
    move.w [Frame::WIDTH,a6],d0
    sub.w d0,[Rectangle::WIDTH,a4]
    DoRedrawPlace2:
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem RedrawPlace
    adda.w #10,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Scrolls a window to where its slider was moved.
.proc MoveSlider
    .enum Frame
        LOCALS = -$10
        SLIDER_SIZE = -$10
        FIELD = -$E
        IGNORED = -$C
        SHOWN = -$A
        ALL = -8
        UNUSED_2 = -6
        TARGET = -4
        UNUSED = -2
        WINDOW = 8
        PLACE = $A
        IS_VERTICAL = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],[a7]
    CallNear FindDesktopWindow
    movea.l d0,a5
    tst.w [Frame::IS_VERTICAL,a6]
    beq SetAll
    move.w [DesktopWindow::ROWS,a5],[Frame::ALL,a6]
    move.w [DesktopWindow::ROWS_SHOWN,a5],[Frame::SHOWN,a6]
    move.w #16,[Frame::FIELD,a6]
    bra DoGetWindowFieldAndYield
    SetAll:
    move.w [DesktopWindow::COLUMNS,a5],[Frame::ALL,a6]
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],[Frame::SHOWN,a6]
    move.w #15,[Frame::FIELD,a6]

    ; The slider's size is asked for and not used.
    DoGetWindowFieldAndYield:
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::SLIDER_SIZE,a6]
    move.w [Frame::FIELD,a6],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #20,a7
    move.w #1000,[a7]
    move.w [Frame::ALL,a6],-[a7]
    move.w [Frame::SHOWN,a6],d0
    sub.w d0,[a7]
    move.w [Frame::PLACE,a6],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,[Frame::TARGET,a6]
    move.w [Frame::TARGET,a6],[a7]
    move.w [Frame::IS_VERTICAL,a6],-[a7]
    move.l a5,-[a7]
    CallNear ScrollWindow
    addq.l #6,a7
    ReturnGem SAVED_A5
.endproc

;; Scrolls a window by a row, a column or a page.
.proc StepWindow
    .enum Frame
        WINDOW = 8
        STEP = $A
    .endenum
    ; D6: the place. D7: whether it is vertical.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],[a7]
    CallNear FindDesktopWindow
    movea.l d0,a5
    moveq #1,d7
    move.w [Frame::STEP,a6],d0
    bra ByStep
    PageUp:
    move.w [DesktopWindow::ROW,a5],d6
    sub.w [DesktopWindow::ROWS_SHOWN,a5],d6
    bra Scroll
    PageDown:
    move.w [DesktopWindow::ROW,a5],d6
    add.w [DesktopWindow::ROWS_SHOWN,a5],d6
    bra Scroll
    RowUp:
    move.w [DesktopWindow::ROW,a5],d6
    subq.w #1,d6
    bra Scroll
    RowDown:
    move.w [DesktopWindow::ROW,a5],d6
    addq.w #1,d6
    bra Scroll
    PageLeft:
    move.w [DesktopWindow::COLUMN,a5],d6
    sub.w [DesktopWindow::COLUMNS_SHOWN,a5],d6
    clr.w d7
    bra Scroll
    PageRight:
    move.w [DesktopWindow::COLUMN,a5],d6
    add.w [DesktopWindow::COLUMNS_SHOWN,a5],d6
    clr.w d7
    bra Scroll
    ColumnLeft:
    move.w [DesktopWindow::COLUMN,a5],d6
    subq.w #1,d6
    clr.w d7
    bra Scroll
    ColumnRight:
    move.w [DesktopWindow::COLUMN,a5],d6
    addq.w #1,d6
    clr.w d7
    bra Scroll
    ByStep:
    cmp.w #ScrollStep::COLUMN_RIGHT,d0
    bhi Scroll
    asl.w #2,d0
    movea.w d0,a0
    adda.l #StepRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Scroll:
    move.w d6,[a7]
    move.w d7,-[a7]
    move.l a5,-[a7]
    CallNear ScrollWindow
    addq.l #6,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Places the files of all windows anew, and has the windows drawn.
.proc RefreshAllWindows
    .enum Frame
        LOCALS = -8
        AREA = -8
    .endenum
    ; D6: the window. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [DesktopState],a5
    clr.w d7
    bra TestIndex
    RepeatSetWindow:
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    movea.l d0,a0
    move.w [6,a0],d6
    tst.w d6
    beq StepIndex
    pea [Frame::AREA,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d6,-[a7]
    CallNear GetWindowArea
    addq.l #8,a7
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    move.l d0,-[a7]
    CallNear PlaceFiles
    adda.w #12,a7
    StepIndex:
    addq.w #1,d7
    TestIndex:
    cmp.w #MOST_WINDOWS,d7
    blt RepeatSetWindow
    moveq #MOST_WINDOWS,d7
    bra TestIndex2
    RepeatDoFindWindowByOrder:
    move.w d7,[a7]
    CallNear FindWindowByOrder
    movea.l d0,a4
    tst.w [DesktopWindow::WINDOW,a4]
    beq StepIndex2
    pea [Frame::AREA,a6]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a4],-[a7]
    CallNear GetWindowArea
    addq.l #8,a7
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.w [DesktopWindow::WINDOW,a4],-[a7]
    move.w [DesktopId],-[a7]
    move.w #GemMessageKind::REDRAW,-[a7]
    CallGem SendWindowMessage
    adda.w #14,a7
    StepIndex2:
    subq.w #1,d7
    TestIndex2:
    tst.w d7
    bne RepeatDoFindWindowByOrder
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the next selected object in another one.
;; Out: d0 = its number, or 0 when there is none left
.proc FindNextSelected
    .enum Frame
        TREE = 8
        PARENT = $C
        OBJECT = $E
    .endenum
    ; D6: the object. D7: the parent.
    link a6,#0
    movem.l d5-d7,-[a7]

    ; After 0 it starts with the first one.
    move.w [Frame::PARENT,a6],d7
    move.w [Frame::OBJECT,a6],d6
    tst.w d6
    bne SetObject
    move.w d7,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w [ScreenObject::FIRST,a0],d6
    bra Skip
    SetObject:
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w [a0],d6
    Skip:
    bra TestParent
    RepeatTestState:
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq SetObject2
    move.w d6,d0
    bra Return
    SetObject2:
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w [a0],d6

    ; The last object leads back to the one that contains it, which has a lower number.
    TestParent:
    cmp.w d7,d6
    bgt RepeatTestState
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Tells the name under an icon on the desktop.
;; Out: d0 = the address of the text
.proc GetIconName
    .enum Frame
        LOCALS = -$C
        UNUSED = -$C
        NAME = -8
        DETAILS = -4
        OBJECT = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopState],d0
    movea.l d0,a0
    move.l [DesktopData::ITEMS + ScreenObject::DETAILS,a0],[Frame::DETAILS,a6]
    movea.l [Frame::DETAILS,a6],a0
    move.l [IconDetails::LABEL,a0],[Frame::NAME,a6]
    move.l [Frame::NAME,a6],d0
    ReturnGem 0
.endproc

;; Makes a window's information line: how many bytes its files take, and how many there are.
.proc MakeInfoLine
    .enum Frame
        LOCALS = -6
        BYTES = -6
        COUNT = -2
        WINDOW = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopState],a4
    movea.l [DesktopWindow::FOLDER,a5],a0
    move.l [FolderRecord::BYTES,a0],[Frame::BYTES,a6]
    movea.l [DesktopWindow::FOLDER,a5],a0
    move.w [FolderRecord::FILE_COUNT,a0],[Frame::COUNT,a6]
    pea [DesktopData::MESSAGE_TEXT,a4]
    clr.w -[a7]
    move.w #TEXT_RESOURCE,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    move.l [DesktopData::MESSAGE_TEXT,a4],[a7]
    move.l [DesktopBuffer],-[a7]
    CallGem CopyText
    addq.l #4,a7
    pea [Frame::BYTES,a6]
    move.l [DesktopBuffer],-[a7]
    pea [DesktopWindow::INFO,a5]
    CallGem FormatText
    adda.w #12,a7
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Makes a window's title: its path up to the pattern, between two spaces.
.proc MakeTitle
    .enum Frame
        WINDOW = 8
    .endenum
    ; A3: the title. A4: the path.
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopWindow::FOLDER,a5],a4
    addq.l #8,a4
    lea [DesktopWindow::TITLE,a5],a3
    move.b #' ',[a3]+
    bra TestIt
    RepeatTestIt:
    move.b [a4]+,[a3]+
    TestIt:
    tst.b [a4]
    beq Answer
    cmpi.b #'*',[a4]
    bne RepeatTestIt
    Answer:
    move.b #' ',[a3]+
    clr.b [a3]
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Reads one of a window's rectangles.
.proc GetWindowArea
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        WINDOW = 8
        FIELD = $A
        AREA = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::AREA,a6],[a7]
    addq.l #Rectangle::HEIGHT,[a7]
    move.l [Frame::AREA,a6],-[a7]
    addq.l #Rectangle::WIDTH,[a7]
    move.l [Frame::AREA,a6],-[a7]
    addq.l #Rectangle::Y,[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.l [Frame::WINDOW,a6],-[a7]
    CallGem GetWindowFieldAndYield
    adda.w #16,a7
    ReturnGem 0
.endproc
