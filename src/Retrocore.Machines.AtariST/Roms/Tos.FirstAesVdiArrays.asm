; retrocore: style=strict
;; TOS 1.00: THE ARRAYS OF THE AES'S CALLS OF THE VDI
;;
;; The routine that calls the VDI for the AES of TOS 1.00, and those that tell it in <VdiArrays> where the arrays for
;; the call are.

;; Calls the VDI with what is in its arrays.
;; Uses: d0-d2, a0-a2
.proc RunVdiCall
    move.l #VdiControl,[VdiArrays]
    move.l #VdiArrays,d1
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
        FACTOR = 8
        NUMBER = $A
        DIVISOR = $C
    .endenum
    link a6,#0
    move.w [Frame::NUMBER,a6],d0
    asl.w #1,d0
    muls [Frame::FACTOR,a6],d0
    divs [Frame::DIVISOR,a6],d0
    bmi IsNegative
    addq.w #1,d0
    bra HalveIt
    IsNegative:
    subq.w #1,d0
    HalveIt:
    asr.w #1,d0
    unlk a6
    rts
.endproc

;; <ScaleRounded> for numbers without a sign. Nothing calls it.
;; In: a7 = the stack, with the return address, the factor, the number and the divisor, words
;; Out: d0 = the result
.proc ScalePositive
    .enum Frame
        FACTOR = 8
        NUMBER = $A
        DIVISOR = $C
    .endenum
    link a6,#0
    move.w [Frame::NUMBER,a6],d0
    asl.w #1,d0
    mulu [Frame::FACTOR,a6],d0
    divu [Frame::DIVISOR,a6],d0
    addq.w #1,d0
    asr.w #1,d0
    unlk a6
    rts
.endproc

;; Sets the address of the points that a VDI call takes.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiPoints
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    move.l [Frame::ADDRESS,a6],[VdiArrays + ArrayAddresses::POINTS]
    unlk a6
    rts
.endproc

;; Sets the address of the words that a VDI call takes.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiWords
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    move.l [Frame::ADDRESS,a6],[VdiArrays + ArrayAddresses::WORDS]
    unlk a6
    rts
.endproc

;; Sets the address for the points that a VDI call answers with.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiAnsweredPoints
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    move.l [Frame::ADDRESS,a6],[VdiArrays + ArrayAddresses::ANSWERED_POINTS]
    unlk a6
    rts
.endproc

;; Sets the address for the words that a VDI call answers with.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiAnswers
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    move.l [Frame::ADDRESS,a6],[VdiArrays + ArrayAddresses::ANSWERS]
    unlk a6
    rts
.endproc

;; Sets the first of the two addresses that a VDI call can take in <VdiControl>: the form to copy from.
;; In: a7 = the stack, with the return address and the address
.proc SetFirstVdiAddress
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    move.l [Frame::ADDRESS,a6],[VdiControl + ControlArray::FIRST]
    unlk a6
    rts
.endproc

;; Sets the second of the two addresses that a VDI call can take in <VdiControl>: the form to copy to.
;; In: a7 = the stack, with the return address and the address
.proc SetSecondVdiAddress
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    move.l [Frame::ADDRESS,a6],[VdiControl + ControlArray::SECOND]
    unlk a6
    rts
.endproc

;; Sets the address of a routine for a VDI call: the same as <SetFirstVdiAddress>.
;; In: a7 = the stack, with the return address and the address
.proc SetVdiRoutineAddress
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    move.l [Frame::ADDRESS,a6],[VdiControl + ControlArray::FIRST]
    unlk a6
    rts
.endproc

;; Tells the second of the two addresses in <VdiControl>, which some VDI calls answer with.
;; In: a7 = the stack, with the return address and the address for the long
;; Uses: a0
.proc GetSecondVdiAddress
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    movea.l [Frame::ADDRESS,a6],a0
    move.l [VdiControl + ControlArray::SECOND],[a0]
    unlk a6
    rts
.endproc
