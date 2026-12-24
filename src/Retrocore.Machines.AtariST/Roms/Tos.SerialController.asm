; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE SERIAL CONTROLLER
;;
;; The serial ports of the Mega STE besides the MFP's: the ports A and B of its Z85C30. `Bconmap` chooses the port that
;; the BIOS's device 1 stands for. In these routines A0 has the address of a port's <SerialPort>, and A2 that of its
;; control register, <SerialControlA> or <SerialControlB>; its data go through the register <SCC_DATA>. Tos.asm
;; describes the system as a whole.

;; The records of the serial devices, as <BiosDevice> describes them: the MFP's port, and the serial controller's ports
;; B and A, whose connectors are the second modem port and the second serial port.
StandardDevices:
    Long SerialStatus
    Long SerialInput
    Long SerialOutputStatus
    Long SerialOutput
    Long SetMfpPort
    Long Serial

    Long InputStatusB
    Long InputB
    Long OutputStatusB
    Long OutputB
    Long SetControllerPortB
    Long ControllerPortB

    Long InputStatusA
    Long InputA
    Long OutputStatusA
    Long OutputA
    Long SetControllerPortA
    Long ControllerPortA

;; The XBIOS call `Bconmap`: chooses the serial device that the BIOS's device 1, `Rsconf` and in TOS 2.06 `Iorec` stand
;; for. -1 only asks for it, and -2 for the table of the devices.
;; Out: d0 = the device before, 0 when there is no such device, or for -2 the address of <SerialDeviceTable>
.proc MapDevice
    .enum Frame
        DEVICE = 4
    .endenum
    moveq #0,d0
    move.w [Frame::DEVICE,a7],d1
    move.w [CurrentSerialDevice].w,d0
    cmp.w #-1 & $FFFF,d1
    beq Done
    move.l #SerialDeviceTable,d0
    cmp.w #-2 & $FFFF,d1
    beq Done
    moveq #0,d0
    subq.w #FIRST_SERIAL_DEVICE,d1
    bmi Done
    cmp.w [SerialDeviceCount].w,d1
    bcc Done

    ; The device before gets back in its record what programs may have changed since.
    move.w [CurrentSerialDevice].w,d1
    subq.w #FIRST_SERIAL_DEVICE,d1
    asl.w #3,d1
    move.w d1,d2
    add.w d1,d1
    add.w d1,d2
    movea.l [SerialDeviceTable].w,a0
    adda.w d2,a0
    lea [xconstat + 4].w,a1
    move.l [a1],[a0]+
    move.l [DeviceVectors::INPUT,a1],[a0]+
    move.l [DeviceVectors::OUTPUT_STATUS,a1],[a0]+
    move.l [DeviceVectors::OUTPUT,a1],[a0]+
    move.l [SetPortRoutine],[a0]+
    move.l [PortQueue].w,[a0]+

    ; The new one's record goes to the system's variables.
    move.w [Frame::DEVICE,a7],d1
    subq.w #FIRST_SERIAL_DEVICE,d1
    asl.w #3,d1
    move.w d1,d2
    add.w d1,d1
    add.w d1,d2
    movea.l [SerialDeviceTable].w,a0
    adda.w d2,a0
    move.l [a0]+,[a1]
    move.l [a0]+,[DeviceVectors::INPUT,a1]
    move.l [a0]+,[DeviceVectors::OUTPUT_STATUS,a1]
    move.l [a0]+,[DeviceVectors::OUTPUT,a1]
    move.l [a0]+,[SetPortRoutine].w
    move.l [a0]+,[PortQueue].w
    move.w [CurrentSerialDevice].w,d0
    move.w [Frame::DEVICE,a7],[CurrentSerialDevice].w
    Done:
    rts
.endproc

;; Makes the table of the serial devices, for `Bconmap`. Only a machine with a system control unit has the serial
;; controller; elsewhere the look at it gives a bus error, and the table has one device.
.proc SetUpDevices
    lea [SerialDevices].w,a0
    move.l a0,[SerialDeviceTable].w
    move.w #3,[SerialDeviceCount].w
    moveq #1,d0
    movea.l a7,a1
    movea.l [BusErrorVector].w,a2
    move.l #HasCount,[BusErrorVector].w
    tst.b [ControlUnitNote].w
    move.w #3,d0
    HasCount:
    movea.l a1,a7
    move.l a2,[BusErrorVector].w
    move.w d0,[SerialDeviceCount].w
    lea [StandardDevices,pc],a1
    move.w #3 * BiosDevice::SIZE / 4 - 1,d0
    NextLong:
    move.l [a1]+,[a0]+
    dbf d0,NextLong

    ; The device is the MFP's port.
    move.w #FIRST_SERIAL_DEVICE,[CurrentSerialDevice].w
    lea [StandardDevices],a1
    lea [xconstat + 4].w,a0
    move.l [a1]+,[a0]
    move.l [a1]+,[DeviceVectors::INPUT,a0]
    move.l [a1]+,[DeviceVectors::OUTPUT_STATUS,a0]
    move.l [a1]+,[DeviceVectors::OUTPUT,a0]
    move.l [a1]+,[SetPortRoutine].w
    move.l [a1]+,[PortQueue].w
    rts
.endproc

;; Writes to the serial controller's registers.
;; In: a0 = the address of the port's control register, a1 = pairs of a register's number and its value, which end with
;;   a negative byte
;; Out: a1 = the address after them
.proc SetControllerRegisters
    move.b [a1]+,d0
    bmi Done
    move.b d0,[a0]
    move.b [a1]+,[a0]
    bra SetControllerRegisters
    Done:
    rts
.endproc

;; What each port of the serial controller gets at the start: a clock at 16 times the speed and one stop bit, no parity,
;; eight bits, 9600 bits a second, and the interrupts of the receiver, the sender and the line CTS.
ControllerSettings:
    .byte $04, $44
    .if TOS_VERSION >= $206
    .byte $01, $04
    .endif
    .byte $02, $60, $03, $C0, $05, $E2, $06, $00, $07, $00, $09, $01
    .byte $0A, $00, $0B, $50, $0C, $18, $0D, $00, $0E, $02, $0E, $03, $03, $C1, $05, $EA
    .if TOS_VERSION >= $206
    .byte $0F, $20, $00, $10, $00, $10, $01, $17, $09, $09, $FF, $00
    .else
    .byte $0F, $20, $00, $10, $00, $10, $01, $13, $09, $09, $FF, $00
    .endif

;; Sets the sound chip's highest line of port A, which gives the serial controller's port A to the connector of the
;; second serial port and not to the network's.
;; Uses: d0, d1
.proc RaisePortLine
    move sr,d1
    ori #INTERRUPT_BITS,sr
    move.b #PORT_A,[SoundSelect].w
    move.b [SoundSelect].w,d0
    bset #SERIAL_2_LINE_BIT,d0
    move.b #PORT_A,[SoundSelect].w
    move.b d0,[SoundWrite].w
    move d1,sr
    rts
.endproc

;; Sets up the serial controller with its two ports, if there is one.
.proc SetUpController
    movea.l [BusErrorVector].w,a0
    movea.l a7,a1
    move.l #NoController,[BusErrorVector].w
    tst.b [SerialDataA].w
    move.l a0,[BusErrorVector].w

    ; The vectors, two longs for each kind of interrupt.
    lea [ControllerVector].w,a0
    lea [ControllerVectors,pc],a1
    moveq #2 * 8 - 1,d0
    NextVector:
    move.l [a1]+,[a0]+
    dbf d0,NextVector
    bsr RaisePortLine

    ; The ports' records.
    lea [ControllerPortA].w,a0
    lea [ControllerPort,pc],a1
    .if TOS_VERSION >= $206
    moveq #SerialPort::SIZE + 2 - 1,d0
    .else
    moveq #SerialPort::SIZE - 1,d0
    .endif
    bsr.w CopyBytes
    lea [ControllerPortB].w,a0
    lea [ControllerPort,pc],a1
    .if TOS_VERSION >= $206
    moveq #SerialPort::SIZE + 2 - 1,d0
    .else
    moveq #SerialPort::SIZE - 1,d0
    .endif
    bsr.w CopyBytes
    move.l #ControllerInputB,[ControllerPortB].w
    move.l #ControllerOutputB,[ControllerPortB + SerialPort::OUTPUT].w

    ; Resets the controller, and waits.
    lea [SerialControlA].w,a2
    move.b #SCC_INTERRUPTS,[a2]
    move.b #SCC_RESET,[a2]
    move.w #SHORT_WAIT,d0
    jsr [WaitForTimerA]

    ; Port A, and then port B.
    lea [SerialControlA].w,a0
    lea [ControllerSettings,pc],a1
    bsr.w SetControllerRegisters
    lea [SerialControlB].w,a0
    lea [ControllerSettings,pc],a1
    bsr.w SetControllerRegisters

    ; The bus lets the controller's interrupts through.
    bset #CONTROLLER_INTERRUPT_BIT,[BusLevels].w
    rts
    NoController:
    move.l a0,[BusErrorVector].w
    movea.l a1,a7
    rts
.endproc

;; The interrupt of port B that has sent a byte.
.proc TakeSentB
    movem.l d0-d1/a0-a2,-[a7]
    lea [SerialControlB].w,a2
    lea [ControllerPortB].w,a0
    bra.w TakeControllerSent
.endproc

;; The interrupt of port B whose line CTS has changed.
.proc TakeLinesB
    movem.l d0-d1/a0-a2,-[a7]
    lea [SerialControlB].w,a2
    lea [ControllerPortB].w,a0
    bra.w TakeControllerLines
.endproc

;; The interrupt of port B that has received a byte.
.proc TakeByteB
    movem.l d0-d1/a0-a2,-[a7]
    lea [SerialControlB].w,a2
    lea [ControllerPortB].w,a0
    bra TakeControllerByte
.endproc

.if TOS_VERSION >= $206
;; The interrupt of port B that has received a byte wrongly. No vector points here.
.proc TakeErrorB
    movem.l d0-d1/a0-a2,-[a7]
    lea [SerialControlB].w,a2
    lea [ControllerPortB],a0
    bra.w TakeControllerError
.endproc
.endif

;; The interrupt of port A that has sent a byte.
.proc TakeSentA
    movem.l d0-d1/a0-a2,-[a7]
    lea [SerialControlA].w,a2
    lea [ControllerPortA].w,a0
    bra.w TakeControllerSent
.endproc

;; The interrupt of port A whose line CTS has changed.
.proc TakeLinesA
    movem.l d0-d1/a0-a2,-[a7]
    lea [SerialControlA].w,a2
    lea [ControllerPortA].w,a0
    bra.w TakeControllerLines
.endproc

;; The interrupt of port A that has received a byte.
.proc TakeByteA
    movem.l d0-d1/a0-a2,-[a7]
    lea [SerialControlA].w,a2
    lea [ControllerPortA].w,a0
    .if TOS_VERSION >= $206
    bra TakeControllerByte
    .else
    ; Falls into TakeControllerByte.
    .endif
.endproc

.if TOS_VERSION >= $206
;; The interrupt of port A that has received a byte wrongly. No vector points here.
.proc TakeErrorA
    movem.l d0-d1/a0-a2,-[a7]
    lea [SerialControlA].w,a2
    lea [ControllerPortA],a0
    bra.w TakeControllerError
.endproc
.endif

;; The end of <TakeByteA> and <TakeByteB>: puts the byte in the queue, or drops it when that is full, and holds the
;; other side when the queue fills.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register, a7 = the registers that the interrupt has
;;   kept
.proc TakeControllerByte
    move.b #SCC_DATA,[a2]
    move.b [a2],d0
    .if TOS_VERSION >= $206
    and.b [SerialPort::DATA_MASK,a0],d0
    .endif

    ; With <XON> and <XOFF>, these two say whether the other side can take bytes.
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq PutInQueue
    cmp.b #XOFF,d0
    bne TestXon
    st [SerialPort::HELD,a0]
    bra EndControllerInterrupt
    TestXon:
    cmp.b #XON,d0
    bne PutInQueue
    tst.b [SerialPort::HELD,a0]
    sf [SerialPort::HELD,a0]
    bne GoOnSending
    PutInQueue:
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d1
    bsr.w NextPlace
    cmp.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d1
    beq EndControllerInterrupt
    bsr.w PutByte
    tst.b [SerialPort::FLOW_CONTROL,a0]
    beq EndControllerInterrupt
    tst.b [SerialPort::HELD_SENDER,a0]
    bne EndControllerInterrupt
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d0
    sub.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d0
    bpl HasLength
    add.w [SerialPort::INPUT + SerialBuffer::SIZE_BYTES,a0],d0
    HasLength:
    cmp.w [SerialPort::INPUT + SerialBuffer::HIGH_MARK,a0],d0
    blt EndControllerInterrupt

    ; The queue is filling: the other side is to wait.
    st [SerialPort::HELD_SENDER,a0]
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    bne SendXoff
    move.b [SerialPort::SENDER_CONTROL,a0],d0
    bclr #SCC_RTS_BIT,d0
    move.b d0,[SerialPort::SENDER_CONTROL,a0]
    move.b #SCC_SENDER,[a2]
    move.b d0,[a2]
    bra EndControllerInterrupt
    SendXoff:
    move.b #XOFF,[SerialPort::URGENT,a0]
    GoOnSending:
    move.b #SCC_STATUS,[a2]
    move.b [a2],d0
    btst #SCC_CAN_SEND_BIT,d0
    beq EndControllerInterrupt
    bsr SendNextToController
.endproc

;; Ends the serial controller's interrupt.
.proc EndControllerInterrupt
    move.b #SCC_STATUS,[a2]
    move.b #SCC_END_INTERRUPT,[a2]
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

.if TOS_VERSION >= $206
;; The end of <TakeErrorA> and <TakeErrorB>: drops the byte and its error.
.proc TakeControllerError
    move.b #SCC_ERRORS,[a2]
    move.b [a2],d0
    move.b #SCC_DATA,[a2]
    move.b [a2],d0
    move.b #SCC_STATUS,[a2]
    move.b #SCC_RESET_ERROR,[a2]
    bra EndControllerInterrupt
.endproc
.endif

;; Gives a port of the serial controller the next byte, if there is one, the port can take it, and the other side
;; doesn't ask to wait.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register
;; Uses: d0, d1, a1
.proc SendNextToController
    move.l a0,-[a7]

    ; A byte for the flow control goes out in any case.
    tst.b [SerialPort::URGENT,a0]
    bne TestController
    move.b [SerialPort::FLOW_CONTROL,a0],d0
    and.b [SerialPort::HELD,a0],d0
    bne Done
    TestController:
    move.b #SCC_STATUS,[a2]
    move.b [a2],d0
    btst #SCC_CAN_SEND_BIT,d0
    beq Done
    move.b [SerialPort::URGENT,a0],d0
    beq FromQueue
    clr.b [SerialPort::URGENT,a0]
    bra Send
    FromQueue:
    adda.w #SerialPort::OUTPUT,a0
    move.w [SerialBuffer::HEAD,a0],d0
    cmp.w [SerialBuffer::TAIL,a0],d0
    beq Done
    bsr.w TakeByte
    Send:
    move.b #SCC_DATA,[a2]
    move.b d0,[a2]
    Done:
    movea.l [a7]+,a0
    rts
.endproc

;; The end of <TakeSentA> and <TakeSentB>: gives the port the next byte.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register, a7 = the registers that the interrupt has
;;   kept
.proc TakeControllerSent
    move.b #SCC_STATUS,[a2]
    move.b #SCC_RESET_SENDER,[a2]
    move.b #SCC_STATUS,[a2]
    move.b #SCC_END_INTERRUPT,[a2]
    bsr SendNextToController
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

;; The end of <TakeLinesA> and <TakeLinesB>: the line CTS says whether the other side can take bytes.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register, a7 = the registers that the interrupt has
;;   kept
.proc TakeControllerLines
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq EndInterrupt
    move.b #SCC_STATUS,[a2]
    move.b [a2],d0
    btst #SCC_CTS_BIT,d0
    seq [SerialPort::HELD,a0]
    beq EndInterrupt
    bsr SendNextToController
    EndInterrupt:
    move.b #SCC_STATUS,[a2]
    move.b #SCC_RESET_LINES,[a2]
    move.b #SCC_STATUS,[a2]
    move.b #SCC_END_INTERRUPT,[a2]
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

;; `Bconstat` for port B.
;; Out: d0 = -1 when a byte has come in, or 0
.proc InputStatusB
    lea [ControllerPortB].w,a0
    lea [SerialControlB].w,a2
    bra ControllerInputStatus
.endproc

;; `Bconin` for port B: waits for a byte.
;; Out: d0 = the byte
.proc InputB
    lea [ControllerPortB].w,a0
    lea [SerialControlB].w,a2
    bra ControllerInput
.endproc

;; `Bcostat` for port B.
;; Out: d0 = as <ControllerOutputStatus> has it
.proc OutputStatusB
    lea [ControllerPortB].w,a0
    lea [SerialControlB].w,a2
    bra ControllerOutputStatus
.endproc

;; `Bconout` for port B.
.proc OutputB
    lea [ControllerPortB].w,a0
    lea [SerialControlB].w,a2
    bra.w ControllerOutput
.endproc

;; `Bconstat` for port A.
;; Out: d0 = -1 when a byte has come in, or 0
.proc InputStatusA
    lea [ControllerPortA].w,a0
    lea [SerialControlA].w,a2
    bra ControllerInputStatus
.endproc

;; `Bconin` for port A: waits for a byte.
;; Out: d0 = the byte
.proc InputA
    lea [ControllerPortA].w,a0
    lea [SerialControlA].w,a2
    bra ControllerInput
.endproc

;; `Bcostat` for port A.
;; Out: d0 = as <ControllerOutputStatus> has it
.proc OutputStatusA
    lea [ControllerPortA].w,a0
    lea [SerialControlA].w,a2
    bra ControllerOutputStatus
.endproc

;; `Bconout` for port A.
.proc OutputA
    lea [ControllerPortA].w,a0
    lea [SerialControlA].w,a2
    bra ControllerOutput
.endproc

;; `Bconstat` for a port of the serial controller.
;; In: a0 = the port's <SerialPort>
;; Out: d0 = -1 when a byte has come in, or 0
.proc ControllerInputStatus
    moveq #0,d0
    lea [SerialPort::INPUT + SerialBuffer::HEAD,a0],a1
    lea [SerialPort::INPUT + SerialBuffer::TAIL,a0],a0
    cmpm.w [a0]+,[a1]+
    beq Done
    moveq #-1,d0
    Done:
    rts
.endproc

;; `Bcostat` for a port of the serial controller. A fault: it looks at the queue of the bytes that have come in, and not
;; at that of the bytes to send.
;; In: a0 = the port's <SerialPort>
;; Out: d0 = -1 when that queue has room, or 0
.proc ControllerOutputStatus
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d1
    bsr.w NextPlace
    cmp.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d1
    beq IsFull
    moveq #-1,d0
    rts
    IsFull:
    moveq #0,d0
    rts
.endproc

;; `Bconin` for a port of the serial controller: waits for a byte, and has the other side go on when the queue has
;; become short enough.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register
;; Out: d0 = the byte
.proc ControllerInput
    bsr.w TakeByte
    move.w d0,-[a7]
    tst.b [SerialPort::FLOW_CONTROL,a0]
    beq Done
    tst.b [SerialPort::HELD_SENDER,a0]
    beq Done
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d0
    sub.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d0
    bpl HasLength
    add.w [SerialPort::INPUT + SerialBuffer::SIZE_BYTES,a0],d0
    HasLength:
    cmp.w [SerialPort::INPUT + SerialBuffer::LOW_MARK,a0],d0
    bgt Done
    bsr ReleaseSender
    Done:
    move.w [a7]+,d0
    rts
.endproc

;; Tells the other side of a port of the serial controller that it can send again.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register
;; Uses: d0, d1, a1
.proc ReleaseSender
    clr.b [SerialPort::HELD_SENDER,a0]
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq RaiseRequest
    move.b #XON,[SerialPort::URGENT,a0]
    bra StartControllerSender
    RaiseRequest:
    move.b [SerialPort::SENDER_CONTROL,a0],d0
    bset #SCC_RTS_BIT,d0
    move.b d0,[SerialPort::SENDER_CONTROL,a0]
    move.b #SCC_SENDER,[a2]
    move.b d0,[a2]
    rts
.endproc

