; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE SETTINGS OF THE DESKTOP
;;
;; The settings are lines of text, from the file NEWDESK.INF, or DESKTOP.INF, or the ROM. They are read and written
;; here. Tos.asm describes the system as a whole.

;; Makes the path of the Desktop's settings file: on drive C when there is one, or on drive A.
;; In: a7 = the stack, with the return address, the address for the path
.proc MakeSettingsPath
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-4
    move.l [Frame::PATH,a6],[a7]
    move.l #SettingsFile,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; The drive's letter.
    move.l [Frame::PATH,a6],-[a7]
    CallGem ReadDrives
    and.w #DRIVE_C_BIT,d0
    beq UseFloppy
    moveq #'C',d0
    bra PutDrive
    UseFloppy:
    moveq #'A',d0
    PutDrive:
    movea.l [a7]+,a0
    move.b d0,[a0]
    ReturnGem 0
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

;; Copies a name up to the `@` that ends it, without the spaces before it.
;; Out: d0 = the place after the `@`, or after the 0 when the text ends before one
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
    beq Answer
    tst.b [a5]
    bne CopyLetter
    Answer:
    clr.b [a4]
    addq.l #1,a5
    move.l a5,d0
    ReturnGem SAVED_A4 | SAVED_A5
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
    clr.w d0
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

;; Reads a line of the settings that puts an icon on the desktop.
;; In: a7 = the stack, with the return address, the address of the line, from its letter on
;; Out: d0 = the address behind it, or that behind its letter when the line is passed over
.proc ReadIconSetting
    .enum Frame
        LOCALS = -$1A
        UNUSED_NAME = -$1A
        LETTER = -$C
        SHAPE = -$A
        ROW = -8
        COLUMN = -6
        TREE = -4
        LINE = 8
    .endenum
    ; D7: the icon's kind. D6: the icon. A5: the place in the line. A4: the address of the <IconDetails>.
    link a6,#Frame::LOCALS

    ; Which icon is it?
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::LINE,a6],a5
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[Frame::LETTER,a6]
    move.w [Frame::LETTER,a6],d0
    bra TestIconLetters

    ; The cartridge, when there is one.
    LetterC:
    CallGem FindCartridgePrograms
    tst.w d0
    bne HasPrograms
    move.l a5,d0
    bra.w Return
    HasPrograms:
    moveq #DesktopKind::DRIVE,d7
    bra TakeIcon

    ; A drive. Without drive C, the line about it is passed over.
    LetterM:
    CallGem ReadDrives
    move.w d0,[Frame::COLUMN,a6]
    bne TestDriveC
    move.l a5,d0
    bra.w Return
    TestDriveC:
    cmpi.b #'C',[$D,a5]
    bne HasDrive
    btst #2,[Frame::COLUMN + 1,a6]
    bne HasDrive
    move.l a5,d0
    bra.w Return
    HasDrive:
    moveq #DesktopKind::DRIVE,d7
    bra TakeIcon
    LetterT:
    moveq #DesktopKind::TRASH,d7
    bra TakeIcon
    LetterX:
    moveq #DesktopKind::FILE,d7
    bra TakeIcon
    LetterV:
    moveq #DesktopKind::FOLDER,d7
    bra TakeIcon
    LetterO:
    moveq #DesktopKind::PRINTER,d7
    bra TakeIcon
    Other:
    move.l a5,d0
    bra.w Return
    bra TakeIcon
    TestIconLetters:
    ext.l d0
    movea.l #IconLetters,a0
    moveq #6,d1
    TestLetter:
    cmp.l [a0]+,d0
    dbeq d1,TestLetter
    movea.l [$18,a0],a0
    jmp [a0]

    ; Take a free icon.
    TakeIcon:
    CallGem TakeFreeIcon
    move.w d0,d6
    cmp.w #-1,d6
    bne PutIcon
    move.l a5,d0
    bra.w Return

    ; Its place on the desktop.
    PutIcon:
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.w d7,[a0]
    move.l [DesktopTreeAddress],[Frame::TREE,a6]
    addq.l #1,a5
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,[a7]
    addi.l #ScreenObject::Y,[a7]
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    move.w [Frame::ROW,a6],-[a7]
    move.w [Frame::COLUMN,a6],-[a7]
    CallNear PlaceInCell
    addq.l #8,a7

    ; Its shape, and the icon for that.
    move.l a6,[a7]
    addi.l #Frame::SHAPE,[a7]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    move.w [Frame::SHAPE,a6],[DesktopIcon::SHAPE,a0]
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [DesktopTreeAddress],d0
    movea.l d0,a0
    movea.l [ScreenObject::DETAILS,a0],a4
    move.l a4,[a7]
    move.w [Frame::SHAPE,a6],-[a7]
    CallGem GetIconShape
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem CopyIconShape
    addq.l #4,a7

    ; The number after the shape isn't used. Then comes the drive's letter, or a space.
    addq.l #3,a5
    cmpi.b #' ',[a5]
    bne HasLetter
    clr.w d0
    bra PutLetter
    HasLetter:
    move.b [a5],d0
    ext.w d0

    ; Files and folders have a path.
    PutLetter:
    move.b d0,[IconDetails::LETTER + 1,a4]
    addq.l #2,a5
    cmpi.w #'X',[Frame::LETTER,a6]
    beq ReadPath
    cmpi.w #'V',[Frame::LETTER,a6]
    bne.w ReadLabel
    ReadPath:
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    move.l d0,[a7]
    addi.l #DesktopIcon::PATH,[a7]
    move.l a5,-[a7]
    CallGem KeepPath
    addq.l #4,a7

    ; Without a name of its own, the icon takes that of the file or folder.
    movea.l d0,a5
    move.l [IconDetails::LABEL,a4],[a7]
    move.l a5,-[a7]
    CallNear ReadName
    addq.l #4,a7
    movea.l d0,a5
    movea.l [IconDetails::LABEL,a4],a0
    tst.b [a0]
    bne NameDone
    cmpi.w #'X',[Frame::LETTER,a6]
    bne NameFolder
    move.l [IconDetails::LABEL,a4],[a7]
    movea.l [DesktopIcons],a0
    move.w d6,d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],-[a7]
    CallGem CopyItemName
    addq.l #4,a7
    bra NameDone
    NameFolder:
    move.l [IconDetails::LABEL,a4],[a7]
    movea.l [DesktopIcons],a0
    move.w d6,d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],-[a7]
    CallGem CopyFolderName
    addq.l #4,a7
    NameDone:
    bra Finish
    ReadLabel:
    move.l [IconDetails::LABEL,a4],[a7]
    move.l a5,-[a7]
    CallNear ReadName
    addq.l #4,a7
    movea.l d0,a5
    move.l a6,[a7]
    addi.l #Frame::UNUSED_NAME,[a7]
    move.l a5,-[a7]
    CallNear ReadName
    addq.l #4,a7
    movea.l d0,a5
    Finish:
    move.l a5,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Reads a line of the settings about an installed program, or about an icon for some files.
