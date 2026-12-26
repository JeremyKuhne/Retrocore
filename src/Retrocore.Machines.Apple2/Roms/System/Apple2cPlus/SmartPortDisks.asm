; retrocore: style=strict
;; The calls to the disk port of the IIc Plus, $E364-$E602: finding the unit and its driver, the end of a
;; call, and the address fields for a format.

.scope SmartPort continued

;; Performs a call to a unit of the disk port, for the first bank's `SmartPort::Call`.
;;
;; The parameters go to page zero, whose bytes from <Mig::SavedPage> on come back at the end. A 3.5-inch drive's unit
;; goes to its driver, and others to SmartPort's bus. Port 6 only has the 5.25-inch drives.
;; In: A = $80 for ProDOS's call or 0 for SmartPort's, X = the switch that puts the program's language card back
;; In: ExpansionRomSlot = $C5 or $C6
;; Out: Port5CallKind = the error or 0, FinalX = what the program gets in X, Y = what it gets in Y
.proc Perform
    php
    sei
    asl a
    php
    stx Mig::LanguageCardSwitch
    jsr SavePageZero
    bit Mig::FirstPage
    lda ExpansionRomSlot
    and #$0F

    tax

    ; Bit 7 is set for ProDOS's call.
    ror Port5CallKind
    bmi FromProDos

    ; SmartPort's call: the program's return address, which 3 bytes follow.
    tsx
    inx
    inx
    inx
    inx
    inx
    inx
    inx
    lda Stack,x
    sta ListPointer
    clc
    adc #3
    sta Stack,x
    inx
    lda Stack,x
    sta ListPointer + 1
    adc #0
    sta Stack,x
    jsr ReadParameters
    bcs Checked

    ; Unit 0 has three commands.
    ldx CalledUnit
    bne Right
    ldx Command
    beq Right
    cpx #COMMAND_CONTROL
    beq Right
    cpx #COMMAND_INIT
    beq Right
    lda #ERROR_BAD_UNIT
    sec
    bra Checked

    ;; The call can go on.
    Right:
    clc

    ;; Carry is set for an error, with its number in A.
    Checked:
    pha
    lda ExpansionRomSlot
    and #$0F
    tax
    pla
    bcc GetUnit
    jmp EndBadCall

    ;; Units count from 0 from here on, but unit 0 stays.
    GetUnit:
    lda CalledUnit
    beq Perform35
    sec
    sbc #1
    bra FindDriver

    ;; ProDOS's call: a block has 16 bits. The unit's bit 7 is the drive, and a port below 4 has the units 3 and 4.
    FromProDos:
    lda #0
    sta Parameters + 2
    lda CalledUnit
    asl a
    php
    asl a
    rol a
    plp
    rol a
    and #3
    cpx #4
    bcc FindDriver
    eor #2

    ;; A is the unit less 1.
    FindDriver:
    stz Mig::Drive
    tay
    cmp #KNOWN_UNITS
    bcs OnBus
    lda ExpansionRomSlot
    cmp #>DISK_525_PAGE
    beq IsDisk525
    lda Mig::UnitKinds,y
    bne CheckKind
    plp
    lda #ERROR_NO_DRIVE
    sec
    bcs Perform35::End

    ;; There is such a unit.
    CheckKind:
    bmi Perform35

    ;; A device on the bus.
    OnBus:
    plp
    sta Mig::Drive
    jsr BusCall
    bra Perform35::End

    ;; A 5.25-inch drive.
    IsDisk525:
    iny
    tya
    ora #Mig::DISK_525
    sta Mig::Drive
    bra Perform525
.endproc

;; Performs a call to a 3.5-inch drive.
;; In: A = the unit's <Mig::UnitKinds>, or 0 for unit 0; Port5CallKind = bit 7 set for ProDOS's call; the
;;     processor's status with carry the same is on the stack, and under it the caller's
.proc Perform35
    and #<~Mig::KIND_35 & $47
    sta CalledUnit
    jsr Disk35::UseController
    bit Mig::FirstPage
    plp
    ldx Command
    bcc FromSmartPort
    cpx #COMMAND_CONTROL
    bcc FromProDos
    lda #ERROR_IO
    bne Finish

    ;; ProDOS's commands: Status, ReadBlock, WriteBlock and Format.
    FromProDos:
    lda ProDosRoutines35,x
    sta Mig::Routine
    lda ProDosRoutines35High,x
    sta Mig::Routine + 1
    jsr CallRoutine

    ;; Ends the call.
    End:
    bra Finish

    ;; SmartPort's commands.
    FromSmartPort:
    lda Routines35,x
    sta Mig::Routine
    lda Routines35High,x
    sta Mig::Routine + 1
    jsr CallRoutine
    bra Finish
