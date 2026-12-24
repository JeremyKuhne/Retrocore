; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S MEMORY
;;
;; What takes blocks of memory for programs, shrinks them and gives them back. Tos.Blocks.asm has the later versions'.
;; Tos.asm describes the system as a whole.

;; Takes memory from a pool: the first free block that is large enough, from the one after the last place on, or its
;; start. With the size -1 it only looks for the largest.
;; Out: d0 = the address of the <MemoryBlock>, or 0; or the largest free block's size
.proc TakeBlock
    .enum Frame
        BYTES = 8
        POOL = $C
    .endenum
    ; D6: the largest. D7: whether the caller only asks for the largest.
    link a6,#-4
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
    move.w #1,[a7]
    bsr.w TakeRecord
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

;; The GEMDOS call `Mshrink`: makes a program's block smaller. With the size 0 all its memory becomes free, but its
;; record stays in the list of the used ones, with 0 bytes.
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
    bra Return

    ; The size becomes even.
    IsFound:
    move.l [MemoryBlock::BYTES,a4],d0
    cmp.l [Frame::BYTES,a6],d0
    bge IsSmaller
    moveq #ERROR_CANT_GROW,d0
    bra Return
    IsSmaller:
    btst #0,[Frame::BYTES + 3,a6]
    beq IsEven
    addq.l #1,[Frame::BYTES,a6]
    IsEven:
    ; The end becomes a free block.
    move.w #1,[a7]
    bsr.w TakeRecord
    movea.l d0,a5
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

;; Puts a block into a pool's list of the free ones, in the order of the addresses, and joins it with the free ones next
;; to it.
.proc FreeBlock
    .enum Frame
        BLOCK = 8
        POOL = $C
    .endenum
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::POOL,a6],a3
    suba.l a4,a4
    movea.l [a3],a5
    bra TestEnd
    RepeatTestStart:
    movea.l [Frame::BLOCK,a6],a0
    move.l [4,a0],d0
    cmp.l [MemoryBlock::START,a5],d0
    ble HasPlace
    movea.l a5,a4
    movea.l [a4],a5
    TestEnd:
    move.l a5,d0
    bne RepeatTestStart
    HasPlace:
    movea.l [Frame::BLOCK,a6],a0
    move.l a5,[a0]
    move.l a4,d0
    beq SetFree
    move.l [Frame::BLOCK,a6],[a4]
    bra TestNextLook
    SetFree:
    move.l [Frame::BLOCK,a6],[a3]
    TestNextLook:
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
    bsr.w FreeRecord

    ; The one before it.
    TestPrevious:
    move.l a4,d0
    beq Return
    move.l [4,a4],d0
    add.l [8,a4],d0
    movea.l [Frame::BLOCK,a6],a1
    move.l [MemoryBlock::START,a1],d1
    cmp.l d1,d0
    bne Return
    movea.l [Frame::BLOCK,a6],a0
    move.l [MemoryBlock::BYTES,a0],d0
    add.l d0,[8,a4]
    movea.l [Frame::BLOCK,a6],a0
    move.l [a0],[a4]
    move.l [MemoryPool::NEXT_LOOK,a3],d0
    cmp.l [Frame::BLOCK,a6],d0
    bne FreeThis
    move.l a4,[MemoryPool::NEXT_LOOK,a3]
    FreeThis:
    move.l [Frame::BLOCK,a6],[a7]
    bsr.w FreeRecord
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Malloc`: gives the program memory, or with -1 tells the size of the largest free block.
;; Out: d0 = the block's address, or 0; or the size
.proc Allocate
    .enum Frame
        BYTES = 8
    .endenum
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    move.l [Frame::BYTES,a6],d7

    ; The size becomes even.
    cmp.l #-1,d7
    beq IsEven
    btst #0,d7
    beq IsEven
    addq.l #1,d7
    IsEven:
    move.l #Memory,[a7]
    move.l d7,-[a7]
    bsr.w TakeBlock
    addq.l #4,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasBlock
    clr.l d0
    bra Return
    HasBlock:
    cmp.l #-1,d7
    bne IsRequest
    move.l a5,d0
    bra Return
    IsRequest:
    move.l [MemoryBlock::START,a5],d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Mfree`: frees memory that `Malloc` has given.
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
    cmp.l [Frame::ADDRESS,a6],d0
    beq TestFound
    movea.l a5,a4
    movea.l [a4],a5
    TestBlock:
    move.l a5,d0
    bne NextBlock
    TestFound:
    move.l a5,d0
    bne IsFound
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
