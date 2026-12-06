; retrocore: style=strict

L_E813:  ; 4040 $EC14 Files::AcceptByte::Direct
    lda $87  ; 4040: DataByte
    jsr L_E889
    ldy $83  ; 4040: Channel
    jmp L_ED2E
L_E81D:  ; 4040 $EC1E Files::AcceptByte::ToCommand
    lda #$06  ; 4040: COMMAND_CHANNEL
    sta $83  ; 4040: Channel
    jsr L_EEB0
    cmp #$29
    beq L_E82D
    lda $87  ; 4040: DataByte
    jsr L_E889
L_E82D:  ; 4040 $EC2E Files::AcceptByte::CheckEnd
    lda $88  ; 4040: MoreBytes
    beq L_E832
    rts
L_E832:
    lda $85
    bpl L_E839
    jmp L_F67A
L_E839:
    inc $3A
    rts
L_E83C:
    lda $1003,x
    bmi L_E855
    beq L_E857
    cmp #$01
    beq L_E857
    dec $10A8,x
    bpl L_E84F
    jmp L_E6B3
L_E84F:
    lda $1099,x
    sta $1003,x
L_E855:
    sec
    rts
L_E857:
    clc
    rts
L_E859:
    jsr L_E83C
    bcs L_E859
    rts
L_E85F:
    ldx #$0E
L_E861:
    jsr L_E859
    dex
    bpl L_E861
    rts
L_E868:
    jsr L_E89D
L_E86B:
    tax
    asl a
    asl a
    asl a
    tay
    lda $81  ; 4040: Track
    sta $1023,y  ; 4040: JobHeaders
    lda $82  ; 4040: Sector
    sta $1024,y  ; 4040: JobHeaders
    lda $80  ; 4040: DriveNumber
    asl a
    tax
    lda $8E,x
    sta $1021,y
    lda $8F,x
    sta $1022,y  ; 4040: JobHeaders
    rts
L_E889:  ; 4040 $ECB6 Files::PutByte
    pha
    jsr L_E89D
    bpl L_E895
    pla
    lda #$61  ; 4040: ERROR_FILE_NOT_OPEN
    jmp L_F090
L_E895:  ; 4040 $ECC2 Files::PutByte::IntoBuffer
    asl a
    tax
    pla
    sta ($3D,x)  ; 4040: BufferPositions
    inc $3D,x  ; 4040: BufferPositions
    rts
L_E89D:
    lda $83
    asl a
    tax
    lda $5F,x
    bpl L_E8A7
    lda $60,x
L_E8A7:
    rts
L_E8A8:
    jsr L_F099
    jsr L_E8C1
    lda $CF
    bpl L_E8BE
    jsr L_F212
    jsr L_EF0A
    jsr L_E8C1
    jsr L_F212
L_E8BE:  ; 4040 $ECE1 Commands::Initialize::Done
    jmp L_F075
L_E8C1:
    jsr L_EBCE
    lda $80
    clc
    adc #$0D
    sta $8D
    tax
    lda #$01
    sta $1012,x
    lda $80
    ora #$C0
    jsr L_E908
    lda #$12
    ldx $8D
    sta $1012,x
    lda $80
    ora #$B0
    jsr L_E908
    lda $8D
    tax
    asl a
    asl a
    asl a
    tay
    lda #$00
    sta $1024,y  ; 4040: JobHeaders
    lda $80  ; 4040: DriveNumber
    ora #$80  ; 4040: JOB_READ
    jsr L_E908
    lda $80  ; 4040: DriveNumber
    asl a
    tax
    lda $1021,y  ; 4040: JobHeaders
    sta $8E,x
    lda $1022,y
    sta $8F,x
    rts
L_E908:
    sta $89
L_E90A:
    lda #$0A
    sta $10A8,x
    lda $1012,x
    beq L_E932
    cmp #$24
    bcs L_E932
L_E918:
    lda $89
    sta $1003,x
    sta $1099,x
L_E920:
    lda $1003,x
    bmi L_E920
    cmp #$01
    beq L_E931
    dec $10A8,x
    bne L_E918
    jmp L_E6B3
L_E931:
    rts
L_E932:
    sta $81
    txa
    asl a
    asl a
    asl a
    tax
    lda $1024,x  ; 4040: JobHeaders
    sta $82  ; 4040: Track
    lda #$20
    jmp L_E6D4
L_E943:  ; 4040 $FEAD Relative::AddBlocks::LastBlock
    jsr L_E89D
    jsr L_E868
    jsr L_E96A
    jsr L_E859
    jsr L_E9D4
    sta $81  ; 4040: Track
    jsr L_E9D4
    sta $82  ; 4040: Sector
    lda $81  ; 4040: Track
    bne L_E95E
    rts
L_E95E:  ; 4040 $ED3A Files::StartDoubleRead::ReadNext
    jsr L_E7E3
    jsr L_E868
    jsr L_E96A
    jmp L_E7E3
L_E96A:  ; 4040 $ED46 Files::ReadFileBlock
    lda #$80  ; 4040: JOB_READ
    bne L_E970
L_E96E:  ; 4040 $ED4A Files::WriteFileBlock
    lda #$90  ; 4040: JOB_WRITE
L_E970:
    sta $89
    jsr L_E89D
    tax
    asl a
    asl a
    asl a
    tay
    lda $1023,y
    beq L_E932
    cmp #$24
    bcs L_E932
    sta $1012,x
    lda #$0A
    sta $10A8,x
    lda $1099,x
    and #$01
    ora $89
    sta $1099,x
    sta $1003,x
    txa
    pha
    asl a
    tax
    lda #$00
    sta $3D,x  ; 4040: BufferPositions
    lda $83
    asl a
    tax
    inc $6F,x  ; 4040: ChannelBlocks
    bne L_E9AA
    inc $70,x  ; 4040: ChannelBlocksHigh
L_E9AA:  ; 4040 $ED6B Files::WriteFileBlock::Done
    pla
    tax
    rts
L_E9AD:
    sec
    bcs L_E9B1
L_E9B0:
    clc
L_E9B1:
    php
    lda $84
    cmp #$11
    bcc L_E9BA
    and #$0F
L_E9BA:
    asl a
    plp
    adc #$00
    tax
    lda $10B7,x
    sta $83
    tax
    cmp #$FF
    beq L_E9CA
    rts
L_E9CA:
    sec
    rts
L_E9CC:  ; 4040 $EDB0 Files::BufferIndexes
    jsr L_E89D
    asl a
    tax
    ldy $83  ; 4040: Channel
    rts
L_E9D4:  ; 4040 $EDB8 Files::GetByte
    jsr L_E9CC
    lda a:$00C6,y  ; 4040: ChannelLastByte
    beq L_E9EE
    lda ($3D,x)  ; 4040: BufferPositions
    pha
    lda $3D,x  ; 4040: BufferPositions
    cmp a:$00C6,y  ; 4040: ChannelLastByte
    bne L_E9EA
    lda #$FF  ; 4040: FF
    sta $3D,x  ; 4040: BufferPositions
L_E9EA:  ; 4040 $EDCE Files::GetByte::Next
    pla
    inc $3D,x  ; 4040: BufferPositions
    rts
L_E9EE:  ; 4040 $EDD2 Files::GetByte::NotLastBlock
    lda ($3D,x)  ; 4040: BufferPositions
    inc $3D,x  ; 4040: BufferPositions
    rts
L_E9F3:  ; 4040 $EDD7 Files::ReadByte
    jsr L_E9D4
    bne L_EA29
    sta $87  ; 4040: DataByte
    lda a:$00C6,y  ; 4040: ChannelLastByte
    beq L_EA07
    lda #$80  ; 4040: CHANNEL_TALK_LAST
    sta a:$00BE,y  ; 4040: ChannelStatus
    lda $87  ; 4040: DataByte
    rts
L_EA07:  ; 4040 $EDEB Files::ReadByte::NextBlock
    jsr L_E7E3
    jsr L_E9D4
    cmp #$00
    beq L_EA2A
    sta $81  ; 4040: Track
    jsr L_E9D4
    sta $82  ; 4040: Sector
    jsr L_E7E3
    jsr L_EA66
    jsr L_E868
    jsr L_E96A
    jsr L_E7E3
    lda $87  ; 4040: DataByte
L_EA29:  ; 4040 $EE12 Files::ReadByte::Done
    rts
L_EA2A:  ; 4040 $EE13 Files::ReadByte::LastBlock
    jsr L_E9D4
    ldy $83  ; 4040: Channel
    sta a:$00C6,y  ; 4040: ChannelLastByte
    lda $87  ; 4040: DataByte
    rts
