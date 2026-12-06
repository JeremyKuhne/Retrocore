; retrocore: style=strict
; COMMODORE 2040 AND 4040 CONTROLLER: THE LOCATIONS AND THE CONSTANTS
;
; What the controller's 6504 sees: the 6530's 64 bytes of RAM at $0000 (its variables and its stack), the 6522 VIA at
; $0040 and the 6530's I/O at $0080, each repeated through $03FF, and the 4 KB it shares with the DOS processor at
; $0400-$13FF, where the job queue, the headers and the buffers are. Controller4040.asm and Dos4040.asm both include
; this file: the controller's ROM uses the names, and the DOS's format routine, which runs on the controller, does too.

;; The controller: the 6504 that runs the two mechanisms for the DOS, through the job queue they share.
;;
;; The 4040 has two processors. The DOS processor talks to the IEEE-488 bus and keeps the files; the controller, a
;; 6504 (a 6502 with 13 address lines and no NMI input), steps the heads, runs the motors, and reads and writes the
;; sectors. They share four 1 KB buffers, which the DOS sees at $1000, $2000, $3000 and $4000 and the controller at
;; $0400-$13FF. The DOS asks for work by putting a job's code in <JobQueue> and its track and sector in <JobHeaders>;
;; the controller does the job with the buffer of the same number and replaces the code with a result, 1 for success.
;; The 6530's timer interrupts about every 15.4 ms, and each interrupt runs the motors' timers and steps the heads; the
;; rest of the time the controller scans the queue. docs/Pet.md describes the drive.
.scope Controller

; The 6530's RAM, $00-$3F: the controller's variables, and its stack at the top.

;; The interrupts counted so far, one each tick of about 15.4 ms; the drives' timers are values of it.
Ticks = $00

;; Each drive's timer, a byte per drive: the value of <Ticks> at which its spin-up ends or, while it is ready, its
;; motor stops. While it is ready, a job waiting for the drive and each step of its head move the timer to <Ticks>
;; itself, which comes round again only after 256 ticks.
DriveTimers = $01

;; Each drive's state, a byte per drive: <STATE_NOT_READY>, <STATE_STEPPING> and the track the head is on
;; (<STATE_TRACK>, 0 when unknown).
DriveStates = $03

;; Each drive's half-track steps still to take, a byte per drive, signed: positive steps inward (up the tracks),
;; negative outward. The interrupt takes one step a tick and counts it toward 0.
StepsToGo = $05

;; The interrupt's copy of <ViaPortB> without the stepping drive's stepper bits.
KeptPortBits = $07

;; A block's checksum as it is read or written, the exclusive OR of its bytes. The job scan uses the byte for the
;; nearest track distance, and the start of a job on its track for the zone bits.
Checksum = $08

;; The signed track difference (the head's track less the job's) of the nearest job found so far.
NearestDifference = $09

;; The signed track difference of the job being looked at, the head's track less the job's.
TrackDifference = $0A

;; The sector distance of the job being looked at, from <LeadSector> forward.
SectorDistance = $0B

;; The sector distance of the nearest job found so far, $7F before any.
NearestSectorDistance = $0C

;; The last header read from the disk, laid out as a <Header>: the disk gives its bytes last first, and the controller
;; stores them from the end. After a job that succeeds, the controller puts the job's sector in its sector byte, as
;; the last one passed.
DiskHeader = $0D

;; The drive of the job being served, 0 or 1.
JobDrive = $12

;; The track the drive's head was on when the job scan found the job, the track whose jobs are served in turn.
HeadTrack = $13

;; The sector that will be under the head when the next job can start: two after the last one passed, or 0 past the
;; track's last.
LeadSector = $14

;; The sectors on the job's track, from its zone in <SectorsPerTrack>.
SectorCount = $15

;; The job's buffer: the low byte is always 0, the high byte the buffer's page.
BufferPointer = $16

;; The job's header in <JobHeaders>: the high byte is always $04.
HeaderPointer = $18

;; The track the format routine is on, from 1 to 35; $FF when no format is under way, so the next one starts with a
;; bump.
FormatTrack = $1A

;; The format routine's failed tries on the track, up to 10.
FormatTries = $1D

;; The job's type, its code's bits 4-6 (<JOB_TYPE>): one of the TYPE_ constants.
JobType = $1E

;; The job queue entry being looked at or served, 0 to <LAST_JOB>.
JobSlot = $1F

;; The stack's top: the 6504's stack page, $0100, is the 6530's RAM again, so the stack runs down from $3F towards the
;; variables.
STACK_TOP = $3F

; The 6522 VIA at $0040: the steppers and motors on port B, the byte read on port A, the read/write logic's READY on
; CA1 and ERROR on CB1, and MODE SEL and R/W SEL on CA2 and CB2.

