; retrocore: style=strict
;; TOS 2.05 AND 2.06: HOW THE DESKTOP FORMATS AND COPIES DISKS
;;
;; The dialog <DesktopTree::FORMAT>, formatting a disk, and copying one to another. Tos.asm describes the system as a
;; whole.

;; Shows the dialog for formatting and copying disks, and does it.
;; In: a7 = the stack, with the return address, the address of the drive's letter, and 0 to format or 1 to copy, a word
.proc RunDiskDialog
    .enum Frame
        LOCALS = -$A
        CONTROLLER = -$A
        IS_DONE = -6
        FIELD = -4
        INDEX = -2
        DRIVE = 8
        ACTION = $C
    .endenum
    ; D7: the object that has ended the dialog, and at first whether the drive is A. D6: the width of the two bars that
    ; show the progress, which becomes a multiple of the 80 tracks. A5: the address of the letter of the drive to copy
    ; to. A4: the dialog's tree.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a4-a5,-[a7]
    move.w #DesktopTree::FORMAT,[a7]
    CallGem GetTree

    ; The choice of high density is there when the floppy controller can do it.
    movea.l d0,a4
    move.w #ObjectFlag::HIDDEN,[FormatDialog::HIGH_DENSITY * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    move.l a6,[a7]
    addi.l #Frame::CONTROLLER,[a7]
    .if TOS_VERSION >= $206
    move.l #COOKIE_FLOPPIES,-[a7]
    .else
    move.l #COOKIE_SWITCHES,-[a7]
    .endif
    CallGem FindCookie
    addq.l #4,a7
    tst.w d0
    .if TOS_VERSION >= $206
    beq ForgetHighDensity
    .else
    beq SetWidth
    .endif
    .if TOS_VERSION >= $206
    move.l [Frame::CONTROLLER,a6],d0
    and.l #$FF000000,d0
    beq NoHighDensity
    .else
    btst #FLOPPY_SWITCH_BIT,[Frame::CONTROLLER + 3,a6]
    bne SetWidth
    .endif
    move.w #GROUP_BUTTON,[FormatDialog::HIGH_DENSITY * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    .if TOS_VERSION >= $206
    bra HighDensityDone
    NoHighDensity:
    bra ForgetHighDensity
    HighDensityDone:
    bra SetWidth
    ForgetHighDensity:
    btst #0,[FormatDialog::HIGH_DENSITY * ScreenObject::SIZE + ScreenObject::STATE + 1,a4] ; <ObjectState::SELECTED>
    beq SetWidth
    clr.w [FormatDialog::HIGH_DENSITY * ScreenObject::SIZE + ScreenObject::STATE,a4]
    move.w #ObjectState::SELECTED,[FormatDialog::DOUBLE * ScreenObject::SIZE + ScreenObject::STATE,a4]
    .endif
    SetWidth:
    lea [FormatDialog::TARGET * ScreenObject::SIZE + ScreenObject::DETAILS,a4],a5
    move.w [FormatDialog::PROGRESS_A * ScreenObject::SIZE + ScreenObject::WIDTH,a4],d6
    move.w d6,d0
    ext.l d0
    divs #FORMATTED_TRACKS,d0
    move.w d0,[BarStep]
    move.w [BarStep],d6
    move.w d6,d0
    muls #FORMATTED_TRACKS,d0
    move.w d0,d6
    move.w d0,[BarWidth]
    move.w d6,[FormatDialog::PROGRESS_A * ScreenObject::SIZE + ScreenObject::WIDTH,a4]
    move.w d6,[FormatDialog::PROGRESS_B * ScreenObject::SIZE + ScreenObject::WIDTH,a4]
    clr.w [Frame::INDEX,a6]
    bra TestButtons
    ClearButton:
    movea.l a4,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a1
    adda.l #FormatButtons,a1
    move.w [a1],d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [ScreenObject::STATE,a0]
    addq.w #1,[Frame::INDEX,a6]
    TestButtons:
    cmpi.w #7,[Frame::INDEX,a6]
    blt ClearButton

    ; The name for the disk is empty. The drive that was given becomes the one to format, or the one to copy from.
    move.l #NoLabel,[a7]
    move.w #FormatDialog::LABEL,-[a7]
    move.l a4,-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    move.w #ObjectFlag::HIDDEN,[FormatDialog::FORMAT_CHOICES * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    move.w #ObjectFlag::HIDDEN,[FormatDialog::COPY_CHOICES * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    movea.l [Frame::DRIVE,a6],a0
    cmpi.b #'A',[a0]
    beq IsDriveA
    clr.w d0
    bra SetIsDriveA
    IsDriveA:
    moveq #1,d0
    SetIsDriveA:
    move.w d0,d7
    cmpi.w #1,[Frame::ACTION,a6]
    bne StartWithFormat
    movea.l a4,a0
    tst.w d7
    beq FormatA
    moveq #FormatDialog::FORMAT_B,d1
    bra SetFormatDrive
    FormatA:
    moveq #FormatDialog::FORMAT_A,d1
    SetFormatDrive:
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #1,[ScreenObject::STATE,a0]
    movea.l a4,a0
    tst.w d7
    beq FromB
    moveq #FormatDialog::FROM_A,d1
    bra SetSource
    FromB:
    moveq #FormatDialog::FROM_B,d1
    SetSource:
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #1,[ScreenObject::STATE,a0]
    tst.w d7
    beq LetterA
    moveq #'B',d0
    bra SetLetter
    LetterA:
    moveq #'A',d0
    SetLetter:
    move.b d0,[a5]
    move.w #ObjectState::SELECTED,[FormatDialog::COPY * ScreenObject::SIZE + ScreenObject::STATE,a4]
    moveq #FormatDialog::COPY,d7
    bra ShowIt
    StartWithFormat:
    movea.l a4,a0
    tst.w d7
    beq FromA
    moveq #FormatDialog::FROM_B,d1
    bra SetSource2
    FromA:
    moveq #FormatDialog::FROM_A,d1
    SetSource2:
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #1,[ScreenObject::STATE,a0]
    tst.w d7
    beq LetterB
    moveq #'A',d0
    bra SetLetter2
    LetterB:
    moveq #'B',d0
    SetLetter2:
    move.b d0,[a5]
    movea.l a4,a0
    tst.w d7
    beq FormatB
    moveq #FormatDialog::FORMAT_A,d1
    bra SetFormatDrive2
    FormatB:
    moveq #FormatDialog::FORMAT_B,d1
    SetFormatDrive2:
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #1,[ScreenObject::STATE,a0]
    move.w #ObjectState::SELECTED,[FormatDialog::FORMAT * ScreenObject::SIZE + ScreenObject::STATE,a4]
    moveq #FormatDialog::FORMAT,d7
    ShowIt:
    move.w #DesktopTree::FORMAT,[a7]
    CallGem ShowDialog
    clr.w [Frame::IS_DONE,a6]
    bra.w GoOn
    NextChoice:
    move.w d7,d0
    bra.w Choose

    ; The choices for a copy go, and those for formatting come, or the other way round.
    ToFormat:
    move.w #FormatDialog::COPY_CHOICES,[a7]
    move.l a4,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.w #ObjectFlag::HIDDEN,[FormatDialog::COPY_CHOICES * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    clr.w [FormatDialog::FORMAT_CHOICES * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    move.w #FormatDialog::FORMAT_CHOICES,[a7]
    move.l a4,-[a7]
    CallNear DrawObjectNow
    addq.l #4,a7
    clr.w [Frame::FIELD,a6]
    bra.w RunIt
    ToCopy:
    move.w #FormatDialog::FORMAT_CHOICES,[a7]
    move.l a4,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.w #ObjectFlag::HIDDEN,[FormatDialog::FORMAT_CHOICES * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    clr.w [FormatDialog::COPY_CHOICES * ScreenObject::SIZE + ScreenObject::FLAGS,a4]
    move.w #FormatDialog::COPY_CHOICES,[a7]
    move.l a4,-[a7]
    CallNear DrawObjectNow
    addq.l #4,a7
    move.w #-1,[Frame::FIELD,a6]
    bra.w RunIt
    NewSource:
    cmp.w #FormatDialog::FROM_A,d7
    bne IsLetterA
    moveq #'B',d0
    bra ShowLetter
    IsLetterA:
    moveq #'A',d0
    ShowLetter:
    move.b d0,[a5]
    move.w #FormatDialog::TARGET,[a7]
    move.l a4,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    bra.w RunIt
    OnCancel:
    move.w #DesktopTree::FORMAT,[a7]
    CallGem HideDialog
    tst.w [Frame::IS_DONE,a6]
    beq CancelDone
    move.w #1,[a7]
    clr.w -[a7]
    move.l #DriveLetterA,-[a7]
    CallGem RenewWindows
    addq.l #6,a7
    move.w #1,[a7]
    clr.w -[a7]
    move.l #DriveLetterB,-[a7]
    CallGem RenewWindows
    addq.l #6,a7
    CancelDone:
    bra.w Return

    ; The bars start with nothing, and are whole again at the end.
    OnOk:
    move.w #1,[a7]
    CallGem ShowBusy
    clr.w [FormatDialog::PROGRESS_A * ScreenObject::SIZE + ScreenObject::WIDTH,a4]
    clr.w [FormatDialog::PROGRESS_B * ScreenObject::SIZE + ScreenObject::WIDTH,a4]
    move.w #1,[Frame::IS_DONE,a6]
    btst #0,[FormatDialog::FORMAT * ScreenObject::SIZE + ScreenObject::STATE + 1,a4] ; <ObjectState::SELECTED>
    beq Copy
    move.l a4,[a7]
    CallNear FormatWholeDisk
    move.w d0,d7
    bra ShowBars
    Copy:
    move.l a4,[a7]
    CallNear CopyWholeDisk
    moveq #1,d7
    ShowBars:
    move.w d6,[FormatDialog::PROGRESS_A * ScreenObject::SIZE + ScreenObject::WIDTH,a4]
    move.w d6,[FormatDialog::PROGRESS_B * ScreenObject::SIZE + ScreenObject::WIDTH,a4]
    clr.w [FormatDialog::OK * ScreenObject::SIZE + ScreenObject::STATE,a4]
    move.w #FormatDialog::PROGRESS_A,[a7]
    move.l a4,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.w #FormatDialog::PROGRESS_B,[a7]
    move.l a4,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    move.w #FormatDialog::OK,[a7]
    move.l a4,-[a7]
    CallGem DrawPart
    addq.l #4,a7
    clr.w [a7]
    CallGem ShowBusy

    ; When a disk was formatted and the user wants no other one, the dialog goes, as with the button to cancel. After an
    ; error, and always after a copy, it stays.
    tst.w d7
    bne TryAgain
    moveq #FormatDialog::CANCEL,d7
    bra.w NextChoice
    TryAgain:
    bra RunIt
    Choose:
    ext.l d0
    movea.l #FormatKeys,a0
    moveq #6,d1
    NextCase:
    cmp.l [a0]+,d0
    dbeq d1,NextCase
    movea.l [$18,a0],a0
    jmp [a0]
    RunIt:
    move.w [Frame::FIELD,a6],[a7]
    move.l a4,-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7
    move.w d0,d7
    and.w #$7FFF,d7
    GoOn:
    bra.w NextChoice
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Formats a floppy disk as the dialog says, and tells how much room it has.
;; In: a7 = the stack, with the return address, the address of the dialog's tree
;; Out: d0 = 0 when it is done and the user chose `Quit`, or not 0 after an error or for `Continue`, to format another
;;   disk
.proc FormatWholeDisk
    .enum Frame
        LOCALS = -$58
        ORDER = -$58
        TRACK_SECTORS = -$54
        FREE = -$52
        ENTRY = -$42
        NAME = -$34
        PARAMETERS = -$26
        CLUSTER = -$22
        SIDES = -$20
        TRACKS = -$1E
        SKEW = -$1C
        SKEW_STEP = -$1A
        SIDE = -$16
        DISK_KIND = -$14
        SECTORS = -$12
        WORDS = -$10
        DRIVE = -$E
        TREE = 8
    .endenum
    ; D7: how many bad sectors there are. D6: what the last call has answered, not 0 after an error. D5: an index. D4:
    ; the track. A5 and A3: the address of a buffer. A4: the address of the list of the bad sectors, a word each.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a3-a5,-[a7]
    move.l #DISK_BUFFER,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasBuffer
    NoMemory:
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    moveq #1,d0
    bra.w Return
    HasBuffer:
    movea.l a5,a3
    move.l #DISK_BUFFER,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a4
    move.l a4,d0
    bne HasBuffers
    move.l a5,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    bra NoMemory

    ; The sides and the density, as the dialog has them: 9 sectors on two sides at first.
    HasBuffers:
    move.w #FORMATTED_TRACKS,[Frame::TRACKS,a6]
    move.w #SECTORS_IN_TRACK,[Frame::TRACK_SECTORS,a6]
    move.w #2,[Frame::SIDES,a6]
    move.w #3,[Frame::DISK_KIND,a6]
    move.l #SectorOrder,[Frame::ORDER,a6]
    movea.l [Frame::TREE,a6],a0
    btst #0,[FormatDialog::SINGLE * ScreenObject::SIZE + ScreenObject::STATE + 1,a0]
    beq TestDensity
    move.w #1,[Frame::SIDES,a6]
    move.w #2,[Frame::DISK_KIND,a6]
    bra TestDrive
    TestDensity:
    movea.l [Frame::TREE,a6],a0
    btst #0,[FormatDialog::HIGH_DENSITY * ScreenObject::SIZE + ScreenObject::STATE + 1,a0]
    beq TestDrive
    move.w #$12,[Frame::TRACK_SECTORS,a6]
    move.w #4,[Frame::DISK_KIND,a6]
    move.l #HighDensityOrder,[Frame::ORDER,a6]
    TestDrive:
    movea.l [Frame::TREE,a6],a0
    btst #0,[FormatDialog::FORMAT_A * ScreenObject::SIZE + ScreenObject::STATE + 1,a0]
    beq IsDriveB
    clr.w d0
    bra SetDrive
    IsDriveB:
    moveq #1,d0
    SetDrive:
    move.w d0,[Frame::DRIVE,a6]
    clr.w d6
    clr.w d7
    cmpi.w #1,[Frame::SIDES,a6]
    beq ThreePlaces

    ; The shift depends on the disk's kind.
    cmpi.w #4,[Frame::DISK_KIND,a6]
    bne TwoSides
    ThreePlaces:
    moveq #3,d0
    bra SetSkew
    TwoSides:
    moveq #2,d0
    SetSkew:
    move.w d0,[Frame::SKEW_STEP,a6]
    clr.w [Frame::SKEW,a6]
    clr.w d4
    bra.w TestTracks
    NextTrack:
    clr.w [Frame::SIDE,a6]
    bra.w TestSides

    ; On each side every sector comes two places later than on the one before, or three on a disk with one side or with
    ; high density, so that the next sector comes by when the head has moved.
    NextSide:
    move.w [Frame::SKEW_STEP,a6],d0
    sub.w d0,[Frame::SKEW,a6]
    tst.w [Frame::SKEW,a6]
    bge FormatSide
    move.w [Frame::TRACK_SECTORS,a6],d0
    add.w d0,[Frame::SKEW,a6]
    FormatSide:
    move.w #-$1A1B,[a7]
    move.l #GEM_MAGIC,-[a7]
    move.w #-1,-[a7]
    move.w [Frame::SIDE,a6],-[a7]
    move.w d4,-[a7]
    move.w [Frame::TRACK_SECTORS,a6],-[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    move.w [Frame::SKEW,a6],d0
    asl.w #1,d0
    ext.l d0
    add.l [Frame::ORDER,a6],d0
    move.l d0,-[a7]
    move.l a5,-[a7]
    move.w #FORMAT_TRACK_CALL,-[a7]
    CallGem AskXbios
    adda.l #24,a7
    move.w d0,d6
    cmp.w #ERROR_BAD_SECTORS,d6
    bne TestIfWrong
    cmp.w #2,d4
    blt TooBad
    move.w d7,d0
    add.w [Frame::TRACK_SECTORS,a6],d0
    cmp.w #MOST_BAD_SECTORS,d0
    blt KeepBad

    ; On the first two tracks, where the tables are, and once there are 7 bad sectors, the bad ones aren't kept: the
    ; side has to be formatted again, or it ends here. With 18 sectors on a track that is so for every bad sector.
    TooBad:
    move.w #DesktopText::FORMAT_FAILED,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    beq FormatSide
    moveq #1,d6
    bra TrackDone
    bra TestIfWrong
    KeepBad:
    clr.w d5
    bra TestBad
    NextBad:
    move.w d4,d0
    muls [Frame::SIDES,a6],d0
    muls [Frame::TRACK_SECTORS,a6],d0
    movea.w d5,a1
    adda.l a1,a1
    move.w [0,a3,a1.l],d1
    add.w d1,d0
    move.w [Frame::SIDE,a6],d1
    muls [Frame::TRACK_SECTORS,a6],d1
    add.w d1,d0
    subq.w #1,d0
    movea.l a4,a1
    movea.w d7,a2
    adda.l a2,a2
    adda.l a2,a1
    move.w d0,[a1]
    clr.w d6
    addq.w #1,d5
    addq.w #1,d7
    TestBad:
    movea.w d5,a0
    adda.l a0,a0
    tst.w [0,a3,a0.l]
    bne NextBad
    TestIfWrong:
    tst.w d6
    beq SideDone
    move.w #DesktopText::FORMAT_FAILED,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    beq.w FormatSide
    SideDone:
    addq.w #1,[Frame::SIDE,a6]
    TestSides:
    move.w [Frame::SIDE,a6],d0
    cmp.w [Frame::SIDES,a6],d0
    bge TrackDone
    tst.w d6
    beq.w NextSide
    TrackDone:
    move.w [Frame::DRIVE,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear MoveBar
    addq.l #4,a7
    addq.w #1,d4
    TestTracks:
    cmp.w [Frame::TRACKS,a6],d4
    bge FormatDone
    tst.w d6
    beq.w NextTrack
    FormatDone:
    tst.w d6
    bne.w WasWritten

    ; The boot sector.
    clr.w [a7]
    move.w [Frame::DISK_KIND,a6],-[a7]
    move.l #RANDOM_SERIAL,-[a7]
    move.l a5,-[a7]
    move.w #MAKE_BOOT_SECTOR_CALL,-[a7]
    CallGem AskXbios
    adda.l #12,a7
    move.b #$E9,[a5]
    move.w [Frame::DRIVE,a6],[a7]
    move.l #1 << 16,-[a7]
    move.l a5,-[a7]
    move.w #WRITE_ANY_DISK,-[a7]
    CallNear TransferOrAsk
    adda.l #10,a7
    move.w d0,d6
    bne.w WasWritten

    ; The disk's parameters, as the BIOS finds them in it.
    move.w [Frame::DRIVE,a6],[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    move.l d0,[Frame::PARAMETERS,a6]
    move.w [Frame::DRIVE,a6],[a7]
    move.l #1 << 16,-[a7]
    move.l a5,-[a7]
    move.w #WRITE_ANY_DISK,-[a7]
    CallNear TransferOrAsk
    adda.l #10,a7
    move.w d0,d6
    bne.w WasWritten
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::ROOT_SECTORS,a0],[a7]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::TABLE_SECTORS,a0],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    move.w d0,[Frame::SECTORS,a6]
    move.w [Frame::SECTORS,a6],d0
    moveq #9,d1
    asl.w d1,d0
    ext.l d0
    divs #2,d0
    move.w d0,[Frame::WORDS,a6]
    clr.w d5
    bra TestIfCleared
    ClearWord:
    movea.l a3,a0
    movea.w d5,a1
    adda.l a1,a1
    adda.l a1,a0
    clr.w [a0]
    addq.w #1,d5
    TestIfCleared:
    cmp.w [Frame::WORDS,a6],d5
    blt ClearWord
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    movea.l [Frame::TREE,a6],a0
    movea.l [FormatDialog::LABEL * ScreenObject::SIZE + ScreenObject::DETAILS,a0],a0
    move.l [a0],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    tst.b [Frame::NAME,a6]
    beq WriteRoot
    move.l a6,[a7]
    addi.l #Frame::ENTRY,[a7]
    move.w #' ',-[a7]
    move.w #$B,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    clr.w d5
    bra TestLetters
    CopyLetter:
    movea.w d5,a0
    adda.l a6,a0
    movea.w d5,a1
    adda.l a6,a1
    move.b [Frame::NAME,a1],[Frame::ENTRY,a0]
    addq.w #1,d5
    TestLetters:
    tst.b [Frame::NAME,a6,d5.w]
    bne CopyLetter
    move.w #11,[a7]
    move.l a6,-[a7]
    addi.l #Frame::ENTRY,[a7]
    move.l a5,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    ori.w #8,[DirectoryEntry::ATTRIBUTES - 1,a3]
    WriteRoot:
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::TABLE_SECTORS,a0],d5
    asl.w #1,d5
    addq.w #1,d5
    move.w [Frame::DRIVE,a6],[a7]
    move.w d5,-[a7]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::ROOT_SECTORS,a0],-[a7]
    move.l a5,-[a7]
    move.w #WRITE_ANY_DISK,-[a7]
    CallNear TransferOrAsk
    adda.l #10,a7
    move.w d0,d6
    bne.w WasWritten
    clr.w d5
    bra TestIfCleared2
    ClearWord2:
    movea.l a3,a0
    movea.w d5,a1
    adda.l a1,a1
    adda.l a1,a0
    clr.w [a0]
    addq.w #1,d5
    TestIfCleared2:
    cmp.w [Frame::WORDS,a6],d5
    blt ClearWord2

    ; The two file allocation tables, in which the clusters with bad sectors are marked.
    move.w #-$601,[a3]
    move.w #-$100,[2,a3]
    clr.w d5
    bra TestIfMarked
    MarkBad:
    movea.w d5,a0
    adda.l a0,a0
    move.w [0,a4,a0.l],d0
    movea.l [Frame::PARAMETERS,a6],a1
    move.w [Bpb::FIRST_CLUSTER,a1],d1
    sub.w d1,d0
    ext.l d0
    movea.l [Frame::PARAMETERS,a6],a1
    divs [Bpb::CLUSTER_SECTORS,a1],d0
    addq.w #2,d0
    move.w d0,[Frame::CLUSTER,a6]
    move.l a3,[a7]
    move.w [Frame::CLUSTER,a6],-[a7]
    CallNear MarkBadCluster
    addq.l #2,a7
    addq.w #1,d5
    TestIfMarked:
    cmp.w d7,d5
    blt MarkBad
    move.w [Frame::DRIVE,a6],[a7]
    move.w #1,-[a7]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::TABLE_SECTORS,a0],-[a7]
    move.l a3,-[a7]
    move.w #WRITE_ANY_DISK,-[a7]
    CallNear TransferOrAsk
    adda.l #10,a7
    move.w d0,d6
    bne WasWritten
    move.w [Frame::DRIVE,a6],[a7]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::TABLE_SECTORS,a0],-[a7]
    addq.w #1,[a7]
    movea.l [Frame::PARAMETERS,a6],a0
    move.w [Bpb::TABLE_SECTORS,a0],-[a7]
    move.l a3,-[a7]
    move.w #WRITE_ANY_DISK,-[a7]
    CallNear TransferOrAsk
    adda.l #10,a7
    move.w d0,d6
    WasWritten:
    clr.w [a7]
    CallGem ShowBusy
    tst.w d6
    bne GiveBuffers
    move.w [Frame::DRIVE,a6],[a7]
    addq.w #1,[a7]
    move.l a6,-[a7]
    addi.l #Frame::FREE,[a7]
    move.w #GEMDOS_DFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.l [Frame::FREE + FreeSpace::CLUSTER_SECTORS,a6],-[a7]
    move.l [Frame::FREE + FreeSpace::SECTOR_BYTES,a6],-[a7]
    move.l [Frame::FREE,a6],-[a7]
    CallGem MultiplyNumbers
    addq.l #8,a7
    move.l d0,-[a7]
    CallGem MultiplyNumbers
    addq.l #8,a7
    move.l d0,[Frame::FREE,a6]
    move.l a6,[a7]
    addi.l #Frame::FREE,[a7]
    move.w #DesktopText::FORMATTED,-[a7]
    CallGem GetTextOfDesktop
    addq.l #2,a7
    move.l d0,-[a7]
    move.l #AlertTextWithValues,-[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l #AlertTextWithValues,[a7]
    move.w #1,-[a7]
    CallGem ShowAlertAndYield
    addq.l #2,a7
    cmp.w #1,d0
    bne GiveBuffers
    moveq #1,d6
    GiveBuffers:
    move.l a5,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l a4,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w d6,d0
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Copies all sectors of a disk to another one, as many at a time as there is memory for, and gives the copy a serial
;; number of its own. With one drive the BIOS asks for the disks.
;; In: a7 = the stack, with the return address and the dialog's tree
;; Uses: d0-d2, a0-a2
.proc CopyWholeDisk
    .enum Frame
        LOCALS = -$28
        CYLINDERS = -$28
        NEXT_WRITTEN = -$26
        NEXT_READ = -$24
        SECTOR = -$22
        DRIVE = -$20
        IS_LAST = -$1C
        IS_FIRST = -$1A
        REST = -$18
        PASS_SECTORS = -$16
        ALL_SECTORS = -$14
        CYLINDER_BYTES = -$12
        SECTOR_BYTES = -$10
        CYLINDER_SECTORS = -$E
        TARGET = -$C
        SOURCE = -$A
        FREE = -8
        PLACE = -4
        TREE = 8
    .endenum
    ; D7: the address of a buffer for the boot sector. D6: that of the buffer for the others. D3: how many times the
    ; buffer still has to be filled. D4: `Rwabs`'s direction, 2 to read and then 3 to write. A5 and A4: the parameters
    ; of the two disks.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a4-a5,-[a7]
    move.l #BOOT_BUFFER,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,d7
    bne HasBuffer
    NoMemory:
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    bra.w Return

    ; The dialog tells the drives.
    HasBuffer:
    movea.l [Frame::TREE,a6],a0
    btst #0,[FormatDialog::FROM_A * ScreenObject::SIZE + ScreenObject::STATE + 1,a0]
    beq FromB
    clr.w d0
    bra SetSource
    FromB:
    moveq #1,d0
    SetSource:
    move.w d0,[Frame::SOURCE,a6]
    tst.w [Frame::SOURCE,a6]
    beq ToB
    clr.w d0
    bra SetTarget
    ToB:
    moveq #1,d0
    SetTarget:
    move.w d0,[Frame::TARGET,a6]
    LookAtSource:
    move.w [Frame::SOURCE,a6],[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    movea.l d0,a5
    move.l a5,d0
    bne FindSizes
    move.w #DesktopText::FORMAT_FAILED,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    beq LookAtSource
    move.l d7,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    bra.w Return

    ; How large is a cylinder, and how many sectors fit into the memory?
    FindSizes:
    move.w [Bpb::CYLINDER_SECTORS,a5],[Frame::CYLINDER_SECTORS,a6]
    move.w [a5],[Frame::SECTOR_BYTES,a6]
    move.w [Frame::CYLINDER_SECTORS,a6],d0
    muls [Frame::SECTOR_BYTES,a6],d0
    move.w d0,[Frame::CYLINDER_BYTES,a6]
    move.l #-1,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[Frame::FREE,a6]
    movea.w [Frame::CYLINDER_BYTES,a6],a0
    cmp.l a0,d0
    bge HasMemory
    move.l d7,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    bra.w NoMemory
    HasMemory:
    move.l [Frame::FREE,a6],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,d6
    move.w [Bpb::TRACKS,a5],d0
    muls [Frame::CYLINDER_SECTORS,a6],d0
    move.w d0,[Frame::ALL_SECTORS,a6]
    move.l [Frame::FREE,a6],d0
    divs [Frame::SECTOR_BYTES,a6],d0
    ext.l d0
    move.w d0,[Frame::PASS_SECTORS,a6]
    move.w [Frame::ALL_SECTORS,a6],d0
    ext.l d0
    divs [Frame::PASS_SECTORS,a6],d0
    swap d0
    move.w d0,[Frame::REST,a6]
    move.w #1,[Frame::IS_FIRST,a6]
    clr.w [Frame::IS_LAST,a6]
    clr.w d0
    move.w d0,[Frame::SECTOR,a6]
    move.w d0,[Frame::NEXT_WRITTEN,a6]
    move.w d0,[Frame::NEXT_READ,a6]
    move.w [Frame::ALL_SECTORS,a6],d3
    ext.l d3
    divs [Frame::PASS_SECTORS,a6],d3

    ; All fits into the memory at once.
    bne ReadBootSector
    move.w [Frame::REST,a6],[Frame::PASS_SECTORS,a6]
    move.w #1,[Frame::IS_LAST,a6]
    moveq #1,d3
    ReadBootSector:
    move.w [Frame::SOURCE,a6],[a7]
    move.l #1 << 16,-[a7]
    move.l d7,-[a7]
    move.w #READ_ANY_DISK,-[a7]
    CallNear TransferOrAsk
    adda.l #10,a7
    tst.w d0
    bne.w GiveBuffers
    bra.w TestPasses
    NextPass:
    move.w [Frame::SOURCE,a6],[Frame::DRIVE,a6]
    moveq #READ_ANY_DISK,d4
    bra.w TestIfWritten
    ReadOrWrite:
    move.l d6,[Frame::PLACE,a6]
    move.w [Frame::PASS_SECTORS,a6],d0
    ext.l d0
    divs [Frame::CYLINDER_SECTORS,a6],d0
    move.w d0,[Frame::CYLINDERS,a6]
    clr.w d5
    bra TestCylinders
    NextCylinder:
    move.w [Frame::DRIVE,a6],[a7]
    move.w [Frame::SECTOR,a6],-[a7]
    move.w [Frame::CYLINDER_SECTORS,a6],-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.w d4,-[a7]
    CallNear TransferOrAsk
    adda.l #10,a7
    tst.w d0
    bne.w GiveBuffers
    move.w [Frame::CYLINDER_SECTORS,a6],d0
    add.w d0,[Frame::SECTOR,a6]
    move.w [Frame::CYLINDER_BYTES,a6],d0
    ext.l d0
    add.l d0,[Frame::PLACE,a6]
    move.w [Frame::DRIVE,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear MoveBar
    addq.l #4,a7
    addq.w #1,d5
    TestCylinders:
    cmp.w [Frame::CYLINDERS,a6],d5
    blt NextCylinder

    ; The sectors that don't make a whole cylinder.
    move.w [Frame::PASS_SECTORS,a6],d5
    ext.l d5
    divs [Frame::CYLINDER_SECTORS,a6],d5
    swap d5
    beq TestIfRead
    move.w [Frame::DRIVE,a6],[a7]
    move.w [Frame::SECTOR,a6],-[a7]
    move.w d5,-[a7]
    move.l [Frame::PLACE,a6],-[a7]
    move.w d4,-[a7]
    CallNear TransferOrAsk
    adda.l #10,a7
    tst.w d0
    bne.w GiveBuffers
    add.w d5,[Frame::SECTOR,a6]
    move.w [Frame::DRIVE,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear MoveBar
    addq.l #4,a7
    TestIfRead:
    cmp.w #READ_ANY_DISK,d4
    bne.w WasWritten
    move.w [Frame::SECTOR,a6],[Frame::NEXT_READ,a6]
    move.w [Frame::NEXT_WRITTEN,a6],[Frame::SECTOR,a6]
    tst.w [Frame::IS_FIRST,a6]
    beq IsSameKind

    ; Once, when the first sectors were read, the other disk must turn out to be of the same kind.
    clr.w [Frame::IS_FIRST,a6]
    LookAtTarget:
    move.w [Frame::TARGET,a6],[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    movea.l d0,a4
    move.l a4,d0
    bne CompareDisks
    move.w #DesktopText::FORMAT_FAILED,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    beq LookAtTarget
    bra.w GiveBuffers
    CompareDisks:
    move.w [Bpb::SIDES,a5],d0
    cmp.w [Bpb::SIDES,a4],d0
    bne OtherKind
    move.w [Bpb::CYLINDER_SECTORS,a4],d0
    cmp.w [Frame::CYLINDER_SECTORS,a6],d0
    bne OtherKind
    move.w [Bpb::TRACKS,a5],d0
    cmp.w [Bpb::TRACKS,a4],d0
    bne OtherKind
    move.w [a4],d0
    cmp.w [Frame::SECTOR_BYTES,a6],d0
    beq IsSameKind
    OtherKind:
    move.w #DesktopText::OTHER_DISK,[a7]
    CallGem ShowPlainAlert
    cmp.w #1,d0
    bne.w GiveBuffers
    bra LookAtTarget
    IsSameKind:
    bra ToTarget
    WasWritten:
    move.w [Frame::SECTOR,a6],[Frame::NEXT_WRITTEN,a6]
    move.w [Frame::NEXT_READ,a6],[Frame::SECTOR,a6]
    ToTarget:
    move.w [Frame::TARGET,a6],[Frame::DRIVE,a6]
    addq.w #1,d4
    TestIfWritten:
    cmp.w #WRITE_ANY_DISK,d4
    ble.w ReadOrWrite

    ; The last pass is for the rest that doesn't fill the buffer.
    tst.w d3
    bne TestPasses
    tst.w [Frame::IS_LAST,a6]
    bne TestPasses
    moveq #1,d3
    move.w [Frame::REST,a6],[Frame::PASS_SECTORS,a6]
    move.w #1,[Frame::IS_LAST,a6]
    TestPasses:
    move.w d3,d0
    subq.w #1,d3
    tst.w d0
    bne.w NextPass

    ; The boot sector with another serial number.
    move.w #-1,[a7]
    move.w #-1,-[a7]
    move.l #RANDOM_SERIAL,-[a7]
    move.l d7,-[a7]
    move.w #MAKE_BOOT_SECTOR_CALL,-[a7]
    CallGem AskXbios
    adda.l #12,a7
    move.w [Frame::TARGET,a6],[a7]
    move.l #1 << 16,-[a7]
    move.l d7,-[a7]
    move.w #WRITE_ANY_DISK,-[a7]
    bsr TransferOrAsk
    adda.l #10,a7
    GiveBuffers:
    move.l d6,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d7,[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Reads or writes sectors with the BIOS. After an error an alert asks whether to try again.
;; In: a7 = the stack, with the return address, `Rwabs`'s direction, a word, the buffer's address, and the number of the
;;   sectors, the first one, and the drive, three words
;; Out: d0 = 0, or the alert's button, 2, when it was given up
;; Uses: d1-d2, a0-a2
.proc TransferOrAsk
    .enum Frame
        DIRECTION = 8
        BUFFER = $A
        COUNT = $E
        FIRST = $10
        DRIVE = $12
    .endenum
    ; D7: the answer.
    link a6,#0
    movem.l d6-d7,-[a7]
    TryIt:
    move.w [Frame::DRIVE,a6],[a7]
    move.w [Frame::FIRST,a6],-[a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.l [Frame::BUFFER,a6],-[a7]
    move.w [Frame::DIRECTION,a6],-[a7]
    move.w #BIOS_SECTORS,-[a7]
    CallGem AskBios
    adda.l #12,a7
    move.w d0,d7
    beq Return
    move.w #DesktopText::FORMAT_FAILED,[a7]
    CallGem ShowPlainAlert
    move.w d0,d7
    cmp.w #1,d7
    beq TryIt
    Return:
    move.w d7,d0
    ReturnGem SAVED_D7
.endproc

;; Marks a cluster as bad in a file allocation table with 12 bits for each.
;;
;; It takes the table for an array of words with a byte in each, but <FormatWholeDisk> writes bytes to the disk. So the
;; mark comes to twice its place, and there the high bytes of the two words are changed as well.
;; In: a7 = the stack, with the return address, the cluster, a word, and the table's address
;; Uses: d0-d2, a0-a2
.proc MarkBadCluster
    .enum Frame
        LOCALS = -4
        MARK = -4
        CLUSTER = 8
        TABLE = $A
    .endenum
    ; D7: the place of the cluster's 12 bits in the table, as an index. D6: what has to stay of the two bytes there.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]

    ; The place is one and a half times the cluster's number.
    move.w #BAD_CLUSTER,[Frame::MARK,a6]
    move.w [Frame::CLUSTER,a6],d7
    lsr.w #1,d7
    add.w [Frame::CLUSTER,a6],d7
    clr.w d0
    move.w d7,d0
    lsl.w #1,d0
    swap d0
    clr.w d0
    swap d0
    add.l [Frame::TABLE,a6],d0
    movea.l d0,a0
    move.w [a0],d6
    and.w #$FF,d6
    movea.l [Frame::TABLE,a6],a0
    clr.w d1
    move.w d7,d1
    addq.w #1,d1
    lsl.w #1,d1
    swap d1
    clr.w d1
    swap d1
    clr.w d0
    move.w [0,a0,d1.l],d0
    lsl.w #8,d0
    or.w d0,d6
    btst #0,[Frame::CLUSTER + 1,a6]
    beq IsEven

    ; An odd cluster has the upper 12 bits of the two bytes, and an even one the lower.
    and.w #$F,d6
    clr.w d0
    move.w [Frame::MARK,a6],d0
    lsl.w #4,d0
    move.w d0,[Frame::MARK,a6]
    bra SetBytes
    IsEven:
    and.w #$F000,d6
    SetBytes:
    clr.w d0
    move.w d6,d0
    or.w [Frame::MARK,a6],d0
    move.w d0,[Frame::MARK,a6]
    clr.w d0
    move.w d7,d0
    lsl.w #1,d0
    swap d0
    clr.w d0
    swap d0
    add.l [Frame::TABLE,a6],d0
    movea.l d0,a0
    move.w [Frame::MARK,a6],[a0]
    clr.w d0
    move.w [Frame::MARK,a6],d0
    lsr.w #8,d0
    clr.w d1
    move.w d7,d1
    addq.w #1,d1
    lsl.w #1,d1
    swap d1
    clr.w d1
    swap d1
    add.l [Frame::TABLE,a6],d1
    movea.l d1,a1
    move.w d0,[a1]
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Makes the bar of a floppy drive in the dialog about formatting longer, by one step.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, and 0 for drive A or 1 for B, a word
.proc MoveBar
    .enum Frame
        TREE = 8
        DRIVE = $C
    .endenum
    ; D7: the object. D6: the new width. A5: the tree.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::TREE,a6],a5
    move.w [Frame::DRIVE,a6],d7
    tst.w d7
    beq ForDriveA
    moveq #FormatDialog::PROGRESS_B,d0
    bra SetObject
    ForDriveA:
    moveq #FormatDialog::PROGRESS_A,d0
    SetObject:
    move.w d0,d7
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [ScreenObject::WIDTH,a0],d6
    add.w [BarStep],d6
    cmp.w [BarWidth],d6
    bge IsFull
    move.w d6,d0
    bra SetWidth
    IsFull:
    move.w [BarWidth],d0
    SetWidth:
    move.w d0,d6
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w d6,[ScreenObject::WIDTH,a0]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.l #FULL_BAR,[ScreenObject::DETAILS,a0]
    move.w d7,[a7]
    move.l a5,-[a7]
    bsr DrawObjectNow
    addq.l #4,a7
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.l #EMPTY_BAR,[ScreenObject::DETAILS,a0]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Draws an object of a dialog and what is in it on the screen.
;; In: a7 = the stack, with the return address, the address of the tree, and the object, a word
.proc DrawObjectNow
    .enum Frame
        LOCALS = -$C
        X = -8
        Y = -6
        WIDTH = -4
        HEIGHT = -2
        TREE = 8
        OBJECT = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    subq.l #8,[a7]
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem FindObjectPlaceAndYield
    adda.l #10,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    addq.w #2,[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    ReturnGem 0
.endproc
