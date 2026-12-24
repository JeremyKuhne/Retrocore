; retrocore: style=strict
;; TOS: THE DESKTOP'S SETTINGS
;;
;; What the Desktop keeps in the file DESKTOP.INF: the program that starts with the system, the choices from the menus,
;; the four windows, and a record for each icon on the desktop and each kind of program or document (<InstalledItem>).
;; The file is a text. Each line starts with `#` and a letter, and then has numbers of two hexadecimal digits and names
;; that end with `@`. Tos.asm describes the system as a whole.

;; Takes a free <InstalledItem> record and puts it into the list, at its start or at its end.
;; Out: d0 = the record, or 0 when all are used
.proc TakeItemRecord
    .enum Frame
        AT_START = 8
    .endenum
    ; D7: 1 for the start and 0 for the end. A5: the record. A4: the last one in the list.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    move.w [Frame::AT_START,a6],d7
    movea.l [DesktopState],a3
    movea.l [DesktopData::FREE_INSTALLED,a3],a5
    move.l a5,d0
    beq NoRecord
    move.l [a5],[DesktopData::FREE_INSTALLED,a3]
    tst.w d7
    bne PutAtStart
    tst.l [DesktopData::FIRST_INSTALLED,a3]
    bne FindEnd
    PutAtStart:
    move.l [DesktopData::FIRST_INSTALLED,a3],[a5]
    move.l a5,[DesktopData::FIRST_INSTALLED,a3]
    bra AnswerRecord
    FindEnd:
    movea.l [DesktopData::FIRST_INSTALLED,a3],a4
    bra TestLast
    RepeatTestNext:
    movea.l [a4],a4
    TestLast:
    tst.l [a4]
    bne RepeatTestNext
    move.l a5,[a4]
    clr.l [a5]
    AnswerRecord:
    move.l a5,d0
    bra Return
    bra Return
    NoRecord:
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Takes an <InstalledItem> out of the list and makes it a free one.
.proc FreeItemRecord
    .enum Frame
        RECORD = 8
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::RECORD,a6],a5
    movea.l [DesktopState],a3
    cmpa.l [DesktopData::FIRST_INSTALLED,a3],a5
    bne FindBefore
    move.l [a5],[DesktopData::FIRST_INSTALLED,a3]
    bra PutWithFree
    FindBefore:
    movea.l [DesktopData::FIRST_INSTALLED,a3],a4
    bra TestNext
    RepeatTestNext:
    movea.l [a4],a4
    TestNext:
    move.l a4,d0
    beq TakeOut
    cmpa.l [a4],a5
    bne RepeatTestNext
    TakeOut:
    move.l a4,d0
    beq PutWithFree
    move.l [a5],[a4]
    PutWithFree:
    move.l [DesktopData::FREE_INSTALLED,a3],[a5]
    move.l a5,[DesktopData::FREE_INSTALLED,a3]
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; The value of a hexadecimal digit. The letters have to be capitals, and anything else counts as 0.
.proc ReadHexDigit
    .enum Frame
        DIGIT = 8
    .endenum
    ; D7: the digit.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.b [Frame::DIGIT + 1,a6],d7
    cmp.b #'0',d7
    blt TestLetter
    cmp.b #'9',d7
    bgt TestLetter
    move.b d7,d0
    ext.w d0
    add.w #-'0',d0
    bra Return
    TestLetter:
    cmp.b #'A',d7
    blt NoDigit
    cmp.b #'F',d7
    bgt NoDigit
    move.b d7,d0
    ext.w d0
    add.w #10 - 'A',d0
    bra Return
    NoDigit:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; The hexadecimal digit of a number from 0 to 15, or a space for another number.
.proc MakeHexDigit
    .enum Frame
        NUMBER = 8
    .endenum
    ; D7: the number.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::NUMBER,a6],d7
    tst.w d7
    blt TestLetter
    cmp.w #9,d7
    bgt TestLetter
    move.w d7,d0
    add.w #'0',d0
    bra Return
    TestLetter:
    cmp.w #10,d7
    blt NoDigit
    cmp.w #15,d7
    bgt NoDigit
    move.w d7,d0
    add.w #'A' - 10,d0
    bra Return
    NoDigit:
    moveq #' ',d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Reads two hexadecimal digits. The number $FF becomes -1.
;; Out: d0 = the place after the digits and the character that follows them
.proc ReadHexNumber
    .enum Frame
        TEXT = 8
        NUMBER = $C
    .endenum
    ; A5: the place in the text. A4: the address for the number. D7: the number.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::NUMBER,a6],a4
    clr.w d7
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a7]
    CallNear ReadHexDigit
    asl.w #4,d0
    or.w d0,d7
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a7]
    CallNear ReadHexDigit
    or.w d0,d7
    cmp.w #$FF,d7
    bne KeepIt
    moveq #-1,d7
    KeepIt:
    move.w d7,[a4]
    addq.l #1,a5
    move.l a5,d0
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Writes a number's low byte as two hexadecimal digits and a space.
;; Out: d0 = the place after them
.proc WriteHexNumber
    .enum Frame
        TEXT = 8
        NUMBER = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    move.w [Frame::NUMBER,a6],d0
    lsr.w #4,d0
    move.w d0,[a7]
    andi.w #$F,[a7]
    CallNear MakeHexDigit
    move.b d0,[a5]+
    move.w [Frame::NUMBER,a6],[a7]
    andi.w #$F,[a7]
    CallNear MakeHexDigit
    move.b d0,[a5]+
    move.b #' ',[a5]+
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Copies a name up to the `@` that ends it, without the spaces before it.
;; Out: d0 = the place after the `@`
.proc ReadName
    .enum Frame
        TEXT = 8
        NAME = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::NAME,a6],a4
    bra TestSpace
    SkipSpace:
    addq.l #1,a5
    TestSpace:
    cmpi.b #' ',[a5]
    beq SkipSpace
    bra TestEnd
    CopyLetter:
    move.b [a5]+,[a4]+
    TestEnd:
    cmpi.b #'@',[a5]
    bne CopyLetter
    clr.b [a4]
    addq.l #1,a5
    move.l a5,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; <ReadName>, with the place for the name behind another address.
;; Out: d0 = the place after the `@`
.proc ReadNameAt
    .enum Frame
        TEXT = 8
        NAME_ADDRESS = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::NAME_ADDRESS,a6],a0
    move.l [a0],[a7]
    move.l a5,-[a7]
    CallNearest ReadName
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Writes a name with its end, an `@` and a space.
;; Out: d0 = the place after them
.proc WriteName
    .enum Frame
        TEXT = 8
        NAME = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::NAME,a6],a4
    bra TestLetter
    CopyLetter:
    move.b [a4]+,[a5]+
    TestLetter:
    tst.b [a4]
    beq WriteEnd
    move.l a4,d0
    bne CopyLetter
    WriteEnd:
    move.b #'@',[a5]+
    move.b #' ',[a5]+
    move.l a5,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Reads a line of DESKTOP.INF about an icon, a program or a document, and fills in the record. The letter says what it
;; is:
;;
;; - `T`, `M` and `C`: the trash can, a drive and the cartridge, with their places on the desktop.
;; - `D`: folders.
;; - `F`: a file or a program that runs without GEM, `P` the same with parameters, and `G` a program for GEM.
;;
;; What follows is, for the icons on the desktop, the column and the row in the grid, and for all of them the numbers of
;; the icons for the program and for its documents, the drive's letter or a space, and the two names.
;; Out: d0 = the place after the second name
.proc ReadInstalledItem
    .enum Frame
        TEXT = 8
        ITEM = $C
    .endenum
    ; A5: the place in the text. A4: the record.
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::ITEM,a6],a4
    move.b [a5],d0
    ext.w d0
    bra ChooseByLetter

    ; Trash cans, drives and the cartridge.
    ReadTrash:
    move.w #ItemKind::TRASH,[InstalledItem::KIND,a4]
    move.w #ItemFlag::ON_DESKTOP | ItemFlag::IS_GEM_PROGRAM | ItemFlag::USES_GEM,[InstalledItem::FLAGS,a4]
    bra ReadNumbers
    ReadDrive:
    move.w #ItemKind::DRIVE,[InstalledItem::KIND,a4]
    move.w #ItemFlag::ON_DESKTOP | ItemFlag::IS_GEM_PROGRAM | ItemFlag::USES_GEM,[InstalledItem::FLAGS,a4]
    bra ReadNumbers
    ReadCartridge:
    move.w #ItemKind::CARTRIDGE,[InstalledItem::KIND,a4]
    move.w #ItemFlag::ON_DESKTOP | ItemFlag::IS_GEM_PROGRAM | ItemFlag::USES_GEM,[InstalledItem::FLAGS,a4]
    bra ReadNumbers

    ; Programs, files and folders. The flags of a folder are left as they were in the record.
    ReadGemProgram:
    clr.w [InstalledItem::KIND,a4]
    move.w #ItemFlag::IS_GEM_PROGRAM | ItemFlag::USES_GEM,[InstalledItem::FLAGS,a4]
    bra ReadNumbers
    ReadFile:
    clr.w [InstalledItem::KIND,a4]
    clr.w [InstalledItem::FLAGS,a4]
    bra ReadNumbers
    ReadWithParameters:
    clr.w [InstalledItem::KIND,a4]
    move.w #ItemFlag::TAKES_PARAMETERS,[InstalledItem::FLAGS,a4]
    bra ReadNumbers
    ReadFolder:
    move.w #ItemKind::FOLDER,[InstalledItem::KIND,a4]
    bra ReadNumbers
    ChooseByLetter:
    sub.w #'C',d0
    cmp.w #'T' - 'C',d0
    bhi ReadNumbers
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ItemLetterRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    ReadNumbers:
    addq.l #2,a5
    btst #2,[InstalledItem::FLAGS + 1,a4] ; <ItemFlag::ON_DESKTOP>
    beq ReadIcons
    pea [InstalledItem::X,a4]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a5
    pea [InstalledItem::Y,a4]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a5
    ReadIcons:
    pea [InstalledItem::ICON,a4]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a5
    pea [InstalledItem::DOCUMENT_ICON,a4]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a5
    cmpi.b #' ',[a5]
    bne TakeLetter
    clr.w d0
    bra KeepLetter
    TakeLetter:
    move.b [a5],d0
    ext.w d0
    KeepLetter:
    move.w d0,[InstalledItem::LETTER,a4]
    addq.l #2,a5
    pea [InstalledItem::NAME,a4]
    move.l a5,-[a7]
    CallNear ReadNameAt
    addq.l #8,a7
    movea.l d0,a5
    pea [InstalledItem::DOCUMENT,a4]
    move.l a5,-[a7]
    CallNear ReadNameAt
    addq.l #8,a7
    movea.l d0,a5
    move.l a5,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Finds the place in the grid of the desktop's icons that is nearest to a point. In the right half and in the lower
