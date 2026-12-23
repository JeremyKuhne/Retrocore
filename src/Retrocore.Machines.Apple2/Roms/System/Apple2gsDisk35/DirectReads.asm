; retrocore: style=strict
;; Reading a data field right into the buffer, which only ROM 03 does ($4E18-$4FB1 of its bank $FF).
;;
;; <ReadDataDefault> puts the bytes in the nibble lanes, and <StoreBlock> moves them, in which time the next sectors go
;; by. This decodes each byte into its place as it comes, so the buffer must be memory that <TestDirectRead> takes.

;; Reads a data field into the buffer, without its tags.
;; In: FieldSector = the sector of the address field
;; In: BufferPointer = the buffer
;; In: Checksum0, Checksum1, Checksum2 = 0
;; Out: carry = set for an error: no mark or another sector, without a bit in <DiskErrors>; or <DISK_ERROR_BAD_CHECKSUM>
;;   or <DISK_ERROR_BAD_EPILOGUE>, with bytes in the buffer
.proc ReadDataDirect
    ldy #DATA_MARK_TRIES + 1

    ;; Starts the mark again.
    Again:
    ldx #MARK_SIZE - 1

    ;; Looks at another nibble while there is a try left: up to 24.
    NextNibble:
    dey
    beq NoField

    ;; Waits for a nibble.
    WaitMark:
    lda Iwm::DataLatch
    bpl WaitMark
    cmp a:DataMark,x
    bne Again
    dex
    bpl NextNibble

    ;; The sector's number must be the address field's.
    WaitSector:
    ldx Iwm::DataLatch
    bpl WaitSector
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    eor a:FieldSector
    bne NoField

    ; The 12 bytes of tags only count for the checksums.
    ldy #TAG_SIZE
    clc

    ;; The high bits of a group of tags.
    NextTags:
    ldx Iwm::DataLatch
    bpl NextTags
    adc Checksum0
    cmp #$80
    rol a
    sta Checksum0
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    sta GroupHighBits

    ;; The first tag of a group.
    WaitTag1:
    ldx Iwm::DataLatch
    bpl WaitTag1
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits1,x
    eor Checksum0
    adc Checksum2
    sta Checksum2
    dey

    ;; The second.
    WaitTag2:
    ldx Iwm::DataLatch
    bpl WaitTag2
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits2,x
    eor Checksum2
    adc Checksum1
    sta Checksum1
    dey

    ;; The third.
    WaitTag3:
    ldx Iwm::DataLatch
    bpl WaitTag3
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits3,x
    eor Checksum1
    dey
    bne NextTags
    bra WaitGroup1

    ;; No mark, or another sector.
    NoField:
    jmp ReadDataDefault::Failed

    ;; The second byte of a group, in the first 256 bytes of the block.
    WaitByte2:
    ldx Iwm::DataLatch
    bpl WaitByte2
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits2,x
    eor Checksum2
    sta [BufferPointer],y
    iny
    adc Checksum1
    sta Checksum1

    ;; The third byte.
    WaitByte3:
    ldx Iwm::DataLatch
    bpl WaitByte3
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits3,x
    eor Checksum1
    sta [BufferPointer],y
    iny

    ;; The high bits of a group.
    WaitGroup1:
    ldx Iwm::DataLatch
    bpl WaitGroup1
    adc Checksum0
    cmp #$80
    rol a
    sta Checksum0
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    sta GroupHighBits

    ;; The first byte.
    WaitByte1:
    ldx Iwm::DataLatch
    bpl WaitByte1
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits1,x
    eor Checksum0
    sta [BufferPointer],y
    adc Checksum2
    sta Checksum2
    iny
    bne WaitByte2

    ;; The first 256 bytes end after the first byte of a group: this is the second.
    WaitMiddle:
    ldx Iwm::DataLatch
    bpl WaitMiddle
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits2,x
    eor Checksum2
    inc BufferPointer + 1
    sta [BufferPointer],y
    adc Checksum1
    sta Checksum1
    iny

    ;; The third byte of a group, in the last 256 bytes of the block.
    WaitLateByte3:
    ldx Iwm::DataLatch
    bpl WaitLateByte3
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits3,x
    eor Checksum1
    sta [BufferPointer],y
    iny

    ;; The high bits of a group.
    WaitGroup2:
    ldx Iwm::DataLatch
    bpl WaitGroup2
    adc Checksum0
    cmp #$80
    rol a
    sta Checksum0
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    sta GroupHighBits

    ;; The first byte.
    WaitLateByte1:
    ldx Iwm::DataLatch
    bpl WaitLateByte1
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits1,x
    eor Checksum0
    sta [BufferPointer],y
    iny
    adc Checksum2
    sta Checksum2

    ;; The second byte, which is the block's last too.
    WaitLateByte2:
    ldx Iwm::DataLatch
    bpl WaitLateByte2
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits2,x
    eor Checksum2
    sta [BufferPointer],y
    adc Checksum1
    sta Checksum1
    iny
    bne WaitLateByte3

    ;; The high bits of the three checksums.
    WaitChecksums:
    ldx Iwm::DataLatch
    bpl WaitChecksums
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    tax
    lda l:FIRMWARE_BANK + GcrHighBits3,x
    sta GroupHighBits
    lda l:FIRMWARE_BANK + GcrHighBits2,x
    sta GroupHighBits + 1
    lda l:FIRMWARE_BANK + GcrHighBits1,x
    ldy #2

    ;; The next checksum: <Checksum2>, <Checksum1> and <Checksum0>.
    NextChecksum:
    ldx Iwm::DataLatch
    bpl NextChecksum
    and #HIGH_BITS
    ora l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    tyx
    cmp Checksum0,x
    bne BadChecksum
    lda GroupHighBits - 1,x
    dey
    bpl NextChecksum
    ldy #EPILOGUE_SIZE - 1

    ;; The next nibble of the end.
    NextEnd:
    lda Iwm::DataLatch
    bpl NextEnd
    cmp a:Epilogue,y
    bne BadEnd
    dey
    bne NextEnd
    dec BufferPointer + 1
    clc
    rts

    ;; A checksum is wrong.
    BadChecksum:
    lda #DISK_ERROR_BAD_CHECKSUM
    bne KeepError

    ;; The field ends another way.
    BadEnd:
    lda #DISK_ERROR_BAD_EPILOGUE

    ;; Keeps the error, and makes the pointer the buffer again.
    KeepError:
    dec BufferPointer + 1
    ora a:DiskErrors
    sta a:DiskErrors
    sec
    rts
.endproc