;; In: a7 = the stack, with the return address, the address behind the line's letter and the space after it
;; Out: d0 = the address behind the line, or behind its letter when the line is passed over
.proc ReadProgramSetting
    .enum Frame
        LINE = 8
    .endenum
    ; D7: the program's kind. A5: the place in the line. A4: the address of the <InstalledProgram>.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::LINE,a6],a5
    subq.l #2,a5
    move.b [a5]+,d0
    ext.w d0
    bra ChooseLetter
    LetterY:
    moveq #ProgramKind::GEM_PARAMETERS,d7
    bra AddIt
    LetterG:
    moveq #ProgramKind::USES_GEM,d7
    bra AddIt
    LetterF:
    moveq #ProgramKind::TOS,d7
    bra AddIt
    LetterP:
    moveq #ProgramKind::TOS_PARAMETERS,d7
    bra AddIt
    LetterD:
    clr.w d7
    bra AddIt
    LetterN:
    moveq #ProgramKind::DOCUMENT,d7
    bra AddIt
    LetterI:
    moveq #ProgramKind::FILE_ICON,d7
    bra AddIt
    OtherLetter:
    move.l a5,d0
    bra.w Return
    bra AddIt
    ChooseLetter:
    sub.w #'D',d0
    cmp.w #'Y' - 'D',d0
    bhi OtherLetter
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ProgramLetterRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    AddIt:
    CallGem AddProgram
    movea.l d0,a4
    move.l a4,d0
    bne ReadIt
    move.l a5,d0
    bra.w Return

    ; The shapes for the program and for its documents.
    ReadIt:
    move.w d7,[a4]
    addq.l #1,a5
    move.l a4,[a7]
    addq.l #InstalledProgram::SHAPE,[a7]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a5
    move.l a4,[a7]
    addq.l #InstalledProgram::DOCUMENT_SHAPE,[a7]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7

    ; Old lines have no flags and no key.
    movea.l d0,a5
    cmpi.b #' ',[a5]
    beq ReadPath
    move.b [a5],d0
    ext.w d0
    move.w d0,[a7]
    CallNear ReadHexDigit
    move.w d0,[InstalledProgram::FLAGS,a4]
    cmpi.b #' ',[1,a5]
    beq ReadPath
    addq.l #1,a5
    move.l a4,[a7]
    addi.l #InstalledProgram::KEY,[a7]
    move.l a5,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    addq.l #1,a5

    ; The path, and the pattern or the documents.
    ReadPath:
    addq.l #2,a5
    move.l a4,[a7]
    addq.l #InstalledProgram::PATH,[a7]
    move.l a5,-[a7]
    CallGem KeepPath
    addq.l #4,a7
    movea.l d0,a5
    move.l a4,[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    move.l a5,-[a7]
    CallNear ReadName
    addq.l #4,a7
    movea.l d0,a5
    addq.l #1,a5
    cmpi.b #RETURN,[a5]
    beq TestForDocument

    ; The arguments, which old lines don't have either.
    move.l a4,[a7]
    addi.l #InstalledProgram::PARAMETERS,[a7]
    move.l a5,-[a7]
    CallNear ReadName
    addq.l #4,a7
    movea.l d0,a5

    ; A TOS program without a path is an icon for documents.
    TestForDocument:
    cmpi.w #ProgramKind::TOS,[a4]
    bne Finish
    movea.l [InstalledProgram::PATH,a4],a0
    tst.b [a0]
    bne Finish
    move.w #ProgramKind::DOCUMENT,[a4]
    Finish:
    move.l a5,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Reads the text of the settings, line by line.
;; In: a7 = the stack, with the return address, the address of the text
.proc ReadSettingLines
    .enum Frame
        LOCALS = -$1A
        PATH_END = -$1A
        LETTER = -$16
        INDEX = -$10
        NUMBER = -$E
        TEXT = 8
    .endenum
    ; D7: the number of windows so far. A5: the address of the <DesktopWindow>. A4: the place in the text.
    link a6,#Frame::LOCALS

    ; Start with the menu's keys from the ROM.
    movem.l d5-d7/a4-a5,-[a7]
    clr.w d7
    movea.l [Frame::TEXT,a6],a4
    clr.w [KeptSetting]
    clr.w [Frame::INDEX,a6]
    bra TestIfAllKeys
    SetKey:
    movea.l #MenuKeys,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    movea.l #FirstMenuKeys,a1
    movea.w [Frame::INDEX,a6],a2
    adda.l a2,a1
    move.b [a1],[a0]
    addq.w #1,[Frame::INDEX,a6]
    TestIfAllKeys:
    cmpi.w #MENU_KEYS,[Frame::INDEX,a6]
    blt SetKey
    bra.w TestIfMore

    ; Each line starts with a `#` and its letter.
    NextLine:
    cmpi.b #'#',[a4]+
    bne.w TestIfMore
    move.b [a4],[Frame::LETTER,a6]
    addq.l #2,a4
    move.b [Frame::LETTER,a6],d0
    ext.w d0
    bra.w ChooseLetter

    ; The menu's keys: forget the others, and read up to the `@`.
    LetterK:
    clr.w [Frame::INDEX,a6]
    bra TestIfAllCleared
    ClearKey:
    movea.l #MenuKeys,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    clr.b [a0]
    addq.w #1,[Frame::INDEX,a6]
    TestIfAllCleared:
    cmpi.w #MENU_KEYS,[Frame::INDEX,a6]
    blt ClearKey
    clr.w [Frame::INDEX,a6]
    bra TestIfAllRead
    ReadKey:
    cmpi.b #'@',[a4]
    beq KeysDone
    move.l a6,[a7]
    addi.l #Frame::NUMBER,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [Frame::NUMBER,a6],d0
    movea.l #MenuKeys,a1
    movea.w [Frame::INDEX,a6],a2
    adda.l a2,a1
    move.b d0,[a1]
    addq.w #1,[Frame::INDEX,a6]
    TestIfAllRead:
    cmpi.w #MENU_KEYS,[Frame::INDEX,a6]
    blt ReadKey
    KeysDone:
    bra.w TestIfMore

    ; The program to start by itself.
    LetterZ:
    move.l #AutoProgram,[a7]
    move.l a4,-[a7]
    CallNear ReadName
    addq.l #4,a7
    movea.l d0,a4
    bra.w TestIfMore
    IconLine:
    subq.l #2,a4
    move.l a4,[a7]
    CallNear ReadIconSetting
    movea.l d0,a4
    bra.w TestIfMore

    ; A window, as long as there is one left.
    LetterW:
    cmp.w #DESKTOP_WINDOWS,d7
    bge.w TestIfMore
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a0
    movea.l #WindowList,a1
    tst.w [DesktopWindow::IS_FREE,a0,a1.l]
    beq.w TestIfMore

    ; The column and the row that it starts with.
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    movea.l d0,a5
    adda.l #WindowList,a5
    addq.w #1,d7
    move.l a5,[a7]
    addi.l #DesktopWindow::COLUMN,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.l a5,[a7]
    addi.l #DesktopWindow::ROW,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7

    ; Its place and size are counted in letters. What doesn't fit on the screen, from a higher resolution, is halved.
    movea.l d0,a4
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::AREA,a5],d0
    cmp.w [TextColumns],d0
    blt PutX
    move.w [DesktopWindow::AREA,a5],d0
    ext.l d0
    divs #2,d0
    move.w d0,[DesktopWindow::AREA,a5]
    PutX:
    move.w [DesktopWindow::AREA,a5],d0
    muls [LetterWidth],d0
    move.w d0,[DesktopWindow::AREA,a5]
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA + Rectangle::Y,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::AREA + Rectangle::Y,a5],d0
    cmp.w [TextRows],d0
    blt PutY
    move.w [DesktopWindow::AREA + Rectangle::Y,a5],d0
    ext.l d0
    divs #2,d0
    move.w d0,[DesktopWindow::AREA + Rectangle::Y,a5]
    PutY:
    move.w [DesktopWindow::AREA + Rectangle::Y,a5],d0
    muls [LetterHeight],d0
    move.w d0,[DesktopWindow::AREA + Rectangle::Y,a5]
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA + Rectangle::WIDTH,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],d0
    cmp.w [TextColumns],d0
    ble PutWidth
    move.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],d0
    ext.l d0
    divs #2,d0
    move.w d0,[DesktopWindow::AREA + Rectangle::WIDTH,a5]

    ; The window is at least 7 boxes wide and high.
    PutWidth:
    move.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],d0
    muls [LetterWidth],d0
    move.w d0,[DesktopWindow::AREA + Rectangle::WIDTH,a5]
    move.w [BoxWidth],d0
    muls #SMALLEST_WINDOW_BOXES,d0
    cmp.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],d0
    ble ReadHeight
    move.w [BoxWidth],d0
    muls #SMALLEST_WINDOW_BOXES,d0
    move.w d0,[DesktopWindow::AREA + Rectangle::WIDTH,a5]
    ReadHeight:
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA + Rectangle::HEIGHT,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::AREA + Rectangle::HEIGHT,a5],d0
    cmp.w [TextRows],d0
    blt PutHeight
    move.w [DesktopWindow::AREA + Rectangle::HEIGHT,a5],d0
    ext.l d0
    divs #2,d0
    move.w d0,[DesktopWindow::AREA + Rectangle::HEIGHT,a5]
    PutHeight:
    move.w [DesktopWindow::AREA + Rectangle::HEIGHT,a5],d0
    muls [LetterHeight],d0
    move.w d0,[DesktopWindow::AREA + Rectangle::HEIGHT,a5]
    move.w [BoxHeight],d0
    muls #SMALLEST_WINDOW_BOXES,d0
    cmp.w [DesktopWindow::AREA + Rectangle::HEIGHT,a5],d0
    ble FitIt
    move.w [BoxHeight],d0
    muls #SMALLEST_WINDOW_BOXES,d0
    move.w d0,[DesktopWindow::AREA + Rectangle::HEIGHT,a5]
    FitIt:
    move.l a5,[a7]
    addi.l #DesktopWindow::AREA,[a7]
    CallGem FitOnScreen
    move.l a5,[a7]
    addi.l #DesktopWindow::INSIDE,[a7]
    move.l a5,-[a7]
    addi.l #DesktopWindow::AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; The next number isn't used. When there is no memory for a path with so many levels of folders, the next line gets
    ; the window.
    move.l a6,[a7]
    addi.l #Frame::NUMBER,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w #'@',[a7]
    move.l a4,-[a7]
    CallGem FindCharacter
    addq.l #4,a7
    move.l d0,[Frame::PATH_END,a6]
    movea.l [Frame::PATH_END,a6],a0
    clr.b [a0]
    move.l a4,[a7]
    CallGem IsPathAllowed
    tst.w d0
    bne ReadPath
    subq.w #1,d7
    bra PutEndBack
    ReadPath:
    movea.l [Frame::PATH_END,a6],a0
    move.b #'@',[a0]
    move.l [DesktopWindow::PATH,a5],[a7]
    move.l a4,-[a7]
    CallNear ReadName
    addq.l #4,a7
    movea.l d0,a4
    PutEndBack:
    movea.l [Frame::PATH_END,a6],a0
    move.b #'@',[a0]
    bra.w TestIfMore

    ; The backgrounds, for 2, 4 and more colors.
    LetterQ:
    clr.w [Frame::INDEX,a6]
    bra TestIfAllBackgrounds
    ReadBackground:
    move.w [Frame::INDEX,a6],d0
    asl.w #1,d0
    ext.l d0
    add.l #DesktopBackgrounds,d0
    move.l d0,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [Frame::INDEX,a6],d0
    asl.w #1,d0
    ext.l d0
    add.l #WindowBackgrounds,d0
    move.l d0,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    addq.w #1,[Frame::INDEX,a6]
    TestIfAllBackgrounds:
    cmpi.w #BACKGROUNDS,[Frame::INDEX,a6]
    blt ReadBackground
    move.w #1,[a7]
    CallNear SwapBackgrounds
    bra.w TestIfMore

    ; The choices. The first number has text or icons, the order, and what the user is asked.
    LetterE:
    move.l a6,[a7]
    addi.l #Frame::NUMBER,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    btst #7,[Frame::NUMBER + 1,a6]
    bne AsText
    clr.w d0
    bra PutView
    AsText:
    moveq #1,d0
    PutView:
    move.w d0,[ShowsText]
    move.w [Frame::NUMBER,a6],d0
    and.w #$60,d0
    asr.w #5,d0
    move.w d0,[SortsBy]
    btst #4,[Frame::NUMBER + 1,a6]
    bne AskToDelete
    clr.w d0
    bra PutDelete
    AskToDelete:
    moveq #1,d0
    PutDelete:
    move.w d0,[AsksToDelete]
    btst #3,[Frame::NUMBER + 1,a6]
    bne AskToCopy
    clr.w d0
    bra PutCopy
    AskToCopy:
    moveq #1,d0
    PutCopy:
    move.w d0,[AsksToCopy]
    move.w [Frame::NUMBER,a6],d0
    and.w #1,d0
    move.w d0,[OverwritesUnasked]

    ; The second number has the blitter and the resolution.
    move.l a6,[a7]
    addi.l #Frame::NUMBER,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    btst #4,[Frame::NUMBER + 1,a6]
    beq BlitterIsOff
    moveq #1,d0
    bra PutBlitter
    BlitterIsOff:
    clr.w d0

    ; Lines of older versions end here.
    PutBlitter:
    move.w d0,[BlitterIsOn]
    move.w [Frame::NUMBER,a6],d0
    and.w #$F,d0
    move.w d0,[ResolutionSetting]
    cmpi.b #RETURN,[a4]
    beq.w TestIfMore
    move.l a6,[a7]
    addi.l #Frame::NUMBER,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [Frame::NUMBER,a6],d0
    and.w #$F,d0
    beq ThirdIsZero
    moveq #1,d0
    bra PutThird
    ThirdIsZero:
    clr.w d0

    ; The last number has the choices that are new in 2.0.
    PutThird:
    move.w d0,[KeptSetting]
    move.l a6,[a7]
    addi.l #Frame::NUMBER,[a7]
    move.l a4,-[a7]
    CallNear ReadHexNumber
    addq.l #4,a7
    movea.l d0,a4
    btst #0,[Frame::NUMBER + 1,a6]
    beq TestCaches
    move.w #SortOrder::NONE,[SortsBy]
    TestCaches:
    btst #1,[Frame::NUMBER + 1,a6]
    beq WithoutCaches
    moveq #1,d0
    bra PutCaches
    WithoutCaches:
    clr.w d0
    PutCaches:
    move.w d0,[UsesCaches]
    btst #2,[Frame::NUMBER + 1,a6]
    beq DoesNotFit
    moveq #1,d0
    bra PutFits
    DoesNotFit:
    clr.w d0
    PutFits:
    move.w d0,[FitsToWindow]
    btst #3,[Frame::NUMBER + 1,a6]
    beq UsesTopWindow
    moveq #1,d0
    bra PutFolder
    UsesTopWindow:
    clr.w d0
    PutFolder:
    move.w d0,[UsesOwnFolder]
    btst #4,[Frame::NUMBER + 1,a6]
    beq PassesName
    moveq #1,d0
    bra PutPassing
    PassesName:
    clr.w d0
    PutPassing:
    move.w d0,[PassesFullPath]
    bra TestIfMore
    ProgramLine:
    move.l a4,[a7]
    CallNear ReadProgramSetting
    movea.l d0,a4
    bra TestIfMore
    bra TestIfMore
    ChooseLetter:
    sub.w #'C',d0
    cmp.w #'Z' - 'C',d0
    bhi ProgramLine
    asl.w #2,d0
    movea.w d0,a0
    adda.l #SettingsRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    TestIfMore:
    tst.b [a4]
    bne.w NextLine
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Reads the Desktop's settings: from the AES when it has them from before, from the file, or from the ROM.
.proc ReadSettings
    .enum Frame
        LOCALS = -$16
        PATH = -$16
        PATH_NAME = -$13
        FILE = -2
    .endenum
    ; D7: the number of bytes. A5: the address of the <InstalledProgram>.
    link a6,#Frame::LOCALS

    ; The AES keeps them while the Desktop isn't there.
    movem.l d6-d7/a5,-[a7]
    move.w #SETTINGS_ROOM,[a7]
    move.l #SettingLines,-[a7]
    CallGem GetDesktopTextAndYield
    addq.l #4,a7
    cmpi.b #'#',[SettingLines]
    beq.w GiveToAes

    ; Open the file, or the one of older versions.
    move.l #SettingLines,[a7]
    clr.w -[a7]
    move.w #SETTINGS_ROOM,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    CallGem ReadDrives
    tst.w d0
    beq.w UseRom
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    CallNear MakeSettingsPath
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::FILE,a6]
    bge ReadIt
    move.l a6,[a7]
    addi.l #Frame::PATH_NAME,[a7]
    move.l #DesktopFileName,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::FILE,a6]
    blt UseRom
    ReadIt:
    move.l #SettingLines,[a7]
    move.l #SETTINGS_ROOM,-[a7]
    move.w [Frame::FILE,a6],-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    move.l d0,d7
    cmp.l #SETTINGS_ROOM,d7
    bne CloseIt
    subq.l #1,d7
    CloseIt:
    move.w [Frame::FILE,a6],[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    bra EndLines
    UseRom:
    clr.w [a7]
    move.l #SettingLines,-[a7]
    move.w #SETTINGS_RESOURCE,-[a7]
    CallGem ChooseResource
    addq.l #6,a7
    ext.l d0
    move.l d0,d7
    EndLines:
    movea.l d7,a0
    adda.l #SettingLines,a0
    clr.b [a0]

    ; Let the AES have them.
    GiveToAes:
    move.w #SETTINGS_ROOM,[a7]
    move.l #SettingLines,-[a7]
    CallGem PutDesktopTextAndYield
    addq.l #4,a7

    ; Set the backgrounds that hold without a line about them, and read the lines.
    move.w #$41,[DesktopBackgrounds]
    move.w #$43,[DesktopBackgrounds + 2]
    move.w #$43,[DesktopBackgrounds + 4]
    move.w #$40,[WindowBackgrounds]
    move.w #$40,[WindowBackgrounds + 2]
    move.w #$40,[WindowBackgrounds + 4]
    move.w #1,[a7]
    CallNear SwapBackgrounds
    move.l #SettingLines,[a7]
    CallNear ReadSettingLines

    ; Is there an entry for the GEM programs with parameters? Otherwise add one.
    movea.l [ProgramList],a5
    bra TestIfMore
    TestProgram:
    cmpi.w #ProgramKind::GEM_PARAMETERS,[a5]
    bne NextProgram
    move.l #ParameterPattern,[a7]
    move.l [InstalledProgram::PATH,a5],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne Return
    NextProgram:
    movea.l [InstalledProgram::NEXT,a5],a5
    TestIfMore:
    move.l a5,d0
    bne TestProgram
    CallGem AddProgram
    movea.l d0,a5
    move.l a5,d0
    beq Return
    move.w #ProgramKind::GEM_PARAMETERS,[a5]
    clr.w [InstalledProgram::KEY,a5]
    move.w #3,[InstalledProgram::SHAPE,a5]
    move.w #4,[InstalledProgram::DOCUMENT_SHAPE,a5]
    move.l a5,[a7]
    addq.l #InstalledProgram::PATH,[a7]
    move.l #ParameterPattern2,-[a7]
    CallGem KeepPath
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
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

;; Writes the line of the settings about a window.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and that for the line
;; Out: d0 = the address behind it
.proc WriteWindowSetting
    .enum Frame
        LOCALS = -4
        PATH = -4
        WINDOW = 8
        LINE = $C
    .endenum
    ; A5: the address of the <DesktopWindow>. A4: the place in the line.
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    movea.l [Frame::LINE,a6],a4
    move.b #'#',[a4]+

    ; The column and the row that it starts with, and its place and size in letters.
    move.b #'W',[a4]+
    move.b #' ',[a4]+
    move.w [DesktopWindow::COLUMN,a5],[a7]
    move.l a4,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::ROW,a5],[a7]
    move.l a4,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::AREA,a5],d0
    ext.l d0
    divs [LetterWidth],d0
    move.w d0,[a7]
    move.l a4,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::AREA + Rectangle::Y,a5],d0
    ext.l d0
    divs [LetterHeight],d0
    move.w d0,[a7]
    move.l a4,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],d0
    ext.l d0
    divs [LetterWidth],d0
    move.w d0,[a7]
    move.l a4,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a4
    move.w [DesktopWindow::AREA + Rectangle::HEIGHT,a5],d0
    ext.l d0
    divs [LetterHeight],d0
    move.w d0,[a7]
    move.l a4,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7

    ; The path only follows for an open window.
    movea.l d0,a4
    clr.w [a7]
    move.l a4,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a4
    cmpi.w #-1,[DesktopWindow::HANDLE,a5]
    beq FinishLine
    move.l [DesktopWindow::PATH,a5],[Frame::PATH,a6]
    bra TestIfCopied
    CopyPath:
    movea.l [Frame::PATH,a6],a0
    move.b [a0],[a4]+
    addq.l #1,[Frame::PATH,a6]
    TestIfCopied:
    movea.l [Frame::PATH,a6],a0
    tst.b [a0]
    bne CopyPath
    FinishLine:
    move.b #'@',[a4]+
    move.b #RETURN,[a4]+
    move.b #LINE_FEED,[a4]+
    move.l a4,d0
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Writes the text of the Desktop's settings for the AES, and into the file too when that is asked for.
;; In: a7 = the stack, with the return address, 1 for the file, a word
;; Out: d0 = in TOS 2.06, 0 when there is not enough memory to make the text, or else 1, also when it isn't kept; TOS
;;   2.05 gives nothing
.proc WriteSettings
    .enum Frame
        LOCALS = -$2C
        DRIVE = -$2C
        DRIVE_END = -$2B
        PATH = -$2A
        WRITTEN = -$1A
        TREE = -$16
        PROGRAM = -$12
        TEXT = -$E
        FILE = -$A
        CELL_HEIGHT = -8
        LENGTH = -6
        CELL_WIDTH = -4
        WINDOW_INDEX = -2
        SAVES_FILE = 8
    .endenum
    ; D7: the flags of a number. D6: the index. A5: the address of the <InstalledProgram>. A4: that of the
    ; <DesktopWindow>. A3: the place in the text.
    link a6,#Frame::LOCALS

    ; Get memory.
    movem.l d5-d7/a3-a5,-[a7]
    move.l #-1,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::WRITTEN,a6]
    beq NoMemoryLeft
    cmpi.l #SETTINGS_ROOM,[Frame::WRITTEN,a6]
    blt NoMemoryLeft
    move.l [Frame::WRITTEN,a6],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a3
    move.l a3,[Frame::TEXT,a6]
    bra Begin
    NoMemoryLeft:
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    .if TOS_VERSION >= $206
    clr.w d0
    .endif
    bra.w Return
    Begin:
    move.w #1,[a7]
    CallGem ShowBusy
    move.l #SettingLines,[a7]
    clr.w -[a7]
    move.w #SETTINGS_ROOM,-[a7]
    CallGem FillMemory
    addq.l #4,a7

    ; The text starts with the 128 bytes that the AES keeps there.
    move.w #OTHERS_BYTES,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem GetDesktopTextAndYield
    addq.l #4,a7

    ; The program to start by itself.
    adda.l #OTHERS_BYTES,a3
    tst.b [AutoProgram]
    beq WriteKeys
    move.b #'#',[a3]+
    move.b #'Z',[a3]+
    move.b #' ',[a3]+
    move.l #AutoProgram,[a7]
    move.l a3,-[a7]
    CallNear WriteName
    addq.l #4,a7
    movea.l d0,a3
    move.b #RETURN,[a3]+
    move.b #LINE_FEED,[a3]+

    ; The menu's keys.
    WriteKeys:
    move.b #'#',[a3]+
    move.b #'K',[a3]+
    move.b #' ',[a3]+
    clr.w d6
    bra TestIfAllKeys
    WriteKey:
    movea.l #MenuKeys,a0
    move.b [0,a0,d6.w],d0
    ext.w d0
    move.w d0,[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    addq.w #1,d6
    TestIfAllKeys:
    cmp.w #MENU_KEYS,d6
    blt WriteKey
    move.b #'@',[a3]+
    move.b #RETURN,[a3]+

    ; The choices, as <ReadSettingLines> reads them.
    move.b #LINE_FEED,[a3]+
    move.b #'#',[a3]+
    move.b #'E',[a3]+
    move.b #' ',[a3]+
    clr.w d7
    or.w [OverwritesUnasked],d7
    tst.w [ShowsText]
    beq ShowsIcons
    move.w #$80,d0
    bra AddView
    ShowsIcons:
    clr.w d0
    AddView:
    or.w d0,d7
    move.w [SortsBy],d0
    asl.w #5,d0
    and.w #$60,d0
    or.w d0,d7
    tst.w [AsksToDelete]
    beq DeletesUnasked
    moveq #$10,d0
    bra AddDelete
    DeletesUnasked:
    clr.w d0
    AddDelete:
    or.w d0,d7
    tst.w [AsksToCopy]
    beq CopiesUnasked
    moveq #8,d0
    bra AddCopy
    CopiesUnasked:
    clr.w d0
    AddCopy:
    or.w d0,d7
    move.w d7,[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    clr.w d7
    or.w [ResolutionSetting],d7
    move.w [BlitterIsOn],d0
    asl.w #4,d0
    or.w d0,d7
    move.w d7,[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    move.w [KeptSetting],[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    clr.w d7
    cmpi.w #SortOrder::NONE,[SortsBy]
    bne AddCaches
    or.w #1,d7
    AddCaches:
    tst.w [UsesCaches]
    beq AddFits
    or.w #2,d7
    AddFits:
    tst.w [FitsToWindow]
    beq AddFolder
    or.w #4,d7
    AddFolder:
    tst.w [UsesOwnFolder]
    beq AddPassing
    or.w #8,d7
    AddPassing:
    tst.w [PassesFullPath]
    beq WriteChoices
    or.w #$10,d7
    WriteChoices:
    move.w d7,[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    move.b #RETURN,[a3]+
    move.b #LINE_FEED,[a3]+
    move.b #'#',[a3]+

    ; The backgrounds.
    move.b #'Q',[a3]+
    move.b #' ',[a3]+
    clr.w [a7]
    CallNear SwapBackgrounds
    clr.w d6
    bra TestIfAllBackgrounds
    WriteBackground:
    movea.w d6,a0
    adda.l a0,a0
    movea.l #DesktopBackgrounds,a1
    move.w [0,a0,a1.l],[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    movea.w d6,a0
    adda.l a0,a0
    movea.l #WindowBackgrounds,a1
    move.w [0,a0,a1.l],[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    addq.w #1,d6
    TestIfAllBackgrounds:
    cmp.w #BACKGROUNDS,d6
    blt WriteBackground

    ; The open windows, the lowest one first.
    move.b #RETURN,[a3]+
    move.b #LINE_FEED,[a3]+
    CallGem GetTopWindow
    movea.l d0,a4
    moveq #-1,d6
    bra TestIfLastWindow
    KeepWindow:
    addq.w #1,d6
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #WindowsInOrder,a0
    move.l a4,[a0]
    CallGem GetNextWindow
    movea.l d0,a4
    TestIfLastWindow:
    move.l a4,d0
    bne KeepWindow
    move.w d6,[Frame::WINDOW_INDEX,a6]
    bra TestIfAllWindows
    WriteWindow:
    move.l a3,[a7]
    movea.w [Frame::WINDOW_INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #WindowsInOrder,a1
    move.l [0,a0,a1.l],-[a7]
    CallNear WriteWindowSetting
    addq.l #4,a7
    movea.l d0,a3
    subq.w #1,[Frame::WINDOW_INDEX,a6]
    TestIfAllWindows:
    tst.w [Frame::WINDOW_INDEX,a6]
    bge WriteWindow

    ; The places of the others.
    movea.l [FirstDesktopWindow],a4
    bra TestIfMoreWindows
    TestIfClosed:
    cmpi.w #-1,[DesktopWindow::HANDLE,a4]
    bne NextWindow
    move.l a3,[a7]
    move.l a4,-[a7]
    CallNear WriteWindowSetting
    addq.l #4,a7
    movea.l d0,a3
    NextWindow:
    movea.l [a4],a4
    TestIfMoreWindows:
    move.l a4,d0
    bne TestIfClosed

    ; The programs, from the end of the list on.
    movea.l [ProgramList],a5
    bra TestIfLast
    FindLast:
    tst.l [InstalledProgram::NEXT,a5]
    beq FromLast
    movea.l [InstalledProgram::NEXT,a5],a5
    TestIfLast:
    move.l a5,d0
    bne FindLast
    FromLast:
    move.l a5,[Frame::PROGRAM,a6]
    bra.w TestIfMorePrograms
    WriteProgram:
    move.b #'#',[a3]+
    movea.l [Frame::PROGRAM,a6],a0
    move.w [a0],d0
    bra ChooseKind
    OnGemParameters:
    move.b #'Y',[a3]+
    bra WriteNumbers
    OnTosParameters:
    move.b #'P',[a3]+
    bra WriteNumbers
    OnGem:
    move.b #'G',[a3]+
    bra WriteNumbers
    OnTos:
    move.b #'F',[a3]+
    bra WriteNumbers
    OnFolderIcon:
    move.b #'D',[a3]+
    bra WriteNumbers
    OnDocument:
    move.b #'N',[a3]+
    bra WriteNumbers
    OnFileIcon:
    move.b #'I',[a3]+
    bra WriteNumbers
    bra WriteNumbers
    ChooseKind:
    cmp.w #ProgramKind::FILE_ICON,d0
    bhi WriteNumbers
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ProgramKindRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    WriteNumbers:
    move.b #' ',[a3]+
    movea.l [Frame::PROGRAM,a6],a0
    move.w [InstalledProgram::SHAPE,a0],[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    movea.l [Frame::PROGRAM,a6],a0
    move.w [InstalledProgram::DOCUMENT_SHAPE,a0],[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    movea.l [Frame::PROGRAM,a6],a0
    move.w [InstalledProgram::FLAGS,a0],[a7]
    CallNear MakeHexDigit
    move.b d0,[a3]+
    movea.l [Frame::PROGRAM,a6],a0
    move.w [InstalledProgram::KEY,a0],[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    movea.l [Frame::PROGRAM,a6],a0
    move.l [InstalledProgram::PATH,a0],[a7]
    move.l a3,-[a7]
    CallNear WriteName
    addq.l #4,a7
    movea.l d0,a3
    move.l [Frame::PROGRAM,a6],[a7]
    addi.l #InstalledProgram::DOCUMENT,[a7]
    move.l a3,-[a7]
    CallNear WriteName
    addq.l #4,a7
    movea.l d0,a3
    move.l [Frame::PROGRAM,a6],[a7]
    addi.l #InstalledProgram::PARAMETERS,[a7]
    move.l a3,-[a7]
    CallNear WriteName
    addq.l #4,a7

    ; The program before it is the one whose next one it is.
    movea.l d0,a3
    move.b #RETURN,[a3]+
    move.b #LINE_FEED,[a3]+
    move.l [Frame::PROGRAM,a6],d0
    cmp.l [ProgramList],d0
    beq WriteIcons
    movea.l [ProgramList],a5
    bra TestIfEnd
    TestIfBefore:
    move.l [InstalledProgram::NEXT,a5],d0
    cmp.l [Frame::PROGRAM,a6],d0
    bne NextProgram
    move.l a5,[Frame::PROGRAM,a6]
    bra TestIfMorePrograms
    NextProgram:
    movea.l [InstalledProgram::NEXT,a5],a5
    TestIfEnd:
    move.l a5,d0
    bne TestIfBefore
    TestIfMorePrograms:
    tst.l [Frame::PROGRAM,a6]
    bne.w WriteProgram

    ; The desktop's icons.
    WriteIcons:
    move.l [DesktopTreeAddress],[Frame::TREE,a6]
    move.w [IconCellWidth],[Frame::CELL_WIDTH,a6]
    move.w [IconCellHeight],[Frame::CELL_HEIGHT,a6]
    moveq #1,d6
    bra.w TestIfAllIcons
    WriteIcon:
    move.w d6,d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    btst #7,[ScreenObject::FLAGS + 1,a0] ; <ObjectFlag::HIDDEN>
    bne.w NextIcon
    move.b #'#',[a3]+
    movea.l [DesktopIcons],a0
    move.w d6,d1
    muls #DesktopIcon::SIZE,d1
    move.w [0,a0,d1.l],d0
    bra ChooseIcon
    OnPrinter:
    move.b #'O',[a3]+
    bra WritePlace
    OnDrive:
    move.w d6,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.b #'c',[DesktopIcon::ICON + IconDetails::LETTER + 1,a0]
    bne IsDisk
    move.b #'C',[a3]+
    bra DriveDone
    IsDisk:
    move.b #'M',[a3]+
    DriveDone:
    bra WritePlace
    OnFile:
    move.b #'X',[a3]+
    bra WritePlace
    OnFolder:
    move.b #'V',[a3]+
    bra WritePlace
    OnTrash:
    move.b #'T',[a3]+
    bra WritePlace
    bra WritePlace
    ChooseIcon:
    subq.w #DesktopKind::DRIVE,d0
    cmp.w #DesktopKind::FOLDER - DesktopKind::DRIVE,d0
    bhi WritePlace
    asl.w #2,d0
    movea.w d0,a0
    adda.l #IconKindRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    WritePlace:
    move.b #' ',[a3]+
    movea.l [Frame::TREE,a6],a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    move.w [ScreenObject::X,a0,d1.l],d0
    ext.l d0
    divs [Frame::CELL_WIDTH,a6],d0
    move.w d0,[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    movea.l [Frame::TREE,a6],a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    move.w [ScreenObject::Y,a0,d1.l],d0
    ext.l d0
    divs [Frame::CELL_HEIGHT,a6],d0
    move.w d0,[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    movea.l [DesktopIcons],a0
    move.w d6,d1
    muls #DesktopIcon::SIZE,d1
    move.w [DesktopIcon::SHAPE,a0,d1.l],[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7
    movea.l d0,a3
    move.w #-1,[a7]
    move.l a3,-[a7]
    CallNear WriteHexNumber
    addq.l #4,a7

    ; The drive's letter, or a space.
    movea.l d0,a3
    movea.l [Frame::TREE,a6],a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    movea.l [ScreenObject::DETAILS,a0,d1.l],a0
    move.b [IconDetails::LETTER + 1,a0],[a3]
    tst.b [a3]
    bne WriteItsPath
    move.b #' ',[a3]
    WriteItsPath:
    addq.l #1,a3
    move.b #' ',[a3]+
    movea.l [DesktopIcons],a0
    move.w d6,d1
    muls #DesktopIcon::SIZE,d1
    tst.l [DesktopIcon::PATH,a0,d1.l]
    beq WriteLabel
    movea.l [DesktopIcons],a0
    move.w d6,d1
    muls #DesktopIcon::SIZE,d1
    move.l [DesktopIcon::PATH,a0,d1.l],[a7]
    move.l a3,-[a7]
    CallNear WriteName
    addq.l #4,a7
    movea.l d0,a3
    WriteLabel:
    movea.l [Frame::TREE,a6],a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    movea.l [ScreenObject::DETAILS,a0,d1.l],a0
    move.l [IconDetails::LABEL,a0],[a7]
    move.l a3,-[a7]
    CallNear WriteName
    addq.l #4,a7
    movea.l d0,a3
    movea.l [DesktopIcons],a0
    move.w d6,d1
    muls #DesktopIcon::SIZE,d1
    tst.l [DesktopIcon::PATH,a0,d1.l]
    bne EndIcon
    move.l #NoLabel,[a7]
    move.l a3,-[a7]
    CallNear WriteName
    addq.l #4,a7
    movea.l d0,a3
    EndIcon:
    move.b #RETURN,[a3]+
    move.b #LINE_FEED,[a3]+
    NextIcon:
    addq.w #1,d6
    TestIfAllIcons:
    cmp.w [DesktopObjectCount],d6
    ble.w WriteIcon

    ; Does it fit into the AES's room?
    clr.b [a3]
    move.l [Frame::TEXT,a6],[a7]
    CallGem MeasureText
    move.w d0,[Frame::LENGTH,a6]
    cmpi.w #SETTINGS_ROOM,[Frame::LENGTH,a6]
    ble GiveToAes
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    bra.w FreeText
    GiveToAes:
    move.l #SettingLines,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #SETTINGS_ROOM,[a7]
    move.l #SettingLines,-[a7]
    CallGem PutDesktopTextAndYield
    addq.l #4,a7
    tst.w [Frame::SAVES_FILE,a6]
    beq.w FreeText

    ; Write the file.
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    CallNear MakeSettingsPath
    Create:
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    move.w #GEMDOS_FCREATE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::FILE,a6]
    tst.w [Frame::FILE,a6]
    bge WriteLines
    move.w #DesktopText::CREATE_FAILED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    cmp.w #2,d0
    beq Create
    bra.w FreeText
    WriteLines:
    move.l #SettingLines,[a7]
    movea.w [Frame::LENGTH,a6],a0
    move.l a0,-[a7]
    move.w [Frame::FILE,a6],-[a7]
    move.w #GEMDOS_FWRITE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    move.l d0,[Frame::WRITTEN,a6]
    move.w [Frame::FILE,a6],[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w [Frame::LENGTH,a6],d0
    ext.l d0
    move.l [Frame::WRITTEN,a6],d1
    cmp.l d1,d0
    ble TestIfSame

    ; The disk is full: remove the file.
    move.b [Frame::PATH,a6],[Frame::DRIVE,a6]
    clr.b [Frame::DRIVE_END,a6]
    move.w #DesktopText::DISK_FULL,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DRIVE,[a7]
    CallGem ShowNameAlert
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    move.w #GEMDOS_FDELETE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    TestIfSame:
    .if TOS_VERSION < $206
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem RenewPathWindows
    addq.l #4,a7
    .endif

    ; When this is the file that the Desktop has its settings from, the copy becomes the same. A fault: this is also
    ; done after a full disk, when the file has just been removed.
    move.l #SettingsPath,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq FreeText
    clr.w [SettingsChanged]
    move.l [SettingsCopy],[a7]
    move.l #SettingLines,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    FreeText:
    move.l [Frame::TEXT,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    .if TOS_VERSION >= $206
    tst.w [Frame::SAVES_FILE,a6]
    beq EndBusy
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    CallGem RenewPathWindows
    addq.l #4,a7
    .endif
    EndBusy:
    clr.w [a7]
    CallGem ShowBusy
    .if TOS_VERSION >= $206
    moveq #1,d0
    .endif
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the place of a cell on the desktop.
;; In: a7 = the stack, with the return address, the cell's column and row, two words, and the addresses for the column
;;   and the line of an object there
.proc PlaceInCell
    .enum Frame
        COLUMN = 8
        ROW = $A
        X = $C
        Y = $10
    .endenum
    ; D7 and D6: the place on the screen. D5 and D4: a cell's size. A5 and A4: the two addresses.
    link a6,#0
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::X,a6],a5
    movea.l [Frame::Y,a6],a4
    move.w [IconCellWidth],d5
    move.w [IconCellHeight],d4
    move.w d5,d7
    muls [Frame::COLUMN,a6],d7
    add.w [DesktopSpace],d7
    move.w d4,d6
    muls [Frame::ROW,a6],d6
    add.w [DesktopSpace + Rectangle::Y],d6
    move.l a4,[a7]
    move.l a5,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    bsr PlaceInGrid
    addq.l #8,a7
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the place of the cell of the desktop that is nearest to a place.
;; In: a7 = the stack, with the return address, the place, a column and a line, two words, and the addresses for those
;;   of the cell
.proc PlaceInGrid
    .enum Frame
        LOCALS = -8
        LAST_ROW = -8
        LAST_COLUMN = -6
        REST_Y = -4
        REST_X = -2
        X = 8
        Y = $A
        GRID_X = $C
        GRID_Y = $10
    .endenum
    ; D7: the column. D6: the row. D5 and D4: a cell's size. A5 and A4: the two addresses.
    link a6,#Frame::LOCALS

    ; The nearest column that is on the desktop.
    movem.l d3-d7/a4-a5,-[a7]
    movea.l [Frame::GRID_X,a6],a5
    movea.l [Frame::GRID_Y,a6],a4
    move.w [IconCellWidth],d5
    move.w [IconCellHeight],d4
    move.w [DesktopSpace + Rectangle::WIDTH],d0
    sub.w [IconWidth],d0
    ext.l d0
    divs d5,d0
    move.w d0,[Frame::LAST_COLUMN,a6]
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
    addq.w #1,d7
    KeepColumn:
    cmp.w [Frame::LAST_COLUMN,a6],d7
    ble PutX
    move.w [Frame::LAST_COLUMN,a6],d7
    PutX:
    move.w d7,d0
    muls d5,d0
    move.w d0,[a5]
    move.w [DesktopSpace + Rectangle::Y],d0
    cmp.w [Frame::Y,a6],d0
    ble FindRow
    move.w [DesktopSpace + Rectangle::Y],[Frame::Y,a6]

    ; The nearest row.
    FindRow:
    move.w [DesktopSpace + Rectangle::HEIGHT],d0
    sub.w [IconHeight],d0
    ext.l d0
    divs d4,d0
    move.w d0,[Frame::LAST_ROW,a6]
    move.w [DesktopSpace + Rectangle::Y],d0
    sub.w d0,[Frame::Y,a6]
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
    addq.w #1,d6
    KeepRow:
    cmp.w [Frame::LAST_ROW,a6],d6
    ble PutY
    move.w [Frame::LAST_ROW,a6],d6
    PutY:
    move.w d6,d0
    muls d4,d0
    move.w d0,[a4]
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Uses the desktop's and the windows' backgrounds that the settings have for the number of colors on the screen, or
;; puts the present ones into the settings.
;; In: a7 = the stack, with the return address, 1 to use them, or 0 to keep them, a word
.proc SwapBackgrounds
    .enum Frame
        LOCALS = -6
        INDEX = -2
        IS_USED = 8
    .endenum
    link a6,#Frame::LOCALS

    ; Are there two, four or more colors?
    move.w #2,[Frame::INDEX,a6]
    cmpi.w #2,[ScreenColorCount]
    bne TestFour
    clr.w [Frame::INDEX,a6]
    TestFour:
    cmpi.w #4,[ScreenColorCount]
    bne TestDirection
    move.w #1,[Frame::INDEX,a6]
    TestDirection:
    tst.w [Frame::IS_USED,a6]
    beq TakeThem

    ; Use the settings' ones.
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l #WindowBackgrounds,a0
    move.w [a0],[WindowBackground]
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    movea.l #DesktopBackgrounds,a1
    clr.w d0
    move.w [0,a0,a1.l],d0
    swap d0
    clr.w d0
    swap d0
    movea.l [DesktopTreeAddress],a1
    move.l d0,[ScreenObject::DETAILS,a1]
    bra Return

    ; Take those that are used into the settings.
    TakeThem:
    movea.l [DesktopTreeAddress],a0
    move.l [ScreenObject::DETAILS,a0],d0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l #DesktopBackgrounds,a1
    move.w d0,[a1]
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l #WindowBackgrounds,a0
    move.w [WindowBackground],[a0]
    Return:
    ReturnGem 0
.endproc

;; Takes the selected icons from the desktop.
.proc RemoveIcons
    .enum Frame
        LOCALS = -4
        HAS_PATHS = -4
        HAS_FOUND = -2
    .endenum
    ; D7: the icon. A5: the desktop's tree.
    link a6,#Frame::LOCALS

    ; Hide each selected icon.
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopTreeAddress],a5
    clr.w [Frame::HAS_FOUND,a6]
    clr.w [Frame::HAS_PATHS,a6]
    moveq #1,d7
    bra TestIfAllIcons
    TestIcon:
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #0,[ScreenObject::STATE + 1,a0] ; <ObjectState::SELECTED>
    beq NextIcon
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    btst #7,[ScreenObject::FLAGS + 1,a0] ; <ObjectFlag::HIDDEN>
    bne NextIcon
    move.w #1,[Frame::HAS_FOUND,a6]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.w #DesktopKind::FILE,[a0]
    beq HasPath
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    add.l [DesktopIcons],d0
    movea.l d0,a0
    cmpi.w #DesktopKind::FOLDER,[a0]
    bne NextIcon
    HasPath:
    move.w #1,[Frame::HAS_PATHS,a6]
    NextIcon:
    addq.w #1,d7
    TestIfAllIcons:
    cmp.w [ScreenObject::LAST,a5],d7
    ble TestIcon

    ; The paths that nothing uses any more can go.
    tst.w [Frame::HAS_PATHS,a6]
    beq EndSelection
    CallGem CollectPaths
    EndSelection:
    tst.w [Frame::HAS_FOUND,a6]
    beq Return
    CallGem DeselectIcons
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc
