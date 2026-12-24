; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE AES'S PROCESSES
;;
;; What lets the AES's processes take turns: the dispatcher, the calls that interrupts leave for it, and the events that
;; processes wait for. Tos.AesDispatcher.asm has the later versions'. Tos.asm describes the system as a whole.

;; Has the dispatcher call a routine later: puts the call into <GemMemory::CALLS>. With 32 calls waiting the call is
;; dropped. It is also called by interrupts.
;; In: a7 = the stack, with the return address, the routine's address, and its argument, a long
;; Uses: d0-d2, a0-a2
.proc AddPendingCall
    .enum Frame
        ROUTINE = 8
        ARGUMENT = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    cmpi.w #32,[PendingCount]
    bge Return
    move.w [PendingIn],d0
    asl.w #3,d0
    ext.l d0
    movea.l d0,a5
    adda.l #GemData,a5
    adda.l #GemMemory::CALLS,a5
    addq.w #1,[PendingIn]
    cmpi.w #32,[PendingIn]
    bne KeepCall
    clr.w [PendingIn]
    KeepCall:
    move.l [Frame::ROUTINE,a6],[a5]
    move.l [Frame::ARGUMENT,a6],[PendingCall::ARGUMENT,a5]
    addq.w #1,[PendingCount]
    move.b #1,[CallWasAdded]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Makes a process one that can run, and puts it behind the others that can.
;; In: a7 = the stack, with the return address and the <ProcessRecord>
;; Uses: d0-d2, a0-a2
.proc AppendProcess
    .enum Frame
        PROCESS = 8
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    clr.w [ProcessRecord::STATE,a5]
    movea.l #CurrentProcess,a3
    movea.l [a3],a4
    bra TestIfLast
    TryNext:
    movea.l a4,a3
    movea.l [a3],a4
    TestIfLast:
    move.l a4,d0
    bne TryNext
    move.l a4,[a5]
    move.l a5,[a3]
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Puts a process into a list: the ready ones when something that it waits for has happened, and else those that wait.
;; In: a7 = the stack, with the return address and the <ProcessRecord>
;; Uses: d0-d2, a0-a2
.proc QueueProcess
    .enum Frame
        PROCESS = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    move.w [ProcessRecord::AWAITED_EVENTS,a5],d0
    and.w [ProcessRecord::HAPPENED_EVENTS,a5],d0
    beq IsWaiting
    move.l a5,[a7]
    .if TOS_VERSION < $102
    bsr AppendProcess
    .else
    CallGem AppendProcess
    .endif
    bra Return
    IsWaiting:
    move.l [WaitingList],[a5]
    move.l a5,[WaitingList]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Makes the calls of <GemMemory::CALLS>. Meanwhile <CurrentProcess> is -1.
;;
;; While <RecordEvents> records, each call is copied to its buffer first. From TOS 1.02 on, a time that follows another
;; is added to that one instead, and the key Control and `\` ends the recording. TOS 1.00 means to do both, but compares
;; the wrong words, so every time is recorded and the key doesn't end it. For the first call it looks at what is before
;; the buffer.
;; Uses: d0-d2, a0-a2
.proc RunPendingCalls
    ; A4: the process. D7: the ticks.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.b #1,[RunsPendingCalls]
    movea.l [CurrentProcess],a4
    move.l #-1,[CurrentProcess]
    bra.w TestIfMore
    TakeCall:
    subq.w #1,[PendingCount]
    move.w [PendingOut],d0
    asl.w #3,d0
    ext.l d0
    movea.l d0,a5
    adda.l #GemData,a5
    adda.l #GemMemory::CALLS,a5
    addq.w #1,[PendingOut]
    cmpi.w #32,[PendingOut]
    bne TestRecording
    clr.w [PendingOut]
    TestRecording:
    tst.w [IsRecording]
    beq.w MakeCall
    move.l [a5],d0
    cmp.l #HandleTypedKey,d0
    bne TestIfRecorded
    move.l [PendingCall::ARGUMENT,a5],d0
    .if TOS_VERSION < $102
    and.l #$FFFF,d0
    .else
    and.l #$FFFF0000,d0
    .endif
    .if TOS_VERSION < $102
    cmp.l #$2B1C,d0
    .else
    cmp.l #$2B1C0000,d0
    .endif
    bne TestIfRecorded
    clr.w [IsRecording]
    TestIfRecorded:
    tst.w [IsRecording]
    beq MakeCall
    move.l [a5],d0
    cmp.l #HandleTicks,d0
    bne RecordCall
    movea.l #-PendingCall::SIZE,a0
    movea.l [RecordAddress],a1
    .if TOS_VERSION < $102
    move.w [0,a0,a1.l],d0
    clr.w d0
    .else
    move.l [0,a0,a1.l],d0
    .endif
    cmp.l #HandleTicks,d0
    bne RecordCall
    movea.l [RecordAddress],a0
    subq.l #4,a0
    move.l [a0],d7
    add.l [PendingCall::ARGUMENT,a5],d7
    movea.l [RecordAddress],a0
    subq.l #4,a0
    move.l d7,[a0]
    bra MakeCall
    RecordCall:
    move.w #PendingCall::SIZE,[a7]
    move.l a5,-[a7]
    move.l [RecordAddress],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.l #8,[RecordAddress]
    subq.w #1,[RecordRoom]
    move.w [RecordRoom],[IsRecording]
    MakeCall:
    move.l [PendingCall::ARGUMENT,a5],-[a7]
    movea.l [a5],a0
    jsr [a0]
    addq.l #4,a7
    TestIfMore:
    tst.w [PendingCount]
    bne.w TakeCall
    move.l a4,[CurrentProcess]
    clr.b [RunsPendingCalls]
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Asks the VDI for a key, and for the keys Shift, Control and Alternate. When there is a key, or the others have
;; changed, <HandleTypedKey> is to be called. No key is read while the keyboard's owner has 8 that wait.
;; Uses: d0-d2, a0-a2
.proc ReadKeyboard
    ; A5: the words. D6: the shift keys. D7: the key.
    link a6,#-6
    movem.l d5-d7/a4-a5,-[a7]
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w #VDI_SHIFT_KEYS,-[a7]
    CallGem CallVdi, CallVdi2
    .if TOS_VERSION < $102
    addq.l #4,a7
    .else
    addq.l #6,a7
    .endif
    move.w [VdiAnswerWords],d6
    movea.l [KeyboardOwner],a0
    movea.l [ProcessRecord::INPUT,a0],a0
    cmpi.w #8,[ProcessInput::KEY_COUNT,a0]
    bge QueueIsFull

    ; The keyboard, the VDI's device 4, is to answer at once, also without a key. The count -1 asks for the keys' own
    ; numbers.
    movea.l #VdiWords,a5
    movea.l #VdiAnswerWords,a4
    move.w #4,[a5]
    move.w #2,[2,a5]
    move.w #2,[a7]
    clr.w -[a7]
    move.w #VDI_INPUT_MODE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #4,a7
    move.w #-1,[a5]
    clr.w [2,a5]
    move.w #2,[a7]
    clr.w -[a7]
    move.w #VDI_KEY,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #4,a7
    tst.w [VdiControl + ControlArray::OUTPUT_WORDS]
    beq NoKeyTyped
    move.w [a4],d7
    bra HasAnswer
    NoKeyTyped:
    clr.w d7
    HasAnswer:
    bra TestIfChanged
    QueueIsFull:
    clr.w d7
    TestIfChanged:
    tst.w d7
    bne PassIt
    cmp.w [ShiftKeysNow],d6
    beq Return
    PassIt:
    move.w d6,[a7]
    move.w d7,-[a7]
    move.l #HandleTypedKey,-[a7]
    CallGem AddPendingCall
    addq.l #6,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Reads the keyboard, and puts the ready processes behind those that run. While there is none, it reads the keyboard
;; again, until an interrupt leaves a call for later or a process gets ready.
;; Uses: d0-d2, a0-a2
.proc WaitForReadyProcess
    link a6,#0
    movem.l d7/a5,-[a7]
    Next:
    CallDirectly ReadKeyboard
    bra TestIfReady
    TakeReady:
    movea.l [ReadyList],a5
    move.l [a5],[ReadyList]
    move.l a5,[a7]
    CallDirectly AppendProcess
    TestIfReady:
    tst.l [ReadyList]
    bne TakeReady
    tst.l [CurrentProcess]
    bne Return
    tst.w [PendingCount]
    beq Next
    Return:
    ReturnGem SAVED_A5
.endproc

;; The dispatcher: leaves the process that runs, and chooses the next one that can, which becomes <CurrentProcess>.
;;
;; Up to TOS 1.04, <GiveWay> comes here with the process's status, A0 and return address on the stack, and this keeps
;; the registers and goes to the process that is chosen. From TOS 1.06 on, <GiveWay> calls this and does the rest.
;;
;; A process that waits goes into <WaitingList>, unless one of its events has happened. Each time, the calls are made
;; and the keyboard is read, and that goes on until a process can run.
.proc SwitchProcess
    link a6,#-4
    movem.l d7/a5,-[a7]
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::CONTEXT,a0],[a7]
    CallGem SaveContext
    movea.l [CurrentProcess],a5
    move.l [a5],[CurrentProcess]
    move.w [ProcessRecord::STATE,a5],d0
    bra TestState
    KeepReady:
    move.l a5,[a7]
    CallDirectly AppendProcess
    bra MakeCalls
    PutToWait:
    move.l a5,[a7]
    CallGem QueueProcess
    bra MakeCalls
    TestState:
    tst.w d0
    beq KeepReady
    cmp.w #1,d0
    beq PutToWait
    MakeCalls:
    CallGem RunPendingCalls
    CallGem WaitForReadyProcess
    tst.w [PendingCount]
    bne MakeCalls
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::INPUT,a0],[CurrentInput]
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::CONTEXT,a0],[a7]
    CallGem RestoreContext
    ReturnGem SAVED_A5
.endproc

;; Takes a number of the timer's interrupts off the times in <TimerEvents>, and finishes the events whose time has come.
;; In: a7 = the stack, with the return address and the number, a long
;; Uses: d0-d2, a0-a2
.proc HandleTicks
    .enum Frame
        TICKS = 8
    .endenum
    ; D6: how many are left. D7: the ticks.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.l [Frame::TICKS,a6],d7
    movea.l [TimerEvents],a5
    bra TestIfLast
    TakeOff:
    move.l d7,d6
    sub.l [EventBlock::WAITS_FOR,a5],d6
    sub.l d7,[EventBlock::WAITS_FOR,a5]
    move.l d6,d7
    tst.l [EventBlock::WAITS_FOR,a5]
    bgt StopLooking
    clr.l [EventBlock::WAITS_FOR,a5]
    clr.w [a7]
    move.l a5,-[a7]
    CallGem AnswerEvent
    addq.l #4,a7
    movea.l [TimerEvents],a5
    bra TestIfLast
    StopLooking:
    bra KeepNextTime
    TestIfLast:
    move.l a5,d0
    bne TakeOff
    KeepNextTime:
    CallGem LockInterrupts
    move.l a5,d0
    beq Unlock
    move.l [EventBlock::WAITS_FOR,a5],[TicksLeft]
    clr.l [TicksPassed]
    Unlock:
    CallGem UnlockInterrupts
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Takes a lock for the process that runs, when it is free or already its own.
;; In: a7 = the stack, with the return address and the <LockRecord>
;; Out: d0 = 1, or 0 when another process has it
;; Uses: d1-d2, a0-a2
.proc TryLock
    .enum Frame
        LOCK = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::LOCK,a6],a5
    addq.w #1,[a5]
    move.l [LockRecord::OWNER,a5],d0
    cmp.l [CurrentProcess],d0
    beq KeepOwner
    cmpi.w #1,[a5]
    beq KeepOwner
    subq.w #1,[a5]
    clr.w d0
    bra Return
    bra Return
    KeepOwner:
    move.l [CurrentProcess],[LockRecord::OWNER,a5]
    moveq #1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Starts the event of a lock: it has happened at once when the lock is free or already the process's own.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the <LockRecord>
;; Uses: d0-d2, a0-a2
.proc AwaitLock
    .enum Frame
        EVENT = 8
        LOCK = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    movea.l [Frame::LOCK,a6],a4
    move.l a4,[a7]
    CallGem TryLock
    tst.w d0
    beq WaitForLock
    move.l a5,[a7]
    CallGem FinishEvent
    bra Return
    WaitForLock:
    move.l a4,[a7]
    addq.l #6,[a7]
    move.l a5,-[a7]
    CallGem AddEvent
    addq.l #4,a7
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Gives a lock back, once for each time that it was taken. Then the process that has come last of those that wait gets
;; it.
;; In: a7 = the stack, with the return address and the <LockRecord>
;; Uses: d0-d2, a0-a2
.proc GiveUpLock
    .enum Frame
        LOCK = 8
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::LOCK,a6],a5
    subq.w #1,[a5]
    tst.w [a5]
    bne Return
    movea.l [LockRecord::WAITING,a5],a4
    move.l a4,d0
    beq FreeIt
    move.l [EventBlock::NEXT,a4],[LockRecord::WAITING,a5]
    move.l [EventBlock::PROCESS,a4],[LockRecord::OWNER,a5]
    move.w #1,[a5]
    move.l a4,[a7]
    CallGem FinishEvent
    CallGem GiveWay
    bra Return
    FreeIt:
    clr.l [LockRecord::OWNER,a5]
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Tells whose a place on the screen is.
;; In: a7 = the stack, with the return address and the place's X and Y, two words
;; Out: d0 = 1 for the process's own area, <MouseArea>, -1 for the menu bar and for all else of the windows, their
;;   borders and those that aren't on top, whose clicks the screen manager handles, and 0 for the desktop
;; Uses: d1-d2, a0-a2
.proc ChooseOwnerOfPlace
    .enum Frame
        X = 8
        Y = $A
    .endenum
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    move.l #MouseArea,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq TestMenuBarArea
    moveq #1,d0
    bra Return
    TestMenuBarArea:
    move.l #MenuBarArea,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq TestWindows
    moveq #-1,d0
    bra Return
    TestWindows:
    move.w d6,[a7]
    move.w d7,-[a7]
    CallGem FindWindowAt
    addq.l #2,a7
    tst.w d0
    beq IsDesktop
    moveq #-1,d0
    bra Return
    IsDesktop:
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Takes the mouse's buttons when they have changed. While clicks are counted, pressing the same buttons again is
;; another click and gives three interrupts more. When somebody waits for more than one click, pressing buttons starts
;; the count. Other changes during the count are only kept, for <CountClickTime> to tell. Without a count the change is
;; told at once.
;; In: a7 = the stack, with the return address and the buttons, a word
;; Uses: d0-d2, a0-a2
.proc TakeButtonChange
    .enum Frame
        BUTTONS = 8
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::BUTTONS,a6],d7
    cmp.w [ButtonsNow],d7
    beq Return
    tst.w [ClickTicks]
    beq NotCounting
    cmp.w [ClickedButtons],d7
    bne CountGoesOn
    addq.w #1,[ClickCount]
    addq.w #3,[ClickTicks]
    CountGoesOn:
    bra KeepThem
    NotCounting:
    tst.w [ClickWaiters]
    beq TellThem
    tst.w d7
    beq TellThem
    move.w #1,[ClickCount]
    move.w d7,[ClickedButtons]
    move.w [ClickTime],[ClickTicks]
    bra KeepThem
    TellThem:
    move.w #1,[a7]
    move.w d7,-[a7]
    move.l #HandleButtons,-[a7]
    CallGem AddPendingCall
    addq.l #6,a7
    KeepThem:
    move.w d7,[ButtonsNow]
    Return:
    ReturnGem SAVED_D7
.endproc

;; Takes interrupts off the time in which clicks are counted, <ClickTicks>. When it is over, the clicks are told, and if
;; the buttons have changed since, their state as well.
;; In: a7 = the stack, with the return address and the number of the interrupts, a word
;; Uses: d0-d2, a0-a2
.proc CountClickTime
    .enum Frame
        TICKS = 8
    .endenum
    link a6,#-4
    tst.w [ClickTicks]
    beq Return
    move.w [Frame::TICKS,a6],d0
    sub.w d0,[ClickTicks]
    tst.w [ClickTicks]
    bne Return
    move.w [ClickCount],[a7]
    move.w [ClickedButtons],-[a7]
    move.l #HandleButtons,-[a7]
    CallGem AddPendingCall
    addq.l #6,a7
    move.w [ClickedButtons],d0
    cmp.w [ButtonsNow],d0
    beq Return
    move.w #1,[a7]
    move.w [ButtonsNow],-[a7]
    move.l #HandleButtons,-[a7]
    CallGem AddPendingCall
    addq.l #6,a7
    Return:
    ReturnGem 0
.endproc

;; Sets <MouseArea>, the part of the screen in which the mouse belongs to <AreaOwner>.
;; In: a7 = the stack, with the return address and the address of the <Rectangle>
;; Uses: d0-d2, a0-a2
.proc SetMouseArea
    link a6,#-4
    move.l #MouseArea,[a7]
    move.l [8,a6],-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Tells <MouseArea>.
;; In: a7 = the stack, with the return address and the address for the <Rectangle>
;; Uses: d0-d2, a0-a2
.proc GetMouseArea
    link a6,#-4
    move.l [8,a6],[a7]
    move.l #MouseArea,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Tells who gets the mouse and the keys.
;; In: a7 = the stack, with the return address and two addresses for longs: for <MouseOwner> and for <KeyboardOwner>
;; Uses: a0
.proc GetInputOwners
    link a6,#-4
    movea.l [8,a6],a0
    move.l [MouseOwner],[a0]
    movea.l [$C,a6],a0
    move.l [KeyboardOwner],[a0]
    ReturnGem 0
.endproc

;; Sets who gets the mouse and the keys, and tells the mouse's new owner its place and its buttons.
;; In: a7 = the stack, with the return address and two <ProcessRecord> addresses: for <MouseOwner> and <AreaOwner>, and
;;   for <KeyboardOwner>
;; Uses: d0-d2, a0-a2
.proc SetInputOwners
    link a6,#-4
    move.l [8,a6],d0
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
    move.l [$C,a6],[KeyboardOwner]
    ReturnGem 0
.endproc

;; Puts a key into a process's queue, unless it holds eight.
;; In: a7 = the stack, with the return address, the key, a word, and the address of the queue, which is the part of a
;;   <ProcessInput> record from <ProcessInput::KEYS> on
;; Uses: d0-d2, a0-a2
.proc KeepTypedKey
    .enum Frame
        KEY = 8
        QUEUE = $A
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::QUEUE,a6],a5
    cmpi.w #8,[ProcessInput::KEY_COUNT - ProcessInput::KEYS,a5]
    bge Return
    movea.l a5,a0
    movea.w [ProcessInput::KEYS_IN - ProcessInput::KEYS,a5],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [Frame::KEY,a6],[a0]
    addq.w #1,[ProcessInput::KEYS_IN - ProcessInput::KEYS,a5]
    cmpi.w #8,[ProcessInput::KEYS_IN - ProcessInput::KEYS,a5]
    bne CountIt
    clr.w [ProcessInput::KEYS_IN - ProcessInput::KEYS,a5]
    CountIt:
    addq.w #1,[ProcessInput::KEY_COUNT - ProcessInput::KEYS,a5]
    Return:
    ReturnGem SAVED_A5
.endproc

;; Takes the first key that waits for a process.
;; In: a7 = the stack, with the return address and the address of <ProcessInput::KEYS>
;; Out: d0 = the key, a word
;; Uses: d1-d2, a0-a2
.proc TakeTypedKey
    .enum Frame
        KEYS = 8
    .endenum
    ; D7: the place.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::KEYS,a6],a5
    subq.w #1,[ProcessInput::KEY_COUNT - ProcessInput::KEYS,a5]
    move.w [ProcessInput::KEYS_OUT - ProcessInput::KEYS,a5],d7
    addq.w #1,[ProcessInput::KEYS_OUT - ProcessInput::KEYS,a5]
    cmpi.w #8,[ProcessInput::KEYS_OUT - ProcessInput::KEYS,a5]
    bne TellKey
    clr.w [ProcessInput::KEYS_OUT - ProcessInput::KEYS,a5]
    TellKey:
    movea.w d7,a0
    adda.l a0,a0
    move.w [ProcessInput::KEYS - ProcessInput::KEYS,a5,a0.l],d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Forgets the keys that wait for the process that runs.
;; Uses: d0-d2, a0-a2
.proc DropKeys
    link a6,#-4
    bra TestIfMore
    DropNext:
    move.l [CurrentInput],[a7]
    addi.l #ProcessInput::KEYS,[a7]
    CallGem TakeTypedKey
    TestIfMore:
    movea.l [CurrentInput],a0
    tst.w [ProcessInput::KEY_COUNT,a0]
    bne DropNext
    ReturnGem 0
.endproc

;; Finishes an event that has happened: sets its answer, from TOS 1.02 on only the low word's bits, and takes the event
;; out of its list.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the answer, a word
;; Uses: d0-d2, a0-a2
.proc AnswerEvent
    .enum Frame
        EVENT = 8
        ANSWER = $C
    .endenum
    .if TOS_VERSION < $102
    link a6,#0
    .else
    link a6,#-2
    .endif
    movem.l d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    .if TOS_VERSION >= $102
    move.l [EventBlock::WAITS_FOR,a5],d0
    moveq #16,d1
    asr.l d1,d0
    swap d0
    clr.w d0
    swap d0
    and.l #$FF,d0
    move.w d0,[-2,a6]
    cmpi.w #1,[-2,a6]
    ble SetAnswer
    cmpi.w #1,[ClickWaiters]
    ble SetAnswer
    subq.w #1,[ClickWaiters]
    .endif
    SetAnswer:
    clr.l d0
    move.w [Frame::ANSWER,a6],d0
    .if TOS_VERSION < $102
    move.l d0,[EventBlock::ANSWER,a5]
    .else
    or.l d0,[EventBlock::ANSWER,a5]
    .endif
    movea.l [EventBlock::BEFORE,a5],a0
    move.l [EventBlock::NEXT,a5],[EventBlock::NEXT,a0]
    tst.l [EventBlock::NEXT,a5]
    beq FinishIt
    movea.l [EventBlock::NEXT,a5],a0
    move.l [EventBlock::BEFORE,a5],[EventBlock::BEFORE,a0]
    FinishIt:
    move.l a5,[a7]
    CallGem FinishEvent
    ReturnGem SAVED_A5
.endproc

;; Takes over a key and the state of Shift, Control and Alternate, as <ReadKeyboard> has them.
;; In: a7 = the stack, with the return address, the key, or 0, and the state, two words
;; Uses: d0-d2, a0-a2
.proc HandleTypedKey
    .enum Frame
        KEY = 8
        SHIFT_KEYS = $A
    .endenum
    link a6,#-4
    move.w [Frame::SHIFT_KEYS,a6],[ShiftKeysNow]
    tst.w [Frame::KEY,a6]
    beq Return
    move.w [Frame::KEY,a6],[a7]
    move.l [KeyboardOwner],-[a7]
    CallGem GiveKey
    addq.l #4,a7
    Return:
    ReturnGem 0
.endproc

;; Gives a process a key: to an event that waits for one, or else into the queue. The queue has room for 8, and further
;; keys are lost.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, and the key, a word
;; Uses: d0-d2, a0-a2
.proc GiveKey
    .enum Frame
        PROCESS = 8
        KEY = $C
    .endenum
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::KEY,a6],d7
    movea.l [Frame::PROCESS,a6],a0
    movea.l [ProcessRecord::INPUT,a0],a5
    movea.l [ProcessInput::KEY_EVENTS,a5],a4
    move.l a4,d0
    beq QueueKey
    move.w d7,[a7]
    move.l a4,-[a7]
    CallGem AnswerEvent
    addq.l #4,a7
    bra Return
    QueueKey:
    move.l a5,[a7]
    addi.l #$E,[a7]
    move.w d7,-[a7]
    CallGem KeepTypedKey
    addq.l #2,a7
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Takes over the state of the mouse's buttons, and chooses the process for a click with the left one: in <MouseArea>
;; its owner, on the desktop the owner of window 0, and in the menu bar or on a window the screen manager. When the
;; screen manager is the mouse's owner already, it stays so. From TOS 2.06 on `FindMouseOwner` makes the choice.
;; In: a7 = the stack, with the return address, the buttons, and how often they were clicked, two words
;; Uses: d0-d2, a0-a2
.proc HandleButtons
    .enum Frame
        LOCALS = -6
        PLACE = -2
        BUTTONS = 8
        CLICKS = $A
    .endenum
    link a6,#Frame::LOCALS
    move.l [MouseOwner],d0
    cmp.l [ScreenManager],d0
    beq KeepBefore
    cmpi.w #1,[Frame::BUTTONS,a6]
    bne KeepBefore
    tst.w [GemButtons]
    bne KeepBefore
    move.w [GemMouseY],[a7]
    move.w [GemMouseX],-[a7]
    CallGem ChooseOwnerOfPlace
    addq.l #2,a7
    move.w d0,[Frame::PLACE,a6]
    cmpi.w #1,[Frame::PLACE,a6]
    bne ChooseOwner
    move.l [AreaOwner],[MouseOwner]
    bra KeepBefore
    ChooseOwner:
    cmpi.w #-1,[Frame::PLACE,a6]
    bne TakeDesktopOwner
    move.l [ScreenManager],d0
    bra SetOwner
    TakeDesktopOwner:
    move.l [GemData + GemMemory::WINDOWS + WindowRecord::PROCESS],d0
    SetOwner:
    move.l d0,[MouseOwner]
    KeepBefore:
    addq.w #1,[ButtonChanges]
    move.w [GemButtons],[ButtonsBefore]
    move.w [GemClicks],[ClicksBefore]
    move.w [GemMouseX],[MouseXBefore]
    move.w [GemMouseY],[MouseYBefore]
    move.w [Frame::BUTTONS,a6],[GemButtons]
    move.w [Frame::CLICKS,a6],[GemClicks]
    move.w [Frame::CLICKS,a6],[a7]
    move.w [GemButtons],-[a7]
    move.l [MouseOwner],-[a7]
    CallGem TellButtons
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Whether the mouse's buttons are as an event waits for.
;; In: a7 = the stack, with the return address, the buttons, a word, and four bytes: 0, or 1 to wait until the buttons
;;   aren't as told; the number of clicks; the buttons that count; and their state
;; Out: d0 = 1 when the event has happened, else 0
;; Uses: d1-d2, a0-a2
.proc MatchButtons
    .enum Frame
        BUTTONS = 8
        WANTED = $A
    .endenum
    ; D7: the four bytes. D6: the first of them. D5: the buttons that count. D4: their state.
    link a6,#0
    movem.l d3-d7,-[a7]
    move.l [Frame::WANTED,a6],d7
    move.l d7,d0
    moveq #24,d1
    asr.l d1,d0
    and.l #$FF,d0
    move.w d0,d6
    move.l d7,d0
    asr.l #8,d0
    and.l #$FF,d0
    move.w d0,d5
    move.l d7,d0
    and.l #$FF,d0
    move.w d0,d4
    move.w d5,d0
    move.w d4,d1
    move.w [Frame::BUTTONS,a6],d2
    eor.w d2,d1
    and.w d1,d0
    beq AreThey
    clr.w d0
    bra TestReverse
    AreThey:
    moveq #1,d0
    TestReverse:
    cmp.w d0,d6
    bne AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Tells the events of a process that wait for the mouse's buttons what these are now, and finishes those that have
;; happened. Their answer is the number of the clicks, but not more than the event has asked for.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, the buttons, and the number of the clicks, words
;; Uses: d0-d2, a0-a2
.proc TellButtons
    .enum Frame
        PROCESS = 8
        BUTTONS = $C
        CLICKS = $E
    .endenum
    ; D6: the wanted clicks. D7: the clicks.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    move.w [Frame::CLICKS,a6],d7
    movea.l [Frame::PROCESS,a6],a0
    movea.l [ProcessRecord::INPUT,a0],a5
    movea.l [ProcessInput::BUTTON_EVENTS,a5],a3
    bra TestIfMore
    TestEvent:
    movea.l [EventBlock::NEXT,a3],a4
    move.l [EventBlock::WAITS_FOR,a3],[a7]
    move.w [Frame::BUTTONS,a6],-[a7]
    CallGem MatchButtons
    addq.l #2,a7
    tst.w d0
    beq TryNext
    move.l [EventBlock::WAITS_FOR,a3],d0
    moveq #16,d1
    asr.l d1,d0
    swap d0
    clr.w d0
    swap d0
    and.l #$FF,d0
    move.w d0,d6
    .if TOS_VERSION < $102
    cmp.w #1,d6
    bls KeepWaiters
    subq.w #1,[ClickWaiters]
    .else
    clr.l d0
    move.w [Frame::BUTTONS,a6],d0
    moveq #16,d1
    asl.l d1,d0
    move.l d0,[EventBlock::ANSWER,a3]
    .endif
    KeepWaiters:
    cmp.w d6,d7
    bls TakeWanted
    move.w d6,[a7]
    bra Answer
    TakeWanted:
    move.w d7,[a7]
    Answer:
    move.l a3,-[a7]
    CallGem AnswerEvent
    addq.l #4,a7
    TryNext:
    movea.l a4,a3
    TestIfMore:
    move.l a3,d0
    bne TestEvent
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Takes over the mouse's place. The VDI is asked for it, as the call may be late. Moving more than two pixels ends the
;; wait for another click.
;;
;; From TOS 1.02 on, for <PlayEvents> the place is the one that the call has: the pointer is drawn there, and the VDI is
;; told. In TOS 1.00 the call's place isn't used.
;;
;; When no button is pressed and the mouse has come to the menu's titles, the screen manager becomes its owner.
;; In: a7 = the stack, with the return address and the place, x and y, words
;; Uses: d0-d2, a0-a2
.proc HandleMouse
    .enum Frame
        LOCALS = -4
        NOW_Y = -4
        NOW_X = -2
        X = 8
        Y = $A
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    .if TOS_VERSION < $102
    clr.w [a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w #VDI_READ_MOUSE,-[a7]
    CallGem CallVdi, CallVdi2
    .if TOS_VERSION < $102
    addq.l #4,a7
    .else
    addq.l #6,a7
    .endif
    move.w [VdiAnsweredPoints],[Frame::NOW_X,a6]
    move.w [VdiAnsweredPoints + 2],[Frame::NOW_Y,a6]
    tst.w [ClickTicks]
    beq KeepPlace
    move.w [GemMouseX],d0
    sub.w [Frame::NOW_X,a6],d0
    cmp.w #2,d0
    bgt EndClicks
    move.w [GemMouseX],d0
    sub.w [Frame::NOW_X,a6],d0
    cmp.w #-2,d0
    blt EndClicks
    move.w [GemMouseY],d0
    sub.w [Frame::NOW_Y,a6],d0
    cmp.w #2,d0
    bgt EndClicks
    move.w [GemMouseY],d0
    sub.w [Frame::NOW_Y,a6],d0
    cmp.w #-2,d0
    bge KeepPlace
    EndClicks:
    move.w [ClickTicks],[a7]
    CallGem CountClickTime
    KeepPlace:
    move.w [Frame::NOW_X,a6],[GemMouseX]
    move.w [Frame::NOW_Y,a6],[GemMouseY]
    .if TOS_VERSION >= $102
    tst.w [PlaysEvents]
    beq TestMenu

    ; The mouse, the VDI's device 1, is to answer at once.
    move.w #1,[VdiWords]
    move.w #2,[VdiWords + 2]
    move.w #2,[a7]
    clr.w -[a7]
    move.w #VDI_INPUT_MODE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #4,a7
    move.w d6,[a7]
    move.w d7,-[a7]
    CallGem DrawPointerAt
    addq.l #2,a7
    move.w d7,[VdiPoints]
    move.w d6,[VdiPoints + 2]
    clr.w [a7]
    move.l #VDI_MOUSE_PLACE << 16 | 1,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #4,a7
    move.w d7,[GemMouseX]
    move.w d6,[GemMouseY]
    .endif
    TestMenu:
    tst.w [GemButtons]
    bne TellProcess
    tst.w [GemButtons]
    bne TellProcess
    tst.l [MenuTree]
    beq TellProcess
    move.l #MenuArea,[a7]
    move.w [GemMouseY],-[a7]
    move.w [GemMouseX],-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    cmp.w [LeavesMenu],d0
    beq TellProcess
    move.l [ScreenManager],[MouseOwner]
    TellProcess:
    move.w [GemMouseY],[a7]
    move.w [GemMouseX],-[a7]
    move.l [MouseOwner],-[a7]
    CallGem TellMousePlace
    addq.l #6,a7
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Tells the events of a process that wait for the mouse to enter or leave a rectangle where the mouse is, and finishes
;; those that have happened.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, and the place, x and y, words
;; Uses: d0-d2, a0-a2
.proc TellMousePlace
    .enum Frame
        PROCESS = 8
        X = $C
        Y = $E
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    movea.l [ProcessRecord::INPUT,a5],a0
    movea.l [ProcessInput::MOVE_EVENTS,a0],a4
    bra TestIfMore
    TestEvent:
    movea.l [EventBlock::NEXT,a4],a3
    .if TOS_VERSION < $102
    move.w [Frame::Y,a6],[a7]
    move.w [Frame::X,a6],-[a7]
    .else
    move.l [Frame::X,a6],-[a7]
    .endif
    move.l a4,-[a7]
    CallGem MatchPlace
    .if TOS_VERSION < $102
    addq.l #6,a7
    .else
    addq.l #8,a7
    .endif
    tst.w d0
    beq TryNext
    clr.w [a7]
    move.l a4,-[a7]
    CallGem AnswerEvent
    addq.l #4,a7
    TryNext:
    movea.l a3,a4
    TestIfMore:
    move.l a4,d0
    bne TestEvent
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Whether the mouse is where an event waits for it.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the mouse's place, x and y, words
;; Out: d0 = 1 when the event has happened, else 0
;; Uses: d1-d2, a0-a2
.proc MatchPlace
    .enum Frame
        LOCALS = -$A
        INSIDE = -$A
        AREA = -8
        EVENT = 8
        X = $C
        Y = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    btst #3,[EventBlock::FLAGS + 1,a5]
    bne UntilLeft
    clr.w d0
    bra KeepInside
    UntilLeft:
    moveq #1,d0

    ; The rectangle is in the event in two longs.
    KeepInside:
    move.w d0,[Frame::INSIDE,a6]
    move.l [EventBlock::WAITS_FOR,a5],d0
    moveq #16,d1
    asr.l d1,d0
    move.w d0,[Frame::AREA,a6]
    move.l [EventBlock::WAITS_FOR,a5],d0
    move.w d0,[Frame::AREA + 2,a6]
    move.l [EventBlock::ANSWER,a5],d0
    moveq #16,d1
    asr.l d1,d0
    move.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.l [EventBlock::ANSWER,a5],d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    cmp.w [Frame::INSIDE,a6],d0
    bne AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Has a process wait for a key. A key that is in the queue already is the answer at once.
;; In: a7 = the stack, with the return address and the <EventBlock>
;; Uses: d0-d2, a0-a2
.proc StartKeyEvent
    .enum Frame
        EVENT = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    movea.l [CurrentInput],a0
    tst.w [ProcessInput::KEY_COUNT,a0]
    beq AddIt
    move.l [CurrentInput],[a7]
    addi.l #ProcessInput::KEYS,[a7]
    CallGem TakeTypedKey
    swap d0
    clr.w d0
    swap d0
    move.l d0,[EventBlock::ANSWER,a5]
    move.l a5,[a7]
    CallGem FinishEvent
    bra Return
    AddIt:
    move.l [CurrentInput],[a7]
    addq.l #ProcessInput::KEY_EVENTS,[a7]
    move.l a5,-[a7]
    CallGem AddEvent
    addq.l #4,a7
    Return:
    ReturnGem SAVED_A5
.endproc

;; Has a process wait for some time. The list <TimerEvents> is in the order of the times, each counted from the one
;; before, so that the timer's interrupt has to count only for the first.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the number of the timer's interrupts, a long. 0
;;   counts as 1.
;; Uses: d0-d2, a0-a2
.proc StartTimeEvent
    .enum Frame
        EVENT = 8
        TICKS = $C
    .endenum
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    move.l [Frame::TICKS,a6],d7
    tst.l d7
    bne KeepTicks
    moveq #1,d7
    KeepTicks:
    CallGem LockInterrupts
    tst.l [TicksLeft]
    beq CountFromNow
    cmp.l [TicksLeft],d7
    bgt TicksSet
    move.l d7,[TicksLeft]
    TicksSet:
    bra FindPlace
    CountFromNow:
    move.l d7,[TicksLeft]
    clr.l [TicksPassed]
    FindPlace:
    ori.w #EventFlag::IS_TIME,[EventBlock::FLAGS,a5]
    movea.l #TimerEvents,a3
    suba.l [LinkDistance],a3
    movea.l [TimerEvents],a4
    bra TestNext
    NextEvent:
    cmp.l [EventBlock::WAITS_FOR,a4],d7
    ble PutItIn
    sub.l [EventBlock::WAITS_FOR,a4],d7
    movea.l a4,a3
    movea.l [EventBlock::NEXT,a3],a4
    TestNext:
    move.l a4,d0
    bne NextEvent
    PutItIn:
    move.l a3,[EventBlock::BEFORE,a5]
    move.l a5,[EventBlock::NEXT,a3]
    move.l d7,[EventBlock::WAITS_FOR,a5]
    move.l a4,[EventBlock::NEXT,a5]
    move.l a4,d0
    beq Return
    move.l [EventBlock::WAITS_FOR,a4],d0
    sub.l d7,d0
    move.l d0,d7
    move.l a5,[EventBlock::BEFORE,a4]
    move.l d7,[EventBlock::WAITS_FOR,a4]
    Return:
    CallGem UnlockInterrupts
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Has a process wait for the mouse's buttons. Buttons that are already as they should be are the answer at once.
;; In: a7 = the stack, with the return address, the <EventBlock>, and what it waits for, the four bytes that
;;   <MatchButtons> takes
;; Uses: d0-d2, a0-a2
.proc StartButtonEvent
    .enum Frame
        EVENT = 8
        REQUEST = $C
    .endenum
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    move.l [Frame::REQUEST,a6],d7
    move.l d7,[a7]
    move.w [GemButtons],-[a7]
    CallGem MatchButtons
    addq.l #2,a7
    tst.w d0
    beq TestClicks
    .if TOS_VERSION < $102
    move.l #1,[EventBlock::ANSWER,a5]
    .else
    clr.l d0
    move.w [GemButtons],d0
    moveq #16,d1
    asl.l d1,d0
    move.l d0,[EventBlock::ANSWER,a5]
    .endif
    move.l a5,[a7]
    CallGem FinishEvent
    bra Return
    TestClicks:
    ; Who waits for several clicks is counted, so that <TakeButtonChange> knows whether to count clicks.
    move.l d7,d0
    moveq #16,d1
    asr.l d1,d0
    swap d0
    clr.w d0
    swap d0
    and.l #$FF,d0
    move.w d0,d6
    cmp.w #1,d6
    ble AddIt
    addq.w #1,[ClickWaiters]
    AddIt:
    move.l d7,[EventBlock::WAITS_FOR,a5]
    move.l [CurrentInput],[a7]
    addi.l #ProcessInput::BUTTON_EVENTS,[a7]
    move.l a5,-[a7]
    CallGem AddEvent
    addq.l #4,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Has a process wait until the mouse enters a rectangle or leaves it. When it is already there, or already outside,
;; that is the answer at once.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the address of the request: a word that is 1 to
;;   wait for leaving and 0 for entering, and the <Rectangle>
;; Uses: d0-d2, a0-a2
.proc StartMouseEvent
    .enum Frame
        LEAVES = -$A
        AREA = -8
        EVENT = 8
        REQUEST = $C
    .endenum
    link a6,#-$A
    movem.l d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    move.w #$A,[a7]
    move.l [Frame::REQUEST,a6],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::LEAVES,[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.l a6,[a7]
    subq.l #-Frame::AREA,[a7]
    move.w [GemMouseY],-[a7]
    move.w [GemMouseX],-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    cmp.w [Frame::LEAVES,a6],d0
    beq TestLeaves
    move.l a5,[a7]
    CallGem FinishEvent
    bra Return
    TestLeaves:
    tst.w [Frame::LEAVES,a6]
    beq Enters
    ori.w #EventFlag::UNTIL_LEFT,[EventBlock::FLAGS,a5]
    bra KeepArea
    Enters:
    andi.w #~EventFlag::UNTIL_LEFT & $FFFF,[EventBlock::FLAGS,a5]
    KeepArea:
    clr.l d0
    move.w [Frame::AREA,a6],d0
    moveq #16,d1
    asl.l d1,d0
    move.w [Frame::AREA + 2,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[EventBlock::WAITS_FOR,a5]
    clr.l d0
    move.w [-4,a6],d0
    moveq #16,d1
    asl.l d1,d0
    move.w [-2,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[EventBlock::ANSWER,a5]
    move.l [CurrentInput],[a7]
    addq.l #ProcessInput::MOVE_EVENTS,[a7]
    move.l a5,-[a7]
    CallGem AddEvent
    addq.l #4,a7
    Return:
    ReturnGem SAVED_A5
.endproc
