; retrocore: style=strict
;; The bus's lines, and the tries of a packet ($6862-$696E).

;; Lets the interrupts in for a moment, when the caller had them on, with the caller's page zero and speed.
;; In: DBR = $E1
;; Keeps: DBR
.proc ServeInterrupts
    lda a:CallerStatus
    and #STATUS_NO_INTERRUPTS
    bne Return
    jsr SaveOwnZeroPage
    jsr RestoreZeroPage
    lda a:SmartPortSpeed
    sta SpeedRegister
    cli
    nop
    sei
    lda SpeedRegister
    sta a:SmartPortSpeed
    and #<(~SPEED_SLOT_6_MOTOR)
    ora #SPEED_FAST
    sta SpeedRegister
    sep #%00110000
    jsr SaveZeroPage
    jsr RestoreOwnZeroPage

    ;; The interrupts are off again, or were not let in.
    Return:
    rts
.endproc

;; Writes a 0, as $80, to the bus, with the checksum. Falls into <SendChecked>.
;; In: X = <IWM_SWITCHES>
;; Keeps: X
.proc SendZero
    lda #$80
.endproc

;; Writes a byte to the bus once the IWM can take it, and adds it to the checksum.
;; In: A = the byte with bit 7 set, X = <IWM_SWITCHES>
;; Keeps: X
.proc SendChecked
    ldy DataLatch,x
    bpl SendChecked
    sta LoadLatch,x
    eor PacketChecksum
    sta PacketChecksum
    rts
.endproc

;; Resets the devices on the bus, which lose their units: phases 0 and 2 on for 80 ms, then none for 10 ms. Falls into
;; <WaitMilliseconds>.
.proc ResetBus
    jsr IdleBus
    jsr UseBankE1
    lda Phase0On,x
    lda Phase2On,x
    ldy #80
    jsr WaitMilliseconds
    jsr IdleBus

    ; The devices have 10 ms to start.
    phk
    plb
    ldy #10
.endproc

;; Waits.
;; In: Y = the milliseconds
.proc WaitMilliseconds
    jsr WaitMillisecond
    dey
    bne WaitMilliseconds
    rts
.endproc

.if ROM_VERSION = 3
;; Waits about a millisecond, at the normal speed.
;; Out: X = 0
;; Keeps: A, Y
.proc WaitMillisecond
    pha
    lda l:SpeedRegister
    pha
    and #<(~SPEED_FAST)
    sta l:SpeedRegister
    ldx #100

    ;; 10 cycles, 100 times.
    Turn:
    dex
    nop
    bne Pad

    ;; Takes time.
    Pad:
    bne Turn
    pla
    sta l:SpeedRegister
    pla
    rts
.endproc
.else
;; Waits about a millisecond, at the fast speed.
;; Out: X = 0
;; Keeps: A, Y
.proc WaitMillisecond
    ldx #187

    ;; About 15 cycles, 187 times.
    Turn:
    dex
    nop
    bra Pad1

    ;; Takes time.
    Pad1:
    nop
    bra Pad2

    ;; Takes time.
    Pad2:
    bne Turn
    rts
.endproc
.endif

;; Enables the bus: turns phases 1 and 3 on.
;; Out: X = <IWM_SWITCHES>
.proc EnableBus
    ldx #IWM_SWITCHES
    jsr UseBankE1
    lda Phase1On,x
    lda Phase3On,x
    phk
    plb
    rts
.endproc

;; Turns the four phases off: the bus is not enabled, and REQ is low.
;; Out: X = <IWM_SWITCHES>
.proc IdleBus
    ldx #IWM_SWITCHES
    jsr UseBankE1
    lda Phase0Off,x
    lda Phase1Off,x
    lda Phase2Off,x
    lda Phase3Off,x
    phk
    plb
    rts
.endproc

;; Sends the contents of a write or of a control list, in up to 1,000 tries. When none succeeds, finds the bus's devices
;; again.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
;; Out: DBR = $FF, or $E1 when the device did not take it
.proc SendData
    lda #5
    ldy #0
    jsr SendWithTries
    bcc Return

    ;; Tells <FindDevices> that only the bus failed.
    Reinitialize:
    lda #BUS_FAILED
.if ROM_VERSION != 3
    sta l:BusState
.endif
    jsr FindDevices

    ;; The device took it.
    Return:
    rts
.endproc

;; Sends a command packet, in up to 1,000 tries. When none succeeds, finds the bus's devices again and falls into
;; <SendWithTries> for as many more.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
.proc SendCommand
    jsr SendWithTries
    bcc SendData::Return
    jsr SendData::Reinitialize
    phk
    plb

    ; The size, whose place <FindDevices> used.
    lda SavedSize
    sta PacketSize
    lda SavedSize + 1
    sta PacketSize + 1
.endproc

;; Sends a packet, in up to 1,000 tries.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
.proc SendWithTries
    lda #<SEND_TRIES
    ldy #>SEND_TRIES
    sta SendTries
    tya
    sta SendTries + 2

    ;; A try. The packet's size is kept aside, since sending uses its place.
    NextTry:
    lda PacketSize
    sta SavedSize
    lda PacketSize + 1
    sta SavedSize + 1
    jsr SendPacket
    lda SavedSize
    sta PacketSize
    lda SavedSize + 1
    sta PacketSize + 1
    bcc Return
    phb
    jsr UseBankE1
    dec a:SendTries
    bne TryAgain
    dec a:SendTries + 2
    bpl TryAgain
    plb

    ;; The device took it, or no try is left.
    Return:
    rts

    ;; Tries again.
    TryAgain:
    plb
    bra NextTry
.endproc

;; Receives a packet, in up to 5 tries.
;; In: PacketPointer = where the contents go
;; Out: carry = set without a good packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
.proc ReceiveWithTries
    lda #RECEIVE_TRIES
    sta ReceiveTries

    ;; A try.
    NextTry:
    jsr ReceivePacket
    bcc Return
    ldy #1
    jsr WaitMilliseconds

    ; Meant to lower REQ, which only a bad packet leaves high; but the data bank is $FF then, where the switches are
    ; not.
    jsr SendPacket::Fail
    lda ReceiveTries
    dec a
    sta ReceiveTries
    bne NextTry

    ;; A packet came, or no try is left.
    Return:
    rts
.endproc
