; retrocore: style=strict
;; The drives: their motors, heads, lines and commands ($5DAF-$5FE5).
;;
;; A drive has sixteen registers, chosen by the phase lines CA0 to CA2 and the head line. A command is a register
;; strobed with LSTRB, phase 3; a sense line is a register read as bit 7 of the IWM's status.

;; Makes the machine and the IWM ready for the drives, and turns the drive line on.
;; In: X = the unit
;; In: Command = the command, with <COMMAND_EXTENDED>
;; Out: Unit = the unit
;; Out: ExtendedCall = <COMMAND_EXTENDED> or 0, and <Command> without it
;; Out: DBR = $E1
.proc Prepare
    lda #.bankbyte(DriveUnits)
    pha
    plb
    lda SpeedRegister
    and #<(~SPEED_SLOT_6_MOTOR)
    ora #SPEED_FAST
    sta SpeedRegister
    stx Unit
    lda #DISK_PORT_35
    sta DiskPort
    lda Command
    and #COMMAND_EXTENDED
    sta a:ExtendedCall
    lda Command
    and #<(~COMMAND_EXTENDED)
    sta Command
    lda #IWM_MODE_35
    tay
    phb
    jsr SetIwmMode
    plb
    lda Iwm::DataLatch
    lda Iwm::MotorOn
    rts
.endproc

;; Starts the motor of each drive that has a disk, and reads an address field, which says how many sides the disk has. A
;; disk without one is ejected.
.proc StartDrives
    stz a:Drive

    ;; Starts a drive.
    NextDrive:
    ldx a:Drive
    jsr SelectDrive
    jsr DetectDrive
    bcs DriveDone
    lda #SENSE_NO_DISK
    jsr SenseLine
    bmi DriveDone
    jsr StartMotor
    jsr ReadAddressField
    bit SearchPages
    bpl DriveDone
    jsr Eject

    ;; The next drive.
    DriveDone:
    inc a:Drive
    lda a:Drive
    cmp #DRIVES
    bcc NextDrive
    rts
.endproc

;; As <SelectDriveInUse>, for <Drive>. Nothing calls this. Falls into it.
;; Out: X = the drive
.proc SelectCurrentDrive
    ldx a:Drive
.endproc

;; Selects a drive if there is one. Falls into <SelectDrive> when there is.
;; In: X = the drive
;; Out: carry = set without a drive
;; Keeps: X, Y
.proc SelectDriveInUse
    sec
    lda a:DriveUnits,x
    beq SelectDrive::Return
.endproc

;; Selects a drive, and turns the drive line on.
;; In: X = the drive
;; Out: carry = clear
;; Keeps: X, Y
.proc SelectDrive
    lda Iwm::SelectDrive1,x
    lda Iwm::MotorOn
    clc

    ;; The carry says if there is a drive.
    Return:
    rts
.endproc

;; Turns the drive line off. The motors keep turning.
;; Keeps: X, Y
.proc DeselectDrives
    lda Iwm::MotorOff
    rts
.endproc

;; Moves the head to a track. Nothing calls this. Falls into <MoveHead>.
;; In: A = the track
.proc SeekTrack
    sta a:Track
.endproc

;; Moves the head to <Track>, through its hook: normally <SeekDefault>.
;; Out: carry = set when it did not get to track 0 on the way
.proc MoveHead
    jml SeekHook
.endproc

;; Starts the motor and moves the head to <Track>, from track 0 when the drive's track is not known.
;; Out: TrackSectors = the count of sectors on the track
;; Out: carry = set when the head did not get to track 0
.proc SeekDefault
    ldx a:Drive
    bit a:HeadTracks,x
    bpl Move
    jsr FindTrack0
    bcs Lost

    ;; Moves the head by the tracks between, in the direction of the difference.
    Move:
    jsr StartMotor
    sec
    ldx a:Drive
    lda a:HeadTracks,x
    sbc a:Track
    beq Arrived
    ldy #DRIVE_STEP_OUTWARD
    bcs Step
    ldy #DRIVE_STEP_INWARD
    eor #$FF
    adc #1

    ;; Sends the direction and steps.
    Step:
    tax
    tya
    jsr SendCommand
    jsr StepHead

    ;; The drive's track is the one asked for.
    Arrived:
    ldx a:Drive
    lda a:Track
    sta a:HeadTracks,x
    jsr CountSectors::FromTrack
    sta a:TrackSectors
    clc
    rts

    ;; The head did not get to track 0.
    Lost:
    lda #DISK_ERROR_NO_TRACK_0
    ora a:DiskErrors
    sta a:DiskErrors
    rts
.endproc

;; Moves the head by tracks, and waits about 0.14 ms after the last, at the fast speed.
;; In: X = the count of tracks
;; Keeps: Y
.proc StepHead
    lda #DRIVE_STEP
    jsr SendCommand

    ;; Waits for the step.
    WaitStep:
    jsr SenseLine::ReadSense
    bpl WaitStep
    dex
    bne StepHead
    ldx #79

    ;; Waits for the head to stop.
    Settle:
    dex
    bne Settle
    rts
.endproc

;; Waits twice as long as <Wait>: calls it, and falls into it.
;; In: A = half the milliseconds
;; Keeps: X, Y
.proc WaitTwice
    pha
    jsr Wait
    pla
.endproc

;; Waits, at the slow speed.
;; In: A = the milliseconds
;; Keeps: X, Y
.proc Wait
    sta Milliseconds
    lda SpeedRegister
    pha
    and #<(~SPEED_FAST)
    sta SpeedRegister

    ;; The next millisecond.
    NextMillisecond:
    lda #100
    sta DelayCount

    ;; 100 turns of 10 cycles.
    Delay:
    dec DelayCount
    nop
    bne Delay
    dec Milliseconds
    bne NextMillisecond
    pla
    sta SpeedRegister
    rts
.endproc

;; Moves the head out by 80 tracks, and waits until the drive says it is on track 0.
;; Out: carry = set when it never does
;; Out: HeadTracks = 0 for the drive
.proc FindTrack0
    lda #DRIVE_STEP_OUTWARD
    jsr SendCommand
    ldx #TRACKS
    jsr StepHead
    ldx #TRACKS

    ;; Looks at the drive's line every 7 ms, up to 80 times.
    NextLook:
    lda #7
    jsr Wait
    lda #SENSE_NOT_AT_TRACK_0
    jsr SenseLine
    bpl Found
    dex
    bne NextLook
    sec
    bra SetTrack

    ;; The head is on track 0.
    Found:
    clc

    ;; The drive's track is 0 either way.
    SetTrack:
    ldx a:Drive
    stz a:HeadTracks,x
    rts
.endproc

;; Ejects the disk, if there is one: up to 3 times, with about 2 seconds for each. While it does not come out,
;; <EjectPending> has the drive, and each call tries again.
;; Out: carry = set when it did not come out
.proc Eject
    lda #SENSE_NO_DISK
    jsr SenseLine
    bmi Return
    lda #DRIVE_MOTOR_OFF
    jsr SendCommand
    lda #200
    jsr Wait
    lda #3
    sta a:SeekTries
    ldx a:Drive
    stx a:EjectPending

    ;; Sends the command.
    TryEject:
    lda #DRIVE_EJECT
    jsr SendCommand
    lda #195
    sta a:FieldTries

    ;; Looks every 10 ms.
    WaitOut:
    lda #10
    jsr Wait
    lda #SENSE_NO_DISK
    jsr SenseLine
    bmi Out
    dec a:FieldTries
    bne WaitOut
    dec a:SeekTries
    bne TryEject
    lda #ERROR_IO
    brl SetError

    ;; The disk is out. The head's track is not known any more, and the next disk's motor takes longer.
    Out:
    ldx a:Drive
    sec
    ror a:EjectPending
    sec
    ror a:HeadTracks,x
    lda #FIRST_SPIN_UP_TIME
    sta a:SpinUpTimes,x
    lda #1
    jsr Wait

    ;; No error.
    Return:
    clc
    rts
.endproc

;; Waits until the disk turns at its speed.
;; Keeps: X, Y
.proc WaitReady
    lda #SENSE_NOT_READY
    jsr SenseLine

    ;; Reads the line until it is 0.
    Poll:
    bit Iwm::ReadMode
    bmi Poll
    rts
.endproc

;; Waits until one of the drive's lines is 1. Nothing calls this.
;; In: A = the line
;; Keeps: X, Y
.proc WaitLineSet
    jsr SenseLine

    ;; Reads the line until it is 1.
    Poll:
    bit Iwm::ReadMode
    bpl Poll
    rts
.endproc

;; Checks that the drive has a disk, that it is the same one, and that it can be written.
;; In: carry = set to write
;; Out: SenseLines = the three lines of <DiskLines>: bit 7 set when the disk can be written, bit 6 without a disk, and
;;   bit 5 when it was switched
;; Out: carry = set for an error, with <ERROR_OFFLINE>, <ERROR_DISK_SWITCHED> for an extended call but Status, or
;;   <ERROR_WRITE_PROTECTED>
.proc CheckDisk
    php
    ldx #DISK_LINES - 1

    ;; Keeps the next line.
    NextLine:
    lda l:FIRMWARE_BANK + DiskLines,x
    jsr SenseLine
    asl a
    ror SenseLines
    dex
    bpl NextLine
    plp
    lda #ERROR_OFFLINE
    bit SenseLines
    bvs Failed
    php
    lda Command
    beq CheckProtection
    lda a:ExtendedCall
    beq CheckProtection
    lda SenseLines
    and #SWITCHED_BIT
    beq CheckProtection
    lda #DRIVE_CLEAR_SWITCHED
    jsr SendCommand
    plp
    lda #ERROR_DISK_SWITCHED
    bra Failed

    ;; A read has no more to check.
    CheckProtection:
    plp
    bcc Return
    bmi Good
    lda #ERROR_WRITE_PROTECTED

    ;; Ends with the error in A.
    Failed:
    brl SetError

    ;; No error.
    Good:
    clc

    ;; The carry says if there is an error.
    Return:
    rts
.endproc

;; The lines that <CheckDisk> reads, last first.
DiskLines:
    .byte SENSE_WRITE_ENABLED, SENSE_NO_DISK, SENSE_SWITCHED
.assert * - DiskLines = DISK_LINES, "There are three lines."

;; Turns the motor on when it is off, and waits for it: 550 ms the first time after a disk went in, and 100 ms
;; later, since each wait is <WaitTwice>'s.
;; In: Drive = the drive
;; Out: X = the drive, if the motor was off
.proc StartMotor
    lda #SENSE_MOTOR_OFF
    jsr SenseLine
    bpl Return
    jsr SendCommand::Strobe
    ldx a:Drive
    lda a:SpinUpTimes,x
    jsr WaitTwice
    lda #SPIN_UP_TIME
    sta a:SpinUpTimes,x
    jsr WaitTwice

    ;; The motor turns.
    Return:
    rts
.endproc

;; Puts <Side> on the head line. Nothing calls this.
;; Keeps: X, Y
.proc SelectSideLine
    lda DiskPort
    and #<(~DISK_HEAD_LINE)
    bit a:Side
    bpl Store
    ora #DISK_HEAD_LINE

    ;; Sets the line.
    Store:
    sta DiskPort
    rts
.endproc

;; Reads one of the drive's sense lines.
;; In: A = the line, as `SENSE_NO_DISK`
;; Out: negative = the line
;; Keeps: X, Y
.proc SenseLine
    jsr SelectRegister

    ;; Reads the line that is on already.
    ReadSense:
    bit Iwm::LoadLatch
    lda Iwm::ReadMode
    rts
.endproc

;; Gives the drive a command.
;; In: A = the command, as `DRIVE_STEP`
;; Keeps: X, Y
.proc SendCommand
    jsr SelectRegister

    ;; Strobes the register that is on already.
    Strobe:
    bit Iwm::Phase3On
    bit Iwm::Phase3Off
    rts
.endproc

;; Puts the number of one of the drive's sixteen registers on its lines: bit 0 on CA2 (phase 2), bit 1 on the head line,
;; bit 2 on CA0 and bit 3 on CA1.
;; In: A = the register
;; Keeps: X, Y
.proc SelectRegister
    bit Iwm::Phase0Off
    bit Iwm::Phase1On
    bit Iwm::Phase3Off
    bit Iwm::Phase2Off
    lsr a
    bcc HeadLine
    bit Iwm::Phase2On

    ;; The head line.
    HeadLine:
    lsr a
    pha
    lda DiskPort
    and #<(~DISK_HEAD_LINE)
    bcc StoreHeadLine
    ora #DISK_HEAD_LINE

    ;; Sets it.
    StoreHeadLine:
    sta DiskPort
    pla
    lsr a
    bcc Phase1
    bit Iwm::Phase0On

    ;; CA1, which starts on.
    Phase1:
    lsr a
    bcs Return
    bit Iwm::Phase1Off

    ;; The lines are set.
    Return:
    rts
.endproc
