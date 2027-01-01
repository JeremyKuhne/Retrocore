; rom: $FF00-$FFFF sha256=9bc8cf7e8c3a26818c8c2dd56b0ac4a0b47da54862ad518804f030bf4b6d7bd1
; data: $FFDD-$FFDD
; data: $FFFE-$FFFF
; runs: $FF13-$FFFF at $2C00
; label: $FF13 LoadDisk
; label: $FF2F LoadDisk::WaitForDrive
; label: $FF40 LoadDisk::SeekTrackZero
; label: $FF4B LoadDisk::CheckTrackZero
; label: $FF55 LoadDisk::NextTrack
; label: $FF57 LoadDisk::NextSector
; label: $FF59 LoadDisk::ReadSector
; label: $FF63 LoadDisk::WaitForSector
; label: $FF6F LoadDisk::WaitForData
; label: $FF85 LoadDisk::SectorRead
; label: $FF8C LoadDisk::MoveByte
; label: $FFA3 LoadDisk::Checked
; label: $FFC0 LoadDisk::WaitToStep
; label: $FFCE LoadDisk::Done
; label: $FFD5 LoadDisk::BadSector
; label: $FFDB SectorError
; label: $FFDE MemoryError
; label: $FFED MemoryError::SendForever
; label: $FFF8 Compare
; label: $FFFE Buffer
;; The names of the Altair 8800's DBL PROM, $FF00-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; A sector starts, 0 when true.
;; Also: SECTRU (DBL41)
SECTOR_STARTS = 1

;; The bit of an MC6850's control register that, with <ACIA_8_BITS>, chooses one stop bit.
ACIA_ONE_STOP_BIT = 4

;; Sets up an MC6850 for 8 bits, no parity and two stop bits, with its clock not divided. <ACIA_ONE_STOP_BIT> added to
;; it makes that one stop bit.
ACIA_8_BITS = 16

;; What follows a sector's data.
STOP_BYTE = 255

.scope Sector

;; Always <STOP_BYTE>.
STOP = 131

;; The low byte of the sum of the data.
CHECKSUM = 132

.endscope


;; Where the program on the disk goes, and where it starts. An error leaves its code and address here.
;; Also: DMAADR (DBL41)
LoadAddress = $00

;; The 88-SIO's data.
;; Also: SIOTXD (DBL41)
SioData = $01

;; The 88-PIO's data.
;; Also: PIOTXD (DBL41)
PioData = $05

;; Selects a drive, when written.
;; Also: DSLCT (DBL41)
DiskSelect = $08

;; The selected drive's status, when read. Each bit is 0 when what it says is true.
;; Also: DSTAT (DBL41)
DiskStatus = $08

;; Commands to the selected drive, when written.
;; Also: DCTRL (DBL41)
DiskControl = $09

;; The sector under the head, when read: <SECTOR_STARTS>, and its number in bits 1 to 5.
;; Also: DSECTR (DBL41)
DiskSector = $09

;; The bytes read from the disk.
;; Also: DDATA (DBL41)
DiskData = $0A

;; The 88-2SIO's first port's control register, an MC6850 ACIA's.
;; Also: SIO2C0 (DBL41)
Sio2Control = $10

;; The 88-2SIO's first port's data.
;; Also: SIO2T0 (DBL41)
Sio2Data = $11

;; The 88-4PIO's first port's control register for its section B, an MC6820 PIA's.
;; Also: PIO4CB0 (DBL41)
Pio4ControlB0 = $22

;; The 88-4PIO's first port's section B: its data, or which of its bits are outputs while bit 2 of <Pio4ControlB0> is 0.
;; Also: PIO4DB0 (DBL41)
Pio4DataB0 = $23

;; The sense switches, A15 to A8.
;; Also: SENSE (DBL41)
SenseSwitches = $FF

