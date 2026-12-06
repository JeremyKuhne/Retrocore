; retrocore: style=strict

L_EF28:  ; 4040 $DA54 Directory::StartListing
    lda #$00
    sta $84  ; 4040: SecondaryAddress
    lda #$01
    jsr L_EAF3
    lda #$00
    jsr L_EE89
    ldx $83  ; 4040: Channel
    lda #$00
    sta $C6,x  ; 4040: ChannelLastByte
    jsr L_E89D
    tax
    lda $80  ; 4040: DriveNumber
    sta $1099,x  ; 4040: LastJobs
    lda #$00
    sta $3D,x
    lda #$01
    jsr L_E889
    lda #$04
    jsr L_E889
    lda #$01
    jsr L_E889
    jsr L_E889
    lda $80
    jsr L_E889
    lda #$00
    jsr L_E889
    jsr L_EFE2
    jsr L_E89D
    asl a
    tax
    dec $3D,x  ; 4040: BufferPositions
    dec $3D,x  ; 4040: BufferPositions
    lda #$00
    jsr L_E889
L_EF76:  ; 4040 $DA9F Directory::StartListing::FillBuffer
    lda #$01
    jsr L_E889
    jsr L_E889
    jsr L_F551
    bcc L_EFAE
    lda $10ED  ; 4040: BlockTotal
    jsr L_E889
    lda $10EE  ; 4040: BlockTotal
    jsr L_E889
    jsr L_EFE2
    lda #$00
    jsr L_E889
    bne L_EF76
L_EF99:  ; 4040 $DAC2 Directory::StartListing::BufferFull
    jsr L_E89D
    asl a
    tax
    lda #$00
    sta $3D,x  ; 4040: BufferPositions
    lda #$88  ; 4040: CHANNEL_TALK
    ldy $83  ; 4040: Channel
    sta $38
    sta a:$00BE,y  ; 4040: ChannelStatus
    lda $87  ; 4040: DataByte
    rts
L_EFAE:  ; 4040 $DAD8 Directory::StartListing::LastLine
    lda $10ED  ; 4040: BlockTotal
    jsr L_E889
    lda $10EE  ; 4040: BlockTotal
    jsr L_E889
    jsr L_EFE2
    jsr L_E89D
    asl a
    tax
    dec $3D,x  ; 4040: BufferPositions
    dec $3D,x  ; 4040: BufferPositions
    lda #$00
    jsr L_E889
    jsr L_E889
    jsr L_E889
    jsr L_E89D
    asl a
    tay
    lda a:$003D,y  ; 4040: BufferPositions
    ldx $83  ; 4040: Channel
    sta $C6,x  ; 4040: ChannelLastByte
    dec $C6,x  ; 4040: ChannelLastByte
    jmp L_EF99
L_EFE2:  ; 4040 $DB0C Directory::PutLineText
    ldy #$00
L_EFE4:  ; 4040 $DB0E Directory::PutLineText::Loop
    lda $42B4,y  ; 4040: Directory::ListingLine
    jsr L_E889
    iny
    cpy #$1B
    bne L_EFE4
    rts
L_EFF0:  ; 4040 $DB1A Directory::NextListingByte
    jsr L_E9D4
    beq L_EFF6
    rts
L_EFF6:  ; 4040 $DB20 Directory::NextListingByte::BufferEnd
    sta $87  ; 4040: DataByte
    ldy $83  ; 4040: Channel
    lda a:$00C6,y  ; 4040: ChannelLastByte
    beq L_F007
    lda #$80  ; 4040: CHANNEL_TALK_LAST
    sta a:$00BE,y  ; 4040: ChannelStatus
    lda $87  ; 4040: DataByte
    rts
L_F007:  ; 4040 $DB31 Directory::NextListingByte::Refill
    jmp L_EF76
L_F00A:  ; 4040 $DB34 Bam::CopyFreeBlocks
    ldx $80  ; 4040: DriveNumber
    lda L_E540,x  ; 4040: BamPages
    sta $2B  ; 4040: Temporary
    lda #$04
    sta $2A
    lda #$00
    sta $10ED
    sta $10EE
    lda #$22
    sta $2C
L_F021:
    ldy #$00
    clc
    lda ($2A),y
    adc $10ED
    sta $10ED
    lda $10EE
    adc #$00
    sta $10EE
    lda $2A
L_F036:
    clc
    adc #$04
    cmp #$48
    beq L_F036
    sta $2A
    dec $2C
    bne L_F021
    rts
L_F044:
    jsr L_F159
    lda a:$0000,y
    sta $97
    ldx #$09
L_F04E:
    lda L_E000,x
    cmp $97
    beq L_F05D
    dex
    bpl L_F04E
    lda #$31
    jmp L_F090
