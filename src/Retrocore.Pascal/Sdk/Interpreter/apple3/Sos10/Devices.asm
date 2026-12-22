; retrocore: style=strict
;; Finding the SOS devices for the p-machine's units, in the first interpreter, and the BIOS's calls that every kind of
;; device handles the same way.
;;
;; It has no table of errors: the BIOS's results are SOS's own error numbers, but for <IO_BAD_UNIT>, for an attached
;; unit that is not there, and what `DeviceTable` leaves.

;; Takes a device as the printer, and opens it, when <DeviceName> is <PrinterName> and there is no printer yet.
;; In: Y = the SOS device number
;; Out: zero = set when it was taken
;; Keeps: Y
.proc TakePrinter
    lda PrinterDevice
    bne Done

    ; Compare the names from the last character to the length.
    ldx PrinterName
    NextCharacter:
    lda PrinterName,x
    cmp DeviceName,x
    bne Done
    dex
    bpl NextCharacter
    jsr OpenDevice
    bne Done
    sty PrinterDevice
    ldx #0
    Done:
    rts
.endproc

;; Takes a device as the remote line, for both ways, and opens it, when <DeviceName> is <RemoteName> and there is none
;; yet.
;; In: Y = the SOS device number
;; Out: zero = set when it was taken
;; Keeps: Y
.proc TakeRemote
    lda RemoteInDevice
    bne Done
    ldx RemoteName
    NextCharacter:
    lda RemoteName,x
    cmp DeviceName,x
    bne Done
    dex
    bpl NextCharacter
    jsr OpenDevice
    bne Done
    sty RemoteInDevice
    sty RemoteOutDevice
    ldx #0
    Done:
    rts
.endproc

;; Takes a device as the console, and opens it, when <DeviceName> is <ConsoleName> and there is none yet. It is taken
;; even when it does not open.
;; In: Y = the SOS device number
;; Out: zero = set when it was taken
;; Keeps: Y
.proc TakeConsole
    lda ConsoleDevice
    bne Done
    ldx ConsoleName
    NextCharacter:
    lda ConsoleName,x
    cmp DeviceName,x
    bne Done
    dex
    bpl NextCharacter
    jsr OpenDevice

    ; In place of the others' BNE.
    nop
    nop
    sty ConsoleDevice
    ldx #0
    Done:
    rts
.endproc

;; Takes a device as the graphics screen, and opens it, when <DeviceName> is <GraphicsName> and there is none yet. It
;; is taken even when it does not open.
;; In: Y = the SOS device number
;; Out: zero = set when it was taken
;; Keeps: Y
.proc TakeGraphics
    lda GraphicsDevice
    bne Done
    ldx GraphicsName
    NextCharacter:
    lda GraphicsName,x
    cmp DeviceName,x
    bne Done
    dex
    bpl NextCharacter
    jsr OpenDevice
    sty GraphicsDevice
    ldx #0
    Done:
    rts
.endproc

;; Takes a device as a disk drive when <DeviceName> is `.D1` to `.D6`: the digit gives its place in <DiskDevices>.
;; In: Y = the SOS device number
;; Out: zero = set when it was taken
;; Keeps: Y
.proc TakeDisk
    ; Is the name three characters, the first two .D?
    lda DeviceName
    cmp #.strlen(".D1")
    bne Done
    lda DeviceName+1
    cmp #'.'
    bne Done
    lda DeviceName+2
    cmp #'D'
    bne Done

    ; Find the digit.
    lda #'1'
    ldx #0
    NextDigit:
    cmp DeviceName+3
    beq Found
    inx
    clc
    adc #1
    cpx #MAX_DISKS
    bmi NextDigit

    ; None: INX clears the zero flag, and BPL always branches.
    inx
    bpl Done
    Found:
    tya
    sta DiskDevices,x
    lda #0
    Done:
    rts
.endproc

;; Writes a character to the console.
;; In: A = the character
.proc WriteCharacter
    sta Character
    lda #4
    sta SosParameters
    lda ConsoleDevice
    sta SosParameter
    lda CharacterAddress
    sta SosParameter+1
    lda CharacterAddress+1
    sta SosParameter+2
    lda #1
    sta SosParameter+3
    lda #0
    sta SosParameter+4
    SosCall SOS_DEVICE_WRITE, SosParameters
    rts

    ;; The character.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Finds the SOS devices for the units, sets the console up, and goes on to <Initialize>.
;;
;; It takes the devices in the order of their numbers, until SOS has no more. Each is offered to the units that have a
;; name to look for, and any other is an attached unit once it opens as a file.
.proc FindDevices
    lda #1
    bne Begin

    ;; Not 0 to empty SOS's prefix and set the console up at the end.
    ClearsPrefix:
    .byte 0
    .byte 0

    ;; Where <Restart> comes in.
    KeepPrefix:
    lda #0
    Begin:
    sta ClearsPrefix

    ; Close every file: file 0 stands for all.
    ldy #1
    sty SosParameters
    dey
    sty SosParameter
    SosCall SOS_CLOSE, SosParameters

    ; Forget the devices.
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
    ldy #0
    sty AttachedCount

    ; Ask for each device's name, and for nothing in the list. An error means there are no more.
    ldy #1
    lda #4
    sta SosParameters
    lda NoListAddress
    sta SosParameter+3
    lda NoListAddress+1
    sta SosParameter+4
    NextDevice:
    sty SosParameter
    lda DeviceNameAddress
    sta SosParameter+1
    lda DeviceNameAddress+1
    sta SosParameter+2
    lda #0
    sta SosParameter+5
    SosCall SOS_DEVICE_INFORMATION, SosParameters
    bne SetUpConsole

    ; Is it one of the units with a name?
    jsr TakeConsole
    beq Step
    jsr TakePrinter
    beq Step
    jsr TakeRemote
    beq Step
    jsr TakeDisk
    beq Step
    jsr TakeGraphics
    beq Step

    ; No: it is an attached unit, if it opens. The count goes up first, so the last place in the table is never filled.
    jsr OpenDevice
    bne Step
    inc AttachedCount
    ldx AttachedCount
    cpx #MAX_ATTACHED
    bpl Step
    tya
    sta AttachedDevices-1,x
    Step:
    iny
    bne NextDevice

    ; Empty SOS's prefix, unless this is a restart.
    SetUpConsole:
    lda ClearsPrefix
    beq Go
    ldy #1
    sty SosParameters
    lda DeviceNameAddress
    sta SosParameter
    lda DeviceNameAddress+1
    sta SosParameter+1
    dey
    sty DeviceName
    SosCall SOS_SET_PREFIX, SosParameters

    ; Turn off the console driver's editing keys: character copy, character delete, line delete and escape.
    lda #3
    sta SosParameters
    lda ConsoleDevice
    sta SosParameter
    lda ConsoleZerosAddress
    sta SosParameter+2
    lda ConsoleZerosAddress+1
    sta SosParameter+3
    lda #CONSOLE_CONTROL_CHARACTER_COPY
    sta SosParameter+1
    SosCall SOS_DEVICE_CONTROL, SosParameters
    .assert CONSOLE_CONTROL_CHARACTER_DELETE = CONSOLE_CONTROL_CHARACTER_COPY + 1, "The code goes up by 1."
    inc SosParameter+1
    SosCall SOS_DEVICE_CONTROL, SosParameters
    .assert CONSOLE_CONTROL_LINE_DELETE = CONSOLE_CONTROL_CHARACTER_DELETE + 1, "The code goes up by 1."
    inc SosParameter+1
    SosCall SOS_DEVICE_CONTROL, SosParameters
    .assert CONSOLE_CONTROL_ESCAPE = CONSOLE_CONTROL_LINE_DELETE + 1, "The code goes up by 1."
    inc SosParameter+1
    SosCall SOS_DEVICE_CONTROL, SosParameters

    ; Make the viewport the whole screen, clear it, and have it scroll, wrap, and move on after each character. Return
    ; does not move the cursor down.
    lda #SCREEN_WHOLE_VIEWPORT
    jsr WriteCharacter
    lda #SCREEN_CLEAR
    jsr WriteCharacter
    lda #SCREEN_SET_MOTION
    jsr WriteCharacter
    lda #SCREEN_MOTION
    jsr WriteCharacter

    ; Keep the interpreter's bank for the break key's event.
    lda BANK_REGISTER
    and #BANK_MASK
    sta XBytes + $FE
    sta SetBreakEvent::Bank
    Go:
    jmp StartInitialize
.endproc

;; Opens the device <DeviceName> names as a file, so that SOS lets its driver read and write. It keeps the first
;; <OpenDevice::KEPT_BYTES> bytes of <SosParameters>, which is as many as <FindDevices> uses.
;; Out: A = the SOS error; zero flag = set when it opened
;; Keeps: Y, SosParameters
.proc OpenDevice

    ;; The SOS error.
    Error = $00

    ;; How many bytes of <SosParameters> it keeps.
    KEPT_BYTES = 7

    ; Keep the caller's parameters.
    ldx #KEPT_BYTES - 1
    Keep:
    lda SosParameters,x
    pha
    dex
    bpl Keep

    ; Open the device.
    lda #4
    sta SosParameters
    lda DeviceNameAddress
    sta SosParameter
    lda DeviceNameAddress+1
    sta SosParameter+1
    lda NoListAddress
    sta SosParameter+3
    lda NoListAddress+1
    sta SosParameter+4
    lda #0
    sta SosParameter+5
    SosCall SOS_OPEN, SosParameters
    sta Error

    ; Put them back.
    ldx #0
    PutBack:
    pla
    sta SosParameters,x
    inx
    cpx #KEPT_BYTES
    bne PutBack
    lda Error
    rts
.endproc

;; What <UNITSTATUS at StandardProcedures::UnitStatus> does for every device: a SOS status or control request, as the
;; control word says.
;;
;; The control word's bit 1 is set for control and clear for status, and bits 2-9 are SOS's code. In this routine
;; bit 0 matters only for the remote line, whose request goes to its output device when the bit is clear.
;; In:
;;   Stack = under the return address: the list's address, then the control word
;;   SosParameter = the SOS device number
;;   UnitRequest::SplitsRemote = not 0 for the remote line, whose output device is in
;;     <UnitRequest::OutputDevice>
;; Out: X = the SOS error
.proc UnitRequest

    ;; The control word's low byte.
    ControlWord = $00

    ;; Not 0 for a unit with a second device for output.
    SplitsRemote = $01

    ;; The second device's number.
    OutputDevice = $02

    ;; The return address.
    Caller = $04

    ;; The list's address, in the data's banks.
    List = $FE

    ; Pull the return address and the list, which SOS finds through zero page.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta List
    pla
    sta List+1
    lda XBytes+DataBase+1
    sta XBytes+List+1
    lda #<List
    sta SosParameter+2
    lda #0
    sta SosParameter+3
    lda #3
    sta SosParameters

    ; The code is the control word's bits 2-9.
    pla
    sta ControlWord
    pla
    ror a
    tax
    lda ControlWord
    ror a
    tay
    txa
    ror a
    tya
    ror a
    sta SosParameter+1

    ; The remote line's output device, unless bit 0 is set.
    lda ControlWord
    ror a
    tay
    lda SplitsRemote
    beq Chosen
    bcs Chosen
    lda OutputDevice
    sta SosParameter

    ; Bit 1: status, or control. SOS gives the carry back as it was, so afterwards it still says which.
    Chosen:
    tya
    ror a
    bcs Control
    SosCall SOS_DEVICE_STATUS, SosParameters
    bcc Asked
    Control:
    SosCall SOS_DEVICE_CONTROL, SosParameters
    Asked:
    tax

    ; Follow the console's keyboard mode, which says how many bytes a key gives (see ConsoleRead). Y is not 0 here, as
    ; it was meant to be, but the control word shifted right with its bit 1 on top, $87: this reads the byte that far
    ; into the list, not the mode.
    bcc Done
    lda SosParameter
    cmp ConsoleDevice
    bne Done
    lda SosParameter+1
    cmp #CONSOLE_CONTROL_KEYBOARD_MODE
    bne Done
    lda (List),y
    sta KeyboardMode
    lda #0
    sta HasModifiers

    Done:
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

;; Resets the device in <SosParameter>, with control code 0.
;; Out: X = the SOS error
.proc ResetDevice
    lda #3
    sta SosParameters
    lda #CONTROL_RESET
    sta SosParameter+1
    lda NoListAddress
    sta SosParameter+2
    lda NoListAddress+1
    sta SosParameter+3
    SosCall SOS_DEVICE_CONTROL, SosParameters
    tax
    rts
.endproc
