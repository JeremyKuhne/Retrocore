; retrocore: style=strict

L_F8C8:  ; 4040 $E217 Commands::New
    jsr L_F1A3
    lda $A7  ; 4040: FileNameDrive
    bpl L_F8D4
    lda #$33  ; 4040: ERROR_INVALID_NAME
    jmp L_F090
L_F8D4:  ; 4040 $E223 Commands::New::Drive
    and #$01
    sta $80  ; 4040: DriveNumber
    asl a
    tax
    jsr L_EF0A
    ldy $9E
    cpy $95
    beq L_F8F6
    lda a:$0000,y
    sta $8E,x
    lda a:$0001,y
    sta $8F,x
    lda #$01
    sta $81
    jsr L_FB14
    beq L_F8F9
L_F8F6:
    jsr L_E8C1
L_F8F9:
    ldx $80
    lda L_E540,x
    sta $31  ; 4040: Temporary
    lda #$00
    sta $30  ; 4040: Temporary
    tay
L_F905:  ; 4040 $F9CE Relative::ClearBuffer::NextByte
    sta ($30),y  ; 4040: Temporary
    iny
    bne L_F905
    txa
    clc
    adc #$0D  ; 4040: BAM_BUFFER
    sta $8D  ; 4040: JobNumber
    asl a
    tax
    lda #$90
    sta $3D,x  ; 4040: BufferPositions
    lda #$04
    sta $82  ; 4040: Sector
    lda #$12
    sta $81  ; 4040: Track
L_F91E:  ; 4040 $E70E
    jsr L_EE21
    lda $82  ; 4040: DriveNumber
    clc
    adc #$03
    sta $82
    cmp #$14
    bcc L_F91E
    sbc #$13
    sta $82
    tax
    dex
    bne L_F91E
    ldy #$01
    lda #$FF
    sta ($30),y
    jsr L_EE21
    dec $82
    jsr L_FCAC
    ldy #$48
    lda #$12
    sta ($30),y
    iny
    lda #$FC
    sta ($30),y
    ldy $8D
    ldx $9D
    lda #$1B
    jsr L_F44D
    ldy #$12
    lda $80  ; 4040: DriveNumber
    asl a
    tax
    lda $8E,x
    sta ($93),y
    iny
    lda $8F,x
    sta ($93),y
    iny
    lda #$20
    sta ($93),y
    iny
    sta ($93),y  ; 4040: BufferPointer
    jsr L_EE21
    jmp L_F075
L_F973:  ; 4040 $E2C1 Commands::Scratch
    jsr L_F21B
    jsr L_F1AD
    jsr L_F24A
    lda #$00
    sta $10EB
    jsr L_F2E1
    bmi L_F9A8
L_F986:
    jsr L_F9DE
    ldx $37
    lda #$20
    and $A7,x
    bne L_F9A0
    ldx $37
    lda $AC,x
    and #$7F
    sta $81
    lda $B1,x
    sta $82
    jsr L_F9B6
L_F9A0:
    inc $10EB
    jsr L_F2D0
    bpl L_F986
L_F9A8:
    lda $10EB
    sta $81
    lda #$01
    ldy #$00
    sty $82
    jmp L_F07A
L_F9B6:  ; 4040 $E31D Bam::FreeChain
    jsr L_EEDD
    jsr L_EE36
L_F9BC:  ; 4040 $E323 Bam::FreeChain::Next
    lda #$00
    jsr L_EE89
    jsr L_E9F3
    sta $81  ; 4040: Track
    jsr L_E9F3
    sta $82  ; 4040: Sector
    lda $81  ; 4040: Track
    bne L_F9D5
    jsr L_EC87
    jmp L_EB32
L_F9D5:  ; 4040 $E33C Bam::FreeChain::FreeNext
    jsr L_EEDD
    jsr L_EDF3
    jmp L_F9BC
L_F9DE:  ; 4040 $E345 Directory::DeleteEntry
    ldy #$00
    tya
    sta ($93),y  ; 4040: BufferPointer
    iny
    sta ($93),y
    dey
    jsr L_E89D
    jmp L_EE21
L_F9ED:  ; 4040 $FBD9 Relative::FillRecord
    lda #$3D  ; 4040: RELATIVE_OVERFLOW
    jsr L_F117
    bne L_F9F9
L_F9F4:  ; 4040 $FBE0
    lda #$30
    jmp L_F090
L_F9F9:
    lda a:$0000,y
    jsr L_F23D
    bmi L_F9F4
    tax
    dey
    dey
    lda a:$0000,y
    jsr L_F23D
    bmi L_F9F4
    eor #$01
    sta $80
    lda #$18
    ora $0282
    sta $0282
    jsr L_E8C1
    lda $80
    eor #$01
    sta $80
    asl a
    tay
    eor #$02
    tax
    lda $8E,x
    sta a:$008E,y
    lda $8F,x
    sta a:$008F,y
    lda #$01
    sta $81  ; 4040: Track
    jsr L_FB14
L_FA37:  ; 4040 $E399 Commands::Duplicate::NextTrack
    lda $81  ; 4040: Track
    jsr L_E5B1
    sta $82  ; 4040: Sector
    dec $82  ; 4040: Sector
    jsr L_FA51
    inc $81  ; 4040: Track
    lda $81  ; 4040: Track
    cmp #$24  ; 4040: TRACK_LIMIT
    bne L_FA37
    jsr L_E8C1
    jmp L_F075
L_FA51:  ; 4040 $E3B3 Commands::CopyTrack
    jsr L_FA62
L_FA54:  ; 4040 $E3B6
    jsr L_FA6D
    jsr L_FAA0
    jsr L_FAD8
    lda $82
    bpl L_FA54
    rts
L_FA62:
    ldx #$0A
    lda $81
L_FA66:
    sta $1012,x
    dex
    bpl L_FA66
    rts
L_FA6D:
    lda $80
    eor #$01
    sta $89  ; 4040: BamPointer
    lda #$0A
    sta $2C  ; 4040: BamPointer
L_FA77:  ; 4040 $D6C2 Bam::AllocateNext::TestTrack
    lda $2C  ; 4040: Track
    asl a
    asl a
    asl a
    tay
    lda $80
    asl a
    tax
    lda $8E,x
    sta $1021,y
    lda $8F,x
    sta $1022,y
    lda $81
    sta $1023,y
    lda $82
    sta $1024,y
    dec $82  ; 4040: Sector
    bmi L_FA9F
    dec $2C  ; 4040: Temporary
    bpl L_FA77
    inc $2C  ; 4040: Temporary
L_FA9F:  ; 4040 $E3DB Commands::SetCopyHeaders::Return
    rts
L_FAA0:
    lda $89
    ora #$80
    sta $89
    ldx $2C
L_FAA8:
    sta $1003,x
    cpx #$0A
    beq L_FAB2
    inx
    bne L_FAA8
L_FAB2:
    ldx $2C
    ldy #$0A
L_FAB6:
    lda $1003,x
    bmi L_FAB6
    cmp #$04
    beq L_FAD0
    cmp #$01
    beq L_FAD0
    dey
    bpl L_FAC9
    jmp L_E6B3
L_FAC9:
    lda $89
    sta $1003,x
    bmi L_FAB6
L_FAD0:  ; 4040 $E3F8 Commands::ReadCopyBlocks::CheckLast
    cpx #$0A
    beq L_FAD7
    inx
    bne L_FAB6
L_FAD7:  ; 4040 $E3FF Commands::ReadCopyBlocks::Return
    rts
L_FAD8:  ; 4040 $E400 Commands::WriteCopyBlocks
    lda #$90  ; 4040: JOB_WRITE
    ora $80  ; 4040: DriveNumber
    sta $89
    ldx $2C
L_FAE0:
    ldy $1003,x
    cpy #$04
    bne L_FAF0
    lda #$01
    sta $1003,x
    lda $89
    bne L_FAF3
L_FAF0:
    sta $1003,x
L_FAF3:
    cpx #$0A
    beq L_FAFA
    inx
    bne L_FAE0
L_FAFA:
    ldx $2C
