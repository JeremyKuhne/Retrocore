; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: ALLOCATING BLOCKS IN THE BAM ($E47C-$E5BC)
;
; How the DOS chooses a free block for a file, from the BAM (block availability map) of the drive in <DriveNumber>,
; which it keeps in RAM: page <Drive0Bam> for drive 0 and <Drive1Bam> for drive 1 (<BamPages>). Each track has four
; bytes there, at four times its number: the count of its free sectors, then three bytes with a bit for each sector, set
; while the sector is free (bit 0 of the first byte is sector 0). Files grow away from the directory's track, 18, in the
; middle of the disk, to keep the head near it, and the speed zones give the outer tracks more sectors
; (<SectorsOnTrack>). The code is DOS 2.0's, but for the passes of <Bam::AllocateNext> and where the block to follow
; comes from.

; The block allocation of the BAM family; the family's other pieces are in Errors.asm, Files.asm and DiskCommands.asm.
.scope Bam continued

;; Finds the next free block for a file after the block in the active buffer's job header, marks it used in the BAM
;; (<MarkUsed>) and returns it in <Track> and <Sector>.
;;
;; It looks on the block's own track first, then track by track away from the directory's track, to the disk's edge;
;; then on the directory's other side, outward from beside it. On a track with free sectors it takes the first free one
;; from the block's sector plus <SectorInterleave>, so that the next block comes round under the head soon after the
;; last.
;;
;; DOS 1.2 allows <SEARCH_PASSES>, 2, where DOS 2.0 allows a third, on the first half from beside the directory: here
;; the tracks between the directory's and the block's are never tried, so a disk whose only free blocks are there (as
;; after a file nearer the directory was scratched) reports 72 DISK FULL.
;; Entry:
;;   Search = with <Track>, <Sector> and <Temporary>, the passes allowed, set (<Directory::NewBlock> allows 1)
;; Out: Track, Sector = the block, now used in the BAM
;; Errors:
;;   72 DISK FULL (<ERROR_DISK_FULL>, through <Commands::Fail>) = no track in the passes has a free sector, or the
;;     block's track is the directory's and it is full
;;   71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = a track's free count disagrees with its bits
;;     (<CheckTrackCount>), or none of the sectors the count says are free is
.proc AllocateNext
    ; The active buffer's block, from its job header (the headers are 8 bytes apart).
    jsr Files::GetActiveBuffer
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + 2,x
    sta Track
    lda JobHeaders + 3,x
    sta Sector
    lda #SEARCH_PASSES
    sta Temporary

    ; Points BamPointer at the drive's BAM, as SetPointer does.
    Search:
    L_E491:                         ; retrocore: ignore=address-name -- the old name, until Files.asm uses Search
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1
    lda #0
    sta BamPointer

    ; Does the track have a free sector? If not, the next track away from the directory: on the directory's track
    ; itself the disk is full.
    TestTrack:
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    bne TrackHasRoom
    lda Track
    cmp #Directory::DIRECTORY_TRACK
    beq DiskFull
    bcc Downward
    inc Track
    lda Track
    cmp #TRACK_LIMIT
    bne TestTrack

    ; Past the last track: on from the track before the directory's, downward, as the next pass.
    lda #Directory::DIRECTORY_TRACK - 1
    sta Track
    lda #0
    sta Sector
    dec Temporary
    bne TestTrack

    ; 72 DISK FULL. It does not return.
    DiskFull:
    lda #ERROR_DISK_FULL
    jmp Commands::Fail

    ; Below the directory: the track before, until track 0; then on from the track after the directory's, upward, as
    ; the next pass.
    Downward:
    dec Track
    bne TestTrack
    lda #Directory::DIRECTORY_TRACK + 1
    sta Track
    lda #0
    sta Sector
    dec Temporary
    bne TestTrack
    beq DiskFull

    ; The track has free sectors: the first sector to try is SectorInterleave past the block's. LastSector is the
    ; track's sector count, and JobCommand, borrowed, counts the sectors tried.
    ;
    ; Past the track's end the sector wraps round, but not exactly: a sector equal to the count is kept (and tried,
    ; though the track has no such sector), and one past it gives its excess less 1, or 0.
    TrackHasRoom:
    lda Sector
    clc
    adc SectorInterleave
    sta Sector
    lda Track
    jsr SectorsOnTrack
    sta LastSector
    sta JobCommand
    cmp Sector
    bcs FindSector
    sec
    lda Sector
    sbc LastSector
    sta Sector
    beq FindSector
    dec Sector
    bne FindSector

    ; From sector 0.
    FromSectorZero:
    lda #0
    sta Sector

    ; The track's bits, shifted to just before the sector (LoadTrack).
    FindSector:
    jsr LoadTrack

    ; Is the sector free? If so it is taken. When JobCommand goes below 0, one more sector than the count tried without
    ; a free one, it is 71 DIR ERROR.
    TestSector:
    jsr LoadTrack::ShiftOnce
    bcs Found
    dec JobCommand
    bpl NextSector
    lda #ERROR_DIRECTORY
    jmp Errors::Abort

    ; The next sector, up to the one numbered as the count; after it, round to sector 0 (where the bits are loaded
    ; again).
    NextSector:
    lda Sector
    inc Sector
    cmp LastSector
    bne TestSector
    beq FromSectorZero

    ; Free: marked used, which returns.
    Found:
    jmp MarkUsed
.endproc

;; Finds the first free block for a new file and marks it used in the BAM: the free track nearest the directory's,
;; trying the track below it before the track the same distance above (17, 19, 16, 20 and so on). It goes on into
;; <AllocateOnTrack>, past <BamPages>, for the track's lowest free sector.
;; Out: Track, Sector = the block, now used in the BAM
;; Errors:
;;   72 DISK FULL (<ERROR_DISK_FULL>, through <Commands::Fail>) = no track has a free sector
;;   71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = as <AllocateOnTrack>
.proc AllocateFirst
    lda #Directory::DIRECTORY_TRACK - 1
    sta Track
    jsr SetPointer

    ; The track below, then its mirror above the directory (36 less it): the first with a free sector, its BAM offset
    ; in Y, is used.
    TestPair:
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    bne AllocateOnTrack
    lda #Directory::DIRECTORY_TRACK + Directory::DIRECTORY_TRACK
    sec
    sbc Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    bne AllocateOnTrack
    dec Track
    bne TestPair
    lda #ERROR_DISK_FULL
    jmp Commands::Fail
.endproc

.endscope

;; Each drive's BAM page: $42 for drive 0 (<Drive0Bam>), $43 for drive 1 (<Drive1Bam>). The table sits between
;; <Bam::AllocateFirst> and the code it branches to, <Bam::AllocateOnTrack>; in DOS 2.0 that code is part of the
;; routine, and the table is with the ROM's others.
BamPages:
    .byte >Drive0Bam, >Drive1Bam

.scope Bam continued

;; Takes the lowest free sector of a track with free sectors, and marks it used in the BAM (<MarkUsed>):
;; <AllocateFirst>'s end, where it branches with the track's BAM offset.
;; In: Y = the track's offset in the BAM, four times its number, BamPointer = the drive's BAM
;; Out: Track, Sector = the block, now used in the BAM
;; Errors: 71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = the track's free count disagrees with its bits
;;   (<CheckTrackCount>), or no bit is set on a track whose count says it has free sectors (after 256 tries)
.proc AllocateOnTrack
    ; The track, from its BAM offset; its bits loaded from sector 0.
    tya
    lsr a
    lsr a
    sta Track
    lda #0
    sta Sector
    jsr LoadTrack

    ; Each sector in turn, until one is free; after 256 tries, 71 DIR ERROR.
    TestSector:
    jsr LoadTrack::ShiftOnce
    bcs Found
    inc Sector
    bne TestSector
    lda #ERROR_DIRECTORY
    jmp Errors::Abort

    ; Free: marked used, which returns.
    Found:
    jmp MarkUsed
.endproc

;; Points <BamPointer> at the BAM of the drive in <DriveNumber>, the page <BamPages> gives it.
;; In: DriveNumber = the drive, 0 or 1
;; Out: BamPointer = the BAM's start, X = DriveNumber, A = 0
;; Keeps: Y
.proc SetPointer
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1
    lda #0
    sta BamPointer
    rts
.endproc

;; Loads the BAM's entry for <Track> into <Temporary> to <Temporary>+3, checks it (<CheckTrackCount>), and shifts the
;; sector bits right <Sector> times, so that the next <LoadTrack::ShiftOnce> gives <Sector>'s bit.
;;
;; The three bit bytes go in reverse, the entry's last first, so that <Temporary> to <Temporary>+2 read as one 24-bit
;; number, high byte first, with sector 0 its lowest bit; with the carry the shifts are a 25-bit rotation, so the bits
;; come round again after 25 shifts. <Temporary>+3 holds the track's free count.
;; Entry:
;;   ShiftOnce = shifts once: carry = the next sector's bit, set if it is free; Y = 0; keeps X
;; In: BamPointer = the drive's BAM, Track = the track, Sector = the sector to start at
;; Out: Temporary..Temporary+2 = the bits, shifted, Temporary+3 = the free count, X = the count of bits set, Y = 0
;; Errors: 71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = the free count disagrees with the bits
.proc LoadTrack
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    sta Temporary + 3
    ldx #2

    ; Each bit byte, to Temporary+2 down to Temporary.
    CopyBits:
    iny
    lda (BamPointer),y
    sta Temporary,x
    dex
    bpl CopyBits
    jsr CheckTrackCount
    ldy Sector
    beq Done
    bne Shift

    ; One shift, through the carry.
    ShiftOnce:
    L_E587:                         ; retrocore: ignore=address-name -- until DiskCommands.asm uses ShiftOnce
    ldy #1

    ; Y shifts.
    Shift:
    ror Temporary
    ror Temporary + 1
    ror Temporary + 2
    dey
    bne Shift
    Done:
    rts
.endproc

;; Checks a track's BAM entry, as <LoadTrack> loaded it: the bits set in <Temporary> to <Temporary>+2 must number its
;; free count, <Temporary>+3. Bits past the track's last sector count too.
;; In: Temporary..Temporary+2 = the bits, Temporary+3 = the free count
;; Out: X = the count of bits set, Y = $FF, carry = set
;; Errors: 71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = the counts differ
.proc CheckTrackCount
    ldx #0
    ldy #3
    bne NextByte                    ; always

    ; A bit set: counted.
    CountBit:
    inx

    ; Each bit of the byte, until none is left.
    NextBit:
    lsr a
    bcs CountBit
    bne NextBit

    ; The next byte, Temporary+2 down to Temporary. (The last pass loads the byte before Temporary too, and does not
    ; count it; LDA has no zero-page,Y form, so the operand is absolute.)
    NextByte:
    lda a:Temporary - 1,y
    dey
    bpl NextBit
    cpx Temporary + 3
    beq Done
    lda #ERROR_DIRECTORY
    ldy #0
    jmp Errors::Abort
    Done:
    rts
.endproc

.endscope

;; Gives the number of sectors on a track, by its speed zone: tracks 1 to 17 have the most, 31 to 35 the fewest. The
;; counts are in <SectorsPerTrack>, whose four entries go from the innermost zone (tracks 31 to 35) out.
;; In: A = the track, 1 to 35 (0 gives 21; a track past 35 compares with the byte before <ZoneLimits>, this routine's
;;   RTS, and gives a wrong count)
;; Out: A = the track's sector count, X = its zone's entry in <SectorsPerTrack>, 0 to 3
;; Keeps: Y
.proc SectorsOnTrack
    ldx #4

    ; Each zone's end, from the outermost zone in: the track is in the first zone whose end it is below.
    Zone:
    cmp ZoneLimits - 1,x
    dex
    bcs Zone
    lda SectorsPerTrack,x
    rts
.endproc
