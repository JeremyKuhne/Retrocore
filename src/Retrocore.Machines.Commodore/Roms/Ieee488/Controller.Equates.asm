; retrocore: style=strict
; COMMODORE 2040 AND 4040 CONTROLLER: THE LOCATIONS AND THE CONSTANTS
;
; What the controller's 6504 sees: the 6530's 64 bytes of RAM at $0000 (its variables and its stack), the 6522 VIA at
; $0040 and the 6530's I/O at $0080, each repeated through $03FF, and the 4 KB it shares with the DOS processor at
; $0400-$13FF, where the job queue, the headers and the buffers are. Controller.asm and the DOSes' roots both include
; this file: the controller's ROM uses the names, and the DOS's format routine, which runs on the controller, does too.
; The 2040's controller (901466-01) and the 4040's (901466-04) drive the same board; where their variables, the RAM
; they share with the DOS or the addresses the DOS calls differ, MODEL picks.

.ifndef MODEL
;; The drive whose controller the build is for: 2040 for 901466-01, which DOS 1.2 drives, or 4040 for 901466-04, which
;; DOS 2.0 drives. The `.if MODEL` blocks are the differences (Controller.asm's comment lists them). A source that
;; includes this file without setting it first gets the 4040's.
MODEL = 4040
.endif

;; The controller: the 6504 that runs the two mechanisms for the DOS, through the job queue they share.
;;
;; The 2040 and the 4040 have two processors. The DOS processor talks to the IEEE-488 bus and keeps the files; the
;; controller, a 6504 (a 6502 with 13 address lines and no NMI input), steps the heads, runs the motors, and reads and
;; writes the sectors. They share four 1 KB buffers, which the DOS sees at $1000, $2000, $3000 and $4000 and the
;; controller at $0400-$13FF. The DOS asks for work by putting a job's code in <Controller::JobQueue> and its track and
;; sector in <Controller::JobHeaders> (and, for the 2040, its track in `JobTracks` too); the controller does the job
;; with the buffer of the same number and replaces the code with a result, 1 for success. The 6530's timer interrupts
;; about every 15.4 ms, and each interrupt runs the motors' timers and steps the heads; the rest of the time the
;; controller scans the queue. docs/Pet.md describes the drive.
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

;; The sector that will be under the head when the next job can start: <SECTOR_LEAD> after the last one passed, or 0
;; past the track's last (on the 2040, only at exactly the sector count).
LeadSector = $14

;; The sectors on the job's track, from its zone in the ROM's or the DOS's table (`SectorsPerTrack`).
SectorCount = $15

;; The job's buffer: the low byte is always 0, the high byte the buffer's page.
BufferPointer = $16

;; The job's header in <JobHeaders>: the high byte is always $04.
HeaderPointer = $18

.if MODEL = 2040
;; The job queue entry being looked at or served, 0 to <LAST_JOB>; while the next sector is chosen, the nearest job
;; found, $FF before any.
JobSlot = $1A

;; The track the format routine (DOS 1.2's) is on, from 1 to 35; $FF once a format has ended or failed, so the next one
;; starts with a bump, except after a write-protected disk's failure, which leaves the track (Dos2040.Format.asm).
FormatTrack = $1B

;; Bit 7 set while the format routine reads a track's headers back: a job's end then counts a failure in
;; <FormatTries> and has the routine write the track again, at <FormatRetry>, instead of ending the job.
FormatVerifying = $1E

;; The format routine's failed reads of a track's headers, over the whole format: a job's end counts them while
;; <FormatVerifying> is set, and DOS 1.2's format gives up at 48.
FormatTries = $1F
.else
;; The track the format routine (DOS 2.0's) is on, from 1 to 35; $FF when no format is under way, so the next one
;; starts with a bump.
FormatTrack = $1A

;; The format routine's failed tries on the track, up to 10.
FormatTries = $1D

;; The job's type, its code's bits 4-6 (<JOB_TYPE>): one of the TYPE_ constants.
JobType = $1E

;; The job queue entry being looked at or served, 0 to <LAST_JOB>.
JobSlot = $1F
.endif

;; The stack's top: the 6504's stack page, $0100, is the 6530's RAM again, so the stack runs down from $3F towards the
;; variables.
STACK_TOP = $3F

; The 6522 VIA at $0040: the steppers and motors on port B, the byte read on port A, the read/write logic's READY on
; CA1 and ERROR on CB1, and MODE SEL and R/W SEL on CA2 and CB2.

;; The VIA's port B: drive 1's stepper phases in bits 0-1 (<DRIVE1_STEPPER>), drive 0's in bits 2-3
;; (<DRIVE0_STEPPER>), drive 1's motor in bit 4 and drive 0's in bit 5 (each runs while its bit is low), and bits 6-7,
;; which the 2040's ROM switches with the motors (`DRIVE1_MOTOR_COPY`, `DRIVE0_MOTOR_COPY`) and the 4040's pulses as it
;; finds a header (`HEADER_FOUND_PULSE`, bit 7). Reading it clears ERROR's interrupt flag.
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

;; The 6530's port A direction register: the 4040's reset makes port A all outputs for good; the 2040's leaves it
;; inputs, and its ROM makes it outputs as a write starts and inputs again as the write ends.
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

;; The controller's identification: <IDENTIFICATION> once it has started, which DOS 2.0 reads at $1000 (its
;; `ControllerId`) to choose its tables; DOS 1.2 never reads it. The 4040's controller puts $3F here while it starts,
;; which DOS 2.0 takes for no controller, and its halt loop at $FC04 waits for the DOS to clear it. Every tick reloads
;; the 6530's timer from it.
ControllerId = $0400

;; The ticks a motor takes to spin up, which the controller sets to 50 (about 0.77 s); neither DOS changes it.
SpinUpTicks = $0401

;; The ticks a motor runs on after a job before it stops, which the controller sets to 255 (about 3.9 s).
RunOnTicks = $0402

;; The job queue, a byte for each of the 15 jobs (the DOS's job queue at $1003). The DOS writes a code with bit 7 set
;; (<JOB_PENDING>), the job's type in bits 4-6 (<JOB_TYPE>) and its drive in bit 0 (<JOB_DRIVE>); the controller
;; replaces it with a result (the RESULT_ constants), bit 7 clear. Job n uses the header at <JobHeaders> + 8 x n and
;; the buffer at <Buffers> + $100 x n.
JobQueue = $0403

.if MODEL = 2040
;; The track each job's head goes to, a byte for each of the 15 jobs (DOS 1.2's at $1012): the job scan steps the head
;; toward it, and the choice of the next sector takes the jobs whose track, in its <TRACK_BITS>, the head is on. The
;; header that a read, write or verify then finds is the one in <JobHeaders>.
JobTracks = $0412
.endif

;; The jobs' headers, a <Header> of 8 bytes for each job (the DOS's at $1021): the disk ID, the track and the sector
;; the DOS wants. The controller computes the checksum, and a seek fills the header from the disk.
JobHeaders = $0421

.if MODEL = 4040
;; The sectors on a track in each speed zone, 4 bytes from zone 0 (tracks 31-35) to zone 3 (tracks 1-17), which
;; DOS 2.0 copies from its table for the controller it finds (its `SectorsPerTrack` at $1099): 17, 18, 19 and 21 for
;; the 4040's (DOS 2.0 calls its format 2040/4040). <HeaderGap>, <TailGapMinimum> and the DOS's format letter follow.
;; The 2040's controller has its own table, 17, 18, 20 and 21, in its ROM.
SectorsPerTrack = $0499

;; The bytes of gap between a header and its data block, 9 for DOS 2.0's format: a write skips all but the last
;; before its sync, and the format writes them as $00 bytes.
HeaderGap = $049D

;; The smallest gap count the format accepts after each sector's data block, 2 for DOS 2.0's format: it writes one
;; byte more than the count, so at least 3 gap bytes.
TailGapMinimum = $049E

;; The job slot the controller last chose on a track, which nothing reads.
ChosenJob = $04A0
.endif

;; The jobs' buffers, a page each for jobs 0 to 14 (the DOS's at $1100): job n's at $0500 + $100 x n.
Buffers = $0500

.if MODEL = 2040
; Addresses that code outside the ROM uses: the format routine (DOS 1.2's, in buffers 0 and 1) calls into the ROM, and
; the ROM goes back into it. The 2040's ROM has no vectors for this, so each is asserted where it is defined:
; Controller.asm, or for <FormatRetry> Dos2040.Format.asm.

;; Where the format routine writes the track again after a failed read of its headers: <FormatVerifying> set, a job's
;; end comes here, with the stack reset and X the drive. DOS 1.2 runs the format as job 0, so it is in buffer 0.
FormatRetry = $0543

;; The job scan's address, which the format routine goes back to after setting the next track.
ScanJobsEntry = $FC47

;; The address that ends the job with <RESULT_OK>.
SucceedJobEntry = $FEC1

;; The address that ends the job with the result in A, a jump to <FinishJobEntry>.
EndJobEntry = $FEC3

;; The address that finds the job's header on the disk, which the format routine calls to read a track's headers back.
FindHeaderEntry = $FECE

;; The address of the routine that ends a job with the result in A.
FinishJobEntry = $FEF9

;; The address that waits for a sync or for X bytes, which the format routine uses to measure the gap at the end of
;; the track.
WaitForSyncOrBytesEntry = $FF2D

;; The address that ends a write and goes back to reading.
EndWriteEntry = $FF59

;; The address that gives the read/write logic the next byte to write, in X.
WriteByteEntry = $FF7C

;; The ROM's table of each drive's stepper phase bits in <ViaPortB>, which the format routine reads to bump the head.
RomStepperMasks = $FFEF
.else
; Addresses in the controller's ROM that code outside it uses: the format routine and the DOS's stop routine.

;; The word at $FC00 that holds the job scan's address, through which code in a buffer goes back to the scan.
ScanJobsVector = $FC00

;; The word at $FC02 that holds the address of the routine that ends a job with the result in A.
FinishJobVector = $FC02

;; The ROM's halt loop, which waits until <ControllerId> is 0 and then starts the controller from its reset.
HaltEntry = $FC04
.endif

;; A job's header, as the DOS sets it in <JobHeaders> and as <DiskHeader> holds one read from the disk. On the disk
;; a header is its block ID, $08, then these first five bytes in the opposite order: the checksum first, the disk ID
;; last.
.struct Header
    ;; The disk ID, the two characters the DOS gave the disk when it formatted it.
    ID .res 2
    ;; The track, 1 to 35. The 2040's controller takes only the track's low six bits as the track, and compares bits
    ;; 6-7 with the job's, as it does the <ID>.
    TRACK .byte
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

;; The job type that reads a sector into the job's buffer (the DOS's job code $80).
TYPE_READ = $00

;; The job type that writes the buffer to a sector and then verifies it (the DOS's job code $90).
TYPE_WRITE = $10

;; The job type that compares a sector with the buffer (the DOS's job code $A0); a write becomes one.
TYPE_VERIFY = $20

;; The job type that reads the first header on the job's track into its header (the DOS's job code $B0).
TYPE_SEEK = $30

;; The job type that steps the head out against the stop, to find track 1 (the DOS's job code $C0).
TYPE_BUMP = $40

;; The job type that runs the job's buffer at once, on no drive (DOS 2.0's job code $D0): only $D0 itself is one. The
;; 2040's controller has no such job: it would serve one as a verify.
TYPE_JUMP = $50

;; The job type that seeks the job's track and then runs its buffer (the DOS's job code $E0), as the format does.
TYPE_EXECUTE = $60

; The results a job ends with. DOS 2.0 turns 2 to 11 into messages 20 to 29, and a result whose low nibble is 0 into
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

;; The disk is write protected (message 26): the value of <MIOT_WRITE_PROTECT>.
RESULT_WRITE_PROTECTED = 8

;; A header's checksum did not match its bytes (message 27).
RESULT_HEADER_CHECKSUM = 9

;; The header read has another disk ID than the job's (message 29).
RESULT_ID_MISMATCH = $0B

;; The format routine failed: DOS 2.0's after ten tries on a track, DOS 1.2's after 48 failed reads of the headers or
;; with a gap it can't fit at the end of a track.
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

.if MODEL = 2040
;; The sectors that pass under the head between finding a job's place and being ready for the next: the 2040's
;; controller chooses the next job from the sector after the last one passed.
SECTOR_LEAD = 1

; The 2040's track bytes, in <JobTracks> and <Header::TRACK>.

;; A track byte's bits 0-5: the track.
TRACK_BITS = $3F

;; A header's track byte's bits 6-7, which the 2040's controller compares with the job's as part of the disk ID.
TRACK_ID_BITS = $C0
.else
;; The sectors that pass under the head between finding a job's place and being ready for the next: the 4040's
;; controller chooses the next job from the second sector on.
SECTOR_LEAD = 2
.endif

; The bits in ViaPortB.

;; <ViaPortB>'s drive 0 stepper phases, bits 2-3.
DRIVE0_STEPPER = $0C

;; <ViaPortB>'s drive 1 stepper phases, bits 0-1.
DRIVE1_STEPPER = $03

;; <ViaPortB>'s drive 0 motor, bit 5: the motor runs while it is low.
DRIVE0_MOTOR = $20

;; <ViaPortB>'s drive 1 motor, bit 4: the motor runs while it is low.
DRIVE1_MOTOR = $10

.if MODEL = 2040
;; <ViaPortB>'s bit 7, which the 2040's controller switches with drive 0's motor: low while it runs. Retrocore's model
;; of the board does not connect it.
DRIVE0_MOTOR_COPY = $80

;; <ViaPortB>'s bit 6, which the 2040's controller switches with drive 1's motor: low while it runs. Retrocore's model
;; of the board does not connect it.
DRIVE1_MOTOR_COPY = $40
.else
;; <ViaPortB>'s bit 7, which the 4040's controller sets and clears as it finds a header. Retrocore's model of the board
;; does not connect it.
HEADER_FOUND_PULSE = $80
.endif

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

.if MODEL = 2040
;; The VIA's CB2 bit, which the 2040's controller enables as a write ends. CB2 is an output (R/W SEL), which sets no
;; flag, so enabling it changes nothing.
VIA_CB2 = $08
.endif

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
;; syncs a sector (a sector the 2040's format made and nothing has written since has only its header's).
HEADER_TRIES = 90

;; The syncs the search for any header takes: three sectors' worth.
ANY_HEADER_TRIES = 6

;; What the controller puts in <ControllerId>: $0F, which tells DOS 2.0 it is a 2040 or 4040 controller, and is the
;; 6530 timer's count, so a tick is 15 x 1024 cycles (about 15.4 ms with the interrupt's own time).
IDENTIFICATION = $0F

;; What a motor takes to spin up, in ticks, which goes in <SpinUpTicks>.
SPIN_UP_TICKS = 50

.endscope
