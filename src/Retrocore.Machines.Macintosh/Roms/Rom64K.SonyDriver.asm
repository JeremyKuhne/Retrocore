; retrocore: style=strict
;; Macintosh 64K ROM: the disk's driver, its calls ($401690-$401B3D)
;;
;; The driver .Sony, for up to two drives of 400 KB. It also takes a drive with two heads. This part opens the driver,
;; takes its calls, and goes through the tracks of a read or a write. Rom64K.SonyDrives.asm has the drives' lines,
;; motors and heads, and Rom64K.SonySectors.asm the bytes on the disk.
;;
;; The driver doesn't loop until a head has settled or a motor is up to speed. It keeps its place in <DiskResume>, has
;; timer 2 of the VIA interrupt it, and returns to whoever called it (<WaitWithTimer>). So a routine that waits must not
;; have anything of its own on the stack, and a routine that calls one keeps its return address in a register.
;;
;; While a sector goes by, interrupts are off, and serial port A's bytes would be lost: whatever reads or writes the
;; disk's bytes also looks at the port, and puts its bytes on the stack. <FinishPolling> gives them to the serial
;; driver.
;;
;; *Inside Macintosh*, Volumes II (INSIDEMAC2) and III (INSIDEMAC3), has the driver's calls and how the drives work, and
;; the first of them a note on the vectors, with which a program can put routines of its own in the place of the
;; driver's.

;; The driver's variables, as offsets from what <DiskVariables> points to.
.enum DiskVariable
    ;; The driver's <DeviceEntry>.
    ENTRY = 0
    ;; The <Task> that looks after the drives, <WatchDrives>.
    WATCH_TASK = 4
    ;; The number of the drive that is used: 1 or 2.
    DRIVE = $12
    ;; How long to wait yet until the motor is up to speed, in tenths of a millisecond.
    SPEED_WAIT = $14
    ;; The track that is wanted, and <SIDE_1_BIT>.
    TRACK = $16
    ;; Other than 0 to hold interrupts off between two sectors, as the driver does from the start.
    HOLDS_INTERRUPTS = $18
    ;; Other than 0 while a call is worked on, which keeps <WatchDrives> away.
    BUSY = $19
    ;; Half seconds until the motor of <DiskVariable::DRIVE> goes off, or 0.
    MOTOR_TIME = $1A
    ;; Where the data goes, or comes from, of the sector <DiskVariable::FIRST_SECTOR>.
    BUFFER = $1C
    ;; The first of the sectors that are wanted.
    FIRST_SECTOR = $20
    ;; A long with a bit for each sector that is wanted yet.
    SECTORS = $22
    ;; For a write without a buffer for tags, the number of the first block in its file.
    TAG_BLOCK = $26
    ;; How many blocks of the request come before the track's first sector that is wanted.
    BLOCK = $28
    ;; How often the sectors of a track are read or written again after errors, and how often they still are.
    READ_TRIES = $2A
    READS_LEFT = $2B
    ;; How often the heads go back to track 0 after errors, and how often they still do, both 1 more.
    RECALIBRATIONS = $2C
    RECALIBRATIONS_LEFT = $2D
    ;; How many other sectors may go by before the one that is looked for, and how many still may.
    SEARCH_TRIES = $2E
    SEARCHES_LEFT = $2F
    ;; How often a drive's speed is corrected, and how often it still is, both 1 less.
    SPEED_TRIES = $30
    SPEEDS_LEFT = $31
    ;; The request's trap word: its low byte is <READ_CALL> or that of a write.
    CALL = $32
    ;; How long the heads take to settle on a track: this and the next are in tenths of a millisecond.
    SETTLE_TIME = $34
    ;; The least and the most that the motor takes to change its speed.
    LEAST_SPEED_TIME = $36
    MOST_SPEED_TIME = $38
    ;; How long a motor stays on after a call, in half seconds.
    MOTOR_ON_TIME = $3A
    ;; How long a step takes, in tenths of a millisecond.
    STEP_TIME = $3C
    ;; How long the driver leaves the disk alone between two sectors, in tenths of a millisecond.
    SECTOR_TIME = $3E
    ;; How often <WatchDrives> runs, in ticks.
    WATCH_TICKS = $40
    ;; How long the line is held that ejects a disk, in tenths of a millisecond.
    EJECT_TIME = $42
    ;; After how many ticks a drive's speed is measured again: a long.
    SPEED_CHECK_TICKS = $44
    ;; What <DriveRecord::DISK> is after the disk is ejected.
    EJECTED = $48
    ;; The <DriveRecord>s of the two disk drives, <DriveRecord::SIZE> bytes each.
    FIRST_DRIVE = $4A
    SECOND_DRIVE = $8C
    ;; How often timer 2 is to go through all its 65,536 counts yet before the driver goes on: a word.
    TIMER_ROUNDS = $CE
    ;; The registers that are kept while the driver waits.
    REGISTERS = $D0
    ;; The address of a buffer for the tags, <TAG_BYTES> of each block, or 0. A control call sets it.
    TAG_BUFFER = $F4
    ;; Where a block's tags are in that buffer: a word.
    TAG_OFFSET = $F8
    ;; How many bytes the variables have.
    SIZE = 250