L_EA35:  ; 4040 $EE1E Files::WriteByte
    jsr L_E889
    beq L_EA3B
    rts
L_EA3B:  ; 4040 $EE24 Files::WriteByte::NextBlock
    jsr L_EA66
    jsr L_E47C
    lda $81
    jsr L_E889
    lda $82
    jsr L_E889
    jsr L_E96E
    lda #$02
    jsr L_EE89
    jsr L_E7E3
    jmp L_E868
L_EA59:  ; 4040 $EE47 Files::AdvancePointer
    sta $2A  ; 4040: Temporary
    jsr L_EEB0
    clc
    adc $2A  ; 4040: Temporary
    sta $3D,x  ; 4040: BufferPositions
    sta $93  ; 4040: BufferPointer
    rts
L_EA66:  ; 4040 $EE54 Files::SetDriveFromBuffer
    jsr L_E89D
    tax
    lda $1099,x  ; 4040: LastJobs
    and #$01
    sta $80  ; 4040: DriveNumber
    rts
L_EA72:
    lda #$02
    jsr L_EAF3
    jsr L_EA98
    jsr L_E943
    ldx $83  ; 4040: Channel
    lda #$88
    sta $BE,x  ; 4040: ChannelNextRecord
    lda #$02
    sta $B6,x
    lda $81
    bne L_EA8F
    lda $82
    sta $C6,x
L_EA8F:
    jsr L_E9F3
    ldx $83
    sta $10D9,x
    rts
L_EA98:
    lda $83
    asl a
    tax
    lda $80  ; 4040: DriveNumber
    ldy $5F,x  ; 4040: ChannelBuffer
    sta $1099,y  ; 4040: LastJobs
    ldy $60,x  ; 4040: ChannelSecondBuffer
    sta $1099,y  ; 4040: LastJobs
    sta $1003,y  ; 4040: JobQueue
    lda $5F,x  ; 4040: ChannelBuffer
    asl a
    tay
    lda #$02
    sta a:$003D,y  ; 4040: BufferPositions
    lda $60,x  ; 4040: ChannelSecondBuffer
    ora #$80
    sta $60,x  ; 4040: ChannelSecondBuffer
    asl a
    tay
    lda #$02
    sta a:$003D,y  ; 4040: BufferPositions
    lda #$00
    sta $6F,x  ; 4040: ChannelBlocks
    sta $70,x  ; 4040: ChannelBlocksHigh
    ldx $83
    lda #$00
    sta $C6,x  ; 4040: ChannelLastByte
    rts
L_EACE:  ; 4040 $F7E6 Files::OpenWriteChannel
    jsr L_E51B
    lda #$02
    jsr L_EAE6
    ldx $83
    lda #$02
    sta $B6,x
    lda #$01
    sta $BE,x
    jsr L_EA98
    jmp L_E868
L_EAE6:
    sta $2A
    jsr L_E9AD
    bcs L_EAF0
    jsr L_EB66
L_EAF0:
    sec
    bcs L_EAFE
L_EAF3:
    sta $2A
    jsr L_E9B0
    bcs L_EAFD
    jsr L_EB5F
L_EAFD:
    clc
L_EAFE:
    php
    jsr L_EBF6
    sta $83
    lda $84
    asl a
    plp
    adc #$00
    tax
    lda $83
    sta $10B7,x
L_EB10:
    asl a
    tay
    lda #$FF  ; 4040: FF
    sta a:$005F,y  ; 4040: ChannelBuffer
    sta a:$0060,y  ; 4040: ChannelSecondBuffer
L_EB1A:  ; 4040 $EE83 Files::GetReadChannel::First
    dec $2A  ; 4040: Temporary
    bmi L_EB31
    jsr L_EB88
    bpl L_EB2B
    jsr L_EB6E
    lda #$70  ; 4040: ERROR_NO_CHANNEL
    jmp L_F090
L_EB2B:  ; 4040 $EE94 Files::GetReadChannel::Second
    sta a:$005F,y  ; 4040: ChannelBuffer
    iny
    bne L_EB1A
L_EB31:
    rts
L_EB32:
    lda $84
    cmp #$0F
    bne L_EB39
    rts
L_EB39:
    jsr L_EB5F
    jmp L_EB66
