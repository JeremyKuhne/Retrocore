; retrocore: style=strict
;; TOS: THE AES'S SCREEN MANAGER
;;
;; The accessories' start, and the AES's screen manager: a process of its own that looks after the menus and the
;; windows' borders, and tells the programs by messages what the user has done there.

;; Loads an accessory and starts its process. The first one uses the third record of <GemMemory::PROCESSES>, and the
;; others get memory for theirs.
;;
;; When a later one can't be loaded, that memory isn't given back.
;; In: a7 = the stack, with the return address, the address of the file's name, and how many accessories there are, a
;;   word
;; Out: d0 = 1, or 0 when it wasn't loaded
;; Uses: d1-d2, a0-a2
.proc LoadAccessory
    .enum Frame
        .if TOS_VERSION >= $200
        LOCALS = -$A
        PROCESS = -$A
        .else
        LOCALS = -6
        .endif
        PAGE = -6
        IS_READY = -2
        NAME = 8
        COUNT = $C
    .endenum
    ; A5: the name. D7: the handle.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    move.l #GemData + GemMemory::PROGRAM,[a7]
    move.l a5,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w [a7]
    move.l [ProgramPath],-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d7
    tst.w [GemdosFailed]
    bne.w AnswerNo
    tst.w [Frame::COUNT,a6]
    beq KeepFirst
    CallNear MakeProcessMemory
    bra LoadIt
    KeepFirst:
    moveq #1,d0
    LoadIt:
    move.w d0,[Frame::IS_READY,a6]
    tst.w [Frame::IS_READY,a6]
    beq AnswerNo
    pea [Frame::PAGE,a6]
    move.l #GemData + GemMemory::PROGRAM,-[a7]
    move.w d7,-[a7]
    CallGem LoadProgramFile
    adda.w #10,a7
    move.w d0,[Frame::IS_READY,a6]
    move.w d7,[a7]
    CallGem CallFclose
    cmpi.w #-1,[Frame::IS_READY,a6]
    beq AnswerNo
    tst.w [Frame::COUNT,a6]
    bne KeepPage
    move.l [Frame::PAGE,a6],[FirstAccessory]
    bra StartIt
    KeepPage:
    movea.w [AccessoryCount],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #AccessoryPages,a0
    move.l [Frame::PAGE,a6],[a0]
    StartIt:
    move.l [Frame::PAGE,a6],[a7]
    move.l a5,-[a7]
    move.l #StartAccessory,-[a7]
    CallGem StartProcess
    addq.l #8,a7
    .if TOS_VERSION >= $200
    move.l d0,[Frame::PROCESS,a6]
    movea.l [Frame::PROCESS,a6],a0
    ori.w #PROCESS_MUST_CLOSE,[ProcessRecord::STATE,a0]
    .endif
    moveq #1,d0
    bra Return
    AnswerNo:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Starts the accessories: first those of a cartridge, whose number isn't limited, and then, while there are fewer than
