; retrocore: style=strict
;; Macintosh 64K ROM: the Memory Manager ($402AB0-$4033F9)
;;
;; A heap zone starts with a <Zone>, has its blocks one after the other, and ends with a last block of <HEAP_END_BYTES>.
;; Each block has a header, a <HeapBlock>, and is free, nonrelocatable or relocatable. A program knows a relocatable
;; block by a handle, the address of its master pointer, so that the block can move: only the master pointer changes.
;; The first byte of a master pointer is the block's flags (<LOCKED_BIT>, <PURGEABLE_BIT>). A block that is purged
;; leaves a master pointer of 0.
;;
;; To get room, the ROM looks for a free block that is large enough, then moves the blocks together, then has the
;; application's zone grow, then purges blocks, and last asks the zone's grow zone function.
;;
;; `,SYS` with a trap, which is <IN_SYSTEM>, takes the system's zone instead of <TheZone>. *Inside Macintosh*, Volumes
;; II (INSIDEMAC2) and III (INSIDEMAC3), describes the zones and the calls.

;; The room that the application's heap zone gets at first, with its <Zone>.
APPLICATION_HEAP_BYTES = $1800

;; How many master pointers the application's heap zone gets at a time.
APPLICATION_MASTER_POINTERS = 64

;; A heap zone's start, as offsets.
.enum Zone
    ;; The zone's last block.
    ;; Also: bkLim (INSIDEMAC3)
    END = 0
    ;; Where to start to look for blocks to purge.
    ;; Also: purgePtr (INSIDEMAC3)
    PURGE_FROM = 4
    ;; The first of the free master pointers, each of which holds the address of the next, or 0.
    ;; Also: hFstFree (INSIDEMAC3)
    FREE_MASTERS = 8
    ;; How many bytes the free blocks have together.
    ;; Also: zcbFree (INSIDEMAC3)
    FREE_BYTES = 12
    ;; The program's grow zone function, or 0.
    ;; Also: gzProc (INSIDEMAC3)
    GROW = 16
    ;; How many master pointers to make at a time: a word.
    ;; Also: moreMast (INSIDEMAC3)
    MASTERS = 20
    ;; How the zone is used, of which the first byte's bits count here: <ZONE_MOVE_NOW_BIT> and those after it.
    ;; Also: flags (INSIDEMAC3)
    FLAGS = 22
    ;; A routine that is told of each block to be purged, or 0.
    ;; Also: purgeProc (INSIDEMAC3)
    PURGE_WARNING = 40
    ;; The free block to start to look from, or 0 for the first block.
    ;; Also: allocPtr (INSIDEMAC3)
    LOOK_FROM = 48
    ;; The first block. It has master pointers, and so is nonrelocatable.
    ;; Also: heapData (INSIDEMAC3)
    BLOCKS = 52
.endenum

;; Of <Zone::FLAGS>, set to move blocks together at once, and clear to find first if that would give enough room.
ZONE_MOVE_NOW_BIT = 4

;; Of <Zone::FLAGS>, set to look for a free block from the zone's start on, not from <Zone::LOOK_FROM>.
ZONE_FROM_START_BIT = 5

;; Of <Zone::FLAGS>, set to purge from the zone's start on without looking for the blocks that give enough room.
ZONE_PURGE_FIRST_BIT = 6

;; Of <Zone::FLAGS>, set to put a relocatable block at the end of the free block that it is made from.
ZONE_AT_END_BIT = 7

;; What <InitZoneRoutine> is given.
.enum ZoneRequest
    ;; Where the zone starts.
    START = 0
    ;; The first address after it.
    END = 4
    ;; <Zone::MASTERS>.
    MASTER_POINTERS = 8
    ;; <Zone::GROW>.
    GROW = 10
.endenum

;; The bytes of a <ZoneRequest>.
ZONE_REQUEST_BYTES = 14

;; A block's header.
.enum HeapBlock
    ;; Its size with the header, a long whose first byte is its tag: 0 for a free block, <NONRELOCATABLE> or
    ;; <RELOCATABLE>, and in bits 0 to 3 how many bytes at its end aren't used.
    SIZE = 0
    ;; For a nonrelocatable block, the zone's address; for a relocatable one, how far its master pointer is past that. A
    ;; free block doesn't have it.
    OWNER = 4
.endenum

;; The bytes of a <HeapBlock>, after which its data starts.
HEAP_HEADER_BYTES = 8

;; The least bytes of a block.
SMALLEST_BLOCK = 12

;; The bytes of the block that ends a zone.
HEAP_END_BYTES = 12

;; The tag of a nonrelocatable block, before how many bytes aren't used.
NONRELOCATABLE = $40

;; The tag of a relocatable block, before the same.
RELOCATABLE = $80

;; More than any block has, to have all blocks moved together, or purged.
;; Also: maxSize (INSIDEMAC2)
MOST_BYTES = $00800000

;; How many master pointers to make at a time where the zone doesn't say.
USUAL_MASTERS = 32

;; How much the application's heap zone grows by, at least.
HEAP_GROWTH = $0400

;; The number of <SysError> for a zone with less than no free bytes.
FREE_BYTES_ERROR = 31

;; The result for a handle without a block, whose master pointer is 0.
;; Also: nilHandleErr (INSIDEMAC3)
ERROR_NO_BLOCK = -109

;; The result for a free block.
;; Also: memWZErr (INSIDEMAC3)
ERROR_FREE_BLOCK = -111

;; The result for a block that is to be purged but is locked.
;; Also: memPurErr (INSIDEMAC3)
ERROR_PURGE_LOCKED = -112

;; What <MakeSystemHeap> copies to <Lo3Bytes>, <MinStack>, <DefltStack> and <ZoneFlags>.
HeapValues:
    Long $00FFFFFF
    Long $0400
    Long $2000
    .dbyt 0

;; The <ZoneRequest> of the system heap.
SystemHeapRequest:
    Long $0B00
    Long $4B00
    .dbyt 32
    Long 0

;; Makes the system heap, small until a startup disk says how large it should be.
.proc MakeSystemHeap
    lea [HeapValues,pc],a0
    lea [Lo3Bytes].w,a1
    moveq #7 - 1,d0
    Next:
    move.w [a0]+,[a1]+
    dbf d0,Next

    ; A0 is at <SystemHeapRequest> now.
    Trap InitZone
    move.l [TheZone].w,[SysZone].w
    rts
.endproc

;; Moves the start of the application's heap zone, and makes the zone anew: the SetAppBase trap. The system's zone gets
;; the memory before it.
;; In: a0 = the start. If it isn't above where the application's zone starts, that stays.
;; Keeps: d3-d7, a2-a6
.proc SetAppBaseRoutine
    movem.l d3/a2-a6,-[a7]
    movea.l [SysZone].w,a6
    suba.w #HEAP_END_BYTES,a0
    cmpa.l [a6],a0
    bls MakeZone
    jsr [MoveZoneEnd,pc]
    MakeZone:
    bsr MakeApplicationZone
    movem.l [a7]+,d3/a2-a6
    rts
.endproc

;; Makes the application's heap zone, empty, after the system's. It has <APPLICATION_HEAP_BYTES>, if there is room, and
;; grows as it is used.
;; Out: d0 = 0
;; Keeps: a2-a6
.proc MakeApplicationZone
    move.l a6,-[a7]
    Trap RsrcZoneInit
    clr.l [ApplZone].w
    jsr [FindHeapLimit,pc]

    ; It may grow up to where the stack has its room.
    move.l d2,[ApplLimit].w
    movea.l [SysZone].w,a6
    movea.l [a6],a0 ; <Zone::END>
    lea [HEAP_END_BYTES,a0],a0
    movea.l a0,a1
    adda.w #APPLICATION_HEAP_BYTES,a1
    cmpa.l d1,a1
    bcs HasEnd
    movea.l d1,a1
    HasEnd:
    clr.l -[a7] ; <ZoneRequest::GROW>
    move.w #APPLICATION_MASTER_POINTERS,-[a7] ; <ZoneRequest::MASTER_POINTERS>
    move.l a1,-[a7] ; <ZoneRequest::END>
    move.l a0,-[a7] ; <ZoneRequest::START>
    movea.l a7,a0
    Trap InitZone
    adda.w #ZONE_REQUEST_BYTES,a7
    movea.l [TheZone].w,a6
    move.l [a6],[HeapEnd].w
    move.l a6,[ApplZone].w
    moveq #0,d0
    movea.l [a7]+,a6
    rts
.endproc

;; Makes a heap zone, which <TheZone> is from then on: the InitZone trap.
;; In: a0 = a <ZoneRequest>
;; Out: d0 = 0
;; Keeps: d3-d7, a2-a6
.proc InitZoneRoutine
    movem.l a2-a3/a6,-[a7]
    movea.l a0,a1
    movea.l [a1]+,a6 ; <ZoneRequest::START>
    move.l a6,[TheZone].w
    movea.l a6,a0
    movea.l a6,a2
    moveq #Zone::BLOCKS / 4 - 1,d1
    Clear:
    clr.l [a0]+
    dbf d1,Clear
    movea.l [a1]+,a3

    ; The last block, and one free block from the start to there.
    moveq #HEAP_END_BYTES,d1
    suba.l d1,a3
    move.l d1,[a3]
    move.l a3,[a2]+ ; <Zone::END>
    move.l a0,[a2]+ ; <Zone::PURGE_FROM>
    addq.w #4,a2 ; <Zone::FREE_MASTERS>
    suba.l a0,a3
    move.l a3,d0
    move.l d0,[a2]+ ; <Zone::FREE_BYTES>
    move.w [a1]+,d1 ; <ZoneRequest::MASTER_POINTERS>
    move.l [a1]+,[a2]+ ; <Zone::GROW>
    move.w d1,[a2]+ ; <Zone::MASTERS>
    move.w [ZoneFlags].w,[a2]+ ; <Zone::FLAGS>
    jsr [MakeFreeBlock,pc]
    jsr [MakeMasterPointers,pc]
    moveq #0,d0
    movem.l [a7]+,a2-a3/a6
    rts
.endproc

;; Gets the heap zone that is used: the GetZone trap.
;; Out: a0 = <TheZone>, d0 = 0
;; Keeps: d1-d7, a1-a6
.proc GetZone
    movea.l [TheZone].w,a0
    bra SetZone::NoError
.endproc

;; Sets the heap zone to use: the SetZone trap.
;; In: a0 = the zone
;; Out: d0 = 0
;; Keeps: d1-d7, a0-a6
.proc SetZone
    move.l a0,[TheZone].w
    NoError:
    moveq #0,d0
    rts
.endproc

;; Moves blocks together until a free one is large enough: the CompactMem trap.
;; In: d0 = how many bytes, d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: d0 = the bytes of the free block that is large enough, or of the largest one if none is, a0 = the block, after
;;   its header, or 0 if none is large enough
;; Keeps: d3-d7, a2-a6
.proc CompactMemRoutine
    jsr [EnterForZone,pc]
    jsr [AddHeader,pc]

    ; Sets for a moment if blocks are to be moved at once, or only counted.
    lea [Zone::FLAGS,a6],a1
    move.b [a1],d2
    bset #ZONE_MOVE_NOW_BIT,[a1]
    jsr [CompactZone,pc]
    move.b d2,[a1]
    move.l d1,d0
    beq ExitZone
    subq.l #HEAP_HEADER_BYTES,d0
    move.l a0,d1
    beq ExitZone
    bra SkipHeader

    ;; Purges blocks until a free one is large enough: the PurgeMem trap.
    ;; In: d0 = how many bytes, d1 = the trap word, with <IN_SYSTEM> for the system's zone
    ;; Out: d0 = <ERROR_NO_MEMORY>, or 0, a0 = the free block, after its header, or 0
    ;; Keeps: d3-d7, a2-a6
    PurgeMemRoutine:
    jsr [EnterForZone,pc]
    jsr [AddHeader,pc]
    jsr [PurgeForRoom,pc]
    CheckBlock:
    move.l a0,d0
    bne NoError
    moveq #ERROR_NO_MEMORY,d0
    bra ExitZone
    NoError:
    moveq #0,d0
    SkipHeader:
    addq.l #HEAP_HEADER_BYTES,a0
    ExitZone:
    jmp [EnterForZone::RestoreRegisters,pc]
.endproc

;; Gets how many bytes a zone's free blocks have: the FreeMem trap.
;; In: d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: d0 = the bytes
;; Keeps: d3-d7, a0, a2-a6
.proc FreeMem
    jsr [EnterForZone,pc]
    move.l [Zone::FREE_BYTES,a6],d0
    bra CompactMemRoutine::ExitZone
.endproc

;; Makes room as near to a zone's start as possible, by moving and purging blocks: the ResrvMem trap.
;; In: d0 = how many bytes, d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: d0 = <ERROR_NO_MEMORY>, or 0, a0 = the free block, after its header, or 0
;; Keeps: d3-d7, a2-a6
.proc ResrvMemRoutine
    jsr [EnterForZone,pc]

    ; Without a free master pointer, more are to be made, which the next block takes room for too.
    tst.l [Zone::FREE_MASTERS,a6]
    bne HasMaster
    move.w [Zone::MASTERS,a6],d2
    ext.l d2
    asl.l #2,d2
    addq.l #HEAP_HEADER_BYTES,d2
    add.l d2,d0
    HasMaster:
    jsr [ReserveRoom,pc]
    movea.l a2,a0
    bra CompactMemRoutine::CheckBlock
.endproc

;; Purges all blocks that can be, and finds how much room moving the others together would give, but doesn't move them:
;; the MaxMem trap.
;; In: d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: d0 = the bytes that the largest free block would have, a0 = how many bytes the application's zone can grow by if
;;   it is <TheZone>, or 0
;; Keeps: d3-d7, a2-a6
.proc MaxMem
    jsr [EnterForZone,pc]
    move.l #MOST_BYTES,d0
    moveq #0,d2 ; doesn't have the zone grow
    jsr [MakeRoom,pc]
    move.l d1,d0
    beq NoRoom
    subq.l #HEAP_HEADER_BYTES,d0
    NoRoom:
    suba.l a0,a0
    movea.l [ApplZone].w,a1
    cmpa.l [TheZone].w,a1
    bne Exit
    move.l [ApplLimit].w,d2
    jsr [FindHeapLimit::LimitToStack,pc]
    sub.l [HeapEnd].w,d1
    movea.l d1,a0
    Exit:
    jmp [EnterForZone::RestoreRegisters,pc]
.endproc

;; Sets the grow zone function of <TheZone>: the SetGrowZone trap.
;; In: a0 = the function, or 0
;; Out: d0 = 0
;; Keeps: d1-d7, a0, a2-a6
.proc SetGrowZoneRoutine
    movea.l [TheZone].w,a1
    move.l a0,[Zone::GROW,a1]
    bra NoError

    ;; Sets how far the application's heap zone may grow: the SetApplLimit trap.
    ;; In: a0 = the first address that it may not have
    ;; Out: d0 = 0
    ;; Keeps: d1-d7, a0-a6
    SetApplLimitRoutine:
    move.l a0,[ApplLimit].w
    NoError:
    moveq #0,d0
    rts
.endproc

;; Makes a nonrelocatable block, as near to the zone's start as possible: the NewPtr trap.
;; In: d0 = how many bytes, d1 = the trap word, with <IN_SYSTEM> for the system's zone and <CLEAR> to set the bytes to 0
;; Out: a0 = the block's data, or 0, d0 = <ERROR_NO_MEMORY>, or 0
;; Keeps: d3-d7, a2-a6
.proc NewPtrRoutine
    jsr [EnterForZone,pc]
    suba.l a1,a1
    jsr [ReserveRoom,pc]
    jsr [MakeBlock,pc]
    beq NoMemory
    bsr ClearBlock
    NoError:
    moveq #0,d0
    Exit:
    jmp [EnterForZone::RestoreRegisters,pc]
    NoMemory:
    moveq #ERROR_NO_MEMORY,d0
    bra Exit
.endproc

;; Frees a nonrelocatable block: the DisposPtr trap.
;; In: a0 = the block's data
;; Out: d0 = <ERROR_FREE_BLOCK>, or 0
;; Keeps: d3-d7, a2-a6
.proc DisposPtrRoutine
    jsr [EnterForPointer,pc]
    Release:
    jsr [ReleaseBlock,pc]
    bra NewPtrRoutine::NoError
.endproc

;; Gets the size of a nonrelocatable block: the GetPtrSize trap.
;; In: a0 = the block's data
;; Out: d0 = the bytes, or an error below 0, a0 = without its first byte
;; Keeps: d1, d3-d7, a2-a6
.proc GetPtrSize
    jsr [EnterForPointer,pc]
    jsr [GetDataSize,pc]
    bra NewPtrRoutine::Exit
.endproc

;; Changes the size of a nonrelocatable block, which stays where it is: the SetPtrSize trap.
;; In: a0 = the block's data, d0 = how many bytes it is to have
;; Out: d0 = <ERROR_NO_MEMORY>, another error, or 0, a0 = without its first byte
;; Keeps: d1, d3-d7, a2-a6
.proc SetPtrSizeRoutine
    jsr [EnterForPointer,pc]
    jsr [ResizeBlock,pc]
    bra NewPtrRoutine::Exit
.endproc

;; Finds the heap zone of a nonrelocatable block: the PtrZone trap.
;; In: a0 = the block's data
;; Out: a0 = the <Zone>, d0 = <ERROR_FREE_BLOCK>, or 0
;; Keeps: d1, d3-d7, a2-a6
.proc PtrZone
    jsr [EnterForPointer,pc]
    movea.l a6,a0
    bra NewPtrRoutine::NoError
.endproc

;; Sets a new block's bytes to 0 if the trap word asks for it.
;; In: d1 = the trap word, with <CLEAR> for that, a0 = the block's data, d0 = how many bytes
;; Keeps: d1-d7, a0-a6
.proc ClearBlock
    btst #9,d1 ; <CLEAR>
    beq Return
    move.l a0,-[a7]
    addq.l #1,d0
    lsr.l #1,d0
    Next:
    clr.w [a0]+
    subq.l #1,d0
    bgt Next
    movea.l [a7]+,a0
    Return:
    rts
.endproc

;; Makes a relocatable block: the NewHandle trap.
;; In: d0 = how many bytes, d1 = the trap word, with <IN_SYSTEM> for the system's zone and <CLEAR> to set the bytes to 0
;; Out: a0 = the handle, or 0, d0 = <ERROR_NO_MEMORY>, or 0
;; Keeps: d3-d7, a2-a6
.proc NewHandleRoutine
    jsr [EnterForZone,pc]
    jsr [TakeMasterPointer,pc]
    bne HasMaster
    moveq #ERROR_NO_MEMORY,d0
    bra NoHandle
    HasMaster:
    jsr [MakeBlock,pc]
    beq NoRoom
    Made:
    bsr ClearBlock
    movea.l a1,a0
    NoError:
    moveq #0,d0
    Exit:
    jmp [EnterForZone::RestoreRegisters,pc]
    NoRoom:
    moveq #ERROR_NO_MEMORY,d0
    bra ReturnMaster

    ;; Frees a relocatable block and its master pointer: the DisposHandle trap. Without a block, only
    ;; the master pointer is freed.
    ;; In: a0 = the handle
    ;; Out: d0 = <ERROR_FREE_BLOCK>, or 0, a0 = 0 if there was no block
    ;; Keeps: d3-d7, a2-a6
    DisposHandleRoutine:
    jsr [EnterForHandle,pc]
    bne DisposPtrRoutine::Release
    moveq #0,d0
    ReturnMaster:
    jsr [FreeMasterPointer,pc]
    NoHandle:
    suba.l a0,a0
    bra Exit
.endproc

;; Gets the size of a relocatable block: the GetHandleSize trap.
;; In: a0 = the handle
;; Out: d0 = the bytes, or an error below 0, a0 = the handle without its first byte, or the block's data if the block
;;   isn't good
;; Keeps: d1, d3-d7, a2-a6
.proc GetHandleSizeRoutine
    jsr [EnterForHandle,pc]
    beq SetHandleSizeRoutine::NoBlock
    jsr [GetDataSize,pc]
    bra SetHandleSizeRoutine::Exit
.endproc

;; Changes the size of a relocatable block, which may move: the SetHandleSize trap.
;; In: a0 = the handle, d0 = how many bytes it is to have
;; Out: d0 = <ERROR_NO_MEMORY>, <ERROR_NO_BLOCK>, another error, or 0, a0 = as from <GetHandleSizeRoutine>
;; Keeps: d1, d3-d7, a2-a6
.proc SetHandleSizeRoutine
    jsr [EnterForHandle,pc]
    bne HasBlock
    NoBlock:
    moveq #ERROR_NO_BLOCK,d0
    bra Exit
    HasBlock:
    jsr [ResizeBlock,pc]
    Exit:
    movea.l a1,a0
    bra NewHandleRoutine::Exit
.endproc

;; Finds the heap zone of a relocatable block: the HandleZone trap.
;; In: a0 = the handle
;; Out: a0 = the <Zone>, <TheZone> for a handle without a block, d0 = <ERROR_FREE_BLOCK>, or 0
;; Keeps: d1, d3-d7, a2-a6
.proc HandleZone
    jsr [EnterForHandle,pc]
    movea.l a6,a0
    bra NewHandleRoutine::NoError
.endproc

;; Finds the handle of a relocatable block: the RecoverHandle trap.
;; In: a0 = the block's data, d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: a0 = the handle
;; Keeps: d3-d7, a2-a6
.proc RecoverHandle
    jsr [EnterForZone,pc]
    movea.l [HeapBlock::OWNER - HEAP_HEADER_BYTES,a0],a1
    adda.l a6,a1
    bra SetHandleSizeRoutine::Exit
.endproc

;; Purges a relocatable block, whose master pointer stays: the EmptyHandle trap.
;; In: a0 = the handle
;; Out: d0 = <ERROR_PURGE_LOCKED>, another error, or 0, a0 = as from <GetHandleSizeRoutine>
;; Keeps: d1, d3-d7, a2-a6
.proc EmptyHandleRoutine
    jsr [EnterForHandle,pc]
    bne HasBlock
    moveq #0,d0
    bra Exit
    HasBlock:
    jsr [PurgeBlock,pc]
    Exit:
    bra SetHandleSizeRoutine::Exit
.endproc

;; Makes a new block for a handle, in place of the one that it may have: the ReallocHandle trap.
;; In: a0 = the handle, d0 = how many bytes, d1 = the trap word, with <CLEAR> to set the bytes to 0
;; Out: d0 = <ERROR_NO_MEMORY>, <ERROR_PURGE_LOCKED>, another error, or 0, a0 = as from <GetHandleSizeRoutine>
;; Keeps: d3-d7, a2-a6
.proc ReallocHandleRoutine
    jsr [EnterForHandle,pc]
    tst.l [a1]
    beq Empty
    jsr [PurgeBlock,pc]
    bne SetHandleSizeRoutine::Exit
    move.l d2,d0

    ; A program's grow zone function can see in <GZRootHnd> which handle isn't to be freed.
    Empty:
    move.l a1,[GZRootHnd].w
    clr.l [GrowRootBlock].w
    jsr [MakeBlock,pc]
    jsr [ReleaseRoots,pc]
    move.l a0,d2
    bne.w NewHandleRoutine::Made
    moveq #ERROR_NO_MEMORY,d0
    bra SetHandleSizeRoutine::Exit
.endproc

;; Locks a relocatable block, so that it doesn't move: the HLock trap.
;; In: a0 = the handle
;; Out: d0 = <ERROR_NO_BLOCK>, <ERROR_FREE_BLOCK>, or 0, a0 = the block's data, or 0 without a block
;; Keeps: d1, d3-d7, a2-a6
.proc HLockRoutine
    jsr [EnterForHandle,pc]
    beq NoBlock
    bset #LOCKED_BIT,[a1]
    bra NoError

    ;; Unlocks a relocatable block: the HUnlock trap.
    ;; In: a0 = the handle
    ;; Out: d0 = <ERROR_NO_BLOCK>, <ERROR_FREE_BLOCK>, or 0, a0 = the block's data, or 0 without a block
    ;; Keeps: d1, d3-d7, a2-a6
    HUnlockRoutine:
    jsr [EnterForHandle,pc]
    beq NoBlock
    bclr #LOCKED_BIT,[a1]
    bra NoError

    ;; Lets a relocatable block be purged: the HPurge trap.
    ;; In: a0 = the handle
    ;; Out: d0 = <ERROR_NO_BLOCK>, <ERROR_FREE_BLOCK>, or 0, a0 = the block's data, or 0 without a block
    ;; Keeps: d1, d3-d7, a2-a6
    HPurge:
    jsr [EnterForHandle,pc]
    beq NoBlock
    bset #PURGEABLE_BIT,[a1]
    bra NoError

    ;; Keeps a relocatable block from being purged: the HNoPurge trap.
    ;; In: a0 = the handle
    ;; Out: d0 = <ERROR_NO_BLOCK>, <ERROR_FREE_BLOCK>, or 0, a0 = the block's data, or 0 without a block
    ;; Keeps: d1, d3-d7, a2-a6
    HNoPurge:
    jsr [EnterForHandle,pc]
    beq NoBlock
    bclr #PURGEABLE_BIT,[a1]
    NoError:
    moveq #0,d0
    bra Failed
    NoBlock:
    moveq #ERROR_NO_BLOCK,d0
    Failed:
    jmp [EnterForZone::RestoreRegisters,pc]
.endproc

;; Gets the address of a handle's block.
;; In: a0 = the handle
;; Out: a1 = the handle without its first byte, a0 = the block's data, or 0, d0 = the same, zero = set for 0
;; Keeps: d1-d7, a2-a6
.proc GetBlockAddress
    move.l a0,d0
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    movea.l a0,a1
    movea.l [a1],a0
    move.l a0,d0
    rts
.endproc

;; Finds the zone of a block.
;; In: a0 = the block's data, a1 = the handle of a relocatable block, without its first byte
;; Out: a6 = the zone, a0 = without its first byte, d0 = <ERROR_FREE_BLOCK>, or 0, negative = set for an
;;   error
;; Keeps: d1-d7, a1-a5
.proc FindZoneOfBlock
    move.l a0,d0
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    subq.l #HEAP_HEADER_BYTES,a0
    tst.b [a0]
    beq Free
    bmi Movable
    movea.l [HeapBlock::OWNER,a0],a6
    bra Found
    Movable:
    movea.l a1,a6
    suba.l [HeapBlock::OWNER,a0],a6
    Found:
    moveq #0,d0
    Return:
    addq.l #HEAP_HEADER_BYTES,a0
    rts
    Free:
    moveq #ERROR_FREE_BLOCK,d0
    bra Return
.endproc

;; Starts a trap's routine that is given a nonrelocatable block. It leaves d3-d7 and a2-a6 on the stack, for
;; <EnterForZone::RestoreRegisters>. If the block isn't good, the trap's routine ends here, with the error.
;; In: a0 = the block's data, d0 = a parameter
;; Out: a6 = the zone, a1 = 0, d2 = d0, a0 = without its first byte
;; Keeps: d0-d1, d3-d7, a2-a5
.proc EnterForPointer
    movea.l [a7]+,a1
    movem.l d3-d7/a2-a6,-[a7]
    move.l a1,-[a7]
    move.l d0,d2
    suba.l a1,a1
    bsr FindZoneOfBlock
    bmi EnterFailed
    move.l d2,d0
    rts
.endproc

;; Starts a trap's routine that is given a handle. A handle of 0 isn't checked: the long at address 0 is
;; then taken as its master pointer. It leaves d3-d7 and a2-a6 on the stack, for
;; <EnterForZone::RestoreRegisters>. If the block isn't good, the trap's routine ends here, with the error.
;; In: a0 = the handle, d0 = a parameter
;; Out: a1 = the handle without its first byte, a0 = the block's data, or 0, zero = set for 0, a6 = its zone, or
;;   <TheZone> without a block, d2 = d0, d7 = a0
;; Keeps: d0-d1, d3-d6, a2-a5
.proc EnterForHandle
    movea.l [a7]+,a1
    movem.l d3-d7/a2-a6,-[a7]
    move.l a1,-[a7]
    move.l d0,d2
    movea.l [TheZone].w,a6
    bsr GetBlockAddress
    beq NoBlock
    bsr FindZoneOfBlock
    bmi EnterFailed
    NoBlock:
    move.l d2,d0
    move.l a0,d7
    rts
.endproc

;; Ends a trap's routine that was given something that isn't good.
;; In: (a7) = the return address to it, and the registers for <EnterForZone::RestoreRegisters>, d0 = the error
EnterFailed:
    addq.l #4,a7
    bra EnterForZone::RestoreRegisters

;; Starts a trap's routine that works on a zone. It leaves d3-d7 and a2-a6 on the stack, for
;; <EnterForZone::RestoreRegisters>.
;; In: d1 = the trap word, with <IN_SYSTEM> for the system's zone, or else <TheZone>
;; Out: a6 = the zone
;; Keeps: d0-d7, a0, a2-a5
.proc EnterForZone
    movea.l [a7]+,a1
    movem.l d3-d7/a2-a6,-[a7]
    move.l a1,-[a7]
    movea.l [TheZone].w,a6
    btst #10,d1 ; <IN_SYSTEM>
    beq HasZone
    movea.l [SysZone].w,a6
    HasZone:
    rts

    ;; Ends a trap's routine that <EnterForPointer>, <EnterForHandle> or this one started.
    ;; Out: d3-d7 = as they were at the start, a2-a6 = the same
    ;; Keeps: d0-d2, a0-a1
    RestoreRegisters:
    movem.l [a7]+,d3-d7/a2-a6
    rts
.endproc

;; Makes a free block's header.
;; In: a0 = the block, d0 = its bytes
;; Keeps: d0-d7, a0-a6
.proc MakeFreeBlock
    move.l d0,[a0]
    clr.b [a0]
    rts
.endproc

;; Purges a relocatable block, unless it is locked.
;; In: a0 = the block's data, a1 = its handle, a6 = the zone
;; Out: d0 = <ERROR_PURGE_LOCKED>, or 0, zero = set for 0
;; Keeps: d1-d7, a0-a6
.proc PurgeBlock
    btst #LOCKED_BIT,[a1]
    bne Locked
    subq.l #HEAP_HEADER_BYTES,a0
    bsr PurgeForSure
    addq.l #HEAP_HEADER_BYTES,a0
    moveq #0,d0
    Return:
    rts
    Locked:
    moveq #ERROR_PURGE_LOCKED,d0
    bra Return
.endproc

;; Tells the zone's <Zone::PURGE_WARNING>, if it has one, that a block is to be purged.
;; In: a1 = the handle, a6 = the zone
;; Keeps: d0-d7, a0-a6
.proc WarnOfPurge
    tst.l [Zone::PURGE_WARNING,a6]
    beq Return
    movem.l d0-d2/a0-a1,-[a7]
    move.l a1,-[a7]
    movea.l [Zone::PURGE_WARNING,a6],a1
    jsr [a1]
    movem.l [a7]+,d0-d2/a0-a1
    Return:
    rts
.endproc

;; Purges a relocatable block.
;; In: a0 = the block, a1 = its handle, a6 = the zone
;; Keeps: d0-d7, a0-a6
.proc PurgeForSure
    move.l d0,-[a7]
    move.l [a0],d0
    and.l [Lo3Bytes].w,d0
    bsr WarnOfPurge
    clr.l [a1]
    bsr MakeFreeBlock
    bsr.w AddFreeBytes
    move.l [a7]+,d0
    rts
.endproc

;; Purges blocks to get a free one that is large enough, and moves blocks together if that gives one.
;; In: d0 = how many bytes, with the header, a6 = the zone
;; Out: d1 = the bytes of a free block that is large enough, or if none is, what the largest one would have after moving
;;   the blocks, a0 = the block, or 0 if none is
;; Keeps: d0, d2-d7, a1-a6
.proc PurgeForRoom
    movem.l d2/a1-a4,-[a7]
    Again:
    movea.l [a6],a3

    ; Looks for blocks between two that can't move that together have enough room free or to purge: from A0 to A2.
    lea [Zone::BLOCKS,a6],a0
    btst #ZONE_PURGE_FIRST_BIT,[Zone::FLAGS,a6]
    bne PurgeAll
    movea.l a0,a2
    moveq #0,d2
    Next:
    move.l [a2],d1
    and.l [Lo3Bytes].w,d1
    movea.l a2,a4
    adda.l d1,a2
    tst.b [a4]
    beq Counts
    bpl Fixed
    movea.l [HeapBlock::OWNER,a4],a1
    adda.l a6,a1
    tst.b [a1]
    bmi Fixed
    btst #PURGEABLE_BIT,[a1]
    beq Loop

    ; Blocks before <Zone::PURGE_FROM> aren't purged. This doesn't set the count in D2 back, which may be too high then.
    cmpa.l [Zone::PURGE_FROM,a6],a4
    bcs StartAfter
    Counts:
    add.l d1,d2
    cmp.l d0,d2
    bcs Loop
    bra PurgeNext
    Fixed:
    moveq #0,d2
    StartAfter:
    movea.l a2,a0
    Loop:
    cmpa.l a3,a2
    bcs Next

    ; If there are none, looks again from the zone's start, and if that has none either, purges all it can.
    lea [Zone::BLOCKS,a6],a0
    cmpa.l [Zone::PURGE_FROM,a6],a0
    beq PurgeAll
    move.l a0,[Zone::PURGE_FROM,a6]
    bra Again
    PurgeAll:
    movea.l a3,a2
    PurgeNext:
    move.l [a0],d1
    and.l [Lo3Bytes].w,d1
    tst.b [a0]
    bpl Skip
    movea.l [HeapBlock::OWNER,a0],a1
    adda.l a6,a1
    tst.b [a1]
    bmi Skip
    btst #PURGEABLE_BIT,[a1]
    beq Skip
    bsr.w PurgeForSure
    cmp.l d0,d1
    bcc Purged
    Skip:
    adda.l d1,a0
    move.l a0,[Zone::PURGE_FROM,a6]
    cmpa.l a2,a0
    bcs PurgeNext
    Purged:
    bsr MoveForRoom
    movem.l [a7]+,d2/a1-a4
    rts
.endproc

;; Calls the zone's <Zone::GROW>, the program's grow zone function, if there is one.
;; In: d0 = how many bytes are needed, a6 = the zone
;; Out: d2 = what it says that it freed, or 0
;; Keeps: d0-d1, d3-d7, a0-a6
.proc AskZone
    move.l [Zone::GROW,a6],d2
    beq Return
    movem.l d0-d1/d3-d7/a0-a6,-[a7]
    movea.l [Zone::GROW,a6],a1
    clr.l -[a7] ; the result
    move.l d0,-[a7]
    jsr [a1]
    move.l [a7]+,d2
    movem.l [a7]+,d0-d1/d3-d7/a0-a6
    Return:
    rts
.endproc

;; Goes on with <CompactZone>.
MoveForRoom:
    bra.w CompactZone

;; Gets a free block that is large enough, by all means: moves blocks together, has the application's zone grow, purges,
;; and asks the program.
;; In: d0 = how many bytes, with the header, d2 = 0 to only move and purge blocks, a6 = the zone
;; Out: a0 = the free block, or 0, zero = set for 0, d1 = its bytes, or what the largest one would have after moving the
;;   blocks
;; Keeps: d0, d2-d7, a1-a6
.proc MakeRoom
    movem.l d0/d2,-[a7]
    bsr MoveForRoom
    cmp.l d1,d0
    bls Return
    cmpa.l [ApplZone].w,a6
    bne Purge
    tst.l d2
    beq Purge
    bsr.w GrowApplicationZone
    bsr MoveForRoom
    cmp.l d1,d0
    bls Return
    Purge:
    bsr.w PurgeForRoom
    cmp.l d1,d0
    bls Return
    tst.l d2
    beq Return
    Ask:
    bsr AskZone
    bsr MoveForRoom
    cmp.l d1,d0
    bls Return
    tst.l d2
    bne Ask
    suba.l a0,a0
    Return:
    move.l a0,d2
    movem.l [a7]+,d0/d2
    rts
.endproc

;; Finds a free block that is large enough, from <Zone::LOOK_FROM> on. Makes one block of free ones that are side by
;; side.
;; In: d0 = how many bytes, with the header, a6 = the zone
;; Out: a0 = the block, or 0, zero = set for 0
;; Keeps: d0-d7, a1-a6
.proc FindFreeBlock
    movem.l d1-d2/a1-a2,-[a7]
    move.l [Lo3Bytes].w,d2
    lea [Zone::LOOK_FROM,a6],a2
    btst #ZONE_FROM_START_BIT,[Zone::FLAGS,a6]
    beq Again
    clr.l [a2]
    Again:
    move.l [a2],d1
    movea.l d1,a1
    bne Next
    lea [Zone::BLOCKS,a6],a1
    Next:
    move.l [a1],d1
    tst.b [a1]
    beq IsFree
    Skip:
    and.l d2,d1
    adda.l d1,a1
    bra Next
    IsFree:
    cmpa.l [a6],a1
    bcc AtEnd
    Join:
    movea.l a1,a0
    adda.l d1,a0
    tst.b [a0]
    bne HasSize
    cmpa.l [a6],a0
    bcc HasSize
    add.l [a0],d1
    move.l d1,[a1]
    bra Join
    HasSize:
    cmp.l d0,d1
    bcs Skip
    movea.l a1,a0
    bra SetNext

    ; Looks from the first block on if it hasn't yet.
    AtEnd:
    tst.l [a2]
    beq NotFound
    clr.l [a2]
    bra Again
    NotFound:
    suba.l a0,a0
    SetNext:
    move.l a0,[a2]
    movem.l [a7]+,d1-d2/a1-a2
    rts
.endproc

;; Makes a block in a zone.
;; In: d0 = how many bytes, a1 = the handle of a relocatable block, or 0 for a nonrelocatable one, a6 = the zone
;; Out: a0 = the block's data, or 0, zero = set for 0
;; Keeps: d0-d7, a1-a6
.proc MakeBlock
    movem.l d0-d5,-[a7]
    move.l d0,d4 ; the bytes without the header
    bsr.w AddHeader
    bsr FindFreeBlock
    bne HasFree
    moveq #-1,d2 ; by all means
    bsr.w MakeRoom
    bne HasFree
    suba.l a0,a0
    bra Done
    HasFree:
    move.l d0,d2
    move.l [a0],d0

    ; What the header has, and the tag's bits 6 and 7.
    move.l a1,d5
    beq Fixed
    sub.l a6,d5
    moveq #RELOCATABLE >> 6,d1
    moveq #-1,d3
    bra HasOwner
    Fixed:
    move.l a6,d5
    moveq #NONRELOCATABLE >> 6,d1
    moveq #0,d3
    HasOwner:
    bsr SplitFreeBlock
    move.l d5,[HeapBlock::OWNER,a0]
    move.l d4,d0
    bsr SetUnusedBytes
    addq.l #HEAP_HEADER_BYTES,a0
    move.l a1,d5
    beq Done
    move.l a0,[a1]
    Done:
    move.l a0,d0
    movem.l [a7]+,d0-d5
    rts
.endproc

;; Sets how many bytes at a block's end aren't used, in its tag.
;; In: a0 = the block, d0 = how many bytes the program asked for
;; Keeps: d0-d7, a0-a6
.proc SetUnusedBytes
    move.l d1,-[a7]
    move.l [a0],d1
    and.l [Lo3Bytes].w,d1
    subq.l #HEAP_HEADER_BYTES,d1
    sub.l d0,d1
    andi.b #$0F,d1
    andi.b #RELOCATABLE | NONRELOCATABLE,[a0]
    or.b d1,[a0]
    move.l [a7]+,d1
    rts
.endproc

;; Makes a block of a part of a free one. What is left stays free, unless it is too little for a block, when all is
;; used.
;; In: a0 = the free block, d0 = its bytes, d2 = how many bytes to use, with the header, d1 = the tag's bits 6 and 7,
;;   d3 = not 0, a word, for a block that <ZONE_AT_END_BIT> counts for, a6 = the zone
;; Out: a0 = the block
;; Keeps: d0-d7, a1-a6
.proc SplitFreeBlock
    movem.l d0-d2/d4/a1,-[a7]
    move.l d0,d4
    sub.l d2,d0
    movea.l a0,a1
    cmpi.l #SMALLEST_BLOCK,d0
    bcs UseAll
    tst.w d3
    beq AtStart
    tst.b [Zone::FLAGS,a6] ; <ZONE_AT_END_BIT>
    bpl AtStart
    adda.l d0,a1
    bra MakeRest
    AtStart:
    adda.l d2,a0
    MakeRest:
    bsr.w MakeFreeBlock
    bra Used
    UseAll:
    move.l d4,d2
    Used:
    move.l d2,d0
    neg.l d0
    bsr.w AddFreeBytes
    movea.l a1,a0

    ; The tag's bits go to the size's first byte.
    ror.l #2,d1
    add.l d2,d1
    move.l d1,[a0]
    movem.l [a7]+,d0-d2/d4/a1
    rts
.endproc

;; Copies bytes, by the BlockMove trap.
;; In: a0 = the bytes, a1 = where to, d0 = how many
;; Keeps: d0
.proc CopyKeepingD0
    move.l d0,-[a7]
    Trap BlockMove
    move.l [a7]+,d0
    rts
.endproc

;; Moves relocatable blocks toward the zone's start until a free block is large enough. The free blocks between two that
;; can't move become one. Unless <ZONE_MOVE_NOW_BIT> is set, it first only counts what that would give, and moves
;; nothing if it isn't enough.
;; In: d0 = how many bytes, with the header, a6 = the zone
;; Out: d1 = the bytes of the first block that is large enough, or of the largest one if none is, or what they would be,
;;   a0 = the block, or 0 if none is large enough
;; Keeps: d0, d2-d7, a1-a6
.proc CompactZone
    movem.l d0/d2-d5/a1-a4,-[a7]
    move.l d0,d3
    moveq #0,d1
    lea [Zone::BLOCKS,a6],a0
    ToNextFree:
    move.l [a0],d4
    and.l [Lo3Bytes].w,d4
    adda.l d4,a0
    cmpa.l [a6],a0
    bcc Start
    tst.b [a0]
    bne ToNextFree
    Start:
    btst #ZONE_MOVE_NOW_BIT,[Zone::FLAGS,a6]
    seq d5 ; only counts
    movea.l a0,a2

    ; A1: where the next block goes to. D2: how much is free up to here.
    NextRun:
    movea.l a0,a1
    moveq #0,d2
    Next:
    cmpa.l [a6],a0
    bcc NotFound
    move.l [a0],d0
    and.l [Lo3Bytes].w,d0
    tst.b [a0]
    beq Free
    bpl Fixed
    movea.l [HeapBlock::OWNER,a0],a3
    adda.l a6,a3
    tst.b [a3]
    bmi Fixed

    ; Moves a relocatable block down, if there is anything free before it, and its master pointer's address with it.
    tst.b d5
    bne Skip
    lea [HEAP_HEADER_BYTES,a1],a4
    move.b [a3],d4
    move.l a4,[a3]
    move.b d4,[a3]
    bsr CopyKeepingD0
    adda.l d0,a1
    bra Skip
    Free:
    add.l d0,d2
    movea.l a1,a3
    cmp.l d3,d2
    bcs Skip

    ; There is enough. If it only counted, it starts again and moves the blocks.
    tst.b d5
    beq Found
    clr.b d5
    movea.l a2,a0
    bra NextRun
    Skip:
    adda.l d0,a0
    bra Next
    Fixed:
    bsr EndFreeRun
    bra ToNextFree
    NotFound:
    suba.l a3,a3
    Found:
    bsr EndFreeRun
    movea.l a3,a0
    move.l a0,[Zone::LOOK_FROM,a6]
    movem.l [a7]+,d0/d2-d5/a1-a4
    rts
.endproc

;; Makes the free block that <CompactZone> has at a place, and counts it.
;; In: a1 = where it starts, d2 = its bytes, or 0 for none, d5 = not 0, a byte, to only count, d1 = the largest one's
;;   bytes
;; Out: d1 = the largest one's bytes, with this one
;; Keeps: d0, d2-d7, a0-a6
.proc EndFreeRun
    tst.l d2
    beq Return
    tst.b d5
    bne Compare
    move.l d2,[a1]
    Compare:
    cmp.l d2,d1
    bcc Return
    move.l d2,d1
    Return:
    rts
.endproc

;; Finds how far the application's heap zone may grow with the stack's usual room.
;; Out: d2 = the end of the memory for programs less <DefltStack>, d1 = the same, or what <FindHeapLimit::LimitToStack>
;;   has if that is less
;; Keeps: d0, d3-d7, a0-a6
.proc FindHeapLimit
    move.l [BufPtr].w,d2
    sub.l [DefltStack].w,d2

    ;; Finds how far a zone may grow with <MinStack> bytes left to the stack from where it is.
    ;; In: d2 = how far it may grow in any case
    ;; Out: d1 = the lower of the two
    ;; Keeps: d0, d2-d7, a0-a6
    LimitToStack:
    move.l a7,d1
    and.l [Lo3Bytes].w,d1
    sub.l [MinStack].w,d1
    cmp.l d2,d1
    bcs Return
    move.l d2,d1
    Return:
    rts
.endproc

;; Has a zone grow. What it gets becomes a free block.
;; In: a0 = the new place of the zone's last block, a6 = the zone
;; Keeps: d0-d7, a0-a6
.proc MoveZoneEnd
    movem.l d0/a0/a2-a3,-[a7]
    movea.l a0,a3
    movea.l [a6],a0 ; <Zone::END>
    move.l a3,d0
    sub.l a0,d0
    move.l #HEAP_END_BYTES,[a3]
    bsr.w MakeFreeBlock
    bsr.w AddFreeBytes
    move.l a3,[a6]
    movem.l [a7]+,d0/a0/a2-a3
    rts
.endproc

;; Has the application's heap zone grow, by what is needed or as far as it may.
;; In: d0 = how many bytes are needed, a6 = the zone
;; Keeps: d0-d7, a0-a6
.proc GrowApplicationZone
    movem.l d0-d2/a0,-[a7]
    addi.l #HEAP_GROWTH,d0
    andi.w #-HEAP_GROWTH,d0
    move.l [ApplLimit].w,d2
    bsr FindHeapLimit::LimitToStack
    move.l [HeapEnd].w,d2
    cmp.l d2,d1
    bls Return
    add.l d0,d2
    cmp.l d2,d1
    bcs ToLimit
    move.l d2,d1
    bra SetEnd
    ToLimit:
    move.l d1,d0
    sub.l [HeapEnd].w,d0
    cmpi.l #SMALLEST_BLOCK,d0
    bcs Return
    SetEnd:
    move.l d1,[HeapEnd].w
    movea.l d1,a0
    bsr MoveZoneEnd
    Return:
    movem.l [a7]+,d0-d2/a0
    rts
.endproc

;; Finds how many bytes a block takes: an even number, with the header, and at least <SMALLEST_BLOCK>.
;; In: d0 = how many bytes it is to have
;; Out: d0 = with the header
;; Keeps: d1-d7, a0-a6
.proc AddHeader
    addq.l #HEAP_HEADER_BYTES,d0
    addq.l #1,d0
    andi.w #$FFFE,d0
    cmpi.l #SMALLEST_BLOCK,d0
    bcc Return
    moveq #SMALLEST_BLOCK,d0
    Return:
    rts
.endproc

;; Finds how many bytes of a block a program uses.
;; In: a0 = the block's data
;; Out: d0 = the bytes
;; Keeps: d1-d7, a0-a6
.proc GetDataSize
    move.l d1,-[a7]
    subq.l #HEAP_HEADER_BYTES,a0
    moveq #$0F,d1
    and.b [a0],d1
    move.l [a0],d0
    and.l [Lo3Bytes].w,d0
    subq.l #HEAP_HEADER_BYTES,d0
    sub.l d1,d0
    addq.l #HEAP_HEADER_BYTES,a0
    move.l [a7]+,d1
    rts
.endproc

;; Says that a grow zone function may free any block again.
;; Keeps: d0-d7, a0-a6
.proc ReleaseRoots
    clr.l [GZRootHnd].w
    clr.l [GrowRootBlock].w
    rts
.endproc

;; Changes a block's size. To get larger, it takes the free block after it, or has the blocks after
;; it moved, or, if it is relocatable and not locked, moves to another place.
;; In: a0 = the block's data, a1 = its handle, or 0 for a nonrelocatable one, d0 = how many bytes it is to have,
;;   a6 = the zone
;; Out: d0 = <ERROR_NO_MEMORY>, or 0
;; Keeps: d1-d7, a0-a6
.proc ResizeBlock
    movem.l d1-d5/a0-a2,-[a7]
    move.b [a1],-[a7] ; the master pointer's flags; for a nonrelocatable block, the byte at address 0
    move.l d0,d1
    bsr AddHeader
    move.l d0,d3
    bsr GetDataSize
    cmp.l d0,d1
    beq.w NoError
    movea.l a0,a2
    subq.l #HEAP_HEADER_BYTES,a2
    move.l [a2],d2
    and.l [Lo3Bytes].w,d2
    move.l d2,d4
    cmp.l d2,d3
    beq SetUnused
    bcs Shrink
    move.l a1,[GZRootHnd].w
    move.l a0,[GrowRootBlock].w

    ; Makes room right after it, while it is locked.
    movea.l a2,a0
    move.l d3,d0
    sub.l d2,d0
    adda.l d2,a2
    bset #LOCKED_BIT,[a1]
    bsr.w ClearPlace
    bclr #LOCKED_BIT,[a1]
    move.l a2,d4
    bne HasRoom
    move.l a1,d4
    beq NoMemory
    tst.b [a7]
    bmi NoMemory
    move.l d1,d0
    bsr.w MoveToNewBlock
    bsr ReleaseRoots
    bra Return
    NoMemory:
    bsr ReleaseRoots
    moveq #ERROR_NO_MEMORY,d0
    bra Return

    ; Joins the two. What is too much is cut off again.
    HasRoom:
    bsr ReleaseRoots
    move.l [a2],d0
    move.l d0,d4
    add.l d2,d4
    movea.l a0,a2
    move.b [a2],d5
    move.l d4,[a2]
    move.b d5,[a2]
    neg.l d0
    bsr AddFreeBytes
    Shrink:
    sub.l d3,d4
    cmpi.l #SMALLEST_BLOCK,d4
    bcs SetUnused
    movea.l a2,a0
    adda.l d3,a0
    move.b [a2],d5
    move.l d3,[a2]
    move.b d5,[a2]
    move.l d4,d0
    bsr.w MakeFreeBlock
    bsr AddFreeBytes
    SetUnused:
    movea.l a2,a0
    move.l d1,d0
    bsr.w SetUnusedBytes
    NoError:
    moveq #0,d0
    Return:
    move.b [a7]+,[a1]
    movem.l [a7]+,d1-d5/a0-a2
    rts
.endproc

;; Adds to the count of a zone's free bytes. The computer stops with <FREE_BYTES_ERROR> if it gets below 0.
;; In: d0 = how many, a6 = the zone
;; Keeps: d0-d7, a0-a6
.proc AddFreeBytes
    add.l d0,[Zone::FREE_BYTES,a6]
    bmi Failed
    rts
    Failed:
    moveq #FREE_BYTES_ERROR,d0
    Trap SysError
.endproc

;; Gets a free master pointer, and makes more if there is none.
;; In: a6 = the zone
;; Out: a1 = it, or 0, zero = set for 0
;; Keeps: d0-d7, a0, a3-a6
.proc TakeMasterPointer
    movem.l d0/a0,-[a7]
    movea.l [Zone::FREE_MASTERS,a6],a1
    move.l a1,d0
    bne HasMaster
    bsr MakeMasterPointers
    beq Return
    HasMaster:
    move.l [a1],[Zone::FREE_MASTERS,a6]
    move.l a1,d0
    Return:
    movem.l [a7]+,d0/a0
    rts
.endproc

;; Makes a block of master pointers, <Zone::MASTERS> of them, and puts them in the zone's list.
;; In: a6 = the zone
;; Out: a1 = the last of them, the first of the list, or 0, zero = set for 0, a2 = changed
;; Keeps: d0-d7, a0, a3-a6
.proc MakeMasterPointers
    movem.l d0-d1/a0,-[a7]
    move.w [Zone::MASTERS,a6],d0
    ext.l d0
    bgt HasCount
    moveq #USUAL_MASTERS,d0
    HasCount:
    move.l d0,d1
    asl.l #2,d0
    bsr ReserveRoom
    suba.l a1,a1
    bsr.w MakeBlock
    beq Done
    movea.l a0,a1
    Next:
    bsr FreeMasterPointer
    addq.l #4,a1
    subq.w #1,d1
    bne Next
    subq.l #4,a1
    Done:
    move.l a1,d0
    movem.l [a7]+,d0-d1/a0
    rts
.endproc

;; Puts a master pointer in the zone's list of free ones.
;; In: a1 = it, a6 = the zone
;; Keeps: d0-d7, a0-a6
.proc FreeMasterPointer
    move.l [Zone::FREE_MASTERS,a6],[a1]
    move.l a1,[Zone::FREE_MASTERS,a6]
    rts
.endproc

;; Makes a free block as near to a zone's start as possible, by moving and purging blocks. The application's zone grows
;; once if there is no place.
;; In: d0 = how many bytes, without a header, a6 = the zone
;; Out: a2 = the free block, or 0
;; Keeps: d0-d7, a0-a1, a3-a6
.proc ReserveRoom
    movem.l d0-d3/a0-a1/a3,-[a7]
    bsr.w AddHeader
    cmpa.l [ApplZone].w,a6
    seq d3 ; $FF for the application's zone, 0 when that has grown
    Again:
    lea [Zone::BLOCKS,a6],a0
    movea.l [a6],a3
    movea.l a0,a2
    moveq #0,d2
    Next:
    move.l [a0],d1
    and.l [Lo3Bytes].w,d1
    tst.b [a0]
    beq Counts
    bpl Fixed
    movea.l [HeapBlock::OWNER,a0],a1
    adda.l a6,a1
    tst.b [a1]
    bmi Fixed
    Counts:
    add.l d1,d2
    adda.l d1,a0
    cmp.l d0,d2
    bcs Loop
    bsr ClearPlace
    move.l a2,d2
    bne Done
    bra StartHere
    Fixed:
    adda.l d1,a0
    StartHere:
    movea.l a0,a2
    moveq #0,d2
    Loop:
    cmpa.l a3,a0
    bcs Next
    addq.b #1,d3
    bne NotFound
    bsr.w GrowApplicationZone
    bra Again
    NotFound:
    suba.l a2,a2
    Done:
    movem.l [a7]+,d0-d3/a0-a1/a3
    rts
.endproc

;; Makes a free block at a place, by moving the relocatable blocks from there on elsewhere, or purging them.
;; In: a2 = the block at the place, d0 = how many bytes, a6 = the zone
;; Out: a2 = the same, free, with at least as many bytes, or 0. What could be freed is one block in any case.
;; Keeps: d0-d7, a0-a1, a3-a6
.proc ClearPlace
    movem.l d0-d3/a0-a1/a3,-[a7]
    move.l d0,d1
    movea.l a2,a3
    moveq #0,d3
    Next:
    cmp.l d1,d3
    bcc End
    cmpa.l [a6],a3
    bcc End
    tst.b [a3]
    beq Freed
    bpl End
    movea.l [HeapBlock::OWNER,a3],a1
    adda.l a6,a1
    move.b [a1],d2
    bmi End
    bsr MoveOutOfPlace
    beq Freed
    btst #PURGEABLE_BIT,d2
    beq End
    movea.l [a1],a0
    subq.l #HEAP_HEADER_BYTES,a0
    bsr.w PurgeForSure
    Freed:
    movea.l a3,a0
    move.l [a0],d0
    cmpa.l [Zone::LOOK_FROM,a6],a0
    bne Count
    clr.l [Zone::LOOK_FROM,a6]
    Count:
    add.l d0,d3
    adda.l d0,a3
    bra Next
    End:
    and.l [Lo3Bytes].w,d3
    beq Compare
    move.l d3,[a2]
    Compare:
    cmp.l d1,d3
    bcc Return
    suba.l a2,a2
    Return:
    clr.l [Zone::LOOK_FROM,a6]
    movem.l [a7]+,d0-d3/a0-a1/a3
    rts
.endproc

;; Moves a relocatable block elsewhere, and not to the place that <ClearPlace> makes free, which is a nonrelocatable
;; block for as long.
;; In: a1 = the handle, a2 = the place, d3 = how many bytes are free there, a6 = the zone
;; Out: d0 = <ERROR_NO_MEMORY>, or 0, zero = set for 0
;; Keeps: d1-d7, a0-a6
.proc MoveOutOfPlace
    move.l a0,-[a7]
    move.l d3,d0
    beq HasPlace
    move.l d3,[a2]
    ori.l #NONRELOCATABLE << 24,[a2]
    move.l a6,[HeapBlock::OWNER,a2]
    neg.l d0
    bsr.w AddFreeBytes
    HasPlace:
    movea.l [a1],a0
    bsr.w GetDataSize
    bsr MoveToNewBlock
    movea.l d0,a0
    move.l d3,d0
    beq Done
    move.l d3,[a2]
    bsr.w AddFreeBytes
    Done:
    move.l a0,d0
    movea.l [a7]+,a0
    rts
.endproc

;; Moves a relocatable block's data to a new block, and frees the old one.
;; In: a1 = the handle, d0 = how many bytes the new one is to have, a6 = the zone
;; Out: d0 = <ERROR_NO_MEMORY>, or 0
;; Keeps: d1-d7, a0-a6
.proc MoveToNewBlock
    movem.l d1/a0-a2,-[a7]
    movea.l a1,a2
    move.l a1,[MovedHandle].w
    move.b [a2],d1
    bclr #PURGEABLE_BIT,[a2]
    suba.l a1,a1
    bsr.w MakeBlock
    beq NoMemory

    ; To get room, the block itself may have been purged. Then the new one is freed again.
    tst.l [a2]
    beq Free
    movea.l a0,a1
    movea.l [a2],a0
    bsr.w GetDataSize
    bsr.w CopyKeepingD0

    ; Exchanges the two's tags, so that the new one is relocatable, and the old one isn't any more.
    subq.l #HEAP_HEADER_BYTES,a0
    moveq #(RELOCATABLE | NONRELOCATABLE) - 256,d0
    eor.b d0,[a0]
    addq.l #4,a0
    subq.l #HEAP_HEADER_BYTES,a1
    eor.b d0,[a1]
    addq.l #4,a1
    move.l [a0],[a1]+ ; <HeapBlock::OWNER>
    move.l a1,[a2]
    move.b d1,[a2]
    move.l a6,[a0]+
    Free:
    bsr ReleaseBlock
    moveq #0,d0
    Return:
    clr.l [MovedHandle].w
    movem.l [a7]+,d1/a0-a2
    rts
    NoMemory:
    move.b d1,[a2]
    moveq #ERROR_NO_MEMORY,d0
    bra Return
.endproc

;; Frees a block, and the master pointer of a relocatable one. A free block is left alone.
;; In: a0 = the block's data, a6 = the zone
;; Keeps: d0-d7, a0-a6
.proc ReleaseBlock
    movem.l d0-d1/a0-a1,-[a7]
    subq.l #HEAP_HEADER_BYTES,a0
    move.l [a0],d0
    move.l d0,d1
    and.l [Lo3Bytes].w,d0
    eor.l d0,d1
    beq Return
    bpl Free
    movea.l [HeapBlock::OWNER,a0],a1
    adda.l a6,a1
    bsr.w FreeMasterPointer
    Free:
    bsr.w MakeFreeBlock
    bsr.w AddFreeBytes
    Return:
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc
