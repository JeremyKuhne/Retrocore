; rom: $E900-$E9FF sha256=a856745148effb0d1e539dce267940333254df301897434d4c94a7f473ba0a3d
; data: $E9A3-$E9AA
; data: $E9FF-$E9FF
;; The names of the North Star single density controller's boot PROM, $E900-$E9FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; <Transfer> writes sectors.
COMMAND_WRITE = 0

;; <Transfer> reads sectors. The next command, 2, compares them with memory.
COMMAND_READ = 1

;; <Transfer>: the sector's sync character did not come.
ERROR_NO_SYNC = 1

;; <Status>: the head is on track 0.
TRACK_ZERO = 1

;; <Transfer>: the sector's check character is wrong.
ERROR_CHECK = 2

;; The starts of sectors to wait for after a step: up to 40 milliseconds.
STEP_SECTORS = 2

;; <Status>: the card has found the sector's sync character, and its bytes follow.
BODY = 4

;; The sector of track 0 that the DOS starts in.
BOOT_SECTOR = 4

;; How many times <Boot> tries.
TRIES = 10

;; <SectorStatus>: the sector's number, 0 to 9.
SECTOR_MASK = 15

;; <Status>: the motors are on.
MOTORS_ON = 16

;; A track that no disk has, for a drive whose head may be anywhere.
UNKNOWN_TRACK = 89

;; <Status>: a sector has begun since <ClearSectorFlag>.
SECTOR_FLAG = 128

;; Where the DOS goes. Its first 4 bytes are the variables below, so reading the DOS's first sector sets them: track 0
;; for drive 1, <UNKNOWN_TRACK> for the others, and drive 1 selected.
DosArea = $2000

;; The track each drive's head is on, drive 1's first, or <UNKNOWN_TRACK>.
DriveTracks = $2000

;; The drive selected, 1 to 3.
SelectedDrive = $2003

;; Where the DOS starts once its first sector is read.
DosStart = $2004

;; Where the DOS has <Transfer>'s code for comparing sectors with memory.
DosVerify = $2007

;; Where the DOS has <Transfer>'s code for writing sectors.
DosWrite = $200A

;; The top of the PROM's stack, after the DOS's first sector.
StackTop = $2114

;; Boots the disk in drive 1. After <TRIES> failures it stops in a loop.
Boot = $E900

;; Reads, writes or compares sectors of 256 bytes, all on one track.
;;
;; The DOS and CP/M for this controller call it here, at $E91E. A command of 0 goes to <DosWrite> and one of 2 to
;; <DosVerify>, with B the first sector's number, HL the address and the count of sectors on the stack.
;; In: A = how many sectors, B = the track, C = the drive, D = the first sector, E = <COMMAND_WRITE>, <COMMAND_READ> or
;;     2 to compare, HL = the address in memory
;; Out: zero = set if all went well, A = <ERROR_NO_SYNC> or <ERROR_CHECK> when reading didn't, HL = the address after
;;      the last byte read
Transfer = $E91E

.scope Transfer

;; Reads a sector to HL, after looking for its sync character.
ReadSector = $E94C

.endscope


;; Moves a drive's head to a track.
;;
;; A step that ends on track 0 is the last, however many were left. That is how a head that may be anywhere is brought
;; there: from <UNKNOWN_TRACK> to 0 is more steps than a disk has tracks.
;; In: A = the track, HL = the drive's entry in <DriveTracks>
Seek = $E964

;; Ends a try of <Boot>'s: starts the DOS if zero is set, and tries again if it isn't.
Finish = $E998

;; Ends <Transfer> with an error: drops the count of sectors, and clears zero.
;; In: A = the error, not 0
;; Out: zero = clear
;; Keeps: A, D, E, H, L
TransferFailed = $E9AB

;; Reads a sector's 256 bytes and its check character, once the sync character is found. It is the rest of
;; <Transfer::ReadSector>.
;; In: C = 0, for 256 bytes, DE = <DiskData>, HL = the address in memory
ReadBody = $E9AE

;; Waits for the start of the next sector.
;; Out: D = 0
;; Keeps: B, C, E, H, L
WaitForSector = $E9CE

;; Waits for the starts of D sectors, keeping the motors on.
;; In: D = how many
;; Out: D = 0
;; Keeps: B, C, E, H, L
WaitForSectors = $E9D0

;; Turns the motors on if they are off, and selects a drive if it isn't the one selected or the motors were off, as the
;; card drops the drive when it stops them.
;; In: B = the high byte of <CardCommands>, C = the drive
;; Keeps: B, C, E, H, L
StartDrive = $E9E0

;; The page of the card's commands. A read of <CardCommands> + 1, 2 or 3 selects that drive, and lowers its head.
CardCommands = $EB00

;; Ends a step's pulse, on which the head moves.
StepOff = $EB08

;; Starts a step's pulse.
StepOn = $EB09

;; Gives the first status byte: <SECTOR_FLAG>, <MOTORS_ON>, <BODY> and <TRACK_ZERO>.
Status = $EB10

;; Clears <SECTOR_FLAG>.
ClearSectorFlag = $EB14

;; Makes the next steps go out, towards track 0.
DirectionOut = $EB1C

;; Makes the next steps go in.
DirectionIn = $EB1D

;; Gives the second status byte, with the sector under the head in <SECTOR_MASK>.
SectorStatus = $EB30

;; Gives the next byte from the disk, and stops the CPU until there is one.
DiskData = $EB50

;; Gives the first status byte as <Status> does, and keeps the motors on for another 16 turns or so, starting them if
;; they are off. The status is from before that.
MotorStatus = $EB90

