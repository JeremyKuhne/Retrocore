; retrocore: style=strict
;; The start of the datagrams and the names ($3D58-$3DFF).

;; Starts the protocols of the datagrams and the names: clears their memory, attaches the datagrams, opens sockets 1 and
;; 2, and asks the bridges for the network's number.
;; In: CallList = the list of <StartNetwork>
.proc StartDatagrams
    stz PacketHeader
    ldx #PacketHeader
    ldy #PacketHeader + 1
    lda #DATAGRAM_MEMORY_SIZE - 2
    mvn .bankbyte(NETWORK_BANK), .bankbyte(NETWORK_BANK)
    sep #%00110000
    .a8
    .i8
    ldy #StartNode
    lda [CallList],y
    sta ThisNode
    rep #%00110000
    .a16
    .i16
    lda #7
    sta LookupBuffers + 6
    lda #LookupPacket
    sta LookupBuffers + 8
    lda #.bankbyte(NETWORK_BANK)
    sta LookupBuffers + 10
    lda #BUFFERS_END
    sta LookupBuffers + 18
    lda #2
    sta ReplyBuffers + 6
    lda #ReplyPacket
    sta ReplyBuffers + 8
    lda #.bankbyte(NETWORK_BANK)
    sta ReplyBuffers + 10
    lda #DATAGRAM_SHORT
    ldx #ReceiveShortDatagram
    ldy #.bankbyte(FIRMWARE_BANK)
    sec
    jsr AttachProtocol
    lda #DATAGRAM_LONG
    ldx #ReceiveLongDatagram
    ldy #.bankbyte(FIRMWARE_BANK)
    sec
    jsr AttachProtocol
    ldx #OpenRoutingList
    ldy #.bankbyte(FIRMWARE_BANK)
    jsr CallNetwork
    ldx #OpenNamesList
    ldy #.bankbyte(FIRMWARE_BANK)
    jsr CallNetwork
    ldx #AskBridgesList
    ldy #.bankbyte(FIRMWARE_BANK)
    jsr CallNetwork
    rts
.endproc

;; <OpenSocket>'s list for socket 1, where the bridges tell of themselves.
OpenRoutingList:
    .byte 0, CALL_OPEN_SOCKET
    .word 0
    .byte 1
    .dword FIRMWARE_BANK + ReceiveRouting

;; <OpenSocket>'s list for <SOCKET_NAMES>.
OpenNamesList:
    .byte 0, CALL_OPEN_SOCKET
    .word 0
    .byte SOCKET_NAMES
    .dword FIRMWARE_BANK + ReceiveNames

;; LAPWrite's list for the question for the bridges.
AskBridgesList:
    .byte 0, CALL_WRITE_LINK
    .word 0
    .byte EVERY_NODE, DATAGRAM_SHORT
    .dword FIRMWARE_BANK + AskBridgesBuffers

;; Its buffers.
AskBridgesBuffers:
    .word SHORT_HEADER_SIZE + 1
    .dword FIRMWARE_BANK + AskBridges
    .word BUFFERS_END

;; The datagram with the question: from socket 1 to socket 1, of kind 5, with one byte of 1.
AskBridges:
    .byte 0, SHORT_HEADER_SIZE + 1, 1, 1, 5, 1
.if ROM_VERSION != 3

    ; Unused, up to the sound tools.
    .res $3E00 - *, 0
.endif
