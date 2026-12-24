; retrocore: style=strict
;; TOS: THE AES'S TRAP AND ITS ROUTINE FOR ERRORS
;;
;; The trap 2 by which programs call the AES, the routine for critical errors, the start of a program, and arithmetic
;; with longs. All of it is in assembly. Tos.asm describes the system as a whole.

;; Gives the trap 2 back to the VDI alone.
.proc GiveBackGemTrap
    .if TOS_VERSION >= $200
    move.l [OldGemTrap],[GemVector].w
    .else
    move.l [OldGemTrap],[GemVector]
    .endif
    rts
.endproc

;; Has the trap 2 go to the AES first.
.proc TakeGemTrap
    .if TOS_VERSION >= $200
    move.l [GemVector].w,[OldGemTrap]
    move.l #AesTrap,[GemVector].w
    .else
    move.l [GemVector],[OldGemTrap]
    move.l #AesTrap,[GemVector]
    .endif
    rts
.endproc

;; Has the trap 2 and the critical errors go to the AES again, after a program may have changed that.
;; Out: d0 = the routine for critical errors from before
.proc TakeTrapAndErrors
    .if TOS_VERSION >= $200
    move.l #AesTrap,[GemVector].w
    .else
    move.l #AesTrap,[GemVector]
    .endif
    move.l #ShowCriticalError,d0
    ; It goes on in <SetErrorRoutine>.
.endproc

;; Sets GEMDOS's routine for critical errors.
;; In: d0 = its address, or <KEEP_VECTOR>
;; Out: d0 = the one from before
.proc SetErrorRoutine
    move.l d0,-[a7]
    move.w #ERROR_VECTOR,-[a7]
    move.w #SETEXC_CALL,-[a7]
    trap #13
    addq.w #8,a7
    rts
.endproc

;; Gives GEMDOS its routine for critical errors back.
;; Out: d0 = the AES's routine
.proc GiveBackErrorRoutine
    move.l [OldErrorRoutine],d0
    bra SetErrorRoutine
.endproc

;; Has the AES show the critical errors, with <ShowCriticalError>.
;; Out: d0 = the routine from before, as <OldErrorRoutine>
.proc TakeErrorRoutine
    moveq #KEEP_VECTOR,d0
    bsr SetErrorRoutine
    move.l d0,[OldErrorRoutine]
    move.l #ShowCriticalError,d0
    bra SetErrorRoutine
.endproc

.if TOS_VERSION >= $206
;; Has critical errors go to <ShowDiskChange>, which is meant to pass only a wish for another disk on, until
;; <TakeErrorsAgain>.
;; Out: d0 = the routine from before, which <ErrorRoutineBefore> keeps too
;; Uses: d1-d2, a0-a2
.proc HoldBackErrors
    moveq #-1,d0
    bsr SetErrorRoutine
    move.l d0,[ErrorRoutineBefore]
    move.l #ShowDiskChange,d0
    bra SetErrorRoutine
.endproc

;; Has critical errors go to the routine from before <HoldBackErrors> again.
;; Out: d0 = <ShowDiskChange>
;; Uses: d1-d2, a0-a2
.proc TakeErrorsAgain
    move.l [ErrorRoutineBefore],d0
    bra SetErrorRoutine
.endproc

;; GEMDOS's routine for critical errors after <HoldBackErrors>. It is meant to show an alert only when another disk is
;; wanted. A fault: it looks for the error in D0, where <CallCritic> always leaves -1, and not on the stack, so for the
;; BIOS's errors no alert shows, also when another disk is wanted.
;; In: d0 = -1 from <CallCritic>, taken for the error; a7 = the stack, with the return address, the error, and the
;;   drive, two words
;; Out: d0 = the same, or what <ShowCriticalError> says
.proc ShowDiskChange
    cmp.w #ERROR_OTHER_DISK,d0
    bne Return
    jmp [ShowCriticalError]
    Return:
    rts
