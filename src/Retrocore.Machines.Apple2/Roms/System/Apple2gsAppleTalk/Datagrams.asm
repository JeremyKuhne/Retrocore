; retrocore: style=strict
;; The datagrams and their sockets ($343C-$379E).

;; SendDatagram, call $0D: sends a datagram.
;; In: CallList = the list
;; Out: A = 16 bits wide
.proc SendDatagram
.if ROM_VERSION = 3
    ldy #DatagramKind
    lda [CallList],y
    and #$00FF
    bne CheckSockets

    ; A datagram has to have a kind.
    lda #ERROR_BAD_SOCKET
    bra Finish

    ;; Looks at the two sockets.
    CheckSockets:
    ldy #DatagramToSocket
    lda [CallList],y
    jsr CheckSocket
    bcs Finish
.endif
    ldy #DatagramFromSocket
    lda [CallList],y
.if ROM_VERSION = 3
    jsr CheckSocket
    bcs Finish
.endif
    jsr FindSocket
    beq NotOpen
    ldx CallList
    ldy CallList + 2
    jsr SendDatagramOfList
    bra Finish

    ;; The source's socket is not open.
    NotOpen:
    lda #ERROR_SOCKET_NOT_OPEN

    ;; Ends the call.
    Finish:
    ldy #ListResult
    sta [CallList],y
    rtl
.endproc

.if ROM_VERSION = 3
;; Looks whether a number can be a socket's.
;; In: A = the number, in the low byte
;; Out: A = the number, or <ERROR_BAD_SOCKET>, carry = set for 0 and $FF, which are not
.proc CheckSocket
    and #$00FF
    beq NotOne
    cmp #$00FF
    beq NotOne
    clc
    rts

    ;; It is not one.
    NotOne:
    sec
    lda #ERROR_BAD_SOCKET
    rts
.endproc

.endif
;; Sends a datagram: with the short header to a node of the own network, and with the long one through the bridge to
;; another.
;; In: X = the address of a list of <SendDatagram>, Y = its bank
;; Out: A = 0 or the error
.proc SendDatagramOfList
    stx DatagramList
    sty DatagramList + 2
    jsr HoldNetworkWork
    sep #%00010000
    .i8
    ldy #DatagramBuffers
    lda [DatagramList],y
    sta DatagramBufferEntry
    sta LinkList + LinkBuffers
    ldy #DatagramBuffers + 2
    lda [DatagramList],y
    sta DatagramBufferEntry + 2
    sta LinkList + LinkBuffers + 2
    ldy #DatagramNetwork

    ; 0 and the own network's number mean this network.
    lda [DatagramList],y
    beq ShortHeader
    cmp ThisNetwork
    bne LongHeader

    ;; Makes the short header.
    ShortHeader:
    lda #SHORT_HEADER_SIZE

    ; The first six bytes of the program's list of buffers are for the header.
    sta [DatagramBufferEntry]
    xba
    sta HeaderToSend
.if ROM_VERSION = 3
    lda #DATAGRAM_MOST_SHORT + 1
    sta DatagramMost
.endif
    sep #%00110000
    .a8
    ldy #DatagramNode
    lda [DatagramList],y
    sta LinkList + LinkNode
    iny
    lda [DatagramList],y
    sta HeaderToSend + 2
    ldy #DatagramFromSocket
    lda [DatagramList],y
    sta HeaderToSend + 3
    iny
    lda [DatagramList],y
    sta HeaderToSend + 4
    ldx #DATAGRAM_SHORT
    stx LinkList + LinkKind
    stz WantsSum
    rep #%00100000
    .a16
    bra SetHeader

    ;; Makes the long header.
    LongHeader:
    lda #LONG_HEADER_SIZE
    sta [DatagramBufferEntry]
    xba
    sta HeaderToSend
.if ROM_VERSION = 3
    lda #DATAGRAM_MOST_LONG + 1
    sta DatagramMost
.endif
    ldy #DatagramNetwork
    lda [DatagramList],y
    sta HeaderToSend + 4
    lda ThisNetwork
    sta HeaderToSend + 6
    sep #%00110000
    .a8
    ldy #DatagramNode
    lda [DatagramList],y
    sta HeaderToSend + 8
    iny
    lda [DatagramList],y
    sta HeaderToSend + 10
    lda ThisNode
    sta HeaderToSend + 9
    ldy #DatagramFromSocket
    lda [DatagramList],y
    sta HeaderToSend + 11
    iny
    lda [DatagramList],y
    sta HeaderToSend + 12
    rep #%00100000
    .a16
    ldx #DATAGRAM_LONG
    stx LinkList + LinkKind
    stz HeaderToSend + 2
    ldy #DatagramWantsSum
    lda [DatagramList],y
    tax
    stx WantsSum
    beq FindBridge
    lda #HeaderToSend + 4
    sta SumPointer
    ldx #.bankbyte(NETWORK_BANK)
    stx SumPointer + 2
    stz SentSum
    lda #LONG_HEADER_SIZE - 4
    jsr AddToSum

    ;; Sends it to the bridge, or to the node when no network has a number.
    FindBridge:
    lda ThisNetwork
    beq ToNode
    ldx BridgeNode
    bne SetNode
    rep #%00110000
    .i16
    lda #ERROR_NO_BRIDGE
    jmp Finish

    ;; Takes the node itself.
    ToNode:
    .i8
    ldx HeaderToSend + 8

    ;; Sets the link's node.
    SetNode:
    stx LinkList + LinkNode

    ;; Puts the header first in the program's buffers.
    SetHeader:
    ldy #2
    lda #HeaderToSend
    sta [DatagramBufferEntry],y
    ldy #4
    lda #.bankbyte(NETWORK_BANK)
    sta [DatagramBufferEntry],y

    ;; Adds a buffer's length.
    NextBuffer:
    clc
    lda #6
    adc DatagramBufferEntry
    sta DatagramBufferEntry
    lda [DatagramBufferEntry]
    bmi SetSum

    ; Counts the header too, so in ROM 00 and ROM 01 the data can have 581 bytes, or 573 with the long header. ROM 03's
    ; two limits allow 586 with both.
    clc
    lda HeaderToSend
    xba
    adc [DatagramBufferEntry]
.if ROM_VERSION = 3
    cmp DatagramMost
.else
    cmp #DATAGRAM_MOST + 1
.endif
    bcc SetLength
    rep #%00110000
    .i16
    lda #ERROR_DATAGRAM_LENGTH
    bra Finish

    ;; Sets the length, and adds the bytes to the checksum.
    SetLength:
    .i8
    xba
    sta HeaderToSend
    ldx WantsSum
    beq NextBuffer
    ldy #2
    lda [DatagramBufferEntry],y
    sta SumPointer
    ldy #4
    lda [DatagramBufferEntry],y
    tax
    stx SumPointer + 2
    lda [DatagramBufferEntry]
    jsr AddToSum
    bra NextBuffer

    ;; Sets the checksum.
    SetSum:
    ldx WantsSum
    beq SendIt
    lda SentSum

    ; A sum of 0 means no checksum, so $FFFF stands for it.
    bne StoreSum
    dec a

    ;; Stores it, the high byte first.
    StoreSum:
    xba
    sta HeaderToSend + 2

    ;; Sends the packet.
    SendIt:
    rep #%00110000
    .i16
    lda #CALL_WRITE_LINK << 8
    sta LinkList
    ldx #LinkList
    ldy #.bankbyte(NETWORK_BANK)
    jsr CallNetwork
    lda LinkList + ListResult

    ;; Returns the error.
    Finish:
    jsr ReleaseNetworkWork
    rts
.endproc

;; Adds bytes to a datagram's checksum.
;; In: SumPointer = the bytes, A = their count, SentSum = the sum
;; Out: SentSum = the new sum
.proc AddToSum
    .i8
    rep #%00110000
    .i16
    ldy #0
    tax
    inx

    ;; Adds a byte.
    AddNext:
    dex
    beq Return
    lda [SumPointer],y
    and #$00FF
    clc
    adc SentSum
    clc
    bpl TurnSum
    sec

    ;; Turns the sum one bit to the left.
    TurnSum:
    rol a
    sta SentSum
    iny
    bra AddNext

    ;; Returns with 8-bit index registers.
    Return:
    sep #%00010000
    .i8
    rts
.endproc
.i16

