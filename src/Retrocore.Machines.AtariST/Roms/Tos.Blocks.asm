; retrocore: style=strict
;; TOS: GEMDOS'S MEMORY
;;
;; The memory for programs, in blocks that <Memory>'s two lists describe, until TOS 1.62. Tos.MegaSteBlocks.asm has the
;; same for TOS 2.05 and 2.06, and Tos.Records.asm has the memory of the descriptions. Tos.asm describes the system as a
;; whole.

;; Has the BIOS describe the memory for programs.
.proc GetMemoryPool
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    move.l #Memory,[a7]
    clr.w -[a7]
    jsr [CallBios]
    addq.l #2,a7
    unlk a6
    rts
.endproc

;; Takes memory from a pool: the first free block that is large enough, from the one after the last place on, or its
;; start. With the size -1 it only looks for the largest.
;; Out: d0 = the address of the <MemoryBlock>, or 0; or the largest free block's size
.proc TakeBlock
    .enum Frame
        BYTES = 8
        POOL = $C
    .endenum
    ; D6: the largest. D7: whether the caller only asks for the largest.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::POOL,a6],a0
    movea.l [MemoryPool::NEXT_LOOK,a0],a4
    clr.l d6
    move.l a4,d0
    bne HasFree
    clr.l d0
    bra.w Return
    HasFree:
    cmpi.l #-1,[Frame::BYTES,a6]
    bne IsRequest
    moveq #1,d7
    bra Start
    IsRequest:
    clr.w d7
    Start:
    movea.l [a4],a5
    NextBlock:
    move.l a5,d0
    bne TestBlock

    ; The list's end: on from its start.
    movea.l [Frame::POOL,a6],a4
    movea.l [a4],a5
    TestBlock:
    tst.w d7
    bne.w TestLargest
    move.l [MemoryBlock::BYTES,a5],d0
    cmp.l [Frame::BYTES,a6],d0
    blt.w TestLargest
    move.l [MemoryBlock::BYTES,a5],d0
    cmp.l [Frame::BYTES,a6],d0
    bne IsLarger

    ; A block of just this size.
    move.l [a5],[a4]
    bra Take

    ; A larger one is split, and its end stays free.
    IsLarger:
    jsr [TakeBlockRecord]
    movea.l d0,a3
    move.l a3,d0
    bne HasRecord
    clr.l d0
    bra.w Return
    HasRecord:
    move.l [MemoryBlock::BYTES,a5],d0
    sub.l [Frame::BYTES,a6],d0
    move.l d0,[MemoryBlock::BYTES,a3]
    move.l [MemoryBlock::START,a5],d0
    add.l [Frame::BYTES,a6],d0
    move.l d0,[MemoryBlock::START,a3]
    move.l [a5],[a3]
    move.l [Frame::BYTES,a6],[MemoryBlock::BYTES,a5]
    move.l a3,[a4]

    ; The block is now one of the used ones, and the program's.
    Take:
    movea.l [Frame::POOL,a6],a0
    move.l [MemoryPool::USED,a0],[a5]
    movea.l [Frame::POOL,a6],a0
    move.l a5,[MemoryPool::USED,a0]
    move.l [CurrentProgram],[MemoryBlock::OWNER,a5]
    cmpa.l [Frame::POOL,a6],a4
    bne HasPrevious
    move.l [a4],d0
    bra SetNextLook
    HasPrevious:
    move.l a4,d0
    SetNextLook:
    movea.l [Frame::POOL,a6],a1
    move.l d0,[MemoryPool::NEXT_LOOK,a1]
    move.l a5,d0
    bra Return
    Unreached:
    bra StepBlock
    TestLargest:
    cmp.l [MemoryBlock::BYTES,a5],d6
    bge StepBlock
    move.l [MemoryBlock::BYTES,a5],d6
    StepBlock:
    movea.l a5,a4
    movea.l [a4],a5
    movea.l [Frame::POOL,a6],a0
    cmpa.l [MemoryPool::NEXT_LOOK,a0],a4
    bne.w NextBlock

    ; All blocks have been looked at.
    tst.w d7
    beq IsTooLarge
    move.l d6,d0
    bra Return
    Unreached2:
    bra Return
    IsTooLarge:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

.if TOS_VERSION >= $162
;; The GEMDOS call `Mshrink`: makes a program's block smaller, or frees it with the size 0. A fault: the block then
;; stays in the list of the used ones as well, which goes on into the free ones.
;; Out: d0 = 0, or an error
.proc ShrinkBlock
    .enum Frame
        LOCALS = -4
        POOL = -4
        UNUSED = 8
        ADDRESS = $A
        BYTES = $E
    .endenum
    ; D7: the size.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]
    move.l [Frame::BYTES,a6],d7
    movea.l #Memory,a0
    move.l a0,[Frame::POOL,a6]
    movea.l [MemoryPool::USED,a0],a4
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::START,a4],d0
    cmp.l [Frame::ADDRESS,a6],d0
    beq TestFound
    movea.l [a4],a4
    TestBlock:
    move.l a4,d0
    bne NextBlock
    moveq #ERROR_BAD_BLOCK,d0
    bra.w Return

    ; The size becomes even.
    TestFound:
    addq.l #1,d7
    and.l #-2,d7
    cmp.l [MemoryBlock::BYTES,a4],d7
    ble IsSmaller
    moveq #ERROR_CANT_GROW,d0
    bra Return
    IsSmaller:
    cmp.l [MemoryBlock::BYTES,a4],d7
    bne TestFree
    clr.l d0
    bra Return
    TestFree:
    tst.l d7
    bne Split
    move.l [Frame::POOL,a6],[a7]
    move.l a4,-[a7]
    bsr FreeBlock
    addq.l #4,a7
    clr.l d0
    bra Return

    ; The end becomes a free block.
    Split:
    jsr [TakeBlockRecord]
    movea.l d0,a5
    move.l a5,d0
    bne HasRecord
    moveq #-1,d0
    bra Return
    HasRecord:
    move.l d7,d0
    add.l [MemoryBlock::START,a4],d0
    move.l d0,[MemoryBlock::START,a5]
    move.l [MemoryBlock::BYTES,a4],d0
    sub.l d7,d0
    move.l d0,[MemoryBlock::BYTES,a5]
    move.l d7,[MemoryBlock::BYTES,a4]
    move.l [Frame::POOL,a6],[a7]
    move.l a5,-[a7]
    bsr FreeBlock
    addq.l #4,a7
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc
.else
;; The GEMDOS call `Mshrink`: makes a program's block smaller, or frees it with the size 0. A fault: the block then
;; stays in the list of the used ones as well, which goes on into the free ones.
;; Out: d0 = 0, or an error
.proc ShrinkBlock
    .enum Frame
        UNUSED = 8
        ADDRESS = $A
        BYTES = $E
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Memory + MemoryPool::USED],a4
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::START,a4],d0
    cmp.l [Frame::ADDRESS,a6],d0
    beq TestFound
    movea.l [a4],a4
    TestBlock:
    move.l a4,d0
    bne NextBlock
    TestFound:
    move.l a4,d0
    bne IsFound
    moveq #ERROR_BAD_BLOCK,d0
    bra.w Return

    ; The size becomes even.
    IsFound:
    btst #0,[Frame::BYTES + 3,a6]
    beq IsEven
    addq.l #1,[Frame::BYTES,a6]
    IsEven:
    move.l [MemoryBlock::BYTES,a4],d0
    cmp.l [Frame::BYTES,a6],d0
    bge IsSmaller
    moveq #ERROR_CANT_GROW,d0
    bra Return
    IsSmaller:
    move.l [MemoryBlock::BYTES,a4],d0
    cmp.l [Frame::BYTES,a6],d0
    bne TestFree
    clr.l d0
    bra Return
    TestFree:
    tst.l [Frame::BYTES,a6]
    bne Split
    move.l #Memory,[a7]
    move.l a4,-[a7]
    bsr FreeBlock
    addq.l #4,a7
    clr.l d0
    bra Return

    ; The end becomes a free block.
    Split:
    jsr [TakeBlockRecord]
    movea.l d0,a5
    move.l a5,d0
    bne HasRecord
    moveq #-1,d0
    bra Return
    HasRecord:
    move.l [MemoryBlock::START,a4],d0
    add.l [Frame::BYTES,a6],d0
    move.l d0,[MemoryBlock::START,a5]
    move.l [MemoryBlock::BYTES,a4],d0
    sub.l [Frame::BYTES,a6],d0
    move.l d0,[MemoryBlock::BYTES,a5]
    move.l [Frame::BYTES,a6],[MemoryBlock::BYTES,a4]
    move.l #Memory,[a7]
    move.l a5,-[a7]
    bsr FreeBlock
    addq.l #4,a7
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc
.endif

;; Puts a block into a pool's list of the free ones, in the order of the addresses, and joins it with the free ones next
;; to it.
.proc FreeBlock
    .enum Frame
        LOCALS = -4
        PREVIOUS = -4
        BLOCK = 8
        POOL = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::POOL,a6],a3
    clr.l [Frame::PREVIOUS,a6]
    movea.l a3,a4
    movea.l [a4],a5
    bra TestBlock
    NextBlock:
    movea.l [Frame::BLOCK,a6],a0
    move.l [MemoryBlock::START,a0],d0
    cmp.l [MemoryBlock::START,a5],d0
    ble Insert
    move.l a5,[Frame::PREVIOUS,a6]
    movea.l a5,a4
    movea.l [a4],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    Insert:
    movea.l [Frame::BLOCK,a6],a0
    move.l a5,[a0]
    move.l [Frame::BLOCK,a6],[a4]
    tst.l [MemoryPool::NEXT_LOOK,a3]
    bne HasNextLook
    move.l [Frame::BLOCK,a6],[MemoryPool::NEXT_LOOK,a3]

    ; The one after it.
    HasNextLook:
    move.l a5,d0
    beq TestPrevious
    movea.l [Frame::BLOCK,a6],a0
    move.l [MemoryBlock::START,a0],d0
    movea.l [Frame::BLOCK,a6],a1
    move.l [MemoryBlock::BYTES,a1],d1
    add.l d1,d0
    cmp.l [MemoryBlock::START,a5],d0
    bne TestPrevious
    move.l [MemoryBlock::BYTES,a5],d0
    movea.l [Frame::BLOCK,a6],a1
    add.l d0,[MemoryBlock::BYTES,a1]
    movea.l [Frame::BLOCK,a6],a0
    move.l [a5],[a0]
    cmpa.l [MemoryPool::NEXT_LOOK,a3],a5
    bne FreeNext
    move.l [Frame::BLOCK,a6],[MemoryPool::NEXT_LOOK,a3]
    FreeNext:
    move.l a5,[a7]
    jsr [FreeBlockRecord]

    ; The one before it.
    TestPrevious:
    tst.l [Frame::PREVIOUS,a6]
    beq Return
    movea.l [Frame::PREVIOUS,a6],a0
    move.l [MemoryBlock::START,a0],d0
    movea.l [Frame::PREVIOUS,a6],a1
    move.l [MemoryBlock::BYTES,a1],d1
    add.l d1,d0
    movea.l [Frame::BLOCK,a6],a1
    move.l [MemoryBlock::START,a1],d1
    cmp.l d1,d0
    bne Return
    movea.l [Frame::BLOCK,a6],a0
    movea.l [Frame::PREVIOUS,a6],a1
    move.l [MemoryBlock::BYTES,a0],d0
    add.l d0,[MemoryBlock::BYTES,a1]
    movea.l [Frame::PREVIOUS,a6],a0
    movea.l [Frame::BLOCK,a6],a1
    move.l [a1],[a0]
    move.l [MemoryPool::NEXT_LOOK,a3],d0
    cmp.l [Frame::BLOCK,a6],d0
    bne FreeThis
    move.l [Frame::PREVIOUS,a6],[MemoryPool::NEXT_LOOK,a3]
    FreeThis:
    move.l [Frame::BLOCK,a6],[a7]
    jsr [FreeBlockRecord]
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

.if TOS_VERSION >= $162
;; Gives the program memory of a kind, or with -1 tells the size of the largest free block. The call `Mxalloc` of the
;; TT has these kinds, but this machine has only one kind of memory, which all four stand for.
;; Out: d0 = the block's address, or 0; or the size
.proc AllocateKind
    .enum Frame
        BYTES = 8
        KIND = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    suba.l a4,a4
    movea.l a4,a5
    cmpi.l #-1,[Frame::BYTES,a6]
    beq IsEven

    ; The size becomes even.
    btst #0,[Frame::BYTES + 3,a6]
    beq IsEven
    addq.l #1,[Frame::BYTES,a6]

    ; For the kinds 2 and 3, the size is the larger one of two kinds of memory, of which the second is always 0 here.
    IsEven:
    cmpi.l #-1,[Frame::BYTES,a6]
    bne IsOneKind
    cmpi.w #1,[Frame::KIND,a6]
    ble IsOneKind
    suba.l a5,a5
    move.l #Memory,[a7]
    move.l #-1,-[a7]
    bsr.w TakeBlock
    addq.l #4,a7
    movea.l d0,a4
    cmpa.l a4,a5
    bls TellFirst
    move.l a5,d0
    bra Return
    bra IsOneKind
    TellFirst:
    move.l a4,d0
    bra Return
    IsOneKind:
    move.w [Frame::KIND,a6],d0
    bra ChooseKind
    Take:
    move.l #Memory,[a7]
    move.l [Frame::BYTES,a6],-[a7]
    bsr.w TakeBlock
    addq.l #4,a7
    movea.l d0,a4
    bra HasBlock
    IsNoKind:
    clr.l d0
    bra Return
    bra HasBlock
    ChooseKind:
    tst.w d0
    beq Take
    cmp.w #1,d0
    beq Take
    cmp.w #2,d0
    beq Take
    cmp.w #3,d0
    beq Take
    bra IsNoKind

    ; The block's address, or the size.
    HasBlock:
    cmpi.l #-1,[Frame::BYTES,a6]
    beq IsAnswer
    move.l a4,d0
    beq IsAnswer
    move.l [MemoryBlock::START,a4],d0
    bra Return
    bra Return
    IsAnswer:
    move.l a4,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Malloc`: gives the program memory, or with -1 tells the size of the largest free block.
;; Out: d0 = the block's address, or 0; or the size
.proc Allocate
    .enum Frame
        LOCALS = -4
        BYTES = 8
    .endenum
    link a6,#Frame::LOCALS
    clr.w [a7]
    move.l [Frame::BYTES,a6],-[a7]
    bsr.w AllocateKind
    addq.l #4,a7
    unlk a6
    rts
.endproc
.else
;; The GEMDOS call `Malloc`: gives the program memory, or with -1 tells the size of the largest free block.
;; Out: d0 = the block's address, or 0; or the size
.proc Allocate
    .enum Frame
        BYTES = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    cmpi.l #-1,[Frame::BYTES,a6]
    beq IsEven

    ; The size becomes even.
    btst #0,[Frame::BYTES + 3,a6]
    beq IsEven
    addq.l #1,[Frame::BYTES,a6]
    IsEven:
    move.l #Memory,[a7]
    move.l [Frame::BYTES,a6],-[a7]
    bsr.w TakeBlock
    addq.l #4,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasBlock
    clr.l d0
    bra Return
    HasBlock:
    cmpi.l #-1,[Frame::BYTES,a6]
    bne IsRequest
    move.l a5,d0
    bra Return
    IsRequest:
    move.l [MemoryBlock::START,a5],d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc
.endif

;; The GEMDOS call `Mfree`: frees memory that `Malloc` has given.
;; Out: d0 = 0, or <ERROR_BAD_BLOCK>
.proc Free
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    .if TOS_VERSION >= $162
    movem.l d7/a3-a5,-[a7]
    movea.l #Memory,a3
    .else
    movem.l d7/a4-a5,-[a7]
    .endif
    movea.l #Memory + MemoryPool::USED,a4
    movea.l [a4],a5
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::START,a5],d0
    cmp.l [Frame::ADDRESS,a6],d0
    .if TOS_VERSION >= $162
    beq IsFound
    .else
    beq TestFound
    .endif
    movea.l a5,a4
    movea.l [a4],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    .if TOS_VERSION < $162
    TestFound:
    move.l a5,d0
    bne IsFound
    .endif
    moveq #ERROR_BAD_BLOCK,d0
    bra Return
    IsFound:
    move.l [a5],[a4]
    .if TOS_VERSION >= $162
    move.l a3,[a7]
    .else
    move.l #Memory,[a7]
    .endif
    move.l a5,-[a7]
    bsr.w FreeBlock
    addq.l #4,a7
    clr.l d0
    Return:
    tst.l [a7]+
    .if TOS_VERSION >= $162
    movem.l [a7]+,a3-a5
    .else
    movem.l [a7]+,a4-a5
    .endif
    unlk a6
    rts
.endproc

;; Takes a program's blocks out of the list, so that they stay used for ever.
.proc KeepBlocks
    .enum Frame
        BASE_PAGE = 8
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l #Memory + MemoryPool::USED,a4
    movea.l [a4],a5
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::OWNER,a5],d0
    cmp.l [Frame::BASE_PAGE,a6],d0
    bne StepBlock
    movea.l [a5],a5
    move.l a5,[a4]
    bra TestBlock
    StepBlock:
    movea.l a5,a4
    movea.l [a4],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; Gives a block to another program.
.proc SetOwner
    .enum Frame
        ADDRESS = 8
        BASE_PAGE = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [Frame::ADDRESS,a6],a4
    movea.l [Memory + MemoryPool::USED],a5
    bra TestBlock
    NextBlock:
    cmpa.l [MemoryBlock::START,a5],a4
    bne StepBlock
    move.l [Frame::BASE_PAGE,a6],[MemoryBlock::OWNER,a5]
    bra Return
    StepBlock:
    movea.l [a5],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc
