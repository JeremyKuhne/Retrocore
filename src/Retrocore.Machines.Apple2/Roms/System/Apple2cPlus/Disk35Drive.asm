; retrocore: style=strict
;; The IIc Plus's 3.5-inch drives, $E974-$EE3B: their motors and heads, a block's place, decoding its nibbles, and
;; checking a formatted track.
;;
;; A drive's registers have four bits: phase 1's line, phase 0's, the head line of the MIG, and phase 2's, from bit 3 to
;; bit 0. Reading one gives a bit at the controller's status register, and a pulse on phase 3 performs one.

.scope Disk35 continued

;; Finds out if the drive is there, has a disk, and can write it. Then it has the head read of the block's side.
;; In: SmartPort::Command = the command: for `ReadBlock` alone a protected disk is right
;; Out: X = $80 when there is no drive, or the bits of 0 to $7F
;; Out: A = the error or 0, carry = set for an error
.proc CheckDisk
    jsr TestDrive
    tax

    ; Register 2 has a 1 for no disk.
    bit Iwm::Phase0Off
    bit Iwm::Phase1Off
    bit Iwm::Phase2Off
    bit Mig::SelectOther
    ora Iwm::ReadMode
    asl a
    bcc DiskIn
    lda #SmartPort::ERROR_OFFLINE
    bne SetHead

    ;; There is a disk.
    DiskIn:
    lda SmartPort::Command
    eor #SmartPort::COMMAND_READ_BLOCK
    beq SetHead

    ; Register 6 has a 0 for a protected one.
    bit Iwm::Phase0On
    lda Iwm::ReadMode
    eor #$80
    asl a
    lda #SmartPort::ERROR_WRITE_PROTECTED
    bcs SetHead
    lda #0

    ;; A is the error, and carry is set for one. Registers 1 and 3 are the heads.
    SetHead:
    pha
    lda Mig::FieldSide
    and #FIELD_SECOND_SIDE
    bne Selected
    lda Mig::Select35

    ;; The head's line has the side.
    Selected:
    pla
    bit Iwm::Phase0Off
    bit Iwm::Phase1Off
    bit Iwm::Phase2On
    bit Iwm::Phase3Off
    bit Iwm::DataLatch
    bit Iwm::ReadMode
    rts
.endproc

;; The disk controller's drive line for each 3.5-inch drive: 1 for the second. That one goes to the drive inside or to
;; the connector.
DriveLines:
    .byte 1, 0, 1

;; Turns on a drive's motor. It waits 80 ms if the motor was off, and until the drive says that it has two sides.
;; In: SmartPort::CalledUnit = its unit
;; Out: Mig::Drive = the drive, from 0; the MIG's first page is in, for the drive inside
;; Keeps: Y
.proc StartDrive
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
    bra Selected

    ;; The drive inside.
    Inside:
    lda Iwm::SelectDrive1,x
    sta Mig::FirstPage
    sta Mig::SelectInside
    bit Iwm::MotorOn

    ;; The drive is selected.
    Selected:
    jsr TestMotor
    bpl MotorIsOn

    ; Register 8 turns the motor on.
    bit Iwm::Phase0Off
    bit Iwm::Phase1On
    bit Iwm::Phase2Off
    bit Mig::Select35
    bit Iwm::Phase3Off
    bit Iwm::Phase3On
    bit Iwm::Phase3Off
    bit Iwm::Phase1Off
    bit Iwm::DataLatch
    pha
    lda #16

    ;; Waits 80 ms.
    WaitMotor:
    jsr WaitFive
    dec a
    bne WaitMotor
    pla

    ;; The motor is on: waits for a 1 in register 9, which says that the drive has two sides.
    MotorIsOn:
    bit Iwm::Phase0Off
    bit Iwm::Phase1On
    bit Iwm::Phase2On
    bit Mig::Select35
    bit Iwm::LoadLatch

    ;; Looks again.
    WaitDrive:
    bit Iwm::ReadMode
    bpl WaitDrive
    jsr ClearPhases
    rts
