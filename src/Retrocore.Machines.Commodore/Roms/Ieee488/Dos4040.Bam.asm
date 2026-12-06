; retrocore: style=strict
; COMMODORE 4040 DOS: BAM

.scope Bam continued

;; TODO NXTTS
;; Also: NXTTS (D4040)
.proc AllocateNext
    jsr Files::GetBufferBlock
    lda #3
    sta Temporary

    ;; TODO NXTDS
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

    ;; TODO NXT1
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

    ;; TODO NXTERR
    ;; Also: NXTERR (D4040)
    DiskFull:
    lda #ERROR_DISK_FULL
    jmp Commands::Fail

    ;; TODO NXT2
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

    ;; TODO FNDNXT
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

    ;; TODO FNDN3
    ;; Also: FNDN3 (D4040)
    TbdFndn3:
    lda #0
    sta Sector

    ;; TODO FNDN0
    ;; Also: FNDN0 (D4040)
    FindSector:
    jsr LoadTrack

    ;; TODO FNDN1
    ;; Also: FNDN1 (D4040)
    Use:
    jsr LoadTrack::ShiftOnce
    bcs FromStart
    dec JobCommand
    bpl TbdFndn5
    lda #ERROR_DIRECTORY
    jmp Errors::Abort

    ;; TODO FNDN5
    ;; Also: FNDN5 (D4040)
    TbdFndn5:
    lda Sector
    inc Sector
    cmp LastSector
    bne Use
    beq TbdFndn3

    ;; TODO FNDN2
    ;; Also: FNDN2 (D4040)
    FromStart:
    jmp MarkUsed
.endproc

;; TODO INTTS
;; Also: INTTS (D4040)
.proc AllocateFirst
    lda #17
    sta Track
    jsr SetPointer

    ;; TODO LOOP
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

    ;; TODO FNDSEC
    ;; Also: FNDSEC (D4040)
    FindSector:
    tya
    lsr a
    lsr a
    sta Track
    lda #0
    sta Sector
    jsr LoadTrack

    ;; TODO FND1
    ;; Also: FND1 (D4040)
    TbdFnd1:
    jsr LoadTrack::ShiftOnce
    bcs TbdFnd3
    inc Sector
    bne TbdFnd1
    lda #ERROR_DIRECTORY
    jmp Errors::Abort

    ;; TODO FND3
    ;; Also: FND3 (D4040)
    TbdFnd3:
    jmp MarkUsed
.endproc

;; TODO SETBMP
;; Also: SETBMP (D4040)
.proc SetPointer
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1
    lda #0
    sta BamPointer
    rts
.endproc

;; TODO AVAIL
;; Also: AVAIL (D4040)
.proc LoadTrack
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    sta Temporary + 3
    ldx #2

    ;; TODO AV1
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

    ;; TODO AV2
    ;; Also: AV2 (D4040)
    ShiftOnce:
    ldy #1

    ;; TODO AV3
    ;; Also: AV3 (D4040)
    TbdAv3:
    ror Temporary
    ror Temporary + 1
    ror Temporary + 2
    dey
    bne TbdAv3

    ;; TODO AV4
    ;; Also: AV4 (D4040)
    TbdAv4:
    rts
.endproc

;; TODO AVCK
;; Also: AVCK (D4040)
.proc CheckTrackCount
    ldx #0
    ldy #3
    bne TbdAvck5 ; (branch)

    ;; TODO AVCK3
    ;; Also: AVCK3 (D4040)
    TbdAvck3:
    inx

    ;; TODO AVCK4
    ;; Also: AVCK4 (D4040)
    TbdAvck4:
    lsr a
    bcs TbdAvck3
    bne TbdAvck4

    ;; TODO AVCK5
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

    ;; TODO AVCK6
    ;; Also: AVCK6 (D4040)
    TbdAvck6:
    rts
.endproc

.endscope

;; TODO MAXSEC
;; Also: MAXSEC (D4040)
.proc SectorsOnTrack
    ldx #4

    ;; TODO MAX1
    ;; Also: MAX1 (D4040)
    Zone:
    cmp ZoneLimits - 1,x
    dex
    bcs Zone
    lda SectorsPerTrack,x
    rts
.endproc

;; TODO TRKNUM
;; Also: TRKNUM (D4040)
ZoneLimits:
    .byte 36, 31, 25, 18
