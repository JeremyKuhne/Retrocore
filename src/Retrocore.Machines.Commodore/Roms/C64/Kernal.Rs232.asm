; retrocore: style=strict
; COMMODORE 64 KERNAL: RS-232 ($EEBB-$F0BC)

; RS-232's sending and receiving, its channels and its buffers. Opening and closing the device are in
; Kernal.Channels.asm, and the NMI that times the bits, with the baud rate tables, in Kernal.Interrupts.asm.
;
; The 64, like the VIC-20, has no serial chip: the kernal makes RS-232 in software on the user port, through CIA 2, and
; programs it as if it were a 6551 ACIA, through the control and command registers <Rs232::Control> and
; <Rs232::Command>, which OPEN copies from the file name. Bits go out on PA2, the TXD line of <Cia2PortA>, and come in
; on PB0, RXD, which an RS-232 interface also wires to the CIA's FLAG input (user port pins B and C); a 1 (mark) is
; high, and a byte starts with a 0 (space), the start bit. CIA 2's interrupts are the NMI, which the RESTORE key shares:
; timer A, free-running at the bit time, sends each bit; FLAG takes the start bit's falling edge; and timer B then
; samples each bit at its middle. Each direction has a 256-byte ring buffer that OPEN takes from the top of memory. With
; x-line handshaking (the command register's bit 0), <Cia2PortB>'s other lines are used too: RTS (PB1) and DTR (PB2)
; out, DCD (PB4), CTS (PB6) and DSR (PB7) in.
;
; A 6526's interrupt control register, <Cia2InterruptControl>, can't be read back as a mask, as a 6522's can: reading it
; gives the interrupts that have happened, and clears them. So the kernal keeps the mask it has written in
; <Rs232::EnabledInterrupts>, and <SwitchInterrupts> changes the two together.

.scope Rs232 continued

; CIA 2's interrupts that RS-232 runs on, as <Cia2InterruptControl> and <Rs232::EnabledInterrupts> have them.

;; Timer A's interrupt: an NMI each bit time while a byte is being sent.
SEND_INTERRUPT = %00000001

;; Timer B's interrupt: an NMI in the middle of each bit being received.
RECEIVE_INTERRUPT = %00000010

;; FLAG's interrupt: an NMI at the falling edge of the received data, the start of a byte.
START_BIT_INTERRUPT = %00010000

; CIA 2's timer A control register, <Cia2ControlA>, as the sender sets it. Its other bits are 0: the timer counts the
; clock, continuously, without driving PB6; the serial port is input; and bit 7 sets CIA 2's time of day clock to 60 Hz.

; The user port's lines in <Cia2PortB>. CTS (bit 6) and DSR (bit 7) are tested with BIT, through overflow and negative.

;; Bit 1, out: RTS, Request To Send.
REQUEST_TO_SEND = %00000010

;; Bit 2, out: DTR, Data Terminal Ready.
DATA_TERMINAL_READY = %00000100

; The bits being sent.

;; <Rs232::NextBit> for a 1: bit 2, PA2 in <Cia2PortA>, the send line. The NMI puts the bit on the line by clearing PA2
;; and ORing <Rs232::NextBit> in.
SEND_LINE_HIGH = %00000100

;; A 1, as the bit being sent is kept in X: $FF for a 1 and 0 for a 0, so that ANDing it with a bit gives that bit
;; or nothing.
BIT_ONE = $FF

; The bits of <Rs232::Control> and <Rs232::Command>, as a 6551's registers have them.

;; The control register's bit 5, the word length's low bit: set for 7 or 5 data bits. Bit 6, which code tests
;; through overflow, is set for 6 or 5; bit 7, tested through negative, asks for two stop bits.
CONTROL_WORD_LENGTH_LOW = %00100000

;; The command register's bit 5: a parity bit is sent and checked. Bits 6 and 7, tested through overflow and
;; negative, pick it: 0 and 0 odd, 1 and 0 even, 0 and 1 mark (always 1), 1 and 1 space (always 0).
COMMAND_PARITY = %00100000

;; The command register's bit 4: half duplex, sending and receiving in turn. Bit 0, tested by shifting it into
;; carry, is x-line handshaking.
COMMAND_HALF_DUPLEX = %00010000

;; <Rs232::WordBits> for an 8-bit word, the longest: the data bits plus one.
LONGEST_WORD_BITS = 9

; The bits of <Rs232::Status>, RS-232's status, which BASIC's ST reads for device 2.

;; Bit 0: a received byte's parity bit was wrong.
STATUS_PARITY_ERROR = %00000001

;; Bit 1: a received byte's stop bit was a 0.
STATUS_FRAME_ERROR = %00000010

;; Bit 2: a byte came in with the input buffer full, and was lost.
STATUS_OVERRUN = %00000100

;; Bit 3: the input buffer was empty at the last read (<CharacterIn>).
STATUS_BUFFER_EMPTY = %00001000

;; Bit 4: CTS, Clear To Send, was missing when a byte was to be sent.
STATUS_NO_CTS = %00010000

;; Bit 6: DSR, Data Set Ready, was missing.
STATUS_NO_DSR = %01000000

;; Bit 7: a break, a byte and its stop bit all 0s, came in.
STATUS_BREAK = %10000000

;; Works out the next bit to send, for the NMI to put on the line at the next tick of timer A: called from the NMI
;; just after it has sent <Rs232::NextBit>.
;;
;; The bits of a byte are the start bit (which <StartByte> sets), the data bits from the low bit up, the parity bit
;; <Rs232::Command> asks for, and one or two stop bits as <Rs232::Control> says. <Rs232::SendBitCount> counts them down:
;; from <Rs232::WordBits> to 0 through the data bits, then negative for the stop bits, and at 0 again the next byte
;; starts, through <StartByte>. The data bits' parity builds up in <Rs232::SendParity>, as $00 or $FF.
;; In: Rs232::SendBitCount = the bits left, Rs232::SendByte = the data bits not yet sent, Rs232::SendParity = their
;;   parity so far
;; Out: Rs232::NextBit = 0 or <SEND_LINE_HIGH>
;; Also: RSTRAB (K64R1, K64R2, K64R3)
.proc SendNextBit
    lda Rs232::SendBitCount
    beq StartByte
    bmi StopBit

    ; A data bit, from the low bit up. The count's last pass shifts out the bit past the word, for the parity bit.
    lsr Rs232::SendByte
    ldx #0
    bcc Parity
    dex

;; Adds the bit to the parity; after the data, goes on to the parity bit.
;; Also: RST005 (K64R1, K64R2, K64R3)
Parity:
    txa
    eor Rs232::SendParity
    sta Rs232::SendParity
    dec Rs232::SendBitCount
    beq ParityBit

;; Sets <Rs232::NextBit> from the bit in X.
;; Also: RSTEXT (K64R1, K64R2, K64R3)
SetBit:
    txa
    and #SEND_LINE_HIGH
    sta Rs232::NextBit
    rts

;; After the data, the parity bit <Rs232::Command> asks for: none, odd, even, mark or space. X is a 0 here, which
;; becomes a 1 at <SendNextBit::Flip>, but only if the byte's bits past the word are 0s: the count's last shift takes
;; the next bit, and adds it to the parity too, so a word shorter than 8 bits needs its unused bits clear.
;; Also: RST010 (K64R1, K64R2, K64R3)
ParityBit:
    lda #COMMAND_PARITY
    bit Rs232::Command
    beq NoParity
    bmi Fixed
    bvs Even

    ; Odd: a 1 when the data has an even number of 1s.
    lda Rs232::SendParity
    bne StopBits

;; The bit is a 1.
;; Also: RSWEXT (K64R1, K64R2, K64R3)
Flip:
    dex

;; The parity bit, then one or two stop bits, as <Rs232::Control>'s bit 7 says.
;; Also: RSPEXT (K64R1, K64R2, K64R3)
StopBits:
    dec Rs232::SendBitCount
    lda Rs232::Control
    bpl SetBit
    dec Rs232::SendBitCount
    bne SetBit                      ; always: the count is negative

;; No parity: the first stop bit, a 1, takes the parity bit's place.
;; Also: RSPNO (K64R1, K64R2, K64R3)
NoParity:
    inc Rs232::SendBitCount
    bne Flip                        ; always: the count is now 1

;; Even: a 1 when the data has an odd number of 1s.
;; Also: RST030 (K64R1, K64R2, K64R3)
Even:
    lda Rs232::SendParity
    beq StopBits
    bne Flip

;; Mark, always a 1, or space, always a 0.
;; Also: RST040 (K64R1, K64R2, K64R3)
Fixed:
    bvs StopBits
    bvc Flip

;; A stop bit: a 1.
;; Also: RST050 (K64R1, K64R2, K64R3)
StopBit:
    inc Rs232::SendBitCount
    ldx #BIT_ONE
    bne SetBit
.endproc

;; Starts the next byte from the output buffer: a start bit, with the parity and the count reset, or, with the
;; buffer empty, an end to sending.
;;
;; With x-line handshaking (<Rs232::Command>'s bit 0) it first needs DSR and CTS, else it reports the one missing in
;; <Rs232::Status> and stops sending. It reads them from <Cia2PortB>, the user port; the VIC-20's kernal read them from
;; the keyboard's VIA, by what looks like a slip.
;; In: Rs232::OutputStart = the next byte's index, Rs232::OutputEnd = the end's, Rs232::WordBits = the bits to count
;; Out: Rs232::NextBit = 0, the start bit, Rs232::SendBitCount = <Rs232::WordBits>, Rs232::SendByte = the byte,
;;   Rs232::OutputStart = the next index
;; Errors: Rs232::Status = <STATUS_NO_DSR> or <STATUS_NO_CTS> ORed in, and sending stopped
;; Also: RSTBGN (K64R1, K64R2, K64R3)
.proc StartByte
    lda Rs232::Command
    lsr a
    bcc NoHandshake
    bit Cia2PortB
    bpl SendError
    bvc SendError::ClearToSendLost

;; The parity cleared, and a start bit next.
;; Also: RST060 (K64R1, K64R2, K64R3)
NoHandshake:
    lda #0
    sta Rs232::SendParity
    sta Rs232::NextBit
    ldx Rs232::WordBits

;; The word's bits to count.
;; Also: RST070 (K64R1, K64R2, K64R3)
SetCount:
    stx Rs232::SendBitCount

;; The byte, if there is one; with the buffer empty, sending stops.
;; Also: RST080 (K64R1, K64R2, K64R3)
NextByte:
    ldy Rs232::OutputStart
    cpy Rs232::OutputEnd
    beq SendError::StopSending
    lda (Rs232::OutputBuffer),y
    sta Rs232::SendByte
    inc Rs232::OutputStart
    rts
.endproc

;; Reports DSR missing: ORs <STATUS_NO_DSR> into <Rs232::Status>, and stops sending by turning timer A's interrupt off.
;; Out: A = <Rs232::EnabledInterrupts>, Rs232::EnabledInterrupts = timer A's interrupt off
;; Keeps: X, Y
;; Entry:
;;   ClearToSendLost = reports CTS missing, <STATUS_NO_CTS>, instead
;;   StopSending = only stops sending (<StartByte> comes here when the buffer is empty)
;; Also: DSRERR (K64R1, K64R2, K64R3)
.proc SendError
    lda #STATUS_NO_DSR
    .byte $2C                       ; BIT absolute's opcode: skips ClearToSendLost's LDA

;; CTS missing: <STATUS_NO_CTS>.
;; Also: CTSERR (K64R1, K64R2, K64R3)
ClearToSendLost:
    lda #STATUS_NO_CTS
    ora Rs232::Status
    sta Rs232::Status

;; Turns timer A's interrupt off: nothing more is sent.
;; Also: RSODNE (K64R1, K64R2, K64R3)
StopSending:
    lda #SEND_INTERRUPT

    ; Falls into SwitchInterrupts.
.endproc

;; Turns CIA 2's RS-232 interrupts on or off, in <Cia2InterruptControl> and in <Rs232::EnabledInterrupts>, its copy of
;; the mask.
;;
;; A's bit 7 says which: set, A's other bits are turned on in the CIA, clear, they are turned off. In
;; <Rs232::EnabledInterrupts> they are flipped, not set or cleared, so each must be in the other state there already;
;; then <Rs232::EnabledInterrupts> is written back to the CIA with <CIA_INTERRUPTS_ON>, which turns on again whatever it
;; says is on.
;;
;; The flip goes wrong in <SelectInput>, which turns FLAG's interrupt on without checking that it is off. In x-line half
;; duplex, a CHKIN turns it on, a CHKOUT raises RTS and leaves it on, and the next CHKIN, finding RTS raised, flips it
;; off in <Rs232::EnabledInterrupts> while the CIA keeps it on. The next start bit's NMI then finds it missing from
;; <Rs232::EnabledInterrupts> and ignores it, and the NMI's end writes <Rs232::EnabledInterrupts> back without it, so
;; the receiver is off; the CHKIN after the next CHKOUT flips it on again. As written, the receiver works only every
;; other time CHKIN turns the line round.
;; In: A = the interrupts to switch, with <CIA_INTERRUPTS_ON> to turn them on
;; Out: A = <Rs232::EnabledInterrupts>, with <CIA_INTERRUPTS_ON>
;; Keeps: X, Y, carry
;; Also: OENABL (K64R1, K64R2, K64R3)
.proc SwitchInterrupts
    sta Cia2InterruptControl
    eor Rs232::EnabledInterrupts
    ora #CIA_INTERRUPTS_ON
    sta Rs232::EnabledInterrupts
    sta Cia2InterruptControl
    rts
.endproc

;; Works out <Rs232::WordBits>, the bits counted for a word, from <Rs232::Control>'s word length: the data bits plus
;; one, so 9, 8, 7 or 6 for 8, 7, 6 or 5 data bits.
;; In: Rs232::Control = the word length in bits 5 and 6
;; Out: X = the bits
;; Keeps: Y
;; Also: BITCNT (K64R1, K64R2, K64R3)
.proc CountWordBits
    ldx #LONGEST_WORD_BITS
    lda #CONTROL_WORD_LENGTH_LOW
    bit Rs232::Control
    beq NotSeven
    dex

;; Bit 6 takes two more off.
;; Also: BIT010 (K64R1, K64R2, K64R3)
NotSeven:
    bvc Done
    dex
    dex

;; Returns.
;; Also: BIT020 (K64R1, K64R2, K64R3)
Done:
    rts
.endproc

;; Takes one received bit, called from the NMI in the middle of each bit with it in <Rs232::ReceivedBit>: the start bit
;; checked, a data bit shifted into <Rs232::ReceivedByte>, the byte stored, its parity bit checked, its stop bits
;; checked.
;;
;; <Rs232::ReceiveBitCount> counts the bits down from <Rs232::WordBits>, set at the start bit's edge: at 0, after the
;; data bits, the byte goes into the input buffer and the bit is the parity bit (or with no parity the first stop bit),
;; and then it goes negative for the stop bits. A byte that ends, well or not, waits for the next start bit
;; (<ReceiveBit::Rearm>). Errors go into <Rs232::Status>: a full buffer, a wrong parity bit, a 0 stop bit (a break if
;; the byte is all 0s, else a frame error).
;;
;; The parity check is wrong in 901227-01 and -02, as in the VIC-20's kernal. <Rs232::ReceivedParity> builds up the data
;; bits' parity, but they never set it to a start value, so each byte starts from the last byte's, or from what the tape
;; last left in the same byte. And from 0, the check would report a byte whose parity is right: with odd parity, data
;; and parity bit together with an odd number of 1s set <STATUS_PARITY_ERROR>, and an even number pass. 901227-03 fixes
;; both: at each start bit, its patch `PRTYP` sets <Rs232::ReceivedParity> to 1, so each byte's check starts afresh,
;; with the right sense.
;; In: Rs232::ReceivedBit = the bit, 0 or 1, Rs232::WaitingForStart = nonzero for the start bit
;; Also: RSRCVR (K64R1, K64R2, K64R3)
.proc ReceiveBit
    ldx Rs232::WaitingForStart
    bne StartBit
    dec Rs232::ReceiveBitCount
    beq StoreByte
    bmi StopBit

    ; A data bit: into the parity, and into the byte from the top.
    lda Rs232::ReceivedBit
    eor Rs232::ReceivedParity
    sta Rs232::ReceivedParity
    lsr Rs232::ReceivedBit
    ror Rs232::ReceivedByte

;; Returns.
;; Also: RSREXT (K64R1, K64R2, K64R3)
Return:
    rts

;; No parity bit: this bit is the first stop bit.
;; Also: RSR018 (K64R1, K64R2, K64R3)
NoParity:
    dec Rs232::ReceiveBitCount

;; A stop bit must be a 1; a 0 is a break or a frame error. With two stop bits (<Rs232::Control>'s bit 7, into carry),
;; the first returns, and the second waits for the next byte.
;; Also: RSR020 (K64R1, K64R2, K64R3)
StopBit:
    lda Rs232::ReceivedBit
    beq CheckStop
    lda Rs232::Control
    asl a
    lda #1
    adc Rs232::ReceiveBitCount
    bne Return

;; Waits for the next start bit: FLAG's interrupt on, in the CIA and in <Rs232::EnabledInterrupts>, with
;; <Rs232::WaitingForStart> set.
;; Also: RSRABL (K64R1, K64R2, K64R3)
Rearm:
    lda #CIA_INTERRUPTS_ON | START_BIT_INTERRUPT
    sta Cia2InterruptControl
    ora Rs232::EnabledInterrupts
    sta Rs232::EnabledInterrupts
    sta Rs232::WaitingForStart

;; Timer B's interrupt off: no more sampling until the next start bit.
;; Also: RSRSXT (K64R1, K64R2, K64R3)
StopSampling:
    lda #RECEIVE_INTERRUPT
    jmp SwitchInterrupts

;; The start bit's middle: still a 1 there was noise, so wait again; a 0 starts the byte.
;; Also: RSRTRT (K64R1, K64R2, K64R3)
StartBit:
    lda Rs232::ReceivedBit
    bne Rearm
.if REVISION <= 2
    ; 901227-01 and -02: RINONE cleared; the parity stays as the last byte left it.
    sta Rs232::WaitingForStart
    rts
.endif
.if REVISION = 3
    ; 901227-03: the patch clears RINONE too, and sets the parity to 1.
    jmp Rs232::BeginByte
.endif

;; The data bits are in: the byte goes in at <Rs232::InputEnd>, unless the buffer is full.
;; Also: RSR030 (K64R1, K64R2, K64R3)
StoreByte:
    ldy Rs232::InputEnd
    iny
    cpy Rs232::InputStart
    beq Overrun
    sty Rs232::InputEnd
    dey
    lda Rs232::ReceivedByte
    ldx Rs232::WordBits

;; Shifts a shorter word down to bit 0, since its bits came in at the top.
;; Also: RSR031 (K64R1, K64R2, K64R3)
Align:
    cpx #LONGEST_WORD_BITS
    beq Store
    lsr a
    inx
    bne Align                       ; always

;; Into the buffer; then the parity bit, as <Rs232::Command> asks.
;; Also: RSR032 (K64R1, K64R2, K64R3)
Store:
    sta (Rs232::InputBuffer),y
    lda #COMMAND_PARITY
    bit Rs232::Command
    beq NoParity
    bmi Return                      ; mark or space: not checked

    ; Odd or even: the parity bit with the data's.
    lda Rs232::ReceivedBit
    eor Rs232::ReceivedParity
    beq Even
    bvs Return
    .byte $2C                       ; BIT absolute's opcode: skips Even's BVC, to the error

;; The parity bit and <Rs232::ReceivedParity> come to 0: right for odd parity, as 901227-03 starts
;; <Rs232::ReceivedParity>; for even, an error.
;; Also: RSR050 (K64R1, K64R2, K64R3)
Even:
    bvc Return
    lda #STATUS_PARITY_ERROR
    .byte $2C                       ; skips the LDAs below

;; The buffer is full: <STATUS_OVERRUN>, and the byte is lost.
;; Also: RECERR (K64R1, K64R2, K64R3)
Overrun:
    lda #STATUS_OVERRUN
    .byte $2C

;; A break: <STATUS_BREAK>.
;; Also: BREAKE (K64R1, K64R2, K64R3)
Break:
    lda #STATUS_BREAK
    .byte $2C

;; A frame error: <STATUS_FRAME_ERROR>.
;; Also: FRAMEE (K64R1, K64R2, K64R3)
FrameError:
    lda #STATUS_FRAME_ERROR

;; Every error ORs its bit into <Rs232::Status> here and waits for the next byte.
;; Also: ERR232 (K64R1, K64R2, K64R3)
RecordError:
    ora Rs232::Status
    sta Rs232::Status
    jmp Rearm

;; A 0 stop bit: a break if the byte is all 0s, otherwise a frame error.
;; Also: RSR060 (K64R1, K64R2, K64R3)
CheckStop:
    lda Rs232::ReceivedByte
    bne FrameError
    beq Break
.endproc

;; CHKOUT's work for device 2: makes RS-232 the output, and with x-line handshaking makes the line ready to send.
;;
;; With x-line handshaking (<Rs232::Command>'s bit 0), it needs DSR. If RTS is already raised it is done; otherwise it
;; waits for a byte being received to end, then for CTS to drop, raises RTS and waits for CTS. Losing DSR on the way
;; reports it. Unlike the VIC-20's, it waits only for timer B's interrupt to be off, not FLAG's too, so the wait
;; ends; the receiver stays on, waiting for a start bit.
;; In: A = the device, 2
;; Out: OutputDevice = A, carry = clear
;; Errors: Rs232::Status = <STATUS_NO_DSR>, with carry still clear
;; Keeps: X, Y
;; Entry:
;;   DsrError = sets <Rs232::Status> to DSR missing and returns with carry clear (<SelectInput> and OPEN come here)
;; Also: CKO232 (K64R1, K64R2, K64R3)
.proc SelectOutput
    sta OutputDevice
    lda Rs232::Command
    lsr a
    bcc Done

    ; Negative = DSR, zero = RTS low.
    lda #REQUEST_TO_SEND
    bit Cia2PortB
    bpl DsrError
    bne Done

;; Until no byte is being received.
;; Also: CKO020 (K64R1, K64R2, K64R3)
WaitInputDone:
    lda Rs232::EnabledInterrupts
    and #RECEIVE_INTERRUPT
    bne WaitInputDone

;; Until CTS is off; then RTS raised.
;; Also: CKO030 (K64R1, K64R2, K64R3)
WaitClearToSendOff:
    bit Cia2PortB
    bvs WaitClearToSendOff
    lda Cia2PortB
    ora #REQUEST_TO_SEND
    sta Cia2PortB

;; Waits for CTS, as long as DSR holds.
;; Also: CKO040 (K64R1, K64R2, K64R3)
WaitClearToSend:
    bit Cia2PortB
    bvs Done
    bmi WaitClearToSend

;; DSR missing: <Rs232::Status> becomes <STATUS_NO_DSR> alone, its other bits cleared; unlike the VIC-20's, this doesn't
;; stop sending.
;; Also: CKDSRX (K64R1, K64R2, K64R3)
DsrError:
    lda #STATUS_NO_DSR
    sta Rs232::Status

;; Carry clear.
;; Also: CKO100 (K64R1, K64R2, K64R3)
Done:
    clc
    rts
.endproc

;; The full buffer's wait in <CharacterOut>: makes sure the sender is running, which empties the buffer, and tries
;; again.
;; In: Temporary1 = the byte
;; Also: BSOBAD (K64R1, K64R2, K64R3)
.proc WaitForRoom
    jsr CharacterOut::StartSending

    ; Falls into CharacterOut.
.endproc

;; CHROUT's work for device 2: puts <Temporary1> in the output buffer, waiting while the buffer is full, and starts
;; sending if nothing is being sent.
;;
;; The wait for room has no limit: it ends only as the NMI sends bytes, so with the buffer full and DSR or CTS
;; missing it lasts until they come back.
;; In: Temporary1 = the byte
;; Entry:
;;   StartSending = starts the sender unless it is running
;; Also: BSO232 (K64R1, K64R2, K64R3)
.proc CharacterOut
    ldy Rs232::OutputEnd
    iny
    cpy Rs232::OutputStart
    beq WaitForRoom
    sty Rs232::OutputEnd
    dey
    lda Temporary1
    sta (Rs232::OutputBuffer),y

;; Unless timer A's interrupt is on: sending.
;; Also: BSO100 (K64R1, K64R2, K64R3)
StartSending:
    lda Rs232::EnabledInterrupts
    lsr a                           ; SEND_INTERRUPT into carry
    bcs Done

;; Starts timer A at the bit time, free-running, with its interrupt on, and the first byte. The timer is stopped and
;; loaded first, and started only once the byte is ready, so that its first tick doesn't come early.
;; Also: BSO110 (K64R1, K64R2, K64R3)
StartSender:
    lda #CIA_TIMER_LOAD
    sta Cia2ControlA
    lda Rs232::BitTime
    sta Cia2TimerA
    lda Rs232::BitTime+1
    sta Cia2TimerAHigh
    lda #CIA_INTERRUPTS_ON | SEND_INTERRUPT
    jsr SwitchInterrupts
    jsr StartByte
    lda #CIA_TIMER_LOAD | CIA_TIMER_START
    sta Cia2ControlA

;; Returns.
;; Also: BSO120 (K64R1, K64R2, K64R3)
Done:
    rts
.endproc

;; CHKIN's work for device 2: makes RS-232 the input, and turns the receiver on to wait for a start bit.
;;
;; With x-line handshaking and half duplex (<Rs232::Command>'s bits 0 and 4), it needs DSR. If RTS is already low it is
;; done, without turning the receiver on; otherwise it waits for sending to end, drops RTS, waits for the carrier,
;; and turns the receiver on, without checking that it is off (<SwitchInterrupts> says what that does). Otherwise it
;; turns the receiver on unless it is already on, waiting or receiving.
;;
;; The carrier's wait tests <DATA_TERMINAL_READY>, bit 2, DTR, which is an output that OPEN raised, so it ends at
;; once; DCD, the carrier, is bit 4.
;; In: A = the device, 2
;; Out: InputDevice = A, carry = clear
;; Errors: Rs232::Status = <STATUS_NO_DSR>, with carry still clear
;; Keeps: X, Y
;; Also: CKI232 (K64R1, K64R2, K64R3)
.proc SelectInput
    sta InputDevice
    lda Rs232::Command
    lsr a
    bcc FullDuplex
    and #COMMAND_HALF_DUPLEX >> 1
    beq FullDuplex

    ; Negative = DSR, zero = RTS low.
    lda #REQUEST_TO_SEND
    bit Cia2PortB
    bpl SelectOutput::DsrError
    beq Done

;; Until nothing is being sent; then RTS dropped.
;; Also: CKI010 (K64R1, K64R2, K64R3)
WaitOutputDone:
    lda Rs232::EnabledInterrupts
    lsr a                           ; SEND_INTERRUPT into carry
    bcs WaitOutputDone
    lda Cia2PortB
    and #<~REQUEST_TO_SEND
    sta Cia2PortB

;; Until the carrier, as the code tests it.
;; Also: CKI020 (K64R1, K64R2, K64R3)
WaitCarrier:
    lda Cia2PortB
    and #DATA_TERMINAL_READY
    beq WaitCarrier

;; FLAG's interrupt on: the receiver waits for a start bit.
;; Also: CKI080 (K64R1, K64R2, K64R3)
EnableStartBit:
    lda #CIA_INTERRUPTS_ON | START_BIT_INTERRUPT
    clc
    jmp SwitchInterrupts

;; Turns the receiver on unless it is already on, waiting or receiving.
;; Also: CKI100 (K64R1, K64R2, K64R3)
FullDuplex:
    lda Rs232::EnabledInterrupts
    and #RECEIVE_INTERRUPT | START_BIT_INTERRUPT
    beq EnableStartBit

;; Carry clear.
;; Also: CKI110 (K64R1, K64R2, K64R3)
Done:
    clc
    rts
.endproc

;; CHRIN's and GETIN's work for device 2: the next byte from the input buffer, or 0 if it is empty, with
;; <STATUS_BUFFER_EMPTY> in <Rs232::Status> saying which.
;; Out: A = the byte, or 0, Rs232::Status = <STATUS_BUFFER_EMPTY> set for 0 and cleared for a byte
;; Keeps: X
;; Also: BSI232 (K64R1, K64R2, K64R3)
.proc CharacterIn
    lda Rs232::Status
    ldy Rs232::InputStart
    cpy Rs232::InputEnd
    beq Empty
    and #<~STATUS_BUFFER_EMPTY
    sta Rs232::Status
    lda (Rs232::InputBuffer),y
    inc Rs232::InputStart
    rts

;; A = 0.
;; Also: BSI010 (K64R1, K64R2, K64R3)
Empty:
    ora #STATUS_BUFFER_EMPTY
    sta Rs232::Status
    lda #0
    rts
.endproc

;; Before the serial bus or the tape, whose timing its NMIs would upset: if any of RS-232's interrupts is on, waits
;; for it to finish sending and receiving, then turns its start bit's interrupt off, so that no new byte is received,
;; and clears <Rs232::EnabledInterrupts>. The receiver stays off until a CHKIN turns it on again (<SelectInput>).
;; Keeps: A, X, Y
;; Also: RSP232 (K64R1, K64R2, K64R3)
.proc Pause
    pha
    lda Rs232::EnabledInterrupts
    beq Done

;; Until timers A and B are idle: nothing being sent or received.
;; Also: RSPOFF (K64R1, K64R2, K64R3)
WaitDone:
    lda Rs232::EnabledInterrupts
    and #SEND_INTERRUPT | RECEIVE_INTERRUPT
    bne WaitDone
    lda #START_BIT_INTERRUPT        ; bit 7 clear: off
    sta Cia2InterruptControl
    lda #0
    sta Rs232::EnabledInterrupts

;; Restores A.
;; Also: RSPOK (K64R1, K64R2, K64R3)
Done:
    pla
    rts
.endproc

.endscope
