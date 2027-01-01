; rom: $FC00-$FFFF sha256=9403129c2f33652b9e444e15d95f20efa762eb9871c93f208d584c7484eaaccf
; data: $FC00-$FC03
; data: $FCEF-$FCF3
; data: $FFE8-$FFFF
;; The names of the 4040's disk controller, $FC00-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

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

;; <ViaAuxiliaryControl>'s bit 0: port A latches the byte as READY falls.
ACR_LATCH_A = 1

;; A job queue byte's bit 0: the drive.
JOB_DRIVE = 1

;; <MiotPortB>'s bit 0: which drive's head the read/write logic uses.
MIOT_DRIVE = 1

;; The job succeeded.
RESULT_OK = 1

;; The sectors that pass under the head between finding a job's place and being ready for the next: the 4040's
;; controller chooses the next job from the second sector on.
SECTOR_LEAD = 2

;; <ViaPortB>'s drive 1 stepper phases, bits 0-1.
DRIVE1_STEPPER = 3

;; No sync came within about 20 ms (message 21).
RESULT_NO_SYNC = 3

;; The block after the sector's header was not a data block (message 22).
RESULT_NO_DATA_BLOCK = 4

;; <MiotPortB>'s bits 1-2: the speed zone, 3 for the fastest bits (tracks 1-17) to 0 for the slowest (31-35).
MIOT_ZONE = 6

;; <MiotPortB>'s bit 3: high when the drive's disk is write protected, or it has none.
MIOT_WRITE_PROTECT = 8

;; <ViaPortB>'s drive 0 stepper phases, bits 2-3.
DRIVE0_STEPPER = 12

;; The format routine failed: DOS 2.0's after ten tries on a track, DOS 1.2's after 48 failed reads of the headers or
;; with a gap it can't fit at the end of a track.
RESULT_FORMAT = 12

;; The last job slot: the queue has 15.
LAST_JOB = 14

;; What the controller puts in <ControllerId>: $0F, which tells DOS 2.0 it is a 2040 or 4040 controller, and is the
;; 6530 timer's count, so a tick is 15 x 1024 cycles (about 15.4 ms with the interrupt's own time).
IDENTIFICATION = 15

;; A byte read was no GCR code (message 24): the value of <VIA_ERROR>, which the check ends with.
RESULT_DECODING = 16

;; The VIA's CB1 bit: ERROR rose, the bits read were no GCR code.
VIA_ERROR = 16

;; <DriveStates>' bits 0-5: the head's track, 0 when unknown.
STATE_TRACK = 63

;; <MiotPortB>'s bit 6, SYNC: low while the read/write logic holds a sync's ten 1 bits, so `BIT` sets overflow while
;; there is none.
MIOT_NO_SYNC = 64

;; <DriveStates>' bit 6: the head is stepping, and jobs on the drive wait.
STATE_STEPPING = 64

;; A job queue byte's bits 4-6: the job's type, one of the TYPE_ constants.
JOB_TYPE = 112

;; A job queue byte's bit 7: set while the job waits for the controller, clear once it holds a result.
JOB_PENDING = 128

;; <DriveStates>' bit 7: the drive is not ready, with its motor off or spinning up, and jobs on it wait.
STATE_NOT_READY = 128

;; <ViaInterruptFlags>' bit 7: some flag that <ViaInterruptEnable> lets through is set, so a byte is ready, or
;; (where enabled) ERROR came.
VIA_ANY_FLAG = 128

;; The VIA's timer 1 high byte that times the wait for a sync: its bit 7 clears $5000 cycles (about 20 ms) after
;; it starts at $D000.
SYNC_TIMEOUT = 208

.endscope

.scope Controller continued
.scope Header

;; The disk ID, the two characters the DOS gave the disk when it formatted it.
ID = 0

;; The track, 1 to 35. The 2040's controller takes only the track's low six bits as the track, and compares bits
;; 6-7 with the job's, as it does the <ID>.
TRACK = 2

.endscope
.endscope

.scope Controller continued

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

.endscope

.scope Controller continued
.scope ServeDrive

;; The distance to the nearest job's track found so far, then the steps to take there.
NearestDistance = $08

.endscope
.endscope

