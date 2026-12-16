; retrocore: style=strict
; COMMODORE 2040 AND 4040 CONTROLLER: ROMS 901466-01 AND 901466-04
;
; The controller's 1 KB ROM, part of its 6530 at $FC00-$FFFF (the 6504's 13 address lines see it at $1C00 too). It
; serves the job queue the DOS fills, for two mechanisms: it turns a drive's motor on and lets it spin up, steps the
; head to the job's track a half-track a tick, finds the sector's header and reads, writes, verifies or seeks, or runs
; code the DOS put in a buffer, then puts a result in the queue. A tick is the 6530 timer's interrupt, about every
; 15.4 ms, which runs the motors' timers and the steppers; the queue is scanned the rest of the time, with no other
; interrupt.
;
; A sector is two blocks on the disk, each after a sync, a run of ten or more 1 bits that no GCR code pair makes. The
; header block holds its ID $08, the checksum, the sector, the track and the disk ID; the data block its ID $07, the
; 256 bytes and their checksum. The controller never sees GCR: the read/write logic and the GCR PROM (GcrProm.asm)
; turn each byte it writes into ten bits and each ten bits read into a byte, and say on READY when the next byte is
; due or ready and on ERROR when the bits were no code. Cbm4040Fdc.cs models the logic, and docs/Pet.md the drive.
;
; THE TWO ROMS
;
; One source builds both, MODEL choosing (Controller.Equates.asm): 901466-01, the 2040's, which DOS 1.2 drives, and
; 901466-04, the 4040's, which DOS 2.0 drives. The 4040's is the 2040's reworked, in the same order; the `.if MODEL`
; blocks are the differences:
;
; - The 4040's starts with two vectors, through which the format routine in a buffer reaches the ROM, and a halt loop
;   for DOS 2.0's RAM test; the 2040's has neither, and its format routine (DOS 1.2's) calls the ROM's addresses
;   directly (the entries asserted at the end of this file).
; - The 4040's reset tests the 6530's RAM, puts $3F in ControllerId while it starts and leaves the 6530's port A an
;   output; the 2040's clears the queue and its variables without a test, and drives port A only while it writes.
; - The 2040's job scan has no jump jobs; it bumps a drive only once the head is on the bump's track (or the track is
;   unknown) and the drive is ready, where the 4040's bumps at once; and it keeps each job's track in `JobTracks`
;   apart from its header, as DOS 1.2 has it.
; - The 2040's has the sectors-per-zone table in its ROM (17, 18, 20 and 21, DOS 1.2's 690 blocks); the 4040's takes
;   it from the DOS.
; - The 4040's loads a job's type once, into JobType (`LoadJob`); the 2040's reads it from the queue where it needs
;   it, and points at the header with `PointToHeader`. The two choose the next sector with different code, the 2040
;   from the sector after the last one passed, the 4040 from the second.
; - The 2040's write skips one byte of the gap after the header and writes a two-byte sync; the 4040's skips all but
;   one of HeaderGap's bytes and writes a four-byte sync.
; - The 2040's compares bits 6-7 of the header's track byte as part of the disk ID.
; - The 4040's pulses port B's bit 7 as it finds a header; the 2040's switches bits 7 and 6 with the motors.
; - While the 2040's format routine reads a track's headers back, a job's end sends the controller back to the routine
;   to write the track again.
; - The 4040's has a checksum byte at $FFFB; the 2040's has leftover text from $FFF3 to the vectors.
;
; Assembles byte-identically to 901466-01 (MODEL 2040), which MAME's `c2040` set carries, or 901466-04 (MODEL 4040),
; which its `c4040` set carries; Dos2040SourceTests and Dos4040SourceTests check them.

.cpu Mos6502

.include "Controller.Equates.asm"

; Only the two controllers the digest tests check.
.assert MODEL = 2040 || MODEL = 4040, "MODEL is 2040 or 4040."

    .org $FC00

; The controller's routines and tables; its locations and constants open the scope in Controller.Equates.asm.
.scope Controller continued

.if MODEL = 4040
    ; The words at <ScanJobsVector> and <FinishJobVector>, for code in a buffer to go back through.
    .assert * = ScanJobsVector, "The vectors are at $FC00."

;; Where code a job runs from its buffer goes back to the job scan, with `JMP (ScanJobsVector)`: the format routine
;; does after each track. The 4040's only.
JobScanAddress:
    .word ScanJobs

;; Where code a job runs from its buffer ends the job, with `JMP (FinishJobVector)` and the result in A: the format
;; routine does when it is done or has failed. The 4040's only.
FinishJobAddress:
    .word FinishJob

    .assert * = HaltEntry, "The halt loop is at $FC04."

;; Waits until the DOS clears <ControllerId>, then starts the controller afresh: the DOS's stop routine, run as a jump
;; job, comes here with interrupts off, so the controller leaves the shared RAM alone while the DOS tests it. The
;; 4040's only: DOS 1.2 doesn't test the shared RAM.
;;
;; The test leaves every byte 0, and the controller then falls into <Reset>, which sets everything up again.
.proc Halt
    lda ControllerId
    bne Halt
    ; Falls into Reset.
.endproc
.endif