.endproc

;; Performs a call to a 5.25-inch drive.
;;
;; <SmartPort::Port5CallKind> and the stack are as for <SmartPort::Perform35>.
;; In: Mig::Drive = the drive
.proc Perform525
    bit Mig::FirstPage
    plp
    ldx Command
    bcc FromSmartPort
    cpx #COMMAND_CONTROL
    bcc FromProDos
    inx
    beq Start
    lda #ERROR_IO
    bra Finish

    ;; The start from a disk, <SmartPort::COMMAND_START>, reads a block.
    Start:
    inx

    ;; ProDOS's commands.
    FromProDos:
    lda Disk525::ProDosRoutines,x
    sta Mig::Routine
    lda Disk525::ProDosRoutinesHigh,x
    sta Mig::Routine + 1
    jsr CallRoutine
    bit Command
    bpl End

    ; After the start the controller works like that of a Disk II, whose code comes next.
    pha
    lda #0
    jsr Disk35::SetIwmMode
    ldx #DISK_SWITCHES
    pla
    bra Finish

    ;; SmartPort's commands.
    FromSmartPort:
    lda Disk525::Routines,x
    sta Mig::Routine
    lda Disk525::RoutinesHigh,x
    sta Mig::Routine + 1
    jsr CallRoutine

    ;; Ends the call.
    End:
    bra Finish
.endproc

;; Goes to the call's routine.
;; In: Mig::Routine = its address
.proc CallRoutine
    jmp (Mig::Routine)
.endproc

;; Ends a call that never got to a driver.
;; In: A = the error, carry = set
.proc EndBadCall
    ; Falls into Finish.
    plp
.endproc

;; Ends a call: page zero and the disk port go back to what they were, the drives' motor goes off and the MIG's first
;; page comes in.
;; In: A = the error or 0, X, Y = what the program gets in them; the caller's processor status is on the stack
;; Out: Port5CallKind = the error or 0, FinalX = X
;; Out: X = the switch that puts the program's language card back
;; Keeps: Y
.proc Finish
    bit Port5CallKind
    bpl PutBack
    cmp #1

    ; ProDOS only knows some errors.
    bcc PutBack
    cmp #ERROR_OFFLINE
    beq PutBack
    cmp #ERROR_NO_DRIVE
    beq PutBack
    cmp #ERROR_WRITE_PROTECTED
    beq PutBack
    lda #ERROR_IO

    ;; Puts all back.
    PutBack:
    pha
    phy
    phx
    bit Iwm::MotorOff
    jsr Disk35::ClearPhases
    jsr RestorePageZero
    sec
    lda #0
    jsr Disk35::SetIwmMode
    pla
    sta FinalX
    ply
    pla
    sta Port5CallKind
    bit Mig::FirstPage
    ldx Mig::LanguageCardSwitch
    plp
    rts
.endproc

.endscope

.scope Disk35 continued

;; Waits until the drive is ready, and has the head read of the block's side.
;; In: Mig::FieldSide = the side
;; Keeps: X, Y
.proc SelectHead
    jsr ClearPhases
    bit Mig::SelectOther
    bit Iwm::Phase2On
    bit Iwm::Phase1On
    bit Iwm::Phase0Off
    bit Iwm::LoadLatch

    ;; Waits for the drive.
    WaitReady:
    bit Iwm::ReadMode
    bmi WaitReady
    lda Mig::FieldSide
    and #FIELD_SECOND_SIDE
    bne Selected
    bit Mig::Select35

    ;; The head's line has the side.
    Selected:
    bit Iwm::Phase1Off
    bit Iwm::DataLatch
    bit Iwm::ReadMode
    rts
.endproc

;; Gives the controller to the 3.5-inch drives, in their mode.
;; In: SmartPort::CalledUnit = the unit: 1 is the drive inside
.proc UseController
    lda SmartPort::CalledUnit
    eor #1
    bne Outside
    sta Mig::SelectOther
    lda #IWM_MODE_35
    clc
    bne SetIwmMode

    ;; For a drive outside.
    Outside:
    sta Mig::SelectOutside

    ;; For a drive outside, with the second drive line where it is.
    Drives:
    sta Mig::Select35
    lda #IWM_MODE_35
    ; Falls into SetIwmMode.
    sec
.endproc

;; Sets the disk controller's mode. A motor that is still on is stopped by resetting the controller. The MIG's first
;; page is in afterwards, and the second page has its <Mig::Interleave> too.
;; In: A = the mode
;; In: carry = clear to give the second drive line to the drive inside after a reset, set to leave it with the connector
;; Out: Mig::FieldFormat = the format of a disk with two sides and that interleave
.proc SetIwmMode
    tay
    bit Iwm::MotorOff
    lda Iwm::LoadLatch
    bra Check

    ;; Writes the mode, which only works while no motor is on.
    Write:
    sty Iwm::WriteMode

    ;; Compares it with what the controller has.
    Check:
    tya
    eor Iwm::ReadMode
    and #SmartPort::IWM_MODE_BITS
    beq Done

    ;; Waits until the motor is off.
    WaitMotorOff:
    lda Iwm::ReadMode
    and #SmartPort::IWM_MOTOR_ON
    beq Write
    jsr Mig::Reset
    bit Iwm::LoadLatch
    bcs WaitMotorOff
    sta Mig::FirstPage
    sta Mig::SelectInside
    bra WaitMotorOff

    ;; The mode is right.
    Done:
    lda Iwm::DataLatch
    lda Iwm::ReadMode
    bit Mig::FirstPage
    lda Mig::Interleave
    bit Mig::NextPage
    sta Mig::Interleave
    bit Mig::FirstPage
    ora #FIELD_TWO_SIDES
    sta Mig::FieldFormat
    rts
.endproc

;; Makes the order of a track's sectors for a format.
;; In: Mig::FieldTrack = the track, Mig::Interleave = the interleave on the second page
;; Out: Mig::InterleaveMap = the sectors, on the second page, which is in
;; Out: Mig::LastSector = the track's last sector, 11 to 7
;; Out: carry = clear
.proc MakeInterleave
    bit Mig::FirstPage
    lda Mig::FieldTrack

    ; One sector less for each 16 tracks.
    bit Mig::NextPage
    lsr a
    lsr a
    lsr a
    lsr a
    clc
    adc #<-12
    eor #$FF
    sta Mig::LastSector
    ldx #INTERLEAVE_PLACES
    lda #$FF

    ;; Every place is free.
    NextFree:
    sta Mig::InterleaveMap - 1,x
    dex
    bne NextFree

    ; A is the sector, from 0, and X its place.
    txa

    ;; The next sector's place.
    NextSector:
    sta Mig::InterleaveMap,x
    cmp Mig::LastSector
    bcs Done
    pha
    txa
    adc Mig::Interleave
    tax
    sbc Mig::LastSector
    bcc FindFree
    tax

    ;; Looks for a free place, from X on.
    FindFree:
    lda Mig::InterleaveMap,x
    bmi Free
    cpx Mig::LastSector
    inx
    bcc FindFree
    ldx #0
    beq FindFree

    ;; The place is free.
    Free:
    pla
    clc
    adc #1
    bne NextSector

    ;; All sectors have places.
    Done:
    clc
    rts
.endproc

;; Makes the nibbles of a track's address fields for a format, from <Mig::InterleaveMap>.
;;
;; They go to <Mig::FoundTrack> and the four bytes after it, for the first place on the MIG's fourth page, and for each
;; other on the next. The page after the last place's has 0 there. The MIG's first page is in at the end.
;; In: Mig::FieldTrack, Mig::FieldSide, Mig::FieldFormat = the track, its side and the format
.proc MakeAddressFields
    ldx #0
    beq MakeField

    ;; The next place.
    NextPlace:
    ldx Place
    inx

    ;; A place, in X: the first is 0.
    MakeField:
    stx Place
    inx

    ; X is one more than the place.
    bit Mig::FirstPage
    lda Mig::FieldTrack
    and #SIX_BITS
    tay
    lda NibbleCodes,y
    bit Mig::NextPage
    ldy Mig::InterleaveMap - 1,x
    bmi EndPages
    bit Mig::FirstPage

    ; The five nibbles go on the stack, as all pages of the MIG's RAM are in the same place.
    pha
    sty Mig::FieldSector
    lda NibbleCodes,y
    pha
    ldy Mig::FieldSide
    lda NibbleCodes,y
    pha
    ldy Mig::FieldFormat
    lda NibbleCodes,y
    pha
    tya
    eor Mig::FieldSide
    eor Mig::FieldSector
    eor Mig::FieldTrack
    and #SIX_BITS
    tay
    lda NibbleCodes,y
    pha

    ; Goes on from the first page to the place's.
    inx

    ;; Goes on to the place's page.
    NextPage:
    bit Mig::NextPage
    dex
    bpl NextPage
    ldx #4

    ;; Stores the nibbles, last first.
    NextNibble:
    pla
    sta Mig::FoundTrack,x
    dex
    bpl NextNibble
    bmi NextPlace

    ;; There is no such place: ends the pages. X is one more than the number of this one.
    EndPages:
    bit Mig::NextPage
    dex
    bpl EndPages
    lda #0
    sta Mig::FoundTrack
    bit Mig::FirstPage
    rts
.endproc

.endscope
