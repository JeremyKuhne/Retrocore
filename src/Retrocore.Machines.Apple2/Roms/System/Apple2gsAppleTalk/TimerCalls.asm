; retrocore: style=strict
;; The timers, the start of the protocols, and the packets of the transactions ($2648-$28C0).

;; InstallTimer, call 4: waits for some quarter-seconds.
;; In: CallList = the list
.proc StartTimer
    rep #%00110000
    jsr HoldNetworkWork
.if ROM_VERSION = 3
    ldy #TimerStart
    lda TickCount
    sta [CallList],y

    ; A timer without time ends at once.
    ldy #TimerTicks
    lda [CallList],y
    beq StopTimer::Finish
.endif
    pea Timers - TimerLink
    pei (CallList + 2)
    pei (CallList)
    ldy #TimerLink
    jsr LinkEntry
.if ROM_VERSION != 3
    ldy #TimerStart
    lda TickCount
    sta [CallList],y
.endif
    lda #CALL_IS_TIMING
    jmp EndCall
.endproc

;; RemoveTimer, call 5: stops a timer without its end. In ROM 03 also CancelTimer, call $45, which runs its routine too.
;; In: CallList = the list
.proc StopTimer
    rep #%00110000
    jsr HoldNetworkWork
    pea Timers - TimerLink
    ldy #TimerLink
    jsr RemoveEntry
    beq NotFound
.if ROM_VERSION = 3
    ldy #ListCall
    lda [CallList]
    and #$FF00
    cmp #CALL_CANCEL_TIMER << 8
    bne Good

    ; CancelTimer: runs the timer's routine, with the error in the list.
    lda [CallList]
    ora #GOES_ON_ALONE
    sta [CallList]
    lda #ERROR_TIMER_CANCELLED
    bra Finish

    ;; RemoveTimer: no error.
    Good:
.endif
    lda #0

    ;; Ends the call.
    Finish:
    jmp EndCall

    ;; There is no such timer.
    NotFound:
    lda #ERROR_NO_TIMER
    bra Finish
.endproc

;; Counts the time that has gone by, for the timers and the transactions.
;; In: A = the quarter-seconds, in the low byte
.proc CountTicks
.if ROM_VERSION = 3
    ldx ProtocolsStarted
    beq Return
.endif
    and #$00FF
    sta ElapsedTicks
.if ROM_VERSION = 3
    clc
    adc ClockTicks
    sta ClockTicks

    ; Looks at the clock for quarter-seconds that no interrupt counted.
    php
    sep #%00110000
    jsl ReadTimeVector
    plp
    lda ClockTime
    and #$00FF
    tax

    ;; Finds the seconds since the last time.
    SubtractSecond:
    sec
    sbc LastSecond
    bcs CheckSeconds

    ; The low byte of the clock's count has gone past $FF.
    txa
    adc #$0100
    bra SubtractSecond

    ;; Counts the quarter-seconds of the clock once 10 seconds are over.
    CheckSeconds:
    cmp #CLOCK_SECONDS
    bcc CountThem
    stx LastSecond
    asl a
    asl a
    sec
    sbc ClockTicks
    stz ClockTicks
    bcc CountThem
    clc
    adc ElapsedTicks
    sta ElapsedTicks

    ;; Counts them.
    CountThem:
    lda ElapsedTicks
.endif
    clc
    adc TickCount
    sta TickCount
    lda #KEPT_ZERO_BYTES
    ldx #CallList
    jsr PushZeroBytes
    jsr TimeTransactions
    pea Timers - TimerLink
    pea TimeTimer
    ldy #TimerLink
    jsr WalkList
    lda #KEPT_ZERO_BYTES
    ldy #CallList
    jsr PullZeroBytes

    ;; Returns.
    Return:
    rts
.endproc

;; Counts a timer's time, for <WalkList>, and ends the call at its end.
;; Out: carry = clear
.proc TimeTimer
    sec
    ldy #TimerTicks
    lda [ThisEntry],y
    sbc ElapsedTicks
    sta [ThisEntry],y
    beq Expired
    bcc Expired

    ;; Goes on with the next timer.
    GoOn:
    clc
    rts

    ;; Ends the timer.
    Expired:
    ldy #TimerStart
    lda TickCount
    sta [ThisEntry],y
    lda ThisEntry
    sta CallList
    lda ThisEntry + 2
    sta CallList + 2
    ldy #TimerLink
    jsr UnlinkEntry
    jsr HoldNetworkWork
    lda #0
    jsl l:FIRMWARE_BANK + EndCall
    bra GoOn
.endproc

;; Opens a socket for transactions.
;; In: A = the socket or 0 for any, X = its routine, Y = the routine's bank
;; Out: A = 0 or <ERROR_NO_TRANSACTION_SOCKET>, X = the socket, zero = clear for an error
.proc OpenTransactionSocket
    stx WorkList + SocketRoutine
    sty WorkList + SocketRoutine + 2
    sep #%00110000
    .a8
    .i8
    sta WorkList + SocketNumber
    lda #CALL_OPEN_SOCKET
    sta WorkList + ListCall
    jsr CallWithWorkList
    .a16
    .i16
    beq Return
    lda #ERROR_NO_TRANSACTION_SOCKET

    ;; Returns.
    Return:
    rts
.endproc

;; Makes a call with <WorkList>.
;; Out: A = its result, X = the socket in the list, zero = set for no error
.proc CallWithWorkList
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    ldx #WorkList
    ldy #.bankbyte(NETWORK_BANK)
    jsr CallNetwork
    sep #%00110000
    .a8
    .i8
    ldx WorkList + SocketNumber
    rep #%00110000
    .a16
    .i16
    lda WorkList + ListResult
    rts
.endproc

;; Closes a socket.
;; In: A = the socket
;; Out: A = 0 or <ERROR_BAD_TRANSACTION_SOCKET>, zero = clear for an error
.proc CloseTransactionSocket
    .a8
    .i8
    sep #%00110000
    sta WorkList + SocketNumber
    lda #CALL_CLOSE_SOCKET
    sta WorkList + ListCall
    jsr CallWithWorkList
    .a16
    .i16
    beq Return
    lda #ERROR_BAD_TRANSACTION_SOCKET

    ;; Returns.
    Return:
    rts
.endproc

;; Init, call 1: starts the network's protocols.
;; In: CallList = the list
;; Entry:
;;   StartProtocols = without the jump for Control-Reset, for <RestartNetwork>
.proc StartNetwork
.if ROM_VERSION = 3
    lda l:FIRMWARE_BANK + RestartJump
    sta NetworkResetVector
    lda l:FIRMWARE_BANK + RestartJump + 2
    sta NetworkResetVector + 2

    ;; Starts the protocols.
    StartProtocols:
    rep #%00110000
    php
    sei

    ; <ReadTimeHex> gives 8 bytes. The first is the second.
    pea 0
    pea 0
    pea 0
    pea 0
    ldx #TOOL_READ_TIME
    jsl ToolDispatcher
    pla
    plx
    plx
    plx
    and #$00FF
    sta LastSecond
    plp
    ldx #ReadHeaderStart
.else
    lda #JML_OPCODE | <RestartNetwork << 8
    sta NetworkResetVector
    lda #>RestartNetwork | .bankbyte(FIRMWARE_BANK) << 8
    sta NetworkResetVector + 2

    ;; Starts the protocols.
    StartProtocols:
    rep #%00110000
    ldx #ReadHeaderStart
.endif
    ldy #ReadHeaderList
    lda #READ_LIST_SIZE - 1
    mvn .bankbyte(FIRMWARE_BANK), .bankbyte(NETWORK_BANK)
    sep #%00110000
    .a8
    .i8
    lda #0
    ldy #TRANSACTION_LISTS_SIZE

    ;; Clears a byte.
    ClearNext:
    sta Requests - 1,y
    dey
    bne ClearNext
    rep #%00110001
    .a16
    .i16
    jsl l:FIRMWARE_BANK + StartLink
.if ROM_VERSION = 0
    rep #%00110000
.else
    tax
    bne Return
    inc ProtocolsStarted
.endif
    jsr StartDatagrams
    jsr FreeAllTransactions

    ;; Returns.
    Return:
    rtl
.endproc

.if ROM_VERSION = 3
;; The jump that <StartNetwork> puts at <NetworkResetVector>.
RestartJump:
    jml FIRMWARE_BANK + RestartNetwork

.endif
;; Starts the protocols again after Control-Reset, with <StartList>. Far: a jsl calls it.
.proc RestartNetwork
    lda #NETWORK_STACK_START
    sta NetworkStack
.if ROM_VERSION = 3
    jsr EmptyPacketQueue
.endif
    ldx #CallList
    lda #KEPT_ZERO_BYTES
    jsr PushZeroBytes
    stz StartList + StartNode
    lda #StartList
    sta CallList
    lda #.bankbyte(NETWORK_BANK)
    sta CallList + 2
    jsl l:FIRMWARE_BANK + StartNetwork::StartProtocols
    ldy #CallList
    lda #KEPT_ZERO_BYTES
    jsr PullZeroBytes
    rtl
.endproc

;; Reads the first 8 bytes of a datagram's data to <TransactionHeader>.
;; Out: A = the error, zero = set for none
.proc ReadTransactionHeader
    rep #%00110000
    ldx #ReadHeaderList
    ldy #.bankbyte(NETWORK_BANK)
    jsr CallNetwork
    lda ReadHeaderList + ListResult
    rts
.endproc

;; Reads the rest of a packet into the buffer that an entry of the list's buffers says, with its header's four bytes for
;; the user.
;; In: A = the entry's offset, Y = the offset of the buffers' address in the list
;; Entry:
;;   ReadIntoBuffer = <BufferEntry> has the entry's address
;; Out: A = <PacketError>, zero = set for no error
.proc ReadIntoResponseBuffer
    rep #%00110001
    adc [CallList],y
    sta BufferEntry
    iny
    iny
    lda #0
    adc [CallList],y
    sta BufferEntry + 2

    ;; Reads into <BufferEntry>.
    ReadIntoBuffer:
    rep #%00110000
    stz PacketError
    lda #CALL_READ_BUFFER << 8
    sta WorkList
    sta WorkList + ReadDrop - 1
    ldy #BufferUserBytes
    lda TransactionHeader + 4
    sta [BufferEntry],y
    lda TransactionHeader + 6
    iny
    iny
    sta [BufferEntry],y
    ldy #BufferAddress
    lda [BufferEntry],y
    sta WorkList + ReadBufferAddress
    iny
    iny
    lda [BufferEntry],y
    sta WorkList + ReadBufferAddress + 2
    ldy #0
    lda [BufferEntry],y
    sta WorkList + ReadLength
    jsr CallWithWorkList
    beq SetCount
    cmp #ERROR_END_OF_PACKET
    beq SetCount
    cmp #ERROR_DATA_LOST
    bne KeepError
    lda WorkList + ReadCount
    ora #BYTES_LOST
    sta WorkList + ReadCount

    ;; Sets the count of bytes that came.
    SetCount:
    lda WorkList + ReadCount
    ldy #BufferCount
    sta [BufferEntry],y
    lda PacketError
    rts

    ;; Keeps another error.
    KeepError:
    sta PacketError
    bra SetCount
.endproc

;; Sends a packet of a transaction, with <TransactionHeader>.
;; In: A = <SEND_REQUEST_BUFFER> for a request, whose buffer is <BufferEntry>'s, or the offset of a response's entry in
;;   the list's buffers
;; In: CallList = the list, TransactionHeader = the kind and the responses' bits or number
;; Out: A = 8 bits wide, X = 8 bits wide
.proc SendTransactionPacket
    rep #%00110000
    tax
    lda #CALL_SEND_DATAGRAM << 8
    sta WorkList
    sep #%00110000
    .a8
    .i8
    lda #DATAGRAM_TRANSACTION
    sta WorkList + DatagramKind
    ldy #RequestSocket
    lda [CallList],y
    sta WorkList + DatagramFromSocket

    ; For a response this is a byte after its list.
    ldy #RequestFlags
    lda [CallList],y
    and #%00000001
    sta WorkList + DatagramWantsSum
    rep #%00100000
    .a16
    ldy #RequestNetwork
    lda [CallList],y
    sta WorkList + DatagramNetwork
    ldy #RequestNetwork + 2
    lda [CallList],y
    sta WorkList + DatagramNetwork + 2
    lda #PacketBuffers
    sta WorkList + DatagramBuffers
    lda #.bankbyte(NETWORK_BANK)
    sta WorkList + DatagramBuffers + 2
    txa
    inx
    beq SetPacket
    clc
    ldy #ResponseBuffers
    adc [CallList],y
    sta BufferEntry
    ldy #ResponseBuffers + 2
    lda #0
    adc [CallList],y
    sta BufferEntry + 2

    ;; Sets the rest of the header and the data.
    SetPacket:
    ldy #RequestNumber
    lda [CallList],y
    sta TransactionHeader + 2
    ldy #BufferUserBytes
    lda [BufferEntry],y
    sta TransactionHeader + 4
    iny
    iny
    lda [BufferEntry],y
    sta TransactionHeader + 6
    lda #TransactionHeader
    sta PacketBuffers + 8
    lda #.bankbyte(NETWORK_BANK)
    sta PacketBuffers + 10
    lda #TRANSACTION_HEADER_SIZE
    sta PacketBuffers + 6
    ldy #BufferAddress
    lda [BufferEntry],y
    sta PacketBuffers + 14
    iny
    iny
    lda [BufferEntry],y
    sta PacketBuffers + 16
    ldy #0
    lda [BufferEntry],y
    ldx TransactionHeader
    cpx #KIND_RELEASE
    bne SetLength
    lda #0

    ;; Sets the length of the data, 0 for a release.
    SetLength:
    sta PacketBuffers + 12
    lda #BUFFERS_END
    sta PacketBuffers + 18
    jsr CallWithWorkList
    .i16
    sep #%00110000
    .a8
    .i8
    rts
.endproc
.a16
.i16

;; Looks whether a socket is one that <OpenResponder> opened.
;; In: A = the socket
;; Out: zero = set when it is one, A = <ERROR_BAD_TRANSACTION_SOCKET> when it is not
.proc CheckResponder
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    jsr FindSocket
    cpx #ReceiveRequest
    bne NotOne
    tya
    and #$00FF
    cmp #.bankbyte(FIRMWARE_BANK)
    bne NotOne
    rts

    ;; It is not one.
    NotOne:
    lda #ERROR_BAD_TRANSACTION_SOCKET
    rts
.endproc
