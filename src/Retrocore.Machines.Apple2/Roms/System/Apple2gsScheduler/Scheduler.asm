; retrocore: style=strict
;; The Scheduler, tool set 7 ($DBDF-$DD1A): it holds the tasks that code such as an interrupt handler must not run at
;; once, since they use code that may be in use, until the busy word is 0 again.

;; The functions of the Scheduler: the count of entries with this one, and each function's address less one.
SchedulerFunctions:
    .dword (SchBootInit - SchedulerFunctions) / 4
    .dword FIRMWARE_BANK + SchBootInit - 1
    .dword FIRMWARE_BANK + SchBootInit::SchStartUp - 1
    .dword FIRMWARE_BANK + SchBootInit::SchStartUp - 1
    .dword FIRMWARE_BANK + SchVersion - 1
    .dword FIRMWARE_BANK + SchBootInit::SchReset - 1
    .dword FIRMWARE_BANK + SchVersion::SchStatus - 1
    .dword Return0 - 1
    .dword Return0 - 1
    .dword FIRMWARE_BANK + SchAddTask - 1
    .dword FIRMWARE_BANK + SchFlush - 1

;; SchBootInit: makes the busy word 0 and the queue empty, and points the busy word's vectors at the Scheduler. It
;; changes only the vectors' addresses: their jmls are there already.
;; Out: A = 0, carry = clear
;; Entry:
;;   SchReset = leaves the vectors as they are
;;   SchStartUp = does nothing, for SchShutDown too
.proc SchBootInit
    clc
    bcc Clear

    ;; Sets the carry for a reset.
    SchReset:
    sec

    ;; Empties the queue.
    Clear:
    lda #0
    sta BusyWord
    sta SchedulerRunning
    lda #NO_TASKS
    sta LastTask
    bcc SetVectors
    jml Return0

    ;; Sets the vectors.
    SetVectors:
    lda #IncrementBusy
    sta l:IncrementBusyVector + 1
    lda #DecrementBusy
    sta l:DecrementBusyVector + 1
    sep #%00110000
    .a8
    .i8
    lda #FIRMWARE_BANK >> 16
    sta l:IncrementBusyVector + 3
    sta l:DecrementBusyVector + 3
    rep #%00110000

    ;; Ends the call.
    SchStartUp:
    .a16
    .i16
    jml Return0
.endproc

;; SchVersion: puts the version, <SCHEDULER_VERSION>, in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   SchStatus = puts $FFFF there, as the Scheduler is always active
.proc SchVersion
    ;; The caller's result.
    Result = $07

    lda #SCHEDULER_VERSION
    bra SetResult

    ;; It is active.
    SchStatus:
    lda #$FFFF

    ;; Puts A in the caller's result.
    SetResult:
    sta Result,s
    jml Return0
.endproc

;; SchFlush: empties the queue without running its tasks.
;; Out: A = 0, carry = clear
.proc SchFlush
    lda #NO_TASKS
    sta LastTask
    jml Return0
.endproc

;; SchAddTask: puts a task in the queue. <DecrementBusy> runs it.
;; Out: A = 0, carry = clear
.proc SchAddTask
    ;; The task's address, with the kept data bank on the stack.
    Task = $08

    ;; The caller's result: $00FF for a task in the queue, and 0 when it is full.
    Result = $0C

    sep #%00110000
    .a8
    .i8
    phb
    lda #BUS_BANK >> 16
    pha
    plb
    lda a:LastTask
    inc a
    cmp #MAXIMUM_TASKS
    bcs Full
    sta a:LastTask
    asl a
    asl a
    tax
    rep #%00110000
    .a16
    .i16
    lda Task,s
    sta a:SchedulerTasks,x
    inx
    inx
    lda Task + 2,s
    sta a:SchedulerTasks,x
    lda #$00FF
    bra SetResult

    ;; There is no room.
    Full:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda #0

    ;; Puts A in the caller's result.
    SetResult:
    sta Result,s
    plb
    jml Return4
.endproc

;; Subtracts 1 from the busy word, and at 0 runs the tasks in the queue, first in first out: what
;; <DecrementBusyVector> jumps to. The word doesn't go below 0. A task that uses the busy word itself doesn't start
;; the queue again.
;;
;; It is called far with 16-bit registers. Each task is called far with 16-bit registers, the data bank $E0 and the
;; interrupts off, and returns with an rtl, with registers of either size.
;; Keeps: A, X, Y
.proc DecrementBusy
    php
    sei
    pha
    lda BusyWord
    dec a
    sta BusyWord
    beq RunTasks
    bmi Below

    ;; Returns.
    Return:
    pla
    plp
    rtl

    ;; It was 0 already, so it stays that.
    Below:
    lda #0
    sta BusyWord

    ;; Runs the tasks, unless they already run or there are none.
    RunTasks:
    lda SchedulerRunning
    and #$00FF
    bne Return
    lda l:LastTask - 1
    bpl HaveTasks
    pla
    plp
    rtl

    ;; The first task is at the start of the queue.
    HaveTasks:
    phx
    phy
    sep #%00100000
    .a8
    phb
    lda #BUS_BANK >> 16
    pha
    plb
    lda #1
    sta a:SchedulerRunning

    ;; Calls it, with an rtl to its address less one, after the address that it returns to.
    NextTask:
    phk
    per TaskReturn - 1
    lda a:SchedulerTasks + 2
    pha
    rep #%00100000
    .a16
    lda a:SchedulerTasks
    dec a
    pha
    rtl

    ;; Moves the other tasks down. The last move is of the bytes after the queue.
    TaskReturn:
    rep #%00110000
    pea $E0E0
    plb
    plb
    sei
    ldx #0

    ;; Moves two bytes.
    Move:
    lda a:SchedulerTasks + TASK_SIZE,x
    sta a:SchedulerTasks,x
    inx
    inx
    cpx #MAXIMUM_TASKS * TASK_SIZE - 2
    bcc Move
    sep #%00100000
    .a8
    dec a:LastTask
    bpl NextTask
    stz a:SchedulerRunning
    rep #%00100000
    .a16
    plb
    ply
    plx
    bra Return
.endproc

;; Adds 1 to the busy word: what <IncrementBusyVector> jumps to. It is called far with 16-bit registers.
;; Keeps: A, X, Y
.proc IncrementBusy
    php
    sei
    pha
    lda BusyWord
    inc a
    sta BusyWord
    pla
    plp
    rtl
.endproc

;; Gets the busy word. No code in the ROM calls it.
;; Out: A = the busy word
.proc GetBusy
    lda BusyWord
    rtl
.endproc
