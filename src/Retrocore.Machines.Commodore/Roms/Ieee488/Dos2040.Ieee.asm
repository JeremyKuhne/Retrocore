; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE IEEE-488 BUS ($E2D6-$E47B)

.scope Ieee continued

;; TODO
.proc AtnInterrupt
        ldx #$FF
        txs
        lda Riot2RisingEdgeInterrupt
        lda #IEEE_DAV_OUT + IEEE_EOI_OUT
        ora Riot2PortA
        sta Riot2PortA
        lda #255
        sta Riot1PortB
    L_E2E9:  ; 4040: Acknowledge
        lda #IEEE_NDAC_OUT + IEEE_NRFD_OUT + IEEE_ATN_ACKNOWLEDGE
        ora Riot2PortA
        sta Riot2PortA
    L_E2F1:  ; 4040: WaitForCommand
        bit Riot2PortA
        bvc L_E2FA
        bmi L_E2F1
        bpl L_E375
    L_E2FA:  ; 4040: NextCommand
        lda #255 - IEEE_NRFD_OUT
        and Riot2PortA
        sta Riot2PortA
        and #IEEE_EOI_IN
        sta MoreBytes
        lda Riot1PortA
        eor #$FF
        sta DataByte
        lda #255 - IEEE_NDAC_OUT
        and Riot2PortA
        sta Riot2PortA
        ldy #0
        lda DataByte
        and #COMMAND_KIND
        cmp #KIND_TALK
        beq L_E348
        cmp #KIND_LISTEN
        beq L_E329
        cmp #KIND_SECONDARY
        beq L_E356
        bne L_E36D
    L_E329:  ; 4040: ListenCommand
        lda DataByte
        cmp ListenAddress
        beq L_E33A
        cmp #UNLISTEN
        bne L_E335
        sty Listening
    L_E335:  ; 4040: Unaddressed
        sty Addressed
        jmp L_E36D
    L_E33A:  ; 4040: OwnListen
        sta Listening
        sty Talking
    L_E33E:  ; 4040: DefaultSecondary
        lda #DEFAULT_SECONDARY
        sta SecondaryAddress
        sta SecondaryCommand
        sta Addressed
        bne L_E36D
    L_E348:  ; 4040: TalkCommand
        sty Talking
        lda DataByte
        cmp TalkAddress
        bne L_E335
        sta Talking
        sty Listening
        beq L_E33E
    L_E356:  ; 4040: SecondaryByte
        lda Addressed
        beq L_E36D
        lda DataByte
        sta SecondaryCommand
        pha
        and #$F
        sta SecondaryAddress
        pla
        and #$F0
        cmp #SECONDARY_CLOSE
        bne L_E36D
        jsr Files::Close
    L_E36D:  ; 4040: CommandDone
        bit Riot2PortA
        bvc L_E36D
        jmp L_E2E9
    L_E375:  ; 4040: AtnReleased
        lda Listening
        beq L_E388
        lda #255 - IEEE_NRFD_OUT - IEEE_ATN_ACKNOWLEDGE
        and Riot2PortA
        sta Riot2PortA
        cli
        jsr Listen
        jmp Idle::Loop
    L_E388:  ; 4040: NotListening
        lda #255 - IEEE_ATN_ACKNOWLEDGE - IEEE_NDAC_OUT
        and Riot2PortA
        sta Riot2PortA
        cli
        lda Talking
        beq L_E398
        jsr Talk
    L_E398:  ; 4040: ToIdle
        jmp Idle::Loop
.endproc

;; TODO
.proc Listen
        lda #IEEE_NRFD_OUT
        ora Riot2PortA
        sta Riot2PortA
    L_E3A3:  ; 4040: WaitForByte
        bit Riot2PortA
        bvs L_E3A3
        jsr Files::FindWriteChannel
        bcs L_E3B2
        lda ChannelStatus,x
        ror a
        bcs L_E3FB
    L_E3B2:  ; 4040: NotWriting
        lda SecondaryCommand
        and #$F0
        cmp #SECONDARY_OPEN
        beq L_E3FB
        lda SecondaryAddress
        cmp #1
        beq L_E3CE
    L_E3C0:  ; 4040: Refuse
        bit Riot2PortA
        bvc L_E3C0
        lda #255 - IEEE_NDAC_OUT
        and Riot2PortA
        sta Riot2PortA
        rts
    L_E3CE:  ; 4040: Discard
        lda #255 - IEEE_NRFD_OUT
        and Riot2PortA
        sta Riot2PortA
        lda #255 - IEEE_NDAC_OUT
        and Riot2PortA
        sta Riot2PortA
    L_E3DE:  ; 4040: DiscardReady
        bit Riot2PortA
        bvc L_E3DE
        lda #IEEE_NDAC_OUT
        ora Riot2PortA
        sta Riot2PortA
        lda #IEEE_NRFD_OUT
        ora Riot2PortA
        sta Riot2PortA
    L_E3F3:  ; 4040: DiscardNext
        bit Riot2PortA
        bvc L_E3F3
        jmp L_E3CE
    L_E3FB:  ; 4040: NextByte
        lda #255 - IEEE_NRFD_OUT
        and Riot2PortA
        sta Riot2PortA
        and #IEEE_EOI_IN
        sta MoreBytes
        lda Riot1PortA
        eor #$FF
        sta DataByte
        sei
        lda #255 - IEEE_NDAC_OUT
        and Riot2PortA
        sta Riot2PortA
    L_E417:  ; 4040: WaitForRelease
        bit Riot2PortA
        bvc L_E417
        lda #IEEE_NDAC_OUT
        ora Riot2PortA
        sta Riot2PortA
        jsr Files::AcceptByte
        cli
        jmp Listen
.endproc

;; TODO
.proc Talk
        jsr Files::FindReadChannel
        bcs L_E436
    L_E430:  ; 4040: NextByte
        ldx Channel
        lda ChannelStatus,x
        bmi L_E437
    L_E436:  ; 4040: NotReady
        rts
    L_E437:  ; 4040: WaitForListeners
        bit Riot2PortB
        bpl L_E437
        lda ChannelByte,x
        eor #$FF
        sta Riot1PortB
        lda ChannelStatus,x
        ora #255 - IEEE_EOI_OUT - IEEE_DAV_OUT
        and Riot2PortA
        sta Riot2PortA
    L_E44E:  ; 4040: WaitForTaken
        bit Riot2PortB
        bpl L_E460
        bvc L_E44E
        lda #IEEE_DAV_OUT + IEEE_EOI_OUT
        ora Riot2PortA
        sta Riot2PortA
        jmp Idle::Loop
    L_E460:  ; 4040: FetchNext
        jsr Files::NextByte
    L_E463:  ; 4040: WaitForAccepted
        bit Riot2PortB
        bvc L_E463
        lda #$FF
        sta Riot1PortB
        lda #IEEE_DAV_OUT + IEEE_EOI_OUT
        ora Riot2PortA
        sta Riot2PortA
    L_E475:  ; 4040: WaitForNextCycle
        bit Riot2PortB
        bvs L_E475
        bvc L_E430
.endproc

.endscope
