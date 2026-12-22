; retrocore: style=strict
;; Finding the SOS devices for the p-machine's units, when the interpreter starts.

;; Adds a device to <AttachedDevices>, unless it is full.
;; In: Y = the SOS device number
;; Keeps: Y
.proc AddAttachedDevice
    ldx AttachedCount
    cpx #MAX_ATTACHED
    bcs Full
    tya
    sta AttachedDevices,x
    inx
    stx AttachedCount
    Full:
    rts
.endproc

;; Adds a block device to <DiskDevices>, unless it is full.
;; In: Y = the SOS device number
;; Keeps: Y
.proc AddDisk
    ldx DiskCount
    cpx #MAX_DISKS
    bcs Full
    tya
    sta DiskDevices,x
    inx
    stx DiskCount
    Full:
    rts
.endproc

;; Looks for a device among those already given units.
;;
;; The loop over the attached devices reads zero page $14 up, not <AttachedDevices>, so it does not find them; but
;; <FindDevices> only asks about a device it has not come to yet.
;; In: Y = the SOS device number
;; Out: A = 1 when the device has a unit, or 0; zero flag = set for 0
;; Keeps: Y
.proc IsDeviceKnown

    ;; The zero-page bytes the attached devices' loop reads.
    WrongTable = $14

    ; The single devices.
    tya
    cmp ConsoleDevice
    beq Known
    cmp GraphicsDevice
    beq Known
    cmp PrinterDevice
    beq Known
    cmp RemoteInDevice
    beq Known

    ; The disks.
    ldx DiskCount
    NextDisk:
    dex
    bmi Attached
    cmp DiskDevices,x
    beq Known
    bne NextDisk

    ; The attached devices, or what should have been.
    Attached:
    ldx AttachedCount
    NextAttached:
    dex
    bmi Unknown
    cmp WrongTable,x
    beq Known
    bne NextAttached

    Unknown:
    lda #0
    rts

    Known:
    lda #1
    rts
.endproc

;; Writes a character to the console.
;; In: A = the character
.proc WriteCharacter
    ; Write it from the list's own space.
    sta Character
    lda ConsoleDevice
    sta Device
    SosCall SOS_DEVICE_WRITE, Parameters
    rts

    ;; The write's parameters.
    Parameters:
    .byte 4

    ;; <ConsoleDevice>.
    Device:
    .byte 0
    .word Character
    .word 1
    .word 0

    ;; The character.
    Character:
    .byte 0
.endproc

;; The parameters of the call that closes every open file: file 0 stands for all.
CloseAllParameters:
    .byte 1, 0

;; The parameters of the call that sets the level the interpreter's files open at.
SetLevelParameters:
    .byte 1
.if VERSION >= 110
    .byte 2
.else
    .byte 1
.endif

.if VERSION >= 120
    .byte 0, 0
.endif

;; Finds the SOS devices for the units, resets the console, and goes on to <Initialize>.
;;
;; The console, graphics screen, printer and remote line are the devices with SOS's usual names, and the disks `.D1`,
;; `.D2` and so on. Then the devices SOS has are taken in the order of their numbers: the first console, graphics
;; screen or printer stands in for one that was not found, block devices are further disks, up to <MAX_DISKS>, and the
;; rest are attached units.
.proc FindDevices

    ;; Not 0 to empty SOS's prefix at the end.
    ClearsPrefix = $0C

    ;; The device number's place in <SosParameters> once <SOS_GET_DEVICE_NUMBER> has given it.
    FoundDevice = SosParameter + 2

.if VERSION >= 120
    ; Clear zero page and its X-bytes.
    lda #0
    tay
    ClearZeroPage:
    sta ZeroPage,y
    iny
    bne ClearZeroPage
    ldy #0
    ClearXBytes:
    sta XBytes,y
    iny
    bne ClearXBytes
.endif
.if VERSION = 110
    ; Files open at the interpreter's level. 1.1 sets it when SOS starts the interpreter; 1.0 and 1.2, only when
    ; Restart does.
    SosCall SOS_SET_LEVEL, SetLevelParameters
.endif

    ; Empty the prefix.
    lda #1
    bne Begin

    ;; Where <Restart> comes in.
    KeepPrefix:
.if VERSION != 110
    SosCall SOS_SET_LEVEL, SetLevelParameters
.endif
    lda #0
    Begin:
    sta ClearsPrefix

    ; Close every file and forget the devices.
    SosCall SOS_CLOSE, CloseAllParameters
    lda #0
    sta ConsoleDevice
    sta PrinterDevice
    sta GraphicsDevice
    sta RemoteInDevice
    sta RemoteOutDevice
    ldx #MAX_DISKS - 1
    ClearDisk:
    sta DiskDevices,x
    dex
    bpl ClearDisk
    ldx #MAX_ATTACHED - 1
    ClearAttached:
    sta AttachedDevices,x
    dex
    bpl ClearAttached
    sta AttachedCount
    sta DiskCount

    ; The console.
    lda #2
    sta SosParameters
    lda ConsoleNameAddress
    sta SosParameter
    lda ConsoleNameAddress+1
    sta SosParameter+1
    SosCall SOS_GET_DEVICE_NUMBER, SosParameters
    bne Graphics
    lda FoundDevice
    sta ConsoleDevice

    ; The graphics screen.
    Graphics:
    lda GraphicsNameAddress
    sta SosParameter
    lda GraphicsNameAddress+1
    sta SosParameter+1
    SosCall SOS_GET_DEVICE_NUMBER, SosParameters
    bne Printer
    lda FoundDevice
    sta GraphicsDevice

    ; The printer.
    Printer:
    lda PrinterNameAddress
    sta SosParameter
    lda PrinterNameAddress+1
    sta SosParameter+1
    SosCall SOS_GET_DEVICE_NUMBER, SosParameters
    bne Remote
    lda FoundDevice
    sta PrinterDevice

    ; The remote line.
    Remote:
    lda RemoteNameAddress
    sta SosParameter
    lda RemoteNameAddress+1
    sta SosParameter+1
    SosCall SOS_GET_DEVICE_NUMBER, SosParameters
    bne Disks
    lda FoundDevice
    sta RemoteInDevice
    sta RemoteOutDevice

    ; The disk drives, from .D1 to the first there is not.
    Disks:
    lda #'1'
    sta DiskDigit
    lda DiskNameAddress
    sta SosParameter
    lda DiskNameAddress+1
    sta SosParameter+1

    ;; Tries the drive in <DiskDigit>.
    NextDisk:
    lda DiskCount
    cmp #MAX_DISKS
    bpl Others
    SosCall SOS_GET_DEVICE_NUMBER, SosParameters
    bne Others
    ldy FoundDevice
    jsr AddDisk
    inc DiskDigit
    jmp NextDisk

    ; The other devices, by number: ask for each one's type.
    Others:
    ldy #1
    lda #4
    sta SosParameters
    lda DeviceNameAddress
    sta SosParameter+1
    lda DeviceNameAddress+1
    sta SosParameter+2
    lda DeviceInfoListAddress
    sta SosParameter+3
    lda DeviceInfoListAddress+1
    sta SosParameter+4
    lda #DeviceInformation::TYPE + 1
    sta SosParameter+5

    ; An error means there are no more.
    NextDevice:
    sty SosParameter
    SosCall SOS_DEVICE_INFORMATION, SosParameters
    bne ResetConsole
    jsr IsDeviceKnown
    bne Step

    ; A console, if there is none yet.
    lda DeviceType
    cmp #DEVICE_CONSOLE
    bne IsGraphics
    lda ConsoleDevice
    bne Attach
    sty ConsoleDevice
    jmp Step

    ; A graphics screen, if there is none yet.
    IsGraphics:
    cmp #DEVICE_GRAPHICS
    bne IsPrinter
    lda GraphicsDevice
    bne Attach
    sty GraphicsDevice
    jmp Step

    ; A printer, if there is none yet.
    IsPrinter:
    cmp #DEVICE_PRINTER
    bne IsDisk
    lda PrinterDevice
    bne Attach
    sty PrinterDevice
    jmp Step

    ; A block device, if there is room for another disk.
    IsDisk:
    ora #0
    bpl Attach
    lda DiskCount
    cmp #MAX_DISKS
    bcs Attach
    jsr AddDisk
    jmp Step

    ; Anything else is an attached unit.
    Attach:
    jsr AddAttachedDevice

    Step:
    iny
    bne NextDevice

    ; Open the console, set its modes and clear the screen.
    ResetConsole:
    lda ConsoleDevice
    sta DeviceInfoParameters::Device
    jsr OpenDevice
    jsr SetConsoleModes
    jsr ClearConsole

    ; Empty SOS's prefix, unless this is a restart, which leaves the rest of the setting up as it was too.
    lda ClearsPrefix
    beq Go
.if VERSION >= 110
    lda #0
    sta Prefix
    jsr SetEmptyPrefix
.else
    ldy #1
    sty SosParameters
    lda DeviceNameAddress
    sta SosParameter
    lda DeviceNameAddress+1
    sta SosParameter+1
    dey
    sty DeviceName
    SosCall SOS_SET_PREFIX, SosParameters
.endif

    ; Keep the interpreter's bank for the break key's event.
    lda BANK_REGISTER
    and #BANK_MASK
    sta XBytes + $FE
    sta SetBreakEvent::Bank
    Go:
.if VERSION < 110
    jmp StartInitialize
.else
    jmp Initialize
.endif
.endproc
