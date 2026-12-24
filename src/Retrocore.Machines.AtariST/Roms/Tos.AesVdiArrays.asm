; retrocore: style=strict
;; TOS: THE ARRAYS FOR THE VDI
;;
;; The arrays that the AES and the Desktop call the VDI with. Tos.asm describes the system as a whole.

;; Calls the VDI with what is in its arrays.
;; Uses: d0-d2, a0-a2
.proc RunVdiCall
    lea [VdiArrays],a0
    move.l #VdiControl,[a0]
    move.l a0,d1
    moveq #VDI_CALL,d0
    trap #2
    rts
.endproc

;; Multiplies two numbers, and divides the product by a third one. The quotient is rounded. From -1 on down, it always
;; goes to the next number further from 0, even from a whole one: -1 comes out as -2.
;; In: a7 = the stack, with the return address, the two numbers and the divisor, three words
;; Out: d0 = the quotient, a word
.proc ScaleRounded
    .enum Frame
        FIRST = 4
        SECOND = 6
        DIVISOR = 8
    .endenum
    move.w [Frame::SECOND,a7],d0
    add.w d0,d0
    muls [Frame::FIRST,a7],d0
    divs [Frame::DIVISOR,a7],d0
    bmi IsNegative
    addq.w #1,d0
    asr.w #1,d0
    rts
    IsNegative:
    subq.w #1,d0
    asr.w #1,d0
    rts
.endproc

.if TOS_VERSION < $104
;; <ScaleRounded> for numbers without a sign. Nothing calls it.
;; In: a7 = the stack, with the return address, the factor, the number and the divisor, words
;; Out: d0 = the result
.proc ScalePositive
    move.w [6,a7],d0
    add.w d0,d0
    mulu [4,a7],d0
    divu [8,a7],d0
    addq.w #1,d0
    asr.w #1,d0
    rts
.endproc
.endif

;; Sets the address of the points that a VDI call takes. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiPoints
    .enum Frame
        ADDRESS = 4
    .endenum
    move.l [Frame::ADDRESS,a7],[VdiArrays + ArrayAddresses::POINTS]
    rts
.endproc

;; Sets the address of the words that a VDI call takes. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiWords
    .enum Frame
        ADDRESS = 4
    .endenum
    move.l [Frame::ADDRESS,a7],[VdiArrays + ArrayAddresses::WORDS]
    rts
.endproc

;; Sets the address for the points that a VDI call answers with. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiAnsweredPoints
    .enum Frame
        ADDRESS = 4
    .endenum
    move.l [Frame::ADDRESS,a7],[VdiArrays + ArrayAddresses::ANSWERED_POINTS]
    rts
.endproc

;; Sets the address for the words that a VDI call answers with. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiAnswers
    .enum Frame
        ADDRESS = 4
    .endenum
    move.l [Frame::ADDRESS,a7],[VdiArrays + ArrayAddresses::ANSWERS]
    rts
.endproc

;; Sets the first of the two addresses that a VDI call can take in <VdiControl>.
;; In: a7 = the stack, with the return address and the address
.proc SetFirstVdiAddress
    .enum Frame
        ADDRESS = 4
    .endenum
    move.l [Frame::ADDRESS,a7],[VdiControl + ControlArray::FIRST]
    rts
.endproc

;; Sets the second of the two addresses that a VDI call can take in <VdiControl>. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
.proc SetSecondVdiAddress
    .enum Frame
        ADDRESS = 4
    .endenum
    move.l [Frame::ADDRESS,a7],[VdiControl + ControlArray::SECOND]
    rts
.endproc

;; Tells the second of the two addresses in <VdiControl>, which some VDI calls answer with.
;; In: a7 = the stack, with the return address and the address for the long
;; Uses: a0
.proc GetSecondVdiAddress
    .enum Frame
        ANSWER = 4
    .endenum
    movea.l [Frame::ANSWER,a7],a0
    move.l [VdiControl + ControlArray::SECOND],[a0]
    rts
.endproc