;; The VIA's port B: drive 1's stepper phases in bits 0-1 (<DRIVE1_STEPPER>), drive 0's in bits 2-3
;; (<DRIVE0_STEPPER>), drive 1's motor in bit 4 and drive 0's in bit 5 (each runs while its bit is low), and bit 7
;; (<HEADER_FOUND_PULSE>). Reading it clears ERROR's interrupt flag.
ViaPortB = $40

;; The VIA's port A, latched as READY falls: the byte the read/write logic decoded through the GCR PROM. Reading it
;; clears READY's interrupt flag, so the next wait waits for the next byte.
ViaPortA = $41

;; The VIA's port B direction register: all outputs.
ViaDirectionB = $42

;; The VIA's timer 1, low byte: written once, 0, as the latch for the sync timeout.
ViaTimer1 = $44

;; The VIA's timer 1, high byte: writing it starts the count down from it and the latch, and its bit 7 going clear is
;; the sync timeout (<SYNC_TIMEOUT>).
ViaTimer1High = $45

;; The VIA's auxiliary control register: <ACR_LATCH_A>.
ViaAuxiliaryControl = $4B

;; The VIA's peripheral control register: how CA2 and CB2 drive MODE SEL and R/W SEL, which is how the controller
;; reads, writes and writes syncs (the PCR_ constants).
ViaPeripheralControl = $4C

;; The VIA's interrupt flags. The controller polls bit 7 (<VIA_ANY_FLAG>) with `BIT` and `BPL` to wait for a byte,
;; and reads <VIA_ERROR> for a bad GCR code. The VIA's IRQ line drives nothing.
ViaInterruptFlags = $4D

;; The VIA's interrupt enable register: which flags count in <VIA_ANY_FLAG>.
ViaInterruptEnable = $4E

; The 6530's I/O at $0080: the byte to write on port A; the drive select, speed zone, write protect and sync on port B;
; and the timer that ticks.

;; The 6530's port A: the byte to write, which the GCR PROM encodes as it goes to the head.
MiotPortA = $80

;; The 6530's port A direction register: all outputs.
MiotDirectionA = $81

;; The 6530's port B: the drive the read/write logic serves (<MIOT_DRIVE>), the speed zone (<MIOT_ZONE>) out; write
;; protect (<MIOT_WRITE_PROTECT>) and sync (<MIOT_NO_SYNC>) in. Bit 7 is the timer's interrupt, the 6504's IRQ.
MiotPortB = $82

;; The 6530's port B direction register: <MIOT_DRIVE> and <MIOT_ZONE> out.
MiotDirectionB = $83

;; The 6530's timer, written to count down in units of 1024 cycles with its interrupt on: each tick writes
;; <ControllerId>'s <IDENTIFICATION>, 15, which also clears the interrupt.
MiotTimer1024 = $8F

; The RAM the controller shares with the DOS processor, $0400-$13FF: the DOS sees it at $1000 and up.

;; The controller's identification for the DOS (which reads it at $1000 as `ControllerId`): <IDENTIFICATION> for
;; the 2040 and 4040, or $3F while the controller starts. Every tick also reloads the 6530's timer from it, and the
;; halt loop at <HaltEntry> waits for the DOS to clear it.
ControllerId = $0400

;; The ticks a motor takes to spin up, which the controller sets to 50 (about 0.77 s); this DOS never changes it.
SpinUpTicks = $0401

;; The ticks a motor runs on after a job before it stops, which the controller sets to 255 (about 3.9 s).
RunOnTicks = $0402

;; The job queue, a byte for each of the 15 jobs (the DOS's `JobQueue` at $1003). The DOS writes a code with bit 7 set
;; (<JOB_PENDING>), the job's type in bits 4-6 (<JOB_TYPE>) and its drive in bit 0 (<JOB_DRIVE>); the controller
;; replaces it with a result (the RESULT_ constants), bit 7 clear. Job n uses the header at <JobHeaders> + 8 x n and
;; the buffer at <Buffers> + $100 x n.
JobQueue = $0403

;; The jobs' headers, a <Header> of 8 bytes for each job (the DOS's `JobHeaders` at $1021): the disk ID, the track
;; and the sector the DOS wants. The controller computes the checksum, and a seek fills the header from the disk.
JobHeaders = $0421

;; The sectors on a track in each speed zone, 4 bytes from zone 0 (tracks 31-35) to zone 3 (tracks 1-17), which
;; the DOS copies from its table for the controller it finds (the DOS's `SectorsPerTrack` at $1099): 17, 18, 19 and
;; 21 for the 2040 and 4040. <HeaderGap>, <TailGapMinimum> and the DOS's format letter follow.
SectorsPerTrack = $0499

;; The bytes of gap between a header and its data block, 9 for the 2040 and 4040: a write skips all but the last
;; before its sync, and the format writes them as $00 bytes.
HeaderGap = $049D

;; The smallest gap count the format accepts after each sector's data block, 2 for the 2040 and 4040: it writes one
;; byte more than the count, so at least 3 gap bytes.
TailGapMinimum = $049E

;; The job slot the controller last chose on a track, which nothing reads.
ChosenJob = $04A0

;; The jobs' buffers, a page each for jobs 0 to 14 (the DOS's `Buffers` at $1100): job n's at $0500 + $100 x n.
Buffers = $0500

