; retrocore: style=strict
; COMMODORE 4040 DOS: THE CONTROLLER'S FORMAT ROUTINE ($D000-$D29F)
;
; 6504 code that lives in the DOS's ROM but runs on the controller: the format command copies it to buffers 0 to 2,
; where the controller sees it from $0500, and sends an execute job for it. It is assembled for $0500 with
; `.logicalorg`, and uses the controller's names (Controller4040.Equates.asm), not the DOS's.

;; The format routine's bytes in the DOS's ROM, which <Commands::Format> copies, with the 96 bytes after them, to
;; buffers 0 to 2 ($1100-$13FF, the controller's $0500-$07FF) for the controller to run as an execute job.
;;
;; Run once per track, it formats the disk from track 1 to 35: it erases the track, measures it, writes the sectors
;; with the gaps that make them fill it, and reads them back. See <Format::Execute>.
;; Also: CODE (D4040)
FormatCode:

; The format routine, as the controller runs it from buffers 0 to 2.
.scope Format continued
.using Controller

;; The bytes of a sector besides its 256 data bytes and the gaps: two syncs of four bytes, the two block IDs, the
;; header's five bytes, the data's checksum and the first byte of the gap after it.
SECTOR_EXTRA = 17

;; The last track: the format ends when the next would be past it.
LAST_TRACK = 35

;; The tries a track gets before the format gives up.
TRY_LIMIT = 10

;; The pages of $00 bytes the erase counts, 32: <Erase> writes 16 bytes in the first, since <StartWriting> leaves Y =
;; 16, and 256 in each of the others, 7,952 bytes in all, more than a turn of the disk.
ERASE_PAGES = $20

;; The byte the measuring writes after its sync, and must read back after the sync a turn later.
MARK = $0F

;; How many bytes the gap at the track's end may differ from the one the sums gave, at most 27.
GAP_TOLERANCE = $1C

;; <ViaPeripheralControl> to write the measuring's sync: CB2 low (writing) and CA2 in pulse mode, high (sync mode)
;; but for a cycle after each access to port A.
PCR_WRITE_SYNC_PULSED = $DA

;; The bytes of a sector besides its data and the gap at its end: <SECTOR_EXTRA> and the <HeaderGap>.
SectorOverhead = TrackDifference

;; The gap after each sector's data block, in $00 bytes, less one.
TailGap = TrackDifference

    .logicalorg $0500

;; The format routine's entry, which the controller runs for the execute job once the head is on the job's track.
;;
;; The first time, with no format under way (<FormatTrack> $FF), it bumps the head to track 1 and waits for the steps,
;; puts track 1 in the header and goes back to the controller, which waits for the drive and runs it again. Then for
;; each track (<OneTrack>) it erases it, writes its sectors and verifies them, ten tries at most, puts the next track
;; in the header and goes back again, so the controller steps there; after track 35, or a track that fails ten times,
;; it ends the job with <RESULT_OK>, or <RESULT_FORMAT> (or <RESULT_WRITE_PROTECTED> for a protected disk), all of
;; which but the first the DOS reports as message 21.
;;
;; The first time, the header pointer is made from Y as if it held the job, but the controller leaves
;; <Controller::Header::TRACK>, 2, there: so track 1 goes into job 2's header. The controller's own pointer is right
;; the next time, and the DOS had asked for track 1 already.
;; In: X = the drive, Y = <Controller::Header::TRACK>, HeaderPointer = the job's header, FormatTrack = the track
;; Entry:
;;   NextTrack = puts <FormatTrack> in the header and goes back to the controller
.proc Execute
    lda FormatTrack
    bpl OneTrack

    ; The first time: the head bumped to track 1, waited for with interrupts on.
    sei
    lda #STATE_BUMPING
    sta DriveStates,x
    lda #TRACK1_PHASE
    and StepperMasksCopy,x
    ora ViaPortB
    sta ViaPortB
    lda #BUMP_STEPS
    sta StepsToGo,x
    cli
    WaitForBump:
    lda StepsToGo,x
    bne WaitForBump

    ; The header (from Y, which is not the job), and track 1.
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

    ; The track for the controller to seek, and back to its scan.
    NextTrack:
    jsr SetHeader
    ldy JobSlot
    jmp (ScanJobsVector)
.endproc

;; Formats the track in <FormatTrack>, once the head is on it, and goes on to the next or ends the job.
;;
;; A try erases the track and measures it: it writes a sync and <MARK>, and counts the bytes until the sync comes round
;; again. The sectors' bytes, <SectorCount> x (256 + <SectorOverhead>), must fit in that; what is left, divided by the
;; sectors, is the gap after each (<TailGap>, at least <TailGapMinimum>), with the remainder in <SpareBytes>. It
;; erases the track again and writes each sector: a sync, the header block (its ID, the checksum, the sector, the track
;; and the disk ID), <HeaderGap> $00 bytes, a sync, the data block (its ID, 256 $00 bytes and their checksum, 0), and
;; <TailGap> + 1 $00 bytes. Then it reads them back: each header in turn, its checksum, each data block all $00, and
;; the gap at the track's end within <GAP_TOLERANCE> of what the sums gave. A try that fails counts in <FormatTries>,
;; and the tenth ends the job.
;;
;; Interrupts are off for each try, so the motor's and the stepper's ticks wait. The track's length has a borrow slip:
;; when the sectors' total has a low byte of 0, the subtraction takes a borrow it shouldn't, 256 bytes; no zone's
;; sums give one. A count that runs out inside <CountToSync> leaves its return address on the stack, where it stays
;; until a job fails: the controller resets the stack only then.
;; In: A = <FormatTrack>, X = the drive, HeaderPointer = the job's header
;; Entry:
;;   Failed = counts a failed try, with <RESULT_FORMAT>
;;   CountFailure = counts a failed try with the result in A
.proc OneTrack
    ; If the controller isn't on the track yet, it seeks there first.
    ldy #Controller::Header::TRACK
    eor (HeaderPointer),y
    bne Execute::NextTrack
    lda #0
    sta FormatTries

    ; A try: the header, with sector 0; a protected disk fails it.
    Attempt:
    sei
    jsr SetHeader
    lda #MIOT_WRITE_PROTECT
    and MiotPortB
    beq Writable
    jmp CountFailure

    ; The track erased, then a sync and the mark.
    Writable:
    jsr Erase
    ldx #$FF
    lda #PCR_WRITE_SYNC_PULSED
    jsr PutByte
    sta ViaPeripheralControl
    jsr PutByte
    jsr PutByte
    lda #PCR_WRITE
    jsr PutByte
    ldx #MARK
    jsr PutByte
    sta ViaPeripheralControl
    jsr StopWriting

    ; A turn's bytes, up to the sync; the mark must follow it.
    jsr CountToSync
    jsr GetByte
    cmp #MARK
    beq Measured
    jmp Failed

    ; The sectors' bytes: 256 and the overhead each, the high byte in Y.
    Measured:
    lda #SECTOR_EXTRA
    clc
    adc HeaderGap
    sta SectorOverhead
    ldx SectorCount
    ldy #0
    lda #0
    AddSector:
    clc
    adc SectorOverhead
    bcc NoCarry
    iny
    NoCarry:
    iny
    dex
    bne AddSector

    ; The track's length less that: what the gaps get, in X (low) and A (high). Too little fails the try.
    eor #$FF
    sec
    adc #0
    clc
    adc TrackLengthLow
    bcs NoBorrow
    dec TrackLengthHigh
    NoBorrow:
    tax
    tya
    eor #$FF
    sec
    adc #0
    clc
    adc TrackLengthHigh
    bpl Fits
    jmp Failed

    ; Divided by the sectors: the quotient in X.
    Fits:
    tay
    txa
    ldx #0
    Divide:
    sec
    sbc SectorCount
    bcs NextQuotient
    dey
    bmi Divided
    NextQuotient:
    inx
    bne Divide

    ; The quotient is the gap after each sector, which must not be too small; the remainder is kept.
    Divided:
    stx TailGap
    cpx TailGapMinimum
    bcs GapOk
    jmp Failed
    GapOk:
    clc
    adc SectorCount
    sta SpareBytes
    jsr Erase

    ; Each sector: a sync (four bytes in sync mode), then the header's ID.
    WriteSector:
    lda #PCR_WRITE_SYNC
    ldx #$FF
    jsr PutByte
    sta ViaPeripheralControl
    jsr PutByte
    jsr PutByte
    lda #PCR_WRITE
    jsr PutByte
    ldx #HEADER_BLOCK
    jsr PutByte
    sta ViaPeripheralControl

    ; The checksum, then the sector, the next sector's checksum made from this one's (X is $FF for the next sync).
    ldx #$FF
    lda HeaderChecksum
    WriteChecksum:
    bit ViaInterruptFlags
    bpl WriteChecksum
    sta MiotPortA
    bit ViaPortA
    eor HeaderSector
    ldy HeaderSector
    inc HeaderSector
    WriteSectorNumber:
    bit ViaInterruptFlags
    bpl WriteSectorNumber
    sty MiotPortA
    bit ViaPortA
    eor HeaderSector
    sta HeaderChecksum

    ; The track and the disk ID, from the job's header.
    ldy #Controller::Header::TRACK
    NextHeaderByte:
    lda (HeaderPointer),y
    WaitHeaderByte:
    bit ViaInterruptFlags
    bpl WaitHeaderByte
    sta MiotPortA
    bit ViaPortA
    dey
    bpl NextHeaderByte

    ; The gap after the header.
    lda #0
    ldy HeaderGap
    WriteHeaderGap:
    bit ViaInterruptFlags
    bpl WriteHeaderGap
    sta MiotPortA
    bit ViaPortA
    dey
    bne WriteHeaderGap

    ; A sync, the data block's ID, and its 256 $00 bytes.
    lda #PCR_WRITE_SYNC
    jsr PutByte
    sta ViaPeripheralControl
    jsr PutByte
    jsr PutByte
    lda #PCR_WRITE
    jsr PutByte
    ldx #DATA_BLOCK
    jsr PutByte
    sta ViaPeripheralControl
    ldy #0
    ldx #0
    WriteData:
    bit ViaInterruptFlags
    bpl WriteData
    stx MiotPortA
    bit ViaPortA
    dey
    bne WriteData

    ; Their checksum, 0, and the gap.
    ldy TailGap
    jsr PutByte
    WriteTailGap:
    bit ViaInterruptFlags
    bpl WriteTailGap
    stx MiotPortA
    bit ViaPortA
    dey
    bpl WriteTailGap
    lda HeaderSector
    cmp SectorCount
    beq VerifyTrack
    jmp WriteSector

    ; Reading back, from sector 0.
    VerifyTrack:
    jsr StopWriting
    lda #0
    sta HeaderSector

    ; Each sector's header, in order.
    VerifySector:
    jsr CountToSync
    jsr GetByte
    cmp #HEADER_BLOCK
    beq CheckHeader

    Failed:
    lda #RESULT_FORMAT

    ; A failed try; the tenth ends the job.
    CountFailure:
    cli
    inc FormatTries
    ldy #TRY_LIMIT
    cpy FormatTries
    beq Finish
    jmp Attempt

    ; The checksum, the sector, and the three bytes after: their exclusive OR must be 0.
    CheckHeader:
    jsr GetByte
    sta HeaderChecksum
    jsr GetByte
    cmp HeaderSector
    bne Failed
    eor HeaderChecksum
    ldy #2
    SumHeader:
    bit ViaInterruptFlags
    bpl SumHeader
    eor ViaPortA
    dey
    bpl SumHeader
    tay
    bne Failed
    inc HeaderSector

    ; The data block: its 256 bytes and its checksum all 0.
    jsr CountToSync
    jsr GetByte
    cmp #DATA_BLOCK
    bne Failed
    ldy #0
    CheckData:
    bit ViaInterruptFlags
    bpl CheckData
    lda ViaPortA
    bne Failed
    dey
    bne CheckData
    jsr GetByte
    bne Failed
    lda HeaderSector
    cmp SectorCount
    bne VerifySector

    ; The gap at the track's end: under 256 bytes, and near the tail gap and the remainder.
    jsr CountToSync
    lda TrackLengthHigh
    beq CheckLastGap
    jmp Failed
    CheckLastGap:
    lda SpareBytes
    sec
    adc TailGap
    sec
    sbc TrackLengthLow
    bpl GapSize
    eor #$FF
    sec
    adc #0
    GapSize:
    cmp #GAP_TOLERANCE
    bcc TrackDone
    jmp Failed

    ; The next track, or the end.
    TrackDone:
    inc FormatTrack
    cli
    lda #LAST_TRACK + 1
    cmp FormatTrack
    beq AllDone
    jmp Execute::NextTrack

    AllDone:
    lda #RESULT_OK

    ; The job ends, with no format under way.
    Finish:
    ldy #$FF
    sty FormatTrack
    jmp (FinishJobVector)
.endproc

;; Ends a write: writes X once more, then goes back to reading as it starts out, with ERROR counted again, and skips
;; three bytes while the read/write logic settles.
;; In: X = the byte
;; Out: X = 0
.proc StopWriting
    jsr PutByte
    WaitLast:
    bit ViaInterruptFlags
    bpl WaitLast
    lda #PCR_READ
    sta ViaPeripheralControl
    lda #VIA_ENABLE | VIA_ERROR | VIA_READY
    sta ViaInterruptEnable
    ldx #3
    Skip:
    jsr GetByte
    bit ViaPortB
    dex
    bne Skip
    rts
.endproc

;; Starts writing, with ERROR left out of the interrupt flags.
;; In: A = the <ViaPeripheralControl> value
;; Out: Y = <VIA_ERROR>
;; Keeps: A, X
.proc StartWriting
    ldy #VIA_ERROR
    sty ViaInterruptEnable
    sta ViaPeripheralControl
    rts
.endproc

;; Waits until the byte before is on its way to the head, then gives the read/write logic the next one.
;; In: X = the byte
;; Keeps: A, X, Y
.proc PutByte
    bit ViaInterruptFlags
    bpl PutByte
    stx MiotPortA
    bit ViaPortA
    rts
.endproc

;; Waits for the next byte read, and reads it.
;; Out: A = the byte
;; Keeps: X, Y
.proc GetByte
    bit ViaInterruptFlags
    bpl GetByte
    lda ViaPortA
    rts
.endproc

;; Counts the bytes that pass until a sync, into <TrackLengthHigh> and <TrackLengthLow>; the flags are cleared so the
;; next byte read is the first after the sync. With no sync in 65536 bytes, it fails the try (<OneTrack::Failed>),
;; leaving its return address on the stack.
;; Out: TrackLengthHigh = the count's high byte, TrackLengthLow = its low byte, Y = the same
;; Keeps: X
.proc CountToSync
    ldy #0
    sty TrackLengthHigh
    Loop:
    bit MiotPortB
    bvc Synced
    bit ViaInterruptFlags
    bpl Loop
    bit ViaPortA
    bit ViaPortB
    iny
    bne Loop
    inc TrackLengthHigh
    bne Again
    jmp OneTrack::Failed
    Again:
    jmp Loop

    Synced:
    sty TrackLengthLow
    bit ViaPortB
    bit ViaPortA
    rts
.endproc

;; Sets the job's header to <FormatTrack> and sector 0, with its checksum, and starts <HeaderSector> and
;; <HeaderChecksum> from it.
;; In: HeaderPointer = the job's header
;; Out: A = the checksum
;; Keeps: X
.proc SetHeader
    ldy #Controller::Header::TRACK
    lda FormatTrack
    sta (HeaderPointer),y
    lda #0
    sta HeaderSector
    iny
    sta (HeaderPointer),y
    Sum:
    eor (HeaderPointer),y
    dey
    bpl Sum
    sta HeaderChecksum
    ldy #Controller::Header::CHECKSUM
    sta (HeaderPointer),y
    rts
.endproc

;; Erases the track: writes <ERASE_PAGES> pages of $00 bytes, the first only 16 bytes long (the LDY #0 before
;; <StartWriting> is undone by it), more than a turn, and stays writing.
;; Out: X = 0, Y = 0
.proc Erase
    ;; The pages left to write.
    PagesLeft = TrackLengthHigh

    ldx #0
    ldy #0
    lda #ERASE_PAGES
    sta PagesLeft
    lda #PCR_WRITE
    jsr StartWriting
    Loop:
    jsr PutByte
    dey
    bne Loop
    dec PagesLeft
    bne Loop
    rts
.endproc

;; Each drive's stepper phase bits in <ViaPortB>, as the controller's ROM has them, for the bump.
StepperMasksCopy:
    .byte DRIVE0_STEPPER, DRIVE1_STEPPER

;; The sector being written or checked; the ROM's $48 is never used.
HeaderSector:
    .byte $48

;; The checksum of the header being written, or the one read; the ROM's $53 is never used.
HeaderChecksum:
    .byte $53

;; The remainder of the division of the gaps' bytes by the sectors; the ROM's $50 is never used.
SpareBytes:
    .byte $50

;; The high byte of a count of bytes, from <CountToSync>: the track's length when it is measured; <Erase> counts its
;; pages in it. The ROM's $AA is never used.
TrackLengthHigh:
    .byte $AA

;; The low byte of a count of bytes, from <CountToSync>: the byte after the routine, where the copy puts the DOS's
;; <LowRomChecksum>, which the routine overwrites.
TrackLengthLow:
    .assert TrackLengthLow - $0500 = LowRomChecksum - FormatCode, "The count's low byte is the copy of LowRomChecksum."

    .logicalorg

.endscope
