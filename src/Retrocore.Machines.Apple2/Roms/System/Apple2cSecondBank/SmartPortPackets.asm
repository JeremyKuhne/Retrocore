; retrocore: style=strict
;; The packets on SmartPort's bus, from the second bank's $C886 on in the second ROM ($00) and $C883 in the later ones:
;; sending and receiving them, and the bus's lines.
;;
;; The bus is the disk port, with the drives' phases and enable lines in other uses: phase 0 is REQ, the write-protect
;; line is ACK, and phases 1 and 3 together enable the bus. The Apple IIgs's firmware has the same routines.

.scope SmartPort continued

;; Sends a packet to a device on the bus: waits for its ACK, raises REQ, writes the packet, and waits for ACK to fall.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: X = <SmartPort::DISK_SWITCHES>, carry = set when the device was not there, or did not take the packet
;; Entry:
;;   Fail = lowers REQ and returns with the carry set
.proc SendPacket
    jsr PreparePacket
    jsr EnableBus
    ldy #IWM_MODE_BUS
    jsr WriteIwmMode
    lda SelectDrive2,x
    lda MotorOn,x
    ldy #50

    ;; Looks for ACK, up to the count in Y.
    WaitReady:
    lda ReadMode,x
    bmi Ready
    dey
    bne WaitReady
    sec
    jmp Finish

    ;; The device is ready: raises REQ, and writes the first sync byte with the switch to writing.
    Ready:
    lda Phase0On,x
    ldy #PACKET_START_SIZE - 1
    lda #$FF
    sta WriteMode,x

    ;; The bytes that start a packet, last first.
    NextStart:
    lda PacketStart,y

    ;; Waits until the controller can take the byte.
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
    asl DataLatch,x
    bcc NextOdd
    sta LoadLatch,x
    iny
    lda (PacketPointer),y
    ora #$80
    cpy OddBytes
    bcc NextOdd

    ;; The groups.
    Groups:
    lda PacketGroups
    bne FirstGroup
    jmp Checksum

    ;; Starts with the group that <SmartPort::PreparePacket> made.
    FirstGroup:
    nop
    ldy #0

    ;; A group: the byte of its bits 7, and its seven bytes. Each byte that goes out makes room for the same one of the
    ;; next group, whose bit 7 goes to <SmartPort::GroupHighBits>.
    NextGroup:
    lda GroupHighBits
    sta LoadLatch,x
    lda GroupBytes
    ora #$80
    sty SavedY

    ;; Only the first byte waits. The code after it takes the time that the others need.
    WaitFirst:
    ldy DataLatch,x
    bpl WaitFirst
    sta LoadLatch,x
    ldy SavedY
    lda (GroupPointer),y
    sta GroupBytes
    asl a
    rol GroupHighBits
    iny
    bne SamePage
    inc GroupPointer + 1
    jmp Counted

    ;; Takes the time that the other way takes.
    SamePage:
    pha
    pla

    ;; The 1 is bit 7 of <SmartPort::GroupHighBits> once all seven bits are in: every byte on the bus has it.
    Counted:
    lda #%00000010
    ora GroupHighBits
    sta GroupHighBits
    lda GroupBytes + 1
    ora #$80
    sta LoadLatch,x
    lda (GroupPointer),y
    sta GroupBytes + 1
    asl a
    rol GroupHighBits
    iny
    lda GroupBytes + 2
    ora #$80
    sta LoadLatch,x
    lda (GroupPointer),y
    sta GroupBytes + 2
    asl a
    rol GroupHighBits
    iny
    lda GroupBytes + 3
    ora #$80
    sta LoadLatch,x
    lda (GroupPointer),y
    sta GroupBytes + 3
    asl a
    rol GroupHighBits
    iny
    bne SamePageAgain
    inc GroupPointer + 1
    jmp CountedAgain

    ;; Takes the time that the other way takes.
    SamePageAgain:
    pha
    pla

    ;; The last three bytes of the group.
    CountedAgain:
    lda GroupBytes + 4
    ora #$80
    sta LoadLatch,x
    lda (GroupPointer),y
    sta GroupBytes + 4
    asl a
    rol GroupHighBits
    iny
    lda GroupBytes + 5
    ora #$80
    sta LoadLatch,x
    lda (GroupPointer),y
    sta GroupBytes + 5
    asl a
    rol GroupHighBits
    iny
    lda GroupBytes + 6
    ora #$80
    sta LoadLatch,x
    lda (GroupPointer),y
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

    ;; Waits until the controller can take the byte.
    WaitChecksum:
    ldy DataLatch,x
    bpl WaitChecksum
    sta LoadLatch,x
    lda PacketChecksum
    lsr a
    ora #CHECKSUM_FILL
    jsr SendChecked
    lda #PACKET_END
    jsr SendChecked

    ;; Waits until the controller has written the last byte.
    WaitEmpty:
    lda DataLatch,x
    and #IWM_WRITING
    bne WaitEmpty
    sta LoadLatch,x
    ldy #10

    ;; Up to 9 looks for ACK to fall.
    WaitTaken:
    dey
    bne LookTaken
    lda #1

    ;; The device did not take the packet, or did not send one.
    Fail:
    jsr UseDiskPort
    sec
    bcs Finish

    ;; Looks at ACK.
    LookTaken:
    lda ReadMode,x
    bmi WaitTaken
    clc

    ;; Lowers REQ, and goes back to reading.
    Finish:
    lda Phase0Off,x
    lda DataLatch,x
    rts
