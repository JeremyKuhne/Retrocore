; retrocore: style=strict
; COMMODORE 4040 DOS: ALLOCATING BLOCKS IN THE BAM ($D6B0-$D7EA; $D6AF-$D7E1 IN REVISION 2)
;
; How the DOS chooses a free block for a file, from the BAM (block availability map) of the drive in <DriveNumber>,
; which it keeps in RAM: page <Drive0Bam> for drive 0 and <Drive1Bam> for drive 1 (<BamPages>). Each track has four
; bytes there, at four times its number: the count of its free sectors, then three bytes with a bit for each sector, set
; while the sector is free (bit 0 of the first byte is sector 0). Files grow away from the directory's track, 18, in the
; middle of the disk, to keep the head near it, and the speed zones give the outer tracks more sectors
; (<SectorsOnTrack>).

; The block allocation of the BAM family; the family's other pieces are in Commands.asm and Files.asm.
.scope Bam continued

;; How many times <AllocateNext> may start a half of the disk again: the rest of the current half, the other half, then
;; the current half from the directory's side.
SEARCH_PASSES = 3

;; Finds the next free block for a file after the active buffer's block, marks it used in the BAM (<MarkUsed>) and
;; returns it in <Track> and <Sector>.
;;
;; It looks on the block's own track first, then track by track away from the directory's track, to the disk's edge;
;; then from the directory's other side, outward; then on the first half again, from beside the directory. On a track
;; with free sectors it takes the first free one from the block's sector plus <SectorInterleave>, so that the next
;; block comes round under the head soon after the last.
;; Entry:
;;   Search = with <Track>, <Sector> and <Temporary>, the passes allowed, set (<Directory::NewBlock> allows 1)
;; Out: Track, Sector = the block, now used in the BAM
;; Errors:
;;   72 DISK FULL (<ERROR_DISK_FULL>, through <Commands::Fail>) = no track in the passes has a free sector, or the
;;     block's track is the directory's and it is full
;;   71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = a track's free count disagrees with its bits
;;     (<CheckTrackCount>), or none of the sectors the count says are free is
;; Also: NXTTS (D4040)
.proc AllocateNext
    jsr Files::GetBufferBlock
    lda #SEARCH_PASSES
    sta Temporary

    ;; Points <BamPointer> at the drive's BAM: revision 1 does it here, revision 2 calls <SetPointer>, which does the
    ;; same.
    ;; Also: NXTDS (D4040)
    Search:
    .if REVISION = 1
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1
    lda #0
    sta BamPointer
    .else
    jsr SetPointer
    .endif

    ;; Does the track have a free sector? If not, the next track away from the directory: on the directory's track
    ;; itself the disk is full.
    ;; Also: NXT1 (D4040)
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

    ;; 72 DISK FULL. It does not return.
    ;; Also: NXTERR (D4040)
    DiskFull:
    lda #ERROR_DISK_FULL
    jmp Commands::Fail

    ;; Below the directory: the track before, until track 0; then on from the track after the directory's, upward, as
    ;; the next pass.
    ;; Also: NXT2 (D4040)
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

    ;; The track has free sectors: the first sector to try is <SectorInterleave> past the block's. <LastSector> is the
    ;; track's sector count, and <JobCommand>, borrowed, counts the sectors tried.
    ;;
    ;; Past the track's end the sector wraps round, but not exactly: a sector equal to the count is kept (and tried,
    ;; though the track has no such sector), and one past it gives its excess less 1, or 0.
    ;; Also: FNDNXT (D4040)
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

    ;; From sector 0.
    ;; Also: FNDN3 (D4040)
    FromSectorZero:
    lda #0
    sta Sector

    ;; The track's bits, shifted to just before <Sector> (<LoadTrack>).
    ;; Also: FNDN0 (D4040)
    FindSector:
    jsr LoadTrack

    ;; Is the sector free? If so it is taken. When <JobCommand> goes below 0, one more sector than the count tried
    ;; without a free one, it is 71 DIR ERROR.
    ;; Also: FNDN1 (D4040)
    TestSector:
    jsr LoadTrack::ShiftOnce
    bcs Found
    dec JobCommand
    bpl NextSector
    lda #ERROR_DIRECTORY
    jmp Errors::Abort

    ;; The next sector, up to the one numbered as the count; after it, round to sector 0 (where the bits are loaded
    ;; again).
    ;; Also: FNDN5 (D4040)
    NextSector:
    lda Sector
    inc Sector
    cmp LastSector
    bne TestSector
    beq FromSectorZero

    ;; Free: marked used (<MarkUsed>), which returns.
    ;; Also: FNDN2 (D4040)
    Found:
    jmp MarkUsed
.endproc

;; Finds the first free block for a new file, marks it used in the BAM (<MarkUsed>) and returns it in <Track> and
;; <Sector>: the lowest free sector on the free track nearest the directory's, trying the track below it before the
;; track the same distance above (17, 19, 16, 20 and so on).
;; Out: Track, Sector = the block, now used in the BAM
;; Errors:
;;   72 DISK FULL (<ERROR_DISK_FULL>, through <Commands::Fail>) = no track has a free sector
;;   71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = a track's free count disagrees with its bits
;;     (<CheckTrackCount>), or no bit is set on a track whose count says it has free sectors
;; Also: INTTS (D4040)
.proc AllocateFirst
    lda #Directory::DIRECTORY_TRACK - 1
    sta Track
    jsr SetPointer

    ;; The track below, then its mirror above the directory (36 less it): the first with a free sector, its BAM
    ;; offset in Y, is used.
    ;; Also: LOOP (D4040)
    TestPair:
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    bne FindSector
    lda #Directory::DIRECTORY_TRACK + Directory::DIRECTORY_TRACK
    sec
    sbc Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    bne FindSector
    dec Track
    bne TestPair
    lda #ERROR_DISK_FULL
    jmp Commands::Fail

    ;; The track, from its BAM offset; its bits loaded from sector 0 (<LoadTrack>).
    ;; Also: FNDSEC (D4040)
    FindSector:
    tya
    lsr a
    lsr a
    sta Track
    lda #0
    sta Sector
    jsr LoadTrack

    ;; Each sector in turn, until one is free; after 256 tries, 71 DIR ERROR.
    ;; Also: FND1 (D4040)
    TestSector:
    jsr LoadTrack::ShiftOnce
    bcs Found
    inc Sector
    bne TestSector
    lda #ERROR_DIRECTORY
    jmp Errors::Abort

    ;; Free: marked used (<MarkUsed>), which returns.
    ;; Also: FND3 (D4040)
    Found:
    jmp MarkUsed
.endproc

;; Points <BamPointer> at the BAM of the drive in <DriveNumber>, the page <BamPages> gives it.
;; In: DriveNumber = the drive, 0 or 1
;; Out: BamPointer = the BAM's start, X = DriveNumber, A = 0
;; Keeps: Y
;; Also: SETBMP (D4040)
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
;; Also: AVAIL (D4040)
.proc LoadTrack
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    sta Temporary + 3
    ldx #2

    ;; Each bit byte, to <Temporary>+2 down to <Temporary>.
    ;; Also: AV1 (D4040)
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

    ;; One shift, through the carry.
    ;; Also: AV2 (D4040)
    ShiftOnce:
    ldy #1

    ;; Y shifts.
    ;; Also: AV3 (D4040)
    Shift:
    ror Temporary
    ror Temporary + 1
    ror Temporary + 2
    dey
    bne Shift

    ;; Done.
    ;; Also: AV4 (D4040)
    Done:
    rts
.endproc

;; Checks a track's BAM entry, as <LoadTrack> loaded it: the bits set in <Temporary> to <Temporary>+2 must number its
;; free count, <Temporary>+3. Bits past the track's last sector count too.
;; In: Temporary..Temporary+2 = the bits, Temporary+3 = the free count
;; Out: X = the count of bits set, Y = $FF, carry = set
;; Errors: 71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = the counts differ
;; Also: AVCK (D4040)
.proc CheckTrackCount
    ldx #0
    ldy #3
    bne NextByte

    ;; A bit set: counted.
    ;; Also: AVCK3 (D4040)
    CountBit:
    inx

    ;; Each bit of the byte, until none is left.
    ;; Also: AVCK4 (D4040)
    NextBit:
    lsr a
    bcs CountBit
    bne NextBit

    ;; The next byte, <Temporary>+2 down to <Temporary>. (The last pass loads the byte before <Temporary> too, and does
    ;; not count it.)
    ;; Also: AVCK5 (D4040)
    NextByte:
    lda Temporary - 1,y
    dey
    bpl NextBit
    cpx Temporary + 3
    beq Done
    lda #ERROR_DIRECTORY
    ldy #0
    jmp Errors::Abort

    ;; The counts agree.
    ;; Also: AVCK6 (D4040)
    Done:
    rts
.endproc

.endscope

;; Gives the number of sectors on a track, by its speed zone: tracks 1 to 17 have the most, 31 to 35 the fewest. The
;; counts are the controller's, in <SectorsPerTrack>, whose four entries go from the innermost zone (tracks 31 to 35)
;; out.
;; In: A = the track, 1 to 35 (a track past 35 is not checked, and gives a wrong count)
;; Out: A = the track's sector count, X = its zone's entry in <SectorsPerTrack>, 0 to 3
;; Keeps: Y
;; Also: MAXSEC (D4040)
.proc SectorsOnTrack
    ldx #4

    ;; Each zone's end, from the outermost zone in: the track is in the first zone whose end it is below.
    ;; Also: MAX1 (D4040)
    Zone:
    cmp ZoneLimits - 1,x
    dex
    bcs Zone
    lda SectorsPerTrack,x
    rts
.endproc

;; The first track past each speed zone, innermost zone first, for <SectorsOnTrack>: 36 for tracks 31 to 35, 31 for 25
;; to 30, 25 for 18 to 24 and 18 for 1 to 17.
;; Also: TRKNUM (D4040)
ZoneLimits:
    .byte TRACK_LIMIT, 31, 25, 18
