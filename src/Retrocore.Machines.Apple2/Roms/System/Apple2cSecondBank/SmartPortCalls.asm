; retrocore: style=strict
;; SmartPort's and ProDOS's calls to the devices on the disk port, in the later IIc ROMs' second bank: from $CD4B on in
;; the second ROM ($00).

.scope SmartPort continued

;; Performs a call for the first bank's `SmartPort::CallInSecondBank`.
;;
;; The caller always clears the carry. With it set this would go to where the start from a disk is in the first bank of
;; the second ROM; at that address here is a part of the self-test.
;; In: carry = clear, X = the port, 5
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
.proc PerformCall
    bcc FromFirstBank
    jmp START_IN_FIRST_BANK

    ;; The call ends with a return to the first bank.
    FromFirstBank:
    lda #CALL_INTERNAL
    trb Port5CallKind
    ; Falls into RunCall.
.endproc

;; The bit of <SmartPort::CallKind> for a call from this bank.
CALL_INTERNAL = %01000000

;; In the first bank's `SmartPort::StartFromDisk` in the second ROM, past its first instruction.
START_IN_FIRST_BANK = $C523

;; Runs a call: reads its parameters into page zero, in the order that a device gets them in a command packet, and goes
;; on to <SmartPort::ControllerCall> for unit 0 and to <SmartPort::DeviceCall> for a device.
;;
;; A SmartPort call has its command after the jsr, then the address of its list. ProDOS has its parameters in page zero.
;; The caller's page zero from <SmartPort::SavedPage> on is put back at the end.
;; In: X = the port, 5, CallKind = the kind of call
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
;; Entry:
;;   Error = ends with the error in A
.proc RunCall
    cld
    txa
    tay
    lda CallKind,y
    bmi SavePage

    ; The return address is the last byte of the jsr. It goes on by 3 bytes, past the command and the address.
    pla
    sta ReturnedX,y
    clc
    adc #3
    tax
    pla
    sta ReturnedY,y
    adc #0
    pha
    txa
    pha

    ;; Keeps the caller's page zero, and holds the interrupts.
    SavePage:
    jsr WaitMotorOff
    php
    sei
    ldx #SAVED_PAGE_SIZE - 1

    ;; The next byte, last first.
    NextSaved:
    lda SavedPage,x
    pha
    dex
    bpl NextSaved
    sty Port

    ; The unit from ProDOS's: its bit 7 is the drive, and a port below 4 has the third unit and the fourth, or those
    ; that ProDOS has put there.
    lda ParameterCount
    rol a
    php
    rol a
    rol a
    plp
    rol a
    and #3
    eor #2
    cpy #4
    bcs SetUnit
    eor #2

    ;; The units count from 1.
    SetUnit:
    tax
    inx
    stx ParameterCount
    lda CallKind,y
    bpl GetCommand
    jmp DeviceCall

    ;; A SmartPort call: its command, and the address of its list.
    GetCommand:
    lda ReturnedX,y
    sta ListPointer
    lda ReturnedY,y
    sta ListPointer + 1
    ldy #1
    lda (ListPointer),y
    sta Command
    iny
    lda (ListPointer),y
    tax
    iny
    lda (ListPointer),y
    sta ListPointer + 1
    stx ListPointer
    lda #ERROR_BAD_COMMAND
    ldx Command
    cpx #COMMAND_COUNT
    bcc GetList

    ;; Ends with the error in A.
    Error:
    jmp EndCall::SetError

    ;; The list: its count of parameters, the unit, and what follows.
    GetList:
    ldy #0
    lda (ListPointer),y
    sta ListCount
    ldy #8

    ;; The next byte of the list, last first.
    NextParameter:
    lda (ListPointer),y
    sta Command,y
    dey
    bne NextParameter
    lda ParameterCount
    bne DeviceCall
    ; Falls into ControllerCall.
.endproc

