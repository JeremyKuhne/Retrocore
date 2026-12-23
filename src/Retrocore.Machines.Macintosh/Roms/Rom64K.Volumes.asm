; retrocore: style=strict
;; Macintosh 64K ROM: mounting, writing out and ejecting volumes ($4039B8-$403EDB)
;;
;; A volume is a disk with a file system. While it is mounted, the File Manager keeps what it knows of it in a volume
;; control block, a <MountedVolume>, in the queue at <VCBQHdr>, with a buffer for one block (<BlockBuffer>) and the map
;; of the allocation blocks. This ROM's file system is the first Macintoshes': it has no directories inside others, but
;; a list of files in the blocks from <MountedVolume::MAP_START> on, and a map with 12 bits for each allocation block.
;; An allocation block's entry in it is 0 when it is free, 1 for a file's last block, and otherwise the number of the
;; file's next block. The numbers start at 2. The map follows the volume's information on the disk.
;;
;; A volume whose disk is ejected stays mounted, without its map and its buffer, and its files stay open. When the disk
;; comes back, <MountVolume> finds that it knows the volume and goes on with the control block that it had.
;;
;; *Inside Macintosh*, Volume II (INSIDEMAC2), has the calls, the control blocks and what is on the disks.

;; The result when there is no next block of a flat volume's directory, or no free entry in it.
;; Also: dirFulErr (INSIDEMAC4)
ERROR_DIRECTORY_FULL = -33

;; The result when there isn't such a volume.
;; Also: nsvErr (INSIDEMAC4)
ERROR_NO_VOLUME = -35

;; The result for a name that can't be one.
;; Also: bdNamErr (INSIDEMAC4)
ERROR_BAD_NAME = -37

;; The result when the table of open files is full.
;; Also: tmfoErr (INSIDEMAC4)
ERROR_TOO_MANY_FILES = -42

;; The result when the disk is protected from writing.
;; Also: wPrErr (INSIDEMAC4)
ERROR_LOCKED_DISK = -44

;; The result when a program has locked the volume.
;; Also: vLckdErr (INSIDEMAC4)
ERROR_LOCKED_VOLUME = -46

;; The result for a reference number that nothing has.
;; Also: rfNumErr (INSIDEMAC4)
ERROR_BAD_REFERENCE = -51

;; The result when the drive's volume is mounted already.
;; Also: volOnLinErr (INSIDEMAC4)
ERROR_VOLUME_ONLINE = -55

;; The result when there isn't such a drive.
;; Also: nsDrvErr (INSIDEMAC4)
ERROR_NO_SUCH_DRIVE = -56

;; The result for a disk without a file system that the ROM knows.
;; Also: noMacDskErr (INSIDEMAC4)
ERROR_NOT_MACINTOSH = -57

;; The result when a volume's information makes no sense.
;; Also: badMDBErr (INSIDEMAC4)
ERROR_BAD_INFORMATION = -60

;; The disk driver's status code that tells about a drive.
;; Also: drvStsCode (INSIDEMAC3)
STATUS_DRIVE = 8

;; In the parameter block of <STATUS_DRIVE>'s call, a byte whose top bit is set for a disk that is protected from
;; writing.
;; Also: dsWriteProt (INSIDEMAC3)
DRIVE_LOCKED = IoParam::CONTROL_PARAMETERS + 2

;; What the File Manager keeps in front of a block in memory, as offsets from the block: the last bytes of the
;; <BLOCK_BUFFER_HEAD>.
.enum BlockBuffer
    ;; The block's tags, as they are on the disk from <BufTgFNum> on: two longs.
    TAGS = -10
    ;; The other long of the tags.
    MORE_TAGS = -6
    ;; Which of the disk's blocks this is, or 0 for none, a word. <BLOCK_CHANGED_BIT> of its first byte is set when it
    ;; has to be written.
    BLOCK = -2
.endenum

;; Of <BlockBuffer::BLOCK>'s first byte, set when the block has changed since it was read or written.
BLOCK_CHANGED_BIT = 7

;; The bytes in front of a block in memory, of a <BlockBuffer>.
BLOCK_BUFFER_HEAD = 10

