; retrocore: style=strict
; COMMODORE 4040 DOS: IEEE

.scope Ieee continued

;; TODO ATNIRQ
;; Also: ATNIRQ (D4040)
.proc AtnInterrupt
    ldx #$FF
    txs
    lda Riot2RisingEdgeInterrupt ; clear irq flag
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA ; free control lines
    sta Riot2PortA
    lda #255
    sta Riot1PortB ; free data lines

    ;; TODO ATN10
    ;; Also: ATN10 (D4040)
    TbdAtn10:
    lda #IEEE_NDAC_OUT + IEEE_NRFD_OUT + IEEE_ATN_ACKNOWLEDGE
    ora Riot2PortA
    sta Riot2PortA

    ;; TODO ATN20
    ;; Also: ATN20 (D4040)
    TbdAtn20:
    bit Riot2PortA
    bvc NextCommand ; dav lo
    bmi TbdAtn20 ; atn lo atni hi
    bpl NotListen ; atn hi

    ;; TODO ATN30
    ;; Also: ATN30 (D4040)
    NextCommand:
    lda #255 - IEEE_NRFD_OUT ; nrfd lo
    and Riot2PortA
    sta Riot2PortA
    and #IEEE_EOI_IN
    sta MoreBytes ; save eoi
    lda Riot1PortA
    eor #$FF
    sta DataByte ; save command
    lda #255 - IEEE_NDAC_OUT ; ndac hi
    and Riot2PortA
    sta Riot2PortA

    ;; TODO DCDE
    ;; Also: DCDE (D4040)
    DecodeCommand:
    ldy #0
    lda DataByte
    and #%01100000
    cmp #$40 ; talk?
    beq TbdDcde60
    cmp #$20 ; listen?
    beq TbdDcde20
    cmp #$60 ; secondary?
    beq TbdDcde70
    bne TbdDcde80 ; other

    ;; TODO DCDE20
    ;; Also: DCDE20 (D4040)
    TbdDcde20:
    lda DataByte
    cmp ListenAddress
    beq TbdDcde40 ; my listen address
    cmp #UNLISTEN
    bne TbdDcde30
    sty Listening

    ;; TODO DCDE30
    ;; Also: DCDE30 (D4040)
    TbdDcde30:
    sty Addressed ; not primary addrsed
    jmp TbdDcde80

    ;; TODO DCDE40
    ;; Also: DCDE40 (D4040)
    TbdDcde40:
    sta Listening
    sty Talking

    ;; TODO DCDE50
    ;; Also: DCDE50 (D4040)
    TbdDcde50:
    lda #32
    sta SecondaryAddress ; default sa
    sta SecondaryCommand
    sta Addressed ; primary addressed
    bne TbdDcde80

    ;; TODO DCDE60
    ;; Also: DCDE60 (D4040)
    TbdDcde60:
    sty Talking
    lda DataByte
    cmp TalkAddress
    bne TbdDcde30
    sta Talking
    sty Listening
    beq TbdDcde50

    ;; TODO DCDE70
    ;; Also: DCDE70 (D4040)
    TbdDcde70:
    lda Addressed
    beq TbdDcde80 ; not addressed
    lda DataByte
    sta SecondaryCommand
    pha
    and #$F
    sta SecondaryAddress
    pla
    and #$F0 ; close?
    cmp #$E0
    bne TbdDcde80
    jsr Files::Close

    ;; TODO DCDE80
    ;; Also: DCDE80 (D4040)
    TbdDcde80:

    ;; TODO ATN40
    ;; Also: ATN40 (D4040)
    NotUntalk:
    bit Riot2PortA
    bvc NotUntalk
    jmp TbdAtn10

    ;; TODO ATN50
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

    ;; TODO ATN60
    ;; Also: ATN60 (D4040)
    TbdAtn60:
    lda #255 - IEEE_ATN_ACKNOWLEDGE - IEEE_NDAC_OUT
    and Riot2PortA
    sta Riot2PortA
    lda Talking
    beq TbdAtn70
    cli
    jsr Talk

    ;; TODO ATN70
    ;; Also: ATN70 (D4040)
    TbdAtn70:
    jmp Idle::Loop
.endproc

;; TODO LISTEN
;; Also: LISTEN (D4040)
.proc Listen
    lda #IEEE_NRFD_OUT ; rfd: hi
    ora Riot2PortA
    sta Riot2PortA

    ;; TODO LSN10
    ;; Also: LSN10 (D4040)
    TbdLsn10:
    bit Riot2PortA ; dav: lo
    bvs TbdLsn10
    jsr Files::FindWriteChannel ; was ldx sa
    bcs NotWriting
    lda ChannelStatus,x
    ror a ; ok, open for listen
    bcs NextByte

    ;; TODO LSN15
    ;; Also: LSN15 (D4040)
    NotWriting:
    lda SecondaryCommand ; was txa
    and #$F0 ; sa=open?
    cmp #$F0
    beq NextByte

    ;; TODO LSN20
    ;; Also: LSN20 (D4040)
    TbdLsn20:
    lda SecondaryAddress
    cmp #1
    beq TbdLsn25

    ;; TODO LSN21
    ;; Also: LSN21 (D4040)
    TbdLsn21:
    bit Riot2PortA
    bvc TbdLsn21
    lda #255 - IEEE_NDAC_OUT
    and Riot2PortA
    sta Riot2PortA
    rts

    ;; TODO LSN25
    ;; Also: LSN25 (D4040)
    TbdLsn25:
    lda #255 - IEEE_NRFD_OUT ; accept all data
    and Riot2PortA
    sta Riot2PortA ; rfd low
    lda #255 - IEEE_NDAC_OUT
    and Riot2PortA ; dac hi
    sta Riot2PortA

    ;; TODO LSN26
    ;; Also: LSN26 (D4040)
    TbdLsn26:
    bit Riot2PortA ; dav hi
    bvc TbdLsn26
    lda #IEEE_NDAC_OUT
    ora Riot2PortA ; dac low
    sta Riot2PortA
    lda #IEEE_NRFD_OUT ; rfd hi
    ora Riot2PortA
    sta Riot2PortA

    ;; TODO LSN28
    ;; Also: LSN28 (D4040)
    TbdLsn28:
    bit Riot2PortA ; wait dav low
    bvc TbdLsn28
    jmp TbdLsn25 ; do until atn pulled

    ;; TODO LSN30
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

    ;; TODO LSN40
    ;; Also: LSN40 (D4040)
    TbdLsn40:
    bit Riot2PortA
    bvc TbdLsn40
    lda #IEEE_NDAC_OUT
    ora Riot2PortA
    sta Riot2PortA
    jsr Files::AcceptByte

    ;; TODO LSTRTN
    ;; Also: LSTRTN (D4040)
    ToListen:
    cli
    jmp Listen
.endproc

;; TODO TALK
;; Also: TALK (D4040)
.proc Talk
    jsr Files::FindReadChannel
    bcs NotReady ; test if channel ready

    ;; TODO TALK1
    ;; Also: TALK1 (D4040)
    NextByte:
    ldx Channel
    lda ChannelStatus,x
    bmi TbdTlk10

    ;; TODO NOTLK
    ;; Also: NOTLK (D4040)
    NotReady:
    rts

    ;; TODO TLK10
    ;; Also: TLK10 (D4040)
    TbdTlk10:
    bit Riot2PortB ; rfd: hi
    bpl TbdTlk10
    lda ChannelByte,x
    eor #$FF
    sta Riot1PortB
    lda ChannelStatus,x
    ora #255 - IEEE_EOI_OUT - IEEE_DAV_OUT ; dav: lo
    and Riot2PortA
    sta Riot2PortA

    ;; TODO TLK20
    ;; Also: TLK20 (D4040)
    TbdTlk20:
    bit Riot2PortB
    bpl TbdTlk30
    bvc TbdTlk20
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA
    sta Riot2PortA
    jmp Idle::Loop

    ;; TODO TLK30
    ;; Also: TLK30 (D4040)
    TbdTlk30:
    jsr Files::NextByte

    ;; TODO TLK35
    ;; Also: TLK35 (D4040)
    TbdTlk35:
    bit Riot2PortB
    bvc TbdTlk35

    ;; TODO TLKRTN
    ;; Also: TLKRTN (D4040)
    ReleaseLines:
    lda #$FF
    sta Riot1PortB
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA
    sta Riot2PortA

    ;; TODO TLK40
    ;; Also: TLK40 (D4040)
    TbdTlk40:
    bit Riot2PortB
    bvs TbdTlk40
    bvc NextByte
.endproc

.endscope

