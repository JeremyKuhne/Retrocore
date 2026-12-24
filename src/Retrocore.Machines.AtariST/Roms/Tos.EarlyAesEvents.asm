; retrocore: style=strict
;; TOS 1.00 AND 1.02: ACCESSORIES, EVENT BLOCKS AND THE SCREEN MANAGER
;;
;; The records of the events, the start of the accessories, and the AES's own process, which handles the menu bar and
;; the windows' borders. Tos.AesEvents.asm has the later versions'. Tos.asm describes the system as a whole.

;; Takes a free <EventBlock> and clears it.
;; Out: d0 = its address, or 0 when there is none left
;; Uses: d1-d2, a0-a2
.proc TakeEventBlock
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [FreeEvents],a5
    move.l a5,d0
    beq Return
    movea.l [FreeEvents],a0
    move.l [a0],[FreeEvents]
    move.l a5,[a7]
    clr.w -[a7]
    move.w #EventBlock::SIZE,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    Return:
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Puts an event at the start of a list.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the address of the list's start
;; Uses: d0-d2, a0-a2
.proc AddEvent
    .enum Frame
        EVENT = 8
        LIST = $C
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    movea.l [Frame::LIST,a6],a3
    suba.l [LinkDistance],a3
    movea.l [Frame::LIST,a6],a0
    movea.l [a0],a4
    move.l a3,[EventBlock::BEFORE,a5]
    move.l a5,[EventBlock::NEXT,a3]
    move.l a4,[EventBlock::NEXT,a5]
    move.l a4,d0
    beq Return
    move.l a5,[EventBlock::BEFORE,a4]
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Takes an event that isn't awaited any more out of its list, and gives its block back.
;; In: a7 = the stack, with the return address and the <EventBlock>
;; Uses: d0-d2, a0-a2
.proc DropEvent
    .enum Frame
        EVENT = 8
    .endenum
    ; D7: the ticks.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    movea.l [EventBlock::BEFORE,a5],a0
    move.l [EventBlock::NEXT,a5],[EventBlock::NEXT,a0]
    tst.l [EventBlock::NEXT,a5]
    beq GiveBack
    movea.l [EventBlock::NEXT,a5],a0
    move.l [EventBlock::BEFORE,a5],[EventBlock::BEFORE,a0]

    ; Times are counted from the event before, so the next one's gets longer by this one's.
    btst #2,[EventBlock::FLAGS + 1,a5]
    beq GiveBack
    movea.l [EventBlock::NEXT,a5],a0
    move.l [EventBlock::WAITS_FOR,a0],d7
    add.l [EventBlock::WAITS_FOR,a5],d7
    movea.l [EventBlock::NEXT,a5],a0
    move.l d7,[EventBlock::WAITS_FOR,a0]
    GiveBack:
    move.l [FreeEvents],[a5]
    move.l a5,[FreeEvents]
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Waits until one of some events has happened.
;; In: a7 = the stack, with the return address and the events' bits, a word
;; Out: d0 = the bits of all events of the process that have happened, a word
;; Uses: d1-d2, a0-a2
.proc AwaitEvents
    .enum Frame
        EVENTS = 8
    .endenum
    link a6,#-4
    movea.l [CurrentProcess],a0
    move.w [Frame::EVENTS,a6],[ProcessRecord::AWAITED_EVENTS,a0]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::HAPPENED_EVENTS,a0],d0
    and.w [Frame::EVENTS,a6],d0
    bne TellEvents
    movea.l [CurrentProcess],a0
    move.w #1,[ProcessRecord::STATE,a0]
    CallGem GiveWay
    TellEvents:
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::HAPPENED_EVENTS,a0],d0
    ReturnGem 0
.endproc