.endproc

;; Finds out if the motor is on.
;; Out: negative = clear when it is
;; Keeps: A, X, Y
.proc TestMotor
    bit Iwm::Phase0Off
    bit Iwm::Phase1On
    bit Iwm::Phase2Off
    bit Mig::Select35
    bit Iwm::LoadLatch
    bit Iwm::ReadMode
    rts
.endproc

;; Moves the head to the block's track, and selects its side.
;; In: Mig::Drive = the drive, Mig::FieldTrack = the track, Mig::FieldSide = the side
;; Out: Mig::HeadTracks = the track, for the drive
.proc MoveHead
    jsr ClearPhases
    bit Mig::Select35
    ldx Mig::Drive
    lda Mig::HeadTracks,x
    sec
    sbc Mig::FieldTrack
    beq Done
    sta StepsLeft
    bcc SetDirection

    ; Out, to a lower track.
    eor #$FF
    adc #0
    sta StepsLeft
    bit Iwm::Phase2On

    ;; The head's direction goes to register 0 or 1.
    SetDirection:
    bit Iwm::Phase3On
    bit Iwm::Phase3Off
    bit Iwm::Phase2Off
    bit Iwm::Phase0On

    ;; A step, with register 4, and 0.2 ms after it.
    NextStep:
    bit Iwm::Phase3On
    bit Iwm::Phase3Off
    lda #2
    jsr Disk525::WaitTenths
    inc StepsLeft
    bne NextStep

    ; At the end it waits until the drive says that it is ready, and then 25 ms, twice.
    jsr SelectHead
    lda #0
    jsr Disk525::WaitTenths
    jsr Disk525::WaitTenths
    tay
    lda Mig::FieldTrack
    ldx Mig::Drive
    sta Mig::HeadTracks,x

    ;; The head is there.
    Done:
    bit Iwm::Phase0Off
    lda Mig::FieldSide
    and #FIELD_SECOND_SIDE
    beq Return
    lda Mig::SelectOther

    ;; The head is selected.
    Return:
    rts
.endproc

;; Not used: waits for about 4,600 cycles.
;; Out: Y = 0
.proc UnusedWait
    lda #$FE
    tay

    ;; The next 9 cycles.
    NextWait:
    sbc #1
    nop
    nop
    bne NextWait
    iny
    bne NextWait
    rts
.endproc

;; Clears all four phase lines.
;; Keeps: A, X, Y, carry
.proc ClearPhases
    bit Iwm::Phase0Off
    bit Iwm::Phase1Off
    bit Iwm::Phase2Off
    bit Iwm::Phase3Off
    rts
.endproc

