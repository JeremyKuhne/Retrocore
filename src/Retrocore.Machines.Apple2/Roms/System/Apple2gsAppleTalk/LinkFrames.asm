; retrocore: style=strict
;; The packets on the line ($2FFB-$3342).

;; Reads a packet from the serial chip: its header, then the bytes of its data into the buffer, or the end of one
;; without data.
;; Out: PacketStored = not 0 for a packet with data, ClearToSend = not 0 for a node that is ready for one, LineError =
;;   the error
.proc ReceivePacket
    .a8
    stz LineError
    ldy #0

    ; Waits longer for the first byte.
    ldx #100
    clc
    php
    sec
    php
    php
    php

    ;; Waits for a byte of the header.
    WaitForByte:
    lda (PortCommand)
    and #SCC_RECEIVED
    bne TakeByte
    dex
    bne WaitForByte
    jmp Damaged

    ;; Takes it.
    TakeByte:
    lda (PortData)
    sta ReceivedHeader,y
    iny
    ldx #7
    cpy #3
    bne WaitForByte
    lda ReceivedHeader + 2
    bmi ReadCheck
    lda ReceivingData
    beq Finish
    ldy BufferRoom
    lda ReceivedHeader + 2
    cmp #DATAGRAM_LONG
    bne ReadRest
    sec

    ;; Reads the length and the checksum, which the sum leaves out: a byte for each of the flags on the stack.
    ReadLengthByte:
    jsr ReadLine::ReadLineByte
    sta [PacketPointer],y
    iny
    plp
    bcs ReadLengthByte

    ; Four bytes, in place of the flags.
    phx
    phx

    ;; Reads the rest of the packet.
    ReadRest:
    stz DatagramSum
    stz DatagramSum + 1
    clc
    jsr ReadLine::ReadLineByte
    lda LineError
    bmi Finish
    lda NodeNumber
    beq Finish
    inc PacketStored
    ldx DatagramSum
    stx ReceivedSum
    bra Finish

    ;; Reads a control packet's two check bytes.
    ReadCheck:
    sec
    jsr ReadLine::ReadLineByte
    bcc Damaged
    jsr ReadLine::ReadLineByte
    bcs Damaged
    lda LineError
    bmi Finish
    lda ReceivedHeader + 2
    cmp #LINK_CLEAR
    bne Finish
    sta ClearToSend
    bra Finish

    ;; The packet is damaged.
    Damaged:
    dec LineError

    ;; Looks who it is for.
    Finish:
    plx
    plx
    lda LineError
    bmi StartAgain
    lda ReceivedHeader

    ; A packet for the number that this node asks for means that another node has it.
    cmp PacketFrom
    bne StartAgain
    sta NodeSeen

    ;; Waits for the next packet.
    StartAgain:
    jmp StartReceiver
.endproc
.a16

;; Reads a byte from the serial chip and adds it to <DatagramSum>, or with carry set only reads it. With carry clear it
;; goes on until the packet ends.
;; In: carry = clear to read the rest to <PacketPointer>, from Y on
;; Entry:
;;   ReadLineByte = the entry for all others
;;   WrapSum = goes on after a bit went out of the sum's top
;; Out: A = the byte, carry = set while the packet goes on, LineError = its errors
.proc ReadLine
    ;; Puts the bit from the top of the sum at its end.
    WrapSum:
    sec
    rol a
    sta DatagramSum
    sep #%00100000
    .a8
    clc

    ;; Waits for the next byte.
    ReadLineByte:
    lda (PortCommand)

    ; A byte is there soon, or the sender has stopped.
    and #SCC_RECEIVED
    bne TakeByte
    ldx #7

    ;; Looks again.
    Wait:
    lda (PortCommand)
    and #SCC_RECEIVED
    bne TakeByte
    dex
    bne Wait
    lda #LINE_TIMEOUT
    bra SetError

    ;; Looks at the byte's errors.
    TakeByte:
    sta (PortCommand)
    lda (PortCommand)
    and #SCC_FRAME_END | SCC_OVERRUN
    bne Special
    lda (PortData)
    bcc StoreByte
    sec
    rts

    ;; Stores the byte and adds it to the sum.
    StoreByte:
    sta [PacketPointer],y
    iny
    beq Overflow

    ; The sum of the datagrams: adds the byte, and turns the word one bit to the left.
    rep #%00100000
    .a16
    and #$00FF
    adc DatagramSum
    bmi ReadLine
    clc
    rol a
    sta DatagramSum
    sep #%00100000
    .a8
    bra ReadLineByte

    ;; The packet is longer than the buffer.
    Overflow:
    lda #LINE_TOO_LONG
    bra SetError

    ;; An overrun, or the end of the packet.
    Special:
    bmi EndOfPacket

    ;; Adds the error, unless the packet has ended well.
    SetError:
    ora #LINE_DAMAGED
    tax
    lda LineError

    and #LINE_GOOD
    clc
    bne Return
    txa
    tsb LineError

    ;; Returns with carry clear.
    Return:
    rts

    ;; The packet ends with a good check.
    EndOfPacket:
    ; Reads the errors again: the check is known now.
    lda #SCC_INTERRUPTS
    sta (PortCommand)
    lda (PortCommand)
    and #SCC_CHECK_ERROR | SCC_OVERRUN
    bne SetError
    lda #LINE_GOOD
    sta LineError
    clc
    rts