;; The bytes of a <BlockBuffer> with its block.
BLOCK_BUFFER_BYTES = BLOCK_BUFFER_HEAD + DISK_BLOCK_BYTES

;; The most characters of a volume's name.
VOLUME_NAME_LENGTH = 27

;; The first allocation block's number.
FIRST_ALLOCATION_BLOCK = 2

;; In a volume's map, a file's last allocation block.
LAST_BLOCK = 1

;; Where in the first block with the map it starts, after the volume's information.
MAP_PLACE = 64

;; What <CheckFlatFiles> sets in <MountedVolume::ATTRIBUTES> when it had to put <MountedVolume::NEXT_NUMBER> right.
NEXT_NUMBER_FIXED_BIT = 0

;; What <CheckFlatFiles> sets in <MountedVolume::ATTRIBUTES> when it had to put the count of files right.
COUNTS_FIXED_BIT = 1

;; What <CheckFlatFork> sets in <MountedVolume::ATTRIBUTES> when the bytes that a fork has set aside weren't those of
;; its blocks.
BLOCKS_FIXED_BIT = 2

;; Mounts the volume in a drive: the MountVol trap. What the volume's information, its map and its list of files have
;; that doesn't fit together is put right, in part. Goes on into <ReadVolumeMap>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc MountVolume
    bsr.w StartWaitingFileCall
    st [NewVolume].w
    moveq #ERROR_PARAMETERS,d0
    move.w [IoParam::VOLUME,a0],d2
    ble Fail
    move.w d2,d0
    bsr.w FindVolumeInDrive
    bne DriveFree
    moveq #ERROR_VOLUME_ONLINE,d0
    Fail:
    bra FinishFileCall
    DriveFree:
    bsr.w FindDrive
    bne Fail

    ; Makes the volume control block.
    movea.l a0,a2
    moveq #FLAT_VOLUME_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne Fail
    exg a0,a2
    move.w d2,[MountedVolume::DRIVE,a2]
    move.w d1,[MountedVolume::DRIVER,a2]

    ; Its number is the first below 0 that no volume has.
    NextNumber:
    subq.w #1,d0
    movem.l d0/a2,-[a7]
    bsr.w FindVolume
    movem.l [a7]+,d0/a2
    beq NextNumber
    move.w d0,[MountedVolume::NUMBER,a2]

    ; Makes its buffer, and reads the volume's information.
    move.l #BLOCK_BUFFER_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne Undo
    adda.w #BLOCK_BUFFER_HEAD,a0
    move.l a0,[MountedVolume::CACHE,a2]
    move.w [InformationBlock].w,d3
    bsr.w ReadVolumeBlock
    bne DropBuffer
    moveq #ERROR_NOT_MACINTOSH,d0
    cmpi.w #FLAT_VOLUME,[a5]
    bne DropBuffer
    moveq #ERROR_BAD_INFORMATION,d0
    move.l [VolumeInformation::BLOCK_BYTES,a5],d1
    beq DropBuffer
    andi.w #DISK_BLOCK_BYTES - 1,d1
    bne DropBuffer
    moveq #FLAT_INFORMATION_BYTES / 2 - 1,d0
    movea.l a5,a1
    lea [MountedVolume::KIND,a2],a0
    CopyInformation:
    move.w [a1]+,[a0]+
    dbf d0,CopyInformation

    ; Is it a volume that was mounted already, and whose disk was ejected? Such a one has the same information, and no
    ; drive.
    move.l [VCBQHdr + Queue::HEAD].w,d0
    CompareVolume:
    beq ReadVolumeMap
    movea.l d0,a0
    move.b [MountedVolume::ATTRIBUTES + 1,a0],[MountedVolume::ATTRIBUTES + 1,a2]
    lea [MountedVolume::KIND,a0],a1
    lea [MountedVolume::KIND,a2],a3
    moveq #FLAT_INFORMATION_BYTES / 4 - 1,d0
    CompareLong:
    cmpm.l [a1]+,[a3]+
    bne NextVolume
    dbf d0,CompareLong
    tst.w [a1] ; <MountedVolume::DRIVE>
    bne NextVolume

    ; It is: the volume control block that it had gets the drive and the buffer, and the new one goes.
    clr.b [NewVolume].w
    move.l [a3]+,[a1]+
    move.l [MountedVolume::CACHE,a2],[MountedVolume::CACHE,a0]
    exg a0,a2
    Trap DisposPtr
    bra ReadVolumeMap
    NextVolume:
    move.l [a0],d0
    bra CompareVolume

    ; Gives back what was made, after an error.
    DropMap:
    bsr DisposeMap
    DropBuffer:
    bsr DisposeBuffer
    Undo:
    tst.b [NewVolume].w
    beq ToFail
    bsr DisposeVolume
    ToFail:
    bra.w Fail
