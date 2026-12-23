; retrocore: style=strict
;; The routines and tables of the Macintosh Plus's ROM that its source doesn't have yet
;;
;; Each moves to its own module as the source reaches it.

;; The routine of the SCSIDispatch trap, $A815.
SCSIDispatchRoutine = $41712C

;; The routine of trap $A058.
TrapA058 = $4175D2

;; The routine of trap $A059.
TrapA059 = $4175E0

;; The routine of trap $A05A.
TrapA05A = $4175FA

;; Sets up the SCSI Manager, and starts the disks' drivers.
InitScsi = $41FFC0
