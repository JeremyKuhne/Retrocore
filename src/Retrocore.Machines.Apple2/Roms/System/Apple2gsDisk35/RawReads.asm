; retrocore: style=strict
;; Reading more, or less, than a block, which only ROM 03 has ($5141-$5375 of its bank $FF).
;;
;; Command 12, which only an extended call can give, takes a list of parameters at <RawList>, whose first byte is its
;; size; <RAW_LIST_TRACK> and the names after it are the places in it. It reads whole tracks into the buffer; or the
;; nibbles after a mark; or a sector as it is on the disk. Apple's documents that this source follows do not have it.

;; Command 12: reads tracks, nibbles or a sector as its list says.
;; In: BufferPointer = the buffer
;; In: RawList = the list, 3 bytes
;; Out: carry = set for an error, with <ERROR_BAD_COMMAND> for a call that is not extended,
;;   <ERROR_BAD_CONTROL_PARAMETER> for a list with another size, and <CheckDisk>'s or <ERROR_OFFLINE> or <ERROR_IO>
.proc ReadRaw
    bit a:ExtendedCall
    bvs TestList
    lda #ERROR_BAD_COMMAND
    bra Fail

    ;; Checks the size of the list, the first byte.
    TestList:
    lda [RawList]
    beq BadList
    cmp #RAW_LIST_LEAST
    bcc BadList
    cmp #RAW_LIST_MOST + 1
    bcc TestTracks

    ;; The list has another size.
    BadList:
    lda #ERROR_BAD_CONTROL_PARAMETER
    bra Fail

    ;; Bit 7 is for whole tracks.
    TestTracks:
    ldy #RAW_LIST_FLAGS
    lda [RawList],y
    bpl OneTrack
    ldy #RAW_LIST_TRACK
    lda [RawList],y
    sta a:Sector
    ldy #RAW_LIST_COUNT
    lda [RawList],y
    sta a:TracksLeft
    brl ReadTracks

    ;; Moves the head to the track. A track past the last is the last.
    OneTrack:
    clc
    jsr CheckDisk
    bcs Fail
    lda #3
    sta a:FieldTries
    jsr StartMotor
    ldy #RAW_LIST_TRACK
    lda [RawList],y
    lsr a
    stz a:Side
    ror a:Side
    cmp #TRACKS
    bcc Move
    lda #TRACKS - 1

    ;; Moves the head, and waits for the disk.
    Move:
    sta a:Track
    jsr MoveHead
    jsr WaitReady
    bcc Read
    lda #ERROR_OFFLINE

    ;; Ends with the error in A.
    Fail:
    brl SetError

    ;; Reads nibbles, or the sector that the list names.
    Read:
    jsr SelectHead
    ldy #RAW_LIST_SECTOR
    lda [RawList],y
    bne Sector1
    lda [RawList]
    cmp #RAW_LIST_MARK + 1
    bcc BadList
    jsr ReadNibbles
    bra TestResult

    ;; A sector.
    Sector1:
    jsr ReadRawSector

    ;; Any error is <ERROR_IO>, also <ERROR_BAD_CONTROL_PARAMETER> from <ReadRawSector>.
    TestResult:
    bcc Good
    lda #ERROR_IO
    bra Fail

    ;; No error.
    Good:
    stz a:ErrorCode
    clc
    rts
.endproc

