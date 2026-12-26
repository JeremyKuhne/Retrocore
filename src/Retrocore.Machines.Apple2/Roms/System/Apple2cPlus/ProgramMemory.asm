; retrocore: style=strict
;; What the IIc Plus's disk drivers do with the program's memory, $CA0A-$CB69. The buffer and a call's parameters can be
;; in the language card's RAM, so the code that reads them is below $D000 and has that RAM in. What the drivers write
;; goes there even while the ROM is read.

;; Reads the ROM at $D000 up, and writes the language card's RAM in the bank that the program had, if it had it in.
;; In: Mig::LanguageCardSwitch = the switch that puts the program's language card back
;; Out: Y = the low byte of the switch that was read
;; Keeps: X, carry
.proc ReadRom
    ; The switch without bit 1 reads the ROM and writes the RAM.
    lda Mig::LanguageCardSwitch

    ForSwitch:
    and #%10001001
    tay
    bne ReadProgramMemory::Turn
.endproc

;; Puts the program's language card back.
;; In: Mig::LanguageCardSwitch = the switch
;; Out: Y = the low byte of the switch
;; Keeps: X, carry
.proc ReadProgramMemory
    bit Mig::FirstPage
    ldy Mig::LanguageCardSwitch

    ;; Turns the switch, twice so that the RAM can be written.
    Turn:
    lda Keyboard,y
    lda Keyboard,y
    rts
.endproc

;; Ends the tags of a block that <Disk35::DecodeBlock> reads: they have gone to the 12 bytes from $F4 on in the buffer's
;; first page, where a block's data comes later, so this saves them in <Mig::Tags>. For SmartPort's Read, which gives
;; them to the program, it goes on after them instead.
;; In: SmartPort::Buffer = the buffer
;; Out: Y = 0
;; Keeps: A, X
.proc EndTags
    pha
    jsr ReadProgramMemory
    tya
    pha
    bit Mig::NextPage
    lda SmartPort::Command
    eor #SmartPort::COMMAND_READ
    bne KeepTags
    inc SmartPort::Buffer + 1
    jmp Done

    ;; Keeps them.
    KeepTags:
    ldy #<-Disk35::TAG_SIZE

    ;; The next byte.
    NextByte:
    lda (SmartPort::Buffer),y
    sta Mig::Tags + Disk35::TAG_SIZE - $100,y
    iny
    bne NextByte

    ;; Goes on to the page of the nibbles that come next.
    Done:
    lda Mig::NextPage
    lda Mig::NextPage
    pla
    jsr ReadRom::ForSwitch
    ldy #0
    pla
    rts
.endproc

;; Makes the nibbles of a block for <Disk35::WriteDataField>, in the MIG's RAM from the fourth page on: the 12 tag
;; bytes, from the buffer for SmartPort's Write or else those in <Mig::Tags>, and the 512 of the block. Three
;; bytes are four nibbles, the first of which has the high bits of the three.
;;
;; There are three checksums, one for the first byte of each group, one for the second and one for the third. A byte is
;; exclusive-ORed with the checksum of the byte before it, and the third byte's is rotated left before it goes with the
;; next first byte. <Disk35::EndEncoding> does the last two bytes and the checksums.
;;
;; The nibbles go to the MIG's RAM, from byte 1 of the page that is in on, and the data field's $DE after them.
;; In: SmartPort::Buffer = the buffer: for Write 244 bytes before its start
.proc EncodeBlock
    jsr ReadProgramMemory
    lda SmartPort::Command
    eor #SmartPort::COMMAND_WRITE
    bne OldTags
    bit Mig::FirstPage
    bit Mig::NextPage
    bit Mig::NextPage
    bit Mig::NextPage
    ldy #<-Disk35::TAG_SIZE

    ;; The next of the program's tag bytes.
    NextTag:
    lda (SmartPort::Buffer),y
    sta Mig::Tags + Disk35::TAG_SIZE - $100,y
    iny
    bne NextTag
    inc SmartPort::Buffer + 1
    jmp Encode

    ;; The tags in <Mig::Tags>.
    OldTags:
    ldy #Disk35::TAG_SIZE - 1

    ;; The next of them, from the second page to the fourth.
    NextOldTag:
    lda Mig::FirstPage
    bit Mig::NextPage
    lda Mig::Tags,y
    bit Mig::NextPage
    bit Mig::NextPage
    sta Mig::Tags,y
    dey
    bpl NextOldTag

    ;; The tags' first byte is at $F4 past the pointer, which shows the MIG's RAM once more there: it has no address
    ;; line 8.
    Encode:
    lda SmartPort::Buffer
    pha
    lda SmartPort::Buffer + 1
    pha
    lda #<Mig::NextPage
    sta SmartPort::Buffer
    lda #>Mig::NextPage
    sta SmartPort::Buffer + 1
    lda #0
    sta Disk35::Checksum0
    sta Disk35::Checksum1
    sta Disk35::Checksum2
    ldy #<-Disk35::TAG_SIZE

    ; X counts the page's bytes up from $E0, so that an indexed address can cross to the next page.
    ldx #<-Disk35::PAGE_SIZE

    ;; The next group: rotates the third checksum.
    NextGroup:
    asl Disk35::Checksum2
    bcc FirstByte
    inc Disk35::Checksum2

    ;; The first byte.
    FirstByte:
    lda (SmartPort::Buffer),y
    eor Disk35::Checksum2
    pha
    lda (SmartPort::Buffer),y
    adc Disk35::Checksum0
    sta Disk35::Checksum0
    iny
    bne SecondByte
    inc SmartPort::Buffer + 1

    ;; The second byte.
    SecondByte:
    eor (SmartPort::Buffer),y
    pha
    lda (SmartPort::Buffer),y
    adc Disk35::Checksum1
    sta Disk35::Checksum1
    iny
    beq EndOfBlock

    ; The third byte.
    eor (SmartPort::Buffer),y
    pha
    lda (SmartPort::Buffer),y
    adc Disk35::Checksum2
    sta Disk35::Checksum2
    iny
    sty Disk35::SavedIndex

    ; Its nibble, and the high bits of the three.
    pla
    pha
    and #Disk35::SIX_BITS
    tay
    pla
    and #Disk35::HIGH_BITS
    asl a
    rol a
    rol a
    sta Disk35::GroupHighBits
    lda Disk35::NibbleCodes,y
    sta Disk35::ThirdNibble
    pla
    pha
    and #Disk35::SIX_BITS
    tay
    pla
    and #Disk35::HIGH_BITS
    lsr a
    lsr a
    lsr a
    lsr a
    ora Disk35::GroupHighBits
    sta Disk35::GroupHighBits
    lda Disk35::NibbleCodes,y
    sta Mig::Ram + 3 - <-Disk35::PAGE_SIZE,x
    pla
    pha
    and #Disk35::SIX_BITS
    tay
    pla
    and #Disk35::HIGH_BITS
    lsr a
    lsr a
    ora Disk35::GroupHighBits
    pha
    lda Disk35::NibbleCodes,y
    sta Mig::Ram + 2 - <-Disk35::PAGE_SIZE,x
    pla
    tay
    lda Disk35::NibbleCodes,y
    sta Mig::Ram + 1 - <-Disk35::PAGE_SIZE,x

    ; The last nibble of a page is written at the address that goes on to the next one.
    lda Disk35::ThirdNibble
    sta Mig::Ram + 4 - <-Disk35::PAGE_SIZE,x
    ldy Disk35::SavedIndex

    ; After the tags the bytes come from the buffer.
    bne NextPlace
    pla
    sta SmartPort::Buffer + 1
    pla
    sta SmartPort::Buffer

    ;; The next group's place in the page.
    NextPlace:
    txa
    clc
    adc #Disk35::GROUP_NIBBLES
    ora #<-Disk35::PAGE_SIZE
    tax
    jmp NextGroup

    ;; The last two bytes, which are on the stack.
    EndOfBlock:
    bit LanguageCardRomWriteBank2
    jmp Disk35::EndEncoding
.endproc

;; Gets the command and the parameters of SmartPort's call, which are after its jsr.
;; In: SmartPort::ListPointer = the address of the jsr's last byte
;; Out: SmartPort::Command = the command, or the count of parameters when there is no such command
;; Out: SmartPort::ParameterCount = the unit, SmartPort::Buffer = the buffer, SmartPort::Parameters = the rest
;; Out: carry = set for an error, with A = <SmartPort::ERROR_BAD_COMMAND> or <SmartPort::ERROR_BAD_PARAMETER_COUNT>
.proc ReadParameters
    jsr ReadProgramMemory
    ldy #1
    lda (SmartPort::ListPointer),y
    pha
    iny
    lda (SmartPort::ListPointer),y
    pha
    iny
    lda (SmartPort::ListPointer),y
    sta SmartPort::ListPointer + 1
    pla
    sta SmartPort::ListPointer
    ldy #SmartPort::COMMAND_PACKET_SIZE - 1

    ;; The next byte of the list, last first. The count of parameters takes the command's place for a moment.
    NextByte:
    lda (SmartPort::ListPointer),y
    sta SmartPort::Command,y
    dey
    bpl NextByte
    pla
    cmp #SmartPort::COMMAND_COUNT
    bcc CheckCount
    lda #SmartPort::ERROR_BAD_COMMAND
    bcs Error

    ;; Checks the count of parameters.
    CheckCount:
    tay
    lda SmartPort::ParameterCounts,y
    eor SmartPort::Command
    sty SmartPort::Command
    beq Finish
    lda #SmartPort::ERROR_BAD_PARAMETER_COUNT

    ;; There is an error, in A.
    Error:
    sec

    ;; Returns with the ROM in.
    Finish:
    pha
    jsr ReadRom
    pla
    rts
.endproc
