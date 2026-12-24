; retrocore: style=strict
;; TOS: THE DESKTOP'S DIALOGS
;;
;; What is known of files and disks, the installation of drives and programs, and the preferences. The dialogs are trees
;; of the Desktop's resource, <DesktopDialog>. Tos.asm describes the system as a whole.

;; Writes a number below 100 with two digits.
.proc PutTwoDigits
    .enum Frame
        NUMBER = 8
        TEXT = $A
    .endenum
    ; A5: the text. D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    clr.w d7
    bra TestIndex
    RepeatStepIndex:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    move.b #'0',[a0]
    addq.w #1,d7
    TestIndex:
    cmp.w #2,d7
    blt RepeatStepIndex
    clr.b [2,a5]
    pea [Frame::NUMBER,a6]
    move.l #NumberFormat,-[a7]
    cmpi.w #9,[Frame::NUMBER,a6]
    bls DoFormatText
    move.l a5,-[a7]
    bra DoFormatText2
    DoFormatText:
    pea [1,a5]
    DoFormatText2:
    CallGem FormatText
    adda.w #12,a7
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Writes a file's time as six characters: the hour from 1 to 12 and the minute with two digits each, and `am` or `pm`.
.proc PutTime
    .enum Frame
        TIME = 8
        TEXT = $A
    .endenum
    ; A5: the text. D5: the hour. D6: whether it is afternoon. D7: the time.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::TIME,a6],d7
    movea.l [Frame::TEXT,a6],a5

    ; The hour is in the upper five bits, and the minute in the six below.
    move.w d7,d5
    and.w #$F800,d5
    moveq #$B,d0
    asr.w d0,d5
    and.w #$1F,d5
    cmp.w #12,d5
    blt TestHour
    cmp.w #12,d5
    ble SetIsAfternoon
    sub.w #12,d5
    SetIsAfternoon:
    moveq #1,d6
    bra DoPutTwoDigits
    TestHour:
    tst.w d5
    bne SetIsAfternoon2
    moveq #$C,d5
    SetIsAfternoon2:
    clr.w d6
    DoPutTwoDigits:
    move.l a5,[a7]
    move.w d5,-[a7]
    CallNear PutTwoDigits
    addq.l #2,a7
    pea [2,a5]
    move.w d7,d0
    and.w #$7E0,d0
    lsr.w #5,d0
    move.w d0,-[a7]
    andi.w #$3F,[a7]
    CallNear PutTwoDigits
    addq.l #6,a7
    pea [4,a5]
    tst.w d6
    beq DoCopyTextToEnd
    move.l #AfternoonText,-[a7]
    bra DoCopyTextToEnd2
    DoCopyTextToEnd:
    move.l #MorningText,-[a7]
    DoCopyTextToEnd2:
    CallGem CopyTextToEnd
    addq.l #8,a7
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Writes a file's date as six digits: the month, the day, and the year without its century. The British edition has the
;; day before the month.
.proc PutDate
    .enum Frame
        DATE = 8
        TEXT = $A
    .endenum
    ; A5: the text.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    move.l a5,[a7]
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    move.w [Frame::DATE,a6],-[a7]
    andi.w #$1F,[a7]
    CallNear PutTwoDigits
    addq.l #2,a7
    pea [2,a5]
    move.w [Frame::DATE,a6],d0
    and.w #$1E0,d0
    lsr.w #5,d0
    move.w d0,-[a7]
    .else
    move.w [Frame::DATE,a6],d0
    and.w #$1E0,d0
    lsr.w #5,d0
    move.w d0,-[a7]
    CallNear PutTwoDigits
    addq.l #2,a7
    pea [2,a5]
    move.w [Frame::DATE,a6],-[a7]
    andi.w #$1F,[a7]
    .endif
    CallNear PutTwoDigits
    addq.l #6,a7

    ; The year is counted from 1980.
    pea [4,a5]
    move.w [Frame::DATE,a6],d0
    moveq #9,d1
    lsr.w d1,d0
    and.w #$7F,d0
    add.w #80,d0
    swap d0
    clr.w d0
    swap d0
    divu #$64,d0
    swap d0
    move.w d0,-[a7]
    CallNear PutTwoDigits
    addq.l #6,a7
    ReturnGem SAVED_A5
.endproc