.endproc
.endif

;; GEMDOS's routine for critical errors while GEM runs: shows an alert about the drive.
;;
;; The alert can let the other processes run. So the process gets another stack for that time. From TOS 1.04 on, what
;; its <ProcessContext> has as its stack is kept too.
;; In: a7 = the stack, with the return address, the error, and the drive, which are words
;; Out: d0 = <TRY_AGAIN>, or the error to give up
;; Uses: d1-d2, a0-a2
.proc ShowCriticalError
    .if TOS_VERSION >= $200
    move.w #1,[ErrorAlertShows]
    .endif
    .if TOS_VERSION >= $104
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.l [ProcessContext::STACK,a0],[StackBeforeError]
    .endif
    move.w [4,a7],d0
    .if TOS_VERSION >= $206
    cmp.w #ERROR_NO_DEVICE,d0
    beq PutStackBack
    .endif
    move.w [6,a7],d1
    jsr [LockInterrupts]
    move.l a7,[StackBeforeAlert]
    movea.l #ErrorStack,a7
    jsr [UnlockInterrupts]
    movem.l d3-d7/a3-a6,-[a7]

    ; The alert for the error. From -1 on down they have one each, and those below the last, and 0, get that of the
    ; error -1. A number above 0 isn't meant to come: with it the alert's number is read from what is in front of the
    ; table.
    movea.l #ErrorAlerts,a1
    move.w d0,-[a7]
    bne TestNumber
    .if TOS_VERSION < $104
    movea.w #0,a0
    .else
    suba.w a0,a0
    .endif
    bra ShowIt
    TestNumber:
    not.w d0
    movea.w d0,a0
    cmp.w #LAST_ERROR_ALERT,d0
    ble ShowIt
    .if TOS_VERSION < $104
    movea.w #0,a0
    .else
    suba.w a0,a0
    .endif

    ; The error stays on the stack during the call.
    ShowIt:
    move.b [0,a0,a1.l],d0
    move.w d1,-[a7]
    move.w d0,-[a7]
    jsr [ShowErrorAlert]
    addq.l #4,a7
    move.w [a7]+,d1
    ext.l d1
    .if TOS_VERSION < $104
    cmp.w #0,d0
    .else
    tst.w d0
    .endif
    beq Return
    move.l #TRY_AGAIN,d1
    Return:
    move.l d1,d0
    movem.l [a7]+,d3-d7/a3-a6
    movea.l [StackBeforeAlert],a7
    .if TOS_VERSION >= $104
    PutStackBack:
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.l [StackBeforeError],[ProcessContext::STACK,a0]
    .endif
    .if TOS_VERSION >= $200
    clr.w [ErrorAlertShows]
    .endif
    rts
.endproc

;; Starts a program and waits until it ends. Meanwhile the program's calls of the AES, which <AesTrap> takes, get the
;; process's stack from <PROCESS_ROOM> bytes further down on.
;; In: a7 = the stack, with the return address, the program's path, the way for `Pexec`, a word, and the command line's
;;   address
;; Out: d0 = the program's answer, or GEMDOS's error; also in <GemdosAnswer> when it isn't 0
.proc RunProgramNow
    jsr [LockInterrupts]
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.l [ProcessContext::STACK,a0],[StackBeforeProgram]
    movea.l a7,a1
    .if TOS_VERSION >= $200
    suba.w #PROCESS_ROOM,a1
    .else
    suba.l #PROCESS_ROOM,a1
    .endif
    move.l a1,[ProcessContext::STACK,a0]
    jsr [UnlockInterrupts]
    movea.l a7,a1
    .if TOS_VERSION < $104
    move.l #0,-[a7]
    .else
    clr.l -[a7]
    .endif
    move.l [$A,a1],-[a7]
    move.l [4,a1],-[a7]
    move.w [8,a1],-[a7]
    move.w #GEMDOS_PEXEC,-[a7]
    trap #1
    DropArguments $10
    jsr [LockInterrupts]
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.l [StackBeforeProgram],[ProcessContext::STACK,a0]
    jsr [UnlockInterrupts]
    .if TOS_VERSION < $104
    move.w #0,[GemdosFailed]
    cmp.w #0,d0
    .else
    clr.w [GemdosFailed]
    tst.w d0
    .endif
    beq Return
    move.w #1,[GemdosFailed]
    move.w d0,[GemdosAnswer]
    Return:
    rts
