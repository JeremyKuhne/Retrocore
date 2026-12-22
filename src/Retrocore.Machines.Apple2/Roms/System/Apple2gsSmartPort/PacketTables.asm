; retrocore: style=strict
;; What a packet needs before it goes out, and the IWM's mode ($696F-$6AB4).

;; The whole sevens in the first 0, 256 or 512 bytes of a size, by its high byte.
PageQuotients:
    .byte 0 / 7, 256 / 7, 512 / 7

;; What is left of them.
PageRemainders:
    .byte 0, 256 - 7 * 36, 512 - 7 * 73

;; The whole sevens in each bit of a size's low byte, from bit 3 at 1 to bit 7 at 5. The first is for the low bits.
BitQuotients:
    .byte 0, 8 / 7, 16 / 7, 32 / 7, 64 / 7, 128 / 7

;; What is left of them.
BitRemainders:
    .byte 0, 8 - 7 * 1, 16 - 7 * 2, 32 - 7 * 4, 64 - 7 * 9, 128 - 7 * 18

;; The last byte of each half of the whole pages, by the count of pages. Nothing reads the first.
PageLastBytes:
    .byte 0, $7F, $FF

;; Works out what <SendPacket> needs of a packet before the first byte goes out: its groups and odd bytes, its checksum,
;; and the bits 7 of the odd bytes and of the first group.
;;
;; The size is divided by seven with tables: the high byte gives the first quotient and remainder, and each bit of the
;; low byte from bit 7 to bit 3 adds its own. Its three low bits are a remainder already.
;; In: PacketPointer = the contents, PacketSize = their size, up to 767
;; Out: PacketGroups, OddBytes = the size divided by seven, PacketChecksum = the checksum of the contents
;; Out: OddHighBits, GroupHighBits, GroupBytes = the first bytes to go out, GroupPointer = the second group
.proc PreparePacket
    ldx PacketSize + 1
    beq Divide
    lda PacketPointer + 1
    sta GroupPointer + 1
    lda #$80
    cpx #1
    beq SetHalf
    inc GroupPointer + 1
    lda #0

    ;; The second half of the whole pages: the second page, or the last 128 bytes of one.
    SetHalf:
    clc
    adc PacketPointer
    sta GroupPointer
    bcc Divide
    inc GroupPointer + 1

    ;; Divides the size by seven.
    Divide:
    lda a:PageQuotients,x
    sta PacketGroups
    lda a:PageRemainders,x
    sta OddBytes
    ldx #5
    lda PacketSize
    sta BitsLeft
    and #%00000111
    tay

    ;; The next bit of the low byte.
    NextBit:
    asl BitsLeft
    bcc BitDone
    lda a:BitRemainders,x

    ;; Adds a remainder, and one more to the quotient when the sum is 7 or more.
    AddRemainder:
    clc
    adc OddBytes
    cmp #GROUP_SIZE
    bcc AddQuotient
    sbc #GROUP_SIZE

    ;; Adds a quotient.
    AddQuotient:
    sta OddBytes
    lda a:BitQuotients,x
    adc PacketGroups
    sta PacketGroups

    ;; The low bits' own remainder is the last to add, with X at 0.
    BitDone:
    dex
    bmi SumContents
    bne NextBit
    tya
    jmp AddRemainder

    ;; The checksum: the whole pages first, two bytes at a time.
    SumContents:
    lda PacketPointer + 1
    pha
    lda #0
    ldx PacketSize + 1
    beq SumRest
    ldy a:PageLastBytes,x

    ;; The next two bytes, one of each half.
    NextPair:
    eor [PacketPointer],y
    eor [GroupPointer],y
    dey
    bne NextPair
    eor [PacketPointer],y
    eor [GroupPointer],y
    cpx #1
    beq OnePage
    inc PacketPointer + 1

    ;; The byte after the last whole page.
    OnePage:
    inc PacketPointer + 1

    ;; The bytes after them. The byte past the last one is there twice, which takes it out again.
    SumRest:
    ldy PacketSize
    beq CollectOdd
    eor [PacketPointer],y

    ;; The next byte.
    NextByte:
    eor [PacketPointer],y
    dey
    bne NextByte
    eor [PacketPointer],y

    ;; The odd bytes' bits 7, the first byte's in bit 6.
    CollectOdd:
    sta PacketChecksum
    pla
    sta PacketPointer + 1
    ldy OddBytes
    dey
    lda #0
    sta OddHighBits

    ;; The next odd byte.
    NextOddBit:
    lda [PacketPointer],y
    asl a
    ror OddHighBits
    dey
    bpl NextOddBit
    sec
    ror OddHighBits
    lda OddBytes
    clc
    adc PacketPointer
    sta GroupPointer
    lda PacketPointer + 1
    adc #0
    sta GroupPointer + 1
    lda PacketPointer + 2
    adc #0
    sta GroupPointer + 2
    lda PacketPointer + 3
    adc #0
    sta GroupPointer + 3

    ; Page zero, for the 16-bit addresses.
    jsr UseBank0
    ldy #GROUP_SIZE - 1

    ;; The first group: its bytes, and their bits 7.
    NextGroupByte:
    sec
    lda [GroupPointer],y
    sta a:GroupBytes,y
    bmi AddBit
    clc

    ;; Adds the bit.
    AddBit:
    ror GroupHighBits
    dey
    bpl NextGroupByte
    phk
    plb
    sec
    ror GroupHighBits
    lda GroupPointer
    clc
    adc #GROUP_SIZE
    sta GroupPointer
    bcc Return
    inc GroupPointer + 1

    ;; The first group is ready.
    Return:
    rts
.endproc

;; Turns the IWM's motor line off, and writes its mode until it has it.
;; In: Y = the mode
;; Out: DBR = $FF
;; Keeps: X, Y
.proc WriteIwmMode
    jsr UseBankE1
    lda MotorOff + IWM_SWITCHES
    lda LoadLatch + IWM_SWITCHES
    bra Check

    ;; Writes the mode.
    Write:
    tya
    sta WriteMode + IWM_SWITCHES

    ;; Reads the mode back, in the status register's low bits.
    Check:
    tya
    eor ReadMode + IWM_SWITCHES
    and #IWM_MODE_BITS
    bne Write
    phk
    plb
    rts
.endproc

;; Waits until the IWM's motor line is off, and then about a millisecond more, for a program that used a drive just
;; before.
;; Out: DBR = $FF
;; Keeps: Y
.proc WaitMotorOff
    ldx #IWM_SWITCHES
    jsr UseBankE1
    lda ReadMode,x
    lda LoadLatch,x

    ;; The IWM turns the motor off about a second after it is told to.
    Wait:
    lda ReadMode,x
    and #IWM_MOTOR_ON
    bne Wait
    lda DataLatch,x
    phy
    ldy #217

    ;; About 14 cycles, 217 times.
    Turn:
    dey
    bra Pad1

    ;; Takes time.
    Pad1:
    bra Pad2

    ;; Takes time.
    Pad2:
    bra Pad3

    ;; Takes time.
    Pad3:
    bne Turn
    ply
    phk
    plb
    rts
.endproc

;; Gives the size of the packet that came, 7 * <PacketGroups> + <OddBytes>.
;; Out: A = the low byte, Y = the high byte
.proc GetPacketSize
    lda PacketGroups
    tay
    ldx #0
    stx PacketGroups
    ldx #3

    ;; The groups times 8, with the high byte in <PacketGroups>.
    NextShift:
    asl a
    rol PacketGroups
    dex
    bne NextShift
    clc
    adc OddBytes
    bcc Subtract
    inc PacketGroups

    ;; Takes one <PacketGroups> away, which leaves 7 times it.
    Subtract:
    sty OddBytes
    sec
    sbc OddBytes
    bcs GetHigh
    dec PacketGroups

    ;; The high byte.
    GetHigh:
    ldy PacketGroups
    rts
.endproc
