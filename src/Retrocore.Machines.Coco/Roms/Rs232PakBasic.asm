; retrocore: style=strict ignore=unlinked-name:LLIST -- keys, BASIC's commands and the menu's words
;; DELUXE RS-232 PROGRAM PAK: PROGRAMS SENT AND RECEIVED, AND THE MODEM II'S DIALING
;;
;; Runs at $CBF7-$CD9D. A BASIC program goes through BASIC itself: the terminal points BASIC's console hooks at its
;; own routines and resets the machine, so BASIC starts warm and either types LLIST, whose output goes to the line,
;; or takes what arrives as typing. Machine code goes directly between memory and the line. Rs232Pak.asm describes
;; the program as a whole.

.using Work

;; Points at BASIC's console hooks, <RVEC3> and <RVEC4>, and the work area's copy of them.
;; Out: B = their size, X = <RVEC3>, U = the copy
;; Keeps: A, Y
.proc PointAtHooks
    ldb #6
    ldx #RVEC3
    leau SAVED_HOOKS,y
    rts
.endproc

;; Saves BASIC's console hooks in the work area.
;; Keeps: Y
.proc SaveHooks
    bsr PointAtHooks
    Copy:
    lda ,x+
    sta ,u+
    decb
    bne Copy
    rts
.endproc

;; Puts back BASIC's console hooks from the work area.
;; Out: X = after <RVEC4>
;; Keeps: Y
.proc RestoreHooks
    bsr PointAtHooks
    Copy:
    lda ,u+
    sta ,x+
    decb
    bne Copy
    rts
.endproc

;; BASIC's console input while a program is received, after the first character: the next character received, or
;; the end of the transfer when a key is pressed (<EndBasicTransfer>).
;; Out: A = the character, returned to the routine that called BASIC's console input
.proc NextBasicInput
    leas 2,s                        ; returns past BASIC's console input
    pshs y
    ldy WorkPointer
    Wait:
    lbsr ReadKey
    bne EndBasicTransfer
    lbsr ReadReceived
    beq Wait
    puls y,pc
.endproc

;; Ends a BASIC program's transfer: puts BASIC's console hooks back, waits a moment and returns to BASIC.
.proc EndBasicTransfer
    bsr RestoreHooks
    Wait:
    leax 1,x
    bne Wait
    lbra ExitToBasic
.endproc

;; BASIC's console input when a program is to be received, the first time BASIC asks: starts the ACIA again, and
;; returns the first character received, or a key pressed. From then <NextBasicInput> takes BASIC's input.
;; Out: A = the character or the key, returned to the routine that called BASIC's console input
.proc FirstBasicInput
    leas 2,s                        ; returns past BASIC's console input
    pshs x,y
    ldy WorkPointer
    leax NextBasicInput,pcr
    stx RVEC4+1
    lbsr StartAcia
    dec CURSOR_HELD,y
    Wait:
    swi
    lbsr ReadReceived
    bne Done
    lbsr ReadKey
    beq Wait
    Done:
    puls x,y,pc
.endproc

;; Receive BASIC program: points BASIC's console input at <FirstBasicInput>, so what arrives is typed into BASIC, and
;; returns to BASIC.
.proc ReceiveBasic
    bsr SaveHooks
    lda #JMP_OPCODE
    sta RVEC4
    leax FirstBasicInput,pcr
    stx RVEC4+1
    Reset:
    lbra ResetToBasic
.endproc

;; BASIC's console output while LLIST sends a program: sends the character and shows it, and sets BASIC's printer
;; column to the character less 13, 0 after a carriage return. BASIC's own output of the character is skipped.
;; In: A = the character
;; Out: A = the character less 13
;; Keeps: B, X, Y, U
.proc SendBasicOutput
    sty ,s                          ; in place of the return into BASIC's output, which is skipped
    ldy WorkPointer
    lbsr SendCharacter
    lbsr ShowCharacter
    suba #Ascii::CR
    sta LPTPOS
    puls y,pc
.endproc

;; What <TypeLlist> types.
LlistText:
    .byte "LLIST", Ascii::CR, 0

;; BASIC's console input when a program is to be sent: starts the ACIA again, then types LLIST a character at a time,
;; pausing between them. At its carriage return BASIC's console output goes to <SendBasicOutput>; when BASIC asks for
;; input again, LLIST is done, and the transfer ends (<EndBasicTransfer>).
;; Out: A = the character typed, returned to the routine that called BASIC's console input
;; Keeps: B, X, Y
.proc TypeLlist
    leas 2,s                        ; returns past BASIC's console input
    pshs b,x,y
    ldy WorkPointer
    lbsr StartAcia
    leax LlistText,pcr
    lda PAGE,y                      ; how far it has got
    inc PAGE,y
    lda a,x
    beq EndBasicTransfer
    Wait:
    leax -1,x
    bne Wait
    cmpa #Ascii::CR
    bne Done
    ldb #JMP_OPCODE
    stb RVEC3
    leax SendBasicOutput,pcr
    stx RVEC3+1
    Done:
    puls b,x,y,pc
.endproc

;; Transmit BASIC program: points BASIC's console input at <TypeLlist>, and returns to BASIC.
.proc TransmitBasic
    lbsr SaveHooks
    lda #JMP_OPCODE
    sta RVEC4
    leax TypeLlist,pcr
    stx RVEC4+1
    clr PAGE,y
    bra ReceiveBasic::Reset
.endproc

;; Transmit machine code: sends the bytes from the starting address to the ending address the menu took, each shown at
;; the cursor, then the negative of their sum, so that the receiver's sum comes to 0. A key pressed stops it, without
;; the sum. The addresses are used as <ParseNumber> leaves them, even when it stopped early. The mode goes back to the
;; terminal.
;; Keeps: A, B, X, Y, U
.proc TransmitCode
    pshs a,b,x,u
    leau END_ADDRESS,y
    lbsr ParseNumber
    pshs x
    leau START_ADDRESS,y
    lbsr ParseNumber
    tfr x,u
    Send:
    cmpu ,s
    bhi Sum
    pulu a
    lbsr SendCharacter
    sta [CURSOR,y]
    adda <<CHECKSUM,y
    sta <<CHECKSUM,y
    ldx #$0400
    Wait:
    leax -1,x
    bne Wait
    lbsr ReadKey
    bne Done
    bra Send

    Sum:
    lda <<CHECKSUM,y
    nega
    lbsr SendCharacter
    sta [CURSOR,y]
    clr <<CHECKSUM,y
    Done:
    leas 2,s
    clr MODE,y
    puls a,b,x,u,pc
.endproc

;; Receive machine code: waits for the first byte, showing a block at the cursor, then stores each byte from the
;; starting address the menu took, showing it at the cursor, until none comes for a while. The last byte is the sum,
;; which is stored too: when the bytes do not add up to 0, or a key stopped it before the first, <Work::CHECKSUM> is
;; $FF, which the menu shows as a data error. A bad address receives nothing. The mode goes back to the terminal.
;; Keeps: A, B, Y, U
.proc ReceiveCode
    pshs a,b,u
    leau START_ADDRESS,y
    lbsr ParseNumber
    bcs Done
    lda #$FF                        ; eight bits
    sta RECEIVE_MASK,y
    First:
    swi
    lbsr ReadReceived
    bne Store
    lda #$BF                        ; a block: waiting
    sta [CURSOR,y]
    lbsr ReadKey
    bne Error
    bra First

    Next:
    dec WAITING,y
    lbsr ReadReceived
    bcs End
    Store:
    sta ,x+
    sta [CURSOR,y]
    adda <<CHECKSUM,y
    sta <<CHECKSUM,y
    bra Next

    End:
    lda <<CHECKSUM,y
    beq Done
    Error:
    lda #$FF
    sta <<CHECKSUM,y
    Done:
    clr MODE,y
    puls a,b,u,pc
.endproc

;; Dials the phone number on a Modem II, in eight bits without parity.
;;
;; It sends * until the modem echoes it, with a C between tries, then D, the number with each * as P, and X, each
;; followed by a wait. A key pressed while it waits for the echo stops it. The word length and parity come back
;; afterwards, but the duplex is set from the word length, a slip: after eight bits it is half, and after seven it is
;; $20, which the terminal takes as full but the menu neither shows nor steps with D until the terminal starts again.
;; Keeps: A, B, X, Y, U
.proc Dial
    pshs a,b,x,u
    clr DIAL_PENDING,y
    lda WORD_LENGTH,y
    ldb PARITY,y
    pshs a,b
    clr WORD_LENGTH,y
    clr PARITY,y
    sta DUPLEX,y
    lbsr StartAcia
    Attention:
    lda #'*'
    bsr SendToModem
    beq Number
    lbsr ReadKey
    bne Restore
    lda #'C'
    bsr SendToModem
    bra Attention

    Number:
    leax PHONE_NUMBER,y
    lda #'D'
    bsr SendToModem
    Digit:
    lda ,x+
    beq End
    cmpa #'*'
    bne Send
    lda #'P'
    Send:
    bsr SendToModem
    bra Digit
    End:
    lda #'X'
    bsr SendToModem

    Restore:
    puls a,b
    sta WORD_LENGTH,y
    stb PARITY,y
    lbsr StartAcia
    puls a,b,x,u,pc
.endproc

;; Sends the modem a character, dropping anything received before, and waits a while for its answer.
;; In: A = the character
;; Out: zero = set when the modem echoed it
;; Keeps: A, B, X, Y, U
.proc SendToModem
    pshs a,x
    ldx BUFFER_IN,y
    stx BUFFER_OUT,y
    dec WAITING,y
    lbsr SendCharacter
    clra
    lbsr ReadReceived
    ldx #$8000
    Wait:
    leax -1,x
    bne Wait
    cmpa ,s
    puls a,x,pc
.endproc