.endproc

;; Gives the memory of a volume's map back.
;; In: a2 = the volume
;; Out: a0 = changed, d0 = its low word kept, and its high word 0
;; Keeps: d1-d7, a1-a7
.proc DisposeMap
    move.w d0,-[a7]
    movea.l [MountedVolume::BLOCK_MAP,a2],a0
    Trap DisposPtr
    bra DisposeVolume::Done
.endproc

;; Gives the memory of a volume's buffer back.
;; In: a2 = the volume
;; Out: a0 = changed, d0 = its low word kept, and its high word 0
;; Keeps: d1-d7, a1-a7
.proc DisposeBuffer
    move.w d0,-[a7]
    movea.l [MountedVolume::CACHE,a2],a0
    subq.w #8,a0 ; <BLOCK_BUFFER_HEAD> in all
    subq.w #2,a0
    Trap DisposPtr
    bra DisposeVolume::Done
.endproc

;; Gives the memory of a volume control block back.
;; In: a2 = the volume
;; Out: a0 = changed, d0 = its low word kept, and its high word 0
;; Keeps: d1-d7, a1-a7
.proc DisposeVolume
    move.w d0,-[a7]
    movea.l a2,a0
    Trap DisposPtr
    Done:
    move.w [a7]+,d0
    rts
.endproc

;; Reads the map of a volume that is being mounted, for <MountVolume>. Goes on into <CountFlatFree>.
;; In: a2 = the volume, a5 = the block with its information, d3 = that block's number, a word
.proc ReadVolumeMap
    ; The map has 3 bytes for 2 blocks.
    moveq #3,d2
    mulu [MountedVolume::BLOCKS,a2],d2
    addq.l #1,d2
    lsr.l #1,d2
    move.w d2,[MountedVolume::BLOCK_MAP_BYTES,a2]
    moveq #MAP_PLACE,d7
    move.l d2,d0
    Trap NewPtr, IN_SYSTEM
    bne MountVolume::DropBuffer
    move.l a0,[MountedVolume::BLOCK_MAP,a2] ; the memory for it is an even number of bytes
    CopyWord:
    move.w [0,a5,d7.w],[a0]+
    addq.w #2,d7
    subq.w #2,d2
    ble CountFlatFree
    cmpi.w #DISK_BLOCK_BYTES,d7
    bcs CopyWord
    addq.w #1,d3
    bsr.w ReadVolumeBlock
    bne MountVolume::DropMap
    moveq #0,d7
    bra CopyWord
.endproc

;; Counts the free allocation blocks in the map of a volume that is being mounted, for <MountVolume>: when there aren't
;; as many as <MountedVolume::FREE_BLOCKS> has, that is an error. Goes on into <CheckFlatFiles>.
;; In: a2 = the volume
.proc CountFlatFree
    moveq #FIRST_ALLOCATION_BLOCK,d3
    moveq #0,d1
    Next:
    bsr.w GetNextAllocationBlock
    bne Used
    addq.w #1,d1
    Used:
    cmp.w [MountedVolume::BLOCKS,a2],d3
    bhi Counted
    addq.w #1,d3
    bra Next
    Counted:
    moveq #ERROR_BAD_INFORMATION,d0
    cmp.w [MountedVolume::FREE_BLOCKS,a2],d1
    bne.w MountVolume::DropMap
.endproc

;; Checks the files in the directory of a volume that is being mounted, for <MountVolume>. D1 becomes how many there
;; are, D2 the highest number, and D7 the bits for what was wrong. Then the volume is mounted, and the call ends.
;; In: a2 = the volume
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc CheckFlatFiles
    moveq #0,d1
    moveq #0,d2
    moveq #0,d7
    bsr.w FirstListBlock
    bne.w MountVolume::DropMap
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
    bsr.w CheckFlatFork
    lea [FlatEntry::RESOURCE_FIRST_BLOCK,a5,d0.w],a3
    bsr CheckFlatFork
    bsr.w NextFlatEntry
    bcs CheckFile
    BlockDone:
    bsr.w NextListBlock
    beq CheckBlock
    cmpi.w #ERROR_DIRECTORY_FULL,d0
    bne.w MountVolume::DropMap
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
    sne [MountedVolume::FLAGS,a2] ; to be written with <Traps::FlushVol>

    ; Is the disk protected from writing? The driver tells, whose number the reading has put in <DiskParameters>.
    lea [DiskParameters].w,a0
    move.w #STATUS_DRIVE,[IoParam::CONTROL_CODE,a0]
    Trap Status
    tst.b [DRIVE_LOCKED,a0]
    bpl SetAttributes
    bset #LOCKED_DISK_BIT,d7
    SetAttributes:
    move.b d7,[MountedVolume::ATTRIBUTES + 1,a2]
    movea.l [FSQHdr + Queue::HEAD].w,a0
    move.w [MountedVolume::NUMBER,a2],[IoParam::VOLUME,a0]

    ; A new volume goes in the queue. The first of all is the default one.
    tst.b [NewVolume].w
    beq Good
    movea.l a2,a0
    lea [VCBQHdr].w,a1
    tst.l [Queue::HEAD,a1]
    bne Add
    move.l a2,[DefVCBPtr].w
    Add:
    jsr [Enqueue,pc]
    Good:
    moveq #0,d0
    bra.w MountVolume::Fail
.endproc

;; Compares the bytes set aside for a file's fork in a volume's directory with its allocation blocks in the map, and
;; puts it right.
;; In: a2 = the volume, a3 = the fork in the directory, from its first block on, a5 = the directory's block, d7 = the
;;   bits for what was wrong
;; Out: d7 = with <BLOCKS_FIXED_BIT> set when it was put right, a3 = changed
;; Keeps: d0-d6, a0-a2, a4-a7
.proc CheckFlatFork
    movem.l d2-d6,-[a7]
    moveq #0,d6
    move.l [MountedVolume::BLOCK_BYTES,a2],d2
    move.w [a3],d3
    beq Compare
    NextBlock:
    bsr.w GetNextAllocationBlock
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
    beq Return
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
    bset #BLOCK_CHANGED_BIT,[BlockBuffer::BLOCK,a5]
    bset #BLOCKS_FIXED_BIT,d7
    Return:
    movem.l [a7]+,d2-d6
    rts
.endproc

;; Looks for an entry in a queue by a word that it has.
;; In: d0 = the word, d1 = where in an entry it is, a word, a0 = the queue
;; Out: d0 = 0, or -1 when there is no such entry, zero = set when it was found, a0 = the entry
;; Keeps: d1-d7, a1-a7
.proc FindInQueue
    move.l d2,-[a7]
    move.l [Queue::HEAD,a0],d2
    Next:
    beq NotFound
    movea.l d2,a0
    cmp.w [0,a0,d1.w],d0
    beq Found
    move.l [a0],d2
    bra Next
    Found:
    moveq #0,d0
    Done:
    move.l [a7]+,d2
    tst.w d0
    rts
    NotFound:
    moveq #ERROR_NOT_IN_QUEUE,d0
    bra Done
.endproc

;; Looks for a drive by its number.
;; In: d2 = the number, a word
;; Out: d0 = 0, or <ERROR_NO_SUCH_DRIVE>, or <ERROR_EXTERNAL> for one of another file system, zero = set for 0, d1 = the
;;   reference number of its driver when there is such a drive
;; Keeps: d2-d7, a0-a7
.proc FindDrive
    move.l a0,-[a7]
    move.w d2,d0
    lea [DrvQHdr].w,a0
    moveq #Drive::NUMBER,d1
    bsr FindInQueue
    bne NotFound
    move.w [Drive::DRIVER,a0],d1
    move.w [Drive::FILE_SYSTEM,a0],d0
    beq Done
    moveq #ERROR_EXTERNAL,d0
    Done:
    movea.l [a7]+,a0
    rts
    NotFound:
    moveq #ERROR_NO_SUCH_DRIVE,d0
    bra Done
.endproc

;; Ejects a volume's disk, after writing out what has changed: the Eject trap. The volume stays mounted, without its map
;; and its buffer, and with the drive's number in <MountedVolume::DRIVER>. Without such a volume, the number can be that
;; of a drive.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc EjectVolume
    Trap FlushVol
    bsr.w StartFileCall
    bsr.w FindCallVolume
    beq HasVolume
    move.w [IoParam::VOLUME,a0],d2
    bsr FindDrive
    beq CallDriver
    Finish:
    bra.w FinishFileCall
    HasVolume:
    bsr.w CheckOwnVolume
    bne Finish
    lea [MountedVolume::DRIVE,a2],a1
    move.w [a1],d2 ; without a drive it is done
    beq Finish
    clr.w [a1]+
    move.w [a1],d1 ; <MountedVolume::DRIVER>
    move.w d2,[a1]+
    addq.w #4,a1 ; to <MountedVolume::BLOCK_MAP>
    bsr.w DisposeMap
    clr.l [a1]+
    bsr.w DisposeBuffer
    clr.l [a1]

    ; Calls the driver, which ends the call later.
    CallDriver:
    lea [DiskParameters].w,a0
    lea [IoParam::VOLUME,a0],a1
    move.w d2,[a1]+
    move.w d1,[a1]+
    move.w #CONTROL_EJECT,[a1]
    lea [FinishFileCall,pc],a1
    move.l a1,[IoParam::COMPLETION,a0]
    Trap Control, 1 << ASYNCHRONOUS_BIT
    rts
.endproc

;; Unmounts a volume and closes its files: the UnmountVol trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc UnmountVolume
    bsr.w StartWaitingFileCall
    clr.b [KeepsOpen].w
    bra FlushVolume::Flush
.endproc

;; Writes out what of a volume and its files has changed: the FlushVol trap. <UnmountVolume> is the same, but closes
;; them.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc FlushVolume
    bsr.w StartFileCall
    st [KeepsOpen].w
    Flush:
    bsr.w FindCallVolume
    bne Fail
    bsr.w CheckOwnVolume
    bne Fail
    bsr.w FirstFileEntry
    CheckFile:
    tst.l [OpenFileEntry::FILE,a1,d1.w]
    beq NextFile
    cmpa.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    bne NextFile
    bsr.w FlushOpenFile
    Fail:
    bne Finish
    NextFile:
    bsr.w NextFileEntry
    bcs CheckFile

    ; The volume's buffer, when the disk is in a drive.
    tst.w [MountedVolume::DRIVE,a2]
    beq Written
    movea.l [MountedVolume::CACHE,a2],a5
    move.w [BlockBuffer::BLOCK,a5],d3
    bclr #BLOCK_CHANGED_BIT + 8,d3
    beq BufferDone
    bsr.w WriteVolumeBlock
    bne Finish

    ; The volume's information, and the map after it.
    BufferDone:
    tst.w [MountedVolume::FLAGS,a2]
    bpl Written
    move.w [InformationBlock].w,d3
    clr.l [BlockBuffer::TAGS,a5]
    clr.l [BlockBuffer::MORE_TAGS,a5]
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
    bsr.w WriteVolumeBlock
    bne Finish
    addq.w #1,d3
    clr.l d7
    bra CopyWord
    Finish:
    bra.w FinishFileCall

    ; This is meant to clear the rest of the map's last block, but its test is the wrong way round. So the rest stays as
    ; it was, and a map that ends with its block has all but that block cleared, 32 KB before and after its start.
    ClearRest:
    cmpi.w #DISK_BLOCK_BYTES,d7
    bcs WriteLast
    clr.w [0,a5,d7.w]
    addq.w #2,d7
    bra ClearRest
    WriteLast:
    bsr.w WriteVolumeBlock
    bne Finish

    ; Unmounts it, unless only what has changed was to be written.
    Written:
    clr.b [MountedVolume::FLAGS,a2]
    tst.b [KeepsOpen].w
    bne Good
    tst.w [MountedVolume::DRIVE,a2]
    beq Remove
    bsr.w DisposeMap
    bsr.w DisposeBuffer
    Remove:
    movea.l a2,a0
    lea [VCBQHdr].w,a1
    jsr [Dequeue,pc]
    cmpa.l [DefVCBPtr].w,a2
    bne Dispose
    clr.l [DefVCBPtr].w
    Dispose:
    Trap DisposPtr
    Good:
    moveq #0,d0
    bra Finish
.endproc

;; Is a volume one of the ROM's own file systems?
;; In: a2 = the volume
;; Out: d0 = 0, or <ERROR_EXTERNAL>, a word, zero = set when it is
;; Keeps: d1-d7, a0-a7
.proc CheckOwnVolume
    move.w [MountedVolume::FILE_SYSTEM,a2],d0
    beq Done
    moveq #ERROR_EXTERNAL,d0
    Done:
    rts
.endproc

;; Finds a volume by its reference number.
;; In: d0 = the number, a word
;; Out: d0 = 0, or <ERROR_NO_VOLUME>, zero = set when there is one, a2 = the volume
;; Keeps: d1-d7, a0, a1, a3-a7
.proc FindVolume
    movem.l d1/a0,-[a7]
    moveq #MountedVolume::NUMBER,d1
    bra FindVolumeInDrive::Find
.endproc

;; Finds the volume whose disk is in a drive.
;; In: d0 = the drive's number, a word
;; Out: d0 = 0, or <ERROR_NO_VOLUME>, zero = set when there is one, a2 = the volume
;; Keeps: d1-d7, a0, a1, a3-a7
.proc FindVolumeInDrive
    movem.l d1/a0,-[a7]
    moveq #MountedVolume::DRIVE,d1
    Find:
    lea [VCBQHdr].w,a0
    bsr.w FindInQueue
    bne NotFound
    movea.l a0,a2
    Return:
    movem.l [a7]+,d1/a0
    rts
    NotFound:
    moveq #ERROR_NO_VOLUME,d0
    bra Return
.endproc

;; Finds the volume that a call names or gives the number of. <CallVolume> has it too.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, a2 = the volume. When the call has a name, the others are as
;;   <FindNamedVolume> has them
.proc FindCallVolume
    tst.l [IoParam::NAME,a0]
    bne FindNamedVolume

    ;; The same for a call without a name.
    ByNumber:
    move.w [IoParam::VOLUME,a0],d0
    beq Default
    bmi ByReference
    bsr FindVolumeInDrive
    Found:
    bne Return
    move.l a2,[CallVolume].w
    tst.w d0
    Return:
    rts
    ByReference:
    bsr FindVolume
    bra Found
    Default:
    move.l [DefVCBPtr].w,d0
    beq NoDefault
    movea.l d0,a2
    moveq #0,d0
    bra Found
    NoDefault:
    moveq #ERROR_PARAMETERS,d0
    rts
.endproc

;; Splits a call's name into a volume's, which ends with the last colon, and a file's, and finds the volume: without a
;; colon the one that the call has the number of.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, a2 = the volume, a4 = the characters after the colon, or
;;   all, d2 = how many those are, d3 = how many the volume's name has, or 0 without a colon
;; Keeps: d1, d4-d7, a0, a1, a3, a5-a7
.proc FindNamedVolume
    move.l [IoParam::NAME,a0],d2

    ;; The same for another name.
    ;; In: d2 = the name, a0 = the parameter block, zero = set when D2 is 0
    OfName:
    movem.l d4-d6/a0-a1/a3/a6,-[a7]
    beq BadName
    movea.l d2,a4
    moveq #0,d2
    move.b [a4]+,d2
    move.l d2,d3
    beq BadName

    ; Looks for a colon, from the end on.
    NextCharacter:
    move.b [-1,a4,d3.w],d4
    cmpi.b #':',d4
    beq Colon
    subq.w #1,d3
    bne NextCharacter
    bsr FindCallVolume::ByNumber
    Return:
    movem.l [a7]+,d4-d6/a0-a1/a3/a6
    tst.w d0
    rts
    BadName:
    moveq #ERROR_BAD_NAME,d0
    bra Return
    Colon:
    sub.l d3,d2
    movea.l a4,a1
    adda.l d3,a4
    subq.w #1,d3

    ; The volumes with a name as long as that, without regard to capitals.
    move.l [VCBQHdr + Queue::HEAD].w,d0
    Compare:
    beq NoVolume
    movea.l d0,a2
    lea [MountedVolume::NAME,a2],a0
    moveq #0,d0
    move.b [a0]+,d0
    swap d0
    move.w d3,d0
    Trap CmpString
    bne Next
    move.l a2,[CallVolume].w
    bra Return
    Next:
    move.l [a2],d0
    bne Compare
    NoVolume:
    moveq #ERROR_NO_VOLUME,d0
    bra Return
.endproc

;; Makes a volume the default one: the SetVol trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetVolume
    bsr.w StartFileCall
    bsr.w FindCallVolume
    bne Finish
    move.l a2,[DefVCBPtr].w
    Finish:
    bra.w FinishFileCall
.endproc

;; Tells the default volume's name and number: the GetVol trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or <ERROR_NO_VOLUME>, which <IoParam::RESULT> has too
.proc GetVolume
    bsr.w StartFileCall
    move.l [DefVCBPtr].w,d1
    beq NoVolume
    movea.l d1,a2
    bsr CopyVolumeName
    Finish:
    bra.w FinishFileCall
    NoVolume:
    moveq #ERROR_NO_VOLUME,d0
    bra Finish
.endproc

;; Gives a call a volume's number and its name, if it wants that.
;; In: a0 = the parameter block, a2 = the volume
;; Out: d0 = 0, zero = set, a1, a2 = changed
;; Keeps: d1-d7, a0, a3-a7
.proc CopyVolumeName
    move.w [MountedVolume::NUMBER,a2],[IoParam::VOLUME,a0]
    lea [MountedVolume::NAME,a2],a2
    move.l [IoParam::NAME,a0],d0
    beq Done
    movea.l d0,a1
    move.b [a2],d0
    Next:
    move.b [a2]+,[a1]+
    subq.b #1,d0
    bcc Next
    Done:
    moveq #0,d0
    rts
.endproc

;; Tells about a volume: the GetVolInfo trap.
;; In: a0 = the parameter block. <IoParam::VOLUME_INDEX> above 0 is for the volume in that place in the queue, 0 to go
;;   by the number in <IoParam::VOLUME>, and below 0 by the name too, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too. The parameter block gets the name, and from
;;   <VolumeParam::CREATED> to <VolumeParam::FREE_BLOCKS> what <MountedVolume> has there
.proc GetVolumeInformation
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
    beq GetVolume::NoVolume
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
    bsr CopyVolumeName
    Finish:
    bra.w FinishFileCall
.endproc

;; Can a volume be written?
;; In: a2 = the volume
;; Out: d0 = 0, or <ERROR_LOCKED_VOLUME> or <ERROR_LOCKED_DISK>, zero = set when it can
;; Keeps: d1-d7, a0-a7
.proc CheckVolumeWritable
    moveq #ERROR_LOCKED_VOLUME,d0
    tst.w [MountedVolume::ATTRIBUTES,a2]
    bmi Done
    moveq #ERROR_LOCKED_DISK,d0
    tst.b [MountedVolume::ATTRIBUTES + 1,a2]
    bmi Done
    moveq #0,d0
    Done:
    rts
.endproc
