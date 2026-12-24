; retrocore: style=strict
;; Macintosh Classic ROM: what it does otherwise than the Macintosh SE FDHD's ($43F748-$43FFFF)
;;
;; The changes in the rest of the ROM go here by <ClassicCalls>: choosing the self-tests for burning in, finding whether
;; this is a Macintosh Classic, the disk driver's changes for it, and opening its drivers when it starts.

;; What the clock chip's memory has from <BURN_IN_MARK_PLACE> on for a board that is to test itself for hours: 'chin',
;; <BurnInMark>.
BURN_IN_MARK_PLACE = $C8
BURN_IN_MARK_BYTES = 4

;; The line of port A that is 0 in a Macintosh Classic when nothing drives it.
MODEL_BIT = SePortA::SYNC_MODEM_BIT

;; Where the clock chip's memory has the driver to start from, for a start from the ROM's disk: four bytes, with
;; <ROM_DISK_STARTUP> in them.
STARTUP_DEVICE_PLACE = 4 << 16 | $78
ROM_DISK_STARTUP = 6 << 16 | ROM_DISK_REFERENCE & $FFFF

;; The reference numbers of `.Screen` and `.EDisk`.
SCREEN_REFERENCE = -52
ROM_DISK_REFERENCE = -53

;; The number of the second drive inside.
UPPER_DRIVE = 2

;; How many bytes <KeysHeld> has.
KEY_MAP_BYTES = 16

;; What <CalibrateDrive> takes the heads to be at first, a track that is surely after the last one.
CALIBRATE_FROM = 80

;; Goes to the self-tests for burning in, <BurnIn>, if the clock chip's memory has the mark for it.
;; In: a6 = where to return to without it
;; Out: a5 = where to return to, d0-d3, d5, a0-a1, a3, a6 = changed
.proc TestForHours
    movea.l a6,a5
    lea [BurnInMark,pc],a1
    move.l #BURN_IN_MARK_PLACE,d5
    NextByte:
    cmpi.w #BURN_IN_MARK_PLACE + BURN_IN_MARK_BYTES,d5
    beq.w BurnIn
    move.l d5,d1
    addi.b #1,d5
    lea [ByteRead,pc],a6
    jmp [ReadClockByte,pc]
    ByteRead:
    cmp.b [a1]+,d2
    beq NextByte
    jmp [a5]
.endproc

;; Finds whether this is a Macintosh Classic, by a line of port A that this makes an input for it, and sets <BoxFlag> if
;; so. In others the line drives the serial port's clock, and is an output again.
;; Out: a2 = the VIA
;; Keeps: d0-d7, a0-a1, a3-a7
.proc FindModel
    lea [ViaBase].l,a2
    bclr #MODEL_BIT,[Via::DIRECTION_A,a2]
    btst #MODEL_BIT,[Via::BUFFER_A,a2]
    bne Other
    move.b #CLASSIC_BOX,[BoxFlag].w
    bra SetFlags
    Other:
    bset #MODEL_BIT,[Via::DIRECTION_A,a2]
    SetFlags:
    move.w #HARDWARE_SE,[HardwareFlags].w
    rts
.endproc

;; Finds whether a drive regulates its speed itself, or is a SuperDrive, for <OpenDisk>, which takes only those: this
;; computer can't regulate a drive's speed. A Macintosh Classic has no drive 2, which would be its second one inside.
;; In: a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word
;; Out: zero = set for a drive to leave out, d0 = changed
.proc FindOwnSpeed
    cmpi.w #UPPER_DRIVE,[DiskVariable::DRIVE,a1]
    bne LookAtDrive
    cmpi.b #CLASSIC_BOX,[BoxFlag].w
    beq Return
    LookAtDrive:
    moveq #DriveLine::OWN_SPEED,d0
    bsr.w ClassicBack::ReadDriveLine
    smi [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi Return
    moveq #DriveLine::SUPER_DRIVE,d0
    bsr.w ClassicBack::ReadDriveLine
    bmi Return
    moveq #0,d0
    Return:
    rts
.endproc

;; Takes a drive's heads to track 0. No one calls it, and it would go wrong if the motor had to get up to speed: see at
;; A5 in it.
;; Out: d0 = 0, or the error, a word, which is also in the drive's record, d6 = 0 without this error, and what
;;   <MoveHeads> has changed, a5 with it
.proc CalibrateDrive
    movea.l [IwmAddress].w,a0
    movea.l [ViaAddress].w,a2
    bsr.w ClassicBack::FindRecord
    bsr.w ClassicBack::ForgetTrack
    bsr.w ClassicBack::ChooseDiskChip
    bne Failed

    ; <TurnMotorOn::AndWait> returns to its caller's caller while it waits, by the address on the stack. This keeps that
    ; one in A5 instead, so that such a return would take whatever its caller has on the stack.
    movea.l [a7]+,a5
    bsr.w ClassicBack::TurnMotorOn
    move.l a5,-[a7]
    move.w #CALIBRATE_FROM,[0,a1,d1.w]
    moveq #0,d6
    bra.w ClassicBack::GoToTrack
    Failed:
    move.w d0,[0,a1,d1.w]
    rts
.endproc

;; Stores a byte of the disk's speed for <SetTrackSpeed>. In a Macintosh Classic, where the brightness has these bytes,
;; it stores nothing and ends the caller's loops.
;; In: d6 = the byte, a0 = where it goes, a2 = where it goes too
;; Out: d2-d3 = 0 in a Macintosh Classic
;; Keeps: d0-d1, d4-d7, a0-a7
.proc StoreSpeed
    cmpi.b #CLASSIC_BOX,[BoxFlag].w
    bne Store
    moveq #0,d2
    moveq #0,d3
    bra Return
    Store:
    move.b d6,[a0]
    move.b d6,[a2]
    Return:
    rts
.endproc

;; Chooses one of the two drives inside, by the line of port A. A Macintosh Classic has one, and another use for the
;; line.
;; In: a2 = the VIA, d1 = the drive's record in the disk driver's variables, a word
;; Keeps: d0-d7, a0-a7
.proc ChooseInternal
    cmpi.b #CLASSIC_BOX,[BoxFlag].w
    beq Return
    cmpi.w #DiskVariable::FIRST_DRIVE,d1
    beq Lower
    bclr #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a2]
    bra Return
    Lower:
    bset #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a2]
    Return:
    rts
.endproc

;; Opens the sound's driver, as the Macintosh SE's ROM does here. In a Macintosh Classic it also opens the drivers that
;; only that has: `.Screen`, then those for a start from the network, and `.EDisk` if the user wants the disk in the
;; ROM. Then it says where <ComputerInfo> is.
;; In: a0 = an <IoParam>, a1 = the name of the sound's driver
;; Out: d0-d2, a1-a3 = changed, and a0 when `.Screen` or `.EDisk` can't be installed
.proc OpenLastDrivers
    move.l a1,[IoParam::NAME,a0]
    Trap Open
    cmpi.b #CLASSIC_BOX,[BoxFlag].w
    bne SetInfo
    bsr OpenScreenDriver
    bsr.w OpenNetDrivers
    bsr.w WantsRomDisk
    bne SetInfo
    bsr OpenRomDisk
    SetInfo:
    lea [ComputerInfo,pc],a2
    move.l a2,[ComputerInfoAddress].w
    move.l [ComputerField::ADDRESS_FLAGS,a2],[AddressFlags].w
    move.l [ComputerField::ROM_FLAGS,a2],[RomFlags].w
    rts
.endproc

;; Puts `.Screen` into the unit table, and opens it.
;; In: a0 = an <IoParam>
;; Out: d0-d2, a1-a3 = changed, and a0 when it can't be installed
.proc OpenScreenDriver
    move.l a0,-[a7]
    moveq #SCREEN_REFERENCE,d0
    Trap DrvrInstall
    bne Failed
    movea.l [UTableBase].w,a0
    move.l [(-1 - SCREEN_REFERENCE) * 4,a0],d0
    beq Failed
    movea.l d0,a0
    move.l [a0],d0
    beq Failed
    movea.l d0,a1
    lea [ScreenDriver,pc],a0

    ; <DeviceEntry::FLAGS> and the three words after are from the header.
    move.l a0,[a1]
    move.w [a0],[DeviceEntry::FLAGS,a1]
    move.w [2,a0],[DeviceEntry::DELAY,a1]
    move.l [4,a0],[DeviceEntry::EVENTS,a1]
    movea.l [a7]+,a0
    lea [ScreenDriverName,pc],a1
    move.l a1,[IoParam::NAME,a0]
    Trap Open
    rts
    Failed:
    addq.w #4,a7
    rts
.endproc

;; Puts `.EDisk` into the unit table, and opens it.
;; In: a0 = an <IoParam>
;; Out: d0-d2, a1-a3 = changed, and a0 when it can't be installed
.proc OpenRomDisk
    move.l a0,-[a7]
    moveq #ROM_DISK_REFERENCE,d0
    Trap DrvrInstall
    bne Failed
    movea.l [UTableBase].w,a0
    move.l [(-1 - ROM_DISK_REFERENCE) * 4,a0],d0
    beq Failed
    movea.l d0,a0
    move.l [a0],d0
    beq Failed
    movea.l d0,a1
    lea [RomDiskDriver,pc],a0
    move.l a0,[a1]
    move.w [a0],[DeviceEntry::FLAGS,a1]
    move.w [2,a0],[DeviceEntry::DELAY,a1]
    move.l [4,a0],[DeviceEntry::EVENTS,a1]
    movea.l [a7]+,a0
    lea [RomDiskDriverName,pc],a1
    move.l a1,[IoParam::NAME,a0]
    Trap Open
    rts
    Failed:
    addq.w #4,a7
    rts
.endproc

;; Calls <InstallNetStart>, in the ROM's first part.
;; Keeps: a0, a7
.proc OpenNetDrivers
    move.l a0,-[a7]
    jsr [InstallNetStart].l
    movea.l [a7]+,a0
    rts
.endproc

;; Finds whether the user wants to start from the ROM's disk: just the keys of <WantsRomDisk::RomDiskKeys> are down, or
;; the clock chip's memory has it as the driver to start from.
;; Out: zero = set if so, d0-d2, a1-a2 = changed
;; Keeps: d3-d7, a0, a3-a7
.proc WantsRomDisk
    lea [RomDiskKeys,pc],a1
    lea [KeysHeld].w,a2
    moveq #KEY_MAP_BYTES / 4 - 1,d0
    NextKeys:
    cmpm.l [a2]+,[a1]+
    dbne d0,NextKeys
    beq Return
    move.l a0,-[a7]
    subq.l #4,a7
    movea.l a7,a0
    move.l #STARTUP_DEVICE_PLACE,d0
    Trap ReadMoreSettings
    cmpi.l #ROM_DISK_STARTUP,[a7]+
    movea.l [a7]+,a0
    Return:
    rts

    ;; What <KeysHeld> has for the keys Command, Option, X and O.
    RomDiskKeys:
    Long $80000080
    Long $00008004
    Long 0
    Long 0
.endproc

    ; The initials of the ROM's makers.
    .repeat 144
    .byte "SWC GMR GGD "
    .endrepeat
    .byte "SWC GMR GGD"

;; When the ROM was made.
RomDate:
    .byte 17, "Fri, Mar 23, 1990"
    .byte $10, $18, $14

    ; The place of the rest of the startup disk, which isn't in this source (SeRom.RomDisk.asm).
    .res $040000
