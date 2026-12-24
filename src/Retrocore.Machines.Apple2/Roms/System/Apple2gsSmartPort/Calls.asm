; retrocore: style=strict
;; The calls ($6AB5-$6E19).

;; Slot 5's ROM page comes here, in native mode with 8-bit registers, and gets back with RTL.
;; In: carry = set to start from the disk
;; In: SmartPortCallKind = the kind of call
;; Out: A = the error or 0, carry = set for an error, or what <StartFromDisk> gives for a start
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first
;; Out: DBR = $E1, or 0 after a start's message
.proc SmartPortCall
.if ROM_VERSION = 0

    ; The direct page is page zero. A and the flags stay.
    php
    xba
    phk
    plb
    pea 0
    pld
    lda #SMARTPORT_TRIES
    sta SmartPortTries
    xba
    plp
.else
    phk
    plb
.endif
    bcc RunCall
    jmp StartFromDisk
.endproc

;; Runs a call: reads its parameters into page zero, in the order that a device gets them in a command packet, and goes
;; on to <ControllerCall> for unit 0 and to <UnitCall> for a device.
;;
;; A SmartPort call has its command after the jsr, then the address of its list, 2 bytes or an extended call's 4. ProDOS
;; has its parameters in page zero. The caller's page zero from <SavedPage> on is put back at the end, but in ROM 00 and
;; ROM 01 a SmartPort call has changed <ListPointer>'s 4 bytes before it is saved.
;; In: SmartPortCallKind = the kind of call
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first
;; Out: DBR = $E1
.proc RunCall
    cld
.if ROM_VERSION != 3
    lda SmartPortCallKind
    bmi SaveStatus

    ; The return address is the last byte of the jsr. It goes on by 3 bytes, or by 5 for an extended call.
    rep #%00100000
    .a16
    lda CALLER_RETURN,s
    sta ReturnedCounts
    sta ListPointer
    stz ListPointer + 2
    ldy #1
    sep #%00100000
    .a8
    lda [ListPointer],y

    ; The Z flag, bit 1 of the status, is the 2 bytes that a standard call does not have.
    and #COMMAND_EXTENDED
    php
    pla
    rep #%00100000
    .a16
    and #STATUS_ZERO
    eor #STATUS_ZERO
    clc
    adc #3
    adc CALLER_RETURN,s
    sta CALLER_RETURN,s
    sep #%00100000
    .a8
.endif

    ;; Keeps the caller's status, and holds the interrupts.
    SaveStatus:
    php
    lda 1,s
    sta CallerStatus
    sei
    jsr SaveZeroPage
.if ROM_VERSION = 3
    phk
    plb
    stz ListPointer + 2
    lda SmartPortCallKind
    bmi CheckValid

    ; The return address, under the status, is the last byte of the jsr. It goes on by 3 bytes, or by 5 for an extended
    ; call: COMMAND_EXTENDED is in the word's high byte, the command's.
    rep #%00110000
    .a16
    .i16
    lda 8,s
    sta ReturnedCounts
    sta ListPointer
    lda [ListPointer]
    ldy #3
    and #COMMAND_EXTENDED << 8
    beq SkipParameters
    ldy #5

    ;; Y has the bytes after the jsr.
    SkipParameters:
    tya
    clc
    adc 8,s
    sta 8,s
    sep #%00110000
    .a8
    .i8

    ;; The check byte must be the other's bits turned over.
    CheckValid:
    jsr WaitMotorOff
    lda SmartPortValid
    eor #$FF
    cmp SmartPortValidCheck
    beq GetParameters
    lda #INIT_AGAIN
    jsr FindDevices
.else
    jsr WaitMotorOff
    lda l:BusState
    cmp #BUS_READY
    bne Find
    lda SmartPortValid
    cmp #SMARTPORT_VALID
    bne Find
    eor #$FF
    eor SmartPortValidCheck
    beq GetParameters

    ;; The devices have no units, or <BusState> says that they must be found again.
    Find:
    lda #0
    jsr FindDevices
.endif

    ;; The devices are known.
    GetParameters:
    lda SmartPortCallKind
.if ROM_VERSION = 3
    bpl GetCommand
.else
    bpl SetUnit
.endif
    ldx #5

    ;; ProDOS's command, unit, buffer and block go to the places of the command, the count, the buffer and the block.
    NextProDos:
    lda ProDosCall,x
    sta Command,x
    dex
    bpl NextProDos
    stz Parameters + 4
    stz Parameters + 5
    stz Parameters + 6

    ;; The unit from ProDOS's: its bit 7 is the drive, and slot 2 has the third unit and the fourth.
    SetUnit:
    lda ParameterCount
    rol a
    php
    rol a
    rol a
    plp
    rol a
    and #3
    eor #2
    tax
    inx
    stx ParameterCount
.if ROM_VERSION = 3

    ;; Goes on for a device.
    ToUnitCall:
    brl UnitCall
.else
    stz ListPointer + 2
    lda SmartPortCallKind
    bpl GetCommand
    jmp UnitCall
.endif

    ;; A SmartPort call: its command, and the address of its list.
    GetCommand:
    ldy #1
    lda [ListPointer],y
    sta Command
    iny
    rep #%00110000
    .a16
    .i16
    lda [ListPointer],y
    tax
    sep #%00100000
    .a8
    bit Command
    bvc SetList
    rep #%00100000
    .a16
    iny
    iny
    lda [ListPointer],y
    sta ListPointer + 2

    ;; The list's address is complete.
    SetList:
    stx ListPointer
    sep #%00110000
    .a8
    .i8
    lda Command
    and #<(~COMMAND_EXTENDED)
    tax
    lda #ERROR_BAD_COMMAND
    cpx #COMMAND_COUNT
    bcc GetList

    ;; Ends with the error in A.
    Error:
    jmp EndCall::SetError

    ;; The list: its count of parameters, the unit, and what follows.
    GetList:
    ldy #0
    lda [ListPointer],y
    sta ListCount
    iny
    lda [ListPointer],y
    sta ParameterCount
    rep #%00100000
    .a16
    lda Command
    sta BufferPointer
    sep #%00100000
    .a8
    ldx #11
    ldy #11
    bvs NextParameter
    ldy #8

    ;; The next byte of the list, last first.
    NextParameter:
    lda [ListPointer],y
    sta BufferPointer,x
    dex
    dey
    cpy #1
    bne NextParameter
    bvc Dispatch
    rep #%00110000
    .a16
    .i16
    ldx BufferPointer
    lda BufferPointer + 2
    sta BufferPointer
    lda Command
    sta BufferPointer + 1
    stx Command
    sep #%00110000

    ;; The data bank is the code's.
    Dispatch:
    .a8
    .i8
    phk
    plb
.if ROM_VERSION = 3
    lda Command
    and #<(~COMMAND_EXTENDED)
    tax
    lda ParameterCount
    beq ControllerCall

    ; Init is only for unit 0, and units from $7F on are refused.
    cmp #$7F
    bcs Refuse
    cpx #COMMAND_INIT
    bne ToUnitCall

    ;; Refuses the unit.
    Refuse:
    brl ControllerCall::BadUnit
.else
    lda ParameterCount
    bne UnitCall
.endif
.endproc

;; A call to unit 0, SmartPort itself: Status with code 0, Init, and Control with codes 0 and 1, which it refuses since
;; no device here interrupts.
;; Out: DBR = $E1
.proc ControllerCall
    bit Command
    bvs CheckCount
    jsr MoveParameters

    ;; The list must have the command's count of parameters.
    CheckCount:
.if ROM_VERSION != 3
    lda Command
    and #<(~COMMAND_EXTENDED)
    tax
.endif
    lda l:CommandCounts,x
    and #<(~COMMAND_SENDS)
    tay
    lda #ERROR_BAD_PARAMETER_COUNT
    cpy ListCount
    bne RunCall::Error
    cpx #COMMAND_INIT
    bne CheckStatus
.if ROM_VERSION = 3
    lda #INIT_AGAIN
.else
    lda #$FF
    sta SmartPortValid
    lda #0
.endif
    jsr FindDevices

    ;; No error.
    NoError:
    lda #0
    jsr UseBankE1
