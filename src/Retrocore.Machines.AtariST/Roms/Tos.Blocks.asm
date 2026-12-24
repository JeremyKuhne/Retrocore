; retrocore: style=strict
;; TOS: GEMDOS'S MEMORY
;;
;; The memory for programs, in blocks that <Memory>'s two lists describe, and GEMDOS's own memory for its records:
;; pieces of 70 bytes (<RecordGroup>), of which each has a record of 64 bytes or four descriptions of blocks. When all
;; are used, the memory of a program like `FOLDR100.PRG` is added, then a directory's record that can be spared is
;; taken. When there is none, the system is halted for want of a record, but for want of a description only the call
;; fails. Tos.asm describes the system as a whole.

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

;; Says that GEMDOS's own memory is all used, and stops there.
.proc HaltOutOfMemory
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    move.l #OutOfMemoryText,[a7]
    bsr ShowText
    Halt:
    bra Halt
    unlk a6
    rts
.endproc

;; Writes a text to the screen, whatever the standard output is.
.proc ShowText
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        TEXT = 8
    .endenum
    link a6,#Frame::LOCALS
    bra TestCharacter
    NextCharacter:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    addq.l #1,[Frame::TEXT,a6]
    TestCharacter:
    movea.l [Frame::TEXT,a6],a0
    tst.b [a0]
    bne NextCharacter
    unlk a6
    rts
.endproc

;; Makes free pieces of GEMDOS's own memory.
.proc SetUpRecords
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    clr.l [Groups]
    move.l #80 * RecordGroup::SIZE,[a7]
    move.l #OwnMemory,-[a7]
    bsr AddGroups
    addq.l #4,a7
    unlk a6
    rts
.endproc

;; Makes free pieces of some memory.
.proc AddGroups
    .enum Frame
        MEMORY = 8
        BYTES = $C
    .endenum
    ; D7: the left.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::MEMORY,a6],a5

    ; Only as many as fit.
    move.l [Frame::BYTES,a6],d7
    move.l #RecordGroup::SIZE,-[a7]
    move.l #RecordGroup::SIZE,-[a7]
    move.l d7,-[a7]
    jsr [DivideLongs]
    addq.l #8,a7
    move.l d0,-[a7]
    jsr [MultiplyLongs]
    addq.l #8,a7
    move.l d0,d7
    bra TestGroup
    NextGroup:
    move.l [Groups],[a5]
    move.l a5,[Groups]
    clr.b [RecordGroup::USE,a5]
    sub.l #RecordGroup::SIZE,d7
    adda.l #RecordGroup::SIZE,a5
    TestGroup:
    tst.l d7
    bne NextGroup
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Gives a cleared record of 64 bytes, for a disk, a directory or an open file.
;; Out: d0 = the record's address
.proc TakeRecord
    ; D5: the free blocks. D6: the free here. D7: the index.
    link a6,#0
    movem.l d4-d7/a3-a5,-[a7]

    ; A free piece, or one whose four descriptions are all free.
    clr.w d5
    movea.l [Groups],a5
    bra TestGroup
    NextGroup:
    tst.b [RecordGroup::USE,a5]
    beq.w Found
    tst.b [RecordGroup::USE,a5]
    ble StepGroup
    clr.w d6
    lea [RecordGroup::RECORDS,a5],a4
    moveq #BLOCKS_IN_GROUP - 1,d7
    bra TestBlock
    NextBlock:
    cmpi.l #1,[MemoryBlock::OWNER,a4]
    bne StepBlock
    addq.w #1,d5
    addq.w #1,d6
    StepBlock:
    subq.w #1,d7
    adda.l #MemoryBlock::SIZE,a4
    TestBlock:
    tst.w d7
    bge NextBlock
    cmp.w #BLOCKS_IN_GROUP,d6
    bne StepGroup
    bra Found
    StepGroup:
    movea.l [a5],a5
    TestGroup:
    move.l a5,d0
    bne NextGroup

    ; More memory, or descriptions that can be brought together, or a directory's record.
    bsr AddMemory
    movea.l d0,a5
    move.l a5,d0
    bne Found
    cmp.w #BLOCKS_IN_GROUP,d5
    blt TakeDirectory
    bsr.w GatherBlockRecords
    movea.l d0,a5
    move.l a5,d0
    bne Found
    bra HasNone
    TakeDirectory:
    jsr [TakeUnusedDirectory]
    movea.l d0,a3
    move.l a3,d0
    beq HasNone
    lea [-6,a3],a5
    bra Found
    HasNone:
    jsr [HaltOutOfMemory]
    Found:
    move.b #-1 & $FFFF,[RecordGroup::USE,a5]
    lea [RecordGroup::RECORDS,a5],a3
    bra TestLong
    ClearLong:
    clr.l [a3]
    addq.l #4,a3
    TestLong:
    move.l a5,d0
    add.l #RecordGroup::SIZE,d0
    cmpa.l d0,a3
    bcs ClearLong
    move.l a5,d0
    addq.l #RecordGroup::RECORDS,d0
    tst.l [a7]+
    movem.l [a7]+,d5-d7/a3-a5
    unlk a6
    rts
.endproc

;; Takes the memory that a program has left at <AddedMemory>. Stretches of it that follow each other become one.
;; Out: d0 = the first piece, or 0 when there is none
.proc AddMemory
    link a6,#0
    movem.l d7/a3-a5,-[a7]
    movea.l [AddedMemory],a5
    move.l a5,d0
    bne HasSome
    clr.l d0
    bra Return
    HasSome:
    bra TestStretch
    NextStretch:
    movea.l a5,a4
    bra TestPart
    NextPart:
    movea.l [a4],a4
    TestPart:
    tst.l [a4]
    beq IsWhole
    move.l a4,d0
    add.l #$42,d0
    cmp.l [a4],d0
    beq NextPart
    IsWhole:
    lea [$42,a4],a3
    movea.l [a4],a4
    move.l a3,d0
    sub.l a5,d0
    move.l d0,[a7]
    move.l a5,-[a7]
    bsr.w AddGroups
    addq.l #4,a7
    movea.l a4,a5
    TestStretch:
    move.l a5,d0
    bne NextStretch
    clr.l [AddedMemory]
    move.l [Groups],d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a3-a5
    unlk a6
    rts
.endproc

;; Gives a cleared description of a block.
;; Out: d0 = its address, or 0
.proc TakeBlockRecord
    .enum Frame
        LOCALS = -4
        DIRECTORY = -4
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    suba.l a4,a4
    movea.l [Groups],a5
    bra TestGroup
    NextGroup:
    tst.b [RecordGroup::USE,a5]
    bne TestBlocks
    movea.l a5,a4
    bra StepGroup
    TestBlocks:
    tst.b [RecordGroup::USE,a5]
    ble StepGroup
    lea [RecordGroup::RECORDS,a5],a3
    moveq #BLOCKS_IN_GROUP - 1,d7
    bra TestBlock
    NextBlock:
    cmpi.l #1,[MemoryBlock::OWNER,a3]
    bne StepBlock
    bra.w Found
    StepBlock:
    subq.w #1,d7
    adda.l #MemoryBlock::SIZE,a3
    TestBlock:
    tst.w d7
    bge NextBlock
    StepGroup:
    movea.l [a5],a5
    TestGroup:
    move.l a5,d0
    bne NextGroup

    ; A free piece for four, or more memory, or a directory's record.
    move.l a4,d0
    beq TakeMore
    movea.l a4,a5
    bra Divide
    TakeMore:
    bsr.w AddMemory
    movea.l d0,a5
    move.l a5,d0
    beq TakeDirectory
    bra Divide
    TakeDirectory:
    jsr [TakeUnusedDirectory]
    move.l d0,[Frame::DIRECTORY,a6]
    beq HasNone
    movea.l [Frame::DIRECTORY,a6],a5
    subq.l #6,a5
    bra Divide
    HasNone:
    clr.l d0
    bra Return
    Divide:
    move.b #1,[RecordGroup::USE,a5]
    lea [RecordGroup::RECORDS,a5],a3
    movea.l a3,a0
    move.l #1,[MemoryBlock::OWNER,a0]
    adda.l #MemoryBlock::SIZE,a3
    movea.l a3,a0
    move.l #1,[MemoryBlock::OWNER,a0]
    adda.l #MemoryBlock::SIZE,a3
    movea.l a3,a0
    move.l #1,[MemoryBlock::OWNER,a0]
    adda.l #MemoryBlock::SIZE,a3
    Found:
    clr.l d0
    move.l d0,[MemoryBlock::OWNER,a3]
    move.l d0,[MemoryBlock::BYTES,a3]
    move.l d0,[MemoryBlock::START,a3]
    move.l d0,[a3]
    move.l a3,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; Brings the descriptions of blocks together, to free a piece: those of the piece with the fewest go to free places in
;; others. A fault up to TOS 1.06: a description that moves loses its <MemoryBlock::OWNER>, so that its block isn't
;; freed at the program's end.
;; Out: d0 = the piece, or 0
.proc GatherBlockRecords
    .enum Frame
        LOCALS = -$A
        PLACE = -$A
        TARGET_INDEX = -6
        TARGET = -4
    .endenum
    ; D4: the most. D5: the free here. D6: the index. D7: the left.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]

    ; The piece with the most free descriptions, and the first with any.
    suba.l a5,a5
    move.l a5,[Frame::TARGET,a6]
    movea.l [Groups],a4
    clr.w d4
    bra TestGroup
    NextGroup:
    tst.b [RecordGroup::USE,a4]
    ble StepGroup
    clr.w d5
    lea [RecordGroup::RECORDS,a4],a3
    moveq #BLOCKS_IN_GROUP - 1,d7
    bra TestBlock
    NextBlock:
    cmpi.l #1,[MemoryBlock::OWNER,a3]
    bne StepBlock
    addq.w #1,d5
    tst.l [Frame::TARGET,a6]
    bne StepBlock
    move.l a4,[Frame::TARGET,a6]
    StepBlock:
    subq.w #1,d7
    adda.l #MemoryBlock::SIZE,a3
    TestBlock:
    tst.w d7
    bge NextBlock
    cmp.w d4,d5
    ble StepGroup
    movea.l a4,a5
    move.w d5,d4
    cmp.w #BLOCKS_IN_GROUP,d5
    bne TestThree
    move.l a5,d0
    bra.w Return
    TestThree:
    cmp.w #3,d5
    beq HasMost
    StepGroup:
    movea.l [a4],a4
    TestGroup:
    move.l a4,d0
    bne NextGroup

    ; Another piece must have the free places.
    HasMost:
    cmpa.l [Frame::TARGET,a6],a5
    bne HasTarget
    move.l [a5],[Frame::TARGET,a6]
    bne HasTarget
    clr.l d0
    bra.w Return
    HasTarget:
    clr.w [Frame::TARGET_INDEX,a6]
    lea [RecordGroup::RECORDS,a5],a3
    clr.w d6
    bra TestFree
    NextFree:
    addq.w #1,d6
    adda.l #MemoryBlock::SIZE,a3
    TestFree:
    cmpi.l #1,[MemoryBlock::OWNER,a3]
    beq NextFree
    bra TestMove
    Move:
    move.l a5,[a7]
    pea [Frame::TARGET_INDEX,a6]
    pea [Frame::TARGET,a6]
    bsr.w FindFreeBlockRecord
    addq.l #8,a7
    move.l d0,[Frame::PLACE,a6]
    move.l [Frame::PLACE,a6],[a7]
    move.l a3,-[a7]
    bsr MoveBlockRecord
    addq.l #4,a7
    .if TOS_VERSION >= $162
    move.l #1,[MemoryBlock::OWNER,a3]
    .else
    movea.l [Frame::PLACE,a6],a0
    move.l #0,[MemoryBlock::OWNER,a0]
    .endif
    adda.l #MemoryBlock::SIZE,a3
    addq.w #1,d6
    bra TestUsed
    NextUsed:
    cmpi.l #1,[MemoryBlock::OWNER,a3]
    bne TestMove
    addq.w #1,d6
    adda.l #MemoryBlock::SIZE,a3
    TestUsed:
    cmp.w #BLOCKS_IN_GROUP,d6
    blt NextUsed
    move.l a5,d0
    bra Return
    TestMove:
    bra Move
    Return:
    tst.l [a7]+
    movem.l [a7]+,d4-d7/a3-a5
    unlk a6
    rts
.endproc

;; Moves the description of a block, and has the list that it is in point to its new place. A fault up to
;; TOS 1.06: <MemoryPool::NEXT_LOOK> can still have the old one.
;; Out: d0 = 0, or 1 when it isn't in a list
.proc MoveBlockRecord
    .enum Frame
        LOCALS = -8
        PREVIOUS = -8
        LIST = -4
        FROM = 8
        TO = $C
    .endenum
    link a6,#Frame::LOCALS
    .if TOS_VERSION >= $162
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::FROM,a6],a5
    movea.l [Frame::TO,a6],a4
    ; D7: the list's index.
    clr.w d7
    bra TestList
    NextList:
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #BlockLists,a0
    move.l [a0],[Frame::LIST,a6]
    .else
    movem.l d7/a3-a5,-[a7]
    movea.l [Frame::FROM,a6],a5
    movea.l [Frame::TO,a6],a4
    move.l #Memory,[Frame::LIST,a6]
    bra TestList
    NextList:
    .endif
    movea.l [Frame::LIST,a6],a0
    move.l a0,[Frame::PREVIOUS,a6]
    movea.l [a0],a3
    bra TestBlock
    NextBlock:
    cmpa.l a5,a3
    beq IsFound
    movea.l a3,a0
    move.l a0,[Frame::PREVIOUS,a6]
    movea.l [a0],a3
    TestBlock:
    move.l a3,d0
    bne NextBlock
    .if TOS_VERSION >= $162
    addq.w #1,d7
    TestList:
    cmp.w #2,d7
    blt NextList
    .else
    addq.l #4,[Frame::LIST,a6]
    TestList:
    move.l #Memory + MemoryPool::NEXT_LOOK,d0
    cmp.l [Frame::LIST,a6],d0
    bhi NextList
    .endif
    moveq #1,d0
    bra Return
    IsFound:
    .if TOS_VERSION >= $162
    cmpa.l [Memory + MemoryPool::NEXT_LOOK],a5
    bne Copy
    move.l a4,[Memory + MemoryPool::NEXT_LOOK]
    Copy:
    .endif
    movea.l a5,a1
    movea.l a4,a0
    moveq #7,d0
    CopyWord:
    move.w [a1]+,[a0]+
    dbf d0,CopyWord
    movea.l [Frame::PREVIOUS,a6],a0
    move.l a4,[a0]
    clr.w d0
    Return:
    tst.l [a7]+
    .if TOS_VERSION >= $162
    movem.l [a7]+,d7/a3-a5
    .else
    movem.l [a7]+,a3-a5
    .endif
    unlk a6
    rts
.endproc

;; Finds the next free description, in another piece than the one to be freed. A fault up to TOS 1.06: it doesn't look
;; at <RecordGroup::USE>, so that a record of another kind with a 1 in an owner's place, as that of an open file of one
;; byte, counts too.
;; Out: d0 = its address, or 0
.proc FindFreeBlockRecord
    .enum Frame
        GROUP = 8
        INDEX = $C
        NOT_THIS = $10
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::GROUP,a6],a0
    movea.l [a0],a5
    movea.l [Frame::INDEX,a6],a0
    move.w [a0],d7
    bra TestGroup
    LookInGroup:
    .if TOS_VERSION >= $162
    tst.b [RecordGroup::USE,a5]
    ble StepGroup
    .endif
    movea.l a5,a4
    move.w d7,d0
    asl.w #4,d0
    ext.l d0
    adda.l d0,a4
    addq.l #RecordGroup::RECORDS,a4
    bra TestBlock
    NextBlock:
    cmpi.l #1,[MemoryBlock::OWNER,a4]
    bne StepBlock
    movea.l [Frame::GROUP,a6],a0
    move.l a5,[a0]
    movea.l [Frame::INDEX,a6],a0
    move.w d7,[a0]
    move.l a4,d0
    bra Return
    StepBlock:
    addq.w #1,d7
    adda.l #MemoryBlock::SIZE,a4
    TestBlock:
    cmp.w #BLOCKS_IN_GROUP,d7
    blt NextBlock
    StepGroup:
    movea.l [a5],a5
    cmpa.l [Frame::NOT_THIS,a6],a5
    bne HasGroup
    movea.l [a5],a5
    HasGroup:
    clr.w d7
    TestGroup:
    move.l a5,d0
    bne LookInGroup
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Frees a record of 64 bytes. One that is free already means that GEMDOS's memory is broken.
;; Out: d0 = 0
.proc FreeRecord
    .enum Frame
        RECORD = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::RECORD,a6],a5
    subq.l #6,a5
    tst.b [RecordGroup::USE,a5]
    bne IsUsed
    jsr [HaltOutOfMemory]
    IsUsed:
    clr.b [RecordGroup::USE,a5]
    clr.l d0
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Frees a description of a block. One that is free already, or that isn't one, means that GEMDOS's memory is broken.
;; Out: d0 = 0
.proc FreeBlockRecord
    .enum Frame
        BLOCK = 8
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [Frame::BLOCK,a6],a5
    movea.l [Groups],a4
    bra TestGroup
    NextGroup:
    cmpa.l a5,a4
    bcc StepGroup
    move.l a4,d0
    add.l #RecordGroup::SIZE,d0
    cmpa.l d0,a5
    bcc StepGroup
    tst.b [RecordGroup::USE,a4]
    bgt IsBlocks
    bra IsBroken
    IsBlocks:
    lea [$36,a4],a3
    moveq #BLOCKS_IN_GROUP - 1,d7
    bra TestBlock
    NextBlock:
    cmpa.l a3,a5
    bne StepBlock
    cmpi.l #1,[MemoryBlock::OWNER,a3]
    bne IsUsed
    bra IsBroken
    IsUsed:
    move.l #1,[MemoryBlock::OWNER,a3]
    clr.l d0
    bra Return
    StepBlock:
    subq.w #1,d7
    suba.l #$10,a3
    TestBlock:
    tst.w d7
    bge NextBlock
    bra IsBroken
    StepGroup:
    movea.l [a4],a4
    TestGroup:
    move.l a4,d0
    bne NextGroup
    IsBroken:
    jsr [HaltOutOfMemory]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc
