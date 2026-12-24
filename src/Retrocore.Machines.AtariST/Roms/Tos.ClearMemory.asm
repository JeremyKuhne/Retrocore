; retrocore: style=strict
;; TOS: CLEARING MEMORY
;;
;; The routine that sets a range of memory to 0. Tos.asm describes the system as a whole.

;; Clears memory, 256 bytes at a time but for the ends.
;; Uses: d0-d2, a0-a2
.proc ClearMemory
    .enum Frame
        START = 4
        END = 8
    .endenum
    movea.l [Frame::START,a7],a0
    movea.l [Frame::END,a7],a1
    movem.l d3-d7/a3,-[a7]
    moveq #0,d1
    moveq #0,d2
    moveq #0,d3
    moveq #0,d4
    moveq #0,d5
    moveq #0,d6
    moveq #0,d7
    movea.w d7,a3
    move.l a0,d0
    btst #0,d0
    beq IsEven
    move.b d1,[a0]+
    IsEven:
    move.l a1,d0
    sub.l a0,d0
    and.l #$FFFFFF00,d0
    beq NextByte
    lea [0,a0,d0.l],a0
    movea.l a0,a2
    lsr.l #8,d0
    NextBlock:
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    subq.l #1,d0
    bne NextBlock
    NextByte:
    cmpa.l a0,a1
    beq Done
    move.b d1,[a0]+
    bra NextByte
    Done:
    movem.l [a7]+,d3-d7/a3
    rts
.endproc
