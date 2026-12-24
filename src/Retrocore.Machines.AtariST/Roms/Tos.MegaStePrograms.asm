; retrocore: style=strict
;; TOS 2.06: THE START AND THE END OF A PROGRAM IN THE AES
;;
;; What `appl_init` and `appl_exit` do in TOS 2.06, whose Desktop calls them too, and the messages of a held
;; scroll arrow. Tos.asm describes the system as a whole.

;; Fills in a program's <GlobalArray>: the AES's `appl_init`.
;; In: a7 = the stack, with the return address and the array's address
;; Out: d0 = the process's number
;; Uses: d1, a0-a1
.proc RegisterProgram
    .enum Frame
        GLOBALS = 8
    .endenum
    link a6,#-4
    movea.l [Frame::GLOBALS,a6],a0
    move.l #AES_VERSION << 16 | 1,[a0]
    movea.l [Frame::GLOBALS,a6],a0
    addq.l #GlobalArray::ID,a0
    movea.l [CurrentProcess],a1
    move.w [ProcessRecord::ID,a1],[a0]
    movea.l [Frame::GLOBALS,a6],a0
    adda.l #GlobalArray::PLANES,a0
    move.w [ScreenPlaneCount],[a0]
    movea.l [Frame::GLOBALS,a6],a0
    adda.l #GlobalArray::MEMORY,a0
    move.l #GemData,[a0]
    movea.l [Frame::GLOBALS,a6],a0
    adda.l #GlobalArray::ICON_DRIVES,a0
    move.w [IconDrives],[a0]
    movea.l [Frame::GLOBALS,a6],a0
    adda.l #GlobalArray::NO_DRIVES,a0
    move.w [NoDrives],[a0]
    movea.l [CurrentProcess],a0
    clr.w [ProcessRecord::HAS_STEP,a0]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],d0
    ReturnGem 0
.endproc

;; Ends a program for the AES, its `appl_exit`: the accessories get to know it, the messages for the program are read
;; and forgotten, and the other processes run.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc LeaveProgram
    link a6,#-4
    CallGem CloseAccessories
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::QUEUE_BYTES,a0]
    beq LetOthers
    move.l #GemData + GemMemory::FIELD_ALLOWED,[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::QUEUE_BYTES,a0],-[a7]
    movea.l [CurrentProcess],a0
    move.w [ProcessRecord::ID,a0],-[a7]
    move.w #EventKind::READ,-[a7]
    bsr PassMessage
    addq.l #6,a7
    LetOthers:
    CallGem LetOthersRun
    CallGem EndPauses
    moveq #1,d0
    ReturnGem 0
.endproc

;; Takes the message of a held scroll arrow, <ProcessRecord::STEP>, when the process that runs has one.
;; In: a7 = the stack, with the return address and where to put the message, a <GemMessage>
;; Out: d0 = 1, or 0 when there is none
;; Uses: d1-d2, a0-a2
.proc TakeStep
    .enum Frame
        MESSAGE = 8
    .endenum
    link a6,#-4
    movea.l [CurrentProcess],a0
    tst.w [ProcessRecord::HAS_STEP,a0]
    beq AnswerNo
    move.w #16,[a7]
    move.l [CurrentProcess],-[a7]
    addi.l #ProcessRecord::STEP,[a7]
    move.l [Frame::MESSAGE,a6],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    movea.l [CurrentProcess],a0
    clr.w [ProcessRecord::HAS_STEP,a0]
    moveq #1,d0
    bra Return
    bra Return
    AnswerNo:
    clr.w d0
    Return:
    ReturnGem 0
.endproc
