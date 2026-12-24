; retrocore: style=strict
;; TOS: THE END OF A WAIT
;;
;; What the AES does when something has happened that a process waits for. Tos.AesEvents.asm has the rest of the
;; waiting.

;; Tells an event's process that it has happened, and has the process run again when it waits for that.
;; In: a7 = the stack, with the return address and the <EventBlock>
;; Uses: d0-d2, a0-a2
.proc MarkEvent
    .enum Frame
        EVENT = 8
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::EVENT,a6],a0
    movea.l [EventBlock::PROCESS,a0],a5
    movea.l [Frame::EVENT,a6],a0
    move.w [EventBlock::MASK,a0],d0
    or.w d0,[ProcessRecord::HAPPENED_EVENTS,a5]

    ; The process's place in <WaitingList>.
    movea.l #WaitingList,a3
    movea.l [a3],a4
    bra TestProcess
    FindProcess:
    movea.l a4,a3
    movea.l [a3],a4
    TestProcess:
    cmpa.l a5,a4
    beq TestIfAwaited
    move.l a4,d0
    bne FindProcess

    ; The one that runs isn't in the list.
    TestIfAwaited:
    cmpa.l [CurrentProcess],a5
    beq Return
    move.w [ProcessRecord::HAPPENED_EVENTS,a5],d0
    and.w [ProcessRecord::AWAITED_EVENTS,a5],d0
    beq Return
    move.l a4,d0
    beq Return

    ; It goes from that list to <ReadyList>.
    .if TOS_VERSION >= $200
    ori.w #PROCESS_CAN_RUN,[ProcessRecord::STATE,a4]
    .else
    clr.w [ProcessRecord::STATE,a4]
    .endif
    move.l [a4],[a3]
    move.l [ReadyList],[a4]
    move.l a4,[ReadyList]
    Return:
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Puts an event that has happened into <FinishedEvents>, and tells its process.
;; In: a7 = the stack, with the return address and the <EventBlock>
;; Uses: d0-d2, a0-a2
.proc FinishEvent
    .enum Frame
        EVENT = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::EVENT,a6],a5
    move.l [FinishedEvents],[EventBlock::NEXT,a5]
    tst.l [FinishedEvents]
    beq PutFirst
    movea.l [FinishedEvents],a0
    move.l a5,[EventBlock::BEFORE,a0]
    PutFirst:
    move.l #FinishedEvents,d0
    sub.l [LinkDistance],d0
    move.l d0,[EventBlock::BEFORE,a5]
    move.l a5,[FinishedEvents]
    move.w #EventFlag::HAS_HAPPENED,[EventBlock::FLAGS,a5]
    move.l a5,[a7]
    CallNear MarkEvent
    ReturnGem SAVED_A5
.endproc
