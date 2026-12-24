; retrocore: style=strict
;; TOS: THE FILE SELECTOR
;;
;; The file selector: the AES's dialog that has the user choose a file, `fsel_input`. It shows nine lines of a sorted
;; list of a folder's files, the path with a pattern, and a button for each drive.

;; Finds where the last name of a path begins. After a drive's colon without a `\` it puts one in.
;; In: a7 = the stack, with the return address and the path
;; Out: d0 = the address of the last `\`, or the text's start when it has neither that nor a colon
;; Uses: d1-d2, a0-a2
.proc FindPathEnd
    .enum Frame
        PATH = 8
    .endenum
    ; A4: the end. A5: the path. D7: the length.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::PATH,a6],a5

    ; A colon counts only as the second character.
    move.l a5,[a7]
    CallGem MeasureText
    move.w d0,d7
    movea.l a5,a4
    adda.w d7,a4
    bra TestCharacter
    StepBack:
    subq.l #1,a4
    cmpi.b #':',[a4]
    bne TestCharacter
    move.l a5,d0
    addq.l #1,d0
    cmpa.l d0,a4
    beq Found
    TestCharacter:
    cmpi.b #BACKSLASH,[a4]
    beq Found
    cmpa.l a5,a4
    bne StepBack
    Found:
    cmpi.b #':',[a4]
    bne Return

    ; The text moves on by one character to make room.
    addq.l #1,a4
    move.w d7,[a7]
    addq.w #1,[a7]
    move.l a4,-[a7]
    pea [1,a4]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.b #BACKSLASH,[a4]
    Return:
    move.l a4,d0
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Has the user choose a file: the AES's `fsel_input` and `fsel_exinput`.
;;
;; <RunDialog> comes back with every click on an object of the list, its slider or a drive's button, and after handling
;; it the dialog goes on. OK, and up to TOS 1.62 Cancel too, ends it only when the path hasn't been changed: a new path
;; is read first. From TOS 2.05 on Cancel always ends it. The path is copied to a field of 122 bytes without a look at
;; its length.
;; In: a7 = the stack, with the return address, the path with its pattern, the name, the address for the button, a word,
;;   and the title
;; Out: d0 = 1, or 0 when there isn't enough memory. The path and the name are what was chosen, and the button's word is
;;   1 for OK and 0 for Cancel.
;; Uses: d1-d2, a0-a2
.proc RunFileSelector
    .enum Frame
        LOCALS = -$CA
        MAY_RETRY = -$CA
        OLD_CLIP = -$C8
        DETAILS = -$C0
        OLD_DRIVE = -$BC
        DRIVE_BUTTON = -$BA
        MARK = -$B8
        FORM_NAME = -$B6
        PATH_TEXT = -$A2
        ANSWER = -$28
        MOUSE_Y = -$26
        MOUSE_X = -$24
        SLIDER_Y = -$22
        SLIDER_X = -$20
        COUNT = -$1E
        STEP = -$1C
        LAST_FIRST = -$1A
        MEMORY = -$18
        OLD_MATCH = -$14
        NUMBER = -$10
        TEXT = -$C
        OBJECT = -8
        CHOSEN_LINE = -6
        LINE = -4
        PATH = 8
        NAME = $C
        BUTTON = $10
        TITLE = $14
    .endenum
    ; D5: the tree. D6: the bit of a drive. D7: an object, a drive, or a number.
    link a6,#Frame::LOCALS
    movem.l d4-d7,-[a7]
    move.l #SelectorTree,[a7]
    clr.l -[a7]
    move.l [GemGlobals],-[a7]
    CallGem FindResource
    addq.l #8,a7
    move.l #SelectorArea,[a7]
    move.l [SelectorTree],-[a7]
    CallGem CenterDialog
    addq.l #4,a7
    move.w #1,[Frame::MAY_RETRY,a6]
    move.w #1,[KeepsName]
    move.w #FileSelector::FIRST_LINE,[Frame::CHOSEN_LINE,a6]
    CallGem CallDgetdrv
    move.w d0,[SelectorDrive]
    move.w [SelectorDrive],[Frame::OLD_DRIVE,a6]
    move.w [SelectorDrive],d0
    add.w #FileSelector::FIRST_DRIVE,d0
    move.w d0,[Frame::DRIVE_BUTTON,a6]

    ; The memory is for the last path that could be read, for `Fsfirst`, and, as large as it can be, for the names. The
    ; list has to have room for the nine lines.
    move.l #2176,[a7]
    CallGem CallMalloc
    move.l d0,[SelectorMemory]
    tst.l [SelectorMemory]
    beq TellNoMemory
    move.l #256,[a7]
    CallGem CallMalloc
    move.l d0,[SelectorMatch]
    tst.l [SelectorMatch]
    beq GiveBackPaths
    CallGem MeasureFreeMemory
    move.l d0,[Frame::NUMBER,a6]
    move.l #16,-[a7]
    move.l [Frame::NUMBER,a6],-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[MostNames]
    tst.l [Frame::NUMBER,a6]
    beq GiveBackMatch
    cmpi.l #9,[MostNames]
    bge TakeRest
    GiveBackMatch:
    move.l [SelectorMatch],[a7]
    CallGem CallMfree, CallMfree2
    GiveBackPaths:
    move.l [SelectorMemory],[a7]
    CallGem CallMfree, CallMfree2
    TellNoMemory:
    move.w #1,[a7]
    clr.l -[a7]
    move.w #28,-[a7]
    CallGem ShowSystemAlert
    addq.l #6,a7
    clr.w d0
    bra.w Return
    bra Prepare
    TakeRest:
    move.l [Frame::NUMBER,a6],[a7]
    CallGem CallMalloc
    move.l d0,[SelectorNames]
    Prepare:
    move.l [SelectorMemory],[Frame::MEMORY,a6]
    move.l [Frame::MEMORY,a6],[ShownPath]
    move.l [Frame::MEMORY,a6],d0
    add.l #128,d0
    move.l d0,[SelectorMemory]
    move.l #SelectorArea,[a7]
    move.l #CenterArea,-[a7]
    clr.w -[a7]
    CallGem PrepareDialog
    addq.l #6,a7

    ; The path's text is longer than the resource's own, so it is here on the stack.
    move.l [SelectorTree],d5
    move.l d5,d0
    add.l #FileSelector::PATH * ScreenObject::SIZE + ScreenObject::DETAILS,d0
    move.l d0,[Frame::DETAILS,a6]
    movea.l [Frame::DETAILS,a6],a1
    movea.l [a1],a1
    lea [Frame::PATH_TEXT,a6],a0
    move.l a0,[a1]
    pea [Frame::TEXT,a6]
    pea [Frame::TEXT,a6]
    move.l [Frame::TITLE,a6],-[a7]
    move.w #FileSelector::TITLE,-[a7]
    move.l d5,-[a7]
    CallGem SetFieldText
    adda.w #18,a7
    pea [Frame::TEXT,a6]
    move.l #SelectorPath,-[a7]
    move.l #NoPath,-[a7]
    move.w #FileSelector::PATH,-[a7]
    move.l d5,-[a7]
    CallGem SetFieldText
    adda.w #18,a7
    pea [Frame::TEXT,a6]
    move.l #SelectorPattern,-[a7]
    move.l #NoPattern,-[a7]
    move.w #FileSelector::PATTERN,-[a7]
    move.l d5,-[a7]
    CallGem SetFieldText
    adda.w #18,a7
    pea [Frame::TEXT,a6]
    move.l #SelectorName,-[a7]
    move.l #NoFileName,-[a7]
    move.w #FileSelector::NAME,-[a7]
    move.l d5,-[a7]
    CallGem SetFieldText
    adda.w #18,a7

    ; The buttons of the drives that don't exist are pale.
    CallGem ReadDrives
    move.w d0,[Frame::COUNT,a6]
    moveq #1,d6
    clr.w [Frame::OBJECT,a6]
    moveq #FileSelector::FIRST_DRIVE,d7
    bra TestDrive
    PrepareDrive:
    move.w d6,d0
    and.w [Frame::COUNT,a6],d0
    beq IsMissing
    clr.w d0
    bra SetDrive
    IsMissing:
    moveq #ObjectState::DISABLED,d0
    SetDrive:
    movea.l d5,a1
    move.w d7,d2
    mulu #ScreenObject::SIZE,d2
    adda.l d2,a1
    adda.l #ScreenObject::STATE,a1
    move.w d0,[a1]
    lsl.w #1,d6
    addq.w #1,d7
    addq.w #1,[Frame::OBJECT,a6]
    TestDrive:
    cmp.w #FileSelector::LAST_DRIVE,d7
    bls PrepareDrive

    ; All lines are empty at first.
    move.w #FileSelector::FIRST_LINE,[Frame::LINE,a6]
    clr.w d7
    bra TestIfCleared
    ClearLine:
    pea [Frame::TEXT,a6]
    pea [Frame::TEXT,a6]
    move.l #EmptyLine,-[a7]
    move.w [Frame::LINE,a6],-[a7]
    move.l d5,-[a7]
    CallGem SetFieldText
    adda.w #18,a7
    movea.l d5,a0
    move.w [Frame::LINE,a6],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    addq.w #1,[Frame::LINE,a6]
    addq.w #1,d7
    TestIfCleared:
    cmp.w #9,d7
    bcs ClearLine
    move.w #GEMDOS_FGETDTA,[a7]
    CallGem AskGemdos
    move.l d0,[Frame::OLD_MATCH,a6]
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem GetDrawingArea, GetDrawingArea2
    move.l #SelectorArea,[a7]
    CallGem SetDrawingArea

    ; The slider fills its track.
    movea.l d5,a0
    adda.l #FileSelector::SLIDER * ScreenObject::SIZE + ScreenObject::Y,a0
    clr.w [a0]
    movea.l d5,a0
    adda.l #FileSelector::SLIDER * ScreenObject::SIZE + ScreenObject::HEIGHT,a0
    movea.l d5,a1
    adda.l #FileSelector::TRACK * ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w [a1],[a0]
    .if TOS_VERSION >= $206
    clr.l [a7]
    move.w #KEEP_POINTER,-[a7]
    CallGem ChangeMouse
    addq.l #2,a7
    move.l [ArrowShape],[a7]
    CallGem SetMouseShape
    .endif
    move.w #8,[a7]
    clr.w -[a7]
    move.l d5,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    pea [Frame::FORM_NAME,a6]
    move.l [Frame::NAME,a6],-[a7]
    CallGem SplitFileName
    addq.l #8,a7
    move.l [SelectorPath],[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w [SelectorDrive],d0
    add.w #65,d0
    movea.l [ShownPath],a1
    move.b d0,[a1]
    movea.l [ShownPath],a0
    move.b #':',[1,a0]
    move.l [ShownPath],[a7]
    addq.l #2,[a7]
    move.l #RootPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; It starts as if the path had been typed in.
    clr.w [Frame::COUNT,a6]
    clr.w [FirstName]
    clr.w [Frame::LAST_FIRST,a6]
    move.w #FileSelector::PATH,[Frame::OBJECT,a6]
    HandleObject:
    move.w #1,[Frame::STEP,a6]
    move.w [Frame::OBJECT,a6],d0
    bra.w Choose

    ; A click in the slider's track goes on by a page.
    GoPage:
    pea [Frame::SLIDER_Y,a6]
    pea [Frame::SLIDER_X,a6]
    move.w #FileSelector::SLIDER,-[a7]
    move.l d5,-[a7]
    CallGem FindObjectPlace
    adda.w #14,a7
    move.w #9,[Frame::STEP,a6]
    move.w [Frame::MOUSE_Y,a6],d0
    cmp.w [Frame::SLIDER_Y,a6],d0
    ble.w GoUp
    bra GoDown
    MoveSlider:
    move.w #1,[a7]
    CallGem TakeMouse
    move.w #1,[a7]
    move.l #FileSelector::TRACK << 16 | FileSelector::SLIDER,-[a7]
    move.l d5,-[a7]
    CallGem DragObject
    addq.l #8,a7
    move.w d0,[Frame::STEP,a6]
    clr.w [a7]
    CallGem TakeMouse
    move.w [Frame::COUNT,a6],d0
    add.w #-9,d0
    mulu [Frame::STEP,a6],d0
    move.l d0,[Frame::NUMBER,a6]
    move.l #1000,-[a7]
    move.l [Frame::NUMBER,a6],-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[Frame::NUMBER,a6]
    move.l [Frame::NUMBER,a6],d0
    move.w d0,[Frame::STEP,a6]
    move.w [FirstName],d0
    sub.w [Frame::STEP,a6],d0
    move.w d0,[Frame::STEP,a6]
    tst.w [Frame::STEP,a6]
    bge GoUp
    move.w [Frame::STEP,a6],d0
    neg.w d0
    move.w d0,[Frame::STEP,a6]
    GoDown:
    move.w [FirstName],d0
    cmp.w [Frame::LAST_FIRST,a6],d0
    beq.w RunOn
    move.w [FirstName],d0
    add.w [Frame::STEP,a6],d0
    cmp.w [Frame::LAST_FIRST,a6],d0
    bhi GoToEnd
    move.w [Frame::STEP,a6],d0
    add.w d0,[FirstName]
    bra GoneDown
    GoToEnd:
    move.w [Frame::LAST_FIRST,a6],[FirstName]
    GoneDown:
    bra ShowThem
    GoUp:
    tst.w [FirstName]
    beq.w RunOn
    move.w [FirstName],d0
    sub.w [Frame::STEP,a6],d0
    blt GoToStart
    move.w [Frame::STEP,a6],d0
    sub.w d0,[FirstName]
    bra ShowThem
    GoToStart:
    clr.w [FirstName]
    ShowThem:
    move.w [FirstName],[a7]
    CallNear ShowLines
    bra.w RunOn

    ; The last name is cut off the path, and then the one before it is replaced by the pattern.
    GoToParent:
    move.l [SelectorPath],[a7]
    CallNear FindPathEnd
    movea.l d0,a0
    clr.b [a0]
    move.l [SelectorPath],[a7]
    CallNear FindPathEnd
    move.l d0,[a7]
    addq.l #1,[a7]
    move.l [SelectorPattern],-[a7]
    .if TOS_VERSION >= $206
    CallGem CopyTextToEnd
    .else
    CallGem JoinFileName
    .endif
    addq.l #4,a7
    ReadPath:
    movea.l [SelectorPath],a0
    tst.b [a0]
    bne TakePattern
    move.l [SelectorPath],[a7]
    move.l [ShownPath],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    TakePattern:
    move.l #PathEndText,[a7]
    move.l [SelectorPath],-[a7]
    CallNear FindPathEnd
    addq.l #4,a7
    move.l d0,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    cmpi.b #BACKSLASH,[PathEndText]
    bne AddSlash
    tst.b [PathEndText + 1]
    beq AddSlash
    move.l #PatternWithSlash,[a7]
    move.l #PathEndText,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    AddSlash:
    cmpi.b #BACKSLASH,[PathEndText]
    beq TestIfNone
    move.b #BACKSLASH,[PatternWithSlash]
    move.l #PatternWithSlash + 1,[a7]
    move.l #PathEndText,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    TestIfNone:
    tst.b [PathEndText + 1]
    bne ShowIt
    move.l #PatternWithSlash,[a7]
    move.l #RootPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [SelectorPath],[a7]
    move.l #AllNamesPattern,-[a7]
    CallGem AppendText
    addq.l #4,a7
    ShowIt:
    pea [Frame::COUNT,a6]
    pea [Frame::FORM_NAME,a6]
    move.l [SelectorPath],-[a7]
    CallNear ShowSelectorFolder
    adda.w #12,a7
    tst.w d0
    beq Refuse
    move.l [ShownPath],[a7]
    move.l [SelectorPath],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    cmpi.w #9,[Frame::COUNT,a6]
    bls AllAreShown
    move.w [Frame::COUNT,a6],d0
    add.w #-9,d0
    move.w d0,[Frame::LAST_FIRST,a6]
    bra IsShown
    AllAreShown:
    clr.w [Frame::LAST_FIRST,a6]
    IsShown:
    bra ShowDrive

    ; The folder can't be read, so the path of the last one that could is put back. The first time that is the drive's
    ; root, which is then read.
    Refuse:
    move.l [SelectorPath],[a7]
    move.l [ShownPath],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #8,[a7]
    move.w #FileSelector::PATH,-[a7]
    move.l d5,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    tst.w [Frame::MAY_RETRY,a6]
    beq ShowDrive
    clr.w [Frame::MAY_RETRY,a6]
    bra.w ReadPath
    ShowDrive:
    clr.w [Frame::MAY_RETRY,a6]
    cmpi.w #FileSelector::LAST_DRIVE,[Frame::DRIVE_BUTTON,a6]
    bgt TestColon
    move.w #1,[a7]
    clr.w -[a7]
    move.w [Frame::DRIVE_BUTTON,a6],-[a7]
    move.l d5,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    TestColon:
    movea.l [SelectorPath],a0
    cmpi.b #':',[1,a0]
    bne SelectDrive
    movea.l [SelectorPath],a0
    move.b [a0],d0
    ext.w d0
    add.w #-$41,d0
    move.w d0,[SelectorDrive]
    SelectDrive:
    move.w [SelectorDrive],d0
    add.w #FileSelector::FIRST_DRIVE,d0
    move.w d0,[Frame::DRIVE_BUTTON,a6]
    cmpi.w #FileSelector::LAST_DRIVE,[Frame::DRIVE_BUTTON,a6]
    bgt DriveDone
    move.w #1,[a7]
    move.w #ObjectState::SELECTED,-[a7]
    move.w [Frame::DRIVE_BUTTON,a6],-[a7]
    move.l d5,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    DriveDone:
    bra.w RunOn
    GoToDrive:
    move.w [Frame::OBJECT,a6],[Frame::DRIVE_BUTTON,a6]
    move.w [Frame::OBJECT,a6],d7
    add.w #-FileSelector::FIRST_DRIVE,d7
    move.w d7,d0
    add.w #65,d0
    and.w #$FF,d0
    movea.l [SelectorPath],a1
    move.b d0,[a1]
    movea.l [SelectorPath],a0
    move.b #':',[1,a0]
    move.l [SelectorPath],[a7]
    addq.l #2,[a7]
    move.w d7,-[a7]
    addq.w #1,[a7]
    CallGem CallDgetpath
    addq.l #2,a7
    tst.w d0
    beq AddPattern
    bra.w Refuse
    HandleLine:
    move.w [Frame::OBJECT,a6],d7
    add.w #-FileSelector::FIRST_LINE,d7
    move.w d7,d0
    add.w [FirstName],d0
    lsl.w #4,d0
    swap d0
    clr.w d0
    swap d0
    add.l [SelectorNames],d0
    addq.l #1,d0
    move.l d0,[Frame::TEXT,a6]
    move.w d7,d0
    add.w [FirstName],d0
    lsl.w #4,d0
    swap d0
    clr.w d0
    swap d0
    add.l [SelectorNames],d0
    movea.l d0,a0
    move.b [a0],[Frame::MARK,a6]

    ; A 7 marks a folder.
    cmpi.b #7,[Frame::MARK,a6]
    bne TakeName
    move.l [SelectorPath],[a7]
    CallNear FindPathEnd
    move.l d0,[a7]
    addq.l #1,[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem JoinFileName
    addq.l #4,a7
    AddPattern:
    move.l [SelectorPath],[a7]
    move.l #PatternWithSlash,-[a7]
    CallGem AppendText
    addq.l #4,a7
    bra.w ReadPath
    BranchOver bra, LineDone
    TakeName:
    tst.b [Frame::MARK,a6]
    BranchOver beq, LineDone
    move.w #1,[a7]
    clr.w -[a7]
    move.w [Frame::CHOSEN_LINE,a6],-[a7]
    move.l d5,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    movea.l #FileSelector::NAME * ScreenObject::SIZE + ScreenObject::DETAILS,a0
    movea.l [0,a0,d5.l],a0
    move.l [a0],[a7]
    move.l [Frame::TEXT,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w #1,[a7]
    move.w #ObjectState::SELECTED,-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l d5,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    move.w #8,[a7]
    move.w #FileSelector::NAME,-[a7]
    move.l d5,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    move.w [Frame::OBJECT,a6],[Frame::CHOSEN_LINE,a6]

    ; A double click also stands for one on OK.
    move.w [Frame::ANSWER,a6],d0
    and.w #$8000,d0
    beq LineDone
    move.w #1,[a7]
    move.l #FileSelector::OK << 16 | ObjectState::SELECTED,-[a7]
    move.l d5,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    bra.w End
    LineDone:
    bra RunOn
    Ignore:
    bra RunOn
    Choose:
    subq.w #FileSelector::PATH,d0
    cmp.w #FileSelector::UP - FileSelector::PATH,d0
    bhi Ignore
    asl.w #2,d0
    movea.w d0,a0
    adda.l #SelectorRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    RunOn:
    move.w #FileSelector::NAME,[a7]
    move.l d5,-[a7]
    CallGem RunDialog
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    pea [Frame::MOUSE_Y,a6]
    pea [Frame::MOUSE_X,a6]
    CallGem GetMousePlace, GetMousePlace2
    addq.l #8,a7
    move.w [Frame::ANSWER,a6],d0
    and.w #$7FFF,d0
    move.w d0,[Frame::OBJECT,a6]
    .if TOS_VERSION >= $200
    cmpi.w #FileSelector::CANCEL,[Frame::OBJECT,a6]
    beq End
    .endif
    move.l [ShownPath],[a7]
    move.l [SelectorPath],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne TestIfDone
    move.w #1,[a7]
    clr.w -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l d5,-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    move.w #FileSelector::PATH,[Frame::OBJECT,a6]
    bra TestCancel
    TestIfDone:
    cmpi.w #FileSelector::OK,[Frame::OBJECT,a6]
    beq End
    TestCancel:
    cmpi.w #FileSelector::CANCEL,[Frame::OBJECT,a6]
    bne.w HandleObject
    End:
    move.w [Frame::OLD_DRIVE,a6],[a7]
    CallGem CallDsetdrv
    move.l [SelectorMatch],[a7]
    CallGem CallMfree, CallMfree2
    move.l [SelectorNames],[a7]
    CallGem CallMfree, CallMfree2
    move.l [Frame::MEMORY,a6],[a7]
    CallGem CallMfree, CallMfree2
    move.l [Frame::PATH,a6],[a7]
    move.l [SelectorPath],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::NAME,a6],[a7]
    move.l [SelectorName],-[a7]
    CallGem JoinFileName
    addq.l #4,a7
    move.l [Frame::BUTTON,a6],-[a7]
    move.l #FileSelector::OK << 16 | FileSelector::CANCEL,-[a7]
    move.l d5,-[a7]
    CallGem TakeSelection
    addq.l #8,a7
    movea.l [a7]+,a0
    move.w d0,[a0]
    cmp.w #-1,d0
    bne PutBack
    movea.l [Frame::BUTTON,a6],a0
    clr.w [a0]
    PutBack:
    clr.l -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l d5,-[a7]
    CallGem ChangeObject
    adda.w #10,a7
    move.l #SelectorArea,[a7]
    move.l #CenterArea,-[a7]
    move.w #3,-[a7]
    CallGem PrepareDialog
    addq.l #6,a7
    move.l [Frame::OLD_MATCH,a6],[a7]
    CallGem CallFsetdta
    move.l a6,[a7]
    addi.l #Frame::OLD_CLIP,[a7]
    CallGem SetDrawingArea
    .if TOS_VERSION >= $206
    clr.l [a7]
    move.w #KEPT_POINTER,-[a7]
    CallGem ChangeMouse
    addq.l #2,a7
    .endif
    moveq #1,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Reads a folder and shows its names from the first one on.
;; In: a7 = the stack, with the return address, the path with its pattern, the name in the form of <SplitFileName>, and
;;   the address for the number of names, a word
;; Out: d0 = 1, or 0 when there is no such folder, which an alert tells
;; Uses: d1-d2, a0-a2
.proc ShowSelectorFolder
    .enum Frame
        LOCALS = -$18
        PATTERN = -$18
        IGNORED = -8
        TREE = -4
        PATH = 8
        NAME = $C
        COUNT = $10
    .endenum
    ; A5: the address for the number of names. D6: the result. D7: the slider's height.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a5,-[a7]
    movea.l [Frame::COUNT,a6],a5
    move.l [BusyShape],[a7]
    CallGem SetMouseShape
    pea [Frame::PATTERN,a6]
    move.l a5,-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallNear ReadSelectorFolder
    adda.w #16,a7
    tst.w d0
    bne ShowIt
    move.w #GEM_NO_FILE,[a7]
    CallGem ShowGemdosError
    clr.w d6
    bra.w Return
    ShowIt:
    move.w [a5],[NameCount]
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    move.l [Frame::PATH,a6],-[a7]
    move.w #FileSelector::PATH,-[a7]
    CallNear SetSelectorText
    adda.w #14,a7
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::PATTERN,a6]
    move.w #FileSelector::PATTERN,-[a7]
    CallNear SetSelectorText
    adda.w #14,a7
    pea [Frame::IGNORED,a6]
    move.l #SelectorName,-[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #FileSelector::NAME,-[a7]
    CallNear SetSelectorText
    adda.w #14,a7
    move.l [SelectorTree],[Frame::TREE,a6]
    clr.w [FirstName]

    ; The slider is as high as the part of the names that can be seen.
    movea.l [Frame::TREE,a6],a0
    adda.l #FileSelector::TRACK * ScreenObject::SIZE + ScreenObject::HEIGHT,a0
    move.w [a0],d7
    cmpi.w #9,[a5]
    bls SetSlider
    muls #9,d7
    ext.l d7
    divu [a5],d7
    SetSlider:
    movea.l [Frame::TREE,a6],a0
    adda.l #FileSelector::SLIDER * ScreenObject::SIZE + ScreenObject::Y,a0
    clr.w [a0]
    movea.l [Frame::TREE,a6],a0
    adda.l #FileSelector::SLIDER * ScreenObject::SIZE + ScreenObject::HEIGHT,a0
    move.w d7,[a0]
    clr.w [a7]
    CallNear ShowLines
    moveq #1,d6
    Return:
    .if TOS_VERSION >= $206
    clr.l [a7]
    move.w #LAST_POINTER,-[a7]
    CallGem ChangeMouse
    addq.l #2,a7
    .else
    move.l [ArrowShape],[a7]
    CallGem SetMouseShape
    .endif
    move.w d6,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Reads a folder's names into <SelectorNames>: all folders, and the files that fit the pattern. The hidden ones and
;; those of the system are left out.
;; In: a7 = the stack, with the return address, the path with its pattern, the name, the address for the number of
;;   names, a word, and the address for the pattern
;; Out: d0 = 1, or 0 when there is no such folder or drive. With 1 the name is emptied, unless <KeepsName> is set, which
;;   is cleared then.
;; Uses: d1-d2, a0-a2
.proc ReadSelectorFolder
    .enum Frame
        LOCALS = -$A
        END = -$A
        MORE = -6
        DRIVES = -4
        PATH = 8
        NAME = $C
        COUNT = $10
        PATTERN = $14
    .endenum
    ; A5: the path. A4: the pattern. A3: the list. D5: the drive. D6: its bit. D7: the number of names.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    movea.l [Frame::PATTERN,a6],a4
    movea.l [SelectorNames],a3
    clr.b [a4]
    cmpi.b #':',[1,a5]
    bne SameDrive
    move.b [a5],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.b d0,[a5]
    move.b [a5],d5
    ext.w d5
    add.w #-$41,d5
    bra TestDrive
    SameDrive:
    move.w [SelectorDrive],d5
    TestDrive:
    moveq #1,d6
    move.w d5,d0
    asl.l d0,d6
    move.w #BIOS_DRIVES,[a7]
    CallGem AskBios
    move.l d0,[Frame::DRIVES,a6]
    move.l d6,d0
    and.l [Frame::DRIVES,a6],d0
    bne DriveExists
    clr.w d0
    bra.w Return
    DriveExists:
    move.w d5,[a7]
    CallGem CallDsetdrv
    move.l a5,[a7]
    CallNear FindPathEnd
    move.l d0,[Frame::END,a6]
    movea.l [Frame::END,a6],a0
    cmpi.b #BACKSLASH,[a0]
    bne MeasurePattern
    addq.l #1,[Frame::END,a6]
    MeasurePattern:
    .if TOS_VERSION >= $200

    ; A pattern has at most 12 characters, or in TOS 2.05 at most 11.
    move.l [Frame::END,a6],[a7]
    CallGem MeasureText
    cmp.w #MOST_PATTERN_LETTERS,d0
    ble TakePattern
    movea.l [Frame::END,a6],a0
    clr.b [MOST_PATTERN_LETTERS,a0]
    .endif

    ; The folder is read with the pattern `*.*`, so that all its folders are found.
    TakePattern:
    move.l a4,[a7]
    move.l [Frame::END,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [Frame::END,a6],[a7]
    move.l #AllNamesPattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [SelectorMatch],[a7]
    CallGem CallFsetdta
    move.w #55,[a7]
    move.l a5,-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    move.w d0,[Frame::MORE,a6]
    bne FolderExists

    ; An empty folder isn't an error.
    cmpi.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    beq FolderExists
    move.l [Frame::END,a6],[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w d0
    bra.w Return
    FolderExists:
    tst.w [KeepsName]
    bne KeepName
    movea.l [Frame::NAME,a6],a0
    clr.b [a0]
    bra ClearLines
    KeepName:
    clr.w [KeepsName]
    ClearLines:
    clr.w d7
    bra TestIfCleared
    ClearLine:
    move.l a3,d0
    move.w d7,d1
    asl.w #4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    move.l #EmptyName,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    addq.w #1,d7
    TestIfCleared:
    cmp.w #9,d7
    blt ClearLine
    clr.w d7
    bra.w TestIfMore
    HandleName:
    movea.l [SelectorMatch],a0
    move.b [FileMatch::ATTRIBUTES,a0],d0
    ext.w d0
    and.w #HIDDEN_ATTRIBUTE | SYSTEM_ATTRIBUTE,d0
    bne.w Next
    movea.l [SelectorMatch],a0
    btst #4,[FileMatch::ATTRIBUTES,a0]
    beq TestPattern

    ; A name that starts with a point is the folder itself or the one above.
    movea.l [SelectorMatch],a0
    cmpi.b #'.',[FileMatch::NAME,a0]
    beq IsDots
    movea.l a3,a0
    move.w d7,d1
    asl.w #4,d1
    ext.l d1
    adda.l d1,a0
    move.b #7,[a0]
    bra IsFolder
    IsDots:
    bra Next
    IsFolder:
    bra TakeName
    TestPattern:
    move.l [SelectorMatch],[a7]
    addi.l #FileMatch::NAME,[a7]
    move.l a4,-[a7]
    CallGem FitsPattern
    addq.l #4,a7
    tst.w d0
    beq FitsNot
    movea.l a3,a0
    move.w d7,d1
    asl.w #4,d1
    ext.l d1
    adda.l d1,a0
    move.b #' ',[a0]
    bra TakeName
    FitsNot:
    bra Next
    TakeName:
    move.l a3,d0
    move.w d7,d1
    asl.w #4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addq.l #1,[a7]
    move.l [SelectorMatch],-[a7]
    addi.l #FileMatch::NAME,[a7]
    CallGem SplitFileName
    addq.l #4,a7
    addq.w #1,d7
    Next:
    CallGem CallFsnext
    move.w d0,[Frame::MORE,a6]
    TestIfMore:
    tst.w [Frame::MORE,a6]
    beq Sort
    clr.l d0
    move.w d7,d0
    cmp.l [MostNames],d0
    blt.w HandleName
    Sort:
    tst.w d7
    beq PutPatternBack
    move.w d7,[a7]
    move.l a3,-[a7]
    CallNearest SortNames
    addq.l #4,a7
    PutPatternBack:
    move.l [Frame::END,a6],[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [Frame::COUNT,a6],a0
    move.w d7,[a0]
    moveq #1,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Sorts <SelectorNames>. The folders come first, as their mark is the smaller character. It compares names that are
;; half the list apart, then a quarter, and so on.
;; In: a7 = the stack, with the return address, the list and the number of names, a word
;; Uses: d0-d2, a0-a2
.proc SortNames
    .enum Frame
        LOCALS = -$10
        NAME = -$10
        NAMES = 8
        COUNT = $C
    .endenum
    ; A5: the names. D7: the distance. D6: the number of the name that is put in its place. D5: the first of the two
    ; that are compared; the second is D7 behind it.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    movea.l [Frame::NAMES,a6],a5
    move.w [Frame::COUNT,a6],d7
    ext.l d7
    divs #2,d7
    bra.w TestIfDone
    NextDistance:
    move.w d7,d6
    BranchOver bra, TestName
    NextName:
    move.w d6,d5
    sub.w d7,d5
    BranchOver bra, TestIfMore
    Compare:
    move.l a5,d0
    move.w d5,d1
    add.w d7,d1
    asl.w #4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    move.l a5,d0
    move.w d5,d1
    asl.w #4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    CallGem CompareTexts
    addq.l #4,a7
    tst.w d0
    ble NameDone
    move.l a5,d0
    move.w d5,d1
    asl.w #4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    pea [Frame::NAME,a6]
    CallGem CopyText
    addq.l #4,a7
    move.l a5,d0
    move.w d5,d1
    add.w d7,d1
    asl.w #4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    move.l a5,d0
    move.w d5,d1
    asl.w #4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    CallGem CopyText
    addq.l #4,a7
    pea [Frame::NAME,a6]
    move.l a5,d0
    move.w d5,d1
    add.w d7,d1
    asl.w #4,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    CallGem CopyText
    addq.l #8,a7
    sub.w d7,d5
    TestIfMore:
    tst.w d5
    bge Compare
    NameDone:
    addq.w #1,d6
    TestName:
    cmp.w [Frame::COUNT,a6],d6
    BranchOver blt, NextName
    ext.l d7
    divs #2,d7
    TestIfDone:
    tst.w d7
    bgt.w NextDistance
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Shows nine names of the list, and puts the slider where they are.
;; In: a7 = the stack, with the return address and the first name's number, a word
;; Uses: d0-d2, a0-a2
.proc ShowLines
    .enum Frame
        LOCALS = -4
        IGNORED = -4
        FIRST = 8
    .endenum
    ; D4: the tree. D5: the slider's place. D6: the name's number. D7: the object of its line.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]
    moveq #$1B,d7
    move.l [SelectorTree],d4
    move.w [Frame::FIRST,a6],d6
    bra TestIfDone
    NextLine:
    movea.l d4,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::STATE,a0
    clr.w [a0]
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    move.l #EmptyLine2,-[a7]
    move.w d7,-[a7]
    move.l [SelectorTree],-[a7]
    CallGem SetFieldText
    adda.w #18,a7
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    move.w d6,d0
    asl.w #4,d0
    ext.l d0
    add.l [SelectorNames],d0
    move.l d0,-[a7]
    move.w d7,-[a7]
    CallNearest SetSelectorText
    adda.w #14,a7
    addq.w #1,d7
    addq.w #1,d6
    TestIfDone:
    move.w [Frame::FIRST,a6],d0
    add.w #9,d0
    cmp.w d0,d6
    blt NextLine
    movea.l d4,a0
    adda.l #FileSelector::TRACK * ScreenObject::SIZE + ScreenObject::HEIGHT,a0
    move.w [a0],d5
    mulu [FirstName],d5
    tst.w [NameCount]
    beq SetSlider
    ext.l d5
    divu [NameCount],d5
    SetSlider:
    movea.l d4,a0
    adda.l #FileSelector::SLIDER * ScreenObject::SIZE + ScreenObject::Y,a0
    move.w d5,[a0]
    move.w #8,[a7]
    move.w #FileSelector::TRACK,-[a7]
    move.l d4,-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Puts a text into an object of the file selector and draws it.
;; In: a7 = the stack, with the return address, the object, a word, the text, the address for its place in the object,
;;   and the address for its greatest length, a word
;; Uses: d0-d2, a0-a2
.proc SetSelectorText
    .enum Frame
        OBJECT = 8
        TEXT = $A
        PLACE = $E
        LENGTH = $12
    .endenum
    link a6,#-4
    move.l [Frame::LENGTH,a6],[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [SelectorTree],-[a7]
    CallGem SetFieldText
    adda.w #14,a7
    move.w #8,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [SelectorTree],-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    ReturnGem 0
.endproc
