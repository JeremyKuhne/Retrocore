; retrocore: style=strict
;; TOS: THE AES'S PROCESSES, THE KEYBOARD AND THE MOUSE
;;
;; The AES's processes, and how the keyboard and the mouse get to them. The routines for interrupts only put a call into
;; <GemMemory::CALLS>. The dispatcher <SwitchProcess> makes these calls, each time that a process gives way, and then
;; goes on with the next process that can run.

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
    .if TOS_VERSION < $104
    move.l a6,[a7]
    addi.l #Frame::NAME_COPY,[a7]
    move.l a5,-[a7]
    addi.l #ProcessRecord::NAME,[a7]
    .else
    pea [Frame::NAME_COPY,a6]
    pea [ProcessRecord::NAME,a5]
    .endif
    move.w #8,-[a7]
    CallGem CopyCountedBytes
    .if TOS_VERSION < $104
    addq.l #6,a7
    move.l a6,[a7]
    addi.l #Frame::NAME_COPY,[a7]
    .else
    adda.w #10,a7
    pea [Frame::NAME_COPY,a6]
    .endif
    move.l [Frame::NAME,a6],-[a7]
    CallGem IsSameText
    .if TOS_VERSION < $104
    addq.l #4,a7
    .else
    addq.l #8,a7
    .endif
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
    .if TOS_VERSION < $104
    move.l [ProcessRecord::CONTEXT,a0],[a7]
    CallGem MarkContext
    .else
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.w #1,[a0]
    .endif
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
    .if TOS_VERSION < $102
    move.w #$20,-[a7]
    move.w #8,-[a7]
    .else
    move.l #8 << 16 | 32,-[a7]
    .endif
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
    .if TOS_VERSION >= $200
    move.w #PROCESS_CAN_RUN,[ProcessRecord::STATE,a5]
    .else
    clr.w [ProcessRecord::STATE,a5]
    .endif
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
    .if TOS_VERSION >= $200
    cmpi.w #GemMessageKind::CLOSE_ACCESSORY,[a3]
    bne TestIfRedraw
    ori.w #PROCESS_MUST_CLOSE,[ProcessRecord::STATE,a5]
    TestIfRedraw:
    .endif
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
    .if TOS_VERSION < $104
    move.l a4,[a7]
    addq.l #8,[a7]
    move.l a3,-[a7]
    addq.l #8,[a7]
    .else
    pea [GemMessage::WORDS,a4]
    pea [GemMessage::WORDS,a3]
    .endif
    CallGem UniteRectangles
    .if TOS_VERSION < $104
    addq.l #4,a7
    .else
    addq.l #8,a7
    .endif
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
