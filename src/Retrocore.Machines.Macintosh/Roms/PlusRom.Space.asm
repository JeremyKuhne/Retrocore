; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the space on a volume ($4055E0-$406043 and $40708C-$407B11)
;;
;; A volume's space is in allocation blocks of <MountedVolume::BLOCK_BYTES>. A flat volume's map has each file's blocks
;; as a chain (see <MountFlatVolume>). A hierarchical volume has a bit for each block that is set when it is used, from
;; the highest bit of the first byte on, and a file's blocks are extents: runs, each with its first block and how many
;; there are, two words. The first three extents of a fork are in the file's record in the catalog; the others are three
;; to a record in the extents' file, under a key with the fork, the file and which of the fork's blocks the record
;; starts with.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has what is on the disks. As in <MountVolume>'s source, "the second
;; stack" is the File Manager's own at A6.

;; The key of a record in the extents' file, as offsets.
.enum ExtentKey
    ;; $FF for a resource fork, 0 for a data fork: a byte. The byte before it is <EXTENTS_KEY_LENGTH>.
    ;; Also: xkrFkType (INSIDEMAC4)
    FORK = 1
    ;; The file's number.
    ;; Also: xkrFNum (INSIDEMAC4)
    FILE = 2
    ;; Which of the fork's allocation blocks the record starts with: a word.
    ;; Also: xkrFABN (INSIDEMAC4)
    BLOCK = 6
.endenum

;; What the routines for extents have on the second stack, at A4, as offsets.
.enum ExtentWork
    ;; A byte of bits: <TRY_ONE_BIT> and <ONLY_ONE_BIT>.
    FLAGS = 0
    ;; A key, an <ExtentKey>.
    KEY = 2
    ;; A record's three extents.
    EXTENTS = 10
.endenum

;; The bytes of an <ExtentWork>.
EXTENT_WORK_BYTES = 22

;; Of <ExtentWork::FLAGS>, set while <AddExtents> looks for all the blocks in one piece.
TRY_ONE_BIT = 6

;; Of <ExtentWork::FLAGS>, set when they have to be in one piece.
ONLY_ONE_BIT = 7

.if SE_ROM

; How <AddExtents> gets more of the disk in the Macintosh SE.

;; The bit that is set to get nothing if the volume hasn't as much free as is asked for.
IF_ROOM_FOR_ALL_BIT = 0
;; That bit's value.
IF_ROOM_FOR_ALL = 1 << IF_ROOM_FOR_ALL_BIT

;; The bit that is set to get nothing if all that is asked for isn't free in one piece.
IN_ONE_PIECE_BIT = 1
;; That bit's value.
IN_ONE_PIECE = 1 << IN_ONE_PIECE_BIT
.endif

;; An extent, as offsets.
.enum Extent
    ;; Its first allocation block: a word.
    BLOCK = 0
    ;; How many there are: a word.
    BLOCKS = 2
.endenum

;; The bytes of an <Extent>.
EXTENT_BYTES = 4

;; Where in a record the last extent is.
LAST_EXTENT = EXTENTS_BYTES - EXTENT_BYTES

;; The result when a place in a file is after its last block: above 0, so the File Manager's own.
ERROR_NO_EXTENT = 16

;; The result when the extents' file needs an extent that its three have no room for: the File Manager's own.
ERROR_EXTENTS_FULL = 17

;; Of D3 in <AllocateBits>, set for a caller that wants the blocks in one piece.
IN_ONE_BIT = 0

;; Of D3 in <AllocateBits>, set to have the next search start at these blocks.
MOVE_START_BIT = 7

;; Of D3 in <AllocateBits>, set when the search has gone on from the volume's start.
WRAPPED_BIT = 15

;; The bits of an entry in a flat volume's map.
MAP_ENTRY_BITS = 12

;; The blocks that a buffer's bits are for, 4096, have that many bits in their number's low part.
BUFFER_BITS = 12

;; The blocks that a long's bits are for.
LONG_BITS = 32

;; Finds the disk's block that a place in a file is in, and how many bytes follow without a gap.
;; In: d1 = the open file, a word, d4 = how many bytes are wanted, d5 = the place, a1 = the open files' table, a6 = the
;;   second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d3 = the block, d6 = how many of the bytes follow, at most
;;   as many as are wanted, a2 = the volume
;; Keeps: d1, d2, d4, d5, d7, a0, a1, a3-a7
.proc FindBlocks
    move.l [FindBlocksVector].w,-[a7]
    rts
    Routine:
    bsr.w IsFileHierarchical
    bne Flat
    jmp [FindExtentBlocks,pc]
    Flat:
    movem.l d1-d2/d4-d5/d7,-[a7]
    move.l [MountedVolume::BLOCK_BYTES,a2],d7
    move.w [OpenFileEntry::FIRST_BLOCK,a1,d1.w],d3
    add.l d5,d4
    subq.l #1,d4

    ; Everything in the disk's blocks: D7 becomes an allocation block's, D2 the place and D4 the end.
    moveq #9,d1
    moveq #0,d6
    lsr.l d1,d4
    lsr.l d1,d7
    move.l d5,d2
    lsr.l d1,d2
    bra CheckAllocation
    NextAllocation:
    bsr GetNextAllocationBlock
    move.w d5,d3
    sub.w d7,d4
    sub.w d7,d2
    CheckAllocation:
    cmp.w d7,d2
    bcc NextAllocation
    move.w d3,d0
    subq.w #FIRST_ALLOCATION_BLOCK,d0
    mulu d7,d0
    add.w d2,d0
    add.w [MountedVolume::FIRST_BLOCK,a2],d0
    move.l d0,-[a7]

    ; As long as the file's next allocation block is the volume's next one, it belongs to it.
    Extend:
    move.w d7,d0
    sub.w d2,d0
    add.w d0,d6
    sub.w d0,d4
    bmi Found
    bsr GetNextAllocationBlock
    moveq #0,d2
    addq.w #1,d3
    cmp.w d3,d5
    beq Extend

    ; The first block and the one after the last have to be the volume's.
    Found:
    move.l [a7]+,d3
    move.w d3,d0
    add.w d6,d0
    move.w [MountedVolume::FIRST_BLOCK,a2],d4
    mulu [MountedVolume::BLOCKS,a2],d7
    add.w d4,d7
    cmp.w d7,d0
    bhi Outside
    cmp.w d4,d3
    bcs Outside
    asl.l d1,d6
    movem.l [a7]+,d1-d2/d4-d5/d7
    cmp.l d4,d6
    bls Good
    move.l d4,d6
    Good:
    moveq #0,d0
    rts
    Outside:
    movem.l [a7]+,d1-d2/d4-d5/d7
    move.w #ERROR_NO_EXTENT,d0
    rts