.scope Controller continued
.scope StartOnTrack

;; The zone, as its bits in <MiotPortB>.
ZoneBits = $08

.endscope
.endscope

.scope Controller continued
.scope TakeNearestSector

;; The waiting job's code.
JobCode = $08

.endscope
.endscope

.scope Controller continued

;; The signed track difference (the head's track less the job's) of the nearest job found so far.
NearestDifference = $09

;; The signed track difference of the job being looked at, the head's track less the job's.
TrackDifference = $0A

;; The sector distance of the job being looked at, from <LeadSector> forward.
SectorDistance = $0B

;; The sector distance of the nearest job found so far, $7F before any.
NearestSectorDistance = $0C

;; The last header read from the disk, laid out as a `Header`: the disk gives its bytes last first, and the controller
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

;; The track the format routine (DOS 2.0's) is on, from 1 to 35; $FF when no format is under way, so the next one
;; starts with a bump.
FormatTrack = $1A

;; The format routine's failed tries on the track, up to 10.
FormatTries = $1D

;; The job's type, its code's bits 4-6 (<JOB_TYPE>): one of the TYPE_ constants.
JobType = $1E

;; The job queue entry being looked at or served, 0 to <LAST_JOB>.
JobSlot = $1F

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

;; The jobs' headers, a `Header` of 8 bytes for each job (the DOS's at $1021): the disk ID, the track and the sector
;; the DOS wants. The controller computes the checksum, and a seek fills the header from the disk.
JobHeaders = $0421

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

;; The jobs' buffers, a page each for jobs 0 to 14 (the DOS's at $1100): job n's at $0500 + $100 x n.
Buffers = $0500

;; Where code a job runs from its buffer goes back to the job scan, with `JMP (ScanJobsVector)`: the format routine
;; does after each track. The 4040's only.
JobScanAddress = $FC00

;; The word at $FC00 that holds the job scan's address, through which code in a buffer goes back to the scan.
ScanJobsVector = $FC00

;; Where code a job runs from its buffer ends the job, with `JMP (FinishJobVector)` and the result in A: the format
;; routine does when it is done or has failed. The 4040's only.
FinishJobAddress = $FC02

;; The word at $FC02 that holds the address of the routine that ends a job with the result in A.
FinishJobVector = $FC02

;; Waits until the DOS clears <ControllerId>, then starts the controller afresh: the DOS's stop routine, run as a jump
;; job, comes here with interrupts off, so the controller leaves the shared RAM alone while the DOS tests it. The
;; 4040's only: DOS 1.2 doesn't test the shared RAM.
;;
;; The test leaves every byte 0, and the controller then falls into <Reset>, which sets everything up again.
Halt = $FC04

;; The ROM's halt loop, which waits until <ControllerId> is 0 and then starts the controller from its reset.
HaltEntry = $FC04

;; Starts the controller at power-on: clears the job queue, sets up the 6530 and the VIA with both motors off and both
;; drives not ready, puts its identification in <ControllerId>, and starts the ticks.
;;
;; The 4040's tests and clears its RAM first, with <ControllerId> holding $3F, which DOS 2.0 takes for no controller,
;; while it does: a RAM byte that does not hold 0 stops the controller in a loop for good, so the DOS never sees
;; <IDENTIFICATION>. It clears the queue with the 15 bytes after it and the first headers, $0403-$0442. The 2040's
;; tests nothing, and clears the queue and the variables from <StepsToGo> to <HeadTrack>. It never returns: it falls
;; into <ScanJobs>.
Reset = $FC09

;; Scans the job queue, from job 14 down, for a job to work on: the controller's main loop, which every job and every
;; failure comes back to.
;;
;; On the 4040, a jump job runs its buffer at once (<RunBuffer>). For any other, the drive's motor is turned on if it
;; is off, with the spin-up time on its timer; while the drive is ready, the job keeps its motor from stopping. If the
;; drive's head is not stepping, <ServeDrive> takes over; otherwise the scan goes on, and starts again from job 14
;; after job 0. Interrupts are on while the scan looks at each job, and off from a drive's motor on.
;; In: JobQueue = the jobs
;; Entry:
;;   Again = starts the scan again, where zero is clear, as <ServeDrive> branches here
ScanJobs = $FC54

.endscope

.scope Controller continued
.scope ScanJobs

Again = $FC90

.endscope
.endscope

.scope Controller continued

;; Serves the drive of the job <ScanJobs> found: starts a job on the head's track, or steps the head toward the nearest
;; job's track; on the 4040, runs a bump first.
;;
;; It looks at the drive's jobs from job 14 down. On the 4040 the first bump goes to <Bump>. The first job on the head's
;; track, or any job while the track is unknown, goes to <StartOnTrack>. With neither, the head is set stepping to the
;; track of the nearest job (the highest-numbered of those as near), two half-track steps a track, <DriveStates> takes
;; that track with <STATE_STEPPING>, and the scan starts again. <NearestDifference> is set only by a job nearer than
;; `FAR_TRACK`, as every job is, the tracks being 1 to 35; without one, the steps would be $80 either way, 128
;; half-steps outward, and the sum for <DriveStates> would overflow, leaving <STATE_STEPPING> clear. The 2040 takes a
;; job's track from `JobTracks`, all eight bits of it, the 4040 from its header.
;; In: X = the drive, JobDrive = the drive
ServeDrive = $FC92

;; Each drive's mask for <ViaPortB> without its stepper bits, for the interrupt; the byte at drive 1's place, $FC, is
;; above every track, and so also ends the zone search in <StartOnTrack>.
StepperKeepMasks = $FCEF

;; The first track of speed zones 2, 1 and 0, which <StartOnTrack> compares a track with from the last: tracks 1-17 are
;; zone 3, 18-24 zone 2, 25-30 zone 1 and 31-35 zone 0.
ZoneStarts = $FCF1

;; Starts a job whose track the head is on, or any job while the track is unknown, once the drive is ready: sets the
;; read/write logic to the drive and the track's speed zone, then runs an execute job's buffer (<RunBuffer>), bumps
;; the head on the 2040 (<Bump>), or finds where the head is (<FindPosition>).
;;
;; The zone comes from the job's track, so with the track unknown it is the job's; <FindPosition> then learns the
;; track from the disk.
;; In: X = the drive, Y = the job on the 2040 (`JobTracks` holds its track) or <Header::TRACK> on the 4040,
;;   HeaderPointer = the job's header and JobType = its type on the 4040, JobSlot = the job
;; Out: SectorCount = the sectors on the track, X = the drive
StartOnTrack = $FCF4

;; Runs the job's buffer, for an execute job or, on the 4040, a jump job: the code there ends the job itself, by
;; clearing its queue byte or through the ROM's routine that ends a job, or goes back to the job scan.
;;
;; Interrupts are on. On the 4040, from <ScanJobs> (a jump job) Y is the job; from <StartOnTrack> (an execute job) X
;; is the drive and Y is <Header::TRACK>, not the job. On the 2040, from <StartOnTrack>, X is the drive and Y the job.
;; In: JobSlot = the job, Y = the job on the 2040
;; Out: BufferPointer = the job's buffer
RunBuffer = $FD20

;; Bumps the drive's head: sets its stepper's phase to the one for track 1 and starts 116 steps outward, which leave
;; the head against the stop at track 1, then ends the job at once with success.
;;
;; The 4040 bumps as soon as <ServeDrive> sees the job; the 2040 only from <StartOnTrack>, once the head is on the
;; job's track in `JobTracks` (or the track is unknown) and the drive is ready.
;;
;; The drive is left not ready with the track 1, so a job <ServeDrive> takes for it next waits for the steps, and for
;; the motor's timer, which <FinishJob> sets to the run-on time: about 3.9 s. But the bump's success goes on through
;; <ContinueTrack>, which doesn't look at the drive's state: a job already queued for the drive on whatever track
;; <HeadTrack> holds is started at once, while the head is still stepping, at the sector after the one in the header
;; <HeaderPointer> holds. On the 4040 the header is the bump's, and <HeadTrack> may be the other drive's (not the bump's
;; track: a bump starts before <ServeDrive> sets it), and the job is started without <StartOnTrack>'s set-up: its ready
;; check, the drive's selection and zone in <MiotPortB>, and <SectorCount>, which keep what the last job started there
;; left. On the 2040 <HeadTrack> is the track the head was on, but the header is the last one pointed at, which may be
;; another job's. A bug in the original.
;; In: X = the drive
Bump = $FD2A

;; Chooses the job on the head's track whose sector comes under the head first, from <LeadSector>, two sectors after
;; the last one passed, and reads, writes or verifies it (<Transfer>); with none, goes back to <ScanJobs>.
;;
;; It looks from job 14 down at the drive's waiting jobs whose track is <HeadTrack>, and keeps the one whose sector is
;; fewest sectors after the lead, the highest-numbered of those as near. It means to pass over execute jobs, but tests
;; Y, which is always <Header::TRACK> here, with the execute type, so it never does: an execute, seek or bump job
;; waiting on the track would be run as a verify.
;; In: DiskHeader = the last sector passed, in its sector byte; HeadTrack = the track, JobDrive = the drive,
;;   SectorCount = the track's sectors
;; Out: JobSlot = the job chosen, ChosenJob = the same, BufferPointer = its buffer
TakeNearestSector = $FD3F

;; Loads a job's code, its type and its header's address.
;; In: JobSlot = the job
;; Out: A = the job's queue byte, negative = it waits, JobType = its type, HeaderPointer = its header,
;;   Y = <Header::TRACK>
;; Keeps: X
LoadJob = $FDA5

;; After a job on the track succeeds, takes the next: the job's sector becomes the last one passed, and
;; <TakeNearestSector> chooses from there.
;;
;; After a bump on the 4040 the header is the bump's, but <HeadTrack> is not: a bump starts before <ServeDrive> sets
;; it, so it holds what an earlier job of the pass or an earlier pass left. On the 2040 <HeadTrack> is the track the
;; head was on, but the header is the last one pointed at, which may be another job's. Either way, a job waiting on
;; that track and drive may be tried while the head is still moving. After the 4040's format the header and the track
;; are the execute job's, and the head rests on track 35.
;; In: HeaderPointer = the finished job's header
ContinueTrack = $FDBB

;; Reads, writes or verifies the job's sector: a read finds its data block, reads its 256 bytes into the buffer and
;; checks them; a write or a verify goes to <Write>.
;;
;; While ERROR is in the interrupt flags (a write that fails to find its header leaves it out until a later write ends,
;; the format stops writing or the controller resets), each wait for a byte also ends on an ERROR flag (<VIA_ERROR>),
;; which nothing clears until the block ends: after a bad code, the rest of the block is read as fast as the loop runs,
;; and the checksum or the decoding check fails it.
;; In: A = the job's type, BufferPointer = its buffer, HeaderPointer = its header
;; Out: JobQueue = the job's result, through <FinishJob> (a write's job is left a verify, whose result it gets)
;; Errors: RESULT_NO_HEADER, RESULT_NO_SYNC, RESULT_NO_DATA_BLOCK, RESULT_CHECKSUM, RESULT_DECODING; and a write's or
;;   a verify's, through <Write> and <Verify>: RESULT_WRITE_PROTECTED, RESULT_VERIFY
Transfer = $FDC4

;; Finds the job's sector and the start of its data block: the header, then the next sync and the data block's ID.
;;
;; Interrupts are off from the first sync found. On a 2040 disk, a sector nothing has written since the format has no
;; data block: the next sync is the next sector's header's, so the job fails with <RESULT_NO_DATA_BLOCK>.
;; In: HeaderPointer = the job's header
;; Out: Y = 0, Checksum = 0, A = `DATA_BLOCK`
;; Errors: ends the job through <FinishJob> with RESULT_NO_HEADER, RESULT_NO_SYNC or RESULT_NO_DATA_BLOCK
FindDataBlock = $FDDD