;; Writes the line that a window shows for a file as text: a mark for a folder, the name, the size, the date and the
;; time. The low resolution leaves some spaces out.
;; Out: d0 = its length with the 0 at its end
.proc WriteFileLine
    .enum Frame
        LOCALS = -$34
        COLUMN = -$34
        SIZE_TEXT = -$32
        TIME_TEXT = -$28
        HALF_OF_DAY = -$24
        DATE_TEXT = -$20
        ATTRIBUTES = -$17
        TIME = -$16
        DATE = -$14
        BYTES = -$12
        NAME = -$E
        FILE = 8
        LINE = $C
    .endenum
    ; D7: the file's attributes, time, date, size and name, as `Fsfirst` tells them. A5: the line. A4: its next
    ; character. A3: the next character to copy.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.l [Frame::FILE,a6],d7
    movea.l [Frame::LINE,a6],a5
    move.w #23,[a7]
    move.l d7,-[a7]
    pea [Frame::ATTRIBUTES,a6]
    CallGem CopyBytesDown
    addq.l #8,a7
    movea.l a5,a4
    lea [Frame::NAME,a6],a3
    cmpi.w #320,[GemScreenWidth]
    beq TestAttributes
    move.b #' ',[a4]+
    TestAttributes:
    btst #4,[Frame::ATTRIBUTES,a6]
    beq TestGemScreenWidth
    moveq #FOLDER_CHARACTER,d0
    bra TestGemScreenWidth2
    TestGemScreenWidth:
    moveq #$20,d0
    TestGemScreenWidth2:
    move.b d0,[a4]+
    cmpi.w #320,[GemScreenWidth]
    beq Skip
    move.b #' ',[a4]+
    Skip:
    bra TestIt
    RepeatTestIt:
    move.b [a3]+,[a4]+
    TestIt:
    tst.b [a3]
    beq TestGemScreenWidth3
    cmpi.b #'.',[a3]
    bne RepeatTestIt

    ; The point isn't shown: what follows it starts at column 10 of the low resolution, or 12 of the others.
    TestGemScreenWidth3:
    cmpi.w #320,[GemScreenWidth]
    bne SetColumn
    moveq #$A,d0
    bra SetColumn2
    SetColumn:
    moveq #$C,d0
    SetColumn2:
    move.w d0,[Frame::COLUMN,a6]
    bra TestColumn
    RepeatTestColumn:
    move.b #' ',[a4]+
    TestColumn:
    move.l a4,d0
    sub.l a5,d0
    movea.w [Frame::COLUMN,a6],a0
    cmp.l a0,d0
    blt RepeatTestColumn
    tst.b [a3]
    beq Skip2
    addq.l #1,a3
    Skip2:
    bra TestIt2
    RepeatTestIt2:
    move.b [a3]+,[a4]+
    TestIt2:
    tst.b [a3]
    bne RepeatTestIt2

    ; The size ends 8 columns after column 13 of the low resolution, or 16 of the others, and a folder has none.
    cmpi.w #320,[GemScreenWidth]
    bne SetColumn3
    moveq #$D,d0
    bra SetColumn4
    SetColumn3:
    moveq #$10,d0
    SetColumn4:
    move.w d0,[Frame::COLUMN,a6]
    bra TestColumn2
    RepeatTestColumn2:
    move.b #' ',[a4]+
    TestColumn2:
    move.l a4,d0
    sub.l a5,d0
    movea.w [Frame::COLUMN,a6],a0
    cmp.l a0,d0
    blt RepeatTestColumn2
    lea [Frame::SIZE_TEXT,a6],a3
    btst #4,[Frame::ATTRIBUTES,a6]
    beq DoFormatText
    clr.b [a3]
    bra SetCount
    DoFormatText:
    pea [Frame::BYTES,a6]
    move.l #SizeFormat,-[a7]
    pea [Frame::SIZE_TEXT,a6]
    CallGem FormatText
    adda.w #12,a7
    SetCount:
    moveq #8,d6
    move.l a3,[a7]
    CallGem MeasureText
    sub.w d0,d6
    bra StepCount
    RepeatStepCount:
    move.b #' ',[a4]+
    StepCount:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    bne RepeatStepCount
    bra TestIt3
    RepeatTestIt3:
    move.b [a3]+,[a4]+
    TestIt3:
    tst.b [a3]
    bne RepeatTestIt3
    move.b #' ',[a4]+

    ; The date with two `-`.
    cmpi.w #320,[GemScreenWidth]
    beq DoPutDate
    move.b #' ',[a4]+
    DoPutDate:
    pea [Frame::DATE_TEXT,a6]
    move.w [Frame::DATE,a6],-[a7]
    CallNear PutDate
    addq.l #6,a7
    lea [Frame::DATE_TEXT,a6],a3
    moveq #3,d6
    bra StepCount2
    RepeatTestCount:
    move.b [a3]+,[a4]+
    move.b [a3]+,[a4]+
    tst.w d6
    beq StepCount2
    move.b #'-',[a4]+
    StepCount2:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    bne RepeatTestCount
    move.b #' ',[a4]+

    ; The time with a `:` and its two letters.
    cmpi.w #320,[GemScreenWidth]
    beq DoPutTime
    move.b #' ',[a4]+
    DoPutTime:
    pea [Frame::TIME_TEXT,a6]
    move.w [Frame::TIME,a6],-[a7]
    CallNear PutTime
    addq.l #6,a7
    lea [Frame::TIME_TEXT,a6],a3
    moveq #2,d6
    bra StepCount3
    RepeatTestCount2:
    move.b [a3]+,[a4]+
    move.b [a3]+,[a4]+
    tst.w d6
    beq StepCount3
    move.b #':',[a4]+
    StepCount3:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    bne RepeatTestCount2
    cmpi.w #320,[GemScreenWidth]
    beq DoCopyTextToEnd
    move.b #' ',[a4]+
    DoCopyTextToEnd:
    move.l a4,[a7]
    pea [Frame::HALF_OF_DAY,a6]
    CallGem CopyTextToEnd
    addq.l #4,a7
    addq.l #3,a4
    move.l a4,d0
    sub.l a5,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Draws a file's line of text, as the routine of an <OwnDrawing>.
;; Out: d0 = the object's new state
.proc DrawFileText
    .enum Frame
        LOCALS = -$28
        COUNT = -$28
        OLD_CLIP = -$26
        TREE = -$1E
        OBJECT = -$1A
        OLD_STATE = -$18
        NEW_STATE = -$16
        AREA = -$14
        CLIP = -$C
        PARAMETER = -4
        REQUEST = 8
    .endenum
    ; A5: the copy. D7: the request.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]

    ; It works with a copy of the request.
    move.l [Frame::REQUEST,a6],d7
    lea [Frame::TREE,a6],a5
    move.w #30,[a7]
    move.l d7,-[a7]
    move.l a5,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem GetDrawingArea, GetDrawingArea2
    move.l a5,[a7]
    addi.l #DrawingRequest::CLIP,[a7]
    CallGem SetDrawingArea

    ; When the object becomes selected or loses that, its place is inverted.
    move.w [DrawingRequest::OLD_STATE,a5],d0
    move.w [DrawingRequest::NEW_STATE,a5],d1
    eor.w d1,d0
    and.w #1,d0
    beq DoWriteFileLine
    move.l [DrawingRequest::AREA + Rectangle::WIDTH,a5],-[a7]
    move.l [DrawingRequest::AREA,a5],-[a7]
    move.l #1 << 16 | 7,-[a7]
    move.w #3,-[a7]
    CallGem FillWithPattern
    adda.w #14,a7
    bra DoSetDrawingArea

    ; Otherwise the line is drawn.
    DoWriteFileLine:
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [$1A,a5],-[a7]
    CallNear WriteFileLine
    addq.l #4,a7
    move.w #1,[a7]
    move.l #1 << 16 | 1,-[a7]
    CallGem SetColors, SetColors2
    addq.l #4,a7
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [VdiWordsAddress],-[a7]
    CallGem TextToWords
    addq.l #4,a7
    move.w d0,[Frame::COUNT,a6]
    move.w [Frame::COUNT,a6],[a7]
    move.l [$A,a5],-[a7]
    move.w #3,-[a7]
    CallGem DrawLettersAt, DrawLettersAt2
    addq.l #6,a7
    move.w #1,[a7]
    move.w #3,-[a7]
    clr.w -[a7]
    CallGem SetColors, SetColors2
    addq.l #4,a7
    DoSetDrawingArea:
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem SetDrawingArea
    move.w [8,a5],d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Shows a dialog until one of its buttons ends it, takes it away, and lets the Desktop and the others do what this gave
;; them to do. The button is made normal again.
;; Out: d0 = the button's object
.proc RunDialogBox
    .enum Frame
        LOCALS = -$12
        DESKTOP = -$12
        BUTTON = -$E
        ANSWERS = -$C
        HAPPENED = -$A
        TREE = 8
        FIRST_FIELD = $C
    .endenum
    ; A5: the place for the answers.
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.l [DesktopState],[Frame::DESKTOP,a6]
    move.l [Frame::TREE,a6],[a7]
    CallGem ShowDialog
    move.w [Frame::FIRST_FIELD,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7

    ; Bit 15 is set when the button was clicked twice.
    and.w #$7FFF,d0
    move.w d0,[Frame::BUTTON,a6]
    move.l [Frame::TREE,a6],[a7]
    CallGem HideDialog

    ; With a time of 0 it handles messages while there are any, such as those that ask to draw what the dialog has
    ; covered.
    lea [Frame::ANSWERS,a6],a5
    RepeatUseMessageAddress:
    move.l a5,[a7]
    move.l a5,-[a7]
    move.l a5,-[a7]
    move.l a5,-[a7]
    move.l a5,-[a7]
    move.l a5,-[a7]
    clr.l -[a7]
    movea.l [Frame::DESKTOP,a6],a0
    move.l [DesktopData::MESSAGE_ADDRESS,a0],-[a7]
    clr.w -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.w #GemEvent::MESSAGE | GemEvent::TIMER,-[a7]
    CallGem WaitForEventsAndYield
    adda.w #56,a7
    move.w d0,[Frame::HAPPENED,a6]
    btst #4,[Frame::HAPPENED + 1,a6]
    beq TestHappened
    CallGem HandleMessage
    TestHappened:
    btst #4,[Frame::HAPPENED + 1,a6]
    bne RepeatUseMessageAddress
    move.w [Frame::BUTTON,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    add.l #ScreenObject::STATE,d0
    movea.l d0,a0
    clr.w [a0]
    move.w [Frame::BUTTON,a6],d0
    ReturnGem SAVED_A5
.endproc

;; Shows a dialog that has only one button, and makes this button normal again.
.proc RunDialogWithOneButton
    .enum Frame
        TREE = 8
        BUTTON = $C
    .endenum
    link a6,#-4
    clr.w [a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear RunDialogBox
    addq.l #4,a7
    move.w [Frame::BUTTON,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    add.l #ScreenObject::STATE,d0
    movea.l d0,a0
    clr.w [a0]
    ReturnGem 0
.endproc

;; Counts what is in a folder or on a disk, and puts the numbers of the files and the folders into a dialog.
;; Out: d0 = 1, or 0 when it has failed
.proc CountForDialog
    .enum Frame
        LOCALS = -$10
        RESULT = -$10
        FOLDERS_TEXT = -$E
        FILES_TEXT = -8
        IGNORED = -2
        TREE = 8
        FILES_OBJECT = $C
        FOLDERS_OBJECT = $E
        PATH = $10
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [DesktopState],a5
    clr.l [DesktopData::FILE_COUNT,a5]
    clr.l [DesktopData::FOLDER_COUNT,a5]
    clr.l [DesktopData::BYTE_COUNT,a5]
    move.w #1,[a7]
    CallGem ShowBusy
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    move.l [Frame::PATH,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    clr.l -[a7]
    clr.w -[a7]
    CallGem WorkOnFolder
    adda.w #22,a7
    move.w d0,[Frame::RESULT,a6]
    clr.w [a7]
    CallGem ShowBusy
    tst.w [Frame::RESULT,a6]
    bne StepFolderCount
    clr.w d0
    bra Return

    ; The folder itself isn't counted.
    StepFolderCount:
    subq.l #1,[DesktopData::FOLDER_COUNT,a5]
    clr.w [a7]
    move.w [Frame::FILES_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    pea [Frame::FILES_TEXT,a6]
    pea [DesktopData::FILE_COUNT,a5]
    CallNearest PutIntoDialog
    adda.w #14,a7
    clr.w [a7]
    move.w [Frame::FOLDERS_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    pea [Frame::FOLDERS_TEXT,a6]
    pea [DesktopData::FOLDER_COUNT,a5]
    CallNearest PutIntoDialog
    adda.w #14,a7
    moveq #1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Puts a number or a file's name into a text of a dialog. A number goes to the text's right end.
.proc PutIntoDialog
    .enum Frame
        LOCALS = -$10
        UNUSED = -$10
        DETAILS = -$C
        COUNT = -8
        WIDTH = -6
        FIELD = -4
        VALUE = 8
        TEXT = $C
        TREE = $10
        OBJECT = $14
        IS_NAME = $16
    .endenum
    link a6,#Frame::LOCALS
    tst.w [Frame::IS_NAME,a6]
    beq DoFormatText
    move.l [Frame::TEXT,a6],[a7]
    move.l [Frame::VALUE,a6],-[a7]
    CallGem SplitFileName
    addq.l #4,a7
    move.l [Frame::TEXT,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    BranchOver bra, Return

    ; The text's length less its 0 is the width.
    DoFormatText:
    move.l [Frame::VALUE,a6],[a7]
    move.l #LongFormat,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem FormatText
    addq.l #8,a7
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    add.l #ScreenObject::DETAILS,d0
    movea.l d0,a0
    move.l [a0],[Frame::DETAILS,a6]
    movea.l [Frame::DETAILS,a6],a0
    move.l [a0],[Frame::FIELD,a6]
    movea.l [Frame::DETAILS,a6],a0
    move.w [EditedText::TEXT_BYTES,a0],d0
    subq.w #1,d0
    move.w d0,[Frame::WIDTH,a6]
    move.l [Frame::FIELD,a6],[a7]
    move.w #32,-[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l [Frame::TEXT,a6],[a7]
    CallGem MeasureText
    move.w d0,[Frame::COUNT,a6]
    move.w [Frame::WIDTH,a6],d0
    sub.w [Frame::COUNT,a6],d0
    ext.l d0
    add.l [Frame::FIELD,a6],d0
    move.l d0,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    Return:
    ReturnGem 0
.endproc

;; Puts a file's date, time and size into a dialog.
.proc PutFileDetails
    .enum Frame
        LOCALS = -$1A
        DATE_TEXT = -$1A
        TIME_TEXT = -$12
        SIZE_TEXT = -$A
        TREE = 8
        FILE = $C
        DATE_OBJECT = $10
        TIME_OBJECT = $12
        SIZE_OBJECT = $14
        SIZE = $16
    .endenum
    ; A4: the address of the size.
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    movea.l [Frame::SIZE,a6],a4
    pea [Frame::DATE_TEXT,a6]
    move.w [ListedFile::DATE,a5],-[a7]
    CallNear PutDate
    addq.l #6,a7
    pea [Frame::DATE_TEXT,a6]
    move.w [Frame::DATE_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    pea [Frame::TIME_TEXT,a6]
    move.w [ListedFile::TIME,a5],-[a7]
    CallNear PutTime
    addq.l #6,a7
    pea [Frame::TIME_TEXT,a6]
    move.w [Frame::TIME_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    clr.w [a7]
    move.w [Frame::SIZE_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    pea [Frame::SIZE_TEXT,a6]
    move.l a4,-[a7]
    CallNear PutIntoDialog
    adda.w #14,a7
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Shows what is known of a file or a folder, and lets its name be changed, and for a file whether it is protected.
;; Out: d0 = 1 when something was changed, else 0; also 0 for a new name when changing the attributes then failed
.proc ShowFileInfo
    .enum Frame
        LOCALS = -$24
        TITLE_NUMBER = -$24
        UNUSED = -$22
        TITLE = -$20
        NEW_NAME = -$1C
        FORM_NAME = -$E
        PATH = 8
        FILE = $C
        IS_FOLDER = $10
    .endenum
    ; D7: the dialog's tree. A5: the <ListedFile>. A3: <DesktopData>. D4: where the name starts in the paths. D5:
    ; whether something was changed. D6: the attributes.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    movea.l [DesktopState],a3
    move.l [DesktopData::FILE_TREE,a3],d7
    pea [DesktopData::SOURCE_PATH,a3]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    pea [DesktopData::TARGET_PATH,a3]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7

    ; The pattern at the path's end gives way to the name.
    clr.w d4
    bra TestSourcePath
    RepeatStepPlace:
    addq.w #1,d4
    TestSourcePath:
    movea.l a3,a0
    movea.w d4,a1
    adda.l a1,a0
    cmpi.b #'*',[DesktopData::SOURCE_PATH,a0]
    bne RepeatStepPlace
    tst.w [Frame::IS_FOLDER,a6]
    bne DoPutFolderIntoPath

    ; A file gets its buttons for the attribute, and no numbers of files and folders.
    clr.w [a7]
    move.l #1 << 16 | 1,-[a7]
    move.b [ListedFile::ATTRIBUTES,a5],d0
    ext.w d0
    move.w d0,-[a7]
    move.w #FileDialog::READ_ONLY,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogState
    adda.w #12,a7
    move.w #1,[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.b [ListedFile::ATTRIBUTES,a5],d0
    ext.w d0
    move.w d0,-[a7]
    move.w #FileDialog::READ_WRITE,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogState
    adda.w #12,a7
    move.l #NoFileCount,[a7]
    move.w #FileDialog::FILES,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l #NoFolderCount,[a7]
    move.w #FileDialog::FOLDERS,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #DesktopText::FILE_INFO,[Frame::TITLE_NUMBER,a6]
    move.l [ListedFile::BYTES,a5],[DesktopData::BYTE_COUNT,a3]
    bra DoFindResourceAndYield

    ; A folder has no such buttons, and what is in it is counted.
    DoPutFolderIntoPath:
    movea.l d7,a0
    adda.l #FileDialog::READ_ONLY * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #8,[a0]
    movea.l d7,a0
    adda.l #FileDialog::READ_WRITE * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #8,[a0]
    pea [ListedFile::NAME,a5]
    pea [DesktopData::SOURCE_PATH,a3]
    CallGem PutFolderIntoPath
    addq.l #8,a7
    move.w #DesktopText::FOLDER_INFO,[Frame::TITLE_NUMBER,a6]
    pea [DesktopData::SOURCE_PATH,a3]
    move.l #FileDialog::FILES << 16 | FileDialog::FOLDERS,-[a7]
    move.l d7,-[a7]
    CallNear CountForDialog
    adda.w #12,a7
    tst.w d0
    beq.w Return

    ; The name, the date, the time and the size.
    DoFindResourceAndYield:
    pea [Frame::TITLE,a6]
    move.w [Frame::TITLE_NUMBER,a6],-[a7]
    move.w #TEXT_RESOURCE,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    movea.l #$24,a0
    movea.l [0,a0,d7.l],a0
    move.l [Frame::TITLE,a6],[a0]
    pea [DesktopData::BYTE_COUNT,a3]
    move.l #FileDialog::TIME << 16 | FileDialog::BYTES,-[a7]
    move.w #FileDialog::DATE,-[a7]
    move.l a5,-[a7]
    move.l d7,-[a7]
    CallNear PutFileDetails
    adda.w #18,a7
    move.w #1,[a7]
    move.w #FileDialog::NAME,-[a7]
    move.l d7,-[a7]
    pea [Frame::FORM_NAME,a6]
    pea [ListedFile::NAME,a5]
    CallNear PutIntoDialog
    adda.w #14,a7
    clr.w d5
    clr.w [a7]
    move.l d7,-[a7]
    CallNear RunDialogBox
    addq.l #4,a7
    cmp.w #FileDialog::OK,d0
    bne.w Answer

    ; Another name in the dialog renames the file.
    move.w #1,[a7]
    CallGem ShowBusy
    pea [Frame::NEW_NAME,a6]
    move.w #FileDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    adda.w #10,a7
    move.l a3,d0
    move.w d4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    pea [Frame::FORM_NAME,a6]
    CallGem JoinFileName
    addq.l #4,a7
    move.l a3,d0
    move.w d4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    pea [Frame::NEW_NAME,a6]
    CallGem JoinFileName
    addq.l #4,a7
    move.l a3,d0
    move.w d4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l a3,d0
    move.w d4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne SetAttributes
    pea [DesktopData::TARGET_PATH,a3]
    pea [DesktopData::SOURCE_PATH,a3]
    CallGem CallFrename
    addq.l #8,a7
    cmpi.w #-$24,[GemdosAnswer]
    bne DoCheckGemdosAnswer
    move.w #GEM_NO_ACCESS,[a7]
    CallGem ShowGemdosErrorAndYield
    bra SetAttributes
    DoCheckGemdosAnswer:
    CallGem CheckGemdosAnswer
    move.w d0,d5
    beq SetAttributes
    pea [ListedFile::NAME,a5]
    move.l a3,d0
    move.w d4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7

    ; The attribute from the button <FileDialog::READ_ONLY>.
    SetAttributes:
    move.b [ListedFile::ATTRIBUTES,a5],d6
    ext.w d6
    movea.l d7,a0
    adda.l #$CB,a0
    btst #0,[a0]
    beq TestIsFolder
    or.w #1,d6
    bra TestIsFolder2
    TestIsFolder:
    and.w #$FFFE,d6
    TestIsFolder2:
    tst.w [Frame::IS_FOLDER,a6]
    bne DoShowBusy
    move.w d6,d0
    ext.w d0
    cmp.b [ListedFile::ATTRIBUTES,a5],d0
    beq DoShowBusy
    move.w d6,[a7]
    move.w #1,-[a7]
    pea [DesktopData::TARGET_PATH,a3]
    CallGem CallFattrib
    addq.l #6,a7
    CallGem CheckGemdosAnswer
    move.w d0,d5
    beq DoShowBusy
    move.b d6,[ListedFile::ATTRIBUTES,a5]
    DoShowBusy:
    clr.w [a7]
    CallGem ShowBusy
    move.w d5,d0
    bra Return
    GiveNothing:
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Shows what is known of a disk: its name, what is on it, and how much is free.
;; Out: d0 = 1
.proc ShowDiskInfo
    .enum Frame
        LOCALS = -$3A
        FORM_LABEL = -$3A
        LETTER_TEXT = -$2E
        LABEL = -$2C
        FREE_TEXT = -$20
        USED_TEXT = -$16
        FREE = -8
        TOTAL = -4
        LETTER = 8
    .endenum
    ; D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    move.l [DesktopData::DISK_TREE,a5],d7

    ; All in the root is counted, with all folders.
    move.b [Frame::LETTER + 1,a6],[Frame::LETTER_TEXT,a6]
    clr.b [Frame::LETTER_TEXT + 1,a6]
    move.b [Frame::LETTER_TEXT,a6],[DesktopData::SOURCE_PATH,a5]
    pea [DesktopData::SOURCE_PATH + 1,a5]
    move.l #DiskPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    pea [DesktopData::SOURCE_PATH,a5]
    move.l #DiskDialog::FILES << 16 | DiskDialog::FOLDERS,-[a7]
    move.l d7,-[a7]
    CallNear CountForDialog
    adda.w #12,a7
    tst.w d0
    beq.w Answer
    move.w #1,[a7]
    CallGem ShowBusy
    pea [Frame::FREE,a6]
    pea [Frame::TOTAL,a6]
    move.b [Frame::LETTER + 1,a6],d0
    ext.w d0
    move.w d0,-[a7]
    addi.w #-$40,[a7]
    CallNear MeasureDisk
    adda.w #10,a7
    clr.b [Frame::LABEL,a6]
    pea [Frame::LABEL,a6]
    move.b [Frame::LETTER + 1,a6],d0
    ext.w d0
    move.w d0,-[a7]
    addi.w #-$40,[a7]
    CallGem ReadDiskLabel
    addq.l #6,a7
    pea [Frame::FORM_LABEL,a6]
    pea [Frame::LABEL,a6]
    CallGem SplitFileName
    addq.l #8,a7
    pea [Frame::LETTER_TEXT,a6]
    move.w #DiskDialog::DRIVE,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    pea [Frame::FORM_LABEL,a6]
    move.w #DiskDialog::LABEL,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    clr.w [a7]
    move.w #DiskDialog::USED,-[a7]
    move.l d7,-[a7]
    pea [Frame::USED_TEXT,a6]
    pea [DesktopData::BYTE_COUNT,a5]
    CallNear PutIntoDialog
    adda.w #14,a7
    clr.w [a7]
    move.w #DiskDialog::FREE,-[a7]
    move.l d7,-[a7]
    pea [Frame::FREE_TEXT,a6]
    pea [Frame::FREE,a6]
    CallNear PutIntoDialog
    adda.w #14,a7
    clr.w [a7]
    CallGem ShowBusy
    move.w #DiskDialog::OK,[a7]
    move.l d7,-[a7]
    CallNear RunDialogWithOneButton
    addq.l #4,a7
    Answer:
    moveq #1,d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Shows the dialog with the preferences, and keeps what is chosen.
;; Out: d0 = 1 when the screen's resolution has to change, else 0
.proc ChoosePreferences
    .enum Frame
        LOCALS = -2
        UNUSED = -2
    .endenum
    ; D4: the resolution, or from TOS 1.62 on its object first. D5: the index, or from TOS 1.62 on the object. D6: the
    ; choice. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    movea.l [DesktopState],a5
    move.l [DesktopData::PREFERENCES_TREE,a5],d7
    move.w [DesktopData::ASKS_TO_DELETE,a5],d6
    movea.l d7,a0
    adda.l #PreferencesDialog::ASK_TO_DELETE * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w d6,[a0]
    tst.w d6
    beq SetChoice
    clr.w d0
    bra SetChoice2
    SetChoice:
    moveq #1,d0
    SetChoice2:
    movea.l d7,a1
    adda.l #PreferencesDialog::DELETE_UNASKED * ScreenObject::SIZE + ScreenObject::STATE,a1
    move.w d0,[a1]
    move.w [DesktopData::OVERWRITES,a5],d6
    tst.w d6
    beq SetChoice3
    clr.w d0
    bra SetChoice4
    SetChoice3:
    moveq #1,d0
    SetChoice4:
    movea.l d7,a1
    adda.l #PreferencesDialog::ASK_TO_OVERWRITE * ScreenObject::SIZE + ScreenObject::STATE,a1
    move.w d0,[a1]
    movea.l d7,a0
    adda.l #PreferencesDialog::OVERWRITE_UNASKED * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w d6,[a0]
    move.w [DesktopData::ASKS_TO_COPY,a5],d6
    movea.l d7,a0
    adda.l #PreferencesDialog::ASK_TO_COPY * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w d6,[a0]
    tst.w d6
    beq SetIndex
    clr.w d0
    bra SetIndex2
    SetIndex:
    moveq #1,d0
    SetIndex2:
    movea.l d7,a1
    adda.l #PreferencesDialog::COPY_UNASKED * ScreenObject::SIZE + ScreenObject::STATE,a1
    move.w d0,[a1]

    ; The resolutions: on a monochrome monitor only the high one can be chosen, and on another one only the two others.
    .if TOS_VERSION >= $162
    moveq #PreferencesDialog::LOW,d5
    bra TestIndex
    RepeatClearState:
    movea.l d7,a0
    move.w d5,d1
    .else
    clr.w d5
    bra TestIndex
    RepeatClearState:
    movea.l d7,a0
    move.w d5,d1
    add.w #PreferencesDialog::LOW,d1
    .endif
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    addq.w #1,d5
    .if TOS_VERSION >= $162
    TestIndex:
    cmp.w #PreferencesDialog::HIGH,d5
    ble RepeatClearState
    move.w [NextResolution],d0
    bra ChooseResolution
    IsLow:
    moveq #PreferencesDialog::LOW,d4
    bra RefuseHigh
    IsMedium:
    moveq #PreferencesDialog::MEDIUM,d4
    RefuseHigh:
    movea.l d7,a0
    adda.l #PreferencesDialog::HIGH * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #8,[a0]
    bra SetResolution
    IsHigh:
    moveq #PreferencesDialog::HIGH,d4
    movea.l d7,a0
    adda.l #PreferencesDialog::LOW * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #8,[a0]
    movea.l d7,a0
    adda.l #PreferencesDialog::MEDIUM * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #8,[a0]
    bra SetResolution
    ChooseResolution:
    cmp.w #GemResolution::LOW,d0
    beq IsLow
    cmp.w #GemResolution::MEDIUM,d0
    beq IsMedium
    cmp.w #GemResolution::HIGH,d0
    beq IsHigh
    SetResolution:
    movea.l d7,a0
    move.w d4,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    move.w #1,[a0]
    .else
    TestIndex:
    cmp.w #3,d5
    blt RepeatClearState
    move.w #GET_RESOLUTION_CALL,[a7]
    CallGem AskXbios
    move.w d0,d4
    cmp.w #2,d4
    beq SetResolution
    movea.l d7,a0
    adda.l #PreferencesDialog::HIGH * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #8,[a0]
    bra SetResolution2
    SetResolution:
    movea.l d7,a0
    adda.l #PreferencesDialog::LOW * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #8,[a0]
    movea.l d7,a0
    adda.l #PreferencesDialog::MEDIUM * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #8,[a0]
    SetResolution2:
    move.w [NextResolution],d4
    subq.w #2,d4
    movea.l d7,a0
    move.w d4,d1
    add.w #PreferencesDialog::LOW,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    move.w #1,[a0]
    .endif
    clr.w [a7]
    move.l d7,-[a7]
    CallNear RunDialogBox
    addq.l #4,a7
    cmp.w #PreferencesDialog::OK,d0
    bne Answer

    ; The choices are kept when the button is `OK`.
    move.w #PreferencesDialog::DELETE_UNASKED,[a7]
    move.w #PreferencesDialog::ASK_TO_DELETE,-[a7]
    move.l d7,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    move.w d0,[DesktopData::ASKS_TO_DELETE,a5]
    move.w #PreferencesDialog::COPY_UNASKED,[a7]
    move.w #PreferencesDialog::ASK_TO_COPY,-[a7]
    move.l d7,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    move.w d0,[DesktopData::ASKS_TO_COPY,a5]
    move.w #PreferencesDialog::OVERWRITE_UNASKED,[a7]
    move.w #PreferencesDialog::ASK_TO_OVERWRITE,-[a7]
    move.l d7,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    tst.w d0
    beq SetOverwrites
    clr.w d0
    bra SetOverwrites2
    SetOverwrites:
    moveq #1,d0
    SetOverwrites2:
    move.w d0,[DesktopData::OVERWRITES,a5]
    move.w #3,[a7]
    move.w #PreferencesDialog::LOW,-[a7]
    move.l d7,-[a7]
    CallGem FindSelected, FindSelected2
    addq.l #6,a7
    move.w d0,d4
    .if TOS_VERSION >= $162
    addq.w #1,d4
    move.w d4,[a7]
    CallGem SetNextResolution
    .else
    addq.w #2,d4
    move.w d4,[a7]
    CallGem SetNextResolution
    .endif
    tst.w d0
    beq Answer
    moveq #1,d0
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Tells how large a disk is and how much of it is free, in bytes.
;; Out: d0 = 1
.proc MeasureDisk
    .enum Frame
        LOCALS = -$18
        UNUSED = -$18
        CLUSTER_BYTES = -$14
        FREE_CLUSTERS = -$10
        CLUSTERS = -$C
        SECTOR_BYTES = -8
        CLUSTER_SECTORS = -4
        DRIVE = 8
        TOTAL = $A
        FREE = $E
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::DRIVE,a6],[a7]
    pea [Frame::FREE_CLUSTERS,a6]
    move.w #GEMDOS_DFREE,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    move.l [Frame::SECTOR_BYTES,a6],-[a7]
    move.l [Frame::CLUSTER_SECTORS,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,[Frame::CLUSTER_BYTES,a6]
    move.l [Frame::CLUSTER_BYTES,a6],-[a7]
    move.l [Frame::CLUSTERS,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    movea.l [Frame::TOTAL,a6],a0
    move.l [a7]+,[a0]
    move.l [Frame::CLUSTER_BYTES,a6],-[a7]
    move.l [Frame::FREE_CLUSTERS,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    movea.l [Frame::FREE,a6],a0
    move.l [a7]+,[a0]
    moveq #1,d0
    ReturnGem 0
.endproc

;; Shows the dialog for a drive's icon. A letter without an icon makes a new one next to this one, and the letter of
;; another icon gives that one the name.
;; Out: d0 = 1 when the desktop's icons have changed, else 0. By a fault it is also 0 when another icon got this one's
;;   name as it was.
.proc InstallDrive
    .enum Frame
        LOCALS = -$22
        BUTTON = -$22
        NEW_NAME = -$20
        NEW_LETTER = -$12
        OLD_NAME = -$10
        LETTER_TEXT = -2
        ITEM = 8
    .endenum
    ; D7: the dialog's tree. A5: the drive's <InstalledItem>. A3: another one that is looked at. A4: a new one. D5:
    ; whether the letter in the dialog has an icon. D6: what is returned.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::ITEM,a6],a5
    movea.l [DesktopState],a0
    move.l [DesktopData::DRIVE_TREE,a0],d7
    move.w [InstalledItem::LETTER,a5],d0
    move.b d0,[Frame::LETTER_TEXT,a6]
    clr.b [Frame::LETTER_TEXT + 1,a6]
    pea [Frame::OLD_NAME,a6]
    move.l [InstalledItem::NAME,a5],-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    pea [Frame::LETTER_TEXT,a6]
    move.w #DriveDialog::LETTER,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    pea [Frame::OLD_NAME,a6]
    move.w #DriveDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    clr.w d6
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    move.w d0,[Frame::BUTTON,a6]
    pea [Frame::NEW_LETTER,a6]
    move.w #DriveDialog::LETTER,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    adda.w #10,a7
    pea [Frame::NEW_NAME,a6]
    move.w #DriveDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    adda.w #10,a7
    cmpi.w #DriveDialog::CANCEL,[Frame::BUTTON,a6]
    bne TestNewLetter
    clr.w d0
    bra.w Return

    ; Without a letter nothing happens. A small `c` is the cartridge.
    TestNewLetter:
    cmpi.b #' ',[Frame::NEW_LETTER,a6]
    beq Skip
    tst.b [Frame::NEW_LETTER,a6]
    bne TestNewLetter2
    Skip:
    clr.w d0
    bra.w Return
    TestNewLetter2:
    cmpi.b #'c',[Frame::NEW_LETTER,a6]
    beq TestLetterText
    move.b [Frame::NEW_LETTER,a6],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.b d0,[Frame::NEW_LETTER,a6]

    ; The icon with the letter.
    TestLetterText:
    move.b [Frame::NEW_LETTER,a6],d0
    ext.w d0
    cmp.b [Frame::LETTER_TEXT,a6],d0
    beq SetIsKnown
    movea.l [DesktopState],a0
    movea.l [DesktopData::FIRST_INSTALLED,a0],a3
    clr.w d5
    bra UseRepeatTestNewLetter2
    RepeatTestNewLetter:
    move.w [InstalledItem::LETTER,a3],d0
    move.b [Frame::NEW_LETTER,a6],d1
    ext.w d1
    cmp.w d1,d0
    bne UseRepeatTestNewLetter
    moveq #1,d5
    movea.l a3,a5
    bra Skip2
    bra UseRepeatTestNewLetter2
    UseRepeatTestNewLetter:
    movea.l [a3],a3
    UseRepeatTestNewLetter2:
    move.l a3,d0
    bne RepeatTestNewLetter
    Skip2:
    bra TestButton
    SetIsKnown:
    moveq #1,d5

    ; <DriveDialog::REMOVE> takes the icon with the letter in the dialog away, which can be another one than this.
    ; Without one nothing happens.
    TestButton:
    cmpi.w #DriveDialog::REMOVE,[Frame::BUTTON,a6]
    bne TestIsKnown
    tst.w d5
    beq Skip3
    move.l a5,[a7]
    CallGem FreeItemRecord
    Skip3:
    move.w d5,d0
    bra.w Return
    bra.w Return
    TestIsKnown:
    tst.w d5
    bne.w SetLetter

    ; A new icon, one place of the grid beside the other one, on the side with more room, and below it. A height is
    ; chosen by the room as well, but it is then replaced.
    moveq #1,d6
    clr.w [a7]
    CallGem TakeItemRecord
    movea.l d0,a4
    move.l a4,d0
    beq.w DoShowDesktopAlert
    move.w [InstalledItem::FLAGS,a5],[InstalledItem::FLAGS,a4]
    cmpi.b #'c',[Frame::NEW_LETTER,a6]
    beq SetKind
    moveq #2,d0
    bra SetKind2
    SetKind:
    moveq #4,d0
    SetKind2:
    move.w d0,[InstalledItem::KIND,a4]
    move.w [InstalledItem::ITEM,a5],[InstalledItem::ITEM,a4]
    move.w [InstalledItem::ICON,a5],[InstalledItem::ICON,a4]
    move.w #-1,[InstalledItem::DOCUMENT_ICON,a4]
    move.w [GemScreenWidth],d0
    ext.l d0
    divs #2,d0
    cmp.w [InstalledItem::X,a5],d0
    ble SetX
    movea.l [DesktopState],a0
    move.w [DesktopData::GRID_WIDTH,a0],d0
    add.w [InstalledItem::X,a5],d0
    move.w d0,[InstalledItem::X,a4]
    bra SetY
    SetX:
    move.w [InstalledItem::X,a5],d0
    movea.l [DesktopState],a1
    move.w [DesktopData::GRID_WIDTH,a1],d1
    sub.w d1,d0
    move.w d0,[InstalledItem::X,a4]
    SetY:
    move.w [GemScreenHeight],d0
    sub.w [BoxHeight],d0
    ext.l d0
    divs #2,d0
    cmp.w [InstalledItem::Y,a5],d0
    ble SetY2
    movea.l [DesktopState],a0
    move.w [DesktopData::GRID_HEIGHT,a0],d0
    add.w [InstalledItem::Y,a5],d0
    move.w d0,[InstalledItem::Y,a4]
    bra SetNameRow
    SetY2:
    move.w [InstalledItem::Y,a5],d0
    movea.l [DesktopState],a1
    move.w [DesktopData::GRID_HEIGHT,a1],d1
    sub.w d1,d0
    move.w d0,[InstalledItem::Y,a4]
    SetNameRow:
    movea.l [DesktopState],a0
    move.w [DesktopData::ICON_HEIGHT,a0],d0
    add.w [InstalledItem::Y,a5],d0
    move.w d0,[InstalledItem::Y,a4]
    pea [InstalledItem::Y,a4]
    pea [InstalledItem::X,a4]
    move.l [InstalledItem::X,a4],-[a7]
    CallGem PlaceInGrid
    adda.w #12,a7
    movea.l a4,a5
    bra SetLetter
    DoShowDesktopAlert:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::NO_MORE_ICONS,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra Return

    ; The name and the letter. The `@` tells <ReadNameAt> where the name ends.
    SetLetter:
    move.b [Frame::NEW_LETTER,a6],d0
    ext.w d0
    move.w d0,[InstalledItem::LETTER,a5]
    pea [Frame::OLD_NAME,a6]
    pea [Frame::NEW_NAME,a6]
    CallGem IsSameText
    addq.l #8,a7
    tst.w d0
    bne DoMeasureText
    moveq #1,d6
    DoMeasureText:
    move.l a6,[a7]
    addi.l #Frame::NEW_NAME,[a7]
    CallGem MeasureText
    ext.l d0
    add.l a6,d0
    movea.l d0,a0
    move.b #'@',[-$20,a0]
    pea [InstalledItem::NAME,a5]
    pea [Frame::NEW_NAME,a6]
    CallGem ReadNameAt
    addq.l #8,a7
    move.w d6,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Shows the dialog for a program: how it is started, which documents it opens, and whether it starts with the system.
;; Out: d0 = 1, also when nothing was changed, or 0 for Cancel or when there is no record left
.proc InstallProgram
    .enum Frame
        LOCALS = -$BC
        PATH_END = -$BC
        DESKTOP = -$B8
        MODE = -$B4
        WINDOW = -$B2
        PATH = -$AE
        STARTED_ITSELF = -$34
        IS_GENERAL = -$32
        CHOICE = -$30
        RESULT = -$2E
        FLAGS = -$2C
        OLD_FLAGS = -$2A
        BUTTON = -$28
        PATTERN = -$22
        NEW_KIND = -$14
        OLD_KIND = -$10
        FORM_NAME = -$C
        NAME = 8
        ITEM = $C
    .endenum
    ; D7: the dialog's tree. A5: the program's <InstalledItem>, or the general one whose pattern its name fits. A4: a
    ; new one. A3: what follows the point in its documents' names.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::ITEM,a6],a5
    move.l [DesktopState],[Frame::DESKTOP,a6]

    ; A record whose pattern starts with `*` or `?`, such as `*.PRG`, is the general one for the programs of a kind.
    movea.l [Frame::DESKTOP,a6],a0
    move.l [DesktopData::PROGRAM_TREE,a0],d7
    movea.l [InstalledItem::NAME,a5],a0
    cmpi.b #'*',[a0]
    beq SetIsGeneral
    movea.l [InstalledItem::NAME,a5],a0
    cmpi.b #'?',[a0]
    beq SetIsGeneral
    clr.w d0
    bra SetIsGeneral2
    SetIsGeneral:
    moveq #1,d0
    SetIsGeneral2:
    move.w d0,[Frame::IS_GENERAL,a6]

    ; The name, and what follows the point in the documents' names.
    pea [Frame::FORM_NAME,a6]
    move.l [Frame::NAME,a6],-[a7]
    CallGem SplitFileName
    addq.l #8,a7
    movea.l [InstalledItem::DOCUMENT,a5],a3
    move.w #'.',[a7]
    move.l a3,-[a7]
    CallGem FindCharacter
    addq.l #4,a7
    movea.l d0,a3
    cmpi.b #'.',[a3]
    bne DoCopyTextToEnd
    addq.l #1,a3
    DoCopyTextToEnd:
    pea [Frame::OLD_KIND,a6]
    move.l a3,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    pea [Frame::FORM_NAME,a6]
    move.w #ProgramDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7
    pea [Frame::OLD_KIND,a6]
    move.w #ProgramDialog::DOCUMENTS,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    adda.w #10,a7

    ; The button for how it is started.
    move.w [InstalledItem::FLAGS,a5],[Frame::OLD_FLAGS,a6]
    btst #0,[InstalledItem::FLAGS + 1,a5] ; <ItemFlag::USES_GEM>
    beq TestFlags
    movea.l d7,a0
    adda.l #ProgramDialog::USES_GEM * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #1,[a0]
    bra DoFindDesktopWindow2
    TestFlags:
    btst #3,[InstalledItem::FLAGS + 1,a5] ; <ItemFlag::TAKES_PARAMETERS>
    beq DoFindDesktopWindow
    movea.l d7,a0
    adda.l #ProgramDialog::PARAMETERS * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #1,[a0]
    bra DoFindDesktopWindow2
    DoFindDesktopWindow:
    movea.l d7,a0
    adda.l #ProgramDialog::TOS * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #1,[a0]

    ; The program's path is that of the window with its name: the title from its second character on, without the
    ; pattern.
    DoFindDesktopWindow2:
    movea.l [Frame::DESKTOP,a6],a0
    move.w [DesktopData::WINDOW,a0],[a7]
    CallGem FindDesktopWindow
    move.l d0,[Frame::WINDOW,a6]
    move.w #' ',[a7]
    pea [Frame::PATH,a6]
    move.l [Frame::WINDOW,a6],-[a7]
    addi.l #DesktopWindow::TITLE + 1,[a7]
    CallGem CopyTextUpTo
    addq.l #8,a7
    move.l d0,[Frame::PATH_END,a6]
    movea.l [Frame::PATH_END,a6],a0
    clr.b [a0]
    pea [Frame::PATTERN,a6]
    pea [Frame::FORM_NAME,a6]
    CallGem JoinFileName
    addq.l #8,a7
    movea.l [Frame::PATH_END,a6],a0
    cmpi.b #BACKSLASH,[-1,a0]
    bne ClearStartedItself
    pea [Frame::PATH,a6]
    pea [Frame::PATTERN,a6]
    CallGem AppendText
    addq.l #8,a7
    ClearStartedItself:
    clr.w [Frame::STARTED_ITSELF,a6]
    movea.l d7,a0
    adda.l #ProgramDialog::AUTO * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    movea.l d7,a0
    adda.l #ProgramDialog::NORMAL * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]

    ; Whether this program is the one that starts with the system, by the path. A fault: the path stays when `Normal`
    ; was chosen, so the dialog shows `Auto` again after that.
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::AUTO_START + 3,[a7]
    pea [Frame::PATH,a6]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq DoRunDialogBox
    movea.l d7,a0
    adda.l #ProgramDialog::AUTO * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #1,[a0]
    move.w #1,[Frame::STARTED_ITSELF,a6]
    bra DoRunDialogBox2
    DoRunDialogBox:
    movea.l d7,a0
    adda.l #ProgramDialog::NORMAL * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #1,[a0]
    DoRunDialogBox2:
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    move.w d0,[Frame::BUTTON,a6]
    move.w #1,[Frame::RESULT,a6]
    pea [Frame::NEW_KIND,a6]
    move.w #ProgramDialog::DOCUMENTS,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    adda.w #10,a7
    move.w #3,[a7]
    move.w #ProgramDialog::USES_GEM,-[a7]
    move.l d7,-[a7]
    CallGem FindSelected, FindSelected2
    addq.l #6,a7
    move.w d0,[Frame::CHOICE,a6]

    ; The buttons give the flags. <ProgramDialog::USES_GEM>, the first, also gives the mode `1` for the start with the
    ; system.
    move.b #'0',[Frame::MODE,a6]
    move.w [Frame::CHOICE,a6],d0
    bra TestIt
    RepeatSetFlags:
    move.w #ItemFlag::USES_GEM | ItemFlag::IS_GEM_PROGRAM,[Frame::FLAGS,a6]
    move.b #'1',[Frame::MODE,a6]
    bra ClearState
    RepeatClearFlags:
    clr.w [Frame::FLAGS,a6]
    bra ClearState
    RepeatSetFlags2:
    move.w #ItemFlag::TAKES_PARAMETERS,[Frame::FLAGS,a6]
    bra ClearState
    TestIt:
    tst.w d0
    beq RepeatSetFlags
    cmp.w #1,d0
    beq RepeatClearFlags
    cmp.w #2,d0
    beq RepeatSetFlags2

    ; The button becomes normal again.
    ClearState:
    movea.l d7,a0
    move.w [Frame::CHOICE,a6],d1
    add.w #ProgramDialog::USES_GEM,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    cmpi.w #ProgramDialog::CANCEL,[Frame::BUTTON,a6]
    bne TestButton
    clr.w d0
    bra.w Return

    ; <ProgramDialog::REMOVE> forgets the program, but not the general record.
    TestButton:
    cmpi.w #ProgramDialog::REMOVE,[Frame::BUTTON,a6]
    bne TestOldFlags
    tst.w [Frame::STARTED_ITSELF,a6]
    beq TestIsGeneral
    movea.l [Frame::DESKTOP,a6],a0
    clr.b [DesktopData::AUTO_START,a0]
    movea.l [Frame::DESKTOP,a6],a0
    clr.b [DesktopData::AUTO_START + 3,a0]
    TestIsGeneral:
    tst.w [Frame::IS_GENERAL,a6]
    bne Skip
    move.l a5,[a7]
    CallGem FreeItemRecord
    Skip:
    bra.w Answer
    bra.w Answer
    TestOldFlags:
    btst #4,[Frame::OLD_FLAGS + 1,a6]
    beq DoIsSameText
    ori.w #ItemFlag::KEEPS_COMMAND,[Frame::FLAGS,a6]
    DoIsSameText:
    pea [Frame::NEW_KIND,a6]
    pea [Frame::OLD_KIND,a6]
    CallGem IsSameText
    addq.l #8,a7
    tst.w d0
    beq TestIsGeneral2
    move.w [Frame::OLD_FLAGS,a6],d0
    cmp.w [Frame::FLAGS,a6],d0
    beq.w TestIt2

    ; A new record instead of the general one, if something has changed.
    TestIsGeneral2:
    tst.w [Frame::IS_GENERAL,a6]
    BranchOver beq, SetFlags
    move.w #1,[a7]
    CallGem TakeItemRecord
    movea.l d0,a4
    move.l a4,d0
    beq DoShowDesktopAlert
    clr.w [InstalledItem::KIND,a4]
    move.w #-1,[InstalledItem::ITEM,a4]
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    CallGem MeasureText
    ext.l d0
    add.l a6,d0
    movea.l d0,a0
    move.b #'@',[-$AE,a0]
    pea [InstalledItem::NAME,a4]
    pea [Frame::PATH,a6]
    CallGem ReadNameAt
    addq.l #8,a7
    movea.l d0,a0
    clr.b [-1,a0]
    move.w #IconNumber::PROGRAM,[InstalledItem::ICON,a4]
    move.w #IconNumber::FILE,[InstalledItem::DOCUMENT_ICON,a4]
    clr.w [InstalledItem::LETTER,a4]
    clr.w [InstalledItem::X,a4]
    clr.w [InstalledItem::Y,a4]
    movea.l a4,a5
    bra SetFlags
    DoShowDesktopAlert:
    clr.l [a7]
    move.l #1 << 16 | DesktopText::NO_MORE_PROGRAMS,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    clr.w d0
    bra.w Return

    ; The record gets the flags and the pattern of the documents, `*.` and the three characters.
    SetFlags:
    move.w [Frame::FLAGS,a6],[InstalledItem::FLAGS,a5]
    tst.b [Frame::NEW_KIND,a6]
    beq ClearPattern
    pea [Frame::PATTERN,a6]
    move.l #AllFilesPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #8,a7
    pea [Frame::PATTERN + 2,a6]
    pea [Frame::NEW_KIND,a6]
    CallGem CopyTextToEnd
    addq.l #8,a7
    bra DoMeasureText
    ClearPattern:
    clr.b [Frame::PATTERN,a6]
    DoMeasureText:
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem MeasureText
    ext.l d0
    add.l a6,d0
    movea.l d0,a0
    move.b #'@',[-$22,a0]
    pea [InstalledItem::DOCUMENT,a5]
    pea [Frame::PATTERN,a6]
    CallGem ReadNameAt
    addq.l #8,a7

    ; The start with the system.
    TestIt2:
    movea.l d7,a0
    adda.l #$83,a0
    btst #0,[a0]
    beq ClearAutoStart
    movea.l [Frame::DESKTOP,a6],a0
    move.b #'0',[DesktopData::AUTO_START,a0]
    movea.l [Frame::DESKTOP,a6],a0
    move.b [Frame::MODE,a6],[DesktopData::AUTO_START + 1,a0]
    movea.l [Frame::DESKTOP,a6],a0
    move.b #' ',[DesktopData::AUTO_START + 2,a0]
    move.l [Frame::DESKTOP,a6],[a7]
    addi.l #DesktopData::AUTO_START + 3,[a7]
    pea [Frame::PATH,a6]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra Answer
    ClearAutoStart:
    movea.l [Frame::DESKTOP,a6],a0
    clr.b [DesktopData::AUTO_START,a0]
    Answer:
    move.w [Frame::RESULT,a6],d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
