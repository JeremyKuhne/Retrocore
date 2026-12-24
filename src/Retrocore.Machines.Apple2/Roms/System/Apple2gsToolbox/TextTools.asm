; retrocore: style=strict
;; The Text Tools, tool set 12: their table, and the functions for the devices ($A747-$A9A7). A program reads from and
;; writes to three devices: the input, the output and the error output.

;; The functions of the Text Tools: the count of entries with this one, and each function's address less one.
TextFunctions:
    .dword (TextFunctionsEnd - TextFunctions) / 4
    .dword FIRMWARE_BANK + TextBootInit - 1
    .dword FIRMWARE_BANK + TextStartUp - 1
    .dword FIRMWARE_BANK + TextStartUp - 1
    .dword FIRMWARE_BANK + TextVersion - 1
    .dword FIRMWARE_BANK + TextBootInit - 1
    .dword FIRMWARE_BANK + TextStatus - 1
    .dword FIRMWARE_BANK + TextStartUp - 1
    .dword FIRMWARE_BANK + TextStartUp - 1
    .dword FIRMWARE_BANK + SetInGlobals - 1
    .dword FIRMWARE_BANK + SetOutGlobals - 1
    .dword FIRMWARE_BANK + SetErrGlobals - 1
    .dword FIRMWARE_BANK + GetInGlobals - 1
    .dword FIRMWARE_BANK + GetOutGlobals - 1
    .dword FIRMWARE_BANK + GetErrGlobals - 1
    .dword FIRMWARE_BANK + SetInputDevice - 1
    .dword FIRMWARE_BANK + SetOutputDevice - 1
    .dword FIRMWARE_BANK + SetErrorDevice - 1
    .dword FIRMWARE_BANK + GetInputDevice - 1
    .dword FIRMWARE_BANK + GetOutputDevice - 1
    .dword FIRMWARE_BANK + GetErrorDevice - 1
    .dword FIRMWARE_BANK + InitTextDev - 1
    .dword FIRMWARE_BANK + CtlTextDev - 1
    .dword FIRMWARE_BANK + StatusTextDev - 1
    .dword FIRMWARE_BANK + WriteChar - 1
    .dword FIRMWARE_BANK + WriteChar::ErrWriteChar - 1
    .dword FIRMWARE_BANK + WriteLine - 1
    .dword FIRMWARE_BANK + WriteLine::ErrWriteLine - 1
    .dword FIRMWARE_BANK + WriteString - 1
    .dword FIRMWARE_BANK + WriteString::ErrWriteString - 1
    .dword FIRMWARE_BANK + TextWriteBlock - 1
    .dword FIRMWARE_BANK + TextWriteBlock::ErrWriteBlock - 1
    .dword FIRMWARE_BANK + WriteCString - 1
    .dword FIRMWARE_BANK + WriteCString::ErrWriteCString - 1
    .dword FIRMWARE_BANK + ReadChar - 1
    .dword FIRMWARE_BANK + TextReadBlock - 1
    .dword FIRMWARE_BANK + ReadLine - 1

;; The byte after <TextFunctions>.
TextFunctionsEnd:

;; TextBootInit: makes slot 3 the three devices, for the BASIC entries of its firmware, with the high bit set in each
;; character. TextReset does the same.
;; Out: A = 0, carry = clear
.proc TextBootInit
    phb
    pea $E115
    plb
    plb
    ldx #TEXT_DEVICES_SIZE - 2

    ;; Clears the devices.
    ClearNext:
    stz a:TextDeviceTypes,x
    dex
    dex
    bpl ClearNext
    lda #$FF | ASCII_HIGH_BIT << 8
    sta a:TextMasks
    sta a:TextMasks + 2
    sta a:TextMasks + 4
    lda #SLOT_80_COLUMNS
    sta a:TextDevicePlaces
    sta a:TextDevicePlaces + 4
    sta a:TextDevicePlaces + 8
    plb
    jmp Return0
.endproc

;; TextStartUp: does nothing. TextShutDown and functions 7 and 8 do the same.
;; Out: A = 0, carry = clear
.proc TextStartUp
    jmp Return0
.endproc

;; TextVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
.proc TextVersion
    lda #TEXT_VERSION
    sta 7,s
    jmp Return0
.endproc

;; TextStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
.proc TextStatus
    lda #$FFFF
    sta 7,s
    jmp Return0
.endproc

;; SetInGlobals: sets the masks for the input's characters.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetMasks = X is the device, times 2
.proc SetInGlobals
    ;; The bits to set in a character.
    OrMask = $09

    ;; The bits to keep of it.
    AndMask = $0B

    ldx #0

    ;; Sets the masks of a device.
    SetMasks:
    phd
    tsc
    tcd
    phb
    pea $E115
    plb
    plb
    sep #%00100000
    .a8
    lda OrMask
    sta a:TextMasks + 1,x
    lda AndMask
    sta a:TextMasks,x
    plb
    rep #%00100000
    .a16
    jmp Return4::PullPage
.endproc

;; SetOutGlobals: sets the masks for the output's characters.
;; Out: A = 0, carry = clear
.proc SetOutGlobals
    ldx #2
    bra SetInGlobals::SetMasks
.endproc

;; SetErrGlobals: sets the masks for the error output's characters.
;; Out: A = 0, carry = clear
.proc SetErrGlobals
    ldx #4
    bra SetInGlobals::SetMasks
.endproc

;; GetInGlobals: puts the masks for the input's characters in the caller's results.
;; Out: A = 0, carry = clear
;; Entry:
;;   GetMasks = X is the device, times 2
.proc GetInGlobals
    ;; The bits to set in a character.
    OrMask = $09

    ;; The bits to keep of it.
    AndMask = $0B

    ldx #0

    ;; Gets the masks of a device.
    GetMasks:
    phd
    tsc
    tcd
    phb
    pea $E115
    plb
    plb
    sep #%00100000
    .a8
    lda a:TextMasks + 1,x
    sta OrMask
    lda a:TextMasks,x
    sta AndMask
    rep #%00100000
    .a16
    plb
    jmp Return0::PullPage
.endproc

;; GetOutGlobals: puts the masks for the output's characters in the caller's results.
;; Out: A = 0, carry = clear
.proc GetOutGlobals
    ldx #2
    bra GetInGlobals::GetMasks
.endproc

;; GetErrGlobals: puts the masks for the error output's characters in the caller's results.
;; Out: A = 0, carry = clear
.proc GetErrGlobals
    ldx #4
    bra GetInGlobals::GetMasks
.endproc

;; SetInputDevice: sets the input.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetDevice = X is the device
.proc SetInputDevice
    ;; The device's slot, or the address of its driver in RAM.
    Place = $0A

    ;; <DEVICE_BASIC>, <DEVICE_PASCAL> or <DEVICE_RAM>. The code does not check it.
    Type = $0E

    ldx #0

    ;; Sets a device.
    SetDevice:
    phd
    phb
    tsc
    tcd
    pea $E115
    plb
    plb
    txa
    asl a
    asl a
    tay
    sep #%00100000
    .a8
    lda Type
    sta a:TextDeviceTypes,x
    rep #%00100000
    .a16
    lda Place
    sta a:TextDevicePlaces,y
    lda Place + 2
    sta a:TextDevicePlaces + 2,y
.if ROM_VERSION = 3
    ; A slot with a card gets the bit for that, as <SlotArbiterVector> wants it.
    lda Type
    cmp #DEVICE_RAM
    beq Finish
    lda a:TextDevicePlaces,y
    cmp #SLOT_CARD
    bcs Finish
    phy
    pha
    lda #SLOTS_NO_DEPENDENCE
    jsl SlotArbiterVector
    txa
    plx
    ply
    lsr a

    ;; Moves the slot's bit to the carry: it is set for a built-in port.
    NextBit:
    lsr a
    dex
    bne NextBit
    bcs Finish
    lda a:TextDevicePlaces,y
    ora #SLOT_CARD
    sta a:TextDevicePlaces,y

    ;; Ends the call.
    Finish:
.endif
    plb
    jmp Return6::PullPage
.endproc

;; SetOutputDevice: sets the output.
;; Out: A = 0, carry = clear
.proc SetOutputDevice
    ldx #TEXT_OUTPUT
    bra SetInputDevice::SetDevice
.endproc

;; SetErrorDevice: sets the error output.
;; Out: A = 0, carry = clear
.proc SetErrorDevice
    ldx #TEXT_ERROR_OUTPUT
    bra SetInputDevice::SetDevice
.endproc

;; GetInputDevice: puts the input's place and type in the caller's results.
;; Out: A = 0, carry = clear
;; Entry:
;;   GetDevice = X is the device
.proc GetInputDevice
    ;; The device's slot, or the address of its driver in RAM.
    Place = $0A

    ;; Its type. The high byte stays as it was.
    Type = $0E

    ldx #0

    ;; Gets a device.
    GetDevice:
    phd
    phb
    tsc
    tcd
    pea $E115
    plb
    plb
    txa
    asl a
    asl a
    tay
    sep #%00100000
    .a8
    lda a:TextDeviceTypes,x
    sta Type
    rep #%00100000
    .a16
    lda a:TextDevicePlaces,y
    sta Place
    lda a:TextDevicePlaces + 2,y
    sta Place + 2
.if ROM_VERSION = 3
    lda Type
    cmp #DEVICE_RAM
    beq Finish

    ; The card's bit is not for the caller.
    lda Place
    and #SLOT_CARD - 1
    sta Place

    ;; Ends the call.
    Finish:
.endif
    plb
    jmp Return0::PullPage
.endproc

;; GetOutputDevice: puts the output's place and type in the caller's results.
;; Out: A = 0, carry = clear
.proc GetOutputDevice
    ldx #TEXT_OUTPUT
    bra GetInputDevice::GetDevice
.endproc

;; GetErrorDevice: puts the error output's place and type in the caller's results.
;; Out: A = 0, carry = clear
.proc GetErrorDevice
    ldx #TEXT_ERROR_OUTPUT
    bra GetInputDevice::GetDevice
.endproc

;; InitTextDev: starts a device.
;; Out: A = 0 or the error, carry = set for an error
.proc InitTextDev
.if ROM_VERSION = 0
    ;; The device's number, 0 to 2.
    Device = $0A
.else
    ;; What <BasicOutput> had, while the error output has it.
    OutputHook = $01

    ;; The device's number, 0 to 2.
    Device = $0C
.endif

.if ROM_VERSION = 3
    jsl CheckPatches
.endif
    phd
    phb
.if ROM_VERSION != 0
    pea 0
.endif
    tsc
    tcd
.if ROM_VERSION != 3
    sep #%00110000
    .a8
    .i8
.endif
    lda Device
    cmp #TEXT_DEVICES
.if ROM_VERSION = 3
    bcc CheckType
    ldx #ERROR_BAD_TEXT_DEVICE
    pla
.elseif ROM_VERSION = 0
    bcc CheckType

    ; A bug of Apple's: the registers still have 8 bits, so the return runs into a brk.
    ldx #1
    .a16
    .i16
.else
    bcc CheckType
    rep #%00110000
    .a16
    .i16

    ; A bug of Apple's: <OutputHook> is still on the stack, so the return goes wrong.
    ldx #ERROR_BAD_TEXT_DEVICE
.endif
    plb
    pld

    ;; Ends with the error in X. After the device's call that is, in ROM 00 and ROM 01, the driver's A, or the call's
    ;; parameter without firmware. ROM 03 comes here only without such a device.
    Fail:
    jmp Return2::WithError

    ;; Looks at the device's type.
    CheckType:
.if ROM_VERSION = 3
    sep #%00110000
.endif
    .a8
    .i8
    pea $E115
    plb
    plb
    tay
    lda a:TextDeviceTypes,y
    bne StartIt

    ; The BASIC entries take the slot's page as the hook.
    tya
    asl a
    asl a
    tax
    rep #%00100000
    .a16
    lda a:TextDevicePlaces,x
.if ROM_VERSION = 3
    and #SLOT_CARD - 1
.endif
    xba
    ora #SLOT_ROM_START
    cpy #TEXT_INPUT
.if ROM_VERSION = 0
    bne SetOutput
.else
    bne CheckError
.endif
    sta l:BasicInput
    bra SetNarrow

.if ROM_VERSION != 0
    ;; The error output's start may not change the output, so its hook is kept.
    CheckError:
    cpy #TEXT_ERROR_OUTPUT
    bne SetOutput
    pha
    lda l:BasicOutput
    sta OutputHook
    pla
.endif

    ;; Sets the output's hook. In ROM 00 the error output's start does this too, and the Monitor's output then goes
    ;; there.
    SetOutput:
    sta l:BasicOutput

    ;; Goes back to 8 bits.
    SetNarrow:
    sep #%00100000

    ;; Calls the device, with 0 for the parameter.
    StartIt:
    .a8
    lda #COMMAND_START
    jsr GetDriverFlags
.if ROM_VERSION != 0
    pha
    pha
    and #$7F
.endif
    rep #%00110000
    .a16
    .i16
    pea 0
    jsr CallDriver
.if ROM_VERSION = 3
    tax
    pla
.else
    plx
.endif
.if ROM_VERSION != 0
    pla
    php
    and #DRIVER_ERROR_OUTPUT | DRIVER_PASCAL
    cmp #DRIVER_ERROR_OUTPUT
    bne Finish

    ; The start set the hook for the error output, which has one of its own. A bug of Apple's: the start of a
    ; program's routine for the error output comes here too, and <OutputHook> is 0 then.
    lda l:BasicOutput
    sta ErrorOutputHook
    lda OutputHook
    sta l:BasicOutput

    ;; Ends with the call's carry.
    Finish:
    plp
    pla
.endif
    plb
    pld
.if ROM_VERSION != 3
    bcs Fail
    jmp Return2
.else
    jmp Return2::WithError
.endif
.endproc

;; CtlTextDev: gives a control code to a device. Those with BASIC entries have none.
;; Out: A = 0 or the error, carry = set for an error
.proc CtlTextDev
    ;; The control code.
    Code = $0A

    ;; The device's number, 0 to 2.
    Device = $0C

    phd
    phb
    tsc
    tcd
    sep #%00110000
    .a8
    .i8
    lda Device
    cmp #TEXT_DEVICES
    bcc CheckType

    ;; There is no such device, or it has no control codes. A bug of Apple's in ROM 00 and ROM 01: the index registers
    ;; are 8 bits wide here, which <Return2> is not made for, so the processor runs into a brk.
    BadDevice:
.if ROM_VERSION = 3
    rep #%00110000
    .a16
    .i16
    ldx #ERROR_BAD_TEXT_DEVICE
.else
    ldx #1
.endif
    plb
    pld

    ;; Ends with the error in X. After the device's call that is the call's parameter without firmware, or in ROM 00 and
    ;; ROM 01 the driver's A.
    Fail:
    jmp Return2::WithError

    ;; Looks at the device's type.
    CheckType:
    .a8
    tay
    pea $E115
    plb
    plb
    lda a:TextDeviceTypes,y
    beq BadDevice
    lda #COMMAND_CONTROL
    jsr GetDriverFlags
    rep #%00110000
    .a16
    .i16
    ldx Code
    phx
    jsr CallDriver
    plx
    plb
    pld
    bcs Fail
    jmp Return4
.endproc

;; StatusTextDev: asks a device for its status.
;; Out: A = 0 or the error, carry = set for an error
.proc StatusTextDev
    ;; The number of the request.
    Request = $0A

    ;; The device's number, 0 to 2.
    Device = $0C

    phd
    phb
    tsc
    tcd
    sep #%00110000
    .a8
    .i8
    lda Device
    cmp #TEXT_DEVICES
    bcc CallIt

    ; There is no such device. ROM 00's and ROM 01's bug of <CtlTextDev::BadDevice> is here too.
.if ROM_VERSION = 3
    rep #%00110000
    .a16
    .i16
    ldx #ERROR_BAD_TEXT_DEVICE
.else
    ldx #1
.endif
    plb
    pld

    ;; Ends with the error in X. After the device's call that is the call's parameter without firmware, or in ROM 00 and
    ;; ROM 01 the driver's A.
    Fail:
    jmp Return4::WithError

    ;; Calls the device.
    CallIt:
    .a8
    tay
    lda #COMMAND_STATUS
    jsr GetDriverFlags
    rep #%00110000
    .a16
    .i16
    ldx Request
    phx
    jsr CallDriver
    plx
    plb
    pld
    bcs Fail
    jmp Return4
.endproc
