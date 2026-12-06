; retrocore: style=strict

L_E181:
    ldx #$00
    lda #$55
L_E185:
    cmp $D000
    bne L_E18D
    dex
    bne L_E185
L_E18D:
    rts
L_E18E:
    cld
    sei
    ldx #$FF
    txs
    stx $0202
    stx $0203  ; 4040: Riot2PortB
    lda #$1C  ; 4040: IEEE_DAV_OUT IEEE_EOI_OUT IEEE_NRFD_OUT
    sta $0280  ; 4040: Riot2PortA
    lda #$1F  ; 4040: F
    sta $0281  ; 4040: Riot2DirectionA
    lda #$38  ; 4040: LED_ERROR LED_DRIVE0 LED_DRIVE1
    sta $0282  ; 4040: Riot2DirectionB
    sta $0283
    ldx #$00
    txa
L_E1AE:
    ldy #$55
    sty $00,x
    dex
    bne L_E1AE
    tax
L_E1B6:
    lda #$AA
    asl $00,x
    eor $00,x
    sta $00,x
    bne L_E1DE
    dex
    bne L_E1B6
    jsr L_E181
    bne L_E1E4
    jmp $D005
L_E1CB:
    ldx #$10
    ldy #$00
    tya
    clc
L_E1D1:
    adc ($30),y
    iny
    bne L_E1D1
    dex
    beq L_E1DD
    inc $31
    bne L_E1D1
L_E1DD:
    rts
L_E1DE:
    lda #$FF
    sta $00,x
    bne L_E1DE
L_E1E4:  ; 4040 $D43F
    lda #$30  ; 4040: Startup::FREE_CHANNELS
    sta $0282  ; 4040: FreeChannels
    lda #$E0  ; 4040: CHANNEL_LISTEN
    sta $31  ; 4040: ChannelStatus COMMAND_CHANNEL
    lda #$00  ; 4040: CHANNEL_TALK
    sta $30  ; 4040: ChannelStatus MESSAGE_CHANNEL
    jsr L_E1CB
    cmp #$00
    beq L_E1FE
L_E1F8:
    sta L_E000
    jmp L_E1F8
L_E1FE:
    lda #$28
    sta $0282
    lda #$F0
    sta $31
    jsr L_E1CB
    cmp #$00
    beq L_E214
L_E20E:
    sta $F000
    jmp L_E20E
L_E214:
    lda #$00
    sta $0282  ; 4040: Riot2PortB
    lda $0282  ; 4040: Riot2PortB
    and #$07
    ora #$48
    sta $33  ; 4040: Ieee::TalkAddress
    eor #$60
    sta $32  ; 4040: Ieee::ListenAddress
    lda #$81
    sta $C4
    lda #$30
    sta $10DF
    jsr L_EDD6
    lda #$FF
    ldx #$21
L_E236:
    sta $10B7,x
    dex
    bpl L_E236
    lda #$07
    sta $10D5
    lda #$06  ; 4040: Startup::FREE_CHANNELS
    sta $10D6  ; 4040: FreeChannels
    lda #$3F  ; 4040: CHANNEL_LISTEN
    sta $3C  ; 4040: ChannelStatus COMMAND_CHANNEL
    lda #$0F  ; 4040: CHANNEL_TALK
    sta $6B  ; 4040: ChannelStatus MESSAGE_CHANNEL
    lda #$10
    sta $6D
    lda #$FF
    sta $6C
    sta $6E  ; 4040: ChannelBuffer COMMAND_CHANNEL
    lda #$88  ; 4040: BUFFER_COUNT
    sta $C5  ; 4040: ChannelBuffer MESSAGE_CHANNEL
    lda #$01  ; 4040: MESSAGE_CHANNEL
    sta $C4  ; 4040: SecondaryChannels MESSAGE_SECONDARY
    lda #$00  ; 4040: COMMAND_CHANNEL
    sta $8B  ; 4040: SecondaryChannels COMMAND_SECONDARY
    lda #$E0  ; 4040: Startup::FREE_CHANNELS
    sta $8C
    jsr L_FD49
    lda #$0A
    sta $92
    sta $0287
L_E272:
    lda $3A
    beq L_E27E
    lda #$00
    sta $3A
    sei
    jsr L_F044
L_E27E:  ; 4040 $D4B8 Idle::Loop::Scan
    cli
    lda #$1D
    sta $2D  ; 4040: Temporary
    lda #$00
    sta $2A  ; 4040: Temporary
    sta $2B  ; 4040: Temporary
L_E289:  ; 4040 $D4C3 Idle::Loop::CheckSecondary
    ldx $2D  ; 4040: Temporary
    lda $10B7,x
    cmp #$FF
    beq L_E2A0
    sta $83  ; 4040: Channel
    jsr L_E89D
    tax
    lda $1099,x  ; 4040: LastJobs
    and #$01
    tax
    inc $2A,x  ; 4040: Temporary
L_E2A0:  ; 4040 $D4DB Idle::Loop::NextSecondary
    dec $2D  ; 4040: Temporary
    bpl L_E289
    ldy #$0E  ; 4040: BUFFER_COUNT
L_E2A6:  ; 4040 $D4E1 Idle::Loop::CheckJob
    lda $1003,y  ; 4040: JobQueue
    bpl L_E2B0
    and #$01
    tax
    inc $2A,x  ; 4040: Temporary
L_E2B0:  ; 4040 $D4EB Idle::Loop::NextJob
    dey
    bpl L_E2A6
    lda $0282  ; 4040: Riot2PortB
    and #$E7  ; 4040: LED_DRIVE1 LED_DRIVE0
    sta $0282
    lda $2A
    beq L_E2C7
    lda $0282
    ora #$10
    sta $0282
L_E2C7:
    lda $2B
    beq L_E2D3
    lda $0282
    ora #$08
    sta $0282  ; 4040: Riot2PortB
L_E2D3:  ; 4040 $D508
    jmp L_E27E
