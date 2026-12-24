; retrocore: style=strict
;; The Scheduler, tool set 7, in ROM 00 ($C7B9-$C8F2), which has it in this bank: it holds the tasks that code such as
;; an interrupt handler must not run at once, since they use code that may be in use, until the busy word is 0 again.

;; The queue's tasks, a long address each, the next to run first.
SchedulerTasks = $E01DDF

;; The number of the last task in the queue, or <NO_TASKS>.
LastTask = $E01DEF

;; The tasks that the queue has room for.
MAXIMUM_TASKS = 4

;; The bytes of a task in the queue: its address, and one more.
TASK_SIZE = 4

;; The value of <LastTask> for an empty queue.
NO_TASKS = $FF

;; The version of the Scheduler: 1.0.
SCHEDULER_VERSION = $0100

;; SchBootInit: makes the busy word 0 and the queue empty, and points the busy word's vectors at the Scheduler. It
;; changes only the vectors' addresses: their jmls are there already.
;; Out: A = 0, carry = clear
.proc SchBootInit
    lda #0
    sta l:BusyWord
    lda #NO_TASKS
    sta l:LastTask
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
    .a16
    .i16
    jmp Return0
.endproc

;; SchStartUp: does nothing.
;; Out: A = 0, carry = clear
.proc SchStartUp
    jmp Return0
.endproc

;; SchShutDown: does nothing.
;; Out: A = 0, carry = clear
.proc SchShutDown
    jmp Return0
.endproc

;; SchVersion: puts the version, <SCHEDULER_VERSION>, in the caller's result.
;; Out: A = 0, carry = clear
.proc SchVersion
    ;; The caller's result.
    Result = $07

    lda #SCHEDULER_VERSION
    sta Result,s
    jmp Return0
.endproc

;; SchReset: makes the busy word 0 and the queue empty.
;; Out: A = 0, carry = clear
.proc SchReset
    lda #0
    sta l:BusyWord
    lda #NO_TASKS
    sta l:LastTask
    jmp Return0
.endproc

;; SchStatus: puts "true" in the caller's result, as the Scheduler is always active.
;; Out: A = 0, carry = clear
.proc SchStatus
    ;; The caller's result.
    Result = $07

    lda #$FFFF
    sta Result,s
    jmp Return0
.endproc

;; The functions of the Scheduler: the count of entries with this one, and each function's address less one.
SchedulerFunctions:
    .dword (SchedulerFunctionsEnd - SchedulerFunctions) / 4
    .dword FIRMWARE_BANK + SchBootInit - 1
    .dword FIRMWARE_BANK + SchStartUp - 1
    .dword FIRMWARE_BANK + SchShutDown - 1
    .dword FIRMWARE_BANK + SchVersion - 1
    .dword FIRMWARE_BANK + SchReset - 1
    .dword FIRMWARE_BANK + SchStatus - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + SchAddTask - 1
    .dword FIRMWARE_BANK + SchFlush - 1

;; The byte after <SchedulerFunctions>.
SchedulerFunctionsEnd:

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
    lda #.bankbyte(SchedulerTasks)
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
    sta Result,s
    plb
    jmp Return4

    ;; There is no room.
    Full:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda #0
    sta Result,s
    plb
    jmp Return4
.endproc

;; SchFlush: empties the queue without running its tasks.
;; Out: A = 0, carry = clear
.proc SchFlush
    phb
    lda #$E0E0
    pha
    plb
    plb
    lda #NO_TASKS
    sta a:LastTask
    plb
    jmp Return0
.endproc

;; Subtracts 1 from the busy word, and at 0 runs the tasks in the queue, first in first out: what
;; <DecrementBusyVector> jumps to. The word doesn't go below 0.
;;
;; It is called far with 16-bit registers. Each task is called far with 16-bit registers, the data bank $E0 and the
;; interrupts off, and returns with an rtl.
;;
;; Two bugs of Apple's: a task that uses the busy word itself starts the queue again inside of itself, and a task that
;; returns with 8-bit index registers has the code run from the middle of an instruction. The later ROMs have
;; `SchedulerRunning` for the first, and set the registers' size for the second.
;; Keeps: A, X, Y
.proc DecrementBusy
    php
    sei
    pha
    phx
    phy
    lda l:BusyWord
    dec a
    bmi Below
    sta l:BusyWord
    beq RunTasks
    ply
    plx
    pla
    plp
    rtl

    ;; It was 0 already, so it stays that.
    Below:
    lda #0
    sta l:BusyWord

    ;; Runs the tasks.
    RunTasks:
    sep #%00110000
    .a8
    .i8
    phb
    lda #.bankbyte(SchedulerTasks)
    pha
    plb

    ;; Calls the first task, with an rtl to its address less one, after the address that it returns to.
    NextTask:
    lda a:LastTask
    bmi Done
    phk
    per TaskReturn - 1
    lda a:SchedulerTasks + 2
    pha
    rep #%00110000
    .a16
    .i16
    lda a:SchedulerTasks
    dec a
    pha
    rtl

    ;; Moves the other tasks down.
    TaskReturn:
    sei
    ldx #0
    rep #%00110000

    ;; Moves two bytes. The last move is of the bytes after the queue.
    Move:
    lda a:SchedulerTasks + TASK_SIZE,x
    sta a:SchedulerTasks,x
    inx
    inx
    cpx #(MAXIMUM_TASKS - 1) * TASK_SIZE
    beq Move
    bcc Move
    sep #%00110000
    .a8
    .i8
    dec a:LastTask
    bpl NextTask

    ;; The queue is empty.
    Done:
    plb
    rep #%00110000
    .a16
    .i16
    ply
    plx
    pla
    plp
    rtl
.endproc

;; Gets the busy word. No code in the ROM calls it.
;; Out: A = the busy word
.proc GetBusy
    lda l:BusyWord
    rtl
.endproc

;; Adds 1 to the busy word: what <IncrementBusyVector> jumps to. It is called far with 16-bit registers.
;; Keeps: A, X, Y
.proc IncrementBusy
    php
    sei
    pha
    lda l:BusyWord
    inc a
    sta l:BusyWord
    pla
    plp
    rtl
.endproc
