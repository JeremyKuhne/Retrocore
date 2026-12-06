; retrocore: style=strict
; COMMODORE 4040 DOS: BAM

.scope Bam continued

;; TODO
;; Also: NXTTS (D4040)
.proc AllocateNext
    jsr Files::GetBufferBlock
    lda #3
    sta Temporary

    ;; TODO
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

    ;; TODO
    ;; Also: NXT1 (D4040)
    Search2:
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    bne NextSector
    lda Track
    cmp #18
    beq DiskFull
    bcc Downward
    inc Track
    lda Track
    cmp #TrackLimit
    bne Search2
    lda #17
    sta Track
    lda #0
    sta Sector
    dec Temporary
    bne Search2

    ;; TODO
    ;; Also: NXTERR (D4040)
    DiskFull:
    lda #ERROR_DISK_FULL
    jmp Commands::Fail

    ;; TODO
    ;; Also: NXT2 (D4040)
    Downward:
    dec Track
    bne Search2
    lda #19
    sta Track
    lda #0
    sta Sector
    dec Temporary
    bne Search2
    beq DiskFull

    ;; TODO
    ;; Also: FNDNXT (D4040)
    NextSector:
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

    ;; TODO
    ;; Also: FNDN3 (D4040)
    TbdFndn3:
    lda #0
    sta Sector

    ;; TODO
    ;; Also: FNDN0 (D4040)
    FindSector:
    jsr LoadTrack

    ;; TODO
    ;; Also: FNDN1 (D4040)
    Use:
    jsr LoadTrack::ShiftOnce
    bcs FromStart
    dec JobCommand
    bpl TbdFndn5
    lda #ERROR_DIRECTORY
    jmp Errors::Abort

    ;; TODO
    ;; Also: FNDN5 (D4040)
    TbdFndn5:
    lda Sector
    inc Sector
    cmp LastSector
    bne Use
    beq TbdFndn3

    ;; TODO
    ;; Also: FNDN2 (D4040)
    FromStart:
    jmp MarkUsed
.endproc

;; TODO
;; Also: INTTS (D4040)
.proc AllocateFirst
    lda #17
    sta Track
    jsr SetPointer

    ;; TODO
    ;; Also: LOOP (D4040)
    TbdLoop:
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    bne FindSector
    lda #36
    sec
    sbc Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    bne FindSector
    dec Track
    bne TbdLoop
    lda #ERROR_DISK_FULL
    jmp Commands::Fail

    ;; TODO
    ;; Also: FNDSEC (D4040)
    FindSector:
    tya
    lsr a
    lsr a
    sta Track
    lda #0
    sta Sector
    jsr LoadTrack

    ;; TODO
    ;; Also: FND1 (D4040)
    TbdFnd1:
    jsr LoadTrack::ShiftOnce
    bcs TbdFnd3
    inc Sector
    bne TbdFnd1
    lda #ERROR_DIRECTORY
    jmp Errors::Abort

    ;; TODO
    ;; Also: FND3 (D4040)
    TbdFnd3:
    jmp MarkUsed
.endproc

;; TODO
;; Also: SETBMP (D4040)
.proc SetPointer
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1
    lda #0
    sta BamPointer
    rts
.endproc

;; TODO
;; Also: AVAIL (D4040)
.proc LoadTrack
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    sta Temporary + 3
    ldx #2

    ;; TODO
    ;; Also: AV1 (D4040)
    TbdAv1:
    iny
    lda (BamPointer),y
    sta Temporary,x
    dex
    bpl TbdAv1
    jsr CheckTrackCount
    ldy Sector
    beq TbdAv4
    bne TbdAv3

    ;; TODO
    ;; Also: AV2 (D4040)
    ShiftOnce:
    ldy #1

    ;; TODO
    ;; Also: AV3 (D4040)
    TbdAv3:
    ror Temporary
    ror Temporary + 1
    ror Temporary + 2
    dey
    bne TbdAv3

    ;; TODO
    ;; Also: AV4 (D4040)
    TbdAv4:
    rts
.endproc

;; TODO
;; Also: AVCK (D4040)
.proc CheckTrackCount
    ldx #0
    ldy #3
    bne TbdAvck5

    ;; TODO
    ;; Also: AVCK3 (D4040)
    TbdAvck3:
    inx

    ;; TODO
    ;; Also: AVCK4 (D4040)
    TbdAvck4:
    lsr a
    bcs TbdAvck3
    bne TbdAvck4

    ;; TODO
    ;; Also: AVCK5 (D4040)
    TbdAvck5:
    lda Temporary - 1,y
    dey
    bpl TbdAvck4
    cpx Temporary + 3
    beq TbdAvck6
    lda #ERROR_DIRECTORY
    ldy #0
    jmp Errors::Abort

    ;; TODO
    ;; Also: AVCK6 (D4040)
    TbdAvck6:
    rts
.endproc

.endscope

;; TODO
;; Also: MAXSEC (D4040)
.proc SectorsOnTrack
    ldx #4

    ;; TODO
    ;; Also: MAX1 (D4040)
    Zone:
    cmp ZoneLimits - 1,x
    dex
    bcs Zone
    lda SectorsPerTrack,x
    rts
.endproc

;; TODO
;; Also: TRKNUM (D4040)
ZoneLimits:
    .byte 36, 31, 25, 18
