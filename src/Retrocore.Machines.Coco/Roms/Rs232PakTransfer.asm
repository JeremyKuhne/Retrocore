; retrocore: style=strict
;; DELUXE RS-232 PROGRAM PAK: THE HOST'S PACKETS AND THE PAGES
;;
;; Runs at $C634-$C800. A host sends packets that start with DLE B: it can ask for one of the terminal's pages, send
;; one, or have one shown. The eight pages are 512 bytes each from $0400, and the SAM's video offset shows one at a
;; time. Rs232Pak.asm describes the program as a whole.

.using Work

;; Takes a packet from the host, after its DLE: B, a sequence digit, a type and its data, ETX and a checksum
;; (<AddToChecksum>). Control characters inside it are quoted with DLE (<SendPacketCharacter>).
;;
;; R P and a page number asks for one of the terminal's pages, which it sends (<SendPage>); P and a page number
;; sends a page of text, which replaces that page (<ReceivePagePacket>); D and a page number shows one. Each is
;; acknowledged with DLE and the sequence digit, or refused with NAK when its checksum is wrong. A packet of another
;; type is answered with a failure (<SendFailure>) and refused. Anything but B after the DLE is ignored.
;; Keeps: Y
.proc ReceivePacket
    lbsr ReadPacketByte
    cmpa #PACKET_B
    bne Ignore
    clr PACKET_CHECKSUM,y
    lbsr ReadPacketCharacter
    cmpa #'0'
    bcs Fail
    cmpa #'9'
    bhi Fail
    sta SEQUENCE,y
    lbsr ReadPacketCharacter
    cmpa #PACKET_REQUEST
    bne Page

    ; R P: the host asks for a page.
    lbsr ReadPacketCharacter
    cmpa #PACKET_PAGE
    bne Fail
    lbsr ReadPageNumber
    sta PAGE,y
    lbsr SkipToPacketEnd
    bne Refuse
    lbsr SendAcknowledge
    lda PAGE,y
    lbsr SendPage
    bra Done

    ; P: a page of text.
    Page:
    cmpa #PACKET_PAGE
    bne Display
    lbsr ReceivePagePacket
    bne Refuse
    lbsr SendAcknowledge
    bra Return

    ; D: show a page.
    Display:
    cmpa #PACKET_DISPLAY
    bne Fail
    lbsr DisplayPagePacket
    bne Refuse
    lbsr SendAcknowledge
    bra Done

    Fail:
    lbsr SkipToPacketEnd
    lbsr SendFailure
    bra Refuse

    Ignore:
    bra Done

    Refuse:
    bsr SendRefusal
    bra Return

    Done:
    clra
    Return:
    rts
.endproc

;; Refuses a packet: sends NAK.
;; Out: A = NAK
;; Keeps: B, X, Y, U
.proc SendRefusal
    lda #NEGATIVE_ACKNOWLEDGE
    lbsr SendCharacter
    rts
.endproc

;; Adds a character to a packet's checksum: rotates the checksum left a bit, its top bit coming around to the
;; bottom, then adds the character and the carry from that.
;; In: A = the character
;; Keeps: A, B, X, Y, U
.proc AddToChecksum
    pshs a
    lda PACKET_CHECKSUM,y
    adda #$80                       ; the top bit into the carry
    rola
    adda ,s
    adca #0
    sta PACKET_CHECKSUM,y
    puls a,pc
.endproc

;; Moves the sequence digit on, from '9' back to '0'.
;; Out: A = the new digit
;; Keeps: B, X, Y, U
.proc NextSequence
    lda SEQUENCE,y
    inca
    cmpa #'9'
    bls Store
    lda #'0'
    Store:
    sta SEQUENCE,y
    rts
.endproc

;; Sends a character of a packet, adding it to the checksum: a control character other than ETX goes as DLE and the
;; character plus 64.
;; In: A = the character
;; Keeps: A, B, X, Y, U
.proc SendPacketCharacter
    pshs a
    bsr AddToChecksum
    cmpa #' '
    bcc Send
    cmpa #END_OF_TEXT
    beq Send
    lda #DATA_LINK_ESCAPE
    lbsr SendCharacter
    lda ,s
    ora #QUOTE_OFFSET
    Send:
    lbsr SendCharacter
    puls a,pc
.endproc

;; Sends a packet's DLE B.
;; Keeps: A, B, X, Y, U
.proc SendPacketStart
    pshs a
    lda #DATA_LINK_ESCAPE
    lbsr SendCharacter
    lda #PACKET_B
    lbsr SendCharacter
    puls a,pc
.endproc

;; Tells the host its packet has failed: DLE B, the sequence digit and the next, which becomes the sequence, then
;; F, the page number, ETX and the checksum of those three.
;; Keeps: A, B, X, Y, U
.proc SendFailure
    pshs a
    clr PACKET_CHECKSUM,y
    bsr SendPacketStart
    lda SEQUENCE,y
    lbsr SendCharacter
    bsr NextSequence
    lbsr SendCharacter
    lda #PACKET_FAILURE
    bsr SendPacketCharacter
    lda PAGE,y
    bsr SendPacketCharacter
    lda #END_OF_TEXT
    bsr SendPacketCharacter
    lda PACKET_CHECKSUM,y
    lbsr SendCharacter
    puls a,pc
.endproc

;; Acknowledges a packet: sends DLE and the sequence digit.
;; Out: A = the sequence digit
;; Keeps: B, X, Y, U
.proc SendAcknowledge
    lda #DATA_LINK_ESCAPE
    lbsr SendCharacter
    lda SEQUENCE,y
    lbsr SendCharacter
    rts
.endproc

;; Reads a character of a packet, waiting for it, adds it to the checksum and makes it upper case unless
;; <Work::LOWERCASE> allows lower case.
;; Out: A = the character, zero = set for ETX
;; Keeps: B, X, Y, U
.proc ReadPacketCharacter
    lbsr ReadPacketByte
    lbsr AddToChecksum
    lbsr Uppercase
    cmpa #END_OF_TEXT
    rts
.endproc

;; Finds the last character on the page that is not a blank.
;; Out: X = where it is, or the page's start, A = the character there
;; Keeps: B, Y, U
.proc FindLastCharacter
    ldx SCREEN_END,y
    Back:
    lda ,-x
    cmpa #SCREEN_BLANK
    bne Done
    cmpx SCREEN_START,y
    bhi Back
    Done:
    rts
.endproc

;; Sends a page to the host as an H packet: DLE B, the next sequence digit, H, the page's text up to its last
;; character that is not a blank, ETX and the checksum. The page written to and the cursor are kept.
;; In: A = the page, 0 to 7
;; Keeps: A, X, Y, U
.proc SendPage
    pshs a,x
    ldb SCREEN_START,y
    ldx CURSOR,y
    pshs b,x
    bsr SelectPage
    bsr FindLastCharacter
    stx SCREEN_END,y                ; where to stop
    ldx SCREEN_START,y
    lbsr SendPacketStart
    clr PACKET_CHECKSUM,y
    lbsr NextSequence
    lbsr SendPacketCharacter
    lda #PACKET_HOST_PAGE
    lbsr SendPacketCharacter
    Send:
    cmpx SCREEN_END,y
    bhi End
    lda ,x+
    lbsr ScreenToAscii
    lbsr SendPacketCharacter
    bra Send

    End:
    puls a,x                        ; the page that was written to, and the cursor
    bsr SelectPage::AtAddress
    stx CURSOR,y
    lda #END_OF_TEXT
    lbsr SendPacketCharacter
    lda PACKET_CHECKSUM,y
    lbsr SendCharacter
    puls a,x,pc
.endproc

;; Makes a page the one written to, with the cursor at its start: page n is at $0400 plus 512 times n.
;; In: A = the page, 0 to 7 (higher pages repeat them)
;; Entry:
;;   AtAddress = makes the page at an address the one written to (In: A = its high byte)
;; Out: A = the page's high byte, B = 0
;; Keeps: X, Y, U
.proc SelectPage
    anda #7
    asla
    adda #PAGE_FIRST
    AtAddress:
    clrb
    std SCREEN_START,y
    std CURSOR,y
    pshs a,b
    addd #PAGE_SIZE
    std SCREEN_END,y
    puls a,b,pc
.endproc

;; Shows a page: sets the SAM's video offset, its bits F0 to F5, to the page's address.
;; In: A = the page's high byte
;; Keeps: A, B, X, Y, U
.proc ShowPage
    pshs a,b,x
    ora #$80                        ; a marker, which ends the loop when it has shifted out
    lsra                            ; the offset counts 512 bytes
    ldx #SAMREG+6                   ; F0's pair of addresses: clear, then set
    Bit:
    clrb
    lsra
    beq Done
    adcb #0
    sta b,x
    leax 2,x
    bra Bit
    Done:
    puls a,b,x,pc
.endproc

;; Shows a page the host names, which becomes the page written to: D, a page number, ETX and the checksum.
;; Out: zero = set when the checksum is right
.proc DisplayPagePacket
    lbsr ReadPageNumber
    sta PAGE,y
    bsr SelectPage
    bsr ShowPage
    lbsr SkipToPacketEnd
    rts
.endproc

;; Takes a page of text from the host: P, a page number, the text, ETX and the checksum. The page is cleared, and the
;; text is written on it with its escape codes, without being shown; it stays the page written to.
;; Out: zero = set when the checksum is right
.proc ReceivePagePacket
    lbsr ReadPageNumber
    bsr SelectPage
    lbsr ClearPage
    Next:
    lbsr ReadPacketCharacter
    beq End
    cmpa #Ascii::ESC
    bne Show
    lbsr Escape
    bra Next
    Show:
    lbsr ShowCharacter
    bra Next
    End:
    bsr SkipToPacketEnd::Check
    rts
.endproc

;; Makes a page the one written to and shows it, when its number is 0 to 7; a higher number changes nothing.
;; In: A = the page
;; Keeps: A, X, Y, U
.proc SelectAndShowPage
    pshs a
    cmpa #7
    bhi Done
    lbsr SelectPage
    lbsr ShowPage
    clra
    Done:
    puls a,pc
.endproc

;; Reads a packet's page number.
;; Out: A = the page, 0 to 7
;; Keeps: B, X, Y, U
.proc ReadPageNumber
    lbsr ReadPacketCharacter
    anda #7
    rts
.endproc

;; Skips the rest of a packet to its ETX, then checks its checksum.
;; Entry:
;;   Check = checks the checksum, the ETX read
;; Out: zero = set when the checksum is right
;; Keeps: B, X, Y, U
.proc SkipToPacketEnd
    lbsr ReadPacketCharacter
    bne SkipToPacketEnd
    Check:
    bsr ReadPacketByte
    eora PACKET_CHECKSUM,y
    anda RECEIVE_MASK,y
    rts
.endproc

;; Reads a byte of a packet, waiting for it, and takes a DLE's quoted control character. The byte after a DLE is
;; waited for a while only: when none comes, A is the DLE less 64 and the carry is set.
;; Out: A = the byte
;; Keeps: B, X, Y, U
.proc ReadPacketByte
    dec WAITING,y
    lbsr ReadReceived
    bcs ReadPacketByte
    cmpa #DATA_LINK_ESCAPE
    bne Done
    dec WAITING,y
    lbsr ReadReceived
    suba #QUOTE_OFFSET
    Done:
    rts
.endproc