L_EB3F:
    lda $10B7,x
    cmp #$FF
    beq L_EB5E
    sta $83
    lda #$FF
    sta $10B7,x
    jsr L_EB6E
    ldx $83  ; 4040: Channel
    lda #$01
L_EB54:  ; 4040 $EEC2 Files::FreeChannel::Shift
    dex
    bmi L_EB5A
    asl a
    bne L_EB54
L_EB5A:
    ora $3C
    sta $3C
L_EB5E:
    rts
L_EB5F:
    lda $84
    asl a
    tax
    jmp L_EB3F
L_EB66:
    lda $84
    asl a
    tax
    inx
    jmp L_EB3F
L_EB6E:
    lda $83
    asl a
    tax
    lda $5F,x
    cmp #$FF
    beq L_EB7B
    jsr L_EBB0
L_EB7B:
    lda $83
    asl a
    tax
    lda $60,x
    cmp #$FF
    beq L_EB5E
    jmp L_EBB0
L_EB88:
    lda #$FF
    sta $2B
    ldx #$0F
L_EB8E:
    rol $8B
    rol $8C
    bcs L_EB99
    stx $2B  ; 4040: Temporary
    sec
    bcs L_EBA7
L_EB99:  ; 4040 $EF16 Files::GetBuffer::InUse
    dex
    bpl L_EB8E
L_EB9C:  ; 4040 $EF19 Files::GetBuffer::Take
    ldx $2B  ; 4040: Temporary
    bmi L_EBA5
    lda #$00
    sta $1003,x  ; 4040: JobQueue
L_EBA5:
    txa
    rts
L_EBA7:
    rol $8B
    rol $8C
    dex
    bpl L_EBA7
    bmi L_EB9C
L_EBB0:  ; 4040 $EF34 Files::FreeBuffer
    and #$0F  ; 4040: F
    tay
    iny
    ldx #$10
L_EBB6:
    ror $8C
    ror $8B
    dey
    bne L_EBBE
    clc
L_EBBE:  ; 4040 $EF44 Files::FreeBuffer::Next
    dex
    bpl L_EBB6
    rts
L_EBC2:  ; 4040 $EF48 Files::FreeAllChannels
    lda #$0E
    sta $84  ; 4040: SecondaryAddress
L_EBC6:  ; 4040 $EF4C Files::FreeAllChannels::Loop
    jsr L_EB32
    dec $84  ; 4040: SecondaryAddress
    bne L_EBC6
    rts
L_EBCE:  ; 4040 $EF54 Files::FreeDriveChannels
    lda #$1D
    sta $2D  ; 4040: SecondaryAddress
L_EBD2:  ; 4040 $EF58 Files::FreeDriveChannels::Next
    ldx $2D  ; 4040: SecondaryAddress
    lda $10B7,x
    cmp #$FF
    beq L_EBF1
    sta $83
    txa
    lsr a
    sta $84  ; 4040: Channel
    jsr L_E89D
    tax
    lda $1099,x  ; 4040: LastJobs
    and #$01
    cmp $80  ; 4040: DriveNumber
    bne L_EBF1
    jsr L_EB32
L_EBF1:  ; 4040 $EF74 Files::FreeDriveChannels::Skip
    dec $2D  ; 4040: SecondaryAddress
    bpl L_EBD2
    rts
L_EBF6:  ; 4040 $EF79 Files::AllocateChannel
    ldy #$00
    lda #$01
L_EBFA:
    bit $3C
    bne L_EC07
    iny
    asl a
    bne L_EBFA
    lda #$70  ; 4040: ERROR_NO_CHANNEL
    jmp L_F090
L_EC07:  ; 4040 $EF8B Files::AllocateChannel::Found
    eor #$FF  ; 4040: FF
    and $3C
    sta $3C
    tya
    rts
L_EC0F:
    lda $84
    beq L_EC50
    cmp #$0F
    beq L_EC32
    jsr L_E9AD
    bcs L_EC2F
    ldx $83
    lda $B6,x
    and #$0E
    cmp #$08
    beq L_EC2C
    jsr L_EC5E
    jsr L_ED53
L_EC2C:
    jsr L_EC87
L_EC2F:
    jmp L_EB32
L_EC32:
    lda #$00
    sta $84
L_EC36:
    jsr L_E9AD
    bcs L_EC44
    jsr L_EC5E
    jsr L_ED53
    jsr L_EC87
