; rom: $FF00-$FFFF sha256=a0a125996f1b00d3d8d88134c103f3848ed1e41d6919b4f77b50e24643632717
; data: $FF25-$FF26
; data: $FFE4-$FFE4
; data: $FFE7-$FFE7
; data: $FFFB-$FFFF
; runs: $FF27-$FFFA at $4C00
; label: $FF27 StartDrive
; label: $FF35 StartDrive::StepOut
; label: $FF40 StartDrive::CheckTrack
; label: $FF4A ReadDisk
; label: $FF4A ReadDisk::NextTrack
; label: $FF4C ReadDisk::WaitForHead
; label: $FF53 ReadDisk::NextSector
; label: $FF55 ReadDisk::TrySector
; label: $FF5F ReadDisk::WaitForSector
; label: $FF6B ReadDisk::NextBytes
; label: $FF81 ReadDisk::MoveData
; label: $FF88 ReadDisk::MoveByte
; label: $FF9F ReadDisk::Checked
; label: $FFC7 ReadDisk::StepIn
; label: $FFD5 ReadDisk::Done
; label: $FFDC ReadDisk::TryAgain
; label: $FFE2 Fail
; label: $FFE5 Fail::Overwrite
; label: $FFE8 Fail::Memory
; label: $FFF0 Fail::SendLetter
; label: $FFF5 Compare
; equate: PromAddress
;; The names of the Altair 8800's DBL 3.3 PROM, $FF00-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; How many times a sector is tried.
;; Also: RETRIES (DBL17)
TRIES = 16

;; What follows a sector's data.
STOP_BYTE = 255

.scope Sector

;; <STOP_BYTE>
STOP = 131

;; the sum of the data
CHECKSUM = 132

.endscope


;; Where the program goes, and where it starts.
;; Also: LOADADR (DBL17)
LoadAddress = $00

;; The 88-SIO's data port, where an error's letter goes.
;; Also: SIODATA (DBL17)
SioData = $01

;; The 88-ACR's status port, whose bit 0 is low when a byte waits.
;; Also: ACRCTL (DBL17)
CassetteStatus = $06

;; The 88-ACR's data port.
;; Also: ACRDATA (DBL17)
CassetteData = $07

;; Selects a drive, by its number, when written.
;; Also: DSELECT (DBL17)
DiskSelect = $08

;; The drive's status, when read. Each bit is 0 when what it says is true.
;; Also: DSTATUS (DBL17)
DiskStatus = $08

;; Commands to the drive, when written.
;; Also: DCMD (DBL17)
DiskControl = $09

;; The sector under the head, when read: bit 0 is 0 as it starts, and its number is above that.
;; Also: DSECTOR (DBL17)
DiskSector = $09

;; The bytes read from the disk.
;; Also: DDATA (DBL17)
DiskData = $0A

;; Where the loader runs, copied from the PROM.
;; Also: RAMLOC (DBL17)
RunAddress = $4C00

;; Selects drive 0, loads its head and steps it out to track 0.
;; Out: DE = <LoadAddress>
;; Also: ramImg (DBL17)
StartDrive = $4C00

.scope StartDrive

;; Steps out a track, once the head may move.
;; Also: home (DBL17)
StepOut = $4C0E

;; Goes on stepping out until the head is on track 0.
;; Also: chkTrk0 (DBL17)
CheckTrack = $4C19

.endscope


;; Reads the disk from the track the head is on, deselects the drive and runs the program.
;; In: DE = where the program goes
ReadDisk = $4C23

.scope ReadDisk

;; Starts a track, with its even sectors.
;; Also: loadTrk (DBL17)
NextTrack = $4C23

;; Waits for the head to settle.
;; Also: waitHd (DBL17)
WaitForHead = $4C25

;; Reads sector B, with all its tries.
;; Also: nextSec (DBL17)
NextSector = $4C2C

;; Reads sector B, with A tries left, for DE. The three are kept on the stack for another try. The $80 in D has no
;; use.
;; Also: readSec (DBL17)
TrySector = $4C2E

;; Waits for the sector's start, which its low bit shows for 30 microseconds.
;; Also: waitSec (DBL17)
WaitForSector = $4C38

;; Reads two bytes: one once bit 7 of the status is 0, and the next without looking, which has come by then.
;; Also: rdLoop (DBL17)
NextBytes = $4C44

;; Moves the data to its place, with its sum in B.
;; Also: secDone (DBL17)
MoveData = $4C5A

;; Moves a byte, and checks that memory keeps it.
;; Also: movLoop (DBL17)
MoveByte = $4C61

;; Goes on if zero is set, and tries the sector again if it isn't.
;; Also: movDone (DBL17)
Checked = $4C78

;; Steps in, once the head may move.
;; Also: stepNxt (DBL17)
StepIn = $4CA0

;; Deselects the drive and runs the program.
;; Also: done (DBL17)
Done = $4CAE

;; Tries a sector again, unless its tries have run out.
;; Also: readErr (DBL17)
TryAgain = $4CB5

.endscope


;; Gives up on a sector, with the letter 'C'.
;; Also: secErr (DBL17)
Fail = $4CBB

.scope Fail

;; Gives up on a program that ends above the PROM's start, with the letter 'O'.
;; Also: oWrtErr (DBL17)
Overwrite = $4CBE

;; Gives up on memory that did not keep a byte, with the letter 'M'.
;; Also: memErr (DBL17)
Memory = $4CC1

;; Sends the letter to the 88-SIO for good, whether or not it is ready for it.
;; Also: errHang (DBL17)
SendLetter = $4CC9

.endscope


;; Compares two addresses.
;; In: DE, HL = the addresses
;; Out: carry = set if HL is the higher, zero = set if they are the same
;; Keeps: B, C, D, E, H, L
;; Also: cmpDEHL (DBL17)
Compare = $4CCE

;; The `Sector` being read, in RAM after the loader. Its first bytes fill the PROM.
;; Also: dskBuf (DBL17)
SectorBuffer = $4CD4

;; The stack's top.
;; Also: STACK (DBL17)
StackTop = $4D62

;; Where MITS's cassettes of version 3.2 want their checksum loader to end. Its low byte is both the loader's length and
;; the byte the tape's leader is of.
CassetteLoaderEnd = $4EAE

;; Copies the loader into RAM and runs it.
CopyLoader = $FF00

;; Where the PROM is.
;; Also: ROMLOC (DBL17)
PromAddress = $FF00

.scope CopyLoader

;; Copies a byte.
;; Also: moveLp (DBL17)
NextByte = $FF08

.endscope


;; Loads a MITS cassette of version 3.2 from the 88-ACR, when run at $FF13, as the bootstrap an operator otherwise
;; keys in does: it passes over the tape's leader, reads the checksum loader after it into memory from its last byte
;; to its first, and runs that.
CassetteBootstrap = $FF13

.scope CassetteBootstrap

;; Reads a byte, if one waits. Each return below comes back here, by the address the stack pointer is set to.
;; Also: casLoop (DBL17)
NextByte = $FF16

;; The stack: where the returns go.
;; Also: jmpStk (DBL17)
ReturnAddress = $FF25

.endscope


;; The loader in the PROM.
LoaderImage = $FF27

