; retrocore: style=strict
;; TOS 2.05 AND 2.06: GEMDOS'S MEMORY
;;
;; The memory for programs of TOS 2.05 and 2.06, in blocks that <Memory>'s two lists describe. They know a second kind
;; of it, the TT's fast memory, which the screen and the floppy drives' DMA chip don't reach. The Mega STE has none, but
;; a program can add some (`Maddalt`). A block of it has an odd address in its description, one more than its own.
;; Tos.Blocks.asm has the versions before, and Tos.Records.asm the memory of the descriptions. Tos.asm describes the
;; system as a whole.

;; Has the BIOS describe the memory for programs, and makes the blocks' sizes even, or 0 for one below 0. A fault: a
;; block's address was meant to become even too, but its bits are combined with 0, which finds none of them.
.proc GetMemoryPool
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    move.l #Memory,[a7]
    clr.w -[a7]
    jsr [CallBios]
    addq.l #2,a7
    movea.l [Memory],a5
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::START,a5],d7
    and.l #0,d7
    beq IsEven
    moveq #2,d6
    sub.l d7,d6
    add.l d6,[MemoryBlock::START,a5]
    sub.l d6,[MemoryBlock::BYTES,a5]
    IsEven:
    move.l [MemoryBlock::BYTES,a5],d0
    and.l #-2,d0
    move.l d0,[MemoryBlock::BYTES,a5]
    tst.l [MemoryBlock::BYTES,a5]
    bge StepBlock
    clr.l [MemoryBlock::BYTES,a5]
    StepBlock:
    movea.l [a5],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Finds the size of the largest free block of a kind. The blocks of the fast memory are the list's last ones, so that
