; retrocore: style=strict
;; Macintosh Plus and SE ROMs: mounting, writing out and ejecting volumes ($402C50-$4035FB and $404698-$405081)
;;
;; A volume is a disk with a file system. While it is mounted, the File Manager keeps what it knows of it in a volume
;; control block, a <MountedVolume>, in the queue at <VCBQHdr>. The ROM's own file systems are the hierarchical one,
;; which came with it, and the flat one of the first Macintoshes (see <MountFlatVolume>); a hierarchical volume has two
;; files of its own for the catalog and for the extents that the catalog has no space for, which are trees.
;;
;; A volume whose disk is ejected stays mounted: it is offline or ejected, and its files stay open. When the disk comes
;; back, <MountVolume> finds that it knows the volume and goes on with the control block that it had.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has the calls, the control blocks and what is on the disks. In what
;; follows "the second stack" is the File Manager's own at A6, <FileStack>. The routines that may read the disk keep
;; registers and return addresses there, as they can go back to the caller of an asynchronous call in the middle.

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

;; For <GetCacheBlock>, D1's bit not to hold a block's buffer, without a call of <ReleaseCacheBlock>.
CACHE_DONT_HOLD_BIT = 3

;; For <ReleaseCacheBlock>, has a changed block written at once.
CACHE_WRITE = 1

;; For <ReleaseCacheBlock>, has the cache forget the block.
CACHE_FORGET = 2

;; The least bytes of a record in the catalog, of which there can't be more than fit.
CATALOG_RECORD_BYTES = 70

;; The least number that a new file or directory gets, less 1.
LAST_SYSTEM_NUMBER = 15

;; What <CheckCatalog> or <CheckFlatFiles> sets in <MountedVolume::ATTRIBUTES> when it had to put
;; <MountedVolume::NEXT_NUMBER> right.
NEXT_NUMBER_FIXED_BIT = 0

;; What <CheckCatalog> or <CheckFlatFiles> sets in <MountedVolume::ATTRIBUTES> when it had to put a count of files or
;; directories right.
COUNTS_FIXED_BIT = 1

;; What <CheckExtents> sets in <MountedVolume::ATTRIBUTES> when blocks of a file weren't marked as used, and
;; <CheckFlatFork> when the bytes that a fork has set aside weren't those of its blocks.
BLOCKS_FIXED_BIT = 2

;; The length byte of a key of the extents' tree.
EXTENTS_KEY_LENGTH = 7

;; The bytes of a key in the extents' tree.
EXTENTS_KEY_BYTES = 8

;; In <DRIVE_DISK>, a disk that can't be ejected, or more.
DISK_FIXED = 8

;; In <DRIVE_DISK>, a disk that can't be ejected, but whose driver is told all the same, or more.
DISK_FIXED_TELL = $40

;; The disk driver's status code that tells about a drive.
;; Also: drvStsCode (INSIDEMAC3)
STATUS_DRIVE = 8

;; In the parameter block of <STATUS_DRIVE>'s call, a byte whose top bit is set for a disk that is protected from
;; writing.
;; Also: dsWriteProt (INSIDEMAC3)
DRIVE_LOCKED = IoParam::CONTROL_PARAMETERS + 2

;; Divides, and rounds the result up.
;; In: d0 = what to divide, d1 = by what, a word
;; Out: d0 = the result
;; Keeps: d1-d7, a0-a7
.proc DivideUp
    divu d1,d0
    swap d0
    tst.w d0
    beq Even
    clr.w d0
    swap d0
    addq.w #1,d0
    bra Done
    Even:
    swap d0
    Done:
    rts
.endproc

;; How many allocation blocks some bytes take, rounded up to whole clumps.
;; In: d0 = the bytes, d1 = the bytes in a clump, a2 = the volume
;; Out: d0 = the blocks
;; Keeps: d1-d7, a0-a7
.proc GetClumpBlocks
    move.l d1,-[a7]
    move.l d0,-[a7]
    move.l d1,d0
    move.l [MountedVolume::BLOCK_BYTES,a2],d1
    bsr DivideUp
    move.l d0,d1
    move.l [a7]+,d0
    move.l d1,-[a7]
    move.l [MountedVolume::BLOCK_BYTES,a2],d1
    bsr DivideUp
    move.l [a7]+,d1
    bsr DivideUp
    mulu d1,d0
    move.l [a7]+,d1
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

;; Looks for a mounted volume by its reference number.
;; In: d0 = the number, a word
;; Out: d0 = 0, or <ERROR_NO_VOLUME>, zero = set when it is there, a2 = its volume control block
;; Keeps: d1-d7, a0, a1, a3-a7
.proc FindVolume
    movem.l d1/a0,-[a7]
    moveq #MountedVolume::NUMBER,d1
    lea [VCBQHdr].w,a0
    bsr FindInQueue
    bne NotFound
    movea.l a0,a2
    Done:
    movem.l [a7]+,d1/a0
    rts
    NotFound:
    moveq #ERROR_NO_VOLUME,d0
    bra Done
.endproc

;; Looks for a mounted volume by its drive's number: one that is in the drive, or one that was put offline there.
;; In: d0 = the number, a word
;; Out: d0 = 0, or <ERROR_NO_VOLUME>, zero = set when there is one, a2 = its volume control block
;; Keeps: d1-d7, a0, a1, a3-a7
.proc FindVolumeInDrive
    movem.l d1-d2,-[a7]
    move.w d0,d1
    move.w d0,d2
    neg.w d2
    movea.l [VCBQHdr + Queue::HEAD].w,a2
    Compare:
    move.l a2,d0
    beq NotFound
    cmp.w [MountedVolume::DRIVE,a2],d1
    beq Found
    tst.w [MountedVolume::DRIVE,a2]
    bne Next
    cmp.w [MountedVolume::DRIVER,a2],d2
    beq Found
    Next:
    movea.l [a2],a2
    bra Compare
    Found:
    moveq #0,d0
    Done:
    movem.l [a7]+,d1-d2
    rts
    NotFound:
    moveq #ERROR_NO_VOLUME,d0
    bra Done
