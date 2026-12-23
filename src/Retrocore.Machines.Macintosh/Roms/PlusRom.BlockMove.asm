; retrocore: style=strict
;; Macintosh Plus and SE ROMs: copying bytes ($410CC0-$410F2F and $40B28C-$40B4FB)
;;
;; The routine of the BlockMove trap, which the ROM uses all over. It copies longs where it can, and 48 bytes at a time
;; in longer blocks. The bytes that are left at the end go through a jump into a row of instructions, which there is one
;; of for each number of longs, with a word, a byte or both after it.

;; The bytes that a turn of the loop for <MANY_BYTES> and more copies, 12 registers' worth.
REGISTERS_BYTES = 48

;; The bytes that a turn of the loop with longs copies.
LONGS_BYTES = 32

;; From how many bytes on, besides <LONGS_BYTES>, they are copied by way of the registers.
MANY_BYTES = 160

;; Copies bytes: the BlockMove trap. The two places may have bytes in common: if the new one is after the old one, it
;; starts with the last byte.
;; In: a0 = the bytes, a1 = where to, d0 = how many, a long. Nothing is copied for less than 1.
;; Out: d0 = 0
;; Keeps: d3-d7, a2-a6
.proc BlockMoveRoutine
    tst.l d0
    ble CopyBytes::Return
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
    tst.l d1
    bpl CopyBytesDown
.endproc

;; Copies bytes one at a time, from the first on, for <BlockMoveRoutine>.
;; In: a0 = the bytes, a1 = where to, d0 = how many
;; Out: d0 = 0, a0 = after the bytes, a1 = after their copy
;; Keeps: d1-d7, a2-a6
.proc CopyBytes
    Next:
    subq.l #8,d0
    ble Rest
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    bra Next

    ; Skips as many of the last 8 instructions as there are bytes too many.
    Rest:
    neg.w d0
    add.w d0,d0
    jmp [LastEight,pc,d0.w]
    LastEight:
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    Return:
    moveq #0,d0
    rts
.endproc

;; Copies bytes one at a time, from the last on, for <BlockMoveRoutine>.
;; In: a0 = after the bytes, a1 = after where to, d0 = how many
;; Out: d0 = 0, a0 = the bytes, a1 = their copy
;; Keeps: d1-d7, a2-a6
.proc CopyBytesDown
    Next:
    subq.l #8,d0
    ble Rest
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    bra Next
    Rest:
    neg.w d0
    add.w d0,d0
    jmp [LastEight,pc,d0.w]
    LastEight:
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    move.b -[a0],-[a1]
    moveq #0,d0
    rts
.endproc

;; Copies bytes for <BlockMoveRoutine> whose two places are an even distance apart.
;; In: d1 = below 0 to start with the first, or else to start with the last, d0 = how many, a0 = the bytes, or after
;;   them to start with the last, a1 = where to, in the same way
;; Out: d0 = 0
;; Keeps: d3-d7, a2-a6
.proc CopyLongs
    move.w a0,d2
    tst.l d1
    bpl.w CopyLongsDown

    ; Has them start at an even address.
    lsr.w #1,d2
    bcc IsEven
    move.b [a0]+,[a1]+
    subq.l #1,d0
    IsEven:
    subi.l #LONGS_BYTES,d0
    bmi Last
    cmpi.l #MANY_BYTES,d0
    blt NextLongs
    movem.l d3-d7/a2-a6,-[a7]
    subi.l #REGISTERS_BYTES,d0

    ; Saving registers to the 68000's memory has only a form that goes down, so A1 is ahead by one turn.
    adda.w #REGISTERS_BYTES,a1
    NextMany:
    movem.l [a0]+,d1-d7/a2-a6
    movem.l d1-d7/a2-a6,-[a1]
    adda.w #2 * REGISTERS_BYTES,a1
    subi.l #REGISTERS_BYTES,d0
    bgt NextMany
    suba.w #REGISTERS_BYTES,a1
    addi.w #REGISTERS_BYTES,d0
    movem.l [a7]+,d3-d7/a2-a6
    NextLongs:
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    subi.w #LONGS_BYTES,d0
    bge NextLongs

    ; What is left, less 32, in D0: an instruction of the table for each number from 0 on, which ends where D0 is 0.
    Last:
    add.w d0,d0
    jmp [Bytes30,pc,d0.w]
    Bytes28:
    move.l [a0]+,[a1]+
    Bytes24:
    move.l [a0]+,[a1]+
    Bytes20:
    move.l [a0]+,[a1]+
    Bytes16:
    move.l [a0]+,[a1]+
    Bytes12:
    move.l [a0]+,[a1]+
    Bytes8:
    move.l [a0]+,[a1]+
    Bytes4:
    move.l [a0]+,[a1]+
    Bytes0:
    moveq #0,d0
    rts
    Jumps:
    bra Bytes0
    bra Bytes1
    bra Bytes2
    bra Bytes3
    bra Bytes4
    bra Bytes5
    bra Bytes6
    bra Bytes7
    bra Bytes8
    bra Bytes9
    bra Bytes10
    bra Bytes11
    bra Bytes12
    bra Bytes13
    bra Bytes14
    bra Bytes15
    bra Bytes16
    bra Bytes17
    bra Bytes18
    bra Bytes19
    bra Bytes20
    bra Bytes21
    bra Bytes22
    bra Bytes23
    bra Bytes24
    bra Bytes25
    bra Bytes26
    bra Bytes27
    bra Bytes28
    bra Bytes29
    bra Bytes30
    bra Bytes31
    Bytes30:
    move.l [a0]+,[a1]+
    Bytes26:
    move.l [a0]+,[a1]+
    Bytes22:
    move.l [a0]+,[a1]+
    Bytes18:
    move.l [a0]+,[a1]+
    Bytes14:
    move.l [a0]+,[a1]+
    Bytes10:
    move.l [a0]+,[a1]+
    Bytes6:
    move.l [a0]+,[a1]+
    Bytes2:
    move.w [a0]+,[a1]+
    moveq #0,d0
    rts
    Bytes31:
    move.l [a0]+,[a1]+
    Bytes27:
    move.l [a0]+,[a1]+
    Bytes23:
    move.l [a0]+,[a1]+
    Bytes19:
    move.l [a0]+,[a1]+
    Bytes15:
    move.l [a0]+,[a1]+
    Bytes11:
    move.l [a0]+,[a1]+
    Bytes7:
    move.l [a0]+,[a1]+
    Bytes3:
    move.w [a0]+,[a1]+
    Bytes1:
    move.b [a0]+,[a1]+
    moveq #0,d0
    rts
    Bytes29:
    move.l [a0]+,[a1]+
    Bytes25:
    move.l [a0]+,[a1]+
    Bytes21:
    move.l [a0]+,[a1]+
    Bytes17:
    move.l [a0]+,[a1]+
    Bytes13:
    move.l [a0]+,[a1]+
    Bytes9:
    move.l [a0]+,[a1]+
    Bytes5:
    move.l [a0]+,[a1]+
    move.b [a0]+,[a1]+
    moveq #0,d0
    rts