L_F05D:
    stx $96
    cpx #$06
    bcc L_F066
    jsr L_F0AB
L_F066:
    ldx $96
    lda L_E00A,x  ; 4040: Commands::Block::SubcommandHandlers
    sta $2A  ; 4040: Temporary
    lda L_E014,x  ; 4040: Commands::Block::SubcommandHandlers
    sta $2B  ; 4040: Temporary
    jmp ($002A)
L_F075:  ; 4040 $E90A Commands::BlockParameters
    ldy #$00
    tya
    sty $81
L_F07A:
    sty $82
    sty $5B
    jsr L_E75D
    lda $80
    sta $D2
    lda $0282
    and #$DF
    sta $0282
    jmp L_EEA9
L_F090:
    ldy #$00
    sty $81
    sty $82
    jmp L_E6D4
L_F099:
    ldx #$00
    stx $9D
    lda #$3A
    jsr L_F117
    beq L_F0A8
    dey
    dey
    sty $9D
L_F0A8:  ; 4040 $E8B3
    jmp L_F1EC
L_F0AB:  ; 4040 $E8B6 Commands::Block
    ldy #$00
    ldx #$00
    lda #$3A
    jsr L_F117
    bne L_F0BB
L_F0B6:  ; 4040 $E8C1 Commands::Block::BadCommand
    lda #$34  ; 4040: ERROR_INVALID_COMMAND
    jmp L_F090
L_F0BB:
    dey
    dey
    sty $9D
    txa
    bne L_F0B6
L_F0C2:  ; 4040 $DC01 Commands::ParseNames::Equals
    lda #$3D
    jsr L_F117
    txa
    beq L_F0CC
    lda #$40
L_F0CC:  ; 4040 $DC0B Commands::ParseNames::FirstNames
    ora #$21
    sta $CF
    inx
    stx $99
    stx $9A
    lda $CE
    beq L_F0E3
    lda #$80
    ora $CF
    sta $CF
    lda #$00
    sta $CE
L_F0E3:
    tya
    beq L_F107
    sta $9D,x
    lda $99
    sta $9C
    lda #$8D
    jsr L_F117
    inx
    stx $9A
    dex
    lda $CE
    beq L_F0FB
    lda #$08
L_F0FB:
    cpx $99
    beq L_F101
    ora #$04
L_F101:
    ora #$03
    eor $CF
    sta $CF
L_F107:
    ldx $96
    and L_E018,x  ; 4040: PATTERN_ORIGIN
    bne L_F10F
    rts
L_F10F:  ; 4040 $DC61 Commands::ParseNames::BadSyntax
    sta $10E9  ; 4040: PendingError
    lda #$30  ; 4040: ERROR_SYNTAX
    jmp L_F090
L_F117:
    sta $97
L_F119:
    cpy $95
    bcs L_F147
    lda a:$0000,y
    iny
    cmp $97
    beq L_F149
    cmp #$2A
    beq L_F12D
    cmp #$3F
    bne L_F12F
L_F12D:
    inc $CE
L_F12F:
    cmp #$2C
    bne L_F119
    tya
    sta $9E,x
    lda $CE
    and #$7F
    beq L_F142
    lda #$80
    sta $AC,x
    sta $CE
L_F142:
    inx
    cpx #$04
    bcc L_F119
L_F147:
    ldy #$00
L_F149:
    lda $95
    sta $9E,x
    lda $CE
    and #$7F
    beq L_F157
    lda #$80
    sta $AC,x
L_F157:  ; 4040 $DCB4 Commands::ScanFor::Return
    tya
    rts
L_F159:  ; 4040 $DCB6 Commands::Prepare
    ldy $5B  ; 4040: BufferPositions COMMAND_BUFFER_SLOT
    beq L_F171
    dey
    beq L_F170
    lda a:$0000,y  ; 4040: CommandBuffer
    cmp #$0D  ; 4040: CARRIAGE_RETURN
    beq L_F171
    dey
    lda a:$0000,y  ; 4040: CommandBuffer
    cmp #$0D  ; 4040: CARRIAGE_RETURN
    beq L_F171
    iny
L_F170:  ; 4040 $DCCD Commands::Prepare::Whole
    iny
L_F171:
    sty $95
    cpy #$29
    ldy #$FF
    bcc L_F180
    sty $96
    lda #$32
    jmp L_F090
L_F180:
    iny
L_F181:
    sty $5B
    tya
    sta $DA
    sta $9B
    sta $9C
    sta $99
    sta $9A
    sta $CE
    sta $10E9
    ldx #$05
L_F195:
    sta $9C,x
    sta $A1,x
    sta $A6,x
    sta $AB,x
    sta $B0,x
    dex
    bne L_F195
    rts
L_F1A3:
    lda $9A
    sta $99
    lda #$01
    sta $9A
    sta $9C
L_F1AD:
    ldy $D2
    ldx #$00
L_F1B1:
    stx $9B
    lda $9D,x
    jsr L_F1C5
    ldx $9B
    sta $9D,x
    tya
    sta $A7,x
    inx
    cpx $9A
    bcc L_F1B1
    rts
L_F1C5:
    tax
    lda #$3A
    cmp $01,x
    beq L_F1D7
    cmp $00,x
    bne L_F1E5
    inx
L_F1D1:  ; 4040 $DD48 Commands::DriveOfName::Default
    tya
L_F1D2:  ; 4040 $DD49 Commands::DriveOfName::Number
    and #$01
L_F1D4:  ; 4040 $DD4B Commands::DriveOfName::Return
    tay
    txa
    rts
L_F1D7:
    lda $00,x
    inx
    inx
    cmp #$30
    beq L_F1D2
    cmp #$31
    beq L_F1D2
    bne L_F1D1
L_F1E5:  ; 4040 $DD5D Commands::DriveOfName::NoColon
    tya
    ora #$80
    and #$81
    bne L_F1D4
L_F1EC:  ; 4040 $DD64 Commands::FindDrive
    lda #$00
    sta $CF
    ldy $9D
L_F1F2:
    lda a:$0000,y
    cmp #$30
    beq L_F20B
    cmp #$31
    beq L_F20B
    iny
    cpy $95
    bcs L_F207
    ldy $95
    dey
    bne L_F1F2
L_F207:
    dec $CF
    lda $D2
L_F20B:  ; 4040 $DD85 Commands::FindDrive::Found
    and #$01
    sta $80  ; 4040: DriveNumber
    jmp L_EF0A
L_F212:  ; 4040 $DD8C Directory::ToggleDrive
    lda $80  ; 4040: DriveNumber
    eor #$01
    and #$01
    sta $80  ; 4040: DriveNumber
    rts
L_F21B:  ; 4040 $DD95 Commands::TakeType
    ldy #$00
    lda $99
    cmp $9A
    beq L_F238
    dec $9A
    ldy $9A
    lda a:$009D,y
    tay
    lda a:$0000,y
    ldy #$03  ; 4040: TYPE_COUNT
L_F230:  ; 4040 $DDAD Commands::TakeType::Search
    cmp L_E031,y  ; 4040: TypeFirstLetters
    beq L_F238
    dey
    bne L_F230
L_F238:  ; 4040 $DDB5 Commands::TakeType::Store
    tya
    asl a
    sta $DA
    rts
L_F23D:  ; 4040 $DDBB Commands::DriveDigit
    cmp #$30
    beq L_F247
    cmp #$31
    beq L_F247
    ora #$80
L_F247:  ; 4040 $DDC5 Commands::DriveDigit::Mask
    and #$81
    rts
L_F24A:
    lda #$00
    sta $2A
    sta $D1
    sta $D1
    pha
    ldx $9A
L_F255:  ; 4040 $DE1B Directory::ChooseDrives::NextName
    pla
    ora $2A  ; 4040: Temporary
    pha
    lda #$01
    sta $2A  ; 4040: Temporary
    dex
    bmi L_F26F
    lda $A7,x  ; 4040: FileNameDrive
    bpl L_F268
    asl $2A  ; 4040: Temporary
    asl $2A  ; 4040: Temporary
L_F268:  ; 4040 $DE2E Directory::ChooseDrives::DriveBit
    lsr a
    bcc L_F255
    asl $2A  ; 4040: Temporary
    bne L_F255
L_F26F:  ; 4040 $DE35 Directory::ChooseDrives::Choose
    pla
    tax
    lda L_F28A - 1,x  ; 4040: Directory::SearchOrder
    pha
    and #$03
    sta $D0
    pla
    asl a
    bpl L_F286
    lda $A7  ; 4040: FileNameDrive
L_F27F:  ; 4040 $DE46 Directory::ChooseDrives::SetDrive
    and #$01
    sta $80  ; 4040: DriveNumber
    jmp L_EF0A
L_F286:
    rol a
    jmp L_F27F
L_F28A:
    .byte $00, $80, $41, $01, $01, $01, $01, $81, $81, $81, $81, $42, $42, $42, $42
L_F299:
    jsr L_F24A
L_F29C:
    lda #$00
    sta $D6
    jsr L_F3CE
    bne L_F2BD
L_F2A5:
    dec $D0
    bpl L_F2AA
    rts
L_F2AA:
    lda #$01
    sta $D1
    jsr L_F212
    jsr L_EF0A
    beq L_F29C
    bne L_F29C
L_F2B8:  ; 4040 $DE9C Directory::FindAll::NextEntry
    jsr L_F429
    beq L_F2CB
L_F2BD:  ; 4040 $DEA1 Directory::FindAll::Compare
    jsr L_F314
    lda $D3
    beq L_F2C5
    rts
L_F2C5:
    lda $37
    bmi L_F2B8
    bpl L_F2BD
L_F2CB:
    lda $D3
    beq L_F2A5
    rts
L_F2D0:  ; 4040 $DEB7 Directory::FindFile
    jsr L_F419
    beq L_F2EC
    bne L_F2FA
L_F2D7:  ; 4040 $DEBE Directory::FindFile::OtherDrive
    lda #$01
    sta $D1
    jsr L_F212
    jsr L_EF0A
L_F2E1:
    lda #$00
    sta $D6
    jsr L_F3CE
    bne L_F2FA
    sta $D3
L_F2EC:
    lda $D3
    bne L_F313
    dec $D0
    bpl L_F2D7
    rts
L_F2F5:
    jsr L_F429
    beq L_F2EC
L_F2FA:
    jsr L_F314
    ldx $37
    bpl L_F307
    lda $D3
    beq L_F2F5
    bne L_F313
L_F307:
    lda $DA
    beq L_F313
    lda $A7,x
    and #$1E
    cmp $DA
    bne L_F2F5
L_F313:
    rts
L_F314:
    ldx #$FF
    stx $37
    inx
    stx $CE
    jsr L_F3B4
    beq L_F326
L_F320:  ; 4040 $DF12 Directory::MatchEntry::Done
    rts
L_F321:  ; 4040 $DF13 Directory::MatchEntry::NextName
    jsr L_F3BC
    bne L_F320
L_F326:  ; 4040 $DF18 Directory::MatchEntry::CheckDrive
    lda $80  ; 4040: DriveNumber
    eor $A7,x  ; 4040: FileNameDrive
    lsr a
    bcc L_F337
    and #$40
    beq L_F321
    lda #$02
    cmp $D0
    beq L_F321
L_F337:
    lda $9D,x
    tax
    jsr L_F52F
    ldy #$03
    lda ($93),y
L_F341:
    cpx $98
    bcs L_F321
    cmp $00,x
    beq L_F34F
    lda #$3F
    cmp $00,x
    bne L_F3AB
L_F34F:
    iny
    inx
    lda ($93),y
    cmp #$A0
    beq L_F35B
    cpy #$13
    bcc L_F341
L_F35B:
    lda #$2A
    cmp $00,x
    beq L_F365
    cpx $98
    bcc L_F321
L_F365:
    ldx $9C
    stx $37
    lda $AC,x
    and #$80
    sta $CE
    sta $AC,x
    lda $D8
    and #$E0  ; 4040: E0
    sta $2A  ; 4040: Temporary
    lda $82  ; 4040: Sector
    ora $2A  ; 4040: Temporary
    sta $A2,x  ; 4040: FileNameEntry
    ldy #$00
    lda ($93),y  ; 4040: BufferPointer
    iny
    pha
    and #$40
    sta $2A  ; 4040: Temporary
    pla
    asl a
    and #$1E  ; 4040: E
    bcs L_F38F
    ora #$20
L_F38F:  ; 4040 $DF91 Directory::MatchEntry::StoreType
    ora $2A  ; 4040: Temporary
    sta $2A  ; 4040: Temporary
    lda #$80
    and $A7,x  ; 4040: FileNameDrive
    ora $80  ; 4040: DriveNumber
    ora $2A  ; 4040: Temporary
    sta $A7,x  ; 4040: FileNameDrive
    lda ($93),y  ; 4040: BufferPointer
    ora $AC,x
    sta $AC,x
    iny
    lda ($93),y
    sta $B1,x
    jmp L_F3B4
L_F3AB:
    lda #$2A
    cmp $00,x
    beq L_F365
    jmp L_F321
L_F3B4:
    lda #$FF
    sta $D3
    lda $9A
    sta $9C
L_F3BC:
    dec $9C
    bpl L_F3C1
    rts
L_F3C1:
    ldx $9C
    lda $AC,x
    bmi L_F3C9
    bne L_F3BC
L_F3C9:
    lda #$00
    sta $D3
    rts
L_F3CE:
    ldy #$00
    sty $D5
    dey
    sty $37
    lda #$12
    sta $81
    lda #$01
    sta $82
    sta $D7
    jsr L_EE36
L_F3E2:
    lda $D7
    bne L_F3E7
    rts
