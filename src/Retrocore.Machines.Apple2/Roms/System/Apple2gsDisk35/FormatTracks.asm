; retrocore: style=strict
;; Format: writing a track of empty sectors, and checking it ($5A33-$5C27).
;;
;; A track is a stream of nibbles that never stops: while the bytes after a sector go out, the next one's number is put
;; in <SectorImage>.

;; SmartPort's `Format`, through its hook: normally <FormatDisk>.
.proc FormatCommand
    jml FormatHook
.endproc

;; Writes every track of the disk and checks each, in up to 10 tries. A disk that fails is ejected.
;; In: FormatSides = $80 for two sides, 0 for one
;; In: Interleave = the places from one sector to the next
;; Out: carry = set for an error
.proc FormatDisk
    lda #DRIVE_CLEAR_SWITCHED
    jsr SendCommand
    sec
    jsr CheckDisk
    bcs Return
    jsr FindTrack0
    bcs Failed
    stz a:Side
    stz a:Track

    ;; The next side, or a track of a disk with one.
    NextSide:
    lda #TRACK_TRIES
    sta TriesLeft

    ;; Writes the track and checks it.
    TryTrack:
    jsr WriteTrack
    bcs Failed
    jsr VerifyTrack
    bcc TrackGood
    dec TriesLeft
    bne TryTrack
    jmp Failed

    ;; Lets the interrupts in, then turns the side over. The next track comes after the second.
    TrackGood:
    jsr SmartPortService
    bit a:FormatSides
    bpl NextTrack
    lda #TWO_SIDES
    eor a:Side
    sta a:Side
    bne NextSide

    ;; The next track, up to the last.
    NextTrack:
    inc a:Track
    lda a:Track
    cmp #TRACKS
    bcc NextSide
    clc
    rts

    ;; Ejects the disk: it has a bad track, or the drive finds no track 0.
    Failed:
    jsr Eject
    lda #ERROR_IO
    brl SetError

    ;; <CheckDisk> has set the error.
    Return:
    rts
.endproc

;; Writes a track of empty sectors, through its hook: normally <WriteTrackDefault>.
.proc WriteTrack
    jml WriteTrackHook
.endproc

;; Writes one side of a track: 200 groups of sync bytes, then each sector whole from <SectorImage>, without a stop
;; between them.
;; In: Track, Side = the track and its side
;; Out: carry = clear
.proc WriteTrackDefault
    jsr MoveHead
    jsr MakeSectorImage
    jsr MakeInterleave
    jsr WaitReady
    lda a:Side
    bne Start
    lda a:Track
    and #TRACKS_PER_ZONE - 1
    bne Start

    ; The disk's speed changes every 16 tracks: the first side of a zone's first track gives it time.
    lda a:Track
    lsr a
    lsr a
    lsr a
    lsr a
    tax
    lda l:FIRMWARE_BANK + SpeedChangeTimes,x
    jsr WaitTwice

    ;; Starts with 200 groups of sync bytes.
    Start:
    jsr SelectHead
    stz Place
    bit Iwm::LoadLatch
    sta Iwm::WriteMode
    lda #0
    ldx #FIRST_SYNC_GROUPS
    sta SyncPasses

    ;; The next group: 5 bytes.
    NextGroup:
    ldy #SYNC_BYTES - 1

    ;; The next sync byte.
    NextSync:
    lda a:SyncBytes,y

    ;; Waits for the IWM.
    WaitSync:
    bit Iwm::DataLatch
    bpl WaitSync
    sta Iwm::LoadLatch
    dey
    bpl NextSync
    dex
    bne NextGroup
    dec SyncPasses
    bpl NextGroup

    ;; Writes the sector in <SectorImage>, last byte first.
    WriteSector:
    rep #%00010000
    .i16
    sep #%00100000
    ldy #SECTOR_IMAGE_SIZE

    ;; The next byte.
    NextByte:
    lda a:SectorImage,y

    ;; Waits for the IWM.
    WaitByte:
    bit Iwm::DataLatch
    bpl WaitByte
    sta Iwm::LoadLatch
    dey
    bne NextByte
    sep #%00010000
    .i8
    inc Place
    ldy Place
    cpy a:TrackSectors
    bcs Done
    lda #$FF

    ;; Goes on with $FF bytes while the next sector's number and checksum go in: this is the first.
    WaitFirst:
    bit Iwm::DataLatch
    bpl WaitFirst
    sta Iwm::LoadLatch
    ldx InterleaveMap,y
    lda l:FIRMWARE_BANK + GcrEncode,x
    sta a:ImageSector
    sta a:ImageDataSector
    lda #$FF

    ;; The second $FF.
    WaitSecond:
    bit Iwm::DataLatch
    bpl WaitSecond
    sta Iwm::LoadLatch
    txa
    eor HeaderChecksum
    tax
    lda l:FIRMWARE_BANK + GcrEncode,x
    sta a:ImageChecksum
    lda #$FF

    ;; The third $FF, then the sector.
    WaitThird:
    bit Iwm::DataLatch
    bpl WaitThird
    sta Iwm::LoadLatch
    jmp WriteSector

    ;; Waits until the IWM has written everything.
    Done:
    bit Iwm::DataLatch
    bvs Done
    lda Iwm::ReadMode
    lda Iwm::DataLatch
    clc
    rts
.endproc

;; Puts an empty sector in <SectorImage>, last byte first: its data field's end, 703 nibbles of 0, the marks that
;; <Marks> has, the places of the address field, and 13 groups of sync bytes. <WriteTrackDefault> leaves out the byte at
;; its start.
.proc MakeSectorImage
    lda #ENCODED_ZERO
    ldx #0

    ;; Every byte of three pages is a nibble of 0.
    Clear:
    sta a:SectorImage,x
    sta a:SectorImage + $100,x
    sta a:SectorImage + $200,x
    dex
    bne Clear
    ldx #MARKS_SIZE - 1

    ;; The marks, and the places among them for the address field and the sector's number.
    CopyMarks:
    lda a:Marks,x
    sta a:ImageDataSector,x
    dex
    bpl CopyMarks
    ldx #SECTOR_SYNC_BYTES - 1

    ;; The next group of sync bytes.
    NextGroup:
    ldy #SYNC_BYTES - 1

    ;; The next sync byte.
    NextSync:
    lda a:SyncBytes,y
    sta a:ImageSync,x
    dex
    bmi End
    dey
    bpl NextSync

    ; Always taken.
    bmi NextGroup

    ;; The data field's end.
    End:
    ldx #EPILOGUE_SIZE - 1

    ;; The next byte.
    CopyEnd:
    lda a:Epilogue,x
    sta a:SectorImage,x
    dex
    bpl CopyEnd
    rts
.endproc

;; Makes <InterleaveMap> for the track, and puts the first sector's address field in <SectorImage>.
;; In: TrackSectors = the count of sectors
;; In: Interleave = the places from one sector to the next
;; Out: HeaderChecksum = the track, side and format, exclusive-ORed: a sector's number with it is the field's checksum
.proc MakeInterleave
    lda #$FF
    ldx #MOST_SECTORS - 1

    ;; All 12 places start free.
    Clear:
    sta InterleaveMap,x
    dex
    bpl Clear
    inx
    ldy #0

    ;; Gives the place to the sector, then goes on by the interleave.
    Store:
    sty InterleaveMap,x
    iny
    cpy a:TrackSectors
    bcs MakeHeader
    txa
    clc
    adc a:Interleave
    tax

    ;; Goes on from the start of the track after its end.
    Wrap:
    cpx a:TrackSectors
    bcc Check
    txa
    sbc a:TrackSectors
    tax

    ;; A place that has a sector gives way to the one after it.
    Check:
    bit InterleaveMap,x
    bmi Store
    inx
    bra Wrap

    ;; The address field, for sector 0: the track's low 6 bits, the side with the track's bit 6, and the format.
    MakeHeader:
    lda a:Track
    and #FIELD_TRACK_BITS
    sta HeaderChecksum
    tax
    lda l:FIRMWARE_BANK + GcrEncode,x
    sta a:ImageTrack
    lda a:Track
    asl a
    asl a
    lda #0
    rol a
    bit a:Side
    bpl StoreSide
    eor #FIELD_SECOND_SIDE

    ;; Encodes the side.
    StoreSide:
    tax
    eor HeaderChecksum
    sta HeaderChecksum
    lda l:FIRMWARE_BANK + GcrEncode,x
    sta a:ImageSide
    lda a:Interleave
    bit a:FormatSides
    bpl StoreFormat
    ora #FIELD_TWO_SIDES

    ;; The format is the interleave, and bit 5 for two sides.
    StoreFormat:
    tax
    eor HeaderChecksum
    sta HeaderChecksum
    pha
    lda l:FIRMWARE_BANK + GcrEncode,x
    sta a:ImageFormat
    pla
    tax
    lda l:FIRMWARE_BANK + GcrEncode,x
    sta a:ImageChecksum
    lda #ENCODED_ZERO
    sta a:ImageSector
    sta a:ImageDataSector
    rts
.endproc

;; Checks the track that was just written, through its hook: normally <VerifyTrackDefault>.
;; Out: carry = set when it is bad
.proc VerifyTrack
    jml VerifyTrackHook
.endproc

;; Reads the track's sectors as they come. Each must be there once.
;; In: TrackSectors = the count of sectors
;; Out: carry = set when an address or data field does not read, or a sector comes again or is not one of the track's
.proc VerifyTrackDefault
    lda #2
    jsr Wait
    lda a:TrackSectors
    sta SectorsLeft

    ;; The next sector that comes.
    NextSector:
    jsr ReadAddressField
    bcs Bad
    ldx a:FieldSector
    cpx a:TrackSectors
    bcs Bad
    lda InterleaveMap,x
    bmi Bad
    lda #$FF
    sta InterleaveMap,x
    jsr ReadDataField
    bcs Bad
    dec SectorsLeft
    bne NextSector
    clc
    rts

    ;; A bad track.
    Bad:
    sec
    rts
.endproc
