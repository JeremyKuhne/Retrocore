; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: ALLOCATING BLOCKS IN THE BAM ($E47C-$E5BC)

.scope Bam continued

;; TODO
.proc AllocateNext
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
    L_E491:  ; 4040: Search
        ldx DriveNumber
        lda BamPages,x
        sta BamPointer + 1
        lda #$00
        sta BamPointer
    L_E49C:  ; 4040: TestTrack
        lda Track
        asl a
        asl a
        tay
        lda (BamPointer),y
        bne L_E4D8
        lda Track
        cmp #Directory::DIRECTORY_TRACK
        beq L_E4C1
        bcc L_E4C6
        inc Track
        lda Track
        cmp #TRACK_LIMIT
        bne L_E49C
        lda #Directory::DIRECTORY_TRACK - 1
        sta Track
        lda #$00
        sta Sector
        dec Temporary
        bne L_E49C
    L_E4C1:  ; 4040: DiskFull
        lda #ERROR_DISK_FULL
        jmp Commands::Fail
    L_E4C6:  ; 4040: Downward
        dec Track
        bne L_E49C
        lda #Directory::DIRECTORY_TRACK + 1
        sta Track
        lda #$00
        sta Sector
        dec Temporary
        bne L_E49C
        beq L_E4C1
    L_E4D8:  ; 4040: TrackHasRoom
        lda Sector
        clc
        adc SectorInterleave
        sta Sector
        lda Track
        jsr SectorsOnTrack
        sta LastSector
        sta JobCommand
        cmp Sector
        bcs L_E4FD
        sec
        lda Sector
        sbc LastSector
        sta Sector
        beq L_E4FD
        dec Sector
        bne L_E4FD
    L_E4F9:  ; 4040: FromSectorZero
        lda #$00
        sta Sector
    L_E4FD:  ; 4040: FindSector
        jsr LoadTrack
    L_E500:  ; 4040: TestSector
        jsr LoadTrack::L_E587
        bcs L_E518
        dec JobCommand
        bpl L_E50E
        lda #ERROR_DIRECTORY
        jmp Errors::Abort
    L_E50E:
        lda Sector
        inc Sector
        cmp LastSector
        bne L_E500
        beq L_E4F9
    L_E518:  ; 4040: Found
        jmp MarkUsed
.endproc

;; TODO
.proc AllocateFirst
        lda #Directory::DIRECTORY_TRACK - 1
        sta Track
        jsr SetPointer
    L_E522:  ; 4040: TestPair
        lda Track
        asl a
        asl a
        tay
        lda (BamPointer),y
        bne AllocateOnTrack
        lda #TRACK_LIMIT
        sec
        sbc Track
        asl a
        asl a
        tay
        lda (BamPointer),y
        bne AllocateOnTrack
        dec Track
        bne L_E522
        lda #ERROR_DISK_FULL
        jmp Commands::Fail
.endproc

.endscope

;; Each drive's BAM page: $42 for drive 0 (<Drive0Bam>), $43 for drive 1 (<Drive1Bam>).
BamPages:
    .byte >Drive0Bam, >Drive1Bam

.scope Bam continued

;; TODO
.proc AllocateOnTrack
        tya
        lsr a
        lsr a
        sta Track
        lda #$00
        sta Sector
        jsr LoadTrack
    L_E54E:
        jsr LoadTrack::L_E587
        bcs L_E55C
        inc Sector
        bne L_E54E
        lda #ERROR_DIRECTORY
        jmp Errors::Abort
    L_E55C:
        jmp MarkUsed
.endproc

;; TODO
.proc SetPointer
        ldx DriveNumber
        lda BamPages,x
        sta BamPointer + 1
        lda #$00
        sta BamPointer
        rts
.endproc

;; TODO
.proc LoadTrack
        lda Track
        asl a
        asl a
        tay
        lda (BamPointer),y
        sta Temporary + 3
        ldx #$02
    L_E576:  ; 4040: CopyBits
        iny
        lda (BamPointer),y
        sta Temporary,x
        dex
        bpl L_E576
        jsr CheckTrackCount
        ldy Sector
        beq L_E592
        bne L_E589
    L_E587:  ; 4040: ShiftOnce
        ldy #$01
    L_E589:  ; 4040: Shift
        ror Temporary
        ror Temporary + 1
        ror Temporary + 2
        dey
        bne L_E589
    L_E592:  ; 4040: Done
        rts
.endproc

;; TODO
.proc CheckTrackCount
        ldx #$00
        ldy #$03
        bne L_E59F
    L_E599:  ; 4040: CountBit
        inx
    L_E59A:  ; 4040: NextBit
        lsr a
        bcs L_E599
        bne L_E59A
    L_E59F:  ; 4040: NextByte
        lda a:Temporary - 1,y
        dey
        bpl L_E59A
        cpx Temporary + 3
        beq L_E5B0
        lda #ERROR_DIRECTORY
        ldy #$00
        jmp Errors::Abort
    L_E5B0:  ; 4040: Done
        rts
.endproc

.endscope

;; TODO
.proc SectorsOnTrack
        ldx #$04
    L_E5B3:  ; 4040: Zone
        cmp ZoneLimits - 1,x
        dex
        bcs L_E5B3
        lda SectorsPerTrack,x
    L_E5BC:
        rts
.endproc
