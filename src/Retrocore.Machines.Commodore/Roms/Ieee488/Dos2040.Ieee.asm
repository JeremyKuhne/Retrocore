; retrocore: style=strict

L_E2D6:  ; 4040 $D50B Ieee::AtnInterrupt
    ldx #$FF  ; 4040: FF
    txs
    lda $0287  ; 4040: Riot2RisingEdgeInterrupt
    lda #$18  ; 4040: IEEE_DAV_OUT IEEE_EOI_OUT
    ora $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    lda #$FF
    sta $0202  ; 4040: Riot1PortB
L_E2E9:  ; 4040 $D51E Ieee::AtnInterrupt::Acknowledge
    lda #$07  ; 4040: IEEE_NDAC_OUT IEEE_NRFD_OUT IEEE_ATN_ACKNOWLEDGE
    ora $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
L_E2F1:  ; 4040 $D526 Ieee::AtnInterrupt::WaitForCommand
    bit $0280  ; 4040: Riot2PortA
    bvc L_E2FA
    bmi L_E2F1
    bpl L_E375
L_E2FA:  ; 4040 $D52F Ieee::AtnInterrupt::NextCommand
    lda #$FB  ; 4040: IEEE_NRFD_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    and #$20  ; 4040: IEEE_EOI_IN
    sta $88  ; 4040: MoreBytes
    lda $0200  ; 4040: Riot1PortA
    eor #$FF  ; 4040: FF
    sta $87  ; 4040: DataByte
    lda #$FD  ; 4040: IEEE_NDAC_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    ldy #$00
    lda $87  ; 4040: DataByte
    and #$60
    cmp #$40
    beq L_E348
    cmp #$20
    beq L_E329
    cmp #$60
    beq L_E356
    bne L_E36D
L_E329:  ; 4040 $D55E Ieee::AtnInterrupt::ListenCommand
    lda $87  ; 4040: DataByte
    cmp $32  ; 4040: Ieee::ListenAddress
    beq L_E33A
    cmp #$3F  ; 4040: Ieee::UNLISTEN
    bne L_E335
    sty $34  ; 4040: Listening
L_E335:  ; 4040 $D56A Ieee::AtnInterrupt::Unaddressed
    sty $36  ; 4040: Ieee::Addressed
    jmp L_E36D
L_E33A:  ; 4040 $D56F Ieee::AtnInterrupt::OwnListen
    sta $34  ; 4040: Listening
    sty $35  ; 4040: Talking
L_E33E:  ; 4040 $D573 Ieee::AtnInterrupt::DefaultSecondary
    lda #$20
    sta $84  ; 4040: SecondaryAddress
    sta $85  ; 4040: SecondaryCommand
    sta $36  ; 4040: Ieee::Addressed
    bne L_E36D
L_E348:  ; 4040 $D57D Ieee::AtnInterrupt::TalkCommand
    sty $35  ; 4040: Talking
    lda $87  ; 4040: DataByte
    cmp $33  ; 4040: Ieee::TalkAddress
    bne L_E335
    sta $35  ; 4040: Talking
    sty $34  ; 4040: Listening
    beq L_E33E
L_E356:  ; 4040 $D58B Ieee::AtnInterrupt::SecondaryByte
    lda $36  ; 4040: Ieee::Addressed
    beq L_E36D
    lda $87  ; 4040: DataByte
    sta $85  ; 4040: SecondaryCommand
    pha
    and #$0F  ; 4040: F
    sta $84  ; 4040: SecondaryAddress
    pla
    and #$F0  ; 4040: F0
    cmp #$E0  ; 4040: E0
    bne L_E36D
    jsr L_EC0F
L_E36D:  ; 4040 $D5A2 Ieee::AtnInterrupt::CommandDone
    bit $0280  ; 4040: Riot2PortA
    bvc L_E36D
    jmp L_E2E9
L_E375:  ; 4040 $D5AA Ieee::AtnInterrupt::AtnReleased
    lda $34  ; 4040: Listening
    beq L_E388
    lda #$FA  ; 4040: IEEE_NRFD_OUT IEEE_ATN_ACKNOWLEDGE
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    cli
    jsr L_E39B
    jmp L_E272
L_E388:  ; 4040 $D5BD Ieee::AtnInterrupt::NotListening
    lda #$FC  ; 4040: IEEE_ATN_ACKNOWLEDGE IEEE_NDAC_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    cli
    lda $35
    beq L_E398
    jsr L_E42B
L_E398:  ; 4040 $D5CD Ieee::AtnInterrupt::ToIdle
    jmp L_E272
