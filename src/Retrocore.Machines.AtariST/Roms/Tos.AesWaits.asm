; retrocore: style=strict
;; TOS: THE AES'S FUNCTIONS THAT WAIT
;;
;; The functions that wait for events (`evnt_`). Tos.AesEvents.asm has what they use.

;; Tells about the mouse: its place, which is the one at the last change of the buttons when that hasn't been told yet,
;; the buttons of the event, or in TOS 1.00 those of now, where <AnsweredButtons> is the same word as <GemButtons>, and
;; the keys Shift, Control and Alternate.
;; In: a7 = the stack, with the return address and the address for these four words
;; Uses: d0-d2, a0-a2
.proc TellMouse
    .enum Frame
        ANSWERS = 8
    .endenum
    link a6,#-4
    tst.w [ButtonChanges]
    beq TellPlaceNow
    movea.l [Frame::ANSWERS,a6],a0
    move.w [MouseXBefore],[a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [MouseYBefore],[2,a0]
    bra TellButtonsToo
    TellPlaceNow:
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemMouseX],[a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemMouseY],[2,a0]
    TellButtonsToo:
    movea.l [Frame::ANSWERS,a6],a0
    move.w [AnsweredButtons],[4,a0]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [ShiftKeysNow],[6,a0]
    clr.w [ButtonChanges]
    ReturnGem 0
.endproc

;; Waits for one event.
;; In: a7 = the stack, with the return address, the <EventKind>, a word, and its argument, a long
;; Out: d0 = the event's answer
;; Uses: d1-d2, a0-a2
.proc AwaitOne
    .enum Frame
        LOCALS = -6
        EVENT = -2
        KIND = 8
        ARGUMENT = $A
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::ARGUMENT,a6],[a7]
    move.w [Frame::KIND,a6],-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::EVENT,a6]
    move.w d0,[a7]
    CallGem AwaitEvents
    move.w [Frame::EVENT,a6],[a7]
    CallGem TakeEvent
    ReturnGem 0
.endproc

;; Waits for a key: the AES's `evnt_keybd`.
;; Out: d0 = the key, a word
;; Uses: d1-d2, a0-a2
.proc WaitForKey
    link a6,#-4
    clr.l [a7]
    move.w #EventKind::KEY,-[a7]
    CallNearest AwaitOne
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Waits for the mouse's buttons: the AES's `evnt_button`.
;; In: a7 = the stack, with the return address, the number of the clicks, with $100 more to wait until the buttons
;;   aren't as told, the buttons that count, and their state, three words, and the address for what <TellMouse> tells
;; Out: d0 = the number of the clicks
;; Uses: d1-d2, a0-a2
.proc WaitForButton
    .enum Frame
        LOCALS = -$A
        WANTED = -6
        ANSWER = -2
        CLICKS = 8
        MASK = $A
        STATE = $C
        ANSWERS = $E
    .endenum
    link a6,#Frame::LOCALS
    clr.l d0
    move.w [Frame::CLICKS,a6],d0
    moveq #$10,d1
    asl.l d1,d0
    move.w [Frame::MASK,a6],d1
    lsl.w #8,d1
    or.w [Frame::STATE,a6],d1
    swap d1
    clr.w d1
    swap d1
    or.l d1,d0
    move.l d0,[Frame::WANTED,a6]
    move.l [Frame::WANTED,a6],[a7]
    move.w #EventKind::BUTTON,-[a7]
    CallNearest AwaitOne
    addq.l #2,a7
    move.w d0,[Frame::ANSWER,a6]
    move.l [Frame::ANSWERS,a6],[a7]
    CallNear TellMouse
    move.w [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Waits until the mouse enters or leaves a rectangle: the AES's `evnt_mouse`.
;; In: a7 = the stack, with the return address, the address of the word and the rectangle for <EventKind::PLACE>, and
;;   the address for what <TellMouse> tells, whose buttons are those of now
;; Out: d0 = 0 when it was so at once, and otherwise the height of the rectangle, which <EventBlock::ANSWER> has kept, a
;;   word
;; Uses: d1-d2, a0-a2
.proc WaitForPlace
    .enum Frame
        LOCALS = -6
        ANSWER = -2
        PLACE = 8
        ANSWERS = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PLACE,a6],[a7]
    move.w #EventKind::PLACE,-[a7]
    CallNear AwaitOne
    addq.l #2,a7
    move.w d0,[Frame::ANSWER,a6]
    move.l [Frame::ANSWERS,a6],[a7]
    CallNear TellMouse
    .if TOS_VERSION >= $102
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemButtons],[4,a0]
    .endif
    move.w [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Waits for a message of 16 bytes: the AES's `evnt_mesag`.
;; In: a7 = the stack, with the return address and the address for it
;; Uses: d0-d2, a0-a2
.proc WaitForMessage
    .enum Frame
        MESSAGE = 8
    .endenum
    link a6,#-4
    .if TOS_VERSION >= $206
    move.l [Frame::MESSAGE,a6],[a7]
    CallGem TakeStep
    tst.w d0
    bne HasStep
    .else
    .if TOS_VERSION >= $102
    clr.w [StepIsSent]
    .endif
    .endif
    move.l [Frame::MESSAGE,a6],[a7]
    move.w #16,-[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w #EventKind::READ,-[a7]
    CallGem PassMessage
    addq.l #6,a7
    .if TOS_VERSION >= $206
    bra Return
    HasStep:
    moveq #1,d0
    Return:
    .endif
    ReturnGem 0
.endproc

;; Waits: the AES's `evnt_timer`.
;; In: a7 = the stack, with the return address and the time in milliseconds, a long
;; Uses: d0-d2, a0-a2
.proc WaitForTime
    .enum Frame
        TIME = 8
    .endenum
    link a6,#-4
    move.w [TickLength],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Frame::TIME,a6],-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[a7]
    move.w #EventKind::TIME,-[a7]
    CallNear AwaitOne
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Whether the mouse belongs to the process that runs, and is where the process waits for it.
;; In: a7 = the stack, with the return address and the address of the word and the rectangle for <EventKind::PLACE>
;; Out: d0 = 1 or 0
;; Uses: d1-d2, a0-a2
.proc TestPlace
    .enum Frame
        PLACE = 8
    .endenum
    ; A5: the place.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::PLACE,a6],a5
    move.l [CurrentProcess],d0
    cmp.l [MouseOwner],d0
    bne AnswerNo
    .if TOS_VERSION < $104
    move.l a5,[a7]
    addq.l #2,[a7]
    .else
    pea [2,a5]
    .endif
    move.w [GemMouseY],-[a7]
    move.w [GemMouseX],-[a7]
    CallGem IsInRectangle
    .if TOS_VERSION < $104
    addq.l #4,a7
    .else
    addq.l #8,a7
    .endif
    cmp.w [a5],d0
    beq AnswerNo
    moveq #1,d0
    bra Return
    bra Return
    AnswerNo:
    clr.w d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Waits until one of several events happens: the AES's `evnt_multi`.
