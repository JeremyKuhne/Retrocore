; retrocore: style=strict
;; TOS: THE DISKS' FORMATS
;;
;; What `Protobt` writes into a boot sector. Tos.asm describes the system as a whole.

;; What a boot sector says of a disk with 512 bytes in a sector. The words have their low
;; bytes first.
;; Parameters:
;;   clusterSectors = the sectors of a cluster
;;   entries = the entries of the root's directory
;;   sectors = the sectors of the disk
;;   media = the byte that tells the kind of disk
;;   tableSectors = the sectors of a FAT
;;   trackSectors = the sectors of a track
;;   sides = the sides
.macro DiskFormat clusterSectors, entries, sectors, media, tableSectors, trackSectors, sides
    .word 512
    .byte clusterSectors
    .word 1 ; the boot sector
    .byte 2 ; FATs
    .word entries, sectors
    .byte media
    .word tableSectors, trackSectors, sides, 0
.endmacro

;; The disks' parameters that `Protobt` puts into a boot sector, by its kinds of disks.
BootSectorPrototypes:
    DiskFormat 1, 64, 360, $FC, 2, 9, 1
    DiskFormat 2, 112, 720, $FD, 2, 9, 2
    .if TOS_VERSION >= $104
    DiskFormat 2, 112, 720, $F9, 5, 9, 1
    .else
    DiskFormat 2, 112, 720, $F8, 5, 9, 1
    .endif
    DiskFormat 2, 112, 1440, $F9, 5, 9, 2
    .if TOS_VERSION >= $206
    DiskFormat 2, 224, 2880, $F0, 5, 18, 2
    DiskFormat 2, 224, 5760, $F0, 10, 36, 2
    .elseif TOS_VERSION = $205
    DiskFormat 2, 224, 2880, $F9, 6, 18, 2
    .byte 0 ; to an even address
    .endif
