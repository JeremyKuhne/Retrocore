; retrocore: style=strict
;; The packets on the bus ($65BA-$6861).

;; Sends a packet to a device on the bus: waits for its ACK, raises REQ, writes the packet, and waits for ACK to fall.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device was not there (clear for that in ROM 03), or did not take the packet
.proc SendPacket
    jsr PreparePacket
    ldx #IWM_SWITCHES
    ldy #IWM_MODE_BUS
    jsr WriteIwmMode
    jsr UseBankE1
    lda SelectDrive1,x
    lda MotorOn,x
    lda MotorOff,x
    jsr EnableBus
    jsr UseBankE1
    lda SelectDrive1,x
    lda MotorOn,x
.if ROM_VERSION = 3
    ; The looks are at the normal speed. B has the speed register.
    lda l:SpeedRegister
    xba
    and #<(~SPEED_FAST)
    sta l:SpeedRegister
    ldy #50
.else
    ldy #140
.endif

    ;; Looks for ACK, up to the count in Y.
    WaitReady:
    lda ReadMode,x
    bmi Ready
    dey
    bne WaitReady
.if ROM_VERSION = 3
    xba
    sta l:SpeedRegister
    xba
    sec

    ; This clears the carry again: the caller then waits for an answer as if a device were there.
    jmp Taken
.else
    sec
    jmp Finish
.endif

    ;; The device is ready: raises REQ, and writes the first sync byte with the switch to writing.
    Ready:
.if ROM_VERSION = 3
    xba
    sta l:SpeedRegister
.endif
    lda Phase0On,x
    ldy #PACKET_START_SIZE - 1

    ; The first byte goes out as the IWM turns to writing.
    lda #$FF
    sta WriteMode,x

    ;; The bytes that start a packet, last first.
    NextStart:
    lda PacketStart,y

    ;; Waits until the IWM can take the byte.
    WaitStart:
    asl DataLatch,x
    bcc WaitStart
    sta LoadLatch,x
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
    jsr SendChecked
    lda PacketGroups
    ora #$80
    jsr SendChecked
    lda OddBytes
    beq Groups
    ldy #$FF
    lda OddHighBits

    ;; The odd bytes, after the byte of their bits 7.
    NextOdd:
    jsr SendByte
    iny
    lda [PacketPointer],y
    ora #$80
    cpy OddBytes
    bcc NextOdd

    ;; The groups.
    Groups:
    lda PacketGroups
    bne FirstGroup
    jmp Checksum

    ;; Starts with the group that <PreparePacket> made.
    FirstGroup:
    ldy #0

    ;; A group: the byte of its bits 7, and its seven bytes. Each byte that goes out makes room for the same one of the
    ;; next group, whose bit 7 goes to <GroupHighBits>.
    NextGroup:
    lda GroupHighBits
    jsr SendByte
    lda GroupBytes
    ora #$80
    jsr SendByte
    lda [GroupPointer],y
    sta GroupBytes
    asl a
    rol GroupHighBits
    iny
    bne SamePage
    inc GroupPointer + 1
    bra Counted

    ;; Takes the time that the other way takes.
    SamePage:
    pha
    pla

    ;; The 1 is bit 7 of <GroupHighBits> once all seven bits are in: every byte on the bus has it.
    Counted:
    lda #%00000010
    ora GroupHighBits
    sta GroupHighBits
    lda GroupBytes + 1
    ora #$80
    jsr SendByte
    lda [GroupPointer],y
    sta GroupBytes + 1
    asl a
    rol GroupHighBits
    iny
    lda GroupBytes + 2
    ora #$80
    jsr SendByte
    lda [GroupPointer],y
    sta GroupBytes + 2
    asl a
    rol GroupHighBits
    iny
    lda GroupBytes + 3
    ora #$80
    jsr SendByte
    lda [GroupPointer],y
    sta GroupBytes + 3
    asl a
    rol GroupHighBits
    iny
    bne SamePageAgain
    inc GroupPointer + 1
    bra CountedAgain

    ;; Takes the time that the other way takes.
    SamePageAgain:
    pha
    pla

    ;; The last three bytes of the group.
    CountedAgain:
    lda GroupBytes + 4
    ora #$80
    jsr SendByte
    lda [GroupPointer],y
    sta GroupBytes + 4
    asl a
    rol GroupHighBits
    iny
    lda GroupBytes + 5
    ora #$80
    jsr SendByte
    lda [GroupPointer],y
    sta GroupBytes + 5
    asl a
    rol GroupHighBits
    iny
    lda GroupBytes + 6
    ora #$80
    jsr SendByte
    lda [GroupPointer],y
    sta GroupBytes + 6
    asl a
    rol GroupHighBits
    iny
    dec PacketGroups
    beq Checksum
    jmp NextGroup

    ;; The checksum, four of its bits in each of two bytes, and the end.
    Checksum:
    lda PacketChecksum
    ora #CHECKSUM_FILL
    jsr SendByte
    lda PacketChecksum
    lsr a
    ora #CHECKSUM_FILL
    jsr SendChecked
    lda #PACKET_END
    jsr SendChecked

    ;; Waits until the IWM has written the last byte.
    WaitEmpty:
    lda DataLatch,x
    and #IWM_WRITING
    bne WaitEmpty
    sta LoadLatch,x
.if ROM_VERSION = 3
    ldy #10

    ; The looks are at the normal speed. B has the speed register.
    lda l:SpeedRegister
    xba
    and #<(~SPEED_FAST)
    sta l:SpeedRegister

    ;; Up to 9 looks for ACK to fall.
    WaitTaken:
    dey
    beq NotTaken
    lda ReadMode,x
    bmi WaitTaken
    xba
    sta l:SpeedRegister
    bra Taken

    ;; ACK did not fall.
    NotTaken:
    xba
    sta l:SpeedRegister
.else
    ldy #28

    ;; Up to 27 looks for ACK to fall.
    WaitTaken:
    dey
    bne LookTaken
.endif
    lda #1

    ;; The device did not take the packet, or did not send one.
    Fail:
    ldx #IWM_SWITCHES
    sec
.if ROM_VERSION = 3
    bra Finish

    ;; The device took it.
    Taken:
    clc
.else
    bcs Finish

    ;; Looks at ACK.
    LookTaken:
    lda ReadMode,x
    bmi WaitTaken
    clc
.endif

    ;; Lowers REQ, and goes back to reading.
    Finish:
    lda Phase0Off,x
    lda DataLatch,x
    phk
    plb
    rts
.endproc

;; Waits a few cycles. Nothing calls this.
.proc UnusedDelay
    jsr Short
    nop
    nop

    ;; The end of both waits.
    Short:
    nop
    rts
.endproc

;; No packet came: ends <ReceivePacket> with REQ low and the carry set.
.proc NoPacket
    jmp SendPacket::Fail
.endproc

;; Writes a byte to the bus once the IWM can take it, without the checksum.
;; In: A = the byte, X = <IWM_SWITCHES>
;; Keeps: A, X, Y
.proc SendByte
    asl DataLatch,x
    bcc SendByte
    sta LoadLatch,x
    rts
.endproc

;; Receives a packet from the bus: waits for the device's ACK, raises REQ, reads the packet, and lowers REQ once ACK has
;; fallen. After a bad packet REQ stays high. Interrupts are let in while it waits.
;; In: PacketPointer = where the contents go
;; Out: carry = set for an error, with A = <BAD_CHECKSUM> or <NO_PACKET_END>, or without a packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
.proc ReceivePacket
    lda #0
    sta PacketChecksum
    lda PacketPointer
    sta GroupPointer
    lda PacketPointer + 1
    sta GroupPointer + 1
    lda PacketPointer + 2
    sta GroupPointer + 2
    jsr EnableBus
    jsr UseBankE1
    lda LoadLatch,x

    ;; Waits for ACK, as long as it takes.
    WaitDevice:
    lda ReadMode,x
    bmi DeviceReady
    jsr ServeInterrupts
    ldx #IWM_SWITCHES
    bra WaitDevice

    ;; Raises REQ, and looks at up to 255 reads of the latch for the packet's start.
    DeviceReady:
    lda Phase0On,x
    ldy #0

    ;; The next byte.
    FindStart:
    lda l:MEMORY_BANK + DataLatch + IWM_SWITCHES
    dey
    beq NoPacket
    cmp #PACKET_BEGIN
    bne FindStart
    ldy #HEADER_SIZE - 1

    ;; The header, which goes to memory last byte first: the units, the types, the status, and the counts.
    NextHeader:
    jsr ReadByte
    and #%01111111
    pea 0
    plb
    plb
    sta a:PacketGroups,y
    eor #$80
    eor PacketChecksum
    sta PacketChecksum
    dey
    bpl NextHeader
    lda OddBytes
    beq Groups
    clc
    adc PacketPointer
    sta GroupPointer
    lda PacketPointer + 1
    adc #0
    sta GroupPointer + 1
    ldy #0
    jsr ReadByte
    asl a
    sta OddHighBitsLeft

    ;; The odd bytes, after the byte of their bits 7.
    NextOdd:
    jsr ReadByte
    asl OddHighBitsLeft
    bcs StoreOdd
    eor #$80

    ;; Stores the byte.
    StoreOdd:
    sta [PacketPointer],y
    eor PacketChecksum
    sta PacketChecksum
    iny
    cpy OddBytes
    bcc NextOdd

    ;; The groups. <PacketGroups> is kept on the stack, and is back at the end.
    Groups:
    ldy #0
    lda PacketGroups
    pha
    bne NextGroup
    jmp Checksum

    ;; A group: the byte of its bits 7, then the seven, each with its bit 7 taken off by a table when it is 0.
    NextGroup:
    jsr ReadByte
    sta GroupBits
    lsr a
    lsr a
    lsr a
    and #%00001111
    tax
    lda GroupBits
    and #%00000111
    sta GroupBits
    jsr ReadByte
    eor l:TopBit1,x
    sta [GroupPointer],y
    eor PacketChecksum
    sta PacketChecksum
    iny
    bne SecondByte
    inc GroupPointer + 1

    ;; The group's other bytes.
    SecondByte:
    jsr ReadByte
    eor l:TopBit2,x
    sta [GroupPointer],y
    eor PacketChecksum
    sta PacketChecksum
    iny
    jsr ReadByte
    eor l:TopBit3,x
    sta [GroupPointer],y
    eor PacketChecksum
    sta PacketChecksum
    iny
    jsr ReadByte
    eor l:TopBit4,x
    sta [GroupPointer],y
    eor PacketChecksum
    sta PacketChecksum
    iny
    bne FifthByte
    inc GroupPointer + 1

    ;; The last three bytes, by the group's three low bits.
    FifthByte:
    ldx GroupBits
    jsr ReadByte
    eor l:TopBit2,x
    sta [GroupPointer],y
    eor PacketChecksum
    sta PacketChecksum
    iny
    jsr ReadByte
    eor l:TopBit3,x
    sta [GroupPointer],y
    eor PacketChecksum
    sta PacketChecksum
    iny
    jsr ReadByte
    eor l:TopBit4,x
    sta [GroupPointer],y
    eor PacketChecksum
    sta PacketChecksum
    iny
    dec PacketGroups
    beq Checksum
    jmp NextGroup

    ;; The checksum, four of its bits in each of two bytes, and the end.
    Checksum:
    jsr ReadByte
    sta ChecksumBits
    pla
    sta PacketGroups
    jsr ReadByte
    sec
    rol a
    and ChecksumBits
    eor PacketChecksum
    tax
    jsr ReadByte
    cmp #PACKET_END
    bne NoEnd
    txa
    tax
    bne BadChecksum
    jsr UseBankE1
    lda LoadLatch + IWM_SWITCHES

    ;; Waits for ACK to fall.
    WaitRelease:
    lda ReadMode + IWM_SWITCHES
    bmi WaitRelease
    lda Phase0Off + IWM_SWITCHES
    clc

    ;; The data bank is the code's.
    Return:
    phk
    plb
    rts

    ;; The packet's end is not where the counts say.
    NoEnd:
    lda #NO_PACKET_END
    bne Error

    ;; The checksum is wrong.
    BadChecksum:
    lda #BAD_CHECKSUM

    ;; Gives the error in A.
    Error:
    sec
    bra Return
.endproc

;; Reads the next byte from the bus.
;; Out: A = the byte, with bit 7 set
;; Keeps: X, Y
.proc ReadByte
    ; The switches are in bank $E1. The other byte of the word is $FF, the data bank for the return.
    pea (MEMORY_BANK >> 16) | $FF00
    plb

    ;; Waits for a byte.
    Wait:
    lda DataLatch + IWM_SWITCHES
    bpl Wait
    plb
    rts
.endproc
