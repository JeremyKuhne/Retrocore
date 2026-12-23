; retrocore: style=strict
;; The interrupts of the link, and what holds them ($2E60-$2FFA).

;; Takes the interrupt of the port with the network, whose first two bytes the interrupt handler has read. It answers a
;; node that asks for this number or wants to send, takes the packet, and gives it to its protocol. Far: a jsl calls it.
;; In: NetworkData = the packet's two first bytes: the node it is for, and the node that sends it
;; Out: A = 8 bits wide, carry = clear
.proc HandleLinkInterrupt
    .a8
    .i8
    rep #%00010000
    .i16

    ; The third byte is the kind of packet.
    ldx PortRegister
    lda a:2,x
    sta ReceivedHeader + 2
    jsr EnterLinkMemory
    jsr KeepLinkPage
    stx PortCommand
    inx
    inx
    stx PortData
    stz LineError
    lda ReceivedHeader + 2
    bmi ReadCheck

    ;; Waits for the next packet.
    Ignore:
    jmp StartAgain

    ;; A packet of the link's own ends with its check bytes.
    ReadCheck:
    sec
    jsr ReadLine::ReadLineByte
    bcc Ignore
    jsr ReadLine::ReadLineByte
    bcs Ignore

    ; The first byte is $FF when the packet is for all.
    lda LineError
    bmi Ignore
    inc a:NetworkData
    beq CheckStarted
    sta NodeSeen

    ;; Does not answer before the node has a number.
    CheckStarted:
    lda NodeNumber
    beq Ignore
    lda ReceivedHeader + 2
    cmp #LINK_REQUEST
    bne CheckEnquiry
    ldx BufferEnd
    stx PacketPointer
    ldx BufferEnd + 2
    stx PacketPointer + 2
    inc ReceivingData
    stz PacketStored

    ; A packet for all follows its question without an answer.
    lda a:NetworkData
    bne AnswerSender
    jsr StartReceiver
    bra ReadData

    ;; Says that the node can send.
    AnswerSender:
    ldx a:NetworkData + 1
    lda #LINK_CLEAR
    jsr SendControlPacket

    ;; Reads the packet, if there is room.
    ReadData:
    ldy BufferRoom
    beq GiveIt
    jsr ReceivePacket
    stz ReceivingData
    lda PacketStored
    beq Finish
    jsr StorePacket

    ;; Gives the packets to the protocols now, unless a program forbids it.
    GiveIt:
    lda HeldWork
    bne Finish
    inc HeldWork
    jsr KeepInterruptState
    cli
    jsl NetworkPacketVector
    sei
    jsr RestoreInterruptState
    dec HeldWork

    ;; A node that starts asks whether this number is taken.
    CheckEnquiry:
    cmp #LINK_ENQUIRY
    bne StartAgain
    ldx a:NetworkData + 1
    lda #LINK_ACKNOWLEDGE
    jsr SendControlPacket
    bra Finish

    ;; Waits for the next packet.
    StartAgain:
    jsr StartReceiver

    ;; Tells the interrupt handler what else the serial chip has.
    Finish:
    jsr RestoreLinkPage
    jsr LeaveLinkMemory
    sep #%00110000
    .i8

    ; The interrupts that the chip has now, and the network's own as well.
    lda #SCC_INTERRUPT_PENDING
    sta a:SccCommandA
    lda a:SccCommandA
    ora a:NetworkInterrupts
    sta 4,s
    clc
    rtl
.endproc
.a16
.i16

;; Takes the interrupt of the quarter-second timer: counts the time and gives the packets that wait to their protocols,
;; unless a program forbids it. Far: a jsl calls it.
;; Out: carry = clear
.proc HandleQuarterSecond
    .a8
    .i8
    php
    phb
    sep #%00100000
    rep #%00010000
    .i16
    lda #.bankbyte(NETWORK_BANK)
    pha
    plb
    sta a:MegaInterruptsOff
    inc WaitingTicks
    lda HeldWork
    bne Leave
    jsr EnterLinkMemory
    jsr KeepInterruptState
    jsr KeepLinkPage
    lda WaitingTicks
    stz WaitingTicks
    inc HeldWork
    rep #%00100000
    .a16
    cli
    jsr CountTicks
    sep #%00100000
    .a8
    jsl NetworkPacketVector
    sei
    dec HeldWork
    jsr RestoreLinkPage
    jsr RestoreInterruptState
    jsr LeaveLinkMemory

    ;; Returns.
    Leave:
    plb
    plp
    .i8
    clc
    rtl
.endproc
.a16
.i16

;; Keeps the interrupt handler's memory in bank $E1, so that another interrupt can come. The handler sees none before
;; it.
.proc KeepInterruptState
    .a8
    php
    rep #%00110000
    .a16
    ldx #.loword(MegaInterruptsSeen)
    lda #INTERRUPT_BYTES
    jsr PushSlowBytes
    ldx #.loword(BreakAccumulator)
    lda #BREAK_BYTES
    jsr PushSlowBytes
    sep #%00100000
    .a8
    stz a:InterruptDepth
    plp
    rts
.endproc
.a16

;; Puts back what <KeepInterruptState> kept.
.proc RestoreInterruptState
    .a8
    php
    rep #%00110000
    .a16
    ldy #.loword(BreakAccumulator)
    lda #BREAK_BYTES
    jsr PullSlowBytes
    ldy #.loword(MegaInterruptsSeen)
    lda #INTERRUPT_BYTES
    jsr PullSlowBytes
    plp
    .a8
    rts
.endproc
.a16

;; <HoldNetworkWork> for the jump at <NetworkEnterVector>. Far: a jsl calls it.
.proc ForbidNetworkWork
    jsr HoldNetworkWork
    rtl
.endproc

;; <ReleaseNetworkWork> for the jump at <NetworkLeaveVector>. Far: a jsl calls it.
.proc PermitNetworkWork
    jsr ReleaseNetworkWork
    rtl
.endproc

;; Has the interrupts leave the packets and the time for later, until <ReleaseNetworkWork>. The two nest.
;; Keeps: A, X, Y
.proc HoldNetworkWork
    .a8
    pha
    php
    sep #%00100000
    phb
    lda #.bankbyte(NETWORK_BANK)
    pha
    plb
    inc HeldWork
    plb
    plp
    pla
    rts
.endproc
.a16

;; Ends one <HoldNetworkWork>. After the last it does the work that waits: the packets first, and then the time.
;; Keeps: A, X
.proc ReleaseNetworkWork
    pha
    phx
    php
    sep #%00100000
    .a8
    rep #%00010000
    phb
    lda #.bankbyte(NETWORK_BANK)
    pha
    plb
    jsr EnterLinkMemory
    php
    sei
    dec HeldWork
    bne Leave
    ldx FirstPacket
    lda a:PacketNext + 1,x
    beq CheckTime
    inc HeldWork
    plp
    php
    jsr KeepLinkPage
    jsl NetworkPacketVector
    jsr RestoreLinkPage
    sei
    dec HeldWork
    bne Leave

    ;; Counts the time that went by.
    CheckTime:
    lda WaitingTicks
    beq Leave
    stz WaitingTicks
    inc HeldWork
    plp
    php
    rep #%00110000
    .a16
    jsr CountTicks
    sei
    dec HeldWork

    ;; Puts the switches and the registers back.
    Leave:
    plp
    .a8
    jsr LeaveLinkMemory
    plb
    plp
    .a16
    plx
    pla
    rts
.endproc
