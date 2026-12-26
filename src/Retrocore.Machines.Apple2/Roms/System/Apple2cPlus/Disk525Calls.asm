; retrocore: style=strict
;; The commands of the IIc Plus's 5.25-inch drives, $F3E5-$F72C, which give the disk's 35 tracks as 280 blocks, and the
;; tables that decode 3.5-inch disks, $F72D-$F7EC.

.scope Disk525 continued

;; Finds the block's sector: its address field, up to 32 fields long. When the head is on another track, or after 32
;; tries, the head is moved and the search goes on: once for each, at most. The caller's processor status is under the
;; return address.
;; In: Mig::Track525, Mig::Sector525 = the track and the sector; the head should be there
;; Out: carry = clear once the sector's data field comes next, with interrupts off
;; Out: carry = set, A = <SmartPort::ERROR_IO> when there is no such sector
.proc FindSector
    bit Mig::FirstPage
    lda #1
    sta Mig::SeeksLeft525

    ;; Starts to count the tries.
    StartTries:
    lda #FIND_TRIES
    sta Mig::FindTries525

    ;; The next field.
    NextTry:
    jsr ReadAddressField
    bcs TryAgain
    lda Mig::FoundTrack525
    cmp Mig::Track525
    bne WrongTrack
    lda Mig::FoundSector525
    cmp Mig::Sector525
    bne TryAgain
    clc
    rts

    ;; It is on another track, where the head is.
    WrongTrack:
    dec Mig::SeeksLeft525
    bmi Failed

    ;; Moves the head from the track in A.
    MoveFrom:
    ldx Mig::Drive
    sta Mig::HeadTracks525 - FIRST_DRIVE,x

    ;; Moves the head to the block's track.
    MoveToTrack:
    lda Mig::Track525
    jsr SeekTrack
    jmp StartTries

    ;; Not the right sector, or an error: the caller's interrupts are let through before the next try.
    TryAgain:
    tsx
    inx
    inx
    inx
    lda Stack,x
    pha
    plp
    dec Mig::FindTries525
    bne NextTry
    bit Mig::SeeksLeft525
    bmi Failed
    lda #$FF
    sta Mig::SeeksLeft525

    ; No try found the sector: the head goes six tracks out and back.
    lda Mig::Track525
    sec
    sbc #6
    bpl MoveAway

    ; Below track 6 it goes six tracks out too, and the next field says where it is.
    adc #2 * 6
    ldx Mig::Drive
    sta Mig::HeadTracks525 - FIRST_DRIVE,x
    lda Mig::Track525
    jsr SeekTrack
    jsr ReadAddressField
    bcs Failed
    lda Mig::FoundTrack525
    jmp MoveFrom

    ;; Moves the head there and back.
    MoveAway:
    jsr SeekTrack
    jmp MoveToTrack

    ;; There is no such sector.
    Failed:
    lda #SmartPort::ERROR_IO
    sec
    rts
.endproc

;; Finds the block's track and first sector, and moves the head there. The second sector is two further.
;; In: SmartPort::Parameters = the block
;; Out: Mig::Track525, Mig::Sector525 = the place
;; Out: carry = set for an error, with A = <SmartPort::ERROR_BAD_BLOCK>
.proc FindPlace
    lda SmartPort::Parameters
    and #7
    asl a

    ; Twice the block's number in the track, with bit 3 brought round to bit 0: 0, 4, 8, 12, 1, 5, 9, 13.
    cmp #8
    rol a
    and #$0F
    sta Mig::Sector525
    lda SmartPort::Parameters + 1
    lsr a

    ; The track is the block's number divided by 8.
    bne NoBlock
    lda SmartPort::Parameters
    ror a
    lsr a
    lsr a
    cmp #TRACKS
    bcs NoBlock
    sta Mig::Track525
    jmp SeekTrack

    ;; There is no such block.
    NoBlock:
    lda #SmartPort::ERROR_BAD_BLOCK
    sec
    rts
