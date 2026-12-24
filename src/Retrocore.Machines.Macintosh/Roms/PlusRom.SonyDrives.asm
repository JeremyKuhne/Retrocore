; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the disk's driver, its drives ($4185AC-$418BDD, $434F46-$43561B and $435112-$43586F)
;;
;; What the driver (PlusRom.SonyDriver.asm) does with the drives before it can read a disk: it sets their lines, runs
;; their motors, moves their heads, and looks for new disks. A drive has registers of one bit, which it chooses by the
;; IWM's lines CA0 to CA2 and the VIA's line SEL. A read gives a register's value on the line SENSE (<DriveLine>), and a
;; pulse on LSTRB writes CA2 to one (<DriveCommand>).
;;
;; A drive of 400 KB has no speed of its own: it takes that of the bytes that the hardware sends it, one with each line
;; of the screen (<SpeedBytes>). The driver finds out by the drive's tachometer which bytes give which speed. A drive of
;; 800 KB knows its speeds itself, and tells when it is ready.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), has the registers.

;; The registers of a drive that the driver reads, as the lines CA1, CA0, SEL and CA2 choose them, bits 3 to 0. A value
;; has bit 7 set if what the name says is true. Those of the data are only chosen, for the IWM to read or write the
;; head.
.enum DriveLine
    ;; The data of the lower head.
    ;; Also: RDDATA0 (INSIDEMAC3)
    HEAD_0 = 1
    ;; There is no disk in the drive.
    ;; Also: CSTIN (INSIDEMAC3)
    NO_DISK = 2
    ;; The data of the upper head.
    ;; Also: RDDATA1 (INSIDEMAC3)
    HEAD_1 = 3
    .if FDHD_ROM
    ;; The drive is a SuperDrive, which reads and writes MFM too.
    SUPER_DRIVE = 5
    ;; The drive is set for MFM (<DriveCommand::SET_MFM>).
    IS_MFM = 7
    .endif
    ;; The heads are not stepping.
    ;; Also: STEP (INSIDEMAC3)
    STEP_DONE = 4
    ;; The disk isn't protected from writing.
    ;; Also: WRTPRT (INSIDEMAC3)
    WRITABLE = 6
    ;; The motor is off.
    ;; Also: MOTORON (INSIDEMAC3)
    MOTOR_IS_OFF = 8
    ;; The drive has two heads.
    ;; Also: SIDES (INSIDEMAC3)
    TWO_HEADS = 9
    ;; The heads are not over track 0.
    ;; Also: TK0 (INSIDEMAC3)
    NOT_TRACK_0 = $0A
    ;; The motor hasn't got to its speed, or the heads haven't settled. Only a drive with <DriveLine::OWN_SPEED> says
    ;; so.
    NOT_READY = $0B
    ;; There is no drive.
    ;;
    ;; *Inside Macintosh* gives DRVIN the lines of <DriveLine::OWN_SPEED>.
    NO_DRIVE = $0D
    ;; The disk has been changed since <DriveCommand::CLEAR_CHANGED>. Only the Macintosh SE's driver asks.
    CHANGED = $0C
    ;; The motor's tachometer: 60 pulses for each turn. A SuperDrive that is set for MFM gives one pulse for each turn
    ;; here, the index.
    ;; Also: TACH (INSIDEMAC3)
    TACHOMETER = $0E
    ;; The drive regulates its speed itself, and has <DriveLine::NOT_READY>. A SuperDrive says here that its disk isn't
    ;; one of high density.
    OWN_SPEED = $0F
.endenum

;; What a pulse on LSTRB has a drive do, by the same lines.
.enum DriveCommand
    ;; The steps go to higher tracks from now on.
    ;; Also: DIRTN (INSIDEMAC3)
    STEP_INWARD = 0
    ;; The steps go towards track 0 from now on.
    STEP_OUTWARD = 1
    ;; Has the drive forget that its disk was changed, <DriveLine::CHANGED>.
    CLEAR_CHANGED = 3
    ;; Moves the heads by a track.
    STEP = 4
    .if FDHD_ROM
    ;; Sets a SuperDrive for MFM.
    SET_MFM = 6
    ;; Sets a SuperDrive for GCR, the disks of 400 and 800 KB.
    SET_GCR = 7
    .endif
    ;; Turns the motor on.
    TURN_MOTOR_ON = 8
    ;; Turns the motor off.
    TURN_MOTOR_OFF = 9
    ;; Ejects the disk.
    ;; Also: EJECT (INSIDEMAC3)
    EJECT = $0D
.endenum

;; The fastest speed that <SetTrackSpeed> asks for, and the fastest that <FindSpeeds> finds.
FASTEST_SPEED = 440
FASTEST_FOUND = 399

;; The bytes for the speeds go by tens, and a frame has 37 of these.
SPEED_BYTES_GROUP = 10
SPEED_BYTES_GROUPS = SOUND_WORDS / SPEED_BYTES_GROUP

;; The byte for the fastest speed. The bytes are those of a counter in the hardware that goes through its values in the
;; order of a shift register with feedback, so the next byte up in speed isn't the next number.
FASTEST_BYTE = $1E

;; The bit that is shifted into a speed's byte.
SPEED_SHIFT_BIT = 5

;; Of the IWM's status, its mode, and with it, whether a drive is on.
IWM_MODE_AND_DRIVE = $3F

;; How often the driver tries to set the IWM's mode, in 65,536s.
IWM_MODE_TRIES = 2

;; How long a drive that knows when it is ready is left alone before it is asked, after its motor is turned on, and
;; after the heads have moved, and how long between two times: in tenths of a millisecond.
NEW_MOTOR_TIME = 750
NEW_SETTLE_TIME = 5
READY_LOOK_TIME = 10

;; How often such a drive is asked, less 1.
READY_LOOKS = 1000

;; How long such a drive takes to be ready for its first track, in tenths of a millisecond.
NEW_DRIVE_TIME = 8000
.if FDHD_ROM

;; How long the driver waits once a motor that was off is ready, unless the last request for data was a read: 0.6
;; seconds, in tenths of a millisecond.
WRITE_MOTOR_TIME = 6000

;; The 68000's instruction NOP.
NOP_INSTRUCTION = $4E71
.endif

;; How often the driver looks whether a step is done, less 1. <FindTrack0> takes one step less at most.
STEP_LOOKS = 80

;; How many of a tenth of a millisecond a millisecond has, for the <TimeManager>, and the shortest time it is given.
TENTHS = 10

;; The number of the PrimeTime trap.
PRIME_TIME_TRAP = $5A

;; The two speeds that <FindSpeeds> tries.
SLOW_TRY = 128
FAST_TRY = 256

;; How many measurements <MeasureAt::MeanSpeed> takes, and how many of the tachometer's pulses each has.
MEASUREMENTS = 4
PULSES = 15

;; What <MeasureAt::MeanSpeed> divides by half the mean time of <PULSES> pulses, in the VIA's counts. The speed is then
;; about 11.4 times the turns in a minute.
SPEED_DIVIDEND = $04000000

