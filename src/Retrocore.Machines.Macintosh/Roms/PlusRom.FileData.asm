; retrocore: style=strict
;; Macintosh Plus and SE ROMs: reading and writing files ($404ECE-$4055DF and $406970-$40708B)
;;
;; The calls about open files. A read or a write starts at a byte of the file and may end in the middle of a block. The
;; part blocks at its two ends go through <MountedVolume::CACHE>, and the whole blocks between go straight between the
;; disk and the program's memory (<ReadBlocks>, <WriteBlocks>).
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has the calls. As in <MountVolume>'s source, "the second stack" is the
;; File Manager's own at A6.

;; The result when a volume has no free allocation blocks left.
;; Also: dskFulErr (INSIDEMAC4)
ERROR_DISK_FULL = -34

;; The result when the disk's driver had an error, which <DiskError> has, or when what was read isn't what is in memory.
;; Also: ioErr (INSIDEMAC4)
ERROR_IO = -36

;; The result for a free entry of the open files' table.
;; Also: fnOpnErr (INSIDEMAC4)
ERROR_FILE_NOT_OPEN = -38

;; The result for reading or going past a file's end.
;; Also: eofErr (INSIDEMAC4)
ERROR_END_OF_FILE = -39

;; The result for going before a file's start.
;; Also: posErr (INSIDEMAC4)
ERROR_POSITION = -40

;; The result for writing a file that was opened to be read.
;; Also: wrPermErr (INSIDEMAC4)
ERROR_ONLY_READING = -61

;; Of the low byte of <IoParam::POSITION_MODE>, set to compare the file with memory instead of reading it.
COMPARE_BIT = 6

;; Where the first block of a file's resource fork has a copy of its name and most of its record in the catalog.
RESOURCE_COPY = $30

;; The least length of a resource fork that has them.
RESOURCE_COPY_END = $80

;; The bytes of the name there, with its length.
NAME_BYTES = 32

;; How far the resource fork's first block, end and space are from the data fork's in a file's record.
FORK_BYTES = 10

;; Finds where in a file a read or a write starts, and moves the file's mark there, but not past the file's end.
;; In: d1 = the open file, a word, a0 = the parameter block, a1 = the open files' table
;; Out: d0 = 0, or <ERROR_PARAMETERS> for less than 0 bytes, or <ERROR_POSITION>, zero = set when there is none,
;;   d7 = how many bytes, and without an error d5 = the mark, d4 = the file's end, d2 = how far the start is after the
;;   end, or below 0 before it. With <ERROR_POSITION> D5 is the place below 0, and with <ERROR_PARAMETERS> it is as it
;;   was. <IoParam::ACTUAL> is 0
;; Keeps: d1, d3, d6, a0-a7
.proc FindPosition
    clr.l [IoParam::ACTUAL,a0]
    moveq #ERROR_PARAMETERS,d0
    move.l [IoParam::COUNT,a0],d7
    bmi Return
    move.l [IoParam::POSITION,a0],d2
    move.l [OpenFileEntry::POSITION,a1,d1.w],d5
    move.l [OpenFileEntry::END,a1,d1.w],d4

    ; Two bits for where the position is from: 0 the mark, without a position, 1 the start, 2 the end, 3 the mark.
    move.b [IoParam::POSITION_MODE + 1,a0],d0
    roxr.b #2,d0
    bcc NotRelative
    bmi FromHere
    move.l d4,d5
    FromHere:
    add.l d2,d5
    bra CheckStart
    NotRelative:
    bpl CheckStart
    move.l d2,d5
    CheckStart:
    bpl Limit
    moveq #ERROR_POSITION,d0
    bra Return
    Limit:
    move.l d5,d2
    sub.l d4,d2
    ble SetMark
    move.l d4,d5
    SetMark:
    move.l d5,[OpenFileEntry::POSITION,a1,d1.w]
    moveq #0,d0
    Return:
    rts
.endproc

;; Tells where a file's mark is, in <IoParam::POSITION>: the GetFPos trap. Goes on into <SetPosition>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc GetPosition
    clr.b [IoParam::POSITION_MODE + 1,a0]
.endproc

;; Moves a file's mark: the SetFPos trap. Goes on into <ReadFile>, to read 0 bytes.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetPosition
    clr.l [IoParam::COUNT,a0]
.endproc

;; Reads from a file: the Read trap for files. It can also compare the file with memory (<COMPARE_BIT>), or stop after a
;; character: the high byte of <IoParam::POSITION_MODE>, when the low one's bit 7 is set.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc ReadFile
    bsr.w StartFileCall
    bsr.w FindCallFile
    bne.w Finish
    bsr FindPosition
    bne SetMark

    ; D2 becomes how much there is from the start to the file's end, and D7 how much of the read that allows.
    neg.l d2
    bmi AtEnd
    cmp.l d2,d7
    ble Limited
    move.l d2,d7
    Limited:
    tst.l d7
    beq Good
    move.w [IoParam::POSITION_MODE,a0],d2
    lsr.w #8,d2
    bcs ToCharacter

    ; To compare, what was written has to be on the disk.
    btst #COMPARE_BIT,[IoParam::POSITION_MODE + 1,a0]
    beq CheckPart
    movem.l d1/a1,-[a6]
    move.w d1,d0
    moveq #0,d1
    movea.l [MountedVolume::CACHE,a2],a1
    .if SE_ROM
    st [CacheChecksOff].w
    .endif
    jsr [FlushCache,pc]
    movem.l [a6]+,d1/a1
    CheckPart:
    move.w d5,d2
    andi.w #DISK_BLOCK_BYTES - 1,d2
    beq WholeBlocks
    PartBlock:
    bsr.w GetFileBlock
    bne CheckEnd
    btst #COMPARE_BIT,[IoParam::POSITION_MODE + 1,a0]
    sne d0
    bsr.w CopyPart
    bne CheckEnd
    WholeBlocks:
    move.l d7,d4
    beq Good
    andi.w #-DISK_BLOCK_BYTES,d4
    tst.l d4
    beq PartBlock
    jsr [ReadBlocks,pc]
    bne CheckEnd
    bsr.w MoveMark
    bra WholeBlocks
    Good:
    moveq #0,d0
    CheckEnd:
    tst.w d0
    bne SetMark
    move.l [IoParam::ACTUAL,a0],d2
    cmp.l [IoParam::COUNT,a0],d2
    beq SetMark
    AtEnd:
    moveq #ERROR_END_OF_FILE,d0
    SetMark:
    move.l d5,[OpenFileEntry::POSITION,a1,d1.w]
    move.l d5,[IoParam::POSITION,a0]
    Finish:
    bra.w FinishFileCall

    ; Reads up to a character, a byte at a time.
    ToCharacter:
    bsr GetFileBlock
    bne CheckEnd
    move.l d5,d2
    andi.w #DISK_BLOCK_BYTES - 1,d2
    movea.l [IoParam::BUFFER,a0],a3
    move.l [IoParam::ACTUAL,a0],d4
    NextByte:
    move.b [0,a5,d2.w],d0
    move.b d0,[0,a3,d4.l]
    addq.l #1,[IoParam::ACTUAL,a0]
    addq.l #1,d4
    addq.w #1,d2
    addq.l #1,d5
    cmp.b [IoParam::POSITION_MODE,a0],d0
    bne OtherByte
    moveq #0,d0
    bra SetMark
    OtherByte:
    subq.l #1,d7
    beq Good
    cmp.w d6,d2
    bcs NextByte
    bra ToCharacter
.endproc

;; Gets the block of a file at its mark, to write a part of it. One after the file's old end isn't read first.
;; In: d1 = the open file, a word, d3 = the file's old end, rounded up to a block, d5 = the mark, a2 = the volume,
;;   a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the block, d6 = <DISK_BLOCK_BYTES>
;; Keeps: d1-d5, d7, a0-a2, a4, a7
.proc GetBlockToWrite
    bsr GetBlock
    cmp.l d3,d5
    bcs GetFileBlock::Choose
    moveq #CACHE_NEW,d1
    bra GetFileBlock::Choose
.endproc

;; Gets the block of a file at its mark. To compare it, it is read again.
;; In: d1 = the open file, a word, d5 = the mark, a0 = the parameter block, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the block, d6 = <DISK_BLOCK_BYTES>
;; Keeps: d1-d5, d7, a0-a2, a4, a7
.proc GetFileBlock
    bsr GetBlock
    btst #COMPARE_BIT,[IoParam::POSITION_MODE + 1,a0]
    beq Choose
    moveq #1 << CACHE_AGAIN_BIT,d1
    Choose:
    movea.l [MountedVolume::CACHE,a2],a1
    move.l d5,d2
    lsr.l #8,d2
    lsr.l #1,d2
    rts
.endproc

;; Gets a block for the routine that calls this first, whose rest chooses it: this goes back into that routine, and when
;; it returns, gets the block and goes back to its caller. The block isn't held.
;; In: d1 = the open file, a word, a6 = the second stack
;; Out: a5 = the block, d6 = <DISK_BLOCK_BYTES>, d0 = 0, or an error, zero = set when there is none. While the caller's
;;   rest runs, D0 is the open file and D1 is 0. It puts how to get the block in D1, the block's number in D2 and the
;;   cache in A1, and can change D0 to a volume's reference number
;; Keeps: d1-d5, d7, a0-a4
.proc GetBlock
    movem.l d1-d2/a0-a1,-[a6]
    movea.l [a7]+,a1
    move.l [a7]+,-[a6]
    move.w d1,d0
    moveq #0,d1
    moveq #DISK_BLOCK_BYTES >> 8,d6
    lsl.l #8,d6
    jsr [a1]
    addq.b #1 << CACHE_DONT_HOLD_BIT,d1
    jsr [GetCacheBlock,pc]
    movea.l a0,a5
    move.l [a6]+,-[a7]
    movem.l [a6]+,d1-d2/a0-a1
    tst.w d0
    rts
.endproc

;; Writes to a file: the Write trap for files.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc WriteFile
    bsr.w StartFileCall
    bsr.w FindCallFileToWrite
    bne Finish
    bsr.w FindPosition
    bne Grown

    ; A start after the file's end is allowed here. The whole blocks between stay as they are on the disk, and when the
    ; start is in a block after the file's last one, what is before it there gets what the cache's buffer had.
    tst.l d2
    bmi FindEnd
    add.l d2,d5
    FindEnd:
    move.l #DISK_BLOCK_BYTES - 1,d3
    add.l d4,d3
    andi.w #-DISK_BLOCK_BYTES,d3
    move.l d5,d4
    add.l d7,d4
    cmp.l [OpenFileEntry::END,a1,d1.w],d4
    bls Start
    sub.l [OpenFileEntry::SPACE,a1,d1.w],d4
    bls SetEnd
    bsr.w GrowFile
    Grown:
    bne SetMark
    SetEnd:
    move.l d5,d4
    add.l d7,d4
    move.l d4,[OpenFileEntry::END,a1,d1.w]
    Start:
    move.w d5,d0
    andi.w #DISK_BLOCK_BYTES - 1,d0
    beq WholeBlocks
    PartBlock:
    bsr.w GetBlockToWrite
    bne Written
    moveq #1,d0
    bsr CopyPart
    jsr [MarkBlockChanged,pc]
    WholeBlocks:
    move.l d7,d4
    beq Good
    andi.w #-DISK_BLOCK_BYTES,d4
    tst.l d4
    beq PartBlock
    jsr [WriteBlocks,pc]
    bne Written
    bsr MoveMark
    bra WholeBlocks
    Good:
    moveq #0,d0
    Written:
    bsr.w ShareFileState
    move.l d5,[OpenFileEntry::POSITION,a1,d1.w]
    SetMark:
    move.l [OpenFileEntry::POSITION,a1,d1.w],[IoParam::POSITION,a0]
    Finish:
    bra.w FinishFileCall
.endproc

;; Counts bytes that were read or written.
;; In: d6 = how many, d7 = how many are left, d5 = the mark, a0 = the parameter block
;; Out: d7 = how many are left now, d5 = the new mark
;; Keeps: d0-d4, d6, a0-a7
.proc MoveMark
    sub.l d6,d7
    add.l d6,[IoParam::ACTUAL,a0]
    add.l d6,d5
    rts
.endproc

;; Copies between the program's memory and a block, from the mark to the block's end or to the end of the read or write.
;; In: d0 = 0 to read, above 0 to write, or below 0 to compare, a byte, d5 = the mark, d6 = <DISK_BLOCK_BYTES>, d7 = how
;;   many bytes are left, a0 = the parameter block, a5 = the block
;; Out: d0 = 0, or <ERROR_IO> when comparing finds a difference, zero = set when there is none, d5 = the new mark,
;;   d7 = how many bytes are left now, a3 = where in the program's memory this was
;; Keeps: d1, d3, d4, a0-a2, a4-a7
.proc CopyPart
    move.l d5,d2
    andi.w #DISK_BLOCK_BYTES - 1,d2
    sub.w d2,d6
    cmp.l d6,d7
    bcc Counted
    move.l d7,d6
    Counted:
    movea.l [IoParam::BUFFER,a0],a3
    adda.l [IoParam::ACTUAL,a0],a3
    bsr MoveMark
    movem.l d1/a0-a2,-[a7]
    movea.l a3,a0
    movea.l a5,a1
    adda.w d2,a1
    tst.b d0
    bgt Copy
    bmi Compare
    exg a0,a1
    Copy:
    move.l d6,d0
    movea.l [BlockMoveVector].w,a2
    jsr [a2]
    Good:
    moveq #0,d0
    Return:
    movem.l [a7]+,d1/a0-a2
    rts
    Compare:
    moveq #ERROR_IO,d0
    subq.w #1,d6
    CompareByte:
    cmpm.b [a0]+,[a1]+
    dbne d6,CompareByte
    bne Return
    bra Good
.endproc

;; Gets the first block of a flat volume's directory.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d3 = the block's number, a word, a5 = the block
;; Keeps: d1, d2, d4, d5, d7, a0-a4, a6, a7
.proc FirstDirectoryBlock
    move.w [MountedVolume::SEARCH_START,a2],d0
    move.w [MountedVolume::MAP_START,a2],d3
    add.w d3,d0
    move.w d0,[ListEnd].w
    bra GetDirectoryBlock
.endproc

;; Gets the next block of a flat volume's directory, after the one that was got last. Goes on into <GetDirectoryBlock>.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, <ERROR_DIRECTORY_FULL> after the last one, zero = set when there is none, d3 = the block's
;;   number, a word, a5 = the block
;; Keeps: d1, d2, d4, d5, d7, a0-a4, a6, a7
.proc NextDirectoryBlock
    move.w [ListBlock].w,d3
    addq.w #1,d3
    cmp.w [ListEnd].w,d3
    bcs GetDirectoryBlock
    moveq #ERROR_DIRECTORY_FULL,d0
    rts
.endproc

;; Gets a block of a flat volume's directory.
;; In: d3 = the block's number, a word, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the block
;; Keeps: d1-d5, d7, a0-a4, a6, a7
.proc GetDirectoryBlock
    move.w d3,[ListBlock].w
    bsr.w GetBlock
    movea.l [CatalogCache].w,a1
    bra GetVolumeBlockToWrite::ChooseBlock
.endproc

;; Gets a block of a volume, by way of <VolumeCache>.
;; In: d3 = the block's number, a word, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the block
;; Keeps: d1-d5, d7, a0-a4, a6, a7
.proc GetVolumeBlock
    bsr.w GetBlock
    bra GetVolumeBlockToWrite::Choose
.endproc

;; Gets the buffer for a block of a volume that is to be written whole, so that it isn't read.
;; In: d3 = the block's number, a word, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the buffer
;; Keeps: d1-d5, d7, a0-a4, a6, a7
.proc GetVolumeBlockToWrite
    bsr.w GetBlock
    moveq #CACHE_NEW,d1
    Choose:
    movea.l [VolumeCache].w,a1
    ChooseBlock:
    moveq #0,d2
    move.w d3,d2
    move.w [MountedVolume::NUMBER,a2],d0
    rts
.endproc

;; Writes out what an open file has changed: the FlushFile trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc FlushFile
    bsr.w StartFileCall
    st [KeepsOpen].w
    bra CloseFile::Flush
.endproc

;; Closes a file, for the Close trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc CloseFile
    bsr.w StartFileCall
    clr.b [KeepsOpen].w
    Flush:
    bsr.w FindCallFile
    beq Offline
    cmpi.w #ERROR_VOLUME_OFFLINE,d0
    bne Finish
    Offline:
    bsr FlushOpenFile
    Finish:
    bra.w FinishFileCall
.endproc

;; Writes out what an open file has changed, and closes it when <KeepsOpen> is 0. The file's length, its extents and the
;; time go to its record in the catalog or its entry in a flat volume's directory.
;; In: d1 = the open file, a word, a0 = the parameter block, whose <IoParam::REFERENCE> in the Macintosh Plus has to
;;   be the same file when it closes a changed one on a hierarchical volume, a1 = the open files' table, a2 = the
;;   volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d5, d7, a0-a7
.proc FlushOpenFile
    move.l [a7]+,-[a6]
    movem.l d1-d3/a0-a5,-[a6]
    bsr.w IsHierarchical
    bne.w Flat

    ; A file of the volume's own has its tree first, whose routine can also close it. In the Macintosh SE that is only
    ; for other files that have a tree.
    tst.l [OpenFileEntry::TREE,a1,d1.w]
    beq CheckDrive
    .if SE_ROM
    cmpi.l #FIRST_FILE_NUMBER,[OpenFileEntry::FILE,a1,d1.w]
    bls CheckDrive
    .endif
    move.w d1,d0
    tst.b [KeepsOpen].w
    bne FlushTreeFile
    jsr [CloseTree,pc]
    bra TreeDone
    FlushTreeFile:
    jsr [FlushTree,pc]
    TreeDone:
    bne.w Return
    CheckDrive:
    moveq #0,d0
    tst.w [MountedVolume::DRIVE,a2]
    beq.w FreeEntry
    cmpi.l #FIRST_FILE_NUMBER,[OpenFileEntry::FILE,a1,d1.w]
    bcs.w FreeEntry
    bclr #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq.w Good
    .if SE_ROM = 0
    tst.b [KeepsOpen].w
    bne UpdateRecord
    .endif

    ; Closing a file that can be written, and in the Macintosh SE writing it out too, frees the blocks after
    ; <OpenFileEntry::SPACE>, which it got in clumps or
    ; <SetFileEnd> left. For a file with its own clumps, that is first rounded up to them.
    .if SE_ROM
    bsr.w FindCallFileToWrite::CheckWritable
    .else
    bsr.w FindCallFileToWrite
    .endif
    bne UpdateRecord
    move.l [OpenFileEntry::SPACE,a1,d1.w],d3
    btst #OWN_CLUMP_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq Truncate
    movem.l d0-d1,-[a7]
    move.l d3,d0
    move.l [OpenFileEntry::CLUMP_BYTES,a1,d1.w],d1
    bsr.w GetClumpBlocks
    move.l [MountedVolume::BLOCK_BYTES,a2],d1
    mulu d1,d0
    move.l d0,d3
    movem.l [a7]+,d0-d1
    Truncate:
    .if SE_ROM
    moveq #0,d2
    .endif
    jsr [SetFileSpace,pc]
    bne.w FlushBlocks
    .if SE_ROM
    bclr #7,[OpenFileEntry::FLAGS,a1,d1.w]
    .endif
    UpdateRecord:
    move.l a1,-[a6]
    move.l [OpenFileEntry::DIRECTORY,a1,d1.w],d0
    lea [OpenFileEntry::NAME,a1,d1.w],a0
    moveq #0,d2
    jsr [FindInCatalog,pc]
    movea.l a1,a5
    movea.l [a6]+,a1
    bne.w FlushBlocks
    movem.l a0-a1,-[a7]
    lea [OpenFileEntry::EXTENTS,a1,d1.w],a0
    lea [FileRecord::EXTENTS,a5],a3
    btst #9,[OpenFileEntry::FLAGS,a1,d1.w]
    beq CopyExtents
    lea [FileRecord::RESOURCE_EXTENTS,a5],a3
    CopyExtents:
    movea.l a3,a1
    moveq #EXTENTS_BYTES,d0
    Trap BlockMove
    movem.l [a7]+,a0-a1
    lea [FileRecord::FIRST_BLOCK,a5],a3
    bsr.w CopyForkEnds
    move.l [Time].w,[FileRecord::CHANGED,a5]
    jsr [UpdateInCatalog,pc]
    bne FlushBlocks

    ; The resource fork's first block gets a copy of the name and the record, in bytes that a resource file leaves for
    ; the system. The ROM does nothing with it.
    btst #9,[OpenFileEntry::FLAGS,a1,d1.w]
    beq Good
    cmpi.l #RESOURCE_COPY_END,[OpenFileEntry::END,a1,d1.w]
    bcs Good
    movem.l d1/a1,-[a6]
    movea.l a0,a3
    movea.l [MountedVolume::CACHE,a2],a1
    move.w d1,d0
    moveq #0,d1
    moveq #0,d2
    jsr [GetCacheBlock,pc]
    bne CopyDone
    move.l a0,-[a7]
    lea [RESOURCE_COPY,a0],a1
    lea [KEY_NAME,a3],a0
    moveq #NAME_BYTES,d0
    Trap BlockMove
    moveq #NAME_BYTES,d0
    adda.l d0,a1
    lea [FileRecord::FLAGS,a5],a0
    moveq #FileRecord::FILE - FileRecord::FLAGS,d0
    Trap BlockMove
    moveq #FileRecord::FILE - FileRecord::FLAGS,d0
    adda.l d0,a1
    lea [FileRecord::MORE_FINDER,a5],a0
    moveq #16,d0
    Trap BlockMove
    moveq #16,d0
    adda.l d0,a1
    move.l [FileRecord::CREATED,a5],[a1]+
    move.l [FileRecord::END,a5],[a1]+
    move.l [FileRecord::RESOURCE_END,a5],[a1]+
    movea.l [a7]+,a0
    movea.l [MountedVolume::CACHE,a2],a1
    moveq #CACHE_CHANGED,d1
    jsr [ReleaseCacheBlock,pc]
    CopyDone:
    movem.l [a6]+,d1/a1
    Good:
    moveq #0,d0
    FlushBlocks:
    movem.l d0-d1/a1,-[a6]
    move.w d1,d0
    moveq #0,d1
    tst.b [KeepsOpen].w
    bne Write
    moveq #FLUSH_FORGET,d1
    Write:
    movea.l [MountedVolume::CACHE,a2],a1
    jsr [FlushCache,pc]
    bsr.w IsHierarchical
    beq Flushed
    bsr.w FlushVolumeCatalog
    Flushed:
    movem.l [a6]+,d0-d1/a1
    FreeEntry:
    tst.b [KeepsOpen].w
    bne Return
    lea [0,a1,d1.w],a3
    moveq #FILE_CONTROL_BYTES / 2 - 1,d2
    Clear:
    clr.w [a3]+
    dbf d2,Clear
    Return:
    movem.l [a6]+,d1-d3/a0-a5
    move.l [a6]+,-[a7]
    tst.w d0
    rts
    Flat:
    bclr #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq Good
    move.w [OpenFileEntry::DIRECTORY_BLOCK,a1,d1.w],d3
    bsr.w GetDirectoryBlock
    bne FlushBlocks
    moveq #0,d0
    move.l [OpenFileEntry::FILE,a1,d1.w],d3
    CompareFile:
    cmp.l [FlatEntry::FILE,a5,d0.w],d3
    beq FileFound
    bsr.w NextFlatEntry
    bcs CompareFile
    moveq #ERROR_NO_FILE,d0
    bra FlushBlocks
    FileFound:
    lea [FlatEntry::FIRST_BLOCK,a5,d0.w],a3
    bsr CopyForkEnds
    move.l [Time].w,[FlatEntry::CHANGED,a5,d0.w]
    jsr [MarkBlockChanged,pc]
    bra Good
.endproc

;; Copies an open file's first allocation block, its end and its space to where they are in its record in the catalog,
;; its entry in a flat volume's directory or a parameter block: the resource fork's after the data fork's.
;; In: d1 = the open file, a word, a1 = the open files' table, a3 = where the data fork's go
;; Out: a3 = after the fork's
;; Keeps: d0-d2, d4-d7, a0-a2, a4-a7
.proc CopyForkEnds
    move.l a4,-[a7]
    lea [OpenFileEntry::FLAGS,a1,d1.w],a4
    move.w [a4]+,d3
    lsl.w #8 - RESOURCE_FORK_BIT,d3
    bcc Copy
    adda.w #FORK_BYTES,a3
    Copy:
    move.w [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    movea.l [a7]+,a4
    rts
.endproc

;; Tells how many bytes an open file has, in <IoParam::MISCELLANEOUS>: the GetEOF trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc GetFileEnd
    bsr.w StartFileCall
    bsr FindCallFile
    bne Finish
    move.l [OpenFileEntry::END,a1,d1.w],[IoParam::MISCELLANEOUS,a0]
    Finish:
    bra.w FinishFileCall
.endproc

;; Finds the open file that a call is for. <CallVolume> becomes its volume.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, d1 = the open file, a word, a1 = the open files' table,
;;   d2 = the file's number, a2 = its volume
;; Keeps: d3-d7, a0, a3-a7
.proc FindCallFile
    move.l [FindCallFileVector].w,-[a7]
    rts
    Routine:
    movea.l [FCBSPtr].w,a1
    moveq #0,d1
    move.w [IoParam::REFERENCE,a0],d1
    bsr CheckFileReference
    bne Done
    move.l [OpenFileEntry::FILE,a1,d1.w],d2
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    move.l a2,[CallVolume].w
    bsr.w CheckOnline
    Done:
    tst.w d0
    rts
.endproc

;; Is a reference number that of an open file?
;; In: d1 = the number, a word, a1 = the open files' table
;; Out: d0 = 0, or <ERROR_BAD_REFERENCE> or <ERROR_FILE_NOT_OPEN>, zero = set when it is
;; Keeps: d1, d3-d7, a0-a7
.proc CheckFileReference
    moveq #ERROR_BAD_REFERENCE,d0
    moveq #0,d2
    move.w d1,d2
    divu #FILE_CONTROL_BYTES,d2
    swap d2
    subq.w #FIRST_FILE_ENTRY,d2
    bne Done
    cmp.w [a1],d1
    bcc Done
    moveq #ERROR_FILE_NOT_OPEN,d0
    tst.l [OpenFileEntry::FILE,a1,d1.w]
    beq Done
    moveq #0,d0
    Done:
    tst.w d0
    rts
.endproc

;; Finds the open file that a call is for, and checks that it can be written.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, d1 = the open file, a word, a1 = the open files' table,
;;   d2 = the file's number, a2 = its volume
;; Keeps: d3-d7, a0, a3-a7
.proc FindCallFileToWrite
    .if SE_ROM
    move.l [FindCallFileToWriteVector].w,-[a7]
    rts
    Routine:
    .endif
    bsr FindCallFile
    bne Done
    .if SE_ROM
    CheckWritable:
    .endif
    moveq #ERROR_ONLY_READING,d0
    btst #WRITABLE_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq Done
    bsr.w CheckVolumeWritable
    Done:
    tst.w d0
    rts
.endproc

;; Tells about an open file: the GetFCBInfo call, with an <OpenFileParam>.
;; In: a0 = the parameter block, d1 = the trap word, in the Macintosh Plus a2 = the volume when the index is 0, by a
;;   mistake: <HfsDispatch> leaves the routine's address there, and then the volume's number is wrong and the result
;;   <ERROR_EXTERNAL>
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc GetFCBInfo
    bsr.w StartFileCall
    bsr FindIndexedFile
    bne Finish
    move.w d1,[IoParam::REFERENCE,a0]
    lea [0,a1,d1.w],a3
    move.l a0,-[a7]
    lea [OpenFileParam::ENTRY,a0],a1
    movea.l a3,a0
    moveq #OpenFileEntry::VOLUME,d0
    Trap BlockMove
    movea.l [a7]+,a0
    move.w [MountedVolume::NUMBER,a2],[OpenFileParam::VOLUME,a0]
    move.l [OpenFileEntry::CLUMP_BYTES,a3],[OpenFileParam::CLUMP_BYTES,a0]
    move.l [OpenFileEntry::DIRECTORY,a3],[OpenFileParam::DIRECTORY,a0]
    move.l [IoParam::NAME,a0],d0
    beq NameDone
    movea.l d0,a1
    move.l a0,-[a7]
    lea [OpenFileEntry::NAME,a3],a0
    moveq #1,d0
    add.b [a0],d0
    Trap BlockMove
    movea.l [a7]+,a0

    ; For another file system's routine at <ToExtFS>.
    NameDone:
    move.l a2,[CallVolume].w
    move.l a3,d1
    bsr.w CheckOwnVolume
    Finish:
    bra.w FinishFileCall
.endproc

;; Finds an open file by its place among all, or among those of a volume, or by its reference number when
;; <OpenFileParam::INDEX> is 0. A hierarchical volume's own files don't count.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, d1 = the open file, a word, a1 = the open files' table,
;;   a2 = its volume, or in the Macintosh Plus as it was when the reference number told
;; Keeps: d4-d7, a0, a4-a7
.proc FindIndexedFile
    movea.l [FCBSPtr].w,a1
    move.w [IoParam::REFERENCE,a0],d1
    move.w [OpenFileParam::INDEX,a0],d0
    beq Check
    moveq #0,d2
    move.w [IoParam::VOLUME,a0],d2
    beq Search
    move.w d2,d0
    bsr.w FindCallVolume::ByNumber
    bne Done
    move.l a2,d2
    move.w [OpenFileParam::INDEX,a0],d0
    Search:
    bsr.w FirstFileEntry
    CheckEntry:
    move.l [OpenFileEntry::FILE,a1,d1.w],d3
    beq Skip
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    bsr.w IsHierarchical
    bne CompareVolume
    cmpi.l #FIRST_FILE_NUMBER,d3
    bcs Skip
    CompareVolume:
    tst.l d2
    beq Count
    cmp.l [OpenFileEntry::VOLUME,a1,d1.w],d2
    bne Skip
    Count:
    subq.w #1,d0
    beq Check
    Skip:
    bsr.w NextFileEntry
    bcs CheckEntry
    moveq #ERROR_FILE_NOT_OPEN,d0
    bra Done
    Check:
    bsr.w CheckFileReference
    .if SE_ROM
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    .endif
    Done:
    tst.w d0
    rts
.endproc

;; Locks a part of a file, or unlocks it: the calls LockRng and UnlockRng, which are for file servers. On the ROM's own
;; volumes they do nothing.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc LockRange
    bsr.w StartFileCall
    bsr.w FindCallFile
    bne Finish
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Sets aside more bytes for a file, as many as there are. With <HIERARCHICAL_BIT> in the trap word they have to be in
;; one piece on a hierarchical volume.
;; In: d1 = the open file, a word, d4 = how many bytes, a0 = the parameter block, a1 = the open files' table, a2 = the
;;   volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d6 = as <AddExtents> or <GrowFlatFile> has it
;; Keeps: d1-d3, d5, d7, a0-a7
.proc GrowFork
    .if SE_ROM
    moveq #0,d0
    .endif
    bsr.w IsHierarchical
    .if SE_ROM
    bne.w GrowFlatFile::AtLeast
    .else
    bne Flat
    .endif
    bsr.w HasLongForm
    .if SE_ROM
    beq Grow
    moveq #IN_ONE_PIECE,d0
    Grow:
    bra.w GrowFile::WithFlags
    .else
    beq.w GrowFile
    bra.w GrowFileInOne
    Flat:
    moveq #0,d0
    bra.w GrowFlatFile::AtLeast
    .endif
.endproc

;; Sets aside more bytes for a file: the Allocate trap, and AllocContig, whose trap word has <HIERARCHICAL_BIT>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too, and <IoParam::ACTUAL> the bytes that were set aside. That
;;   isn't set when a hierarchical volume has some room but not enough, though Allocate has given the file what there
;;   was
.proc AllocateFile
    bsr.w StartFileCall
    bsr.w FindCallFileToWrite
    bne Finish
    moveq #0,d6
    move.l [IoParam::COUNT,a0],d4
    beq Allocated
    tst.w [MountedVolume::FREE_BLOCKS,a2]
    beq Allocated
    bsr GrowFork
    bne Finish
    Allocated:
    move.l d6,[IoParam::ACTUAL,a0]
    .if SE_ROM
    bsr ShareFileState
    .else
    bsr.w ShareFileState
    .endif
    moveq #ERROR_DISK_FULL,d0
    cmp.l [IoParam::COUNT,a0],d6
    bcs Finish
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Makes a file longer or shorter, to <IoParam::MISCELLANEOUS>: the SetEOF trap. With <HIERARCHICAL_BIT> in the trap
;; word it only makes it shorter, and sets aside as much space as the call says.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetFileEnd
    bsr.w StartFileCall
    bsr.w FindCallFileToWrite
    bne Finish
    move.l [IoParam::MISCELLANEOUS,a0],d7
    move.l d7,d4
    sub.l [OpenFileEntry::SPACE,a1,d1.w],d4
    bhi Grow
    bcs Shorten
    SetEnd:
    bsr.w HasLongForm
    beq Set
    cmp.l [OpenFileEntry::END,a1,d1.w],d7
    bcc Share
    Set:
    move.l d7,[OpenFileEntry::END,a1,d1.w]
    cmp.l [OpenFileEntry::POSITION,a1,d1.w],d7
    bcc Share
    move.l d7,[OpenFileEntry::POSITION,a1,d1.w]
    Share:
    .if SE_ROM
    bsr ShareFileState
    .else
    bsr.w ShareFileState
    .endif
    moveq #0,d0
    Finish:
    bra.w FinishFileCall

    ; With <KeepsOpen> set, or in the Macintosh SE 1 in D2, <SetFileSpace> leaves the extent that has the new end whole
    ; until the file is closed, or in the Macintosh SE written out.
    Shorten:
    bsr.w IsFileHierarchical
    .if SE_ROM
    bne ShortenFlatFile
    .else
    bne.w ShortenFlatFile
    .endif
    move.l d7,d4
    move.l d4,d3
    .if SE_ROM
    moveq #1,d2
    .else
    st [KeepsOpen].w
    .endif
    jsr [SetFileSpace,pc]
    bne Finish
    ForgetRest:
    movem.l d0-d2,-[a6]
    move.w d1,d0
    move.l [OpenFileEntry::SPACE,a1,d1.w],d1
    moveq #-1,d2
    jsr [ForgetRange,pc]
    movem.l [a6]+,d0-d2
    bra SetEnd
    Grow:
    jsr [GrowFile,pc]
    bne Finish
    bra SetEnd
.endproc

;; Copies what an open file has of its length and where it is to the other entries of the same fork, and notes that the
;; file has changed.
;; In: d1 = the open file, a word, a1 = the open files' table
;; Keeps: d0-d7, a0-a7
.proc ShareFileState
    move.l [ShareFileStateVector].w,-[a7]
    rts

    ; D3's low word becomes the first block, D4 the end, D5 the space, D6 the flags and A3 to A5 the extents.
    Routine:
    movem.l d0-d6/a0-a5,-[a7]
    adda.w d1,a1
    move.l [a1]+,d2
    bset #FILE_CHANGED_BIT,[a1]
    move.w [a1],d0
    movem.l [a1]+,d3-d6/a2
    move.w d0,d6
    lea [OpenFileEntry::EXTENTS - OpenFileEntry::BUFFER,a1],a1
    movem.l [a1]+,a3-a5
    bsr.w FindOpenFile
    bne Done
    CopyTo:
    lea [OpenFileEntry::FLAGS,a1,d1.w],a0
    move.w [a0]+,d0
    eor.w d6,d0
    lsl.w #8 - RESOURCE_FORK_BIT,d0
    bcs Next
    move.w d3,[a0]+
    move.l d4,[a0]+
    move.l d5,[a0]+
    lea [OpenFileEntry::EXTENTS + EXTENTS_BYTES - OpenFileEntry::POSITION,a0],a0
    movem.l a3-a5,-[a0]
    Next:
    bsr.w FindNextOpenFile
    beq CopyTo
    Done:
    movem.l [a7]+,d0-d6/a0-a5
    rts
.endproc

;; Makes a flat volume's file shorter, for <SetFileEnd>, into which it goes back: frees the allocation blocks after the
;; new end.
;; In: d1 = the open file, a word, d7 = the new end, a0 = the parameter block, a1 = the open files' table, a2 = the
;;   volume, a6 = the second stack
.proc ShortenFlatFile
    moveq #0,d6
    move.w [OpenFileEntry::FIRST_BLOCK,a1,d1.w],d3
    move.l [MountedVolume::BLOCK_BYTES,a2],d2
    move.l d7,d4
    bne CountBlock
    clr.w [OpenFileEntry::FIRST_BLOCK,a1,d1.w]
    bra FreeRest
    NextBlock:
    move.w d5,d3
    CountBlock:
    add.l d2,d6
    bsr.w GetNextAllocationBlock
    sub.l d2,d4
    bhi NextBlock
    cmp.l [OpenFileEntry::SPACE,a1,d1.w],d6
    bcc.w SetFileEnd::SetEnd
    move.w d5,-[a7]
    moveq #LAST_BLOCK,d5
    bsr.w SetNextAllocationBlock
    move.w [a7]+,d3
    FreeRest:
    bsr.w FreeBlockChain
    move.l d6,[OpenFileEntry::SPACE,a1,d1.w]
    move.l d6,d4
    bra.w SetFileEnd::ForgetRest
.endproc

;; Sets aside more bytes for a file, all that are asked for.
;; In: d1 = the open file, a word, d4 = how many bytes, a1 = the open files' table, a2 = the volume, a6 = the second
;;   stack
;; Out: d0 = 0, or an error, zero = set when there is none, d6 = as <AddExtents> or <GrowFlatFile> has it
;; Keeps: d1-d3, d5, d7, a0, a1, a3-a7
.proc GrowFile
    bsr.w IsFileHierarchical
    bne.w GrowFlatFile
    .if SE_ROM
    moveq #IF_ROOM_FOR_ALL,d0

    ;; The same for a hierarchical volume's file.
    ;; In: d0 = the flags of <AddExtents>, a byte
    WithFlags:
    .endif
    move.l [a7]+,-[a6]
    move.l d3,-[a6]
    .if SE_ROM
    move.w d0,d3
    jsr [AddExtents,pc]
    move.l [a6]+,d3
    move.l [a6]+,-[a7]
    tst.w d0
    rts
    .else
    moveq #0,d3
    bra GrowFileInOne::Grow
    .endif
.endproc

.if SE_ROM = 0
;; Sets aside more bytes for a hierarchical volume's file, in one piece.
;; In: d1 = the open file, a word, d4 = how many bytes, a1 = the open files' table, a2 = the volume, a6 = the second
;;   stack
;; Out: d0 = 0, or an error, zero = set when there is none, d6 = as <AddExtents> has it
;; Keeps: d1-d3, d5, d7, a0-a7
.proc GrowFileInOne
    move.l [a7]+,-[a6]
    move.l d3,-[a6]
    st d3
    Grow:
    jsr [AddExtents,pc]
    move.l [a6]+,d3
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc
.endif
