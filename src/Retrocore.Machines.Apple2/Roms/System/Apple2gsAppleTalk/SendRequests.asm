; retrocore: style=strict
;; The transactions, for the end that asks, and the time of both ends ($1FAE-$229E).

;; SendATPReq, call $12: sends a request for a transaction, and gets the responses.
;; In: CallList = the list
.proc SendRequest
    jsr HoldNetworkWork
.if ROM_VERSION = 3
    ldy #RequestBufferLength
    lda [CallList],y
    cmp #TRANSACTION_MOST + 1
    bcc OpenSocketForIt
    lda #ERROR_TRANSACTION_LENGTH
    bra Fail

    ;; The data is not too long.
    OpenSocketForIt:
.endif
    sep #%00110000
    .a8
    .i8
    ldy #RequestBufferCount
    lda [CallList],y
    cmp #RESPONSES + 1
    bcc OpenIt
    rep #%00110000
    .a16
    .i16
    lda #ERROR_TOO_MANY_RESPONSES
    bra Fail

    ;; Opens a socket for the responses.
    OpenIt:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    ldx #ReceiveResponse
    ldy #.bankbyte(FIRMWARE_BANK)
    lda #ANY_SOCKET
    jsr OpenTransactionSocket
    bne Fail
    sep #%00110000
    .a8
    .i8
    txa
    ldy #RequestSocket
    sta [CallList],y
    ldy #RequestRetries
    lda [CallList],y
    ldy #RequestRetriesLeft
    sta [CallList],y
    lda #0
    ldy #RequestReceived
    sta [CallList],y
    rep #%00110000
    .a16
    .i16
    pea Requests - RequestLink
    pei (CallList + 2)
    pei (CallList)
    ldy #RequestLink
    jsr LinkEntry
    inc LastRequest
    lda LastRequest
    xba
    ldy #RequestNumber
    sta [CallList],y
    jsr SendRequestPacket
    .a8
    .i8
.if ROM_VERSION != 3
    beq Busy

    ; The datagram was too long, or could not be sent for another reason, which a try later may change.
    rep #%00110000
    .a16
    .i16
    cmp #ERROR_DATAGRAM_LENGTH
    bne Busy

    ; Goes past the <ReleaseNetworkWork> of <EndCall>, so the network's work stays held.
    lda #ERROR_TRANSACTION_LENGTH
    ldy #ListResult
    sta [CallList],y
    jmp CompleteRequest
.endif

    ;; The call waits for its answer.
    Busy:
    .a16
    .i16
    jmp MarkBusy

    ;; Ends the call with the error in A.
    Fail:
    jmp EndCall
.endproc

;; Takes a datagram for a socket that <SendRequest> opened: a response. Far: a jsl calls it.
;; In: PacketEntry = the header, <PacketHeader>
;; Entry:
;;   LeaveListener = puts page zero back, for <ReceiveRequest>
.proc ReceiveResponse
    rep #%00110000
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    ldx #CallList
    lda #KEPT_ZERO_BYTES
    jsr PushZeroBytes
    ldx CallList
    ldy #.bankbyte(NETWORK_BANK)
    stx FieldSource
    sty FieldSource + 2

    ; Makes $E1 the data bank. The program's stays on the stack of <RunRoutine>.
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
    and #TRANSACTION_KIND
    cmp #KIND_RESPONSE
    bne Drop
    pea Requests - RequestLink
    pea ResponseFields
    ldy #RequestLink
    jsr FindEntry
    .a16
    .i16
    sep #%00110000
    .a8
    .i8
    beq Drop
    lda TransactionHeader + 1
    ldy #RequestBufferCount
    cmp [CallList],y
    bcc TakeIt

    ;; Drops the packet.
    Drop:
    rep #%00100000
    .a16
    sec
    lda #READ_AND_DROP
    jsr ReadPacketBuffer

    ;; Puts page zero back.
    LeaveListener:
    rep #%00110000
    .i16
    ldy #CallList
    lda #KEPT_ZERO_BYTES
    jsr PullZeroBytes
    rtl

    ;; The number of the response is in A.
    TakeIt:
    .a8
    .i8
    tax
    lda l:FIRMWARE_BANK + ResponseBits,x
    ldy #RequestWanted
    and [CallList],y
    beq Drop
    rep #%00110000
    .a16
    .i16
    txa
    asl a
    asl a
    pha
    asl a
    adc 1,s
    plx
    ldy #RequestBuffers
    jsr ReadIntoResponseBuffer
    bne LeaveListener
    sep #%00110000
    .a8
    .i8
    ldy #RequestReceived
    lda [CallList],y
    inc a
    sta [CallList],y
    ldy #RequestWanted
    ldx TransactionHeader + 1
    lda TransactionHeader
    and #END_OF_MESSAGE
    beq ClearBit
    lda l:FIRMWARE_BANK + LowResponses,x
    and [CallList],y
    bra SetWanted

    ;; The response is no longer wanted.
    ClearBit:
    lda l:FIRMWARE_BANK + ResponseBits,x
    eor [CallList],y

    ;; Sets the bits that are still wanted.
    SetWanted:
    sta [CallList],y

    ; Asks for the rest again when the other end wants to know.
    php
    lda TransactionHeader
    and #SEND_STATUS
    beq CheckLast
    jsr SendRequestPacket

    ;; Ends the request when it has all.
    CheckLast:
    plp
    bne Leave
    rep #%00110000
    .a16
    .i16
    lda PacketError
    jsl l:FIRMWARE_BANK + CompleteRequest

    ;; Returns.
    Leave:
    bra LeaveListener
.endproc

;; Ends the first part of a call that waits for a packet or a timer: the result says that it is busy. It returns with
;; the call's own rtl.
.proc MarkBusy
    rep #%00110000
    lda #CALL_IS_BUSY
.endproc

;; Ends a call: sets the result, lets the network's work go on, and runs the program's routine. Far: a jsl calls it.
;; In: A = the result, CallList = the list
;; Entry:
;;   RunCompletion = the result is in the list already
.proc EndCall
    rep #%00110000
    ldy #ListResult
    sta [CallList],y
    jsr ReleaseNetworkWork
    sep #%00110000
    .a8
    .i8
    ora #0
    bpl RunCompletion

    ;; Returns to the caller, with 8-bit registers after a call that the program waits for or that is still busy, and
    ;; with 16-bit ones after <RunListRoutine>. <CallNetwork> takes both.
    Return:
    rtl

    ;; Runs the program's routine when the call goes on alone and is not busy.
    RunCompletion:
    sep #%00110000
    lda [CallList]
    bpl Return
    ldy #ListResult
    lda [CallList],y
    bmi Return
    ldy #ListCompletion
.endproc
.a16
.i16

;; Runs a program's routine if the list has one. <ThisEntry> stays, or becomes the entry before it when the routine
;; takes it out of its list. Far: a jsl calls it.
;; In: Y = the offset of the routine's address in the list, CallList = the list
.proc RunListRoutine
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    tax
    lda [CallList],y
    sta NetworkRoutine
    iny
    iny
    lda [CallList],y
    sta NetworkRoutine + 2
    ora NetworkRoutine
    beq EndCall::Return
    jsr GuardWalk
    lda WalkOffset
    pha
    jsl l:FIRMWARE_BANK + RunRoutine
    ply
.if ROM_VERSION = 3
    sty WalkOffset
.endif
    jsr UnguardWalk
    rtl
.endproc

;; Runs the routine at <NetworkRoutine>: in emulation mode when it is in bank 0, on the stack that the program's
;; emulation mode had, and else in native mode with 16-bit registers. Far: a jsl calls it.
;; The data bank stays as it was.
.proc RunRoutine
    rep #%00110000
    tsc
    tax

    ; The bank: bank 0 is for emulation mode.
    lda NetworkRoutine + 2
    beq InBankZero
    phx
    phb
    jsl l:NetworkCallNative

    ;; The routine returned: puts the data bank and the stack back.
    Returned:
    rep #%00110000
    plb
    pla
    tcs
    rtl

    ;; Goes to the emulation mode's stack when the native one is elsewhere.
    InBankZero:
    cpx #STACK_END
    bcc Emulate

    ; A program in native mode keeps the emulation mode's stack here.
    lda EmulationStack
    and #$00FF
    ora #STACK_PAGE
    tcs

    ;; Calls it with carry set for emulation mode.
    Emulate:
    sec
    phx
    phb
    jsl l:NetworkCallRoutine
    bra Returned
.endproc

;; Sends a request, or sends it again, and starts its time.
;; In: CallList = the list of <SendRequest>
;; Entry:
;;   SendControl = sends a packet with the kind in A, for <CompleteRequest>
;; Out: A = 8 bits wide, X = 8 bits wide
.proc SendRequestPacket
    sep #%00110000
    .a8
    .i8
    ldy #RequestInterval
    lda [CallList],y
    ldy #RequestTicks
    sta [CallList],y
    ldy #RequestFlags
    lda [CallList],y
    and #EXACTLY_ONCE
    ora #KIND_REQUEST

    ;; Sends the packet with the kind in A.
    SendControl:
    sep #%00110000
    sta TransactionHeader
    ldy #RequestWanted
    lda [CallList],y
    sta TransactionHeader + 1
    rep #%00110001
    .a16
    .i16
    lda CallList
    adc #RequestBufferLength
    sta BufferEntry
    lda CallList + 2
    adc #0
    sta BufferEntry + 2
    lda #SEND_REQUEST_BUFFER
    jsr SendTransactionPacket
    .a8
    .i8
    rts
.endproc
.a16
.i16

;; CancelATPReq, call $13: ends a request. The request's own result is then <ERROR_REQUEST_CANCELLED>.
;; In: CallList = the list
.proc CancelRequest
    rep #%00110000
    jsr HoldNetworkWork
    ldy #ListResult
    lda #0
    sta [CallList],y
    lda CallList
    sta FieldSource
    lda CallList + 2
    sta FieldSource + 2
    pea Requests - RequestLink
    pea CancelFields
    ldy #RequestLink
    jsr FindEntry
    beq NotFound
    lda #ERROR_REQUEST_CANCELLED
    jsl l:FIRMWARE_BANK + CompleteRequest
    jsr ReleaseNetworkWork
    rtl

    ;; There is no such request.
    NotFound:
    lda #ERROR_NO_TRANSACTION
    jmp EndCall
.endproc

;; Ends a request: takes it out of its list, sends the release when the transaction is to happen exactly once, and
;; closes the socket. Far: a jsl calls it.
;; In: A = the result, CallList = the request's list
.proc CompleteRequest
    rep #%00110000
    pha
    pea Requests - RequestLink
    ldy #RequestLink
    jsr RemoveEntry
    beq EndRequest::SetIt
    pla
    pha
    cmp #ERROR_TRANSACTION_LENGTH
    beq EndRequest::CloseIt
    ldy #RequestFlags
    lda [CallList],y
    and #EXACTLY_ONCE
    beq EndRequest::CloseIt
    lda #KIND_RELEASE
    jsr SendRequestPacket::SendControl
    .a8
    .i8
    bra EndRequest::CloseIt
.endproc
.a16
.i16

;; Closes a request's socket, sets its result and runs the program's routine. Far: a jsl calls it.
;; In: A = the result, CallList = the request's list
.proc EndRequest
    pha

    ;; Closes the socket.
    CloseIt:
    .a8
    .i8
    sep #%00110000
    ldy #RequestSocket
    lda [CallList],y
    jsr CloseTransactionSocket

    ;; Sets the result.
    SetIt:
    .a16
    .i16
    rep #%00110000
    pla
    ldy #ListResult
    sta [CallList],y
    jmp EndCall::RunCompletion
.endproc

;; Takes the call's list out of a list of lists.
;; The stack has the address of the head less Y, which <RemoveEntry> takes.
;; In: Y = the offset of the link
;; Out: A = 0 when it was not there, zero = set then
.proc RemoveEntry
    rep #%00110000
    stz EntryFound
    pla
    sta OtherEntry
    pea RemoveIfSame
    jsr WalkList
    pei (OtherEntry)
    lda EntryFound
    rts
.endproc

;; <RemoveEntry>'s routine for <WalkList>.
;; Out: carry = set for the entry
.proc RemoveIfSame
    lda CallList
    cmp ThisEntry
    bne Other
    lda CallList + 2
    cmp ThisEntry + 2
    bne Other
    jsr UnlinkEntry
    sec
    inc EntryFound
    rts

    ;; Goes on with the next entry.
    Other:
    clc
    rts
.endproc

;; Counts the time that has gone by for the requests and the transactions.
;; In: ElapsedTicks = the quarter-seconds
.proc TimeTransactions
    pea Requests - RequestLink
    pea TimeRequest
    ldy #RequestLink
    jsr WalkList
    pea Transactions - TransactionLink
    pea TimeTransaction
    ldy #TransactionLink
    jsr WalkList
    rts
.endproc

;; Counts a transaction's time, for <WalkList>. At its end the transaction is forgotten, and a response that waited for
;; the release fails.
;; Out: carry = clear
.proc TimeTransaction
    sep #%00110001
    .a8
    .i8
    ldy #TransactionTicks
    lda [ThisEntry],y
    sbc ElapsedTicks
    beq Expired
    bcc Expired
    sta [ThisEntry],y

    ;; Goes on with the next transaction.
    GoOn:
    clc
    rts

    ;; Forgets the transaction.
    Expired:
    rep #%00110000
    .a16
    .i16
    lda ThisEntry
    sta CallList
    lda ThisEntry + 2
    sta CallList + 2
    jsr ForgetTransaction::FreeTransaction
    php
    ldy #TransactionLink
    jsr UnlinkEntry
    plp
    beq GoOn
    jsr HoldNetworkWork
    lda #ERROR_NO_RELEASE
    jsl l:FIRMWARE_BANK + EndCall
    bra GoOn
.endproc

;; Counts a request's time, for <WalkList>. At its end the request is sent again, or fails after the last time.
;; Out: carry = clear
.proc TimeRequest
    lda ThisEntry
    sta CallList
    lda ThisEntry + 2
    sta CallList + 2
    sep #%00110001
    .a8
    .i8
    ldy #RequestTicks
    lda [CallList],y
    sbc ElapsedTicks
    sta [CallList],y
    beq TimeUp
    bcs GoOn

    ;; Counts a try, but not for <FOREVER>.
    TimeUp:
    ldy #RequestRetriesLeft
    lda [CallList],y
    beq GiveUp
    dec a
    cmp #FOREVER - 1
    beq Again
    sta [CallList],y

    ;; Sends the request again.
    Again:
    jsr SendRequestPacket

    ;; Goes on with the next request.
    GoOn:
    clc
    rts

    ;; The last try is over.
    GiveUp:
    rep #%00110000
    .a16
    .i16
    ldy #RequestLink
    jsr UnlinkEntry
    lda #ERROR_NO_RESPONSE
    jsl l:FIRMWARE_BANK + EndRequest
    bra GoOn
.endproc