;; Finds the hardware and the drive's record. In the Macintosh SE, a drive's number is given to it when the driver is
;; opened, and `DiskVariable::DRIVES` says which drive has it; for this entry <DiskVariable::DRIVE> is the drive itself,
;; but nothing uses it.
;; Out: a0 = the IWM, <IwmBase>, a1 = <DiskVariables>, a2 = the VIA, <ViaBase>, d1 = the record of <DiskVariable::DRIVE>
;;   in A1's variables, a word
;; Keeps: d0, d2-d7, a3-a7
.proc PointToDrive
    .if SE_ROM
    movea.l [IwmAddress].w,a0
    movea.l [ViaAddress].w,a2
    bsr GetNumber
    move.w [DriveRecords - 2,pc,d1.w],d1
    rts

    ;; The same by the drive's number, which <DiskVariable::DRIVE> usually is.
    ;; Out: a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word
    ;; Keeps: d0, d2-d7, a3-a7
    ByNumber:
    .endif
    movea.l [IwmAddress].w,a0
    movea.l [ViaAddress].w,a2

    ;; Finds the drive's record.
    ;; Out: a1 = <DiskVariables>, d1 = the record of <DiskVariable::DRIVE> in them, a word
    ;; Keeps: d0, d2-d7, a0, a2-a7
    Record:
    .if SE_ROM
    bsr GetNumber
    lea [DiskVariable::DRIVES,a1],a1
    move.w [0,a1,d1.w],d1
    .if FDHD_ROM
    movea.l [DiskVariables].w,a1
    .endif
    .else
    movea.l [DiskVariables].w,a1
    move.w [DiskVariable::DRIVE,a1],d1
    .endif
    add.w d1,d1
    move.w [DriveRecords - 2,pc,d1.w],d1
    .if SE_ROM
    .if FDHD_ROM = 0
    movea.l [DiskVariables].w,a1
    .endif
    rts
    GetNumber:
    movea.l [DiskVariables].w,a1
    move.w [DiskVariable::DRIVE,a1],d1
    cmpi.w #LAST_DRIVE_NUMBER,d1
    .if FDHD_ROM
    bls Double
    moveq #LAST_DRIVE_NUMBER,d1
    .else
    ble Double
    move.w #LAST_DRIVE_NUMBER,d1
    .endif
    Double:
    add.w d1,d1
    .endif
    rts
.endproc

;; Sets a drive's lines, for a register or a command.
;; In: d0 = one of <DriveLine> or <DriveCommand>, a byte, in the Macintosh SE FDHD a word
;; Out: d0 = 0, a byte, but as it was if the Macintosh SE FDHD's SWIM is an ISM, a0 = the IWM, a1 = <DiskVariables>, a2
;;   = the VIA, d1 = the drive's record in A1's variables, a word
;; Keeps: d2-d7, a3-a7
.proc SetDriveLine
    .if SE_ROM
    bsr PointToDrive::ByNumber
    .else
    bsr PointToDrive
    .endif
    .if FDHD_ROM
    tst.b [DiskVariable::IS_ISM,a1]
    bmi.w SetIsmDriveLine
    .endif

    ; CA0 and CA1 stay on while SEL changes, so that the drive doesn't see some other register in between.
    tst.b [Iwm::CA0_ON,a0]
    tst.b [Iwm::CA1_ON,a0]
    lsr.b #1,d0
    bcc NoCa2
    tst.b [Iwm::CA2_ON,a0]
    bra Sel
    NoCa2:
    tst.b [Iwm::CA2_OFF,a0]
    Sel:
    lsr.b #1,d0
    bcc NoSel
    bset #PortA::HEAD_SELECT_BIT,[Via::BUFFER_A,a2]
    bra Ca0
    NoSel:
    bclr #PortA::HEAD_SELECT_BIT,[Via::BUFFER_A,a2]
    Ca0:
    lsr.b #1,d0
    bcs Ca1

    ; CA0 off.
    tst.b [a0]
    Ca1:
    lsr.b #1,d0
    bcs Done
    tst.b [Iwm::CA1_OFF,a0]
    Done:
    rts
.endproc

;; Reads one of a drive's registers.
;; In: d0 = one of <DriveLine>, a byte, in the Macintosh SE FDHD a word
;; Out: d0 = its value in bit 7, a byte, negative = set for 1, a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA,
;;   d1 = the drive's record in A1's variables, a word
;; Keeps: d2-d7, a3-a7
.proc ReadDriveLine
    bsr SetDriveLine

    ;; Reads the register that the lines are set for.
    ;; In: a0 = the IWM, and in the Macintosh SE FDHD a1 = <DiskVariables>
    ;; Out: d0 = its value in bit 7, a byte, negative = set for 1
    ;; Keeps: d1-d7, a0-a7
    Again:
    .if FDHD_ROM
    tst.b [DiskVariable::IS_ISM,a1]
    bmi.w ReadIsmDriveLine
    .endif
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    tst.b [Iwm::Q6_ON,a0]
    move.b [Iwm::Q7_OFF,a0],d0
    tst.b [Iwm::Q6_OFF,a0]
    move [a7]+,sr
    tst.b d0
    rts
.endproc

;; Has a drive do something.
;; In: d0 = one of <DriveCommand>, a byte, in the Macintosh SE FDHD a word
;; Out: d0 = 0, a byte, but as it was if the Macintosh SE FDHD's SWIM is an ISM, a0 = the IWM, a1 = <DiskVariables>, a2
;;   = the VIA, d1 = the drive's record in A1's variables, a word
;; Keeps: d2-d7, a3-a7
.proc CommandDrive
    bsr SetDriveLine

    ;; Has a drive do what the lines are set for, with a pulse on LSTRB.
    ;; In: a0 = the IWM, and in the Macintosh SE FDHD a1 = <DiskVariables>
    ;; Keeps: d0-d7, a0-a7
    Again:
    .if FDHD_ROM
    tst.b [DiskVariable::IS_ISM,a1]
    bmi.w PulseIsmDriveLine
    .endif
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    tst.b [Iwm::STROBE_ON,a0]
    nop
    nop
    tst.b [Iwm::STROBE_OFF,a0]
    move [a7]+,sr
    rts
.endproc

;; Checks if the selected drive is a hard disk of the Hard Disk 20's kind: it doesn't answer as a drive for disks, and
;; has 1 and 0 on two other lines.
;; Out: negative = clear for a hard disk, d0-d1, a0-a2 = changed
;; Keeps: d2-d7, a3-a7
.proc CheckHardDisk
    moveq #DriveLine::NO_DRIVE,d0
    bsr ReadDriveLine
    bpl NoHardDisk

    ; CA0 off: CA1 and CA2 are on. Then CA1 off: CA0 and CA2 are on.
    tst.b [a0]
    bsr ReadDriveLine::Again
    bpl NoHardDisk
    tst.b [Iwm::CA0_ON,a0]
    tst.b [Iwm::CA1_OFF,a0]
    bsr ReadDriveLine::Again
    bra Checked
    NoHardDisk:
    moveq #-1,d0
    Checked:
    rts
.endproc

;; Sets the speed for a track, and works out how long the motor takes to get there.
;; In: d6 = the track, 0 to 79, or one below 0 if it isn't known, a word
;; Out: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0, d2, a0 = changed
;; Keeps: d3-d7, a2-a7
.proc SetTrackSpeed
    bsr.w PointToDrive::Record

    ; The zone's <ZoneSpeed>.
    move.w d6,d2
    lsr.w #4,d2
    lsl.w #3,d2
    add.w d1,d2
    move.w [DriveRecord::SPEEDS,a1,d2.w],d2
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi Slowest
    tst.w d2
    bpl CheckFastest
    Slowest:
    moveq #0,d2
    CheckFastest:
    cmpi.w #FASTEST_SPEED,d2
    ble FindTime
    move.w #FASTEST_SPEED,d2

    ; The time goes with the difference, 32 for each step, in the driver's limits. It is added to what is left of the
    ; last one.
    FindTime:
    move.w [LastDriveSpeed].w,d0
    bpl Known
    move.w [DiskVariable::MOST_SPEED_TIME,a1],d0
    bra AddTime
    Known:
    sub.w d2,d0
    beq.w PointToDrive::Record
    bpl Faster
    neg.w d0
    Faster:
    lsl.w #5,d0
    cmp.w [DiskVariable::LEAST_SPEED_TIME,a1],d0
    bgt AddTime
    move.w [DiskVariable::LEAST_SPEED_TIME,a1],d0
    AddTime:
    add.w [DiskVariable::SPEED_WAIT,a1],d0
    cmp.w [DiskVariable::MOST_SPEED_TIME,a1],d0
    blt SetTime
    move.w [DiskVariable::MOST_SPEED_TIME,a1],d0
    SetTime:
    move.w d0,[DiskVariable::SPEED_WAIT,a1]

    ;; Sets a speed.
    ;; In: d2 = the speed, 0 to <FASTEST_SPEED>, a word
    ;; Out: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0, d2, a0 = changed
    ;; Keeps: d3-d7, a2-a7
    Write:
    move.w d2,[LastDriveSpeed].w

    ; D0 is the byte that is just slower than the speed, and D1 the one that is just faster, or it.
    movem.l d3-d6/a2,-[a7]
    subi.w #FASTEST_SPEED,d2
    neg.w d2
    ext.l d2
    divu #SPEED_BYTES_GROUP,d2
    moveq #FASTEST_BYTE,d0
    NextByte:
    move.b d0,d1
    move.b d0,d3
    lsr.b #1,d0
    eor.b d0,d3
    lsr.b #1,d3
    bcc Shifted
    bset #SPEED_SHIFT_BIT,d0
    Shifted:
    dbf d2,NextByte

    ; D5 has a bit for each of ten bytes, set where it is the slower one.
    swap d2
    move.b [SlowerBytes,pc,d2.w],d5
    asl.w #8,d5
    move.b [SlowerBytes + 1,pc,d2.w],d5
    moveq #SPEED_BYTES_GROUPS - 1,d3
    movea.l [SpeedBytesInUse].w,a0
    movea.l [SpeedBytes].w,a2
    NextGroup:
    moveq #SPEED_BYTES_GROUP - 1,d2
    move.w d5,d4
    NextInGroup:
    lsl.w #1,d4
    bcc Fast
    move.b d0,d6
    bra Store
    Fast:
    move.b d1,d6
    Store:
    .if CLASSIC_ROM
    jsr [ClassicFar::StoreSpeed,pc]
    .else
    move.b d6,[a0]
    move.b d6,[a2]
    .endif
    addq.w #2,a0
    addq.w #2,a2
    dbf d2,NextInGroup
    dbf d3,NextGroup
    movem.l [a7]+,d3-d6/a2
    bra.w PointToDrive::Record
.endproc

;; Which of ten bytes are the slower ones, for a speed that is 0 to 9 steps below a byte's: the first ten bits from this
;; number's byte on.
SlowerBytes:
    .byte %00000000, %00100000, %00100001, %00100100, %10010100, %10101010, %10110101, %10110111
    .byte %01111011, %11111111, %01000000, 0

;; Sets the speed for a track and moves the heads there, through <SeekVector>.
;; In: d6 = the track, with or without <SIDE_1_BIT>, a word
.proc GoToTrack
    bclr #SIDE_1_BIT,d6
    bsr.w SetTrackSpeed
    move.l [SeekVector].w,-[a7]
    rts
.endproc

;; Moves the heads to a track, and waits until they have settled and the speed is right.
;; In: d6 = the track, 0 to 79, a word, DiskVariable::SPEED_WAIT = how long the speed takes yet
;; Out: d0 = the track, or one of the errors, a word, negative = set for an error, a1 = <DiskVariables>, d1-d2, d5, d7,
;;   a0, a2, a4-a6 = changed, in the Macintosh SE FDHD d4 too
;; Keeps: d3, d6, a3
.proc MoveHeads
    movea.l [a7]+,a6
    bsr.w PointToDrive::Record
    move.w [DriveRecord::TRACK,a1,d1.w],d7
    bpl Known
    bsr.w GoToTrack0
    move.w d0,d7
    bra Moved
    .if FDHD_ROM

    ; D5 is how many steps there are, less 1. All go the same way.
    Known:
    moveq #DriveCommand::STEP_INWARD,d0
    move.w d6,d5
    sub.w d7,d5
    beq WaitForSpeed
    bgt SetDirection
    moveq #DriveCommand::STEP_OUTWARD,d0
    neg.w d5
    SetDirection:
    bsr.w CommandDrive
    moveq #ERROR_STEP,d7
    subq.w #1,d5
    NextStep:
    moveq #DriveLine::STEP_DONE,d0
    bsr.w ReadDriveLine
    bpl Moved
    bsr.w CommandDrive::Again
    bsr WaitStep
    dbf d5,NextStep
    move.w d6,d7
    .else
    Known:
    cmp.w d6,d7
    beq WaitForSpeed
    NextStep:
    moveq #DriveCommand::STEP_INWARD,d0
    moveq #1,d1
    move.w d7,d2
    sub.w d6,d2
    beq Moved
    bmi Step
    moveq #DriveCommand::STEP_OUTWARD,d0
    moveq #-1,d1
    Step:
    add.w d1,d7
    bsr.w CommandDrive
    move.w d7,[DriveRecord::TRACK,a1,d1.w]
    moveq #DriveLine::STEP_DONE,d0
    bsr.w ReadDriveLine
    bmi Ready
    moveq #ERROR_STEP,d7
    bra Moved
    Ready:
    bsr.w CommandDrive::Again
    bsr WaitStep
    bra NextStep
    .endif
    Moved:
    bsr.w PointToDrive::Record
    move.w d7,[DriveRecord::TRACK,a1,d1.w]
    .if FDHD_ROM

    ; The ISM's parameters go by the track.
    tst.b [DiskVariable::IS_ISM,a1]
    bpl Settle
    bsr.w SetIsmParameters
    beq Settle
    move.w d0,d7
    Settle:
    .endif
    move.w [DiskVariable::SETTLE_TIME,a1],d0
    moveq #NEW_SETTLE_TIME,d2
    NearCall WaitUntilReady
    WaitForSpeed:
    move.w [DiskVariable::SPEED_WAIT,a1],d0
    moveq #0,d2
    NearCall WaitUntilReady
    move.w d7,d0
    jmp [a6]
.endproc

;; Waits until a step is done: for <DiskVariable::STEP_TIME>, or until a drive that regulates its speed itself says so.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc WaitStep
    move.w [DiskVariable::STEP_TIME,a1],d0
    bsr WaitOldDrive
    .if FDHD_ROM
    moveq #STEP_LOOKS,d2
    .else
    moveq #STEP_LOOKS,d5
    .endif
    LookAgain:
    moveq #DriveLine::STEP_DONE,d0
    bsr.w ReadDriveLine
    .if FDHD_ROM
    dbmi d2,LookAgain
    .else
    dbmi d5,LookAgain
    .endif
    rts
.endproc

;; Waits, if the drive doesn't regulate its speed itself, and then returns to the caller's caller. With another drive,
;; it returns to the caller at once.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0 = how long, in tenths of a millisecond, a word
.proc WaitOldDrive
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    .if FDHD_ROM
    bmi NoWait
    addq.w #4,a7
    tst.w d0
    bne StartWait
    .else
    bpl OldDrive
    rts
    OldDrive:
    addq.w #4,a7
    tst.w d0
    beq NoWait
    bra StartWait
    .endif
    NoWait:
    rts
.endproc

;; Waits until the motor is up to speed and the heads have settled.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0 = how long a drive without its own speed takes,
;;   a word, d2 = how long to wait before another one is asked, a word: both in tenths of a millisecond
.proc WaitUntilReady
    bsr WaitOldDrive
    movea.l [a7]+,a4
    move.w #READY_LOOKS,d5
    move.w d2,d0
    beq LookAgain
    WaitMore:
    bsr StartWait
    LookAgain:
    moveq #DriveLine::NOT_READY,d0
    bsr.w ReadDriveLine
    bpl Ready
    moveq #READY_LOOK_TIME,d0
    dbf d5,WaitMore
    Ready:
    clr.w [DiskVariable::SPEED_WAIT,a1]
    jmp [a4]
.endproc

;; Goes to <WaitWithTimer> through <DiskWaitVector>. The Macintosh SE FDHD goes there at once, unless the vector's
;; routine starts with NOP: so a routine that a program made for an older ROM's driver isn't called, but one that knows
;; this ROM is.
.proc StartWait
    .if FDHD_ROM
    move.l a0,-[a7]
    movea.l [DiskWaitVector].w,a0
    cmpi.w #NOP_INSTRUCTION,[a0]
    movea.l [a7]+,a0
    bne WaitWithTimer
    .endif
    move.l [DiskWaitVector].w,-[a7]
    rts
.endproc

;; Has the <TimeManager> go on with the caller after a while, and returns to the caller's caller, with 0 in D0.
;; In: d0 = how long, in tenths of a millisecond, a word, in the Macintosh SE a1 = <DiskVariables>
;; Out: d0 = 0, a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word: all
;;   this when the caller goes on, d2 = changed
;; Keeps: d3-d7, a3-a6
.proc WaitWithTimer
    .if SE_ROM
    movem.l d3-d7/a3-a6,[DiskVariable::REGISTERS,a1]
    move.l [a7]+,[DiskResume].w
    .endif
    bsr StartDiskTimer
    .if SE_ROM
    bra Leave
    Return:
    movem.l d3-d7/a3-a6,[DiskVariable::REGISTERS,a1]
    .endif

    ;; Goes on with the caller when the task of <StartDiskTimer> runs, and returns to the caller's caller, with
    ;; interrupts on.
    ;; In: a1 = <DiskVariables>
    .if SE_ROM = 0
    Return:
    .endif
    move.l [a7]+,[DiskResume].w
    .if SE_ROM
    Leave:
    .endif
    moveq #0,d0
    .if SE_ROM = 0
    movem.l d3-d7/a3-a6,[DiskVariable::REGISTERS,a1]
    .endif
    andi #LET_INTERRUPTS,sr
    rts
.endproc

;; Starts the driver's task of the <TimeManager>, and takes its time off <DiskVariable::SPEED_WAIT>.
;; In: d0 = how long, in tenths of a millisecond, a word: at least a millisecond is taken, and the rest of one is left
;;   out
;; Out: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0, a0 = changed
;; Keeps: d2-d7, a2-a7
.proc StartDiskTimer
    movea.l [DiskVariables].w,a1
    sub.w d0,[DiskVariable::SPEED_WAIT,a1]
    bgt Left
    clr.w [DiskVariable::SPEED_WAIT,a1]
    Left:
    lea [DiskVariable::WAIT_TASK,a1],a0
    lea [ResumeDisk,pc],a1
    move.l a1,[Task::ROUTINE,a0]
    andi.l #$0000FFFF,d0
    cmpi.w #TENTHS,d0
    bcc LongEnough
    moveq #TENTHS,d0
    LongEnough:
    divu #TENTHS,d0
    ext.l d0

    ; Calls the trap's routine, and not the trap.
    movea.l [SystemTable + 4 * PRIME_TIME_TRAP].w,a1
    jsr [a1]
    .if FDHD_ROM
    bra.w PointToDrive::Record
    .else
    bsr.w PointToDrive::Record
    rts
    .endif
.endproc

;; The driver's task of the <TimeManager>: goes on where the driver waits, at <DiskResume>, with 0 in D0.
;; Keeps: d0-d7, a0-a6
.proc ResumeDisk
    movem.l d0-d7/a0-a6,-[a7]
    .if SE_ROM
    bsr.w PointToDrive::ByNumber
    .else
    bsr.w PointToDrive
    .endif
    movem.l [DiskVariable::REGISTERS,a1],d3-d7/a3-a6
    moveq #0,d0
    bsr.w WaitPulse::Resume
    movem.l [a7]+,d0-d7/a0-a6
    rts
.endproc

.if SE_ROM = 0

;; Forgets what is in the cache if it is of the drive that is used.
;; In: a1 = <DiskVariables>
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc ForgetCachedTrack
    move.w [DiskVariable::CACHED_DRIVE,a1],d0
    cmp.w [DiskVariable::DRIVE,a1],d0
    bne Done
    clr.w [DiskVariable::CACHED_DRIVE,a1]
    Done:
    rts
.endproc
.endif

;; Goes to <FindTrack0> through <FindTrack0Vector>.
.proc GoToTrack0
    move.l [FindTrack0Vector].w,-[a7]
    rts
.endproc