;; half of the desktop the grid is moved, so that the last icons are at the edge.
.proc PlaceInGrid
    .enum Frame
        LOCALS = -4
        REST_Y = -4
        REST_X = -2
        X = 8
        Y = $A
        GRID_X = $C
        GRID_Y = $10
    .endenum
    ; D4: the grid height. D5: the grid width. D6: the row. D7: the column.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [Frame::GRID_X,a6],a5
    movea.l [Frame::GRID_Y,a6],a4
    movea.l [DesktopState],a3
    move.w [DesktopData::GRID_WIDTH,a3],d5
    move.w [Frame::X,a6],d7
    ext.l d7
    divs d5,d7
    move.w [Frame::X,a6],d0
    ext.l d0
    divs d5,d0
    swap d0
    move.w d0,[Frame::REST_X,a6]
    move.w d5,d0
    ext.l d0
    divs #2,d0
    cmp.w [Frame::REST_X,a6],d0
    bge KeepColumn
    move.w d5,d0
    move.w d7,d1
    addq.w #1,d1
    muls d1,d0
    move.w d0,[a5]
    bra LimitColumn
    KeepColumn:
    move.w d7,d0
    muls d5,d0
    move.w d0,[a5]
    LimitColumn:
    move.w [GemScreenWidth],[a7]
    move.w d5,d0
    sub.w d0,[a7]
    move.w [a5],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[a5]
    move.w [GemScreenWidth],d0
    ext.l d0
    divs #2,d0
    cmp.w [a5],d0
    bge FindRow
    move.w [GemScreenWidth],d0
    ext.l d0
    divs d5,d0
    swap d0
    add.w d0,[a5]
    FindRow:
    move.w [DesktopData::AREA + Rectangle::Y,a3],d0
    sub.w d0,[Frame::Y,a6]
    move.w [DesktopData::GRID_HEIGHT,a3],d4
    move.w [Frame::Y,a6],d6
    ext.l d6
    divs d4,d6
    move.w [Frame::Y,a6],d0
    ext.l d0
    divs d4,d0
    swap d0
    move.w d0,[Frame::REST_Y,a6]
    move.w d4,d0
    ext.l d0
    divs #2,d0
    cmp.w [Frame::REST_Y,a6],d0
    bge KeepRow
    move.w d4,d0
    move.w d6,d1
    addq.w #1,d1
    muls d1,d0
    move.w d0,[a4]
    bra LimitRow
    KeepRow:
    move.w d6,d0
    muls d4,d0
    move.w d0,[a4]
    LimitRow:
    move.w [DesktopData::AREA + Rectangle::HEIGHT,a3],[a7]
    move.w d4,d0
    sub.w d0,[a7]
    move.w [a4],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[a4]
    move.w [DesktopData::AREA + Rectangle::HEIGHT,a3],d0
    ext.l d0
    divs #2,d0
    cmp.w [a4],d0
    bge AddTop
    move.w [DesktopData::AREA + Rectangle::HEIGHT,a3],d0
    ext.l d0
    divs d4,d0
    swap d0
    add.w d0,[a4]
    AddTop:
    move.w [DesktopData::AREA + Rectangle::Y,a3],d0
    add.w d0,[a4]
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Reads the text of DESKTOP.INF into the Desktop's records, and works out the desktop's grid and the outlines for
;; dragging. The text is the one that the AES keeps, if there is one, or else the file in the current folder, or the
;; ROM's text.
;; Out: d0 = 1
.proc ReadDesktopFile
    .enum Frame
        LOCALS = -$18
        BYTES = -$18
        PICTURES = -$16
        DOWN = -$12
        ACROSS = -$10
        SETTING = -$E
        HANDLE = -$C
        PLACE = -$A
        ITEM = -4
    .endenum
    ; A3: <DesktopData>. A4: the place in the text. A5: the window's record. D7: the window's number.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    lea [DesktopData::NAMES,a3],a0
    move.l a0,[DesktopData::NAMES_ADDRESS,a3]
    lea [DesktopData::NAMES,a3],a0
    move.l a0,[Frame::PLACE,a6]

    ; The records for icons and programs are linked, and each gets its room for the names.
    moveq #INSTALLED_COUNT - 1,d7
    bra TestCount
    RepeatSetInstalled:
    move.l a3,d0
    move.w d7,d1
    addq.w #1,d1
    muls #InstalledItem::SIZE,d1
    add.l d1,d0
    add.l #DesktopData::INSTALLED,d0
    movea.l a3,a1
    move.w d7,d2
    muls #InstalledItem::SIZE,d2
    adda.l d2,a1
    move.l d0,[DesktopData::INSTALLED,a1]
    movea.l a3,a0
    move.w d7,d1
    muls #InstalledItem::SIZE,d1
    adda.l d1,a0
    move.l [Frame::PLACE,a6],[DesktopData::INSTALLED + InstalledItem::NAME,a0]
    addi.l #INSTALLED_NAME_BYTES,[Frame::PLACE,a6]
    movea.l a3,a0
    move.w d7,d1
    muls #InstalledItem::SIZE,d1
    adda.l d1,a0
    move.l [Frame::PLACE,a6],[DesktopData::INSTALLED + InstalledItem::DOCUMENT,a0]
    addq.l #6,[Frame::PLACE,a6]
    subq.w #1,d7
    TestCount:
    tst.w d7
    bge RepeatSetInstalled
    clr.l [DesktopData::FIRST_INSTALLED,a3]
    lea [DesktopData::INSTALLED,a3],a0
    move.l a0,[DesktopData::FREE_INSTALLED,a3]
    clr.l [DesktopData::INSTALLED + 31 * InstalledItem::SIZE + InstalledItem::NEXT,a3]

    ; The AES's text starts with a `#` once there is one.
    move.w #SETTINGS_ROOM,[a7]
    pea [DesktopData::SETTINGS,a3]
    CallGem GetDesktopTextAndYield
    addq.l #4,a7
    cmpi.b #'#',[DesktopData::SETTINGS,a3]
    beq ReadLines
    CallGem ReadDrives
    tst.w d0
    beq UseBuiltIn
    move.w #2,[a7]
    move.l #DesktopFileName,-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,[Frame::HANDLE,a6]
    tst.w [Frame::HANDLE,a6]
    ble NoFile
    pea [DesktopData::SETTINGS,a3]
    move.w #SETTINGS_ROOM,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem CallFread
    addq.l #8,a7
    move.w d0,[DesktopData::SETTINGS_BYTES,a3]
    move.w [Frame::HANDLE,a6],[a7]
    CallGem CallFclose
    bra HaveFile
    NoFile:
    bra UseBuiltIn
    HaveFile:
    bra EndText
    UseBuiltIn:
    clr.w [a7]
    pea [DesktopData::SETTINGS,a3]
    move.w #SETTINGS_RESOURCE,-[a7]
    CallGem ChooseResource
    addq.l #6,a7
    move.w d0,[DesktopData::SETTINGS_BYTES,a3]
    EndText:
    movea.l a3,a0
    movea.w [DesktopData::SETTINGS_BYTES,a3],a1
    adda.l a1,a0
    clr.b [DesktopData::SETTINGS,a0]

    ; Each line, by its letter.
    ReadLines:
    clr.w d7
    lea [DesktopData::SETTINGS,a3],a4
    bra.w TestEnd
    TestStart:
    cmpi.b #'#',[a4]
    beq TakeLine
    addq.l #1,a4
    bra.w TestEnd
    TakeLine:
    addq.l #1,a4
    move.b [a4],d0
    ext.w d0
    bra.w ChooseByLetter

    ; `#Z`: the program that starts with the system.
    ReadAutoStart:
    addq.l #2,a4
    pea [DesktopData::AUTO_START,a3]
    move.l a4,-[a7]
    CallNear ReadName
    addq.l #8,a7
    movea.l d0,a4
    bra.w TestEnd

    ; An icon for the cartridge only counts when there is one, and those of the drives and the trash can when there is a
    ; drive, and for the letter C a drive C.
    ReadCartridgeLine:
    CallGem FindCartridgePrograms
    tst.w d0
    bne ReadItemLine
    bra.w TestEnd
    ReadDriveLine:
    CallGem ReadDrives
    move.w d0,d6
    beq.w TestEnd
    cmpi.b #'C',[$E,a4]
    bne ReadItemLine
    btst #2,d6
    beq.w TestEnd
    ReadItemLine:
    move.w #1,[a7]
    CallNear TakeItemRecord
    move.l d0,[Frame::ITEM,a6]
    beq NoRoom
    move.l [Frame::ITEM,a6],[a7]
    move.l a4,-[a7]
    CallNear ReadInstalledItem
    addq.l #4,a7
    movea.l d0,a4
    bra ItemIsRead
    NoRoom:
    bra.w TakePictures
    ItemIsRead:
    bra.w TestEnd

    ; `#W`: a window's scrolled place, its place on the screen and its size, in characters, and the path that it shows.
    ; A size for a wider screen is halved, and a window is at least 7 boxes wide and high.
    ReadWindowLine:
    addq.l #2,a4
    movea.l a3,a5
    move.w d7,d0
    muls #SavedWindow::SIZE,d0
    adda.l d0,a5
    adda.l #DesktopData::SAVED_WINDOWS,a5
    addq.w #1,d7
    pea [SavedWindow::COLUMN,a5]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a4
    pea [SavedWindow::ROW,a5]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a4
    move.l a5,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [a5],d0
    cmp.w [TextColumns],d0
    blt KeepX
    move.w [a5],d0
    ext.l d0
    divs #2,d0
    move.w d0,[a5]
    KeepX:
    move.w [a5],d0
    muls [LetterWidth],d0
    move.w d0,[a5]
    pea [SavedWindow::AREA + Rectangle::Y,a5]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a4
    move.w [SavedWindow::AREA + Rectangle::Y,a5],d0
    muls [LetterHeight],d0
    move.w d0,[SavedWindow::AREA + Rectangle::Y,a5]
    pea [SavedWindow::AREA + Rectangle::WIDTH,a5]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a4
    move.w [SavedWindow::AREA + Rectangle::WIDTH,a5],d0
    cmp.w [TextColumns],d0
    ble KeepWidth
    move.w [SavedWindow::AREA + Rectangle::WIDTH,a5],d0
    ext.l d0
    divs #2,d0
    move.w d0,[SavedWindow::AREA + Rectangle::WIDTH,a5]
    KeepWidth:
    move.w [SavedWindow::AREA + Rectangle::WIDTH,a5],d0
    muls [LetterWidth],d0
    move.w d0,[SavedWindow::AREA + Rectangle::WIDTH,a5]
    move.w [BoxWidth],d0
    muls #7,d0
    cmp.w [SavedWindow::AREA + Rectangle::WIDTH,a5],d0
    ble ReadHeight
    move.w [BoxWidth],d0
    muls #7,d0
    move.w d0,[SavedWindow::AREA + Rectangle::WIDTH,a5]
    ReadHeight:
    pea [SavedWindow::AREA + Rectangle::HEIGHT,a5]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a4
    move.w [SavedWindow::AREA + Rectangle::HEIGHT,a5],d0
    muls [LetterHeight],d0
    move.w d0,[SavedWindow::AREA + Rectangle::HEIGHT,a5]
    move.w [BoxHeight],d0
    muls #7,d0
    cmp.w [SavedWindow::AREA + Rectangle::HEIGHT,a5],d0
    ble ReadRest
    move.w [BoxHeight],d0
    muls #7,d0
    move.w d0,[SavedWindow::AREA + Rectangle::HEIGHT,a5]
    ReadRest:
    pea [SavedWindow::ITEM,a5]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a4
    lea [SavedWindow::PATH,a5],a0
    move.l a0,[Frame::PLACE,a6]
    bra TestPath
    CopyPath:
    movea.l [Frame::PLACE,a6],a0
    move.b [a4]+,[a0]
    addq.l #1,[Frame::PLACE,a6]
    TestPath:
    cmpi.b #'@',[a4]
    bne CopyPath
    movea.l [Frame::PLACE,a6],a0
    clr.b [a0]
    bra.w TestEnd

    ; `#E`: the choices. In the first byte, bit 7 is the view, bits 6 and 5 the order, 4 and 3 whether to ask before
    ; deleting and copying, and bit 0 whether to write over files. The second one has the blitter in its high digit.
    ReadChoices:
    addq.l #2,a4
    pea [Frame::SETTING,a6]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a4
    btst #7,[Frame::SETTING + 1,a6]
    bne ShowsText
    clr.w d0
    bra KeepView
    ShowsText:
    moveq #1,d0
    KeepView:
    move.w d0,[DesktopData::SAVED_VIEW,a3]
    move.w [Frame::SETTING,a6],d0
    and.w #$60,d0
    asr.w #5,d0
    move.w d0,[DesktopData::SAVED_SORT,a3]
    btst #4,[Frame::SETTING + 1,a6]
    bne AsksToDelete
    clr.w d0
    bra KeepAskToDelete
    AsksToDelete:
    moveq #1,d0
    KeepAskToDelete:
    move.w d0,[DesktopData::SAVED_ASKS_TO_DELETE,a3]
    btst #3,[Frame::SETTING + 1,a6]
    bne AsksToCopy
    clr.w d0
    bra KeepAskToCopy
    AsksToCopy:
    moveq #1,d0
    KeepAskToCopy:
    move.w d0,[DesktopData::SAVED_ASKS_TO_COPY,a3]
    move.w [Frame::SETTING,a6],d0
    and.w #1,d0
    move.w d0,[DesktopData::SAVED_OVERWRITES,a3]
    pea [Frame::SETTING,a6]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #8,a7
    movea.l d0,a4
    move.w [Frame::SETTING,a6],d0
    and.w #$F0,d0
    asr.w #4,d0
    move.w d0,[DesktopData::SAVED_BLITTER,a3]
    .if TOS_VERSION >= $162
    move.w [NextResolution],[DesktopData::SAVED_RESOLUTION,a3]
    .else
    move.w [NextResolution],d0
    subq.w #1,d0
    move.w d0,[DesktopData::SAVED_RESOLUTION,a3]
    .endif
    bra TestEnd
    ChooseByLetter:
    sub.w #'C',d0
    cmp.w #'Z' - 'C',d0
    bhi TestEnd
    asl.w #2,d0
    movea.w d0,a0
    adda.l #SettingsRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    TestEnd:
    tst.b [a4]
    bne.w TestStart

    ; Two copies of the icons' descriptions. The resource has five, but six are copied: the sixth is what follows them.
    TakePictures:
    move.w #6 * IconDetails::SIZE,[Frame::BYTES,a6]
    pea [Frame::PICTURES,a6]
    clr.w -[a7]
    move.w #3,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    move.w [Frame::BYTES,a6],[a7]
    move.l [Frame::PICTURES,a6],-[a7]
    pea [DesktopData::PICTURES,a3]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w [Frame::BYTES,a6],[a7]
    move.l [Frame::PICTURES,a6],-[a7]
    pea [DesktopData::FILE_PICTURES,a3]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w #5,[DesktopData::PICTURES + IconDetails::LETTER_X,a3]
    move.w #14,[DesktopData::PICTURES + IconDetails::LETTER_Y,a3]
    move.w #5,[DesktopData::FILE_PICTURES + IconDetails::LETTER_X,a3]
    move.w #14,[DesktopData::FILE_PICTURES + IconDetails::LETTER_Y,a3]

    ; An icon is as wide as its name and what is on both sides of it, and as high as its picture and its name.
    move.w [DesktopData::PICTURES + IconDetails::LABEL_AREA,a3],d0
    asl.w #1,d0
    add.w [DesktopData::PICTURES + IconDetails::LABEL_AREA + Rectangle::WIDTH,a3],d0
    move.w d0,[DesktopData::ICON_WIDTH,a3]
    move.w [DesktopData::PICTURES + IconDetails::AREA + Rectangle::HEIGHT,a3],d0
    add.w [DesktopData::PICTURES + IconDetails::LABEL_AREA + Rectangle::HEIGHT,a3],d0
    addq.w #2,d0
    move.w d0,[DesktopData::ICON_HEIGHT,a3]

    ; The grid: how many icons fit across, with what is left over divided among them.
    cmpi.w #WIDE_LINES,[GemScreenHeight]
    bgt WideGap
    clr.w d0
    bra KeepGap
    WideGap:
    moveq #GRID_GAP,d0
    KeepGap:
    move.w d0,[DesktopData::GRID_WIDTH,a3]
    move.w [DesktopData::ICON_WIDTH,a3],d0
    add.w d0,[DesktopData::GRID_WIDTH,a3]
    move.w [GemScreenWidth],d0
    ext.l d0
    divs [DesktopData::GRID_WIDTH,a3],d0
    move.w d0,[Frame::ACROSS,a6]
    move.w [GemScreenWidth],d0
    ext.l d0
    divs [DesktopData::GRID_WIDTH,a3],d0
    swap d0
    ext.l d0
    divs [Frame::ACROSS,a6],d0
    add.w d0,[DesktopData::GRID_WIDTH,a3]
    move.w [DesktopData::ICON_HEIGHT,a3],d0
    addq.w #2,d0
    move.w d0,[DesktopData::GRID_HEIGHT,a3]
    move.w [GemScreenHeight],d0
    sub.w [BoxHeight],d0
    ext.l d0
    divs [DesktopData::GRID_HEIGHT,a3],d0
    move.w d0,[Frame::DOWN,a6]
    move.w [GemScreenHeight],d0
    sub.w [BoxHeight],d0
    ext.l d0
    divs [DesktopData::GRID_HEIGHT,a3],d0
    swap d0
    ext.l d0
    divs [Frame::DOWN,a6],d0
    add.w d0,[DesktopData::GRID_HEIGHT,a3]

    ; The icons' places are numbers of columns and rows so far, and become pixels.
    move.l [DesktopData::FIRST_INSTALLED,a3],[Frame::ITEM,a6]
    bra TestItem
    PlaceItem:
    move.l [Frame::ITEM,a6],[a7]
    addi.l #InstalledItem::Y,[a7]
    move.l [Frame::ITEM,a6],-[a7]
    addi.l #InstalledItem::X,[a7]
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::Y,a0],d0
    muls [DesktopData::GRID_HEIGHT,a3],d0
    move.w d0,-[a7]
    move.w [DesktopData::AREA + Rectangle::Y,a3],d0
    add.w d0,[a7]
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::X,a0],d0
    muls [DesktopData::GRID_WIDTH,a3],d0
    move.w d0,-[a7]
    CallNear PlaceInGrid
    addq.l #8,a7
    movea.l [Frame::ITEM,a6],a0
    move.l [a0],[Frame::ITEM,a6]
    TestItem:
    tst.l [Frame::ITEM,a6]
    bne PlaceItem

    ; The outline of an icon is that of its picture on top of its name.
    move.w #9,[DesktopData::ICON_OUTLINE_POINTS,a3]
    move.w #5,[DesktopData::TEXT_OUTLINE_POINTS,a3]
    pea [DesktopData::ICON_OUTLINE,a3]
    clr.w -[a7]
    move.w #ICON_OUTLINE_POINTS * 2,-[a7]
    CallGem FillMemory
    addq.l #8,a7
    move.w [SmallLetterWidth],d0
    asl.w #2,d0
    move.w d0,[DesktopData::ICON_OUTLINE,a3]
    move.w [DesktopData::ICON_OUTLINE,a3],[DesktopData::ICON_OUTLINE + 4,a3]
    move.w [DesktopData::ICON_HEIGHT,a3],d0
    sub.w [SmallLetterWidth],d0
    subq.w #2,d0
    move.w d0,[DesktopData::ICON_OUTLINE + 6,a3]
    move.w [DesktopData::ICON_OUTLINE + 6,a3],[DesktopData::ICON_OUTLINE + $A,a3]
    move.w [DesktopData::ICON_HEIGHT,a3],[DesktopData::ICON_OUTLINE + $E,a3]
    move.w [DesktopData::ICON_WIDTH,a3],[DesktopData::ICON_OUTLINE + $10,a3]
    move.w [DesktopData::ICON_HEIGHT,a3],[DesktopData::ICON_OUTLINE + $12,a3]
    move.w [DesktopData::ICON_WIDTH,a3],[DesktopData::ICON_OUTLINE + $14,a3]
    move.w [DesktopData::ICON_HEIGHT,a3],d0
    sub.w [SmallLetterWidth],d0
    subq.w #2,d0
    move.w d0,[DesktopData::ICON_OUTLINE + $16,a3]
    move.w [SmallLetterWidth],d0
    asl.w #3,d0
    move.w d0,[DesktopData::ICON_OUTLINE + $18,a3]
    move.w [DesktopData::ICON_OUTLINE + $16,a3],[DesktopData::ICON_OUTLINE + $1A,a3]
    move.w [SmallLetterWidth],d0
    asl.w #3,d0
    move.w d0,[DesktopData::ICON_OUTLINE + $1C,a3]
    move.w [DesktopData::ICON_OUTLINE,a3],[DesktopData::ICON_OUTLINE + $20,a3]

    ; The outline of a line of text is a box of 12 characters.
    pea [DesktopData::TEXT_OUTLINE,a3]
    clr.w -[a7]
    move.w #10,-[a7]
    CallGem FillMemory
    addq.l #8,a7
    move.w [LetterWidth],d0
    muls #12,d0
    move.w d0,[DesktopData::TEXT_OUTLINE + 4,a3]
    move.w [DesktopData::TEXT_OUTLINE + 4,a3],[DesktopData::TEXT_OUTLINE + 8,a3]
    move.w [LetterHeight],[DesktopData::TEXT_OUTLINE + $A,a3]
    move.w [LetterHeight],[DesktopData::TEXT_OUTLINE + $E,a3]
    moveq #1,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Has GEM start again in another resolution once the Desktop ends, if it isn't the current one.