;; six, the files `*.ACC` in the root of drive C, or in that of the current drive when C has none. It tries no more than
;; six files. It does nothing about files when <ReadsDesktopFile> is 0.
;; Uses: d0-d2, a0-a2
.proc LoadAccessories
    .enum Frame
        .if TOS_VERSION >= $200
        LOCALS = -$3E
        NAME = -$3E
        FOUND = -$3A
        DRIVE = -8
        .else
        LOCALS = -$40
        NAME = -$40
        FOUND = -$3C
        DRIVE = -$A
        COUNT = -4
        .endif
        IS_FOUND = -2
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    clr.w [AccessoryCount]
    .if TOS_VERSION >= $200
    clr.w [AccessoriesLoaded]
    .else
    clr.w [Frame::COUNT,a6]
    .endif
    CallGem FindCartridgePrograms
    tst.w d0
    beq TestDrives
    CallGem LoadCartridgeAccessories
    .if TOS_VERSION >= $200
    add.w d0,[AccessoriesLoaded]
    .else
    add.w d0,[Frame::COUNT,a6]
    .endif
    TestDrives:
    CallGem ReadDrives
    tst.w d0
    beq.w Return
    tst.w [ReadsDesktopFile]
    beq.w Return
    CallGem CallDgetdrv
    move.w d0,[Frame::DRIVE,a6]
    lea [Frame::FOUND,a6],a0
    move.l a0,[Frame::NAME,a6]
    move.l [Frame::NAME,a6],[a7]
    CallGem CallFsetdta
    CallGem ReadDrives
    and.w #1 << 2,d0
    beq LookForAny
    move.w #2,[a7]
    CallGem CallDsetdrv
    LookForAny:
    move.l #DriveCFolder,[a7]
    CallGem CallDsetpath
    clr.w [a7]
    move.l #AccessoryPattern,-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    tst.w d0
    bne LookForFirst

    ; There are none, so the drive is the one from before.
    move.w [Frame::DRIVE,a6],[a7]
    CallGem CallDsetdrv
    LookForFirst:
    move.l #AccessoryFolder,[a7]
    CallGem CallDsetpath
    clr.w [a7]
    move.l #AccessoryPattern,-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    move.w d0,[Frame::IS_FOUND,a6]
    addi.l #FileMatch::NAME,[Frame::NAME,a6]
    clr.w d7
    bra TestNext
    LoadNext:
    .if TOS_VERSION >= $200
    move.w [AccessoriesLoaded],[a7]
    .else
    move.w [Frame::COUNT,a6],[a7]
    .endif
    move.l [Frame::NAME,a6],-[a7]
    CallNear LoadAccessory
    addq.l #4,a7
    tst.w d0
    beq FindNext
    .if TOS_VERSION >= $200
    addq.w #1,[AccessoriesLoaded]
    .else
    addq.w #1,[Frame::COUNT,a6]
    .endif
    FindNext:
    CallGem CallFsnext
    move.w d0,[Frame::IS_FOUND,a6]
    addq.w #1,d7
    TestNext:
    cmp.w #ACCESSORY_LIMIT,d7
    bge Return
    .if TOS_VERSION >= $200
    cmpi.w #ACCESSORY_LIMIT,[AccessoriesLoaded]
    .else
    cmpi.w #ACCESSORY_LIMIT,[Frame::COUNT,a6]
    .endif
    bge Return
    tst.w [Frame::IS_FOUND,a6]
    bne LoadNext
    Return:
    ReturnGem SAVED_D7
.endproc

