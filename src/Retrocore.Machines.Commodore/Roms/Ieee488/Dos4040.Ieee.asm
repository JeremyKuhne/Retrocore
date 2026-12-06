; retrocore: style=strict
; COMMODORE 4040 DOS: IEEE

.scope Ieee continued

;; TODO
;; Also: ATNIRQ (D4040)
.proc AtnInterrupt
    ldx #$FF
    txs
    lda Riot2RisingEdgeInterrupt
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA
    sta Riot2PortA
    lda #255
    sta Riot1PortB

    ;; TODO
    ;; Also: ATN10 (D4040)
    TbdAtn10:
    lda #IEEE_NDAC_OUT + IEEE_NRFD_OUT + IEEE_ATN_ACKNOWLEDGE
    ora Riot2PortA
    sta Riot2PortA

    ;; TODO
    ;; Also: ATN20 (D4040)
    TbdAtn20:
    bit Riot2PortA
    bvc NextCommand
    bmi TbdAtn20
    bpl NotListen

    ;; TODO
    ;; Also: ATN30 (D4040)
    NextCommand:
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

    ;; TODO
    ;; Also: DCDE (D4040)
    DecodeCommand:
    ldy #0
    lda DataByte
    and #%01100000
    cmp #$40
    beq TbdDcde60
    cmp #$20
    beq TbdDcde20
    cmp #$60
    beq TbdDcde70
    bne TbdDcde80

    ;; TODO
    ;; Also: DCDE20 (D4040)
    TbdDcde20:
    lda DataByte
    cmp ListenAddress
    beq TbdDcde40
    cmp #UNLISTEN
    bne TbdDcde30
    sty Listening

    ;; TODO
    ;; Also: DCDE30 (D4040)
    TbdDcde30:
    sty Addressed
    jmp TbdDcde80

    ;; TODO
    ;; Also: DCDE40 (D4040)
    TbdDcde40:
    sta Listening
    sty Talking

    ;; TODO
    ;; Also: DCDE50 (D4040)
    TbdDcde50:
    lda #32
    sta SecondaryAddress
    sta SecondaryCommand
    sta Addressed
    bne TbdDcde80

    ;; TODO
    ;; Also: DCDE60 (D4040)
    TbdDcde60:
    sty Talking
    lda DataByte
    cmp TalkAddress
    bne TbdDcde30
    sta Talking
    sty Listening
    beq TbdDcde50

    ;; TODO
    ;; Also: DCDE70 (D4040)
    TbdDcde70:
    lda Addressed
    beq TbdDcde80
    lda DataByte
    sta SecondaryCommand
    pha
    and #$F
    sta SecondaryAddress
    pla
    and #$F0
    cmp #$E0
    bne TbdDcde80
    jsr Files::Close

    ;; TODO
    ;; Also: DCDE80 (D4040)
    TbdDcde80:

    ;; TODO
    ;; Also: ATN40 (D4040)
    NotUntalk:
    bit Riot2PortA
    bvc NotUntalk
    jmp TbdAtn10

    ;; TODO
    ;; Also: ATN50 (D4040)
    NotListen:
    lda Listening
    beq TbdAtn60
    lda #255 - IEEE_NRFD_OUT - IEEE_ATN_ACKNOWLEDGE
    and Riot2PortA
    sta Riot2PortA
    cli
    jsr Listen
    jmp Idle::Loop

    ;; TODO
    ;; Also: ATN60 (D4040)
    TbdAtn60:
    lda #255 - IEEE_ATN_ACKNOWLEDGE - IEEE_NDAC_OUT
    and Riot2PortA
    sta Riot2PortA
    lda Talking
    beq TbdAtn70
    cli
    jsr Talk

    ;; TODO
    ;; Also: ATN70 (D4040)
    TbdAtn70:
    jmp Idle::Loop
.endproc

