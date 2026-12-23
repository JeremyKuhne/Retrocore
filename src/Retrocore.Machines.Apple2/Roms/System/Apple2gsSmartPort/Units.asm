; retrocore: style=strict
;; The devices' units ($6E1A-$6F41).

;; Gives the devices their units: the RAM disk first, the ROM disk, the 3.5-inch drives, and those on the bus, each when
;; it takes Init. When <BusState> says that the bus failed, only the devices on the bus get theirs again.
;; In: A = 0, or <BUS_FAILED> after a failure: Init's parameter
;; Out: DeviceCount = the count of devices, SmartPortValid = <SMARTPORT_VALID>
;; Out: DBR = $E1
.proc FindDevices
    pha
    jsr ResetBus
    pla

    ; The call's own parameters, which come back at the end.
    tax
    lda Command
    pha
    lda ParameterCount
    pha
    lda DeviceParameters
    pha
    lda Unit
    pha
    stx DeviceParameters
    lda #COMMAND_INIT
    sta Command
    stz Unit
    lda #2
    sta ParameterCount
    lda l:BusState
    cmp #BUS_READY
    beq Restart
    lda FirstBusUnit
    sta Unit
    bra FindOnBus

    ;; Forgets every device, and gives each unit the same number of its own.
    Restart:
    lda #0
    tax

    ;; Clears the next of the four units.
    NextForget:
    sta RamDiskUnit,x
    inx
    cpx #MAPPED_UNITS
    bne NextForget

    ;; The next unit of <UnitMap>.
    NextUnit:
    txa
    sta UnitMap - 1,x
    dex
    bne NextUnit

    ; <Unit> is the unit to give, from 1.
    inc Unit
    jsr CallRamDisk
    bcs FindRomDisk
    lda Unit
    sta RamDiskUnit
    inc Unit

    ;; The ROM disk.
    FindRomDisk:
    ldx Unit
    lda #1
    jsr CallRomDisk
    bcs FindDrives
    lda Unit
    sta RomDiskUnit
    inc Unit

    ;; The 3.5-inch drives.
    FindDrives:
    lda Unit
    sta FirstDriveUnit
    bra TryDrive

    ;; The drives take units until one gives an error.
    NextDrive:
    inc Unit

    ;; Gives the drives' code this unit.
    TryDrive:
    ldx Unit
    phx
    lda #1
    jsr CallDrives
    plx
    stx Unit
    bcc NextDrive

    ;; The devices on the bus.
    FindOnBus:
    lda #Command
    sta PacketPointer
    stz PacketPointer + 1
    stz PacketPointer + 2
    lda Command
    and #COMMAND_EXTENDED
    ora #TYPE_COMMAND
    sta PacketType
    jsr IdleBus
    lda Unit
    sta FirstBusUnit
    bra TryDevice

    ;; The device was not the last.
    NextDevice:
    inc Unit

    ;; Sends Init. The device that gets it first and has no unit takes this one, and its status says whether it is the
    ;; last.
    TryDevice:
    lda #COMMAND_PACKET_SIZE
    sta PacketSize
    stz PacketSize + 1
    jsr SendPacket
    bcc GetStatus
    dec Unit
    jmp Counted

    ;; The answer: its status is 0 for a device that has others after it.
    GetStatus:
    jsr ReceivePacket
    lda PacketStatus
    beq NextDevice

    ;; Puts back what the call had in page zero.
    Counted:
    jsr UseBankE1
    lda Unit
    sta a:DeviceCount
    pla
    sta Unit
    pla
    sta DeviceParameters
    pla
    sta ParameterCount
    pla
    sta Command
    lda #SMARTPORT_VALID
    sta a:SmartPortValid
    eor #$FF
    sta a:SmartPortValidCheck
    lda #BUS_READY
    cmp l:BusState
    sta l:BusState
    bne MapUnits::Return
.endproc

;; Makes the device that the Control Panel starts from unit 1, and moves those before it up by one: the RAM disk or the
;; ROM disk, or the first drive when neither is chosen.
;; In: DBR = $E1
;; Keeps: DBR
.proc MapUnits
    ldx #1
    lda a:DeviceCount
    cmp a:FirstDriveUnit
    bcs GetStartup
    stx a:FirstDriveUnit

    ;; What the Control Panel starts from.
    GetStartup:
    lda a:SettingStartup
    sta StartupUsed
    cmp #STARTUP_RAM_DISK
    beq StartRamDisk
    cmp #STARTUP_ROM_DISK
    beq StartRomDisk
    lda #1
    cmp a:RamDiskUnit
    beq StartDrive
    cmp a:RomDiskUnit
    beq StartDrive
    rts

    ;; The RAM disk.
    StartRamDisk:
    lda a:RamDiskUnit
    bra SetFirst

    ;; The ROM disk.
    StartRomDisk:
    lda a:RomDiskUnit
    bra SetFirst

    ;; The first of the drives, or of the devices on the bus without one.
    StartDrive:
    lda a:FirstDriveUnit

    ;; The device is unit 1. Without the RAM disk or the ROM disk that was chosen, unit 1 is 0: <UnitCall> takes it for
    ;; the RAM disk when there is none, and otherwise for a ROM disk.
    SetFirst:
    sta a:UnitMap
    tax
    beq Return
    dex
    beq Return

    ;; The next device moves up.
    NextMoved:
    txa
    sta a:UnitMap,x
    dex
    bne NextMoved

    ;; The units are done.
    Return:
    rts
.endproc

;; Stores a count for <EndCall> to give the caller in X and Y.
;; In: A = X's, Y = Y's
.proc SetCounts
    sta ReturnedCounts
    tya
    sta ReturnedCounts + 1
    rts
.endproc