L_F3E7:
    lda #$07
    sta $D9
    lda #$00
    jsr L_EEBE
    sta $D7
L_F3F2:
    jsr L_EEB0
    dec $D9
    ldy #$00
    lda ($93),y
    bne L_F411
    lda $D5
    bne L_F429
    jsr L_EE06
    lda $82
    sta $D5
    lda $93
    ldx $D6
    sta $D6
    beq L_F429
    rts
L_F411:
    ldx #$01
    cpx $D6
    bne L_F441
    beq L_F429
L_F419:
    lda #$12
    sta $81
    lda $D4
    sta $82
    jsr L_EE36
    lda $D8
    jsr L_EE89
L_F429:
    lda #$FF
    sta $37
    lda $D9
    bmi L_F43A
    lda #$20
    jsr L_EA59
    bne L_F3F2
    beq L_F3F2
L_F43A:
    jsr L_EDF3
    bne L_F3E2
    beq L_F3E2
L_F441:
    lda $93
    sta $D8
    jsr L_EE06
    lda $82
    sta $D4
    rts
L_F44D:  ; 4040 $E069 Commands::CopyName
    pha
    jsr L_F52F
    jsr L_F466
    pla
    sec
    sbc $2D
    tax
    beq L_F465
    bcc L_F465
    lda #$A0  ; 4040: A0
L_F45F:  ; 4040 $E07C Commands::CopyName::Pad
    sta ($93),y  ; 4040: BufferPointer
    iny
    dex
    bne L_F45F
L_F465:  ; 4040 $E082 Commands::CopyName::Return
    rts
L_F466:  ; 4040 $E083 Commands::CopyToBuffer
    tya
    asl a
    tay
    lda a:$003D,y  ; 4040: BufferPositions
    sta $93  ; 4040: BufferPointer
    lda a:$003E,y  ; 4040: BufferPositions
    sta $94  ; 4040: BufferPointer
    ldy #$00
L_F475:
    lda $00,x
    sta ($93),y
    iny
    beq L_F481
    inx
    cpx $98
    bcc L_F475
L_F481:
    rts
L_F482:  ; 4040 $F1A9 Directory::AddEntry
    lda $84  ; 4040: SecondaryAddress
    pha
    lda $83  ; 4040: Channel
    pha
    lda $82  ; 4040: Sector
    pha
    lda $81  ; 4040: Track
    pha
    lda #$10  ; 4040: INTERNAL_READ_SECONDARY
    sta $84  ; 4040: SecondaryAddress
    jsr L_EE06
    ldx $8D
    lda $1099,x
    ldx $9B
    eor $A7,x
    lsr a
    bcc L_F4B5
    lda $A7,x
    and #$01
    sta $80
    ldx #$01
    stx $D6
    dex
    stx $D5
    jsr L_F3CE
    beq L_F4CE
    bne L_F4D9
L_F4B5:
    lda $D5
    beq L_F4C5
    cmp $82  ; 4040: Sector
    beq L_F4D9
    sta $82  ; 4040: Sector
    jsr L_EE1D
    jmp L_F4D9
L_F4C5:  ; 4040 $F1EA Directory::AddEntry::SearchOn
    lda #$01
    sta $D6
    jsr L_F429
    bne L_F4D9
L_F4CE:
    jsr L_EE49
    lda $82
    sta $D5
    lda #$02
    sta $D6
L_F4D9:
    lda $D6
    jsr L_EE89
    lda $DC
    jsr L_E889
    pla
    ldx $9B
    sta $AC,x
    jsr L_E889
    pla
    ldx $9B
    sta $B1,x
    jsr L_E889
    jsr L_E89D
    tay
    ldx $9B
    lda $9D,x
    tax
    lda #$10
    jsr L_F44D
    ldy #$17
    lda #$00
L_F505:  ; 4040 $F232 Directory::AddEntry::ClearRest
    sta ($93),y  ; 4040: BufferPointer
    iny
    cpy #$1B
    bcc L_F505
    jsr L_EE21
    pla
    sta $83
    pla
    sta $84
    ldx $9B
    lda $D5
    and #$1F
    sta $A2,x
    lda $D6
    and #$E0
    ora $A2,x
    sta $A2,x
    lda $DC
    asl a
    and #$1E
    ora $80
    sta $A7,x
    rts
L_F52F:
    lda #$00
    sta $2D
    txa
    pha
L_F535:
    lda $00,x
    cmp #$2C
    beq L_F54C
    cmp #$3D
    beq L_F54C
    inc $2D
    inx
    lda #$0F
    cmp $2D
    bcc L_F54C
    cpx $95
    bcc L_F535
L_F54C:
    stx $98
    pla
    tax
    rts
L_F551:  ; 4040 $E0C9 Directory::NextLine
    lda $84  ; 4040: SecondaryAddress
    pha
    lda $83  ; 4040: Channel
    pha
    jsr L_F561
    pla
    sta $83  ; 4040: Channel
    pla
    sta $84  ; 4040: SecondaryAddress
    rts
L_F561:  ; 4040 $E0D9 Directory::BuildLine
    lda #$10  ; 4040: INTERNAL_READ_SECONDARY
    sta $84  ; 4040: SecondaryAddress
    jsr L_E9B0
    jsr L_EEB0
    lda $37
    bpl L_F576
    jsr L_F65D
    clc
    jmp L_F622
L_F576:
    lda $D1
    beq L_F599
    dec $D1
    bne L_F58A
    dec $D1
    jsr L_F212
    jsr L_F65D
    sec
    jmp L_F212
L_F58A:  ; 4040 $E10B Directory::BuildLine::Header
    lda #$00
    sta $10EE  ; 4040: BlockTotal
    sta $D1
    jsr L_F62E
    stx $10ED
    sec
    rts
L_F599:  ; 4040 $E118 Directory::BuildLine::Entry
    ldx #$18  ; 4040: Directory::BLOCK_COUNT_END
    ldy #$1D
    lda ($93),y  ; 4040: BufferPointer
    sta $10EE  ; 4040: BlockTotal
    beq L_F5A6
    ldx #$16  ; 4040: Directory::BLOCK_COUNT_END
L_F5A6:  ; 4040 $E125 Directory::BuildLine::Low
    dey
    lda ($93),y  ; 4040: BufferPointer
    sta $10ED  ; 4040: BlockTotal
    cpx #$16  ; 4040: Directory::BLOCK_COUNT_END
    beq L_F5BA
    cmp #$0A
    bcc L_F5BA
    dex
    cmp #$64
    bcc L_F5BA
    dex
L_F5BA:  ; 4040 $E139 Directory::BuildLine::Type
    jsr L_F623
    lda ($93),y  ; 4040: BufferPointer
    pha
    asl a
    pla
    and #$0F  ; 4040: F
    tay
    lda L_E039,y  ; 4040: TypeThirdLetters
    sta $42B4,x  ; 4040: Directory::ListingLine
    dex
    lda L_E035,y  ; 4040: TypeSecondLetters
    sta $42B4,x  ; 4040: Directory::ListingLine
    dex
    lda L_E031,y  ; 4040: TypeFirstLetters
    sta $42B4,x  ; 4040: Directory::ListingLine
    dex
    dex
    bcs L_F5E2
    lda #$2A
    sta $42B5,x  ; 4040: Directory::ListingLine
L_F5E2:  ; 4040 $E168 Directory::BuildLine::Name
    lda #$A0  ; 4040: A0
    sta $42B4,x  ; 4040: Directory::ListingLine
    dex
    ldy #$12
L_F5EA:  ; 4040 $E170 Directory::BuildLine::NameCharacters
    lda ($93),y  ; 4040: BufferPointer
    sta $42B4,x  ; 4040: Directory::ListingLine
    dex
    dey
    cpy #$03
    bcs L_F5EA
    lda #$22
    sta $42B4,x  ; 4040: Directory::ListingLine
L_F5FA:  ; 4040 $E180 Directory::BuildLine::Quote
    inx
    cpx #$20
    bcs L_F60A
    lda $42B4,x  ; 4040: Directory::ListingLine
    cmp #$22
    beq L_F60A
    cmp #$A0  ; 4040: A0
    bne L_F5FA
L_F60A:  ; 4040 $E190 Directory::BuildLine::CloseQuote
    lda #$22
    sta $42B4,x  ; 4040: Directory::ListingLine
L_F60F:  ; 4040 $E195 Directory::BuildLine::Unshift
    inx
    cpx #$20
    bcs L_F61E
    lda #$7F  ; 4040: F
    and $42B4,x  ; 4040: Directory::ListingLine
    sta $42B4,x  ; 4040: Directory::ListingLine
    bpl L_F60F
L_F61E:  ; 4040 $E1A4 Directory::BuildLine::NextEntry
    jsr L_F2F5
    sec
L_F622:  ; 4040 $E1A8 Directory::BuildLine::Return
    rts
L_F623:  ; 4040 $E1A9 Directory::BlankLine
    ldy #$1B  ; 4040: Directory::LISTING_TEXT_LENGTH
    lda #$20
L_F627:  ; 4040 $E1AD Directory::BlankLine::Loop
    sta $42B3,y  ; 4040: Directory::ListingLine
    dey
    bne L_F627
    rts
L_F62E:  ; 4040 $E1B4 Directory::HeaderLine
    jsr L_F623
    lda #$FF  ; 4040: FF
    sta $2A  ; 4040: Temporary
    ldx $80  ; 4040: DriveNumber
    lda L_E540,x  ; 4040: BamPages
    sta $94  ; 4040: BufferPointer
    lda #$90
    sta $93  ; 4040: BufferPointer
    ldy #$15
L_F642:  ; 4040 $E1D0 Directory::HeaderLine::FormatLetter
    lda ($93),y  ; 4040: BufferPointer
    sta $42B6,y  ; 4040: Directory::ListingLine
    dey
    bpl L_F642
    lda #$12
    sta $42B4  ; 4040: Directory::ListingLine
    lda #$22
    sta $42B5  ; 4040: Directory::ListingLine
    sta $42C6  ; 4040: Directory::ListingLine
    lda #$20
    sta $42C7  ; 4040: Directory::ListingLine
    rts
L_F65D:  ; 4040 $E1FA Directory::FreeLine
    jsr L_F623
    ldy #$0B  ; 4040: Directory::BLOCKS_FREE_LENGTH
L_F662:  ; 4040 $E1FF Directory::FreeLine::Loop
    lda L_F66E,y  ; 4040: Directory::FreeText
    sta $42B4,y  ; 4040: Directory::ListingLine
    dey
    bpl L_F662
    jmp L_F00A
L_F66E:
    .byte $42, $4C, $4F, $43, $4B, $53, $20, $46, $52, $45, $45, $2E
L_F67A:
    lda $84
    cmp #$0F
    bne L_F686
    jsr L_EBC2
    jmp L_F044
L_F686:
    sta $86
    jsr L_F159
    stx $96
    ldx $00
    lda $86
    bne L_F6B9
    cpx #$2A
    bne L_F6B9
    lda $7F  ; 4040: Files::LastProgramTrack
    beq L_F6E0
    lsr a
    sta $81  ; 4040: Track
    lda #$00
    rol a
    sta $80  ; 4040: DriveNumber
    ora #$04  ; 4040: TYPE_PROGRAM TYPE_PROGRAM
    sta $A7  ; 4040: FileNameDrive
    lda $10EA  ; 4040: Files::LastProgramSector
    sta $82  ; 4040: Sector
    jsr L_EA72
    lda $A7  ; 4040: FileNameDrive
L_F6B1:  ; 4040 $F2AD Files::Open::SetType
    ldx $83  ; 4040: Channel
    sta a:$00B6,y  ; 4040: ChannelFileType
    jmp L_F075
L_F6B9:  ; 4040 $F2B5 Files::Open::NotLastProgram
    cpx #$24
    bne L_F6D9
    lda $86
    bne L_F6C4
    jmp L_F851
L_F6C4:  ; 4040 $F2C1 Files::Open::DirectoryAsFile
    jsr L_F099
    lda #$12
    sta $81  ; 4040: Track
    lda #$00
    sta $82  ; 4040: Sector
    jsr L_EA72
    lda $80  ; 4040: DriveNumber
    ora #$02  ; 4040: TYPE_SEQUENTIAL TYPE_SEQUENTIAL
    jmp L_F6B1
L_F6D9:  ; 4040 $F2D6 Files::Open::NotDirectory
    cpx #$23
    bne L_F6E7
    jmp L_FD6A
L_F6E0:  ; 4040 $F2DD Files::Open::NoLastProgram
    lda #$04  ; 4040: TYPE_PROGRAM TYPE_PROGRAM
    sta $DA
    jsr L_E8C1
L_F6E7:
    ldx #$00
    lda #$3A
    jsr L_F117
    beq L_F6FC
    txa
    beq L_F6F8
    lda #$30  ; 4040: ERROR_SYNTAX
    jmp L_F090
L_F6F8:  ; 4040 $F2FD Files::Open::BeforeColon
    dey
    beq L_F6FC
    dey
L_F6FC:
    sty $9D
    lda #$8D
    jsr L_F117
    inx
    stx $9A
    jsr L_F1A3
    jsr L_F24A
    jsr L_F2E1
    ldx $86
    stx $84
    cpx #$02
    bcs L_F723
    lda #$02
    sta $DC
    stx $DB
    txa
    bne L_F75D
    jmp L_F7C9
L_F723:
    ldx #$00
    stx $DB
    inx
    stx $DC
    cpx $99
    bcs L_F759
    lda $9D,x
    tay
    lda a:$0000,y
    ldy #$03
L_F736:
    cmp L_E031,y
    beq L_F73F
    dey
    bne L_F736
    iny
L_F73F:
    sty $DC
    inx
    cpx $99
    bcs L_F759
    lda $9D,x
    tay
    lda a:$0000,y
    ldy #$02
