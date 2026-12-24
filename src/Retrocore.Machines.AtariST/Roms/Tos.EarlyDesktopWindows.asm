; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE DESKTOP'S WINDOWS
;;
;; How the windows show their files, scrolling, and the windows' titles. Tos.DesktopWindows.asm has the later versions'.
;; Tos.asm describes the system as a whole.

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
    bra.w ChooseView

    ; Text: lines of 45 characters, and 43 in the low resolution.
    MeasureText:
    cmpi.w #320,[GemScreenWidth]
    bne SetFileWidth
    moveq #43,d0
    bra HasLetterCount
    SetFileWidth:
    moveq #45,d0
    HasLetterCount:
    muls [LetterWidth],d0
    move.w d0,[DesktopData::FILE_WIDTH,a5]
    move.w [LetterHeight],[DesktopData::FILE_HEIGHT,a5]
    cmpi.w #320,[GemScreenWidth]
    bne SetFileGapX
    clr.w d0
    bra HasTextGap
    SetFileGapX:
    move.w [LetterWidth],d0
    asl.w #1,d0
    subq.w #1,d0
    HasTextGap:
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
    bra HasIconGap
    SetFileGapX3:
    moveq #8,d0
    HasIconGap:
    move.w d0,[DesktopData::FILE_GAP_X,a5]
    move.w #2,[DesktopData::FILE_GAP_Y,a5]
    move.w [DesktopData::ICON_OUTLINE_POINTS,a5],[DesktopData::OUTLINE_POINTS,a5]
    lea [DesktopData::ICON_OUTLINE,a5],a0
    move.l a0,[DesktopData::OUTLINE,a5]
    bra KeepMeasures
    ChooseView:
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
;; Uses: d0-d2, a0-a2
.proc StartObjects
    ; D7: the index. A5: a <DesktopWindow>.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    CallGem StartItems
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    ; The windows show icons by their names, until DESKTOP.INF says something else.
    CallGem SetView
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    clr.w d7
    bra TestWindow
    NextWindow:
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a5
    adda.l [DesktopWindows],a5
    clr.w [DesktopWindow::ITEM,a5]
    clr.w [DesktopWindow::WINDOW,a5]
    addq.w #1,d7
    TestWindow:
    cmp.w #MOST_WINDOWS,d7
    blt NextWindow
    movea.l [DesktopState],a0
    clr.w [DesktopData::WINDOW_COUNT,a0]
    ReturnGem SAVED_D7 | SAVED_A5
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
    cmpi.w #4,[DesktopData::WINDOW_COUNT,a3]
    bne StepWindowCount
    clr.l d0
    bra.w Return
    StepWindowCount:
    movea.l a3,a4
    move.w [DesktopData::WINDOW_COUNT,a3],d0
    muls #SavedWindow::SIZE,d0
    adda.l d0,a4
    adda.l #DesktopData::SAVED_WINDOWS,a4
    .if TOS_VERSION < $102
    addq.w #1,[DesktopData::WINDOW_COUNT,a3]
    move.w [6,a4],[a7]
    move.w [4,a4],-[a7]
    move.w [2,a4],-[a7]
    move.w [a4],-[a7]
    .else
    addq.w #1,[DesktopData::WINDOW_COUNT,a3]
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    .endif
    CallGem TakeWindowObject
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    move.w d0,d7
    tst.w d7
    .if TOS_VERSION < $102
    beq.w Answer
    .else
    beq Answer
    .endif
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
    move.w [DesktopData::AREA + Rectangle::HEIGHT,a3],[a7]
    .if TOS_VERSION < $102
    move.w [DesktopData::AREA + Rectangle::WIDTH,a3],-[a7]
    move.w [DesktopData::AREA + Rectangle::Y,a3],-[a7]
    .else
    move.l [DesktopData::AREA + Rectangle::Y,a3],-[a7]
    .endif
    move.w [DesktopData::AREA,a3],-[a7]
    move.w #-1,-[a7]
    CallGem CreateWindowAndYield
    addq.l #8,a7
    move.w d0,[DesktopWindow::WINDOW,a5]
    cmpi.w #-1,[DesktopWindow::WINDOW,a5]
    beq DoFreeWindow
    move.l a5,d0
    bra Return
    bra Answer
    DoFreeWindow:
    move.l a5,[a7]
    CallGem FreeWindow
    Answer:
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Gives a window with its object back. The next window gets the place in <DesktopData::SAVED_WINDOWS> that has the
;; number of the windows left.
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
    clr.w [a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    clr.w -[a7]
    move.w [DesktopWindow::ROOT,a5],-[a7]
    CallGem SetWindowObject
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

;; Puts a window's object above those of the others. From TOS 1.02 on it also makes its folder the current one, unless
;; it shows the cartridge.
.proc PutWindowOnTop
    .enum Frame
        WINDOW = 8
    .endenum
    .if TOS_VERSION < $102
    link a6,#-4
    .else
    link a6,#-6
    .endif
    move.w #-1,[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.w [$A,a0],-[a7]
    movea.l [DesktopState],a0
    move.l [DesktopData::ITEMS_ADDRESS,a0],-[a7]
    CallGem ReorderObjectAndYield
    addq.l #6,a7
    .if TOS_VERSION >= $102
    move.l [Frame::WINDOW,a6],[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    move.l #CartridgeName,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne Return
    move.l [Frame::WINDOW,a6],[a7]
    addi.l #DesktopWindow::TITLE + 4,[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.b [DesktopWindow::TITLE + 1,a0],d0
    ext.w d0
    move.w d0,-[a7]
    CallGem OpenPath
    addq.l #2,a7
    .endif
    Return:
    ReturnGem 0
.endproc

;; Finds the window on top. From TOS 1.02 on it also makes its folder the current one, unless it shows the cartridge.
;; Out: d0 = the <DesktopWindow>, or 0 when there is no window
;; Uses: d1-d2, a0-a2
.proc FindTopWindow
    .enum Frame
        WINDOW = -4
    .endenum
    ; D7: the object. A5: <DesktopData>.
    .if TOS_VERSION < $102
    link a6,#0
    .else
    link a6,#-4
    .endif
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5

    ; The last object in the root is the highest one. It has no size when no window is open.
    move.w [DesktopData::ITEMS + ScreenObject::LAST,a5],d7
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    tst.w [DesktopData::ITEMS + ScreenObject::WIDTH,a0]
    beq HasNone
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    tst.w [DesktopData::ITEMS + ScreenObject::HEIGHT,a0]
    beq HasNone
    move.w d7,d0
    subq.w #2,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    .if TOS_VERSION >= $102
    move.l d0,[Frame::WINDOW,a6]
    move.l [Frame::WINDOW,a6],[a7]
    addi.l #DesktopWindow::TITLE,[a7]
    move.l #CartridgeName,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne IsOpen
    move.l [Frame::WINDOW,a6],[a7]
    addi.l #DesktopWindow::TITLE + 4,[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.b [DesktopWindow::TITLE + 1,a0],d0
    ext.w d0
    move.w d0,-[a7]
    CallGem OpenPath
    addq.l #2,a7
    IsOpen:
    move.l [Frame::WINDOW,a6],d0
    .endif
    bra Return
    bra Return
    HasNone:
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Finds a window by its place among the others.
;; In: a7 = the stack, with the return address and the place, 1 for the lowest window, a word
;; Out: d0 = the index of its <DesktopWindow>
;; Uses: d1-d2, a0-a2
.proc FindWindowObject
    .enum Frame
        ORDER = 8
    .endenum
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::ORDER,a6],d7
    movea.l [DesktopState],a5

    ; D6: an object, first that of the desktop. The windows' objects follow it from the bottom up.
    move.w [DesktopData::ITEMS + ScreenObject::FIRST,a5],d6
    bra TestOrder
    NextObject:
    movea.l a5,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [DesktopData::ITEMS,a0],d6
    TestOrder:
    move.w d7,d0
    subq.w #1,d7
    tst.w d0
    bne NextObject
    move.w d6,d0
    subq.w #2,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Tells the record of a window by its place in the pile.
;; Out: d0 = the <DesktopWindow>, for 1 the lowest one's and for 4 the top one's; those of windows that aren't open are
;;   among them
.proc FindWindowByOrder
    .enum Frame
        NUMBER = 8
    .endenum
    link a6,#-4
    move.w [Frame::NUMBER,a6],[a7]
    CallGem FindWindowObject
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    ReturnGem 0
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
    bra HasColumns
    SetColumns:
    move.w [DesktopData::COLUMNS_ACROSS,a3],d0
    HasColumns:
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
    bne TestColumnsShown
    addq.w #1,[DesktopWindow::COLUMNS,a5]

    ; How many of them the window shows, at least one. When it shows more than follows the first one, it goes back.
    TestColumnsShown:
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
    bne LimitRowsShown
    addq.w #1,[Frame::ROWS,a6]
    LimitRowsShown:
    move.w [DesktopWindow::ROWS,a5],[a7]
    move.w [Frame::ROWS,a6],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[DesktopWindow::ROWS_SHOWN,a5]
    move.w d0,d5
    bra TestRowsShown
    RepeatStepRow:
    subq.w #1,[DesktopWindow::ROW,a5]
    TestRowsShown:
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
    btst #4,[ListedFile::ATTRIBUTES,a5]
    beq DoFindInstalledItem
    move.l a5,[a7]
    addi.l #ListedFile::IS_PROGRAM,[a7]
    move.l a5,-[a7]
    addi.l #ListedFile::NAME,[a7]
    .if TOS_VERSION < $102
    move.w #-1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | $FFFF,-[a7]
    .endif
    clr.w -[a7]
    CallGem FindInstalledItem
    adda.l #10,a7
    move.l d0,[ListedFile::KIND,a5]
    bra UseTime
    DoFindInstalledItem:
    move.l a5,[a7]
    addi.l #ListedFile::IS_PROGRAM,[a7]
    move.l a5,-[a7]
    addi.l #ListedFile::NAME,[a7]
    move.w #-1,-[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    CallGem FindInstalledItem
    adda.l #10,a7
    move.l d0,[ListedFile::KIND,a5]
    UseTime:
    ReturnGem SAVED_A5
.endproc

;; Gives the files that a window shows their objects, icons or lines of text, and sets the window's sliders.
;;
;; A fault: when no object is left, the root becomes that of the file.
;; In: a7 = the stack, with the return address, the <DesktopWindow>, and the rectangle inside its frame, four words
;; Uses: d0-d2, a0-a2
.proc PlaceFiles
    .enum Frame
        LOCALS = -$1A
        SLIDER_SIZE = -$1A
        WINDOW_NUMBER = -$18
        Y = -$16
        X = -$14
        IGNORED = -$10
        ICON = -$E
        ROW_COUNT = -$C
        COLUMNS = -$A
        COLUMN = -8
        ROW = -6
        FILE = -4
        WINDOW = 8
        AREA = $C
    .endenum
    ; A5: the window. A4: <DesktopData>. D7: the object.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [DesktopState],a4
    move.w [Frame::AREA + 6,a6],[a7]
    .if TOS_VERSION < $102
    move.w [Frame::AREA + 4,a6],-[a7]
    move.w [Frame::AREA + 2,a6],-[a7]
    .else
    move.l [Frame::AREA + 2,a6],-[a7]
    .endif
    move.w [Frame::AREA,a6],-[a7]
    move.w [DesktopWindow::ROOT,a5],-[a7]
    CallGem SetWindowObject
    addq.l #8,a7
    move.l a6,[a7]
    subq.l #-Frame::FILE,[a7]
    move.w [Frame::AREA + 6,a6],d0
    ext.l d0
    divs [DesktopData::ROW_HEIGHT,a4],d0
    move.w d0,-[a7]
    move.w [Frame::AREA + 4,a6],d0
    ext.l d0
    divs [DesktopData::COLUMN_WIDTH,a4],d0
    move.w d0,-[a7]
    move.l a5,-[a7]
    CallGem PlanFiles
    addq.l #8,a7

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
    move.w d0,[Frame::ROW_COUNT,a6]
    clr.w d0
    move.w d0,[Frame::COLUMN,a6]
    move.w d0,[Frame::ROW,a6]
    bra.w TestIfMore
    NextFile:
    move.w [DesktopData::ROW_HEIGHT,a4],d0
    muls [Frame::ROW,a6],d0
    move.w d0,[Frame::Y,a6]
    move.w [DesktopData::COLUMN_WIDTH,a4],d0
    muls [Frame::COLUMN,a6],d0
    move.w d0,[Frame::X,a6]
    move.w [DesktopData::FILE_HEIGHT,a4],[a7]
    move.w [DesktopData::FILE_WIDTH,a4],-[a7]
    move.w [DesktopData::FILE_GAP_Y,a4],-[a7]
    move.w [Frame::Y,a6],d0
    add.w d0,[a7]
    move.w [DesktopData::FILE_GAP_X,a4],-[a7]
    move.w [Frame::X,a6],d0
    add.w d0,[a7]
    move.w [DesktopWindow::ROOT,a5],-[a7]
    CallGem TakeItem
    addq.l #8,a7
    move.w d0,d7
    tst.w d7
    movea.l [Frame::FILE,a6],a0
    move.w d7,[ListedFile::ITEM,a0]
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectState::WITHOUT_MASK,[DesktopData::ITEMS + ScreenObject::STATE,a0]
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [DesktopData::ITEMS + ScreenObject::FLAGS,a0]
    move.w [DesktopData::SHOWS_TEXT,a4],d0
    bra.w ChooseLook

    ; A line of text is an <OwnDrawing>, whose parameter is the file's attributes with all that follows.
    MakeLine:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectKind::OWN_DRAWING,[DesktopData::ITEMS + ScreenObject::KIND,a0]
    move.l a4,d0
    move.w d7,d1
    asl.w #3,d1
    ext.l d1
    add.l d1,d0
    add.l #DesktopData::TEXT_LINES,d0
    movea.l a4,a1
    move.w d7,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    move.l d0,[DesktopData::ITEMS + ScreenObject::DETAILS,a1]
    movea.l a4,a0
    move.w d7,d1
    asl.w #3,d1
    ext.l d1
    adda.l d1,a0
    move.l [FileTextDrawing],[DesktopData::TEXT_LINES,a0]
    move.l [Frame::FILE,a6],d0
    add.l #ListedFile::ATTRIBUTES,d0
    movea.l a4,a1
    move.w d7,d2
    asl.w #3,d2
    ext.l d2
    adda.l d2,a1
    move.l d0,[DesktopData::TEXT_LINES + 4,a1]
    move.l [Frame::FILE,a6],[a7]
    CallGem FindKindOfFile
    bra.w StepFile

    ; An icon gets a copy of the picture for its kind, with the file's name.
    MakeIcon:
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectKind::ICON,[DesktopData::ITEMS + ScreenObject::KIND,a0]
    move.l [Frame::FILE,a6],[a7]
    CallGem FindKindOfFile
    movea.l [Frame::FILE,a6],a0
    tst.w [ListedFile::IS_PROGRAM,a0]
    beq IsDocument
    movea.l [Frame::FILE,a6],a0
    movea.l [ListedFile::KIND,a0],a0
    move.w [InstalledItem::ICON,a0],d0
    bra HasIcon
    IsDocument:
    movea.l [Frame::FILE,a6],a0
    movea.l [ListedFile::KIND,a0],a0
    move.w [InstalledItem::DOCUMENT_ICON,a0],d0
    HasIcon:
    move.w d0,[Frame::ICON,a6]
    movea.l a4,a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [Frame::ICON,a6],[DesktopData::ICON_NUMBERS,a0]
    move.l a4,d0
    move.w d7,d1
    muls #IconDetails::SIZE,d1
    add.l d1,d0
    add.l #DesktopData::ICONS,d0
    movea.l a4,a1
    move.w d7,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    move.l d0,[DesktopData::ITEMS + ScreenObject::DETAILS,a1]
    move.l a4,d0
    move.w d7,d1
    muls #IconDetails::SIZE,d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::ICONS,[a7]
    move.l a4,d0
    move.w [Frame::ICON,a6],d1
    muls #IconDetails::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::FILE_PICTURES,[a7]
    move.w #IconDetails::SIZE,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7
    move.l [Frame::FILE,a6],d0
    add.l #ListedFile::NAME,d0
    movea.l a4,a1
    move.w d7,d2
    muls #IconDetails::SIZE,d2
    adda.l d2,a1
    move.l d0,[DesktopData::ICONS + IconDetails::LABEL,a1]
    bra StepFile
    ChooseLook:
    tst.w d0
    beq.w MakeIcon
    cmp.w #1,d0
    beq.w MakeLine
    StepFile:
    movea.l [Frame::FILE,a6],a0
    move.l [a0],[Frame::FILE,a6]
    addq.w #1,[Frame::COLUMN,a6]
    move.w [Frame::COLUMN,a6],d0
    cmp.w [Frame::COLUMNS,a6],d0
    bne TestIfMore
    addq.w #1,[Frame::ROW,a6]
    clr.w [Frame::COLUMN,a6]

    ; At the end of a row, the files to the right of the window, and those to its left in the next row, are left out.
    move.w [DesktopWindow::COLUMNS,a5],d6
    sub.w [Frame::COLUMNS,a6],d6
    bra StepRest
    SkipFile:
    movea.l [Frame::FILE,a6],a0
    move.l [a0],[Frame::FILE,a6]
    StepRest:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    beq TestIfMore
    tst.l [Frame::FILE,a6]
    bne SkipFile
    TestIfMore:
    move.w [Frame::COLUMN,a6],d0
    cmp.w [Frame::COLUMNS,a6],d0
    bge SetSliders
    move.w [Frame::ROW,a6],d0
    cmp.w [Frame::ROW_COUNT,a6],d0
    bge SetSliders
    tst.l [Frame::FILE,a6]
    bne.w NextFile

    ; The horizontal slider's size and place. The AES may make it larger than it was told.
    SetSliders:
    move.w [DesktopWindow::WINDOW,a5],[Frame::WINDOW_NUMBER,a6]
    move.w [DesktopWindow::COLUMNS,a5],[a7]
    move.w #1000,-[a7]
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,[Frame::SLIDER_SIZE,a6]
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    clr.w -[a7]
    move.w [Frame::SLIDER_SIZE,a6],-[a7]
    move.w #WindowField::SLIDER_WIDTH,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem SetWindowFieldAndYield
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.l a6,[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SLIDER_SIZE,[a7]
    move.w #WindowField::SLIDER_WIDTH,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [DesktopWindow::COLUMNS,a5],d0
    cmp.w [DesktopWindow::COLUMNS_SHOWN,a5],d0
    ble FitsAcross
    move.w [DesktopWindow::COLUMNS,a5],[a7]
    move.w [DesktopWindow::COLUMNS_SHOWN,a5],d0
    sub.w d0,[a7]
    move.w #1000,-[a7]
    move.w [DesktopWindow::COLUMN,a5],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,d5
    bra HasPlace
    FitsAcross:
    clr.w d5
    HasPlace:
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    clr.w -[a7]
    move.w d5,-[a7]
    move.w #WindowField::SLIDER_X,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem SetWindowFieldAndYield
    .if TOS_VERSION >= $102
    adda.l #12,a7
    .endif

    ; The vertical one's.
    .if TOS_VERSION < $102
    adda.l #10,a7
    .endif
    move.w [DesktopWindow::ROWS,a5],[a7]
    move.w #1000,-[a7]
    move.w [DesktopWindow::ROWS_SHOWN,a5],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,[Frame::SLIDER_SIZE,a6]
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    clr.w -[a7]
    move.w [Frame::SLIDER_SIZE,a6],-[a7]
    move.w #WindowField::SLIDER_HEIGHT,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem SetWindowFieldAndYield
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.l a6,[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SLIDER_SIZE,[a7]
    move.w #WindowField::SLIDER_HEIGHT,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [DesktopWindow::ROWS,a5],d0
    cmp.w [DesktopWindow::ROWS_SHOWN,a5],d0
    ble FitsDown
    move.w [DesktopWindow::ROWS,a5],[a7]
    move.w [DesktopWindow::ROWS_SHOWN,a5],d0
    sub.w d0,[a7]
    move.w #1000,-[a7]
    move.w [DesktopWindow::ROW,a5],-[a7]
    CallGem ScaleRounded
    addq.l #4,a7
    move.w d0,d5
    bra HasPlace2
    FitsDown:
    clr.w d5
    HasPlace2:
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    clr.w -[a7]
    move.w d5,-[a7]
    move.w #WindowField::SLIDER_Y,-[a7]
    move.w [Frame::WINDOW_NUMBER,a6],-[a7]
    CallGem SetWindowFieldAndYield
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Moves what a window shows to another row or column.
;; In: a7 = the stack, with the return address, the <DesktopWindow>, a word that isn't 0 for a row and 0 for a column,
;;   and the row or the column, which is limited here, a word
;; Uses: d0-d2, a0-a2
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
    ; D7: the place. D6: the distance. D5, D4: where to copy from. A5: the window. A4: the rectangle inside its frame.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    move.w [Frame::PLACE,a6],d7
    lea [Frame::AREA,a6],a4

    ; From 0 to the last place that fills the window.
    move.w d7,[a7]
    clr.w -[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,d7
    tst.w [Frame::IS_VERTICAL,a6]
    beq IsColumn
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
    IsColumn:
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
    bne IsNew
    clr.w d0
    bra.w Return
    IsNew:
    move.l a4,[a7]
    addq.l #6,[a7]
    move.l a4,-[a7]
    addq.l #4,[a7]
    move.l a4,-[a7]
    addq.l #2,[a7]
    move.l a4,-[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    .if TOS_VERSION < $102
    move.w [Rectangle::HEIGHT,a4],[a7]
    move.w [Rectangle::WIDTH,a4],-[a7]
    move.w [Rectangle::Y,a4],-[a7]
    move.w [a4],-[a7]
    .else
    move.l [Rectangle::WIDTH,a4],-[a7]
    move.l [a4],-[a7]
    .endif
    move.l a5,-[a7]
    CallGem PlaceFiles
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    ; What stays in sight is copied on the screen, unless a part of the window is outside of the desktop, or nothing
    ; stays.
    move.l a6,[a7]
    addi.l #Frame::VISIBLE,[a7]
    move.l a4,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::VISIBLE,[a7]
    move.l #DesktopArea,-[a7]
    CallGem IntersectRectangles
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::VISIBLE,[a7]
    move.l a4,-[a7]
    CallGem IsSameRectangle, IsSameRectangle2
    addq.l #4,a7
    tst.w d0
    beq.w DrawRest
    tst.w d6
    blt IsBack
    clr.w d0
    bra HasSign
    IsBack:
    moveq #1,d0
    HasSign:
    move.w d0,[Frame::GOES_BACK,a6]
    beq HasDistance
    move.w d6,d0
    neg.w d0
    move.w d0,d6
    HasDistance:
    cmp.w [Frame::SHOWN,a6],d6
    bge.w DrawRest
    tst.w [Frame::IS_VERTICAL,a6]
    beq IsAcross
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
    bra HasPlaces
    IsAcross:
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
    HasPlaces:
    tst.w [Frame::GOES_BACK,a6]
    beq CopyIt
    move.w d5,[Frame::SWAPPED,a6]
    move.w [Frame::TO_X,a6],d5
    move.w [Frame::SWAPPED,a6],[Frame::TO_X,a6]
    move.w d4,[Frame::SWAPPED,a6]
    move.w [Frame::TO_Y,a6],d4
    move.w [Frame::SWAPPED,a6],[Frame::TO_Y,a6]
    CopyIt:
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
    adda.l #12,a7

    ; The rest is drawn.
    tst.w [Frame::IS_VERTICAL,a6]
    beq WasAcross
    tst.w [Frame::GOES_BACK,a6]
    bne IsAbove
    move.w [Frame::HEIGHT,a6],d0
    add.w d0,[Rectangle::Y,a4]
    IsAbove:
    move.w [Frame::HEIGHT,a6],d0
    sub.w d0,[Rectangle::HEIGHT,a4]
    bra DrawRest
    WasAcross:
    tst.w [Frame::GOES_BACK,a6]
    bne IsLeft
    move.w [Frame::WIDTH,a6],d0
    add.w d0,[a4]
    IsLeft:
    move.w [Frame::WIDTH,a6],d0
    sub.w d0,[Rectangle::WIDTH,a4]
    DrawRest:
    move.w [Rectangle::HEIGHT,a4],[a7]
    .if TOS_VERSION < $102
    move.w [Rectangle::WIDTH,a4],-[a7]
    move.w [Rectangle::Y,a4],-[a7]
    .else
    move.l [Rectangle::Y,a4],-[a7]
    .endif
    move.w [a4],-[a7]
    move.w [DesktopWindow::WINDOW,a5],-[a7]
    CallGem RedrawPlace
    addq.l #8,a7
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
    CallGem FindDesktopWindow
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
    move.l a6,[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SLIDER_SIZE,[a7]
    move.w [Frame::FIELD,a6],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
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
    CallGem ScrollWindow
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
    CallGem FindDesktopWindow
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
    CallGem ScrollWindow
    addq.l #6,a7
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Sorts the files of all windows anew.
;; Uses: d0-d2, a0-a2
.proc SortWindows
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    ; D7: a window's index.
    clr.w d7
    bra TestWindow
    SortNext:
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    movea.l d0,a0
    tst.w [DesktopWindow::WINDOW,a0]
    beq StepWindow
    movea.l [DesktopWindows],a0
    move.w d7,d1
    muls #DesktopWindow::SIZE,d1
    movea.l [DesktopWindow::FOLDER,a0,d1.l],a0
    move.l [FolderRecord::FILES,a0],[a7]
    move.w #-1,-[a7]
    CallGem SortFiles
    addq.l #2,a7
    move.l d0,-[a7]
    movea.l [DesktopWindows],a0
    move.w d7,d1
    muls #DesktopWindow::SIZE,d1
    movea.l [DesktopWindow::FOLDER,a0,d1.l],a0
    move.l [a7]+,[FolderRecord::FILES,a0]
    StepWindow:
    addq.w #1,d7
    TestWindow:
    cmp.w #MOST_WINDOWS,d7
    blt SortNext
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Places the files of all windows anew, without drawing them.
;; Uses: d0-d2, a0-a2
.proc PlaceAllFiles
    .enum Frame
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
    .endenum
    link a6,#-8
    movem.l d5-d7/a5,-[a7]
    movea.l [DesktopState],a5
    ; D7: a window's index. D6: the window.
    clr.w d7
    bra TestWindow
    PlaceNext:
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    movea.l d0,a0
    move.w [DesktopWindow::WINDOW,a0],d6
    tst.w d6
    beq StepWindow
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    move.w d6,-[a7]
    CallGem GetWindowArea
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    add.l [DesktopWindows],d0
    move.l d0,-[a7]
    CallGem PlaceFiles
    adda.l #10,a7
    StepWindow:
    addq.w #1,d7
    TestWindow:
    cmp.w #MOST_WINDOWS,d7
    blt PlaceNext
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Has all windows drawn anew, from the top one down.
;; Uses: d0-d2, a0-a2
.proc RefreshAllWindows
    .enum Frame
        LOCALS = -8
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
    .endenum
    ; D7: the window's place, 4 for the top one. A5: its <DesktopWindow>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    moveq #MOST_WINDOWS,d7
    bra TestWindow
    NextWindow:
    move.w d7,[a7]
    CallGem FindWindowByOrder
    movea.l d0,a5
    tst.w [DesktopWindow::WINDOW,a5]
    beq StepWindow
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
    TestWindow:
    tst.w d7
    bne NextWindow
    ReturnGem SAVED_D7 | SAVED_A5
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
    bra HasObject
    SetObject:
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    move.w [a0],d6
    HasObject:
    bra TestParent
    RepeatTestState:
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq StepObject
    move.w d6,d0
    bra Return
    StepObject:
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
    move.l [8,a0],[Frame::NAME,a6]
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
    move.l a4,[a7]
    addi.l #DesktopData::MESSAGE_TEXT,[a7]
    clr.w -[a7]
    move.w #TEXT_RESOURCE,-[a7]
    CallGem FindResourceAndYield
    addq.l #4,a7
    move.l [DesktopData::MESSAGE_TEXT,a4],[a7]
    move.l [DesktopBuffer],-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::BYTES,[a7]
    move.l [DesktopBuffer],-[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::INFO,[a7]
    CallGem FormatText
    addq.l #8,a7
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
    bra TestLetter
    CopyLetter:
    move.b [a4]+,[a3]+
    TestLetter:
    tst.b [a4]
    beq Answer
    cmpi.b #'*',[a4]
    bne CopyLetter
    Answer:
    move.b #' ',[a3]+
    clr.b [a3]
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
