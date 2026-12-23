; retrocore: style=strict
;; Starting a call, and finding out what disks there are ($5DAF-$5E0C).

;; Makes the machine and the IWM ready for the drives. ROM 01 turns the drive line on; ROM 03 turns it off, sets the
;; IWM's mode itself, and keeps the call.
;; In: X = the unit
;; In: Command = the command, with <COMMAND_EXTENDED>
;; Out: Unit = the unit
;; Out: ExtendedCall = <COMMAND_EXTENDED> or 0, and <Command> without it
;; Out: LastParameters = the 12 bytes from <BufferPointer>, but with the unit for the sixth, in ROM 03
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
.if ROM_VERSION = 3
    ldx #CALL_SIZE - 1

    ;; Keeps the call.
    KeepCall:
    lda BufferPointer,x
    sta a:LastParameters,x
    dex
    bpl KeepCall
    lda Unit
    sta a:LastParameters + Parameters - 1 - BufferPointer
    lda #IWM_MODE_35
    tay
    bit Iwm::MotorOff
    bit Iwm::LoadLatch

    ;; Waits until the IWM's motor is off: its mode can only be set then.
    WaitOff:
    lda Iwm::ReadMode
    and #IWM_STATUS_MOTOR
    bne WaitOff
    bra TestMode

    ;; Writes the mode until the status has it.
    SetMode:
    sty Iwm::WriteMode

    ;; Compares the status with the mode.
    TestMode:
    tya
    eor Iwm::ReadMode
    and #IWM_STATUS_MODE
    bne SetMode
    lda Iwm::DataLatch
    rts
.else
    lda #IWM_MODE_35
    tay
    phb
    jsr SetIwmMode
    plb
    lda Iwm::DataLatch
    lda Iwm::MotorOn
    rts
.endif
.endproc

.if ROM_VERSION = 3
;; Reads an address field for the disk's sides, in up to 3 tries, and keeps the disk's kind: <KIND_ONE_SIDE> or
;; <KIND_TWO_SIDES>.
;; Out: DriveStates = the drive's kind, and <STATE_WRITE_PROTECTED> as it was
;; Out: DriveSides = bit 7 set for the drive when the disk has two sides
;; Out: carry = set when no field reads
;; Out: X = the drive, without an error
.proc ReadDiskKind
    lda #3
    sta a:FieldTries

    ;; Reads a field. A disk without a mark gets no other try.
    NextTry:
    jsr ReadAddressField
    bcc Good
    dec a:FieldTries
    beq Bad
    bit SearchPages
    bpl NextTry

    ;; The disk does not read.
    Bad:
    sec
    rts

    ;; The field says how many sides the disk has.
    Good:
    ldx a:Drive
    lda a:DriveStates,x
    and #STATE_WRITE_PROTECTED
    sta a:DriveStates,x
    lda a:SidesRead
    ora a:DriveSides,x
    sta a:DriveSides,x
    bmi TwoSides
    lda #KIND_ONE_SIDE
    bra Store

    ;; Two sides.
    TwoSides:
    lda #KIND_TWO_SIDES

    ;; Keeps the kind.
    Store:
    ora a:DriveStates,x
    sta a:DriveStates,x
    clc
    rts
.endproc

;; Reads the disk for its kind, from track 0, unless there is none.
;; In: X = the drive, which is selected
;; Out: Drive = the drive
;; Out: carry = set for an error, with A = <ERROR_OFFLINE> or <ERROR_IO>; without one it and A are as they were
.proc IdentifyDisk
    php
    pha
    stx a:Drive
    jsr ForgetKind
    lda #SENSE_NO_DISK
    jsr SenseLine
    sec
    bpl HasDisk
    pla
    lda #ERROR_OFFLINE
    bra Fail

    ;; Looks at the first side of track 0.
    HasDisk:
    jsr StartMotor
    jsr FindTrack0
    stz a:Side
    ldx a:Drive
    jsr ReadDiskKind
    pla
    bcc Good
    lda #ERROR_IO

    ;; Ends with the error in A.
    Fail:
    plp
    sec
    rts

    ;; The kind is known.
    Good:
    plp
    rts
.endproc
.else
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
.endif
