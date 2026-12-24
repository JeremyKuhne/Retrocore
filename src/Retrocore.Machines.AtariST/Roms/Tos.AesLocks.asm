; retrocore: style=strict
;; TOS: THE AES'S TIMER AND ITS LOCKS
;;
;; What the AES does with the ticks that have passed, and the locks by which one process at a time has the screen.
;; Tos.asm describes the system as a whole.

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