;; the first of them ends the search for the other kind.
;; Out: d0 = the size, or 0
.proc FindLargestBlock
    .enum Frame
        POOL = 8
        KIND = $C
    .endenum
    ; D7: the largest.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    clr.l d7
    movea.l [Frame::POOL,a6],a0
    movea.l [a0],a5
    bra TestBlock
    NextBlock:
    tst.w [Frame::KIND,a6]
    bne TestFast
    btst #0,[MemoryBlock::START + 3,a5]
    bne Done
    TestFast:
    cmpi.w #MEMORY_FAST,[Frame::KIND,a6]
    bne TestSize
    btst #0,[MemoryBlock::START + 3,a5]
    beq StepBlock
    TestSize:
    cmp.l [MemoryBlock::BYTES,a5],d7
    bge StepBlock
    move.l [MemoryBlock::BYTES,a5],d7
    StepBlock:
    movea.l [a5],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    Done:
    move.l d7,d0
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; Takes memory from a pool: the first free block of the kind that is large enough, or its start.
;; Out: d0 = the address of the <MemoryBlock>, or 0
.proc TakeBlock
    .enum Frame
        LOCALS = -4
        OTHER = -4
        RECORD = -4
        BYTES = 8
        POOL = $C
        KIND = $10
    .endenum
    ; D7: the lowest bit of the address in the block's description. A4: the block before, or the list. A5: the block.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::POOL,a6],a4
    movea.l [a4],a5
    move.l a5,d0
    bne HasFree
    clr.l d0
    bra.w Return
    HasFree:
    tst.l [Frame::BYTES,a6]
    .if TOS_VERSION >= $206
    bgt HasSize
    .else
    bne HasSize
    .endif
    clr.l d0
    bra.w Return

    ; The size becomes even.
    HasSize:
    move.l [Frame::BYTES,a6],d0
    addq.l #1,d0
    and.l #-2,d0
    move.l d0,[Frame::BYTES,a6]
    moveq #1,d7
    move.w [Frame::KIND,a6],d0
    bra.w ChooseKind

    ; One kind of memory only.
    IsOther:
    clr.w d7
    IsFast:
    bra TestBlock
    NextBlock:
    movea.l a5,a4
    movea.l [a4],a5
    TestBlock:
    move.l a5,d0
    beq IsLookedFor
    move.l [MemoryBlock::BYTES,a5],d0
    cmp.l [Frame::BYTES,a6],d0
    blt NextBlock
    move.l [MemoryBlock::START,a5],d0
    and.l #1,d0
    movea.w d7,a0
    cmp.l a0,d0
    bne NextBlock
    IsLookedFor:
    move.l a5,d0
    bne IsFound
    clr.l d0
    bra.w Return
    IsFound:
    bra.w Split

    ; Both kinds: the first block that is large enough. The fast memory is the list's end, so that it is of the other
    ; kind if there is one.
    IsAny:
    bra TestAny
    NextAny:
    movea.l a5,a4
    movea.l [a4],a5
    TestAny:
    move.l a5,d0
    beq IsAnyLookedFor
    move.l [MemoryBlock::BYTES,a5],d0
    cmp.l [Frame::BYTES,a6],d0
    blt NextAny
    IsAnyLookedFor:
    move.l a5,d0
    bne HasAny
    clr.l d0
    bra.w Return
    HasAny:
    btst #0,[MemoryBlock::START + 3,a5]
    bne Split
    cmpi.w #MEMORY_OTHER_FIRST,[Frame::KIND,a6]
    beq Split

    ; If it should be fast memory: the first block of that which is large enough, or else the one that was found.
    move.l a5,[Frame::OTHER,a6]
    movea.l a4,a3
    bra TestIsFast
    StepToFast:
    movea.l a5,a4
    movea.l [a4],a5
    TestIsFast:
    move.l a5,d0
    beq AtFast
    btst #0,[MemoryBlock::START + 3,a5]
    beq StepToFast
    AtFast:
    bra TestFast
    NextFast:
    movea.l a5,a4
    movea.l [a4],a5
    TestFast:
    move.l a5,d0
    beq IsFastLookedFor
    move.l [MemoryBlock::BYTES,a5],d0
    cmp.l [Frame::BYTES,a6],d0
    blt NextFast
    IsFastLookedFor:
    move.l a5,d0
    bne HasFast
    movea.l [Frame::OTHER,a6],a5
    movea.l a3,a4
    HasFast:
    bra Split
    ChooseKind:
    tst.w d0
    beq.w IsOther
    cmp.w #MEMORY_FAST,d0
    beq.w IsFast
    cmp.w #MEMORY_OTHER_FIRST,d0
    beq IsAny
    cmp.w #MEMORY_FAST_FIRST,d0
    beq IsAny

    ; A block of just this size. A fault: for a kind over 3, the first block is taken, even if it is too small.
    Split:
    move.l [MemoryBlock::BYTES,a5],d0
    cmp.l [Frame::BYTES,a6],d0
    bne IsLarger
    move.l [a5],[a4]
    bra Take

    ; A larger one is split, and its end stays free.
    IsLarger:
    jsr [TakeBlockRecord]
    move.l d0,[Frame::RECORD,a6]
    bne HasRecord
    clr.l d0
    bra Return
    HasRecord:
    move.l [MemoryBlock::BYTES,a5],d0
    sub.l [Frame::BYTES,a6],d0
    movea.l [Frame::RECORD,a6],a1
    move.l d0,[MemoryBlock::BYTES,a1]
    move.l [MemoryBlock::START,a5],d0
    add.l [Frame::BYTES,a6],d0
    movea.l [Frame::RECORD,a6],a1
    move.l d0,[MemoryBlock::START,a1]
    movea.l [Frame::RECORD,a6],a0
    move.l [a5],[a0]
    move.l [Frame::BYTES,a6],[MemoryBlock::BYTES,a5]
    move.l [Frame::RECORD,a6],[a4]

    ; The block is now one of the used ones, and the program's.
    Take:
    movea.l [Frame::POOL,a6],a0
    move.l [MemoryPool::USED,a0],[a5]
    movea.l [Frame::POOL,a6],a0
    move.l a5,[MemoryPool::USED,a0]
    move.l [CurrentProgram],[MemoryBlock::OWNER,a5]
    move.l a5,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Mshrink`: makes a program's block smaller, or frees it with the size 0. A fault: the block then
;; stays in the list of the used ones as well, which goes on into the free ones.
;; Out: d0 = 0, or an error
.proc ShrinkBlock
    .enum Frame
        UNUSED = 8
        ADDRESS = $A
        BYTES = $E
    .endenum
    ; D7: the size.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.l [Frame::BYTES,a6],d7
    movea.l [Memory + MemoryPool::USED],a4
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::START,a4],d0
    and.l #-2,d0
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
    move.l d7,d0
    add.l [MemoryBlock::START,a4],d0
    move.l d0,[MemoryBlock::START,a5]
    move.l [MemoryBlock::BYTES,a4],d0
    sub.l d7,d0
    move.l d0,[MemoryBlock::BYTES,a5]
    move.l d7,[MemoryBlock::BYTES,a4]
    move.l #Memory,[a7]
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

;; Puts a block into a pool's list of the free ones, in the order of the addresses, and joins it with the free ones next
;; to it. An address from $80000000 on comes after those below it.
.proc FreeBlock
    .enum Frame
        LOCALS = -4
        PREVIOUS = -4
        BLOCK = 8
        POOL = $C
    .endenum
    ; D6: the block's address. D7: the other's. A3: the one before, or the list. A4: the other. A5: the block.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [Frame::BLOCK,a6],a5
    clr.l [Frame::PREVIOUS,a6]
    move.l [MemoryBlock::START,a5],d6
    movea.l [Frame::POOL,a6],a3
    movea.l [a3],a4
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::START,a4],d7

    ; Both are below $80000000.
    tst.l d7
    ble TestHigh
    tst.l d6
    ble TestHigh
    cmp.l d7,d6
    blt Insert

    ; Only the other is above.
    TestHigh:
    tst.l d7
    bge TestBothHigh
    tst.l d6
    bgt Insert

    ; Both are above.
    TestBothHigh:
    tst.l d7
    bge StepBlock
    tst.l d6
    bge StepBlock
    cmp.l d7,d6
    blt Insert
    StepBlock:
    move.l a4,[Frame::PREVIOUS,a6]
    movea.l a4,a3
    movea.l [a3],a4
    TestBlock:
    move.l a4,d0
    bne NextBlock
    Insert:
    move.l a4,[a5]
    move.l a5,[a3]

    ; The one after it.
    move.l a4,d0
    beq TestPrevious
    move.l [MemoryBlock::START,a5],d0
    add.l [MemoryBlock::BYTES,a5],d0
    cmp.l [MemoryBlock::START,a4],d0
    bne TestPrevious
    move.l [MemoryBlock::BYTES,a4],d0
    add.l d0,[MemoryBlock::BYTES,a5]
    move.l [a4],[a5]
    move.l a4,[a7]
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
    cmp.l [MemoryBlock::START,a5],d0
    bne Return
    move.l [MemoryBlock::BYTES,a5],d0
    movea.l [Frame::PREVIOUS,a6],a1
    add.l d0,[MemoryBlock::BYTES,a1]
    movea.l [Frame::PREVIOUS,a6],a0
    move.l [a5],[a0]
    move.l a5,[a7]
    jsr [FreeBlockRecord]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Mxalloc`: gives the program memory of a kind, or with -1 tells the size of the largest free block.
