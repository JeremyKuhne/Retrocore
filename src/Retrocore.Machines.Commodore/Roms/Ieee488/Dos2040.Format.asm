; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE CONTROLLER'S FORMAT ROUTINE ($E040-$E180)
;
; 6504 code that lives in the DOS's ROM but runs on the controller: the N command with an ID copies it, with the 191
; bytes after it, to buffers 0 and 1, where the controller sees it from $0500, and sends an execute job for it, job 0.
; It is assembled for $0500 with `.logicalorg`, and uses the controller's names (Controller.Equates.asm), not the
; DOS's. The 2040's controller (901466-01) has no vectors for it, so it calls the ROM's addresses directly, and the
; ROM jumps back into it at a fixed address (<Controller::FormatRetry>).

;; The format routine's bytes in the DOS's ROM, which <Commands::Format> copies, with the 191 bytes after them, to
;; buffers 0 and 1 ($1100-$12FF, the controller's $0500-$06FF) for the controller to run as an execute job.
;;
;; Run once per track, it formats the disk from track 1 to 35: it writes each track's headers, fits them to the turn
;; and reads them back. See <Format::Execute>.
FormatCode:

;; <FormatCode>, by the name the DOS's copy loop still uses.
L_E040 = FormatCode ; retrocore: ignore=address-name -- until the copy loop uses FormatCode

;; The format routine, as the controller runs it from buffers 0 and 1.
;;
;; DOS 1.2's format writes only the sectors' headers: each sector's data block is written the first time a write job
;; reaches it, and reading a sector nothing has written fails (<Controller::RESULT_NO_DATA_BLOCK>). DOS 2.0's routine,
;; its descendant, writes the data blocks too, and measures the track before it writes.
.scope Format
.using Controller

;; <FormatTrack> when no format is under way: the next run of the routine starts with a bump.
NO_FORMAT = $FF

;; The last track: the format ends when the next would be past it.
LAST_TRACK = 35

;; The gap after each header, in bytes, that a track's writing starts from.
FIRST_GAP = 25

;; The gap that is too large: the format fails when a track needs it.
GAP_LIMIT = 48

;; The fewest bytes that may pass between the end of a track's writing and the next sync, sector 0's.
END_MINIMUM = 250

;; How many bytes more than <END_MINIMUM> may pass before the sync: the track fits with 250 to 290.
END_RANGE = 40

;; The failed read-backs, over the whole format, that end it.
TRY_LIMIT = 48

;; <FormatVerifying> while the routine reads a track back: bit 7 set.
VERIFYING = $80

    .logicalorg $0500

;; The format routine's entry, which the controller runs for the execute job once the head is on the job's track in
;; <Controller::JobTracks> and the drive is ready.
;;
;; The first time, with no format under way (<FormatTrack> is <NO_FORMAT>), it bumps the head to track 1 and waits for
;; the steps with interrupts on, which leaves the drive not ready. It points <HeaderPointer> at the job's header,
;; clears <FormatTries>, puts track 1 in <FormatTrack>, in the header (keeping its <TRACK_ID_BITS>) and in the job's
;; <Controller::JobTracks> byte, and goes back to the job scan, which runs it again once the drive is ready. Every
;; later run goes to <OneTrack>, which uses the header pointer set here: the 2040's controller doesn't set it for an
;; execute job, and the DOS queues nothing else while it waits for the format.
;;
;; It never returns: it goes back to the job scan, or <OneTrack> ends the job.
;; In: X = the drive, Y = the job, JobSlot = the job, FormatTrack = the track, or <NO_FORMAT>
;; Entry:
;;   NextTrack = puts the track in A in the job's <Controller::JobTracks> byte (Y = the job) and goes back to the job
;;     scan, which steps the head there
.proc Execute
    lda FormatTrack
    bpl OneTrack

    ; The first time: the head bumped to track 1, set up as the ROM's bump sets it up, and waited for with interrupts
    ; on.
    sei
    lda #STATE_BUMPING
    sta DriveStates,x
    lda #TRACK1_PHASE
    and RomStepperMasks,x
    ora ViaPortB
    sta ViaPortB
    lda #BUMP_STEPS
    sta StepsToGo,x
    cli
    WaitForBump:
    lda StepsToGo,x
    bne WaitForBump

    ; The job's header, no failures yet, and track 1.
    tya
    asl a
    asl a
    asl a
    clc
    adc #<Controller::JobHeaders
    sta HeaderPointer
    ldy #0
    sty FormatTries
    iny
    sty FormatTrack

    ; Track 1 in the header, with the disk ID's bits kept, and in the job's track byte.
    iny
    .assert Controller::Header::TRACK = 2, "The track's offset is the 2 the INYs make."
    lda (HeaderPointer),y
    and #TRACK_ID_BITS
    ora #1
    sta (HeaderPointer),y
    ldy JobSlot
    and #TRACK_BITS

    ; The track for the controller to step to, and back to its scan.
    NextTrack:
    sta Controller::JobTracks,y
    jmp ScanJobsEntry
.endproc

;; Formats the track in <FormatTrack> once the head is on it, then goes on to the next track or ends the job.
;;
;; It writes the whole track at once, with interrupts off: a lead of 1024 $00 bytes, then for each sector 256 $00
;; bytes, a sync, the header (its ID, the checksum, the sector, the track and the disk ID) and a gap of $08 bytes,
;; <FIRST_GAP> of them to start with. There are no data blocks: the gap and the $00 bytes after a header are where a
;; write job later puts the sector's data block. The writing runs on past a turn, over its own lead, and the bytes from
;; its end to the next sync, sector 0's, say how well the sectors fill the turn: fewer than <END_MINIMUM> make the gap
;; one byte smaller, and more than <END_MINIMUM> + <END_RANGE> one larger, and the track is written again; a gap of 0
;; or <GAP_LIMIT> fails the format, with <RESULT_FORMAT>.
;;
;; A track that fits is read back with <FormatVerifying> set: each header in turn, found by the ROM (<FindHeaderEntry>).
;; A header not found makes the ROM's job end (<FinishJobEntry>) count a failure in <FormatTries> and come back to
;; <OneTrack::Retry> instead, which writes the track again from a gap of <FIRST_GAP>. The failures count over the whole
;; format; the <TRY_LIMIT>th ends it, with <RESULT_FORMAT>, once the track has been written and fitted again. A track
;; read back puts the next in <FormatTrack> and the header, and goes back to the job scan, which steps the head there;
;; after track 35 the job ends with <RESULT_OK>. A failure or the end leaves <FormatTrack> <NO_FORMAT>. A protected disk
;; ends the job with <RESULT_WRITE_PROTECTED>, with the read/write logic left set to write and ERROR left out of the
;; interrupt flags, until a later write ends.
;;
;; Two bugs in the original. The next track goes into <Controller::JobTracks> at the drive's place, not the job's: right
;; on drive 0, whose format is job 0, but on drive 1 it moves job 1's track byte instead, and the format's own is put
;; right only when the scan has run the routine again on the old track (<Execute::NextTrack>). And <FormatVerifying> is
;; still set while a track is written again after a failed read-back, until it fits: a protected disk or a gap that
;; can't fit then also goes through the ROM's job end, which comes back to <OneTrack::Retry> instead of ending the job.
;; A protected (or missing) disk so writes nothing and counts failures, past <TRY_LIMIT> unseen, until it is writable;
;; after a gap that can't fit, <FormatTrack>, already <NO_FORMAT>, counts on from 0 once the track is read back.
;; In: A = <FormatTrack>, X = the drive, Y = the job, JobDrive = the drive, HeaderPointer = the job's header
;; Entry:
;;   Retry = writes the track again from a gap of <FIRST_GAP>: where the ROM's job end comes, with the stack reset
;;     and X = the drive, after a failed read-back (<Controller::FormatRetry>)
.proc OneTrack
    ;; The gap after each header, in bytes of $08.
    GapLength = TrackDifference

    ;; The lead's pages still to write.
    PagesLeft = Checksum

    ;; The sector whose header was just written.
    LastSector = Checksum

    ; If the job's track byte isn't the track yet, the controller steps there first.
    cmp Controller::JobTracks,y
    bne Execute::NextTrack

    ; A track's first try, or a try after a failed read-back: the gap from its start, interrupts off.
    Retry:
    .assert Retry = FormatRetry, "The ROM's job end comes back to the format routine at $0543."
    sei
    lda #FIRST_GAP
    sta GapLength

    ; Sector 0 in the header; writing, with ERROR left out of the interrupt flags; a protected disk ends the job.
    WriteTrack:
    ldy #Controller::Header::SECTOR
    lda #0
    sta (HeaderPointer),y
    lda #VIA_ERROR
    sta ViaInterruptEnable
    lda #PCR_WRITE
    sta ViaPeripheralControl
    lda #MIOT_WRITE_PROTECT
    and MiotPortB
    beq Writable
    lda #RESULT_WRITE_PROTECTED
    jmp EndJobEntry

    ; The header's checksum: the exclusive OR of the sector, the track and the disk ID.
    Writable:
    ldy #Controller::Header::SECTOR
    lda #0
    SumHeader:
    eor (HeaderPointer),y
    dey
    bpl SumHeader
    ldy #Controller::Header::CHECKSUM
    sta (HeaderPointer),y

    ; The lead: the 6530's port A driven, and Y, the checksum's offset, 4, counts 1024 $00 bytes.
    ldx #$FF
    stx MiotDirectionA
    sty PagesLeft
    inx
    ldy #0
    WriteLead:
    jsr WriteByteEntry
    dey
    bne WriteLead
    dec PagesLeft
    bne WriteLead

    ; Each sector: 256 $00 bytes.
    WriteSector:
    ldx #0
    ldy #0
    WriteZeros:
    jsr WriteByteEntry
    dey
    bne WriteZeros

    ; A sync (two $FF bytes in sync mode), then the header's ID. (Clearing the byte that holds LastSector has no use.)
    lda #PCR_WRITE_SYNC
    stx LastSector
    dex
    jsr WriteByteEntry
    sta ViaPeripheralControl
    jsr WriteByteEntry
    lda #PCR_WRITE
    ldx #HEADER_BLOCK
    jsr WriteByteEntry
    sta ViaPeripheralControl

    ; The header's five bytes, the checksum first and the disk ID last.
    ldy #Controller::Header::CHECKSUM
    NextHeaderByte:
    lda (HeaderPointer),y
    WaitHeaderByte:
    bit ViaInterruptFlags
    bpl WaitHeaderByte
    sta MiotPortA
    bit ViaPortA
    dey
    bpl NextHeaderByte

    ; The gap: the header's ID, still in X, written GapLength times.
    ldy GapLength
    WriteGap:
    jsr WriteByteEntry
    dey
    bne WriteGap

    ; The next sector in the header, its checksum changed by the sector's change; after the last, the writing ends.
    ldy #Controller::Header::SECTOR
    lda (HeaderPointer),y
    sta LastSector
    clc
    adc #1
    sta (HeaderPointer),y
    cmp SectorCount
    beq EndTrack
    iny
    .assert Controller::Header::CHECKSUM = Controller::Header::SECTOR + 1, "The checksum follows the sector."
    eor LastSector
    eor (HeaderPointer),y
    sta (HeaderPointer),y
    jmp WriteSector

    ; Back to reading, and the bytes to the next sync: a sync within END_MINIMUM, the gap is too large.
    EndTrack:
    jsr EndWriteEntry
    ldx #END_MINIMUM
    jsr WaitForSyncOrBytesEntry
    bvs NotTooLarge
    dec GapLength
    beq Fail
    bne ToWriteTrack

    ; No sync within END_RANGE more, the gap is too small.
    NotTooLarge:
    ldx #END_RANGE
    jsr WaitForSyncOrBytesEntry
    bvc Fits
    inc GapLength
    lda GapLength
    cmp #GAP_LIMIT
    beq Fail
    ToWriteTrack:
    jmp WriteTrack

    ; The track fits: the read-back, unless the failures have reached the limit.
    Fits:
    lda FormatTries
    cmp #TRY_LIMIT
    bne Verify
    asl FormatVerifying

    ; The format fails, and none is under way.
    Fail:
    lda #NO_FORMAT
    sta FormatTrack
    lda #RESULT_FORMAT
    jmp FinishJobEntry

    ; The read-back, from sector 0, each header found by the ROM; failing, it comes back to Retry.
    Verify:
    lda #VERIFYING
    sta FormatVerifying
    lda #0
    ldy #Controller::Header::SECTOR
    sta (HeaderPointer),y
    VerifySector:
    jsr FindHeaderEntry
    ldy #Controller::Header::SECTOR
    lda (HeaderPointer),y
    clc
    adc #1
    sta (HeaderPointer),y
    cmp SectorCount
    bne VerifySector
    asl FormatVerifying

    ; The next track, or the end.
    inc FormatTrack
    lda FormatTrack
    cmp #LAST_TRACK + 1
    beq AllDone

    ; The next track in the header, with the disk ID's bits kept.
    ldy #Controller::Header::TRACK
    lda (HeaderPointer),y
    and #TRACK_ID_BITS
    ora FormatTrack
    sta (HeaderPointer),y

    ; And in the job's track byte, for the controller to step to; but X is the drive, not the job (a bug).
    ldx JobDrive
    inc Controller::JobTracks,x
    jmp ScanJobsEntry

    ; The job succeeds, and no format is under way.
    AllDone:
    lda #NO_FORMAT
    sta FormatTrack
    jmp SucceedJobEntry
.endproc

    .assert * - $0500 <= $0200, "The routine fits in the two buffers the DOS copies it to."

    .logicalorg

.endscope
