; retrocore: style=strict

    .byte $24, $1F, $19, $12
L_E5C1:
    .byte $11, $12, $14, $15
L_E5C5:
    .byte $00, $A0, $4F, $CB, $20, $21, $22, $23, $24, $27, $D2, $45, $41, $44, $89, $25
    .byte $28, $8A, $89, $26, $8A, $20, $50, $52, $4F, $54, $45, $43, $54, $20, $4F, $CE
    .byte $29, $88, $20, $49, $44, $85, $30, $31, $32, $33, $34, $D3, $59, $4E, $54, $41
    .byte $58, $89, $60, $8A, $03, $84, $63, $83, $20, $45, $58, $49, $53, $54, $D3, $64
    .byte $83, $20, $54, $59, $50, $45, $85, $65, $CE, $4F, $20, $42, $4C, $4F, $43, $CB
    .byte $61, $83, $06, $84, $62, $83, $06, $87, $01, $83, $53, $20, $53, $43, $52, $41
    .byte $54, $43, $48, $45, $C4, $70, $CE, $4F, $20, $43, $48, $41, $4E, $4E, $45, $CC
    .byte $71, $C4, $49, $52, $89, $72, $88, $20, $46, $55, $4C, $CC, $09, $C5, $52, $52
    .byte $4F, $D2, $0A, $D7, $52, $49, $54, $C5, $03, $C6, $49, $4C, $C5, $04, $CF, $50
    .byte $45, $CE, $05, $CD, $49, $53, $4D, $41, $54, $43, $C8, $06, $CE, $4F, $D4, $07
    .byte $C6, $4F, $55, $4E, $C4, $08, $C4, $49, $53, $CB
L_E66F:  ; 4040 $D8E4 Errors::CopyMessage / Errors::MessagesEnd
    cmp L_E5C5,x  ; 4040: Errors::Messages
    beq L_E67A
    inx
    cpx #$AA  ; 4040: Errors::MESSAGES_LENGTH
    bcc L_E66F
    rts
L_E67A:  ; 4040 $D8EF Errors::CopyMessage::Found
    inx
    lda L_E5C5,x  ; 4040: Errors::Messages
    bpl L_E67A
    and #$7F  ; 4040: F
L_E682:  ; 4040 $D8F7 Errors::CopyMessage::PutByte
    cmp #$10
    bcc L_E69D
    sta $43B4,y
    iny
L_E68A:  ; 4040 $D8FE Errors::CopyMessage::NextByte
    inx
    lda L_E5C5,x  ; 4040: Errors::Messages
    bpl L_E682
    pha
    and #$7F  ; 4040: F
    cmp #$10
    bcc L_E69E
    sta $43B4,y
    iny
    pla
    rts
L_E69D:  ; 4040 $D910 Errors::CopyMessage::Token
    pha
L_E69E:  ; 4040 $D911 Errors::CopyMessage::ExpandToken
    pha
    lda #$20
    sta $43B4,y
    iny
    pla
    stx $2D  ; 4040: Temporary
    ldx #$7C  ; 4040: Errors::WORDS_OFFSET
    jsr L_E66F
    ldx $2D  ; 4040: Temporary
    pla
    bpl L_E68A
    rts
L_E6B3:  ; 4040 $D925 Errors::JobError
    pha
    stx $8D  ; 4040: JobNumber
    txa
    asl a
    asl a
    asl a
    tax
    lda $1023,x  ; 4040: JobHeaders
    sta $81  ; 4040: Track
    lda $1024,x  ; 4040: JobHeaders
    sta $82  ; 4040: Sector
    pla
    and #$0F  ; 4040: F
    bne L_E6CC
    lda #$06
L_E6CC:  ; 4040 $D93E Errors::JobError::Convert
    ora #$20
    tax
    dex
    dex
    txa
    ldy #$00
L_E6D4:
    jsr L_E75D
    jsr L_E181
    bne L_E6DF
    jmp $D002
L_E6DF:  ; 4040 $D967
    lda $0282  ; 4040: Riot2PortB
    ora #$20  ; 4040: LED_ERROR
    sta $0282  ; 4040: Riot2PortB
    jsr L_EEA9
    lda #$00
    sta $5B  ; 4040: BufferPositions COMMAND_BUFFER_SLOT
    sta $5C
    lda $83
    cmp #$06
    bcs L_E6FE
    lda $34
    bne L_E71B
    lda $35
    bne L_E701
L_E6FE:
    jmp L_E272
L_E701:
    lda $84
    cmp #$0F
    beq L_E710
    ldx $83
    lda #$80
    sta $BE,x
    jsr L_EB32
L_E710:
    lda $0280
    ora #$10
    sta $0280
    jmp L_E272
L_E71B:
    lda $84
    cmp #$0F
    beq L_E72D
    jsr L_E9AD
    ldx $83
    lda #$00
    sta $BE,x
    jsr L_EB32
L_E72D:
    lda #$04
    ora $0280
    and #$FE
    sta $0280
    jmp L_E272
L_E73A:  ; 4040 $D9B1 Errors::PutDecimal
    tax
    lda #$00
    sed
L_E73E:  ; 4040 $D9B5 Errors::PutDecimal::Count
    cpx #$00
    beq L_E749
    clc
    adc #$01
    dex
    jmp L_E73E
L_E749:  ; 4040 $D9C0 Errors::PutDecimal::Converted
    cld
L_E74A:  ; 4040 $D9C1 Errors::PutBcd
    tax
    lsr a
    lsr a
    lsr a
    lsr a
    ora #$30
    sta ($2A),y
    iny
    txa
    and #$0F  ; 4040: F
    ora #$30
    sta ($2A),y  ; 4040: CommandPointer
    iny
    rts
L_E75D:  ; 4040 $D9DF
    ldx #$B4  ; 4040: ErrorBuffer
    stx $2A  ; 4040: CommandPointer
    ldx #$43  ; 4040: ErrorBuffer
    stx $2B  ; 4040: CommandPointer
    jsr L_E74A
    lda #$2C
    sta $43B4,y
    iny
    lda $43B4
    sta $10E0
    lda #$B5
    sta $5D
    txa
    ldx #$00
    jsr L_E66F
    lda #$2C
    sta $43B4,y
    iny
    lda $81
    jsr L_E73A
    lda #$2C
    sta $43B4,y
    iny
    lda $82
    jsr L_E73A
    lda #$0D
    sta $43B4,y
    clc
    tya
    adc #$B4
    sta $CD
    rts
L_E7A0:
    lda $81
    asl a
    asl a
    sta $2A
    tay
    lda ($28),y
    tax
    dex
    txa
    sta ($28),y
    lda $82
    lsr a
    lsr a
    lsr a
    clc
    adc $2A
    tay
    iny
    lda $82
    and #$07
    tax
    lda #$01
L_E7BF:
    dex
    bmi L_E7C5
    asl a
    bcc L_E7BF
L_E7C5:
    sta $2A
    lda ($28),y
    and $2A
    bne L_E7DA
    lda $81
    asl a
    asl a
    tay
    lda ($28),y
    tax
    inx
    txa
    sta ($28),y
    rts
L_E7DA:
    lda $2A
    eor #$FF
    and ($28),y
    sta ($28),y
    rts
L_E7E3:
    lda $83
    asl a
    tax
    lda $5F,x
    eor #$80
    sta $5F,x
    bmi L_E7EF
L_E7EF:
    lda $60,x
    eor #$80
    sta $60,x
    bmi L_E7F7
L_E7F7:
    jsr L_E89D
    tax
    jmp L_E859
L_E7FE:
    lda $85
    and #$8F
    cmp #$0F
    bcs L_E81D
    ldx $83
    lda $B6,x
    eor #$08
    beq L_E813
    lda $87
    jmp L_EA35
