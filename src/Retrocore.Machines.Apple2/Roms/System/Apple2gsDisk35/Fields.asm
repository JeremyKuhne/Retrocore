; retrocore: style=strict
;; Address and data fields ($60C1-$64AA).
;;
;; An address field is D5 AA 96, five nibbles and DE AA; a data field is D5 AA AD, the sector's number, 12 tag bytes
;; and 512 data bytes, three checksums in four nibbles and DE AA. Three bytes are four nibbles, the first of which has
;; the high bits of the three.

;; The first byte's two high bits, from the six bits of a group's first nibble.
GcrHighBits1:
.repeat 64, bits
    .byte (bits << 2) & HIGH_BITS
.endrepeat

;; The second byte's.
GcrHighBits2:
.repeat 64, bits
    .byte (bits << 4) & HIGH_BITS
.endrepeat

;; The third byte's.
GcrHighBits3:
.repeat 64, bits
    .byte (bits << 6) & HIGH_BITS
.endrepeat

    ; Not used.
.if ROM_VERSION = 3
    .res 3, $FF
.else
    .res 67, $FF
.endif

;; Reads the next address field, through its hook: normally <ReadAddressDefault>.
.proc ReadAddressField
    jml ReadAddressHook
.endproc

;; Reads the next address field on <Side>. It looks at about 1,950 nibbles for its mark.
;; Out: FieldTrack, FieldSector, FieldSide, FieldFormat, FieldChecksum = the field
;; Out: DriveSides = bit 7 set for the drive when the field says that the disk has two sides, in ROM 00 and ROM 01
;; Out: SidesRead = the same bit, in ROM 03
;; Out: SearchPages = negative when there was no mark: $FF, or $80 in ROM 03 when the disk does not turn
;; Out: ErrorCode = <ERROR_OFFLINE> for a disk that does not turn, in ROM 03
;; Out: carry = set for an error, with <DISK_ERROR_BAD_ADDRESS> in <DiskErrors>
.proc ReadAddressDefault
    jsr WaitReady
.if ROM_VERSION = 3
    bcs NotReady
.endif
    jsr SelectHead
    lda #7
    sta SearchPages
    ldy #158

    ;; Starts the mark again.
    Again:
    ldx #MARK_SIZE - 1

    ;; Looks at another nibble while there is a try left.
    NextNibble:
    dey
    bne WaitMark
    dec SearchPages
    bmi Bad

    ;; Waits for a nibble.
    WaitMark:
    lda Iwm::DataLatch
    bpl WaitMark
    cmp a:AddressMark,x
    bne Again
    dex
    bpl NextNibble
    ldy #ADDRESS_FIELD_SIZE - 1
    stz HeaderChecksum

    ;; The next byte of the field: the track, the sector, the side, the format and the checksum.
    NextByte:
    ldx Iwm::DataLatch
    bpl NextByte
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    sta a:FieldChecksum,y
    eor HeaderChecksum
    sta HeaderChecksum
    dey
    bpl NextByte
    tay
    bne Bad

    ;; The first nibble of the field's end.
    WaitEnd1:
    lda Iwm::DataLatch
    bpl WaitEnd1
    cmp a:Epilogue + 2
    bne Bad

    ;; The second.
    WaitEnd2:
    lda Iwm::DataLatch
    bpl WaitEnd2
    cmp a:Epilogue + 1
    bne Bad
    ldx a:Drive
    lda a:FieldFormat
    asl a
    asl a
.if ROM_VERSION = 3
    and #TWO_SIDES
    sta a:SidesRead
.else
    asl a
    ror a:DriveSides,x
.endif
    clc
    rts

    ;; No field, or a bad one.
    Bad:
    lda #DISK_ERROR_BAD_ADDRESS
    tsb a:DiskErrors
    sec
    rts
.if ROM_VERSION = 3

    ;; The disk does not turn.
    NotReady:
    lda #ERROR_OFFLINE
    sta a:ErrorCode
    lda #$80
    sta SearchPages
    bra Bad
.endif
.endproc

;; Selects <Side>'s head, and has the IWM read.
;; Keeps: X, Y
.proc SelectHead
    lda #SENSE_FIRST_HEAD
    bit a:Side
    bpl Read
    lda #SENSE_SECOND_HEAD

    ;; Reads the line, which selects the head.
    Read:
    jsr SenseLine
.if ROM_VERSION = 3
    lda Iwm::ReadMode
.else
    lda Iwm::DataLatch
.endif
    lda Iwm::DataLatch
    rts
.endproc

;; Reads the data field after an address field, through its hook: normally <ReadDataDefault>.
.proc ReadDataField
    jml ReadDataHook
.endproc

;; Reads a data field into the nibble lanes, whose bytes are not yet in the order of the block: each group of four
;; nibbles is three bytes' high bits and the low six of each. In ROM 03, `DirectRead` sends this to `ReadDataDirect`.
;; In: FieldSector = the sector of the address field
;; Out: carry = set for an error: no mark or another sector, without a bit in <DiskErrors>; or <DISK_ERROR_BAD_CHECKSUM>
;;   or <DISK_ERROR_BAD_EPILOGUE>
.proc ReadDataDefault
    stz Checksum2
    stz Checksum1
    stz Checksum0
.if ROM_VERSION = 3
    bit a:DirectRead
    bpl StartSearch
    jmp ReadDataDirect

    ;; Looks for the mark.
    StartSearch:
.endif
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
    cmp a:FieldSector
    beq Start

    ;; No mark, or another sector.
    NoField:
    jmp Failed

    ;; Reads the first group, from its high bits.
    Start:
    ldy #LAST_GROUP
    jmp NextGroup

    ;; The third byte of a group.
    NextByte3:
    ldx Iwm::DataLatch
    bpl NextByte3
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits3,x
    eor Checksum1
    sta a:NibbleLane3 + 1,y
    adc Checksum0
    sta Checksum0

    ;; The high bits of a group.
    NextGroup:
    ldx Iwm::DataLatch
    bpl NextGroup
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    sta GroupHighBits
    asl Checksum0
    bcc WaitByte1
    inc Checksum0

    ;; The first byte of a group.
    WaitByte1:
    ldx Iwm::DataLatch
    bpl WaitByte1
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits1,x
    eor Checksum0
    sta a:NibbleLane1,y
    adc Checksum2

    ;; The second byte of a group.
    WaitByte2:
    ldx Iwm::DataLatch
    bpl WaitByte2
    sta Checksum2
    lda l:FIRMWARE_BANK + GcrDecode - FIRST_DISK_BYTE,x
    ldx GroupHighBits
    ora l:FIRMWARE_BANK + GcrHighBits2,x
    eor Checksum2
    sta a:NibbleLane2,y
    adc Checksum1
    sta Checksum1
    dey
    bne NextByte3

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
    clc
    rts

    ;; A checksum is wrong.
    BadChecksum:
    lda #DISK_ERROR_BAD_CHECKSUM
    bne KeepError

    ;; The field ends another way.
    BadEnd:
    lda #DISK_ERROR_BAD_EPILOGUE

    ;; Keeps the error.
    KeepError:
    ora a:DiskErrors
    sta a:DiskErrors

    ;; The field did not read.
    Failed:
    sec
    rts
.endproc

.if ROM_VERSION = 3
    ; Not used.
    .res 87, $FF

.include "DirectReads.asm"
.endif

;; Takes a block from the buffer into the nibble lanes, each byte exclusive-ORed with a checksum that the bytes before
;; it make. It also works out the first group's high bits.
;; In: X = the first group: <LAST_GROUP> for a block with its tags, <LAST_DATA_GROUP> for one without
;; In: Y = 0
;; In: BufferPointer = the block
;; Out: Checksum0, Checksum1, Checksum2 = the checksums, and ChecksumHighBits = the high bits of the three
;; Out: Nibble0, Nibble1, Nibble2 = the first group's bytes, and B = their high bits
.proc Nibblize
    rep #%00010000
    .i16
    stz Checksum2
    stz Checksum1
    stz Checksum0
    bra NextGroup

    ;; The third byte of a group, which is the one after its first two.
    NextByte3:
    lda [BufferPointer],y
    adc Checksum0
    sta Checksum0
    lda [BufferPointer],y
    eor Checksum1
    sta a:NibbleLane3 + 1,x
    iny

    ;; The first two bytes of a group.
    NextGroup:
    asl Checksum0
    bcc Byte1
    inc Checksum0

    ;; The first byte.
    Byte1:
    lda [BufferPointer],y
    adc Checksum2
    sta Checksum2
    lda [BufferPointer],y
    eor Checksum0
    sta a:NibbleLane1,x
    iny
    lda [BufferPointer],y
    adc Checksum1
    sta Checksum1
    lda [BufferPointer],y
    eor Checksum2
    sta a:NibbleLane2,x
    iny
    dex
    bne NextByte3
    sep #%00010000

    ; The high bits of the three checksums, in the order of a group's first nibble.
    .i8
    lda Checksum0
    lsr a
    lsr a
    eor Checksum1
    and #%00111111
    eor Checksum1
    lsr a
    lsr a
    eor Checksum2
    and #%00111111
    eor Checksum2
    lsr a
    lsr a
    sta ChecksumHighBits

    ; The high bits of the first group's three bytes go to B, two at a time.
    lda #0
    xba
    lda a:NibbleLane1 + LAST_GROUP
    sta Nibble0
    rep #%00100000
    .a16
    asl a
    asl a
    sep #%00100000
    .a8
    lda a:NibbleLane2 + LAST_GROUP
    sta Nibble1
    rep #%00100000
    .a16
    asl a
    asl a
    sep #%00100000
    .a8
    lda a:NibbleLane3 + LAST_GROUP
    sta Nibble2
    rep #%00100000
    .a16
    asl a
    asl a
    sep #%00100000
    .a8
    rts
.endproc

;; Writes the data field after an address field, through its hook: normally <WriteDataDefault>.
.proc WriteData
    jml WriteDataHook
.endproc

;; Writes a data field from the nibble lanes: sync bytes, the mark, the sector, 175 groups of four nibbles but for the
;; last one's fourth, the checksums and the end.
;; In: FieldSector = the sector of the address field
;; In: B = as <Nibblize> left it, with <Nibble0> to <Nibble2> and <Checksum0> to <ChecksumHighBits>
.proc WriteDataDefault
    bit Iwm::LoadLatch
    lda #$FF
    sta Iwm::WriteMode
    ldy #DATA_LEAD_SIZE - 1

    ;; The next byte of the sync bytes and the mark.
    NextMark:
    lda a:DataMark,y

    ;; Waits for the IWM.
    WaitMark:
    bit Iwm::DataLatch
    bpl WaitMark
    sta Iwm::LoadLatch
    dey
    bpl NextMark
    ldx a:FieldSector
    lda l:FIRMWARE_BANK + GcrEncode,x
    ora #$80

    ;; The sector's number.
    WaitSector:
    bit Iwm::DataLatch
    bpl WaitSector
    sta Iwm::LoadLatch
    ldy #LAST_GROUP - 1
    bra NextGroup

    ;; The fourth nibble of a group, while the next group's high bits gather in B.
    NextByte3:
    ldx Nibble2
    lda a:NibbleLane3 + 1,y
    sta Nibble2
    rep #%00100000
    .a16
    asl a
    asl a
    sep #%00100000
    .a8
    lda l:FIRMWARE_BANK + GcrEncode,x

    ;; Waits for the IWM.
    WaitByte3:
    bit Iwm::DataLatch
    bpl WaitByte3
    sta Iwm::LoadLatch

    ;; The nibble of a group's high bits.
    NextGroup:
    xba
    tax
    lda l:FIRMWARE_BANK + GcrEncode,x

    ;; Waits for the IWM.
    WaitHighBits:
    bit Iwm::DataLatch
    bpl WaitHighBits
    sta Iwm::LoadLatch
    ldx Nibble0
    lda a:NibbleLane1,y
    sta Nibble0
    rep #%00100000
    .a16
    asl a
    asl a
    sep #%00100000
    .a8
    lda l:FIRMWARE_BANK + GcrEncode,x

    ;; Waits for the IWM.
    WaitByte1:
    bit Iwm::DataLatch
    bpl WaitByte1
    sta Iwm::LoadLatch
    ldx Nibble1
    lda a:NibbleLane2,y
    sta Nibble1
    rep #%00100000
    .a16
    asl a
    asl a
    sep #%00100000
    .a8
    lda l:FIRMWARE_BANK + GcrEncode,x

    ;; Waits for the IWM.
    WaitByte2:
    bit Iwm::DataLatch
    bpl WaitByte2
    sta Iwm::LoadLatch
    dey
    cpy #$FF
    bne NextByte3
    ldy #3

    ;; The next checksum, from <ChecksumHighBits> down.
    NextChecksum:
    tyx
    lda Checksum0,x
    and #SIX_BITS
    tax
    lda l:FIRMWARE_BANK + GcrEncode,x

    ;; Waits for the IWM.
    WaitChecksum:
    bit Iwm::DataLatch
    bpl WaitChecksum
    sta Iwm::LoadLatch
    dey
    bpl NextChecksum
    ldy #EPILOGUE_SIZE - 1

    ;; The next nibble of the end.
    NextEnd:
    lda a:Epilogue,y

    ;; Waits for the IWM.
    WaitEnd:
    bit Iwm::DataLatch
    bpl WaitEnd
    sta Iwm::LoadLatch
    dey
    bpl NextEnd

    ;; Waits until the IWM has written everything.
    WaitWritten:
    bit Iwm::DataLatch
    bvs WaitWritten
    bit Iwm::ReadMode
    rts
.endproc

.if ROM_VERSION = 3
;; Puts the block in the nibble lanes into the buffer, last byte first, without its tags when <TaggedBlocks> is 0.
;; Out: X, Y = the count of its bytes less 1, low byte first
.proc StoreBlock
    php
    xce
    php
    clc
    xce
    rep #%00010000
    .i16
    sep #%00100000

    ; Group 1 is the last, and has two bytes.
    ldx #1
    ldy #BLOCK_SIZE - 1
    phy
    lda a:TaggedBlocks
    beq LastOfBlock
    ply
    ldy #TAGGED_BLOCK_SIZE - 1
    phy
    bra LastOfTagged

    ;; The next group's three bytes, for a block with its tags.
    NextOfTagged:
    lda a:NibbleLane3,x
    sta [BufferPointer],y
    dey
    bmi Done

    ;; The last group starts here.
    LastOfTagged:
    lda a:NibbleLane2,x
    sta [BufferPointer],y
    dey
    bmi Done
    lda a:NibbleLane1,x
    sta [BufferPointer],y
    inx
    dey
    bpl NextOfTagged
    bra Done

    ;; The next group's three bytes, for a block without them.
    NextOfBlock:
    lda a:NibbleLane3,x
    sta [BufferPointer],y
    dey

    ;; The last group starts here.
    LastOfBlock:
    lda a:NibbleLane2,x
    sta [BufferPointer],y
    dey
    lda a:NibbleLane1,x
    sta [BufferPointer],y
    inx
    dey
    bpl NextOfBlock

    ;; Gives the count less 1, which is on the stack, and goes back to the mode it was in.
    Done:
    pla
    xba
    pla
    plp
    .i8
    xce
    plp
    tay
    xba
    tax
    rts
.endproc
.else
;; Puts the block in the nibble lanes into the buffer, without its tags when `TaggedBlocks` is 0, or in ROM 00 when
;; <Command> is below 8.
;; Out: X, Y = the count of its bytes, low byte first
.proc StoreBlock
    php
    xce
    php
    clc
    xce
    rep #%00010000
    .i16
    sep #%00100000
    ldy #0
    ldx #LAST_DATA_GROUP
.if ROM_VERSION = 0
    lda Command
    cmp #COMMAND_READ
    bcc NextGroup
.else
    lda a:TaggedBlocks
    beq NextGroup
.endif
    ldx #LAST_GROUP

    ;; The next group's three bytes.
    NextGroup:
    lda a:NibbleLane1,x
    sta [BufferPointer],y
    iny
    jsr IsBlockDone
    bcs Done
    lda a:NibbleLane2,x
    sta [BufferPointer],y
    iny
    jsr IsBlockDone
    bcs Done
    lda a:NibbleLane3,x
    sta [BufferPointer],y
    dex
    iny
    jsr IsBlockDone
    bcc NextGroup

    ;; Gives the count, and goes back to the mode it was in.
    Done:
    phy
    pla
    xba
    pla
    plp
    .i8
    xce
    plp
    tay
    xba
    tax
    rts
.endproc

;; Compares the count of bytes stored with the block's. X and Y have 16 bits.
;; In: Y = the count
;; Out: carry = set at the block's end
.proc IsBlockDone
    .i16
.if ROM_VERSION = 0
    lda Command
    cmp #COMMAND_READ
    bcs WithTags
.else
    lda a:TaggedBlocks
    bne WithTags
.endif
    cpy #BLOCK_SIZE
    bra Return

    ;; The block has its tags.
    WithTags:
    cpy #TAG_SIZE + BLOCK_SIZE

    ;; The carry has the answer.
    Return:
    rts
.endproc
.i8
.endif
