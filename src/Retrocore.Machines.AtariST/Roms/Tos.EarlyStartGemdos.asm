; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE START OF GEMDOS
;;
;; What gives GEMDOS its buffers and sets its vectors. Tos.asm describes the system as a whole.

;; Starts GEMDOS: gives it its four buffers, for the BIOS too, and sets its vectors. The current drive is the start
;; disk's.
.proc StartGemdos
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS

    ; Two lists of two buffers each, all empty.
    move.l #TableBuffers2,[TableBuffers]
    move.l #FileBuffers2,[FileBuffers]
    move.w #NO_DRIVE,[TableBuffers + SectorBuffer::DRIVE]
    move.w #NO_DRIVE,[TableBuffers2 + SectorBuffer::DRIVE]
    move.w #NO_DRIVE,[FileBuffers + SectorBuffer::DRIVE]
    move.w #NO_DRIVE,[FileBuffers2 + SectorBuffer::DRIVE]
    move.l #TableBuffer,[TableBuffers + SectorBuffer::BYTES]
    move.l #TableBuffer2,[TableBuffers2 + SectorBuffer::BYTES]
    move.l #FileBuffer,[FileBuffers + SectorBuffer::BYTES]
    move.l #FileBuffer2,[FileBuffers2 + SectorBuffer::BYTES]
    move.l #TableBuffers,[_bufl]
    move.l #FileBuffers,[_bufl + 4]
    jsr [InstallTraps]
    move.w [_bootdev],[a7]
    jsr [SetDrive]
    unlk a6
    rts
.endproc

;; Multiplies two longs, for the compiler's code.
;; In: a7 = the stack, with the return address and the two factors, longs with signs, whose signs are lost
;; Out: d0 = the product's low long
;; Uses: d1-d2
.proc MultiplyLongs
    .enum Frame
        PRODUCT = -4
        FIRST = 8
        SECOND = $C
    .endenum
    link a6,#-4

    ; D2 counts the negative factors.
    clr.w d2
    tst.l [Frame::FIRST,a6]
    bge TestSecond
    neg.l [Frame::FIRST,a6]
    addq.w #1,d2
    TestSecond:
    tst.l [Frame::SECOND,a6]
    bge Multiply
    neg.l [Frame::SECOND,a6]
    addq.w #1,d2
    Multiply:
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
