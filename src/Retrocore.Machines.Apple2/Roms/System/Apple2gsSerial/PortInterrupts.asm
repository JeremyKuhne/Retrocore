; retrocore: style=strict
;; The ports' interrupts, which fill and empty the queues ($50C6-$52F5), and the network's way to the output queue.

;; The ports' interrupt handler. <EnableInterrupts> points <SerialVector> at it.
;;
;; It looks at both ports again after each thing it does, until neither has an interrupt left, and then calls the
;; completion routines for the kinds of interrupt that programs asked for.
;; In: P = native mode with 8-bit registers
;; In: DBR = $E1
;; Out: carry = clear when it dealt with the interrupt, set when the port has no buffers and the program should
;; Uses: A, X, Y
.proc PortInterrupt
    lda StateRegister
    pha
    and #<~STATE_PROGRAM_BANKS
    sta StateRegister
    stz a:SeenInterrupts + PRINTER_PORT
    stz a:SeenInterrupts + MODEM_PORT
    phb
    pea 0
    plb
    plb

    ;; Finds the port that interrupts. Register 3 has channel A's bits above channel B's.
    FindPort:
    ldx #PRINTER_PORT
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    lda #SCC_INTERRUPT_PENDING
    jsr ReadRegister
    and SerialInterrupts
    cmp #SCC_CHANNEL_A_PENDING
    bcs ChannelA
    inx
    dey
    cmp #0
    bne HavePort

    ; None is left.
    lda SeenInterrupts + PRINTER_PORT
    beq CheckModem
    jsl CompletionJumps

    ;; The modem port's completion routine.
    CheckModem:
    lda SeenInterrupts + MODEM_PORT
    beq Handled
    jsl CompletionJumps + 4

    ;; The carry says that it is dealt with.
    Handled:
    clc

    ;; Puts the program's banks back.
    Return:
    plb
    pla
    sta StateRegister
    rtl

    ;; Channel A's bits go where channel B's are.
    ChannelA:
    lsr a
    lsr a
    lsr a

    ;; X and Y are the port's. Without buffers its interrupts are the program's.
    HavePort:
    xba
    lda FlowModes,x
    bit #FLOW_BUFFERED
    sec
    beq Return

    ; Keeps the changes that the program wants to hear of.
    lda SccControl,y
    pha
    eor LastStatus,x
    and WantedInterrupts,x
    ora SeenInterrupts,x
    sta SeenInterrupts,x
    pla
    and #<~(SCC_CAN_SEND | SCC_RECEIVED)
    sta LastStatus,x

    ; A change: of the handshake inputs, a break, or the first interrupt, which is not wanted again.
    xba
    lsr a
    bcc CheckSent
    lda #SCC_CHANGES
    jsr ReadRegister
    and #<~SCC_CHANGE_BAUD
    phx
    ldx #SCC_CHANGES
    jsr WriteRegister
    plx
    jsr CheckCanSend
    lda #SCC_END_CHANGE
    sta SccControl,y

    ;; Sends, if the chip can take a character and no XOFF stops the output.
    TryToSend:
    lda LineModes,x
    bit #LINE_STOPPED
    bne FindPort
    lda SccControl,y
    bit #SCC_CAN_SEND
    beq Next
    bra EndSend

    ;; A character was sent, or else some have come.
    CheckSent:
    lsr a
    bcc Receive

    ;; Ends the interrupt of the character that was sent, and sends the next one.
    EndSend:
    lda #SCC_END_SEND
    sta SccControl,y
    lda FlowModes,x
    bit #FLOW_OUTPUT_STOPPED
    bne Next
    lda LineModes,x
    bit #LINE_STOPPED
    bne Next
    sec
    jsr TakeCharacter
    bcs Transmit

    ; The queue is empty: more from the program, when it prints in the background.
    lda FlowModes,x
    bit #FLOW_BACKGROUND
    beq Next
    jsr Recharge
    bne TryToSend

    ;; Looks for another interrupt.
    Next:
    jmp FindPort

    ;; Sends the character.
    Transmit:
    sta SccData,y
    bra Next

    ;; Takes all the characters that have come. Those for which the queue has no room are lost.
    Receive:
    phy
    jsr ReadCharacter
    ply
    bcc CheckMore
    clc
    jsr PutCharacter
    bcs CheckMore
    phx
    cpx #MODEM_PORT
    bcc StoreTick
    inx

    ;; Keeps when it came.
    StoreTick:
    lda TickCount
    sta LastTick,x
    lda TickCount + 1
    sta LastTick + 1,x
    plx
    bvc CheckMore
    sec
    jsr ControlInput

    ;; Goes on while there are more.
    CheckMore:
    lda SccControl,y
    lsr a
    bcs Receive
    jmp TryToSend
.endproc

;; Turns a port's interrupts on, unless the network has it.
;; In: X = the port's page
;; Uses: A, X, Y
.proc EnableInterrupts
    lda l:NetworkFlag,x
    bpl NotNetwork
    rts

    ;; The chip's port.
    NotNetwork:
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    phx
    lda #SCC_NO_VECTOR
    ldx #SCC_MASTER
    jsr WriteRegister
    plx
    lda SerialInterrupts
    cpx #MODEM_PORT
    bcc PrinterPort
    ora #SCC_CHANNEL_B_PENDING
    bra StorePorts

    ;; Channel A's three bits.
    PrinterPort:
    ora #SCC_CHANNEL_B_PENDING << 3

    ;; With one of a port's bits here, the machine's interrupt handler calls <PortInterrupt> for it.
    StorePorts:
    sta SerialInterrupts

    ; The handshake inputs that the modes use, and the first interrupt.
    lda FlowModes,x
    bit #FLOW_DCD
    php
    lda LineModes,x
    and #LINE_DTR
    beq CheckDcd
    lda #SCC_CTS

    ;; The DCD input.
    CheckDcd:
    plp
    beq StoreChanges
    ora #SCC_DCD

    ;; Has their changes interrupt.
    StoreChanges:
    ora #SCC_CHANGE_BAUD
    ldx #SCC_CHANGES
    jsr WriteRegister
    lda #SCC_ALL_INTERRUPTS
    ldx #SCC_INTERRUPTS
    jsr WriteRegister
    php
    sei
    lda #.bankbyte(FIRMWARE_BANK)
    sta SerialVector + 3
    lda #>PortInterrupt
    sta SerialVector + 2
    lda #<PortInterrupt
    sta SerialVector + 1
    plp
    cli
    lda #SCC_MASTER_ON
    ldx #SCC_MASTER
    jmp WriteRegister
.endproc

;; Stops the other end's sending, or lets it go on, with the handshake output and with XOFF or XON, whichever the
;; modes ask for.
;; In: X = the port's page
;; In: Y = the port's chip
;; In: carry = set to stop it
;; Uses: A
.proc ControlInput
    lda #0
    bcc Compare
    lda #FLOW_INPUT_STOPPED

    ;; Nothing to do when it is so already.
    Compare:
    eor FlowModes,x
    and #FLOW_INPUT_STOPPED
    beq Return
    eor FlowModes,x
    sta FlowModes,x
    phx
    lda LineModes,x
    pha
    bit #LINE_DTR
    beq CheckXon
    tyx
    lda TransmitControl,x
    eor #SCC_DTR
    sta TransmitControl,x
    ldx #SCC_TRANSMIT
    jsr WriteRegister

    ;; XON and XOFF go ahead of the queue.
    CheckXon:
    pla
    bit #LINE_XON
    beq TakeX
    php
    sei

    ;; Waits for the chip.
    Wait:
    lda SccControl,y
    bit #SCC_CAN_SEND
    beq Wait
    lda #SCC_END_SEND
    sta SccControl,y
.if ROM_VERSION = 3
    lda #KEY_XOFF & ASCII_BITS
    bcs Send
    lda #KEY_XON & ASCII_BITS
.else
    lda #KEY_XOFF
    bcs Send
    lda #KEY_XON
.endif

    ;; Sends it.
    Send:
    sta SccData,y
    plp

    ;; The port's page.
    TakeX:
    plx

    ;; Returns.
    Return:
    rts
.endproc

;; Goes to a port's recharge routine, whose address it takes from the end: <SendQueueCall> says what is wrong with it.
;; In: X = the port's page
;; Out: X, Y = how many characters the routine put in the buffer, 0 for no more
.proc CallRecharge
    ldy #2
    cpx #MODEM_PORT
    tyx
    bcc HaveAddress
    ldx #ModemRecharge - PrinterRecharge + 2

    ;; An rtl goes to the address after the one on the stack.
    HaveAddress:
    clc

    ;; Subtracts 1 from three bytes, the last first.
    Subtract:
    lda PrinterRecharge,x
    sbc #0
    pha
    dex
    dey
    bpl Subtract
    plx
    ply
    pla
    phx
    phy
    pha
    rtl
.endproc

;; Has the program put more characters in the output buffer, for printing in the background.
;; In: X = the port's page
;; Out: zero = set when there are no more, and the printing has ended
;; Keeps: X, Y
;; Uses: A
.proc Recharge
    phy
    phx
    sec
    jsr EmptyQueue
    plx
    phx
    phy
.if ROM_VERSION != 0
    lda l:ExpansionRomSlot
    pha
.endif
    jsl FIRMWARE_BANK + CallRecharge
.if ROM_VERSION != 0
    pla
    sta l:ExpansionRomSlot
.endif

    ; The queue is as long as the routine says. Its place was in Y.
    txa
    plx
    sta QueueIn,x
    tya
    sta QueueIn + 1,x
    ora QueueIn,x
    xba
    plx
    ply
    xba
    bne Return
    php
    lda FlowModes,x
    and #<~FLOW_BACKGROUND
    sta FlowModes,x
    plp

    ;; Returns the zero flag.
    Return:
    rts
.endproc

;; Takes a character from the output queue of the port that the network has, which its firmware prints.
;; Out: carry = set when there is one, A = the character
;; Uses: X
.proc TakeQueued
    ldx #PRINTER_PORT
    lda NetworkFlag,x
    bmi HavePort
    inx

    ;; Takes one, or has the program give more.
    HavePort:
    sec
    jsr TakeCharacter
    bcs Return
    jsr Recharge
    bne TakeQueued
    clc

    ;; Returns the carry.
    Return:
    rtl
.endproc

;; Turns a port's interrupts off, and drops a character that is in the chip.
;; In: X = the port's page
;; Out: Y = the port's chip
;; Uses: A
.proc StopInterrupts
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    phx
    jsr DisableInterrupts
    plx
    lda SccData,y
    lda #SCC_END_UNDERRUN
    sta SccControl,y
    lda #SCC_END_SEND
    sta SccControl,y
    rts
.endproc