;; Starts the controller at power-on: clears the job queue, sets up the 6530 and the VIA with both motors off and both
;; drives not ready, puts its identification in <ControllerId>, and starts the ticks.
;;
;; The 4040's tests and clears its RAM first, with <ControllerId> holding $3F, which DOS 2.0 takes for no controller,
;; while it does: a RAM byte that does not hold 0 stops the controller in a loop for good, so the DOS never sees
;; <IDENTIFICATION>. It clears the queue with the 15 bytes after it and the first headers, $0403-$0442. The 2040's
;; tests nothing, and clears the queue and the variables from <StepsToGo> to <HeadTrack>. It never returns: it falls
;; into <ScanJobs>.
.proc Reset
    ; The stack at the top of the 6530's RAM.
    ldx #STACK_TOP
    txs
    cld
    .if MODEL = 2040

    ; The VIA's port B all outputs, the motors' run-on 255 ticks, the 6530's drive and zone bits out (its port A stays
    ; inputs), and no format under way.
    ldx #$FF
    stx ViaDirectionB
    stx RunOnTicks
    lda #MIOT_DRIVE | MIOT_ZONE
    sta MiotDirectionB
    stx FormatTrack

    ; Reading, and both motors off with their steppers' phases at 3.
    lda #PCR_READ
    sta ViaPeripheralControl
    stx ViaPortB
    .else
    stx ControllerId

    ; Each RAM byte must hold 0; the job queue is cleared with it.
    lda #0
    ClearRam:
    sta Ticks,x
    cmp Ticks,x
    Hang:
    bne Hang
    sta JobQueue,x
    dex
    bpl ClearRam

    ; X is $FF: both motors off with their steppers' phases at 3, the VIA's port B and the 6530's port A all outputs,
    ; the motors' run-on 255 ticks, and no format under way.
    stx ViaPortB
    stx ViaDirectionB
    stx RunOnTicks
    stx MiotDirectionA
    stx FormatTrack
    lda #MIOT_DRIVE | MIOT_ZONE
    sta MiotDirectionB

    ; Reading.
    lda #PCR_READ
    sta ViaPeripheralControl
    .endif

    ; READY and ERROR counted in the interrupt flags, port A latched, and the sync timer's low byte 0.
    lda #VIA_ENABLE | VIA_ERROR | VIA_READY
    sta ViaInterruptEnable
    lda #ACR_LATCH_A
    sta ViaAuxiliaryControl
    lsr a
    sta ViaTimer1
    sta BufferPointer
    .if MODEL = 2040

    ; No format reading back, no job waiting, no steps to take, and the variables up to HeadTrack 0.
    sta FormatVerifying
    ldy #LAST_JOB
    ClearJobs:
    sta JobQueue,y
    sta a:StepsToGo,y
    dey
    bpl ClearJobs
    .endif

    ; The identification for the DOS, which also starts the ticks.
    lda #IDENTIFICATION
    sta ControllerId
    sta MiotTimer1024

    ; Neither drive ready nor its track known; the spin-up time; the headers' page.
    lda #STATE_NOT_READY
    sta DriveStates
    sta DriveStates + 1
    lda #SPIN_UP_TICKS
    sta SpinUpTicks
    lda #>JobHeaders
    sta HeaderPointer + 1
    ; Falls into ScanJobs.
.endproc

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
.proc ScanJobs
    ldy #LAST_JOB

    NextJob:
    cli
    lda JobQueue,y
    bpl NextSlot
    .if MODEL = 4040

    ; A jump job runs its buffer on no drive.
    cmp #JOB_PENDING | TYPE_JUMP
    bne ForDrive
    sty JobSlot
    jmp RunBuffer

    ForDrive:
    .endif
    and #JOB_DRIVE
    tax
    sta JobDrive

    ; The drive's motor on, if it is off, with the time it takes to spin up. On the 4040 the carry is the compare's:
    ; set for an execute job, which waits a tick more; on the 2040 it is what the code before left. The 2040 also
    ; switches the motor's copy in bit 7 or 6.
    sei
    lda ViaPortB
    and MotorBits,x
    beq Running
    lda ViaPortB
    .if MODEL = 2040
    eor MotorSwitchBits,x
    .else
    eor MotorBits,x
    .endif
    sta ViaPortB
    lda Ticks
    adc SpinUpTicks
    sta DriveTimers,x

    ; A ready drive's motor kept on for 256 ticks more.
    Running:
    lda DriveStates,x
    bmi CheckStepping
    lda Ticks
    sta DriveTimers,x
    lda DriveStates,x

    ; Unless the head is stepping, the drive's jobs are served.
    CheckStepping:
    asl a
    bpl ServeDrive

    NextSlot:
    dey
    bpl NextJob

    Again:
    bne ScanJobs
.endproc

;; Serves the drive of the job <ScanJobs> found: starts a job on the head's track, or steps the head toward the nearest
;; job's track; on the 4040, runs a bump first.
;;
;; It looks at the drive's jobs from job 14 down. On the 4040 the first bump goes to <Bump>. The first job on the head's
;; track, or any job while the track is unknown, goes to <StartOnTrack>. With neither, the head is set stepping to the
;; track of the nearest job (the highest-numbered of those as near), two half-track steps a track, <DriveStates> takes
;; that track with <STATE_STEPPING>, and the scan starts again. <NearestDifference> is set only by a job nearer than
;; <FAR_TRACK>, as every job is, the tracks being 1 to 35; without one, the steps would be $80 either way, 128
;; half-steps outward, and the sum for <DriveStates> would overflow, leaving <STATE_STEPPING> clear. The 2040 takes a
;; job's track from `JobTracks`, all eight bits of it, the 4040 from its header.
;; In: X = the drive, JobDrive = the drive
.proc ServeDrive
    ;; The distance to the nearest job's track found so far, then the steps to take there.
    NearestDistance = Checksum

    cli
    lda #FAR_TRACK
    sta NearestDistance
    ldy #LAST_JOB
    .if MODEL = 2040

    ; Each of the drive's waiting jobs.
    NextJob:
    lda JobQueue,y
    sty JobSlot
    bpl NextSlot
    and #JOB_DRIVE
    cmp JobDrive
    bne NextSlot
    .else
    sty JobSlot

    ; Each of the drive's waiting jobs: a bump at once.
    NextJob:
    jsr LoadJob
    bpl NextSlot
    and #JOB_DRIVE
    cmp JobDrive
    bne NextSlot
    lda JobType
    cmp #TYPE_BUMP
    bne CheckTrack
    jmp Bump

    CheckTrack:
    .endif

    ; A job on the head's track, or any job while the track is unknown, starts now.
    lda DriveStates,x
    and #STATE_TRACK
    sta HeadTrack
    beq StartOnTrack
    sec
    .if MODEL = 2040
    sbc JobTracks,y
    .else
    sbc (HeaderPointer),y
    .endif
    beq StartOnTrack

    ; Otherwise the nearest job so far is kept, with its direction.
    sta TrackDifference
    bpl Distance
    clc
    eor #$FF
    adc #1
    Distance:
    cmp NearestDistance
    bcs NextSlot
    sta NearestDistance
    lda TrackDifference
    sta NearestDifference

    NextSlot:
    .if MODEL = 2040
    dey
    .else
    dec JobSlot
    .endif
    bpl NextJob

    ; No job on the track: the steps to the nearest job's track, negative outward when the head is past it.
    lda NearestDistance
    bit NearestDifference
    bmi SetSteps
    clc
    eor #$FF
    adc #1
    SetSteps:
    sta NearestDistance
    asl a
    sei
    sta StepsToGo,x

    ; The drive stepping, with the track it steps to.
    lda #STATE_STEPPING
    ora DriveStates,x
    clc
    adc NearestDistance
    sta DriveStates,x

    ; The state is never 0 here, so this always goes back to the scan.
    ToScanJobs:
    bne ScanJobs::Again
.endproc

.if MODEL = 2040
;; The sectors on a track in each speed zone, from zone 0 (tracks 31-35) to zone 3 (tracks 1-17): DOS 1.2's 17, 18, 20
;; and 21. The 2040's only: the 4040's controller takes them from the DOS.
SectorsPerTrack:
    .byte 17, 18, 20, 21
.endif

;; Each drive's mask for <ViaPortB> without its stepper bits, for the interrupt; the byte at drive 1's place, $FC, is
;; above every track, and so also ends the zone search in <StartOnTrack>.
StepperKeepMasks:
    .byte $FF - DRIVE0_STEPPER, $FF - DRIVE1_STEPPER

;; The first track of speed zones 2, 1 and 0, which <StartOnTrack> compares a track with from the last: tracks 1-17 are
;; zone 3, 18-24 zone 2, 25-30 zone 1 and 31-35 zone 0.
ZoneStarts:
    .byte 31, 25, 18
    .assert ZoneStarts = StepperKeepMasks + 2, "The zone search ends on StepperKeepMasks' second byte."

;; Starts a job whose track the head is on, or any job while the track is unknown, once the drive is ready: sets the
;; read/write logic to the drive and the track's speed zone, then runs an execute job's buffer (<RunBuffer>), bumps
;; the head on the 2040 (<Bump>), or finds where the head is (<FindPosition>).
;;
;; The zone comes from the job's track, so with the track unknown it is the job's; <FindPosition> then learns the
;; track from the disk.
;; In: X = the drive, Y = the job on the 2040 (`JobTracks` holds its track) or <Header::TRACK> on the 4040,
;;   HeaderPointer = the job's header and JobType = its type on the 4040, JobSlot = the job
;; Out: SectorCount = the sectors on the track, X = the drive
.proc StartOnTrack
    ;; The zone, as its bits in <MiotPortB>.
    ZoneBits = Checksum

    ; While the drive is not ready, the scan goes on.
    lda DriveStates,x
    bmi ServeDrive::ToScanJobs

    ; The zone, from 3 down: the search stops at the first start the track is below.
    ldx #4
    .if MODEL = 2040
    lda JobTracks,y
    .else
    lda (HeaderPointer),y
    .endif
    FindZone:
    cmp ZoneStarts - 2,x
    dex
    bcs FindZone
    lda SectorsPerTrack,x
    sta SectorCount

    ; The drive and the zone to the read/write logic.
    txa
    asl a
    sta ZoneBits
    lda MiotPortB
    and #$FF - MIOT_ZONE - MIOT_DRIVE
    ora ZoneBits
    ora JobDrive
    sta MiotPortB

    ; An execute job runs its buffer; on the 2040 a bump bumps; the others find where the head is.
    ldx JobDrive
    .if MODEL = 2040
    lda JobQueue,y
    and #JOB_TYPE
    .else
    lda JobType
    .endif
    cmp #TYPE_EXECUTE
    beq RunBuffer
    .if MODEL = 2040
    cmp #TYPE_BUMP
    beq Bump
    .endif
    jmp FindPosition
.endproc

;; Runs the job's buffer, for an execute job or, on the 4040, a jump job: the code there ends the job itself, by
;; clearing its queue byte or through the ROM's routine that ends a job, or goes back to the job scan.
;;
;; Interrupts are on. On the 4040, from <ScanJobs> (a jump job) Y is the job; from <StartOnTrack> (an execute job) X
;; is the drive and Y is <Header::TRACK>, not the job. On the 2040, from <StartOnTrack>, X is the drive and Y the job.
;; In: JobSlot = the job, Y = the job on the 2040
;; Out: BufferPointer = the job's buffer
.proc RunBuffer
    .if MODEL = 2040
    tya
    .else
    lda JobSlot
    .endif
    clc
    adc #>Buffers
    sta BufferPointer + 1
    jmp (BufferPointer)
.endproc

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
.proc Bump
    sei
    lda #STATE_BUMPING
    .if MODEL = 2040
    ldx JobDrive
    .endif
    sta DriveStates,x
    lda #TRACK1_PHASE
    and StepperMasks,x
    ora ViaPortB
    sta ViaPortB
    lda #BUMP_STEPS
    sta StepsToGo,x
    jmp FindPosition::Succeed
.endproc

.if MODEL = 2040
;; Chooses the job on the head's track whose sector comes under the head first, from <LeadSector>, the sector after
;; the last one passed, and reads, writes or verifies it (<Transfer>); with none, goes back to <ScanJobs>.
;;
;; It looks from job 14 down at the drive's waiting jobs whose track in <JobTracks>, in its <TRACK_BITS>, is
;; <HeadTrack>, and keeps the one whose sector is fewest sectors after the lead, the highest-numbered of those as
;; near. It means to pass over execute jobs, but compares the whole code, bit 7 set, with the execute type, so it
;; never does: an execute, seek or bump job waiting on the track would be run as a verify.
;; In: DiskHeader = the last sector passed, in its sector byte; HeadTrack = the track, JobDrive = the drive,
;;   SectorCount = the track's sectors
;; Out: JobSlot = the job chosen, Y = the same, HeaderPointer = its header, BufferPointer = its buffer
.proc TakeNearestSector
    ; None found yet, and the lead: the next sector, or sector 0 past the track's last (the 2040's: exactly at it).
    lda #$FF
    sta JobSlot
    lsr a
    .assert FAR_SECTOR = $FF >> 1, "The farthest distance is $FF shifted right."
    sta NearestSectorDistance
    lda DiskHeader + Header::SECTOR
    clc
    adc #SECTOR_LEAD
    cmp SectorCount
    bne SetLead
    lda #0
    SetLead:
    sta LeadSector

    ; Each waiting job of the drive on the track.
    ldx #LAST_JOB
    NextJob:
    lda JobQueue,x
    bpl NextSlot
    lda JobTracks,x
    and #TRACK_BITS
    cmp HeadTrack
    bne NextSlot
    lda JobQueue,x
    tay
    and #JOB_DRIVE
    cmp JobDrive
    bne NextSlot
    tya
    cmp #TYPE_EXECUTE
    beq NextSlot

    ; Its sector's distance after the lead, round the track.
    txa
    jsr PointToHeader
    ldy #Header::SECTOR
    sec
    lda (HeaderPointer),y
    sbc LeadSector
    bpl Ahead
    clc
    adc SectorCount
    Ahead:
    sta SectorDistance

    ; The nearest so far, with its buffer.
    sec
    sbc NearestSectorDistance
    bpl NextSlot
    stx JobSlot
    lda SectorDistance
    sta NearestSectorDistance
    txa
    clc
    adc #>Buffers
    sta BufferPointer + 1

    NextSlot:
    dex
    bpl NextJob

    ; None: back to the scan.
    ldy JobSlot
    bpl Found
    jmp ScanJobs

    Found:
    tya
    jsr PointToHeader
    lda JobQueue,y
    and #JOB_TYPE
    jmp Transfer
.endproc

;; Points <HeaderPointer> at a job's header.
;; In: A = the job, 0 to <LAST_JOB>
;; Out: HeaderPointer = its header
;; Keeps: X, Y
.proc PointToHeader
    ; 8 bytes a job, with no carry from the shifts.
    .assert .sizeof(Header) = 8, "A header is 8 bytes."
    asl a
    asl a
    asl a
    adc #<JobHeaders
    sta HeaderPointer
    rts
.endproc
.else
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
.proc TakeNearestSector
    ;; The waiting job's code.
    JobCode = Checksum

    ; The lead: two sectors on, or sector 0 past the track's last.
    lda #FAR_SECTOR
    sta NearestSectorDistance
    lda DiskHeader + Header::SECTOR
    clc
    adc #SECTOR_LEAD
    cmp SectorCount
    bcc SetLead
    lda #0
    SetLead:
    sta LeadSector

    ; X is the nearest job found, $FF for none.
    ldx #LAST_JOB
    stx JobSlot
    ldx #$FF

    ; Each waiting job of the drive on the track.
    NextJob:
    jsr LoadJob
    bpl NextSlot
    sta JobCode
    lda (HeaderPointer),y
    cmp HeadTrack
    bne NextSlot
    lda JobCode
    and #JOB_DRIVE
    cmp JobDrive
    bne NextSlot
    tya
    cmp #TYPE_EXECUTE
    beq NextSlot

    ; Its sector's distance after the lead, round the track.
    iny
    sec
    lda (HeaderPointer),y
    sbc LeadSector
    bpl Ahead
    clc
    adc SectorCount
    Ahead:
    sta SectorDistance

    ; The nearest so far, with its buffer.
    sec
    sbc NearestSectorDistance
    bpl NextSlot
    ldx JobSlot
    lda SectorDistance
    sta NearestSectorDistance
    txa
    clc
    adc #>Buffers
    sta BufferPointer + 1

    NextSlot:
    dec JobSlot
    bpl NextJob

    ; None: back to the scan.
    txa
    bpl Found
    jmp ScanJobs

    Found:
    stx ChosenJob
    stx JobSlot
    jsr LoadJob
    lda JobType
    jmp Transfer
.endproc

;; Loads a job's code, its type and its header's address.
;; In: JobSlot = the job
;; Out: A = the job's queue byte, negative = it waits, JobType = its type, HeaderPointer = its header,
;;   Y = <Header::TRACK>
;; Keeps: X
.proc LoadJob
    ldy JobSlot
    lda JobQueue,y
    pha
    and #JOB_TYPE
    sta JobType

    ; The header: 8 bytes a job, with no carry from the shifts.
    .assert .sizeof(Header) = 8, "A header is 8 bytes."
    tya
    asl a
    asl a
    asl a
    adc #<JobHeaders
    sta HeaderPointer
    ldy #Header::TRACK
    pla
    rts
.endproc
.endif

;; After a job on the track succeeds, takes the next: the job's sector becomes the last one passed, and
;; <TakeNearestSector> chooses from there.
;;
;; After a bump on the 4040 the header is the bump's, but <HeadTrack> is not: a bump starts before <ServeDrive> sets
;; it, so it holds what an earlier job of the pass or an earlier pass left. On the 2040 <HeadTrack> is the track the
;; head was on, but the header is the last one pointed at, which may be another job's. Either way, a job waiting on
;; that track and drive may be tried while the head is still moving. After the 4040's format the header and the track
;; are the execute job's, and the head rests on track 35.
;; In: HeaderPointer = the finished job's header
.proc ContinueTrack
    ldy #Header::SECTOR
    lda (HeaderPointer),y
    sta DiskHeader + Header::SECTOR
    jmp TakeNearestSector
.endproc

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
.proc Transfer
    cmp #TYPE_READ
    bne Write
    jsr FindDataBlock

    NextByte:
    bit ViaInterruptFlags
    bpl NextByte
    lda ViaPortA
    sta (BufferPointer),y
    eor Checksum
    sta Checksum
    iny
    bne NextByte
    jmp Verify::CheckChecksum
.endproc

;; Finds the job's sector and the start of its data block: the header, then the next sync and the data block's ID.
;;
;; Interrupts are off from the first sync found. On a 2040 disk, a sector nothing has written since the format has no
;; data block: the next sync is the next sector's header's, so the job fails with <RESULT_NO_DATA_BLOCK>.
;; In: HeaderPointer = the job's header
;; Out: Y = 0, Checksum = 0, A = <DATA_BLOCK>
;; Errors: ends the job through <FinishJob> with RESULT_NO_HEADER, RESULT_NO_SYNC or RESULT_NO_DATA_BLOCK
.proc FindDataBlock
    ldy #0
    sty Checksum
    jsr FindHeader
    jsr WaitForSync
    cmp #DATA_BLOCK
    beq Found
    lda #RESULT_NO_DATA_BLOCK
    bne Write::ToFinishJob
    Found:
    rts
.endproc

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
.proc Write
    ; A verify, and the types the job scan should never send here, verify.
    cmp #TYPE_VERIFY
    bpl Verify

    ; A protected disk ends the job.
    lda MiotPortB
    and #MIOT_WRITE_PROTECT
    beq Writable
    .if MODEL = 2040
    lda #RESULT_WRITE_PROTECTED
    ToFinishJob:
    bne Verify::Fail
    .else
    ; The bit is the result.
    .assert RESULT_WRITE_PROTECTED = MIOT_WRITE_PROTECT, "The write-protect bit is the result."
    ToFinishJob:
    jmp FinishJob
    .endif

    ; Only bytes count while writing; the header.
    Writable:
    lda #VIA_ERROR
    sta ViaInterruptEnable
    jsr FindHeader
    .if MODEL = 2040

    ; One byte of the gap after it.
    SkipGap:
    bit ViaInterruptFlags
    bpl SkipGap
    bit ViaPortA

    ; The sync: writing in sync mode while two $FF bytes go out, with the 6530's port A driven from the first.
    lda #PCR_WRITE_SYNC
    sta ViaPeripheralControl
    ldx #$FF
    stx MiotPortA
    stx MiotDirectionA
    SyncByte:
    bit ViaInterruptFlags
    bpl SyncByte
    bit ViaPortA
    stx MiotPortA
    lda #PCR_WRITE
    .else

    ; The gap after it but its last byte.
    ldx HeaderGap
    dex
    SkipGap:
    bit ViaInterruptFlags
    bpl SkipGap
    bit ViaPortA
    dex
    bne SkipGap

    ; The sync: writing in sync mode while four bytes go out.
    lda #PCR_WRITE_SYNC
    sta ViaPeripheralControl
    lda #PCR_WRITE
    ldx #$FF
    jsr WriteByte
    jsr WriteByte
    jsr WriteByte
    .endif
    EndSync:
    bit ViaInterruptFlags
    bpl EndSync
    bit ViaPortA
    sta ViaPeripheralControl

    ; The data block's ID, then its bytes.
    lda #DATA_BLOCK
    sta MiotPortA
    ldy #0
    sty Checksum
    NextByte:
    bit ViaInterruptFlags
    bpl NextByte
    bit ViaPortA
    lda (BufferPointer),y
    sta MiotPortA
    eor Checksum
    sta Checksum
    iny
    bne NextByte

    ; The checksum, and back to reading.
    tax
    jsr WriteByte
    jsr EndWrite

    ; The job, still waiting, becomes a verify.
    ldy JobSlot
    lda JobQueue,y
    eor #TYPE_WRITE ^ TYPE_VERIFY
    sta JobQueue,y
    jmp ContinueTrack
.endproc