; Addresses in the controller's ROM that code outside it uses: the format routine and the DOS's stop routine.

;; The word at $FC00 that holds the job scan's address, through which code in a buffer goes back to the scan.
ScanJobsVector = $FC00

;; The word at $FC02 that holds the address of the routine that ends a job with the result in A.
FinishJobVector = $FC02

;; The ROM's halt loop, which waits until <ControllerId> is 0 and then starts the controller from its reset.
HaltEntry = $FC04

;; A job's header, as the DOS sets it in <JobHeaders> and as <DiskHeader> holds one read from the disk. On the disk
;; a header is its block ID, $08, then these first five bytes in the opposite order: the checksum first, the disk ID
;; last.
.struct Header
    ;; The disk ID, the two characters the DOS gave the disk when it formatted it.
    ID .res 2
    TRACK .byte ;; The track, 1 to 35.
    SECTOR .byte ;; The sector, from 0.
    ;; The checksum: the exclusive OR of the <ID>, the track and the sector.
    CHECKSUM .byte
    UNUSED .res 3 ;; Unused: they make each header 8 bytes.
.endstruct

; The job queue's codes.

;; A job queue byte's bit 7: set while the job waits for the controller, clear once it holds a result.
JOB_PENDING = $80

;; A job queue byte's bits 4-6: the job's type, one of the TYPE_ constants.
JOB_TYPE = $70

;; A job queue byte's bit 0: the drive.
JOB_DRIVE = $01

;; The last job slot: the queue has 15.
LAST_JOB = 14

;; The job type that reads a sector into the job's buffer (the DOS's `JOB_READ`, $80).
TYPE_READ = $00

;; The job type that writes the buffer to a sector and then verifies it (the DOS's `JOB_WRITE`, $90).
TYPE_WRITE = $10

;; The job type that compares a sector with the buffer (the DOS's `JOB_VERIFY`, $A0); a write becomes one.
TYPE_VERIFY = $20

;; The job type that reads the first header on the job's track into its header (the DOS's `JOB_SEEK`, $B0).
TYPE_SEEK = $30

;; The job type that steps the head out against the stop, to find track 1 (the DOS's `JOB_BUMP`, $C0).
TYPE_BUMP = $40

;; The job type that runs the job's buffer at once, on no drive (the DOS's `JOB_JUMP`, $D0): only $D0 itself is one.
TYPE_JUMP = $50

;; The job type that seeks the job's track and then runs its buffer (the DOS's `JOB_EXECUTE`, $E0), as the format
;; does.
TYPE_EXECUTE = $60

; The results a job ends with. The DOS turns 2 to 11 into messages 20 to 29, and a result whose low nibble is 0 into
; 24; a format that fails it reports as 21.

;; The job succeeded.
RESULT_OK = 1

;; No header with the job's track and sector, or no header at all, came in the syncs searched (message 20).
RESULT_NO_HEADER = 2

;; No sync came within about 20 ms (message 21).
RESULT_NO_SYNC = 3

;; The block after the sector's header was not a data block (message 22).
RESULT_NO_DATA_BLOCK = 4

;; The data block's checksum did not match its bytes (message 23).
RESULT_CHECKSUM = 5

;; A verify found a byte that differs from the buffer (message 25).
RESULT_VERIFY = 7

;; The disk is write protected (message 26): the value of <MIOT_WRITE_PROTECT>, which the write ends with.
RESULT_WRITE_PROTECTED = 8

;; A header's checksum did not match its bytes (message 27).
RESULT_HEADER_CHECKSUM = 9

;; The header read has another disk ID than the job's (message 29).
RESULT_ID_MISMATCH = $0B

;; The format routine failed ten times on a track; the DOS reports message 21.
RESULT_FORMAT = $0C

;; A byte read was no GCR code (message 24): the value of <VIA_ERROR>, which the check ends with.
RESULT_DECODING = $10

; The drive states in DriveStates.

;; <DriveStates>' bit 7: the drive is not ready, with its motor off or spinning up, and jobs on it wait.
STATE_NOT_READY = $80

;; <DriveStates>' bit 6: the head is stepping, and jobs on the drive wait.
STATE_STEPPING = $40

;; <DriveStates>' bits 0-5: the head's track, 0 when unknown.
STATE_TRACK = $3F

