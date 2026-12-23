; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's mapping of points from a rectangle to another ($40B136-$40B249)
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls. <MapCall> has their parameters.

;; Scales a size, a point, by the sizes of two rectangles, and rounds it: the ScalePt trap. A size of 0 or less becomes
;; 0, and any other at least 1, but where the two rectangles are as high, or as wide, nothing changes.
;; In: 4(a7) = the rectangle to scale to, 8(a7) = the one to scale from, 12(a7) = the size's address, where the result
;;   goes
;; Out: a7 = after the three
;; Keeps: d0-d7, a1-a6
.proc ScalePt
    link a6,#0
    movem.l d0-d6/a0-a2,-[a7]
    movea.l [MapCall::SHAPE,a6],a0 ; the size
    movea.l [MapCall::FROM,a6],a1
    movea.l [MapCall::TO,a6],a2
    bsr ScaleOne
    addq.w #2,a0
    addq.w #2,a1
    addq.w #2,a2
    bsr ScaleOne
    movem.l [a7]+,d0-d6/a0-a2
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]

    ; The height, or the width with the addresses 2 more.
    ScaleOne:
    move.w [Rectangle::BOTTOM,a1],d3
    sub.w [a1],d3
    move.w [Rectangle::BOTTOM,a2],d2
    sub.w [a2],d2
    cmp.w d2,d3
    beq Return
    move.w d3,d1
    lsr.w #1,d1
    ext.l d1
    move.w [a0],d0
    bgt Scale
    clr.w [a0]
    rts
    Scale:
    mulu d2,d0
    add.l d1,d0
    divu d3,d0
    bne Scaled
    moveq #1,d0
    Scaled:
    move.w d0,[a0]
    Return:
    rts
.endproc

;; Maps a point from a rectangle to another: the MapPt trap.
;; In: 4(a7) = the rectangle to map to, 8(a7) = the one to map from, 12(a7) = the point's address, where the result goes
;; Out: a7 = after the three
;; Keeps: d0-d7, a1-a6
.proc MapPt
    link a6,#0
    movem.l d0-d6/a0-a2,-[a7]
    movea.l [MapCall::SHAPE,a6],a0 ; the point
    movea.l [MapCall::FROM,a6],a1
    movea.l [MapCall::TO,a6],a2
    bsr MapOne
    addq.w #2,a0
    addq.w #2,a1
    addq.w #2,a2
    bsr MapOne
    movem.l [a7]+,d0-d6/a0-a2
    unlk a6
    movea.l [a7]+,a0
    adda.w #$000C,a7
    jmp [a0]

    ; The line, or the column with the addresses 2 more.
    MapOne:
    move.w [a1],d2
    move.w [Rectangle::BOTTOM,a1],d3
    sub.w d2,d3
    move.w [a2],d4
    move.w [Rectangle::BOTTOM,a2],d5
    sub.w d4,d5
    move.w [a0],d0
    sub.w d2,d0
    cmp.w d3,d5
    beq Move
    move.w d3,d1
    lsr.w #1,d1
    ext.l d1
    move.w d0,d2
    bpl Scale
    neg.w d0
    Scale:
    mulu d5,d0
    add.l d1,d0
    divu d3,d0
    tst.w d2
    bpl Move
    neg.w d0
    Move:
    add.w d4,d0
    move.w d0,[a0]
    rts
.endproc

;; Maps a rectangle from another one to a third: the MapRect trap.
;; In: 4(a7) = the rectangle to map to, 8(a7) = the one to map from, 12(a7) = the rectangle to map, where the result
;;   goes
;; Out: a7 = after the three
;; Keeps: d0-d7, a1-a6
.proc MapRect
    move.l [12,a7],-[a7]
    move.l [12,a7],-[a7]
    move.l [12,a7],-[a7]
    jsr [MapPt,pc] ; the top left point
    addq.l #4,[12,a7]
    jmp [MapPt,pc] ; and the bottom right one
.endproc

;; Makes a block, or stops the system if there is no memory for it.
;; In: 4(a7) = how many bytes, a word
;; Out: a7 = after the word, (a7) = a handle to it, in place of a long the caller put before the word
;; Keeps: d3-d7, a2-a6
.proc NewBlock
    moveq #0,d0
    movea.l [a7]+,a1
    move.w [a7]+,d0
    Trap NewHandle
    bne NoMemory
    move.l a0,[a7]
    jmp [a1]
    NoMemory:
    moveq #OUT_OF_MEMORY_ERROR,d0
    Trap SysError
    Trap Debugger
.endproc

;; Changes a block's size, or stops the system if there is no memory for it.
;; In: 4(a7) = how many bytes, a word, 6(a7) = a handle to it
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc SetBlockSize
    moveq #0,d0
    movea.l [a7]+,a1
    move.w [a7]+,d0
    movea.l [a7]+,a0
    Trap SetHandleSize
    bne NewBlock::NoMemory
    jmp [a1]
.endproc

;; Frees a block.
;; In: 4(a7) = a handle to it
;; Out: a7 = after the handle, d0 = the error, 0 if there is none
;; Keeps: d3-d7, a2-a6
.proc DisposeBlock
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    Trap DisposHandle
    jmp [a1]
.endproc

;; Keeps a block from being moved, by the highest bit of its master pointer.
;; In: 4(a7) = a handle to it
;; Out: a7 = after the handle, a0 = the handle
;; Keeps: d0-d7, a1-a6
.proc LockBlock
    movea.l [4,a7],a0
    bset #7,[a0]
    move.l [a7]+,[a7]
    rts
.endproc

;; Lets a block be moved again.
;; In: 4(a7) = a handle to it
;; Out: a7 = after the handle, a0 = the handle
;; Keeps: d0-d7, a1-a6
.proc UnlockBlock
    movea.l [4,a7],a0
    bclr #7,[a0]
    move.l [a7]+,[a7]
    rts
.endproc