.endenum

;; What the driver keeps of a drive, as offsets. The status call gives its first 22 bytes to a program.
.enum DriveRecord
    ;; The track that the heads are over: a word, below 0 if that isn't known.
    ;; Also: track (INSIDEMAC3)
    TRACK = 0
    ;; Bit 7 is set if the disk is protected from writing.
    ;; Also: writeProt (INSIDEMAC3)
    PROTECTED = 2
    ;; Whether a disk is in the drive: 0 for none, <DISK_IN_DRIVE>, <DISK_USED>, or more for one that can't be ejected.
    ;; Below 0, a disk has just been ejected, and <WatchDrives> doesn't look at the drive before it has counted up to 0.
    ;; Also: diskinPlace (INSIDEMAC3)
    DISK = 3
    ;; Whether there is such a drive: 1, or $FF if there isn't.
    ;; Also: installed (INSIDEMAC3)
    INSTALLED = 4
    ;; Bit 7 is set if the drive has two heads.
    ;; Also: sides (INSIDEMAC3)
    TWO_HEADS = 5
    ;; The drive's entry in the drive queue, a <Drive>, and in it, 1 if the disk's size follows it.
    QUEUE_ENTRY = 6
    QUEUE_TYPE = $0A
    ;; Bit 7 is set if the disk has two sides.
    ;; Also: twoSideFmt (INSIDEMAC3)
    TWO_SIDED = $12
    ;; $FF once the drive has been used. The driver itself doesn't look at it.
    ;; Also: needsFlush (INSIDEMAC3)
    USED = $13
    ;; How many errors the drive has had.
    ;; Also: diskErrs (INSIDEMAC3)
    ERRORS = $14
    ;; What is added to each speed that the drive is asked for: a word. Nothing in the ROM sets it.
    SPEED_ADDED = $16
    ;; How often its speed had to be corrected.
    SPEED_CHANGES = $18
    ;; The drive's five <ZoneSpeed>s, one for every 16 tracks.
    SPEEDS = $1A
    ;; How many bytes a drive's record has.
    SIZE = $42
.endenum

;; What the driver keeps of a drive's speed for 16 tracks, as offsets.
.enum ZoneSpeed
    ;; Which speed to ask for, from 0 to <FASTEST_SPEED>: a word.
    SPEED = 0
    ;; How much to change that when the drive is just too fast or too slow: a word.
    STEP = 2
    ;; When the speed was measured, in <Ticks>, or 0: a long.
    TIME = 4
    ;; How many bytes this has.
    SIZE = 8
.endenum

;; The codes of the driver's control calls.
.enum DiskControl
    ;; Ejects the disk.
    EJECT = 7
    ;; Sets the buffer for tags, or 0 for none.
    SET_TAGS = 8
.endenum

;; The status call that gets a drive's record.
DRIVE_STATUS = 8

;; How many words the status call gives.
STATUS_WORDS = 11

;; Of <DiskVariable::TRACK>, set for the disk's upper side.
SIDE_1_BIT = 11