;;
;; What is so already is told at once, for all events together. Only when nothing is, it waits, and then the first that
;; happens ends that. A message has come when the queue has any bytes, and a time of 0 has always passed.
;; In: a7 = the stack, with the return address, the events, <GemEvent>, a word, the addresses of the words and
;;   rectangles for <GemEvent::PLACE_1> and <GemEvent::PLACE_2>, the time in milliseconds, a long, what <MatchButtons>
;;   takes, a long, the address for the message, and the address for the answers: what <TellMouse> tells, the key, and
;;   the number of the clicks, six words
;; Out: d0 = the events that have happened, a word
;; Uses: d1-d2, a0-a2
.proc WaitForEvents
    .enum Frame
        LOCALS = -$16
        TIMER_EVENT = -$16
        MESSAGE_EVENT = -$14
        PLACE_2_EVENT = -$12
        PLACE_1_EVENT = -$10
        BUTTON_EVENT = -$E
        KEY_EVENT = -$C
        STARTED = -$A
        REQUEST_PROCESS = -8
        REQUEST_BYTES = -6
        REQUEST_ADDRESS = -4
        EVENTS = 8
        PLACE_1 = $A
        PLACE_2 = $E
        TIME = $12
        BUTTONS = $16
        MESSAGE = $1A
        ANSWERS = $1E
    .endenum
    ; D7: the events that are asked for. D5: those that have happened. D6: the bits of the <EventBlock> records that
    ; have happened.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a4-a5,-[a7]
    move.w [Frame::EVENTS,a6],d7
    movea.l [Frame::PLACE_1,a6],a5
    clr.w d0
    move.w d0,[Frame::TIMER_EVENT,a6]
    move.w d0,[Frame::MESSAGE_EVENT,a6]
    move.w d0,[Frame::PLACE_2_EVENT,a6]
    move.w d0,[Frame::PLACE_1_EVENT,a6]
    move.w d0,[Frame::BUTTON_EVENT,a6]
    move.w d0,[Frame::KEY_EVENT,a6]
    move.w d0,[Frame::STARTED,a6]
    move.w d0,d5
    .if TOS_VERSION < $102
    jsr [ReadKeyboard]
    .else
    CallGem ReadKeyboard
    .endif
    CallGem RunPendingCalls
    btst #0,d7
    beq TestButton
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::INPUT,a0],a4
    adda.l #ProcessInput::KEYS,a4
    tst.w [ProcessInput::KEY_COUNT - ProcessInput::KEYS,a4]
    beq TestButton
    move.l a4,[a7]
    CallGem TakeTypedKey
    move.w d0,-[a7]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [a7]+,[8,a0]
    or.w #1,d5

    ; With two changes of the buttons or more since the last answer, the state before the last one counts first.
    TestButton:
    btst #1,d7
    BranchOver beq, TestPlace1
    move.l [CurrentProcess],d0
    cmp.l [MouseOwner],d0
    .if TOS_VERSION >= $206
    bne.w TestPlace1
    .else
    bne TestPlace1
    .endif
    cmpi.w #1,[ButtonChanges]
    ble TestButtonsNow
    move.l [Frame::BUTTONS,a6],[a7]
    move.w [ButtonsBefore],-[a7]
    CallGem MatchButtons
    addq.l #2,a7
    tst.w d0
    beq TestButtonsNow
    .if TOS_VERSION >= $102
    move.w [ButtonsBefore],[AnsweredButtons]
    .endif
    or.w #2,d5
    movea.l [Frame::ANSWERS,a6],a0
    move.w [ClicksBefore],[$A,a0]
    bra TestOwner
    TestButtonsNow:
    move.l [Frame::BUTTONS,a6],[a7]
    move.w [GemButtons],-[a7]
    CallGem MatchButtons
    addq.l #2,a7
    tst.w d0
    beq TestOwner
    .if TOS_VERSION >= $102
    move.w [GemButtons],[AnsweredButtons]
    .endif
    or.w #2,d5
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemClicks],[$A,a0]
    TestOwner:
    .if TOS_VERSION >= $206
    move.w [AnsweredButtons],[a7]
    CallGem FindMouseOwner
    cmp.l [CurrentProcess],d0
    beq TestPlace1
    and.w #~2 & $FFFF,d5
    .endif
    TestPlace1:
    btst #2,d7
    beq TestPlace2
    move.l a5,[a7]
    CallNear TestPlace
    tst.w d0
    beq TestPlace2
    or.w #4,d5
    TestPlace2:
    btst #3,d7
    beq TestTime
    move.l [Frame::PLACE_2,a6],[a7]
    CallNear TestPlace
    tst.w d0
    beq TestTime
    or.w #8,d5
    TestTime:
    btst #5,d7
    beq TestMessage
    tst.w [Frame::STARTED,a6]
    bne TestMessage
    tst.l [Frame::TIME,a6]
    bne TestMessage
    or.w #$20,d5
    TestMessage:
    btst #4,d7
    beq StartKey
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::QUEUE_BYTES,a0]
    .if TOS_VERSION >= $206
    ble TestStep
    .else
    ble StartKey
    .endif
    move.l [Frame::MESSAGE,a6],[a7]
    CallNear WaitForMessage
    .if TOS_VERSION >= $206
    or.w #$10,d5
    bra StartKey
    TestStep:
    move.l [Frame::MESSAGE,a6],[a7]
    CallGem TakeStep
    tst.w d0
    beq StartKey
    .endif
    or.w #$10,d5

    ; Nothing has happened yet, so the events are started.
    StartKey:
    tst.w d5
    bne.w TellIt
    btst #0,d7
    beq StartButton
    clr.l [a7]
    move.w #EventKind::KEY,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::KEY_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartButton:
    btst #1,d7
    beq StartPlace1
    move.l [Frame::BUTTONS,a6],[a7]
    move.w #EventKind::BUTTON,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::BUTTON_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartPlace1:
    btst #2,d7
    beq StartPlace2
    move.l a5,[a7]
    move.w #EventKind::PLACE,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::PLACE_1_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartPlace2:
    btst #3,d7
    beq StartMessage
    move.l [Frame::PLACE_2,a6],[a7]
    move.w #EventKind::PLACE,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::PLACE_2_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartMessage:
    btst #4,d7
    beq StartTime
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],[Frame::REQUEST_PROCESS,a6]
    move.w #16,[Frame::REQUEST_BYTES,a6]
    move.l [Frame::MESSAGE,a6],[Frame::REQUEST_ADDRESS,a6]
    .if TOS_VERSION < $104
    move.l a6,[a7]
    subq.l #8,[a7] ; <Frame::REQUEST_PROCESS>
    .else
    pea [Frame::REQUEST_PROCESS,a6]
    .endif
    move.w #EventKind::READ,-[a7]
    CallGem StartEvent
    .if TOS_VERSION < $104
    addq.l #2,a7
    .else
    addq.l #6,a7
    .endif
    move.w d0,[Frame::MESSAGE_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    StartTime:
    btst #5,d7
    beq Await
    move.w [TickLength],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Frame::TIME,a6],-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.l d0,[a7]
    move.w #EventKind::TIME,-[a7]
    CallGem StartEvent
    addq.l #2,a7
    move.w d0,[Frame::TIMER_EVENT,a6]
    or.w d0,[Frame::STARTED,a6]
    Await:
    move.w [Frame::STARTED,a6],[a7]
    CallGem AwaitEvents
    move.w d0,d6
    move.w [Frame::STARTED,a6],[a7]
    CallGem CancelEvents
    or.w d0,d6
    TellIt:
    move.l [Frame::ANSWERS,a6],[a7]
    CallNear TellMouse
    .if TOS_VERSION >= $102
    btst #1,d7
    bne TakeKey
    movea.l [Frame::ANSWERS,a6],a0
    move.w [GemButtons],[4,a0]
    .endif

    ; The blocks' answers are taken.
    TakeKey:
    tst.w d5
    .if TOS_VERSION < $102 || TOS_VERSION >= $206
    bne.w Return
    .else
    bne.w TestStep
    .endif
    move.w d6,d0
    and.w [Frame::KEY_EVENT,a6],d0
    beq TakeButton
    move.w [Frame::KEY_EVENT,a6],[a7]
    CallGem TakeEvent
    move.w d0,-[a7]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [a7]+,[8,a0]
    or.w #1,d5
    TakeButton:
    move.w d6,d0
    and.w [Frame::BUTTON_EVENT,a6],d0
    beq TakePlace1
    move.w [Frame::BUTTON_EVENT,a6],[a7]
    CallGem TakeEvent
    move.w d0,-[a7]
    movea.l [Frame::ANSWERS,a6],a0
    move.w [a7]+,[$A,a0]
    .if TOS_VERSION >= $102
    movea.l [Frame::ANSWERS,a6],a0
    move.w [AnsweredButtons],[4,a0]
    .endif
    or.w #2,d5
    TakePlace1:
    move.w d6,d0
    and.w [Frame::PLACE_1_EVENT,a6],d0
    beq TakePlace2
    move.w [Frame::PLACE_1_EVENT,a6],[a7]
    CallGem TakeEvent
    or.w #4,d5
    TakePlace2:
    move.w d6,d0
    and.w [Frame::PLACE_2_EVENT,a6],d0
    beq TakeMessage
    move.w [Frame::PLACE_2_EVENT,a6],[a7]
    CallGem TakeEvent
    or.w #8,d5
    TakeMessage:
    move.w d6,d0
    and.w [Frame::MESSAGE_EVENT,a6],d0
    beq TakeTime
    move.w [Frame::MESSAGE_EVENT,a6],[a7]
    CallGem TakeEvent
    or.w #$10,d5
    TakeTime:
    move.w d6,d0
    and.w [Frame::TIMER_EVENT,a6],d0
    .if TOS_VERSION < $102 || TOS_VERSION >= $206
    beq Return
    .else
    beq TestStep
    .endif
    move.w [Frame::TIMER_EVENT,a6],[a7]
    CallGem TakeEvent
    or.w #$20,d5
    .if TOS_VERSION < $206
    .if TOS_VERSION >= $102
    TestStep:
    btst #4,d5
    beq Return
    clr.w [StepIsSent]
    .endif
    .endif
    Return:
    move.w d5,d0
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Sets how fast two clicks have to follow each other to count as a double click, or only tells it: the AES's
;; `evnt_dclick`.
;; In: a7 = the stack, with the return address, the speed, 0 to 4, and not 0 to set it, two words
;; Out: d0 = the speed, a word
;; Uses: d1-d2, a0-a2
.proc SetClickSpeed
    .enum Frame
        SPEED = 8
        SETS = $A
    .endenum
    link a6,#-4
    tst.w [Frame::SETS,a6]
    beq TellSpeed
    move.w [Frame::SPEED,a6],[ClickSpeed]
    movea.w [ClickSpeed],a0
    adda.l a0,a0
    movea.l #ClickTimes,a1
    move.w [0,a0,a1.l],d0
    ext.l d0
    divs [TickLength],d0
    move.w d0,[ClickTime]
    TellSpeed:
    move.w [ClickSpeed],d0
    ReturnGem 0
.endproc
