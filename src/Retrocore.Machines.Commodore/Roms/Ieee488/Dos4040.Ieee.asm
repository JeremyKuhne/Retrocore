; retrocore: style=strict
; COMMODORE 4040 DOS: THE IEEE-488 BUS ($D50B-$D6AF; $D50A-$D6AE IN REVISION 2)
;
; The drive as a device on the PET's IEEE-488 bus (docs/Pet.md has the PET's side). The bus has eight data lines and
; five control lines, all open collector, so a line is low while any device holds it low; a data bit of 1 is a low
; line, so the DOS inverts each byte it reads or sends (<Riot1PortA>, <Riot1PortB>). The PET is the controller: it
; holds ATN low to send commands, which every device must take, and then lets one device talk and others listen.
;
; A byte moves with three lines, from one talker to every listener:
; - NRFD (not ready for data): each listener lets it go when it is ready; while any holds it low, the talker waits.
; - DAV (data valid): the talker puts the byte on the data lines, then pulls DAV low; with the last byte it also pulls
;   EOI (end or identify) low.
; - NDAC (data not accepted): each listener pulls NRFD low, takes the byte and lets NDAC go; once every listener has,
;   NDAC goes high, and the talker lets DAV go. The listeners then pull NDAC low again, ready for the next.
; A talker that sees NRFD and NDAC both high has no listener at all.
;
; The handshake lines are on RIOT 2's port A (<Riot2PortA>, the IEEE_ bits) and NRFD's and NDAC's levels also on its
; port B (<Riot2PortB>), where BIT takes them into negative and overflow. ATN is answered twice: the board's gates hold
; NRFD and NDAC low as soon as the PET pulls ATN, until the DOS sets ATNA to match (Cbm4040.cs), and ATN's falling edge
; (a rising edge on PA7, which reads ATN inverted) interrupts the DOS (<AtnInterrupt>), whatever it was doing.

.scope Ieee continued

;; The secondary address a LISTEN or TALK sets until a secondary address follows: above <LAST_SECONDARY>, so the channel
;; tables take it modulo 16, as 0, and a data byte, not OPEN or CLOSE.
DEFAULT_SECONDARY = 32

