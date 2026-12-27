; retrocore: style=strict

;; The parameters of the kinds of disk, which every driver has at its start.

.if DRIVER = DRIVER_NMS8250

    ; Nothing uses this byte.
    .byte 7

.endif

;; The parameters of the disks with the media descriptors $F8 to $FF, 18 bytes each, for <DriverMakeTable>: descriptor,
;; sector size, mask and shift for directory entries in a sector, mask and shift for sectors in a cluster, first sector
;; of the FAT, number of FATs, directory entries, first sector of data, number of clusters plus 1, sectors of a FAT, and
;; first sector of the directory. The NMS 8250 has only the four for 80 cylinders.
DriverTables:
    ; 80 cylinders, 1 side, 9 sectors.
    .byte $F8
    .word 512
    .byte 15, 4, 1, 2
    .word 1
    .byte 2, 112
    .word 12, 355
    .byte 2
    .word 5

;; The start sets each drive up with these, whose FAT is the largest. The byte before them stands for the drive.
DriverDefaultTable = * - 1

    ; 80 cylinders, 2 sides, 9 sectors.
    .byte $F9
    .word 512
    .byte 15, 4, 1, 2
    .word 1
    .byte 2, 112
    .word 14, 714
    .byte 3
    .word 7

    ; 80 cylinders, 1 side, 8 sectors.
    .byte $FA
    .word 512
    .byte 15, 4, 1, 2
    .word 1
    .byte 2, 112
    .word 10, 316
    .byte 1
    .word 3

    ; 80 cylinders, 2 sides, 8 sectors.
    .byte $FB
    .word 512
    .byte 15, 4, 1, 2
    .word 1
    .byte 2, 112
    .word 12, 635
    .byte 2
    .word 5

    .if DRIVER != DRIVER_NMS8250

    ; 40 cylinders, 1 side, 9 sectors.
    .byte $FC
    .word 512
    .byte 15, 4, 0, 1
    .word 1
    .byte 2, 64
    .word 9, 352
    .byte 2
    .word 5

    ; 40 cylinders, 2 sides, 9 sectors.
    .byte $FD
    .word 512
    .byte 15, 4, 1, 2
    .word 1
    .byte 2, 112
    .word 12, 355
    .byte 2
    .word 5

    ; 40 cylinders, 1 side, 8 sectors.
    .byte $FE
    .word 512
    .byte 15, 4, 0, 1
    .word 1
    .byte 2, 64
    .word 7, 314
    .byte 1
    .word 3

    ; 40 cylinders, 2 sides, 8 sectors.
    .byte $FF
    .word 512
    .byte 15, 4, 1, 2
    .word 1
    .byte 2, 112
    .word 10, 316
    .byte 1
    .word 3

    .endif
