; retrocore: style=strict
;; The packets that wait for their protocols ($3343-$343B).

;; Puts the packet that <ReceivePacket> read in the queue: its length, what is left of its checksum, and its header.
;; Then it finds room for the next one.
;; In: Y = the end of the data
;; Entry:
;;   FindRoom = finds room, for <DropPacket>
;; Out: A = 8 bits wide
.proc StorePacket
    .a8
    ; Y is the end of the data and its check bytes, from <BufferRoom>. One of the two bytes is off already.
    rep #%00100000
    .a16
    ldx NewPacket
    dey
    tya
    sec
    sbc BufferRoom
    sta a:PacketLength,x
    lda [PacketPointer],y
    and #$00FF
    pha

    ; The sum has the first check byte: takes it out, a turn back.
    lda ReceivedSum
    ror a
    php
    rol a
    plp
    ror a
    sec
    sbc 1,s
    sta a:PacketSum,x
    pla
    lda ReceivedHeader
    sta a:PacketLinkHeader,x
    sep #%00100000
    .a8
    lda ReceivedHeader + 2
    sta a:PacketLinkHeader + 2,x
    rep #%00100000
    .a16

    ; The next packet starts after this one's data.
    tya
    clc
    adc BufferEnd
    clc
    adc #PACKET_ROOM
    sta BufferEnd
    bmi FindRoom
    lda #.loword(PACKET_MEMORY + PACKET_ROOM)
    sta BufferEnd
    sep #%00100000
    .a8
    inc QueueWraps

    ;; Finds room for the next packet.
    FindRoom:
    sep #%00100000
    ldx NewPacket

    ; There is room when the queue has not wrapped, or when the first packet is not in the way.
    lda QueueWraps
    rep #%00100001
    .a16
    beq SetRoom
    ldy FirstPacket
    cpy BufferEnd
    bcs SetRoom
    lda #0
    sta a:PacketNext,x
    sta BufferRoom
    bra Return

    ;; There is room.
    SetRoom:
    sec
    lda BufferEnd
    sbc #PACKET_ROOM
    sta a:PacketNext,x
    sta NewPacket
    tax
    stz a:PacketNext,x
    lda #-PACKET_DATA_ROOM & $FFFF
    sta BufferRoom

    ;; Returns with an 8-bit A.
    Return:
    sep #%00100000
    .a8
    rts
.endproc
.a16

;; Takes the first packet out of the queue.
.proc DropPacket
    .a8
    ldx FirstPacket
    ldy a:PacketNext,x
    cpy FirstPacket
    bcs SetFirst
    stz QueueWraps

    ;; The next packet is the first.
    SetFirst:
    sty FirstPacket
    ldy BufferRoom
    beq StorePacket::FindRoom
    rts
.endproc
.a16

;; Gives each packet in the queue to its protocol's routine, unless the work is held. The routine takes the packet out.
;; Far: a jsl calls it.
.proc GivePackets
    .a8
    php

    ;; Goes on with the next packet.
    NextPacket:
    lda HeldWork
    cmp #1
    bne Return
    rep #%00100000
    .a16
    ldx FirstPacket
    lda a:PacketNext,x
    bne GivePacket

    ;; Returns.
    Return:
    plp
    .a8
    rtl

    ;; Finds the packet's protocol.
    GivePacket:
    .a16
    stx PacketEntry
    lda a:PacketLength,x
    sta BytesLeft
    txa
    clc
    adc #PacketLinkHeader + 3
    sta ReadPlace
    sep #%00100000
    .a8
    lda a:PacketLinkHeader + 2,x
    jsr FindProtocol
    bcc GiveToAny
    rep #%00100000
    .a16
    ldy ProtocolBanks,x
    lda ProtocolRoutines,x

    ;; Calls the routine.
    CallProtocol:
    sta NetworkRoutine
    sty NetworkRoutine + 2
    jsl l:FIRMWARE_BANK + RunRoutine
    sep #%00100000
    .a8
    rep #%00010000
    bra NextPacket

    ;; The kind has no routine: takes the one for any kind.
    GiveToAny:
    ldy AnyRoutine
    bne LoadAny
    ldy AnyRoutineBank
    bne LoadAny
    jsr DropPacket
    bra NextPacket

    ;; Loads it.
    LoadAny:
    rep #%00100000
    .a16
    lda AnyRoutine
    ldy AnyRoutineBank
    bra CallProtocol
.endproc
