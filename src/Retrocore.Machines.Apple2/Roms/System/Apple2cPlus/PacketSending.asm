; retrocore: style=strict
;; Sending packets on SmartPort's bus in the IIc Plus, $C880-$CA09: what has to be below $D000, as it reads the
;; program's memory, which can be the language card's RAM. The rest of the bus's work is in SmartPortBus.asm.
;;
;; It does what SmartPortPackets.asm does in the ROMs before, but for the groups: their bits 7 are collected with a
;; pointer that is one group ahead.

.scope SmartPort continued

;; Writes a 0, as $80, to the bus, with the checksum. Falls into <SmartPort::SendChecked>.
;; Keeps: X, Y
.proc SendZero
    lda #$80
.endproc

;; Writes a byte to the bus once the controller can take it, and adds it to the checksum.
;; In: A = the byte with bit 7 set
;; Keeps: X, Y
.proc SendChecked
    bit Iwm::DataLatch
    bpl SendChecked
    sta Iwm::LoadLatch
    eor PacketChecksum
    sta PacketChecksum
    rts
.endproc

;; The bytes that start a packet, last first: sync bytes, and <SmartPort::PACKET_BEGIN>.
PacketStart:
    .byte PACKET_BEGIN, $FF, $FC, $F3, $CF, $3F

;; The bytes of <SmartPort::PacketStart>.
PACKET_START_SIZE = * - PacketStart

    ; Unused.
    .byte 0

;; Writes a packet to a device that has raised ACK, and waits for ACK to fall: the rest of <SmartPort::SendPacket>.
;; In: PacketPointer = the contents, Unit = the unit, PacketType = the packet's type
;; In: PacketGroups, OddBytes, PacketChecksum, OddHighBits, GroupHighBits, GroupIndex, GroupPointer = what
;;     <SmartPort::PreparePacket> gave
;; Out: carry = set when the device did not take the packet
;; Entry:
;;   Fail = lowers REQ and returns with the carry set
.proc SendWhenReady
    ; Raises REQ, and writes the first sync byte with the switch to writing.
    jsr ReadProgramMemory
    lda Iwm::Phase0On
    ldy #PACKET_START_SIZE - 1
    lda #$FF
    sta Iwm::WriteMode

    ;; The bytes that start a packet, last first.
    NextStart:
    lda PacketStart,y

    ;; Waits until the controller can take the byte.
    WaitStart:
    bit Iwm::DataLatch
    bpl WaitStart
    sta Iwm::LoadLatch
    dey
    bpl NextStart

    ; The header: to the unit, from unit 0, the packet's type, no auxiliary type, no status, and the counts.
    lda Unit
    ora #$80
    jsr SendChecked
    jsr SendZero
    lda PacketType
    jsr SendChecked
    jsr SendZero
    jsr SendZero
    lda OddBytes
    ora #$80
    ldx #$FD
    jsr SendChecked
    lda PacketGroups
    ora #$80

    ;; The count of groups goes out here, to save the time of a call.
    WaitGroupCount:
    bit Iwm::DataLatch
    bpl WaitGroupCount
    sta Iwm::LoadLatch
    eor PacketChecksum
    sta PacketChecksum
    lda OddBytes
    beq Groups
    ldy #$FF
    lda OddHighBits

    ;; The odd bytes, after the byte of their bits 7.
    NextOdd:
    bit Iwm::DataLatch
    bpl NextOdd
    sta Iwm::LoadLatch
    iny
    cpy OddBytes
    beq Groups
    lda (PacketPointer),y
    ora #$80
    bmi NextOdd

    ;; The groups. The pointers are to the start of a page and seven bytes on, and Y goes through the page.
    Groups:
    lda PacketGroups
    beq Checksum
    ldy GroupIndex

    ;; A group: the byte of its bits 7, and its seven bytes. X starts the next group's bits 7: it is $FD, so six 1 bits
    ;; go out of the way, and the 0 after them leaves the carry clear only when the seventh bit has come in.
    NextGroup:
    lda GroupHighBits
    stx GroupHighBits

    ;; Only the byte of bits 7 waits. The code after it takes the time that the others need.
    WaitGroup:
    bit Iwm::DataLatch
    bpl WaitGroup

    ;; Writes the byte that is ready, then gets the next one and the bit 7 of the byte seven further on.
    NextByte:
    sta Iwm::LoadLatch
    lda (NextGroupPointer),y
    asl a
    rol GroupHighBits
    lda #$80
    ora (GroupPointer),y
    iny
    beq NextPage
    bcc LastByte
    bne NextByte

    ;; The next byte is in another page.
    NextPage:
    sta Iwm::LoadLatch
    inc NextGroupPointer + 1
    inc GroupPointer + 1
    bcc GroupDone
    lda (NextGroupPointer),y
    asl a
    rol GroupHighBits
    lda #$80
    ora (GroupPointer),y
    sta Iwm::LoadLatch
    iny
    bcc GroupDone
    lda (NextGroupPointer),y
    asl a
    rol GroupHighBits
    lda #$80
    ora (GroupPointer),y
    iny

    ;; Goes on with the group, or writes its last byte.
    LastByte:
    bcs NextByte
    sta Iwm::LoadLatch

    ;; The group is done. After a new page its last byte is out already.
    GroupDone:
    dec PacketGroups
    bne NextGroup

    ;; The checksum, four of its bits in each of two bytes, and the end.
    Checksum:
    lda PacketChecksum
    ora #CHECKSUM_FILL

    ;; Waits until the controller can take the byte.
    WaitChecksum:
    bit Iwm::DataLatch
    bpl WaitChecksum
    sta Iwm::LoadLatch
    lda PacketChecksum
    lsr a
    ora #CHECKSUM_FILL
    jsr SendChecked
    lda #PACKET_END
    jsr SendChecked

    ;; Waits until the controller has written the last byte.
    WaitEmpty:
    lda Iwm::DataLatch
    and #IWM_WRITING
    bne WaitEmpty
    sta Iwm::LoadLatch
    ldy #10

    ;; Up to 9 looks for ACK to fall.
    WaitTaken:
    dey
    bne LookTaken
    lda #1

    ;; The device did not take the packet, or did not send one.
    Fail:
    sec
    bcs Finish

    ;; Looks at ACK.
    LookTaken:
    lda Iwm::ReadMode
    bmi WaitTaken
    clc

    ;; Lowers REQ, goes back to reading, and reads the ROM again.
    Finish:
    lda Iwm::Phase0Off
    lda Iwm::DataLatch
    jsr ReadRom
    rts
.endproc

;; Adds the odd bytes of a packet that came to its checksum.
;; In: A = the checksum, X = <SmartPort::OddBytes>, PacketPointer = the contents
;; Out: A = the checksum
.proc AddOddBytes
    pha
    jsr ReadProgramMemory
    pla
    ldy #0

    ;; The next byte.
    NextByte:
    eor (PacketPointer),y
    iny
    dex
    bne NextByte
    pha
    jsr ReadRom
    pla
    rts
.endproc

;; The last byte of each half of the whole pages, by the count of pages. Nothing reads the first.
PageLastBytes:
    .byte 0, $7F, $FF

;; The rest of <SmartPort::PreparePacket>: works out the checksum of the packet's contents, and the bits 7 of the odd
;; bytes and of the first group.
;; In: PacketPointer = the contents, PacketSize = their size, OddBytes = their count of odd bytes
;; In: GroupPointer = the second half of the whole pages
;; Out: PacketChecksum = the checksum
;; Out: OddHighBits, GroupHighBits = the bits 7, the first byte's in bit 6
;; Out: GroupIndex = the low byte of the first group's address, GroupPointer = the start of its page
;; Out: NextGroupPointer = seven bytes on
.proc PrepareContents
    jsr ReadProgramMemory
    lda PacketPointer + 1
    pha
    lda #0
    ldx PacketSize + 1
    beq SumRest
    ldy PageLastBytes,x

    ;; The next two bytes, one of each half.
    NextPair:
    eor (PacketPointer),y
    eor (GroupPointer),y
    dey
    bne NextPair
    eor (PacketPointer),y
    eor (GroupPointer),y
    cpx #1
    beq OnePage
    inc PacketPointer + 1

    ;; The byte after the last whole page.
    OnePage:
    inc PacketPointer + 1

    ;; The bytes after them. The first and the last are there twice, which takes them out again: the last because it is
    ;; past the end.
    SumRest:
    ldy PacketSize
    beq CollectOdd
    eor (PacketPointer),y

    ;; The next byte, twice until Y is right.
    NextByte:
    eor (PacketPointer),y
    dey
    bne NextByte
    eor (PacketPointer),y

    ;; The odd bytes' bits 7.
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
    lda (PacketPointer),y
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
    ldy #GROUP_SIZE - 1

    ;; The first group's bits 7.
    NextGroupBit:
    lda (GroupPointer),y
    asl a
    ror GroupHighBits
    dey
    bpl NextGroupBit
    sec
    ror GroupHighBits

    ; The pointers for the groups.
    lda GroupPointer
    sta GroupIndex
    lda #0
    sta GroupPointer
    lda #GROUP_SIZE
    sta NextGroupPointer
    lda GroupPointer + 1
    sta NextGroupPointer + 1
.endproc
    ; Falls into ReadRom.

.endscope