;; How many tracks a disk has on a side, how many of them have the same number of sectors, and how many sectors the
;; tracks of the first 16 have. Every 16 tracks there is one less.
TRACKS = 80
ZONE_TRACKS = 16
MOST_SECTORS = 12

;; How many bytes of a block are its tags: <BufTgFNum> and what is after it.
TAG_BYTES = 12

;; The low byte of the trap word of a read.
READ_CALL = 2

;; Clears the bits of the status register that hold off interrupts.
LET_INTERRUPTS = $F8FF

;; What the format byte of a sector's address is above, on a disk with two sides.
ONE_SIDED_FORMAT = $1F

;; When <WatchDrives> runs first, in ticks.
WATCH_START_TICKS = 30

;; How many bytes of <DiskVariable> start with the values in <DiskConstants>.
CONSTANT_BYTES = 32

;; The calls that <SonyDriver> takes.
DISK_CALLS = RomDriver::READS | RomDriver::WRITES | RomDriver::CONTROLS | RomDriver::ANSWERS

;; The number of the external drive. The internal one is 1.
LAST_DISK_DRIVE = 2

;; How many vectors the driver has from <MeasureSpeedVector> on.
DISK_VECTORS = 12

;; The driver .Sony, from its <DriverHeader> on.
SonyDriver:
    DriverStart SonyDriver, DISK_CALLS, OpenDisk, PrimeDisk, ControlSony, DiskStatus, OpenDisk::Close
    .byte 5, ".Sony"

;; The routines whose addresses go into the <DISK_VECTORS> from <MeasureSpeedVector> on, as words from here.
DiskVectors:
    .dbyt MeasureSpeed - DiskVectors, TransferDisk - DiskVectors, FindAddress - DiskVectors
    .dbyt ReadSectorData - DiskVectors, WriteSectorData - DiskVectors, MoveHeads - DiskVectors
    .dbyt PreparePolling - DiskVectors, FindTrack0 - DiskVectors, ControlDisk - DiskVectors
    .dbyt WaitWithTimer - DiskVectors, TransferTrack - DiskVectors, FindSpeeds - DiskVectors

;; What the variables from <DiskVariable::READ_TRIES> to <DiskVariable::EJECTED> start with.
DiskConstants:
    .byte 8, 0, 2, 0, $40, 0, 8, 0
    .dbyt 0, 300, 1500, 4000, 5, 120, 100, 30, 7500
    .dbyt 0, 14400
    .byte $FC, 0

;; Opens the disk's driver: makes its variables and the drive queue with both drives, sets the vectors, and starts
;; <WatchDrives>, which later takes a drive that isn't there out of the queue.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d2, a0-a2 = changed
;; Keeps: d3-d7, a3-a7
.proc OpenDisk
    moveq #DiskVariable::SIZE / 2,d0
    add.l d0,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[DiskVariables].w
    movea.l a0,a2
    move.l a1,[a0]
    move.w [DeviceEntry::REFERENCE,a1],d2
    lea [DrvQHdr].w,a1
    jsr [ClearQueue,pc]

    ; Both drives, with D2 the driver's reference number.
    moveq #DiskVariable::FIRST_DRIVE,d0
    lea [DriveRecord::QUEUE_ENTRY,a2,d0.w],a0
    moveq #1,d0
    bsr QueueDrive
    adda.w #DriveRecord::SIZE,a0
    moveq #LAST_DISK_DRIVE,d0
    bsr QueueDrive

    ; The vectors.
    lea [DiskVectors,pc],a0
    lea [MeasureSpeedVector].w,a1
    moveq #DISK_VECTORS - 1,d1
    jsr [SetVectors,pc]

    ; The variables' values, and the task.
    st [DiskVariable::HOLDS_INTERRUPTS,a2]
    lea [DiskVariable::READ_TRIES,a2],a1
    lea [DiskConstants,pc],a0
    moveq #CONSTANT_BYTES,d0
    Trap BlockMove
    lea [DiskVariable::WATCH_TASK,a2],a0
    move.w #VERTICAL_BLANKING_TASK,[Task::TYPE,a0]
    lea [WatchDrives,pc],a1
    move.l a1,[Task::ROUTINE,a0]
    move.w #WATCH_START_TICKS,[Task::COUNT,a0]
    Trap VInstall

    ;; Closing the driver does nothing here. <CloseFileOrDriver> marks it as closed.
    Close:
    rts