.endproc

;; Finds out if the disk is protected.
;; Out: carry = set and A = <SmartPort::ERROR_WRITE_PROTECTED> when it is; otherwise carry = clear and A = 0
;; Keeps: X, Y
.proc CheckProtection
    bit Iwm::LoadLatch
    lda Iwm::ReadMode
    bit Iwm::DataLatch
    bit Iwm::ReadMode
    asl a
    lda #0
    bcc Return
    lda #SmartPort::ERROR_WRITE_PROTECTED

    ;; Returns.
    Return:
    rts
.endproc

;; Moves the head to track 0, from wherever it is.
;; In: Mig::Drive = the drive
;; Out: carry = clear
.proc FindTrack0
    ldx Mig::Drive
    lda #MOST_TRACKS
    sta Mig::HeadTracks525 - FIRST_DRIVE,x
    lda #0
    ; Falls into SeekTrack.
.endproc

;; Moves the head to a track.
;; In: A = the track, Mig::Drive = the drive
;; Out: carry = clear, Mig::HeadTracks525 = the track, for the drive
.proc SeekTrack
    ldx Mig::Drive
    ldy Mig::HeadTracks525 - FIRST_DRIVE,x
    sta Mig::HeadTracks525 - FIRST_DRIVE,x
    sty HeadPlace
    asl HeadPlace
    asl a
    sta WantedPlace
    cmp HeadPlace
    beq SetPhase::Return
    lda #0
    sta StepsDone

    ;; The next step.
    NextStep:
    lda HeadPlace
    sta LastPlace
    sec
    sbc WantedPlace
    beq HeadThere
    bcs StepOut
    eor #$FF
    inc HeadPlace
    bcc GetSpeed

    ;; Out, to a lower track.
    StepOut:
    adc #<-2
    dec HeadPlace

    ;; A is one less than the steps that are left: the head starts and ends slowly.
    GetSpeed:
    cmp StepsDone
    bcc LimitSpeed
    lda StepsDone

    ;; A is the fewer of the steps done and the steps left after this one.
    LimitSpeed:
    cmp #STEP_TIMES
    bcs Step
    tay
    sec

    ;; The new phase goes on, and then the old one off.
    Step:
    jsr SetPhase
    lda OnTimes,y
    jsr WaitTenths
    lda LastPlace
    clc
    jsr SetPhase::ForPlace
    lda OffTimes,y
    jsr WaitTenths
    inc StepsDone
    bne NextStep

    ;; The head is there: waits 0.15 seconds.
    HeadThere:
    ldy #6

    ;; 25.6 ms: A is 0.
    WaitHead:
    jsr WaitTenths
    dey
    bne WaitHead
    clc
    ; Falls into SetPhase.
.endproc

;; Turns the phase of the head's place on or off.
;; In: HeadPlace = the place, carry = set for on
;; Out: carry = clear
;; Keeps: Y
.proc SetPhase
    lda HeadPlace

    ;; For the place in A.
    ForPlace:
    and #3
    rol a
    tax
    lda Iwm::Phase0Off,x

    ;; Returns.
    Return:
    clc
    rts
.endproc

;; Waits 0.1 milliseconds times A, or 25.6 ms for 0.
;; In: A = the time
;; Out: X = 0, A = 0, carry = set
;; Keeps: Y
.proc WaitTenths
    ldx #18

    ;; 5 cycles, 18 times.
    Turn:
    dex
    bne Turn
    nop
    sec
    sbc #1
    bne WaitTenths
    rts
.endproc

;; How long both phases are on in each step from a stop, in 0.1 milliseconds. The last goes for all that follow.
OnTimes:
    .byte 10, 48, 40, 36, 32, 30, 29, 28, 28

;; How many times <Disk525::OnTimes> has.
STEP_TIMES = * - OnTimes

;; How long the new phase then is on alone.
OffTimes:
    .byte 112, 44, 38, 34, 31, 30, 29, 28, 28

;; Gets a drive ready: gives it the disk controller, selects it, and looks for nibbles.
;; In: Mig::Drive = the drive
;; Out: A = the error or 0, carry = set for <SmartPort::ERROR_OFFLINE>, without nibbles, and for
;;     <SmartPort::ERROR_NO_DRIVE>, when the disk is protected too, as an absent drive's lines say; clear for
;;     <SmartPort::ERROR_WRITE_PROTECTED>
.proc StartDrive
    jsr Disk35::ClearPhases
    bit Iwm::LoadLatch
    lda Iwm::ReadMode
    bit Iwm::DataLatch
    bit Iwm::ReadMode

    ; The controller has the mode, with a motor on or not.
    and #SmartPort::IWM_MODE_BITS | SmartPort::IWM_MOTOR_ON
    cmp #IWM_MODE_525
    beq Select
    cmp #IWM_MODE_525 | SmartPort::IWM_MOTOR_ON
    clc
    beq Select
    lda #IWM_MODE_525
    bit SmartPort::Command
    bpl SetMode
    lda #IWM_MODE_FIND

    ;; A is the mode.
    SetMode:
    sta Mig::SelectOutside
    sta Mig::SelectOther
    jsr Disk35::SetIwmMode
    sec

    ;; Carry is set unless the motor was on.
    Select:
    ldx Mig::Drive
    lda Iwm::SelectDrive1 - FIRST_DRIVE,x
    bit Iwm::MotorOn
    bcs WaitMotor
    txa
    eor Mig::LastDrive525
    beq LookForNibbles

    ;; The motor starts, or that of another drive: waits 0.4 seconds.
    WaitMotor:
    stx Mig::LastDrive525
    ldy #16

    ;; Up to 25.6 ms.
    NextWait:
    jsr WaitTenths
    dey
    bne NextWait

    ;; Looks for nibbles.
    LookForNibbles:
    jsr CheckProtection
    ldx #64
    ldy #0

    ;; The next of 64 looks.
    NextLook:
    bit Iwm::DataLatch
    bpl LookDone
    iny

    ;; Goes on.
    LookDone:
    dex
    bne NextLook
    cpy #10
    bcs Ready
    tay
    bne NoDrive
    sec
    lda #SmartPort::ERROR_OFFLINE
    rts

    ;; There is no drive.
    NoDrive:
    sec
    lda #SmartPort::ERROR_NO_DRIVE
    rts

    ;; There are nibbles. A is 0, or <SmartPort::ERROR_WRITE_PROTECTED>.
    Ready:
    clc
    rts
.endproc

;; Formats a disk.
;; Out: A = the error or 0, carry = set for an error
.proc Format
    jsr StartDrive
    bcc Start

    ; A new disk has no nibbles.
    cmp #SmartPort::ERROR_OFFLINE
    sec
    bne Return

    ;; There is a drive.
    Start:
    jsr CheckProtection
    bcs Return
    jsr FindTrack0
    lda #0
    sta Mig::FieldChecksum525
    sta Mig::FieldTrack525
    lda #VOLUME
    sta Mig::FieldVolume525

    ;; The next track.
    NextTrack:
    php
    sei
    jsr WriteTrack
    jsr Status
    bcc TrackDone
    plp
    sec
    rts

    ;; The track has nibbles.
    TrackDone:
    plp
    inc Mig::FieldTrack525
    lda Mig::FieldTrack525
    cmp #TRACKS
    bcs Finish
    jsr SeekTrack
    jmp NextTrack

    ;; All tracks are done.
    Finish:
    lda #0
    jsr SeekTrack
    lda #0
    clc

    ;; Returns.
    Return:
    rts
.endproc

