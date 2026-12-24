; retrocore: style=strict
;; TOS: THE AES'S KEYS
;;
;; How a key gets to the process that it is for. Tos.asm describes the system as a whole.

;; Takes the first key that waits for a process.
;; In: a7 = the stack, with the return address and the address of <ProcessInput::KEYS>
;; Out: d0 = the key, a word
;; Uses: d1-d2, a0-a2
.proc TakeTypedKey
    .enum Frame
        KEYS = 8
    .endenum
    ; D7: the place.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::KEYS,a6],a5
    subq.w #1,[ProcessInput::KEY_COUNT - ProcessInput::KEYS,a5]
    move.w [ProcessInput::KEYS_OUT - ProcessInput::KEYS,a5],d7
    addq.w #1,[ProcessInput::KEYS_OUT - ProcessInput::KEYS,a5]
    cmpi.w #8,[ProcessInput::KEYS_OUT - ProcessInput::KEYS,a5]
    bne TellKey
    clr.w [ProcessInput::KEYS_OUT - ProcessInput::KEYS,a5]
    TellKey:
    movea.w d7,a0
    adda.l a0,a0
    move.w [ProcessInput::KEYS - ProcessInput::KEYS,a5,a0.l],d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Forgets the keys that wait for the process that runs.
;; Uses: d0-d2, a0-a2
.proc DropKeys
    link a6,#-4
    bra TestIfMore
    DropNext:
    move.l [CurrentInput],[a7]
    addi.l #ProcessInput::KEYS,[a7]
    CallNearest TakeTypedKey
    TestIfMore:
    movea.l [CurrentInput],a0
    tst.w [ProcessInput::KEY_COUNT,a0]
    bne DropNext
    ReturnGem 0
.endproc

;; Finishes an event that has happened: adds the answer's low word, and takes the event out of its list.
;; In: a7 = the stack, with the return address, the <EventBlock>, and the answer, a word
;; Uses: d0-d2, a0-a2
.proc AnswerEvent
    .enum Frame
        EVENT = 8
        ANSWER = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    clr.l d0
    move.w [Frame::ANSWER,a6],d0
    or.l d0,[EventBlock::ANSWER,a5]
    movea.l [EventBlock::BEFORE,a5],a0
    move.l [EventBlock::NEXT,a5],[EventBlock::NEXT,a0]
    tst.l [EventBlock::NEXT,a5]
    beq FinishIt
    movea.l [EventBlock::NEXT,a5],a0
    move.l [EventBlock::BEFORE,a5],[EventBlock::BEFORE,a0]
    FinishIt:
    move.l a5,[a7]
    CallGem FinishEvent
    ReturnGem SAVED_A5
.endproc

;; Takes over a key and the state of Shift, Control and Alternate, as <ReadKeyboard> has them.
;; In: a7 = the stack, with the return address, the key, or 0, and the state, two words
;; Uses: d0-d2, a0-a2
.proc HandleTypedKey
    .enum Frame
        KEY = 8
        SHIFT_KEYS = $A
    .endenum
    link a6,#-4
    move.w [Frame::SHIFT_KEYS,a6],[ShiftKeysNow]
    tst.w [Frame::KEY,a6]
    beq Return
    move.w [Frame::KEY,a6],[a7]
    move.l [KeyboardOwner],-[a7]
    CallNearest GiveKey
    addq.l #4,a7
    Return:
    ReturnGem 0
.endproc

;; Gives a process a key: to an event that waits for one, or else into the queue. The queue has room for 8, and further
;; keys are lost.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, and the key, a word
;; Uses: d0-d2, a0-a2
.proc GiveKey
    .enum Frame
        PROCESS = 8
        KEY = $C
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PROCESS,a6],a0
    movea.l [ProcessRecord::INPUT,a0],a5
    movea.l [ProcessInput::KEY_EVENTS,a5],a4
    move.l a4,d0
    beq QueueKey
    move.w [Frame::KEY,a6],[a7]
    move.l a4,-[a7]
    CallNear AnswerEvent
    addq.l #4,a7
    bra Return
    QueueKey:
    lea [ProcessInput::KEYS,a5],a3
    cmpi.w #8,[ProcessInput::KEY_COUNT - ProcessInput::KEYS,a3]
    bge Return
    movea.l a3,a0
    movea.w [ProcessInput::KEYS_IN - ProcessInput::KEYS,a3],a1
    adda.l a1,a1
    adda.l a1,a0
    move.w [Frame::KEY,a6],[a0]
    addq.w #1,[ProcessInput::KEYS_IN - ProcessInput::KEYS,a3]
    cmpi.w #8,[ProcessInput::KEYS_IN - ProcessInput::KEYS,a3]
    bne CountKey
    clr.w [ProcessInput::KEYS_IN - ProcessInput::KEYS,a3]
    CountKey:
    addq.w #1,[ProcessInput::KEY_COUNT - ProcessInput::KEYS,a3]
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