;; Has the process wait for something: gives it a block, and puts that into the right list. What has already happened
;; gets into <FinishedEvents> at once.
;;
;; There are faults. Without a free block it goes on with the address 0. And a time is counted from when <TimerEvents>
;; was last brought up to date, <TicksPassed> ago, so when another event comes first, this one is that much too early.
;; In: a7 = the stack, with the return address, the <EventKind>, a word, and its argument, a long
;; Out: d0 = the event's bit, a word
;; Uses: d1-d2, a0-a2
.proc StartEvent
    .enum Frame
        KIND = 8
        ARGUMENT = $A
    .endenum
    ; D7: the argument.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    move.l [Frame::ARGUMENT,a6],d7
    CallGem TakeEventBlock
    movea.l d0,a5
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::EVENTS,a0],[a5]
    movea.l [CurrentProcess],a0
    move.l a5,[ProcessRecord::EVENTS,a0]
    move.l [CurrentProcess],[EventBlock::PROCESS,a5]
    clr.w d0
    ext.l d0
    move.l d0,[EventBlock::BEFORE,a5]
    move.w d0,[EventBlock::FLAGS,a5]

    ; The first bit that the process doesn't use.
    move.w #1,[EventBlock::MASK,a5]
    bra TestBit
    TryNextBit:
    lsl [EventBlock::MASK,a5]
    TestBit:
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::USED_EVENTS,a0],d0
    and.w [EventBlock::MASK,a5],d0
    bne TryNextBit
    move.w [EventBlock::MASK,a5],d0
    movea.l [CurrentProcess],a1
    or.w d0,[ProcessRecord::USED_EVENTS,a1]
    move.w [Frame::KIND,a6],d0
    bra ChooseKind
    StartReading:
    move.l d7,[a7]
    move.l a5,-[a7]
    clr.w -[a7]
    CallGem UseQueue
    addq.l #6,a7
    bra Return
    StartWriting:
    move.l d7,[a7]
    move.l a5,-[a7]
    move.w #1,-[a7]
    CallGem UseQueue
    addq.l #6,a7
    bra Return
    StartTime:
    move.l d7,[a7]
    move.l a5,-[a7]
    CallGem StartTimeEvent
    addq.l #4,a7
    bra Return
    StartLock:
    move.l d7,[a7]
    move.l a5,-[a7]
    CallGem AwaitLock
    addq.l #4,a7
    bra Return
    StartKey:
    move.l d7,[a7]
    move.l a5,-[a7]
    CallGem StartKeyEvent
    addq.l #4,a7
    bra Return
    StartPlace:
    move.l d7,[a7]
    move.l a5,-[a7]
    CallGem StartMouseEvent
    addq.l #4,a7
    bra Return
    StartButton:
    move.l d7,[a7]
    move.l a5,-[a7]
    CallGem StartButtonEvent
    addq.l #4,a7
    bra Return
    ChooseKind:
    subq.w #1,d0
    cmp.w #6,d0
    bhi Return
    asl.w #2,d0
    movea.w d0,a0
    adda.l #EventRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    move.w [EventBlock::MASK,a5],d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Takes the answer of an event that has happened, and gives the block back.
