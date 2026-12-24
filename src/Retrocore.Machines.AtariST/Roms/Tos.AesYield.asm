; retrocore: style=strict
;; TOS: THE AES'S WAY TO LET ACCESSORIES RUN
;;
;; How the AES gives way to the accessories while it isn't waiting for anything. Tos.asm describes the system as a
;; whole.

.if TOS_VERSION >= $200
;; Lets the processes in <PausedList> wait for their events again. Before that the other processes run, until the main
;; program or the screen manager runs alone.
;; Uses: d0-d2, a0-a2
.proc EndPauses
    ; A5: a process.
    link a6,#0
    movem.l d7/a5,-[a7]
    bra TestAgain
    TestProcess:
    tst.l [CurrentProcess]
    beq TakePaused
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::ID,a0]
    beq TestIfAlone
    movea.l [CurrentProcess],a0
    cmpi.w #1,[ProcessRecord::ID,a0]
    bne LetOthers
    TestIfAlone:
    movea.l [CurrentProcess],a0
    tst.l [a0]
    beq TakePaused
    LetOthers:
    CallGem GiveWay
    TestAgain:
    bra TestProcess
    TakePaused:
    movea.l [PausedList],a5
    bra TestIfMore
    SetState:
    move.w #PROCESS_WAITS,[ProcessRecord::STATE,a5]
    movea.l [a5],a5
    TestIfMore:
    move.l a5,d0
    bne SetState

    ; They go to the end of <WaitingList>.
    tst.l [WaitingList]
    bne FindEnd
    move.l [PausedList],[WaitingList]
    bra Appended
    FindEnd:
    movea.l [WaitingList],a5
    bra TestIfFound
    TestIfLast:
    tst.l [a5]
    bne TryNext
    move.l [PausedList],[a5]
    bra Appended
    bra TestIfFound
    TryNext:
    movea.l [a5],a5
    TestIfFound:
    move.l a5,d0
    bne TestIfLast
    Appended:
    clr.l [PausedList]
    ReturnGem SAVED_A5
.endproc
.endif

;; Lets the other processes run, and waits until none of them draws. They run once, or from TOS 2.05 on as often as
;; `AccessoriesLoaded` says.
.proc LetOthersRun
    .enum Frame
        LOCALS = -6
        TURNS = -2
    .endenum
    link a6,#Frame::LOCALS
    clr.w [Frame::TURNS,a6]
    bra TestTurns
    RepeatDoGiveWay:
    CallGem GiveWay
    addq.w #1,[Frame::TURNS,a6]
    TestTurns:
    .if TOS_VERSION >= $200
    move.w [Frame::TURNS,a6],d0
    cmp.w [AccessoriesLoaded],d0
    .else
    cmpi.w #1,[Frame::TURNS,a6]
    .endif
    blt RepeatDoGiveWay
    move.w #1,[a7]
    CallGem LockScreen
    clr.w [a7]
    CallGem LockScreen
    ReturnGem 0
.endproc
