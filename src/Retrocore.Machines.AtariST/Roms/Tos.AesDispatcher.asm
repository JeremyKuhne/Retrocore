; retrocore: style=strict
;; TOS: THE AES'S DISPATCHER
;;
;; The routines for interrupts only put a call into <GemMemory::CALLS>. The dispatcher <SwitchProcess> makes these
;; calls, each time that a process gives way, and then goes on with the next process that can run. Tos.asm describes the
;; system as a whole.

;; Has the dispatcher call a routine later: puts the call into <GemMemory::CALLS>. It is also called by interrupts.
;; In: a7 = the stack, with the return address, the routine's address, and its argument, a long
;; Out: d0 = 1, or 0 when 32 calls wait already
;; Uses: d1-d2, a0-a2
.proc AddPendingCall
    .enum Frame
        ROUTINE = 8
        ARGUMENT = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    cmpi.w #32,[PendingCount]
    bge AnswerNo
    move.w [PendingIn],d0
    asl.w #3,d0
    ext.l d0
    movea.l d0,a5
    adda.l #GemData,a5
    adda.l #GemMemory::CALLS,a5
    addq.w #1,[PendingIn]
    cmpi.w #32,[PendingIn]
    bne KeepCall
    clr.w [PendingIn]
    KeepCall:
    move.l [Frame::ROUTINE,a6],[a5]
    move.l [Frame::ARGUMENT,a6],[PendingCall::ARGUMENT,a5]
    addq.w #1,[PendingCount]
    moveq #1,d0
    bra Return
    AnswerNo:
    clr.w d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Makes a process one that can run, and puts it behind the others that can.
;; In: a7 = the stack, with the return address and the <ProcessRecord>
;; Uses: d0-d2, a0-a2
.proc AppendProcess
    .enum Frame
        PROCESS = 8
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    .if TOS_VERSION >= $200
    andi.w #~PROCESS_WAITS & $FFFF,[ProcessRecord::STATE,a5]
    ori.w #PROCESS_CAN_RUN,[ProcessRecord::STATE,a5]
    .else
    clr.w [ProcessRecord::STATE,a5]
    .endif
    movea.l #CurrentProcess,a3
    movea.l [a3],a4
    bra TestIfLast
    TryNext:
    movea.l a4,a3
    movea.l [a3],a4
    TestIfLast:
    move.l a4,d0
    bne TryNext
    move.l a4,[a5]
    move.l a5,[a3]
    ReturnGem SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.if TOS_VERSION >= $200
;; Puts a process into <PausedList>, where it stays until <EndPauses>.
;; In: a7 = the stack, with the return address and the <ProcessRecord>
.proc PauseProcess
    .enum Frame
        PROCESS = 8
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::PROCESS,a6],a5
    move.w #PROCESS_PAUSES,[ProcessRecord::STATE,a5]
    move.l [PausedList],[a5]
    move.l a5,[PausedList]
    ReturnGem SAVED_A4 | SAVED_A5
.endproc
.endif

