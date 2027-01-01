; rom: $FF00-$FFFF sha256=544cb8f35ce94b31fbfa114dedb7095710b8f81b2eb97ba7dc88e3d2df5a1c21
; data: $FFD5-$FFD5
; data: $FFF6-$FFFF
; runs: $FF13-$FFF5 at $4C00
; label: $FF13 StartDrive
; label: $FF2F StartDrive::WaitForDisk
; label: $FF40 StartDrive::StepOut
; label: $FF4B StartDrive::CheckTrack
; label: $FF55 ReadDisk
; label: $FF55 ReadDisk::NextTrack
; label: $FF57 ReadDisk::NextSector
; label: $FF59 ReadDisk::TrySector
; label: $FF63 ReadDisk::WaitForSector
; label: $FF6F ReadDisk::NextByte
; label: $FF84 ReadDisk::MoveByte
; label: $FF9B ReadDisk::Checked
; label: $FFB8 ReadDisk::StepIn
; label: $FFC6 ReadDisk::Done
; label: $FFCD ReadDisk::TryAgain
; label: $FFD3 Fail
; label: $FFD6 Fail::Memory
; label: $FFE5 Fail::SendLetter
; label: $FFF0 Compare
;; The names of the Altair 8800's MDBL PROM, $FF00-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; An ACIA's character: 8 bits and two stop bits, at the rate of its clock, undivided.
ACIA_8_BITS = 16

;; How many times a sector is tried.
;; Also: RETRYS (MDBL14)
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
;; Also: DMAADR (MDBL14)
LoadAddress = $00

;; The 88-SIO's data port.
;; Also: SIODAT (MDBL14)
SioData = $01

;; The 88-PIO's data port.
;; Also: PIODAT (MDBL14)
PioData = $05

;; Turns a drive on, by its number, when written.
;; Also: MDENBL (MDBL14)
DiskSelect = $08

;; The drive's status, when read. Each bit is 0 when what it says is true.
;; Also: MDSTAT (MDBL14)
DiskStatus = $08

;; Commands to the drive, when written.
;; Also: MDCTRL (MDBL14)
DiskControl = $09

;; The sector under the head, when read: bit 0 is 0 as it starts, and its number is above that.
;; Also: MDSECT (MDBL14)
DiskSector = $09

;; The bytes read from the disk.
;; Also: MDDATA (MDBL14)
DiskData = $0A

;; The 88-2SIO's first ACIA's control register.
;; Also: ACCTRL (MDBL14)
Sio2Control = $10

;; The 88-2SIO's first ACIA's data register.
;; Also: ACDATA (MDBL14)
Sio2Data = $11

;; The 88-4PIO's first port's section B control register.
;; Also: P4CB0 (MDBL14)
Pio4ControlB0 = $22

;; The 88-4PIO's first port's section B data register, or its directions while its control register's bit 2 is 0.
;; Also: P4DB0 (MDBL14)
Pio4DataB0 = $23

;; The front panel's sense switches: A12 up for one stop bit on the 88-2SIO.
;; Also: SWTCHS (MDBL14)
SenseSwitches = $FF

;; Where the loader runs, copied from the PROM.
;; Also: RUNLOC (MDBL14)
RunAddress = $4C00

;; Sets the terminal boards and drive 0 up, and steps the head out to track 0.
;; Out: DE = <LoadAddress>
StartDrive = $4C00

.scope StartDrive

;; Turns drive 0 on, which stays off until it has a disk.
;; Also: WAITEN (MDBL14)
WaitForDisk = $4C1C

;; Steps out a track, once the head may move.
;; Also: SEEK00 (MDBL14)
StepOut = $4C2D

;; Goes on stepping out until the head is on track 0.
;; Also: CHK00 (MDBL14)
CheckTrack = $4C38

.endscope


;; Reads the disk from the track the head is on, turns the drive off and runs the program.
;; In: DE = where the program goes
ReadDisk = $4C42

.scope ReadDisk

;; Starts a track, with its even sectors.
;; Also: NXTRAC (MDBL14)
NextTrack = $4C42

;; Reads sector B, with all its tries.
;; Also: NXTSEC (MDBL14)
NextSector = $4C44

;; Reads sector B, with A tries left, for DE. The three are kept on the stack for another try. The $80 in D has no
;; use.
;; Also: RDSECT (MDBL14)
TrySector = $4C46

;; Waits for the sector's start, which its low bit shows for 30 microseconds.
;; Also: FNDSEC (MDBL14)
WaitForSector = $4C50

;; Reads a byte, once bit 7 of the status is 0.
;; Also: DWAIT (MDBL14)
NextByte = $4C5C

;; Moves a byte, and checks that memory keeps it.
;; Also: MOVLUP (MDBL14)
MoveByte = $4C71

;; Goes on if zero is set, and tries the sector again if it isn't.
;; Also: RDDONE (MDBL14)
Checked = $4C88

;; Steps in, once the head may move.
;; Also: WAITHD (MDBL14)
StepIn = $4CA5

;; Turns the drive off and runs the program.
;; Also: LDDONE (MDBL14)
Done = $4CB3

;; Tries a sector again, unless its tries have run out.
;; Also: BADSEC (MDBL14)
TryAgain = $4CBA

.endscope


;; Gives up on a sector: leaves 'C' at $0000 and at $0001 the address in <SectorBuffer> of the byte that was wrong, its
;; <Sector::STOP> or <Sector::CHECKSUM>.
;; In: HL = the address
Fail = $4CC0

.scope Fail

;; Gives up on memory that did not keep a byte: leaves 'M' at $0000 and the byte's address at $0001.
;; Also: MEMERR (MDBL14)
Memory = $4CC3

;; Sends the letter to the terminal, whichever board it is on.
;; Also: ERHANG (MDBL14)
SendLetter = $4CD2

.endscope


;; Compares two addresses.
;; In: DE, HL = the addresses
;; Out: carry = set if HL is the higher, zero = set if they are the same
;; Keeps: B, C, D, E, H, L
;; Also: CMP16 (MDBL14)
Compare = $4CDD

;; The `Sector` being read, in RAM after the loader. Its first bytes fill the PROM.
;; Also: SECBUF (MDBL14)
SectorBuffer = $4CE3

;; The stack's top.
;; Also: STACK (MDBL14)
StackTop = $4D71

;; Copies the loader into RAM and runs it.
CopyLoader = $FF00

.scope CopyLoader

;; Copies a byte.
;; Also: MLOOP (MDBL14)
NextByte = $FF08

.endscope


;; The loader in the PROM.
;; Also: RCODE (MDBL14)
LoaderImage = $FF13

