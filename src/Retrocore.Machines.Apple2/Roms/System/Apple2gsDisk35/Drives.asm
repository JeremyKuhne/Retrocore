; retrocore: style=strict
;; The drives: their motors, heads, lines and commands ($5E22-$5E83 and $5EA6-$5FE5).
;;
;; A drive has sixteen registers, chosen by the phase lines CA0 to CA2 and the head line. A command is a register
;; strobed with LSTRB, phase 3; a sense line is a register read as bit 7 of the IWM's status.

;; Moves the head to a track. In ROM 00 and ROM 01 nothing calls this. Falls into <MoveHead>.
;; In: A = the track
.proc SeekTrack
    sta a:Track
.endproc

;; Moves the head to <Track>, through its hook: normally <SeekDefault>.
;; Out: carry = set when it did not get to track 0 on the way
.proc MoveHead
    jml SeekHook
.endproc

;; Moves the head to <Track>, from track 0 when the drive's track is not known. ROM 00 and ROM 01 start the motor for
;; it.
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
.if ROM_VERSION != 3
    jsr StartMotor
.endif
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

.if ROM_VERSION != 3
.include "Waits.asm"
.endif

.if ROM_VERSION = 3
;; Moves the head to track 0: out by 80 tracks unless it is there, then waits until the drive says so.
;; Out: carry = set when it never does
;; Out: HeadTracks = 0 for the drive
.proc FindTrack0
    lda #DRIVE_STEP_OUTWARD
    jsr SendCommand
    lda #SENSE_NOT_AT_TRACK_0
    jsr SenseLine
    clc
    bpl SetTrack
    ldx #TRACKS
    jsr StepHead
    ldx #85

    ;; Looks at the drive's line every 7 ms, up to 85 times.
    NextLook:
    lda #7
    jsr Wait
    lda #SENSE_NOT_AT_TRACK_0
    jsr SenseLine
    clc
    bpl SetTrack
    dex
    bne NextLook
    sec

    ;; The drive's track is 0 either way.
    SetTrack:
    ldx a:Drive
    stz a:HeadTracks,x
    rts
.endproc
.else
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
.endif

.if ROM_VERSION = 3
;; Ejects the disk, if there is one: up to 3 times, with about 2 seconds for each. While it does not come out,
;; <EjectPending> has the drive, and each call tries again. The head goes to track 79 first, and the motor gets 6 ms for
;; each track from there to where the head was, 204 ms at least, to stop.
;; Out: carry = set when it did not come out
;; Out: X = the drive, without an error
.proc Eject
    lda #SENSE_NO_DISK
    jsr SenseLine
    bmi Forget
    ldx a:Drive
    lda a:HeadTracks,x
    bpl MoveIn

    ; A track that is not known counts as 0.
    lda #0

    ;; Moves the head to the last track.
    MoveIn:
    pha
    lda #TRACKS - 1
    jsr SeekTrack
    lda #DRIVE_MOTOR_OFF
    jsr SendCommand
    pla
    sta a:Track

    ; The command leaves the carry set: bit 3 of its number.
    lda #TRACKS
    sbc a:Track
    cmp #34
    bcs WaitMotor
    lda #34

    ;; Three times the count, in <WaitTwice>'s units of 2 ms.
    WaitMotor:
    sta a:Track
    asl a
    clc
    adc a:Track
    jsr WaitTwice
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

    ;; The disk is out.
    Out:
    lda #1
    jsr Wait
    sec
    ror a:EjectPending

    ;; There is no disk now.
    Forget:
    ldx a:Drive
    jsr ForgetDisk

    ;; No error.
    Return:
    clc
    rts
.endproc
.else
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
.endif

.if ROM_VERSION = 3
;; Waits until the disk turns at its speed, for about 1.2 seconds at most.
;; Out: carry = set when it does not
.proc WaitReady
    lda #SENSE_NOT_READY
    jsr SenseLine

    ;; Reads the line, which is 0 when the disk is ready.
    Poll:
    bit Iwm::ReadMode
    bmi NotYet

    ;; The disk is ready.
    Ready:
    clc
    rts

    ;; Looks every millisecond, 220 times and then 4 times 256.
    NotYet:
    ldx #5
    ldy #220

    ;; The next look.
    NextLook:
    lda #1
    jsr Wait
    bit Iwm::ReadMode
    bpl Ready
    dey
    bne NextLook
    dex
    bne NextLook
    sec

    ;; The carry has the answer.
    Return:
    rts
.endproc
.else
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
;; Out: SenseLines = the lines of <DiskLines>: bit 7 set when the disk can be written, bit 6 without a disk, and after
;;   ROM 00 bit 5 when it was switched
;; Out: carry = set for an error, with <ERROR_OFFLINE>, <ERROR_DISK_SWITCHED> for an extended call but, after ROM 00,
;;   Status, or <ERROR_WRITE_PROTECTED>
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
.if ROM_VERSION = 0
    bvc CheckSwitch
    brl SetError

    ;; There is a disk.
    CheckSwitch:
    jsr CheckSwitched
.endif
    bvs Failed
.if ROM_VERSION != 0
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
.endif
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
.if ROM_VERSION = 0
    .byte SENSE_WRITE_ENABLED, SENSE_NO_DISK
.else
    .byte SENSE_WRITE_ENABLED, SENSE_NO_DISK, SENSE_SWITCHED
.endif
.assert * - DiskLines = DISK_LINES, "There is a byte for each line."
.endif

.if ROM_VERSION = 3
;; Turns the motor on when it is off, and waits for it: 500 ms the first time for a disk, and 100 ms later.
;; In: Drive = the drive
;; Out: X = the drive, if the motor was off
.proc StartMotor
    lda #SENSE_MOTOR_OFF
    jsr SenseLine
    bpl Return
    jsr SendCommand::Strobe
    ldx a:Drive
    lda #DISK_STARTED
    bit a:DriveSides,x
    bne Again
    ora a:DriveSides,x
    sta a:DriveSides,x
    lda #FIRST_SPIN_UP_TIME
    bra WaitMotor

    ;; The disk has turned before.
    Again:
    lda #SPIN_UP_TIME

    ;; Waits.
    WaitMotor:
    jsr WaitTwice

    ;; The motor turns.
    Return:
    rts
.endproc
.else
;; Turns the motor on when it is off, and waits for it: 550 ms the first time after a disk went in, and 100 ms
;; later, since each wait is <WaitTwice>'s.
;; In: Drive = the drive
;; Out: X = the drive, if the motor was off
.proc StartMotor
.if ROM_VERSION = 0
    lda #UNREAD_TIME_1
    sta a:UnreadTimes
    lda #UNREAD_TIME_2
    sta a:UnreadTimes + 1
.endif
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
.endif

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