;; The state a bump starts: not ready, stepping, and track 1, where the head will be.
STATE_BUMPING = STATE_NOT_READY | STATE_STEPPING | 1

; The head's steps.

;; The half-track steps a bump takes outward, 116, as <StepsToGo> counts them: more than the 68 half-steps from track 35
;; to track 1, so the head ends against the stop at track 1, whichever track it was on.
BUMP_STEPS = 256 - 116

;; A drive's stepper phase bits set to 3, through the ROM's mask for the drive: the phase that holds the head on
;; track 1.
TRACK1_PHASE = DRIVE0_STEPPER | DRIVE1_STEPPER

;; A track distance farther than any, which the job scan starts from.
FAR_TRACK = $40

;; A sector distance farther than any, which the choice of the next sector starts from.
FAR_SECTOR = $7F

;; The sectors that pass under the head between finding a job's place and being ready for the next: the next job is
;; chosen from the second sector on.
SECTOR_LEAD = 2

; The bits in ViaPortB.

;; <ViaPortB>'s drive 0 stepper phases, bits 2-3.
DRIVE0_STEPPER = $0C

;; <ViaPortB>'s drive 1 stepper phases, bits 0-1.
DRIVE1_STEPPER = $03

;; <ViaPortB>'s drive 0 motor, bit 5: the motor runs while it is low.
DRIVE0_MOTOR = $20

;; <ViaPortB>'s drive 1 motor, bit 4: the motor runs while it is low.
DRIVE1_MOTOR = $10

;; <ViaPortB>'s bit 7, which the controller sets and clears as it finds a header. Retrocore's model of the board does
;; not connect it.
HEADER_FOUND_PULSE = $80

; The bits in MiotPortB.

;; <MiotPortB>'s bit 0: which drive's head the read/write logic uses.
MIOT_DRIVE = $01

;; <MiotPortB>'s bits 1-2: the speed zone, 3 for the fastest bits (tracks 1-17) to 0 for the slowest (31-35).
MIOT_ZONE = $06

;; <MiotPortB>'s bit 3: high when the drive's disk is write protected, or it has none.
MIOT_WRITE_PROTECT = $08

;; <MiotPortB>'s bit 6, SYNC: low while the read/write logic holds a sync's ten 1 bits, so `BIT` sets overflow while
;; there is none.
MIOT_NO_SYNC = $40

; The VIA's controls.

;; <ViaInterruptFlags>' bit 7: some flag that <ViaInterruptEnable> lets through is set, so a byte is ready, or
;; (where enabled) ERROR came.
VIA_ANY_FLAG = $80

;; <ViaInterruptEnable>'s bit 7: set to enable the bits written, clear to disable them.
VIA_ENABLE = $80

;; The VIA's CA1 bit: READY fell, a byte is ready.
VIA_READY = $02

;; The VIA's CB1 bit: ERROR rose, the bits read were no GCR code.
VIA_ERROR = $10

;; <ViaAuxiliaryControl>'s bit 0: port A latches the byte as READY falls.
ACR_LATCH_A = $01

;; <ViaPeripheralControl> to read: CB2 high (R/W SEL reading), CA2 low (MODE SEL normal), READY's falling edge and
;; ERROR's rising edge.
PCR_READ = $FC

;; <ViaPeripheralControl> to write bytes: CB2 low (R/W SEL writing), CA2 low (MODE SEL normal, so the PROM encodes the
;; byte).
PCR_WRITE = $DC

;; <ViaPeripheralControl> to write a sync: CB2 low, CA2 high (MODE SEL sync, so the PROM gives $FF whatever the byte;
;; the byte's bits 6 and 2 bypass the PROM, so every sync writes $FF to get ten 1 bits).
PCR_WRITE_SYNC = $DE

;; The VIA's timer 1 high byte that times the wait for a sync: its bit 7 clears $5000 cycles (about 20 ms) after
;; it starts at $D000.
SYNC_TIMEOUT = $D0

; The blocks on the disk.

;; The block ID that starts a header, after its sync.
HEADER_BLOCK = $08

;; The block ID that starts a data block, after its sync.
DATA_BLOCK = $07

;; The tries the search for a job's header takes, one for each sync: two to three turns of the disk, which has two
;; syncs a sector.
HEADER_TRIES = 90

;; The syncs the search for any header takes: three sectors' worth.
ANY_HEADER_TRIES = 6

;; What the controller puts in <ControllerId>: $0F, which says to the DOS it is a 2040 or 4040 controller and is the
;; 6530 timer's count, so a tick is 15 x 1024 cycles (about 15.4 ms with the interrupt's own time).
IDENTIFICATION = $0F

;; What a motor takes to spin up, in ticks, which goes in <SpinUpTicks>.
SPIN_UP_TICKS = 50

.endscope
