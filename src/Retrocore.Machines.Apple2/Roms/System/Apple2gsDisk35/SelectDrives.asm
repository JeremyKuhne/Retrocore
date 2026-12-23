; retrocore: style=strict
;; Selecting a drive ($5E0D-$5E21).

.if ROM_VERSION != 3
;; As <SelectDriveInUse>, for <Drive>. Nothing calls this. Falls into it.
;; Out: X = the drive
.proc SelectCurrentDrive
    ldx a:Drive
.endproc
.endif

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
.if ROM_VERSION = 3
    bit Iwm::SelectDrive1,x
    bit Iwm::MotorOn
.else
    lda Iwm::SelectDrive1,x
    lda Iwm::MotorOn
.endif
    clc

    ;; The carry says if there is a drive.
    Return:
    rts
.endproc

;; Turns the drive line off. The motors keep turning. Nothing calls this in ROM 03.
;; Keeps: X, Y
.proc DeselectDrives
.if ROM_VERSION = 3
    bit Iwm::MotorOff
.else
    lda Iwm::MotorOff
.endif
    rts
.endproc