;; Verifies the job's sector against its buffer: finds its data block and compares the 256 bytes, then checks the
;; checksum and the decoding, which a read shares.
;; In: BufferPointer = the job's buffer, HeaderPointer = its header
;; Out: JobQueue = the job's result, through <FinishJob>
;; Errors: RESULT_NO_HEADER, RESULT_NO_SYNC, RESULT_NO_DATA_BLOCK, RESULT_VERIFY, RESULT_CHECKSUM, RESULT_DECODING
;; Entry:
;;   CheckChecksum = checks a block read: its checksum byte against <Checksum>, then the decoding
;;   Fail = ends the job with the result in A, which is not 0
.proc Verify
    jsr FindDataBlock

    Compare:
    bit ViaInterruptFlags
    bpl Compare
    lda ViaPortA
    cmp (BufferPointer),y
    bne Mismatch
    eor Checksum
    sta Checksum
    iny
    bne Compare

    ; The checksum that follows the bytes.
    CheckChecksum:
    jsr ReadByte
    cmp Checksum
    beq CheckDecoding
    lda #RESULT_CHECKSUM
    bne Fail

    ; And no bad code read on the way: the flag is the result.
    CheckDecoding:
    .assert RESULT_DECODING = VIA_ERROR, "The ERROR flag is the result."
    lda #RESULT_DECODING
    bit ViaInterruptFlags
    beq FindPosition::Succeed
    bne Fail

    Mismatch:
    lda #RESULT_VERIFY
    Fail:
    bne FindPosition::Finish
.endproc

;; Reads the first header that comes, to learn where the head is: sets the drive's track from it, then for a seek copies
;; it to the job's header and succeeds; for the others, checks its disk ID against the job's and goes on to
;; <TakeNearestSector>.
;;
;; The track goes in <DriveStates> whatever the job wanted, which also makes the drive ready and not stepping; a job
;; whose track it isn't then fails to find its header, and the DOS's retry steps there. When the drive's track was
;; unknown (<HeadTrack> 0), no job's track matches it, so <TakeNearestSector> goes back to the scan, which steps the
;; head with no failure. The 2040 takes the track's low six bits, and checks bits 6-7 of the track byte with the ID.
;; In: X = the drive, HeaderPointer = the job's header on the 4040, JobType = its type on the 4040,
;;   JobSlot = the job on the 2040
;; Out: DiskHeader = the header read; for a seek, the job's header = the same
;; Errors: RESULT_NO_HEADER, RESULT_NO_SYNC, RESULT_HEADER_CHECKSUM, RESULT_ID_MISMATCH, through <FinishJob>
;; Entry:
;;   Succeed = ends the job with <RESULT_OK>
;;   Finish = ends the job with the result in A
.proc FindPosition
    ; A header, its five bytes stored from the end, with their checksum.
    lda #0
    sta Checksum
    ldx #ANY_HEADER_TRIES
    jsr WaitForHeader
    ldy #Header::CHECKSUM
    NextByte:
    bit ViaInterruptFlags
    bpl NextByte
    lda ViaPortA
    sta a:DiskHeader,y
    eor Checksum
    sta Checksum
    dey
    bpl NextByte
    cmp #0
    bne BadHeaderChecksum

    ; The head's track, as the disk says.
    lda DiskHeader + Header::TRACK
    .if MODEL = 2040
    and #TRACK_BITS
    .endif
    ldx JobDrive
    sta DriveStates,x

    ; A seek takes the header; the others need the job's disk.
    .if MODEL = 2040
    ldy JobSlot
    lda JobQueue,y
    and #JOB_TYPE
    .else
    lda JobType
    .endif
    cmp #TYPE_SEEK
    beq Seek
    .if MODEL = 2040
    tya
    jsr PointToHeader
    ldy #Header::TRACK
    lda (HeaderPointer),y
    eor DiskHeader + Header::TRACK
    and #TRACK_ID_BITS
    bne BadId
    dey
    .else
    ldy #Header::ID + 1
    .endif
    CompareId:
    lda (HeaderPointer),y
    cmp a:DiskHeader,y
    bne BadId
    dey
    bpl CompareId
    jmp TakeNearestSector

    Seek:
    .if MODEL = 2040
    tya
    jsr PointToHeader
    .endif
    ldy #Header::CHECKSUM
    CopyHeader:
    lda a:DiskHeader,y
    sta (HeaderPointer),y
    dey
    bpl CopyHeader

    Succeed:
    lda #RESULT_OK
    Finish:
    jmp FinishJob

    BadHeaderChecksum:
    lda #RESULT_HEADER_CHECKSUM
    bne Finish

    BadId:
    lda #RESULT_ID_MISMATCH
    bne Finish
.endproc

;; Finds the job's header on the disk: computes its checksum into it, then reads headers until one matches all five
;; bytes; the 4040 then pulses port B's bit 7.
;;
;; It returns as the last byte of the header is read, with the gap after it next; interrupts are off.
;; In: HeaderPointer = the job's header
;; Out: Y = 0, the job's header = its checksum set
;; Errors: ends the job through <FinishJob> with RESULT_NO_HEADER after <HEADER_TRIES> syncs, or RESULT_NO_SYNC
.proc FindHeader
    ; The checksum of the ID, the track and the sector.
    ldy #Header::SECTOR
    lda #0
    Sum:
    eor (HeaderPointer),y
    dey
    bpl Sum
    ldy #Header::CHECKSUM
    sta (HeaderPointer),y

    ; Headers, until one is the job's: the disk gives the checksum first. (Loading Y from the job has no use.)
    ldy JobSlot
    ldx #HEADER_TRIES
    NextHeader:
    jsr WaitForHeader
    ldy #Header::CHECKSUM
    Compare:
    bit ViaInterruptFlags
    bpl Compare
    lda ViaPortA
    cmp (HeaderPointer),y
    bne NextHeader
    dey
    bpl Compare
    iny
    .if MODEL = 4040

    ; The pulse on port B's bit 7.
    lda ViaPortB
    ora #HEADER_FOUND_PULSE
    sta ViaPortB
    and #$FF - HEADER_FOUND_PULSE
    sta ViaPortB
    .endif
    rts
.endproc