;; `Bconout` for a port of the serial controller: puts a byte in the queue, waiting for room, and starts the sender if
;; it is idle.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register
.proc ControllerOutput
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d0
    adda.w #SerialPort::OUTPUT,a0
    bsr.w PutByte
    suba.w #SerialPort::OUTPUT,a0
.endproc

;; Has <SendNextToController> give a port the next byte, if the sender is idle.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register
.proc StartControllerSender
    move.b #SCC_STATUS,[a2]
    move.b [a2],d0
    btst #SCC_CAN_SEND_BIT,d0
    beq Done
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    bsr.w SendNextToController
    move [a7]+,sr
    Done:
    rts
.endproc

;; `Rsconf` for port A, as <SetControllerPort> has it.
.proc SetControllerPortA
    lea [ControllerPortA].w,a0
    lea [SerialControlA].w,a2
    bra SetControllerPort
.endproc

;; `Rsconf` for port B, as <SetControllerPort> has it.
.proc SetControllerPortB
    lea [ControllerPortB].w,a0
    lea [SerialControlB].w,a2
.endproc

;; `Rsconf` for a port of the serial controller, whose registers get what the arguments mean for the MFP's: sets the
;; port's speed, its flow control and its format, but for negative arguments. A speed of -2 only asks for the speed. For
;; the flow control, both kinds at once make <XON> and <XOFF> alone.
;; In: a0 = the port's <SerialPort>, a2 = the address of its control register
;; Out: d0 = the arguments for the control and the sender before, as the MFP's registers would have them, or the speed
.proc SetControllerPort
    .enum Frame
        SPEED = 4
        FLOW_CONTROL = 6
        CONTROL = 8
        RECEIVER = $A
        SENDER = $C
    .endenum
    moveq #0,d0
    cmpi.w #ASK_SPEED & $FFFF,[Frame::SPEED,a7]
    bne SetIt
    .if TOS_VERSION >= $206
    move.b [SerialPort::SPEED,a0],d0
    .else
    move.w [SerialPort::SPEED,a0],d0
    .endif
    rts
    SetIt:
    ori #INTERRUPT_BITS,sr

    ; Before anything changes: the control, and whether a break is being sent.
    moveq #0,d7
    move.b [SerialPort::CONTROL,a0],d7
    asl.w #8,d7

    ; A fault: the break is in bit 3 after the shift. Bit 2 says that the sender is on, which it always is.
    swap d7
    move.b [SerialPort::SENDER_CONTROL,a0],d7
    lsr.b #1,d7
    and.b #4,d7
    asl.w #8,d7

    ; The flow control. What was held by the old one goes on. A fault: when the other side had asked to wait,
    ; <SendNextToController> changes D0, and the port gets that for its flow control in place of the new one.
    move.w [Frame::FLOW_CONTROL,a7],d0
    cmp.w #FLOW_XON | FLOW_RTS,d0
    bhi FlowDone
    bne HasFlow
    moveq #FLOW_XON,d0
    HasFlow:
    cmp.b [SerialPort::FLOW_CONTROL,a0],d0
    beq FlowDone
    tst.b [SerialPort::HELD,a0]
    beq TestHeldSender
    clr.b [SerialPort::HELD,a0]
    bsr.w SendNextToController
    TestHeldSender:
    tst.b [SerialPort::HELD_SENDER,a0]
    beq SetFlow
    move.w d0,-[a7]
    bsr.w ReleaseSender
    move.w [a7]+,d0
    SetFlow:
    move.b d0,[SerialPort::FLOW_CONTROL,a0]

    ; The speed.
    FlowDone:
    move.w [Frame::SPEED,a7],d0
    cmp.w #LAST_SPEED,d0
    bhi SpeedDone
    .if TOS_VERSION >= $206
    move.b d0,[SerialPort::SPEED,a0]
    .else
    move.w d0,[SerialPort::SPEED,a0]
    .endif
    asl.w #1,d0
    lea [ControllerSpeeds],a1
    move.w [0,a1,d0.w],d0
    move.b #SCC_SPEED_LOW,[a2]
    move.b d0,[a2]
    lsr.w #8,d0
    move.b #SCC_SPEED_HIGH,[a2]
    move.b d0,[a2]

    ; The bits of a byte: the MFP's code counts from 8 down, and the controller's has its two bits the other way round,
    ; so that only 8 and 5 bits need a change.
    SpeedDone:
    move.w [Frame::CONTROL,a7],d0
    bmi FormatDone
    move.b d0,[SerialPort::CONTROL,a0]
    .if TOS_VERSION >= $206

    ; The mask for them.
    move.b d0,d1
    and.b #MFP_BITS,d1
    lsr.b #5,d1
    moveq #-1,d2
    lsr.b d1,d2
    move.b d2,[SerialPort::DATA_MASK,a0]
    .endif
    move.b d0,d1
    and.b #MFP_BITS,d1
    beq Turn
    cmp.b #MFP_BITS,d1
    bne HasBits
    Turn:
    eori.b #MFP_BITS,d1
    HasBits:
    move.b [SerialPort::SENDER_CONTROL,a0],d2
    and.b #~SCC_SENDER_BITS & $FF,d2
    or.b d1,d2
    move.b d2,[SerialPort::SENDER_CONTROL,a0]
    move.b #SCC_SENDER,[a2]
    move.b d2,[a2]
    asl.b #1,d1
    or.b #SCC_RECEIVER_ON,d1
    move.b #SCC_RECEIVER,[a2]
    move.b d1,[a2]

    ; The stop bits and the parity: the MFP's bit for parity goes to bit 0 and the one for even parity to bit 1.
    move.b d0,d1
    and.b #MFP_STOP_BITS | MFP_PARITY_BITS,d1
    lsr.b #1,d1
    bclr #1,d1
    sne d2
    bclr #0,d1
    bne IsEven
    bclr #1,d2
    bra SetFormat
    IsEven:
    bset #1,d2
    SetFormat:
    and.b #3,d2
    or.b d2,d1
    or.b #SCC_CLOCK_16,d1
    move.b #SCC_FORMAT,[a2]
    move.b d1,[a2]

    ; A break is sent as long as the MFP's bit for it is set.
    FormatDone:
    .if TOS_VERSION >= $206
    move.w [Frame::SENDER,a7],d0
    .else
    ; A fault: this is the receiver's byte, whose bit 3 says that a break comes in, and not that one is to be sent.
    move.w [Frame::RECEIVER,a7],d0
    .endif
    bmi Done
    btst #MFP_BREAK_BIT,d0
    beq EndBreak
    bset #SCC_BREAK_BIT,[SerialPort::SENDER_CONTROL,a0]
    bne Done
    move.b #SCC_SENDER,[a2]
    move.b [SerialPort::SENDER_CONTROL,a0],[a2]
    bra Done
    EndBreak:
    bclr #SCC_BREAK_BIT,[SerialPort::SENDER_CONTROL,a0]
    beq Done
    move.b #SCC_SENDER,[a2]
    move.b [SerialPort::SENDER_CONTROL,a0],[a2]
    Done:
    move.l d7,d0
    rts
.endproc

;; The serial controller's counts for the speeds of `Rsconf`, from 19200 to 50 bits a second.
ControllerSpeeds:
    .dbyt $000B, $0018, $0032, $0044, $0067, $007C, $008A, $00D0
    .dbyt $01A1, $0345, $04E8, $068C, $074D, $08EE, $0D1A, $13A8

;; The serial controller's interrupts, two longs for each: the sender, the lines, the receiver and the receiver's errors
;; of port B, and then those of port A.
ControllerVectors:
    Long TakeSentB
    Long 0
    Long TakeLinesB
    Long 0
    Long TakeByteB
    Long 0
    Long TakeByteB
    Long 0
    Long TakeSentA
    Long 0
    Long TakeLinesA
    Long 0
    Long TakeByteA
    Long 0
    Long TakeByteA
    Long 0

;; What <ControllerPortA> has at the start, and <ControllerPortB> but for the addresses.
ControllerPort:
    Long ControllerInputA
    .dbyt 256, 0, 0, 128, 192
    Long ControllerOutputA
    .dbyt 256, 0, 0, 128, 192
    .byte $08, SCC_SENDER_START, 0, 0, FLOW_XON, 0
    .if TOS_VERSION >= $206
    .byte 1, $FF
    .else
    .dbyt 1
    .endif