;; Gives the accessories' memory back: their environments, their programs, and the memory for their processes.
;; Uses: d0-d2, a0-a2
.proc FreeAccessories
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    tst.l [FirstAccessory]
    beq FreeOthers
    movea.l [FirstAccessory],a0
    move.l [BasePage::ENVIRONMENT,a0],[a7]
    CallGem CallMfree, CallMfree2
    move.l [FirstAccessory],[a7]
    CallGem CallMfree, CallMfree2
    FreeOthers:
    clr.w d7
    bra TestNext
    FreeNext:
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #AccessoryPages,a0
    movea.l [a0],a5
    move.l [BasePage::ENVIRONMENT,a5],[a7]
    CallGem CallMfree, CallMfree2
    move.l a5,[a7]
    CallGem CallMfree, CallMfree2
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #AccessoryRecords,a1
    move.l [0,a0,a1.l],[a7]
    CallGem CallMfree, CallMfree2
    addq.w #1,d7
    TestNext:
    cmp.w [AccessoryCount],d7
    blt FreeNext
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Takes memory for the process of another accessory: its <ProcessRecord>, its <ProcessContext> with the stack, its
;; <ProcessInput>, and five <EventBlock> records more.
;; Out: d0 = 1, or 0 when there isn't enough memory
;; Uses: d1-d2, a0-a2
.proc MakeProcessMemory
    .enum Frame
        LOCALS = -8
        INPUT = -8
        CONTEXT = -4
    .endenum
    ; A4: the events. D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    move.l #ACCESSORY_ROOM,[a7]
    CallGem CallMalloc
    movea.l d0,a3
    move.l a3,d0
    beq.w AnswerNo
    .if TOS_VERSION >= $200
    move.l a3,[a7]
    clr.w -[a7]
    move.w #ACCESSORY_ROOM,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    .endif
    movea.w [AccessoryCount],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #AccessoryRecords,a0
    move.l a3,[a0]
    movea.l a3,a5
    lea [ProcessRecord::SIZE,a3],a0
    move.l a0,[Frame::CONTEXT,a6]
    lea [ACCESSORY_INPUT,a3],a0
    move.l a0,[Frame::INPUT,a6]
    lea [ACCESSORY_EVENTS,a3],a4
    move.l [Frame::INPUT,a6],[a7]
    move.l a5,-[a7]
    CallGem PrepareProcess
    addq.l #4,a7
    move.l [Frame::CONTEXT,a6],[ProcessRecord::CONTEXT,a5]
    move.l [Frame::CONTEXT,a6],d0
    add.l #ACCESSORY_STACK,d0
    movea.l [Frame::CONTEXT,a6],a1
    move.l d0,[ProcessContext::STACK,a1]
    clr.w d7
    bra TestNext
    AddBlock:
    movea.l a4,a0
    move.w d7,d1
    muls #EventBlock::SIZE,d1
    adda.l d1,a0
    move.l [FreeEvents],[a0]
    move.l a4,d0
    move.w d7,d1
    muls #EventBlock::SIZE,d1
    add.l d1,d0
    move.l d0,[FreeEvents]
    addq.w #1,d7
    TestNext:
    cmp.w #5,d7
    blt AddBlock
    moveq #1,d0
    bra Return
    AnswerNo:
    clr.w d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Sends a message, and waits until the mouse's left button isn't pressed. Meanwhile the other processes run.
;; In: a7 = the stack, with the return address, and seven words: the <GemMessageKind>, or 0 to send nothing, the number
;;   of the process, and the message's last five words
;; Uses: d0-d2, a0-a2
.proc SendWhenReleased
    .enum Frame
        KIND = 8
        PROCESS = $A
        WINDOW = $C
        WORD_1 = $E
        WORD_2 = $10
        WORD_3 = $12
        WORD_4 = $14
    .endenum
    link a6,#-4
    tst.w [Frame::KIND,a6]
    beq TestAtOnce
    move.l [Frame::WORD_3,a6],-[a7]
    move.l [Frame::WORD_1,a6],-[a7]
    move.l [Frame::PROCESS,a6],-[a7]
    move.w [Frame::KIND,a6],-[a7]
    move.l #ManagerMessage,-[a7]
    CallGem SendMessage
    adda.w #18,a7
    TestAtOnce:
    bra TestReleased
    LetOthersRun:
    CallGem GiveWay
    TestReleased:
    btst #0,[GemButtons + 1]
    bne LetOthersRun
    ReturnGem 0
.endproc

