; retrocore: style=strict
;; The routines and tables of the Macintosh Plus's ROM that its source doesn't have yet
;;
;; Each moves to its own module as the source reaches it.

;; Finds a mounted volume by its number.
;; In: d0 = the number, a word
;; Out: d0 = 0, or an error, zero = set when it is there, a2 = its volume control block
;; Keeps: d1-d7, a0, a1, a3-a7
FindVolume = $402CA6

;; Makes a parameter block of <PARAMETER_BLOCK_BYTES> on the stack, all 0.
;; Out: a0 = the block, which is at the top of the stack
;; Keeps: d1-d7, a1-a6
MakeParameterBlock = $402DE6

;; Changes what a volume's information says.
SetVolInfo = $4039CE

;; Makes a directory, by its path, the one that is used when none is named: call 3 of <HfsDispatch>.
ChangeDirectory = $403B1A

;; Gets the volume and the directory that are used when none is named: call 4 of <HfsDispatch>.
GetDefaultDirectory = $403B4E

;; Makes a working directory: a number that says a volume and a directory of it.
OpenWD = $403B72

;; Takes a working directory back.
CloseWD = $403C1E

;; Gets what a working directory stands for.
GetWDInfo = $403C58

;; Sets whether calls look for a file in <SearchPath>, and the routine 6 bytes before that table: call 12 of
;; <HfsDispatch>.
SetSearchPath = $4037F6

;; As <GetWDInfo>, without waiting in the queue: call 15 of <HfsDispatch>.
GetDirectoryAtOnce = $403D04

;; As <OpenWD>, for a directory by its number and without waiting in the queue: call 13 of <HfsDispatch>.
OpenDirectoryAtOnce = $403D60

;; As <ChangeDirectory>, for a directory by its number and without waiting in the queue: call 14 of
;; <HfsDispatch>.
SetDirectoryAtOnce = $403D8A

;; Opens a file.
OpenFile = $404024

;; Makes a directory.
DirCreate = $4041D6

;; Moves a file or a directory to another directory.
CatMove = $404630

;; Changes what the catalog has about a file or a directory.
SetCatInfo = $404908

;; Gets what the catalog has about a file or a directory.
GetCatInfo = $404AD0

;; Reads from a file.
ReadFile = $404F18

;; Writes to a file.
WriteFile = $40502A

;; Closes a file.
CloseFile = $40514E

;; Gets information about an open file.
GetFCBInfo = $4053B2

;; Locks a part of a file, or unlocks it, for a volume on a file server. The ROM does nothing for its own volumes.
LockRange = $405466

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
