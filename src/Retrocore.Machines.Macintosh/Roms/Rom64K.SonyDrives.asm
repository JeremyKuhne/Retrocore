; retrocore: style=strict
;; Macintosh 64K ROM: the disk's driver, its drives ($401B3E-$40206F)
;;
;; What the driver (Rom64K.SonyDriver.asm) does with the drives before it can read a disk: it sets their lines, runs
;; their motors, moves their heads, and looks for new disks. A drive has registers of one bit, which it chooses by the
;; IWM's lines CA0 to CA2 and the VIA's line SEL. A read gives a register's value on the line SENSE (<DriveLine>), and a
;; pulse on LSTRB writes CA2 to one (<DriveCommand>).
;;
;; A drive has no speed of its own: it takes that of the bytes that the hardware sends it, one with each line of the
;; screen (<SpeedBytes>). The driver finds out by the drive's tachometer which bytes give which speed.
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
    ;; There is no drive.
    ;;
    ;; *Inside Macintosh* gives DRVIN the lines of $0F.
    NO_DRIVE = $0D
    ;; The motor's tachometer: 60 pulses for each turn.
    ;; Also: TACH (INSIDEMAC3)
    TACHOMETER = $0E
.endenum

;; What a pulse on LSTRB has a drive do, by the same lines.
.enum DriveCommand
    ;; The steps go to higher tracks from now on.
    ;; Also: DIRTN (INSIDEMAC3)
    STEP_INWARD = 0
    ;; The steps go towards track 0 from now on.
    STEP_OUTWARD = 1
    ;; Moves the heads by a track.
    STEP = 4
    ;; Turns the motor on.
    TURN_MOTOR_ON = 8
    ;; Turns the motor off.
    TURN_MOTOR_OFF = 9
    ;; Ejects the disk.
    ;; Also: EJECT (INSIDEMAC3)
    EJECT = $0D
.endenum

;; The bytes for the speeds go by tens, and a frame has 37 of these.
SPEED_BYTES_GROUP = 10
SPEED_BYTES_GROUPS = SOUND_WORDS / SPEED_BYTES_GROUP

;; The bit that is shifted into a speed's byte.
SPEED_SHIFT_BIT = 5

;; Of the IWM's status, its mode, and with it, whether a drive is on.
IWM_MODE_AND_DRIVE = $3F

;; How often the driver tries to set the IWM's mode, in 65,536s.
IWM_MODE_TRIES = 2

;; The two speeds that <FindSpeeds> tries.
SLOW_TRY = 128
FAST_TRY = 256

;; How many measurements <MeasureAt::MeanSpeed> takes, and how many of the tachometer's pulses each has.
MEASUREMENTS = 4
PULSES = 15

;; What <MeasureAt::MeanSpeed> divides by half the mean time of <PULSES> pulses, in the VIA's counts. The speed is then
;; about 11.4 times the turns in a minute.
SPEED_DIVIDEND = $04000000

;; The fastest speed that <SetTrackSpeed> asks for, and that <FindSpeeds> finds.
FASTEST_SPEED = 399

;; The byte for the fastest speed. The bytes are those of a counter in the hardware that goes through its values in the
;; order of a shift register with feedback, so the next byte up in speed isn't the next number.
FASTEST_BYTE = $0B

;; What <FindTrack0> counts its steps down from.
.if MODEL = 128
MOST_STEPS = 82
.else
MOST_STEPS = 80
.endif

;; How many of timer 2's counts a tenth of a millisecond has.
TENTH_COUNTS = 78

;; Finds the hardware and the drive's record.
;; Out: a0 = the IWM, <IwmBase>, a1 = <DiskVariables>, a2 = the VIA, <ViaBase>, d1 = the record of <DiskVariable::DRIVE>
;;   in A1's variables, a word
;; Keeps: d0, d2-d7, a3-a7
.proc PointToDrive
    movea.l [IwmAddress].w,a0
    movea.l [ViaAddress].w,a2

    ;; Finds the drive's record.
    ;; Out: a1 = <DiskVariables>, d1 = the record of <DiskVariable::DRIVE> in them, a word
    ;; Keeps: d0, d2-d7, a0, a2-a7
    Record:
    movea.l [DiskVariables].w,a1
    cmpi.w #1,[DiskVariable::DRIVE,a1]
    beq Internal
    move.w #DiskVariable::SECOND_DRIVE,d1
    rts
    Internal:
    moveq #DiskVariable::FIRST_DRIVE,d1
    rts
.endproc

;; Sets a drive's lines, for a register or a command.
;; In: d0 = one of <DriveLine> or <DriveCommand>, a byte
;; Out: d0 = 0, a byte, a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a
;;   word
;; Keeps: d2-d7, a3-a7
.proc SetDriveLine
    bsr PointToDrive

    ; CA0 and CA1 stay on while SEL changes, so that the drive doesn't see some other register in between.
    tst.b [Iwm::CA0_ON,a0]
    tst.b [Iwm::CA1_ON,a0]
    tst.b [Iwm::CA2_OFF,a0]
    lsr.b #1,d0
    bcc Sel
    tst.b [Iwm::CA2_ON,a0]
    Sel:
    bclr #PortA::HEAD_SELECT_BIT,[Via::BUFFER_A,a2]
    lsr.b #1,d0
    bcc Ca0
    bset #PortA::HEAD_SELECT_BIT,[Via::BUFFER_A,a2]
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
;; In: d0 = one of <DriveLine>, a byte
;; Out: d0 = its value in bit 7, a byte, negative = set for 1, a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA,
;;   d1 = the drive's record in A1's variables, a word
;; Keeps: d2-d7, a3-a7
.proc ReadDriveLine
    bsr SetDriveLine

    ; Reads the register that the lines are set for.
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
;; In: d0 = one of <DriveCommand>, a byte
;; Out: d0 = 0, a byte, a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a
;;   word
;; Keeps: d2-d7, a3-a7
.proc CommandDrive
    bsr SetDriveLine

    ;; Has a drive do what the lines are set for, with a pulse on LSTRB.
    ;; In: a0 = the IWM
    ;; Keeps: d0-d7, a0-a7
    Again:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    tst.b [Iwm::STROBE_ON,a0]
    tst.b [Iwm::STROBE_OFF,a0]
    rte
.endproc

;; Sets the speed for a track, and works out how long the motor takes to get there.
;; In: d6 = the track, 0 to 79, or one below 0 if it isn't known, a word
;; Out: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0, d2, a0 = changed
;; Keeps: d3-d7, a2-a7
.proc SetTrackSpeed
    bsr PointToDrive::Record

    ; The zone's <ZoneSpeed>.
    move.w d6,d2
    lsr.w #4,d2
    lsl.w #3,d2
    add.w d1,d2
    move.w [DriveRecord::SPEEDS,a1,d2.w],d2
    add.w [DriveRecord::SPEED_ADDED,a1,d1.w],d2
    bpl CheckFastest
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

    ; D5 has a bit for each of ten bytes, set where it is the slower one. They go into the main sound buffer's low
    ; bytes and to where <SpeedBytes> points, in case that is somewhere else.
    swap d2
    move.b [SlowerBytes,pc,d2.w],d5
    asl.w #8,d5
    move.b [SlowerBytes + 1,pc,d2.w],d5
    moveq #SPEED_BYTES_GROUPS - 1,d3
    lea [TopSound + 1],a0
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
    move.b d6,[a0]
    move.b d6,[a2]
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
;; Out: d0 = the track, or one of the errors, a word, negative = set for an error, a1 = <DiskVariables>, d1-d2, d7, a0,
;;   a2, a5-a6 = changed
;; Keeps: d3-d6, a3-a4
.proc MoveHeads
    movea.l [a7]+,a6
    bsr.w PointToDrive::Record
    move.w [DriveRecord::TRACK,a1,d1.w],d7
    bpl Known
    bsr.w GoToTrack0
    move.w d0,d7
    ; The 128K's ROM goes on to the track from there. The 512K's returns, and only the error of the wrong track, which
    ; starts the track again, gets the heads to it.
    .if MODEL = 128
    bne Return
    .else
    bra Moved
    .endif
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
    move.w [DiskVariable::STEP_TIME,a1],d0
    bsr StartWait
    bra NextStep
    Moved:
    bsr.w PointToDrive::Record
    move.w d7,[DriveRecord::TRACK,a1,d1.w]
    move.w [DiskVariable::SETTLE_TIME,a1],d0
    bsr StartWait
    WaitForSpeed:
    move.w [DiskVariable::SPEED_WAIT,a1],d0
    beq Arrived
    bsr StartWait
    Arrived:
    move.w d7,d0
    Return:
    jmp [a6]
.endproc

;; Leaves the disk alone for <DiskVariable::SECTOR_TIME>.
;; In: a1 = <DiskVariables>
.proc WaitForNext
    move.w [DiskVariable::SECTOR_TIME,a1],d0
.endproc

;; Goes to <WaitWithTimer> through <DiskWaitVector>.
.proc StartWait
    move.l [DiskWaitVector].w,-[a7]
    rts
.endproc

;; Has timer 2 of the VIA go on with the caller after a while, and returns to the caller's caller, with 0 in D0 and
;; interrupts on.
;; In: d0 = how long, in tenths of a millisecond, a word
;; Out: a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word: all this
;;   when the caller goes on, d0, d2 = changed
;; Keeps: d3-d7, a3-a6
.proc WaitWithTimer
    bsr.w PointToDrive
    move.l [a7]+,[DiskResume].w
    ori #LEVEL_1_HELD,sr

    ; The time comes off what the motor takes yet.
    sub.w d0,[DiskVariable::SPEED_WAIT,a1]
    bgt StartTimer
    clr.w [DiskVariable::SPEED_WAIT,a1]

    ; The timer has 16 bits, and D1 is a long: its high word is how often the timer goes through all of them after that.
    StartTimer:
    moveq #TENTH_COUNTS,d1
    mulu d0,d1
    bclr #5,[Via::AUXILIARY_CONTROL,a2] ; the timer counts the clock, and not pulses
    lea [ResumeDisk,pc],a0
    move.l a0,[Lvl1DT + TIMER_2_BIT * 4].w
    move.b d1,[Via::TIMER_2_LOW,a2]
    ror.w #8,d1
    move.b d1,[Via::TIMER_2_HIGH,a2]
    move.b #$80 | 1 << TIMER_2_BIT,[Via::INTERRUPT_ENABLE,a2]
    swap d1
    move.w d1,[DiskVariable::TIMER_ROUNDS,a1]
    moveq #0,d0
    movem.l d3-d7/a3-a6,[DiskVariable::REGISTERS,a1]
    andi #LET_INTERRUPTS,sr
    rts
.endproc

;; The handler of timer 2's interrupt while the driver waits: goes on where it does, at <DiskResume>, once the time is
;; over.
;; In: a1 = the VIA
.proc ResumeDisk
    ; Writing the high byte starts the timer again and ends the interrupt.
    move.b [Via::TIMER_2_HIGH,a1],[Via::TIMER_2_HIGH,a1]
    bsr.w PointToDrive
    subq.w #1,[DiskVariable::TIMER_ROUNDS,a1]
    bmi Over
    rts
    Over:
    move.b #1 << TIMER_2_BIT,[Via::INTERRUPT_ENABLE,a2]
    movem.l d4-d7/a4-a6,-[a7]
    movem.l [DiskVariable::REGISTERS,a1],d3-d7/a3-a6
    pea [Return,pc]
    bra.w WaitPulse::Resume
    Return:
    movem.l [a7]+,d4-d7/a4-a6
    rts
.endproc

;; Goes to <FindTrack0> through <FindTrack0Vector>.
.proc GoToTrack0
    move.l [FindTrack0Vector].w,-[a7]
    rts
.endproc

;; Sets the IWM's mode, if it hasn't got it, and moves the heads to track 0.
;; Out: d0 = 0, or one of the errors, a word, negative = set for an error, a0 = the IWM, a1 = <DiskVariables>, a2 = the
;;   VIA, d1 = the drive's record in A1's variables, d2, d7, a5 = changed. For <ERROR_IWM> it doesn't return: D1
;;   is odd then, and writing the track with it is an address error
;; Keeps: d3-d6, a3-a4, a6
.proc FindTrack0
    movea.l [a7]+,a5
    bsr.w PointToDrive
    ; The 128K's ROM leaves the drive's bit out of the comparison, so it doesn't see that the drive is off.
    .if MODEL = 128
    moveq #IWM_MODE,d1
    .else
    moveq #IWM_MODE_AND_DRIVE,d1
    .endif
    tst.b [Iwm::Q6_ON,a0]
    move.b [Iwm::Q7_OFF,a0],d0
    tst.b [Iwm::Q6_OFF,a0]
    and.b d1,d0
    cmp.b d1,d0
    beq ModeRight
    moveq #IWM_MODE_TRIES,d2
    swap d2

    ; The mode can only be set when the drive is off.
    TryMode:
    .if MODEL = 128
    moveq #ERROR_IWM,d0
    .else
    moveq #IWM_MODE,d1
    NextTry:
    moveq #ERROR_IWM,d0
    .endif
    subq.l #1,d2
    bmi Done
    tst.b [Iwm::MOTOR_OFF,a0]
    tst.b [Iwm::Q6_ON,a0]
    move.b [Iwm::Q7_OFF,a0],d0
    btst #IWM_DRIVE_ON_BIT,d0
    .if MODEL = 128
    bne TryMode
    .else
    bne NextTry
    .endif
    and.b d1,d0
    cmp.b d1,d0
    beq ModeSet
    move.b d1,[Iwm::Q7_ON,a0]
    tst.b [Iwm::Q7_OFF,a0]
    .if MODEL = 128
    bra TryMode
    .else
    bra NextTry
    .endif
    ModeSet:
    tst.b [Iwm::Q6_OFF,a0]
    bsr TurnMotorOn::AndWait

    ; The 128K's ROM takes a step inward first.
    ModeRight:
    moveq #MOST_STEPS,d7
    .if MODEL = 128
    moveq #DriveCommand::STEP_INWARD,d0
    bra StepNow
    .else
    nop
    .endif
    NextStep:
    move.w [DiskVariable::STEP_TIME,a1],d0
    bsr.w StartWait
    moveq #DriveLine::NOT_TRACK_0,d0
    bsr.w ReadDriveLine
    bpl AtTrack0
    moveq #DriveCommand::STEP_OUTWARD,d0
    StepNow:
    bsr.w CommandDrive
    moveq #DriveLine::STEP_DONE,d0
    bsr.w ReadDriveLine
    bpl NoStep
    moveq #ERROR_NO_TRACK_0,d0
    subq.w #1,d7
    beq Done
    bsr.w CommandDrive::Again
    bra NextStep
    AtTrack0:
    moveq #0,d0
    bra Done
    NoStep:
    moveq #ERROR_STEP,d0

    ; An error is below 0, so the track isn't known then.
    Done:
    move.w d0,[DriveRecord::TRACK,a1,d1.w]
    jmp [a5]
.endproc

;; Has the drive's motor go off after a while, or at once.
;; In: d0 = after how many half seconds, or 0, a word
;; Out: a1 = <DiskVariables>, d1 = the drive's record in them, a word; for 0: d0 = 0, a0 = the IWM, a2 = the VIA
;; Keeps: d2-d7, a3-a7
.proc TurnMotorOff
    bsr.w PointToDrive::Record
    move.w d0,[DiskVariable::MOTOR_TIME,a1]
    beq Now
    rts
    Now:
    moveq #DriveCommand::TURN_MOTOR_OFF,d0
    bsr.w CommandDrive
    tst.b [Iwm::MOTOR_OFF,a0]
    rts
.endproc

;; Selects the drive and turns its motor on, without waiting for it.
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
    bsr.w PointToDrive::Record
    clr.w [DiskVariable::MOTOR_TIME,a1]
    bsr SelectDrive
    moveq #DriveLine::MOTOR_IS_OFF,d0
    bsr.w ReadDriveLine
    bpl IsOn

    ; <DriveCommand::TURN_MOTOR_ON> has the same lines.
    bsr.w CommandDrive::Again
    move.w d2,d0
    bne.w StartWait
    IsOn:
    rts
.endproc

;; Finds the hardware and the drive's record, and selects the drive.
;; Out: a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word,
;;   d0 = changed
;; Keeps: d2-d7, a3-a7
.proc SelectDrive
    bsr.w PointToDrive

    ;; Selects the drive.
    ;; In: a0 = the IWM, d1 = the drive's record in <DiskVariables>, a word
    ;; Out: d0 = changed
    ;; Keeps: d1-d7, a0-a7
    Select:
    move.w #Iwm::INTERNAL,d0
    cmpi.w #DiskVariable::FIRST_DRIVE,d1
    beq ChooseIt
    move.w #Iwm::EXTERNAL,d0
    ChooseIt:
    tst.b [0,a0,d0.w]
    tst.b [Iwm::DRIVE_ON,a0]
    rts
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

;; Finds out which speeds to ask a drive for: measures two of them, and works out the others as if all were on a line.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: d0 = 0, or an error, a word, zero = set for 0, negative = set for an error, d1-d7, a0-a5 = changed
;; Keeps: a6
.proc FindSpeeds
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

    ; The line through both: a speed S is given by 128 * (S + D4 - 2 * D3) / (D4 - D3).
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
    bpl AtLeast0
    moveq #0,d2
    AtLeast0:
    lsl.l #7,d2
    beq Divided
    divu d5,d2
    Divided:
    addq.w #1,d2
    cmpi.w #FASTEST_SPEED,d2
    ble Found
    move.w #FASTEST_SPEED,d2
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

;; Measures how long <PULSES> of the tachometer's pulses take, with timer 2 of the VIA. What a program has it count is
;; lost.
;; Out: d0 = the time in the VIA's counts, or <ERROR_NO_DRIVE> if it is too long, negative = set for that, or 0 if the
;;   timer runs out right after the last pulse
;; Keeps: d1-d7, a0-a6
.proc MeasureSpeed
    move sr,-[a7]
    movem.l d1-d7/a0-a6,-[a7]
    moveq #4,d0
    bsr.w StartPolling
    moveq #DriveLine::TACHOMETER,d0
    bsr.w SetDriveLine
    lea [IwmBase],a0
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
    movem.l [a7]+,d1-d7/a0-a6
    move [a7]+,sr
    tst.l d0
    rts
    StartTimer:
    move.b d1,[Via::TIMER_2_LOW,a2]
    move.b d1,[Via::TIMER_2_HIGH,a2]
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

    ;; Goes on at <DiskResume>.
    ;; In: d0 = the result, a word
    ;; Out: zero = set for 0, negative = set for an error
    Resume:
    move.l [DiskResume].w,-[a7]
    tst.w d0
    rts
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
    bra Resume
.endproc

;; The driver's task of the vertical blanking's, every <DiskVariable::WATCH_TICKS>: turns off the motor when its time is
;; over, and looks for new disks. It does nothing while the driver has a call to do.
;; In: a0 = the <Task>
;; Out: d0-d3, a0-a2 = changed
.proc WatchDrives
    move sr,-[a7]
    ori #LEVEL_1_HELD,sr
    movea.l [DiskVariables].w,a1
    move.w [DiskVariable::WATCH_TICKS,a1],[Task::COUNT,a0]
    tst.b [DiskVariable::BUSY,a1]
    bne Return
    tst.w [DiskVariable::MOTOR_TIME,a1]
    beq LookAtDrives
    subq.w #1,[DiskVariable::MOTOR_TIME,a1]
    bne Return
    moveq #DriveCommand::TURN_MOTOR_OFF,d0
    bsr.w CommandDrive
    tst.b [Iwm::MOTOR_OFF,a0]
    LookAtDrives:
    moveq #LAST_DISK_DRIVE,d3
    bsr CheckDrive
    moveq #1,d3
    bsr CheckDrive
    Return:
    rte
.endproc

;; Checks if there is a new disk in a drive, and posts the event for it.
;; In: d3 = the drive's number, a word, a1 = <DiskVariables>
;; Out: a1 = <DiskVariables>, d0-d2, a0, a2 = changed
;; Keeps: d3-d7, a3-a7
.proc CheckDrive
    move.w d3,[DiskVariable::DRIVE,a1]
    bsr.w PointToDrive
    bsr CheckInstalled
    bmi Done
    bsr.w SelectDrive::Select
    tst.b [DriveRecord::DISK,a1,d1.w]
    bgt Done
    beq DiskDrive

    ; It has just been ejected: counts up to 0.
    addq.b #1,[DriveRecord::DISK,a1,d1.w]
    bmi TrackUnknown
    DiskDrive:
    moveq #DriveLine::NO_DISK,d0
    bsr.w ReadDriveLine
    bmi TrackUnknown
    addq.b #DISK_IN_DRIVE,[DriveRecord::DISK,a1,d1.w]
    movea.w #DISK_INSERTED,a0
    move.l d3,d0
    Trap PostEvent
    TrackUnknown:
    st [DriveRecord::TRACK,a1,d1.w]
    Done:
    rts
.endproc

;; Checks if a drive is there, the first time that it is asked for: if so, finds out if it has two heads, and if not,
;; takes it out of the drive queue.
;; In: a0 = the IWM, a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: negative = clear if it is there, d0 = <ERROR_NO_DRIVE>, d2 = changed. The first time: a0, a2 = changed
;; Keeps: d1, a1
.proc CheckInstalled
    move.b [DriveRecord::INSTALLED,a1,d1.w],d2
    bne Known
    bsr.w SelectDrive::Select
    moveq #DriveLine::NO_DRIVE,d0
    moveq #-1,d2
    bsr.w ReadDriveLine
    bmi NotThere
    moveq #1,d2
    moveq #DriveLine::TWO_HEADS,d0
    bsr.w ReadDriveLine
    smi [DriveRecord::TWO_HEADS,a1,d1.w]
    Known:
    moveq #ERROR_NO_DRIVE,d0
    move.b d2,[DriveRecord::INSTALLED,a1,d1.w]
    rts
    NotThere:
    lea [DriveRecord::QUEUE_ENTRY,a1,d1.w],a0
    lea [DrvQHdr].w,a1
    jsr [Dequeue,pc]
    bsr.w PointToDrive::Record
    bra Known
.endproc
