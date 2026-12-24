; retrocore: style=strict
;; TOS 1.00 AND 1.02: FORMATTING AND COPYING DISKS
;;
;; The Desktop's routines that format a disk and copy one to another, with their dialogs. Tos.FormatDisk.asm has the
;; later versions'. Tos.asm describes the system as a whole.

;; Makes an XBIOS call for a disk: TOS 1.00 shows the mouse as busy after each.
.macro CallDiskXbios
    .if TOS_VERSION < $102
        CallGem AskXbiosBusily
    .else
        CallGem AskXbios, AskXbios2
    .endif
.endmacro

;; Prepares the resource with the dialogs for formatting and copying, puts the dialogs in the middle of the screen, and
;; makes the pointer the arrow.
;; Uses: d0-d2, a0-a2
.proc StartDiskDialogs
    .enum Frame
        PLACE = -8
    .endenum
    link a6,#-$C
    CallGem StartDesktopGlobals
    clr.w [a7]
    move.l #DesktopGlobals,-[a7]
    move.w #DISK_RESOURCE_PART,-[a7]
    CallGem ChooseResource
    addq.l #6,a7
    .if TOS_VERSION < $102
    move.l #DiskDialogs,[a7]
    clr.w -[a7]
    clr.w -[a7]
    .else
    move.l #DiskDialogs,[a7]
    clr.l -[a7]
    .endif
    CallGem FindResourceAndYield
    addq.l #4,a7
    move.l #DiskTexts,[a7]
    clr.w -[a7]
    move.w #2,-[a7]
    CallGem FindResourceAndYield
    addq.l #4,a7
    movea.l [DiskDialogs],a0
    move.w [TARGET_FRAME_PLACE + ScreenObject::X,a0],[BarsX]
    movea.l [DiskDialogs],a0
    move.w [TARGET_FRAME_PLACE + ScreenObject::Y,a0],[BarsY]
    move.l a6,[a7]
    subq.l #-Frame::PLACE,[a7]
    move.l [DiskDialogs],-[a7]
    CallGem CenterDialog
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::PLACE,[a7]
    move.l [DiskDialogs],-[a7]
    addi.l #COPY_DIALOG * ScreenObject::SIZE,[a7]
    CallGem CenterDialog
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #-Frame::PLACE,[a7]
    move.l [DiskDialogs],-[a7]
    addi.l #WORKING_DIALOG * ScreenObject::SIZE,[a7]
    CallGem CenterDialog
    addq.l #4,a7
    clr.w [a7]
    CallGem ShowBusy
    ReturnGem 0
.endproc

;; Shows the dialog for formatting a disk until it is left. Each time it formats a disk with 80 tracks of nine sectors
;; on one or two sides, writes its boot sector, its name and its empty tables, and tells how much room it has.
;;
;; There are faults. The boot sector is written twice, before and after the disk's parameters are asked for. And the
;; tables' clusters with bad sectors get the mark for the end of a file, which keeps them out of use, too.
;; In: a7 = the stack, with the return address, the address of the drive's letter, a text, and the address of the text
;;   for the line at the top of the screen
;; Uses: d0-d2, a0-a2
.proc FormatWholeDisk
    .enum Frame
        LOCALS = -$48
        SKEW = -$48
        ORDER = -$46
        NEXT_ORDER = -$34
        CLUSTER = -$22
        SIDES = -$20
        TRACKS = -$1E
        DRIVE = -$1C
        SIDE = -$18
        STEP = -$16
        BAR_WIDTH = -$14
        SECTORS = -$12
        WORDS = -$10
        INDEX = -$E
        DISK_BYTES = -$C
        FREE_BYTES = -8
        DEVICE_STATE = -4
        DRIVE_TEXT = 8
        TITLE = $C
    .endenum
    ; D3: what the last call has answered, not 0 after an error. D4: how many bad sectors there are. D5: the kind of
    ; disk for `Protobt`. D6: the track. D7 and A4: the address of the memory for a track. A5: that of the list of the
    ; bad sectors, a word each. A3: the disk's <Bpb>.
    .if TOS_VERSION < $102
    link a6,#-$22
    .else
    link a6,#Frame::LOCALS
    .endif
    movem.l d2-d7/a3-a5,-[a7]
    move.l #FORMAT_BUFFER,[a7]
    CallGem CallMalloc
    move.l d0,d7
    movea.l d7,a4
    move.l #DISK_BUFFER,[a7]
    CallGem CallMalloc
    movea.l d0,a5
    CallGem StartDiskDialogs
    movea.l [DiskTexts],a0
    move.l [Frame::DRIVE_TEXT,a6],[a0]
    move.l [Frame::TITLE,a6],[DiskTitle]
    bra.w Again
    NextDisk:
    movea.l [DiskTexts],a0
    move.w #12,[DiskText::LABEL * EditedText::SIZE + EditedText::TEXT_BYTES,a0]
    move.w #FormatDialog::LABEL,[a7]
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    move.w #2,-[a7]
    .else
    move.l #2 << 16 | 1,-[a7]
    .endif
    move.l [DiskDialogs],-[a7]
    CallGem RedrawObject
    addq.l #8,a7
    movea.l [DiskDialogs],a0
    tst.w [FormatDialog::EXIT * ScreenObject::SIZE + ScreenObject::STATE,a0]
    beq IsToFormat
    movea.l [DiskDialogs],a0
    clr.w [FormatDialog::EXIT * ScreenObject::SIZE + ScreenObject::STATE,a0]
    bra.w Leave
    IsToFormat:
    movea.l [DiskDialogs],a0
    clr.w [FormatDialog::FORMAT * ScreenObject::SIZE + ScreenObject::STATE,a0]
    move.w #1,[Frame::SIDES,a6]
    move.w #80,[Frame::TRACKS,a6]
    .if TOS_VERSION >= $102
    move.w #3,[Frame::SKEW,a6]
    .endif
    moveq #2,d5
    movea.l [DiskDialogs],a0
    tst.w [FormatDialog::DOUBLE * ScreenObject::SIZE + ScreenObject::STATE,a0]
    beq HasKind
    move.w #2,[Frame::SIDES,a6]
    moveq #3,d5
    .if TOS_VERSION >= $102
    move.w #2,[Frame::SKEW,a6]
    .endif
    HasKind:
    movea.l [DiskDialogs],a0
    move.l [Frame::TITLE,a6],[(WORKING_DIALOG + WorkingDialog::TITLE) * ScreenObject::SIZE + ScreenObject::DETAILS,a0]
    move.w [Frame::TRACKS,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::BAR_WIDTH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::STEP,[a7]
    CallGem PrepareBars
    addq.l #8,a7
    movea.l [DiskDialogs],a0
    clr.w [(WORKING_DIALOG + WorkingDialog::TARGET_BAR) * ScreenObject::SIZE + ScreenObject::WIDTH,a0]
    movea.l [Frame::DRIVE_TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    add.w #-'A' & $FFFF,d0
    move.w d0,[Frame::DRIVE,a6]
    .if TOS_VERSION < $102
    move.w [Frame::DRIVE,a6],[a7]
    move.w #11,-[a7]
    CallGem AskXbiosBusily
    addq.l #2,a7
    move.l d0,[Frame::DEVICE_STATE,a6]
    .endif
    clr.w d3
    clr.w d4
    .if TOS_VERSION >= $102
    clr.w [Frame::INDEX,a6]
    bra TestOrder
    CopyOrder:
    movea.l a6,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l #SectorOrder,a1
    move.w [a1],[Frame::ORDER,a0]
    addq.w #1,[Frame::INDEX,a6]
    TestOrder:
    cmpi.w #9,[Frame::INDEX,a6]
    blt CopyOrder
    .endif
    clr.w d6
    bra.w TestIfFormatted
    NextTrack:
    clr.w [Frame::SIDE,a6]
    bra.w TestSide
    NextSide:
    .if TOS_VERSION >= $102
    ; On each side every sector comes two places later than on the one before, or three on a disk with one side,
    ; so that the next sector comes by when the head has moved.
    move.w [Frame::SKEW,a6],[Frame::INDEX,a6]
    bra TestRest
    CopyRest:
    movea.l a6,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    movea.l a6,a1
    movea.w [Frame::INDEX,a6],a2
    suba.w [Frame::SKEW,a6],a2
    adda.l a2,a2
    adda.l a2,a1
    move.w [Frame::ORDER,a1],[Frame::NEXT_ORDER,a0]
    addq.w #1,[Frame::INDEX,a6]
    TestRest:
    cmpi.w #9,[Frame::INDEX,a6]
    blt CopyRest
    clr.w [Frame::INDEX,a6]
    bra TestStart
    CopyStart:
    movea.l a6,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    movea.l a6,a1
    movea.w #9,a2
    suba.w [Frame::SKEW,a6],a2
    adda.w [Frame::INDEX,a6],a2
    adda.l a2,a2
    adda.l a2,a1
    move.w [Frame::ORDER,a1],[Frame::NEXT_ORDER,a0]
    addq.w #1,[Frame::INDEX,a6]
    TestStart:
    move.w [Frame::INDEX,a6],d0
    cmp.w [Frame::SKEW,a6],d0
    blt CopyStart
    clr.w [Frame::INDEX,a6]
    bra TestBack
    CopyBack:
    movea.l a6,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    movea.l a6,a1
    movea.w [Frame::INDEX,a6],a2
    adda.l a2,a2
    adda.l a2,a1
    move.w [Frame::NEXT_ORDER,a1],[Frame::ORDER,a0]
    addq.w #1,[Frame::INDEX,a6]
    TestBack:
    cmpi.w #9,[Frame::INDEX,a6]
    blt CopyBack
    .endif
    move.w #$E5E5,[a7]
    move.l #GEM_MAGIC,-[a7]
    .if TOS_VERSION < $102
    move.w #1,-[a7]
    .else
    move.w #-1,-[a7]
    .endif
    move.w [Frame::SIDE,a6],-[a7]
    move.w d6,-[a7]
    move.w #SECTORS_IN_TRACK,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    .if TOS_VERSION < $102
    move.l [Frame::DEVICE_STATE,a6],-[a7]
    .else
    move.l a6,-[a7]
    addi.l #Frame::NEXT_ORDER,[a7]
    .endif
    move.l d7,-[a7]
    move.w #FORMAT_TRACK_CALL,-[a7]
    CallDiskXbios
    adda.l #24,a7
    move.w d0,d3
    tst.w d3
    bge TestIfBad
    cmp.w #-16,d3
    ble TestIfBad
    move.w [Frame::DRIVE,a6],[a7]
    move.w d3,-[a7]
    CallGem ShowDiskError
    addq.l #2,a7
    TestIfBad:
    cmp.w #-16,d3
    bne TestIfWrong
    cmp.w #2,d6
    blt TooBad
    move.w d4,d0
    add.w #SECTORS_IN_TRACK,d0
    cmp.w #MOST_BAD_SECTORS,d0
    blt KeepBad

    ; On the first two tracks, where the tables are, and once there are 7 bad sectors, there is no going on.
    TooBad:
    move.w [Frame::DRIVE,a6],[a7]
    move.w #1,-[a7]
    CallGem ShowDiskError
    addq.l #2,a7
    moveq #1,d3
    bra.w TrackDone
    bra TestIfWrong
    KeepBad:
    clr.w [Frame::INDEX,a6]
    bra TestBad
    NextBad:
    move.w d6,d0
    muls [Frame::SIDES,a6],d0
    muls #SECTORS_IN_TRACK,d0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    move.w [0,a4,a1.l],d1
    add.w d1,d0
    move.w [Frame::SIDE,a6],d1
    muls #SECTORS_IN_TRACK,d1
    add.w d1,d0
    subq.w #1,d0
    movea.l a5,a1
    movea.w d4,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    clr.w d3
    addq.w #1,[Frame::INDEX,a6]
    addq.w #1,d4
    TestBad:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    tst.w [0,a4,a0.l]
    bne NextBad
    TestIfWrong:
    tst.w d6
    bne IsRead
    tst.w d3
    bne IsRead
    move.w #1,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w #1,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    clr.l -[a7]
    move.l d7,-[a7]
    move.w #READ_DISK_CALL,-[a7]
    CallDiskXbios
    adda.l #18,a7
    move.w d0,d3
    IsRead:
    tst.w d3
    bge StepSide
    move.w [Frame::DRIVE,a6],[a7]
    move.w #1,-[a7]
    CallGem ShowDiskError
    addq.l #2,a7
    StepSide:
    addq.w #1,[Frame::SIDE,a6]
    TestSide:
    move.w [Frame::SIDE,a6],d0
    cmp.w [Frame::SIDES,a6],d0
    bge TrackDone
    tst.w d3
    beq.w NextSide
    TrackDone:
    tst.w d3
    bne StepTrack
    move.w [Frame::STEP,a6],d0
    movea.l [DiskDialogs],a1
    add.w d0,[(WORKING_DIALOG + WorkingDialog::TARGET_BAR) * ScreenObject::SIZE + ScreenObject::WIDTH,a1]
    clr.w [a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l [DiskDialogs],-[a7]
    addi.l #(WORKING_DIALOG + WorkingDialog::TARGET_BAR) * ScreenObject::SIZE,[a7]
    CallGem RedrawObject
    addq.l #8,a7
    StepTrack:
    addq.w #1,d6
    TestIfFormatted:
    cmp.w [Frame::TRACKS,a6],d6
    bge AreTracksDone
    tst.w d3
    beq.w NextTrack
    AreTracksDone:
    tst.w d3
    bne.w WasWritten

    ; The boot sector.
    clr.w [a7]
    move.w d5,-[a7]
    move.l #RANDOM_SERIAL,-[a7]
    move.l d7,-[a7]
    move.w #MAKE_BOOT_SECTOR_CALL,-[a7]
    CallDiskXbios
    adda.l #12,a7
    move.w #1,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w #1,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.l [Frame::DEVICE_STATE,a6],-[a7]
    move.l d7,-[a7]
    move.w #WRITE_DISK_CALL,-[a7]
    CallDiskXbios
    adda.l #18,a7
    move.w [Frame::DRIVE,a6],[a7]

    ; The disk's parameters, as the BIOS finds them in it.
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    .if TOS_VERSION < $102
    CallGem AskBiosBusily
    .else
    CallGem AskBios
    .endif
    addq.l #2,a7
    movea.l d0,a3
    move.w #1,[a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.w #1,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.l [Frame::DEVICE_STATE,a6],-[a7]
    move.l d7,-[a7]
    move.w #WRITE_DISK_CALL,-[a7]
    CallDiskXbios
    adda.l #18,a7

    ; The root directory, in which only the disk's name can be. The memory to clear is enough for the larger of
    ; it and a table.
    move.w [Bpb::ROOT_SECTORS,a3],[a7]
    move.w [Bpb::TABLE_SECTORS,a3],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[Frame::SECTORS,a6]
    move.w [Frame::SECTORS,a6],d0
    moveq #9,d1
    asl.w d1,d0
    ext.l d0
    divs #2,d0
    move.w d0,[Frame::WORDS,a6]
    clr.w [Frame::INDEX,a6]
    bra TestIfCleared
    ClearWord:
    movea.l a4,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    clr.w [a0]
    addq.w #1,[Frame::INDEX,a6]
    TestIfCleared:
    move.w [Frame::INDEX,a6],d0
    cmp.w [Frame::WORDS,a6],d0
    blt ClearWord
    move.w #VOLUME,[DirectoryEntry::ATTRIBUTES - 1,a4]
    move.w #PACKED_NAME_BYTES,[a7]
    movea.l [DiskTexts],a0
    move.l [DiskText::LABEL * EditedText::SIZE + EditedText::TEXT,a0],-[a7]
    move.l d7,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w [Bpb::TABLE_SECTORS,a3],d0
    asl.w #1,d0
    addq.w #1,d0
    move.w d0,[Frame::INDEX,a6]
    move.w [Frame::DRIVE,a6],[a7]
    move.w [Frame::INDEX,a6],-[a7]
    move.w [Bpb::ROOT_SECTORS,a3],-[a7]
    move.l d7,-[a7]
    .if TOS_VERSION < $102
    move.w #3,-[a7]
    move.w #BIOS_SECTORS,-[a7]
    .else
    move.l #4 << 16 | 3,-[a7]
    .endif
    .if TOS_VERSION < $102
    CallGem AskBiosBusily
    .else
    CallGem AskBios
    .endif
    adda.l #12,a7
    clr.w [Frame::INDEX,a6]
    bra TestIfNamed
    ClearLetter:
    movea.l a4,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l a1,a0
    clr.w [a0]
    addq.w #1,[Frame::INDEX,a6]
    TestIfNamed:
    move.w [Frame::INDEX,a6],d0
    cmp.w [Frame::WORDS,a6],d0
    blt ClearLetter

    ; The two file allocation tables, in which the clusters with bad sectors are marked.
    move.w #$F7FF,[a4] ; the kind of disk, and the first entries' bits
    move.w #-256,[2,a4]
    clr.w [Frame::INDEX,a6]
    bra TestIfMarked
    NextMark:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    move.w [0,a5,a0.l],d0
    sub.w [Bpb::FIRST_CLUSTER,a3],d0
    ext.l d0
    divs [Bpb::CLUSTER_SECTORS,a3],d0
    addq.w #FIRST_FILE_CLUSTER,d0
    move.w d0,[Frame::CLUSTER,a6]
    move.l d7,[a7]
    move.l a3,-[a7]
    move.w #LAST_CLUSTER,-[a7]
    move.w [Frame::CLUSTER,a6],-[a7]
    CallGem MarkBadCluster
    addq.l #8,a7
    addq.w #1,[Frame::INDEX,a6]
    TestIfMarked:
    cmp.w [Frame::INDEX,a6],d4
    bgt NextMark
    move.w [Frame::DRIVE,a6],[a7]
    move.w #1,-[a7]
    move.w [Bpb::TABLE_SECTORS,a3],-[a7]
    move.l d7,-[a7]
    .if TOS_VERSION < $102
    move.w #3,-[a7]
    move.w #BIOS_SECTORS,-[a7]
    .else
    move.l #4 << 16 | 3,-[a7]
    .endif
    .if TOS_VERSION < $102
    CallGem AskBiosBusily
    .else
    CallGem AskBios
    .endif
    adda.l #12,a7
    move.w [Frame::DRIVE,a6],[a7]
    move.w [Bpb::TABLE_SECTORS,a3],-[a7]
    addq.w #1,[a7]
    move.w [Bpb::TABLE_SECTORS,a3],-[a7]
    move.l d7,-[a7]
    .if TOS_VERSION < $102
    move.w #3,-[a7]
    move.w #BIOS_SECTORS,-[a7]
    .else
    move.l #4 << 16 | 3,-[a7]
    .endif
    .if TOS_VERSION < $102
    CallGem AskBiosBusily
    .else
    CallGem AskBios
    .endif
    adda.l #12,a7
    WasWritten:
    clr.w [a7]
    CallGem ShowBusy
    tst.w d3
    bne Again
    move.l a6,[a7]
    subq.l #-Frame::FREE_BYTES,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DISK_BYTES,[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    addq.w #1,[a7]
    CallGem MeasureDisk
    addq.l #6,a7
    move.l a6,[a7]
    subq.l #-Frame::FREE_BYTES,[a7]
    move.l #FormattedAlert,-[a7]
    move.l d7,-[a7]
    CallGem FormatText
    addq.l #8,a7
    CallGem ShowDiskTitle
    move.l d7,[a7]
    move.w #1,-[a7]
    CallGem ShowAlert
    addq.l #2,a7
    Again:
    bra.w NextDisk
    Leave:
    move.l d7,[a7]
    CallGem CallMfree, CallMfree2
    move.l [DiskDialogs],[a7]
    CallGem CallMfree, CallMfree2
    move.l a5,[a7]
    CallGem CallMfree, CallMfree2
    CallGem FreeResourceAndYield
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

.if TOS_VERSION < $102

;; Shows the dialog for copying a disk until it is left. Each time it copies all tracks of nine sectors, as many at a
;; time as there is memory for, first those of one side and then those of the other. The copy gets a serial number of
;; its own.
;; In: a7 = the stack, with the return address, the address of the letters of the two drives, two texts of three bytes
;;   with the one to copy from first, and the address of the text for the line at the top of the screen
;; Uses: d0-d2, a0-a2
.proc CopyWholeDisk
    .enum Frame
        LOCALS = -$24
        TARGET_STATE = -$24
        SOURCE_STATE = -$20
        TRACKS = -$1C
        SIDES = -$1A
        BAR_WIDTH = -$14
        PASSES = -$12
        TRACKS_AT_ONCE = -$10
        FREE_BYTES = -$E
        STEP = -$A
        PASS = -8
        INDEX = -6
        BUFFER = -4
        DRIVE_TEXTS = 8
        TITLE = $C
    .endenum
    ; D3: 1 after an error. D4: the track. D5: the side. D6 and D7: the drives to write and to read. A4 and A5: the
    ; <Bpb> of their disks.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a4-a5,-[a7]
    CallGem StartDiskDialogs
    movea.l [DiskTexts],a0
    move.l [Frame::DRIVE_TEXTS,a6],[DiskText::SOURCE * EditedText::SIZE + EditedText::TEXT,a0]
    move.l [Frame::DRIVE_TEXTS,a6],d0
    addq.l #3,d0
    movea.l [DiskTexts],a1
    move.l d0,[DiskText::TARGET * EditedText::SIZE + EditedText::TEXT,a1]
    movea.l [Frame::DRIVE_TEXTS,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,d7
    add.w #-'A' & $FFFF,d7
    movea.l [Frame::DRIVE_TEXTS,a6],a0
    move.b [3,a0],d0
    ext.w d0
    move.w d0,d6
    add.w #-'A' & $FFFF,d6
    move.l a6,[a7]
    addi.l #Frame::FREE_BYTES,[a7]
    move.l a6,-[a7]
    subq.l #-Frame::BUFFER,[a7]
    CallGem TakeFreeMemory
    addq.l #4,a7
    tst.w d0
    beq.w Return
    movea.l [DiskDialogs],a0
    move.w #WorkingDialog::SOURCE_FRAME,[TARGET_FRAME_PLACE + ScreenObject::NEXT,a0]
    movea.l [DiskDialogs],a0
    move.w #WorkingDialog::SOURCE_LABEL,[WORKING_DIALOG * ScreenObject::SIZE + ScreenObject::LAST,a0]
    move.l [Frame::TITLE,a6],[DiskTitle]
    bra.w Again
    NextDisk:
    clr.w [a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    move.l [DiskDialogs],-[a7]
    addi.l #COPY_DIALOG * ScreenObject::SIZE,[a7]
    CallGem RedrawObject
    addq.l #8,a7
    movea.l [DiskDialogs],a0
    tst.w [(COPY_DIALOG + DiskCopyDialog::EXIT) * ScreenObject::SIZE + ScreenObject::STATE,a0]
    beq IsToCopy
    movea.l [DiskDialogs],a0
    clr.w [(COPY_DIALOG + DiskCopyDialog::EXIT) * ScreenObject::SIZE + ScreenObject::STATE,a0]
    bra.w Leave
    IsToCopy:
    movea.l [DiskDialogs],a0
    clr.w [(COPY_DIALOG + DiskCopyDialog::COPY) * ScreenObject::SIZE + ScreenObject::STATE,a0]
    move.w d7,[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    .if TOS_VERSION < $102
    CallGem AskBiosBusily
    .else
    CallGem AskBios
    .endif
    addq.l #2,a7
    movea.l d0,a5
    move.w d6,[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    .if TOS_VERSION < $102
    CallGem AskBiosBusily
    .else
    CallGem AskBios
    .endif
    addq.l #2,a7
    movea.l d0,a4
    clr.w [a7]
    CallGem ShowBusy
    move.l a5,d0
    beq.w Leave
    move.l a4,d0
    beq.w Leave
    move.w [Bpb::TRACKS,a5],d0
    cmp.w [Bpb::TRACKS,a4],d0
    bne IsOtherKind
    move.w [Bpb::SIDES,a5],d0
    cmp.w [Bpb::SIDES,a4],d0
    beq IsSameKind
    IsOtherKind:
    move.w d7,[a7]
    clr.w -[a7]
    CallGem ShowDiskError
    addq.l #2,a7
    bra.w Leave
    IsSameKind:
    move.w [Bpb::TRACKS,a5],[Frame::TRACKS,a6]
    move.w [Bpb::SIDES,a5],[Frame::SIDES,a6]
    movea.l [DiskDialogs],a0
    move.l [Frame::TITLE,a6],[(WORKING_DIALOG + WorkingDialog::TITLE) * ScreenObject::SIZE + ScreenObject::DETAILS,a0]
    move.w [Frame::TRACKS,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::BAR_WIDTH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::STEP,[a7]
    CallGem PrepareBars
    addq.l #8,a7
    move.w d7,[a7]
    move.w #11,-[a7]
    CallGem AskXbiosBusily
    addq.l #2,a7
    move.l d0,[Frame::SOURCE_STATE,a6]
    move.w d6,[a7]
    move.w #11,-[a7]
    CallGem AskXbiosBusily
    addq.l #2,a7
    move.l d0,[Frame::TARGET_STATE,a6]
    clr.w d3
    clr.w d5
    bra.w TestSide
    NextSide:
    movea.l [DiskDialogs],a0
    clr.w [(WORKING_DIALOG + WorkingDialog::TARGET_BAR) * ScreenObject::SIZE + ScreenObject::WIDTH,a0]
    movea.l [DiskDialogs],a0
    clr.w [(WORKING_DIALOG + WorkingDialog::SOURCE_BAR) * ScreenObject::SIZE + ScreenObject::WIDTH,a0]
    clr.w d4
    move.l #TRACK_BYTES,-[a7]
    move.l [Frame::FREE_BYTES,a6],-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.w d0,[Frame::TRACKS_AT_ONCE,a6]
    move.w [Frame::TRACKS,a6],d0
    ext.l d0
    divs [Frame::TRACKS_AT_ONCE,a6],d0
    move.w d0,[Frame::PASSES,a6]
    clr.w [Frame::PASS,a6]
    bra.w TestPass
    NextPass:
    clr.w [Frame::INDEX,a6]
    bra TestPart
    NextPart:
    move.l [Frame::TITLE,a6],[a7]
    move.w [Frame::TRACKS_AT_ONCE,a6],-[a7]
    move.w d4,-[a7]
    move.w [Frame::STEP,a6],-[a7]
    move.w d5,-[a7]
    move.w d7,-[a7]
    move.l [Frame::SOURCE_STATE,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w #READ_DISK_CALL,-[a7]
    CallGem TransferTracks
    adda.l #20,a7
    tst.w d0
    beq IsRead
    moveq #1,d3
    bra PrepareRest
    IsRead:
    move.l [Frame::TITLE,a6],[a7]
    move.w [Frame::TRACKS_AT_ONCE,a6],-[a7]
    move.w d4,-[a7]
    move.w [Frame::STEP,a6],-[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.l [Frame::TARGET_STATE,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w #WRITE_DISK_CALL,-[a7]
    CallGem TransferTracks
    adda.l #20,a7
    tst.w d0
    beq StepPart
    moveq #1,d3
    bra PrepareRest
    StepPart:
    add.w [Frame::TRACKS_AT_ONCE,a6],d4
    addq.w #1,[Frame::INDEX,a6]
    TestPart:
    move.w [Frame::INDEX,a6],d0
    cmp.w [Frame::PASSES,a6],d0
    blt NextPart
    PrepareRest:
    move.w [Frame::TRACKS,a6],d0
    ext.l d0
    divs [Frame::TRACKS_AT_ONCE,a6],d0

    ; The second pass is for the rest of the tracks, which don't fill the memory.
    swap d0
    move.w d0,[Frame::TRACKS_AT_ONCE,a6]
    move.w #1,[Frame::PASSES,a6]
    addq.w #1,[Frame::PASS,a6]
    TestPass:
    cmpi.w #2,[Frame::PASS,a6]
    bge PassesDone
    tst.w d3
    beq.w NextPass

    ; The bars become empty for the other side.
    PassesDone:
    tst.w d3
    bne StepSide
    move.w #WORKING_DIALOG + WorkingDialog::TARGET_BAR,[Frame::INDEX,a6]
    bra TestBar
    ClearBar:
    move.w [Frame::INDEX,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [DiskDialogs],d0
    movea.l d0,a0
    move.l #1 << 16 | $1100,[ScreenObject::DETAILS,a0]
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w [Frame::INDEX,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [DiskDialogs],d0
    move.l d0,-[a7]
    CallGem RedrawObject
    addq.l #8,a7
    move.w [Frame::INDEX,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [DiskDialogs],d0
    movea.l d0,a0
    move.l #1 << 16 | $11A1,[ScreenObject::DETAILS,a0]
    addq.w #WorkingDialog::SOURCE_BAR - WorkingDialog::TARGET_BAR,[Frame::INDEX,a6]
    TestBar:
    cmpi.w #WORKING_DIALOG + WorkingDialog::SOURCE_BAR + 1,[Frame::INDEX,a6]
    blt ClearBar
    StepSide:
    addq.w #1,d5
    TestSide:
    cmp.w [Frame::SIDES,a6],d5
    bge TestIfCopied
    tst.w d3
    beq.w NextSide
    TestIfCopied:
    tst.w d3
    bne CopyDone
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w d7,-[a7]
    move.l [Frame::SOURCE_STATE,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w #READ_DISK_CALL,-[a7]
    CallGem AskXbiosBusily
    adda.l #18,a7
    move.w #-1,[a7]
    move.w #-1,-[a7]

    ; The boot sector with another serial number.
    move.l #RANDOM_SERIAL,-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w #MAKE_BOOT_SECTOR_CALL,-[a7]
    CallGem AskXbiosBusily
    adda.l #12,a7
    move.w #1,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w d6,-[a7]
    move.l [Frame::TARGET_STATE,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w #WRITE_DISK_CALL,-[a7]
    CallGem AskXbiosBusily
    adda.l #18,a7
    CopyDone:
    clr.w [a7]
    CallGem ShowBusy
    Again:
    bra.w NextDisk
    Leave:
    movea.l [DiskDialogs],a0
    clr.w [TARGET_FRAME_PLACE + ScreenObject::NEXT,a0]
    movea.l [DiskDialogs],a0
    move.w #WorkingDialog::TARGET_FRAME,[WORKING_DIALOG * ScreenObject::SIZE + ScreenObject::LAST,a0]
    move.l [Frame::BUFFER,a6],[a7]
    CallGem CallMfree
    move.l [DiskDialogs],[a7]
    CallGem CallMfree
    CallGem FreeResourceAndYield
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

.else

;; Shows the dialog for copying a disk until it is left. Each time it copies all tracks of nine sectors, as many at a
;; time as there is memory for, first those of one side and then those of the other. The copy gets a serial number of
;; its own.
;; In: a7 = the stack, with the return address, the address of the letters of the two drives, two texts of three bytes
;;   with the one to copy from first, and the address of the text for the line at the top of the screen
;; Uses: d0-d2, a0-a2
.proc CopyWholeDisk
    .enum Frame
        LOCALS = -$2A
        TARGET_STATE = -$2A
        SOURCE_STATE = -$26
        TRACKS = -$22
        SIDES = -$20
        BAR_WIDTH = -$1A
        PASSES = -$18
        TRACKS_AT_ONCE = -$16
        FREE_BYTES = -$14
        NEEDS_BOOT = -$10
        STEP = -$E
        PASS = -$C
        INDEX = -$A
        BOOT_SECTOR = -8
        BUFFER = -4
        DRIVE_TEXTS = 8
        TITLE = $C
    .endenum
    ; D3: 1 after an error. D4: the track. D5: the side. D6 and D7: the drives to write and to read. A4 and A5: the
    ; <Bpb> of their disks.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a4-a5,-[a7]
    CallGem MeasureFreeMemory
    move.l d0,[Frame::FREE_BYTES,a6]
    move.l [Frame::FREE_BYTES,a6],d0
    add.l #-1024,d0
    cmp.l #TRACK_BYTES,d0
    blt.w Return
    move.l [Frame::FREE_BYTES,a6],[a7]
    addi.l #-1024,[a7]
    CallGem CallMalloc
    move.l d0,[Frame::BUFFER,a6]
    move.l #600,[a7]
    CallGem CallMalloc
    move.l d0,[Frame::BOOT_SECTOR,a6]
    tst.l [Frame::BOOT_SECTOR,a6]
    beq.w Return
    CallGem StartDiskDialogs
    movea.l [DiskTexts],a0
    move.l [Frame::DRIVE_TEXTS,a6],[DiskText::SOURCE * EditedText::SIZE + EditedText::TEXT,a0]
    move.l [Frame::DRIVE_TEXTS,a6],d0
    addq.l #3,d0
    movea.l [DiskTexts],a1
    move.l d0,[DiskText::TARGET * EditedText::SIZE + EditedText::TEXT,a1]
    movea.l [Frame::DRIVE_TEXTS,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,d7
    add.w #-'A' & $FFFF,d7
    movea.l [Frame::DRIVE_TEXTS,a6],a0
    move.b [3,a0],d0
    ext.w d0
    move.w d0,d6
    add.w #-'A' & $FFFF,d6
    movea.l [DiskDialogs],a0
    move.w #WorkingDialog::SOURCE_FRAME,[TARGET_FRAME_PLACE + ScreenObject::NEXT,a0]
    movea.l [DiskDialogs],a0
    move.w #WorkingDialog::SOURCE_LABEL,[WORKING_DIALOG * ScreenObject::SIZE + ScreenObject::LAST,a0]
    move.l [Frame::TITLE,a6],[DiskTitle]
    bra.w Again
    NextDisk:
    clr.w [a7]
    move.l #1 << 16 | 1,-[a7]
    move.l [DiskDialogs],-[a7]
    addi.l #COPY_DIALOG * ScreenObject::SIZE,[a7]
    CallGem RedrawObject
    addq.l #8,a7
    movea.l [DiskDialogs],a0
    tst.w [(COPY_DIALOG + DiskCopyDialog::EXIT) * ScreenObject::SIZE + ScreenObject::STATE,a0]
    beq IsToCopy
    movea.l [DiskDialogs],a0
    clr.w [(COPY_DIALOG + DiskCopyDialog::EXIT) * ScreenObject::SIZE + ScreenObject::STATE,a0]
    bra.w Leave
    IsToCopy:
    movea.l [DiskDialogs],a0
    clr.w [(COPY_DIALOG + DiskCopyDialog::COPY) * ScreenObject::SIZE + ScreenObject::STATE,a0]
    move.w d6,[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    movea.l d0,a4
    move.w d6,[a7]
    move.w #11,-[a7]
    CallDiskXbios
    addq.l #2,a7
    move.l d0,[Frame::TARGET_STATE,a6]
    move.w d7,[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    movea.l d0,a5
    move.w d7,[a7]
    move.w #11,-[a7]
    CallDiskXbios
    addq.l #2,a7
    move.l d0,[Frame::SOURCE_STATE,a6]
    clr.w [a7]
    CallGem ShowBusy
    move.l a5,d0
    beq.w Leave
    move.l a4,d0
    beq.w Leave
    move.w [Bpb::TRACKS,a5],d0
    cmp.w [Bpb::TRACKS,a4],d0
    bne IsOtherKind
    move.w [Bpb::SIDES,a5],d0
    cmp.w [Bpb::SIDES,a4],d0
    beq IsSameKind
    IsOtherKind:
    move.w d7,[a7]
    clr.w -[a7]
    CallGem ShowDiskError
    addq.l #2,a7
    bra.w Leave
    IsSameKind:
    move.w [Bpb::TRACKS,a5],[Frame::TRACKS,a6]
    move.w [Bpb::SIDES,a5],[Frame::SIDES,a6]
    movea.l [DiskDialogs],a0
    move.l [Frame::TITLE,a6],[(WORKING_DIALOG + WorkingDialog::TITLE) * ScreenObject::SIZE + ScreenObject::DETAILS,a0]
    move.w [Frame::TRACKS,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::BAR_WIDTH,[a7]
    move.l a6,-[a7]
    addi.l #Frame::STEP,[a7]
    CallGem PrepareBars
    addq.l #8,a7
    clr.w d3
    clr.w [Frame::NEEDS_BOOT,a6]
    clr.w d5
    bra.w TestSide
    NextSide:
    movea.l [DiskDialogs],a0
    clr.w [(WORKING_DIALOG + WorkingDialog::TARGET_BAR) * ScreenObject::SIZE + ScreenObject::WIDTH,a0]
    movea.l [DiskDialogs],a0
    clr.w [(WORKING_DIALOG + WorkingDialog::SOURCE_BAR) * ScreenObject::SIZE + ScreenObject::WIDTH,a0]
    clr.w d4
    move.l #TRACK_BYTES,-[a7]
    move.l [Frame::FREE_BYTES,a6],-[a7]
    jsr [DivideNumbers]
    addq.l #8,a7
    move.w d0,[Frame::TRACKS_AT_ONCE,a6]
    move.w [Frame::TRACKS,a6],d0
    ext.l d0
    divs [Frame::TRACKS_AT_ONCE,a6],d0
    move.w d0,[Frame::PASSES,a6]
    clr.w [Frame::PASS,a6]
    bra.w TestPass
    NextPass:
    clr.w [Frame::INDEX,a6]
    bra.w TestPart
    NextPart:
    move.l [Frame::TITLE,a6],[a7]
    move.w [Frame::TRACKS_AT_ONCE,a6],-[a7]
    move.w d4,-[a7]
    move.w [Frame::STEP,a6],-[a7]
    move.w d5,-[a7]
    move.w d7,-[a7]
    move.l [Frame::SOURCE_STATE,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w #READ_DISK_CALL,-[a7]
    CallGem TransferTracks
    adda.l #20,a7
    tst.w d0
    beq IsRead
    moveq #1,d3
    bra.w PassDone
    IsRead:
    ; With the second pass, and again with the first tracks of the other side, while the source's disk is in the drive,
    ; its boot sector is read again and gets another serial number.
    tst.w [Frame::NEEDS_BOOT,a6]
    beq Write
    move.w #1,[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    move.w d7,-[a7]
    move.l [Frame::SOURCE_STATE,a6],-[a7]
    move.l [Frame::BOOT_SECTOR,a6],-[a7]
    move.w #READ_DISK_CALL,-[a7]
    CallDiskXbios
    adda.l #18,a7
    move.w #-1,[a7]
    move.w #-1,-[a7]
    move.l #RANDOM_SERIAL,-[a7]
    move.l [Frame::BOOT_SECTOR,a6],-[a7]
    move.w #MAKE_BOOT_SECTOR_CALL,-[a7]
    CallDiskXbios
    adda.l #12,a7
    Write:
    move.l [Frame::TITLE,a6],[a7]
    move.w [Frame::TRACKS_AT_ONCE,a6],-[a7]
    move.w d4,-[a7]
    move.w [Frame::STEP,a6],-[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.l [Frame::TARGET_STATE,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w #WRITE_DISK_CALL,-[a7]
    CallGem TransferTracks
    adda.l #20,a7
    tst.w d0
    beq IsWritten
    moveq #1,d3
    bra PassDone
    IsWritten:
    tst.w [Frame::NEEDS_BOOT,a6]
    beq StepPart
    move.w #1,[a7]
    clr.l -[a7]
    move.w #1,-[a7]
    move.w d6,-[a7]
    move.l [Frame::TARGET_STATE,a6],-[a7]
    move.l [Frame::BOOT_SECTOR,a6],-[a7]
    move.w #WRITE_DISK_CALL,-[a7]
    CallDiskXbios
    adda.l #18,a7
    clr.w [Frame::NEEDS_BOOT,a6]
    StepPart:
    add.w [Frame::TRACKS_AT_ONCE,a6],d4
    addq.w #1,[Frame::INDEX,a6]
    TestPart:
    move.w [Frame::INDEX,a6],d0
    cmp.w [Frame::PASSES,a6],d0
    blt.w NextPart
    PassDone:
    tst.w d5
    bne PrepareRest
    move.w #1,[Frame::NEEDS_BOOT,a6]
    PrepareRest:
    move.w [Frame::TRACKS,a6],d0
    ext.l d0
    divs [Frame::TRACKS_AT_ONCE,a6],d0

    ; The second pass is for the rest of the tracks, which don't fill the memory.
    swap d0
    move.w d0,[Frame::TRACKS_AT_ONCE,a6]
    move.w #1,[Frame::PASSES,a6]
    addq.w #1,[Frame::PASS,a6]
    TestPass:
    cmpi.w #2,[Frame::PASS,a6]
    bge PassesDone
    tst.w d3
    beq.w NextPass

    ; The bars become empty for the other side.
    PassesDone:
    tst.w d3
    bne StepSide
    move.w #WORKING_DIALOG + WorkingDialog::TARGET_BAR,[Frame::INDEX,a6]
    bra TestBar
    ClearBar:
    move.w [Frame::INDEX,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [DiskDialogs],d0
    movea.l d0,a0
    move.l #1 << 16 | $1100,[ScreenObject::DETAILS,a0]
    clr.w [a7]
    clr.l -[a7]
    move.w [Frame::INDEX,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [DiskDialogs],d0
    move.l d0,-[a7]
    CallGem RedrawObject
    addq.l #8,a7
    move.w [Frame::INDEX,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [DiskDialogs],d0
    movea.l d0,a0
    move.l #1 << 16 | $11A1,[ScreenObject::DETAILS,a0]
    addq.w #WorkingDialog::SOURCE_BAR - WorkingDialog::TARGET_BAR,[Frame::INDEX,a6]
    TestBar:
    cmpi.w #WORKING_DIALOG + WorkingDialog::SOURCE_BAR + 1,[Frame::INDEX,a6]
    blt ClearBar
    StepSide:
    addq.w #1,d5
    TestSide:
    cmp.w [Frame::SIDES,a6],d5
    bge CopyDone
    tst.w d3
    beq.w NextSide
    CopyDone:
    clr.w [a7]
    CallGem ShowBusy
    Again:
    bra.w NextDisk
    Leave:
    movea.l [DiskDialogs],a0
    clr.w [TARGET_FRAME_PLACE + ScreenObject::NEXT,a0]
    movea.l [DiskDialogs],a0
    move.w #WorkingDialog::TARGET_FRAME,[WORKING_DIALOG * ScreenObject::SIZE + ScreenObject::LAST,a0]
    move.l [Frame::BUFFER,a6],[a7]
    CallGem CallMfree, CallMfree2
    move.l [DiskDialogs],[a7]
    CallGem CallMfree, CallMfree2
    move.l [Frame::BOOT_SECTOR,a6],[a7]
    CallGem CallMfree, CallMfree2
    CallGem FreeResourceAndYield
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

.endif

;; Shows the box for the work, with bars that have room for 80 steps of the same width.
;; In: a7 = the stack, with the return address, the addresses for the width of a track's step and for that of the whole
;;   bar, words, and the number of tracks, a word: with 40 the steps are twice as wide
;; Uses: d0-d2, a0-a2
.proc PrepareBars
    .enum Frame
        PLACE_FOR_STEP = 8
        PLACE_FOR_WIDTH = $C
        TRACKS = $10
    .endenum
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::PLACE_FOR_STEP,a6],a5
    movea.l [Frame::PLACE_FOR_WIDTH,a6],a4
    movea.l [DiskDialogs],a0
    move.w [WORKING_DIALOG * ScreenObject::SIZE + ScreenObject::X,a0],d7
    movea.l [DiskDialogs],a0
    move.w [WORKING_DIALOG * ScreenObject::SIZE + ScreenObject::Y,a0],d6
    movea.l [DiskDialogs],a0
    move.w [TARGET_FRAME_PLACE + ScreenObject::WIDTH,a0],d0
    ext.l d0
    divs #80,d0
    move.w d0,[a5]
    move.w [a5],d0
    muls #80,d0
    move.w d0,[a4]
    movea.l [DiskDialogs],a0
    move.w [a4],[TARGET_FRAME_PLACE + ScreenObject::WIDTH,a0]
    movea.l [DiskDialogs],a0
    move.w [a4],[(WORKING_DIALOG + WorkingDialog::SOURCE_FRAME) * ScreenObject::SIZE + ScreenObject::WIDTH,a0]
    clr.w [a7]
    move.w #1,-[a7]
    move.l [DiskDialogs],-[a7]
    addi.l #WORKING_DIALOG * ScreenObject::SIZE,[a7]
    CallGem RedrawObject
    addq.l #6,a7

    ; The bars are trees of their own, so they get places on the screen: D7 and D6 are those of the box.
    move.w d7,d0
    add.w [BarsX],d0
    movea.l [DiskDialogs],a1
    move.w d0,[(WORKING_DIALOG + WorkingDialog::TARGET_BAR) * ScreenObject::SIZE + ScreenObject::X,a1]
    move.w d6,d0
    add.w [BarsY],d0
    movea.l [DiskDialogs],a1
    move.w d0,[(WORKING_DIALOG + WorkingDialog::TARGET_BAR) * ScreenObject::SIZE + ScreenObject::Y,a1]
    move.w d7,d0
    movea.l [DiskDialogs],a1
    move.w [(WORKING_DIALOG + WorkingDialog::SOURCE_FRAME) * ScreenObject::SIZE + ScreenObject::X,a1],d1
    add.w d1,d0
    movea.l [DiskDialogs],a1
    move.w d0,[(WORKING_DIALOG + WorkingDialog::SOURCE_BAR) * ScreenObject::SIZE + ScreenObject::X,a1]
    move.w d6,d0
    movea.l [DiskDialogs],a1
    move.w [(WORKING_DIALOG + WorkingDialog::SOURCE_FRAME) * ScreenObject::SIZE + ScreenObject::Y,a1],d1
    add.w d1,d0
    movea.l [DiskDialogs],a1
    move.w d0,[(WORKING_DIALOG + WorkingDialog::SOURCE_BAR) * ScreenObject::SIZE + ScreenObject::Y,a1]
    cmpi.w #40,[Frame::TRACKS,a6]
    bne ShowBee
    move.w [a5],d0
    add.w d0,[a5]
    ShowBee:
    move.w #1,[a7]
    CallGem ShowBusy
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Draws a tree, and then runs it as a dialog when it is asked to.
;; In: a7 = the stack, with the return address, the tree, and three words: how many levels of it to draw, 1 to run it,
;;   and the field to type in first, as for <RunDialog>
;; Uses: d0-d2, a0-a2
.proc RedrawObject
    .enum Frame
        TREE = 8
        DEPTH = $C
        RUNS = $E
        FIELD = $10
    .endenum
    link a6,#-4

    ; The place of the first dialog with 8 dots around it: all have the same.
    movea.l [DiskDialogs],a0
    move.w [ScreenObject::HEIGHT,a0],[a7]
    addi.w #16,[a7]
    movea.l [DiskDialogs],a0
    move.w [ScreenObject::WIDTH,a0],-[a7]
    addi.w #16,[a7]
    movea.l [DiskDialogs],a0
    move.w [ScreenObject::Y,a0],-[a7]
    subq.w #8,[a7]
    movea.l [DiskDialogs],a0
    move.w [ScreenObject::X,a0],-[a7]
    subq.w #8,[a7]
    move.w [Frame::DEPTH,a6],-[a7]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    tst.w [Frame::RUNS,a6]
    beq Return
    move.w [Frame::FIELD,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialog
    addq.l #4,a7
    Return:
    ReturnGem 0
.endproc

;; Reads or writes tracks of nine sectors one by one, and moves the bar on. After a write it reads the track again, into
;; the same memory. An error is shown and ends it.
;; In: a7 = the stack, with the return address, <READ_DISK_CALL> or <WRITE_DISK_CALL>, a word, the address in memory,
;;   what the XBIOS wants of the drive, two longs, and five words: the drive, the side, the width of a track in the bar,
;;   the first track, and the number of tracks. The address of the line's text, which comes after them, isn't used.
;; Out: d0 = 0, or the error. A fault: without tracks to copy it is what the caller has in D4, so <CopyWholeDisk> ends
;;   after the first side when its tracks fill the memory a whole number of times.
;; Uses: d1-d2, a0-a2
.proc TransferTracks
    .enum Frame
        CALL = 8
        BUFFER = $A
        DEVICE_STATE = $E
        DRIVE = $12
        SIDE = $14
        STEP = $16
        FIRST = $18
        COUNT = $1A
    .endenum
    ; D7: the address in memory. D6: the track. D5: the bar, and D3: its address. D4: the answer.
    link a6,#0
    movem.l d2-d7,-[a7]
    move.l [Frame::BUFFER,a6],d7
    move.w [Frame::FIRST,a6],d6
    bra.w TestTrack
    NextTrack:
    moveq #WORKING_DIALOG + WorkingDialog::SOURCE_BAR,d5
    cmpi.w #WRITE_DISK_CALL,[Frame::CALL,a6]
    bne HasBar
    moveq #WORKING_DIALOG + WorkingDialog::TARGET_BAR,d5
    HasBar:
    move.w [Frame::STEP,a6],d0
    move.w d5,d1
    muls #ScreenObject::SIZE,d1
    add.l [DiskDialogs],d1
    movea.l d1,a1
    add.w d0,[ScreenObject::WIDTH,a1]
    move.w d5,d0
    muls #ScreenObject::SIZE,d0
    move.l d0,d3
    add.l [DiskDialogs],d3
    clr.w [a7]
    .if TOS_VERSION < $102
    clr.w -[a7]
    clr.w -[a7]
    .else
    clr.l -[a7]
    .endif
    move.l d3,-[a7]
    CallGem RedrawObject
    addq.l #8,a7
    move.w #SECTORS_IN_TRACK,[a7]
    move.w [Frame::SIDE,a6],-[a7]
    move.w d6,-[a7]
    move.w #1,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.l [Frame::DEVICE_STATE,a6],-[a7]
    move.l d7,-[a7]
    move.w [Frame::CALL,a6],-[a7]
    CallDiskXbios
    adda.l #18,a7
    move.w d0,d4
    cmpi.w #WRITE_DISK_CALL,[Frame::CALL,a6]
    bne TestError
    tst.w d4
    bne TestError
    move.w #SECTORS_IN_TRACK,[a7]
    move.w [Frame::SIDE,a6],-[a7]
    move.w d6,-[a7]
    move.w #1,-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.l [Frame::DEVICE_STATE,a6],-[a7]
    move.l d7,-[a7]
    move.w #READ_DISK_CALL,-[a7]
    CallDiskXbios
    adda.l #18,a7
    move.w d0,d4
    TestError:
    tst.w d4
    beq IsDone
    move.w [Frame::DRIVE,a6],[a7]
    move.w d4,-[a7]
    CallGem ShowDiskError
    addq.l #2,a7
    bra Return
    IsDone:
    add.l #TRACK_BYTES,d7
    addq.w #1,d6
    TestTrack:
    move.w [Frame::COUNT,a6],d0
    add.w [Frame::FIRST,a6],d0
    cmp.w d0,d6
    blt.w NextTrack
    Return:
    move.w d4,d0
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

.if TOS_VERSION < $102

;; Takes the largest free piece of memory for copying a disk.
;; In: a7 = the stack, with the return address and the addresses for the memory's address and its bytes, longs
;; Out: d0 = 1, or 0 when it has fewer bytes than a track of 9 sectors
;; Uses: d1-d2, a0-a2
.proc TakeFreeMemory
    .enum Frame
        PLACE_FOR_ADDRESS = 8
        PLACE_FOR_BYTES = $C
    .endenum
    link a6,#-4
    CallGem MeasureFreeMemory
    move.l d0,-[a7]
    movea.l [Frame::PLACE_FOR_BYTES,a6],a0
    move.l [a7]+,[a0]
    movea.l [Frame::PLACE_FOR_BYTES,a6],a0
    cmpi.l #TRACK_BYTES,[a0]
    bge TakeIt
    clr.w d0
    bra Return
    TakeIt:
    movea.l [Frame::PLACE_FOR_BYTES,a6],a0
    move.l [a0],[a7]
    CallGem CallMalloc
    move.l d0,-[a7]
    movea.l [Frame::PLACE_FOR_ADDRESS,a6],a0
    move.l [a7]+,[a0]
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

.endif

.if TOS_VERSION < $102

;; Shows an alert for an error while a disk is formatted or copied.
;; In: a7 = the stack, with the return address, a word, an error of the BIOS, which is negative, 0 when the two disks
;;   aren't of the same kind, or 1 for all else, and the drive, a word
;; Uses: d0-d2, a0-a2
.proc ShowDiskError
    .enum Frame
        ERROR = 8
        DRIVE = $A
    .endenum
    link a6,#-4
    CallGem ShowDiskTitle
    clr.w [a7]
    CallGem ShowBusy
    tst.w [Frame::ERROR,a6]
    bge IsNoBiosError
    move.w [Frame::DRIVE,a6],[a7]
    move.w [Frame::ERROR,a6],-[a7]
    CallGem ShowCriticalError
    addq.l #2,a7
    bra Return
    IsNoBiosError:
    tst.w [Frame::ERROR,a6]
    beq IsOtherKind
    move.l #CopyErrorAlert,[a7]
    move.w #1,-[a7]
    CallGem ShowAlert
    addq.l #2,a7
    bra Return
    IsOtherKind:
    move.l #OtherKindAlert,[a7]
    move.w #1,-[a7]
    CallGem ShowAlert
    addq.l #2,a7
    Return:
    ReturnGem 0
.endproc

.else

;; Shows an alert for an error while a disk is formatted or copied.
;; In: a7 = the stack, with the return address, a word, an error of the BIOS, which is negative, 0 when the two disks
;;   aren't of the same kind, or 1 for all else, and the drive, a word
;; Uses: d0-d2, a0-a2
.proc ShowDiskError
    .enum Frame
        ERROR = 8
        DRIVE = $A
    .endenum
    link a6,#-4
    CallGem ShowDiskTitle
    clr.w [a7]
    CallGem ShowBusy
    tst.w [Frame::ERROR,a6]
    bge IsNoBiosError
    move.l [Frame::ERROR,a6],-[a7]
    CallGem ShowCriticalError
    addq.l #4,a7
    bra Return
    IsNoBiosError:
    tst.w [Frame::ERROR,a6]
    beq IsOtherKind
    move.l #CopyErrorAlert,[a7]
    move.w #1,-[a7]
    CallGem ShowAlert
    addq.l #2,a7
    bra Return
    IsOtherKind:
    move.l #OtherKindAlert,[a7]
    move.w #1,-[a7]
    CallGem ShowAlert
    addq.l #2,a7
    Return:
    ReturnGem 0
.endproc

.endif

;; Marks a cluster in a file allocation table, so that no file gets it. The mark is that of a file's last cluster.
;; In: a7 = the stack, with the return address, the cluster and the mark, two words, the address of the disk's <Bpb>,
;;   and the table's address. The mark isn't used: it is always $FFFF or $FFF.
;; Uses: d0-d2, a0-a2
.proc MarkBadCluster
    .enum Frame
        LOCALS = -$10
        OFFSET = -$C
        KEPT_BITS = -8
        ADDRESS = -6
        ENTRY = -2
        CLUSTER = 8
        BITS = $A
        PARAMETERS = $C
        TABLE = $10
    .endenum
    link a6,#Frame::LOCALS
    movea.l [Frame::PARAMETERS,a6],a0
    btst #0,[Bpb::FLAGS + 1,a0]
    beq Has12Bits
    move.w [Frame::CLUSTER,a6],d0
    asl.w #1,d0
    ext.l d0
    move.l d0,[Frame::OFFSET,a6]
    movea.l [Frame::TABLE,a6],a0
    adda.l [Frame::OFFSET,a6],a0
    move.w #-1,[a0]
    bra.w Return
    Has12Bits:
    move.w [Frame::CLUSTER,a6],d0
    asr.w #1,d0
    add.w [Frame::CLUSTER,a6],d0
    ext.l d0
    move.l d0,[Frame::OFFSET,a6]
    move.w #$FFF,[Frame::BITS,a6]
    btst #0,[Frame::CLUSTER + 1,a6]
    beq IsEven
    move.w #-16,[Frame::BITS,a6]
    move.w #$F,[Frame::KEPT_BITS,a6]
    bra HasBits
    IsEven:
    move.w #$F000,[Frame::KEPT_BITS,a6]
    HasBits:
    move.l [Frame::TABLE,a6],d0
    add.l [Frame::OFFSET,a6],d0
    move.l d0,[Frame::ADDRESS,a6]
    movea.l [Frame::ADDRESS,a6],a0
    move.b [a0],[Frame::ENTRY,a6]
    movea.l [Frame::ADDRESS,a6],a0
    move.b [1,a0],[Frame::ENTRY + 1,a6]
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    CallGem SwapTableBytes
    move.w [Frame::ENTRY,a6],d0
    and.w [Frame::KEPT_BITS,a6],d0
    or.w [Frame::BITS,a6],d0
    move.w d0,[Frame::ENTRY,a6]
    move.l a6,[a7]
    subq.l #-Frame::ENTRY,[a7]
    CallGem SwapTableBytes
    movea.l [Frame::ADDRESS,a6],a0
    move.b [Frame::ENTRY,a6],[a0]
    movea.l [Frame::ADDRESS,a6],a0
    move.b [Frame::ENTRY + 1,a6],[1,a0]
    Return:
    ReturnGem 0
.endproc

;; Shows <DiskTitle> in the line at the top of the screen.
;; Uses: d0-d2, a0-a2
.proc ShowDiskTitle
    link a6,#-4
    move.w #1,[a7]
    clr.w -[a7]
    move.l [DiskTitle],-[a7]
    CallGem DrawTitleObject
    addq.l #6,a7
    ReturnGem 0
.endproc

.if TOS_VERSION < $102

;; Calls the XBIOS for <FormatWholeDisk>, <CopyWholeDisk> and <TransferTracks>, and then sets the mouse pointer to the
;; busy bee again, which also lets other processes run.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
.proc AskXbiosBusily
    move.l [a7]+,[BusyXbiosReturn]
    trap #14
    move.l d0,-[a7]
    move.l #0,-[a7]
    move.w #2,-[a7]
    jsr [SetMouseShapeAndYield]
    addq.w #6,a7
    move.l [a7]+,d0
    move.l [BusyXbiosReturn],-[a7]
    rts
.endproc

;; Calls the BIOS, in the same way.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
.proc AskBiosBusily
    move.l [a7]+,[BusyBiosReturn]
    trap #13
    move.l d0,-[a7]
    move.l #0,-[a7]
    move.w #2,-[a7]
    jsr [SetMouseShapeAndYield]
    addq.w #6,a7
    move.l [a7]+,d0
    move.l [BusyBiosReturn],-[a7]
    rts
.endproc

.endif

;; Swaps the bytes of a word in memory.
;; In: a7 = the stack, with the return address and the word's address
;; Uses: d0, a0
.proc SwapTableBytes
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#0
    movea.l [Frame::ADDRESS,a6],a0
    move.w [a0],d0
    ror.w #8,d0
    move.w d0,[a0]
    unlk a6
    rts
.endproc