.endproc

;; Puts a drive into the drive queue. Goes on into <AddDrive>.
;; In: a0 = its <Drive>, d0 = its number, a word, d2 = the driver's reference number, a word
;; Out: d0 = changed, a1 = <DrvQHdr>
;; Keeps: d1-d7, a0, a2-a7
.proc QueueDrive
    swap d0
    move.w d2,d0
.endproc

;; Adds a drive to the drive queue: the AddDrive trap.
;; In: d0 = the drive's number in the high word, and its driver's in the low one, a0 = the drive's entry (<Drive>)
;; Out: a1 = <DrvQHdr>
;; Keeps: d0-d7, a0, a2-a7
.proc AddDrive
    move.l d0,[Drive::NUMBER,a0]
    lea [DrvQHdr].w,a1
    jmp [Enqueue,pc]
.endproc

;; Ends a request, with <JIODone>.
;; In: d0 = the result, a word
.proc EndDiskCall
    move.w d0,[DriverError].w
    movea.l [DiskVariables].w,a1
    clr.b [DiskVariable::BUSY,a1]
    movea.l [a1],a1
    move.l [JIODone].w,-[a7]
    rts
.endproc

;; The driver's control calls, through <DiskControlVector>.
.proc ControlSony
    move.l [DiskControlVector].w,-[a7]
    rts
.endproc

;; Does a control call, one of <DiskControl>.
;; In: a0 = the request, an <IoParam>
;; Out: d0 = the result, for a call that has ended, or 0, d1-d7, a0-a6 = changed
.proc ControlDisk
    move.w [IoParam::CONTROL_CODE,a0],d0
    subq.w #CONTROL_KILL,d0
    bne NotKill

    ; Stops the request: turns the motor off, and the timer's interrupt, which would go on with it.
    move sr,-[a7]
    ori #LEVEL_1_HELD,sr
    bsr.w TurnMotorOff
    move.b #1 << TIMER_2_BIT,[Via::INTERRUPT_ENABLE,a2]
    clr.b [DiskVariable::BUSY,a1]
    rte
    NotKill:
    subq.w #DiskControl::EJECT - CONTROL_KILL,d0
    beq Eject
    subq.w #DiskControl::SET_TAGS - DiskControl::EJECT,d0
    bne Unknown
    movea.l [DiskVariables].w,a1
    move.l [IoParam::CONTROL_PARAMETERS,a0],[DiskVariable::TAG_BUFFER,a1]
    bra Done
    Unknown:
    moveq #ERROR_CONTROL,d0
    bra EndDiskCall
    Eject:
    bsr FindRequestDrive
    bne EndDiskCall
    bsr.w TurnMotorOn
    moveq #DriveCommand::EJECT,d0
    bsr.w SetDriveLine
    tst.b [Iwm::STROBE_ON,a0]
    move.w [DiskVariable::EJECT_TIME,a1],d0
    bsr.w StartWait
    move.b [DiskVariable::EJECTED,a1],[DriveRecord::DISK,a1,d1.w]
    tst.b [Iwm::STROBE_OFF,a0]
    moveq #0,d0
    bsr.w TurnMotorOff
    Done:
    moveq #0,d0
    bra EndDiskCall
.endproc

;; The driver's status call: gives the first <STATUS_WORDS> of the drive's <DriveRecord>.
;; In: a0 = the request, an <IoParam>, whose <IoParam::CONTROL_CODE> is <DRIVE_STATUS>
.proc DiskStatus
    moveq #ERROR_STATUS,d0
    cmpi.w #DRIVE_STATUS,[IoParam::CONTROL_CODE,a0]
    bne.w EndDiskCall
    bsr FindRequestDrive
    bne.w EndDiskCall
    lea [IoParam::CONTROL_PARAMETERS,a0],a0
    moveq #STATUS_WORDS,d0
    adda.w d1,a1
    NextWord:
    move.w [a1]+,[a0]+
    subq.w #1,d0
    bgt NextWord
    bra.w EndDiskCall
.endproc

;; Marks the driver as busy, and finds the drive of a request.
;; In: a0 = the request, an <IoParam>
;; Out: d0 = 0, or <ERROR_NO_SUCH_DRIVE>, zero = set for 0, a1 = <DiskVariables>, d1 = the drive's record in them, a
;;   word
;; Keeps: d2-d7, a0, a2-a7
.proc FindRequestDrive
    movea.l [DiskVariables].w,a1
    st [DiskVariable::BUSY,a1]
    move.w [IoParam::VOLUME,a0],d0
    beq NoDrive
    cmpi.w #LAST_DISK_DRIVE,d0
    bgt NoDrive
    move.w d0,[DiskVariable::DRIVE,a1]
    bsr.w PointToDrive::Record
    moveq #0,d0
    rts
    NoDrive:
    moveq #ERROR_NO_SUCH_DRIVE,d0
    rts
.endproc

;; The driver's reads and writes, through <TransferVector>.
.proc PrimeDisk
    move.l [TransferVector].w,-[a7]
    rts
.endproc

;; Reads or writes blocks, track by track. The position is that of the <DeviceEntry>.
;; In: a0 = the request, an <IoParam>
.proc TransferDisk
    ori #LEVEL_1_HELD,sr
    move.w [IoParam::TRAP,a0],d3
    btst #COMPARE_BIT,[IoParam::POSITION_MODE + 1,a0]
    sne [ComparingRead].w
    bsr FindRequestDrive
    bne End
    move.w d3,[DiskVariable::CALL,a1]
    bsr.w SelectDrive
    bsr.w CheckInstalled
    bmi End
    moveq #DriveLine::NO_DISK,d0
    bsr.w ReadDriveLine
    bpl DiskThere
    clr.b [DriveRecord::DISK,a1,d1.w]
    moveq #ERROR_NO_DISK,d0
    bra End
    DiskThere:
    cmpi.b #DISK_USED,[DriveRecord::DISK,a1,d1.w]
    beq CheckWrite

    ; A disk that hasn't been used yet: finds track 0 and the drive's speeds, and whether the disk is protected. The
    ; disk counts as one-sided until one of its sectors is found. So if a write comes before any read, it goes to the
    ; place where a one-sided disk has the block.
    bsr.w TurnMotorOn
    bsr.w GoToTrack0
    bmi MotorOffNow
    bsr.w GetSpeeds
    bne MotorOffNow
    moveq #DriveLine::WRITABLE,d0
    bsr.w ReadDriveLine
    spl [DriveRecord::PROTECTED,a1,d1.w]
    move.b #DISK_USED,[DriveRecord::DISK,a1,d1.w]
    clr.b [DriveRecord::TWO_SIDED,a1,d1.w]
    CheckWrite:
    bsr.w CheckReading
    beq SpinUp
    move.w [BufTgFBkNum].w,[DiskVariable::TAG_BLOCK,a1]
    tst.b [DriveRecord::PROTECTED,a1,d1.w]
    bpl SpinUp
    moveq #ERROR_LOCKED_DISK,d0

    ;; Ends the request, and has the motor go off a while later.
    ;; In: a1 = <DiskVariables>, d0 = the result, a word
    EndCall:
    move.w [DiskVariable::MOTOR_ON_TIME,a1],d2
    bra EndWithMotor
    MotorOffNow:
    moveq #0,d2

    ;; Ends the request.
    ;; In: a1 = <DiskVariables>, d0 = the result, a word, d2 = after how many half seconds the motor goes off, a word
    EndWithMotor:
    move.w d0,-[a7]
    move.w d2,d0
    bsr.w TurnMotorOff
    move.w [a7]+,d0
    End:
    andi #LET_INTERRUPTS,sr
    bra.w EndDiskCall

    ; Gets the motor going at the speed for the track that the heads are over.
    SpinUp:
    move.w [DriveRecord::TRACK,a1,d1.w],d6
    bsr.w SetTrackSpeed
    bsr.w TurnMotorOn::AndWait
    st [DriveRecord::USED,a1,d1.w]

    ; Looks for the side that has the next block, D0, from track 0 on: D3 is the track, D2 the number of blocks up to
    ; the side's end, D4 how many each of the zone's sides has, and D6 other than 0 for the upper side.
    NextTrack:
    movea.l [a1],a2
    movea.l [DeviceEntry::FIRST_REQUEST,a2],a0
    move.l [DeviceEntry::POSITION,a2],d0
    lsr.l #8,d0
    lsr.l #DISK_BLOCK_SHIFT - 8,d0
    moveq #0,d2
    moveq #0,d3
    moveq #TRACKS / ZONE_TRACKS - 1,d7
    moveq #MOST_SECTORS + 1,d4
    NextZone:
    moveq #ZONE_TRACKS - 1,d5
    subq.w #1,d4
    NextOfZone:
    moveq #0,d6
    NextSide:
    add.w d4,d2
    cmp.w d0,d2
    bgt SideFound
    tst.b d6
    bne TrackDone
    move.b [DriveRecord::TWO_SIDED,a1,d1.w],d6
    bne NextSide
    TrackDone:
    addq.w #1,d3
    dbf d5,NextOfZone
    dbf d7,NextZone
    BadParameters:
    moveq #ERROR_PARAMETERS,d0
    bra EndCall
    SideFound:
    tst.b d6
    beq HeadThere
    bset #SIDE_1_BIT,d3
    tst.b [DriveRecord::TWO_HEADS,a1,d1.w]
    bne HeadThere
    moveq #ERROR_ONE_HEAD,d0
    bra EndCall

    ; D4 is the first sector, and D0 how many blocks there are from it to the side's end.
    HeadThere:
    move.w d3,[DiskVariable::TRACK,a1]
    sub.w d2,d0
    add.w d0,d4
    neg.w d0
    move.w d4,[DiskVariable::FIRST_SECTOR,a1]
    move.l [IoParam::COUNT,a0],d5
    move.l [IoParam::ACTUAL,a0],d2
    sub.l d2,d5
    lsr.l #8,d5
    lsr.l #DISK_BLOCK_SHIFT - 8,d5
    beq BadParameters
    cmp.w d5,d0
    ble SetSectors
    move.w d5,d0
    SetSectors:
    moveq #0,d3
    NextSector:
    bset d4,d3
    addq.w #1,d4
    subq.w #1,d0
    bne NextSector
    move.l d3,[DiskVariable::SECTORS,a1]
    move.l [IoParam::BUFFER,a0],d3
    add.l d2,d3
    move.l d3,[DiskVariable::BUFFER,a1]
    lsr.l #8,d2
    lsr.l #DISK_BLOCK_SHIFT - 8,d2
    move.w d2,[DiskVariable::BLOCK,a1]
    move.b [DiskVariable::RECALIBRATIONS,a1],[DiskVariable::RECALIBRATIONS_LEFT,a1]
.endproc

;; Goes to <TransferTrack> through <TransferTrackVector>.
.proc StartTrack
    move.l [TransferTrackVector].w,-[a7]
    rts
.endproc

;; Moves the heads to the track, checks the drive's speed, and reads or writes the sectors that are wanted, in the order
;; in which they go by. Then it goes on with the request's next track, or ends it.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc TransferTrack
    move.b [DiskVariable::SPEED_TRIES,a1],[DiskVariable::SPEEDS_LEFT,a1]
    CheckTrack:
    move.w [DiskVariable::TRACK,a1],d6
    bsr.w GoToTrack
    bmi GoToFailed
    move.b [DiskVariable::READ_TRIES,a1],[DiskVariable::READS_LEFT,a1]

    ; A2 is the time in the <ZoneSpeed> for the track.
    lsr.w #4,d6
    lsl.w #3,d6
    lea [DriveRecord::SPEEDS,a1,d1.w],a2
    lea [ZoneSpeed::TIME,a2,d6.w],a2
    move.l [Ticks].w,d2
    move.l [a2],d0
    beq Measure
    sub.l d2,d0
    neg.l d0
    cmp.l [DiskVariable::SPEED_CHECK_TICKS,a1],d0
    blt SpeedChecked

    ; It is long since the speed was measured, or it never was. D4 is what is measured, and D0 how much to change the
    ; speed.
    Measure:
    move.l d2,[a2]
    lea [Measured,pc],a3
    bra.w MeasureAt::MeanSpeed
    Measured:
    bmi GoToFailed
    move.w -[a2],d0
    lea [SpeedLimits,pc],a0
    lsr.w #1,d6
    adda.w d6,a0
    cmp.w [a0]+,d4
    bgt WrongSpeed
    neg.w d0
    cmp.w [a0],d4
    bgt SpeedChecked
    WrongSpeed:
    sub.w d0,-[a2]
    clr.l [ZoneSpeed::TIME,a2]
    addq.w #1,[DriveRecord::SPEED_CHANGES,a1,d1.w]
    subq.b #1,[DiskVariable::SPEEDS_LEFT,a1]
    bpl CheckTrack
    moveq #ERROR_SPEED,d0
    GoToFailed:
    bra.w TransferFailed::Recalibrate

    ; The next sector.
    SpeedChecked:
    move.b [DiskVariable::SEARCH_TRIES,a1],[DiskVariable::SEARCHES_LEFT,a1]

    ; Finds its address: D1 is its track, D2 its number, and D3 its format. D6 is the drive's record now.
    NextAddress:
    move.l d1,d6
    bsr.w ReadAddress
    bpl AddressFound

    ; <FinishPolling> takes the serial port's bytes off the stack and goes on at the address above them.
    SectorFailed:
    pea [TransferFailed,pc]
    bra Finish
    AddressFound:
    cmp.w [DiskVariable::TRACK,a1],d1
    beq RightTrack
    moveq #ERROR_WRONG_TRACK,d0
    pea [TransferFailed::Recalibrate,pc]
    Finish:
    bra.w FinishPolling
    RightTrack:
    move.l [DiskVariable::SECTORS,a1],d0
    btst d2,d0
    bne Wanted

    ; Not wanted. Which sectors go by first is left to chance.
    addq.l #1,[RndSeed].w
    moveq #ERROR_NO_SECTOR,d0
    pea [PassSector,pc]
    bra Finish
    Wanted:
    move.w d2,[DiskSector].w

    ; A sector that is wanted. A0 is where its data is, and D0 the block's number in the request, for the tags.
    cmpi.b #ONE_SIDED_FORMAT,d3
    sgt [DriveRecord::TWO_SIDED,a1,d6.w]
    sub.w [DiskVariable::FIRST_SECTOR,a1],d2
    move.w d2,d1
    asl.l #8,d1
    add.l d1,d1
    add.l [DiskVariable::BUFFER,a1],d1
    movea.l d1,a0
    move.w [DiskVariable::BLOCK,a1],d1
    add.w d2,d1
    move.w d1,d0
    add.w d1,d1
    add.w d0,d1
    asl.w #2,d1
    move.w d1,[DiskVariable::TAG_OFFSET,a1]

    ; A write, with the tags of the buffer, or those of the block before with the file's block set.
    bsr.w CheckReading
    beq ReadIt
    move.l [DiskVariable::TAG_BUFFER,a1],d3
    beq NumberTags
    movea.l d3,a1
    adda.w d1,a1
    lea [BufTgFNum].w,a2
    move.l [a1]+,[a2]+
    move.l [a1]+,[a2]+
    move.l [a1]+,[a2]+
    bra WriteIt
    NumberTags:
    add.w [DiskVariable::TAG_BLOCK,a1],d0
    move.w d0,[BufTgFBkNum].w
    move.l [Time].w,[BufTgDate].w
    WriteIt:
    bsr.w WriteSector
    bne.w SectorFailed
    bra SectorMoved
    ReadIt:
    bsr.w ReadSector
    bne.w SectorFailed
    movea.l [DiskVariables].w,a1
    move.l [DiskVariable::TAG_BUFFER,a1],d0
    beq SectorMoved
    movea.l d0,a0
    adda.w [DiskVariable::TAG_OFFSET,a1],a0
    lea [BufTgFNum].w,a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    SectorMoved:
    pea [PassBlock,pc]
.endproc

;; Gives the bytes that came to serial port A meanwhile, which are on the stack, to the serial driver's routine in
;; <DiskHook>, and takes them off the stack.
;; In: (a7) = the return address and, after it, the bytes, as <PreparePolling> has counted them
;; Out: a1 = <DiskVariables>, d1 = the drive's record in them, a word, a4 = the return address, (a7) = what was before
;;   the bytes
;; Keeps: d0, d2-d3, a0
.proc FinishPolling
    movea.l [a7]+,a4
    pea [Given,pc]
    move.l [DiskHook].w,-[a7]
    beq NoHook
    movea.l [DiskVariables].w,a1
    movem.l d0/d2-d3/a0/a4,[DiskVariable::REGISTERS,a1]
    rts
    Given:
    bsr.w PointToDrive::Record
    movem.l [DiskVariable::REGISTERS,a1],d0/d2-d3/a0/a4
    jmp [a4]
    NoHook:
    movea.l [PolledBytesEnd].w,a7
    bsr.w PointToDrive::Record
    jmp [a4]
.endproc

;; Checks if the request is a read.
;; In: a1 = <DiskVariables>
;; Out: zero = set for a read
;; Keeps: d0-d7, a0-a7
.proc CheckReading
    cmpi.b #READ_CALL,[DiskVariable::CALL + 1,a1]
    rts
.endproc

;; Goes on after a sector that has been read or written: with the track's next one, the next track, or the request's
;; end.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc PassBlock
    tst.b [DiskVariable::HOLDS_INTERRUPTS,a1]
    bne StillHeld
    andi #LET_INTERRUPTS,sr
    StillHeld:
    bsr CheckReading

    ; After a write, a 68000 leaves the disk alone for a while.
    beq CountBlock
    tst.b [CPUFlag].w
    bne CountBlock
    bsr.w WaitForNext
    CountBlock:
    movea.l [a1],a2
    movea.l [DeviceEntry::FIRST_REQUEST,a2],a0
    moveq #DISK_BLOCK_BYTES >> 8,d0
    asl.l #8,d0
    add.l d0,[DeviceEntry::POSITION,a2]
    add.l d0,[IoParam::ACTUAL,a0]
    move.l [DiskVariable::SECTORS,a1],d0
    move.w [DiskSector].w,d2
    bclr d2,d0
    move.l d0,[DiskVariable::SECTORS,a1]
    bne.w TransferTrack::SpeedChecked
    move.l [IoParam::ACTUAL,a0],d0
    cmp.l [IoParam::COUNT,a0],d0
    blt.w TransferDisk::NextTrack
    moveq #0,d0
    End:
    bra.w TransferDisk::EndCall
.endproc

;; Goes on after an error of a sector: waits for it again, a few times, and then starts the track again from track 0.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0 = the error, a word
.proc TransferFailed
    addq.w #1,[DriveRecord::ERRORS,a1,d1.w]
    subq.b #1,[DiskVariable::READS_LEFT,a1]
    bpl.w TransferTrack::SpeedChecked

    ;; Moves the heads to track 0 and starts the track again, unless that has been done often enough.
    ;; In: a1 = <DiskVariables>, d0 = the error, a word
    Recalibrate:
    andi #LET_INTERRUPTS,sr
    subq.b #1,[DiskVariable::RECALIBRATIONS_LEFT,a1]
    ble GiveUp
    bsr.w GoToTrack0
    bmi GiveUp
    bsr.w GetSpeeds
    bpl.w StartTrack
    GiveUp:
    bra PassBlock::End
.endproc

;; Goes on after a sector that isn't wanted: waits for the next one, but not for ever.
;; In: a1 = <DiskVariables>, d0 = <ERROR_NO_SECTOR>, a word
.proc PassSector
    subq.b #1,[DiskVariable::SEARCHES_LEFT,a1]
    bmi TransferFailed::Recalibrate
    bsr.w WaitForNext
    bra.w TransferTrack::NextAddress
.endproc
