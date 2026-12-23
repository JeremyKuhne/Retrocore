; retrocore: style=strict
;; Macintosh 64K ROM: reading and writing files ($40444A-$404965)
;;
;; The calls about open files. A read or a write starts at a byte of the file and may end in the middle of a block. The
;; part blocks at its two ends go through the file's buffer, a <BlockBuffer>, which is the volume's unless the program
;; gave the file one of its own. The whole blocks between go straight between the disk and the program's memory
;; (<ReadBlocks>, <WriteBlocks>).
;;
;; *Inside Macintosh*, Volume II (INSIDEMAC2), has the calls.

;; The result when a volume has no free allocation blocks left.
;; Also: dskFulErr (INSIDEMAC4)
ERROR_DISK_FULL = -34

;; The result when the disk's driver had an error, or when what was read isn't what is in memory.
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
    bne.w SetMark

    ; D2 becomes how much there is from the start to the file's end, and D7 how much of the read that allows.
    neg.l d2
    bmi.w AtEnd
    cmp.l d2,d7
    ble Limited
    move.l d2,d7
    Limited:
    tst.l d7
    beq Good
    move.w [IoParam::POSITION_MODE,a0],d2
    lsr.w #8,d2
    bcs.w ToCharacter
    move.w d5,d2
    andi.w #DISK_BLOCK_BYTES - 1,d2
    beq WholeBlocks
    PartBlock:
    bsr.w ReadFileBlock
    bne CheckEnd
    btst #COMPARE_BIT,[IoParam::POSITION_MODE + 1,a0]
    sne d0
    bsr.w CopyPart
    bne CheckEnd
    WholeBlocks:
    move.l d7,d4
    beq Good
    cmpi.l #DISK_BLOCK_BYTES,d4
    bcs PartBlock
    andi.w #-DISK_BLOCK_BYTES,d4
    bsr.w FindBlocks

    ; When the file's buffer has one of these blocks and it has changed, it has to be written first.
    move.w d3,d4
    bsr.w CheckFileBuffer
    bpl Read
    cmp.w d4,d3
    bcs Read
    cmp.w d0,d3
    bcc Read
    move.l d6,[FileKept].w
    bsr.w WriteBlock
    bne CheckEnd
    move.l [FileKept].w,d6
    Read:
    move.w d4,d3
    movea.l [IoParam::BUFFER,a0],a5
    adda.l [IoParam::ACTUAL,a0],a5
    bsr.w ReadBlocks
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
    bsr.w ReadFileBlock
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

;; Tells where an open file's buffer is: its own, or the volume's.
;; In: d1 = the open file, a word, a1 = the open files' table, a2 = the volume
;; Out: a5 = the buffer
;; Keeps: d0-d7, a0-a4, a6, a7
.proc GetFileBuffer
    move.l [OpenFileEntry::BUFFER,a1,d1.w],-[a7]
    bne Got
    move.l [MountedVolume::CACHE,a2],[a7]
    Got:
    movea.l [a7]+,a5
    rts
.endproc

;; Gets the block of a file with its mark in the file's buffer.
;; In: d1 = the open file, a word, d5 = the mark, a0 = the parameter block, a1 = the open files' table, a2 = the volume
;; Out: d0 = 0, or <ERROR_IO>, zero = set when there is no error, a5 = the buffer, d3 = the block's number, a word, or 0
;;   when reading it failed, d6 = <DISK_BLOCK_BYTES>
;; Keeps: d1, d2, d5, d7, a0-a4
.proc ReadFileBlock
    moveq #1,d4 ; a byte of it will do
    bsr.w FindBlocks
    bsr GetFileBuffer
    bra ReadVolumeBlock::Read
.endproc

;; Gets one of the disk's blocks in the volume's buffer. What was there is written first if it has changed. Returns to
;; the caller's caller when the disk starts to work, and to the caller when it is done.
;; In: d3 = the block's number, a word, a2 = the volume
;; Out: d0 = 0, or <ERROR_IO>, zero = set when there is no error, a5 = the buffer, d3 = the block's number, a word, or 0
;;   when reading it failed, d6 = <DISK_BLOCK_BYTES>, a6 = the return address
;; Keeps: d1, d2, d4, d5, d7, a0-a4
.proc ReadVolumeBlock
    movea.l [MountedVolume::CACHE,a2],a5

    ;; The same for the buffer at A5.
    Read:
    moveq #DISK_BLOCK_BYTES >> 8,d6
    asl.l #8,d6
    movea.l [a7]+,a6
    bsr.w KeepCallRegisters
    bsr.w GetBufferBlock::OfBuffer
    cmp.w d0,d3
    bne Another
    moveq #0,d0 ; it is there

    ;; Where the disk's driver comes when a call is done, with the result in D0.
    Done:
    bsr RestoreCallRegisters
    CheckError:
    tst.w d0
    beq Return
    moveq #ERROR_IO,d0
    Return:
    jmp [a6]
    Another:
    bclr #BLOCK_CHANGED_BIT,[BlockBuffer::BLOCK,a5]
    beq ReadIt
    move.w d0,d3
    lea [Written,pc],a1
    bsr SetDiskPlace
    movem.l [BlockBuffer::TAGS,a5],d0-d1
    movem.l d0-d1,[BufTgFNum].w
    Trap Write, ASYNCHRONOUS
    rts
    Written:
    bsr RestoreCallRegisters
    bne CheckError
    ReadIt:
    lea [DiskParameters].w,a0
    lea [WasRead,pc],a1
    bsr SetDiskPlace
    Trap Read, ASYNCHRONOUS
    rts
    WasRead:
    bsr RestoreCallRegisters
    beq SetBlock
    moveq #0,d3 ; the buffer has no block now
    SetBlock:
    move.w d3,[BlockBuffer::BLOCK,a5]
    move.l [BufTgFNum].w,[BlockBuffer::TAGS,a5] ; the tags that the driver found with it
    move.l [BufTgFFlg].w,[BlockBuffer::MORE_TAGS,a5]
    bra CheckError
.endproc

;; Reads blocks from the disk straight to memory, or compares them with it by <IoParam::POSITION_MODE>'s <COMPARE_BIT>.
;; Returns as <ReadVolumeBlock> does.
;; In: d3 = the first block, a word, d6 = how many bytes, a0 = the parameter block, a2 = the volume, a5 = the memory
;; Out: d0 = 0, or <ERROR_IO>, zero = set when there is no error, a6 = the return address
;; Keeps: d1-d7, a0-a5
.proc ReadBlocks
    movea.l [a7]+,a6
    move.b [IoParam::POSITION_MODE + 1,a0],d0
    bsr KeepCallRegisters
    lsl.b #1,d0 ; <COMPARE_BIT> to the top
    bpl Read
    bset #COMPARE_BIT,[IoParam::POSITION_MODE + 1,a0]
    Read:
    lea [ReadVolumeBlock::Done,pc],a1
    bsr SetDiskPlace
    Trap Read, ASYNCHRONOUS
    rts
.endproc

;; Takes back what <KeepCallRegisters> kept.
;; Keeps: d0, a7
.proc RestoreCallRegisters
    movem.l [FileRegisters].w,d1-d7/a0-a6
    rts
.endproc

;; Keeps a call's registers while the disk works, and starts to fill in <DiskParameters> for it.
;; In: a2 = the volume, a5 = the memory to read to or write from, d6 = how many bytes
;; Out: a0 = <DiskParameters>
;; Keeps: d0-d7, a1-a7
.proc KeepCallRegisters
    movem.l d1-d7/a0-a6,[FileRegisters].w
    lea [DiskParameters].w,a0
    move.w [MountedVolume::DRIVER,a2],[IoParam::REFERENCE,a0]
    move.l a5,[IoParam::BUFFER,a0]
    move.l d6,[IoParam::COUNT,a0]
    move.w #FROM_START,[IoParam::POSITION_MODE,a0]
    rts
.endproc

;; Fills in the rest of <DiskParameters>.
;; In: a0 = <DiskParameters>, a1 = where the driver is to go when it is done, a2 = the volume, d3 = the disk's block, a
;;   word
;; Out: d6 = its first byte on the disk
;; Keeps: d0-d5, d7, a0-a7
.proc SetDiskPlace
    move.l a1,[IoParam::COMPLETION,a0]
    moveq #0,d6
    move.w d3,d6
    asl.l #1,d6 ; 512 bytes each
    asl.l #8,d6
    move.l d6,[IoParam::POSITION,a0]
    move.w [MountedVolume::DRIVE,a2],[IoParam::VOLUME,a0]
    rts
.endproc

;; Writes the block in the volume's buffer. Returns as <ReadVolumeBlock> does.
;; In: d3 = the block's number, a word, a2 = the volume
;; Out: d0 = 0, or <ERROR_IO>, zero = set when there is no error, a5 = the buffer, d6 = <DISK_BLOCK_BYTES>, a6 = the
;;   return address
;; Keeps: d1-d5, d7, a0-a4
.proc WriteVolumeBlock
    movea.l [MountedVolume::CACHE,a2],a5
.endproc

;; Writes the block in a buffer, as <WriteVolumeBlock>.
;; In: d3 = the block's number, a word, a2 = the volume, a5 = the buffer
;; Out: d0 = 0, or <ERROR_IO>, zero = set when there is no error, d6 = <DISK_BLOCK_BYTES>, a6 = the return address
;; Keeps: d1-d5, d7, a0-a5
.proc WriteBlock
    moveq #DISK_BLOCK_BYTES >> 8,d6
    asl.l #8,d6
    movea.l [a7]+,a6
    bsr KeepCallRegisters
    movem.l [BlockBuffer::TAGS,a5],d0-d1
    movem.l d0-d1,[BufTgFNum].w
    lea [Written,pc],a1
    Write:
    bsr SetDiskPlace
    Trap Write, ASYNCHRONOUS
    rts
    Written:
    bsr RestoreCallRegisters
    move.w d3,[BlockBuffer::BLOCK,a5] ; it is as on the disk now, unless there was an error
    bra.w ReadVolumeBlock::CheckError
.endproc

;; Writes blocks from memory straight to the disk. If the file's buffer has one of them, it has no block after that.
;; Returns as <ReadVolumeBlock> does.
;; In: d1 = the open file, a word, d3 = the first block, a word, d5 = the file's mark, d6 = how many bytes, a1 = the
;;   open files' table, a2 = the volume, a5 = the memory
;; Out: d0 = 0, or <ERROR_IO>, zero = set when there is no error, a6 = the return address
;; Keeps: d1-d7, a0-a5
.proc WriteBlocks
    movea.l [a7]+,a6
    bsr KeepCallRegisters

    ; The tags for the driver: the file, its flags and version, and which of its blocks it is.
    move.l [OpenFileEntry::FILE,a1,d1.w],[BufTgFNum].w
    move.w [OpenFileEntry::FLAGS,a1,d1.w],[BufTgFFlg].w
    move.l d5,d0
    lsr.l #8,d0
    lsr.l #1,d0
    move.w d0,[BufTgFBkNum].w
    bsr.w GetFileBuffer
    bsr.w GetBufferBlock::OfBuffer
    cmp.w d3,d0
    bcs Outside
    lsr.l #8,d6
    lsr.l #1,d6
    add.w d3,d6
    cmp.w d6,d0
    bcc Outside
    clr.w [BlockBuffer::BLOCK,a5]
    Outside:
    lea [ReadVolumeBlock::Done,pc],a1
    bra WriteBlock::Write
.endproc

;; Writes to a file: the Write trap for files.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc WriteFile
    bsr.w StartFileCall
    bsr.w FindCallFileToWrite
    bne.w Finish
    bsr.w FindPosition
    bne Grown

    ; A start after the file's end is allowed here. What is between the end and the start stays as it was on the disk.
    tst.l d2
    bmi Placed
    add.l d2,d5
    Placed:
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
    bsr.w ReadFileBlock
    bne Written
    moveq #1,d0
    bsr CopyPart
    bset #BLOCK_CHANGED_BIT,[BlockBuffer::BLOCK,a5]
    WholeBlocks:
    move.l d7,d4
    beq Good
    cmpi.l #DISK_BLOCK_BYTES,d4
    bcs PartBlock
    andi.w #-DISK_BLOCK_BYTES,d4
    bsr.w FindBlocks
    movea.l [IoParam::BUFFER,a0],a5
    adda.l [IoParam::ACTUAL,a0],a5
    bsr.w WriteBlocks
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
    movem.l a0-a1,-[a7]
    movea.l a3,a0
    movea.l a5,a1
    adda.w d2,a1
    tst.b d0
    bgt Copy
    bmi Compare
    exg a0,a1
    Copy:
    move.l d6,d0
    Trap BlockMove
    Good:
    moveq #0,d0
    Return:
    movem.l [a7]+,a0-a1
    rts
    Compare:
    moveq #ERROR_IO,d0
    CompareByte:
    cmpm.b [a0]+,[a1]+
    bne Return
    subq.w #1,d6
    bne CompareByte
    bra Good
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
    beq Found
    cmpi.w #ERROR_VOLUME_OFFLINE,d0
    bne Finish
    Found:
    bsr FlushOpenFile
    Finish:
    bra.w FinishFileCall
.endproc

;; Tells which of the disk's blocks is in an open file's buffer, and whether it has changed.
;; In: d1 = the open file, a word, a1 = the open files' table, a2 = the volume
;; Out: a5 = the buffer, d3 = the block's number, a word, negative = set when it has changed
;; Keeps: d0-d2, d4-d7, a0-a4, a6, a7
.proc CheckFileBuffer
    bsr.w GetFileBuffer
    move.w [BlockBuffer::BLOCK,a5],d3
    bclr #BLOCK_CHANGED_BIT + 8,d3 ; which leaves the negative flag alone
    rts
.endproc

;; Writes out what an open file has changed: its buffer, and its fork's first block, end and space, and the time,
;; to its entry in the directory, in the volume's buffer. With <KeepsOpen> 0 it closes the file too.
;; In: d1 = the open file, a word, a1 = the open files' table, a2 = the volume
;; Out: d0 = 0, or an error, zero = set when there is none, a4 = the return address
;; Keeps: d1, d2, d4, d5, d7, a0-a2
.proc FlushOpenFile
    movea.l [a7]+,a4
    bclr #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq Written
    bsr CheckFileBuffer
    bpl BufferDone
    bsr.w WriteBlock
    bne Return
    BufferDone:
    move.w [OpenFileEntry::DIRECTORY_BLOCK,a1,d1.w],d3
    bsr.w ReadVolumeBlock
    bne Return
    moveq #0,d0
    move.l [OpenFileEntry::FILE,a1,d1.w],d3
    CompareFile:
    cmp.l [FlatEntry::FILE,a5,d0.w],d3
    beq FileFound
    bsr.w NextFlatEntry
    bcs CompareFile
    moveq #ERROR_NO_FILE,d0
    bra Return
    FileFound:
    lea [FlatEntry::FIRST_BLOCK,a5,d0.w],a3
    bsr CopyForkEnds
    move.l [Time].w,[FlatEntry::CHANGED,a5,d0.w]
    bset #BLOCK_CHANGED_BIT,[BlockBuffer::BLOCK,a5]
    Written:
    tst.b [KeepsOpen].w
    bne Good
    lea [OpenFileEntry::FILE,a1,d1.w],a3
    moveq #OPEN_FILE_BYTES / 2 - 1,d0
    Clear:
    clr.w [a3]+
    dbf d0,Clear
    Good:
    moveq #0,d0
    Return:
    jmp [a4]
.endproc

;; Copies an open file's first allocation block, its end and its space to where they are in its entry in the directory
;; or in a parameter block: the resource fork's after the data fork's.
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

;; Finds the open file that a call is for. Goes on into <CheckFileReference>.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, <ERROR_VOLUME_OFFLINE> for a file of an ejected volume, a word, zero = set when there is
;;   none, d1 = the open file, a word, a1 = the open files' table, a2 = its volume
;; Keeps: d3-d7, a0, a3-a7
.proc FindCallFile
    movea.l [FCBSPtr].w,a1
    clr.l d1
    move.w [IoParam::REFERENCE,a0],d1
    move.l d1,d2
.endproc

;; Is a reference number that of an open file, on a volume whose disk is in a drive?
;; In: d1 = the number, a word, d2 = the same, a long, a1 = the open files' table
;; Out: d0 = 0, or <ERROR_BAD_REFERENCE>, <ERROR_FILE_NOT_OPEN> or what <CheckOnline> gives, a word, zero = set when it
;;   is, a2 = the file's volume, unless the number is wrong
;; Keeps: d1, d3-d7, a0, a1, a3-a7
.proc CheckFileReference
    moveq #ERROR_BAD_REFERENCE,d0
    divu #OPEN_FILE_BYTES,d2
    swap d2
    subq.w #FIRST_FILE_ENTRY,d2
    bne Done
    cmp.w [a1],d1
    bcc Done
    moveq #ERROR_FILE_NOT_OPEN,d0
    move.l [OpenFileEntry::FILE,a1,d1.w],d2
    beq Done
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    bsr.w CheckOnline
    Done:
    tst.w d0
    rts
.endproc

;; Finds the open file that a call is for, and checks that it can be written.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, d1 = the open file, a word, a1 = the open files' table,
;;   a2 = its volume
;; Keeps: d3-d7, a0, a3-a7
.proc FindCallFileToWrite
    bsr FindCallFile
    bne Done
    moveq #ERROR_ONLY_READING,d0
    btst #WRITABLE_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq Done
    bsr.w CheckVolumeWritable
    Done:
    tst.w d0
    rts
.endproc

;; Sets aside more bytes for a file: the Allocate trap. On a volume without any free block it does harm: <GrowFile> then
;; takes block 0 for a free one, so that the file's last block counts as free, an entry is written 32 KB after the
;; map's start, the file has a block more, and the volume 65,535 free ones.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too: <ERROR_DISK_FULL> when there was less room, and then the
;;   file has got what there was. <IoParam::ACTUAL> has the bytes that were set aside
.proc AllocateFile
    bsr.w StartFileCall
    bsr FindCallFileToWrite
    bne Finish
    move.l [IoParam::COUNT,a0],d4
    moveq #0,d0
    bsr.w GrowFile::AtLeast ; even with no room
    bne Finish
    move.l d6,[IoParam::ACTUAL,a0]
    bsr.w ShareFileState
    moveq #ERROR_DISK_FULL,d0
    cmp.l [IoParam::COUNT,a0],d6
    bcs Finish
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Makes a file longer or shorter, to <IoParam::MISCELLANEOUS>: the SetEOF trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetFileEnd
    bsr.w StartFileCall
    bsr FindCallFileToWrite
    bne Finish
    move.l [IoParam::MISCELLANEOUS,a0],d7
    move.l d7,d4
    sub.l [OpenFileEntry::SPACE,a1,d1.w],d4
    bcs ShortenFile
    bhi LengthenFile
    Good:
    moveq #0,d0
    move.l d7,[OpenFileEntry::END,a1,d1.w]
    cmp.l [OpenFileEntry::POSITION,a1,d1.w],d7
    bcc Share
    move.l d7,[OpenFileEntry::POSITION,a1,d1.w]
    Share:
    bsr ShareFileState
    Finish:
    bra.w FinishFileCall
.endproc

;; Makes a file shorter, for <SetFileEnd>, into which it goes back: frees the allocation blocks after the new end.
;; In: d1 = the open file, a word, d7 = the new end, a0 = the parameter block, a1 = the open files' table, a2 = the
;;   volume
.proc ShortenFile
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
    bcc SetFileEnd::Good
    move.w d5,-[a7]
    moveq #LAST_BLOCK,d5
    bsr.w SetNextAllocationBlock
    move.w [a7]+,d3
    FreeRest:
    bsr.w FreeBlockChain
    move.l d6,[OpenFileEntry::SPACE,a1,d1.w]
    bra SetFileEnd::Good
.endproc

;; Sets aside more bytes for a file, for <SetFileEnd>, into which it goes back.
;; In: d1 = the open file, a word, d4 = how many bytes, d7 = the new end, a0 = the parameter block, a1 = the open files'
;;   table, a2 = the volume
.proc LengthenFile
    bsr.w GrowFile
    bne SetFileEnd::Finish
    bra SetFileEnd::Good
.endproc

;; Marks an open file as changed, and gives its first block, end and space to the other entries of the same fork.
;; In: d1 = the open file, a word, a1 = the open files' table
;; Keeps: d0-d7, a0-a7
.proc ShareFileState
    movem.l d0-d6/a0-a2,-[a7]
    adda.w d1,a1
    move.l [a1]+,d2
    bset #FILE_CHANGED_BIT,[a1]
    move.w [a1],d0
    movem.l [a1]+,d3-d6/a2
    move.w d0,d6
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
    Next:
    bsr.w FindNextOpenFile
    beq CopyTo
    Done:
    movem.l [a7]+,d0-d6/a0-a2
    rts
.endproc