;; Finds the place of a block.
;;
;; A side has 16 tracks with 12 sectors, then 16 with 11, down to 8. A track's two sides follow each other. The tables
;; take the block's number to pieces: the zone of 16 tracks, the tracks of the zone's first 256 blocks, the track and
;; side, and the sector.
;;
;; The MIG's first page is in at the end.
;; In: SmartPort::Parameters = the block
;; Out: Mig::FieldTrack, Mig::FieldSector, Mig::FieldSide, Mig::FieldFormat = its address field
;; Out: Mig::FieldChecksum = the exclusive OR of the four
.proc FindPlace
    bit Mig::FirstPage
    lda #0
    sta Mig::FieldTrack
    sta Mig::FieldSector
    sta Mig::FieldSide
    lda Mig::Interleave
    ora #FIELD_TWO_SIDES
    sta Mig::FieldFormat
    ldy #0
    lda SmartPort::Parameters
    sta BlocksLeft
    lda SmartPort::Parameters + 1
    sta BlocksLeft + 1

    ;; The next zone.
    NextZone:
    lda BlocksLeft
    sec
    sbc ZoneBlocks,y
    pha
    lda BlocksLeft + 1
    sbc #>(2 * 16 * 8)
    bcc ZoneFound
    sta BlocksLeft + 1
    pla
    sta BlocksLeft
    iny
    cpy #ZONES - 1
    bne NextZone
    pha

    ;; Y is the zone.
    ZoneFound:
    pla
    lda ZoneTracks,y
    sta Mig::FieldTrack

    ; 256 more blocks go to the tracks of the second table.
    lda BlocksLeft + 1
    beq NextTrack
    lda SecondTracks,y
    clc
    adc Mig::FieldTrack
    sta Mig::FieldTrack
    lda BlocksLeft
    sec
    sbc SecondBlocks,y

    ;; Keeps what is left of the number.
    SetRest:
    sta BlocksLeft

    ;; The next track.
    NextTrack:
    lda BlocksLeft
    sec
    sbc TrackBlocks,y
    bcc TrackFound
    inc Mig::FieldTrack
    bne SetRest

    ; Not reached: a track of 0 is left for one with a number.
    brk

    ;; The track is right. Its second side has the higher blocks.
    TrackFound:
    sec
    lda BlocksLeft
    sbc SideBlocks,y
    bcs SideFound
    lda BlocksLeft

    ;; A is the sector, and carry is set for the second side.
    SideFound:
    sta Mig::FieldSector
    sta Mig::FieldChecksum
    lda #0
    ror a
    lsr a
    lsr a
    lsr a
    pha
    lda Mig::FieldTrack
    cmp #$40
    and #SIX_BITS
    eor Mig::FieldChecksum
    sta Mig::FieldChecksum
    pla
    rol a
    sta Mig::FieldSide
    eor Mig::FieldChecksum
    eor Mig::FieldFormat
    sta Mig::FieldChecksum
    rts
.endproc

;; The blocks of each zone of 16 tracks, low bytes. The high byte of each is 1.
ZoneBlocks:
    .byte <(2 * 16 * 12), <(2 * 16 * 11), <(2 * 16 * 10), <(2 * 16 * 9), <(2 * 16 * 8)

;; The first track of each zone.
ZoneTracks:
    .byte 0, 16, 32, 48, 64

;; The whole tracks in the first 256 blocks of each zone.
SecondTracks:
    .byte 10, 11, 12, 14, 16

;; The blocks of the tracks in <Disk35::SecondTracks>, low bytes.
SecondBlocks:
    .byte <(10 * 2 * 12), <(11 * 2 * 11), <(12 * 2 * 10), <(14 * 2 * 9), <(16 * 2 * 8)

;; The blocks of a track of each zone.
TrackBlocks:
    .byte 2 * 12, 2 * 11, 2 * 10, 2 * 9, 2 * 8

;; The blocks of a side of each zone.
SideBlocks:
    .byte 12, 11, 10, 9, 8

;; Goes on to the first block of the next side, after a side has been formatted.
;; In: SmartPort::Parameters = the first block of the side, Mig::LastSector = its last sector, on the second page
;; Out: SmartPort::Parameters = the next side's
;; Out: zero = set after the disk's last side; the MIG's first page is in
.proc NextSide
    bit Mig::FirstPage
    bit Mig::NextPage
    lda Mig::LastSector
    bit Mig::FirstPage
    sec
    adc SmartPort::Parameters
    sta SmartPort::Parameters
    lda SmartPort::Parameters + 1
    adc #0
    sta SmartPort::Parameters + 1
    eor #>BLOCKS
    bne Return
    lda SmartPort::Parameters
    eor #<BLOCKS

    ;; Returns.
    Return:
    rts
.endproc

