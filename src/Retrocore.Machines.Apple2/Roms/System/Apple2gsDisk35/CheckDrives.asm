; retrocore: style=strict
;; What has become of a drive's disk since the last call, which only ROM 03 keeps ($49CF-$4A5C of its bank $FF).
;;
;; <DriveStates> has a byte for each drive, with the kind of its disk and three bits. The kind lasts while the disk
;; stays in the drive, so that a disk is read once to learn it.

;; Selects a drive, and brings its state up to date.
;; In: X = the drive
;; Out: overflow = set without a disk
;; Out: negative = set when the disk was switched
;; Out: zero = clear for a disk that cannot be written
;; Out: PreviousState = the state before
;; Keeps: X
.proc CheckDriveState
    jsr SelectDriveInUse

    ;; The same, for a drive that is selected.
    Selected:
    lda a:DriveStates,x
    sta a:PreviousState
    and #STATE_KIND
    ora #STATE_WRITE_PROTECTED
    sta a:DriveStates,x
    txy
    ldx #DISK_LINES

    ;; Turns a bit over for each line that is set.
    NextLine:
    lda l:FIRMWARE_BANK + DiskLines - 1,x
    jsr SenseLine
    bpl LineDone
    lda l:FIRMWARE_BANK + StateBits - 1,x
    eor a:DriveStates,y
    sta a:DriveStates,y

    ;; The next line.
    LineDone:
    dex
    bne NextLine
    tyx
    lda #STATE_WRITE_PROTECTED
    bit a:DriveStates,x
    rts
.endproc

;; The lines that <CheckDriveState> reads, last first.
DiskLines:
    .byte SENSE_WRITE_ENABLED, SENSE_NO_DISK, SENSE_SWITCHED
.assert * - DiskLines = DISK_LINES, "There is a byte for each line."

;; The bit of the state for each line.
StateBits:
    .byte STATE_WRITE_PROTECTED, STATE_NO_DISK, STATE_SWITCHED
.assert * - StateBits = DISK_LINES, "There is a bit for each line."

;; Checks that the drive has a disk, that it is the same one, and that it can be written. A disk that was switched is
;; another one, whose kind is not known.
;; In: carry = set to write
;; Out: X = the drive
;; Out: carry = set for an error, with A = <ERROR_OFFLINE>, <ERROR_DISK_SWITCHED> for an extended call, or
;;   <ERROR_WRITE_PROTECTED>
;; Out: negative = set, without an error, when the disk's kind is not known
;; Out: overflow = set without a disk
.proc CheckDisk
    php
    ldx a:Drive
    jsr CheckDriveState
    bvc HasDisk
    php
    jsr ForgetDisk
    plp
    bpl NoDisk
    jsr ClearSwitched
    bcs FailSwitched

    ;; There is no disk.
    NoDisk:
    lda #ERROR_OFFLINE

    ;; Ends with the error in A.
    FailSwitched:
    plp
    bra Fail

    ;; The disk may be another one.
    HasDisk:
    bpl TestProtection
    jsr ForgetKind
    jsr ClearSwitched
    bcs FailSwitched

    ;; A read has no more to check.
    TestProtection:
    plp
    bcc TestKind
    lda #STATE_WRITE_PROTECTED
    and a:DriveStates,x
    beq TestKind
    lda #ERROR_WRITE_PROTECTED

    ;; Ends with the error in A.
    Fail:
    sec
    bra Return

    ;; No error: tells if the kind is known.
    TestKind:
    lda a:DriveStates,x
    and #STATE_KIND
    clc
    bne Known
    bit a:DriveStates,x
    lda #$80
    rts

    ;; The kind is known.
    Known:
    lda #0

    ;; Overflow says if there is a disk.
    Return:
    bit a:DriveStates,x
    rts
.endproc

;; Clears the line that says the disk was switched.
;; Out: carry = set in an extended call, with A = <ERROR_DISK_SWITCHED>; or clear, with A = 0
;; Keeps: X, Y
.proc ClearSwitched
    lda #DRIVE_CLEAR_SWITCHED
    jsr SendCommand
    lda #0
    clc
    bit a:ExtendedCall
    bvc Return
    lda #ERROR_DISK_SWITCHED
    sec

    ;; The carry has the answer.
    Return:
    rts
.endproc
