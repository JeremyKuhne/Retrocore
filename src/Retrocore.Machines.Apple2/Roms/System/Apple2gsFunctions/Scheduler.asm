; retrocore: style=strict
;; The addresses of the Super Hi-Res lines, and the Scheduler, tool set $07: it holds the tasks that code such as an
;; interrupt handler must not run at once, since they use code that may be in use, until the busy word is 0 again.

;; The addresses in bank $E1 of the 200 lines of the Super Hi-Res screen, 160 bytes each, for QuickDraw II.
SuperHiResLines:
    .repeat SUPER_HI_RES_LINES, line
    .word .loword(SuperHiResScreen) + line * SUPER_HI_RES_LINE_SIZE
    .endrepeat

; The tool sets' code runs with 16-bit registers.
.a16
.i16

;; Returns from a tool set's function. It moves the two return addresses, the function's and its caller's, up over the
;; parameters, which removes those. No code in the ROM comes in at the first two entries.
;; In: Y = the bytes of the parameters
;; In: S = the two return addresses, three bytes each, then the parameters
;; Out: A = the error, or 0, carry = set for an error
;; Entry:
;;   WithErrorAndDirect = X has the error, and the direct page register is on the stack
;;   WithDirect = there is no error, and the direct page register is on the stack
;;   WithoutError = there is no error
;;   WithError = X has the error
.proc ToolReturn
    WithErrorAndDirect:
    pld
    bra WithError

    WithDirect:
    pld

    WithoutError:
    ldx #0

    WithError:
    phy
    tsc
    clc
    adc 1,s
    tay
    tsc
    phx
    tax
    phb
    pea 0
    plb
    plb

    ; X is the stack pointer with Y pushed, so the return addresses start 3 bytes above it.
    lda a:7,x
    sta a:7,y
    lda a:5,x
    sta a:5,y
    lda a:3,x
    sta a:3,y
    plb
    plx
    tsc
    clc
    adc 1,s
    adc #2
    tcs
    txa
    cmp #1
    rtl
.endproc

;; Returns from a function with four bytes of parameters, without an error.
.proc ReturnParameters4
    ldy #4
    bra ToolReturn::WithoutError
.endproc

;; Returns from a function without parameters, without an error. Functions 7 and 8 do only this.
.proc ReturnNoParameters
    ldy #0
    bra ToolReturn::WithoutError
.endproc

;; The Scheduler's function pointer table: the number of functions and one, then the functions' addresses less one.
SchedulerFunctions:
    .dword (SchedulerFunctionsEnd - SchedulerFunctions) / 4
    .dword FIRMWARE_BANK + SchBootInit - 1
    .dword FIRMWARE_BANK + SchStartUp - 1
    .dword FIRMWARE_BANK + SchStartUp - 1
    .dword FIRMWARE_BANK + SchVersion - 1
    .dword FIRMWARE_BANK + SchBootInit::SchReset - 1
    .dword FIRMWARE_BANK + SchVersion::SchStatus - 1
    .dword FIRMWARE_BANK + ReturnNoParameters - 1
    .dword FIRMWARE_BANK + ReturnNoParameters - 1
    .dword FIRMWARE_BANK + SchAddTask - 1
    .dword FIRMWARE_BANK + SchFlush - 1
SchedulerFunctionsEnd:

;; Makes the busy word 0 and the queue empty, and points the busy word's vectors at the Scheduler (function $0107).
;; It changes only the vectors' addresses: their JMLs are there already.
;; Entry:
;;   SchReset = leaves the vectors as they are (function $0507)
.proc SchBootInit
    clc

    ; A bcs opcode, never taken, that takes the sec as its operand.
    .byte $B0

    SchReset:
    sec
    lda #0
    sta l:BusyWord
    lda #NO_TASKS
    sta l:LastTask
    bcs ReturnNoParameters
    lda #.loword(IncrementBusy)
    sta l:IncrementBusyVector + 1
    lda #.loword(DecrementBusy)
    sta l:DecrementBusyVector + 1
    sep #%00110000
    .a8
    lda #.bankbyte(FIRMWARE_BANK)
    sta l:IncrementBusyVector + 3
    sta l:DecrementBusyVector + 3
    rep #%00110000
    .a16

    ; Falls into SchStartUp.
.endproc

;; Does nothing (function $0207), and neither does the function that shuts the Scheduler down ($0307).
.proc SchStartUp
    bra ReturnNoParameters
.endproc

;; Returns the Scheduler's version (function $0407).
;; Out: S = the version, after the return addresses
;; Entry:
;;   SchStatus = returns that the Scheduler is active, $FFFF (function $0607)
.proc SchVersion
    lda #SCHEDULER_VERSION
    bra Return

    SchStatus:
    lda #$FFFF

    ;; Puts A in the result's place.
    Return:
    sta 7,s
    bra ReturnNoParameters
.endproc

;; Empties the queue without running its tasks (function $0A07).
.proc SchFlush
    lda #NO_TASKS
    sta l:LastTask
    bra ReturnNoParameters
.endproc

;; Puts a task in the queue (function $0907), which has room for four. <DecrementBusy> runs it.
;; In: S = the task's address, four bytes, after the return addresses
;; Out: S = $00FF for a task in the queue, 0 when it is full, after the task's address
.proc SchAddTask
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
    lda 8,s
    sta a:SchedulerTasks,x
    inx
    inx
    lda 10,s
    sta a:SchedulerTasks,x
    lda #$00FF
    bra Return

    ;; There is no room.
    Full:
    rep #%00110000
    lda #0

    ;; Puts A in the result's place.
    Return:
    sta 12,s
    plb
    jmp ReturnParameters4
.endproc

;; Subtracts 1 from the busy word, which does not go below 0, and at 0 runs the tasks in the queue, first in first out:
;; what <DecrementBusyVector> jumps to. A task that uses the busy word itself does not start the queue again.
;;
;; It is called far with 16-bit registers. Each task is called far with 16-bit registers, the data bank $E0 and the
;; interrupts off, and returns with an rtl, with registers of either size.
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
    bra Done

    ;; It was 0 already, so it stays that.
    Below:
    lda #0
    sta l:BusyWord

    ;; Runs the tasks, unless they already run.
    RunTasks:
    sep #%00110000
    .a8
    .i8
    phb
    lda #.bankbyte(SchedulerTasks)
    pha
    plb
    lda a:SchedulerRunning
    bne Return
    lda #1
    sta a:SchedulerRunning

    ;; Calls the first task, with an rtl to its address less one, after the address that it returns to.
    NextTask:
    lda a:LastTask
    bmi Finished
    phk
    per TaskReturn - 1
    lda a:SchedulerTasks + 2
    pha
    rep #%00110000
    .a16
    lda a:SchedulerTasks
    dec a
    pha
    rtl

    ;; Moves the other tasks down. The loop goes on to the byte pair after the queue, which is <LastTask>.
    TaskReturn:
    sep #%00110000
    .a8
    lda #.bankbyte(SchedulerTasks)
    pha
    plb
    sei
    ldx #0
    rep #%00110000
    .a16
    .i16

    ;; Moves two bytes.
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
    Finished:
    stz a:SchedulerRunning

    ;; Gets the registers back.
    Return:
    plb
    rep #%00110000
    .a16
    .i16

    ;; The busy word is not 0 yet.
    Done:
    ply
    plx

    ;; For <IncrementBusy>, which pushes A and P only.
    Registers:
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
    bra DecrementBusy::Registers
.endproc