.endproc

;; The bytes that start a packet, last first: sync bytes, and <SmartPort::PACKET_BEGIN>.
PacketStart:
    .byte PACKET_BEGIN, $FF, $FC, $F3, $CF, $3F

;; The bytes of <SmartPort::PacketStart>.
PACKET_START_SIZE = * - PacketStart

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

;; No packet came: ends <SmartPort::ReceivePacket> with REQ low and the carry set.
.proc NoPacket
    jmp SendPacket::Fail
.endproc

;; Receives a packet from the bus: waits for the device's ACK, raises REQ, reads the packet, and lowers REQ once ACK has
;; fallen. After a bad packet REQ stays high.
;; In: PacketPointer = where the contents go
;; Out: carry = set for an error, with A = <SmartPort::BAD_CHECKSUM> or <SmartPort::NO_PACKET_END>, or without a packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
.proc ReceivePacket
    lda #0
    sta PacketChecksum
    lda PacketPointer
    sta GroupPointer
    lda PacketPointer + 1
    sta GroupPointer + 1
    jsr EnableBus
    lda LoadLatch,x

    ;; Waits for ACK, as long as it takes.
    WaitDevice:
    lda ReadMode,x
    bpl WaitDevice

    ; Raises REQ, and looks at up to 30 bytes for the packet's start.
    lda Phase0On,x
    ldy #30

    ;; The next byte.
    FindStart:
    lda DataLatch,x
    bpl FindStart
    dey
    bmi NoPacket
    cmp #PACKET_BEGIN
    bne FindStart
    ldy #HEADER_SIZE - 1

    ;; The header, which goes to memory last byte first: the units, the types, the status, and the counts.
    NextHeader:
    lda DataLatch,x
    bpl NextHeader
    and #%01111111
    sta PacketGroups,y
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

    ;; Waits for the byte of the odd bytes' bits 7.
    WaitHighBits:
    lda DataLatch,x
    bpl WaitHighBits
    asl a
    sta OddHighBitsLeft

    ;; The odd bytes, which count for the checksum only later.
    NextOdd:
    lda DataLatch,x
    bpl NextOdd
    asl OddHighBitsLeft
    bcs StoreOdd
    eor #$80

    ;; Stores the byte.
    StoreOdd:
    sta (PacketPointer),y
    iny
    cpy OddBytes
    bcc NextOdd

    ;; The groups.
    Groups:
    jmp ReceiveGroups
.endproc

;; Writes a 0, as $80, to the bus, with the checksum. Falls into <SmartPort::SendChecked>.
;; In: X = <SmartPort::DISK_SWITCHES>
;; Keeps: X
.proc SendZero
    lda #$80
.endproc

;; Writes a byte to the bus once the controller can take it, and adds it to the checksum.
;; In: A = the byte with bit 7 set, X = <SmartPort::DISK_SWITCHES>
;; Keeps: X
.proc SendChecked
    ldy DataLatch,x
    bpl SendChecked
    sta LoadLatch,x
    eor PacketChecksum
    sta PacketChecksum
    rts
.endproc

;; Resets the devices on the bus, which lose their units: phases 0 and 2 on for 80 ms, then none for 10 ms.
;; Out: X = 0, Y = 0
.proc ResetBus
    jsr IdleBus
    lda Phase0On,x
    lda Phase2On,x
    ldy #80
    jsr WaitMilliseconds
    jsr IdleBus

    ; The devices have 10 ms to start.
    ldy #10
    ; Falls into WaitMilliseconds.
.endproc

;; Waits.
;; In: Y = the milliseconds
;; Out: X = 0, Y = 0
;; Keeps: A
.proc WaitMilliseconds
    jsr WaitMillisecond
    dey
    bne WaitMilliseconds
    rts
.endproc

;; Waits about a millisecond.
;; Out: X = 0
;; Keeps: A, Y
.proc WaitMillisecond
    ldx #200

    ;; 5 cycles, 200 times.
    Turn:
    dex
    bne Turn
    rts
.endproc

;; Enables the bus: turns phases 1 and 3 on.
;; Out: X = <SmartPort::DISK_SWITCHES>
;; Keeps: Y
.proc EnableBus
    jsr UseDiskPort
    lda Phase1On,x
    lda Phase3On,x
    rts
.endproc

;; Turns the four phases off: the bus is not enabled, and REQ is low.
;; Out: X = <SmartPort::DISK_SWITCHES>
;; Keeps: Y
.proc IdleBus
    jsr UseDiskPort
    lda Phase0Off,x
    lda Phase1Off,x
    lda Phase2Off,x
    lda Phase3Off,x
    rts
.endproc

;; Sets X for the disk port's switches.
;; Out: X = <SmartPort::DISK_SWITCHES>
;; Keeps: A, Y, carry
.proc UseDiskPort
    ldx #DISK_SWITCHES
    rts
.endproc

;; What clears bit 7 of a group's first byte when it is 0: indexed by bits 3-6 of the byte with the group's bits 7.
TopBit1:
    .repeat 16, bits
    .byte (~bits & %1000) << 4
    .endrepeat

;; <SmartPort::TopBit1> for the second byte, and with bits 0-2 for the fifth.
TopBit2:
    .repeat 16, bits
    .byte (~bits & %0100) << 5
    .endrepeat

;; <SmartPort::TopBit1> for the third byte, and with bits 0-2 for the sixth.
TopBit3:
    .repeat 16, bits
    .byte (~bits & %0010) << 6
    .endrepeat

;; <SmartPort::TopBit1> for the fourth byte, and with bits 0-2 for the seventh.
TopBit4:
    .repeat 16, bits
    .byte (~bits & %0001) << 7
    .endrepeat

;; Sends the contents of a write or of a control list, in up to <SmartPort::SEND_TRIES> tries. When none succeeds, finds
;; the bus's devices again.
;;
;; When the last device answers well after that, the carry is clear as if the device had taken the contents.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = clear when the device took it, or when it did not but <SmartPort::FindDevices> ended without an error
;; Entry:
;;   Return = the return
.proc SendData
    ; Not used: SendWithTries sets its own count.
    lda #5
    ldy #0
    jsr SendWithTries
    bcc Return
    lda #$80
    jsr FindDevices

    ;; The device took it, or its bus was reset.
    Return:
    rts
.endproc

;; Sends a command packet, in up to <SmartPort::SEND_TRIES> tries. When none succeeds, finds the bus's devices again and
;; falls into <SmartPort::SendWithTries> for as many more, which go to the unit that <SmartPort::FindDevices> left in
;; <SmartPort::Unit>: the last device's, or 0 when none answered.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
.proc SendCommand
    jsr SendWithTries
    bcc SendData::Return
    lda #$80
    jsr FindDevices

    ; The size, whose place FindDevices used.
    lda SavedSize
    sta PacketSize
    lda SavedSizeHigh
    sta PacketSize + 1
    ; Falls into SendWithTries.
.endproc

;; Sends a packet, in up to <SmartPort::SEND_TRIES> tries.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
.proc SendWithTries
    lda #<SEND_TRIES
    ldy #>SEND_TRIES
    ldx Port
    sta TriesLeft,x
    tya
    sta ReturnedError,x

    ;; A try. The packet's size is kept aside, since sending uses its place.
    NextTry:
    lda PacketSize
    sta SavedSize
    lda PacketSize + 1
    sta SavedSizeHigh
    jsr SendPacket
    lda SavedSize
    sta PacketSize
    lda SavedSizeHigh
    sta PacketSize + 1
    bcc Return
    ldx Port
    dec TriesLeft,x
    bne NextTry
    dec ReturnedError,x
    bpl NextTry

    ;; The device took it, or no try is left.
    Return:
    rts
.endproc

;; Receives a packet, in up to <SmartPort::RECEIVE_TRIES> tries.
;; In: PacketPointer = where the contents go
;; Out: carry = set without a good packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
.proc ReceiveWithTries
    ldy Port
    lda #RECEIVE_TRIES
    sta TriesLeft,y

    ;; A try.
    NextTry:
    jsr ReceivePacket
    bcc Return
    ldy #1
    jsr WaitMilliseconds

    ; Lowers REQ, which a bad packet leaves high.
    jsr SendPacket::Fail
    ldx Port
    dec TriesLeft,x
    bne NextTry

    ;; A packet came, or no try is left.
    Return:
    rts
.endproc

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

;; Works out what <SmartPort::SendPacket> needs of a packet before the first byte goes out: its groups and odd bytes,
;; its checksum, and the bits 7 of the odd bytes and of the first group.
;;
;; The size is divided by seven with tables: the high byte gives the first quotient and remainder, and each bit of the
;; low byte from bit 7 to bit 3 adds its own. Its three low bits are a remainder already.
;;
;; The second ROM ($00) leaves a carry out of the address of the whole pages' second half. For 256 to 511
;; bytes, when that half is in the next page, the checksum is of other bytes, and the device refuses the packet.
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
    .if ROM_VERSION != 0
    bcc Divide
    inc GroupPointer + 1
    .endif

    ;; Divides the size by seven.
    Divide:
    lda PageQuotients,x
    sta PacketGroups
    lda PageRemainders,x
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
    lda BitRemainders,x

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
    lda BitQuotients,x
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

    ;; The bytes after them. The byte past the last one is there twice, which takes it out again.
    SumRest:
    ldy PacketSize
    beq CollectOdd
    eor (PacketPointer),y

    ;; The next byte.
    NextByte:
    eor (PacketPointer),y
    dey
    bne NextByte
    eor (PacketPointer),y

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

    ;; The first group: its bytes, and their bits 7.
    NextGroupByte:
    sec
    lda (GroupPointer),y
    sta GroupBytes,y
    bmi AddBit
    clc

    ;; Adds the bit.
    AddBit:
    ror GroupHighBits
    dey
    bpl NextGroupByte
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

;; Turns the drive's motor line off, and writes the controller's mode until it has it.
;; In: X = <SmartPort::DISK_SWITCHES>, Y = the mode
;; Keeps: X, Y
.proc WriteIwmMode
    lda MotorOff,x
    lda LoadLatch,x
    jmp Check

    ;; Writes the mode.
    Write:
    tya
    sta WriteMode,x

    ;; Reads the mode back, in the status register's low bits.
    Check:
    tya
    eor ReadMode,x
    and #IWM_MODE_BITS
    bne Write
    rts
.endproc

;; Waits until the drive's motor line is off, and then about 700 microseconds more, for a program that used a drive just
;; before.
;; Out: X = <SmartPort::DISK_SWITCHES>
;; Keeps: Y
.proc WaitMotorOff
    jsr UseDiskPort
    lda ReadMode,x
    lda LoadLatch,x

    ;; The controller turns the motor off about a second after it is told to.
    Wait:
    lda ReadMode,x
    and #IWM_MOTOR_ON
    bne Wait
    lda DataLatch,x
    phy
    ldy #140

    ;; 5 cycles, 140 times.
    Turn:
    dey
    bne Turn
    ply
    rts
.endproc

;; Gives the size of the packet that came, 7 * <SmartPort::PacketGroups> + <SmartPort::OddBytes>.
;; Out: A = the low byte, Y = the high byte
.proc GetPacketSize
    lda PacketGroups
    tay
    ldx #0
    stx PacketGroups
    ldx #3

    ;; The groups times 8, with the high byte in <SmartPort::PacketGroups>.
    NextShift:
    asl a
    rol PacketGroups
    dex
    bne NextShift
    clc
    adc OddBytes
    bcc Subtract
    inc PacketGroups

    ;; Takes one <SmartPort::PacketGroups> away, which leaves 7 times it.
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

;; Receives a packet's groups and its end, for <SmartPort::ReceivePacket>, in the time that the bytes come in.
;; In: PacketGroups = the count of groups, GroupPointer = where they go
;; Out: carry = set for an error, with A = <SmartPort::BAD_CHECKSUM> or <SmartPort::NO_PACKET_END>
;; Out: PacketGroups = as it was
.proc ReceiveGroups
    ldy #0

    ; The count comes back from the stack at the end.
    lda PacketGroups
    pha
    bne NextGroup
    jmp Checksum

    ;; A group: the byte of its bits 7, then the seven, each with its bit 7 taken off by a table when it is 0.
    NextGroup:
    lda DataLatch + DISK_SWITCHES
    bpl NextGroup
    sta GroupBits
    lsr a
    lsr a
    lsr a
    and #%00001111
    tax
    lda GroupBits
    and #%00000111
    sta GroupBits

    ;; The first byte.
    FirstByte:
    lda DataLatch + DISK_SWITCHES
    bpl FirstByte
    eor TopBit1,x
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny
    bne SecondByte
    inc GroupPointer + 1

    ;; The second byte.
    SecondByte:
    lda DataLatch + DISK_SWITCHES
    bpl SecondByte
    eor TopBit2,x
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny

    ;; The third byte.
    ThirdByte:
    lda DataLatch + DISK_SWITCHES
    bpl ThirdByte
    eor TopBit3,x
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny

    ;; The fourth byte.
    FourthByte:
    lda DataLatch + DISK_SWITCHES
    bpl FourthByte
    eor TopBit4,x
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny
    bne LowBits
    inc GroupPointer + 1

    ;; The last three bytes, by the group's three low bits.
    LowBits:
    ldx GroupBits

    ;; The fifth byte.
    FifthByte:
    lda DataLatch + DISK_SWITCHES
    bpl FifthByte
    eor TopBit2,x
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny

    ;; The sixth byte.
    SixthByte:
    lda DataLatch + DISK_SWITCHES
    bpl SixthByte
    eor TopBit3,x
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny

    ;; The seventh byte.
    SeventhByte:
    lda DataLatch + DISK_SWITCHES
    bpl SeventhByte
    eor TopBit4,x
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny
    dec PacketGroups
    beq Checksum
    jmp NextGroup

    ;; The checksum, four of its bits in each of two bytes.
    Checksum:
    lda DataLatch + DISK_SWITCHES
    bpl Checksum
    sta ChecksumBits
    pla
    sta PacketGroups

    ;; The checksum's second byte.
    WaitSecond:
    lda DataLatch + DISK_SWITCHES
    bpl WaitSecond
    sec
    rol a
    and ChecksumBits
    eor PacketChecksum

    ;; The packet's end.
    WaitEnd:
    ldy DataLatch + DISK_SWITCHES
    bpl WaitEnd
    cpy #PACKET_END
    bne NoEnd

    ; The odd bytes, which the checksum still lacks.
    ldx OddBytes
    beq CheckTotal
    ldy #0

    ;; The next odd byte.
    NextOdd:
    eor (PacketPointer),y
    iny
    dex
    bne NextOdd

    ;; What is left is 0 for a good packet.
    CheckTotal:
    tax
    bne BadChecksum
    lda LoadLatch + DISK_SWITCHES

    ;; Waits for ACK to fall.
    WaitRelease:
    lda ReadMode + DISK_SWITCHES
    bmi WaitRelease
    lda Phase0Off + DISK_SWITCHES
    clc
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
    rts
.endproc

.endscope