;; Out: d0 = the block's address, or 0; or the size
.proc AllocateKind
    .enum Frame
        BYTES = 8
        KIND = $C
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    cmpi.l #-1,[Frame::BYTES,a6]
    bne IsRequest
    move.w [Frame::KIND,a6],[a7]
    move.l #Memory,-[a7]
    bsr.w FindLargestBlock
    addq.l #4,a7
    bra Return
    bra Return
    IsRequest:
    move.w [Frame::KIND,a6],[a7]
    move.l #Memory,-[a7]
    move.l [Frame::BYTES,a6],-[a7]
    bsr.w TakeBlock
    addq.l #8,a7
    movea.l d0,a5
    move.l a5,d0
    beq HasNone
    move.l [MemoryBlock::START,a5],d0
    and.l #-2,d0
    bra Return
    bra Return
    HasNone:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Malloc`: gives the program memory, or with -1 tells the size of the largest free block. The
;; program's flags say whether it may be the fast one.
;; Out: d0 = the block's address, or 0; or the size
.proc Allocate
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        BYTES = 8
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    btst #ALLOCATES_FAST_BIT,[BasePage::FLAGS + 3,a0]
    beq IsOther
    move.w #MEMORY_FAST_FIRST,[a7]
    move.l [Frame::BYTES,a6],-[a7]
    bsr AllocateKind
    addq.l #4,a7
    bra Return
    bra Return
    IsOther:
    clr.w [a7]
    move.l [Frame::BYTES,a6],-[a7]
    bsr.w AllocateKind
    addq.l #4,a7
    Return:
    unlk a6
    rts
.endproc

;; The GEMDOS call `Mfree`: frees memory that `Malloc` or `Mxalloc` has given.
;; Out: d0 = 0, or <ERROR_BAD_BLOCK>
.proc Free
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l #Memory + MemoryPool::USED,a4
    movea.l [a4],a5
    bra TestBlock
    NextBlock:
    move.l [MemoryBlock::START,a5],d0
    and.l #-2,d0
    cmp.l [Frame::ADDRESS,a6],d0
    beq IsFound
    movea.l a5,a4
    movea.l [a4],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    moveq #ERROR_BAD_BLOCK,d0
    bra Return
    IsFound:
    move.l [a5],[a4]
    move.l #Memory,[a7]
    move.l a5,-[a7]
    bsr.w FreeBlock
    addq.l #4,a7
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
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

;; Frees all blocks of a program.
.proc FreeProgramBlocks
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
    move.l [a5],[a4]
    move.l #Memory,[a7]
    move.l a5,-[a7]
    bsr.w FreeBlock
    addq.l #4,a7
    movea.l [a4],a5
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
    move.l [MemoryBlock::START,a5],d0
    and.l #-2,d0
    cmpa.l d0,a4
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

;; The GEMDOS call `Maddalt`: adds fast memory to the pool. An odd address becomes the next even one.
;; Out: d0 = 0, also for a size below 2, or -1 when there is no memory for the block's description
.proc AddFastMemory
    .enum Frame
        ADDRESS = 8
        BYTES = $C
    .endenum
    ; D7: what the address goes up by.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    move.l [Frame::ADDRESS,a6],d7
    and.l #1,d7
    beq IsEven
    moveq #2,d0
    sub.l d7,d0
    move.l d0,d7
    add.l d7,[Frame::ADDRESS,a6]
    sub.l d7,[Frame::BYTES,a6]
    IsEven:
    andi.l #-2,[Frame::BYTES,a6]
    tst.l [Frame::BYTES,a6]
    bgt HasSome
    clr.l d0
    bra Return
    HasSome:
    jsr [TakeBlockRecord]
    movea.l d0,a5
    move.l a5,d0
    bne HasRecord
    moveq #-1,d0
    bra Return
    HasRecord:
    move.l [Frame::ADDRESS,a6],d0
    or.l #1,d0
    move.l d0,[MemoryBlock::START,a5]
    move.l [Frame::BYTES,a6],[MemoryBlock::BYTES,a5]
    clr.l [a5]
    clr.l [MemoryBlock::OWNER,a5]
    move.l #Memory,[a7]
    move.l a5,-[a7]
    bsr.w FreeBlock
    addq.l #4,a7
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc
