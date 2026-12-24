; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the disk's driver, formatting ($4190CA-$4194D5, $435FAE-$4363B5 and
;; $43D3FE-$43D87D)
;;
;; The driver's control calls that format and verify a whole disk. They don't wait as its other calls do, but only
;; return when they are done. The Macintosh SE FDHD's give a disk any of the formats that its drive has
;; (SeRom.MfmSectors.asm).

;; What <FormatTrack> writes before a sector's data, a <Template>: <FillTemplates> has the address, whose bytes are 0
;; here.
SectorTemplate:
    .byte $FF, $3F, $CF, $F3, $FC, $FF
    .byte $D5, $AA, $96, 0, 0, 0, 0, 0
    .byte $DE, $AA, $FF
    .byte $FF, $3F, $CF, $F3, $FC, $FF
    .byte $D5, $AA, $AD, 0
    .byte 0 ; to an even address

;; The control call that formats a disk drive's disk. It doesn't wait as the other calls do, but only returns at the
;; end.
;; In: a0 = the request, an <IoParam>, a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc FormatDisk
    suba.w #DISK_BLOCK_BYTES,a7

    ; The templates of the track's sectors go on the stack.
    move.l a7,[DiskVariable::BUFFER,a1]
    .if FDHD_ROM

    ; D4 is the format wanted, from 1 on in the order of <LIST_FORMATS>, or 0 for the usual one of the disk. D3 is the
    ; highest one.
    move.w [IoParam::CONTROL_PARAMETERS,a0],d4
    beq KindKnown
    moveq #2,d3
    move.b [DiskVariable::HAS_SWIM,a1],d0
    and.b [DriveRecord::SUPER_DRIVE,a1,d1.w],d0
    bpl CountKnown
    moveq #3,d3
    tst.b [DriveRecord::HIGH_DENSITY,a1,d1.w]
    bpl CountKnown
    moveq #1,d3
    CountKnown:
    moveq #ERROR_PARAMETERS,d0
    cmp.w d3,d4
    bhi.w EndDisk
    cmpi.w #3,d4
    seq d0
    or.b [DriveRecord::HIGH_DENSITY,a1,d1.w],d0
    smi [DriveRecord::MFM,a1,d1.w]
    KindKnown:
    tst.b [DiskVariable::HAS_SWIM,a1]
    bpl ChipRight
    bsr.w Far::ChooseDiskChip
    bne.w EndDisk
    ChipRight:
    bsr.w Far::SelectDrive
    tst.b [DriveRecord::MFM,a1,d1.w]
    smi [DiskVariable::CALL,a1]
    bmi SidesKnown
    .endif
    tst.b [DriveRecord::TWO_HEADS,a1,d1.w]
    smi [DiskVariable::CALL,a1]
    bpl SidesKnown
    .if FDHD_ROM
    subq.w #1,d4
    .else
    cmpi.w #1,[IoParam::CONTROL_PARAMETERS,a0]
    .endif
    bne SidesKnown
    clr.b [DiskVariable::CALL,a1]
    SidesKnown:
    tst.b [DiskVariable::CALL,a1]
    sne [DriveRecord::TWO_SIDED,a1,d1.w]
    move.w #START_GAP,[DiskVariable::SECTORS,a1]
    bsr.w TurnMotorOnNow
    .if FDHD_ROM
    moveq #DriveLine::WRITABLE,d0
    bsr.w Far::ReadDriveLine
    bmi Writable
    moveq #ERROR_LOCKED_DISK,d0
    bra EndDisk
    Writable:
    .endif
    movea.l [DiskVariables].w,a1
    movea.l [DiskVariable::BUFFER,a1],a0
    lea [SectorTemplate,pc],a1
    moveq #MOST_SECTORS - 1,d0
    NextTemplate:
    moveq #Template::SIZE - 1,d1
    movea.l a1,a2
    NextByte:
    move.b [a2]+,[a0]+
    dbf d1,NextByte
    dbf d0,NextTemplate
    FarCall FindRecord, PointToDrive::Record
    clr.w [DiskVariable::TRACK,a1]
    NextTrack:
    bsr GoToNewTrack
    bne EndDisk
    .if FDHD_ROM
    bsr.w Far::FindRecord
    tst.b [DriveRecord::MFM,a1,d1.w]
    bpl GcrTrack
    bsr.w Far::FormatMfmTrack
    bra TrackDone
    GcrTrack:
    bsr.w FormatTrack
    TrackDone:
    .else
    bsr.w FormatTrack
    .endif
    bne EndDisk
    FarCall FindRecord, PointToDrive::Record
    bclr #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    addq.w #1,[DiskVariable::TRACK,a1]
    cmpi.w #TRACKS,[DiskVariable::TRACK,a1]
    blt NextTrack
    moveq #0,d0

    ;; Ends <FormatDisk> or <VerifyDisk>.
    ;; In: a1 = <DiskVariables>, d0 = the result, a word, (a7) = the 512 bytes of a sector
    EndDisk:
    .if FDHD_ROM
    adda.w #DISK_BLOCK_BYTES,a7
    bra.w Far::EndCall
    .else
    move.w [DiskVariable::MOTOR_ON_TIME,a1],d2
    adda.w #DISK_BLOCK_BYTES,a7
    bra.w TransferDisk::EndWithMotor
    .endif
.endproc

;; The fastest and the slowest speed for each 16 tracks when a disk is formatted, as in <SpeedLimits>, but only 1% to
;; either side.
FormatSpeedLimits:
    .dbyt $11BC, $1162, $1359, $12F7, $1549, $14DD, $17A6, $172E, $1A9A, $1A14

;; Moves the heads to <DiskVariable::TRACK>. Every 16 tracks, it checks the speed too.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: d0 = 0, or one of the errors, a word, zero = set for 0. When the heads can't move, zero is clear but D0 is 0, so
;;   that formatting ends as if it had worked
.proc GoToNewTrack
    move.b [DiskVariable::SPEED_TRIES,a1],[DiskVariable::SPEEDS_LEFT,a1]
    CheckTrack:
    move.w [DiskVariable::TRACK,a1],d6
    bsr.w GoToTrackNow
    FarCall FindRecord, PointToDrive::Record
    move.w [DriveRecord::TRACK,a1,d1.w],d6
    bmi Done
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi Right
    moveq #ZONE_TRACKS - 1,d0
    and.b d6,d0
    bne Right
    lsr.w #4,d6
    lsl.w #3,d6
    lea [DriveRecord::SPEEDS,a1,d1.w],a2
    lea [ZoneSpeed::TIME,a2,d6.w],a2
    move.l [Ticks].w,d2
    move.l d2,[a2]
    lea [Measured,pc],a3
    FarJump MeanSpeed, MeasureAt::MeanSpeed
    Measured:
    bmi NoSpeed
    move.w -[a2],d0

    ; Half a step is enough here.
    lsr.w #1,d0
    lea [FormatSpeedLimits,pc],a0
    lsr.w #1,d6
    adda.w d6,a0
    cmp.w [a0]+,d4
    bgt WrongSpeed
    neg.w d0
    cmp.w [a0],d4
    bgt Right
    WrongSpeed:
    sub.w d0,-[a2]
    clr.l [ZoneSpeed::TIME,a2]
    subq.b #1,[DiskVariable::SPEEDS_LEFT,a1]
    bpl CheckTrack
    NoSpeed:
    moveq #ERROR_SPEED,d0
    bra Done
    Right:
    moveq #0,d0
    Done:
    rts
.endproc

;; Formats a track, on both sides if the disk has two, and checks that its first sector comes right after its end. The
;; gap between the sectors is made longer or shorter until they fill the track.
;; In: DiskVariable::TRACK = the track, DiskVariable::BUFFER = the templates
;; Out: d0 = 0, or one of the errors, a word, zero = set for 0
.proc FormatTrack
    FarCall FindRecord, PointToDrive::Record
    move.w [DiskVariable::TRACK,a1],d6
    move.w d6,d1
    bclr #SIDE_1_BIT,d1
    lsr.w #4,d1
    moveq #MOST_SECTORS,d0
    sub.w d1,d0
    move.w d0,[DiskVariable::FIRST_SECTOR,a1]
    bsr.w FillTemplates
    WriteAgain:
    NearCall WriteTrack
    beq Written
    bsr.w KeepResult
    andi #LET_INTERRUPTS,sr
    bra.w Done

    ; Finds the next address, which must be sector 0's.
    Written:
    .if FDHD_ROM
    bsr.w ReadAddress::LineChosen
    .else
    bsr.w ReadAddress::Selected
    .endif
    bmi AddressRead
    tst.b d2
    beq AddressRead
    moveq #ERROR_FORMAT_START,d0
    AddressRead:
    bsr.w KeepResult
    andi #LET_INTERRUPTS,sr

    ; How many groups went by before it? That is the gap at the track's end.
    lea [DiskVariable::SECTORS,a1],a0
    move.w [DriverError].w,d0
    bmi Shorter
    move.l #GAP_LIMIT,d2
    sub.w d0,d2
    divu #SYNC_READ,d2
    move.w #ERROR_FORMAT_GAPS,[DriverError].w
    sub.w [a0],d2
    bmi TooShort

    ; If it is longer than the others by two groups or more for each sector, the next track gets longer ones.
    ext.l d2
    divu [DiskVariable::FIRST_SECTOR,a1],d2
    beq GapRight
    subq.w #1,d2
    beq GapRight
    addq.w #1,[a0]
    GapRight:
    FarCall FindRecord, PointToDrive::Record
    bset #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    bne SidesDone
    tst.b [DiskVariable::CALL,a1]
    .if FDHD_ROM
    bne FormatTrack
    .else
    bne.w FormatTrack
    .endif
    SidesDone:
    clr.w [DriverError].w
    Done:
    move.w [DriverError].w,d0
    rts
    TooShort:
    addq.w #1,d2
    beq GapRight
    Shorter:
    subq.w #1,[a0]
    cmpi.w #LEAST_GAP,[a0]
    blt Done
    bra WriteAgain
.endproc

;; Writes a side of a track: every sector gets its address and data that is all zeros.
;; In: d6 = the track, with <SIDE_1_BIT>, a word, (a7) = the return address, which goes to <DiskResume>
;; Out: d0 = 0, or <ERROR_LATE_WRITE>, a word, zero = set for 0, a1 = <SectorTemplate>, (a7) = the serial port's bytes
.proc WriteTrack
    move.l [a7]+,[DiskResume].w
    moveq #DriveLine::HEAD_0,d0
    movea.l [DiskVariables].w,a1
    tst.b [DiskVariable::CALL,a1]
    beq SetSide
    btst #SIDE_1_BIT,d6
    beq SetSide
    moveq #DriveLine::HEAD_1,d0
    SetSide:
    FarCall SetDriveLine
    moveq #4,d0
    bsr.w StartPolling
    .if SE_ROM
    movea.l [IwmAddress].w,a4
    lea [Iwm::Q6_ON,a4],a3
    .else
    movea.l #IwmBase + Iwm::Q6_ON,a3
    movea.l #IwmBase + Iwm::Q6_OFF,a4
    .endif
    movea.l [DiskVariable::BUFFER,a1],a0
    move.w [DiskVariable::FIRST_SECTOR,a1],d0
    move.w [DiskVariable::SECTORS,a1],d1
    subq.w #2,d1
    lea [SectorTemplate,pc],a1
    move.w #TRACK_START_GROUPS - 1,d3
    tst.b [a3]
    .if SE_ROM
    move.b d3,[Iwm::Q7_ON,a4]
    lea [Iwm::Q6_OFF,a4],a4
    .else
    move.b d3,[IwmBase + Iwm::Q7_ON]
    .endif
    NextStart:
    movea.l a1,a2
    moveq #SYNC_BYTES / 2 - 1,d2
    NextPair:
    move.b [a2]+,d4
    WaitFirst:
    tst.b [a4]
    bpl WaitFirst
    move.b d4,[a3]
    move.b [a2]+,d4
    tst.b [a5]
    bmi WaitSecond
    move.b [a6],-[a7]
    WaitSecond:
    tst.b [a4]
    bpl WaitSecond
    move.b d4,[a3]
    dbf d2,NextPair
    dbf d3,NextStart

    ; The gap.
    NextSector:
    move.w d1,d3
    NextGroup:
    movea.l a1,a2
    moveq #SYNC_BYTES - 1,d2
    WaitGap:
    tst.b [a4]
    bpl WaitGap
    move.b [a2]+,[a3]
    tst.b [a5]
    bmi GapPolled
    move.b [a6],-[a7]
    GapPolled:
    dbf d2,WaitGap
    dbf d3,NextGroup
    moveq #Template::SIZE - 1,d2
    WaitTemplate:
    tst.b [a4]
    bpl WaitTemplate
    move.b [a0]+,[a3]
    tst.b [a5]
    bmi TemplatePolled
    move.b [a6],-[a7]
    TemplatePolled:
    dbf d2,WaitTemplate
    move.w #DATA_NIBBLES - 1,d2
    WaitData:
    tst.b [a4]
    bpl WaitData
    move.b #FIRST_NIBBLE,[a3]
    tst.b [a5]
    bmi DataPolled
    move.b [a6],-[a7]
    DataPolled:
    dbf d2,WaitData
    moveq #3,d2
    addq.w #Template::ADDRESS_END - SYNC_BYTES,a2
    WaitEnd:
    tst.b [a4]
    bpl WaitEnd
    move.b [a2]+,[a3]
    dbf d2,WaitEnd
    subq.w #1,d0
    bgt NextSector
    move.b [a4],d0
    moveq #0,d2
    btst #IN_TIME_BIT,d0
    bne InTime
    moveq #ERROR_LATE_WRITE,d0
    bra WriteDone
    InTime:
    moveq #0,d0
    WriteDone:
    .if SE_ROM
    tst.b [Iwm::Q7_OFF - Iwm::Q6_ON,a3]
    .else
    tst.b [IwmBase + Iwm::Q7_OFF]
    .endif
    move.l [DiskResume].w,-[a7]
    tst.w d0
    rts
.endproc

;; Writes the addresses of a track's sectors into the templates.
;; In: d0 = how many sectors, a word, d6 = the track, with <SIDE_1_BIT>, a word, DiskVariable::BUFFER = the templates
;; Keeps: d0-d7, a0-a1
.proc FillTemplates
    movem.l d0-d7/a0-a1,-[a7]
    movea.l [DiskVariables].w,a1
    movea.l [DiskVariable::BUFFER,a1],a0
    moveq #FORMAT_ONE_SIDE,d3
    tst.b [DiskVariable::CALL,a1]
    beq FormatKnown
    moveq #FORMAT_TWO_SIDES,d3

    ; D2 is the track, D6 the side, and D7 the format, all as bytes for the disk. D5 is the sum but for the sector.
    FormatKnown:
    movea.l [NibbleTableAddress].w,a1
    move.b [0,a1,d3.w],d7
    move.b d3,d5
    moveq #LOW_BITS,d3
    and.b d6,d3
    move.b [0,a1,d3.w],d2
    eor.b d3,d5
    lsr.w #NIBBLE_BITS,d6
    eor.b d6,d5
    move.b [0,a1,d6.w],d6

    ; The first, third and other odd places get the sectors from 0 on, the even ones those from the middle on.
    move.w d0,d1
    subq.w #1,d1
    lsr.w #1,d1
    addq.w #1,d1
    swap d1
    clr.w d1
    NextSector:
    move.b [0,a1,d1.w],d3
    moveq #0,d4
    move.b d5,d4
    eor.b d1,d4
    adda.w #Template::ADDRESS,a0
    move.b d2,[a0]+
    move.b d3,[a0]+
    move.b d6,[a0]+
    move.b d7,[a0]+
    move.b [0,a1,d4.w],[a0]+
    adda.w #Template::SECTOR - Template::ADDRESS_END,a0
    move.b d3,[a0]+
    addq.w #1,d1
    swap d1
    subq.w #1,d0
    bne NextSector
    movem.l [a7]+,d0-d7/a0-a1
    rts
.endproc

;; The control call that reads all of a disk drive's disk, from the last track to the first. It only returns at the end.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc VerifyDisk
    suba.w #DISK_BLOCK_BYTES,a7
    move.l a7,[DiskVariable::BUFFER,a1]
    .if FDHD_ROM
    tst.b [DiskVariable::HAS_SWIM,a1]
    bpl ChipRight
    bsr.w Far::ChooseDiskChip
    bne.w FormatDisk::EndDisk
    ChipRight:
    .endif
    bsr.w TurnMotorOnNow

    ; D2 is the zone, D4 has a bit for each sector, and D6 is the track.
    moveq #TRACKS / ZONE_TRACKS - 1,d2
    move.w #(1 << 7) - 1,d4
    moveq #TRACKS - 1,d6
    NextZone:
    lsl.w #1,d4
    addq.w #1,d4
    moveq #ZONE_TRACKS - 1,d3
    NextTrack:
    movem.l d2-d6,-[a7]
    bsr.w GoToTrackNow
    movem.l [a7]+,d2-d6
    FarCall FindRecord, PointToDrive::Record
    move.w [DriveRecord::TRACK,a1,d1.w],d0
    bmi EndVerify
    .if FDHD_ROM
    tst.b [DriveRecord::MFM,a1,d1.w]
    bpl GcrTrack
    bsr.w Far::VerifyMfmTrack
    bra TrackRead
    GcrTrack:
    bsr VerifyTrack
    TrackRead:
    .else
    bsr VerifyTrack
    .endif
    bne EndVerify
    subq.w #1,d6
    dbf d3,NextTrack
    dbf d2,NextZone
    EndVerify:
    bra.w FormatDisk::EndDisk
.endproc

;; Reads all sectors of a track, on both sides if the disk has two.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d2 = the zone of 16 tracks, a word, d4 = a bit for
;;   each sector, a word
;; Out: d0 = 0, or one of the errors, a word, zero = set for 0, d1, d7, a0-a6 = changed
;; Keeps: d2-d6
.proc VerifyTrack
    movem.l d2-d6,-[a7]
    ori #INTERRUPTS_HELD,sr
    lea [DiskVariable::SECTORS,a1],a0

    ; The sectors that are missing yet, and how many addresses may go by: these two are copied for the other side.
    move.w d4,[a0]
    moveq #MOST_SECTORS,d3
    sub.w d2,d3
    lsl.w #2,d3
    move.w d3,[2,a0]
    move.l [a0]+,[a0]+
    bclr #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    NextSector:
    move.l d1,d6
    bsr.w ReadAddress
    bpl AddressFound
    bsr KeepResult
    andi #LET_INTERRUPTS,sr
    bra Return
    AddressFound:
    lea [DiskVariable::FIRST_SECTOR,a1],a0
    move.w d2,[a0]+
    move.w [a0]+,d0
    bclr d2,d0
    bne ReadIt
    bsr KeepResult
    andi #LET_INTERRUPTS,sr
    lea [DiskVariable::SECTORS + 2,a1],a0
    bra CountAddress
    ReadIt:
    cmpi.b #ONE_SIDED_FORMAT,d3
    sgt [DriveRecord::TWO_SIDED,a1,d6.w]
    movea.l [DiskVariable::BUFFER,a1],a0
    clr.b [ComparingRead].w
    bsr.w ReadSector
    bsr KeepResult
    tst.w d0
    bne Return
    lea [DiskVariable::FIRST_SECTOR,a1],a0
    move.w [a0]+,d2
    move.w [a0],d0
    bclr d2,d0
    move.w d0,[a0]+
    beq SideDone
    CountAddress:
    subq.w #1,[a0]
    bne NextSector
    moveq #ERROR_VERIFY,d0
    bra Return
    SideDone:
    FarCall FindRecord, PointToDrive::Record
    tst.b [DriveRecord::TWO_SIDED,a1,d1.w]
    beq TrackDone
    bset #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    bne TrackDone
    addq.w #2,a0
    move.l [a0],-[a0]
    bra NextSector
    TrackDone:
    moveq #0,d0
    Return:
    andi #LET_INTERRUPTS,sr
    movem.l [a7]+,d2-d6
    tst.w d0
    rts
.endproc

;; Writes a result to <DriverError>, and takes the serial port's bytes off the stack, as <FinishPolling> does.
;; In: d0 = the result, a word
.proc KeepResult
    move.w d0,[DriverError].w
    FarJump FinishPolling
.endproc

;; Moves the heads to a track, as <GoToTrack> does, but only returns when they are there.
;; In: d6 = the track, a word, in the Macintosh Classic's ROM a1 = <DiskVariables>
.proc GoToTrackNow
    .if FDHD_ROM
    lea [Far::GoToTrack,pc],a0
    .else
    lea [GoToTrack,pc],a0
    .endif

    ;; Calls a routine that waits, and only returns when it is done.
    ;; In: a0 = the routine, in the Macintosh Classic's ROM a1 = <DiskVariables>
    Run:
    .if CLASSIC_ROM
    subq.b #1,[DiskVariable::BUSY,a1]
    .else
    clr.b [DriverError].w
    .endif

    ; The routine returns the first time that it waits. What comes later is called by the Time Manager.
    bsr Call
    WaitForEnd:
    .if CLASSIC_ROM
    cmpi.b #$FF,[DiskVariable::BUSY,a1]
    bne WaitForEnd
    rts
    Call:
    jsr [a0]
    st [DiskVariable::BUSY,a1]
    .else
    tst.b [DriverError].w
    beq WaitForEnd
    rts
    Call:
    jsr [a0]
    st [DriverError].w
    .endif
    rts
.endproc

;; Turns the drive's motor on, as <TurnMotorOn::AndWait> does, but only returns when it is up to speed.
;; In: a1 = <DiskVariables>
.proc TurnMotorOnNow
    .if FDHD_ROM
    lea [Far::TurnMotorOn,pc],a0
    .else
    lea [TurnMotorOn::AndWait,pc],a0
    .endif
    bra GoToTrackNow::Run
.endproc
