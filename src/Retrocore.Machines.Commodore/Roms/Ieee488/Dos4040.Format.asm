; retrocore: style=strict
; COMMODORE 4040 DOS: THE CONTROLLER'S FORMAT ROUTINE ($D000-$D29F)

;; TODO The format code, which Commands::Format copies to buffer 0 for the controller to run at $0500.
;; Also: CODE (D4040)
FormatCode:

.scope Format continued
.using Controller

    .logicalorg $0500

F_0500:
    lda $1A
    bpl F_0533
    sei
    lda #$C1
    sta $03,x
    lda #$0F
    and F_079A,x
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
    sty $1D
    iny
    sty $1A
F_052B:
    jsr F_0765
    ldy $1F
    jmp ($FC00)
F_0533:
    ldy #$02
    eor ($18),y
    bne F_052B
    lda #$00
    sta $1D
F_053D:
    sei
    jsr F_0765
    lda #$08
    and $82
    beq F_054A
    jmp F_0684
F_054A:
    jsr F_0780
    ldx #$FF
    lda #$DA
    jsr F_072E
    sta $4C
    jsr F_072E
    jsr F_072E
    lda #$DC
    jsr F_072E
    ldx #$0F
    jsr F_072E
    sta $4C
    jsr F_070D
    jsr F_073E
    jsr F_0737
    cmp #$0F
    beq F_0578
    jmp F_0682
F_0578:
    lda #$11
    clc
    adc $049D
    sta $0A
    ldx $15
    ldy #$00
    lda #$00
F_0586:
    clc
    adc $0A
    bcc F_058C
    iny
F_058C:
    iny
    dex
    bne F_0586
    eor #$FF
    sec
    adc #$00
    clc
    adc $07A0
    bcs F_059E
    dec F_079F
F_059E:
    tax
    tya
    eor #$FF
    sec
    adc #$00
    clc
    adc F_079F
    bpl F_05AE
    jmp F_0682
F_05AE:
    tay
    txa
    ldx #$00
F_05B2:
    sec
    sbc $15
    bcs F_05BA
    dey
    bmi F_05BD
F_05BA:
    inx
    bne F_05B2
F_05BD:
    stx $0A
    cpx $049E
    bcs F_05C7
    jmp F_0682
F_05C7:
    clc
    adc $15
    sta F_079E
    jsr F_0780
F_05D0:
    lda #$DE
    ldx #$FF
    jsr F_072E
    sta $4C
    jsr F_072E
    jsr F_072E
    lda #$DC
    jsr F_072E
    ldx #$08
    jsr F_072E
    sta $4C
    ldx #$FF
    lda F_079D
F_05F0:
    bit $4D
    bpl F_05F0
    sta $80
    bit $41
    eor F_079C
    ldy F_079C
    inc F_079C
F_0601:
    bit $4D
    bpl F_0601
    sty $80
    bit $41
    eor F_079C
    sta F_079D
    ldy #$02
F_0611:
    lda ($18),y
F_0613:
    bit $4D
    bpl F_0613
    sta $80
    bit $41
    dey
    bpl F_0611
    lda #$00
    ldy $049D
F_0623:
    bit $4D
    bpl F_0623
    sta $80
    bit $41
    dey
    bne F_0623
    lda #$DE
    jsr F_072E
    sta $4C
    jsr F_072E
    jsr F_072E
    lda #$DC
    jsr F_072E
    ldx #$07
    jsr F_072E
    sta $4C
    ldy #$00
    ldx #$00
F_064B:
    bit $4D
    bpl F_064B
    stx $80
    bit $41
    dey
    bne F_064B
    ldy $0A
    jsr F_072E
F_065B:
    bit $4D
    bpl F_065B
    stx $80
    bit $41
    dey
    bpl F_065B
    lda F_079C
    cmp $15
    beq F_0670
    jmp F_05D0
F_0670:
    jsr F_070D
    lda #$00
    sta F_079C
F_0678:
    jsr F_073E
    jsr F_0737
    cmp #$08
    beq F_0690
F_0682:
    lda #$0C
F_0684:
    cli
    inc $1D
    ldy #$0A
    cpy $1D
    beq F_0706
    jmp F_053D
F_0690:
    jsr F_0737
    sta F_079D
    jsr F_0737
    cmp F_079C
    bne F_0682
    eor F_079D
    ldy #$02
F_06A3:
    bit $4D
    bpl F_06A3
    eor $41
    dey
    bpl F_06A3
    tay
    bne F_0682
    inc F_079C
    jsr F_073E
    jsr F_0737
    cmp #$07
    bne F_0682
    ldy #$00
F_06BE:
    bit $4D
    bpl F_06BE
    lda $41
    bne F_0682
    dey
    bne F_06BE
    jsr F_0737
    bne F_0682
    lda F_079C
    cmp $15
    bne F_0678
    jsr F_073E
    lda F_079F
    beq F_06E0
    jmp F_0682
F_06E0:
    lda F_079E
    sec
    adc $0A
    sec
    sbc $07A0
    bpl F_06F1
    eor #$FF
    sec
    adc #$00
F_06F1:
    cmp #$1C
    bcc F_06F8
    jmp F_0682
F_06F8:
    inc $1A
    cli
    lda #$24
    cmp $1A
    beq F_0704
    jmp F_052B
F_0704:
    lda #$01
F_0706:
    ldy #$FF
    sty $1A
    jmp ($FC02)
F_070D:
    jsr F_072E
F_0710:
    bit $4D
    bpl F_0710
    lda #$FC
    sta $4C
    lda #$92
    sta $4E
    ldx #$03
F_071E:
    jsr F_0737
    bit $40
    dex
    bne F_071E
    rts
F_0727:
    ldy #$10
    sty $4E
    sta $4C
    rts
F_072E:
    bit $4D
    bpl F_072E
    stx $80
    bit $41
    rts
F_0737:
    bit $4D
    bpl F_0737
    lda $41
    rts
F_073E:
    ldy #$00
    sty F_079F
F_0743:
    bit $82
    bvc F_075D
    bit $4D
    bpl F_0743
    bit $41
    bit $40
    iny
    bne F_0743
    inc F_079F
    bne F_075A
    jmp F_0682
F_075A:
    jmp F_0743
F_075D:
    sty $07A0
    bit $40
    bit $41
    rts
F_0765:
    ldy #$02
    lda $1A
    sta ($18),y
    lda #$00
    sta F_079C
    iny
    sta ($18),y
F_0773:
    eor ($18),y
    dey
    bpl F_0773
    sta F_079D
    ldy #$04
    sta ($18),y
    rts
F_0780:
    ldx #$00
    ldy #$00
    lda #$20
    sta F_079F
    lda #$DC
    jsr F_0727
F_078E:
    jsr F_072E
    dey
    bne F_078E
    dec F_079F
    bne F_078E
    rts
F_079A:
    .byte $0C, $03
F_079C:
    .byte $48
F_079D:
    .byte $53
F_079E:
    .byte $50
F_079F:
    .byte $AA

    .logicalorg

.endscope
