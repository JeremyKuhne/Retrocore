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

.if ROM_VERSION = 3
;; <GivePackets> for the jump at <NetworkPacketVector>, on the network's stack. It keeps the slot whose expansion ROM a
;; program has at $C800. Far: a jsl calls it.
.proc GivePacketsFar
    .a8
    php
    lda l:SlotInUse
    pha
    jsr GivePacketsOnStack
    pla
    sta l:SlotInUse
    cmp #>FIRST_SLOT_ROM
    bcc Return
    rep #%00010000

    ; Turns the expansion ROMs off, and this slot's on with a read of its page.
    xba
    lda #0
    tax
    lda l:ExpansionRomOff
    lda l:0,x

    ;; Returns.
    Return:
    plp
    rtl
.endproc

;; Calls <GivePackets> between <EnterNetworkStack> and <LeaveNetworkStack>.
.proc GivePacketsOnStack
    jsr EnterNetworkStack
    jsl l:FIRMWARE_BANK + GivePackets
    jsr LeaveNetworkStack
    rts
.endproc

;; Makes room for the network's work on the stack: when the stack is below <LOW_STACK>, keeps what is on it from there
;; up in bank $E1, and starts again at <LOW_STACK>. The calls nest, and the first does the work.
;; Entry:
;;   Return = goes back to the caller of this routine or of <LeaveNetworkStack>
;; Keeps: A, X, Y
.proc EnterNetworkStack
    phb
    phb
    jsl l:FIRMWARE_BANK + ForbidNetworkWork
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    sta StackAccumulator
    php
    php
    rep #%00110000
    .a16
    .i16
    pla
    sta StackFlags
    pla
    sta StackDataBank
    stx StackX
    sty StackY
    pla
    sta StackReturn
    inc StackDepth
    lda StackDepth
    dec a
    bne Return
    tsc
    cmp #LOW_STACK
    bcc MoveStack
    stz ProgramStack
    bra Return

    ;; Keeps at least <LEAST_KEPT> bytes and one more.
    MoveStack:
    sta ProgramStack
    sec
    lda #LOW_STACK
    sbc ProgramStack
    cmp #LEAST_KEPT
    bcs KeepIt
    lda #LEAST_KEPT

    ;; Copies the stack, and sets the new one.
    KeepIt:
    sta KeptStackSize
    ldx ProgramStack
    ldy #KeptStack
    mvn 0, .bankbyte(NETWORK_BANK)
    lda #LOW_STACK
    tcs

    ;; Returns with all registers as they were.
    Return:
    lda StackReturn
    pha
    ldx StackX
    ldy StackY
    lda StackDataBank
    pha
    lda StackFlags
    pha
    plp
    plp
    lda StackAccumulator
    plb
    plb
    jsl l:FIRMWARE_BANK + PermitNetworkWork
    rts
.endproc

;; Ends one <EnterNetworkStack>. The last puts the program's stack back.
;; Keeps: A, X, Y
.proc LeaveNetworkStack
    phb
    phb
    jsl l:FIRMWARE_BANK + ForbidNetworkWork
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    sta StackAccumulator
    php
    php
    rep #%00110000
    pla
    sta StackFlags
    pla
    sta StackDataBank
    stx StackX
    sty StackY
    pla
    sta StackReturn
    dec StackDepth
    bne EnterNetworkStack::Return
    lda ProgramStack
    beq EnterNetworkStack::Return
    tcs
    tay
    ldx #KeptStack
    lda KeptStackSize
    mvn .bankbyte(NETWORK_BANK), 0
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    bra EnterNetworkStack::Return
.endproc

.endif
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
.if ROM_VERSION = 3
    ; First the time that went by while the work was held.
    php
    sei
    lda WaitingTicks
    stz WaitingTicks
    plp
    ora #0
    rep #%00100000
    beq TakeFirst
    jsr CountTicks

    ;; Takes the first packet.
    TakeFirst:
.else
    rep #%00100000
.endif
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
.if ROM_VERSION = 3

    ; <GetPacketHeaders> takes the link's header from <PacketHeader>.
    lda a:PacketLinkHeader,x
    sta PacketHeader
.endif
    lda a:PacketLength,x
    sta BytesLeft
    txa
    clc
    adc #PacketLinkHeader + 3
    sta ReadPlace
    sep #%00100000
    .a8
    lda a:PacketLinkHeader + 2,x
.if ROM_VERSION = 3
    sta PacketHeader + HeaderLinkKind
.endif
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
