; retrocore: style=strict
;; Macintosh Plus and SE ROMs: flat volumes ($403DAA-$403FF1 and $405844-$405A8B)
;;
;; The first Macintoshes' file system has no directories inside others and no trees, but a list of files in the blocks
;; from <MountedVolume::MAP_START> on, and a map with 12 bits for each allocation block. An allocation block's entry in
;; it is 0 when it is free, 1 for a file's last block, and otherwise the number of the file's next block. The numbers
;; start at 2. The map follows the volume's information on the disk, and is in memory while the volume is mounted.
;;
;; *Inside Macintosh*, Volumes II and IV (INSIDEMAC2, INSIDEMAC4), have what is on the disks.

;; A file in a flat volume's directory, as offsets.
.enum FlatEntry
    ;; A byte: bit 7 is set for a file, and <LOCKED_FILE_BIT>. 0 in all bits ends the block's entries.
    ;; Also: flFlags (INSIDEMAC2)
    FLAGS = 0
    ;; The file's version, a byte.
    ;; Also: flTyp (INSIDEMAC2)
    VERSION = 1
    ;; The Finder's 16 bytes.
    ;; Also: flUsrWds (INSIDEMAC2)
    FINDER = 2
    ;; The file's number.
    ;; Also: flFlNum (INSIDEMAC2)
    FILE = 18
    ;; The data fork's first allocation block, a word, before how many bytes the fork has and how many are set aside for
    ;; it, two longs.
    ;; Also: flStBlk (INSIDEMAC2)
    FIRST_BLOCK = 22
    ;; The resource fork's, as <FlatEntry::FIRST_BLOCK>.
    ;; Also: flRStBlk (INSIDEMAC2)
    RESOURCE_FIRST_BLOCK = 32
    ;; When the file was made.
    ;; Also: flCrDat (INSIDEMAC2)
    CREATED = 42
    ;; When the file was last changed.
    ;; Also: flMdDat (INSIDEMAC2)
    CHANGED = 46
    ;; The file's name.
    ;; Also: flName (INSIDEMAC2)
    NAME = 50
.endenum

;; The first allocation block's number.
FIRST_ALLOCATION_BLOCK = 2

;; In a flat volume's map, a file's last allocation block.
LAST_BLOCK = 1

;; The first of the disk's blocks with a flat volume's map.
MAP_BLOCK = 2

;; Where in that block the map starts, after the volume's information.
MAP_PLACE = 64

;; Mounts a flat volume, for <MountVolume>: reads its map, and checks the files' lengths and numbers, and puts them
;; right. Goes back into <MountVolume>.
;; In: a2 = the volume, whose control block has the information, a5 = the information's buffer, a6 = the second stack
.proc MountFlatVolume
    moveq #FLAT_VOLUME_BYTES,d0
    movea.l a2,a0
    Trap SetPtrSize

    ; Reads the map, 3 bytes for 2 blocks.
    moveq #3,d2
    mulu [MountedVolume::BLOCKS,a2],d2
    addq.l #1,d2
    lsr.l #1,d2
    move.w d2,[MountedVolume::BLOCK_MAP_BYTES,a2]
    moveq #MAP_PLACE,d7
    move.l d2,d0
    Trap NewPtr, IN_SYSTEM
    bne.w MountVolume::DropCaches
    move.l a0,[MountedVolume::BLOCK_MAP,a2]
    moveq #MAP_BLOCK,d3
    CopyWord:
    move.w [0,a5,d7.w],[a0]+
    addq.w #2,d7
    subq.w #2,d2
    ble CheckFree
    cmpi.w #DISK_BLOCK_BYTES,d7
    bcs CopyWord
    addq.w #1,d3
    bsr.w GetVolumeBlock
    bne Fail
    moveq #0,d7
    bra CopyWord
    CheckFree:
    bsr CountFlatFree
    beq CheckFlatFiles
    BadInformation:
    moveq #ERROR_BAD_INFORMATION,d0
    Fail:
    bsr DisposeMap
    bra.w MountVolume::DropCaches
.endproc

;; Gives the memory of a flat volume's map back.
;; In: a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc DisposeMap
    movem.l d0/a0,-[a7]
    movea.l [MountedVolume::BLOCK_MAP,a2],a0
    Trap DisposPtr
    clr.l [MountedVolume::BLOCK_MAP,a2]
    movem.l [a7]+,d0/a0
    rts
.endproc

;; Counts the free allocation blocks in a flat volume's map.
;; In: a2 = the volume
;; Out: d1 = how many, a word, zero = set when it is what <MountedVolume::FREE_BLOCKS> has
.proc CountFlatFree
    moveq #FIRST_ALLOCATION_BLOCK,d3
    moveq #0,d1
    Next:
    bsr.w GetNextAllocationBlock
    bne Used
    addq.w #1,d1
    Used:
    cmp.w [MountedVolume::BLOCKS,a2],d3
    bhi Done
    addq.w #1,d3
    bra Next
    Done:
    cmp.w [MountedVolume::FREE_BLOCKS,a2],d1
    rts
.endproc

;; Checks the files in a flat volume's directory, for <MountFlatVolume>. D1 becomes how many there are, D2 the highest
;; number, and D7 the bits for what was wrong.
;; In: a2 = the volume, a6 = the second stack
.proc CheckFlatFiles
    moveq #0,d1
    moveq #0,d2
    moveq #0,d7
    bsr.w FirstDirectoryBlock
    bne MountFlatVolume::Fail

    ; An empty block needs no buffer.
    NextListBlock:
    tst.b [a5]
    bne CheckBlock
    movea.l a5,a0
    exg d1,d6
    moveq #CACHE_FORGET,d1
    jsr [ReleaseCacheBlock,pc]
    exg d1,d6
    CheckBlock:
    moveq #0,d0
    CheckFile:
    tst.b [0,a5,d0.w]
    beq BlockDone
    addq.w #1,d1
    cmp.l [FlatEntry::FILE,a5,d0.w],d2
    bhi CheckForks
    move.l [FlatEntry::FILE,a5,d0.w],d2
    CheckForks:
    lea [FlatEntry::FIRST_BLOCK,a5,d0.w],a3
    bsr CheckFlatFork
    bne MountFlatVolume::BadInformation
    lea [FlatEntry::RESOURCE_FIRST_BLOCK,a5,d0.w],a3
    bsr CheckFlatFork
    bne MountFlatVolume::BadInformation
    bsr.w NextFlatEntry
    bcs CheckFile
    BlockDone:
    bsr.w NextDirectoryBlock
    beq NextListBlock
    cmpi.w #ERROR_DIRECTORY_FULL,d0
    bne.w MountFlatVolume::Fail
    cmp.l [MountedVolume::NEXT_NUMBER,a2],d2
    bcs CheckCount
    addq.l #1,d2
    move.l d2,[MountedVolume::NEXT_NUMBER,a2]
    addq.b #1 << NEXT_NUMBER_FIXED_BIT,d7
    CheckCount:
    cmp.w [MountedVolume::ROOT_FILES,a2],d1
    beq CheckChanged
    move.w d1,[MountedVolume::ROOT_FILES,a2]
    addq.b #1 << COUNTS_FIXED_BIT,d7
    CheckChanged:
    tst.b d7
    beq Checked
    bsr.w CheckVolumeWritable
    bne Checked
    bsr.w MarkVolumeChanged
    Checked:
    or.b d7,[MountedVolume::ATTRIBUTES + 1,a2]
    bra.w MountVolume::FindKnown
.endproc

;; Compares the bytes set aside for a file's fork in a flat volume's directory with its allocation blocks in the map,
;; and puts it right.
;; In: a2 = the volume, a3 = the fork in the directory, from its first block on, a5 = the directory's block, d7 = the
;;   bits for what was wrong
;; Out: zero = set when it is right now, and not when the map goes in a circle or the volume can't be written, d7 = with
;;   <BLOCKS_FIXED_BIT> set when it was put right
;; Keeps: d0-d6, a0-a2, a4-a7
.proc CheckFlatFork
    movem.l d0-d6,-[a7]
    move.w [MountedVolume::BLOCKS,a2],d1
    moveq #0,d6
    move.l [MountedVolume::BLOCK_BYTES,a2],d2
    move.w [a3],d3
    beq Compare
    NextBlock:
    bsr.w GetNextAllocationBlock
    subq.w #1,d1
    bcs Return
    move.w d5,d3
    beq Compare
    add.l d2,d6
    cmpi.w #LAST_BLOCK,d3
    bne NextBlock
    Compare:
    move.w [a3]+,d3
    move.l [a3]+,d4
    move.l [a3]+,d5
    cmp.l d5,d6
    beq Good
    move.l d6,-[a3]
    bne CheckEnd
    clr.w d3
    CheckEnd:
    cmp.l d6,d4
    bls Write
    move.l d6,d4
    Write:
    move.l d4,-[a3]
    move.w d3,-[a3]
    bsr.w CheckVolumeWritable
    bne Return
    jsr [MarkBlockChanged,pc]
    bset #BLOCKS_FIXED_BIT,d7
    Good:
    moveq #0,d1
    Return:
    movem.l [a7]+,d0-d6
    rts
.endproc

;; Writes a flat volume's information and map to its disk, if they have changed, and what is left in the caches. When
;; <KeepsOpen> is 0, it forgets the volume too.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc FlushFlatVolume
    move.l [a7]+,-[a6]
    movem.l d1-d7/a0-a5,-[a6]
    tst.w [MountedVolume::DRIVE,a2]
    beq Written
    tst.b [MountedVolume::FLAGS,a2]
    bpl Flush

    ; A map that doesn't agree with the count of free blocks isn't written.
    bsr.w CountFlatFree
    bne Flush
    moveq #INFORMATION_BLOCK,d3
    bsr.w GetVolumeBlockToWrite
    bne Return
    jsr [MarkBlockChanged,pc]
    moveq #FLAT_INFORMATION_BYTES / 2 - 1,d0
    movea.l a5,a1
    lea [MountedVolume::KIND,a2],a0
    move.l [Time].w,[MountedVolume::CHANGED,a2]
    CopyInformation:
    move.w [a0]+,[a1]+
    dbf d0,CopyInformation
    movea.l [MountedVolume::BLOCK_MAP,a2],a0
    move.w [MountedVolume::BLOCK_MAP_BYTES,a2],d2
    moveq #MAP_PLACE,d7
    CopyWord:
    move.w [a0]+,[0,a5,d7.w]
    addq.w #2,d7
    subq.w #2,d2
    ble ClearRest
    cmpi.w #DISK_BLOCK_BYTES,d7
    bcs CopyWord
    addq.w #1,d3
    bsr.w GetVolumeBlockToWrite
    bne Return
    jsr [MarkBlockChanged,pc]
    moveq #0,d7
    bra CopyWord
    ClearRest:
    cmpi.w #DISK_BLOCK_BYTES,d7
    bcc Flush
    clr.w [0,a5,d7.w]
    addq.w #2,d7
    bra ClearRest
    Flush:
    bsr.w FlushVolume
    bne Return
    Written:
    clr.b [MountedVolume::FLAGS,a2]
    tst.b [KeepsOpen].w
    bne Good
    tst.w [MountedVolume::DRIVE,a2]
    beq Remove
    bsr.w DisposeMap
    Remove:
    bsr.w RemoveVolume
    Good:
    moveq #0,d0
    Return:
    movem.l [a6]+,d1-d7/a0-a5
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; An earlier <GetVolumeInformation>, which only tells what the flat file system had. Nothing in the ROM calls it.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc OldGetVolumeInformation
    bsr.w StartFileCall
    move.w [IoParam::VOLUME_INDEX,a0],d2
    bgt ByIndex
    beq ByNumber
    bsr.w FindCallVolume
    bra Found
    ByNumber:
    bsr.w FindCallVolume::ByNumber
    Found:
    bne Finish
    bra CheckFiles
    ByIndex:
    move.l [VCBQHdr + Queue::HEAD].w,d1
    NextVolume:
    beq.w GetVolume::NoVolume
    subq.w #1,d2
    movea.l d1,a2
    beq CheckFiles
    move.l [a2],d1
    bra NextVolume
    CheckFiles:
    bset #FILES_OPEN_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    bsr FirstFileEntry
    CheckFile:
    cmpa.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    beq Copy
    bsr NextFileEntry
    bcs CheckFile
    bclr #FILES_OPEN_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    Copy:
    moveq #MountedVolume::FREE_BLOCKS - MountedVolume::CREATED,d0
    CopyWord:
    move.w [MountedVolume::CREATED,a2,d0.w],[VolumeParam::CREATED,a0,d0.w]
    subq.w #2,d0
    bpl CopyWord
    bsr.w CopyVolumeName
    Finish:
    bra.w FinishFileCall
.endproc