.endproc

;; Looks for the volume of a working directory.
;; In: d0 = the working directory's reference number, a word
;; Out: d0 = 0, or <ERROR_NO_VOLUME> for a free entry, or <ERROR_BAD_REFERENCE>, zero = set when it is there, a2 = the
;;   volume control block, a3 = the working directory's entry
;; Keeps: d1-d7, a0, a1, a4-a7
.proc FindVolumeOfDirectory
    movea.l [WorkingDirectories].w,a3
    movem.l d1/a1,-[a7]
    moveq #0,d1
    move.w d0,d1
    bsr.w CheckDirectoryNumber
    bne Done
    subi.w #WORKING_DIRECTORY_BASE,d1
    adda.w d1,a3
    moveq #ERROR_NO_VOLUME,d0
    move.l [a3],d1
    beq Done
    movea.l d1,a2
    moveq #0,d0
    Done:
    movem.l [a7]+,d1/a1
    tst.w d0
    rts
.endproc

;; Notes that a volume has changed, now. Goes on into <DateVolume>.
;; In: a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc MarkVolumeChanged
    bsr MarkInformationChanged
.endproc

;; Gives a volume the time now as when it was last changed.
;; In: a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc DateVolume
    move.l [Time].w,[MountedVolume::CHANGED,a2]
    rts
.endproc

;; Notes that a volume's information has to be written to its disk.
;; In: a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc MarkInformationChanged
    st [MountedVolume::FLAGS,a2]
    rts
.endproc

;; Writes a hierarchical volume's information to its disk, if it has changed since the last time, and how large its two
;; files are.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = as it was, zero = set when that is 0, a word
;; Keeps: d1-d7, a0-a2, a4-a7
.proc WriteVolumeInformation
    move.l [a7]+,-[a6]
    movem.l d0-d2/a0-a1,-[a6]
    tst.b [MountedVolume::FLAGS,a2]
    bpl.w Done
    movea.l [MountedVolume::CACHE,a2],a1
    move.w [MountedVolume::NUMBER,a2],d0
    moveq #0,d1
    moveq #INFORMATION_BLOCK,d2
    jsr [GetCacheBlock,pc]
    bne.w Done

    ; What is in the volume control block goes to the buffer, first all of it and then what is at another place on the
    ; disk.
    movea.l a0,a1
    lea [MountedVolume::KIND,a2],a0
    move.l #INFORMATION_BYTES,d0
    Trap BlockMove
    lea [MountedVolume::BACKED_UP,a2],a0
    lea [VolumeInformation::BACKED_UP,a1],a1
    moveq #VolumeInformation::EXTENTS_BYTES - VolumeInformation::BACKED_UP,d0
    Trap BlockMove
    .if SE_ROM
    suba.w #VolumeInformation::BACKED_UP,a1
    .else
    suba.l #VolumeInformation::BACKED_UP,a1
    .endif

    ; How large the two files are, and where.
    movea.l [FCBSPtr].w,a3
    move.w [MountedVolume::EXTENTS_FILE,a2],d1
    movem.l a0-a1,-[a7]
    moveq #EXTENTS_BYTES,d0
    lea [OpenFileEntry::EXTENTS,a3,d1.w],a0
    lea [VolumeInformation::EXTENTS_EXTENTS,a1],a1
    Trap BlockMove
    movem.l [a7]+,a0-a1
    move.l [OpenFileEntry::SPACE,a3,d1.w],d0
    move.l d0,[VolumeInformation::EXTENTS_BYTES,a1]
    .if SE_ROM
    bclr #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a3,d1.w]
    .endif
    move.l [MountedVolume::BLOCK_BYTES,a2],d1
    jsr [DivideUp,pc]
    move.w d0,[MountedVolume::EXTENTS_BLOCKS,a2]
    move.w [MountedVolume::CATALOG_FILE,a2],d1
    movem.l a0-a1,-[a7]
    moveq #EXTENTS_BYTES,d0
    lea [OpenFileEntry::EXTENTS,a3,d1.w],a0
    lea [VolumeInformation::CATALOG_EXTENTS,a1],a1
    Trap BlockMove
    movem.l [a7]+,a0-a1
    move.l [OpenFileEntry::SPACE,a3,d1.w],d0
    move.l d0,[VolumeInformation::CATALOG_BYTES,a1]
    .if SE_ROM
    bclr #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a3,d1.w]
    .endif
    move.l [MountedVolume::BLOCK_BYTES,a2],d1
    jsr [DivideUp,pc]
    move.w d0,[MountedVolume::CATALOG_BLOCKS,a2]
    moveq #CACHE_WRITE,d1
    movea.l a1,a0
    movea.l [MountedVolume::CACHE,a2],a1
    jsr [ReleaseCacheBlock,pc]
    clr.b [MountedVolume::FLAGS,a2]
    Done:
    movem.l [a6]+,d0-d2/a0-a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Makes a parameter block of <PARAMETER_BLOCK_BYTES> on the stack, all 0.
;; Out: a0 = the block, which is at the top of the stack
;; Keeps: d1-d7, a1-a6
.proc MakeParameterBlock
    movea.l [a7]+,a0
    moveq #PARAMETER_BLOCK_BYTES / 2 - 1,d0
    Clear:
    clr.w -[a7]
    dbf d0,Clear
    move.l a0,-[a7]
    movea.l a7,a0
    addq.w #4,a0
    rts
.endproc

;; Mounts the volume in a drive: the MountVol trap. When memory or the table of open files is too full, it puts another
;; volume offline and tries again, as long as there is one.
;; In: a0 = the parameter block, whose <IoParam::VOLUME> has the drive's number, d1 = the trap word
;; Out: d0 = 0, with the volume's reference number in <IoParam::VOLUME>, or an error. <IoParam::RESULT> has the last
;;   try's error, which can be another one
.proc MountVolumeWithSpace
    move.w [IoParam::VOLUME,a0],d2
    movem.l d1-d2/a0-a1,-[a7]
    bsr MountVolume
    movem.l [a7]+,d1-d2/a0-a1
    cmpi.w #ERROR_NO_MEMORY,d0
    beq Full
    cmpi.w #ERROR_TOO_MANY_FILES,d0
    beq Full
    rts
    Full:
    move.w d2,[IoParam::VOLUME,a0]

    ; The first of the ROM's own volumes that is in a drive.
    MakeSpace:
    move.l [VCBQHdr + Queue::HEAD].w,d0
    NextVolume:
    beq NoVolume
    movea.l d0,a1
    tst.w [MountedVolume::FILE_SYSTEM,a1]
    bne Skip
    move.w [MountedVolume::DRIVE,a1],d2
    bne PutOffline
    Skip:
    move.l [a1],d0
    bra NextVolume
    PutOffline:
    move.l a0,-[a7]
    bsr MakeParameterBlock
    move.w d2,[IoParam::VOLUME,a0]
    Trap Offline
    adda.w #PARAMETER_BLOCK_BYTES,a7
    movea.l [a7]+,a0
    bne MakeSpace
    bra MountVolumeWithSpace
    NoVolume:
    moveq #ERROR_NO_MEMORY,d0
    rts
.endproc