.endproc

;; Does the work of <CopyLongs> from the last byte on.
;; In: d2 = the low word of a0, a0 = after the bytes, a1 = after where to, d0 = how many
;; Out: d0 = 0
;; Keeps: d3-d7, a2-a6
.proc CopyLongsDown
    lsr.w #1,d2
    bcc IsEven
    move.b -[a0],-[a1]
    subq.l #1,d0
    IsEven:
    subi.l #LONGS_BYTES,d0
    bmi Last
    cmpi.l #MANY_BYTES,d0
    blt NextLongs
    movem.l d3-d7/a2-a6,-[a7]
    subi.l #REGISTERS_BYTES,d0
    suba.w #REGISTERS_BYTES,a0
    NextMany:
    movem.l [a0]+,d1-d7/a2-a6
    movem.l d1-d7/a2-a6,-[a1]
    suba.w #2 * REGISTERS_BYTES,a0
    subi.l #REGISTERS_BYTES,d0
    bgt NextMany
    adda.w #REGISTERS_BYTES,a0
    addi.w #REGISTERS_BYTES,d0
    movem.l [a7]+,d3-d7/a2-a6
    NextLongs:
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    move.l -[a0],-[a1]
    subi.w #LONGS_BYTES,d0
    bge NextLongs
    Last:
    add.w d0,d0
    jmp [Bytes30,pc,d0.w]
    Bytes28:
    move.l -[a0],-[a1]
    Bytes24:
    move.l -[a0],-[a1]
    Bytes20:
    move.l -[a0],-[a1]
    Bytes16:
    move.l -[a0],-[a1]
    Bytes12:
    move.l -[a0],-[a1]
    Bytes8:
    move.l -[a0],-[a1]
    Bytes4:
    move.l -[a0],-[a1]
    Bytes0:
    moveq #0,d0
    rts
    Jumps:
    bra Bytes0
    bra Bytes1
    bra Bytes2
    bra Bytes3
    bra Bytes4
    bra Bytes5
    bra Bytes6
    bra Bytes7
    bra Bytes8
    bra Bytes9
    bra Bytes10
    bra Bytes11
    bra Bytes12
    bra Bytes13
    bra Bytes14
    bra Bytes15
    bra Bytes16
    bra Bytes17
    bra Bytes18
    bra Bytes19
    bra Bytes20
    bra Bytes21
    bra Bytes22
    bra Bytes23
    bra Bytes24
    bra Bytes25
    bra Bytes26
    bra Bytes27
    bra Bytes28
    bra Bytes29
    bra Bytes30
    bra Bytes31
    Bytes30:
    move.l -[a0],-[a1]
    Bytes26:
    move.l -[a0],-[a1]
    Bytes22:
    move.l -[a0],-[a1]
    Bytes18:
    move.l -[a0],-[a1]
    Bytes14:
    move.l -[a0],-[a1]
    Bytes10:
    move.l -[a0],-[a1]
    Bytes6:
    move.l -[a0],-[a1]
    Bytes2:
    move.w -[a0],-[a1]
    moveq #0,d0
    rts
    Bytes31:
    move.l -[a0],-[a1]
    Bytes27:
    move.l -[a0],-[a1]
    Bytes23:
    move.l -[a0],-[a1]
    Bytes19:
    move.l -[a0],-[a1]
    Bytes15:
    move.l -[a0],-[a1]
    Bytes11:
    move.l -[a0],-[a1]
    Bytes7:
    move.l -[a0],-[a1]
    Bytes3:
    move.w -[a0],-[a1]
    Bytes1:
    move.b -[a0],-[a1]
    moveq #0,d0
    rts
    Bytes29:
    move.l -[a0],-[a1]
    Bytes25:
    move.l -[a0],-[a1]
    Bytes21:
    move.l -[a0],-[a1]
    Bytes17:
    move.l -[a0],-[a1]
    Bytes13:
    move.l -[a0],-[a1]
    Bytes9:
    move.l -[a0],-[a1]
    Bytes5:
    move.l -[a0],-[a1]
    move.b -[a0],-[a1]
    moveq #0,d0
    rts
.endproc
