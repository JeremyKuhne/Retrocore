; retrocore: style=strict
;; Where a block is on the disk ($5FE6-$60C0).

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
    sec
    sta a:Zone
    lda #MOST_SECTORS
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
