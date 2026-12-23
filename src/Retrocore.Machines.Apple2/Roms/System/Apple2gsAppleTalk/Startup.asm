; retrocore: style=strict
;; The start of the machine from the network, and the tables of the transactions ($28C1-$2A28).

;; Boot, call 6: starts the machine from the network. It looks for the server <StartServerName>, and reads its blocks to
;; $0800 until the server says that one was the last. A dot on the second line shows each block. When no
;; server answers, the machine tries the next slot.
.proc StartFromNetwork
.if ROM_VERSION != 3
    stz StartColumn
.endif
    ldy #.bankbyte(NETWORK_BANK)
    ldx #StartList
    jsr CallNetwork
.if ROM_VERSION = 3
    ldx #STACK_END - 1
    txs
.endif

    ;; Looks for the server.
    LookForServer:
.if ROM_VERSION = 3
    stz StartColumn
.endif
    ldy #.bankbyte(NETWORK_BANK)
    ldx #ServerLookup
    jsr CallNetwork

    ; The count of servers that answered.
    lda ServerLookup + LookupFound
    and #$00FF
    beq NextSlot
    sep #%00110000
    .a8
    .i8
    ldx #LINE_WIDTH - 1
    lda #' ' | ASCII_HIGH_BIT

    ;; Makes the second line blank.
    ClearNext:
    sta l:TextLine,x
    dex
    bpl ClearNext
    lda #'.' | ASCII_HIGH_BIT
    sta StartDot
    ldy #3

    ;; Copies the server's address to the request.
    CopyNext:
    lda StartServer,y
    sta BlockRequest + RequestNetwork,y
    dey
    bpl CopyNext
    rep #%00110000
    .a16
    .i16

    ; The request's user bytes: 1, and the number of the block from 0.
    lda #START_BLOCK_REQUEST
    sta BlockRequest + RequestUserBytes
    lda #.loword(StartCode)
    sta BlockBuffer + BufferAddress
    lda #.bankbyte(StartCode)
    sta BlockBuffer + BufferAddress + 2

    ;; Asks for the next block.
    ReadBlock:
    sep #%00110000
    .a8
    .i8
    lda #%00000001
    sta BlockRequest + RequestWanted
    rep #%00110000
    .a16
    .i16
    ldy #.bankbyte(NETWORK_BANK)
    ldx #BlockRequest
    jsr CallNetwork
    bcs LookForServer
    sep #%00110000
    .a8
    .i8
    lda StartDot
    ldx StartColumn
    inx
    cpx #LINE_WIDTH + 1
    bcc ShowDot
    ldx #1
    eor #ASCII_HIGH_BIT
    sta StartDot

    ;; Shows the dot.
    ShowDot:
    stx StartColumn
    sta l:TextLine - 1,x
    inc BlockRequest + RequestUserBytes + 1

    ; The first user byte is not 0 with the last block.
    lda BlockBuffer + BufferUserBytes
    bne RunIt
    clc
    inc BlockBuffer + BufferAddress + 1
    inc BlockBuffer + BufferAddress + 1
    bra ReadBlock

    ;; The last block is there: runs what was read.
    RunIt:
    rep #%00110000
    .a16
    .i16
    jml StartCode

    ;; Goes on with the next slot, in emulation mode.
    NextSlot:
    ; As the firmware leaves a slot that has nothing to start: with the ROM, and the slot's page in <StartSlot>.
    pea 0
    plb
    plb
    sec
    xce
    .a8
    .i8
    lda a:RomReadRamWrite
.if ROM_VERSION = 3
    ; A bug of Apple's: the slot's page is in the byte before. This one is the jump's bank, 0, so <StartNextSlot> looks
    ; from page $FF down.
    lda l:NetworkCallRoutine + 3
.else
    lda #NETWORK_SLOT_PAGE
.endif
    sta StartSlot
    jml l:StartNextSlot
.endproc
.a16
.i16

;; The lists of the calls that start the machine from the network, which <PrepareNetwork> copies to <StartList>.
StartLists:
    ; <StartList>: call 1, which looks for a number for the node, the last one first. Nothing reads the bytes after the
    ; first 10.
    .byte 0, 1
    .word 0
    .byte %10000000
    .res 8, 0
    .byte $14, 0, 0, 0, 0, $15, 0, 0, 0
    .assert * = StartLists + .loword(ServerLookup - StartList), "ServerLookup must stay at its place."
    ; <ServerLookup>, for one server: up to 30 more tries, one each quarter-second, or 32 in ROM 03, one each second.
    .byte 0, CALL_LOOK_UP_NAME
    .word 0
    .dword 0
.if ROM_VERSION = 3
    .dword FIRMWARE_BANK + StartServerName
    .byte 4, 32
.else
    .dword FIRMWARE_BANK + StartServerName
    .byte 1, 30
.endif
    .word 0
    .word 100
    .dword NETWORK_BANK + StartServer
    .byte 1, 0
    .assert * = StartLists + .loword(BlockRequest - StartList), "BlockRequest must stay at its place."
    ; <BlockRequest>, SendATPReq for one response: up to 20 more tries, one each half second, or 64 in ROM 03, one each
    ; second.
    .byte 0, $12
    .word 0
    .dword 0
    .byte 0
    .dword 0
    .word 0
    .word 0
    .dword 0
    .dword 0
    .byte 1
    .dword NETWORK_BANK + BlockBuffer
.if ROM_VERSION = 3
    .byte 0, 4, 64, %00000001, 0
.else
    .byte 0, 2, 20, %00000001, 0
.endif
    .res 6, 0
    .assert * = StartLists + .loword(BlockBuffer - StartList), "BlockBuffer must stay at its place."
    ; <BlockBuffer>: 512 bytes at <StartCode>.
    .word 512
    .dword StartCode
    .dword 0
    .word 0
    .assert * = StartLists + START_LISTS_SIZE, "The lists have START_LISTS_SIZE bytes."

;; What <StartNetwork> copies to <ReadHeaderList>: ReadBuffer for <TransactionHeader>.
ReadHeaderStart:
    .byte 0, CALL_READ_BUFFER
    .word 0
    .word TRANSACTION_HEADER_SIZE
    .dword NETWORK_BANK + TransactionHeader
    .byte 0
    .word 0
    .assert * = ReadHeaderStart + READ_LIST_SIZE, "The list has READ_LIST_SIZE bytes."

;; For <FindEntry> on <Requests>: the request that a response is for. Its socket is the datagram's, its other end's node
;; and socket are the sender's, and the numbers are the same. The network may be another.
ResponseFields:
    .byte HeaderToSocket, 0, 0, HeaderFromNode, HeaderToSocket + 1, FIELD_IN_HEADER | 2, 3, FIELDS_END

;; The transaction that a request or a release is for. The network counts too.
TransactionFields:
    .byte HeaderToSocket, HeaderFromNetwork, HeaderFromNetwork + 1, HeaderFromNode, HeaderToSocket + 1
    .byte FIELD_IN_HEADER | 2, 3, FIELDS_END

;; The listener for a request: its socket alone.
ListenFields:
    .byte HeaderToSocket, FIELDS_END

;; The request that <CancelRequest> gets the number of, at offset 4.
CancelFields:
    .byte 0, 0, 0, 0, 0, 4, 5, FIELDS_END

;; The transaction of a <SendResponse>, whose list has its fields at the same offsets.
ResponseListFields:
    .byte 8, 9, 10, 11, 12, 13, 14, FIELDS_END

;; The same table as <ReleaseFields>. Nothing uses it.
SpareFields:
    .byte 4, 5, 6, 7, 8, 9, 10, FIELDS_END

;; The transaction that <ReleaseTransaction> gets, whose list has the fields from offset 4 on.
ReleaseFields:
    .byte 4, 5, 6, 7, 8, 9, 10, FIELDS_END

;; The bit of each response.
ResponseBits:
    .byte %00000001, %00000010, %00000100, %00001000, %00010000, %00100000, %01000000, %10000000

;; The bits of the responses below each number.
LowResponses:
    .byte %00000000, %00000001, %00000011, %00000111, %00001111, %00011111, %00111111, %01111111, %11111111

;; The name of the server that starts the machine: any object of the type "Apple //gs", in the own zone.
StartServerName:
    .byte 1, "="
    .byte 10, "Apple //gs"
    .byte 1, "*"