;; Out: d0 = 1 when the resolution changes, and otherwise 0
.proc SetNextResolution
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        RESOLUTION = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::RESOLUTION,a6],d0
    cmp.w [NextResolution],d0
    bne ChangeIt
    clr.w d0
    bra Return
    ChangeIt:
    move.w [Frame::RESOLUTION,a6],[NextResolution]
    move.w #1,[ChangesResolution]
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Turns the list of the <InstalledItem> records around. <ReadDesktopFile> puts each at the start, so that the last line
;; of the file is the first record.
.proc ReverseItems
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    movea.l [DesktopData::FIRST_INSTALLED,a3],a5
    clr.l [DesktopData::FIRST_INSTALLED,a3]
    bra TestItem
    MoveItem:
    movea.l [a5],a4
    move.l [DesktopData::FIRST_INSTALLED,a3],[a5]
    move.l a5,[DesktopData::FIRST_INSTALLED,a3]
    movea.l a4,a5
    TestItem:
    move.l a5,d0
    bne MoveItem
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Makes the text of DESKTOP.INF from the Desktop's records, and gives it to the AES to keep. When its argument isn't 0,
;; it also writes it to the root of the drive C, or without one of the drive A.
;;
;; When the disk is full, an alert says so and the file is deleted. Of the first <OTHERS_BYTES>, the AES has the latest
;; text.
.proc WriteDesktopFile
    .enum Frame
        LOCALS = -$26
        FILE_NAME = -$26
        WRITTEN = -$12
        ITEM = -$C
        PATH = -8
        SETTING = -2
        TO_DISK = 8
    .endenum
    ; D6: the handle. D7: the window.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [DesktopState],a3
    lea [DesktopData::SETTINGS + OTHERS_BYTES,a3],a5
    move.l a5,[a7]
    clr.w -[a7]
    move.w #SETTINGS_ROOM - OTHERS_BYTES,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    tst.b [DesktopData::AUTO_START,a3]
    beq WriteChoices
    move.b #'#',[a5]+
    move.b #'Z',[a5]+
    move.b #' ',[a5]+
    pea [DesktopData::AUTO_START,a3]
    move.l a5,-[a7]
    CallNear WriteName
    addq.l #8,a7
    movea.l d0,a5
    move.b #RETURN,[a5]+
    move.b #LINE_FEED,[a5]+

    ; The line `#E` with the choices, as <ReadDesktopFile> has them.
    WriteChoices:
    move.b #'#',[a5]+
    move.b #'E',[a5]+
    move.b #' ',[a5]+
    clr.w [Frame::SETTING,a6]
    move.w [DesktopData::SAVED_OVERWRITES,a3],d0
    or.w d0,[Frame::SETTING,a6]
    tst.w [DesktopData::SAVED_VIEW,a3]
    beq ShowsIcons
    move.w #$80,d0
    bra AddView
    ShowsIcons:
    clr.w d0
    AddView:
    or.w d0,[Frame::SETTING,a6]
    move.w [DesktopData::SAVED_SORT,a3],d0
    asl.w #5,d0
    and.w #$60,d0
    or.w d0,[Frame::SETTING,a6]
    tst.w [DesktopData::SAVED_ASKS_TO_DELETE,a3]
    beq DeletesUnasked
    moveq #$10,d0
    bra AddAskToDelete
    DeletesUnasked:
    clr.w d0
    AddAskToDelete:
    or.w d0,[Frame::SETTING,a6]
    tst.w [DesktopData::SAVED_ASKS_TO_COPY,a3]
    beq CopiesUnasked
    moveq #8,d0
    bra AddAskToCopy
    CopiesUnasked:
    clr.w d0
    AddAskToCopy:
    or.w d0,[Frame::SETTING,a6]
    move.w [Frame::SETTING,a6],[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    clr.w [Frame::SETTING,a6]
    move.w [DesktopData::SAVED_RESOLUTION,a3],d0
    or.w d0,[Frame::SETTING,a6]
    move.w [DesktopData::SAVED_BLITTER,a3],d0
    asl.w #4,d0
    or.w d0,[Frame::SETTING,a6]
    move.w [Frame::SETTING,a6],[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.b #$D,[a5]+
    move.b #$A,[a5]+

    ; The lines `#W` with the windows.
    clr.w d7
    bra.w TestWindow
    WriteWindow:
    move.b #'#',[a5]+
    move.b #'W',[a5]+
    move.b #' ',[a5]+
    movea.l a3,a4
    move.w d7,d0
    muls #SavedWindow::SIZE,d0
    adda.l d0,a4
    adda.l #DesktopData::SAVED_WINDOWS,a4
    move.w [SavedWindow::COLUMN,a4],[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.w [SavedWindow::ROW,a4],[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.w [a4],d0
    ext.l d0
    divs [LetterWidth],d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.w [SavedWindow::AREA + Rectangle::Y,a4],d0
    ext.l d0
    divs [LetterHeight],d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.w [SavedWindow::AREA + Rectangle::WIDTH,a4],d0
    ext.l d0
    divs [LetterWidth],d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.w [SavedWindow::AREA + Rectangle::HEIGHT,a4],d0
    ext.l d0
    divs [LetterHeight],d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.w [SavedWindow::ITEM,a4],[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    lea [SavedWindow::PATH,a4],a0
    move.l a0,[Frame::PATH,a6]
    bra TestPath
    CopyPath:
    movea.l [Frame::PATH,a6],a0
    move.b [a0],[a5]+
    addq.l #1,[Frame::PATH,a6]
    TestPath:
    movea.l [Frame::PATH,a6],a0
    tst.b [a0]
    bne CopyPath
    move.b #'@',[a5]+
    move.b #$D,[a5]+
    move.b #$A,[a5]+
    addq.w #1,d7
    TestWindow:
    cmp.w #WINDOW_COUNT,d7
    blt.w WriteWindow

    ; The items, in the order in which they were read.
    CallNear ReverseItems
    move.l [DesktopData::FIRST_INSTALLED,a3],[Frame::ITEM,a6]
    bra.w TestItem
    WriteItem:
    move.l a5,d0
    move.l a3,d1
    add.l #DesktopData::SETTINGS,d1
    sub.l d1,d0
    cmp.l #ITEMS_ROOM,d0
    bge.w EndText
    move.b #'#',[a5]+
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::KIND,a0],d0
    bra ChooseByKind
    WriteTrash:
    move.b #'T',[a5]+
    bra WriteNumbers
    WriteDrive:
    move.b #'M',[a5]+
    bra WriteNumbers
    WriteCartridge:
    move.b #'C',[a5]+
    bra WriteNumbers
    WriteProgram:
    movea.l [Frame::ITEM,a6],a0
    btst #0,[InstalledItem::FLAGS + 1,a0] ; <ItemFlag::USES_GEM>
    beq TestParameters
    movea.l [Frame::ITEM,a6],a0
    btst #1,[InstalledItem::FLAGS + 1,a0] ; <ItemFlag::IS_GEM_PROGRAM>
    beq TestParameters
    move.b #'G',[a5]+
    bra LetterIsWritten
    TestParameters:
    movea.l [Frame::ITEM,a6],a0
    btst #3,[InstalledItem::FLAGS + 1,a0] ; <ItemFlag::TAKES_PARAMETERS>
    beq WriteFile
    moveq #$50,d0
    bra WriteLetter
    WriteFile:
    moveq #$46,d0
    WriteLetter:
    move.b d0,[a5]+
    LetterIsWritten:
    bra WriteNumbers
    WriteFolder:
    move.b #'D',[a5]+
    bra WriteNumbers
    ChooseByKind:
    cmp.w #ItemKind::CARTRIDGE,d0
    bhi WriteNumbers
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ItemKindRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    WriteNumbers:
    move.b #' ',[a5]+
    movea.l [Frame::ITEM,a6],a0
    btst #2,[InstalledItem::FLAGS + 1,a0] ; <ItemFlag::ON_DESKTOP>
    beq WriteIcons
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::X,a0],d0
    ext.l d0
    divs [DesktopData::GRID_WIDTH,a3],d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::Y,a0],d0
    sub.w [DesktopData::AREA + Rectangle::Y,a3],d0
    ext.l d0
    divs [DesktopData::GRID_HEIGHT,a3],d0
    move.w d0,[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    WriteIcons:
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::ICON,a0],[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::DOCUMENT_ICON,a0],[a7]
    move.l a5,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a5
    movea.l [Frame::ITEM,a6],a0
    tst.w [InstalledItem::LETTER,a0]
    bne TakeLetter
    moveq #$20,d0
    bra WriteDriveLetter
    TakeLetter:
    movea.l [Frame::ITEM,a6],a0
    move.w [InstalledItem::LETTER,a0],d0
    WriteDriveLetter:
    move.b d0,[a5]+
    move.b #' ',[a5]+
    movea.l [Frame::ITEM,a6],a0
    move.l [InstalledItem::NAME,a0],[a7]
    move.l a5,-[a7]
    CallNear WriteName
    addq.l #4,a7
    movea.l d0,a5
    movea.l [Frame::ITEM,a6],a0
    move.l [InstalledItem::DOCUMENT,a0],[a7]
    move.l a5,-[a7]
    CallNear WriteName
    addq.l #4,a7
    movea.l d0,a5
    move.b #$D,[a5]+
    move.b #$A,[a5]+
    movea.l [Frame::ITEM,a6],a0
    move.l [a0],[Frame::ITEM,a6]
    TestItem:
    tst.l [Frame::ITEM,a6]
    bne.w WriteItem
    EndText:
    move.b #END_OF_TEXT,[a5]+
    clr.b [a5]+
    CallNear ReverseItems
    move.l a5,d0
    move.l a3,d1
    add.l #DesktopData::SETTINGS,d1
    sub.l d1,d0
    move.w d0,[DesktopData::SETTINGS_BYTES,a3]

    ; The AES's first bytes, and then all of it to the AES.
    move.w #OTHERS_BYTES,[a7]
    pea [DesktopData::SETTINGS,a3]
    CallGem GetDesktopTextAndYield
    addq.l #4,a7
    move.w #SETTINGS_ROOM,[a7]
    pea [DesktopData::SETTINGS,a3]
    CallGem PutDesktopTextAndYield
    addq.l #4,a7
    tst.w [Frame::TO_DISK,a6]
    beq.w Return

    ; The file, without the 0 at the end.
    subq.w #1,[DesktopData::SETTINGS_BYTES,a3]
    CallGem ReadDrives
    and.w #DRIVE_C_BIT,d0
    beq UseDriveA
    moveq #$43,d0
    bra MakePath
    UseDriveA:
    moveq #$41,d0
    MakePath:
    move.b d0,[Frame::FILE_NAME,a6]
    move.b #':',[Frame::FILE_NAME + 1,a6]
    move.b #BACKSLASH,[Frame::FILE_NAME + 2,a6]
    pea [Frame::FILE_NAME + 3,a6]
    move.l #DesktopFileName,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    clr.w [a7]
    pea [Frame::FILE_NAME,a6]
    CallGem CallFcreate
    addq.l #4,a7
    move.w d0,d6
    tst.w d6
    bgt WriteTheFile
    CallGem CheckGemdosAnswer
    bra Return
    WriteTheFile:
    pea [DesktopData::SETTINGS,a3]
    move.w [DesktopData::SETTINGS_BYTES,a3],-[a7]
    move.w d6,-[a7]
    CallGem CallFwrite
    addq.l #8,a7
    move.w d0,[Frame::WRITTEN,a6]
    move.w d6,[a7]
    CallGem CallFclose
    move.w [DesktopData::SETTINGS_BYTES,a3],d0
    cmp.w [Frame::WRITTEN,a6],d0
    ble ShowTheChange
    clr.l [a7]
    move.l #1 << 16 | DesktopText::DISK_FULL,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::FILE_NAME,[a7]
    CallGem CallFdelete
    ShowTheChange:
    clr.w [a7]
    pea [Frame::FILE_NAME,a6]
    CallGem RefreshPath
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.if TOS_VERSION < $200
;; Makes the drive C the current one, or without it the drive A.
.proc SetStartDrive
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    CallGem ReadDrives
    and.w #DRIVE_C_BIT,d0
    asr.w #1,d0
    move.w d0,[a7]
    CallGem CallDsetdrv
    ReturnGem 0
.endproc
.endif

;; Makes the objects of the desktop: its background, and an icon for each <InstalledItem> that has a place there.
.proc PlaceDesktopIcons
    .enum Frame
        LOCALS = -$A
        RESOLUTION = -8
        DRIVE_BIT = -6
        NO_DRIVES = -4
        DRIVES = -2
    .endenum
    ; D7: the object's number. A5: the record. A4: <DesktopData>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [DesktopState],a4
    move.w [GemScreenHeight],[a7]
    move.w [GemScreenWidth],-[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    CallGem StartItems
    addq.l #8,a7

    ; The background: a pattern on the monochrome screen, and also for the answer 4, which the ST doesn't have, and
    ; green on the others.
    move.w #GET_RESOLUTION_CALL,[a7]
    CallGem AskXbios
    move.w d0,[Frame::RESOLUTION,a6]
    cmpi.w #2,[Frame::RESOLUTION,a6]
    beq UsePattern
    cmpi.w #4,[Frame::RESOLUTION,a6]
    bne UseGreen
    UsePattern:
    move.l #WHITE_DESKTOP,d0
    bra KeepColors
    UseGreen:
    move.l #GREEN_DESKTOP,d0
    KeepColors:
    move.l d0,[DesktopData::ITEMS + ScreenObject::SIZE + ScreenObject::DETAILS,a4]
    clr.w d0
    move.w d0,[Frame::NO_DRIVES,a6]
    move.w d0,[Frame::DRIVES,a6]
    movea.l [DesktopData::FIRST_INSTALLED,a4],a5
    bra.w TestItem
    PlaceItem:
    btst #2,[InstalledItem::FLAGS + 1,a5] ; <ItemFlag::ON_DESKTOP>
    beq.w GoOn
    move.l [DesktopData::ICON_WIDTH,a4],-[a7]
    move.l [InstalledItem::X,a5],-[a7]
    move.w #1,-[a7]
    CallGem TakeItem
    adda.w #10,a7
    move.w d0,d7
    tst.w d7
    beq.w KeepDrives

    ; A drive's bit, 15 for the drive A.
    cmpi.w #ItemKind::DRIVE,[InstalledItem::KIND,a5]
    bne DescribeObject
    move.w #$8000,d0
    move.w [InstalledItem::LETTER,a5],d1
    add.w #-'A',d1
    lsr.w d1,d0
    move.w d0,[Frame::DRIVE_BIT,a6]
    move.w [Frame::DRIVE_BIT,a6],d0
    or.w d0,[Frame::DRIVES,a6]
    DescribeObject:
    move.w d7,[InstalledItem::ITEM,a5]
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [DesktopData::ITEMS + ScreenObject::STATE,a0]
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [DesktopData::ITEMS + ScreenObject::FLAGS,a0]
    movea.l a4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectKind::ICON,[DesktopData::ITEMS + ScreenObject::KIND,a0]
    movea.l a4,a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [InstalledItem::ICON,a5],[DesktopData::ICON_NUMBERS,a0]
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
    move.w [InstalledItem::ICON,a5],d1
    muls #IconDetails::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::FILE_PICTURES,[a7]
    move.w #34,-[a7]
    CallGem CopyCountedBytes
    addq.l #6,a7

    ; The picture goes into the middle of the icon's width.
    move.w [DesktopData::ICON_WIDTH,a4],d0
    movea.l a4,a1
    move.w d7,d2
    muls #IconDetails::SIZE,d2
    adda.l d2,a1
    move.w [DesktopData::ICONS + IconDetails::AREA + Rectangle::WIDTH,a1],d1
    sub.w d1,d0
    ext.l d0
    divs #2,d0
    movea.l a4,a1
    move.w d7,d2
    muls #IconDetails::SIZE,d2
    adda.l d2,a1
    move.w d0,[DesktopData::ICONS + IconDetails::AREA,a1]
    movea.l a4,a0
    move.w d7,d1
    muls #IconDetails::SIZE,d1
    adda.l d1,a0
    move.l [InstalledItem::NAME,a5],[DesktopData::ICONS + IconDetails::LABEL,a0]
    move.w [InstalledItem::LETTER,a5],d0
    and.w #$FF,d0
    movea.l a4,a1
    move.w d7,d2
    muls #IconDetails::SIZE,d2
    adda.l d2,a1
    or.w d0,[DesktopData::ICONS + IconDetails::LETTER,a1]
    GoOn:
    movea.l [a5],a5
    TestItem:
    move.l a5,d0
    bne.w PlaceItem
    KeepDrives:
    move.w [Frame::NO_DRIVES,a6],[a7]
    move.w [Frame::DRIVES,a6],-[a7]
    CallGem KeepDriveBits
    addq.l #2,a7
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the <InstalledItem> record of an object on the desktop or of a file. A file belongs to the first record of its
;; kind without a place on the desktop whose <InstalledItem::DOCUMENT> its name fits, or whose <InstalledItem::NAME> it
;; fits or is, with the path or without it.
;; Out: d0 = the record, or 0 when there is none; the word at the last argument's address = 0 for a document and 1 for a
;;   program, only for files
.proc FindInstalledItem
    .enum Frame
        BY_OBJECT = 8
        KIND = $A
        OBJECT = $C
        NAME = $E
        IS_PROGRAM = $12
    .endenum
    ; A5: the file's path. A3: the name in it. A4: the record.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    movea.l a5,a3
    move.l a3,d0
    beq StartList
    FindEnd:
    tst.b [a3]+
    bne FindEnd
    bra TestSlash
    StepBack:
    subq.l #1,a3
    TestSlash:
    cmpa.l a5,a3
    bcs TakeName
    cmpi.b #BACKSLASH,[a3]
    bne StepBack
    TakeName:
    addq.l #1,a3
    StartList:
    movea.l [DesktopState],a0
    movea.l [DesktopData::FIRST_INSTALLED,a0],a4
    bra.w TestEnd
    TestItem:
    tst.w [Frame::BY_OBJECT,a6]
    beq TestKind
    move.w [InstalledItem::ITEM,a4],d0
    cmp.w [Frame::OBJECT,a6],d0
    bne NotThisObject
    move.l a4,d0
    bra.w Return
    NotThisObject:
    bra.w GoOn
    TestKind:
    move.w [InstalledItem::KIND,a4],d0
    cmp.w [Frame::KIND,a6],d0
    BranchOver bne, GoOn
    btst #2,[InstalledItem::FLAGS + 1,a4] ; <ItemFlag::ON_DESKTOP>
    bne GoOn
    move.l a3,[a7]
    move.l [InstalledItem::DOCUMENT,a4],-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq TestProgram
    movea.l [Frame::IS_PROGRAM,a6],a0
    clr.w [a0]
    move.l a4,d0
    bra Return
    TestProgram:
    movea.l [InstalledItem::NAME,a4],a0
    cmpi.b #'*',[a0]
    bne TestPath
    move.l a3,[a7]
    move.l [InstalledItem::NAME,a4],-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    move.w d0,d7
    bra TestFit
    TestPath:
    move.l a5,[a7]
    move.l [InstalledItem::NAME,a4],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    move.w d0,d7
    tst.w d7
    bne TestFit
    move.l a3,[a7]
    move.l [InstalledItem::NAME,a4],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    move.w d0,d7
    TestFit:
    tst.w d7
    beq GoOn
    movea.l [Frame::IS_PROGRAM,a6],a0
    move.w #1,[a0]
    move.l a4,d0
    bra Return
    GoOn:
    movea.l [a4],a4
    TestEnd:
    move.l a4,d0
    bne.w TestItem
    clr.l d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
