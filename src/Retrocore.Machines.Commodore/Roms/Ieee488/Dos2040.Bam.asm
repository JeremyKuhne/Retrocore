; retrocore: style=strict

L_E47C:  ; 4040 $D6B0 Bam::AllocateNext
    jsr L_E89D
    asl a
    asl a
    asl a
    tax
    lda $1023,x  ; 4040: JobHeaders
    sta $81  ; 4040: Track
    lda $1024,x  ; 4040: JobHeaders
    sta $82  ; 4040: Sector
    lda #$02
    sta $2A  ; 4040: Temporary
L_E491:  ; 4040 $D6B7 Bam::AllocateNext::Search
    ldx $80  ; 4040: DriveNumber
    lda L_E540,x  ; 4040: BamPages
    sta $29  ; 4040: BamPointer
    lda #$00
    sta $28  ; 4040: BamPointer
L_E49C:  ; 4040 $D6C2 Bam::AllocateNext::TestTrack
    lda $81  ; 4040: Track
    asl a
    asl a
    tay
    lda ($28),y  ; 4040: BamPointer
    bne L_E4D8
    lda $81  ; 4040: Track
    cmp #$12
    beq L_E4C1
    bcc L_E4C6
    inc $81  ; 4040: Track
    lda $81  ; 4040: Track
    cmp #$24  ; 4040: TRACK_LIMIT
    bne L_E49C
    lda #$11
    sta $81  ; 4040: Track
    lda #$00
    sta $82  ; 4040: Sector
    dec $2A  ; 4040: Temporary
    bne L_E49C
L_E4C1:  ; 4040 $D6E7 Bam::AllocateNext::DiskFull
    lda #$72  ; 4040: ERROR_DISK_FULL
    jmp L_F090
L_E4C6:  ; 4040 $D6EC Bam::AllocateNext::Downward
    dec $81  ; 4040: Track
    bne L_E49C
    lda #$13
    sta $81  ; 4040: Track
    lda #$00
    sta $82  ; 4040: Sector
    dec $2A  ; 4040: Temporary
    bne L_E49C
    beq L_E4C1
L_E4D8:  ; 4040 $D6FE Bam::AllocateNext::TrackHasRoom
    lda $82  ; 4040: Sector
    clc
    adc $92
    sta $82
    lda $81
    jsr L_E5B1
    sta $8A
    sta $89
    cmp $82
    bcs L_E4FD
    sec
    lda $82
    sbc $8A
    sta $82  ; 4040: Sector
    beq L_E4FD
    dec $82  ; 4040: Sector
    bne L_E4FD
L_E4F9:  ; 4040 $D723 Bam::AllocateNext::FromSectorZero
    lda #$00
    sta $82  ; 4040: Sector
L_E4FD:  ; 4040 $D727 Bam::AllocateNext::FindSector
    jsr L_E56B
L_E500:  ; 4040 $D72A Bam::AllocateNext::TestSector
    jsr L_E587
    bcs L_E518
    dec $89
    bpl L_E50E
    lda #$71
    jmp L_E6D4
L_E50E:
    lda $82
    inc $82
    cmp $8A
    bne L_E500
    beq L_E4F9
L_E518:  ; 4040 $D744 Bam::AllocateNext::Found
    jmp L_E7A0
L_E51B:  ; 4040 $D747 Bam::AllocateFirst
    lda #$11
    sta $81  ; 4040: Track
    jsr L_E55F
L_E522:  ; 4040 $D74E Bam::AllocateFirst::TestPair
    lda $81  ; 4040: Track
    asl a
    asl a
    tay
    lda ($28),y  ; 4040: BamPointer
    bne L_E542
    lda #$24
    sec
    sbc $81  ; 4040: Track
    asl a
    asl a
    tay
    lda ($28),y  ; 4040: BamPointer
    bne L_E542
    dec $81  ; 4040: Track
    bne L_E522
    lda #$72  ; 4040: ERROR_DISK_FULL
    jmp L_F090
L_E540:
    .byte $42, $43
L_E542:  ; 4040 $D76C Bam::AllocateFirst::FindSector
    tya
    lsr a
    lsr a
    sta $81  ; 4040: Track
    lda #$00
    sta $82  ; 4040: Sector
    jsr L_E56B
L_E54E:  ; 4040 $D778 Bam::AllocateFirst::TestSector
    jsr L_E587
    bcs L_E55C
    inc $82  ; 4040: Sector
    bne L_E54E
    lda #$71  ; 4040: ERROR_DIRECTORY
    jmp L_E6D4
L_E55C:  ; 4040 $D786 Bam::AllocateFirst::Found
    jmp L_E7A0
L_E55F:  ; 4040 $D789 Bam::SetPointer
    ldx $80  ; 4040: DriveNumber
    lda L_E540,x  ; 4040: BamPages
    sta $29  ; 4040: BamPointer
    lda #$00
    sta $28  ; 4040: BamPointer
    rts
L_E56B:  ; 4040 $D795 Bam::LoadTrack
    lda $81  ; 4040: Track
    asl a
    asl a
    tay
    lda ($28),y  ; 4040: BamPointer
    sta $2D  ; 4040: Temporary
    ldx #$02
L_E576:  ; 4040 $D7A0 Bam::LoadTrack::CopyBits
    iny
    lda ($28),y  ; 4040: BamPointer
    sta $2A,x  ; 4040: Temporary
    dex
    bpl L_E576
    jsr L_E593
    ldy $82  ; 4040: Sector
    beq L_E592
    bne L_E589
L_E587:  ; 4040 $D7B1 Bam::LoadTrack::ShiftOnce
    ldy #$01
L_E589:  ; 4040 $D7B3 Bam::LoadTrack::Shift
    ror $2A  ; 4040: Temporary
    ror $2B  ; 4040: Temporary
    ror $2C  ; 4040: Temporary
    dey
    bne L_E589
L_E592:  ; 4040 $D7BC Bam::LoadTrack::Done
    rts
L_E593:  ; 4040 $D7BD Bam::CheckTrackCount
    ldx #$00
    ldy #$03
    bne L_E59F
L_E599:  ; 4040 $D7C3 Bam::CheckTrackCount::CountBit
    inx
L_E59A:  ; 4040 $D7C4 Bam::CheckTrackCount::NextBit
    lsr a
    bcs L_E599
    bne L_E59A
L_E59F:  ; 4040 $D7C9 Bam::CheckTrackCount::NextByte
    lda a:$0029,y  ; 4040: Temporary
    dey
    bpl L_E59A
    cpx $2D  ; 4040: Temporary
    beq L_E5B0
    lda #$71  ; 4040: ERROR_DIRECTORY
    ldy #$00
    jmp L_E6D4
L_E5B0:  ; 4040 $D7DA Bam::CheckTrackCount::Done
    rts
L_E5B1:  ; 4040 $D7DB SectorsOnTrack
    ldx #$04
L_E5B3:  ; 4040 $D7DD SectorsOnTrack::Zone
    cmp L_E5BC,x  ; 4040: ZoneLimits
    dex
    bcs L_E5B3
    lda L_E5C1,x  ; 4040: SectorsPerTrack
L_E5BC:  ; 4040 $D7E6
    rts