;; Formats a track: its sectors in order, with 0 in every byte.
;; In: Mig::FieldTrack525, Mig::FieldVolume525 = the track and the volume, Mig::FieldChecksum525 = 0
;; Out: carry = clear
.proc WriteTrack
    lda #0
    sta Mig::FieldSector525

    ; The first gap has 32 groups of sync bytes, the others 5.
    ldx #32
    bit Iwm::LoadLatch
    lda #$FF
    sta Iwm::WriteMode

    ;; Waits until the controller can take the byte.
    WaitFirst:
    bit Iwm::DataLatch
    bpl WaitFirst
    sta Iwm::LoadLatch

    ;; The next group of sync bytes.
    NextGroup:
    ldy #SYNC_SIZE - 1

    ;; The next sync byte.
    NextSync:
    lda SyncBytes,y

    ;; Waits until the controller can take the byte.
    WaitSync:
    bit Iwm::DataLatch
    bpl WaitSync
    sta Iwm::LoadLatch
    dey
    bpl NextSync
    dex
    bne NextGroup
    ldy #MARK_SIZE - 1

    ;; The next byte of the address field's mark.
    NextMark:
    lda AddressMark,y

    ;; Waits until the controller can take the byte.
    WaitMark:
    bit Iwm::DataLatch
    bpl WaitMark
    sta Iwm::LoadLatch
    dey
    bpl NextMark
    ldy #ADDRESS_FIELD_SIZE - 1

    ;; The next number of the field: the volume, the track, the sector, and the exclusive OR of the three.
    NextNumber:
    lda Mig::FieldChecksum525,y
    tax
    lsr a
    ora #PAIR_FILL

    ;; Waits until the controller can take the byte.
    WaitPair1:
    bit Iwm::DataLatch
    bpl WaitPair1
    sta Iwm::LoadLatch
    txa
    eor Mig::FieldChecksum525
    pha
    txa
    ora #PAIR_FILL

    ;; Waits until the controller can take the byte.
    WaitPair2:
    bit Iwm::DataLatch
    bpl WaitPair2
    sta Iwm::LoadLatch
    pla
    sta Mig::FieldChecksum525
    dey
    bpl NextNumber
    ldy #FIELD_GAP_SIZE - 1

    ;; The next byte of the field's end, the gap and the data field's mark, last first.
    NextGap:
    lda DataStart,y

    ;; Waits until the controller can take the byte.
    WaitGap:
    bit Iwm::DataLatch
    bpl WaitGap
    sta Iwm::LoadLatch
    dey
    bpl NextGap

    ; 343 nibbles of 0: the low bits, the bytes and the checksum.
    lda #Disk35::ENCODED_ZERO
    ldx #1
    ldy #LOW_BITS + 1

    ;; Waits until the controller can take the byte.
    WaitZero:
    bit Iwm::DataLatch
    bpl WaitZero
    sta Iwm::LoadLatch
    dey
    bne WaitZero
    dex
    bpl WaitZero
    ldx #5
    inc Mig::FieldSector525
    ldy #DATA_END_SIZE - 1

    ;; The next byte of the data field's end, last first.
    NextEnd:
    lda DataEnd,y

    ;; Waits until the controller can take the byte.
    WaitEnd:
    bit Iwm::DataLatch
    bpl WaitEnd
    sta Iwm::LoadLatch
    dey
    bpl NextEnd
    lda Mig::FieldSector525
    and #SECTORS - 1
    beq Finish
    jmp NextGroup

    ;; The last sector is done.
    Finish:
    bit Iwm::ReadMode
    sta Mig::FieldSector525
    clc
    rts
.endproc

;; Reads a block.
;; In: SmartPort::Parameters = the block, SmartPort::Buffer = the buffer
;; Out: A = the error or 0, carry = set for an error
.proc ReadBlock
    jsr StartDrive
    bcs Return
    lda #READ_TRIES
    sta Mig::ReadTries525

    ;; A try.
    NextTry:
    jsr FindPlace
    bcs ReturnError
    php
    jsr FindSector
    bcs Error
    jsr ReadDataField
    bcs TryAgain
    plp
    inc Mig::Sector525
    inc Mig::Sector525

    ; The second sector goes to the buffer's second page.
    inc SmartPort::Buffer + 1
    php
    jsr FindSector
    bcs Error
    jsr ReadDataField
    bcc Finish
    dec SmartPort::Buffer + 1

    ;; The data field was wrong: tries again, unless the head has been moved because no try found the sector.
    TryAgain:
    plp
    dec Mig::ReadTries525
    bmi Failed
    bit Mig::FirstPage
    lda Mig::SeeksLeft525
    bpl NextTry

    ;; The tries are over.
    Failed:
    lda #SmartPort::ERROR_IO
    sec

    ;; Returns.
    Return:
    rts

    ;; Both sectors are right.
    Finish:
    plp
    lda #0
    rts

    ;; The sector was not found.
    Error:
    plp
    sec

    ;; Returns with the error in A.
    ReturnError:
    rts
.endproc

;; Writes a block.
;; In: SmartPort::Parameters = the block, SmartPort::Buffer = the buffer
;; Out: A = the error or 0, carry = set for an error
.proc WriteBlock
    jsr StartDrive
    bcs Return
    jsr CheckProtection
    bcs Return
    jsr FindPlace
    bcs Return
    jsr EncodeLowBits
    php
    jsr FindSector
    bcs Error
    jsr WriteDataField
    plp

    ; The second sector comes from the buffer's second page.
    inc SmartPort::Buffer + 1
    inc Mig::Sector525
    inc Mig::Sector525
    jsr EncodeLowBits
    php
    jsr FindSector
    bcs Error
    jsr WriteDataField
    plp
    lda #0
    clc

    ;; Returns.
    Return:
    rts

    ;; The sector was not found.
    Error:
    plp
    sec
    rts
.endproc

;; Finds out if a drive has a disk and can write it.
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the disk's number of blocks, low byte first
.proc Status
    jsr StartDrive
    bcs GiveSize
    jsr CheckProtection

    ;; Gives the number of blocks.
    GiveSize:
    ldx #<BLOCKS
    ldy #>BLOCKS
    rts
.endproc

;; The routines for ProDOS's commands with a 5.25-inch drive, low bytes: <Disk525::Status>,
;; <Disk525::ReadBlock>, <Disk525::WriteBlock> and <Disk525::Format>.
ProDosRoutines:
    .byte <Status, <ReadBlock, <WriteBlock, <Format

;; The high bytes of <Disk525::ProDosRoutines>.
ProDosRoutinesHigh:
    .byte >Status, >ReadBlock, >WriteBlock, >Format

;; The routines for SmartPort's commands with a 5.25-inch drive, low bytes, in the commands' order. Open and those after
;; it give <SmartPort::ERROR_BAD_CONTROL>.
Routines:
    .byte <SmartPort::GiveStatus, <ReadBlock, <WriteBlock, <Format, <SmartPort::Control
    .byte <SmartPort::Init
    .repeat 4
    .byte <SmartPort::GiveStatus::BadCode
    .endrepeat

;; The high bytes of <Disk525::Routines>.
RoutinesHigh:
    .byte >SmartPort::GiveStatus, >ReadBlock, >WriteBlock, >Format, >SmartPort::Control
    .byte >SmartPort::Init
    .repeat 4
    .byte >SmartPort::GiveStatus::BadCode
    .endrepeat

.endscope

.scope Disk35 continued

;; The two high bits of a group's first byte, by the six bits of the group's first nibble.
HighBitsOfFirst:
.repeat 64, bits
    .byte (bits << 2) & HIGH_BITS
.endrepeat

;; The two high bits of a group's second byte, by the six bits of the group's first nibble.
HighBitsOfSecond:
.repeat 64, bits
    .byte (bits << 4) & HIGH_BITS
.endrepeat

;; The two high bits of a group's third byte, by the six bits of the group's first nibble.
HighBitsOfThird:
.repeat 64, bits
    .byte (bits << 6) & HIGH_BITS
.endrepeat

.endscope