.endproc
.a16

;; Sends a packet, or asks for a node's number. It waits for a quiet line, for a random time that grows with the
;; collisions, and asks the other node first. It does not wait for an answer when the packet is for all.
;; In: PacketTo = the node, PacketKind = the kind or <LINK_ENQUIRY>, SendBuffers = the buffers' list
;; Entry:
;;   WaitTime = returns: an rts that <SendPacket> calls to pass time
;; Out: A = 0 or the error's low byte, or <NodeSeen> for an answered <LINK_ENQUIRY>
.proc SendPacket
    .a8
    php
    sep #%00100000
    lda PacketKind
    cmp #LINK_ENQUIRY
    beq SetPort
    rep #%00100000
    .a16
    ldx SendBuffers
    stx PacketPointer
    ldx SendBuffers + 2
    stx PacketPointer + 2
    lda #LINK_DATA_MOST
    ldy #0

    ;; Takes a buffer's length from the most that a packet has.
    AddLength:
    pha
    lda [PacketPointer],y
    inc a
    beq LengthGood
    pla
    sec
    sbc [PacketPointer],y
    bpl NextBuffer
    lda #LINK_DATA_LENGTH
    plp
    .a8
    rts

    ;; Goes on with the next buffer.
    NextBuffer:
    .a16
    iny
    iny
    iny
    iny
    iny
    iny
    bra AddLength

    ;; The packet is not too long.
    LengthGood:
    pla
    sep #%00100000

    ;; Sets the port's registers, and adapts the wait to the last packets.
    SetPort:
    .a8
    ldx PortRegister
    stx PortCommand
    inx
    inx
    stx PortData
    lda #MOUSE_COUNTS
    tsb a:MegaInterruptEnable

    ; More than two collisions in eight packets: waits longer.
    lda CollisionHistory
    jsr CountBits
    bcc CheckWaits
    beq CheckWaits
    rol WaitMask
    stz CollisionHistory
    bra SetWait

    ;; Few collisions: looks how often the line was in use.
    CheckWaits:
    ; Fewer than two packets in eight found the line in use: waits less.
    lda WaitHistory
    jsr CountBits
    bcs SetWait
    lsr WaitMask
    lda #$FF
    sta WaitHistory

    ;; Starts the wait of this packet.
    SetWait:
    lda WaitMask
    sta PacketWaitMask
    asl WaitHistory
    asl CollisionHistory
    ldx #LINK_TRIES << 8 | LINK_TRIES
    stx CollisionsLeft

    ;; Waits until the line is quiet.
    TryToSend:
    plp
    php

    ; A look takes about 30 cycles: some 12 microseconds at the fast speed.
    jsr NextRandomNumber
    ldy #4000
    ldx LineWatch

    ;; Looks for a change on the line.
    WaitForQuiet:
    lda a:0,x
    jsr WaitTime
    lda a:0,x
    beq WaitTurn
    dey
    bne WaitForQuiet
    jsr StartReceiver
    bra TryToSend

    ;; Leaves the line to a frame that follows another, and waits the random time.
    WaitTurn:
    ldy #4
    jsr WatchLine
    bcs TryToSend

    ; The random part.
    lda RandomNumber + 1
    and PacketWaitMask
    rep #%00100000
    .a16
    and #%00001111
    tay
    sep #%00100000
    .a8
    beq AskNode
    jsr WatchLine
    bcs LineBusy

    ;; The line is free: asks the other node.
    AskNode:
    sei
    stz ClearToSend
    ldx PacketTo
    lda #LINK_ENQUIRY
    cmp PacketKind
.if ROM_VERSION = 0
    bne ChangeKind

    ; An enquiry stops here when another node has the number.
    lda NodeSeen
    beq NobodySeen
    plp
    rts

    ;; Nobody has it yet: the enquiry goes out.
    NobodySeen:
    lda #LINK_REQUEST

    ;; Makes one kind the other.
    ChangeKind:
    eor #LINK_ENQUIRY ^ LINK_REQUEST
.else
    beq SendIt
    lda #LINK_REQUEST
.endif

    ;; Sends the question.
    SendIt:
    jsr SendControlPacket

    ; A packet for all does not wait for an answer.
    lda PacketTo
    inc a
    beq SendToAll
    jsr ReceivePacket
.if ROM_VERSION != 0
    lda PacketKind
    cmp #LINK_ENQUIRY
    bne CheckAnswer
    lda NodeSeen
    beq Collision
    plp
    rts
.endif

    ;; Sends the data when the node is ready.
    CheckAnswer:
    lda ClearToSend
    bne SendData

    ;; No answer counts as a collision.
    Collision:
    lda #%00000001
    tsb CollisionHistory
    sec
    rol PacketWaitMask
    lda #LINK_NO_ANSWER
    dec CollisionsLeft
    beq Return

    ;; Tries again.
    Retry:
    brl TryToSend

    ;; Another node sends.
    LineBusy:
    lda #%00000001
    tsb WaitHistory
    dec WaitsLeft
    bne Retry
    lda #LINK_NO_ANSWER
    bra Return

    ;; A packet for all follows the question without an answer.
    SendToAll:
.if ROM_VERSION = 0
    ldy #2
.else
    ldy #1
.endif
    jsr WatchLine
    bcs Collision

    ;; Sends the packet.
    SendData:
    jsr SendDataPacket
    lda #0

    ;; Returns A.
    Return:
    plp

    ;; An rts that is called to pass time.
    WaitTime:
    rts
.endproc
.a16

;; Sends a packet of the link's own: three bytes.
;; In: A = the kind, X = the node
.proc SendControlPacket
    .a8
    pha
    jsr StartFrame
    lda PacketFrom
    tax
    jsr SendByte
    pla
    tax
    jmp SendDataPacket::EndFrame
.endproc
.a16

.if ROM_VERSION = 3
;; Sends a packet of the link's own as an answer: without the pulse and the wait of <StartFrame>.
;; In: A = the kind, X = the node
.proc SendAnswerPacket
    .a8
    pha
    lda #SCC_RECEIVE
    sta (PortCommand)
    lda #SCC_RECEIVE_OFF
    sta (PortCommand)
    lda #SCC_TRANSMIT
    tay
    sta (PortCommand)
    lda #SCC_LINK_DRIVER
    sta (PortCommand)
    tya
    sta (PortCommand)
    lda #SCC_LINK_SEND
    sta (PortCommand)
    lda #SCC_START_SEND_CHECK
    sta (PortCommand)
    txa
    sta (PortData)
    lda #SCC_CLEAR_UNDERRUN
    sta (PortCommand)
    lda PacketFrom
    tax
    jsr SendByte
    pla
    tax
    jmp SendDataPacket::EndFrame
.endproc
.a16

.endif
;; Turns the port's driver on, and starts a frame with its flags and the first byte.
;; In: X = the node, the first byte
.proc StartFrame
    .a8
    ; Stops receiving, and turns the driver on and off: a pulse that other nodes can see.
    lda #SCC_RECEIVE
    sta (PortCommand)
    lda #SCC_RECEIVE_OFF
    sta (PortCommand)
    lda #SCC_TRANSMIT
    tay
    sta (PortCommand)
    lda #SCC_LINK_DRIVER
    sta (PortCommand)
    tya
    sta (PortCommand)
    lda #SCC_LINK_QUIET
    sta (PortCommand)
    tya
    sta (PortCommand)
    lda #SCC_LINK_SEND
    sta (PortCommand)
    ldy #28

    ;; Waits for the two flags.
    Pause:
    dey
    bne Pause
    lda #SCC_START_SEND_CHECK
    sta (PortCommand)
    txa
    sta (PortData)
    lda #SCC_CLEAR_UNDERRUN
    sta (PortCommand)
    rts
.endproc
.a16

;; Waits until the serial chip takes a byte, and sends it.
;; In: X = the byte
.proc SendByte
    .a8
    lda (PortCommand)
    and #SCC_CAN_SEND
    beq SendByte
    txa
    sta (PortData)
    rts
.endproc
.a16

;; Counts the bits that are set.
;; In: A = the byte
;; Out: carry = set for 2 or more, zero = set for 2
.proc CountBits
    .a8
    ldx #7
    ldy #0

    ;; Counts a bit.
    CountNext:
    asl a
    bcc NextBit
    iny

    ;; Goes on with the next.
    NextBit:
    dex
    bpl CountNext
    cpy #2
    rts
.endproc
.a16

