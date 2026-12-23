; retrocore: style=strict
;; Macintosh 64K ROM: the space on a volume ($404966-$404B43)
;;
;; A volume's space is in allocation blocks of <MountedVolume::BLOCK_BYTES>. The volume's map, in memory at
;; <MountedVolume::BLOCK_MAP>, has 12 bits for each: 0 for a free one, <LAST_BLOCK> for a file's last one, and otherwise
;; the number of the file's next one.
;;
;; *Inside Macintosh*, Volume II (INSIDEMAC2), has what is on the disks.

;; The bits of an entry in a flat volume's map.
MAP_ENTRY_BITS = 12

;; A disk's block has 2 to this many bytes.
DISK_BLOCK_SHIFT = 9

;; Finds where a piece of a file is on the disk: as many blocks as follow each other there. A place outside the volume's
;; allocation blocks stops the Macintosh.
;; In: d1 = the open file, a word, d4 = how many bytes, d5 = the first one's place in the file, a1 = the open files'
;;   table, a2 = the volume
;; Out: d3 = the disk's block with the first one, a word, d6 = how many bytes follow each other from that block's start,
;;   at most D4, d0 = the block after the last of the allocation blocks that these are in, a word
;; Keeps: d1, d2, d4, d5, d7, a0-a7
.proc FindBlocks
    movem.l d1-d2/d4-d5/d7,-[a7]
    move.l [MountedVolume::BLOCK_BYTES,a2],d7
    move.w [OpenFileEntry::FIRST_BLOCK,a1,d1.w],d3

    ; D4 becomes the last byte's place in the file.
    add.l d5,d4
    subq.l #1,d4

    ; Everything in the disk's blocks: D7 becomes an allocation block's, D2 the first one's place in the file and D4 the
    ; last one's.
    moveq #DISK_BLOCK_SHIFT,d1
    moveq #0,d6
    lsr.l d1,d4
    lsr.l d1,d7
    move.l d5,d2
    lsr.l d1,d2
    bra Check

    ; Goes along the file's allocation blocks to the one with the first block.
    NextAllocation:
    bsr GetNextAllocationBlock
    move.w d5,d3
    sub.w d7,d4
    sub.w d7,d2
    Check:
    cmp.w d7,d2
    bcc NextAllocation

    ; D0 is the block on the disk, and D6 becomes how many follow each other from it on, with itself.
    move.w d3,d0
    subq.w #FIRST_ALLOCATION_BLOCK,d0
    mulu d7,d0
    add.w d2,d0
    add.w [MountedVolume::FIRST_BLOCK,a2],d0
    move.w d0,-[a7]

    ; As long as the file's next allocation block is the volume's next one, it belongs to it.
    CountBlock:
    move.w d7,d0
    sub.w d2,d0
    add.w d0,d6
    sub.w d0,d4
    bmi Counted
    bsr GetNextAllocationBlock
    moveq #0,d2
    addq.w #1,d3
    cmp.w d3,d5 ; is the file's next allocation block the next one on the disk?
    beq CountBlock
    Counted:
    move.w [a7]+,d3
    move.w d3,d0
    add.w d6,d0

    ; All have to be the volume's.
    move.w [MountedVolume::FIRST_BLOCK,a2],d4
    mulu [MountedVolume::BLOCKS,a2],d7
    add.w d4,d7
    cmp.w d7,d0
    bhi StopFileSystem
    cmp.w d4,d3
    bcs StopFileSystem
    asl.l d1,d6
    movem.l [a7]+,d1-d2/d4-d5/d7
    cmp.l d4,d6
    bls Return
    move.l d4,d6
    Return:
    rts
.endproc

;; Stops the Macintosh with <SystemError::FILE_SYSTEM>, for something that can't be. Goes on into
;; <GetNextAllocationBlock>, though <Traps::SysError> doesn't come back.
.proc StopFileSystem
    moveq #SystemError::FILE_SYSTEM,d0
    Trap SysError
.endproc

;; Gets an allocation block's entry in a volume's map.
;; In: d3 = the block's number, a word, a2 = the volume
;; Out: d5 = its entry, a word: 0 for a free block, <LAST_BLOCK> for a file's last one, or the file's next, zero = set
;;   when it is free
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

;; Sets aside more bytes for a file, all that are asked for.
;; In: d1 = the open file, a word, d4 = how many bytes, a1 = the open files' table, a2 = the volume
;; Out: d0 = 0, or <ERROR_DISK_FULL>, zero = set when there was room, d6 = how many there are more now, or the volume's
;;   free bytes with the error
;; Keeps: d1-d5, d7, a0-a7
.proc GrowFile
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
    st [MountedVolume::FLAGS,a2]
    moveq #0,d0
    bra Return
    Search:
    bsr FindFreeRun
    bra Link
.endproc

;; Finds the first run of free blocks in a flat volume's map that is long enough, or else the longest.
;; In: d4 = how many bytes are wanted, d6 = how many there are already, d7 = an allocation block's bytes, a2 = the
;;   volume. At least <MountedVolume::CLUMP_BYTES> are looked for
;; Out: d5 = its first block, a word, or 0 when none is free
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
    beq Return
    Next:
    bsr.w GetNextAllocationBlock
    move.w d5,-[a7]
    clr.w d5
    bsr SetNextAllocationBlock
    addq.w #1,[MountedVolume::FREE_BLOCKS,a2]
    move.w [a7]+,d3
    cmpi.w #LAST_BLOCK,d3
    bne Next
    st [MountedVolume::FLAGS,a2]
    Return:
    rts
.endproc
