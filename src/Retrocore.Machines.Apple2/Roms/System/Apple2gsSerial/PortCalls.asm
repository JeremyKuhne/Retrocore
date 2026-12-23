; retrocore: style=strict
;; The extended interface's calls for the serial chip's registers, and the baud rates' counts.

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