L_E39B:  ; 4040 $D5D0 Ieee::Listen
    lda #$04  ; 4040: IEEE_NRFD_OUT
    ora $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
L_E3A3:  ; 4040 $D5D8 Ieee::Listen::WaitForByte
    bit $0280  ; 4040: Riot2PortA
    bvs L_E3A3
    jsr L_E9AD
    bcs L_E3B2
    lda $BE,x  ; 4040: ChannelStatus
    ror a
    bcs L_E3FB
L_E3B2:  ; 4040 $D5E7 Ieee::Listen::NotWriting
    lda $85  ; 4040: SecondaryCommand
    and #$F0  ; 4040: F0
    cmp #$F0  ; 4040: F0
    beq L_E3FB
    lda $84  ; 4040: SecondaryAddress
    cmp #$01
    beq L_E3CE
L_E3C0:  ; 4040 $D5F5 Ieee::Listen::Refuse
    bit $0280  ; 4040: Riot2PortA
    bvc L_E3C0
    lda #$FD  ; 4040: IEEE_NDAC_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    rts
L_E3CE:  ; 4040 $D603 Ieee::Listen::Discard
    lda #$FB  ; 4040: IEEE_NRFD_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    lda #$FD  ; 4040: IEEE_NDAC_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
L_E3DE:  ; 4040 $D613 Ieee::Listen::DiscardReady
    bit $0280  ; 4040: Riot2PortA
    bvc L_E3DE
    lda #$02  ; 4040: IEEE_NDAC_OUT
    ora $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    lda #$04  ; 4040: IEEE_NRFD_OUT
    ora $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
L_E3F3:  ; 4040 $D628 Ieee::Listen::DiscardNext
    bit $0280  ; 4040: Riot2PortA
    bvc L_E3F3
    jmp L_E3CE
L_E3FB:  ; 4040 $D630 Ieee::Listen::NextByte
    lda #$FB  ; 4040: IEEE_NRFD_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    and #$20  ; 4040: IEEE_EOI_IN
    sta $88  ; 4040: MoreBytes
    lda $0200  ; 4040: Riot1PortA
    eor #$FF  ; 4040: FF
    sta $87  ; 4040: DataByte
    sei
    lda #$FD  ; 4040: IEEE_NDAC_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
L_E417:  ; 4040 $D64C Ieee::Listen::WaitForRelease
    bit $0280  ; 4040: Riot2PortA
    bvc L_E417
    lda #$02  ; 4040: IEEE_NDAC_OUT
    ora $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    jsr L_E7FE
    cli
    jmp L_E39B
L_E42B:  ; 4040 $D660 Ieee::Talk
    jsr L_E9B0
    bcs L_E436
L_E430:  ; 4040 $D665 Ieee::Talk::NextByte
    ldx $83  ; 4040: Channel
    lda $BE,x  ; 4040: ChannelStatus
    bmi L_E437
L_E436:  ; 4040 $D66B Ieee::Talk::NotReady
    rts
L_E437:  ; 4040 $D66C Ieee::Talk::WaitForListeners
    bit $0282  ; 4040: Riot2PortB
    bpl L_E437
    lda $10D9,x
    eor #$FF  ; 4040: FF
    sta $0202  ; 4040: Riot1PortB
    lda $BE,x  ; 4040: ChannelStatus
    ora #$E7  ; 4040: IEEE_EOI_OUT IEEE_DAV_OUT
    and $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
L_E44E:  ; 4040 $D682 Ieee::Talk::WaitForTaken
    bit $0282  ; 4040: Riot2PortB
    bpl L_E460
    bvc L_E44E
    lda #$18  ; 4040: IEEE_DAV_OUT IEEE_EOI_OUT
    ora $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
    jmp L_E272
L_E460:  ; 4040 $D694 Ieee::Talk::FetchNext
    jsr L_ECD6
L_E463:  ; 4040 $D697 Ieee::Talk::WaitForAccepted
    bit $0282  ; 4040: Riot2PortB
    bvc L_E463
    lda #$FF  ; 4040: FF
    sta $0202  ; 4040: Riot1PortB
    lda #$18  ; 4040: IEEE_DAV_OUT IEEE_EOI_OUT
    ora $0280  ; 4040: Riot2PortA
    sta $0280  ; 4040: Riot2PortA
L_E475:  ; 4040 $D6A9 Ieee::Talk::WaitForNextCycle
    bit $0282  ; 4040: Riot2PortB
    bvs L_E475
    bvc L_E430