;; Sets up the terminal boards and drive 0, seeks track 0, reads the program into memory from <LoadAddress> and runs it.
;;
;; Two bytes are read each time around <LoadDisk::WaitForData>, the second without looking whether it has come: the
;; controller holds each byte for 32 us, until the next, and the second IN comes 66 to 90 cycles of 0.5 us after the
;; first byte did. Burcon's CP/M has a NOP before that IN, which this PROM lacks, so it leaves little margin for a drive
;; that turns slowly.
LoadDisk = $2C00

;; Where the loader runs, copied from the PROM.
;; Also: RUNLOC (DBL41)
RunAddress = $2C00

.scope LoadDisk

;; Selects drive 0 until it is ready.
;; Also: WAITEN (DBL41)
WaitForDrive = $2C1C

;; Steps out a track, once the head may move.
;; Also: SEEK00 (DBL41)
SeekTrackZero = $2C2D

;; Goes on stepping out until the head is on track 0.
;; Also: CHK00 (DBL41)
CheckTrackZero = $2C38

;; Reads a track, from sector 0. DE is where its data goes.
;; Also: NXTRAC (DBL41)
NextTrack = $2C42

;; Reads sector B, with all its tries left.
;; Also: NXTSEC (DBL41)
NextSector = $2C44

;; Reads sector B into <Buffer>, with A tries left, for DE.
;; Also: RDSECT (DBL41)
ReadSector = $2C46

;; Waits for sector B to start.
;; Also: WSECT (DBL41)
WaitForSector = $2C50

;; Reads two bytes, once the first has come.
;; Also: DWAIT (DBL41)
WaitForData = $2C5C

;; Goes on with the sector in <Buffer>.
;; Also: SECDON (DBL41)
SectorRead = $2C72

;; Moves the next byte to its place, checks that memory kept it, and adds it to the checksum.
;; Also: MOVLUP (DBL41)
MoveByte = $2C79

;; Goes to <BadSector> if either was wrong, with where in <Buffer> in HL.
;; Also: RDDONE (DBL41)
Checked = $2C90

;; Steps in a track, once the head may move.
;; Also: WAITHD (DBL41)
WaitToStep = $2CAD

;; Deselects the drive and runs the program.
;; Also: DONE (DBL41)
Done = $2CBB

;; Reads the sector again, until its tries run out.
;; Also: BADSEC (DBL41)
BadSector = $2CC2

.endscope


;; Gives up on a sector: goes on as <MemoryError> does, with 'C' for the code.
;; In: HL = where in <Buffer> the sector was wrong, its stop byte or its checksum
;; Also: SECERR (DBL41)
SectorError = $2CC8

;; Gives up on memory that did not keep a byte, with 'M' for the code: stores the code at <LoadAddress> and the address
;; after it, lights the INTE lamp, deselects the drive and sends the code to every terminal board, forever.
;; <SectorError> enters it after its first instruction, with its own code in A.
;; In: HL = the address
;; Also: MEMERR (DBL41)
MemoryError = $2CCB

.scope MemoryError

;; Sends the code in A.
;; Also: ERHANG (DBL41)
SendForever = $2CDA

.endscope


;; Compares DE with HL.
;; In: DE, HL = the values
;; Out: carry = set if HL is greater, zero = set if they are equal
;; Keeps: B, C, D, E, H, L
;; Also: CMP16 (DBL41)
Compare = $2CE5

;; The `Sector` being read, in RAM after the loader. The PROM holds only its first two bytes, which fill the PROM.
;; Also: BUFFER (DBL41)
Buffer = $2CEB

;; The stack's room, after the buffer.
;; Also: STSP (DBL41)
StackSpace = $2D71

;; The stack's top.
;; Also: STACK (DBL41)
StackTop = $2D79

;; Copies the loader into RAM at <RunAddress> and runs it there.
CopyLoader = $FF00

.scope CopyLoader

;; Copies the next byte.
;; Also: MLUP (DBL41)
NextByte = $FF08

.endscope


;; The loader as the PROM holds it: <LoadDisk> and all that follows, assembled for <RunAddress>.
;; Also: RCODE (DBL41)
LoaderImage = $FF13

