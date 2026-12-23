; retrocore: style=strict
;; What a disk is, and where a block is on it ($5FE6-$60C0).

.if ROM_VERSION = 3
;; Forgets a drive's disk: there is none. Falls into <ForgetKind>.
;; In: X = the drive
;; Out: DriveStates = <STATE_NO_DISK>, with the bits for protection and a switch as they were, and no kind
;; Keeps: X, Y
.proc ForgetDisk
    lda #STATE_NO_DISK
    ora a:DriveStates,x
    sta a:DriveStates,x
.endproc

;; Forgets what a drive's disk is, since it may be another one: its sides, its kind, and that its motor was on. The
;; track of the head is not known either.
;; In: X = the drive
;; Out: HeadTracks = $FF for the drive
;; Keeps: X, Y
.proc ForgetKind
    lda a:DriveSides,x
    and #<(~(TWO_SIDES | DISK_STARTED))
    sta a:DriveSides,x
    lda #$FF
    sta a:HeadTracks,x
    lda a:DriveStates,x
    and #<(~STATE_KIND)
    sta a:DriveStates,x
    rts
.endproc

;; Makes <DriveSides> say what the disk's kind does: one side for <KIND_ONE_SIDE>, and two for any other. Falls into
;; <LocateBlock>.
;; In: Drive = the drive
;; Out: X = the drive
.proc SetDiskSides
    ldx a:Drive
    lda a:DriveStates,x
    and #STATE_KIND
    tay
    lda a:DriveSides,x
    cpy #KIND_ONE_SIDE
    bne TwoSides
    and #<(~TWO_SIDES)
    bra Store

    ;; Two sides.
    TwoSides:
    ora #TWO_SIDES

    ;; Keeps the sides.
    Store:
    sta a:DriveSides,x
.endproc

;; Finds a block's place on the disk.
;; In: BlockNumber = the block
;; In: X = the drive, whose <DriveSides> says how many sides the disk has
;; Out: Track, Side, Sector = the place
.proc LocateBlock
    lda BlockNumber
    and #63
    sta a:Sector

    ; Divides the block's number by 64: its high byte and two bits of the low one.
    lda BlockNumber
    sta BlockBits
    lda BlockNumber + 1
    rol BlockBits
    rol a
    rol BlockBits
    rol a
    bit a:DriveSides,x
    bpl Look
    clc
    adc #TwoSidedTracks - OneSidedTracks

    ;; Looks up where the 64 blocks start, for the disk's sides.
    Look:
    tax
    lda l:FIRMWARE_BANK + OneSidedSectors,x
    pha
    lda l:FIRMWARE_BANK + OneSidedTracks,x
    tay
    pla
    ldx a:Drive
    clc
    adc a:Sector

    ;; Goes on by a track while the sector is past its end.
    NextTrack:
    pha
    jsr CountSectors
    sta SectorsHere
    pla
    cmp SectorsHere
    bcc Found
    iny
    sbc SectorsHere
    bra NextTrack

    ;; The place is known. On a disk with two sides, its bit 0 is the side.
    Found:
    sty a:Track
    sta a:Sector
    bit a:DriveSides,x
    bpl StoreSide
    lsr a:Track

    ;; The carry is the side: clear for a disk with one.
    StoreSide:
    ror a:Side
    lda a:Sector
    rts
.endproc
.else
;; Finds a block's place on the disk.
;; In: BlockNumber = the block
;; In: Drive = the drive, whose <DriveSides> says how many sides the disk has
;; Out: Track, Side, Sector = the place
.proc LocateBlock
    lda BlockNumber
    and #63
    sta a:Sector
    lda BlockNumber
    ldx #6

    ;; Divides the block's number by 64.
    Divide:
    lsr BlockNumber + 1
    ror a
    dex
    bne Divide
    ldx a:Drive
    bit a:DriveSides,x
    bpl Look
    clc
    adc #TwoSidedTracks - OneSidedTracks

    ;; Looks up where the 64 blocks start, for the disk's sides.
    Look:
    phx
    tax
    lda l:FIRMWARE_BANK + OneSidedSectors,x
    pha
    lda l:FIRMWARE_BANK + OneSidedTracks,x
    tay
    pla
    plx
    clc
    ldx a:Drive
    adc a:Sector

    ;; Goes on by a track while the sector is past its end.
    NextTrack:
    pha
    jsr CountSectors
    sta SectorsHere
    pla
    cmp SectorsHere
    bcc Found
    iny
    sbc SectorsHere
    jmp NextTrack

    ;; The place is known. On a disk with two sides, its bit 0 is the side.
    Found:
    sty a:Track
    sta a:Sector
    bit a:DriveSides,x
    bpl StoreSide
    lsr a:Track

    ;; The carry is the side: clear for a disk with one.
    StoreSide:
    ror a:Side
    rts
.endproc
.endif

;; Gives the sectors on a track.
;; In: X = the drive
;; In: Y = the track, or the side of a track on a disk with two sides
;; Out: A = the count, 12 on the outer 16 tracks and 1 less for each 16 further in
;; Keeps: X, Y
.proc CountSectors
    tya
    bit a:DriveSides,x
    bpl FromTrack
    lsr a

    ;; Gives the sectors on the track in A.
    FromTrack:
    lsr a
    lsr a
    lsr a
    lsr a
.if ROM_VERSION != 3
    sec
.endif
    sta a:Zone
    lda #MOST_SECTORS
.if ROM_VERSION = 3
    sec
.endif
    sbc a:Zone

    ;; The count is in A.
    Return:
    rts
.endproc

;; The track where each 64 blocks start, on a disk with one side.
OneSidedTracks:
    .byte $00, $05, $0A, $10, $15, $1B, $21, $28, $2E, $35, $3C, $44, $4C

;; The side of a track where each 64 blocks start, on a disk with two: the track times 2, and the side.
TwoSidedTracks:
    .byte $00, $05, $0A, $10, $15, $1A, $20, $25, $2B, $31, $37, $3D, $43
    .byte $49, $50, $56, $5C, $63, $6A, $71, $78, $80, $88, $90, $98

;; The sector where each 64 blocks start, on a disk with one side.
OneSidedSectors:
    .byte $00, $04, $08, $00, $09, $07, $06, $00, $04, $03, $04, $00, $00

;; The sector where each 64 blocks start, on a disk with two.
TwoSidedSectors:
    .byte $00, $04, $08, $00, $04, $08, $00, $09, $07, $05, $03, $01, $02
    .byte $06, $00, $04, $08, $05, $06, $07, $08, $00, $00, $00, $00
.assert TwoSidedSectors - OneSidedSectors = TwoSidedTracks - OneSidedTracks, "One index does for both tables."

.if ROM_VERSION = 3
;; Checks a block's number against <KindBlocks> for the disk's kind.
;; In: BlockNumber = the block
;; Out: carry = set for an error, with <ERROR_BAD_BLOCK>
.proc CheckBlock
    ldx a:Drive
    lda a:DriveStates,x
    and #STATE_KIND
    tax
    lda BlockNumber + 2
    ora BlockNumber + 3
    bne Bad
    rep #%00100000
    .a16
    pha
    lda BlockNumber
    cmp l:FIRMWARE_BANK + KindBlocks,x
    pla
    sep #%00100000
    .a8
    bcc CountSectors::Return

    ;; The disk has no such block.
    Bad:
    lda #ERROR_BAD_BLOCK
    brl SetError
.endproc
.else
;; Checks a block's number, against a disk with two sides even when it has one.
;; In: BlockNumber = the block
;; Out: carry = set for an error, with <ERROR_BAD_BLOCK>
.proc CheckBlock
    lda #0
    ldx a:Drive
    bit a:DriveSides,x
    bpl Compare
    inc a

    ;; Compares the number, whose high word must be 0.
    Compare:
    tax
    rep #%00010000
    .i16
    ldx BlockNumber + 2
    bne Bad
    ldx BlockNumber
    cpx #BLOCKS_TWO_SIDES
    sep #%00010000
    .i8
    bcc CountSectors::Return

    ;; The disk has no such block.
    Bad:
    sep #%00010000
    lda #ERROR_BAD_BLOCK
    brl SetError
.endproc

;; The counts of blocks for one side and two, low bytes first. Nothing reads them.
UnusedBlockCounts:
    .lobytes BLOCKS_ONE_SIDE, BLOCKS_TWO_SIDES
    .hibytes BLOCKS_ONE_SIDE, BLOCKS_TWO_SIDES
.endif
