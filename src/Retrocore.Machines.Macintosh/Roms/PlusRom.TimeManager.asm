; retrocore: style=strict
;; Macintosh Plus ROM: the timer's tasks, the <TimeManager> ($4175D2-$4176F7)
;;
;; Calls a program's routines after a number of milliseconds. The tasks are in a queue, in no order, each with the time
;; that it still has. The VIA's timer 2 runs for the one that is the soonest, <TimerVariables::CURRENT>, or for
;; <LONGEST_TIME> if that is longer off. When it is through, its time is taken off every task's, and the next is chosen.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has the calls. It gives a task's time only a word, but the ROM keeps a
;; long there, so a task made as the book has it is 2 bytes too short.

;; What <TimeManager> has, as offsets.
.enum TimerVariables
    ;; The milliseconds that timer 2 was started for: a long.
    STARTED_FOR = 0
    ;; The task that timer 2 runs for, or 0.
    CURRENT = 4
    ;; The tasks' <Queue>.
    TASKS = 8
    ;; The first task, or 0.
    FIRST = 10
.endenum

;; A task of the <TimeManager>'s, as offsets. It starts as a <Task>.
.enum TimerTask
    ;; The next task, or 0.
    NEXT = 0
    ;; What kind of queue it is for: a word, which the ROM leaves alone.
    TYPE = 4
    ;; The routine.
    ;; Also: tmAddr (INSIDEMAC4)
    ROUTINE = 6
    ;; The milliseconds that are left, counted from when timer 2 was last started, or 0 when the task isn't waiting: a
    ;; long.
    ;; Also: tmCount (INSIDEMAC4)
    TIME = 10
.endenum

;; The counts of the VIA's timers in a millisecond, about: they count 783,360 a second.
COUNTS_A_MILLISECOND = 780

;; The most milliseconds that timer 2 can count.
LONGEST_TIME = 84

;; Adds a task to the <TimeManager>'s: the InsTime trap. It doesn't run until <PrimeTimeRoutine> gives it a time.
;; In: a0 = the <TimerTask>, with <TimerTask::ROUTINE> set, and 0 in <TimerTask::TIME>
;; Out: d0 = 0
;; Keeps: d2-d7, a0, a2-a7
.proc InsTimeRoutine
    movea.l [TimeManager].w,a1
    lea [TimerVariables::TASKS,a1],a1
    Trap Enqueue
    moveq #0,d0
    rts
.endproc

;; Takes a task from the <TimeManager>'s: the RmvTime trap. The timer starts again for the others if it ran for this
;; one, without taking off the time that has passed, so they come that much later.
;;
;; What it leaves in D0 isn't a result, though the documents say so.
;; In: a0 = the <TimerTask>
;; Keeps: d3-d7, a2-a7
.proc RmvTimeRoutine
    movea.l [TimeManager].w,a1
    lea [TimerVariables::TASKS,a1],a1
    Trap Dequeue
    movea.l [TimeManager].w,a1
    move.l [TimerVariables::CURRENT,a1],d0
    cmp.l a0,d0
    bne Done
    bsr ChooseTask
    Done:
    rts
.endproc

;; Has a task run after some milliseconds: the PrimeTime trap.
;;
;; The time counts from when timer 2 was last started, so while it runs for another task, this one comes too early, by
;; up to <LONGEST_TIME>. If more than its whole time has passed since then, its time goes below 0, and it comes too late
;; instead, by up to 83 milliseconds. A task with a time of 0 never runs.
;;
;; What it leaves in D0 isn't a result, though the documents say so.
;; In: a0 = the <TimerTask>, which <InsTimeRoutine> has added, d0 = the milliseconds, a long
;; Keeps: d2-d7, a2-a7
.proc PrimeTimeRoutine
    move.l d0,[TimerTask::TIME,a0]
    movea.l [TimeManager].w,a0
    move sr,-[a7]
    move #INTERRUPTS_OFF,sr
    move.l [TimerVariables::CURRENT,a0],d1
    beq NoneWaits

    ; Leaves the timer alone if it runs for a task that is sooner.
    movea.l d1,a1
    cmp.l [TimerTask::TIME,a1],d0
    bge Done

    ; Takes off the time that has passed, and chooses the task again. This was perhaps to read the timer's low byte too,
    ; but it writes a 0 there.
    moveq #0,d1
    movea.l [ViaAddress].w,a1
    move.b [Via::TIMER_2_HIGH,a1],d1
    ror.w #8,d1
    move.b d1,[Via::TIMER_2_LOW,a1]
    divu #COUNTS_A_MILLISECOND,d1
    ext.l d1
    sub.l d1,[a0]
    bsr.w HandleTimer
    bra Done
    NoneWaits:
    bsr ChooseTask
    Done:
    move [a7]+,sr
    rts
.endproc

;; Starts timer 2 for the soonest of the tasks that wait, or stops its interrupts if there is none.
;; Out: d0-d1, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc ChooseTask
    movea.l [ViaAddress].w,a1
    move.b #1 << TIMER_2_BIT,[Via::INTERRUPT_ENABLE,a1]
    move.l d2,-[a7]

    ; D2 has the least time so far, and D1 its task. The least time starts as the greatest number.
    moveq #-1,d2
    bclr #$1F,d2
    moveq #0,d1
    movea.l [TimeManager].w,a1
    move.l [TimerVariables::FIRST,a1],d0
    beq AllSeen
    NextTask:
    movea.l d0,a0
    tst.l [TimerTask::TIME,a0]
    beq GoOn
    cmp.l [TimerTask::TIME,a0],d2
    blt GoOn
    move.l [TimerTask::TIME,a0],d2
    move.l a0,d1
    GoOn:
    move.l [a0],d0
    bne NextTask
    AllSeen:
    move.l d1,[TimerVariables::CURRENT,a1]
    move.l [a7]+,d2
    bsr StartTimer
    rts
.endproc

;; Starts timer 2 for a task.
;;
;; It writes the count's high byte, which starts the timer, before the low byte. So the timer takes the low byte that
;; was written before, and is up to a third of a millisecond off.
;; In: d1 = the <TimerTask>, or 0 to do nothing
;; Keeps: d2-d7, a2-a7
.proc StartTimer
    tst.l d1
    beq Done
    movea.l d1,a1
    move.l [TimerTask::TIME,a1],d1
    moveq #LONGEST_TIME,d0
    cmp.l d0,d1
    ble Start
    move.l d0,d1
    Start:
    movea.l [TimeManager].w,a1
    move.l d1,[a1]
    mulu #COUNTS_A_MILLISECOND,d1
    movea.l [ViaAddress].w,a1
    ror.w #8,d1
    move.b d1,[Via::TIMER_2_HIGH,a1]
    ror.w #8,d1
    move.b d1,[Via::TIMER_2_LOW,a1]
    move.b #$80 | 1 << TIMER_2_BIT,[Via::INTERRUPT_ENABLE,a1]
    lea [HandleTimer,pc],a0
    move.l a0,[Lvl1DT + TIMER_2_BIT * 4].w
    Done:
    rts
.endproc

;; The handler of timer 2's interrupt, in <Lvl1DT>: takes the time that has passed off each waiting task's, starts the
;; timer for the next, and calls the current one's routine if its time is over.
;;
;; Another task whose time is over at the same moment gets a time of 0, which is that of a task that doesn't wait. So it
;; never runs.
;; Keeps: d0-d1, a0-a1
.proc HandleTimer
    movem.l d0-d1/a0-a1,-[a7]
    movea.l [TimeManager].w,a1
    move.l [TimerVariables::FIRST,a1],d0
    beq Done
    move.l [a1],d1
    NextTask:
    movea.l d0,a0
    tst.l [TimerTask::TIME,a0]
    beq GoOn
    sub.l d1,[TimerTask::TIME,a0]
    GoOn:
    move.l [a0],d0
    bne NextTask

    ; The one that the timer ran for, before the next is chosen.
    movea.l [TimerVariables::CURRENT,a1],a0
    move.l a0,-[a7]
    bsr.w ChooseTask
    movea.l [a7]+,a0
    tst.l [TimerTask::TIME,a0]
    bgt Done
    clr.l [TimerTask::TIME,a0]

    ; The routine gets its own address in A0.
    movea.l [TimerTask::ROUTINE,a0],a0
    jsr [a0]
    Done:
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc
