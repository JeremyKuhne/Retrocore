; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Memory Manager ($40FEE4-$410CBF and $40A3CA-$40B28B)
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
;; The routines of the traps set <MemErr>. `,SYS` with a trap, which is <IN_SYSTEM>, takes the system's zone instead of
;; <TheZone>. *Inside Macintosh*, Volumes II (INSIDEMAC2) and III (INSIDEMAC3), describes the zones and the calls.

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
    ;; How the zone is used, of which the first byte's bits count here: <ZONE_CLOSED_BIT> and those after it.
    ;; Also: flags (INSIDEMAC3)
    FLAGS = 22
    ;; A routine that is told of each block to be purged, or 0.
    ;; Also: purgeProc (INSIDEMAC3)
    PURGE_WARNING = 40
    ;; The routine to call when there is no room, <AskForRoom>.
    ;; Also: sparePtr (INSIDEMAC3)
    ASK = 44
    ;; The free block to start to look from, or 0 for the first block.
    ;; Also: allocPtr (INSIDEMAC3)
    LOOK_FROM = 48
    ;; The first block. It has master pointers, and so is nonrelocatable.
    ;; Also: heapData (INSIDEMAC3)
    BLOCKS = 52
.endenum

;; Of <Zone::FLAGS>, set for a zone whose blocks can't be freed or made smaller.
ZONE_CLOSED_BIT = 0

;; Of <Zone::FLAGS>, set to call the program's grow zone function even while some other block than <GZRootHnd>'s is
;; being moved.
ZONE_ASK_ALWAYS_BIT = 2

;; Of <Zone::FLAGS>, set not to try <ResrvMemRoutine> before the program's grow zone function.
ZONE_NO_RESERVE_BIT = 3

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

;; The bytes of the trap dispatcher's on the stack that <StackSpace> doesn't count.
DISPATCHER_BYTES = 24

;; How much the application's heap zone grows by, at least.
HEAP_GROWTH = $0400

;; The room that <MoveHHiRoutine> needs on the stack, and how much of it is left as it is.
.enum MoveStack
    NEEDED = $0400
    LEFT = $0380
.endenum

;; The frame of <MoveHHiRoutine>, from A5.
.enum MoveFrame
    ;; The block's <HeapBlock::SIZE>.
    SIZE = 0
    ;; How many bytes are in the buffer.
    USED = 4
    ;; The bytes of the buffer.
    ROOM = 8
    ;; Where the block's data was.
    ADDRESS = 12
    ;; The first byte of its master pointer.
    MASTER = 16
    .if SE_ROM
    ;; The <TheZone> of the caller: while blocks are moved, it is the block's.
    ZONE = 18
    .endif
    BUFFER = 18 + SE_ROM * 4
.endenum

;; The number of <SysError> for a zone with less than no free bytes.
;; Also: negZcbFreeErr (INSIDEMAC5)
FREE_BYTES_ERROR = 33

;; The result for a zone with <ZONE_CLOSED_BIT> set.
;; Also: memROZErr (INSIDEMAC4)
ERROR_ZONE_CLOSED = -99

;; The result for a handle of 0, or whose master pointer is.
;; Also: nilHandleErr (INSIDEMAC3)
ERROR_NO_BLOCK = -109

;; The result for a free block.
;; Also: memWZErr (INSIDEMAC3)
ERROR_FREE_BLOCK = -111

;; The result for a block that is to be purged but is locked.
;; Also: memPurErr (INSIDEMAC3)
ERROR_PURGE_LOCKED = -112

;; The result for a block that isn't in a zone.
;; Also: memAZErr (INSIDEMAC2)
ERROR_NO_ZONE = -113

;; The result for an address that isn't a relocatable block's.
;; Also: memBCErr (INSIDEMAC2)
ERROR_NO_HANDLE = -115

;; The result for a block that is to be moved but is locked.
;; Also: memLockedErr (INSIDEMAC3)
ERROR_LOCKED_BLOCK = -117

;; Makes the application's heap zone anew, empty: the InitApplZone trap. Writes to the disks what is left to write, as a
;; program that ends may have files open, and finds the packages.
;; Out: d0 = 0
;; Keeps: d3-d7, a2-a6
.proc InitApplZoneRoutine
    move.l [HeapNotify].w,d0
    ble NoRoutine
    movea.l d0,a0
    jsr [a0]

    ; What was in the heap has gone.
    NoRoutine:
    move.w #$FFFF,[NoWindows].w
    clr.l [MenuList].w
    .if SE_ROM
    move.l [MinusOne].w,[LastExtraSpace].w
    .else
    clr.l [LastFOND].w
    move.w #$FFFF,[LastFamily].w
    .endif
    st [SEvtEnb].w
    moveq #PARAMETER_BLOCK_BYTES / 2 - 1,d0
    Clear:
    clr.w -[a7]
    dbf d0,Clear
    movea.l a7,a0

    ; Goes through the volumes whose disk is in a drive.
    move.l [VCBQHdr + Queue::HEAD].w,d0
    Next:
    beq Flushed
    movea.l d0,a1
    move.w [MountedVolume::DRIVE,a1],[IoParam::VOLUME,a0]
    beq Skip
    Trap FlushVol
    Skip:
    move.l [a1],d0
    bra Next
    Flushed:
    adda.w #PARAMETER_BLOCK_BYTES,a7
    bsr.w MakeApplicationZone
    Trap InitAllPacks
    moveq #0,d0
    move.w d0,[MemErr].w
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
    move.l [a1]+,d1 ; <ZoneRequest::END>
    and.l [Lo3Bytes].w,d1
    .if SE_ROM
    andi.w #~3 & $FFFF,d1 ; to a multiple of 4
    .endif
    movea.l d1,a3

    ; Raises <HeapCeiling> to this one's end, unless that is above the stack.
    cmpa.l [HeapCeiling].w,a3
    blt MakeEnd
    move.l a7,d1
    and.l [Lo3Bytes].w,d1
    cmpa.l d1,a3
    bgt MakeEnd
    move.l a3,[HeapCeiling].w

    ; The last block, and one free block from the start to there.
    MakeEnd:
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
    lea [AskForRoom,pc],a1
    move.l a1,[Zone::ASK - Zone::MASTERS,a2]
    move.w d1,[a2]+ ; <Zone::MASTERS>
    move.w [ZoneFlags].w,[a2]+ ; <Zone::FLAGS>
    jsr [MakeFreeBlock,pc]
    jsr [MakeMasterPointers,pc]
    .if SE_ROM

    ; In a zone that doesn't start at a multiple of 4, makes the first block, of the master pointers, 2 bytes longer, so
    ; that all blocks after it start at one.
    move.l a6,d0
    btst #1,d0
    beq Aligned
    subq.l #2,[Zone::FREE_BYTES,a6]
    lea [Zone::BLOCKS,a6],a0
    movea.l a0,a1
    move.l [a0],d0
    and.l [Lo3Bytes].w,d0
    adda.l d0,a1
    addq.b #2,[a0] ; how many bytes at its end aren't used
    addq.l #2,[a0] ; its size
    subq.l #2,[a1] ; the free block after it
    move.l [a1],[2,a1]
    addq.l #2,a1
    move.l a1,[Zone::LOOK_FROM,a6]
    Aligned:
    .endif
    movem.l [a7]+,a2-a3/a6
    NoError:
    moveq #0,d0
    move.w d0,[MemErr].w
    rts
.endproc

;; Gets the heap zone in use: the GetZone trap.
;; Out: a0 = <TheZone>, d0 = 0
;; Keeps: d1-d7, a1-a6
GetZone:
    movea.l [TheZone].w,a0
    bra InitZoneRoutine::NoError

;; Sets the heap zone to use: the SetZone trap.
;; In: a0 = the zone
;; Out: d0 = 0
;; Keeps: d1-d7, a0-a6
SetZone:
    move.l a0,[TheZone].w
    bra InitZoneRoutine::NoError

;; Finds how large a block would be free if all were moved together, without moving any: the MaxBlock trap.
;; In: d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: d0 = the bytes, a0 = 0
;; Keeps: d3-d7, a2-a6
.proc MaxBlock
    move.l #MOST_BYTES,d0
    jsr [EnterForZone,pc]
    moveq #1,d1
    bra Start

    ;; Moves blocks together until a free one is large enough: the CompactMem trap.
    ;; In: d0 = how many bytes, d1 = the trap word, with <IN_SYSTEM> for the system's zone
    ;; Out: d0 = the bytes of the free block that is large enough, or of the largest one if none is, a0 = the block,
    ;;   after its header, or 0 if none is large enough
    ;; Keeps: d3-d7, a2-a6
    CompactMemRoutine:
    jsr [EnterForZone,pc]
    moveq #0,d1
    Start:
    jsr [AddHeader,pc]

    ; Sets for a moment if blocks are to be moved at once, or only counted.
    lea [Zone::FLAGS,a6],a1
    move.b [a1],d2
    tst.b d1
    bne OnlyCount
    bset #ZONE_MOVE_NOW_BIT,[a1]
    bra Compact
    OnlyCount:
    bclr #ZONE_MOVE_NOW_BIT,[a1]
    Compact:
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
    jmp [ExitWithResult,pc]
.endproc

;; Finds how much room there would be if all blocks that can be were purged: the PurgeSpace trap.
;; In: d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: d0 = the bytes of all, a0 = the most of them in one piece
;; Keeps: d3-d7, a2-a6
.proc PurgeSpace
    jsr [EnterForZone,pc]
    jsr [MeasurePurgeable,pc]
    bra MaxBlock::ExitZone
.endproc

;; Gets how many bytes a zone's free blocks have: the FreeMem trap.
;; In: d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: d0 = the bytes
;; Keeps: d3-d7, a0, a2-a6
.proc FreeMem
    jsr [EnterForZone,pc]
    move.l [Zone::FREE_BYTES,a6],d0
    bra MaxBlock::ExitZone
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
    bra MaxBlock::CheckBlock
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
    jmp [ExitWithResult,pc]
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
    ;; Out: d0 = <ERROR_NO_MEMORY> if the zone goes further already, or 0, a0 = without its first byte
    ;; Keeps: d2-d7, a2-a6
    SetApplLimitRoutine:
    move.l a0,d0
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    move.l a0,[ApplLimit].w
    move.l a0,[HeapCeiling].w
    movea.l [ApplZone].w,a1
    movea.l [a1],a1 ; <Zone::END>
    moveq #ERROR_NO_MEMORY,d0
    cmpa.l a0,a1
    bhi SetError
    NoError:
    moveq #0,d0
    SetError:
    move.w d0,[MemErr].w
    rts
.endproc

;; Finds how much room there is between the application's heap zone and the stack: the StackSpace trap.
;; Out: d0 = the bytes
;; Keeps: d1-d7, a1-a6
.proc StackSpace
    moveq #DISPATCHER_BYTES,d0
    add.l a7,d0
    .if SE_ROM
    andi.w #~3 & $FFFF,d0 ; to a multiple of 4
    .endif
    movea.l [ApplZone].w,a0
    sub.l [a0],d0
    clr.w [MemErr].w
    rts
.endproc

;; Has the application's heap zone grow as far as it may: the MaxApplZone trap. All that it grows by becomes one free
;; block.
;; Out: d0 = 0
;; Keeps: d3-d7, a2-a6
.proc MaxApplZone
    move.l [ApplLimit].w,d0
    .if SE_ROM
    andi.w #~3 & $FFFF,d0 ; to a multiple of 4
    .endif
    move.l d0,d1
    lea [HeapEnd].w,a1
    sub.l [a1],d0
    moveq #SMALLEST_BLOCK,d2
    cmp.l d2,d0
    bcs Done
    movea.l [a1],a0
    move.l d0,[a0] ; <HeapBlock::SIZE>
    move.l d1,[a1]
    movea.l d1,a0
    movea.l [ApplZone].w,a1
    move.l a0,[a1] ; <Zone::END>
    move.l d2,[a0]
    add.l d0,[Zone::FREE_BYTES,a1]
    Done:
    bra SetGrowZoneRoutine::NoError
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
    jmp [ExitWithResult,pc]
    NoMemory:
    moveq #ERROR_NO_MEMORY,d0
    bra Exit
.endproc

;; Frees a nonrelocatable block: the DisposPtr trap.
;; In: a0 = the block's data
;; Out: d0 = <ERROR_FREE_BLOCK>, <ERROR_NO_ZONE>, <ERROR_ZONE_CLOSED> or 0
;; Keeps: d3-d7, a2-a6
.proc DisposPtrRoutine
    jsr [EnterForPointer,pc]
    Release:
    btst #ZONE_CLOSED_BIT,[Zone::FLAGS,a6]
    bne Closed
    jsr [ReleaseBlock,pc]
    bra NewPtrRoutine::NoError
    Closed:
    moveq #ERROR_ZONE_CLOSED,d0
    bra NewPtrRoutine::Exit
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
;; Out: a0 = the <Zone>, d0 = <ERROR_FREE_BLOCK>, <ERROR_NO_ZONE> or 0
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

;; Makes a handle without a block: the NewEmptyHandle trap.
;; In: d1 = the trap word, with <IN_SYSTEM> for the system's zone
;; Out: a0 = the handle, whose master pointer is 0, or 0, d0 = <ERROR_NO_MEMORY>, or 0
;; Keeps: d3-d7, a2-a6
.proc NewEmptyHandle
    jsr [EnterForZone,pc]
    jsr [TakeMasterPointer,pc]
    beq NewHandleRoutine::NoMemory
    movea.l a1,a0
    clr.l [a0]
    moveq #0,d0
    jmp [ExitWithResult,pc]
.endproc

;; Makes a relocatable block: the NewHandle trap.
;; In: d0 = how many bytes, d1 = the trap word, with <IN_SYSTEM> for the system's zone and <CLEAR> to set the bytes to 0
;; Out: a0 = the handle, or 0, d0 = <ERROR_NO_MEMORY>, or 0
;; Keeps: d3-d7, a2-a6
.proc NewHandleRoutine
    jsr [EnterForZone,pc]
    jsr [TakeMasterPointer,pc]
    bne HasMaster
    NoMemory:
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
    jmp [ExitWithResult,pc]
    NoRoom:
    moveq #ERROR_NO_MEMORY,d0
    bra ReturnMaster

    ;; Frees a relocatable block and its master pointer: the DisposHandle trap. A handle of 0 is left alone.
    ;; In: a0 = the handle
    ;; Out: d0 = <ERROR_FREE_BLOCK>, <ERROR_NO_ZONE>, <ERROR_ZONE_CLOSED> or 0, a0 = 0 if there was no block
    ;; Keeps: d3-d7, a2-a6
    DisposHandleRoutine:
    jsr [EnterForHandle,pc]
    bne DisposPtrRoutine::Release
    move.l a1,d0
    beq NoHandle
    btst #ZONE_CLOSED_BIT,[Zone::FLAGS,a6]
    bne Closed
    moveq #0,d0
    ReturnMaster:
    jsr [FreeMasterPointer,pc]
    NoHandle:
    suba.l a0,a0
    bra Exit
    Closed:
    clr.l [a1]
    bra NoError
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
;; Out: a0 = the <Zone>, or for a handle without a block <TheZone>, or in the Macintosh SE as
;;   <EnterForHandle> gives it, d0 = <ERROR_FREE_BLOCK>, <ERROR_NO_ZONE> or 0
;; Keeps: d1, d3-d7, a2-a6
.proc HandleZone
    jsr [EnterForHandle,pc]
    movea.l a6,a0
    bra NewHandleRoutine::NoError
.endproc

;; Finds the handle of a relocatable block: the RecoverHandle trap. The result goes to <MemErr> only.
;; In: a0 = the block's data, d1 = the trap word, with <IN_SYSTEM> for the system's zone, or in the Macintosh SE for the
;;   one of the system's and the program's that the block is in
;; Out: a0 = the handle
;; Keeps: d3-d7, a2-a6
.proc RecoverHandle
    .if SE_ROM
    jsr [EnterForZone::ForBlock,pc]
    .else
    jsr [EnterForZone,pc]
    .endif
    movea.l [HeapBlock::OWNER - HEAP_HEADER_BYTES,a0],a1
    adda.l a6,a1
    move.l [a1],d2
    and.l [Lo3Bytes].w,d2
    move.l a0,d1
    and.l [Lo3Bytes].w,d1
    sub.l d1,d2
    beq SetResult
    moveq #ERROR_NO_HANDLE,d2
    SetResult:
    move.w d2,[MemErr].w
    movea.l a1,a0
    jmp [ExitWithResult::RestoreRegisters,pc]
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
;; Out: d0 = <ERROR_NO_MEMORY>, <ERROR_PURGE_LOCKED>, <ERROR_ZONE_CLOSED>, another error, or 0, a0 = as from
;;   <GetHandleSizeRoutine>
;; Keeps: d3-d7, a2-a6
.proc ReallocHandleRoutine
    jsr [EnterForHandle,pc]
    tst.l [a1]
    beq Empty
    btst #ZONE_CLOSED_BIT,[Zone::FLAGS,a6]
    bne Closed
    jsr [PurgeBlock,pc]
    bne SetHandleSizeRoutine::Exit
    move.l d2,d0

    ; A grow zone function must not free this handle.
    Empty:
    move.l a1,[GZRootHnd].w
    clr.l [GrowRootBlock].w
    jsr [MakeBlock,pc]
    jsr [ReleaseRoots,pc]
    move.l a0,d2
    bne.w NewHandleRoutine::Made
    moveq #ERROR_NO_MEMORY,d0
    bra SetHandleSizeRoutine::Exit

    ; In a closed zone, the answer is the same for a block that would fit in the old one's place.
    Closed:
    jsr [GetDataSize,pc]
    cmp.l d0,d2
    bhi TooLarge
    moveq #ERROR_ZONE_CLOSED,d0
    bra SetHandleSizeRoutine::Exit
    TooLarge:
    moveq #ERROR_ZONE_CLOSED,d0
    bra.w SetHandleSizeRoutine::Exit
.endproc

;; Locks a relocatable block, so that it doesn't move: the HLock trap.
;; In: a0 = the handle. Nothing happens for 0.
;; Out: d0 = <ERROR_NO_BLOCK>, or 0
;; Keeps: d1-d7, a0, a2-a6
.proc HLockRoutine
    bsr GetMasterPointer
    beq NoBlock
    bset #LOCKED_BIT,[a1]
    bra NoError

    ;; Unlocks a relocatable block: the HUnlock trap.
    ;; In: a0 = the handle. Nothing happens for 0.
    ;; Out: d0 = <ERROR_NO_BLOCK>, or 0
    ;; Keeps: d1-d7, a0, a2-a6
    HUnlockRoutine:
    bsr GetMasterPointer
    beq NoBlock
    bclr #LOCKED_BIT,[a1]
    bra NoError

    ;; Lets a relocatable block be purged: the HPurge trap.
    ;; In: a0 = the handle. Nothing happens for 0.
    ;; Out: d0 = <ERROR_NO_BLOCK>, or 0
    ;; Keeps: d1-d7, a0, a2-a6
    HPurge:
    bsr GetMasterPointer
    beq NoBlock
    bset #PURGEABLE_BIT,[a1]
    bra NoError

    ;; Keeps a relocatable block from being purged: the HNoPurge trap.
    ;; In: a0 = the handle. Nothing happens for 0.
    ;; Out: d0 = <ERROR_NO_BLOCK>, or 0
    ;; Keeps: d1-d7, a0, a2-a6
    HNoPurge:
    bsr GetMasterPointer
    beq NoBlock
    bclr #PURGEABLE_BIT,[a1]
    NoError:
    moveq #0,d0
    bra SetError
    NoBlock:
    moveq #ERROR_NO_BLOCK,d0
    SetError:
    move.w d0,[MemErr].w
    rts
.endproc

.if SE_ROM
;; Marks a relocatable block as a resource: the HSetRBit trap.
;; In: a0 = the handle. Nothing happens for 0.
;; Out: d0 = <ERROR_NO_BLOCK>, or 0
;; Keeps: d1-d7, a0, a2-a6
.proc HSetRBitRoutine
    bsr GetMasterPointer
    beq HLockRoutine::NoBlock
    bset #RESOURCE_BLOCK_BIT,[a1]
    bra HLockRoutine::NoError
.endproc

;; Takes that mark off a relocatable block: the HClrRBit trap.
;; In: a0 = the handle. Nothing happens for 0.
;; Out: d0 = <ERROR_NO_BLOCK>, or 0
;; Keeps: d1-d7, a0, a2-a6
.proc HClrRBitRoutine
    bsr GetMasterPointer
    beq HLockRoutine::NoBlock
    bclr #RESOURCE_BLOCK_BIT,[a1]
    bra HLockRoutine::NoError
.endproc
.endif

;; Gets a handle's master pointer. For a handle of 0, returns to its caller's caller, with d0 = 0.
;; In: a0 = the handle
;; Out: a1 = the handle without its first byte, d0 = the master pointer, zero = set for 0
;; Keeps: d1-d7, a0, a2-a6
.proc GetMasterPointer
    move.l a0,d0
    and.l [Lo3Bytes].w,d0
    bne HasHandle
    addq.l #4,a7
    rts
    HasHandle:
    movea.l d0,a1
    move.l [a1],d0
    rts
.endproc

.if SE_ROM
;; Gets a relocatable block's bits, <LOCKED_BIT>, <PURGEABLE_BIT> and <RESOURCE_BLOCK_BIT>: the HGetState trap.
;; In: a0 = the handle
;; Out: d0 = the master pointer's first byte, or <ERROR_NO_BLOCK>, or 0 for a handle of 0
;; Keeps: d1-d7, a0, a2-a6
.proc HGetStateRoutine
    bsr GetMasterPointer
    beq HLockRoutine::NoBlock
    moveq #0,d0
    move.b [a1],d0
    clr.w [MemErr].w
    rts
.endproc

;; Sets a relocatable block's bits, as <HGetStateRoutine> gives them: the HSetState trap.
;; In: a0 = the handle, d0 = the master pointer's first byte. Nothing happens for a handle of 0.
;; Out: d0 = <ERROR_NO_BLOCK>, or 0, d1 = changed
;; Keeps: d2-d7, a0, a2-a6
.proc HSetStateRoutine
    move.b d0,d1
    bsr GetMasterPointer
    beq HLockRoutine::NoBlock
    move.b d1,[a1]
    bra HLockRoutine::NoError
.endproc
.endif

;; Makes more master pointers in <TheZone>: the MoreMasters trap.
;; Out: d0 = <ERROR_NO_MEMORY>, or 0
;; Keeps: d1-d7, a0, a3-a6
.proc MoreMasters
    move.l a6,-[a7]
    movea.l [TheZone].w,a6
    moveq #0,d0
    jsr [MakeMasterPointers,pc]
    bne Done
    moveq #ERROR_NO_MEMORY,d0
    Done:
    movea.l [a7]+,a6
    move.w d0,[MemErr].w
    rts
    .if SE_ROM


    ;; Clears an address's high byte, where the pointer that a handle leads to has flags: the StripAddress trap of the
    ;; Macintosh SE. The Macintosh Plus has neither.
    ;; In: d0 = the address
    ;; Out: d0 = without its high byte
    ;; Keeps: d1-d7, a0-a7
    StripAddressRoutine:
    and.l [Lo3Bytes].w,d0
    rts
    .endif
.endproc

;; Moves a relocatable block as far toward its zone's end as it can go: the MoveHHi trap. That is to the zone's end, or
;; to the first block after it that is locked or nonrelocatable. The block goes there in one piece if a free block there
;; is large enough. If not, it goes in parts by way of the stack, the end first, with the other blocks moved together in
;; between.
;; In: a0 = the handle
;; Out: d0 = <ERROR_NO_BLOCK>, <ERROR_LOCKED_BLOCK>, -1 if the stack has no room for a buffer, another error, or 0
;; Keeps: d3-d7, a2-a6
.proc MoveHHiRoutine
    jsr [EnterForHandle,pc]
    bne HasBlock
    moveq #ERROR_NO_BLOCK,d0
    Failed:
    jmp [ExitWithResult,pc]
    HasBlock:
    movea.l a1,a4
    tst.b [a4]
    bpl Unlocked
    moveq #ERROR_LOCKED_BLOCK,d0
    bra Failed

    ; There is nothing to do if the next block is the last, or can't move.
    Unlocked:
    movea.l [a6],a3
    subq.l #HEAP_HEADER_BYTES,a0
    move.l [a0],d1
    and.l [Lo3Bytes].w,d1
    move.l d1,d7
    subq.l #HEAP_HEADER_BYTES,d7
    moveq #0,d0
    adda.l d1,a0
    cmpa.l a3,a0
    bcc.w Exit
    tst.b [a0]
    beq CanMove
    bpl.w Exit
    movea.l [HeapBlock::OWNER,a0],a0
    adda.l a6,a0
    tst.b [a0]
    bmi.w Exit

    ; Makes a buffer for the data on the stack, or for as much of it as there is room for.
    CanMove:
    move.l a7,d1
    and.l [Lo3Bytes].w,d1
    sub.l [HeapCeiling].w,d1
    move.l #MoveStack::NEEDED,d2
    move.l d2,d0
    add.l d7,d0
    cmp.l d0,d1
    blt HasRoom
    move.l d0,d1
    HasRoom:
    moveq #-1,d0
    cmp.l d2,d1
    blt.w Exit
    subi.l #MoveStack::NEEDED - MoveStack::LEFT,d2
    sub.l d2,d1
    suba.l d1,a7
    suba.w #MoveFrame::BUFFER,a7
    movea.l a7,a5
    move.l d1,[MoveFrame::ROOM,a5]
    .if SE_ROM
    move.l [TheZone].w,[MoveFrame::ZONE,a5]
    move.l a6,[TheZone].w
    .endif
    movea.l [a4],a0
    subq.w #HEAP_HEADER_BYTES,a0
    move.l [a0],[a5] ; <MoveFrame::SIZE>
    move.l [a4],d0
    and.l [Lo3Bytes].w,d0
    move.l d0,[MoveFrame::ADDRESS,a5]
    move.b [a4],[MoveFrame::MASTER,a5]
    bsr.w FindMoveTarget

    ; Copies it at once to the end of the free block there. What stays free must be large enough for a block.
    tst.b [a2]
    bne ByParts
    move.l [a2],d1
    move.l d1,d0
    subq.l #HEAP_HEADER_BYTES,d0
    cmp.l d0,d7
    bhi ByParts
    sub.l d7,d0
    beq Copy
    moveq #SMALLEST_BLOCK,d2
    cmp.l d2,d0
    bcs ByParts
    Copy:
    movea.l [a4],a0
    movea.l a2,a1
    adda.l d1,a1
    CopyRest:
    move.l d7,d0
    suba.l d0,a1
    sub.l d0,[Zone::FREE_BYTES,a6]

    ; Frees the block where it was.
    Trap BlockMove
    movea.l a4,a0
    Trap EmptyHandle
    bra MakeHeader
    ByParts:
    moveq #0,d6 ; how many bytes are at the new place
    bsr.w TakeBlockEnd
    bsr.w MoveTogether
    bsr.w FindMoveTarget

    ; Copies the buffer to the end of the free block, before the part that is there.
    NextPart:
    move.l [a2],d1
    move.l [MoveFrame::USED,a5],d0
    lea [MoveFrame::BUFFER,a5],a0
    movea.l a2,a1
    adda.l d1,a1
    suba.l d0,a1
    add.l d0,d6
    sub.l d0,[Zone::FREE_BYTES,a6]
    Trap BlockMove
    tst.l d7 ; how many bytes are left
    beq MakeHeader

    ; Copies the rest at once if it fits. The comparison is the wrong way round: up to 12 bytes that stay free are
    ; taken, though fewer than 12 are too few for a block, and more aren't.
    move.l a1,d0
    sub.l a2,d0
    beq KeepPart
    move.l d0,d1
    subq.l #HEAP_HEADER_BYTES,d1
    sub.l d7,d1
    bcs StillFree
    beq FitsNow
    moveq #SMALLEST_BLOCK,d2
    cmp.l d1,d2
    bcs StillFree
    FitsNow:
    movea.l [a4],a0
    bra CopyRest
    StillFree:
    move.l d0,[a2]

    ; The part becomes a nonrelocatable block for a while, whose header goes over its first 8 bytes.
    KeepPart:
    movem.l [a1],d4-d5
    move.l a6,[HeapBlock::OWNER,a1]
    move.l d6,[a1]
    move.b #NONRELOCATABLE,[a1]
    move.l a1,-[a7]
    bsr TakeBlockEnd
    bsr.w MoveTogether
    bsr FindMoveTarget
    movea.l [a7]+,a1
    movem.l d4-d5,[a1]
    bra NextPart

    ; The block's header goes before its data, and what is left before that is free.
    MakeHeader:
    subq.l #HEAP_HEADER_BYTES,a1
    subq.l #HEAP_HEADER_BYTES,[Zone::FREE_BYTES,a6]
    move.l a1,d0
    sub.l a2,d0
    beq UsedAll
    move.l d0,[a2]
    UsedAll:
    movea.l a1,a2
    move.l [a5],[a2]+ ; <HeapBlock::SIZE>
    movea.l a4,a0
    suba.l a6,a0
    move.l a0,[a2]+ ; <HeapBlock::OWNER>
    move.l a2,[a4]
    move.b [MoveFrame::MASTER,a5],[a4]
    .if SE_ROM
    move.l [MoveFrame::ZONE,a5],[TheZone].w
    .endif
    moveq #0,d0
    adda.l [MoveFrame::ROOM,a5],a7
    adda.w #MoveFrame::BUFFER,a7
    Exit:
    jmp [ExitWithResult,pc]
.endproc

;; Finds the last block before the one that a block can't be moved past.
;; In: a4 = the handle, a3 = the zone's last block, a5 = the <MoveFrame>, a6 = the zone
;; Out: a2 = the block, which the block is to be moved to the end of if it is free, d1 = changed, a0 = what stops there
;; Keeps: d2-d7, a3-a6
.proc FindMoveTarget
    move.l [a4],d0
    beq Purged
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    subq.w #HEAP_HEADER_BYTES,a0
    bra Next

    ; Its first part is all gone, so it looks from the zone's start on.
    Purged:
    lea [Zone::BLOCKS,a6],a0
    Next:
    move.l [a0],d1
    and.l [Lo3Bytes].w,d1
    tst.b [a0]
    beq Passes
    bpl Fixed
    movea.l [HeapBlock::OWNER,a0],a1
    adda.l a6,a1
    tst.b [a1]
    bmi Fixed
    Passes:
    movea.l a0,a2
    adda.l d1,a0
    cmpa.l a3,a0
    bcs Next
    bra Return

    ; One before the block's old place doesn't matter.
    Fixed:
    cmpa.l [MoveFrame::ADDRESS,a5],a0
    bls Passes
    Return:
    rts
.endproc

;; Moves the end of the block's data to the buffer, and makes the block that much shorter, or purges it if that was all.
;; In: a4 = the handle, d7 = how many bytes of data it has, a5 = the <MoveFrame>, a6 = the zone
;; Out: d7 = how many are left, MoveFrame::USED = how many were moved
;; Keeps: d3-d6, a2-a6
.proc TakeBlockEnd
    move.l [MoveFrame::ROOM,a5],d0
    cmp.l d7,d0
    blt HasCount
    move.l d7,d0
    HasCount:
    lea [MoveFrame::BUFFER,a5],a1
    movea.l [a4],a0
    adda.l d7,a0
    suba.l d0,a0
    sub.l d0,d7
    move.l d0,[MoveFrame::USED,a5]
    move.l d0,d1
    Trap BlockMove
    movea.l a4,a0
    move.l d7,d0
    bne Shorten
    Trap EmptyHandle
    rts
    Shorten:
    movea.l [a0],a0
    subq.w #HEAP_HEADER_BYTES,a0
    move.b [a0],d2
    addq.l #HEAP_HEADER_BYTES,d0
    move.l d0,[a0]
    move.b d2,[a0]

    ; What was its end is a free block now.
    adda.l d0,a0
    move.l d1,[a0]
    add.l d1,[Zone::FREE_BYTES,a6]
    rts
.endproc

;; Moves all blocks of <TheZone> together.
;; Keeps: d3-d7, a2-a6
.proc MoveTogether
    move.l #MOST_BYTES,d0
    Trap CompactMem
    rts
.endproc

;; Gets the address of a handle's block.
;; In: a0 = the handle
;; Out: a1 = the handle without its first byte, a0 = the block's data, or 0, d0 = the same, zero = set for 0
;; Keeps: d1-d7, a2-a6
.proc GetBlockAddress
    move.l a0,d0
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    movea.l d0,a1
    beq Return
    movea.l [a1],a0
    move.l a0,d0
    Return:
    rts
.endproc

;; Finds the zone of a block.
;; In: a0 = the block's data, a1 = the handle of a relocatable block, without its first byte
;; Out: a6 = the zone, a0 = without its first byte, d0 = <ERROR_FREE_BLOCK>, <ERROR_NO_ZONE> or 0, negative = set for an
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
    bra Check
    Movable:
    movea.l a1,a6
    suba.l [HeapBlock::OWNER,a0],a6
    Check:
    bsr CheckZone
    Return:
    addq.l #HEAP_HEADER_BYTES,a0
    rts
    Free:
    moveq #ERROR_FREE_BLOCK,d0
    bra Return
.endproc

;; Checks that there is a heap zone: its first block is nonrelocatable, and so has the zone's address.
;; In: a6 = the zone
;; Out: a6 = without its first byte, d0 = <ERROR_NO_ZONE>, or 0, negative = set for an error
;; Keeps: d1-d7, a0-a5
.proc CheckZone
    move.l a0,-[a7]
    move.l a6,d0
    and.l [Lo3Bytes].w,d0
    movea.l d0,a6
    move.l [Zone::BLOCKS + HeapBlock::OWNER,a6],d0
    and.l [Lo3Bytes].w,d0
    sub.l a6,d0
    beq Return
    moveq #ERROR_NO_ZONE,d0
    Return:
    movea.l [a7]+,a0
    rts
.endproc

;; Starts a trap's routine that is given a nonrelocatable block. It leaves d3-d7 and a2-a6 on the stack, for
;; <ExitWithResult>. If the block isn't good, the trap's routine ends here, with the error.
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

;; Starts a trap's routine that is given a handle. It leaves d3-d7 and a2-a6 on the stack, for <ExitWithResult>. If the
;; block isn't good, the trap's routine ends here, with the error.
;; In: a0 = the handle, d0 = a parameter
;; Out: a1 = the handle without its first byte, a0 = the block's data, or 0, zero = set for 0, a6 = its zone, or
;;   without a block <TheZone>, or in the Macintosh SE the system's or the program's, whichever the handle is in, if
;;   <TheZone> is one of them, d2 = d0, d7 = a0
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
    Check:
    bmi EnterFailed
    move.l d2,d0
    move.l a0,d7
    rts
    NoBlock:
    .if SE_ROM

    ; If <TheZone> is the system's or the program's, takes the one of the two that the handle is in.
    move.l a1,d0
    beq ZoneKnown
    cmpa.l [ApplZone].w,a6
    beq Compare
    cmpa.l [SysZone].w,a6
    bne ZoneKnown
    movea.l [ApplZone].w,a6
    Compare:
    cmp.l a6,d0
    bhi ZoneKnown
    movea.l [SysZone].w,a6
    ZoneKnown:
    .endif
    bsr CheckZone
    bra Check
.endproc

;; Ends a trap's routine that was given something that isn't good.
;; In: (a7) = the return address to it, and the registers for <ExitWithResult>, d0 = the error
EnterFailed:
    addq.l #4,a7
    bra ExitWithResult::SetError

;; Starts a trap's routine that works on a zone. It leaves d3-d7 and a2-a6 on the stack, for <ExitWithResult>. If there
;; is no zone, the trap's routine ends here, with the error.
;; In: d1 = the trap word, with <IN_SYSTEM> for the system's zone, or else <TheZone>, d0 = a parameter
;; Out: a6 = the zone, d2 = d0
;; Keeps: d0-d1, d3-d7, a0, a2-a5
.proc EnterForZone
    movea.l [a7]+,a1
    movem.l d3-d7/a2-a6,-[a7]
    move.l a1,-[a7]
    move.l d0,d2
    movea.l [TheZone].w,a6
    btst #10,d1 ; <IN_SYSTEM>
    beq Check
    movea.l [SysZone].w,a6
    Check:
    .if SE_ROM
    bsr.w CheckZone
    bmi EnterFailed
    move.l d2,d0
    rts

    ;; The same for a block. If <TheZone> is the system's or the program's, or the trap word has <IN_SYSTEM>, it takes
    ;; the one of the two that the block is in.
    ;; In: d1 = the trap word, d0 = a parameter, a0 = the block's data
    ;; Out: a6 = the zone, d2 = d0
    ;; Keeps: d0-d1, d3-d7, a0, a2-a5
    ForBlock:
    movea.l [a7]+,a1
    movem.l d3-d7/a2-a6,-[a7]
    move.l a1,-[a7]
    move.l d0,d2
    movea.l [TheZone].w,a6
    btst #10,d1 ; <IN_SYSTEM>
    bne SystemFirst
    cmpa.l [SysZone].w,a6
    beq CompareBlock
    cmpa.l [ApplZone].w,a6
    bne HasZone
    SystemFirst:
    movea.l [SysZone].w,a6
    CompareBlock:
    move.l a0,d0
    and.l [Lo3Bytes].w,d0
    cmp.l [ApplZone].w,d0
    bls HasZone
    movea.l [ApplZone].w,a6
    HasZone:
    bsr.w CheckZone
    .else
    bsr CheckZone
    .endif
    bmi EnterFailed
    move.l d2,d0
    rts
.endproc

;; Ends a trap's routine that <EnterForPointer>, <EnterForHandle> or <EnterForZone> started.
;; In: d0 = its result, which is an error below 0, (a7) = the registers that those leave
;; Out: d3-d7 = as they were at the start, a2-a6 = the same
;; Keeps: d0-d2, a0-a1
.proc ExitWithResult
    clr.w [MemErr].w
    tst.l d0
    bge RestoreRegisters
    SetError:
    move.w d0,[MemErr].w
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

;; Purges a relocatable block, unless it is locked. In a zone with <ZONE_CLOSED_BIT>, only the master pointer is
;; cleared.
;; In: a0 = the block's data, a1 = its handle, a6 = the zone
;; Out: d0 = <ERROR_PURGE_LOCKED>, or 0, zero = set for 0
;; Keeps: d1-d7, a0-a6
.proc PurgeBlock
    btst #LOCKED_BIT,[a1]
    bne Locked
    btst #ZONE_CLOSED_BIT,[Zone::FLAGS,a6]
    bne Closed
    subq.l #HEAP_HEADER_BYTES,a0
    bsr PurgeForSure
    addq.l #HEAP_HEADER_BYTES,a0
    NoError:
    moveq #0,d0
    Return:
    rts
    Locked:
    moveq #ERROR_PURGE_LOCKED,d0
    bra Return
    Closed:
    clr.l [a1]
    bra NoError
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

;; Finds how much room there would be if all blocks that can be were purged.
;; In: a6 = the zone
;; Out: d0 = the bytes of all, a0 = the most between two blocks that can't move, d1 = 0
;; Keeps: d3-d7, a3-a6
.proc MeasurePurgeable
    moveq #0,d0
    move.l d0,d1
    movea.l d0,a0
    lea [Zone::BLOCKS,a6],a1
    Next:
    cmpa.l [a6],a1
    bcc AddUp
    move.l [a1],d2
    and.l [Lo3Bytes].w,d2
    tst.b [a1]
    beq Counts
    bpl Fixed
    movea.l [HeapBlock::OWNER,a1],a2
    adda.l a6,a2
    tst.b [a2]
    bmi Fixed
    btst #PURGEABLE_BIT,[a2]
    beq Skip
    Counts:
    add.l d2,d1
    Skip:
    adda.l d2,a1
    bra Next

    ; Counts what there was up to here, and goes on.
    Fixed:
    pea [Skip,pc]
    AddUp:
    add.l d1,d0
    cmpa.l d1,a0
    bcc Clear
    movea.l d1,a0
    Clear:
    moveq #0,d1
    rts
.endproc

;; Calls the zone's <Zone::ASK>, which calls the program's grow zone function.
;; In: d0 = how many bytes are needed, a6 = the zone
;; Out: d2 = what it says that it freed, or 0
;; Keeps: d0-d1, d3-d7, a0-a6
.proc AskZone
    move.l [Zone::ASK,a6],d2
    beq Return
    movem.l d0-d1/d3-d7/a0-a6,-[a7]
    movea.l [Zone::ASK,a6],a1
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
    cmpa.l [a6],a1
    bcc AtEnd
    move.l [a1],d1
    tst.b [a1]
    beq Join
    Skip:
    and.l d2,d1
    adda.l d1,a1
    bra Next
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

;; Copies bytes, by the BlockMove trap's routine.
;; In: a0 = the bytes, a1 = where to, d0 = how many
;; Keeps: d0-d7, a0-a6
.proc CopyKeepingAll
    movem.l d0-d2/a0-a2,-[a7]
    movea.l [BlockMoveVector].w,a2
    jsr [a2]
    movem.l [a7]+,d0-d2/a0-a2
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
    bra CheckFree
    ToNextFree:
    move.l [a0],d4
    and.l [Lo3Bytes].w,d4
    adda.l d4,a0
    cmpa.l [a6],a0
    bcc Start
    CheckFree:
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
    bsr CopyKeepingAll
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

    .if SE_ROM
    ;; Finds how far a zone may grow with <MinStack> bytes left to the stack from where it is.
    ;; In: d2 = how far it may grow in any case
    ;; Out: d2 = the same as a multiple of 4, d1 = the lower of the two, one too
    ;; Keeps: d0, d3-d7, a0-a6
    LimitToStack:
    andi.w #~3 & $FFFF,d2
    .else
    ;; Finds how far a zone may grow with <MinStack> bytes left to the stack from where it is.
    ;; In: d2 = how far it may grow in any case
    ;; Out: d1 = the lower of the two
    ;; Keeps: d0, d2-d7, a0-a6
    LimitToStack:
    .endif
    move.l a7,d1
    and.l [Lo3Bytes].w,d1
    sub.l [MinStack].w,d1
    .if SE_ROM
    andi.w #~3 & $FFFF,d1 ; to a multiple of 4
    .endif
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
    movem.l d0-d3/a0-a2,-[a7]
    addi.l #HEAP_GROWTH,d0
    andi.w #-HEAP_GROWTH,d0
    move.l d0,d3
    move.l [ApplLimit].w,d2
    bsr FindHeapLimit::LimitToStack
    move.l [HeapEnd].w,d2
    cmp.l d2,d1
    bls Return
    add.l d0,d2
    bcs Return
    cmp.l d2,d1
    bcs ToLimit
    move.l d2,d1
    moveq #0,d3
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
    movem.l [a7]+,d0-d3/a0-a2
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

;; Changes a block's size. To get larger, it takes the free block after it, or moves down into the one before it, or has
;; the blocks after it moved, or, if it is relocatable and not locked, moves to another place.
;; In: a0 = the block's data, a1 = its handle, or 0 for a nonrelocatable one, d0 = how many bytes it is to have,
;;   a6 = the zone
;; Out: d0 = <ERROR_NO_MEMORY>, <ERROR_ZONE_CLOSED>, or 0
;; Keeps: d1-d7, a0-a6
.proc ResizeBlock
    movem.l d1-d6/a0-a3,-[a7]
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
    beq.w SetUnused
    bcs.w Shrink

    ; The bytes that it lacks, less those of the free blocks after it: D5.
    move.l d3,d5
    sub.l d2,d5
    move.l a1,[GZRootHnd].w
    move.l a0,[GrowRootBlock].w
    movea.l a2,a3
    adda.l d4,a3
    moveq #0,d6
    NextFree:
    cmpa.l [a6],a3
    bcc HasFree
    tst.b [a3]
    bne HasFree
    add.l [a3],d6
    adda.l [a3],a3
    bra NextFree
    HasFree:
    sub.l d6,d5
    bls.w InPlace
    move.l a1,d0
    beq.w InPlace
    tst.b [a7]
    bmi.w InPlace

    ; Finds the free block that ends where this one starts, and joins free ones on the way: A0, and D0 for its bytes, or
    ; 0 for none.
    lea [Zone::BLOCKS,a6],a3
    NextBefore:
    cmpa.l a2,a3
    bcc HasBefore
    move.l [a3],d0
    tst.b [a3]
    beq FreeBefore
    and.l [Lo3Bytes].w,d0
    adda.l d0,a3
    moveq #0,d0
    bra NextBefore
    FreeBefore:
    movea.l a3,a0
    moveq #0,d0
    Join:
    cmpa.l [Zone::LOOK_FROM,a6],a3
    bne JoinNext
    move.l a0,[Zone::LOOK_FROM,a6]
    JoinNext:
    add.l [a3],d0
    adda.l [a3],a3
    tst.b [a3]
    beq Join
    move.l d0,[a0]
    bra NextBefore

    ; Moves down into it if it has more than a quarter of what is lacking. All of it is used, unless there is enough
    ; left for a block of some size.
    HasBefore:
    move.l d5,d6
    lsr.l #2,d6
    cmp.l d6,d0
    bls NotBefore
    moveq #SMALLEST_BLOCK,d6
    cmp.l d5,d6
    bls HasLeast
    move.l d6,d5
    HasLeast:
    moveq #2 * SMALLEST_BLOCK,d6
    add.l d5,d6
    cmp.l d6,d0
    bcs MoveDown
    sub.l d5,d0
    move.l d0,[a0]
    adda.l d0,a0
    move.l d5,d0
    MoveDown:
    move.l a0,[a1]
    addq.l #HEAP_HEADER_BYTES,[a1]
    move.b [a7],[a1]
    movem.l d0/a1,-[a7]
    cmpa.l [Zone::LOOK_FROM,a6],a2
    bne Copy
    move.l a0,[Zone::LOOK_FROM,a6]
    Copy:
    exg a0,a2
    movea.l a2,a1
    move.l d4,d0
    bsr.w CopyKeepingAll
    movea.l a2,a0
    adda.l d4,a0
    move.l [a7]+,[a0] ; the free block, after it now
    movea.l [a7]+,a1
    lea [HEAP_HEADER_BYTES,a2],a0
    move.l a0,[GrowRootBlock].w
    bra InPlace

    ; If a block after it that isn't free is larger than this one will be, it is less work to move this one.
    NotBefore:
    movea.l a2,a0
    adda.l d4,a0
    move.l [a0],d0
    and.l [Lo3Bytes].w,d0
    cmp.l d0,d3
    bcc InPlace
    tst.b [a0]
    bne MoveAway

    ; Makes room right after it, while it is locked.
    InPlace:
    movea.l a2,a0
    move.l d3,d0
    sub.l d2,d0
    adda.l d2,a2
    bset #LOCKED_BIT,[a1]
    bsr.w ClearPlace
    bclr #LOCKED_BIT,[a1]
    move.l a2,d4
    bne HasRoom
    MoveAway:
    move.l a1,d4
    beq NoMemory
    tst.b [a7]
    bmi NoMemory
    move.l d1,d0
    bclr #PURGEABLE_BIT,[a1]
    bsr.w MoveToNewBlock
    move.b [a7],[a1]
    bsr.w ReleaseRoots
    bra Return
    NoMemory:
    bsr.w ReleaseRoots
    moveq #ERROR_NO_MEMORY,d0
    bra Return

    ; Joins the two. What is too much is cut off again.
    HasRoom:
    bsr.w ReleaseRoots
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
    btst #ZONE_CLOSED_BIT,[Zone::FLAGS,a6]
    bne Closed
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
    movem.l [a7]+,d1-d6/a0-a3
    rts
    Closed:
    moveq #ERROR_ZONE_CLOSED,d0
    bra Return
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
    movem.l d0-d4/a0-a1/a3-a4,-[a7]
    bsr.w AddHeader
    movea.l a6,a4
    cmpa.l [ApplZone].w,a6
    seq d3 ; $FF for the application's zone, 0 when that has grown

    ; Looks for blocks that aren't fixed and have enough bytes together: from A2 to A0.
    Again:
    lea [Zone::BLOCKS,a4],a0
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
    bne Check

    ; That failed, and blocks may have changed. Goes on from the end of the first block that ends after where it was.
    lea [Zone::BLOCKS,a4],a2
    FindPlace:
    move.l [a2],d1
    and.l [Lo3Bytes].w,d1
    adda.l d1,a2
    .if SE_ROM

    ; Not before a relocatable block that can move.
    tst.b [a2]
    bpl CheckPlace
    movea.l [HeapBlock::OWNER,a2],a1
    adda.l a6,a1
    tst.b [a1]
    bpl NextPlace
    CheckPlace:
    .endif
    cmpa.l a0,a2
    bhi HasPlace
    .if SE_ROM
    NextPlace:
    .endif
    cmpa.l a3,a2
    bcs FindPlace
    HasPlace:
    movea.l a2,a0
    suba.l a2,a2
    Check:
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
    movem.l [a7]+,d0-d4/a0-a1/a3-a4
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
    movem.l d1-d2/a0-a2,-[a7]
    movea.l a1,a2
    move.l a1,[MovedHandle].w
    move.b [a2],d1
    suba.l a1,a1
    bsr.w MakeBlock
    beq NoMemory

    ; To get room, the block itself may have been purged. Then the new one is freed again.
    tst.l [a2]
    beq Free
    movea.l a0,a1
    movea.l [a2],a0
    bsr.w GetDataSize
    bsr.w CopyKeepingAll
    subq.l #HEAP_HEADER_BYTES,a0
    subq.l #HEAP_HEADER_BYTES,a1

    ; The two exchange the high four bits of their tags, so that the new one is relocatable.
    moveq #-$10,d0
    and.b [a0],d0
    eor.b d0,[a0]
    moveq #-$10,d2
    and.b [a1],d2
    eor.b d2,[a1]
    or.b d0,[a1]
    or.b d2,[a0]
    addq.l #4,a0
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
    movem.l [a7]+,d1-d2/a0-a2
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

;; Asks a program to make room, as each zone's <Zone::ASK>. First tries <ResrvMemRoutine>, which may find room by moving
;; blocks that <MakeRoom> can't. While a block other than <GZRootHnd>'s is being moved, there is no need for the room,
;; and the program isn't asked.
;; In: 4(a7) = how many bytes are needed, 8(a7) = room for the result, 0, a6 = the zone
;; Out: a7 = without the parameter, (a7) = how many bytes were freed, 0 for none
.proc AskForRoom
    movea.l [a7]+,a1 ; the return address
    lea [GZRootHnd].w,a2
    movem.l [a2],d3-d5 ; <GZRootHnd>, <GrowRootBlock> and <MovedHandle>
    tst.l d5
    beq IsNeeded
    cmp.l d3,d5
    bne NotNeeded
    IsNeeded:
    btst #ZONE_NO_RESERVE_BIT,[Zone::FLAGS,a6]
    bne AskProgram
    move.l [a7],d0
    clr.l [a2]+
    clr.l [a2]+
    clr.l [a2]+
    move.l [TheZone].w,-[a7]
    move.l a6,[TheZone].w
    Trap ResrvMem
    move.l [a7]+,[TheZone].w
    movem.l d3-d5,-[a2]
    tst.l d0
    bmi AskProgram
    move.l [a7]+,[a7] ; the bytes that were asked for
    jmp [a1]
    NotNeeded:
    btst #ZONE_ASK_ALWAYS_BIT,[Zone::FLAGS,a6]
    bne AskProgram
    Refuse:
    addq.w #4,a7
    jmp [a1]

    ; Goes on with the program's function, which returns to the caller.
    AskProgram:
    move.l [Zone::GROW,a6],d2
    beq Refuse
    move.l a1,-[a7]
    move.l d2,-[a7]
    rts
.endproc
