; retrocore: style=strict
;; The Miscellaneous Tools' calls for the vectors and the heartbeat, a list of tasks that run at vertical blanking
;; ($967C-$98F9).

;; SetVector: sets one of the vectors in bank $E1, a jump each. ROM 03 does not look whether there is such a vector.
;; Out: A = 0 or the error, carry = set for an error
.proc SetVector
    lda 11,s
    and #$FF
.if ROM_VERSION != 3
    cmp #VECTOR_COUNT
    bcs Failed
.endif
    asl a
    asl a
    tax
.if ROM_VERSION = 3
    php
    sei
    lda 7,s
.else
    lda 6,s
.endif
    and #$FF00
    ora #JML_OPCODE
    sta ToolDispatcher,x
.if ROM_VERSION = 3
    lda 9,s
    sta ToolDispatcher + 2,x
    plp
.else
    lda 8,s
    sta ToolDispatcher + 2,x
.endif
    jmp Return6

    ;; There is no such vector. Nothing comes here in ROM 03.
    Failed:
    ldx #ERROR_BAD_PARAMETER
    jmp Return6::WithError
.endproc

;; GetVector: gives the address in one of the vectors in bank $E1. ROM 03 does not look whether there is such a vector.
;; Out: A = 0 or the error, carry = set for an error
.proc GetVector
    lda 7,s
    and #$FF
.if ROM_VERSION != 3
    cmp #VECTOR_COUNT
    bcs Failed
.endif
    asl a
    asl a
    tax
.if ROM_VERSION = 3
    php
    sei
    lda ToolDispatcher + 1,x
    sta 10,s
.else
    lda ToolDispatcher + 1,x
    sta 9,s
.endif
    lda ToolDispatcher + 3,x
    and #$FF
.if ROM_VERSION = 3
    sta 12,s
    plp
.else
    sta 11,s
.endif
    jmp Return2

    ;; There is no such vector. Nothing comes here in ROM 03.
    Failed:
    ldx #ERROR_BAD_PARAMETER
    jmp Return2::WithError
.endproc

;; SetHeartBeat: adds a task at the end of the heartbeat's list, and has <HeartBeatInterrupt> handle vertical
;; blanking. The call does not turn the interrupt on.
;;
;; A task starts with the address of the next, a count of ticks and <HEARTBEAT_SIGNATURE>, and its code follows.
;; Out: A = 0 or the error, carry = set for an error
.proc SetHeartBeat
    ;; The task.
    Task = $09

    phd
    tsc
    tcd
    php
    sei
    lda #HeartBeatInterrupt
    pha
    xba
    and #$FF00
    ora #JML_OPCODE
    sta VerticalBlankVector
    pla
    and #$FF00
    ora #FIRMWARE_BANK >> 16
    xba
    sta VerticalBlankVector + 2
    phb
    sep #%00100000
    .a8
    lda Task + 2
    pha
    plb
    rep #%00110000
    .a16
    lda Task
    tax
    lda a:HEARTBEAT_SIGNATURE_PLACE,x
    cmp #HEARTBEAT_SIGNATURE
    beq CheckFirst
    ldx #ERROR_NO_SIGNATURE
    brl Failed

    ;; The task has its signature. Is it the list's first?
    CheckFirst:
    lda HeartBeatTasks
    cmp Task
    bne CheckEmpty
    lda HeartBeatTasks + 2
    cmp Task + 2
    bne CheckEmpty
    ldx #ERROR_TASK_IN_LIST
    bra Failed

    ;; Is the list empty?
    CheckEmpty:
    lda HeartBeatTasks
    ora HeartBeatTasks + 2
    bne LookThrough
    lda Task
    sta HeartBeatTasks
    lda Task + 2
    sta HeartBeatTasks + 2
    sep #%00100000
    .a8
    lda HeartBeatTasks + 2
    pha
    plb
    rep #%00100000
    .a16
    lda HeartBeatTasks
    tax

    ;; Ends the list with this task.
    EndList:
    lda #0
    sta a:0,x
    sta a:2,x
    plb
    plp
    jmp Return4::PullPage

    ;; Goes through the list to its end.
    LookThrough:
    sep #%00100000
    .a8
    lda HeartBeatTasks + 2
    pha
    plb
    rep #%00100000
    .a16
    lda HeartBeatTasks
    tax

    ;; X and B have a task of the list.
    NextTask:
    lda a:HEARTBEAT_SIGNATURE_PLACE,x
    cmp #HEARTBEAT_SIGNATURE
    beq CheckNext

    ; A bug of Apple's: the error should be <ERROR_LIST_DAMAGED>.
    ldx #ERROR_LIST_DAMAGED_WITHOUT_SET
    bra Failed

    ;; Is the task the next in the list?
    CheckNext:
    lda a:0,x
    cmp Task
    bne CheckEnd
    lda a:2,x
    cmp Task + 2
    bne CheckEnd
    ldx #ERROR_TASK_IN_LIST

    ;; Ends with the error in X.
    Failed:
    plb
    plp
    jmp Return4::PullPageWithError

    ;; Goes to the next task, if there is one.
    CheckEnd:
    lda a:0,x
    ora a:2,x
    beq AddLast
    sep #%00100000
    .a8
    lda a:2,x
    pha
    rep #%00100000
    .a16
    lda a:0,x
    tax
    plb
    bra NextTask

    ;; The task is the last one's next.
    AddLast:
    lda Task + 2
    sta a:2,x
    lda Task
    sta a:0,x
    tax
    sep #%00100000
    .a8
    lda Task + 2
    pha
    plb
    rep #%00100000
    .a16
    bra EndList
.endproc

;; DelHeartBeat: takes a task out of the heartbeat's list.
;; Out: A = 0 or the error, carry = set for an error
.proc DelHeartBeat
    ;; The task, and later the one after it.
    Task = $09

    phd
    tsc
    tcd
    php
    sei
    phb
    sep #%00100000
    .a8
    lda #BANK_E1 >> 16
    pha
    plb
    rep #%00100000
    .a16
    ldx #HeartBeatTasks & $FFFF
    lda a:0,x
    ora a:2,x
    beq NotFound1
    rep #%00100000
    lda a:0,x
    cmp Task
    bne NextTask
    sep #%00100000
    .a8
    lda a:2,x
    cmp Task + 2
    bne NextTask

    ; The first task goes, so its next is the first.
    phb
    phx
    pha
    rep #%00100000
    .a16
    lda a:0,x
    tax
    plb
    lda a:2,x
    tay
    lda a:0,x
    plx
    plb
    sta a:0,x
    tya
    sta a:2,x
    bra Finish

    ;; The list is empty.
    NotFound1:
    bra NotFound

    ;; Goes to the next task.
    NextTask:
    .a8
    sep #%00100000
    lda a:2,x
    pha
    rep #%00100000
    .a16
    lda a:0,x
    tax
    plb

    ;; X and B have a task of the list.
    CheckTask:
    lda a:HEARTBEAT_SIGNATURE_PLACE,x
    cmp #HEARTBEAT_SIGNATURE
    beq CheckNext
    ldx #ERROR_LIST_DAMAGED
    plb
    plp
    jmp Return4::PullPageWithError

    ;; Is the task the next in the list?
    CheckNext:
    lda a:0,x
    ora a:2,x
    beq NotFound
    lda a:0,x
    cmp Task
    bne Advance
    lda a:2,x
    cmp Task + 2
    bne Advance

    ; The one before it takes over its next.
    phb
    phx
    sep #%00100000
    .a8
    lda a:2,x
    pha
    rep #%00100000
    .a16
    lda a:0,x
    tax
    plb
    lda a:0,x
    sta Task
    lda a:2,x
    sta Task + 2
    plx
    plb
    lda Task
    sta a:0,x
    lda Task + 2
    sta a:2,x

    ;; Ends with no error.
    Finish:
.if ROM_VERSION = 3
    jsr StopBlanking
.endif
    plb
    plp
    jmp Return4::PullPage

    ;; Goes to the task that this one has.
    Advance:
    sep #%00100000
    .a8
    lda a:2,x
    pha
    rep #%00100000
    .a16
    lda a:0,x
    tax
    plb
    bra CheckTask

    ;; The task is not in the list.
    NotFound:
    plb
    plp
    ldx #ERROR_TASK_NOT_IN_LIST
    jmp Return4::PullPageWithError
.endproc

;; ClrHeartBeat: takes all tasks out of the heartbeat's list.
;; Out: A = 0, carry = clear
.proc ClrHeartBeat
    lda #0
    sta HeartBeatTasks
    sta HeartBeatTasks + 2
.if ROM_VERSION = 3
    jsr StopBlanking
.endif
    jmp Return0
.endproc

.if ROM_VERSION = 3
;; Turns the interrupt of vertical blanking off, when the heartbeat's list is empty, <HeartBeatInterrupt> is still the
;; interrupt's handler, and the mouse's mode doesn't ask for it.
.proc StopBlanking
    lda HeartBeatTasks
    ora HeartBeatTasks + 2
    bne Finish
    lda VerticalBlankVector + 1
    cmp #HeartBeatInterrupt & $FFFF
    bne Finish
    lda VerticalBlankVector + 2
    cmp #(FIRMWARE_BANK + HeartBeatInterrupt) >> 8
    bne Finish
    pha
    pha
    pha
    ldx #TOOL_READ_MOUSE
    jsl ToolDispatcher
    pla
    plx
    plx
    bcs TurnOff
    and #MOUSE_MODE_VERTICAL_BLANK
    bne Finish

    ;; Turns it off.
    TurnOff:
    pea SOURCE_VERTICAL_BLANK_OFF
    ldx #TOOL_INT_SOURCE
    jsl ToolDispatcher

    ;; Returns.
    Finish:
    rts
.endproc
.endif

;; Handles vertical blanking for the heartbeat: counts a tick, and takes 1 off the count of each task whose count is
;; not 0 yet. A task whose count gets to 0 runs, and sets its count again if it wants to go on.
;; Out: carry = clear
.proc HeartBeatInterrupt
    .a8
    .i8
.if ROM_VERSION = 3
    ; Clears the interrupt first.
    sta l:MegaInterruptsOff
.endif
    rep #%00110000
    .a16
    .i16
    lda TickCounter
    inc a
    sta TickCounter
    bne RunTasks
    lda TickCounter + 2
    inc a
    sta TickCounter + 2

    ;; Goes to the list's first task.
    RunTasks:
    rep #%00110000
    lda HeartBeatTasks
    tax
    ora HeartBeatTasks + 2
    beq Finish
    phb
    sep #%00100000
    .a8
    lda HeartBeatTasks + 2
    pha
    plb
    rep #%00100000

    ;; X and B have a task of the list.
    NextTask:
    .a16
.if ROM_VERSION = 3
    ; A MIDI program polls while the tasks run.
    phx
    jsl MidiPollVector
    plx
.endif
    lda a:HEARTBEAT_SIGNATURE_PLACE,x
    cmp #HEARTBEAT_SIGNATURE
    beq CountDown
    pea ERROR_LIST_DAMAGED_AT_TICK

    ; The firmware's own message.
    pea 0
    pea 0
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher

    ;; Counts the task's ticks down.
    CountDown:
    lda a:HEARTBEAT_COUNT,x
    beq GoOn
    dec a:HEARTBEAT_COUNT,x
    bne GoOn
    phb
    phx

    ; The rtl goes to the task's code, with 8-bit registers, and the task's own comes back.
    phk
    pea Back - 1
    phb
    clc
    txa
    adc #HEARTBEAT_CODE - 1
    pha
    sep #%00110000
    .a8
    .i8
    rtl

    ;; The task comes back here.
    Back:
    clc
    xce
    rep #%00110000
    .a16
    .i16
    plx
    plb

    ;; Goes to the next task.
    GoOn:
    lda a:0,x
    ora a:2,x
    beq LeaveList
    sep #%00100000
    .a8
    lda a:2,x
    pha
    rep #%00100000
    .a16
    lda a:0,x
    tax
    plb
    bra NextTask

    ;; The list has ended.
    LeaveList:
.if ROM_VERSION = 3
    jsl MidiPollVector
    plb

    ;; Ends. The interrupt is cleared already.
    Finish:
    sep #%00110000
    .a8
    .i8
.else
    plb

    ;; Clears the interrupt.
    Finish:
    sep #%00110000
    .a8
    .i8
    sta l:MegaInterruptsOff
.endif
    clc
    rtl
.endproc
.a16
.i16
