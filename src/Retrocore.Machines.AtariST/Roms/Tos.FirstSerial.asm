; retrocore: style=strict
;; TOS 1.00: THE SERIAL PORT'S BYTES
;;
;; The BIOS functions of the serial port in TOS 1.00. The queues and the interrupts behind them are in
;; Tos.FirstSerialQueues.asm.

;; `Bconstat` for the serial port.
;; Out: d0 = -1 when a byte is in the queue, or 0
;; Uses: a0, a2, a3
.proc SerialStatus
    lea [Serial,a5],a0
    moveq #-1,d0
    lea [SerialPort::INPUT + SerialBuffer::HEAD,a0],a2
    lea [SerialPort::INPUT + SerialBuffer::TAIL,a0],a3
    cmpm.w [a3]+,[a2]+
    bne Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconin` for the serial port: waits for a byte.
;; Out: d0 = the byte
;; Uses: d1-d3, a0-a3
.proc SerialInput
    bsr SerialStatus
    tst.w d0
    beq SerialInput
    bsr.w TakeSerialInput
    andi.w #$FF,d0
    rts
.endproc

;; `Bcostat` for the serial port.
;; Out: d0 = -1 when the queue has room, or 0
;; Uses: d2, a0
.proc SerialOutputStatus
    lea [Serial,a5],a0
    moveq #-1,d0
    move.w [SerialPort::OUTPUT + SerialBuffer::TAIL,a0],d2
    bsr.w NextOutputPlace
    cmp.w [SerialPort::OUTPUT + SerialBuffer::HEAD,a0],d2
    bne Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconout` for the serial port: sends a byte, or puts it in the queue, waiting for room.
;; Uses: d1, d2, a0, a1
.proc SerialOutput
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d1
    bsr.w PutSerialByte
    bcs SerialOutput
    rts
.endproc
