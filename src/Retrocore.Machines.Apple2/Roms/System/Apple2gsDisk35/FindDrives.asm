; retrocore: style=strict
;; Finding the drives ($64AB-$64FA).

.if ROM_VERSION = 3
;; Finds the drives: each has <DRIVE_WITHOUT_UNIT> in <DriveUnits> until <Initialize>, and <DRIVE_SUPER> in <DriveSides>
;; when it is a SuperDrive. A disk in a drive is read for its kind, and ejected when it does not read.
;; Out: DrivesWithoutUnit, DriveCount = the count of drives
.proc DetectDrives
    lda #STATE_NO_DISK
    ldx #DRIVES - 1

    ;; Clears what is known of a drive.
    Clear:
    sta a:DriveStates,x
    stz a:DriveUnits,x
    stz a:DriveSides,x
    dex
    bpl Clear
    stz a:DrivesWithoutUnit
    stz a:DriveCount
    lda #$A0
    sta a:DetectMark
    sec
    ror a:EjectPending
    ldx #DRIVES
    bra DriveDone

    ;; Looks for a drive.
    NextDrive:
    jsr SelectDrive
    jsr DetectDrive
    bcs DriveDone
    lda #DRIVE_CLEAR_SWITCHED
    jsr SendCommand
    inc a:DrivesWithoutUnit
    inc a:DriveCount
    lda #DRIVE_WITHOUT_UNIT
    sta a:DriveUnits,x
    lda #SENSE_SUPER_DRIVE
    jsr SenseLine
    bpl TestCommand
    lda #DRIVE_SUPER
    ora a:DriveSides,x
    sta a:DriveSides,x

    ; For an extended `Write` whose <Parameters> has bit 6 the disk was not to be read. It always is: the AND takes the
    ; bit that is compared, and <Prepare> has taken it before.
    TestCommand:
    lda Command
    and #<(~COMMAND_EXTENDED)
    cmp #COMMAND_EXTENDED | COMMAND_WRITE
    bne ReadDisk
    bit Parameters
    bvs DriveDone

    ;; Reads the disk.
    ReadDisk:
    jsr CheckDriveState::Selected
    clc
    jsr IdentifyDisk
    bcc DriveDone
    jsr Eject

    ;; The next drive, from the second to the first.
    DriveDone:
    dex
    stx a:Drive
    bpl NextDrive
    bit Iwm::MotorOff
    rts
.endproc
.else
;; Finds the drives: each has <DRIVE_WITHOUT_UNIT> in <DriveUnits> until <Initialize>. <DriveSides> says two sides for
;; both, whatever <StartDrives> found.
;; Out: DrivesWithoutUnit = the count of drives
.proc DetectDrives
    lda #TWO_SIDES
    sta a:DriveSides
    sta a:DriveSides + 1
    stz a:DriveUnits
    stz a:DriveUnits + 1
    stz a:DrivesWithoutUnit
    ldx #DRIVES - 1
    stx a:Drive

    ;; Looks for a drive.
    NextDrive:
    jsr SelectDrive
    jsr DetectDrive
    bcs DriveDone
    inc a:DrivesWithoutUnit
    lda #DRIVE_WITHOUT_UNIT
    sta a:DriveUnits,x

    ;; The next drive.
    DriveDone:
    dex
    stx a:Drive
    bpl NextDrive
    jmp DeselectDrives
.endproc
.endif

;; Looks for a drive on the drive line: its step direction must go where the commands say.
;; Out: carry = set without a drive
;; Keeps: X, Y
.proc DetectDrive
    lda #DRIVE_STEP_INWARD
    jsr SendCommand

    ; A command leaves 0 in A: the step direction's line.
    jsr SenseLine
    bmi None
    lda #DRIVE_STEP_OUTWARD
    jsr SendCommand
    jsr SenseLine
    bpl None
    lda #DRIVE_STEP_INWARD
    jsr SendCommand
    jsr SenseLine
    clc
    bpl Return

    ;; No drive.
    None:
    sec

    ;; The carry has the answer.
    Return:
    rts
.endproc