L_FAFC:
    lda $1003,x
    bmi L_FAFC
    cmp #$01
    beq L_FB0C
    lda $89
    sta $1003,x
    bmi L_FAFC
L_FB0C:  ; 4040 $E418 Commands::WriteCopyBlocks::CheckLast
    cpx #$0A
    beq L_FB13
    inx
    bne L_FAFC
L_FB13:  ; 4040 $E41F Commands::WriteCopyBlocks::Return
    rts
L_FB14:  ; 4040 $E420 Commands::Format
    ldy #$00
L_FB16:  ; 4040 $E422 Commands::Format::CopyCode
    lda L_E040,y  ; 4040: FormatCode
    sta $1100,y  ; 4040: Buffers
    lda L_E040 + $100,y  ; 4040: FormatCode
    sta $1200,y  ; 4040: Buffers
    iny
    bne L_FB16
    lda #$00
    jsr L_E86B
    lda #$01
    sta $1012
    lda $80  ; 4040: DriveNumber
    ora #$E0  ; 4040: JOB_EXECUTE
    sta $1003  ; 4040: JobQueue
L_FB36:  ; 4040 $E443 Commands::Format::Wait
    lda $1003  ; 4040: JobQueue
    bmi L_FB36
    cmp #$01
    beq L_FB46
    lda #$03
    ldx #$00
    jmp L_E6B3
L_FB46:  ; 4040 $E453 Commands::Format::Return
    rts
L_FB47:  ; 4040 $E454 Commands::Copy
    jsr L_F1AD
    jsr L_F24A
    jsr L_F299
    lda $A8
    lsr a
    and #$0F
    sta $DC
    jsr L_FC16
    lda $A7
    and #$01
    sta $80  ; 4040: Work2
    lda #$00
    sta $9B  ; 4040: RecordOffset
    jsr L_EE42
    jsr L_F482
    ldy $83  ; 4040: Channel
    sty $10EB
    ldx $9B
    lda $A2,x
    sta $10E1,y
    lda $80
    lsr a
    lda $DC
    rol a
    sta a:$00B6,y
    ldx $99
L_FB81:
    stx $9C
    lda $B1,x
    sta $82
    lda $AC,x
    and #$3F
    sta $81
    lda $A7,x
    and #$01
    sta $80
    jsr L_EE36
    lda $83
    sta $10EC
    bpl L_FBAE
L_FB9D:
    lda $10EB
    sta $83
    pla
    jsr L_EA35
    jsr L_EF0A
    lda $10EC
    sta $83
L_FBAE:
    jsr L_E9F3
    pha
    jsr L_EF0A
    ldx $83
    lda $BE,x
    cmp #$80
    bne L_FB9D
    lda $10EB
    sta $83
    pla
    jsr L_EA35
    ldx $9C
    inx
    cpx $9A
    bcc L_FB81
    jsr L_EC0F
    jmp L_F075
L_FBD3:  ; 4040 $E5DA Commands::CreateCopy
    jsr L_F1AD
    lda $A8  ; 4040: FileNameDrive
    and #$01
    sta $A8  ; 4040: DriveNumber
    cmp $A7  ; 4040: FileNameDrive
    beq L_FBE2
    ora #$80
L_FBE2:  ; 4040 $E68B Commands::Rename::LookUp
    sta $A7  ; 4040: FileNameDrive
    jsr L_F24A
    jsr L_F299
    jsr L_FC16
    lda $A8  ; 4040: FileNameDrive
    and #$01
    sta $80  ; 4040: DriveNumber
    lda $A3  ; 4040: FileNameEntry
    pha
    and #$1F  ; 4040: F
    sta $82  ; 4040: Sector
    jsr L_EE1D
    pla
    and #$E0  ; 4040: E0
    ora #$05
    jsr L_EE89
    jsr L_E89D
    tay
    ldx $9D
    lda #$10
    jsr L_F44D
    jsr L_EE21
    jmp L_F075
L_FC16:
    ldx $9A
L_FC18:
    dex
    cpx $99
    bcc L_FC28
    lda $AC,x
    and #$7F
    bne L_FC18
    lda #$62
    jmp L_F090
L_FC28:
    lda $AC,x
    and #$7F  ; 4040: F
    beq L_FC33
    lda #$63  ; 4040: ERROR_FILE_EXISTS
    jmp L_F090
L_FC33:  ; 4040 $E6EF Commands::CheckFiles::Next
    dex
    bpl L_FC28
    rts
L_FC37:  ; 4040 $E6F3 Directory::Validate
    jsr L_F099
    jsr L_EF0A
    jsr L_E8C1
    jsr L_FCA1
    lda #$00
    sta $D6
    jsr L_F3CE
    bne L_FC6F
L_FC4C:  ; 4040 $E706 Directory::Validate::Finish
    lda #$00
    sta $82  ; 4040: Sector
    lda #$12
    sta $81  ; 4040: Track
    jsr L_FC79
    jsr L_EC87
    jmp L_F075
L_FC5D:  ; 4040 $F67F
    iny
    lda ($93),y  ; 4040: Temporary
    sta $81  ; 4040: Temporary
    iny
    lda ($93),y  ; 4040: Temporary
    sta $82  ; 4040: Temporary
    jsr L_FC79
L_FC6A:
    jsr L_F419
    beq L_FC4C
L_FC6F:  ; 4040 $E741
    lda ($93),y  ; 4040: BufferPointer
    bmi L_FC5D
    jsr L_F9DE
    jmp L_FC6A
L_FC79:  ; 4040 $E74B Directory::MarkFileBlocks
    jsr L_E55F
    jsr L_E7A0
    jsr L_EE36
L_FC82:  ; 4040 $E754 Directory::MarkFileBlocks::Next
    lda #$00
    jsr L_EE89
    jsr L_E9D4
    sta $81  ; 4040: Track
    jsr L_E9D4
    sta $82  ; 4040: Sector
    lda $81  ; 4040: Track
    bne L_FC98
    jmp L_EB32
L_FC98:  ; 4040 $E76A Directory::MarkFileBlocks::Mark
    jsr L_E7A0
    jsr L_EDF3
    jmp L_FC82
L_FCA1:
    lda $80
    clc
    adc #$42
    sta $31
    lda #$00
    sta $30
L_FCAC:
    lda $82
    pha
    ldx #$00
    ldy #$00
    sty $82
L_FCB5:
    lda L_E022,x
    sta ($30),y
    iny
    lda #$FF
    sta ($30),y
    iny
    sta ($30),y
    iny
    lda L_E02A,x
    sta ($30),y
    iny
    inc $82
    lda L_E026,x
    cmp $82
    bcs L_FCB5
    inx
    cpx #$04
    bcc L_FCB5
    ldy #$00
    lda #$12
    sta ($30),y  ; 4040: BamPointer
    iny
    tya
    sta ($30),y  ; 4040: BamPointer
    iny
    sta ($30),y
    iny
    lda #$00
    sta ($30),y
    pla
    sta $82
    rts
L_FCED:
    lda $01
    cmp #$2D
    bne L_FD23
    lda $02
    cmp #$57  ; 4040: W
    beq L_FD28
    cmp #$52  ; 4040: R
    beq L_FD0F
    cmp #$45  ; 4040: E
    bne L_FD23
    jsr L_FD38
    jsr L_FD0C
L_FD07:
    lda #$00
    sta $5B
    rts
L_FD0C:
    jmp ($002A)
L_FD0F:
    jsr L_FD38
    lda ($2A),y
    sta $42B4
    sta $10E0
    lda #$B4
    sta $5D
    sta $CD
    jmp L_FD07
L_FD23:
    lda #$31
    jmp L_F090
L_FD28:
    jsr L_FD38
L_FD2B:
    lda a:$0006,y
    sta ($2A),y
    iny
    cpy $05
    bcc L_FD2B
    jmp L_FD07
L_FD38:
    lda $03
    sta $2A
    lda $04
    sta $2B
    ldy #$00
    rts
L_FD43:
    ldy $01
    cpy #$30
    bne L_FD52
L_FD49:  ; 4040 $E816 Commands::User::Reset
    lda #$EA  ; 4040: UserCommandVectors
    sta $DD  ; 4040: Commands::UserVectorsPointer
    lda #$FF  ; 4040: UserCommandVectors
    sta $DE  ; 4040: Commands::UserVectorsPointer
    rts
L_FD52:  ; 4040 $E81F Commands::User::Run
    jsr L_FD58
    jmp L_F075
L_FD58:  ; 4040 $E825 Commands::UserJump
    dey
    tya
    and #$0F  ; 4040: F
    asl a
    tay
    lda ($DD),y  ; 4040: Commands::UserVectorsPointer
    sta $30  ; 4040: Pointer
    iny
    lda ($DD),y  ; 4040: Commands::UserVectorsPointer
    sta $31  ; 4040: Pointer
    jmp ($0030)
L_FD6A:
    ldx $95
    dex
    bne L_FD7C
    lda #$01
    jsr L_EAF3
    jmp L_FDBA
L_FD77:  ; 4040 $E845 Files::OpenDirect::NoChannel
    lda #$70  ; 4040: ERROR_NO_CHANNEL
    jmp L_F090
L_FD7C:  ; 4040 $E84A Files::OpenDirect::Requested
    ldy #$01
    jsr L_FE41
    ldx $B1
    cpx #$0D  ; 4040: BAM_BUFFER
    bcs L_FD77
    lda #$00
    sta $2A  ; 4040: Temporary
    sta $2B  ; 4040: Temporary
    sec
L_FD8E:  ; 4040 $E85D Files::OpenDirect::Bit
    rol $2A  ; 4040: Temporary
    rol $2B  ; 4040: Temporary
    dex
    bpl L_FD8E
    lda $2A  ; 4040: Temporary
    and $8B
    bne L_FD77
    lda $2B
    and $8C
    bne L_FD77
    lda $2A
    ora $8B
    sta $8B
    lda $2B
    ora $8C
    sta $8C
    lda #$00
    jsr L_EAF3
    lda $83
    asl a
    tax
    lda $B1
    sta $5F,x
L_FDBA:
    lda $84
    asl a
    tax
    lda $10B7,x
    sta $10B8,x
    tay
    lda #$FF
    sta a:$00C6,y
    lda #$89
    sta a:$00BE,y
    tya
    asl a
    tax
    lda $5F,x
    sta $10D9,y  ; 4040: ChannelByte
    asl a
    tax
    lda #$01
    sta $3D,x  ; 4040: BufferPositions
    lda #$08  ; 4040: TYPE_DIRECT TYPE_DIRECT
    sta a:$00B6,y  ; 4040: ChannelFileType
    jmp L_F075
L_FDE5:  ; 4040 $E8B6 Commands::Block
    ldy #$00
    ldx #$00
    lda #$2D
    jsr L_F117
    bne L_FDFA
L_FDF0:  ; 4040 $E8C1 Commands::Block::BadCommand
    lda #$31  ; 4040: ERROR_INVALID_COMMAND
    jmp L_F090
L_FDF5:  ; 4040 $E8C6 Commands::Block::BadSyntax
    lda #$30  ; 4040: ERROR_SYNTAX
    jmp L_F090
L_FDFA:  ; 4040 $E8CB Commands::Block::Dash
    txa
    bne L_FDF5
    ldx #$05  ; 4040: Commands::BLOCK_SUBCOMMAND_COUNT
    lda a:$0000,y  ; 4040: CommandBuffer
L_FE02:  ; 4040 $E8D3 Commands::Block::Search
    cmp L_FE22,x  ; 4040: Commands::Block::Subcommands
    beq L_FE0C
    dex
    bpl L_FE02
    bmi L_FDF0
L_FE0C:
    stx $96
    jsr L_FE34
    lda $96
    asl a
    tax
    lda L_FE29,x  ; 4040: Commands::Block::SubcommandHandlers
    sta $2B  ; 4040: Temporary
    lda L_FE28,x  ; 4040: Commands::Block::SubcommandHandlers
    sta $2A  ; 4040: Temporary
    jmp ($002A)
L_FE22:
    .byte $41, $46, $52, $57, $45, $50
L_FE28:
    .byte $BB
L_FE29:
    .byte $FE, $B2, $FE, $09, $FF, $41, $FF, $71, $FF, $88, $FF
L_FE34:  ; 4040 $E90A Commands::BlockParameters
    ldy #$00
    ldx #$00
    lda #$3A
    jsr L_F117
    bne L_FE41
    ldy #$03
L_FE41:  ; 4040 $E917 Commands::BlockParameters::FromY
    lda a:$0000,y  ; 4040: CommandBuffer
    cmp #$20
    beq L_FE50
    cmp #$1D
    beq L_FE50
    cmp #$2C
    bne L_FE56
L_FE50:  ; 4040 $E926 Commands::BlockParameters::Skip
    iny
    cpy $95
    bcc L_FE41
    rts
L_FE56:
    jsr L_FE63
    inc $99
    ldy $9C
    cpx #$04  ; 4040: FILE_NAME_COUNT
    bcc L_FE50
    bcs L_FDF5
L_FE63:  ; 4040 $E93C Commands::ParseNumber
    lda #$00
    sta $2A  ; 4040: Temporary
    sta $2B  ; 4040: Temporary
    sta $2D  ; 4040: Temporary
    ldx #$FF  ; 4040: FF
L_FE6D:  ; 4040 $E946 Commands::ParseNumber::Digit
    lda a:$0000,y  ; 4040: CommandBuffer
    cmp #$40
    bcs L_FE8B
    cmp #$30
    bcc L_FE8B
    and #$0F  ; 4040: F
    pha
    lda $2B  ; 4040: Temporary
    sta $2C  ; 4040: Temporary
    lda $2A  ; 4040: Temporary
    sta $2B  ; 4040: Temporary
    pla
    sta $2A  ; 4040: Temporary
    iny
    cpy $95
    bcc L_FE6D
L_FE8B:
    sty $9C
    clc
    lda #$00
L_FE90:  ; 4040 $E96B Commands::ParseNumber::Place
    inx
    cpx #$03
    bcs L_FEA4
    ldy $2A,x  ; 4040: Temporary
L_FE97:  ; 4040 $E972 Commands::ParseNumber::Add
    dey
    bmi L_FE90
    adc L_FEAF,x  ; 4040: Commands::PlaceValues
    bcc L_FE97
    clc
    inc $2D  ; 4040: Temporary
    bne L_FE97
L_FEA4:  ; 4040 $E97F Commands::ParseNumber::Store
    pha
    ldx $99
    lda $2D
    sta $AC,x
    pla
    sta $B1,x
    rts
L_FEAF:
    .byte $01, $0A, $64
L_FEB2:  ; 4040 $E990 Commands::BlockFree
    jsr L_FFB9
    jsr L_EEDD
    jmp L_F075
L_FEBB:  ; 4040 $E999 Commands::BlockAllocate
    jsr L_FFB9
    ldx $80  ; 4040: DriveNumber
    lda L_E540,x  ; 4040: BamPages
    sta $29  ; 4040: BamPointer
L_FEC5:  ; 4040 $E9A3 Commands::BlockAllocate::NextTrack
    jsr L_E56B
L_FEC8:  ; 4040 $E9A6 Commands::BlockAllocate::Search
    jsr L_E587
    bcs L_FEF2
    ldx $82  ; 4040: Sector
    inx
    stx $82  ; 4040: Sector
    stx $10E9  ; 4040: PendingError
    cpx $9A  ; 4040: Work0
    bcc L_FEC8
    lda #$00
    sta $82  ; 4040: Sector
    ldx $81  ; 4040: Track
    inx
    stx $81  ; 4040: Track
    cpx #$24
    bcs L_FEEB
    jsr L_FFC9
    bcc L_FEC5
L_FEEB:  ; 4040 $E9CA Commands::BlockAllocate::Taken
    sta $81  ; 4040: Track
L_FEED:  ; 4040 $E9CC Commands::BlockAllocate::NoBlock
    lda #$65  ; 4040: ERROR_NO_BLOCK
    jmp L_E6D4