;; A call to unit 0, SmartPort itself: Status with code 0, Init, and Control with codes 0 and 1.
.proc ControllerCall
    ; The list must have the command's count of parameters.
    ldx Command
    lda CommandCounts,x
    and #<~COMMAND_SENDS
    tay
    lda #ERROR_BAD_PARAMETER_COUNT
    cpy ListCount
    bne RunCall::Error
    cpx #COMMAND_INIT
    bne CheckStatus
    lda #0
    jsr FindDevices

    ;; No error.
    NoError:
    lda #0
    jmp EndCall::Finish

    ;; `Status` has only the code 0: the count of devices, the serial chip's status when the interrupt
    ;; handler last looked at port 1, and six bytes of 0.
    CheckStatus:
    txa
    bne CheckControl
    lda #ERROR_BAD_CONTROL
    ldx Parameters
    bne RunCall::Error
    txa
    ldx Port
    ldy #STATUS_SIZE - 1

    ;; The next byte, last first.
    NextZero:
    sta (Buffer),y
    dey
    bne NextZero
    lda DeviceCount,x
    sta (Buffer),y
    iny
    lda Serial::InterruptStatus + Serial::PORT1
    sta (Buffer),y
    lda #STATUS_SIZE
    dey
    jsr SetCounts
    jmp NoError

    ;; `Control` has the code 0, to turn on the interrupts of the devices, and 1, to turn them off.
    CheckControl:
    cmp #COMMAND_CONTROL
    bne BadUnit
    ldx Parameters
    beq InterruptsOn
    dex
    beq InterruptsOff
    lda #ERROR_BAD_CONTROL

    ;; Ends with the error in A.
    ToError:
    bne RunCall::Error

    ;; SmartPort itself does not have the command.
    BadUnit:
    lda #ERROR_BAD_UNIT
    bne RunCall::Error

    ;; The devices' interrupt is the external one of port 1's serial chip, and goes to the program.
    InterruptsOn:
    lda #Serial::EXTERNAL_BUFFERED | Serial::EXTERNAL_TO_USER
    sta Serial::Port1InterruptMode
    lda #INTERRUPT_COMMAND
    tsb PORT1_CHIP_COMMAND

    ; Only when the register had one of the bits: otherwise this goes on, and turns the interrupts off again.
    bne Done

    ;; The chip's DTR bit turns its interrupts off.
    InterruptsOff:
    lda #Serial::COMMAND_DTR
    trb PORT1_CHIP_COMMAND

    ;; No error.
    Done:
    jmp NoError
.endproc

;; The command register of port 1's serial chip.
PORT1_CHIP_COMMAND = Serial::ChipCommand + Serial::CHIP_BASE

;; The bits of <SmartPort::PORT1_CHIP_COMMAND> that `Control` with code 0 sets: interrupts on with DTR, none from the
;; receiver, and both of the transmitter's bits.
INTERRUPT_COMMAND = %00001111

;; A call to a device on the bus: sends the command and the contents that go with it, and receives the answer.
;; In: ParameterCount = the caller's unit, ListCount = the list's count of parameters
.proc DeviceCall
    lda #ERROR_NO_DRIVE
    ldy Port
    ldx DeviceCount,y
    cpx ParameterCount
    bcc ControllerCall::ToError

    ; The command packet: its contents are the 9 bytes from Command.
    lda #COMMAND_PACKET_SIZE
    sta PacketSize
    lda #0
    sta PacketSize + 1
    sta PacketPointer + 1
    lda #Command
    sta PacketPointer
    ldx Port
    lda CallKind,x
    bpl SwapUnit
    ldx Command
    lda CommandCounts,x
    and #<~COMMAND_SENDS
    sta ListCount

    ; A block's third byte is 0, and ProDOS's status has the code 0.
    lda #0
    sta Parameters + 2
    lda Command
    bne SwapUnit
    sta Parameters

    ;; The unit and the count change places: the count is the packet's second byte.
    SwapUnit:
    lda ListCount
    ldx ParameterCount
    stx Unit
    sta ParameterCount
    lda #TYPE_COMMAND
    sta PacketType
    jsr IdleBus
    jsr SendCommand
    bcs BusError
    lda Buffer
    sta PacketPointer
    lda Buffer + 1
    sta PacketPointer + 1

    ; A command that sends data has it in a second packet.
    ldx Command
    lda CommandCounts,x
    bpl GetAnswer
    cpx #COMMAND_CONTROL
    bne CheckWriteBlock

    ; A control list starts with its size.
    ldy #1
    lda (PacketPointer),y
    tax
    dey
    lda (PacketPointer),y
    pha
    clc
    lda #2
    adc PacketPointer
    sta PacketPointer
    pla
    bcc SetSize
    inc PacketPointer + 1
    jmp SetSize

    ;; `WriteBlock` sends a block.
    CheckWriteBlock:
    cpx #COMMAND_WRITE_BLOCK
    bne OtherSize
    lda #<BLOCK_SIZE
    ldx #>BLOCK_SIZE
    bne SetSize

    ;; `Write` has its size in the list.
    OtherSize:
    ldx Parameters + 1
    lda Parameters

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
    lda #ERROR_BUS
    bne EndCall::SetError

    ;; The answer goes to the buffer, or to page zero for ProDOS's status.
    GetAnswer:
    ldy Port
    lda CallKind,y
    bpl Receive
    lda Command
    bne Receive
    lda #<DeviceStatus
    ldx #>DeviceStatus
    sta PacketPointer
    stx PacketPointer + 1

    ;; Receives it. Its size is what X and Y get.
    Receive:
    jsr ReceiveWithTries
    bcs BusError
    jsr GetPacketSize
    jsr SetCounts
    ; Falls into EndCall.
.endproc

;; Where the device's status goes for ProDOS's: the status byte, and the count of blocks, low byte first.
DeviceStatus = Buffer + 1

;; Ends a call: gives ProDOS a status in its own terms, and one of its own errors for every other, or none for those
;; from <SmartPort::ERROR_SOFT> on; gives the disk port, page zero and the interrupts back to the caller.
;; In: PacketStatus = the error or 0
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first; undefined for most errors,
;;     and for `Init` and `Control` of unit 0
;; Entry:
;;   SetError = with the error in A
;;   Finish = with the error in A that the caller gets
.proc EndCall
    lda Command
    bne GetError
    ldx Port
    lda CallKind,x
    bpl GetError

    ; The status that ProDOS asked for: the count of blocks goes to it in X and Y.
    lda DeviceStatus + 1
    sta ReturnedX,x
    lda DeviceStatus + 2
    sta ReturnedY,x
    lda DeviceStatus
    .if ROM_VERSION = 0

    ; Bit 4 of the status is clear when there is no disk.
    and #%00010000
    bne GetError
    lda #ERROR_OFFLINE
    bne SetError
    .else

    ; Bit 2 of the status is set for a protected disk.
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
    ldy Port
    sta TriesLeft,y
    tax
    beq Finish
    ldx CallKind,y
    bpl Finish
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

    ;; Gives the error in A to the caller. The controller first goes back to what the 5.25-inch drives need: the motor
    ;; line off, the mode 0, and the bus not enabled.
    Finish:
    ldy Port
    sta ReturnedError,y
    lda MotorOff + DISK_SWITCHES
    bit LoadLatch + DISK_SWITCHES
    lda #IWM_MODE_RELEASE
    sta WriteMode + DISK_SWITCHES
    nop
    nop
    nop
    nop

    ;; Waits for the motor line.
    WaitMotor:
    lda ReadMode + DISK_SWITCHES
    and #IWM_MOTOR_ON
    bne WaitMotor
    ldy #0
    ldx #DISK_SWITCHES
    jsr WriteIwmMode
    lda DataLatch + DISK_SWITCHES
    lda Phase1Off + DISK_SWITCHES
    lda Phase3Off + DISK_SWITCHES
    ldy Port
    ldx #0

    ;; The next byte of the caller's page zero.
    NextSaved:
    pla
    sta SavedPage,x
    inx
    cpx #SAVED_PAGE_SIZE
    bcc NextSaved
    plp
    lda ReturnedX,y
    tax
    lda ReturnedError,y
    pha
    lda ReturnedY,y
    tay
    clc
    pla
    beq CheckCaller
    sec

    ;; The carry is set for an error. The call came from either bank.
    CheckCaller:
    php
    bit Port5CallKind
    bvs Internal
    plp
    jmp ReturnToOtherBank

    ;; It came from this bank.
    Internal:
    plp
    rts
.endproc

;; Each command's count of parameters, from `Status`, with <SmartPort::COMMAND_SENDS> when it sends data.
CommandCounts:
    .byte 3, 3, 3 | COMMAND_SENDS, 1, 3 | COMMAND_SENDS, 1, 1, 1, 3, 3 | COMMAND_SENDS

;; How many commands there are.
COMMAND_COUNT = * - CommandCounts

;; The bit of <SmartPort::CommandCounts> for a command that sends data to the device.
COMMAND_SENDS = %10000000

;; Resets the bus, and gives the devices on it their units.
;; In: A = Init's parameter: 0, or $80 after a failure of the bus
;; Out: DeviceCount = the count of devices, Unit = the last one's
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
    lda Parameters
    pha
    stx Parameters
    lda #COMMAND_INIT
    sta Command
    lda #0
    sta Unit
    lda #2
    sta ParameterCount
    lda #<Command
    sta PacketPointer
    lda #>Command
    sta PacketPointer + 1
    lda #TYPE_COMMAND
    sta PacketType
    jsr IdleBus

    ;; Sends Init to the next unit, from 1. The device that gets it first and has no unit takes this one, and its status
    ;; says whether it is the last.
    NextDevice:
    inc Unit
    lda #COMMAND_PACKET_SIZE
    sta PacketSize
    lda #0
    sta PacketSize + 1
    jsr SendPacket
    bcc GetStatus
    dec Unit
    jmp Counted

    ;; The answer: its status is 0 for a device that has others after it.
    GetStatus:
    jsr ReceivePacket
    lda PacketStatus
    beq NextDevice

    ;; Puts the call's command, and the two parameters that Init took the places of, back in page zero.
    Counted:
    lda Unit
    ldy Port
    sta DeviceCount,y
    pla
    sta Parameters
    pla
    sta ParameterCount
    pla
    sta Command
    rts
.endproc
.if ROM_VERSION = 0

;; Goes on for <SmartPort::CallFromHere>: port 5, and a return within this bank.
.proc PerformFromHere
    ldx #5
    lda #CALL_INTERNAL
    sta CallKind,x
    jmp RunCall
.endproc
.endif

;; Stores a count for <SmartPort::EndCall> to give the caller in X and Y.
;; In: A = X's, Y = Y's
;; Out: X = the port
.proc SetCounts
    ldx Port
    sta ReturnedX,x
    tya
    sta ReturnedY,x
    rts
.endproc

.endscope