;; Reads nibbles as they come, after a mark if the list has one. It looks at 2,000 nibbles for the mark.
;; In: RawList = the list, with <RAW_LIST_COUNT>, <RAW_LIST_MARK_LAST> and <RAW_LIST_MARK>
;; Out: carry = set when the mark is not there, with <DISK_ERROR_NO_RAW_MARK> in <DiskErrors>
.proc ReadNibbles
    ldy #RAW_LIST_MARK_LAST
    lda [RawList],y
    tax
    clc
    adc #RAW_LIST_MARK + 1
    sta RawMarkEnd
    txa
    beq StoreHasMark
    lda #$80

    ;; Bit 7 is for a mark: 0 is none, so a mark of one byte cannot be had.
    StoreHasMark:
    sta RawHasMark
    ldy #RAW_LIST_COUNT + 1
    lda [RawList],y
    sta RawCount + 1
    dey
    lda [RawList],y
    sta RawCount
    lda #7
    sta SearchPages
    ldx #208
    bit RawHasMark
    bpl ReadAll

    ;; Starts the mark again.
    Again:
    ldy #RAW_LIST_MARK

    ;; Looks at another nibble while there is a try left.
    NextNibble:
    dex
    bne WaitMark
    dec SearchPages
    bmi NoMark

    ;; Waits for a nibble.
    WaitMark:
    lda Iwm::DataLatch
    bpl WaitMark
    cmp [RawList],y
    bne Again
    iny
    cpy RawMarkEnd
    bcc NextNibble

    ;; Reads the nibbles.
    ReadAll:
    rep #%00010000
    .i16
    ldx RawCount
    ldy #0

    ;; The next nibble.
    NextRaw:
    lda Iwm::DataLatch
    bpl NextRaw
    sta [BufferPointer],y
    iny
    dex
    bne NextRaw
    sep #%00010000
    .i8
    clc
    rts

    ;; The mark is not there.
    NoMark:
    lda #DISK_ERROR_NO_RAW_MARK
    tsb a:DiskErrors
    sec
    rts
.endproc

;; Reads a sector as it is on the disk: its address mark, the nibbles of the track and the sector, and those after them;
;; or it was to. Only the first byte of the mark is compared, so the nibbles after it are the mark's others. A
;; <RAW_LIST_SECTOR> of 1 thus finds an address field, and 12 a data field, and the buffer gets the address mark, last
;; byte first, the mark's second and third nibbles, and the nibbles of the field.
;;
;; It looks at about 10,000 nibbles for each mark, and at <SectorTries> other marks at most. Only <ReadTracks> sets that
;; count: this uses what its last call left.
;; In: RawList = the list, with <RAW_LIST_COUNT> and <RAW_LIST_SECTOR>
;; Out: carry = set for an error, with <DISK_ERROR_BAD_ADDRESS> in <DiskErrors>, or for a count under 5
.proc ReadRawSector
    ldy #RAW_LIST_COUNT
    rep #%00100000
    .a16
    lda [RawList],y
    sec
    sbc #RAW_SECTOR_START
    sta RawCount
    sep #%00100000
    .a8
    bpl Search
    lda #ERROR_BAD_CONTROL_PARAMETER
    brl SetError

    ;; Looks for the sector.
    Search:
    stz SectorsPassed

    ;; Looks for the next mark.
    NextMark:
    lda #39
    sta SearchPages
    ldy #16

    ;; Another nibble was not the mark's.
    Again:
    ldx #MARK_SIZE - 1
    dey
    bne WaitMark
    dec SearchPages
    bmi NoSector

    ;; Waits for a nibble, and compares it with the mark's first byte, which is the table's last.
    WaitMark:
    lda Iwm::DataLatch
    bpl WaitMark
    cmp a:AddressMark,x
    bne Again

    ; This was to go on with the mark's other two bytes, which <ReadAddressDefault> does with DEX and BPL.
    ldy #3

    ;; What was to be the track.
    WaitTrack:
    lda Iwm::DataLatch
    bpl WaitTrack
    sta [BufferPointer],y

    ;; What was to be the sector, which the list has with 1 added.
    WaitSector:
    ldx Iwm::DataLatch
    bpl WaitSector
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    iny
    inc a
    cmp [RawList],y
    beq Found
    inc SectorsPassed
    lda SectorsPassed
    cmp a:SectorTries
    bcc NextMark

    ;; No try is left.
    NoSector:
    lda #DISK_ERROR_BAD_ADDRESS
    tsb a:DiskErrors
    sec
    rts

    ;; Keeps the nibble, and reads the others.
    Found:
    txa
    sta [BufferPointer],y
    rep #%00010000
    .i16
    ldx RawCount

    ;; The next nibble.
    NextRaw:
    lda Iwm::DataLatch
    bpl NextRaw
    iny
    sta [BufferPointer],y
    dex
    bne NextRaw
    sep #%00010000
    .i8

    ; The mark goes before them, last byte first.
    ldx #MARK_SIZE - 1
    txy

    ;; The next byte.
    CopyMark:
    lda a:AddressMark,x
    sta [BufferPointer],y
    dey
    dex
    bpl CopyMark
    clc
    rts
.endproc

;; Reads whole sides of tracks into the buffer, each sector at its place, in the order that they come by. Each side
;; gets two tries for each sector, and the head two for the track.
;; In: BufferPointer = the buffer, at the start of a page: the low byte stays as it is for every sector
;; In: Sector = the first track, times 2, and the side
;; In: TracksLeft = the count of sides to read, 0 for 256
;; Out: carry = set for an error, with <ERROR_IO>, <ERROR_BAD_CONTROL_PARAMETER> for a buffer that goes past its bank,
;;   <CheckDisk>'s or <IdentifyDisk>'s
;;
;; A disk that stops turning gives <DISK_ERROR_BAD_ADDRESS> for the error, as in <TransferBlock>.
.proc ReadTracks
    clc
    jsr CheckDisk
    bcs KeepError
    bpl Start
    jsr IdentifyDisk
    bcc Start

    ;; Keeps the error in A.
    KeepError:
    sta a:ErrorCode
    rts

    ;; Keeps the buffer's page, which the reads change.
    Start:
    lda BufferPointer + 1
    sta SavedBufferPage

    ;; The next side, up to the disk's last.
    NextSide:
    lda a:Sector
    cmp #TRACKS * 2
    bcs Failed
    stz a:Side
    lsr a
    sta a:Track
    ror a:Side
    ldx a:Drive
    lda a:Track
    jsr CountSectors::FromTrack
    sta a:TrackSectors
    tay
    sta a:FieldTries
    asl a
    inc a
    sta a:SectorTries
    lda #2
    sta a:SeekTries

    ; Every sector is still to come: its place in the map is not 0.
    lda #$80

    ;; The next sector's place.
    MarkSector:
    dey
    sta InterleaveMap,y
    bne MarkSector
    lda BufferPointer + 1
    sta TrackPage
    jsr StartMotor

    ;; Moves the head.
    Move:
    jsr MoveHead
    bcc NextField
    bra SeekAgain

    ;; The head is on another track, which it keeps.
    WrongTrack:
    ldx a:Drive
    sta a:HeadTracks,x
    lda #DISK_ERROR_WRONG_TRACK
    tsb a:DiskErrors

    ;; Another try for the track.
    SeekAgain:
    dec a:SeekTries
    bne Move

    ;; No try is left.
    Failed:
    lda #ERROR_IO

    ;; Ends with the error in A, and the pointer the buffer again.
    Fail:
    ldx SavedBufferPage
    stx BufferPointer + 1
    brl SetError

    ;; Another try for a sector.
    FieldAgain:
    dec a:SectorTries
    beq Failed

    ;; Reads an address field.
    NextField:
    jsr ReadAddressField
    bcc CheckTrack
    bit SearchPages
    bpl FieldAgain
    bvc Fail
    bra Failed

    ;; Compares the track, whose bit 6 is bit 0 of the side.
    CheckTrack:
    lda a:FieldSide
    lsr a
    lda a:FieldTrack
    bcc CompareTrack
    ora #$40

    ;; Compares it, then the side.
    CompareTrack:
    cmp a:Track
    bne WrongTrack
    lda #FIELD_SECOND_SIDE
    and a:FieldSide
    asl a
    asl a
    eor a:Side
    bmi FieldAgain

    ; A sector that was read has 0 in the map.
    ldx a:FieldSector
    lda InterleaveMap,x
    beq FieldAgain
    txa
    asl a
    adc TrackPage
    sta BufferPointer + 1
    lda #$FF
    sta a:DirectRead
    jsr ReadDataField
    bcs FieldAgain
    ldx a:FieldSector
    stz InterleaveMap,x
    dec a:FieldTries
    bne FieldAgain
    dec a:TracksLeft
    beq Good
    inc a:Sector

    ; The next side goes after this one.
    lda a:TrackSectors
    asl a
    clc
    adc TrackPage
    sta BufferPointer + 1
    bcs PastBank
    brl NextSide

    ;; The buffer goes past its bank.
    PastBank:
    lda #ERROR_BAD_CONTROL_PARAMETER
    bra Fail

    ;; No error. The pointer is the buffer again.
    Good:
    ldx SavedBufferPage
    stx BufferPointer + 1
    clc
    rts
.endproc
