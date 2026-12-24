; retrocore: style=strict
;; TOS: THE AES'S CALLS
;;
;; The AES's calls from programs. A call's arrays are copied into the frame of <HandleGemCall>, and <RunGemCall> hands
;; what they have to the function's routine.

.if TOS_VERSION < $102

;; Does a call of the AES with the arrays of a program. The counts in the <GemControl> aren't checked against the room
;; in the frame. An answer that is an address is only given for the function 112, `rsrc_gaddr`.
;; In: a7 = the stack, with the return address and the address of the <GemArguments>
;; Uses: d0-d2, a0-a2
.proc HandleGemCall
    .enum Frame
        LOCALS = -$42
        ADDRESSES = -$3E
        ANSWERS = -$36
        WORDS = -$28
        FUNCTION = -8
        WORD_COUNT = -6
        ANSWER_COUNT = -4
        ADDRESS_COUNT = -2
        ARGUMENTS = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w #4,[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [a0],-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::FUNCTION,[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    tst.w [Frame::WORD_COUNT,a6]
    beq CopyAddresses
    move.w [Frame::WORD_COUNT,a6],[a7]
    movea.l #GemArguments::WORDS,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::WORDS,[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    CopyAddresses:
    tst.w [Frame::ADDRESS_COUNT,a6]
    beq DoIt
    move.w [Frame::ADDRESS_COUNT,a6],d0
    lsl.w #1,d0
    move.w d0,[a7]
    movea.l #GemArguments::ADDRESSES,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    move.l a6,-[a7]
    addi.l #Frame::ADDRESSES,[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    DoIt:
    move.l a6,[a7]
    addi.l #Frame::ADDRESSES,[a7]
    move.l a6,-[a7]
    addi.l #Frame::ANSWERS,[a7]
    move.l a6,-[a7]
    addi.l #Frame::WORDS,[a7]
    movea.l #GemArguments::GLOBAL,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    move.w [Frame::FUNCTION,a6],-[a7]
    CallGem RunGemCall
    adda.l #$E,a7
    move.w d0,[Frame::ANSWERS,a6]
    tst.w [Frame::ANSWER_COUNT,a6]
    beq TestAddress
    move.w [Frame::ANSWER_COUNT,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::ANSWERS,[a7]
    movea.l #GemArguments::ANSWERS,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    TestAddress:
    cmpi.w #GET_RESOURCE_CALL,[Frame::FUNCTION,a6]
    bne Return
    movea.l #GemArguments::ANSWERED_ADDRESSES,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    movea.l [0,a0,a1.l],a0
    move.l [FoundResource],[a0]
    Return:
    ReturnGem 0
.endproc

.else

;; Does a call of the AES with the arrays of a program. The counts in the <GemControl> aren't checked against the room
;; in the frame. An answer that is an address is only given for the function 112, `rsrc_gaddr`.
;; In: a7 = the stack, with the return address and the address of the <GemArguments>
;; Uses: d0-d2, a0-a2
.proc HandleGemCall
    .enum Frame
        LOCALS = -$42
        ADDRESSES = -$3E
        ANSWERS = -$36
        WORDS = -$28
        FUNCTION = -8
        WORD_COUNT = -6
        ANSWER_COUNT = -4
        ADDRESS_COUNT = -2
        ARGUMENTS = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w #4,[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [a0],-[a7]
    pea [Frame::FUNCTION,a6]
    CallGem CopyWordsDown
    addq.l #8,a7
    tst.w [Frame::WORD_COUNT,a6]
    beq CopyAddresses
    move.w [Frame::WORD_COUNT,a6],[a7]
    movea.l #GemArguments::WORDS,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    pea [Frame::WORDS,a6]
    CallGem CopyWordsDown
    addq.l #8,a7
    CopyAddresses:
    tst.w [Frame::ADDRESS_COUNT,a6]
    beq DoIt
    .if TOS_VERSION < $200
    clr.w d0
    .endif
    move.w [Frame::ADDRESS_COUNT,a6],d0
    lsl.w #1,d0
    move.w d0,[a7]
    movea.l #GemArguments::ADDRESSES,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    pea [Frame::ADDRESSES,a6]
    CallGem CopyWordsDown
    addq.l #8,a7
    DoIt:
    pea [Frame::ADDRESSES,a6]
    pea [Frame::ANSWERS,a6]
    pea [Frame::WORDS,a6]
    movea.l #GemArguments::GLOBAL,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    move.w [Frame::FUNCTION,a6],-[a7]
    CallNear RunGemCall
    DropArguments $12
    move.w d0,[Frame::ANSWERS,a6]
    tst.w [Frame::ANSWER_COUNT,a6]
    beq TestAddress
    move.w [Frame::ANSWER_COUNT,a6],[a7]
    pea [Frame::ANSWERS,a6]
    movea.l #GemArguments::ANSWERS,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    move.l [0,a0,a1.l],-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    TestAddress:
    cmpi.w #GET_RESOURCE_CALL,[Frame::FUNCTION,a6]
    bne Return
    movea.l #GemArguments::ANSWERED_ADDRESSES,a0
    movea.l [Frame::ARGUMENTS,a6],a1
    movea.l [0,a0,a1.l],a0
    move.l [FoundResource],[a0]
    Return:
    ReturnGem 0
.endproc

.endif
