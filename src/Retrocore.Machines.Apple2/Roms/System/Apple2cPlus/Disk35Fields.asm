; retrocore: style=strict
;; The fields on the disks of the IIc Plus's 3.5-inch drives, $E000-$E363: writing and finding them, and writing a whole
;; track.
;;
;; An address field is D5 AA 96, five nibbles and DE AA. A data field is D5 AA AD, the sector's nibble, 12 tag bytes and
;; 512 data bytes in 699 nibbles, their checksums in four, and DE AA. At the disk's speed a nibble comes every 16 of the
;; computer's microseconds, so the data fields go through the MIG's RAM, and the codes are worked out before or after.
;; An access to <Mig::NextPage> goes on to the next page: the code's comments name it only where the count matters.

.scope Disk35 continued

;; Writes a data field, from the MIG's RAM, where <EncodeBlock> has put its nibbles from the fourth page on. The page
;; that is in has to be the first.
;; In: Mig::SectorNibble = the sector's nibble
;; Out: carry = clear
.proc WriteDataField
    ldy #DATA_PAGES
    lda Mig::SectorNibble
    bit Mig::NextPage

    ; The first of the sync bytes goes out with the switch to writing.
    ldx Iwm::LoadLatch
    ldx #$FF
    stx Iwm::WriteMode
    ldx #$3F
    stx Iwm::LoadLatch
    bit Mig::NextPage
    bit Mig::NextPage

    ;; Waits until the controller can take the byte.
    WaitSync1:
    bit Iwm::DataLatch
    bpl WaitSync1
    stx Iwm::LoadLatch
    ldx #$CF

    ;; Waits until the controller can take the byte.
    WaitSync2:
    bit Iwm::DataLatch
    bpl WaitSync2
    stx Iwm::LoadLatch
    ldx #$F3

    ;; Waits until the controller can take the byte.
    WaitSync3:
    bit Iwm::DataLatch
    bpl WaitSync3
    stx Iwm::LoadLatch
    ldx #$FC

    ;; Waits until the controller can take the byte.
    WaitSync4:
    bit Iwm::DataLatch
    bpl WaitSync4
    stx Iwm::LoadLatch
    ldx #$FF

    ;; Waits until the controller can take the byte.
    WaitSync5:
    bit Iwm::DataLatch
    bpl WaitSync5
    stx Iwm::LoadLatch
    ldx #$D5

    ;; Waits until the controller can take the mark's first byte.
    WaitMark1:
    bit Iwm::DataLatch
    bpl WaitMark1
    stx Iwm::LoadLatch
    ldx #$AA

    ;; Waits until the controller can take the mark's second byte.
    WaitMark2:
    bit Iwm::DataLatch
    bpl WaitMark2
    stx Iwm::LoadLatch
    ldx #$AD

    ;; Waits until the controller can take the mark's third byte.
    WaitMark3:
    bit Iwm::DataLatch
    bpl WaitMark3
    stx Iwm::LoadLatch

    ; X is one less than the place of the next nibble, after the sector's.
    ldx #$FF

    ;; Waits until the controller can take the sector's nibble.
    WaitSector:
    bit Iwm::DataLatch
    bpl WaitSector

    ;; Writes the nibble in A, and gets the next one.
    NextNibble:
    sta Iwm::LoadLatch
    inx

    ;; Gets the nibble that comes next.
    GetNibble:
    lda Mig::Ram + 1,x

    ;; Waits until the controller can take the byte. The next one needs no wait.
    WaitNibble:
    bit Iwm::DataLatch
    bpl WaitNibble
    sta Iwm::LoadLatch
    inx
    inx
    inx
    lda Mig::Ram - 1,x
    sta Iwm::LoadLatch
    lda Mig::Ram,x

    ;; Waits until the controller can take the byte.
    WaitNibble2:
    bit Iwm::DataLatch
    bpl WaitNibble2
    sta Iwm::LoadLatch

    ; Past the end of the page this address goes on to the next one.
    lda Mig::Ram + 1,x
    cpx #PAGE_SIZE - 1
    bcc NextNibble

    ; The page is done: the byte that came with the step is the last in it.
    ldx #0
    sta Iwm::LoadLatch
    dey
    bne GetNibble
    lda #$AA

    ;; Waits until the controller can take the byte.
    WaitEnd1:
    bit Iwm::DataLatch
    bpl WaitEnd1
    sta Iwm::LoadLatch
    lda #$FF

    ;; Waits until the controller can take the byte.
    WaitEnd2:
    bit Iwm::DataLatch
    bpl WaitEnd2
    sta Iwm::LoadLatch

    ;; Waits until the controller has written the last byte.
    WaitEmpty:
    lda Iwm::DataLatch
    asl a
    bmi WaitEmpty
    lda Iwm::ReadMode
    clc
    rts
