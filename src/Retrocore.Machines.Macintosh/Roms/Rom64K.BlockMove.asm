; retrocore: style=strict
;; Macintosh 64K ROM: copying bytes ($4033FA-$4034AD)
;;
;; The routine of the BlockMove trap, which the ROM uses all over. It copies longs where it can, and 48 bytes at a time
;; in longer blocks.

;; The bytes that a turn of the loop for <MANY_BYTES> and more copies, 12 registers' worth.
REGISTERS_BYTES = 48

;; From how many bytes on they are copied by way of the registers.
MANY_BYTES = 124

;; The least bytes for the loop with longs.
LONG_BYTES = 4

;; Copies bytes: the BlockMove trap. The two places may have bytes in common: if the new one is after the old one, it
;; starts with the last byte.
;; In: a0 = the bytes, a1 = where to, d0 = how many, a long
;; Out: d0 = changed
;; Keeps: d3-d7, a2-a6
.proc BlockMoveRoutine
    tst.l d0
    beq CopyBytes::Return
    move.l a0,d2
    and.l [Lo3Bytes].w,d2
    move.l a1,d1
    and.l [Lo3Bytes].w,d1
    sub.l d2,d1
    blt HasDirection
    adda.l d0,a0
    adda.l d0,a1

    ; With an odd distance between the two, longs can't be used. D1 keeps its sign.
    HasDirection:
    lsr.w #1,d1
    bcc CopyLongs
    CopyByBytes:
    tst.l d1
    bpl CopyBytesDown
.endproc

;; Copies bytes one at a time, from the first on, for <BlockMoveRoutine>.
;; In: a0 = the bytes, a1 = where to, d0 = how many
;; Out: d0 = 0, a0 = after the bytes, a1 = after their copy
;; Keeps: d1-d7, a2-a6
.proc CopyBytes
    Next:
    move.b [a0]+,[a1]+
    subq.l #1,d0
    bne Next
    Return:
    rts
.endproc

;; Copies bytes one at a time, from the last on, for <BlockMoveRoutine>.
;; In: a0 = after the bytes, a1 = after where to, d0 = how many
;; Out: d0 = 0, a0 = the bytes, a1 = their copy
;; Keeps: d1-d7, a2-a6
.proc CopyBytesDown
    Next:
    move.b -[a0],-[a1]
    subq.l #1,d0
    bne Next
    rts
.endproc

;; Copies bytes for <BlockMoveRoutine> whose two places are an even distance apart.
;; In: d1 = below 0 to start with the first, or else to start with the last, d0 = how many, a0 = the bytes, or after
;;   them to start with the last, a1 = where to, in the same way
;; Out: d0 = changed
;; Keeps: d3-d7, a2-a6
.proc CopyLongs
    ; Has them start at an even address.
    move.w a0,d2
    lsr.w #1,d2
    bcc IsEven
    tst.l d1
    bpl OneDown
    move.b [a0]+,[a1]+
    bra OneDone
    OneDown:
    move.b -[a0],-[a1]
    OneDone:
    subq.l #1,d0
    IsEven:
    moveq #MANY_BYTES,d2
    cmp.l d2,d0
    bcs UseLongs
    bsr CopyMany
    UseLongs:
    cmpi.w #LONG_BYTES,d0
    blt Rest
    move.w d0,d2
    lsr.w #2,d2
    subq.w #1,d2
    tst.l d1
    bmi NextUp
    NextDown:
    move.l -[a0],-[a1]
    dbf d2,NextDown
    bra Rest
    NextUp:
    move.l [a0]+,[a1]+
    dbf d2,NextUp
    Rest:
    moveq #LONG_BYTES - 1,d2
    and.l d2,d0
    bne BlockMoveRoutine::CopyByBytes
    rts
.endproc

;; Copies as many times 48 bytes as there are, by way of the registers.
;; In: d1 = below 0 to start with the first, or else to start with the last, d0 = how many, a0 and a1 = as for
;;   <CopyLongs>
;; Out: d0 = how many are left, a word, a0-a1 = after what was copied, d2 = changed
;; Keeps: d1, d3-d7, a2-a6
.proc CopyMany
    movem.l d1/d3-d7/a2-a6,-[a7]
    move.w #REGISTERS_BYTES,-[a7]
    divu [a7],d0
    subq.w #1,d0
    tst.l d1
    bmi Upward

    ; Saving registers to the 68000's memory has only a form that goes down, and reading them only one that goes up.
    suba.w [a7],a0
    NextDown:
    movem.l [a0]+,d1-d7/a2-a6
    movem.l d1-d7/a2-a6,-[a1]
    suba.w #2 * REGISTERS_BYTES,a0
    dbf d0,NextDown
    adda.w [a7],a0
    bra Done
    Upward:
    adda.w [a7],a1
    NextUp:
    movem.l [a0]+,d1-d7/a2-a6
    movem.l d1-d7/a2-a6,-[a1]
    adda.w #2 * REGISTERS_BYTES,a1
    dbf d0,NextUp
    suba.w [a7],a1
    Done:
    addq.l #2,a7
    movem.l [a7]+,d1/d3-d7/a2-a6
    swap d0
    rts
.endproc
