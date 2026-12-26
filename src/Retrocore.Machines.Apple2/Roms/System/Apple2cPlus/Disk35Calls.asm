; retrocore: style=strict
;; The commands of the IIc Plus's 3.5-inch drives, $E603-$E973, and the calls to unit 0.

.scope Disk35 continued

;; Finds the units: the drive inside, which is always unit 1, then up to two 3.5-inch drives outside, and then the
;; devices on SmartPort's bus. A disk in a 3.5-inch drive that has no address field to read is ejected, unless
;; <Disk35::CheckDisk> finds that it is protected.
;; Out: carry = clear, Mig::UnitKinds = the units
;; Out: Mig::DriveCount = the number of 3.5-inch drives
.proc FindDrives
    ; The interleave of a disk that is formatted from now on.
    bit Mig::FirstPage
    lda #INTERLEAVE
    sta Mig::Interleave
    jsr Mig::Reset
    lda #16 - 1
    sta WaitsLeft

    ;; Waits 0.4 seconds: 1.5 ms, and then 15 times 25.6 ms.
    WaitDrives:
    jsr Disk525::WaitTenths
    dec WaitsLeft
    bpl WaitDrives
    jsr UseController::Drives
    bit Iwm::SelectDrive1
    bit Iwm::MotorOn
    jsr CheckDisk
    lda #Mig::KIND_35 | 1
    sta Mig::UnitKinds
    ldy #1
    txa
    bmi LookOnBus
    iny

    ; There is one outside. Looks for a second.
    tya
    ora #Mig::KIND_35
    sta Mig::UnitKinds - 1,y
    sta Mig::SelectOther
    bit Iwm::MotorOff
    bit Iwm::SelectDrive2
    sta Mig::Select35
    bit Iwm::MotorOn
    jsr CheckDisk
    txa
    bmi LookOnBus
    iny
    tya
    ora #Mig::KIND_35
    sta Mig::UnitKinds - 1,y

    ;; Y is the number of the drives.
    LookOnBus:
    sty Mig::DriveCount
    jsr Mig::Reset
    clc
    bit Mig::FirstPage
    php
    sei
    ldy #5
    sty SmartPort::Port

    ; This makes it ProDOS's call.
    lda #$FF
    sta SmartPort::Port5CallKind
    sta Mig::SelectOutside
    sta Mig::SelectOther
    lda #0
    jsr SmartPort::FindDevices
    plp
    bit Mig::FirstPage
    ldy Mig::DriveCount
    bit Iwm::MotorOff
    ldx ExpansionRomSlot
    lda SmartPort::DeviceCount - $C0,x
    beq ClearUnits
    sec
    sbc Mig::DriveCount
    beq ClearUnits
    tax

    ;; The devices on the bus come after the drives.
    NextDevice:
    iny
    tya
    sta Mig::UnitKinds - 1,y
    cpy #SmartPort::KNOWN_UNITS - 1
    bcs EndUnits
    dex
    bne NextDevice

    ;; No more units. This skips the entry after the last device's, which stays as it was.
    EndUnits:
    iny
    lda #0

    ;; Clears what follows, up to the byte after <Mig::LastDrive525>.
    ClearUnits:
    sta Mig::UnitKinds,y
    iny
    cpy #Mig::UNIT_KINDS_END
    bcc ClearUnits
    ldy Mig::DriveCount
    sty SmartPort::CalledUnit
    beq Done

    ;; Looks at the disk in each 3.5-inch drive, last drive first.
    NextDrive:
    jsr UseController
    jsr StartDrive
    lda #SECTOR_TRIES
    sta TriesLeft
    php
    jsr CheckDisk
    bcs NextDisk

    ;; Looks for an address field.
    FindField:
    jsr FindAddressField
    bcc NextDisk
    cmp #SmartPort::ERROR_IO
    bne NextDisk
    dec TriesLeft
    bne FindField
    jsr Eject

    ;; The disk stays, or is out.
    NextDisk:
    plp
    dec SmartPort::CalledUnit
    bne NextDrive

    ;; All drives are done. The branch to here is never taken, as unit 1 is always there.
    Done:
    clc
    rts
.endproc

;; Finds out if a drive has a disk, for a 5.25-inch drive too.
;; In: Mig::Drive = the drive, for a 5.25-inch one; SmartPort::CalledUnit = the unit, for a 3.5-inch one
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the disk's number of blocks, low byte first
.proc Status
    bit Mig::Drive
    bvc Drive35
    jmp Disk525::Status

    ;; A 3.5-inch drive.
    Drive35:
    jsr StartDrive
    jsr CheckDisk
    bit Iwm::Phase2Off
    jmp Format::GiveSize
.endproc

;; Reads a block. Its tags go to the MIG's RAM, or with `Read` to the buffer.
;; In: SmartPort::Parameters = the block, SmartPort::Buffer = the buffer
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes, low byte first, without an error
.proc ReadBlock
    jsr PrepareBlock
    bcs Return
    lda #SECTOR_TRIES
    sta TriesLeft

    ;; Looks for the block's sector.
    Again:
    bit Mig::FirstPage
    php
    lda Mig::SectorNibble
    sta WantedSector
    jsr FindAddressField
    bcs NotFound
    lda Mig::FoundSector
    eor Mig::FieldSector
    bne TryAgain
    jsr ReadDataField
    bcs TryAgain
    bit Mig::FirstPage
    plp
    jsr DecodeBlock
    bcs CountTry

    ; X and Y are the bytes of a block.
    ldy #>SmartPort::BLOCK_SIZE
    lda #<SmartPort::BLOCK_SIZE
    tax
    clc

    ;; Returns.
    Return:
    rts

    ;; There is no field, or it is another track's: then the head goes from there to the right one.
    NotFound:
    bne TryAgain
    plp
    ldx Mig::Drive
    lda Mig::FoundSide
    lsr a
    lda Mig::FoundTrack
    bcc SetTrack
    ora #$40

    ;; A is the track where the head is.
    SetTrack:
    sta Mig::HeadTracks,x
    jsr MoveHead
    clc
    bcc CountTry

    ;; Not the right sector, or an error.
    TryAgain:
    plp

    ;; Another try, while there is one left.
    CountTry:
    dec TriesLeft
    bne Again
    bra WriteBlock::Failed
.endproc

;; Writes a block, with the tags in the MIG's RAM or, for `Write`, those from the buffer.
;; In: SmartPort::Parameters = the block, SmartPort::Buffer = the buffer
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes, low byte first, without an error
.proc WriteBlock
    jsr PrepareBlock
    bcs Return
    jsr EncodeBlock
    lda #SECTOR_TRIES
    sta TriesLeft

    ;; Looks for the block's sector.
    Again:
    bit Mig::FirstPage
    php
    lda Mig::SectorNibble
    sta WantedSector
    jsr FindAddressField
    bcs NotFound
    lda Mig::FoundSector
    eor Mig::FieldSector
    bne TryAgain
    jsr WriteDataField
    plp
    ldy #>SmartPort::BLOCK_SIZE
    lda #<SmartPort::BLOCK_SIZE
    tax
    clc
    rts

    ;; There is no field, or it is another track's: then the head goes from there to the right one.
    NotFound:
    bne TryAgain
    plp
    ldx Mig::Drive
    lda Mig::FoundSide
    lsr a
    lda Mig::FoundTrack
    bcc SetTrack
    ora #$40

    ;; A is the track where the head is.
    SetTrack:
    sta Mig::HeadTracks,x
    jsr MoveHead
    clc
    bcc CountTry

    ;; Not the right sector, or an error.
    TryAgain:
    plp

    ;; Another try, while there is one left.
    CountTry:
    dec TriesLeft
    bne Again

    ;; The tries are over.
    Failed:
    lda #SmartPort::ERROR_IO
    sec

    ;; Returns.
    Return:
    rts
.endproc

;; Gets ready to read or write a block: starts the drive, looks at its disk, and moves the head.
;; In: SmartPort::Parameters = the block
;; Out: Mig::FieldTrack, Mig::FieldSector, Mig::FieldSide = its place, Mig::SectorNibble = its sector's nibble
;; Out: A = the error, carry = set for an error
.proc PrepareBlock
    jsr StartDrive
    jsr FindPlace
    jsr CheckDisk
    bcs Return
    ldx Mig::FieldSector
    lda NibbleCodes,x
    sta Mig::SectorNibble

    ; There are 1,600 blocks. This lets through those from 1,792 on whose number's low byte is below $40.
    lda SmartPort::Parameters + 2
    bne NoBlock
    lda SmartPort::Parameters + 1
    cmp #>BLOCKS
    bcc Move
    lda SmartPort::Parameters
    cmp #<BLOCKS
    bcs NoBlock

    ;; The disk has the block, or it was let through.
    Move:
    jsr MoveHead
    clc

    ;; Returns.
    Return:
    rts

    ;; There is no such block.
    NoBlock:
    lda #SmartPort::ERROR_BAD_BLOCK
    sec
    rts
.endproc

;; Formats a disk, with the interleave that `Init` has set, 4.
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the number of blocks, low byte first, without an error
.proc Format
    lda #0
    sta SmartPort::Parameters
    sta SmartPort::Parameters + 1
    jsr StartDrive
    jsr CheckDisk
    bcs Return
    jsr SelectHead
    jsr ClearPhases
    pha
    lda #60

    ;; Waits 0.3 seconds for the motor's speed.
    WaitSpeed:
    jsr WaitFive
    dec a
    bne WaitSpeed
    pla

    ; The head is somewhere: it goes as far as there are tracks.
    ldx Mig::Drive
    lda #TRACKS - 1
    sta Mig::HeadTracks,x

    ;; The next track: one side, and then the other.
    NextTrack:
    jsr FindPlace
    jsr MoveHead
    jsr MakeInterleave
    jsr MakeAddressFields
    php
    sei
    jsr WriteTrack
    jsr CheckTrack
    bcc Right
    plp
    lda #SmartPort::ERROR_IO
    sec
    bcs Return

    ;; The track is right.
    Right:
    plp
    jsr NextSide
    bne NextTrack
    lda #0
    clc

    ;; Gives the number of blocks.
    GiveSize:
    ldy #>BLOCKS
    ldx #<BLOCKS

    ;; Returns.
    Return:
    rts
.endproc

.endscope

.scope SmartPort continued

;; `Status`, for unit 0 and both kinds of drives. Code 0 is the status, and a drive has code 3 too: what it is.
;; In: CalledUnit = the unit, Parameters = the code
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, low byte first, without an error
.proc GiveStatus
    ldy CalledUnit
    bne DriveStatus
    ldx Parameters
    bne BadCode
    ldx ExpansionRomSlot
    lda #2
    cpx #>DISK_525_PAGE
    beq GiveCount
    lda DeviceCount - $C0,x

    ;; A is the number of units.
    GiveCount:
    sta (Buffer),y
    ldx #STATUS_SIZE
    lda #0

    ;; The rest is 0.
    NextZero:
    iny
    sta (Buffer),y
    cpy #STATUS_SIZE - 1
    bne NextZero
    tay
    clc
    rts

    ;; A drive's status.
    DriveStatus:
    lda Parameters
    beq GiveDriveStatus
    cmp #STATUS_DEVICE
    beq GiveDevice

    ;; There is no such code.
    BadCode:
    lda #ERROR_BAD_CONTROL
    sec
    rts
.endproc

;; `Open` and `Close`, which are for devices with characters.
;; Out: A = <SmartPort::ERROR_BAD_COMMAND>, carry = set
.proc NoCommand
    lda #ERROR_BAD_COMMAND
    sec
    rts
.endproc

;; Gives a drive's status: its byte and the number of blocks.
;; In: CalledUnit = the unit
;; Out: A = 0, carry = clear, X, Y = the count of bytes, low byte first
.proc GiveDriveStatus
    jsr Disk35::Status
    jsr GiveDriveBytes
    tay
    ldx #4
    clc
    rts
.endproc

;; Gives what a drive is: its status and number of blocks, its name, its type and its version.
;; In: CalledUnit = the unit
;; Out: A = 0, carry = clear, X, Y = the count of bytes, low byte first
.proc GiveDevice
    jsr Disk35::Status
    jsr GiveDriveBytes
    bcs Copy
    lda #Device525 - Device35

    ;; X is the place of the drive's bytes.
    Copy:
    tax

    ;; The next byte. A 5.25-inch drive's are 9 less than those that are given, and the code after them goes with them.
    NextByte:
    iny
    lda Device35,x
    sta (Buffer),y
    inx
    cpy #DEVICE_SIZE - 1
    bcc NextByte
    clc
    ldy #0
    tya
    ldx #DEVICE_SIZE
    rts
.endproc

;; Gives a drive's status byte and number of blocks.
;; In: A = the error or 0 from <Disk35::Status>, carry = set for an error, X = the number of blocks, low byte
;; Out: A = 0, Y = 3, carry = set for a 3.5-inch drive
;; Keeps: X
.proc GiveDriveBytes
    ; With the carry added, bit 4 of the error is set for no disk alone, and bit 2 for a protected one.
    adc #0
    and #STATUS_DISK_IN | STATUS_PROTECTED
    eor #STATUS_DRIVE
    ldy #0
    sta (Buffer),y
    iny
    txa
    sta (Buffer),y
    lda #>Disk35::BLOCKS
    cpx #<Disk35::BLOCKS
    beq GiveHigh
    lda #>Disk525::BLOCKS

    ;; A is the high byte.
    GiveHigh:
    iny
    sta (Buffer),y
    iny
    lda #0
    sta (Buffer),y
    rts
.endproc

;; `Control`. Code 0, the reset, does nothing, and code 4 ejects a 3.5-inch disk.
;; In: CalledUnit = the unit, Parameters = the code
;; Out: A = the error or 0, carry = set for an error
.proc Control
    clc
    lda CalledUnit
    beq BadCode
    bit Mig::Drive
    lda Parameters
    bvs CheckReset
    eor #CONTROL_EJECT
    beq Disk35::Eject
    eor #CONTROL_EJECT

    ;; Only code 0 is left.
    CheckReset:
    bne BadCode
    tay
    tax
    rts

    ;; There is no such code.
    BadCode:
    lda #ERROR_BAD_CONTROL
    sec
    rts
.endproc

.endscope

.scope Disk35 continued

;; Ejects a disk, and waits up to 2 seconds until it is out.
;; Out: carry = clear
;; Keeps: Y
.proc Eject
    jsr StartDrive

    ; Register 9 turns the motor off.
    bit Iwm::Phase2On
    bit Iwm::Phase1On
    bit Iwm::Phase0Off
    bit Mig::Select35
    bit Iwm::Phase3On
    bit Iwm::Phase3Off
    lda #0
    jsr Disk525::WaitTenths

    ; Register 13 ejects.
    bit Iwm::Phase0On
    bit Iwm::Phase3On
    bit Iwm::Phase3Off
    jsr ClearPhases
    phy
    ldy #80

    ;; Looks at register 2, which has a 1 for no disk, every 25 ms.
    WaitOut:
    lda #0
    jsr Disk525::WaitTenths
    bit Iwm::Phase0Off
    bit Iwm::Phase1Off
    bit Iwm::Phase2Off
    bit Mig::SelectOther
    bit Iwm::LoadLatch
    bit Iwm::ReadMode
    bmi Out
    dey
    bne WaitOut

    ;; The disk is out, or doesn't come.
    Out:
    bit Iwm::MotorOff
    ply
    clc
    rts
.endproc

.endscope

.scope SmartPort continued

;; `Init`, for unit 0 alone.
;; In: CalledUnit = the unit
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = 0, without an error
.proc Init
    lda CalledUnit
    beq FindUnits
    lda #ERROR_BAD_UNIT
    sec
    bcs Return

    ;; Unit 0.
    FindUnits:
    jsr Disk35::FindDrives
    lda #0
    tax
    tay
    clc

    ;; Returns.
    Return:
    rts
.endproc

.endscope

.scope Disk35 continued

;; `Read`: a block with its tags, which come before it.
;; In: SmartPort::Parameters = the count of bytes, <Disk35::TAGGED_BLOCK_SIZE>, and then the block
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes, low byte first, without an error
.proc ReadTagged
    jsr PrepareTagged
    bcs SmartPort::Control::BadCode
    jsr ReadBlock
    ldx #<TAGGED_BLOCK_SIZE
    rts
.endproc

;; `Write`: a block with its tags, which come before it.
;; In: SmartPort::Parameters = the count of bytes, <Disk35::TAGGED_BLOCK_SIZE>, and then the block
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes, low byte first, without an error
.proc WriteTagged
    jsr PrepareTagged
    bcs SmartPort::Control::BadCode
    jsr WriteBlock
    ldx #<TAGGED_BLOCK_SIZE
    rts
.endproc

;; Checks the count of `Read` or `Write`, and changes the parameters to those of a block.
;; In: SmartPort::Parameters = the count of bytes, and then the block
;; Out: carry = set for another count than <Disk35::TAGGED_BLOCK_SIZE>
;; Out: SmartPort::Buffer = 244 less, SmartPort::Parameters = the block
.proc PrepareTagged
    lda SmartPort::Parameters
    sec
    eor #<TAGGED_BLOCK_SIZE
    bne Return
    lda SmartPort::Parameters + 1
    eor #>TAGGED_BLOCK_SIZE
    bne Return

    ; The tags are the last 12 bytes of the first page that the block's code goes through.
    lda SmartPort::Buffer
    sec
    sbc #<-TAG_SIZE
    sta SmartPort::Buffer
    lda SmartPort::Buffer + 1
    sbc #0
    sta SmartPort::Buffer + 1
    lda SmartPort::Parameters + 2
    sta SmartPort::Parameters
    lda SmartPort::Parameters + 3
    sta SmartPort::Parameters + 1
    lda SmartPort::Parameters + 4
    sta SmartPort::Parameters + 2
    clc

    ;; Returns.
    Return:
    rts
.endproc

.endscope

.scope SmartPort continued

;; The routines for ProDOS's commands with a 3.5-inch drive, low bytes: Status, ReadBlock, WriteBlock and Format.
ProDosRoutines35:
    .byte <Disk35::Status, <Disk35::ReadBlock, <Disk35::WriteBlock, <Disk35::Format

;; The high bytes of <SmartPort::ProDosRoutines35>.
ProDosRoutines35High:
    .byte >Disk35::Status, >Disk35::ReadBlock, >Disk35::WriteBlock, >Disk35::Format

;; The routines for SmartPort's commands with a 3.5-inch drive, low bytes, in the commands' order.
Routines35:
    .byte <GiveStatus, <Disk35::ReadBlock, <Disk35::WriteBlock, <Disk35::Format, <Control
    .byte <Init, <NoCommand, <NoCommand, <Disk35::ReadTagged, <Disk35::WriteTagged

;; The high bytes of <SmartPort::Routines35>.
Routines35High:
    .byte >GiveStatus, >Disk35::ReadBlock, >Disk35::WriteBlock, >Disk35::Format, >Control
    .byte >Init, >NoCommand, >NoCommand, >Disk35::ReadTagged, >Disk35::WriteTagged

; The names are plain ASCII.
.repeat 128, character
.charmap character, character
.endrepeat

;; What a 3.5-inch drive is: the length of its name, the name in 16 characters, its type, its subtype and its version.
Device35:
    .byte 8, "DISK 3.5        "
    .byte 1, 0
    .word $0100

;; The same for a 5.25-inch drive, but without the name's spaces.
Device525:
    .byte 7, "Disk II"
    .byte 0, $80
    .word $0100

; Text has bit 7 set again.
.repeat 128, character
.charmap character, character | $80
.endrepeat

.endscope
