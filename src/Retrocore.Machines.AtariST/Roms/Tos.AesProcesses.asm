; retrocore: style=strict
;; TOS 1.04: THE AES'S PROCESSES, THE KEYBOARD AND THE MOUSE
;;
;; The AES's processes, and how the keyboard and the mouse get to them. The routines for interrupts only put a call into
;; <GemMemory::CALLS>. The dispatcher <SwitchProcess> makes these calls, each time that a process gives way, and then
;; goes on with the next process that can run.

;; Has the dispatcher call a routine later: puts the call into <GemMemory::CALLS>. It is also called by interrupts.
;; In: a7 = the stack, with the return address, the routine's address, and its argument, a long
;; Out: d0 = 1, or 0 when 32 calls wait already
;; Uses: d1-d2, a0-a2
.proc AddPendingCall
    .enum Frame
        ROUTINE = 8
        ARGUMENT = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    cmpi.w #32,[PendingCount]
    bge AnswerNo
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
    moveq #1,d0
    bra Return
    AnswerNo:
    clr.w d0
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

;; Makes the calls of <GemMemory::CALLS>. Meanwhile <CurrentProcess> is -1.
;;
;; While <RecordEvents> records, each call is copied to its buffer first. A time that follows another is added to that
;; one instead. The key Control and `\` ends the recording. For the first call it looks at what is before the buffer.
;; Uses: d0-d2, a0-a2
.proc RunPendingCalls
    ; A4: the process. D7: the ticks.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.b #1,[RunsPendingCalls]
    movea.l [CurrentProcess],a4
    move.l #$FFFFFFFF,[CurrentProcess]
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
    and.l #$FFFF0000,d0
    cmp.l #$2B1C0000,d0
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
    move.l [0,a0,a1.l],d0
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
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    clr.l [a7]
    move.w #VDI_SHIFT_KEYS,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w [VdiAnswerWords],d6
    clr.w d7
    movea.l [KeyboardOwner],a0
    movea.l [ProcessRecord::INPUT,a0],a0
    cmpi.w #8,[ProcessInput::KEY_COUNT,a0]
    bge TestKey

    ; The keyboard, the VDI's device 4, is to answer at once, also without a key. The count -1 asks for the keys' own
    ; numbers.
    movea.l #VdiWords,a5
    move.w #4,[a5]
    move.w #2,[2,a5]
    move.l #2,[a7]
    move.w #VDI_INPUT_MODE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w #-1,[a5]
    clr.w [2,a5]
    move.w #2,[a7]
    clr.w -[a7]
    move.w #VDI_KEY,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #4,a7
    tst.w [VdiControl + ControlArray::OUTPUT_WORDS]
    beq TestKey
    move.w [VdiAnswerWords],d7
    TestKey:
    tst.w d7
    bne PassIt
    cmp.w [ShiftKeysNow],d6
    beq Return
    PassIt:
    move.w d6,[a7]
    move.w d7,-[a7]
    move.l #HandleTypedKey,-[a7]
    CallNear AddPendingCall
    addq.l #6,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; The dispatcher: leaves the process that runs, and chooses the next one that can, which becomes <CurrentProcess>.
;;
;; Up to TOS 1.04, <GiveWay> comes here with the process's status, A0 and return address on the stack, and this keeps
;; the registers and goes to the process that is chosen. From TOS 1.06 on, <GiveWay> calls this and does the rest.
;;
;; A process that waits goes into <WaitingList>, unless one of its events has happened. When no process can run, the
;; calls and the keyboard are looked at until one can.
.proc SwitchProcess
    link a6,#0
    movem.l d7/a5,-[a7]
    .if TOS_VERSION < $106
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::CONTEXT,a0],[a7]
    CallGem SaveContext
    .endif
    movea.l [CurrentProcess],a5
    move.l [a5],[CurrentProcess]
    tst.w [ProcessRecord::STATE,a5]
    bne TestIfWaiting
    move.l a5,[a7]
    CallNear AppendProcess
    bra MakeCalls
    TestIfWaiting:
    cmpi.w #1,[ProcessRecord::STATE,a5]
    bne MakeCalls
    move.w [ProcessRecord::AWAITED_EVENTS,a5],d0
    and.w [ProcessRecord::HAPPENED_EVENTS,a5],d0
    beq LetItWait
    move.l a5,[a7]
    CallNear AppendProcess
    bra MakeCalls
    LetItWait:
    move.l [WaitingList],[a5]
    move.l a5,[WaitingList]
    MakeCalls:
    CallNear RunPendingCalls
    LookAtKeyboard:
    CallNear ReadKeyboard
    bra TestReady
    AppendReady:
    movea.l [ReadyList],a5
    move.l [a5],[ReadyList]
    move.l a5,[a7]
    CallNear AppendProcess
    TestReady:
    tst.l [ReadyList]
    bne AppendReady
    tst.l [CurrentProcess]
    bne TestCalls
    tst.w [PendingCount]
    beq LookAtKeyboard
    TestCalls:
    tst.w [PendingCount]
    bne MakeCalls
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::INPUT,a0],[CurrentInput]
    .if TOS_VERSION < $106
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::CONTEXT,a0],[a7]
    CallGem RestoreContext
    .endif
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

;; Starts the event of a lock: it has happened at once when the lock is free.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the <LockRecord>
;; Uses: d0-d2, a0-a2
.proc AwaitLock
    .enum Frame
        EVENT = 8
        LOCK = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    move.l [Frame::LOCK,a6],[a7]
    CallNearest TryLock
    tst.w d0
    beq LetItWait
    move.l a5,[a7]
    CallGem FinishEvent
    bra Return
    LetItWait:
    move.l [Frame::LOCK,a6],[a7]
    addq.l #LockRecord::WAITING,[a7]
    move.l a5,-[a7]
    CallGem AddEvent
    addq.l #4,a7
    Return:
    ReturnGem SAVED_A5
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
    tst.w [a5]
    ble Return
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
    CallNearest TakeTypedKey
    TestIfMore:
    movea.l [CurrentInput],a0
    tst.w [ProcessInput::KEY_COUNT,a0]
    bne DropNext
    ReturnGem 0
.endproc

;; Finishes an event that has happened: adds the answer's low word, and takes the event out of its list.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the answer, a word
;; Uses: d0-d2, a0-a2
.proc AnswerEvent
    .enum Frame
        EVENT = 8
        ANSWER = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    clr.l d0
    move.w [Frame::ANSWER,a6],d0
    or.l d0,[EventBlock::ANSWER,a5]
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
    CallNearest GiveKey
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
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PROCESS,a6],a0
    movea.l [ProcessRecord::INPUT,a0],a5
    movea.l [ProcessInput::KEY_EVENTS,a5],a4
    move.l a4,d0
    beq QueueKey
    move.w [Frame::KEY,a6],[a7]
    move.l a4,-[a7]
    CallNear AnswerEvent
    addq.l #4,a7
    bra Return
    QueueKey:
    lea [ProcessInput::KEYS,a5],a3
    cmpi.w #8,[ProcessInput::KEY_COUNT - ProcessInput::KEYS,a3]
    bge Return
    movea.l a3,a0
    movea.w [ProcessInput::KEYS_IN - ProcessInput::KEYS,a3],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [Frame::KEY,a6],[a0]
    addq.w #1,[ProcessInput::KEYS_IN - ProcessInput::KEYS,a3]
    cmpi.w #8,[ProcessInput::KEYS_IN - ProcessInput::KEYS,a3]
    bne CountKey
    clr.w [ProcessInput::KEYS_IN - ProcessInput::KEYS,a3]
    CountKey:
    addq.w #1,[ProcessInput::KEY_COUNT - ProcessInput::KEYS,a3]
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Takes over the state of the mouse's buttons, and chooses the process for a click with the left one: in <OwnedArea>
;; its owner, on the desktop the owner of window 0, and in the menu bar or on a window the screen manager. When the
;; screen manager is the mouse's owner already, it stays so.
;; In: a7 = the stack, with the return address, the buttons, and how often they were clicked, two words
;; Uses: d0-d2, a0-a2
.proc HandleButtons
    .enum Frame
        LOCALS = -2
        PLACE = -2
        BUTTONS = 8
        CLICKS = $A
    .endenum
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [MouseOwner],d0
    cmp.l [ScreenManager],d0
    beq.w KeepBefore
    cmpi.w #1,[Frame::BUTTONS,a6]
    bne.w KeepBefore
    tst.w [GemButtons]
    bne.w KeepBefore
    move.w [GemMouseX],d7
    move.w [GemMouseY],d6
    move.l #OwnedArea,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq TestMenuBar
    move.l [AreaOwner],[MouseOwner]
    bra KeepBefore
    TestMenuBar:
    move.l #MenuBarArea,[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    tst.w d0
    beq TestWindows
    move.w #-1,[Frame::PLACE,a6]
    bra ChooseOwner
    TestWindows:
    move.w d6,[a7]
    move.w d7,-[a7]
    CallGem FindWindowAt
    addq.l #2,a7
    tst.w d0
    beq OnDesktop
    moveq #-1,d0
    bra KeepPlace
    OnDesktop:
    clr.w d0
    KeepPlace:
    move.w d0,[Frame::PLACE,a6]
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
    CallNearest TellButtons
    addq.l #6,a7
    ReturnGem SAVED_D6 | SAVED_D7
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
    moveq #$18,d1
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
    CallNearest MatchButtons
    addq.l #2,a7
    tst.w d0
    beq TryNext
    move.l [EventBlock::WAITS_FOR,a3],d0
    moveq #$10,d1
    asr.l d1,d0
    swap d0
    clr.w d0
    swap d0
    and.l #$FF,d0
    move.w d0,d6
    cmp.w #1,d6
    bls KeepAnswer
    subq.w #1,[ClickWaiters]
    KeepAnswer:
    clr.l d0
    move.w [Frame::BUTTONS,a6],d0
    moveq #$10,d1
    asl.l d1,d0
    move.l d0,[EventBlock::ANSWER,a3]
    cmp.w d6,d7
    bls TakeWanted
    move.w d6,[a7]
    bra Answer
    TakeWanted:
    move.w d7,[a7]
    Answer:
    move.l a3,-[a7]
    CallNear AnswerEvent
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
;; For <PlayEvents> the place is the one that the call has: the pointer is drawn there, and the VDI is told.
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
    clr.l [a7]
    move.w #VDI_READ_MOUSE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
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
    tst.w [PlaysEvents]
    beq TestMenu

    ; The mouse, the VDI's device 1, is to answer at once.
    move.w #1,[VdiWords]
    move.w #2,[VdiWords + 2]
    move.l #2,[a7]
    move.w #VDI_INPUT_MODE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w d6,[a7]
    move.w d7,-[a7]
    CallGem DrawPointerAt
    addq.l #2,a7
    move.w d7,[VdiPoints]
    move.w d6,[VdiPoints + 2]
    move.l #1 << 16,[a7]
    move.w #VDI_MOUSE_PLACE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w d7,[GemMouseX]
    move.w d6,[GemMouseY]
    TestMenu:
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
    CallNearest TellMousePlace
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
    move.l [Frame::X,a6],-[a7]
    move.l a4,-[a7]
    CallNearest MatchPlace
    addq.l #8,a7
    tst.w d0
    beq TryNext
    clr.w [a7]
    move.l a4,-[a7]
    CallNear AnswerEvent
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
    moveq #$10,d1
    asr.l d1,d0
    move.w d0,[Frame::AREA,a6]
    move.l [EventBlock::WAITS_FOR,a5],d0
    move.w d0,[Frame::AREA + Rectangle::Y,a6]
    move.l [EventBlock::ANSWER,a5],d0
    moveq #$10,d1
    asr.l d1,d0
    move.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    move.l [EventBlock::ANSWER,a5],d0
    move.w d0,[Frame::AREA + Rectangle::HEIGHT,a6]
    pea [Frame::AREA,a6]
    move.w d6,-[a7]
    move.w d7,-[a7]
    CallGem IsInRectangle
    addq.l #8,a7
    cmp.w [Frame::INSIDE,a6],d0
    bne AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Whether a process has a name or a number.
;; In: a7 = the stack, with the return address, the name's address, or 0 to look at the number, the number, a word, and
;;   the <ProcessRecord>
;; Out: d0 = 1 or 0
;; Uses: d1-d2, a0-a2
.proc IsProcess
    .enum Frame
        LOCALS = -$A
        NAME_COPY = -$A
        NAME_END = -2
        NAME = 8
        ID = $C
        PROCESS = $E
    .endenum
    ; D7: the answer.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    clr.w d7
    clr.b [Frame::NAME_END,a6]
    tst.l [Frame::NAME,a6]
    beq TestNumber
    pea [Frame::NAME_COPY,a6]
    pea [ProcessRecord::NAME,a5]
    move.w #8,-[a7]
    CallGem CopyCountedBytes
    adda.w #10,a7
    pea [Frame::NAME_COPY,a6]
    move.l [Frame::NAME,a6],-[a7]
    CallGem IsSameText
    addq.l #8,a7
    move.w d0,d7
    bra Return
    TestNumber:
    move.w [ProcessRecord::ID,a5],d0
    cmp.w [Frame::ID,a6],d0
    beq AnswerYes
    clr.w d0
    bra KeepAnswer
    AnswerYes:
    moveq #1,d0
    KeepAnswer:
    move.w d0,d7
    Return:
    move.w d7,d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Finds a process by its name or its number.
;; In: a7 = the stack, with the return address, the name's address, or 0 to look for the number, and the number, a word
;; Out: d0 = the <ProcessRecord>, or 0 when there is none
;; Uses: d1-d2, a0-a2
.proc FindProcess
    .enum Frame
        NAME = 8
        ID = $C
    .endenum
    ; D7: the index.
    link a6,#-4
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestIfMore

    ; The three records in <GemMemory>, and then those of further accessories.
    TestRecord:
    move.w d7,d0
    muls #ProcessRecord::SIZE,d0
    add.l #GemData,d0
    move.l d0,[a7]
    addi.l #GemMemory::PROCESSES,[a7]
    move.w [Frame::ID,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear IsProcess
    addq.l #6,a7
    tst.w d0
    beq TryNextRecord
    move.w d7,d0
    muls #ProcessRecord::SIZE,d0
    add.l #GemData,d0
    add.l #GemMemory::PROCESSES,d0
    bra Return
    TryNextRecord:
    addq.w #1,d7
    TestIfMore:
    cmp.w #3,d7
    blt TestRecord
    clr.w d7
    bra TestIfMoreAccessories
    TestAccessory:
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #AccessoryRecords,a1
    move.l [0,a0,a1.l],[a7]
    move.w [Frame::ID,a6],-[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear IsProcess
    addq.l #6,a7
    tst.w d0
    beq TryNextAccessory
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #AccessoryRecords,a1
    move.l [0,a0,a1.l],d0
    bra Return
    TryNextAccessory:
    addq.w #1,d7
    TestIfMoreAccessories:
    cmp.w [AccessoryCount],d7
    blt TestAccessory
    clr.l d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Finds a record for a new process, and gives it its number: one of the three in <GemMemory>, or the last memory in
;; <AccessoryRecords>, which it counts then.
;; Out: d0 = the <ProcessRecord>
;; Uses: d1-d2, a0-a2
.proc TakeProcessRecord
    .enum Frame
        LOCALS = -8
        PROCESS = -4
    .endenum
    link a6,#Frame::LOCALS
    cmpi.w #3,[ProcessCount]
    bge TakeAccessory
    move.w [ProcessCount],d0
    muls #ProcessRecord::SIZE,d0
    add.l #GemData,d0
    add.l #GemMemory::PROCESSES,d0
    move.l d0,[Frame::PROCESS,a6]
    movea.l [Frame::PROCESS,a6],a0
    move.w [ProcessCount],[ProcessRecord::ID,a0]
    addq.w #1,[ProcessCount]
    bra KeepIt
    TakeAccessory:
    movea.w [AccessoryCount],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #AccessoryRecords,a0
    move.l [a0],[Frame::PROCESS,a6]
    move.w [AccessoryCount],d0
    addq.w #3,d0
    movea.l [Frame::PROCESS,a6],a1
    move.w d0,[ProcessRecord::ID,a1]
    addq.w #1,[AccessoryCount]
    KeepIt:
    movea.l [Frame::PROCESS,a6],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.w #1,[a0]
    move.l [Frame::PROCESS,a6],d0
    ReturnGem 0
.endproc

;; Names a process by a file's name, up to its ending, with spaces behind.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, and the name's address
;; Uses: d0-d2, a0-a2
.proc SetProcessName
    .enum Frame
        PROCESS = 8
        NAME = $C
    .endenum
    link a6,#-4
    move.l [Frame::PROCESS,a6],[a7]
    addi.l #ProcessRecord::NAME,[a7]
    move.l #8 << 16 | 32,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.w #46,[a7]
    move.l [Frame::PROCESS,a6],-[a7]
    addi.l #ProcessRecord::NAME,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextUpTo
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Makes a process that is ready to run.
;; In: a7 = the stack, with the return address, the routine that it starts with, the address of its name, and what
;;   <ProcessRecord::START> gets
;; Out: d0 = the <ProcessRecord>
;; Uses: d1-d2, a0-a2
.proc StartProcess
    .enum Frame
        ROUTINE = 8
        NAME = $C
        START = $10
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    CallNear TakeProcessRecord
    movea.l d0,a5
    move.l [Frame::START,a6],[ProcessRecord::START,a5]
    move.l [Frame::NAME,a6],[a7]
    move.l a5,-[a7]
    CallNearest SetProcessName
    addq.l #4,a7
    move.l [Frame::ROUTINE,a6],[a7]
    move.l a5,-[a7]
    CallGem PushStart
    addq.l #4,a7
    clr.w [ProcessRecord::STATE,a5]
    move.l [ReadyList],[a5]
    move.l a5,[ReadyList]
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Copies bytes into a process's queue or out of it. A message to redraw a part of a window isn't added when there is
;; one for the same window already: that one's rectangle gets larger instead.
;; In: a7 = the stack, with the return address, not 0 to write, a word, the <ProcessRecord>, and the <QueueRequest>
;; Uses: d0-d2, a0-a2
.proc MoveQueueBytes
    .enum Frame
        WRITES = 8
        PROCESS = $A
        REQUEST = $E
    .endenum
    ; D7: the count of the bytes. D6: the place of a message in the queue. A3: the new message. A4: an older one.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    movea.l [Frame::REQUEST,a6],a0
    move.w [QueueRequest::BYTES,a0],d7
    tst.w [Frame::WRITES,a6]
    beq.w ReadThem
    move.w d7,[a7]
    movea.l [Frame::REQUEST,a6],a0
    move.l [QueueRequest::ADDRESS,a0],-[a7]
    move.w [ProcessRecord::QUEUE_BYTES,a5],d0
    ext.l d0
    add.l [ProcessRecord::QUEUE_ADDRESS,a5],d0
    move.l d0,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    movea.l a5,a3

    ; The new message is now behind the queue's end, and only becomes a part of it when the count goes up.
    move.w [ProcessRecord::QUEUE_BYTES,a5],d0
    ext.l d0
    adda.l d0,a3
    adda.l #ProcessRecord::QUEUE,a3
    cmpi.w #GemMessageKind::REDRAW,[a3]
    bne CountBytes
    clr.w d6
    bra TestIfMore
    TestMessage:
    movea.l a5,a4
    adda.w d6,a4
    adda.l #ProcessRecord::QUEUE,a4
    cmpi.w #GemMessageKind::REDRAW,[a4]
    bne TryNext
    move.w [GemMessage::WINDOW,a3],d0
    cmp.w [GemMessage::WINDOW,a4],d0
    bne TryNext
    pea [GemMessage::WORDS,a4]
    pea [GemMessage::WORDS,a3]
    CallGem UniteRectangles
    addq.l #8,a7
    clr.w d7
    bra TestIfMore
    TryNext:
    move.w [GemMessage::MORE_BYTES,a4],d0
    add.w #16,d0
    add.w d0,d6
    TestIfMore:
    cmp.w [ProcessRecord::QUEUE_BYTES,a5],d6
    bge CountBytes
    tst.w d7
    bne TestMessage
    CountBytes:
    add.w d7,[ProcessRecord::QUEUE_BYTES,a5]
    bra Return
    ReadThem:
    move.w d7,[a7]
    move.l [ProcessRecord::QUEUE_ADDRESS,a5],-[a7]
    movea.l [Frame::REQUEST,a6],a0
    move.l [QueueRequest::ADDRESS,a0],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7

    ; What is left moves to the start.
    sub.w d7,[ProcessRecord::QUEUE_BYTES,a5]
    tst.w [ProcessRecord::QUEUE_BYTES,a5]
    beq Return
    move.w [ProcessRecord::QUEUE_BYTES,a5],[a7]
    move.w d7,d0
    ext.l d0
    add.l [ProcessRecord::QUEUE_ADDRESS,a5],d0
    move.l d0,-[a7]
    move.l [ProcessRecord::QUEUE_ADDRESS,a5],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Starts the event of reading from a process's queue or of writing to it. It has happened at once when the queue has
;; any bytes, or has the room. Then an event that waits to do the opposite is finished too, without a look at how many
;; bytes or how much room it needs. For a process that doesn't exist, it goes on with the address 0.
;; In: a7 = the stack, with the return address, not 0 to write, a word, the <EventBlock>, and the <QueueRequest>
;; Uses: d0-d2, a0-a2
.proc UseQueue
    .enum Frame
        LOCALS = -6
        IS_READY = -6
        LIST = -4
        WRITES = 8
        EVENT = $A
        REQUEST = $E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    movea.l [Frame::REQUEST,a6],a3
    move.w [a3],[a7]
    clr.l -[a7]
    CallGem FindProcess
    addq.l #4,a7
    movea.l d0,a4
    tst.w [Frame::WRITES,a6]
    beq TestBytes
    move.w #128,d0
    sub.w [ProcessRecord::QUEUE_BYTES,a4],d0
    cmp.w [QueueRequest::BYTES,a3],d0
    bge HasRoom
    clr.w d0
    bra KeepRoom
    HasRoom:
    moveq #1,d0
    KeepRoom:
    move.w d0,[Frame::IS_READY,a6]
    bra ChooseList
    TestBytes:
    tst.w [ProcessRecord::QUEUE_BYTES,a4]
    bgt HasBytes
    clr.w d0
    bra KeepBytes
    HasBytes:
    moveq #1,d0
    KeepBytes:
    move.w d0,[Frame::IS_READY,a6]

    ; The list is the one that the event waits in, or that of the opposite when it has happened.
    ChooseList:
    move.w [Frame::WRITES,a6],d0
    move.w [Frame::IS_READY,a6],d1
    eor.w d1,d0
    beq TakeReaders
    move.l a4,d0
    add.l #ProcessRecord::WRITERS,d0
    bra KeepList
    TakeReaders:
    move.l a4,d0
    add.l #ProcessRecord::READERS,d0
    KeepList:
    move.l d0,[Frame::LIST,a6]
    tst.w [Frame::IS_READY,a6]
    beq LetItWait
    move.l a3,[a7]
    move.l a4,-[a7]
    move.w [Frame::WRITES,a6],-[a7]
    CallNear MoveQueueBytes
    addq.l #6,a7
    move.l a5,[a7]
    CallGem FinishEvent
    movea.l [Frame::LIST,a6],a0
    movea.l [a0],a5
    move.l a5,d0
    beq EndReady
    ori.w #EventFlag::IS_MOVED,[EventBlock::FLAGS,a5]
    movea.l [Frame::LIST,a6],a0
    move.l [EventBlock::NEXT,a5],[a0]
    tst.l [EventBlock::NEXT,a5]
    beq MoveForOther
    movea.l [EventBlock::NEXT,a5],a0
    move.l [EventBlock::BEFORE,a5],[EventBlock::BEFORE,a0]
    MoveForOther:
    move.l [EventBlock::WAITS_FOR,a5],[a7]
    move.l a4,-[a7]
    tst.w [Frame::WRITES,a6]
    beq OtherWrites
    clr.w -[a7]
    bra FinishOther
    OtherWrites:
    move.w #1,-[a7]
    FinishOther:
    CallNear MoveQueueBytes
    addq.l #6,a7
    move.l a5,[a7]
    CallGem FinishEvent
    EndReady:
    bra Return
    LetItWait:
    move.l [Frame::REQUEST,a6],[EventBlock::WAITS_FOR,a5]
    move.l [Frame::LIST,a6],[a7]
    move.l a5,-[a7]
    CallGem AddEvent
    addq.l #4,a7
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
