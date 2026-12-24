; retrocore: style=strict
;; TOS: THE AES'S FUNCTIONS FOR PROGRAMS
;;
;; The functions for messages between programs, and for the recording of what the user does (`appl_`). Tos.asm describes
;; the system as a whole.

.if TOS_VERSION < $104
;; Does a call of the AES's trap on the process's own stack: a function of the AES, or only a turn for the other
;; processes. <AesTrap> jumps here with a call, but it doesn't return: <EndTrapCall> goes back to the program.
;; In: a7 = the stack, with the return address, the number of D0, a word, the word 0 and the address of the
;;   block with the arrays' addresses
.proc RunTrapCall
    .enum Frame
        NUMBER = 8
        BLOCK = $C
    .endenum
    link a6,#-4
    cmpi.w #AES_CALL,[Frame::NUMBER,a6]
    bne LetOthersGo
    move.l [Frame::BLOCK,a6],[a7]
    CallGem HandleGemCall
    LetOthersGo:
    CallGem GiveWay
    clr.w [a7]
    CallGem EndTrapCall
    ReturnGem 0
.endproc
.endif

;; Reads from a process's queue or writes to it, and waits until that is possible.
;; In: a7 = the stack, with the return address, <EventKind::READ> or <EventKind::WRITE>, a word, and a <QueueRequest> in
;;   its full size
;; Uses: d0-d2, a0-a2
.proc PassMessage
    .enum Frame
        KIND = 8
        REQUEST = $A
    .endenum
    link a6,#-4
    .if TOS_VERSION < $104
    move.l a6,[a7]
    addi.l #Frame::REQUEST,[a7]
    .else
    pea [Frame::REQUEST,a6]
    .endif
    move.w [Frame::KIND,a6],-[a7]
    CallGem AwaitOne
    .if TOS_VERSION < $104
    addq.l #2,a7
    .else
    addq.l #6,a7
    .endif
    ReturnGem 0
.endproc

;; Finds a process by its name.
;; In: a7 = the stack, with the return address and the address of the name, 8 characters and an end
;; Out: d0 = its number, or -1 when there is none, a word
;; Uses: d1-d2, a0-a2
.proc FindProgramNumber
    .enum Frame
        LOCALS = -$A
        NAME_COPY = -$A
        NAME = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.l [Frame::NAME,a6],[a7]
    .if TOS_VERSION < $104
    move.l a6,-[a7]
    addi.l #Frame::NAME_COPY,[a7]
    .else
    pea [Frame::NAME_COPY,a6]
    .endif
    CallGem CopyText
    addq.l #4,a7
    clr.w [a7]
    .if TOS_VERSION < $104
    move.l a6,-[a7]
    addi.l #Frame::NAME_COPY,[a7]
    .else
    pea [Frame::NAME_COPY,a6]
    .endif
    CallGem FindProcess
    addq.l #4,a7
    movea.l d0,a5
    move.l a5,d0
    beq AnswerNone
    move.w [ProcessRecord::ID,a5],d0
    bra Return
    AnswerNone:
    moveq #-1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

.if TOS_VERSION < $102

;; Plays events that <RecordEvents> has recorded: has the calls made that the interrupts would have asked for.
;;
;; What <RecordEvents> of TOS 1.00 has recorded still has the routines' addresses, so the calls are made as they are,
;; also those for the time, without waiting. Only events with the numbers 0 to 3 are converted, and their times are in
;; milliseconds.
;; In: a7 = the stack, with the return address, the events' address, their number, a word, and the speed, a word, with
;;   100 for that of the recording
;; Uses: d0-d2, a0-a2
.proc PlayEvents
    .enum Frame
        LOCALS = -$C
        EVENT_ADDRESS = -$C
        EVENT = -8
        ARGUMENT = -4
        EVENTS = 8
        COUNT = $C
        SPEED = $E
    .endenum
    ; D7: the address of the next event. D6: its number.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::EVENTS,a6],d7
    lea [Frame::EVENT,a6],a0
    move.l a0,[Frame::EVENT_ADDRESS,a6]
    clr.w d6
    bra.w TestNext
    PlayNext:
    move.w #8,[a7]
    move.l d7,-[a7]
    move.l [Frame::EVENT_ADDRESS,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.l #8,d7
    move.l [Frame::EVENT,a6],d0
    bra ChooseKind
    PlayTime:
    move.w [Frame::SPEED,a6],d0
    ext.l d0
    move.l d0,-[a7]
    move.l #$64,-[a7]
    move.l [Frame::ARGUMENT,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[a7]
    CallGem WaitForTime
    clr.l [Frame::EVENT,a6]
    bra MakeCall
    MoveMouse:
    move.l #HandleMouse,[Frame::EVENT,a6]
    bra MakeCall
    PlayButton:
    move.l #HandleButtons,[Frame::EVENT,a6]
    bra MakeCall
    PlayKey:
    move.l #HandleTypedKey,[Frame::EVENT,a6]
    bra MakeCall
    ChooseKind:
    tst.w d0
    beq PlayTime
    cmp.w #1,d0
    beq PlayButton
    cmp.w #2,d0
    beq MoveMouse
    cmp.w #3,d0
    beq PlayKey
    MakeCall:
    tst.l [Frame::EVENT,a6]
    beq LetOthers
    move.l [Frame::ARGUMENT,a6],[a7]
    move.l [Frame::EVENT,a6],-[a7]
    CallGem AddPendingCall
    addq.l #4,a7
    LetOthers:
    CallGem GiveWay
    addq.w #1,d6
    TestNext:
    cmp.w [Frame::COUNT,a6],d6
    blt.w PlayNext
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

.else

;; Plays events that <RecordEvents> has recorded: has the calls made that the interrupts would have asked for.
;;
;; A recorded time counts the timer's interrupts, but it is taken for milliseconds here, so that all times get too
;; short. None is shorter than an interrupt.
;; In: a7 = the stack, with the return address, the events' address, their number, a word, and the speed, a word, with
;;   100 for that of the recording
;; Uses: d0-d2, a0-a2
.proc PlayEvents
    .enum Frame
        LOCALS = -$C
        EVENT_ADDRESS = -$C
        EVENT = -8
        ARGUMENT = -4
        EVENTS = 8
        COUNT = $C
        SPEED = $E
    .endenum
    ; D7: the address of the next event. D6: its number.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::EVENTS,a6],d7
    lea [Frame::EVENT,a6],a0
    move.l a0,[Frame::EVENT_ADDRESS,a6]
    CallGem GiveWay
    clr.w [PlaysEvents]
    move.w [GemMouseX],[PlayStartX]
    move.w [GemMouseY],[PlayStartY]
    clr.w d6
    bra.w TestNext
    PlayNext:
    move.w #8,[a7]
    move.l d7,-[a7]
    move.l [Frame::EVENT_ADDRESS,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.l #8,d7
    move.l [Frame::EVENT,a6],d0
    bra.w ChooseKind
    PlayTime:
    move.w [Frame::SPEED,a6],d0
    ext.l d0
    move.l d0,-[a7]
    move.l #$64,-[a7]
    move.l [Frame::ARGUMENT,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[a7]
    CallGem WaitForTime
    clr.l [Frame::EVENT,a6]
    bra.w MakeCall

    ; At the first movement the VDI's routines for the mouse are switched off, so that the real one does nothing.
    PlayMove:
    tst.w [PlaysEvents]
    bne MoveMouse
    clr.w [a7]
    move.l #IgnorePointer,-[a7]
    CallGem SetFirstVdiAddress
    addq.l #4,a7
    .if TOS_VERSION < $104
    clr.l -[a7]
    .else
    clr.l [a7]
    .endif
    move.w #VDI_POINTER_ROUTINE,-[a7]
    CallGem CallVdi, CallVdi2
    .if TOS_VERSION < $104
    addq.l #6,a7
    .else
    addq.l #2,a7
    .endif
    move.l #PointerRoutine,[a7]
    CallGem GetSecondVdiAddress
    clr.w [a7]
    move.l #IgnorePointer,-[a7]
    CallGem SetFirstVdiAddress
    addq.l #4,a7
    .if TOS_VERSION < $104
    clr.l -[a7]
    .else
    clr.l [a7]
    .endif
    move.w #VDI_MOVE_ROUTINE,-[a7]
    CallGem CallVdi, CallVdi2
    .if TOS_VERSION < $104
    addq.l #6,a7
    .else
    addq.l #2,a7
    .endif
    move.l #OldMoveRoutine,[a7]
    CallGem GetSecondVdiAddress
    MoveMouse:
    move.l #HandleMouse,[Frame::EVENT,a6]
    move.w #1,[PlaysEvents]
    bra MakeCall
    PlayButton:
    move.l #HandleButtons,[Frame::EVENT,a6]
    bra MakeCall
    PlayKey:
    move.l #HandleTypedKey,[Frame::EVENT,a6]
    bra MakeCall
    ChooseKind:
    tst.w d0
    beq.w PlayTime
    cmp.w #1,d0
    beq PlayButton
    cmp.w #2,d0
    BranchOver beq, PlayMove
    cmp.w #3,d0
    beq PlayKey
    MakeCall:
    tst.l [Frame::EVENT,a6]
    beq LetOthers
    move.l [Frame::ARGUMENT,a6],[a7]
    move.l [Frame::EVENT,a6],-[a7]
    CallGem AddPendingCall
    addq.l #4,a7
    LetOthers:
    CallGem GiveWay
    addq.w #1,d6
    TestNext:
    cmp.w [Frame::COUNT,a6],d6
    blt.w PlayNext
    tst.w [PlaysEvents]
    beq Return
    move.l [PointerRoutine],[a7]
    CallGem SetFirstVdiAddress
    .if TOS_VERSION < $104
    clr.l -[a7]
    .else
    clr.l [a7]
    .endif
    move.w #VDI_POINTER_ROUTINE,-[a7]
    CallGem CallVdi, CallVdi2
    .if TOS_VERSION < $104
    addq.l #6,a7
    .else
    addq.l #2,a7
    .endif
    clr.w [a7]
    move.l [OldMoveRoutine],-[a7]
    CallGem SetFirstVdiAddress
    addq.l #4,a7
    .if TOS_VERSION < $104
    clr.l -[a7]
    .else
    clr.l [a7]
    .endif
    move.w #VDI_MOVE_ROUTINE,-[a7]
    CallGem CallVdi, CallVdi2
    .if TOS_VERSION < $104
    addq.l #6,a7
    .else
    addq.l #2,a7
    .endif
    clr.w [PlaysEvents]
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

.endif

.if TOS_VERSION < $102

;; Records what the user does, until the room is used up. Control and `\` are meant to end it too, but in TOS 1.00 they
;; don't. The recorded calls (<PendingCall>) are then meant to get a number for their routine: 0 for a time, in
;; milliseconds, 1 for the mouse's buttons, 2 for its movements, and 3 for a key. A fault: only the address's high word
;; is looked at, in the wrong half, so none matches and the events stay as they were.
;; In: a7 = the stack, with the return address, the address for the events, and how many fit there, a word
;; Out: d0 = how many there are
;; Uses: d1-d2, a0-a2
.proc RecordEvents
    .enum Frame
        ROUTINE = -4
        EVENTS = 8
        ROOM = $C
    .endenum
    ; D7: the address of the events. D6: their count.
    link a6,#0
    movem.l d3-d7,-[a7]
    move.l [Frame::EVENTS,a6],d7
    move.w [Frame::ROOM,a6],d6
    CallGem LockInterrupts
    move.w #1,[IsRecording]
    move.w d6,[RecordRoom]
    move.l d7,[RecordAddress]
    CallGem UnlockInterrupts
    bra TestEnd

    ; It looks every 100 milliseconds.
    WaitMore:
    move.l #$64,[a7]
    CallGem WaitForTime
    TestEnd:
    tst.w [IsRecording]
    bne WaitMore
    CallGem LockInterrupts
    clr.w [IsRecording]
    clr.w [RecordRoom]
    move.l [RecordAddress],d0
    sub.l d7,d0
    move.w d0,d6
    ext.l d6
    divs #8,d6
    clr.l [RecordAddress]
    CallGem UnlockInterrupts
    clr.w d5
    bra TestNext
    ConvertNext:
    movea.l d7,a0
    move.w [a0],d4
    move.w d4,d0
    clr.w d0
    cmp.l #HandleTicks,d0
    bne TestMove
    clr.w d4
    move.w [TickLength],d0
    ext.l d0
    move.l d0,-[a7]
    movea.l #4,a0
    move.l [0,a0,d7.l],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    movea.l d7,a0
    addq.l #4,a0
    move.l [a7]+,[a0]
    TestMove:
    move.w d4,d0
    clr.w d0
    cmp.l #HandleMouse,d0
    bne TestKey
    moveq #2,d4
    TestKey:
    move.w d4,d0
    clr.w d0
    cmp.l #HandleTypedKey,d0
    bne TestButton
    moveq #3,d4
    TestButton:
    move.w d4,d0
    clr.w d0
    cmp.l #HandleButtons,d0
    bne KeepKind
    moveq #1,d4
    KeepKind:
    movea.l d7,a0
    move.w d4,[a0]
    addq.l #8,d7
    addq.w #1,d5
    TestNext:
    cmp.w d6,d5
    blt ConvertNext
    move.w d6,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.else

;; Records what the user does, until the room is used up or Control and `\` are pressed. The recorded calls
;; (<PendingCall>) then get a number for their routine: 0 for a time, 1 for the mouse's buttons, 2 for its movements,
;; and 3 for a key.
;; In: a7 = the stack, with the return address, the address for the events, and how many fit there, a word
;; Out: d0 = how many there are
;; Uses: d1-d2, a0-a2
.proc RecordEvents
    .enum Frame
        LOCALS = -4
        ROUTINE = -4
        EVENTS = 8
        ROOM = $C
    .endenum
    ; D7: the address of the events. D6: their count.
    link a6,#Frame::LOCALS
    movem.l d3-d7,-[a7]
    move.l [Frame::EVENTS,a6],d7
    move.w [Frame::ROOM,a6],d6
    CallGem LockInterrupts
    move.w #1,[IsRecording]
    move.w d6,[RecordRoom]
    move.l d7,[RecordAddress]
    CallGem UnlockInterrupts
    bra TestEnd

    ; It looks every 100 milliseconds.
    WaitMore:
    move.l #$64,[a7]
    CallGem WaitForTime
    TestEnd:
    tst.w [IsRecording]
    bne WaitMore
    CallGem LockInterrupts
    clr.w [IsRecording]
    .if TOS_VERSION >= $200
    sub.w [RecordRoom],d6
    clr.w [RecordRoom]
    .else
    clr.w [RecordRoom]
    move.l [RecordAddress],d0
    sub.l d7,d0
    move.w d0,d6
    ext.l d6
    divs #8,d6
    .endif
    clr.l [RecordAddress]
    CallGem UnlockInterrupts
    clr.w d5
    bra TestNext

    ; Any other routine would count as a time.
    ConvertNext:
    clr.l d4
    movea.l d7,a0
    move.l [a0],[Frame::ROUTINE,a6]
    move.l [Frame::ROUTINE,a6],d0
    cmp.l #HandleTicks,d0
    bne TestMove
    clr.l d4
    TestMove:
    move.l [Frame::ROUTINE,a6],d0
    cmp.l #HandleMouse,d0
    bne TestKey
    moveq #2,d4
    TestKey:
    move.l [Frame::ROUTINE,a6],d0
    cmp.l #HandleTypedKey,d0
    bne TestButton
    moveq #3,d4
    TestButton:
    move.l [Frame::ROUTINE,a6],d0
    cmp.l #HandleButtons,d0
    bne KeepKind
    moveq #1,d4
    KeepKind:
    movea.l d7,a0
    move.l d4,[a0]
    addq.l #8,d7
    addq.w #1,d5
    TestNext:
    cmp.w d6,d5
    blt ConvertNext
    move.w d6,d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.endif