.endproc

;; Finds the next address field on the side of <Mig::FieldSide>. Once its mark is there, interrupts are off.
;; Out: carry = clear when the field is on the track <Mig::FieldTrack>; its side isn't compared
;; Out: carry = set for an error, with A = <SmartPort::ERROR_IO> when there is no field, 0 when it is on another track,
;;     or $FF when it is wrong
;; Out: Mig::FoundTrack, Mig::FoundSector, Mig::FoundSide, Mig::FoundFormat = the field
.proc FindAddressField
    jsr SelectHead
    lda Iwm::Phase2On
    lda #<-SEARCH_PAGES
    sta SearchPages

    ;; Starts to count the looks that find no nibble.
    Again:
    ldy #0

    ;; Looks for a nibble.
    WaitMark1:
    lda Iwm::ReadMode
    bmi CheckMark1
    iny
    bne WaitMark1

    ;; 256 looks found none: goes on with this one whatever it finds, while there is a page left.
    CountPage:
    lda Iwm::ReadMode
    inc SearchPages
    beq NotFound

    ;; The mark's first nibble.
    CheckMark1:
    eor #$D5
    bne WaitMark1

    ;; Waits for the mark's second nibble.
    WaitMark2:
    lda Iwm::ReadMode
    bpl WaitMark2
    cmp #$AA
    bne CheckMark1
    sei

    ;; Waits for the mark's third nibble.
    WaitMark3:
    lda Iwm::ReadMode
    bpl WaitMark3
    cmp #$96
    bne CheckMark1

    ;; Waits for the field's first nibble. The code after it takes the time that the others need.
    WaitTrack:
    ldy Iwm::ReadMode
    bpl WaitTrack
    lda NibbleValuesBase,y
    sta Mig::FoundTrack
    eor Mig::FieldTrack
    ldy Iwm::ReadMode
    asl a
    pha
    lda NibbleValuesBase,y
    sta Mig::FoundSector
    ldy Iwm::ReadMode
    lda NibbleValuesBase,y
    sta Mig::FoundSide

    ;; Waits for the format.
    WaitFormat:
    ldy Iwm::ReadMode
    bpl WaitFormat
    lda NibbleValuesBase,y
    sta Mig::FoundFormat
    eor Mig::FoundSide
    eor Mig::FoundSector
    ldy Iwm::ReadMode
    eor Mig::FoundTrack
    eor NibbleValuesBase,y
    bne BadField

    ;; Waits for the first nibble of the field's end.
    WaitEnd:
    lda Iwm::ReadMode
    bpl WaitEnd
    eor #$DE
    bne BadField

    ; What the tracks differ in: first bits 0-5, then bit 6, which the field has in its side.
    pla
    asl a
    bne WrongTrack
    rol a
    eor Mig::FoundSide
    lsr a
    bcs WrongTrack
    rts

    ;; There is no field.
    NotFound:
    lda #SmartPort::ERROR_IO
    sec
    rts

    ;; The field is on another track.
    WrongTrack:
    lda #0
    sec
    rts

    ;; The field is wrong: keeps the checksum's value.
    BadField:
    pla
    lda NibbleValuesBase,y
    sta Mig::FoundChecksum
    lda #$FF
    sec
    rts
.endproc

;; Reads the data field that comes next into the MIG's RAM, from the fourth page on.
;; In: WantedSector = the nibble of the sector; the MIG's first page is in
;; Out: carry = set for an error, with A = <SmartPort::ERROR_IO>
;; Out: carry = clear, zero = clear when the field ended wrong
.proc ReadDataField
    ldy #DATA_MARK_TRIES
    bit Mig::NextPage
    bit Mig::NextPage

    ;; Waits for a nibble, for the mark's first.
    WaitMark1:
    lda Iwm::ReadMode
    bpl WaitMark1

    ;; The mark's first nibble.
    CheckMark1:
    eor #$D5
    beq WaitMark2
    dey
    bne WaitMark1
    sec
    lda #SmartPort::ERROR_IO
    rts

    ;; Waits for the mark's second nibble.
    WaitMark2:
    lda Iwm::ReadMode
    bpl WaitMark2
    cmp #$AA
    bne CheckMark1

    ;; Waits for the mark's third nibble.
    WaitMark3:
    lda Iwm::ReadMode
    bpl WaitMark3
    cmp #$AD
    bne CheckMark1
    ldy #DATA_PAGES

    ;; Waits for the sector.
    WaitSector:
    lda Iwm::ReadMode
    bpl WaitSector
    eor WantedSector
    bne Error
    bit Mig::NextPage

    ;; A page of nibbles. X counts its bytes up from $E0, and the write past its last byte goes on to the next page.
    NextPage:
    ldx #<-PAGE_SIZE

    ;; Four nibbles.
    NextNibble:
    lda Iwm::ReadMode
    bpl NextNibble
    sta Mig::Ram + 1 - <-PAGE_SIZE,x
    inx

    ;; Waits for the second.
    WaitSecond:
    lda Iwm::ReadMode
    bpl WaitSecond
    sta Mig::Ram + 1 - <-PAGE_SIZE,x
    inx

    ;; Waits for the third.
    WaitThird:
    lda Iwm::ReadMode
    bpl WaitThird
    sta Mig::Ram + 1 - <-PAGE_SIZE,x
    inx

    ;; Waits for the fourth.
    WaitFourth:
    lda Iwm::ReadMode
    bpl WaitFourth
    sta Mig::Ram + 1 - <-PAGE_SIZE,x
    inx
    bne NextNibble
    dey
    bne NextPage

    ;; Waits for the last nibble of the end; the one before is in the RAM.
    WaitEnd:
    lda Iwm::ReadMode
    bpl WaitEnd
    eor #$AA
    clc
    bne Error
    rts

    ;; The mark, the sector or the end is wrong.
    Error:
    lda #SmartPort::ERROR_IO
    sec
    rts
.endproc

;; Not used: the letters of "aple computer.", out of order, and seven digits.
ScrambledText:
    .byte "alpe cmoupte.r2131322", 0

;; Formats a track of one side: sync bytes, and all its sectors with 0 in every byte. The address fields are in the
;; MIG's RAM, from the fourth page on, one page each.
;; Out: carry = clear, X = 12
.proc WriteTrack
    bit Mig::FirstPage
    bit Mig::NextPage
    bit Mig::NextPage
    bit Mig::NextPage
    lda Iwm::LoadLatch

    ; The first gap has 256 groups of sync bytes, the others 12.
    ldx #0
    lda #$FF
    sta Iwm::WriteMode

    ;; The next group of five sync bytes, which take the time of four nibbles.
    NextSync:
    lda #$3F

    ;; Waits until the controller can take the byte.
    WaitSync1:
    bit Iwm::DataLatch
    bpl WaitSync1
    sta Iwm::LoadLatch
    lda #$CF

    ;; Waits until the controller can take the byte.
    WaitSync2:
    bit Iwm::DataLatch
    bpl WaitSync2
    sta Iwm::LoadLatch
    lda #$F3

    ;; Waits until the controller can take the byte.
    WaitSync3:
    bit Iwm::DataLatch
    bpl WaitSync3
    sta Iwm::LoadLatch
    lda #$FC

    ;; Waits until the controller can take the byte.
    WaitSync4:
    bit Iwm::DataLatch
    bpl WaitSync4
    sta Iwm::LoadLatch
    lda #$FF

    ;; Waits until the controller can take the byte.
    WaitSync5:
    bit Iwm::DataLatch
    bpl WaitSync5
    sta Iwm::LoadLatch
    dex
    bne NextSync

    ; The address field.
    lda #$D5

    ;; Waits until the controller can take the mark's first byte.
    WaitMark1:
    bit Iwm::DataLatch
    bpl WaitMark1
    sta Iwm::LoadLatch
    lda #$AA

    ;; Waits until the controller can take the mark's second byte.
    WaitMark2:
    bit Iwm::DataLatch
    bpl WaitMark2
    sta Iwm::LoadLatch
    lda #$96

    ;; Waits until the controller can take the mark's third byte.
    WaitMark3:
    bit Iwm::DataLatch
    bpl WaitMark3
    sta Iwm::LoadLatch
    lda Mig::FoundTrack

    ;; Waits until the controller can take the track.
    WaitTrack:
    bit Iwm::DataLatch
    bpl WaitTrack
    sta Iwm::LoadLatch
    lda Mig::FoundSector

    ;; Waits until the controller can take the sector.
    WaitSector:
    bit Iwm::DataLatch
    bpl WaitSector
    sta Iwm::LoadLatch
    lda Mig::FoundSide

    ;; Waits until the controller can take the side.
    WaitSide:
    bit Iwm::DataLatch
    bpl WaitSide
    sta Iwm::LoadLatch
    lda Mig::FoundFormat

    ;; Waits until the controller can take the format.
    WaitFormat:
    bit Iwm::DataLatch
    bpl WaitFormat
    sta Iwm::LoadLatch
    lda Mig::FoundChecksum

    ;; Waits until the controller can take the checksum.
    WaitFieldChecksum:
    bit Iwm::DataLatch
    bpl WaitFieldChecksum
    sta Iwm::LoadLatch
    lda #$DE

    ;; Waits until the controller can take the first byte of the end.
    WaitFieldEnd1:
    bit Iwm::DataLatch
    bpl WaitFieldEnd1
    sta Iwm::LoadLatch
    lda #$AA

    ;; Waits until the controller can take the second byte of the end.
    WaitFieldEnd2:
    bit Iwm::DataLatch
    bpl WaitFieldEnd2
    sta Iwm::LoadLatch

    ; Five sync bytes more, after another $FF.
    lda #$FF

    ;; Waits until the controller can take the byte.
    WaitGap1:
    bit Iwm::DataLatch
    bpl WaitGap1
    sta Iwm::LoadLatch
    lda #$3F

    ;; Waits until the controller can take the byte.
    WaitGap2:
    bit Iwm::DataLatch
    bpl WaitGap2
    sta Iwm::LoadLatch
    lda #$CF

    ;; Waits until the controller can take the byte.
    WaitGap3:
    bit Iwm::DataLatch
    bpl WaitGap3
    sta Iwm::LoadLatch
    lda #$F3

    ;; Waits until the controller can take the byte.
    WaitGap4:
    bit Iwm::DataLatch
    bpl WaitGap4
    sta Iwm::LoadLatch
    lda #$FC

    ;; Waits until the controller can take the byte.
    WaitGap5:
    bit Iwm::DataLatch
    bpl WaitGap5
    sta Iwm::LoadLatch
    lda #$FF

    ;; Waits until the controller can take the byte.
    WaitGap6:
    bit Iwm::DataLatch
    bpl WaitGap6
    sta Iwm::LoadLatch

    ; The data field: its mark, the sector, and 703 nibbles of 0.
    lda #$D5

    ;; Waits until the controller can take the mark's first byte.
    WaitDataMark1:
    bit Iwm::DataLatch
    bpl WaitDataMark1
    sta Iwm::LoadLatch
    lda #$AA

    ;; Waits until the controller can take the mark's second byte.
    WaitDataMark2:
    bit Iwm::DataLatch
    bpl WaitDataMark2
    sta Iwm::LoadLatch
    lda #$AD

    ;; Waits until the controller can take the mark's third byte.
    WaitDataMark3:
    bit Iwm::DataLatch
    bpl WaitDataMark3
    sta Iwm::LoadLatch
    ldx #3
    lda Mig::FoundSector

    ;; Waits until the controller can take the sector.
    WaitDataSector:
    bit Iwm::DataLatch
    bpl WaitDataSector
    sta Iwm::LoadLatch
    ldy #$BA
    lda #ENCODED_ZERO

    ;; Waits until the controller can take the byte.
    WaitZero:
    bit Iwm::DataLatch
    bpl WaitZero
    sta Iwm::LoadLatch
    dey
    bne WaitZero

    ;; Waits until the controller can take the byte. This one makes up for the time that the outer loop takes.
    WaitZero2:
    bit Iwm::DataLatch
    bpl WaitZero2
    sta Iwm::LoadLatch
    dex
    bne WaitZero

    ;; Waits until the controller can take the byte.
    WaitZero3:
    bit Iwm::DataLatch
    bpl WaitZero3
    sta Iwm::LoadLatch

    ; On to the next sector's page.
    bit Mig::NextPage

    ;; Waits until the controller can take the byte.
    WaitZero4:
    bit Iwm::DataLatch
    bpl WaitZero4
    sta Iwm::LoadLatch
    lda #$DE
    ldx #$0C

    ;; Waits until the controller can take the first byte of the end.
    WaitEnd1:
    bit Iwm::DataLatch
    bpl WaitEnd1
    sta Iwm::LoadLatch
    lda #$AA

    ;; Waits until the controller can take the second byte of the end.
    WaitEnd2:
    bit Iwm::DataLatch
    bpl WaitEnd2
    sta Iwm::LoadLatch

    ; A page that has 0 for the track's nibble comes after the last sector.
    lda #$FF
    ldy Mig::FoundTrack
    beq LastByte

    ;; Waits until the controller can take the byte.
    WaitNext:
    bit Iwm::DataLatch
    bpl WaitNext
    sta Iwm::LoadLatch
    jmp NextSync

    ;; The track is done.
    LastByte:
    bit Iwm::DataLatch
    bpl LastByte
    sta Iwm::LoadLatch

    ;; Waits until the controller has written the last byte.
    WaitEmpty:
    lda Iwm::DataLatch
    asl a
    bmi WaitEmpty
    lda Iwm::ReadMode
    clc
    rts
.endproc

.endscope
