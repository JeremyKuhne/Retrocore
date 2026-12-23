; retrocore: style=strict
;; The routines and tables of the Macintosh Plus's ROM that its source doesn't have yet
;;
;; Each moves to its own module as the source reaches it.

;; The addresses of the traps' routines, packed (see <StartSystem>).
PackedTraps = $407E58

;; Sets up the SCSI Manager, and starts the disks' drivers.
InitScsi = $41FFC0
