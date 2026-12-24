; retrocore: style=strict
;; ROM 00's check for a disk that was switched ($73DF-$73FF).

;; Checks for <CheckDisk> whether the disk was switched, and clears the drive's note of it.
;; Out: overflow = set when it was, for an extended call, with A = <ERROR_DISK_SWITCHED>
;; Keeps: carry, negative, zero
.proc CheckSwitched
    php
    lda #SENSE_SWITCHED
    jsr SenseLine
    pha
    lda #DRIVE_CLEAR_SWITCHED
    jsr SendCommand
    pla
    bpl NotSwitched
    lda a:ExtendedCall
    beq NotSwitched
    lda #ERROR_DISK_SWITCHED
    plp
    sep #%01000000
    bvs Return

    ;; The same disk, or a call that does not get the error.
    NotSwitched:
    plp
    rep #%01000000

    ;; The answer is in the flags.
    Return:
    rts
.endproc

    ; Not used, up to the self test at $7400.
    .res $7400 - *
