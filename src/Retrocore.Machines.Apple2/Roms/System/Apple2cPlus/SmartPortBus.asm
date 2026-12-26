; retrocore: style=strict
;; SmartPort in the IIc Plus, $EE3C-$F3E4: page zero, the drives' lines, the start from a disk, and the devices on the
;; bus. Most of the bus's routines are those of the earlier ROMs (Apple2cSecondBank/SmartPortPackets.asm).

.scope SmartPort continued

;; Keeps the program's page zero, from <Mig::SavedPage> on, in the last two pages of the MIG's RAM.
.proc SavePageZero
    jsr FindSavedPage

    ;; The next page of the RAM.
    NextPage:
    ldy #Disk35::PAGE_SIZE - 1

    ;; The next byte, last first.
    NextByte:
    dex
    bmi Done
    lda Mig::SavedPage,x
    sta Mig::Ram,y
    dey
    bpl NextByte
    bit Mig::NextPage
    bra NextPage

    ;; All are kept.
    Done:
    rts
.endproc

;; Puts back what <SmartPort::SavePageZero> has kept.
.proc RestorePageZero
    jsr FindSavedPage

    ;; The next page of the RAM.
    NextPage:
    ldy #Disk35::PAGE_SIZE - 1

    ;; The next byte, last first.
    NextByte:
    dex
    bmi Done
    lda Mig::Ram,y
    sta Mig::SavedPage,x
    dey
    bpl NextByte
    bit Mig::NextPage
    bra NextPage

    ;; All are back.
    Done:
    rts
.endproc

;; Goes to the page of the MIG's RAM that has the program's page zero.
;; Out: X = <Mig::SAVED_SIZE>
;; Keeps: A, Y
.proc FindSavedPage
    bit Mig::FirstPage
    ldx #Mig::SAVED_RAM_PAGE - 1

    ;; Goes on a page.
    NextPage:
    bit Mig::NextPage
    dex
    bpl NextPage
    ldx #Mig::SAVED_SIZE
    rts
.endproc

.endscope

.scope Disk35 continued

;; Sets the lines of the 3.5-inch drives.
;; In: A = the lines: bits 0-3 for phases 0-3, bit 4 for the head line, and bit 5 for a pulse on phase 3
;; Keeps: A, X, Y
.proc SetLines
    pha
    phx
    and #%00111111
    ldx #0

    ;; The next phase: carry has its bit.
    NextPhase:
    lsr a
    bcc Clear
    sta Iwm::Phase0On,x
    bra PhaseDone

    ;; Clears it.
    Clear:
    sta Iwm::Phase0Off,x

    ;; Goes on to the next one.
    PhaseDone:
    inx
    inx
    cpx #8
    bne NextPhase
    lsr a
    bcs HeadLine
    bit Mig::Select35
    bra Pulse

    ;; Bit 4 is set.
    HeadLine:
    bit Mig::SelectOther

    ;; Bit 5 performs a register.
    Pulse:
    lsr a
    bcc Return
    sta Iwm::Phase3Off
    sta Iwm::Phase3On
    sta Iwm::Phase3Off

    ;; Returns.
    Return:
    plx
    pla
    rts
.endproc

;; Sets the lines and reads the drive's register.
;; In: A = the lines, as for <Disk35::SetLines>; bit 5 is left out
;; Out: A = the register in bit 7, and negative the same
;; Keeps: X, Y
.proc ReadRegister
    and #<~%00100000
    jsr SetLines
    bit Iwm::LoadLatch
    lda Iwm::ReadMode
    rts
.endproc

;; Not used: selects a drive, as the first part of <Disk35::StartDrive> does. For a drive outside it leaves A and X on
;; the stack, and would not return.
.proc UnusedStartDrive
    pha
    phx
    ldx SmartPort::CalledUnit
    dex
    lda DriveLines,x
    stx Mig::Drive
    tax
    lda Mig::Drive
    beq Inside
    lda Mig::SelectOutside
    lda Iwm::SelectDrive1,x
    bit Iwm::MotorOn
    bra Return

    ;; The drive inside.
    Inside:
    lda Iwm::SelectDrive1,x
    sta Mig::FirstPage
    sta Mig::SelectInside
    bit Iwm::MotorOn
    plx
    pla

    ;; Returns.
    Return:
    rts
.endproc

;; Finds out if there is a drive: register 0 has the direction of the head's steps, which registers 0 and 1 set.
;; Out: A = $80 when there is none, or bits 0-6 of the controller's status
;; Keeps: X, Y
.proc TestDrive
    lda #%00100000
    jsr SetLines
    jsr ReadRegister
    bmi NoDrive
    lda #%00100100
    jsr SetLines
    lda #0
    jsr ReadRegister
    bpl NoDrive
    lda #%00100000
    jsr SetLines
    jsr ReadRegister
    clc
    bpl Return

    ;; There is no drive.
    NoDrive:
    lda #$80

    ;; Returns.
    Return:
    rts
.endproc

.endscope

.scope SmartPort continued

;; Starts from a drive, or resets the drives, for the first bank's `SmartPort::StartFromDisk` and
;; `SmartPort::ResetDrives`.
;; In: carry = set to start; it returns when there is no disk to start from
.proc StartOrReset
    lda #PORT_PAGE
    sta ExpansionRomSlot
    bcs Start
    bit Mig::FirstPage
    lda #<LanguageCardRomWriteBank2
    sta Mig::LanguageCardSwitch

    ; Nothing is at these addresses but this ROM. The MIG's lines are at $CC40, $CC80 and $CCC0.
    sta MIG_LINES_MISTAKEN
    sta MIG_LINES_MISTAKEN + $40
    sta MIG_LINES_MISTAKEN + $80
    jsr SavePageZero
    jsr Disk35::FindDrives
    jsr RestorePageZero
    lda #0
    jsr Disk35::SetIwmMode
    sta Mig::SelectOutside
    sta Mig::SelectOther
    sta Mig::Select35
    rts

    ;; Copies the code that reads the first block, which only runs with the first bank in.
    Start:
    ldy #BOOT_CODE_SIZE - 1

    ;; The next byte.
    NextByte:
    lda BootCode,y
    sta BOOT_AREA,y
    dey
    bpl NextByte
    ldx ExpansionRomSlot
    jsr CallFirstBank
    bit Mig::FirstPage

    ; The disk didn't start. While the scan for a disk is at this port, its second drive gets a try.
    lda StartPointer + 1
    eor ExpansionRomSlot
    bne Return
    lda Mig::UnitKinds + 1
    beq Return
    lda #%10000000
    eor CalledUnit
    sta CalledUnit
    jsr CallFirstBank::Second
    bit Mig::FirstPage

    ;; No disk starts.
    Return:
    rts
.endproc

;; Where <SmartPort::BootCode> runs, and has its text.
BOOT_AREA = $0300

;; Reads block 0 of the drive in a port, and runs it at its second byte. This runs at <SmartPort::BOOT_AREA>.
;; In: X = the port's page
;; Out: A = the error or $FF, carry = set, when the block can't be read or doesn't start
BootCode:
.logicalorg BOOT_AREA
.proc RunBootBlock
    lda #0
    sta Buffer
    sta Parameters
    sta Parameters + 1
    txa
    sta PortEntry + 1
    asl a
    asl a
    asl a
    asl a
    tax
    sta CalledUnit
    lda #COMMAND_READ_BLOCK
    sta Command

    ; Where the block goes, and the port's entry.
    lda #>BOOT_BLOCK
    sta Buffer + 1
    lda #<PRODOS_ENTRY
    sta PortEntry

    ;; Reads the block of <SmartPort::CalledUnit>: the first bank calls this address for the port's second drive.
    Read:
    .assert * = $0320, "The first bank calls the read of the block at $0320."
    jsr CallPort
    bcs Error
    lda BOOT_BLOCK
    cmp #1
    bne NoStart
    lda BOOT_BLOCK + 1
    bne Run

    ;; The block doesn't start.
    NoStart:
    lda #$FF

    ;; There is an error, in A.
    Error:
    sec
    rts

    ;; Runs it, without a way back.
    Run:
    pla
    pla
    ldx CalledUnit
    jmp BOOT_BLOCK + 1

    ;; Calls the port's ProDOS entry.
    CallPort:
    jmp (PortEntry)
.endproc

;; What the first bank shows when no disk starts. It stays in memory, and <SmartPort::ShowNoDisk> copies it too.
NoDiskText:
    .byte Ascii::CR | $80, "UNABLE TO FIND A BOOTABLE DISK ONLINE.", 0

;; The port's ProDOS entry.
PortEntry:
.logicalorg

;; How many bytes <SmartPort::BootCode> has with the first of <SmartPort::PortEntry>.
BOOT_CODE_SIZE = * - BootCode + 1

;; Performs a call to a device on the bus.
;; In: Mig::Drive = the unit, Port5CallKind = the kind of call
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors
.proc BusCall
    jsr Mig::Reset
    clc
    bit Mig::FirstPage
    ldy #5
    sta Mig::SelectOutside
    sta Mig::SelectOther
    jmp DeviceCall
.endproc

;; Ends <SmartPort::BusCall>, with the MIG's first page in.
;; Keeps: A, X, Y, carry
.proc EndBusCall
    bit Mig::FirstPage
    rts
.endproc

;; Resets the devices on the bus, which lose their units: phases 0 and 2 on for 80 ms, then none for 10 ms.
;; Out: X = 0, Y = 0
.proc ResetBus
    jsr IdleBus
    lda Iwm::Phase0On
    lda Iwm::Phase2On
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
;; Keeps: X, Y
.proc EnableBus
    lda Iwm::Phase1On
    lda Iwm::Phase3On
    rts
.endproc

;; Turns the four phases off: the bus is not enabled, and REQ is low.
;; Keeps: X, Y
.proc IdleBus
    lda Iwm::Phase0Off
    lda Iwm::Phase1Off
    lda Iwm::Phase2Off
    lda Iwm::Phase3Off
    rts
.endproc

;; Sends the contents of a write or of a control list, in up to <SmartPort::SEND_TRIES> tries. When none succeeds, finds
;; the bus's devices again.
;;
;; When the last device answers well after that, the carry is clear as if the device had taken the contents.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = clear when the device took it, or when it did not but <SmartPort::FindDevices> ended without an error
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
;; <SmartPort::Unit>.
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

    ;; A try. The packet's size is kept, as <SmartPort::FindDevices> uses its place when the tries are over.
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
    jsr SendWhenReady::Fail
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

;; Works out what <SmartPort::SendPacket> needs of a packet before the first byte goes out. This divides its size by
;; seven, and <SmartPort::PrepareContents> does the rest.
;;
;; The high byte gives the first quotient and remainder, and each bit of the low byte from bit 7 to bit 3 adds its own.
;; Its three low bits are a remainder already.
;; In: PacketPointer = the contents, PacketSize = their size, up to 767
;; Out: PacketGroups, OddBytes = the size divided by seven, PacketChecksum = the checksum of the contents
;; Out: OddHighBits, GroupHighBits, GroupIndex, GroupPointer, NextGroupPointer = as from <SmartPort::PrepareContents>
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
    bmi Contents
    bne NextBit
    tya
    jmp AddRemainder

    ;; Goes on with the contents.
    Contents:
    jmp PrepareContents
.endproc

;; No packet came: ends <SmartPort::ReceivePacket> with REQ low and the carry set.
.proc NoPacket
    jmp SendWhenReady::Fail
.endproc

;; Receives a packet from the bus: waits for the device's ACK, raises REQ, reads the packet, and lowers REQ once ACK has
;; fallen. After a bad packet REQ stays high.
;;
;; The bytes get their bits 7 from a shift each, where the earlier ROMs use tables.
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
    lda Iwm::LoadLatch

    ;; Waits for ACK, as long as it takes.
    WaitDevice:
    lda Iwm::ReadMode
    bpl WaitDevice

    ; Raises REQ, and looks at up to 30 bytes for the packet's start.
    lda Iwm::Phase0On
    ldy #30

    ;; The next byte.
    FindStart:
    lda Iwm::DataLatch
    bpl FindStart
    dey
    bmi NoPacket
    cmp #PACKET_BEGIN
    bne FindStart
    ldy #HEADER_SIZE - 1

    ;; The header, which goes to memory last byte first: the units, the types, the status, and the counts.
    NextHeader:
    lda Iwm::DataLatch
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
    lda Iwm::DataLatch
    bpl WaitHighBits
    asl a
    sta OddHighBitsLeft

    ;; The odd bytes, which count for the checksum only later.
    NextOdd:
    lda Iwm::DataLatch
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

    ;; The groups. Each starts with the byte of its bits 7, and has seven more.
    Groups:
    sec
    ldy #0
    ldx PacketGroups
    bcs NextGroup

    ;; A group's second byte, and its fifth. Carry has its bit 7.
    SecondByte:
    lda Iwm::DataLatch
    bpl SecondByte
    bcs StoreSecond
    and #%01111111

    ;; Its bit 7 is set.
    StoreSecond:
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny
    asl GroupBits

    ;; The third byte, and the sixth.
    ThirdByte:
    lda Iwm::DataLatch
    bpl ThirdByte
    bcs StoreThird
    and #%01111111

    ;; Its bit 7 is set.
    StoreThird:
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny
    asl GroupBits

    ;; The first byte, the fourth and the seventh.
    FirstByte:
    lda Iwm::DataLatch
    bpl FirstByte
    bcs StoreFirst
    and #%01111111

    ;; Its bit 7 is set.
    StoreFirst:
    sta (GroupPointer),y
    eor PacketChecksum
    sta PacketChecksum
    iny
    bne SamePage
    inc GroupPointer + 1

    ;; The group ends when only the 1 that came after its bits is left.
    SamePage:
    asl GroupBits
    bne SecondByte
    dex

    ;; The next group, while there is one.
    NextGroup:
    beq Checksum

    ;; Waits for the byte of its bits 7.
    WaitGroupBits:
    lda Iwm::DataLatch
    bpl WaitGroupBits
    rol a
    asl a
    sta GroupBits
    bne FirstByte

    ;; The checksum, four of its bits in each of two bytes.
    Checksum:
    lda Iwm::DataLatch
    bpl Checksum
    sta GroupBits

    ;; The checksum's second byte.
    WaitSecond:
    lda Iwm::DataLatch
    bpl WaitSecond
    sec
    rol a
    and GroupBits
    eor PacketChecksum

    ;; The packet's end.
    WaitEnd:
    ldy Iwm::DataLatch
    bpl WaitEnd
    cpy #PACKET_END
    bne NoEnd

    ; The odd bytes, which the checksum still lacks.
    ldx OddBytes
    beq CheckTotal
    jsr AddOddBytes

    ;; What is left is 0 for a good packet.
    CheckTotal:
    tax
    bne BadChecksum
    lda Iwm::LoadLatch

    ;; Waits for ACK to fall.
    WaitRelease:
    lda Iwm::ReadMode
    bmi WaitRelease
    lda Iwm::Phase0Off
    clc
    bcc Return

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

    ;; Returns.
    Return:
    rts
.endproc

;; Turns the drive's motor line off, and writes the controller's mode until it has it.
;; In: Y = the mode
;; Keeps: X, Y
.proc WriteIwmMode
    lda Iwm::MotorOff
    lda Iwm::LoadLatch
    jmp Check

    ;; Writes the mode.
    Write:
    sty Iwm::WriteMode

    ;; Reads the mode back, in the status register's low bits.
    Check:
    tya
    eor Iwm::ReadMode
    and #IWM_MODE_BITS
    bne Write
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

;; Sends a packet to a device on the bus: waits for its ACK, raises REQ, writes the packet, and waits for ACK to fall.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device was not there, or did not take the packet
.proc SendPacket
    jsr PreparePacket
    jsr EnableBus
    ldy #IWM_MODE_BUS
    jsr WriteIwmMode
    lda Iwm::SelectDrive1
    lda Iwm::MotorOn
    ldy #50

    ;; Looks for ACK, up to the count in Y.
    WaitReady:
    lda Iwm::ReadMode
    bmi Ready
    dey
    bne WaitReady
    sec
    bit Iwm::Phase0Off
    bit Iwm::DataLatch
    rts

    ;; The device is ready.
    Ready:
    jmp SendWhenReady
.endproc

;; A call to a device on the bus: sends the command and the contents that go with it, and receives the answer.
;; In: Y = the port, 5; Port5CallKind = the kind of call; carry = clear
;; In: Mig::Drive = the unit
;; In: Command, Buffer, Parameters = the command and its parameters
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors
.proc DeviceCall
    php
    sei
    sty Port
    bit Mig::FirstPage
    lda #ERROR_BAD_UNIT
    ldx Mig::Drive
    bmi ToError
    txa
    sta CalledUnit
    ldy Port
    lda Port5CallKind
    bmi CheckUnit
    ldy Command
    lda ParameterCounts,y
    sta Unit
    jmp CheckUnit

    ;; There is an error, in A.
    ToError:
    jmp SetError

    ;; Checks the unit, and makes the command packet: its contents are the 9 bytes from <SmartPort::Command>.
    CheckUnit:
    lda #ERROR_NO_DRIVE
    ldy Port
    ldx DeviceCount,y
    cpx CalledUnit
    bcc ToError
    lda #COMMAND_PACKET_SIZE
    sta PacketSize
    lda #0
    sta PacketSize + 1
    sta PacketPointer + 1
    lda #Command
    sta PacketPointer
    ldx Port
    lda Port5CallKind
    bpl SwapUnit
    ldx Command
    lda CommandCounts,x
    and #<~COMMAND_SENDS
    sta Unit

    ; A block's third byte is 0, and ProDOS's status has the code 0.
    lda #0
    sta Parameters + 2
    lda Command
    bne SwapUnit
    sta Parameters

    ;; The unit and the count change places: the count is the packet's second byte.
    SwapUnit:
    lda Unit
    ldx ParameterCount
    stx Unit
    sta ParameterCount
    lda #TYPE_COMMAND
    sta PacketType
    jsr IdleBus
    jsr SendCommand
    bcs BusError
    lda Buffer
    sta PacketPointer
    lda Buffer + 1
    sta PacketPointer + 1

    ; A command that sends data has it in a second packet.
    ldx Command
    lda CommandCounts,x
    bpl GetAnswer
    cpx #COMMAND_CONTROL
    bne CheckWriteBlock

    ; A control list starts with its size.
    ldy #1
    lda (PacketPointer),y
    tax
    dey
    lda (PacketPointer),y
    pha
    clc
    lda #2
    adc PacketPointer
    sta PacketPointer
    pla
    bcc SetSize
    inc PacketPointer + 1
    jmp SetSize

    ;; `WriteBlock` sends a block.
    CheckWriteBlock:
    cpx #COMMAND_WRITE_BLOCK
    bne OtherSize
    lda #<BLOCK_SIZE
    ldx #>BLOCK_SIZE
    bne SetSize

    ;; `Write` has its size in the list.
    OtherSize:
    ldx Parameters + 1
    lda Parameters

    ;; Sends the contents.
    SetSize:
    stx PacketSize + 1
    sta PacketSize
    lda #TYPE_DATA
    sta PacketType
    jsr SendData
    bcc GetAnswer

    ;; The device does not answer.
    BusError:
    lda #ERROR_BUS
    bne SetError

    ;; The answer goes to the buffer, or to page zero for ProDOS's status.
    GetAnswer:
    ldy Port
    lda Port5CallKind
    bpl Receive
    lda Command
    bne Receive
    lda #<DeviceStatus
    ldx #>DeviceStatus
    sta PacketPointer
    stx PacketPointer + 1

    ;; Receives it. Its size is what X and Y get.
    Receive:
    jsr ReceiveWithTries
    bcs BusError
    jsr GetPacketSize
    jsr SetCounts
    lda Command
    bne GetError
    ldx Port
    lda Port5CallKind
    bpl GetError
    lda DeviceStatus + 1
    sta ReturnedX,x
    lda DeviceStatus + 2
    sta ReturnedY,x
    lda DeviceStatus

    ; Bit 2 of the status is set for a protected disk, and bit 4 is clear when there is none.
    lsr a
    lsr a
    lsr a
    lda #ERROR_WRITE_PROTECTED
    bcs SetError
    lda DeviceStatus
    and #%00010000
    bne GetError
    lda #ERROR_OFFLINE
    bne SetError

    ;; Any other call, and a status without an error.
    GetError:
    lda PacketStatus

    ;; Keeps the error in A, and makes it ProDOS's for its calls.
    SetError:
    ldy Port
    sta TriesLeft,y
    tax
    beq Finish
    ldx Port5CallKind
    bpl Finish
    ldx #0
    cmp #ERROR_SOFT
    bcs UseX
    ldx #ERROR_IO
    cmp #ERROR_WRITE_PROTECTED
    beq Finish
    cmp #ERROR_NO_DRIVE
    beq Finish
    cmp #ERROR_OFFLINE
    beq Finish

    ;; The error in X.
    UseX:
    txa

    ;; Gives the error in A.
    Finish:
    ldy Port
    sta ReturnedError,y
    plp
    lda ReturnedX,y
    tax
    lda ReturnedError,y
    pha
    lda ReturnedY,y
    tay
    clc
    pla
    beq Return
    sec

    ;; The carry is set for an error.
    Return:
    jmp EndBusCall
.endproc

;; Where the device's status goes for ProDOS's: the status byte, and the count of blocks, low byte first.
DeviceStatus = Buffer + 1

;; Each command's count of parameters, from `Status`, with <SmartPort::COMMAND_SENDS> when it sends data. Only ProDOS's
;; calls take the count from here, and they have only the first four commands: the 3 of `Read` and `Write` is wrong.
CommandCounts:
    .byte 3, 3, 3 | COMMAND_SENDS, 1, 3 | COMMAND_SENDS, 1, 1, 1, 3, 3 | COMMAND_SENDS

;; The bit of <SmartPort::CommandCounts> for a command that sends data to the device.
COMMAND_SENDS = %10000000

;; Resets the bus, and gives the devices on it their units, after those of the 3.5-inch drives.
;; In: A = Init's parameter: 0, or $80 after a failure of the bus
;; Out: DeviceCount = the last unit, Unit = the same
.proc FindDevices
    ; The call's own parameters, which come back at the end.
    pha
    jsr ResetBus
    pla
    tax
    lda Command
    pha
    lda ParameterCount
    pha
    lda Parameters
    pha
    stx Parameters
    lda #COMMAND_INIT
    sta Command
    bit Mig::FirstPage
    lda Mig::DriveCount
    sta Unit
    lda #2
    sta ParameterCount
    lda #<Command
    sta PacketPointer
    lda #>Command
    sta PacketPointer + 1
    lda #TYPE_COMMAND
    sta PacketType
    jsr IdleBus

    ;; Sends `Init` to the next unit. The device that gets it first and has no unit takes this one, and its status says
    ;; whether it is the last.
    NextDevice:
    inc Unit
    lda #COMMAND_PACKET_SIZE
    sta PacketSize
    lda #0
    sta PacketSize + 1
    jsr SendPacket
    bcc GetStatus
    dec Unit
    jmp Counted

    ;; The answer: its status is 0 for a device that has others after it.
    GetStatus:
    jsr ReceivePacket
    lda PacketStatus
    beq NextDevice

    ;; Puts the call's command, and the two parameters that `Init` took the places of, back in page zero.
    Counted:
    lda Unit
    ldy Port
    sta DeviceCount,y
    pla
    sta Parameters
    pla
    sta ParameterCount
    pla
    sta Command
    rts
.endproc

;; Stores a count for the end of <SmartPort::DeviceCall> to give in X and Y.
;; In: A = X's, Y = Y's
;; Out: X = the port
.proc SetCounts
    ldx Port
    sta ReturnedX,x
    tya
    sta ReturnedY,x
    rts
.endproc

.endscope