;; TODO
;; Also: LISTEN (D4040)
.proc Listen
    lda #IEEE_NRFD_OUT
    ora Riot2PortA
    sta Riot2PortA

    ;; TODO
    ;; Also: LSN10 (D4040)
    TbdLsn10:
    bit Riot2PortA
    bvs TbdLsn10
    jsr Files::FindWriteChannel
    bcs NotWriting
    lda ChannelStatus,x
    ror a
    bcs NextByte

    ;; TODO
    ;; Also: LSN15 (D4040)
    NotWriting:
    lda SecondaryCommand
    and #$F0
    cmp #$F0
    beq NextByte

    ;; TODO
    ;; Also: LSN20 (D4040)
    TbdLsn20:
    lda SecondaryAddress
    cmp #1
    beq TbdLsn25

    ;; TODO
    ;; Also: LSN21 (D4040)
    TbdLsn21:
    bit Riot2PortA
    bvc TbdLsn21
    lda #255 - IEEE_NDAC_OUT
    and Riot2PortA
    sta Riot2PortA
    rts

    ;; TODO
    ;; Also: LSN25 (D4040)
    TbdLsn25:
    lda #255 - IEEE_NRFD_OUT
    and Riot2PortA
    sta Riot2PortA
    lda #255 - IEEE_NDAC_OUT
    and Riot2PortA
    sta Riot2PortA

    ;; TODO
    ;; Also: LSN26 (D4040)
    TbdLsn26:
    bit Riot2PortA
    bvc TbdLsn26
    lda #IEEE_NDAC_OUT
    ora Riot2PortA
    sta Riot2PortA
    lda #IEEE_NRFD_OUT
    ora Riot2PortA
    sta Riot2PortA

    ;; TODO
    ;; Also: LSN28 (D4040)
    TbdLsn28:
    bit Riot2PortA
    bvc TbdLsn28
    jmp TbdLsn25

    ;; TODO
    ;; Also: LSN30 (D4040)
    NextByte:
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

    ;; TODO
    ;; Also: LSN40 (D4040)
    TbdLsn40:
    bit Riot2PortA
    bvc TbdLsn40
    lda #IEEE_NDAC_OUT
    ora Riot2PortA
    sta Riot2PortA
    jsr Files::AcceptByte

    ;; TODO
    ;; Also: LSTRTN (D4040)
    ToListen:
    cli
    jmp Listen
.endproc

;; TODO
;; Also: TALK (D4040)
.proc Talk
    jsr Files::FindReadChannel
    bcs NotReady

    ;; TODO
    ;; Also: TALK1 (D4040)
    NextByte:
    ldx Channel
    lda ChannelStatus,x
    bmi TbdTlk10

    ;; TODO
    ;; Also: NOTLK (D4040)
    NotReady:
    rts

    ;; TODO
    ;; Also: TLK10 (D4040)
    TbdTlk10:
    bit Riot2PortB
    bpl TbdTlk10
    lda ChannelByte,x
    eor #$FF
    sta Riot1PortB
    lda ChannelStatus,x
    ora #255 - IEEE_EOI_OUT - IEEE_DAV_OUT
    and Riot2PortA
    sta Riot2PortA

    ;; TODO
    ;; Also: TLK20 (D4040)
    TbdTlk20:
    bit Riot2PortB
    bpl TbdTlk30
    bvc TbdTlk20
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA
    sta Riot2PortA
    jmp Idle::Loop

    ;; TODO
    ;; Also: TLK30 (D4040)
    TbdTlk30:
    jsr Files::NextByte

    ;; TODO
    ;; Also: TLK35 (D4040)
    TbdTlk35:
    bit Riot2PortB
    bvc TbdTlk35

    ;; TODO
    ;; Also: TLKRTN (D4040)
    ReleaseLines:
    lda #$FF
    sta Riot1PortB
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA
    sta Riot2PortA

    ;; TODO
    ;; Also: TLK40 (D4040)
    TbdTlk40:
    bit Riot2PortB
    bvs TbdTlk40
    bvc NextByte
.endproc

.endscope

