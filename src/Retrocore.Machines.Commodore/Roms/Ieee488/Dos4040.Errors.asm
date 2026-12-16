; retrocore: style=strict
; COMMODORE 4040 DOS: THE ERROR CHANNEL ($D7EB-$DA1B; $D7E2-$DA12 IN REVISION 2)
;
; The error messages, and how a failure sets one and ends the command. Reading the error channel (secondary address 15,
; read) gives "nn,TEXT,tt,ss": the error's number, its text, and the track and sector it happened on. The DOS builds
; that line in <ErrorBuffer> each time a command ends, 00, OK,00,00 when it worked, and the error LED stays lit from a
; failure (<Recover>) until the next command starts (<SetOk>), the error channel's message has been read, or UI or U9
; reinitializes the DOS.

;; Emits one text piece of an error message: a string's characters, or a word token's number, with bit 7 set on the
;; message's first and last byte (which mark where the text starts and ends).
;; Parameters:
;;   item = a string or a token (an `Errors::WORD_` constant)
;;   isFirst = nonzero when the piece starts the text
;;   isLast = nonzero when the piece ends the text
.macro MessagePiece item, isFirst, isLast
    .if .match(.left(1, {item}), {""})
        .repeat .strlen(item), I
            .if (I = 0 && isFirst) || (I = .strlen(item) - 1 && isLast)
                .byte .strat(item, I) | $80
            .else
                .byte .strat(item, I)
            .endif
        .endrepeat
    .else
        .if isFirst || isLast
            .byte item | $80
        .else
            .byte item
        .endif
    .endif
.endmacro

;; Emits an error message's entry for <Errors::Messages>: its BCD number, then its text of up to three pieces, each a
;; string or a word token, with bit 7 set on the text's first and last byte. A message with more numbers has the others
;; in a `.byte` line above this one.
;; Parameters:
;;   number = the error's number, in BCD as the DOS keeps it
;;   first = the text's first piece
;;   second = its second piece, if any
;;   third = its third piece, if any
.macro Message number, first, second, third
    .byte number
    MessagePiece first, 1, .blank({second})
    .if .not .blank({second})
        MessagePiece second, 0, .blank({third})
    .endif
    .if .not .blank({third})
        MessagePiece third, 0, 1
    .endif
.endmacro

; The error channel: the messages, how a failure sets one, and how it ends the command.
.scope Errors continued

; The words the messages share, as tokens: a byte below <TOKEN_LIMIT> in a message's text stands for a space and the
; word, which <CopyMessage> finds as the entry with that number after <Words>.

;; The token for the word ERROR.
WORD_ERROR = $09

;; The token for the word WRITE.
WORD_WRITE = $0A

;; The token for the word `FILE`.
WORD_FILE = $03

;; The token for the word OPEN.
WORD_OPEN = $04

;; The token for the word `MISMATCH`.
WORD_MISMATCH = $05

;; The token for the word NOT.
WORD_NOT = $06

;; The token for the word FOUND.
WORD_FOUND = $07

;; The token for the word DISK.
WORD_DISK = $08

;; The token for the word RECORD.
WORD_RECORD = $0B

;; A message text's byte below this, once bit 7 is off, is a word token, not a character.
TOKEN_LIMIT = $10

;; The error messages, as "nn, text,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (the `WORD_` constants) for words that messages share. The
;; entries for the words themselves come last, from <Words>. <CopyMessage> searches the table from its start for a
;; number.
;;
;; A message may have several numbers (20 to 24 and 27 are all READ ERROR); the numbers before a text are those of its
;; entry. The search compares the number with every byte, text included, so the table relies on no text byte before a
;; message's entry having that message's number: the letters P, Q and R are the numbers 50 to 52, and no text before
;; their entries has them. Message 73 is the version the DOS reports at start-up, CBM DOS V2.
;; Also: ERRTAB (D4040)
Messages:
    Message $00, " OK"
    .byte $20, $21, $22, $23, $24
    Message $27, "READ", WORD_ERROR
    Message $52, WORD_FILE, " TOO LARGE"
    Message $50, WORD_RECORD, WORD_NOT, " PRESENT"
    Message $51, "OVERFLOW IN", WORD_RECORD
    .byte $25
    Message $28, WORD_WRITE, WORD_ERROR
    Message $26, WORD_WRITE, " PROTECT ON"
    Message $29, WORD_DISK, " ID", WORD_MISMATCH
    .byte $30, $31, $32, $33
    Message $34, "SYNTAX", WORD_ERROR
    Message $60, WORD_WRITE, WORD_FILE, WORD_OPEN
    Message $63, WORD_FILE, " EXISTS"
    Message $64, WORD_FILE, " TYPE", WORD_MISMATCH
    Message $65, "NO BLOCK"
    .byte $66
    Message $67, "ILLEGAL TRACK OR SECTOR"
    Message $61, WORD_FILE, WORD_NOT, WORD_OPEN
    Message $62, WORD_FILE, WORD_NOT, WORD_FOUND
    Message $01, WORD_FILE, "S SCRATCHED"
    Message $70, "NO CHANNEL"
    Message $71, "DIR", WORD_ERROR
    Message $72, WORD_DISK, " FULL"
    Message ERROR_DOS_VERSION, "CBM DOS V2"

;; The words that tokens stand for, at the end of <Messages>: <CopyMessage> searches from here for a token, at the
;; offset <WORDS_OFFSET>.
Words:
    Message WORD_ERROR, "ERROR"
    Message WORD_WRITE, "WRITE"
    Message WORD_FILE, "FILE"
    Message WORD_OPEN, "OPEN"
    Message WORD_MISMATCH, "MISMATCH"
    Message WORD_NOT, "NOT"
    Message WORD_FOUND, "FOUND"
    Message WORD_DISK, "DISK"
    Message WORD_RECORD, "RECORD"

;; The end of <Messages>, at the offset <MESSAGES_LENGTH>, where <CopyMessage>'s search stops. It shares its address
;; with <CopyMessage>.
MessagesEnd:

    .assert WORDS_OFFSET = Words - Messages, "WORDS_OFFSET is the offset of the words in Messages."
    .assert MESSAGES_LENGTH = MessagesEnd - Messages, "MESSAGES_LENGTH is the size of Messages."

;; Finds an error's entry in <Messages> and copies its text to the message being built, with each token expanded to a
;; space and its word: it calls itself, from <Words>, for each. It copies nothing when no entry has the number.
;;
;; The search compares the number with each byte from X on, not only with the entries' numbers (see <Messages>).
;; In: A = a BCD error number, or a word token, X = the offset in <Messages> to search from: 0 for a message,
;;   <WORDS_OFFSET> for a token, Y = the offset into the message, at (<CommandPointer>+2)
;; Out: Y = advanced past the text, X = the offset of the text's last byte, or <MESSAGES_LENGTH> if not found
;; Uses: A, Temporary+3 (the offset, while a token's word is copied)
;; Also: MOVERR (D4040)
.proc CopyMessage
    cmp Messages,x
    beq Found
    inx
    cpx #MESSAGES_LENGTH
    bcc CopyMessage
    rts

    ;; Found: past the entry's other numbers, to its text's first byte, which has bit 7 set.
    ;; Also: MER5 (D4040)
    Found:
    inx
    lda Messages,x
    bpl Found
    and #$7F

    ;; Each byte of the text but the last, bit 7 off: a token is expanded, a character put as it is.
    ;; Also: MER6 (D4040)
    PutByte:
    cmp #TOKEN_LIMIT
    bcc Token
    sta (CommandPointer + 2),y
    iny

    ;; The next byte; the last, with bit 7 set, is kept on the stack while it is put, as the sign to stop.
    ;; Also: MER65 (D4040)
    NextByte:
    inx
    lda Messages,x
    bpl PutByte
    pha
    and #$7F
    cmp #TOKEN_LIMIT
    bcc ExpandToken
    sta (CommandPointer + 2),y
    iny
    pla
    rts

    ;; A token that is not the last byte: kept on the stack with bit 7 clear, as the sign to go on after its word.
    ;; Also: MER70 (D4040)
    Token:
    pha

    ;; A space, then the token's word, copied by a call to this routine from <Words>, with X kept in <Temporary>+3.
    ;; Then the byte kept on the stack says whether the text goes on.
    ;; Also: MER7 (D4040)
    ExpandToken:
    pha
    lda #' '
    sta (CommandPointer + 2),y
    iny
    pla
    stx Temporary + 3
    ldx #WORDS_OFFSET
    jsr CopyMessage
    ldx Temporary + 3
    pla
    bpl NextByte
    rts
.endproc

;; Sets the message for a job that failed, then ends the command like <Abort>, so it never returns.
;;
;; The job's track and sector, from its header in <JobHeaders>, go in the message. Its error code, the low nybble of A,
;; becomes the DOS's number: codes 2 to 11 are 20 to 29, and code 0 (the controller's $10, a decoding error) is 24.
;; While the VALIDATE command runs, it instead sets <CommandNumber> to $FF, sets the message, initializes the drive
;; again (<Bam::InitializeDrive>) and goes straight to <Recover>.
;; In: A = the job's error code, X = the job's number
;; Errors: 20 to 29, by the code
;; Also: ERROR (D4040)
.proc JobError
    ; The job's track and sector, from its header's bytes 2 and 3 (the headers are 8 bytes apart), for the message.
    pha
    stx JobNumber
    txa
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + 2,x
    sta Track
    lda JobHeaders + 3,x
    sta Sector

    ; The code: 0 (from $10) is made 24, as code 6 would be.
    pla
    and #$0F
    bne Convert
    lda #6

    ;; The code plus $20, less 2: 20 to 29 in BCD.
    ;; Also: ERR1 (D4040)
    Convert:
    ora #$20
    tax
    dex
    dex
    txa

    ; Validating? Then the message is set without ending the command.
    pha
    lda CommandNumber
    cmp #Commands::VALIDATE
    bne NotValidating
    lda #$FF
    sta CommandNumber
    pla
    jsr SetMessage
    jsr Bam::InitializeDrive
    jmp Recover

    ;; Not validating: the number back, and on into <Abort>.
    ;; Also: ERR2 (D4040)
    NotValidating:
    pla
    ; Falls into Abort.
    .assert * = Abort, "JobError falls into Abort."
.endproc

;; Sets the message for an error, with the current track and sector, and ends the command with <Recover>: it never
;; returns.
;; In: A = the error's number, in BCD
;; Errors: the number in A
;; Also: CMDER2 (D4040)
.proc Abort
    jsr SetMessage
    ; Falls into Recover.
    .assert * = Recover, "Abort falls into Recover."
.endproc

;; Ends a failed command and goes idle: it never returns. It clears the command buffer and the command's held
;; error (<PendingError>), lights the error LED, frees the internal channels, and resets the command buffer's pointer
;; and the stack. Then, unless the command came on the command channel, it lets go of the bus handshake the drive
;; was holding as a talker or a listener, and frees that channel unless its file is relative or direct.
;;
;; The channel freed is the one <Files::FindReadChannel> or <Files::FindWriteChannel> finds; when it finds none,
;; <Channel> is left as it was, and the channel in it is freed instead.
;; Also: CMDER3 (D4040)
.proc Recover
    ; The command and its held error are dropped; the error LED is lit, until the next command, the message's read or
    ; UI or U9.
    jsr Commands::ClearBuffer
    lda #0
    sta PendingError
    lda Riot2PortB
    ora #LED_ERROR
    sta Riot2PortB
    jsr Files::FreeInternalChannels
    lda #0
    sta CommandPointer

    ; The stack is emptied, and the secondary address of the last command found: on the command channel there is
    ; nothing more to undo.
    ldx #$FF
    txs
    lda SecondaryCommand
    and #$1F
    sta SecondaryAddress
    cmp #COMMAND_SECONDARY
    beq ToIdle

    ; A data channel, with interrupts off: is the drive listening or talking on it?
    sei
    lda Listening
    bne WhileListening
    lda Talking
    beq ToIdle

    ;; Talking: the read channel, and DAV let go, so the computer does not take another byte.
    ;; Also: TLKERR (D4040)
    WhileTalking:
    jsr Files::FindReadChannel
    lda Riot2PortA
    ora #IEEE_DAV_OUT
    sta Riot2PortA
    bne FreeChannel

    ;; Listening: the write channel, NRFD let go and the ATN acknowledge cleared, so the bus is not left waiting on the
    ;; drive and the hardware answers the next ATN.
    ;; Also: LSNERR (D4040)
    WhileListening:
    jsr Files::FindWriteChannel
    lda #IEEE_NRFD_OUT
    ora Riot2PortA
    and #$FF - IEEE_ATN_ACKNOWLEDGE
    sta Riot2PortA

    ;; Frees the channel in <Channel> unless its file is a relative or direct one, whose type <Files::ChannelType>
    ;; gives as <TYPE_RELATIVE> or above.
    ;; Also: TLERR (D4040)
    FreeChannel:
    jsr Files::ChannelType
    bcs ToIdle
    jsr Files::FreeChannel

    ;; On to the idle loop, which never returns.
    ;; Also: ERR10 (D4040)
    ToIdle:
    jmp Idle::Loop
.endproc

;; Makes a number below 100 BCD by counting up in decimal mode, then puts its digits like <PutBcd>.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2, decimal = clear
;; Also: HEXDEC (D4040)
.proc PutDecimal
    tax
    lda #0
    sed

    ;; One count up, for each unit of the number.
    ;; Also: HEX0 (D4040)
    Count:
    cpx #0
    beq Converted
    clc
    adc #1
    dex
    jmp Count

    ;; The count is done: binary mode again.
    ;; Also: HEX5 (D4040)
    Converted:
    cld
    ; Falls into PutBcd.
    .assert * = PutBcd, "PutDecimal falls into PutBcd."
.endproc

;; Puts a BCD number's two digits, as characters, at the message's end.
;; In: A = the BCD number, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
;; Also: BCDDEC (D4040)
.proc PutBcd
    tax
    lsr a
    lsr a
    lsr a
    lsr a
    jsr PutDigit
    txa
    ; Falls into PutDigit.
    .assert * = PutDigit, "PutBcd falls into PutDigit."
.endproc

;; Puts a digit's character at the message's end.
;; In: A = the digit, in the low nybble, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the character, Y = advanced by 1
;; Keeps: X
;; Also: BCD2 (D4040)
.proc PutDigit
    and #$0F
    ora #'0'
    sta (CommandPointer + 2),y
    iny
    rts
.endproc

;; Turns the error LED off (<TurnOffErrorLed>) and sets the message 00, OK,00,00, as <SetMessage> does.
;; Also: OKERR (D4040)
.proc SetOk
    jsr TurnOffErrorLed
    lda #0
    ; Falls into SetMessageWithoutBlock.
    .assert * = SetMessageWithoutBlock, "SetOk falls into SetMessageWithoutBlock."
.endproc

;; Sets the message for an error with no block: its track and sector are 0.
;; In: A = the error's number, in BCD
;; Also: ERRTS0 (D4040)
.proc SetMessageWithoutBlock
    ldy #0
    sty Track
    sty Sector
    ; Falls into SetMessage.
    .assert * = SetMessage, "SetMessageWithoutBlock falls into SetMessage."
.endproc

;; Builds the error message "nn,TEXT,tt,ss" in <ErrorBuffer>, with the current track and sector, and makes the error
;; channel ready to talk it.
;;
;; The message's first byte goes to the channel's byte, its last byte's offset to the channel's last, and the channel's
;; status is set to <CHANNEL_TALK>. The channel's read position, (<CommandPointer>+2), the error buffer's pointer, is
;; left at the message's second byte. A number with no entry in <Messages> gets no text: "nn,,tt,ss".
;; In: A = the error's number, in BCD
;; Out:
;;   ChannelByte+MESSAGE_CHANNEL = the message's first byte
;;   ChannelLastByte+MESSAGE_CHANNEL = the offset of the message's end
;;   ChannelStatus+MESSAGE_CHANNEL = <CHANNEL_TALK>
;; Uses: A, X, Y, Temporary+3, CommandPointer+2, CommandPointer+3, ErrorBuffer
;; Also: ERRMSG (D4040)
.proc SetMessage
    ; The number, then a comma and the text.
    ldy #0
    ldx #<ErrorBuffer
    stx CommandPointer + 2
    ldx #>ErrorBuffer
    stx CommandPointer + 3
    jsr PutBcd
    lda #','
    sta (CommandPointer + 2),y
    iny
    lda ErrorBuffer
    sta ChannelByte + MESSAGE_CHANNEL
    txa
    ldx #0
    jsr CopyMessage

    ;; The track, then the sector, each after a comma.
    ;; Also: ERMSG2 (D4040)
    TrackAndSector:
    lda #','
    sta (CommandPointer + 2),y
    iny
    lda Track
    jsr PutDecimal
    lda #','
    sta (CommandPointer + 2),y
    iny
    lda Sector
    jsr PutDecimal

    ; The channel: its last byte is the one before Y, and it is ready to talk.
    dey
    tya
    clc
    adc #<ErrorBuffer
    sta ChannelLastByte + MESSAGE_CHANNEL
    inc CommandPointer + 2
    lda #CHANNEL_TALK
    sta ChannelStatus + MESSAGE_CHANNEL
    rts
.endproc

.endscope
