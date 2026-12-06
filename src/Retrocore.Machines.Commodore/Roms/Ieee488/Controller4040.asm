; retrocore: style=strict
;; TODO COMMODORE 4040 CONTROLLER: ROM 901466-04

.cpu Mos6502

.include "Controller4040.Equates.asm"

    .org $FC00

.scope Controller continued

    .byte $54, $FC, $08, $FF, $AD, $00, $04, $D0
    .byte $FB
L_FC09:
    ldx #$3F
    txs
    cld
    stx $0400
    lda #$00
L_FC12:
    sta $00,x
    cmp $00,x
L_FC16:
    bne L_FC16
    sta $0403,x
    dex
    bpl L_FC12
    stx $40
    stx $42
    stx $0402
    stx $81
    stx $1A
    lda #$07
    sta $83
    lda #$FC
    sta $4C
    lda #$92
    sta $4E
    lda #$01
    sta $4B
    lsr a
    sta $44
    sta $16
    lda #$0F
    sta $0400
    sta $8F
    lda #$80
    sta $03
    sta $04
    lda #$32
    sta $0401
    lda #$04
    sta $19
L_FC54:
    ldy #$0E
L_FC56:
    cli
    lda $0403,y
    bpl L_FC8D
    cmp #$D0
    bne L_FC65
    sty $1F
    jmp L_FD20
L_FC65:
    and #$01
    tax
    sta $12
    sei
    lda $40
    and L_FFEA,x
    beq L_FC80
    lda $40
    eor L_FFEA,x
    sta $40
    lda $00
    adc $0401
    sta $01,x
L_FC80:
    lda $03,x
    bmi L_FC8A
    lda $00
    sta $01,x
    lda $03,x
L_FC8A:
    asl a
    bpl L_FC92
L_FC8D:
    dey
    bpl L_FC56
L_FC90:
    bne L_FC54
L_FC92:
    cli
    lda #$40
    sta $08
    ldy #$0E
    sty $1F
L_FC9B:
    jsr L_FDA5
    bpl L_FCCF
    and #$01
    cmp $12
    bne L_FCCF
    lda $1E
    cmp #$40
    bne L_FCAF
    jmp L_FD2A
L_FCAF:
    lda $03,x
    and #$3F
    sta $13
    beq L_FCF4
    sec
    sbc ($18),y
    beq L_FCF4
    sta $0A
    bpl L_FCC5
    clc
    eor #$FF
    adc #$01
L_FCC5:
    cmp $08
    bcs L_FCCF
    sta $08
    lda $0A
    sta $09
L_FCCF:
    dec $1F
    bpl L_FC9B
    lda $08
    bit $09
    bmi L_FCDE
    clc
    eor #$FF
    adc #$01
L_FCDE:
    sta $08
    asl a
    sei
    sta $05,x
    lda #$40
    ora $03,x
    clc
    adc $08
    sta $03,x
L_FCED:
    bne L_FC90
L_FCEF:
    .byte $F3, $FC, $1F, $19, $12
L_FCF4:
    lda $03,x
    bmi L_FCED
    ldx #$04
    lda ($18),y
L_FCFC:
    cmp L_FCEF,x
    dex
    bcs L_FCFC
    lda $0499,x
    sta $15
    txa
    asl a
    sta $08
    lda $82
    and #$F8
    ora $08
    ora $12
    sta $82
    ldx $12
    lda $1E
    cmp #$60
    beq L_FD20
    jmp L_FE82
L_FD20:
    lda $1F
    clc
    adc #$05
    sta $17
    jmp ($0016)
L_FD2A:
    sei
    lda #$C1
    sta $03,x
    lda #$0F
    and L_FFEC,x
    ora $40
    sta $40
    lda #$8C
    sta $05,x
    jmp L_FEC6
L_FD3F:
    lda #$7F
    sta $0C
    lda $10
    clc
    adc #$02
    cmp $15
    bcc L_FD4E
    lda #$00
L_FD4E:
    sta $14
    ldx #$0E
    stx $1F
    ldx #$FF
L_FD56:
    jsr L_FDA5
    bpl L_FD8E
    sta $08
    lda ($18),y
    cmp $13
    bne L_FD8E
    lda $08
    and #$01
    cmp $12
    bne L_FD8E
    tya
    cmp #$60
    beq L_FD8E
    iny
    sec
    lda ($18),y
    sbc $14
    bpl L_FD7B
    clc
    adc $15
L_FD7B:
    sta $0B
    sec
    sbc $0C
    bpl L_FD8E
    ldx $1F
    lda $0B
    sta $0C
    txa
    clc
    adc #$05
    sta $17
L_FD8E:
    dec $1F
    bpl L_FD56
    txa
    bpl L_FD98
    jmp L_FC54
L_FD98:
    stx $04A0
    stx $1F
    jsr L_FDA5
    lda $1E
    jmp L_FDC4
L_FDA5:
    ldy $1F
    lda $0403,y
    pha
    and #$70
    sta $1E
    tya
    asl a
    asl a
    asl a
    adc #$21
    sta $18
    ldy #$02
    pla
    rts
L_FDBB:
    ldy #$03
    lda ($18),y
    sta $10
    jmp L_FD3F
L_FDC4:
    cmp #$00
    bne L_FDF0
    jsr L_FDDD
L_FDCB:
    bit $4D
    bpl L_FDCB
    lda $41
    sta ($16),y
    eor $08
    sta $08
    iny
    bne L_FDCB
    jmp L_FE6B
L_FDDD:
    ldy #$00
    sty $08
    jsr L_FED3
    jsr L_FF3E
    cmp #$07
    beq L_FDEF
    lda #$04
    bne L_FDFA
L_FDEF:
    rts
L_FDF0:
    cmp #$20
    bpl L_FE57
    lda $82
    and #$08
    beq L_FDFD
L_FDFA:
    jmp L_FF08
L_FDFD:
    lda #$10
    sta $4E
    jsr L_FED3
    ldx $049D
    dex
L_FE08:
    bit $4D
    bpl L_FE08
    bit $41
    dex
    bne L_FE08
    lda #$DE
    sta $4C
    lda #$DC
    ldx #$FF
    jsr L_FF79
    jsr L_FF79
    jsr L_FF79
L_FE22:
    bit $4D
    bpl L_FE22
    bit $41
    sta $4C
    lda #$07
    sta $80
    ldy #$00
    sty $08
L_FE32:
    bit $4D
    bpl L_FE32
    bit $41
    lda ($16),y
    sta $80
    eor $08
    sta $08
    iny
    bne L_FE32
    tax
    jsr L_FF79
    jsr L_FF58
    ldy $1F
    lda $0403,y
    eor #$30
    sta $0403,y
    jmp L_FDBB
L_FE57:
    jsr L_FDDD
L_FE5A:
    bit $4D
    bpl L_FE5A
    lda $41
    cmp ($16),y
    bne L_FE7E
    eor $08
    sta $08
    iny
    bne L_FE5A
L_FE6B:
    jsr L_FF51
    cmp $08
    beq L_FE76
    lda #$05
    bne L_FE80
L_FE76:
    lda #$10
    bit $4D
    beq L_FEC6
    bne L_FE80
L_FE7E:
    lda #$07
L_FE80:
    bne L_FEC8
L_FE82:
    lda #$00
    sta $08
    ldx #$06
    jsr L_FF02
    ldy #$04
L_FE8D:
    bit $4D
    bpl L_FE8D
    lda $41
    sta a:$000D,y
    eor $08
    sta $08
    dey
    bpl L_FE8D
    cmp #$00
    bne L_FECB
    lda $0F
    ldx $12
    sta $03,x
    lda $1E
    cmp #$30
    beq L_FEBC
    ldy #$01
L_FEAF:
    lda ($18),y
    cmp a:$000D,y
    bne L_FECF
    dey
    bpl L_FEAF
    jmp L_FD3F
L_FEBC:
    ldy #$04
L_FEBE:
    lda a:$000D,y
    sta ($18),y
    dey
    bpl L_FEBE
L_FEC6:
    lda #$01
L_FEC8:
    jmp L_FF08
L_FECB:
    lda #$09
    bne L_FEC8
L_FECF:
    lda #$0B
    bne L_FEC8
L_FED3:
    ldy #$03
    lda #$00
L_FED7:
    eor ($18),y
    dey
    bpl L_FED7
    ldy #$04
    sta ($18),y
    ldy $1F
    ldx #$5A
L_FEE4:
    jsr L_FF02
    ldy #$04
L_FEE9:
    bit $4D
    bpl L_FEE9
    lda $41
    cmp ($18),y
    bne L_FEE4
    dey
    bpl L_FEE9
    iny
    lda $40
    ora #$80
    sta $40
    and #$7F
    sta $40
    rts
L_FF02:
    cli
    dex
    bpl L_FF24
    lda #$02
L_FF08:
    ldy $1F
    sta $0403,y
    pha
    ldx $12
    lda $00
    adc $0402
    sta $01,x
    pla
    lsr a
    bne L_FF1E
    jmp L_FDBB
L_FF1E:
    ldx #$3F
    txs
    jmp L_FC54
L_FF24:
    jsr L_FF3E
    cmp #$08
    bne L_FF02
    rts
    .byte $24, $82, $50, $0D, $24, $4D, $10, $F8
    .byte $24, $41, $24, $40, $CA, $D0, $F1, $24
    .byte $82, $60
L_FF3E:
    sei
    lda #$D0
    sta $45
    lda #$03
L_FF45:
    bit $45
    bpl L_FF08
    bit $82
    bvs L_FF45
    bit $40
    bit $41
L_FF51:
    bit $4D
    bpl L_FF51
    lda $41
    rts
L_FF58:
    jsr L_FF79
    ldx #$00
    jsr L_FF79
    lda #$FC
L_FF62:
    bit $4D
    bpl L_FF62
    sta $4C
    lda #$92
    sta $4E
    jsr L_FF51
    bit $40
    jsr L_FF51
    bit $40
    jmp L_FF51
L_FF79:
    bit $4D
    bpl L_FF79
    stx $80
    bit $41
    rts
L_FF82:
    pha
    txa
    pha
    lda $0400
    sta $8F
    inc $00
    ldx #$01
L_FF8E:
    lda $00
    cmp $01,x
    bne L_FFAA
    lda L_FFEA,x
    asl $03,x
    bit $40
    bcs L_FFA5
    sec
    lda L_FFEA,x
    eor $40
    sta $40
L_FFA5:
    bne L_FFA8
    clc
L_FFA8:
    ror $03,x
L_FFAA:
    lda $05,x
    bne L_FFB7
    lda $03,x
    and #$BF
    sta $03,x
    jmp L_FFE1
L_FFB7:
    asl a
    lda $40
    and L_FCEF,x
    sta $07
    lda $40
    and L_FFEC,x
    bcs L_FFCD
    dec $05,x
    adc L_FFE8,x
    bne L_FFD2
L_FFCD:
    inc $05,x
    sbc L_FFE8,x
L_FFD2:
    and L_FFEC,x
    ora $07
    sta $40
    lda $03,x
    bmi L_FFE1
    lda $00
    sta $01,x
L_FFE1:
    dex
    bpl L_FF8E
    pla
    tax
    pla
    rti
L_FFE8:
    .byte $04, $01
L_FFEA:
    .byte $20, $10
L_FFEC:
    .byte $0C, $03, $AA, $AA, $AA, $AA, $AA, $AA
    .byte $AA, $AA, $AA, $AA, $AA, $AA, $AA, $18
    .byte $09, $FC, $82, $FF

.endscope