;; Mounts the volume in a drive, for <MountVolumeWithSpace>. A hierarchical one that was not unmounted when it was last
;; used is checked first, and what is wrong is put right.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc MountVolume
    bsr.w StartWaitingFileCall
    st [NewVolume].w
    Retry:
    moveq #ERROR_PARAMETERS,d0
    move.w [IoParam::VOLUME,a0],d2
    ble Fail
    move.w d2,d0
    bsr.w FindVolumeInDrive
    bne DriveFree
    tst.w [MountedVolume::DRIVE,a2]
    beq DriveFree
    moveq #ERROR_VOLUME_ONLINE,d0
    Fail:
    bra.w Finish
    DriveFree:
    bsr.w FindDrive
    bne Fail

    ; Makes the volume control block. The first volume of all is the default one.
    movea.l a0,a2
    move.l #VOLUME_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne Fail
    lea [VCBQHdr].w,a1
    tst.l [Queue::HEAD,a1]
    bne Add
    move.l a0,[DefVCBPtr].w
    movea.l [WorkingDirectories].w,a1
    move.l a0,[DEFAULT_DIRECTORY + WorkingDirectory::VOLUME,a1]
    moveq #ROOT_DIRECTORY,d0
    move.l d0,[DEFAULT_DIRECTORY + WorkingDirectory::DIRECTORY,a1]
    clr.l [DEFAULT_DIRECTORY + WorkingDirectory::HINT,a1]
    clr.l [DEFAULT_DIRECTORY + WorkingDirectory::OWNER,a1]
    lea [VCBQHdr].w,a1
    Add:
    jsr [Enqueue,pc]
    exg a0,a2
    move.w d2,[MountedVolume::DRIVE,a2]
    move.w d1,[MountedVolume::DRIVER,a2]
    movea.l [VolumeCache].w,a1
    move.l a1,[MountedVolume::CACHE,a2]

    ; Its number is the first below 0 that no volume has.
    moveq #0,d0
    NextNumber:
    subq.w #1,d0
    movem.l d0/a2,-[a7]
    bsr.w FindVolume
    movem.l [a7]+,d0/a2
    beq NextNumber
    move.w d0,[MountedVolume::NUMBER,a2]
    cmpa.l [DefVCBPtr].w,a2
    bne ReadInformation
    move.w d0,[DefaultNumber].w

    ; Reads the information. The buffer isn't kept, but what is in it stays there for now.
    ReadInformation:
    moveq #0,d1
    moveq #INFORMATION_BLOCK,d2
    jsr [GetCacheBlock,pc]
    bne.w Undo
    movea.l a0,a5
    moveq #CACHE_FORGET,d1
    jsr [ReleaseCacheBlock,pc]
    cmpi.w #HIERARCHICAL_VOLUME,[a5]
    beq Known
    moveq #ERROR_NOT_MACINTOSH,d0
    cmpi.w #FLAT_VOLUME,[a5]
    bne.w Undo
    Known:
    moveq #ERROR_BAD_INFORMATION,d0
    move.l [VolumeInformation::BLOCK_BYTES,a5],d1
    beq.w DropCaches
    andi.w #DISK_BLOCK_BYTES - 1,d1
    bne.w DropCaches
    lea [MountedVolume::KIND,a2],a1
    moveq #FLAT_INFORMATION_BYTES,d0
    Trap BlockMove
    movea.l [FSQHdr + Queue::HEAD].w,a0
    move.w [MountedVolume::NUMBER,a2],[IoParam::VOLUME,a0]

    ; Is the disk protected from writing? The driver tells, whose number the reading has put in the parameter block.
    lea [DiskParameters].w,a0
    move.w #STATUS_DRIVE,[IoParam::CONTROL_CODE,a0]
    clr.b [DRIVE_LOCKED,a0]
    Trap Status
    moveq #-1 << LOCKED_DISK_BIT,d0
    and.b [DRIVE_LOCKED,a0],d0
    move.b d0,[MountedVolume::ATTRIBUTES + 1,a2]
    bsr.w IsHierarchical
    bne.w MountFlatVolume

    ; The rest is for a hierarchical volume: the rest of the information, and its two files, which are opened as others.
    lea [VolumeInformation::BACKED_UP,a5],a0
    lea [MountedVolume::BACKED_UP,a2],a1
    moveq #VolumeInformation::EXTENTS_BYTES - VolumeInformation::BACKED_UP,d0
    Trap BlockMove
    move.l [MountedVolume::BLOCK_BYTES,a2],d1
    move.l [VolumeInformation::EXTENTS_BYTES,a5],d0
    jsr [DivideUp,pc]
    move.w d0,[MountedVolume::EXTENTS_BLOCKS,a2]
    move.l [VolumeInformation::CATALOG_BYTES,a5],d0
    jsr [DivideUp,pc]
    move.w d0,[MountedVolume::CATALOG_BLOCKS,a2]
    clr.w [MountedVolume::SEARCH_START,a2]
    addq.l #1,[MountedVolume::WRITES,a2]
    bsr.w TakeFileEntry
    bne.w CloseFiles
    move.w d1,[MountedVolume::EXTENTS_FILE,a2]
    move.l [VolumeInformation::EXTENTS_BYTES,a5],[OpenFileEntry::END,a1,d1.w]
    move.l [VolumeInformation::EXTENTS_BYTES,a5],[OpenFileEntry::SPACE,a1,d1.w]
    moveq #EXTENTS_BYTES,d0
    lea [VolumeInformation::EXTENTS_EXTENTS,a5],a0
    lea [OpenFileEntry::EXTENTS,a1,d1.w],a1
    Trap BlockMove
    bsr.w TakeFileEntry
    bne.w CloseFiles
    move.w d1,[MountedVolume::CATALOG_FILE,a2]
    move.l [VolumeInformation::CATALOG_BYTES,a5],[OpenFileEntry::END,a1,d1.w]
    move.l [VolumeInformation::CATALOG_BYTES,a5],[OpenFileEntry::SPACE,a1,d1.w]
    moveq #EXTENTS_BYTES,d0
    lea [VolumeInformation::CATALOG_EXTENTS,a5],a0
    lea [OpenFileEntry::EXTENTS,a1,d1.w],a1
    Trap BlockMove
    move.l [BitmapCache].w,[MountedVolume::BLOCK_MAP,a2]
    move.l [CatalogCache].w,[MountedVolume::CATALOG_CACHE,a2]
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    moveq #EXTENTS_FILE_NUMBER,d1
    move.l [MountedVolume::EXTENTS_CLUMP,a2],d2
    movea.l [MountedVolume::CATALOG_CACHE,a2],a1
    lea [CompareExtentKeys,pc],a3
    bsr.w OpenVolumeTree
    bne.w BadVolume
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    moveq #CATALOG_FILE_NUMBER,d1
    move.l [MountedVolume::CATALOG_CLUMP,a2],d2
    movea.l [MountedVolume::CATALOG_CACHE,a2],a1
    lea [CompareCatalogKeys,pc],a3
    bsr.w OpenVolumeTree
    bne.w BadVolume
    bclr #LEFT_WELL_BIT,[MountedVolume::ATTRIBUTES,a2]
    beq.w CheckCatalog

    ; Is it a volume that was mounted already, and is offline or ejected? Such a one has the same kind, date and name.
    FindKnown:
    move.l [VCBQHdr + Queue::HEAD].w,d0
    CompareVolume:
    beq.w Mounted
    movea.l d0,a4
    cmpa.l a4,a2
    beq NextVolume
    move.w [MountedVolume::KIND,a4],d0
    cmp.w [MountedVolume::KIND,a2],d0
    bne NextVolume
    move.l [MountedVolume::CREATED,a4],d0
    cmp.l [MountedVolume::CREATED,a2],d0
    bne NextVolume
    lea [MountedVolume::NAME,a4],a1
    lea [MountedVolume::NAME,a2],a3
    moveq #(MountedVolume::DRIVE - MountedVolume::NAME) / 2 - 1,d0
    CompareName:
    cmpm.w [a1]+,[a3]+
    dbne d0,CompareName
    bne NextVolume
    tst.w [a1]
    beq Same
    NextVolume:
    move.l [a4],d0
    bra CompareVolume

    ; It has, but its disk may have been changed elsewhere: each of its open files has to be there as it was. If one
    ; isn't, the volume is mounted as another one.
    Same:
    bsr.w FirstFileEntry
    CheckFile:
    cmpa.l [OpenFileEntry::VOLUME,a1,d1.w],a4
    bne.w NextFile
    bsr.w IsHierarchical
    beq HierarchicalFile
    move.w [OpenFileEntry::DIRECTORY_BLOCK,a1,d1.w],d3
    bsr.w GetDirectoryBlock
    .if SE_ROM
    bne NextVolume
    .else
    bne.w Mounted
    .endif

    ; A flat volume's: looks for the file's number in the block of the directory.
    moveq #0,d0
    move.l [OpenFileEntry::FILE,a1,d1.w],d3
    CompareFile:
    cmp.l [FlatEntry::FILE,a5,d0.w],d3
    beq FileFound
    bsr.w NextFlatEntry
    bcs CompareFile
    .if SE_ROM
    bra NextVolume
    .else
    bra.w Mounted
    .endif
    FileFound:
    lea [FlatEntry::FIRST_BLOCK,a5,d0.w],a3
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq CompareFork
    lea [FlatEntry::RESOURCE_FIRST_BLOCK,a5,d0.w],a3
    CompareFork:
    move.w [a3]+,d0
    cmp.w [OpenFileEntry::FIRST_BLOCK,a1,d1.w],d0
    .if SE_ROM
    bne NextVolume
    .else
    bne.w Mounted
    .endif
    move.l [a3]+,d0
    bra CompareEnd
    HierarchicalFile:
    move.l [OpenFileEntry::FILE,a1,d1.w],d0
    cmpi.l #FIRST_FILE_NUMBER,d0
    bcs NextFile
    movem.l d2/a0-a1,-[a6]
    move.l [OpenFileEntry::DIRECTORY,a1,d1.w],d0
    lea [OpenFileEntry::NAME,a1,d1.w],a0
    moveq #0,d2
    jsr [FindInCatalog,pc]
    movea.l a1,a3
    movem.l [a6]+,d2/a0-a1
    .if SE_ROM
    bne NextVolume
    .else
    bne Mounted
    .endif
    cmpi.b #FILE_RECORD,[a3]
    .if SE_ROM
    bne NextVolume
    .else
    bne Mounted
    .endif
    move.l [FileRecord::END,a3],d0
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq CompareEnd
    move.l [FileRecord::RESOURCE_END,a3],d0
    CompareEnd:
    cmp.l [OpenFileEntry::END,a1,d1.w],d0
    .if SE_ROM
    bne.w NextVolume
    .else
    bne Mounted
    .endif
    NextFile:
    bsr.w NextFileEntry
    bcs.w CheckFile

    ; All are: the old volume control block gets the new one's information, and the new one goes.
    clr.b [NewVolume].w
    move.w [MountedVolume::NUMBER,a4],d1
    lea [MountedVolume::KIND,a2],a0
    lea [MountedVolume::KIND,a4],a1
    moveq #FLAT_VOLUME_BYTES - MountedVolume::KIND,d0
    bsr.w IsHierarchical
    bne CopyInformation
    move.w #VOLUME_BYTES - MountedVolume::KIND,d0
    CopyInformation:
    Trap BlockMove
    move.w d1,[MountedVolume::NUMBER,a4]
    bsr.w IsHierarchical
    bne DropNew
    movea.l [FCBSPtr].w,a1
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    move.l a4,[OpenFileEntry::VOLUME,a1,d0.w]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    move.l a4,[OpenFileEntry::VOLUME,a1,d0.w]
    DropNew:
    bsr.w FlushCaches
    movea.l a2,a0
    movea.l a4,a2
    lea [VCBQHdr].w,a1
    jsr [Dequeue,pc]
    Trap DisposPtr
    movea.l [FSQHdr + Queue::HEAD].w,a0
    move.w [MountedVolume::NUMBER,a2],[IoParam::VOLUME,a0]
    Mounted:
    moveq #0,d0

    ; The information goes to the disk at once: until the volume is taken off again, <LEFT_WELL_BIT> is clear there. A
    ; locked disk keeps it.
    Finish:
    tst.w d0
    bne Return
    bsr.w IsHierarchical
    bne Return
    btst #LOCKED_DISK_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    bne Return
    bsr.w MarkInformationChanged
    bsr.w WriteVolumeInformation
    Return:
    bra.w FinishFileCall
    BadVolume:
    move.w d0,[InternalFileError].w
    moveq #ERROR_BAD_INFORMATION,d0
    CloseFiles:
    bsr.w CloseTrees
    DropCaches:
    bsr.w ForgetCacheBlocks
    Undo:
    tst.b [NewVolume].w
    beq KeepKnown
    bsr.w RemoveVolume

    ; An error above 0 is one of the File Manager's own: tries it again.
    CheckRetry:
    tst.w d0
    ble.w FinishFileCall
    movea.l [FSQHdr + Queue::HEAD].w,a0
    bra.w Retry

    ; A volume that was mounted before stays, as one that is ejected.
    KeepKnown:
    adda.w #MountedVolume::DRIVE,a2
    move.w [a2],d3
    clr.w [a2]+
    move.w d3,[a2]+
    addq.w #4,a2
    clr.l [a2]+
    clr.l [a2]+
    bra CheckRetry
.endproc

;; Checks a hierarchical volume that wasn't unmounted, by its catalog: the name, the counts of files and directories,
;; the next number, and that the allocation blocks of its files are marked as used. Goes back into <MountVolume>.
;; In: a2 = the volume, a6 = the second stack
.proc CheckCatalog
    moveq #ROOT_DIRECTORY,d0
    moveq #0,d2
    movea.l d2,a0
    jsr [FindInCatalog,pc]
    bne MountVolume::BadVolume
    moveq #0,d0

    ; The root directory has the volume's name. If it hasn't, it gets it.
    lea [KEY_NAME,a0],a1
    move.b [a1]+,d0
    swap d0
    lea [MountedVolume::NAME,a2],a0
    move.b [a0]+,d0
    swap d0
    Trap CmpString, IGNORE_MARKS | MATCH_CASE
    beq NameRight
    subq.l #1,a1
    subq.l #1,a0
    .if SE_ROM
    moveq #0,d0
    move.b [a0],d0
    beq NoName
    cmpi.w #VOLUME_NAME_LENGTH,d0
    ble LengthRight
    move.b #VOLUME_NAME_LENGTH,[a0]
    LengthRight:
    moveq #2,d0
    movea.l a0,a1
    suba.l a0,a0
    moveq #0,d2
    .else
    exg a0,a1
    moveq #1,d0
    .endif
    jsr [RenameInCatalog,pc]
    bne MountVolume::BadVolume
    .if SE_ROM
    bra NameRight

    ; The volume's information has no name: takes the root directory's.
    NoName:
    moveq #0,d0
    move.b [a1],d0
    beq.w MountVolume::BadVolume
    cmpi.w #VOLUME_NAME_LENGTH,d0
    ble CopyName
    moveq #VOLUME_NAME_LENGTH,d0
    CopyName:
    move.b d0,[a0]+
    subq.w #1,d0
    addq.l #1,a1
    NextCharacter:
    move.b [a1]+,[a0]+
    dbf d0,NextCharacter
    .endif

    ; The blocks of the two trees' files.
    NameRight:
    movea.l [FCBSPtr].w,a1
    move.w [MountedVolume::EXTENTS_FILE,a2],d1
    lea [OpenFileEntry::EXTENTS,a1,d1.w],a0
    bsr.w CheckExtents
    move.w [MountedVolume::CATALOG_FILE,a2],d1
    lea [OpenFileEntry::EXTENTS,a1,d1.w],a0
    bsr.w CheckExtents
    moveq #ROOT_DIRECTORY,d0
    suba.l a0,a0
    jsr [FindInCatalog,pc]
    bne.w MountVolume::BadVolume

    ; Goes through the catalog, at most as many records as can be in it. D4 becomes the highest number, D5 and D6 how
    ; many files and directories there are, and D7 how many are in the root, the files in the low word.
    movea.l [FCBSPtr].w,a1
    move.w [MountedVolume::CATALOG_FILE,a2],d1
    move.l [OpenFileEntry::SPACE,a1,d1.w],d0
    moveq #CATALOG_RECORD_BYTES,d1
    bsr.w DivideUp
    move.l d0,d2
    moveq #LAST_SYSTEM_NUMBER,d4
    moveq #0,d3
    moveq #0,d5
    moveq #0,d6
    moveq #0,d7
    NextRecord:
    subq.l #1,d2
    blt.w MountVolume::BadVolume
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    moveq #1,d1
    move.l d2,-[a6]
    jsr [GetTreeRecord,pc]
    move.l [a6]+,d2
    tst.w d0
    bne RecordsDone
    cmpi.b #DIRECTORY_RECORD,[a1]
    bne NotDirectory
    addq.l #1,d6
    cmpi.l #ROOT_DIRECTORY,[KEY_DIRECTORY,a0]
    bne CompareDirectory
    swap d7
    addq.w #1,d7
    swap d7
    CompareDirectory:
    cmp.l [DirectoryRecord::DIRECTORY,a1],d4
    bcc NextRecord
    move.l [DirectoryRecord::DIRECTORY,a1],d4
    bra NextRecord
    NotDirectory:
    cmpi.b #FILE_RECORD,[a1]
    bne NextRecord
    addq.l #1,d5
    cmpi.l #ROOT_DIRECTORY,[KEY_DIRECTORY,a0]
    bne CompareFile
    addq.w #1,d7
    CompareFile:
    cmp.l [FileRecord::FILE,a1],d4
    bcc CheckForks
    move.l [FileRecord::FILE,a1],d4
    CheckForks:
    lea [FileRecord::EXTENTS,a1],a0
    bsr.w CheckExtents
    lea [FileRecord::RESOURCE_EXTENTS,a1],a0
    bsr.w CheckExtents
    bra NextRecord
    RecordsDone:
    cmpi.w #ERROR_NO_RECORD,d0
    bne.w MountVolume::BadVolume
    cmp.l [MountedVolume::NEXT_NUMBER,a2],d4
    bcs CheckFiles
    addq.l #1,d4
    move.l d4,[MountedVolume::NEXT_NUMBER,a2]
    bset #NEXT_NUMBER_FIXED_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    moveq #-1,d3
    CheckFiles:
    cmp.l [MountedVolume::FILES,a2],d5
    beq CheckDirectories
    move.l d5,[MountedVolume::FILES,a2]
    bset #COUNTS_FIXED_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    moveq #-1,d3
    CheckDirectories:
    cmp.l [MountedVolume::DIRECTORIES,a2],d6
    beq CheckRootFiles
    move.l d6,[MountedVolume::DIRECTORIES,a2]
    bset #COUNTS_FIXED_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    moveq #-1,d3
    CheckRootFiles:
    cmp.w [MountedVolume::ROOT_FILES,a2],d7
    beq CheckRootDirectories
    move.w d7,[MountedVolume::ROOT_FILES,a2]
    bset #COUNTS_FIXED_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    moveq #-1,d3
    CheckRootDirectories:
    swap d7
    cmp.w [MountedVolume::ROOT_DIRECTORIES,a2],d7
    beq CheckExtentsFile
    move.w d7,[MountedVolume::ROOT_DIRECTORIES,a2]
    bset #COUNTS_FIXED_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    moveq #-1,d3

    ; The blocks of the extents that aren't in the catalog, from the first record of their file on.
    CheckExtentsFile:
    movea.l [FCBSPtr].w,a1
    move.w [MountedVolume::EXTENTS_FILE,a2],d1
    move.l [OpenFileEntry::SPACE,a1,d1.w],d0
    moveq #EXTENTS_BYTES,d1
    bsr.w DivideUp
    move.l d0,d5
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    subq.w #EXTENTS_KEY_BYTES,a6
    movea.l a6,a0
    move.w #EXTENTS_KEY_LENGTH << 8,[a0]
    clr.l [2,a0]
    clr.w [6,a0]
    moveq #0,d2
    jsr [FindTreeRecord,pc]
    addq.w #EXTENTS_KEY_BYTES,a6
    moveq #0,d1
    NextExtents:
    subq.l #1,d5
    blt.w MountVolume::BadVolume
    move.w [MountedVolume::EXTENTS_FILE,a2],d0
    jsr [GetTreeRecord,pc]
    bne ExtentsDone
    movea.l a1,a0
    bsr CheckExtents
    moveq #1,d1
    bra NextExtents
    ExtentsDone:
    cmpi.w #ERROR_NO_RECORD,d0
    bne.w MountVolume::BadVolume
    jsr [CountFreeBlocks,pc]
    bra.w MountVolume::FindKnown
.endproc

;; Marks the allocation blocks of three extents as used, if they aren't and the volume can be written.
;; In: a0 = the extents, a2 = the volume, a6 = the second stack
;; Out: d3 = -1 when some weren't or <MarkExtents> had an error, and as it was otherwise
;; Keeps: d1, d2, d4-d7, a1-a7
.proc CheckExtents
    .if SE_ROM
    move.l [CheckExtentsVector].w,-[a7]
    rts
    Routine:
    .endif
    move.l [a7]+,-[a6]
    bsr.w CheckVolumeWritable
    bne Done
    jsr [MarkExtents,pc]
    beq Done
    moveq #-1,d3
    bset #BLOCKS_FIXED_BIT,[MountedVolume::ATTRIBUTES + 1,a2]
    Done:
    move.l [a6]+,-[a7]
    rts
.endproc

;; Takes a volume's two files out of the table of open files.
;; In: a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc CloseTrees
    movem.l d0-d1/a1,-[a7]
    movea.l [FCBSPtr].w,a1
    move.w [MountedVolume::EXTENTS_FILE,a2],d1
    beq Catalog
    clr.l [0,a1,d1.w]
    Catalog:
    move.w [MountedVolume::CATALOG_FILE,a2],d1
    beq Done
    clr.l [0,a1,d1.w]
    Done:
    movem.l [a7]+,d0-d1/a1
    rts
.endproc

;; Forgets a volume: its working directories, that it is the default volume if it is, and its volume control block.
;; In: a2 = the volume
;; Keeps: d0
.proc RemoveVolume
    move.l d0,-[a7]
    bsr.w FirstVolumeDirectory
    NextDirectory:
    bne Remove
    clr.l [WorkingDirectory::VOLUME,a1,d1.w]
    clr.l [WorkingDirectory::DIRECTORY,a1,d1.w]
    bsr.w NextVolumeDirectory
    bra NextDirectory
    Remove:
    movea.l a2,a0
    lea [VCBQHdr].w,a1
    jsr [Dequeue,pc]
    cmpa.l [DefVCBPtr].w,a2
    bne Dispose
    clr.l [DefVCBPtr].w
    clr.w [DefaultNumber].w
    Dispose:
    Trap DisposPtr
    move.l [a7]+,d0
    rts
.endproc

;; Has the three caches forget a volume's blocks, without writing the changed ones.
;; In: a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc ForgetCacheBlocks
    move.l a1,-[a7]
    movea.l [BitmapCache].w,a1
    jsr [ForgetCache,pc]
    movea.l [VolumeCache].w,a1
    jsr [ForgetCache,pc]
    movea.l [CatalogCache].w,a1
    jsr [ForgetCache,pc]
    movea.l [a7]+,a1
    rts
.endproc

;; Takes a free entry of the table of open files.
;; Out: d0 = 0, or <ERROR_TOO_MANY_FILES>, zero = set when there was one, a1 = the table, d1 = where in it the entry is
;; Keeps: d2-d7, a0, a2-a7
.proc TakeFileEntry
    bsr.w FirstFileEntry
    bra Next
    Check:
    tst.l [OpenFileEntry::FILE,a1,d1.w]
    bne Next
    moveq #-1,d0
    move.l d0,[OpenFileEntry::FILE,a1,d1.w]
    moveq #0,d0
    bra Done
    Next:
    bsr.w NextFileEntry
    bcs Check
    moveq #ERROR_TOO_MANY_FILES,d0
    Done:
    rts
.endproc

;; Opens a hierarchical volume's file for the catalog or the extents, whose entry in the table of open files has how
;; large it is and where.
;; In: d0 = the entry's place in the table, d1 = the file's number, d2 = the bytes by which it grows, a1 = the cache for
;;   it, a2 = the volume, a3 = the routine that compares two of its keys, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc OpenVolumeTree
    move.l [a7]+,-[a6]
    movem.l d3/a0,-[a6]
    movea.l [FCBSPtr].w,a0
    lea [0,a0,d0.w],a0
    clr.w [OpenFileEntry::FLAGS,a0]
    clr.w [OpenFileEntry::FIRST_BLOCK,a0]
    clr.l [OpenFileEntry::POSITION,a0]
    move.l d1,[a0]
    move.l a2,[OpenFileEntry::VOLUME,a0]
    move.l d2,[OpenFileEntry::CLUMP_BYTES,a0]
    movea.l a3,a0
    jsr [OpenTree,pc]
    movem.l [a6]+,d3/a0
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Looks for a drive by its number.
;; In: d2 = the number, a word
;; Out: d0 = 0, or <ERROR_NO_SUCH_DRIVE>, or <ERROR_EXTERNAL> for one of another file system, zero = set when there is
;;   none, a3 = its entry in the queue of drives, a <Drive>, d1 = the reference number of its driver
;; Keeps: d2-d7, a0-a2, a4-a7
.proc FindDrive
    move.l a0,-[a7]
    move.w d2,d0
    lea [DrvQHdr].w,a0
    moveq #Drive::NUMBER,d1
    bsr.w FindInQueue
    bne NotFound
    movea.l a0,a3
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

;; Puts a volume offline: the Offline trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc PutVolumeOffline
    st [OnlyOffline].w
    bra.w EjectVolume::Start
.endproc

;; Writes a volume's changed blocks and has the caches forget them.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = 0, zero = set
;; Keeps: d1-d7, a0-a7
.proc FlushCaches
    move.l [a7]+,-[a6]
    movem.l d1-d2/a1,-[a6]
    clr.b [KeepsOpen].w
    bra FlushVolume::Caches
.endproc

;; Writes out what of a volume has changed: its information, and the blocks that are still in the caches. When
;; <KeepsOpen> is 0, a hierarchical one's two files are closed too, and the caches forget its blocks.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a2, a4-a7
.proc FlushVolume
    move.l [a7]+,-[a6]
    movem.l d1-d2/a1,-[a6]
    bsr.w IsHierarchical
    bne Caches
    tst.b [KeepsOpen].w
    bne WriteInformation

    ; It is unmounted, ejected or put offline, so that the disk needs no check the next time.
    bsr.w CheckVolumeWritable
    bne WriteInformation
    bset #LEFT_WELL_BIT,[MountedVolume::ATTRIBUTES,a2]
    bsr.w MarkInformationChanged
    WriteInformation:
    jsr [WriteVolumeInformation,pc]
    movea.l [FCBSPtr].w,a1
    move.w [MountedVolume::CATALOG_FILE,a2],d1
    bsr.w FlushOpenFile
    bne Done
    tst.b [KeepsOpen].w
    bne Extents
    clr.w [MountedVolume::CATALOG_FILE,a2]
    Extents:
    move.w [MountedVolume::EXTENTS_FILE,a2],d1
    bsr.w FlushOpenFile
    bne Done
    tst.b [KeepsOpen].w
    bne Caches
    clr.w [MountedVolume::CATALOG_FILE,a2] ; a mistake: this should be the extents' file
    Caches:
    moveq #0,d1
    st [CacheChecksOff].w
    movea.l [BitmapCache].w,a1
    move.w [MountedVolume::NUMBER,a2],d0
    jsr [FlushCache,pc]
    movea.l [CatalogCache].w,a1
    move.w [MountedVolume::NUMBER,a2],d0
    jsr [FlushCache,pc]
    movea.l [VolumeCache].w,a1
    move.w [MountedVolume::NUMBER,a2],d0
    jsr [FlushCache,pc]
    tst.b [KeepsOpen].w
    bne Flushed
    bsr.w ForgetCacheBlocks
    Flushed:
    moveq #0,d0
    Done:
    movem.l [a6]+,d1-d2/a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Ejects a volume's disk, which stays mounted: the Eject trap. A drive without a mounted volume can be named too.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc EjectVolume
    clr.b [OnlyOffline].w
    Start:
    bsr.w StartWaitingFileCall
    bsr.w FindCallVolume
    bne NoVolume
    bsr.w CheckOwnVolume
    bne Finish
    bra Mounted

    ; No volume: a drive's number, then.
    NoVolume:
    move.w [IoParam::VOLUME,a0],d2
    EjectDrive:
    bsr.w FindDrive
    bne Finish
    tst.b [OnlyOffline].w
    beq.w CallDriver
    Finish:
    bra.w FinishFileCall

    ; Isn't it in a drive? When it was ejected there is nothing to do; when it was only put offline, its disk is.
    Mounted:
    lea [MountedVolume::DRIVE,a2],a1
    move.w [a1],d2
    bne Online
    move.w [MountedVolume::DRIVER - MountedVolume::DRIVE,a1],d2
    bpl Finish
    tst.b [OnlyOffline].w
    bne Finish
    neg.w d2
    neg.w [MountedVolume::DRIVER - MountedVolume::DRIVE,a1]
    bra EjectDrive

    ; A disk that can't be ejected is only put offline, and the drivers of some are told.
    Online:
    bsr.w FindDrive
    bne Finish
    tst.b [OnlyOffline].w
    bne CloseUp
    cmpi.b #DISK_FIXED,[DRIVE_DISK,a3]
    blt CloseUp
    st [OnlyOffline].w
    cmpi.b #DISK_FIXED_TELL,[DRIVE_DISK,a3]
    blt CloseUp
    move.b #1,[OnlyOffline].w

    ; Writes out the files' and the volume's changes. The files stay open, but not the catalog's and the extents'.
    CloseUp:
    st [KeepsOpen].w
    bsr FlushVolumeFiles
    bsr.w IsHierarchical
    bne Flat
    clr.b [KeepsOpen].w
    bsr.w FlushVolume
    bra SetOffline
    Flat:
    bsr.w FlushFlatVolume
    bsr.w DisposeMap
    bsr.w ForgetCacheBlocks

    ; Now the volume isn't in a drive. One that is only offline goes to the end of the queue.
    SetOffline:
    clr.w [a1]+
    tst.b [OnlyOffline].w
    beq SetDrive
    neg.w d2
    SetDrive:
    move.w d2,[a1]+
    tst.b [OnlyOffline].w
    beq CallDriver
    movea.l a2,a0
    lea [VCBQHdr].w,a1
    jsr [Dequeue,pc]
    jsr [Enqueue,pc]
    tst.b [OnlyOffline].w
    bmi.w Finish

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

;; Unmounts a volume, whose files are closed: the UnmountVol trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc UnmountVolume
    bsr.w StartWaitingFileCall
    clr.b [KeepsOpen].w
    bra FlushVolumeCall::Flush
.endproc

;; Writes out what the open files of a volume have changed, and closes them when <KeepsOpen> is 0. The files of a
;; hierarchical volume's own are left out.
;; In: a0 = the parameter block, for <FlushOpenFile>, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc FlushVolumeFiles
    move.l [a7]+,-[a6]
    movem.l d1-d7/a0-a5,-[a6]
    bsr.w FirstFileEntry
    Check:
    tst.l [OpenFileEntry::FILE,a1,d1.w]
    beq Next
    cmpa.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    bne Next
    bsr.w IsHierarchical
    bne Flush
    cmpi.l #FIRST_FILE_NUMBER,[OpenFileEntry::FILE,a1,d1.w]
    bcs Next
    Flush:
    bsr.w FlushOpenFile
    bne Done
    Next:
    bsr.w NextFileEntry
    bcs Check
    moveq #0,d0
    Done:
    movem.l [a6]+,d1-d7/a0-a5
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc
