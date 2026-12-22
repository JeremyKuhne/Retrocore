; retrocore: style=strict
;; Slots 1 and 2's ROM pages ($C100-$C2FF): their entries, which programs call in bank $00, and more of the serial
;; firmware, which runs in bank $FF.

;; Slot 1's page, the printer port's.
.scope PrinterSlot

;; The page.
PAGE = PRINTER_PORT

.include "PortPage.asm"

.endscope

;; Reads the serial chip's register 0 for a port, or has the network give the same bits.
;; In: X = the port's page
;; Out: A = the bits
;; Out: Y = the port's chip
.proc ReadStatus
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    lda NetworkFlag,x
    bpl FromChip
    jsl NetworkStatusVector
    rts

    ;; The chip's.
    FromChip:
    lda SccControl,y
    rts
.endproc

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

    ; Unused.
    .byte 0, 0, $10, $10

;; Slot 2's page, the modem port's.
.scope ModemSlot

;; The page.
PAGE = MODEM_PORT

.include "PortPage.asm"

.endscope

;; Gives the serial chip the port's registers, and turns the interrupts on again when the port has buffers.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
.proc UpdatePort
    phx
    jsr ProgramPort
    plx
    lda FlowModes,x
    bit #FLOW_BUFFERED
    beq Return
    jsr EnableInterrupts

    ;; Returns.
    Return:
    rts
.endproc

;; GetPortStat: register 0 in the low byte of the port's status, and in the high one register 3, the chip's pending
;; interrupts, which only the printer port's channel gives.
;; In: carry = set for the odd code, which is no call
;; In: Y = the port's chip
.proc PortStatusCall
    bcs NoCall
    lda #SCC_INTERRUPT_PENDING
    jsr ReadRegister
    tax
    lda SccControl,y
    bra HandshakeCall::ReturnTwoBytes

    ;; There is no call to set it.
    NoCall:
    jmp ExtendedCall::BadCall
.endproc

;; GetSCC and SetSCC: a register of the port's channel.
;; In: carry = set for SetSCC
;; In: Y = the port's chip
.proc ChipRegisterCall
    phy
    ldy #4
    lda [$00],y
    tax
    iny
    lda [$00],y
    ply
    bcs HandshakeCall::WriteChip
    txa
    jsr ReadRegister
    ldy #5
    sta [$00],y
    bra HandshakeCall::Done
.endproc

;; GetDTR and SetDTR: the handshake output, in bit 7. GetDTR gives the rest of register 5 as well, and SetDTR adds the
;; value's other bits to it.
;; In: carry = set for SetDTR
;; In: Y = the port's chip
;; Entry:
;;   WriteChip = writes A to the register in X, and ends the call
;;   ReturnWord = ends the call with A as a word
;;   ReturnTwoBytes = ends it with A and X as a word
;;   Done = ends it
.proc HandshakeCall
    tyx
    lda TransmitControl,x
    bcc ReturnWord
    and #<~(SCC_DTR | SCC_SEND_BREAK)
    phy
    ldy #4
    ora [$00],y
    ply
    sta TransmitControl,x
    ldx #SCC_TRANSMIT

    ;; Writes a register.
    WriteChip:
    jsr WriteRegister
    bra Done

    ;; Gives a byte, with 0 above it.
    ReturnWord:
    ldx #0

    ;; Gives two bytes.
    ReturnTwoBytes:
    ldy #4
    sta [$00],y
    iny
    txa
    sta [$00],y

    ;; Ends the call without an error.
    Done:
    jmp ExtendedCall::Success
.endproc

;; The low bytes of the baud rate generator's count for each <BaudRate>: 0 for none, then 50, 75, 110, 134.5, 150, 300,
;; 600, 1200, 1800, 2400, 3600, 4800, 7200, 9600 and 19,200 baud.
BaudCountsLow:
    .lobytes 0, SCC_BAUD_CLOCK / 50 - 2, SCC_BAUD_CLOCK / 75 - 2, SCC_BAUD_CLOCK / 110 - 2
    .lobytes 2 * SCC_BAUD_CLOCK / 269 - 1, SCC_BAUD_CLOCK / 150 - 2, SCC_BAUD_CLOCK / 300 - 2, SCC_BAUD_CLOCK / 600 - 2
    .lobytes SCC_BAUD_CLOCK / 1200 - 2, SCC_BAUD_CLOCK / 1800 - 2, SCC_BAUD_CLOCK / 2400 - 2, SCC_BAUD_CLOCK / 3600 - 2
    .lobytes SCC_BAUD_CLOCK / 4800 - 2, SCC_BAUD_CLOCK / 7200 - 2, SCC_BAUD_CLOCK / 9600 - 2, SCC_BAUD_CLOCK / 19200 - 2

;; The high bytes, as <BaudCountsLow>.
BaudCountsHigh:
    .hibytes 0, SCC_BAUD_CLOCK / 50 - 2, SCC_BAUD_CLOCK / 75 - 2, SCC_BAUD_CLOCK / 110 - 2
    .hibytes 2 * SCC_BAUD_CLOCK / 269 - 1, SCC_BAUD_CLOCK / 150 - 2, SCC_BAUD_CLOCK / 300 - 2, SCC_BAUD_CLOCK / 600 - 2
    .hibytes SCC_BAUD_CLOCK / 1200 - 2, SCC_BAUD_CLOCK / 1800 - 2, SCC_BAUD_CLOCK / 2400 - 2, SCC_BAUD_CLOCK / 3600 - 2
    .hibytes SCC_BAUD_CLOCK / 4800 - 2, SCC_BAUD_CLOCK / 7200 - 2, SCC_BAUD_CLOCK / 9600 - 2, SCC_BAUD_CLOCK / 19200 - 2

    ; Unused.
    .byte 0, 0, 0, 0, 0, 0, 0, $10, $10