;; Writes the buffer to the job's sector, then turns the job into a verify of it; or, for a verify, goes to <Verify>.
;;
;; The disk must not be write protected. ERROR is left out of the interrupt flags from here until <EndWrite>; when the
;; header or its sync isn't found, the job fails without reaching <EndWrite>, and ERROR stays out until a later write
;; ends, the format stops writing or the controller resets. The header found, the write skips gap bytes (all but the
;; last of `HeaderGap` on the 4040, one on the 2040), then writes a sync (four bytes' time in sync mode on the 4040,
;; two on the 2040, which also turns the 6530's port A to outputs), the data block's ID, the 256 bytes and their
;; checksum, and <EndWrite> finishes. The job then waits again, as a verify, and <ContinueTrack> serves the track's
;; jobs from this sector on, so the verify comes when the sector next passes, after the others.
;; In: A = the job's type, not a read; BufferPointer = its buffer, HeaderPointer = its header, JobSlot = the job
;; Out: JobQueue = the job, now a verify on the same drive
;; Errors: RESULT_WRITE_PROTECTED, RESULT_NO_HEADER, RESULT_NO_SYNC, through <FinishJob>
;; Entry:
;;   ToFinishJob = ends the job with the result in A, which is not 0
Write = $FDF0

.endscope

.scope Controller continued
.scope Write

ToFinishJob = $FDFA

.endscope
.endscope

.scope Controller continued

;; Verifies the job's sector against its buffer: finds its data block and compares the 256 bytes, then checks the
;; checksum and the decoding, which a read shares.
;; In: BufferPointer = the job's buffer, HeaderPointer = its header
;; Out: JobQueue = the job's result, through <FinishJob>
;; Errors: RESULT_NO_HEADER, RESULT_NO_SYNC, RESULT_NO_DATA_BLOCK, RESULT_VERIFY, RESULT_CHECKSUM, RESULT_DECODING
;; Entry:
;;   CheckChecksum = checks a block read: its checksum byte against <Checksum>, then the decoding
;;   Fail = ends the job with the result in A, which is not 0
Verify = $FE57

.endscope

.scope Controller continued
.scope Verify

CheckChecksum = $FE6B

Fail = $FE80

.endscope
.endscope

.scope Controller continued

;; Reads the first header that comes, to learn where the head is: sets the drive's track from it, then for a seek copies
;; it to the job's header and succeeds; for the others, checks its disk ID against the job's and goes on to
;; <TakeNearestSector>.
;;
;; The track goes in <DriveStates> whatever the job wanted, which also makes the drive ready and not stepping; a job
;; whose track it isn't then fails to find its header, and the DOS's retry steps there. When the drive's track was
;; unknown (<HeadTrack> 0), no job's track matches it, so <TakeNearestSector> goes back to the scan, which steps the
;; head with no failure. The 2040 takes the track's low six bits, and checks bits 6-7 of the track byte with the ID.
;; In: X = the drive, HeaderPointer = the job's header on the 4040, where `JobType` has its type,
;;   JobSlot = the job on the 2040
;; Out: DiskHeader = the header read; for a seek, the job's header = the same
;; Errors: RESULT_NO_HEADER, RESULT_NO_SYNC, RESULT_HEADER_CHECKSUM, RESULT_ID_MISMATCH, through <FinishJob>
;; Entry:
;;   Succeed = ends the job with <RESULT_OK>
;;   Finish = ends the job with the result in A
FindPosition = $FE82

.endscope

.scope Controller continued
.scope FindPosition

Succeed = $FEC6

Finish = $FEC8

.endscope
.endscope

.scope Controller continued

;; Finds the job's header on the disk: computes its checksum into it, then reads headers until one matches all five
;; bytes; the 4040 then pulses port B's bit 7.
;;
;; It returns as the last byte of the header is read, with the gap after it next; interrupts are off.
;; In: HeaderPointer = the job's header
;; Out: Y = 0, the job's header = its checksum set
;; Errors: ends the job through <FinishJob> with RESULT_NO_HEADER after `HEADER_TRIES` syncs, or RESULT_NO_SYNC
FindHeader = $FED3

;; Waits for the next header, counting a try: lets the interrupts run, and fails the job when the tries are used up.
;;
;; Its other half, <CheckForHeader>, follows <FinishJob>.
;; In: X = the tries left
;; Out: X = one fewer; returns from <CheckForHeader> with the header's first byte next, interrupts off
;; Errors: ends the job with RESULT_NO_HEADER when X was 0, or with RESULT_NO_SYNC
WaitForHeader = $FF02

;; Ends the job being served with a result: puts the result in its queue byte and sets the drive's motor to run on for
;; <RunOnTicks> more (255 or 256, with the carry that comes in). After a success it goes on with the jobs on the track
;; (<ContinueTrack>); after a failure it resets the stack and scans the queue again.
;;
;; A success is <RESULT_OK> on the 2040, and 0 or 1 on the 4040. On the 2040, while `FormatVerifying` is set (the
;; format routine reading a track's headers back, which fails only through here), the job doesn't end: the failure is
;; counted in <FormatTries>, the stack is reset, and the format routine writes the track again (`FormatRetry`).
;; In: A = the result, JobSlot = the job, JobDrive = its drive
FinishJob = $FF08

;; <WaitForHeader>'s second half: waits for a sync and returns if a header follows; after any other block, goes back
;; to count a try.
;; Out: A = `HEADER_BLOCK`, interrupts off
CheckForHeader = $FF24

;; Waits for a sync or for X bytes, whichever comes first. On the 4040 nothing calls it; on the 2040 the format routine
;; (DOS 1.2's) does, to measure the gap at the end of a track.
;; In: X = the bytes to wait, 0 for 256
;; Out: overflow = clear when a sync came, X = the bytes left then
WaitForSyncOrBytes = $FF2C

;; Waits for a sync, with interrupts off, and reads the block ID after it; with no sync in about 20 ms (the VIA's
;; timer 1 from <SYNC_TIMEOUT>), ends the job.
;;
;; The read flags are cleared as the sync is seen, so the byte read is the first after it.
;; Out: A = the block's first byte
;; Errors: ends the job through <FinishJob> with RESULT_NO_SYNC
;; Keeps: X, Y
WaitForSync = $FF3E

;; Waits for the next byte from the read/write logic and reads it, which clears its flag.
;; Out: A = the byte
;; Keeps: X, Y
ReadByte = $FF51

;; Ends a write: writes X once more and a 0, then goes back to reading as the 0 starts out, which cuts it off, with
;; ERROR counted again (on the 2040 the 6530's port A turned back to inputs as well); then reads three bytes while the
;; read/write logic settles.
;;
;; After a data block, X is its checksum, which so goes out twice.
;; In: X = the byte to write first
;; Out: A = the third byte read, X = 0
EndWrite = $FF58

;; Waits until the byte before is on its way to the head, then gives the read/write logic the next one, and clears the
;; flag.
;; In: X = the byte
;; Keeps: A, X, Y
WriteByte = $FF79

;; The tick: the 6530 timer's interrupt, about every 15.4 ms. Restarts the timer, counts the tick in <Ticks>, and for
;; each drive runs its timer and takes a step of its head.
;;
;; When a drive's timer ends (<Ticks> reaches it): a drive spinning up becomes ready if its motor is on; a ready drive's
;; motor stops (on the 2040 with its copy in port B's bit 7 or 6), and it is not ready. A drive with steps to take steps
;; a half-track (its stepper's phase one up inward, one down outward), and if it is ready its timer moves on; with
;; none, <STATE_STEPPING> is cleared. The 6504 has no NMI input, so this is its only interrupt.
;; Keeps: A, X, Y
Interrupt = $FF82

;; Each drive's stepper phase step: 1 in its phase bits' place in <ViaPortB>.
PhaseSteps = $FFE8

;; Each drive's motor bit in <ViaPortB>, drive 0's then drive 1's.
MotorBits = $FFEA

;; Each drive's stepper phase bits in <ViaPortB>, drive 0's then drive 1's.
StepperMasks = $FFEC

;; The ROM's checksum byte, at $FFFB, where a 6502's NMI vector's high byte would be (the 6504 has no NMI input, so
;; nothing reads it as one): it makes the ROM's bytes, summed with each carry added back in as the DOS's start-up sums
;; its own chips, come to its first page, $FC. Nothing in this ROM checks it. Commodore's later controller listing for
;; the 8050, 8250 and 4040 on Tandon mechanisms has a checksum byte here too. The 4040's only.
RomChecksum = $FFFB

;; The reset vector: <Reset>.
ResetVector = $FFFC

;; The IRQ vector: <Interrupt>, the 6530 timer's tick.
IrqVector = $FFFE

.endscope

