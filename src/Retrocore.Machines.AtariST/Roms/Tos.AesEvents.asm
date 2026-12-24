; retrocore: style=strict
;; TOS 1.04: WHAT THE AES'S PROCESSES WAIT FOR
;;
;; What the AES's processes wait for. For each thing the process gets an <EventBlock>, with a bit of its own in
;; <ProcessRecord::USED_EVENTS>. The block is in the process's list and in that of the thing it waits for. When the
;; thing happens, an interrupt's call or another process moves the block to <FinishedEvents> and sets the bit in
;; <ProcessRecord::HAPPENED_EVENTS>. The process then takes the answer from the block and gives it back.

;; Tells an event's process that it has happened, and has the process run again when it waits for that.
;; In: a7 = the stack, with the return address and the <EventBlock>
;; Uses: d0-d2, a0-a2
.proc MarkEvent
    .enum Frame
        EVENT = 8
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::EVENT,a6],a0
    movea.l [EventBlock::PROCESS,a0],a5
    movea.l [Frame::EVENT,a6],a0
    move.w [EventBlock::MASK,a0],d0
    or.w d0,[ProcessRecord::HAPPENED_EVENTS,a5]

    ; The process's place in <WaitingList>.
    movea.l #WaitingList,a3
    movea.l [a3],a4
    bra TestProcess
    FindProcess:
    movea.l a4,a3
    movea.l [a3],a4
    TestProcess:
    cmpa.l a5,a4
    beq TestIfAwaited
    move.l a4,d0
    bne FindProcess

    ; The one that runs isn't in the list.
    TestIfAwaited:
    cmpa.l [CurrentProcess],a5
    beq Return
    move.w [ProcessRecord::HAPPENED_EVENTS,a5],d0
    and.w [ProcessRecord::AWAITED_EVENTS,a5],d0
    beq Return
    move.l a4,d0
    beq Return

    ; It goes from that list to <ReadyList>.
    clr.w [ProcessRecord::STATE,a4]
    move.l [a4],[a3]
    move.l [ReadyList],[a4]
    move.l a4,[ReadyList]
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Puts an event that has happened into <FinishedEvents>, and tells its process.
;; In: a7 = the stack, with the return address and the <EventBlock>
;; Uses: d0-d2, a0-a2
.proc FinishEvent
    .enum Frame
        EVENT = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    move.l [FinishedEvents],[EventBlock::NEXT,a5]
    tst.l [FinishedEvents]
    beq PutFirst
    movea.l [FinishedEvents],a0
    move.l a5,[EventBlock::BEFORE,a0]
    PutFirst:
    move.l #FinishedEvents,d0
    sub.l [LinkDistance],d0
    move.l d0,[EventBlock::BEFORE,a5]
    move.l a5,[FinishedEvents]
    move.w #EventFlag::HAS_HAPPENED,[EventBlock::FLAGS,a5]
    move.l a5,[a7]
    CallNear MarkEvent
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
        LOCALS = -$A
        UNTIL_LEFT = -$A
        AREA = -8
        KIND = 8
        ARGUMENT = $A
    .endenum
    ; D7: the argument.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    move.l [Frame::ARGUMENT,a6],d7
    movea.l [FreeEvents],a5
    move.l a5,d0
    beq TakeBlock
    movea.l [FreeEvents],a0
    move.l [a0],[FreeEvents]
    move.l a5,[a7]
    clr.w -[a7]
    move.w #EventBlock::SIZE,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    TakeBlock:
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
    bra.w ChooseKind
    StartReading:
    move.l d7,[a7]
    move.l a5,-[a7]
    clr.w -[a7]
    CallGem UseQueue
    addq.l #6,a7
    bra.w Return
    StartWriting:
    move.l d7,[a7]
    move.l a5,-[a7]
    move.w #1,-[a7]
    CallGem UseQueue
    addq.l #6,a7
    bra.w Return

    ; The times are at least one interrupt long, and each is counted from the one before in the list.
    StartTime:
    tst.l d7
    bne SetTicksLeft
    moveq #1,d7
    SetTicksLeft:
    CallGem LockInterrupts
    tst.l [TicksLeft]
    beq SetFirstTime

    ; It becomes the first one's time when it is shorter.
    cmp.l [TicksLeft],d7
    bgt KeepTicksLeft
    move.l d7,[TicksLeft]
    KeepTicksLeft:
    bra FindPlace
    SetFirstTime:
    move.l d7,[TicksLeft]
    clr.l [TicksPassed]
    FindPlace:
    ori.w #EventFlag::IS_TIME,[EventBlock::FLAGS,a5]
    movea.l #TimerEvents,a3
    suba.l [LinkDistance],a3
    movea.l [TimerEvents],a4
    bra TestNext
    TestNextTime:
    cmp.l [EventBlock::WAITS_FOR,a4],d7
    ble InsertTime
    sub.l [EventBlock::WAITS_FOR,a4],d7
    movea.l a4,a3
    movea.l [EventBlock::NEXT,a3],a4
    TestNext:
    move.l a4,d0
    bne TestNextTime
    InsertTime:
    move.l a3,[EventBlock::BEFORE,a5]
    move.l a5,[EventBlock::NEXT,a3]
    move.l d7,[EventBlock::WAITS_FOR,a5]
    move.l a4,[EventBlock::NEXT,a5]
    move.l a4,d0
    beq EndTime
    move.l [EventBlock::WAITS_FOR,a4],d0
    sub.l d7,d0
    move.l d0,d7
    move.l a5,[EventBlock::BEFORE,a4]
    move.l d7,[EventBlock::WAITS_FOR,a4]
    EndTime:
    CallGem UnlockInterrupts
    bra.w Return
    StartLock:
    move.l d7,[a7]
    move.l a5,-[a7]
    CallGem AwaitLock
    addq.l #4,a7
    bra.w Return

    ; A key that nobody has asked for yet is there at once.
    StartKey:
    movea.l [CurrentInput],a0
    tst.w [ProcessInput::KEY_COUNT,a0]
    beq AwaitKey
    move.l [CurrentInput],[a7]
    addi.l #ProcessInput::KEYS,[a7]
    CallGem TakeTypedKey
    swap d0
    clr.w d0
    swap d0
    move.l d0,[EventBlock::ANSWER,a5]
    move.l a5,[a7]
    CallGem FinishEvent
    bra EndKey
    AwaitKey:
    move.l [CurrentInput],[a7]
    addq.l #ProcessInput::KEY_EVENTS,[a7]
    move.l a5,-[a7]
    CallNear AddEvent
    addq.l #4,a7
    EndKey:
    bra.w Return
    StartPlace:
    move.w #10,[a7]
    move.l d7,-[a7]
    pea [Frame::UNTIL_LEFT,a6]
    CallGem CopyBytesDown
    addq.l #8,a7
    pea [Frame::AREA,a6]
    move.w [GemMouseY],-[a7]
    move.w [GemMouseX],-[a7]
    CallGem IsInRectangle
    addq.l #8,a7
    cmp.w [Frame::UNTIL_LEFT,a6],d0
    beq AwaitPlace
    move.l a5,[a7]
    CallGem FinishEvent
    bra EndPlace
    AwaitPlace:
    tst.w [Frame::UNTIL_LEFT,a6]
    beq AwaitEntering
    ori.w #EventFlag::UNTIL_LEFT,[EventBlock::FLAGS,a5]
    bra KeepArea
    AwaitEntering:
    andi.w #$FFFF ^ EventFlag::UNTIL_LEFT,[EventBlock::FLAGS,a5]
    KeepArea:
    clr.l d0
    move.w [Frame::AREA,a6],d0
    moveq #$10,d1
    asl.l d1,d0
    move.w [Frame::AREA + Rectangle::Y,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[EventBlock::WAITS_FOR,a5]
    clr.l d0
    move.w [Frame::AREA + Rectangle::WIDTH,a6],d0
    moveq #$10,d1
    asl.l d1,d0
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[EventBlock::ANSWER,a5]
    move.l [CurrentInput],[a7]
    addq.l #ProcessInput::MOVE_EVENTS,[a7]
    move.l a5,-[a7]
    CallNear AddEvent
    addq.l #4,a7
    EndPlace:
    bra.w Return
    StartButton:
    move.l d7,[a7]
    move.w [GemButtons],-[a7]
    CallGem MatchButtons
    addq.l #2,a7
    tst.w d0
    beq AwaitButton
    clr.l d0
    move.w [GemButtons],d0
    moveq #$10,d1
    asl.l d1,d0
    move.l d0,[EventBlock::ANSWER,a5]
    move.l a5,[a7]
    CallGem FinishEvent
    bra EndButton

    ; Who waits for several clicks is counted.
    AwaitButton:
    move.l d7,d0
    moveq #$10,d1
    asr.l d1,d0
    swap d0
    clr.w d0
    swap d0
    and.l #$FF,d0
    cmp.l #1,d0
    ble KeepButton
    addq.w #1,[ClickWaiters]
    KeepButton:
    move.l d7,[EventBlock::WAITS_FOR,a5]
    move.l [CurrentInput],[a7]
    addi.l #ProcessInput::BUTTON_EVENTS,[a7]
    move.l a5,-[a7]
    CallNear AddEvent
    addq.l #4,a7
    EndButton:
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
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Takes the answer of an event that has happened, and gives the block back.
;; In: a7 = the stack, with the return address and the event's bit, a word
;; Out: d0 = the low word of <EventBlock::ANSWER>, or 100 when the process has no such event, or 101 when it hasn't
;;   happened; AnsweredButtons = the answer's high word, only when it is taken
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
    moveq #$64,d0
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
    moveq #$65,d0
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
    move.l [EventBlock::ANSWER,a5],d0
    moveq #$10,d1
    asr.l d1,d0
    move.w d0,[AnsweredButtons]
    move.w [Frame::ANSWER,a6],d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Ends the wait for some events: those that haven't happened are taken back.
;;
;; For the buttons it takes one off <ClickWaiters> for each event that waits for several clicks. After the first block
;; of <ProcessInput::BUTTON_EVENTS> it goes on by the list of the process's events, and so it takes the other kinds'
;; <EventBlock::WAITS_FOR> for clicks too.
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
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::INPUT,a0],a0
    movea.l [ProcessInput::BUTTON_EVENTS,a0],a5
    bra TestIfLast
    TestClicks:
    move.w [EventBlock::MASK,a5],d0
    and.w [Frame::EVENTS,a6],d0
    beq TryNextClicks
    move.l [EventBlock::WAITS_FOR,a5],d0
    moveq #$10,d1
    asr.l d1,d0
    swap d0
    clr.w d0
    swap d0
    and.l #$FF,d0
    cmp.l #1,d0
    ble TryNextClicks
    tst.w [ClickWaiters]
    beq TryNextClicks
    subq.w #1,[ClickWaiters]
    TryNextClicks:
    movea.l [a5],a5
    TestIfLast:
    move.l a5,d0
    bne TestClicks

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
    CallNear DropEvent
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
