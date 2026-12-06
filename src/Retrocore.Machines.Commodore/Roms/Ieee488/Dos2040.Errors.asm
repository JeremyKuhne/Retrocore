; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE ERROR CHANNEL ($E5BD-$E812)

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

;; The tracks that start each zone, from the inside out, read from the end: 36 (past the last), 31, 25 and 18.
ZoneLimits:
    .byte TRACK_LIMIT, 31, 25, 18

;; The sectors on a track in each zone, innermost first: 17, 18, 20 and 21.
SectorsPerTrack:
    .byte 17, 18, 20, 21

; The error channel: the messages, how a failure sets one, and how it ends the command.
.scope Errors continued

;; The error messages: each entry has its BCD number or numbers, then its text, whose first and last bytes have bit 7
;; set, with tokens (the `WORD_` constants) for words that messages share.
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

;; The words that tokens stand for, at the end of <Messages>, at the offset <WORDS_OFFSET>.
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

;; TODO
.proc CopyMessage
        cmp Messages,x
        beq L_E67A
        inx
        cpx #MESSAGES_LENGTH
        bcc CopyMessage
        rts
    L_E67A:  ; 4040: Found
        inx
        lda Messages,x
        bpl L_E67A
        and #$7F
    L_E682:  ; 4040: PutByte
        cmp #TOKEN_LIMIT
        bcc L_E69D
        sta ErrorBuffer,y
        iny
    L_E68A:  ; 4040: NextByte
        inx
        lda Messages,x
        bpl L_E682
        pha
        and #$7F
        cmp #TOKEN_LIMIT
        bcc L_E69E
        sta ErrorBuffer,y
        iny
        pla
        rts
    L_E69D:  ; 4040: Token
        pha
    L_E69E:  ; 4040: ExpandToken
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
        bpl L_E68A
        rts
.endproc

;; TODO
.proc JobError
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
        pla
        and #$0F
        bne L_E6CC
        lda #$06
    L_E6CC:  ; 4040: Convert
        ora #$20
        tax
        dex
        dex
        txa
        ldy #$00
.endproc

;; TODO
.proc Abort
        jsr SetMessage
        jsr Startup::HasExpansionRom
        bne L_E6DF
        jmp ExpansionRomError
    L_E6DF:
        lda Riot2PortB
        ora #LED_ERROR
        sta Riot2PortB
        jsr Files::FreeInternalChannels
        lda #$00
        sta CommandPointer
        sta CommandPointer + 1
        lda Channel
        cmp #COMMAND_CHANNEL
        bcs L_E6FE
        lda Listening
        bne L_E71B
        lda Talking
        bne L_E701
    L_E6FE:
        jmp Idle::Loop
    L_E701:
        lda SecondaryAddress
        cmp #COMMAND_SECONDARY
        beq L_E710
        ldx Channel
        lda #CHANNEL_TALK_LAST
        sta ChannelStatus,x
        jsr Files::FreeChannel
    L_E710:
        lda Riot2PortA
        ora #IEEE_DAV_OUT
        sta Riot2PortA
        jmp Idle::Loop
    L_E71B:
        lda SecondaryAddress
        cmp #COMMAND_SECONDARY
        beq L_E72D
        jsr Files::FindWriteChannel
        ldx Channel
        lda #CHANNEL_NOT_READY
        sta ChannelStatus,x
        jsr Files::FreeChannel
    L_E72D:
        lda #IEEE_NRFD_OUT
        ora Riot2PortA
        and #255 - IEEE_ATN_ACKNOWLEDGE
        sta Riot2PortA
        jmp Idle::Loop
.endproc

;; TODO
.proc PutDecimal
        tax
        lda #$00
        sed
    L_E73E:  ; 4040: Count
        cpx #$00
        beq L_E749
        clc
        adc #$01
        dex
        jmp L_E73E
    L_E749:  ; 4040: Converted
        cld
.endproc

;; TODO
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

;; TODO
.proc SetMessage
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
        ldx #$00
        jsr CopyMessage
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
        lda #CARRIAGE_RETURN
        sta ErrorBuffer,y
        clc
        tya
        adc #<ErrorBuffer
        sta ChannelLastByte + MESSAGE_CHANNEL
        rts
.endproc

.endscope

.scope Bam continued

;; TODO
.proc MarkUsed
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
        lda Sector
        lsr a
        lsr a
        lsr a
        clc
        adc Temporary
        tay
        iny
        lda Sector
        and #$07
        tax
        lda #$01
    L_E7BF:
        dex
        bmi L_E7C5
        asl a
        bcc L_E7BF
    L_E7C5:
        sta Temporary
        lda (BamPointer),y
        and Temporary
        bne L_E7DA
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
    L_E7DA:
        lda Temporary
        eor #$FF
        and (BamPointer),y
        sta (BamPointer),y
        rts
.endproc

.endscope

.scope Files continued

;; TODO
.proc SwapBuffers
        lda Channel
        asl a
        tax
        lda ChannelBuffer,x
        eor #$80
        sta ChannelBuffer,x
        bmi L_E7EF
    L_E7EF:
        lda ChannelSecondBuffer,x
        eor #$80
        sta ChannelSecondBuffer,x
        bmi L_E7F7
    L_E7F7:
        jsr GetActiveBuffer
        tax
        jmp Jobs::Wait
.endproc

;; TODO
.proc AcceptByte
        lda SecondaryCommand
        and #$8F
        cmp #COMMAND_SECONDARY
        bcs L_E81D
        ldx Channel
        lda ChannelFileType,x
        eor #TYPE_DIRECT + TYPE_DIRECT
        beq L_E813
        lda DataByte
        jmp WriteByte
