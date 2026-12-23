; retrocore: style=strict
;; Macintosh Plus ROM: the start of the SCSI bus and the last bytes ($41FFC0-$41FFFF)
;;
;; The ROM ends with the initials of its makers and the day.

;; Resets the SCSI bus, then loads and starts the drivers of the disks on it, with <StartScsiDisks>.
;; Out: StartedDisks = the disks that have a driver
.proc InitScsi
    clr.w [StartedDisks].w
    clr.w -[a7] ; <ScsiCall::RESET>.
    Trap SCSIDispatch
    jsr [StartScsiDisks]
    rts
.endproc

;; The initials of those who made the ROM, a string without its length, and the day.
Makers:
    .byte "HB JTC SC DLD PWD KWK LAK SEL B"
    .byte "Wed, Nov 6, 1985", $10
