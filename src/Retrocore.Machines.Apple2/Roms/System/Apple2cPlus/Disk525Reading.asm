; retrocore: style=strict
;; Reading a sector of a 5.25-inch disk in the IIc Plus, $DC00-$DDFF.

.scope Disk525 continued

;; Reads the data field that comes next, right into the buffer: 86 nibbles of low bits go to <Mig::LowBits525>, and each
;; of the 256 after them is put together with its low bits before the next one comes.
;;
;; An error is <SmartPort::ERROR_IO> in A, but not when no mark comes.
;; In: SmartPort::Buffer = the buffer
;; Out: carry = set for an error
;; Out: Y = 0, without an error
.proc ReadDataField
    ldy #DATA_MARK_TRIES

    ;; The nibble was not the mark's: looks at another one while there is a try left.
    TryNext:
    sec
    dey
    bne WaitMark1
    rts

    ;; Waits for a nibble, for the mark's first.
    WaitMark1:
    lda Iwm::DataLatch
    bpl WaitMark1

    ;; The mark's first nibble.
    CheckMark1:
    eor #$D5
    bne TryNext

    ;; The mark's second nibble.
    WaitMark2:
    lda Iwm::DataLatch
    bpl WaitMark2
    cmp #$AA
    bne CheckMark1
    ldy #LOW_BITS / 2

    ;; The mark's third nibble.
    WaitMark3:
    lda Iwm::DataLatch
    bpl WaitMark3
    cmp #$AD
    bne CheckMark1

    ; The low bits, two nibbles for each page. Each is kept as it is, for the first 86 bytes, and two bits down.
    lda #0

    ;; The next two nibbles of low bits.
    NextPair:
    ldx Iwm::DataLatch
    bpl NextPair
    eor Disk35::NibbleValuesBase,x
    sta Mig::LowBits525
    lsr a
    lsr a
    sta Mig::LowBits525 + 1
    lda Mig::LowBits525

    ;; Waits for the second.
    WaitSecond:
    ldx Iwm::DataLatch
    bpl WaitSecond
    eor Disk35::NibbleValuesBase,x
    sta Mig::LowBits525 + 2
    lsr a
    lsr a
    sta Mig::LowBits525 + 3
    lda Mig::NextPage + (Mig::LowBits525 - Mig::Ram) + 2
    dey
    bne NextPair
    bit Mig::FirstPage
    asl a
    asl a

    ;; The first 86 bytes.
    FirstBytes:
    ldx Iwm::DataLatch
    bpl FirstBytes
    eor HighBitValuesBase,x
    ldx Mig::LowBits525
    and #%11111100
    ora LowBitValues,x
    sta (SmartPort::Buffer),y
    iny
    cpy #LOW_BITS - 1

    ;; Waits for the second of a pair.
    WaitFirst2:
    ldx Iwm::DataLatch
    bpl WaitFirst2
    eor HighBitValuesBase,x
    ldx Mig::NextPage + (Mig::LowBits525 - Mig::Ram) + 2
    and #%11111100
    ora LowBitValues,x
    sta (SmartPort::Buffer),y
    iny
    bcc FirstBytes
    bit Mig::FirstPage

    ;; The next 86 bytes.
    SecondBytes:
    ldx Iwm::DataLatch
    bpl SecondBytes
    eor HighBitValuesBase,x
    ldx Mig::LowBits525 + 1
    and #%11111100
    ora LowBitValues,x
    sta (SmartPort::Buffer),y
    iny
    cpy #2 * LOW_BITS - 1

    ;; Waits for the second of a pair.
    WaitSecond2:
    ldx Iwm::DataLatch
    bpl WaitSecond2
    eor HighBitValuesBase,x
    ldx Mig::NextPage + (Mig::LowBits525 - Mig::Ram) + 3
    and #%11111100
    ora LowBitValues,x
    sta (SmartPort::Buffer),y
    iny
    bcc SecondBytes
    bit Mig::FirstPage

    ;; The last 84 bytes.
    ThirdBytes:
    ldx Iwm::DataLatch
    bpl ThirdBytes
    eor HighBitValuesBase,x
    ldx Mig::LowBits525 + 1
    and #%11111100
    ora LastLowBitValues,x
    sta (SmartPort::Buffer),y
    iny

    ;; Waits for the second of a pair.
    WaitThird2:
    ldx Iwm::DataLatch
    bpl WaitThird2
    eor HighBitValuesBase,x
    ldx Mig::NextPage + (Mig::LowBits525 - Mig::Ram) + 3
    and #%11111100
    ora LastLowBitValues,x
    sta (SmartPort::Buffer),y
    iny
    bne ThirdBytes

    ;; The checksum.
    WaitChecksum:
    ldx Iwm::DataLatch
    bpl WaitChecksum
    eor HighBitValuesBase,x
    and #%11111100
    bne Error
    jsr CheckFieldEnd
    bcc Return

    ;; The field is wrong, or there is none.
    Error:
    lda #SmartPort::ERROR_IO
    sec

    ;; Returns with the MIG's first page in.
    Return:
    bit Mig::FirstPage
    rts
.endproc

;; What <Disk525::LowBitValues> has, for low bits that are two bits further up.
LastLowBitValues:
    .byte %00, %00, %00, %00, %10, %10, %10, %10, %01, %01, %01, %01, %11, %11, %11, %11

;; Reads the next address field: D5 AA 96, the volume, the track, the sector and the checksum in two bytes each, and
;; DE AA. It looks at up to about 1,000 nibbles for the mark. Interrupts are off once the mark is there.
;; Out: carry = set for an error, with A = <SmartPort::ERROR_IO>
;; Out: Mig::FoundField525 = the field, last byte first
;; Out: Y = 0, without an error
.proc ReadAddressField
    ldx #$FC

    ; X and Y count the nibbles up to 0.

    ;; Looks at another nibble while there is a try left.
    TryNext:
    iny
    bne WaitMark1
    inx
    beq ReadDataField::Error

    ;; Waits for a nibble.
    WaitMark1:
    lda Iwm::DataLatch
    bpl WaitMark1

    ;; The mark's first nibble.
    CheckMark1:
    cmp #$D5
    bne TryNext

    ;; The mark's second nibble.
    WaitMark2:
    lda Iwm::DataLatch
    bpl WaitMark2
    cmp #$AA
    bne CheckMark1
    ldy #ADDRESS_FIELD_SIZE - 1

    ;; The mark's third nibble.
    WaitMark3:
    lda Iwm::DataLatch
    bpl WaitMark3
    cmp #$96
    bne CheckMark1
    sei
    lda #0

    ;; The next number of the field: its bits 7, 5, 3 and 1 come first, and then the others.
    NextNumber:
    sta FieldChecksum

    ;; Waits for the first of its nibbles.
    WaitPair1:
    lda Iwm::DataLatch
    bpl WaitPair1
    rol a
    sta FieldBits

    ;; Waits for the second.
    WaitPair2:
    lda Iwm::DataLatch
    bpl WaitPair2
    and FieldBits
    sta Mig::FoundField525,y
    eor FieldChecksum
    dey
    bpl NextNumber
    tay
    bne ReadDataField::Error
.endproc

;; Checks that a field ends with DE AA.
;; Out: carry = set when it doesn't, with A = <SmartPort::ERROR_IO>
;; Keeps: X, Y
.proc CheckFieldEnd
    lda Iwm::DataLatch
    bpl CheckFieldEnd
    cmp #$DE
    bne ReadDataField::Error

    ;; Waits for the second nibble of the end.
    WaitEnd2:
    lda Iwm::DataLatch
    bpl WaitEnd2
    eor #$AA
    bne ReadDataField::Error
    clc
    rts
.endproc

;; The two low bits of a byte, exchanged, for six bits of which only the lowest two matter.
LowBitValues:
.repeat 64, bits
    .byte ((bits & 1) << 1) | ((bits >> 1) & 1)
.endrepeat

;; The six bits of a nibble, from $96 up, in bits 2 to 7: $FF for a byte that is no nibble.
HighBitValues:
    .byte $00, $04, $FF, $FF, $08, $0C, $FF, $10, $14, $18
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $1C, $20, $FF, $FF, $FF, $24, $28, $2C, $30, $34
    .byte $FF, $FF, $38, $3C, $40, $44, $48, $4C, $FF, $50, $54, $58, $5C, $60, $64, $68
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $6C, $FF, $70, $74, $78
    .byte $FF, $FF, $FF, $7C, $FF, $FF, $80, $84, $FF, $88, $8C, $90, $94, $98, $9C, $A0
    .byte $FF, $FF, $FF, $FF, $FF, $A4, $A8, $AC, $FF, $B0, $B4, $B8, $BC, $C0, $C4, $C8
    .byte $FF, $FF, $CC, $D0, $D4, $D8, $DC, $E0, $FF, $E4, $E8, $EC, $F0, $F4, $F8, $FC

;; Where the value of nibble 0 would be, for an index by the nibble.
HighBitValuesBase = HighBitValues - Disk35::ENCODED_ZERO

.endscope
