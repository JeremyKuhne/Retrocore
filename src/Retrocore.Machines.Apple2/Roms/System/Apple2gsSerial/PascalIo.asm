; retrocore: style=strict
;; Pascal's four entries ($4965-$49E5).

;; Does what one of the port's Pascal entries asks for.
;; In: A = the character to write, or the status asked for: 0 to send and 1 to receive
;; In: X = the port's page
;; In: Y = the slot times 16, plus 1 for status, 2 to write, 3 to read and 4 to start the port
;; Out: A = the character read
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for another status
;; Out: Y = the slot times 16
;; Out: carry = set when a status is yes
.proc PascalPort
    jsr NotePascalCall
    stx ExpansionRomSlot
    xba
    tya
    pha
    and #%11110000
    tay
    pla
    and #%00000111
    phy
    xba
    pha
    xba
    dec a
    bne NotStatus
    pla
    pha
    lsr a
    bne BadRequest
    lda FlowModes,x
    bit #FLOW_BUFFERED
    beq ChipStatus

    ; With buffers: room in the output queue, or a character in the input queue.
    phb
    bcs InputStatus
    sec
    jsr CountFree
    bra HaveCount

    ;; How many characters have come.
    InputStatus:
    clc
    jsr CountQueued

    ;; Any at all is yes.
    HaveCount:
    sep #%00110000
    sec
    bne HaveStatus
    clc

    ;; Takes the program's data bank back.
    HaveStatus:
    plb
    bra Return

    ;; Without buffers: not while an XOFF stops the output, else whether the chip and the handshake inputs are ready.
    ChipStatus:
    bcs ReceiveStatus
.if ROM_VERSION = 0
    lda l:LineModes,x
.else
    lda LineModes,x
.endif
    bit #LINE_STOPPED
    bne Return
    jsr CheckCanSend
    bra Return

    ;; A character that was kept, or one in the chip. With XON and XOFF on, that one is read and kept, as it may be one
    ;; of them. ROM 00 looks only at the chip.
    ReceiveStatus:
.if ROM_VERSION != 0
    bit #FLOW_KEPT
    bne Return
.endif
    jsr ReadStatus
    lsr a
.if ROM_VERSION != 0
    bcc Return
    jsr LookAtReceived
.endif
    bra Return

    ;; Writes the character.
    NotStatus:
    dec a
    bne NotWrite
    pla
    pha
    jsr SendCharacter
    bra Return

    ;; Waits for a character.
    NotWrite:
    dec a
    bne Start
    pla

    ;; Looks until there is one.
    Read:
    jsr ReceiveCharacter
    bcc Read
    pha

    ;; Returns with no error, and the carry as it is.
    Return:
    pla
    ply
    ldx #0
    rtl

    ;; Starts the port. Pascal sends its own line feeds.
    Start:
    jsr StartPort
    lda LineModes,x
    and #<~LINE_FEED
    sta LineModes,x
    bra Return

    ;; No such status.
    BadRequest:
    ldx #PASCAL_BAD_REQUEST
    pla
    ply
    clc
    rtl
.endproc