;; Makes the calls of <GemMemory::CALLS>. Meanwhile <CurrentProcess> is -1.
;;
;; While <RecordEvents> records, each call is copied to its buffer first. A time that follows another is added to that
;; one instead. The key Control and `\` ends the recording. For the first call it looks at what is before the buffer.
;; Uses: d0-d2, a0-a2
.proc RunPendingCalls
    ; A4: the process. D7: the ticks.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.b #1,[RunsPendingCalls]
    movea.l [CurrentProcess],a4
    move.l #$FFFFFFFF,[CurrentProcess]
    bra.w TestIfMore
    TakeCall:
    subq.w #1,[PendingCount]
    move.w [PendingOut],d0
    asl.w #3,d0
    ext.l d0
    movea.l d0,a5
    adda.l #GemData,a5
    adda.l #GemMemory::CALLS,a5
    addq.w #1,[PendingOut]
    cmpi.w #32,[PendingOut]
    bne TestRecording
    clr.w [PendingOut]
    TestRecording:
    tst.w [IsRecording]
    beq.w MakeCall
    move.l [a5],d0
    cmp.l #HandleTypedKey,d0
    bne TestIfRecorded
    move.l [PendingCall::ARGUMENT,a5],d0
    and.l #$FFFF0000,d0
    cmp.l #$2B1C0000,d0
    bne TestIfRecorded
    clr.w [IsRecording]
    TestIfRecorded:
    tst.w [IsRecording]
    beq MakeCall
    move.l [a5],d0
    cmp.l #HandleTicks,d0
    bne RecordCall
    movea.l #-PendingCall::SIZE,a0
    movea.l [RecordAddress],a1
    move.l [0,a0,a1.l],d0
    cmp.l #HandleTicks,d0
    bne RecordCall
    movea.l [RecordAddress],a0
    subq.l #4,a0
    move.l [a0],d7
    add.l [PendingCall::ARGUMENT,a5],d7
    movea.l [RecordAddress],a0
    subq.l #4,a0
    move.l d7,[a0]
    bra MakeCall
    RecordCall:
    move.w #PendingCall::SIZE,[a7]
    move.l a5,-[a7]
    move.l [RecordAddress],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    addq.l #8,[RecordAddress]
    subq.w #1,[RecordRoom]
    move.w [RecordRoom],[IsRecording]
    MakeCall:
    move.l [PendingCall::ARGUMENT,a5],-[a7]
    movea.l [a5],a0
    jsr [a0]
    addq.l #4,a7
    TestIfMore:
    tst.w [PendingCount]
    bne.w TakeCall
    move.l a4,[CurrentProcess]
    clr.b [RunsPendingCalls]
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Asks the VDI for a key, and for the keys Shift, Control and Alternate. When there is a key, or the others have
;; changed, <HandleTypedKey> is to be called. No key is read while the keyboard's owner has 8 that wait.
;; Uses: d0-d2, a0-a2
.proc ReadKeyboard
    ; A5: the words. D6: the shift keys. D7: the key.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    clr.l [a7]
    move.w #VDI_SHIFT_KEYS,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w [VdiAnswerWords],d6
    clr.w d7
    movea.l [KeyboardOwner],a0
    movea.l [ProcessRecord::INPUT,a0],a0
    cmpi.w #8,[ProcessInput::KEY_COUNT,a0]
    bge TestKey

    ; The keyboard, the VDI's device 4, is to answer at once, also without a key. The count -1 asks for the keys' own
    ; numbers.
    movea.l #VdiWords,a5
    move.w #4,[a5]
    move.w #2,[2,a5]
    move.l #2,[a7]
    move.w #VDI_INPUT_MODE,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #2,a7
    move.w #-1,[a5]
    clr.w [2,a5]
    move.w #2,[a7]
    clr.w -[a7]
    move.w #VDI_KEY,-[a7]
    CallGem CallVdi, CallVdi2
    addq.l #4,a7
    tst.w [VdiControl + ControlArray::OUTPUT_WORDS]
    beq TestKey
    move.w [VdiAnswerWords],d7
    TestKey:
    tst.w d7
    bne PassIt
    cmp.w [ShiftKeysNow],d6
    beq Return
    PassIt:
    move.w d6,[a7]
    move.w d7,-[a7]
    move.l #HandleTypedKey,-[a7]
    CallNear AddPendingCall
    addq.l #6,a7
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; The dispatcher: leaves the process that runs, and chooses the next one that can, which becomes <CurrentProcess>.
;;
;; Up to TOS 1.04, <GiveWay> comes here with the process's status, A0 and return address on the stack, and this keeps
;; the registers and goes to the process that is chosen. From TOS 1.06 on, <GiveWay> calls this and does the rest.
;;
;; A process that waits goes into <WaitingList>, unless one of its events has happened. When no process can run, the
;; calls and the keyboard are looked at until one can.
.proc SwitchProcess
    link a6,#0
    .if TOS_VERSION >= $200
    movem.l d7/a4-a5,-[a7]
    tst.w [ErrorAlertShows]
    beq TakeProcess
    move.l [CurrentProcess],[AlertProcess]
    TakeProcess:
    .else
    movem.l d7/a5,-[a7]
    .endif
    .if TOS_VERSION < $106
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::CONTEXT,a0],[a7]
    CallGem SaveContext
    .endif
    movea.l [CurrentProcess],a5
    move.l [a5],[CurrentProcess]
    .if TOS_VERSION >= $200
    btst #0,[ProcessRecord::STATE + 1,a5] ; <PROCESS_CAN_RUN>
    beq TestIfWaiting
    .else
    tst.w [ProcessRecord::STATE,a5]
    bne TestIfWaiting
    .endif
    move.l a5,[a7]
    CallNear AppendProcess
    bra ProcessPlaced
    TestIfWaiting:
    .if TOS_VERSION >= $200
    btst #1,[ProcessRecord::STATE + 1,a5] ; <PROCESS_WAITS>
    beq ProcessPlaced
    .else
    cmpi.w #1,[ProcessRecord::STATE,a5]
    bne ProcessPlaced
    .endif
    move.w [ProcessRecord::AWAITED_EVENTS,a5],d0
    and.w [ProcessRecord::HAPPENED_EVENTS,a5],d0
    .if TOS_VERSION >= $200
    beq TestIfClosing
    .else
    beq LetItWait
    .endif
    move.l a5,[a7]
    CallNear AppendProcess
    bra ProcessPlaced
    .if TOS_VERSION >= $200
    TestIfClosing:
    btst #3,[ProcessRecord::STATE + 1,a5] ; <PROCESS_CLOSES>
    beq LetItWait
    tst.w [GoesToWait]
    bne LetItWait
    move.l a5,[a7]
    bsr.w PauseProcess
    bra ProcessPlaced
    .endif
    LetItWait:
    move.l [WaitingList],[a5]
    move.l a5,[WaitingList]
    ProcessPlaced:
    .if TOS_VERSION >= $200
    clr.w [GoesToWait]
    .endif
    MakeCalls:
    CallNear RunPendingCalls
    LookAtKeyboard:
    CallNear ReadKeyboard
    bra TestReady
    AppendReady:
    movea.l [ReadyList],a5
    move.l [a5],[ReadyList]
    move.l a5,[a7]
    CallNear AppendProcess
    TestReady:
    tst.l [ReadyList]
    bne AppendReady
    tst.l [CurrentProcess]
    bne TestCalls
    tst.w [PendingCount]
    beq LookAtKeyboard
    TestCalls:
    tst.w [PendingCount]
    bne MakeCalls
    .if TOS_VERSION >= $200

    ; When the alert for a critical error has just begun, its process is chosen once before the others.
    tst.w [ErrorAlertShows]
    beq TestIfMustClose
    move.l [CurrentProcess],d0
    cmp.l [AlertProcess],d0
    beq AlertDone
    movea.l [CurrentProcess],a0
    movea.l [a0],a5
    movea.l [CurrentProcess],a4
    bra TestIfMore
    FindProcess:
    cmpa.l [AlertProcess],a5
    bne TryNext
    move.l [a5],[a4]
    movea.l [AlertProcess],a0
    move.l [CurrentProcess],[a0]
    move.l [AlertProcess],[CurrentProcess]
    bra AlertDone
    bra TestIfMore
    TryNext:
    movea.l a5,a4
    movea.l [a5],a5
    TestIfMore:
    move.l a5,d0
    bne FindProcess
    bra.w MakeCalls
    AlertDone:
    clr.w [ErrorAlertShows]
    TestIfMustClose:
    movea.l [CurrentProcess],a0
    btst #2,[ProcessRecord::STATE + 1,a0] ; <PROCESS_MUST_CLOSE>
    beq SetInput
    movea.l [CurrentProcess],a0
    andi.w #~PROCESS_MUST_CLOSE & $FFFF,[ProcessRecord::STATE,a0]
    movea.l [CurrentProcess],a0
    ori.w #PROCESS_CLOSES,[ProcessRecord::STATE,a0]
    SetInput:
    .endif
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::INPUT,a0],[CurrentInput]
    .if TOS_VERSION < $106
    movea.l [CurrentProcess],a0
    move.l [ProcessRecord::CONTEXT,a0],[a7]
    CallGem RestoreContext
    .endif
    .if TOS_VERSION >= $200
    ReturnGem SAVED_A4 | SAVED_A5
    .else
    ReturnGem SAVED_A5
    .endif
.endproc