;; Decodes a data field from the MIG's RAM into the buffer: the tags, and then the block. What is written to $D000 and
;; above goes to the language card's RAM, in the program's bank. <EndTags> changes the buffer after the tags.
;; In: SmartPort::Buffer = the buffer
;; Out: carry = set when a checksum or the end is wrong
.proc DecodeBlock
    lda Mig::FirstPage
    lda Mig::LanguageCardSwitch
    and #<LanguageCardRomWriteBank2 | $08
    tay

    ; Two reads of the switch, for its writing too.
    lda Keyboard,y

    Twice:
    lda Keyboard,y
    lda Mig::NextPage
    lda Mig::NextPage
    lda Mig::NextPage
    lda #0
    sta Checksum0
    sta Checksum1

    ; The tags are the last 12 bytes of the first page.
    ldy #<-TAG_SIZE

    ;; The next page of nibbles.
    NextPage:
    ldx #0

    ;; The next group: its first byte. A has the third bytes' checksum, whose bit 7 goes to the bottom and to the carry.
    NextGroup:
    sty SavedIndex
    cmp #$80
    rol a
    sta Checksum2
    ldy Mig::Ram + 1,x
    lda NibbleValuesBase,y
    sta GroupHighBits
    tay
    lda HighBitsOfFirst,y
    ldy Mig::Ram + 2,x
    ora NibbleValuesBase,y
    eor Checksum2
    ldy SavedIndex
    sta (SmartPort::Buffer),y
    adc Checksum0
    sta Checksum0
    iny
    bne Second
    inc SmartPort::Buffer + 1

    ;; The second byte.
    Second:
    sty SavedIndex
    ldy GroupHighBits
    lda HighBitsOfSecond,y
    ldy Mig::Ram + 3,x
    ora NibbleValuesBase,y
    eor Checksum0
    ldy SavedIndex
    sta (SmartPort::Buffer),y
    adc Checksum1
    sta Checksum1
    iny
    beq Checksums

    ; The third byte. The block has none in its last group.
    sty SavedIndex
    ldy GroupHighBits
    lda HighBitsOfThird,y
    ldy Mig::Ram + 4,x
    ora NibbleValuesBase,y
    eor Checksum1
    ldy SavedIndex
    sta (SmartPort::Buffer),y
    adc Checksum2
    iny
    bne GroupDone

    ; The tags end the first page.
    jsr EndTags

    ;; Goes on to the next group.
    GroupDone:
    inx
    inx
    inx
    inx
    cpx #$20
    bne NextGroup
    beq NextPage

    ;; The end: the block's last byte was the second of its group. The checksums come in the same way, without a byte
    ;; before them.
    Checksums:
    dec SmartPort::Buffer + 1
    ldy Mig::Ram + 4,x
    lda NibbleValuesBase,y
    sta GroupHighBits
    tay
    lda HighBitsOfFirst,y
    ldy Mig::Ram + 5,x
    ora NibbleValuesBase,y
    eor Checksum0
    sta Checksum0
    ldy GroupHighBits
    lda HighBitsOfSecond,y
    ldy Mig::Ram + 6,x
    ora NibbleValuesBase,y
    eor Checksum1
    sta Checksum1
    ldy GroupHighBits
    lda HighBitsOfThird,y
    ldy Mig::Ram + 7,x
    ora NibbleValuesBase,y
    eor Checksum2
    sta Checksum2
    ora Checksum1
    ora Checksum0
    sec
    bne Return
    lda Mig::Ram + 8,x
    cmp #$DE
    sec
    bne Return
    clc

    ;; Returns, with the carry set for an error.
    Return:
    rts
.endproc

;; Ends the nibbles that <EncodeBlock> makes: the last group, of two bytes, and the checksums.
;;
;; The stack has the group's second byte, then its first byte, and the return address of <EncodeBlock>.
;; In: SmartPort::Buffer = the buffer, a page up
;; Out: SmartPort::Buffer = the buffer
.proc EndEncoding
    dec SmartPort::Buffer + 1
    pla
    pha
    and #SIX_BITS
    tay
    pla
    and #HIGH_BITS
    lsr a
    lsr a
    lsr a
    lsr a
    sta GroupHighBits
    lda NibbleCodes,y
    sta Mig::Ram + $1B
    pla
    pha
    and #SIX_BITS
    tay
    pla
    and #HIGH_BITS
    lsr a
    lsr a
    ora GroupHighBits
    sta GroupHighBits
    lda NibbleCodes,y
    sta Mig::Ram + $1A
    ldy GroupHighBits
    lda NibbleCodes,y
    sta Mig::Ram + $19

    ; The checksums' low bits, and then the nibble of their high ones.
    lda Checksum0
    and #SIX_BITS
    tay
    lda NibbleCodes,y
    sta Mig::Ram + $1D
    lda Checksum1
    and #SIX_BITS
    tay
    lda NibbleCodes,y
    sta Mig::Ram + $1E
    lda Checksum2
    and #SIX_BITS
    tay
    lda NibbleCodes,y
    sta Mig::Ram + $1F
    lda #0
    asl Checksum0
    rol a
    asl Checksum0
    rol a
    asl Checksum1
    rol a
    asl Checksum1
    rol a
    asl Checksum2
    rol a
    asl Checksum2
    rol a
    tay
    lda NibbleCodes,y
    sta Mig::Ram + $1C
    lda #$DE
    sta Mig::NextPage
    rts
.endproc

;; Checks a track that has just been formatted: every sector's address field, with the nibbles that
;; <Disk35::MakeAddressFields> made, and its data field, which is all 0.
;; Out: carry = set when anything is wrong
.proc CheckTrack
    bit Mig::FirstPage
    bit Mig::NextPage
    bit Mig::NextPage
    bit Mig::NextPage
    bit Iwm::Phase2On
    lda #12
    sta SectorsLeft
    ldx #0
    bit Iwm::DataLatch

    ;; Looks for a nibble, 256 times at first.
    WaitNibble:
    lda Iwm::ReadMode
    bmi NextSector
    dex
    bne WaitNibble
    jmp Wrong

    ;; Looks for the track's next sector. X counts the groups of nine nibbles in its data field, 78 of them.
    NextSector:
    ldx #703 / 9

    ;; Looks for an address field, as long as it takes.
    FindField:
    lda #$D5

    ;; Waits for the mark's first nibble.
    WaitMark1:
    cmp Iwm::ReadMode
    bne WaitMark1

    ;; Waits for the mark's second nibble.
    WaitMark2:
    lda Iwm::ReadMode
    bpl WaitMark2
    cmp #$AA
    beq WaitMark3
    jmp Wrong

    ;; Waits for the mark's third nibble.
    WaitMark3:
    lda Iwm::ReadMode
    bpl WaitMark3
    cmp #$96
    bne FindField

    ;; Waits for the track.
    WaitTrack:
    lda Iwm::ReadMode
    bpl WaitTrack
    cmp Mig::FoundTrack
    beq WaitSector
    jmp Wrong

    ;; Waits for the sector. The first one to be found may be any, until the first in the MIG's RAM comes.
    WaitSector:
    lda Iwm::ReadMode
    bpl WaitSector
    cmp Mig::FoundSector
    beq WaitSide
    dec SectorsLeft
    bne WaitNibble
    jmp Wrong

    ;; Waits for the side.
    WaitSide:
    lda Iwm::ReadMode
    bpl WaitSide
    cmp Mig::FoundSide
    beq WaitFormat
    jmp Wrong

    ;; Waits for the format.
    WaitFormat:
    lda Iwm::ReadMode
    bpl WaitFormat
    cmp Mig::FoundFormat
    beq WaitChecksum
    jmp Wrong

    ;; Waits for the checksum.
    WaitChecksum:
    lda Iwm::ReadMode
    bpl WaitChecksum
    cmp Mig::FoundChecksum
    beq WaitFieldEnd1
    jmp Wrong

    ;; Waits for the first nibble of the end.
    WaitFieldEnd1:
    lda Iwm::ReadMode
    bpl WaitFieldEnd1
    cmp #$DE
    beq WaitFieldEnd2
    jmp Wrong

    ;; Waits for the second nibble of the end.
    WaitFieldEnd2:
    lda Iwm::ReadMode
    bpl WaitFieldEnd2
    cmp #$AA
    beq WaitGap
    jmp Wrong

    ;; Waits for the nibble after it.
    WaitGap:
    lda Iwm::ReadMode
    bpl WaitGap
    cmp #$FF
    beq FindData
    jmp Wrong

    ;; Looks for the data field.
    FindData:
    lda #$D5

    ;; Waits for the mark's first nibble.
    WaitDataMark1:
    cmp Iwm::ReadMode
    bne WaitDataMark1

    ;; Waits for the mark's second nibble.
    WaitDataMark2:
    lda Iwm::ReadMode
    bpl WaitDataMark2
    cmp #$AA
    beq WaitDataMark3
    jmp Wrong

    ;; Waits for the mark's third nibble.
    WaitDataMark3:
    lda Iwm::ReadMode
    bpl WaitDataMark3
    cmp #$AD
    beq WaitDataSector
    jmp Wrong

    ;; Waits for the sector.
    WaitDataSector:
    lda Iwm::ReadMode
    bpl WaitDataSector
    cmp Mig::FoundSector
    beq NextNine
    jmp Wrong

    ;; Nine nibbles of 0.
    NextNine:
    lda Iwm::ReadMode
    bpl NextNine
    cmp #ENCODED_ZERO
    bne NotZero

    ;; Waits for the second.
    WaitZero2:
    lda Iwm::ReadMode
    bpl WaitZero2
    cmp #ENCODED_ZERO
    bne NotZero

    ;; Waits for the third.
    WaitZero3:
    lda Iwm::ReadMode
    bpl WaitZero3
    cmp #ENCODED_ZERO
    bne NotZero

    ;; Waits for the fourth.
    WaitZero4:
    lda Iwm::ReadMode
    bpl WaitZero4
    cmp #ENCODED_ZERO
    bne NotZero

    ;; Waits for the fifth.
    WaitZero5:
    lda Iwm::ReadMode
    bpl WaitZero5
    cmp #ENCODED_ZERO
    bne NotZero

    ;; Waits for the sixth.
    WaitZero6:
    lda Iwm::ReadMode
    bpl WaitZero6
    cmp #ENCODED_ZERO
    bne NotZero

    ;; Waits for the seventh.
    WaitZero7:
    lda Iwm::ReadMode
    bpl WaitZero7
    cmp #ENCODED_ZERO
    bne NotZero

    ;; Waits for the eighth.
    WaitZero8:
    lda Iwm::ReadMode
    bpl WaitZero8
    cmp #ENCODED_ZERO
    bne NotZero

    ;; Waits for the ninth.
    WaitZero9:
    lda Iwm::ReadMode
    bpl WaitZero9
    cmp #ENCODED_ZERO
    bne NotZero
    dex
    bne NextNine

    ;; Waits for the last one.
    WaitLastZero:
    lda Iwm::ReadMode
    bpl WaitLastZero
    cmp #ENCODED_ZERO
    beq WaitEnd1

    ;; A nibble was not 0.
    NotZero:
    bra Wrong

    ;; Waits for the first nibble of the end.
    WaitEnd1:
    lda Iwm::ReadMode
    bpl WaitEnd1
    cmp #$DE
    bne Wrong

    ;; Waits for the second nibble of the end.
    WaitEnd2:
    lda Iwm::ReadMode
    bpl WaitEnd2
    cmp #$AA
    bne Wrong

    ;; Waits for the nibble after it.
    WaitEnd3:
    lda Iwm::ReadMode
    bpl WaitEnd3
    cmp #$FF
    bne Wrong
    bit Mig::NextPage
    lda Mig::FoundTrack
    clc
    beq Return

    ; Not the track's last sector.
    jmp NextSector

    ;; The track is wrong.
    Wrong:
    sec

    ;; Returns.
    Return:
    rts
.endproc

;; Waits 5 milliseconds.
;; Keeps: A, X, Y, carry
.proc WaitFive
    phx
    phy
    ldx #$F4
    ldy #4

    ;; 5 cycles, 1,012 times.
    Turn:
    dex
    bne Turn
    dey
    bne Turn
    ply
    plx
    rts
.endproc

.endscope