L_FEF2:  ; 4040 $E9D1 Commands::BlockAllocate::Free
    ldx $10E9  ; 4040: PendingError
    bne L_FEED
    jsr L_E7A0
    jmp L_F075
L_FEFD:  ; 4040 $E9DC Commands::FetchBlock
    jsr L_FFE4
    jmp L_EE1D
L_FF03:  ; 4040 $E9E2 Commands::PeekByte
    jsr L_E9CC
    lda ($3D,x)  ; 4040: BufferPositions
    rts
L_FF09:  ; 4040 $E9E8 Commands::FetchCountedBlock
    jsr L_FEFD
    lda #$00
    jsr L_EE89
    jsr L_FF03
    jsr L_FF1D
    jsr L_ED2C
    jmp L_F075
L_FF1D:  ; 4040 $E9F3
    sta a:$00C6,y  ; 4040: ChannelLastByte
    lda #$89  ; 4040: CHANNEL_RANDOM
    sta $10D9,y  ; 4040: ChannelStatus
    rts
L_FF26:  ; 4040 $E9FC Commands::BlockRead
    jsr L_FE34
    jsr L_FEFD
    ldy $83
    lda a:$00C6,y
    sta $10D9,y
    lda #$FF
    jsr L_FF1D
    lda #$00
    jsr L_EE89
    jmp L_F075
L_FF41:  ; 4040 $EA19 Commands::BlockWrite
    jsr L_FFE4
    jsr L_EEB0
    tay
    dey
    cmp #$02
    bcs L_FF4F
    ldy #$01
L_FF4F:  ; 4040 $EA27 Commands::BlockWrite::SetCount
    lda #$00
    jsr L_EE89
    tya
    jsr L_E889
    txa
    pha
    jsr L_EE21
    pla
    tax
    jsr L_ED2E
    jmp L_F075
L_FF65:  ; 4040 $EA3D Commands::UserWrite
    jsr L_FE34
    jsr L_FFE4
    jsr L_EE21
    jmp L_F075
L_FF71:  ; 4040 $EA49 Commands::BlockExecute
    jsr L_FEFD
    lda #$00
    sta $2A  ; 4040: Temporary
    ldx $8D  ; 4040: JobNumber
    lda L_EECE,x  ; 4040: BufferPages
    sta $2B  ; 4040: Temporary
    jsr L_FF85
    jmp L_F075
L_FF85:  ; 4040 $EA5D Commands::BlockExecute::Call
    jmp ($002A)
L_FF88:  ; 4040 $EA60 Commands::SetBufferPosition
    jsr L_FF9A
    lda $8D  ; 4040: JobNumber
    asl a
    tax
    ldy $B2
    dey
    sty $3D,x
    jsr L_ED1A
    jmp L_F075
L_FF9A:
    ldx $9B
    inc $9B
    lda $B1,x
    tay
    dey
    dey
    cpy #$0D  ; 4040: BAM_BUFFER
    bcc L_FFAC
L_FFA7:  ; 4040 $EA83 Commands::FindBlockChannel::NoChannel
    lda #$70  ; 4040: ERROR_NO_CHANNEL
    jmp L_F090
L_FFAC:  ; 4040 $EA88 Commands::FindBlockChannel::Valid
    sta $84  ; 4040: SecondaryAddress
    jsr L_E9B0
    bcs L_FFA7
    jsr L_E89D
    sta $8D  ; 4040: JobNumber
    rts
L_FFB9:
    ldx $9B
    lda $B1,x
    and #$01
    sta $80
    lda $B3,x
    sta $82
    lda $B2,x
    sta $81
L_FFC9:
    lda $81
    tax
    dex
    cpx #$23
    bcs L_FFDF
    jsr L_E5B1
    sta $9A
    lda $82
    cmp $9A
    bcs L_FFDF
    jmp L_EF0A
L_FFDF:
    lda #$22
    jmp L_E6D4
L_FFE4:
    jsr L_FF9A
    jmp L_FFB9
    .byte $26, $FF, $65, $FF, $00, $13, $03, $13, $06, $13, $08, $D0, $0B, $D0, $0E, $D0
    .byte $D5, $D0, $8E, $E1, $D6, $E2
