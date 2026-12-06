; retrocore: style=strict

L_E040:
    .logicalorg $0500
F_0500:
    lda $1B
    bpl F_053E
    sei
    lda #$C1
    sta $03,x
    lda #$0F
    and $FFEF,x
    ora $40
    sta $40
    lda #$8C
    sta $05,x
    cli
F_0517:
    lda $05,x
    bne F_0517
    tya
    asl a
    asl a
    asl a
    clc
    adc #$21
    sta $18
    ldy #$00
    sty $1F
    iny
    sty $1B
    iny
    lda ($18),y
    and #$C0
    ora #$01
    sta ($18),y
    ldy $1A
    and #$3F
F_0538:
    sta $0412,y
    jmp $FC47
F_053E:
    cmp $0412,y
    bne F_0538
    sei
    lda #$19
    sta $0A
F_0548:
    ldy #$03
    lda #$00
    sta ($18),y
    lda #$10
    sta $4E
    lda #$DC
    sta $4C
    lda #$08
    and $82
    beq F_0561
    lda #$08
    jmp $FEC3
F_0561:
    ldy #$03
    lda #$00
F_0565:
    eor ($18),y
    dey
    bpl F_0565
    ldy #$04
    sta ($18),y
    ldx #$FF
    stx $81
    sty $08
    inx
    ldy #$00
F_0577:
    jsr $FF7C
    dey
    bne F_0577
    dec $08
    bne F_0577
F_0581:
    ldx #$00
    ldy #$00
F_0585:
    jsr $FF7C
    dey
    bne F_0585
    lda #$DE
    stx $08
    dex
    jsr $FF7C
    sta $4C
    jsr $FF7C
    lda #$DC
    ldx #$08
    jsr $FF7C
    sta $4C
    ldy #$04
F_05A3:
    lda ($18),y
F_05A5:
    bit $4D
    bpl F_05A5
    sta $80
    bit $41
    dey
    bpl F_05A3
    ldy $0A
F_05B2:
    jsr $FF7C
    dey
    bne F_05B2
    ldy #$03
    lda ($18),y
    sta $08
    clc
    adc #$01
    sta ($18),y
    cmp $15
    beq F_05D1
    iny
    eor $08
    eor ($18),y
    sta ($18),y
    jmp F_0581
F_05D1:
    jsr $FF59
    ldx #$FA
    jsr $FF2D
    bvs F_05E1
    dec $0A
    beq F_05FB
    bne F_05F0
F_05E1:
    ldx #$28
    jsr $FF2D
    bvc F_05F3
    inc $0A
    lda $0A
    cmp #$30
    beq F_05FB
F_05F0:
    jmp F_0548
F_05F3:
    lda $1F
    cmp #$30
    bne F_0604
    asl $1E
F_05FB:
    lda #$FF
    sta $1B
    lda #$0C
    jmp $FEF9
F_0604:
    lda #$80
    sta $1E
    lda #$00
    ldy #$03
    sta ($18),y
F_060E:
    jsr $FECE
    ldy #$03
    lda ($18),y
    clc
    adc #$01
    sta ($18),y
    cmp $15
    bne F_060E
    asl $1E
    inc $1B
    lda $1B
    cmp #$24
    beq F_063A
    ldy #$02
    lda ($18),y
    and #$C0
    ora $1B
    sta ($18),y
    ldx $12
    inc $0412,x
    jmp $FC47
F_063A:
    lda #$FF
    sta $1B
    jmp $FEC1
    .logicalorg
