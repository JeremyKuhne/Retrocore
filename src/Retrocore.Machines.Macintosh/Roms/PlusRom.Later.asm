; retrocore: style=strict
;; The routines and tables of the Macintosh Plus's ROM that its source doesn't have yet
;;
;; Each moves to its own module as the source reaches it.

;; Where the disk driver's three vectors from <JFetch> are, as <SetVectors> takes them.
DriverVectors = $402030

;; Sets up the keyboard driver.
InitKeyboard = $402568

;; Mounts a volume whose disk isn't in a drive again, asking for the disk if it has to, and then runs the call that
;; needed it again, for <DiskSwitchHook>.
AskForDisk = $402A86

;; Ejects a disk, with a beep if the drive can't.
EjectDrive = $402C1C

;; Makes a cache.
;; In: d0 = its buffers, d1 = the bytes in each, a6 = a second stack, which it saves registers on
;; Out: d0 = 0, or an error, zero = set when there is none, a1 = the cache
MakeCache = $40799A

;; Looks for SCSI disks and starts their drivers.
StartScsiDisks = $407D40

;; The addresses of the traps' routines, packed (see <StartSystem>).
PackedTraps = $407E58

;; Sets up the SCSI Manager, and starts the disks' drivers.
InitScsi = $41FFC0