;; Waits while the line is quiet.
;; In: Y = how long
;; Out: carry = set as soon as it is not
.proc WatchLine
    .a8
    sty QuietParts

    ;; Watches for one more part of the time.
    WatchAgain:
    ldy #7
    ldx LineWatch

    ;; Looks for a change.
    Look:
    lda a:0,x
    jsr SendPacket::WaitTime
    lda a:0,x
    bne NotQuiet
    dey
    bne Look
    dec QuietParts
    bne WatchAgain
    clc
    rts

    ;; There is one.
    NotQuiet:
    sec
    rts
.endproc
.a16

;; Sends a packet with its data.
;; In: SendBuffers = the buffers' list
;; Entry:
;;   EndFrame = sends the last byte, in X, and ends the frame
.proc SendDataPacket
    .a8
    rep #%00100000
    .a16
    lda SendBuffers
    sta PacketPointer
    lda SendBuffers + 2
    sta PacketPointer + 2
    lda [PacketPointer]
    pha
    ldy #2
    lda [PacketPointer],y
    sta SendPointer
    iny
    iny
    lda [PacketPointer],y
    sta SendPointer + 2
    iny
    iny
    sty BufferOffset
    sep #%00100000
    .a8
    lda PacketTo
    tax
    jsr StartFrame
    lda PacketFrom
    tax
    jsr SendByte
    lda PacketKind
    sta ByteToSend
    ldy #0
    plx
.if ROM_VERSION = 3
    beq EndBuffer
.endif

    ;; Sends a byte and loads the next.
    NextByte:
    lda (PortCommand)
    and #SCC_CAN_SEND
    beq NextByte
    lda ByteToSend
    sta (PortData)
    lda [SendPointer],y
    sta ByteToSend
    iny
    dex
    bne NextByte
.if ROM_VERSION = 3

    ;; All of the buffer is sent.
    EndBuffer:
.endif
    rep #%00100001
    .a16
    ldy BufferOffset
    lda [PacketPointer],y
    bne NextBuffer

    ;; Leaves a buffer without bytes out.
    SkipEmpty:
    tya
    adc #6
    tay
    lda [PacketPointer],y
    beq SkipEmpty

    ;; Goes on with the next buffer.
    NextBuffer:
    tax
    inc a
    beq LastByte
    iny
    iny
    lda [PacketPointer],y
    sta SendPointer
    iny
    iny
    sep #%00100000
    .a8
    lda [PacketPointer],y
    sta SendPointer + 2
    iny
    iny
    sty BufferOffset
    ldy #0
    bra NextByte

    ;; Sends the last byte.
    LastByte:
    .a16
    sep #%00100000
    .a8
    lda ByteToSend
    tax

    ;; Sends the last byte, and has the chip add the check bytes and the flag.
    EndFrame:
    jsr SendByte

    ;; Waits until the chip has no more bytes.
    WaitForEnd:
    lda (PortCommand)
    and #SCC_UNDERRUN
    beq WaitForEnd

    ;; Waits until the check bytes go.
    WaitForCheck:
    lda (PortCommand)
    and #SCC_CAN_SEND
    beq WaitForCheck
    ldx #16

    ;; Waits for the flag.
    WaitForFlag:
    dex
    bne WaitForFlag
    lda #SCC_TRANSMIT
    sta (PortCommand)
    lda #SCC_LINK_DRIVER
    sta (PortCommand)
    ldx #42

    ;; Waits for the ones that end the frame for all.
    WaitForAbort:
    dex
    bne WaitForAbort
    lda #SCC_TRANSMIT
    sta (PortCommand)
    lda #SCC_LINK_QUIET
    sta (PortCommand)
.endproc
.a16

;; Has the serial chip wait for the next packet, and interrupt when it comes.
;; Keeps: X, Y
.proc StartReceiver
    .a8
    php
    sei
.if ROM_VERSION = 0
    ; <SCC_RECEIVE> off, the errors cleared, an interrupt for the next byte, and <SCC_RECEIVE> on.
    lda #SCC_RECEIVE
    sta (PortCommand)
    lda #SCC_RECEIVE_OFF
    sta (PortCommand)
    lda #SCC_END_ERROR
    sta (PortCommand)
    lda #SCC_NEXT_INTERRUPT | SCC_RECEIVE
    sta (PortCommand)
    lda #SCC_LINK_RECEIVE
    sta (PortCommand)
.else
    ; Pulled as bytes: <SCC_RECEIVE> off, the errors cleared, an interrupt for the next byte, and <SCC_RECEIVE> on. The
    ; 0 ends them.
    pea SCC_LINK_RECEIVE
    pea SCC_END_ERROR | (SCC_NEXT_INTERRUPT | SCC_RECEIVE) << 8
    pea SCC_RECEIVE_OFF << 8 | SCC_RECEIVE

    ;; Writes the bytes that are on the stack.
    WriteNext:
    pla
    sta (PortCommand)
    bne WriteNext
.endif
    plp
    rts
.endproc
.a16
