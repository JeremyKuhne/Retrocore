; retrocore: style=strict
;; The transactions, for the end that answers ($229F-$2647).

;; SendATPResp, call $17: sends the responses to a request.
;; In: CallList = the list
.proc SendResponse
    sep #%00110000
    .a8
    .i8
    jsr HoldNetworkWork
    ldy #RequestSocket
    lda [CallList],y
    jsr CheckResponder
    .a16
    .i16
    bne Finish
    sep #%00110000
    .a8
    .i8
    ldy #ResponseFlags
    lda [CallList],y
    and #EXACTLY_ONCE
    beq SendOnce
    jsr FindTransactionOfList
    .a16
    .i16
    rep #%00110000
    bne SendAndWait
    lda #ERROR_NO_TRANSACTION
    bra Finish

    ;; Sends the responses, and waits for the release.
    SendAndWait:
    ; An error is lost here.
    jsr SendWanted
    jmp MarkBusy

    ;; Sends them, and that is all.
    SendOnce:
    .a8
    .i8
    jsr SendWanted

    ;; Ends the call.
    Finish:
    .a16
    .i16
    jmp EndCall
.endproc

;; Sends the responses that the list says are wanted.
;; In: CallList = the list of <SendResponse>
;; Out: A = 0 or the error, 16 bits wide; with nothing to send only its low byte is 0
.proc SendWanted
    sep #%00110000
    .a8
    .i8
    ldy #ResponseWanted
    lda [CallList],y
    jsr SendResponses
    .a16
    .i16
    rts
.endproc

;; Finds the transaction that a response belongs to, gives it the list, and starts its 30 seconds.
;; In: CallList = the list of <SendResponse>
;; Out: zero = set when there is none
.proc FindTransactionOfList
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda CallList
    sta FieldSource
    lda CallList + 2
    sta FieldSource + 2
    pea Transactions - TransactionLink
    pea ResponseListFields
    ldy #TransactionLink
    jsr FindEntry
    php
    beq Done
    ldy #TransactionList
    lda FieldSource
    pha
    sta [CallList],y
    iny
    iny
    lda FieldSource + 2
    pha
    sta [CallList],y
    sep #%00110000
    .a8
    .i8
    ldy #TransactionTicks
    lda #RELEASE_TICKS
    sta [CallList],y
    rep #%00110000
    .a16
    .i16
    pla
    sta CallList + 2
    pla
    sta CallList

    ;; Returns the search's zero.
    Done:
    plp
    rts
.endproc

;; Sends responses, up to the first that gives an error.
;; In: A = a bit for each to send, CallList = the list of <SendResponse>
;; Out: A = 0 or the error, 16 bits wide; with nothing to send only its low byte is 0
.proc SendResponses
    .a8
    .i8
    sep #%00110000
    pha
    ldy #ResponseCount
    lda [CallList],y
    tax
    pla
    and l:FIRMWARE_BANK + LowResponses,x
    pha
    lda #KIND_RESPONSE
    sta TransactionHeader
    lda #$FF
    sta TransactionHeader + 1

    ;; Takes the next bit.
    NextResponse:
    pla
    beq Done
    inc TransactionHeader + 1
    lsr a
    pha
    bcc NextResponse
    bne SetEnd
    ldy #ResponseFlags
    lda [CallList],y
    and #SEND_STATUS
    ora TransactionHeader
    sta TransactionHeader

    ;; Marks the packet that ends the whole message.
    SetEnd:
    lda TransactionHeader + 1
    tax
    inc a
    ldy #ResponseTotal
    cmp [CallList],y
    bcc SendIt
    bne NextResponse
    lda #END_OF_MESSAGE
    ora TransactionHeader
    sta TransactionHeader

    ;; Sends the response.
    SendIt:
    ldy #ResponseFlags
    lda [CallList],y
    and #EXACTLY_ONCE
    ora TransactionHeader
    sta TransactionHeader
    txa
    asl a
    asl a
    pha
    asl a
    adc 1,s
    plx
    jsr SendTransactionPacket
    beq NextResponse
    ply

    ;; Every bit was seen.
    Done:
    rep #%00110000
    .a16
    .i16
    rts
.endproc

;; OpenATPSocket, call $14: opens a socket that takes requests.
;; In: CallList = the list
.proc OpenResponder
    jsr HoldNetworkWork
    ldy #SocketNumber
    lda [CallList],y
    ldx #ReceiveRequest
    ldy #.bankbyte(FIRMWARE_BANK)
    jsr OpenTransactionSocket
    bne Finish
    sep #%00110000
    .a8
    .i8
    txa
    ldy #SocketNumber
    sta [CallList],y
    rep #%00110000
    .a16
    .i16
    lda #0

    ;; Ends the call.
    Finish:
    jmp EndCall
.endproc

;; CloseATPSocket, call $15: closes such a socket, and ends the calls that wait on it.
;; In: CallList = the list
.proc CloseResponder
    jsr HoldNetworkWork
    rep #%00110000
    ldy #ListResult
    lda #0
    sta [CallList],y
    sep #%00110000
    .a8
    .i8
    ldy #SocketNumber
    lda [CallList],y
    sta ClosingSocket
    jsr CloseTransactionSocket
    .a16
    .i16
    beq EndWaiting
    jmp EndCall

    ;; Ends the calls that wait on the socket, and forgets the transactions.
    EndWaiting:
    pea Listeners - ListenLink
    pea CloseIfListening
    ldy #ListenLink
    jsr WalkList
    pea Transactions - TransactionLink
    pea CloseIfResponding
    ldy #TransactionLink
    jsr WalkList
    jsr ReleaseNetworkWork
    rtl
.endproc

;; Ends a <ListenForRequest> on the socket that closes, for <WalkList>.
;; Entry:
;;   EndClosed = ends the call, for <CloseIfResponding>
;; Out: carry = clear
.proc CloseIfListening
    sep #%00110000
    .a8
    .i8
    ldy #RequestSocket
    lda [ThisEntry],y
    cmp ClosingSocket
    beq SameSocket
    clc
    rts

    ;; Takes the list out.
    SameSocket:
    rep #%00110000
    .a16
    .i16
    lda ThisEntry
    sta CallList
    lda ThisEntry + 2
    sta CallList + 2
    ldy #ListenLink
    jsr UnlinkEntry

    ;; Ends the call with <ERROR_SOCKET_CLOSED>.
    EndClosed:
    jsr HoldNetworkWork
    lda #ERROR_SOCKET_CLOSED
    jsl l:FIRMWARE_BANK + EndCall

    ;; Goes on with the next entry.
    GoOn:
    clc
    rts
.endproc

;; Forgets a transaction on the socket that closes, for <WalkList>, and ends its <SendResponse>.
;; Out: carry = clear
.proc CloseIfResponding
    sep #%00110000
    .a8
    .i8
    ldy #RequestSocket
    lda [ThisEntry],y
    cmp ClosingSocket
    beq SameSocket
    clc
    rts

    ;; Frees the transaction.
    SameSocket:
    rep #%00110000
    .a16
    .i16
    lda ThisEntry
    sta OtherEntry
    sta CallList
    lda ThisEntry + 2
    sta OtherEntry + 2
    sta CallList + 2
    ldy #TransactionLink
    jsr UnlinkEntry
    jsr FreeEntry
    jsr TakeTransactionList
    beq CloseIfListening::GoOn
    bra CloseIfListening::EndClosed
.endproc

;; RelATPCB, call $19: forgets a transaction, as when the release comes. A response that waits ends with an error.
;; In: CallList = the list
.proc ReleaseTransaction
    rep #%00110000
    jsr HoldNetworkWork
    ldy #ListResult
    lda #0
    sta [CallList],y
    lda CallList
    sta FieldSource
    lda CallList + 2
    sta FieldSource + 2
    pea Transactions - TransactionLink
    pea ReleaseFields
    ldy #TransactionLink
    jsr FindEntry
    beq NotFound
    jsr ForgetTransaction
    beq Return
    lda #ERROR_RESPONSE_RELEASED
    jmp EndCall

    ;; Returns.
    Return:
    jsr ReleaseNetworkWork
    rtl

    ;; There is no such transaction.
    NotFound:
    lda #ERROR_NO_TRANSACTION
    jmp EndCall
.endproc

;; GetATPReq, call $16: waits for a request on a socket that <OpenResponder> opened.
;; In: CallList = the list
.proc ListenForRequest
    sep #%00110000
    .a8
    .i8
    jsr HoldNetworkWork
    ldy #RequestSocket
    lda [CallList],y
    jsr CheckResponder
    .a16
    .i16
    beq Listen
    jmp EndCall

    ;; Puts the list with those that wait.
    Listen:
    rep #%00110000
    pea Listeners - ListenLink
    pei (CallList + 2)
    pei (CallList)
    ldy #ListenLink
    jsr LinkEntry
    jmp MarkBusy
.endproc

;; Takes a datagram for a socket that <OpenResponder> opened: a request or a release. Far: a jsl calls it.
;; In: PacketEntry = the header, <PacketHeader>
.proc ReceiveRequest
    rep #%00110000
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    lda #KEPT_ZERO_BYTES
    ldx #CallList
    jsr PushZeroBytes
    ldx CallList
    ldy #.bankbyte(NETWORK_BANK)
    stx FieldSource
    sty FieldSource + 2
    pei (FieldSource + 1)
    plb
    plb
    stz PacketError
    jsr ReadTransactionHeader
    sep #%00110000
    .a8
    .i8
    bne Drop
    lda TransactionHeader
    tax
    asl a
    bpl Drop
    bcs Release
    txa
    and #EXACTLY_ONCE
    beq TakeRequest
    jsr FindTransaction
    beq TakeRequest
    ldy #TransactionTicks
    lda #RELEASE_TICKS
    sta [CallList],y
    jsr TakeTransactionList
    .a16
    .i16
    sep #%00110000
    .a8
    .i8
    beq Drop
    lda TransactionHeader + 1
    ldy #ResponseWanted
    and [CallList],y
    pha
    jsr SendResponses
    .a16
    .i16
    sep #%00110000
    .a8
    .i8
    pla
    tax
    ldy #ResponseWanted
    eor [CallList],y
    pha
    txa
    sta [CallList],y
    pla
    beq Drop
    jsr ReportArrived

    ;; Drops the packet.
    Drop:
    .a16
    .i16
    rep #%00100000
    sec
    lda #READ_AND_DROP
    jsr ReadPacketBuffer

    ;; Leaves without dropping it.
    Leave:
    jmp ReceiveResponse::LeaveListener

    ;; The other end has all the responses.
    Release:
    .a8
    .i8
    jsr FindTransaction
    beq Drop
    jsr ForgetTransaction
    .a16
    .i16
    beq Drop
    bra EndReceived
.endproc

;; Takes the call's list, which is a transaction, out of <Transactions>, and frees it.
;; Entry:
;;   FreeTransaction = only frees it, for <TimeTransaction>, which takes it out of the list itself
;; Out: CallList = the list that it had, zero = set for none
.proc ForgetTransaction
    rep #%00110000
    pea Transactions - TransactionLink
    ldy #TransactionLink
    jsr RemoveEntry

    ;; Frees the call's list, a transaction.
    FreeTransaction:
    lda CallList
    sta OtherEntry
    lda CallList + 2
    sta OtherEntry + 2
    jsr FreeEntry
    jsr TakeTransactionList
    rts
.endproc

;; Ends a program's call from <ReceiveRequest>, with the result in <PacketError>.
.proc EndReceived
    jsr HoldNetworkWork
    rep #%00110000
    lda PacketError
    jsl l:FIRMWARE_BANK + EndCall
    bra ReceiveRequest::Drop
.endproc

;; Gives a new request to the program that waits for one, and keeps it as a transaction when it is to happen exactly
;; once.
;; In: TransactionHeader = the request's header, FieldSource = the datagram's
.proc TakeRequest
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    pea Listeners - ListenLink
    pea ListenFields
    ldy #ListenLink
    jsr FindEntry
    beq ReceiveRequest::Drop
    clc
    lda CallList
    adc #RequestBufferLength
    sta BufferEntry
    lda CallList + 2
    adc #0
    sta BufferEntry + 2
    jsr ReadIntoResponseBuffer::ReadIntoBuffer
    bne ReceiveRequest::Leave
    pei (CallList + 2)
    pei (CallList)
    jsr CopyRequestFields
    sep #%00110000
    .a8
    .i8
    pea Listeners - ListenLink
    ldy #ListenLink
    jsr RemoveEntry
    .a16
    .i16
    sep #%00110000
    .a8
    .i8
    ldy #ListenWanted
    lda TransactionHeader + 1
    sta [CallList],y
    ldy #ListenFlags
    lda TransactionHeader
    sta [CallList],y
    and #EXACTLY_ONCE
    beq EndReceived
    jsr TakeFreeEntry
    .a16
    .i16
    beq NoMemory
    lda #0
    ldy #TransactionList
    sta [OtherEntry],y
    iny
    iny
    sta [OtherEntry],y
.if ROM_VERSION = 3
    ldy #TransactionTicks
    lda #RELEASE_TICKS
    php
    sep #%00100000
    sta [OtherEntry],y
    plp
.endif
    pea Transactions - TransactionLink
    pei (OtherEntry + 2)
    pei (OtherEntry)
    pei (OtherEntry + 2)
    pei (OtherEntry)
    jsr CopyRequestFields
    ldy #TransactionLink
    jsr LinkEntry
.if ROM_VERSION = 3
    brl EndReceived
.else
    bra EndReceived
.endif

    ;; There is no memory for one more transaction.
    NoMemory:
    rep #%00110000
    lda #ERROR_NO_MEMORY
    sta PacketError
    brl EndReceived
.endproc

;; Copies what says which request it is to a list or a transaction.
;; The stack has the address and the bank, which <CopyRequestFields> takes.
.proc CopyRequestFields
    plx
    pla
    sta ThisEntry
    pla
    sta ThisEntry + 2
    pea TransactionFields - FIELDS_START
    pla
    sta OtherEntry
    phk
    phk
    pla
    sta OtherEntry + 2
    phx
    jsr CopyFields
    rts
.endproc

;; Finds the transaction that a packet belongs to.
;; Out: CallList = the transaction, A = 8 bits wide, zero = set when there is none
.proc FindTransaction
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    pea Transactions - TransactionLink
    pea TransactionFields
    ldy #TransactionLink
    jsr FindEntry
    sep #%00110000
    .a8
    .i8
    rts
.endproc
.a16
.i16

;; Goes from a transaction to the list of its <SendResponse>.
;; In: CallList = the transaction
;; Out: CallList = the list, zero = set when it has none
.proc TakeTransactionList
    rep #%00110000
    ldy #TransactionList
    lda [CallList],y
    pha
    iny
    iny
    lda [CallList],y
    sta CallList + 2
    pla
    sta CallList
    ora CallList + 2
    rts
.endproc

;; Puts the responses that the other end no longer asks for in the list, and runs the program's routine for them.
;; In: A = a bit for each response, CallList = the list of <SendResponse>
.proc ReportArrived
    .a8
    .i8
    sep #%00110000
    ldy #ResponseArrived
    sta [CallList],y
    ldy #ResponseRoutine
    jsl l:FIRMWARE_BANK + RunListRoutine
    .a16
    .i16
    rts
.endproc

;; Puts a transaction's memory first in <FreeTransactions>.
;; In: OtherEntry = its address
.proc FreeEntry
    rep #%00110000
    lda FreeTransactions
    sta [OtherEntry]
    ldy #2
    lda FreeTransactions + 2
    sta [OtherEntry],y
    lda OtherEntry
    sta FreeTransactions
    lda OtherEntry + 2
    sta FreeTransactions + 2
    rts
.endproc

;; Makes <FreeTransactions> of all the memory for transactions.
.proc FreeAllTransactions
    rep #%00110000
    lda #TransactionMemory
    sta OtherEntry
    lda #.bankbyte(NETWORK_BANK)
    sta OtherEntry + 2
    ldx #TRANSACTION_COUNT

    ;; Frees one.
    FreeNext:
    jsr FreeEntry
    clc
    lda OtherEntry
    adc #TRANSACTION_SIZE
    sta OtherEntry
    lda OtherEntry + 2
    adc #0
    sta OtherEntry + 2
    dex
    bne FreeNext
    rts
.endproc

;; Takes memory for a transaction.
;; Out: OtherEntry = its address, zero = set when there is none
.proc TakeFreeEntry
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    pea FreeTransactions - TransactionLink
    pea TakeFirstEntry
    stz OtherEntry
    stz OtherEntry + 2
    ldy #TransactionLink
    jsr WalkList
    lda OtherEntry
    ora OtherEntry + 2
    rts
.endproc

;; <TakeFreeEntry>'s routine for <WalkList>.
;; Out: carry = set
.proc TakeFirstEntry
    lda ThisEntry
    sta OtherEntry
    lda ThisEntry + 2
    sta OtherEntry + 2
    jsr UnlinkEntry
    sec
    rts
.endproc
