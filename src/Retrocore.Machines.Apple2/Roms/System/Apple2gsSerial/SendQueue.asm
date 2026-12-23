; retrocore: style=strict
;; The extended interface's call that prints in the background.

;; SendQueue: prints the characters that a program put in the output buffer, in the background. The list has their
;; count, and the address of a recharge routine for more.
;;
;; The firmware goes to the address with its first and last bytes exchanged: <CallRecharge> takes 1 from the byte at 8
;; of the list, which is the bank, and uses it as the low byte.
;; In: X = the port's page
.proc SendQueueCall
    bcc IsCall
    jmp ExtendedCall::BadCall

    ;; Uses buffers from here on, without interrupts for now.
    IsCall:
    phx
    jsr DisableInterrupts
    plx
    lda FlowModes,x
    ora #FLOW_BUFFERED | FLOW_BACKGROUND
    sta FlowModes,x
    phy
    ldy #4
    rep #%00110000
    .a16
    .i16
    lda [$00],y
    bne HasCharacters

    ; None: ends the printing, and the buffers with it.
    sep #%00110000
    .a8
    .i8
    ply
    lda FlowModes,x
    and #<~(FLOW_BUFFERED | FLOW_BACKGROUND)
    sta FlowModes,x
    jmp ExtendedCall::Success

    ;; The queue has that many, from the buffer's start.
    HasCharacters:
    .a16
    .i16
    pha
    sec
    sep #%00110000
    .a8
    .i8
    jsr FindQueue
    rep #%00110000
    .a16
    .i16
    pla
    phx
    tyx
    sta QueueIn,x
    lda #0
    sta QueueOut,x
    plx
    sep #%00110000
    .a8
    .i8

    ; The recharge routine's address.
    phx
    ldy #8
    cpx #MODEM_PORT
    ldx #2

    ;; Copies a byte.
    CopyAddress:
    lda [$00],y
    bcs Modem
    sta PrinterRecharge,x
    bra NextByte

    ;; The modem port's.
    Modem:
    sta ModemRecharge,x

    ;; Goes on to the byte before.
    NextByte:
    dey
    dex
    bpl CopyAddress
    plx
    ply
    jsr EnableInterrupts

    ; X is <SCC_MASTER> now, unless the network has the port, so this reads another byte than the port's flag.
    lda NetworkFlag,x
    bpl Return
    jsl NetworkPrintVector

    ;; Returns no error.
    Return:
    jmp ExtendedCall::Success
.endproc