L_EC44:
    jsr L_EB32
    inc $84
    lda $84
    cmp #$0F
    bne L_EC36
    rts
L_EC50:  ; 4040 $F0D3 Files::FreeInternalChannels
    lda #$00  ; 4040: INTERNAL_READ_SECONDARY
    sta $38  ; 4040: SecondaryAddress
    jsr L_EB32
    lda #$10  ; 4040: INTERNAL_WRITE_SECONDARY
    sta $84  ; 4040: SecondaryAddress
    jmp L_EB32
L_EC5E:  ; 4040 $F0E1 Files::GetPointer
    jsr L_EEB0
    cmp #$02  ; 4040: TYPE_PROGRAM
    bne L_EC6C
    lda #$0D  ; 4040: ERROR_FILE_TYPE_MISMATCH
    jsr L_E889
    lda #$03  ; 4040: INTERNAL_WRITE_SECONDARY
L_EC6C:  ; 4040 $E5BF
    sta $2A  ; 4040: SecondaryAddress
    dec $2A
    jsr L_E89D
    asl a
    tax
    lda #$00
    sta $3D,x
    sta ($3D,x)
    inc $3D,x
    lda $2A
    sta ($3D,x)
    jsr L_E96E
    jmp L_E859
L_EC87:  ; 4040 $F655 Bam::WriteForChannel
    jsr L_E89D
    tax
    lda $1099,x  ; 4040: LastJobs
    and #$01
    pha
    tax
    lda #$00
    sta $82  ; 4040: Sector
    lda L_E540,x  ; 4040: BamPages
    sta $2F  ; 4040: Temporary
    lda #$00
    sta $2E  ; 4040: Temporary
    lda #$01
    sta $81  ; 4040: Track
L_ECA3:  ; 4040 $F671 Bam::WriteForChannel::CheckTrack
    lda $81  ; 4040: Track
    asl a
    asl a
    tay
    lda ($2E),y  ; 4040: Temporary
    sta $2D  ; 4040: Temporary
    iny
    lda ($2E),y  ; 4040: Temporary
    sta $2A  ; 4040: Temporary
    iny
    lda ($2E),y  ; 4040: Temporary
    sta $2B  ; 4040: Temporary
    iny
    lda ($2E),y  ; 4040: Temporary
    sta $2C  ; 4040: Temporary
    jsr L_E593
    inc $81  ; 4040: Track
    lda $81  ; 4040: Track
    cmp #$24  ; 4040: TRACK_LIMIT
    bne L_ECA3
    lda #$12
    sta $81  ; 4040: Track
    pla
    tay
    clc
    adc #$0D  ; 4040: BAM_BUFFER
    tax
    tya
    ora #$90  ; 4040: JOB_WRITE
    jmp L_E908
L_ECD6:  ; 4040 $F6A4 Directory::CloseEntry
    ldx $83  ; 4040: Channel
    lda $BE,x
    and #$08
    bne L_ECF1
    lda $B6,x
    eor #$08
    lsr a
    bne L_ECEC
    lda #$89  ; 4040: CHANNEL_RANDOM
    sta $BE,x  ; 4040: ChannelStatus
    jmp L_ED1A
L_ECEC:  ; 4040 $EFC7 Files::NextByte::NotReady
    lda #$00  ; 4040: CHANNEL_NOT_READY
    sta $BE,x  ; 4040: ChannelStatus
    rts
L_ECF1:  ; 4040 $EFCC Files::NextByte::More
    lda $84  ; 4040: SecondaryAddress
    beq L_ED49
    cmp #$0F
    bne L_ED12
    jsr L_E9D4
    bne L_ED43
    sta $87
    lda #$B4
    jsr L_EE89
    lda $0282
    and #$DF
    sta $0282
    lda $87
    jmp L_ED43
L_ED12:
    ldx $83
    lda $B6,x
    eor #$08
    bne L_ED40
L_ED1A:
    jsr L_E89D
    asl a
    tax
    ldy $83
    lda $3D,x  ; 4040: BufferPositions
    cmp a:$00C6,y  ; 4040: ChannelLastByte
    bne L_ED2C
    lda #$00
    sta $3D,x  ; 4040: BufferPositions
