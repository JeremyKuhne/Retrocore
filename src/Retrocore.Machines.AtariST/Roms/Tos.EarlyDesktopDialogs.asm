; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE DESKTOP'S DIALOGS
;;
;; Numbers, times and dates as text, and the dialogs that show what a file, a folder or a disk is.
;; Tos.DesktopDialogs.asm has the later versions'. Tos.asm describes the system as a whole.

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
    move.l a6,[a7]
    addq.l #Frame::NUMBER,[a7]
    move.l #NumberFormat,-[a7]
    cmpi.w #9,[Frame::NUMBER,a6]
    bls DoFormatText
    move.l a5,-[a7]
    bra DoFormatText2
    DoFormatText:
    move.l a5,-[a7]
    addq.l #1,[a7]
    DoFormatText2:
    CallGem FormatText
    addq.l #8,a7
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
    and.w #HOUR_BITS,d5
    moveq #11,d0
    asr.w d0,d5
    and.w #HOUR_BITS >> 11 & $1F,d5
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
    bne IsMorning
    moveq #12,d5
    IsMorning:
    clr.w d6
    DoPutTwoDigits:
    move.l a5,[a7]
    move.w d5,-[a7]
    CallGem PutTwoDigits
    addq.l #2,a7
    move.l a5,[a7]
    addq.l #2,[a7]
    move.w d7,d0
    and.w #MINUTE_BITS,d0
    lsr.w #5,d0
    move.w d0,-[a7]
    andi.w #$3F,[a7]
    CallGem PutTwoDigits
    addq.l #2,a7
    move.l a5,[a7]
    addq.l #4,[a7]
    tst.w d6
    beq DoCopyTextToEnd
    move.l #AfternoonText,-[a7]
    bra PutHalfOfDay
    DoCopyTextToEnd:
    move.l #MorningText,-[a7]
    PutHalfOfDay:
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Writes a file's date as six digits: the month, the day, and the year without its century.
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
    move.w [Frame::DATE,a6],d0
    and.w #$1E0,d0
    lsr.w #5,d0
    move.w d0,-[a7]
    CallGem PutTwoDigits
    addq.l #2,a7
    move.l a5,[a7]
    addq.l #2,[a7]
    move.w [Frame::DATE,a6],-[a7]
    andi.w #$1F,[a7]
    CallGem PutTwoDigits
    addq.l #2,a7
    move.l a5,[a7]
    addq.l #4,[a7]
    move.w [Frame::DATE,a6],d0
    moveq #9,d1
    lsr.w d1,d0
    and.w #$7F,d0
    add.w #80,d0
    swap d0
    clr.w d0
    swap d0
    divu #100,d0
    swap d0
    move.w d0,-[a7]
    CallGem PutTwoDigits
    addq.l #2,a7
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
    ; D7: the address of the file's attributes, time, date, size and name, as `Fsfirst` tells them. A5: the line. A4:
    ; its next character. A3: the next character to copy.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    move.l [Frame::FILE,a6],d7
    movea.l [Frame::LINE,a6],a5
    move.w #23,[a7]
    move.l d7,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::ATTRIBUTES,[a7]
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
    moveq #' ',d0
    TestGemScreenWidth2:
    move.b d0,[a4]+
    cmpi.w #320,[GemScreenWidth]
    beq Skip
    move.b #' ',[a4]+
    Skip:
    bra TestName
    RepeatTestIt:
    move.b [a3]+,[a4]+
    TestName:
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
    beq HasExtension
    addq.l #1,a3
    HasExtension:
    bra TestExtension
    RepeatTestIt2:
    move.b [a3]+,[a4]+
    TestExtension:
    tst.b [a3]
    bne RepeatTestIt2

    ; The size ends 8 columns after column 13 of the low resolution, or 16 of the others, and a folder has none.
    cmpi.w #320,[GemScreenWidth]
    bne SetColumn3
    moveq #$D,d0
    bra SetColumn4
    SetColumn3:
    moveq #16,d0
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
    move.l a6,[a7]
    addi.l #Frame::BYTES,[a7]
    move.l #SizeFormat,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::SIZE_TEXT,[a7]
    CallGem FormatText
    addq.l #8,a7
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
    bra TestSize
    RepeatTestIt3:
    move.b [a3]+,[a4]+
    TestSize:
    tst.b [a3]
    bne RepeatTestIt3
    move.b #' ',[a4]+

    ; The date with two `-`.
    cmpi.w #320,[GemScreenWidth]
    beq DoPutDate
    move.b #' ',[a4]+
    DoPutDate:
    move.l a6,[a7]
    addi.l #Frame::DATE_TEXT,[a7]
    move.w [Frame::DATE,a6],-[a7]
    CallGem PutDate
    addq.l #2,a7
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
    move.l a6,[a7]
    addi.l #Frame::TIME_TEXT,[a7]
    move.w [Frame::TIME,a6],-[a7]
    CallGem PutTime
    addq.l #2,a7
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
    move.l a6,-[a7]
    addi.l #Frame::HALF_OF_DAY,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    addq.l #3,a4
    move.l a4,d0
    sub.l a5,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.if TOS_VERSION < $102

