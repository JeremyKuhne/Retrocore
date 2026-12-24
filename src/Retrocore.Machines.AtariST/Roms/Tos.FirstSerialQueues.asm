; retrocore: style=strict
;; TOS 1.00: THE SERIAL PORT'S QUEUES
;;
;; What TOS 1.00 has behind the serial port's BIOS functions: its two queues, its interrupts and its flow control. Later
;; versions have this in Tos.Ports.asm, without some of the faults.

;; The addresses that the routines of the serial port need.
;; Out: a0 = <Serial>'s address; a1 = <Mfp>'s address
.proc FindSerialPort
    lea [Serial],a0
    lea [Mfp],a1
    rts
.endproc

;; How many bytes the serial port's input queue has.
;; In: a0 = <Serial>'s address
;; Out: d2 = the bytes, but by a fault the queue's size when it is empty
;; Uses: d3
.proc CountInput
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d2
    move.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d3
    cmp.w d3,d2
    bhi TakeHead
    add.w [SerialPort::INPUT + SerialBuffer::SIZE_BYTES,a0],d2
    TakeHead:
    sub.w d3,d2
    rts
.endproc

;; Has the line RTS say that the computer can take bytes, when the flow control is by RTS and CTS.
;; In: a0 = <Serial>'s address
;; Uses: d2
.proc AskForSerialBytes
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq Return
    bsr.w RaiseRequest
    Return:
    rts
.endproc

;; Gives the serial sender a byte if it is idle and no other byte waits, and puts it in the output queue otherwise.
;; While the other side asks to wait by <XOFF>, all bytes go to the queue.
;; In: d1 = the byte
;; Out: carry = set when the queue had no room for it; a0 = <Serial>'s address
;; Uses: d2, a1
.proc PutSerialByte
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    bsr FindSerialPort
    btst #0,[SerialPort::FLOW_CONTROL,a0]
    beq TrySender
    tst.b [SerialPort::HELD,a0]
    bne PutInQueue
    TrySender:
    btst #MFP_READY_BIT,[MfpRegister::SENDER,a1]
    beq PutInQueue
    move.w [SerialPort::OUTPUT + SerialBuffer::HEAD,a0],d2
    cmp.w [SerialPort::OUTPUT + SerialBuffer::TAIL,a0],d2
    bne PutInQueue
    move.b d1,[MfpRegister::SERIAL_DATA,a1]
    bra Done
    PutInQueue:
    move.w [SerialPort::OUTPUT + SerialBuffer::TAIL,a0],d2
    bsr.w NextOutputPlace
    cmp.w [SerialPort::OUTPUT + SerialBuffer::HEAD,a0],d2
    beq HasNoRoom
    movea.l [SerialPort::OUTPUT,a0],a1
    move.b d1,[0,a1,d2.w]
    move.w d2,[SerialPort::OUTPUT + SerialBuffer::TAIL,a0]
    Done:
    bsr AskForSerialBytes
    move [a7]+,sr
    andi #~CARRY_FLAG & $FF,ccr
    rts
    HasNoRoom:
    bsr AskForSerialBytes
    move [a7]+,sr
    ori #CARRY_FLAG,ccr
    rts
.endproc

;; Takes the next byte of the serial port's input queue. When the other side was asked to wait by <XOFF> and the queue
;; has just become short enough, <XON> tells it to go on.
;; Out: d0 = the byte, but what it was before when there is none; a0 = <Serial>'s address. The carry flag is set for an
;;   empty queue, but with <XON> and <XOFF> it is lost at the end.
;; Uses: d1, d2, d3, a1
.proc TakeSerialInput
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    bsr.w FindSerialPort

    ; The first byte of the queue.
    move.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d1
    cmp.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d1
    beq IsEmpty
    bsr.w NextPlace
    movea.l [SerialPort::INPUT,a0],a1
    moveq #0,d0
    move.b [0,a1,d1.w],d0
    move.w d1,[SerialPort::INPUT + SerialBuffer::HEAD,a0]
    move [a7]+,sr
    andi #~CARRY_FLAG & $FF,ccr
    bra TestFlow
    IsEmpty:
    move [a7]+,sr
    ori #CARRY_FLAG,ccr
    TestFlow:
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq Return
    tst.b [SerialPort::HELD_SENDER,a0]
    beq Return
    bsr.w CountInput
    cmp.w [SerialPort::INPUT + SerialBuffer::LOW_MARK,a0],d2
    bne Return
    move.b #XON,d1
    bsr.w PutSerialByte
    clr.b [SerialPort::HELD_SENDER,a0]
    Return:
    rts
.endproc

;; The interrupt of a byte that the serial port has received: puts it in the queue. The other side is asked to wait when
;; the queue has just become too long, by <XOFF>; with RTS and CTS it must wait while this runs. A byte for which there
;; is no room is lost. With RTS and CTS, RTS then stays off, as it does when the queue has just become too long, and by
;; a fault taking bytes from the queue doesn't turn it on again, only <PutSerialByte> or another received byte.
.proc TakeSerialByte
    movem.l d0-d3/a0-a2,-[a7]
    bsr.w FindSerialPort
    move.b [MfpRegister::RECEIVER,a1],[SerialPort::RECEIVER_STATUS,a0]
    btst #MFP_READY_BIT,[SerialPort::RECEIVER_STATUS,a0]
    beq.w Done
    btst #1,[SerialPort::FLOW_CONTROL,a0]
    beq GetByte
    bsr.w LowerRequest
    GetByte:
    move.b [MfpRegister::SERIAL_DATA,a1],d0
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    bne IsData
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq IsData

    ; <XOFF> and <XON> from the other side aren't data.
    cmpi.b #XON,d0
    bne NotXon
    move.b #0,[SerialPort::HELD,a0]
    move.w [SerialPort::OUTPUT + SerialBuffer::HEAD,a0],d2
    cmp.w [SerialPort::OUTPUT + SerialBuffer::TAIL,a0],d2
    beq Done
    bsr.w NextOutputPlace
    movea.l [SerialPort::OUTPUT,a0],a2
    move.b [0,a2,d2.w],[MfpRegister::SERIAL_DATA,a1]
    move.w d2,[SerialPort::OUTPUT + SerialBuffer::HEAD,a0]
    bra Done
    NotXon:
    cmpi.b #XOFF,d0
    bne IsData
    move.b #$FF,[SerialPort::HELD,a0]
    bra Done
    IsData:
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d1
    bsr.w NextPlace
    cmp.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d1
    beq Done
    movea.l [SerialPort::INPUT,a0],a2
    move.b d0,[0,a2,d1.w]
    move.w d1,[SerialPort::INPUT + SerialBuffer::TAIL,a0]
    bsr.w CountInput
    cmp.w [SerialPort::INPUT + SerialBuffer::HIGH_MARK,a0],d2
    bne AskMore
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    bne Done
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq AskMore
    tst.b [SerialPort::HELD_SENDER,a0]
    bne AskMore
    move.b #$FF,[SerialPort::HELD_SENDER,a0]
    move.b #XOFF,d1
    bsr.w PutSerialByte
    AskMore:
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq Done
    bsr.w RaiseRequest
    Done:
    bclr #RECEIVED_SERVICE_BIT,[MfpRegister::IN_SERVICE_A,a1]
    movem.l [a7]+,d0-d3/a0-a2
    rte
.endproc

;; The interrupt of the serial sender that can take a byte: gives it the next one of the queue. With RTS and CTS,
;; <TakeClearToSend> does it instead.
.proc ContinueSending
    movem.l d2/a0-a2,-[a7]
    bsr.w FindSerialPort
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    bne Done
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq SendNextByte
    tst.b [SerialPort::HELD,a0]
    bne Done
    SendNextByte:
    move.b [MfpRegister::SENDER,a1],[SerialPort::SENDER_STATUS,a0]
    move.w [SerialPort::OUTPUT + SerialBuffer::HEAD,a0],d2
    cmp.w [SerialPort::OUTPUT + SerialBuffer::TAIL,a0],d2
    beq Done
    bsr.w NextOutputPlace
    movea.l [SerialPort::OUTPUT,a0],a2
    move.b [0,a2,d2.w],[MfpRegister::SERIAL_DATA,a1]
    move.w d2,[SerialPort::OUTPUT + SerialBuffer::HEAD,a0]
    Done:
    bclr #SENT_SERVICE_BIT,[MfpRegister::IN_SERVICE_A,a1]
    movem.l [a7]+,d2/a0-a2
    rte
.endproc

;; The interrupt of the serial port's line CTS, by which the other side says that it can take bytes: gives the sender
;; the next one of the queue.
.proc TakeClearToSend
    movem.l d2/a0-a2,-[a7]
    bsr.w FindSerialPort
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq Done
    move.b [MfpRegister::SENDER,a1],[SerialPort::SENDER_STATUS,a0]

    ; A fault: the loop reads the kept status and not the sender's, so it never ends when the sender was busy.
    Wait:
    btst #MFP_READY_BIT,[SerialPort::SENDER_STATUS,a0]
    beq Wait
    move.w [SerialPort::OUTPUT + SerialBuffer::HEAD,a0],d2
    cmp.w [SerialPort::OUTPUT + SerialBuffer::TAIL,a0],d2
    beq IsEmpty
    bsr.w NextOutputPlace
    movea.l [SerialPort::OUTPUT,a0],a2
    move.b [0,a2,d2.w],[MfpRegister::SERIAL_DATA,a1]
    move.w d2,[SerialPort::OUTPUT + SerialBuffer::HEAD,a0]
    Done:
    bclr #CTS_BIT,[MfpRegister::IN_SERVICE_B,a1]
    movem.l [a7]+,d2/a0-a2
    rte
    IsEmpty:
    bra Done
.endproc

;; The interrupt of a byte that came in wrong: keeps the status, and drops the byte.
.proc TakeReceiveError
    movem.l d0/a0-a1,-[a7]
    bsr.w FindSerialPort
    move.b [MfpRegister::RECEIVER,a1],[SerialPort::RECEIVER_STATUS,a0]
    move.b [MfpRegister::SERIAL_DATA,a1],d0
    bclr #RECEIVE_ERROR_SERVICE_BIT,[MfpRegister::IN_SERVICE_A,a1]
    movem.l [a7]+,d0/a0-a1
    rte
.endproc

;; The interrupt of an error of the serial sender: keeps the status.
.proc TakeSendError
    movem.l a0-a1,-[a7]
    bsr.w FindSerialPort
    move.b [MfpRegister::SENDER,a1],[SerialPort::SENDER_STATUS,a0]
    bclr #SEND_ERROR_SERVICE_BIT,[MfpRegister::IN_SERVICE_A,a1]
    movem.l [a7]+,a0-a1
    rte
.endproc

;; The XBIOS call `Iorec`: finds a device's queues.
;; Out: d0 = the address of the <SerialBuffer>
.proc GetQueue
    .enum Frame
        DEVICE = 4
    .endenum
    moveq #0,d1
    move.w [Frame::DEVICE,a7],d1
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    lea [Queues],a2
    asl.l #2,d1
    move.l [0,a2,d1.l],d0
    move [a7]+,sr
    rts
.endproc

;; The queues of the serial port, of the keyboard and of the MIDI port.
Queues:
    Long Serial
    Long KeyQueue
    Long Midi