;; Sets the IWM's mode, if it hasn't got it, and moves the heads to track 0. The Macintosh SE FDHD makes the SWIM an ISM
;; or an IWM first, as the disk needs it, and turns the motor on.
;; Out: d0 = 0, or one of the errors, a word, negative = set for an error, a0 = the IWM, a1 = <DiskVariables>, a2 = the
;;   VIA, d1 = the drive's record in A1's variables, d2, d5, d7, a4-a5 = changed, in the Macintosh SE FDHD d4 too. For
;;   <ERROR_IWM> it doesn't return: D1 is odd then, and writing the track with it is an address error. The Macintosh SE
;;   doesn't have that mistake
;; Keeps: d3, d6, a3, a6
.proc FindTrack0
    movea.l [a7]+,a5
    .if SE_ROM
    bsr.w PointToDrive::ByNumber
    bsr.w ForgetCachedTrack
    .if FDHD_ROM
    bsr.w ChooseDiskChip
    bne Done
    bsr.w TurnMotorOn::AndWait
    .else
    bsr SetIwmMode
    bne Done
    .endif
    .else
    bsr.w PointToDrive
    bsr ForgetCachedTrack
    moveq #IWM_MODE_AND_DRIVE,d1
    tst.b [Iwm::Q6_ON,a0]
    move.b [Iwm::Q7_OFF,a0],d0
    tst.b [Iwm::Q6_OFF,a0]
    and.b d1,d0
    cmp.b d1,d0
    beq ModeRight
    moveq #IWM_MODE_TRIES,d2
    swap d2
    TryMode:
    moveq #IWM_MODE,d1
    moveq #ERROR_IWM,d0
    subq.l #1,d2
    bmi Done
    tst.b [Iwm::MOTOR_OFF,a0]

    ; The mode can only be set when the drive is off.
    tst.b [Iwm::Q6_ON,a0]
    move.b [Iwm::Q7_OFF,a0],d0
    btst #IWM_DRIVE_ON_BIT,d0
    bne TryMode
    and.b d1,d0
    cmp.b d1,d0
    beq ModeSet
    move.b d1,[Iwm::Q7_ON,a0]
    tst.b [Iwm::Q7_OFF,a0]
    bra TryMode
    ModeSet:
    tst.b [Iwm::Q6_OFF,a0]
    bsr TurnMotorOn::AndWait
    .endif
    ModeRight:
    moveq #STEP_LOOKS,d7
    .if FDHD_ROM
    moveq #DriveCommand::STEP_OUTWARD,d0
    bsr.w CommandDrive
    .endif
    NextStep:
    move.w [DiskVariable::STEP_TIME,a1],d0
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bpl Wait
    lsr.w #1,d0
    Wait:
    bsr.w StartWait
    moveq #DriveLine::NOT_TRACK_0,d0
    bsr.w ReadDriveLine
    bpl AtTrack0
    .if FDHD_ROM = 0
    moveq #DriveCommand::STEP_OUTWARD,d0
    bsr.w CommandDrive
    .endif
    moveq #DriveLine::STEP_DONE,d0
    bsr.w ReadDriveLine
    bpl NoStep
    moveq #ERROR_NO_TRACK_0,d0
    subq.w #1,d7
    beq Done
    bsr.w CommandDrive::Again
    bra NextStep
    .if FDHD_ROM
    NoStep:
    moveq #ERROR_STEP,d0
    bra Done
    AtTrack0:
    moveq #0,d0
    .else
    AtTrack0:
    moveq #0,d0
    bra Done
    NoStep:
    moveq #ERROR_STEP,d0
    .endif

    ; An error is below 0, so the track isn't known then.
    Done:
    move.w d0,[DriveRecord::TRACK,a1,d1.w]
    jmp [a5]
.endproc

.if SE_ROM
;; Sets the IWM's mode, if it hasn't got it, and turns the drive's motor on again after that. By a mistake it doesn't
;; wait for the motor, as the wait returns here at once, and the next wait takes its place. In the Macintosh SE FDHD the
;; motor is left to the caller.
;; In: a0 = the IWM, a1 = <DiskVariables>
;; Out: zero = set when it has the mode, or otherwise d0 = <ERROR_IWM>, d0, d2 = changed, and when it has turned the
;;   motor on, d1, d5, a0, a2, a4 too
;; Keeps: d3-d4, d6-d7, a1, a3, a5-a7
.proc SetIwmMode
    tst.b [Iwm::Q6_ON,a0]
    .if FDHD_ROM
    moveq #IWM_MODE,d0
    and.b [Iwm::Q7_OFF,a0],d0
    .else
    move.b [Iwm::Q7_OFF,a0],d0
    .endif
    tst.b [Iwm::Q6_OFF,a0]
    .if FDHD_ROM
    cmpi.b #SE_IWM_MODE,d0
    beq ModeSet
    .else
    andi.b #IWM_MODE,d0
    cmpi.b #SE_IWM_MODE,d0
    beq Return
    .endif
    moveq #IWM_MODE_TRIES,d2
    swap d2
    TryMode:
    moveq #ERROR_IWM,d0
    subq.l #1,d2
    bmi Return
    tst.b [Iwm::MOTOR_OFF,a0]

    ; The mode can only be set when the drive is off.
    tst.b [Iwm::Q6_ON,a0]
    .if FDHD_ROM
    moveq #IWM_MODE | 1 << IWM_DRIVE_ON_BIT,d0
    and.b [Iwm::Q7_OFF,a0],d0
    bclr #IWM_DRIVE_ON_BIT,d0
    bne TryMode
    .else
    move.b [Iwm::Q7_OFF,a0],d0
    btst #IWM_DRIVE_ON_BIT,d0
    bne TryMode
    andi.b #IWM_MODE,d0
    .endif
    cmpi.b #SE_IWM_MODE,d0
    beq ModeSet
    move.b #SE_IWM_MODE,[Iwm::Q7_ON,a0]
    tst.b [Iwm::Q7_OFF,a0]
    bra TryMode
    ModeSet:
    tst.b [Iwm::Q6_OFF,a0]
    .if FDHD_ROM = 0
    bsr TurnMotorOn::AndWait
    .endif
    moveq #0,d0
    Return:
    rts
.endproc
.endif

;; Has the drive's motor go off after a while, or at once.
;; In: d0 = after how many half seconds, or 0, a word
;; Out: a1 = <DiskVariables>, d1 = the drive's record in them, a word; for 0: d0 = 0, or 9 if the
;;   Macintosh SE FDHD's SWIM is an ISM, a0 = the IWM, a2 = the VIA
;; Keeps: d2-d7, a3-a7
.proc TurnMotorOff
    bsr.w PointToDrive::Record
    move.w d0,[DiskVariable::MOTOR_TIME,a1]
    beq Now
    move.w [DiskVariable::DRIVE,a1],[DiskVariable::MOTOR_DRIVE,a1]
    rts
    Now:
    moveq #DriveCommand::TURN_MOTOR_OFF,d0
    bsr.w CommandDrive
    .if FDHD_ROM
    move.b #IsmMode::MOTOR_ON,[Ism::CLEAR_MODE,a0]
    .endif
    tst.b [Iwm::MOTOR_OFF,a0]
    rts
.endproc
.if SE_ROM

;; Forgets what is in the cache if it is of the drive that is used.
;; In: a1 = <DiskVariables>
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc ForgetCachedTrack
    move.w [DiskVariable::CACHED_DRIVE,a1],d0
    cmp.w [DiskVariable::DRIVE,a1],d0
    bne Done
    clr.w [DiskVariable::CACHED_DRIVE,a1]
    Done:
    rts
.endproc
.endif

;; Selects the drive and turns its motor on, without waiting for a drive that doesn't regulate its speed itself.
;; But the Macintosh SE FDHD waits 0.6 seconds more for any motor that was off, unless the last request for data was a
;; read. Formatting, verifying and ejecting go by that one too.
.proc TurnMotorOn
    moveq #0,d0
    bra WithTime

    ;; Selects the drive, turns its motor on, and waits until it is up to speed. A motor that is on already takes no
    ;; time.
    ;; In: a1 = <DiskVariables>
    AndWait:
    move.w [DiskVariable::MOST_SPEED_TIME,a1],d0
    WithTime:
    move.w d0,d2
    bsr SelectDrive
    .if FDHD_ROM

    ; Sets a SuperDrive for the disk's kind. If it was set for the other one, bit 7 of D5 gets set, and the motor counts
    ; as off, as it takes another speed.
    move.b [DriveRecord::SUPER_DRIVE,a1,d1.w],d5
    bpl KindSet
    moveq #DriveLine::IS_MFM,d0
    bsr.w ReadDriveLine
    move.b d0,-[a7]
    moveq #DriveCommand::SET_GCR,d0
    move.b [DriveRecord::MFM,a1,d1.w],d5
    bpl SetKind
    moveq #DriveCommand::SET_MFM,d0
    SetKind:
    bsr.w CommandDrive
    move.b [a7]+,d0
    eor.b d0,d5
    KindSet:
    .endif
    moveq #DriveLine::MOTOR_IS_OFF,d0
    bsr.w ReadDriveLine
    .if FDHD_ROM
    or.b d5,d0
    .endif
    bpl IsOn

    ; <DriveCommand::TURN_MOTOR_ON> has the same lines.
    bsr.w CommandDrive::Again
    move.w d2,d0
    move.w #NEW_MOTOR_TIME,d2
    .if FDHD_ROM
    move.l [a7]+,d4
    bsr.w WaitUntilReady
    move.l d4,-[a7]
    cmpi.b #READ_CALL,[DiskVariable::CALL + 1,a1]
    beq IsOn
    move.w #WRITE_MOTOR_TIME,d0
    bra.w StartWait
    .else
    bra.w WaitUntilReady
    .endif
    IsOn:
    rts
.endproc

;; Finds the hardware and the drive's record, and selects the drive, through <SelectDriveVector>.
;; Out: a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word,
;;   d0 = changed
;; Keeps: d2-d7, a3-a7
.proc SelectDrive
    .if SE_ROM
    bsr.w PointToDrive::ByNumber
    .else
    bsr.w PointToDrive
    .endif

    ;; Selects the drive.
    ;; In: a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word
    ;; Out: d0 = changed
    ;; Keeps: d1-d7, a0-a7
    Select:
    .if FDHD_ROM

    ; As <StartWait> does it.
    move.l a0,-[a7]
    movea.l [SelectDriveVector].w,a0
    cmpi.w #NOP_INSTRUCTION,[a0]
    movea.l [a7]+,a0
    bne ChooseDrive
    .endif
    move.l [SelectDriveVector].w,-[a7]
    rts
.endproc

;; Selects the drive, so that it answers. If another drive's motor is still to go off, it goes off now.
;;
;; Behind the connector for the external drive there may be several devices: the hard disks, each with a connector for
;; the next one, and last a disk drive. The first one answers when the IWM turns its drive on, and a pulse on LSTRB with
;; all the lines on has the next one answer in its place. A disk drive never lets another one answer.
;; In: a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc ChooseDrive
    tst.w [DiskVariable::MOTOR_TIME,a1]
    beq Select
    move.w [DiskVariable::MOTOR_DRIVE,a1],d0
    cmp.w [DiskVariable::DRIVE,a1],d0
    beq Select
    moveq #0,d0
    .if FDHD_ROM
    bsr.w TurnMotorOff
    .else
    bsr TurnMotorOff
    .endif
    Select:
    clr.w [DiskVariable::MOTOR_TIME,a1]
    .if FDHD_ROM
    tst.b [DiskVariable::IS_ISM,a1]
    bmi.w ChooseIsmDrive
    .endif
    .if SE_ROM
    cmpi.w #DiskVariable::SECOND_DRIVE,d1
    bgt External
    .if FDHD_ROM = 0
    bset #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a2]
    .endif
    .endif
    .if CLASSIC_ROM
    bsr.w ClassicFar::ChooseInternal
    .repeat 8
    nop
    .endrepeat
    .else
    cmpi.w #DiskVariable::FIRST_DRIVE,d1
    .if SE_ROM
    beq Internal
    bclr #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a2]
    .if FDHD_ROM
    bra LineSet
    Internal:
    bset #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a2]
    LineSet:
    .else
    Internal:
    .endif
    .else
    bne External
    .endif
    .endif
    tst.b [Iwm::INTERNAL,a0]
    tst.b [Iwm::DRIVE_ON,a0]
    rts

    ; The lines for <DriveLine::NO_DRIVE>.
    External:
    tst.b [Iwm::CA2_ON,a0]
    tst.b [Iwm::CA1_ON,a0]
    tst.b [Iwm::CA0_ON,a0]
    bclr #PortA::HEAD_SELECT_BIT,[Via::BUFFER_A,a2]
    tst.b [Iwm::EXTERNAL,a0]
    tst.b [DiskVariable::SINGLE_HARD_DISK,a1]
    beq Several
    tst.b [Iwm::DRIVE_ON,a0]
    rts
    Several:
    .if SE_ROM
    cmpi.w #DiskVariable::THIRD_DRIVE,d1
    .else
    cmpi.w #DiskVariable::SECOND_DRIVE,d1
    .endif
    bne HardDisk
    tst.b [Iwm::DRIVE_ON,a0]

    ; The disk drive is after the last of up to four hard disks, or two in the Macintosh SE.
    moveq #LAST_DRIVE_NUMBER - LAST_DISK_DRIVE,d0
    PassOn:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    tst.b [Iwm::Q6_ON,a0]
    CheckNext:
    tst.b [Iwm::Q7_OFF,a0]
    dbpl d0,ToNext
    tst.b [Iwm::Q6_OFF,a0]
    move [a7]+,sr
    rts
    ToNext:
    tst.b [Iwm::STROBE_ON,a0]
    move.l [a7],[a7] ; Only takes time, as do the ones below.
    tst.b [Iwm::STROBE_OFF,a0]
    move.l [a7],[a7]
    tst.b [Iwm::CA1_OFF,a0]
    move.l [a7],[a7]
    tst.b [Iwm::CA1_ON,a0]
    move.l [a7],[a7]
    bra CheckNext

    ; The IWM's drive goes off and on, so that the first device answers again.
    HardDisk:
    tst.b [Iwm::MOTOR_OFF,a0]
    move.w [DiskVariable::DRIVE,a1],d0
    move.l [a7],[a7]
    tst.b [Iwm::DRIVE_ON,a0]
    subq.w #FIRST_HARD_DISK,d0
    bra PassOn
.endproc

;; The fastest and the slowest speed that are right for each 16 tracks, as <MeasureAt::MeanSpeed> gives them. They are
;; 2% to either side of 394, 430, 472, 525 and 590 turns in a minute.
SpeedLimits:
    .dbyt $11E9, $1135, $138A, $12C6, $157F, $14A7, $17E2, $16F2, $1ADE, $19D0

;; Goes to <FindSpeeds> through <FindSpeedsVector>.
.proc GetSpeeds
    move.l [FindSpeedsVector].w,-[a7]
    rts
.endproc

;; Finds out which speeds to ask a drive for: measures two of them, and works out the others as if all were on a line. A
;; drive that regulates its speed itself only gets the time to start.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: d0 = 0, or an error, a word, zero = set for 0, negative = set for an error, d1-d7, a0-a5 = changed
;; Keeps: a6
.proc FindSpeeds
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bpl OldDrive
    move.w #NEW_DRIVE_TIME,d0
    bra.w StartWait
    OldDrive:
    movea.l [a7]+,a4
    move.w #SLOW_TRY,d2
    bsr MeasureAt
    bmi Done

    ; D3 is the slow one's speed, and D4 the fast one's.
    move.l d4,d3
    move.w #FAST_TRY,d2
    bsr MeasureAt
    bmi Done
    move.l d4,d5
    sub.l d3,d5
    bgt Differs
    moveq #1,d5

    ; The line through both: a speed S is given by 128 * (S + D4 - 2 * D3) / (D4 - D3).
    Differs:
    lsl.l #1,d3
    moveq #TRACKS / ZONE_TRACKS - 1,d6
    lea [SpeedLimits,pc],a5
    bsr.w PointToDrive::Record
    lea [DriveRecord::SPEEDS,a1,d1.w],a3

    ; First for the middle of the limits, and then for the upper one.
    NextZone:
    moveq #0,d2
    move.w [a5]+,d2
    move.l d2,d7
    add.w [a5]+,d2
    lsr.w #1,d2
    NextSpeed:
    add.l d4,d2
    sub.l d3,d2
    lsl.l #7,d2
    bgt Positive
    moveq #1,d2
    Positive:
    divu d5,d2
    addq.w #1,d2
    cmpi.w #FASTEST_FOUND,d2
    ble Found
    move.w #FASTEST_FOUND,d2
    Found:
    move.w d2,[a3]+

    ; D0 is 0 at first and then -1.
    exg d7,d2
    not.w d0
    bne NextSpeed

    ; The step is the difference of the two.
    subq.w #4,a3
    sub.w [a3]+,d7
    move.w d7,[a3]+
    clr.l [a3]+
    dbf d6,NextZone
    Done:
    tst.w d0
    jmp [a4]
.endproc

;; Sets a speed, waits until the motor has it, and measures it.
;; In: d2 = the speed to ask for, a word
;; Out: d0 = 0, or an error, a word, negative = set for an error, d4 = the speed, d1-d2, d5, a0-a3 = changed
.proc MeasureAt
    movea.l [a7]+,a3
    bsr.w SetTrackSpeed::Write
    move.w [DiskVariable::MOST_SPEED_TIME,a1],d0
    bsr.w StartWait
    MeanSpeed:
    moveq #0,d4
    moveq #MEASUREMENTS - 1,d5
    NextMeasurement:
    bsr StartMeasurement
    bmi Done
    add.l d0,d4
    dbf d5,NextMeasurement
    lsr.l #3,d4
    move.l #SPEED_DIVIDEND,d0
    divu d4,d0
    move.w d0,d4
    moveq #0,d0
    Done:
    jmp [a3]
.endproc

;; Goes to <MeasureSpeed> through <MeasureSpeedVector>.
.proc StartMeasurement
    move.l [MeasureSpeedVector].w,-[a7]
    rts
.endproc

;; Measures how long <PULSES> of the tachometer's pulses take, with timer 2 of the VIA. The <TimeManager>'s own time is
;; lost.
;; Out: d0 = the time in the VIA's counts, or <ERROR_NO_DRIVE> if it is too long, negative = set for that
;; Keeps: d1-d7, a0-a6
.proc MeasureSpeed
    move sr,-[a7]
    movem.l d1-d7/a0-a6,-[a7]
    moveq #4,d0
    FarCall StartPolling
    moveq #DriveLine::TACHOMETER,d0
    bsr.w SetDriveLine
    .if FDHD_ROM
    movea.l [IwmAddress].w,a0
    .else
    lea [IwmBase],a0
    .endif
    tst.b [Iwm::Q6_ON,a0]
    moveq #-1,d1
    moveq #TIMER_2_BIT,d3
    movea.l [ViaAddress].w,a2
    lea [Via::INTERRUPT_FLAGS,a2],a3
    lea [Iwm::Q7_OFF,a0],a1

    ; Waits for the end of a pulse, and starts the timer.
    bsr StartTimer
    bsr WaitPulse
    beq Synchronized
    Done:
    tst.b [Iwm::Q6_OFF,a0]
    bsr.w FinishPolling
    .if SE_ROM
    moveq #1,d1
    movea.l [ViaAddress].w,a2
    bsr StartTimer
    .endif
    movem.l [a7]+,d1-d7/a0-a6
    move [a7]+,sr
    tst.l d0
    rts
    StartTimer:
    move.b d1,[Via::TIMER_2_LOW,a2]
    .if SE_ROM
    ror.w #8,d1
    .endif
    move.b d1,[Via::TIMER_2_HIGH,a2]
    .if SE_ROM
    ror.w #8,d1
    .endif
    rts
    Synchronized:
    bsr StartTimer
    moveq #PULSES - 1,d2
    NextPulse:
    bsr WaitPulse
    bne Done
    dbf d2,NextPulse

    ; The time that has gone by. If the high byte changes meanwhile, the low one has just started again.
    move.b [Via::TIMER_2_HIGH,a2],d2
    move.b [Via::TIMER_2_LOW,a2],d1
    cmp.b [Via::TIMER_2_HIGH,a2],d2
    beq Steady
    moveq #0,d1
    Steady:
    btst d3,[a3]
    bne Done
    lsl.w #8,d2
    or.b d1,d2
    not.w d2
    moveq #0,d0
    move.w d2,d0
    bra Done
.endproc

;; Waits for the tachometer's line to go on and then off, and takes the serial port's bytes meanwhile.
;; In: a1 = the line, a3 = <Via::INTERRUPT_FLAGS>, d3 = <TIMER_2_BIT>, a5-a6 = as <PreparePolling> gives them, (a7) =
;;   the return address, which goes to <DiskResume>
;; Out: d0 = 0, or <ERROR_NO_DRIVE> when the timer has run out, zero = set for 0, (a7) = the serial port's bytes
;; Keeps: d1-d7, a0-a6
.proc WaitPulse
    move.l [a7]+,[DiskResume].w
    WaitOn:
    tst.b [a5]
    bmi CheckOn
    move.b [a6],-[a7]
    CheckOn:
    tst.b [a1]
    bmi NotOn
    tst.b [a1]
    bpl WaitOff
    NotOn:
    btst d3,[a3]
    beq WaitOn
    TooLong:
    moveq #ERROR_NO_DRIVE,d0

    .if SE_ROM
    bra Resume
    .else

    ;; Goes on at <DiskResume>.
    ;; In: d0 = the result, a word
    ;; Out: zero = set for 0, negative = set for an error
    Resume:
    move.l [DiskResume].w,-[a7]
    tst.w d0
    rts
    .endif
    WaitOff:
    tst.b [a5]
    bmi CheckOff
    move.b [a6],-[a7]
    CheckOff:
    btst d3,[a3]
    bne TooLong
    tst.b [a1]
    bpl WaitOff
    tst.b [a1]
    bpl WaitOff
    moveq #0,d0
    .if SE_ROM
    nop
    Resume:
    move.l [DiskResume].w,-[a7]
    tst.w d0
    rts
    .else
    bra Resume
    .endif
.endproc

;; The driver's task of the vertical blanking's, every <DiskVariable::WATCH_TICKS>: turns off the motor when its time is
;; over, and looks for new disks. It does nothing while the driver has a call to do.
;; In: a0 = the <Task>
;; Out: d0-d3, a0-a2 = changed
.proc WatchDrives
    move sr,-[a7]
    .if SE_ROM
    ori #INTERRUPTS_HELD,sr
    .else
    ori #LEVEL_1_HELD,sr
    .endif
    movea.l [DiskVariables].w,a1
    move.w [DiskVariable::WATCH_TICKS,a1],[Task::COUNT,a0]
    tst.b [DiskVariable::BUSY,a1]
    bne Done
    tst.w [DiskVariable::MOTOR_TIME,a1]
    beq LookAtDrives
    subq.w #1,[DiskVariable::MOTOR_TIME,a1]
    bne Done
    moveq #DriveCommand::TURN_MOTOR_OFF,d0
    bsr.w CommandDrive
    LookAtDrives:
    moveq #1,d3
    NextDrive:
    bsr CheckDrive
    addq.w #1,d3
    cmpi.w #LAST_DRIVE_NUMBER,d3
    bgt DrivesDone
    tst.b [DiskVariable::SINGLE_HARD_DISK,a1]
    beq NextDrive
    cmpi.w #FIRST_HARD_DISK,d3
    ble NextDrive
    DrivesDone:
    .if FDHD_ROM
    move.b #IsmMode::MOTOR_ON,[Ism::CLEAR_MODE,a0]
    .endif
    tst.b [Iwm::MOTOR_OFF,a0]
    Done:
    move [a7]+,sr
    rts
.endproc

;; Checks if there is a new disk in a drive, and posts the event for it.
;; In: d3 = the drive's number, a word, a1 = <DiskVariables>
;; Out: a0 = the IWM, but not in the Macintosh SE when a disk was changed for another, a1 = <DiskVariables>,
;;   d0-d2, a2 = changed
;; Keeps: d3-d7, a3-a7
.proc CheckDrive
    move.w d3,[DiskVariable::DRIVE,a1]
    .if SE_ROM
    bsr.w PointToDrive::ByNumber
    .else
    bsr.w PointToDrive
    .endif
    tst.b [DriveRecord::INSTALLED,a1,d1.w]
    bmi Done
    tst.b [DriveRecord::DISK,a1,d1.w]
    .if SE_ROM
    bgt IsIn
    .else
    bgt Done
    .endif
    beq NoDiskYet

    ; It has just been ejected: counts up to 0.
    addq.b #1,[DriveRecord::DISK,a1,d1.w]
    bmi TrackUnknown
    .if SE_ROM
    bra NoDiskYet

    ; It has a disk: is it still the same one?
    IsIn:
    cmpi.w #FIRST_HARD_DISK,[DiskVariable::DRIVE,a1]
    bge Done
    .else
    NoDiskYet:
    .endif
    bsr.w SelectDrive::Select
    .if SE_ROM
    bsr WasDiskChanged
    bpl Done

    ; Another one: the event with an error in the message's high word.
    .if FDHD_ROM
    moveq #-1,d0
    .else
    moveq #0,d0
    subq.l #1,d0
    .endif
    move.w [DiskVariable::DRIVE,a1],d0
    movea.w #DISK_INSERTED,a0
    Trap PostEvent
    bra Done
    NoDiskYet:
    bsr.w SelectDrive::Select
    cmpi.w #FIRST_HARD_DISK,[DiskVariable::DRIVE,a1]
    blt DiskDrive
    .else
    cmpi.w #LAST_DISK_DRIVE,[DiskVariable::DRIVE,a1]
    ble DiskDrive
    .endif

    ; A hard disk says with CA1 alone whether it has a disk.
    .if FDHD_ROM
    tst.b [DiskVariable::IS_ISM,a1]
    bpl AskByIwm
    move.b #IsmPhase::DIRECTIONS | IsmPhase::CA1,[Ism::WRITE_PHASE,a0]
    bra Ask
    AskByIwm:
    .endif
    tst.b [a0]
    tst.b [Iwm::CA2_OFF,a0]
    Ask:
    bsr.w ReadDriveLine::Again
    bmi HasDisk
    .if SE_ROM
    bra Done
    .else
    bra TrackUnknown
    .endif
    DiskDrive:
    moveq #DriveLine::NO_DISK,d0
    bsr.w ReadDriveLine
    .if SE_ROM
    bmi Done
    .else
    bmi TrackUnknown
    .endif
    HasDisk:
    .if SE_ROM
    bsr WasDiskChanged
    .if FDHD_ROM
    moveq #DISK_INSERTED,d0
    movea.l d0,a0
    .else
    moveq #0,d0
    .endif
    move.w [DiskVariable::DRIVE,a1],d0
    .endif
    .if FDHD_ROM = 0
    movea.w #DISK_INSERTED,a0
    .endif
    .if SE_ROM = 0
    move.l d3,d0
    .endif
    Trap PostEvent
    bne TrackUnknown
    addq.b #1,[DriveRecord::DISK,a1,d1.w] ; <DISK_IN_DRIVE>
    TrackUnknown:
    st [DriveRecord::TRACK,a1,d1.w]
    movea.l [IwmAddress].w,a0
    Done:
    rts
.endproc

.if SE_ROM
;; Checks if a drive's disk was changed, and has the drive forget it.
;; In: a0-a2, d1 = as <PointToDrive> gives them
;; Out: d0 = -1, a word, if it was, negative = set for that
;; Keeps: d1-d7, a0-a7
.proc WasDiskChanged
    .if FDHD_ROM
    tst.b [DriveRecord::TWO_HEADS,a1,d1.w]
    bpl Return
    .endif
    moveq #DriveLine::CHANGED,d0
    bsr.w ReadDriveLine
    bpl Return
    moveq #DriveCommand::CLEAR_CHANGED,d0
    bsr.w CommandDrive
    .if FDHD_ROM
    moveq #-1,d0
    .else
    moveq #0,d0
    subq.w #1,d0
    .endif
    Return:
    rts
.endproc
.endif
