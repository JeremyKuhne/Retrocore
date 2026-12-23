; retrocore: style=strict
;; Finding the drives, and the addresses of their memory ($64AB-$653F).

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

;; Status 6: gives the address of the drives' variables, from <ExtendedCall>, in 4 bytes.
;; Out: X, Y = 4, the count of bytes
.proc StatusVariables
    clc
    xce
    php
    rep #%00110000
    .a16
    .i16
    ldy #0
    lda #.loword(ExtendedCall)
    sta [BufferPointer],y
    iny
    iny
    lda #.bankbyte(ExtendedCall)
    sta [BufferPointer],y

    ;; The address is stored: gives the count, without an error.
    AddressStored:
    plp
    .a8
    .i8
    iny
    iny
    tyx
    ldy #0
    stz a:ErrorCode
    xce
    clc
    rts
.endproc

;; Status 7: gives the address of the nibble lanes in 4 bytes.
;; Out: X, Y = 4, the count of bytes
.proc StatusBuffers
    clc
    xce
    php
    rep #%00110000
    .a16
    .i16
    ldy #0
    lda #.loword(NibbleLane1)
    sta [BufferPointer],y
    iny
    iny
    lda #.bankbyte(NibbleLane1)
    sta [BufferPointer],y
    bra StatusVariables::AddressStored
.endproc
.a8
.i8

    ; Not used.
    .res 15
