; retrocore: style=strict
;; Macintosh 64K ROM: calls that change blocks of data ($40EE32-$40EF29)
;;
;; <MungerRoutine> finds and replaces bytes in a block. The routines from <HandToHandRoutine> to <PtrAndHandRoutine>
;; copy blocks and add to them, and get their parameters in registers, as calls of the Operating System do.
;;
;; *Inside Macintosh*, Volumes I and II (INSIDEMAC1, INSIDEMAC2), list the calls.

;; The parameters of <MungerRoutine>, from A6.
.enum MungerCall
    ;; How many bytes to put in.
    NEW_BYTES = 8
    ;; The address of those, or 0 to only find.
    NEW = 12
    ;; How many bytes to find, or less than 0 for all that follow.
    OLD_BYTES = 16
    ;; The address of those, or 0 to take whatever is there.
    OLD = 20
    ;; Where to start.
    START = 24
    ;; The block's handle.
    BLOCK = 28
    ;; The result of <MungerRoutine>, a long.
    RESULT = 32
.endenum

;; Finds bytes in a block, and replaces them: the Munger trap. The block becomes longer or shorter.
;; In: 4(a7) = how many bytes to put in, 8(a7) = their address, or 0 to only find, 12(a7) = how many bytes to find, or
;;   less than 0 for all that follow, 16(a7) = their address, or 0 to take what is at the start, 20(a7) = where to
;;   start, 24(a7) = the block's handle
;; Out: a7 = without the parameters, (a7) = the place where the bytes were, which is where the new ones start, or less
;;   than 0 if they weren't found, a long that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc MungerRoutine
    link a6,#0
    movem.l d2-d7/a2-a4,-[a7]
    movea.l [MungerCall::BLOCK,a6],a2
    movea.l a2,a0
    Trap GetHandleSize
    move.l d0,d5 ; how many bytes the block has
    move.l [MungerCall::START,a6],d2
    movea.l [MungerCall::OLD,a6],a3
    movea.l [MungerCall::NEW,a6],a4
    move.l [MungerCall::OLD_BYTES,a6],d3
    beq Insert
    bpl OldKnown
    TakeRest:
    move.l d5,d3
    sub.l d2,d3

    ; If fewer bytes follow than those to find, they have to be the same as the first of those. More
    ; than the whole block has are never found.
    OldKnown:
    move.l d5,d0
    sub.l d3,d0
    blt NotFound
    sub.l d2,d0
    blt TakeRest
    move.l a3,d0
    beq RemoveOld
    move.l [a2],d6
    move.l d5,d7
    add.l d6,d7
    add.l d2,d6
    TryPlace:
    move.l d3,d1
    movea.l d6,a0
    movea.l a3,a1
    CompareNext:
    cmp.l d6,d7
    bcs NotFound
    cmpm.b [a0]+,[a1]+
    bne NextPlace
    subq.l #1,d1
    bne CompareNext
    move.l d6,d2
    sub.l [a2],d2
    bra Found
    NextPlace:
    addq.l #1,d6
    bra TryPlace
    NotFound:
    moveq #-1,d2
    bra Done
    Found:
    move.l a4,d0
    beq Done

    ; What follows the old bytes moves down over them.
    RemoveOld:
    move.l d5,d0
    sub.l d3,d0
    move.l d0,d5
    sub.l d2,d0
    movea.l [a2],a1
    adda.l d2,a1
    movea.l a1,a0
    adda.l d3,a0
    Trap BlockMove
    movea.l a2,a0
    move.l d5,d0
    Trap SetHandleSize

    ; What is there now moves up, and the new bytes go in.
    Insert:
    move.l [MungerCall::NEW_BYTES,a6],d4
    beq Done
    move.l d5,d0
    add.l d4,d0
    movea.l a2,a0
    Trap SetHandleSize
    bne Done
    movea.l [a2],a1
    adda.l d2,a1
    movea.l a1,a0
    adda.l d4,a1
    move.l d5,d0
    sub.l d2,d0
    Trap BlockMove
    movea.l [a2],a1
    adda.l d2,a1
    movea.l a4,a0
    move.l d4,d0
    Trap BlockMove
    Done:
    move.l d2,[MungerCall::RESULT,a6]
    movem.l [a7]+,d2-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0018,a7
    jmp [a0]
.endproc

;; Copies a block: the HandToHand trap.
;; In: a0 = the block's handle
;; Out: a0 = the copy's handle, d0 = 0 or an error, d1 = the block's length, a1 = changed, d2 = changed
;; Keeps: d3-d7, a2-a6
.proc HandToHandRoutine
    movea.l a0,a1
    Trap GetHandleSize
    move.l d0,d1
    Trap NewHandle
    movea.l [a1],a1
    bra PtrToHandRoutine::CopyIfMade
.endproc

;; Copies bytes to a block that exists: the PtrToXHand trap.
;; In: a0 = the bytes, d0 = how many, a long, a1 = the block's handle
;; Out: a0 = the block's handle, d0 = 0 or an error, d1 = how many, a1 = changed, d2 = changed
;; Keeps: d3-d7, a2-a6
.proc PtrToXHandRoutine
    exg a0,a1
    move.l d0,d1
    Trap SetHandleSize
    bra PtrToHandRoutine::CopyIfMade
.endproc

;; Copies bytes to a new block: the PtrToHand trap.
;; In: a0 = the bytes, d0 = how many, a long
;; Out: a0 = the new block's handle, d0 = 0 or an error, d1 = how many, a1 = changed, d2 = changed
;; Keeps: d3-d7, a2-a6
.proc PtrToHandRoutine
    movea.l a0,a1
    move.l d0,d1
    Trap NewHandle

    ;; Copies bytes to a block's start, if the block could be made.
    ;; In: zero = set if it was made, a0 = its handle, a1 = the bytes, d1 = how many
    CopyIfMade:
    bne Done
    moveq #0,d2

    ;; Copies them to a place in it.
    ;; In: d2 = the place, a long
    CopyAfter:
    move.l a0,-[a7]
    movea.l [a0],a0
    adda.l d2,a0
    exg a0,a1
    move.l d1,d0
    Trap BlockMove
    movea.l [a7]+,a0
    Done:
    rts
.endproc

;; Adds a block's bytes to the end of another block: the HandAndHand trap. It goes on into <PtrAndHandRoutine>.
;; In: a0 = the first block's handle, a1 = the other block's handle
;; Out: a0 = the other block's handle, d0 = 0 or an error, d1 = the first one's length, d2 = the other one's length
;;   before, a1 = changed
;; Keeps: d3-d7, a2-a6
.proc HandAndHand
    Trap GetHandleSize
    movea.l [a0],a0
.endproc

;; Adds bytes to the end of a block: the PtrAndHand trap.
;; In: a0 = the bytes, d0 = how many, a long, a1 = the block's handle
;; Out: a0 = the block's handle, d0 = 0 or an error, d1 = how many, d2 = the block's length before, a1 = changed
;; Keeps: d3-d7, a2-a6
.proc PtrAndHandRoutine
    move.l d0,d1
    exg a1,a0
    Trap GetHandleSize
    move.l d0,d2
    add.l d1,d0
    Trap SetHandleSize
    bne PtrToHandRoutine::Done
    bra PtrToHandRoutine::CopyAfter
.endproc