;; The ATN interrupt, the IRQ, which takes the PET's commands. It drops whatever the DOS was doing (a new stack), lets
;; the bus's lines go, and takes each byte the PET sends under ATN: its own LISTEN or TALK addresses it (and makes it
;; the listener or the talker), any other LISTEN, TALK, <UNLISTEN> or UNTALK unaddresses it (<UNLISTEN> also stops it
;; listening, and any TALK or UNTALK not its own stops it talking), and a secondary address while addressed sets
;; <SecondaryAddress>, closing the channel when it is CLOSE's. When the PET lets ATN go, the drive listens (<Listen>),
;; talks (<Talk>) or does neither, and goes to the idle loop. Never returns: it ends in <Idle::Loop>.
;; Out: Listening, Talking, Addressed, SecondaryAddress, SecondaryCommand = as the commands set them
;; Also: ATNIRQ (D4040)
.proc AtnInterrupt
    ldx #$FF
    txs

    ; Reading the flags clears ATN's interrupt.
    lda Riot2RisingEdgeInterrupt

    ; DAV, EOI and the data lines let go, in case the drive was talking.
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA
    sta Riot2PortA
    lda #255
    sta Riot1PortB

    ;; Ready for a command byte: ATNA set to match ATN, NRFD let go (ready), NDAC held low (not yet accepted).
    ;; Also: ATN10 (D4040)
    Acknowledge:
    lda #IEEE_NDAC_OUT + IEEE_NRFD_OUT + IEEE_ATN_ACKNOWLEDGE
    ora Riot2PortA
    sta Riot2PortA

    ;; Waits for a byte (DAV low) while ATN is held; when ATN goes, the commands are over.
    ;; Also: ATN20 (D4040)
    WaitForCommand:
    bit Riot2PortA
    bvc NextCommand
    bmi WaitForCommand
    bpl AtnReleased

    ;; Takes the byte: NRFD low (busy), EOI's state, the byte inverted from the data lines, then NDAC let go
    ;; (accepted).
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

    ;; Decodes the command by its kind, bits 5 and 6 (Y is 0 for the flags cleared).
    ;; Also: DCDE (D4040)
    DecodeCommand:
    ldy #0
    lda DataByte
    and #COMMAND_KIND
    cmp #KIND_TALK
    beq TalkCommand
    cmp #KIND_LISTEN
    beq ListenCommand
    cmp #KIND_SECONDARY
    beq SecondaryByte
    bne CommandDone

    ;; LISTEN: its own makes it the listener; <UNLISTEN> stops it listening; any other only unaddresses it.
    ;; Also: DCDE20 (D4040)
    ListenCommand:
    lda DataByte
    cmp ListenAddress
    beq OwnListen
    cmp #UNLISTEN
    bne Unaddressed
    sty Listening

    ;; No longer addressed: the secondary addresses that follow aren't its.
    ;; Also: DCDE30 (D4040)
    Unaddressed:
    sty Addressed
    jmp CommandDone

    ;; Its own LISTEN: listening, not talking.
    ;; Also: DCDE40 (D4040)
    OwnListen:
    sta Listening
    sty Talking

    ;; Addressed, with no secondary address yet.
    ;; Also: DCDE50 (D4040)
    DefaultSecondary:
    lda #DEFAULT_SECONDARY
    sta SecondaryAddress
    sta SecondaryCommand
    sta Addressed
    bne CommandDone

    ;; TALK: any TALK or UNTALK stops it talking; its own makes it the talker, and stops it listening.
    ;; Also: DCDE60 (D4040)
    TalkCommand:
    sty Talking
    lda DataByte
    cmp TalkAddress
    bne Unaddressed
    sta Talking
    sty Listening
    beq DefaultSecondary            ; always: the CMP found them equal

    ;; A secondary address, its own once addressed: the byte, its address, and CLOSE's at once.
    ;; Also: DCDE70 (D4040)
    SecondaryByte:
    lda Addressed
    beq CommandDone
    lda DataByte
    sta SecondaryCommand
    pha
    and #$F
    sta SecondaryAddress
    pla
    and #$F0
    cmp #SECONDARY_CLOSE
    bne CommandDone
    jsr Files::Close

    ;; Waits for the PET to let DAV go, then takes the next command.
    ;; Also: DCDE80 (D4040)
    ;; Also: ATN40 (D4040)
    CommandDone:
    bit Riot2PortA
    bvc CommandDone
    jmp Acknowledge

    ;; ATN is gone. The listener: ATNA cleared to match, NRFD held low until <Listen> is ready, and interrupts on.
    ;; Also: ATN50 (D4040)
    AtnReleased:
    lda Listening
    beq NotListening
    lda #255 - IEEE_NRFD_OUT - IEEE_ATN_ACKNOWLEDGE
    and Riot2PortA
    sta Riot2PortA
    cli
    jsr Listen
    jmp Idle::Loop

    ;; Otherwise ATNA cleared and NDAC let go, and the talker talks.
    ;; Also: ATN60 (D4040)
    NotListening:
    lda #255 - IEEE_ATN_ACKNOWLEDGE - IEEE_NDAC_OUT
    and Riot2PortA
    sta Riot2PortA
    lda Talking
    beq ToIdle
    cli
    jsr Talk

    ;; Also: ATN70 (D4040)
    ToIdle:
    jmp Idle::Loop
.endproc

;; Listens: takes each byte the PET sends, as a listener, for the channel the secondary address writes to (or an OPEN's
;; name), and stores it (<Files::AcceptByte>), until ATN interrupts it. Without a channel to write to: on secondary
;; address 1, which SAVE uses, it takes every byte and drops it, until ATN, so that a SAVE whose file didn't open runs
;; to its end; on any other it doesn't take the first byte, holding NDAC low until the PET gives up and lets DAV
;; go, and returns: the only way it returns, as ATN's interrupt ends it otherwise. Interrupts are off from taking a byte
;; to storing it, so an ATN doesn't cut a byte's storing short.
;; In: SecondaryAddress, SecondaryCommand = from the ATN commands
;; Also: LISTEN (D4040)
.proc Listen
    ; Ready for a byte: NRFD let go.
    lda #IEEE_NRFD_OUT
    ora Riot2PortA
    sta Riot2PortA

    ;; Waits for the byte (DAV low).
    ;; Also: LSN10 (D4040)
    WaitForByte:
    bit Riot2PortA
    bvs WaitForByte

    ; A channel open to write to, ready to listen, takes it.
    jsr Files::FindWriteChannel
    bcs NotWriting
    lda ChannelStatus,x
    ror a
    bcs NextByte

    ;; So does an OPEN's name.
    ;; Also: LSN15 (D4040)
    NotWriting:
    lda SecondaryCommand
    and #$F0
    cmp #SECONDARY_OPEN
    beq NextByte

    ;; No channel: secondary address 1's bytes are dropped.
    ;; Also: LSN20 (D4040)
    NoChannel:
    lda SecondaryAddress
    cmp #1
    beq Discard

    ;; Any other's byte is refused: waits for the PET to let DAV go, then lets NDAC go, and returns.
    ;; Also: LSN21 (D4040)
    Refuse:
    bit Riot2PortA
    bvc Refuse
    lda #255 - IEEE_NDAC_OUT
    and Riot2PortA
    sta Riot2PortA
    rts

    ;; Drops bytes until ATN: NRFD low and NDAC let go (accepted)...
    ;; Also: LSN25 (D4040)
    Discard:
    lda #255 - IEEE_NRFD_OUT
    and Riot2PortA
    sta Riot2PortA
    lda #255 - IEEE_NDAC_OUT
    and Riot2PortA
    sta Riot2PortA

    ;; ...then, once DAV is high, NDAC low and NRFD let go (ready).
    ;; Also: LSN26 (D4040)
    DiscardReady:
    bit Riot2PortA
    bvc DiscardReady
    lda #IEEE_NDAC_OUT
    ora Riot2PortA
    sta Riot2PortA
    lda #IEEE_NRFD_OUT
    ora Riot2PortA
    sta Riot2PortA

    ;; Waits for DAV high, as it already is, so the loop runs freely: NDAC is let go again at once, before the PET has
    ;; put the next byte, which the PET then finds accepted as soon as it pulls DAV. The bytes are dropped all the same.
    ;; Also: LSN28 (D4040)
    DiscardNext:
    bit Riot2PortA
    bvc DiscardNext
    jmp Discard

    ;; Takes the byte: NRFD low (busy), EOI's state, the byte inverted from the data lines, then, with interrupts off,
    ;; NDAC let go (accepted).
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

    ;; Waits for the PET to let DAV go, holds NDAC low for the next byte, and stores this one.
    ;; Also: LSN40 (D4040)
    WaitForRelease:
    bit Riot2PortA
    bvc WaitForRelease
    lda #IEEE_NDAC_OUT
    ora Riot2PortA
    sta Riot2PortA
    jsr Files::AcceptByte

    ;; Interrupts on, and the next byte.
    ;; Also: LSTRTN (D4040)
    ToListen:
    cli
    jmp Listen
.endproc

;; Talks: sends the bytes of the channel the secondary address reads, as the talker, each fetched ahead
;; (<Files::NextByte>), the last with EOI, until the channel has no more, ATN interrupts it, or no listener is left.
;; It returns when the channel isn't ready or has sent its last byte, and with no listener left jumps to <Idle::Loop>.
;; In: SecondaryAddress = from the ATN commands
;; Also: TALK (D4040)
.proc Talk
    jsr Files::FindReadChannel
    bcs NotReady

    ;; Sends the channel's next byte, if it has one (status bit 7).
    ;; Also: TALK1 (D4040)
    NextByte:
    ldx Channel
    lda ChannelStatus,x
    bmi WaitForListeners

    ;; Also: NOTLK (D4040)
    NotReady:
    rts

    ;; Waits for every listener to be ready (NRFD high), puts the byte on the data lines, and pulls DAV, with EOI unless
    ;; the status's <CHANNEL_MORE> bit, EOI's own bit, is set.
    ;; Also: TLK10 (D4040)
    WaitForListeners:
    bit Riot2PortB
    bpl WaitForListeners
    lda ChannelByte,x
    eor #$FF
    sta Riot1PortB
    .assert CHANNEL_MORE = IEEE_EOI_OUT, "A channel's CHANNEL_MORE bit keeps EOI high."
    lda ChannelStatus,x
    ora #255 - IEEE_EOI_OUT - IEEE_DAV_OUT
    and Riot2PortA
    sta Riot2PortA

    ;; Waits for the listeners to start taking it (NRFD low). NRFD and NDAC both high means no listener: DAV and EOI
    ;; are let go, and the drive goes idle.
    ;; Also: TLK20 (D4040)
    WaitForTaken:
    bit Riot2PortB
    bpl FetchNext
    bvc WaitForTaken
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA
    sta Riot2PortA
    jmp Idle::Loop

    ;; Fetches the next byte meanwhile.
    ;; Also: TLK30 (D4040)
    FetchNext:
    jsr Files::NextByte

    ;; Waits for every listener to accept it (NDAC high).
    ;; Also: TLK35 (D4040)
    WaitForAccepted:
    bit Riot2PortB
    bvc WaitForAccepted

    ;; Lets the data lines, DAV and EOI go.
    ;; Also: TLKRTN (D4040)
    ReleaseLines:
    lda #$FF
    sta Riot1PortB
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT
    ora Riot2PortA
    sta Riot2PortA

    ;; Waits for the listeners to pull NDAC low again, then sends the next.
    ;; Also: TLK40 (D4040)
    WaitForNextCycle:
    bit Riot2PortB
    bvs WaitForNextCycle
    bvc NextByte
.endproc

.endscope