;; Waits for the next header, counting a try: lets the interrupts run, and fails the job when the tries are used up.
;;
;; Its other half, <CheckForHeader>, follows <FinishJob>.
;; In: X = the tries left
;; Out: X = one fewer; returns from <CheckForHeader> with the header's first byte next, interrupts off
;; Errors: ends the job with RESULT_NO_HEADER when X was 0, or with RESULT_NO_SYNC
.proc WaitForHeader
    cli
    dex
    bpl CheckForHeader
    lda #RESULT_NO_HEADER
    ; Falls into FinishJob.
.endproc

;; Ends the job being served with a result: puts the result in its queue byte and sets the drive's motor to run on for
;; <RunOnTicks> more (255 or 256, with the carry that comes in). After a success it goes on with the jobs on the track
;; (<ContinueTrack>); after a failure it resets the stack and scans the queue again.
;;
;; A success is <RESULT_OK> on the 2040, and 0 or 1 on the 4040. On the 2040, while `FormatVerifying` is set (the
;; format routine reading a track's headers back, which fails only through here), the job doesn't end: the failure is
;; counted in <FormatTries>, the stack is reset, and the format routine writes the track again (`FormatRetry`).
;; In: A = the result, JobSlot = the job, JobDrive = its drive
.proc FinishJob
    .if MODEL = 2040
    bit FormatVerifying
    bpl EndJob

    ; The format's read-back failed: the track again.
    inc FormatTries
    ldx #STACK_TOP
    txs
    ldx JobDrive
    jmp FormatRetry

    EndJob:
    .endif
    ldy JobSlot
    sta JobQueue,y
    .if MODEL = 4040
    pha
    .endif
    ldx JobDrive
    lda Ticks
    adc RunOnTicks
    sta DriveTimers,x
    .if MODEL = 2040
    lda JobQueue,y
    cmp #RESULT_OK
    .else
    pla
    lsr a
    .endif
    bne Failed
    jmp ContinueTrack

    Failed:
    ldx #STACK_TOP
    txs
    jmp ScanJobs
.endproc

;; <WaitForHeader>'s second half: waits for a sync and returns if a header follows; after any other block, goes back
;; to count a try.
;; Out: A = <HEADER_BLOCK>, interrupts off
.proc CheckForHeader
    jsr WaitForSync
    cmp #HEADER_BLOCK
    bne WaitForHeader
    rts
.endproc

;; Waits for a sync or for X bytes, whichever comes first. On the 4040 nothing calls it; on the 2040 the format routine
;; (DOS 1.2's) does, to measure the gap at the end of a track.
;; In: X = the bytes to wait, 0 for 256
;; Out: overflow = clear when a sync came, X = the bytes left then
.proc WaitForSyncOrBytes
    Loop:
    bit MiotPortB
    bvc Done
    bit ViaInterruptFlags
    bpl Loop
    bit ViaPortA
    bit ViaPortB
    dex
    bne Loop
    bit MiotPortB
    Done:
    rts
.endproc

;; Waits for a sync, with interrupts off, and reads the block ID after it; with no sync in about 20 ms (the VIA's
;; timer 1 from <SYNC_TIMEOUT>), ends the job.
;;
;; The read flags are cleared as the sync is seen, so the byte read is the first after it.
;; Out: A = the block's first byte
;; Errors: ends the job through <FinishJob> with RESULT_NO_SYNC
;; Keeps: X, Y
.proc WaitForSync
    sei
    lda #SYNC_TIMEOUT
    sta ViaTimer1High
    lda #RESULT_NO_SYNC
    Wait:
    bit ViaTimer1High
    bpl FinishJob
    bit MiotPortB
    bvs Wait

    ; The flags cleared, for the byte after the sync.
    bit ViaPortB
    bit ViaPortA
    ; Falls into ReadByte.
.endproc

;; Waits for the next byte from the read/write logic and reads it, which clears its flag.
;; Out: A = the byte
;; Keeps: X, Y
.proc ReadByte
    bit ViaInterruptFlags
    bpl ReadByte
    lda ViaPortA
    rts
.endproc

;; Ends a write: writes X once more and a 0, then goes back to reading as the 0 starts out, which cuts it off, with
;; ERROR counted again (on the 2040 the 6530's port A turned back to inputs as well); then reads three bytes while the
;; read/write logic settles.
;;
;; After a data block, X is its checksum, which so goes out twice.
;; In: X = the byte to write first
;; Out: A = the third byte read, X = 0
.proc EndWrite
    jsr WriteByte
    ldx #0
    jsr WriteByte
    lda #PCR_READ
    WaitLast:
    bit ViaInterruptFlags
    bpl WaitLast
    .if MODEL = 2040
    stx MiotDirectionA
    .endif
    sta ViaPeripheralControl
    .if MODEL = 2040
    lda #VIA_ENABLE | VIA_ERROR | VIA_CB2 | VIA_READY
    .else
    lda #VIA_ENABLE | VIA_ERROR | VIA_READY
    .endif
    sta ViaInterruptEnable

    ; Three bytes skipped, clearing ERROR's flag after the first two.
    jsr ReadByte
    bit ViaPortB
    jsr ReadByte
    bit ViaPortB
    jmp ReadByte
.endproc

;; Waits until the byte before is on its way to the head, then gives the read/write logic the next one, and clears the
;; flag.
;; In: X = the byte
;; Keeps: A, X, Y
.proc WriteByte
    bit ViaInterruptFlags
    bpl WriteByte
    stx MiotPortA
    bit ViaPortA
    rts
.endproc

;; The tick: the 6530 timer's interrupt, about every 15.4 ms. Restarts the timer, counts the tick in <Ticks>, and for
;; each drive runs its timer and takes a step of its head.
;;
;; When a drive's timer ends (<Ticks> reaches it): a drive spinning up becomes ready if its motor is on; a ready drive's
;; motor stops (on the 2040 with its copy in port B's bit 7 or 6), and it is not ready. A drive with steps to take steps
;; a half-track (its stepper's phase one up inward, one down outward), and if it is ready its timer moves on; with
;; none, <STATE_STEPPING> is cleared. The 6504 has no NMI input, so this is its only interrupt.
;; Keeps: A, X, Y
.proc Interrupt
    pha
    txa
    pha

    ; The next tick, which also clears this one.
    lda ControllerId
    sta MiotTimer1024
    inc Ticks

    ; Each drive, from drive 1.
    ldx #1
    NextDrive:
    lda Ticks
    cmp DriveTimers,x
    bne Stepper

    ; The timer is up. The carry is the not-ready bit, zero says the motor is on.
    lda MotorBits,x
    asl DriveStates,x
    bit ViaPortB
    bcs SpinningUp

    ; A ready drive's run-on is over: its motor stops and it is not ready (the port is never 0).
    sec
    .if MODEL = 2040
    lda MotorSwitchBits,x
    .else
    lda MotorBits,x
    .endif
    eor ViaPortB
    sta ViaPortB

    ; Spinning up: ready if the motor is on, else still not ready.
    SpinningUp:
    bne SetState
    clc
    SetState:
    ror DriveStates,x

    ; With no steps to take, the drive is not stepping.
    Stepper:
    lda StepsToGo,x
    bne Step
    lda DriveStates,x
    and #$FF - STATE_STEPPING
    sta DriveStates,x
    jmp DriveDone

    ; A step: the phase one down outward (negative steps), one up inward, counting the steps toward 0.
    Step:
    asl a
    lda ViaPortB
    and StepperKeepMasks,x
    sta KeptPortBits
    lda ViaPortB
    and StepperMasks,x
    bcs Outward
    dec StepsToGo,x
    adc PhaseSteps,x
    bne SetPhase
    Outward:
    inc StepsToGo,x
    sbc PhaseSteps,x
    SetPhase:
    and StepperMasks,x
    ora KeptPortBits
    sta ViaPortB

    ; A ready drive's motor runs on while it steps.
    lda DriveStates,x
    bmi DriveDone
    lda Ticks
    sta DriveTimers,x

    DriveDone:
    dex
    bpl NextDrive
    pla
    tax
    pla
    rti
.endproc

;; Each drive's stepper phase step: 1 in its phase bits' place in <ViaPortB>.
PhaseSteps:
    .byte $04, $01

;; Each drive's motor bit in <ViaPortB>, drive 0's then drive 1's.
MotorBits:
    .byte DRIVE0_MOTOR, DRIVE1_MOTOR

;; Each drive's stepper phase bits in <ViaPortB>, drive 0's then drive 1's.
StepperMasks:
    .byte DRIVE0_STEPPER, DRIVE1_STEPPER

.if MODEL = 2040
;; Each drive's bits in <ViaPortB> that turn its motor on and off, drive 0's then drive 1's: the motor's bit and its
;; copy in bit 7 or 6. The 2040's only.
MotorSwitchBits:
    .byte DRIVE0_MOTOR | DRIVE0_MOTOR_COPY, DRIVE1_MOTOR | DRIVE1_MOTOR_COPY

    ; Fill, up to the reset vector: leftover text, " IS ON AN", whose last two bytes are where a 6502's NMI vector
    ; would be. There is no checksum byte: the ROM's bytes, summed with each carry added back in, come to $17, not its
    ; first page.
    .byte " IS ON AN"
.else
    ; Fill, up to the checksum byte.
    .res 13, $AA

;; The ROM's checksum byte, at $FFFB, where a 6502's NMI vector's high byte would be (the 6504 has no NMI input, so
;; nothing reads it as one): it makes the ROM's bytes, summed with each carry added back in as the DOS's start-up sums
;; its own chips, come to its first page, $FC. Nothing in this ROM checks it. Commodore's later controller listing for
;; the 8050, 8250 and 4040 on Tandon mechanisms has a checksum byte here too. The 4040's only.
RomChecksum:
    .byte $18
.endif

    .assert * = $FFFC, "The reset vector is at $FFFC."

;; The reset vector: <Reset>.
ResetVector:
    .word Reset

;; The IRQ vector: <Interrupt>, the 6530 timer's tick.
IrqVector:
    .word Interrupt

.endscope

.if MODEL = 2040
; The addresses the 2040's format routine (DOS 1.2's) calls or jumps to, which Controller.Equates.asm gives it.
.assert Controller::ScanJobs = Controller::ScanJobsEntry, "The format routine goes back to the job scan at $FC47."
.assert Controller::FindPosition::Succeed = Controller::SucceedJobEntry, "The format routine succeeds at $FEC1."
.assert Controller::FindPosition::Finish = Controller::EndJobEntry, "The format routine ends a job at $FEC3."
.assert Controller::FindHeader = Controller::FindHeaderEntry, "The format routine finds a header at $FECE."
.assert Controller::FinishJob = Controller::FinishJobEntry, "The format routine ends a job at $FEF9."
.assert Controller::WaitForSyncOrBytes = Controller::WaitForSyncOrBytesEntry, "The format routine waits at $FF2D."
.assert Controller::EndWrite = Controller::EndWriteEntry, "The format routine ends its writes at $FF59."
.assert Controller::WriteByte = Controller::WriteByteEntry, "The format routine writes bytes at $FF7C."
.assert Controller::StepperMasks = Controller::RomStepperMasks, "The format routine reads the masks at $FFEF."
.endif
