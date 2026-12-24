; retrocore: style=strict
;; TOS: THE AES'S INTERRUPTS
;;
;; What the AES does during interrupts. The VDI calls it for the mouse and for the timer. These routines have stacks of
;; their own, and leave all work on processes to the dispatcher (<AddPendingCall>).

;; The VDI's routine for the mouse's buttons.
;;
;; When a process waits for more than one click, the first press starts a time, <ClickTicks>. Until it is over, each
;; time that the same buttons go down counts as another click and gives some time more, and nothing is told. Without
;; such a process each change is told at once.
;; In: d0 = the buttons, a word
;; Keeps: d0-d2, a0-a2
.proc ButtonInterrupt
    move.l a7,[MouseStack]
    lea [MouseStackEnd],a7
    movem.l d0-d2/a0-a2,-[a7]
    .if TOS_VERSION >= $104
    cmp.w [ButtonsNow],d0
    beq Return
    tst.w [ClickTicks]
    beq TestIfWaiting
    cmp.w [ClickedButtons],d0
    bne SetButtons
    addq.w #1,[ClickCount]
    addq.w #3,[ClickTicks]
    bra SetButtons
    TestIfWaiting:
    tst.w [ClickWaiters]
    beq TellIt
    tst.w d0
    beq TellIt
    move.w #1,[ClickCount]
    move.w d0,[ClickedButtons]
    move.w [ClickTime],[ClickTicks]
    bra SetButtons
    .endif
    TellIt:
    move.w d0,-[a7]
    .if TOS_VERSION < $104
    jsr [TakeButtonChange]
    addq.l #2,a7
    .else
    move.w #1,-[a7]
    move.w d0,-[a7]
    pea [HandleButtons]
    jsr [AddPendingCall]
    addq.l #8,a7
    move.w [a7]+,d0
    SetButtons:
    move.w d0,[ButtonsNow]
    .endif
    Return:
    movem.l [a7]+,d0-d2/a0-a2
    movea.l [MouseStack],a7
    rts
.endproc

;; The VDI's routine for the mouse's movements.
;; In: d0 = the mouse's column; d1 = its line
;; Keeps: d0-d2, a0-a2
.proc MoveInterrupt
    move.l a7,[MouseStack]
    lea [MouseStackEnd],a7
    movem.l d0-d2/a0-a2,-[a7]
    move.w d1,-[a7]
    move.w d0,-[a7]
    move.l #HandleMouse,-[a7]
    jsr [AddPendingCall]
    addq.l #8,a7
    movem.l [a7]+,d0-d2/a0-a2
    movea.l [MouseStack],a7
    rts
.endproc

;; Calls <PointerRoutine>, which draws the mouse pointer.
;; In: a7 = the stack, with the return address, and the column and the line, two words
;; Uses: d0-d2, a0-a2
.proc DrawPointerAt
    .enum Frame
        X = 4
        Y = 6
    .endenum
    move.w [Frame::X,a7],d0
    move.w [Frame::Y,a7],d1
    .if TOS_VERSION < $104
    movea.l [PointerRoutine],a0
    jsr [a0]
    .else
    move.l [PointerRoutine],-[a7]
    .endif
    rts
.endproc

;; A routine that does nothing: <PointerRoutine> at first, and from TOS 1.02 on also what the VDI calls for the mouse
;; during <PlayEvents>.
.proc IgnorePointer
    rts
.endproc

;; The AES's routine for the timer's interrupt. When the first of <TimerEvents> has happened, it has <HandleTicks>
;; called. If there is no room for the call, from TOS 1.04 on it tries again with the next interrupt; before that the
;; call is lost.
;;
;; It ends with the routine that was there before, <OldTickRoutine>.
;; Uses: d0-d2, a0-a2
.proc CountTick
    move.l a7,[TimerStack]
    lea [TimerStackEnd],a7
    .if TOS_VERSION >= $104
    addq.l #1,[TickCount]
    .endif
    tst.l [TicksLeft]
    beq CountClicks
    addq.l #1,[TicksPassed]
    subq.l #1,[TicksLeft]
    bne CountClicks
    move.l [TicksPassed],-[a7]
    move.l #HandleTicks,-[a7]
    jsr [AddPendingCall]
    addq.l #8,a7
    .if TOS_VERSION >= $104
    tst.w d0
    bne CountClicks
    addq.l #1,[TicksLeft]
    .endif
    CountClicks:
    move.w #1,-[a7]
    .if TOS_VERSION < $104
    jsr [CountClickTime]
    .else
    bsr CountClickTime
    .endif
    addq.l #2,a7
    movea.l [TimerStack],a7
    .if TOS_VERSION < $104
    movea.l [OldTickRoutine],a0
    jsr [a0]
    .else
    move.l [OldTickRoutine],-[a7]
    .endif
    rts
.endproc

.if TOS_VERSION >= $104
;; Takes interrupts off the time in which clicks are counted, <ClickTicks>. When it is over, the clicks are told, and if
;; the buttons have changed since, their state as well.
;; In: a7 = the stack, with the return address and the number of the interrupts, a word
;; Uses: d0-d2, a0-a2
.proc CountClickTime
    .enum Frame
        TICKS = 4
    .endenum
    move.w [Frame::TICKS,a7],d0
    tst.w [ClickTicks]
    beq Return
    sub.w d0,[ClickTicks]
    bne Return
    move.w [ClickCount],-[a7]
    move.w [ClickedButtons],-[a7]
    pea [HandleButtons]
    jsr [AddPendingCall]
    addq.l #8,a7
    move.w [ButtonsNow],d0
    cmp.w [ClickedButtons],d0
    beq Return
    move.w #1,-[a7]
    move.w [ButtonsNow],-[a7]
    pea [HandleButtons]
    jsr [AddPendingCall]
    addq.l #8,a7
    Return:
    rts
.endproc

;; Waits for one more interrupt of the timer than the number says, without giving the other processes a turn. With 0 it
;; returns at once.
;; In: a7 = the stack, with the return address and the number, a long
;; Uses: d0
.proc WaitTicks
    .enum Frame
        TICKS = 4
    .endenum
    move.l [Frame::TICKS,a7],d0
    beq Return
    add.l [TickCount],d0
    NotYet:
    cmp.l [TickCount],d0
    bcc NotYet
    Return:
    rts
.endproc
.endif