.if ROM_VERSION = 3
    brl EndCall::Finish

    ;; Ends with the error in A.
    ToError:
    brl RunCall::Error
.else
    jmp EndCall::Finish

    ;; Ends with the error in A.
    ToError:
    bra RunCall::Error
.endif

    ;; `Status` has only the code 0.
    CheckStatus:
    txa
    bne CheckControl
    lda #ERROR_BAD_CONTROL
    ldx DeviceParameters
.if ROM_VERSION = 3
    bne ToError
.else
    bne RunCall::Error
.endif
    txa
    ldy #STATUS_SIZE - 1

    ;; The next byte, last first.
    NextZero:
    sta [BufferPointer],y
    dey
    bne NextZero
    lda DeviceCount
    sta [BufferPointer],y
    iny
    lda #0
    sta [BufferPointer],y
    lda #STATUS_SIZE
    dey
    jsr SetCounts
    bra NoError

    ;; `Control` has only codes that it refuses.
    CheckControl:
    cmp #COMMAND_CONTROL
    bne BadUnit
    ldx DeviceParameters
    beq NoInterrupt
    dex
    beq NoInterrupt
    lda #ERROR_BAD_CONTROL

    ;; Ends with the error in A.
    ToErrorAgain:
    bne ToError

    ;; SmartPort itself does not have the command, or ROM 03 refuses the unit.
    BadUnit:
    lda #ERROR_BAD_UNIT
    bne ToError

    ;; Codes 0 and 1 are for the devices' interrupts.
    NoInterrupt:
    lda #ERROR_NO_INTERRUPTS
    bne ToError
.endproc

;; A call to a device: finds which it is by <UnitMap> and calls the RAM disk's, the ROM disk's or the 3.5-inch drives'
;; code, or goes on to <BusCall>.
;; In: ParameterCount = the caller's unit, ListCount = the list's count of parameters
;; Out: DBR = $E1
.proc UnitCall
    lda DeviceCount
    tax
    lda #ERROR_NO_DRIVE
    cpx ParameterCount
    bcc ControllerCall::ToErrorAgain

    ;; Makes the command packet: its contents are the 9 bytes from <Command>.
    Again:
    lda #COMMAND_PACKET_SIZE
    sta PacketSize
    stz PacketSize + 1
    lda #Command
    sta PacketPointer
    stz PacketPointer + 1
    stz PacketPointer + 2
    stz PacketPointer + 3
    lda SmartPortCallKind
    bpl SwapUnit
    ldx Command
    lda l:CommandCounts,x
    and #<(~COMMAND_SENDS)
    sta ListCount
    lda Command
    bne SwapUnit

    ; ProDOS's status has the code 0.
    sta Parameters + 1
    sta Parameters + 2

    ;; The unit and the count change places: the count is the packet's second byte.
    SwapUnit:
    lda ListCount
    ldx ParameterCount
    stx Unit
    sta ParameterCount
    txa
    cmp #MAPPED_UNITS + 1
    bcs BusCall

    ; The Control Panel's choice changes the first four units.
    dex
    jsr UseBankE1
    lda a:UnitMap,x
    sta Unit
    cmp a:FirstBusUnit
    bcs BusCall
    bit Command
    bvs CheckRamDisk
    jsr MoveParameters

    ;; The device's own unit says whose it is.
    CheckRamDisk:
    lda Unit
    cmp a:RamDiskUnit
    beq RamDisk
    cmp a:RomDiskUnit
    beq RomDisk
    jsr PrepareDriver
    jsr CallDrives
    sta PacketStatus
    stx a:ReturnedCounts
    sty a:ReturnedCounts + 1

    ;; Ends with the error in <PacketStatus>.
    End:
    jmp EndCall

    ;; The RAM disk.
    RamDisk:
    jsr PrepareDriver
    jsr CallRamDisk

    ;; The count of bytes that the driver gave.
    StoreCounts:
    lda PacketStatus + 1
    sta ReturnedCounts
    lda PacketStatus + 2
    sta ReturnedCounts + 1
    bra End

    ;; The ROM disk.
    RomDisk:
    jsr PrepareDriver
    jsr CallRomDisk
    bra StoreCounts
.endproc

;; A call to a device on the bus: sends the command, the contents that go with it, and receives the answer. Without a
;; good answer the call starts again, up to 3 times.
;; In: Command = the command, ParameterCount = its count, and the parameters
;; In: Unit = the unit, PacketPointer = <Command>'s address, PacketSize = 9
;; Out: DBR = $E1
.proc BusCall
    lda Command
    and #COMMAND_EXTENDED
    ora #TYPE_COMMAND
    sta PacketType
    jsr IdleBus
    jsr SendCommand
    bcs BusError
    rep #%00100000
    .a16
    lda Parameters
    sta PacketPointer
    stz PacketPointer + 2
    sep #%00100000

    ; An extended call has its buffer elsewhere.
    .a8
    bit Command
    bvc CheckContents
    rep #%00100000
    .a16
    lda BufferPointer
    sta PacketPointer
    sep #%00100000
    .a8
    lda BufferTop
    xba
    lda BufferPointer + 2
    rep #%00100000
    .a16
    sta PacketPointer + 2
    sep #%00100000

    ;; A command that sends data has it in a second packet.
    CheckContents:
    .a8
    lda Command
    and #<(~COMMAND_EXTENDED)
    tax
    lda CommandCounts,x
    bpl GetAnswer
    cpx #COMMAND_CONTROL
    bne CheckWriteBlock
    ldy #1

    ; A control list starts with its size.
    lda [PacketPointer],y
    tax
    dey
    lda [PacketPointer],y
    pha
    clc
    lda #2
    adc PacketPointer
    sta PacketPointer
    pla
    bcc SetSize
.if ROM_VERSION = 3
    rep #%00100000
    .a16
    inc PacketPointer + 1
    sep #%00100000
    .a8
.else
    inc PacketPointer + 1
.endif
    bra SetSize

    ;; `WriteBlock` sends a block.
    CheckWriteBlock:
    cpx #COMMAND_WRITE_BLOCK
    bne OtherSize
    lda #<BLOCK_SIZE
    ldx #>BLOCK_SIZE
    bne SetSize

    ;; `Write`'s size, in a standard call's place: an extended call has it one byte lower.
    OtherSize:
    ldx Parameters + 3
    lda Parameters + 2

    ;; Sends the contents.
    SetSize:
    stx PacketSize + 1
    sta PacketSize
    lda #TYPE_DATA
    sta PacketType
    jsr SendData
    bcc GetAnswer

    ;; The device does not answer.
    BusError:
    jsr UseBankE1
    lda #ERROR_BUS
    bne EndCall::SetError

    ;; The answer goes to the buffer, or to <DeviceParameters> for ProDOS's status.
    GetAnswer:
    lda SmartPortCallKind
    bpl Receive
    lda Command
    bne Receive
    lda #<DeviceParameters
    ldx #>DeviceParameters
    sta PacketPointer
    stx PacketPointer + 1

    ;; Receives it.
    Receive:
    jsr ReceiveWithTries
    bcc Received
    lda SmartPortTries
    dec a
    sta SmartPortTries
    beq BusError
    lda Unit
    ldx ParameterCount
    stx Unit
    sta ParameterCount
    brl UnitCall::Again

    ;; The answer came: its size is what X and Y get.
    Received:
    jsr GetPacketSize
    jsr SetCounts
    jsr UseBankE1
.endproc

;; Ends a call: gives ProDOS a status in its own terms, and one of its own errors for every other, or none for those
;; from <ERROR_SOFT> on; gives the disk port, page zero and the interrupts back to the caller.
;; In: PacketStatus = the error or 0, DBR = $E1
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first
;; Out: DBR = $E1
;; Entry:
;;   SetError = with the error in A
;;   Finish = with the error in A that the caller gets, and DBR = $E1
.proc EndCall
    lda Command
    bne GetError
    lda a:SmartPortCallKind
    bpl GetError

    ; The status that ProDOS asked for is in <DeviceParameters>: the count of blocks goes to it in X and Y.
    lda DeviceParameters + 1
    sta a:ReturnedCounts
    lda DeviceParameters + 2
    sta a:ReturnedCounts + 1
    lda DeviceParameters
.if ROM_VERSION = 3

    ; Bit 4 of the status is clear when there is no disk, and bit 2 is set for a protected one.
    bit #%00010000
    bne CheckProtected
    lda #ERROR_OFFLINE
    bra SetError

    ;; There is a disk.
    CheckProtected:
    lsr a
    lsr a
    lsr a
    lda #ERROR_WRITE_PROTECTED
    bcs SetError
.else
    lsr a
    lsr a
    lsr a
    bcc CheckOnLine
    lda #ERROR_WRITE_PROTECTED
    bra SetError

    ;; Bit 4 of the status is clear when there is no disk.
    CheckOnLine:
    lsr a
    lsr a
    lda #ERROR_OFFLINE
    bcc SetError
.endif

    ;; Any other call, and a status without an error.
    GetError:
    lda PacketStatus

    ;; Keeps the error in A, and makes it ProDOS's for its calls.
    SetError:
    jsr UseBankE1
    sta a:DiskError
    tax
    beq Finish
    pha
    lda a:SmartPortCallKind
    rol a
    pla
    bcc Finish
    ldx #0
    cmp #ERROR_SOFT
    bcs UseX
    ldx #ERROR_IO
    cmp #ERROR_WRITE_PROTECTED
    beq Finish
    cmp #ERROR_NO_DRIVE
    beq Finish
    cmp #ERROR_OFFLINE
    beq Finish

    ;; The error in X.
    UseX:
    txa

    ;; Gives the error in A to the caller.
    Finish:
    sta a:ReturnedError
    phb
    jsr ReleaseIwm
    jsr RestoreZeroPage
    plb
    plp
    lda a:ReturnedCounts
    tax
    lda a:ReturnedError
    pha
    lda a:ReturnedCounts + 1
    tay
    clc
    pla
    beq Return
    sec

    ;; The carry is set for an error.
    Return:
    rtl
.endproc

;; Puts a standard call's parameters where an extended call's are, for the code that is not on the bus.
;; In: Parameters = the list from its third byte
;; Out: BufferPointer = the buffer, with bank 0, and the rest from <DeviceParameters>, with zeros after them
.proc MoveParameters
.if ROM_VERSION != 0
    lda Command
    cmp #COMMAND_READ
    bcs Move
    stz DeviceParameters + 4
    stz DeviceParameters + 5
.endif

    ;; The buffer goes back by 5 bytes, and the rest by 1.
    Move:
    rep #%00100000
    .a16
    lda Parameters
    sta BufferPointer
    lda Parameters + 2
    sta DeviceParameters
.if ROM_VERSION = 0
    sep #%00110000
    .a8
    lda Parameters + 4
    sta DeviceParameters + 2
    stz DeviceParameters + 3
.else
    lda Parameters + 4
    sta DeviceParameters + 2
    lda Parameters + 5
    sta DeviceParameters + 3
    sep #%00110000
    .a8
.endif
    stz BufferTop
    stz BufferPointer + 2
.if ROM_VERSION != 0
    stz DeviceParameters + 5
.endif
    rts
.endproc

;; Leaves the IWM for the 5.25-inch drives: the motor line off, the bus not enabled, and the mode 0.
;; Out: DBR = $FF
.proc ReleaseIwm
    jsr UseBankE1
    lda MotorOff + IWM_SWITCHES
    bit LoadLatch + IWM_SWITCHES
    lda #IWM_MODE_RELEASE
    sta WriteMode + IWM_SWITCHES
    ldy #5

    ;; Gives the IWM time.
    Wait:
    dey
    bne Wait

    ;; Waits for the motor line.
    WaitMotor:
    lda ReadMode + IWM_SWITCHES
    and #IWM_MOTOR_ON
    bne WaitMotor
    ldy #0
    ldx #IWM_SWITCHES
    jsr WriteIwmMode
    jsr UseBankE1
    lda DataLatch + IWM_SWITCHES
    lda Phase1Off + IWM_SWITCHES
    lda Phase3Off + IWM_SWITCHES
    lda MotorOff + IWM_SWITCHES
    phk
    plb
    rts
.endproc