;; In: a7 = the stack, with the return address and the event's bit, a word
;; Out: d0 = the low word of <EventBlock::ANSWER>, or 100 when the process has no such event, or 101 when it hasn't
;;   happened; from TOS 1.02 on AnsweredButtons = the answer's high word, only when it is taken
;; Uses: d1-d2, a0-a2
.proc TakeEvent
    .enum Frame
        LOCALS = -2
        ANSWER = -2
        EVENT = 8
    .endenum
    ; D7: the event.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    move.w [Frame::EVENT,a6],d7
    movea.l [CurrentProcess],a4
    adda.l #ProcessRecord::EVENTS,a4
    movea.l [a4],a5
    bra FindEvent
    TestEvent:
    cmp.w [EventBlock::MASK,a5],d7
    beq TestIfFound
    movea.l a5,a4
    movea.l [a4],a5
    FindEvent:
    move.l a5,d0
    bne TestEvent
    TestIfFound:
    move.l a5,d0
    bne TestIfFinished
    moveq #100,d0
    bra.w Return
    TestIfFinished:
    movea.l [FinishedEvents],a3
    bra TestFinished
    TryNextFinished:
    movea.l [EventBlock::NEXT,a3],a3
    TestFinished:
    cmpa.l a5,a3
    beq TestIfThere
    move.l a3,d0
    bne TryNextFinished
    TestIfThere:
    move.l a3,d0
    bne TakeOut
    moveq #101,d0
    bra Return
    TakeOut:
    movea.l [EventBlock::BEFORE,a3],a0
    move.l [EventBlock::NEXT,a3],[EventBlock::NEXT,a0]
    tst.l [EventBlock::NEXT,a3]
    beq ClearBits
    movea.l [EventBlock::NEXT,a3],a0
    move.l [EventBlock::BEFORE,a3],[EventBlock::BEFORE,a0]
    ClearBits:
    move.l [a5],[a4]
    move.w d7,d0
    not.w d0
    movea.l [CurrentProcess],a1
    and.w d0,[ProcessRecord::USED_EVENTS,a1]
    move.w d7,d0
    not.w d0
    movea.l [CurrentProcess],a1
    and.w d0,[ProcessRecord::AWAITED_EVENTS,a1]
    move.w d7,d0
    not.w d0
    movea.l [CurrentProcess],a1
    and.w d0,[ProcessRecord::HAPPENED_EVENTS,a1]
    move.l [EventBlock::ANSWER,a5],d0
    move.w d0,[Frame::ANSWER,a6]
    move.l [FreeEvents],[a5]
    move.l a5,[FreeEvents]
    .if TOS_VERSION >= $102
    move.l [EventBlock::ANSWER,a5],d0
    moveq #16,d1
    asr.l d1,d0
    move.w d0,[AnsweredButtons]
    .endif
    move.w [Frame::ANSWER,a6],d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Ends the wait for some events: those that haven't happened are taken back.
;;
;; <ClickWaiters> isn't changed, so an event for several clicks that is taken back still counts there.
;; In: a7 = the stack, with the return address and the events' bits, a word
;; Out: d0 = the bits of those that have happened, a word
;; Uses: d1-d2, a0-a2
.proc CancelEvents
    .enum Frame
        EVENTS = 8
    .endenum
    ; D6: the flags of an event. D7: the answer.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]

    ; The events that haven't happened are dropped.
    clr.w d7
    movea.l [CurrentProcess],a4
    adda.l #ProcessRecord::EVENTS,a4
    movea.l [a4],a5
    bra TestIfMore
    TestEvent:
    move.w [EventBlock::MASK,a5],d0
    and.w [Frame::EVENTS,a6],d0
    beq TryNext
    move.w [EventBlock::FLAGS,a5],d6
    btst #0,d6
    bne KeepHappened
    btst #1,d6
    beq DropIt
    KeepHappened:
    or.w [EventBlock::MASK,a5],d7
    bra TryNext
    DropIt:
    move.l [a5],[a4]
    move.l a5,[a7]
    CallGem DropEvent
    move.w [EventBlock::MASK,a5],d0
    not.w d0
    movea.l [CurrentProcess],a1
    and.w d0,[ProcessRecord::USED_EVENTS,a1]
    move.w [EventBlock::MASK,a5],d0
    not.w d0
    movea.l [CurrentProcess],a1
    and.w d0,[ProcessRecord::AWAITED_EVENTS,a1]
    movea.l a4,a5
    TryNext:
    movea.l a5,a4
    movea.l [a4],a5
    TestIfMore:
    move.l a5,d0
    bne TestEvent
    move.w d7,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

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
        LOCALS = -6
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
    bne.w AnswerNotOpened
    tst.w [Frame::COUNT,a6]
    beq KeepFirst
    CallGem MakeProcessMemory
    move.w d0,[Frame::IS_READY,a6]
    bra LoadIt
    KeepFirst:
    move.w #1,[Frame::IS_READY,a6]
    LoadIt:
    tst.w [Frame::IS_READY,a6]
    beq AnswerNo
    move.l a6,[a7]
    subq.l #-Frame::PAGE,[a7]
    move.l #GemData + GemMemory::PROGRAM,-[a7]
    move.w d7,-[a7]
    CallGem LoadProgramFile
    addq.l #6,a7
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
    moveq #1,d0
    bra Return
    AnswerNo:
    clr.w d0
    bra Return
    bra Return
    AnswerNotOpened:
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
        LOCALS = -$12
        NAME = -$12
        TRANSFER = -$E
        DRIVE = -$A
        COUNT = -4
        IS_FOUND = -2
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    clr.w [AccessoryCount]
    clr.w [Frame::COUNT,a6]
    CallGem FindCartridgePrograms
    tst.w d0
    beq TestDrives
    CallGem LoadCartridgeAccessories
    add.w d0,[Frame::COUNT,a6]
    TestDrives:
    CallGem ReadDrives
    tst.w d0
    beq.w SkipFiles
    tst.w [ReadsDesktopFile]
    beq.w SkipFiles
    CallGem CallDgetdrv
    move.w d0,[Frame::DRIVE,a6]
    move.l #50,[a7]
    CallGem CallMalloc
    move.l d0,[Frame::TRANSFER,a6]
    move.l [Frame::TRANSFER,a6],[Frame::NAME,a6]
    move.l [Frame::TRANSFER,a6],[a7]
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
    move.w d0,[Frame::IS_FOUND,a6]
    tst.w [Frame::IS_FOUND,a6]
    bne LookForFirst

    ; There are none, so the drive is the one from before.
    move.w [Frame::DRIVE,a6],[a7]
    CallGem CallDsetdrv
    LookForFirst:
    move.l #AccessoryFolder,[a7]
    CallGem CallDsetpath
    clr.w [a7]
    move.l #AccessoryPatternAgain,-[a7]
    CallGem CallFsfirst
    addq.l #4,a7
    move.w d0,[Frame::IS_FOUND,a6]
    addi.l #FileMatch::NAME,[Frame::NAME,a6]
    clr.w d7
    bra TestNext
    LoadNext:
    move.w [Frame::COUNT,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem LoadAccessory
    addq.l #4,a7
    move.w d0,[Frame::IS_FOUND,a6]
    tst.w [Frame::IS_FOUND,a6]
    beq FindNext
    addq.w #1,[Frame::COUNT,a6]
    FindNext:
    CallGem CallFsnext
    move.w d0,[Frame::IS_FOUND,a6]
    addq.w #1,d7
    TestNext:
    cmp.w #ACCESSORY_LIMIT,d7
    bge Return
    cmpi.w #ACCESSORY_LIMIT,[Frame::COUNT,a6]
    bge Return
    tst.w [Frame::IS_FOUND,a6]
    bne LoadNext
    Return:
    move.l [Frame::TRANSFER,a6],[a7]
    CallGem CallMfree, CallMfree2
    SkipFiles:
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
    movea.w [AccessoryCount],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #AccessoryRecords,a0
    move.l a3,[a0]
    movea.l a3,a5
    lea [$B8,a3],a0
    move.l a0,[Frame::CONTEXT,a6]
    lea [$802,a3],a0
    move.l a0,[Frame::INPUT,a6]
    lea [$826,a3],a4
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
    beq WaitForRelease
    .if TOS_VERSION < $102
    move.w [Frame::WORD_4,a6],[a7]
    move.w [Frame::WORD_3,a6],-[a7]
    move.w [Frame::WORD_2,a6],-[a7]
    move.w [Frame::WORD_1,a6],-[a7]
    move.w [Frame::WINDOW,a6],-[a7]
    move.w [Frame::PROCESS,a6],-[a7]
    .else
    move.l [Frame::WORD_3,a6],-[a7]
    move.l [Frame::WORD_1,a6],-[a7]
    move.l [Frame::PROCESS,a6],-[a7]
    .endif
    move.w [Frame::KIND,a6],-[a7]
    move.l #ManagerMessage,-[a7]
    CallGem SendMessage
    .if TOS_VERSION < $102
    adda.l #16,a7
    .else
    adda.l #18,a7
    .endif
    WaitForRelease:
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
        LOCALS = -$24
        TREE = -$24
        SLIDER_TOP = -$20
        SLIDER_LEFT = -$1E
        PARTS = -$1C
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
    movea.l #GemData,a5
    clr.w d4
    cmp.w [TopWindow],d7
    bne.w AskForTop
    move.w d7,[a7]
    CallGem BuildBorders
    move.l [BorderTree],[Frame::TREE,a6]
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    move.w #$A,-[a7]
    clr.w -[a7]
    move.l [BorderTree],-[a7]
    CallGem FindObject
    .if TOS_VERSION < $102
    adda.l #10,a7
    .else
    adda.l #12,a7
    .endif
    move.w d0,d3
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::NOW,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::NEW_HEIGHT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_WIDTH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_X,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA,[a7]
    CallGem SplitRectangle
    adda.l #16,a7
    movea.l a5,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::PARTS,a0],[Frame::PARTS,a6]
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
    DragTitle:
    movea.l a5,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    btst #3,[GemMemory::WINDOWS + WindowRecord::PARTS + 1,a0]
    beq EndTitle

    ; The title: the window can be moved to where a piece of it can still be reached. The new place is
    ; <Frame::NEW_X> and <Frame::NEW_Y>.
    move.w #10000,[a7]
    move.w [ScreenArea + Rectangle::WIDTH],-[a7]
    move.w [Frame::NEW_WIDTH,a6],d0
    add.w d0,[a7]
    move.w [BoxWidth],d0
    sub.w d0,[a7]
    subq.w #6,[a7]
    move.w [BoxHeight],-[a7]
    clr.w -[a7]
    move.l a6,-[a7]
    addi.l #Frame::LIMITS,[a7]
    CallGem MakeRectangle
    adda.l #10,a7
    move.l a6,[a7]
    addi.l #Frame::NEW_Y,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_X,[a7]
    move.l a6,-[a7]
    addi.l #Frame::LIMITS,[a7]
    move.w [Frame::NEW_Y,a6],-[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    move.w [Frame::NEW_HEIGHT,a6],-[a7]
    move.w [Frame::NEW_WIDTH,a6],-[a7]
    CallGem DragBox
    adda.l #16,a7
    moveq #GemMessageKind::MOVE,d4
    EndTitle:
    bra.w SendStep
    DragSize:
    btst #5,[Frame::PARTS + 1,a6]
    beq.w EndSize
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d7,-[a7]
    move.w #WindowPlace::WORK,-[a7]
    CallGem GetWindowPlace
    addq.l #4,a7
    move.w [Frame::NEW_X,a6],d0
    sub.w d0,[Frame::AREA,a6]
    move.w [Frame::NEW_Y,a6],d0
    sub.w d0,[Frame::AREA + 2,a6]
    move.w [Frame::NEW_WIDTH,a6],d0
    sub.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.w [Frame::NEW_HEIGHT,a6],d0
    sub.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]

    ; The window can't get smaller than its bars need.
    move.w [LetterWidth],d6
    move.w [LetterHeight],d5
    movea.l a5,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::PARTS,a0],d0
    and.w #WindowPart::LEFT_ARROW | WindowPart::RIGHT_ARROW | WindowPart::SLIDER_X,d0
    beq TestBarY
    move.w [BoxWidth],d6
    muls #7,d6
    TestBarY:
    movea.l a5,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    move.w [GemMemory::WINDOWS + WindowRecord::PARTS,a0],d0
    and.w #WindowPart::UP_ARROW | WindowPart::DOWN_ARROW | WindowPart::SLIDER_Y,d0
    beq FollowCorner
    move.w [BoxHeight],d5
    muls #7,d5
    FollowCorner:
    move.l a6,[a7]
    addi.l #Frame::NEW_HEIGHT,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NEW_WIDTH,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w [Frame::NEW_Y,a6],-[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    CallGem DragCorner
    adda.l #16,a7
    moveq #GemMessageKind::SIZE,d4
    EndSize:
    bra.w SendStep
    ClickTrack:
    move.l a6,[a7]
    addi.l #Frame::SLIDER_TOP,[a7]
    move.l a6,-[a7]
    addi.l #Frame::SLIDER_LEFT,[a7]
    move.w d3,-[a7]
    addq.w #1,[a7]
    move.l [BorderTree],-[a7]
    CallGem FindObjectPlace
    adda.l #10,a7

    ; A track: whether the click is before its slider or behind it. The slider's object is the next one, and
    ; stands for behind.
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

    ; From TOS 1.02 on a step is sent again and again while the button is pressed, whenever a program has taken a
    ; message since, and the programs can draw meanwhile. TOS 1.00 sends it once.
    SendStep:
    cmp.w #GemMessageKind::STEP,d4
    bne SendOther
    movea.w d3,a0
    adda.w #-WindowObject::UP_ARROW & $FFFF,a0
    adda.l a0,a0
    adda.l #BarSteps,a0
    move.w [a0],[Frame::NEW_X,a6]
    .if TOS_VERSION >= $102
    clr.w [a7]
    CallGem LockScreen
    SendAgain:
    tst.w [StepIsSent]
    bne LetOthersRun
    move.w [Frame::NEW_HEIGHT,a6],[a7]
    move.w [Frame::NEW_WIDTH,a6],-[a7]
    move.w [Frame::NEW_Y,a6],-[a7]
    move.w [Frame::NEW_X,a6],-[a7]
    move.w d7,-[a7]
    movea.l a5,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    movea.l [GemMemory::WINDOWS + WindowRecord::PROCESS,a0],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w d4,-[a7]
    move.l #ManagerMessage,-[a7]
    CallGem SendMessage
    adda.l #16,a7
    move.w #1,[StepIsSent]
    LetOthersRun:
    CallGem GiveWay
    btst #0,[GemButtons + 1]
    bne SendAgain
    move.w #1,[a7]
    CallGem LockScreen
    bra Return
    .endif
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
    movea.l a5,a0
    move.w d7,d1
    muls #WindowRecord::SIZE,d1
    adda.l d1,a0
    movea.l [GemMemory::WINDOWS + WindowRecord::PROCESS,a0],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w d4,-[a7]
    CallGem SendWhenReleased
    adda.l #12,a7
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
    tst.w [SkippedClicks]
    beq FindWindow
    subq.w #1,[SkippedClicks]
    bra Return
    FindWindow:
    move.w d6,[a7]
    move.w d7,-[a7]
    CallGem FindWindowAt
    addq.l #2,a7
    move.w d0,d5
    tst.w d5
    ble Return
    move.w d6,[a7]
    move.w d7,-[a7]
    move.w d5,-[a7]
    CallGem HandleWindowClick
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
    .if TOS_VERSION < $102
    move.l #MenuTitlesArea,[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l #MenuTitlesArea,[a7]
    move.l [Frame::X,a6],-[a7]
    .endif
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq.w Return
    clr.w d6
    move.l a6,[a7]
    subq.l #-Frame::ITEM,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::TITLE,[a7]
    CallGem TrackMenu
    addq.l #4,a7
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
    adda.l #12,a7
    moveq #40,d6
    bra SendIt

    ; The number that <MenuProcess> has here is always 0, the first program's, whatever process shows the menu.
    TellOwner:
    move.w [MenuProcess],d7
    moveq #$A,d6
    SendIt:
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    clr.w -[a7]
    move.w [Frame::ITEM,a6],-[a7]
    move.w [Frame::TITLE,a6],-[a7]
    move.w d7,-[a7]
    move.w d6,-[a7]
    CallGem SendWhenReleased
    .if TOS_VERSION < $102
    adda.l #12,a7
    .else
    adda.l #14,a7
    .endif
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
    move.l [Frame::AREA,a6],[a7]
    CallGem SetMouseArea
    move.l [Frame::PROCESS,a6],[a7]
    move.l [Frame::PROCESS,a6],-[a7]
    CallGem SetInputOwners
    addq.l #4,a7
    ReturnGem 0
.endproc

.if TOS_VERSION < $102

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
    bra StartWaiting
    WaitAgain:
    CallGem GiveTopWindowMouse
    move.l a6,[a7]
    addi.l #Frame::ANSWERS,[a7]
    clr.l -[a7]
    move.l #LEFT_CLICK,-[a7]
    clr.l -[a7]
    move.l #LeavesMenu,-[a7]
    move.l #LeavesMenu,-[a7]
    move.w #GemEvent::KEY | GemEvent::BUTTON | GemEvent::PLACE_1,-[a7]
    CallGem WaitForEvents
    adda.l #22,a7
    move.w d0,d7
    move.w #1,[a7]
    CallGem LockScreen
    btst #1,d7
    beq TestMenu
    move.w [Frame::ANSWERS + 2,a6],[a7]
    move.w [Frame::ANSWERS,a6],-[a7]
    CallGem HandleBorderClick
    addq.l #2,a7
    TestMenu:
    btst #2,d7
    beq Unlock
    move.w [Frame::ANSWERS + 2,a6],[a7]
    move.w [Frame::ANSWERS,a6],-[a7]
    CallGem HandleMenuBar
    addq.l #2,a7
    Unlock:
    clr.w [a7]
    CallGem LockScreen
    StartWaiting:
    bra WaitAgain
    ReturnGem SAVED_D7
.endproc

.else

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
    bra StartWaiting
    WaitAgain:
    CallGem GiveTopWindowMouse
    move.l a6,[a7]
    addi.l #Frame::ANSWERS,[a7]
    clr.l -[a7]
    move.l #LEFT_CLICK,-[a7]
    clr.l -[a7]
    move.l #LeavesMenu,-[a7]
    move.l #LeavesMenu,-[a7]
    move.w #GemEvent::KEY | GemEvent::BUTTON | GemEvent::PLACE_1,-[a7]
    CallGem WaitForEvents
    adda.l #22,a7
    move.w d0,d7
    move.w #1,[a7]
    CallGem LockScreen
    btst #1,d7
    beq TestMenu
    cmpi.w #1,[ClickWaiters]
    ble HandleClick
    subq.w #1,[ClickWaiters]
    HandleClick:
    move.l [Frame::ANSWERS,a6],-[a7]
    CallGem HandleBorderClick
    addq.l #4,a7
    TestMenu:
    btst #2,d7
    beq Unlock
    cmpi.w #1,[ClickWaiters]
    ble HandleMenus
    subq.w #1,[ClickWaiters]
    HandleMenus:
    move.l [Frame::ANSWERS,a6],-[a7]
    CallGem HandleMenuBar
    addq.l #4,a7
    Unlock:
    clr.w [a7]
    CallGem LockScreen
    StartWaiting:
    bra WaitAgain
    ReturnGem SAVED_D7
.endproc

.endif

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

.if TOS_VERSION >= $102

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
    CallGem SetMouseShape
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
    clr.l -[a7]
    move.w #VDI_HIDE_POINTER,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #6,a7
    CallGem RestoreMouseShape
    clr.w [MouseIsShown]
    tst.w [WasMouseShown]
    beq RestoreHides
    clr.w [a7]
    move.w #VDI_SHOW_POINTER,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w #1,[MouseIsShown]
    RestoreHides:
    move.w [MouseHidesBefore],[MouseHides]
    Return:
    ReturnGem 0
.endproc

.endif
