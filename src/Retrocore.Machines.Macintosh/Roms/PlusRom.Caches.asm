; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the caches and reading and writing the disk ($40769A-$407D3F and $4091EE-$409895)
;;
;; The File Manager keeps blocks of the disks in three caches: <VolumeCache> or a volume's own <MountedVolume::CACHE>
;; for files and the volume's information, <CatalogCache> for the trees of hierarchical volumes and the directories of
;; flat ones, and <BitmapCache> for their bit maps. A cache is a <Cache> and its buffers, which are linked in a ring
;; from the one that was used last on. Each buffer is a <CacheBuffer> and a block. A file can also have a buffer of its
;; own, <OpenFileEntry::BUFFER>, which the program gives when it opens the file. That one isn't in a ring, and only has
;; the end of a <CacheBuffer>, from <CacheBuffer::DISK_BLOCK> on.
;;
;; All reading and writing goes through <TransferBlocks>. When a call doesn't wait, that goes back to the program while
;; the disk's driver works, and the driver's completion goes on with the call. That is why the File Manager's routines
;; keep what they need, and their return addresses, on the second stack at A6 and not on the program's.

;; A cache, as offsets.
.enum Cache
    ;; The buffer that was used last.
    NEXT = 0
    ;; The one that wasn't used for the longest time.
    PREVIOUS = 4
    ;; How many buffers there are: a word.
    BUFFERS = 8
    ;; The bytes of a block: a word.
    BYTES = 10
    ;; The first buffer.
    FIRST = 12
.endenum

;; What a cache's buffer starts with, as offsets.
.enum CacheBuffer
    ;; The next buffer, or the <Cache>.
    NEXT = 0
    ;; The one before, or the <Cache>.
    PREVIOUS = 4
    ;; The volume of its block, a <MountedVolume>.
    VOLUME = 8
    ;; The number of its block's file, or 0 for a block of the volume.
    FILE = 12
    ;; The file's place in the open files' table, or 0: a word.
    REFERENCE = 16
    ;; Which of the volume's blocks it has.
    DISK_BLOCK = 18
    ;; Which of the file's blocks that is, or -1 for a block of the volume.
    BLOCK = 22
    ;; A byte of bits: <BUFFER_CHANGED_BIT>, <BUFFER_HELD_BIT> and <BUFFER_FREE_BIT>.
    FLAGS = 26
    ;; $FF for a resource fork: a byte.
    FORK = 27
    ;; The block.
    DATA = 28
.endenum

;; Of <CacheBuffer::FLAGS>, set when the block has to be written.
BUFFER_CHANGED_BIT = 7

;; Of <CacheBuffer::FLAGS>, set while a routine uses the buffer.
BUFFER_HELD_BIT = 6

;; Of <CacheBuffer::FLAGS>, set when the buffer has no block.
BUFFER_FREE_BIT = 5

;; Of how <GetCacheBlock> gets a block, set to read it again when the cache has it.
CACHE_AGAIN_BIT = 0

;; How <GetCacheBlock> gets a block that it reads again.
CACHE_AGAIN = 1 << CACHE_AGAIN_BIT

;; Of how <GetCacheBlock> gets a block, set for only one that is in the cache.
CACHE_ONLY_BIT = 1

;; Of how <GetCacheBlock> gets a block, set not to read it, as its caller writes all of it.
CACHE_NEW_BIT = 2

;; How <GetCacheBlock> gets a block that its caller writes all of.
CACHE_NEW = 1 << CACHE_NEW_BIT

;; Of how <ReleaseCacheBlock> leaves a block, set to write it to the disk.
CACHE_WRITE_BIT = 0

;; Of how <ReleaseCacheBlock> leaves a block, set to forget it.
CACHE_FORGET_BIT = 1

;; Of how <ReleaseCacheBlock> leaves a block, set when it has changed.
CACHE_CHANGED_BIT = 2

;; How <ReleaseCacheBlock> leaves a block that has changed.
CACHE_CHANGED = 1 << CACHE_CHANGED_BIT

;; For <FlushCache>, set to also forget the blocks.
FLUSH_FORGET_BIT = 0

;; What <FlushCache> gets to also forget the blocks.
FLUSH_FORGET = 1 << FLUSH_FORGET_BIT

;; The result when all of a cache's buffers are held: above 0, so the File Manager's own.
ERROR_NO_BUFFER = 1

;; The result when a block's buffer is held already: the File Manager's own.
ERROR_BUFFER_HELD = 2

;; The result when a block should be in the cache and isn't: the File Manager's own.
ERROR_NOT_CACHED = 3

;; How far a place in a file is shifted for its block of <DISK_BLOCK_BYTES>.
DISK_BLOCK_SHIFT = 9

;; Of <FileFlags>, set when one of the disk's driver and the routine that called it has got as far as it can. The other
;; one goes on with the call.
TRANSFER_BIT = 7

;; Finds a file's own buffer.
;; In: d1 = the open file, a word, a1 = the open files' table
;; Out: zero = set when it has none, d0 = its block, or 0, a4 = the <CacheBuffer>, or as it was
;; Keeps: d1-d7, a0-a3, a5-a7
.proc GetFileBuffer
    move.l [OpenFileEntry::BUFFER,a1,d1.w],d0
    beq Done
    movea.l d0,a4
    suba.w #CacheBuffer::DATA,a4
    Done:
    rts
.endproc

;; Writes a file's own buffer when its block has changed.
;; In: d1 = the open file, a word, a1 = the open files' table, a2 = the volume, a6 = the second stack
;; Out: a4 = the <CacheBuffer>, or as it was when the file has none
;; Keeps: d1-d7, a0-a3, a5-a7
.proc WriteFileBuffer
    bsr GetFileBuffer
    beq Done
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bne Done
    bclr #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    beq Done
    move.l [a7]+,-[a6]
    jsr [WriteBufferOf,pc]
    move.l [a6]+,-[a7]
    Done:
    rts
.endproc

;; Writes the changed blocks of a volume or a file in a cache, in their order on the disk. An error of the driver
;; doesn't stop it, and it doesn't tell. The catalogs' cache is left as it is when more than a quarter of its buffers
;; are free, or have unchanged blocks and aren't held, unless <CacheChecksOff> is set.
;; In: d0 = the file's place in the open files' table, a word, or below 0 for a volume's blocks and its files',
;;   d1 = <FLUSH_FORGET> to also forget the blocks that aren't held, or 0, a1 = the cache, a2 = the volume when D0 is no
;;   file, a6 = the second stack
;; Out: d0 = 0, a word, zero = set
;; Keeps: d1-d7, a0-a7
.proc FlushCache
    move.l [FlushCacheVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d6/a0-a4,-[a6]
    cmpa.l [CatalogCache].w,a1
    bne Flush
    tst.b [CacheChecksOff].w
    bne Flush
    moveq #0,d5
    movea.l a1,a3
    movea.l a3,a4
    CheckBuffer:
    movea.l [a4],a4
    cmpa.l a3,a4
    beq Counted
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bne CountBuffer
    btst #BUFFER_HELD_BIT,[CacheBuffer::FLAGS,a4]
    bne CheckBuffer
    btst #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    bne CheckBuffer
    CountBuffer:
    addq.w #1,d5
    bra CheckBuffer
    Counted:
    move.w [Cache::BUFFERS,a3],d6
    lsr.w #2,d6
    cmp.w d6,d5
    bhi.w Done

    ; D3 is the file's number, D6 its fork, and D4 the disk's block that was written last.
    Flush:
    move.b d1,d5
    movea.l a1,a3
    move.w d0,d1
    ble Start
    movea.l [FCBSPtr].w,a1
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    bsr WriteFileBuffer
    move.l [OpenFileEntry::FILE,a1,d1.w],d3
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    sne d6
    Start:
    moveq #0,d4

    ; Looks for the lowest block after the last one.
    NextPass:
    moveq #0,d2
    movea.l a3,a4
    NextBuffer:
    movea.l [a4],a4
    cmpa.l a3,a4
    bne Compare
    tst.l d2
    beq Done
    movea.l a1,a4
    move.l [CacheBuffer::DISK_BLOCK,a4],d4
    bra Found
    Compare:
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bne NextBuffer
    cmpa.l [CacheBuffer::VOLUME,a4],a2
    bne NextBuffer
    tst.w d1
    blt IsOurs
    cmp.l [CacheBuffer::FILE,a4],d3
    bne NextBuffer
    cmp.b [CacheBuffer::FORK,a4],d6
    bne NextBuffer
    IsOurs:
    tst.l d2
    beq CheckOrder
    cmp.l [CacheBuffer::DISK_BLOCK,a4],d2
    blt NextBuffer
    CheckOrder:
    cmp.l [CacheBuffer::DISK_BLOCK,a4],d4
    bge NextBuffer
    move.l [CacheBuffer::DISK_BLOCK,a4],d2
    movea.l a4,a1
    bra NextBuffer
    Found:
    btst #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    beq Written
    jsr [WriteBuffer,pc]
    bclr #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    Written:
    btst #FLUSH_FORGET_BIT,d5
    beq NextPass
    btst #BUFFER_HELD_BIT,[CacheBuffer::FLAGS,a4]
    bne NextPass
    bsr.w FreeBuffer
    bra NextPass
    Done:
    clr.w d0
    movem.l [a6]+,d1-d6/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Gets a block of a volume or a file, from a cache or the disk, and holds its buffer until <ReleaseCacheBlock>. A block
;; that isn't in the cache gets a free buffer, or of those that aren't held the one that wasn't used for the longest
;; time: one that hasn't changed first, and otherwise a changed one, after its file's blocks are written.
;; In: d0 = the file's place in the open files' table, a word, or below 0 for a volume's block, d1 = 0, or bits:
;;   <CACHE_AGAIN_BIT>, <CACHE_ONLY_BIT>, <CACHE_NEW_BIT> and <CACHE_DONT_HOLD_BIT>, d2 = which of its blocks, a1 = the
;;   cache, a2 = the volume when D0 is below 0, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NO_BUFFER>, <ERROR_BUFFER_HELD>, <ERROR_NOT_CACHED> or another error, zero = set when there is
;;   none, a0 = the block. In the Macintosh Plus D0 is 0 for <ERROR_NO_DISK> as well, by a mistake, and the block
;;   wasn't read
;; Keeps: d1-d7, a1-a7
.proc GetCacheBlock
    move.l [GetCacheBlockVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d7/a1-a5,-[a6]

    ; D3 is how to get it, D1 the open file, D7 the file's number, D4 its fork and A3 the cache.
    move.b d1,d3
    movea.l a1,a3
    move.w d0,d1
    blt.w IsVolumeBlock
    movea.l [FCBSPtr].w,a1
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    move.l [OpenFileEntry::FILE,a1,d1.w],d7
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    sne d4
    movea.l a3,a4
    CheckBuffer:
    movea.l [a4],a4
    cmpa.l a3,a4
    beq CheckFileBuffer
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bne CheckBuffer
    cmpa.l [CacheBuffer::VOLUME,a4],a2
    bne CheckBuffer
    cmp.l [CacheBuffer::FILE,a4],d7
    bne CheckBuffer
    cmp.b [CacheBuffer::FORK,a4],d4
    bne CheckBuffer
    cmp.l [CacheBuffer::BLOCK,a4],d2
    beq.w IsCached
    bra CheckBuffer
    CheckFileBuffer:
    bsr.w GetFileBuffer
    beq FindBlock
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bne FindBlock
    cmp.l [CacheBuffer::BLOCK,a4],d2
    beq.w Good

    ; It isn't there: where is it on the disk? A file with its own buffer uses that.
    FindBlock:
    movem.l d3-d4,-[a6]
    moveq #0,d4
    move.w [Cache::BYTES,a3],d4
    move.l d2,d5
    lsl.l #8,d5
    add.l d5,d5
    jsr [FindBlocks,pc]
    move.l d2,d6
    move.l d3,d2

    ; D2 is now the disk's block, and D6 the file's.
    movem.l [a6]+,d3-d4
    tst.w d0
    bne.w Return
    move.l [OpenFileEntry::BUFFER,a1,d1.w],d0
    beq LookForBuffer
    bsr.w WriteFileBuffer
    move.l d2,[CacheBuffer::DISK_BLOCK,a4]
    move.l d6,[CacheBuffer::BLOCK,a4]
    clr.b [CacheBuffer::FLAGS,a4]
    jsr [ReadBuffer,pc]
    beq.w Good
    bsr.w FreeBuffer
    bra.w Return
    IsVolumeBlock:
    moveq #0,d1
    moveq #0,d7
    moveq #-1,d6
    moveq #0,d4

    ; A0 becomes the last free buffer, A1 the last one that isn't held or changed, and A5 the last changed one.
    LookForBuffer:
    suba.l a0,a0
    suba.l a1,a1
    suba.l a5,a5
    movea.l a3,a4
    NextBuffer:
    movea.l [a4],a4
    cmpa.l a3,a4
    beq Looked
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    beq InUse
    movea.l a4,a0
    bra NextBuffer
    InUse:
    tst.w d1
    bne CheckHeld
    cmpa.l [CacheBuffer::VOLUME,a4],a2
    bne CheckHeld
    cmp.l [CacheBuffer::DISK_BLOCK,a4],d2
    beq.w IsCached
    CheckHeld:
    btst #BUFFER_HELD_BIT,[CacheBuffer::FLAGS,a4]
    bne NextBuffer
    btst #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    beq Unchanged
    movea.l a4,a5
    bra NextBuffer
    Unchanged:
    movea.l a4,a1
    bra NextBuffer
    Looked:
    btst #CACHE_ONLY_BIT,d3
    beq Choose
    moveq #ERROR_NOT_CACHED,d0
    bra.w Return
    Choose:
    movea.l a0,a4
    move.l a4,d0
    bne Use
    movea.l a1,a4
    move.l a4,d0
    bne Use
    movea.l a5,a4
    move.l a4,d0
    bne Flush
    moveq #ERROR_NO_BUFFER,d0
    bra.w Return

    ; Writes all changed blocks of the same file or volume. For the catalogs' cache, <CacheChecksOff> then stays set.
    Flush:
    movem.l d0-d2/a1-a2,-[a6]
    move.b [CacheChecksOff].w,d2
    st [CacheChecksOff].w
    moveq #0,d1
    movea.l a3,a1
    movea.l [CacheBuffer::VOLUME,a4],a2
    move.w [CacheBuffer::REFERENCE,a4],d0
    bgt FlushFile
    move.w [MountedVolume::NUMBER,a2],d0
    FlushFile:
    jsr [FlushCache,pc]
    move.b d2,[CacheChecksOff].w
    movem.l [a6]+,d0-d2/a1-a2
    cmpa.l [CatalogCache].w,a3
    bne Use
    st [CacheChecksOff].w
    Use:
    bset #BUFFER_HELD_BIT,[CacheBuffer::FLAGS,a4]
    bclr #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bclr #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    move.l a2,[CacheBuffer::VOLUME,a4]
    move.l d2,[CacheBuffer::DISK_BLOCK,a4]
    move.w d1,[CacheBuffer::REFERENCE,a4]
    move.l d7,[CacheBuffer::FILE,a4]
    move.b d4,[CacheBuffer::FORK,a4]
    move.l d6,[CacheBuffer::BLOCK,a4]
    btst #CACHE_NEW_BIT,d3
    bne MoveToFront

    ; The tags that come with the block may have a higher count of writes than the volume knows.
    Read:
    clr.l [BufTgDate].w
    jsr [ReadBuffer,pc]
    bne Failed
    jsr [IsHierarchical,pc]
    bne MoveToFront
    move.l [BufTgDate].w,d0
    cmp.l [MountedVolume::WRITES,a2],d0
    bls MoveToFront
    move.l d0,[MountedVolume::WRITES,a2]
    bra MoveToFront
    Failed:
    clr.b [CacheBuffer::FLAGS,a4]
    bsr.w FreeBuffer
    bra Return
    IsCached:
    bset #BUFFER_HELD_BIT,[CacheBuffer::FLAGS,a4]
    beq Hold
    moveq #ERROR_BUFFER_HELD,d0
    bra Return
    Hold:
    btst #CACHE_AGAIN_BIT,d3
    bne Read
    MoveToFront:
    jsr [UnlinkBuffer,pc]
    movea.l a3,a0
    jsr [LinkBuffer,pc]
    btst #CACHE_DONT_HOLD_BIT,d3
    beq Good
    bclr #BUFFER_HELD_BIT,[CacheBuffer::FLAGS,a4]
    Good:
    lea [CacheBuffer::DATA,a4],a0
    moveq #0,d0
    Return:
    movem.l [a6]+,d1-d7/a1-a5
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Makes a cache in the system heap, with all its buffers free.
;; In: d0 = how many buffers, a word, d1 = the bytes in each, a6 = a second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a1 = the cache
;; Keeps: d1-d7, a0, a2-a7
.proc MakeCache
    move.l [a7]+,-[a6]
    movem.l d1-d3/a0/a4,-[a6]
    move.w d0,d2
    move.w d1,d3
    addi.w #CacheBuffer::DATA,d1
    moveq #0,d0
    move.w d2,d0
    mulu d1,d0
    addi.l #Cache::FIRST,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne Return
    movea.l a0,a1
    move.l a1,[a1]
    move.l a1,[Cache::PREVIOUS,a1]
    move.w d2,[Cache::BUFFERS,a1]
    move.w d3,[Cache::BYTES,a1]
    lea [Cache::FIRST,a1],a4
    subq.w #1,d2
    Next:
    movea.l a1,a0
    jsr [LinkBuffer,pc]
    bsr FreeBuffer
    adda.l d1,a4
    dbf d2,Next
    clr.w d0
    Return:
    movem.l [a6]+,d1-d3/a0/a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Marks a cache's buffer as free.
;; In: a4 = the <CacheBuffer>
;; Keeps: d0-d7, a0-a7
.proc FreeBuffer
    bset #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    clr.l [CacheBuffer::DISK_BLOCK,a4]
    rts
.endproc

;; Notes that a cache's block has to be written.
;; In: a0 = the block
;; Keeps: d0-d7, a0-a7
.proc MarkCacheBlockChanged
    move.l [MarkCacheBlockChangedVector].w,-[a7]
    rts
    Routine:
    bset #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS - CacheBuffer::DATA,a0]
    rts
.endproc

;; <MarkCacheBlockChanged> for a block that A5 has.
;; In: a5 = the block
;; Keeps: d0-d7, a0-a7
.proc MarkBlockChanged
    exg a0,a5
    bsr MarkCacheBlockChanged
    exg a0,a5
    rts
.endproc

;; Ends the use of a cache's block.
;; In: d1 = 0, or bits: <CACHE_WRITE_BIT>, <CACHE_FORGET_BIT> and <CACHE_CHANGED_BIT>, a0 = the block, a6 = the second
;;   stack
;; Out: d0 = 0, or an error, a word, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc ReleaseCacheBlock
    move.l [ReleaseCacheBlockVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1/a0-a1/a3-a4,-[a6]
    lea [-CacheBuffer::DATA,a0],a4
    bclr #BUFFER_HELD_BIT,[CacheBuffer::FLAGS,a4]
    btst #CACHE_FORGET_BIT,d1
    beq CheckChanged
    bsr FreeBuffer
    bclr #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    bra Good
    CheckChanged:
    btst #CACHE_CHANGED_BIT,d1
    beq CheckWrite
    bset #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    CheckWrite:
    btst #CACHE_WRITE_BIT,d1
    beq Good
    movea.l a1,a3
    jsr [WriteBuffer,pc]
    bclr #BUFFER_CHANGED_BIT,[CacheBuffer::FLAGS,a4]
    bra Return
    Good:
    clr.w d0
    Return:
    movem.l [a6]+,d1/a0-a1/a3-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Has a cache forget the blocks of a volume and its files, without writing the changed ones.
;; In: a1 = the cache, a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc ForgetCache
    move.l [ForgetCacheVector].w,-[a7]
    rts
    Routine:
    movem.l a3-a4,-[a7]
    movea.l a1,a3
    movea.l a3,a4
    Next:
    movea.l [a4],a4
    cmpa.l a3,a4
    beq Done
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bne Next
    cmpa.l [CacheBuffer::VOLUME,a4],a2
    bne Next
    bsr.w FreeBuffer
    bra Next
    Done:
    movem.l [a7]+,a3-a4
    rts
.endproc

;; Has a volume's <MountedVolume::CACHE> forget the blocks of both forks of a file, without writing the changed ones.
;; In: d0 = the file's number, a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc ForgetFile
    movem.l d0-d6/a0-a4,-[a7]
    move.l d0,d3
    moveq #0,d1
    bra ForgetBlocks
.endproc

;; Has a volume's <MountedVolume::CACHE> forget a part of an open file, without writing what has changed.
;; In: d0 = the open file, a word, or 0 or below for none, d1 = the first byte, d2 = how many, or -1 for all up to the
;;   end
;; Keeps: d0-d7, a0-a7
.proc ForgetRange
    movem.l d0-d6/a0-a4,-[a7]
    moveq #DISK_BLOCK_SHIFT,d3
    move.l d1,d4
    lsr.l d3,d4
    moveq #-1,d5
    cmp.l d2,d5
    beq EndKnown
    move.l d2,d5
    add.l d1,d5
    subq.l #1,d5
    EndKnown:
    lsr.l d3,d5
    move.w d0,d1
    ble ForgetBlocks::Done
    movea.l [FCBSPtr].w,a1
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    move.l [OpenFileEntry::FILE,a1,d1.w],d3
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    sne d6
    bsr.w GetFileBuffer
    beq ForgetBlocks
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bne ForgetBlocks
    move.l [CacheBuffer::BLOCK,a4],d0
    cmp.l d4,d0
    blt ForgetBlocks
    cmp.l d5,d0
    bgt ForgetBlocks
    bsr.w FreeBuffer
.endproc

;; What <ForgetFile> and <ForgetRange> go to, with D0 to D6 and A0 to A4 saved on the stack, which this gets back.
;; In: d1 = the open file, or 0 for all blocks of both forks, a word, d3 = the file's number, d4 = the first block,
;;   d5 = the last one, d6 = the fork, as in <CacheBuffer::FORK>, a2 = the volume
.proc ForgetBlocks
    move.l [ForgetBlocksVector].w,-[a7]
    rts
    Routine:
    movea.l [MountedVolume::CACHE,a2],a3
    movea.l a3,a4
    Next:
    movea.l [a4],a4
    cmpa.l a3,a4
    beq Done
    btst #BUFFER_FREE_BIT,[CacheBuffer::FLAGS,a4]
    bne Next
    cmpa.l [CacheBuffer::VOLUME,a4],a2
    bne Next
    cmp.l [CacheBuffer::FILE,a4],d3
    bne Next
    tst.w d1
    beq Forget
    cmp.b [CacheBuffer::FORK,a4],d6
    bne Next
    move.l [CacheBuffer::BLOCK,a4],d0
    cmp.l d4,d0
    blt Next
    cmp.l d5,d0
    bgt Next
    Forget:
    bsr.w FreeBuffer
    bra Next
    Done:
    movem.l [a7]+,d0-d6/a0-a4
    rts
.endproc

;; Reads whole blocks of a file into the program's memory, as many as follow each other on the disk. The file's changed
;; blocks in the cache are written first.
;; In: d1 = the open file, a word, d4 = how many bytes, d5 = the place in the file, a0 = the parameter block, a1 = the
;;   open files' table, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d6 = how many bytes were read
;; Keeps: d1-d5, d7, a0-a7
.proc ReadBlocks
    move.l [ReadBlocksVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    move.l d3,-[a6]
    movem.l d1/a1,-[a6]
    move.w d1,d0
    moveq #0,d1
    movea.l [MountedVolume::CACHE,a2],a1
    bsr.w FlushCache
    movem.l [a6]+,d1/a1
    bne Return
    jsr [FindBlocks,pc]
    bne Return
    jsr [ReadDiskBlocks,pc]
    Return:
    bra WriteBlocks::Return
.endproc

;; Writes whole blocks of a file from the program's memory, as many as follow each other on the disk. The cache forgets
;; those that it has.
;; In: d1 = the open file, a word, d4 = how many bytes, d5 = the place in the file, a0 = the parameter block, a1 = the
;;   open files' table, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d6 = how many bytes were written
;; Keeps: d1-d5, d7, a0-a7
.proc WriteBlocks
    move.l [WriteBlocksVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    move.l d3,-[a6]
    jsr [FindBlocks,pc]
    bne Return
    movem.l d1-d2,-[a6]
    move.w d1,d0
    move.l d5,d1
    move.l d6,d2
    bsr.w ForgetRange
    movem.l [a6]+,d1-d2
    jsr [WriteDiskBlocks,pc]
    Return:
    move.l [a6]+,d3
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Takes a buffer out of its cache's ring.
;; In: a4 = the <CacheBuffer>
;; Keeps: d0-d7, a0-a7
.proc UnlinkBuffer
    movem.l a0-a1,-[a7]
    movea.l [CacheBuffer::PREVIOUS,a4],a0
    movea.l [a4],a1
    move.l a1,[a0]
    move.l a0,[CacheBuffer::PREVIOUS,a1]
    movem.l [a7]+,a0-a1
    rts
.endproc

;; Puts a buffer in a cache's ring.
;; In: a0 = the buffer or the <Cache> that it comes after, a4 = the <CacheBuffer>
;; Keeps: d0-d7, a0-a7
.proc LinkBuffer
    move.l a1,-[a7]
    movea.l [a0],a1
    move.l a1,[a4]
    move.l a4,[CacheBuffer::PREVIOUS,a1]
    move.l a4,[a0]
    move.l a0,[CacheBuffer::PREVIOUS,a4]
    movea.l [a7]+,a1
    rts
.endproc

;; Reads a buffer's block from the disk.
;; In: a2 = the volume, a4 = the <CacheBuffer>, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, and in the Macintosh Plus for <ERROR_NO_DISK>
;; Keeps: d1-d7, a0-a7
.proc ReadBuffer
    move.l [a7]+,-[a6]
    movem.l d1-d7/a0-a5,-[a6]
    moveq #0,d1
    bra WriteBuffer::Transfer
.endproc

;; Writes a buffer's block to the disk, for a file's own buffer, which doesn't tell the volume or the file.
;; In: d1 = the open file, a word, a2 = the volume, a4 = the <CacheBuffer>, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, and in the Macintosh Plus for <ERROR_NO_DISK>
;; Keeps: d1-d7, a0-a7
.proc WriteBufferOf
    move.l [a7]+,-[a6]
    movem.l d1-d7/a0-a5,-[a6]
    bra WriteBuffer::SetBlockTags
.endproc

;; Writes a buffer's block to the disk.
;; In: a4 = the <CacheBuffer>, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, and in the Macintosh Plus for <ERROR_NO_DISK>
;; Keeps: d1-d7, a0-a7
.proc WriteBuffer
    move.l [a7]+,-[a6]
    movem.l d1-d7/a0-a5,-[a6]
    movea.l [CacheBuffer::VOLUME,a4],a2
    move.l [CacheBuffer::DISK_BLOCK,a4],d0
    move.w [CacheBuffer::REFERENCE,a4],d1
    .if SE_ROM
    beq TagBlock
    .else
    nop
    .endif
    SetBlockTags:
    movea.l [FCBSPtr].w,a1
    move.l [CacheBuffer::BLOCK,a4],d0
    .if SE_ROM
    TagBlock:
    .endif
    bsr.w SetTags
    moveq #1,d1

    ; Fills in the File Manager's own parameter block for the driver, and goes on into <TransferBlocks>.
    Transfer:
    lea [DiskParameters].w,a0
    move.w [MountedVolume::DRIVE,a2],[IoParam::VOLUME,a0]
    move.w [MountedVolume::DRIVER,a2],[IoParam::REFERENCE,a0]
    lea [CacheBuffer::DATA,a4],a1
    move.l a1,[IoParam::BUFFER,a0]
    move.w #FROM_START,[IoParam::POSITION_MODE,a0]
    move.l #DISK_BLOCK_BYTES,[IoParam::COUNT,a0]
    move.l [CacheBuffer::DISK_BLOCK,a4],d0
    lsl.l #8,d0
    add.l d0,d0
    move.l d0,[IoParam::POSITION,a0]
.endproc

;; Has the disk's driver read or write. When the call waits, so does this. Otherwise it goes back to where the second
;; stack's routine was started from, and the driver's completion goes on.
;; In: d1 = 0 to read, or nonzero to write, a byte, a0 = the driver's parameter block, a6 = the second stack, with the
;;   caller's return address, D1 to D7 and A0 to A5
;; Out: d0 = 0, or <ERROR_NO_DISK>, or <ERROR_IO> for another error, which <DiskError> gets, zero = set for 0, and
;;   in the Macintosh Plus for <ERROR_NO_DISK>, d1-d7, a0-a5 = what the second stack had
.proc TransferBlocks
    move.l [TransferBlocksVector].w,-[a7]
    rts
    Routine:
    move.l a6,[DiskCallStack].w
    tst.b [FileCallAsynchronous].w
    bne DontWait
    tst.b d1
    bne Write
    Trap Read
    bra Finish
    Write:
    Trap Write
    bra Finish
    DontWait:
    lea [Completion,pc],a1
    move.l a1,[IoParam::COMPLETION,a0]
    bclr #TRANSFER_BIT,[FileFlags].w
    tst.b d1
    bne WriteNow
    Trap Read, ASYNCHRONOUS
    bra Called
    WriteNow:
    Trap Write, ASYNCHRONOUS
    Called:
    beq Working
    tst.w [IoParam::RESULT,a0]
    ble GoOn

    ; When the driver is ready already, its completion has set the bit.
    Working:
    bset #TRANSFER_BIT,[FileFlags].w
    .if SE_ROM
    bne Finish
    .else
    bne GoOn
    .endif
    Return:
    rts

    ; When the driver is ready before the code above is, that goes on with the call, and otherwise this does.
    Completion:
    bset #TRANSFER_BIT,[FileFlags].w
    beq Return
    GoOn:
    movem.l d4-d7/a4-a6,-[a7]
    pea [Restore,pc]
    Finish:
    movea.l [DiskCallStack].w,a6
    movem.l [a6]+,d1-d7/a0-a5
    move.l [a6]+,-[a7]
    tst.w d0
    beq Done
    cmpi.w #ERROR_NO_DISK,d0
    beq Done
    move.w d0,[DiskError].w
    moveq #ERROR_IO,d0
    Done:
    .if SE_ROM
    tst.w d0
    .endif
    rts
    Restore:
    movem.l [a7]+,d4-d7/a4-a6
    rts
.endproc

;; Reads blocks of the disk that follow each other into the program's memory.
;; In: d3 = the first block, d6 = how many bytes, a0 = the parameter block, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, and in the Macintosh Plus for <ERROR_NO_DISK>
;; Keeps: d1-d7, a0-a7
.proc ReadDiskBlocks
    move.l [ReadDiskBlocksVector].w,-[a7]
    rts
    Routine:
    moveq #0,d0
    Transfer:
    move.l [a7]+,-[a6]
    movem.l d1-d7/a0-a5,-[a6]
    movea.l [IoParam::BUFFER,a0],a5
    adda.l [IoParam::ACTUAL,a0],a5
    move.w d0,d1
    moveq #1 << COMPARE_BIT,d0
    and.b [IoParam::POSITION_MODE + 1,a0],d0
    lea [DiskParameters].w,a0
    move.w [MountedVolume::DRIVER,a2],[IoParam::REFERENCE,a0]
    move.w [MountedVolume::DRIVE,a2],[IoParam::VOLUME,a0]
    move.l a5,[IoParam::BUFFER,a0]
    move.l d6,[IoParam::COUNT,a0]
    move.w #FROM_START,[IoParam::POSITION_MODE,a0]
    or.b d0,[IoParam::POSITION_MODE + 1,a0]
    move.l d3,d0
    lsl.l #8,d0
    add.l d0,d0
    move.l d0,[IoParam::POSITION,a0]
    bra.w TransferBlocks
.endproc

;; Writes the program's memory to blocks of the disk that follow each other.
;; In: d1 = the open file, a word, d3 = the first block, d5 = the place in the file, d6 = how many bytes, a0 = the
;;   parameter block, a1 = the open files' table, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, and in the Macintosh Plus for <ERROR_NO_DISK>
;; Keeps: d1-d7, a0-a7
.proc WriteDiskBlocks
    move.l [WriteDiskBlocksVector].w,-[a7]
    rts
    Routine:
    move.l d5,d0
    lsr.l #8,d0
    lsr.l #DISK_BLOCK_SHIFT - 8,d0
    bsr SetTags
    moveq #1,d0
    bra ReadDiskBlocks::Transfer
.endproc

;; Sets the tags that the disk's driver writes with a block, by which a damaged disk's files can be found.
;; In: d0 = which of the file's blocks it is, or for a block of the volume -1, or in the Macintosh SE the disk's block,
;;   d1 = the open file, or 0 for a block of the volume, a word, a1 = the open files' table, a2 = the volume
;; Keeps: d1-d7, a0-a7
.proc SetTags
    move.l [SetTagsVector].w,-[a7]
    rts
    Routine:
    tst.w d1
    beq NoFile
    move.l [OpenFileEntry::FILE,a1,d1.w],[BufTgFNum].w
    move.l d0,[BufTgFFlg].w
    move.b [OpenFileEntry::FLAGS,a1,d1.w],[BufTgFFlg].w
    move.l [OpenFileEntry::FINDER_TYPE,a1,d1.w],[TagFileType].w
    move.l [OpenFileEntry::DIRECTORY,a1,d1.w],[TagDirectory].w

    ; A hierarchical volume's blocks have a count of its writes, and a flat one's the time.
    SetDate:
    jsr [IsHierarchical,pc]
    bne IsFlat
    move.l [MountedVolume::WRITES,a2],[BufTgDate].w
    addq.l #1,[MountedVolume::WRITES,a2]
    rts

    ; The volume's own blocks go as file 1's.
    NoFile:
    move.l d0,[BufTgFFlg].w
    moveq #1,d0
    move.l d0,[BufTgFNum].w
    clr.l [TagFileType].w
    clr.l [TagDirectory].w
    bra SetDate
    IsFlat:
    move.l [Time].w,[BufTgDate].w
    rts
.endproc