.endproc

;; Multiplies two longs, with their signs.
;; Out: d0 = the product's low 32 bits
;; Uses: d1-d2
.proc MultiplyNumbers
    .enum Frame
        LOCALS = -4
        PRODUCT = -4
        FIRST = 8
        SECOND = $C
    .endenum
    link a6,#Frame::LOCALS
    clr.w d2
    tst.l [Frame::FIRST,a6]
    bge TestSecond
    neg.l [Frame::FIRST,a6]
    addq.w #1,d2
    TestSecond:
    tst.l [Frame::SECOND,a6]
    bge MultiplyParts
    neg.l [Frame::SECOND,a6]
    addq.w #1,d2

    ; The product of the low halves, and those of a low and a high one, which only matter for the high word.
    MultiplyParts:
    move.w [Frame::FIRST + 2,a6],d0
    mulu [Frame::SECOND + 2,a6],d0
    move.l d0,[Frame::PRODUCT,a6]
    move.w [Frame::FIRST,a6],d0
    mulu [Frame::SECOND + 2,a6],d0
    move.w [Frame::SECOND,a6],d1
    mulu [Frame::FIRST + 2,a6],d1
    add.w d1,d0
    add.w [Frame::PRODUCT,a6],d0
    move.w d0,[Frame::PRODUCT,a6]
    move.l [Frame::PRODUCT,a6],d0
    btst #0,d2
    beq Return
    neg.l d0
    Return:
    unlk a6
    rts
.endproc

;; Divides two longs, with their signs. A division by 0 goes to the vector of the 68000 for that.
;;
;; What is left gets the quotient's sign, not the dividend's.
;; Out: d0 = the quotient; DivisionRemainder = what is left
;; Keeps: d1-d7
.proc DivideNumbers
    .enum Frame
        LOCALS = -2
        UNUSED = -2
        DIVIDEND = 8
        DIVISOR = $C
    .endenum
    ; D7: the dividend, and then what is left. D6: the divisor. D5: the quotient. D4: the bit of the quotient. D3: how
    ; many of the two numbers were below 0.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    clr.w d3
    clr.l d5
    move.l [Frame::DIVIDEND,a6],d7
    move.l [Frame::DIVISOR,a6],d6
    bne TestDivisor
    move.l #$80000000,[DivisionRemainder]
    move.l #$80000000,d0
    divs #0,d0
    .if TOS_VERSION >= $200
    bra Return
    .else
    bra.w Return
    .endif
    TestDivisor:
    bge TestDividend
    neg.l d6
    .if TOS_VERSION >= $200
    addq.l #1,d3
    .else
    addq.w #1,d3
    .endif
    TestDividend:
    tst.l d7
    bge CompareThem
    neg.l d7
    .if TOS_VERSION >= $200
    addq.l #1,d3
    .else
    addq.w #1,d3
    .endif
    CompareThem:
    cmp.l d7,d6
    bgt TestSigns
    bne TestSmall
    moveq #1,d5
    clr.l d7
    bra TestSigns

    ; A dividend of 16 bits needs a single instruction.
    TestSmall:
    cmp.l #$10000,d7
    bge DivideBits
    divu d6,d7
    move.w d7,d5
    swap d7
    ext.l d7
    bra TestSigns

    ; The divisor and the quotient's bit are moved up until the divisor is larger than the dividend, and down again,
    ; taking the divisor off wherever it fits.
    DivideBits:
    moveq #1,d4
    MoveUp:
    cmp.l d6,d7
    bcs NextBit
    asl.l #1,d6
    asl.l #1,d4
    bra MoveUp
    NextBit:
    tst.l d4
    beq TestSigns
    cmp.l d6,d7
    bcs MoveDown
    or.l d4,d5
    sub.l d6,d7
    MoveDown:
    lsr.l #1,d4
    lsr.l #1,d6
    bra NextBit
    TestSigns:
    cmp.w #1,d3
    bne KeepRemainder
    neg.l d7
    move.l d7,[DivisionRemainder]
    move.l d5,d0
    neg.l d0
    bra Return
    KeepRemainder:
    move.l d7,[DivisionRemainder]
    move.l d5,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d3-d7
    unlk a6
    rts
.endproc

;; The routine of the trap 2. The VDI's calls go on to its own routine.
;;
;; For the AES's, the registers but D0 go onto the program's own stack, and the process gets the stack in
;; <ProcessContext::STACK>, which its start or <RunProgramNow> has set and each call leaves as it was. So the supervisor
;; stack is free. At the end A0 is the program's stack pointer from before the registers.
;; In: d0 = <AES_CALL>, <GIVE_WAY_CALL>, 0 to end the program, or a number for the VDI; d1 = the address of the call's
;;   <GemArguments>
;; Out: d0 = 0 after a call of the AES, a word
;; Keeps: d1-d7, a1-a6
.proc AesTrap
    .if TOS_VERSION < $104
    cmpi.w #0,d0
    .else
    tst.w d0
    .endif
    beq EndProgram
    cmpi.w #AES_CALL,d0
    beq CallAes
    cmpi.w #GIVE_WAY_CALL,d0
    beq CallAes

    ; To the VDI.
    move.l [OldGemTrap],-[a7]
    rts
    EndProgram:
    .if TOS_VERSION < $104
    move.w #0,-[a7]
    .else
    clr.w -[a7]
    .endif
    move.w #GEMDOS_PTERM,-[a7]
    trap #1
    CallAes:
    jsr [LockInterrupts]
    move usp,a0
    movem.l d1-d7/a0-a6,-[a0]
    move a0,usp
    movea.l [CurrentProcess],a6
    movea.l [ProcessRecord::CONTEXT,a6],a6
    move.w #1,[a6]
    move.l a0,[ProcessContext::USER_STACK,a6]
    move.l a7,[ProcessContext::CALL_STACK,a6]
    movea.l [ProcessContext::STACK,a6],a7
    jsr [UnlockInterrupts]
    .if TOS_VERSION < $104
    move.l d1,-[a7]
    move.w #0,-[a7]
    move.w d0,-[a7]
    movea.l #RunTrapCall,a0
    jsr [a0]
.endproc

;; Ends a call of the AES's trap: goes back to the program with D0 and its other registers as they were. <RunTrapCall>
;; calls it, and what is on the stack of that is given up.
;; In: a7 = the stack, with the return address and the program's D0, 0
.proc EndTrapCall
    move.w [4,a7],d0
    jsr [LockInterrupts]
    adda.l #$18,a7
    .else
    cmp.w #AES_CALL,d0
    bne LetOthersGo
    move.l d1,-[a7]
    jsr [HandleGemCall]
    addq.l #4,a7
    LetOthersGo:
    jsr [GiveWay]
    clr.w d0
    jsr [LockInterrupts]
    .endif
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    clr.w [a0]
    move.l a7,[ProcessContext::STACK,a0]
    movea.l [ProcessContext::CALL_STACK,a0],a7
    movea.l [ProcessContext::USER_STACK,a0],a0
    movem.l [a0]+,d1-d7/a0-a6
    move a0,usp
    jsr [UnlockInterrupts]
    rte
.endproc
