; retrocore: style=strict
;; Sending and receiving a character ($49E6-$4B7C), through the queues or straight from and to the serial chip.

;; Sends a character, or takes it as a part of a command.
;; In: A = the character
;; In: X = the port's page
;; Out: A = the character
;; Uses: Y
;; Entry:
;;   Echoed = sends a character that is no command's
;;   Send = sends it without showing it on the screen
.proc SendCharacter
    jsr ParseCharacter
    bcc CommandDone

    ;; Shows the character, when the modes ask for it. An XON is not shown.
    Echoed:
    bit LineModes,x
    bpl Send
    cmp #KEY_XON
    beq Send
    ldy InternalCxRomState
    phy
    sta InternalCxRomOn
    jsr FarScreenOut
    ply
    bmi Send
    sta InternalCxRomOff

    ;; Sends it: into the output queue, or to the port when nothing waits there.
    Send:
    tay
    lda FlowModes,x
    bit #FLOW_BUFFERED
    php
    tya
    plp
    beq WaitToSend

    ; With buffers and interrupts off, it goes straight out when the queue is empty and the port ready.
    php
    sei
    pha
    phb
    sec
    jsr CountQueued
    sep #%00110000
    bne QueueNotEmpty
    plb
    lda FlowModes,x
    bit #FLOW_OUTPUT_STOPPED
    bne Queue
    lda LineModes,x
    bit #LINE_STOPPED
    bne Queue
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    lda SccControl,y
    bit #SCC_CAN_SEND
    beq Queue
    pla
    plp
    bra SendNow

    ;; The return after a command's character.
    CommandDone:
    rts

    ;; Others wait before it.
    QueueNotEmpty:
    plb

    ;; Puts it in the output queue, and waits for room there with the caller's interrupts.
    Queue:
    pla

    ;; Tries once.
    TryQueue:
    sec
    jsr PutCharacter
    bcc Queued
    plp
    php
    bra TryQueue

    ;; It is in the queue: counts it on the line if it prints.
    Queued:
    plp
    pha
    bit #PRINTING_BITS
    beq Sent
    inc LineColumn,x

    ;; Goes on as after sending.
    Sent:
    bra AfterSending

    ;; Waits until the port can send. While an XOFF stops the output, it looks at the port again and
    ;; again, and a character that prints counts on the line each time.
    WaitToSend:
    pha

    ;; Looks at the port.
    CheckPort:
    jsr CheckCanSend
    bcc CheckPort
    pla

    ;; Counts the character on the line if it prints.
    SendNow:
    pha
    bit #PRINTING_BITS
    beq CheckForXoff
    inc LineColumn,x

    ;; Without buffers, looks for an XOFF first.
    CheckForXoff:
    lda FlowModes,x
    bit #FLOW_BUFFERED
    bne Transmit
    lda l:NetworkFlag,x
    bmi Transmit
    lda LineModes,x
    bit #LINE_XON
    beq Transmit
    jsr ReceiveCharacter::FromPort
    bcc CheckStopped
.if ROM_VERSION = 0
    sta l:KeptCharacter,x
    lda FlowModes,x
    ora #FLOW_KEPT
    sta FlowModes,x
.else
    jsr LookAtReceived::Keep
.endif

    ;; Waits while an XOFF stops the output.
    CheckStopped:
    lda LineModes,x
    and #LINE_STOPPED
    bne CheckPort

    ;; Gives the character to the chip or the network.
    Transmit:
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    lda l:NetworkFlag,x
    rol a
    pla
    pha
    bcc ToChip
    jsl NetworkSendVector
    bra AfterSending

    ;; Gives it to the chip.
    ToChip:
    sta SccData,y

    ;; A return, with bit 7 or without: sends the line feed that the modes ask for, and starts a line.
    AfterSending:
    bit LineModes,x
    eor #Ascii::CR
    asl a
    bne Return
    bvc StartLine
    lda #Ascii::LF << 1
    ror a
    jsr Send

    ;; Starts a line, in BASIC's column too.
    StartLine:
    stz CursorColumn
    stz LineColumn,x

    ;; Returns the character.
    Return:
    pla
    rts
.endproc

;; Checks whether the port can send: the chip, and the inputs that the modes make it wait for. Keeps in
;; <FLOW_OUTPUT_STOPPED> whether one of those inputs stops it, but leaves that as it was when only the chip is busy.
;; In: X = the port's page
;; Out: carry = set when it can
;; Out: Y = the port's chip
;; Uses: A
.proc CheckCanSend
    jsr ReadStatus
    clc
    eor #SCC_CTS | SCC_DCD | SCC_CAN_SEND
    xba
    lda LineModes,x
    bit #LINE_DTR
    beq CheckDcd
    xba
    bit #SCC_CTS
    bne StoreStopped
    xba

    ;; The DCD input, when the modes ask for it.
    CheckDcd:
    lda FlowModes,x
    bit #FLOW_DCD
    beq CheckChip
    xba
    bit #SCC_DCD
    bne StoreStopped
    xba

    ;; The chip.
    CheckChip:
    xba
    bit #SCC_CAN_SEND
    bne Return
    sec

    ;; Carry clear is stopped by an input.
    StoreStopped:
    lda FlowModes,x
    and #<~FLOW_OUTPUT_STOPPED
    bcs Store
    ora #FLOW_OUTPUT_STOPPED

    ;; Keeps the modes.
    Store:
    sta FlowModes,x

    ;; Returns the carry.
    Return:
    rts
.endproc

.if ROM_VERSION = 0
;; Reads the serial chip's register 0 for a port, or has the network give the same bits.
;; In: X = the port's page
;; Out: A = the bits
;; Out: Y = the port's chip
.proc ReadStatus
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    lda l:NetworkFlag,x
    bpl FromChip
    jsl NetworkStatusVector
    rts

    ;; The chip's.
    FromChip:
    lda SccControl,y
    rts
.endproc
.endif

;; Takes a character that has come: from the input queue, the one that was kept, or the port.
;; In: X = the port's page
;; Out: carry = set when there was one, A = the character
;; Uses: Y
;; Entry:
;;   FromPort = looks at the port only
.proc ReceiveCharacter
    lda FlowModes,x
    bit #FLOW_BUFFERED
    beq Unbuffered
    clc
    jsr TakeCharacter
    bcc Return
    bvc Return

    ; The queue is a quarter full or less: lets the other end go on.
    pha
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    clc
    jsr ControlInput
    pla
    sec
    bra Return

    ;; Without buffers.
    Unbuffered:
    lda FlowModes,x
    bit #FLOW_KEPT
    beq FromPort
    and #<~FLOW_KEPT
    sta FlowModes,x
.if ROM_VERSION = 0

    ; The address has no bank, so this gets the character only when the data bank is $E1.
    lda KeptCharacter & $FFFF,x
.else
    lda l:KeptCharacter,x
.endif
    sec
    bra Return

    ;; Reads one when the port has it.
    FromPort:
    jsr ReadStatus
    and #SCC_RECEIVED
    clc
    beq Return
    jsr ReadCharacter

    ;; Returns the carry.
    Return:
    rts

    ; Unused.
    .byte $00, $80
.endproc

;; Reads the character that the port has. A line feed is left out unless the modes keep it, and with XON and XOFF on
;; those two only change <LINE_STOPPED>.
;; In: X = the port's page
;; In: Y = the port's chip
;; Out: carry = set when there is a character for the program, A = the character
;; Uses: Y
.proc ReadCharacter
    lda l:NetworkFlag,x
    bpl FromChip
    jsl NetworkReceiveVector
    bra Look

    ;; Leaves a character with an error out.
    FromChip:
.if ROM_VERSION != 0
    jsr CheckErrors
    bcc Return
.endif
    lda SccData,y
.if ROM_VERSION = 0

    ; One with an error is left out, and the error kept in <PortState>.
    pha
    lda #SCC_INTERRUPTS
    jsr ReadRegister
    and #SCC_ERRORS
    beq WithoutError
    ora PortState,x
    sta PortState,x
    lda #$30
    sta SccControl,y
    clc
    pla
    rts

    ;; There is no error.
    WithoutError:
    pla
.endif

    ;; Looks at the character without bit 7.
    Look:
    pha
    ora #%10000000
    tay
    lda LineModes,x
    bit #LINE_KEEP_LINE_FEEDS
    bne CheckFlow
    cpy #KEY_LINE_FEED
    beq LeaveOut

    ;; XON and XOFF, when they are on.
    CheckFlow:
    bit #LINE_XON
    beq Give
    cpy #KEY_XON
    bne CheckXoff
    and #<~LINE_STOPPED
    bra LeaveOut

    ;; An XOFF stops the output.
    CheckXoff:
    cpy #KEY_XOFF
    bne Give
    ora #LINE_STOPPED

    ;; The program does not get it. The byte is the opcode of bcs, which is not taken: its operand is the sec.
    LeaveOut:
    clc
    .byte BCS_OPCODE

    ;; The program gets it.
    Give:
    sec
    sta LineModes,x
    pla

    ;; Returns the carry.
    Return:
    rts
.endproc

.if ROM_VERSION != 0
;; Checks the character that the chip has for a framing or a parity error. One with an error is read and left out, and
;; the error kept in <PortState>.
;; In: X = the port's page
;; In: Y = the port's chip
;; Out: carry = set when it has no error, or when the modes keep it
;; Uses: A
.proc CheckErrors
    sec
    lda PortState,x
    and #STATE_KEEP_ERRORS
    bne Return
    lda #SCC_INTERRUPTS
    jsr ReadRegister
    and #SCC_ERRORS
    beq Return
    ora PortState,x
    sta PortState,x
    lda SccData,y
    clc

    ;; Returns the carry.
    Return:
    rts
.endproc
.endif
