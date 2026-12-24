; retrocore: style=strict
;; Sending and receiving through the 6551
;;
;; Apple's listing calls these the core subroutines.

;; Waits a number of milliseconds.
;; In: A = the milliseconds, 0 for 256
;; Out: A = 0, X = $Cn
;; Keeps: Y
;; Also: WAITMS (SSCM81)
.proc WaitMilliseconds
    ldx #WAIT_COUNT

    ;; Also: WAITMS1 (SSCM81)
    Loop:
    dex
    bne Loop
    .assert .hibyte(*) = .hibyte(Loop), "The five-cycle loop would take six across a page."
    sec
    sbc #1
    bne WaitMilliseconds
    ldx ExpansionRomSlot
    rts
.endproc

;; How many times <WaitMilliseconds>'s five-cycle loop runs in a millisecond.
WAIT_COUNT = 202

;; Looks for a received character in the 6551's status, and notes its errors for Pascal.
;; In: X = $Cn
;; Out: carry = a character is waiting, Y = $n0
;; Keeps: X
;; Also: SRIN (SSCM81)
.proc CheckReceived
    ;; <ERROR_CARRIER>, or 0 if the carrier is there.
    CarrierError = Work

    ldy SlotOffset
    lda SerialStatus,y
    pha
    and #STATUS_NO_CARRIER
    lsr a
    lsr a
    sta CarrierError

    ; The character's errors count only when there is one. The compare leaves the carry as the answer.
    pla
    and #STATUS_RECEIVED | STATUS_ERRORS
    cmp #STATUS_RECEIVED
    bcc NoCharacter
    and #STATUS_ERRORS
    bcs StoreErrors                 ; Always.

    ;; Also: SRIN1 (SSCM81)
    NoCharacter:
    lda CarrierError

    ;; Also: SRIN2 (SSCM81)
    StoreErrors:
    ora CarrierError
    beq Done
    ora #ERROR_BASE
    sta ErrorStatus,x

    ;; Also: SRIN3 (SSCM81)
    Done:
    rts
.endproc

;; <ErrorStatus>'s bit for a missing carrier: <STATUS_NO_CARRIER>, moved down to join <STATUS_ERRORS>.
ERROR_CARRIER = STATUS_NO_CARRIER >> 2

;; Looks whether the 6551 can take a character to send, and Data Carrier Detect and Data Set Ready are true.
;;
;; A printer holds output by dropping either line. Clear to send is the chip's own business: while it is false, the
;; transmitter never becomes empty.
;; Out: zero = it can send, Y = $n0
;; Keeps: X
;; Also: SROUT (SSCM81)
.proc CheckSend
    ldy SlotOffset
    lda SerialStatus,y
    and #STATUS_SEND
    cmp #STATUS_TRANSMITTER_EMPTY
    rts
.endproc

;; Receives a character, if there is one.
;; In: X = $Cn
;; Out: carry = there was a character, A = it, with bit 7 set
;; Keeps: X
;; Also: INPUT (SSCM81)
.proc ReceiveCharacter
    jsr CheckReceived
    bcc Return
    lda SerialData,y
    ora #HIGH_BIT
    cmp #LINE_FEED
    bne Received

    ; A line feed may be thrown away.
    tay
    lda Modes,x
    and #MODE_DISCARD_FEEDS
    bne NoCharacter
    tya

    ;; Also: INPUT2 (SSCM81)
    Received:
    sec
    rts

    ;; Also: NOINPUT (SSCM81)
    NoCharacter:
    clc

    ;; Also: NOINPUT1 (SSCM81)
    Return:
    rts
.endproc

;; Passes the character to be sent to the command in progress, or starts one, and holds output after a Control-S.
;; In: X = $Cn, Character = the character
;; Out: carry = it was part of a command, so not to be sent
;; Keeps: X
;; Also: CMDSEQCK (SSCM81)
.proc CheckCommand
    ; The emulations have no commands.
    ldy SlotOffset
    lda Switches1,y
    lsr a
    bcs NotCommand
    lda CommandState,x
    and #COMMAND_STATE
    beq CheckStart
    jsr Commands::Continue
    sec
    rts

    ;; Also: ESCCHECK (SSCM81)
    CheckStart:
    lda Character
    and #.lobyte(~HIGH_BIT)
    cmp CommandCharacter,x
    bne CheckXoff
    inc CommandState,x
    sec
    rts

    ;; Also: XOFFCK (SSCM81)
    CheckXoff:
    lda Modes,x
    and #MODE_XOFF
    beq NotCommand
    jsr ReceiveCharacter
    bcc NotCommand
    cmp #XOFF_CHARACTER
    beq WaitForXon

    ; Something else: in communications mode, keep it for the next read.
    pha
    lda Modes,x
    lsr a
    lsr a
    pla
    bcc Return
    sta HeldCharacter,x

    ;; Also: NOCMD (SSCM81)
    NotCommand:
    clc

    ;; Also: ANRTS (SSCM81)
    Return:
    rts

    ;; Also: XONWAIT (SSCM81)
    WaitForXon:
    ; Control-Q may come from the keyboard too.
    jsr GetCharacter
    cmp #XON_CHARACTER
    bne WaitForXon
    clc
    rts
.endproc

;; Sends a character, unless it is part of a command, with its echo, delay and line feed.
;; In: X = $Cn, Character = the character
;; Keeps: X
;; Entry:
;;   Echo = does not look for commands
;;   Send = does not show the character either
;; Also: OUTPUT (SSCM81)
.proc SendCharacter
    jsr CheckCommand
    bcs CheckCommand::Return

    ;; Also: OUTPUT1 (SSCM81)
    Echo:
    jsr ShowCharacter

    ;; Also: OUTPUT2 (SSCM81)
    Send:
    ; Only P8A emulation, with SW1-5 and SW1-6 off, asks the printer whether it has room.
    ldy SlotOffset
    lda Switches1,y
    lsr a
    bcc SendAndWait
    lsr a
    bcc SendAndWait

    ;; Also: P8AOUT1 (SSCM81)
    CheckRoom:
    ; It asks after 149 characters, but not inside an escape sequence of up to five: it goes on until an ESC, or for
    ; five characters more.
    lda Character
    pha
    lda SentCount,x
    cmp #ROOM_LOW
    bcc AskPrinter
    cmp #ROOM_CHECK + 1
    bcs Count
    cmp #ROOM_CHECK                 ; Sets the carry for the first of the five.
    pla
    pha
    eor #ESCAPE
    and #.lobyte(~HIGH_BIT)
    bne Count
    bcs SendUncounted               ; An ESC that comes first is not counted.

    ;; Also: ETX (SSCM81)
    AskPrinter:
    ; Send the query character, ETX unless a program changed it, until the printer answers with ACK.
    lda CommandState,x
    and #QUERY_CHARACTER
    ora #HIGH_BIT
    sta Character
    jsr WriteSerial

    ;; Also: ACK (SSCM81)
    WaitForAnswer:
    jsr GetCharacter
    eor #ACKNOWLEDGE
    bne AskPrinter
    sta SentCount,x                 ; 0, so the count goes on from 255.

    ;; Also: P8AOUT2 (SSCM81)
    Count:
    dec SentCount,x

    ;; Also: P8AOUT3 (SSCM81)
    SendUncounted:
    pla
    sta Character

    ; Where a carriage return has a delay, ask the printer after it instead: its bits, at most $30, are below ROOM_LOW.
    eor #RETURN
    asl a
    bne SendCounted
    lda Options,x
    and #OPTIONS_RETURN_DELAY
    beq SendCounted
    sta SentCount,x

    ;; Also: P8AOUT4 (SSCM81)
    SendCounted:
    jsr WriteSerial
    jmp AddFeed

    ;; Also: OUTPUT3 (SSCM81)
    SendAndWait:
    jsr WriteSerial

    ; Bring the character's delay to bits 1-0. The shift drops bit 7.
    asl a
    tay
    lda Options,x
    cpy #(FORM_FEED << 1) & $FF
    beq Wait
    lsr a
    lsr a
    cpy #(LINE_FEED << 1) & $FF
    beq Wait
    lsr a
    lsr a
    cpy #(RETURN << 1) & $FF
    bne Done

    ;; Also: OUTDLY1 (SSCM81)
    Wait:
    and #OPTION_MASK
    beq AddFeed
    tay
    lda Delays - 1,y
    tay

    ;; Also: OUTDLYLP (SSCM81)
    WaitLoop:
    lda #DELAY_MILLISECONDS
    jsr WaitMilliseconds
    dey
    bne WaitLoop

    ;; Also: LFGEN (SSCM81)
    AddFeed:
    ; After a carriage return, a line feed, if that is on.
    lda Character
    asl a
    cmp #(RETURN << 1) & $FF
    bne Done
    lda Modes,x
    ror a
    bcc Done
    lda #LINE_FEED
    sta Character
    jmp Send

    ;; Also: OUTPUTEND (SSCM81)
    Done:
    rts
.endproc

;; <SentCount> after 149 characters: P8A emulation may ask the printer from here.
ROOM_CHECK = 107

;; <SentCount> below which it asks at any character.
ROOM_LOW = 103

;; The unit of <Delays>, in milliseconds.
DELAY_MILLISECONDS = 32

;; The delays that 1, 2 and 3 choose, in units of 32 milliseconds: one unit, a quarter of a second and two seconds.
;; Also: DLYTBL (SSCM81)
Delays:
    .byte 1, 8, 64

;; Waits until the 6551 can send, and gives it a character.
;; In: Character = the character
;; Out: A = the character
;; Keeps: X
;; Also: ACIAOUT (SSCM81)
.proc WriteSerial
    jsr CheckSend
    bne WriteSerial

    ; An indexed store first reads, before it has added the carry into the address's high byte. Indexing from $BFFF
    ; makes that a read of RAM, not of the data register, which would lose a received character.
    tya
    ora #.lobyte(SerialData) + 1
    tay
    lda Character
    sta (SerialData & $FF00) - 1,y
    rts
.endproc

;; Puts back the character under the cursor and takes a new one, or, for the right arrow, that one.
;; In: A = the new character, X = $Cn, Character = the one under the cursor
;; Out: A, Character = the character
;; Keeps: X
;; Also: RESTORE (SSCM81)
.proc RestoreCursor
    pha
    ldy CursorColumn
    lda Character
    sta (TextBase),y
    pla
    cmp #RIGHT_ARROW
    bne Store
    lda Character

    ; One that shows as an inverse letter becomes the letter it stands for, if the option shows inverse letters.
    cmp #INVERSE_LETTERS_END
    bcs Store
    jsr GetLetterOption
    eor FromScreen,y

    ;; Also: RESTOREND (SSCM81)
    Store:
    sta Character
    rts
.endproc

;; Screen codes below this are inverse letters.
INVERSE_LETTERS_END = $20