;; OpenSocket, call $0B: opens a socket with a program's routine, or with 0 the next free one from <FIRST_ANY_SOCKET>
;; up.
;; In: CallList = the list
;; Out: A = 16 bits wide
.proc OpenSocket
    sep #%00110000
    .a8
    .i8
    ldy #SocketNumber
    lda [CallList],y
    rep #%00110000
    .a16
    .i16

    ; The two tests are of the socket's number.
    bmi BadSocket
    bne SetSocket

    ; Goes on after the socket that it chose last.
    ldx LastSocket

    ;; Looks at the next socket.
    NextFree:
    inx
    inx
    inx
    inx
    cpx #4 * (LAST_ANY_SOCKET - FIRST_ANY_SOCKET + 1)
    bcc CheckSocket
    ldx #0

    ;; Ends after a whole round.
    CheckSocket:
    cpx LastSocket
    beq NoSocket
    bit SocketRoutines + 4 * FIRST_ANY_SOCKET + 2,x
    bmi NextFree
    stx LastSocket
    txa
    lsr a
    lsr a
    sep #%00110000
    .a8
    .i8
    adc #FIRST_ANY_SOCKET
    ldy #SocketNumber
    sta [CallList],y
    rep #%00110000

    ;; Gives the socket the routine.
    SetSocket:
    .a16
    .i16
    and #$00FF
    asl a
    asl a
    tax
    lda #ERROR_SOCKET_IN_USE
    bit SocketRoutines + 2,x
    bmi Finish
    ldy #SocketRoutine
    lda [CallList],y
    sta SocketRoutines,x
    iny
    iny
    lda [CallList],y
    ora #SOCKET_IS_OPEN
    sta SocketRoutines + 2,x
    lda #0
    bra Finish

    ;; The number is above those that a program can choose.
    BadSocket:
    lda #ERROR_BAD_SOCKET
    bra Finish

    ;; Every socket is open.
    NoSocket:
    lda #ERROR_NO_SOCKET

    ;; Ends the call.
    Finish:
    ldy #ListResult
    sta [CallList],y
    rtl
.endproc

;; CloseSocket, call $0C.
;; In: CallList = the list
;; Out: A = 16 bits wide
.proc CloseSocket
    ldy #SocketNumber
    lda [CallList],y
.if ROM_VERSION = 3
    jsr CheckSocket
    bcs Finish
.else
    and #$00FF
.endif
    asl a
    asl a
    tax
    lda #ERROR_SOCKET_NOT_OPEN
    bit SocketRoutines + 2,x
    bpl Finish
    stz SocketRoutines + 2,x
    lda #0

    ;; Ends the call.
    Finish:
    ldy #ListResult
    sta [CallList],y
    rtl
.endproc

;; Finds the routine of a socket.
;; In: A = the socket
;; Out: X = the routine's address, Y = its bank in the low byte, zero = set when the socket is not open
.proc FindSocket
    and #$00FF
    asl a
    asl a
    tax
    bit SocketRoutines + 2,x
    bpl NotOpen
    ldy SocketRoutines + 2,x
    lda SocketRoutines,x
    tax

    ; Clears zero: the socket is open.
    rep #%00000010
    rts

    ;; The socket is not open.
    NotOpen:
    ldx #0
    txy
    rts
.endproc

;; Reads bytes of a packet to the network's memory. A packet that is too short is dropped.
;; In: A = the count of bytes, X = the address in bank $E1
;; Out: carry = set for an error
.proc ReadHeaderBytes
    ldy #.bankbyte(NETWORK_BANK)
    sec
    jsr ReadPacketBuffer
    clc
    tay
    beq Return
    jsr DropRest
    sec

    ;; Returns.
    Return:
    rts
.endproc

;; Drops the packet, with what is left of it. The widths of the registers stay as they were.
.proc DropRest
    sec
    lda #READ_AND_DROP
    jmp ReadPacketBuffer
.endproc

;; Takes a datagram with the short header, from the own network. Far: a jsl calls it.
;; In: PacketEntry = the packet
.proc ReceiveShortDatagram
    jsr CheckLength
    beq ReadHeader
    jmp ReceiveLongDatagram::DropDatagram

    ;; Reads the header.
    ReadHeader:
    clc
    lda #PacketLinkHeader + 3 + SHORT_HEADER_SIZE
    adc PacketEntry
    sta DatagramData
    lda #SHORT_HEADER_SIZE
    ldx #PacketHeader + HeaderLength
    jsr ReadHeaderBytes
    bcc SetHeader
    rtl

    ;; Makes a long header of it.
    SetHeader:
    sep #%00010000
    .i8
    ldx #DATAGRAM_SHORT
    stx PacketHeader + HeaderLinkKind
    lda PacketHeader + HeaderSum
    sta PacketHeader + HeaderToSocket
    ldx PacketHeader + HeaderToNetwork
    stx PacketHeader + HeaderKind
    ldx PacketHeader
    stx PacketHeader + HeaderToNode
    ldx PacketHeader + 1
    stx PacketHeader + HeaderFromNode
    stz PacketHeader + HeaderFromNetwork
.if ROM_VERSION = 3
    stz PacketHeader + HeaderToNetwork
    stz PacketHeader + HeaderSum
.endif
    bra ReceiveLongDatagram::GiveToSocket
.endproc
.i16

;; Takes a datagram with the long header, for this node or for all. Far: a jsl calls it.
;; In: PacketEntry = the packet
;; Entry:
;;   GiveToSocket = gives a datagram to its socket's routine, for <ReceiveShortDatagram>
;;   DropDatagram = drops it
.proc ReceiveLongDatagram
    jsr CheckLength
    bne DropDatagram
    ldy #PacketLinkHeader + 3 + 2
    lda (PacketEntry),y
    beq ReadHeader
    xba
    ldy #PacketSum
    cmp (PacketEntry),y
    bne DropDatagram

    ;; Reads the header.
    ReadHeader:
    clc
    lda #PacketLinkHeader + 3 + LONG_HEADER_SIZE
    adc PacketEntry
    sta DatagramData
    lda #LONG_HEADER_SIZE
    ldx #PacketHeader + HeaderLength
    jsr ReadHeaderBytes
    bcs Return
    sep #%00010000
    .i8
    ldx #DATAGRAM_LONG
    stx PacketHeader + HeaderLinkKind
    lda PacketHeader + HeaderToNetwork

    ; The numbers of networks may be 0 when they are not known.
    beq CheckNode
    cmp ThisNetwork
    bne NotForUs

    ;; It is for this node or for all.
    CheckNode:
    ldx PacketHeader + HeaderToNode
    cpx ThisNode
    beq GiveToSocket
    cpx #EVERY_NODE
    bne NotForUs

    ;; Goes to the socket's routine.
    GiveToSocket:
    ldx PacketHeader + HeaderToSocket

    ; Socket 0 is none.
    beq NotForUs
    txa
    rep #%00110000
    .i16
    jsr FindSocket
    beq DropDatagram
    stx NetworkRoutine
    tya
    and #$00FF
    sta NetworkRoutine + 2
    ora NetworkRoutine
    beq DropDatagram
    lda #PacketHeader
    sta PacketEntry
    jmp RunRoutine

    ;; Returns.
    Return:
    rtl

    ;; The datagram is not for this node, or its socket is 0.
    NotForUs:
    .i8
    rep #%00110000

    ;; Drops it.
    DropDatagram:
    .i16
    jsr DropRest
    rtl
.endproc

;; Makes $E1 the data bank, keeps the nodes of a packet, and compares the length in the datagram's header with the count
;; of bytes that came.
;; In: PacketEntry = the packet
;; Out: zero = clear when they differ
.proc CheckLength
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    ldy #PacketLinkHeader
    lda (PacketEntry),y
    sta PacketHeader
    ldy #PacketLinkHeader + 3
    lda (PacketEntry),y
    xba
    and #DATAGRAM_LENGTH_BITS
    ldy #PacketLength
    cmp (PacketEntry),y
    rts
.endproc

;; Takes a datagram for socket 1: a bridge tells the number of this network. Far: a jsl calls it.
.proc ReceiveRouting
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    lda PacketHeader + HeaderKind
    and #$00FF
    cmp #DATAGRAM_ROUTING
    bne Drop
    lda #4
    ldx #RoutingData
    jsr ReadHeaderBytes
    bcs Return
    sep #%00110000
    .a8
    .i8
    lda RoutingData + 2
    cmp #8
    bne SetWide
    lda RoutingData + 3
    sta BridgeNode
    rep #%00110000
    .a16
    .i16
    lda RoutingData
    sta ThisNetwork

    ; Starts the time again. A timer that runs goes on with it.
    lda #BRIDGE_TICKS
    sta BridgeTimer + TimerTicks
    lda BridgeTimer
    bne Drop
    lda #CALL_START_TIMER << 8 | GOES_ON_ALONE
    sta BridgeTimer
    lda #ForgetBridge
    sta BridgeTimer + ListCompletion
    lda #.bankbyte(FIRMWARE_BANK)
    sta BridgeTimer + ListCompletion + 2
    ldx #BridgeTimer
    ldy #.bankbyte(NETWORK_BANK)
    jsr CallNetwork

    ;; Goes back to 16-bit registers.
    SetWide:
    rep #%00110000

    ;; Drops the packet.
    Drop:
    jsr DropRest

    ;; Returns.
    Return:
    rtl
.endproc

;; Forgets the bridge when it has not told of itself for <BRIDGE_TICKS>: a timer's routine. Far: a jsl calls it.
.proc ForgetBridge
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    sep #%00110000
    .a8
    .i8
    stz BridgeNode
    rep #%00110000
    .a16
    .i16
    stz BridgeTimer
    rtl
.endproc