L_ED2C:  ; 4040 $EFE5 Files::NextByte::NextRandom
    inc $3D,x  ; 4040: BufferPositions
L_ED2E:  ; 4040 $EFE7 Files::NextByte::RandomAtPointer
    lda ($3D,x)  ; 4040: BufferPositions
    sta $10D9,y  ; 4040: ChannelByte
    lda $3D,x  ; 4040: BufferPositions
    cmp a:$00C6,y  ; 4040: ChannelLastByte
    bne L_ED3F
    lda #$81  ; 4040: CHANNEL_RANDOM_LAST
    sta a:$00BE,y  ; 4040: ChannelStatus
L_ED3F:  ; 4040 $EFF8 Files::NextByte::RandomDone
    rts
L_ED40:  ; 4040 $EFF9 Files::NextByte::Sequential
    jsr L_E9F3
L_ED43:  ; 4040 $EFFC Files::NextByte::Store
    ldx $83  ; 4040: Channel
    sta $10D9,x
    rts
L_ED49:
    lda $38
    beq L_ED12
    jsr L_EFF0
    jmp L_ED43
L_ED53:  ; 4040 $F6A4 Directory::CloseEntry
    ldx $83  ; 4040: Channel
    stx $10EB  ; 4040: WriteChannel
    lda $84  ; 4040: SecondaryAddress
    pha
    lda $10E1,x  ; 4040: ChannelEntry
    pha
    and #$1F  ; 4040: F
    sta $82  ; 4040: Sector
    pla
    and #$E0  ; 4040: E0
    ora #$02
    sta $D8
    lda $B6,x  ; 4040: ChannelFileType
    and #$01
    sta $80  ; 4040: DriveNumber
    lda #$12
    sta $81  ; 4040: Track
    jsr L_EB88
    pha
    sta $8D  ; 4040: JobNumber
    jsr L_EE1D
    ldy #$00
    lda L_EECE,x  ; 4040: BufferPages
    sta $9C  ; 4040: Work0
    lda $D8
    sta $9B
    lda ($9B),y
    bpl L_EDB1
    and #$8F  ; 4040: F
    sta ($9B),y  ; 4040: Work0
    iny
    lda ($9B),y  ; 4040: Work0
    sta $81  ; 4040: Track
    sty $2C  ; 4040: Temporary
    ldy #$1B
    lda ($9B),y  ; 4040: Work0
    pha
    dey
    lda ($9B),y  ; 4040: Work0
    ldy $2C  ; 4040: Temporary
    sta ($9B),y  ; 4040: Work0
    iny
    lda ($9B),y  ; 4040: Work0
    sta $82  ; 4040: Sector
    pla
    sta ($9B),y  ; 4040: Work0
    jsr L_F9B6
    jmp L_EDB5
L_EDB1:
    ora #$80
    sta ($9B),y
L_EDB5:
    lda $10EB
    asl a
    tax
    ldy #$1C
    lda $6F,x  ; 4040: ChannelBlocks
    sta ($9B),y  ; 4040: Work0
    iny
    lda $70,x  ; 4040: ChannelBlocksHigh
    sta ($9B),y  ; 4040: Work0
    pla
    tax
    lda #$90  ; 4040: JOB_WRITE
    ora $80  ; 4040: DriveNumber
    jsr L_E908
    txa
    jsr L_EBB0
    pla
    sta $84
    rts
L_EDD6:  ; 4040 $D3F4 Startup::Reset::SetBufferPointers
    ldx #$00
    ldy #$00
L_EDDA:  ; 4040 $D3F8 Startup::Reset::NextBuffer
    lda #$00
    sta $3D,x  ; 4040: BufferPositions
    inx
    lda L_EECE,y  ; 4040: BufferPages
    sta $3D,x  ; 4040: BufferPositions
    inx
    iny
    cmp #$43  ; 4040: TRACK_LIMIT
    bne L_EDDA
    lda #$B4
    sta $5D  ; 4040: Track
    lda #$43
    sta $5E  ; 4040: Sector
    rts
L_EDF3:  ; 4040 $F044 Files::FollowLink
    jsr L_E89D
    asl a
    tax
    lda #$00
    sta $3D,x  ; 4040: BufferPositions
    lda ($3D,x)  ; 4040: BufferPositions
    beq L_EE05
    dec $3D,x  ; 4040: BufferPositions
    jmp L_E9F3
L_EE05:  ; 4040 $F056 Files::FollowLink::Done
    rts
L_EE06:  ; 4040 $F93B Files::GetChannelBlock
    jsr L_E9B0
    jsr L_E89D
    sta $8D  ; 4040: JobNumber
    asl a
    asl a
    asl a
    tax
    lda $1024,x  ; 4040: JobHeaders
    sta $82  ; 4040: Track
    lda $1023,x  ; 4040: JobHeaders
    sta $81  ; 4040: Sector
    rts
L_EE1D:
    lda #$80
    bne L_EE23
L_EE21:
    lda #$90
L_EE23:
    ora $80
    sta $89
    lda $8D
    jsr L_E86B
    ldx $8D
    lda $81
    sta $1012,x
    jmp L_E90A
L_EE36:  ; 4040 $F070
    lda #$10
    sta $84  ; 4040: FileType
    jsr L_EA72
    lda #$02
    jmp L_EE89
L_EE42:  ; 4040 $F07C Files::OpenInternalWrite
    lda #$10  ; 4040: INTERNAL_WRITE_SECONDARY
    sta $84  ; 4040: SecondaryAddress
    jmp L_EACE
L_EE49:  ; 4040 $F083 Directory::NewBlock
    jsr L_EE06
    jsr L_E89D
    sta $3B
    lda #$01
    sta $2A
    lda $92
    pha
    lda #$03
    sta $92
    jsr L_E491
    pla
    sta $92
    lda #$00
    jsr L_EE89
    lda $81  ; 4040: Track
    jsr L_E889
    lda $82  ; 4040: Sector
    jsr L_E889
    jsr L_E96E
    jsr L_E859
    lda #$00
    jsr L_EE89
L_EE7C:  ; 4040 $F0B4 Directory::NewBlock::Clear
    jsr L_E889
    bne L_EE7C
    jsr L_E889
    lda #$FF  ; 4040: FF
    jmp L_E889
L_EE89:  ; 4040 $F0C1 Files::SetPointer
    sta $2A  ; 4040: Temporary
    jsr L_E89D
    asl a
    tax
    lda $3E,x  ; 4040: BufferPositions
    sta $94  ; 4040: BufferPointer
    lda $2A  ; 4040: Temporary
    sta $3D,x  ; 4040: BufferPositions
    sta $93  ; 4040: BufferPointer
    rts
L_EE9B:
    sta $2A
    lda #$07
    sta $83
    jsr L_EB6E
    lda $83
    jmp L_EB10
L_EEA9:  ; 4040 $F0DA
    lda #$10  ; 4040: INTERNAL_WRITE_SECONDARY
    sta $84  ; 4040: SecondaryAddress
    jmp L_EB32
L_EEB0:  ; 4040 $F0E1 Files::GetPointer
    jsr L_E89D
    asl a
    tax
    lda $3E,x  ; 4040: BufferPositions
    sta $94  ; 4040: BufferPointer
    lda $3D,x  ; 4040: BufferPositions
    sta $93  ; 4040: BufferPointer
    rts
L_EEBE:  ; 4040 $F0EF Files::PeekByte
    sta $2C  ; 4040: Temporary
    jsr L_E89D
    tax
    lda L_EECE,x  ; 4040: BufferPages
    sta $2D  ; 4040: Temporary
    ldy #$00
    lda ($2C),y  ; 4040: Temporary
    rts
L_EECE:
    .byte $11, $12, $13, $20, $21, $22, $23, $30, $31, $32, $33, $40, $41, $42, $43
L_EEDD:
    jsr L_E55F
    lda $81
    asl a
    asl a
    sta $2A
    tay
    lda ($28),y
    tax
    inx
    txa
    sta ($28),y
    lda $82
    lsr a
    lsr a
    lsr a
    clc
    adc $2A
    tay
    iny
    lda $82
    and #$07
    tax
    lda #$01
L_EEFF:
    dex
    bmi L_EF05
    asl a
    bcc L_EEFF
L_EF05:
    ora ($28),y
    sta ($28),y
    rts
L_EF0A:
    lda #$E7
    and $0282
    sta $0282
    lda $80
    beq L_EF1F
    lda #$08
    ora $0282
    sta $0282
    rts
L_EF1F:
    lda #$10
    ora $0282
    sta $0282  ; 4040: Riot2PortB
    rts
