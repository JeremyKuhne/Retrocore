; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: START-UP AND THE IDLE LOOP ($E181-$E2D5)

.scope Startup continued

;; TODO
.proc HasExpansionRom
        ldx #$00
        lda #EXPANSION_ROM_SIGNATURE
    L_E185:
        cmp ExpansionRom
        bne L_E18D
        dex
        bne L_E185
    L_E18D:
        rts
.endproc

;; TODO
.proc Reset
        cld
        sei
        ldx #$FF
        txs
        stx Riot1PortB
        stx Riot1DirectionB
        lda #IEEE_DAV_OUT + IEEE_EOI_OUT + IEEE_NRFD_OUT
        sta Riot2PortA
        lda #IEEE_ATN_ACKNOWLEDGE + IEEE_NDAC_OUT + IEEE_NRFD_OUT + IEEE_EOI_OUT + IEEE_DAV_OUT
        sta Riot2DirectionA
        lda #LED_ERROR + LED_DRIVE0 + LED_DRIVE1
        sta Riot2PortB
        sta Riot2DirectionB
        ldx #$00
        txa
    L_E1AE:
        ldy #$55
        sty $0,x
        dex
        bne L_E1AE
        tax
    L_E1B6:
        lda #$AA
        asl $0,x
        eor $0,x
        sta $0,x
        bne ZeroPageFault
        dex
        bne L_E1B6
        jsr HasExpansionRom
        bne Initialize
        jmp ExpansionRomReset
.endproc

;; TODO
.proc SumRom
        ldx #$10
        ldy #$00
        tya
        clc
    L_E1D1:
        adc (Pointer),y
        iny
        bne L_E1D1
        dex
        beq L_E1DD
        inc Pointer + 1
        bne L_E1D1
    L_E1DD:
        rts
.endproc

;; TODO
.proc ZeroPageFault
        lda #$FF
        sta $0,x
        bne ZeroPageFault
.endproc

;; TODO
.proc Initialize
        lda #LED_ERROR + LED_DRIVE0
        sta Riot2PortB
        lda #>LowRom
        sta Pointer + 1
        lda #$00
        sta Pointer
        jsr SumRom
        cmp #$00
        beq L_E1FE
    L_E1F8:
        sta LowRom
        jmp L_E1F8
    L_E1FE:
        lda #LED_ERROR + LED_DRIVE1
        sta Riot2PortB
        lda #>HighRom
        sta Pointer + 1
        jsr SumRom
        cmp #$00
        beq L_E214
    L_E20E:
        sta HighRom
        jmp L_E20E
    L_E214:
        lda #$00
        sta Riot2PortB
        lda Riot2PortB
        and #$07
        ora #Ieee::KIND_TALK + Ieee::FIRST_DEVICE
        sta Ieee::TalkAddress
        eor #Ieee::KIND_TALK ^ Ieee::KIND_LISTEN
        sta Ieee::ListenAddress
        lda #$81
        sta ChannelStatus + COMMAND_CHANNEL
        lda #$30
        sta ChannelByte + COMMAND_CHANNEL
        jsr SetBufferPointers
        lda #$FF
        ldx #LAST_SECONDARY * 2 + 1
    L_E236:
        sta SecondaryChannels,x
        dex
        bpl L_E236
        lda #MESSAGE_CHANNEL
        sta SecondaryChannels + COMMAND_SECONDARY * 2
        lda #COMMAND_CHANNEL
        sta SecondaryChannels + COMMAND_SECONDARY * 2 + 1
        lda #FREE_CHANNELS
        sta FreeChannels
        lda #BUFFER_COUNT + 2
        sta ChannelBuffer + COMMAND_CHANNEL * 2
        lda #BUFFER_COUNT + 3
        sta ChannelBuffer + MESSAGE_CHANNEL * 2
        lda #$FF
        sta ChannelSecondBuffer + COMMAND_CHANNEL * 2
        sta ChannelSecondBuffer + MESSAGE_CHANNEL * 2
        lda #CHANNEL_TALK
        sta ChannelStatus + MESSAGE_CHANNEL
        lda #CHANNEL_LISTEN
        sta ChannelStatus + COMMAND_CHANNEL
        lda #$00
        sta BuffersInUse
        lda #$E0
        sta BuffersInUse + 1
        jsr Commands::User::L_FD49
        lda #10
        sta SectorInterleave
        sta Riot2RisingEdgeInterrupt
.endproc

.endscope

.scope Idle continued

;; TODO
.proc Loop
        lda CommandWaiting
        beq L_E27E
        lda #$00
        sta CommandWaiting
        sei
        jsr Commands::Execute
    L_E27E:  ; 4040: Scan
        cli
        lda #COMMAND_SECONDARY * 2 - 1
        sta SecondaryIndex
        lda #$00
        sta DriveUse
        sta DriveUse + 1
    L_E289:  ; 4040: CheckSecondary
        ldx SecondaryIndex
        lda SecondaryChannels,x
        cmp #$FF
        beq L_E2A0
        sta Channel
        jsr Files::GetActiveBuffer
        tax
        lda LastJobs,x
        and #1
        tax
        inc DriveUse,x
    L_E2A0:  ; 4040: NextSecondary
        dec SecondaryIndex
        bpl L_E289
        ldy #BAM_BUFFER + 1
    L_E2A6:  ; 4040: CheckJob
        lda JobQueue,y
        bpl L_E2B0
        and #1
        tax
        inc DriveUse,x
    L_E2B0:  ; 4040: NextJob
        dey
        bpl L_E2A6
        lda Riot2PortB
        and #255 - LED_DRIVE1 - LED_DRIVE0
        sta Riot2PortB
        lda DriveUse
        beq L_E2C7
        lda Riot2PortB
        ora #LED_DRIVE0
        sta Riot2PortB
    L_E2C7:
        lda DriveUse + 1
        beq L_E2D3
        lda Riot2PortB
        ora #LED_DRIVE1
        sta Riot2PortB
    L_E2D3:
        jmp L_E27E
.endproc

.endscope
