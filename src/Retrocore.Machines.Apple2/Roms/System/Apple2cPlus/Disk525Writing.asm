; retrocore: style=strict
;; Writing a sector of a 5.25-inch disk from the program's buffer in the IIc Plus, $CB6A-$CC7F: the nibbles of the
;; bytes' low bits, and the data field.

.scope Disk525 continued

;; Gets the two low bits of each byte of a sector, exchanged, as DOS and ProDOS have them: byte 0, 86 and 172 make the
;; first six bits. They go to <Mig::LowBits525>, two in each page of the MIG's RAM. The last two sixes have only
;; two bytes: the third would be in the next sector's.
;; In: SmartPort::Buffer = the sector
.proc EncodeLowBits
    jsr ReadProgramMemory
    ldy #0
    bit Mig::FirstPage

    ;; The first 86 bytes.
    FirstBytes:
    lda (SmartPort::Buffer),y
    and #%00000011
    tax
    lda LowBits1,x
    sta Mig::LowBits525
    iny
    lda (SmartPort::Buffer),y
    and #%00000011
    tax
    lda LowBits1,x
    sta Mig::NextPage + (Mig::LowBits525 - Mig::Ram) + 1
    iny
    cpy #LOW_BITS
    bcc FirstBytes
    bit Mig::FirstPage

    ;; The next 86.
    SecondBytes:
    lda (SmartPort::Buffer),y
    and #%00000011
    tax
    lda LowBits2,x
    ora Mig::LowBits525
    sta Mig::LowBits525
    iny
    lda (SmartPort::Buffer),y
    and #%00000011
    tax
    lda LowBits2,x
    ora Mig::LowBits525 + 1
    sta Mig::LowBits525 + 1
    bit Mig::NextPage
    iny
    cpy #2 * LOW_BITS
    bcc SecondBytes
    bit Mig::FirstPage

    ;; The last 84.
    ThirdBytes:
    lda (SmartPort::Buffer),y
    and #%00000011
    tax
    lda LowBits3,x
    ora Mig::LowBits525
    sta Mig::LowBits525
    iny
    lda (SmartPort::Buffer),y
    and #%00000011
    tax
    lda LowBits3,x
    ora Mig::LowBits525 + 1
    sta Mig::LowBits525 + 1
    bit Mig::NextPage
    iny
    bne ThirdBytes

    ;; Reads the ROM again.
    Finish:
    bit Mig::FirstPage
    jsr ReadRom
    rts
.endproc

    ; Unused.
    .byte 0, 0

;; Writes a sector's data field: sync bytes, D5 AA AD, 86 nibbles of low bits, 256 of the rest, the checksum, DE AA EB
;; and three bytes more.
;; In: MIG's RAM = the low bits, from <Disk525::EncodeLowBits>, SmartPort::Buffer = the sector
;; Out: carry = clear, A = 0
.proc WriteDataField
    jsr ReadProgramMemory
    lda Iwm::LoadLatch
    lda Iwm::ReadMode
    lda #$FF
    sta Iwm::WriteMode

    ;; Waits until the controller can take the byte.
    WaitSync:
    bit Iwm::DataLatch
    bpl WaitSync
    sta Iwm::LoadLatch
    ldy #DATA_START_SIZE

    ;; The next sync byte or byte of the mark.
    NextStart:
    lda DataStart - 1,y

    ;; Waits until the controller can take the byte.
    WaitStart:
    bit Iwm::DataLatch
    bpl WaitStart
    sta Iwm::LoadLatch
    dey
    bne NextStart
    tya
    ldy #LOW_BITS / 2

    ;; Two nibbles of low bits. Each is exclusive-ORed with the one before.
    NextPair:
    eor Mig::LowBits525
    tax
    lda Disk35::NibbleCodes,x
    tax
    lda Mig::LowBits525

    ;; Waits until the controller can take the first.
    WaitFirst:
    bit Iwm::DataLatch
    bpl WaitFirst
    stx Iwm::LoadLatch
    eor Mig::LowBits525 + 1
    tax
    lda Disk35::NibbleCodes,x
    tax
    lda Mig::NextPage + (Mig::LowBits525 - Mig::Ram) + 1

    ;; Waits until the controller can take the second.
    WaitSecond:
    bit Iwm::DataLatch
    bpl WaitSecond
    stx Iwm::LoadLatch
    dey
    bne NextPair

    ; The last low bits, for the first byte's nibble.
    asl a
    asl a

    ;; The next byte, which is exclusive-ORed with the one before. The carry has the other's bit 0, which counts for
    ;; nothing.
    NextByte:
    eor (SmartPort::Buffer),y
    lsr a
    tax
    lda HighBitCodes,x

    ;; Waits until the controller can take the byte.
    WaitByte:
    bit Iwm::DataLatch
    bpl WaitByte
    sta Iwm::LoadLatch
    lda (SmartPort::Buffer),y
    iny
    eor (SmartPort::Buffer),y
    lsr a
    tax
    lda HighBitCodes,x
    tax

    ; This one needs no wait: the code before it takes the time.
    lda (SmartPort::Buffer),y
    stx Iwm::LoadLatch
    iny
    bne NextByte

    ; The checksum is the last byte.
    lsr a
    tax
    lda HighBitCodes,x

    ;; Waits until the controller can take the checksum.
    WaitChecksum:
    bit Iwm::DataLatch
    bpl WaitChecksum
    sta Iwm::LoadLatch
    ldy #DATA_END_SIZE - 1

    ;; The next byte of the end.
    NextEnd:
    lda DataEnd,y

    ;; Waits until the controller can take the byte.
    WaitEnd:
    bit Iwm::DataLatch
    bpl WaitEnd
    sta Iwm::LoadLatch
    dey
    bpl NextEnd
    lda Iwm::ReadMode
    clc
    jmp EncodeLowBits::Finish
.endproc

    ; Unused.
    .byte 0

.endscope