;; Handles a click on a window. In the window on top it follows the mouse, for the title and the sliders and the box for
;; the size, and tells the window's process what was done to the window's borders. A click on another window only asks
;; for it to come to the top.
;; In: a7 = the stack, with the return address, the window, and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
.proc HandleWindowClick
    .enum Frame
        .if TOS_VERSION >= $206
        LOCALS = -$36
        PROCESS = -$36
        .else
        LOCALS = -$32
        .endif
        TREE = -$22
        SLIDER_TOP = -$1E
        SLIDER_LEFT = -$1C
        PARTS = -$1A
        NEW_HEIGHT = -$18
        NEW_WIDTH = -$16
        NEW_Y = -$14
        NEW_X = -$12
        LIMITS = -$10
        AREA = -8
        WINDOW = 8
        X = $A
        Y = $C
    .endenum
    ; D7: the window. D3: the object of its border that was clicked. D4: the message's kind.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::WINDOW,a6],d7
    move.w d7,d0
    muls #WindowRecord::SIZE,d0
    movea.l d0,a5
    adda.l #GemData,a5
    adda.l #GemMemory::WINDOWS,a5
    clr.w d4
    cmp.w [TopWindow],d7
    bne.w AskForTop
    move.w d7,[a7]
    CallGem BuildBorders
    move.l [BorderTree],[Frame::TREE,a6]
    move.l [Frame::X,a6],-[a7]
    move.l #$A,-[a7]
    move.l [BorderTree],-[a7]
    CallGem FindObject
    adda.w #12,a7
    move.w d0,d3
    pea [Frame::AREA,a6]
    move.w d7,-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem GetWindowPlace
    addq.l #8,a7
    pea [Frame::NEW_HEIGHT,a6]
    pea [Frame::NEW_WIDTH,a6]
    pea [Frame::NEW_Y,a6]
    pea [Frame::NEW_X,a6]
    pea [Frame::AREA,a6]
    CallGem SplitRectangle
    adda.w #20,a7
    move.w [WindowRecord::PARTS,a5],[Frame::PARTS,a6]
    move.w d3,d0
    bra.w ChooseObject

    ; The close box and the full box: the button has to be released on the box too.
    ClickBox:
    clr.w [a7]
    move.w #1,-[a7]
    move.w d3,-[a7]
    move.l [BorderTree],-[a7]
    CallGem WatchObject
    addq.l #8,a7
    tst.w d0
    beq EndBox
    cmp.w #WindowObject::CLOSE_BOX,d3
    bne ClickFull
    moveq #GemMessageKind::CLOSE,d0
    bra KeepKind
    ClickFull:
    moveq #GemMessageKind::FULL_SIZE,d0
    KeepKind:
    move.w d0,d4
    move.w #1,[a7]
    clr.w -[a7]
    move.w d3,-[a7]
    move.l [BorderTree],-[a7]
    CallGem ChangeObject
    addq.l #8,a7
    EndBox:
    bra.w SendStep

    ; The title: the window can be moved to where a piece of it can still be reached. The new place is <Frame::NEW_X>
    ; and <Frame::NEW_Y>.
    DragTitle:
    btst #3,[WindowRecord::PARTS + 1,a5]
    beq EndTitle
    move.w #$2710,[a7]
    move.w [ScreenArea + Rectangle::WIDTH],-[a7]
    move.w [Frame::NEW_WIDTH,a6],d0
    add.w d0,[a7]
    move.w [BoxWidth],d0
    sub.w d0,[a7]
    subq.w #6,[a7]
    move.w [BoxHeight],-[a7]
    clr.w -[a7]
    pea [Frame::LIMITS,a6]
    CallGem MakeRectangle
    adda.w #10,a7
    pea [Frame::NEW_Y,a6]
    pea [Frame::NEW_X,a6]
    pea [Frame::LIMITS,a6]
    move.w [Frame::NEW_Y,a6],-[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    move.w [Frame::NEW_HEIGHT,a6],-[a7]
    move.w [Frame::NEW_WIDTH,a6],-[a7]
    CallGem DragBox
    adda.w #20,a7
    moveq #GemMessageKind::MOVE,d4
    EndTitle:
    bra.w SendStep

    ; The box for the size: the window can't get smaller than its bars need. The work area less the window is for the
    ; second box that <DragCorner> shows, that of the work area.
    DragSize:
    btst #5,[Frame::PARTS + 1,a6]
    beq.w EndSize
    pea [Frame::AREA,a6]
    move.w d7,-[a7]
    move.w #WindowPlace::WORK,-[a7]
    CallGem GetWindowPlace
    addq.l #8,a7
    move.w [Frame::NEW_X,a6],d0
    sub.w d0,[Frame::AREA,a6]
    move.w [Frame::NEW_Y,a6],d0
    sub.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.w [Frame::NEW_WIDTH,a6],d0
    sub.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.w [Frame::NEW_HEIGHT,a6],d0
    sub.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    move.w [LetterWidth],d6
    move.w [LetterHeight],d5
    move.w [WindowRecord::PARTS,a5],d0
    and.w #WindowPart::LEFT_ARROW | WindowPart::RIGHT_ARROW | WindowPart::SLIDER_X,d0
    beq TestBarY
    move.w [BoxWidth],d6
    muls #7,d6
    TestBarY:
    move.w [WindowRecord::PARTS,a5],d0
    and.w #WindowPart::UP_ARROW | WindowPart::DOWN_ARROW | WindowPart::SLIDER_Y,d0
    beq FollowCorner
    move.w [BoxHeight],d5
    muls #7,d5
    FollowCorner:
    pea [Frame::NEW_HEIGHT,a6]
    pea [Frame::NEW_WIDTH,a6]
    pea [Frame::AREA,a6]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w [Frame::NEW_Y,a6],-[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    CallGem DragCorner
    adda.w #20,a7
    moveq #GemMessageKind::SIZE,d4
    EndSize:
    bra.w SendStep

    ; A track: whether the click is before its slider or behind it. The slider's object is the next one, and stands for
    ; behind.
    ClickTrack:
    pea [Frame::SLIDER_TOP,a6]
    pea [Frame::SLIDER_LEFT,a6]
    move.w d3,-[a7]
    addq.w #1,[a7]
    move.l [BorderTree],-[a7]
    CallGem FindObjectPlace
    adda.w #14,a7
    cmp.w #WindowObject::TRACK_X,d3
    bne TestTrackY
    move.w [Frame::X,a6],d0
    cmp.w [Frame::SLIDER_LEFT,a6],d0
    blt EndTrackX
    addq.w #1,d3
    EndTrackX:
    bra ClickArrow
    TestTrackY:
    move.w [Frame::Y,a6],d0
    cmp.w [Frame::SLIDER_TOP,a6],d0
    blt ClickArrow
    addq.w #1,d3
    ClickArrow:
    moveq #GemMessageKind::STEP,d4
    bra SendStep
    DragSlider:
    cmp.w #WindowObject::SLIDER_X,d3
    bne SlideDown
    moveq #GemMessageKind::SLIDE_ACROSS,d0
    bra KeepSlider
    SlideDown:
    moveq #GemMessageKind::SLIDE_DOWN,d0
    KeepSlider:
    move.w d0,d4
    cmp.w #WindowObject::SLIDER_Y,d3
    beq IsVertical
    clr.w [a7]
    bra FollowSlider
    IsVertical:
    move.w #1,[a7]
    FollowSlider:
    move.w d3,-[a7]
    move.w d3,-[a7]
    subq.w #1,[a7]
    move.l [BorderTree],-[a7]
    CallGem DragObject
    addq.l #8,a7
    move.w d0,[Frame::NEW_X,a6]
    bra SendStep
    ChooseObject:
    subq.w #2,d0
    cmp.w #16,d0
    bhi SendStep
    asl.w #2,d0
    movea.w d0,a0
    adda.l #BorderRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; A step is sent again and again while the button is pressed, whenever a program has taken a message since. The wait
    ; after the first one is that for a double click. The programs can draw meanwhile.
    SendStep:
    cmp.w #GemMessageKind::STEP,d4
    BranchOver bne, SendOther
    movea.w d3,a0
    adda.w #-WindowObject::UP_ARROW & $FFFF,a0
    adda.l a0,a0
    adda.l #BarSteps,a0
    move.w [a0],[Frame::NEW_X,a6]
    clr.w [a7]
    CallGem LockScreen
    moveq #1,d3
    .if TOS_VERSION >= $206
    move.l [WindowRecord::PROCESS,a5],[Frame::PROCESS,a6]
    SendAgain:
    movea.l [Frame::PROCESS,a6],a0
    cmpi.w #PROCESS_WAITS,[ProcessRecord::STATE,a0]
    bne KeepStep
    .else
    SendAgain:
    tst.w [StepIsSent]
    bne LetOthersRun
    .endif
    move.w [Frame::NEW_HEIGHT,a6],[a7]
    move.w [Frame::NEW_WIDTH,a6],-[a7]
    move.w [Frame::NEW_Y,a6],-[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    move.w d7,-[a7]
    movea.l [WindowRecord::PROCESS,a5],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w d4,-[a7]
    move.l #ManagerMessage,-[a7]
    CallGem SendMessage
    adda.w #16,a7
    .if TOS_VERSION >= $206
    bra LetOthersRun

    ; A program that doesn't wait finds the message in its record.
    KeepStep:
    movea.l [Frame::PROCESS,a6],a0
    tst.w [ProcessRecord::HAS_STEP,a0]
    bne LetOthersRun
    movea.l [Frame::PROCESS,a6],a0
    move.w #1,[ProcessRecord::HAS_STEP,a0]
    movea.l [Frame::PROCESS,a6],a0
    move.w d4,[ProcessRecord::STEP,a0]
    movea.l [Frame::PROCESS,a6],a0
    movea.l [CurrentProcess],a1
    move.w [ProcessRecord::ID,a1],[ProcessRecord::STEP + GemMessage::SENDER,a0]
    movea.l [Frame::PROCESS,a6],a0
    move.w #16,[ProcessRecord::STEP + 4,a0]
    movea.l [Frame::PROCESS,a6],a0
    move.w d7,[ProcessRecord::STEP + GemMessage::WINDOW,a0]
    movea.l [Frame::PROCESS,a6],a0
    move.w [Frame::NEW_X,a6],[ProcessRecord::STEP + 8,a0]
    movea.l [Frame::PROCESS,a6],a0
    move.w [Frame::NEW_Y,a6],[ProcessRecord::STEP + 10,a0]
    movea.l [Frame::PROCESS,a6],a0
    move.w [Frame::NEW_WIDTH,a6],[ProcessRecord::STEP + 12,a0]
    movea.l [Frame::PROCESS,a6],a0
    move.w [Frame::NEW_HEIGHT,a6],[ProcessRecord::STEP + 14,a0]
    .else
    move.w #1,[StepIsSent]
    .endif
    LetOthersRun:
    CallGem GiveWay
    tst.w d3
    beq TestPressed
    clr.w d3
    movea.w [ClickTime],a0
    move.l a0,[a7]
    CallGem WaitTicks
    TestPressed:
    btst #0,[GemButtons + 1]
    .if TOS_VERSION >= $206
    bne.w SendAgain
    .else
    bne SendAgain
    .endif
    move.w #1,[a7]
    CallGem LockScreen
    bra Return
    SendOther:
    bra SendKind
    AskForTop:
    moveq #GemMessageKind::TO_TOP,d4
    SendKind:
    move.w [Frame::NEW_HEIGHT,a6],[a7]
    move.w [Frame::NEW_WIDTH,a6],-[a7]
    move.w [Frame::NEW_Y,a6],-[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    move.w d7,-[a7]
    movea.l [WindowRecord::PROCESS,a5],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w d4,-[a7]
    CallNear SendWhenReleased
    adda.w #12,a7
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Handles a click outside of the work area of the window on top; up to TOS 1.62 not one that <ShowMenuBar> has made up.
;; In: a7 = the stack, with the return address and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
.proc HandleBorderClick
    .enum Frame
        X = 8
        Y = $A
    .endenum
    ; D5: the window.
    link a6,#0
    movem.l d4-d7,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    .if TOS_VERSION < $200
    tst.w [SkippedClicks]
    beq FindWindow
    subq.w #1,[SkippedClicks]
    bra Return
    FindWindow:
    .endif
    move.w d6,[a7]
    move.w d7,-[a7]
    CallGem FindWindowAt
    addq.l #2,a7
    move.w d0,d5
    .if TOS_VERSION < $200
    tst.w d5
    .endif
    ble Return
    move.w d6,[a7]
    move.w d7,-[a7]
    move.w d5,-[a7]
    CallNear HandleWindowClick
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; When the mouse has come to the menu's titles: shows the menus, and tells about a choice. For an accessory's line it
;; is the accessory that gets the message, and otherwise the first program, though it is meant to be the process that
;; has shown the menu.
;; In: a7 = the stack, with the return address and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
.proc HandleMenuBar
    .enum Frame
        LOCALS = -4
        ITEM = -4
        TITLE = -2
        X = 8
        Y = $A
    .endenum
    ; D6: the kind. D7: the process.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    tst.l [MenuTree]
    beq.w Return
    move.l #MenuTitlesArea,[a7]
    move.l [Frame::X,a6],-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq.w Return
    clr.w d6
    pea [Frame::ITEM,a6]
    pea [Frame::TITLE,a6]
    CallGem TrackMenu
    addq.l #8,a7
    tst.w d0
    beq SendIt

    ; The accessories' lines are in the first menu, whose title is the object 3.
    tst.w [AccessoryNameCount]
    beq TellOwner
    cmpi.w #3,[Frame::TITLE,a6]
    bne TellOwner
    move.w [Frame::ITEM,a6],d0
    cmp.w [FirstAccessoryLine],d0
    blt TellOwner
    move.w [FirstAccessoryLine],d0
    sub.w d0,[Frame::ITEM,a6]
    movea.w [Frame::ITEM,a6],a0
    adda.l a0,a0
    adda.l #AccessoryOwners,a0
    move.w [a0],d7
    move.w #1,[a7]
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #ObjectState::SELECTED,-[a7]
    move.w [Frame::TITLE,a6],-[a7]
    move.l [MenuTree],-[a7]
    CallGem ChangeObjectState
    adda.w #12,a7
    moveq #GemMessageKind::OPEN_ACCESSORY,d6
    bra SendIt

    ; The number that <MenuProcess> has here is always 0, the first program's, whatever process shows the menu.
    TellOwner:
    move.w [MenuProcess],d7
    moveq #GemMessageKind::MENU_CHOSEN,d6
    SendIt:
    clr.w [a7]
    clr.l -[a7]
    move.w [Frame::ITEM,a6],-[a7]
    move.w [Frame::TITLE,a6],-[a7]
    move.w d7,-[a7]
    move.w d6,-[a7]
    CallNear SendWhenReleased
    adda.w #12,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Gives a process the keyboard and the mouse, and a rectangle where clicks are always its own.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, and the rectangle's address
;; Uses: d0-d2, a0-a2
.proc GiveMouse
    .enum Frame
        PROCESS = 8
        AREA = $C
    .endenum
    link a6,#-4
    move.l #OwnedArea,[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l [Frame::PROCESS,a6],d0
    move.l d0,[MouseOwner]
    move.l d0,[AreaOwner]
    move.w [GemMouseY],[a7]
    move.w [GemMouseX],-[a7]
    move.l [MouseOwner],-[a7]
    CallGem TellMousePlace
    addq.l #6,a7
    move.w #1,[a7]
    move.w [GemButtons],-[a7]
    move.l [MouseOwner],-[a7]
    CallGem TellButtons
    addq.l #6,a7
    move.l [Frame::PROCESS,a6],[KeyboardOwner]
    ReturnGem 0
.endproc

;; What the screen manager's process does, without an end: waits for a click that is for it, or for the mouse to come to
;; the menu.
.proc RunScreenManager
    .enum Frame
        LOCALS = -$C
        ANSWERS = -$C
    .endenum
    ; D7: the events.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.l #MenuArea,[a7]
    move.l #MenuBarArea,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    clr.w [LeavesMenu]
    bra Repeat
    WaitAgain:
    CallGem GiveTopWindowMouse
    pea [Frame::ANSWERS,a6]
    clr.l -[a7]
    move.l #LEFT_CLICK,-[a7]
    clr.l -[a7]
    move.l #LeavesMenu,-[a7]
    move.l #LeavesMenu,-[a7]
    move.w #GemEvent::KEY | GemEvent::BUTTON | GemEvent::PLACE_1,-[a7]
    CallGem WaitForEvents
    adda.w #26,a7
    move.w d0,d7
    move.w #1,[a7]
    CallGem LockScreen
    btst #1,d7
    beq TestMenu
    move.l [Frame::ANSWERS,a6],-[a7]
    CallNear HandleBorderClick
    addq.l #4,a7
    TestMenu:
    btst #2,d7
    beq Unlock
    move.l [Frame::ANSWERS,a6],-[a7]
    CallNear HandleMenuBar
    addq.l #4,a7
    Unlock:
    clr.w [a7]
    CallGem LockScreen
    Repeat:
    bra WaitAgain
    ReturnGem SAVED_D7
.endproc

;; Makes the process of the screen manager.
;; Out: d0 = its <ProcessRecord>
;; Uses: d1-d2, a0-a2
.proc StartScreenManager
    ; D7: the routine.
    link a6,#-4
    movem.l d6-d7,-[a7]
    clr.w [AccessoryNameCount]
    clr.w [FirstAccessoryLine]
    move.l #RunScreenManager,d7
    move.l d7,[a7]
    move.l #ScreenManagerName,-[a7]
    move.l #RunScreenManager,-[a7]
    CallGem StartProcess
    addq.l #8,a7
    ReturnGem SAVED_D7
.endproc

;; Has the AES use the mouse pointer for itself, as an arrow that is shown, or gives it back as it was before.
;; In: a7 = the stack, with the return address, and a word, not 0 to take the pointer
;; Uses: d0-d2, a0-a2
.proc TakePointer
    .enum Frame
        TAKES_IT = 8
    .endenum
    link a6,#-4
    tst.w [Frame::TAKES_IT,a6]
    beq GiveBack
    CallGem KeepMouseShape
    move.w [MouseIsShown],[WasMouseShown]
    move.w [MouseHides],[MouseHidesBefore]
    move.l [ArrowShape],[a7]
    .if TOS_VERSION >= $206
    CallGem PutMouseShape
    .else
    CallGem SetMouseShape
    .endif
    tst.w [MouseIsShown]
    bne ClearHides
    clr.w [a7]
    move.w #VDI_SHOW_POINTER,-[a7]
    CallGem CallVdiWithWord, CallVdiWithWord2
    addq.l #2,a7
    move.w #1,[MouseIsShown]
    ClearHides:
    clr.w [MouseHides]
    bra Return
    GiveBack:
    clr.l [a7]
    move.w #VDI_HIDE_POINTER,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    CallGem RestoreMouseShape
    clr.w [MouseIsShown]
    tst.w [WasMouseShown]
    beq RestoreHides
    clr.l [a7]
    move.w #VDI_SHOW_POINTER,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w #1,[MouseIsShown]
    RestoreHides:
    move.w [MouseHidesBefore],[MouseHides]
    Return:
    ReturnGem 0
.endproc

;; Gives the process that runs the mouse and the keyboard alone, and switches the menu off, or ends that. It does
;; nothing more when it is called again before the end.
;;
;; Taking it also takes the screen, as <LockScreen> does, until the end.
;; In: a7 = the stack, with the return address, and a word, not 0 to take the mouse
;; Uses: d0-d2, a0-a2
.proc TakeMouse
    .enum Frame
        TAKES_IT = 8
    .endenum
    link a6,#-4
    tst.w [Frame::TAKES_IT,a6]
    beq GiveBack
    move.w #1,[a7]
    CallGem LockScreen
    tst.w [DialogDepth]
    bne CountIt
    move.l [MenuTree],[MenuBefore]
    clr.l [MenuTree]
    move.l #OwnedAreaBefore,[a7]
    move.l #OwnedArea,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l [MouseOwner],[MouseOwnerBefore]
    move.l [KeyboardOwner],[KeyboardOwnerBefore]
    move.l #ScreenArea,[a7]
    move.l [CurrentProcess],-[a7]
    CallNear GiveMouse
    addq.l #4,a7
    CountIt:
    addq.w #1,[DialogDepth]
    bra Return
    GiveBack:
    subq.w #1,[DialogDepth]
    tst.w [DialogDepth]
    bne Unlock
    move.l #OwnedAreaBefore,[a7]
    move.l [KeyboardOwnerBefore],-[a7]
    CallNear GiveMouse
    addq.l #4,a7
    move.l [MenuBefore],[MenuTree]
    Unlock:
    clr.w [a7]
    CallGem LockScreen
    Return:
    ReturnGem 0
.endproc
