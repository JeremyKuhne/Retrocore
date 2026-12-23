; retrocore: style=strict
;; Format: writing a track of empty sectors, and checking it ($5A33-$5C27).
;;
;; A track is a stream of nibbles that never stops: while the bytes after a sector go out, the next one's number is put
;; in <SectorImage>. ROM 03 keeps the image as three runs, so that most of a sector is one nibble that it repeats, and
;; sees when it was late with a byte.

;; SmartPort's `Format`, through its hook: normally <FormatDisk>.
.proc FormatCommand
    jml FormatHook
.endproc

.if ROM_VERSION = 3
;; Writes every track of the disk and checks each, in up to 10 tries, then reads the disk's kind. A disk that fails is
;; ejected.
;; In: FormatSides = $80 for two sides, 0 for one
;; In: Interleave = the places from one sector to the next
;; Out: carry = set for an error
;; Out: FormatSides, Interleave = as <ResetFormat> leaves them, when an option was chosen and the format went well
.proc FormatDisk
    lda #DRIVE_CLEAR_SWITCHED
    jsr SendCommand
    sec
    jsr CheckDisk
    bcc Start
    sta a:ErrorCode
    rts

    ;; The disk can be written.
    Start:
    jsr StartMotor
    jsr FindTrack0
    bcs Failed
    stz a:Track
    stz a:Side

    ;; The next side, or a track of a disk with one.
    NextSide:
    lda #TRACK_TRIES
    sta TriesLeft

    ;; Writes the track and checks it. A disk that does not turn gets no other try.
    TryTrack:
    jsr WriteTrack
    bcs Failed
    jsr VerifyTrack
    bcc TrackGood
    dec TriesLeft
    beq Failed
    lda a:ErrorCode
    cmp #ERROR_OFFLINE
    bne TryTrack
    bra EjectBad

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
    ldx a:Drive
    jsr TakeBackFormat
    clc

    ; A disk that does not read now is ejected. The error is in A, and not in <ErrorCode> unless
    ; the disk does not turn.
    jsr IdentifyDisk
    bcs EjectBad
    clc
    rts

    ;; The disk has a bad track, or the drive finds no track 0.
    Failed:
    lda #ERROR_IO
    sta a:ErrorCode

    ;; Ejects the disk.
    EjectBad:
    jsr Eject
    sec

    ;; The carry says if there is an error.
    Return:
    rts
.endproc
.else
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
.endif

;; Writes a track of empty sectors, through its hook: normally <WriteTrackDefault>.
.proc WriteTrack
    jml WriteTrackHook
.endproc

;; Writes one side of a track: 200 groups of sync bytes, then each sector whole from <SectorImage>, without a stop
;; between them.
;; In: Track, Side = the track and its side
;; Out: carry = clear, or set in ROM 03 for a disk that does not turn or a byte that came too late
;; Out: ErrorInformation = 0 or `ERROR_WRITE_UNDERRUN`, in ROM 03
.proc WriteTrackDefault
    jsr MoveHead
    jsr MakeSectorImage
    jsr MakeInterleave
    jsr WaitReady
.if ROM_VERSION = 3
    bcs FormatDisk::Return
.endif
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
.if ROM_VERSION = 3
    lda #$FF
.endif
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

.if ROM_VERSION = 3
    ;; Writes the sector in <SectorImage>: its first run.
    WriteSector:
    rep #%00010000
    .i16
    sep #%00100000
    ldy #0
    ldx a:ImageFirstCount

    ;; The next byte.
    NextByte:
    lda a:ImageFirstRun,y

    ;; Waits for the IWM.
    WaitByte:
    bit Iwm::DataLatch
    bpl WaitByte
    sta Iwm::LoadLatch
    iny
    dex
    bne NextByte

    ; The second run is one byte many times. Y is past the first run.
    rep #%00100000
    .a16
    lda a:ImageRepeatCount - IMAGE_FIRST_RUN_SIZE,y
    tax
    sep #%00100000
    .a8
    lda a:ImageRepeatByte - IMAGE_FIRST_RUN_SIZE,y

    ;; Waits for the IWM, for each of them.
    WaitRepeat:
    bit Iwm::DataLatch
    bpl WaitRepeat
    sta Iwm::LoadLatch
    dex
    bne WaitRepeat
    rep #%00100000
    .a16
    lda a:ImageLastCount - IMAGE_FIRST_RUN_SIZE,y
    tax
    sep #%00100000
    .a8

    ;; The next byte of the last run.
    NextLast:
    lda a:ImageLastRun - IMAGE_FIRST_RUN_SIZE,y

    ;; Waits for the IWM.
    WaitLast:
    bit Iwm::DataLatch
    bpl WaitLast
    sta Iwm::LoadLatch
    iny
    dex
    bne NextLast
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
    ldy #$FF

    ;; The second $FF.
    WaitSecond:
    bit Iwm::DataLatch
    bpl WaitSecond
    sty Iwm::LoadLatch
    txa
    eor HeaderChecksum
    tax
    lda l:FIRMWARE_BANK + GcrEncode,x
    sta a:ImageChecksum

    ;; The third $FF, then the sector.
    WaitThird:
    bit Iwm::DataLatch
    bpl WaitThird
    sty Iwm::LoadLatch
    brl WriteSector

    ;; The track is written. Bit 6 is clear already if the IWM ran out of bytes on the way.
    Done:
    bit Iwm::DataLatch
    php

    ;; Waits until the IWM has written everything.
    Drain:
    bit Iwm::DataLatch
    bvs Drain
    lda Iwm::ReadMode
    lda Iwm::DataLatch
    plp
    sec
    lda #ERROR_WRITE_UNDERRUN
    bvc KeepResult
    lda #0
    clc

    ;; Keeps the error, or 0.
    KeepResult:
    sta a:ErrorInformation
    rts
.else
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
.endif
.endproc

.if ROM_VERSION = 3
;; Puts an empty sector in <SectorImage>, first byte first: 13 groups of sync bytes, the marks that <Marks> has with the
;; places of the address field, 703 nibbles of 0 as one with its count, and the data field's end.
.proc MakeSectorImage
    lda #IMAGE_FIRST_RUN_SIZE
    sta a:ImageFirstCount
    stz a:ImageFirstCount + 1
    ldx #0

    ;; The next group of sync bytes.
    NextGroup:
    ldy #SYNC_BYTES - 1

    ;; The next sync byte.
    NextSync:
    lda a:SyncBytes,y
    sta a:ImageSync,x
    inx
    cpx #SECTOR_SYNC_BYTES
    bcs PutMarks
    dey
    bpl NextSync
    bra NextGroup

    ;; The marks, which <Marks> has last byte first.
    PutMarks:
    ldx #MARKS_SIZE - 1
    ldy #0

    ;; The next byte.
    CopyMarks:
    lda a:Marks,x
    sta a:ImageMarks,y
    iny
    dex
    bpl CopyMarks
    lda #<EMPTY_NIBBLES
    sta a:ImageRepeatCount
    lda #>EMPTY_NIBBLES
    sta a:ImageRepeatCount + 1
    lda #ENCODED_ZERO
    sta a:ImageRepeatByte
    lda #EPILOGUE_SIZE - 1
    sta a:ImageLastCount
    lda #0
    sta a:ImageLastCount + 1
    ldx #EPILOGUE_SIZE - 1
    ldy #0

    ;; The next byte of the data field's end.
    CopyEnd:
    lda a:Epilogue,x
    sta a:ImageLastRun,y
    iny
    dex
    bpl CopyEnd
    rts
.endproc
.else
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
.endif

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
.if ROM_VERSION = 3
    tya
    sta InterleaveMap,x
.else
    sty InterleaveMap,x
.endif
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
.if ROM_VERSION = 3
    stz a:DirectRead
.endif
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