L_F74E:
    cmp L_E02E,y
    beq L_F757
    dey
    bpl L_F74E
    iny
L_F757:
    sty $DB
L_F759:
    ldx $DB
    beq L_F7C9
L_F75D:
    lda $CE
    beq L_F766
    lda #$33
    jmp L_F090
L_F766:
    lda #$20
    bit $A7
    beq L_F778
    lda $DB
    cmp #$02
    beq L_F7DF
    jsr L_F9DE
    jmp L_F80F
L_F778:
    lda $AC
    and #$3F
    bne L_F781
    jmp L_F80F
L_F781:
    lda $00
    cmp #$40
    beq L_F78C
    lda #$63
    jmp L_F090
L_F78C:
    lda $A7
    and #$1F
    pha
    lsr a
    cmp $DC
    bne L_F7E8
    jsr L_EACE
    lda $83  ; 4040: Channel
    sta $10EB  ; 4040: WriteChannel
    lda #$10  ; 4040: INTERNAL_READ_SECONDARY
    sta $84  ; 4040: SecondaryAddress
    jsr L_E9B0
    lda $D8
    jsr L_EE89
    ldy #$1A
    lda $81  ; 4040: Track
    sta ($93),y  ; 4040: BufferPointer
    iny
    lda $82  ; 4040: Sector
    sta ($93),y  ; 4040: BufferPointer
    lda $A2
    ldx $10EB
    sta $10E1,x
    pla
    sta $B6,x
    jsr L_EE06
    jsr L_EE21
    jmp L_F075
L_F7C9:
    lda $AC
    and #$3F
    bne L_F7D4
    lda #$62
    jmp L_F090
L_F7D4:  ; 4040 $F40C
    lda #$20
    bit $A7  ; 4040: FileNameDrive
    beq L_F7DF
    lda #$60  ; 4040: ERROR_FILE_OPEN
    jmp L_F090
L_F7DF:  ; 4040 $F417 Files::Open::CheckType
    lda $A7  ; 4040: FileNameDrive
    lsr a
    and #$0F  ; 4040: F
    cmp $DC  ; 4040: FileType
    beq L_F7ED
L_F7E8:  ; 4040 $F420 Files::Open::TypeMismatch
    lda #$64  ; 4040: ERROR_FILE_TYPE_MISMATCH
    jmp L_F090
L_F7ED:
    lda $AC
    and #$3F
    sta $81
    sta $2E
    lda $B1
    sta $82
    sta $2F
    jsr L_EA72
    ldy $83
    lda $A2
    sta $10E1,y
    lda $A7
    and #$1F
    sta a:$00B6,y
    jmp L_F83B
L_F80F:  ; 4040 $FEBC
    jsr L_EACE
    lda $81  ; 4040: Track
    pha
    lda $82  ; 4040: Sector
    pha
    jsr L_F482
    ldx $83
    lda $D5
    and #$1F
    sta $10E1,x
    lda $D6
    and #$E0
    ora $10E1,x
    sta $10E1,x
    lda $DC
    asl a
    ora $80
    sta $B6,x
    pla
    sta $2F
    pla
    sta $2E
L_F83B:
    ldx $86
    dex
    dex
    bpl L_F84E
    lda $80
    lsr a
    lda $2E
    rol a
    sta $7F
    lda $2F
    sta $10EA
L_F84E:
    jmp L_F075
L_F851:
    lda #$08
    sta $96
    ldx $95
    dex
    bne L_F86C
    lda #$2A
    sta $00
    lda #$80
    sta $AC
    ora $D2
    sta $A7
    inc $99
    inc $9A
    bne L_F8A7
L_F86C:
    dex
    bne L_F88A
    lda $01
    jsr L_F23D
    bmi L_F88A
    and #$01
    sta $A7
    inc $99
    inc $9A
    inc $9D
    lda #$80
    sta $AC
    lda #$2A
    sta $01
    bne L_F8A7
L_F88A:
    ldx #$00
    lda #$3A
    jsr L_F117
    bne L_F89A
    ldy #$00
    jsr L_F181
    ldy #$03
L_F89A:
    dey
    dey
    sty $9D
    jsr L_F0C2
    jsr L_F21B
    jsr L_F1AD
L_F8A7:  ; 4040 $F56C Files::LoadDirectory::Search
    jsr L_F24A
    jsr L_F62E
    jsr L_F2E1
    jsr L_EF28
    jsr L_E9D4
    ldx $83  ; 4040: Channel
    sta $10D9,x
    lda $80
    sta $D2
    ora #$04
    sta $B6,x
    lda #$00
    sta $5B
    rts