.endproc

;; Looks up an allocation block in a flat volume's map.
;; In: d3 = the block's number, a word, a2 = the volume
;; Out: d5 = its entry in the map, a word: 0 for a free block, <LAST_BLOCK> for a file's last one, or the file's next,
;;   zero = set for 0
;; Keeps: d0-d4, d6, d7, a0-a7
.proc GetNextAllocationBlock
    movem.l d0/a2,-[a7]
    movea.l [MountedVolume::BLOCK_MAP,a2],a2
    move.w d3,d0
    subq.w #FIRST_ALLOCATION_BLOCK,d0

    ; The entry's 12 bits: the word where they start, and where in it.
    mulu #MAP_ENTRY_BITS,d0
    ror.l #4,d0
    asl.w #1,d0
    move.l [0,a2,d0.w],d5
    clr.w d0
    rol.l #4,d0
    addi.w #MAP_ENTRY_BITS,d0
    rol.l d0,d5
    andi.w #$0FFF,d5
    movem.l [a7]+,d0/a2
    rts
.endproc

;; Sets aside more bytes for a flat volume's file, all that are asked for.
;; In: d1 = the open file, a word, d4 = how many bytes, a1 = the open files' table, a2 = the volume
;; Out: d0 = 0, or <ERROR_DISK_FULL>, zero = set when there was room, d6 = how many there are more now, or the volume's
;;   free bytes with the error
;; Keeps: d1-d5, d7, a0-a7
.proc GrowFlatFile
    move.l d4,d0

    ;; The same for no more than the volume has free.
    ;; In: d0 = how many bytes it has to be at least
    AtLeast:
    movem.l d1-d5/d7/a0-a3,-[a7]
    move.l [MountedVolume::BLOCK_BYTES,a2],d7
    move.l d7,d6
    mulu [MountedVolume::FREE_BLOCKS,a2],d6
    cmp.l d6,d4
    bls Limited
    move.l d6,d4
    Limited:
    cmp.l d0,d4
    bcc Allocate
    moveq #ERROR_DISK_FULL,d0
    Return:
    movem.l [a7]+,d1-d5/d7/a0-a3
    rts
    Allocate:
    move.l [OpenFileEntry::SPACE,a1,d1.w],d2
    moveq #0,d6
    move.w [OpenFileEntry::FIRST_BLOCK,a1,d1.w],d3
    bne FindLast

    ; A file without blocks gets its first one.
    bsr FindFreeRun
    move.w d5,[OpenFileEntry::FIRST_BLOCK,a1,d1.w]
    move.w d5,d3
    moveq #LAST_BLOCK,d5
    bsr.w SetNextAllocationBlock
    bra Count
    NextBlock:
    move.w d5,d3
    FindLast:
    bsr GetNextAllocationBlock
    cmpi.w #LAST_BLOCK,d5
    bne NextBlock

    ; Takes the block after the file's last if it is free, and otherwise looks for a run.
    TryNext:
    cmp.w [MountedVolume::BLOCKS,a2],d3
    bhi Search
    addq.w #1,d3
    bsr GetNextAllocationBlock
    subq.w #1,d3
    tst.w d5
    bne Search
    move.w d3,d5
    addq.w #1,d5
    Link:
    bsr.w SetNextAllocationBlock
    move.w d5,d3
    moveq #LAST_BLOCK,d5
    bsr SetNextAllocationBlock
    Count:
    add.l d7,d6
    add.l d7,d2
    subq.w #1,[MountedVolume::FREE_BLOCKS,a2]
    cmp.l d6,d4
    bhi TryNext
    move.l d2,[OpenFileEntry::SPACE,a1,d1.w]
    bsr.w MarkVolumeChanged
    moveq #0,d0
    bra Return
    Search:
    bsr FindFreeRun
    bra Link
.endproc

;; Finds the first run of free blocks in a flat volume's map that is long enough, or else the longest.
;; In: d4 = how many bytes are wanted, d6 = how many there are already, d7 = an allocation block's bytes, a2 = the
;;   volume. At least <MountedVolume::CLUMP_BYTES> are looked for
;; Out: d5 = its first block, a word
;; Keeps: d0-d4, d6, d7, a0-a7
.proc FindFreeRun
    movem.l d0-d4/d6/a1/a3,-[a7]
    sub.l d6,d4
    cmp.l [MountedVolume::CLUMP_BYTES,a2],d4
    bcc Limited
    move.l [MountedVolume::CLUMP_BYTES,a2],d4
    Limited:
    movea.l [MountedVolume::BLOCK_MAP,a2],a1
    movea.w [MountedVolume::BLOCKS,a2],a3
    addq.w #1,a3
    moveq #0,d5
    moveq #FIRST_ALLOCATION_BLOCK,d0
    moveq #FIRST_ALLOCATION_BLOCK,d2
    moveq #0,d3
    moveq #0,d6
    clr.w -[a7]

    ; D5's lowest bit tells which half of three bytes the entry is.
    NextEntry:
    move.b [a1]+,d1
    lsl.w #8,d1
    bchg #0,d5
    bne SecondHalf
    move.b [a1],d1
    lsr.w #4,d1
    bra Check
    SecondHalf:
    move.b [a1]+,d1
    andi.w #$0FFF,d1
    Check:
    bne Used
    add.l d7,d3
    cmp.l d6,d3
    bls Free
    move.l d3,d6
    move.w d2,[a7]
    cmp.l d4,d3
    bcc Done
    Free:
    addq.w #1,d0
    bra Next
    Used:
    addq.w #1,d0
    move.w d0,d2
    moveq #0,d3
    Next:
    cmp.w a3,d0
    bls NextEntry
    Done:
    move.w [a7]+,d5
    movem.l [a7]+,d0-d4/d6/a1/a3
    rts
.endproc

;; Sets an allocation block's entry in a flat volume's map.
;; In: d3 = the block's number, a word, d5 = the entry, a word, a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc SetNextAllocationBlock
    movem.l d0/d6/a2,-[a7]
    movea.l [MountedVolume::BLOCK_MAP,a2],a2
    move.w d3,d0
    subq.w #FIRST_ALLOCATION_BLOCK,d0
    mulu #MAP_ENTRY_BITS,d0
    ror.l #4,d0
    asl.w #1,d0
    move.l [0,a2,d0.w],d6
    swap d0
    lsr.w #8,d0
    lsr.w #4,d0
    addi.w #MAP_ENTRY_BITS,d0
    rol.l d0,d6
    andi.w #$F000,d6
    or.w d5,d6
    ror.l d0,d6
    swap d0
    move.l d6,[0,a2,d0.w]
    movem.l [a7]+,d0/d6/a2
    rts
.endproc

;; Frees a flat volume's allocation blocks from one on to the file's last.
;; In: d3 = the first one's number, a word, or 0 for none, a2 = the volume
;; Out: d3 = 1, or 0
;; Keeps: d0-d2, d4, d6, d7, a0-a7
.proc FreeBlockChain
    tst.w d3
    beq Done
    Next:
    bsr.w GetNextAllocationBlock
    move.w d5,-[a7]
    clr.w d5
    bsr SetNextAllocationBlock
    addq.w #1,[MountedVolume::FREE_BLOCKS,a2]
    move.w [a7]+,d3
    cmpi.w #LAST_BLOCK,d3
    bne Next
    bsr.w MarkVolumeChanged
    Done:
    rts
.endproc

;; Takes free blocks in a volume's bit map: the first there are from a place on, whole clumps of them as long as they
;; follow each other.
;; In: d2 = the block to start looking at, a word, or 0 for <MountedVolume::SEARCH_START>, which then becomes the first
;;   of the blocks, d3 = with <IN_ONE_BIT> set to look for a run that has them all, d4 = how many bytes, a2 = the
;;   volume, a3 = the file that they are for, an <OpenFileEntry>, a6 = the second stack
;; Out: d0 = 0, or an error, <ERROR_DISK_FULL> when there are none, zero = set when there is none, d2 = the first block,
;;   a word, d3 = how many there are, 0 with <ERROR_DISK_FULL>. After an error of the disk while it looks for a run, it
;;   doesn't come back to its caller: D4 is still on the second stack
;; Keeps: d1, d4-d7, a0-a7
.proc AllocateBits
    move.l [AllocateBitsVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1/d4-d7/a0-a1,-[a6]
    tst.w [MountedVolume::FREE_BLOCKS,a2]
    beq.w NoSpace
    andi.w #1 << IN_ONE_BIT,d3
    tst.w d2
    bne StartKnown
    move.w [MountedVolume::SEARCH_START,a2],d2
    bset #MOVE_START_BIT,d3

    ; D3's high word is where the search started, and the low one has the bits.
    StartKnown:
    swap d3
    move.w d2,d3
    swap d3
    bclr #WRAPPED_BIT,d3
    Look:
    bsr.w GetBits
    tst.w d1
    bmi.w Return
    movea.w [MountedVolume::BLOCKS,a2],a1
    CheckPlace:
    cmp.w a1,d2
    bcs CheckBit
    rol.l d1,d0
    move.l d0,[0,a0,d6.w]
    clr.w d2
    bsr.w GetBits
    bset #WRAPPED_BIT,d3
    bne.w NoSpace
    CheckBit:
    tst.w d1
    bmi.w Return
    tst.l d0
    bpl FoundFree
    bsr.w SkipUsedBits
    bra CheckPlace
    FoundFree:
    suba.w d2,a1
    btst #IN_ONE_BIT,d3
    .if SE_ROM
    beq Take
    .else
    beq.w Take
    .endif

    ; Is the run of free blocks long enough? D7 becomes its length.
    move.l d4,-[a6]
    movem.l d0-d1,-[a6]
    move.l d4,d0
    move.w [MountedVolume::BLOCK_BYTES + 2,a2],d1
    jsr [DivideUp,pc]
    move.l d0,d4
    movem.l [a6]+,d0-d1
    clr.w d7
    CountRun:
    cmp.w d7,d4
    bls RunFound
    cmp.w a1,d7
    beq RunEnds
    tst.l d0
    bmi RunEnds
    addq.w #1,d7
    bsr.w GetNextBit
    tst.w d1
    bmi.w Return
    bra CountRun
    RunEnds:
    move.l [a6]+,d4
    add.w d7,d2
    cmp.w a1,d7
    bcs GoOn
    btst #WRAPPED_BIT,d3
    bne Full
    bset #WRAPPED_BIT,d3
    clr.w d2

    ; After the volume's end it goes on from the start, up to where it started.
    GoOn:
    btst #WRAPPED_BIT,d3
    beq.w Look
    swap d3
    cmp.w d2,d3
    bls Full
    swap d3
    bra.w Look
    Full:
    rol.l d1,d0
    move.l d0,[0,a0,d6.w]
    bra.w NoSpace
    RunFound:
    move.l [a6]+,d4
    rol.l d1,d0
    move.l d0,[0,a0,d6.w]
    bsr.w GetBits
    tst.w d1
    bmi.w Return
    Take:
    movem.l d0-d1,-[a6]
    move.l d4,d0
    move.l [OpenFileEntry::CLUMP_BYTES,a3],d1
    jsr [GetClumpBlocks,pc]
    move.l d0,d4
    movem.l [a6]+,d0-d1
    .if SE_ROM
    moveq #0,d7
    .else
    clr.l d7
    .endif
    TakeBlock:
    tst.w d4
    beq Taken
    cmp.w a1,d7
    bcc Taken
    tst.l d0
    bmi Taken
    tst.w [MountedVolume::FREE_BLOCKS,a2]
    beq Taken
    subq.w #1,[MountedVolume::FREE_BLOCKS,a2]
    jsr [MarkVolumeChanged,pc]
    bset #31,d0
    addq.w #1,d7
    subq.w #1,d4
    jsr [MarkCacheBlockChanged,pc]
    bsr.w GetNextBit
    tst.w d1
    bge TakeBlock
    bra Return
    Taken:
    btst #MOVE_START_BIT,d3
    beq Good
    move.w d2,d4
    cmp.w [MountedVolume::BLOCKS,a2],d4
    bcs SetStart
    clr.w d4
    SetStart:
    move.w d4,[MountedVolume::SEARCH_START,a2]
    Good:
    rol.l d1,d0
    move.l d0,[0,a0,d6.w]
    jsr [MarkCacheBlockChanged,pc]
    move.l d7,d3
    moveq #0,d0
    Return:
    movem.l [a6]+,d1/d4-d7/a0-a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
    NoSpace:
    moveq #0,d3
    moveq #ERROR_DISK_FULL,d0
    bra Return
.endproc

;; Frees blocks in a volume's bit map.
;; In: d2 = the first block, a word, d3 = how many, a word, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc FreeBits
    move.l [FreeBitsVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d6/a0,-[a6]
    moveq #0,d0
    tst.w d3
    beq Return
    bsr.w GetBits
    Next:
    tst.w d1
    bmi Return
    bclr #31,d0
    jsr [MarkCacheBlockChanged,pc]
    addq.w #1,[MountedVolume::FREE_BLOCKS,a2]
    jsr [MarkVolumeChanged,pc]
    subq.w #1,d3
    beq Written
    bsr.w GetNextBit
    bra Next
    Written:
    rol.l d1,d0
    move.l d0,[0,a0,d6.w]
    moveq #0,d0
    Return:
    movem.l [a6]+,d1-d6/a0
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Marks the allocation blocks of three extents as used in a volume's bit map.
;; In: a0 = the extents, a2 = the volume, a6 = the second stack
;; Out: d0 = 0 when they were, -1 when some weren't, or an error, zero = set for 0
;; Keeps: d1-d7, a1-a7
.proc MarkExtents
    move.l [a7]+,-[a6]
    movem.l d1-d7/a1,-[a6]
    movea.l a0,a1
    moveq #0,d3
    moveq #0,d7
    NextExtent:
    move.w [Extent::BLOCK,a1,d7.w],d2
    moveq #0,d4
    move.w [Extent::BLOCKS,a1,d7.w],d4
    beq Done
    bsr GetBits
    bra Check
    MarkBlock:
    bset #31,d0
    bne Marked
    moveq #-1,d3
    jsr [MarkCacheBlockChanged,pc]
    Marked:
    addq.w #1,d2
    rol.l #1,d0
    subq.w #1,d1
    bgt Check
    tst.w d4
    beq Write
    bsr.w GetNextLong ; not <GetNextBit>, as the bits have moved already
    Check:
    tst.w d1
    bmi Return
    dbf d4,MarkBlock
    rol.l d1,d0
    Write:
    move.l d0,[0,a0,d6.w]
    addq.w #EXTENT_BYTES,d7
    cmpi.w #EXTENTS_BYTES,d7
    bcs NextExtent
    Done:
    move.l d3,d0
    Return:
    movem.l [a6]+,d1-d7/a1
    move.l [a6]+,-[a7]
    tst.l d0
    rts
.endproc

;; Counts the free allocation blocks in a volume's bit map, for <MountedVolume::FREE_BLOCKS>.
;; In: a2 = the volume, a6 = the second stack
;; Keeps: d0-d7, a0-a7
.proc CountFreeBlocks
    move.l [a7]+,-[a6]
    movem.l d0-d6/a0-a1,-[a6]
    moveq #0,d4
    moveq #0,d2
    .if SE_ROM
    bsr GetBits
    .else
    bsr.w GetBits
    .endif
    move.w [MountedVolume::BLOCKS,a2],d2
    Next:
    tst.w d1
    bmi Return
    tst.l d0
    bmi Used
    addq.w #1,d4
    Used:
    subq.w #1,d2
    beq Counted
    .if SE_ROM
    bsr GetNextBit
    .else
    bsr.w GetNextBit
    .endif
    bra Next
    Counted:
    move.w d4,[MountedVolume::FREE_BLOCKS,a2]
    Return:
    movem.l [a6]+,d0-d6/a0-a1
    move.l [a6]+,-[a7]
    rts
.endproc

;; Gets the long of a volume's bit map that has a block, moved round so that the block's bit is the highest.
;; In: d2 = the block, a word, a2 = the volume, a6 = the second stack
;; Out: d0 = the long, or an error, d1 = how many of its bits are left, from this one on, a word, or -1 for an error,
;;   d5 = which of the map's disk blocks it is in, a word, d6 = where in that, a word, a0 = the disk block's buffer
;; Keeps: d2-d4, d7, a1-a7
.proc GetBits
    .if SE_ROM
    move.l [GetBitsVector].w,-[a7]
    rts
    Routine:
    .endif
    move.l [a7]+,-[a6]
    move.w d2,d5
    lsr.w #8,d5
    lsr.w #BUFFER_BITS - 8,d5
    move.w d2,d6
    andi.w #DISK_BLOCK_BYTES * 8 - LONG_BITS,d6
    lsr.w #3,d6
    move.w d2,d1
    andi.w #LONG_BITS - 1,d1
    .if SE_ROM
    bsr GetMapBlock
    .else
    bsr.w GetMapBlock
    .endif
    beq Got
    moveq #-1,d1
    bra Done
    Got:
    move.l [0,a0,d6.w],d0
    rol.l d1,d0
    neg.w d1
    addi.w #LONG_BITS,d1
    Done:
    move.l [a6]+,-[a7]
    rts
.endproc

;; Goes to the next bit of a volume's bit map, and to the next long after the last one.
;; In: d0, d1, d5, d6, a0 = as <GetBits> gave them, a2 = the volume, a6 = the second stack
;; Out: d0, d1, d5, d6, a0 = the same for the next block
;; Keeps: d2-d4, d7, a1-a7
.proc GetNextBit
    move.l [a7]+,-[a6]
    rol.l #1,d0
    subq.w #1,d1
    bne Done
    bsr GetNextLong
    Done:
    move.l [a6]+,-[a7]
    rts
.endproc

;; Goes to the next block, and over longs whose blocks are all used.
;; In: d2 = the block, a word, a1 = how many there are, a word, d0, d1, d5, d6, a0 = as <GetBits> gave them, a2 = the
;;   volume, a6 = the second stack
;; Out: d2 = the block now, a word, d0, d1, d5, d6, a0 = the same for it
;; Keeps: d3, d4, d7, a1-a7
.proc SkipUsedBits
    move.l [a7]+,-[a6]
    addq.w #1,d2
    bsr GetNextBit
    CheckLong:
    cmp.l [MinusOne].w,d0
    bne GetNextBit::Done
    add.w d1,d2
    cmp.w a1,d2
    bcc AtEnd
    bsr GetNextLong
    bra CheckLong
    AtEnd:
    sub.w d1,d2
    bra GetNextBit::Done
.endproc

;; Puts a long of a volume's bit map back in its buffer, and gets the next one.
;; In: d0 = the long, d5, d6, a0 = as <GetBits> gave them, a2 = the volume, a6 = the second stack
;; Out: d0, d1, d5, d6, a0 = as <GetBits> has them, for the next long's highest bit
;; Keeps: d2-d4, d7, a1-a7
.proc GetNextLong
    move.l [a7]+,-[a6]
    move.l d0,[0,a0,d6.w]
    addq.w #4,d6
    cmpi.w #DISK_BLOCK_BYTES,d6
    bcs GetLong
    addq.w #1,d5
    .if SE_ROM
    bsr GetMapBlock
    .else
    bsr.w GetMapBlock
    .endif
    beq NewBlock
    moveq #-1,d1
    bra Done
    NewBlock:
    clr.w d6
    GetLong:
    move.l [0,a0,d6.w],d0
    moveq #LONG_BITS,d1
    Done:
    move.l [a6]+,-[a7]
    rts
.endproc

;; Gets a block of a volume's bit map from the disk or its cache, <BitmapCache>.
;; In: d5 = which one, a word, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a0 = the block
;; Keeps: d1-d7, a1-a7
.proc GetMapBlock
    move.l [a7]+,-[a6]
    movem.l d1-d2/a1-a2,-[a6]
    move.w [MountedVolume::NUMBER,a2],d0
    moveq #0,d2
    move.w [MountedVolume::MAP_START,a2],d2
    add.w d5,d2
    movea.l [MountedVolume::BLOCK_MAP,a2],a1
    moveq #1 << CACHE_DONT_HOLD_BIT,d1
    jsr [GetCacheBlock,pc]
    movem.l [a6]+,d1-d2/a1-a2
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Frees the blocks of a file's two forks, and removes its records from the extents' file.
;; In: d0 = the number of the directory that it is in, a0 = its name, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc FreeFileExtents
    move.l [FreeFileExtentsVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d7/a0-a1/a3-a4,-[a6]
    bsr.w TakeExtentWork
    movea.l a0,a3
    move.l d0,d7
    clr.b d6

    ; D6 is <ExtentKey::FORK>, and D4 counts the fork's blocks.
    NextFork:
    clr.w d4
    movea.l a3,a0
    move.l d7,d0
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    jsr [FindInCatalog,pc]
    bne.w Return
    cmpi.b #FILE_RECORD,[a1]
    beq IsFile
    moveq #ERROR_NOT_IN_CATALOG,d0
    bne.w Return
    IsFile:
    move.l [FileRecord::FILE,a1],d5
    lea [ExtentWork::KEY,a4],a0
    clr.w [ExtentKey::BLOCK,a0]
    tst.b d6
    bne ResourceFork
    lea [FileRecord::EXTENTS,a1],a1
    bra CopyExtents
    ResourceFork:
    lea [FileRecord::RESOURCE_EXTENTS,a1],a1
    bra CopyExtents
    NextRecord:
    lea [ExtentWork::KEY,a4],a0
    move.b #EXTENTS_KEY_LENGTH,[a0]
    move.b d6,[ExtentKey::FORK,a0]
    move.l d5,[ExtentKey::FILE,a0]
    move.w d4,[ExtentKey::BLOCK,a0]
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    jsr [FindTreeRecord,pc]
    beq CopyExtents
    cmpi.w #ERROR_NO_RECORD,d0
    beq ForkDone
    bra Return
    CopyExtents:
    lea [ExtentWork::EXTENTS,a4],a0
    moveq #2,d0
    CopyExtent:
    move.l [a1]+,[a0]+
    dbf d0,CopyExtent
    lea [ExtentWork::EXTENTS,a4],a1
    clr.w d1
    NextExtent:
    move.w [Extent::BLOCK,a1,d1.w],d2
    move.w [Extent::BLOCKS,a1,d1.w],d3
    beq Freed
    jsr [FreeBits,pc]
    bne Return
    add.w d3,d4
    addq.w #EXTENT_BYTES,d1
    cmpi.w #LAST_EXTENT,d1
    ble NextExtent
    Freed:
    lea [ExtentWork::KEY,a4],a0
    tst.w [ExtentKey::BLOCK,a0] ; is this the catalog's?
    beq CheckMore
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    jsr [RemoveTreeRecord,pc]
    bne Return
    CheckMore:
    tst.w d3
    bne NextRecord
    ForkDone:
    not.b d6
    bne.w NextFork
    clr.w d0
    bsr.w FlushExtents
    Return:
    adda.w #EXTENT_WORK_BYTES,a6
    movem.l [a6]+,d1-d7/a0-a1/a3-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Sets aside more bytes for a hierarchical volume's file, all that are asked for. It first tries to get them in one
;; piece.
;; In: d1 = the open file, a word, d3 = nonzero, a byte, when they have to be in one piece, and in the SE
;;   `IN_ONE_PIECE` for that or `IF_ROOM_FOR_ALL`, d4 = how many bytes, a1 = the open files' table, a2 = the volume,
;;   a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d6 = how many there are more now, but something else once
;;   the extents' file has grown, as <FlushExtents> doesn't keep A3 then
;; Keeps: d1-d5, d7, a0-a7
.proc AddExtents
    move.l [AddExtentsVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d5/d7/a0-a4,-[a6]
    bsr.w TakeExtentWork
    .if SE_ROM = 0
    bset #TRY_ONE_BIT,[a4]
    tst.b d3
    beq FlagsSet
    bset #ONLY_ONE_BIT,[a4]
    .endif
    FlagsSet:
    lea [0,a1,d1.w],a3
    move.l [OpenFileEntry::SPACE,a3],-[a6]
    .if SE_ROM
    btst #IF_ROOM_FOR_ALL_BIT,d3
    beq TryOne
    move.w [MountedVolume::FREE_BLOCKS,a2],d0
    mulu [MountedVolume::BLOCK_BYTES + 2,a2],d0
    cmp.l d4,d0
    bcc TryOne
    moveq #ERROR_DISK_FULL,d0
    bra.w Return
    TryOne:
    bset #TRY_ONE_BIT,[a4]
    btst #IN_ONE_PIECE_BIT,d3
    beq RoundUp
    bset #ONLY_ONE_BIT,[a4]
    RoundUp:
    .endif

    ; Rounds up to allocation blocks. They may be the file's already, after <OpenFileEntry::SPACE>.
    move.l [MountedVolume::BLOCK_BYTES,a2],d0
    add.l d0,d4
    subq.l #1,d4
    divu d0,d4
    mulu d0,d4
    move.l [OpenFileEntry::SPACE,a3],d0
    add.l d4,d0
    subq.l #1,d0
    bsr.w FindExtent
    bne NeedsMore
    add.l d4,[OpenFileEntry::SPACE,a3]
    bset #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a3]
    bra.w Good
    NeedsMore:
    cmpi.w #ERROR_NO_EXTENT,d0
    bne.w Return

    ; No: D6 is how many blocks the file has. What there is after its space counts first.
    move.l d2,d7
    move.w d3,d6
    move.w d6,d0
    mulu [MountedVolume::BLOCK_BYTES + 2,a2],d0
    sub.l [OpenFileEntry::SPACE,a3],d0
    beq NextPiece
    add.l d0,[OpenFileEntry::SPACE,a3]
    bset #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a3]
    sub.l d0,d4

    ; Looks from the block after the file's last on.
    NextPiece:
    move.w [Extent::BLOCK,a1,d1.w],d5
    add.w [Extent::BLOCKS,a1,d1.w],d5
    Search:
    move.w d5,d2
    btst #TRY_ONE_BIT,[a4]
    sne d3
    jsr [AllocateBits,pc]
    beq Got
    cmpi.w #ERROR_DISK_FULL,d0
    bne.w Return
    bclr #TRY_ONE_BIT,[a4]
    beq.w Return
    btst #ONLY_ONE_BIT,[a4]
    bne.w Return
    bra Search
    Got:
    cmp.w d2,d5
    bne NewExtent
    add.w d3,[Extent::BLOCKS,a1,d1.w] ; it goes on where the last extent ends
    bra StoreRecord
    NewExtent:
    tst.w [Extent::BLOCKS,a1,d1.w]
    beq SetExtent
    addq.w #EXTENT_BYTES,d1
    cmpi.w #LAST_EXTENT,d1
    bgt NewRecord
    SetExtent:
    move.w d2,[Extent::BLOCK,a1,d1.w]
    move.w d3,[Extent::BLOCKS,a1,d1.w]
    StoreRecord:
    move.l d7,d2
    bsr.w StoreExtents
    bne.w Return
    move.l d2,d7
    bra Count
    NewRecord:
    move.l [a3],d5
    cmpi.l #EXTENTS_FILE_NUMBER,d5
    bne MakeKey
    moveq #ERROR_EXTENTS_FULL,d0
    bra Return
    MakeKey:
    lea [ExtentWork::KEY,a4],a0
    lea [ExtentWork::EXTENTS,a4],a1
    move.b #EXTENTS_KEY_LENGTH,[a0]
    clr.b [ExtentKey::FORK,a0]
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a3]
    sne [ExtentKey::FORK,a0]
    move.l d5,[ExtentKey::FILE,a0]
    move.w d6,[ExtentKey::BLOCK,a0]
    move.w #EXTENTS_BYTES / 2 - 1,d0
    Clear:
    clr.w [a1]+
    dbf d0,Clear
    lea [ExtentWork::EXTENTS,a4],a1
    clr.w d1
    move.w d2,[Extent::BLOCK,a1,d1.w]
    move.w d3,[Extent::BLOCKS,a1,d1.w]
    move.l d1,-[a6]
    move.w #EXTENTS_BYTES,d1
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    jsr [AddTreeRecord,pc]
    move.l [a6]+,d1
    tst.w d0
    bne Return
    move.l d2,d7
    Count:
    add.w d3,d6
    mulu [MountedVolume::BLOCK_BYTES + 2,a2],d3
    add.l d3,[OpenFileEntry::SPACE,a3]
    bset #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a3]
    sub.l d3,d4
    bgt.w NextPiece

    ; The rest of the last clump stays after <OpenFileEntry::SPACE>.
    add.l d4,[OpenFileEntry::SPACE,a3]
    Good:
    clr.w d0
    bsr.w FlushExtents
    Return:
    move.l [OpenFileEntry::SPACE,a3],d6
    move.l [a6]+,d1
    sub.l d1,d6
    adda.w #EXTENT_WORK_BYTES,a6
    movem.l [a6]+,d1-d5/d7/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Compares two keys of the extents' file, for the trees' routines: by the file's number, the fork, and the block.
;; In: a0 = one key, an <ExtentKey>, a1 = the other
;; Out: d0 = -1 when the first is before the second, 0 when they are the same, or 1, a word, zero and negative = as d0
;; Keeps: d1-d7, a0-a7
.proc CompareExtentKeys
    movem.l a0-a1,-[a7]
    move.l [ExtentKey::FILE,a0],d0
    cmp.l [ExtentKey::FILE,a1],d0
    bhi After
    bcs Before
    move.b [ExtentKey::FORK,a0],d0
    cmp.b [ExtentKey::FORK,a1],d0
    bhi After
    bcs Before
    move.w [ExtentKey::BLOCK,a0],d0
    cmp.w [ExtentKey::BLOCK,a1],d0
    bhi After
    bcs Before
    clr.w d0
    bra Done
    Before:
    move.w #-1,d0
    bra Done
    After:
    move.w #1,d0
    Done:
    movem.l [a7]+,a0-a1
    tst.w d0
    rts
.endproc

;; <FindBlocks> on a hierarchical volume.
;; In: d1 = the open file, a word, d4 = how many bytes are wanted, d5 = the place, a1 = the open files' table, a2 = the
;;   volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d3 = the block, d6 = how many of the bytes follow
;; Keeps: d1, d2, d4, d5, d7, a0-a7
.proc FindExtentBlocks
    .if SE_ROM
    move.l [FindExtentBlocksVector].w,-[a7]
    rts
    Routine:
    .endif
    move.l [a7]+,-[a6]
    movem.l d1-d2/d4-d5/d7/a0-a1/a3-a4,-[a6]
    bsr.w TakeExtentWork
    lea [0,a1,d1.w],a3
    move.l d5,d0
    bsr.w FindExtent
    bne Return
    lea [0,a1,d1.w],a1

    ; D1 becomes the first of the fork's blocks in this extent, and D2 the end of the extent, or of the file's space.
    move.w d3,d1
    sub.w [Extent::BLOCKS,a1],d1
    move.w d3,d2
    mulu [MountedVolume::BLOCK_BYTES + 2,a2],d2
    move.l [OpenFileEntry::SPACE,a3],d0
    cmp.l d0,d2
    ble Limited
    move.l d0,d2
    Limited:
    divu [MountedVolume::BLOCK_BYTES + 2,a2],d2
    move.l [MountedVolume::BLOCK_BYTES,a2],d6
    divu #DISK_BLOCK_BYTES,d6
    moveq #0,d7
    move.w [MountedVolume::FIRST_BLOCK,a2],d7
    move.l d5,d3
    divu [MountedVolume::BLOCK_BYTES + 2,a2],d3
    swap d3
    moveq #0,d0
    move.w d3,d0
    lsr.l #8,d0
    lsr.l #1,d0
    swap d3
    sub.w d1,d3
    add.w [a1],d3
    mulu d6,d3
    add.w d0,d3
    add.l d7,d3
    move.w d2,d6
    mulu [MountedVolume::BLOCK_BYTES + 2,a2],d6
    sub.l d5,d6
    cmp.l d4,d6
    bcs Good
    move.l d4,d6
    Good:
    moveq #0,d0
    Return:
    adda.w #EXTENT_WORK_BYTES,a6
    movem.l [a6]+,d1-d2/d4-d5/d7/a0-a1/a3-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Sets how many bytes are set aside for a hierarchical volume's file, no more than there are, and frees the blocks
;; after them. With <KeepsOpen> set, or in the Macintosh SE bit 0 of D2, the extent that they end in stays whole.
;; In: d1 = the open file, a word, d2 = 1 for that in the Macintosh SE, or 0, a byte, d3 = how many bytes, a1 = the open
;;   files' table, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc SetFileSpace
    move.l [SetFileSpaceVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d7/a0-a4,-[a6]
    bsr.w TakeExtentWork
    lea [0,a1,d1.w],a3
    .if SE_ROM
    move.b d2,d6
    .else
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a3]
    sne d6
    .endif
    move.l d3,d5
    move.l [MountedVolume::BLOCK_BYTES,a2],d0
    add.l d0,d5
    subq.l #1,d5
    divu d0,d5
    mulu d0,d5
    move.l d5,d0
    subq.l #1,d0
    bge FindEnd
    move.l d5,[OpenFileEntry::SPACE,a3]
    bset #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a3]
    suba.l a0,a0
    moveq #0,d7
    lea [OpenFileEntry::EXTENTS,a3],a1
    clr.w d4
    bra.w FreeExtents
    FindEnd:
    bsr.w FindExtent
    bne.w Return

    ; D4 counts the fork's blocks up to the end of the extent.
    move.l d2,d7
    move.w d3,d4
    move.l d5,[OpenFileEntry::SPACE,a3]
    bset #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a3]
    .if SE_ROM
    btst #0,d6
    .else
    tst.b [KeepsOpen].w
    .endif
    beq FreeInExtent
    move.w [Extent::BLOCKS,a1,d1.w],d3
    bra.w NextExtent
    FreeInExtent:
    move.l d5,d0
    subq.l #1,d0
    divu [MountedVolume::BLOCK_BYTES + 2,a2],d0
    sub.w d0,d3
    subq.w #1,d3
    beq SetCount
    move.w [Extent::BLOCK,a1,d1.w],d2
    add.w [Extent::BLOCKS,a1,d1.w],d2
    sub.w d3,d2
    jsr [FreeBits,pc]
    bne.w Return
    SetCount:
    move.w d3,d0
    move.w [Extent::BLOCKS,a1,d1.w],d3
    sub.w d0,[Extent::BLOCKS,a1,d1.w]
    bne NextExtent
    clr.w [Extent::BLOCK,a1,d1.w]
    bra NextExtent
    NextRecord:
    lea [ExtentWork::KEY,a4],a0
    move.b #EXTENTS_KEY_LENGTH,[a0]
    .if SE_ROM
    btst #1,[OpenFileEntry::FLAGS,a3]
    sne [ExtentKey::FORK,a0]
    .else
    move.b d6,[ExtentKey::FORK,a0]
    .endif
    move.l [a3],[ExtentKey::FILE,a0]
    move.w d4,[ExtentKey::BLOCK,a0]
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    jsr [FindTreeRecord,pc]
    beq CopyRecord
    cmpi.w #ERROR_NO_RECORD,d0
    beq Good
    bra Return
    CopyRecord:
    move.l d2,d7
    lea [ExtentWork::EXTENTS,a4],a0
    moveq #2,d0
    CopyExtent:
    move.l [a1]+,[a0]+
    dbf d0,CopyExtent
    lea [ExtentWork::KEY,a4],a0
    lea [ExtentWork::EXTENTS,a4],a1
    FreeExtents:
    clr.w d1
    FreeExtent:
    move.w [Extent::BLOCK,a1,d1.w],d2
    move.w [Extent::BLOCKS,a1,d1.w],d3
    beq RecordDone
    jsr [FreeBits,pc]
    bne Return
    clr.l [Extent::BLOCK,a1,d1.w]
    add.w d3,d4
    NextExtent:
    addq.w #EXTENT_BYTES,d1
    cmpi.w #LAST_EXTENT,d1
    ble FreeExtent

    ; A record without extents goes, unless it is in the file's entry, whose key is 0.
    RecordDone:
    tst.w [Extent::BLOCKS,a1]
    beq Remove
    move.l d7,d2
    bsr.w StoreExtents
    bra CheckMore
    Remove:
    move.l a0,d0
    beq CheckMore
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    jsr [RemoveTreeRecord,pc]
    bne Return
    CheckMore:
    tst.w d3
    .if SE_ROM
    bne.w NextRecord
    .else
    bne NextRecord
    .endif
    Good:
    clr.w d0
    bsr FlushExtents
    Return:
    adda.w #EXTENT_WORK_BYTES,a6
    movem.l [a6]+,d1-d7/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Makes room for an <ExtentWork> on the second stack.
;; In: a6 = the second stack
;; Out: a4 = the room, with <ExtentWork::FLAGS> 0, a6 = the same
;; Keeps: d0-d7, a0-a3, a5
.proc TakeExtentWork
    suba.w #EXTENT_WORK_BYTES,a6
    movea.l a6,a4
    clr.b [a4]
    rts
.endproc

;; Has <FlushTree> write the changed blocks of a volume's extents' file, and writes the volume's information when that
;; file has grown.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a2, a4-a7
.proc FlushExtents
    move.l [a7]+,-[a6]
    movem.l d1/a1,-[a6]
    move.w [MountedVolume::EXTENTS_FILE,a2],d1
    move.w d1,d0
    jsr [FlushTree,pc]
    bne Return
    movea.l [FCBSPtr].w,a1
    btst #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq Good
    jsr [MarkVolumeChanged,pc]
    jsr [WriteVolumeInformation,pc]
    bne Return
    Good:
    clr.w d0
    Return:
    movem.l [a6]+,d1/a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Finds the extent that has a place in a hierarchical volume's file.
;; In: d0 = the place in the file, a2 = the volume, a3 = the file, an <OpenFileEntry>, a4 = an <ExtentWork>, a6 = the
;;   second stack
;; Out: d0 = 0, or <ERROR_NO_EXTENT> after the file's last block or another error, zero = set when there is none,
;;   a1 = three extents, in <OpenFileEntry::EXTENTS> or <ExtentWork::EXTENTS>, d1 = where the extent is in them, a word,
;;   or for <ERROR_NO_EXTENT> the last one, d3 = how many of the file's blocks there are up to the extent's end, a word,
;;   a0 = the record's key, or 0 when the extents are the entry's, d2 = where the record is in the extents' file, or 0
;; Keeps: d4-d7, a2-a7
.proc FindExtent
    .if SE_ROM
    move.l [FindExtentVector].w,-[a7]
    rts
    Routine:
    .endif
    move.l [a7]+,-[a6]
    movem.l d4-d6,-[a6]
    move.l d0,d4
    divu [MountedVolume::BLOCK_BYTES + 2,a2],d4
    move.l [a3],d5
    suba.l a0,a0
    moveq #0,d2
    lea [OpenFileEntry::EXTENTS,a3],a1
    move.w d4,d0
    clr.w d3
    bsr.w FindInExtents
    beq.w Good
    cmpi.w #LAST_EXTENT,d1
    blt.w Return
    tst.w [Extent::BLOCKS,a1,d1.w]
    beq.w Return
    cmpi.l #EXTENTS_FILE_NUMBER,d5
    beq.w Return

    ; The three are full: looks in the extents' file, where the record may start before the block.
    lea [ExtentWork::KEY,a4],a0
    move.b #EXTENTS_KEY_LENGTH,[a0]
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a3]
    sne d6
    move.b d6,[ExtentKey::FORK,a0]
    move.l d5,[ExtentKey::FILE,a0]
    move.w d4,[ExtentKey::BLOCK,a0]
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    jsr [FindTreeRecord,pc]
    beq CopyRecord
    cmpi.w #ERROR_NO_RECORD,d0
    bne Return
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    moveq #-1,d1
    jsr [GetTreeRecord,pc]
    beq CheckRecord
    cmpi.w #ERROR_NO_RECORD,d0
    beq NoRecord
    bra Return
    CheckRecord:
    cmp.l [ExtentKey::FILE,a0],d5
    bne NoRecord
    cmp.b [ExtentKey::FORK,a0],d6
    beq CopyRecord
    NoRecord:
    suba.l a0,a0
    moveq #0,d2
    lea [OpenFileEntry::EXTENTS,a3],a1
    move.w #LAST_EXTENT,d1
    moveq #ERROR_NO_EXTENT,d0
    bra Return
    CopyRecord:
    move.l a1,-[a7]
    lea [ExtentWork::KEY,a4],a1
    moveq #1,d0
    CopyKey:
    move.l [a0]+,[a1]+
    dbf d0,CopyKey
    movea.l [a7]+,a0
    lea [ExtentWork::EXTENTS,a4],a1
    moveq #2,d0
    CopyExtent:
    move.l [a0]+,[a1]+
    dbf d0,CopyExtent
    lea [ExtentWork::KEY,a4],a0
    lea [ExtentWork::EXTENTS,a4],a1
    move.w [ExtentKey::BLOCK,a0],d3
    move.w d4,d0
    .if SE_ROM
    bsr FindInExtents
    .else
    bsr.w FindInExtents
    .endif
    bne Return
    Good:
    clr.w d0
    Return:
    movem.l [a6]+,d4-d6
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Finds the one of three extents that has a block.
;; In: d0 = which of the file's blocks, a word, d3 = which one the extents start with, a word, a1 = the extents
;; Out: d0 = 0, or <ERROR_NO_EXTENT>, zero = set when there is one, d1 = where the extent is, a word, or the last one's
;;   place, d3 = which of the file's blocks comes after it, a word
;; Keeps: d2, d4-d7, a0-a7
.proc FindInExtents
    move.l d2,-[a7]
    move.w d0,d2
    clr.w d1
    Next:
    move.w [Extent::BLOCKS,a1,d1.w],d0
    beq NotFound
    add.w d0,d3
    cmp.w d2,d3
    bhi Found
    addq.w #EXTENT_BYTES,d1
    cmpi.w #LAST_EXTENT,d1
    ble Next
    NotFound:
    subq.w #EXTENT_BYTES,d1
    bge None
    clr.w d1
    None:
    moveq #ERROR_NO_EXTENT,d0
    bra Done
    Found:
    clr.w d0
    Done:
    move.l [a7]+,d2
    tst.w d0
    rts
.endproc

;; Puts three extents that were changed back in their record in the extents' file. Those in the file's entry only have
;; the file noted as changed.
;; In: d2 = where the record is, a0 = its key, or 0 for the entry's, a2 = the volume, a3 = the file, an <OpenFileEntry>,
;;   a4 = the <ExtentWork> with the extents, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d2 = where the record is now
;; Keeps: d1, d3-d7, a0-a7
.proc StoreExtents
    move.l [a7]+,-[a6]
    movem.l d1/a0-a1,-[a6]
    move.l a0,d0
    bne InRecord
    bset #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a3]
    bra Good
    InRecord:
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    jsr [FindTreeRecord,pc]
    bne Return
    lea [ExtentWork::EXTENTS,a4],a0
    moveq #2,d0
    Copy:
    move.l [a0]+,[a1]+
    dbf d0,Copy
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    bne Return
    Good:
    clr.w d0
    Return:
    movem.l [a6]+,d1/a0-a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc
