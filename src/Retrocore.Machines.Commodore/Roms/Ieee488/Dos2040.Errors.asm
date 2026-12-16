; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE ERROR CHANNEL ($E5BD-$E7E2)
;
; The error messages, and how a failure sets one and ends the command. Reading the error channel (secondary address 15,
; read) gives "nn,TEXT,tt,ss" and a RETURN: the error's number, its text, and the track and sector it happened on. The
; DOS builds that line in <ErrorBuffer> each time a command ends, 00, OK,00,00 when it worked, and the error LED stays
; lit from a failure (<Errors::Abort>) until the next command ends well or the error channel's message has been read.
; The zones' tables come first, and the BAM's MarkUsed last.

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

;; The first track past each speed zone, innermost zone first, for <SectorsOnTrack>: 36 for tracks 31 to 35, 31 for 25
;; to 30, 25 for 18 to 24 and 18 for 1 to 17.
ZoneLimits:
    .byte TRACK_LIMIT, 31, 25, 18

;; The sectors on a track in each zone, innermost first, for <SectorsOnTrack>: 17, 18, 20 and 21. The controller's ROM
;; has its own copy; DOS 2.0 has 19 on tracks 18 to 24, and copies its table to the controller.
SectorsPerTrack:
    .byte 17, 18, 20, 21

; The error channel: the messages, how a failure sets one, and how it ends the command.
.scope Errors continued

;; The error messages, as "nn,TEXT,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (the `WORD_` constants) for words that messages share. The
;; entries for the words themselves come last, from <Words>. <CopyMessage> searches the table from its start for a
;; number.
;;
;; A message may have several numbers (20 to 24 and 27 are all READ ERROR); the numbers before a text are those of its
;; entry. The search compares the number with every byte, text included, so the table relies on no text byte before a
;; message's entry having that message's number. DOS 1.2 has no relative files' messages (50 to 52), no 66 ILLEGAL TRACK
;; OR SECTOR, which it reports as 20 or 22 READ ERROR, and no start-up message, DOS 2.0's 73.
Messages:
    Message $00, " OK"
    .byte $20, $21, $22, $23, $24
    Message $27, "READ", WORD_ERROR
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
    Message $61, WORD_FILE, WORD_NOT, WORD_OPEN
    Message $62, WORD_FILE, WORD_NOT, WORD_FOUND
    Message $01, WORD_FILE, "S SCRATCHED"
    Message $70, "NO CHANNEL"
    Message $71, "DIR", WORD_ERROR
    Message $72, WORD_DISK, " FULL"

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

;; The end of <Messages>, at the offset <MESSAGES_LENGTH>, where <CopyMessage>'s search stops. It shares its address
;; with <CopyMessage>.
MessagesEnd:

;; Finds an error's entry in <Messages> and copies its text to the message being built, with each token expanded to a
;; space and its word: it calls itself, from <Words>, for each. It copies nothing when no entry has the number.
;;
;; The search compares the number with each byte from X on, not only with the entries' numbers (see <Messages>).
;; In: A = a BCD error number, or a word token, X = the offset in <Messages> to search from: 0 for a message,
;;   <WORDS_OFFSET> for a token, Y = the offset into <ErrorBuffer> to put it at
;; Out: Y = advanced past the text, X = the offset of the text's last byte, or <MESSAGES_LENGTH> if not found
;; Uses: A, Temporary+3 (the offset, while a token's word is copied)
.proc CopyMessage
    cmp Messages,x
    beq Found
    inx
    cpx #MESSAGES_LENGTH
    bcc CopyMessage
    rts

    ; Found: past the entry's other numbers, to its text's first byte, which has bit 7 set.
    Found:
    inx
    lda Messages,x
    bpl Found
    and #$7F

    ; Each byte of the text but the last, bit 7 off: a token is expanded, a character put as it is.
    PutByte:
    cmp #TOKEN_LIMIT
    bcc Token
    sta ErrorBuffer,y
    iny

    ; The next byte; the last, with bit 7 set, is kept on the stack while it is put, as the sign to stop.
    NextByte:
    inx
    lda Messages,x
    bpl PutByte
    pha
    and #$7F
    cmp #TOKEN_LIMIT
    bcc ExpandToken
    sta ErrorBuffer,y
    iny
    pla
    rts

    ; A token that is not the last byte: kept on the stack with bit 7 clear, as the sign to go on after its word.
    Token:
    pha

    ; A space, then the token's word, copied by a call to this routine from Words, with X kept in Temporary+3. Then the
    ; byte kept on the stack says whether the text goes on.
    ExpandToken:
    pha
    lda #' '
    sta ErrorBuffer,y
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

;; Sets the message for a job that failed, then ends the command like <Abort>, into which it falls, so it never returns.
;;
;; The job's track and sector, from its header in <JobHeaders>, go in the message. Its result's low nybble becomes the
;; DOS's number: 2 to 11 are 20 to 29, and 0 (<Controller::RESULT_DECODING>, $10) is 24. The format's failure,
;; <Controller::RESULT_FORMAT>, would be $2A, which has no message; <Commands::Format> reports 21 itself. A job's
;; error ends V in both DOSes, but DOS 2.0 first reads the drive's BAM again, where DOS 1.2 goes straight to <Abort>.
;; In: A = the job's result, X = the job's number
;; Errors: 20 to 29, by the result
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

    ; The result: 0 (from $10) is made 24, as 6 would be.
    pla
    and #$0F
    bne Convert
    lda #6

    ; The result plus $20, less 2: 20 to 29 in BCD; the message from offset 0.
    Convert:
    ora #$20
    tax
    dex
    dex
    txa
    ldy #0
    ; Falls into Abort.
    .assert * = Abort, "JobError falls into Abort."
.endproc

;; Sets the message for an error, with the current track and sector, and ends the command: it never returns. With an
;; expansion ROM fitted (<Startup::HasExpansionRom>) it jumps to the ROM's handler, <ExpansionRomError>, once the
;; message is set. Otherwise it lights the error LED, frees the internal channel, empties the command buffer, and, when
;; <Channel> is a data channel (below <COMMAND_CHANNEL>) and the drive is listening or talking, lets go of the bus
;; handshake the drive was holding. Then it goes to the idle loop. Unlike DOS 2.0's, it leaves the stack as it is (the
;; next ATN resets it).
;;
;; It means to end the failing secondary address's channel too, but <Files::FreeInternalChannels> has left
;; <SecondaryAddress> 16 (and <Channel> the internal channel's, if one was open), so the tests for secondary address 15
;; never match, and the channels it frees again are the internal one's: the data channel stays open. Talking, it sets
;; <Channel>'s status to <CHANNEL_TALK_LAST>, so that channel's next byte goes with EOI. Listening,
;; <Files::FindWriteChannel> finds no write channel for 16 and leaves <Channel> $FF, and the store of
;; <CHANNEL_NOT_READY> wraps in the zero page to the error channel's <ChannelFileType>.
;; In: A = the error's number, in BCD, Y = 0 (as <SetMessage>), Track = the message's track, Sector = its sector
;; Errors: the number in A
.proc Abort
    jsr SetMessage
    jsr Startup::HasExpansionRom
    bne NoExpansionRom
    jmp ExpansionRomError

    ; The error LED lit, the internal channel freed, and the command buffer emptied (its pointer, page 0, back to 0).
    NoExpansionRom:
    lda Riot2PortB
    ora #LED_ERROR
    sta Riot2PortB
    jsr Files::FreeInternalChannels
    lda #0
    sta CommandPointer
    sta CommandPointer + 1

    ; The command or error channel (or none): nothing more to undo. A data channel, while listening or talking?
    lda Channel
    cmp #COMMAND_CHANNEL
    bcs ToIdle
    lda Listening
    bne WhileListening
    lda Talking
    bne WhileTalking
    ToIdle:
    jmp Idle::Loop

    ; Talking: the channel at its last byte and the secondary address's channels freed (both meant for the failing
    ; channel), then DAV let go, so the computer does not take another byte.
    WhileTalking:
    lda SecondaryAddress
    cmp #COMMAND_SECONDARY
    beq ReleaseDav
    ldx Channel
    lda #CHANNEL_TALK_LAST
    sta ChannelStatus,x
    jsr Files::FreeChannel
    ReleaseDav:
    lda Riot2PortA
    ora #IEEE_DAV_OUT
    sta Riot2PortA
    jmp Idle::Loop

    ; Listening: the write channel not ready and freed (meant for the failing channel), then NRFD let go and the ATN
    ; acknowledge cleared, so the bus is not left waiting on the drive and the hardware answers the next ATN.
    WhileListening:
    lda SecondaryAddress
    cmp #COMMAND_SECONDARY
    beq ReleaseNrfd
    jsr Files::FindWriteChannel
    ldx Channel
    lda #CHANNEL_NOT_READY
    sta ChannelStatus,x
    jsr Files::FreeChannel
    ReleaseNrfd:
    lda #IEEE_NRFD_OUT
    ora Riot2PortA
    and #255 - IEEE_ATN_ACKNOWLEDGE
    sta Riot2PortA
    jmp Idle::Loop
.endproc

;; Makes a number below 100 BCD by counting up in decimal mode, then puts its digits like <PutBcd>, into which it falls.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (<MessagePointer>)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2, decimal = clear
.proc PutDecimal
    tax
    lda #0
    sed

    ; One count up, for each unit of the number.
    Count:
    cpx #0
    beq Converted
    clc
    adc #1
    dex
    jmp Count

    ; The count is done: binary mode again.
    Converted:
    cld
    ; Falls into PutBcd.
    .assert * = PutBcd, "PutDecimal falls into PutBcd."
.endproc

;; Puts a BCD number's two digits, as characters, at the message's end.
;; In: A = the BCD number, Y = the offset into the message being built, at (<MessagePointer>)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
.proc PutBcd
    tax
    lsr a
    lsr a
    lsr a
    lsr a
    ora #'0'
    sta (MessagePointer),y
    iny
    txa
    and #$0F
    ora #'0'
    sta (MessagePointer),y
    iny
    rts
.endproc

;; Builds the error message "nn,TEXT,tt,ss" and a RETURN in <ErrorBuffer>, with the current track and sector, for the
;; error channel to read.
;;
;; The message's first byte goes to the error channel's byte, to send first, and the channel's read position,
;; (<CommandPointer>+2), to the message's second byte; the RETURN's offset is the channel's last byte. A number with no
;; entry in <Messages> gets no text: "nn,,tt,ss".
;;
;; DOS 1.2 leaves the channel's status as it is, <CHANNEL_TALK> from the start-up, so the error channel never sends EOI:
;; after the RETURN it starts the message again (<Files::NextByte>), and a reader stops at the RETURN, where DOS 2.0
;; sends the RETURN with EOI and resets the message to 00, OK.
;; In: A = the error's number, in BCD, Y = 0: the message's offset in <ErrorBuffer>. A caller that leaves Y otherwise
;;   puts the message that far in, after stale bytes: <Commands::CheckBlock>'s 22 READ ERROR in the block commands that
;;   name a channel (B-R, B-W, B-E, U1, U2), where <Commands::FindBlockChannel> leaves Y the secondary address less 2.
;; Out:
;;   ChannelByte+MESSAGE_CHANNEL = the message's first byte
;;   ChannelLastByte+MESSAGE_CHANNEL = the RETURN's offset in its page
;;   CommandPointer+2 = the message's second byte's offset in its page
;;   Y = the RETURN's offset in the message
;; Uses: A, X, MessagePointer, Temporary+3, ErrorBuffer
.proc SetMessage
    ; The number, then a comma and the text.
    ldx #<ErrorBuffer
    stx MessagePointer
    ldx #>ErrorBuffer
    stx MessagePointer + 1
    jsr PutBcd
    lda #','
    sta ErrorBuffer,y
    iny
    lda ErrorBuffer
    sta ChannelByte + MESSAGE_CHANNEL
    lda #<(ErrorBuffer + 1)
    sta CommandPointer + 2
    txa
    ldx #0
    jsr CopyMessage

    ; The track, then the sector, each after a comma.
    lda #','
    sta ErrorBuffer,y
    iny
    lda Track
    jsr PutDecimal
    lda #','
    sta ErrorBuffer,y
    iny
    lda Sector
    jsr PutDecimal

    ; The RETURN, the channel's last byte.
    lda #CARRIAGE_RETURN
    sta ErrorBuffer,y
    clc
    tya
    adc #<ErrorBuffer
    sta ChannelLastByte + MESSAGE_CHANNEL
    rts
.endproc

.endscope

; The BAM family's MarkUsed, which DOS 2.0 has among the files' code.
.scope Bam continued

;; Marks a block used in the BAM: its bit is cleared and its track's count of free blocks goes down by one. A block that
;; is used already is left alone: the count, lowered first, is put back.
;; In: BamPointer = the drive's BAM, Track = the block's track, Sector = its sector
;; Out: Temporary = the sector's bit
;; Uses: A, X, Y
.proc MarkUsed
    ; The track's count, one less.
    lda Track
    asl a
    asl a
    sta Temporary
    tay
    lda (BamPointer),y
    tax
    dex
    txa
    sta (BamPointer),y

    ; The sector's byte: the track times 4, plus the sector divided by 8, plus 1...
    lda Sector
    lsr a
    lsr a
    lsr a
    clc
    adc Temporary
    tay
    iny

    ; ...and its bit, 1 shifted left by the sector's low three bits.
    lda Sector
    and #7
    tax
    lda #1
    ShiftBit:
    dex
    bmi IsFree
    asl a
    bcc ShiftBit                    ; always: the bit is not past bit 7

    ; Free: its bit cleared. Used already: the count put back.
    IsFree:
    sta Temporary
    lda (BamPointer),y
    and Temporary
    bne Free
    lda Track
    asl a
    asl a
    tay
    lda (BamPointer),y
    tax
    inx
    txa
    sta (BamPointer),y
    rts
    Free:
    lda Temporary
    eor #$FF
    and (BamPointer),y
    sta (BamPointer),y
    rts
.endproc

.endscope
