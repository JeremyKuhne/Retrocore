; retrocore: style=strict
; COMMODORE 4040 DOS: ERRORS

.scope Errors continued

;; TODO ERRTAB
;; Also: ERRTAB (D4040)
Messages:
    .byte 0, $A0, "O", $CB
    .byte $20, $21, $22, $23, $24, $27
    .byte $D2, "EAD", $89
    .byte $52, $83, " TOO LARG", $C5
    .byte $50, $8B, 6, " PRESEN", $D4
    .byte $51, $CF, "VERFLOW "
    .byte "IN", $8B
    .byte $25, $28, $8A, $89
    .byte $26, $8A, " PROTECT O", $CE
    .byte $29, $88, " ID", $85
    .byte $30, $31, $32, $33, $34
    .byte $D3, "YNTAX", $89
    .byte $60, $8A, 3, $84
    .byte $63, $83, " EXIST", $D3
    .byte $64, $83, " TYPE", $85
    .byte $65, $CE, "O BLOC", $CB
    .byte $66, $67, $C9, "LLEGAL TRACK"
    .byte " OR SECTO", $D2
    .byte $61, $83, 6, $84
    .byte $62, $83, 6, $87
    .byte 1, $83, "S SCRATCHE", $C4
    .byte $70, $CE, "O CHANNE", $CC
    .byte $71, $C4, "IR", $89
    .byte $72, $88, " FUL", $CC
    .byte $73, $C3, "BM DOS V", $B2
    .byte 9, $C5, "RRO", $D2
    .byte $A, $D7, "RIT", $C5
    .byte 3, $C6, "IL", $C5
    .byte 4, $CF, "PE", $CE
    .byte 5, $CD, "ISMATC", $C8
    .byte 6, $CE, "O", $D4
    .byte 7, $C6, "OUN", $C4
    .byte 8, $C4, "IS", $CB
    .byte $B, $D2, "ECOR", $C4
;; TODO MOVERR
;; Also: MOVERR (D4040)
.proc CopyMessage
    cmp Messages,x ; .a=bcd error #
    beq TbdMer5
    inx
    cpx #MESSAGES_LENGTH
    bcc CopyMessage
    rts

    ;; TODO MER5
    ;; Also: MER5 (D4040)
    TbdMer5:
    inx ; skip past error #'s
    lda Messages,x
    bpl TbdMer5
    and #$7F

    ;; TODO MER6
    ;; Also: MER6 (D4040)
    TbdMer6:
    cmp #$10
    bcc TbdMer70 ; token
    sta (CommandPointer + 2),y ; store character
    iny

    ;; TODO MER65
    ;; Also: MER65 (D4040)
    TbdMer65:
    inx
    lda Messages,x
    bpl TbdMer6
    pha ; last character
    and #$7F
    cmp #$10
    bcc TbdMer7 ; token
    sta (CommandPointer + 2),y
    iny
    pla
    rts

    ;; TODO MER70
    ;; Also: MER70 (D4040)
    TbdMer70:
    pha ; token process

    ;; TODO MER7
    ;; Also: MER7 (D4040)
    TbdMer7:
    pha
    lda #$20
    sta (CommandPointer + 2),y ; implied leading space
    iny
    pla
    stx Temporary + 3
    ldx #WORDS_OFFSET
    jsr CopyMessage ; recursive for tokens
    ldx Temporary + 3
    pla
    bpl TbdMer65
    rts
.endproc

;; TODO ERROR
;; Also: ERROR (D4040)
.proc JobError
    pha
    stx JobNumber
    txa
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + 2,x ; recall track,sector
    sta Track
    lda JobHeaders + 3,x
    sta Sector
    pla
    and #$F ; convert controller...
    bne DecodingError ; ...errors to dos errors
    lda #6 ; code=16-->14

    ;; TODO ERR1
    ;; Also: ERR1 (D4040)
    DecodingError:
    ora #$20
    tax
    dex
    dex
    txa
    pha
    lda CommandNumber
    cmp #Commands::VALIDATE
    bne Convert
    lda #$FF
    sta CommandNumber
    pla
    jsr SetMessage
    jsr Bam::InitializeDrive ; init for validate
    jmp Recover

    ;; TODO ERR2
    ;; Also: ERR2 (D4040)
    Convert:
    pla
.endproc

;; TODO CMDER2
;; Also: CMDER2 (D4040)
.proc Abort
    jsr SetMessage
.endproc

;; TODO CMDER3
;; Also: CMDER3 (D4040)
.proc Recover
    jsr Commands::ClearBuffer ; clear cmdbuf
    lda #0
    sta ErrorFlash ; clear after error
    lda Riot2PortB ; set error led
    ora #LED_ERROR
    sta Riot2PortB
    jsr Files::FreeInternalChannels ; free internal channel
    lda #0 ; clear pointers
    sta BufferPositions + COMMAND_BUFFER_SLOT
    ldx #$FF
    txs ; purge stack
    lda SecondaryCommand
    and #$1F
    sta SecondaryAddress
    cmp #$F
    beq ToIdle
    sei
    lda Listening
    bne WhileListening
    lda Talking
    beq ToIdle

    ;; TODO TLKERR
    ;; Also: TLKERR (D4040)
    WhileTalking:
    jsr Files::FindReadChannel
    lda Riot2PortA
    ora #IEEE_DAV_OUT
    sta Riot2PortA
    bne FreeChannel ; finish

    ;; TODO LSNERR
    ;; Also: LSNERR (D4040)
    WhileListening:
    jsr Files::FindWriteChannel
    lda #IEEE_NRFD_OUT
    ora Riot2PortA
    and #$FE
    sta Riot2PortA

    ;; TODO TLERR
    ;; Also: TLERR (D4040)
    FreeChannel:
    jsr Files::ChannelType
    bcs ToIdle
    jsr Files::FreeChannel

    ;; TODO ERR10
    ;; Also: ERR10 (D4040)
    ToIdle:
    jmp Idle::Loop
.endproc

;; TODO HEXDEC
;; Also: HEXDEC (D4040)
.proc PutDecimal
    tax
    lda #0
    sed

    ;; TODO HEX0
    ;; Also: HEX0 (D4040)
    Count:
    cpx #0
    beq Converted
    clc
    adc #1
    dex
    jmp Count

    ;; TODO HEX5
    ;; Also: HEX5 (D4040)
    Converted:
    cld
.endproc

;; TODO BCDDEC
;; Also: BCDDEC (D4040)
.proc PutBcd
    tax
    lsr a
    lsr a
    lsr a
    lsr a
    jsr PutDigit
    txa
.endproc

;; TODO BCD2
;; Also: BCD2 (D4040)
.proc PutDigit
    and #$F
    ora #$30
    sta (CommandPointer + 2),y
    iny
    rts
.endproc

;; TODO OKERR
;; Also: OKERR (D4040)
.proc SetOk
    jsr StopFlashing
    lda #0
.endproc

;; TODO ERRTS0
;; Also: ERRTS0 (D4040)
.proc SetMessageWithoutBlock
    ldy #0
    sty Track
    sty Sector
.endproc

;; TODO ERRMSG
;; Also: ERRMSG (D4040)
.proc SetMessage
    ldy #0
    ldx #<ErrorBuffer
    stx CommandPointer + 2
    ldx #>ErrorBuffer
    stx CommandPointer + 3
    jsr PutBcd ; convert error #
    lda #','
    sta (CommandPointer + 2),y
    iny
    lda ErrorBuffer
    sta ChannelByte + MESSAGE_CHANNEL
    txa ; error # in .x
    ldx #0
    jsr CopyMessage ; move message

    ;; TODO ERMSG2
    ;; Also: ERMSG2 (D4040)
    TbdErmsg2:
    lda #','
    sta (CommandPointer + 2),y
    iny
    lda Track
    jsr PutDecimal ; convert track #
    lda #','
    sta (CommandPointer + 2),y
    iny
    lda Sector ; convert sector #
    jsr PutDecimal
    dey
    tya
    clc
    adc #<ErrorBuffer
    sta ChannelLastByte + MESSAGE_CHANNEL ; set last char
    inc CommandPointer + 2
    lda #CHANNEL_TALK
    sta ChannelStatus + MESSAGE_CHANNEL
    rts
.endproc

.endscope