;; Draws a file's line of text for <DrawFileLine>.
;; In: a7 = the stack, with the return address and what a <DrawingRequest> has up to its rectangle, and its argument
;; Out: d0 = the object's new state
;; Uses: d1-d2, a0-a2
.proc DrawFileText
    .enum Frame
        LOCALS = -6
        COUNT = -2
        TREE = 8
        OBJECT = $C
        OLD_STATE = $E
        NEW_STATE = $10
        X = $12
        Y = $14
        WIDTH = $16
        HEIGHT = $18
        PARAMETER = $1A
    .endenum
    link a6,#Frame::LOCALS

    ; When the object becomes selected or loses that, its place is inverted.
    move.w [Frame::OLD_STATE,a6],d0
    move.w [Frame::NEW_STATE,a6],d1
    eor.w d1,d0
    and.w #1,d0
    beq DrawIt
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #7,-[a7]
    move.w #1,-[a7]
    move.w #3,-[a7]
    CallGem FillWithPattern
    adda.l #12,a7
    bra Return

    ; Otherwise the line is drawn.
    DrawIt:
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [Frame::PARAMETER,a6],-[a7]
    CallGem WriteFileLine
    addq.l #4,a7
    move.w #1,[a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    CallGem SetColors
    addq.l #4,a7
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [VdiWordsAddress],-[a7]
    CallGem TextToWords
    addq.l #4,a7
    move.w d0,[Frame::COUNT,a6]
    move.w [Frame::COUNT,a6],[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #NORMAL_FONT,-[a7]
    CallGem DrawLettersAt
    addq.l #6,a7
    move.w #1,[a7]
    move.w #3,-[a7]
    clr.w -[a7]
    CallGem SetColors
    addq.l #4,a7
    Return:
    move.w [Frame::NEW_STATE,a6],d0
    ReturnGem 0
.endproc

.else

;; Draws a file's line of text for <DrawFileLine>.
;; In: a7 = the stack, with the return address and what a <DrawingRequest> has up to its rectangle, and its argument
;; Out: d0 = the object's new state
;; Uses: d1-d2, a0-a2
.proc DrawFileText
    .enum Frame
        LOCALS = -6
        COUNT = -2
        TREE = 8
        OBJECT = $C
        OLD_STATE = $E
        NEW_STATE = $10
        X = $12
        WIDTH = $16
        PARAMETER = $1A
    .endenum
    link a6,#Frame::LOCALS

    ; When the object becomes selected or loses that, its place is inverted.
    move.w [Frame::OLD_STATE,a6],d0
    move.w [Frame::NEW_STATE,a6],d1
    eor.w d1,d0
    and.w #1,d0
    beq DrawIt
    move.l [Frame::WIDTH,a6],-[a7]
    move.l [Frame::X,a6],-[a7]
    move.l #1 << 16 | 7,-[a7]
    move.w #3,-[a7]
    CallGem FillWithPattern
    adda.l #14,a7
    bra Return

    ; Otherwise the line is drawn.
    DrawIt:
    move.l [DesktopState],[a7]
    addi.l #DesktopData::TEXT,[a7]
    move.l [Frame::PARAMETER,a6],-[a7]
    CallGem WriteFileLine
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
    move.l [Frame::X,a6],-[a7]
    move.w #NORMAL_FONT,-[a7]
    CallGem DrawLettersAt, DrawLettersAt2
    addq.l #6,a7
    move.w #1,[a7]
    move.w #3,-[a7]
    clr.w -[a7]
    CallGem SetColors, SetColors2
    addq.l #4,a7
    Return:
    move.w [Frame::NEW_STATE,a6],d0
    ReturnGem 0
.endproc

.endif

;; Draws a file's line of text in a window, as the routine of an <OwnDrawing>.
;; In: a7 = the stack, with the return address and the address of the <DrawingRequest>
;; Out: d0 = the object's new state
;; Uses: d1-d2, a0-a2
.proc DrawFileLine
    .enum Frame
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
    link a6,#-$26
    movem.l d5-d7,-[a7]

    ; It works with a copy of the request.
    move.l [Frame::REQUEST,a6],d7
    move.w #30,[a7]
    move.l d7,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::TREE,[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem GetDrawingArea, GetDrawingArea2
    move.l a6,[a7]
    addi.l #Frame::CLIP,[a7]
    CallGem SetDrawingArea
    move.l [Frame::PARAMETER,a6],[a7]
    .if TOS_VERSION < $102
    move.w [Frame::AREA + 6,a6],-[a7]
    move.w [Frame::AREA + 4,a6],-[a7]
    move.w [Frame::AREA + 2,a6],-[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.w [Frame::NEW_STATE,a6],-[a7]
    move.w [Frame::OLD_STATE,a6],-[a7]
    .else
    move.l [Frame::AREA + 4,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    move.l [Frame::OLD_STATE,a6],-[a7]
    .endif
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawFileText
    adda.l #18,a7
    move.w d0,d6
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem SetDrawingArea
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

.if TOS_VERSION < $102

;; Shows a dialog until one of its buttons ends it, and takes it away.
;; In: a7 = the stack, with the return address, the dialog's tree, and the first field to type into, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc RunDialogBox
    .enum Frame
        DESKTOP = -$10
        LOCALS = -$C
        HAPPENED = -$A
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        TREE = 8
        FIELD = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH - 2,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    move.w [Frame::FIELD,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #3,-[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    moveq #1,d0
    ReturnGem 0
.endproc

.else

;; Shows a dialog until one of its buttons ends it, takes it away, and lets the Desktop and the others do what this gave
;; them to do.
;; In: a7 = the stack, with the return address, the dialog's tree, and the first field to type into, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc RunDialogBox
    .enum Frame
        LOCALS = -$14
        DESKTOP = -$10
        IGNORED = -$C
        HAPPENED = -$A
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        TREE = 8
        FIELD = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [DesktopState],[Frame::DESKTOP,a6]
    move.l a6,[a7]
    subq.l #-Frame::HEIGHT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::X,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem CenterDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.w -[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    move.w [Frame::FIELD,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.w #3,-[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    NextMessage:
    move.l a6,[a7]

    ; With a time of 0 it handles messages while there are any, such as those that ask to draw what the dialog has
    ; covered.
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::IGNORED,[a7]
    clr.l -[a7]
    movea.l [Frame::DESKTOP,a6],a0
    move.l [DesktopData::MESSAGE_ADDRESS,a0],-[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    clr.w -[a7]
    move.w #GemEvent::MESSAGE | GemEvent::TIMER,-[a7]
    CallGem WaitForEventsAndYield
    adda.l #56,a7
    move.w d0,[Frame::HAPPENED,a6]
    btst #4,[Frame::HAPPENED + 1,a6]
    beq IsHandled
    CallGem HandleMessage
    IsHandled:
    btst #4,[Frame::HAPPENED + 1,a6]
    bne NextMessage
    moveq #1,d0
    ReturnGem 0
.endproc

.endif

;; Shows a dialog that has only one button, and makes this button normal again.
.proc RunDialogWithOneButton
    .enum Frame
        TREE = 8
        BUTTON = $C
    .endenum
    link a6,#-4
    clr.w [a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialogBox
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
        FOLDERS_TEXT = -$10
        FILES_TEXT = -$A
        RESULT = -4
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
    move.l a6,[a7]
    subq.l #-Frame::IGNORED,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::IGNORED,[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    clr.l -[a7]
    clr.w -[a7]
    CallGem WorkOnFolder
    adda.l #18,a7
    move.w d0,[Frame::RESULT,a6]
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
    move.l a6,-[a7]
    addi.l #Frame::FILES_TEXT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::FILE_COUNT,[a7]
    CallGem PutIntoDialog
    adda.l #14,a7
    clr.w [a7]
    move.w [Frame::FOLDERS_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::FOLDERS_TEXT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::FOLDER_COUNT,[a7]
    CallGem PutIntoDialog
    adda.l #14,a7
    moveq #1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Puts a number or a file's name into a text of a dialog.
.proc PutIntoDialog
    .enum Frame
        VALUE = 8
        TEXT = $C
        TREE = $10
        OBJECT = $14
        IS_NAME = $16
    .endenum
    link a6,#-4
    tst.w [Frame::IS_NAME,a6]
    beq DoFormatText
    move.l [Frame::TEXT,a6],[a7]
    move.l [Frame::VALUE,a6],-[a7]
    CallGem SplitFileName
    addq.l #4,a7
    bra Return

    ; A number.
    DoFormatText:
    move.l [Frame::VALUE,a6],[a7]
    move.l #LongFormat,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem FormatText
    addq.l #8,a7
    Return:
    move.l [Frame::TEXT,a6],[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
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
    move.l a6,[a7]
    addi.l #Frame::DATE_TEXT,[a7]
    move.w [ListedFile::DATE,a5],-[a7]
    CallGem PutDate
    addq.l #2,a7
    move.l a6,[a7]
    addi.l #Frame::DATE_TEXT,[a7]
    move.w [Frame::DATE_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::TIME_TEXT,[a7]
    move.w [ListedFile::TIME,a5],-[a7]
    CallGem PutTime
    addq.l #2,a7
    move.l a6,[a7]
    addi.l #Frame::TIME_TEXT,[a7]
    move.w [Frame::TIME_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    clr.w [a7]
    move.w [Frame::SIZE_OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::SIZE_TEXT,[a7]
    move.l a4,-[a7]
    CallGem PutIntoDialog
    adda.l #14,a7
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Shows what is known of a file, and lets its name be changed and whether it is protected.
;; In: a7 = the stack, with the return address, the path of the files and the file's <ListedFile>
;; Out: d0 = 1 for `OK`, also when nothing had to be changed or the name was taken, and 0 for `Cancel` or after another
;;   error
;; Uses: d1-d2, a0-a2
.proc ShowFileInfo
    .enum Frame
        NEW_FORM_NAME = -$1C
        FORM_NAME = -$E
        PATH = 8
        FILE = $C
    .endenum
    ; D7: the dialog's tree. A5: the <ListedFile>. A3: <DesktopData>. D4: where the name starts in the paths. D5:
    ; whether something was changed. D6: the attributes.
    link a6,#-$1C
    movem.l d3-d7/a3-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    movea.l [DesktopState],a3
    move.l [DesktopData::FILE_TREE,a3],d7
    move.l a3,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a3,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7


    ; The pattern at the path's end gives way to the name.
    clr.w d4
    bra TestLetter
    NextLetter:
    addq.w #1,d4
    TestLetter:
    movea.l a3,a0
    movea.w d4,a1
    adda.l a1,a0
    cmpi.b #'*',[DesktopData::SOURCE_PATH,a0]
    bne NextLetter
    move.w #1,[a7]

    ; The name, the date, the time and the size.
    move.w #FileDialog::NAME,-[a7]
    move.l d7,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::FORM_NAME,[a7]
    move.l a5,-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem PutIntoDialog
    adda.l #14,a7
    move.l a5,[a7]
    addi.l #ListedFile::BYTES,[a7]
    .if TOS_VERSION < $102
    move.w #FileDialog::BYTES,-[a7]
    move.w #FileDialog::TIME,-[a7]
    .else
    move.l #FileDialog::TIME << 16 | FileDialog::BYTES,-[a7]
    .endif
    move.w #FileDialog::DATE,-[a7]
    move.l a5,-[a7]
    move.l d7,-[a7]
    CallGem PutFileDetails
    adda.l #14,a7
    clr.w [a7]
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | 1,-[a7]
    .endif
    move.b [ListedFile::ATTRIBUTES,a5],d0
    ext.w d0
    move.w d0,-[a7]
    move.w #FileDialog::READ_ONLY,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogState
    adda.l #12,a7
    move.w #1,[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.b [ListedFile::ATTRIBUTES,a5],d0
    ext.w d0
    move.w d0,-[a7]
    move.w #FileDialog::READ_WRITE,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogState
    adda.l #12,a7
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    move.w #FileDialog::CANCEL,[a7]
    move.w #FileDialog::OK,-[a7]
    move.l d7,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    tst.w d0
    beq.w Answer
    clr.l [a7]
    move.w #BEE_SHAPE,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7

    ; Another name in the dialog renames the file.
    moveq #1,d5
    move.l a6,[a7]
    addi.l #Frame::NEW_FORM_NAME,[a7]
    move.w #FileDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a3,d0
    move.w d4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FORM_NAME,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    move.l a3,d0
    move.w d4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_FORM_NAME,[a7]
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
    move.l a3,[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    CallGem CallFrename
    addq.l #4,a7
    cmpi.w #NO_ACCESS_ERROR,[GemdosAnswer]
    bne IsNotTaken
    clr.l [a7]
    .if TOS_VERSION < $102
    move.w #DesktopText::SAME_NAME,-[a7]
    move.w #1,-[a7]
    .else
    move.l #1 << 16 | DesktopText::SAME_NAME,-[a7]
    .endif
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra SetAttributes
    IsNotTaken:
    CallGem CheckGemdosAnswer
    move.w d0,d5
    beq SetAttributes
    move.l a5,[a7]
    addi.l #ListedFile::NAME,[a7]
    move.l a3,d0
    move.w d4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; The attribute from the button <FileDialog::READ_ONLY>.
    SetAttributes:
    move.b [ListedFile::ATTRIBUTES,a5],d6
    ext.w d6
    movea.l d7,a0
    adda.l #FileDialog::READ_ONLY * ScreenObject::SIZE + ScreenObject::STATE + 1,a0
    btst #0,[a0]
    beq IsWritable
    or.w #1,d6
    bra HasAttributes
    IsWritable:
    and.w #~1 & $FFFF,d6
    HasAttributes:
    move.w d6,d0
    ext.w d0
    cmp.b [ListedFile::ATTRIBUTES,a5],d0
    beq IsDone
    move.w d6,[a7]
    move.w #1,-[a7]
    move.l a3,-[a7]
    addi.l #DesktopData::TARGET_PATH,[a7]
    CallGem CallFattrib
    addq.l #6,a7
    CallGem CheckGemdosAnswer
    move.w d0,d5
    beq IsDone
    move.b d6,[ListedFile::ATTRIBUTES,a5]
    IsDone:
    clr.l [a7]
    clr.w -[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    move.w d5,d0
    bra Return
    End:
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Shows what is known of a folder: its name, its date and time, and what is in it. Nothing is shown after an error.
;; In: a7 = the stack, with the return address, the path of the files and the folder's <ListedFile>
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc ShowFolderInfo
    .enum Frame
        FORM_NAME = -$40
        IS_COUNTED = -$32
        TREE = -$30
        PATH = 8
        FILE = $C
    .endenum
    link a6,#-$40
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::FILE,a6],a5
    movea.l [DesktopState],a3
    clr.l [a7]
    move.w #BEE_SHAPE,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    move.l [DesktopData::FOLDER_INFO_TREE,a3],[Frame::TREE,a6]
    move.l a3,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    lea [DesktopData::SOURCE_PATH,a3],a4
    bra TestLetter
    NextLetter:
    addq.l #1,a4
    TestLetter:
    cmpi.b #'*',[a4]
    bne NextLetter

    ; The folder's name takes the place of the pattern, with a new pattern behind it.
    move.l a4,[a7]
    move.l a5,-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l d0,a4
    move.l a4,[a7]
    subq.l #1,[a7]
    move.l #CountPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a3,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    .if TOS_VERSION < $102
    move.w #FolderInfoDialog::FOLDERS,-[a7]
    move.w #FolderInfoDialog::FILES,-[a7]
    .else
    move.l #FolderInfoDialog::FILES << 16 | FolderInfoDialog::FOLDERS,-[a7]
    .endif
    move.l [Frame::TREE,a6],-[a7]
    CallGem CountForDialog
    addq.l #8,a7
    move.w d0,[Frame::IS_COUNTED,a6]
    clr.l [a7]
    clr.w -[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    tst.w [Frame::IS_COUNTED,a6]
    beq Return
    move.w #1,[a7]
    move.w #FolderInfoDialog::NAME,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::FORM_NAME,[a7]
    move.l a5,-[a7]
    addi.l #ListedFile::NAME,[a7]
    CallGem PutIntoDialog
    adda.l #14,a7
    move.l a3,[a7]
    addi.l #DesktopData::BYTE_COUNT,[a7]
    .if TOS_VERSION < $102
    move.w #FolderInfoDialog::BYTES,-[a7]
    move.w #FolderInfoDialog::TIME,-[a7]
    .else
    move.l #FolderInfoDialog::TIME << 16 | FolderInfoDialog::BYTES,-[a7]
    .endif
    move.w #FolderInfoDialog::DATE,-[a7]
    move.l a5,-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem PutFileDetails
    adda.l #14,a7
    move.w #FolderInfoDialog::OK,[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialogWithOneButton
    addq.l #4,a7
    Return:
    moveq #1,d0
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Shows what is known of a disk: its name, what is on it, and how much is free. Nothing is shown after an error.
;; In: a7 = the stack, with the return address and the drive's letter, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc ShowDiskInfo
    .enum Frame
        FORM_LABEL = -$3C
        LETTER_TEXT = -$30
        LABEL = -$2E
        FREE_TEXT = -$22
        USED_TEXT = -$18
        IS_COUNTED = -$E
        FREE = -8
        TOTAL = -4
        LETTER = 8
    .endenum
    ; D7: the tree.
    link a6,#-$3C
    movem.l d6-d7/a5,-[a7]
    movea.l [DesktopState],a5
    clr.l [a7]
    move.w #BEE_SHAPE,-[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    move.l [DesktopData::DISK_TREE,a5],d7

    ; All in the root is counted, with all folders.
    move.b [Frame::LETTER + 1,a6],[Frame::LETTER_TEXT,a6]
    clr.b [Frame::LETTER_TEXT + 1,a6]
    move.b [Frame::LETTER_TEXT,a6],[DesktopData::SOURCE_PATH,a5]
    move.l a5,[a7]
    addi.l #DesktopData::SOURCE_PATH + 1,[a7]
    move.l #DiskPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a5,[a7]
    addi.l #DesktopData::SOURCE_PATH,[a7]
    .if TOS_VERSION < $102
    move.w #DiskDialog::FOLDERS,-[a7]
    move.w #DiskDialog::FILES,-[a7]
    .else
    move.l #DiskDialog::FILES << 16 | DiskDialog::FOLDERS,-[a7]
    .endif
    move.l d7,-[a7]
    CallGem CountForDialog
    addq.l #8,a7
    move.w d0,[Frame::IS_COUNTED,a6]
    tst.w [Frame::IS_COUNTED,a6]
    beq.w HasFailed
    move.l a6,[a7]
    subq.l #-Frame::FREE,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::TOTAL,[a7]
    move.b [Frame::LETTER + 1,a6],d0
    ext.w d0
    move.w d0,-[a7]
    addi.w #1 - 'A',[a7]
    CallGem MeasureDisk
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::LABEL,[a7]
    move.b [Frame::LETTER + 1,a6],d0
    ext.w d0
    move.w d0,-[a7]
    addi.w #1 - 'A',[a7]
    CallGem ReadDiskLabel
    addq.l #2,a7
    move.l a6,[a7]
    addi.l #Frame::FORM_LABEL,[a7]
    move.l a6,-[a7]
    addi.l #Frame::LABEL,[a7]
    CallGem SplitFileName
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::LETTER_TEXT,[a7]
    move.w #DiskDialog::DRIVE,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::FORM_LABEL,[a7]
    move.w #DiskDialog::LABEL,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    clr.w [a7]
    move.w #DiskDialog::USED,-[a7]
    move.l d7,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::USED_TEXT,[a7]
    move.l a5,-[a7]
    addi.l #DesktopData::BYTE_COUNT,[a7]
    CallGem PutIntoDialog
    adda.l #14,a7
    clr.w [a7]
    move.w #DiskDialog::FREE,-[a7]
    move.l d7,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::FREE_TEXT,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FREE,[a7]
    CallGem PutIntoDialog
    adda.l #14,a7
    clr.l [a7]
    clr.w -[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    move.w #DiskDialog::OK,[a7]
    move.l d7,-[a7]
    CallGem RunDialogWithOneButton
    addq.l #4,a7
    bra Return
    HasFailed:
    clr.l [a7]
    clr.w -[a7]
    CallGem SetMouseShapeAndYield
    addq.l #2,a7
    Return:
    moveq #1,d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Shows the dialog with the preferences, and keeps what is chosen.
;; Out: d0 = 1 when the screen's resolution has to change, else 0
;; Uses: d1-d2, a0-a2
.proc ChoosePreferences
    .enum Frame
        RESOLUTION = -2
    .endenum
    ; D7: the tree. D6: the state of a button. D5: that of the other one. D4: an object, counted from the first.
    .if TOS_VERSION < $102
    link a6,#-2
    .else
    link a6,#-6
    .endif
    movem.l d3-d7/a5,-[a7]
    movea.l [DesktopState],a5
    move.l [DesktopData::PREFERENCES_TREE,a5],d7
    tst.w [DesktopData::ASKS_TO_DELETE,a5]
    beq SetChoice
    moveq #1,d0
    bra SetChoice2
    SetChoice:
    clr.w d0
    SetChoice2:
    move.w d0,d6
    tst.w [DesktopData::ASKS_TO_DELETE,a5]
    beq SetChoice3
    clr.w d0
    bra SetChoice4
    SetChoice3:
    moveq #1,d0
    SetChoice4:
    move.w d0,d5
    movea.l d7,a0
    adda.l #PreferencesDialog::ASK_TO_DELETE * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w d6,[a0]
    movea.l d7,a0
    adda.l #PreferencesDialog::DELETE_UNASKED * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w d5,[a0]
    tst.w [DesktopData::ASKS_TO_COPY,a5]
    beq SetChoice5
    moveq #1,d0
    bra SetChoice6
    SetChoice5:
    clr.w d0
    SetChoice6:
    move.w d0,d6
    tst.w [DesktopData::ASKS_TO_COPY,a5]
    beq SetChoice7
    clr.w d0
    bra SetChoice8
    SetChoice7:
    moveq #1,d0
    SetChoice8:
    move.w d0,d5
    movea.l d7,a0
    adda.l #PreferencesDialog::ASK_TO_COPY * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w d6,[a0]
    movea.l d7,a0
    adda.l #PreferencesDialog::COPY_UNASKED * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w d5,[a0]
    clr.w d4
    bra TestOld
    NextOld:
    movea.l d7,a0
    move.w d4,d1
    add.w #OLD_CHOICES,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    addq.w #1,d4
    TestOld:
    cmp.w #OLD_CHOICE_COUNT,d4
    blt NextOld
    clr.w d4
    bra TestResolution
    NextResolution:
    movea.l d7,a0
    move.w d4,d1
    add.w #PreferencesDialog::LOW,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    addq.w #1,d4
    TestResolution:
    cmp.w #3,d4
    blt NextResolution

    ; The resolutions: on a monochrome monitor only the high one can be chosen, and on another one only the two others.
    move.w #GET_RESOLUTION_CALL,[a7]
    CallGem AskXbios
    move.w d0,[Frame::RESOLUTION,a6]
    cmpi.w #2,[Frame::RESOLUTION,a6]
    bne HasColors
    movea.l d7,a0
    adda.l #PreferencesDialog::LOW * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #ObjectState::DISABLED,[a0]
    movea.l d7,a0
    adda.l #PreferencesDialog::MEDIUM * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #ObjectState::DISABLED,[a0]
    bra ShowIt
    HasColors:
    movea.l d7,a0
    adda.l #PreferencesDialog::HIGH * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #ObjectState::DISABLED,[a0]
    ShowIt:
    movea.l d7,a0
    move.w [Frame::RESOLUTION,a6],d1
    add.w #PreferencesDialog::LOW,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    move.w #ObjectState::SELECTED,[a0]
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7

    ; The choices are kept when the button is `OK`.
    move.w #PreferencesDialog::CANCEL,[a7]
    move.w #PreferencesDialog::OK,-[a7]
    move.l d7,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    tst.w d0
    beq Answer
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
    move.w #3,[a7]
    move.w #PreferencesDialog::LOW,-[a7]
    move.l d7,-[a7]
    CallGem FindSelected, FindSelected2
    addq.l #6,a7
    addq.w #2,d0
    move.w d0,[ChosenResolution]
    move.w [ChosenResolution],[a7]
    CallGem SetNextResolution
    tst.w d0
    beq Answer
    moveq #1,d0
    bra Return
    Answer:
    clr.w d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Shows the dialog to open a program, for its name and its parameters.
;; In: a7 = the stack, with the return address, the program's name, its parameters, and the addresses for the name and
;;   the parameters from the dialog
;; Out: d0 = 1 for `OK`, and 0 for `Cancel`, which leaves both addresses alone
;; Uses: d1-d2, a0-a2
.proc AskForParameters
    .enum Frame
        FORM_NAME = -$E
        NAME = 8
        PARAMETERS = $C
        NEW_NAME = $10
        NEW_PARAMETERS = $14
    .endenum
    link a6,#-$E
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    movea.l [Frame::PARAMETERS,a6],a4
    movea.l [DesktopState],a0
    move.l [DesktopData::OPEN_TREE,a0],d7
    move.w #1,[a7]
    move.w #OpenDialog::NAME,-[a7]
    move.l d7,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::FORM_NAME,[a7]
    move.l a5,-[a7]
    CallGem PutIntoDialog
    adda.l #14,a7
    move.l a4,[a7]
    move.w #OpenDialog::PARAMETERS,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #OpenDialog::PARAMETERS,[a7]
    move.l d7,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    move.w #OpenDialog::CANCEL,[a7]
    move.w #OpenDialog::OK,-[a7]
    move.l d7,-[a7]
    CallGem TakeSelection
    addq.l #6,a7
    tst.w d0
    beq IsCanceled
    move.l a6,[a7]
    addi.l #Frame::FORM_NAME,[a7]
    move.w #OpenDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l [Frame::NEW_NAME,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::FORM_NAME,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    move.l [Frame::NEW_PARAMETERS,a6],[a7]
    move.w #OpenDialog::PARAMETERS,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    moveq #1,d0
    bra Return
    bra Return
    IsCanceled:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Shows the dialog for a drive's icon. `Install` with another letter makes a new icon next to this one, also when the
;; letter has an icon already, and with the same letter it gives this one the name.
;;
;; Two faults: it isn't tested whether there is a record left for the new icon. The new one takes the place in memory of
;; this one's name with it, so that a name for the new one is also that of this one.
;; In: a7 = the stack, with the return address and the drive's <InstalledItem>
;; Out: d0 = 1 when the desktop's icons have changed, else 0
;; Uses: d1-d2, a0-a2
.proc InstallDrive
    .enum Frame
        LOCALS = -$2E
        HAS_NO_LETTER = -$2E
        ICON = -$26
        NEW_NAME = -$22
        NEW_LETTER = -$14
        NAME = -$12
        LETTER_TEXT = -4
        HAS_CHANGED = -2
        ITEM = 8
    .endenum
    ; D7: the dialog's tree. A5: the drive's <InstalledItem>. A4: a new one.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::ITEM,a6],a5
    movea.l [DesktopState],a0
    move.l [DesktopData::DRIVE_TREE,a0],d7
    clr.w [Frame::HAS_CHANGED,a6]
    clr.w [Frame::HAS_NO_LETTER,a6]
    move.w [InstalledItem::LETTER,a5],d0
    move.b d0,[Frame::LETTER_TEXT,a6]
    clr.b [Frame::LETTER_TEXT + 1,a6]
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l [InstalledItem::NAME,a5],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::LETTER_TEXT,[a7]
    move.w #DriveDialog::LETTER,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.w #DriveDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::NEW_LETTER,[a7]
    move.w #DriveDialog::LETTER,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NEW_NAME,[a7]
    move.w #DriveDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    addq.l #6,a7

    ; The buttons for the kind of the icon are still there, but not in the tree any more. This one's state stays 0,
    ; which is <IconNumber::DRIVE>.
    movea.l #6 * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w [0,a0,d7.l],d0
    and.w #1,d0
    move.w d0,[Frame::ICON,a6]
    cmpi.b #' ',[Frame::NEW_LETTER,a6]
    beq HasNoLetter
    tst.b [Frame::NEW_LETTER,a6]
    bne TestNewLetter
    HasNoLetter:
    move.w #1,[Frame::HAS_NO_LETTER,a6]
    bra TestInstall

    ; Without a letter nothing happens. A small `c` is the cartridge.
    TestNewLetter:
    cmpi.b #'c',[Frame::NEW_LETTER,a6]
    beq TestInstall
    move.b [Frame::NEW_LETTER,a6],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.b d0,[Frame::NEW_LETTER,a6]
    TestInstall:
    movea.l d7,a0
    adda.l #DriveDialog::INSTALL * ScreenObject::SIZE + ScreenObject::STATE + 1,a0
    btst #0,[a0]
    beq.w TestRemove
    movea.l d7,a0
    adda.l #DriveDialog::INSTALL * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    tst.w [Frame::HAS_NO_LETTER,a6]
    bne.w Return
    move.b [Frame::LETTER_TEXT,a6],d0
    ext.w d0
    cmp.b [Frame::NEW_LETTER,a6],d0
    beq.w TestNewName
    clr.w [a7]
    CallGem TakeItemRecord
    movea.l d0,a4
    move.w [InstalledItem::FLAGS,a5],[InstalledItem::FLAGS,a4]
    cmpi.b #'c',[Frame::NEW_LETTER,a6]
    beq IsCartridge
    moveq #ItemKind::DRIVE,d0
    bra HasKind
    IsCartridge:
    moveq #ItemKind::CARTRIDGE,d0
    HasKind:
    move.w d0,[InstalledItem::KIND,a4]
    move.w [InstalledItem::ITEM,a5],[InstalledItem::ITEM,a4]
    move.l [InstalledItem::NAME,a5],[InstalledItem::NAME,a4]
    clr.l [InstalledItem::DOCUMENT,a4]
    move.w [InstalledItem::ICON,a5],[InstalledItem::ICON,a4]
    move.w #-1,[InstalledItem::DOCUMENT_ICON,a4]
    move.b [Frame::NEW_LETTER,a6],d0
    ext.w d0
    move.w d0,[InstalledItem::LETTER,a4]

    ; A new icon, one place of the grid beside the other one, on the side with more room, and below it. A height is
    ; chosen by the room as well, but it is then replaced.
    move.w [GemScreenWidth],d0
    ext.l d0
    divs #2,d0
    cmp.w [InstalledItem::X,a5],d0
    ble PutLeft
    movea.l [DesktopState],a0
    move.w [DesktopData::GRID_WIDTH,a0],d0
    add.w [InstalledItem::X,a5],d0
    move.w d0,[InstalledItem::X,a4]
    bra PutRow
    PutLeft:
    move.w [InstalledItem::X,a5],d0
    movea.l [DesktopState],a1
    move.w [DesktopData::GRID_WIDTH,a1],d1
    sub.w d1,d0
    move.w d0,[InstalledItem::X,a4]
    PutRow:
    move.w [GemScreenHeight],d0
    sub.w [BoxHeight],d0
    ext.l d0
    divs #2,d0
    cmp.w [InstalledItem::Y,a5],d0
    ble PutUp
    movea.l [DesktopState],a0
    move.w [DesktopData::GRID_HEIGHT,a0],d0
    add.w [InstalledItem::Y,a5],d0
    move.w d0,[InstalledItem::Y,a4]
    bra HasPlace
    PutUp:
    move.w [InstalledItem::Y,a5],d0
    movea.l [DesktopState],a1
    move.w [DesktopData::GRID_HEIGHT,a1],d1
    sub.w d1,d0
    move.w d0,[InstalledItem::Y,a4]
    HasPlace:
    movea.l [DesktopState],a0
    move.w [DesktopData::ICON_HEIGHT,a0],d0
    add.w [InstalledItem::Y,a5],d0
    move.w d0,[InstalledItem::Y,a4]
    move.l a4,[a7]
    addi.l #InstalledItem::Y,[a7]
    move.l a4,-[a7]
    addi.l #InstalledItem::X,[a7]
    .if TOS_VERSION < $102
    move.w [InstalledItem::Y,a4],-[a7]
    move.w [InstalledItem::X,a4],-[a7]
    .else
    move.l [InstalledItem::X,a4],-[a7]
    .endif
    CallGem PlaceInGrid
    addq.l #8,a7
    movea.l a4,a5
    move.w #1,[Frame::HAS_CHANGED,a6]
    TestNewName:
    move.l a6,[a7]
    addi.l #Frame::NEW_NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne HasInstalled
    move.l a6,[a7]
    addi.l #Frame::NEW_NAME,[a7]
    CallGem MeasureText
    ext.l d0
    add.l a6,d0
    movea.l d0,a0
    move.b #'@',[Frame::NEW_NAME,a0]
    move.l a5,[a7]
    addi.l #InstalledItem::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_NAME,[a7]
    CallGem ReadNameAt
    addq.l #4,a7
    move.w #1,[Frame::HAS_CHANGED,a6]
    HasInstalled:
    bra.w Return
    TestRemove:
    movea.l d7,a0
    adda.l #DriveDialog::REMOVE * ScreenObject::SIZE + ScreenObject::STATE + 1,a0
    btst #0,[a0]
    beq TestCancel
    movea.l d7,a0
    adda.l #DriveDialog::REMOVE * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    tst.w [Frame::HAS_NO_LETTER,a6]
    bne Return
    movea.l [DesktopState],a0

    ; `Remove` takes all icons with the letter in the dialog away, which can be others than this. Without one nothing
    ; happens.
    movea.l [DesktopData::FIRST_INSTALLED,a0],a5
    bra TestIfItem
    TestItem:
    move.w [InstalledItem::ICON,a5],d0
    cmp.w [Frame::ICON,a6],d0
    bne StepItem
    move.w [InstalledItem::LETTER,a5],d0
    move.b [Frame::NEW_LETTER,a6],d1
    ext.w d1
    cmp.w d1,d0
    bne StepItem
    move.l a5,[a7]
    CallGem FreeItemRecord
    movea.l [DesktopState],a0
    movea.l [DesktopData::FIRST_INSTALLED,a0],a5
    move.w #1,[Frame::HAS_CHANGED,a6]
    bra TestIfItem
    StepItem:
    movea.l [a5],a5
    TestIfItem:
    move.l a5,d0
    bne TestItem
    bra Return
    TestCancel:
    movea.l d7,a0
    adda.l #DriveDialog::CANCEL * ScreenObject::SIZE + ScreenObject::STATE + 1,a0
    btst #0,[a0]
    beq Return
    movea.l d7,a0
    adda.l #DriveDialog::CANCEL * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    Return:
    move.w [Frame::HAS_CHANGED,a6],d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Shows the dialog for a program: how it is started, and which documents it opens.
;; In: a7 = the stack, with the return address, the program's name, and its <InstalledItem>, which can be the general
;;   one whose pattern its name fits
;; Out: d0 = 1 when something was changed, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc InstallProgram
    .enum Frame
        LOCALS = -$3C
        IS_GENERAL = -$3C
        CHOICE = -$3A
        RESULT = -$38
        FLAGS = -$36
        OLD_FLAGS = -$34
        NEW_ICON = -$32
        ICON = -$30
        PATTERN = -$2E
        NEW_DOCUMENTS = -$20
        DOCUMENTS = -$1C
        NEW_FORM_NAME = -$18
        FORM_NAME = -$C
        NAME = 8
        ITEM = $C
    .endenum
    ; D7: the dialog's tree. A5: the program's <InstalledItem>, or the general one whose pattern its name fits. A4: a
    ; new one. A3: what follows the point in its documents' names.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::ITEM,a6],a5
    movea.l [DesktopState],a0
    move.l [DesktopData::PROGRAM_TREE,a0],d7

    ; A record whose pattern starts with `*` or `?`, such as `*.PRG`, is the general one for the programs of a kind.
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
    move.l a6,[a7]

    ; The name, and what follows the point in the documents' names.
    addi.l #Frame::FORM_NAME,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem SplitFileName
    addq.l #4,a7
    movea.l [InstalledItem::DOCUMENT,a5],a3
    bra TestLetter
    NextLetter:
    addq.l #1,a3

    TestLetter:
    tst.b [a3]
    beq IsAtEnd
    cmpi.b #'.',[a3]
    bne NextLetter
    IsAtEnd:
    cmpi.b #'.',[a3]
    bne HasKind
    addq.l #1,a3
    HasKind:
    move.l a6,[a7]
    addi.l #Frame::DOCUMENTS,[a7]
    move.l a3,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::FORM_NAME,[a7]
    move.w #ProgramDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::DOCUMENTS,[a7]
    move.w #ProgramDialog::DOCUMENTS,-[a7]
    move.l d7,-[a7]
    CallGem SetDialogText
    addq.l #6,a7

    ; The button for how it is started.
    move.w [InstalledItem::FLAGS,a5],[Frame::OLD_FLAGS,a6]
    btst #0,[InstalledItem::FLAGS + 1,a5] ; <ItemFlag::USES_GEM>
    beq TestParameters
    movea.l d7,a0
    adda.l #ProgramDialog::USES_GEM * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #ObjectState::SELECTED,[a0]
    bra HasButton
    TestParameters:
    btst #3,[InstalledItem::FLAGS + 1,a5] ; <ItemFlag::TAKES_PARAMETERS>
    beq IsTos
    movea.l d7,a0
    adda.l #ProgramDialog::PARAMETERS * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #ObjectState::SELECTED,[a0]
    bra HasButton
    IsTos:
    movea.l d7,a0
    adda.l #ProgramDialog::TOS * ScreenObject::SIZE + ScreenObject::STATE,a0
    move.w #ObjectState::SELECTED,[a0]

    HasButton:
    ; What is left of a choice of icons. Its objects aren't in the tree any more, and with another icon than the first
    ; it is an object of the next dialogs that is changed here.
    move.w [InstalledItem::ICON,a5],d0
    subq.w #IconNumber::PROGRAM,d0
    move.w d0,[Frame::ICON,a6]
    movea.l d7,a0
    move.w [Frame::ICON,a6],d1
    add.w #OLD_ICONS,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    move.w #ObjectState::SELECTED,[a0]
    clr.w [a7]
    move.l d7,-[a7]
    CallGem RunDialogBox
    addq.l #4,a7
    clr.w [Frame::RESULT,a6]
    move.l a6,[a7]
    addi.l #Frame::NEW_FORM_NAME,[a7]
    move.w #ProgramDialog::NAME,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NEW_DOCUMENTS,[a7]
    move.w #ProgramDialog::DOCUMENTS,-[a7]
    move.l d7,-[a7]
    CallGem GetDialogText
    addq.l #6,a7
    move.w #3,[a7]
    move.w #ProgramDialog::USES_GEM,-[a7]
    move.l d7,-[a7]
    CallGem FindSelected, FindSelected2
    addq.l #6,a7
    move.w d0,[Frame::CHOICE,a6]

    ; The buttons give the flags, and become normal again.
    move.w [Frame::CHOICE,a6],d0
    bra ChooseFlags
    SetGem:
    move.w #ItemFlag::USES_GEM | ItemFlag::IS_GEM_PROGRAM,[Frame::FLAGS,a6]
    bra ClearState
    SetTos:
    clr.w [Frame::FLAGS,a6]
    bra ClearState
    SetParameters:
    move.w #ItemFlag::TAKES_PARAMETERS,[Frame::FLAGS,a6]
    bra ClearState
    ChooseFlags:
    tst.w d0
    beq SetGem
    cmp.w #1,d0
    beq SetTos
    cmp.w #2,d0
    beq SetParameters

    ClearState:
    movea.l d7,a0
    move.w [Frame::CHOICE,a6],d1
    addq.w #ProgramDialog::USES_GEM,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    move.w #OLD_ICON_COUNT,[a7]
    move.w #OLD_ICONS,-[a7]
    move.l d7,-[a7]
    CallGem FindSelected, FindSelected2
    addq.l #6,a7
    move.w d0,[Frame::NEW_ICON,a6]
    movea.l d7,a0
    move.w [Frame::NEW_ICON,a6],d1
    add.w #OLD_ICONS,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    movea.l d7,a0
    adda.l #ProgramDialog::OK * ScreenObject::SIZE + ScreenObject::STATE + 1,a0
    btst #0,[a0]
    beq.w IsCanceled
    .if TOS_VERSION >= $102
    btst #4,[Frame::OLD_FLAGS + 1,a6]
    beq TestIfOther
    ori.w #ItemFlag::KEEPS_COMMAND,[Frame::FLAGS,a6]
    .endif
    TestIfOther:
    move.l a6,[a7]
    addi.l #Frame::NEW_FORM_NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FORM_NAME,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq MakeRecord
    move.l a6,[a7]
    addi.l #Frame::NEW_DOCUMENTS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DOCUMENTS,[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq MakeRecord
    tst.w [Frame::IS_GENERAL,a6]
    beq.w TestNewFlags

    ; The record gets the flags and the pattern of the documents, `*.` and the three characters.
    MakeRecord:
    move.w #1,[a7]
    CallGem TakeItemRecord
    movea.l d0,a4
    move.l a4,d0
    beq.w TestNewFlags
    move.w [Frame::FLAGS,a6],[InstalledItem::FLAGS,a4]
    clr.w [InstalledItem::KIND,a4]
    move.w #-1,[InstalledItem::ITEM,a4]
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_FORM_NAME,[a7]
    CallGem JoinFileName
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem MeasureText
    ext.l d0
    add.l a6,d0
    movea.l d0,a0
    move.b #'@',[Frame::PATTERN,a0]
    move.l a4,[a7]
    addi.l #InstalledItem::NAME,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem ReadNameAt
    addq.l #4,a7
    tst.b [Frame::NEW_DOCUMENTS,a6]
    beq HasNoDocuments
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    move.l #AnyDocument,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::PATTERN + 2,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_DOCUMENTS,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra HasPattern
    HasNoDocuments:
    clr.b [Frame::PATTERN,a6]
    HasPattern:
    move.l a6,[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem MeasureText
    ext.l d0
    add.l a6,d0
    movea.l d0,a0
    move.b #'@',[Frame::PATTERN,a0]
    move.l a4,[a7]
    addi.l #InstalledItem::DOCUMENT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    CallGem ReadNameAt
    addq.l #4,a7
    move.w [Frame::NEW_ICON,a6],d0
    addq.w #IconNumber::PROGRAM,d0
    move.w d0,[InstalledItem::ICON,a4]
    move.w [Frame::NEW_ICON,a6],d0
    addq.w #IconNumber::FILE,d0
    move.w d0,[InstalledItem::DOCUMENT_ICON,a4]
    clr.w [InstalledItem::LETTER,a4]
    clr.w [InstalledItem::X,a4]
    clr.w [InstalledItem::Y,a4]
    movea.l a4,a5
    move.w #1,[Frame::RESULT,a6]
    TestNewFlags:
    move.w [Frame::OLD_FLAGS,a6],d0
    cmp.w [Frame::FLAGS,a6],d0
    beq IsInstalled
    move.w [Frame::FLAGS,a6],[InstalledItem::FLAGS,a5]
    move.w #1,[Frame::RESULT,a6]
    IsInstalled:
    movea.l d7,a0
    adda.l #ProgramDialog::OK * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    bra Return
    IsCanceled:
    movea.l d7,a0
    adda.l #ProgramDialog::CANCEL * ScreenObject::SIZE + ScreenObject::STATE,a0
    clr.w [a0]
    Return:
    move.w [Frame::RESULT,a6],d0
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
